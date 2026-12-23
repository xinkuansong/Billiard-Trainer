import SwiftUI
import Observation

extension ProContentAccess.Failure {
    var messageKey: CueLanguage.Key {
        switch self {
        case .unavailable: .planDetailUnavailable
        case .loginRequired: .planDetailLogin
        case .checking: .planDetailChecking
        case .proRequired: .planDetailPro
        }
    }
}

enum AppTab: Int, CaseIterable {
    case training = 0
    case drillLibrary
    case angle
    case history
    case profile

    var titleKey: CueLanguage.Key {
        switch self {
        case .training: .training
        case .drillLibrary: .drills
        case .angle: .practice
        case .history: .history
        case .profile: .profile
        }
    }

    var title: String { CueLanguage.simplified.text(titleKey) }

    var icon: String {
        switch self {
        case .training:     return "dumbbell.fill"
        case .drillLibrary: return "list.bullet.rectangle"
        case .angle:        return "scope"
        case .history:      return "clock.arrow.circlepath"
        case .profile:      return "person.circle"
        }
    }

    var selectedIcon: String {
        switch self {
        case .drillLibrary: return "list.bullet.rectangle.fill"
        case .profile:      return "person.circle.fill"
        default:            return icon
        }
    }

}


@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab = .training
    var trainingPath = NavigationPath()
    var drillLibraryPath = NavigationPath()
    var anglePath = NavigationPath()
    var historyPath = NavigationPath()
    var profilePath = NavigationPath()

    // On phones the table already has a portrait-to-landscape transition.
    // Skip only the preceding push. Back navigation and the table turn
    // run in their own transactions with their original animations.
    private func pushTable(_ push: () -> Void) {
        guard UIDevice.current.userInterfaceIdiom == .phone else { return push() }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, push)
    }

    func openDailyClearance() {
        pushTable { trainingPath.append(TrainingRoute.dailyClearance) }
    }

    func openPractice(_ route: AngleRoute) {
        switch route {
        case .positionPlayComposer, .shotSimulation:
            pushTable { anglePath.append(route) }
        default:
            anglePath.append(route)
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    @ObservationIgnored private var didConsumeLiveReviewLaunch = false

    /// Consume once per router, including after popping or recreating MainTabView.
    @discardableResult
    func applyLiveReviewLaunchOnce(_ request: LiveReviewLaunchRequest) -> Bool {
        guard !didConsumeLiveReviewLaunch else { return false }
        didConsumeLiveReviewLaunch = true
        switch request.destination {
        case .theory(let id):
            anglePath = NavigationPath()
            anglePath.append(AngleRoute.theoryPage(id))
            selectedTab = .angle
        case .drillDetail(let id):
            drillLibraryPath = NavigationPath()
            drillLibraryPath.append(id)
            selectedTab = .drillLibrary
        }
        print("\(request.capabilityMarker) routed pageId=\(request.pageID) contentId=\(request.contentID)")
        return true
    }
    #endif

    /// 「训练计划」列表上次点开的计划 id（官方 planId 或自定义 UUID 串）。
    /// 只在 pop 时读，不作为界面的观察依赖。
    @ObservationIgnored var planListRestoreID: String?

    var activeTrainingMode: TrainingMode?
    var minimizedTrainingVM: ActiveTrainingViewModel?
    var activeTrainingVM: ActiveTrainingViewModel?

    var isTrainingMinimized: Bool { minimizedTrainingVM != nil }
    var trainingAccessError: CueLanguage.Key?

    func startTraining(mode: TrainingMode) {
        do { try ProContentAccess.live.require(mode) }
        catch {
            trainingAccessError = (error as? ProContentAccess.Failure)?.messageKey ?? .planDetailUnavailable
            return
        }
        let vm = ActiveTrainingViewModel(mode: mode)
        activeTrainingVM = vm
        activeTrainingMode = mode
    }

    func resumeMinimizedTraining() {
        guard let vm = minimizedTrainingVM else { return }
        guard vm.hasCurrentOwner else {
            trainingAccessError = .trainingOwnerRestart
            return
        }
        vm.expandRestOverlay()
        minimizedTrainingVM = nil
        activeTrainingVM = vm
        activeTrainingMode = vm.mode
    }

    func minimizeTraining(_ vm: ActiveTrainingViewModel) {
        minimizedTrainingVM = vm
    }

    struct SavedHistoryRequest: Equatable {
        let ownerKey: String
        let sessionDate: Date?
    }
    var savedHistoryRequest: SavedHistoryRequest?

    func onTrainingDismissed() {
        defer { activeTrainingVM = nil }
        guard let vm = activeTrainingVM, vm.opensHistoryOnDismiss,
              vm.didSaveSuccessfully, vm.hasCurrentOwner else { return }
        savedHistoryRequest = .init(ownerKey: vm.ownerKey, sessionDate: vm.savedSessionDate)
        switchTab(.history)
    }

    func switchTab(_ tab: AppTab) {
        selectedTab = tab
    }

    func resetCurrentTabStack() {
        switch selectedTab {
        case .training:     trainingPath = NavigationPath()
        case .drillLibrary: drillLibraryPath = NavigationPath()
        case .angle:        anglePath = NavigationPath()
        case .history:      historyPath = NavigationPath()
        case .profile:      profilePath = NavigationPath()
        }
    }
}
