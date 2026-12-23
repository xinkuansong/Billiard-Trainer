import Foundation
import SwiftData

// MARK: - Pure curriculum rules

enum OfficialLessonRoleRules {
    /// Classifies a selection without depending on SwiftData or UI state.
    /// Ordinals are zero-based and invalid ordinals are ignored.
    static func classify(
        currentOrdinal: Int?,
        selectedOrdinals: Set<Int>,
        lessonCount: Int
    ) -> [Int: String] {
        let selected = Set(selectedOrdinals.filter { (0..<lessonCount).contains($0) })
        guard let currentOrdinal, (0..<lessonCount).contains(currentOrdinal) else {
            return Dictionary(uniqueKeysWithValues: selected.map { ($0, TodayScheduleProgressRole.review) })
        }

        var firstGap = currentOrdinal
        while selected.contains(firstGap) { firstGap += 1 }

        return Dictionary(uniqueKeysWithValues: selected.map { ordinal in
            if ordinal < currentOrdinal { return (ordinal, TodayScheduleProgressRole.review) }
            if ordinal < firstGap { return (ordinal, TodayScheduleProgressRole.advanceEligible) }
            return (ordinal, TodayScheduleProgressRole.preview)
        })
    }
}

struct ProgressSettlementInput: Equatable {
    let ordinal: Int
    let role: String
    let isCompleted: Bool
}

struct ProgressSettlementResult: Equatable {
    let currentOrdinal: Int?
    let isCompleted: Bool
    let advancedCount: Int
}

enum OfficialPlanProgressRules {
    /// Recomputes the completed eligible contiguous prefix. Replaying the same inputs is idempotent.
    static func settle(
        planID: String,
        activePlanID: String?,
        currentOrdinal: Int?,
        lessonCount: Int,
        items: [ProgressSettlementInput]
    ) -> ProgressSettlementResult {
        guard activePlanID == planID,
              let currentOrdinal,
              (0..<lessonCount).contains(currentOrdinal) else {
            return ProgressSettlementResult(
                currentOrdinal: currentOrdinal,
                isCompleted: currentOrdinal == nil,
                advancedCount: 0
            )
        }

        let completedEligible = Set(items.compactMap { item in
            item.role == TodayScheduleProgressRole.advanceEligible && item.isCompleted
                ? item.ordinal : nil
        })
        var cursor = currentOrdinal
        while cursor < lessonCount, completedEligible.contains(cursor) { cursor += 1 }
        if cursor == lessonCount {
            return ProgressSettlementResult(currentOrdinal: nil, isCompleted: true,
                                            advancedCount: cursor - currentOrdinal)
        }
        return ProgressSettlementResult(currentOrdinal: cursor, isCompleted: false,
                                        advancedCount: cursor - currentOrdinal)
    }
}

enum PlanDurationEstimate {
    static func remainingWeeks(
        lessonCount: Int,
        currentOrdinal: Int?,
        weeklyGoalDays: Int
    ) -> Int {
        guard let currentOrdinal else { return 0 }
        let remaining = max(lessonCount - max(currentOrdinal, 0), 0)
        let pace = max(weeklyGoalDays, 1)
        return remaining == 0 ? 0 : (remaining + pace - 1) / pace
    }
}

// MARK: - Frozen payloads

struct ScheduledLessonPayload: Codable {
    let version: Int
    let planID: String
    let planTitle: String
    let stageID: String
    let stageTitle: String
    let lesson: PlanLesson
    /// Fully resolved at arrangement time. Existing schedules never re-resolve against OTA content.
    let drills: [ScheduledDrillSnapshot]?
    var requiresPremium: Bool? = nil
}

struct ScheduledSetSnapshot: Codable, Equatable {
    let formationToken: String?
    let formationName: String?
    let targetBalls: Int
    let mode: String?

    init(_ set: PlannedTrainingSet) {
        formationToken = set.formationToken
        formationName = set.formationName
        targetBalls = set.targetBalls
        mode = set.mode?.rawValue
    }

    var plannedSet: PlannedTrainingSet {
        PlannedTrainingSet(
            formationToken: formationToken,
            formationName: formationName,
            targetBalls: targetBalls,
            mode: mode.flatMap(DrillContent.DoseMode.init(rawValue:))
        )
    }
}

