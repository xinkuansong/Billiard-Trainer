import SwiftUI
import Combine
import SceneKit

private final class FreePlayPageUpdates: ObservableObject {
    let model: PositionPlayViewModel
    let objectWillChange: ObservableObjectPublisher
    private var observation: AnyCancellable?

    @MainActor init(_ model: PositionPlayViewModel, daily: Bool = false) {
        self.model = model
        // All other hosts keep observing the model's original publisher directly.
        guard daily else {
            objectWillChange = model.objectWillChange
            return
        }
        objectWillChange = ObservableObjectPublisher()
        observation = model.objectWillChange.sink { [weak self] _ in
            guard let self else { return }
            if self.model.consumeDailyAimUpdate() { return }
            self.objectWillChange.send()
        }
    }
}

// Only the gain depends on the moving free aim. Preserve the wheel's identity and
// its own locked gain, gesture state, ruler and haptic feedback.
private struct LiveAimWheel<Content: View>: View {
    @ObservedObject var model: PositionPlayViewModel
    let content: (Float) -> Content

    var body: some View {
        let gain = model.breakRunner?.aimWheelDegreesPerPoint ?? model.aimWheelDegreesPerPoint
        content(gain)
    }
}

enum FreePlayEntryMode {
    case standard
    case dailyClearance
    case shotSimulation
    case snakePractice
    case multiBallPractice
}

/// 自由击球（条 15 / ADR-P18-01 拆页）：球库 + 开球 + 对局的独立页面。
///
/// 与「自由走位」（编排台）的分工：自由走位 = 纯摆球/编排推演（无开球）；
/// 自由击球 = 从开球开始的完整对局体验。开球按钮状态机（条 15.8/15.9）：
/// 开球 → 开球中 → 重开（换 seed 重摆）；停稳后点「完成」才送入击打阶段。
///
/// 布局（问题集合 v3 §S1 基准页）：控件相对**屏幕内实际球桌矩形**贴边定位
/// （`ShotStageProxy`，G3–G11），顶栏/底栏高度固定 ⇒ 球桌尺寸严格锁定不抖动（G10）。
struct FreePlayView: View {
    // Resolve the shared page's nested generic view metadata once without
    // instantiating a view, a StateObject or any training session.
    nonisolated static let entryBodyType: any View.Type = Body.self

    // Resolve opaque result types only. The closures are never called, so
    // this cannot read StateObject, create an editor, or start a game.
    private nonisolated static func entryType<Content: View>(
        _ describe: @MainActor (FreePlayView) -> Content
    ) -> any View.Type { Content.self }

    nonisolated static let entryContentTypes: [any View.Type] = [
        entryType { $0.coreBody },
        entryType { $0.pageBody },
        entryType { $0.tablePageBody },
        entryType { $0.dailyLandscapeBody(size: .zero, leadingSafeArea: 0, trailingSafeArea: 0) },
        entryType { $0.sceneContainer() },
        PositionPlayComposerView.Body.self
    ]

    @Environment(\.cueLanguage) private var layoutLanguage
    @State private var showsPlacementHint = false
    @State private var positionScoreDetail: String?
    let entryMode: FreePlayEntryMode
    private var multiBallIs3D = false
    @EnvironmentObject private var subscription: SubscriptionManager
    private let editor: PositionPlayEditorConfiguration?
    private var isFormationEditor: Bool { formation?.isTemplateEditor == true }
    private var formation: CustomFormationSession? { editor?.formation }

    @StateObject private var pageUpdates: FreePlayPageUpdates
    private var vm: PositionPlayViewModel { pageUpdates.model }
    @StateObject private var dailyController = DailyClearanceController()
    @StateObject private var snakeController = SnakePracticeController()
    @StateObject private var multiBallController = MultiBallPracticeController()
    private var rackController: any RackPracticeControlling { isMultiBall ? multiBallController : snakeController }
    private var rackPrefix: String { isMultiBall ? "multiBall" : "snake" }
    @ObservedObject private var trainingOwner = CurrentOwnerContext.shared
    @ObservedObject private var preferences = UserPreferences.shared
    @ObservedObject private var tablePreferences = TablePreferencesStore.shared
    @ObservedObject private var freeControlLayouts = FreeControlLayoutStore.shared
    private var preferencePage: TablePreferencePage {
        if let formation { return formation.isTemplateEditor ? .customFormationEditor : .customFormationPractice }
        if isMultiBall { return is3D ? .multiBallPractice3D : .multiBallPractice }
        if isSnake { return .snakePractice }
        if isTryoutPage { return .drillTryout }
        if isEditor { return .composer }
        if isDailyClearance { return .dailyClearance }
        return isShotSimulation ? .shotSimulation : .freePlay
    }
    private var usesSharedMenuGroups: Bool { isEditor || isRackPractice }
    private var preservesRootMenu: Bool { isDailyClearance || usesSharedMenuGroups }
    private var hasRecommendationPreference: Bool {
        switch preferencePage {
        case .dailyClearance, .multiBallPractice, .multiBallPractice3D, .customFormationPractice, .composer: return true
        default: return false
        }
    }
    private var preservesPersonalControlLayout: Bool {
        preferencePage.usesFreeControlLayout && (editingControlLayout ||
            !freeControlLayouts.values(page: preferencePage, mode: is3D ? .threeD : .twoD).isEmpty)
    }
    private var pagePreferences: TablePreferenceSnapshot {
        var value = tablePreferences.snapshot(for: preferencePage)
        if editor?.allowsSeparationAssist == false { value.values[.separation] = 0 }
        return value
    }
    private func setPagePreference(_ field: TablePreferenceField, _ value: Double) {
        tablePreferences.apply(field, value: value, to: preferencePage)
        applyPagePreferences()
    }
    private func applyPagePreferences() {
        guard hasAppeared, !editingControlLayout, !vm.isPlaying, !vm.isSequencePlaying, vm.breakRunner?.isBusy != true, !isTemporaryTopDown, !vm.shotControlsBusy else { return }
        let next = pagePreferences
        let previous = vm.scene.tablePreferences
        if isMultiBall, let previous, previous.enabled(.view3D) != next.enabled(.view3D),
           is3D != next.enabled(.view3D) {
            guard !controlLayoutBusy, multiBallController.switchTrainingView(to: next.enabled(.view3D)) else { return }
            _ = ShotPlayCamera.setMode(next.enabled(.view3D) ? .perspective3D : .topDown2D, on: vm)
        }
        vm.scene.tablePreferencePage = preferencePage
        vm.scene.tablePreferences = next
        if !isMultiBall, previous?.enabled(.view3D) != next.enabled(.view3D) {
            _ = ShotPlayCamera.setMode(next.enabled(.view3D) ? .perspective3D :
                (dailyPortrait ? .topDown2DRotated : .topDown2D), on: vm)
        }
        vm.scene.setTableGridVisible(next.enabled(.grid))
        vm.hides3DShotAssists = !next.enabled(.shows3DTrajectory)
        if previous?.trajectoryDetail != next.trajectoryDetail || previous?.enabled(.separation) != next.enabled(.separation) {
            vm.refreshShotAssistVisibility()
        }
    }
    @Environment(\.colorScheme) private var pageColorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var confirmsCheckpointExit = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale
    @ScaledMetric(relativeTo: .body) private var resultActionHeight: CGFloat = 44
    @State private var hasAppeared = false
    @State private var pocketPreviewHeld = false

    private var pocketPreview: PocketPreviewControl? {
        guard playerCameraPolicy == .p01Replayable, preferencePage.supportsPocketPreview else { return nil }
        let available = !editingControlLayout && !showSpinPad && dailyPresentation == nil
            && !dailyDecisionActive && !dailyAimWheelIsDragging && !layoutBallDragging && !layoutAimDragging
            && draggingKey == nil && !showClearTableConfirm && editor?.layoutEditingBlocked != true
            && formation?.isPicking != true && formation?.swapMode != true
            && (!isDailyClearance || (dailyController.phase == .playing && dailyController.cuePlacement == .none))
            && (!isRackPractice || rackController.canStrike)
            && (!isMultiBall || !multiBallController.isPlanning ||
                (multiBallController.currentTarget == vm.selectedTargetKey &&
                 multiBallController.currentSelection.pocket == vm.selectedPocketIndex))
        return .init(held: $pocketPreviewHeld, line: available ? vm.pocketPreviewLine : nil, begin: vm.beginPocketPreview)
    }
    @State private var dailyAimWheelIsDragging = false
    @State private var daily3DDiagnostics: Daily3DRenderDiagnostics?
    @State private var showSpinPad = false
    @State private var editingControlLayout = false
    @State private var scenePausedBeforeLayout = false
    @State private var layoutBallDragging = false
    @State private var layoutAimDragging = false
    private var controlLayoutBusy: Bool {
        (vm.isPlaying && !(sequenceReadOnly && vm.isSequencePaused))
        || vm.isSequencePlaying || vm.shotControlsBusy || vm.cameraTransitionBusy
        || vm.isPowerDragging || dailyAimWheelIsDragging || isTemporaryTopDown
        || draggingKey != nil || layoutBallDragging || layoutAimDragging || dailyDecisionActive
        || dailyController.isAutomaticallyBreaking || vm.breakRunner?.isBusy == true
        || !dailyController.breakChoices.isEmpty || isDailyResult || manualBreakNeedsConfirmation
        || showClearTableConfirm || rackController.showSettings || editor?.layoutEditingBlocked == true
        || formation?.showSave == true || formation?.showClear == true || formation?.showRestart == true
        || formation?.swapMode == true || formation?.guide.isPicking == true
    }
    @State private var dailyPresentation: DailyHUDPresentation?
    @AccessibilityFocusState private var dailyMoreFocused: Bool
    private var showSpinTransparency: Bool {
        get { dailyPresentation == .transparency }
        nonmutating set { dailyPresentation = newValue ? .transparency : nil }
    }
    private var showDailyRerackConfirm: Bool { dailyPresentation == .rerack }
    @State private var showSnakeRestartConfirm = false
    private var snakeDecisionActive: Bool { isRackPractice && (showSnakeRestartConfirm || rackController.showFailureChoice) }
    private var dailyDecisionActive: Bool { dailyPresentation?.isDecision == true || snakeDecisionActive }
    @State private var showBreakPicker = false
    @AppStorage("composer.breakGameBallCount") private var breakGameBallCount = 15

    #if DEBUG
    @State private var dailyHeaderAuditStep = 0
    @State private var cameraPreviewProfile: CameraRig.DailyPreviewProfile = .classic
    @State private var cameraPreviewScenario = 0
    @State private var cameraPreviewSteady = false
    @State private var cameraPreviewExpanded = true
    private var showsCameraPreview: Bool {
        isDailyClearance && ProcessInfo.processInfo.arguments.contains("-dailyClearance.cameraPreview")
    }
    private var cameraReviewScenario: Int? {
        guard isDailyClearance, let argument = ProcessInfo.processInfo.arguments.first(where: {
            $0.hasPrefix("-dailyClearance.cameraScenario=")
        }), let index = Int(argument.components(separatedBy: "=").last ?? ""),
              (0..<Self.cameraPreviewScenarioNames.count).contains(index) else { return nil }
        return index
    }
    #endif

    @State private var projector = TableProjector()
    @State private var draggingKey: String?
    @State private var dragLocation: CGPoint = .zero
    @State private var dragOverTable = false
    @State private var sceneFrame: CGRect = .zero
    @State private var paletteFrame: CGRect = .zero

    private var usesPhone2DEntry: Bool { ScreenAnchoredCarpet.applies && !is3D }
    @State private var entryRendered = false
    @State private var dailyCameraReadableFrame: CGRect?
    @State private var dailyResultNoticeSize = CGSize.zero
    @State private var dailyResultCardTop: CGFloat?
    @State private var dailyPortrait = false
    private var pocketOrientation: PocketDisplay.Orientation { .init(portrait: dailyPortrait) }
    @State private var dailyCameraControlStackHeight: CGFloat = 188
    @State private var dailyHeaderTitleWidths: [Int: CGFloat] = [:]
    @State private var dailyHeaderTitleHeight: CGFloat = 44
    @State private var dailyWindowControlInsets = UIEdgeInsets.zero
    @State private var dailyWindowSafeAreaInsets = UIEdgeInsets.zero
    @State private var dailySystemStatusVisible = true
    // State owns the model; only DailyStatusCluster observes its once-per-second publications.
    @State private var dailyFPSReadout = TableFPSReadoutState()
    @State private var dailyInstrumentHeight = DailyLayoutMetrics.Controls.initialInstrumentHeight
    @State private var dailyStrikeFrame: CGRect?
    @State private var controlLayoutProtectedFrames: [CGRect] = []
    @StateObject private var ruleNotices = BTRuleNoticeCenter()
    @State private var toast: BTToastMessage?
    @State private var showClearTableConfirm = false

    // 规则对局（条 15.10）：开球「完成」后按玩法启用引擎；引擎只做裁决与轮转提示，
    // 台面操作仍全开放（单机一人扮两方，自由球=用户自行拖母球）。
    @StateObject private var rulesSession = FreePlayRulesSession()
    private var rules: (any BilliardRulesEngine)? {
        get { rulesSession.rules }
        nonmutating set { rulesSession.rules = newValue }
    }
    @State private var pendingGame: RackGame?
    private var rulingText: String {
        get { rulesSession.rulingText }
        nonmutating set { rulesSession.rulingText = newValue }
    }
    private var scoreboardText: String {
        get { rulesSession.scoreboardText }
        nonmutating set { rulesSession.scoreboardText = newValue }
    }
    private var currentPlayerLabel: String {
        get { rulesSession.currentPlayerLabel }
        nonmutating set { rulesSession.currentPlayerLabel = newValue }
    }

    /// G10：顶栏 / 底栏固定高度 ⇒ scene 区域高度恒定 ⇒ 球桌渲染尺寸锁定。
    private static let topRowHeight = ShotStageMetrics.topRowHeight
    private static let bottomBarHeight = ShotStageMetrics.BottomBarHeight.composer.rawValue

    init(entryMode: FreePlayEntryMode = .standard) {
        self.entryMode = entryMode
        self.editor = nil
        self._pageUpdates = StateObject(wrappedValue: FreePlayPageUpdates(PositionPlayViewModel(trajectoryWidths: .interactiveTable, liveEntry: true), daily: entryMode == .dailyClearance))
    }

    init(multiBallConfiguration: MultiBallConfiguration, is3D: Bool = false) {
        self.multiBallIs3D = is3D
        self.entryMode = .multiBallPractice
        self.editor = nil
        self._pageUpdates = StateObject(wrappedValue: FreePlayPageUpdates(PositionPlayViewModel(trajectoryWidths: .interactiveTable, liveEntry: true)))
        self._multiBallController = StateObject(wrappedValue: MultiBallPracticeController(configuration: multiBallConfiguration, is3D: is3D))
    }

    init(snakeConfiguration: SnakePracticeConfiguration) {
        self.entryMode = .snakePractice
        self.editor = nil
        self._pageUpdates = StateObject(wrappedValue: FreePlayPageUpdates(PositionPlayViewModel(trajectoryWidths: .interactiveTable, liveEntry: true)))
        self._snakeController = StateObject(wrappedValue: SnakePracticeController(configuration: snakeConfiguration))
    }

    init(editorModel: PositionPlayViewModel, editor: PositionPlayEditorConfiguration) {
        self.entryMode = .standard
        self.editor = editor
        self._pageUpdates = StateObject(wrappedValue: FreePlayPageUpdates(editorModel))
    }

    private var playerCameraPolicy: ShotCameraPolicy {
        editor?.cameraPolicy ?? .p01Replayable
    }

    private var isSnake: Bool { entryMode == .snakePractice }
    private var isMultiBall: Bool { entryMode == .multiBallPractice }
    private var isRackPractice: Bool { isSnake || isMultiBall }
    private var isDailyClearance: Bool { entryMode == .dailyClearance }
    private var isShotSimulation: Bool { entryMode == .shotSimulation }
    private var isStandard: Bool { entryMode == .standard && editor == nil }
    private var isEditor: Bool { editor != nil }
    private var isManualBreakPage: Bool { isStandard || (isEditor && formation == nil) }
    private var usesUnifiedBreakControls: Bool { isEditor && !isTryoutPage && formation == nil }
    private var editablePalette: Bool { isShotSimulation || isEditor }
    private var isTryoutPage: Bool { editor?.isTryout == true }
    private var sequenceReadOnly: Bool { isEditor && vm.isSequenceMode }
    private var usesCoreTemplate: Bool { true }
    private var isDailyResult: Bool {
        isDailyClearance && (dailyController.isCompleted || dailyController.phase == .failed)
    }
    private var is3D: Bool { vm.cameraMode == .perspective3D }
    private var isDaily2D: Bool { usesCoreTemplate && !is3D }
    private var pageTitle: String {
        if isMultiBall { return layoutLanguage.text(.sceneMultiBall) }
        if isSnake { return layoutLanguage.text(.proBenefitSnake) }
        if let editor { return editor.title }
        if isShotSimulation { return layoutLanguage.text(.practiceHomeComposer) }
        return layoutLanguage.text(isDailyClearance ? .homeRunout : .freePracticeTitle)
    }

    private var page3DHidden: Bool {
        get { !pagePreferences.enabled(.shows3DTrajectory) }
        nonmutating set { setPagePreference(.shows3DTrajectory, newValue ? 0 : 1) }
    }
    private var pageSpinTransparency: Binding<Double> {
        Binding(get: { pagePreferences[.transparency] }, set: { setPagePreference(.transparency, $0) })
    }

    private var multiBallState: String {
        let language = layoutLanguage
        let controller = multiBallController
        func pocket(_ index: Int) -> String {
            PocketDisplay.name(index: index, orientation: pocketOrientation, language: language)
        }
        func selection(_ key: CueLanguage.Key, ball: String?, index: Int) -> String {
            language.text(key).replacingOccurrences(of: "{ball}", with: ball.map { PositionPlayBall.shortLabel(for: $0) } ?? "—")
                .replacingOccurrences(of: "{pocket}", with: pocket(index))
        }
        var parts = [is3D ? "3D" : "2D", dailyMenuAimLabel,
                     selection(.multiTargetStatus, ball: vm.selectedTargetKey, index: vm.selectedPocketIndex)]
        if controller.isPlanning {
            if let plan = controller.plan { parts.append(selection(.multiPlanStatus, ball: plan.next, index: plan.pocket)) }
            if let third = controller.thirdKey {
                parts.append(language.text(.multiThirdStatus).replacingOccurrences(of: "{ball}", with: PositionPlayBall.shortLabel(for: third)))
            }
            if !controller.isComplete && !controller.showFailureChoice && !controller.hasValidPlan {
                parts.append(language.multiMessage(controller.planningStepPrompt))
            }
            parts.append(language.countText(.multiScoredStatus, controller.scores.count))
        }
        if controller.canPlaceCue { parts.append(controller.ballInHand(in: language)) }
        let notice = controller.noticeText(in: language)
        if !notice.isEmpty { parts.append(notice) }
        let balls = vm.onTableKeys.map { PositionPlayBall.isCue($0) ? language.text(.tableCueBall) : PositionPlayBall.shortLabel(for: $0) }
        parts.append(language.text(.multiOnTable).replacingOccurrences(of: "{balls}", with: balls.joined(separator: ", ")))
        return parts.joined(separator: " · ")
    }

    private var snakeState: String {
        let language = layoutLanguage
        var parts = [is3D ? "3D" : "2D", dailyMenuAimLabel]
        if let next = snakeController.targetKey {
            parts.append(language.text(.snakeNext)
                .replacingOccurrences(of: "{number}", with: PositionPlayBall.shortLabel(for: next)))
            if vm.aimMode == .pocket, (0..<6).contains(vm.selectedPocketIndex) {
                let pocket = PocketDisplay.name(index: vm.selectedPocketIndex, orientation: pocketOrientation, language: language)
                parts.append(language.text(.snakeAimPocket).replacingOccurrences(of: "{pocket}", with: pocket))
            }
        }
        if snakeController.canPlaceCue { parts.append(language.text(.multiPlaceCue)) }
        if !snakeController.notice.isEmpty { parts.append(language.snakeReason(snakeController.notice)) }
        let balls = vm.onTableKeys.map { PositionPlayBall.isCue($0) ? language.text(.tableCueBall) : PositionPlayBall.shortLabel(for: $0) }
        parts.append(language.text(.multiOnTable).replacingOccurrences(of: "{balls}", with: balls.joined(separator: language == .english ? ", " : "、")))
        return parts.joined(separator: " · ")
    }

    private var localizedTableState: String {
        let language = layoutLanguage
        let pocket = PocketDisplay.name(index: vm.selectedPocketIndex, orientation: pocketOrientation, language: language)
        let target = vm.selectedTargetKey.map { PositionPlayBall.shortLabel(for: $0) } ?? "—"
        let selection = language.text(.multiTargetStatus)
            .replacingOccurrences(of: "{ball}", with: target)
            .replacingOccurrences(of: "{pocket}", with: pocket)
        var parts = [is3D ? "3D" : "2D", dailyMenuAimLabel, selection]
        if isShotSimulation || isEditor {
            if isShotSimulation {
                let count = vm.onTableKeys.filter { !PositionPlayBall.isCue($0) }.count
                parts.append(language.countText(.freeObjectCount, count))
            } else {
                parts.append(vm.sequenceStatus(in: language))
            }
            let balls = vm.onTableKeys.map {
                PositionPlayBall.isCue($0) ? language.text(.tableCueBall) : PositionPlayBall.shortLabel(for: $0)
            }
            parts.append(language.text(.multiOnTable).replacingOccurrences(of: "{balls}", with: balls.joined(separator: ", ")))
        } else if isStandard {
            parts += [scoreboardText, currentPlayerLabel, rulingText].map(language.dailyMessage)
        } else {
            parts += [language.dailyMessage(dailyController.visitSummary),
                      language.countText(.freeRemaining, dailyController.remainingBallCount),
                      language.countText(.freeFoulCount, dailyController.foulCount)]
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private var templateStateDescription: String {
        #if DEBUG && targetEnvironment(simulator)
        if isSnake, let pulse = vm.observedTablePulse {
            return practiceStateDescription + " | pulse=\(pulse.serial):\(pulse.key)"
        }
        #endif
        return practiceStateDescription
    }

    private var practiceStateDescription: String {
        if isMultiBall && layoutLanguage != .simplified { return multiBallState }
        if isSnake && layoutLanguage != .simplified { return snakeState }
        if !isRackPractice && layoutLanguage != .simplified { return localizedTableState }
        let pocket = PocketDisplay.name(index: vm.selectedPocketIndex, orientation: pocketOrientation)
        let selection = "\(is3D ? "3D" : "2D")，\(aimModeLabel)模式，目标\(vm.selectedTargetKey ?? "无")，目标袋\(pocket)"
        if isRackPractice { return "\(is3D ? "3D" : "2D")，\(aimModeLabel)，目标袋\(pocket)，目标\(vm.selectedTargetKey ?? "无")，规划\(isMultiBall ? multiBallController.plan.map { "\($0.next):\($0.pocket)" } ?? "无" : "无")，步骤\(isMultiBall ? multiBallController.planningStep.rawValue : -1)，第三球\(isMultiBall ? multiBallController.thirdKey ?? "无" : "无")，评分杆数\(isMultiBall ? multiBallController.scores.count : 0)，母球可摆\(rackController.canPlaceCue)，\(rackController.notice)，在桌\(vm.onTableKeys.joined(separator: ","))" }
        if isShotSimulation {
            return selection + "，目标球\(vm.onTableKeys.filter { !PositionPlayBall.isCue($0) }.count)/2，在桌\(vm.onTableKeys.joined(separator: ","))"
        }
        if isEditor { return selection + "，\(vm.statusText)，在桌\(vm.onTableKeys.joined(separator: ","))" }
        if isStandard { return selection + "，\(scoreboardText)，\(currentPlayerLabel)，\(rulingText)" }
        return selection + "，\(dailyController.visitSummary)，剩余 \(dailyController.remainingBallCount) 球，\(dailyController.foulCount) 次犯规"
    }

    private var simulationReadout: some View {
        let angle = vm.aimMode == .free ? vm.freeAimContact?.cutAngleDeg
            : (vm.selectedTargetKey == nil ? nil : vm.cutAngleDeg)
        let cut = layoutLanguage.positionCutAngle(angle.map { Int($0.rounded()) })
        let thickness = angle.map { AngleSceneCalculator.thicknessName(cutAngle: $0) }
        let displayed = thickness.map { layoutLanguage.dynamicThickness($0, compact: true) }
            ?? layoutLanguage.text(.freeNoOverlap)
        // Only named hits have a second reading. Do not announce an isolated dash
        // or let the device language supply punctuation between the two readings.
        let spoken = thickness.flatMap { $0 == "—" ? nil : layoutLanguage.dynamicThickness($0) }
        return VStack(spacing: 2) {
            Text(cut)
            ThicknessOverlapIcon(cutAngle: angle ?? 0)
                .opacity(angle == nil ? 0.3 : 1)
                .accessibilityHidden(true)
            Text(displayed)
        }
        .font(.btCaption2).monospacedDigit().foregroundStyle(HUDStyle.valueMeasured)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken.map { cut + (layoutLanguage == .english ? ", " : "，") + $0 } ?? cut))
        .accessibilityAddTraits(.isStaticText)
        .accessibilityIdentifier("shotSimulation.readout")
        .allowsHitTesting(false)
    }

    private func templateFrameReader(_ id: String) -> some View {
        GeometryReader { geometry in
            Color.clear.preference(key: BTShotPageFramePreference.self,
                value: [id: geometry.frame(in: .named("freeplay"))])
        }
    }

    private func cancelPaletteDrag() {
        draggingKey = nil
        dragOverTable = false
        projector.palettePreview = nil
    }

    private func placeSimulationBall(_ key: String, world: SCNVector3?) {
        guard editablePalette, !paletteControlsDisabled else { return }
        editor?.onInteraction()
        if let formation { formation.place(key, world: world); return }
        if let world { vm.placeFromPalette(key, atWorld: world) }
        else { vm.placeFromPalette(key) }
        if !vm.onTableKeys.contains(key) { flash(vm.statusText, tone: .warning) }
    }

