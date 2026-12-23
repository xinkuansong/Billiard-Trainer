import SwiftUI

struct MainTabView: View {
    let ownerKey: String
    @Environment(AppRouter.self) private var router
    @Environment(\.cueLanguage) private var language
    #if DEBUG
    var liveReviewLaunchRequest: LiveReviewLaunchRequest? = nil
    #endif

    var body: some View {
        @Bindable var router = router
        TabView(selection: $router.selectedTab) {
            NavigationStack(path: $router.trainingPath) {
                TrainingHomeView(ownerKey: ownerKey)
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: TrainingRoute.self) { route in
                        trainingDestination(for: route)
                    }
            }
                .tabItem {
                    if let trainingIcon = BTTrainingIcon.renderForTabBar(
                        filled: router.selectedTab == .training
                    ) {
                        Label {
                            Text(language.text(.training))
                        } icon: {
                            Image(uiImage: trainingIcon)
                        }
                    } else {
                        Label(language.text(.training), systemImage: "circle")
                    }
                }
                .tag(AppTab.training)

            NavigationStack(path: $router.drillLibraryPath) {
                DrillListView(ownerKey: ownerKey)
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: String.self) { drillId in
                        DrillDetailView(drillId: drillId, ownerKey: ownerKey)
                    }
            }
                .tabItem {
                    systemTabLabel(for: .drillLibrary)
                }
                .tag(AppTab.drillLibrary)