struct ScheduledDrillSnapshot: Codable, Equatable {
    let drillID: String
    let name: String
    let description: String
    let coachingPoints: [String]
    let sets: [ScheduledSetSnapshot]
    let phaseType: String
    let phaseTitle: String
    let animation: DrillAnimation?
    let level: String?
    let category: String
    let subcategory: String
    let standardCriteria: String
    var requiresPremium: Bool? = nil
}

struct ScheduledTemplateDrillPayload: Codable {
    let drillID: String
    let drillName: String
    let roundsPerFormation: Int
    let order: Int
}

struct ScheduledTemplatePayload: Codable {
    let version: Int
    let templateID: String
    let title: String
    let drills: [ScheduledTemplateDrillPayload]
    let resolvedDrills: [ScheduledDrillSnapshot]?
}

// V54DataMigration used different keys for v1 custom plans. Keep the synthesized
// encoder and accept the legacy spelling only when the current key is absent.
extension ScheduledTemplateDrillPayload {
    private enum LegacyKey: CodingKey { case drillId, drillNameZh }

    init(from decoder: Decoder) throws {
        let current = try decoder.container(keyedBy: CodingKeys.self)
        let legacy = try decoder.container(keyedBy: LegacyKey.self)
        drillID = try current.contains(.drillID)
            ? current.decode(String.self, forKey: .drillID)
            : legacy.decode(String.self, forKey: .drillId)
        drillName = try current.contains(.drillName)
            ? current.decode(String.self, forKey: .drillName)
            : legacy.decode(String.self, forKey: .drillNameZh)
        roundsPerFormation = try current.decode(Int.self, forKey: .roundsPerFormation)
        order = try current.decode(Int.self, forKey: .order)
    }
}

extension ScheduledTemplatePayload {
    private enum LegacyKey: CodingKey { case templateId }

    init(from decoder: Decoder) throws {
        let current = try decoder.container(keyedBy: CodingKeys.self)
        version = try current.decode(Int.self, forKey: .version)
        templateID = try current.contains(.templateID)
            ? current.decode(String.self, forKey: .templateID)
            : decoder.container(keyedBy: LegacyKey.self).decode(String.self, forKey: .templateId)
        title = try current.decode(String.self, forKey: .title)
        drills = try current.decode([ScheduledTemplateDrillPayload].self, forKey: .drills)
        resolvedDrills = try current.decodeIfPresent([ScheduledDrillSnapshot].self, forKey: .resolvedDrills)
    }
}

struct ScheduledLibraryDrillPayload: Codable {
    let version: Int
    let drillID: String
    let title: String
    let roundsPerFormation: Int
    let resolvedDrill: ScheduledDrillSnapshot?
}

// MARK: - Persisted schedule service

@MainActor
final class TodayTrainingScheduleService {
    enum Error: Swift.Error, Equatable {
        case activePlanMismatch
        case lessonNotFound
        case invalidReorder
        case itemNotEditable
        case sourceUnavailable
    }

    enum AddResult {
        case added(TodayScheduleItem)
        case alreadyPresent(TodayScheduleItem)
    }

    private let context: ModelContext
    private let now: () -> Date
    private let timeZone: TimeZone
    private let calendarIdentifier: String
    private let access: ProContentAccess
    private let makeContentReadContext: @MainActor () -> BundleContentReadContext

    init(
        context: ModelContext,
        now: @escaping () -> Date = Date.init,
        timeZone: TimeZone = .current,
        calendarIdentifier: String = "gregorian",
        access: ProContentAccess? = nil,
        makeContentReadContext: @escaping @MainActor () -> BundleContentReadContext = { BundleContentReadContext() }
    ) {
        self.context = context
        self.now = now
        self.timeZone = timeZone
        self.calendarIdentifier = calendarIdentifier
        self.access = access ?? .live
        self.makeContentReadContext = makeContentReadContext
    }

