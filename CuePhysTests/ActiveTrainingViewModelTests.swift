import XCTest
import SwiftData
import UserNotifications
@testable import CuePhys

@MainActor
final class ActiveTrainingViewModelTests: XCTestCase {

    func testRecordOptionsBelongToOneOccurrenceAndSession() {
        let vm = makeVMWithDrills(count: 2)
        let first = vm.drills[0]
        let repeated = ActiveDrill(drillId: first.drillId, nameZh: first.nameZh, sets: 3, ballsPerSet: 10)
        vm.drills[1] = repeated
        let original = vm.recordOptions(for: first)
        original.showSetTimer = false
        original.showSuccessRate = false
        original.showBallTable = false
        original.disappear(minimized: true)
        let restored = vm.recordOptions(for: first)
        restored.appear()
        XCTAssertTrue(restored === original)
        XCTAssertFalse(restored.showSuccessRate || restored.showBallTable || restored.showSetTimer)
        XCTAssertNil(restored.finishInterval())
        let second = vm.recordOptions(for: repeated)
        XCTAssertTrue(second.showSuccessRate && second.showBallTable && second.showSetTimer)
        let fresh = makeVMWithDrills(count: 0).recordOptions(for: first)
        XCTAssertTrue(fresh.showSetTimer && fresh.showSuccessRate && fresh.showBallTable)
        vm.removeDrill(at: IndexSet(integer: 0))
        XCTAssertTrue(vm.recordOptions(for: vm.drills[0]) === second)
        XCTAssertFalse(vm.recordOptions(for: first) === original)
    }

    func testRecordIntervalKeepsOriginOnlyAcrossMinimization() {
        let vm = makeVMWithDrills(count: 1)
        let drill = vm.drills[0]
        let start = Date(timeIntervalSinceReferenceDate: 100)
        let before = vm.recordOptions(for: drill)
        before.appear(now: start)
        before.disappear(minimized: true)
        let resumed = vm.recordOptions(for: drill)
        resumed.appear(now: start.addingTimeInterval(17))
        XCTAssertEqual(resumed.finishInterval(now: start.addingTimeInterval(20)), 20)
        XCTAssertEqual(resumed.finishInterval(now: start.addingTimeInterval(24)), 4)
        resumed.disappear(minimized: false)
        resumed.appear(now: start.addingTimeInterval(55))
        XCTAssertEqual(resumed.finishInterval(now: start.addingTimeInterval(61)), 6)
        resumed.showSetTimer = false
        XCTAssertNil(resumed.finishInterval())
        resumed.showSetTimer = true
        XCTAssertNotNil(resumed.finishInterval())
    }

    func testEditingTotalKeepsMadeAndBlocksCompletionUntilCorrected() async throws {
        let vm = makeVMWithDrills(count: 2, sets: 7, ballsPerSet: 15)
        vm.restDuration = 0
        let rows = vm.setsBinding(for: 0)
        rows.wrappedValue[0].madeBalls = 2
        rows.wrappedValue[0].editTarget("1")
        let first = rows.wrappedValue[0]
        XCTAssertEqual(first.displayedTarget, "1")
        XCTAssertEqual(first.targetBalls, 15)
        XCTAssertEqual(first.madeBalls, 2)
        XCTAssertEqual(first.scoreError(in: .simplified), "进球数不能大于总数（1）")
        XCTAssertEqual(first.scoreError(in: .traditional), "成功數不能超過總數（1）")
        XCTAssertEqual(first.scoreError(in: .english), "Successes can’t exceed the total (1).")
        XCTAssertEqual(vm.invalidScoreCount, 1)
        vm.completeCurrentSet()
        vm.completeSet(drillIndex: 0, setIndex: 0)
        XCTAssertFalse(rows.wrappedValue[0].isCompleted)
        XCTAssertFalse(vm.isRestTimerActive)
        vm.currentDrillIndex = 1
        vm.endTraining()
        XCTAssertEqual(vm.currentDrillIndex, 0)
        XCTAssertFalse(vm.showingOverview)
        XCTAssertEqual(vm.trainingPhase, .active)
        let store = ModelContainerFactory.makeInMemoryContainer()
        await vm.saveTraining(context: store.mainContext)
        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertEqual(vm.saveFailure?.text(in: .english), "Correct the 1 highlighted set before saving.")
        XCTAssertEqual(try store.mainContext.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        vm.saveFailure = nil
        for partial in ["", "0", "０"] {
            rows.wrappedValue[0].editTarget(partial)
            XCTAssertEqual(rows.wrappedValue[0].scoreError(in: .english), "Enter a whole number greater than 0 for the total.")
        }
        rows.wrappedValue[0].editTarget("１٢")
        XCTAssertEqual(vm.invalidScoreCount, 0)
        XCTAssertEqual(rows.wrappedValue[0].targetBalls, 12)
        XCTAssertEqual(rows.wrappedValue[0].madeBalls, 2)
        XCTAssertNil(rows.wrappedValue[0].targetDraft)
        vm.completeSet(drillIndex: 0, setIndex: 0)
        XCTAssertTrue(rows.wrappedValue[0].isCompleted)
        XCTAssertFalse(rows.wrappedValue[1].isCompleted)
        vm.endTraining()
        XCTAssertEqual(vm.trainingPhase, .note)
    }

    func testOverflowingDraftRecheckedWhenAnotherTotalShrinksOrIsRemoved() {
        for deleting in [false, true] {
            let vm = makeVMWithDrills(count: 2, sets: 1, ballsPerSet: 15)
            let first = vm.setsBinding(for: 0)
            first.wrappedValue[0].editTarget(String(Int.max - 1))
            XCTAssertEqual(vm.invalidScoreCount, 1)
            if deleting {
                vm.deleteSet(drillIndex: 1, setIndex: 0)
            } else {
                vm.setsBinding(for: 1).wrappedValue[0].editTarget("1")
            }
            XCTAssertEqual(first.wrappedValue[0].targetBalls, Int.max - 1)
            XCTAssertEqual(vm.invalidScoreCount, 0)
            XCTAssertEqual(vm.overallSuccessRate, 0)
        }
    }

    func testEditingTotalProtectsWholeSessionFromOverflow() {
        let vm = makeVMWithDrills(count: 2, sets: 1, ballsPerSet: 15)
        let rows = vm.setsBinding(for: 0)
        for tooLarge in [String(Int.max), String(Int.max) + "9"] {
            rows.wrappedValue[0].editTarget(tooLarge)
            XCTAssertEqual(rows.wrappedValue[0].displayedTarget, tooLarge)
            XCTAssertEqual(rows.wrappedValue[0].targetBalls, 15)
            XCTAssertEqual(rows.wrappedValue[0].scoreError(in: .english),
                           "The session total is too large. Check the total for each set.")
            XCTAssertEqual(vm.overallSuccessRate, 0)
        }
        rows.wrappedValue[0].editTarget(String(Int.max - 15))
        XCTAssertEqual(rows.wrappedValue[0].targetBalls, Int.max - 15)
        XCTAssertEqual(vm.invalidScoreCount, 0)
        vm.addSet(drillIndex: 0)
        XCTAssertEqual(rows.wrappedValue.count, 1)
        XCTAssertEqual(vm.overallSuccessRate, 0)
        rows.wrappedValue[0].editTarget("15")
        vm.addSet(drillIndex: 0)
        XCTAssertEqual(rows.wrappedValue.count, 2)
    }

    func test_unstartedTraining_selectedDrillsCanExitWithoutNoteFlow() {
        let vm = makeVMWithDrills(count: 2)
        XCTAssertFalse(vm.hasStartedTraining)
        vm.exitUnstartedTraining()
        XCTAssertEqual(vm.trainingPhase, .active)
        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertFalse(vm.isRestTimerActive)
    }

    func test_startedTraining_remembersImmediateStartAndPause() {
        let vm = makeVMWithDrills(count: 1)
        vm.startTimer()
        vm.pauseTimer()
        XCTAssertTrue(vm.hasStartedTraining)
    }

    func test_courseTimerKeepsFractionalSecondsAcrossPausesAndIgnoresWallTime() {
        let vm = makeVMWithDrills(count: 1)
        let base = ContinuousClock.now
        var instant = base
        vm.trainingNow = { instant }
        vm.startTimer()
        instant = base + .milliseconds(29_750)
        vm.refreshTimers(now: .distantPast)
        XCTAssertEqual(vm.elapsedSeconds, 29)
        vm.pauseTimer()
        vm.pauseTimer()
        instant = base + .seconds(40)
        vm.startTimer()
        instant += .milliseconds(30_750)
        vm.refreshTimers(now: .distantFuture)
        XCTAssertEqual(vm.elapsedSeconds, 60)
        vm.pauseTimer()
        XCTAssertEqual(vm.elapsedSeconds, 60)
    }

    func test_trainingWithoutTimer_detectsRecordedActivity() {
        let vm = makeVMWithDrills(count: 1)
        vm.skipTimer()
        XCTAssertFalse(vm.hasStartedTraining)
        vm.drillSetsData[0][0].madeBalls = 1
        XCTAssertTrue(vm.hasStartedTraining)
        vm.drillSetsData[0][0].madeBalls = 0
        vm.drillSetsData[0][0].isCompleted = true
        XCTAssertTrue(vm.hasStartedTraining)
    }

    // MARK: - Free mode init

    func test_freeMode_initial_state() {
        let vm = ActiveTrainingViewModel(mode: .free)
        XCTAssertTrue(vm.drills.isEmpty)
        XCTAssertEqual(vm.currentDrillIndex, 0)
        XCTAssertEqual(vm.elapsedSeconds, 0)
        XCTAssertFalse(vm.isTimerRunning)
        XCTAssertFalse(vm.isTimerSkipped)
        XCTAssertEqual(vm.trainingPhase, .active)
        XCTAssertTrue(vm.trainingNote.isEmpty)
        XCTAssertNil(vm.saveError)
        XCTAssertFalse(vm.didSaveSuccessfully)
        XCTAssertEqual(vm.trainingTitle, "自由训练")
        XCTAssertFalse(vm.isPlanMode)
    }

    func test_planMode_isPlanMode() {
        let vm = ActiveTrainingViewModel(mode: .plan(drills: [], planId: "plan_beginner_12w"))
        XCTAssertTrue(vm.isPlanMode)
    }

    // MARK: - Formatted time

    func test_formattedTime_zero() {
        let vm = ActiveTrainingViewModel(mode: .free)
        XCTAssertEqual(vm.formattedTime, "00:00:00")
    }

    func test_formattedTime_65_seconds() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.elapsedSeconds = 65
        XCTAssertEqual(vm.formattedTime, "00:01:05")
    }

