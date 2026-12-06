import SwiftUI
import SwiftData

enum HistoryRoute: Hashable {
    case detail(sessionId: UUID)
}

struct HistoryCalendarView: View {
    let ownerKey: String
    @Environment(AppRouter.self) private var router
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(TrainingReadService.self) private var readService
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var vm = HistoryViewModel()
    @State private var activeTab: HistoryTab = .history
    @State private var showSubscription = false
    @State private var selectedSessionId: UUID?
    private struct CognitiveSelection: Identifiable { let id: UUID }
    @State private var selectedCognitiveSession: CognitiveSelection?
    @State private var hasVisitedStatistics = false
    @State private var readClock = Date()
    @State private var readRefresh = 0

    private var historyIsActive: Bool { router.selectedTab == .history && activeTab == .history && scenePhase == .active }
    private var readScope: TrainingReadScope {
        .init(ownerKey: ownerKey, now: Calendar.current.startOfDay(for: readClock),
              calendar: .current, contentVersion: vm.readContentVersion)
    }
    private var readKey: String {
        "\(readScope)|\(readService.refreshKey)|\(historyIsActive)|\(readRefresh)"
    }
    private var usableMonth: TrainingHistoryMonth? {
        vm.canRetainMonth(service: readService, scope: readScope) ? vm.readMonth : nil
    }
    private var monthIsUsable: Bool { usableMonth != nil && vm.readMonthIsCurrent }
    private var dayIsUsable: Bool { vm.readDayLoaded && vm.canRetainDay(service: readService, scope: readScope) }
    private func retryReads() { readService.retry(); readRefresh += 1 }


    private let weekdayLabels = ["一", "二", "三", "四", "五", "六", "日"]

    init(ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.ownerKey = ownerKey
    }

