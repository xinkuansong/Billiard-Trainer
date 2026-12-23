import XCTest
import SwiftData
@testable import CuePhys

@MainActor
final class V54ScheduleDomainTests: XCTestCase {
    // Domain fixtures use synthetic IDs; entitlement rejection is covered by ProContentBoundaryTests.
    private var domainAccess: ProContentAccess { ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false }) }

    private var container: ModelContainer!
    private var context: ModelContext!
    private let owner = "guest:v54-domain"
    private var previousOwner = ""
    private let planID = "plan_beginner"

    override func setUp() {
        super.setUp()
        previousOwner = CurrentOwnerContext.shared.ownerKey
        CurrentOwnerContext.shared.setOwnerKey(owner)
        container = ModelContainerFactory.makeInMemoryContainer()
        context = container.mainContext
    }

    override func tearDown() {
        CurrentOwnerContext.shared.setOwnerKey(previousOwner)
        context = nil; container = nil
        super.tearDown()
    }

    func testTemplateSessionCountsRemainSeparateFromDrillCounts() throws {
        let template = UUID()
        func saved(_ source: String?, _ key: String, entries: Int = 2) -> TrainingSession {
            let session = TrainingSession(ownerKey: key)
            context.insert(session)
            session.sourceKind = source
            session.sourceId = template.uuidString
            session.planId = template.uuidString
            for index in 0..<entries {
                let entry = DrillEntry(drillId: "drill_c001", drillNameZh: "直线球", orderIndex: index)
                context.insert(entry)
                session.drillEntries.append(entry)
            }
            return session
        }
        let first = saved(TodayScheduleSourceKind.template, owner)
        let legacy = saved(nil, owner)
        let foreign = saved(TodayScheduleSourceKind.template, "other")
        let empty = saved(TodayScheduleSourceKind.template, owner, entries: 0)
        let official = saved(TodayScheduleSourceKind.officialLesson, owner)
        let sessions = [first, legacy, foreign, empty, official, first]
        XCTAssertEqual(TemplatePracticeCounts.make(sessions: sessions, ownerKey: owner), [template: 2])
        XCTAssertEqual(DrillPracticeCounts.make(sessions: sessions, ownerKey: owner), ["drill_c001": 6])
        context.delete(first)
        try context.save()
        let remaining = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(TemplatePracticeCounts.make(sessions: remaining, ownerKey: owner), [template: 1])
        XCTAssertEqual(TemplatePracticeCounts.make(sessions: remaining, ownerKey: "other"), [template: 1])
    }

    func testPlanSuggestionIsOncePerDayAcrossLessonAndPlanSwitches() throws {
        var clock = Date(timeIntervalSince1970: 1_788_393_600)
        let utc = TimeZone(secondsFromGMT: 0)!
        let service = TodayTrainingScheduleService(context: context, now: { clock }, timeZone: utc, access: domainAccess)
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = activePlan(plan: plan, ordinal: 0)
        _ = try service.addOfficialLessons(plan: plan, lessonIDs: [plan.lessons[0].id], activePlan: active)
        let today = try XCTUnwrap(try service.today(ownerKey: owner))
        today.items[0].state = TodayScheduleItemState.completed
        func proposal(_ id: String) -> TodaySessionInfo {
            TodaySessionInfo(planId: id, planNameZh: id, weekNumber: 1, dayNumber: 2,
                weekTheme: "阶段", totalMinutes: 20, drills: [], isFromTemplate: false,
                lessonID: plan.lessons[1].id)
        }
        func projected(_ id: String) throws -> TodayTrainingProjection {
            TodayTrainingProjection.make(ownerKey: owner,
                schedules: try context.fetch(FetchDescriptor<TodayTrainingSchedule>()), sessions: [],
                suggestion: proposal(id), now: clock, timeZone: utc)
        }
        XCTAssertNil(try projected(plan.id).suggestion, "下一课也不能在同日再次自动提示")
        XCTAssertNotNil(try projected("plan_other").suggestion, "换新计划仍可建议加入")
        XCTAssertNil(try projected(plan.id).suggestion, "切回已加入计划不再提示")
        clock = clock.addingTimeInterval(86400)
        _ = try service.today(ownerKey: owner)
        XCTAssertNotNil(try projected(plan.id).suggestion, "新一天重新提供建议")
    }

    func testCarryForwardDoesNotCopyTodaysCompletedPlanAgain() throws {
        var clock = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { clock }, timeZone: TimeZone(secondsFromGMT: 0)!, access: domainAccess)
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = activePlan(plan: plan, ordinal: 0)
        _ = try service.addOfficialLessons(plan: plan, lessonIDs: [plan.lessons[0].id], activePlan: active)
        let yesterday = try XCTUnwrap(try service.today(ownerKey: owner))
        clock = clock.addingTimeInterval(86400)
        let today = try XCTUnwrap(try service.today(ownerKey: owner))
        _ = try service.addOfficialLessons(plan: plan, lessonIDs: [plan.lessons[0].id], activePlan: active)
        today.items[0].state = TodayScheduleItemState.completed
        XCTAssertTrue(TodayTrainingScheduleService.carryForwardCandidates(
            from: yesterday, todayItems: today.items, activePlanID: plan.id).isEmpty)
        XCTAssertTrue(try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan).isEmpty)
        XCTAssertEqual(today.items.count, 1)
        XCTAssertTrue(try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan).isEmpty)
        XCTAssertEqual(today.items.count, 1, "重复点击补入也不能复制完成项")
    }

    func testFreeTrainingOrdinalsResetDailyAndExcludeOtherSources() throws {
        let zone = try XCTUnwrap(TimeZone(secondsFromGMT: 8 * 3600))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let day = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 9, day: 6)))
        func session(_ seconds: TimeInterval, source: String? = nil, plan: String? = nil,
                     kind: String = "drill", ownerKey: String? = nil) -> TrainingSession {
            let value = TrainingSession(kind: kind, ownerKey: ownerKey ?? owner)
            value.date = day.addingTimeInterval(seconds)
            value.sourceKind = source
            value.planId = plan
            context.insert(value)
            let entry = DrillEntry(drillId: "drill_c001", drillNameZh: "直线球")
            context.insert(entry)
            value.drillEntries = [entry]
            return value
        }
        let yesterday = session(-30)
        let first = session(30)
        let second = session(90, source: TodayScheduleSourceKind.libraryDrill)
        second.scheduleItemId = UUID()
        let official = session(10, source: TodayScheduleSourceKind.officialLesson)
        let template = session(15, source: TodayScheduleSourceKind.template)
        let legacyPlan = session(20, plan: "legacy-plan")
        let cognitive = session(21, kind: "cognitive")
        let foreign = session(22, ownerKey: "guest:other")
        let empty = TrainingSession(ownerKey: owner)
        empty.date = day
        context.insert(empty)
        let sessions = [second, official, yesterday, foreign, first, legacyPlan, cognitive, template, empty, first]
        let ordinals = TodayTrainingProjection.freeTrainingOrdinals(sessions: sessions, ownerKey: owner, day: day, timeZone: zone)
        XCTAssertEqual(ordinals, [first.id: 1, second.id: 2])
        XCTAssertEqual(TodayTrainingProjection.freeTrainingOrdinals(sessions: Array(sessions.reversed()), ownerKey: owner, day: day, timeZone: zone), ordinals)
        XCTAssertEqual(TodayTrainingProjection.freeTrainingOrdinals(sessions: sessions, ownerKey: owner, day: yesterday.date, timeZone: zone), [yesterday.id: 1])
        second.date = first.date
        let tied = TodayTrainingProjection.freeTrainingOrdinals(sessions: sessions, ownerKey: owner, day: day, timeZone: zone)
        let sortedIDs = [first.id, second.id].sorted { $0.uuidString < $1.uuidString }
        XCTAssertEqual(tied, [sortedIDs[0]: 1, sortedIDs[1]: 2])
    }

    func test_v57_switchRestoresCursorAndIsolatesOwners() throws {
        let a = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let b = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_intermediate"))
        let first = try PlanProgressService.activateOfficialPlan(a, ownerKey: owner, context: context, access: domainAccess)
        first.currentLessonId = a.lessons[2].id
        first.currentWeek = 2
        first.currentDay = 3
        let foreign = UserActivePlan(planId: a.id, ownerKey: "guest:other")
        foreign.currentLessonId = a.lessons[1].id
        context.insert(foreign)
        try context.save()
        let second = try PlanProgressService.activateOfficialPlan(b, ownerKey: owner, context: context, access: domainAccess)
        XCTAssertEqual(first.status, "paused")
        XCTAssertEqual(second.status, "active")
        let restored = try PlanProgressService.activateOfficialPlan(a, ownerKey: owner, context: context, access: domainAccess)
        XCTAssertEqual(restored.id, first.id)
        XCTAssertEqual(restored.currentLessonId, a.lessons[2].id)
        XCTAssertEqual(restored.currentWeek, 2)
        XCTAssertEqual(restored.currentDay, 3)
        XCTAssertEqual(second.status, "paused")
        XCTAssertEqual(foreign.status, "active")
        XCTAssertEqual(foreign.currentLessonId, a.lessons[1].id)
        _ = try PlanProgressService.activateOfficialPlan(a, ownerKey: owner, context: context, access: domainAccess)
        XCTAssertEqual(try PlanProgressService.officialRecords(ownerKey: owner, context: context).count, 2)
    }

    func test_v57_failedSwitchRestoresSavedAndInMemoryState() throws {
        enum Failure: Error { case disk }
        let a = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let b = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_intermediate"))
        let first = try PlanProgressService.activateOfficialPlan(a, ownerKey: owner, context: context, access: domainAccess)
        let second = try PlanProgressService.activateOfficialPlan(b, ownerKey: owner, context: context, access: domainAccess)
        let previousDate = first.updatedAt
        XCTAssertThrowsError(try PlanProgressService.activateOfficialPlan(a, ownerKey: owner, context: context,
            save: { throw Failure.disk }, access: domainAccess))
        XCTAssertEqual(first.status, "paused")
        XCTAssertEqual(first.updatedAt, previousDate)
        XCTAssertEqual(second.status, "active")
        let independent = ModelContext(container)
        let persisted = try PlanProgressService.officialRecords(ownerKey: owner, context: independent)
        XCTAssertEqual(PlanProgressService.currentOfficialPlan(in: persisted)?.planId, b.id)
    }

    func test_v57_oldQueuedLessonCannotAdvanceNewMainline() throws {
        let a = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let b = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_intermediate"))
        let old = try PlanProgressService.activateOfficialPlan(a, ownerKey: owner, context: context, access: domainAccess)
        let result = try TodayTrainingScheduleService(context: context, access: domainAccess).addOfficialLessons(
            plan: a, lessonIDs: [a.lessons[0].id], activePlan: old
        )
        let item = try addedItem(XCTUnwrap(result.first))
        let current = try PlanProgressService.activateOfficialPlan(b, ownerKey: owner, context: context, access: domainAccess)
        item.state = TodayScheduleItemState.completed
        XCTAssertEqual(try PlanProgressService.settleCompletedScheduleItem(item, context: context), .none)
        XCTAssertEqual(current.currentLessonId, b.lessons[0].id)
        XCTAssertEqual(old.currentLessonId, a.lessons[0].id)
    }

    func test_v57_failedFirstActivationDoesNotLeaveAnActiveDraft() throws {
        enum Failure: Error { case disk }
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        XCTAssertThrowsError(try PlanProgressService.activateOfficialPlan(plan, ownerKey: owner, context: context,
            save: { throw Failure.disk }, access: domainAccess))
        XCTAssertTrue(try PlanProgressService.officialRecords(ownerKey: owner, context: context).isEmpty)
        XCTAssertTrue(try PlanProgressService.officialRecords(ownerKey: owner, context: ModelContext(container)).isEmpty)
    }

    func test_v57_selectionIgnoresPausedCompletedAndCustomAndIsStable() {
        let a = UserActivePlan(planId: "a", ownerKey: owner)
        let b = UserActivePlan(planId: "b", ownerKey: owner)
        a.startDate = Date(timeIntervalSince1970: 1)
        b.startDate = Date(timeIntervalSince1970: 2)
        XCTAssertEqual(PlanProgressService.currentOfficialPlan(in: [a, b])?.id, b.id)
        XCTAssertEqual(PlanProgressService.currentOfficialPlan(in: [b, a])?.id, b.id)
        b.status = "paused"
        a.status = "completed"
        let custom = UserActivePlan(planId: "template", isCustom: true, ownerKey: owner)
        XCTAssertNil(PlanProgressService.currentOfficialPlan(in: [a, b, custom]))
    }

    func test_v57_normalizationPersistsSingleActiveWithoutLosingCursors() throws {
        let a = UserActivePlan(planId: "a", ownerKey: owner)
        let b = UserActivePlan(planId: "b", ownerKey: owner)
        a.startDate = Date(timeIntervalSince1970: 1)
        b.startDate = Date(timeIntervalSince1970: 2)
        a.currentLessonId = "a.lesson2"
        b.currentLessonId = "b.lesson3"
        context.insert(a); context.insert(b)
        try context.save()
        _ = try PlanProgressService.normalizeOfficialMainline(ownerKey: owner, context: context)
        let restored = try PlanProgressService.officialRecords(ownerKey: owner, context: ModelContext(container))
        XCTAssertEqual(restored.filter { $0.status == "active" }.map(\.planId), ["b"])
        XCTAssertEqual(restored.first { $0.planId == "a" }?.currentLessonId, "a.lesson2")
        XCTAssertEqual(restored.first { $0.planId == "b" }?.currentLessonId, "b.lesson3")
    }

    func test_v57_homeUsesLessonIdentityWhenLegacyCursorDisagrees() async throws {
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = try PlanProgressService.activateOfficialPlan(plan, ownerKey: owner, context: context, access: domainAccess)
        let stage = try XCTUnwrap(plan.stages.last)
        let lesson = try XCTUnwrap(stage.lessons.last)
        active.currentLessonId = lesson.id
        active.currentWeek = 1
        active.currentDay = 1
        try context.save()
        let vm = TrainingHomeViewModel()
        await vm.load(context: context, ownerKey: owner)
        let actual = try XCTUnwrap(vm.todaySession)
        XCTAssertEqual(actual.weekNumber, stage.order)
        XCTAssertEqual(actual.dayNumber, lesson.order)
        XCTAssertEqual(actual.drills.map(\.drillId), lesson.phases.flatMap { $0.drills.map(\.drillId) })
        active.status = "paused"
        try context.save()
        await vm.load(context: context, ownerKey: owner)
        XCTAssertFalse(vm.hasActivePlan)
        XCTAssertNil(vm.todaySession)
    }

    func test_v57_projectionKeepsOfficialAndTemplateInBothInsertionOrders() throws {
        let date = Date(timeIntervalSince1970: 1_788_393_600)
        for templateFirst in [false, true] {
            let store = ModelContainerFactory.makeInMemoryContainer()
            let db = store.mainContext
            let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
            let lesson = plan.lessons[0]
            let active = try PlanProgressService.activateOfficialPlan(plan, ownerKey: owner, context: db, access: domainAccess)
            let service = TodayTrainingScheduleService(context: db, now: { date }, timeZone: TimeZone(secondsFromGMT: 0)!, access: domainAccess)
            let drillID = try XCTUnwrap(lesson.phases.flatMap(\.drills).first?.drillId)
            let template = CustomPlan(name: "并列模板", sessionsPerWeek: 3, ownerKey: owner)
            template.drills = [CustomPlanDrill(drillId: drillID, drillNameZh: "同一动作", roundsPerFormation: 1, order: 0)]
            db.insert(template)
            if templateFirst { _ = try service.addTemplate(template) }
            _ = try service.addOfficialLessons(plan: plan, lessonIDs: [lesson.id], activePlan: active)
            if !templateFirst { _ = try service.addTemplate(template) }
            let schedule = try XCTUnwrap(try service.today(ownerKey: owner, createIfNeeded: false))
            let official = try XCTUnwrap(schedule.items.first { $0.sourceKind == TodayScheduleSourceKind.officialLesson })
            let block = try ScheduledTrainingBlock(item: official)
            XCTAssertEqual(ActiveTrainingViewModel(mode: .scheduled(block)).trainingTitle, plan.nameZh)
            let templateItem = try XCTUnwrap(schedule.items.first { $0.sourceKind == TodayScheduleSourceKind.template })
            let templateBlock = try ScheduledTrainingBlock(item: templateItem)
            XCTAssertEqual(ActiveTrainingViewModel(mode: .scheduled(templateBlock)).trainingTitle, "并列模板")
            let saved = TrainingSession(ownerKey: owner)
            saved.date = date
            saved.scheduleItemId = official.id
            saved.planId = plan.id
            saved.lessonId = lesson.id
            saved.drillEntries = block.drills.map { DrillEntry(drillId: $0.drillID, drillNameZh: $0.name) }
            db.insert(saved)
            official.state = TodayScheduleItemState.completed
            official.trainingSessionId = saved.id
            try db.save()
            // A fresh context exercises persisted relationships, not just the original object array.
            let fresh = ModelContext(store)
            let projection = TodayTrainingProjection.make(ownerKey: owner,
                schedules: try fresh.fetch(FetchDescriptor<TodayTrainingSchedule>()),
                sessions: try fresh.fetch(FetchDescriptor<TrainingSession>()),
                suggestion: TodaySessionInfo(planId: plan.id, planNameZh: plan.nameZh, weekNumber: 1,
                    dayNumber: 1, weekTheme: "阶段", totalMinutes: 20, drills: [], isFromTemplate: false,
                    lessonID: lesson.id),
                now: date, timeZone: TimeZone(secondsFromGMT: 0)!)
            XCTAssertEqual(projection.queued.count, 2)
            XCTAssertNil(projection.suggestion, "已入队的官方课不能重复出现建议")
            XCTAssertEqual(projection.totalCount, block.drills.count + 1)
            XCTAssertEqual(projection.completedCount, block.drills.count)
            XCTAssertEqual(projection.queued.first { $0.item.sourceKind == TodayScheduleSourceKind.template }?.completedCount, 0)
            XCTAssertTrue(projection.history.isEmpty, "队列 session 不得重复算成自由历史")
            XCTAssertFalse(projection.allArrangedTrainingEnded)
        }
    }

    func test_v57_projectionOtherPlanSuggestionSurvivesFreeTrainingCompletion() throws {
        let date = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { date }, timeZone: TimeZone(secondsFromGMT: 0)!, access: domainAccess)
        let item = try addedItem(service.addLibraryDrill(id: "drill_c001", title: "直线球", ownerKey: owner))
        let suggestion = TodaySessionInfo(planId: "plan_beginner", planNameZh: "基本功", weekNumber: 1,
            dayNumber: 1, weekTheme: "阶段", totalMinutes: 20, drills: [], isFromTemplate: false,
            lessonID: "plan_beginner.stage01.lesson01")
        let schedules = try context.fetch(FetchDescriptor<TodayTrainingSchedule>())
        let pending = TodayTrainingProjection.make(ownerKey: owner, schedules: schedules, sessions: [],
            suggestion: suggestion, now: date, timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertNotNil(pending.suggestion)
        XCTAssertEqual(pending.totalCount, 1)
        item.state = TodayScheduleItemState.completed
        let done = TrainingSession(ownerKey: owner)
        done.date = date; done.scheduleItemId = item.id
        done.drillEntries = [DrillEntry(drillId: "drill_c001", drillNameZh: "直线球")]
        context.insert(done); try context.save()
        let finished = TodayTrainingProjection.make(ownerKey: owner, schedules: schedules, sessions: [done],
            suggestion: suggestion, now: date, timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertNotNil(finished.suggestion, "自由训练完成不应隐藏尚未加入的计划建议")
        XCTAssertTrue(finished.allArrangedTrainingEnded)
        XCTAssertEqual(finished.completedCount, 1)
    }

    func test_v57_projectionSavedHistoryUsesEntryIdentityOwnerAndLocalDay() throws {
        let date = Date(timeIntervalSince1970: 1_788_393_600)
        let saved = TrainingSession(ownerKey: owner)
        saved.date = date; saved.totalDurationMinutes = 17
        saved.drillEntries = [DrillEntry(drillId: "same", drillNameZh: "同动作"),
                              DrillEntry(drillId: "same", drillNameZh: "同动作")]
        let yesterday = TrainingSession(ownerKey: owner)
        yesterday.date = date.addingTimeInterval(-86400)
        yesterday.drillEntries = [DrillEntry(drillId: "yesterday", drillNameZh: "昨日")]
        let other = TrainingSession(ownerKey: "guest:other")
        other.date = date; other.drillEntries = [DrillEntry(drillId: "other", drillNameZh: "另一账号")]
        for session in [saved, yesterday, other] { context.insert(session) }
        try context.save()
        let projection = TodayTrainingProjection.make(ownerKey: owner, schedules: [],
            sessions: [saved, saved, yesterday, other], suggestion: nil,
            now: date, timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertEqual(projection.history.count, 1)
        XCTAssertEqual(projection.totalCount, 2)
        XCTAssertEqual(projection.completedCount, 2)
        XCTAssertEqual(projection.recordedMinutes, 17)
        XCTAssertEqual(projection.estimatedMinutes, 0)
        XCTAssertTrue(projection.allArrangedTrainingEnded)
    }

    func test_v57_projectionCorruptionCannotLookLikeAnEmptyCompletedLesson() throws {
        let date = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { date }, timeZone: TimeZone(secondsFromGMT: 0)!, access: domainAccess)
        let item = try addedItem(service.addLibraryDrill(id: "drill_c001", title: "直线球", ownerKey: owner))
        item.payloadSnapshot = Data("invalid".utf8)
        item.state = TodayScheduleItemState.completed
        let projection = TodayTrainingProjection.make(ownerKey: owner,
            schedules: try context.fetch(FetchDescriptor<TodayTrainingSchedule>()), sessions: [], suggestion: nil,
            now: date, timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertTrue(projection.hasUnavailableContent)
        XCTAssertNotNil(projection.queued.first?.unavailableReason)
        XCTAssertFalse(projection.allArrangedTrainingEnded)
    }

    func test_v57_projectionReopensDiskStoreAfterTemplateDeletion() throws {
        let date = Date(timeIntervalSince1970: 1_788_393_600)
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("v57-projection-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer {
            do { try FileManager.default.removeItem(at: directory) }
            catch { XCTFail("Unable to remove isolated test store: \(error)") }
        }
        let url = directory.appendingPathComponent("test.store")
        func populate() throws -> Data {
            let store = try ModelContainerFactory.makeContainer(at: url)
            let db = store.mainContext
            let template = CustomPlan(name: "冻结标题", sessionsPerWeek: 3, ownerKey: owner)
            template.drills = [CustomPlanDrill(drillId: "drill_c001", drillNameZh: "直线球", roundsPerFormation: 2, order: 0)]
            db.insert(template)
            let service = TodayTrainingScheduleService(context: db, now: { date }, timeZone: TimeZone(secondsFromGMT: 0)!, access: domainAccess)
            let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
            let active = try PlanProgressService.activateOfficialPlan(plan, ownerKey: owner, context: db, access: domainAccess)
            _ = try service.addOfficialLessons(plan: plan, lessonIDs: [plan.lessons[0].id], activePlan: active)
            let result = try service.addTemplate(template)
            let item: TodayScheduleItem
            switch result {
            case .added(let value), .alreadyPresent(let value): item = value
            }
            let frozen = item.payloadSnapshot
            template.name = "源已修改"
            template.drills[0].roundsPerFormation = 9
            try db.save()
            db.delete(template)
            try db.save()
            return frozen
        }
        let expectedPayload = try populate()
        let reopened = try ModelContainerFactory.makeContainer(at: url)
        let db = reopened.mainContext
        XCTAssertEqual(try db.fetchCount(FetchDescriptor<CustomPlan>()), 0)
        let projection = TodayTrainingProjection.make(ownerKey: owner,
            schedules: try db.fetch(FetchDescriptor<TodayTrainingSchedule>()), sessions: [], suggestion: nil,
            now: date, timeZone: TimeZone(secondsFromGMT: 0)!)
        XCTAssertEqual(projection.queued.count, 2)
        XCTAssertTrue(projection.queued.contains { $0.item.sourceKind == TodayScheduleSourceKind.officialLesson })
        let restored = try XCTUnwrap(projection.queued.first { $0.item.sourceKind == TodayScheduleSourceKind.template })
        XCTAssertEqual(restored.item.sourceTitleSnapshot, "冻结标题")
        XCTAssertEqual(restored.item.payloadSnapshot, expectedPayload)
        XCTAssertEqual(restored.totalCount, 1)
        XCTAssertGreaterThan(restored.estimatedMinutes, 0)
        XCTAssertNil(restored.unavailableReason)
    }

    func test_v57_projectionAbandonAndDeleteRemovePendingDenominator() throws {
        let date = Date(timeIntervalSince1970: 1_788_393_600)
        let utc = TimeZone(secondsFromGMT: 0)!
        let service = TodayTrainingScheduleService(context: context, now: { date }, timeZone: utc, access: domainAccess)
        let a = try addedItem(service.addLibraryDrill(id: "drill_c001", title: "a", ownerKey: owner))
        let b = try addedItem(service.addLibraryDrill(id: "drill_c002", title: "b", ownerKey: owner))
        let schedule = try XCTUnwrap(a.schedule)
        try service.markStarted(a)
        try service.abandon(a)
        var projection = TodayTrainingProjection.make(ownerKey: owner, schedules: [schedule], sessions: [],
            suggestion: nil, now: date, timeZone: utc)
        XCTAssertEqual(projection.totalCount, 1)
        XCTAssertEqual(projection.queued.count, 2, "放弃记录仍可回看")
        try service.removePending(b)
        projection = TodayTrainingProjection.make(ownerKey: owner, schedules: [schedule], sessions: [],
            suggestion: nil, now: date, timeZone: utc)
        XCTAssertEqual(projection.totalCount, 0)
        XCTAssertFalse(projection.allArrangedTrainingEnded)
    }

    func test_v57_endedLessonCountsOnlySavedActions() throws {
        let date = Date(timeIntervalSince1970: 1_788_393_600)
        let utc = TimeZone(secondsFromGMT: 0)!
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = try PlanProgressService.activateOfficialPlan(plan, ownerKey: owner, context: context, access: domainAccess)
        let service = TodayTrainingScheduleService(context: context, now: { date }, timeZone: utc, access: domainAccess)
        let results = try service.addOfficialLessons(plan: plan, lessonIDs: [plan.lessons[0].id], activePlan: active)
        let item = try addedItem(XCTUnwrap(results.first))
        let block = try ScheduledTrainingBlock(item: item)
        XCTAssertGreaterThan(block.drills.count, 1)
        let saved = TrainingSession(ownerKey: owner)
        saved.date = date; saved.scheduleItemId = item.id
        saved.drillEntries = [DrillEntry(drillId: block.drills[0].drillID, drillNameZh: block.drills[0].name)]
        context.insert(saved)
        item.state = TodayScheduleItemState.completed
        try context.save()
        let projection = TodayTrainingProjection.make(ownerKey: owner,
            schedules: try context.fetch(FetchDescriptor<TodayTrainingSchedule>()), sessions: [saved], suggestion: nil,
            now: date, timeZone: utc)
        XCTAssertEqual(projection.completedCount, 1)
        XCTAssertEqual(projection.totalCount, block.drills.count)
        XCTAssertTrue(projection.allArrangedTrainingEnded)
        XCTAssertFalse(projection.allActionsCompleted)
        XCTAssertEqual(projection.queued[0].completedDrills.filter { $0 }.count, 1)
    }

    func test_classification_matchesAllFrozenSelectionCases() {
        let cases: [(Int?, Set<Int>, [Int: String])] = [
            (4, [1, 4], [1: "review", 4: "advanceEligible"]),
            (4, [4, 5], [4: "advanceEligible", 5: "advanceEligible"]),
            (4, [4, 6], [4: "advanceEligible", 6: "preview"]),
            (4, [6], [6: "preview"]),
            (4, [4], [4: "advanceEligible"]),
            (8, [8], [8: "advanceEligible"]),
            (nil, [2], [2: "review"]),
        ]
        for (current, selected, expected) in cases {
            XCTAssertEqual(
                OfficialLessonRoleRules.classify(
                    currentOrdinal: current, selectedOrdinals: selected, lessonCount: 9
                ),
                expected
            )
        }
    }

    func test_progressRules_reverseCompletion_switchAndTwentyReplays() {
        let items = [
            ProgressSettlementInput(ordinal: 4, role: "advanceEligible", isCompleted: true),
            ProgressSettlementInput(ordinal: 5, role: "advanceEligible", isCompleted: true),
        ]
        XCTAssertEqual(
            OfficialPlanProgressRules.settle(
                planID: planID, activePlanID: planID, currentOrdinal: 4,
                lessonCount: 9, items: items
            ),
            ProgressSettlementResult(currentOrdinal: 6, isCompleted: false, advancedCount: 2)
        )
        XCTAssertEqual(
            OfficialPlanProgressRules.settle(
                planID: planID, activePlanID: "plan_cueball", currentOrdinal: 4,
                lessonCount: 9, items: items
            ).advancedCount,
            0
        )
        var current: Int? = 4
        for _ in 0..<20 {
            current = OfficialPlanProgressRules.settle(
                planID: planID, activePlanID: planID, currentOrdinal: current,
                lessonCount: 9, items: items
            ).currentOrdinal
        }
        XCTAssertEqual(current, 6)
    }

    func test_service_freezesRoles_deduplicatesUnfinished_andAllowsRepeatAfterCompletion() throws {
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = activePlan(plan: plan, ordinal: 4)
        let service = TodayTrainingScheduleService(
            context: context,
            now: { Date(timeIntervalSince1970: 1_788_393_600) },
            timeZone: TimeZone(secondsFromGMT: 0)!
        , access: domainAccess)
        let selected = Set([plan.lessons[4].id, plan.lessons[6].id])
        let first = try service.addOfficialLessons(plan: plan, lessonIDs: selected, activePlan: active)
        XCTAssertEqual(first.count, 2)
        let schedule = try XCTUnwrap(try service.today(ownerKey: owner, createIfNeeded: false))
        XCTAssertEqual(schedule.items.first(where: { $0.lessonId == plan.lessons[4].id })?.progressRole,
                       TodayScheduleProgressRole.advanceEligible)
        XCTAssertEqual(schedule.items.first(where: { $0.lessonId == plan.lessons[6].id })?.progressRole,
                       TodayScheduleProgressRole.preview)

        let second = try service.addOfficialLessons(plan: plan, lessonIDs: selected, activePlan: active)
        XCTAssertEqual(second.count, 2)
        XCTAssertEqual(schedule.items.count, 2, "unfinished source must deduplicate")

        let current = try XCTUnwrap(schedule.items.first { $0.lessonId == plan.lessons[4].id })
        current.state = TodayScheduleItemState.completed
        current.completedAt = Date()
        try context.save()
        _ = try service.addOfficialLessons(
            plan: plan, lessonIDs: [plan.lessons[4].id], activePlan: active
        )
        XCTAssertEqual(schedule.items.filter { $0.lessonId == plan.lessons[4].id }.count, 2,
                       "completed source can be scheduled as a real repeat")
    }

    func test_persistentSettlement_handlesReverseOrder_finalCompletion_andReplay() throws {
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = activePlan(plan: plan, ordinal: 4)
        let service = TodayTrainingScheduleService(context: context, access: domainAccess)
        _ = try service.addOfficialLessons(
            plan: plan,
            lessonIDs: [plan.lessons[4].id, plan.lessons[5].id],
            activePlan: active
        )
        let schedule = try XCTUnwrap(try service.today(ownerKey: owner, createIfNeeded: false))
        let current = try XCTUnwrap(schedule.items.first { $0.lessonId == plan.lessons[4].id })
        let next = try XCTUnwrap(schedule.items.first { $0.lessonId == plan.lessons[5].id })

        next.state = TodayScheduleItemState.completed
        XCTAssertEqual(try PlanProgressService.settleCompletedScheduleItem(next, context: context), .none)
        XCTAssertEqual(active.currentLessonId, plan.lessons[4].id)
        current.state = TodayScheduleItemState.completed
        XCTAssertEqual(try PlanProgressService.settleCompletedScheduleItem(current, context: context),
                       .advanced(2))
        XCTAssertEqual(active.currentLessonId, plan.lessons[6].id)
        for _ in 0..<20 {
            XCTAssertEqual(try PlanProgressService.settleCompletedScheduleItem(current, context: context), .none)
        }
        XCTAssertEqual(active.currentLessonId, plan.lessons[6].id)

        let finalActive = activePlan(plan: plan, ordinal: plan.lessons.count - 1,
                                     replacing: active)
        _ = try service.addOfficialLessons(
            plan: plan, lessonIDs: [plan.lessons.last!.id], activePlan: finalActive
        )
        let finalItem = try XCTUnwrap(schedule.items.last { $0.lessonId == plan.lessons.last!.id })
        finalItem.state = TodayScheduleItemState.completed
        XCTAssertEqual(try PlanProgressService.settleCompletedScheduleItem(finalItem, context: context),
                       .completed)
        XCTAssertNil(finalActive.currentLessonId)
        XCTAssertEqual(finalActive.status, "completed")
        XCTAssertNotNil(finalActive.completedAt)
    }

    func test_reorderDoesNotChangeFrozenRole_andStartedItemCannotBeDeleted() throws {
        let service = TodayTrainingScheduleService(context: context, access: domainAccess)
        let first = try addedItem(service.addLibraryDrill(id: "drill_c001", title: "直线球",
                                                          ownerKey: owner))
        let second = try addedItem(service.addLibraryDrill(id: "drill_c002", title: "定杆",
                                                           ownerKey: owner))
        let frozen = first.progressRole
        let schedule = try XCTUnwrap(first.schedule)
        try service.reorderUnfinished([second.id, first.id], in: schedule)
        XCTAssertEqual(schedule.items.sorted { $0.orderIndex < $1.orderIndex }.map(\.id),
                       [second.id, first.id])
        XCTAssertEqual(first.progressRole, frozen)
        try service.markStarted(first)
        XCTAssertThrowsError(try service.removePending(first))
        try service.abandon(first)
        XCTAssertEqual(first.state, TodayScheduleItemState.abandoned)
    }

    func testFailedPendingRemovalKeepsRowAndDraftThroughNextSaveAndRetry() throws {
        enum Failure: Error { case disk }
        var clock = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { clock }, access: domainAccess)
        let row = try addedItem(service.addLibraryDrill(id: "drill_c001", title: "直线球", ownerKey: owner))
        let sibling = try addedItem(service.addLibraryDrill(id: "drill_c002", title: "定杆", ownerKey: owner))
        let day = try XCTUnwrap(row.schedule)
        let timestamp = day.updatedAt
        let ids = [row.id, sibling.id]
        let payload = row.payloadSnapshot
        // Keep the user's edits pending for the entire synchronous fault injection.
        context.autosaveEnabled = false
        let draft = TodayTrainingSchedule(ownerKey: owner, localDayKey: "2025-12-01")
        context.insert(draft)
        sibling.sourceTitleSnapshot = "原文 slow"
        clock = clock.addingTimeInterval(60)
        var attempts = 0
        XCTAssertThrowsError(try service.removePending(row, persist: { staged in
            attempts += 1
            XCTAssertFalse(staged === self.context)
            XCTAssertEqual(try staged.fetch(FetchDescriptor<TodayScheduleItem>()).map(\.id), [ids[1]])
            throw Failure.disk
        })) { XCTAssertEqual($0 as? Failure, .disk) }
        XCTAssertEqual(attempts, 1)
        XCTAssertTrue(context.deletedModelsArray.isEmpty)
        XCTAssertTrue(context.insertedModelsArray.contains { $0.persistentModelID == draft.persistentModelID })
        XCTAssertEqual(day.items.sorted { $0.orderIndex < $1.orderIndex }.map(\.id), ids)
        XCTAssertEqual(day.updatedAt, timestamp)
        XCTAssertEqual(row.state, TodayScheduleItemState.pending)
        XCTAssertEqual(row.payloadSnapshot, payload)
        XCTAssertEqual(sibling.sourceTitleSnapshot, "原文 slow")
        func storedItems() throws -> [(id: UUID, sourceTitleSnapshot: String)] {
            let read = ModelContext(container)
            return try read.fetch(FetchDescriptor<TodayScheduleItem>(sortBy: [SortDescriptor(\.orderIndex)]))
                .map { ($0.id, $0.sourceTitleSnapshot) }
        }
        XCTAssertEqual(try storedItems().map(\.id), ids)
        XCTAssertEqual(try storedItems().last?.sourceTitleSnapshot, "定杆")
        try context.saveTrainingChanges()
        XCTAssertEqual(try storedItems().map(\.id), ids)
        XCTAssertEqual(try storedItems().last?.sourceTitleSnapshot, "原文 slow")
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TodayTrainingSchedule>()), 2)
        try service.removePending(row)
        XCTAssertEqual(day.items.map(\.id), [ids[1]])
        XCTAssertEqual(try storedItems().map(\.id), [ids[1]])
        XCTAssertEqual(day.updatedAt, clock)
        sibling.sourceTitleSnapshot = "after retry"
        try context.saveTrainingChanges()
        XCTAssertEqual(try storedItems().map(\.id), [ids[1]])
        XCTAssertEqual(try storedItems().first?.sourceTitleSnapshot, "after retry")
    }

    func testMixedCarrySaveFailureRestoresUnarchivedDayAndRetriesOnce() throws {
        try verifyFailedCarry(existingDay: false)
    }

    func testMixedCarrySaveFailurePreservesTodaysOtherRowsAndDraft() throws {
        try verifyFailedCarry(existingDay: true)
    }

    private func verifyFailedCarry(existingDay: Bool) throws {
        enum Failure: Error { case disk }
        var now = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { now }, access: domainAccess)
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = activePlan(plan: plan, ordinal: 0)
        let lesson = plan.lessons[0].id
        _ = try service.addOfficialLessons(plan: plan, lessonIDs: [lesson], activePlan: active)
        let library = try addedItem(service.addLibraryDrill(id: "drill_c001", title: "原文", ownerKey: owner))
        let source = try XCTUnwrap(library.schedule)
        let bytes = library.payloadSnapshot
        now = now.addingTimeInterval(86_400)
        let retained = existingDay ? try addedItem(service.addLibraryDrill(
            id: "drill_c010", title: "今天", ownerKey: owner)) : nil
        let current = retained?.schedule
        let currentTimestamp = current?.updatedAt
        let archivedAt = source.archivedAt
        let updatedAt = source.updatedAt
        let count = existingDay ? 2 : 1
        let rows = existingDay ? 3 : 2
        now = now.addingTimeInterval(15)
        // A main-context autosave can otherwise race the injected failure on iOS 17.
        // Unrelated unsaved state must not be committed or discarded on failure.
        context.autosaveEnabled = false
        let pending = UserActivePlan(planId: "untouched", ownerKey: "guest:other")
        context.insert(pending)
        var attempts = 0
        XCTAssertThrowsError(try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan, expectedSourceID: source.id,
            save: {
                try TrainingReadCommit.save(self.context, persist: { staged in
                    attempts += 1
                    XCTAssertEqual(try staged.fetch(FetchDescriptor<TodayScheduleItem>()).count, rows + 2)
                    throw Failure.disk
                })
            }
        )) { XCTAssertEqual($0 as? Failure, .disk) }
        XCTAssertEqual(attempts, 1)
        XCTAssertEqual(current?.updatedAt, currentTimestamp)
        XCTAssertEqual(current?.items.map(\.id) ?? [], retained.map { [$0.id] } ?? [])
        XCTAssertEqual(source.archivedAt, archivedAt)
        XCTAssertEqual(source.updatedAt, updatedAt)
        XCTAssertEqual(source.items.count, 2)
        XCTAssertEqual(library.payloadSnapshot, bytes)
        context.processPendingChanges()
        let reader = ModelContext(container)
        for db in [try XCTUnwrap(context), reader] {
            XCTAssertEqual(try db.fetch(FetchDescriptor<TodayTrainingSchedule>()).count, count)
            XCTAssertEqual(try db.fetch(FetchDescriptor<TodayScheduleItem>()).count, rows)
            let plans = try db.fetch(FetchDescriptor<UserActivePlan>())
            XCTAssertEqual(plans.contains { $0.planId == "untouched" }, db === context)
        }
        context.delete(pending)
        let copied = try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan, expectedSourceID: source.id)
        XCTAssertEqual(copied.count, 2)
        XCTAssertTrue(try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan, expectedSourceID: source.id).isEmpty)
        let committed = ModelContext(container)
        let days = try committed.fetch(FetchDescriptor<TodayTrainingSchedule>())
        XCTAssertEqual(days.count, 2)
        let today = try XCTUnwrap(days.first { $0.archivedAt == nil })
        let items = today.items.sorted { $0.orderIndex < $1.orderIndex }
        XCTAssertEqual(items.map(\.sourceId), (existingDay ? ["drill_c010"] : []) + [lesson, "drill_c001"])
        XCTAssertEqual(items.last?.payloadSnapshot, bytes)
        XCTAssertEqual(items.first { $0.sourceId == lesson }?.progressRole, TodayScheduleProgressRole.advanceEligible)
    }

    func testCarryLibraryDoesNotRequireUnrelatedPremiumPlan() throws {
        var now = Date(timeIntervalSince1970: 1_788_393_600)
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_intermediate"))
        XCTAssertTrue(plan.isPremium)
        let active = activePlan(plan: plan, ordinal: 0)
        let access = ProContentAccess(decision: { $0 ? .requiresPro : .allowed }, drillRequirement: { _ in false })
        let service = TodayTrainingScheduleService(context: context, now: { now }, access: access)
        let source = try addedItem(service.addLibraryDrill(id: "drill_c001", title: "原文", ownerKey: owner))
        now = now.addingTimeInterval(86_400)
        let items = try service.carryForwardLatestUnfinished(ownerKey: owner, activePlan: active, officialPlan: plan)
        XCTAssertEqual(items.count, 1)
        let copy = try addedItem(XCTUnwrap(items.first))
        XCTAssertEqual(copy.payloadSnapshot, source.payloadSnapshot)
        XCTAssertEqual(copy.sourceKind, TodayScheduleSourceKind.libraryDrill)
    }

    func testMixedCarryAfterExpiryRequiresEverySourceBeforeWriting() throws {
        var now = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { now }, access: domainAccess)
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = activePlan(plan: plan, ordinal: 0)
        _ = try service.addOfficialLessons(plan: plan, lessonIDs: [plan.lessons[0].id], activePlan: active)
        let item = try addedItem(service.addLibraryDrill(id: "drill_c069", title: "保留原文", ownerKey: owner))
        let source = try XCTUnwrap(item.schedule)
        let updated = source.updatedAt
        let payload = item.payloadSnapshot
        now = now.addingTimeInterval(86_400)
        let expired = TodayTrainingScheduleService(context: context, now: { now }, access: ProContentAccess(
            decision: { $0 ? .requiresPro : .allowed }, drillRequirement: { $0 == "drill_c069" }
        ))
        XCTAssertThrowsError(try expired.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan, expectedSourceID: source.id,
            save: { XCTFail("Check all entitlements before saving") }
        )) { XCTAssertEqual($0 as? ProContentAccess.Failure, .proRequired) }
        XCTAssertNil(source.archivedAt)
        XCTAssertEqual(source.updatedAt, updated)
        XCTAssertEqual(item.payloadSnapshot, payload)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TodayTrainingSchedule>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TodayScheduleItem>()), 2)
        let copied = try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan, expectedSourceID: source.id)
        XCTAssertEqual(copied.count, 2)
        XCTAssertNotNil(source.archivedAt)
        XCTAssertTrue(try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan, expectedSourceID: source.id).isEmpty)
    }

    func testMixedCarryWithoutCurrentPlanCannotPartiallyWrite() throws {
        var now = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { now }, access: domainAccess)
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: planID))
        let active = activePlan(plan: plan, ordinal: 0)
        _ = try service.addOfficialLessons(plan: plan, lessonIDs: [plan.lessons[0].id], activePlan: active)
        let item = try addedItem(service.addLibraryDrill(id: "drill_c001", title: "保留原文", ownerKey: owner))
        let source = try XCTUnwrap(item.schedule)
        now = now.addingTimeInterval(86_400)
        XCTAssertThrowsError(try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: nil, expectedSourceID: source.id
        )) { XCTAssertEqual($0 as? TodayTrainingScheduleService.Error, .sourceUnavailable) }
        XCTAssertNil(source.archivedAt)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TodayTrainingSchedule>()), 1)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TodayScheduleItem>()), 2)
        let retry = try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: active, officialPlan: plan, expectedSourceID: source.id)
        XCTAssertEqual(retry.count, 2)
    }

    func testMountedHomeOffersUnarchivedYesterdayWithoutWritingUntilExplicitCarry() throws {
        let utc = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        var clock = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { clock }, timeZone: utc, access: domainAccess)
        let row = try addedItem(service.addLibraryDrill(id: "drill_c010", title: "旧名称", ownerKey: owner))
        let first = try XCTUnwrap(row.schedule)
        let bytes = row.payloadSnapshot
        let initialDate = first.updatedAt
        let untouchedCount = try context.fetchCount(FetchDescriptor<TodayTrainingSchedule>())
        func candidate(_ date: Date, zone: TimeZone) -> TodayTrainingSchedule? {
            TodayTrainingScheduleService.latestPriorUnfinished(in: [first], ownerKey: owner,
                before: TodayTrainingScheduleService.localDayKey(for: date, timeZone: zone))
        }
        XCTAssertNil(candidate(clock, zone: utc))
        // Midnight without leaving the page or calling today().
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        clock = calendar.startOfDay(for: clock).addingTimeInterval(86_400)
        XCTAssertNil(candidate(clock.addingTimeInterval(-1), zone: utc))
        XCTAssertNil(candidate(clock, zone: try XCTUnwrap(TimeZone(secondsFromGMT: -3600))))
        XCTAssertEqual(candidate(clock, zone: utc)?.id, first.id)
        XCTAssertNil(TodayTrainingScheduleService.latestPriorUnfinished(in: [first], ownerKey: owner + ".other",
            before: TodayTrainingScheduleService.localDayKey(for: clock, timeZone: utc)))
        XCTAssertTrue(try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: nil, officialPlan: nil, expectedSourceID: UUID()).isEmpty)
        XCTAssertNil(first.archivedAt)
        XCTAssertEqual(first.updatedAt, initialDate)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TodayTrainingSchedule>()), untouchedCount)
        let added = try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: nil, officialPlan: nil, expectedSourceID: first.id)
        let copy = try addedItem(XCTUnwrap(added.first))
        XCTAssertNotEqual(copy.id, row.id)
        XCTAssertEqual(copy.payloadSnapshot, bytes)
        XCTAssertEqual(first.archivedAt, clock)
        XCTAssertTrue(try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: nil, officialPlan: nil, expectedSourceID: first.id).isEmpty)
        XCTAssertEqual(copy.schedule?.items.count, 1)
        XCTAssertEqual(row.payloadSnapshot, bytes)
        XCTAssertEqual(row.state, TodayScheduleItemState.pending)
    }

    func test_crossDayArchivesWithoutAutoCarry_thenCopiesFreshItems() throws {
        var clock = Date(timeIntervalSince1970: 1_788_393_600)
        let utc = TimeZone(secondsFromGMT: 0)!
        let service = TodayTrainingScheduleService(context: context, now: { clock }, timeZone: utc, access: domainAccess)
        let oldItem = try addedItem(service.addLibraryDrill(id: "drill_c010", title: "定杆",
                                                            ownerKey: owner))
        let yesterday = try XCTUnwrap(oldItem.schedule)

        clock = clock.addingTimeInterval(86_400)
        let today = try XCTUnwrap(try service.today(ownerKey: owner))
        XCTAssertNotNil(yesterday.archivedAt)
        XCTAssertTrue(today.items.isEmpty, "unfinished items must not auto-pile into a new day")
        XCTAssertEqual(try service.latestArchivedWithUnfinished(ownerKey: owner)?.id, yesterday.id)

        let copied = try service.carryForwardLatestUnfinished(
            ownerKey: owner, activePlan: nil, officialPlan: nil
        )
        XCTAssertEqual(copied.count, 1)
        XCTAssertEqual(today.items.count, 1)
        XCTAssertNotEqual(today.items[0].id, oldItem.id)
        XCTAssertEqual(today.items[0].payloadSnapshot, oldItem.payloadSnapshot)
        XCTAssertEqual(oldItem.state, TodayScheduleItemState.pending)
    }

    func test_timezoneBoundary_andEstimateAreDeterministic() {
        let instant = Date(timeIntervalSince1970: 1_788_393_600)
        XCTAssertNotEqual(
            TodayTrainingScheduleService.localDayKey(
                for: instant, timeZone: TimeZone(secondsFromGMT: 14 * 3600)!
            ),
            TodayTrainingScheduleService.localDayKey(
                for: instant, timeZone: TimeZone(secondsFromGMT: -10 * 3600)!
            )
        )
        XCTAssertEqual(PlanDurationEstimate.remainingWeeks(
            lessonCount: 9, currentOrdinal: 0, weeklyGoalDays: 4
        ), 3)
        XCTAssertEqual(PlanDurationEstimate.remainingWeeks(
            lessonCount: 9, currentOrdinal: 5, weeklyGoalDays: 4
        ), 1)
        XCTAssertEqual(PlanDurationEstimate.remainingWeeks(
            lessonCount: 9, currentOrdinal: 5, weeklyGoalDays: 3
        ), 2)
        XCTAssertEqual(PlanDurationEstimate.remainingWeeks(
            lessonCount: 9, currentOrdinal: nil, weeklyGoalDays: 4
        ), 0)
    }

    private func activePlan(
        plan: OfficialPlan,
        ordinal: Int,
        replacing old: UserActivePlan? = nil
    ) -> UserActivePlan {
        if let old { context.delete(old) }
        let active = UserActivePlan(planId: plan.id, ownerKey: owner)
        active.currentLessonId = plan.lessons[ordinal].id
        active.status = "active"
        if let stage = plan.stages.first(where: { $0.lessons.contains(where: { $0.id == active.currentLessonId }) }) {
            active.currentWeek = stage.order
            active.currentDay = plan.lessons[ordinal].order
        }
        context.insert(active)
        try? context.save()
        return active
    }

    private func addedItem(_ result: TodayTrainingScheduleService.AddResult) throws -> TodayScheduleItem {
        switch result {
        case .added(let item): return item
        case .alreadyPresent: throw XCTSkip("expected a newly added item")
        }
    }
}


