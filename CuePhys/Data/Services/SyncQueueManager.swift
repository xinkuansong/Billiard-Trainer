import Foundation
import SwiftData

/// 同步队列真正需要的窄接口（v36 W2）：上传一条训练、上传一条角度成绩、删除服务端训练副本。
/// 抽出它是为了让队列的 operation 分发与失败分类可单测而不必真打服务器；
/// 生产实现是 `BackendSyncService.shared` 的薄包装。
protocol SyncBackend: Sendable {
    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws
    func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws
    func deleteSession(clientId: String, accountID: String) async throws
}

struct LiveSyncBackend: SyncBackend {
    var service: BackendSyncService = .shared

    func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {
        try await service.uploadSession(dto, accountID: accountID)
    }

    func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws {
        try await service.uploadAngleTest(dto, accountID: accountID)
    }

    func deleteSession(clientId: String, accountID: String) async throws {
        try await service.deleteSession(clientId: clientId, accountID: accountID)
    }
}

@MainActor
final class SyncQueueManager: ObservableObject {

    static let shared = SyncQueueManager()
    private init() {}

    private var context: ModelContext?
    // SwiftData contexts do not retain their container on every supported runtime.
    private var retainedContainer: ModelContainer?
    private var enqueueTasks: [UUID: Task<Void, Never>] = [:]

    /// 队列使用的后端。生产为 `LiveSyncBackend`；单测注入 mock（完成标准禁止真打服务器）。
    var backend: SyncBackend = LiveSyncBackend()

    func configure(context: ModelContext) {
        self.retainedContainer = context.container
        self.context = context
    }

    // MARK: - Enqueue

    func enqueue(entityType: String, entityId: UUID, operation: String,
                 ownerKey: String? = nil) {
        guard let context else { return }
        let resolvedOwner = ownerKey ?? CurrentOwnerContext.shared.ownerKey
        let container = context.container
        if !TrainingWriteAdmission.ownsAdmission(in: container) {
            // Freeze both ownership and the context. A later account switch must
            // not relabel backup work belonging to an already saved local record.
            let ticket = UUID()
            enqueueTasks[ticket] = Task { [self] in
                defer { enqueueTasks[ticket] = nil }
                do {
                    try await TrainingWriteAdmission.perform(in: container) {
                        enqueueAdmitted(entityType: entityType, entityId: entityId,
                            operation: operation, ownerKey: resolvedOwner, context: context)
                    }
                } catch {
                    PracticeRecoveryDiagnostics.record(error, stage: "sync.enqueueAdmission")
                }
            }
            return
        }
        enqueueAdmitted(entityType: entityType, entityId: entityId,
                        operation: operation, ownerKey: resolvedOwner, context: context)
    }

    private func enqueueAdmitted(entityType: String, entityId: UUID, operation: String,
                                 ownerKey: String, context: ModelContext) {
        let item = SyncPendingItem(entityType: entityType, entityId: entityId,
                                   operation: operation, ownerKey: ownerKey)
        context.insert(item)
        do {
            try context.saveTrainingChanges()
        } catch {
            // 静默吞这里等于「同步项凭空消失」（FL-029）。没有可自动恢复的路径，
            // 至少让失败可定位：下次入队/保存成功时未落盘的项会一并写入。
            print("[SyncQueue] 入队保存失败 entityType=\(entityType) entityId=\(entityId) " +
                  "operation=\(operation) error=\(error)")
        }
    }

    // MARK: - Process Queue

    /// Only successful operations leave the queue. Rejections remain available for
    /// retry after a server/client fix; dropping them silently loses backup work.
    private enum ItemOutcome {
        case succeeded
        case localContention
        case permanentFailure(String)
        case retryLater(String)
    }

    struct UploadSummary {
        var failedItems = 0
    }

