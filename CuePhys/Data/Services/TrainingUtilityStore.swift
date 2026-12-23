import Foundation
import SwiftData

/// Manual records reuse the versioned source snapshot already preserved by sync.
struct ManualTrainingSource: Codable, Equatable {
    let year: Int
    let month: Int
    let day: Int
}

extension TrainingSession {
    var isManualTraining: Bool { sourceKind == "manualTraining" }
    var reportingDate: Date {
        guard isManualTraining, sourcePayloadVersion == 1,
              let data = sourcePayloadSnapshot,
              let source = try? JSONDecoder().decode(ManualTrainingSource.self, from: data) else { return date }
        return Calendar(identifier: .gregorian).date(from: DateComponents(
            year: source.year, month: source.month, day: source.day, hour: 12)) ?? date
    }
}

/// Parse number-pad or pasted decimal digits without rewriting the user's text.
/// Int still decides sign placement and overflow. Fractions, separators and
/// non-decimal numerals (e.g. ①) must not be silently interpreted as a score.
enum TrainingIntegerInput {
    static func parse(_ text: String) -> Int? {
        if text.utf8.allSatisfy({ $0 < 128 }) { return Int(text) }
        var digits = ""
        for scalar in text.unicodeScalars {
            if scalar == "+" || scalar == "-" {
                digits.unicodeScalars.append(scalar)
            } else if scalar.properties.numericType == .decimal,
                      let value = scalar.properties.numericValue {
                digits.append(String(Int(value)))
            } else {
                return nil
            }
        }
        return Int(digits)
    }
}

@MainActor
enum TrainingUtilityStore {
    enum Failure: LocalizedError {
        case invalid, ownerChanged, historyLocked, recordUnavailable
        var errorDescription: String? {
            switch self {
            case .invalid: return "请填写训练内容和 1–1440 分钟的训练用时，并选择今天或以前的日期。"
            case .ownerChanged: return "账号已变化，请返回后重新打开。"
            case .historyLocked: return "这条记录已超出当前可查看的历史范围，请开通 Pro 后再编辑。"
            case .recordUnavailable: return "这条训练记录已不存在，请返回后重新查看。"
            }
        }
    }

    private static func authorize(_ owner: String) throws {
        guard owner == CurrentOwnerContext.shared.ownerKey else { throw Failure.ownerChanged }
    }

    static func saveManual(context: ModelContext, ownerKey: String, existing: TrainingSession? = nil,
                           date: Date, minutes: Int, ballType: String, content: String, note: String,
                           isPremium: Bool = false, recordID: UUID = UUID(),
                           save: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) async throws {
        try authorize(ownerKey)
        guard existing == nil || existing?.ownerKey == ownerKey else { throw Failure.ownerChanged }
        if let existing, !HistoryAccessController.isAccessible(existing, isPremium: isPremium) { throw Failure.historyLocked }
        let title = content.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title.count <= 100, (1...1440).contains(minutes),
              Calendar.current.startOfDay(for: date) <= Calendar.current.startOfDay(for: Date()),
              existing == nil || existing?.isManualTraining == true else { throw Failure.invalid }
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        let payload = try JSONEncoder().encode(ManualTrainingSource(year: parts.year!, month: parts.month!, day: parts.day!))
        let savedDate = Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: date) ?? date
        let savedNote = note.trimmingCharacters(in: .whitespacesAndNewlines)
        let id = existing?.id ?? recordID, editing = existing != nil
        _ = try await TrainingForegroundWriter.perform(in: context.container, authorize: {
            try authorize(ownerKey)
        }, publish: { (changed: Bool) in
            guard changed, CurrentOwnerContext.shared.ownerKey == ownerKey, let existing else { return }
            existing.date = savedDate; existing.ballType = ballType
            existing.totalDurationMinutes = minutes; existing.note = savedNote
            existing.sourceTitleSnapshot = title; existing.sourcePayloadVersion = 1
            existing.sourcePayloadSnapshot = payload
        }, work: { writer in
            var query = FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id && $0.ownerKey == ownerKey })
            query.fetchLimit = 1
            let stored = try writer.fetch(query).first
            let record: TrainingSession
            if editing {
                guard let stored else { throw Failure.recordUnavailable }
                guard stored.isManualTraining else { throw Failure.invalid }
                guard HistoryAccessController.isAccessible(stored, isPremium: isPremium) else { throw Failure.historyLocked }
                record = stored
            } else {
                guard stored == nil else { return false }
                record = TrainingSession(ballType: ballType, ownerKey: ownerKey)
                record.id = id; writer.insert(record)
            }
            record.date = savedDate; record.ballType = ballType; record.totalDurationMinutes = minutes
            record.note = savedNote; record.sourceKind = "manualTraining"
            record.sourceTitleSnapshot = title; record.sourcePayloadVersion = 1; record.sourcePayloadSnapshot = payload
            writer.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: id,
                operation: editing ? SyncOperation.update : SyncOperation.create, ownerKey: ownerKey))
            try TrainingReadCommit.save(writer, persist: save)
            return true
        })
    }

    struct ScoresChanged: Error {}

    /// Only the selected record's score fields change; frozen provenance is untouched.
    static func saveScores(context: ModelContext, session: TrainingSession, draft: TrainingDataDraft,
                           isPremium: Bool, save: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) async throws {
        let owner = session.ownerKey, id = session.id
        try authorize(owner)
        _ = try await TrainingForegroundWriter.perform(in: context.container, authorize: {
            try authorize(owner)
        }, publish: { (_: Bool) in
            guard CurrentOwnerContext.shared.ownerKey == owner else { return }
            // The same immutable draft was validated before the transaction committed.
            draft.applyValidated(to: session)
        }, work: { writer in
            var query = FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id && $0.ownerKey == owner })
            query.fetchLimit = 1
            guard let stored = try writer.fetch(query).first else { throw Failure.recordUnavailable }
            guard HistoryAccessController.isAccessible(stored, isPremium: isPremium) else { throw Failure.historyLocked }
            let storedIDs = Set(stored.drillEntries.flatMap { $0.sets.map(\.id) })
            guard Set(draft.entries.flatMap { $0.sets.map(\.id) }) == storedIDs else { throw Failure.recordUnavailable }
            guard draft.matchesOriginalScores(in: stored) else { throw ScoresChanged() }
            try draft.apply(to: stored)
            writer.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: id,
                operation: SyncOperation.update, ownerKey: owner))
            try TrainingReadCommit.save(writer, persist: save)
            return true
        })
    }

    static func saveNote(context: ModelContext, session: TrainingSession, entryID: UUID?, text: String,
                         isPremium: Bool, save: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) async throws {
        let owner = session.ownerKey, id = session.id
        try authorize(owner)
        guard HistoryAccessController.isAccessible(session, isPremium: isPremium) else { throw Failure.historyLocked }
        let entry = entryID.flatMap { id in session.drillEntries.first { $0.id == id } }
        if entryID != nil && entry == nil { throw Failure.recordUnavailable }
        let old = entry?.note ?? session.note
        _ = try await TrainingForegroundWriter.perform(in: context.container, authorize: {
            try authorize(owner)
        }, publish: { (_: Bool) in
            guard CurrentOwnerContext.shared.ownerKey == owner else { return }
            if let entry { if entry.note == old { entry.note = text } }
            else if session.note == old { session.note = text }
        }, work: { writer in
            var query = FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id && $0.ownerKey == owner })
            query.fetchLimit = 1
            guard let record = try writer.fetch(query).first else { throw Failure.recordUnavailable }
            guard HistoryAccessController.isAccessible(record, isPremium: isPremium) else { throw Failure.historyLocked }
            if let entryID {
                guard let entry = record.drillEntries.first(where: { $0.id == entryID }) else { throw Failure.recordUnavailable }
                entry.note = text
            } else { record.note = text }
            writer.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: id,
                operation: SyncOperation.update, ownerKey: owner))
            try TrainingReadCommit.save(writer, persist: save)
            return true
        })
    }
}