    private func simulationPaletteDrag(_ key: String, diameter: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: BTBallPaletteMetrics.dragMinimumDistance, coordinateSpace: .named("freeplay"))
            .onChanged { value in
                guard editablePalette, !paletteControlsDisabled else { return }
                draggingKey = key
                let preview = BTPalettePlacement.sample(key: key, finger: value.location,
                    sourceDiameter: diameter, sceneFrame: sceneFrame,
                    projector: projector, constrain: vm.palettePlacement)
                dragLocation = preview.location; dragOverTable = preview.isValid
            }
            .onEnded { value in
                defer { cancelPaletteDrag() }
                guard draggingKey == key, editablePalette, !paletteControlsDisabled else { return }
                // A release can carry a newer touch than the last changed event.
                let final = BTPalettePlacement.sample(key: key, finger: value.location,
                    sourceDiameter: diameter, sceneFrame: sceneFrame,
                    projector: projector, constrain: vm.palettePlacement)
                guard let world = final.requestedWorld else { return }
                placeSimulationBall(key, world: world)
            }
    }

    var body: some View {
        Group {
            if isMultiBall {
                ProAccessGate(requiresPremium: !vm.isPlaying && !vm.shotControlsBusy && multiBallController.configuration.freePractice) { coreBody }
            }
            else if isShotSimulation || isEditor || isRackPractice { coreBody }
            else { coreBody.toolUsageSession(isDailyClearance ? .dailyClearance : .freePlay) }
        }
    }

    private var coreBody: some View {
        pageBody
        .pocketPreviewShield(pocketPreviewHeld)
        .modifier(BTBallPaletteHint(onTableKeys: vm.onTableKeys, canPresent: canPresentPlacementHint,
                                    isVisible: $showsPlacementHint))
        .preference(key: TrainingActivityPausedKey.self, value: editingControlLayout)
        .onChange(of: editingControlLayout) { _, editing in
            if editing {
                scenePausedBeforeLayout = vm.scene.isPaused
                vm.scene.cameraRig?.suspendP01Motion()
                vm.scene.isPaused = true
                if isDailyClearance { dailyController.flushActivity() }
            } else {
                vm.scene.isPaused = scenePausedBeforeLayout
                dailyMoreFocused = true
                if isShotSimulation && scenePhase == .active { vm.resumeAuthoringActivity() }
                if isDailyClearance && scenePhase == .active { dailyController.resumeActivity() }
                if scenePhase == .active { applyPagePreferences() }
            }
        }
        #if DEBUG
        .overlay(alignment: .bottom) {
            if showsCameraPreview { dailyCameraPreviewControls }
            if isDailyClearance, ProcessInfo.processInfo.arguments.contains("-dailyLayout.headerAudit") {
                Button("切换顶栏验证宽度") { dailyHeaderAuditStep += 1 }
                    .buttonStyle(.plain)
                    .foregroundStyle(.tint)
                    .font(.system(size: 12)).padding(8).background(.black.opacity(0.8))
                    .accessibilityIdentifier("dailyLayout.toggleHeaderWidth")
            }
        }
        .task {
            guard showsCameraPreview || cameraReviewScenario != nil else { return }
            for _ in 0..<100 {
                if vm.scene.cameraRig != nil, dailyController.phase == .playing { break }
                try? await Task.sleep(for: .milliseconds(100))
                if Task.isCancelled { return }
            }
            guard !Task.isCancelled, dailyController.phase == .playing else { return }
            if let scenario = cameraReviewScenario {
                cameraPreviewProfile = .current
                loadDailyCameraPreviewScenario(scenario)
            } else { loadDailyCameraPreviewScenario(0) }
        }
        #endif
        .onChange(of: dailyController.phase) { _, phase in
            updateDaily3DPlaybackDiagnostics()
            if phase == .manualRacked || phase == .autoBreaking { ruleNotices.clear() }
        }
        .onChange(of: vm.cameraMode) { _, mode in
            daily3DDiagnostics?.setPage(perspective: mode == .perspective3D)
            cancelPaletteDrag()
        }
        .onChange(of: tablePreferences.revision) { _, _ in applyPagePreferences() }
        .onChange(of: vm.isSequencePlaying) { _, active in if !active { applyPagePreferences() } }
        .onChange(of: vm.breakRunner?.isBusy) { _, busy in if busy != true { applyPagePreferences() } }
        .onChange(of: vm.shotControlsBusy) { _, busy in if !busy { applyPagePreferences() } }
        .onChange(of: isTemporaryTopDown) { _, active in if !active { applyPagePreferences() } }
        .onChange(of: vm.selectedTargetKey) { _, _ in
            if isMultiBall { multiBallController.currentTargetChanged(); vm.prepareGeometryReference() }
        }
        .onChange(of: vm.selectedPocketIndex) { _, _ in
            if isMultiBall { vm.prepareGeometryReference() }
        }
        .onChange(of: vm.isPlaying) { _, _ in
            if isMultiBall { multiBallController.refreshPresentation() }
            updateDaily3DPlaybackDiagnostics()
            applyPagePreferences()
        }
    }

    private var dailyAuditAllowsDock: Bool {
        #if DEBUG
        !ProcessInfo.processInfo.arguments.contains("-dailyLayout.forceSide")
        #else
        true
        #endif
    }

    private var dailyHasAuditSize: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains { $0.hasPrefix("-dailyLayout.viewport=") }
        #else
        false
        #endif
    }

    /// Controlled native container evidence only; this is not a system window resize.
    private func dailyAuditSize(_ available: CGSize) -> CGSize {
        #if DEBUG
        if let argument = ProcessInfo.processInfo.arguments.first(where: { $0.hasPrefix("-dailyLayout.viewport=") }) {
            let values = argument.split(separator: "=").last?.split(separator: "x").compactMap { Double($0) } ?? []
            if values.count == 2, values.allSatisfy({ $0.isFinite && $0 > 0 }) {
                return CGSize(width: min(available.width, values[0]), height: min(available.height, values[1]))
            }
        }
        #endif
        return available
    }

    private var tablePageBody: some View {
        GeometryReader { geo in
            if usesCoreTemplate {
                // iPadOS may retain the floating host's SwiftUI insets after maximizing.
                // Account only for the part of the live window safe area not already consumed.
                let extraTop = UIDevice.current.userInterfaceIdiom == .pad && !dailyHasAuditSize
                    ? max(0, dailyWindowSafeAreaInsets.top - geo.safeAreaInsets.top) : 0
                let extraBottom = UIDevice.current.userInterfaceIdiom == .pad && !dailyHasAuditSize
                    ? max(0, dailyWindowSafeAreaInsets.bottom - geo.safeAreaInsets.bottom) : 0
                dailyLandscapeBody(size: dailyAuditSize(CGSize(width: geo.size.width + geo.safeAreaInsets.leading + geo.safeAreaInsets.trailing, height: max(0, geo.size.height - extraTop - extraBottom))), leadingSafeArea: geo.safeAreaInsets.leading,
                                   trailingSafeArea: dailyHasAuditSize ? 0 : geo.safeAreaInsets.trailing)
                    .frame(width: geo.size.width + geo.safeAreaInsets.trailing, alignment: .leading)
                    .padding(.top, extraTop)
                    .padding(.bottom, extraBottom)
                    .offset(x: -geo.safeAreaInsets.leading)
                    .ignoresSafeArea(.container, edges: .trailing)
            } else {
            let extents = vm.tableOuterHalfExtents
            let bottomHeight = isDailyResult && dynamicTypeSize.isAccessibilitySize
                ? max(Self.bottomBarHeight, resultActionHeight + 64)
                : (is3D && !vm.isBreakMode && !isDailyResult ? Self.topRowHeight : Self.bottomBarHeight)
            let sceneH = max(geo.size.height - Self.topRowHeight - bottomHeight, 1)
            let proxy = ShotStageProxy(
                sceneSize: CGSize(width: geo.size.width, height: sceneH),
                halfLength: extents.length, halfWidth: extents.width
            )
            ZStack {
                Color.black.ignoresSafeArea()
                VStack(spacing: 0) {
                    topInfoRow
                        .frame(height: Self.topRowHeight)
                    stage(proxy)
                        .frame(height: sceneH)
                    bottomBar(proxy)
                        .frame(height: bottomHeight)
                }
            }
            .coordinateSpace(name: "freeplay")
            .btToast($toast)
            }
        }
        .modifier(TableEntryRenderObserver(rendered: $entryRendered, enabled: usesPhone2DEntry))
        .background(Color.black.ignoresSafeArea())

        .animation(BTMotion.springPanel, value: showSpinPad)
        .trainingBackgroundMusic()
        .btDarkToolChrome(pageTitle)
        .toolbar(usesCoreTemplate ? .hidden : .visible, for: .navigationBar)
        // Keep the tablet's system chrome reservation, including window controls
        // in landscape. Hiding it puts the custom back button under that chrome.
        .statusBarHidden(usesCoreTemplate && UIDevice.current.userInterfaceIdiom != .pad)
        .toolbar {
            ToolbarItem(placement: .principal) {
                BTSolverNavStatus(
                    title: pageTitle,
                    isBusy: vm.showsShotComputationStatus,
                    statusText: navigationStatusText
                )
            }
            ToolbarItem(placement: .topBarTrailing) {
                if !isMultiBall { cameraToggle }
            }
            ToolbarItem(placement: .topBarTrailing) {
                moreMenu
            }
        }
        .confirmationDialog(layoutLanguage.text(.tableClearPrompt),
                            isPresented: $showClearTableConfirm, titleVisibility: .visible) {
            Button(layoutLanguage.text(.layoutCancel), role: .cancel) {}
            Button(layoutLanguage.text(.tableClear), role: .destructive) {
                endGame()
                vm.clearTable()
            }
        }
    }

    private var pageBody: some View {
        ZStack {
            if isMultiBall && multiBallController.showSettings {
                MultiBallSettingsView(configuration: multiBallController.configuration, isRestart: true, is3D: is3D,
                    onStart: { multiBallController.start($0) }, onCancel: { multiBallController.showSettings = false })
                    .toolbar(.visible, for: .navigationBar)
                    .statusBarHidden(false)
            } else if isRackPractice && snakeController.showSettings {
                SnakePracticeSettingsView(configuration: .load(), isRestart: true,
                    onStart: { snakeController.start($0) }, onCancel: { snakeController.showSettings = false })
                    .toolbar(.visible, for: .navigationBar)
                    .statusBarHidden(false)
            } else {
                tablePageBody
            }
            if isMultiBall,let error=multiBallController.checkpointError {
                BTDecisionPanel {
                    Text(layoutLanguage.multiMessage(error)).accessibilityIdentifier("multiBall.saveIssue")
                    Button(layoutLanguage.text(.layoutRetry), action: multiBallController.retryCheckpoint)
                        .buttonStyle(BTDecisionActionStyle(isPrimary:true))
                    Button(layoutLanguage.text(.back)) { confirmsCheckpointExit=true }
                        .buttonStyle(BTDecisionActionStyle())
                }
            }
        }
        .toolbar(.hidden, for: .tabBar)
        .background {
            if usesCoreTemplate {
                DailyTableOrientation(landscape: !rackController.showSettings, allowsTabletRotation: true,
                                      tableFrameReady: usesPhone2DEntry ? entryRendered : nil)
            }
        }
        .sheet(isPresented: $dailyController.showUpgrade, onDismiss: { dailyController.subscriptionDismissed() }) { SubscriptionView() }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).merge(with: NotificationCenter.default.publisher(for: .NSSystemTimeZoneDidChange))) { _ in dailyController.refreshAccess() }
        .sheet(isPresented: $multiBallController.showUpgrade, onDismiss: { multiBallController.subscriptionDismissed() }) { SubscriptionView() }
        .alert(layoutLanguage.text(.freeLimitReached), isPresented: $multiBallController.showDailyLimit) {
            Button(layoutLanguage.text(.proUnlockAction)) { multiBallController.showUpgrade = true }
            Button(layoutLanguage.text(.multiContinueRack), role: .cancel) { }
        } message: { Text(layoutLanguage.multiAmount(.multiDailyLimit, count: TrainingProject.multiBall.freeDailyLimit)) }
        .alert(layoutLanguage.text(.multiSessionEnd), isPresented: $multiBallController.showSessionEnd) {
            Button(layoutLanguage.text(.layoutRestart)) { multiBallController.requestNewSession() }
            Button(layoutLanguage.text(.back), role: .cancel) { dismiss() }
        } message: { Text(layoutLanguage.multiAmount(.multiSessionPlayed, count: multiBallController.questionNumber)) }
        .sheet(isPresented: $showBreakPicker) {
            BreakGamePickerSheet { game in
                pendingGame = isStandard ? game : nil
                rules = nil
                vm.startBreakFlow(game: game, manualDeliver: true)
            }
            .presentationDetents([.height(360)])
            .presentationDragIndicator(.visible)
        }
        .onChange(of: vm.isBreakMode) { _, inBreak in
            updateDaily3DPlaybackDiagnostics()
            if is3D, inBreak, !isDailyClearance { ShotPlayCamera.focus(on: vm) }
            // 开球「完成」交付击打阶段 → 按玩法启动规则对局（取消开球时 pendingGame 已清）。
            if !isDailyClearance, !inBreak, let game = pendingGame {
                pendingGame = nil
                startGame(game)
            }
        }
        .onChange(of: vm.breakRunner?.seed) { previous, seed in
            // A new rack resets the 3D framing; delivery removes the runner without moving the camera.
            if is3D, seed != nil {
                if isDailyClearance || previous != nil { observeWholeTableForPage() }
                else { ShotPlayCamera.focus(on: vm) }
            }
        }
        .onChange(of: vm.breakRunner?.phase) { previous, phase in
            updateDaily3DPlaybackDiagnostics()
            // A single framing request at the shot boundary; subsequent playback,
            // settle and user gestures retain ownership of the current camera.
            if is3D, playerCameraPolicy != .p01Replayable, !isDailyClearance, previous == .racked,
               phase == .computing || phase == .breaking {
                observeWholeTableForPage()
            }
        }
        .onAppear {
            if isDailyClearance, Daily3DRenderDiagnostics.isEnabled, daily3DDiagnostics == nil {
                daily3DDiagnostics = Daily3DRenderDiagnostics()
            }
            if !hasAppeared {
                hasAppeared = true
                if isDailyClearance { vm.scene.configureDailyClearanceRendering(asynchronousReflection: true) }
                if !isDailyClearance {
                    if isShotSimulation { vm.maxTargetBalls = 2 }
                    vm.scene.configureReferenceTableRendering()
                    vm.scene.configureShotAwareCamera()
                }
                if hasRecommendationPreference {
                    vm.automaticRecommendationEnabled = tablePreferences.automaticRecommendation(for: preferencePage)
                }
                vm.scene.tablePreferencePage = preferencePage
                vm.scene.tablePreferences = pagePreferences
                FreePlayRulesSession.connect(vm: vm, rules: rulesSession, daily: dailyController,
                    notices: ruleNotices, mode: entryMode, isEditor: isEditor, isTryout: isTryoutPage,
                    usesEditorAttackRecommendations: editor?.usesAttackRecommendations ?? false)
                vm.setupScene(loadsDefaultLayout: isStandard || (editor?.loadsDefaultLayout ?? false))
                vm.enablePlayerCameraControls(policy: playerCameraPolicy)
                #if DEBUG
                if isDailyClearance,
                   let argument = ProcessInfo.processInfo.arguments.first(where: {
                       $0.hasPrefix("-dailyClearance.overviewAngle=")
                   }),
                   let degrees = Float(argument.split(separator: "=").last ?? ""),
                   [Float(45), 40, 35, 30].contains(degrees) {
                    vm.scene.cameraRig?.dailyOverviewPreviewDegrees = degrees
                }
                #endif
                if usesCoreTemplate {
                    vm.hides3DShotAssists = page3DHidden
                    if playerCameraPolicy != .p01Replayable {
                        vm.cameraMode = pagePreferences.enabled(.view3D) ? .perspective3D : .topDown2D
                    }
                    vm.usesAutomaticPocketFallback = true
                    vm.usesContinuousTrajectoryPreview = true
                } else {
                    vm.usesAutomaticPocketFallback = true
                }
                let entitlement = subscription
                dailyController.premiumProvider = { [weak entitlement] in entitlement?.isPremium == true }
                if isShotSimulation { vm.loadBoard(ShotSimulationView.defaultBoard) }
                editor?.setup()
                if isRackPractice {
                    if isMultiBall { multiBallController.premiumProvider = { [weak entitlement] in entitlement?.isPremium == true } }
                    rackController.attach(to: vm)
                }
                #if DEBUG
                if !isDailyClearance, ProcessInfo.processInfo.arguments.contains("-v63.freePlayScratch") {
                    vm.clearTable()
                    if isShotSimulation { vm.setPreferredAimMode(.free) }
                    else { vm.toggleAimMode() }
                    vm.placeFromPalette(PositionPlayBall.cueKey,
                        atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, -0.45))
                    vm.velocity = 1.5
                    vm.handleTableTap(world: AngleSceneCalculator.pocketPositions(surfaceY: vm.scene.surfaceY)[4])
                    if isShotSimulation {
                        // Occupy the first free slots to exercise scratch return without overlap.
                        vm.placeFromPalette("_1")
                        vm.placeFromPalette("_8")
                    } else { startGame(.chineseEightBall) }
                }
                #endif
                if isDailyClearance {
                    dailyController.start(host: vm, defaultGame: preferences.dailyClearanceGame)
                    dailyController.syncPlanAim()
                    vm.refreshLegalAimSelection()
                    // Completion records contain totals, not a resumable board.
                    // Do not present the scene's initialization example as that game.
                    if dailyController.isCompleted { vm.clearTable() }
                    #if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("-dailyClearance.fixture=scratch") {
                        vm.aimMode = .free
                        vm.handleTableTap(world: AngleSceneCalculator.pocketPositions(surfaceY: vm.scene.surfaceY)[4])
                    }
                    #endif
                }
                let entryMode: AngleTrainingScene.CameraMode = (isMultiBall ? multiBallController.is3D : pagePreferences.enabled(.view3D)) ? .perspective3D : (dailyPortrait ? .topDown2DRotated : .topDown2D)
                if playerCameraPolicy == .p01Replayable {
                    // The saved board and any prepared break now own the first 3D pose.
                    ShotPlayCamera.setMode(entryMode, on: vm)
                } else {
                    vm.cameraMode = entryMode
                    vm.scene.setCameraMode(entryMode, animated: false)
                }
            }
            applyPagePreferences()
            if isShotSimulation || editor?.savesBoardMemory == true { vm.resumeAuthoringActivity(); vm.breakRunner?.resumeActivity() }
            daily3DDiagnostics?.setPage(visible: true, foreground: scenePhase == .active, perspective: is3D)
            updateDaily3DPlaybackDiagnostics()
        }
        .onReceive(ruleNotices.$message) { toast = $0 }
        .confirmationDialog(layoutLanguage.text(.multiCheckpointPrompt), isPresented: $confirmsCheckpointExit, titleVisibility: .visible) {
            Button(layoutLanguage.text(.back), role: .destructive) { dismiss() }
            Button(layoutLanguage.text(.multiHandleIssue), role: .cancel) {}
        }
        .onChange(of: trainingOwner.ownerKey) { _, _ in if isMultiBall { multiBallController.ownerChanged() } }
        .onDisappear {
            if editor?.savesBoardMemory == true {
                vm.breakRunner?.suspendActivity()
                vm.suspendAuthoringActivity()
                vm.boardMemory.save()
            }
            if isMultiBall { multiBallController.saveCheckpoint() }
            if editingControlLayout { vm.scene.isPaused = scenePausedBeforeLayout }
            layoutBallDragging = false
            layoutAimDragging = false
            if isRackPractice && !rackController.showSettings {
                rackController.finishAttempt(reason: "提前结束")
            }
            if sequenceReadOnly { vm.exitSequenceMode() }
            daily3DDiagnostics?.setPage(visible: false)
            vm.cancelTemporaryTopDown()
            vm.cancelPowerRelease()
            dailyAimWheelIsDragging = false
            cancelPaletteDrag()
            if usesCoreTemplate { vm.cancelInteractiveTrajectoryPreview() }
            if isShotSimulation { vm.suspendAuthoringActivity() }
            if isDailyClearance {
                dailyController.stop()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if editor?.savesBoardMemory == true {
                if phase == .active {
                    vm.resumeAuthoringActivity()
                    vm.breakRunner?.resumeActivity()
                } else {
                    vm.breakRunner?.suspendActivity()
                    vm.suspendAuthoringActivity()
                    vm.boardMemory.save()
                }
            }
            if isMultiBall, phase != .active { multiBallController.saveCheckpoint() }
            daily3DDiagnostics?.setPage(foreground: phase == .active)
            guard usesCoreTemplate else { return }
            if phase == .active {
                guard !editingControlLayout else { return }
                if isShotSimulation || editor?.savesBoardMemory == true { vm.resumeAuthoringActivity(); vm.breakRunner?.resumeActivity() }
                if isDailyClearance { dailyController.refreshAccess(); dailyController.resumeActivity() }
                // P01 resume already restores a matching solution or starts a new solve.
                // A second solve here would overwrite the restored shaft/camera.
                if !vm.isPlaying && !vm.isBreakMode && vm.scene.cameraRig?.usesP01Camera != true { vm.recompute() }
            }
            else {
                if isShotSimulation { vm.suspendAuthoringActivity() }
                layoutBallDragging = false
                layoutAimDragging = false
                vm.suspendGuidedSequence()
                vm.cancelTemporaryTopDown()
                vm.cancelPowerRelease()
                dailyAimWheelIsDragging = false
                vm.cancelInteractiveTrajectoryPreview()
                cancelPaletteDrag()
                if isDailyClearance { dailyController.flushActivity() }
            }
        }
        .onPreferenceChange(BTShotPageFramePreference.self) { frames in
            if let frame = frames["scene"] { sceneFrame = frame }
            if let frame = frames["palette"] { paletteFrame = frame }
        }
    }

    private func updateDaily3DPlaybackDiagnostics() {
        daily3DDiagnostics?.setPlayback(breaking: vm.breakRunner?.phase == .breaking,
                                       shooting: vm.isPlaying)
    }

    // MARK: - Stage（scene + 贴边控件，G3–G11）

    private func stage(_ proxy: ShotStageProxy) -> some View {
        ZStack(alignment: .topLeading) {
            sceneContainer()

            // G18/V6：开球模式贴边仪表（左瞄准轮 + 右力度柱，默认 6 m/s），共享单一真源。
            if let runner = vm.breakRunner {
                BreakInstrumentsOverlay(runner: runner, proxy: proxy, scene: vm.scene, projector: projector, isPerspective: is3D)
                if is3D {
                    HStack(spacing: Spacing.sm) {
                        ShotObservationMenu(vm: vm, identifierPrefix: "freeplay")
                        cameraFocus
                    }
                        .padding(Spacing.sm)
                        .frame(maxWidth: .infinity, alignment: .topLeading)
                }
            }

            if !vm.isBreakMode && !isDailyResult && proxy.isValid {
                // G3 轨迹档位 chip：下沿贴球桌上沿、靠屏幕最右（放球桌上方空隙带内）。
                // C12（v7 W6）：贴边定位统一走共享修饰器，与 ShotSimulationView 同源。
                if !isDailyClearance {
                    if is3D {
                        BTTrajectoryDetailChip(preferencePage: preferencePage) { applyPagePreferences() }
                            .padding(Spacing.sm)
                            .frame(maxWidth: .infinity, alignment: .topTrailing)
                            .allowsHitTesting(!vm.isPlaying)
                    } else {
                        BTTrajectoryDetailChip(preferencePage: preferencePage) { applyPagePreferences() }
                            .btChipBandPlacement(proxy)
                            .allowsHitTesting(!vm.isPlaying)
                    }
                }

                // G4/G5/G7 瞄准刻度轮（自由模式）：右缘贴球桌左侧、底部对齐。
                if vm.aimMode == .free {
                    BTAimWheel(
                        onNudge: { vm.nudgeFreeAim(byDegrees: $0) },
                        degreesPerPoint: vm.aimWheelDegreesPerPoint,
                        degreeHapticEnabled: false,
                        onDragActiveChanged: { active in
                            if isDailyClearance { dailyAimWheelIsDragging = active }
                            vm.setAimWheelDragging(active)
                        }
                    )
                        .btStageFrame(is3D ? ShotPerspectiveLayout(sceneSize: proxy.sceneSize).aimWheelFrame : proxy.aimWheelFrame())
                        .allowsHitTesting(!vm.isPlaying)
                        .disabled(vm.isPlaying)
                }

                // 左下：翻袋备选「下一解」（仅直击失败且多解时）+ 开球。
                VStack(spacing: 8) {
                    if vm.canCycleBankAlternatives {
                        BTTextActionButton(
                            title: layoutLanguage.text(.tableNextShort),
                            isDisabled: false,
                            width: ShotStageMetrics.actionColumnWidth,
                            action: { vm.nextBankAlternative() }
                        )
                        .accessibilityIdentifier("freeplay.nextBankAlternative")
                    }
                    BTBreakSideButton(isEnabled: !vm.isPlaying) {
                        editor?.onInteraction()
                    if editor?.isTryout == true { showSpinPad = false; editor?.onRearrange() }
                    else if isDailyClearance { requestDailyRerack() }
                        else { showBreakPicker = true }
                    }
                }
                .btStageFrame(
                    breakEntryFrame(proxy)
                )

                // G4/G5/G7 打点+力度仪表柱：左缘贴球桌右侧、力度条本体底部对齐。
                BTShotInstrumentColumn(
                    spinX: vm.spinX, spinY: vm.spinY,
                    onSpinTap: { showSpinPad = true },
                    velocity: $pageUpdates[dynamicMember: \.model.velocity],
                    range: ShotTuning.velocityRange,
                    isDisabled: vm.isPlaying
                )
                .btStageFrame(is3D ? ShotPerspectiveLayout(sceneSize: proxy.sceneSize).instrumentFrame : proxy.instrumentFrame())

                if is3D, !showSpinPad, let rig = vm.scene.cameraRig {
                    ShotPlayerCameraButtons(rig: rig,
                        isEnabled: vm.temporaryTopDownActive || vm.playerCameraButtonsEnabled,
                        temporaryTopDownActive: vm.temporaryTopDownActive,
                        onTemporaryTopDownBegan: { vm.beginTemporaryTopDown() },
                        onTemporaryTopDownEnded: { vm.endTemporaryTopDown() }) { view in
                        showSpinPad = false
                        vm.requestPlayerView(view, resetThirdPerson: view == .thirdPerson && rig.p01AnchoredTransitions)
                    }
                    .btStageFrame(ShotPerspectiveLayout(sceneSize: proxy.sceneSize).instrumentFrame)
                    .offset(x: -52)
                }

                // 18.2 击球/上一杆/回放：右下角，底边齐球桌底线。
                BTShotActionColumn(
                    strikeTitle: layoutLanguage.text(vm.isPlaying ? .tableShotActiveShort : .layoutShoot),
                    strikeAccessibilityLabel: layoutLanguage.text(vm.isPlaying ? .layoutShooting : .layoutShoot),
                    strikeEnabled: strikeEnabled,
                    onStrike: { vm.play() },
                    undoTitle: layoutLanguage.text(.tableRetryShort),
                    undoAccessibilityLabel: layoutLanguage.text(.layoutRetryShot),
                    undoEnabled: !vm.isPlaying && vm.canReplay,
                    onUndo: { vm.replayCurrent() },
                    playbackEnabled: !vm.isPlaying && vm.canPlayback,
                    onPlayback: { vm.replayLastShot() }
                )
                .btStageFrame(is3D ? ShotPerspectiveLayout(sceneSize: proxy.sceneSize).actionFrame : proxy.actionColumnFrame())
            }

            // v23 W3：近区瞄准特写（自由模式；三点菜单可关）。
            if !vm.isBreakMode {
                BTAimCloseupOverlay(snapshot: vm.closeupSnapshot, sceneSize: proxy.sceneSize,
                                    scene: vm.scene, safeInsets: is3D
                                        ? .init(top: 56, leading: 56, bottom: 46, trailing: 62)
                                        : proxy.aimCloseupSafeInsets)
            }

            if showSpinPad {
                BTProjectedSpinPadOverlay(spinX: $pageUpdates[dynamicMember: \.model.spinX], spinY: $pageUpdates[dynamicMember: \.model.spinY],
                                 scene: vm.scene, projector: projector,
                                 onClose: { showSpinPad = false })
                    // F-PP-07：与同系页对齐贴底；不动 ShotStageProxy。
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        // G10：stage 区域高度恒定（顶/底栏固定）⇒ 球桌尺寸锁定。
        // 标识放在铺满 stage 的 background 元素上：frame 稳定（不随子控件增减联动），
        // 且不改变子控件（break.entry 等）的可及性树。
        .background(
            Color.clear
                .accessibilityElement()
                .accessibilityIdentifier("freeplay.stage")
        )
    }

    // MARK: - Rules session (条 15.10)

    private func startGame(_ game: RackGame) {
        switch game {
        case .chineseEightBall:
            rules = ChineseEightBallRules()
        case .nineBall, .zhuifen:
            rules = ZhuifenRules()
        }
        refreshRulesHUD(message: "对局开始：玩家 A 先击球")
    }

    private func refreshRulesHUD(message: String) {
        guard let rules else { return }
        rulingText = message
        scoreboardText = rules.scoreboardText
        currentPlayerLabel = rules.isGameOver ? "" : rules.playerLabel(rules.currentPlayer)
    }

    private func endGame() {
        rules = nil
        rulingText = ""
        scoreboardText = ""
        currentPlayerLabel = ""
    }

    // MARK: - Scene container

    private func sceneContainer(fpsTrailingInset: CGFloat? = nil) -> some View {
        AngleSceneView(
            scene: vm.scene,
            cameraMode: $pageUpdates[dynamicMember: \.model.cameraMode],
            pocketDisplayOrientation: pocketOrientation,
            interactionMode: is3D ? .cameraControl : .tapsOnly,
            autoFitsRotatedTable: !is3D && !isDaily2D,
            autoFitsLandscapeTable: isDaily2D,
            backgroundColor: isDaily2D ? .clear : .black,
            onPocketTapped: isFormationEditor || sequenceReadOnly || vm.isBreakMode || vm.isPlaying || isDailyResult || formation?.isPicking == true || (isTemporaryTopDown && !usesMergedCamera) ? nil : {
                if isDailyClearance, dailyController.isPlanning {
                    let pocket = $0
                    let changingSecond = dailyController.shotPlan?.step == .pocket2
                    if dailyController.editPlan({ $0.choose(pocket: pocket, in: $1) }) {
                        if changingSecond { vm.scene.confirmRolePocketSelection(at: pocket) }
                    } else if let prompt = dailyController.shotPlan?.prompt { flash(prompt, tone: .info) }
                } else if isMultiBall && multiBallController.isPlanning {
                    multiBallController.selectPlanningPocket($0)
                } else { vm.selectPocket(at: $0) }
            },
            // P10.1 禁止摆球：非开球模式仅母球可拖（自由球/走位微调）；开球模式拖开球区母球。
            draggableBallNodes: (isFormationEditor ? (formation?.editingDragNodes ?? []) : sequenceReadOnly || vm.isPlaying || isDailyResult || formation?.isPicking == true || (isTemporaryTopDown && !usesMergedCamera)
                || (isRackPractice && !rackController.canPlaceCue)
                || (isDailyClearance && !vm.isBreakMode && dailyController.cuePlacement == .none)
                ? [] : (vm.breakRunner?.draggableCue ?? (editablePalette ? vm.draggableBalls : vm.draggableCueOnly)))
                + (isMultiBall && !vm.isPlaying && !isTemporaryTopDown ? vm.geometryReference.draggableNodes : []),
            limitsPerspectiveBallDraggingToCue: !isDailyClearance && !isFormationEditor,
            precisionDragNodes: isFormationEditor ? (formation?.precisionHandles ?? []) : [],
            prioritizesTableTaps: isFormationEditor,
            onDragBegan: { node in
                layoutBallDragging = true
                if isMultiBall, node === vm.geometryReference.handle { vm.geometryReference.beginDrag(); return }
                if isFormationEditor { formation?.editorDragBegan(node); return }
                editor?.onInteraction()
                if let key = vm.scene.ballKey(for: node) { formation?.focusKey = key }
                if let runner = vm.breakRunner { runner.dragBegan(node: node) }
                else if isDailyClearance && dailyController.cuePlacement == .none {
                    flash("当前不是自由球，母球不能移动", tone: .warning)
                } else { vm.dragBegan(node: node) }
            },
            onDragMoved: { node, world in
                if isMultiBall, node === vm.geometryReference.handle { vm.geometryReference.drag(to: world); return }
                if isFormationEditor { formation?.editorDragMoved(node, world: world); return }
                if let runner = vm.breakRunner {
                    runner.dragMoved(node: node, worldPosition: world)
                } else {
                    if isDailyClearance && dailyController.cuePlacement == .none { return }
                    var constrained = world
                    if isDailyClearance, dailyController.cuePlacement == .behindHeadString {
                        if constrained.x <= AngleSceneCalculator.innerLength / 4 {
                            flash("开球犯规后，请在线后摆放母球", tone: .warning)
                        }
                        constrained.x = max(constrained.x, AngleSceneCalculator.innerLength / 4 + 0.001)
                    }
                    if isRackPractice {
                        guard rackController.canPlaceCue else { return }
                        _ = vm.moveDailyCue(node: node, world: constrained, placement: .anywhere)
                    } else if isDailyClearance {
                        if !vm.moveDailyCue(node: node, world: constrained, placement: dailyController.cuePlacement) {
                            flash("此处不能放球，请移到台内空位", tone: .warning)
                        }
                    } else { vm.dragMoved(node: node, worldPosition: constrained) }
                }
            },
            onDragEnded: { node in
                layoutBallDragging = false
                if isMultiBall, node === vm.geometryReference.handle { vm.geometryReference.endDrag(); return }
                if isMultiBall { vm.prepareGeometryReference() }
                if isFormationEditor { formation?.editorDragEnded(node); return }
                if let runner = vm.breakRunner { runner.dragEnded(node: node) }
                else if !isDailyClearance || dailyController.cuePlacement != .none {
                    vm.dragEnded(node: node)
                    formation?.dragEnded()
                    if isDailyClearance { dailyController.savePlacedBoard() }
                }
            },
            onDragEndedAt: { node, point in
                guard editablePalette, !is3D || isTemporaryTopDown,
                      BTBallPaletteDragBack.hitPalette(localPoint: point, sceneFrame: sceneFrame, paletteFrame: paletteFrame),
                      let key = vm.scene.ballKey(for: node), !PositionPlayBall.isCue(key) else { return }
                if let formation { formation.remove(key) } else { vm.removeFromTable(key) }
                flash("已移回球库")
            },
            selectableBallNodes: sequenceReadOnly || vm.isBreakMode || vm.isPlaying || isDailyResult || formation?.isPicking == true || (isTemporaryTopDown && !usesMergedCamera) ? [] :
                ((isDailyClearance && is3D) || formation?.toolsActive == true ? vm.selectableBalls + vm.draggableCueOnly : vm.selectableBalls),
            onBallTapped: { node in
                if let formation, let key = vm.scene.ballKey(for: node) { formation.select(key) }
                else { handleTargetTap(node) }
            },
            onTableTapped: is3D || isDailyResult ? nil : {
                editor?.onInteraction()
                if formation?.tableTapped($0) == true { return }
                if !vm.isBreakMode && !sequenceReadOnly { vm.handleTableTap(world: $0) }
            },
            onAimNudged: isFormationEditor || is3D || isDailyResult || sequenceReadOnly ? nil : {
                editor?.onInteraction()
                if let runner = vm.breakRunner { runner.nudgeAim(byDegrees: $0); vm.followManualCameraAim() }
                else { vm.nudgeFreeAim(byDegrees: $0) }
            },
            onAimDragActiveChanged: { layoutAimDragging = $0; vm.setAimTableDragging($0) },
            projector: projector,
            contentIsAnimating: vm.isPlaying || (vm.breakRunner?.isBusy ?? false)
                || (usesCoreTemplate && dailyAimWheelIsDragging)
                || (usesDailyTwoViewControls && vm.cameraTransitionBusy),
            daily3DDiagnostics: daily3DDiagnostics,
            fpsReadoutTrailingInset: fpsTrailingInset,
            fpsReadoutState: usesCoreTemplate ? dailyFPSReadout : nil,
            twoViewReadableFrameInWindow: usesCoreTemplate ? dailyCameraReadableFrame : nil,
            onCameraObservationBegan: usesDailyTwoViewControls ? { vm.beginCameraObservation() } : nil,
            onCameraObservationEnded: usesDailyTwoViewControls ? { vm.endCameraObservation() } : nil,
            twoViewAutomaticEntryCount: dailyTwoViewAutomaticEntryCount,
            twoViewSolverDiagnostics: dailyTwoViewSolverDiagnostics,
            onThirdPersonAimNudged: usesDailyTwoViewControls && !sequenceReadOnly ? { vm.nudgeThirdPersonAim(byDegrees: $0) } : nil,
            resolveP01AimPan: p01TableAimHandler,
            allowsClothTapWhileAiming: isDailyClearance && vm.aimMode == .free
                && dailyController.cuePlacement == .none && !dailyControlsDisabled,
            onClothObservation: allowsClothObservation ? { vm.didObserveCloth() } : nil,
            onTemporaryTopDownDismiss: { vm.endTemporaryTopDown() },
            topDownContentRevision: vm.topDownContentRevision,
            usesStandardTemporaryTable: isStandard || isEditor || isRackPractice || isShotSimulation
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay {
            if let formation, isFormationEditor { FormationMeasurementOverlay(session: formation, projector: projector) }
        }
        .background(templateFrameReader("scene"))
        .clipped()
        .allowsHitTesting(!snakeDecisionActive && (!isTemporaryTopDown || usesMergedCamera) && (!isDailyClearance || (!dailyDecisionActive && dailyController.breakChoices.isEmpty)))
    }

    private var allowsClothObservation: Bool {
        is3D && playerCameraPolicy == .p01Replayable && !isTemporaryTopDown && !isFormationEditor
            && !editingControlLayout && dailyPresentation == nil
            && !sequenceReadOnly && !vm.isBreakMode && !layoutBallDragging && !layoutAimDragging
            && formation?.isPicking != true && formation?.swapMode != true
            && (!vm.isPlaying || vm.canObserveRollingShot)
    }

    private func p01TableAimHandler() -> ((Float) -> Void)? {
        guard playerCameraPolicy == .p01Replayable, !sequenceReadOnly, !dailyControlsDisabled,
              !isFormationEditor, formation?.isPicking != true, formation?.swapMode != true,
              !vm.practiceUsesPlanningRoles, vm.canNudgeP01TableAim else { return nil }
        return { delta in vm.nudgeP01TableFreeAim(byDegrees: delta) }
    }

    /// P10.2：按当前玩法规则拦截不合法目标球选择，并给出提示。
    private func handleTargetTap(_ node: SCNNode) {
        guard !sequenceReadOnly, !vm.isBreakMode, !vm.isPlaying, !isDailyResult, (!isTemporaryTopDown || usesMergedCamera),
              let key = vm.scene.ballKey(for: node) else { return }
        editor?.onInteraction()
        if isSnake { vm.pulseTableBall(key); return }
        if isMultiBall {
            if multiBallController.isPlanning {
                if !multiBallController.selectPlanningBall(key), !PositionPlayBall.isCue(key) {
                    flash("请选择当前顺序中可用的己方球", tone: .info)
                }
                return
            }
            guard multiBallController.legalKeys.contains(key) else {
                if !PositionPlayBall.isCue(key) { flash("请选择己方目标球，黑八最后击打", tone: .warning) }
                return
            }
            if vm.selectTarget(key: key) { ruleNotices.clearSelectionNotice() }
            return
        }
        if PositionPlayBall.isCue(key) {
            if isDailyClearance, is3D, !isTemporaryTopDown { vm.requestPlayerView(usesMergedCamera ? .thirdPerson : .firstPerson) }
            return
        }
        if isDailyClearance, dailyController.isPlanning {
            let selectingFirst = dailyController.shotPlan?.step == .ball1
            if dailyController.editPlan({ $0.choose(ball: key, in: $1) }) {
                if !selectingFirst { vm.scene.confirmBallSelection(key: key) }
            } else if let prompt = dailyController.shotPlan?.prompt { flash(prompt, tone: .info) }
            return
        }
        let tableTargets = Set(vm.onTableKeys.filter { !PositionPlayBall.isCue($0) })
        if isDailyClearance {
            if let message = dailyController.selectionMessage(for: key, tableKeys: tableTargets) {
                flash(message, tone: .warning)
                return
            }
        } else if let rules, !rules.legalTargetKeys(tableKeys: tableTargets).contains(key) {
            flash("按当前规则不能打 \(PositionPlayBall.shortLabel(for: key)) 号球", tone: .warning)
            return
        }
        if vm.selectTarget(key: key) { ruleNotices.clearSelectionNotice() }
    }

    // MARK: - Top info row

    private var topInfoRow: some View {
        HStack(spacing: Spacing.sm) {
            if vm.isBreakMode {
                isDailyClearance ? AnyView(dailyBreakModePill) : AnyView(breakModePill)
            } else {
                if !isDailyClearance {
                    BTAimModeToggleButton(isFree: vm.aimMode == .free,
                                      isDisabled: vm.isPlaying || isDailyResult) {
                        vm.toggleAimMode()
                    }
                    .fixedSize(horizontal: true, vertical: false)
                }

                if isDailyClearance {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        dailyStatusPill
                    }
                } else {
                    if vm.cuePocketed { scratchPill }
                    else { aimCapsule }
                    if rules != nil { gamePill }
                }

                if isDailyClearance, vm.cuePocketed { scratchPill }
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.lg)
        .frame(maxHeight: .infinity)
        .background(Color.black)
        .environment(\.colorScheme, .dark)
    }

    private var aimCapsule: some View {
        HStack(spacing: 4) {
            if vm.aimMode == .free {
                if let contact = vm.freeAimContact {
                    ThicknessOverlapIcon(cutAngle: contact.cutAngleDeg,
                                         size: CGSize(width: 22, height: 12))
                    BTReadout(value: "\(Int(contact.cutAngleDeg.rounded()))°", size: .compact)
                    let name = AngleSceneCalculator.thicknessName(cutAngle: contact.cutAngleDeg)
                    if name != "—" {
                        BTHudMetricSeparator()
                        Text(name)
                            .font(.system(size: 12, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                    }
                    BTHudMetricSeparator()
                    Text("碰 \(PositionPlayBall.shortLabel(for: contact.targetKey))")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                } else {
                    Image(systemName: "scope")
                        .font(.btCaption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.75))
                    Text("自由球")
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(.white.opacity(0.92))
                }
            } else {
                BTReadout(value: vm.cutAngleDeg.map { "\(Int($0.rounded()))°" } ?? "—°",
                          size: .compact)
                if let angle = vm.cutAngleDeg {
                    BTHudMetricSeparator()
                    Text(AngleSceneCalculator.thicknessName(cutAngle: angle))
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.white.opacity(0.8))
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 6)
        .btHudGlass()
    }

    private var breakModePill: some View {
        HStack(spacing: 4) {
            BreakRackGlyph(color: HUDStyle.accent, size: 13)
            Text("开球 · \(vm.breakRunner.map { BreakFlowRunner.title(for: $0.game) } ?? "")")
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 6)
        .btHudGlass()
    }

    private var dailyBreakModePill: some View {
        HStack(spacing: 6) {
            BreakRackGlyph(color: HUDStyle.accent, size: 13)
            Text(dailyController.game?.displayName ?? preferences.dailyClearanceGame.displayName)
            BTHudMetricSeparator()
            if dailyController.isAutomaticallyBreaking {
                ProgressView().controlSize(.mini).tint(HUDStyle.accent)
                Text("正在开球")
            } else {
                Text("待手动开球")
            }
        }
        .font(.system(size: 13, weight: .semibold, design: .rounded))
        .foregroundStyle(.white.opacity(0.92))
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 6)
        .btHudGlass()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dailyClearance.breakStatus")
    }

    private var dailyStatusPill: some View {
        HStack(spacing: 4) {
            Text(dailyController.game?.displayName ?? "清台")
                .foregroundStyle(HUDStyle.accent)
            BTHudMetricSeparator()
            Text(dailyController.assignedGroup?.displayName ?? (dailyController.game == .chineseEightBall ? "开放局" : "第\(dailyController.visitCount)次上手"))
            BTHudMetricSeparator()
            Text(vm.aimSelectionLabel(orientation: pocketOrientation))
            BTHudMetricSeparator()
            Text("余 \(dailyController.remainingBallCount)")
            BTHudMetricSeparator()
            Text("\(dailyController.visitSummary)")
            BTHudMetricSeparator()
            Text("\(dailyController.foulCount) 犯")
            BTHudMetricSeparator()
            Text(formatDuration(dailyController.elapsedSeconds))
        }
        .font(.system(size: 11, weight: .semibold, design: .rounded))
        .foregroundStyle(.white.opacity(0.92))
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .padding(.horizontal, Spacing.sm)
        .padding(.vertical, 7)
        .btHudGlass()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("每日清台，\(dailyController.game?.displayName ?? "清台")，\(aimModeLabel)模式，剩余 \(dailyController.remainingBallCount) 球，\(dailyController.visitSummary)，\(dailyController.foulCount) 次犯规，用时 \(formatDuration(dailyController.elapsedSeconds))")
        .accessibilityIdentifier("dailyClearance.hud")
    }

    /// 规则对局 HUD（条 15.10）：记分牌 + 当前击球方。
    private var gamePill: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 4) {
                gameScoreLabel
                if !currentPlayerLabel.isEmpty {
                    BTHudMetricSeparator()
                    gamePlayerLabel
                }
            }
            .fixedSize(horizontal: true, vertical: false)
            VStack(alignment: .leading, spacing: 2) {
                gameScoreLabel
                if !currentPlayerLabel.isEmpty { gamePlayerLabel }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 6)
        .btHudGlass()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("freeplay.gameStatus")
    }

    private var gameScoreLabel: some View {
        HStack(spacing: 4) {
            Image(systemName: "person.2")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(HUDStyle.accent)
            Text(layoutLanguage.dailyMessage(scoreboardText))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
        }
    }

    private var gamePlayerLabel: some View {
        Text(layoutLanguage.dailyMessage(currentPlayerLabel))
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundStyle(HUDStyle.accent)
            .lineLimit(1)
            .accessibilityLabel(layoutLanguage.text(.freeCurrentPlayer)
                .replacingOccurrences(of: "{player}", with: layoutLanguage.dailyMessage(currentPlayerLabel)))
    }

    private var scratchPill: some View {
        HStack(spacing: 4) {
            Circle().fill(Color.btDestructive).frame(width: 6, height: 6)
            Text("预计母球进袋")
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.btDestructive)
                .lineLimit(1)
        }
        .padding(.horizontal, Spacing.md)
        .padding(.vertical, 6)
        .background(Color.btDestructive.opacity(0.16), in: Capsule())
        .fixedSize(horizontal: true, vertical: false)
    }

    // MARK: - Bottom bar

    private var cameraToggle: some View {
        Button(is3D ? "3D" : "2D") {
            vm.cancelPowerRelease()
            showSpinPad = false
            toggleDailyCamera()
        }
        .font(.btSubheadlineSemibold)
        .frame(minWidth: 44, minHeight: 44)
        .accessibilityLabel(layoutLanguage.text(is3D ? .replay2D : .replay3D))
        .accessibilityValue(is3D ? "3D" : "2D")
        .accessibilityIdentifier("freeplay.cameraMode")
    }

    private var cameraFocus: some View {
        Button(layoutLanguage.text(vm.isBreakMode ? .tableBreakView : .tableReturnAim)) { ShotPlayCamera.focus(on: vm) }
            .buttonStyle(.plain)
            .font(.btFootnote)
            .foregroundStyle(HUDStyle.accent)
            .padding(.horizontal, Spacing.sm)
            .frame(minHeight: 44)
            .disabled(!ShotPlayCamera.canFocus(on: vm))
            .accessibilityIdentifier("freeplay.focus")
    }

    private func breakEntryFrame(_ proxy: ShotStageProxy) -> CGRect {
        let size = vm.canCycleBankAlternatives
            ? CGSize(width: 48, height: 30 + 8 + ShotStageMetrics.breakButtonSize.height)
            : ShotStageMetrics.breakButtonSize
        return is3D ? ShotPerspectiveLayout(sceneSize: proxy.sceneSize).bottomLeadingFrame(size: size)
            : proxy.bottomLeadingFrame(size: size)
    }

    private func bottomBar(_ proxy: ShotStageProxy) -> some View {
        Group {
            if let runner = vm.breakRunner {
                if isDailyClearance, dailyController.isAutomaticallyBreaking {
                    dailyAutomaticBreakBar
                } else {
                    BreakControlBar(runner: runner, showsCancel: !isDailyClearance,
                                    onRerack: isDailyClearance ? { dailyController.confirmRerack() } : nil, onCancel: {
                        pendingGame = nil
                        vm.cancelBreakFlow()
                    })
                }
            } else if isDailyClearance, dailyController.isCompleted {
                dailyCompletionBar
            } else if isDailyClearance, dailyController.phase == .failed {
                dailyFailureBar
            } else if is3D {
                HStack(spacing: Spacing.sm) {
                    ShotObservationMenu(vm: vm, identifierPrefix: "freeplay")
                    Text(vm.onTableKeys.contains(PositionPlayBall.cueKey) ? "拖动母球摆位" : "切回2D补回母球")
                        .font(.btCaption)
                        .foregroundStyle(Color.btTextSecondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    cameraFocus
                }
                .padding(.horizontal, Spacing.lg)
            } else {
                paletteBar(proxy)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(HUDStyle.panelBackground)
        .overlay(alignment: .top) { Divider().overlay(Color.white.opacity(0.08)) }
        .environment(\.colorScheme, .dark)
    }

    private var dailyAutomaticBreakBar: some View {
        HStack(spacing: Spacing.sm) {
            ProgressView().tint(HUDStyle.accent)
            Text("正在自动开球，停稳后直接开始")
                .font(.btCallout)
                .foregroundStyle(.white.opacity(0.88))
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dailyClearance.autoBreaking")
    }

    private var dailyCompletionBar: some View {
        VStack(spacing: Spacing.xs) {
            BTNoticeContent(message: .init(dailyResultSummary, tone: .success), compact: true, textOnly: true)
            Button(layoutLanguage.text(.layoutNewRack)) { dailyController.replay() }
                .buttonStyle(BTSceneDecisionActionStyle(isPrimary: true))
                .accessibilityIdentifier("dailyClearance.replay")
        }
    }

    private var dailyResultSummary: String {
        let kind = dailyController.completion?.completionKind
        let language = layoutLanguage
        let title: String
        if kind == .systemBreakRun {
            let game = dailyController.game?.displayName(in: language) ?? ""
            title = language.text(.freeSystemRunout).replacingOccurrences(of: "{game}", with: game)
        } else {
            title = language.dailyMessage(kind?.displayName ?? "今日已清台")
        }
        var parts = [title, language.dailyMessage(dailyController.visitSummary)]
        if dailyController.foulCount > 0 {
            parts.append(language.countText(.freeFouls, dailyController.foulCount))
        }
        parts.append(formatDuration(dailyController.elapsedSeconds))
        return dailyTerminalText(parts.joined(separator: " · "))
    }

    private func dailyTerminalText(_ result: String) -> String {
        guard let summary = dailyController.scoreSummary else { return result }
        return result + "\n" + summary.dailyText(in: layoutLanguage)
    }

    private var dailyFailureBar: some View {
        VStack(spacing: Spacing.xs) {
            BTNoticeContent(message: .init(dailyTerminalText(layoutLanguage.dailyMessage(dailyController.statusText)), tone: .warning), compact: true, textOnly: true)
            Button(layoutLanguage.text(.hudRepeatBreak)) { requestDailyRerack() }
                .buttonStyle(BTSceneDecisionActionStyle(isPrimary: true))
                .accessibilityIdentifier("dailyClearance.rerack")
        }
    }

    private var strikeEnabled: Bool {
        !isTemporaryTopDown && (!isRackPractice || rackController.canStrike) && !dailyDecisionActive && !isDailyResult && (!isDailyClearance || dailyController.breakChoices.isEmpty) && !vm.isPlaying && !vm.shotControlsBusy && !vm.cameraTransitionBusy && (vm.isFeasible || (isDailyClearance && dailyController.missingStep != nil))
    }

    private var dailyResultLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Spacing.sm))
            : AnyLayout(HStackLayout(spacing: Spacing.md))
    }

    // MARK: - Palette bar（G8 + G21：BTReferenceBallPalette；P10.1 只读参考）

    private func paletteBar(_ proxy: ShotStageProxy) -> some View {
        let libraryWidth = proxy.libraryWidth
        return BTReferenceBallPalette(
            ballDiameter: proxy.paletteBallDiameter,
            libraryWidth: libraryWidth,
            isOnTable: { vm.onTableKeys.contains($0) },
            onTap: { key, onTable in
                if onTable { vm.pulseTableBall(key) }
                else if !isDailyClearance, key == PositionPlayBall.cueKey {
                    vm.placeFromPalette(key)
                }
                else { flash("本页从开球开始，不支持手动摆球") }
            }
        )
    }

    // MARK: - Toolbar menu

    private var aimModeLabel: String { if sequenceReadOnly { return "跟随示范" }; return vm.aimMode == .pocket ? "进袋" : "自由" }

    private var dailyMenuAimLabel: String {
        if sequenceReadOnly { return layoutLanguage.text(.hudFollowDemo) }
        return layoutLanguage.text(vm.aimMode == .pocket ? .tablePocketMode : .tableFreeMode)
    }

    private var dailyTrajectorySelection: Int {
        is3D && page3DHidden ? 3 : pagePreferences.trajectoryDetail.rawValue
    }

    private var dailyTrajectoryLabel: String {
        dailyTrajectorySelection == 3 ? layoutLanguage.text(.tableHideLines) : pagePreferences.trajectoryDetail.tableLabel(in: layoutLanguage)
    }

    @ViewBuilder private var moreMenu: some View {
        if usesCoreTemplate {
            Button { presentDaily(.more) } label: {
                Image(systemName: BTIcon.menuCircle)
                    .frame(width: 44, height: 44).contentShape(Rectangle())
                    .background { BTHUDControlBackground(shape: Circle(), normal: HUDStyle.controlBackground) }
            }
            .buttonStyle(.plain).foregroundStyle(.white)
            .disabled(vm.isPlaying || dailyDecisionActive || !dailyController.breakChoices.isEmpty)
            .accessibilityLabel(layoutLanguage.text(.layoutMore)).accessibilityIdentifier("freeplay.moreMenu")
            .accessibilityFocused($dailyMoreFocused)
        } else {
            BTSolverMoreMenu(scene: vm.scene, labelOpacity: 0.9, accessibilityId: "freeplay.moreMenu",
                showsAimCloseupToggle: true, pageExtras: {
                    Section {
                        if rules != nil {
                            Button(layoutLanguage.text(.hudEndGame), systemImage: "flag.checkered") { endGame(); flash(layoutLanguage.text(.hudGameEnded)) }
                        }
                        Button(layoutLanguage.text(.tableClear), systemImage: "trash") { showClearTableConfirm = true }
                    }
                })
        }
    }

    private func presentDaily(_ presentation: DailyHUDPresentation) {
        vm.cancelPowerRelease()
        showSpinPad = presentation == .transparency
        dailyPresentation = presentation
    }

    private func closeDailyPresentation() {
        dailyPresentation = nil
        dailyMoreFocused = true
    }

    private var rootMenuGrouping: DailyHUDMenuPanel.Grouping {
        if isDailyClearance { return .dailyRoot }
        return usesSharedMenuGroups ? .tableRoot : .flat
    }

    private func dailyMenuPanel(_ presentation: DailyHUDPresentation, availableSize: CGSize) -> some View {
        DailyHUDMenuPanel(title: presentation.menuTitle(in: layoutLanguage), items: dailyMenuItems(for: presentation),
            availableSize: availableSize, onBack: { dailyPresentation = .more }, onClose: closeDailyPresentation,
            fitsShortOptions: presentation == .aim || presentation == .trajectory || presentation == .ghostBall,
            explanation: presentation == .ghostBall ? preferencePage.hudGhostReference(in: layoutLanguage) : nil,
            grouping: presentation == .more ? rootMenuGrouping : .flat)
    }

    private func dailyMenuItems(for presentation: DailyHUDPresentation) -> [DailyHUDMenuItem] {
        if let formation, isFormationEditor {
            return [
                .init(id: "menu.tableGrid", group: .table, title: layoutLanguage.text(.hudGrid), selected: pagePreferences.enabled(.grid), action: {
                    setPagePreference(.grid, pagePreferences.enabled(.grid) ? 0 : 1)
                }),
                .init(id: "formation.snap", group: .formation, title: layoutLanguage.text(.hudAutoSnap), selected: formation.snapEnabled, action: {
                    formation.snapEnabled.toggle()
                }),
                .init(id: "formation.fit", group: .table, title: layoutLanguage.text(.hudFit), action: {
                    vm.scene.cameraRig?.resetTopDownZoom(); closeDailyPresentation()
                }),
                .init(id: "controlLayout.open", group: .controls, title: layoutLanguage.text(.layoutOpen), detail: controlLayoutBusy ? layoutLanguage.text(.layoutBusy) : nil,
                    disclosure: true, disabled: controlLayoutBusy, action: {
                        guard !controlLayoutBusy else { return }
                        closeDailyPresentation(); editingControlLayout = true
                    }),
                .init(id: "formation.clearLines", group: .formation, title: layoutLanguage.text(.hudClearLines), disabled: formation.drawing.lines.isEmpty, action: {
                    formation.clearDrawing(); closeDailyPresentation()
                }),
                .init(id: "formation.clear", group: .formation, title: layoutLanguage.text(.hudClearObjects), disabled: formation.editTool != nil, action: {
                    formation.showClear = true; closeDailyPresentation()
                })]
        }
        return standardDailyMenuItems(for: presentation)
    }
    private func standardDailyMenuItems(for presentation: DailyHUDPresentation) -> [DailyHUDMenuItem] {
        let disabled = vm.isPlaying || vm.isBreakMode || isDailyResult
        switch presentation {
        case .ghostBall:
            guard let style = pagePreferences.ghostBallStyle else { return [] }
            return DailyHUDMenuItem.ghostBallChoices(style: style, disabled: disabled || vm.shotControlsBusy) {
                tablePreferences.setGhostBallStyle($0, for: preferencePage)
                vm.scene.tablePreferences?.ghostBallStyle = $0
            }
        case .aim:
            if let items = editor?.aimItems { return closingEditorMenuItems(items) }
            return [(layoutLanguage.text(.tablePocketMode), PositionPlayViewModel.AimMode.pocket), (layoutLanguage.text(.tableFreeMode), .free)].map { title, mode in
                DailyHUDMenuItem(id: "dailyClearance.aim.\(mode == .free ? "free" : "pocket")", title: title,
                    selected: vm.aimMode == mode, disabled: disabled, action: {
                        if editablePalette { vm.setPreferredAimMode(mode) }
                        else if mode != vm.aimMode { vm.toggleAimMode() }
                    })
            }
        case .trajectory:
            let values = (is3D ? [3] : []) + [TrajectoryDetail.minimal.rawValue, TrajectoryDetail.core.rawValue, TrajectoryDetail.full.rawValue]
            return values.map { value in
                DailyHUDMenuItem(id: "dailyClearance.trajectory.\(value)",
                    title: value == 3 ? layoutLanguage.text(.tableHideLines) : TrajectoryDetail(rawValue: value)!.tableLabel(in: layoutLanguage),
                    selected: dailyTrajectorySelection == value, disabled: disabled, action: {
                        if value == 3 { page3DHidden = true }
                        else if let detail = TrajectoryDetail(rawValue: value) {
                            if is3D { page3DHidden = false }
                            setPagePreference(.trajectory, Double(detail.rawValue))
                        }
                        vm.hides3DShotAssists = page3DHidden
                        vm.refreshShotAssistVisibility()
                    })
            }
        case .games:
            if usesUnifiedBreakControls {
                return BreakFlowRunner.gameSettingItems(selection: Binding(get: { breakGameBallCount }, set: { count in
                    breakGameBallCount = count
                    vm.selectBreakGame(BreakFlowRunner.game(forBallCount: count))
                }),
                    disabled: vm.isPlaying || vm.shotControlsBusy || vm.breakRunner?.isBusy == true)
                    .map { $0.hudBreakOption(in: layoutLanguage) }
            }
            return DailyClearanceGame.allCases.map { game in
                DailyHUDMenuItem(id: "dailyClearance.game.\(game.rawValue)", title: game.displayName(in: layoutLanguage),
                    selected: game == dailyController.game, action: { selectDailyGame(game) })
            } + [DailyHUDMenuItem(id: "dailyClearance.gameCancel", title: layoutLanguage.text(.layoutCancel), action: closeDailyPresentation)]
        default:
            let camera = DailyHUDMenuItem(id: "freeplay.cameraMode", group: .table, title: layoutLanguage.text(.tableView), detail: is3D ? "3D" : "2D",
                segments: ["2D", "3D"], disabled: isTemporaryTopDown || (isMultiBall && (controlLayoutBusy || editingControlLayout))) {
                    vm.cancelPowerRelease()
                    showSpinPad = false
                    toggleDailyCamera()
                }
            let transparency = DailyHUDMenuItem(id: "dailyClearance.spinTransparencyMenu", group: .controls, title: layoutLanguage.text(.tableOpacity),
                detail: "\(Int((pageSpinTransparency.wrappedValue * 100).rounded()))%", disclosure: true) { presentDaily(.transparency) }
            let grid = DailyHUDMenuItem(id: "menu.tableGrid", group: .table, title: layoutLanguage.text(.settingsGrid), selected: pagePreferences.enabled(.grid)) {
                setPagePreference(.grid, pagePreferences.enabled(.grid) ? 0 : 1)
            }
            let closeup = DailyHUDMenuItem(id: "menu.aimCloseup", group: .shot, title: layoutLanguage.text(.settingsCloseup), selected: pagePreferences.enabled(.closeup)) {
                setPagePreference(.closeup, pagePreferences.enabled(.closeup) ? 0 : 1)
            }
            let aim = DailyHUDMenuItem(id: "dailyClearance.aimModeMenu", group: isTryoutPage ? .tryout : .aim, title: isDailyClearance ? layoutLanguage.text(.hudAimMode) :
                layoutLanguage.text(.hudAimSelection).replacingOccurrences(of: "{mode}", with: dailyMenuAimLabel),
                detail: isDailyClearance ? dailyMenuAimLabel : nil, disclosure: true,
                disabled: sequenceReadOnly || vm.isPlaying || vm.isSequencePlaying || vm.isBreakMode || isDailyResult) {
                    showSpinPad = false; dailyPresentation = .aim
                }
            let trajectory = DailyHUDMenuItem(id: "dailyClearance.trajectoryMenu", group: .shot, title: isDailyClearance ? layoutLanguage.text(.tablePaths) :
                layoutLanguage.text(.tablePathMode).replacingOccurrences(of: "{mode}", with: dailyTrajectoryLabel),
                detail: isDailyClearance ? dailyTrajectoryLabel : nil, disclosure: true, disabled: disabled) { dailyPresentation = .trajectory }
            var aimItems = [aim]
            if hasRecommendationPreference, !sequenceReadOnly,
               !(isDailyClearance && dailyController.scoringEnabled), !(isMultiBall && multiBallController.isPlanning) {
                let enabled = tablePreferences.automaticRecommendation(for: preferencePage)
                aimItems.append(.automaticRecommendation(enabled: enabled, disabled: disabled || vm.shotControlsBusy) {
                    vm.setAutomaticRecommendation(!enabled)
                    tablePreferences.setAutomaticRecommendation(!enabled, for: preferencePage)
                })
            }
            let separation = DailyHUDMenuItem(id: "freeplay.separation", group: .shot, title: layoutLanguage.text(.settingsSeparation),
                selected: pagePreferences.enabled(.separation)) { setPagePreference(.separation, pagePreferences.enabled(.separation) ? 0 : 1) }
            let layout = DailyHUDMenuItem(id: "controlLayout.open", group: .controls, title: layoutLanguage.text(.layoutOpen), detail: controlLayoutBusy ? layoutLanguage.text(.layoutBusy) : nil,
                disclosure: true, disabled: controlLayoutBusy) {
                    guard !controlLayoutBusy else { return }
                    closeDailyPresentation()
                    showSpinPad = false
                    editingControlLayout = true
                }

            if isDailyClearance {
                var items: [DailyHUDMenuItem] = [
                    .init(id: "dailyClearance.displaySettings", title: TableMenuGroup.table.title(in: layoutLanguage)), camera, grid,
                    .init(id: "dailyClearance.shotSettings", title: TableMenuGroup.shot.title(in: layoutLanguage)), closeup, trajectory, separation,
                    .init(id: "dailyClearance.aimSettings", title: TableMenuGroup.aim.title(in: layoutLanguage))
                ] + aimItems
                items += [.init(id: "dailyClearance.controlSettings", title: layoutLanguage.text(.layoutGroup)), transparency]
                if preferencePage.usesFreeControlLayout { items.append(layout) }
                let enabled = dailyController.scoringEnabled
                items += [
                    .init(id: "dailyClearance.gameplaySettings", title: TableMenuGroup.gameplay.title(in: layoutLanguage)),
                    .init(id: "dailyClearance.changeGame", group: .gameplay, title: layoutLanguage.text(.tableBreakGame), disclosure: true, action: { dailyPresentation = .games }),
                    .init(id: "dailyClearance.scoringMode", group: .gameplay, title: layoutLanguage.text(.hudScoring), detail: layoutLanguage.text(enabled ? .hudYes : .hudNo),
                          segments: [layoutLanguage.text(.hudYes), layoutLanguage.text(.hudNo)], disabled: vm.isPlaying || vm.shotControlsBusy || isTemporaryTopDown || isDailyResult || vm.breakRunner?.isBusy == true,
                          action: { dailyController.toggleScoring() })
                ]
                if let last = dailyController.scoreSummary?.last {
                    items.append(.init(id: "dailyClearance.scoreDetails", group: .gameplay, title: layoutLanguage.text(.hudLastScore),
                        disclosure: true, action: { closeDailyPresentation(); positionScoreDetail = last.details }))
                }
                if let style = pagePreferences.ghostBallStyle {
                    let index = items.firstIndex { $0.id == "dailyClearance.trajectoryMenu" } ?? items.endIndex
                    items.insert(.init(id: "menu.ghostBall", group: .shot, title: layoutLanguage.text(.tableGhost), detail: style.hudSummary(in: layoutLanguage),
                        disclosure: true, disabled: disabled || vm.shotControlsBusy,
                        action: { dailyPresentation = .ghostBall }), at: index)
                }
                items.insertTargetContactPoint(for: preferencePage, scene: vm.scene, preferences: tablePreferences)
                return items
            }

            let displayHeading = DailyHUDMenuItem(id: "dailyClearance.displaySettings", title: layoutLanguage.text(.tableDisplay))
            let shotHeading = DailyHUDMenuItem(id: "dailyClearance.shotSettings", title: layoutLanguage.text(.hudShotSettings))
            let layoutItems = preferencePage.usesFreeControlLayout ? [layout] : []
            var shotDisplay = [trajectory]
            if let style = pagePreferences.ghostBallStyle {
                shotDisplay.append(.init(id: "menu.ghostBall", group: .shot, title: layoutLanguage.text(.tableGhost), detail: style.hudSummary(in: layoutLanguage),
                    disclosure: true, disabled: disabled || vm.shotControlsBusy,
                    action: { dailyPresentation = .ghostBall }))
            }
            if editor?.allowsSeparationAssist != false { shotDisplay.append(separation) }

            var items = [displayHeading, camera]
            if let mode = editor?.modeItem {
                items += [shotHeading, mode] + aimItems + [grid, closeup] + shotDisplay
                items += [transparency] + layoutItems
            } else if isEditor || isRackPractice {
                items += [grid, closeup, transparency] + layoutItems
                items += [shotHeading] + shotDisplay + aimItems
            } else {
                items += [transparency, grid, closeup] + layoutItems
                items += [shotHeading] + aimItems + shotDisplay
            }
            if isShotSimulation {
                items.append(.init(id: "shotSimulation.reset", group: .formation, title: layoutLanguage.text(.tableResetBalls), disabled: disabled, action: {
                    closeDailyPresentation(); ruleNotices.clear(); vm.loadBoard(ShotSimulationView.defaultBoard)
                }))
            } else if isStandard {
                items.append(.init(id: "freeplay.clearTable", title: layoutLanguage.text(.tableClear), disabled: disabled, action: {
                    closeDailyPresentation(); showClearTableConfirm = true
                }))
            }
            if isRackPractice {
                items += [
                    .init(id: "\(rackPrefix).practice", title: layoutLanguage.text(.practice)),
                    .init(id: "\(rackPrefix).settings", group: .practice, title: layoutLanguage.text(.templateSettings), disclosure: true, disabled: disabled, action: { closeDailyPresentation(); rackController.showSettings = true })
                ]
            }
            if isMultiBall {
                if multiBallController.isPlanning {
                    if let score = multiBallController.scores.last {
                        items.append(.init(id: "multiBall.scoreDetails", group: .practice, title: layoutLanguage.text(.hudLastScore), disclosure: true,
                            disabled: disabled, action: { closeDailyPresentation(); positionScoreDetail = score.details }))
                    }
                    items.append(.init(id: "multiBall.retryShot", group: .practice, title: layoutLanguage.text(.hudRetryPrevious), disabled: disabled || !multiBallController.canUndo,
                        action: { closeDailyPresentation(); multiBallController.undo() }))
                }
                items.append(.init(id: "multiBall.next", group: .practice, title: layoutLanguage.text(.hudNextRack), disabled: disabled, action: {
                    closeDailyPresentation(); multiBallController.nextRack()
                }))
            }
            items += closingEditorMenuItems(editor?.menuItems ?? [])
            if isEditor && !vm.isBreakMode && vm.canCycleBankAlternatives {
                items.append(.init(id: "composer.nextBankAlternative", group: .solutions, title: layoutLanguage.text(.layoutNextSolution), disabled: disabled, action: { closeDailyPresentation(); vm.nextBankAlternative() }))
            }
            if usesUnifiedBreakControls {
                items.append(.init(id: "break.settings", group: .gameplay, title: layoutLanguage.text(.tableBreakGame),
                    detail: BreakFlowRunner.game(forBallCount: breakGameBallCount).hudTitle(in: layoutLanguage),
                    disclosure: true, disabled: vm.isPlaying || vm.shotControlsBusy || vm.breakRunner?.isBusy == true,
                    action: { dailyPresentation = .games }))
            }
            if isStandard && rules != nil {
                items.append(.init(id: "freeplay.endGame", title: layoutLanguage.text(.hudEndGame), disabled: disabled, action: {
                    closeDailyPresentation(); endGame(); flash(layoutLanguage.text(.hudGameEnded))
                }))
            }
            if isManualBreakPage && !usesUnifiedBreakControls && vm.isBreakMode {
                items.append(.init(id: "freeplay.cancelBreak", title: layoutLanguage.text(.hudCancelBreak), disabled: vm.breakRunner?.isBusy == true, action: {
                    closeDailyPresentation(); pendingGame = nil; vm.cancelBreakFlow()
                }))
            }
            items.insertTargetContactPoint(for: preferencePage, scene: vm.scene, preferences: tablePreferences)
            return items
        }
    }

    private func closingEditorMenuItems(_ items: [DailyHUDMenuItem]) -> [DailyHUDMenuItem] {
        items.map { item in
            var result = item
            if item.selected == nil, item.segments.isEmpty, let action = item.action {
                result.action = { showSpinPad = false; closeDailyPresentation(); action() }
            }
            return result
        }
    }

    private var navigationStatusText: String? {
        if usesUnifiedBreakControls, let runner = vm.breakRunner { return runner.actionRequiredMessage }
        if isDailyClearance { return dailyController.statusText.isEmpty ? nil : dailyController.statusText }
        if is3D, vm.breakRunner?.phase == .racked, vm.breakRunner?.simulationFailure == nil {
            return "刻度轮调方向 · 拖动母球摆位"
        }
        if !vm.isPlaying, vm.breakRunner == nil, rulingText.isEmpty { return nil }
        return vm.breakRunner?.statusText(isPerspective: is3D)
            ?? (vm.showsShotComputationStatus ? "求解中…"
                : (!vm.isPlaying && !rulingText.isEmpty ? rulingText : vm.statusText))
    }

    private func requestDailyRerack() {
        guard !isTemporaryTopDown else { return }
        vm.cancelPowerRelease()
        if dailyController.newChallengeRequiresPro { dailyController.confirmRerack(); return }
        presentDaily(.rerack)
    }

    private func selectDailyGame(_ game: DailyClearanceGame) {
        guard game != dailyController.game else { closeDailyPresentation(); return }
        if dailyController.newChallengeRequiresPro {
            closeDailyPresentation(); dailyController.changeGame(game); return
        }
        if dailyController.shotCount > 0, !dailyController.isCompleted {
            dailyPresentation = .gameChange(game)
        } else {
            closeDailyPresentation()
            dailyController.changeGame(game)
        }
    }

    private func formatDuration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        return String(format: "%02d:%02d", total / 60, total % 60)
    }

    private func localizedRuleNotice(_ raw: String) -> String {
        isMultiBall ? layoutLanguage.multiMessage(raw) : layoutLanguage.freeTableNotice(raw)
    }

    private func flash(_ message: String, tone: BTToastTone = .success) {
        ruleNotices.show(message, tone: tone, priority: tone == .warning ? .selection : .ruling, localize: localizedRuleNotice)
    }
}