    func test_floatingIndicator_usesElapsedWhenNotResting() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.elapsedSeconds = 125
        vm.restSecondsRemaining = 40
        XCTAssertEqual(vm.floatingIndicatorSeconds, 125)
        XCTAssertEqual(vm.floatingIndicatorTitle, "继续")
    }

    func test_floatingIndicator_staysOnSessionTimeWhenResting() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.elapsedSeconds = 125
        vm.isRestTimerActive = true
        vm.restSecondsRemaining = 40
        XCTAssertEqual(vm.floatingIndicatorSeconds, 125)
        XCTAssertEqual(vm.floatingIndicatorTitle, "继续")
    }

    func test_restOverlay_minimizeStaysActiveAndHidesCard() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.isRestTimerActive = true
        vm.restSecondsRemaining = 40
        XCTAssertTrue(vm.shouldShowRestOverlay)
        XCTAssertFalse(vm.showsMinimizedRestChip)

        vm.minimizeRestOverlay()
        XCTAssertTrue(vm.isRestTimerActive)
        XCTAssertTrue(vm.isRestOverlayMinimized)
        XCTAssertFalse(vm.shouldShowRestOverlay)
        XCTAssertTrue(vm.showsMinimizedRestChip)

        vm.expandRestOverlay()
        XCTAssertTrue(vm.shouldShowRestOverlay)
        XCTAssertFalse(vm.showsMinimizedRestChip)
    }

    func test_restOverlay_minimizeDoesNothingWhenRestInactive() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.minimizeRestOverlay()
        XCTAssertFalse(vm.isRestOverlayMinimized)
    }

    // MARK: - Progress

    func testRestCountdownStartsAtTenAndPairsEachSecondWithOneFeedback() throws {
        let recorder = RestActivityRecorder()
        var countdown = 0
        var completion = 0
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: recorder,
            playRestCompletionFeedback: { completion += 1 },
            playRestCountdownFeedback: { countdown += 1 })
        defer { vm.stopRestTimer() }
        vm.startRestTimer()
        let end = try XCTUnwrap(recorder.starts.first?.endDate)
        vm.refreshTimers(now: end.addingTimeInterval(-11))
        XCTAssertEqual(countdown, 0)
        for second in stride(from: 10, through: 1, by: -1) {
            vm.refreshTimers(now: end.addingTimeInterval(-Double(second)))
            vm.refreshTimers(now: end.addingTimeInterval(-Double(second) + 0.2))
            XCTAssertEqual(vm.restSecondsRemaining, second)
            XCTAssertEqual(countdown, 11 - second, "Repeated refreshes must not double the cue")
        }
        vm.refreshTimers(now: end)
        vm.refreshTimers(now: end.addingTimeInterval(1))
        XCTAssertEqual(countdown, 10)
        XCTAssertEqual(completion, 1)
    }

    func testCompletingSetRequestsRestNotificationPermissionOnlyWhenStartingRest() {
        let activity = RestActivityRecorder()
        let vm = makeVMWithDrills(count: 1, activity: activity)
        defer { vm.stopRestTimer() }
        vm.completeSet(drillIndex: 0, setIndex: 0)
        XCTAssertEqual(activity.reminders.count, 1)
        XCTAssertEqual(activity.reminders.first?.1, true)
        vm.completeSet(drillIndex: 0, setIndex: 0)
        XCTAssertEqual(activity.reminders.count, 1, "Unchecking a set must not start another rest or prompt")
    }

    func testRestCountdownShortRestIncludesItsStartingSecondAndDoesNotCatchUp() throws {
        let recorder = RestActivityRecorder()
        var cues = 0
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: recorder,
            playRestCountdownFeedback: { cues += 1 })
        defer { vm.stopRestTimer() }
        vm.restDuration = 10
        vm.startRestTimer()
        XCTAssertEqual(cues, 1)
        let end = try XCTUnwrap(recorder.starts.last?.endDate)
        vm.refreshTimers(now: end.addingTimeInterval(-4))
        XCTAssertEqual(cues, 2, "A delayed tick must not burst six historical cues")
    }

    func testRestCountdownMinimizedSessionAndOtherTabsKeepTheSameClock() throws {
        let recorder = RestActivityRecorder()
        let router = AppRouter()
        var cues = 0
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: recorder,
            playRestCountdownFeedback: { cues += 1 })
        defer { vm.stopRestTimer() }
        vm.startRestTimer()
        let end = try XCTUnwrap(recorder.starts.first?.endDate)
        vm.minimizeRestOverlay()
        vm.refreshTimers(now: end.addingTimeInterval(-10))
        XCTAssertEqual(cues, 1)
        router.minimizeTraining(vm)
        router.switchTab(.drillLibrary)
        XCTAssertTrue(router.minimizedTrainingVM === vm)
        router.minimizedTrainingVM?.refreshTimers(now: end.addingTimeInterval(-9))
        XCTAssertEqual(cues, 2)
        vm.expandRestOverlay()
        vm.refreshTimers(now: end.addingTimeInterval(-9))
        XCTAssertEqual(cues, 2)
    }

    func testRestCountdownForegroundReturnDoesNotReplaySystemSecond() throws {
        let recorder = RestActivityRecorder()
        var cues = 0
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: recorder,
            playRestCountdownFeedback: { cues += 1 })
        defer { vm.stopRestTimer() }
        vm.startRestTimer()
        let end = try XCTUnwrap(recorder.starts.first?.endDate)
        vm.refreshTimers(now: end.addingTimeInterval(-10))
        vm.restAppActivityChanged(active: false)
        vm.refreshTimers(now: end.addingTimeInterval(-9))
        XCTAssertEqual(cues, 1)
        vm.restAppActivityChanged(active: true, now: end.addingTimeInterval(-7))
        vm.restAppActivityChanged(active: true, now: end.addingTimeInterval(-7))
        vm.refreshTimers(now: end.addingTimeInterval(-7))
        XCTAssertEqual(cues, 1)
        vm.refreshTimers(now: end.addingTimeInterval(-6))
        XCTAssertEqual(cues, 2)
    }

    func testRestCountdownExtensionSkipAndRestartInvalidateOldCues() throws {
        let recorder = RestActivityRecorder()
        var cues = 0
        var completions = 0
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: recorder,
            playRestCompletionFeedback: { completions += 1 },
            playRestCountdownFeedback: { cues += 1 })
        defer { vm.stopRestTimer() }
        vm.startRestTimer()
        let end = try XCTUnwrap(recorder.starts.first?.endDate)
        vm.refreshTimers(now: end.addingTimeInterval(-10))
        vm.addRestTime(30, now: end.addingTimeInterval(-10))
        vm.refreshTimers(now: end)
        XCTAssertEqual(cues, 1)
        XCTAssertEqual(completions, 0)
        vm.refreshTimers(now: end.addingTimeInterval(20))
        XCTAssertEqual(cues, 2)
        vm.skipRestTimer()
        vm.refreshTimers(now: end.addingTimeInterval(30))
        XCTAssertEqual(completions, 0)
        vm.restDuration = 10
        vm.startRestTimer()
        XCTAssertEqual(cues, 3, "A new interval must not inherit the previous ten-second cue")
    }

    func testRestNotificationSchedulesOnlyCompletionAndCancelsIt() async throws {
        let center = RecordingRestNotificationCenter()
        let now = Date()
        let reminder = RestCompletionReminder(center: center, currentLanguage: { .simplified }, now: { now })
        center.addedAll = expectation(description: "only completion scheduled")
        center.addedAll?.expectedFulfillmentCount = 1
        reminder.schedule(at: now.addingTimeInterval(60), requestPermission: true)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        XCTAssertEqual(center.permissionRequests, [true])
        XCTAssertEqual(Set(center.added.map(\.identifier)).count, 1)
        let deadlines = center.added.compactMap { ($0.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval }.sorted()
        XCTAssertEqual(deadlines, [60])
        XCTAssertTrue(center.added.allSatisfy { $0.content.sound != nil && $0.content.threadIdentifier == "cuephys.rest" })
        XCTAssertEqual(center.added.filter { $0.content.title == "组间休息结束" }.count, 1)
        XCTAssertEqual(center.added.filter { $0.content.title.hasPrefix("组间休息还剩") }.count, 0)
        reminder.cancel()
        XCTAssertEqual(Set(center.removed), Set(center.added.map(\.identifier)))
    }

    func testRestNotificationShortIntervalFailureDoesNotCreateCountdownFallbacks() async throws {
        let center = RecordingRestNotificationCenter()
        let now = Date()
        let reminder = RestCompletionReminder(center: center, now: { now })
        center.failSecond = 0
        center.addedAll = expectation(description: "only completion attempted")
        reminder.schedule(at: now.addingTimeInterval(3.5), requestPermission: false)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        XCTAssertEqual(center.added.compactMap { ($0.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval }, [3.5])
        XCTAssertTrue(center.active.isEmpty)
        reminder.cancel()
    }

    func testRestNotificationPermissionDelayKeepsOnlyFutureCompletion() async throws {
        let center = RecordingRestNotificationCenter()
        let start = Date()
        var clock = start
        center.onPermission = { clock = start.addingTimeInterval(58.5) }
        center.addedAll = expectation(description: "only future completion after permission")
        center.addedAll?.expectedFulfillmentCount = 1
        let reminder = RestCompletionReminder(center: center, now: { clock })
        reminder.schedule(at: start.addingTimeInterval(60), requestPermission: true)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        XCTAssertEqual(center.added.compactMap { ($0.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval }.sorted(), [1.5])
        reminder.cancel()
    }

    #if DEBUG
    func testRestNotificationLanguageReplacesOnlyCompletionAtOriginalDeadline() async throws {
        let center = RecordingRestNotificationCenter()
        let start = Date()
        var clock = start
        var language = CueLanguage.english
        let reminder = RestCompletionReminder(center: center, currentLanguage: { language }, now: { clock })
        let deadline = start.addingTimeInterval(60)
        center.addedAll = expectation(description: "initial English completion")
        reminder.schedule(at: deadline, requestPermission: true)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        let initial = try XCTUnwrap(center.added.first)
        XCTAssertEqual(initial.content.title, "Rest break over")
        XCTAssertEqual(initial.content.body, "You’re ready for the next set.")

        clock = start.addingTimeInterval(11.5)
        language = .traditional
        center.addedAll = expectation(description: "same completion in Traditional Chinese")
        reminder.refreshLanguage(.traditional)
        reminder.refreshLanguage(.traditional)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        XCTAssertEqual(center.permissionRequests, [true])
        XCTAssertEqual(center.added.map(\.identifier), [initial.identifier, initial.identifier])
        XCTAssertTrue(center.removed.isEmpty)
        XCTAssertEqual(center.active.count, 1)
        let updated = try XCTUnwrap(center.active[initial.identifier])
        XCTAssertEqual(updated.content.title, "組間休息結束")
        XCTAssertEqual(updated.content.body, "可以開始下一組訓練了。")
        XCTAssertEqual(updated.content.threadIdentifier, "cuephys.rest")
        XCTAssertNotNil(updated.content.sound)
        let trigger = try XCTUnwrap(updated.trigger as? UNTimeIntervalNotificationTrigger)
        XCTAssertFalse(trigger.repeats)
        XCTAssertEqual(trigger.timeInterval, 48.5)

        for adjustment in [30.0, -10.0] {
            center.addedAll = expectation(description: "new deadline uses the current preference")
            reminder.schedule(at: deadline.addingTimeInterval(adjustment), requestPermission: false)
            await fulfillment(of: [center.addedAll!], timeout: 2)
            let latest = try XCTUnwrap(center.added.last)
            XCTAssertNotEqual(latest.identifier, initial.identifier)
            XCTAssertEqual(latest.content.title, "組間休息結束")
            XCTAssertEqual((latest.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval, 48.5 + adjustment)
            XCTAssertEqual(Array(center.active.keys), [latest.identifier])
        }
        reminder.cancel()
        XCTAssertTrue(center.active.isEmpty)
    }

    func testRestNotificationLanguageWhileAuthorizingUsesLatestChoiceOnce() async throws {
        let center = DelayedRestNotificationCenter()
        let start = Date()
        var clock = start
        let reminder = RestCompletionReminder(center: center, currentLanguage: { .simplified }, now: { clock })
        center.delayPermission = true
        center.permissionChecked = expectation(description: "waiting for permission")
        reminder.schedule(at: start.addingTimeInterval(40), requestPermission: true)
        await fulfillment(of: [center.permissionChecked!], timeout: 2)
        let prompt = try XCTUnwrap(center.prompt)
        center.prompt = nil
        center.delayPermission = false
        clock = start.addingTimeInterval(36.5)
        reminder.refreshLanguage(.traditional)
        reminder.refreshLanguage(.english)
        center.delayNextAdd = true
        center.didAdd = expectation(description: "one completion after permission")
        prompt.resume(returning: true)
        await fulfillment(of: [center.didAdd!], timeout: 2)
        let request = try XCTUnwrap(center.added.first)
        center.pending.removeValue(forKey: request.identifier)?.resume()
        XCTAssertEqual(center.added.count, 1)
        XCTAssertEqual(center.permissionRequests, [true])
        XCTAssertEqual(request.content.title, "Rest break over")
        XCTAssertEqual((request.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval, 3.5)
        reminder.cancel()
    }

    func testRestNotificationLanguageCoalescesSlowWritesAndCleansCancelledRefresh() async throws {
        let center = DelayedRestNotificationCenter()
        center.permitted = true
        let start = Date()
        var clock = start
        let reminder = RestCompletionReminder(center: center, currentLanguage: { .simplified }, now: { clock })
        center.delayNextAdd = true
        center.didAdd = expectation(description: "initial add is suspended")
        reminder.schedule(at: start.addingTimeInterval(30), requestPermission: false)
        await fulfillment(of: [center.didAdd!], timeout: 2)
        let id = try XCTUnwrap(center.added.first?.identifier)
        let first = try XCTUnwrap(center.pending.removeValue(forKey: id))
        reminder.refreshLanguage(.english)
        reminder.refreshLanguage(.traditional)
        clock = start.addingTimeInterval(15)
        center.delayNextAdd = true
        center.didAdd = expectation(description: "only the latest title is written")
        first.resume()
        await fulfillment(of: [center.didAdd!], timeout: 2)
        let second = try XCTUnwrap(center.pending.removeValue(forKey: id))
        XCTAssertEqual(center.added.map(\.identifier), [id, id])
        XCTAssertEqual(center.added.map { $0.content.title }, ["组间休息结束", "組間休息結束"])
        XCTAssertEqual((center.added.last?.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval, 15)
        XCTAssertTrue(center.removed.isEmpty)
        reminder.refreshLanguage(.english)
        reminder.cancel()
        reminder.refreshLanguage(.traditional)
        center.didRemove = expectation(description: "late refresh purged after cancellation")
        second.resume()
        await fulfillment(of: [center.didRemove!], timeout: 2)
        XCTAssertEqual(center.permissionRequests, [false])
        XCTAssertEqual(center.removed, [id, id])
        XCTAssertEqual(center.added.count, 2)
    }

    func testRestNotificationLanguageFailureKeepsPreviousCompletion() async throws {
        let center = RecordingRestNotificationCenter()
        let start = Date()
        let reminder = RestCompletionReminder(center: center, currentLanguage: { .simplified }, now: { start })
        center.addedAll = expectation(description: "initial completion accepted")
        reminder.schedule(at: start.addingTimeInterval(60), requestPermission: false)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        let id = try XCTUnwrap(center.added.first?.identifier)
        center.rejectReplacement = true
        center.addedAll = expectation(description: "same ID rejected")
        reminder.refreshLanguage(.english)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        XCTAssertTrue(center.removed.isEmpty)
        XCTAssertEqual(center.active[id]?.content.title, "组间休息结束")
        center.rejectReplacement = false
        center.addedAll = expectation(description: "a subsequent language change can still replace it")
        reminder.refreshLanguage(.traditional)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        XCTAssertEqual(center.active[id]?.content.title, "組間休息結束")
        XCTAssertEqual(center.active.count, 1)
        XCTAssertEqual(center.permissionRequests, [false])
        reminder.cancel()
    }

    func testRestNotificationLanguageDoesNotReopenDeniedPermission() async {
        let center = DelayedRestNotificationCenter()
        let reminder = RestCompletionReminder(center: center, currentLanguage: { .simplified })
        center.permissionChecked = expectation(description: "not allowed")
        reminder.schedule(at: Date().addingTimeInterval(60), requestPermission: true)
        await fulfillment(of: [center.permissionChecked!], timeout: 2)
        reminder.refreshLanguage(.english)
        reminder.refreshLanguage(.traditional)
        await Task.yield()
        XCTAssertEqual(center.permissionRequests, [true])
        XCTAssertTrue(center.added.isEmpty)
        reminder.cancel()
    }

    func testRestNotificationLanguageDoesNotReplayExpiredCompletion() async throws {
        let center = RecordingRestNotificationCenter()
        let start = Date()
        var clock = start
        let reminder = RestCompletionReminder(center: center, currentLanguage: { .simplified }, now: { clock })
        center.addedAll = expectation(description: "single future notification")
        reminder.schedule(at: start.addingTimeInterval(5), requestPermission: false)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        clock = start.addingTimeInterval(5)
        reminder.refreshLanguage(.english)
        clock = start.addingTimeInterval(6)
        reminder.refreshLanguage(.traditional)
        await Task.yield()
        XCTAssertEqual(center.added.count, 1)
        XCTAssertEqual(center.permissionRequests, [false])
        XCTAssertTrue(center.removed.isEmpty)
        reminder.cancel()
    }
    #endif

    func testRestNotificationResourcesAreAvailableAtSystemLookupLocation() throws {
        for resource in ["countdown", "complete"] {
            let notification = try XCTUnwrap(Bundle.main.url(forResource: resource, withExtension: "wav"))
            let foreground = try XCTUnwrap(Bundle.main.url(forResource: resource, withExtension: "wav", subdirectory: "Audio/RestTimer"))
            XCTAssertEqual(try Data(contentsOf: notification), try Data(contentsOf: foreground))
        }
    }

    func testNewRestSchedulerRemovesPriorProcessCuesButKeepsOtherNotifications() async throws {
        let center = RecordingRestNotificationCenter()
        let now = Date()
        let old = RestCompletionReminder(center: center, now: { now })
        center.addedAll = expectation(description: "old process cues")
        center.addedAll?.expectedFulfillmentCount = 1
        old.schedule(at: now.addingTimeInterval(60), requestPermission: false)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        for second in 1...10 {
            let id = "cuephys.rest.legacy-process.\(second)"
            center.active[id] = UNNotificationRequest(identifier: id, content: UNMutableNotificationContent(), trigger: nil)
        }
        let prior = Set(center.active.keys)
        center.active["cuephys.training.daily-reminder"] = UNNotificationRequest(
            identifier: "cuephys.training.daily-reminder", content: UNMutableNotificationContent(), trigger: nil)
        let replacement = RestCompletionReminder(center: center, now: { now })
        center.addedAll = expectation(description: "new process cues")
        center.addedAll?.expectedFulfillmentCount = 1
        replacement.schedule(at: now.addingTimeInterval(90), requestPermission: false)
        await fulfillment(of: [center.addedAll!], timeout: 2)
        XCTAssertTrue(prior.isDisjoint(with: center.active.keys))
        XCTAssertEqual(center.active.count, 2)
        XCTAssertNotNil(center.active["cuephys.training.daily-reminder"])
        replacement.cancel()
        XCTAssertEqual(Array(center.active.keys), ["cuephys.training.daily-reminder"])
        old.cancel()
    }

    func testRestDeadlineReschedulesThenSkipCancelsReminder() throws {
        let recorder = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: recorder)
        vm.startRestTimer(requestNotificationPermission: true)
        let end = try XCTUnwrap(recorder.starts.first?.endDate)
        XCTAssertEqual(recorder.reminders.map(\.0), [end])
        XCTAssertTrue(recorder.reminders[0].1)
        vm.addRestTime(30, now: end.addingTimeInterval(-10))
        XCTAssertEqual(recorder.reminders.map(\.0), [end, end.addingTimeInterval(30)])
        let beforeSkip = recorder.reminderCancellations
        vm.skipRestTimer()
        vm.refreshTimers(now: end.addingTimeInterval(90))
        XCTAssertEqual(recorder.reminderCancellations, beforeSkip + 1)
        XCTAssertFalse(vm.isRestTimerActive)
    }

    func testRestCompletionNeverReplaysForegroundFeedbackAfterBackgroundExpiry() throws {
        for expiredInBackground in [false, true] {
            let recorder = RestActivityRecorder()
            var cues = 0
            let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: recorder,
                                            playRestCompletionFeedback: { cues += 1 })
            vm.startRestTimer()
            let end = try XCTUnwrap(recorder.starts.first?.endDate)
            let before = recorder.endCalls
            vm.restAppActivityChanged(active: false)
            vm.restAppActivityChanged(active: true, now: end.addingTimeInterval(expiredInBackground ? 2 : -7))
            if !expiredInBackground { XCTAssertEqual(vm.restSecondsRemaining, 7) }
            vm.refreshTimers(now: end.addingTimeInterval(5))
            vm.restAppActivityChanged(active: true, now: end.addingTimeInterval(8))
            XCTAssertEqual(cues, expiredInBackground ? 0 : 1)
            XCTAssertEqual(recorder.endCalls, before + 1)
            vm.stopRestTimer()
        }
    }

    func testReminderIgnoresDeniedPermissionAndCleansLateAddsAfterReplacementOrSkip() async throws {
        let center = DelayedRestNotificationCenter()
        let reminder = RestCompletionReminder(center: center)
        center.permissionChecked = expectation(description: "permission checked")
        reminder.schedule(at: Date().addingTimeInterval(60), requestPermission: false)
        await fulfillment(of: [center.permissionChecked!], timeout: 2)
        XCTAssertTrue(center.added.isEmpty)
        center.permissionChecked = nil
        center.permitted = true
        for skip in [false, true] {
            center.delayNextAdd = true
            center.didAdd = expectation(description: "add in flight")
            reminder.schedule(at: Date().addingTimeInterval(60), requestPermission: true)
            await fulfillment(of: [center.didAdd!], timeout: 2)
            let original = try XCTUnwrap(center.added.last?.identifier)
            let oldWrite = try XCTUnwrap(center.pending.removeValue(forKey: original))
            if skip {
                reminder.cancel()
            } else {
                center.delayNextAdd = true
                center.didAdd = expectation(description: "replacement")
                reminder.schedule(at: Date().addingTimeInterval(90), requestPermission: false)
                await fulfillment(of: [center.didAdd!], timeout: 2)
                let replacement = try XCTUnwrap(center.added.last)
                XCTAssertNotEqual(original, replacement.identifier)
                XCTAssertEqual((replacement.trigger as? UNTimeIntervalNotificationTrigger)?.timeInterval ?? 0, 90, accuracy: 2)
                center.pending.removeValue(forKey: replacement.identifier)?.resume()
            }
            center.didRemove = expectation(description: "late stale notification removed")
            oldWrite.resume()
            await fulfillment(of: [center.didRemove!], timeout: 2)
            XCTAssertEqual(center.removed.last, original)
            center.didRemove = nil
        }
    }

    func test_restActivity_directDurationsMatchAppState() throws {
        for duration in [59, 60, 61, 90, 120, 180] {
            let activity = RestActivityRecorder()
            let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
            defer { vm.stopRestTimer() }
            vm.restDuration = duration
            let before = Date()
            vm.startRestTimer()
            let state = try XCTUnwrap(activity.starts.last)
            XCTAssertEqual(state.totalSeconds, duration)
            XCTAssertEqual(vm.restTotalSeconds, duration)
            XCTAssertEqual(vm.restSecondsRemaining, duration)
            XCTAssertGreaterThanOrEqual(state.endDate.timeIntervalSince(before), Double(duration))
            XCTAssertLessThanOrEqual(state.endDate.timeIntervalSinceNow, Double(duration))
        }
    }

    func test_restActivity_repeatedExtensionsPreserveStartAndPublishLatestTotal() throws {
        let activity = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
        defer { vm.stopRestTimer() }
        vm.restDuration = 120
        vm.startRestTimer()
        let initial = try XCTUnwrap(activity.starts.last)
        let started = initial.endDate.addingTimeInterval(-120)
        vm.addRestTime(30, now: started.addingTimeInterval(10))
        vm.addRestTime(30, now: started.addingTimeInterval(11))
        XCTAssertEqual(activity.updates.map(\.totalSeconds), [150, 180])
        for state in activity.updates {
            XCTAssertEqual(state.endDate.addingTimeInterval(-Double(state.totalSeconds)), started)
        }
        XCTAssertEqual(vm.restTotalSeconds, 180)
        XCTAssertEqual(vm.restSecondsRemaining, 169)
        XCTAssertEqual(activity.updates.last?.endDate, initial.endDate.addingTimeInterval(60))
    }

    func test_restActivity_shorteningPublishesMatchingInterval() throws {
        let activity = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
        defer { vm.stopRestTimer() }
        vm.restDuration = 120
        vm.startRestTimer()
        let initial = try XCTUnwrap(activity.starts.last)
        vm.addRestTime(-30, now: initial.endDate.addingTimeInterval(-110))
        let updated = try XCTUnwrap(activity.updates.last)
        XCTAssertEqual(updated.totalSeconds, 90)
        XCTAssertEqual(updated.endDate, initial.endDate.addingTimeInterval(-30))
        XCTAssertEqual(vm.restSecondsRemaining, 80)
    }

    func test_restActivity_shorteningPastZeroEndsWithoutPublishingInvalidInterval() throws {
        let activity = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
        defer { vm.stopRestTimer() }
        vm.restDuration = 60
        vm.startRestTimer()
        let initial = try XCTUnwrap(activity.starts.last)
        let endCalls = activity.endCalls
        vm.addRestTime(-90, now: initial.endDate.addingTimeInterval(-50))
        XCTAssertEqual(vm.restSecondsRemaining, 0)
        XCTAssertEqual(vm.restTotalSeconds, 0)
        XCTAssertTrue(activity.updates.isEmpty)
        XCTAssertEqual(activity.endCalls, endCalls + 1)
    }

    func test_restActivity_extensionAfterActualDeadlineDoesNotReviveStaleDisplay() throws {
        let activity = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
        defer { vm.stopRestTimer() }
        vm.startRestTimer()
        let initial = try XCTUnwrap(activity.starts.last)
        XCTAssertGreaterThan(vm.restSecondsRemaining, 0)
        let endCalls = activity.endCalls
        vm.addRestTime(30, now: initial.endDate.addingTimeInterval(1))
        XCTAssertEqual(vm.restSecondsRemaining, 0)
        XCTAssertEqual(vm.restTotalSeconds, initial.totalSeconds)
        XCTAssertTrue(activity.updates.isEmpty)
        XCTAssertEqual(activity.endCalls, endCalls + 1)
    }

    func test_restActivity_nonPositiveDurationDoesNotStart() {
        let activity = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
        for duration in [0, -30] {
            vm.restDuration = duration
            vm.startRestTimer()
            XCTAssertFalse(vm.isRestTimerActive)
            XCTAssertEqual(vm.restTotalSeconds, 0)
            XCTAssertTrue(activity.starts.isEmpty)
            XCTAssertEqual(activity.audioActivations, 0)
        }
    }

    func test_expiredRestDismissal_doesNotHideImmediatelyRestartedRest() async throws {
        let vm = ActiveTrainingViewModel(mode: .free)
        defer { vm.stopRestTimer() }
        vm.restDuration = 60
        vm.startRestTimer()
        vm.refreshTimers(now: Date().addingTimeInterval(61))
        XCTAssertEqual(vm.restSecondsRemaining, 0)

        vm.restDuration = 180
        vm.startRestTimer()
        try await Task.sleep(for: .milliseconds(400))

        XCTAssertTrue(vm.isRestTimerActive, "The previous rest's dismissal must not close a new rest")
        XCTAssertTrue(vm.shouldShowRestOverlay)
        XCTAssertEqual(vm.restTotalSeconds, 180)
        XCTAssertGreaterThan(vm.restSecondsRemaining, 0)
    }

    func test_expiredRestDismissal_closesItsOwnOverlay() async throws {
        let vm = ActiveTrainingViewModel(mode: .free)
        defer { vm.stopRestTimer() }
        vm.restDuration = 120
        vm.startRestTimer()
        vm.refreshTimers(now: Date().addingTimeInterval(121))
        XCTAssertEqual(vm.restSecondsRemaining, 0)
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertFalse(vm.isRestTimerActive)
        XCTAssertFalse(vm.shouldShowRestOverlay)
    }

    func test_expiredRestDismissal_cannotAlterNewMinimizedRest() async throws {
        let vm = ActiveTrainingViewModel(mode: .free)
        defer { vm.stopRestTimer() }
        vm.restDuration = 60
        vm.startRestTimer()
        vm.refreshTimers(now: Date().addingTimeInterval(61))
        vm.startRestTimer()
        vm.minimizeRestOverlay()
        try await Task.sleep(for: .milliseconds(400))
        XCTAssertTrue(vm.isRestTimerActive)
        XCTAssertTrue(vm.isRestOverlayMinimized)
        XCTAssertTrue(vm.showsMinimizedRestChip)
    }

    func test_progress_empty_drills() {
        let vm = ActiveTrainingViewModel(mode: .free)
        XCTAssertEqual(vm.progress, 0)
        XCTAssertTrue(vm.progressText.isEmpty)
    }

    // MARK: - Timer

    func test_skipTimer() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.skipTimer()
        XCTAssertTrue(vm.isTimerSkipped)
        XCTAssertFalse(vm.isTimerRunning)
    }

    func test_unskipTimer() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.skipTimer()
        vm.unskipTimer()
        XCTAssertFalse(vm.isTimerSkipped)
    }

    func test_startTimer_when_skipped_does_not_start() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.skipTimer()
        vm.startTimer()
        XCTAssertFalse(vm.isTimerRunning)
    }

    func test_pauseTimer_stops() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.startTimer()
        XCTAssertTrue(vm.isTimerRunning)
        vm.pauseTimer()
        XCTAssertFalse(vm.isTimerRunning)
    }

    func test_toggleTimer() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.toggleTimer()
        XCTAssertTrue(vm.isTimerRunning)
        vm.toggleTimer()
        XCTAssertFalse(vm.isTimerRunning)
    }

    // MARK: - Drill navigation

    func test_goToDrill_valid_index() {
        let vm = makeVMWithDrills(count: 3)
        vm.goToDrill(at: 2)
        XCTAssertEqual(vm.currentDrillIndex, 2)
    }

    func test_goToDrill_negative_ignored() {
        let vm = makeVMWithDrills(count: 3)
        vm.goToDrill(at: -1)
        XCTAssertEqual(vm.currentDrillIndex, 0)
    }

    func test_goToDrill_out_of_bounds_ignored() {
        let vm = makeVMWithDrills(count: 3)
        vm.goToDrill(at: 5)
        XCTAssertEqual(vm.currentDrillIndex, 0)
    }

    // MARK: - Recording: increment / decrement

    func test_incrementBalls() {
        let vm = makeVMWithDrills(count: 1)
        vm.incrementBalls()
        XCTAssertEqual(vm.currentBallsMade, 1)
    }

    func test_incrementBalls_caps_at_ballsPerSet() {
        let vm = makeVMWithDrills(count: 1, ballsPerSet: 3)
        for _ in 0..<10 {
            vm.incrementBalls()
        }
        XCTAssertEqual(vm.currentBallsMade, 3)
    }

    func test_decrementBalls_at_zero() {
        let vm = makeVMWithDrills(count: 1)
        vm.decrementBalls()
        XCTAssertEqual(vm.currentBallsMade, 0)
    }

    func test_decrementBalls() {
        let vm = makeVMWithDrills(count: 1)
        vm.incrementBalls()
        vm.incrementBalls()
        vm.decrementBalls()
        XCTAssertEqual(vm.currentBallsMade, 1)
    }

    // MARK: - Complete set

    func test_completeSet_advancesImmediatelyAndRestDoesNotAdvanceAgain() {
        let vm = makeVMWithDrills(count: 3, sets: 2)
        vm.restDuration = 60
        defer { vm.stopRestTimer() }
        vm.completeSet(drillIndex: 0, setIndex: 0)
        XCTAssertEqual(vm.currentDrillIndex, 0)
        vm.completeSet(drillIndex: 0, setIndex: 1)
        XCTAssertEqual(vm.currentDrillIndex, 1)
        XCTAssertTrue(vm.isRestTimerActive)
        vm.skipRestTimer()
        XCTAssertEqual(vm.currentDrillIndex, 1)
        vm.completeSet(drillIndex: 0, setIndex: 1)
        XCTAssertEqual(vm.currentDrillIndex, 1)
    }

    func test_completeSet_lastDrillDoesNotEndSession() {
        let vm = makeVMWithDrills(count: 2, sets: 1)
        vm.restDuration = 0
        vm.completeSet(drillIndex: 0, setIndex: 0)
        XCTAssertEqual(vm.currentDrillIndex, 1)
        vm.completeSet(drillIndex: 1, setIndex: 0)
        XCTAssertEqual(vm.currentDrillIndex, 1)
        XCTAssertEqual(vm.trainingPhase, .active)
    }

    func test_completeCurrentSet_advances_set() {
        let vm = makeVMWithDrills(count: 1, sets: 3)
        XCTAssertEqual(vm.currentSetIndex, 0)
        vm.completeCurrentSet()
        XCTAssertEqual(vm.currentSetIndex, 1)
    }

    func test_completeCurrentSet_last_set_advances_drill() {
        let vm = makeVMWithDrills(count: 2, sets: 1)
        vm.completeCurrentSet() // complete drill 0's only set
        XCTAssertEqual(vm.currentDrillIndex, 1)
    }

    func test_isCurrentDrillAllSetsCompleted() {
        let vm = makeVMWithDrills(count: 1, sets: 2)
        XCTAssertFalse(vm.isCurrentDrillAllSetsCompleted)
        vm.completeCurrentSet()
        XCTAssertFalse(vm.isCurrentDrillAllSetsCompleted)
        vm.completeCurrentSet()
        XCTAssertTrue(vm.isCurrentDrillAllSetsCompleted)
    }

    func test_saveTrainingNote_preservesTimerAndReturnsWithoutEndingSession() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.startTimer()
        defer { vm.pauseTimer() }
        vm.editTrainingNote()
        vm.saveTrainingNote("已确认的心得")
        XCTAssertFalse(vm.isEditingTrainingNote)
        XCTAssertEqual(vm.trainingNote, "已确认的心得")
        XCTAssertTrue(vm.isTimerRunning)
        XCTAssertEqual(vm.trainingPhase, .active)
        vm.editTrainingNote()
        vm.finishEditingTrainingNote()
        XCTAssertEqual(vm.trainingNote, "已确认的心得")
        XCTAssertEqual(vm.trainingPhase, .active)
    }

    func test_editTrainingNote_preservesRunningSessionAndDraft() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.startTimer()
        defer { vm.pauseTimer() }
        vm.editTrainingNote()
        XCTAssertTrue(vm.isEditingTrainingNote)
        XCTAssertEqual(vm.trainingPhase, .active)
        XCTAssertTrue(vm.isTimerRunning)
        vm.trainingNote = "出杆保持平稳"
        vm.finishEditingTrainingNote()
        XCTAssertFalse(vm.isEditingTrainingNote)
        XCTAssertEqual(vm.trainingPhase, .active)
        XCTAssertTrue(vm.isTimerRunning)
        XCTAssertFalse(vm.didSaveSuccessfully)
        vm.editTrainingNote()
        XCTAssertEqual(vm.trainingNote, "出杆保持平稳")
    }

    func test_editTrainingNote_preservesPausedTimer() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.startTimer()
        vm.pauseTimer()
        let elapsed = vm.elapsedSeconds
        vm.editTrainingNote()
        vm.trainingNote = "暂停时记录"
        vm.finishEditingTrainingNote()
        XCTAssertFalse(vm.isTimerRunning)
        XCTAssertEqual(vm.elapsedSeconds, elapsed)
        XCTAssertEqual(vm.trainingPhase, .active)
        XCTAssertEqual(vm.trainingNote, "暂停时记录")
    }

    // MARK: - End training flow

    func test_endTraining_transitions_to_note() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.endTraining()
        XCTAssertEqual(vm.trainingPhase, .note)
    }

    func test_skipNote_clears_note_goes_to_summary() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.trainingNote = "some text"
        vm.skipNote()
        XCTAssertTrue(vm.trainingNote.isEmpty)
        XCTAssertEqual(vm.trainingPhase, .summary)
    }

    func test_submitNote_goes_to_summary() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.trainingNote = "great session"
        vm.submitNote()
        XCTAssertEqual(vm.trainingPhase, .summary)
        XCTAssertEqual(vm.trainingNote, "great session")
    }

    // MARK: - Summary statistics

    func test_totalSets() {
        let vm = makeVMWithDrills(count: 2, sets: 3)
        XCTAssertEqual(vm.totalSets, 6)
    }

    func test_overallSuccessRate_no_drills() {
        let vm = ActiveTrainingViewModel(mode: .free)
        XCTAssertEqual(vm.overallSuccessRate, 0)
    }

    func test_overallSuccessRate_calculated() {
        let vm = makeVMWithDrills(count: 1, sets: 2, ballsPerSet: 10)
        vm.drillSetsData[0][0].madeBalls = 7
        vm.drillSetsData[0][1].madeBalls = 8
        XCTAssertEqual(vm.overallSuccessRate, 0.75, accuracy: 0.001)
    }

    func test_drillSummaries_sorted_by_success_rate() {
        let vm = makeVMWithDrills(count: 2, sets: 1, ballsPerSet: 10)
        vm.drillSetsData[0][0].madeBalls = 3
        vm.drillSetsData[1][0].madeBalls = 8
        let summaries = vm.drillSummaries
        XCTAssertEqual(summaries.count, 2)
        XCTAssertGreaterThanOrEqual(summaries[0].successRate, summaries[1].successRate)
    }

    func test_drillSummaries_carriesItemNotes() {
        let vm = makeVMWithDrills(count: 2, sets: 1, ballsPerSet: 10)
        vm.drillSetsData[0][0].madeBalls = 3
        vm.drillSetsData[1][0].madeBalls = 8
        vm.drillNotes = ["低杆容易扎杆", "薄球吃厚"]
        let byId = Dictionary(uniqueKeysWithValues: vm.drillSummaries.map { ($0.drillId, $0.note) })
        XCTAssertEqual(byId["drill_test_0"], "低杆容易扎杆")
        XCTAssertEqual(byId["drill_test_1"], "薄球吃厚")
    }

    func test_visibleItemNote_hidesBlankAndTrims() {
        XCTAssertNil(TrainingItemNote.visible(""))
        XCTAssertNil(TrainingItemNote.visible("   \n"))
        XCTAssertEqual(TrainingItemNote.visible("  手感回来了  "), "手感回来了")
    }

    // MARK: - Save training (SwiftData)

    func test_saveTraining_success() async {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        SyncQueueManager.shared.configure(context: context)

        let vm = makeVMWithDrills(count: 1, sets: 2, ballsPerSet: 10)
        vm.drillSetsData[0][0].madeBalls = 7
        vm.drillSetsData[0][1].madeBalls = 8
        vm.trainingNote = "test note"
        vm.elapsedSeconds = 120

        await vm.saveTraining(context: context)

        XCTAssertTrue(vm.didSaveSuccessfully)
        XCTAssertNil(vm.saveError)

        let sessions = try? context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions?.count, 1)

        let session = sessions?.first
        XCTAssertEqual(session?.note, "test note")
        XCTAssertEqual(session?.totalDurationMinutes, 2) // 120 / 60
        XCTAssertEqual(session?.drillEntries.count, 1)

        let entry = session?.drillEntries.first
        XCTAssertEqual(entry?.sets.count, 2)
        let sortedSets = entry?.sets.sorted { $0.setNumber < $1.setNumber }
        XCTAssertEqual(sortedSets?.first?.madeBalls, 7)
    }

    func test_saveTraining_secondCall_doesNotInsertAnotherSession() async {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        SyncQueueManager.shared.configure(context: context)

        let vm = makeVMWithDrills(count: 1, sets: 1, ballsPerSet: 10)
        await vm.saveTraining(context: context)
        await vm.saveTraining(context: context)

        XCTAssertTrue(vm.didSaveSuccessfully)
        let sessions = try? context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions?.count, 1, "share-then-save must not write a second session")
    }

    func test_saveTraining_empty_drills() async {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext

        let vm = ActiveTrainingViewModel(mode: .free)
        await vm.saveTraining(context: context)

        XCTAssertTrue(vm.didSaveSuccessfully)
        let sessions = try? context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions?.count, 1)
        XCTAssertEqual(sessions?.first?.drillEntries.count, 0)
    }

    // MARK: - v29 W4: 新字段落库实证

    /// W4 唯一硬证据：一次真实 `saveTraining` 后，读回的 session/entry/set
    /// 必须在每个新字段上都拿到**非默认值**（不是「编译过了」也不是「UI 上看着对」）。
    func testSetTimeMatchesSavedHistoryAndSyncAtMinuteBoundary() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        SyncQueueManager.shared.configure(context: container.mainContext)
        let vm = makeVMWithDrills(count: 1, sets: 6, ballsPerSet: 15)
        let intervals: [TimeInterval?] = [nil, 0.4, 59.49, 59.50, 59.75, 60]
        let expected: [Int?] = [nil, 0, 59, 60, 60, 60]
        let sets = intervals.enumerated().map { index, interval in
            DrillSetData(id: index + 1, madeBalls: 2, targetBalls: 15,
                         isCompleted: true, duration: interval)
        }
        XCTAssertNil(DrillSetData(id: 1, duration: 59.75).completedTimeText)
        XCTAssertEqual(sets.map(\.completedTimeText), [nil, "0:00", "0:59", "1:00", "1:00", "1:00"])
        XCTAssertEqual(sets.map(\.durationSeconds), expected)
        XCTAssertEqual(sets.map(\.duration), intervals)
        vm.drillSetsData = [sets]
        vm.elapsedSeconds = 300
        await vm.saveTraining(context: container.mainContext)
        XCTAssertTrue(vm.didSaveSuccessfully)

        let fresh = ModelContext(container)
        let sessions = try fresh.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 1)
        let session = try XCTUnwrap(sessions.first)
        let entry = try XCTUnwrap(session.drillEntries.first)
        let saved = entry.sets.sorted { $0.setNumber < $1.setNumber }
        XCTAssertEqual(saved.map(\.durationSeconds), expected)
        let draft = TrainingDataDraft(session: session, formationProvider: { _ in [] })
        let edited = try XCTUnwrap(draft.entries.first)
        XCTAssertEqual(edited.sets.map(\.durationText), ["", "0", "59", "60", "60", "60"])
        let encoded = try JSONEncoder().encode(TrainingSessionDTO(from: session))
        let decoded = try JSONDecoder().decode(TrainingSessionDTO.self, from: encoded)
        let synced = try XCTUnwrap(decoded.drillEntries.first)
        XCTAssertEqual(synced.sets.sorted { $0.setNumber < $1.setNumber }.map(\.durationSeconds), expected)
    }

    func test_saveTraining_persistsW4Fields_withNonDefaultValues() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        SyncQueueManager.shared.configure(context: context)

        let vm = ActiveTrainingViewModel(
            mode: .plan(drills: [], planId: "plan_beginner_12w")
        )
        vm.drills = [
            ActiveDrill(drillId: "drill_c065", nameZh: "Ghost Game 对抗", sets: 2, ballsPerSet: 10,
                        category: "combined", subcategory: "ghostGame",
                        standardCriteria: "10局Ghost Game中赢3局以上"),
            ActiveDrill(drillId: "drill_c053", nameZh: "中袋角度球", sets: 1, ballsPerSet: 10,
                        category: "accuracy", subcategory: "sidePocket",
                        standardCriteria: "每个球形10球进6球"),
        ]
        vm.drillSetsData = [
            [
                DrillSetData(id: 1, madeBalls: 4, targetBalls: 10, isCompleted: true, duration: 95.4),
                DrillSetData(id: 2, madeBalls: 6, targetBalls: 10, isCompleted: true, duration: 130.0),
            ],
            [
                DrillSetData(id: 1, madeBalls: 7, targetBalls: 10, isCompleted: true, duration: 61.2,
                             formationToken: "manual02", formationName: "中袋角度精准 · 球形2"),
            ],
        ]
        vm.drillNotes = ["开球后清台率偏低", "薄球容易吃厚"]
        vm.trainingNote = "整体状态不错"
        vm.elapsedSeconds = 1800

        await vm.saveTraining(context: context)
        XCTAssertTrue(vm.didSaveSuccessfully)
        XCTAssertNil(vm.saveError)

        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        let session = try XCTUnwrap(sessions.first)

        // session.kind / planId
        XCTAssertEqual(session.kind, "drill")
        XCTAssertEqual(session.planId, "plan_beginner_12w")

        let entries = session.drillEntries.sorted { $0.orderIndex < $1.orderIndex }
        XCTAssertEqual(entries.count, 2)

        // DrillEntry.orderIndex / note / criteriaText
        XCTAssertEqual(entries.map(\.orderIndex), [0, 1])
        XCTAssertEqual(entries[0].note, "开球后清台率偏低")
        XCTAssertEqual(entries[1].note, "薄球容易吃厚")
        XCTAssertEqual(entries[0].criteriaText, "10局Ghost Game中赢3局以上")
        XCTAssertEqual(entries[1].criteriaText, "每个球形10球进6球")

        // DrillSet.durationSeconds / unitLabel / passMade,passTotal
        let ghostSets = entries[0].sets.sorted { $0.setNumber < $1.setNumber }
        XCTAssertEqual(ghostSets.map(\.durationSeconds), [95, 130])
        XCTAssertEqual(ghostSets.map(\.unitLabel), ["局", "局"])       // ghostGame → 局
        XCTAssertEqual(ghostSets.map(\.passMade), [0, 0])              // D-v29-1：未设定
        XCTAssertEqual(ghostSets.map(\.passTotal), [0, 0])
        XCTAssertNil(ghostSets[0].formationToken)                      // 未选球形保持 nil

        // DrillSet.formationToken / formationName（多球形 drill）
        let sidePocketSet = try XCTUnwrap(entries[1].sets.first)
        XCTAssertEqual(sidePocketSet.formationToken, "manual02")
        XCTAssertEqual(sidePocketSet.formationName, "中袋角度精准 · 球形2")
        XCTAssertEqual(sidePocketSet.unitLabel, "球")
        XCTAssertEqual(sidePocketSet.durationSeconds, 61)

        // 落库实证输出（W4 完成标准 3 的证据来源）
        print("[W4-EVIDENCE] session.kind=\(session.kind) planId=\(session.planId ?? "nil")")
        for entry in entries {
            print("[W4-EVIDENCE] entry order=\(entry.orderIndex) drill=\(entry.drillId) "
                  + "note=\"\(entry.note)\" criteria=\"\(entry.criteriaText)\"")
            for set in entry.sets.sorted(by: { $0.setNumber < $1.setNumber }) {
                print("[W4-EVIDENCE]   set#\(set.setNumber) made=\(set.madeBalls)/\(set.targetBalls) "
                      + "unit=\(set.unitLabel) duration=\(set.durationSeconds.map(String.init) ?? "nil") "
                      + "formation=\(set.formationToken ?? "nil")/\(set.formationName ?? "nil") "
                      + "pass=\(set.passMade)/\(set.passTotal)")
            }
        }
    }

    /// 自由训练不得被误算成计划训练（W7 推进判定的前提）。
    func test_saveTraining_freeMode_leavesPlanIdNil() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        SyncQueueManager.shared.configure(context: context)

        let vm = makeVMWithDrills(count: 1, sets: 1, ballsPerSet: 10)
        await vm.saveTraining(context: context)

        let session = try XCTUnwrap(try context.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertNil(session.planId)
        XCTAssertEqual(session.kind, "drill")
    }

    // MARK: - v29 W4: 单位语义

    func test_unitLabel_derivedFromSubcategory() {
        XCTAssertEqual(DrillUnitLabel.label(category: "combined", subcategory: "ghostGame"), "局")
        XCTAssertEqual(DrillUnitLabel.label(category: "combined", subcategory: "runOut"), "次")
        XCTAssertEqual(DrillUnitLabel.label(category: "specialShots", subcategory: "escape"), "次")
        XCTAssertEqual(DrillUnitLabel.label(category: "combined", subcategory: "snakeDrill"), "球")
        XCTAssertEqual(DrillUnitLabel.label(category: "accuracy", subcategory: "straight"), "球")
        XCTAssertEqual(DrillUnitLabel.label(category: "", subcategory: ""), "球")
    }

    // MARK: - v29 W4: 球形选项

    /// 单球形 drill 不出选择 UI（返回空数组）；多球形返回全部球形。
    func test_formationOptions_singleFormationDrillReturnsEmpty() throws {
        let all = DrillTryoutBoardStore.formations(for: "drill_c001")
        try XCTSkipIf(all.isEmpty, "drill_c001 无 Bundle 序列")
        XCTAssertEqual(all.count, 1)
        XCTAssertTrue(ActiveTrainingViewModel.formationOptions(for: "drill_c001").isEmpty)
    }

    func test_formationOptions_multiFormationDrillReturnsAll() throws {
        let all = DrillTryoutBoardStore.formations(for: "drill_c053")
        try XCTSkipIf(all.count < 2, "drill_c053 非多球形")
        let options = ActiveTrainingViewModel.formationOptions(for: "drill_c053")
        XCTAssertEqual(options.count, all.count)
        XCTAssertEqual(options.map(\.token), all.map(\.token))
        XCTAssertFalse(options.contains { $0.token.isEmpty })
    }

    // MARK: - v31 W2: 多球形组展开

    /// 自由训练加入多球形 drill：组序列按「球形 1 轮 1 → … → 球形 N 轮 M」展开，
    /// 且逐组预填对应球形（替代旧行为「全部预填第一个球形」）。
    func test_addDrill_multiFormation_expandsWithPerSetFormationToken() throws {
        let content = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c013"))
        let perFormation = try XCTUnwrap(content.sets.perFormation)
        try XCTSkipIf(perFormation.count < 2, "drill_c013 非多球形")

        let vm = ActiveTrainingViewModel(mode: .free)
        vm.addDrill(content)

        let sets = vm.drillSetsData[0]
        let expectedTokens = perFormation.flatMap {
            Array(repeating: $0.token, count: $0.defaultRounds)
        }
        XCTAssertEqual(sets.map(\.formationToken), expectedTokens)
        XCTAssertEqual(sets.map(\.targetBalls),
                       perFormation.flatMap {
                           Array(repeating: $0.ballsPerRound, count: $0.defaultRounds)
                       })
        XCTAssertEqual(sets.map(\.id), Array(1...sets.count))
        XCTAssertFalse(sets.contains { $0.formationName == nil })

        print("[W2-EVIDENCE] free-mode c013 sets: "
              + sets.map { "#\($0.id) \($0.formationToken ?? "nil")/\($0.targetBalls)" }
                  .joined(separator: " | "))
    }

    /// 逐球形球数异构时，每组 target 跟着自己的球形走。
    /// W2 后 c053 两球形均为 bpr=15 不再异构；改锚仍异构的 c069（sequence 10 + repetition 15），与 W4 同口径。
    func test_addDrill_heterogeneousFormations_perSetTargets() throws {
        let content = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c069"))
        let perFormation = try XCTUnwrap(content.sets.perFormation)
        XCTAssertGreaterThan(Set(perFormation.map(\.ballsPerRound)).count, 1,
                             "drill_c069 应为逐球形球数异构")

        let vm = ActiveTrainingViewModel(mode: .free, access: ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in true }))
        vm.addDrill(content)

        XCTAssertFalse(vm.drillSetsData.isEmpty)
        guard !vm.drillSetsData.isEmpty else { return }
        XCTAssertEqual(vm.drillSetsData[0].map(\.targetBalls),
                       perFormation.flatMap {
                           Array(repeating: $0.ballsPerRound, count: $0.defaultRounds)
                       })
    }

    /// 计划训练：`TodayDrillItem.plannedSets` 原样落到录入行（含逐组球形与球数）。
    func test_loadDrills_planMode_usesPlannedSets() async {
        let planned = [
            PlannedTrainingSet(formationToken: "manual01", formationName: "球形1",
                               targetBalls: 8, mode: .sequence),
            PlannedTrainingSet(formationToken: "manual02", formationName: "球形2",
                               targetBalls: 9, mode: .repetition),
            PlannedTrainingSet(formationToken: "manual02", formationName: "球形2",
                               targetBalls: 9, mode: .repetition),
        ]
        let item = TodayDrillItem(
            id: "focused_drill_c013", drillId: "drill_c013", nameZh: "底袋小角度",
            phaseType: "focused", phaseZh: "专项训练", phaseIcon: "target",
            plannedSets: planned, volumeText: "2 球形 · 3 轮 · 共 26 球", isCompleted: false
        )
        let vm = ActiveTrainingViewModel(mode: .plan(drills: [item], planId: "plan_beginner"))
        await vm.loadDrills()

        XCTAssertEqual(vm.drills.count, 1)
        XCTAssertEqual(vm.drills[0].plannedSets, planned)
        XCTAssertEqual(vm.drillSetsData[0].map(\.targetBalls), [8, 9, 9])
        XCTAssertEqual(vm.drillSetsData[0].map(\.formationToken),
                       ["manual01", "manual02", "manual02"])
    }

    /// 手动「加一组」复制当前位置（首个未完成组），而非末组。
    func test_addSet_copiesCurrentActiveSet() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.drills = [ActiveDrill(
            drillId: "drill_c013", nameZh: "多球形",
            plannedSets: [
                PlannedTrainingSet(formationToken: "manual01", formationName: "球形1",
                                   targetBalls: 8, mode: .repetition),
                PlannedTrainingSet(formationToken: "manual02", formationName: "球形2",
                                   targetBalls: 13, mode: .repetition),
            ]
        )]
        vm.drillSetsData = [[
            DrillSetData(id: 1, targetBalls: 8, formationToken: "manual01", formationName: "球形1"),
            DrillSetData(id: 2, targetBalls: 13, formationToken: "manual02", formationName: "球形2"),
        ]]
        // 当前位置 = 组1（未完成），即使末组是球形2
        vm.addSet(drillIndex: 0)

        let added = vm.drillSetsData[0][2]
        XCTAssertEqual(added.id, 3)
        XCTAssertEqual(added.targetBalls, 8)
        XCTAssertEqual(added.formationToken, "manual01")
    }

    /// 全部完成后「加一组」回落末组（同 token / 同球数）。
    func test_addSet_whenAllCompleted_fallsBackToLast() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.drills = [ActiveDrill(
            drillId: "drill_c013", nameZh: "多球形",
            plannedSets: [
                PlannedTrainingSet(formationToken: "manual01", formationName: "球形1",
                                   targetBalls: 8, mode: .repetition),
                PlannedTrainingSet(formationToken: "manual02", formationName: "球形2",
                                   targetBalls: 13, mode: .repetition),
            ]
        )]
        vm.drillSetsData = [[
            DrillSetData(id: 1, madeBalls: 8, targetBalls: 8, isCompleted: true,
                         formationToken: "manual01", formationName: "球形1"),
            DrillSetData(id: 2, madeBalls: 13, targetBalls: 13, isCompleted: true,
                         formationToken: "manual02", formationName: "球形2"),
        ]]
        vm.addSet(drillIndex: 0)
        let added = vm.drillSetsData[0][2]
        XCTAssertEqual(added.targetBalls, 13)
        XCTAssertEqual(added.formationToken, "manual02")
    }

    /// 结构化加组（v34 后续）：指定球形与杆号，新组插到同球形分节末尾而非整表末尾。
    func test_addSet_withChoice_insertsIntoFormationSection() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.drills = [ActiveDrill(
            drillId: "drill_c013", nameZh: "多球形",
            plannedSets: [
                PlannedTrainingSet(formationToken: "manual01", formationName: "球形1",
                                   targetBalls: 8, mode: .repetition),
                PlannedTrainingSet(formationToken: "manual02", formationName: "球形2",
                                   targetBalls: 13, mode: .repetition),
            ]
        )]
        vm.drillSetsData = [[
            DrillSetData(id: 1, targetBalls: 8, formationToken: "manual01", formationName: "球形1",
                         mode: .repetition, shotIndex: 1, isFormationLocked: true),
            DrillSetData(id: 2, targetBalls: 13, formationToken: "manual02", formationName: "球形2",
                         mode: .repetition, shotIndex: 1, isFormationLocked: true),
        ]]
        let choice = DrillAddSetChoice(
            token: "manual01", name: "球形1", mode: .repetition, shotCount: 5, targetBalls: 8
        )
        vm.addSet(drillIndex: 0, choice: choice, shotIndex: 3)

        let sets = vm.drillSetsData[0]
        XCTAssertEqual(sets.count, 3)
        // 插在球形1分节末尾（index 1），不是整表末尾。
        let added = sets[1]
        XCTAssertEqual(added.formationToken, "manual01")
        XCTAssertEqual(added.shotIndex, 3)
        XCTAssertEqual(added.targetBalls, 8)
        XCTAssertEqual(added.id, 3, "id 取 max+1，避免与既有组撞号")
        XCTAssertFalse(added.isFormationLocked, "手动加组球形可改选")
        // 原球形2组顺延到末尾。
        XCTAssertEqual(sets[2].formationToken, "manual02")
    }

    /// 加组选项：按计划组序列聚合出每球形一项，带模式与序列杆数。
    func test_addSetChoices_aggregatesPerFormation() async throws {
        let content = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c026"))
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.addDrill(content)

        let choices = vm.addSetChoices(at: 0)
        XCTAssertEqual(choices.count, 3, "c026 三球形应各出一项：\(choices.map(\.id))")
        XCTAssertTrue(choices.allSatisfy { $0.mode == .repetition })
        // 序列杆数来自 DrillBoards 序列文件（manual01=5 / manual02=7 / manual03=5 杆）。
        XCTAssertEqual(choices.map(\.shotCount), [5, 7, 5])
        print("[v34后续-EVIDENCE] c026 addSetChoices: "
              + choices.map { "\($0.id) mode=\($0.mode.map(String.init(describing:)) ?? "nil") shots=\($0.shotCount) balls=\($0.targetBalls)" }
                  .joined(separator: " | "))
    }

    /// 计划组序列 → 录入行：重复型逐组带真实杆位 shotIndex，且球形锁定。
    func test_makeSetData_assignsShotIndexAndLocksFormation() async {
        let planned = [
            PlannedTrainingSet(formationToken: "manual01", formationName: "球形1",
                               targetBalls: 8, mode: .repetition),
            PlannedTrainingSet(formationToken: "manual01", formationName: "球形1",
                               targetBalls: 8, mode: .repetition),
            PlannedTrainingSet(formationToken: "manual02", formationName: "球形2",
                               targetBalls: 9, mode: .sequence),
        ]
        let item = TodayDrillItem(
            id: "focused_drill_c013", drillId: "drill_c013", nameZh: "底袋小角度",
            phaseType: "focused", phaseZh: "专项训练", phaseIcon: "target",
            plannedSets: planned, volumeText: "", isCompleted: false
        )
        let vm = ActiveTrainingViewModel(mode: .plan(drills: [item], planId: "plan_beginner"))
        await vm.loadDrills()

        let sets = vm.drillSetsData[0]
        XCTAssertEqual(sets.map(\.shotIndex), [1, 2, nil],
                       "重复型逐组杆位递增；走位链无杆位")
        XCTAssertTrue(sets.allSatisfy(\.isFormationLocked), "计划自带组球形应锁定")
    }

    /// c026 计划路径：plannedSets 必须带 token，供训练页分节。
    func test_c026_planMode_plannedSetsCarryFormationTokens() async throws {
        let content = try XCTUnwrap(DrillContentService.decodeDrillFromBundle(id: "drill_c026"))
        let options = TrainingDoseResolver.formationOptions(forDrillId: "drill_c026")
        XCTAssertGreaterThan(options.count, 1)
        let resolved = TrainingDoseResolver.resolve(content: content, formationOptions: options)
        let tokens = Set(resolved.plannedSets.compactMap(\.formationToken))
        XCTAssertGreaterThan(tokens.count, 1, "多球形应快照 token：\(resolved.plannedSets)")

        let item = TodayDrillItem(
            id: "uitest_c026", drillId: "drill_c026", nameZh: content.nameZh,
            phaseType: "focused", phaseZh: "专项", phaseIcon: "target",
            plannedSets: resolved.plannedSets,
            volumeText: resolved.volumeText(unitLabel: "球"),
            isCompleted: false
        )
        let vm = ActiveTrainingViewModel(mode: .plan(drills: [item], planId: "plan_beginner"))
        await vm.loadDrills()
        guard !vm.drillSetsData.isEmpty else { return XCTFail(vm.saveError ?? "Missing planned sets") }
        let setTokens = Set(vm.drillSetsData[0].compactMap(\.formationToken))
        XCTAssertEqual(setTokens, tokens)
    }

    /// R12（杆位口径）：重复型多球形进度「球形 x/y · 第 m/n 杆 · 第 k 颗」。
    func test_currentSetProgressText_repetitionMultiFormation() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.drills = [ActiveDrill(
            drillId: "drill_c026", nameZh: "厚球分离角",
            plannedSets: [
                PlannedTrainingSet(formationToken: "t1", formationName: "球形1",
                                   targetBalls: 15, mode: .repetition),
                PlannedTrainingSet(formationToken: "t1", formationName: "球形1",
                                   targetBalls: 15, mode: .repetition),
                PlannedTrainingSet(formationToken: "t2", formationName: "球形2",
                                   targetBalls: 15, mode: .repetition),
            ]
        )]
        vm.drillSetsData = [[
            DrillSetData(id: 1, madeBalls: 15, targetBalls: 15, isCompleted: true,
                         formationToken: "t1", formationName: "球形1"),
            DrillSetData(id: 2, madeBalls: 3, targetBalls: 15,
                         formationToken: "t1", formationName: "球形1"),
            DrillSetData(id: 3, targetBalls: 15, formationToken: "t2", formationName: "球形2"),
        ]]
        vm.currentDrillIndex = 0
        XCTAssertEqual(vm.currentSetProgressText, "球形 1/2 · 第 2/2 杆")
    }

    /// R12（杆位口径）：走位链报「第 r 遍 · 第 k/n 杆」。
    func test_currentSetProgressText_sequenceReportsRoundOnly() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.drills = [ActiveDrill(
            drillId: "drill_c039", nameZh: "直线球组合走位",
            plannedSets: [
                PlannedTrainingSet(formationToken: nil, formationName: nil,
                                   targetBalls: 8, mode: .sequence),
                PlannedTrainingSet(formationToken: nil, formationName: nil,
                                   targetBalls: 8, mode: .sequence),
            ]
        )]
        vm.drillSetsData = [[
            DrillSetData(id: 1, madeBalls: 8, targetBalls: 8, isCompleted: true),
            DrillSetData(id: 2, madeBalls: 2, targetBalls: 8),
        ]]
        // 第 2 遍进行中，已进 2 杆 ⇒ 当前是链内第 3/8 杆
        XCTAssertEqual(vm.currentSetProgressText, "第 2 遍 · 第 3/8 杆")
    }

    /// R12：单球形不显示「球形 x/y」。
    func test_currentSetProgressText_singleFormationOmitsFormationLevel() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.drills = [ActiveDrill(
            drillId: "drill_c001", nameZh: "半台直线球",
            plannedSets: [
                PlannedTrainingSet(formationToken: nil, formationName: nil,
                                   targetBalls: 15, mode: .repetition),
                PlannedTrainingSet(formationToken: nil, formationName: nil,
                                   targetBalls: 15, mode: .repetition),
            ]
        )]
        vm.drillSetsData = [[
            DrillSetData(id: 1, targetBalls: 15),
            DrillSetData(id: 2, targetBalls: 15),
        ]]
        let text = vm.currentSetProgressText
        XCTAssertFalse(text.contains("球形"))
        XCTAssertEqual(text, "第 1/2 杆")
    }

    // MARK: - Cleanup

    func test_endTraining_duringMinimizedRestEndsActivityAndAudioImmediately() {
        let activity = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
        defer { vm.cleanup() }
        vm.startTimer()
        vm.startRestTimer()
        vm.minimizeRestOverlay()
        let endCalls = activity.endCalls
        let audioStops = activity.audioDeactivations

        vm.endTraining()

        XCTAssertEqual(vm.trainingPhase, .note)
        XCTAssertFalse(vm.isTimerRunning)
        XCTAssertFalse(vm.isRestTimerActive)
        XCTAssertFalse(vm.isRestOverlayMinimized)
        XCTAssertEqual(vm.restSecondsRemaining, 0)
        XCTAssertEqual(vm.restTotalSeconds, 0)
        XCTAssertEqual(activity.endCalls, endCalls + 1)
        XCTAssertEqual(activity.audioDeactivations, audioStops + 1)

        // Returning from notes or foregrounding must not revive the ended rest.
        vm.resumeTraining()
        vm.refreshTimers(now: Date().addingTimeInterval(120))
        vm.addRestTime(30)
        XCTAssertEqual(vm.trainingPhase, .active)
        XCTAssertFalse(vm.isRestTimerActive)
        XCTAssertEqual(activity.starts.count, 1)
        XCTAssertTrue(activity.updates.isEmpty)
        XCTAssertEqual(activity.endCalls, endCalls + 1)
    }

    func test_cleanup_duringRestEndsActivityAndAudio() {
        let activity = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
        vm.startTimer()
        vm.startRestTimer()
        let endCalls = activity.endCalls
        let audioStops = activity.audioDeactivations

        vm.cleanup()

        XCTAssertFalse(vm.isTimerRunning)
        XCTAssertFalse(vm.isRestTimerActive)
        XCTAssertFalse(vm.shouldShowRestOverlay)
        XCTAssertEqual(vm.restSecondsRemaining, 0)
        XCTAssertEqual(activity.endCalls, endCalls + 1)
        XCTAssertEqual(activity.audioDeactivations, audioStops + 1)
    }

    func test_endTraining_duringRestCompletionCancelsOldDismissal() async throws {
        let activity = RestActivityRecorder()
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity)
        defer { vm.cleanup() }
        vm.startRestTimer()
        let first = try XCTUnwrap(activity.starts.last)
        vm.refreshTimers(now: first.endDate.addingTimeInterval(1))

        vm.endTraining()
        XCTAssertFalse(vm.isRestTimerActive)
        XCTAssertEqual(vm.restTotalSeconds, 0)
        vm.resumeTraining()
        vm.startRestTimer()
        vm.minimizeRestOverlay()
        let endCalls = activity.endCalls
        try await Task.sleep(for: .milliseconds(400))

        XCTAssertTrue(vm.isRestTimerActive)
        XCTAssertTrue(vm.isRestOverlayMinimized)
        XCTAssertEqual(activity.starts.count, 2)
        XCTAssertEqual(activity.endCalls, endCalls)
    }

    func test_cleanup_stops_timer() {
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.startTimer()
        XCTAssertTrue(vm.isTimerRunning)
        vm.cleanup()
        XCTAssertFalse(vm.isTimerRunning)
    }

    // MARK: - Helpers

    private func makeVMWithDrills(count: Int, sets: Int = 3, ballsPerSet: Int = 10,
                                  activity: RestActivityRecorder? = nil) -> ActiveTrainingViewModel {
        let vm = ActiveTrainingViewModel(mode: .free, liveActivityManager: activity ?? RestActivityRecorder())
        for i in 0..<count {
            let drill = ActiveDrill(
                drillId: "drill_test_\(i)",
                nameZh: "测试动作\(i)",
                sets: sets,
                ballsPerSet: ballsPerSet
            )
            vm.drills.append(drill)
        }
        vm.drillSetsData = vm.drills.map { drill in
            (1...drill.sets).map { setNum in
                DrillSetData(id: setNum, targetBalls: drill.ballsPerSet)
            }
        }
        vm.drillNotes = vm.drills.map { _ in "" }
        return vm
    }
}