    @discardableResult
    func processQueue(authState: AuthState, shouldContinue: () -> Bool = { true },
                      persist: (ModelContext) throws -> Void = { try $0.save() }) async -> UploadSummary {
        var summary = UploadSummary()
        // Enqueues requested before this pass must be visible to its query.
        // This wait yields MainActor and does not hold a database permit.
        for task in Array(enqueueTasks.values) { await task.value }
        guard shouldContinue(), authState.cloudSyncEnabled else { return summary }
        guard authState.isLoggedIn, let userID = authState.currentUser?.id else { return summary }
        guard let context else { summary.failedItems += 1; return summary }
        let choice = authState.syncChoiceRevision
        let session = authState.sessionGeneration
        let ownerKey = OwnerKey.account(userID)

        let descriptor = FetchDescriptor<SyncPendingItem>(
            predicate: #Predicate { $0.ownerKey == ownerKey },
            sortBy: [SortDescriptor(\.createdAt)]
        )
        let pending: [SyncPendingItem]
        do {
            pending = try context.fetch(descriptor)
        } catch {
            // 取不出队列 = 整条同步链路静默停摆，必须留痕（FL-029）。
            print("[SyncQueue] 读取待同步队列失败 error=\(error)")
            summary.failedItems += 1
            return summary
        }
        guard !pending.isEmpty else { return summary }

        var completedIDs = Set<UUID>()
        for item in pending {
            guard shouldContinue(), authState.cloudSyncEnabled, authState.syncChoiceRevision == choice, authState.sessionGeneration == session,
                  authState.isLoggedIn, authState.currentUser?.id == userID else { break }
            let outcome = await process(item, accountID: userID, context: context)
            guard shouldContinue(), authState.cloudSyncEnabled, authState.syncChoiceRevision == choice, authState.sessionGeneration == session,
                  authState.isLoggedIn, authState.currentUser?.id == userID else { break }
            switch outcome {
            case .succeeded:
                completedIDs.insert(item.id)
            case .localContention:
                // No request was sent. Leave the item for the coordinator's pending-work pass.
                continue
            case .permanentFailure(let reason):
                summary.failedItems += 1
                print("[SyncQueue] 请求被拒绝，保留队列项 entityType=\(item.entityType) " +
                      "entityId=\(item.entityId) operation=\(item.operation) \(reason)")
            case .retryLater(let reason):
                summary.failedItems += 1
                print("[SyncQueue] 暂时失败，保留重试 entityType=\(item.entityType) " +
                      "entityId=\(item.entityId) operation=\(item.operation) \(reason)")
            }
        }

        guard !completedIDs.isEmpty else { return summary }
        do {
          let completed = Array(completedIDs)
          for offset in stride(from: 0, to: completed.count, by: 64) {
            let ids = Array(completed[offset..<min(offset + 64, completed.count)])
            try await TrainingWriteAdmission.perform(in: context.container, priority: .background) {
                guard shouldContinue(), authState.cloudSyncEnabled, authState.syncChoiceRevision == choice, authState.sessionGeneration == session,
                      authState.isLoggedIn, authState.currentUser?.id == userID else { throw CancellationError() }
                // Refetch after admission: another pass or an owner transfer may
                // have removed/reassigned an item while the request was in flight.
                // Dequeue owns its context. Failed deletes can be rolled back
                // without touching drafts registered by any foreground editor.
                let queueContext = ModelContext(context.container)
                queueContext.autosaveEnabled = false
                let rows = try queueContext.fetch(FetchDescriptor<SyncPendingItem>(
                    predicate: #Predicate { $0.ownerKey == ownerKey && ids.contains($0.id) }))
                guard !rows.isEmpty else { return }
                for row in rows { queueContext.deleteTrainingModel(row) }
                do { try TrainingReadCommit.save(queueContext, persist: persist) }
                catch {
                    queueContext.rollback()
                    throw error
                }
            }
          }
        } catch is CancellationError {
            // Leave the persisted work available for the next authorized pass.
        } catch {
            // 出队没落盘 ⇒ 下次激活会重复上传。上传端点按 clientId upsert、删除端点幂等，
            // 重复不产生脏数据，但必须能看见，否则队列「删不掉」会变成无声的死循环。
            print("[SyncQueue] 队列出队保存失败，本轮出队未落盘（下次激活会重跑）error=\(error)")
            summary.failedItems += 1
        }
        return summary
    }

    private func process(_ item: SyncPendingItem, accountID: String,
                         context: ModelContext) async -> ItemOutcome {
        switch (item.entityType, item.operation) {
        case (SyncEntityType.trainingSession, SyncOperation.delete):
            return await deleteTrainingSession(clientId: item.entityId, accountID: accountID)
        case (SyncEntityType.trainingSession, _):
            return await uploadTrainingSession(clientId: item.entityId, accountID: accountID,
                                               context: context)
        case (SyncEntityType.angleTestResult, SyncOperation.delete):
            // 客户端目前没有单条角度成绩的删除入口（v36 W2 走查确认），后端也没有对应端点。
            // Unsupported work is retained and reported rather than silently discarded.
            return .permanentFailure("AngleTestResult 删除同步未实现")
        case (SyncEntityType.angleTestResult, _):
            return await uploadAngleTest(clientId: item.entityId, accountID: accountID,
                                         context: context)
        default:
            return .permanentFailure("未知 entityType，无处理路径")
        }
    }

    private func uploadTrainingSession(clientId: UUID, accountID: String,
                                       context: ModelContext) async -> ItemOutcome {
        let ownerKey = OwnerKey.account(accountID)
        var descriptor = FetchDescriptor<TrainingSession>(
            predicate: #Predicate { $0.id == clientId && $0.ownerKey == ownerKey }
        )
        descriptor.fetchLimit = 1
        // 实体已不在本地 ⇒ 它在入队之后被删除了。此时 create/update 项无内容可传，
        // 直接出队；服务端副本由随后那条（createdAt 更晚的）delete 项负责清理，
        // 而删除端点对「服务端本就没有」也返回 2xx，故两种顺序都收敛到正确结果。
        let stamp = TrainingReadCommit.readStamp(in: context.container)
        guard !stamp.writing else { return .localContention }
        do {
            let reader = ModelContext(context.container); reader.autosaveEnabled = false
            let value = try reader.fetch(descriptor).first.map { TrainingSessionDTO(from: $0) }
            guard TrainingReadCommit.readStamp(in: context.container) == stamp else {
                return .localContention
            }
            guard let dto = value else { return .succeeded }
            try await backend.uploadSession(dto, accountID: accountID)
            return .succeeded
        } catch {
            return classify(error)
        }
    }

    private func uploadAngleTest(clientId: UUID, accountID: String,
                                 context: ModelContext) async -> ItemOutcome {
        let ownerKey = OwnerKey.account(accountID)
        var descriptor = FetchDescriptor<AngleTestResult>(
            predicate: #Predicate { $0.id == clientId && $0.ownerKey == ownerKey }
        )
        descriptor.fetchLimit = 1
        // 同 `uploadTrainingSession`：本地已删除 ⇒ 无内容可传，出队。
        let stamp = TrainingReadCommit.readStamp(in: context.container)
        guard !stamp.writing else { return .localContention }
        do {
            let reader = ModelContext(context.container); reader.autosaveEnabled = false
            let value = try reader.fetch(descriptor).first.map { AngleTestDTO(from: $0) }
            guard TrainingReadCommit.readStamp(in: context.container) == stamp else {
                return .localContention
            }
            guard let dto = value else { return .succeeded }
            try await backend.uploadAngleTest(dto, accountID: accountID)
            return .succeeded
        } catch {
            return classify(error)
        }
    }

    /// delete 项不回查实体：实体已被删除，回查必然落空。payload 只需 clientId。
    private func deleteTrainingSession(clientId: UUID, accountID: String) async -> ItemOutcome {
        do {
            try await backend.deleteSession(clientId: clientId.uuidString, accountID: accountID)
            return .succeeded
        } catch {
            return classify(error)
        }
    }

    /// 失败分类（v36 Q4）：只有「服务端明确拒绝且重试不会改变结果」才算永久失败。
    /// - 4xx：请求本身有问题（如字段非法），保留并报告，等待客户端/服务端修复。
    ///   例外 401 / 408 / 429：分别是 token 过期、超时、限流，都会随时间/重新登录恢复 ⇒ 保留。
    /// - 5xx / 网络错误 / 解码失败：服务端或链路问题，可能自愈 ⇒ 保留重试。
    private func classify(_ error: Error) -> ItemOutcome {
        if case AppError.serverError(let statusCode, _) = error,
           Self.isPermanentStatus(statusCode) {
            return .permanentFailure(Self.failureDiagnostic(error))
        }
        return .retryLater(Self.failureDiagnostic(error))
    }

    /// Server bodies and localized error descriptions can contain private user input.
    static func failureDiagnostic(_ error: Error) -> String {
        if case AppError.serverError(let status, _) = error { return "status=\(status)" }
        if let transport = error as? URLError { return "urlError=\(transport.code.rawValue)" }
        return "errorType=\(String(describing: type(of: error)))"
    }

    private static func isPermanentStatus(_ statusCode: Int) -> Bool {
        guard (400..<500).contains(statusCode) else { return false }
        return ![401, 408, 429].contains(statusCode)
    }

    // MARK: - Queue Count (for UI badges)

    enum QueueFailure: Error { case notConfigured }

    /// A failed read is not an empty queue. Read only durable work and leave any
    /// foreground editor's unsaved changes untouched.
    func durablePendingCount(ownerKey: String) throws -> Int {
        guard let context else { throw QueueFailure.notConfigured }
        let reader = ModelContext(context.container); reader.autosaveEnabled = false
        return try reader.fetchCount(FetchDescriptor<SyncPendingItem>(
            predicate: #Predicate { $0.ownerKey == ownerKey }))
    }

    func pendingCount(ownerKey: String? = nil) -> Int {
        guard let context else { return 0 }
        let resolvedOwner = ownerKey ?? CurrentOwnerContext.shared.ownerKey
        let descriptor = FetchDescriptor<SyncPendingItem>(
            predicate: #Predicate { $0.ownerKey == resolvedOwner }
        )
        return (try? context.fetchCount(descriptor)) ?? 0
    }
}
