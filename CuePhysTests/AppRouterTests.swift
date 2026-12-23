import XCTest
import SwiftUI
import Observation
@testable import CuePhys

@MainActor
final class AppRouterTests: XCTestCase {

    func testTabSelectionDoesNotInvalidateNavigationOrTrainingObservers() {
        let router = AppRouter()
        let path = observe { _ = router.trainingPath.count }
        let presentation = observe { _ = router.activeTrainingMode; _ = router.isTrainingMinimized }
        let error = observe { _ = router.trainingAccessError }
        let selection = observe { _ = router.selectedTab }

        for tab in AppTab.allCases { router.switchTab(tab) }

        XCTAssertEqual(path.value, 0)
        XCTAssertEqual(presentation.value, 0)
        XCTAssertEqual(error.value, 0)
        XCTAssertEqual(selection.value, 1) // Observation tracking is one-shot.
        router.trainingPath.append(TrainingRoute.notes)
        XCTAssertEqual(path.value, 1)
        router.trainingAccessError = .planDetailUnavailable
        XCTAssertEqual(error.value, 1)
    }

    func testNavigationChangesOnlyInvalidateTheirOwnStack() {
        let router = AppRouter()
        let training = observe { _ = router.trainingPath.count }
        let library = observe { _ = router.drillLibraryPath.count }
        let profile = observe { _ = router.profilePath.count }
        router.drillLibraryPath.append("drill_c001")
        XCTAssertEqual(library.value, 1)
        XCTAssertEqual(training.value, 0)
        XCTAssertEqual(profile.value, 0)
        router.profilePath.append("settings")
        XCTAssertEqual(profile.value, 1)
        XCTAssertEqual(training.value, 0)
    }

    func testSwitchingTabsPreservesStacksAndResetOnlyClearsCurrentStack() {
        let paths: [ReferenceWritableKeyPath<AppRouter, NavigationPath>] = [
            \.trainingPath, \.drillLibraryPath, \.anglePath, \.historyPath, \.profilePath
        ]
        for (selectedIndex, tab) in AppTab.allCases.enumerated() {
            let router = AppRouter()
            for path in paths { router[keyPath: path].append("saved-route") }
            for destination in AppTab.allCases { router.switchTab(destination) }
            XCTAssertTrue(paths.allSatisfy { router[keyPath: $0].count == 1 })
            router.switchTab(tab)
            router.resetCurrentTabStack()
            for (index, path) in paths.enumerated() {
                XCTAssertEqual(router[keyPath: path].count, index == selectedIndex ? 0 : 1)
            }
        }
    }

    func testMinimizedPresentationIsObservedAndRetainsTheSameSession() {
        let router = AppRouter()
        let vm = ActiveTrainingViewModel(mode: .free)
        let minimized = observe { _ = router.isTrainingMinimized }
        router.minimizeTraining(vm)
        XCTAssertEqual(minimized.value, 1)
        for tab in AppTab.allCases { router.switchTab(tab) }
        XCTAssertTrue(router.minimizedTrainingVM === vm)
        let presentation = observe { _ = router.activeTrainingMode }
        router.resumeMinimizedTraining()
        XCTAssertEqual(presentation.value, 1)
        XCTAssertTrue(router.activeTrainingVM === vm)
        XCTAssertNil(router.minimizedTrainingVM)
        router.activeTrainingMode = nil // Binding dismissal precedes onDismiss.
        router.onTrainingDismissed()
        XCTAssertNil(router.activeTrainingVM)
    }

    func testMissingTrainingSourceKeepsReasonIndependentOfDisplayLanguage() throws {
        let router = AppRouter()
        router.startTraining(mode: .plan(drills: [], planId: "missing-language-fixture"))
        let reason = try XCTUnwrap(router.trainingAccessError)
        XCTAssertEqual(reason, .planDetailUnavailable)
        XCTAssertNil(router.activeTrainingMode)
        XCTAssertNil(router.activeTrainingVM)
        XCTAssertEqual(CueLanguage.simplified.text(reason), "训练内容暂不可用，请重新选择")
        #if DEBUG
        XCTAssertEqual(CueLanguage.english.text(reason), "Training content unavailable. Choose again.")
        XCTAssertEqual(CueLanguage.traditional.text(reason), "訓練內容暫時無法使用，請重新選擇")
        XCTAssertEqual(CueLanguage.english.text(.trainingAccessTitle), "Can’t start training")
        XCTAssertEqual(CueLanguage.traditional.text(.trainingAccessTitle), "暫時無法開始訓練")
        #endif
        XCTAssertEqual(router.trainingAccessError, reason)
        let cases: [(ProContentAccess.Failure, CueLanguage.Key)] = [
            (.unavailable, .planDetailUnavailable), (.checking, .planDetailChecking),
            (.loginRequired, .planDetailLogin), (.proRequired, .planDetailPro)
        ]
        for (failure, key) in cases {
            XCTAssertEqual(failure.messageKey, key)
            XCTAssertEqual(CueLanguage.simplified.text(key), failure.localizedDescription)
        }
    }

    func testChangedOwnerCannotResumeAndErrorCanBeDismissed() {
        let owner = CurrentOwnerContext.shared
        let previous = owner.ownerKey
        defer { owner.setOwnerKey(previous) }
        let router = AppRouter()
        let vm = ActiveTrainingViewModel(mode: .free)
        router.minimizeTraining(vm)
        owner.useAccount(userID: "v76-other-owner")
        router.resumeMinimizedTraining()
        XCTAssertEqual(router.trainingAccessError, .trainingOwnerRestart)
        XCTAssertNil(router.activeTrainingMode)
        XCTAssertTrue(router.minimizedTrainingVM === vm)
        let error = observe { _ = router.trainingAccessError }
        router.trainingAccessError = nil
        XCTAssertEqual(error.value, 1)
    }

    func testPlanBookmarkDoesNotBecomeAnObservationDependency() {
        let router = AppRouter()
        let bookmark = observe { _ = router.planListRestoreID }
        router.planListRestoreID = "plan_beginner"
        XCTAssertEqual(router.planListRestoreID, "plan_beginner")
        XCTAssertEqual(bookmark.value, 0)
    }

    private func observe(_ read: () -> Void) -> RouterObservationCounter {
        let counter = RouterObservationCounter()
        withObservationTracking(read, onChange: { counter.increment() })
        return counter
    }

    func test_resumeMinimizedTraining_expandsRestOverlay() {
        let router = AppRouter()
        let vm = ActiveTrainingViewModel(mode: .free)
        vm.isRestTimerActive = true
        vm.minimizeRestOverlay()
        XCTAssertTrue(vm.isRestOverlayMinimized)
        XCTAssertFalse(vm.shouldShowRestOverlay)

        router.minimizeTraining(vm)
        router.resumeMinimizedTraining()

        XCTAssertFalse(vm.isRestOverlayMinimized)
        XCTAssertTrue(vm.shouldShowRestOverlay)
        XCTAssertNil(router.minimizedTrainingVM)
        XCTAssertNotNil(router.activeTrainingMode)
    }
}

private final class RouterObservationCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0
    var value: Int { lock.lock(); defer { lock.unlock() }; return count }
    func increment() { lock.lock(); defer { lock.unlock() }; count += 1 }
}