            NavigationStack(path: $router.anglePath) {
                AngleHomeView()
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: AngleRoute.self) { route in
                        angleDestination(for: route)
                    }
            }
                .tabItem {
                    Label(language.text(.practice), systemImage: AppTab.angle.icon)
                }
                .tag(AppTab.angle)

            NavigationStack(path: $router.historyPath) {
                HistoryCalendarView(ownerKey: ownerKey)
                    .toolbar(.hidden, for: .navigationBar)
                    .navigationDestination(for: HistoryRoute.self) { route in
                        historyDestination(for: route)
                    }
            }
                .tabItem {
                    Label(language.text(.history), systemImage: AppTab.history.icon)
                }
                .tag(AppTab.history)

            ProfileTabRoot(ownerKey: ownerKey)
                .equatable()
                .tabItem {
                    systemTabLabel(for: .profile)
                }
                .tag(AppTab.profile)
        }
        .btTrainingPillOverlay(isPresented: router.isTrainingMinimized, includesTabBar: true,
                               position: router.minimizedTrainingVM?.minimizedPillPosition) {
            if let vm = router.minimizedTrainingVM {
                MinimizedTrainingChrome(viewModel: vm) {
                    router.resumeMinimizedTraining()
                }
            }
        }
        .fullScreenCover(item: $router.activeTrainingMode) {
            router.onTrainingDismissed()
            NotificationCenter.default.post(name: .didDismissActiveTraining, object: nil)
        } content: { _ in
            if let vm = router.activeTrainingVM {
                ActiveTrainingView(viewModel: vm)
            }
        }
        .task { TableResourceCache.shared.warmForEntry() }
        .alert(language.text(.trainingAccessTitle), isPresented: Binding(
            get: { router.trainingAccessError != nil },
            set: { if !$0 { router.trainingAccessError = nil } }
        )) {
            Button(language.text(.homeOK), role: .cancel) {}
        } message: {
            if let key = router.trainingAccessError { Text(language.text(key)) }
        }
        .onChange(of: router.selectedTab) { _, _ in warmTableAssetsForSelectedTab() }
        #if DEBUG
        .task {
            if let argument = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("-pro.route=") }) {
                let routes: [String: AngleRoute] = [
                    "mergeAngle": .sceneAiming2D, "mergeAim": .aimPointScene2D, "mergeAccuracy": .accuracy2D,
                    "mergeSeparation": .separationPractice2D, "kBall": .kBallPractice2D, "kick": .kickPractice2D, "bankPractice": .bankPractice2D, "defensePractice": .defensePractice2D, "mergeTwo": .twoBallPractice2D, "mergeThree": .threeBallPractice2D,
                    "mergeSeparation3D": .separationPractice3D, "mergeTwo3D": .twoBallPractice3D, "mergeThree3D": .threeBallPractice3D,
                    "separation": .separationAngleAtlas, "cushion": .cushionEnglishAtlas,
                    "scene3d": .sceneAiming3D, "aim3d": .aimPointScene3D, "snake": .snakePractice, "multiBall": .multiBallPractice, "multiBall3D": .multiBallPractice3D,
                    "composer": .positionPlayComposer, "solver": .positionPlaySolver, "photo": .ballExtraction,
                    "three": .planThree,
                    "bank": .bankShot, "diamond": .diamondSystem]
                if let route = routes[String(argument.dropFirst("-pro.route=".count))], router.anglePath.isEmpty {
                    router.selectedTab = .angle
                    router.anglePath.append(route)
                }
            }
            #if targetEnvironment(simulator)
            if let request = liveReviewLaunchRequest {
                router.applyLiveReviewLaunchOnce(request)
            }
            #endif
        }
        #endif
    }

    private func warmTableAssetsForSelectedTab() {
        switch router.selectedTab {
        case .training, .drillLibrary, .angle: TableResourceCache.shared.warmForEntry()
        default: break
        }
    }

    @ViewBuilder
    private func systemTabLabel(for tab: AppTab) -> some View {
        let title = language.text(tab.titleKey)
        let symbolName = router.selectedTab == tab ? tab.selectedIcon : tab.icon
        let renderedIcon = tab == .profile
            ? Self.renderProfileTabBarIcon(filled: router.selectedTab == tab)
            : Self.renderTabBarSymbol(named: symbolName)

        if let icon = renderedIcon {
            Label {
                Text(title)
            } icon: {
                Image(uiImage: icon)
            }
        } else {
            Label(title, systemImage: symbolName)
        }
    }

    /// TabView 会为 SF Symbol 自动建议 fill variant。先渲染成模板位图，才能严格保留
    /// 动作库 / 我的的空心未选中态，并由系统 tint 为选中态填充品牌绿。
    @MainActor
    private static func renderTabBarSymbol(named systemName: String, size: CGFloat = 25) -> UIImage? {
        let view = Image(systemName: systemName)
            .symbolVariant(.none)
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(.white)
            .frame(width: size, height: size)

        let renderer = ImageRenderer(content: view)
        renderer.scale = UIScreen.main.scale
        guard let uiImage = renderer.uiImage else { return nil }
        return uiImage.withRenderingMode(.alwaysTemplate)
    }

    @MainActor
    private static func renderProfileTabBarIcon(filled: Bool, size: CGFloat = 25) -> UIImage? {
        let view = BTProfileTabIcon(size: size, filled: filled)
            .frame(width: size, height: size)

        let renderer = ImageRenderer(content: view)
        renderer.scale = UIScreen.main.scale
        guard let uiImage = renderer.uiImage else { return nil }
        return uiImage.withRenderingMode(.alwaysTemplate)
    }

    @ViewBuilder
    private func trainingDestination(for route: TrainingRoute) -> some View {
        switch route {
        case .notes:
            TrainingNotesView(ownerKey: ownerKey)
                .cueBackFromUntitledTab(language, enabled: router.trainingPath.count == 1)
        case .manualTraining: ManualTrainingView(ownerKey: ownerKey)
        case .reminder:
            TrainingReminderView()
                .cueBackFromUntitledTab(language, enabled: router.trainingPath.count == 1)
        case .help: TrainingHelpView(ownerKey: ownerKey)
        case .dailyClearance:
            FreePlayView(entryMode: .dailyClearance)
        case .planList:
            PlanListView(ownerKey: ownerKey)
        case .planDetail(let planId):
            PlanDetailView(planId: planId, ownerKey: ownerKey)
        case .drillDetail(let drillId):
            DrillDetailView(drillId: drillId, ownerKey: ownerKey)
        case .customPlanBuilder:
            CustomPlanBuilderView()
        case .customPlanEdit(let planId):
            CustomPlanBuilderView(editingPlanId: planId)
        }
    }

    private func closeComposer() {
        let before = router.anglePath.count
        if before > 0 { router.anglePath.removeLast() }
        DailyLayoutProbe.record("navigation.composerClosed", ["before": before, "after": router.anglePath.count])
    }

    @ViewBuilder
    private func angleDestination(for route: AngleRoute) -> some View {
        // Separation owns its gate so an already committed stroke can finish before an entitlement change gates the next action.
        ProAccessGate(requiresPremium: route.requiresPremium && route != .separationPractice3D && route != .twoBallPractice3D && route != .threeBallPractice3D && route != .multiBallPractice3D) {
            authorizedAngleDestination(for: route)
        }
    }

    @ViewBuilder
    private func authorizedAngleDestination(for route: AngleRoute) -> some View {
        switch route {
        case .theoryIndex:
            TheoryIndexView()
        case .theoryPage(let pageID):
            theoryDestination(for: pageID)
                .cueBackFromUntitledTab(language)
        case .contactPointTable:
            ContactPointTableView()
                .cueBackFromUntitledTab(language)
        case .aimingPrinciple:
            AimingPrincipleView()
                .cueBackFromUntitledTab(language)
        case .aimingMethods:
            AimingMethodsView()
                .cueBackFromUntitledTab(language)
        case .aimingCorrection:
            AimingCorrectionView()
                .cueBackFromUntitledTab(language)
        case .spinAndEnglish:
            SpinAndEnglishView()
                .cueBackFromUntitledTab(language)
        case .separationAngleAtlas:
            SeparationAngleAtlasView()
        case .cushionEnglishAtlas:
            CushionEnglishAtlasView()
        case .pocketTolerance:
            PocketToleranceView()
        case .angleDynamic:
            AngleDynamicView()
        case .geometricQuiz:
            GeometricAngleQuizView()
                .cueBackFromUntitledTab(language, enabled: router.anglePath.count == 1)
                #if DEBUG
                .background {
                    // Older navigation bars replace the long English title with
                    // the system-language "Back". Keep the chapter name for AX.
                    if #unavailable(iOS 26.0), language == .english, router.anglePath.count == 2 {
                        CueLocalizedBackItem(label: language.text(.practiceHomeAiming))
                            .frame(width: 0, height: 0)
                    }
                }
                #endif
        case .multiBallPractice:
            MultiBallPracticeView()
        case .multiBallPractice3D:
            MultiBallPracticeView(is3D: true)
        case .snakePractice:
            SnakePracticeView()
        case .customFormationPractice:
            CustomFormationPracticeView(ownerKey: ownerKey)
        case .sceneAiming2D:
            // T-P18-48 拆两卡：同一 View 两个 route，视角固定、成绩分记。
            SceneAimingView(initialCameraMode: .topDown2DRotated)
        case .sceneAiming3D:
            SceneAimingView(initialCameraMode: .perspective3D)
        case .aimPointTraining:
            AimPointTrainingView()
                .cueBackFromUntitledTab(language)
        case .aimPointScene2D:
            AimPointSceneTrainingView(initialCameraMode: .topDown2DRotated)
        case .aimPointScene3D:
            AimPointSceneTrainingView(initialCameraMode: .perspective3D)
        case .threeBallPractice2D:
            ThreeBallPracticeView(is3D: false)
        case .threeBallPractice3D:
            ThreeBallPracticeView(is3D: true)
        case .kBallPractice2D: KBallPracticeView(is3D: false)
        case .masseJump: SpatialPracticeView()
        case .massePractice: SpatialQuizView(mode: .masse)
        case .jumpPractice: SpatialQuizView(mode: .jump)
        case .kickPractice2D: KickPracticeView(is3D: false)
        case .defensePractice2D: DefensePracticeView(is3D: false)
        case .bankPractice2D: BankPracticeView(is3D: false)
        case .twoBallPractice2D:
            TwoBallPracticeView(is3D: false)
        case .twoBallPractice3D:
            TwoBallPracticeView(is3D: true)
        case .separationPractice2D:
            SeparationPracticeView(is3D: false)
        case .separationPractice3D:
            SeparationPracticeView(is3D: true)
        case .accuracy2D:
            AccuracyPracticeView(is3D: false)
        case .accuracy3D:
            AccuracyPracticeView(is3D: true)
        case .ballFeel:
            BallFeelView()
                .cueBackFromUntitledTab(language)
        case .bankShot:
            BankShotView()
        case .diamondSystem:
            DiamondSystemView()
        case .shotSimulation:
            PositionPlayComposerView(cameraPolicy: .p01Replayable, onBack: closeComposer)
        case .positionPlayComposer:
            PositionPlayComposerView(cameraPolicy: .p01Replayable, onBack: closeComposer)
        case .freePlay:
            ContentUnavailableView {
                Label(language.text(.retiredPracticeTitle), systemImage: "info.circle")
            } description: {
                Text(language.text(.retiredPracticeBody)
                    .replacingOccurrences(of: "{practice}", with: language.text(.practiceHomeComposer)))
            }
        case .positionPlaySolver:
            SiluTrainerView()
        case .planThree:
            PlanThreeView()
        case .ballExtraction:
            BallExtractionView(ownerKey: ownerKey)
                .cueBackFromUntitledTab(language, enabled: router.anglePath.count == 1)
        case .batchDrillStudio:
            #if targetEnvironment(simulator)
            BatchDrillStudioView()
            #else
            EmptyView()
            #endif
        case .drillDetail(let drillId):
            DrillDetailView(drillId: drillId, ownerKey: ownerKey)
        }
    }

    /// 球理详情页注册表（v30 W0 骨架，W4 起 12 篇全部注册）。
    ///
    /// 每篇的上线状态**三处成对维护**：这里的 case、`TheoryCatalog` 同 id 的
    /// `isPublished`、以及测试侧上线清单（`TheoryCatalogTests.registeredPageIDs` +
    /// `V30W0TheoryIndexUITests.publishedPageIDs`）。
    /// 12 篇已全部有页，原先兜底未注册 id 的 `TheoryPagePlaceholderView` 已随之删除
    /// （v30 W4；再有新 id 时 switch 的穷尽性会强制补页，不会静默落兜底）。
    @ViewBuilder
    private func theoryDestination(for pageID: TheoryPageID) -> some View {
        switch pageID {
        // v30 W1 试点两篇 + W2 物理定理批四篇 + W3 战术定理批四篇 + W4 流程速查两篇。
        case .t01:
            TheoryT01View()
        case .t02:
            TheoryT02View()
        case .t03:
            TheoryT03View()
        case .t04:
            TheoryT04View()
        case .t05:
            TheoryT05View()
        case .t06:
            TheoryT06View()
        case .t07:
            TheoryT07View()
        case .t08:
            TheoryT08View()
        case .t09:
            TheoryT09View()
        case .t10:
            TheoryT10View()
        case .flow:
            TheoryFlowView()
        case .quickRef:
            TheoryQuickRefView()
        }
    }

    @ViewBuilder
    private func historyDestination(for route: HistoryRoute) -> some View {
        switch route {
        case .detail(let sessionId):
            TrainingDetailView(sessionId: sessionId, ownerKey: ownerKey)
        }
    }
}