    func today(ownerKey: String, createIfNeeded: Bool = true) throws -> TodayTrainingSchedule? {
        let date = now()
        let key = Self.localDayKey(for: date, timeZone: timeZone)
        let all = try schedules(ownerKey: ownerKey)
        for schedule in all where schedule.archivedAt == nil && schedule.localDayKey < key {
            schedule.archivedAt = date
            schedule.updatedAt = date
        }
        if let current = Self.currentSchedule(in: all, ownerKey: ownerKey, dayKey: key) {
            if context.hasChanges { try context.saveTrainingChanges() }
            return current
        }
        guard createIfNeeded else {
            if context.hasChanges { try context.saveTrainingChanges() }
            return nil
        }
        let schedule = TodayTrainingSchedule(
            ownerKey: ownerKey,
            localDayKey: key,
            calendarIdentifier: calendarIdentifier,
            timeZoneIdentifier: timeZone.identifier,
            createdAt: date
        )
        context.insert(schedule)
        try context.saveTrainingChanges()
        return schedule
    }

    @discardableResult
    func addOfficialLessons(
        plan: OfficialPlan,
        lessonIDs: Set<String>,
        activePlan: UserActivePlan
    ) throws -> [AddResult] {
        let (schedule, results) = try prepareLessons(plan: plan, lessonIDs: lessonIDs, activePlan: activePlan) {
            try requiredToday(ownerKey: activePlan.ownerKey)
        }
        for case .added(let item) in results { attach(item, to: schedule) }
        try context.saveTrainingChanges()
        return results
    }

    /// Validate permissions and encode every lesson before attaching any row.
    /// A mixed carry commits these rows together with its other sources.
    private func prepareLessons(
        plan: OfficialPlan, lessonIDs: Set<String>, activePlan: UserActivePlan,
        destination: () throws -> TodayTrainingSchedule
    ) throws -> (schedule: TodayTrainingSchedule, results: [AddResult]) {
        guard !activePlan.isCustom, activePlan.planId == plan.id else {
            throw Error.activePlanMismatch
        }
        let content = makeContentReadContext()
        let access = access.readingDrills(in: content)
        try access.require(plan.isPremium)
        let flattened = Self.flatten(plan)
        let ordinalByID = Dictionary(uniqueKeysWithValues: flattened.enumerated().map { ($0.element.lesson.id, $0.offset) })
        let requested = try lessonIDs.map { id -> Int in
            guard let ordinal = ordinalByID[id] else { throw Error.lessonNotFound }
            return ordinal
        }
        let currentOrdinal = activePlan.currentLessonId.flatMap { ordinalByID[$0] }
        try access.requireDrills(requested.flatMap { flattened[$0].lesson.phases.flatMap { $0.drills.map(\.drillId) } })
        let schedule = try destination()

        let existingEligible = schedule.items.compactMap { item -> Int? in
            guard item.planId == plan.id,
                  item.state != TodayScheduleItemState.completed,
                  item.state != TodayScheduleItemState.abandoned,
                  item.progressRole == TodayScheduleProgressRole.advanceEligible,
                  let lessonID = item.lessonId else { return nil }
            return ordinalByID[lessonID]
        }
        let classificationSelection = Set(requested).union(existingEligible)
        let roles = OfficialLessonRoleRules.classify(
            currentOrdinal: currentOrdinal,
            selectedOrdinals: classificationSelection,
            lessonCount: flattened.count
        )

        var results: [AddResult] = []
        var order = nextOrder(in: schedule)
        for ordinal in requested.sorted() {
            let value = flattened[ordinal]
            if let existing = unfinishedItem(
                in: schedule, sourceKind: TodayScheduleSourceKind.officialLesson,
                sourceID: value.lesson.id
            ) {
                results.append(.alreadyPresent(existing))
                continue
            }
            let payload = try JSONEncoder().encode(ScheduledLessonPayload(
                version: 1, planID: plan.id, planTitle: plan.nameZh,
                stageID: value.stage.id, stageTitle: value.stage.title,
                lesson: value.lesson,
                drills: Self.snapshots(for: value.lesson, content: content), requiresPremium: plan.isPremium
            ))
            let item = TodayScheduleItem(
                orderIndex: order,
                sourceKind: TodayScheduleSourceKind.officialLesson,
                sourceId: value.lesson.id,
                sourceParentId: plan.id,
                sourceTitleSnapshot: value.lesson.title,
                sourceSubtitleSnapshot: "\(value.stage.title) · 第 \(value.lesson.order) 课",
                payloadSnapshot: payload,
                progressRole: roles[ordinal] ?? TodayScheduleProgressRole.preview,
                planId: plan.id,
                lessonId: value.lesson.id,
                createdAt: now()
            )
            order += 1
            results.append(.added(item))
        }
        return (schedule, results)
    }