struct TrainingJournalDraft: Sendable {
    let sessionID: UUID
    var note: String
    var entryNotes: [UUID: String]
}

extension TrainingUtilityStore {
    private struct JournalReceipt: Sendable {
        let id: PersistentIdentifier
        let before: TrainingJournalDraft
        let after: TrainingJournalDraft
    }

    /// One transaction for the whole day. Only registered UI objects receive value receipts.
    static func saveJournal(context: ModelContext, ownerKey: String, drafts: [TrainingJournalDraft],
                            isPremium: Bool, save: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) async throws {
        try authorize(ownerKey)
        guard Set(drafts.map(\.sessionID)).count == drafts.count else { throw Failure.invalid }
        _ = try await TrainingForegroundWriter.perform(in: context.container, authorize: {
            try authorize(ownerKey)
        }, publish: { (receipts: [JournalReceipt]) in
            guard CurrentOwnerContext.shared.ownerKey == ownerKey else { return }
            for receipt in receipts {
                guard let record: TrainingSession = context.registeredModel(for: receipt.id) else { continue }
                if record.note == receipt.before.note { record.note = receipt.after.note }
                for entry in record.drillEntries {
                    if let text = receipt.after.entryNotes[entry.id], entry.note == receipt.before.entryNotes[entry.id] {
                        entry.note = text
                    }
                }
            }
        }, work: { writer in
            var changes: [(TrainingSession, TrainingJournalDraft)] = []
            var receipts: [JournalReceipt] = []
            for draft in drafts {
                let id = draft.sessionID
                var query = FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id && $0.ownerKey == ownerKey })
                query.fetchLimit = 1
                guard let record = try writer.fetch(query).first, record.kind == "drill" else { throw Failure.recordUnavailable }
                guard HistoryAccessController.isAccessible(record, isPremium: isPremium) else { throw Failure.historyLocked }
                guard Set(draft.entryNotes.keys).isSubset(of: Set(record.drillEntries.map(\.id))) else { throw Failure.recordUnavailable }
                let changed = record.note != draft.note || record.drillEntries.contains { entry in
                    draft.entryNotes[entry.id].map { $0 != entry.note } ?? false
                }
                if changed {
                    changes.append((record, draft))
                    receipts.append(.init(id: record.persistentModelID, before: .init(sessionID: id, note: record.note,
                        entryNotes: Dictionary(uniqueKeysWithValues: record.drillEntries.map { ($0.id, $0.note) })), after: draft))
                }
            }
            guard !changes.isEmpty else { return [] }
            for (record, draft) in changes {
                record.note = draft.note
                for entry in record.drillEntries { if let note = draft.entryNotes[entry.id] { entry.note = note } }
                writer.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: record.id,
                    operation: SyncOperation.update, ownerKey: ownerKey))
            }
            try TrainingReadCommit.save(writer, persist: save)
            return receipts
        })
    }
}