#if DEBUG
private extension FreePlayView {
    var dailyCameraPreviewControls: some View {
        VStack(spacing: Spacing.xs) {
            if cameraPreviewExpanded {
                HStack(spacing: Spacing.sm) {
                    ForEach(CameraRig.DailyPreviewProfile.allCases, id: \.rawValue) { profile in
                        Button(profile.title) {
                            cameraPreviewProfile = profile
                            vm.scene.cameraRig?.dailyPreviewProfile = profile
                            vm.requestPlayerView(.thirdPerson, focusTarget: true)
                        }
                        .foregroundStyle(cameraPreviewProfile == profile ? HUDStyle.accent : HUDStyle.valueMeasured)
                        .accessibilityIdentifier("cameraPreview.profile.\(profile.rawValue)")
                        .accessibilityValue(cameraPreviewProfile == profile ? "已选中" : "未选中")
                    }
                    Menu(cameraPreviewScenarioTitle) {
                        ForEach(0..<4) { index in
                            Button(Self.cameraPreviewScenarioNames[index]) { loadDailyCameraPreviewScenario(index) }
                        }
                    }
                    .accessibilityIdentifier("cameraPreview.scenario")
                    Button(cameraPreviewSteady ? "定高低敏 ✓" : "原有手势") {
                        cameraPreviewSteady.toggle()
                        vm.scene.cameraRig?.dailyPreviewSteadyInput = cameraPreviewSteady
                    }
                    .foregroundStyle(cameraPreviewSteady ? HUDStyle.accent : HUDStyle.valueMeasured)
                    .accessibilityIdentifier("cameraPreview.gesture")
                    Button("回到沿杆") { vm.requestPlayerView(.thirdPerson, focusTarget: true) }
                        .accessibilityIdentifier("cameraPreview.reset")
                }
                .disabled(vm.isPlaying || vm.shotControlsBusy || vm.cameraTransitionBusy)
                Text("仅观察效果对照 · B：眼高84cm / 库外38cm · C：眼高80cm / 库外50cm · 均48°")
                    .font(.btCaption)
                    .foregroundStyle(HUDStyle.labelColor)
                    .allowsHitTesting(false)
            }
            Button(cameraPreviewExpanded ? "收起对照" : "展开对照") { cameraPreviewExpanded.toggle() }
                .accessibilityIdentifier("cameraPreview.collapse")
        }
        .font(.btCaption)
        .buttonStyle(.plain)
        .foregroundStyle(.tint)
        .controlSize(.regular)
        .padding(Spacing.sm)
        .background(HUDStyle.panelBackground, in: RoundedRectangle(cornerRadius: BTRadius.md))
        .padding(.bottom, Spacing.xs)
    }