    var body: some View {
        VStack(spacing: 0) {
            BTSegmentedTab(
                tabs: HistoryTab.allCases,
                selected: $activeTab,
                systemImage: { $0 == .history ? BTIcon.clockHistory : BTIcon.chartBar },
                proBadgeState: { tab in
                    tab == .statistics
                        ? subscriptionManager.isPremium : nil
                }
            ) { $0.rawValue }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, Spacing.lg)
                .padding(.vertical, Spacing.sm)

            // F-HI-04：保活历史与统计，避免切 Tab 重建闪 ProgressView。
            ZStack {
                historyPane
                    .opacity(activeTab == .history ? 1 : 0)
                    .allowsHitTesting(activeTab == .history)
                // First entering history must not also decode the statistics store.
                // Once visited, keep its state across segment changes.
                if hasVisitedStatistics {
                    StatisticsView(ownerKey:ownerKey, isActive:router.selectedTab == .history && activeTab == .statistics)
                        .opacity(activeTab == .statistics ? 1 : 0)
                        .allowsHitTesting(activeTab == .statistics)
                }
            }
        }
        .background { BTBlueprintBackground(style: .history).ignoresSafeArea() }
        .task(id: historyIsActive) { if historyIsActive { await vm.loadReadCategories() } }
        .task(id: "\(readKey)|\(vm.currentMonth)") {
            if historyIsActive { await vm.loadReadMonth(service: readService, scope: readScope) }
        }
        .task(id: "\(readKey)|\(vm.selectedDate)|\(vm.readPageIndex)") {
            if historyIsActive { await vm.loadReadDay(service: readService, scope: readScope) }
        }
        .onChange(of: activeTab) { _, value in if value == .statistics { hasVisitedStatistics = true } }
        .onChange(of: scenePhase) { _, value in if value == .active { readClock = Date() } }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in readClock = Date() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in
            readClock = Date(); vm.resetReadPage()
        }
        .onReceive(NotificationCenter.default.publisher(for: .didRestoreAccountData)) { note in
            guard note.object as? String == ownerKey else { return }
            vm.resetReadPage(); readRefresh += 1
        }
        .sheet(isPresented: Binding(
            get: { selectedSessionId != nil },
            set: { if !$0 { selectedSessionId = nil } }
        ), onDismiss: {
            // The commit revision handles edits/deletion. An unchanged detail return
            // reuses the same page and preserves the selected date and scroll state.
            readRefresh += 1
        }) {
            if let id = selectedSessionId {
                NavigationStack {
                    TrainingDetailView(sessionId: id, ownerKey: ownerKey)
                }
            }
        }
        .sheet(isPresented: $showSubscription) {
            SubscriptionView()
        }
        .sheet(item: $selectedCognitiveSession) { session in
            NavigationStack {
                HistoryCognitiveDetailView(id: session.id, ownerKey: ownerKey)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("完成") { selectedCognitiveSession = nil }
                        }
                    }
            }
        }

    }

    // MARK: - History Content

    private var historyPane: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    TrainingReadStatus(isPending: !monthIsUsable || !dayIsUsable,
                        failed: readService.preparationFailed || vm.readMonthError != nil || vm.readDayError != nil,
                        hasUsableContent: usableMonth != nil && dayIsUsable, retry: retryReads)
                    monthNavigator
                    calendarCard
                    dailySessionList.id("historyDayList")
                }
                .padding(.horizontal, Spacing.lg)
                .padding(.bottom, 96)
                .animation(BTMotion.springPanel, value: vm.selectedDate)
                .animation(BTMotion.springPanel, value: vm.currentMonth)
            }
            .onChange(of: vm.readPageIndex) { _, _ in scroll.scrollTo("historyDayList", anchor: .top) }
        }
    }

    private var unavailableOnSelectedDay: Int {
        guard monthIsUsable else { return 0 }
        return usableMonth?.availability.unreadableByDay[Calendar.current.startOfDay(for: vm.selectedDate)] ?? 0
    }

    // MARK: - Month Navigator

    private var monthNavigator: some View {
        HStack {
            Button {
                withAnimation(BTMotion.springPanel) { vm.previousMonth() }
            } label: {
                Image(systemName: BTIcon.chevronLeft)
                    .foregroundStyle(.btTextSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("history.previousMonth")
            Spacer()
            Text(vm.monthTitle)
                .font(.btHeadline)
                .foregroundStyle(.btText)
                .accessibilityIdentifier(monthIsUsable ? "history.monthReady" : "history.monthTitle")
            Spacer()
            Button {
                withAnimation(BTMotion.springPanel) { vm.nextMonth() }
            } label: {
                Image(systemName: BTIcon.chevronRight)
                    .foregroundStyle(.btTextSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("history.nextMonth")
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.top, Spacing.sm)
    }

    // MARK: - Calendar Card

    private var calendarCard: some View {
        VStack(spacing: Spacing.md) {
            if !monthIsUsable {
                Text((vm.readMonthError == nil && !readService.preparationFailed) ? "正在加载日历…" : "日历暂时无法更新，请重试")
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .accessibilityIdentifier("history.calendarStatus")
            } else if usableMonth?.days.isEmpty == true && usableMonth?.availability.unreadableByDay.isEmpty == true {
                Text("本月暂无记录")
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
            }
            weekdayHeader
            calendarGrid
        }
        .padding(Spacing.lg)
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        .shadow(color: colorScheme == .dark ? .clear : .black.opacity(0.04), radius: 8, x: 0, y: 2)
    }

    private var weekdayHeader: some View {
        HStack(spacing: 0) {
            ForEach(weekdayLabels, id: \.self) { label in
                Text(label)
                    .font(.btCaption)
                    .foregroundStyle(.btTextTertiary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var calendarGrid: some View {
        VStack(spacing: Spacing.xs) {
            ForEach(Array(vm.weeksInMonth.enumerated()), id: \.offset) { _, week in
                HStack(spacing: 0) {
                    ForEach(week) { day in
                        dayCell(day)
                    }
                }
            }
        }
    }

    private func dayCell(_ day: CalendarDay) -> some View {
        let dayNum = Calendar.current.component(.day, from: day.date)
        let hasSession = day.isCurrentMonth && (usableMonth?.days[Calendar.current.startOfDay(for: day.date)] != nil)
        let selected = day.isCurrentMonth && vm.isSelected(day.date)
        let today = day.isCurrentMonth && vm.isToday(day.date)
        let marker = hasSession ? vm.marker(for: day.date) : nil

        return Button {
            if day.isCurrentMonth && !vm.isSelected(day.date) {
                withAnimation(BTMotion.springPanel) {
                    vm.selectedDate = day.date
                }
            }
        } label: {
            VStack(spacing: 2) {
                ZStack {
                    if today {
                        Circle()
                            .fill(Color.btPrimary)
                            .frame(width: 36, height: 36)
                    } else if selected {
                        Circle()
                            .strokeBorder(Color.btPrimary, lineWidth: 2)
                            .frame(width: 36, height: 36)
                    }

                    Text("\(dayNum)")
                        .font(.btSubheadline)
                        .fontWeight((today || selected) ? .semibold : .regular)
                        .foregroundStyle(
                            !day.isCurrentMonth ? .btTextTertiary.opacity(0.6) :
                            today ? .white :
                            selected ? .btPrimary :
                            .btText
                        )
                }
                .frame(width: 36, height: 36)

                if let marker {
                    // v29 W6：tool 活跃用淡色标记与训练标记区分——工具使用不是训练量、
                    // 不进任何成绩聚合（契约 §5.3）。
                    Text(marker.label)
                        .font(.btMicro)
                        .fontWeight(.medium)
                        .foregroundStyle(marker.isToolActivity ? Color.btTextSecondary : .white)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(marker.isToolActivity
                                    ? Color.btPrimary.opacity(0.18)
                                    : Color.btPrimary)
                        .clipShape(RoundedRectangle(cornerRadius: BTRadius.xs))
                } else {
                    Color.clear.frame(height: 14)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 54)
        }
        // F-HI-02：日格按压；FL-004 保持 plain 基底语义（BTPressableStyle 无 tint）。
        .buttonStyle(BTPressableStyle.row)
        .disabled(!day.isCurrentMonth)
    }

    // MARK: - Session List

    private var dailySessionList: some View {
        VStack(alignment: .leading, spacing: Spacing.md) {
            Text(selectedDateTitle).font(.btSubheadlineMedium).foregroundStyle(.btText)
                .accessibilityIdentifier(dayIsUsable ? "history.dayReady" : "history.dayTitle")
            if !dayIsUsable {
                if vm.readDayError == nil && !readService.preparationFailed {
                    ProgressView().frame(maxWidth: .infinity).accessibilityIdentifier("history.dayLoading")
                }
            } else if vm.readRows.isEmpty {
                if usableMonth?.availability.hasRecords == false && (usableMonth?.availability.allUnreadable.isEmpty ?? true) {
                    emptyState
                } else { noSessionHint }
            } else {
                ForEach(vm.readRows, id: \.key) { row in
                    HistorySummaryRow(row: row, categoryLabel: vm.readCategoryLabel(for: row),
                        isPremium: subscriptionManager.isPremium,
                        openTraining: { selectedSessionId = row.key.id },
                        openCognitive: { selectedCognitiveSession = .init(id: row.key.id) },
                        showSubscription: { showSubscription = true })
                }
            }
            if vm.readPageIndex > 0 || vm.readNextCursor != nil {
                HStack {
                    Button { vm.previousReadPage() } label: {
                        Text("上一页").frame(minWidth: 80, minHeight: 44).contentShape(Rectangle())
                    }
                    .disabled(vm.readPageIndex == 0 || !dayIsUsable || vm.readDayLoading)
                    .accessibilityIdentifier("history.previousPage")
                    Spacer()
                    Text("第 \(vm.readPageIndex + 1) 页").font(.btFootnote).foregroundStyle(.btTextSecondary)
                    Spacer()
                    Button { vm.nextReadPage() } label: {
                        Text("下一页").frame(minWidth: 80, minHeight: 44).contentShape(Rectangle())
                    }
                    .disabled(vm.readNextCursor == nil || !dayIsUsable || vm.readDayLoading)
                    .accessibilityIdentifier("history.nextPage")
                }.font(.btSubheadlineMedium).buttonStyle(.plain).foregroundStyle(.btPrimary)
            }
        }
    }

    private var selectedDateTitle: String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "yyyy年M月d日 EEEE"
        return fmt.string(from: vm.selectedDate)
    }

    // 紧凑型空状态：内嵌在日历下方，不使用整屏 BTEmptyState（会被 Tab 栏遮挡，见 UR-20260529 U-03）。
    private var emptyState: some View {
        VStack(spacing: Spacing.md) {
            Image(systemName: BTIcon.calendarPlus)
                .font(.btTitle)
                .foregroundStyle(.btTextTertiary)
            Text("还没有训练记录")
                .font(.btCallout)
                .foregroundStyle(.btTextSecondary)
            Button {
                router.switchTab(.training)
            } label: {
                Text("去开始第一次练球吧")
                    .font(.btSubheadlineSemibold)
                    .foregroundStyle(.btPrimary)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xxl)
    }

    private var noSessionHint: some View {
        HStack {
            Spacer()
            VStack(spacing: Spacing.sm) {
                Image(systemName: BTIcon.moonZzz)
                    .font(.btTitle)
                    .foregroundStyle(.btTextTertiary)
                Text(unavailableOnSelectedDay > 0 ? "暂无可显示的记录" : "当天无训练记录")
                    .font(.btCallout)
                    .foregroundStyle(.btTextSecondary)
            }
            .padding(.vertical, Spacing.xxl)
            Spacer()
        }
    }


}

@MainActor private struct HistoryCalendarPreview: View {
    private let container: ModelContainer
    private let service: TrainingReadService
    private let router: AppRouter

    init() {
        let container = try! ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        self.container = container
        service = TrainingReadService(container: container, owner: .shared,
            defaults: UserDefaults(suiteName: "CuePhys.historyPreview")!)
        router = AppRouter(); router.selectedTab = .history
    }

    var body: some View {
        NavigationStack { HistoryCalendarView(ownerKey: CurrentOwnerContext.shared.ownerKey).navigationTitle("记录") }
            .environment(router).environment(service)
            .environmentObject(SubscriptionManager.shared)
            .modelContainer(container)
            .task { service.setActive(true) }
            .onDisappear { service.setActive(false) }
    }
}

#Preview("Light") { HistoryCalendarPreview().preferredColorScheme(.light) }
#Preview("Dark") { HistoryCalendarPreview().preferredColorScheme(.dark) }