/// Exercises authorization at write and session boundaries, independently of presentation locks.
@MainActor
final class ProContentBoundaryTests: XCTestCase {
    private var premium = false
    private var store: ModelContainer!
    private var db: ModelContext { store.mainContext }
    private var access: ProContentAccess {
        ProContentAccess(decision: { [unowned self] required in
            required && !self.premium ? .requiresPro : .allowed
        }, drillRequirement: { id in
            guard id == "drill_c001" || id == "drill_c002" else { return nil }
            return id == "drill_c002"
        })
    }
    override func setUp() {
        super.setUp()
        premium = false
        store = ModelContainerFactory.makeInMemoryContainer()
    }
    override func tearDown() { store = nil; super.tearDown() }

    func testDeniedLibraryInsertionLeavesNoEmptySchedule() throws {
        let service = TodayTrainingScheduleService(context: db, access: access)
        XCTAssertThrowsError(try service.addLibraryDrill(id: "drill_c002", title: "Pro", ownerKey: CurrentOwnerContext.shared.ownerKey))
        XCTAssertEqual(try db.fetchCount(FetchDescriptor<TodayTrainingSchedule>()), 0)
        XCTAssertEqual(try db.fetchCount(FetchDescriptor<TodayScheduleItem>()), 0)
        XCTAssertThrowsError(try access.requireDrills(["unknown"]))
    }

