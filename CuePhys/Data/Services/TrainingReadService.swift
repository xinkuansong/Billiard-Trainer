import Foundation
import SwiftData
import Observation
import Combine

/// At most one main-actor notification job, even while a large import runs.
private final class TrainingReadRefreshSignal: @unchecked Sendable {
    private let lock = NSLock()
    private var queued = false
    private func take() -> Bool {
        lock.lock(); defer { lock.unlock() }
        guard !queued else { return false }
        queued = true; return true
    }
    private func release() { lock.lock(); queued = false; lock.unlock() }
    func enqueue(_ action: @escaping @MainActor @Sendable () -> Void) {
        guard take() else { return }
        Task { @MainActor in
            // Fixed deadline, never restarted by another batch.
            try? await Task.sleep(for: .milliseconds(100))
            self.release(); action()
        }
    }
}

/// Shared lifecycle and invalidation only. Pages own their typed results; observing
/// one property's change does not invalidate every consumer of this service.
@Observable @MainActor final class TrainingReadService {
    private(set) var generation: UInt64 = 0
    private(set) var sourceRevision: UInt64 = 0
    private(set) var memoryRevision: UInt64 = 0
    private(set) var localRevision: UInt64 = 0
    private(set) var readinessRevision: UInt64 = 0
    @ObservationIgnored private var legacyRepairReady = false
    private(set) var isPreparing = false
    private(set) var preparationFailed = false
    @ObservationIgnored private let container: ModelContainer
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var workerTask: Task<TrainingReadStore, Never>?
    @ObservationIgnored private var backfillTask: Task<Void, Never>?
    @ObservationIgnored private var replayCleanupTask: Task<Void, Never>?
    @ObservationIgnored private var readRetryTask: Task<Void, Never>?
    @ObservationIgnored private var lease: TrainingReadLease?
    @ObservationIgnored private var ownerKey = ""
    @ObservationIgnored private var active = false
    @ObservationIgnored private var subscriptions: Set<AnyCancellable> = []
    @ObservationIgnored private let overviewCache = TrainingReadCache<TrainingReadScope, TrainingOverviewRead>()
    @ObservationIgnored private let historyCache = TrainingReadCache<TrainingReadRequest, TrainingHistoryRead.Cached>(
        limits: .init(entries: 16, bytes: 4 * 1_024 * 1_024))
    @ObservationIgnored private let analyticsCache = TrainingReadCache<TrainingReadRequest, TrainingAnalyticsRead.Cached>(
        limits: .init(entries: 12, bytes: 4 * 1_024 * 1_024))

    struct Access: Sendable {
        let store: TrainingReadStore
        let lease: TrainingReadLease
        let generation: UInt64
    }

    init(container: ModelContainer, owner: CurrentOwnerContext, defaults: UserDefaults = .standard) {
        self.container = container; self.defaults = defaults
        generation = TrainingReadCommit.generation(in: container)
        sourceRevision = TrainingReadCommit.sourceGeneration(in: container)
        localRevision = TrainingReadCommit.localSourceGeneration(in: container)
        owner.$ownerKey.sink { [weak self] value in self?.setOwner(value) }.store(in: &subscriptions)
        let signal = TrainingReadRefreshSignal()
        NotificationCenter.default.publisher(for: TrainingReadCommit.didCommit)
            .sink { [weak self, weak container, signal] note in
                guard let expected = container, let changed = note.object as? ModelContainer, changed === expected else { return }
                if note.userInfo?["localSourceChanged"] as? Bool == true {
                    // User edits invalidate displayed values without the import throttle.
                    Task { @MainActor [weak self] in self?.refresh() }
                } else {
                    signal.enqueue { [weak self] in self?.refresh() }
                }
            }.store(in: &subscriptions)
    }

    private func setOwner(_ value: String) {
        guard value != ownerKey else { return }
        stop()
        ownerKey = value
        memoryRevision += 1
        preparationFailed = false
        if active { start() }
    }

    func setActive(_ value: Bool) {
        active = value
        if value { start() } else { stop() }
    }