    @discardableResult
    func addTemplate(_ template: CustomPlan) throws -> AddResult {
        let content = makeContentReadContext()
        let access = access.readingDrills(in: content)
        try access.requireDrills(template.drills.map(\.drillId))
        let schedule = try requiredToday(ownerKey: template.ownerKey)
        let sourceID = template.id.uuidString
        if let existing = unfinishedItem(in: schedule, sourceKind: TodayScheduleSourceKind.template,
                                         sourceID: sourceID) {
            return .alreadyPresent(existing)
        }
        let drills = template.drills.sorted { $0.order < $1.order }.map {
            ScheduledTemplateDrillPayload(drillID: $0.drillId, drillName: $0.drillNameZh,
                                          roundsPerFormation: $0.roundsPerFormation, order: $0.order)
        }
        let payload = try JSONEncoder().encode(ScheduledTemplatePayload(
            version: 1, templateID: sourceID, title: template.name, drills: drills,
            resolvedDrills: drills.map {
                Self.snapshot(
                    drillID: $0.drillID,
                    fallbackName: $0.drillName,
                    dose: PlanDrillDose(roundsPerFormation: $0.roundsPerFormation),
                    phaseType: "focused",
                    phaseTitle: "专项训练",
                    content: content
                )
            }
        ))
        let item = TodayScheduleItem(
            orderIndex: nextOrder(in: schedule), sourceKind: TodayScheduleSourceKind.template,
            sourceId: sourceID, sourceTitleSnapshot: template.name,
            sourceSubtitleSnapshot: "\(drills.count) 个动作", payloadSnapshot: payload,
            progressRole: TodayScheduleProgressRole.neutral, createdAt: now()
        )
        attach(item, to: schedule)
        try context.saveTrainingChanges()
        return .added(item)
    }

    @discardableResult
    func addLibraryDrill(id: String, title: String, ownerKey: String,
                         roundsPerFormation: Int = 1) throws -> AddResult {
        let content = makeContentReadContext()
        let access = access.readingDrills(in: content)
        try access.requireDrills([id])
        let schedule = try requiredToday(ownerKey: ownerKey)
        if let existing = unfinishedItem(in: schedule,
                                         sourceKind: TodayScheduleSourceKind.libraryDrill,
                                         sourceID: id) {
            return .alreadyPresent(existing)
        }
        let payload = try JSONEncoder().encode(ScheduledLibraryDrillPayload(
            version: 1, drillID: id, title: title,
            roundsPerFormation: max(roundsPerFormation, 1),
            resolvedDrill: Self.snapshot(
                drillID: id,
                fallbackName: title,
                dose: PlanDrillDose(roundsPerFormation: max(roundsPerFormation, 1)),
                phaseType: "focused",
                phaseTitle: "动作库",
                content: content
            )
        ))
        let item = TodayScheduleItem(
            orderIndex: nextOrder(in: schedule), sourceKind: TodayScheduleSourceKind.libraryDrill,
            sourceId: id, sourceTitleSnapshot: title, payloadSnapshot: payload,
            progressRole: TodayScheduleProgressRole.neutral, createdAt: now()
        )
        attach(item, to: schedule)
        try context.saveTrainingChanges()
        return .added(item)
    }

