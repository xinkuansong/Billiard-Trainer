import Foundation
import SwiftData

/// Versioned simulation records share the existing session transport, while
/// retaining their own scoring semantics and frozen account ownership.
@MainActor
final class LocalAccuracyPracticeRepository: TrainingPracticeWriteAccess {
    enum Failure: LocalizedError {
        case ownerChanged, invalidRecord
        var errorDescription: String? {
            switch self {
            case .ownerChanged: "账号已切换，请重新进入准度练习。"
            case .invalidRecord: "这条准度记录暂时无法读取，请保留记录后重试。"
            }
        }
    }
    static let kind = TrainingSessionKind.simulatedAccuracy
    private let context: ModelContext
    private let owner: CurrentOwnerContext
    private let enqueue: @MainActor (UUID, String) -> Void
    private let persist: (ModelContext) throws -> Void
    init(context: ModelContext, owner: CurrentOwnerContext? = nil,
         enqueue: @escaping @MainActor (UUID, String) -> Void = { _, _ in }, persist: @escaping (ModelContext) throws -> Void = { try $0.save() }) {
        self.context = context; self.owner = owner ?? .shared
        self.enqueue = enqueue; self.persist = persist
    }
    var ownerKey: String { owner.ownerKey }
    var trainingWriteContext: ModelContext? { context }

    func save(_ record: AccuracyPracticeRecord) throws { try saveAtomically([record]) }
    func saveAtomically(_ records: [AccuracyPracticeRecord]) throws {
        var undo: [() -> Void] = []
        var summaries: [TrainingRecordKey: TrainingSimulationReadInput] = [:]
        do {
            for record in records {
                guard record.ownerKey == owner.ownerKey else { throw Failure.ownerChanged }
                guard record.version == AccuracyPracticeRecord.payloadVersion,
                      Set(record.attempts.map(\.id)).count == record.attempts.count,
                      Set(record.attempts.map(\.questionID)).count == record.attempts.count,
                      record.attempts.allSatisfy({ attempt in
                          guard let question = record.questions.first(where: { $0.id == attempt.questionID }) else { return false }
                          let actual = attempt.fixedTip, prescribed = question.fixedTip
                          return actual.x.isFinite && actual.y.isFinite && actual.category == attempt.tip
                              && hypot(actual.x, actual.y) <= CuePhysics.miscueLimitFraction + 1e-6
                              && (record.configuration.allowsManualSideSpin || actual.x == prescribed.x)
                              && (record.configuration.allowsManualVerticalSpin || actual.y == prescribed.y)
                      }) else { throw Failure.invalidRecord }
                let id = record.id
                let existing = try context.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id })).first
                guard existing == nil || existing?.ownerKey == record.ownerKey else { throw Failure.ownerChanged }
                guard existing == nil || existing?.kind == Self.kind else { throw Failure.invalidRecord }
                let record = try timedRecord(record, existing: existing)
                let data = try JSONEncoder().encode(record)
                let session = existing ?? TrainingSession(kind: Self.kind, ownerKey: record.ownerKey)
                let previousPayload = session.sourcePayloadSnapshot
                let previousDuration = session.totalDurationMinutes
                undo.append {
                    if existing == nil { self.context.deleteTrainingModel(session) }
                    else { session.sourcePayloadSnapshot = previousPayload; session.totalDurationMinutes = previousDuration }
                }
                if existing == nil {
                    session.id = record.id; session.date = record.startedAt
                    session.note = record.displayName; session.sourceTitleSnapshot = record.displayName
                    session.sourceKind = Self.kind; session.sourceId = record.is3D ? "accuracy3D" : "accuracy2D"
                    session.sourcePayloadVersion = AccuracyPracticeRecord.payloadVersion
                    context.insert(session)
                }
                session.sourcePayloadSnapshot = data
                session.totalDurationMinutes = (record.legacyDurationMinutes ?? 0) + Int((record.activeSeconds ?? 0) / 60)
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
            try TrainingReadCommit.save(context, simulations: summaries, persist: persist)
        } catch {
            for restore in undo.reversed() { restore() }
            throw error
        }
        for record in records where !record.attempts.isEmpty { enqueue(record.id, record.ownerKey) }
    }

    private func timedRecord(_ input: AccuracyPracticeRecord, existing: TrainingSession?) throws -> AccuracyPracticeRecord {
        var record = input
        if record.activeSeconds == nil {
            // An unconverted legacy payload has no reliable time source of its
            // own. Resolve it from its stored row, or preserve an earlier conversion.
            guard let existing, let payload = existing.sourcePayloadSnapshot else { throw Failure.invalidRecord }
            let saved = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: payload)
            guard saved.id == record.id, saved.ownerKey == record.ownerKey,
                  saved.version == AccuracyPracticeRecord.payloadVersion else { throw Failure.invalidRecord }
            record.activeSeconds = saved.activeSeconds ?? 0
            record.legacyDurationMinutes = saved.activeSeconds == nil ? existing.totalDurationMinutes : saved.legacyDurationMinutes
        }
        let seconds = record.activeSeconds ?? 0
        let baseline = record.legacyDurationMinutes ?? 0
        guard seconds.isFinite, seconds >= 0, baseline >= 0,
              seconds / 60 < Double(Int.max - baseline) else { throw Failure.invalidRecord }
        return record
    }

    func resumable(is3D: Bool) throws -> AccuracyPracticeRecord? {
        try recovery(is3D: is3D).candidate
    }

    func recovery(is3D: Bool, compatible: (AccuracyPracticeRecord) -> Bool = { _ in true }) throws -> PracticeRecoveryResult<AccuracyPracticeRecord> {
        let key = owner.ownerKey, kind = Self.kind
        // A failed fetch remains a store failure. Only individual payloads below
        // are isolated, so an unavailable store cannot become a false empty state.
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>(
            predicate: #Predicate { $0.ownerKey == key && $0.kind == kind },
            sortBy: [SortDescriptor(\.date, order: .reverse)]))
        var result = PracticeRecoveryResult<AccuracyPracticeRecord>()
        for session in sessions where ["accuracy2D", "accuracy3D"].contains(session.sourceId ?? "") {
            do {
                guard let data = session.sourcePayloadSnapshot else { throw Failure.invalidRecord }
                let decoded = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: data)
                let record = try timedRecord(decoded, existing: session)
                guard record.ownerKey == key, record.id == session.id else { throw Failure.invalidRecord }
                if record.status == .active {
                    result.consider(record, updatedAt: record.updatedAt,
                        compatible: record.version == AccuracyPracticeRecord.payloadVersion && compatible(record))
                }
            } catch { result.rejectUnreadable(id: session.id, error: error) }
        }
        return result
    }
}
