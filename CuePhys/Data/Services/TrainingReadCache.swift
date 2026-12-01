import Foundation

/// Shared across typed caches so expected revision contention is never shown as a data error.
enum TrainingReadCacheFailure: Error { case staleRevision, capacityExceeded }

/// A bounded cache of page-specific values. Each consumer keeps its own UI state.
/// A commit invalidates the generation even when the number of records is unchanged.
actor TrainingReadCache<Key: Hashable & Sendable, Value: Sendable> {
    typealias Failure = TrainingReadCacheFailure

    struct Loaded: Sendable {
        let value: Value
        /// Estimated retained bytes, including any arrays/strings owned by the value.
        let cost: Int
    }

    struct Limits: Sendable {
        var entries = 32
        var bytes = 8 * 1_024 * 1_024
        var workers = 1
        var requests = 32
        var subscribers = 128
    }

    struct Statistics: Sendable {
        let revision: UInt64
        let entries: Int
        let bytes: Int
        let workers: Int
        let requests: Int
        let subscribers: Int
    }

    private struct Entry {
        let value: Value
        let cost: Int
        var access: UInt64
    }

    private struct Flight {
        let id: UUID
        let revision: UInt64
        let operation: @Sendable () async throws -> Loaded
        var waiters: [UUID: CheckedContinuation<Value, Error>]
    }

    private let limits: Limits
    private var revision: UInt64 = 0
    private var access: UInt64 = 0
    private var bytes = 0
    private var entries: [Key: Entry] = [:]
    private var flights: [Key: Flight] = [:]
    private var queue: [Key] = []
    // Cancelled work retains its slot until it actually returns. Cancellation is
    // cooperative; removing the task immediately would allow unbounded workers.
    private var running: [UUID: Task<Void, Never>] = [:]

    init(limits: Limits = .init()) {
        precondition(limits.entries > 0 && limits.bytes > 0 && limits.workers > 0
                     && limits.requests >= limits.workers && limits.subscribers > 0)
        self.limits = limits
    }

    func statistics() -> Statistics {
        .init(revision: revision, entries: entries.count, bytes: bytes,
              workers: running.count, requests: flights.count,
              subscribers: flights.values.reduce(0) { $0 + $1.waiters.count })
    }

    /// Called only after a successful source commit. Failed saves do not advance it.
    /// A coarse generation is intentionally safe across related session/result writes;
    /// later consumers can narrow requests without weakening invalidation correctness.
    @discardableResult
    func invalidate(to committedRevision: UInt64? = nil) -> UInt64 {
        let next = committedRevision ?? (revision + 1)
        guard next > revision else { return revision }
        revision = next
        entries.removeAll(keepingCapacity: true)
        bytes = 0
        let old = flights
        flights.removeAll(keepingCapacity: true)
        queue.removeAll(keepingCapacity: true)
        for flight in old.values {
            running[flight.id]?.cancel()
            for waiter in flight.waiters.values { waiter.resume(throwing: Failure.staleRevision) }
        }
        return revision
    }

    /// Memory pressure or owner teardown must not invent a future store generation.
    func removeAll() {
        entries.removeAll(); bytes = 0
        let old = flights
        flights.removeAll(); queue.removeAll()
        for flight in old.values {
            running[flight.id]?.cancel()
            for waiter in flight.waiters.values { waiter.resume(throwing: CancellationError()) }
        }
    }

    func value(for key: Key, revision expected: UInt64,
               load: @escaping @Sendable () async throws -> Loaded) async throws -> Value {
        try Task.checkCancellation()
        // The page's authoritative commit generation may arrive before a queued
        // invalidation notification. Advance safely; never move back to an old one.
        if expected > revision { invalidate(to: expected) }
        guard expected == revision else { throw Failure.staleRevision }
        if var cached = entries[key] {
            access += 1
            cached.access = access
            entries[key] = cached
            return cached.value
        }
        let subscriber = UUID()
        let result: Value = try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                guard !Task.isCancelled else {
                    continuation.resume(throwing: CancellationError())
                    return
                }
                guard expected == revision else {
                    continuation.resume(throwing: Failure.staleRevision)
                    return
                }
                guard flights.values.reduce(0, { $0 + $1.waiters.count }) < limits.subscribers else {
                    continuation.resume(throwing: Failure.capacityExceeded)
                    return
                }
                if var flight = flights[key] {
                    flight.waiters[subscriber] = continuation
                    flights[key] = flight
                } else {
                    guard flights.count < limits.requests else {
                        continuation.resume(throwing: Failure.capacityExceeded)
                        return
                    }
                    flights[key] = Flight(id: UUID(), revision: expected, operation: load,
                                          waiters: [subscriber: continuation])
                    queue.append(key)
                    startAvailableWork()
                }
            }
        } onCancel: {
            Task { await self.cancel(key: key, subscriber: subscriber) }
        }
        try Task.checkCancellation()
        return result
    }

    private func cancel(key: Key, subscriber: UUID) {
        guard var flight = flights[key], let waiter = flight.waiters.removeValue(forKey: subscriber) else { return }
        waiter.resume(throwing: CancellationError())
        if flight.waiters.isEmpty {
            flights.removeValue(forKey: key)
            queue.removeAll { $0 == key }
            running[flight.id]?.cancel()
        } else { flights[key] = flight }
        startAvailableWork()
    }

    private func startAvailableWork() {
        while running.count < limits.workers, !queue.isEmpty {
            let key = queue.removeFirst()
            guard let flight = flights[key] else { continue }
            let operation = flight.operation
            let id = flight.id
            running[id] = Task.detached { [self] in
                let result: Result<Loaded, Error>
                do {
                    try Task.checkCancellation()
                    result = .success(try await operation())
                } catch { result = .failure(error) }
                await finish(key: key, id: id, result: result)
            }
        }
    }

    private func finish(key: Key, id: UUID, result: Result<Loaded, Error>) {
        running.removeValue(forKey: id)
        defer { startAvailableWork() }
        guard let flight = flights[key], flight.id == id else { return }
        flights.removeValue(forKey: key)
        guard flight.revision == revision else {
            for waiter in flight.waiters.values { waiter.resume(throwing: Failure.staleRevision) }
            return
        }
        switch result {
        case .success(let loaded):
            // Oversized values can serve their subscribers but never occupy the cache.
            if loaded.cost >= 0 && loaded.cost <= limits.bytes {
                while entries.count >= limits.entries || bytes + loaded.cost > limits.bytes {
                    guard let oldest = entries.min(by: { $0.value.access < $1.value.access }) else { break }
                    bytes -= oldest.value.cost
                    entries.removeValue(forKey: oldest.key)
                }
                access += 1
                entries[key] = Entry(value: loaded.value, cost: loaded.cost, access: access)
                bytes += loaded.cost
            }
            for waiter in flight.waiters.values { waiter.resume(returning: loaded.value) }
        case .failure(let error):
            for waiter in flight.waiters.values { waiter.resume(throwing: error) }
        }
    }
}
