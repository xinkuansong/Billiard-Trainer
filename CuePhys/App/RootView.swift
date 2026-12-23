import SwiftUI
import Photos
import SwiftData

struct RootView: View {
    @Environment(\.cueLanguage) private var language
    @EnvironmentObject private var authState: AuthState
    @EnvironmentObject private var ownerContext: CurrentOwnerContext
    @EnvironmentObject private var firstRunProfile: FirstRunProfileFlow
    @State private var showsWelcome = true
    @State private var showsMembershipAfterLogin = false
    @State private var membershipConsentReady = false
    @State private var welcomeDismissalCompleted = false
    @State private var welcomePresentationFinished = false
    @State private var startupProgress = StartupProgress()
    @Environment(\.startupServicesReady) private var startupServicesReady
    @Environment(AppRouter.self) private var appRouter
    @State private var returningToIntroduction = false
    @State private var proBrandSurfaceVisible = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var preferences = UserPreferences.shared

    #if DEBUG && targetEnvironment(simulator)
    private static let liveReviewLaunchResult = Result {
        try LiveReviewLaunchRequest.parse(arguments: ProcessInfo.processInfo.arguments)
    }
    #endif

    var body: some View {
        Group {
            #if DEBUG && targetEnvironment(simulator)
            if case .failure(let error) = Self.liveReviewLaunchResult {
                Text("Live review launch rejected: \(error.localizedDescription)")
                    .font(.btBody)
                    .foregroundStyle(Color.btText)
                    .padding(Spacing.lg)
                    .accessibilityIdentifier("liveReview.launchRejected")
            } else if case .success(.some(let request)) = Self.liveReviewLaunchResult {
                MainTabView(ownerKey: ownerContext.ownerKey, liveReviewLaunchRequest: request)
                    .id(ownerContext.ownerKey)
                    .preferredColorScheme(mainColorScheme)
            } else {
                normalContent
            }
            #else
            normalContent
            #endif
        }
        // Changing owner removes the guest paywall. On iOS 17 the root can
        // still be presenting that sheet when the sign-in publishes consent.
        .background {
            if authState.returnToMembershipAfterLogin && !membershipConsentReady {
                MembershipDismissalObserver { membershipConsentReady = true }
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: authState.returnToMembershipAfterLogin) { _, requested in
            if !requested { membershipConsentReady = false }
        }
        .modifier(AccountConsentAlerts(isActive: !showsMembershipAfterLogin &&
            (!authState.returnToMembershipAfterLogin || membershipConsentReady)))
        .modifier(MembershipPresentation(isPresented: $showsMembershipAfterLogin,
                                         initialProductID: authState.membershipProductBeforeLogin,
                                         handlesAccountConsent: true))
        #if DEBUG
        .modifier(CueLanguageEnvironment())
        #endif
        .task(id: canReturnToMembership) {
            guard canReturnToMembership else { return }
            // Let the login sheet / consent alert finish dismissing before presenting.
            do { try await Task.sleep(for: .milliseconds(350)) } catch { return }
            guard canReturnToMembership else { return }
            authState.returnToMembershipAfterLogin = false
            showsMembershipAfterLogin = true
        }
        .environment(\.proBrandSurfaceVisibility, { proBrandSurfaceVisible = $0 })
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { authState.retryPendingInitialProfileImport() }
        }
        .task(id: authState.currentUser) {
            if authState.isLoggedIn { firstRunProfile.finish() }
            preferences.synchronizeDefaultGame(ownerKey: ownerContext.ownerKey,
                                               user: authState.currentUser)
        }
    }

    private var canReturnToMembership: Bool {
        authState.isLoggedIn && authState.returnToMembershipAfterLogin && membershipConsentReady
            && !authState.showCloudSyncPrompt && !authState.pendingMigration
            && !authState.showMigrationPrompt && authState.errorMessage == nil
    }

