import SwiftUI

extension CueLanguage {
    func statsRange(_ range: StatisticsTimeRange) -> String {
        switch range {
        case .week: text(.statsWeek)
        case .month: text(.statsMonth)
        case .year: text(.statsYear)
        }
    }

    func statsBreakdown(days: Int, minutes: Int) -> String {
        historyNumber(days == 1 ? .homeDaysOne : .homeDaysOther, days) + " · " + historyNumber(.historyMinutes, minutes)
    }

    func statsScore(_ item: CategorySuccessRate) -> String {
        let singular = item.target == 1
        let units = item.units.sorted().map { value in
            switch value {
            case "球": text(singular ? .statsBallOne : .statsBalls)
            case "局": text(singular ? .statsRackOne : .statsRacks)
            case "次": text(singular ? .statsAttemptOne : .statsAttempts)
            default: value
            }
        }.joined(separator: "/")
        let score = "\(item.made.formatted())/\(item.target.formatted())"
        return units.isEmpty ? score : score + " " + units
    }
}

struct StatisticsView: View {
    @Environment(\.cueLanguage) private var language
    var ownerKey: String = DeviceGuestIdentity.ownerKey()
    var isActive = true
    @Environment(TrainingReadService.self) private var readService
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var reads = TrainingAnalyticsPageState()
    @State private var readClock = Date()
    @State private var readRefresh = 0
    private var visible: Bool { isActive && scenePhase == .active }
    private var scope: TrainingReadScope {
        .init(ownerKey:ownerKey,now:Calendar.current.startOfDay(for:readClock),calendar:.current,
              contentVersion:vm.readContentVersion)
    }
    private var readKey: String {
        "\(vm.readRequest(scope:scope))|\(readService.refreshKey)|\(visible)|\(readRefresh)"
    }
    private var usableRead: TrainingAnalyticsRead.Cached? {
        reads.visibleValue(service: readService, request: vm.readRequest(scope: scope))
    }
    private func retryReads() { readService.retry(); readRefresh += 1 }

    @StateObject private var vm = StatisticsViewModel()

    var body: some View {
        ProAccessGate { authorizedContent }
            .accessibilityHidden(!visible)
    }

    private var authorizedContent: some View {
        Group {
            if usableRead == nil && reads.errorMessage == nil && !readService.preparationFailed {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if usableRead == nil {
                // F-ST-01：失败与空态分流 + 重试入口。
                BTEmptyState(
                    icon: "exclamationmark.triangle",
                    title: language.text(.statsUnavailable),
                    subtitle: language.text(reads.errorMessage == nil ? .statsReadRetry : .statsRefreshRetry),
                    actionTitle: language.text(.accountRetry)
                ) {
                    retryReads()
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, Spacing.lg)
            } else if case .statistics(let result) = usableRead {
                StatisticsDashboard(report: result, period: $vm.timeRange,
                    ready: reads.isCurrent(vm.readRequest(scope:scope), revision:readService.generation,
                                           memory:readService.memoryRevision), ownerKey: ownerKey, isActive: isActive)
                    .id(vm.readRequest(scope: scope))
            }
        }
        .overlay(alignment:.top) {
            if usableRead != nil {
                TrainingReadStatus(isPending:readService.isPreparing || reads.isLoading,
                    failed:readService.preparationFailed || reads.errorMessage != nil,
                    hasUsableContent:true,retry:retryReads)
            }
        }
        .task(id:visible) { if visible { await vm.loadReadCategories() } }
        .task(id:readKey) {
            guard visible, !vm.readContentVersion.isEmpty else { return }
            _ = await reads.load(service: readService, request: vm.readRequest(scope: scope),
                                 mapping: vm.categoryMapping)
        }
        .onChange(of:scenePhase) { _, value in if value == .active { readClock = Date() } }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in readClock = Date() }
        .onReceive(NotificationCenter.default.publisher(for:.NSSystemTimeZoneDidChange)) { _ in readClock = Date(); readRefresh += 1 }
    }
}

#if DEBUG
#Preview("Light") {
    NavigationStack {
        StatisticsView()
    }
        .environmentObject(SubscriptionManager.shared)
    .trainingReadPreview()
}

#Preview("Dark") {
    NavigationStack {
        StatisticsView()
    }
        .environmentObject(SubscriptionManager.shared)
    .trainingReadPreview()
    .preferredColorScheme(.dark)
}
#endif