    func handleMemoryPressure() {
        stop()
        memoryRevision += 1
        // Resume on the next foreground transition or an explicit visible request,
        // not immediately in the memory-warning callback.
    }

    func retry() { preparationFailed = false; if active { start() } }

    private func stop() {
        lease?.cancel(); lease = nil
        backfillTask?.cancel(); backfillTask = nil
        replayCleanupTask?.cancel(); replayCleanupTask = nil
        readRetryTask?.cancel(); readRetryTask = nil
        isPreparing = false
        legacyRepairReady = false
        let cache = overviewCache, history = historyCache, analytics = analyticsCache
        Task { await cache.removeAll(); await history.removeAll(); await analytics.removeAll() }
        if let workerTask {
            Task {
                let worker = await workerTask.value
                await worker.releaseCachedModels()
            }
        }
    }

    private func worker() async -> TrainingReadStore {
        if let workerTask { return await workerTask.value }
        let container = container
        let task = Task { await TrainingReadStore.make(container: container) }
        workerTask = task
        return await task.value
    }

    private func refresh() {
        generation = TrainingReadCommit.generation(in: container)
        sourceRevision = TrainingReadCommit.sourceGeneration(in: container)
        localRevision = TrainingReadCommit.localSourceGeneration(in: container)
        if active && !preparationFailed { start() }
    }

    private func start() {
        guard backfillTask == nil, active, !ownerKey.isEmpty else { return }
        let lease = self.lease ?? TrainingReadLease(ownerKey: ownerKey)
        self.lease = lease
        isPreparing = true
        backfillTask = Task { [weak self] in
            guard let self else { return }
            var retryAfterContention = false
            do {
                let worker = await self.worker()
                // A process-global preference cannot prove that this store (or
                // newly restored answers) was repaired. The bounded persisted
                // nil-session query is the authoritative completion evidence.
                while try await worker.repairLegacyCognitiveBatch(lease: lease) > 0 { await Task.yield() }
                try lease.withActive { }
                guard self.lease === lease else { return }
                self.legacyRepairReady = true
                self.readinessRevision &+= 1
                // The current month gets first discovery priority. Subsequent page
                // requests may explicitly prioritize their own visible interval.
                let preferred = Calendar.current.dateInterval(of: .month, for: Date())
                while true {
                    let report = try await worker.step(lease: lease, preferredRange: preferred)
                    if report.complete { break }
                    await Task.yield()
                }
                try lease.withActive { }
                guard self.lease === lease else { return }
                self.generation = TrainingReadCommit.generation(in: self.container)
                self.sourceRevision = TrainingReadCommit.sourceGeneration(in: self.container)
                self.localRevision = TrainingReadCommit.localSourceGeneration(in: self.container)
                self.preparationFailed = false
                self.startReplayCleanup(lease: lease)
            } catch is CancellationError { }
            catch TrainingReadStoreSession.Failure.staleContext {
                // Four fresh-context retries exhausted during live writes. This
                // is contention, not corrupt data. Yield before another batch.
                retryAfterContention = true
                do { try await Task.sleep(for: .milliseconds(100)) }
                catch { retryAfterContention = false }
            } catch {
                guard self.lease === lease else { return }
                self.preparationFailed = true
                print("[TrainingReadService] Background preparation failed; source data retained: \(error)")
            }
            guard self.lease === lease else { return }
            self.backfillTask = nil; self.isPreparing = false
            if retryAfterContention && self.active { self.start() }
        }
    }

    private func startReplayCleanup(lease: TrainingReadLease) {
        guard replayCleanupTask == nil, active, self.lease === lease else { return }
        replayCleanupTask = Task { [weak self] in
            guard let self else { return }
            defer { if self.lease === lease { self.replayCleanupTask = nil } }
            do {
                while true {
                    try lease.withActive { }
                    do {
                        let result = try await PracticeReplayMaintenance.step(container: self.container, lease: lease)
                        if result.complete { break }
                    } catch PracticeReplayMaintenance.Failure.stale {
                        // A foreground save won. Retry with fresh contexts and the
                        // last durable cursor; never overwrite its payload.
                        try await Task.sleep(for: .milliseconds(100))
                    }
                    await Task.yield()
                }
            } catch is CancellationError { }
            catch { print("[ReplayRetention] Background cleanup stopped; source retained: \(error)") }
        }
    }