    @ViewBuilder
    private var normalContent: some View {
        if let deepLink = Self.uiTestDeepLink {
            deepLink.preferredColorScheme(Self.uiTestDeepLinkColorScheme)
        } else {
            let destination = startupDestination
            ZStack {
                if startupServicesReady {
                    entryContent
                        .environment(\.startupReport, { event in
                            guard showsWelcome else { return }
                            startupProgress.record(event, for: destination)
                        })
                        .background {
                            Color.clear.task(id: destination) {
                                guard destination != .resolvingFirstRun else { return }
                                startupProgress.record(.presented, for: destination)
                            }
                        }
                        .environment(\.brandFilmVisible, welcomeDismissalCompleted)
                        .opacity(showsWelcome ? 0 : 1)
                        .allowsHitTesting(welcomeDismissalCompleted)
                        .accessibilityHidden(!welcomeDismissalCompleted)
                }
                if showsWelcome {
                    IntroWelcomeView(percentage: startupProgress.percentage(
                        for: destination, servicesReady: startupServicesReady),
                        onFilmEnded: { welcomePresentationFinished = true })
                        // Keep the departing brand surface dark while the home
                        // restores the user's appearance beneath it.
                        .environment(\.colorScheme, .dark)
                        .transition(.opacity)
                        .zIndex(1)
                        .task {
                            // Also handles the static poster and missing or stalled video.
                            do {
                                try await Task.sleep(for: welcomeTimeout(for: destination))
                            } catch {
                                // Removing the welcome cancels its presentation timer.
                                return
                            }
                            guard !Task.isCancelled else { return }
                            welcomePresentationFinished = true
                        }
                }
            }
            // The mounted home can prefer Light; the welcome and first-run
            // surfaces still own Dark, including the hosting status bar.
            .background {
                // A single orientation owner spans the welcome and first-run handoff.
                if UIDevice.current.userInterfaceIdiom == .pad,
                   showsWelcome || (!authState.isLoggedIn && (firstRunProfile.stage == .introduction || firstRunProfile.stage == .profile)) {
                    DailyTableOrientation(landscape: false, allowsTabletRotation: true)
                }
            }
            .preferredColorScheme(showsWelcome || (firstRunProfile.stage != .completed && !authState.isLoggedIn)
                ? .dark : mainColorScheme)
            .onChange(of: welcomePresentationFinished
                && startupProgress.canEnter(destination, servicesReady: startupServicesReady), initial: true) { _, ready in
                guard ready, showsWelcome else { return }
                if reduceMotion {
                    showsWelcome = false
                    welcomeDismissalCompleted = true
                } else {
                    withAnimation(.easeInOut(duration: 0.35), completionCriteria: .removed) {
                        showsWelcome = false
                    } completion: {
                        welcomeDismissalCompleted = true
                    }
                }
            }
        }
    }

    private var startupDestination: StartupProgress.Destination {
        if authState.hasExitedGuestMode { return authState.isLoading ? .resolvingFirstRun : .login }
        guard firstRunProfile.stage != .completed && !authState.isLoggedIn else {
            // A notification can route directly into an existing destination.
            // Its hidden training tab must not hold that destination's cover.
            if appRouter.selectedTab != .training || !appRouter.trainingPath.isEmpty {
                return .routed(owner: ownerContext.ownerKey)
            }
            return .home(owner: ownerContext.ownerKey)
        }
        if authState.isLoading { return .resolvingFirstRun }
        if firstRunProfile.stage == .login { return .login }
        return firstRunProfile.stage == .introduction
            ? .introduction : .profile(owner: ownerContext.ownerKey)
    }

    @ViewBuilder
    private var entryContent: some View {
        if authState.hasExitedGuestMode {
            if authState.isLoading {
                ProgressView(language.text(.startupPreparing))
            } else {
                LoginView()
                    .preferredColorScheme(mainColorScheme)
            }
        } else if firstRunProfile.stage != .completed && !authState.isLoggedIn {
            if authState.isLoading {
                ProgressView(language.text(.startupPreparing))
            } else if firstRunProfile.stage == .introduction {
                OnboardingView(onFinish: firstRunProfile.finishIntroduction, initialPage: returningToIntroduction ? 5 : 0)
            } else if firstRunProfile.stage == .login {
                LoginView(onAuthenticated: { user in
                    authState.login(user: user)
                    firstRunProfile.finish()
                }, onContinueAsGuest: firstRunProfile.finish)
            } else {
                FirstRunProfileView(ownerKey: ownerContext.ownerKey, onFinish: {
                    firstRunProfile.finishProfile(localTrainingOnly: authState.localTrainingOnly)
                    authState.hasCompletedOnboarding = true
                }, onBackToIntroduction: {
                    returningToIntroduction = true
                    firstRunProfile.returnToIntroduction()
                })
            }
        } else {
            MainTabView(ownerKey: ownerContext.ownerKey)
                .id(ownerContext.ownerKey)
                .preferredColorScheme(mainColorScheme)
        }
    }

