import Foundation
import SwiftData

@MainActor
protocol TwoBallPracticeRepository: TrainingPracticeWriteAccess {
    var ownerKey: String { get }
    func save(_ record: TwoBallPracticeRecord) throws
    func saveAtomically(_ records: [TwoBallPracticeRecord]) throws
    func resumable(is3D: Bool) throws -> TwoBallPracticeRecord?
    func resumable(is3D: Bool, compatible: (TwoBallPracticeRecord) -> Bool) throws -> TwoBallPracticeRecord?
    func recovery(is3D: Bool, compatible: (TwoBallPracticeRecord) -> Bool) throws -> PracticeRecoveryResult<TwoBallPracticeRecord>
}

extension TwoBallPracticeRepository {
    func recovery(is3D: Bool, compatible: (TwoBallPracticeRecord) -> Bool) throws -> PracticeRecoveryResult<TwoBallPracticeRecord> {
        var result = PracticeRecoveryResult<TwoBallPracticeRecord>()
        if let record = try resumable(is3D: is3D) {
            result.consider(record, updatedAt: record.updatedAt, compatible: record.isCompatible && compatible(record))
        }
        return result
    }

    func resumable(is3D: Bool, compatible: (TwoBallPracticeRecord) -> Bool) throws -> TwoBallPracticeRecord? {
        try resumable(is3D: is3D).flatMap { compatible($0) ? $0 : nil }
    }
}

/// Versioned physical recordings use the existing session transport and frozen ownership.
@MainActor
final class LocalTwoBallPracticeRepository: TwoBallPracticeRepository {
    enum Failure: LocalizedError {
        case ownerChanged, invalidRecord, oversizedRecord
        var errorDescription: String? {
            switch self {
            case .ownerChanged: "账号已切换，请重新进入「\(TrainingProject.twoBall.title)」。"
            case .invalidRecord: "这条两球走位记录暂时无法读取，请保留记录后重试。"
            case .oversizedRecord: "本题的轨迹记录过大，请返回训练设置重新出题。"
            }
        }
    }
    static let kind = TrainingSessionKind.twoBallPractice
    private let context: ModelContext
    private let owner: CurrentOwnerContext
    private let enqueue: @MainActor (UUID, String) -> Void
    init(context: ModelContext, owner: CurrentOwnerContext? = nil,
         enqueue: @escaping @MainActor (UUID, String) -> Void = { _, _ in }) {
        self.context = context; self.owner = owner ?? .shared
        self.enqueue = enqueue
    }
    var ownerKey: String { owner.ownerKey }
    var trainingWriteContext: ModelContext? { context }

    func save(_ record: TwoBallPracticeRecord) throws { try saveAtomically([record]) }

    func saveAtomically(_ records: [TwoBallPracticeRecord]) throws {
        PracticeReplayUse.protect(container: context.container, owner: owner.ownerKey, kind: Self.kind)
        var undo: [() -> Void] = []
        var summaries: [TrainingRecordKey: TrainingSimulationReadInput] = [:]
        do {
            for record in records {
                guard record.ownerKey == owner.ownerKey else { throw Failure.ownerChanged }
                guard record.isCompatible,
                      Set(record.attempts.map(\.id)).count == record.attempts.count,
                      // A resumed legacy free question may retain its old difficulty first attempt
                      // alongside one new comfort first attempt. Retries still cannot add duplicates.
                      Set(record.attempts.map { "\($0.questionID):\($0.comboIndex):\(record.mode == .free && $0.comfortScore != nil ? "comfort-v1" : "legacy")" }).count == record.attempts.count,
                      record.attempts.allSatisfy({ attempt in
                          record.questions.contains { question in question.id == attempt.questionID
                              && question.routes.contains { $0.source.comboIndex == attempt.comboIndex } }
                      }) else { throw Failure.invalidRecord }
                let data = try record.encodedPayload()
                // Base64 plus DTO metadata must fit the existing 2 MiB request envelope.
                guard data.count < 1_450_000 else { throw Failure.oversizedRecord }
                let id = record.id
                let existing = try context.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id })).first
                guard existing == nil || existing?.ownerKey == record.ownerKey else { throw Failure.ownerChanged }
                guard existing == nil || existing?.kind == Self.kind else { throw Failure.invalidRecord }
                let session = existing ?? TrainingSession(kind: Self.kind, ownerKey: record.ownerKey)
                let previousPayload = session.sourcePayloadSnapshot
                let previousDuration = session.totalDurationMinutes
                if existing == nil {
                    session.id = record.id; session.date = record.startedAt
                    session.note = record.displayName; session.sourceTitleSnapshot = record.displayName
                    session.sourceKind = Self.kind; session.sourceId = record.is3D ? "twoBallPractice3D" : "twoBallPractice2D"
                    session.sourcePayloadVersion = TwoBallPracticeRecord.payloadVersion
                    context.insert(session)
                }
                session.sourcePayloadSnapshot = data
                session.totalDurationMinutes = max(0, Int(record.activeSeconds / 60))
                undo.append {
                    if existing == nil { self.context.deleteTrainingModel(session) }
                    else { session.sourcePayloadSnapshot = previousPayload; session.totalDurationMinutes = previousDuration }
                }
                let summary = TrainingSimulationReadInput(record)
                summaries[summary.key] = summary
            }
            // Source, projection and upload intent share one durable commit.
            // The callback below is an after-commit observer, not persistence.
            for record in records where !record.attempts.isEmpty {
                let pending = SyncPendingItem(entityType: SyncEntityType.trainingSession,
                    entityId: record.id, operation: SyncOperation.update, ownerKey: record.ownerKey)
                context.insert(pending)
                undo.append { self.context.deleteTrainingModel(pending) }
            }
            try context.saveTrainingChanges(simulations: summaries)
        } catch {
            // Roll back only our fields, including a partially prepared continuation.
            for restore in undo.reversed() { restore() }
            throw error
        }
        for record in records where !record.attempts.isEmpty { enqueue(record.id, record.ownerKey) }
    }

    func resumable(is3D: Bool) throws -> TwoBallPracticeRecord? {
        try resumable(is3D: is3D, compatible: { _ in true })
    }
    func resumable(is3D: Bool, compatible: (TwoBallPracticeRecord) -> Bool) throws -> TwoBallPracticeRecord? {
        try recovery(is3D: is3D, compatible: compatible).candidate
    }
    func recovery(is3D: Bool, compatible: (TwoBallPracticeRecord) -> Bool) throws -> PracticeRecoveryResult<TwoBallPracticeRecord> {
        PracticeReplayUse.protect(container: context.container, owner: owner.ownerKey, kind: Self.kind)
        let key = owner.ownerKey, kind = Self.kind
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>(
            predicate: #Predicate { $0.ownerKey == key && $0.kind == kind },
            sortBy: [SortDescriptor(\.date, order: .reverse)]))
        var result = PracticeRecoveryResult<TwoBallPracticeRecord>()
        for session in sessions where ["twoBallPractice2D", "twoBallPractice3D"].contains(session.sourceId ?? "") {
            do {
                guard let data = session.sourcePayloadSnapshot else { throw Failure.invalidRecord }
                let record = try TwoBallPracticeRecord.decodePayload(data)
                guard record.ownerKey == key, record.id == session.id else { throw Failure.invalidRecord }
                if record.status == .active {
                    result.consider(record, updatedAt: record.updatedAt,
                        compatible: record.isCompatible && compatible(record))
                }
            } catch { result.rejectUnreadable(id: session.id, error: error) }
        }
        return result
    }
}