    static let cameraPreviewScenarioNames = ["长台远球", "短距离球", "大角度球", "母球近库", "母球近长库", "反向长台", "目标贴短库", "反侧近长库", "中袋右切", "中袋左切", "同库薄球", "反角袋", "紧邻直球", "大切角近角库"]
    var cameraPreviewScenarioTitle: String { Self.cameraPreviewScenarioNames[cameraPreviewScenario] }

    func loadDailyCameraPreviewScenario(_ index: Int) {
        guard showsCameraPreview || cameraReviewScenario != nil, !vm.isPlaying, let rig = vm.scene.cameraRig else { return }
        cameraPreviewScenario = index
        showSpinPad = false
        rig.dailyPreviewProfile = cameraPreviewProfile
        rig.dailyPreviewSteadyInput = cameraPreviewSteady
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        // Fixture inputs are world X/Z metres. The normal daily solver determines the actual cue direction.
        let configurations: [(SCNVector3, SCNVector3, Int)] = [
            (SCNVector3(-1.05, 0, -0.34), SCNVector3(0.80, 0, 0.36), 3),
            (SCNVector3(0.25, 0, 0.04), SCNVector3(0.58, 0, 0.22), 3),
            (SCNVector3(-0.65, 0, 0.48), SCNVector3(0.05, 0, 0.05), 4),
            (SCNVector3(-1.229, 0, -0.40), SCNVector3(-0.40, 0, -0.03), 3),
            (SCNVector3(-0.35, 0, -0.592), SCNVector3(0.45, 0, 0.20), 3),
            (SCNVector3(1.05, 0, 0.34), SCNVector3(-0.80, 0, -0.36), 0),
            (SCNVector3(0.25, 0, -0.30), SCNVector3(1.20, 0, 0.32), 3),
            (SCNVector3(0.35, 0, 0.592), SCNVector3(-0.45, 0, -0.20), 0),
            (SCNVector3(-0.80, 0, -0.12), SCNVector3(-0.12, 0, 0.30), 5),
            (SCNVector3(0.80, 0, 0.12), SCNVector3(0.12, 0, -0.30), 4),
            (SCNVector3(-0.95, 0, -0.55), SCNVector3(0.70, 0, -0.52), 1),
            (SCNVector3(0.75, 0, -0.40), SCNVector3(-0.55, 0, 0.25), 2),
            (SCNVector3(0, 0, -0.40), SCNVector3(0, 0, -0.45725), 4),
            (SCNVector3(-1.20, 0, -0.57), SCNVector3(1.20, 0, -0.38), 3)
        ]
        let config = configurations[index]
        func normalized(_ point: SCNVector3) -> CanvasPoint {
            let p = AngleSceneCalculator.sceneToNormalized(position: point)
            return CanvasPoint(x: Double(p.x), y: Double(p.y))
        }
        vm.loadBoard(BoardSnapshot(onTable: [
            PositionPlayBall.cueKey: normalized(config.0), "_1": normalized(config.1),
            "_2": normalized(SCNVector3(-0.95, 0, 0.36)),
            "_8": normalized(SCNVector3(0.91, 0, -0.16))
        ]))
        vm.velocity = 2.5
        vm.selectTarget(key: "_1")
        vm.selectPocket(at: config.2)
        dailyController.savePlacedBoard()
    }
}
#endif

