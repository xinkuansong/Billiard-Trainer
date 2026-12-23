import SwiftUI
import SwiftData

enum HistoryRoute: Hashable {
    case detail(sessionId: UUID)
}

struct HistoryCalendarView: View {
    @Environment(\.cueLanguage) private var language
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


    private var weekdayLabels: [String] {
        guard language == .english else { return ["一", "二", "三", "四", "五", "六", "日"] }
        var calendar = Calendar.current
        calendar.locale = language.historyLocale
        let weekdays = calendar.shortWeekdaySymbols
        // The existing grid always places Monday first.
        return Array(weekdays.dropFirst()) + weekdays.prefix(1)
    }

    private var monthTitle: String {
        guard language != .simplified else { return vm.monthTitle }
        return vm.currentMonth.formatted(.dateTime.year().month(.wide).locale(language.historyLocale))
    }

    private func markerTitle(_ marker: TrainingHistoryMarker) -> String {
        guard language != .simplified else { return marker.label }
        switch marker.kind {
        case .drill:
            return marker.label == "补记" ? language.text(.historyManualTag) : language.historyShortCategory(marker.label)
        case .cognitive: return language.text(.markerAngle)
        case .kBallPractice: return language.text(.markerContact)
        case .kickPractice: return language.text(.markerKick)
        case .massePractice: return language.text(.markerMasse)
        case .jumpPractice: return language.text(.markerJump)
        case .bankPractice: return language.text(.markerBank)
        case .defensePractice: return language.text(.markerSafety)
        case .twoBallPractice: return language.text(.markerTwo)
        case .threeBallPractice: return language.text(.markerThree)
        case .separationPractice: return language.text(.markerSeparation)
        case .simulatedAccuracy: return language.text(.markerSimulation)
        case .tool: return language.text(.markerTool)
        case nil: return marker.label
        }
    }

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
            ) { language.text($0 == .history ? .historySegment : .historyStatistics) }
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
        .onChange(of: router.savedHistoryRequest, initial: true) { _, request in
            guard let request else { return }
            router.savedHistoryRequest = nil
            guard request.ownerKey == ownerKey else { return }
            activeTab = .history
            readClock = Date()
            if let date = request.sessionDate { vm.focusSavedTraining(at: date) }
            readRefresh += 1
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
                            Button(language.text(.historyDone)) { selectedCognitiveSession = nil }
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
            .accessibilityLabel(language.text(.historyPreviousMonth))
            Spacer()
            Text(monthTitle)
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
            .accessibilityLabel(language.text(.historyNextMonth))
        }
        .padding(.horizontal, Spacing.xl)
        .padding(.top, Spacing.sm)
    }

    // MARK: - Calendar Card

    private var calendarCard: some View {
        VStack(spacing: Spacing.md) {
            if !monthIsUsable {
                Text(language.text(vm.readMonthError == nil && !readService.preparationFailed ? .historyCalendarLoading : .historyCalendarFailed))
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .accessibilityIdentifier("history.calendarStatus")
            } else if usableMonth?.days.isEmpty == true && usableMonth?.availability.unreadableByDay.isEmpty == true {
                Text(language.text(.historyEmptyMonth))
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

    private func markerIcon(_ marker: TrainingHistoryMarker) -> String {
        switch marker.kind {
        case .drill:
            if marker.label == "补记" { return BTIcon.editPad }
            return DrillCategory.allCases.first { $0.shortNameZh == marker.label }?.icon ?? BTIcon.calendar
        case .separationPractice: return DrillCategory.separation.icon
        case .cognitive: return BTIcon.angle
        case .tool: return BTIcon.hammer
        case nil: return BTIcon.calendar
        default: return BTIcon.scope
        }
    }

    @ViewBuilder
    private func markerContent(_ marker: TrainingHistoryMarker) -> some View {
        let title = markerTitle(marker)
        if language == .english {
            // Measure intact words at the existing type size, inside the badge padding.
            ViewThatFits(in: .horizontal) {
                Text(verbatim: title).fixedSize()
                if let split = title.lastIndex(of: " ") {
                    Text(verbatim: title.replacingCharacters(in: split..<title.index(after: split), with: "\n"))
                        .fixedSize()
                        .accessibilityLabel(Text(verbatim: title))
                }
                Image(systemName: markerIcon(marker))
                    .accessibilityLabel(Text(verbatim: title))
            }
        } else {
            Text(title).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func dayCell(_ day: CalendarDay) -> some View {
        let dayNum = Calendar.current.component(.day, from: day.date)
        let marker = day.isCurrentMonth ? usableMonth?.days[Calendar.current.startOfDay(for: day.date)] : nil
        let selected = day.isCurrentMonth && vm.isSelected(day.date)
        let today = day.isCurrentMonth && vm.isToday(day.date)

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
                    markerContent(marker)
                        .multilineTextAlignment(.center)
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
            .contentShape(Rectangle())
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
                        Text(language.text(.historyPreviousPage)).frame(minWidth: 80, minHeight: 44).contentShape(Rectangle())
                    }
                    .disabled(vm.readPageIndex == 0 || !dayIsUsable || vm.readDayLoading)
                    .accessibilityIdentifier("history.previousPage")
                    Spacer()
                    Text(language.historyNumber(.historyPage, vm.readPageIndex + 1)).font(.btFootnote).foregroundStyle(.btTextSecondary)
                    Spacer()
                    Button { vm.nextReadPage() } label: {
                        Text(language.text(.historyNextPage)).frame(minWidth: 80, minHeight: 44).contentShape(Rectangle())
                    }
                    .disabled(vm.readNextCursor == nil || !dayIsUsable || vm.readDayLoading)
                    .accessibilityIdentifier("history.nextPage")
                }.font(.btSubheadlineMedium).buttonStyle(.plain).foregroundStyle(.btPrimary)
            }
        }
    }

    private var selectedDateTitle: String {
        if language != .simplified {
            return vm.selectedDate.formatted(.dateTime.weekday(.wide).year().month(.wide).day().locale(language.historyLocale))
        }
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
            Text(language.text(.historyEmpty))
                .font(.btCallout)
                .foregroundStyle(.btTextSecondary)
            Button {
                router.switchTab(.training)
            } label: {
                Text(language.text(.historyGetStarted))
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
                Text(language.text(unavailableOnSelectedDay > 0 ? .historyNoReadableRecords : .historyNoSession))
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