/// 个人 Tab 使用真正的描边 / 填充双态，避免系统 `person` 在未选中时仍显示实心剪影。
private struct BTProfileTabIcon: View {
    let size: CGFloat
    let filled: Bool

    var body: some View {
        Canvas { context, canvasSize in
            let side = min(canvasSize.width, canvasSize.height)
            let origin = CGPoint(
                x: (canvasSize.width - side) * 0.5,
                y: (canvasSize.height - side) * 0.5
            )
            let color = Color.white
            let lineWidth = side * 0.075

            let headRect = CGRect(
                x: origin.x + side * 0.35,
                y: origin.y + side * 0.10,
                width: side * 0.30,
                height: side * 0.30
            )
            let head = Path(ellipseIn: headRect)

            var shoulders = Path()
            shoulders.move(to: CGPoint(x: origin.x + side * 0.13, y: origin.y + side * 0.90))
            shoulders.addCurve(
                to: CGPoint(x: origin.x + side * 0.87, y: origin.y + side * 0.90),
                control1: CGPoint(x: origin.x + side * 0.17, y: origin.y + side * 0.38),
                control2: CGPoint(x: origin.x + side * 0.83, y: origin.y + side * 0.38)
            )

            if filled {
                context.fill(head, with: .color(color))
                shoulders.addLine(to: CGPoint(x: origin.x + side * 0.13, y: origin.y + side * 0.90))
                shoulders.closeSubpath()
                context.fill(shoulders, with: .color(color))
            } else {
                let stroke = StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
                context.stroke(head, with: .color(color), style: stroke)
                context.stroke(shoulders, with: .color(color), style: stroke)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Subscribes to the live training VM so minimized chrome tracks rest + session clocks.
private struct MinimizedTrainingChrome: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var viewModel: ActiveTrainingViewModel
    let onTap: () -> Void

    var body: some View {
        BTFloatingIndicator(
            elapsedSeconds: viewModel.floatingIndicatorSeconds,
            title: language.text(.continueShort)
        ) {
            onTap()
        }
    }
}

#Preview("Light") {
    MainTabView(ownerKey: "preview-owner")
        .environment(AppRouter())
        .environmentObject(AuthState())
        .environmentObject(SubscriptionManager.shared)
}

#Preview("Dark") {
    MainTabView(ownerKey: "preview-owner")
        .environment(AppRouter())
        .environmentObject(AuthState())
        .environmentObject(SubscriptionManager.shared)
        .preferredColorScheme(.dark)
}

/// Keep parent selection/icon updates outside the profile's Query-owning view.
/// Account changes rebuild this boundary; ProfileView continues observing its
/// own account, query, subscription and navigation dependencies.
private struct ProfileTabRoot: View, Equatable {
    let ownerKey: String

    var body: some View {
        ProfileView(ownerKey: ownerKey)
    }
}