#Preview("Dark") {
    NavigationStack { FreePlayView() }
        .preferredColorScheme(.dark)
}

/// Viewing actions deliberately use ShotPlayCamera, never the shot-selection handlers.
struct ShotObservationMenu: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var vm: PositionPlayViewModel
    let identifierPrefix: String
    var overviewYaw: Float? = nil

    var body: some View {
        Menu {
            Button(language.text(.tableViewAll), systemImage: "rectangle") {
                if let overviewYaw {
                    vm.scene.cameraRig?.observeWholeTable(yaw: overviewYaw)
                    vm.scene.discardSavedPerspectiveView()
                } else { ShotPlayCamera.observeWholeTable(on: vm) }
            }
            .accessibilityIdentifier("\(identifierPrefix).observe.table")
            Button(language.text(.tableViewCue), systemImage: "circle") {
                ShotPlayCamera.observeBall(PositionPlayBall.cueKey, on: vm)
            }
            .disabled(!isVisible(PositionPlayBall.cueKey))
            .accessibilityIdentifier("\(identifierPrefix).observe.cue")
            Button(language.text(.tableViewObject), systemImage: "scope") {
                if let key = vm.selectedTargetKey { ShotPlayCamera.observeBall(key, on: vm) }
            }
            .disabled(!isVisible(vm.selectedTargetKey))
            .accessibilityIdentifier("\(identifierPrefix).observe.target")
            Button(language.text(.tableViewPocket), systemImage: "viewfinder") {
                ShotPlayCamera.observePocket(vm.selectedPocketIndex, on: vm)
            }
            .disabled(!(0..<6).contains(vm.selectedPocketIndex))
            .accessibilityIdentifier("\(identifierPrefix).observe.pocket")
        } label: {
            Label(language.text(.tableViewpoint), systemImage: "viewfinder")
                .font(.btFootnote)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(HUDStyle.accent)
        .accessibilityHint(language.text(.tableViewpointHint))
        .accessibilityIdentifier("\(identifierPrefix).observation")
    }

    private func isVisible(_ key: String?) -> Bool {
        guard let key, let node = vm.scene.allBallNodes[key] else { return false }
        return !node.isHidden
    }
}

#Preview("Observation Light") {
    ShotObservationMenu(vm: PositionPlayViewModel(), identifierPrefix: "preview")
        .preferredColorScheme(.light)
}

#Preview("Observation Dark") {
    ShotObservationMenu(vm: PositionPlayViewModel(), identifierPrefix: "preview")
        .preferredColorScheme(.dark)
}

// MARK: - Daily 2D landscape stage

/// Static top-down carpet; the atlas repeats use the same metre scale as BakedTrainingRoom.

private extension FreePlayView {
    var dailyControlColumnWidth: CGFloat { DailyLayoutMetrics.controlColumnWidth }
    var dailyTableLift: CGFloat { DailyLayoutMetrics.tableLift }
    var dailyRulerWidth: CGFloat { DailyLayoutMetrics.rulerWidth }

    @ViewBuilder private var directionWheel: some View {
        if isDailyClearance {
            LiveAimWheel(model: vm, content: makeDirectionWheel)
        } else {
            makeDirectionWheel(vm.breakRunner?.aimWheelDegreesPerPoint ?? vm.aimWheelDegreesPerPoint)
        }
    }

    private func makeDirectionWheel(_ gain: Float) -> BTAimWheel {
        BTAimWheel(onNudge: { delta in
            editor?.onInteraction()
            vm.cancelPowerRelease()
            if let runner = vm.breakRunner { runner.nudgeAim(byDegrees: delta); vm.followManualCameraAim() }
            else { vm.nudgeFreeAim(byDegrees: delta) }
        }, degreesPerPoint: gain,
            degreeHapticEnabled: false, travelHapticEnabled: true,
            onDragActiveChanged: { active in
                if active { daily3DDiagnostics?.input(.aimWheel, intent: .aim) }
                daily3DDiagnostics?.setInteraction(.aimWheel, stage: .aim, active: active)
                dailyAimWheelIsDragging = active
                vm.setAimWheelDragging(active)
            }, visibleWidth: dailyRulerWidth, usesCompactAppearance: true, showsDirectionLabel: false)
    }
    var dailyTopButtonDiameter: CGFloat { DailyLayoutMetrics.topButtonDiameter }
    var dailySpinDiscOpacity: Double {
        #if DEBUG
        if let argument = ProcessInfo.processInfo.arguments.first(where: {
            $0.hasPrefix("-dailyClearance.spinDiscOpacity=")
        }), let value = Double(argument.components(separatedBy: "=").last ?? ""), value.isFinite {
            return min(1, max(0, value))
        }
        #endif
        return 1 - pageSpinTransparency.wrappedValue
    }

    func dailyCarpetUnderlay(sceneSize: CGSize) -> some View {
        let scale = dailySpinPadRect(in: sceneSize).width / CGFloat(dailyPortrait ? AngleSceneCalculator.innerWidth : AngleSceneCalculator.innerLength)
        return Group {
            if usesPhone2DEntry {
                ScreenAnchoredCarpet(style: preferences.roomStyle, pointsPerMetre: scale, scene: vm.scene)
            } else { DailyCarpetBackground(style: preferences.roomStyle, pointsPerMetre: scale) }
        }.ignoresSafeArea()
    }

    private var limitedWindowMessage: some View {
        VStack(spacing: Spacing.sm) {
            Text(layoutLanguage.text(.tableWindowPlay)).font(.btSubheadlineSemibold)
                .accessibilityIdentifier("dailyLayout.limited")
            Text(layoutLanguage.text(.tableWindowSpace)).font(.btFootnote)
        }
        .multilineTextAlignment(.center)
    }

