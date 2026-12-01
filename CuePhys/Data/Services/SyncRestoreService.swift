import Foundation
import SwiftData
import Combine

// MARK: - 服务端记录信封

/// 服务端记录 = 既有 DTO（W1 定稿，本轮不改其字段集）+ Mongoose `timestamps: true`
/// 自动维护的 `updatedAt`。增量锚点必须用**服务端时钟**：后端 GET 过滤的是
/// `updatedAt > after`，若拿客户端时钟当锚点，客户端快于服务端时会永久漏掉
/// 那段时间差内落库的记录（且没有任何报错，属静默丢数据）。
///
/// 用外层信封而不是给 DTO 加字段：`updatedAt` 是传输层元数据，不属于业务 DTO，
/// 且本批红线明令不改 DTO 字段集。
struct SyncedRecord<Payload: Decodable>: Decodable {
    let payload: Payload
    /// 旧后端/未来精简响应可能没有它。缺失时不推进锚点（宁可下次重拉，不可跳过）。
    let updatedAt: Date?

    private enum CodingKeys: String, CodingKey { case updatedAt }

    init(payload: Payload, updatedAt: Date?) { self.payload = payload; self.updatedAt = updatedAt }

    init(from decoder: Decoder) throws {
        payload = try Payload(from: decoder)
        let c = try decoder.container(keyedBy: CodingKeys.self)
        updatedAt = try c.decodeIfPresent(Date.self, forKey: .updatedAt)
    }
}

extension SyncedRecord: Sendable where Payload: Sendable {}

extension SyncedRecord: Sendable where Payload: Sendable {}

struct SyncRestorePage<Payload: Decodable & Sendable>: Decodable, Sendable {
    let items: [SyncedRecord<Payload>]
    let nextCursor: String?
}

protocol SyncRestoreBackend: Sendable {
    func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>]
    func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>]
    func sessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO>
    func anglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO>
}

// Compatibility for value-only fixtures. The live adapter always uses real pages.
extension SyncRestoreBackend {
    func sessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
        guard cursor == nil else { throw URLError(.badServerResponse) }
        return try await .init(items: fetchSessions(after: after, accountID: accountID), nextCursor: nil)
    }
    func anglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
        guard cursor == nil else { throw URLError(.badServerResponse) }
        return try await .init(items: fetchAngleTests(after: after, accountID: accountID), nextCursor: nil)
    }
}
struct LiveSyncRestoreBackend: SyncRestoreBackend {
    var service: BackendSyncService = .shared
    func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
        try await service.fetchSessionsAfter(after, accountID: accountID)
    }
    func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] {
        try await service.fetchAngleTestsAfter(after, accountID: accountID)
    }
    func sessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
        try await service.fetchSessionPage(after: after, cursor: cursor, accountID: accountID)
    }
    func anglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
        try await service.fetchAnglePage(after: after, cursor: cursor, accountID: accountID)
    }
}

/// Page backpressure + bounded background transactions. Local IDs always win;
/// pending local deletes are checked again inside each admitted transaction.
@MainActor final class SyncRestoreService: ObservableObject {
    static let shared = SyncRestoreService()
    private init() {}
    private var container: ModelContainer?
    private weak var foregroundContext: ModelContext?
    private var leases: [UUID: TrainingReadLease] = [:]
    var backend: SyncRestoreBackend = LiveSyncRestoreBackend()
    var defaults: UserDefaults = .standard
    var limits = SyncRestoreWorker.Limits()
    var persist: @Sendable (ModelContext) throws -> Void = { try $0.save() }
    // Bounded aggregate instrumentation; never retains DTOs, models or all batches.
    private(set) var metrics = Metrics()
    struct Metrics {
        var pages = 0, batches = 0, commits = 0, processed = 0, inserted = 0, queries = 0
        var estimatedBytes = 0, maxBatchBytes = 0, maxBatchRecords = 0
        var maxBatchSeconds: TimeInterval = 0
        mutating func append(_ result: SyncRestoreWorker.Result) {
            batches += 1; processed += result.processed; inserted += result.inserted; queries += result.queries
            if result.inserted > 0 { commits += 1 }
            estimatedBytes += result.bytes; maxBatchBytes = max(maxBatchBytes, result.bytes)
            maxBatchRecords = max(maxBatchRecords, result.processed); maxBatchSeconds = max(maxBatchSeconds, result.seconds)
        }
    }
    enum Mode { case full, incremental }
    struct RestoreSummary: Equatable {
        var insertedSessions = 0, skippedSessions = 0, insertedAngleTests = 0, skippedAngleTests = 0
        var failedSessions = false, failedAngleTests = false
        var wasCancelled = false
        var hasFailures: Bool { failedSessions || failedAngleTests || wasCancelled }
    }
    enum AnchorKind: String { case sessions, angleTests }
    func configure(context: ModelContext) { cancelActiveRestores(); container = context.container; foregroundContext = context }
    func cancelActiveRestores() { leases.values.forEach { $0.cancel() } }
    private func anchorKey(_ kind: String, userId: String) -> String { "sync.restore.anchor.\(kind).\(userId)" }
    func anchor(_ kind: AnchorKind, userId: String) -> Date? {
        let raw = defaults.double(forKey: anchorKey(kind.rawValue, userId: userId))
        return raw > 0 ? Date(timeIntervalSince1970: raw) : nil
    }
    func clearAnchors(userId: String) {
        for kind in [AnchorKind.sessions, .angleTests] { defaults.removeObject(forKey: anchorKey(kind.rawValue, userId: userId)) }
    }
    private func advanceAnchor(_ maximum: Date?, missing: Bool, kind: AnchorKind, userId: String) {
        // Even one record without a server timestamp prevents advancing over it.
        guard !missing, let maximum else { return }
        if maximum > (anchor(kind, userId: userId) ?? .distantPast) {
            defaults.set(maximum.timeIntervalSince1970, forKey: anchorKey(kind.rawValue, userId: userId))
        }
    }