/// Records the actual payload emitted by the ViewModel; does not simulate ActivityKit rendering.
@MainActor
private final class DelayedRestNotificationCenter: RestNotificationCenter {
    var delayNextAdd = false
    var permitted = false
    var delayPermission = false
    var prompt: CheckedContinuation<Bool, Never>?
    var permissionRequests: [Bool] = []
    var permissionChecked: XCTestExpectation?
    var didAdd: XCTestExpectation?
    var didRemove: XCTestExpectation?
    var added: [UNNotificationRequest] = []
    var removed: [String] = []
    var pending: [String: CheckedContinuation<Void, Never>] = [:]
    func allowed(requestPermission: Bool) async -> Bool {
        permissionRequests.append(requestPermission)
        if delayPermission {
            return await withCheckedContinuation { continuation in
                prompt = continuation
                permissionChecked?.fulfill()
            }
        }
        permissionChecked?.fulfill()
        return permitted
    }
    func removeStaleReminders(keeping revision: String) async {}
    func add(_ request: UNNotificationRequest) async throws {
        added.append(request)
        guard delayNextAdd else { return }
        delayNextAdd = false
        await withCheckedContinuation { continuation in
            pending[request.identifier] = continuation
            didAdd?.fulfill()
        }
    }
    func remove(_ identifier: String) {
        removed.append(identifier)
        didRemove?.fulfill()
    }
}

