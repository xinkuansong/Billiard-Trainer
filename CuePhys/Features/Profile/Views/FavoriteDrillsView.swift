import SwiftUI
import SwiftData

struct FavoriteDrillsView: View {
    @Environment(\.cueLanguage) private var language
    let ownerKey: String
    @Query private var favorites: [DrillFavorite]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(AppRouter.self) private var router
    @State private var pendingFavoriteIDs: Set<String> = []
    @State private var drills: [DrillContent] = []
    @State private var isLoading = true
    @State private var favoriteSaveFailed = false

    init(ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.ownerKey = ownerKey
        _favorites = Query(filter: #Predicate { $0.ownerKey == ownerKey })
    }

    var body: some View {
        Group {
            if isLoading {
                ScrollView {
                    LazyVStack(spacing: Spacing.sm) {
                        ForEach(0..<6, id: \.self) { _ in
                            BTDrillCardSkeleton()
                        }
                    }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.top, Spacing.md)
                    .btShimmer()
                }
                .transition(.opacity)
            } else if drills.isEmpty {
                BTEmptyState(
                    icon: "heart.slash",
                    title: language.text(.libraryNoFavorites),
                    subtitle: language.text(.libraryNoFavoritesHint),
                    actionTitle: language.text(.libraryShow),
                    iconColor: .btFavorite,
                    action: {
                        dismiss()
                        router.switchTab(.drillLibrary)
                    }
                )
                .transition(.opacity)
            } else {
                ScrollView {
                    LazyVStack(spacing: Spacing.sm) {
                        ForEach(drills) { drill in
                            NavigationLink(value: drill.id) {
                                BTDrillCard(
                                    drill: drill,
                                    isFavorited: true,
                                    isUnlocked: subscriptionManager.isPremium,
                                    onFavoriteTap: { removeFavorite(drill.id) }
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.top, Spacing.md)
                }
                .transition(.opacity)
            }
        }
        .animation(BTMotion.easeFast, value: isLoading)
        .background(.btBG)
        .navigationTitle(language.text(.profileFavorites))
        .alert(language.text(.libraryFavoriteError), isPresented: $favoriteSaveFailed) {
            Button(language.text(.summaryDismiss), role: .cancel) {}
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .task(id: favorites.count) {
            await loadFavoriteDrills()
        }
    }

    private func loadFavoriteDrills() async {
        isLoading = true
        let service = DrillContentService.shared
        let favoriteIds = Set(favorites.map(\.drillId))
        let allDrills = await service.loadFallbackDrills()
        drills = allDrills.filter { favoriteIds.contains($0.id) }
        withAnimation(BTMotion.easeFast) {
            isLoading = false
        }
    }

    private func removeFavorite(_ drillId: String) {
        guard !pendingFavoriteIDs.contains(drillId) else { return }
        let enabled = false, requestedOwner = ownerKey
        pendingFavoriteIDs.insert(drillId)
        Task { @MainActor in
            defer { pendingFavoriteIDs.remove(drillId) }
            do {
                try await TrainingWriteAdmission.perform(in: modelContext.container) {
                    guard CurrentOwnerContext.shared.ownerKey == requestedOwner else { throw CancellationError() }
                    try withAnimation(BTMotion.easeFast) {
                        try LocalDrillFavoriteRepository.setFavorite(enabled, drillID: drillId,
                            ownerKey: requestedOwner, context: modelContext)
                    }
                }
            } catch is CancellationError { }
            catch { favoriteSaveFailed = true }
        }
    }
}

#Preview("Light") {
    NavigationStack {
        FavoriteDrillsView()
    }
    .environment(AppRouter())
    .modelContainer(for: DrillFavorite.self, inMemory: true)
}

#Preview("Dark") {
    NavigationStack {
        FavoriteDrillsView()
    }
    .environment(AppRouter())
    .modelContainer(for: DrillFavorite.self, inMemory: true)
    .preferredColorScheme(.dark)
}
