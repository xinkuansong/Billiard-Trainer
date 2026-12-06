import Foundation
import SwiftData

@MainActor
final class LocalAngleTestRepository: AngleTestRepositoryProtocol {
    private let context: ModelContext
    private let sessionRecorder: CognitiveSessionRecorder
    private let ownerContext: CurrentOwnerContext

    init(context: ModelContext, ownerContext: CurrentOwnerContext? = nil) {
        self.context = context
        let resolvedOwnerContext = ownerContext ?? .shared
        self.ownerContext = resolvedOwnerContext
        self.sessionRecorder = CognitiveSessionRecorder(context: context,
                                                        ownerContext: resolvedOwnerContext)
    }

    /// 落库同时把成绩归入 `kind="cognitive"` 会话（契约 §5.3）。
    /// 这里是「练」分区 4 个写入点（角度预测 / 2D·3D 角度 / 瞄准点 / 2D·3D 瞄准点）
    /// 的唯一收敛处，故归属逻辑放在此处而非逐个 VM。
    /// 已带 `sessionId` 的成绩（保存失败后重试）保持原归属不变。
    func save(_ result: AngleTestResult) async throws {
        let ownerKey = ownerContext.ownerKey
        try await TrainingWriteAdmission.perform(in: context.container) {
            guard self.ownerContext.ownerKey == ownerKey else { throw CancellationError() }
            try saveAdmitted(result, ownerKey: ownerKey)
        }
    }

    private func saveAdmitted(_ result: AngleTestResult, ownerKey: String) throws {
        if result.trainingMetadata?.project != nil {
            guard result.ownerKey == ownerKey else { throw TrainingQuotaLedger.Failure.unreadable }
            let id = result.id
            if let existing = try context.fetch(FetchDescriptor<AngleTestResult>(predicate: #Predicate { $0.id == id })).first {
                guard existing.ownerKey == ownerKey else { throw TrainingQuotaLedger.Failure.unreadable }
                // A failed save can leave an inserted model in this context. Flush it
                // before acknowledging the durable pending-answer receipt.
                try saveWithUploadIntents(answerID: id, sessionID: existing.sessionId, ownerKey: ownerKey)
                return
            }
        } else { result.ownerKey = ownerKey }
        // 会话新建、或复用会话时时长跨过一分钟边界，都要（重新）入队——
        // 否则服务端只会拿到第一题时刻的时长，永远停在 1 分钟。
        // POST /training-sessions 按 clientId upsert，重复入队是幂等的。
        var sessionIdToUpload: UUID? = result.sessionId
        if result.sessionId == nil {
            let resolution = try sessionRecorder.resolveSession(for: result)
            result.sessionId = resolution.session.id
            if resolution.needsUpload { sessionIdToUpload = resolution.session.id }
        }

        context.insert(result)
        // A retry may already carry sessionId from a failed first save. Include
        // its parent again so that both records are recoverably queued.
        try saveWithUploadIntents(answerID: result.id,
            sessionID: sessionIdToUpload, ownerKey: ownerKey)
    }

    private func saveWithUploadIntents(answerID: UUID, sessionID: UUID?, ownerKey: String) throws {
        var pending = [SyncPendingItem(entityType: SyncEntityType.angleTestResult,
            entityId: answerID, operation: SyncOperation.create, ownerKey: ownerKey)]
        if let sessionID {
            pending.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession,
                entityId: sessionID, operation: SyncOperation.update, ownerKey: ownerKey), at: 0)
        }
        pending.forEach { context.insert($0) }
        do { try context.saveTrainingChanges() }
        catch {
            pending.forEach { context.deleteTrainingModel($0) }
            throw error
        }
    }

    func fetchAll() async throws -> [AngleTestResult] {
        let ownerKey = ownerContext.ownerKey
        let descriptor = FetchDescriptor<AngleTestResult>(
            predicate: #Predicate { $0.ownerKey == ownerKey },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    func fetchInRange(from: Date, to: Date) async throws -> [AngleTestResult] {
        let ownerKey = ownerContext.ownerKey
        let predicate = #Predicate<AngleTestResult> { result in
            result.ownerKey == ownerKey && result.date >= from && result.date <= to
        }
        let descriptor = FetchDescriptor<AngleTestResult>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    func deleteAll() async throws {
        let ownerKey = ownerContext.ownerKey
        try await TrainingWriteAdmission.perform(in: context.container) {
            guard self.ownerContext.ownerKey == ownerKey else { throw CancellationError() }
            let writer = ModelContext(context.container); writer.autosaveEnabled = false
            do {
                let all = try writer.fetch(FetchDescriptor<AngleTestResult>(predicate: #Predicate { $0.ownerKey == ownerKey }))
                all.forEach { writer.deleteTrainingModel($0) }
                try writer.saveTrainingChanges()
            } catch { writer.rollback(); throw error }
        }
    }
}
