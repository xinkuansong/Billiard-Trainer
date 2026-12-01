#if DEBUG
import SwiftUI
import SwiftData

@MainActor private struct TrainingReadPreviewModifier: ViewModifier {
    private let container: ModelContainer
    private let service: TrainingReadService
    private let router: AppRouter
    init(tab: AppTab) {
        container = ModelContainerFactory.makeInMemoryContainer()
        let defaults = UserDefaults(suiteName:"CuePhys.analyticsPreview")!
        let owner = CurrentOwnerContext(defaults:defaults)
        owner.setOwnerKey(DeviceGuestIdentity.ownerKey())
        service = TrainingReadService(container:container,owner:owner,defaults:defaults)
        router = AppRouter(); router.selectedTab = tab
    }
    func body(content: Content) -> some View {
        content.environment(service).environment(router).modelContainer(container)
            .environmentObject(SubscriptionManager.shared)
            .task { service.setActive(true) }
            .onDisappear { service.setActive(false) }
    }
}
extension View {
    @MainActor func trainingReadPreview(tab: AppTab = .history) -> some View {
        modifier(TrainingReadPreviewModifier(tab:tab))
    }
}
#endif