    @discardableResult
    func restore(userId: String, mode: Mode, expectedOwnerContext: CurrentOwnerContext? = nil,
                 shouldContinue: @escaping @MainActor @Sendable () -> Bool = { true }) async -> RestoreSummary {
        var summary = RestoreSummary()
        guard shouldContinue(), !Task.isCancelled else { return summary }
        guard let container else { summary.failedSessions = true; summary.failedAngleTests = true; return summary }
        let owner = OwnerKey.account(userId), id = UUID()
        let lease = TrainingReadLease(ownerKey: owner)
        leases[id] = lease; metrics = Metrics()
        defer { lease.cancel(); leases.removeValue(forKey: id) }
        let authorize: @MainActor @Sendable () -> Bool = {
            shouldContinue() && (expectedOwnerContext == nil || expectedOwnerContext?.ownerKey == owner)
        }
        guard authorize() else { return summary }
        var observers = Set<AnyCancellable>()
        if let expectedOwnerContext {
            expectedOwnerContext.$ownerKey.sink { if $0 != owner { lease.cancel() } }.store(in: &observers)
        }
        // Synchronous revocation closes the gap between actor validation and save.
        for name in [Notification.Name.didChangeCloudSync, .authSessionInvalidated] {
            NotificationCenter.default.publisher(for: name).sink { _ in lease.cancel() }.store(in: &observers)
        }
        defer { withExtendedLifetime(observers) {} }
        let backend = self.backend, persist = self.persist, initialLimits = limits
        for kind in [AnchorKind.sessions, .angleTests] {
            do {
                try lease.withActive { }
                guard authorize() else { throw CancellationError() }
                let after = mode == .full ? nil : anchor(kind, userId: userId)
                var cursor: String?, seen = Set<String>(), maximum: Date?, missing = false
                var batchLimits = initialLimits
                repeat {
                    try lease.withActive { }
                    guard authorize() else { throw CancellationError() }
                    let next: String?
                    if kind == .sessions {
                        let page = try await backend.sessionPage(after: after, cursor: cursor, accountID: userId)
                        next = page.nextCursor
                        if page.items.isEmpty && next != nil { throw URLError(.badServerResponse) }
                        try validateCursor(next, seen: &seen)
                        metrics.pages += 1
                        var offset = 0
                        while offset < page.items.count {
                            try lease.withActive { }
                            guard authorize() else { throw CancellationError() }
                            let ids = Set(page.items[offset...].prefix(max(1, batchLimits.records)).compactMap { UUID(uuidString: $0.payload.clientId) })
                            let result = try await retryPreparedBatch {
                                let worker = await SyncRestoreWorker.make(container: container)
                                return try await worker.sessions(page.items[offset...], limits: batchLimits,
                                    lease: lease, authorize: {
                                        try self.validateBatch(ids: ids, entity: "TrainingSession", lease: lease, authorize: authorize)
                                    }, persist: persist)
                            }
                            offset += result.processed; summary.insertedSessions += result.inserted; summary.skippedSessions += result.skipped
                            metrics.append(result); adapt(&batchLimits, result: result)
                        }
                        observeDates(page.items.map(\.updatedAt), maximum: &maximum, missing: &missing)
                    } else {
                        let page = try await backend.anglePage(after: after, cursor: cursor, accountID: userId)
                        next = page.nextCursor
                        if page.items.isEmpty && next != nil { throw URLError(.badServerResponse) }
                        try validateCursor(next, seen: &seen)
                        metrics.pages += 1
                        var offset = 0
                        while offset < page.items.count {
                            try lease.withActive { }
                            guard authorize() else { throw CancellationError() }
                            let ids = Set(page.items[offset...].prefix(max(1, batchLimits.records)).compactMap { UUID(uuidString: $0.payload.clientId) })
                            let result = try await retryPreparedBatch {
                                let worker = await SyncRestoreWorker.make(container: container)
                                return try await worker.angles(page.items[offset...], limits: batchLimits,
                                    lease: lease, authorize: {
                                        try self.validateBatch(ids: ids, entity: "AngleTestResult", lease: lease, authorize: authorize)
                                    }, persist: persist)
                            }
                            offset += result.processed; summary.insertedAngleTests += result.inserted; summary.skippedAngleTests += result.skipped
                            metrics.append(result); adapt(&batchLimits, result: result)
                        }
                        observeDates(page.items.map(\.updatedAt), maximum: &maximum, missing: &missing)
                    }
                    cursor = next
                } while cursor != nil
                try lease.withActive { }
                guard authorize() else { throw CancellationError() }
                advanceAnchor(maximum, missing: missing, kind: kind, userId: userId)
                if (kind == .sessions ? summary.insertedSessions : summary.insertedAngleTests) > 0 {
                    NotificationCenter.default.post(name: .didRestoreAccountData, object: owner)
                }
            } catch is CancellationError { summary.wasCancelled = true; break }
            catch {
                if kind == .sessions { summary.failedSessions = true } else { summary.failedAngleTests = true }
                PracticeRecoveryDiagnostics.record(error, stage: "restore.\(kind.rawValue)")
            }
        }
        return summary
    }
    /// A foreground source change can invalidate off-gate existence reads. Retry
    /// this same uncommitted slice on a new context; never advance its offset or
    /// reuse registered objects from the stale attempt. Sustained contention is
    /// reported as a failed partial restore with its previous anchor retained.
    private func retryPreparedBatch(_ work: () async throws -> SyncRestoreWorker.Result) async throws -> SyncRestoreWorker.Result {
        for attempt in 0..<4 {
            do { return try await work() }
            catch SyncRestoreWorker.Failure.stalePreparation {
                if attempt == 3 { throw SyncRestoreWorker.Failure.stalePreparation }
                try Task.checkCancellation()
                await Task.yield()
            }
        }
        throw SyncRestoreWorker.Failure.stalePreparation
    }
    private enum Failure: Error { case uncommittedIdentity }
    private func validateBatch(ids: Set<UUID>, entity: String, lease: TrainingReadLease,
                               authorize: @MainActor () -> Bool) throws {
        guard authorize() else { lease.cancel(); throw CancellationError() }
        try lease.withActive { }
        guard let context = foregroundContext else { return }
        let deleted = Set(context.deletedModelsArray.map(\.persistentModelID))
        for model in context.insertedModelsArray where !deleted.contains(model.persistentModelID) {
            if entity == "TrainingSession", let row = model as? TrainingSession,
               row.ownerKey == lease.ownerKey, ids.contains(row.id) { throw Failure.uncommittedIdentity }
            if entity == "AngleTestResult", let row = model as? AngleTestResult,
               row.ownerKey == lease.ownerKey, ids.contains(row.id) { throw Failure.uncommittedIdentity }
        }
    }
    private func validateCursor(_ cursor: String?, seen: inout Set<String>) throws {
        if let cursor, cursor.isEmpty || !seen.insert(cursor).inserted { throw URLError(.badServerResponse) }
    }
    private func observeDates(_ dates: [Date?], maximum: inout Date?, missing: inout Bool) {
        for date in dates {
            if let date { maximum = max(maximum ?? .distantPast, date) } else { missing = true }
        }
    }
    private func adapt(_ limits: inout SyncRestoreWorker.Limits, result: SyncRestoreWorker.Result) {
        if result.seconds > limits.seconds { limits.records = max(1, min(limits.records - 1, result.processed / 2)) }
        else if result.seconds < limits.seconds / 2 { limits.records = min(self.limits.records, limits.records + 1) }
    }
}