    func access(ownerKey requested: String) async throws -> Access {
        guard active, requested == ownerKey else { throw CancellationError() }
        if lease == nil { start() }
        guard let lease else { throw CancellationError() }
        let worker = await worker()
        try lease.withActive { }
        guard requested == ownerKey, self.lease === lease else { throw CancellationError() }
        return .init(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container))
    }

    func validate(_ access: Access) throws {
        try access.lease.withActive { }
        guard access.lease === lease, access.generation == TrainingReadCommit.generation(in: container) else {
            throw TrainingReadCache<String, Int>.Failure.staleRevision
        }
    }

    /// Observed UI token plus the authoritative revision close the gap between
    /// a successful save and its queued main-actor notification.
    var currentLocalRevision: UInt64 {
        _ = localRevision
        return TrainingReadCommit.localSourceGeneration(in: container)
    }
    var refreshKey: String { "\(generation)|\(localRevision)|\(readinessRevision)|\(memoryRevision)" }

    func canRetain(scope: TrainingReadScope, local: UInt64, memory: UInt64) -> Bool {
        scope.ownerKey == ownerKey && memory == memoryRevision && local == currentLocalRevision
    }

    private func requireReady(_ access: Access, cognitive: Bool = false) async throws {
        guard legacyRepairReady else { throw CancellationError() }
        let ready = try await access.store.readiness(lease: access.lease, generation: access.generation)
        try validate(access)
        guard cognitive ? ready.cognitive : ready.training else { throw CancellationError() }
    }

    /// Contention is temporary unavailability, not damaged statistics. A single
    /// bounded wake-up lets visible pages retry even when maintenance leaves the
    /// business generation unchanged. Teardown cancels it with its owner lease.
    private func withReadContentionHandling<Value: Sendable>(
        _ operation: @MainActor () async throws -> Value) async throws -> Value {
        do { return try await operation() }
        catch TrainingReadStoreSession.Failure.staleContext {
            if readRetryTask == nil, active, let pendingLease = lease {
                readRetryTask = Task { [weak self] in
                    do { try await Task.sleep(for: .milliseconds(100)) }
                    catch { return }
                    guard let self, !Task.isCancelled, self.active, self.lease === pendingLease else { return }
                    self.readRetryTask = nil
                    self.readinessRevision &+= 1
                }
            }
            throw TrainingReadCacheFailure.staleRevision
        }
    }

    /// Hidden pages do not request work. Initial backfill stays visibly pending;
    /// neither missing summaries nor an undiscovered old store can publish zeroes.
    func overview(scope: TrainingReadScope) async throws -> TrainingOverviewRead {
        return try await withReadContentionHandling {
            let access = try await access(ownerKey: scope.ownerKey)
            try await requireReady(access)
            let value = try await overviewCache.value(for: scope, revision: access.generation) {
                let result = try await TrainingOverviewRead.load(store: access.store, lease: access.lease,
                                                               generation: access.generation, scope: scope)
                return .init(value: result, cost: result.estimatedBytes)
            }
            try validate(access)
            return value
        }
    }

    func historyMonth(scope: TrainingReadScope, range: DateInterval,
                      mapping: [String: String], revision: UInt64) async throws -> TrainingHistoryMonth {
        return try await withReadContentionHandling {
            let access = try await access(ownerKey: scope.ownerKey)
            guard revision == access.generation else { throw CancellationError() }
            try await requireReady(access)
            let key = TrainingReadRequest(scope: scope,
                purpose: .history(start: range.start, end: range.end, cursor: nil, limit: 0))
            let cached = try await historyCache.value(for: key, revision: revision) {
                let value = try await TrainingHistoryRead.month(store: access.store, lease: access.lease,
                    generation: revision, scope: scope, range: range, mapping: mapping)
                let dayBytes = value.days.count * 256
                let availabilityCount = value.availability.unreadable.count
                    + value.availability.allUnreadable.count
                    + value.availability.unreadableByDay.count
                let cost = 512 + dayBytes + availabilityCount * 128
                return TrainingReadCache<TrainingReadRequest, TrainingHistoryRead.Cached>.Loaded(
                    value: .month(value), cost: cost)
            }
            try validate(access)
            guard case .month(let value) = cached else { preconditionFailure("History cache purpose mismatch") }
            return value
        }
    }

    func historyDay(scope: TrainingReadScope, range: DateInterval, cursor: TrainingHistoryCursor?,
                    revision: UInt64, limit: Int = 64) async throws -> TrainingHistoryReadPage {
        return try await withReadContentionHandling {
            let access = try await access(ownerKey: scope.ownerKey)
            guard revision == access.generation else { throw CancellationError() }
            try await requireReady(access)
            let key = TrainingReadRequest(scope: scope,
                purpose: .history(start: range.start, end: range.end, cursor: cursor, limit: limit))
            let cached = try await historyCache.value(for: key, revision: revision) {
                let value = try await TrainingHistoryRead.day(store: access.store, lease: access.lease,
                    generation: revision, scope: scope, range: range, cursor: cursor, limit: limit)
                let cost = try value.rows.reduce(256) { $0 + 2 * (try JSONEncoder().encode($1).count) }
                return .init(value: .day(value), cost: cost)
            }
            try validate(access)
            guard case .day(let value) = cached else { preconditionFailure("History cache purpose mismatch") }
            return value
        }
    }

    func analytics(request: TrainingReadRequest, mapping: [String: String] = [:],
                   revision: UInt64) async throws -> TrainingAnalyticsRead.Cached {
        return try await withReadContentionHandling {
            let access = try await access(ownerKey: request.scope.ownerKey)
            guard revision == access.generation else { throw CancellationError() }
            let cognitive: Bool
            if case .cognitive = request.purpose { cognitive = true } else { cognitive = false }
            try await requireReady(access, cognitive: cognitive)
            if case .statistics = request.purpose { try await requireReady(access, cognitive: true) }
            let value = try await analyticsCache.value(for: request, revision: revision) {
                let scope = request.scope
                switch request.purpose {
                case .statistics(let start, let previousStart, let range):
                    let result = try await TrainingAnalyticsRead.statistics(store: access.store, lease: access.lease,
                        generation: revision, scope: scope, start: start, previousStart: previousStart,
                        range: range, mapping: mapping)
                    let strings = result.categoryScores.reduce(0) { $0 + $1.units.reduce(0) { $0 + $1.utf8.count * 2 + 64 } }
                    return .init(value: .statistics(result), cost: 4096 + strings + result.insights.cacheCost
                        + (result.categoryScores.count + result.categoryComparisons.count + result.durationBars.count) * 512)
                case .monthlyOverview(let start, let end):
                    let result = try await TrainingAnalyticsRead.monthly(store: access.store, lease: access.lease,
                        generation: revision, scope: scope, interval: .init(start: start, end: end))
                    return .init(value: .monthly(result), cost: 512)
                case .cognitive(let quizType, let cohort, let start):
                    let result = try await TrainingAnalyticsRead.cognitive(store: access.store, lease: access.lease,
                        generation: revision, scope: scope, start: start, quizType: quizType, cohort: cohort)
                    let points = result.overallTrend.count + result.cornerTrend.count + result.sideTrend.count
                    let strings = result.availableCohorts.reduce(0) { $0 + $1.utf8.count * 2 + 64 }
                    return .init(value: .cognitive(result), cost: 4096 + points * 128 + strings)
                default: preconditionFailure("Analytics request purpose mismatch")
                }
            }
            try validate(access)
            return value
        }
    }

    /// Called by the page immediately before assigning state, with no await
    /// between this check and publication. A save can precede its UI notification.
    func validateOverviewPublication(ownerKey requested: String, generation expected: UInt64,
                                     memoryRevision expectedMemory: UInt64) throws {
        guard active, requested == ownerKey, expectedMemory == memoryRevision,
              expected == TrainingReadCommit.generation(in: container), let lease else {
            throw CancellationError()
        }
        try lease.withActive { }
    }
}