@MainActor
private final class RecordingRestNotificationCenter: RestNotificationCenter {
    var active: [String: UNNotificationRequest] = [:]
    var permissionRequests: [Bool] = []
    var onPermission: (() -> Void)?
    var addedAll: XCTestExpectation?
    var added: [UNNotificationRequest] = []
    var removed: [String] = []
    var failSecond: Int?
    var rejectReplacement = false
    func allowed(requestPermission: Bool) async -> Bool {
        permissionRequests.append(requestPermission)
        onPermission?()
        return true
    }
    func add(_ request: UNNotificationRequest) async throws {
        added.append(request)
        if rejectReplacement, active[request.identifier] != nil {
            addedAll?.fulfill()
            throw NSError(domain: "RestReminderTests", code: 2)
        }
        active[request.identifier] = request
        addedAll?.fulfill()
        if let failSecond, request.identifier.hasSuffix(".\(failSecond)") {
            throw NSError(domain: "RestReminderTests", code: 1)
        }
    }
    func remove(_ identifier: String) {
        removed.append(identifier)
        active.removeValue(forKey: identifier)
    }
    func removeStaleReminders(keeping revision: String) async {
        for id in Array(active.keys) where id.hasPrefix("cuephys.rest.") && !id.hasPrefix(revision + ".") {
            remove(id)
        }
    }
}

