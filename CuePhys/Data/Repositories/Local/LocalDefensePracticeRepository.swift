import Foundation
import SwiftData

@MainActor
protocol DefensePracticeRepository: TrainingPracticeWriteAccess {
    var ownerKey: String { get }
    func save(_ record: DefensePracticeRecord) throws
    func saveAtomically(_ records: [DefensePracticeRecord]) throws
    func resumable(is3D: Bool) throws -> DefensePracticeRecord?
    func resumable(is3D: Bool, compatible: (DefensePracticeRecord) -> Bool) throws -> DefensePracticeRecord?
    func recovery(is3D: Bool, compatible: (DefensePracticeRecord) -> Bool) throws -> PracticeRecoveryResult<DefensePracticeRecord>
}

extension DefensePracticeRepository {
    func recovery(is3D: Bool, compatible: (DefensePracticeRecord) -> Bool) throws -> PracticeRecoveryResult<DefensePracticeRecord> {
        var result = PracticeRecoveryResult<DefensePracticeRecord>()
        if let record = try resumable(is3D: is3D) {
            result.consider(record, updatedAt: record.updatedAt, compatible: record.isCompatible && compatible(record))
        }
        return result
    }

    func resumable(is3D: Bool, compatible: (DefensePracticeRecord) -> Bool) throws -> DefensePracticeRecord? {
        try resumable(is3D: is3D).flatMap { compatible($0) ? $0 : nil }
    }
}

/// Versioned physical recordings use the existing session transport and frozen ownership.
@MainActor
final class LocalDefensePracticeRepository: DefensePracticeRepository {
    enum Failure: LocalizedError {
        case ownerChanged, invalidRecord, oversizedRecord
        var errorDescription: String? {
            switch self {
            case .ownerChanged: "账号已切换，请重新进入防守练习。"
            case .invalidRecord: "这条防守记录暂时无法读取，请保留记录后重试。"
            case .oversizedRecord: "本题的轨迹记录过大，请返回训练设置重新出题。"
            }
        }
    }
    static let kind = TrainingSessionKind.defensePractice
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

    func save(_ record: DefensePracticeRecord) throws { try saveAtomically([record]) }

    func saveAtomically(_ records: [DefensePracticeRecord]) throws {
        PracticeReplayUse.protect(container: context.container, owner: owner.ownerKey, kind: Self.kind)
        var undo: [() -> Void] = []
        var summaries: [TrainingRecordKey: TrainingSimulationReadInput] = [:]
        do {
            for record in records {
                guard record.ownerKey == owner.ownerKey else { throw Failure.ownerChanged }
                guard record.isCompatible,
                      Set(record.attempts.map(\.id)).count == record.attempts.count else { throw Failure.invalidRecord }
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
                    session.sourceKind = Self.kind; session.sourceId = record.is3D ? "defensePractice3D" : "defensePractice2D"
                    session.sourcePayloadVersion = DefensePracticeRecord.payloadVersion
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

    func resumable(is3D: Bool) throws -> DefensePracticeRecord? {
        try resumable(is3D: is3D, compatible: { _ in true })
    }
    func resumable(is3D: Bool, compatible: (DefensePracticeRecord) -> Bool) throws -> DefensePracticeRecord? {
        try recovery(is3D: is3D, compatible: compatible).candidate
    }
    func recovery(is3D: Bool, compatible: (DefensePracticeRecord) -> Bool) throws -> PracticeRecoveryResult<DefensePracticeRecord> {
        PracticeReplayUse.protect(container: context.container, owner: owner.ownerKey, kind: Self.kind)
        let key = owner.ownerKey, kind = Self.kind
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>(
            predicate: #Predicate { $0.ownerKey == key && $0.kind == kind },
            sortBy: [SortDescriptor(\.date, order: .reverse)]))
        var result = PracticeRecoveryResult<DefensePracticeRecord>()
        for session in sessions where ["defensePractice2D", "defensePractice3D"].contains(session.sourceId ?? "") {
            do {
                guard let data = session.sourcePayloadSnapshot else { throw Failure.invalidRecord }
                let record = try DefensePracticeRecord.decodePayload(data)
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