    func testMixedTemplateDenialDoesNotPartiallyWrite() throws {
        let template = CustomPlan(name: "混合", sessionsPerWeek: 1)
        db.insert(template)
        template.drills = [CustomPlanDrill(drillId: "drill_c001", drillNameZh: "免费", roundsPerFormation: 1, order: 0),
                           CustomPlanDrill(drillId: "drill_c002", drillNameZh: "Pro", roundsPerFormation: 1, order: 1)]
        try db.save()
        XCTAssertThrowsError(try TodayTrainingScheduleService(context: db, access: access).addTemplate(template))
        XCTAssertEqual(try db.fetchCount(FetchDescriptor<TodayTrainingSchedule>()), 0)
        XCTAssertEqual(template.drills.count, 2)
    }

    func testExpiryKeepsStartedCourseButRejectsNextAndRelaunch() async throws {
        premium = true
        let service = TodayTrainingScheduleService(context: db, access: access)
        _ = try service.addLibraryDrill(id: "drill_c001", title: "免费", ownerKey: CurrentOwnerContext.shared.ownerKey)
        _ = try service.addLibraryDrill(id: "drill_c002", title: "Pro", ownerKey: CurrentOwnerContext.shared.ownerKey)
        let schedule = try XCTUnwrap(try service.today(ownerKey: CurrentOwnerContext.shared.ownerKey))
        let items = schedule.items.sorted { $0.orderIndex < $1.orderIndex }
        // Start Pro first. The second course independently requires Pro too.
        let paid = try ScheduledTrainingBlock(item: items[1])
        let another = TodayScheduleItem(orderIndex: 2, sourceKind: items[1].sourceKind,
            sourceId: "second", sourceTitleSnapshot: "下一课", payloadSnapshot: items[1].payloadSnapshot,
            progressRole: TodayScheduleProgressRole.neutral)
        db.insert(another); another.schedule = schedule
        try db.save()
        let committedContext = ModelContext(db.container)
        committedContext.autosaveEnabled = false
        for itemID in [paid.scheduleItemID, another.id] {
            var query = FetchDescriptor<TodayScheduleItem>(predicate: #Predicate { $0.id == itemID })
            query.includePendingChanges = false
            let committedItems = try committedContext.fetch(query)
            XCTAssertEqual(committedItems.count, 1, "Each scheduled item must be committed before starting the writer")
            let committedItem = try XCTUnwrap(committedItems.first)
            XCTAssertEqual(committedItem.schedule?.ownerKey, CurrentOwnerContext.shared.ownerKey)
            XCTAssertEqual(committedItem.state, TodayScheduleItemState.pending)
        }
        let next = try ScheduledTrainingBlock(item: another)
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence([paid, next]), access: access)
        await vm.loadDrills()
        XCTAssertFalse(vm.drills.isEmpty)
        premium = false
        XCTAssertTrue(vm.authorizeDrill(at: 0))
        let nextIndex = paid.drills.count
        XCTAssertFalse(vm.authorizeDrill(at: nextIndex))
        let denied = try XCTUnwrap(vm.saveFailure)
        for language in CueLanguage.allCases {
            XCTAssertEqual(denied.text(in: language), language.text(.planDetailPro))
        }
        vm.completeSet(drillIndex: 0, setIndex: 0)
        await vm.saveTraining(context: db)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        XCTAssertEqual(try db.fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertEqual(another.state, TodayScheduleItemState.pending)
        let relaunched = ActiveTrainingViewModel(mode: .scheduled(paid), access: access)
        await relaunched.loadDrills()
        XCTAssertTrue(relaunched.drills.isEmpty)
        XCTAssertNotNil(relaunched.saveError)
        let blocked = try XCTUnwrap(relaunched.saveFailure)
        for language in CueLanguage.allCases {
            XCTAssertEqual(blocked.text(in: language), language.text(.planDetailPro))
        }
    }

    func testDeniedFreeDrillUsesCurrentLanguageWithoutAddingDrill() async throws {
        // The synthetic c002 ID in the schedule tests has no bundled content.
        let content = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c076"))
        XCTAssertEqual(content.id, "drill_c076")
        XCTAssertTrue(content.isPremium)
        let policies: [(Bool?, ProAccessPolicy.Decision, CueLanguage.Key)] = [
            (nil, .allowed, .planDetailUnavailable),
            (true, .requiresLogin, .planDetailLogin),
            (true, .checkingEntitlements, .planDetailChecking),
            (true, .requiresPro, .planDetailPro)
        ]
        for (requirement, decision, expected) in policies {
            let policy = ProContentAccess(decision: { premium in
                XCTAssertTrue(premium)
                return decision
            }, drillRequirement: { id in
                XCTAssertEqual(id, content.id)
                return requirement
            })
            let vm = ActiveTrainingViewModel(mode: .free, access: policy)
            await vm.loadDrills()
            vm.addDrill(content)
            XCTAssertTrue(vm.drills.isEmpty)
            let failure = try XCTUnwrap(vm.saveFailure)
            for language in CueLanguage.allCases {
                XCTAssertEqual(failure.text(in: language), language.text(expected))
            }
        }
    }

    func testAccountSwitchInvalidatesRunningSession() async throws {
        let vm = ActiveTrainingViewModel(mode: .free, access: access)
        await vm.loadDrills()
        let owner = CurrentOwnerContext.shared.ownerKey
        defer { CurrentOwnerContext.shared.setOwnerKey(owner) }
        CurrentOwnerContext.shared.useAccount(userID: "different-owner")
        await vm.saveTraining(context: db)
        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertEqual(try db.fetchCount(FetchDescriptor<TrainingSession>()), 0)
    }
}


#if DEBUG
/// D4: actual Bundle reads/decodes through the arrangement and history consumers.
/// Each test owns its profiler namespace; no global reset or network fixture is used.
@MainActor
final class BundleContentReuseTests: XCTestCase {
    func testAllOfficialLessonDosesAgainstLanguageInventory() throws {
        let identifiers = ["plan_accuracy", "plan_accuracy3", "plan_advanced", "plan_beginner",
                           "plan_cueball", "plan_english", "plan_force", "plan_fullskill",
                           "plan_intermediate", "plan_positioning", "plan_positioning2", "plan_separation"]
        var lessons = Set<String>()
        var rows: [[String]] = []
        let context = BundleContentReadContext(bundle: .main, contentVersion: "bundle")
        for id in identifiers {
            let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: id))
            XCTAssertEqual(plan.id, id)
            for lesson in plan.lessons {
                XCTAssertTrue(lessons.insert(lesson.id).inserted)
                for phase in lesson.phases {
                    for ref in phase.drills {
                        let drill = try XCTUnwrap(context.drill(ref.drillId))
                        let dose = TrainingDoseResolver.resolve(
                            content: drill, dose: ref.dose,
                            formationOptions: TrainingDoseResolver.formationOptions(forDrillId: ref.drillId)
                        )
                        let sets = dose.plannedSets
                        XCTAssertFalse(sets.isEmpty, lesson.id)
                        XCTAssertEqual(sets.count, dose.totalRounds)
                        XCTAssertEqual(sets.reduce(0) { $0 + $1.targetBalls }, dose.totalBalls)
                        let groups = dose.groups.map { group in
                            [group.formationToken ?? "-", String(group.rounds), String(group.ballsPerRound)]
                                .joined(separator: "/")
                        }
                        rows.append([lesson.id, phase.type, ref.drillId] + groups)
                    }
                }
            }
        }
        let data = try JSONEncoder().encode(rows)
        let evidence = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        evidence.name = "official-lesson-doses"
        evidence.lifetime = .keepAlways
        add(evidence)
        XCTAssertEqual(lessons.count, 129)
        XCTAssertEqual(rows.count, 365)
    }

    private let clock = Date(timeIntervalSince1970: 1_788_393_600)
    private let owner = "guest:d4-content"

    private func readContext(_ probe: String, bypass: Bool = false,
                             bundle: Bundle = .main, version: String = "bundle") -> BundleContentReadContext {
        let context = BundleContentReadContext(bundle: bundle, contentVersion: version)
        context.probeNamespace = probe
        context.bypassMemoForTesting = bypass
        return context
    }

    private func count(_ probe: String, _ event: String = "drill.decode") -> Int {
        PerformanceProfiler.callCount(for: probe + "." + event)
    }

    private func makePlan(ids: [String]) throws -> OfficialPlan {
        let refs: [[String: Any]] = ids.enumerated().map {
            ["drillId": $0.element, "dose": ["roundsPerFormation": $0.offset % 3 + 1]]
        }
        let payload: [String: Any] = ["id": "plan_d4", "nameZh": "冻结计划", "nameEn": "Frozen",
            "targetLevel": "L0", "estimatedMinutesPerLesson": 75, "isPremium": false,
            "description": "fixture", "stages": [["id": "stage", "order": 1, "title": "阶段",
                "goal": "目标", "lessons": [["id": "lesson", "order": 1, "title": "课程",
                    "summary": "说明", "phases": [["type": "focused", "durationMinutes": 75,
                        "drills": refs]]]]]]]
        return try JSONDecoder().decode(OfficialPlan.self, from: JSONSerialization.data(withJSONObject: payload))
    }

    private func item(_ result: TodayTrainingScheduleService.AddResult) throws -> TodayScheduleItem {
        switch result { case .added(let item), .alreadyPresent(let item): return item }
    }

    /// All persisted business fields, except the independently generated row/schedule UUIDs.
    private func state(_ item: TodayScheduleItem) throws -> NSDictionary {
        let nilValue = NSNull()
        let schedule = try XCTUnwrap(item.schedule)
        return ["order": item.orderIndex, "kind": item.sourceKind, "source": item.sourceId,
            "parent": item.sourceParentId as Any? ?? nilValue, "title": item.sourceTitleSnapshot,
            "subtitle": item.sourceSubtitleSnapshot as Any? ?? nilValue,
            "payloadVersion": item.payloadVersion, "payload": try JSONSerialization.jsonObject(with: item.payloadSnapshot),
            "role": item.progressRole, "plan": item.planId as Any? ?? nilValue,
            "lesson": item.lessonId as Any? ?? nilValue, "state": item.state,
            "started": item.startedAt as Any? ?? nilValue, "completed": item.completedAt as Any? ?? nilValue,
            "session": item.trainingSessionId as Any? ?? nilValue, "created": item.createdAt,
            "migration": item.migrationKey as Any? ?? nilValue, "owner": schedule.ownerKey,
            "day": schedule.localDayKey, "calendar": schedule.calendarIdentifier,
            "timeZone": schedule.timeZoneIdentifier, "scheduleCreated": schedule.createdAt,
            "scheduleUpdated": schedule.updatedAt, "archived": schedule.archivedAt as Any? ?? nilValue] as NSDictionary
    }

    func testOfficialArrangementReusesActualDecodesAndPreservesEveryFrozenField() throws {
        let indexURL = try XCTUnwrap(Bundle.main.url(forResource: "index", withExtension: "json", subdirectory: "Drills"))
        let index = try JSONDecoder().decode(DrillIndex.self, from: Data(contentsOf: indexURL))
        let ids = Array(index.allDrillIds.sorted().prefix(12))
        XCTAssertEqual(ids.count, 12)
        let plan = try makePlan(ids: (0..<60).map { ids[$0 % ids.count] })
        var results: [NSDictionary] = []
        var decisions: [[Bool]] = []
        for bypass in [true, false] {
            let store = ModelContainerFactory.makeInMemoryContainer()
            let db = store.mainContext
            let active = UserActivePlan(planId: plan.id, ownerKey: owner)
            active.currentLessonId = "lesson"; active.status = "active"
            db.insert(active); try db.save()
            let probe = "D4.official." + UUID().uuidString
            var flags: [Bool] = []; var contexts = 0
            let service = TodayTrainingScheduleService(context: db, now: { self.clock },
                timeZone: TimeZone(secondsFromGMT: 0)!, access: .bundled(decision: { flags.append($0); return .allowed }),
                makeContentReadContext: { contexts += 1; return self.readContext(probe, bypass: bypass) })
            let added = try service.addOfficialLessons(plan: plan, lessonIDs: ["lesson"], activePlan: active)
            results.append(try state(try item(XCTUnwrap(added.first))))
            decisions.append(flags)
            XCTAssertEqual(count(probe), bypass ? 120 : 12)
            XCTAssertEqual(count(probe, "drill.read"), bypass ? 120 : 12)
            XCTAssertEqual(contexts, 1)
            let prior = count(probe)
            _ = try service.addOfficialLessons(plan: plan, lessonIDs: ["lesson"], activePlan: active)
            XCTAssertEqual(count(probe) - prior, bypass ? 60 : 12, "a new operation cannot reuse prior content")
            XCTAssertEqual(contexts, 2)
            XCTAssertEqual(try db.fetchCount(FetchDescriptor<TodayScheduleItem>()), 1)
            let proof: [String: Any] = ["memoBypassed": bypass, "references": 60, "uniqueIDs": ids.count,
                "firstOperationDecodes": prior, "secondOperationDecodes": count(probe) - prior,
                "totalReads": count(probe, "drill.read"), "transactionContexts": contexts,
                "rows": try db.fetchCount(FetchDescriptor<TodayScheduleItem>())]
            let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: proof, options: [.sortedKeys]),
                                          uniformTypeIdentifier: "public.json")
            attachment.name = "D4-official-real-decodes-\(bypass ? "uncached" : "memoized")"
            attachment.lifetime = .keepAlways; add(attachment)
        }
        XCTAssertEqual(results[0], results[1]); XCTAssertEqual(decisions[0], decisions[1])
        XCTAssertEqual(decisions[0].count, 2, "plan then aggregate drill decision")
        let changed = results[1].mutableCopy() as! NSMutableDictionary
        changed["role"] = "wrong-role"
        XCTAssertNotEqual(results[0], changed, "negative control: comparator must reject changed state")
        let payload = try XCTUnwrap(results[1]["payload"] as? NSDictionary)
        let changedPayload = payload.mutableCopy() as! NSMutableDictionary
        changedPayload["requiresPremium"] = true
        changed["role"] = results[1]["role"]; changed["payload"] = changedPayload
        XCTAssertNotEqual(results[0], changed, "negative control: comparator includes nested frozen fields")
    }

    func testTemplateAndLibraryKeepDifferentDoseOrderAndExplicitAccess() throws {
        var results: [[NSDictionary]] = []
        let templateID = UUID()
        for bypass in [true, false] {
            let store = ModelContainerFactory.makeInMemoryContainer(); let db = store.mainContext
            let probe = "D4.template." + UUID().uuidString
            let service = TodayTrainingScheduleService(context: db, now: { self.clock }, timeZone: TimeZone(secondsFromGMT: 0)!,
                access: .bundled(decision: { _ in .allowed }),
                makeContentReadContext: { self.readContext(probe, bypass: bypass) })
            let template = CustomPlan(name: "冻结模版", sessionsPerWeek: 1, ownerKey: owner)
            template.id = templateID
            template.drills = [CustomPlanDrill(drillId: "drill_c001", drillNameZh: "旧名B", roundsPerFormation: 3, order: 1),
                               CustomPlanDrill(drillId: "drill_c001", drillNameZh: "旧名A", roundsPerFormation: 1, order: 0)]
            db.insert(template); try db.save()
            let t = try item(service.addTemplate(template))
            XCTAssertEqual(count(probe), bypass ? 4 : 1)
            let l = try item(service.addLibraryDrill(id: "drill_c001", title: "冻结动作名", ownerKey: owner, roundsPerFormation: 2))
            XCTAssertEqual(count(probe), bypass ? 6 : 2)
            results.append([try state(t), try state(l)])
        }
        XCTAssertEqual(results[0], results[1])
        let store = ModelContainerFactory.makeInMemoryContainer(); var ids: [String] = []
        var custom = ProContentAccess.live
        custom.decision = { _ in .allowed }
        custom.drillRequirement = { ids.append($0); return false }
        let service = TodayTrainingScheduleService(context: store.mainContext, access: custom)
        let synthetic = try item(service.addLibraryDrill(id: "synthetic-d4", title: "自定义", ownerKey: owner))
        XCTAssertEqual(ids, ["synthetic-d4"])
        let frozen = try JSONDecoder().decode(ScheduledLibraryDrillPayload.self, from: synthetic.payloadSnapshot)
        XCTAssertEqual(frozen.resolvedDrill?.name, "自定义")
        XCTAssertNil(frozen.resolvedDrill?.requiresPremium)
    }

    func testEntitlementsAreRecheckedAndDenialDoesNotCreateSchedule() throws {
        let store = ModelContainerFactory.makeInMemoryContainer(); let db = store.mainContext
        var decision: ProAccessPolicy.Decision = .checkingEntitlements; var calls = 0
        var liveAccess = ProContentAccess.live
        liveAccess.decision = { _ in calls += 1; return decision }
        let service = TodayTrainingScheduleService(context: db, access: liveAccess)
        for (value, error) in [(ProAccessPolicy.Decision.checkingEntitlements, ProContentAccess.Failure.checking),
                               (.requiresLogin, .loginRequired), (.requiresPro, .proRequired)] {
            decision = value
            XCTAssertThrowsError(try service.addLibraryDrill(id: "drill_c001", title: "动作", ownerKey: owner)) {
                XCTAssertEqual($0 as? ProContentAccess.Failure, error)
            }
            XCTAssertEqual(try db.fetchCount(FetchDescriptor<TodayTrainingSchedule>()), 0)
            XCTAssertEqual(try db.fetchCount(FetchDescriptor<TodayScheduleItem>()), 0)
            XCTAssertFalse(db.hasChanges)
        }
        decision = .allowed
        _ = try service.addLibraryDrill(id: "drill_c001", title: "动作", ownerKey: owner)
        decision = .requiresPro
        XCTAssertThrowsError(try service.addLibraryDrill(id: "drill_c001", title: "动作", ownerKey: owner))
        XCTAssertEqual(calls, 5, "unfinished dedup cannot bypass the current access decision")
        XCTAssertEqual(try db.fetchCount(FetchDescriptor<TodayScheduleItem>()), 1)
    }

    private func temporaryBundle(_ data: Data) throws -> (URL, Bundle, URL) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("D4-\(UUID()).bundle")
        let category = try XCTUnwrap(DrillContentService.bundledResource(id: "drill_c001")).url.deletingLastPathComponent().lastPathComponent
        let directory = root.appendingPathComponent("Drills/" + category)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let info: [String: Any] = ["CFBundleIdentifier": "tests.d4." + UUID().uuidString, "CFBundleVersion": "1", "CFBundlePackageType": "BNDL"]
        try PropertyListSerialization.data(fromPropertyList: info, format: .xml, options: 0).write(to: root.appendingPathComponent("Info.plist"))
        let file = directory.appendingPathComponent("drill_c001.json"); try data.write(to: file)
        return (root, try XCTUnwrap(Bundle(url: root)), file)
    }

    func testFailedRealDecodeIsNotMemoizedAndMissingContentNeverBecomesFree() throws {
        let (root, bundle, file) = try temporaryBundle(Data("bad JSON".utf8))
        defer { try? FileManager.default.removeItem(at: root) }
        let probe = "D4.failure." + UUID().uuidString
        let content = readContext(probe, bundle: bundle)
        XCTAssertNil(content.drill("drill_c001")); XCTAssertNil(content.drill("drill_c001"))
        XCTAssertEqual(count(probe), 2)
        let source = try XCTUnwrap(DrillContentService.bundledResource(id: "drill_c001"))
        try Data(contentsOf: source.url).write(to: file, options: .atomic)
        XCTAssertNotNil(content.drill("drill_c001")); XCTAssertNotNil(content.drill("drill_c001"))
        XCTAssertEqual(count(probe), 3)
        let store = ModelContainerFactory.makeInMemoryContainer()
        let service = TodayTrainingScheduleService(context: store.mainContext,
            access: .bundled(decision: { _ in XCTFail("missing content must fail before decision"); return .allowed }))
        XCTAssertThrowsError(try service.addLibraryDrill(id: "missing-d4", title: "无内容", ownerKey: owner)) {
            XCTAssertEqual($0 as? ProContentAccess.Failure, .unavailable)
        }
        XCTAssertEqual(try store.mainContext.fetchCount(FetchDescriptor<TodayTrainingSchedule>()), 0)
    }

    func testHistoryMemoIncludesFullSourceIdentityAndContentVersion() throws {
        let probe = "D4.history." + UUID().uuidString
        var version = "v1"
        let resolver = TrainingSourceExistenceResolver(makeContentReadContext: { self.readContext(probe, version: version) })
        let original = TrainingSourceIdentity(ownerKey: owner, sessionID: UUID(), kind: TodayScheduleSourceKind.libraryDrill,
            parentID: nil, sourceID: "drill_c001", lessonID: nil)
        for _ in 0..<11 { XCTAssertTrue(resolver.exists(original, templateExists: { _ in XCTFail(); return false })) }
        XCTAssertEqual(count(probe), 1)
        var changes: [TrainingSourceIdentity] = []
        var value = original; value.ownerKey = "account:other"; changes.append(value)
        value = original; value.sessionID = UUID(); changes.append(value)
        value = original; value.parentID = "changed"; changes.append(value)
        value = original; value.lessonID = "changed"; changes.append(value)
        let alternateID = "drill_c003"
        XCTAssertNotNil(DrillContentService.bundledResource(id: alternateID), "Identity invalidation needs an existing second resource")
        value = original; value.sourceID = alternateID; changes.append(value)
        for changed in changes { XCTAssertTrue(resolver.exists(changed, templateExists: { _ in false })) }
        XCTAssertEqual(count(probe), 6)
        XCTAssertTrue(resolver.exists(original, templateExists: { _ in false }))
        version = "v2"
        XCTAssertTrue(resolver.exists(original, templateExists: { _ in false }))
        XCTAssertEqual(count(probe), 8)
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_beginner"))
        let official = TrainingSourceIdentity(ownerKey: owner, sessionID: original.sessionID,
            kind: TodayScheduleSourceKind.officialLesson, parentID: plan.id, sourceID: plan.lessons[0].id, lessonID: nil)
        XCTAssertTrue(resolver.exists(official, templateExists: { _ in false }))
        XCTAssertTrue(resolver.exists(official, templateExists: { _ in false }))
        XCTAssertEqual(count(probe, "plan.decode"), 1)
        var unknownLesson = official; unknownLesson.lessonID = "missing-lesson"
        XCTAssertFalse(resolver.exists(unknownLesson, templateExists: { _ in false }))
        XCTAssertEqual(count(probe, "plan.decode"), 2)
        let reference = TrainingSourceExistenceResolver(makeContentReadContext: { self.readContext(probe) })
        reference.bypassMemoForTesting = true
        let before = count(probe)
        for _ in 0..<11 { XCTAssertTrue(reference.exists(original, templateExists: { _ in false })) }
        XCTAssertEqual(count(probe) - before, 11)
    }

    func testHistoryFailureRetriesAndTemplatesAlwaysReadCurrentOwner() throws {
        let (root, bundle, file) = try temporaryBundle(Data("bad JSON".utf8))
        defer { try? FileManager.default.removeItem(at: root) }
        let probe = "D4.historyFailure." + UUID().uuidString
        let resolver = TrainingSourceExistenceResolver(makeContentReadContext: { self.readContext(probe, bundle: bundle) })
        var source = TrainingSourceIdentity(ownerKey: owner, sessionID: UUID(), kind: TodayScheduleSourceKind.libraryDrill,
            parentID: nil, sourceID: "drill_c001", lessonID: nil)
        XCTAssertFalse(resolver.exists(source, templateExists: { _ in false }))
        XCTAssertFalse(resolver.exists(source, templateExists: { _ in false }))
        XCTAssertEqual(count(probe), 2)
        let original = try XCTUnwrap(DrillContentService.bundledResource(id: "drill_c001"))
        try Data(contentsOf: original.url).write(to: file, options: .atomic)
        XCTAssertTrue(resolver.exists(source, templateExists: { _ in false }))
        XCTAssertEqual(count(probe), 3)
        let store = ModelContainerFactory.makeInMemoryContainer(); let db = store.mainContext
        let template = CustomPlan(name: "冻结模版", sessionsPerWeek: 1, ownerKey: owner)
        db.insert(template); try db.save()
        source.kind = TodayScheduleSourceKind.template; source.sourceID = template.id.uuidString
        var queries = 0
        func exists(_ identity: TrainingSourceIdentity) -> Bool {
            resolver.exists(identity) { id in
                queries += 1
                let ownerKey = identity.ownerKey
                return ((try? db.fetchCount(FetchDescriptor<CustomPlan>(predicate: #Predicate {
                    $0.ownerKey == ownerKey && $0.id == id
                }))) ?? 0) > 0
            }
        }
        XCTAssertTrue(exists(source)); XCTAssertTrue(exists(source))
        var other = source; other.ownerKey = "account:other"; XCTAssertFalse(exists(other))
        db.delete(template); try db.save(); XCTAssertFalse(exists(source))
        XCTAssertEqual(queries, 4)
        XCTAssertEqual(count(probe), 3, "mutable template checks cannot read or reuse Bundle facts")
    }
}
#endif

