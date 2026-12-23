import SwiftUI
import SwiftData
import SceneKit

/// 角度训练（T-P18-48 拆两卡）：单 View 由两个 route 以 `initialCameraMode`
/// 参数化——「2D 角度训练」俯视练几何判断 / 「3D 角度训练」站位练临场球感。
/// 页内不再提供 2D ⇄ 3D toggle；成绩按视角分记 `quizType`（scene2D / scene3D）。
/// 入口流程（T-P18-48）：点卡先弹完整训练设置（模式/类型）再开始，训练中三点菜单可换。
struct SceneAimingView: View {
    @Environment(\.cueLanguage) private var layoutLanguage
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var pageColorScheme
    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var subscriptionManager: SubscriptionManager
    @StateObject private var vm: AimingQuizViewModel
    @State private var showSubscription = false
    @State private var pendingRestart = false
    @State private var isScenePrepared = false
    @State private var preferredPlayerView: CameraRig.PlayerView = .thirdPerson

    /// Camera mode is fixed per route (2D top-down or 3D perspective).
    @State private var hasStarted = false
    private var usesPhone2DEntry: Bool { ScreenAnchoredCarpet.applies && !is3D }
    @State private var entryRendered = false
    @State private var cameraReadableFrame: CGRect?
    @State private var keypadProjector = TableProjector()
    @State private var resultTextInWindow: CGRect?
    @State private var configured = false
    @State private var portrait = false
    @State private var showMenu = false
    @State private var showGhostMenu = false
    @State private var editingControlLayout = false
    @State private var scenePausedBeforeLayout = false
    @State private var observingCamera = false
    @State private var pocketPreviewHeld = false
    @Environment(\.scenePhase) private var scenePhase
    @State private var windowControls = UIEdgeInsets.zero
    @State private var windowSafeArea = UIEdgeInsets.zero
    @State private var systemStatusVisible = false
    @State private var titleSize = CGSize(width: 60, height: 34)
    @StateObject private var fps = TableFPSReadoutState()
    @ObservedObject private var preferences = UserPreferences.shared
    @ObservedObject private var owner = CurrentOwnerContext.shared
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    private var preferencePage: TablePreferencePage { is3D ? .sceneAiming3D : .sceneAiming2D }
    private var pagePreferences: TablePreferenceSnapshot { tablePreferences.snapshot(for: preferencePage) }
    private func applyPagePreferences() {
        let next = pagePreferences
        if let previous = vm.scene.tablePreferences,
           previous.enabled(.view3D) != next.enabled(.view3D),
           is3D != next.enabled(.view3D) {
            guard !editingControlLayout, vm.switchTrainingView(to: next.enabled(.view3D)) else { return }
        }
        vm.scene.tablePreferencePage = preferencePage
        vm.scene.tablePreferences = next
        vm.scene.setTableGridVisible(pagePreferences.enabled(.grid))
    }
    private func togglePreference(_ field: TablePreferenceField) {
        tablePreferences.apply(field, value: pagePreferences.enabled(field) ? 0 : 1, to: preferencePage)
        applyPagePreferences()
    }
    private var cameraMode: AngleTrainingScene.CameraMode {
        is3D ? .perspective3D : (portrait ? .topDown2DRotated : .topDown2D)
    }

    init(initialCameraMode: AngleTrainingScene.CameraMode) {
        _vm = StateObject(wrappedValue: AimingQuizViewModel(limiter: .angleTraining, initial3D: initialCameraMode == .perspective3D))
    }

    private var controlLayoutBusy: Bool {
        observingCamera || vm.cameraTransitionBusy || vm.temporaryTopDownActive || vm.showSettings || vm.testFinished
            || vm.generationError != nil || vm.currentQuestion == nil || vm.isSaving
    }
    private var is3D: Bool { vm.cameraMode == .perspective3D }

    private var title: String { TrainingProject.angle.displayTitle(language: layoutLanguage) }
    private var showingTable: Bool { hasStarted && !vm.showSettings }

