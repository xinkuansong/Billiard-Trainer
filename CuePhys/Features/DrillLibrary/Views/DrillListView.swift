import SwiftUI
import SwiftData

struct DrillListView: View {
    let ownerKey: String
    @StateObject private var viewModel = DrillListViewModel()
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(AppRouter.self) private var router
    @Query private var favorites: [DrillFavorite]
    @Environment(TrainingReadService.self) private var readService
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase
    @State private var pendingFavoriteIDs: Set<String> = []
    @State private var readDay = Date()
    @State private var countsScope: TrainingReadScope?
    @State private var countsLocal: UInt64 = 0
    @State private var countsMemory: UInt64 = 0
    private var hasPracticeCounts: Bool {
        countsScope == readScope && readService.canRetain(scope: readScope, local: countsLocal, memory: countsMemory)
    }
    @State private var practiceReadFailed = false
    @Environment(\.modelContext) private var modelContext

    init(ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.ownerKey = ownerKey
        _favorites = Query(filter: #Predicate { $0.ownerKey == ownerKey })
    }

    /// Q19.1：侧栏点击回组顶（无记忆）——每次点击分组（含重复点击当前分组）自增，
    /// 触发右侧内容列表滚动到顶部锚点。
    @State private var favoriteSaveFailed = false
    @State private var scrollToken = 0
    private static let gridTopAnchor = "drillGridTop"

    private let gridColumns = [
        GridItem(.flexible(), spacing: Spacing.md),
        GridItem(.flexible(), spacing: Spacing.md),
    ]

    private var readScope: TrainingReadScope {
        .init(ownerKey: ownerKey, now: calendar.startOfDay(for: readDay), calendar: calendar,
              contentVersion: "training-overview-v1")
    }
    private var overviewVisible: Bool { router.selectedTab == .drillLibrary && router.drillLibraryPath.isEmpty && scenePhase == .active }
    private var readTaskKey: String {
        "\(readScope)|\(readService.refreshKey)|\(overviewVisible)"
    }

    var body: some View {
        VStack(spacing: 0) {
            BTLibrarySearchBar(placeholder: "搜索动作", text: $viewModel.searchText) {
                libraryFilterMenu
            }
            // v28 W3: keep a single quick-chip row (level), aligned with Training Tab.
            levelChips
                .padding(.bottom, Spacing.xs)

            TrainingReadStatus(isPending: !hasPracticeCounts,
                               failed: practiceReadFailed || readService.preparationFailed,
                               hasUsableContent: hasPracticeCounts) {
                practiceReadFailed = false
                readService.retry()
            }
            mainContent
        }
        .background { BTBlueprintBackground(style: .library).ignoresSafeArea() }
        .alert("收藏保存失败，请稍后重试", isPresented: $favoriteSaveFailed) {
            Button("知道了", role: .cancel) {}
        }
        .task {
            await viewModel.loadDrills()
        }
        .task(id: readTaskKey) {
            guard overviewVisible else { return }
            let requestedScope = readScope
            let requestedGeneration = readService.generation
            let requestedMemory = readService.memoryRevision
            let requestedLocal = readService.currentLocalRevision
            do {
                let value = try await readService.overview(scope: requestedScope)
                try Task.checkCancellation()
                guard overviewVisible, readScope == requestedScope else { return }
                try readService.validateOverviewPublication(ownerKey: ownerKey, generation: requestedGeneration,
                                                            memoryRevision: requestedMemory)
                viewModel.updatePracticeCounts(value.library.practiceCounts)
                countsScope = requestedScope; countsLocal = requestedLocal
                countsMemory = requestedMemory; practiceReadFailed = false
            } catch is CancellationError { }
            catch TrainingReadCacheFailure.staleRevision { }
            catch { practiceReadFailed = true }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in readDay = Date() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in readDay = Date() }
        .onChange(of: scenePhase) { _, phase in if phase == .active { readDay = Date() } }
    }

    /// Ball type + tutorial filters live in one Menu (v28 W3); badge shows active count.
    private var libraryFilterActiveCount: Int {
        var count = 0
        if viewModel.ballTypeFilter != .all { count += 1 }
        if viewModel.badgeFilter != .all { count += 1 }
        return count
    }

    private var libraryFilterMenu: some View {
        BTCompactMenu {
            BTCompactMenuSection("球种") {
                ForEach(BallTypeFilter.displayCases) { filter in
                    BTCompactMenuAction {
                        withAnimation(BTMotion.easeFast) {
                            viewModel.ballTypeFilter = filter
                        }
                    } label: {
                        BTCompactMenuChoiceLabel(title: filter.rawValue, isSelected: viewModel.ballTypeFilter == filter)
                    }
                    .accessibilityIdentifier("ballTypeMenu_\(filter.rawValue)")
                }
            }
            Divider()
            BTCompactMenuSection("动作类型") {
                ForEach(DrillBadgeFilter.allCases) { filter in
                    BTCompactMenuAction {
                        withAnimation(BTMotion.easeFast) {
                            viewModel.badgeFilter = filter
                        }
                    } label: {
                        BTCompactMenuChoiceLabel(title: filter.menuLabel, isSelected: viewModel.badgeFilter == filter)
                    }
                }
            }
            if libraryFilterActiveCount > 0 {
                BTCompactMenuAction("清除筛选", role: .destructive) {
                    withAnimation(BTMotion.easeFast) {
                        viewModel.ballTypeFilter = .all
                        viewModel.badgeFilter = .all
                    }
                }
            }
        } label: {
            ZStack(alignment: .topTrailing) {
                Image(systemName: BTIcon.filter)
                    .font(.btBody)
                    .foregroundStyle(libraryFilterActiveCount > 0 ? Color.btPrimary : Color.btTextSecondary)
                    .frame(width: 44, height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: BTRadius.sm)
                            .fill(libraryFilterActiveCount > 0 ? Color.btPrimaryMuted : Color.btBGTertiary)
                    )
                    .contentShape(Rectangle())

                if libraryFilterActiveCount > 0 {
                    Text("\(libraryFilterActiveCount)")
                        .font(.btCaption2.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.btPrimary, in: Capsule())
                        .offset(x: 4, y: -2)
                }
            }
        }
        .buttonStyle(BTPressableStyle.row)
        .accessibilityIdentifier("badgeFilterMenu")
        .accessibilityLabel(
            libraryFilterActiveCount > 0
                ? "筛选，已选 \(libraryFilterActiveCount) 项"
                : "筛选球种与动作类型"
        )
    }