    /// Pro品牌页临时深色 > 测试显式覆盖 > 用户设备偏好 > 系统外观。
    private var mainColorScheme: ColorScheme? {
        // The hosting controller owns the status bar. Restore the user's mode on exit.
        if proBrandSurfaceVisible { return .dark }
        if ProcessInfo.processInfo.arguments.contains("-v54.forceDark") { return .dark }
        if ProcessInfo.processInfo.arguments.contains("-v54.forceLight") { return .light }
        // v51 矩阵必须忽略模拟器磁盘里可能残留的用户外观偏好，直接跟随
        // `simctl ui appearance`。返回 nil 才能让同一设备的 Light/Dark
        // 目录代表真实系统外观，而不是被上一次设置页选择污染。
        if ProcessInfo.processInfo.arguments.contains("-v51.followSystemAppearance") {
            return nil
        }
        return Self.resolvedColorScheme(testOverride: Self.uiTestMainColorScheme,
                                        mode: preferences.appearanceMode)
    }

    static func resolvedColorScheme(testOverride: ColorScheme?, mode: AppearanceMode) -> ColorScheme? {
        if let testOverride { return testOverride }
        switch mode {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    /// v49 卡片取证专用：仅显式 Light 参数覆盖主 Tab；生产继续跟随系统外观。
    private static var uiTestMainColorScheme: ColorScheme? {
        ProcessInfo.processInfo.arguments.contains("-v49.forceLight") ? .light : nil
    }

    /// UI 取证深链历史上默认强制 Dark；v49 可显式强制 Light，v51 响应式矩阵则
    /// 跟随 `simctl ui appearance`，保证证据目录标注的 Light / Dark 与实际渲染一致。
    /// 这些参数只存在于测试启动路径，不改变生产外观策略。
    private static var uiTestDeepLinkColorScheme: ColorScheme? {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-intro.styles") { return nil }
        if args.contains("-intro.preview") { return .dark }
        if args.contains("-subscription.preview") { return .dark }
        if args.contains("-v49.forceLight") { return .light }
        if args.contains("-v54.forceLight") { return .light }
        if args.contains("-v54.forceDark") { return .dark }
        if args.contains("-v51.followSystemAppearance") { return nil }
        return .dark
    }

    /// UITest 深链（仅 launch arg 存在时生效；生产永不触发）：直接进反解页取证，
    /// 绕过 Tab 导航（SceneKit 页在 CI 冷启动导航偶发卡顿/超时）。PlanThree 的具体
    /// 场景（twoBall/twoBallDimmed/oneBall/cleared）由 `PlanThreeView.onAppear` 读同一 arg 注入。
    private static var uiTestDeepLink: AnyView? {
        let args = ProcessInfo.processInfo.arguments
        #if DEBUG
        if let sharedPage = args.first(where: { $0.hasPrefix("-dailyInteraction.sharedPage=") })?.split(separator: "=").last {
            switch sharedPage {
            case "pocketTolerance": return AnyView(NavigationStack { PocketToleranceView() })
            case "angleDynamic": return AnyView(NavigationStack { AngleDynamicView() })
            case "shot": return AnyView(NavigationStack { ShotSimulationView() })
            case "bank": return AnyView(NavigationStack { BankShotView() })
            case "diamond": return AnyView(NavigationStack { DiamondSystemView() })
            case "cushion": return AnyView(NavigationStack { CushionEnglishAtlasView() })
            case "separation": return AnyView(NavigationStack { SeparationAngleAtlasView() })
            case "composer": return AnyView(NavigationStack { PositionPlayComposerView() })
            #if targetEnvironment(simulator)
            case "batchExtract": return AnyView(BatchExtractionTestHost())
            case "extract": return AnyView(NavigationStack { BallExtractionView(ownerKey: "palette-ui-test") })
            case "batch": return AnyView(NavigationStack { BatchAuthoringView(context: BatchAuthoringContext()) })
            #endif
            case "anglequiz2d": return AnyView(NavigationStack { SceneAimingView(initialCameraMode: .topDown2D) })
            case "anglequiz3d": return AnyView(NavigationStack { SceneAimingView(initialCameraMode: .perspective3D) })
            case "aimpoint2d": return AnyView(NavigationStack { AimPointSceneTrainingView(initialCameraMode: .topDown2DRotated) })
            case "aimpoint3d": return AnyView(NavigationStack { AimPointSceneTrainingView(initialCameraMode: .perspective3D) })
            default: break
            }
        }
        if args.contains("-intro.styles") {
            return AnyView(OnboardingStyleLab(showsCloseButton: false))
        }
        if args.contains("-intro.preview") {
            let page = args.first(where: { $0.hasPrefix("-intro.page=") })?.split(separator: "=").last.flatMap { Int($0) } ?? 0
            return AnyView(OnboardingView(initialPage: page)
                .background { DailyTableOrientation(landscape: false, allowsTabletRotation: true) })
        }
        if args.contains("-subscription.preview") {
            return AnyView(SubscriptionView())
        }
        if args.contains("-v57.practiceCountFixture") {
            return AnyView(V57PracticeCountFixtureHost())
        }
        #endif
        if args.contains("-v50.photoPermissionProbe") {
            return AnyView(V50PhotoPermissionProbeView())
        }
        if args.contains("-deeplink.silu") {
            return AnyView(NavigationStack { SiluTrainerView() })
        }
        if args.contains("-deeplink.snakePractice") {
            return AnyView(NavigationStack { SnakePracticeView() })
        }
        if args.contains("-deeplink.customFormation") {
            let owner = args.first(where: { $0.hasPrefix("-customFormation.owner=") })?.replacingOccurrences(of: "-customFormation.owner=", with: "") ?? "custom-formation-ui-test"
            return AnyView(NavigationStack { CustomFormationPracticeView(ownerKey: owner) })
        }
        if args.contains("-deeplink.freePlay") {
            return AnyView(NavigationStack { FreePlayView() })
        }
        if args.contains("-deeplink.dailyClearance") {
            return AnyView(NavigationStack { FreePlayView(entryMode: .dailyClearance) })
        }
        if args.contains("-deeplink.settings") {
            return AnyView(NavigationStack { SettingsView() })
        }
        // v51 simulator matrix: phone sign-in is intentionally unavailable from the
        // production login sheet, but the retained form still needs compact/iPad/Dark
        // responsive coverage. This route is launch-argument-only and cannot be
        // reached in a normal App launch.
        if args.contains("-v51.phoneLoginPreview") {
            return AnyView(PhoneLoginView())
        }
        if args.contains("-v51.activeTraining") {
            return AnyView(V34W5ActiveTrainingHost(drillId: "drill_c001"))
        }
        if args.contains("-v51.minimizedTraining") {
            return AnyView(V51MinimizedTrainingHost(elapsedSeconds: v51ElapsedSeconds(args)))
        }
        if args.contains("-v51.componentProbe") {
            return AnyView(V51ResponsiveComponentProbe())
        }
        if args.contains("-v51.sceneAiming2D") {
            return AnyView(
                NavigationStack {
                    SceneAimingView(initialCameraMode: .topDown2DRotated)
                }
            )
        }
        #if DEBUG && targetEnvironment(simulator)
        // The disk-backed account test needs the normal startup gate. The v54
        // shortcut constructs its tab root before bootstrap resolves the owner.
        if args.contains("-v53.authenticatedProfileFixture"), args.contains("-languagePilot.lesson"),
           ProcessInfo.processInfo.environment["CUEPHYS_LANGUAGE_TEST_STORE"] != nil {
            return nil
        }
        #endif
        if args.contains(where: { $0.hasPrefix("-v54.todayState=") }) {
            return AnyView(
                MainTabView(ownerKey: CurrentOwnerContext.shared.ownerKey)
                    .environmentObject(SubscriptionManager.shared)
            )
        }
        if let sourceState = args.first(where: { $0.hasPrefix("-v54.historySource=") })?
            .replacingOccurrences(of: "-v54.historySource=", with: ""),
           !sourceState.isEmpty {
            return AnyView(V54HistorySourceFixtureHost(sourceState: sourceState))
        }
        let planThreeArgs = ["-deeplink.planThree", "-planThree.twoBallDimmed",
                             "-planThree.twoBall", "-planThree.oneBall", "-planThree.cleared"]
        if planThreeArgs.contains(where: args.contains) {
            return AnyView(NavigationStack { PlanThreeView() })
        }
        // W2-9 evidence: toast chrome on a dark scene backdrop (UITest launch-arg only).
        if args.contains("-w29.toast.success") {
            return AnyView(w29ToastDemo(tone: .success, text: "已移回球库"))
        }
        if args.contains("-w29.toast.warning") {
            return AnyView(w29ToastDemo(tone: .warning, text: "按当前规则不能打 3 号球"))
        }
        if args.contains("-w29.dailyLimit") {
            return AnyView(
                ZStack {
                    Color.black.ignoresSafeArea()
                    BTDailyLimitGate(dailyLimit: TrainingProject.ordinaryFreeDailyLimit) {}
                        .padding(Spacing.lg)
                }
                .preferredColorScheme(.dark)
            )
        }
        if args.contains("-w29.skeleton") {
            return AnyView(
                ScrollView {
                    BTDrillListSkeleton()
                        .padding(.top, Spacing.xl)
                }
                .background(Color.btBG)
            )
        }
        if args.contains("-w29.emptyCTA") {
            return AnyView(
                BTEmptyState(
                    icon: "list.bullet.clipboard",
                    title: "还没有模版",
                    subtitle: "创建你自己的训练方案",
                    actionTitle: "新建模版",
                    actionStyle: .secondary,
                    action: {}
                )
                .background(Color.btBG)
            )
        }
        // v28 序列演示控件取证：直达试打页序列模式（动作库列表元素过多，
        // XCUI 逐卡查询在本机会 query timeout，故沿用既有深链绕过导航）。
        if let drillId = args.first(where: { $0.hasPrefix("-deeplink.tryout=") })?
            .replacingOccurrences(of: "-deeplink.tryout=", with: ""),
           let drill = DrillContentService.decodeDrillFromBundle(id: drillId) {
            let formation = DrillTryoutBoardStore.representative(for: drillId)
            return AnyView(NavigationStack {
                PositionPlayComposerView(sourceDrill: drill, tryoutFormation: formation)
            })
        }
        // v34 W4：直达动作详情（建议训练量逐球形取证）。
        if let drillId = args.first(where: { $0.hasPrefix("-deeplink.drillDetail=") })?
            .replacingOccurrences(of: "-deeplink.drillDetail=", with: ""),
           !drillId.isEmpty {
            return AnyView(NavigationStack {
                DrillDetailView(drillId: drillId)
            })
        }
        // v34 W5：直达计划详情（逐球形剂量明细取证）。
        if let planId = args.first(where: { $0.hasPrefix("-deeplink.planDetail=") })?
            .replacingOccurrences(of: "-deeplink.planDetail=", with: ""),
           !planId.isEmpty {
            return AnyView(NavigationStack {
                PlanDetailView(planId: planId)
                    .environmentObject(SubscriptionManager.shared)
                    .navigationDestination(for: TrainingRoute.self) { route in
                        if case .drillDetail(let drillId) = route {
                            DrillDetailView(drillId: drillId, ownerKey: CurrentOwnerContext.shared.ownerKey)
                        }
                    }
            })
        }
        // v34 W5：直达自由训练并预置一条动作（进度指示 / 分节 / 添加一组取证）。
        if let drillId = args.first(where: { $0.hasPrefix("-deeplink.activeTraining=") })?
            .replacingOccurrences(of: "-deeplink.activeTraining=", with: ""),
           !drillId.isEmpty {
            return AnyView(V34W5ActiveTrainingHost(drillId: drillId))
        }
        return nil
    }

    fileprivate static func v51ElapsedSeconds(_ args: [String]) -> Int {
        let raw = args.first(where: { $0.hasPrefix("-v51.elapsedSeconds=") })?
            .replacingOccurrences(of: "-v51.elapsedSeconds=", with: "")
        return max(0, Int(raw ?? "") ?? 6)
    }

    private static func w29ToastDemo(tone: BTToastTone, text: String) -> some View {
        ZStack {
            Color.black.ignoresSafeArea()
            Text("场景台面（toast 取证）")
                .font(.btHeadline)
                .foregroundStyle(.white.opacity(0.35))
            BTToastBanner(message: BTToastMessage(text, tone: tone))
        }
        .preferredColorScheme(.dark)
    }
}

/// v54 frozen-provenance evidence host. It creates one isolated in-memory
/// session only when a UI-test launch argument is present; production startup
/// and persisted stores cannot reach this path.
private struct V54HistorySourceFixtureHost: View {
    let sourceState: String

    @Environment(\.modelContext) private var modelContext
    @State private var sessionID: UUID?

    var body: some View {
        NavigationStack {
            if let sessionID {
                TrainingDetailView(sessionId: sessionID)
            } else {
                ProgressView("正在准备训练记录…")
            }
        }
        .task {
            guard sessionID == nil else { return }
            let session = TrainingSession()
            session.totalDurationMinutes = 38
            session.sourcePayloadVersion = 1
            session.sourceTitleSnapshot = sourceState == "official"
                ? "中袋直线出杆与底袋直线出杆" : "赛前热身模版"
            session.sourceSubtitleSnapshot = sourceState == "official" ? "基本功 · 第 1 阶段" : nil
            if sourceState == "official" {
                session.planId = "plan_beginner"
                session.sourceKind = TodayScheduleSourceKind.officialLesson
                session.sourceParentId = "plan_beginner"
                session.sourceId = "plan_beginner.stage01.lesson01"
                session.lessonId = "plan_beginner.stage01.lesson01"
            } else {
                session.sourceKind = TodayScheduleSourceKind.template
                session.sourceId = UUID().uuidString
            }

            let entry = DrillEntry(drillId: "drill_c012", drillNameZh: "中袋直线球")
            entry.sets = [DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 7)]
            session.drillEntries = [entry]
            modelContext.insert(session)
            try? modelContext.saveTrainingChanges()
            sessionID = session.id
        }
    }
}

/// v50 模拟器权限矩阵专用探针。只有显式 UI 测试启动参数才可到达，生产导航
/// 没有入口；请求仍由宿主 App 真实调用 Photos API，以便验证系统弹框和最终状态。
private struct V50PhotoPermissionProbeView: View {
    @State private var status = Self.label(
        for: PHPhotoLibrary.authorizationStatus(for: .addOnly)
    )

