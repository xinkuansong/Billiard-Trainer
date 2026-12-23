import XCTest
import SwiftData
@testable import CuePhys

@MainActor
final class CustomPlanBuilderViewModelTests: XCTestCase {

    // Domain fixtures use synthetic IDs; entitlement rejection is covered by ProContentBoundaryTests.
    private var domainAccess: ProContentAccess { ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false }) }

    var container: ModelContainer!
    var context: ModelContext!

    override func setUp() {
        super.setUp()
        container = ModelContainerFactory.makeInMemoryContainer()
        context = container.mainContext
    }

    override func tearDown() {
        container = nil
        context = nil
        super.tearDown()
    }

    // MARK: - Initial state

    func test_save_afterOwnerChanges_doesNotCopyDraftIntoNewAccount() throws {
        let originalOwner = CurrentOwnerContext.shared.ownerKey
        defer { CurrentOwnerContext.shared.setOwnerKey(originalOwner) }
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "Owner A draft"
        vm.drillItems = [makeItem()]
        CurrentOwnerContext.shared.useAccount(userID: "pro-draft-owner-B")
        XCTAssertNil(vm.save(context: context))
        XCTAssertNotNil(vm.saveError)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<CustomPlan>()), 0)
    }

    func test_initial_state() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        XCTAssertTrue(vm.name.isEmpty)
        XCTAssertTrue(vm.drillItems.isEmpty)
        XCTAssertFalse(vm.showDrillPicker)
        XCTAssertNil(vm.saveError)
        XCTAssertNil(vm.editingPlanId)
        XCTAssertFalse(vm.isEditing)
        XCTAssertFalse(vm.canSave)
    }

    // MARK: - canSave validation

    func test_canSave_empty_name() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.drillItems = [makeItem()]
        vm.name = ""
        XCTAssertFalse(vm.canSave)
    }

    func test_canSave_whitespace_name() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.drillItems = [makeItem()]
        vm.name = "   "
        XCTAssertFalse(vm.canSave)
    }

    func test_canSave_empty_drills() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "Test Plan"
        XCTAssertFalse(vm.canSave)
    }

    func test_canSave_valid() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "My Plan"
        vm.drillItems = [makeItem()]
        XCTAssertTrue(vm.canSave)
    }

    // MARK: - Drill management

    func test_removeDrills() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.drillItems = [makeItem(), makeItem(), makeItem()]
        vm.removeDrills(at: IndexSet(integer: 1))
        XCTAssertEqual(vm.drillItems.count, 2)
    }

    func test_moveDrills() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        let item0 = makeItem(name: "First")
        let item1 = makeItem(name: "Second")
        vm.drillItems = [item0, item1]
        vm.moveDrills(from: IndexSet(integer: 0), to: 2)
        XCTAssertEqual(vm.drillItems[0].nameZh, "Second")
        XCTAssertEqual(vm.drillItems[1].nameZh, "First")
    }

    // MARK: - Update 遍数（v34 R9：倍数语义，球数 = 完整剂量 × 遍数）

    func test_updateRounds_clamped() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        let item = makeItem()
        vm.drillItems = [item]
        vm.updateRounds(for: item.id, rounds: 25)
        XCTAssertEqual(vm.drillItems[0].rounds, 20) // max 20
        XCTAssertEqual(vm.drillItems[0].id, item.id, "改遍数不应换掉行标识")

        vm.updateRounds(for: item.id, rounds: 0)
        XCTAssertEqual(vm.drillItems[0].rounds, 1) // min 1
    }

    /// 遍数倍数由计划存储；球数 = Σ (ballsPerRound × defaultRounds × 倍数)。
    func test_rounds_deriveBallsFromContent_perFormation() throws {
        let content = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c053"))
        let perFormation = try XCTUnwrap(content.sets.perFormation)

        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.addDrill(content)
        let item = try XCTUnwrap(vm.drillItems.first)
        // 默认遍数 = 1（完整剂量）
        XCTAssertEqual(item.rounds, 1)
        XCTAssertEqual(item.setCount, perFormation.reduce(0) { $0 + $1.defaultRounds })

        let multiplier = 2
        vm.updateRounds(for: item.id, rounds: multiplier)
        let updated = vm.drillItems[0]
        XCTAssertEqual(updated.rounds, multiplier)
        XCTAssertEqual(updated.setCount,
                       perFormation.reduce(0) { $0 + $1.defaultRounds * multiplier })
        XCTAssertEqual(updated.plannedSets.map(\.targetBalls),
                       perFormation.flatMap {
                           Array(repeating: $0.ballsPerRound, count: $0.defaultRounds * multiplier)
                       })
        XCTAssertEqual(updated.totalBalls,
                       perFormation.reduce(0) { $0 + $1.ballsPerRound * $1.defaultRounds * multiplier })
        XCTAssertEqual(vm.totalSetsCount, updated.setCount)
        XCTAssertEqual(vm.totalBallsCount, updated.totalBalls)
    }

    func test_updateRounds_unknown_id_no_crash() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.drillItems = [makeItem()]
        vm.updateRounds(for: UUID(), rounds: 5) // should not crash
    }

    /// 保存落库的是遍数倍数（`CustomPlanDrill.roundsPerFormation`，v34 R9）。
    func test_save_persistsRoundsPerFormation() throws {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "遍数计划"
        vm.drillItems = [makeItem(rounds: 4)]

        XCTAssertNotNil(vm.save(context: context))
        let plan = try XCTUnwrap(try context.fetch(FetchDescriptor<CustomPlan>()).first)
        XCTAssertEqual(plan.drills.first?.roundsPerFormation, 4)
    }

    // MARK: - Save

    func testRetryAfterSchedulingFailureKeepsOneTemplateAndOneSchedule() throws {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "原名 / My drill"
        vm.drillItems = [makeItem(name: "旧名字", rounds: 2)]
        let id = try XCTUnwrap(vm.saveForScheduling(context: context))
        let read = ModelContext(container)
        let original = try XCTUnwrap(try read.fetch(FetchDescriptor<CustomPlan>()).first)
        let unavailable = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in nil })
        XCTAssertThrowsError(try TodayTrainingScheduleService(context: read, access: unavailable).addTemplate(original)) {
            XCTAssertEqual($0 as? ProContentAccess.Failure, .unavailable)
        }
        XCTAssertEqual(try read.fetchCount(FetchDescriptor<TodayScheduleItem>()), 0)
        vm.name = "修改过的名字 / My drill"
        XCTAssertEqual(vm.saveForScheduling(context: context), id)
        let retry = ModelContext(container)
        let plans = try retry.fetch(FetchDescriptor<CustomPlan>())
        XCTAssertEqual(plans.count, 1)
        let plan = try XCTUnwrap(plans.first)
        XCTAssertEqual(plan.id, id)
        XCTAssertEqual(plan.name, vm.name)
        XCTAssertEqual(plan.drills.first?.drillNameZh, "旧名字")
        XCTAssertEqual(plan.drills.first?.roundsPerFormation, 2)
        let schedule = TodayTrainingScheduleService(context: retry, access: domainAccess)
        guard case let .added(added) = try schedule.addTemplate(plan),
              case let .alreadyPresent(same) = try schedule.addTemplate(plan) else {
            return XCTFail("A repeated add should reuse the unfinished schedule.")
        }
        XCTAssertEqual(added.id, same.id)
        XCTAssertEqual(try retry.fetchCount(FetchDescriptor<TodayScheduleItem>()), 1)
    }

    func testStaleEditorDoesNotResurrectDeletedTemplateOnFirstScheduleOrRetry() throws {
        let plan = CustomPlan(name: "用户原文 · {count}", sessionsPerWeek: 1,
                              ownerKey: CurrentOwnerContext.shared.ownerKey)
        let drill = CustomPlanDrill(drillId: "drill_c010", drillNameZh: "旧版定杆", roundsPerFormation: 2, order: 0)
        context.insert(plan)
        context.insert(drill)
        plan.drills = [drill]
        try context.save()
        let vm = CustomPlanBuilderViewModel(editingPlanId: plan.id, access: domainAccess)
        vm.loadExistingPlan(context: context)
        XCTAssertTrue(vm.canSave)
        let other = ModelContext(container)
        let removed = try XCTUnwrap(try other.fetch(FetchDescriptor<CustomPlan>()).first)
        other.deleteTrainingModel(removed)
        try other.saveTrainingChanges()
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<CustomPlan>()), 0)

        XCTAssertNil(vm.saveForScheduling(context: context))
        XCTAssertEqual(vm.saveError, .access(.unavailable))
        XCTAssertNil(vm.save(context: context))
        XCTAssertEqual(vm.saveError, .access(.unavailable))
        XCTAssertEqual(vm.name, "用户原文 · {count}")
        XCTAssertEqual(vm.drillItems.first?.nameZh, "旧版定杆")
        XCTAssertEqual(vm.drillItems.first?.rounds, 2)
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<CustomPlan>()), 0)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TodayScheduleItem>()), 0)
    }

    func testRetryDoesNotRecreateDeletedTemplate() throws {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "仅保存一次"
        vm.drillItems = [makeItem()]
        XCTAssertNotNil(vm.saveForScheduling(context: context))
        let edit = ModelContext(container)
        let plan = try XCTUnwrap(try edit.fetch(FetchDescriptor<CustomPlan>()).first)
        edit.deleteTrainingModel(plan)
        try edit.saveTrainingChanges()
        XCTAssertNil(vm.save(context: context))
        XCTAssertEqual(vm.saveError, .access(.unavailable))
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<CustomPlan>()), 0)
    }

    func test_save_creates_customPlan() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "My Plan"
        vm.drillItems = [makeItem(name: "Drill A"), makeItem(name: "Drill B")]

        let savedId = vm.save(context: context)
        XCTAssertNotNil(savedId)
        XCTAssertNil(vm.saveError)

        let plans = try? context.fetch(FetchDescriptor<CustomPlan>())
        XCTAssertEqual(plans?.count, 1)
        XCTAssertEqual(plans?.first?.name, "My Plan")
        XCTAssertEqual(plans?.first?.sessionsPerWeek, 1)
        XCTAssertEqual(plans?.first?.drills.count, 2)
    }

    func test_save_trims_name() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "  Trimmed  "
        vm.drillItems = [makeItem()]

        let savedId = vm.save(context: context)
        XCTAssertNotNil(savedId)

        let plans = try? context.fetch(FetchDescriptor<CustomPlan>())
        XCTAssertEqual(plans?.first?.name, "Trimmed")
    }

    func test_save_empty_name_fails() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "   "
        vm.drillItems = [makeItem()]

        let savedId = vm.save(context: context)
        XCTAssertNil(savedId)
        XCTAssertNotNil(vm.saveError)
    }

    func test_save_no_drills_fails() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "Plan"
        vm.drillItems = []

        let savedId = vm.save(context: context)
        XCTAssertNil(savedId)
        XCTAssertNotNil(vm.saveError)
    }

    func test_save_preserves_drill_order() {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "Ordered"
        vm.drillItems = [makeItem(name: "A"), makeItem(name: "B"), makeItem(name: "C")]

        let savedId = vm.save(context: context)
        XCTAssertNotNil(savedId)

        let plans = try? context.fetch(FetchDescriptor<CustomPlan>())
        let sortedDrills = plans?.first?.drills.sorted { $0.order < $1.order }
        XCTAssertEqual(sortedDrills?.map(\.drillNameZh), ["A", "B", "C"])
    }

    // MARK: - Activate

    func test_activate_creates_userActivePlan() throws {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        vm.name = "Plan"
        vm.drillItems = [makeItem()]

        guard let planId = vm.save(context: context) else {
            XCTFail("Save should succeed")
            return
        }

        try vm.activate(planId: planId, context: context)

        let activePlans = try context.fetch(FetchDescriptor<UserActivePlan>())
        XCTAssertEqual(activePlans.count, 1)
        XCTAssertEqual(activePlans.first?.planId, planId.uuidString)
        XCTAssertTrue(activePlans.first?.isCustom ?? false)
    }

    func test_activate_replaces_existing() throws {
        let vm = CustomPlanBuilderViewModel(access: domainAccess)
        let existing = UserActivePlan(planId: "plan_beginner")
        context.insert(existing)
        try context.save()

        vm.name = "New"
        vm.drillItems = [makeItem()]
        guard let planId = vm.save(context: context) else {
            XCTFail("Save should succeed")
            return
        }

        try vm.activate(planId: planId, context: context)

        let activePlans = try context.fetch(FetchDescriptor<UserActivePlan>())
        XCTAssertEqual(activePlans.count, 1)
        XCTAssertTrue(activePlans.first?.isCustom ?? false)
        XCTAssertEqual(activePlans.first?.planId, planId.uuidString)
    }

    // MARK: - Edit existing plan

    func test_edit_existing_plan() {
        let plan = CustomPlan(name: "Original", sessionsPerWeek: 2)
        plan.drills = [
            CustomPlanDrill(drillId: "d1", drillNameZh: "动作1", roundsPerFormation: 3, order: 0)
        ]
        context.insert(plan)
        try? context.save()

        let vm = CustomPlanBuilderViewModel(editingPlanId: plan.id)
        XCTAssertTrue(vm.isEditing)

        vm.loadExistingPlan(context: context)
        XCTAssertEqual(vm.name, "Original")
        XCTAssertEqual(vm.drillItems.count, 1)
        XCTAssertEqual(vm.drillItems.first?.drillId, "d1")
        XCTAssertEqual(vm.drillItems.first?.nameZh, "动作1")
    }

    func test_save_existing_plan_updates() {
        let plan = CustomPlan(name: "Original", sessionsPerWeek: 2)
        plan.drills = [
            CustomPlanDrill(drillId: "d1", drillNameZh: "动作1", roundsPerFormation: 3, order: 0)
        ]
        context.insert(plan)
        try? context.save()

        let vm = CustomPlanBuilderViewModel(editingPlanId: plan.id)
        vm.loadExistingPlan(context: context)
        vm.name = "Updated"

        let savedId = vm.save(context: context)
        XCTAssertEqual(savedId, plan.id)

        let plans = try? context.fetch(FetchDescriptor<CustomPlan>())
        XCTAssertEqual(plans?.count, 1)
        XCTAssertEqual(plans?.first?.name, "Updated")
        XCTAssertEqual(plans?.first?.sessionsPerWeek, 1)
    }

    // MARK: - Helpers

    private func makeItem(name: String = "测试动作", rounds: Int = 3) -> CustomDrillItem {
        // content 为 nil ⇒ 走汇总兜底路径（`TrainingDoseResolver` 分支 3）。
        CustomPlanBuilderViewModel.makeItem(
            drillId: "drill_test_\(UUID().uuidString.prefix(8))",
            nameZh: name,
            content: nil,
            rounds: rounds
        )
    }
}