@MainActor
private final class RestActivityRecorder: RestTimerLiveActivityManaging {
    var starts: [RestTimerAttributes.ContentState] = []
    var updates: [RestTimerAttributes.ContentState] = []
    var endCalls = 0
    var audioActivations = 0
    var audioDeactivations = 0
    func startActivity(drillName: String, state: RestTimerAttributes.ContentState) { starts.append(state) }
    func updateActivity(state: RestTimerAttributes.ContentState) { updates.append(state) }
    func endActivity() { endCalls += 1 }
    var reminders: [(Date, Bool)] = []
    var reminderCancellations = 0
    func setMusicResting(_ resting: Bool) {
        if resting { audioActivations += 1 } else { audioDeactivations += 1 }
    }
    func scheduleReminder(at end: Date, requestPermission: Bool) { reminders.append((end, requestPermission)) }
    func cancelReminder() { reminderCancellations += 1 }
}

final class NoteNumberingTests: XCTestCase {
    private func replace(_ text: String, at location: Int? = nil, length: Int = 0, with replacement: String) -> String {
        let range = NSRange(location: location ?? text.utf16.count, length: length)
        guard let edit = NoteNumbering.edit(text: text, range: range, replacement: replacement) else {
            return (text as NSString).replacingCharacters(in: range, with: replacement)
        }
        return (text as NSString).replacingCharacters(in: edit.range, with: edit.replacement)
    }