    var body: some View {
        VStack(spacing: 24) {
            Text("相册权限探针")
                .font(.title.bold())
            Text(status)
                .accessibilityIdentifier("v50.photoPermission.status")
            Button("请求相册权限") {
                Task {
                    let updated = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
                    status = Self.label(for: updated)
                }
            }
            .buttonStyle(.borderedProminent)
            .accessibilityIdentifier("v50.photoPermission.request")
        }
        .padding()
    }

    private static func label(for status: PHAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: return "相册权限：未决定"
        case .restricted: return "相册权限：受限制"
        case .denied: return "相册权限：已拒绝"
        case .authorized, .limited: return "相册权限：已允许"
        @unknown default: return "相册权限：未知"
        }
    }
}

/// UITest-only host：按计划模式装载单条动作（v34 W5）。
/// 走 `loadDrills` 的 `.plan` 路径，避免自由模式预置与 `.task` 竞态。
private struct V34W5ActiveTrainingHost: View {
    @StateObject private var viewModel: ActiveTrainingViewModel
    @State private var router = AppRouter()

    init(drillId: String) {
        let content = DrillContentService.decodeDrillFromBundle(id: drillId)
        let options = TrainingDoseResolver.formationOptions(forDrillId: drillId)
        let resolved = TrainingDoseResolver.resolve(content: content, formationOptions: options)
        let unit = DrillUnitLabel.label(
            category: content?.category ?? "",
            subcategory: content?.subcategory ?? ""
        )
        let item = TodayDrillItem(
            id: "uitest_\(drillId)",
            drillId: drillId,
            nameZh: content?.nameZh ?? drillId,
            phaseType: "focused",
            phaseZh: "专项训练",
            phaseIcon: "target",
            plannedSets: resolved.plannedSets,
            volumeText: resolved.volumeText(unitLabel: unit),
            isCompleted: false
        )
        _viewModel = StateObject(
            wrappedValue: ActiveTrainingViewModel(mode: .plan(drills: [item], planId: nil))
        )
    }