extension V54ScheduleDomainTests {
    func testHandbookReorderedScheduleSurvivesRemovalAndReopen() throws {
        let day = Date(timeIntervalSince1970: 1_788_393_600)
        let service = TodayTrainingScheduleService(context: context, now: { day }, access: domainAccess)
        var rows: [TodayScheduleItem] = []
        for (id, title) in [("drill_c001", "半台直线球"), ("drill_c010", "定杆停点"), ("drill_c042", "初级蛇彩")] {
            guard case .added(let item) = try service.addLibraryDrill(id: id, title: title, ownerKey: owner)
            else { return XCTFail("Expected a new item for \(id)") }
            rows.append(item)
        }
        let schedule = try XCTUnwrap(rows.first?.schedule)
        let order = [rows[2].id, rows[0].id, rows[1].id]
        let snapshots = [rows[2].payloadSnapshot, rows[1].payloadSnapshot]
        try service.reorderUnfinished(order, in: schedule)
        let reordered = ModelContext(container)
        let before = try reordered.fetch(FetchDescriptor<TodayScheduleItem>())
        XCTAssertEqual(before.sorted { $0.orderIndex < $1.orderIndex }.map(\.id), order)
        try service.removePending(rows[0])

        let reader = ModelContext(container)
        let reopened = TodayTrainingScheduleService(context: reader, now: { day }, access: domainAccess)
        let stored = try XCTUnwrap(reopened.today(ownerKey: owner, createIfNeeded: false))
        XCTAssertEqual(stored.id, schedule.id)
        let remaining = stored.items.sorted { $0.orderIndex < $1.orderIndex }
        XCTAssertEqual(remaining.map(\.id), [order[0], order[2]])
        XCTAssertEqual(remaining.map(\.sourceId), ["drill_c042", "drill_c010"])
        XCTAssertEqual(remaining.map(\.payloadSnapshot), snapshots)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<TodayScheduleItem>()), 2)
    }
}