    func testReturnContinuesNumberedChineseAndEmoji() {
        XCTAssertEqual(replace("1. 稳定出杆🎱", with: "\n"), "1. 稳定出杆🎱\n2. ")
        XCTAssertEqual(replace("9. 瞄准", with: "\n"), "9. 瞄准\n10. ")
    }
    func testEmptyReturnExitsList() {
        XCTAssertEqual(replace("1. 出杆\n2. ", with: "\n"), "1. 出杆\n")
        XCTAssertEqual(replace("1. ", with: "\n"), "")
    }
    func testBackspaceRemovesEmptyPrefixAsOneUnit() {
        XCTAssertEqual(replace("1. 出杆\n2. ", at: 8, length: 1, with: ""), "1. 出杆\n")
    }
    func testPlainTextAndPasteAreNotRenumbered() {
        XCTAssertEqual(replace("以前的心得", with: "\n"), "以前的心得\n")
        XCTAssertEqual(replace("1. ", with: "第一段\n第二段"), "1. 第一段\n第二段")
        XCTAssertNil(NoteNumbering.edit(text: "1. 正常文字", range: NSRange(location: 7, length: 0), replacement: "继续"))
    }
    func testSelectionReplacementAndMidLineReturnKeepRemainingText() {
        XCTAssertEqual(replace("1. abcd", at: 5, length: 0, with: "\n"), "1. ab\n2. cd")
        XCTAssertEqual(replace("1. abcd", at: 5, length: 2, with: "\n"), "1. ab\n2. ")
    }
}