    var body: some View {
        ActiveTrainingView(viewModel: viewModel)
            .environment(router)
            .environmentObject(SubscriptionManager.shared)
            .accessibilityIdentifier("v34w5ActiveTrainingHost")
            .onAppear {
                viewModel.elapsedSeconds = RootView.v51ElapsedSeconds(ProcessInfo.processInfo.arguments)
            }
    }
}

/// v51 响应式矩阵入口：直接装载“已最小化训练 + 五 Tab”，避免依赖计时等待和点按竞态。
/// 仅显式测试参数可达，生产启动路径不变。
private struct V51MinimizedTrainingHost: View {
    let elapsedSeconds: Int
    @State private var router = AppRouter()
    @StateObject private var viewModel: ActiveTrainingViewModel

    init(elapsedSeconds: Int) {
        self.elapsedSeconds = elapsedSeconds
        let drillId = "drill_c001"
        let content = DrillContentService.decodeDrillFromBundle(id: drillId)
        let options = TrainingDoseResolver.formationOptions(forDrillId: drillId)
        let resolved = TrainingDoseResolver.resolve(content: content, formationOptions: options)
        let unit = DrillUnitLabel.label(
            category: content?.category ?? "",
            subcategory: content?.subcategory ?? ""
        )
        let item = TodayDrillItem(
            id: "v51_minimized_\(drillId)",
            drillId: drillId,
            nameZh: content?.nameZh ?? drillId,
            phaseType: "focused",
            phaseZh: "专项训练",
            phaseIcon: "target",
            plannedSets: resolved.plannedSets,
            volumeText: resolved.volumeText(unitLabel: unit),
            isCompleted: false
        )
        _viewModel = StateObject(
            wrappedValue: ActiveTrainingViewModel(
                // A made-up official plan ID is rejected by the production
                // content gate. This fixture supplies its real drills directly.
                mode: .plan(drills: [item], planId: nil)
            )
        )
    }

