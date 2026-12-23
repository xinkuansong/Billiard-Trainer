import XCTest
import SwiftData
@testable import CuePhys

@MainActor
class V54TrainingTransactionTests: XCTestCase {
    private enum Expected: Error { case firstSaveFails }
    fileprivate final class SaveCounter: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        func next() -> Int { lock.lock(); defer { lock.unlock() }; count += 1; return count }
    }

    private actor RetryBackend: SyncBackend {
        private var shouldFail = true
        private(set) var uploaded: [TrainingSessionDTO] = []
        func allowSuccess() { shouldFail = false }
        func uploadSession(_ dto: TrainingSessionDTO, accountID: String) async throws {
            uploaded.append(dto)
            if shouldFail { throw AppError.networkError("offline") }
        }
        func uploadAngleTest(_ dto: AngleTestDTO, accountID: String) async throws {}
        func deleteSession(clientId: String, accountID: String) async throws {}
    }

    private var container: ModelContainer!
    private var context: ModelContext!
    private let owner = "guest:v54-transaction"
    private var previousOwner = ""
    private var restoreOwner: (@MainActor () -> Void)?

    func makeTestContainer() throws -> ModelContainer { ModelContainerFactory.makeInMemoryContainer() }

    override func setUpWithError() throws {
        try super.setUpWithError()
        #if DEBUG && targetEnvironment(simulator)
        restoreOwner = CurrentOwnerContext.isolateForTesting(defaults: .standard)
        #endif
        previousOwner = CurrentOwnerContext.shared.ownerKey
        CurrentOwnerContext.shared.setOwnerKey(owner)
        container = try makeTestContainer()
        context = container.mainContext
        SyncQueueManager.shared.configure(context: context)
    }

    override func tearDown() {
        CurrentOwnerContext.shared.setOwnerKey(previousOwner)
        restoreOwner?()
        restoreOwner = nil
        SyncQueueManager.shared.backend = LiveSyncBackend()
        context = nil
        container = nil
        super.tearDown()
    }

    func test_scheduledCompletion_commitsSessionItemCursorAndQueueTogether() async throws {
        let fixture = try arrangeCurrentOfficialLesson()
        let vm = ActiveTrainingViewModel(mode: .scheduled(try ScheduledTrainingBlock(item: fixture.item)), saveAction: { context in
            XCTAssertFalse(Thread.isMainThread)
            try context.save()
        })
        await vm.loadDrills()

        await vm.saveTraining(context: context)

        XCTAssertTrue(vm.didSaveSuccessfully)
        XCTAssertNil(vm.saveError)
        let session = try XCTUnwrap(try context.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(session.scheduleItemId, fixture.item.id)
        XCTAssertEqual(session.sourceTitleSnapshot, fixture.item.sourceTitleSnapshot)
        XCTAssertEqual(session.sourcePayloadSnapshot, fixture.item.payloadSnapshot)
        XCTAssertEqual(session.frozenProgressRole, TodayScheduleProgressRole.advanceEligible)
        XCTAssertEqual(session.appliedProgressEffect, "advanced:1")
        XCTAssertEqual(fixture.item.state, TodayScheduleItemState.completed)
        XCTAssertEqual(fixture.item.trainingSessionId, session.id)
        XCTAssertEqual(fixture.active.currentLessonId, fixture.plan.lessons[1].id)
        let queue = try context.fetch(FetchDescriptor<SyncPendingItem>())
        XCTAssertEqual(queue.map(\.entityId), [session.id])
    }

    func test_savedHistoryTargetsCommitDayAfterMidnightWithoutSecondWrite() async throws {
        let fixture = try arrangeCurrentOfficialLesson()
        let vm = ActiveTrainingViewModel(mode: .scheduled(try ScheduledTrainingBlock(item: fixture.item)))
        await vm.loadDrills()
        await vm.saveTraining(context: context)
        let session = try XCTUnwrap(try context.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(vm.savedSessionDate, session.date)
        await vm.saveTraining(context: context)
        XCTAssertEqual(vm.savedSessionDate, session.date)
        let router = AppRouter()
        router.activeTrainingVM = vm
        XCTAssertNil(router.savedHistoryRequest)
        vm.opensHistoryOnDismiss = true
        router.onTrainingDismissed()
        XCTAssertEqual(router.selectedTab, .history)
        let request = try XCTUnwrap(router.savedHistoryRequest)
        XCTAssertEqual(request.ownerKey, owner)
        let date = try XCTUnwrap(request.sessionDate)
        XCTAssertEqual(date, session.date)
        let calendar = Calendar.current
        let tomorrow = try XCTUnwrap(calendar.date(byAdding: .day, value: 1, to: date))
        let history = HistoryViewModel(calendar: calendar, now: { tomorrow })
        XCTAssertNotEqual(history.selectedDate, calendar.startOfDay(for: date))
        history.focusSavedTraining(at: date)
        XCTAssertEqual(history.selectedDate, calendar.startOfDay(for: date))
        XCTAssertEqual(history.readPageIndex, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SyncPendingItem>()).count, 1)
        router.savedHistoryRequest = nil
        router.switchTab(.training)
        router.switchTab(.history)
        XCTAssertNil(router.savedHistoryRequest)
    }

    func test_savedHistoryDoesNotFollowAnAccountChangeOnDismissal() async throws {
        let fixture = try arrangeCurrentOfficialLesson()
        let block = try ScheduledTrainingBlock(item: fixture.item)
        let vm = ActiveTrainingViewModel(mode: .scheduled(block))
        await vm.loadDrills()
        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully)
        let router = AppRouter()
        router.activeTrainingVM = vm
        vm.opensHistoryOnDismiss = true
        CurrentOwnerContext.shared.setOwnerKey("guest:changed")
        router.onTrainingDismissed()
        XCTAssertNil(router.activeTrainingVM)
        XCTAssertNil(router.savedHistoryRequest)
        XCTAssertEqual(router.selectedTab, .training)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).map(\.ownerKey), [owner])
    }

    func test_injectedSaveFailure_rollsBackEverything_andSameBlockCanRetry() async throws {
        let fixture = try arrangeCurrentOfficialLesson()
        let block = try ScheduledTrainingBlock(item: fixture.item)
        let attempts = SaveCounter()
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), saveAction: { context in
            XCTAssertFalse(Thread.isMainThread)
            if attempts.next() == 1 { throw Expected.firstSaveFails }
            try context.save()
        })
        await vm.loadDrills()

        await vm.saveTraining(context: context)

        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertNil(vm.savedSessionDate)
        XCTAssertNotNil(vm.saveError)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TrainingSession>()).isEmpty)
        XCTAssertTrue(try context.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
        let afterFailure = try XCTUnwrap(try fetchItem(id: block.scheduleItemID))
        XCTAssertEqual(afterFailure.state, TodayScheduleItemState.pending)
        XCTAssertNil(afterFailure.trainingSessionId)
        let activeAfterFailure = try XCTUnwrap(try context.fetch(FetchDescriptor<UserActivePlan>()).first)
        XCTAssertEqual(activeAfterFailure.currentLessonId, fixture.plan.lessons[0].id)

        let fresh = ModelContext(container)
        XCTAssertTrue(try fresh.fetch(FetchDescriptor<TrainingSession>()).isEmpty)
        XCTAssertTrue(try fresh.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TodayScheduleItem>()).first?.state, TodayScheduleItemState.pending)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<UserActivePlan>()).first?.currentLessonId, fixture.plan.lessons[0].id)
        XCTAssertTrue(context.autosaveEnabled)

        await vm.saveTraining(context: context)

        XCTAssertTrue(vm.didSaveSuccessfully)
        XCTAssertTrue(context.autosaveEnabled)
        XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).count, 1)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SyncPendingItem>()).count, 1)
        XCTAssertEqual(try fetchItem(id: block.scheduleItemID)?.state, TodayScheduleItemState.completed)
        XCTAssertEqual(try context.fetch(FetchDescriptor<UserActivePlan>()).first?.currentLessonId,
                       fixture.plan.lessons[1].id)
    }

    func testCompetingCompletionKeepsUnsavedSummaryAndDoesNotReopenHistory() async throws {
        let fixture = try arrangeCurrentOfficialLesson()
        try TodayTrainingScheduleService(context: context).markStarted(fixture.item)
        let block = try ScheduledTrainingBlock(item: fixture.item)
        let first = ActiveTrainingViewModel(mode: .scheduled(block))
        let second = ActiveTrainingViewModel(mode: .scheduled(block))
        await first.loadDrills()
        await second.loadDrills()
        let initial = try XCTUnwrap(second.drillSetsData.first?.first)
        XCTAssertGreaterThanOrEqual(initial.targetBalls, 2)
        second.drillSetsData[0][0].madeBalls = 2
        second.endTraining()
        second.trainingNote = "慢 slow ①"
        second.submitNote()
        await first.saveTraining(context: context)
        XCTAssertTrue(first.didSaveSuccessfully)
        for _ in 0..<2 {
            await second.saveTrainingAwaitingAdmission(context: context)
            XCTAssertEqual(second.trainingPhase, .summary)
            XCTAssertEqual(second.trainingNote, "慢 slow ①")
            XCTAssertEqual(second.drillSetsData.first?.first?.madeBalls, 2)
            XCTAssertFalse(second.didSaveSuccessfully)
            XCTAssertNil(second.savedSessionDate)
            XCTAssertFalse(second.opensHistoryOnDismiss)
            let failure = try XCTUnwrap(second.saveFailure)
            for language in [CueLanguage.simplified, .traditional, .english] {
                XCTAssertEqual(failure.text(in: language), language.text(.trainingScheduleChanged))
            }
        }
        let fresh = ModelContext(container)
        let records = try fresh.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records.first?.id, fixture.item.trainingSessionId)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<SyncPendingItem>()), 1)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<UserActivePlan>()).first?.currentLessonId,
                       fixture.plan.lessons[1].id)
    }

    func test_inProgressItem_rebuildsFrozenBlockAfterRestart() async throws {
        let fixture = try arrangeCurrentOfficialLesson()
        try TodayTrainingScheduleService(context: context).markStarted(fixture.item)

        let relaunchedItem = try XCTUnwrap(try fetchItem(id: fixture.item.id))
        let vm = ActiveTrainingViewModel(mode: .scheduled(try ScheduledTrainingBlock(item: relaunchedItem)))
        await vm.loadDrills()

        XCTAssertEqual(relaunchedItem.state, TodayScheduleItemState.inProgress)
        XCTAssertFalse(vm.drills.isEmpty)
        XCTAssertEqual(vm.drills.map(\.nameZh), fixture.frozenNames)
    }

    func test_payloadSnapshot_survivesSourceDeletionAndIsUsedForLaunch() async throws {
        let template = CustomPlan(name: "我的定杆复练", sessionsPerWeek: 3, ownerKey: owner)
        let drill = CustomPlanDrill(drillId: "drill_c001", drillNameZh: "冻结名称", roundsPerFormation: 2, order: 0)
        context.insert(template)
        context.insert(drill)
        template.drills = [drill]
        try context.save()
        let service = TodayTrainingScheduleService(context: context)
        let item: TodayScheduleItem
        switch try service.addTemplate(template) {
        case .added(let value): item = value
        case .alreadyPresent(let value): item = value
        }
        let frozen = item.payloadSnapshot
        context.delete(template)
        try context.save()

        let vm = ActiveTrainingViewModel(mode: .scheduled(try ScheduledTrainingBlock(item: item)))
        await vm.loadDrills()

        XCTAssertEqual(item.payloadSnapshot, frozen)
        XCTAssertEqual(vm.drills.first?.nameZh, "半台直线球")
        XCTAssertFalse(vm.drills.first?.plannedSets.isEmpty ?? true)
    }

    func test_oldDTOWithoutProvenance_decodesWithNilDefaults() throws {
        let payload = """
        {"clientId":"11111111-1111-1111-1111-111111111111",\
        "date":"2026-09-03T00:00:00Z","kind":"drill","drillEntries":[]}
        """
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let dto = try decoder.decode(TrainingSessionDTO.self, from: Data(payload.utf8))
        XCTAssertNil(dto.scheduleItemId)
        XCTAssertNil(dto.sourceKind)
        XCTAssertNil(dto.sourcePayloadSnapshot)
        XCTAssertNil(dto.progressRole)
        XCTAssertNil(dto.progressEffect)
        XCTAssertNil(dto.lessonId)
    }

    func test_uploadFailureKeepsAtomicQueue_andRetryCarriesProvenance() async throws {
        let accountOwner = OwnerKey.account("v54-user")
        let session = TrainingSession(ownerKey: accountOwner)
        session.scheduleItemId = UUID()
        session.sourceKind = TodayScheduleSourceKind.template
        session.sourceId = "template-1"
        session.sourceTitleSnapshot = "赛前热身"
        session.sourcePayloadVersion = 1
        session.sourcePayloadSnapshot = Data("snapshot".utf8)
        session.setProgress(role: TodayScheduleProgressRole.neutral, effect: "none")
        context.insert(session)
        context.insert(SyncPendingItem(
            entityType: SyncEntityType.trainingSession,
            entityId: session.id,
            operation: SyncOperation.create,
            ownerKey: accountOwner
        ))
        try context.save()

        let backend = RetryBackend()
        SyncQueueManager.shared.backend = backend
        let auth = AuthState()
        auth.login(user: AppUser(id: "v54-user", provider: .apple))
        auth.setCloudSyncEnabled(true)
        defer { auth.setCloudSyncEnabled(false) }
        await SyncQueueManager.shared.processQueue(authState: auth)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SyncPendingItem>()).count, 1)

        await backend.allowSuccess()
        await SyncQueueManager.shared.processQueue(authState: auth)

        XCTAssertTrue(try context.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
        let uploaded = await backend.uploaded
        XCTAssertEqual(uploaded.count, 2)
        XCTAssertEqual(uploaded.last?.scheduleItemId, session.scheduleItemId?.uuidString)
        XCTAssertEqual(uploaded.last?.sourceKind, TodayScheduleSourceKind.template)
        XCTAssertEqual(uploaded.last?.sourcePayloadSnapshot, Data("snapshot".utf8))
        XCTAssertEqual(uploaded.last?.progressEffect, "none")
    }

    func test_sequence_preservesSelectionOrderAndDuplicateActions() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.reversed().map { try ScheduledTrainingBlock(item: $0) }
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks))
        await vm.loadDrills()
        XCTAssertEqual(vm.drills.map(\.drillId), blocks.flatMap(\.drills).map(\.drillID))
        XCTAssertEqual(vm.drillSetsData.map(\.count), blocks.flatMap(\.drills).map { $0.sets.count })
        XCTAssertEqual(vm.trainingTitle, "连续训练 · 2 项")
    }

    func test_sequence_completionSavesEverySourceOnceWithoutMultiplyingTime() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.reversed().map { try ScheduledTrainingBlock(item: $0) }
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks))
        await vm.loadDrills()
        for d in vm.drillSetsData.indices {
            XCTAssertTrue(vm.authorizeDrill(at: d))
            for s in vm.drillSetsData[d].indices { vm.drillSetsData[d][s].isCompleted = true }
        }
        vm.elapsedSeconds = 17 * 60
        await vm.saveTraining(context: context)
        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 2)
        XCTAssertEqual(sessions.reduce(0) { $0 + $1.totalDurationMinutes }, 17)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SyncPendingItem>()).count, 2)
        for block in blocks {
            let saved = try XCTUnwrap(sessions.first { $0.scheduleItemId == block.scheduleItemID })
            XCTAssertEqual(saved.sourcePayloadSnapshot, block.payloadSnapshot)
            XCTAssertEqual(saved.drillEntries.sorted { $0.orderIndex < $1.orderIndex }.map(\.drillId), block.drills.map(\.drillID))
            XCTAssertEqual(try fetchItem(id: block.scheduleItemID)?.state, TodayScheduleItemState.completed)
        }
        XCTAssertEqual(fixture.active.currentLessonId, fixture.plan.lessons[2].id)
    }

    func test_sequence_earlyFinishDoesNotCompleteUntouchedOrPartialCourses() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.map { try ScheduledTrainingBlock(item: $0) }
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks))
        await vm.loadDrills()
        XCTAssertGreaterThan(vm.drillSetsData[0].count, 1)
        vm.drillSetsData[0][0].isCompleted = true
        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully)
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.scheduleItemId, fixture.items[0].id)
        XCTAssertEqual(fixture.items.map(\.state), [TodayScheduleItemState.pending, TodayScheduleItemState.pending])
        XCTAssertEqual(fixture.active.currentLessonId, fixture.plan.lessons[0].id)
    }

    func test_sequence_saveFailureRollsBackAllCoursesAndRetryIsAtomic() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.map { try ScheduledTrainingBlock(item: $0) }
        let attempts = SaveCounter()
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks), saveAction: { context in
            if attempts.next() == 1 { throw Expected.firstSaveFails }
            try context.save()
        })
        await vm.loadDrills()
        for d in vm.drillSetsData.indices {
            XCTAssertTrue(vm.authorizeDrill(at: d))
            for s in vm.drillSetsData[d].indices { vm.drillSetsData[d][s].isCompleted = true }
        }
        await vm.saveTraining(context: context)
        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TrainingSession>()).isEmpty)
        XCTAssertTrue(try context.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
        for block in blocks { XCTAssertEqual(try fetchItem(id: block.scheduleItemID)?.state, TodayScheduleItemState.pending) }
        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).count, 2)
    }

    func test_sequence_partialThenCompletionDoesNotInflateTodayCount() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.map { try ScheduledTrainingBlock(item: $0) }
        let partial = ActiveTrainingViewModel(mode: .scheduledSequence(blocks))
        await partial.loadDrills()
        partial.drillSetsData[0][0].isCompleted = true
        await partial.saveTraining(context: context)
        let finished = ActiveTrainingViewModel(mode: .scheduled(blocks[0]))
        await finished.loadDrills()
        await finished.saveTraining(context: context)
        XCTAssertTrue(finished.didSaveSuccessfully)
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 2)
        let projection = TodayTrainingProjection.make(ownerKey: owner,
            schedules: try context.fetch(FetchDescriptor<TodayTrainingSchedule>()), sessions: sessions, suggestion: nil)
        XCTAssertEqual(projection.completedCount, blocks[0].drills.count)
        XCTAssertEqual(projection.totalCount, blocks.flatMap(\.drills).count)
    }

    func test_sequence_editingDrillsKeepsOwnershipAndDoesNotCompleteRemovedWork() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.map { try ScheduledTrainingBlock(item: $0) }
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks), access: ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false }))
        await vm.loadDrills()
        vm.removeDrill(at: IndexSet(integer: 0))
        let extra = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c053"))
        XCTAssertFalse(vm.drills.contains { $0.drillId == extra.id })
        vm.addDrill(extra)
        for d in vm.drillSetsData.indices {
            XCTAssertTrue(vm.authorizeDrill(at: d))
            for s in vm.drillSetsData[d].indices { vm.drillSetsData[d][s].isCompleted = true }
        }
        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.flatMap(\.drillEntries).count, vm.drills.count)
        let second = try XCTUnwrap(sessions.first { $0.scheduleItemId == fixture.items[1].id })
        XCTAssertEqual(second.drillEntries.sorted { $0.orderIndex < $1.orderIndex }.map(\.drillId), blocks[1].drills.map(\.drillID) + [extra.id])
        XCTAssertEqual(fixture.items[0].state, TodayScheduleItemState.pending)
        XCTAssertEqual(fixture.items[1].state, TodayScheduleItemState.completed)
        XCTAssertEqual(fixture.active.currentLessonId, fixture.plan.lessons[0].id)
    }

    func test_sequence_pausedBeforeFirstSecondKeepsSessionNoteWithoutCompletingCourses() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.map { try ScheduledTrainingBlock(item: $0) }
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks))
        await vm.loadDrills()
        XCTAssertFalse(vm.hasStartedTraining)
        vm.startTimer()
        vm.pauseTimer()
        XCTAssertTrue(vm.hasStartedTraining)
        XCTAssertEqual(vm.elapsedSeconds, 0)
        vm.endTraining()
        vm.trainingNote = "1. 慢 slow"
        vm.submitNote()
        await vm.saveTrainingAwaitingAdmission(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 1)
        let session = try XCTUnwrap(sessions.first)
        XCTAssertEqual(session.scheduleItemId, fixture.items[0].id)
        XCTAssertEqual(session.note, "1. 慢 slow")
        XCTAssertEqual(session.totalDurationMinutes, 0)
        XCTAssertEqual(try context.fetch(FetchDescriptor<SyncPendingItem>()).map(\.entityId), [session.id])
        XCTAssertEqual(fixture.items.map(\.state), [TodayScheduleItemState.pending, TodayScheduleItemState.pending])
        XCTAssertEqual(fixture.active.currentLessonId, fixture.plan.lessons[0].id)
    }

    func test_sequence_emptyDraftCannotClaimSuccess() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.map { try ScheduledTrainingBlock(item: $0) }
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks))
        await vm.loadDrills()
        await vm.saveTrainingAwaitingAdmission(context: context)
        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertNotNil(vm.saveFailure)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TrainingSession>()).isEmpty)
        XCTAssertTrue(try context.fetch(FetchDescriptor<SyncPendingItem>()).isEmpty)
    }

    func test_sequence_autoAdvanceIntoNextCourseDoesNotSaveUntouchedCourse() async throws {
        let fixture = try arrangeTwoLessons()
        let blocks = try fixture.items.map { try ScheduledTrainingBlock(item: $0) }
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks))
        await vm.loadDrills()
        for d in 0..<blocks[0].drills.count {
            for s in vm.drillSetsData[d].indices { vm.drillSetsData[d][s].isCompleted = true }
        }
        vm.currentDrillIndex = blocks[0].drills.count
        vm.elapsedSeconds = 120
        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully)
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 1)
        XCTAssertEqual(sessions.first?.scheduleItemId, fixture.items[0].id)
        XCTAssertEqual(sessions.first?.totalDurationMinutes, 2)
        XCTAssertEqual(fixture.items[1].state, TodayScheduleItemState.pending)
    }

    func test_completionRejectsOwnerChangeWhileQueued() async throws {
        try await queuedCompletion(cancel: false)
    }

    func test_completionRejectsCancellationWhileQueued() async throws {
        try await queuedCompletion(cancel: true)
    }

    private func queuedCompletion(cancel: Bool) async throws {
        let fixture = try arrangeCurrentOfficialLesson()
        let vm = ActiveTrainingViewModel(mode: .scheduled(try ScheduledTrainingBlock(item: fixture.item)))
        await vm.loadDrills()
        let generation = TrainingReadCommit.generation(in: container)
        let held = expectation(description: "write admission held")
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let targetContainer = container!
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: targetContainer) {
                held.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        let targetContext = context!
        let saving = Task { await vm.saveTraining(context: targetContext) }
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while TrainingWriteAdmission.queuedCount(in: targetContainer) == 0 && ContinuousClock.now < deadline {
            await Task.yield()
        }
        XCTAssertEqual(TrainingWriteAdmission.queuedCount(in: targetContainer), 1)
        if cancel { saving.cancel() } else { CurrentOwnerContext.shared.setOwnerKey("guest:changed") }
        release.signal(); try await blocker.value; await saving.value
        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertNotNil(vm.saveError)
        let fresh = ModelContext(targetContainer)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TodayScheduleItem>()).first?.state, TodayScheduleItemState.pending)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<UserActivePlan>()).first?.currentLessonId, fixture.plan.lessons[0].id)
        XCTAssertEqual(TrainingReadCommit.generation(in: targetContainer), generation)
    }

    private func arrangeTwoLessons() throws -> (plan: OfficialPlan, active: UserActivePlan, items: [TodayScheduleItem]) {
        let fixture = try arrangeCurrentOfficialLesson()
        let results = try TodayTrainingScheduleService(context: context).addOfficialLessons(
            plan: fixture.plan, lessonIDs: [fixture.plan.lessons[1].id], activePlan: fixture.active)
        let second: TodayScheduleItem
        switch try XCTUnwrap(results.first) {
        case .added(let item), .alreadyPresent(let item): second = item
        }
        return (fixture.plan, fixture.active, [fixture.item, second])
    }

    private func arrangeCurrentOfficialLesson() throws -> (
        plan: OfficialPlan, active: UserActivePlan, item: TodayScheduleItem, frozenNames: [String]
    ) {
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_beginner"))
        let active = UserActivePlan(planId: plan.id, ownerKey: owner)
        active.currentLessonId = plan.lessons[0].id
        active.currentWeek = plan.stages[0].order
        active.currentDay = plan.lessons[0].order
        context.insert(active)
        try context.save()
        let service = TodayTrainingScheduleService(context: context)
        let result = try service.addOfficialLessons(
            plan: plan, lessonIDs: [plan.lessons[0].id], activePlan: active
        ).first
        let item: TodayScheduleItem
        switch try XCTUnwrap(result) {
        case .added(let value): item = value
        case .alreadyPresent(let value): item = value
        }
        let payload = try JSONDecoder().decode(ScheduledLessonPayload.self, from: item.payloadSnapshot)
        return (plan, active, item, payload.drills?.map(\.name) ?? [])
    }

    private func fetchItem(id: UUID) throws -> TodayScheduleItem? {
        var descriptor = FetchDescriptor<TodayScheduleItem>(predicate: #Predicate { $0.id == id })
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }
}