extension ActiveTrainingViewModelTests {
    func testHandbookPausedCoursePersistsOnlyActiveMinutes() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = makeVMWithDrills(count: 1, sets: 1)
        var instant = ContinuousClock.now
        vm.trainingNow = { instant }
        vm.startTimer()
        instant += .milliseconds(59_750)
        vm.pauseTimer()
        instant += .seconds(185)
        vm.refreshTimers()
        XCTAssertEqual(vm.formattedTime, "00:00:59")
        vm.startTimer()
        instant += .milliseconds(60_500)
        vm.endTraining()
        vm.skipNote()
        XCTAssertEqual(vm.elapsedSeconds, 120)
        XCTAssertEqual(vm.formattedTime, "00:02:00")
        await vm.saveTraining(context: container.mainContext)
        XCTAssertTrue(vm.didSaveSuccessfully)
        let reader = ModelContext(container)
        let sessions = try reader.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.map(\.totalDurationMinutes), [2])
    }

    func testHandbookSnakeAllSetsCommitOnce() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let access = ProContentAccess(decision: { _ in .allowed }, drillRequirement: { _ in false })
        let service = TodayTrainingScheduleService(context: context, access: access)
        let result = try service.addLibraryDrill(id: "drill_c042", title: "初级蛇彩",
                                                 ownerKey: CurrentOwnerContext.shared.ownerKey)
        guard case .added(let item) = result else { return XCTFail("Expected a new scheduled lesson") }
        try service.markStarted(item)
        let block = try ScheduledTrainingBlock(item: item)
        let commits = expectation(description: "Single training transaction")
        commits.assertForOverFulfill = true
        let vm = ActiveTrainingViewModel(mode: .scheduled(block), liveActivityManager: RestActivityRecorder(),
                                         access: access, saveAction: { writer in
            try writer.save()
            commits.fulfill()
        })
        await vm.loadDrills()
        vm.restDuration = 0
        let scores = [1, 2, 3, 4, 5, 6, 7, 8, 5, 4, 3, 2, 1, 0, 2, 5]
        let targets = Array(repeating: 15, count: 8) + Array(repeating: 5, count: 8)
        let tokens = Array(repeating: "manual01", count: 8) + Array(repeating: "manual02", count: 8)
        guard vm.drillSetsData.map({ $0.count }) == [16] else { return XCTFail("Expected 16 snake sets") }
        for i in scores.indices {
            vm.drillSetsData[0][i].madeBalls = scores[i]
            vm.completeSet(drillIndex: 0, setIndex: i)
        }
        vm.endTraining()
        vm.skipNote()
        let summary = try XCTUnwrap(vm.drillSummaries.first)
        XCTAssertTrue(summary.sets.allSatisfy(\.isCompleted))
        XCTAssertEqual(summary.sets.map(\.madeBalls), scores)
        XCTAssertEqual(summary.sets.map(\.targetBalls), targets)
        XCTAssertEqual(summary.totalBallsPossible, 160)

        await vm.saveTraining(context: context)
        await vm.saveTraining(context: context)
        await fulfillment(of: [commits], timeout: 2)
        XCTAssertTrue(vm.didSaveSuccessfully)
        let reader = ModelContext(container)
        let sessions = try reader.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 1)
        let saved = try XCTUnwrap(sessions.first)
        XCTAssertEqual(saved.scheduleItemId, block.scheduleItemID)
        XCTAssertEqual(saved.drillEntries.map(\.drillId), ["drill_c042"])
        let sets = try XCTUnwrap(saved.drillEntries.first).sets.sorted { $0.setNumber < $1.setNumber }
        XCTAssertEqual(sets.map(\.setNumber), Array(1...16))
        XCTAssertEqual(sets.map(\.madeBalls), scores)
        XCTAssertEqual(sets.map(\.targetBalls), targets)
        XCTAssertEqual(sets.compactMap(\.formationToken), tokens)
        let stored = try XCTUnwrap(reader.fetch(FetchDescriptor<TodayScheduleItem>()).first)
        XCTAssertEqual(stored.id, block.scheduleItemID)
        XCTAssertEqual(stored.state, TodayScheduleItemState.completed)
        XCTAssertEqual(stored.trainingSessionId, saved.id)
        XCTAssertEqual(try reader.fetch(FetchDescriptor<SyncPendingItem>()).map(\.entityId), [saved.id])
    }
}