    // MARK: - Main Content (Sidebar + Grid)

    private var mainContent: some View {
        HStack(alignment: .top, spacing: 0) {
            categorySidebar
            drillGrid
        }
    }

    // MARK: - Category Sidebar

    private var categorySidebar: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                sidebarItem(
                    label: "全部",
                    category: nil,
                    isSelected: viewModel.categoryFilter == nil
                ) {
                    viewModel.categoryFilter = nil
                    scrollToken &+= 1
                }

                ForEach(DrillCategory.allCases) { category in
                    sidebarItem(
                        label: category.nameZh,
                        category: category,
                        isSelected: viewModel.categoryFilter == category
                    ) {
                        viewModel.categoryFilter = category
                        scrollToken &+= 1
                    }
                }
            }
        }
        .frame(width: 76)
        .background(Color.btBGSecondary)
    }

    private func sidebarItem(
        label: String,
        category: DrillCategory?,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: Spacing.xs) {
                Group {
                    if let category {
                        BTDrillCategoryIcon(category: category, size: 22, filled: isSelected)
                    } else {
                        Image(systemName: isSelected ? "square.grid.2x2.fill" : "square.grid.2x2")
                            .font(.btSubheadline)
                            .foregroundStyle(isSelected ? .btPrimary : .btTextSecondary)
                    }
                }
                .frame(height: 22)

                Text(label)
                    .font(isSelected ? .btCaption.weight(.semibold) : .btCaption)
                    .foregroundStyle(isSelected ? .btPrimary : .btTextSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 60)
            .background(isSelected ? Color.btBG : .clear)
            .overlay(alignment: .leading) {
                if isSelected {
                    Rectangle()
                        .fill(Color.btPrimary)
                        .frame(width: 3)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("sidebar_\(label)")
    }

    // MARK: - Drill Grid

    @ViewBuilder
    private var drillGrid: some View {
        if viewModel.isLoading {
            BTDrillListSkeleton()
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.drillsByCategory.isEmpty {
            gridEmptyState
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ScrollViewReader { proxy in
            ScrollView {
                // One lazy layout owns all card positions. Nesting independent
                // lazy grids inside a lazy stack loses row estimates on iOS 17 pop.
                LazyVGrid(columns: gridColumns, spacing: Spacing.md, pinnedViews: [.sectionHeaders]) {
                    ForEach(viewModel.drillsByCategory, id: \.category.id) { group in
                        Section {
                            ForEach(group.drills) { drill in
                                Button {
                                    router.drillLibraryPath.append(drill.id)
                                } label: {
                                    BTDrillGridCard(
                                        drill: drill,
                                        isFavorited: isFavorited(drill.id),
                                        isUnlocked: subscriptionManager.isPremium,
                                        practiceCount: hasPracticeCounts ? viewModel.practiceCounts[drill.id, default: 0] : 0,
                                        onFavoriteTap: { toggleFavorite(drill.id) }
                                    )
                                }
                                .buttonStyle(.plain)
                                .id(drill.id)
                                .accessibilityIdentifier("drillCard_\(drill.id)")
                            }
                        } header: {
                            sectionHeader(category: group.category)
                                .padding(.horizontal, -Spacing.md)
                                .padding(.vertical, Spacing.xl - Spacing.md)
                                .background(Color.btBG)
                        }
                    }
                }
                .padding(.horizontal, Spacing.md)
                .frame(maxWidth: .infinity)
                .id(Self.gridTopAnchor)
                .padding(.bottom, Spacing.xxxxl)
            }
            .frame(maxWidth: .infinity)
            // Q19.1：点击/重复点击分组即回组顶。立即滚一次（同分组内容不变的情形），
            // 再于筛选去抖（300ms）+ 列表重建后补滚一次（切换分组的情形）。
            .onChange(of: scrollToken) { _, _ in
                withAnimation(BTMotion.easeChrome) {
                    proxy.scrollTo(Self.gridTopAnchor, anchor: .top)
                }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.36) {
                    withAnimation(BTMotion.easeChrome) {
                        proxy.scrollTo(Self.gridTopAnchor, anchor: .top)
                    }
                }
            }
            // Preserve the existing scroll offset across detail navigation.
            .transition(.opacity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func sectionHeader(category: DrillCategory) -> some View {
        BTLibrarySectionHeader(title: category.nameZh) {
            BTDrillCategoryIcon(category: category, size: 22, filled: true)
        }
    }

    // MARK: - Level Chips (shared `BTFilterChip` — Training Tab baseline)

    private var levelChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ForEach(DrillLevelFilter.allCases) { filter in
                    BTFilterChip(
                        title: filter.rawValue,
                        isSelected: viewModel.levelFilter == filter,
                        accessibilityIdentifier: "levelFilter_\(filter.rawValue)"
                    ) {
                        guard viewModel.levelFilter != filter else { return }
                        withAnimation(BTMotion.easeFast) {
                            viewModel.levelFilter = filter
                        }
                        scrollToken &+= 1
                    }
                }
            }
            .padding(.horizontal, Spacing.lg)
        }
        // Keep Training Tab chip chrome; tighten vertical rhythm so the grid stays scannable.
        .padding(.top, Spacing.sm)
        .padding(.bottom, Spacing.xs)
    }

    // MARK: - Empty State

    private var gridEmptyState: some View {
        Group {
            if !viewModel.searchText.isEmpty {
                BTEmptyState(
                    icon: "magnifyingglass",
                    title: "没有找到相关动作",
                    subtitle: "试试其他关键词或浏览分类",
                    actionTitle: "浏览全部动作",
                    action: { viewModel.searchText = "" }
                )
            } else if viewModel.levelFilter != .all
                        || viewModel.badgeFilter != .all
                        || viewModel.ballTypeFilter != .all
                        || viewModel.categoryFilter != nil {
                BTEmptyState(
                    icon: "line.3.horizontal.decrease",
                    title: "没有符合筛选的动作",
                    subtitle: "试试调整等级、角标、球种或分类",
                    actionTitle: "清除筛选",
                    action: {
                        viewModel.levelFilter = .all
                        viewModel.badgeFilter = .all
                        viewModel.ballTypeFilter = .all
                        viewModel.categoryFilter = nil
                    }
                )
            } else {
                BTEmptyState(
                    icon: "tray",
                    title: "该分类暂无训练项目",
                    subtitle: "试试选择其他分类或球种"
                )
            }
        }
        .frame(maxHeight: .infinity)
        .accessibilityIdentifier("drillListEmptyState")
    }

    // MARK: - Favorites

    private func isFavorited(_ drillId: String) -> Bool {
        favorites.contains { $0.drillId == drillId }
    }

    private func toggleFavorite(_ drillId: String) {
        guard !pendingFavoriteIDs.contains(drillId) else { return }
        let enabled = !isFavorited(drillId), requestedOwner = ownerKey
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
            catch TrainingReadCacheFailure.staleRevision { }
            catch { favoriteSaveFailed = true }
        }
    }
}

#Preview("Light") {
    NavigationStack {
        DrillListView()
            .navigationTitle("动作库")
    }
    .environment(AppRouter())
    .modelContainer(for: [DrillFavorite.self, TrainingSession.self], inMemory: true)
}

#Preview("Dark") {
    NavigationStack {
        DrillListView()
            .navigationTitle("动作库")
    }
    .environment(AppRouter())
    .modelContainer(for: [DrillFavorite.self, TrainingSession.self], inMemory: true)
    .preferredColorScheme(.dark)
}