    var body: some View {
        ZStack {
            if !showingTable { settingsContent }
            else {
                quizTable
                    .modifier(TableEntryRenderObserver(rendered: $entryRendered, enabled: usesPhone2DEntry))
                    .background(Color.black.ignoresSafeArea())
            }
        }
        .alert(layoutLanguage.text(.sceneQuizGeneration), isPresented: Binding(get: { vm.generationError != nil }, set: { if !$0 { vm.generationError = nil } })) {
            Button(layoutLanguage.text(.practiceRegenerate)) { vm.nextQuestion() }
            Button(layoutLanguage.text(.sceneQuizAdjust)) { vm.showSettings = true }
            Button(layoutLanguage.text(.positionFinish)) { vm.finish() }
        } message: { Text(layoutLanguage.sceneQuizGenerationMessage(vm.generationError ?? "")) }
        .pocketPreviewShield(pocketPreviewHeld)
        .angleSaveErrorBanner(message: vm.canStartFreshCheckpoint ? nil : vm.saveErrorMessage) {
            vm.retryFailedSaves()
            if !hasStarted, vm.hasSavedSession { prepareScene(); vm.restoreSession(); hasStarted = true }
        }
        #if DEBUG
        .overlay(alignment: .topLeading) {
            if ProcessInfo.processInfo.arguments.contains("-trainingMerge.probe") {
                Color.clear.frame(width: 1, height: 1).accessibilityElement()
                    .accessibilityLabel("视图合并测试状态").accessibilityValue(vm.mergeDiagnostic)
                    .accessibilityIdentifier("angle.mergeState").allowsHitTesting(false)
            }
        }
        #endif
        .trainingBackgroundMusic()
        .preference(key: TrainingActivityPausedKey.self, value: editingControlLayout)
        .onChange(of: editingControlLayout) { _, editing in
            if editing {
                scenePausedBeforeLayout = vm.scene.isPaused
                vm.scene.isPaused = true
            } else {
                vm.scene.isPaused = scenePausedBeforeLayout
            }
        }
        .navigationTitle(showingTable ? title : layoutLanguage.text(.templateSettings))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(.hidden, for: .tabBar)
        .background {
            if hasStarted {
                DailyTableOrientation(landscape: !vm.showSettings, allowsTabletRotation: true, tableFrameReady: usesPhone2DEntry ? entryRendered : nil)
            }
        }
        .toolbar(!showingTable ? .visible : .hidden, for: .navigationBar)
        .statusBarHidden(showingTable && UIDevice.current.userInterfaceIdiom != .pad)
        .onChange(of: tablePreferences.revision) { _, _ in applyPagePreferences() }
        .onChange(of: vm.cameraTransitionBusy) { _, busy in if !busy { applyPagePreferences() } }
        .onChange(of: vm.isSaving) { _, busy in if !busy { applyPagePreferences() } }
        .onAppear {
            applyPagePreferences()
            guard !configured else { return }
            configured = true
            vm.quizTypeLabel = is3D ? "scene3D" : "scene2D"
            vm.configure(context: modelContext)
            if vm.hasSavedSession {
                prepareScene(); vm.restoreSession(); hasStarted = true
            } else { vm.run.configuration = .load(for: vm.quizTypeLabel) }
        }
        .onChange(of: vm.phase) { _, phase in
            if phase != .observing { vm.endTemporaryTopDown() }
        }
        .onDisappear {
            if editingControlLayout { vm.scene.isPaused = scenePausedBeforeLayout }
            observingCamera = false; vm.endTemporaryTopDown(); vm.saveDraft()
        }
        .onChange(of: scenePhase) { _, phase in if phase != .active { observingCamera = false; vm.endTemporaryTopDown(); vm.saveDraft() } }
        .onChange(of: owner.ownerKey) { _, _ in
            vm.ownerChanged(); vm.configure(context: modelContext); hasStarted = false
        }
        .onReceive(subscriptionManager.$isPremium) { premium in
            vm.limiter.isPremium = premium
        }
        // Each new question re-frames the aim line so the cue ball stays
        // pinned to its anchor and the target is visible past it.
        // K4：defer 到下一 runloop，避免 `advanceToNext` 先改 questionIndex
        // 触发本回调时 `nextQuestion()` 尚未 `applyBallLayout` → cueBallNode 偶发 nil
        // 早退，机位不复位（与成功走 enterAiming 的题形成忽近忽远）。
        .onChange(of: vm.questionIndex) { _, idx in
            DispatchQueue.main.async {
                applyAimingPoseForCurrentQuestion(reason: "onChange.questionIndex=\(idx)")
            }
        }
    }

    private func prepareScene() {
        guard !isScenePrepared else { return }
        vm.scene.configureReferenceTableRendering()
        vm.setupScene(initialCameraMode: cameraMode, enhanced: false, autoStart: false)
        isScenePrepared = true
    }

