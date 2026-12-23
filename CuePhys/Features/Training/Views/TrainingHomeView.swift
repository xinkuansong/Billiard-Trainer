import SwiftUI
import SwiftData

extension TodayDrillItem {
    func suggestionVolume(lessonID: String?, plan: CuePlanText, language: CueLanguage) -> String {
        if language != .simplified, !plan.isFallback, lessonID == "plan_beginner.stage03.lesson01",
           !plannedSets.isEmpty, plannedSets.allSatisfy({ $0.mode == .repetition }) {
            return language.sets(setCount) + " · " + language.shots(totalBalls)
        }
        guard let dose = suggestedDose else { return volumeText }
        return dose.resolved.volumeText(unitLabel: dose.unit, language: language)
    }
}

struct TrainingHomeView: View {
    @Environment(\.cueLanguage) private var language
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .headline) private var titleSize: CGFloat = 18
    @ScaledMetric(relativeTo: .caption2) private var dayWidth: CGFloat = 39
    @Namespace private var planUnderline
    private var stacked: Bool { typeSize >= .xxLarge }
    private var listSeparator: String { language == .english ? ", " : "，" }
    let ownerKey: String
    @State private var trainingWriteAction = TrainingForegroundAction()
    @StateObject private var viewModel = TrainingHomeViewModel()
    @StateObject private var profile: OwnerProfileStore
    @EnvironmentObject private var authState: AuthState
    @Environment(AppRouter.self) private var router
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.calendar) private var calendar
    @Query(sort: \CustomPlan.createdAt, order: .reverse) private var customPlans: [CustomPlan]
    @Query private var activePlans: [UserActivePlan]
    @Query private var schedules: [TodayTrainingSchedule]
    @Environment(TrainingReadService.self) private var readService
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.startupReport) private var startupReport
    @State private var readDay = Date()
    #if DEBUG && targetEnvironment(simulator)
    @State private var overnightDidEnterBackground = false
    #endif
    @State private var storedOverview: TrainingOverviewRead?
    @State private var overviewScope: TrainingReadScope?
    @State private var overviewLocal: UInt64 = 0
    @State private var overviewMemory: UInt64 = 0
    private var overview: TrainingOverviewRead? {
        guard overviewScope == readScope,
              readService.canRetain(scope: readScope, local: overviewLocal, memory: overviewMemory) else { return nil }
        return storedOverview
    }
    @State private var overviewFailed = false
    @State private var todayProjection = TrainingTodaySnapshot.empty
    @State private var todayProjectionScope: TrainingReadScope?
    @State private var freeTrainingOrdinals: [UUID: Int] = [:]
    @State private var sessionLinksKnown = false
    @State private var currentNames: [UUID: CueScheduledDrillNames] = [:]
    @State private var scheduleTitles: [UUID: SourceTitle] = [:]
    @State private var scheduleSessions: [UUID: [TrainingTodaySnapshot.Selection]] = [:]
    @State private var savedSources: [UUID: TrainingHomeSource] = [:]

    // Cache facts, not translated labels. A language change must not reload or rewrite history.
    private enum SourceTitle {
        case freeSession(Int)
        case official(planID: String?, title: String?, order: Int?)
        case named(String?, template: Bool, drillID: String? = nil)

        func display(_ language: CueLanguage) -> String {
            switch self {
            case .freeSession(let ordinal):
                return language.countText(.homeFreeSession, ordinal)
            case .official(let id, let title, let lesson):
                let name = title.map { CueRecordText.display($0, id: id, language: language) }
                    ?? language.text(.homePlanTraining)
                return lesson.map { name + " · " + language.countText(.homeLesson, $0) } ?? name
            case .named(let title, let template, let id):
                let name = title.map { CueRecordText.display($0, id: template ? nil : id, language: language) }
                    ?? language.text(template ? .homeTemplateTraining : .homeFree)
                return name + " · " + language.text(template ? .homeTemplate : .homeFreeShort)
            }
        }
    }

    private struct TrainingHomeSource {
        let title: SourceTitle
        let icon: String
        let kind: String
        let doses: [UUID: SavedDose]
    }

    private struct SavedDose {
        let sets: Int
        let totals: [String: Int]
    }
    @State private var toast: BTToastMessage?
    @State private var planToDelete: CustomPlan?
    @State private var showDeleteConfirm = false
    @State private var dailyClearanceState: DailyClearanceHomeState = .notStarted
    @State private var dailyClearanceGame = UserPreferences.shared.dailyClearanceGame
    @State private var didInstallDailyClearanceHomeFixture = false
    @State private var didInstallV54ScheduleFixture = false
    #if DEBUG && targetEnvironment(simulator)
    @State private var didFailScheduleRemoval = false
    #endif
    @State private var expandedScheduleItemIDs: Set<UUID> = []
    @State private var primaryTop: CGFloat?
    @State private var viewportBottom: CGFloat = 0

    // Measure the overlap so the last card can scroll clear of the floating action.
    private var primaryClearance: CGFloat {
        guard !router.isTrainingMinimized,
              !viewModel.isLoading, let primaryTop else { return 0 }
        return max(0, viewportBottom - primaryTop + BTTrainingPillMetrics.edgeGap)
    }
    @State private var suggestionExpanded = false
    @StateObject private var scrollReference = TrainingHomeScrollReference()
    @State private var retainedContentHeight: CGFloat = 0
    @State private var historySelection: TrainingTodaySnapshot.Selection?
    @State private var showCourseSelection = false
    @State private var showManualTraining = false
    @State private var selectedCourseIDs: [UUID] = []

    init(ownerKey: String = DeviceGuestIdentity.ownerKey()) {
        self.ownerKey = ownerKey
        _profile = StateObject(wrappedValue: OwnerProfileStore(ownerKey: ownerKey))
        _customPlans = Query(
            filter: #Predicate { $0.ownerKey == ownerKey },
            sort: \CustomPlan.createdAt,
            order: .reverse
        )
        _activePlans = Query(filter: #Predicate { $0.ownerKey == ownerKey })
        _schedules = Query(filter: #Predicate { $0.ownerKey == ownerKey })
    }

    private enum DailyClearanceHomeState {
        case notStarted, inProgress, completed

        var title: CueLanguage.Key {
            switch self {
            case .notStarted: .homeRunout
            case .inProgress: .homeResumeRunout
            case .completed: .homeRunoutDone
            }
        }

        var accessibilityState: CueLanguage.Key {
            switch self {
            case .notStarted: .homeRunoutPending
            case .inProgress: .scheduleRunning
            case .completed: .scheduleCompleted
            }
        }
    }

    private var runoutGameName: String {
        dailyClearanceGame.displayName(in: language)
    }

    private enum HeaderLogoMetrics {
        static let size: CGFloat = 50
        /// F5 的 P 下端在 viewBox 的 y = 1623。按墨迹底边对齐标题，保留透明画布。
        static let visibleHeight = size * (1_623.0 / 2_048.0)
    }

    private static let maximumVisibleTodayRows = 3
    private static let todayRowHeight: CGFloat = 82

    /// 含周 / 天游标：计划推进（训练完成或手动跳过 / 回退）后「今日安排」随之刷新（W7）。
    private var activePlanSignature: String {
        activePlans
            .map { "\($0.id)|\($0.planId)|\($0.isCustom)|\($0.status)|\($0.currentLessonId ?? "")|\($0.currentWeek)|\($0.currentDay)" }
            .sorted()
            .joined(separator: ";")
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            BTBlueprintBackground(style: .training)
            .ignoresSafeArea()

            VStack(spacing: 0) {
                if !typeSize.isAccessibilitySize { pageHeader }
                TrainingReadStatus(isPending: overview == nil,
                                   failed: overviewFailed || readService.preparationFailed,
                                   hasUsableContent: overview != nil) {
                    overviewFailed = false
                    readService.retry()
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: Spacing.sm) {
                            Color.clear
                                .frame(height: 0)
                                .id(TrainingHomeViewModel.scrollTopID)
                                .accessibilityHidden(true)

                            if typeSize.isAccessibilitySize { pageHeader }
                            if viewModel.isLoading {
                                BTDrillListSkeleton()
                                    .transition(.opacity)
                                    .frame(maxWidth: .infinity, minHeight: 300)
                            } else {
                                activePlanContent
                                    .transition(.opacity)
                            }
                        }
                        // Keep the viewport full height. Both clearances start at its bottom edge.
                        .padding(.bottom, max(88, primaryClearance))
                        .frame(minHeight: retainedContentHeight, alignment: .top)
                        .background(TrainingHomeScrollResolver(reference: scrollReference))
                        .animation(BTMotion.easeFast, value: viewModel.isLoading)
                    }
                    .coordinateSpace(name: "trainingHomeScroll")
                    // Keep the header's top gap outside the scrolling content. At
                    // accessibility sizes the header scrolls past the status bar.
                    .padding(.top, typeSize.isAccessibilitySize ? Spacing.xs : 0)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: {
                        viewportBottom = $0
                    }
                    .onChange(of: viewModel.browseScrollTick) { _, _ in
                        let id = viewModel.browseScrollTarget
                        let anchor: UnitPoint =
                            (id == TrainingHomeViewModel.scrollTopID
                             || id == TrainingHomeViewModel.scrollBrowsingID) ? .top : .center
                        proxy.scrollTo(id, anchor: anchor)
                    }
                    .onChange(of: router.trainingPath.count) { oldCount, newCount in
                        if newCount < oldCount { refreshDailyClearanceState() }
                        guard newCount < oldCount, let restore = viewModel.restorePlanID else { return }
                        viewModel.requestBrowseScroll(to: restore)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        }
        .btTrainingPillOverlay(isPresented: !router.isTrainingMinimized, includesTabBar: true) {
            if canStartPrimaryTraining && !viewModel.isLoading && !router.isTrainingMinimized {
                startTrainingCircle
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: {
                        primaryTop = $0
                    }
            }
        }
        .task {
            #if DEBUG && targetEnvironment(simulator)
            // Exercise a genuinely unfinished local load in UI tests. No progress
            // value is injected; the production receipts still decide the value.
            if ProcessInfo.processInfo.arguments.contains("-startup.slowContent") {
                do { try await Task.sleep(for: .seconds(8)) }
                catch { return }
            }
            #endif
            profile.load(from: authState.currentUser)
            installV54ScheduleFixtureIfNeeded()
            _ = try? await TrainingWriteAdmission.perform(in: modelContext.container) {
                guard CurrentOwnerContext.shared.ownerKey == ownerKey else { throw CancellationError() }
                #if DEBUG && targetEnvironment(simulator)
                if usesOvernightFixture {
                    // The fixture starts one day earlier. On returning from the
                    // background the regular scenePhase handler reads the actual date.
                    return try TodayTrainingScheduleService(context: modelContext, now: { readDay })
                        .today(ownerKey: ownerKey, createIfNeeded: false)
                }
                #endif
                return try TodayTrainingScheduleService(context: modelContext)
                    .today(ownerKey: ownerKey, createIfNeeded: false)
            }
            await viewModel.load(context: modelContext, ownerKey: ownerKey)
            await installDailyClearanceHomeFixtureIfNeeded()
            refreshDailyClearanceState()
            guard !Task.isCancelled, CurrentOwnerContext.shared.ownerKey == ownerKey else { return }
            let todayReadSucceeded = refreshTodayRead()
            startupReport(viewModel.progressError == nil && todayReadSucceeded ? .contentLoaded : .failed)
        }
        .task(id: localReadKey) { refreshTodayRead() }
        .task(id: overviewTaskKey) {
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
                overviewScope = requestedScope; overviewLocal = requestedLocal
                overviewMemory = requestedMemory; storedOverview = value; overviewFailed = false
                startupReport(.overviewLoaded)
            } catch is CancellationError { }
            catch TrainingReadCacheFailure.staleRevision { }
            catch { overviewFailed = true; startupReport(.failed) }
        }
        .onChange(of: readService.preparationFailed, initial: true) { _, failed in
            if failed { startupReport(.failed) }
        }
        .onReceive(viewModel.$todaySession) { _ in
            // Published emits before assignment; refresh after the new suggestion
            // is visible. Only the bounded local-day/linked query is read.
            Task { @MainActor in refreshTodayRead() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in readDay = Date() }
        .onReceive(NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange)) { _ in readDay = Date() }
        .onChange(of: scenePhase) { _, phase in
            #if DEBUG && targetEnvironment(simulator)
            // Cold launch can also deliver an active event after the seed has been installed.
            if usesOvernightFixture {
                if phase == .background { overnightDidEnterBackground = true }
                guard overnightDidEnterBackground else { return }
            }
            #endif
            if phase == .active { readDay = Date() }
        }
        .onChange(of: authState.currentUser) { _, user in
            profile.load(from: user)
        }
        .onChange(of: activePlanSignature) { oldValue, _ in
            if !oldValue.isEmpty {
                viewModel.restorePlanID = nil
                viewModel.requestBrowseScroll(to: TrainingHomeViewModel.scrollTopID)
            }
            Task { await viewModel.load(context: modelContext, ownerKey: ownerKey) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .didRequestResumeTraining)) { _ in
            router.resumeMinimizedTraining()
        }
        .onReceive(NotificationCenter.default.publisher(for: .didDismissActiveTraining)) { _ in
            Task { await viewModel.load(context: modelContext, ownerKey: ownerKey) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .didRestoreAccountData)) { note in
            guard note.object as? String == ownerKey else { return }
            Task { await viewModel.load(context: modelContext, ownerKey: ownerKey) }
        }
        .sheet(item: $historySelection) { session in
            NavigationStack {
                TrainingDetailView(sessionId: session.id, ownerKey: ownerKey)
            }
        }
        .sheet(isPresented: $showCourseSelection, onDismiss: {
            let ids = selectedCourseIDs
            selectedCourseIDs = []
            if !ids.isEmpty { startScheduledItems(ids) }
        }) {
            TodayCourseSelectionView(options: unfinishedScheduleItems.map {
                TodayCourseSelectionView.Option(id: $0.id, title: scheduleTitle($0, libraryName: currentLibraryName($0)),
                    drillCount: scheduledDrills(for: $0)?.count ?? 0)
            }) { ids in
                selectedCourseIDs = ids
                showCourseSelection = false
            }
        }
        .btToast($toast)
        .alert(
            language.text(.homeProgressError),
            isPresented: Binding(
                get: { viewModel.progressError != nil },
                set: { if !$0 { viewModel.progressError = nil } }
            )
        ) {
            Button(language.text(.homeOK), role: .cancel) {}
        } message: {
            Text(progressMessage ?? "")
        }
        .confirmationDialog(
            language.text(.homeDeleteTemplate),
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button(language.text(.summaryCancel), role: .cancel) { planToDelete = nil }
            Button(language.text(.historyDelete), role: .destructive) { deleteCustomPlan() }
        } message: {
            Text(language.text(.homeDeleteWarning).replacingOccurrences(of: "{title}", with: planToDelete?.name ?? ""))
        }
    }

    // The legacy view model exposes text, not typed errors. Keep unknown details intact.
    private var progressMessage: String? {
        switch viewModel.progressError {
        case "计划读取失败，请稍后重试": return language.text(.homePlanReadFailed)
        case "计划结构读取失败，无法跳过这一天": return language.text(.homeSkipFailed)
        case "计划结构读取失败，无法回退这一天": return language.text(.homePreviousFailed)
        case "训练记录读取失败，请稍后重试": return language.text(.homeRecordReadFailed)
        default: return viewModel.progressError
        }
    }

    private var hasActivePlan: Bool { PlanProgressService.currentOfficialPlan(in: activePlans) != nil }

    private var readScope: TrainingReadScope {
        .init(ownerKey: ownerKey, now: calendar.startOfDay(for: readDay), calendar: calendar,
              contentVersion: "training-overview-v1")
    }

    private var overviewVisible: Bool { router.selectedTab == .training && router.trainingPath.isEmpty && scenePhase == .active }
    private var overviewTaskKey: String {
        "\(readScope)|\(readService.refreshKey)|\(overviewVisible)"
    }

    private var localReadKey: String {
        "\(readScope)|\(readService.sourceRevision)|\(scheduleSignature)|\(customPlans.map { "\($0.id):\($0.name)" })"
    }

    private var scheduleSignature: String {
        orderedScheduleItems.map {
            "\($0.id)|\($0.state)|\($0.orderIndex)|\($0.trainingSessionId?.uuidString ?? "")|\($0.payloadVersion)|\($0.payloadSnapshot.hashValue)"
        }.joined(separator: ";")
    }

    /// Only today's drill sessions and explicitly linked records enter the UI
    /// context. Week/all-time metrics are read on the background model actor.
    @discardableResult
    private func refreshTodayRead() -> Bool {
        do {
            let trainingSessions = try TrainingTodayRead.sessions(in: modelContext, ownerKey: ownerKey,
                day: readDay, calendar: calendar, scheduleItemIDs: orderedScheduleItems.map(\.id),
                sessionIDs: orderedScheduleItems.compactMap(\.trainingSessionId))
            rebuildTodayProjection(sessions: trainingSessions)
            return true
        } catch {
            // Preserve previously displayed history links, but their absence
            // no longer proves a scheduled block has never been saved.
            sessionLinksKnown = false
            currentNames.removeAll()
            if todayProjectionScope != readScope {
                // The old day's suggestion and record links are no longer actionable.
                todayProjection = .empty
                freeTrainingOrdinals.removeAll()
                savedSources.removeAll()
                scheduleTitles.removeAll()
                scheduleSessions.removeAll()
                todayProjectionScope = nil
            }
            BTToast.flash(language.text(.homeRecordsUnavailable), tone: .error, to: $toast)
            return false
        }
    }

    private func rebuildTodayProjection(sessions trainingSessions: [TrainingSession]) {
        freeTrainingOrdinals = TodayTrainingProjection.freeTrainingOrdinals(
            sessions: trainingSessions, ownerKey: ownerKey, day: readDay, timeZone: calendar.timeZone)
        let projection = TodayTrainingProjection.make(ownerKey: ownerKey, schedules: schedules,
            sessions: trainingSessions, suggestion: viewModel.todaySession, now: readDay, timeZone: calendar.timeZone)
        var titles: [UUID: SourceTitle] = [:]
        var links: [UUID: [TrainingTodaySnapshot.Selection]] = [:]
        for item in orderedScheduleItems {
            let saved = trainingSessions.filter { $0.scheduleItemId == item.id || $0.id == item.trainingSessionId }
            links[item.id] = saved.map { .init(id: $0.id) }
            titles[item.id] = saved.last.flatMap { freeTrainingOrdinals[$0.id] }.map(SourceTitle.freeSession)
                ?? trainingSourceTitle(kind: item.sourceKind, sourceID: item.sourceId, title: item.sourceTitleSnapshot,
                                       payload: item.payloadSnapshot, lessonID: item.lessonId)
        }
        #if DEBUG
        let nameSources = BundleContentReadContext()
        var names: [UUID: CueScheduledDrillNames] = [:]
        for row in projection.queued where links[row.id]?.isEmpty == true {
            names[row.id] = CueScheduledDrillNames(item: row.item, projected: row.drills, content: nameSources)
        }
        currentNames = names
        #endif
        scheduleTitles = titles
        scheduleSessions = links
        sessionLinksKnown = true
        savedSources = Dictionary(uniqueKeysWithValues: projection.history.map { history in
            let source = savedTrainingSource(history.session)
            var doses: [UUID: SavedDose] = [:]
            for entry in history.entries {
                let totals = entry.sets.reduce(into: [String: Int]()) { result, set in
                    result[set.unitLabel, default: 0] += max(0, set.targetBalls)
                }
                doses[entry.id] = SavedDose(sets: entry.sets.count, totals: totals)
            }
            return (history.id, TrainingHomeSource(title: source.title, icon: source.icon, kind: source.kind,
                                                   doses: doses))
        })
        todayProjectionScope = readScope
        todayProjection = TrainingTodaySnapshot(projection)
    }

    private var currentSchedule: TodayTrainingSchedule? {
        let key = TodayTrainingScheduleService.localDayKey(for: readDay, timeZone: calendar.timeZone)
        return TodayTrainingScheduleService.currentSchedule(in: schedules, ownerKey: ownerKey, dayKey: key)
    }

    private var orderedScheduleItems: [TodayScheduleItem] {
        (currentSchedule?.items ?? []).sorted { $0.orderIndex < $1.orderIndex }
    }

    private var unfinishedScheduleItems: [TodayScheduleItem] {
        orderedScheduleItems.filter {
            $0.state == TodayScheduleItemState.pending || $0.state == TodayScheduleItemState.inProgress
        }
    }

    private var endedScheduleItems: [TodayScheduleItem] {
        orderedScheduleItems.filter {
            $0.state != TodayScheduleItemState.pending && $0.state != TodayScheduleItemState.inProgress
        }
    }

    private var nextScheduleItem: TodayScheduleItem? {
        orderedScheduleItems.first {
            $0.state == TodayScheduleItemState.inProgress || $0.state == TodayScheduleItemState.pending
        }
    }

    /// An active official plan is a suggestion source, not an implicit queue item.
    /// Suggestions are added explicitly; the primary action only consumes arranged items.
    private var canStartPrimaryTraining: Bool {
        true
    }

    private var activeOfficialPlan: UserActivePlan? {
        PlanProgressService.currentOfficialPlan(in: activePlans)
    }

    #if DEBUG && targetEnvironment(simulator)
    private var usesOvernightFixture: Bool {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-languagePilot.overnight") && args.contains("-v54.todayState=yesterday")
            && args.contains("-v50.inMemoryStore")
            && modelContext.container.configurations.allSatisfy { $0.isStoredInMemoryOnly }
    }
    #endif

    /// Launch-argument-only fixture used by the v54 UI matrix. Production launches never enter it.
    private func installV54ScheduleFixtureIfNeeded() {
        guard !didInstallV54ScheduleFixture else { return }
        didInstallV54ScheduleFixture = true
        let args = ProcessInfo.processInfo.arguments
        guard let state = args.first(where: { $0.hasPrefix("-v54.todayState=") })?
            .replacingOccurrences(of: "-v54.todayState=", with: "") else { return }
        guard state != "empty" else { return }
        do {
            #if DEBUG && targetEnvironment(simulator)
            if (state == "languageUnreadable" || state == "languageMixedTools"),
               args.contains("-v50.inMemoryStore"),
               modelContext.container.configurations.allSatisfy({ $0.isStoredInMemoryOnly }) {
                let broken = TrainingSession(kind: "twoBallPractice", ownerKey: ownerKey)
                broken.sourcePayloadSnapshot = Data("invalid payload".utf8)
                broken.sourcePayloadVersion = 1
                modelContext.insert(broken)
                if state == "languageMixedTools" {
                    // A note can be identical to the generated Chinese title.
                    // Distinguish the records by duration and keep them on the same civil day.
                    let midnight = Calendar.current.startOfDay(for: broken.date)
                    for (minutes, note) in [(8, ""), (11, "工具使用")] {
                        let session = TrainingSession(kind: "tool", ownerKey: ownerKey)
                        session.date = midnight.addingTimeInterval(TimeInterval(minutes * 60))
                        session.totalDurationMinutes = minutes
                        session.note = note
                        modelContext.insert(session)
                    }
                }
                try modelContext.saveTrainingChanges()
                return
            }
            if state == "languageHistory", args.contains("-v50.inMemoryStore"),
               modelContext.container.configurations.allSatisfy({ $0.isStoredInMemoryOnly }) {
                let session = TrainingSession(ownerKey: ownerKey)
                session.totalDurationMinutes = 8
                modelContext.insert(session)
                // Same token, different current name, then a source no longer in the catalog.
                for (index, id) in ["drill_c026", "drill_retired"].enumerated() {
                    let entry = DrillEntry(drillId: id, drillNameZh: ["旧动作 A", "旧动作 B"][index], orderIndex: index)
                    modelContext.insert(entry)
                    let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 3, formationToken: "manual01",
                                       formationName: ["旧球形 A", "舊球形 B"][index],
                                       unitLabel: args.contains("-languagePilot.mixedUnits") && index == 1 ? "次" : "球")
                    modelContext.insert(set)
                    entry.sets = [set]
                    session.drillEntries.append(entry)
                }
                try modelContext.saveTrainingChanges()
                return
            }
            #endif
            if state == "freeCompleted" || state == "multipleFree" || state == "libraryCompleted" {
                let saved = TrainingSession(ownerKey: ownerKey)
                saved.totalDurationMinutes = 8
                if state == "libraryCompleted" {
                    saved.sourceKind = TodayScheduleSourceKind.libraryDrill
                    saved.sourceId = "drill_c001"
                    saved.sourceTitleSnapshot = "半台直线球"
                }
                modelContext.insert(saved)
                let entry = DrillEntry(drillId: "drill_c001", drillNameZh: "直线球")
                modelContext.insert(entry)
                let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 8)
                modelContext.insert(set)
                entry.sets = [set]
                saved.drillEntries = [entry]
                if state == "multipleFree" {
                    let start = Calendar.current.startOfDay(for: .now)
                    saved.date = start.addingTimeInterval(60)
                    for (offset, made) in [(120.0, 5), (-60.0, 2)] {
                        let another = TrainingSession(ownerKey: ownerKey)
                        another.date = start.addingTimeInterval(offset)
                        modelContext.insert(another)
                        let anotherEntry = DrillEntry(drillId: "drill_c001", drillNameZh: "直线球")
                        modelContext.insert(anotherEntry)
                        let anotherSet = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: made)
                        modelContext.insert(anotherSet)
                        anotherEntry.sets = [anotherSet]
                        another.drillEntries = [anotherEntry]
                    }
                }
                try modelContext.saveTrainingChanges()
                return
            }
            if state == "templateCard" {
                let count = Int(args.first(where: { $0.hasPrefix("-v54.templateCount=") })?
                    .replacingOccurrences(of: "-v54.templateCount=", with: "") ?? "6") ?? 6
                let names = ["半台直线球", "直线推白球", "底袋直线出杆", "中袋直线出杆", "近台小角度进球", "高杆跟进"]
                let template = CustomPlan(name: "测试名字", sessionsPerWeek: 1, ownerKey: ownerKey)
                template.id = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
                modelContext.insert(template)
                for index in 0..<count {
                    let drill = CustomPlanDrill(drillId: "drill_c001", drillNameZh: names[index % names.count],
                                               roundsPerFormation: 1, order: index)
                    modelContext.insert(drill)
                    template.drills.append(drill)
                }
                _ = try TodayTrainingScheduleService(context: modelContext).addTemplate(template)
                for _ in 0..<3 {
                    let session = TrainingSession(ownerKey: ownerKey)
                    modelContext.insert(session)
                    session.sourceKind = TodayScheduleSourceKind.template
                    session.sourceId = template.id.uuidString
                    session.planId = template.id.uuidString
                    for drill in template.drills {
                        let entry = DrillEntry(drillId: drill.drillId, drillNameZh: drill.drillNameZh)
                        modelContext.insert(entry)
                        session.drillEntries.append(entry)
                    }
                }
                try modelContext.saveTrainingChanges()
                return
            }
            var pilotID: String? = args.contains("-languagePilot.lesson") ? "plan_beginner.stage03.lesson01" : nil
            #if DEBUG && targetEnvironment(simulator)
            if state == "suggestion", args.contains("-languagePilot.multiLayout"),
               args.contains("-v50.inMemoryStore"),
               modelContext.container.configurations.allSatisfy({ $0.isStoredInMemoryOnly }) {
                pilotID = "plan_beginner.stage02.lesson01"
            }
            #endif
            guard let plan = PlanContentService.decodePlanFromBundle(id: "plan_beginner"),
                  let lesson = plan.lessons.first(where: {
                      pilotID == nil || $0.id == pilotID
                  }) else { return }
            let active = UserActivePlan(planId: plan.id, ownerKey: ownerKey)
            active.currentLessonId = lesson.id
            modelContext.insert(active)
            if state == "planStatuses" {
                for (id, status) in [("plan_accuracy", "paused"), ("plan_force", "completed")] {
                    guard let content = PlanContentService.decodePlanFromBundle(id: id) else {
                        throw ScheduledTrainingBlock.DecodeError.invalidPayload
                    }
                    let saved = UserActivePlan(planId: id, ownerKey: ownerKey)
                    saved.status = status
                    saved.currentLessonId = content.lessons.dropFirst().first?.id ?? content.lessons.first?.id
                    modelContext.insert(saved)
                }
                try modelContext.saveTrainingChanges()
                return
            }
            if state == "suggestion" {
                try modelContext.saveTrainingChanges()
                return
            }
            let fixtureDate = state == "yesterday"
                ? Calendar.current.date(byAdding: .day, value: -1, to: .now) ?? .now
                : .now
            #if DEBUG && targetEnvironment(simulator)
            if usesOvernightFixture { readDay = fixtureDate }
            #endif
            let service = TodayTrainingScheduleService(
                context: modelContext, now: { fixtureDate }, timeZone: .current
            )
            var results: [TodayTrainingScheduleService.AddResult] = []
            if state != "suggestionTemplate" && state != "templateOnly" {
                results += try service.addOfficialLessons(
                    plan: plan, lessonIDs: [lesson.id], activePlan: active
                )
            }
            if state != "single" {
                let personalName = ProcessInfo.processInfo.arguments.contains("-languagePilot.personalTemplate")
                    ? "Cue Lab ②" : "赛前热身"
                let template = CustomPlan(name: personalName, sessionsPerWeek: 1, ownerKey: ownerKey)
                modelContext.insert(template)
                let templateDrill = CustomPlanDrill(
                    drillId: "drill_c001", drillNameZh: "直线球", roundsPerFormation: 1, order: 0
                )
                modelContext.insert(templateDrill)
                template.drills = [templateDrill]
                if state != "templateOnly" { results.append(try service.addTemplate(template)) }
                if state != "suggestionTemplate" && state != "templateOnly" {
                    results.append(try service.addLibraryDrill(
                        id: "drill_c053", title: "中袋角度球", ownerKey: ownerKey
                    ))
                }
            }
            let items = results.map { result in
                switch result {
                case .added(let item), .alreadyPresent(let item): return item
                }
            }
            for (index, item) in items.enumerated() {
                if state == "completed" || (state == "oneRemaining" && index != 1) || ((state == "partial" || state == "suggestionAfterCompleted") && index == 0) {
                    let block = try ScheduledTrainingBlock(item: item)
                    let saved = TrainingSession(ownerKey: ownerKey)
                    saved.date = fixtureDate
                    saved.totalDurationMinutes = 8
                    saved.scheduleItemId = item.id
                    saved.planId = block.planID
                    saved.lessonId = block.lessonID
                    saved.sourceKind = block.sourceKind
                    saved.sourceId = block.sourceID
                    saved.sourceParentId = block.sourceParentID
                    saved.sourceTitleSnapshot = block.sourceTitle
                    saved.sourceSubtitleSnapshot = block.sourceSubtitle
                    saved.sourcePayloadVersion = block.payloadVersion
                    saved.sourcePayloadSnapshot = block.payloadSnapshot
                    saved.setProgress(role: block.progressRole, effect: nil)
                    modelContext.insert(saved)
                    saved.drillEntries = block.drills.enumerated().map { order, drill in
                        let entry = DrillEntry(drillId: drill.drillID, drillNameZh: drill.name, orderIndex: order)
                        modelContext.insert(entry)
                        let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 8)
                        modelContext.insert(set)
                        entry.sets = [set]
                        return entry
                    }
                    item.trainingSessionId = saved.id
                    item.state = TodayScheduleItemState.completed
                    item.completedAt = fixtureDate
                } else if (state == "partial" || state == "oneRemaining") && index == 1 {
                    item.state = TodayScheduleItemState.inProgress
                    item.startedAt = fixtureDate
                }
            }
            if state == "suggestionAfterCompleted" {
                active.currentLessonId = plan.lessons[1].id
            }
            if state == "unifiedHistory" {
                for item in items {
                    let block = try ScheduledTrainingBlock(item: item)
                    let saved = TrainingSession(ownerKey: ownerKey)
                    saved.planId = block.planID
                    saved.lessonId = block.lessonID
                    saved.sourceKind = block.sourceKind
                    saved.sourceId = block.sourceID
                    saved.sourceParentId = block.sourceParentID
                    saved.sourceTitleSnapshot = block.sourceTitle
                    saved.sourceSubtitleSnapshot = block.sourceSubtitle
                    saved.sourcePayloadVersion = block.payloadVersion
                    saved.sourcePayloadSnapshot = block.payloadSnapshot
                    modelContext.insert(saved)
                    let entry = DrillEntry(drillId: block.drills[0].drillID,
                                           drillNameZh: block.drills[0].name)
                    modelContext.insert(entry)
                    let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 8)
                    modelContext.insert(set)
                    entry.sets = [set]
                    saved.drillEntries = [entry]
                }
            }
            try modelContext.saveTrainingChanges()
        } catch {
            assertionFailure("v54/v57 schedule fixture failed: \(error)")
            BTToast.present("测试数据创建失败", tone: .error) { toast = $0 }
        }
    }

    // MARK: - Page Header

    // A plan may only supply a suggestion. The queue determines whether a session has started.
    private var todayStateLabel: CueLanguage.Key {
        if unfinishedScheduleItems.contains(where: { $0.state == TodayScheduleItemState.inProgress }) {
            return .homeActive
        }
        if !unfinishedScheduleItems.isEmpty { return .homePlanned }
        if todayProjection.allActionsCompleted { return .homeDone }
        if todayProjection.allArrangedTrainingEnded { return .homeEnded }
        return .homePending
    }

    /// Reference layout: a compact coaching line fills the formerly empty top-left area.
    private var pageHeader: some View {
        let large = typeSize.isAccessibilitySize
        let layout = large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.md))
        return layout {
            HStack(alignment: large ? .center : .bottom, spacing: Spacing.sm) {
                BTBrandLogo(size: HeaderLogoMetrics.size, style: .markOnly)
                    .frame(width: HeaderLogoMetrics.size, height: HeaderLogoMetrics.size)
                    .alignmentGuide(.bottom) { _ in HeaderLogoMetrics.visibleHeight }
                    .accessibilityHidden(true)
                if large {
                    Spacer()
                    headerActions
                } else {
                    coachingLine
                }
            }
            if large {
                coachingLine
            } else {
                Spacer(minLength: Spacing.xs)
                headerActions
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, large ? 0 : Spacing.xs)
        .padding(.bottom, Spacing.xs)
    }

    private var coachingLine: some View {
        Text(language.text(.homeSlogan))
            .font(typeSize.isAccessibilitySize ? .footnote.weight(.medium) : .subheadline.weight(.medium))
            .foregroundStyle(.btPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityIdentifier("trainingHome.slogan")
            .accessibilityLabel(language.text(todayStateLabel))
            .accessibilityValue(language.text(.homeSlogan))
    }

    private var headerActions: some View {
        HStack(spacing: Spacing.md) {
            BTCompactMenu {
                BTCompactMenuAction { router.trainingPath.append(TrainingRoute.notes) } label: {
                    Label(language.text(.trainingNotes), systemImage: "book.closed")
                }
                BTCompactMenuAction { showManualTraining = true } label: {
                    Label(language.text(.historyManual), systemImage: "square.and.pencil")
                }
                Divider()
                BTCompactMenuAction { router.trainingPath.append(TrainingRoute.reminder) } label: {
                    Label(language.text(.homeReminder), systemImage: "bell")
                }
                BTCompactMenuAction { router.trainingPath.append(TrainingRoute.help) } label: {
                    Label(language.text(.homeHelp), systemImage: "questionmark.circle")
                }
            } label: {
                Image(systemName: BTIcon.menu)
                    .font(.btBody)
                    .foregroundStyle(.btTextSecondary)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(BTPressableStyle.row)
            .accessibilityIdentifier("trainingHome.moreMenu")
            .accessibilityLabel(language.text(.more))
            .sheet(isPresented: $showManualTraining) {
                NavigationStack {
                    ManualTrainingView(ownerKey: ownerKey, presentsAsSheet: true) {
                        BTToast.present(language.text(.homeManualSaved)) { toast = $0 }
                    }
                }
            }
        }
    }

    // MARK: - Active Plan Content

    private var activePlanContent: some View {
        VStack(spacing: Spacing.xl) {
            weeklyTrainingSection
            if !todayProjection.queued.isEmpty || todayProjection.suggestion != nil || !todayProjection.history.isEmpty {
                scheduledBlocksSection
            } else {
                if latestPriorUnfinished != nil { unfinishedCarryBanner }
                quickStartBanner
            }
            if let message = progressMessage {
                Text(message).font(.btFootnote).foregroundStyle(.btDestructive)
                    .padding(.horizontal, Spacing.lg)
            }

            planBrowsingSection
        }
        .padding(.bottom, Spacing.md)
    }

    // MARK: - Weekly / Today Training

    private var scheduledBlocksSection: some View {
        VStack(spacing: 0) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top) {
                    scheduleHeading.fixedSize()
                    Spacer(minLength: Spacing.sm)
                    todaySummary(alignment: .trailing).fixedSize()
                }
                VStack(alignment: .leading, spacing: Spacing.xs) {
                    scheduleHeading
                    todaySummary(alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(Spacing.md)

            if let archived = latestPriorUnfinished {
                Button {
                    carryForward(from: archived.id)
                } label: {
                    let count = carryForwardCandidates(archived).count
                    carryLabel(archived, count: count)
                    .frame(minHeight: 44)
                    .font(.btCaption)
                    .foregroundStyle(.btPrimary)
                    .padding(.horizontal, Spacing.md)
                    .padding(.bottom, Spacing.sm)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trainingHome.carryYesterday")
            }

            Divider().padding(.horizontal, Spacing.md)

            ForEach(Array(unfinishedScheduleItems.enumerated()), id: \.element.id) { index, item in
                scheduleItemRow(item, index: index)
                if index < unfinishedScheduleItems.count - 1 {
                    Divider().padding(.leading, 58)
                }
            }
            if let suggestion = todayProjection.suggestion {
                if !unfinishedScheduleItems.isEmpty { Divider().padding(.horizontal, Spacing.md) }
                suggestedLessonRow(suggestion)
            }
            ForEach(Array(endedScheduleItems.enumerated()), id: \.element.id) { index, item in
                if index > 0 || !unfinishedScheduleItems.isEmpty || todayProjection.suggestion != nil {
                    Divider().padding(.leading, 58)
                }
                scheduleItemRow(item, index: index)
            }
            ForEach(Array(todayProjection.history.enumerated()), id: \.element.id) { index, history in
                if index > 0 || !orderedScheduleItems.isEmpty || todayProjection.suggestion != nil {
                    Divider().padding(.leading, 58)
                }
                savedTrainingRows(history)
            }

        }
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
        .overlay { RoundedRectangle(cornerRadius: BTRadius.lg).stroke(Color.btSeparator, lineWidth: colorScheme == .dark ? 0.5 : 0) }
        .padding(.horizontal, Spacing.lg)
    }

    private func carryLabel(_ schedule: TodayTrainingSchedule, count: Int?) -> some View {
        // The latest archived schedule may be older than yesterday.
        let yesterday = calendar.date(byAdding: .day, value: -1, to: readDay).map {
            TodayTrainingScheduleService.localDayKey(for: $0, timeZone: calendar.timeZone)
        }
        let previousDay = schedule.localDayKey == yesterday
        let message: String
        if let count {
            let key: CueLanguage.Key = previousDay
                ? (count == 1 ? .homeCarryOne : .homeCarryOther)
                : (count == 1 ? .homeEarlierOne : .homeEarlierOther)
            message = language.countText(key, count)
        } else {
            message = language.text(previousDay ? .homeCarry : .homeEarlierCarry)
        }
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
            : AnyLayout(HStackLayout(spacing: Spacing.sm))
        return layout {
            Text(message).fixedSize(horizontal: false, vertical: true)
            if !stacked { Spacer(minLength: 0) }
            HStack(spacing: Spacing.xs) {
                Text(language.text(.homeAddToday)).fontWeight(.semibold)
                if count == nil { Image(systemName: "chevron.right").accessibilityHidden(true) }
            }
            .fixedSize(horizontal: !stacked, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .multilineTextAlignment(.leading)
        .contentShape(Rectangle())
    }

    private var unfinishedCarryBanner: some View {
        Group {
            if let archived = latestPriorUnfinished {
                Button { carryForward(from: archived.id) } label: {
                    carryLabel(archived, count: nil)
                    .font(.btSubheadline)
                    .foregroundStyle(.btPrimary)
                    .padding(Spacing.md)
                    .background(.btBGSecondary, in: RoundedRectangle(cornerRadius: BTRadius.md))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("trainingHome.carryYesterday")
                .padding(.horizontal, Spacing.lg)
            }
        }
    }

    private var scheduleHeading: some View {
        Text(language.text(.homeTodaySchedule))
            .font(.system(size: titleSize, weight: .semibold)).foregroundStyle(.btText)
            .accessibilityIdentifier("trainingHome.todaySchedule")
    }

    private func todaySummary(alignment: HorizontalAlignment) -> some View {
        let projection = todayProjection
        return VStack(alignment: alignment, spacing: Spacing.xs) {
            if projection.allActionsCompleted {
                Text(language.text(.homeAllDone))
                    .font(.subheadline.weight(.semibold)).foregroundStyle(.btSuccess)
            } else {
                if projection.totalCount > 0 {
                    Text(language.homeCompleted(projection.completedCount, total: projection.totalCount))
                        .font(.subheadline.weight(.semibold)).foregroundStyle(.btPrimary).monospacedDigit()
                    if projection.allArrangedTrainingEnded {
                        Text(language.text(.homeEnded))
                    }
                } else if projection.suggestion != nil {
                    Text(language.text(.homeSuggested))
                }
                if projection.estimatedMinutes > 0 {
                    Text(language.countText(.homeEstimate, projection.estimatedMinutes))
                }
                if projection.recordedMinutes > 0 {
                    Text(language.countText(.homeRecorded, projection.recordedMinutes))
                }
                if projection.hasUnavailableContent {
                    Text(language.text(.homeUnavailable)).foregroundStyle(.btWarning)
                }
            }
        }
        .font(.caption).foregroundStyle(.btTextSecondary)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("trainingHome.todaySummary")
    }

    private func suggestedLessonRow(_ session: TodaySessionInfo) -> some View {
        let expanded = suggestionExpanded
        let plan = CuePlanText.resolve(planID: session.planId, language: language)
        let planName = plan.text("nameZh", fallback: session.planNameZh)
        let lesson = language.countText(.homeLesson, session.dayNumber)
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            Button {
                withAnimation(BTMotion.easeFast) { suggestionExpanded.toggle() }
            } label: {
                HStack(alignment: .top, spacing: Spacing.md) {
                    Image(systemName: "book.closed").foregroundStyle(.btPrimary).frame(width: 30)
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(planName + " · " + lesson)
                            .font(.callout.weight(.medium)).foregroundStyle(.btText)
                        Text(language.text(.homeRecommendation))
                            .font(.caption).foregroundStyle(.btTextSecondary)
                        Text(language.drillCount(session.drills.count) + " · " + language.countText(.homeEstimate, session.totalMinutes))
                            .font(.caption).foregroundStyle(.btTextSecondary)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: expanded ? "chevron.up" : "chevron.down")
                        .font(.caption).foregroundStyle(.btTextTertiary)
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(language.text(expanded ? .scheduleExpanded : .scheduleCollapsed))
            .accessibilityIdentifier("trainingHome.suggestion")
            if expanded {
                ForEach(session.drills) { drill in
                    let name = plan.drillName(id: drill.drillId, original: drill.nameZh, language: language)
                    let dose = drill.suggestionVolume(lessonID: session.lessonID, plan: plan, language: language)
                    trainingDrillRow(
                        type: officialPhase(drill.phaseType, title: drill.phaseZh), name: name, dose: dose,
                        completed: drill.isCompleted, drillID: drill.drillId
                    )
                    .padding(.leading, stacked ? 0 : 42)
                }
                HStack {
                    Spacer()
                    Button(language.text(.homeAddLesson)) { arrangeCurrentLesson() }
                        .buttonStyle(BTButtonStyle.text)
                        .accessibilityIdentifier("trainingHome.suggestion.start")
                }
            }
        }
        .padding(Spacing.md)
    }

    private func savedTrainingRows(_ history: TrainingTodaySnapshot.Saved) -> some View {
        let expanded = expandedScheduleItemIDs.contains(history.id)
        let source = savedSources[history.id]
        let title = source?.title.display(language) ?? language.text(.historyRecord)
        return VStack(spacing: 0) {
            Button {
                withAnimation(BTMotion.easeInOutFast) {
                    toggleScheduleItem(history.id)
                }
            } label: {
                trainingDisclosureHeader(title: title, icon: source?.icon ?? "list.bullet",
                                         state: TodayScheduleItemState.completed, isExpanded: expanded)
            }
            .buttonStyle(.plain)
            .accessibilityLabel([title, language.text(.scheduleCompleted)].joined(separator: listSeparator))
            .accessibilityValue(language.text(expanded ? .scheduleExpanded : .scheduleCollapsed))
            .accessibilityHint(language.text(expanded ? .homeSavedCollapse : .homeSavedExpand))
            .accessibilityIdentifier("trainingHome.savedTraining.\(history.id)")
            if expanded {
                VStack(alignment: .leading, spacing: Spacing.sm) {
                    Divider()
                    ForEach(history.entries) { entry in
                        trainingDrillRow(
                            type: trainingDetailType(kind: source?.kind ?? ""),
                            name: CueRecordText.display(entry.drillNameZh, id: entry.drillId, language: language),
                            dose: savedDose(source?.doses[entry.id], original: entry.dose),
                            completed: true, drillID: entry.drillId
                        )
                    }
                    HStack {
                        Spacer()
                        Button(language.text(.homeViewRecord)) { historySelection = .init(id: history.id) }
                            .buttonStyle(BTButtonStyle.text)
                            .accessibilityIdentifier("trainingHome.savedTraining.\(history.id).detail")
                    }
                }
                .padding(.leading, stacked ? Spacing.md : 58)
                .padding(.trailing, Spacing.md)
                .padding(.bottom, Spacing.sm)
            }
        }
    }

    private func scheduleItemRow(_ item: TodayScheduleItem, index: Int) -> some View {
        let isExpanded = expandedScheduleItemIDs.contains(item.id)
        let libraryName = currentLibraryName(item)
        let title = scheduleTitle(item, libraryName: libraryName)

        // Put the menu beside the icon row, leaving the full line for a large course title.
        let header = typeSize.isAccessibilitySize
            ? AnyLayout(ZStackLayout(alignment: .topTrailing))
            : AnyLayout(HStackLayout(spacing: 0))
        return VStack(spacing: 0) {
            header {
                Button {
                    withAnimation(BTMotion.easeInOutFast) {
                        toggleScheduleItem(item.id)
                    }
                } label: {
                    trainingDisclosureHeader(title: title, icon: scheduleIcon(item),
                                             state: item.state, isExpanded: isExpanded)
                }
                .buttonStyle(.plain)
                .accessibilityLabel([title, scheduleStateTitle(item)].joined(separator: listSeparator))
                .accessibilityValue(language.text(isExpanded ? .scheduleExpanded : .scheduleCollapsed))
                .accessibilityHint(language.text(isExpanded ? .scheduleCollapseHint : .scheduleExpandHint))
                .accessibilityIdentifier("trainingHome.scheduleItem.\(item.sourceId)")

                if item.state == TodayScheduleItemState.pending {
                    scheduleItemMenu(item, index: index, title: title)
                }
            }
            if isExpanded {
                scheduleItemDetails(item)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func toggleScheduleItem(_ id: UUID) {
        if !expandedScheduleItemIDs.insert(id).inserted {
            expandedScheduleItemIDs.remove(id)
        }
    }

    private func trainingDetailType(kind: String) -> String {
        switch kind {
        case TodayScheduleSourceKind.template: return language.text(.homeTemplate)
        case TodayScheduleSourceKind.officialLesson: return language.text(.focused)
        default: return language.text(.homeFreeShort)
        }
    }

    private func trainingDrillRow(
        type: String, name: String, dose: String, completed: Bool, drillID: String
    ) -> some View {
        NavigationLink(value: TrainingRoute.drillDetail(drillId: drillID)) {
            let details = stacked
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
                : AnyLayout(HStackLayout(spacing: Spacing.sm))
            details {
                HStack(spacing: Spacing.sm) {
                    if completed {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.btSuccess)
                    }
                    Text(type)
                        .font(.caption)
                        .foregroundStyle(.btPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minWidth: stacked ? nil : 52, alignment: .trailing)
                        .layoutPriority(1)
                    BTBakedDrillTable(drillId: drillID)
                        .frame(width: 64, height: 32)
                        .clipShape(RoundedRectangle(cornerRadius: BTRadius.xxs))
                        .accessibilityHidden(true)
                }
                HStack(spacing: Spacing.xs) {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(name).font(.subheadline.weight(.medium)).foregroundStyle(.btText)
                        Text(dose).font(.footnote).foregroundStyle(.btTextSecondary)
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.btCaption2)
                        .foregroundStyle(.btTextTertiary)
                }
            }
            .multilineTextAlignment(.leading)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("trainingHome.drillDetail.\(drillID)")
        .accessibilityLabel(([type, name, dose] + (completed ? [language.text(.scheduleCompleted)] : []))
            .joined(separator: listSeparator))
        .accessibilityHint(language.text(.homeDrillHint))
    }

    @ViewBuilder
    private func trainingDisclosureHeader(
        title: String, icon: String, state: String, isExpanded: Bool
    ) -> some View {
        if typeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack(spacing: Spacing.sm) {
                    Image(systemName: icon).foregroundStyle(.btPrimary)
                    Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                        .foregroundStyle(.btTextSecondary)
                    Spacer(minLength: 0)
                }
                .font(.btTitle2)
                .frame(height: 44)
                .padding(.trailing, 44)
                .accessibilityHidden(true)

                if let split = title.range(of: " · ", options: .backwards) {
                    Text(String(title[..<split.lowerBound]))
                        .font(.caption)
                        .foregroundStyle(.btTextSecondary)
                    Text(String(title[split.upperBound...]))
                        .font(.callout.weight(.medium))
                } else {
                    Text(title).font(.callout.weight(.medium))
                }
                if state == TodayScheduleItemState.completed {
                    Label(language.text(.scheduleCompleted), systemImage: "checkmark.circle.fill")
                        .font(.caption).foregroundStyle(.btSuccess)
                } else if state == TodayScheduleItemState.inProgress {
                    Text(language.text(.scheduleRunning)).font(.footnote.weight(.semibold)).foregroundStyle(.btPrimary)
                } else if state == TodayScheduleItemState.abandoned {
                    Text(language.text(.scheduleEnded)).font(.footnote).foregroundStyle(.btTextSecondary)
                }
            }
            .foregroundStyle(.btText)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Spacing.md)
            .padding(.bottom, Spacing.sm)
            .contentShape(Rectangle())
        } else {
            standardDisclosureHeader(title: title, icon: icon, state: state, isExpanded: isExpanded)
        }
    }

    private func standardDisclosureHeader(
        title: String, icon: String, state: String, isExpanded: Bool
    ) -> some View {
        HStack(spacing: Spacing.md) {
            Image(systemName: icon)
                .font(.btHeadline)
                .foregroundStyle(state == TodayScheduleItemState.completed ? Color.btSuccess : Color.btPrimary)
                .frame(width: 30)
            let content = stacked
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.xs))
                : AnyLayout(HStackLayout(spacing: Spacing.sm))
            content {
                scheduleDisclosureTitle(title)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.btText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if state == TodayScheduleItemState.completed {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.btSuccess)
                } else if state == TodayScheduleItemState.inProgress {
                    Text(language.text(.scheduleRunning)).font(.footnote.weight(.semibold)).foregroundStyle(.btPrimary)
                        .fixedSize(horizontal: !stacked, vertical: true)
                } else if state == TodayScheduleItemState.abandoned {
                    Text(language.text(.scheduleEnded)).font(.footnote).foregroundStyle(.btTextSecondary)
                        .fixedSize(horizontal: !stacked, vertical: true)
                }
            }
            Image(systemName: "chevron.down")
                .font(.btCaption2.weight(.semibold))
                .foregroundStyle(.btTextTertiary)
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
                .accessibilityHidden(true)
        }
        .frame(minHeight: 44)
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.xs)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func scheduleDisclosureTitle(_ title: String) -> some View {
        if language != .english, !stacked, let separator = title.range(of: " · ", options: .backwards),
           title[..<separator.lowerBound].count <= 4 {
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                // Measure four Chinese characters in the actual inherited font,
                // so the shared separator position also follows Dynamic Type.
                Text("训练计划")
                    .hidden()
                    .overlay(alignment: .leading) {
                        Text(String(title[..<separator.lowerBound]))
                    }
                Text(String(title[separator.lowerBound...]))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(title)
        } else {
            Text(title)
        }
    }

    private func verifiedNames(_ item: TodayScheduleItem) -> CueScheduledDrillNames? {
        guard sessionLinksKnown,
              CueScheduledDrillNames.allowsCurrentNames(item, hasLinkedSession: scheduleSessions[item.id]?.isEmpty != true)
        else { return nil }
        return currentNames[item.id]
    }

    private func currentLibraryName(_ item: TodayScheduleItem) -> String? {
        guard item.sourceKind == TodayScheduleSourceKind.libraryDrill else { return nil }
        return verifiedNames(item)?.name(at: 0, language: language)
    }

    private func scheduleTitle(_ item: TodayScheduleItem, libraryName: String?) -> String {
        if let libraryName { return SourceTitle.named(libraryName, template: false).display(language) }
        let original = scheduleTitles[item.id]?.display(language) ?? item.sourceTitleSnapshot
        guard language != .simplified, let names = verifiedNames(item),
              names.planID != nil, let lesson = item.lessonId else { return original }
        let text = names.planText(language: language)
        let name = text.text("nameZh", fallback: "")
        guard !name.isEmpty else { return original }
        let title = text.text(lesson + "/title", fallback: "")
        return title.isEmpty ? original : name + " · " + title
    }

    private func savedTrainingSource(_ session: TrainingSession) -> (title: SourceTitle, icon: String, kind: String) {
        let template = customPlans.first { $0.id.uuidString == session.planId }
        let kind = session.sourceKind ?? (template != nil ? TodayScheduleSourceKind.template
            : (session.planId != nil ? TodayScheduleSourceKind.officialLesson : TodayScheduleSourceKind.libraryDrill))
        let title = freeTrainingOrdinals[session.id].map(SourceTitle.freeSession)
            ?? trainingSourceTitle(kind: kind, sourceID: session.sourceId, title: session.sourceTitleSnapshot,
                                        payload: session.sourcePayloadSnapshot,
                                        lessonID: session.lessonId)
        let icon = kind == TodayScheduleSourceKind.officialLesson ? "book.closed"
            : (kind == TodayScheduleSourceKind.template ? "list.bullet.clipboard" : "circle.grid.cross")
        return (title, icon, kind)
    }

    private func trainingSourceTitle(
        kind: String, sourceID: String?, title: String?, payload: Data?, lessonID: String?
    ) -> SourceTitle {
        if kind == TodayScheduleSourceKind.officialLesson {
            if let payload {
                do {
                    let lesson = try JSONDecoder().decode(ScheduledLessonPayload.self, from: payload)
                    return .official(planID: lesson.planID, title: lesson.planTitle, order: lesson.lesson.order)
                } catch {
                    print("[TrainingHome] Cannot decode lesson title (\(lessonID ?? "unknown")): \(error)")
                }
            }
            // With no usable snapshot, a live plan could supply a different name or order.
            return .official(planID: lessonID ?? sourceID, title: title, order: nil)
        }
        let name = title.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        return .named(name, template: kind == TodayScheduleSourceKind.template,
                      drillID: kind == TodayScheduleSourceKind.libraryDrill ? sourceID : nil)
    }

    private func savedDose(_ dose: SavedDose?, original: String) -> String {
        guard language != .simplified, let dose else { return original }
        let counts = dose.totals.keys.sorted().map { unit in
            doseCount(dose.totals[unit, default: 0], unit: unit)
        }
        return ([language.sets(dose.sets)] + counts).joined(separator: " · ")
    }

    private func doseCount(_ count: Int, unit: String) -> String {
        switch unit {
        case "球": return language.shots(count)
        case "次": return language.countText(count == 1 ? .homeAttemptOne : .homeAttemptMany, count)
        case "局": return language.countText(count == 1 ? .homeRackOne : .homeRackMany, count)
        default: return String(count) + unit
        }
    }

    private func scheduleItemMenu(_ item: TodayScheduleItem, index: Int, title: String) -> some View {
        BTCompactMenu {
            BTCompactMenuAction(language.text(.homeMoveUp), systemImage: "arrow.up") { moveScheduleItem(item, offset: -1) }
                .disabled(index == 0)
            BTCompactMenuAction(language.text(.homeMoveDown), systemImage: "arrow.down") { moveScheduleItem(item, offset: 1) }
                .disabled(index == unfinishedScheduleItems.count - 1)
            BTCompactMenuAction(language.text(.historyDelete), systemImage: "trash", role: .destructive) { removeScheduleItem(item) }
        } label: {
            Image(systemName: "ellipsis.circle")
                .foregroundStyle(.btTextTertiary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(language.text(.homeManage).replacingOccurrences(of: "{title}", with: title))
        .accessibilityIdentifier("trainingHome.scheduleItem.\(item.sourceId).manage")
    }

    @ViewBuilder
    private func scheduleItemDetails(_ item: TodayScheduleItem) -> some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            Divider()

            let names = verifiedNames(item)
            if names?.planText(language: language).isFallback == true {
                Text(language.text(.planFallback)).font(.btFootnote)
            }
            if let projected = todayProjection.queued.first(where: { $0.id == item.id }),
               !projected.drills.isEmpty {
                VStack(spacing: Spacing.sm) {
                    ForEach(Array(projected.drills.enumerated()), id: \.offset) { index, drill in
                        trainingDrillRow(
                            type: schedulePhase(for: drill, kind: item.sourceKind),
                            name: names?.name(at: index, language: language)
                                ?? CueRecordText.display(drill.name, id: drill.drillID, language: language),
                            dose: scheduleDose(for: drill),
                            completed: projected.completedDrills[index], drillID: drill.drillID
                        )
                    }
                }
            } else if item.state != TodayScheduleItemState.completed {
                Text(language.text(.homeMissing))
                    .font(.btFootnote)
                    .foregroundStyle(.btTextSecondary)
            }

            if item.state != TodayScheduleItemState.completed,
               let reason = todayProjection.queued.first(where: { $0.id == item.id })?.unavailableReason {
                Text(reason == "训练内容暂时无法读取，请重新加入" ? language.text(.homeReaddTraining) : reason).font(.btFootnote).foregroundStyle(.btWarning)
            }

            ForEach(scheduleSessions[item.id, default: []]) { session in
                HStack {
                    Spacer()
                    Button(language.text(.homeViewRecord)) { historySelection = session }
                        .buttonStyle(BTButtonStyle.text)
                        .accessibilityIdentifier("trainingHome.scheduleItem.\(item.sourceId).detail")
                }
            }

            if (item.state == TodayScheduleItemState.pending || item.state == TodayScheduleItemState.inProgress)
                && todayProjection.queued.first(where: { $0.id == item.id })?.unavailableReason == nil {
                HStack {
                    Spacer()
                    let actionTitle = item.state == TodayScheduleItemState.inProgress
                        ? language.text(.continueTraining) : language.text(.startTraining)
                    Button {
                        startScheduledItem(item)
                    } label: {
                        Text(actionTitle)
                            .font(.callout).fixedSize(horizontal: false, vertical: true)
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(BTButtonStyle.text)
                    .accessibilityLabel(actionTitle)
                    .accessibilityIdentifier("trainingHome.scheduleItem.\(item.sourceId).start")
                }
            }
        }
        .padding(.leading, stacked ? Spacing.md : 58)
        .padding(.trailing, Spacing.md)
        .padding(.bottom, Spacing.sm)
    }

    private func scheduledDrills(for item: TodayScheduleItem) -> [ScheduledDrillSnapshot]? {
        todayProjection.queued.first { $0.id == item.id }?.drills
    }

    private func officialPhase(_ type: String, title: String) -> String {
        switch (type, title) {
        case ("warmup", "热身"): return language.text(.warmup)
        case ("focused", "专项训练"): return language.text(.focused)
        default: return language.openingPhaseLabel(type, title: title) ?? title
        }
    }

    private func schedulePhase(for drill: ScheduledDrillSnapshot, kind: String) -> String {
        if kind == TodayScheduleSourceKind.officialLesson {
            return officialPhase(drill.phaseType, title: drill.phaseTitle)
        }
        return trainingDetailType(kind: kind)
    }

    private func scheduleDose(for drill: ScheduledDrillSnapshot) -> String {
        guard !drill.sets.isEmpty else { return language.text(.homeScheduled) }
        let unit = DrillUnitLabel.label(category: drill.category, subcategory: drill.subcategory)
        let total = drill.sets.reduce(0) { $0 + max($1.targetBalls, 0) }
        if language != .simplified {
            return "\(language.sets(drill.sets.count)) · \(doseCount(total, unit: unit))"
        }
        return "\(drill.sets.count)组 · \(total)\(unit)"
    }

    private func scheduleIcon(_ item: TodayScheduleItem) -> String {
        switch item.sourceKind {
        case TodayScheduleSourceKind.officialLesson: return "book.closed"
        case TodayScheduleSourceKind.template: return "list.bullet.clipboard"
        default: return "circle.grid.cross"
        }
    }

    private func scheduleStateTitle(_ item: TodayScheduleItem) -> String {
        switch item.state {
        case TodayScheduleItemState.inProgress: return language.text(.scheduleRunning)
        case TodayScheduleItemState.completed:
            if let row = todayProjection.queued.first(where: { $0.id == item.id }),
               row.completedCount < row.totalCount { return language.text(.scheduleEnded) }
            return language.text(.scheduleCompleted)
        case TodayScheduleItemState.abandoned: return language.text(.scheduleAbandoned)
        default: return language.text(.schedulePending)
        }
    }

    private var latestPriorUnfinished: TodayTrainingSchedule? {
        let dayKey = TodayTrainingScheduleService.localDayKey(for: readDay, timeZone: calendar.timeZone)
        guard let latest = TodayTrainingScheduleService.latestPriorUnfinished(
            in: schedules, ownerKey: ownerKey, before: dayKey
        ), !carryForwardCandidates(latest).isEmpty else { return nil }
        return latest
    }

    private func carryForwardCandidates(_ schedule: TodayTrainingSchedule) -> [TodayScheduleItem] {
        TodayTrainingScheduleService.carryForwardCandidates(
            from: schedule, todayItems: orderedScheduleItems,
            activePlanID: activeOfficialPlan?.planId)
    }

    private func startScheduledItem(_ item: TodayScheduleItem) {
        startScheduledItems([item.id])
    }

    private func startScheduledItems(_ ids: [UUID]) {
        // The expanded lesson row remains accessible while the floating timer is visible.
        // Rejoin its live session before taking write admission or changing the schedule.
        if let session = router.minimizedTrainingVM {
            let running = session.mode.scheduledBlocks.map(\.scheduleItemID)
            if !ids.isEmpty && ids.allSatisfy(running.contains) {
                router.resumeMinimizedTraining()
            } else {
                BTToast.present(language.text(.finishCurrentTraining), tone: .warning) { toast = $0 }
            }
            return
        }
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { startScheduledItems(ids) }
            return
        }
        var undo: [() -> Void] = []
        do {
            let items = ids.compactMap { id in unfinishedScheduleItems.first { $0.id == id } }
            guard !items.isEmpty, items.count == ids.count, Set(ids).count == ids.count else {
                throw ScheduledTrainingBlock.DecodeError.invalidPayload
            }
            let blocks = try items.map {
                try ScheduledTrainingBlock(item: $0, hasLinkedSession: !sessionLinksKnown || scheduleSessions[$0.id]?.isEmpty != true)
            }
            guard blocks.allSatisfy({ !$0.drills.isEmpty }) else {
                throw ScheduledTrainingBlock.DecodeError.invalidPayload
            }
            for block in blocks { try ProContentAccess.live.require(block) }
            // Validate every payload before changing any item; launching is atomic as well.
            for item in items.prefix(1) where item.state == TodayScheduleItemState.pending {
                let state = item.state, startedAt = item.startedAt, updatedAt = item.schedule?.updatedAt
                undo.append { item.state = state; item.startedAt = startedAt; if let updatedAt { item.schedule?.updatedAt = updatedAt } }
                item.state = TodayScheduleItemState.inProgress
                item.startedAt = .now
                item.schedule?.updatedAt = .now
            }
            try modelContext.saveTrainingChanges()
            router.startTraining(mode: blocks.count == 1 ? .scheduled(blocks[0]) : .scheduledSequence(blocks))
        } catch let error as ProContentAccess.Failure {
            BTToast.present(language.text(error.messageKey), tone: .warning) { toast = $0 }
        } catch {
            undo.forEach { $0() }
            BTToast.present(language.text(.homeStartFailed), tone: .error) { toast = $0 }
        }
    }

    private func moveScheduleItem(_ item: TodayScheduleItem, offset: Int) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { moveScheduleItem(item, offset: offset) }
            return
        }
        guard let schedule = currentSchedule else { return }
        var unfinished = orderedScheduleItems.filter {
            $0.state == TodayScheduleItemState.pending || $0.state == TodayScheduleItemState.inProgress
        }
        guard let index = unfinished.firstIndex(where: { $0.id == item.id }) else { return }
        let target = index + offset
        guard unfinished.indices.contains(target) else { return }
        unfinished.swapAt(index, target)
        do {
            try TodayTrainingScheduleService(context: modelContext)
                .reorderUnfinished(unfinished.map(\.id), in: schedule)
        } catch {
            BTToast.present(language.text(.homeReorderFailed), tone: .error) { toast = $0 }
        }
    }

    private func removeScheduleItem(_ item: TodayScheduleItem) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { removeScheduleItem(item) }
            return
        }
        do {
            let service = TodayTrainingScheduleService(context: modelContext)
            #if DEBUG && targetEnvironment(simulator)
            let args = ProcessInfo.processInfo.arguments
            if !didFailScheduleRemoval, args.contains("-languagePilot.failScheduleRemovalOnce"),
               args.contains("-v50.inMemoryStore"), args.contains("-v54.todayState=single"),
               args.contains("-languagePilot.lesson"),
               modelContext.container.configurations.allSatisfy({ $0.isStoredInMemoryOnly }) {
                try service.removePending(item) { _ in
                    didFailScheduleRemoval = true
                    throw CocoaError(.fileWriteOutOfSpace)
                }
                return
            }
            #endif
            try service.removePending(item)
        } catch TodayTrainingScheduleService.Error.itemNotEditable {
            BTToast.present(language.text(.homeRemoveActive), tone: .warning) { toast = $0 }
        } catch {
            BTToast.present(language.text(.homeRemoveFailed), tone: .error) { toast = $0 }
        }
    }

    private func carryForward(from sourceID: UUID) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { carryForward(from: sourceID) }
            return
        }
        let active = PlanProgressService.currentOfficialPlan(in: activePlans)
        let official = active.flatMap { PlanContentService.decodePlanFromBundle(id: $0.planId) }
        do {
            let results = try TodayTrainingScheduleService(context: modelContext).carryForwardLatestUnfinished(
                ownerKey: ownerKey, activePlan: active, officialPlan: official, expectedSourceID: sourceID
            )
            guard !results.isEmpty else { throw TodayTrainingScheduleService.Error.sourceUnavailable }
            BTToast.present(language.text(.homeAdded)) { toast = $0 }
        } catch {
            BTToast.present(language.text(.homeCarryFailed), tone: .error) { toast = $0 }
        }
    }

    private func displayTodayDrills(for session: TodaySessionInfo?) -> [TodayDrillItem] {
        (session?.drills ?? []) + viewModel.todaySupplementalDrills
    }

    private var weeklyTrainingSection: some View {
        weeklyProgressCard
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.sm)
    }

    private func todayTrainingSection(_ session: TodaySessionInfo?) -> some View {
        let visibleDrills = displayTodayDrills(for: session)
        let completedCount = visibleDrills.filter(\.isCompleted).count
        let isAllCompleted = !visibleDrills.isEmpty && completedCount == visibleDrills.count

        return VStack(spacing: 0) {
            HStack(alignment: .center, spacing: Spacing.md) {
                Text("今日安排")
                    .font(.btTitle2)
                    .foregroundStyle(.btText)
                    .layoutPriority(1)

                Spacer(minLength: Spacing.xs)

                if isAllCompleted {
                    Label("全部完成！", systemImage: BTIcon.completeSeal)
                        .font(.btSubheadlineSemibold)
                        .foregroundStyle(.btPrimary)
                } else {
                    todayScheduleMetrics(
                        completedCount: completedCount,
                        totalCount: visibleDrills.count,
                        expectedMinutes: expectedMinutesValue(for: session)
                    )
                    .fixedSize(horizontal: true, vertical: false)
                }
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.md)

            Divider()
                .foregroundStyle(.btSeparator)
                .padding(.horizontal, Spacing.md)

            Group {
                if visibleDrills.count > Self.maximumVisibleTodayRows {
                    ScrollView(.vertical, showsIndicators: true) {
                        LazyVStack(spacing: 0) {
                            todayDrillRows(visibleDrills)
                        }
                    }
                    .frame(height: Self.todayRowHeight * CGFloat(Self.maximumVisibleTodayRows))
                    .scrollIndicators(.visible)
                } else {
                    VStack(spacing: 0) {
                        todayDrillRows(visibleDrills)
                    }
                }
            }
        }
        .background(Color.btBGSecondary)
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
        .overlay {
            RoundedRectangle(cornerRadius: BTRadius.lg)
                .stroke(Color.btSeparator, lineWidth: colorScheme == .dark ? 0.5 : 0)
        }
        .shadow(
            color: colorScheme == .dark ? .clear : Color.btText.opacity(0.05),
            radius: 12,
            x: 0,
            y: 5
        )
        .padding(.horizontal, Spacing.lg)
    }

    @ViewBuilder
    private func todayDrillRows(_ drills: [TodayDrillItem]) -> some View {
        ForEach(Array(drills.enumerated()), id: \.element.id) { index, drill in
            NavigationLink {
                DrillDetailView(drillId: drill.drillId, ownerKey: ownerKey)
            } label: {
                todayDrillRow(drill, number: index + 1)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                drill.isCompleted
                    ? "\(drill.nameZh)，已完成，查看动作详情"
                    : "\(drill.nameZh)，查看动作详情"
            )

            if index < drills.count - 1 {
                Divider()
                    .padding(.leading, 138)
            }
        }
    }

    private func arrangeCurrentLesson() {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { arrangeCurrentLesson() }
            return
        }
        guard todayProjection.suggestion != nil, todayProjectionScope == readScope else { return }
        guard let active = activeOfficialPlan,
              let lessonID = active.currentLessonId,
              let plan = PlanContentService.decodePlanFromBundle(id: active.planId) else {
            BTToast.present(language.text(.homeLessonUnavailable), tone: .error) { toast = $0 }
            return
        }
        do {
            let result = try TodayTrainingScheduleService(context: modelContext)
                .addOfficialLessons(plan: plan, lessonIDs: [lessonID], activePlan: active)
                .first
            let item: TodayScheduleItem?
            switch result {
            case .added(let value), .alreadyPresent(let value): item = value
            case nil: item = nil
            }
            guard item != nil else { throw TodayTrainingScheduleService.Error.lessonNotFound }
            BTToast.present(language.text(.homeAddedLesson)) { toast = $0 }
        } catch let error as ProContentAccess.Failure {
            let key = error == .checking && subscriptionManager.needsLifetimeRecovery
                ? CueLanguage.Key.gateRestore : error.messageKey
            BTToast.present(language.text(key), tone: .warning) { toast = $0 }
        } catch {
            BTToast.present(language.text(.homeLessonFailed), tone: .error) { toast = $0 }
        }
    }

    private var weeklyProgressCard: some View {
        VStack(spacing: 0) {
            let heading = stacked
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
                : AnyLayout(HStackLayout(spacing: Spacing.sm))
            heading {
                Text(language.text(.homeWeekly))
                    .font(.system(size: titleSize, weight: .semibold))
                    .foregroundStyle(TrainingPhotoStyle.foreground)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("trainingHome.weeklyTitle")

                Button {
                    router.openDailyClearance()
                } label: {
                    TrainingDailyClearanceLabel(title: language.text(dailyClearanceState.title))
                        .foregroundStyle(TrainingPhotoStyle.ink)
                        .background(TrainingPhotoStyle.foreground, in: Capsule())
                        .shadow(color: TrainingPhotoStyle.ink.opacity(0.12), radius: 3, x: 0, y: 2)
                        .contentShape(Capsule())
                }
                .buttonStyle(BTPressableStyle.capsule)
                .accessibilityIdentifier("trainingHome.dailyClearance")
                .accessibilityLabel([
                    language.text(.homeRunout), language.text(dailyClearanceState.accessibilityState),
                    runoutGameName
                ].joined(separator: listSeparator))
                .accessibilityHint(language.text(.homeRunoutHint))
            }
            .padding(.horizontal, Spacing.md)
            .padding(.vertical, Spacing.sm)

            Divider().hidden().padding(.horizontal, Spacing.md)

            VStack(spacing: Spacing.md) {
                weeklyMetrics

                let labels = language.homeWeekdays
                let columns = stacked
                    ? [GridItem(.adaptive(minimum: dayWidth), spacing: Spacing.xs)]
                    : Array(repeating: GridItem(.flexible(), spacing: Spacing.xs), count: labels.count)
                LazyVGrid(columns: columns, spacing: Spacing.xs) {
                    ForEach(Array(currentWeekDays.enumerated()), id: \.element) { index, date in
                        weeklyDayCell(label: labels[index], date: date)
                    }
                }
                .accessibilityHidden(overview == nil)
            }
            .padding(Spacing.md)
            .background(TrainingPhotoStyle.ink.opacity(stacked ? 0.55 : 0))
        }
        .background { BTTrainingAtmosphere(keepsWeeklySubjectScale: true) }
        .clipShape(RoundedRectangle(cornerRadius: BTRadius.lg))
        .overlay {
            RoundedRectangle(cornerRadius: BTRadius.lg)
                .stroke(Color.btSeparator, lineWidth: colorScheme == .dark ? 0.5 : 0)
        }
        .shadow(
            color: colorScheme == .dark ? .clear : Color.btText.opacity(0.05),
            radius: 12,
            x: 0,
            y: 5
        )
    }

    private var weeklyMetrics: some View {
        let target = overview == nil ? profile.weeklyGoalDays : displayedWeeklyGoalDays
        let days = overview == nil ? nil : currentTrainingStreak
        let display = language.weeklyLanguage(goal: target, streak: days)
        let goal = display.homeGoal(trained: overview == nil ? nil : daysTrainedThisWeek, goal: target)
        let streak = display.homeDays(days)
        // Even a zero-day streak touches the bright ball at compact widths.
        // Keep both readings together on the shaded side as the counter changes.
        return VStack(alignment: .leading, spacing: Spacing.sm) {
            weeklyMetric(display.text(.homeWeek), value: goal)
            weeklyMetric(display.text(.homeStreak), value: streak, flame: currentTrainingStreak > 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("trainingHome.weeklyProgress")
        .accessibilityLabel(
            overview == nil ? display.text(.homeLoading) : display.text(.homeWeekSummary)
                .replacingOccurrences(of: "{goal}", with: goal)
                .replacingOccurrences(of: "{streak}", with: streak)
        )
    }

    private func weeklyMetric(_ title: String, value: String, flame: Bool = false) -> some View {
        let label = Text(title).font(.caption)
            .foregroundStyle(TrainingPhotoStyle.foreground.opacity(0.8))
        let amount = HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            Text(value).font(.subheadline.weight(.semibold))
                .foregroundStyle(TrainingPhotoStyle.foreground)
                .monospacedDigit()
            if flame {
                Image(systemName: "flame.fill").font(.btCaption2)
                    .foregroundStyle(.btWarning)
                    .accessibilityHidden(true)
            }
        }
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: stacked ? Spacing.md : Spacing.xs) {
                label
                amount
            }
            VStack(alignment: .leading, spacing: Spacing.xs) {
                label
                amount
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private var currentWeekDays: [Date] {
        let today = readScope.now
        let weekday = calendar.component(.weekday, from: today)
        let daysSinceMonday = (weekday + 5) % 7
        guard let monday = calendar.date(byAdding: .day, value: -daysSinceMonday, to: today) else {
            return []
        }
        return (0..<7).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: monday)
        }
    }

    private func weeklyDayCell(label: String, date: Date) -> some View {
        let isTrained = goalTrainingDays.contains(date)
        let isToday = calendar.isDateInToday(date)
        let isFilled = isToday || isTrained

        return VStack(spacing: Spacing.xs) {
            Text(isToday ? language.text(.homeToday) : label)
                .font(.caption2)
                .foregroundStyle(TrainingPhotoStyle.foreground.opacity(isToday ? 1 : 0.75))

            ZStack {
                Circle()
                    .fill(isFilled ? TrainingPhotoStyle.completed : Color.clear)

                Circle()
                    .stroke(
                        isFilled ? TrainingPhotoStyle.completed : TrainingPhotoStyle.foreground.opacity(0.65),
                        lineWidth: 1.5
                    )

                if isTrained {
                    Image(systemName: "checkmark")
                        .font(.btCaption2.weight(.bold))
                        .foregroundStyle(TrainingPhotoStyle.ink)
                }
            }
            .frame(width: 22, height: 22)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xs)
        .background(
            RoundedRectangle(cornerRadius: BTRadius.sm)
                .fill(isToday ? TrainingPhotoStyle.ink.opacity(0.10) : Color.clear)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel([
            language.text(.homeWeekday).replacingOccurrences(of: "{day}", with: label),
            language.text(isTrained ? .homeTrained : .homeUntrained),
            isToday ? language.text(.homeToday) : nil
        ].compactMap { $0 }.joined(separator: listSeparator))
    }

    private func todayScheduleMetrics(
        completedCount: Int,
        totalCount: Int,
        expectedMinutes: String
    ) -> some View {
        HStack(spacing: Spacing.xs) {
            todayScheduleMetric(
                symbol: "scope",
                title: "今日训练",
                value: "\(completedCount) / \(totalCount)"
            )

            Rectangle()
                .fill(Color.btSeparator)
                .frame(width: 1, height: 18)
                .accessibilityHidden(true)

            todayScheduleMetric(
                symbol: "clock",
                title: "用时",
                value: expectedMinutes,
                unit: expectedMinutes == "—" ? nil : "分钟"
            )
        }
    }

    private func todayScheduleMetric(
        symbol: String,
        title: String,
        value: String,
        unit: String? = nil
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.xs) {
            HStack(spacing: Spacing.xs) {
                Image(systemName: symbol)
                Text(title)
            }
            .font(.btCaption2)
            .foregroundStyle(.btTextSecondary)
            .fixedSize(horizontal: true, vertical: false)

            Text(value)
                .font(.btSubheadlineSemibold)
                .foregroundStyle(.btPrimary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)

            if let unit {
                Text(unit)
                    .font(.btCaption)
                    .foregroundStyle(.btTextSecondary)
                    .lineLimit(1)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)，\(value)\(unit ?? "")")
    }

    private var goalTrainingDays: Set<Date> { overview?.home.goalDays ?? [] }

    private func refreshDailyClearanceState() {
        let store = DailyClearanceStore()
        if let draft = store.loadTodayDraft() {
            dailyClearanceState = .inProgress
            dailyClearanceGame = draft.game
        } else if let completion = store.loadTodayCompletion() {
            dailyClearanceState = .completed
            dailyClearanceGame = completion.game
        } else {
            dailyClearanceState = .notStarted
            dailyClearanceGame = UserPreferences.shared.dailyClearanceGame
        }
    }

    /// v52 首页状态与重启持久化取证 seam。仅显式 UI 测试参数可触发，生产无入口。
    private func installDailyClearanceHomeFixtureIfNeeded() async {
        #if DEBUG
        guard !didInstallDailyClearanceHomeFixture else { return }
        didInstallDailyClearanceHomeFixture = true
        let args = ProcessInfo.processInfo.arguments
        let store = DailyClearanceStore()
        if args.contains("-dailyClearance.resetHomeState") {
            store.clearDraft()
            store.clearCompletion()
        }

        if args.contains("-dailyClearance.seedActivePlan"), activePlans.isEmpty {
            let plan = CustomPlan(name: "清台矩阵训练", sessionsPerWeek: 5,
                                  ownerKey: ownerKey)
            plan.drills.append(CustomPlanDrill(
                drillId: "drill_c001",
                drillNameZh: "五分点",
                roundsPerFormation: 1,
                order: 0
            ))
            modelContext.insert(plan)
            modelContext.insert(UserActivePlan(planId: plan.id.uuidString, isCustom: true,
                                               ownerKey: ownerKey))
            try? modelContext.saveTrainingChanges()
            await viewModel.load(context: modelContext, ownerKey: ownerKey)
        }

        guard let fixture = args.first(where: { $0.hasPrefix("-dailyClearance.seedHomeState=") })?
            .replacingOccurrences(of: "-dailyClearance.seedHomeState=", with: "") else { return }

        store.clearDraft()
        store.clearCompletion()
        var draft = store.makeDraft(game: .chineseEightBall, seed: 52)
        draft.phase = .playing
        draft.board = BoardSnapshot(onTable: [
            PositionPlayBall.cueKey: CanvasPoint(x: 0.72, y: 0.50),
            "_1": CanvasPoint(x: 0.30, y: 0.42),
            "_8": CanvasPoint(x: 0.43, y: 0.56),
        ])

        switch fixture {
        case "progress":
            draft.shotCount = 2
            store.saveDraft(draft)
        case "completed":
            draft.shotCount = 7
            _ = store.complete(draft)
        default:
            break
        }
        #endif
    }

    private var displayedWeeklyGoalDays: Int {
        max(daysTrainedThisWeek, profile.weeklyGoalDays)
    }

    private var daysTrainedThisWeek: Int { overview?.home.daysSinceWeekStart ?? 0 }

    private func expectedMinutesValue(for session: TodaySessionInfo?) -> String {
        guard let minutes = session?.totalMinutes, minutes > 0 else { return "—" }
        return "\(minutes)"
    }

    private var currentTrainingStreak: Int { overview?.home.currentStreak ?? 0 }

    private func phaseColor(for type: String) -> Color {
        switch type {
        case "warmup":
            return .btSuccess
        case "focused":
            return .btPrimary
        case "combined":
            return .btDataSecondary
        default:
            return .btTextSecondary
        }
    }

    private func todayDrillThumbnail(_ drill: TodayDrillItem) -> some View {
        BTDrillListThumbnail(
            drillId: drill.drillId,
            opacity: 1
        )
    }

    private func todayDrillRow(
        _ drill: TodayDrillItem,
        number: Int
    ) -> some View {
        HStack(spacing: Spacing.sm) {
            Text(String(format: "%02d", number))
                .font(.btSubheadlineSemibold)
                .foregroundStyle(.btPrimary)
                .monospacedDigit()
                .frame(width: 38, height: 48)
                .background(Color.btPrimary.opacity(0.09))
                .clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))

            todayDrillThumbnail(drill)

            VStack(alignment: .leading, spacing: Spacing.xs) {
                HStack(spacing: Spacing.xs) {
                    Circle()
                        .fill(phaseColor(for: drill.phaseType))
                        .frame(width: 5, height: 5)
                    Text(drill.phaseZh)
                        .font(.btCaption2.weight(.medium))
                        .foregroundStyle(.btTextSecondary)
                        .lineLimit(1)
                }

                Text(drill.nameZh)
                    .font(.btHeadline)
                    .foregroundStyle(.btText)
                    .lineLimit(2)

                Text(drill.volumeText)
                    .font(.btFootnote)
                    .foregroundStyle(.btTextSecondary)
                    .monospacedDigit()
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            if drill.isCompleted {
                Image(systemName: "checkmark.circle.fill")
                    .font(.btTitle2)
                    .foregroundStyle(.btPrimary)
                    .accessibilityHidden(true)
            }

            Image(systemName: "chevron.right")
                .font(.btFootnote)
                .foregroundStyle(.btTextTertiary)
                .frame(width: 24)
                .accessibilityHidden(true)

        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, Spacing.md)
        .frame(minHeight: Self.todayRowHeight)
        .contentShape(Rectangle())
    }

    // MARK: - Plan Browsing Section

    private var planBrowsingSection: some View {
        VStack(spacing: 0) {
            // The shared tab has fixed typography and a text-height hit area.
            let tabs = stacked
                ? AnyLayout(VStackLayout(spacing: Spacing.xs))
                : AnyLayout(HStackLayout(spacing: Spacing.lg))
            tabs {
                ForEach(PlanBrowseTab.allCases, id: \.self) { tab in
                    planTab(tab)
                }
            }
            .padding(.horizontal, Spacing.lg)

            Divider().foregroundStyle(.btSeparator)

            Group {
                if viewModel.selectedTab == .official {
                    officialPlanBrowsing
                } else {
                    customPlanBrowsing
                }
            }
        }
        .id(TrainingHomeViewModel.scrollBrowsingID)
    }

    private func planTab(_ tab: PlanBrowseTab) -> some View {
        let active = viewModel.selectedTab == tab
        let title = language.text(tab == .official ? .homePlans : .historyTemplates)
        return Button {
            preserveBrowsePosition()
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { viewModel.selectedTab = tab }
        } label: {
            HStack(spacing: Spacing.xs) {
                Image(systemName: tab == .official ? BTIcon.emptyDoc : BTIcon.editPad)
                    .accessibilityHidden(true)
                Text(title).fixedSize(horizontal: false, vertical: true)
            }
            .font(.callout.weight(.medium))
            .foregroundStyle(active ? Color.btPrimary : Color.btTextSecondary)
            .padding(.vertical, Spacing.sm)
            .frame(maxWidth: .infinity, minHeight: 44)
            .contentShape(Rectangle())
            .overlay(alignment: .bottom) {
                if active {
                    Capsule().fill(Color.btPrimary).frame(height: 2)
                        .matchedGeometryEffect(id: "underline", in: planUnderline)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(tab == .official ? "trainingHome.officialPlans" : "trainingHome.templates")
        .accessibilityLabel(title)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func preserveBrowsePosition() {
        // Read the hosting scroll view: SwiftUI's named-space preferences may be
        // resolved inside the content on iOS 26 and report zero while it scrolls.
        // Keeping enough content for this exact offset prevents UIKit's bottom clamp.
        if let scroll = scrollReference.scrollView {
            retainedContentHeight = max(0, scroll.contentOffset.y + scroll.bounds.height
                - scroll.adjustedContentInset.bottom)
        }
        viewModel.restorePlanID = nil
    }

    // MARK: - Filter Chips

    private func filterLabel(_ filter: PlanLevelFilter) -> String {
        switch filter {
        case .all: return language.text(.homeAllLevels)
        case .beginner: return language.text(.summaryLevel0)
        case .elementary: return language.text(.summaryLevel1)
        case .intermediate: return language.text(.summaryLevel2)
        case .advanced: return language.text(.summaryLevel3)
        case .combined: return language.text(.homeMixedLevels)
        }
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.sm) {
                ForEach(PlanLevelFilter.allCases, id: \.self) { filter in
                    BTFilterChip(
                        title: filterLabel(filter),
                        isSelected: viewModel.selectedFilter == filter,
                        accessibilityIdentifier: "filterChip_" + filter.rawValue
                    ) {
                        guard viewModel.selectedFilter != filter else { return }
                        preserveBrowsePosition()
                        var transaction = Transaction()
                        transaction.disablesAnimations = true
                        withTransaction(transaction) { viewModel.selectedFilter = filter }
                    }
                }
            }
            .padding(.horizontal, Spacing.lg)
        }
        .padding(.vertical, Spacing.md)
    }

    // MARK: - Official Plan List

    private var officialPlanBrowsing: some View {
        VStack(spacing: 0) {
            filterChips

            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: Spacing.md,
                                                   alignment: language == .english ? .top : nil),
                               count: typeSize.isAccessibilitySize ? 1 : 2),
                spacing: Spacing.md
            ) {
                ForEach(Array(viewModel.filteredPlans.enumerated()), id: \.element.id) { index, plan in
                    Button {
                        viewModel.restorePlanID = plan.id
                        router.trainingPath.append(TrainingRoute.planDetail(planId: plan.id))
                    } label: {
                        planPosterCard(plan, issueNumber: index + 1)
                    }
                    .buttonStyle(.plain)
                    .id(plan.id)
                    .accessibilityIdentifier("planPoster-\(plan.id)")
                }
            }
            .padding(.horizontal, Spacing.lg)
            .padding(.top, Spacing.md)
        }
    }

    private func planPosterCard(_ plan: PlanBrowseItem, issueNumber: Int) -> some View {
        let display = CuePlanText.resolve(planID: plan.id, language: language)
        let title = display.text("nameZh", fallback: "")
        let showOriginal = language != .simplified && title.isEmpty
        let stages = language.countText(plan.durationWeeks == 1 ? .homeOneStage : .homeManyStages, plan.durationWeeks)
        let lessons = language.countText(plan.lessonCount == 1 ? .homeOneLesson : .homeManyLessons, plan.lessonCount)
        return BTContentGridCard(
            title: title.isEmpty ? plan.nameZh : title,
            coverAspectRatio: 4.0 / 3.0,
            titleLineLimit: language == .english ? nil : 2
        ) {
            ZStack(alignment: .topTrailing) {
                BTPlanCover(
                    planId: plan.id,
                    targetLevel: plan.targetLevel,
                    issueNumber: issueNumber,
                    mode: .list
                )
                if plan.isPremium {
                    BTProBadge(isUnlocked: subscriptionManager.isPremium)
                        .padding(Spacing.sm)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                BTPlanActivationBadge(status: PlanProgressService.displayState(for: plan.id, in: activePlans))
                    .padding(Spacing.sm)
            }
        } meta: {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ViewThatFits(in: .horizontal) {
                    Text(stages + " · " + lessons).fixedSize()
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text(stages)
                        Text(lessons)
                    }
                }
                if showOriginal { Text(language.text(.homePlanOriginal)) }
            }
            .fixedSize(horizontal: false, vertical: true)
            .font(.btCaption)
            .foregroundStyle(.btTextSecondary)
        }
    }



    private func planLevelName(_ level: String) -> String {
        let displayLevel = level.components(separatedBy: "→").last?.trimmingCharacters(in: .whitespaces) ?? level
        return DrillLevel(rawValue: displayLevel)?.displayName ?? level
    }

    // MARK: - Custom Plan List

    private var customPlanBrowsing: some View {
        VStack(spacing: Spacing.md) {
            if customPlans.isEmpty {
                BTEmptyState(
                    icon: "list.bullet.clipboard",
                    title: language.text(.homeNoTemplates),
                    subtitle: language.text(.homeTemplatesSubtitle),
                    actionTitle: language.text(.homeNewTemplate),
                    actionStyle: .secondary,
                    action: {
                        viewModel.restorePlanID = nil
                        router.trainingPath.append(TrainingRoute.customPlanBuilder)
                    }
                )
            } else {
                ForEach(Array(customPlans.enumerated()), id: \.element.id) { index, plan in
                    customPlanCard(plan, issueNumber: index + 1)
                        .id(plan.id.uuidString)
                }
                createTemplateRow
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.top, Spacing.md)
    }

    private var templatePracticeCounts: [UUID: Int] {
        overview?.home.templateCounts ?? [:]
    }

    private func customPlanCard(_ plan: CustomPlan, issueNumber: Int) -> some View {
        let isActive = isUsedToday(plan)
        let practiceCount = templatePracticeCounts[plan.id, default: 0]

        return BTTemplateCard(
            planID: plan.id, issueNumber: issueNumber, title: plan.name,
            actionNames: plan.drills.sorted { $0.order < $1.order }.map {
                CueDrillText.currentName(id: $0.drillId, original: $0.drillNameZh, language: language)
            },
            isScheduled: isActive, practiceCount: practiceCount,
            editIdentifier: "trainingHome.template.edit.\(plan.id)",
            onEdit: {
                viewModel.restorePlanID = plan.id.uuidString
                router.trainingPath.append(TrainingRoute.customPlanEdit(planId: plan.id))
            }
        ) {
            Menu {
                Button {
                    viewModel.restorePlanID = plan.id.uuidString
                    router.trainingPath.append(TrainingRoute.customPlanEdit(planId: plan.id))
                } label: {
                    Label(language.text(.summaryEdit), systemImage: "pencil")
                }
                Button {
                    requestUseForToday(plan)
                } label: {
                    Label(language.text(isActive ? .homeAlreadyScheduled : .homeAddLesson), systemImage: "plus.circle")
                }
                Button(role: .destructive) {
                    requestDelete(plan)
                } label: {
                    Label(language.text(.historyDelete), systemImage: "trash")
                }
            } label: {
                BTTemplateMenuIcon()
            }
            .buttonStyle(.plain)
            .accessibilityLabel(language.text(.homeManageTemplate).replacingOccurrences(of: "{title}", with: plan.name))
            .accessibilityIdentifier("trainingHome.template.menu.\(plan.id)")
        }
        .onLongPressGesture { requestDelete(plan) }
    }

    private var createTemplateRow: some View {
        Button {
            viewModel.restorePlanID = nil
            router.trainingPath.append(TrainingRoute.customPlanBuilder)
        } label: {
            HStack(spacing: Spacing.sm) {
                Image(systemName: BTIcon.plusCircleFilled)
                    .font(.btTitle2)
                    .fontWeight(.regular)
                    .foregroundStyle(.btPrimary)
                Text(language.text(.homeNewTemplate))
                    .font(.btBody)
                    .foregroundStyle(.btPrimary)
            }
            .padding(.horizontal, Spacing.lg)
            .frame(minHeight: 44)
            .background(.btBGSecondary)
            .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))
        }
        .buttonStyle(BTPressableStyle.row)
        .accessibilityIdentifier("trainingHome.createTemplate")
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func isUsedToday(_ plan: CustomPlan) -> Bool {
        orderedScheduleItems.contains {
            $0.sourceKind == TodayScheduleSourceKind.template &&
            $0.sourceId == plan.id.uuidString &&
            ($0.state == TodayScheduleItemState.pending || $0.state == TodayScheduleItemState.inProgress)
        }
    }



    private func requestUseForToday(_ plan: CustomPlan) {
        if isUsedToday(plan) {
            BTToast.present(language.text(.homeAlreadyScheduled), tone: .info) { toast = $0 }
            return
        }
        addTemplateToToday(plan)
    }

    private func requestDelete(_ plan: CustomPlan) {
        planToDelete = plan
        showDeleteConfirm = true
    }

    private func addTemplateToToday(_ plan: CustomPlan) {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { addTemplateToToday(plan) }
            return
        }
        do {
            _ = try TodayTrainingScheduleService(context: modelContext).addTemplate(plan)
            BTToast.present(language.text(.homeAddedLesson)) { toast = $0 }
        } catch {
            print("[TrainingHomeView] add template failed: \(error)")
            BTToast.present(language.text(.homeCarryFailed), tone: .error) { toast = $0 }
        }
    }

    private func deleteCustomPlan() {
        guard TrainingWriteAdmission.ownsAdmission(in: modelContext.container) else {
            trainingWriteAction.submit(context: modelContext, ownerKey: ownerKey) { deleteCustomPlan() }
            return
        }
        guard let plan = planToDelete else { return }
        let planID = plan.id, planIdStr = plan.id.uuidString
        let writer = ModelContext(modelContext.container); writer.autosaveEnabled = false
        #if DEBUG && targetEnvironment(simulator)
        enum TemplateFixtureError: Error { case save }
        #endif
        do {
            guard let stored = try writer.fetch(FetchDescriptor<CustomPlan>(predicate:
                #Predicate { $0.id == planID && $0.ownerKey == ownerKey })).first else { planToDelete = nil; return }
            let descriptor = FetchDescriptor<UserActivePlan>(
                predicate: #Predicate { $0.ownerKey == ownerKey && $0.planId == planIdStr }
            )
            let actives = try writer.fetch(descriptor)
            writer.deleteTrainingModel(stored)
            for active in actives {
                writer.deleteTrainingModel(active)
            }
            #if DEBUG && targetEnvironment(simulator)
            let args = ProcessInfo.processInfo.arguments
            if planIdStr == "11111111-2222-3333-4444-555555555555",
               args.contains("-v50.inMemoryStore"),
               args.contains("-v54.todayState=templateCard"),
               args.contains("-languagePilot.templateSaveFailure") {
                // Fail at the actual persistence boundary after staging the fixture deletions.
                try TrainingReadCommit.save(writer, persist: { _ in throw TemplateFixtureError.save })
                return
            }
            #endif
            try writer.saveTrainingChanges()
            planToDelete = nil
        } catch {
            writer.rollback()
            print("[TrainingHomeView] delete failed: \(error)")
            #if DEBUG && targetEnvironment(simulator)
            if error is TemplateFixtureError {
                BTToast.present(language.text(.homeDeleteTemplateFailed), tone: .error, duration: 6) { toast = $0 }
                return
            }
            #endif
            BTToast.present(language.text(.homeDeleteTemplateFailed), tone: .error) { toast = $0 }
        }
    }

    // MARK: - Empty State

    private var emptyStateContent: some View {
        VStack(spacing: Spacing.xl) {
            weeklyTrainingSection
            if latestPriorUnfinished != nil { unfinishedCarryBanner }
            if !viewModel.todaySupplementalDrills.isEmpty {
                todayTrainingSection(nil)
            }

            quickStartBanner

            planBrowsingSection
        }
        .padding(.vertical, Spacing.md)
    }

    private var quickStartBanner: some View {
        VStack(spacing: Spacing.md) {
            BTTrainingIcon(size: 56, filled: true)

            Text(language.text(.homeChoosePlan))
                .font(.headline)
                .foregroundStyle(.btText)

            Text(language.text(.homeFreeInstead))
                .font(.caption)
                .foregroundStyle(.btTextSecondary)

            Button {
                startFreeTraining()
            } label: {
                Text(language.text(.homeFree))
                    .font(.callout.weight(.medium))
                    .foregroundStyle(.btPrimary)
                    .frame(minHeight: 44)
                    .padding(.horizontal, Spacing.lg)
                    .contentShape(Rectangle())
            }
            .buttonStyle(BTPressableStyle.row)
            .accessibilityIdentifier("trainingHome.freeRecord")
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xl)
    }

    private var isFreeTrainingPrimary: Bool { unfinishedScheduleItems.isEmpty }

    private func startFreeTraining() {
        if router.isTrainingMinimized { router.resumeMinimizedTraining(); return }
        router.startTraining(mode: .free)
        router.activeTrainingVM?.showDrillPicker = true
    }

    // MARK: - Fixed Start Button

    /// The single primary action for today's whole session. Individual rows stay informational.
    private var startTrainingCircle: some View {
        // The floating action can sit above green artwork. Use the opaque primary style in English.
        let useSolidSurface = language == .english
        return Button {
            if router.isTrainingMinimized { router.resumeMinimizedTraining() }
            else if unfinishedScheduleItems.count > 1 { showCourseSelection = true }
            else if let item = unfinishedScheduleItems.first { startScheduledItem(item) }
            else { startFreeTraining() }
        } label: {
            HStack(spacing: Spacing.xs) {
                BTTrainingEntryIcon(kind: isFreeTrainingPrimary ? .route : .target)
                Text(isFreeTrainingPrimary ? language.text(.homeFreeShort) : (unfinishedScheduleItems.count == 1 && nextScheduleItem?.state == TodayScheduleItemState.inProgress ? language.text(.continueShort) : language.text(.trainShort)))
                    .font(.subheadline.weight(.semibold))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(BTAdaptiveToolActionStyle(isPrimary: useSolidSurface,
                                                isSelected: !useSolidSurface, size: .regular))
        .accessibilityIdentifier(isFreeTrainingPrimary ? "trainingHome.freeTraining" : "trainingHome.startTraining")
        .accessibilityLabel(
            isFreeTrainingPrimary ? language.text(.homeFree) : (unfinishedScheduleItems.count == 1 && nextScheduleItem?.state == TodayScheduleItemState.inProgress ? language.text(.continueShort) : language.text(.startTraining))
        )
    }

}

/// Only this animated label observes tab selection; the home projection does not.
private struct TrainingDailyClearanceLabel: View {
    let title: String
    @Environment(AppRouter.self) private var router

    var body: some View {
        DailyClearanceAnimatedLabel(
            title: title,
            isActive: router.selectedTab == .training && router.trainingPath.isEmpty
        )
    }
}

/// Selection is local to this sheet: cancelling never changes today's arrangement.
private struct TodayCourseSelectionView: View {
    @Environment(\.cueLanguage) private var language
    struct Option: Identifiable {
        let id: UUID
        let title: String
        let drillCount: Int
    }

    @Environment(\.dismiss) private var dismiss
    @State private var options: [Option]
    @State private var selected: Set<UUID> = []
    let onStart: ([UUID]) -> Void

    init(options: [Option], onStart: @escaping ([UUID]) -> Void) {
        _options = State(initialValue: options)
        self.onStart = onStart
    }

    private var selectedIDs: [UUID] { options.filter { selected.contains($0.id) }.map(\.id) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                        HStack(spacing: Spacing.sm) {
                            Button {
                                if !selected.insert(option.id).inserted { selected.remove(option.id) }
                            } label: {
                                HStack(spacing: Spacing.md) {
                                    BTSelectionIndicator(isSelected: selected.contains(option.id))
                                    VStack(alignment: .leading, spacing: Spacing.xs) {
                                        Text(option.title).font(.btBody).foregroundStyle(.btText)
                                        Text(language.countText(option.drillCount == 1 ? .homeChooseDrill : .homeChooseDrills, option.drillCount)).font(.btCaption).foregroundStyle(.btTextSecondary)
                                    }
                                    Spacer(minLength: 0)
                                    if let order = selectedIDs.firstIndex(of: option.id) {
                                        Text("\(order + 1)").font(.btSubheadlineSemibold)
                                            .monospacedDigit().foregroundStyle(.btPrimary)
                                    }
                                }
                                .frame(minHeight: 44)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("courseSelection.option.\(index)")
                            .accessibilityValue(language.text(selected.contains(option.id) ? .selected : .notSelected))
                            BTCompactMenu {
                                BTCompactMenuAction(language.text(.homeMoveUp), systemImage: "chevron.up") { options.swapAt(index, index - 1) }
                                    .disabled(index == 0)
                                BTCompactMenuAction(language.text(.homeMoveDown), systemImage: "chevron.down") { options.swapAt(index, index + 1) }
                                    .disabled(index == options.count - 1)
                            } label: {
                                Image(systemName: "arrow.up.arrow.down")
                                    .frame(width: 44, height: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(.btPrimary)
                            .accessibilityLabel(language.text(.homeChooseOrder).replacingOccurrences(of: "{title}", with: option.title))
                            .accessibilityIdentifier("courseSelection.reorder.\(index)")
                        }
                        .listRowBackground(Color.btBGSecondary)
                    }
                } footer: {
                    Text(language.text(.homeChooseHint))
                        .font(.btFootnote).foregroundStyle(.btTextSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Color.btBG)
            .navigationTitle(language.text(.homeChooseTraining))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(language.text(.summaryCancel)) { dismiss() }.accessibilityIdentifier("courseSelection.cancel")
                }
            }
            .safeAreaInset(edge: .bottom) {
                let action = selected.isEmpty
                    ? language.text(.homeChoosePrompt)
                    : language.countText(selected.count == 1 ? .homeChooseStartOne : .homeChooseStartMany, selected.count)
                Button(action) {
                    onStart(selectedIDs)
                }
                .buttonStyle(BTButtonStyle.primary)
                .disabled(selected.isEmpty)
                .accessibilityIdentifier("courseSelection.start")
                .padding(Spacing.lg)
                .background(Color.btBG)
            }
        }
        .tint(.btPrimary)
    }
}

#Preview("Course selection Light") {
    TodayCourseSelectionView(options: [.init(id: UUID(), title: "基本功 · 第 1 课", drillCount: 3),
                                       .init(id: UUID(), title: "赛前热身 · 模版", drillCount: 2)]) { _ in }
}

#Preview("Course selection Dark") {
    TodayCourseSelectionView(options: [.init(id: UUID(), title: "基本功 · 第 1 课", drillCount: 3),
                                       .init(id: UUID(), title: "赛前热身 · 模版", drillCount: 2)]) { _ in }
        .preferredColorScheme(.dark)
}

// MARK: - Previews

private final class TrainingHomeScrollReference: ObservableObject {
    weak var scrollView: UIScrollView?
}

private struct TrainingHomeScrollResolver: UIViewRepresentable {
    let reference: TrainingHomeScrollReference

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        DispatchQueue.main.async {
            var ancestor = view.superview
            while let current = ancestor {
                if let scroll = current as? UIScrollView {
                    reference.scrollView = scroll
                    return
                }
                ancestor = current.superview
            }
        }
    }
}

#Preview("With Plan") {
    NavigationStack {
        TrainingHomeView()
    }
    .modelContainer(ModelContainerFactory.makeInMemoryContainer())
    .environment(AppRouter())
    .environmentObject(SubscriptionManager.shared)
}

#Preview("No Plan - Dark") {
    NavigationStack {
        TrainingHomeView()
    }
    .modelContainer(ModelContainerFactory.makeInMemoryContainer())
    .environment(AppRouter())
    .environmentObject(SubscriptionManager.shared)
    .preferredColorScheme(.dark)
}