    func dailyLandscapeBody(size: CGSize, leadingSafeArea: CGFloat, trailingSafeArea: CGFloat) -> some View {
        let foundation: DailyLayoutMetrics.Foundation? = .init(size: size,
            leadingSafeArea: dailyHasAuditSize ? 0 : leadingSafeArea, trailingSafeArea: trailingSafeArea,
            halfLength: vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength,
            halfWidth: vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth,
            instrumentHeight: dailyInstrumentHeight,
            palette: dailyFoundationReservation(size: size, safe: dailyHasAuditSize ? 0 : max(leadingSafeArea, trailingSafeArea)))
        let container = DailyLayoutMetrics.Container(size: size, trailingSafeArea: trailingSafeArea)
        // iOS 17's native Menu includes the window safe area in its intrinsic
        // button width when this row extends past the safe boundary. Keep the
        // whole header inside that boundary on the compatibility path; content
        // capacity chooses the appropriate density. iOS 26 keeps its baseline.
        let headerShift: CGFloat
        if foundation != nil { headerShift = 0 }
        else if #available(iOS 26, *) { headerShift = container.headerShift }
        else { headerShift = 0 }
        let sideInset = container.sideInset
        let space = DailyLayoutMetrics.Space(size: size, trailingSafeArea: trailingSafeArea,
            halfLength: vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength,
            halfWidth: vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth,
            instrumentHeight: dailyInstrumentHeight, displayScale: displayScale, allowsDock: dailyAuditAllowsDock, foundation: foundation)
        let palette = foundation.map {
            dailyPalettePlan(size: size, safe: max(leadingSafeArea, trailingSafeArea), foundation: $0)
        }
        let defaultCapacityLimited = space.isLimited || palette?.fits == false
        let isLimited = defaultCapacityLimited && !preservesPersonalControlLayout
        let sceneSize = space.stage.size
        let rulerHeight = foundation?.rulerLength ?? DailyLayoutMetrics.rulerHeight
        let spinBounds = dailySpinPadRect(in: sceneSize)
        let spinLayout = DailyLayoutMetrics.SpinPad(playingRect: spinBounds, displayScale: displayScale,
            maximumExtent: UIDevice.current.userInterfaceIdiom == .pad ? 310 : max(spinBounds.width, spinBounds.height))
        let spinFrame = CGRect(x: space.stage.minX + spinBounds.midX - spinLayout.extent / 2,
                               y: space.stage.minY + spinBounds.midY - spinLayout.extent / 2,
                               width: spinLayout.extent, height: spinLayout.extent)
        let panelTrailingInset = max(4, max(leadingSafeArea, trailingSafeArea)) + dailyWindowControlInsets.right
        let panels = DailyLayoutMetrics.Panels(pageWidth: size.width,
            trailingSafeArea: panelTrailingInset, spinFrame: spinFrame)
        let controls = space.controls
        let hudContent = ZStack(alignment: .topLeading) {
                if let foundation, let palette {
                    dailyFoundationHeader(size: size, safe: max(leadingSafeArea, trailingSafeArea), foundation: foundation, plan: palette)
                        .zIndex(1)
                } else {
                    dailyLandscapeHeader(size: size, leadingAllowance: leadingSafeArea, trailingShift: headerShift)
                        .frame(width: size.width + headerShift, height: DailyLayoutMetrics.headerHeight)
                        .zIndex(1)
                }
                Group {
                    if let formation, isFormationEditor { FormationEditorLeft(session: formation) }
                    else { dailyLeftControls(rulerHeight: rulerHeight, space: space) }
                }
                    .frame(width: space.left.width, height: space.left.height, alignment: .top)
                    .position(x: space.left.midX, y: space.left.midY)
                    .opacity(isLimited ? 0 : 1)
                    .disabled(isLimited)
                    .allowsHitTesting(!isLimited)
                    .accessibilityHidden(isLimited)
                GeometryReader { stage in
                        ZStack {
                            if !isFormationEditor && !vm.isBreakMode && !isDailyResult && vm.showsShotAssists && !showSpinPad && ruleNotices.message == nil {
                                BTAimCloseupOverlay(snapshot: vm.closeupSnapshot,
                                    sceneSize: stage.size, scene: vm.scene,
                                    safeInsets: .init(top: 0, leading: 0, bottom: 28, trailing: 0),
                                    blockedSide: nil, protectsDailySight: true, frameInWindow: stage.frame(in: .global),
                                    placementBounds: dailySpinPadRect(in: stage.size),
                                    protectedFramesInWindow: controlLayoutProtectedFrames)
                            }
                            if showSpinPad {
                                let playingRect = dailySpinPadRect(in: stage.size)
                                BTSceneSpinPadOverlay(spinX: dailySpinX, spinY: dailySpinY, scene: vm.scene,
                                    tableWidth: playingRect.width,
                                    bottomPadding: stage.size.height - playingRect.midY - spinLayout.extent / 2,
                                    fixedCardExtent: spinLayout.extent,
                                    discOpacity: dailySpinDiscOpacity,
                                    cardHorizontalOffset: 0,
                                    isReadOnly: sequenceReadOnly,
                                    onSpinChange: updateDailySpin,
                                    onClose: { showSpinPad = false })
                                    .frame(maxHeight: .infinity, alignment: .bottom)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        #if DEBUG
                        .background {
                            if DailyLayoutProbe.enabled {
                                let bounds = dailySpinPadRect(in: stage.size)
                                let frame = stage.frame(in: .global)
                                Color.clear.accessibilityElement()
                                    .accessibilityIdentifier("dailyLayout.spinGeometry")
                                    .accessibilityValue(Text(verbatim: "innerX=\(frame.minX + bounds.minX) innerY=\(frame.minY + bounds.minY) innerWidth=\(bounds.width) innerHeight=\(bounds.height) extent=\(spinLayout.extent) fits=\(spinLayout.fits)"))
                            }
                        }
                        #endif
                        .overlay(alignment: .top) {
                            VStack(spacing: 4) {
                                dailyFeedbackOverlay.controlLayoutFixedRegion()
                                editor?.overlay
                                    .environment(\.pocketDisplayOrientation, pocketOrientation)
                            }
                                .padding(.top, dailyFeedbackTop(in: stage.size))
                        }
                        .background(Color.clear.accessibilityElement()
                            .accessibilityLabel(layoutLanguage.text(.sceneTable))
                            .accessibilityAddTraits(.isImage)
                            .accessibilityIdentifier("freeplay.stage"))
                        // The actual central stage excludes the header, fixed control lanes
                        // and safe-area/padding. Measure in window points, not a guessed ratio.
                        .preference(key: DailyCameraReadableFrameKey.self,
                                    value: stage.frame(in: .global))
                        .anchorPreference(key: DailyCameraReadableBoundsKey.self, value: .bounds) { $0 }
                    }
                    .frame(width: sceneSize.width, height: sceneSize.height)
                    .position(x: space.stage.midX, y: space.stage.midY)
                    .allowsHitTesting(!isLimited)
                Group {
                    if let formation, isFormationEditor { FormationEditorRight(session: formation, projector: projector) }
                    else { dailyRightControls(rulerHeight: rulerHeight, space: space, pageWidth: size.width, trailingSafeArea: trailingSafeArea) }
                }
                    .frame(width: space.right.width, height: space.right.height, alignment: .top)
                    .position(x: space.right.midX, y: space.right.midY)
                    .opacity(isLimited ? 0 : 1)
                    .disabled(isLimited)
                    .allowsHitTesting(!isLimited)
                    .accessibilityHidden(isLimited)
        }
        .frame(width: size.width + headerShift, alignment: .leading)
        // Measure the background from the page's actual height, not the controls' minimum.
        .frame(height: size.height)
        .controlLayoutHost(page: preferencePage, mode: is3D ? .threeD : .twoD, size: size,
            leading: space.left, trailing: space.right, defaultFits: !defaultCapacityLimited,
            obstacles: foundation.flatMap { palette?.controlLayoutProtectionFrames(table: $0.table) } ?? [],
            busy: controlLayoutBusy,
            handlesInsufficientSpace: false, editing: $editingControlLayout, rulerHeight: rulerHeight,
            primaryTitle: templateStrikeTitle, sequenceReadOnly: sequenceReadOnly,
            editorToolbarTop: palette?.bottomY)
        let sceneContent = hudContent
        .backgroundPreferenceValue(DailyCameraReadableBoundsKey.self) { readableBounds in
            // Resolve the stage anchor in the renderer parent's local coordinates.
            // Navigation hosting can transform window/global frames during entry; caching
            // one frame then subtracting a later global origin leaves the SCNView offscreen.
            // This keeps the same renderer alive as its local frame and projection change.
            GeometryReader { viewport in
                let fullFrame = CGRect(origin: .zero, size: viewport.size)
                let renderFrame = is3D ? fullFrame : (readableBounds.map { viewport[$0] } ?? fullFrame)
                sceneContainer(fpsTrailingInset: is3D ? dailyControlColumnWidth + Spacing.xs + sideInset : nil)
                    .frame(width: renderFrame.width, height: renderFrame.height)
                    .position(x: renderFrame.midX, y: renderFrame.midY)
                    .opacity((preferencePage.usesFreeControlLayout || !editingControlLayout) && (is3D || readableBounds != nil) ? 1 : 0)
                    .allowsHitTesting(!isLimited && !editingControlLayout)
                    .accessibilityHidden(editingControlLayout)
            }
            .ignoresSafeArea()
        }
        .background {
            // Keep the underlay alive while SceneKit resizes its surface between modes.
            // Removing it first exposes the hosting view for one frame on device.
            if usesPhone2DEntry || !is3D || !vm.scene.usesSceneFloorInTopDown { dailyCarpetUnderlay(sceneSize: sceneSize) }
        }
        .environment(\.colorScheme, .dark)
        return sceneContent
        .overlay {
            if isLimited {
                VStack(spacing: Spacing.sm) {
                    ViewThatFits(in: .vertical) {
                        limitedWindowMessage.fixedSize(horizontal: false, vertical: true)
                        ScrollView(.vertical) { limitedWindowMessage }
                    }
                    Button { vm.cancelPowerRelease(); dismiss() } label: { Text(layoutLanguage.text(.back)) }
                        .buttonStyle(BTSceneDecisionActionStyle())
                        .layoutPriority(1)
                        .accessibilityIdentifier("dailyLayout.limitedBack")
                }
                .padding(Spacing.md)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: BTRadius.md))
                .environment(\.colorScheme, .dark)
            }
        }
        .overlay(alignment: .topLeading) {
            if dailyPresentation == nil, manualBreakNeedsConfirmation || !dailyController.breakChoices.isEmpty || isDailyResult {
                Group {
                    if manualBreakNeedsConfirmation { manualBreakConfirmationActions }
                    else if isDailyResult {
                        dailyResultActions(availableHeight: space.stage.height, availableWidth: space.stage.width - 16)
                            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: {
                                dailyResultCardTop = $0
                            }
                            .onDisappear { dailyResultCardTop = nil }
                    }
                    else { dailyRuleChoice }
                }
                .frame(width: min(460, max(148, space.stage.width - 16)))
                .position(x: foundation?.table.midX ?? size.width / 2,
                          y: foundation?.table.midY ?? size.height / 2)
                .accessibilityAddTraits(.isModal)
            }
        }
        .overlay(alignment: .topTrailing) {
            if showSpinTransparency {
                ZStack(alignment: .topTrailing) {
                    Button { showSpinTransparency = false } label: {
                        Color.clear.contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(layoutLanguage.text(.tableCloseTransparency))
                    DailySpinTransparencyPanel(transparency: pageSpinTransparency,
                        availableSize: CGSize(width: min(panels.settingsWidth, max(0, size.width - 2 * Spacing.sm)),
                            height: panels.settingsHeight(pageHeight: size.height, strikeFrame: dailyStrikeFrame)),
                        onClose: { showSpinTransparency = false })
                        .padding(.top, DailyLayoutMetrics.Panels.top)
                        .padding(.trailing, panels.settingsTrailingPadding)
                        .accessibilityAddTraits(.isModal)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .overlay(alignment: .topTrailing) {
            if let presentation = dailyPresentation, presentation != .transparency {
                ZStack(alignment: .topTrailing) {
                    Button { if !presentation.isDecision { closeDailyPresentation() } } label: {
                        Color.clear.contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel(layoutLanguage.text(.tableCloseMenu))
                    if presentation.isDecision {
                        let centerY = is3D ? size.height / 2 : (foundation?.table.midY ?? size.height / 2)
                        let decisionHeight = 2 * min(centerY, size.height - centerY) - 16
                        let decisionWidth = size.width - 2 * max(4, max(leadingSafeArea, trailingSafeArea))
                        Group {
                            if case .gameChange(let game) = presentation {
                                DailyConfirmationCard(title: layoutLanguage.text(.freeSwitchWarning), availableHeight: decisionHeight, availableWidth: decisionWidth, firstTitle: layoutLanguage.text(.freeSwitchConfirm), secondTitle: layoutLanguage.text(.layoutCancel),
                                    firstID: "dailyClearance.gameChangeConfirm", secondID: "dailyClearance.gameChangeCancel",
                                    first: { closeDailyPresentation(); dailyController.changeGame(game) },
                                    second: closeDailyPresentation)
                            } else if presentation == .breakRerack {
                                DailyHUDMenuPanel(title: layoutLanguage.text(.hudRepeatBreak), items: dailyBreakRerackItems,
                                    availableSize: CGSize(width: size.width - 2 * max(4, max(leadingSafeArea, trailingSafeArea)), height: decisionHeight),
                                    onBack: closeDailyPresentation, onClose: closeDailyPresentation, followsAppearance: true)
                            } else { dailyRerackConfirmation(availableHeight: decisionHeight, availableWidth: decisionWidth) }
                        }
                        .position(x: foundation?.table.midX ?? size.width / 2,
                                  y: is3D ? size.height / 2 : (foundation?.table.midY ?? size.height / 2))
                    } else {
                        let available = CGSize(width: size.width - 2 * panelTrailingInset,
                                               height: size.height - DailyLayoutMetrics.Panels.top - 8)
                        ZStack(alignment: .topTrailing) {
                            if preservesRootMenu {
                                // Keep the long list mounted at its own size while a shorter submenu is open.
                                dailyMenuPanel(.more, availableSize: available)
                                    .opacity(presentation == .more ? 1 : 0)
                                    .allowsHitTesting(presentation == .more)
                                    .accessibilityHidden(presentation != .more)
                            }
                            if !preservesRootMenu || presentation != .more {
                                dailyMenuPanel(presentation, availableSize: available)
                            }
                        }
                        .padding(.top, DailyLayoutMetrics.Panels.top)
                        .padding(.trailing, panelTrailingInset)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .overlay {
            if snakeDecisionActive {
                let centerY = is3D ? size.height / 2 : (foundation?.table.midY ?? size.height / 2)
                let failed = rackController.showFailureChoice
                let language = layoutLanguage
                let notice = isMultiBall ? multiBallController.noticeText(in: language) : language.snakeReason(rackController.notice)
                ZStack(alignment: .topLeading) {
                    Color.black.opacity(0.2).contentShape(Rectangle()).onTapGesture { }
                        .accessibilityHidden(true)
                    DailyConfirmationCard(title: failed ? notice : language.text(.multiRestartPrompt),
                        availableHeight: 2 * min(centerY, size.height - centerY) - 16,
                        availableWidth: size.width - 2 * max(4, max(leadingSafeArea, trailingSafeArea)),
                        firstTitle: language.text(failed ? .multiRetryShot : .layoutRestart),
                        secondTitle: language.text(failed ? .layoutRestart : .multiResumePractice),
                        firstID: failed ? "\(rackPrefix).failure.retry" : "\(rackPrefix).restart.confirm",
                        secondID: failed ? "\(rackPrefix).failure.restart" : "\(rackPrefix).restart.cancel",
                        first: { if failed { rackController.undo() } else { showSnakeRestartConfirm = false; rackController.restart() } },
                        second: { if failed { rackController.restart() } else { showSnakeRestartConfirm = false } },
                        firstIsPrimary: failed,
                        scoreDetail: failed && isMultiBall ? multiBallController.failedShotScore?.details : nil)
                        .position(x: foundation?.table.midX ?? size.width / 2, y: centerY)
                }
            }
        }
        .coordinateSpace(name: "freeplay")
        .overlay {
            if let key = draggingKey {
                BTBallPaletteDragGhost(key: key, location: dragLocation, overTable: dragOverTable, placement: projector.palettePreview, projector: projector)
            }
        }
        .environment(\.presentScoreDetails, { positionScoreDetail = $0 })
        .overlay {
            if let detail = positionScoreDetail {
                let score = isMultiBall ? multiBallController.scores.last : nil
                let dailyScore = isDailyClearance ? dailyController.scoreSummary?.last : nil
                let display = score.flatMap { $0.details == detail ? $0.multiDetails(in: layoutLanguage) : nil }
                    ?? dailyScore.flatMap { $0.details == detail ? $0.dailyDetails(in: layoutLanguage) : nil }
                    ?? detail
                BTScoreDetailsOverlay(detail: display,
                    tableRect: spinBounds.offsetBy(dx: space.stage.minX, dy: space.stage.minY), size: size,
                    dismiss: { positionScoreDetail = nil })
            }
        }
        .onChange(of: size) { _, _ in cancelPaletteDrag() }
        .onChange(of: size.height > size.width, initial: true) { _, portrait in
            dailyPortrait = portrait
            vm.scene.pocketDisplayOrientation = .init(portrait: portrait)
            if !is3D { ShotPlayCamera.setMode(portrait ? .topDown2DRotated : .topDown2D, on: vm) }
        }
        .onPreferenceChange(BTCloseupProtectedFramesKey.self) { controlLayoutProtectedFrames = $0 }
        .onPreferenceChange(DailyStrikeFrameKey.self) { frame in
            if dailyStrikeFrame != frame { dailyStrikeFrame = frame }
        }
        .environment(\.dailyHUDControls, true)
        .onPreferenceChange(DailyCameraReadableFrameKey.self) { frame in
            if dailyCameraReadableFrame != frame { dailyCameraReadableFrame = frame }
        }
        .onPreferenceChange(DailyInstrumentHeightKey.self) { height in
            if height.isFinite, height > 0, dailyInstrumentHeight != height {
                dailyInstrumentHeight = height
            }
        }
        #if DEBUG
        .background {
            if isMultiBall, ProcessInfo.processInfo.arguments.contains("-trainingMerge.probe") {
                Color.clear.accessibilityElement().accessibilityIdentifier("multiBall.mergeState")
                    .accessibilityValue(multiBallController.mergeDiagnostic)
            }
            if ProcessInfo.processInfo.arguments.contains("-dailyLayout.probe") {
                Color.clear.accessibilityElement()
                    .accessibilityIdentifier("dailyLayout.spaceProbe")
                    .accessibilityValue(Text(verbatim: "pageWidth=\(size.width) pageHeight=\(size.height) docked=\(space.docked) limited=\(isLimited) sideTableWidth=\(space.sideTableWidth) dockTableWidth=\(space.dockTableWidth) halfLength=\(vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength) halfWidth=\(vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth)"))
                Color.clear.accessibilityElement()
                    .accessibilityIdentifier("dailyLayout.controlsProbe")
                    .accessibilityValue(dailyControlsProbe(stageHeight: sceneSize.height, controls: controls, foundation: foundation)
                        + " sequenceMode=\(vm.isSequenceMode) recording=\(vm.isRecording) sequenceID=\(vm.sequence.id) sequenceCount=\(vm.stepCount) snakeCanStrike=\(rackController.canStrike) snakeRecords=\(SnakePracticeHistory.shared.records.count) snakeActive=\(SnakePracticeHistory.shared.active?.id.uuidString ?? "none") sequencePhase=\(vm.guidedSequencePhase) sequenceStep=\(vm.sequenceStepIndex) panelWidth=\(panels.settingsWidth) panelLeading=\(panels.settingsLeading) docked=\(space.docked) sideTableWidth=\(space.sideTableWidth) dockTableWidth=\(space.dockTableWidth) pageWidth=\(size.width) pageHeight=\(size.height)")
            }
        }
        #endif
        .background(Color.clear.accessibilityElement()
            .accessibilityIdentifier(isRackPractice ? "\(rackPrefix).landscape" : (isShotSimulation ? "shotSimulation.landscape" : (isEditor ? "composer.landscape" : (isStandard ? "freeplay.landscape" : "dailyClearance.landscape"))))
            .accessibilityLabel(isRackPractice ? layoutLanguage.text(isMultiBall ? .multiStatus : .snakeStatus) : layoutLanguage.text(.freeStatus).replacingOccurrences(of: "{title}", with: pageTitle))
            .accessibilityValue(templateStateDescription))
    }

    private func multiBallRoleTint(_ role: Int) -> Color {
        role == 0 ? Color(PocketLeatherAppearance.targetTint)
            : role == 1 ? Color(PocketLeatherAppearance.continuationTargetTint) : BallRoleStyle.upcoming.color
    }

    private func multiBallSelectionNotice(_ message: BTToastMessage) -> some View {
        BTNoticeContent(message: BTToastMessage(localizedRuleNotice(message.text), tone: message.tone),
                        compact: true, textOnly: true)
            .accessibilityIdentifier("multiBall.selectionNotice")
    }

    @ViewBuilder private var multiBallPlanningFeedback: some View {
        if multiBallController.isComplete {
            dailyInformation(multiBallController.completionText(in: layoutLanguage)).accessibilityIdentifier("multiBall.average")
        } else {
            VStack(spacing: Spacing.xs) {
                if let result = multiBallController.resultNotice {
                    if let score = multiBallController.scores.last, result == score.text {
                        Button { positionScoreDetail = score.details } label: {
                            dailyInformation(score.multiText(in: layoutLanguage)).frame(minHeight: 44).contentShape(Rectangle())
                        }.buttonStyle(.plain).accessibilityIdentifier("multiBall.scoreNotice")
                            .accessibilityHint(layoutLanguage.text(.tableScoreAction))
                    } else {
                        dailyInformation(layoutLanguage.multiMessage(result)).accessibilityIdentifier("multiBall.scoreNotice")
                            .allowsHitTesting(false)
                    }
                } else if let message = ruleNotices.message {
                    multiBallSelectionNotice(message)
                }
            }
        }
    }

    /// Both modes use the unzoomed 2D playfield in stage-local points, independent of camera motion.
    func dailyFeedbackTop(in size: CGSize) -> CGFloat {
        max(Spacing.sm, min(dailySpinPadRect(in: size).minY + Spacing.md, size.height / 3))
    }

    private var canPresentPlacementHint: Bool {
        guard editablePalette, !is3D, !dailyControlsDisabled, !vm.isBreakMode,
              !editingControlLayout, !showSpinPad, !vm.cameraTransitionBusy,
              !templatePaletteKeys.isEmpty, formation?.isPicking != true else { return false }
        return ruleNotices.message == nil
    }

    @ViewBuilder var dailyFeedbackOverlay: some View {
        Group {
            if isRackPractice {
                if isMultiBall, multiBallController.isPlanning, !dailyDecisionActive, !showSpinPad, !vm.isPlaying {
                    multiBallPlanningFeedback
                } else if isMultiBall, !dailyDecisionActive, !showSpinPad, let message = ruleNotices.message {
                    multiBallSelectionNotice(message)
                } else if rackController.canPlaceCue && !dailyDecisionActive && !showSpinPad {
                    dailyInformation(isMultiBall ? multiBallController.ballInHand(in: layoutLanguage) : layoutLanguage.text(.multiPlaceCue)).accessibilityIdentifier("\(rackPrefix).ballInHand")
                } else if !rackController.notice.isEmpty && !dailyDecisionActive {
                    dailyInformation(isMultiBall ? multiBallController.noticeText(in: layoutLanguage) : layoutLanguage.snakeReason(rackController.notice)).accessibilityIdentifier("\(rackPrefix).notice")
                } else if !dailyDecisionActive && !vm.isPlaying && !vm.shotControlsBusy && !vm.isFeasible && !rackController.isComplete {
                    dailyInformation(isMultiBall ? layoutLanguage.multiMessage(vm.statusText) : layoutLanguage.snakeSetupMessage(vm.statusText)).accessibilityIdentifier("\(rackPrefix).unavailable")
                }
            }
            else if dailyDecisionActive { EmptyView() }
            else if isManualBreakPage, let runner = vm.breakRunner {
                if usesUnifiedBreakControls {
                    if let message = runner.actionRequiredMessage { dailyInformation(layoutLanguage.dailyMessage(message)) }
                } else {
                dailyInformation(isDailyClearance && !subscription.isPremium && dailyController.draft?.hasStartedChallenge != true
                    ? (layoutLanguage.text(dailyController.firstBreakRequiresPro ? .freeDailyUsed : .freeDailyAvailable))
                    : layoutLanguage.dailyMessage(runner.statusText(isPerspective: is3D)))
                }
            } else if isStandard, rules != nil, ruleNotices.message == nil, !showSpinPad {
                VStack(spacing: 4) {
                    gamePill
                    if !rulingText.isEmpty, rulingText != scoreboardText {
                        Text(layoutLanguage.dailyMessage(rulingText)).font(.btCaption).foregroundStyle(.white)
                    }
                }
            }
            else if !dailyController.breakChoices.isEmpty {
                dailyInformation(layoutLanguage.dailyMessage(dailyController.statusText))
            } else if dailyController.isCompleted {
                dailyResultInformation(dailyResultSummary)
            } else if dailyController.phase == .failed {
                dailyResultInformation(dailyTerminalText(layoutLanguage.dailyMessage(dailyController.statusText)))
            } else if canPresentPlacementHint, vm.onTableKeys == [PositionPlayBall.cueKey] {
                if showsPlacementHint {
                    dailyInformation(layoutLanguage.text(.tablePaletteHint))
                        .accessibilityIdentifier("palette.placementHint")
                        .allowsHitTesting(false)
                }
            } else if isShotSimulation, !showSpinPad, !isTemporaryTopDown,
                      !vm.isPlaying, !vm.shotControlsBusy, !vm.cameraTransitionBusy, !vm.isFeasible {
                dailyInformation(vm.sequenceStatus(in: layoutLanguage))
                    .accessibilityIdentifier("shotSimulation.unavailable")
            } else if !showSpinPad, let message = ruleNotices.message {
                VStack(spacing: 4) {
                    BTNoticeContent(message: BTToastMessage(localizedRuleNotice(message.text), tone: message.tone),
                                    compact: true, textOnly: true, overlaysLightTrajectory: isDailyClearance)
                        .accessibilityIdentifier("dailyClearance.notice")
                    if isDailyClearance, let score = dailyController.scoreSummary?.last,
                       dailyController.scoreNotice == score.text { dailyScoreButton(score) }
                }
            } else if isDailyClearance, dailyController.isPlanning, !showSpinPad, !vm.isPlaying {
                if let notice = dailyController.scoreNotice, let score = dailyController.scoreSummary?.last, notice == score.text {
                    dailyScoreButton(score)
                } else if let text = dailyController.scoreNotice ?? (dailyController.missingStep == nil ? nil : dailyController.shotPlan?.prompt) {
                    dailyInformation(layoutLanguage.dailyMessage(text))
                }
            } else if isEditor, sequenceReadOnly || isTryoutPage {
                dailyInformation(sequenceReadOnly
                    ? vm.sequenceStatus(in: layoutLanguage)
                    : vm.tryoutStatusText(orientation: pocketOrientation, language: layoutLanguage))
                    .accessibilityIdentifier("composer.status")
            } else if isShotSimulation, vm.cuePocketed, !showSpinPad {
                dailyInformation(layoutLanguage.text(.freeCueScratch))
            }
        }
        .frame(maxWidth: 460)
        .padding(.horizontal, Spacing.sm)
        .accessibilityElement(children: .contain)
    }

    private func dailyScoreButton(_ score: MultiBallPositionScore.Result) -> some View {
        Button { positionScoreDetail = score.details } label: {
            dailyInformation(score.dailyText(in: layoutLanguage)).frame(minHeight: 44).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityIdentifier("dailyClearance.scoreNotice")
            .accessibilityLabel(score.dailyText(in: layoutLanguage)).accessibilityHint(layoutLanguage.text(.tableScoreAction))
    }

    @ViewBuilder private func dailyResultInformation(_ text: String) -> some View {
        if isDailyResult && isDaily2D {
            dailyInformation(text)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { dailyResultNoticeSize = $0 }
                .offset(y: dailyResultNoticeOffset)
        } else {
            dailyInformation(text)
        }
    }

    /// Only the settled 2D result. The centre card and other feedback keep their original anchors.
    private var dailyResultNoticeOffset: CGFloat {
        guard !vm.isPlaying, !vm.shotControlsBusy, !vm.cameraTransitionBusy,
              !isTemporaryTopDown, !showSpinPad, !editingControlLayout,
              let stage = dailyCameraReadableFrame, let cardTop = dailyResultCardTop,
              dailyResultNoticeSize.width > 0, dailyResultNoticeSize.height > 0,
              let rig = vm.scene.cameraRig,
              let fit = CameraRig.landscapeOrthographicScale(viewSize: stage.size,
                  halfLength: dailyPortrait ? rig.tableOuterHalfWidth : rig.tableOuterHalfLength,
                  halfWidth: dailyPortrait ? rig.tableOuterHalfLength : rig.tableOuterHalfWidth) else { return 0 }
        let text = CGRect(x: (stage.width - dailyResultNoticeSize.width) / 2,
                          y: dailyFeedbackTop(in: stage.size),
                          width: dailyResultNoticeSize.width, height: dailyResultNoticeSize.height)
        let balls = vm.scene.allBallNodes.values.compactMap { node -> CGRect? in
            guard !node.isHidden else { return nil }
            let world = vm.scene.visualCenter(of: node)
            return BTTeachingNoticePlacement.ball(in: stage.size, rotated: dailyPortrait,
                worldXZ: CGPoint(x: CGFloat(world.x), y: CGFloat(world.z)),
                pan: rig.topDownPanOffset, orthographicScale: fit / rig.topDownZoom)
        }
        let limit = min(stage.height / 3, cardTop - stage.minY - 4)
        return BTTeachingNoticePlacement.displacement(text: text, balls: balls, bottom: limit)
    }

    private func dailyInformation(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "info.circle").accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.subheadline).foregroundStyle(.white)

        .shadow(color: .black.opacity(0.8), radius: 2, y: 1)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("dailyClearance.notice")
    }

    func dailyLeftControls(rulerHeight: CGFloat, space: DailyLayoutMetrics.Space) -> some View {
        let horizontalActions = space.foundation?.horizontalActions ?? (!space.docked && space.controls.horizontalActions)
        let verticalPadding = space.foundation != nil ? 0 : (space.docked ? Spacing.sm : space.controls.verticalPadding)
        let dailyTopButtonDiameter = space.topDiameter
        let auxiliary = space.auxiliarySize
        let group = space.docked ? AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.sm))
            : AnyLayout(VStackLayout(spacing: space.foundation == nil ? 6 : 4))
        return group {
            VStack(spacing: space.foundation == nil ? 6 : 4) {
                if let formation {
                    CustomFormationToolEntry(session: formation, diameter: dailyTopButtonDiameter)
                } else if isShotSimulation {
                    simulationReadout.frame(width: dailyControlColumnWidth, height: dailyTopButtonDiameter + 14)
                } else if isRackPractice {
                    Button {
                        vm.cancelPowerRelease(); showSpinPad = false; showSnakeRestartConfirm = true
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "arrow.clockwise").font(.title2)
                                .btHUDActionContent()
                                .frame(width: dailyTopButtonDiameter, height: dailyTopButtonDiameter)
                                .background { BTHUDControlBackground(shape: Circle()) }
                            Text(layoutLanguage.text(.layoutRestart)).font(.btMicro)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("\(rackPrefix).restart")
                    .disabled(vm.isPlaying || vm.shotControlsBusy || isTemporaryTopDown || dailyDecisionActive)
                    .freeControlItem("\(rackPrefix).restart", key: .layoutRestart)
                } else if manualBreakNeedsConfirmation {
                    // Preserve the control lane height without an invisible actionable button.
                    VStack(spacing: 2) {
                        Color.clear.frame(width: dailyTopButtonDiameter, height: dailyTopButtonDiameter)
                        Text(rackActionTitle).font(.btMicro).hidden()
                    }
                    .accessibilityHidden(true)
                } else {
                Button(action: {
                    editor?.onInteraction()
                    if editor?.isTryout == true { showSpinPad = false; editor?.onRearrange() }
                    else if isDailyClearance { requestDailyRerack() }
                    else {
                        vm.cancelPowerRelease(); showSpinPad = false
                        if let runner = vm.breakRunner { runner.reRack() }
                        else if usesUnifiedBreakControls {
                            vm.startBreakFlow(game: BreakFlowRunner.game(forBallCount: breakGameBallCount), manualDeliver: false)
                        } else { showBreakPicker = true }
                    }
                }) {
                    VStack(spacing: 2) {
                        // Meet the inner edge of the surrounding 1pt circle stroke.
                        BreakRackGlyph(color: HUDStyle.valueMeasured, size: dailyTopButtonDiameter - 1, hollowBalls: true)
                            .btHUDActionContent()
                            .frame(width: dailyTopButtonDiameter, height: dailyTopButtonDiameter)
                            .background { BTHUDControlBackground(shape: Circle()) }
                            .overlay(Circle().stroke(HUDStyle.hairline, lineWidth: 1))
                        Text(rackActionTitle).font(.btMicro).btHUDActionContent()
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(BTHUDPressStyle())
                // Keep the native button role and activation action when overriding the short HUD label.
                .accessibilityLabel(layoutLanguage.text(rackActionName))
                .accessibilityValue(usesUnifiedBreakControls ? (vm.breakRunner?.game ?? BreakFlowRunner.game(forBallCount: breakGameBallCount)).hudTitle(in: layoutLanguage) : "")
                .accessibilityIdentifier(editor?.isTryout == true ? "tryout.rearrange" : (isManualBreakPage && vm.isBreakMode ? "break.rerack" : "break.entry"))
                .disabled(templateRerackDisabled)
                .freeControlItem(editor?.isTryout == true ? "tryout.rearrange" : (isManualBreakPage && vm.isBreakMode ? "break.rerack" : "break.entry"), key: editor?.isTryout == true ? .layoutRearrange : (isManualBreakPage && vm.isBreakMode ? .layoutRerack : .layoutBreak))
                }
                VStack(spacing: 6) {
                    directionWheel
                        .frame(width: 44, height: rulerHeight)
                    Text(layoutLanguage.text(.layoutAim)).font(.btMicro).foregroundStyle(.btTextSecondary)
                }
                .padding(.vertical, 6)
                .background {
                    RoundedRectangle(cornerRadius: BTRadius.xl).fill(HUDStyle.controlBackground)
                        .overlay(RoundedRectangle(cornerRadius: BTRadius.xl)
                            .stroke(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
                        .frame(width: dailyRulerWidth + 12)
                }
                .disabled(dailyControlsDisabled)
                .freeControlItem("shot.aim", key: .layoutAim)
            }
            .frame(width: dailyControlColumnWidth)
            .controlLayoutGroup(.direction)
            let actionLayout = horizontalActions
                ? AnyLayout(HStackLayout(spacing: Spacing.xs))
                : AnyLayout(VStackLayout(spacing: Spacing.xs))
            let actionHeight = horizontalActions ? auxiliary : auxiliary * 2 + Spacing.xs
            dailyActionSlot(height: actionHeight, originalTopFraction: space.docked ? 1 : (horizontalActions ? 0.5 : 1), natural: space.foundation != nil) {
                actionLayout {
                    if !isDailyClearance || dailyController.scoringEnabled {
                        dailyCompactAction(isTryoutPage || sequenceReadOnly ? layoutLanguage.text(.tablePreviousShort) : planningBackTitle, symbol: isTryoutPage ? "backward.end" : "arrow.uturn.backward", id: "dailyClearance.undo", size: auxiliary) {
                            daily3DDiagnostics?.input(.undo, intent: .aim)
                            vm.cancelPowerRelease()
                            if isTryoutPage { vm.moveTryoutStep(by: -1) }
                            else if sequenceReadOnly { vm.replayPreviousSequenceStep() }
                            else if isDailyClearance { dailyController.previousStep() }
                            else if isMultiBall && multiBallController.canGoToPreviousStep { multiBallController.goToPreviousStep() }
                            else if isRackPractice { rackController.undo() } else { vm.replayCurrent() }
                        }
                        .disabled(vm.isBreakMode || vm.isPlaying || !(isTryoutPage ? vm.canGoToPreviousTryoutStep : (sequenceReadOnly ? vm.canReplayPreviousStep : (isDailyClearance ? (dailyController.canGoBack && !vm.shotControlsBusy) : (vm.canReplay || isMultiBall && multiBallController.canGoToPreviousStep)))) || isDailyResult || isTemporaryTopDown)
                        .accessibilityLabel(layoutLanguage.text(isTryoutPage || sequenceReadOnly ? .layoutPreviousShot : planningBackName))
                        .freeControlItem(isTryoutPage ? "tryout.previous" : (sequenceReadOnly ? "sequence.previous" : "shot.undo"),
                                         key: isTryoutPage || sequenceReadOnly ? .layoutPreviousShot : planningBackName)
                    } else {
                        // Keep the saved replay anchor in both compact and stacked layouts.
                        Color.clear.frame(width: auxiliary, height: auxiliary)
                            .allowsHitTesting(false).accessibilityHidden(true)
                    }
                    if isMultiBall {
                        BTGeometricReferenceButton(tool: vm.geometryReference,
                            enabled: !vm.isPlaying && !vm.shotControlsBusy && !isTemporaryTopDown && multiBallController.canStrike,
                            size: auxiliary, identifier: "multiBall.geometry", prepare: { vm.prepareGeometryReference() })
                            .freeControlItem("shot.replay", key: .layoutMeasure)
                    } else {
                    dailyCompactAction(layoutLanguage.text(isTryoutPage ? .freeNextShort : (sequenceReadOnly && layoutLanguage != .english ? .layoutReplaySequence : .layoutReplay)), symbol: isTryoutPage ? "forward.end" : "play.rectangle", id: "dailyClearance.playback", size: auxiliary) {
                        daily3DDiagnostics?.input(.replay)
                        vm.cancelPowerRelease()
                        if isTryoutPage { vm.moveTryoutStep(by: 1) }
                        else if sequenceReadOnly { vm.replayCurrentSequenceStep() } else { vm.replayLastShot() }
                    }
                    .disabled(vm.isBreakMode || vm.isPlaying || !(isTryoutPage ? vm.canGoToNextTryoutStep : (sequenceReadOnly ? vm.canReplayCurrentStep : vm.canPlayback)) || isTemporaryTopDown)
                    .accessibilityLabel(layoutLanguage.text(isTryoutPage ? .layoutNextShot : (sequenceReadOnly ? .layoutReplaySequence : .layoutReplay)))
                        .freeControlItem(isTryoutPage ? "tryout.next" : (sequenceReadOnly ? "sequence.replay" : "shot.replay"),
                                     key: isTryoutPage ? .layoutNextShot : (sequenceReadOnly ? .layoutReplaySequence : .layoutReplay))
                    }
                }
                .frame(width: horizontalActions ? auxiliary * 2 + Spacing.xs : auxiliary)
                .controlLayoutGroup(.replay)
                .frame(width: space.docked ? auxiliary : dailyControlColumnWidth, alignment: horizontalActions ? .trailing : .center)
            }
            .frame(width: space.docked ? auxiliary : dailyControlColumnWidth,
                   height: space.docked ? space.left.height - 2 * verticalPadding : nil)
        }
        .frame(width: space.left.width)
        .padding(.vertical, verticalPadding)
    }

    /// Halve the former flexible gap above each action group while keeping its hit size.
    @ViewBuilder func dailyActionSlot<Content: View>(height: CGFloat, originalTopFraction: CGFloat, precedingGap: CGFloat = 0, natural: Bool = false,
                                        @ViewBuilder content: @escaping () -> Content) -> some View {
        if natural { content().fixedSize() } else {
        GeometryReader { slot in
            content()
                .fixedSize()
                .position(x: slot.size.width / 2,
                          y: height / 2 + max(0, slot.size.height - height) * originalTopFraction / 2 - precedingGap / 2)
        }
        .frame(minHeight: height)
        }
    }

    private var rackActionName: CueLanguage.Key {
        if editor?.isTryout == true { return .layoutRearrange }
        return isManualBreakPage && vm.isBreakMode ? .layoutRerack : .layoutBreak
    }

    private var rackActionTitle: String {
        if rackActionName == .layoutRerack { return layoutLanguage.text(.spatialRackShort) }
        if rackActionName == .layoutRearrange { return layoutLanguage.text(.freeResetShort) }
        return layoutLanguage.text(rackActionName)
    }

    var templateStrikeTitle: String {
        guard layoutLanguage != .simplified else { return layoutLanguage.text(templateStrikeName) }
        if layoutLanguage == .english {
            switch templateStrikeName {
            case .layoutPlayDemo: return layoutLanguage.text(.freeDemoShort)
            case .layoutDemoUnavailable: return layoutLanguage.text(.freeDemoOff)
            case .layoutBreaking: return layoutLanguage.text(.freeBreakingShort)
            case .layoutRetryShot: return layoutLanguage.text(.tableRetryShort)
            default: break
            }
        }
        if templateStrikeName == .layoutNewRack && layoutLanguage == .english { return layoutLanguage.text(.hudNextRack) }
        if templateStrikeName == .layoutCalculating { return layoutLanguage.text(.multiCalculatingShort) }
        return layoutLanguage.text(templateStrikeName)
    }

    private var templateStrikeName: CueLanguage.Key {
        if isRackPractice && rackController.isComplete { return .layoutNewRack }
        if sequenceReadOnly {
            if isTryoutPage {
                if !vm.canContinueTryoutSequence { return .layoutDemoUnavailable }
                if vm.sequenceFinished { return .layoutRestart }
                if vm.isSequencePausePending { return .layoutPausing }
                if vm.sequencePlayState == .idle { return .layoutStart }
            }
            switch vm.sequencePlayState {
            case .idle: return .layoutPlayDemo
            case .playing: return .layoutPause
            case .paused: return .layoutResume
            }
        }
        if isManualBreakPage, let runner = vm.breakRunner {
            return runner.showsConfirm ? .layoutFinish : (runner.isBusy && !usesUnifiedBreakControls ? .layoutBreaking : .layoutBreak)
        }
        if isTryoutPage, vm.canReplay { return .layoutRetryShot }
        return dailyController.isAutomaticallyBreaking ? .layoutBreaking : (vm.showsShotComputationStatus ? .layoutCalculating : .layoutShoot)
    }

    private var templateStrikeLayoutID: String {
        if isRackPractice && rackController.isComplete { return "\(rackPrefix).next" }
        if sequenceReadOnly { return "sequence.play" }
        if isManualBreakPage && vm.isBreakMode {
            return vm.breakRunner?.showsConfirm == true ? "break.confirm" : "break.strike"
        }
        if isTryoutPage && vm.canReplay { return "tryout.retry" }
        return "shot.strike"
    }

    var templateStrikeDisabled: Bool {
        if formation?.isPicking == true || formation?.swapMode == true { return true }
        if isRackPractice && rackController.isComplete { return vm.isPlaying || isTemporaryTopDown || vm.cameraTransitionBusy }
        if sequenceReadOnly { return (isTryoutPage && !vm.canContinueTryoutSequence) || isTemporaryTopDown || vm.isSequencePausePending || (!vm.isSequencePlaying && !vm.isSequencePaused && vm.isPlaying) }
        if isManualBreakPage, let runner = vm.breakRunner {
            return isTemporaryTopDown || dailyDecisionActive || runner.isBusy
        }
        if isTryoutPage, vm.canReplay { return vm.isPlaying || isTemporaryTopDown }
        return vm.isBreakMode ? dailyControlsDisabled : !strikeEnabled
    }

    func dailyRightControls(rulerHeight: CGFloat, space: DailyLayoutMetrics.Space, pageWidth: CGFloat, trailingSafeArea: CGFloat) -> some View {
        let verticalPadding = space.foundation != nil ? 0 : (space.docked ? Spacing.sm : space.controls.verticalPadding)
        let dailyTopButtonDiameter = space.topDiameter
        let group = space.docked ? AnyLayout(HStackLayout(alignment: .top, spacing: Spacing.sm))
            : AnyLayout(VStackLayout(spacing: Spacing.xs))
        return group {
            BTShotInstrumentColumn(spinX: dailySpinX.wrappedValue, spinY: dailySpinY.wrappedValue,
                onSpinTap: {
                    editor?.onInteraction()
                    daily3DDiagnostics?.input(.spin, intent: .aim)
                    vm.cancelPowerRelease(); showSpinPad.toggle()
                },
                velocity: dailyVelocity,
                range: vm.isBreakMode ? BreakFlowRunner.breakVelocityRange : ShotTuning.velocityRange,
                isDisabled: sequenceReadOnly ? false : dailyControlsDisabled,
                isReadOnly: sequenceReadOnly, spinTapEnabled: !sequenceReadOnly || vm.isSequencePaused,
                onPowerDragBegan: {
                    daily3DDiagnostics?.input(.power, intent: .aim)
                    daily3DDiagnostics?.setInteraction(.power, stage: .aim, active: true)
                    showSpinPad = false; vm.beginPowerDrag()
                },
                onPowerDragEnded: { _ in
                    daily3DDiagnostics?.setInteraction(.power, stage: .aim, active: false)
                    vm.endPowerDrag(commit: false)
                },
                usesCompactAppearance: true,
                fixedPowerBarHeight: rulerHeight,
                powerLabel: layoutLanguage.text(.tableCueSpeedShort), powerControlName: .layoutCueSpeed,
                compactPowerBarWidth: dailyRulerWidth,
                compactSpinButtonDiameter: dailyTopButtonDiameter,
                compactGroupSpacing: space.foundation == nil ? 6 : 4,
                reportsPowerShellBounds: true)
                .frame(width: max(52, dailyTopButtonDiameter))
                .frame(width: dailyControlColumnWidth)
                .environment(\.layoutDirection, .leftToRight)
                .background(GeometryReader { instrument in
                    Color.clear.preference(key: DailyInstrumentHeightKey.self, value: instrument.size.height - (dailyTopButtonDiameter - DailyLayoutMetrics.topButtonDiameter)
                        + (DailyLayoutMetrics.rulerHeight - rulerHeight) + (space.foundation == nil ? 0 : 2))
                })
                // The panel covers the lane visually; its dismissal layer owns input.
                .accessibilityHidden(showSpinTransparency)
                .controlLayoutGroup(.instrument)
            dailyActionSlot(height: space.strikeSize, originalTopFraction: space.docked ? 1 : 0.5, precedingGap: space.docked ? 0 : Spacing.xs, natural: space.foundation != nil) {
                Group {
                    if manualBreakNeedsConfirmation {
                        Color.clear.frame(width: space.strikeSize, height: space.strikeSize)
                            .accessibilityHidden(true)
                    } else {
                        Button {
                            daily3DDiagnostics?.input(.strike)
                            vm.cancelPowerRelease()
                            editor?.onInteraction()
                            showSpinPad = false
                            if isRackPractice && rackController.isComplete { rackController.nextRack() }
                            else if sequenceReadOnly { vm.toggleSequencePlayback() }
                            else if isTryoutPage, vm.canReplay { vm.replayCurrent() }
                            else if let runner = vm.breakRunner {
                                if isManualBreakPage && runner.showsConfirm { runner.confirmSettled() }
                                else { runner.breakNow() }
                            } else if !isDailyClearance || dailyController.canStartShot() { vm.play() }
                            if (vm.breakRunner?.statusText ?? vm.statusText) == CueStrikeAccess.unavailableMessage {
                                ruleNotices.show(CueStrikeAccess.unavailableMessage, tone: .warning, priority: .selection, localize: localizedRuleNotice)
                            }
                        } label: {
                            Text(templateStrikeTitle).font(.btSubheadlineSemibold)
                                .frame(width: space.strikeSize, height: space.strikeSize)
                        }
                        .buttonStyle(DailyStrikeButtonStyle())
                        .disabled(templateStrikeDisabled)
                        .opacity(templateStrikeDisabled ? 0.4 : 1)
                        .accessibilityLabel(layoutLanguage.text(templateStrikeName))
                        .accessibilityHint(isMultiBall || layoutLanguage != .simplified
                            ? (templateStrikeName == .layoutShoot ? layoutLanguage.text(.multiShootHint) : "")
                            : "按下击球；杆速条仅调整杆头速度")
                        .accessibilityIdentifier(isManualBreakPage && vm.isBreakMode ? (vm.breakRunner?.showsConfirm == true ? "break.confirm" : "break.strike") : "dailyClearance.strike")
                        .freeControlItem(templateStrikeLayoutID, key: templateStrikeName)
                    }
                }
                .background(GeometryReader { strike in
                    Color.clear.preference(key: DailyStrikeFrameKey.self,
                                           value: strike.frame(in: .named("freeplay")))
                })
            }
            .frame(width: space.strikeSize, height: space.docked ? space.right.height - 2 * verticalPadding : nil)
            .environment(\.layoutDirection, .leftToRight)
            .controlLayoutGroup(.primary)
        }
        .environment(\.layoutDirection, space.docked ? .rightToLeft : .leftToRight)
        // Keep the instrument and the action as separate accessibility targets
        // after leaving the editor, even when the instrument has its own children.
        .accessibilityElement(children: .contain)
        .frame(width: space.right.width)
        .padding(.vertical, verticalPadding)
        .overlayPreferenceValue(BTPowerShellBoundsKey.self) { bounds in
            GeometryReader { overlay in
            if let bounds, is3D, let rig = vm.scene.cameraRig, !showSpinPad || rig.usesTwoViewCameraControls {
                ShotPlayerCameraButtons(controlSpacing: 4, rig: rig,
                    isEnabled: vm.temporaryTopDownActive || vm.playerCameraButtonsEnabled,
                    temporaryTopDownActive: vm.temporaryTopDownActive,
                    onTemporaryTopDownBegan: { vm.beginTemporaryTopDown(); if isMultiBall { multiBallController.observeTemporaryTopDown() } },
                    onTemporaryTopDownEnded: { vm.endTemporaryTopDown() },
                    pocketPreview: pocketPreview) { view in
                    daily3DDiagnostics?.input(.cameraButton, intent: .orbit)
                    showSpinPad = false
                    vm.requestPlayerView(view, resetThirdPerson: view == .thirdPerson && rig.p01AnchoredTransitions)
                }
                    .background(GeometryReader { controls in
                        Color.clear.preference(key: DailyCameraControlHeightKey.self,
                                               value: controls.size.height)
                    })
                    .onPreferenceChange(DailyCameraControlHeightKey.self) { height in
                        if height > 0, dailyCameraControlStackHeight != height {
                            dailyCameraControlStackHeight = height
                        }
                    }
                    .controlLayoutGroup(.camera, anchorMotion: .instrumentVertical)
                    .offset(DailyLayoutMetrics.CameraLane(column: space.right,
                        rulerHeight: rulerHeight, powerShell: overlay[bounds],
                        stackHeight: dailyCameraControlStackHeight).offset)
            }
            }
        }
    }

    func dailyRerackConfirmation(availableHeight: CGFloat, availableWidth: CGFloat) -> some View {
        DailyConfirmationCard(title: layoutLanguage.text(.freeRerackQuestion), availableHeight: availableHeight, availableWidth: availableWidth, firstTitle: layoutLanguage.text(.hudRepeatBreak), secondTitle: layoutLanguage.text(.freeKeepPlaying),
            firstID: "dailyClearance.rerackAfterBreak", secondID: "dailyClearance.confirmBreak",
            first: { closeDailyPresentation(); ruleNotices.clear(); dailyController.confirmRerack() },
            second: { closeDailyPresentation(); ruleNotices.clear() })
    }

    private func resolveDailyBreak(_ choice: DailyBreakChoice) {
        closeDailyPresentation()
        ruleNotices.clear()
        dailyController.resolveBreakChoice(choice)
        vm.refreshLegalAimSelection()
    }

    private var dailyBreakRerackItems: [DailyHUDMenuItem] {
        dailyController.breakChoices.filter { $0 == .rerackByBreaker || $0 == .rerackByIncoming }.map { choice in
            DailyHUDMenuItem(id: "dailyClearance.ruleChoice.\(choice.rawValue)",
                title: layoutLanguage.text(choice == .rerackByBreaker ? .hudSameBreaker : .hudSwitchBreaker),
                detail: layoutLanguage.text(choice == .rerackByBreaker ? .hudWarning : .hudSwitch),
                action: { resolveDailyBreak(choice) })
        } + [.init(id: "dailyClearance.ruleChoice.back", title: layoutLanguage.text(.hudResolveBack), action: closeDailyPresentation)]
    }

    private var templateRerackDisabled: Bool {
        isDailyResult || isTemporaryTopDown || (isManualBreakPage &&
            (vm.isPlaying || vm.shotControlsBusy || vm.cameraTransitionBusy || vm.isSequencePlaying || vm.isRecording || vm.breakRunner?.isBusy == true))
    }

    private var manualBreakNeedsConfirmation: Bool {
        isManualBreakPage && !usesUnifiedBreakControls && vm.breakRunner?.showsConfirm == true
    }

    private var manualBreakConfirmationActions: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Button(layoutLanguage.text(.layoutRerack)) {
                editor?.onInteraction()
                vm.cancelPowerRelease(); showSpinPad = false
                vm.breakRunner?.reRack()
            }
                .buttonStyle(BTSceneDecisionActionStyle())
                .disabled(templateRerackDisabled)
                .opacity(templateRerackDisabled ? 0.4 : 1)
                .accessibilityIdentifier("break.rerack")
            Button(layoutLanguage.text(.layoutFinish)) {
                daily3DDiagnostics?.input(.strike)
                editor?.onInteraction()
                vm.cancelPowerRelease(); showSpinPad = false
                vm.breakRunner?.confirmSettled()
            }
                .buttonStyle(BTSceneDecisionActionStyle(isPrimary: true))
                .disabled(templateStrikeDisabled)
                .opacity(templateStrikeDisabled ? 0.4 : 1)
                .accessibilityIdentifier("break.confirm")
        }
        .accessibilityElement(children: .contain)
    }

    var dailyRuleChoice: some View {
        let choices = dailyController.breakChoices
        let weakBreak = Set(choices) == Set([DailyBreakChoice.rerackByIncoming, .rerackByBreaker, .acceptBallInHand])
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            if weakBreak {
                Button(layoutLanguage.text(.hudRepeatBreak)) { presentDaily(.breakRerack) }
                    .buttonStyle(BTSceneDecisionActionStyle())
                    .accessibilityIdentifier("dailyClearance.ruleChoice.rerack")
                Button(layoutLanguage.text(.freeKeepPlaying)) { resolveDailyBreak(.acceptBallInHand) }
                    .buttonStyle(BTSceneDecisionActionStyle(isPrimary: true))
                    .accessibilityHint(layoutLanguage.text(.freeChangePlayer))
                    .accessibilityIdentifier("dailyClearance.ruleChoice.acceptBallInHand")
            } else {
                ForEach(choices, id: \.self) { choice in
                    Button(layoutLanguage.dailyMessage(choice.label)) { resolveDailyBreak(choice) }
                        .buttonStyle(BTSceneDecisionActionStyle(isPrimary: choice == choices.last))
                        .accessibilityIdentifier("dailyClearance.ruleChoice.\(choice.rawValue)")
                }
            }
        }
    }

    @ViewBuilder private func dailyResultActions(availableHeight: CGFloat, availableWidth: CGFloat) -> some View {
        if dailyController.isCompleted {
            DailyConfirmationCard(title: "", availableHeight: availableHeight, availableWidth: availableWidth,
                firstTitle: layoutLanguage.text(.layoutNewRack), firstID: "dailyClearance.replay",
                first: { dailyController.replay() }, firstIsPrimary: true)
        } else if dailyController.phase == .failed {
            DailyConfirmationCard(title: "", availableHeight: availableHeight, availableWidth: availableWidth,
                firstTitle: layoutLanguage.text(.hudRepeatBreak), firstID: "dailyClearance.rerack",
                first: { requestDailyRerack() }, firstIsPrimary: true)
        }
    }

    func observeWholeTableForPage() {
        if vm.scene.cameraRig?.usesSurfaceCamera == true || vm.scene.cameraRig?.usesP01Camera == true {
            if vm.isBreakMode { vm.requestPlayerView(.thirdPerson) }
            else { vm.requestSurfaceOverview() }
        } else if usesMergedCamera {
            vm.scene.cameraRig?.enterMergedGlobal(aim: vm.currentPlayerAim)
            vm.scene.discardSavedPerspectiveView()
        } else if usesCoreTemplate, usesDailyTwoViewControls {
            vm.requestPlayerView(.thirdPerson)
        } else if isDailyClearance {
            vm.scene.cameraRig?.observeDailyWholeTable(aimDirection: vm.currentPlayerAim)
            vm.scene.discardSavedPerspectiveView()
        } else {
            ShotPlayCamera.observeWholeTable(on: vm)
        }
    }

    func toggleDailyCamera() {
        guard !isTemporaryTopDown else { return }
        if isMultiBall {
            guard !controlLayoutBusy, !editingControlLayout, multiBallController.switchTrainingView(to: !is3D) else { return }
        }
        tablePreferences.apply(.view3D, value: is3D ? 0 : 1, to: preferencePage)
        guard !vm.isPlaying, !vm.isSequencePlaying, vm.breakRunner?.isBusy != true, !vm.shotControlsBusy else { return }
        // Consume only this camera intent; other pending fields still apply through the safe update path.
        var applied = vm.scene.tablePreferences ?? pagePreferences
        applied.values[.view3D] = pagePreferences[.view3D]
        vm.scene.tablePreferences = applied
        let initialOverview = !is3D && !vm.scene.hasPerspectiveView
        let initializedPerspective = ShotPlayCamera.setMode(is3D ? (dailyPortrait ? .topDown2DRotated : .topDown2D) : .perspective3D, on: vm)
        if initializedPerspective { return }
        if is3D, vm.isBreakMode, vm.scene.cameraRig?.usesSurfaceCamera == true {
            vm.requestPlayerView(.thirdPerson)
        } else if initialOverview {
            if usesCoreTemplate, usesDailyTwoViewControls {
                if vm.scene.cameraRig?.usesSurfaceCamera == true, vm.isBreakMode { vm.requestSurfaceOverview() }
                else { vm.requestPlayerView(.thirdPerson) }
            } else {
                vm.scene.cameraRig?.observeDailyWholeTable(aimDirection: vm.currentPlayerAim)
                vm.scene.discardSavedPerspectiveView()
            }
        }
    }

    /// Anchor the palette to the unzoomed table frame in window points in both modes.
    func dailyPaletteDrop(headerFrame: CGRect) -> CGFloat {
        guard let stage = dailyCameraReadableFrame,
              let scale = CameraRig.landscapeOrthographicScale(viewSize: stage.size,
                halfLength: vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength,
                halfWidth: vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth)
        else { return 0 }
        let halfWidth = vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth
        let tableTop = stage.midY - CGFloat(halfWidth / scale) * stage.height / 2
        // Center the 34pt capsule inside its 44pt hit row, with a two-point rail gap.
        let capsuleBottom = headerFrame.midY + 34 / 2
        let railDrop = max(0, tableTop - 2 - capsuleBottom)
        // Narrow screens place the cue wing above the break lane. Stop before its hit area.
        if headerFrame.minX < stage.minX {
            let controls = DailyLayoutMetrics.Controls(stageHeight: stage.height,
                instrumentHeight: dailyInstrumentHeight, displayScale: displayScale)
            let controlsTop = stage.minY + dailyTableLift + controls.verticalPadding
            return min(railDrop, max(0, controlsTop - 2 - headerFrame.maxY))
        }
        return railDrop
    }

    /// Navigation and the table-anchored palette have independent vertical
    /// positions. Target slots remain centred even for a short ruleset.
    func dailyFoundationReservation(size: CGSize, safe: CGFloat) -> DailyLayoutMetrics.FoundationReservation {
        .init(width: size.width - 2 * max(4, safe),
              targetCount: maximumPaletteCount,
              chineseEightBall: !isRackPractice && formation == nil && dailyPaletteGame == .chineseEightBall,
              titleWidth: 32 + dailyHeaderTitleWidth(size: 15), actionWidth: 138,
              prefersSeparateRow: size.height > size.width || size.height >= 600,
              // A separate row in a shallow landscape must leave both side
              // lanes free: its cue wing must not cover the break control.
              separateWidth: size.width > size.height && size.height < 600
                ? size.width - 2 * (max(4, safe) + 60 + 8) : nil)
    }

    func dailyPalettePlan(size: CGSize, safe: CGFloat, foundation: DailyLayoutMetrics.Foundation) -> DailyLayoutMetrics.Palette {
        let side = max(4, safe)
        return DailyLayoutMetrics.Palette(size: size, sideInset: side, table: foundation.table,
            targetCount: formation != nil ? min(15, templatePaletteKeys.count) : templatePaletteKeys.count, chineseEightBall: !isRackPractice && formation == nil && dailyPaletteGame == .chineseEightBall,
            obstacles: [
                CGRect(x: side + dailyWindowControlInsets.left, y: 0, width: 44, height: 44),
                CGRect(x: side + dailyWindowControlInsets.left + 32, y: (44 - dailyHeaderTitleHeight) / 2,
                       width: dailyHeaderTitleWidth(size: 15), height: dailyHeaderTitleHeight),
                CGRect(x: size.width - side - dailyWindowControlInsets.right - 44, y: 0, width: 44, height: 44),
                foundation.left, foundation.right
            ], capacityCount: maximumPaletteCount,
            padPerspective: UIDevice.current.userInterfaceIdiom == .pad && is3D && !isTemporaryTopDown)
    }

    func dailyFoundationHeader(size: CGSize, safe: CGFloat, foundation: DailyLayoutMetrics.Foundation,
                               plan: DailyLayoutMetrics.Palette) -> some View {
        let titleWidth = BTTablePageTitleLayout.capacityWidth(pageTitle,
            maximumBallCount: maximumPaletteCount, legacyWidth: dailyHeaderTitleWidth(size: 15),
            availableWidth: DailyLayoutMetrics.titleAvailableWidth(size: size, side: max(4, safe),
                windowInsets: dailyWindowControlInsets, table: foundation.table, palette: plan),
            preferredLineBreak: formation?.preferredTitleLineBreak)
        return DailyTemplateHeader(size: size, safe: safe, foundation: foundation, plan: plan,
            targets: templatePaletteKeys, chineseEightBall: !isRackPractice && formation == nil && dailyPaletteGame == .chineseEightBall,
            titleWidth: titleWidth, titleHeight: dailyHeaderTitleHeight,
            windowControlInsets: dailyWindowControlInsets, fps: dailyFPSReadout,
            showsDeviceStatus: !dailySystemStatusVisible, scrollsTargets: formation != nil && templatePaletteKeys.count > 15,
            keepsPaletteVisible: preservesPersonalControlLayout,
            title: { dailyHeaderTitle(compact: false, capacityWidth: titleWidth) },
            actions: { dailyHeaderActions(compact: false).disabled(isTemporaryTopDown) },
            ball: { key, diameter, height in dailyPaletteBall(key, diameter: diameter, slotHeight: height) },
            paletteMarker: { templateFrameReader("palette") })
        .background(DailyWindowControlInsets { controls, window, statusVisible in
            dailyWindowControlInsets = controls
            dailyWindowSafeAreaInsets = window
            dailySystemStatusVisible = statusVisible
        }.allowsHitTesting(false))
        .background {
            HStack {
                dailyHeaderTitleText(compact: false).fixedSize()
                    .background(GeometryReader { text in
                        Color.clear.preference(key: DailyHeaderTitleWidthsKey.self, value: [15: text.size.width])
                            .preference(key: DailyHeaderTitleHeightKey.self, value: text.size.height)
                    })
            }.hidden().allowsHitTesting(false).accessibilityHidden(true)
        }
        .onPreferenceChange(DailyHeaderTitleHeightKey.self) { height in
            if height.isFinite, height > 0 { dailyHeaderTitleHeight = height }
        }
        .onPreferenceChange(DailyHeaderTitleWidthsKey.self) { value in
            if let width = value[15], width.isFinite, width > 0 { dailyHeaderTitleWidths[15] = width }
        }
    }

    @ViewBuilder func dailyLandscapeHeader(size: CGSize, leadingAllowance: CGFloat, trailingShift: CGFloat) -> some View {
        let headerSize = dailyHeaderAuditSize(size, leadingAllowance: leadingAllowance, trailingShift: trailingShift)
        let plan = DailyLayoutMetrics.Header(width: headerSize.width,
            targetCount: formation != nil ? min(15, templatePaletteKeys.count) : templatePaletteKeys.count,
            separators: !isRackPractice && formation == nil && dailyPaletteGame == .chineseEightBall ? 10 : 0,
            regularTitleWidth: dailyHeaderTitleWidth(size: 15), compactTitleWidth: dailyHeaderTitleWidth(size: 13),
            leadingAllowance: leadingAllowance, trailingExtension: trailingShift)
        Group {
            if plan.presentation == .fullRow {
                dailyFullHeader(size: headerSize, trailingShift: trailingShift, plan: plan)
            } else if plan.presentation == .scrolling {
                dailyScrollingHeader(plan: plan)
            } else {
                HStack(spacing: Spacing.sm) {
                    dailyHeaderTitle(compact: true, showsTitle: false)
                    Text(layoutLanguage.text(.tableEnlargeWindow)).font(.btFootnote)
                    Spacer(minLength: 0)
                }
            }
        }
        .foregroundStyle(.btText)
        .buttonStyle(BTHUDPressStyle())
        .frame(width: headerSize.width + trailingShift, alignment: .leading)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .topLeading) {
            // Measure the same SwiftUI fonts used by the visible title. UIFont's
            // NSString estimate differs from Text at exact capacity boundaries.
            HStack(spacing: 0) {
                ForEach([15, 13], id: \.self) { size in
                    dailyHeaderTitleText(compact: size == 13)
                        .fixedSize()
                        .background(GeometryReader { title in
                            Color.clear.preference(key: DailyHeaderTitleWidthsKey.self,
                                                   value: [size: title.size.width])
                        })
                }
            }
            .hidden().allowsHitTesting(false).accessibilityHidden(true)
        }
        .onPreferenceChange(DailyHeaderTitleWidthsKey.self) { widths in
            let valid = widths.filter { $0.value.isFinite && $0.value > 0 }
            if !valid.isEmpty, valid != dailyHeaderTitleWidths { dailyHeaderTitleWidths = valid }
        }
        #if DEBUG
        .background {
            if isMultiBall, ProcessInfo.processInfo.arguments.contains("-trainingMerge.probe") {
                Color.clear.accessibilityElement().accessibilityIdentifier("multiBall.mergeState")
                    .accessibilityValue(multiBallController.mergeDiagnostic)
            }
            if ProcessInfo.processInfo.arguments.contains("-dailyLayout.probe") {
                Color.clear.accessibilityElement()
                    .accessibilityIdentifier("dailyLayout.headerProbe")
                    .accessibilityValue(Text(verbatim: "proposal=\(headerSize.width) style=\(plan.style) presentation=\(plan.presentation) palette=\(plan.paletteWidth) shift=\(plan.titleShift) title15=\(dailyHeaderTitleWidth(size: 15)) title13=\(dailyHeaderTitleWidth(size: 13)) targetViewport=\(plan.targetViewportWidth) regularThreshold=\(dailyRegularHeaderThreshold(leadingAllowance: leadingAllowance, trailingShift: trailingShift)) displayScale=\(displayScale)"))
            }
        }
        #endif
    }

    /// Explicit controlled-header host, not evidence of an iPad system resize.
    /// It leaves the scene/stage proposal unchanged and is absent in release.
    func dailyRegularHeaderThreshold(leadingAllowance: CGFloat, trailingShift: CGFloat) -> CGFloat {
        DailyLayoutMetrics.Header.minimumWidth(
            targetCount: formation != nil ? min(15, templatePaletteKeys.count) : templatePaletteKeys.count,
            separators: !isRackPractice && formation == nil && dailyPaletteGame == .chineseEightBall ? 10 : 0, style: .regular,
            titleWidth: dailyHeaderTitleWidth(size: 15), leadingAllowance: leadingAllowance,
            trailingExtension: trailingShift)
    }

    func dailyHeaderAuditSize(_ size: CGSize, leadingAllowance: CGFloat, trailingShift: CGFloat) -> CGSize {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-dailyLayout.headerAudit") {
            if ProcessInfo.processInfo.arguments.contains("-dailyLayout.headerBoundaryAudit") {
                let step = dailyHeaderAuditStep % 7
                if (1...5).contains(step) {
                    let threshold = dailyRegularHeaderThreshold(leadingAllowance: leadingAllowance, trailingShift: trailingShift)
                    let pixel = 1 / max(displayScale, 1)
                    let offsets: [CGFloat] = [-1, -pixel, 0, pixel, 1]
                    return CGSize(width: min(threshold + offsets[step - 1], size.width), height: size.height)
                }
            } else if !dailyHeaderAuditStep.isMultiple(of: 2) {
                return CGSize(width: min(480, size.width), height: size.height)
            }
        }
        #endif
        return size
    }

    /// Before the first measurement, four CJK ems retain the qualified baseline
    /// budget. Subsequent capacity decisions use Text's actual ideal width.
    func dailyHeaderTitleWidth(size: CGFloat) -> CGFloat {
        // Drill names must use the same reservation as the reference page.
        // Feeding their unwrapped width back into Foundation moves the palette
        // into another row and shrinks the table.
        if editor != nil || formation != nil { return 60 }
        let width = dailyHeaderTitleWidths[Int(size)] ?? 4 * size
        // Keep the template's four-character title budget for shorter wrapped lines,
        // so the palette does not grow into the shared time/battery/FPS region.
        return dailyHeaderTitleIsMultiline ? max(4 * size, width) : width
    }

    private var dailyHeaderTitleLabel: String {
        if isShotSimulation { return layoutLanguage.text(.freeAnglesShort) }
        if layoutLanguage == .english && (isSnake || isDailyClearance || isStandard) {
            return pageTitle.replacingOccurrences(of: " ", with: "\n")
        }
        return pageTitle
    }

    private var dailyHeaderTitleIsMultiline: Bool {
        dailyHeaderTitleLabel.contains("\n")
    }

    @ViewBuilder func dailyHeaderTitleText(compact: Bool, capacityWidth: CGFloat? = nil) -> some View {
        if formation != nil {
            BTTablePageTitle(pageTitle, width: capacityWidth ?? 60, compact: compact, fitsLongText: true,
                             preferredLineBreak: formation?.preferredTitleLineBreak,
                             maximumSingleLineUnits: capacityWidth == nil ? nil : BTTablePageTitleLayout.singleLineLimit(maximumBallCount: maximumPaletteCount))
                .accessibilityIdentifier("formation.title")
        } else if editor != nil {
            BTTablePageTitle(pageTitle, width: capacityWidth ?? dailyHeaderTitleWidth(size: 15), compact: compact, fitsLongText: true,
                maximumSingleLineUnits: capacityWidth == nil ? nil : BTTablePageTitleLayout.singleLineLimit(maximumBallCount: maximumPaletteCount))
                .accessibilityIdentifier(editor?.isTryout == true ? "tryout.title" : "composer.title")
        } else {
            // An intentional line break does not trigger minimumScaleFactor.
            // Two-line titles use a smaller token while retaining the width budget.
            let font: Font = dailyHeaderTitleIsMultiline
                ? (compact ? .btCaption : .btFootnote)
                : (compact ? .btFootnote : .btSubheadline)
            Text(dailyHeaderTitleLabel)
                .accessibilityLabel(pageTitle)
                .font(font.weight(.semibold))
        }
    }

    func dailyFullHeader(size: CGSize, trailingShift: CGFloat, plan: DailyLayoutMetrics.Header) -> some View {
        let compact = plan.style == .compact
        let paletteWidth = plan.paletteWidth
        let wing = (size.width - paletteWidth) / 2
        let titleShift = plan.titleShift
        return HStack(spacing: 0) {
            dailyHeaderTitle(compact: compact, preservesBaselineTextFit: !compact)
                .padding(.trailing, Spacing.xs)
                .frame(width: wing + titleShift, alignment: .leading)
                .offset(x: -titleShift, y: 3)
                .frame(width: wing, alignment: .leading)
            GeometryReader { palette in
                dailyLandscapePalette(diameter: plan.style.diameter)
                    .frame(width: paletteWidth, height: 44)
                    .offset(y: dailyPaletteDrop(headerFrame: palette.frame(in: .global)))
            }
            .frame(width: paletteWidth, height: 44)
            dailyHeaderActions(compact: compact)
                .disabled(isTemporaryTopDown)
                .offset(y: 3)
                .frame(width: wing + trailingShift, alignment: .trailing)
        }
    }

    func dailyHeaderTitle(compact: Bool, showsTitle: Bool = true,
                      preservesBaselineTextFit: Bool = false, capacityWidth: CGFloat? = nil) -> some View {
        HStack(spacing: -12) {
            Button {
                DailyLayoutProbe.record("navigation.tableBack", ["title": pageTitle, "editorCallback": editor?.onBack != nil])
                vm.cancelPowerRelease()
                if let back = editor?.onBack { back() } else { dismiss() }
            } label: {
                Image(systemName: "chevron.left").font(.system(size: 20, weight: .semibold))
                    .frame(width: 44, height: 44)
                    .background { BTHUDControlBackground(shape: Capsule(), normal: .clear) }
                    .contentShape(Rectangle())
            }
            .accessibilityLabel(layoutLanguage.text(.back))
            .accessibilityIdentifier("dailyClearance.back")
            if showsTitle {
                dailyHeaderTitleText(compact: compact, capacityWidth: capacityWidth)
                    .lineLimit(dailyHeaderTitleIsMultiline ? 2 : 1)
                    // Capacity limits fitting to the baseline's existing 2pt.
                    // Keep the original Text rasterization/fitting behavior.
                    .minimumScaleFactor(preservesBaselineTextFit ? 0.7 : 1)
            }
        }
        .fixedSize(horizontal: !preservesBaselineTextFit, vertical: false)
    }

    func dailyHeaderActions(compact: Bool) -> some View {
        moreMenu.buttonStyle(BTHUDPressStyle()).font(.system(size: 22, weight: .medium))
            .frame(width: 44, height: 44)
            .overlay(Circle().stroke(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
    }

    func dailyScrollingHeader(plan: DailyLayoutMetrics.Header) -> some View {
        HStack(spacing: Spacing.xs) {
            dailyHeaderTitle(compact: true, showsTitle: plan.showsTitle)
                .frame(width: plan.leadingWidth, alignment: .leading)
            dailyPaletteBall(PositionPlayBall.cueKey, diameter: plan.style.diameter,
                             slotWidth: DailyLayoutMetrics.Header.overflowSlotWidth)
                .padding(.horizontal, Spacing.xs)
                .background { dailyPaletteBackground }
            ScrollView(.horizontal) {
                HStack(spacing: 0) {
                    ForEach(dailyPaletteKeys.filter { !PositionPlayBall.isCue($0) }, id: \.self) { key in
                        HStack(spacing: 0) {
                            if dailyPaletteSectionStart(key) {
                                Rectangle().fill(HUDStyle.hairline).frame(width: 1, height: 18)
                                    .padding(.horizontal, 2).accessibilityHidden(true)
                            }
                            dailyPaletteBall(key, diameter: plan.style.diameter,
                                             slotWidth: DailyLayoutMetrics.Header.overflowSlotWidth)
                        }
                    }
                }
                .padding(.horizontal, Spacing.xs)
            }
            .scrollIndicators(.hidden)
            .frame(width: plan.targetViewportWidth, height: 44)
            .background { dailyPaletteBackground }
            .clipped()
            .contentShape(Rectangle())
            .accessibilityIdentifier("dailyClearance.scrollingPalette")
            dailyHeaderActions(compact: true)
                .fixedSize(horizontal: true, vertical: false)
                .disabled(isTemporaryTopDown)
        }
        .offset(y: 3)
    }

    private var planningBackTitle: String {
        guard layoutLanguage != .simplified else { return layoutLanguage.text(planningBackName) }
        if planningBackName == .layoutPreviousStep {
            return layoutLanguage.text(layoutLanguage == .english ? .layoutBack : .layoutPreviousStep)
        }
        return layoutLanguage.text(.tableRetryShort)
    }

    private var planningBackName: CueLanguage.Key {
        if isDailyClearance { return .layoutPreviousStep }
        if isMultiBall && multiBallController.isPlanning && (multiBallController.canGoToPreviousStep || !vm.canReplay) { return .layoutPreviousStep }
        return .layoutRetryShot
    }

    func dailyCompactAction(_ title: String, symbol: String, id: String, size: CGFloat = 44,
                            action: @escaping () -> Void) -> some View {
        BTHUDCompactAction(title: title, symbol: symbol, size: size, action: action)
            .accessibilityIdentifier(id)
    }

    var dailyPaletteGame: DailyClearanceGame {
        !isDailyClearance ? .chineseEightBall : (dailyController.game ?? preferences.dailyClearanceGame)
    }

    var dailyPaletteKeys: [String] {
        if let formation { return formation.paletteKeys }
        if isRackPractice { return rackController.paletteKeys }
        return !isDailyClearance ? PositionPlayBall.allKeys : dailyPaletteGame.paletteKeys
    }
    var maximumPaletteCount: Int {
        if let formation { return min(15, formation.maximumPaletteCount) }
        if isMultiBall { return multiBallController.configuration.maximumPaletteCount }
        if isSnake { return snakeController.configuration.count }
        return templatePaletteKeys.count
    }
    var templatePaletteKeys: [String] { dailyPaletteKeys.filter { !PositionPlayBall.isCue($0) } }

    func dailyPaletteActive(_ key: String) -> Bool {
        if isMultiBall && multiBallController.isPlanning {
            let candidates = multiBallController.editingRole == 2 ? multiBallController.thirdKeys
                : multiBallController.editingRole == 1 ? multiBallController.continuationKeys : multiBallController.legalKeys
            return candidates.contains(key) && vm.onTableKeys.contains(key)
        }
        if isRackPractice { return rackController.legalKeys.contains(key) && vm.onTableKeys.contains(key) }
        if editablePalette { return !PositionPlayBall.isCue(key) && vm.onTableKeys.contains(key) }
        if isStandard {
            guard !vm.isBreakMode, vm.onTableKeys.contains(key) else { return false }
            return rules?.legalTargetKeys(tableKeys: Set(vm.onTableKeys)).contains(key) ?? false
        }
        guard !vm.isBreakMode, !isDailyResult,
              dailyController.game != .chineseEightBall || dailyController.assignedGroup != nil else { return false }
        return dailyController.legalTargetKeys(tableKeys: Set(vm.onTableKeys)).contains(key)
    }

    func dailyPaletteSectionStart(_ key: String) -> Bool {
        !isRackPractice && formation == nil && dailyPaletteGame == .chineseEightBall && ["_8", "_9"].contains(key)
    }

    func dailyLandscapePalette(diameter: CGFloat) -> some View {
        let cueWidth = diameter + 2 + 2 * Spacing.xs
        return HStack(spacing: Spacing.xs) {
            dailyPaletteBall(PositionPlayBall.cueKey, diameter: diameter)
                .padding(.horizontal, Spacing.xs)
                .background { dailyPaletteBackground }
            HStack(spacing: 0) {
                ForEach(dailyPaletteKeys.filter { !PositionPlayBall.isCue($0) }, id: \.self) { key in
                    HStack(spacing: 0) {
                        if dailyPaletteSectionStart(key) {
                            Rectangle().fill(HUDStyle.hairline).frame(width: 1, height: 18)
                                .padding(.horizontal, 2).accessibilityHidden(true)
                        }
                        dailyPaletteBall(key, diameter: diameter)
                    }
                }
            }
            .padding(.horizontal, Spacing.xs)
            .background { dailyPaletteBackground }
            // A matching empty wing keeps the target row centered for every game.
            Color.clear.frame(width: cueWidth, height: 44)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
        .background(Color.clear.accessibilityElement()
            .accessibilityIdentifier("dailyClearance.singleRowPalette"))
    }

    var dailyPaletteBackground: some View {
        Capsule().fill(HUDStyle.controlBackground)
            .overlay(Capsule().stroke(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
            .frame(height: 34)
            .allowsHitTesting(false)
    }

    private func paletteDescription(role: Int?, count: Int, onTable: Bool, active: Bool) -> String {
        if let role, let style = BallRoleStyle(rawValue: role) {
            if layoutLanguage == .simplified { return style.label }
            switch style {
            case .current: return layoutLanguage.text(.tableBallCurrent)
            case .next: return layoutLanguage.text(.tableBallNext)
            case .upcoming: return layoutLanguage.text(.tableBallLater)
            }
        }
        if count > 0 { return layoutLanguage.countText(.freeBallQuantity, count) }
        if vm.isBreakMode { return layoutLanguage.text(.freeBreakLocked) }
        if onTable { return layoutLanguage.text(active ? .multiEligibleNow : .tableOn) }
        return layoutLanguage.text(editablePalette ? .tableOff : .multiPotted)
    }

    func dailyPaletteBall(_ key: String, diameter: CGFloat, slotWidth: CGFloat? = nil, slotHeight: CGFloat = 44) -> some View {
        let actionKey = formation?.paletteActionKey(key) ?? key
        let onTable = vm.onTableKeys.contains(actionKey)
        let target = isFormationEditor ? formation?.focusKey : (isSnake ? snakeController.targetKey : vm.selectedTargetKey)
        let selected = !vm.isBreakMode && onTable && target == actionKey
            && !(isDailyClearance && dailyController.isPlanning) && !(isMultiBall && multiBallController.isPlanning)
        // Capture the value while this view updates; reading a controller reference
        // only inside the button label can retain an old role after reassignment.
        let planningRole: Int? = !onTable || vm.isBreakMode ? nil : (isMultiBall && multiBallController.isPlanning
            ? (0..<3).first(where: { multiBallController.roleKey($0) == actionKey }) : dailyController.shotPlan?.role(of: actionKey))
        let state = BTBallPaletteState(editablePalette ? .placement : .remaining, onTable: onTable,
            selected: selected || planningRole != nil, preparingBreak: vm.isBreakMode)
        let quantity = formation?.isTemplateEditor == false ? (formation?.paletteCount(key) ?? 0) : 0
        return Button {
            editor?.onInteraction()
            if isFormationEditor {
                if onTable { formation?.select(actionKey) }
                else { formation?.place(actionKey, world: nil) }
            }
            else if editablePalette {
                if onTable { vm.pulseTableBall(actionKey) }
                else { placeSimulationBall(actionKey, world: nil) }
            } else if onTable {
                if PositionPlayBall.isCue(key) { vm.pulseTableBall(actionKey) }
                if isMultiBall && multiBallController.isPlanning { multiBallController.selectPaletteBall(actionKey) }
                else if let node = vm.scene.allBallNodes[actionKey] { handleTargetTap(node) }
            } else if !isRackPractice { flash("这颗球已进袋", tone: .warning) }
        } label: {
            PoolBallFace(key: key, diameter: diameter)
                .opacity(state.opacity)
                .overlay(Circle().stroke(BallRoleStyle.current.color, lineWidth: 2)
                    .padding(-1).opacity(selected ? 1 : 0))
                .overlay {
                    if let role = planningRole {
                        Circle().stroke(multiBallRoleTint(role), style: StrokeStyle(lineWidth: 2, dash: role == 2 ? [3, 3] : []))
                            .padding(-2)
                            .overlay(alignment: .bottomTrailing) {
                                BTPaletteRoleNumber(role: role == 0 ? .current : role == 1 ? .next : .upcoming)
                            }
                    }
                }
                .frame(width: slotWidth ?? diameter + 2, height: min(max(32, diameter), slotHeight))
                .overlay(alignment: .bottomTrailing) {
                    if quantity > 1 {
                        Text("\(quantity)").font(.btMicro).fontWeight(.semibold).monospacedDigit()
                            .foregroundStyle(.white).padding(.horizontal, 3)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(HUDStyle.panelBackground, in: Capsule())
                            .overlay(Capsule().stroke(HUDStyle.hairline,lineWidth:HUDStyle.hairlineWidth))
                            .accessibilityHidden(true)
                    }
                }
                .frame(height: slotHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(BTHUDPressStyle())
        .disabled(paletteControlsDisabled)
        .accessibilityLabel(PositionPlayBall.isCue(key) ? layoutLanguage.text(.tableCueBall)
            : layoutLanguage.text(.tableNumberedBall).replacingOccurrences(of: "{number}", with: PositionPlayBall.shortLabel(for: key)))
        .accessibilityValue(isMultiBall
            ? multiBallController.paletteValue(actionKey, role: planningRole, onTable: onTable, active: dailyPaletteActive(actionKey), language: layoutLanguage)
            : (isSnake && layoutLanguage != .simplified
               ? layoutLanguage.text(onTable ? (dailyPaletteActive(actionKey) ? .multiEligibleNow : .tableOn) : .multiPotted)
               : paletteDescription(role: planningRole, count: quantity, onTable: onTable, active: dailyPaletteActive(actionKey))))
        .accessibilityIdentifier("paletteBall_\(key)")
        .accessibilityHint(editablePalette ? layoutLanguage.text(.freePlaceHint) : "")
        .simultaneousGesture(simulationPaletteDrag(actionKey, diameter: diameter), including: editablePalette && !onTable ? .all : .subviews)
    }

    func dailySpinPadRect(in size: CGSize) -> CGRect {
        let halfLength = vm.scene.cameraRig?.tableOuterHalfLength ?? CameraRig.defaultTableOuterHalfLength
        let halfWidth = vm.scene.cameraRig?.tableOuterHalfWidth ?? CameraRig.defaultTableOuterHalfWidth
        let rotated = dailyPortrait
        guard let scale = CameraRig.landscapeOrthographicScale(viewSize: size,
            halfLength: rotated ? halfWidth : halfLength, halfWidth: rotated ? halfLength : halfWidth) else { return .zero }
        let points = size.height / CGFloat(2 * scale)
        let width = CGFloat(rotated ? AngleSceneCalculator.innerWidth : AngleSceneCalculator.innerLength) * points
        let height = CGFloat(rotated ? AngleSceneCalculator.innerLength : AngleSceneCalculator.innerWidth) * points
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
    }

    var dailyControlsDisabled: Bool {
        sequenceReadOnly || isTemporaryTopDown || dailyDecisionActive || vm.isPlaying || isDailyResult || !dailyController.breakChoices.isEmpty || (vm.breakRunner.map { $0.phase != .racked } ?? false)
    }

    /// Manual placement remains available in the temporary view; gameplay and read-only gates still apply.
    private var paletteControlsDisabled: Bool {
        sequenceReadOnly || vm.isPlaying || vm.isBreakMode || dailyDecisionActive
        || !dailyController.breakChoices.isEmpty || (isTemporaryTopDown && !editablePalette)
        || (editablePalette && (isDailyResult || (vm.breakRunner.map { $0.phase != .racked } ?? false)))
    }

    private var usesMergedCamera: Bool { vm.scene.cameraRig?.usesMergedCamera == true }

    private var usesDailyTwoViewControls: Bool {
        usesCoreTemplate && vm.scene.cameraRig?.usesTwoViewCameraControls == true
    }

    private var isTemporaryTopDown: Bool {
        usesDailyTwoViewControls && vm.temporaryTopDownActive
    }

    private var dailyTwoViewAutomaticEntryCount: Int {
        #if DEBUG
        return vm.twoViewAutomaticThirdPersonEntryCount
        #else
        return 0
        #endif
    }

    private var dailyTwoViewSolverDiagnostics: String {
        #if DEBUG
        let completed = Int(vm.entryTiming["completedSolves", default: 0])
        return " dailyShotCount=\(dailyController.shotCount) livePreviewDuringDrag=\(Int(vm.entryTiming["livePreviewDuringDrag", default: 0])) livePreviewDeliveries=\(Int(vm.entryTiming["livePreviewDeliveries", default: 0])) twoViewCompletedSolves=\(completed) twoViewComputing=\(vm.isComputing) twoViewCameraBusy=\(vm.cameraTransitionBusy) twoViewFeasible=\(vm.isFeasible) mergedTarget=\(vm.selectedTargetKey ?? "none") mergedPocket=\(vm.selectedPocketIndex) mergedCuePlacement=\(dailyController.cuePlacement)"
        #else
        return ""
        #endif
    }

    #if DEBUG
    func dailyControlsProbe(stageHeight: CGFloat, controls: DailyLayoutMetrics.Controls,
                            foundation: DailyLayoutMetrics.Foundation? = nil) -> String {
        let aim = vm.currentPlayerAim
        let range = vm.isBreakMode ? BreakFlowRunner.breakVelocityRange : ShotTuning.velocityRange
        return "stageHeight=\(stageHeight) instrumentHeight=\(dailyInstrumentHeight) controlsVerticalPadding=\(foundation == nil ? controls.verticalPadding : 0) controlsFit=\(foundation?.fits ?? controls.fitsWithoutPadding) minimumRequiredHeight=\(foundation?.left.height ?? controls.minimumRequiredHeight) horizontalActions=\(foundation?.horizontalActions ?? controls.horizontalActions) rulerHeight=\(foundation?.rulerLength ?? DailyLayoutMetrics.rulerHeight) aimX=\(aim.map { String(format: "%.8f", $0.x) } ?? "nil") aimZ=\(aim.map { String(format: "%.8f", $0.z) } ?? "nil") velocityMin=\(range.lowerBound) velocityMax=\(range.upperBound) velocity=\(dailyVelocity.wrappedValue) spinX=\(dailySpinX.wrappedValue) spinY=\(dailySpinY.wrappedValue) showAimCloseup=\(pagePreferences.enabled(.closeup)) phase=\(dailyController.phase?.rawValue ?? "none") game=\(dailyController.game?.rawValue ?? "none") breakChoiceCount=\(dailyController.breakChoices.count) cuePlacement=\(dailyController.cuePlacement) dailyShotCount=\(dailyController.shotCount)"
    }
    #endif

    var dailyVelocity: Binding<Double> {
        Binding(get: { vm.breakRunner?.velocity ?? vm.velocity }, set: { value in
            if let runner = vm.breakRunner { runner.velocity = value }
            else { vm.velocity = value }
        })
    }

    func updateDailySpin(_ x: Double, _ y: Double) {
        guard !sequenceReadOnly else { return }
        vm.cancelPowerRelease()
        if let runner = vm.breakRunner {
            runner.spinX = x
            runner.spinY = y
        } else {
            vm.updateSpin(x: x, y: y)
        }
    }

    var dailySpinX: Binding<Double> {
        Binding(get: { vm.breakRunner?.spinX ?? vm.spinX }, set: { value in
            vm.cancelPowerRelease()
            if let runner = vm.breakRunner { runner.spinX = value }
            else { vm.spinX = value }
        })
    }

    var dailySpinY: Binding<Double> {
        Binding(get: { vm.breakRunner?.spinY ?? vm.spinY }, set: { value in
            vm.cancelPowerRelease()
            if let runner = vm.breakRunner { runner.spinY = value }
            else { vm.spinY = value }
        })
    }

    @ViewBuilder var dailyLandscapeFeedback: some View {
        if dailyController.isCompleted {
            dailyCompletionBar
        } else if dailyController.phase == .failed {
            dailyFailureBar
        }
    }
}

struct DailyStrikeButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Color.btText)
            .background(configuration.isPressed ? HUDStyle.selectedBackground : HUDStyle.controlBackground, in: Circle())
            .overlay(Circle().stroke(HUDStyle.hairline, lineWidth: HUDStyle.hairlineWidth))
            .contentShape(Circle())
    }
}

private struct DailyCameraReadableBoundsKey: PreferenceKey {
    static let defaultValue: Anchor<CGRect>? = nil
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        if let next = nextValue() { value = next }
    }
}

private struct DailyCameraReadableFrameKey: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue() { value = next }
    }
}

private struct DailyCameraControlHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct DailyHeaderTitleWidthsKey: PreferenceKey {
    static let defaultValue: [Int: CGFloat] = [:]
    static func reduce(value: inout [Int: CGFloat], nextValue: () -> [Int: CGFloat]) {
        value.merge(nextValue(), uniquingKeysWith: { _, next in next })
    }
}

private struct DailyInstrumentHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct DailyStrikeFrameKey: PreferenceKey {
    static let defaultValue: CGRect? = nil
    static func reduce(value: inout CGRect?, nextValue: () -> CGRect?) {
        if let next = nextValue(), !next.isNull, !next.isInfinite,
           next.width > 0, next.height > 0 { value = next }
    }
}

private struct DailyHeaderTitleHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

/// Page state is independent of the View value. Model callbacks only borrow it;
/// capturing FreePlayView itself retains its StateObject (and the entire scene).
@MainActor
final class FreePlayRulesSession: ObservableObject {
    @Published var rules: (any BilliardRulesEngine)?
    @Published var rulingText = ""
    @Published var scoreboardText = ""
    @Published var currentPlayerLabel = ""

    static func connect(vm: PositionPlayViewModel, rules: FreePlayRulesSession,
                        daily: DailyClearanceController, notices: BTRuleNoticeCenter,
                        mode: FreePlayEntryMode, isEditor: Bool, isTryout: Bool,
                        usesEditorAttackRecommendations: Bool = false,
                        noticeLanguage: @escaping () -> CueLanguage = { .current }) {
        // These callbacks outlive setup. Resolve the language for each new event.
        let localize: (String) -> String = { raw in
            let language = noticeLanguage()
            return mode == .multiBallPractice ? language.multiMessage(raw) : language.freeTableNotice(raw)
        }
        // Install before setup/loadBoard so the first recommendation uses the page policy.
        // Editors and guided tryouts retain authored targets and archived shot parameters.
        vm.resetsVelocityAfterShot = !isEditor && !isTryout
        vm.usesAttackRecommendations = !isTryout
            && (usesEditorAttackRecommendations || (!isEditor && (mode == .shotSimulation || mode == .dailyClearance)))
        vm.usesShotComfortRanking = !isTryout && (!isEditor || vm.usesAttackRecommendations)
        vm.usesAutomaticPocketFallback = true
        vm.hasRuleDefinedTargets = mode == .dailyClearance || mode == .multiBallPractice
        vm.legalAimTargets = { [weak rules, weak daily] keys in
            if mode == .dailyClearance { return daily?.legalTargetKeys(tableKeys: keys) ?? keys }
            return rules?.rules?.legalTargetKeys(tableKeys: keys) ?? keys
        }
        vm.onAimModeNotice = { [weak notices] message in
            // The selected mode is already readable on the practice controls.
            if mode == .dailyClearance || isTryout {
                notices?.show(message, tone: .info, priority: .mode, localize: localize)
            }
        }
        vm.onAutomaticPocketFallback = mode == .shotSimulation ? { [weak notices] message in
            notices?.show(message, tone: .info, priority: .mode, localize: localize)
        } : nil
        vm.onAimSelectionNotice = { [weak notices] in notices?.show($0, tone: .warning, priority: .selection, localize: localize) }
        if mode == .dailyClearance {
            vm.practiceCanStartShot = { [weak daily] in daily?.canStartShot() == true }
            vm.nextObservationShot = { [weak daily] in
                guard let daily, daily.phase == .playing, daily.cuePlacement == .none,
                      daily.breakChoices.isEmpty else { return .hold }
                guard daily.isPlanning else { return .recommendation }
                guard let plan = daily.shotPlan, let target = plan.first, plan.firstPocket != nil else { return .hold }
                return .assigned(target)
            }
            vm.onPracticeReadyForNextShot = { [weak daily, weak vm] in
                guard let daily, let vm else { return false }
                if daily.isPlanning {
                    daily.syncPlanAim()
                    return true
                }
                if vm.practiceUsesPlanningRoles {
                    vm.clearPracticeAimSelection()
                    daily.syncPlanAim()
                }
                return false
            }
        }
        vm.onShotWillStart = mode == .dailyClearance ? { [weak daily] in daily?.prepareShot() } : nil
        vm.onShotSettled = { [weak vm, weak rules, weak daily, weak notices] facts in
            guard let vm, !(isEditor && vm.isSequenceMode), !isTryout else { return }
            if mode == .shotSimulation {
                if facts.cuePocketed { vm.placeFromPalette(PositionPlayBall.cueKey, submitsCameraDecision: false) }
                return
            }
            if mode == .dailyClearance {
                guard let ruling = daily?.handleShotSettled(facts) else { return }
                if ruling.completed || ruling.failed { notices?.clear() }
                else if ruling.message != "继续击球" {
                    notices?.show(ruling.message, tone: ruling.foul ? .warning : .info, priority: .ruling, localize: localize)
                }
                return
            }
            defer { if facts.cuePocketed { vm.placeFromPalette(PositionPlayBall.cueKey, submitsCameraDecision: false) } }
            guard let session = rules, let engine = session.rules else { return }
            let ruling = engine.judge(facts)
            session.rulingText = ruling.message
            session.scoreboardText = engine.scoreboardText
            session.currentPlayerLabel = engine.isGameOver ? "" : engine.playerLabel(engine.currentPlayer)
            if ruling.ballInHand, !ruling.gameOver {
                notices?.show(ruling.message + "；自由球：可任意拖放母球", tone: .warning, priority: .ruling, localize: localize)
            }
        }
    }
}

// Only project system-authored notices. Keep raw texts for the original
// selection, priority and scoring comparisons, including when language changes.
extension CueLanguage {
    private static let freeTableNotices: [String: Key] = {
        let keys: [Key] = [.freeAlreadyPotted, .freeCueLocked, .freeBehindLine, .freeBlockedSpot,
                           .freeRemoved, .freeNoPlacement, .freeNewTarget,
                           .sequenceModeFree, .sequenceModePocket, .sequenceSelectFirst, .sequenceNoLine,
                           .sequenceNoPocket, .sequenceAimChanged, .sequenceNoRoute]
        return Dictionary(uniqueKeysWithValues: keys.map { (CueLanguage.simplified.text($0), $0) })
    }()

    func freeTableNotice(_ raw: String) -> String {
        guard self != .simplified else { return raw }
        if let key = Self.freeTableNotices[raw] { return text(key) }
        let template = CueLanguage.simplified.text(.freeIllegalBall)
        let fields = template.components(separatedBy: "{number}")
        if fields.count == 2, raw.hasPrefix(fields[0]), raw.hasSuffix(fields[1]) {
            let number = raw.dropFirst(fields[0].count).dropLast(fields[1].count)
            if let value = Int(number), (1...15).contains(value), String(value) == number {
                return text(.freeIllegalBall).replacingOccurrences(of: "{number}", with: String(number))
            }
        }
        let localized = multiMessage(raw)
        return localized == raw ? dailyMessage(raw) : localized
    }
}