    private var quizTable: some View {
        GeometryReader { geo in
            let extraTop = UIDevice.current.userInterfaceIdiom == .pad ? max(0, windowSafeArea.top - geo.safeAreaInsets.top) : 0
            let extraBottom = UIDevice.current.userInterfaceIdiom == .pad ? max(0, windowSafeArea.bottom - geo.safeAreaInsets.bottom) : 0
            let size = CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing,
                              height: max(0, geo.size.height - extraTop - extraBottom))
            quizTemplate(size: size, safe: max(geo.safeAreaInsets.leading, geo.safeAreaInsets.trailing))
                .frame(width: geo.size.width + geo.safeAreaInsets.trailing, alignment: .leading)
                .padding(.top, extraTop).padding(.bottom, extraBottom)
                .offset(x: -geo.safeAreaInsets.leading)
                .ignoresSafeArea(.container, edges: .trailing)
        }
    }

    private func quizTemplate(size: CGSize, safe: CGFloat) -> some View {
        let side = max(4, safe)
        let keys = vm.currentQuestion == nil ? [] : ["_\(vm.targetBallNumber)"]
        let reservation = DailyLayoutMetrics.FoundationReservation(width: size.width - 2 * side,
            targetCount: 1, chineseEightBall: false, titleWidth: 92, actionWidth: 138,
            prefersSeparateRow: size.height > size.width || size.height >= 600,
            separateWidth: size.width > size.height && size.height < 600 ? size.width - 2 * (side + 68) : nil)
        let f = DailyLayoutMetrics.Foundation(size: size, leadingSafeArea: safe, trailingSafeArea: safe,
            halfLength: vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength,
            halfWidth: vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth,
            instrumentHeight: DailyLayoutMetrics.Controls.initialInstrumentHeight, palette: reservation)
        let plan = DailyLayoutMetrics.Palette(size: size, sideInset: side, table: f.table,
            targetCount: keys.count, chineseEightBall: false, obstacles: [
                CGRect(x: side + windowControls.left, y: 0, width: 44, height: 44),
                CGRect(x: side + windowControls.left + 32, y: (44 - titleSize.height) / 2,
                       width: 60, height: titleSize.height),
                CGRect(x: size.width - side - windowControls.right - 44, y: 0, width: 44, height: 44), f.left, f.right], capacityCount: 1,
            padPerspective: UIDevice.current.userInterfaceIdiom == .pad && is3D && !vm.temporaryTopDownActive)
        let titleWidth = BTTablePageTitleLayout.capacityWidth(title,
            maximumBallCount: 1, legacyWidth: 60,
            availableWidth: DailyLayoutMetrics.titleAvailableWidth(size: size, side: side,
                windowInsets: windowControls, table: f.table, palette: plan))
        let ppm = f.table.height / CGFloat(2 * (f.rotated
            ? (vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength)
            : (vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth)))
        return ZStack(alignment: .topLeading) {
            DailyTemplateHeader(size: size, safe: safe, foundation: f, plan: plan,
                targets: keys, chineseEightBall: false, titleWidth: titleWidth, titleHeight: titleSize.height,
                windowControlInsets: windowControls, fps: fps, showsDeviceStatus: !systemStatusVisible,
                title: {
                    HStack(spacing: -12) {
                        Button { dismiss() } label: {
                            Image(systemName: "chevron.left").font(.btTitle2)
                                .frame(width: 44, height: 44).contentShape(Rectangle())
                        }.accessibilityLabel(layoutLanguage.text(.back)).accessibilityIdentifier("angleTraining.back")
                        BTTablePageTitle(title, width: titleWidth, fitsLongText: true, maximumSingleLineUnits: 6)
                            .accessibilityIdentifier("training.pageTitle")
                            .background(GeometryReader { g in
                                Color.clear.preference(key: AngleQuizTitleSize.self, value: g.size)
                            })
                    }.fixedSize(horizontal: true, vertical: false)
                        .onPreferenceChange(AngleQuizTitleSize.self) { titleSize = $0 }
                }, actions: {
                    Button { showGhostMenu = false; showMenu = true } label: {
                        Image(systemName: BTIcon.menuCircle).font(.btTitle2)
                            .frame(width: 44, height: 44)
                            .background { BTHUDControlBackground(shape: Circle()) }
                    }.accessibilityLabel(layoutLanguage.text(.layoutMore)).accessibilityIdentifier("angleTraining.settings")
                }, ball: { key, diameter, height in
                    let selected = PositionPlayBall.number(for: key) == vm.targetBallNumber
                    PoolBallFace(key: key, diameter: diameter).opacity(BTBallPaletteState(.remaining, onTable: selected).opacity)
                        .overlay(Circle().stroke(selected ? BallRoleStyle.current.color : .clear, lineWidth: 2))
                        .frame(width: diameter + 2, height: height)
                        .accessibilityLabel(layoutLanguage.text(.tableNumberedBall).replacingOccurrences(of: "{number}", with: PositionPlayBall.shortLabel(for: key)))
                        .accessibilityValue(layoutLanguage.text(selected ? .sceneQuizTarget : .sceneQuizReference))
                        .accessibilityIdentifier("angleTraining.ball." + key)
                }, paletteMarker: { Color.clear.accessibilityElement().accessibilityLabel(layoutLanguage.text(.sceneQuizPalette)).accessibilityIdentifier("angleTraining.palette") })
                .background(DailyWindowControlInsets { controls, window, visible in
                    windowControls = controls; windowSafeArea = window; systemStatusVisible = visible
                }.allowsHitTesting(false))
            Color.clear.accessibilityElement().accessibilityLabel(layoutLanguage.text(.sceneQuizStage).replacingOccurrences(of: "{title}", with: title)).accessibilityIdentifier("angleTraining.stage")
                .frame(width: f.stage.width, height: f.stage.height)
                .background(GeometryReader { g in
                    Color.clear.preference(key: AngleQuizReadableFrame.self, value: g.frame(in: .global))
                })
                .position(x: f.stage.midX, y: f.stage.midY).allowsHitTesting(false)
            if is3D {
                observationColumn.controlLayoutGroup(.camera, enabled: vm.phase != .inputting).position(x: f.right.midX - f.right.width / 2 - 26, y: f.table.midY)
            }
            questionInformation.frame(width: f.left.width).controlLayoutGroup(.information).position(x: f.left.midX, y: f.table.midY)
            if vm.phase != .inputting && !vm.testFinished {
                BTTeachingInformationLayer(items: trainingInformation,
                    ballFrames: vm.phase == .showingResult ? projectedQuestionBalls : [],
                    permitsHorizontalClearance: true)
                    .environment(\.teachingTableLayout, BTTeachingPageLayout(stageSize: f.stage.size,
                        rotated: f.rotated, pointsPerMetre: ppm,
                        instruments: BTTeachingInstrumentLayout(foundation: f), spinPadPresented: false))
                    .frame(width: f.stage.width, height: f.stage.height)
                    .position(x: f.stage.midX, y: f.stage.midY)
                    .onPreferenceChange(BTCloseupProtectedFramesKey.self) { frames in
                        resultTextInWindow = frames.first { !$0.isEmpty }
                    }
            }
            BTTeachingPrimaryActionColumn(layout: BTTeachingInstrumentLayout(foundation: f)) { actionColumn }
                .controlLayoutGroup(.primary, enabled: vm.phase != .inputting)
                .frame(width: f.right.width, height: f.right.height, alignment: .top)
                .position(x: f.right.midX, y: f.right.midY)
            if vm.phase == .inputting, !vm.testFinished {
                let placement = keypadPlacement(stageWidth: f.stage.width)
                keypadOverlay.frame(width: placement.width).controlLayoutGroup(.keyboard)
                    .padding(.bottom, 8).padding(.trailing, size.width - f.stage.maxX + placement.trailingInset)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
            }
            if vm.testFinished {
                // Dim the cue and grid beneath the unboxed summary metrics.
                Color.black.opacity(0.76)
                summaryOverlay.frame(width: min(520, size.width - 16))
                    .position(x: size.width / 2, y: size.height / 2)
            } else if vm.limiter.isLimitReached && vm.currentQuestion == nil {
                BTDailyLimitGate(dailyLimit: vm.limiter.limit, onUnlock: { showSubscription = true }, compact: vm.phase == .showingResult)
                    .frame(width: min(400, f.stage.width)).position(x: f.stage.midX, y: f.stage.midY)
            }
            if showMenu {
                Button { showMenu = false } label: { Color.clear.contentShape(Rectangle()) }
                    .buttonStyle(.plain).accessibilityLabel(layoutLanguage.text(.tableCloseMenu)).accessibilityIdentifier("angleTraining.dismissMenu")
                ZStack(alignment: .topTrailing) {
                    DailyHUDMenuPanel(title: nil, items: quizSettingsItems,
                        availableSize: CGSize(width: size.width - 2 * side, height: size.height - DailyLayoutMetrics.Panels.top - 8),
                        onBack: { showMenu = false }, onClose: { showMenu = false }, grouping: .tableRoot)
                        .opacity(showGhostMenu ? 0 : 1).allowsHitTesting(!showGhostMenu).accessibilityHidden(showGhostMenu)
                    if showGhostMenu, let style = pagePreferences.ghostBallStyle {
                        DailyHUDMenuPanel(title: layoutLanguage.text(.tableGhost),
                            items: DailyHUDMenuItem.ghostBallChoices(style: style, disabled: controlLayoutBusy) { next in
                                tablePreferences.setGhostBallStyle(next, for: preferencePage)
                                vm.scene.tablePreferences?.ghostBallStyle = next
                            }, availableSize: CGSize(width: size.width - 2 * side, height: size.height - DailyLayoutMetrics.Panels.top - 8),
                            onBack: { showGhostMenu = false }, onClose: { showMenu = false },
                            fitsShortOptions: true, explanation: preferencePage.hudGhostReference(in: layoutLanguage))
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, DailyLayoutMetrics.Panels.top).padding(.trailing, side + windowControls.right)
            }
        }
        .frame(width: size.width, height: size.height)
        .background {
            // Keep one renderer alive: 2D clips to the measured central stage;
            // 3D continues to use the whole window behind the HUD.
            GeometryReader { viewport in
                let fullFrame = viewport.frame(in: .global)
                let renderFrame = is3D ? fullFrame : (cameraReadableFrame ?? fullFrame)
                sceneFullscreen
                    .frame(width: renderFrame.width, height: renderFrame.height)
                    .position(x: renderFrame.midX - fullFrame.minX,
                              y: renderFrame.midY - fullFrame.minY)
                    .opacity(is3D || cameraReadableFrame != nil ? 1 : 0)
                    .allowsHitTesting(!showMenu)
            }
            .ignoresSafeArea()
        }
        .background {
            if usesPhone2DEntry { ScreenAnchoredCarpet(style: preferences.roomStyle, pointsPerMetre: ppm, scene: vm.scene).ignoresSafeArea() }
            else if !is3D { DailyCarpetBackground(style: preferences.roomStyle, pointsPerMetre: ppm).ignoresSafeArea() }
        }
        .environment(\.colorScheme, .dark).environment(\.dailyHUDControls, true)
        .controlLayoutHost(page: preferencePage, mode: is3D ? .threeD : .twoD, size: size,
            leading: f.left, trailing: f.right, defaultFits: f.fits && plan.fits,
            obstacles: plan.controlLayoutProtectionFrames(table: f.table), busy: controlLayoutBusy,
            editing: $editingControlLayout, groupRegions: [.keyboard: .init(
                leading: CGRect(x: f.stage.minX, y: max(44, f.stage.minY), width: min(280, f.stage.width), height: max(1, size.height - 8 - max(44, f.stage.minY))),
                trailing: CGRect(x: f.stage.maxX - min(280, f.stage.width), y: max(44, f.stage.minY), width: min(280, f.stage.width), height: max(1, size.height - 8 - max(44, f.stage.minY))))],
            primaryTitle: vm.phase == .showingResult ? nextButtonTitle : layoutLanguage.text(.layoutAnswer), editorToolbarTop: plan.bottomY)
        #if DEBUG
        .background {
            if DailyLayoutProbe.enabled {
                Color.clear.accessibilityElement().accessibilityLabel(layoutLanguage.text(.freeStatus).replacingOccurrences(of: "{title}", with: title)).accessibilityIdentifier("angleTraining.layoutState")
                    .accessibilityValue(Text(verbatim: "run=\(vm.run.id);question=\(String(describing: vm.currentQuestion));index=\(vm.questionIndex);phase=\(vm.phase);input=\(vm.userInput);submitted=\(vm.run.submitted);answers=\(vm.run.firstAnswers.count);quiz=\(vm.quizTypeLabel);finished=\(vm.testFinished)"))
            }
        }
        #endif
        .onChange(of: size.height > size.width, initial: true) { _, rotated in
            portrait = rotated
            if !is3D { vm.setCameraMode(rotated ? .topDown2DRotated : .topDown2D) }
            showMenu = false
        }
        .onPreferenceChange(AngleQuizReadableFrame.self) { cameraReadableFrame = $0 }
        .sheet(isPresented: $showSubscription, onDismiss: {
            if pendingRestart && subscriptionManager.isPremium { vm.showSettings = true }
            pendingRestart = false
        }) { SubscriptionView().environmentObject(subscriptionManager) }
    }

    private var quizSettingsItems: [DailyHUDMenuItem] {
        var items: [DailyHUDMenuItem] = [.init(id: "angleTraining.display", title: layoutLanguage.text(.tableDisplay)),
         .init(id: "angleTraining.cameraMode", group: .table, title: layoutLanguage.text(.tableView), detail: is3D ? "3D" : "2D", segments: ["2D", "3D"],
            disabled: vm.isSaving || vm.cameraTransitionBusy || vm.temporaryTopDownActive || editingControlLayout,
            action: {
                let mode = !is3D
                if vm.switchTrainingView(to: mode) {
                    tablePreferences.apply(.view3D, value: mode ? 1 : 0, to: preferencePage)
                    if !mode { vm.setCameraMode(portrait ? .topDown2DRotated : .topDown2D) }
                }
            }),
         .init(id: "menu.tableGrid", group: .table, title: layoutLanguage.text(.settingsGrid), selected: pagePreferences.enabled(.grid), action: {
            togglePreference(.grid)
         }),
         .init(id: "controlLayout.open", group: .controls, title: layoutLanguage.text(.layoutOpen), detail: controlLayoutBusy ? layoutLanguage.text(.layoutBusy) : nil, disclosure: true,
            disabled: controlLayoutBusy, action: {
                guard !controlLayoutBusy else { return }
                showMenu = false; editingControlLayout = true
            }),
         .init(id: "angleTraining.trainingSettings", group: .practice, title: layoutLanguage.text(.templateSettings), disclosure: true, action: {
            showMenu = false; vm.showSettings = true
         }),
         .init(id: "angleTraining.finish", group: .practice, title: layoutLanguage.text(.positionFinish), action: { showMenu = false; vm.finish() }),
         .init(id: "angleTraining.coverage", group: .practice, title: vm.run.coverage(in: layoutLanguage))]
        if let style = pagePreferences.ghostBallStyle {
            items.append(.init(id: "menu.ghostBall", group: .diagram, title: layoutLanguage.text(.tableGhost), detail: style.hudSummary(in: layoutLanguage),
                disclosure: true, disabled: controlLayoutBusy, action: { showGhostMenu = true }))
        }
        return items.filter { $0.id != "controlLayout.open" || preferencePage.usesFreeControlLayout }
    }

    private var questionInformation: some View {
        Group {
            if vm.currentQuestion != nil { progressPill }
        }.accessibilityElement(children: .contain).accessibilityIdentifier("angleTraining.questionInfo")
    }

    private var trainingInformation: [BTTeachingInformation] {
        if vm.phase == .showingResult, let record = vm.lastRecord {
            return [.init(text: record.readout(in: layoutLanguage), kind: .readout, identifier: "angleTraining.result")]
        }
        return [.init(text: targetPocketPrompt, kind: .readout, identifier: "angleTraining.targetPocket")]
    }

    private var targetPocketPrompt: String {
        layoutLanguage.text(.sceneQuizPocket).replacingOccurrences(of: "{pocket}", with: targetPocketText)
    }

    // MARK: - 答题键盘浮层（G10：不改变 scene 高度）

    private var projectedQuestionBalls: [CGRect] {
        guard !is3D, !editingControlLayout, !vm.cameraTransitionBusy,
              let project = keypadProjector.project, let diameter = keypadProjector.ballDiameter else { return [] }
        return vm.scene.allBallNodes.values.compactMap { node -> CGRect? in
            guard !node.isHidden else { return nil }
            let center = vm.scene.visualCenter(of: node)
            guard let point = project(center), let d = diameter(center), d > 0 else { return nil }
            return CGRect(x: point.x - d/2, y: point.y - d/2, width: d, height: d)
        }
    }

    private func keypadPlacement(stageWidth: CGFloat) -> AngleKeypadPlacement {
        let frames = projectedQuestionBalls
        guard let index = vm.currentQuestion?.pocketIndex, let diameter = frames.first?.width else {
            return .init(width: min(280, stageWidth), trailingInset: 0)
        }
        let markers = AngleSceneCalculator.pocketMarkerPositions(surfaceY: vm.scene.surfaceY)
        var pocket: CGRect?
        if markers.indices.contains(index), let point = keypadProjector.project?(markers[index]) {
            let radius = diameter * CGFloat(AngleSceneCalculator.pocketDropRadius(index: index)
                                           / AngleSceneCalculator.ballRadius) / 2
            pocket = CGRect(x: point.x - radius, y: point.y - radius, width: 2 * radius, height: 2 * radius)
        }
        let custom = FreeControlLayoutStore.shared.values(page: preferencePage, mode: .twoD)
        return .resolve(stageWidth: stageWidth, ballFrames: frames, customized: !custom.isEmpty, pocket: pocket)
    }

    private var keypadOverlay: some View {
        NumericKeypadHUD(
            input: $vm.userInput,
            title: layoutLanguage.countText(.sceneQuizNumber, vm.questionIndex + 1),
            subtitle: layoutLanguage.text(.sceneQuizPocketInput).replacingOccurrences(of: "{pocket}", with: targetPocketText),
            compact: true,
            usesSceneStyle: true,
            onSubmit: { vm.submitAnswer() },
            onCancel: { vm.cancelAnswerInput() }
        )
        .environment(\.colorScheme, pageColorScheme)
        .transition(.move(edge: .trailing).combined(with: .opacity))
    }

    // MARK: - Scene (fullscreen)

    @ViewBuilder
    private var sceneFullscreen: some View {
        if isScenePrepared {
            AngleSceneView(
                scene: vm.scene,
                cameraMode: .constant(cameraMode),
                pocketDisplayOrientation: .init(portrait: portrait),
                interactionMode: interactionMode,
                // Landscape uses the same whole-table fitting as Daily Clearance.
                // World ball positions and the question's pocket index stay fixed.
                autoFitsLandscapeTable: !is3D,
                backgroundColor: is3D ? .black : .clear,
                onPocketTapped: nil, // The question owns the pocket.
                projector: is3D ? nil : keypadProjector,
                contentIsAnimating: vm.cameraTransitionBusy,
                fpsReadoutState: fps,
                twoViewReadableFrameInWindow: cameraReadableFrame,
                onCameraObservationBegan: {
                    if vm.scene.cameraRig?.twoViewMode == .thirdPerson { vm.markObservation() }
                    observingCamera = true
                    vm.beginCameraObservation()
                },
                onCameraObservationEnded: { observingCamera = false; vm.endCameraObservation() },
                onClothObservation: vm.phase == .observing ? { vm.markObservation() } : nil,
                onTemporaryTopDownDismiss: { vm.endTemporaryTopDown() },
                topDownContentRevision: vm.topDownContentRevision,
                usesStandardTemporaryTable: is3D,
                hidesDiagramAnnotations: vm.testFinished,
                diagramReadoutInWindow: vm.phase == .showingResult ? resultTextInWindow : nil
            )
            .clipped()
            .accessibilityIdentifier("angleTraining.scene")
        } else {
            // setupScene 会装载 USDZ 并建立大量 mesh/material。先在 renderer
            // 尚未连接时完成构建，再创建 SCNView；否则 iOS 17 iPad 上渲染线程
            // 可能与 C3D scene flush 并发访问半成品 mesh 而 EXC_BAD_ACCESS。
            Color.black
        }
    }

    /// 3D + observing: full pan/pinch so the user can swipe yaw and zoom
    /// between aim/observation poses.
    /// 2D + observing: taps only, mirroring `Scene2DAimingView` (the
    /// orthographic top-down is meant to be a fixed reference frame).
    /// inputting / showingResult: all gestures disabled so the keypad and
    /// result HUD aren't fighting touch events.
    private var interactionMode: AngleSceneView.InteractionMode {
        guard vm.phase == .observing, !showMenu, !editingControlLayout, !vm.showSettings, !vm.testFinished,
              !vm.isSaving else { return .none }
        return is3D ? .cameraControl : .tapsOnly
    }

    // MARK: - Question actions

    @ViewBuilder private var observationColumn: some View {
        if let rig = vm.scene.cameraRig {
            ShotPlayerCameraButtons(controlSpacing: 4, rig: rig,
                isEnabled: vm.phase != .inputting && !vm.showSettings && !showMenu
                    && vm.currentQuestion != nil && !vm.testFinished && !vm.isSaving,
                temporaryTopDownActive: vm.temporaryTopDownActive,
                onTemporaryTopDownBegan: { vm.markObservation(); vm.beginTemporaryTopDown(); vm.observeTemporaryView() },
                onTemporaryTopDownEnded: { vm.endTemporaryTopDown() },
                pocketPreview: vm.pocketPreviewControl(held: $pocketPreviewHeld,
                    enabled: !showMenu && !editingControlLayout && !observingCamera && vm.canAdvance
                        && !vm.showSettings && !vm.testFinished && !showGhostMenu && vm.phase != .inputting
                        && vm.currentQuestion != nil,
                    publicPocketOnly: true, didBegin: vm.markObservation),
                firstPersonAvailable: vm.permitsFirstPersonAddress,
                onSelect: { if $0 == .thirdPerson { vm.markObservation() }; requestPlayerView($0) })
        }
    }

    private var actionColumn: some View {
        VStack(spacing: Spacing.sm) {
            if vm.phase == .observing, !vm.testFinished, vm.currentQuestion != nil,
               !vm.isSaving {
                Button { vm.toggleAimingAssist() } label: {
                    Text(layoutLanguage.text(.sceneQuizAid))
                        .font(.btSubheadlineSemibold)
                        .frame(width: DailyLayoutMetrics.controlColumnWidth, height: DailyLayoutMetrics.controlColumnWidth)
                }
                .buttonStyle(DailyStrikeButtonStyle())
                .accessibilityIdentifier("angleTraining.assist")
                .accessibilityLabel(layoutLanguage.text(.layoutHint))
                .accessibilityValue(layoutLanguage.text(vm.showAimingAssist ? .sceneQuizOn : .sceneQuizOff))
                .freeControlItem("angle.assist", key: .layoutHint)
                primaryAction(layoutLanguage.text(.layoutAnswer)) { vm.openAnswerInput() }
                    .freeControlItem("angle.answer", key: .layoutAnswer)
            } else if vm.phase == .showingResult, !vm.testFinished {
                primaryAction(nextButtonTitle) { vm.advanceToNext() }
                    .freeControlItem("angle.next", key: .layoutNextQuestion)
            }
        }
        .frame(width: 60)
        .environment(\.colorScheme, .dark)
    }

    private func primaryAction(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.btSubheadlineSemibold)
                .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.center)
                .frame(width: DailyLayoutMetrics.controlColumnWidth, height: DailyLayoutMetrics.controlColumnWidth)
        }
        .buttonStyle(DailyStrikeButtonStyle())
        .accessibilityIdentifier("angleTraining.primaryAction")
        .disabled(!vm.canAdvance)
    }

    // MARK: - Top progress pill (observing / inputting)

    /// Angle prediction has no direction ruler; retain the same question/statistics ordering.
    private var progressPill: some View {
        VStack(spacing: Spacing.sm) {
            sideMetric(layoutLanguage.text(.positionQuestion), value: progressText)
            let metrics = SceneTrainingMetrics(samples: vm.run.firstAnswers, unit: "°")
            sideMetric(layoutLanguage.text(.sceneQuizRate), value: metrics.rate)
            sideMetric(layoutLanguage.text(.sceneQuizAnswer), value: layoutLanguage.sceneQuizAssistance(!vm.run.assistance.isEmpty))
            sideMetric(layoutLanguage.text(.historyMeanShort), value: metrics.mean)
            if vm.phase == .inputting {
                // Keep the target readable beside the keypad without moving any keys.
                Text(targetPocketPrompt)
                    .font(.btCaption2).foregroundStyle(.white)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("angleTraining.targetPocket")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.xs)

    }

    private func sideMetric(_ label: String, value: String, color: Color = .white) -> some View {
        VStack(spacing: 2) {
            Text(label).font(.btCaption2).foregroundStyle(.white.opacity(0.55))
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            Text(value).font(.btCaption.weight(.semibold)).foregroundStyle(color)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.85)
        }
    }

    private var progressText: String {
        if vm.isFreePractice || !vm.limiter.isPremium { return "\(vm.questionIndex + 1)" }
        return "\(vm.questionIndex + 1)/\(vm.totalQuestions)"
    }

    private var averageErrorText: String {
        guard !vm.sessionResults.isEmpty else { return "—" }
        return String(format: "%.1f°", vm.averageError)
    }

    private var targetPocketText: String {
        guard let question = vm.currentQuestion else { return "—" }
        return PocketDisplay.name(index: question.pocketIndex, orientation: .init(portrait: portrait), language: layoutLanguage)
    }

    private var nextButtonTitle: String {
        if vm.limiter.isLimitReached { return layoutLanguage.text(.sceneQuizSummary) }
        if vm.isFreePractice { return layoutLanguage.text(.sceneQuizNext) }
        if vm.questionIndex + 1 < vm.totalQuestions, !vm.limiter.isLimitReached {
            return layoutLanguage.text(.sceneQuizNext)
        }
        return layoutLanguage.text(.sceneQuizSummary)
    }

    // MARK: - Settings page

    // Keep the training model alive while the settings replace the table.

    private var settingsContent: some View {
        SceneTrainingSettings(route: is3D ? "scene3D" : "scene2D", configuration: vm.run.configuration,
            restarting: hasStarted, recoveryIssue: vm.canStartFreshCheckpoint ? .readFailed : nil,
            onRetryRecovery: {
                vm.retryFailedSaves()
                if !hasStarted, vm.hasSavedSession { prepareScene(); vm.restoreSession(); hasStarted = true }
            }, onNewRecovery: vm.canStartFreshCheckpoint ? { vm.beginNewCheckpoint() } : nil,
            onStart: { configuration, questions in
                prepareScene()
                guard vm.startTest(configuration: configuration, questions: questions) else { return }
                hasStarted = true; vm.showSettings = false
                applyAimingPoseForCurrentQuestion(reason: "settingsConfirm")
            }, onCancel: {
                if hasStarted { vm.showSettings = false } else { dismiss() }
            })
    }

    private var summaryOverlay: some View {
        SceneTrainingSummary(samples: vm.run.firstAnswers, unit: "°", onClose: { dismiss() }, onRestart: {
            vm.limiter.refreshDay()
            if !subscriptionManager.isPremium && vm.limiter.isLimitReached { pendingRestart = true; showSubscription = true }
            else { vm.showSettings = true }
        })
    }

    // MARK: - Camera framing helpers

    /// Reframe each new question with the selected player view and its new cue → target line.
    private func applyAimingPoseForCurrentQuestion(reason: String = "unspecified") {
        guard cameraMode == .perspective3D else {
            #if DEBUG
            print("[SceneAiming.applyAimingPose] skip reason=\(reason) (not perspective3D)")
            #endif
            return
        }
        guard let cueBall = vm.scene.cueBallNode else {
            // K4 复现路径：早退不复位 → 保住上一题 zoom（常为近景「正常」）。
            #if DEBUG
            print("[SceneAiming.applyAimingPose] EARLY_RETURN cueBallNode==nil reason=\(reason) qIndex=\(vm.questionIndex) zoom=\(vm.scene.cameraRig?.zoom ?? -1)")
            #endif
            return
        }
        guard let dir = vm.currentPlayerAim else { return }
        #if DEBUG
        print(String(format:
            "[SceneAiming.applyAimingPose] ENTER reason=%@ qIndex=%d cue=(%.3f,%.3f,%.3f) dir=(%.3f,%.3f) prevZoom=%.2f",
            reason, vm.questionIndex,
            cueBall.position.x, cueBall.position.y, cueBall.position.z,
            dir.x, dir.z, vm.scene.cameraRig?.zoom ?? -1))
        #endif
        // A new question hides the cue: reset its reference so the prior ball layout cannot leak.
        vm.scene.cameraRig?.updateCuePose(strike: cueBall.position, aim: dir, elevation: 0.05, cue: cueBall.position)
        requestPlayerView(preferredPlayerView)
    }

    private func requestPlayerView(_ view: CameraRig.PlayerView) {
        guard is3D else { return }
        preferredPlayerView = view
        vm.requestPlayerView(view, resetThirdPerson: view == .thirdPerson)
    }

}