#if DEBUG
// Keep these fixtures independent of the V78 disk-backed subclass and the app's owner/queue.
@MainActor
final class ActiveTrainingLanguageTests: XCTestCase {
    private var access: ProContentAccess {
        ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
    }

    private func oldTemplate(in context: ModelContext) throws -> TodayScheduleItem {
        let template = CustomPlan(name: "自由训练 · My {count}", sessionsPerWeek: 1,
                                  ownerKey: CurrentOwnerContext.shared.ownerKey)
        let drill = CustomPlanDrill(drillId: "drill_c010", drillNameZh: "旧版定杆", roundsPerFormation: 1, order: 0)
        context.insert(template)
        context.insert(drill)
        template.drills = [drill]
        let service = TodayTrainingScheduleService(context: context, access: access)
        guard case .added(let item) = try service.addTemplate(template) else {
            throw ScheduledTrainingBlock.DecodeError.invalidPayload
        }
        // Today the service resolves the current bundle title. Simulate a snapshot
        // taken before the bundle rename, including the originally resolved row.
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: item.payloadSnapshot) as? [String: Any])
        var rows = try XCTUnwrap(payload["resolvedDrills"] as? [[String: Any]])
        guard rows.count == 1 else { throw ScheduledTrainingBlock.DecodeError.invalidPayload }
        rows[0]["name"] = drill.drillNameZh
        payload["resolvedDrills"] = rows
        item.payloadSnapshot = try JSONSerialization.data(withJSONObject: payload)
        try context.save()
        return item
    }

    private func currentItem(in context: ModelContext) throws -> TodayScheduleItem {
        let service = TodayTrainingScheduleService(context: context, access: access)
        let result = try service.addLibraryDrill(id: "drill_c010", title: "定杆停点",
            ownerKey: CurrentOwnerContext.shared.ownerKey, roundsPerFormation: 2)
        guard case .added(let item) = result else { throw ScheduledTrainingBlock.DecodeError.invalidPayload }
        return item
    }

    func testOfficialAndMixedTrainingNamesRespectFrozenSources() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let plan = try XCTUnwrap(PlanContentService.decodePlanFromBundle(id: "plan_beginner"))
        let lesson = try XCTUnwrap(plan.lessons.first { $0.id == "plan_beginner.stage03.lesson01" })
        let active = UserActivePlan(planId: plan.id, ownerKey: CurrentOwnerContext.shared.ownerKey)
        active.currentLessonId = lesson.id
        context.insert(active)
        let added = try TodayTrainingScheduleService(context: context, access: access)
            .addOfficialLessons(plan: plan, lessonIDs: [lesson.id], activePlan: active)
        guard case .added(let item) = try XCTUnwrap(added.first) else { return XCTFail("Expected a new lesson") }
        let official = try ScheduledTrainingBlock(item: item)
        let linked = try ScheduledTrainingBlock(item: item, hasLinkedSession: true)
        let library = try ScheduledTrainingBlock(item: currentItem(in: context))
        XCTAssertEqual(official.drills.map(\.name), ["半台直线球", "定杆停点"])
        XCTAssertEqual(official.trainingTitle, "基本功")
        XCTAssertEqual(official.sourceTitle, "定杆停点")

        // Old version, same plan/lesson IDs and unchanged drill titles. The stored
        // lesson title and its source metadata agree with each other, not today's bundle.
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: item.payloadSnapshot) as? [String: Any])
        var prior = try XCTUnwrap(payload["lesson"] as? [String: Any])
        prior["title"] = "旧版首课"
        payload["lesson"] = prior
        payload["planTitle"] = "旧版基本功 · {count}"
        item.sourceTitleSnapshot = "旧版首课"
        item.payloadSnapshot = try JSONSerialization.data(withJSONObject: payload)
        let old = try ScheduledTrainingBlock(item: item)
        XCTAssertEqual(old.trainingTitle, "旧版基本功 · {count}")
        XCTAssertEqual(old.sourceTitle, "旧版首课")
        XCTAssertEqual(old.drills.map(\.name), official.drills.map(\.name))

        for (block, verified) in [(official, true), (old, false), (linked, false)] {
            for mixed in [false, true] {
                let mode: TrainingMode = mixed ? .scheduledSequence([library, block]) : .scheduled(block)
                let vm = ActiveTrainingViewModel(mode: mode, access: access)
                await vm.loadDrills()
                let ids = vm.drills.map(\.drillId)
                XCTAssertEqual(ids, mixed ? ["drill_c010", "drill_c001", "drill_c010"] : ["drill_c001", "drill_c010"])
                let english = vm.currentPlanText(language: .english)
                let title = english.text("nameZh", fallback: vm.trainingTitle)
                XCTAssertEqual(title, mixed ? "连续训练 · 2 项" : (verified ? "Fundamentals" : block.trainingTitle))
                if !mixed {
                    XCTAssertEqual(english.text(lesson.id + "/title", fallback: block.sourceTitle),
                                   verified ? "Stop Shots" : block.sourceTitle)
                }
                let names = vm.drills.map(\.nameZh)
                let rows = Array(vm.drills.suffix(2))
                let warmup = try XCTUnwrap(rows.first)
                let focus = try XCTUnwrap(rows.last)
                XCTAssertEqual(vm.currentDrillName(id: warmup.id, language: .english),
                               verified ? "Half-Table Straight Shots" : nil)
                XCTAssertEqual(vm.currentDrillName(id: focus.id, language: .english), verified ? "Stop Shots" : nil)
                XCTAssertEqual(vm.currentDrillName(id: focus.id, language: .traditional), verified ? "定桿停點" : nil)
                XCTAssertNil(vm.currentDrillName(id: focus.id, language: .simplified))
                if mixed {
                    let extra = try XCTUnwrap(vm.drills.first)
                    XCTAssertNotEqual(extra.id, focus.id)
                    XCTAssertEqual(vm.currentDrillName(id: extra.id, language: .english), "Stop Shots")
                    XCTAssertEqual(vm.currentDrillName(id: extra.id, language: .traditional), "定桿停點")
                }
                XCTAssertEqual(vm.drills.map(\.nameZh), names)
                XCTAssertEqual(vm.mode.scheduledBlocks.last?.payloadSnapshot, block.payloadSnapshot)
            }
        }
        XCTAssertEqual(item.payloadSnapshot, old.payloadSnapshot)
        XCTAssertTrue(try context.fetch(FetchDescriptor<TrainingSession>()).isEmpty)
    }

    func testSequenceNamesFollowRowsAndSaveOriginals() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let old = try oldTemplate(in: context)
        let current = try currentItem(in: context)
        let blocks = try [old, current].map { try ScheduledTrainingBlock(item: $0) }
        let vm = ActiveTrainingViewModel(mode: .scheduledSequence(blocks), access: access)
        await vm.loadDrills()
        XCTAssertEqual(vm.drills.map(\.drillId), ["drill_c010", "drill_c010"])
        XCTAssertEqual(vm.drills.map(\.nameZh), ["旧版定杆", "定杆停点"])
        let first = try XCTUnwrap(vm.drills.first)
        let second = try XCTUnwrap(vm.drills.last)
        XCTAssertNotEqual(first.id, second.id)
        guard vm.drillSetsData.map(\.count) == [7, 14] else { return XCTFail("Expected one and two full passes") }
        for index in vm.drillSetsData.indices {
            XCTAssertTrue(vm.authorizeDrill(at: index))
            for set in vm.drillSetsData[index].indices { vm.drillSetsData[index][set].isCompleted = true }
        }
        vm.drillSetsData[1][0].madeBalls = 1
        vm.drillNotes[1] = "定杆停点 · My {count}"
        // Summaries sort by score. They must still address the original row, not its new position.
        let summaries = vm.drillSummaries
        XCTAssertEqual(summaries.map(\.id), [second.id, first.id])
        XCTAssertEqual(summaries.map(\.nameZh), ["定杆停点", "旧版定杆"])
        let ordered = try XCTUnwrap(summaries.first)
        XCTAssertEqual(vm.currentDrillName(id: ordered.id, language: .english), "Stop Shots")
        XCTAssertNil(vm.currentDrillName(id: first.id, language: .english))
        XCTAssertEqual(vm.currentDrillName(id: second.id, language: .traditional), "定桿停點")
        XCTAssertNil(vm.currentDrillName(id: first.id, language: .traditional))
        XCTAssertNil(vm.currentDrillName(id: second.id, language: .simplified))
        XCTAssertEqual(vm.currentDrillName(id: second.id, language: .english), "Stop Shots")

        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        XCTAssertNil(vm.currentDrillName(id: second.id, language: .english))
        XCTAssertNil(vm.currentDrillName(id: second.id, language: .traditional))
        let fresh = ModelContext(container)
        let sessions = try fresh.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 2)
        for block in blocks {
            let saved = try XCTUnwrap(sessions.first { $0.scheduleItemId == block.scheduleItemID })
            XCTAssertEqual(saved.sourcePayloadSnapshot, block.payloadSnapshot)
            XCTAssertEqual(saved.sourceTitleSnapshot, block.sourceTitle)
            XCTAssertEqual(saved.drillEntries.map(\.drillNameZh), block.drills.map(\.name))
            let entry = try XCTUnwrap(saved.drillEntries.first)
            XCTAssertEqual(entry.sets.count, block.drills.first?.sets.count)
            XCTAssertEqual(entry.note, block.scheduleItemID == current.id ? "定杆停点 · My {count}" : "")
        }
        XCTAssertEqual(old.sourceTitleSnapshot, "自由训练 · My {count}")
    }

    func testLinkedHistoryKeepsSnapshotNames() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let item = try currentItem(in: context)
        let snapshot = item.payloadSnapshot
        let history = TrainingSession(ownerKey: CurrentOwnerContext.shared.ownerKey)
        history.scheduleItemId = item.id
        context.insert(history)
        try context.save()
        XCTAssertNil(item.trainingSessionId)
        let reverseLink = try ScheduledTrainingBlock(item: item, hasLinkedSession: true)
        item.trainingSessionId = history.id
        let directLink = try ScheduledTrainingBlock(item: item)
        for block in [reverseLink, directLink] {
            let vm = ActiveTrainingViewModel(mode: .scheduled(block), access: access)
            await vm.loadDrills()
            let row = try XCTUnwrap(vm.drills.first)
            XCTAssertEqual(row.nameZh, "定杆停点")
            XCTAssertNil(vm.currentDrillName(id: row.id, language: .english))
            XCTAssertNil(vm.currentDrillName(id: row.id, language: .traditional))
        }
        XCTAssertEqual(item.payloadSnapshot, snapshot)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 1)
    }

    func testMixedUnitsSurviveSummaryRetryAndHistoryCorrection() async throws {
        #if targetEnvironment(simulator)
        let restore = CurrentOwnerContext.isolateForTesting(defaults: .standard)
        defer { restore() }
        #endif
        let owner = CurrentOwnerContext.shared.ownerKey
        let container = ModelContainerFactory.makeInMemoryContainer()
        let attempts = V54TrainingTransactionTests.SaveCounter()
        let vm = ActiveTrainingViewModel(mode: .free, access: access, saveAction: { writer in
            if attempts.next() == 1 { throw CocoaError(.fileWriteOutOfSpace) }
            try writer.save()
        })
        defer { vm.cleanup() }
        await vm.loadDrills()
        let ids = ["drill_c010", "drill_c065", "drill_c060"]
        let content = try ids.map { try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: $0)) }
        for (index, drill) in content.enumerated() {
            vm.addDrill(drill)
            XCTAssertEqual(vm.includesNonBallScores, index > 0)
        }
        guard vm.drills.map(\.drillId) == ids, vm.drillSetsData.count == ids.count,
              vm.drillSetsData.allSatisfy({ !$0.isEmpty }) else { return XCTFail("Missing mixed drills") }
        let units = ["球", "局", "次"]
        let targets = [15, 1, 5]
        let made = [2, 1, 3]
        let notes = ["定桿 slow", "第 1 局 · rack", "  Safety {count}\n防守 🎱  "]
        let note = "整课 / 訓練\nCafe\u{301} 🎱"
        for i in ids.indices {
            for j in vm.drillSetsData[i].indices.reversed() where j > 0 {
                vm.deleteSet(drillIndex: i, setIndex: j)
            }
            vm.drillSetsData[i][0].madeBalls = 0
            vm.drillSetsData[i][0].editTarget(String(targets[i]))
            vm.drillSetsData[i][0].madeBalls = made[i]
            vm.drillNotes[i] = notes[i]
        }
        XCTAssertEqual(vm.drills.map(\.unitLabel), units)
        XCTAssertEqual(vm.totalSets, 3)
        // Entering a nonzero draft is not completion, and a confirmed zero still counts.
        XCTAssertTrue(vm.drillSummaries.flatMap(\.sets).allSatisfy { !$0.isCompleted })
        vm.drillSetsData[1][0].madeBalls = 0
        vm.drillSetsData[1][0].isCompleted = true
        let zero = try XCTUnwrap(vm.drillSummaries.first { $0.id == vm.drills[1].id }?.sets.first)
        XCTAssertTrue(zero.isCompleted)
        XCTAssertEqual(zero.madeBalls, 0)
        vm.drillSetsData[1][0].madeBalls = made[1]
        vm.elapsedSeconds = 121
        vm.endTraining()
        vm.trainingNote = note
        vm.submitNote()
        let summaries = vm.drillSummaries
        XCTAssertEqual(summaries.map(\.drillId), [ids[1], ids[2], ids[0]])
        for i in ids.indices {
            let summary = try XCTUnwrap(summaries.first { $0.id == vm.drills[i].id })
            XCTAssertEqual(summary.sets.map(\.unitLabel), [units[i]])
            XCTAssertEqual(summary.sets.map(\.isCompleted), [i == 1])
            XCTAssertEqual(summary.sets.map(\.madeBalls), [made[i]])
            XCTAssertEqual(summary.sets.map(\.targetBalls), [targets[i]])
        }
        let first = vm.drills[0].id
        XCTAssertEqual(vm.currentDrillName(id: first, language: .english), "Stop Shots")
        await vm.saveTraining(context: container.mainContext)
        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertEqual(vm.trainingPhase, .summary)
        XCTAssertEqual(vm.saveFailure?.text(in: .english), CueLanguage.english.text(.trainingSaveRetry))
        XCTAssertEqual(vm.currentDrillName(id: first, language: .traditional), "定桿停點")
        XCTAssertEqual(vm.drillNotes, notes)
        XCTAssertEqual(vm.drillSetsData.flatMap { $0.map(\.madeBalls) }, made)
        let failed = ModelContext(container)
        XCTAssertEqual(try failed.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(try failed.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)

        await vm.saveTraining(context: container.mainContext)
        XCTAssertTrue(vm.didSaveSuccessfully, vm.saveError ?? "")
        XCTAssertNil(vm.saveFailure)
        XCTAssertNil(vm.currentDrillName(id: first, language: .english))
        await vm.saveTraining(context: container.mainContext)
        let reader = ModelContext(container)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(try reader.fetch(FetchDescriptor<SyncPendingItem>()).map(\.entityId), [saved.id])
        var draft = TrainingDataDraft(session: saved)
        XCTAssertEqual(draft.entries.map(\.drillId), ids)
        XCTAssertEqual(draft.entries.flatMap { $0.sets.map(\.unitLabel) }, units)
        XCTAssertEqual(draft.entries.flatMap { $0.sets.map(\.madeText) }, made.map(String.init))
        let index = try XCTUnwrap(draft.entries.firstIndex { $0.drillId == "drill_c060" })
        guard draft.entries[index].sets.count == 1 else { return XCTFail("Expected one safety set") }
        draft.entries[index].sets[0].madeText = "４"
        try await TrainingUtilityStore.saveScores(context: reader, session: saved, draft: draft, isPremium: false)

        let reopened = ModelContext(container)
        let sessions = try reopened.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.map(\.id), [saved.id])
        let record = try XCTUnwrap(sessions.first)
        XCTAssertEqual(record.ownerKey, owner)
        let bytes = try JSONEncoder().encode(TrainingSessionDTO(from: record))
        let dto = try JSONDecoder().decode(TrainingSessionDTO.self, from: bytes)
        XCTAssertEqual(dto.totalDurationMinutes, 2)
        XCTAssertEqual(Data(dto.note.utf8), Data(note.utf8))
        let entries = dto.drillEntries.sorted { $0.orderIndex < $1.orderIndex }
        XCTAssertEqual(entries.map(\.drillId), ids)
        XCTAssertEqual(entries.map(\.drillNameZh), content.map(\.nameZh))
        XCTAssertEqual(entries.map(\.criteriaText), content.map(\.standardCriteria))
        XCTAssertEqual(entries.map { Data($0.note.utf8) }, notes.map { Data($0.utf8) })
        let sets = entries.flatMap(\.sets)
        XCTAssertEqual(sets.map(\.unitLabel), units)
        XCTAssertEqual(sets.map(\.targetBalls), targets)
        XCTAssertEqual(sets.map(\.madeBalls), [2, 1, 4])
        try await checkMixedStatistics(container: container, record: record)
    }

    private func checkMixedStatistics(container: ModelContainer, record: TrainingSession) async throws {
        let now = record.date
        let stats = StatisticsViewModel(calendar: .current, now: { now })
        await stats.loadReadCategories()
        let scope = TrainingReadScope(ownerKey: record.ownerKey, now: now, calendar: .current,
                                      contentVersion: stats.readContentVersion)
        guard case let .statistics(start, previous, range) = stats.readRequest(scope: scope).purpose else {
            return XCTFail("Expected statistics")
        }
        let store = await TrainingReadStore.make(container: container)
        stats.readSummary = try await TrainingAnalyticsRead.statistics(store: store,
            lease: TrainingReadLease(ownerKey: record.ownerKey), generation: TrainingReadCommit.generation(in: container),
            scope: scope, start: start, previousStart: previous, range: range, mapping: stats.categoryMapping)
        let scores = stats.categorySuccessRates.sorted { $0.id < $1.id }
        XCTAssertEqual(scores.map(\.id), ["combined", "fundamentals", "specialShots"])
        XCTAssertEqual(scores.map(CueLanguage.english.statsScore), ["1/1 rack", "2/15 balls", "4/5 attempts"])
        for language in [CueLanguage.simplified, .traditional] {
            XCTAssertEqual(scores.map(language.statsScore), ["1/1 局", "2/15 球", "4/5 次"])
        }
    }

    func testFreeSelectionRequiresCurrentContent() async throws {
        let vm = ActiveTrainingViewModel(mode: .free, access: access)
        await vm.loadDrills()
        let current = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c010"))
        vm.addDrill(current)
        let row = try XCTUnwrap(vm.drills.first)
        XCTAssertEqual(vm.currentDrillName(id: row.id, language: .english), "Stop Shots")
        XCTAssertEqual(vm.currentDrillName(id: row.id, language: .traditional), "定桿停點")
        XCTAssertEqual(row.nameZh, "定杆停点")
        vm.removeDrill(drillId: current.id)
        XCTAssertNil(vm.currentDrillName(id: row.id, language: .english))

        let data = try JSONEncoder().encode(current)
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        payload["description"] = "旧版技术说明"
        let changed = try JSONDecoder().decode(DrillContent.self, from: JSONSerialization.data(withJSONObject: payload))
        vm.addDrill(changed)
        let old = try XCTUnwrap(vm.drills.first)
        XCTAssertNotEqual(old.id, row.id)
        XCTAssertEqual(old.drillId, row.drillId)
        XCTAssertEqual(old.nameZh, row.nameZh)
        XCTAssertEqual(old.description, "旧版技术说明")
        XCTAssertNil(vm.currentDrillName(id: old.id, language: .english))
        XCTAssertNil(vm.currentDrillName(id: old.id, language: .traditional))
    }
}
#endif