    var body: some View {
        MainTabView(ownerKey: "preview-owner")
            .environment(router)
            .onAppear {
                guard router.minimizedTrainingVM == nil else { return }
                viewModel.elapsedSeconds = elapsedSeconds
                router.minimizeTraining(viewModel)
                let args = ProcessInfo.processInfo.arguments
                if args.contains("-hud.destination=drill") {
                    router.trainingPath.append(TrainingRoute.drillDetail(drillId: "drill_c001"))
                } else if args.contains("-hud.destination=plan") {
                    router.trainingPath.append(TrainingRoute.planDetail(planId: "plan_beginner"))
                }
            }
    }
}

/// v51 响应式组件探针：用真实共享组件验证球库、长状态与 AX Chip 可达性。
/// 仅 UI 测试启动参数可达，不进入生产导航或持久化流程。
private struct V51ResponsiveComponentProbe: View {
    @State private var selectedChip = 0
    @State private var lastTappedBall = "none"

    private let longStatus = "第 12 个候选解 · 右上角袋 · 两库反射后保留完整状态语义"

    var body: some View {
        GeometryReader { proxy in
            let paletteWidth = ShotStageMetrics.paletteWidth(sceneSize: proxy.size)
            VStack(spacing: Spacing.xl) {
                BTSolverNavStatus(
                    title: "响应式组件探针",
                    statusText: longStatus
                )

                BTChipRow(
                    options: ["落区", "落点", "过点", "摆球"],
                    selection: $selectedChip,
                    scrollable: false
                )
                .frame(maxWidth: min(280, proxy.size.width - Spacing.xxl))

                BTReferenceBallPalette(
                    ballDiameter: ShotStageMetrics.paletteDiameter(sceneSize: proxy.size),
                    libraryWidth: paletteWidth,
                    isOnTable: { _ in false },
                    onTap: { key, _ in lastTappedBall = key }
                )

                Text("最后点击：\(lastTappedBall)")
                    .font(.btFootnote)
                    .foregroundStyle(.white)
                    .accessibilityIdentifier("v51.probe.lastTap")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .padding(.top, Spacing.xxxl)
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }
}

/// The temporary view belongs to this scene. It does not retain the guest sheet
/// or choose a global key window. Removing the observer cancels the pending check.
private struct MembershipDismissalObserver: UIViewRepresentable {
    let onReady: () -> Void

    func makeUIView(context: Context) -> Probe {
        let view = Probe()
        view.onReady = onReady
        return view
    }

    func updateUIView(_ view: Probe, context: Context) { view.onReady = onReady }

    final class Probe: UIView {
        var onReady: (() -> Void)?
        private var observation: Task<Void, Never>?

        override func didMoveToWindow() {
            super.didMoveToWindow()
            observation?.cancel()
            guard window != nil else { return }
            observation = Task { @MainActor [weak self] in
                while !Task.isCancelled, let root = self?.window?.rootViewController {
                    if root.presentedViewController == nil && root.transitionCoordinator == nil {
                        self?.onReady?()
                        return
                    }
                    do { try await Task.sleep(for: .milliseconds(50)) } catch { return }
                }
            }
        }
    }
}

#Preview("Light") {
    RootView()
        .environmentObject(FirstRunProfileFlow(defaults: UserDefaults(suiteName: "firstRun.preview")!, hasExistingData: true))
        .environmentObject(CurrentOwnerContext.shared)
        .environmentObject(AuthState())
        .environment(AppRouter())
        .environmentObject(SubscriptionManager.shared)
}

#Preview("Dark") {
    RootView()
        .environmentObject(FirstRunProfileFlow(defaults: UserDefaults(suiteName: "firstRun.preview")!, hasExistingData: true))
        .environmentObject(CurrentOwnerContext.shared)
        .environmentObject(AuthState())
        .environment(AppRouter())
        .environmentObject(SubscriptionManager.shared)
        .preferredColorScheme(.dark)
}

