import Foundation
import SwiftData

/// Frozen values for one training completion. No UI or live model enters a writer.
struct TrainingCompletionDraft: Sendable {
    enum Failure: Error { case changedSchedule }
    struct Provenance: Sendable {
        let itemID: UUID
        let planID: String?
        let sourceKind: String
        let sourceID: String
        let sourceParentID: String?
        let title: String
        let subtitle: String?
        let version: Int
        let payload: Data
        let progressRole: String
        let lessonID: String?
        init(_ block: ScheduledTrainingBlock) {
            itemID = block.scheduleItemID; planID = block.planID
            sourceKind = block.sourceKind; sourceID = block.sourceID
            sourceParentID = block.sourceParentID; title = block.sourceTitle
            subtitle = block.sourceSubtitle; version = block.payloadVersion
            payload = block.payloadSnapshot; progressRole = block.progressRole
            lessonID = block.lessonID
        }
    }
    struct SetValue: Sendable {
        let number: Int
        let target: Int
        let made: Int
        let formationToken: String?
        let formationName: String?
        let duration: Int?
    }
    struct Entry: Sendable {
        let drillID: String
        let name: String
        let note: String
        let criteria: String
        let unit: String
        let sets: [SetValue]
    }
    struct Record: Sendable {
        let provenance: Provenance?
        let minutes: Int
        let entries: [Entry]
        let completesCourse: Bool
    }
    let owner: String
    let scheduledItemIDs: [UUID]
    let planID: String?
    let note: String
    let records: [Record]

    struct ItemState: Sendable {
        let id: PersistentIdentifier
        let state: String
        let completedAt: Date?
        let sessionID: UUID?
        let scheduleUpdatedAt: Date?
        init(_ item: TodayScheduleItem) {
            id = item.persistentModelID; state = item.state; completedAt = item.completedAt
            sessionID = item.trainingSessionId; scheduleUpdatedAt = item.schedule?.updatedAt
        }
    }
    struct PlanState: Sendable {
        let id: PersistentIdentifier
        let lessonID: String?
        let status: String
        let completedAt: Date?
        let updatedAt: Date
        init(_ plan: UserActivePlan) {
            id = plan.persistentModelID; lessonID = plan.currentLessonId
            status = plan.status; completedAt = plan.completedAt; updatedAt = plan.updatedAt
        }
    }
    struct Receipt: Sendable {
        let lastSessionDate: Date?
        let itemsBefore: [ItemState]
        let itemsAfter: [ItemState]
        let plansBefore: [PlanState]
        let plansAfter: [PlanState]

        /// No fetch/save and no foreign model access on the main actor. Keep
        /// unrelated edits made while admission was queued; publish under the gate.
        @MainActor func publish(in context: ModelContext) {
            for (old, new) in zip(itemsBefore, itemsAfter) {
                guard let item: TodayScheduleItem = context.registeredModel(for: new.id) else { continue }
                if item.state == old.state { item.state = new.state }
                if item.completedAt == old.completedAt { item.completedAt = new.completedAt }
                if item.trainingSessionId == old.sessionID { item.trainingSessionId = new.sessionID }
                if item.schedule?.updatedAt == old.scheduleUpdatedAt,
                   let date = new.scheduleUpdatedAt { item.schedule?.updatedAt = date }
            }
            for (old, new) in zip(plansBefore, plansAfter) {
                guard let plan: UserActivePlan = context.registeredModel(for: new.id) else { continue }
                if old.lessonID != new.lessonID, plan.currentLessonId == old.lessonID { plan.currentLessonId = new.lessonID }
                if old.status != new.status, plan.status == old.status { plan.status = new.status }
                if old.completedAt != new.completedAt, plan.completedAt == old.completedAt { plan.completedAt = new.completedAt }
                if old.updatedAt != new.updatedAt, plan.updatedAt == old.updatedAt { plan.updatedAt = new.updatedAt }
            }
        }
    }

    func save(in context: ModelContext, persist: @Sendable (ModelContext) throws -> Void) throws -> Receipt {
        var items: [TodayScheduleItem] = []
        for id in scheduledItemIDs {
            var query = FetchDescriptor<TodayScheduleItem>(predicate: #Predicate { $0.id == id })
            query.fetchLimit = 1
            guard let item = try context.fetch(query).first, item.schedule?.ownerKey == owner,
                  item.state == TodayScheduleItemState.pending || item.state == TodayScheduleItemState.inProgress else {
                throw Failure.changedSchedule
            }
            items.append(item)
        }
        let plans = items.isEmpty ? [] : try PlanProgressService.officialRecords(ownerKey: owner, context: context)
        let itemsBefore = items.map(ItemState.init), plansBefore = plans.map(PlanState.init)
        var lastSessionDate: Date?
        for draft in records {
            let session = TrainingSession(kind: "drill", ownerKey: owner)
            lastSessionDate = session.date
            session.totalDurationMinutes = draft.minutes
            session.note = note; session.planId = draft.provenance?.planID ?? planID
            if let source = draft.provenance {
                session.scheduleItemId = source.itemID; session.sourceKind = source.sourceKind
                session.sourceId = source.sourceID; session.sourceParentId = source.sourceParentID
                session.sourceTitleSnapshot = source.title; session.sourceSubtitleSnapshot = source.subtitle
                session.sourcePayloadVersion = source.version; session.sourcePayloadSnapshot = source.payload
                session.progressRole = source.progressRole; session.lessonId = source.lessonID
            }
            context.insert(session)
            for (index, value) in draft.entries.enumerated() {
                let entry = DrillEntry(drillId: value.drillID, drillNameZh: value.name,
                    orderIndex: index, note: value.note, criteriaText: value.criteria)
                context.insert(entry); entry.session = session
                for valueSet in value.sets {
                    let set = DrillSet(setNumber: valueSet.number, targetBalls: valueSet.target,
                        madeBalls: valueSet.made, formationToken: valueSet.formationToken,
                        formationName: valueSet.formationName, unitLabel: value.unit,
                        passMade: 0, passTotal: 0, durationSeconds: valueSet.duration)
                    context.insert(set); set.entry = entry
                }
            }
            if draft.completesCourse, let source = draft.provenance,
               let item = items.first(where: { $0.id == source.itemID }) {
                let now = Date()
                item.state = TodayScheduleItemState.completed; item.completedAt = now
                item.trainingSessionId = session.id; item.schedule?.updatedAt = now
                let effect = try PlanProgressService.settleCompletedScheduleItem(item, context: context, now: now)
                let value: String
                switch effect {
                case .none: value = "none"
                case .advanced(let count): value = "advanced:\(count)"
                case .completed: value = "completed"
                }
                session.setProgress(role: item.progressRole, effect: value)
            }
            context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession,
                entityId: session.id, operation: SyncOperation.create, ownerKey: owner))
        }
        try TrainingReadCommit.save(context, persist: persist)
        return Receipt(lastSessionDate: lastSessionDate,
                       itemsBefore: itemsBefore, itemsAfter: items.map(ItemState.init),
                       plansBefore: plansBefore, plansAfter: plans.map(PlanState.init))
    }
}
