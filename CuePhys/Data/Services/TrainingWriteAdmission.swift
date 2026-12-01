import Foundation
import SwiftData

/// Admission coordinates transactions, not ModelContexts. A suspended caller
/// resumes on its own actor and executes a synchronous transaction there.
/// Locks protect only queue bookkeeping; no database work runs under these locks.
enum TrainingWriteAdmission {
    enum Priority: Sendable { case foreground, background }

    private final class Ticket: @unchecked Sendable {
        let id = UUID()
        let priority: Priority
        var cancelled = false
        var continuation: CheckedContinuation<Void, Error>?
        init(priority: Priority) { self.priority = priority }
    }
    private final class Gate: @unchecked Sendable {
        weak var container: ModelContainer?
        private let lock = NSLock()
        private var active: UUID?
        private var waiting: [Ticket] = []
        init(container: ModelContainer) { self.container = container }

        func acquire(_ ticket: Ticket) async throws {
            try await withTaskCancellationHandler {
                try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
                    lock.lock()
                    if ticket.cancelled {
                        lock.unlock(); continuation.resume(throwing: CancellationError())
                    } else if active == nil {
                        active = ticket.id
                        lock.unlock(); continuation.resume()
                    } else {
                        ticket.continuation = continuation
                        waiting.append(ticket)
                        lock.unlock()
                    }
                }
            } onCancel: { self.cancel(ticket) }
        }

        private func cancel(_ ticket: Ticket) {
            lock.lock()
            ticket.cancelled = true
            let continuation = ticket.continuation
            ticket.continuation = nil
            waiting.removeAll { $0 === ticket }
            lock.unlock()
            continuation?.resume(throwing: CancellationError())
        }

        func release(_ ticket: Ticket) {
            lock.lock()
            precondition(active == ticket.id)
            let next: Ticket?
            if waiting.isEmpty { next = nil; active = nil }
            else {
                let index = waiting.firstIndex { $0.priority == .foreground } ?? 0
                next = waiting.remove(at: index)
                active = next?.id
            }
            let continuation = next?.continuation
            next?.continuation = nil
            lock.unlock()
            continuation?.resume()
        }

        func owns(_ ticket: Ticket) -> Bool {
            lock.lock(); defer { lock.unlock() }
            return active == ticket.id
        }
        var queuedCount: Int {
            lock.lock(); defer { lock.unlock() }
            return waiting.count
        }
    }

    private struct Permit: Sendable {
        let container: ObjectIdentifier
        let actorID: ObjectIdentifier?
        let gate: Gate
        let ticket: Ticket
    }
    @TaskLocal private static var permit: Permit?
    private static let registryLock = NSLock()
    private static var gates: [ObjectIdentifier: Gate] = [:]

    private static func gate(for container: ModelContainer) -> Gate {
        registryLock.lock(); defer { registryLock.unlock() }
        gates = gates.filter { $0.value.container != nil }
        let id = ObjectIdentifier(container)
        if let gate = gates[id] { return gate }
        let gate = Gate(container: container); gates[id] = gate
        return gate
    }

    static func ownsAdmission(in container: ModelContainer,
                              isolation: isolated (any Actor)? = #isolation) -> Bool {
        guard let permit, permit.container == ObjectIdentifier(container),
              permit.actorID == isolation.map(ObjectIdentifier.init) else { return false }
        return permit.gate.owns(permit.ticket)
    }

    /// The body cannot suspend. Contexts/models captured by it never leave the
    /// caller's isolation; only the ticket crosses the asynchronous wait.
    static func perform<T>(in container: ModelContainer, priority: Priority = .foreground,
                           isolation: isolated (any Actor)? = #isolation,
                           _ body: () throws -> T) async throws -> T {
        try Task.checkCancellation()
        if ownsAdmission(in: container) { return try body() }
        let gate = gate(for: container), ticket = Ticket(priority: priority)
        try await gate.acquire(ticket)
        defer { gate.release(ticket) }
        try Task.checkCancellation()
        return try $permit.withValue(.init(container: ObjectIdentifier(container),
            actorID: isolation.map(ObjectIdentifier.init), gate: gate, ticket: ticket)) {
            try body()
        }
    }

    /// Explicit actor handoff after external authorization. The synchronous
    /// transaction receives its isolated owner, never a captured foreign context.
    /// No lock/SQLite transaction is open during validation or executor hopping.
    static func performOnActor<A: Actor, T: Sendable>(in container: ModelContainer,
        actor: A, priority: Priority = .background,
        validate: @Sendable () async throws -> Void,
        publish: (@MainActor @Sendable (T) -> Void)? = nil,
        _ body: @Sendable (isolated A) throws -> T) async throws -> T {
        try Task.checkCancellation()
        let gate = gate(for: container), ticket = Ticket(priority: priority)
        try await gate.acquire(ticket)
        defer { gate.release(ticket) }
        try Task.checkCancellation()
        try await validate()
        try Task.checkCancellation()
        return try await $permit.withValue(.init(container: ObjectIdentifier(container),
            actorID: ObjectIdentifier(actor), gate: gate, ticket: ticket)) {
            let result = try await body(actor)
            // SQLite has committed and released its locks. Keep asynchronous
            // admission until UI-owned instances receive the immutable result,
            // so a subsequent writer cannot publish before this one.
            if let publish { await publish(result) }
            return result
        }
    }

    // Deterministic queue synchronization for concurrency tests; no model access.
    static func queuedCount(in container: ModelContainer) -> Int { gate(for: container).queuedCount }
}