#if DEBUG
/// Explicit UI-test host with its own in-memory container. Mutations below use
/// actual SwiftData entries so the library's @Query/observation path is tested.
private struct V57PracticeCountFixtureHost: View {
    @State private var container = ModelContainerFactory.makeInMemoryContainer()
    @Environment(AppRouter.self) private var router
    @State private var session: TrainingSession?
    @State private var failure: String?
    private let owner = "guest:v57-library-fixture"

    var body: some View {
        @Bindable var router = router
        NavigationStack(path: $router.drillLibraryPath) {
            DrillListView(ownerKey: owner)
                .navigationDestination(for: String.self) { id in
                    DrillDetailView(drillId: id, ownerKey: owner)
                }
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("保存动作条目", action: appendEntry)
                            .accessibilityIdentifier("v57.saveEntry")
                        Button("删除动作条目", action: deleteEntry)
                            .accessibilityIdentifier("v57.deleteEntry")
                    }
                }
                .overlay(alignment: .top) {
                    if let failure { Text(failure).accessibilityIdentifier("v57.fixtureError") }
                }
        }
        .modelContainer(container)
        .task {
            guard session == nil else { return }
            let saved = TrainingSession(ownerKey: owner)
            container.mainContext.insert(saved)
            let countArgument = ProcessInfo.processInfo.arguments.first {
                $0.hasPrefix("-v57.practiceCount=")
            }?.replacingOccurrences(of: "-v57.practiceCount=", with: "")
            let initialCount = countArgument.flatMap(Int.init) ?? 0
            guard (0...1000).contains(initialCount) else {
                failure = "夹具次数超出范围"
                return
            }
            for _ in 0..<initialCount {
                let entry = DrillEntry(drillId: "drill_c026", drillNameZh: "厚球分离角控制")
                container.mainContext.insert(entry)
                saved.drillEntries.append(entry)
            }
            do {
                try container.mainContext.saveTrainingChanges()
                session = saved
            } catch { failure = "夹具保存失败：\(error)" }
        }
    }

    private func appendEntry() {
        guard let session else { failure = "夹具尚未准备"; return }
        let context = container.mainContext
        let entry = DrillEntry(drillId: "drill_c026", drillNameZh: "厚球分离角控制")
        context.insert(entry)
        session.drillEntries.append(entry)
        do { try context.saveTrainingChanges() }
        catch { failure = "保存动作条目失败：\(error)" }
    }

    private func deleteEntry() {
        guard let entry = session?.drillEntries.last else { return }
        let context = container.mainContext
        context.deleteTrainingModel(entry)
        do { try context.saveTrainingChanges() }
        catch { failure = "删除动作条目失败：\(error)" }
    }
}
#endif

private extension RootView {
    func welcomeTimeout(for destination: StartupProgress.Destination) -> Duration {
        // Normal dismissal follows AVPlayer's end event. Allow a short startup
        // margin beyond the three-second film without blocking entry on a decoder.
        if !reduceMotion { return .milliseconds(3350) }
        // Reduce Motion uses the original static welcome timing.
        guard case .home = destination, TableResourceCache.canPrimeRenderer else { return .seconds(2) }
        return .milliseconds(2250)
    }
}

#if DEBUG && targetEnvironment(simulator)
private struct BatchExtractionTestHost: View {
    // Rebuilding the root must not send a new pickerResetToken to the current step.
    @StateObject private var context = BatchAuthoringContext()

    var body: some View {
        NavigationStack { BatchBallExtractionView(context: context) }
    }
}
#endif