    func reorderUnfinished(_ orderedIDs: [UUID], in schedule: TodayTrainingSchedule) throws {
        let sorted = schedule.items.sorted { $0.orderIndex < $1.orderIndex }
        let unfinished = sorted.filter {
            $0.state != TodayScheduleItemState.completed && $0.state != TodayScheduleItemState.abandoned
        }
        guard orderedIDs.count == unfinished.count, Set(orderedIDs) == Set(unfinished.map(\.id)) else {
            throw Error.invalidReorder
        }
        let byID = Dictionary(uniqueKeysWithValues: unfinished.map { ($0.id, $0) })
        var iterator = orderedIDs.compactMap { byID[$0] }.makeIterator()
        let reordered = sorted.map { item in
            unfinished.contains(where: { $0.id == item.id }) ? (iterator.next() ?? item) : item
        }
        for (index, item) in reordered.enumerated() { item.orderIndex = index }
        schedule.updatedAt = now()
        try context.saveTrainingChanges()
    }

    func removePending(_ item: TodayScheduleItem,
                       persist: (ModelContext) throws -> Void = { try $0.save() }) throws {
        guard item.state == TodayScheduleItemState.pending, let day = item.schedule,
              item.modelContext === context else { throw Error.itemNotEditable }
        let id = item.id
        let timestamp = now()
        // Do not stage a delete on the observed context. On failure it may later
        // commit with an unrelated edit, and rolling back would discard drafts.
        let writer = ModelContext(context.container)
        writer.autosaveEnabled = false
        let stored = try writer.fetch(FetchDescriptor<TodayScheduleItem>(predicate: #Predicate { $0.id == id }))
        guard stored.count == 1, let row = stored.first,
              row.state == TodayScheduleItemState.pending, let parent = row.schedule,
              parent.id == day.id, parent.ownerKey == day.ownerKey else { throw Error.itemNotEditable }
        let remaining = day.items.filter { $0 !== item }
        parent.updatedAt = timestamp
        writer.deleteTrainingModel(row)
        do {
            try TrainingReadCommit.save(writer, persist: persist)
        } catch {
            writer.rollback()
            throw error
        }
        // Publish only the committed deletion. Never dereference the deleted row.
        context.delete(item)
        day.items = remaining
        day.updatedAt = timestamp
    }

    func markStarted(_ item: TodayScheduleItem) throws {
        guard item.state == TodayScheduleItemState.pending else { throw Error.itemNotEditable }
        try access.require(ScheduledTrainingBlock(item: item))
        item.state = TodayScheduleItemState.inProgress
        item.startedAt = now()
        item.schedule?.updatedAt = now()
        try context.saveTrainingChanges()
    }

    func abandon(_ item: TodayScheduleItem) throws {
        guard item.state == TodayScheduleItemState.pending || item.state == TodayScheduleItemState.inProgress
        else { throw Error.itemNotEditable }
        item.state = TodayScheduleItemState.abandoned
        item.schedule?.updatedAt = now()
        try context.saveTrainingChanges()
    }

    func latestArchivedWithUnfinished(ownerKey: String) throws -> TodayTrainingSchedule? {
        try schedules(ownerKey: ownerKey)
            .filter { $0.archivedAt != nil && $0.items.contains(where: Self.isUnfinished) }
            .max { $0.localDayKey < $1.localDayKey }
    }

    /// A mounted home screen can cross midnight before the next write archives yesterday.
    /// Displaying the prompt must never create a schedule or modify an existing one.
    static func latestPriorUnfinished(in schedules: [TodayTrainingSchedule], ownerKey: String,
                                      before dayKey: String) -> TodayTrainingSchedule? {
        schedules.lazy.filter {
            $0.ownerKey == ownerKey && $0.localDayKey < dayKey && $0.items.contains(where: Self.isUnfinished)
        }.max {
            if $0.localDayKey != $1.localDayKey { return $0.localDayKey < $1.localDayKey }
            if $0.createdAt != $1.createdAt { return $0.createdAt < $1.createdAt }
            return $0.id.uuidString < $1.id.uuidString
        }
    }

    /// Carry-over is not an explicit repeat: today's saved/completed sources count too.
    static func carryForwardCandidates(
        from previous: TodayTrainingSchedule, todayItems: [TodayScheduleItem], activePlanID: String?
    ) -> [TodayScheduleItem] {
        previous.items.filter { source in
            guard isUnfinished(source) else { return false }
            if source.sourceKind == TodayScheduleSourceKind.officialLesson {
                return source.planId == activePlanID
                    && !todayItems.contains { $0.planId == source.planId }
            }
            return !todayItems.contains {
                $0.sourceKind == source.sourceKind && $0.sourceId == source.sourceId
            }
        }.sorted { $0.orderIndex < $1.orderIndex }
    }

    /// Copies the last earlier day's unfinished snapshots. Official lessons are classified again
    /// against today's cursor; the archived facts remain unchanged.
    @discardableResult
    func carryForwardLatestUnfinished(
        ownerKey: String,
        activePlan: UserActivePlan?,
        officialPlan: OfficialPlan?,
        expectedSourceID: UUID? = nil,
        save: (() throws -> Void)? = nil
    ) throws -> [AddResult] {
        let date = now()
        let dayKey = Self.localDayKey(for: date, timeZone: timeZone)
        let all = try schedules(ownerKey: ownerKey)
        guard let previous = Self.latestPriorUnfinished(in: all, ownerKey: ownerKey, before: dayKey),
              expectedSourceID == nil || previous.id == expectedSourceID else { return [] }
        let current = Self.currentSchedule(in: all, ownerKey: ownerKey, dayKey: dayKey)
        let sourceItems = Self.carryForwardCandidates(
            from: previous, todayItems: current?.items ?? [], activePlanID: activePlan?.planId)
        guard !sourceItems.isEmpty else { return [] }
        for item in sourceItems { try access.require(ScheduledTrainingBlock(item: item)) }
        // Capture one business date. Never commit an empty day or just the
        // official half of a mixed selection if the final write fails.
        let archived = all.filter { $0.archivedAt == nil && $0.localDayKey < dayKey }
            .map { ($0, $0.updatedAt) }
        let schedule = current ?? TodayTrainingSchedule(
            ownerKey: ownerKey, localDayKey: dayKey, calendarIdentifier: calendarIdentifier,
            timeZoneIdentifier: timeZone.identifier, createdAt: date
        )
        let previousUpdate = schedule.updatedAt
        var results: [AddResult] = []

        let lessons = sourceItems.filter { $0.sourceKind == TodayScheduleSourceKind.officialLesson }
        if !lessons.isEmpty {
            // Resolve every requested lesson before creating today's schedule.
            // An unrelated subscription must not gate a library-only carry.
            guard let activePlan, let officialPlan, activePlan.ownerKey == ownerKey,
                  activePlan.planId == officialPlan.id else { throw Error.sourceUnavailable }
            let ids = Set(lessons.compactMap(\.lessonId))
            guard ids.count == lessons.count, lessons.allSatisfy({
                $0.planId == officialPlan.id && $0.sourceId == $0.lessonId
            }) else { throw Error.sourceUnavailable }
            results = try prepareLessons(plan: officialPlan, lessonIDs: ids, activePlan: activePlan) { schedule }.results
        }
        for (day, _) in archived {
            day.archivedAt = date
            day.updatedAt = date
        }
        if current == nil { context.insert(schedule) }
        for case .added(let item) in results { attach(item, to: schedule) }
        for source in sourceItems where source.sourceKind != TodayScheduleSourceKind.officialLesson {
            if let existing = unfinishedItem(in: schedule, sourceKind: source.sourceKind,
                                             sourceID: source.sourceId) {
                results.append(.alreadyPresent(existing))
                continue
            }
            let copy = TodayScheduleItem(
                orderIndex: nextOrder(in: schedule), sourceKind: source.sourceKind,
                sourceId: source.sourceId, sourceParentId: source.sourceParentId,
                sourceTitleSnapshot: source.sourceTitleSnapshot,
                sourceSubtitleSnapshot: source.sourceSubtitleSnapshot,
                payloadVersion: source.payloadVersion, payloadSnapshot: source.payloadSnapshot,
                progressRole: TodayScheduleProgressRole.neutral,
                planId: nil, lessonId: nil, createdAt: now()
            )
            attach(copy, to: schedule)
            results.append(.added(copy))
        }
        do {
            if let save { try save() } else { try context.saveTrainingChanges() }
        } catch {
            // The context may also contain an unrelated unsaved training draft.
            for case .added(let item) in results {
                schedule.items.removeAll { $0.id == item.id }
                item.schedule = nil
                context.deleteTrainingModel(item)
            }
            if current == nil {
                context.deleteTrainingModel(schedule)
            } else {
                schedule.updatedAt = previousUpdate
            }
            for (day, updated) in archived {
                day.archivedAt = nil
                day.updatedAt = updated
            }
            throw error
        }
        return results
    }

    static func localDayKey(for date: Date, timeZone: TimeZone) -> String {
        V54DataMigration.localDayKey(for: date, timeZone: timeZone)
    }

    static func currentSchedule(in schedules: [TodayTrainingSchedule], ownerKey: String,
                                dayKey: String) -> TodayTrainingSchedule? {
        schedules.filter {
            $0.ownerKey == ownerKey && $0.localDayKey == dayKey && $0.archivedAt == nil
        }.sorted {
            if $0.createdAt != $1.createdAt { return $0.createdAt > $1.createdAt }
            return $0.id.uuidString > $1.id.uuidString
        }.first
    }

    private func requiredToday(ownerKey: String) throws -> TodayTrainingSchedule {
        guard let schedule = try today(ownerKey: ownerKey) else { throw Error.sourceUnavailable }
        return schedule
    }

    private func schedules(ownerKey: String) throws -> [TodayTrainingSchedule] {
        try context.fetch(FetchDescriptor(predicate: #Predicate<TodayTrainingSchedule> {
            $0.ownerKey == ownerKey
        }))
    }

    private func unfinishedItem(in schedule: TodayTrainingSchedule,
                                sourceKind: String, sourceID: String) -> TodayScheduleItem? {
        schedule.items.first {
            $0.sourceKind == sourceKind && $0.sourceId == sourceID && Self.isUnfinished($0)
        }
    }

    private func attach(_ item: TodayScheduleItem, to schedule: TodayTrainingSchedule) {
        item.schedule = schedule
        schedule.items.append(item)
        schedule.updatedAt = now()
        context.insert(item)
    }

    private func nextOrder(in schedule: TodayTrainingSchedule) -> Int {
        (schedule.items.map(\.orderIndex).max() ?? -1) + 1
    }

    private static func isUnfinished(_ item: TodayScheduleItem) -> Bool {
        item.state == TodayScheduleItemState.pending || item.state == TodayScheduleItemState.inProgress
    }

    private static func flatten(_ plan: OfficialPlan) -> [(stage: PlanStage, lesson: PlanLesson)] {
        plan.stages.sorted { $0.order < $1.order }.flatMap { stage in
            stage.lessons.sorted { $0.order < $1.order }.map { (stage, $0) }
        }
    }

    static func snapshots(for lesson: PlanLesson, content: BundleContentReadContext) -> [ScheduledDrillSnapshot] {
        lesson.phases.flatMap { phase in
            phase.drills.map {
                snapshot(
                    drillID: $0.drillId,
                    fallbackName: $0.drillId,
                    dose: $0.dose,
                    phaseType: phase.type,
                    phaseTitle: phase.typeZh,
                    content: content
                )
            }
        }
    }

    private static func snapshot(
        drillID: String,
        fallbackName: String,
        dose: PlanDrillDose?,
        phaseType: String,
        phaseTitle: String,
        content readContext: BundleContentReadContext
    ) -> ScheduledDrillSnapshot {
        let content = readContext.drill(drillID)
        let resolved = TrainingDoseResolver.resolve(
            content: content,
            dose: dose,
            formationOptions: TrainingDoseResolver.formationOptions(forDrillId: drillID)
        )
        return ScheduledDrillSnapshot(
            drillID: drillID,
            name: content?.nameZh ?? fallbackName,
            description: content?.description ?? "",
            coachingPoints: content?.coachingPoints ?? [],
            sets: resolved.plannedSets.map(ScheduledSetSnapshot.init),
            phaseType: phaseType,
            phaseTitle: phaseTitle,
            animation: content?.animation,
            level: content?.level,
            category: content?.category ?? "",
            subcategory: content?.subcategory ?? "",
            standardCriteria: content?.standardCriteria ?? "",
            requiresPremium: content?.isPremium
        )
    }
}
