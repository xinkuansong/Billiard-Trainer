import SwiftUI
import SwiftData

struct DrillListView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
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

    // Changing the language can turn one column into two. Track the viewed
    // drill, not a point offset. This reference is local to the list and its
    // updates do not invalidate the grid while scrolling.
    private struct GridFilter: Equatable {
        let query: String
        let category: DrillCategory?
        let level: DrillLevelFilter
        let badge: DrillBadgeFilter
        let ball: BallTypeFilter
        let reset: Int
    }

    private var gridFilter: GridFilter {
        GridFilter(query: viewModel.searchText, category: viewModel.categoryFilter,
                   level: viewModel.levelFilter, badge: viewModel.badgeFilter,
                   ball: viewModel.ballTypeFilter, reset: scrollToken)
    }

    private final class ReadingPosition {
        var filter: GridFilter?
        var language: CueLanguage?
        var drillID: String?
        var atTop = true
    }
    @State private var reading = ReadingPosition()

    private var usesEnglishGrid: Bool {
        language == .english && !typeSize.isAccessibilitySize
    }

    @Environment(\.horizontalSizeClass) private var widthClass

    // Preserve room for the first result above the iPad keyboard suggestion bar.
    private var compactEnglishSearch: Bool {
        usesEnglishGrid && widthClass == .compact && UIDevice.current.userInterfaceIdiom == .pad
            && !viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var librarySearchText: Binding<String> {
        guard language == .english else { return $viewModel.searchText }
        return Binding(get: { viewModel.searchText }, set: viewModel.setEnglishSearchText)
    }

    private var gridHorizontalPadding: CGFloat {
        usesEnglishGrid ? Spacing.xs : Spacing.md
    }

    private var gridColumns: [GridItem] {
        if typeSize.isAccessibilitySize { return [GridItem(.flexible())] }
        if usesEnglishGrid {
            return Array(repeating: GridItem(.flexible(), spacing: Spacing.sm, alignment: .top), count: 2)
        }
        return [
            GridItem(.flexible(), spacing: Spacing.md),
            GridItem(.flexible(), spacing: Spacing.md)
        ]
    }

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
            BTLibrarySearchBar(placeholder: language.text(.librarySearch), text: librarySearchText) {
                libraryFilterMenu
            }
            .modifier(EnglishLibrarySearchInsets())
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
        .alert(language.text(.libraryFavoriteError), isPresented: $favoriteSaveFailed) {
            Button(language.text(.summaryDismiss), role: .cancel) {}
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
        BTCompactMenu(scrollsAtAccessibilitySizes: true) {
            BTCompactMenuSection(language.text(.libraryGame)) {
                ForEach(BallTypeFilter.displayCases) { filter in
                    BTCompactMenuAction {
                        withAnimation(BTMotion.easeFast) {
                            viewModel.ballTypeFilter = filter
                        }
                    } label: {
                        BTCompactMenuChoiceLabel(title: language.gameLabel(filter), isSelected: viewModel.ballTypeFilter == filter)
                    }
                    .accessibilityIdentifier("ballTypeMenu_\(filter.rawValue)")
                }
            }
            Divider()
            BTCompactMenuSection(language.text(.libraryType)) {
                ForEach(DrillBadgeFilter.allCases) { filter in
                    BTCompactMenuAction {
                        withAnimation(BTMotion.easeFast) {
                            viewModel.badgeFilter = filter
                        }
                    } label: {
                        BTCompactMenuChoiceLabel(title: language.typeLabel(filter), isSelected: viewModel.badgeFilter == filter)
                    }
                }
            }
            if libraryFilterActiveCount > 0 {
                BTCompactMenuAction(language.text(.libraryReset), role: .destructive) {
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
                ? language.countText(.libraryActive, libraryFilterActiveCount)
                : language.text(.libraryFilter)
        )
    }

    // MARK: - Main Content (Sidebar + Grid)

    @ViewBuilder
    private var mainContent: some View {
        if usesEnglishGrid {
            GeometryReader { proxy in
                if proxy.size.width < 375 {
                    VStack(spacing: 0) {
                        compactCategories
                        if !viewModel.isLoading && viewModel.drillsByCategory.isEmpty {
                            GeometryReader { bounds in
                                ScrollView {
                                    gridEmptyState
                                        .fixedSize(horizontal: false, vertical: true)
                                        .frame(minHeight: bounds.size.height)
                                }
                                .scrollBounceBehavior(.basedOnSize)
                            }
                            .transition(.opacity)
                        } else {
                            drillGrid
                        }
                    }
                } else {
                    sidebarContent
                }
            }
        } else {
            sidebarContent
        }
    }

    private var sidebarContent: some View {
        HStack(alignment: .top, spacing: 0) {
            categorySidebar
            drillGrid
        }
    }

    private var compactCategories: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 0) {
                    compactCategory(nil)
                    ForEach(DrillCategory.allCases) { category in
                        compactCategory(category)
                    }
                }
            }
            .frame(height: 60)
            .background(Color.btBGSecondary)
            .onChange(of: viewModel.categoryFilter, initial: true) { _, category in
                proxy.scrollTo(category?.id ?? "全部", anchor: .center)
            }
        }
    }

    private func compactCategory(_ category: DrillCategory?) -> some View {
        sidebarItem(
            label: category.map { language.libraryCategory($0) } ?? language.text(.homeAllLevels),
            category: category,
            isSelected: viewModel.categoryFilter == category
        ) {
            viewModel.categoryFilter = category
            scrollToken &+= 1
        }
        .lineLimit(2)
        .frame(width: 92, height: 60)
        .contentShape(Rectangle())
        .accessibilityAddTraits(viewModel.categoryFilter == category ? .isSelected : [])
        .id(category?.id ?? "全部")
    }

    // MARK: - Category Sidebar

    private var categorySidebar: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 0) {
                sidebarItem(
                    label: language.text(.homeAllLevels),
                    category: nil,
                    isSelected: viewModel.categoryFilter == nil
                ) {
                    viewModel.categoryFilter = nil
                    scrollToken &+= 1
                }

                ForEach(DrillCategory.allCases) { category in
                    sidebarItem(
                        label: language.libraryCategory(category),
                        category: category,
                        isSelected: viewModel.categoryFilter == category
                    ) {
                        viewModel.categoryFilter = category
                        scrollToken &+= 1
                    }
                }
            }
        }
        .frame(width: language == .english && typeSize.isAccessibilitySize ? 96 : 76)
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
                BTLibraryCategoryIcon(
                    symbol: category.map { BTLibraryCategorySymbol(category: $0) } ?? .all,
                    isSelected: isSelected
                )

                Text(label)
                    .font(isSelected ? .btCaption.weight(.semibold) : .btCaption)
                    .foregroundStyle(isSelected ? .btPrimary : .btTextSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Spacing.xs)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 60)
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
        .accessibilityIdentifier("sidebar_\(category?.nameZh ?? "全部")")
    }

    // MARK: - Drill Grid

    @ViewBuilder
    private var drillGrid: some View {
        if viewModel.isLoading {
            BTDrillListSkeleton()
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if language == .english && !viewModel.searchText.isEmpty && viewModel.drillsByCategory.isEmpty {
            ViewThatFits(in: .vertical) {
                gridEmptyState.fixedSize(horizontal: false, vertical: true)
                compactEnglishNoResults
            }
            .transition(.opacity)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if viewModel.drillsByCategory.isEmpty {
            gridEmptyState
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            GeometryReader { viewport in
                gridContent(midline: viewport.size.height / 2)
            }
        }
    }

    private func gridContent(midline: CGFloat) -> some View {
        let filter = gridFilter
        return ScrollViewReader { proxy in
            ScrollView {
                // One lazy layout owns all card positions. Nesting independent
                // lazy grids inside a lazy stack loses row estimates on iOS 17 pop.
                LazyVGrid(columns: gridColumns, spacing: compactEnglishSearch ? Spacing.xs : Spacing.md,
                          pinnedViews: [.sectionHeaders]) {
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
                                .onGeometryChange(for: Bool.self) { card in
                                    let frame = card.frame(in: .named(Self.gridTopAnchor))
                                    let margin = Spacing.md / 2
                                    return (frame.minY - margin ..< frame.maxY + margin).contains(midline)
                                } action: { centered in
                                    guard centered, overviewVisible, reading.language == language else { return }
                                    reading.filter = filter
                                    reading.drillID = drill.id
                                }
                                .id(drill.id)
                                .accessibilityIdentifier("drillCard_\(drill.id)")
                            }
                        } header: {
                            sectionHeader(category: group.category)
                                .padding(.horizontal, -gridHorizontalPadding)
                                .padding(.vertical, compactEnglishSearch ? 0 : Spacing.xl - Spacing.md)
                                .background(Color.btBG)
                        }
                    }
                }
                .padding(.horizontal, gridHorizontalPadding)
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: Bool.self) { grid in
                    grid.frame(in: .named(Self.gridTopAnchor)).minY >= -1
                } action: { atTop in
                    if overviewVisible, reading.language == language { reading.atTop = atTop }
                }
                .id(Self.gridTopAnchor)
                .padding(.bottom, Spacing.xxxxl)
            }
            .frame(maxWidth: .infinity)
            .coordinateSpace(name: Self.gridTopAnchor)
            .task(id: overviewVisible ? language : nil) {
                guard overviewVisible else { return }
                let previous = reading.language
                reading.language = language
                guard let previous, (previous == .english) != (language == .english),
                      !reading.atTop, reading.filter == filter, let id = reading.drillID else { return }
                // Tab restoration first applies the previous pixel offset. Resolve
                // the stored drill against the new grid once the tab has returned.
                await Task.yield()
                guard !Task.isCancelled, overviewVisible, filter == gridFilter,
                      viewModel.drillsByCategory.contains(where: { $0.drills.contains { $0.id == id } })
                else { return }
                proxy.scrollTo(id, anchor: .center)
            }
            // Q19.1：点击/重复点击分组即回组顶。立即滚一次（同分组内容不变的情形），
            // 再于筛选去抖（300ms）+ 列表重建后补滚一次（切换分组的情形）。
            .onChange(of: scrollToken) { _, _ in
                reading.drillID = nil
                reading.atTop = true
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
    }

    private func sectionHeader(category: DrillCategory) -> some View {
        BTLibrarySectionHeader(title: language.libraryCategory(category), caption: language.libraryCaption(category),
                               stableTitle: category.nameZh, wrapsCaption: true) {
            BTLibraryCategoryIcon(symbol: BTLibraryCategorySymbol(category: category))
        }
    }

    // MARK: - Level Chips (shared `BTFilterChip` — Training Tab baseline)

    private var levelChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ForEach(DrillLevelFilter.allCases) { filter in
                    BTFilterChip(
                        title: language.levelLabel(filter),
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

    private var hasActiveFilters: Bool {
        viewModel.levelFilter != .all || viewModel.categoryFilter != nil || libraryFilterActiveCount > 0
    }

    // The keyboard can leave less height than the standard badge and padding require.
    private var compactEnglishNoResults: some View {
        let actionTitle = language.text(hasActiveFilters ? .libraryClear : .libraryBrowse)
        return GeometryReader { bounds in
            ScrollView {
                VStack(spacing: Spacing.sm) {
                    Button { viewModel.setEnglishSearchText("") } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.btTitle2)
                            .foregroundStyle(.btPrimary)
                            .frame(width: Spacing.xxxxl, height: Spacing.xxxxl)
                            .background(Color.btPrimary.opacity(0.15), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(actionTitle)
                    Text(language.text(.libraryEmpty))
                        .font(.btHeadline)
                        .foregroundStyle(.btText)
                    Text(language.text(.libraryEmptyHint))
                        .font(.btCallout)
                        .foregroundStyle(.btTextSecondary)
                    Button(actionTitle) { viewModel.setEnglishSearchText("") }
                        .buttonStyle(BTButtonStyle.wrappingPrimary)
                        .padding(.horizontal, Spacing.lg)
                }
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(Spacing.md)
                .frame(maxWidth: .infinity, minHeight: bounds.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .accessibilityIdentifier("drillListEmptyState")
    }

    private var gridEmptyState: some View {
        Group {
            if !viewModel.searchText.isEmpty {
                BTEmptyState(
                    icon: "magnifyingglass",
                    title: language.text(.libraryEmpty),
                    subtitle: language.text(.libraryEmptyHint),
                    actionTitle: language.text(hasActiveFilters ? .libraryClear : .libraryBrowse),
                    action: { librarySearchText.wrappedValue = "" }
                )
            } else if hasActiveFilters {
                BTEmptyState(
                    icon: "line.3.horizontal.decrease",
                    title: language.text(.libraryNoMatch),
                    subtitle: language.text(.libraryFilterHint),
                    actionTitle: language.text(.libraryReset),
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
                    title: language.text(.libraryEmptyCategory),
                    subtitle: language.text(.libraryCategoryHint)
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

private extension CueLanguage {
    func libraryCaption(_ category: DrillCategory) -> String {
        switch category {
        case .fundamentals: text(.libraryBasicsCaption)
        case .accuracy: text(.libraryAccuracyCaption)
        case .cueAction: text(.libraryStrokeCaption)
        case .separation: text(.libraryAnglesCaption)
        case .positioning: text(.libraryPositionCaption)
        case .forceControl: text(.librarySpeedCaption)
        case .specialShots: text(.librarySpecialCaption)
        case .combined: text(.libraryMixedCaption)
        }
    }

    func gameLabel(_ filter: BallTypeFilter) -> String {
        switch filter {
        case .all: text(.homeAllLevels)
        case .nineBall: text(.libraryNine)
        case .chinese8: text(.libraryEight)
        case .universal: text(.libraryAny)
        }
    }

    func typeLabel(_ filter: DrillBadgeFilter) -> String {
        switch filter {
        case .all: text(.libraryAllTypes)
        case .singleShotTutorial: text(.librarySingle)
        case .multiShotTutorial: text(.libraryMulti)
        case .rulesetTutorial: text(.libraryRules)
        }
    }

    func levelLabel(_ filter: DrillLevelFilter) -> String {
        switch filter {
        case .all: text(.homeAllLevels)
        case .beginner: libraryLevel(.L0)
        case .elementary: libraryLevel(.L1)
        case .intermediate: libraryLevel(.L2)
        case .advanced: libraryLevel(.L3)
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

/// The iPad window controls can overlap the search band in a floating window.
/// Measure the full band, independently of the inner field's resulting width.
struct EnglishLibrarySearchInsets: ViewModifier {
    @Environment(\.cueLanguage) private var language
    @State private var controls = UIEdgeInsets.zero

    @ViewBuilder
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *), language == .english, UIDevice.current.userInterfaceIdiom == .pad {
            content
                .padding(.leading, max(0, controls.left - Spacing.lg))
                .padding(.trailing, max(0, controls.right - Spacing.lg))
                .background {
                    DailyWindowControlInsets { insets, _, _ in
                        controls = insets
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
        } else {
            content
        }
    }
}