#Preview("2D · Light") {
    NavigationStack {
        SceneAimingView(initialCameraMode: .topDown2DRotated)
            .modelContainer(ModelContainerFactory.makeInMemoryContainer())
            .environmentObject(SubscriptionManager.shared)
    }
    .preferredColorScheme(.light)
}

#Preview("3D · Dark") {
    NavigationStack {
        SceneAimingView(initialCameraMode: .perspective3D)
            .modelContainer(ModelContainerFactory.makeInMemoryContainer())
            .environmentObject(SubscriptionManager.shared)
    }
    .preferredColorScheme(.dark)
}

private struct AngleQuizTitleSize: PreferenceKey {
    static let defaultValue = CGSize(width: 60, height: 34)
    static func reduce(value: inout CGSize, nextValue: () -> CGSize) { value = nextValue() }
}

private struct AngleQuizReadableFrame: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) { value = nextValue() ?? value }
}

extension AimingQuizViewModel.AnswerRecord {
    func readout(in language: CueLanguage) -> String {
        language.text(.sceneQuizResult)
            .replacingOccurrences(of: "{answer}", with: String(Int(userAngle)))
            .replacingOccurrences(of: "{actual}", with: String(Int(question.actualAngle.rounded())))
            .replacingOccurrences(of: "{error}", with: String(format: "%.1f", error))
    }
}
