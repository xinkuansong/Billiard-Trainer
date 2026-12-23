import Foundation
import SceneKit
import SwiftUI
import Combine

/// 思路训练器 ViewModel（走位反解器，ADR-P13-01）。
///
/// 复用 `AngleTrainingScene`（USDZ 真台 + 球节点）与 `AngleSceneView` 摆球/点选交互。
/// 与走位编排台不同：用户不再设塞/力度/瞄准——而是摆「母球 + 目标球 + 袋口」后，用约束工具
/// 画**可行落区**（情形 A）或标 **K 球过点**（情形 B），由 `PositionPlaySolver` 离线反解出
/// 塞与力度。结果默认显示最优解、可「下一解」翻档；塞/力度控件转为**只读指示器**展示当前解。
@MainActor
final class SiluTrainerViewModel: TeachingTableHost, BoardMemoryHosting {
    let teachingCameraDecision: TeachingCameraDecisionState? = TeachingCameraDecisionState()
    private var restoringCameraDecision = false
    var teachingCameraDecisionInput: TeachingCameraDecisionInput? {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return .init(scene: scene,
            choices: [selectedTargetKey ?? "", String(selectedPocketIndex), String(isBreakMode),
                      String(passVMin), String(pointTolerance), String(allowSideSpin), String(basicPositionOnly)],
            constraint: draft.flatMap { try? encoder.encode($0) })
    }
    var teachingCameraDecisionEnabled: Bool {
        !activitySuspended && !isPlaying && !isBreakMode && !restoringCameraDecision
    }
    var teachingCameraDecisionReady: Bool {
        !isDrawingConstraint && scene.cueBallNode?.isHidden == false && targetNode?.isHidden == false
            && (0..<6).contains(selectedPocketIndex) && currentConstraint() != nil
    }
    var teachingCameraDecisionResolvedAim: SCNVector3? {
        !isComputing && currentSolution?.prediction.hasFinalTableState == true
            && scene.cueStick?.rootNode.isHidden == false ? lastAimDirection : nil
    }
    let boardMemory = BoardMemory(page: "silu")
    var allowsCueOnlyObservation: Bool { true }
    private var pendingMemoryInput: SavedSolveInput?
    @Published var cameraTransitionBusy = false
    @Published var temporaryTopDownActive = false
    @Published var topDownContentRevision = 0
    @Published var topDownSelectionChanged = false
    @Published private(set) var isDragging = false
    var targetNode: SCNNode? { isBreakMode ? nil : selectedTargetKey.flatMap { scene.allBallNodes[$0] } }
    var permitsFirstPersonAddress: Bool {
        if let runner = breakRunner { return !runner.isBusy && runner.aimDir != nil }
        return canStrike && lastAimDirection != nil
    }
    var currentPlayerAim: SCNVector3? {
        if let runner = breakRunner { return runner.aimDir }
        if permitsFirstPersonAddress, let lastAimDirection { return lastAimDirection }
        guard let cue = scene.cueBallNode, !cue.isHidden, let point = selectionAimPoint else { return nil }
        let delta = SCNVector3(point.x - cue.position.x, 0, point.z - cue.position.z)
        return delta.length() > 0.0001 ? delta.normalized() : nil
    }

    private var selectionAimPoint: SCNVector3? {
        guard let targetNode, !targetNode.isHidden else { return nil }
        guard (0..<6).contains(selectedPocketIndex) else {
            return !automaticRecommendationEnabled && selectionSource != .automatic ? targetNode.position : nil
        }
        let pocket = AngleSceneCalculator.effectivePocketAimPoint(targetBall: targetNode.position,
            pocketIndex: selectedPocketIndex, surfaceY: scene.surfaceY)
        return AngleSceneCalculator.ghostBallPosition(targetBall: targetNode.position,
            pocket: pocket, ballRadius: AngleSceneCalculator.ballRadius)
    }

    func selectTarget(key: String) {
        guard !isBreakMode, !isPlaying, !isComputing, let node = scene.allBallNodes[key] else { return }
        selectTarget(node: node)
    }


    var solvedContactCloseup: AimCloseupSnapshot? {
        guard !activitySuspended, !isPlaying, !temporaryTopDownActive,
              canStrike || isAdjustingSolution,
              let solution = isAdjustingSolution ? (adjustmentPreview ?? currentSolution) : currentSolution else { return nil }
        return solvedContactCloseup(for: solution.prediction)
    }

    private var activeOrdinaryPlayback: TrajectoryPlayback?
    private var playbackGeneration = 0 {
        didSet {
            activeOrdinaryPlayback?.cancelFrameWrites()
            activeOrdinaryPlayback = nil
            scene.cameraRig?.endP01RollingShot()
        }
    }
    private var activitySuspended = false
    private var resumeAdjustment = false
    private var resumeSolve = false
    func resumeTeachingActivity() {
        guard activitySuspended else { return }
        activitySuspended = false
        if let runner = breakRunner { runner.resumeActivity(); return }
        if resumeAdjustment { resumeAdjustment = false; adjustCurrentSolution() }
        else if resumeSolve { resumeSolve = false; solve() }
        else { redrawTrajectory() }
    }

    func stopForDismissal() {
        guard !activitySuspended else { return }
        activitySuspended = true
        teachingCameraDecision?.cancel()
        let interruptedDrawing = isDrawingConstraint
        cancelConstraintDrag()
        playbackGeneration += 1
        resumeAdjustment = isAdjustingSolution
        resumeSolve = (isComputing && !isAdjustingSolution) || (interruptedDrawing && hasConstraint)
        let interruptedPlayback = isPlaying
        solveGeneration += 1
        cancelTemporaryTopDown()
        breakRunner?.suspendActivity()
        scene.rootNode.removeAllActions()
        scene.allBallNodes.values.forEach { $0.removeAllActions() }
        if interruptedPlayback { ShotAudioScheduler.shared.cancel() }
        scene.hideCueStick()
        scene.railInventory.cancelPlayback()
        isDragging = false
        isComputing = false
        isPlaying = false
        if let after = replayAfterBoard { finishPlayback(after: after) }
        else if interruptedPlayback, let context = lastShotContext { restore(from: context) }
    }

    // MARK: - Tools

    enum Tool: Equatable, Codable {
        /// 画落区（情形 A，区域约束）。
        case region
        /// 标落点（情形 A，精确点 + 容差，最小化到点距离）。
        case restPoint
        /// 标 K 球过点（情形 B）。
        case passPoint
    }

    enum RegionShape: String, CaseIterable, Codable { case rect = "矩形", circle = "圆" }

    /// 约束草稿（归一化系）。共享定义见 `SolveConstraintDraft`（G17，跨反解页统一口径）。
    typealias Draft = SolveConstraintDraft

    // MARK: - Scene

    let scene = AngleTrainingScene(trajectoryWidths: .interactiveTable)
    private var pocketMarkers: [SCNNode] = []
    private var trajectoryNodes: [SCNNode] = []
    private var constraintNodes: [SCNNode] = []
    private var selectionNodes: [SCNNode] = []

    // MARK: - Published board / selection

    @Published private(set) var onTableKeys: [String] = []
    @Published private(set) var automaticRecommendationEnabled: Bool

    init(automaticRecommendationEnabled: Bool = true) {
        self.automaticRecommendationEnabled = automaticRecommendationEnabled
    }
    private var selectionSource: AimSelectionSource = .automatic

    func setAutomaticRecommendation(_ enabled: Bool) {
        guard enabled != automaticRecommendationEnabled else { return }
        let previous = (selectedTargetKey, selectedPocketIndex)
        automaticRecommendationEnabled = enabled
        if enabled {
            if selectedTargetKey == nil { autoSelectTarget() }
            else if selectedPocketIndex < 0 { selectBestPocket() }
        } else {
            if selectionSource == .automatic { selectedTargetKey = nil }
            if selectionSource != .manualPair { selectedPocketIndex = -1 }
        }
        if previous != (selectedTargetKey, selectedPocketIndex) {
            invalidateSolutions()
            commitTeachingCameraDecision()
        }
    }

    @Published private(set) var selectedTargetKey: String? { didSet { updatePocketHighlights() } }
    @Published var selectedPocketIndex: Int = -1 { didSet { updatePocketHighlights() } }

    var paletteKeys: [String] {
        PositionPlayBall.allKeys.filter { !onTableKeys.contains($0) }
    }

    // MARK: - Published tool state

    @Published var activeTool: Tool = .region {
        didSet { if oldValue != activeTool && informationEvent.kind != .failure { setStatus(toolHint())} }
    }
    @Published var regionShape: RegionShape = .rect
    @Published private(set) var hasConstraint = false
    private var draft: Draft?
    /// 情形 B 过点最小速度（m/s）。
    var passVMin: Double = 0.3
    /// 落点「命中」容差半径（归一化单位，≈0.02→约 5cm）。母球停点落入此半径内即视为命中。
    var pointTolerance: Double = 0.02

    // MARK: - Published solve options (可选收窄；默认 = 完整能力，与原行为一致)

    /// 是否允许左右塞（英式塞）。默认允许（完整能力）；关 → 仅中杆/高低杆（spinX=0，精修锁横塞）。
    /// 竖塞（高低杆）始终全开——它是走位入门核心技术，不做区分。
    @Published var allowSideSpin: Bool = true {
        didSet { if oldValue != allowSideSpin { invalidateSolutions(); commitTeachingCameraDecision() } }
    }
    /// 是否仅基础走位（吃库 ≤1）。默认否（不限）；开 → 优先 ≤1 库解，无解兜底多库并标「进阶」。
    @Published var basicPositionOnly: Bool = false {
        didSet { if oldValue != basicPositionOnly { invalidateSolutions(); commitTeachingCameraDecision() } }
    }

    // MARK: - Published shot params (当前解的只读指示)

    @Published private(set) var velocity: Double = 3.0
    @Published private(set) var spinX: Double = 0
    @Published private(set) var spinY: Double = 0

    // MARK: - Published solve state

    @Published var cameraMode: AngleTrainingScene.CameraMode = .topDown2DRotated {
        didSet { if oldValue != cameraMode { refreshShotAssistVisibility() } }
    }
    @Published var hides3DShotAssists = false {
        didSet { if oldValue != hides3DShotAssists { refreshShotAssistVisibility() } }
    }
    private var showsShotAssists: Bool { cameraMode != .perspective3D || !hides3DShotAssists }
    func refreshShotAssistVisibility() {
        breakRunner?.showsAimAssist = showsShotAssists
        guard !isPlaying, !isBreakMode else { return }
        if (!isComputing || isAdjustingSolution), let solution = isAdjustingSolution ? (adjustmentPreview ?? currentSolution) : currentSolution { drawTrajectory(solution.prediction, shot: solution.shot) }
        else { clearTrajectory() }
        refreshOverlays()
    }
    @Published private(set) var isPlaying = false {
        didSet {
            scene.cameraRig?.p01ShotFrozen = isPlaying
            if !isPlaying { scene.cameraRig?.endP01RollingShot() }
        }
    }
    @Published private(set) var isComputing = false
    @Published private(set) var isAimTableDragging = false
    @Published private(set) var solutions: [PositionPlaySolution] = []
    @Published private(set) var currentIndex = 0
    @Published private(set) var statusText = "拖球摆位 · 在桌面上选目标球、袋口及约束"

    // MARK: - Adjustment draft (K13 / X6 — semantic source for X5 bank/kick transplant)
    //
    // Contract (draft-layer state machine):
    // - `solutions[]` is the immutable catalog after solve; never mutated by fine-tune.
    // - `adjustmentDraft` is the forward-recomputed display/strike candidate for `currentIndex`.
    // - `currentSolution` = draft ?? solutions[currentIndex]  → UI / canStrike / play() all read this.
    // Transitions:
    //   adjust(params)     Clean → Drafted | Drafted → Drafted (further tweak bases on draft)
    //   nextSolution       Drafted/Clean → Clean(nextIndex); draft discarded; catalog shown
    //   showSolution(at:)  → Clean(index); draft discarded
    //   invalidate / solve → Clean; draft discarded
    // Fine-tune = forward re-predict via `PositionPlayShotSolver` (no new physics); miscue circle
    // clamp stays in `BTSpinPad`. Solve-range toggles do NOT constrain fine-tune spin axes.

    /// Fine-tune draft for the current catalog index; nil means showing the catalog solution.
    @Published private(set) var informationEvent = PlanningInformationEvent(kind: .context, text: "")
    var isSolutionAdjusted: Bool { adjustmentDraft != nil }
    private func setStatus(_ text: String, kind: PlanningInformationEvent.Kind = .context) {
        statusText = text
        informationEvent = PlanningInformationEvent(kind: kind, text: text)
    }

    private var adjustmentDraft: PositionPlaySolution?

    var permitsPocketPreview: Bool {
        !isBreakMode && !isPlaying && !isComputing && !isAimTableDragging && !activitySuspended
            && currentSolution?.isBankFallback != true && currentSolution?.prediction.hasCombinationRoute != true
    }
    var previewPocketAim: SCNVector3? {
        guard let solution = currentSolution, solution.shot.targetKey == selectedTargetKey,
              ShotIntent.pocketIndex(for: solution.shot.pocket) == selectedPocketIndex else { return nil }
        let aim = solution.prediction.pocketAimPoint
        return aim.x == 0 && aim.z == 0 ? nil : aim
    }

    var currentSolution: PositionPlaySolution? {
        guard solutions.indices.contains(currentIndex) else { return nil }
        return adjustmentDraft ?? solutions[currentIndex]
    }
    var hasSolutions: Bool { !solutions.isEmpty }
    var canStrike: Bool { !activitySuspended && !temporaryTopDownActive && !isPlaying && !isComputing && adjustmentIsValid && (currentSolution?.prediction.feasible ?? false)
            && (currentSolution?.prediction.hasFinalTableState ?? false)
        && (currentSolution?.prediction.duration ?? 0) > 0.05 }

    // MARK: - Internals

    private var lastAimDirection: SCNVector3?

    var playerCameraAim: SCNVector3? { lastAimDirection }

    var canObserveCurrentAim: Bool {
        cameraMode == .perspective3D && canStrike && lastAimDirection != nil
            && scene.cueBallNode?.isHidden == false
    }

    func observeCurrentAim() {
        guard canObserveCurrentAim, let cue = scene.cueBallNode,
              let aim = lastAimDirection else { return }
        scene.cameraRig?.enterAiming(cueBallPosition: cue.position, targetDirection: aim)
    }
    private let solveQueue = DispatchQueue(label: "com.qiuji.silu-solve", qos: .userInitiated)
    private var solveWork: DispatchWorkItem?
    private var automaticSolveTask: Task<Void, Never>?
    @Published private(set) var isDrawingConstraint = false
    private var draftBeforeDrag: Draft?
    private let adjustmentScheduler = LatestPredictionScheduler<ShotPrediction?>()
    private var adjustmentPreview: PositionPlaySolution?
    #if DEBUG
    private(set) var adjustmentDeliveriesForTesting = 0
    var adjustmentDelayForTesting: TimeInterval {
        get { adjustmentScheduler.delayForTesting }
        set { adjustmentScheduler.delayForTesting = newValue }
    }
    #endif
    @Published private(set) var isAdjustingSolution = false

    func setAimTableDragging(_ active: Bool) {
        isAimTableDragging = active
    }
    private var adjustmentIsValid = true
    private var solveGeneration = 0 {
        didSet { automaticSolveTask?.cancel(); automaticSolveTask = nil; solveWork?.cancel(); solveWork = nil; adjustmentScheduler.invalidate(); adjustmentPreview = nil; isAdjustingSolution = false }
    }
    private var surfaceY: Float { scene.surfaceY }

    // MARK: - Last shot（条 21.3 + G17：上一杆完整恢复 / 回放）

    /// 思路页「上一杆」完整上下文 = 共享求解快照 + 本页选择模型（目标球 + 袋口）。
    /// 上一杆 = 回到击打前**完整状态**（球形 + 约束 + 解 + 打点/力度/瞄准 + 目标/袋口，免重解）；
    /// 回放 = 重播击打动画。
    /// （internal 而非 private：供单测直接验证「快照→恢复」逐字段一致，见 `PositionPlayUndoSnapshotTests`。）
    struct UndoContext {
        var snapshot: SolveShotSnapshot
        var selectedTargetKey: String?
        var selectedPocketIndex: Int
        var selectionSource: AimSelectionSource = .manualPair
        var perspectiveView: CameraRig.PerspectiveState? = nil
        /// 击打前球体姿态（与 `snapshot.before` 配对）；退回 / 回放起点连同位置一起恢复。
        var ballPoses: BallPoseSnapshot = [:]
        var rails = PocketRailSnapshot()
    }
    private var lastShotContext: UndoContext?
    /// 回放开始时抓的「击打后局面」姿态，回放收尾连同 `after` 位置一起写回。
    private var replayCamera = ShotReplayCamera()
    private var replayAfterBoard: BoardSnapshot?
    private var replayAfterPoses: BallPoseSnapshot = [:]
    private var replayAfterRails = PocketRailSnapshot()
    @Published private(set) var canUndoShot = false
    @Published private(set) var canPlayback = false

    // MARK: - Setup

    func setupScene() {
        scene.usesAdaptiveDiagramLabels = true
        scene.configureReferenceTableRendering()
        scene.configureShotAwareCamera()
        scene.setupScene()
        configureTeachingCamera(policy: .p01Replayable)
        scene.setupVisualizationNodes()
        pocketMarkers = scene.addPocketMarkers()
        scene.hideAllBalls()
        scene.hideCueStick()
        scene.cameraRig?.topDownPanOffset = .zero
        applyDefaultLayout()
        resetTeachingCameraDecision()
    }

    private func applyDefaultLayout() {
        place(key: PositionPlayBall.cueKey, normalized: CanvasPoint(x: 0.30, y: 0.30),
              cuePose: .reseat)
        place(key: "_1", normalized: CanvasPoint(x: 0.62, y: 0.20))
        refreshOnTableKeys()
        selectionSource = .automatic
        selectedTargetKey = automaticRecommendationEnabled ? "_1" : nil
        selectedPocketIndex = -1
        selectBestPocket()
        refreshOverlays()
    }

    /// 载入外部球形（如「拍照建球形」快照）：清场 → 摆入快照球 → 自动选目标/最优袋 → 失效旧解。
    func loadBoard(_ snapshot: BoardSnapshot) {
        teachingCameraDecision?.cancel()
        restoringCameraDecision = true
        defer { restoringCameraDecision = false; resetTeachingCameraDecision() }
        guard !isPlaying, !snapshot.onTable.isEmpty else { return }
        scene.cameraRig?.resetClothForNewBoard()
        scene.hideAllBalls()
        for (key, pt) in snapshot.onTable {
            place(key: key, normalized: pt)
        }
        prepareForPlanning()
    }

    private func prepareForPlanning() {
        clearConstraint()
        refreshOnTableKeys()
        selectedTargetKey = nil
        selectedPocketIndex = -1
        autoSelectTarget()
        refreshOverlays()
        invalidateSolutions()
    }

    // MARK: - Board queries

    var draggableBalls: [SCNNode] {
        guard !isPlaying, !isComputing else { return [] }
        if let runner = breakRunner { return runner.draggableCue }
        return onTableKeys.compactMap { scene.allBallNodes[$0] }
    }
    var selectableBalls: [SCNNode] {
        guard !isPlaying, !isComputing, !isBreakMode else { return [] }
        return onTableKeys.filter { !PositionPlayBall.isCue($0) }.compactMap { scene.allBallNodes[$0] }
    }

    func currentSnapshot() -> BoardSnapshot {
        var dict: [String: CanvasPoint] = [:]
        for key in onTableKeys {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            let n = AngleSceneCalculator.sceneToNormalized(position: node.position)
            dict[key] = CanvasPoint(x: Double(n.x), y: Double(n.y))
        }
        return BoardSnapshot(onTable: dict)
    }

    // MARK: - Palette place / remove / drag

    private func refreshOnTableKeys() {
        onTableKeys = PositionPlayBall.allKeys.filter { !(scene.allBallNodes[$0]?.isHidden ?? true) }
    }

    func placeFromPalette(_ key: String) {
        guard !isPlaying else { return }
        place(key: key, normalized: freeNormalizedSlot(), cuePose: .reseat)
        refreshOnTableKeys()
        if automaticRecommendationEnabled, !PositionPlayBall.isCue(key), selectedTargetKey == nil {
            selectionSource = .automatic
            selectedTargetKey = key
            selectBestPocket()
        }
        invalidateSolutions()
        commitTeachingCameraDecision()
    }

    func placeFromPalette(_ key: String, atWorld world: SCNVector3) {
        guard !isPlaying else { return }
        guard let node = scene.allBallNodes[key] else { return }
        let clamped = clampMultiBall(world, movingNode: node)
        let n = AngleSceneCalculator.sceneToNormalized(position: clamped)
        place(key: key, normalized: CanvasPoint(x: Double(n.x), y: Double(n.y)),
              cuePose: .reseat)
        refreshOnTableKeys()
        if automaticRecommendationEnabled, !PositionPlayBall.isCue(key), selectedTargetKey == nil {
            selectionSource = .automatic
            selectedTargetKey = key
            selectBestPocket()
        }
        invalidateSolutions()
        commitTeachingCameraDecision()
    }

    func removeFromTable(_ key: String) {
        guard !isPlaying, !isBreakMode, !PositionPlayBall.isCue(key) else { return }
        scene.hideBall(key: key)
        if selectedTargetKey == key { selectedTargetKey = nil }
        refreshOnTableKeys()
        if selectedTargetKey == nil { autoSelectTarget() }
        invalidateSolutions()
        if onTableKeys.allSatisfy(PositionPlayBall.isCue) { selectionCameraChanged() }
        commitTeachingCameraDecision()
    }

    private func place(key: String, normalized: CanvasPoint,
                       cuePose: CueBallPosePolicy = .home) {
        let scenePos = AngleSceneCalculator.normalizedToScene(
            point: CGPoint(x: normalized.x, y: normalized.y), surfaceY: surfaceY)
        scene.showBall(key: key, scenePosition: scenePos, cuePose: cuePose)
    }

    private func freeNormalizedSlot() -> CanvasPoint {
        let candidates: [CanvasPoint] = stride(from: 0.15, through: 0.85, by: 0.1).flatMap { x in
            stride(from: 0.12, through: 0.40, by: 0.08).map { y in CanvasPoint(x: x, y: y) }
        }
        for c in candidates {
            let scenePos = AngleSceneCalculator.normalizedToScene(
                point: CGPoint(x: c.x, y: c.y), surfaceY: surfaceY)
            if !overlapsExisting(scenePos, excluding: nil) { return c }
        }
        return CanvasPoint(x: 0.5, y: 0.25)
    }

    private func overlapsExisting(_ pos: SCNVector3, excluding key: String?) -> Bool {
        for k in onTableKeys where k != key {
            guard let node = scene.allBallNodes[k], !node.isHidden else { continue }
            if AngleSceneCalculator.horizontalDistance(pos, node.position) < 2.2 * AngleSceneCalculator.ballRadius {
                return true
            }
        }
        return false
    }

    func dragBegan(node: SCNNode) {
        teachingCameraDecision?.cancel()
        boardMemory.save()
        guard !isPlaying else { return }
        isDragging = true
        if let runner = breakRunner { runner.dragBegan(node: node); return }
        TableBallPulse.beginDrag(node)
        invalidateSolutions(automatically: false)
    }

    func dragMoved(node: SCNNode, worldPosition: SCNVector3) {
        guard !isPlaying else { return }
        if let runner = breakRunner { runner.dragMoved(node: node, worldPosition: worldPosition); return }
        node.position = clampMultiBall(worldPosition, movingNode: node)
    }

    func dragEnded(node: SCNNode) {
        defer { boardMemory.save() }
        isDragging = false
        if let runner = breakRunner { runner.dragEnded(node: node); return }
        guard !isPlaying else { return }
        TableBallPulse.endDrag(node)
        invalidateSolutions()
        commitTeachingCameraDecision()
    }

    /// Pure preview: same constraints as the committed palette placement.
    func palettePlacement(_ key: String, atWorld world: SCNVector3) -> SCNVector3? {
        guard let node = scene.allBallNodes[key] else { return nil }
        return clampMultiBall(world, movingNode: node)
    }

    private func clampMultiBall(_ pos: SCNVector3, movingNode: SCNNode) -> SCNVector3 {
        var p = AngleSceneCalculator.clampAwayFromPockets(pos, surfaceY: surfaceY)
        let halfL = AngleSceneCalculator.innerLength / 2
        let halfW = AngleSceneCalculator.innerWidth / 2
        let r = AngleSceneCalculator.ballRadius
        let minDist: Float = 2 * r + 0.001
        for _ in 0..<6 {
            var moved = false
            for k in onTableKeys {
                guard let other = scene.allBallNodes[k], other !== movingNode, !other.isHidden else { continue }
                let dx = p.x - other.position.x, dz = p.z - other.position.z
                let dist = sqrtf(dx * dx + dz * dz)
                if dist < minDist {
                    if dist > 0.0001 {
                        p.x = other.position.x + (dx / dist) * minDist
                        p.z = other.position.z + (dz / dist) * minDist
                    } else { p.x += minDist }
                    moved = true
                }
            }
            p.x = max(-halfL + r, min(halfL - r, p.x))
            p.z = max(-halfW + r, min(halfW - r, p.z))
            if !moved { break }
        }
        return SCNVector3(p.x, surfaceY + r, p.z)
    }

    // MARK: - Selection

    func selectTarget(node: SCNNode) {
        guard let key = scene.ballKey(for: node) else { return }
        guard !isPlaying, onTableKeys.contains(key), !PositionPlayBall.isCue(key) else { return }
        if selectedTargetKey != key {
            selectedPocketIndex = -1
            selectionSource = .manualTarget
        } else if selectionSource == .automatic {
            selectionSource = .manualTarget
        }
        selectedTargetKey = key
        selectBestPocket()
        invalidateSolutions()
        // Pocket recommendation already acknowledges this accepted selection.
        pulseTableBall(key)
        commitTeachingCameraDecision()
    }

    func selectPocket(at index: Int) {
        guard !isBreakMode, !isPlaying, !isComputing else { return }
        guard selectedTargetKey != nil else { return }
        selectionSource = .manualPair
        selectedPocketIndex = index
        updatePocketHighlights(confirmsSelection: false)
        scene.confirmRolePocketSelection(at: index)
        invalidateSolutions()
        commitTeachingCameraDecision()
    }

    private func autoSelectTarget() {
        selectionSource = .automatic
        selectedPocketIndex = -1
        guard automaticRecommendationEnabled else { selectedTargetKey = nil; return }
        guard let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else {
            selectedTargetKey = nil
            return
        }
        let candidates = onTableKeys.filter { !PositionPlayBall.isCue($0) }
        selectedTargetKey = candidates.min { a, b in
            distanceToCue(a, cue: cue.position) < distanceToCue(b, cue: cue.position)
        }
        if selectedTargetKey != nil { selectBestPocket() }
    }

    private func distanceToCue(_ key: String, cue: SCNVector3) -> Float {
        guard let node = scene.allBallNodes[key], !node.isHidden else { return .greatestFiniteMagnitude }
        return AngleSceneCalculator.horizontalDistance(cue, node.position)
    }

    private func selectBestPocket() {
        guard automaticRecommendationEnabled else { return }
        if selectionSource == .manualPair { selectionSource = .manualTarget }
        guard let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden,
              let targetKey = selectedTargetKey,
              let target = scene.allBallNodes[targetKey], !target.isHidden else { return }
        let pockets = AngleSceneCalculator.pocketPositions(surfaceY: surfaceY)
        var bestFeasible: (index: Int, dist: Float)?
        var bestAny: (index: Int, dist: Float)?
        for i in 0..<pockets.count {
            let dist = AngleSceneCalculator.horizontalDistance(target.position, pockets[i])
            if bestAny == nil || dist < bestAny!.dist { bestAny = (i, dist) }
            let aim = AngleSceneCalculator.effectivePocketAimPoint(
                targetBall: target.position, pocketIndex: i, surfaceY: surfaceY)
            guard AngleSceneCalculator.isFeasible(
                cueBall: cue.position, targetBall: target.position, pocket: aim) else { continue }
            if bestFeasible == nil || dist < bestFeasible!.dist { bestFeasible = (i, dist) }
        }
        selectedPocketIndex = bestFeasible?.index ?? bestAny?.index ?? 0
        updatePocketHighlights(confirmsSelection: false)
        scene.confirmRolePocketSelection(at: selectedPocketIndex)
    }

    private func updatePocketHighlights(confirmsSelection: Bool = true) {
        let visible = selectedTargetKey.flatMap { scene.allBallNodes[$0] }.map { !$0.isHidden } ?? false
        scene.setPracticePocketRoles(current: !isBreakMode && visible ? selectedPocketIndex : nil, next: nil)
    }

    // MARK: - Constraint drawing (table-local normalized points from the view)

    /// 工具拖拽：起点 → 当前点（归一化系）。落区按 `regionShape` 解释；过点工具取当前点。
    func toolDrag(startNormalized start: CanvasPoint, currentNormalized cur: CanvasPoint, ended: Bool) {
        guard !activitySuspended, !isPlaying, !isComputing, !isBreakMode else { return }
        if !isDrawingConstraint {
            teachingCameraDecision?.cancel()
            draftBeforeDrag = draft
        }
        isDrawingConstraint = !ended
        invalidateSolutions(automatically: false)
        switch activeTool {
        case .passPoint:
            draft = .passPoint(cur)
        case .restPoint:
            draft = .restPoint(cur)
        case .region:
            switch regionShape {
            case .rect:
                let cx = (start.x + cur.x) / 2, cy = (start.y + cur.y) / 2
                let hw = max(0.01, abs(cur.x - start.x) / 2)
                let hh = max(0.005, abs(cur.y - start.y) / 2)
                draft = .region(.rect(center: CanvasPoint(x: cx, y: cy), halfWidth: hw, halfHeight: hh))
            case .circle:
                let dx = cur.x - start.x, dy = cur.y - start.y
                let r = max(0.01, (dx * dx + dy * dy).squareRoot())
                draft = .region(.circle(center: start, radius: r))
            }
        }
        hasConstraint = draft != nil
        renderConstraint()
        if ended {
            draftBeforeDrag = nil
            commitTeachingCameraDecision()
            scheduleAutomaticSolve()
        }
    }

    func cancelConstraintDrag() {
        teachingCameraDecision?.cancel()
        guard isDrawingConstraint else { return }
        isDrawingConstraint = false
        draft = draftBeforeDrag
        draftBeforeDrag = nil
        hasConstraint = draft != nil
        renderConstraint()
        invalidateSolutions()
    }

    func clearConstraint() {
        teachingCameraDecision?.cancel()
        draft = nil
        hasConstraint = false
        clearConstraintNodes()
        invalidateSolutions()
        setStatus(toolHint())
    }

    private func currentConstraint() -> SolveConstraint? {
        switch draft {
        case .region(let r): return .restRegion(r)
        case .restPoint(let p): return .restRegion(.point(center: p, tolerance: pointTolerance))
        case .passPoint(let p): return .passThrough(point: p, vMin: passVMin)
        case nil: return nil
        }
    }

    // MARK: - Solve (background)

    private func invalidateSolutions(automatically: Bool = true) {
        pendingMemoryInput = nil
        solveGeneration += 1
        isComputing = false
        solutions = []
        currentIndex = 0
        adjustmentDraft = nil; adjustmentPreview = nil
        clearTrajectory()
        resetParamDisplay()
        let manual = !automaticRecommendationEnabled && selectionSource != .automatic && !isBreakMode && !isPlaying
        scene.previewSelectionCue(toward: manual ? selectionAimPoint : nil, spinX: spinX, spinY: spinY)
        refreshOverlays()
        if currentConstraint() != nil { setStatus("条件已齐，自动求解走位")} else { setStatus(toolHint())}
        if automatically { scheduleAutomaticSolve() }
    }

    private func resetParamDisplay() {
        velocity = 3.0; spinX = 0; spinY = 0
    }

    private func scheduleAutomaticSolve() {
        guard !activitySuspended, !isBreakMode, !isPlaying, !isDragging, !isDrawingConstraint,
              selectedTargetKey != nil, (0..<6).contains(selectedPocketIndex),
              scene.cueBallNode?.isHidden == false, currentConstraint() != nil else { return }
        let generation = solveGeneration
        isComputing = true
        automaticSolveTask = Task { [weak self] in
            await Task.yield()
            guard let self, !Task.isCancelled, self.solveGeneration == generation,
                  !self.activitySuspended, !self.isPlaying, !self.isBreakMode,
                  !self.isDragging, !self.isDrawingConstraint else { return }
            self.isComputing = false
            self.solve()
        }
    }

    func solve() {
        guard !activitySuspended, !isBreakMode, !isPlaying, !isDragging, !isDrawingConstraint else { return }
        guard let targetKey = selectedTargetKey, selectedPocketIndex >= 0,
              let pocketId = ShotIntent.pocketId(for: selectedPocketIndex),
              let constraint = currentConstraint() else {
            setStatus(needsSetupHint(), kind: .failure)
            return
        }
        let before = currentSnapshot()
        let y = surfaceY
        let params = searchParams(for: constraint)
        solveGeneration += 1
        let gen = solveGeneration
        isComputing = true
        setStatus("求解中…", kind: .busy)
        clearTrajectory()
        scene.hideCueStick()

        let work = DispatchWorkItem { [weak self] in
            let result = PositionPlaySolver.solve(
                before: before, targetKey: targetKey, pocket: pocketId,
                constraint: constraint, surfaceY: y, params: params)
            var final = result
            var bankTried = false
            var bankEmpty = false
            var directInfeasible = false
            // 走位反解空结果 + 直击几何不可行 → 翻袋备选（不声称满足落区/过点）。
            if result.isEmpty,
               let cuePt = before.onTable[PositionPlayBall.cueKey],
               let targetPt = before.onTable[targetKey],
               let pocketIndex = ShotIntent.pocketIndex(for: pocketId) {
                let cue = PositionPlayShotSolver.scenePoint(cuePt, surfaceY: y)
                let object = PositionPlayShotSolver.scenePoint(targetPt, surfaceY: y)
                directInfeasible = DirectPotBankFallback.isDirectPotInfeasible(
                    cue: cue, target: object, pocketIndex: pocketIndex, surfaceY: y)
                if directInfeasible {
                    bankTried = true
                    let banks = DirectPotBankFallback.solveBankAlternatives(
                        cue: cue, object: object, pocketIndex: pocketIndex,
                        surfaceY: y, power: 3.0,
                        obstacles: DirectPotBankFallback.obstacles(
                            before: before, targetKey: targetKey, surfaceY: y))
                    bankEmpty = banks.isEmpty
                    final = DirectPotBankFallback.asPositionPlaySolutions(
                        banks, targetKey: targetKey, pocket: pocketId, velocity: 3.0)
                }
            }
            DispatchQueue.main.async {
                guard let self, self.solveGeneration == gen, !self.isPlaying else { return }
                self.isComputing = false
                self.solutions = final
                self.currentIndex = 0
                self.adjustmentDraft = nil; self.adjustmentPreview = nil
                if final.isEmpty {
                    self.setStatus(DirectPotBankFallback.emptySolveMessage(
                        directInfeasible: directInfeasible,
                        bankAttempted: bankTried,
                        bankEmpty: bankEmpty,
                        positionHint: "未找到解（试着放大区域或换目标袋口）"), kind: .failure)
                    self.resetParamDisplay()
                } else {
                    self.showSolution(at: 0)
                }
                self.applyRememberedInput()
            }
        }
        solveWork = work
        solveQueue.async(execute: work)
    }

    /// 由可选开关构造搜索参数：基底按约束类型取（落区/落点用 `.standard`、过点用 `.passThrough`），
    /// 再叠加「禁左右塞」（E3 塞幅预算 `.vertical`：优先无横塞解——前置剪枝更快；确实无解才
    /// 兜底展示横塞解并标注，绝不因开关给出「无解」）与「仅基础走位」（吃库上限 1）。
    /// 另开启扰动容错分析（E5）：思路训练是教学页，每个解产出容错度供学员取舍。
    private func searchParams(for constraint: SolveConstraint) -> PositionPlaySolver.SearchParams {
        var params: PositionPlaySolver.SearchParams
        switch constraint {
        case .restRegion: params = .standard
        case .passThrough: params = .passThrough
        }
        if !allowSideSpin { params.maxSpinTier = .vertical }
        params.maxCushions = basicPositionOnly ? 1 : nil
        params.robustnessEnabled = true
        return params
    }

    // MARK: - Solution display

    /// 三档轨迹标注切换后重绘当前解（`BTTrajectoryDetailChip` 触发，条 12.5）。
    func redrawTrajectory() {
        defer { topDownContentRevision &+= 1 }
        guard !isPlaying, !isComputing, let sol = currentSolution else { return }
        drawTrajectory(sol.prediction, shot: sol.shot)
    }

    func nextSolution() {
        guard !solutions.isEmpty else { return }
        selectSolution(at: (currentIndex + 1) % solutions.count)
    }

    /// Selecting a catalog solution shares cycling's draft-reset contract.
    func selectSolution(at index: Int) {
        guard !isPlaying, !isComputing, solutions.indices.contains(index) else { return }
        adjustmentDraft = nil; adjustmentPreview = nil
        currentIndex = index
        commitTeachingCameraDecision(force: true, resolvedByUpdate: true)
        showSolution(at: index)
    }

    /// 微调当前解（K13 草稿层）：改打点/力度后经正向管线重算预测，写入 `adjustmentDraft`，
    /// **不**改写 `solutions[idx]`。再次微调以当前草稿为基底；`nextSolution` 弃草稿回显原解。
    func adjustCurrentSolution(velocity v: Double? = nil,
                               spinX sx: Double? = nil, spinY sy: Double? = nil) {
        guard !activitySuspended, !isPlaying, (!isComputing || isAdjustingSolution) else { return }
        guard solutions.indices.contains(currentIndex) else { return }
        let catalog = solutions[currentIndex]
        let base = adjustmentDraft ?? catalog
        var shot = base.shot
        shot.velocity = v ?? velocity
        shot.spinX = sx ?? spinX
        shot.spinY = sy ?? spinY
        velocity = shot.velocity
        spinX = shot.spinX
        spinY = shot.spinY
        let before = currentSnapshot()
        let y = surfaceY
        let idx = currentIndex
        let constraint = currentConstraint()
        let beyondCushion = catalog.beyondCushionBudget
        let beyondSpin = catalog.beyondSpinBudget
        let gen = solveGeneration
        isComputing = true
        isAdjustingSolution = true
        adjustmentIsValid = false
        // The displayed reference remains valid for this board and selected solution.

        adjustmentScheduler.submit(compute: {
            PositionPlayShotSolver.solve(before: before, shot: shot, surfaceY: y)
        }, receive: { [weak self] pred, isLatest in
                guard let self, self.solveGeneration == gen, !self.isPlaying else { return }
                guard self.solutions.indices.contains(idx), self.currentIndex == idx else { return }
                guard let pred, pred.hasFinalTableState else {
                    guard isLatest else { return }
                    self.isComputing = false
                    self.isAdjustingSolution = false
                    self.adjustmentPreview = nil
                    self.clearTrajectory()
                    self.scene.hideCueStick()
                    self.setStatus("当前参数无完整预测，请调整后重试", kind: .failure)
                    return
                }
                let assessment = constraint.map {
                    PositionPlaySolver.assess(prediction: pred, constraint: $0, surfaceY: y)
                }
                let drafted = PositionPlaySolution(
                    shot: shot, prediction: pred,
                    cushionCount: assessment?.cushionCount ?? pred.cueCushionCount,
                    potted: pred.simObjectPotted,
                    margin: assessment?.margin ?? 0,
                    summary: "微调 · " + ShotSpinLabel.text(spinX: shot.spinX, spinY: shot.spinY)
                        + String(format: " · %.1f m/s", shot.velocity),
                    satisfiesConstraint: assessment?.satisfied == true && !catalog.isBankFallback,
                    beyondCushionBudget: beyondCushion,
                    difficultyScore: DifficultyModel.score(
                        spinX: shot.spinX, spinY: shot.spinY, velocity: shot.velocity,
                        cutAngleDeg: pred.cutAngleDeg),
                    difficultyTier: DifficultyModel.tier(spinX: shot.spinX, spinY: shot.spinY),
                    beyondSpinBudget: beyondSpin, isBankFallback: catalog.isBankFallback
                )
                self.adjustmentPreview = drafted
                #if DEBUG
                self.adjustmentDeliveriesForTesting += 1
                #endif
                guard isLatest else {
                    self.drawTrajectory(pred, shot: shot)
                    if let cue = self.scene.cueBallNode, !cue.isHidden {
                        self.scene.updateCueStick(cueBallPosition: CueStroke.strikePosition(cue: cue.position,
                            aim: pred.cueStrikeDirection, spinX: shot.spinX, spinY: shot.spinY),
                            aimDirection: pred.cueStrikeDirection, updatesCamera: false)
                    }
                    self.topDownContentRevision &+= 1
                    return
                }
                self.isComputing = false
                self.isAdjustingSolution = false
                self.adjustmentIsValid = true
                self.adjustmentDraft = drafted
                self.presentDisplayedSolution(drafted)
        })
    }

    /// Present a catalog solution at `index`, clearing any fine-tune draft.
    private func showSolution(at index: Int) {
        guard solutions.indices.contains(index) else { return }
        adjustmentDraft = nil; adjustmentPreview = nil
        adjustmentIsValid = true
        presentDisplayedSolution(solutions[index])
    }

    /// Apply velocity/spin/trajectory/aim from a solution (catalog or draft) without clearing draft.
    @discardableResult
    func acceptCompletePrediction(_ prediction: ShotPrediction) -> Bool {
        guard prediction.hasFinalTableState else {
            clearTrajectory()
            scene.hideCueStick()
            lastAimDirection = nil
            setStatus("本次模拟未完成，请调整击球参数后重试", kind: .failure)
            return false
        }
        return true
    }

    private func presentDisplayedSolution(_ sol: PositionPlaySolution) {
        adjustmentIsValid = sol.prediction.hasFinalTableState
        guard acceptCompletePrediction(sol.prediction) else { return }
        velocity = sol.shot.velocity
        spinX = sol.shot.spinX
        spinY = sol.shot.spinY
        setStatus(solutionStatus(sol), kind: .solution)
        drawTrajectory(sol.prediction, shot: sol.shot)
        updateCueStickAiming(sol.prediction)
        renderConstraint()
        refreshOverlays()
    }

    private func solutionStatus(_ sol: PositionPlaySolution) -> String {
        TeachingSolutionSummary.text(sol, index: currentIndex, count: solutions.count)
    }

    // MARK: - Trajectory + constraint rendering

    private func drawTrajectory(_ p: ShotPrediction, shot: PlannedShot) {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        clearTrajectory()
        guard p.feasible else { scene.hideCueStick(); return }
        // 全量口径（C3 / D2）：与 Composer/PlanThree 同 options。
        TrajectoryRenderer.draw(
            prediction: p,
            options: .positionPlay,
            context: .init(
                prediction: p,
                targetKey: shot.targetKey,
                pocket: shot.pocket,
                surfaceY: surfaceY,
                showGhost: true,
                showLines: showsShotAssists
            ),
            scene: scene,
            into: &trajectoryNodes
        )
    }

    private func clearTrajectory() {
        scene.clearResultNodes(nodes: &trajectoryNodes)
        scene.hideAllVisualization()
    }

    /// 点击球库中「已在桌上」的球时，对应桌上球做一次放大→恢复脉冲提示位置（#5a）。
    func pulseTableBall(_ key: String) {
        guard !isPlaying, let node = scene.allBallNodes[key], !node.isHidden else { return }
        TableBallPulse.pulse(node)
    }

    /// 落区 / 过点叠加（青色，与轨迹区分）。
    private func renderConstraint() {
        defer { topDownContentRevision &+= 1 }
        clearConstraintNodes()
        let color = BTScenePalette.constraintCyan
        let y = surfaceY + 0.002
        switch draft {
        case .region(let region):
            switch region {
            case let .circle(center, radius):
                let c = AngleSceneCalculator.normalizedToScene(
                    point: CGPoint(x: center.x, y: center.y), surfaceY: y)
                SceneStroke.strokeCircle(center: c, radius: Float(radius) * SolveRegion.sceneScale,
                                         color: color, scene: scene, into: &constraintNodes)
            case let .rect(center, hw, hh):
                let c = AngleSceneCalculator.normalizedToScene(
                    point: CGPoint(x: center.x, y: center.y), surfaceY: y)
                let dx = Float(hw) * SolveRegion.sceneScale
                let dz = Float(hh) * SolveRegion.sceneScale
                SceneStroke.strokeRect(center: c, halfX: dx, halfZ: dz, color: color,
                                       scene: scene, into: &constraintNodes)
            case let .point(center, tol):
                // 落区 draft 一般不携带 .point（落点走 .restPoint 草稿），此处兜底渲染容差环。
                let c = AngleSceneCalculator.normalizedToScene(
                    point: CGPoint(x: center.x, y: center.y), surfaceY: y)
                SceneStroke.strokeCircle(center: c, radius: Float(tol) * SolveRegion.sceneScale,
                                         color: color, scene: scene, into: &constraintNodes)
            case .sector, .sampled:
                // 扇形仅打三页默认落区，由页内独立路径渲染；思路训练 draft 不进 sector。
                break
            }
        case .passPoint(let pt):
            let c = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: pt.x, y: pt.y), surfaceY: y)
            SceneStroke.strokeCircle(center: c, radius: AngleSceneCalculator.ballRadius,
                                     color: color, scene: scene, into: &constraintNodes)
            // 十字标记。
            let r = AngleSceneCalculator.ballRadius * 1.6
            constraintNodes.append(scene.addLine(from: SCNVector3(c.x - r, c.y, c.z),
                                                  to: SCNVector3(c.x + r, c.y, c.z), color: color,
                                                  radius: SceneStroke.lineRadius, placement: .table))
            constraintNodes.append(scene.addLine(from: SCNVector3(c.x, c.y, c.z - r),
                                                  to: SCNVector3(c.x, c.y, c.z + r), color: color,
                                                  radius: SceneStroke.lineRadius, placement: .table))
        case .restPoint(let pt):
            // 落点：琥珀色十字（目标点）+ 容差环（命中半径），与青色落区/过点区分。
            let amber = UIColor(red: 1.0, green: 0.78, blue: 0.28, alpha: 0.95)
            let c = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: pt.x, y: pt.y), surfaceY: y)
            SceneStroke.strokeCircle(center: c, radius: Float(pointTolerance) * SolveRegion.sceneScale,
                                     color: amber, scene: scene, into: &constraintNodes)
            let r = AngleSceneCalculator.ballRadius * 1.4
            constraintNodes.append(scene.addLine(from: SCNVector3(c.x - r, c.y, c.z),
                                                  to: SCNVector3(c.x + r, c.y, c.z), color: amber, radius: 0.0024, placement: .table))
            constraintNodes.append(scene.addLine(from: SCNVector3(c.x, c.y, c.z - r),
                                                  to: SCNVector3(c.x, c.y, c.z + r), color: amber, radius: 0.0024, placement: .table))
        case nil:
            break
        }
    }

    private func clearConstraintNodes() {
        scene.clearResultNodes(nodes: &constraintNodes)
    }

    // MARK: - Selection feedback + instant geometry preview

    /// 选中反馈（线语言 v2，条 12.3：弃选中环——假想球圈 + 进球线已明确标示选中目标球）：
    /// 无解时叠加几何预览（假想球 + 瞄准线 + 进球线，纯几何即时绘制，不跑物理），
    /// 让「点球选目标 / 点袋选袋」立刻可见，无需先求解。
    private func refreshOverlays() {
        defer { topDownContentRevision &+= 1; refreshObservationCameraContext() }
        scene.clearResultNodes(nodes: &selectionNodes)
        let awaitingPocket = !isPlaying && !isBreakMode && selectedPocketIndex < 0
        scene.setSelectionAimLine(toward: awaitingPocket && showsShotAssists ? selectionAimPoint : nil)
        guard !isPlaying, showsShotAssists else { return }
        let showingSolution = currentSolution != nil && (!isComputing || isAdjustingSolution)
        guard selectedPocketIndex >= 0, let tkey = selectedTargetKey,
              let tn = scene.allBallNodes[tkey], !tn.isHidden else {
            if !showingSolution {
                scene.ghostBallNode?.isHidden = true
                scene.hideContactDot()
            }
            return
        }

        // 已有解时由轨迹叠加负责渲染。
        guard !showingSolution,
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else { return }
        let pockets = AngleSceneCalculator.pocketPositions(surfaceY: surfaceY)
        let aim = AngleSceneCalculator.effectivePocketAimPoint(
            targetBall: tn.position, pocketIndex: selectedPocketIndex, surfaceY: surfaceY)
        let ghost = AngleSceneCalculator.ghostBallPosition(
            targetBall: tn.position, pocket: aim, ballRadius: AngleSceneCalculator.ballRadius)
        // 瞄准线（母球→假想球，淡白实线）+ 进球线（目标球→袋口，随球色虚线）。
        selectionNodes.append(scene.addLine(from: cue.position, to: ghost,
                                            color: UIColor.white.withAlphaComponent(0.45),
                                            radius: scene.trajectoryWidths.mainRadius, placement: .table))
        scene.addDashedPolyline([tn.position, pockets[selectedPocketIndex]],
                                color: TrajectoryStyle.potColor(for: tkey, alpha: 0.55),
                                radius: scene.trajectoryWidths.mainRadius, placement: .table, into: &selectionNodes)
        // Selection geometry is not a predicted collision. Only a current solve owns the ghost.
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()
    }

    // MARK: - Cue stick aiming aid

    private func updateCueStickAiming(_ p: ShotPrediction) {
        guard !isPlaying, p.feasible,
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else {
            scene.hideCueStick(); lastAimDirection = nil; return
        }
        let aim = p.cueStrikeDirection
        lastAimDirection = aim
        if let point = scene.correctedCueSpin(aim: aim, spinX: spinX, spinY: spinY) {
            adjustCurrentSolution(spinX: point.x, spinY: point.y)
            return
        }
        let strike = strikePosition(cue: cue.position)
        let updateCue = { self.scene.updateCueStick(cueBallPosition: strike, aimDirection: aim) }
        presentTeachingCameraDecision(update: updateCue)
    }

    func teachingTopDownDidEnd(contentChanged: Bool) {
        if let solution = currentSolution, !isComputing, !isPlaying {
            updateCueStickAiming(solution.prediction)
        } else if teachingCameraDecisionEnabled && solutions.isEmpty && !isComputing {
            scheduleAutomaticSolve()
        }
    }


    private func strikePosition(cue: SCNVector3) -> SCNVector3 {
        guard let aim = lastAimDirection else { return cue }
        return CueStroke.strikePosition(cue: cue, aim: aim, spinX: spinX, spinY: spinY)
    }



    // MARK: - Strike (运杆 + 回放，复用编排台模型)

    func play() {
        boardMemory.save()
        guard canStrike, let sol = currentSolution,
              let recorder = sol.prediction.recorder,
              let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden
        else { return }
        let aim = sol.prediction.cueStrikeDirection
        guard scene.permitsCueStrike(aim:aim,spinX:spinX,spinY:spinY) else {
            setStatus(CueStrikeAccess.unavailableMessage, kind: .failure)
            return
        }


        // 记录上一杆上下文（条 21.3 + G17）：击打前完整求解快照 + 本页选择模型，供上一杆完整恢复/回放。
        lastShotContext = makeUndoContext(shot: sol.shot, prediction: sol.prediction)
        canUndoShot = false
        canPlayback = false

        playbackGeneration += 1
        isPlaying = true
        setStatus("运杆…", kind: .busy)
        clearConstraintNodes()
        let strikePos = strikePosition(cue: cueNode.position)
        let clearancePlayback = TrajectoryPlayback(
            recorder: recorder, surfaceY: surfaceY + AngleSceneCalculator.ballRadius
        )
        scene.runCueStroke(
            strikePosition: strikePos, aim: aim, velocity: Float(sol.shot.velocity),
            switchesPlayerCameraOnContact: false,
            clearanceProbe: { clearancePlayback.allBallCentersByName(at: Float($0)) }
        ) { [weak self, generation = playbackGeneration] in
            guard let self, self.playbackGeneration == generation else { return }
            self.beginTeachingRollingCamera(aim: aim, replaying: false,
                automaticPlan: sol.prediction.ordinaryShotCameraPlan,
                waitsForSettlement: (sol.prediction.ordinaryShotCameraPlan?.time ?? -.infinity) >= sol.prediction.duration)
            self.launchBalls(sol: sol, recorder: recorder)
        }
    }

    /// 上一杆（条 21.3 + G17）：回到上次击打前的**完整状态**——球形、目标球/袋口、约束、
    /// 已求出的解（缓存回填，无需重画重求解）、打点/力度/瞄准，均逐字段还原。
    func undoLastShot() {
        guard !temporaryTopDownActive, !isPlaying, canUndoShot, let ctx = lastShotContext else { return }
        restore(from: ctx)
        canUndoShot = false
        canPlayback = false
        lastShotContext = nil
        setStatus("已退回上一杆击打前", kind: .feedback)
    }

    /// 组装当前状态为「上一杆」完整上下文（击打前调用；`play()` 与单测共用同一处捕获逻辑）。
    func makeUndoContext(shot: PlannedShot, prediction: ShotPrediction) -> UndoContext {
        UndoContext(
            snapshot: SolveShotSnapshot(
                before: currentSnapshot(), shot: shot, prediction: prediction,
                solutions: solutions, currentIndex: currentIndex, draft: draft,
                velocity: velocity, spinX: spinX, spinY: spinY,
                allowSideSpin: allowSideSpin, basicPositionOnly: basicPositionOnly),
            selectedTargetKey: selectedTargetKey,
            selectedPocketIndex: selectedPocketIndex, selectionSource: selectionSource,
            perspectiveView: ShotReplayCamera.capture(in: scene),
            ballPoses: scene.captureBallPoses(), rails: scene.railInventory.snapshot())
    }

    /// 把击打前完整快照原样恢复到场景与状态（不重解）。
    func restore(from ctx: UndoContext) {
        playbackGeneration += 1
        teachingCameraDecision?.cancel()
        restoringCameraDecision = true
        defer { restoringCameraDecision = false; resetTeachingCameraDecision() }
        defer {
            if let view = ctx.perspectiveView { scene.restorePerspectiveView(view) }
        }
        let snap = ctx.snapshot
        // 清动画/叠加，摆回击打前球形。
        scene.hideAllBalls()
        clearTrajectory()
        clearConstraintNodes()
        scene.clearResultNodes(nodes: &selectionNodes)
        scene.hideCueStick()
        for (key, pt) in snap.before.onTable { place(key: key, normalized: pt) }
        scene.railInventory.restore(ctx.rails)
        scene.restoreBallPoses(ctx.ballPoses)
        refreshOnTableKeys()

        // 求解选项须先于 solutions 恢复：值不变时 didSet 不触发失效；即便用户在击打后改过开关，
        // 这里的失效也会被随后回填的 solutions 覆盖，故顺序保证正确。
        allowSideSpin = snap.allowSideSpin
        basicPositionOnly = snap.basicPositionOnly

        // 选择模型（目标球 + 袋口）。
        selectionSource = ctx.selectionSource
        selectedTargetKey = ctx.selectedTargetKey
        selectedPocketIndex = ctx.selectedPocketIndex
        updatePocketHighlights()

        // 约束草稿（保留落点/落区/过点的视觉与语义分叉）。
        draft = snap.draft
        hasConstraint = snap.draft != nil

        // 解回填（「解还在」，免重解）。catalog 原样回填；若击打用的是微调草稿则重建草稿层。
        solveGeneration += 1
        isComputing = false
        solutions = snap.solutions
        currentIndex = snap.currentIndex
        adjustmentDraft = nil; adjustmentPreview = nil

        if solutions.indices.contains(currentIndex) {
            let catalog = solutions[currentIndex]
            if Self.shotParamsDiffer(catalog.shot, snap.shot) {
                let assessment = currentConstraint().map {
                    PositionPlaySolver.assess(prediction: snap.prediction, constraint: $0, surfaceY: surfaceY)
                }
                adjustmentDraft = PositionPlaySolution(
                    shot: snap.shot, prediction: snap.prediction,
                    cushionCount: assessment?.cushionCount ?? snap.prediction.cueCushionCount,
                    potted: snap.prediction.simObjectPotted,
                    margin: assessment?.margin ?? 0,
                    summary: "微调 · " + ShotSpinLabel.text(spinX: snap.shot.spinX, spinY: snap.shot.spinY)
                        + String(format: " · %.1f m/s", snap.shot.velocity),
                    satisfiesConstraint: assessment?.satisfied == true && !catalog.isBankFallback,
                    beyondCushionBudget: catalog.beyondCushionBudget,
                    difficultyScore: DifficultyModel.score(
                        spinX: snap.shot.spinX, spinY: snap.shot.spinY, velocity: snap.shot.velocity,
                        cutAngleDeg: snap.prediction.cutAngleDeg),
                    difficultyTier: DifficultyModel.tier(spinX: snap.shot.spinX, spinY: snap.shot.spinY),
                    beyondSpinBudget: catalog.beyondSpinBudget, isBankFallback: catalog.isBankFallback
                )
                presentDisplayedSolution(adjustmentDraft!)
            } else {
                showSolution(at: currentIndex)
            }
        } else {
            velocity = snap.velocity
            spinX = snap.spinX
            spinY = snap.spinY
            renderConstraint()
            refreshOverlays()
        }
    }

    /// True when fine-tune params differ from the catalog shot (used to rehydrate draft on undo).
    private static func shotParamsDiffer(_ a: PlannedShot, _ b: PlannedShot) -> Bool {
        abs(a.velocity - b.velocity) > 1e-9
            || abs(a.spinX - b.spinX) > 1e-9
            || abs(a.spinY - b.spinY) > 1e-9
    }

    /// 回放上一杆击打过程（条 21.3）：退回击打前重播动画，播完回到击打后局面。
    func replayLastShot() {
        boardMemory.save()
        guard !temporaryTopDownActive, !isPlaying, canPlayback, let ctx = lastShotContext else { return }
        let snap = ctx.snapshot
        guard acceptCompletePrediction(snap.prediction),
              let recorder = snap.prediction.recorder, snap.prediction.duration > 0.05 else { return }
        let after = currentSnapshot()
        replayAfterBoard = after
        replayCamera.begin(in: scene)
        replayAfterRails = scene.railInventory.snapshot()
        replayAfterPoses = scene.captureBallPoses()   // 回放不改变桌面真相，姿态也原样带回
        playbackGeneration += 1
        isPlaying = true
        clearTrajectory()
        clearConstraintNodes()
        scene.clearResultNodes(nodes: &selectionNodes)
        scene.hideCueStick()
        setStatus("回放上一杆…", kind: .busy)

        scene.hideAllBalls()
        for (key, pt) in snap.before.onTable { place(key: key, normalized: pt) }
        scene.railInventory.restore(ctx.rails)
        scene.restoreBallPoses(ctx.ballPoses)   // 姿态回击打前，积分终态才与实打一致
        refreshOnTableKeys()

        guard let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden else {
            finishPlayback(after: after)
            return
        }
        let aim = snap.prediction.cueStrikeDirection
        replayCamera.showShot(ctx.perspectiveView, in: scene, aim: aim)
        let strikePos = CueStroke.strikePosition(cue: cueNode.position, aim: aim, spinX: snap.shot.spinX, spinY: snap.shot.spinY)
        let clearancePlayback = TrajectoryPlayback(
            recorder: recorder, surfaceY: surfaceY + AngleSceneCalculator.ballRadius
        )
        scene.runCueStroke(
            strikePosition: strikePos, aim: aim, velocity: Float(snap.shot.velocity),
            clearanceProbe: { clearancePlayback.allBallCentersByName(at: Float($0)) }
        ) { [weak self, generation = playbackGeneration] in
            guard self?.playbackGeneration == generation else { return }
            self?.runPlaybackAnimation(snapshot: snap, recorder: recorder, after: after)
        }
    }

    private func runPlaybackAnimation(
        snapshot ctx: SolveShotSnapshot,
        recorder: TrajectoryRecorder, after: BoardSnapshot
    ) {
        let yLevel = surfaceY + AngleSceneCalculator.ballRadius
        let playback = scene.shotPlayback(recorder: recorder, surfaceY: yLevel, prediction: ctx.prediction)
        let settle = playback.duration   // G15：播到引擎自然静止（不做感知截断）

        var cueAction: SCNAction?
        for key in onTableKeys {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            let name = PositionPlayShotSolver.predName(boardKey: key, shot: ctx.shot)
            let action = playback.action(for: node, ballName: name, speed: 1.0,
                                         removeOnPocket: false, maxSimTime: settle)
            if key == PositionPlayBall.cueKey { cueAction = action }
            else if let action { node.runAction(action) }
        }
        let tail: TimeInterval = ctx.prediction.pocketedBalls.isEmpty
            ? 0 : TrajectoryPlayback.pocketSettleDuration + 0.1
        if let cueAction, let cueNode = scene.allBallNodes[PositionPlayBall.cueKey] {
            cueNode.runAction(cueAction) { [weak self, generation = playbackGeneration] in
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: UInt64(tail * 1_000_000_000))
                    guard self?.playbackGeneration == generation else { return }
                    self?.finishPlayback(after: after)
                }
            }
            ShotAudioScheduler.shared.play(prediction: ctx.prediction)
        } else {
            finishPlayback(after: after)
        }
    }

    /// 回放收尾：清动画、恢复击打后局面（保留上一杆上下文，可反复回放/退回）。
    private func finishPlayback(after: BoardSnapshot) {
        guard replayAfterBoard != nil else { return }
        replayAfterBoard = nil
        ShotAudioScheduler.shared.cancel()
        for key in PositionPlayBall.allKeys {
            guard let node = scene.allBallNodes[key] else { continue }
            if node.parent == nil { scene.rootNode.addChildNode(node) }
            node.removeAllActions()
            node.opacity = 1
        }
        isPlaying = false
        scene.hideCueStick()
        let ctx = lastShotContext
        loadBoard(after)
        scene.railInventory.restore(replayAfterRails)
        scene.restoreBallPoses(replayAfterPoses)
        replayAfterPoses = [:]
        replayCamera.finish(in: scene)
        lastShotContext = ctx   // loadBoard 不动上下文，但显式保底
        canUndoShot = ctx != nil
        canPlayback = ctx != nil
        setStatus("回放结束 · 球停在击打后局面", kind: .feedback)
    }

    private func launchBalls(sol: PositionPlaySolution, recorder: TrajectoryRecorder) {
        setStatus("击球中…", kind: .busy)
        clearTrajectory()
        let playback = scene.shotPlayback(recorder: recorder,
            surfaceY: surfaceY + AngleSceneCalculator.ballRadius,
            prediction: sol.prediction, cancellableFrameWrites: true)
        activeOrdinaryPlayback = playback
        var actions: [(SCNNode, SCNAction)] = []
        for key in onTableKeys {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            let name = PositionPlayShotSolver.predName(boardKey: key, shot: sol.shot)
            if let action = playback.action(for: node, ballName: name, speed: 1.0,
                removeOnPocket: false, maxSimTime: playback.duration,
                onSimulationTimeApplied: scene.cameraRig?.ordinaryShotCameraTimeObserver(ballName: name)) {
                actions.append((node, action))
            }
        }
        guard !actions.isEmpty else { finishStrike(sol: sol); return }
        var remaining = actions.count
        let didFinishBall: @MainActor @Sendable () -> Void = { [weak self, generation = playbackGeneration] in
            guard let self, self.playbackGeneration == generation, self.isPlaying else { return }
            remaining -= 1
            if remaining == 0 { self.finishStrike(sol: sol) }
        }
        for (node, action) in actions {
            node.runAction(action) {
                Task { @MainActor in didFinishBall() }
            }
        }
        // Start audio after every actual ball action is attached.
        ShotAudioScheduler.shared.play(prediction: sol.prediction)
    }

    /// 回放结束：**不复原**——球停在回放终点（用户拍板，真实击球语义）。进袋球移除、母球 scratch
    /// 则隐藏；本杆的解与约束叠加随布局失效，回到「可继续摆球/画约束再求解」态。
    private func finishStrike(sol: PositionPlaySolution) {
        let cameraSettlement = scene.cameraRig?.takeOrdinaryShotCameraSettlement()
        defer { scene.cameraRig?.completeOrdinaryShotCameraSettlement(cameraSettlement) }
        activeOrdinaryPlayback?.cancelFrameWrites()
        activeOrdinaryPlayback = nil
        scene.railInventory.finishPlayback()
        ShotAudioScheduler.shared.cancel()
        for key in onTableKeys {
            scene.allBallNodes[key]?.removeAllActions()
        }
        // 进袋球（含母球 scratch）离场。
        let potted = Set(sol.prediction.pocketedBalls.map { boardKey(forPredName: $0, shot: sol.shot) })
        for key in potted { scene.hideBall(key: key) }
        if sol.prediction.cuePocketed { scene.hideBall(key: PositionPlayBall.cueKey) }

        isPlaying = false
        refreshOnTableKeys()
        let scratched = scene.cueBallNode?.isHidden != false
        if scratched {
            place(key: PositionPlayBall.cueKey, normalized: freeNormalizedSlot(), cuePose: .reseat)
            refreshOnTableKeys()
        }
        let previousTarget = selectedTargetKey
        if !automaticRecommendationEnabled || selectedTargetKey.map({ !onTableKeys.contains($0) }) == true { selectedTargetKey = nil }
        if selectedTargetKey == nil { autoSelectTarget() } else { selectBestPocket() }

        // 本杆解/约束已对应旧布局，失效清空。
        solveGeneration += 1
        solutions = []
        currentIndex = 0
        draft = nil
        hasConstraint = false
        clearTrajectory()
        clearConstraintNodes()
        scene.hideCueStick()
        resetParamDisplay()
        refreshOverlays()
        let recommended = selectedTargetKey != nil && selectedTargetKey != previousTarget
        let canFrame = scene.cameraRig?.observesCloth != true
            || (automaticRecommendationEnabled && !scratched && selectedPocketIndex >= 0)
        settleTeachingCamera(frameRecommendedTarget: recommended && canFrame)

        canUndoShot = lastShotContext != nil
        canPlayback = lastShotContext?.snapshot.prediction.recorder != nil

        setStatus(scratched ? "母球进袋，已自动回台" : "", kind: .feedback)
    }

    // MARK: - Reset

    private func boardKey(forPredName name: String, shot: PlannedShot) -> String {
        if name == ShotInput.cueBallName { return PositionPlayBall.cueKey }
        if name == ShotInput.targetBallName { return shot.targetKey }
        return name
    }

    func clearTable() {
        guard !isPlaying else { return }
        scene.cameraRig?.resetClothForNewBoard()
        scene.hideAllBalls()
        place(key: PositionPlayBall.cueKey, normalized: CanvasPoint(x: 0.3, y: 0.3), cuePose: .reseat)
        selectedTargetKey = nil
        selectedPocketIndex = -1
        refreshOnTableKeys()
        clearConstraint()
        invalidateSolutions()
    }

    func resetAll() {
        guard !isPlaying else { return }
        scene.railInventory.clear()
        scene.hideAllBalls()
        clearConstraint()
        applyDefaultLayout()
        invalidateSolutions()
    }

    // MARK: - Hints

    private func toolHint() -> String {
        switch activeTool {
        case .region: return "在球桌上拖出\(regionShape.rawValue)可行落区"
        case .restPoint: return "在桌面上点按球桌标出母球期望停的落点（琥珀十字为目标，环为命中容差）"
        case .passPoint: return "在桌面上点按球桌标出母球需经过的 K 球点"
        }
    }

    private func needsSetupHint() -> String {
        if scene.allBallNodes[PositionPlayBall.cueKey]?.isHidden ?? true { return "请在桌面上把母球摆上桌" }
        if selectedTargetKey == nil { return "在桌面上点选一颗目标球" }
        if selectedPocketIndex < 0 { return "在桌面上点击袋口选择目标袋" }
        if currentConstraint() == nil { return toolHint() }
        return "条件已齐，自动求解走位"
    }

    // MARK: - Break flow（T-P18-47：内置开球，替代球形生成器页）

    /// 开球模式 runner。非 nil = 开球模式：约束/求解/摆球交互全部挂起。
    @Published private(set) var breakRunner: BreakFlowRunner? { didSet { updatePocketHighlights() } }
    var isBreakMode: Bool { breakRunner != nil }
    private var boardBeforeBreak: BoardSnapshot?
    private var perspectiveBeforeBreak: CameraRig.PerspectiveState?
    private var breakChangeForwarder: AnyCancellable?

    /// 进入开球模式：存当前桌面 → 清约束与解 → 摆架。
    func startBreakFlow(game: RackGame, seed: UInt64? = nil) {
        guard !isPlaying, !isComputing, breakRunner == nil else { return }
        boardBeforeBreak = currentSnapshot()
        perspectiveBeforeBreak = scene.capturePerspectiveView()
        clearConstraintNodes()
        clearTrajectory()
        scene.clearResultNodes(nodes: &selectionNodes)
        scene.hideAllVisualization()   // 假想球等持久可视化节点不在 selectionNodes 内
        scene.hideCueStick()
        let runner = BreakFlowRunner(scene: scene, game: game, seed: seed)
        runner.onInventoryChanged = { [weak self] in self?.refreshOnTableKeys() }
        runner.onBeforeShot = { [weak self] in self?.boardMemory.save() }
        runner.showsAimAssist = showsShotAssists
        // Deliver the settled layout directly, matching composer and PlanThree.
        runner.autoDeliverOnSettle = true
        breakChangeForwarder = runner.objectWillChange
            .sink { [weak self] _ in self?.objectWillChange.send() }
        runner.onSettled = { [weak self] _ in
            guard let self else { return }
            self.teardownBreakFlow()
            self.prepareForPlanning()
        }
        breakRunner = runner
        runner.rackUp()
        if cameraMode == .perspective3D { requestPlayerView(.thirdPerson) }
    }

    /// Settings commit the selected gameplay directly to the table.
    func selectBreakGame(_ game: RackGame) {
        guard !isPlaying, !isComputing, breakRunner?.isBusy != true else { return }
        if let runner = breakRunner {
            runner.selectGame(game)
        } else {
            startBreakFlow(game: game)
        }
    }

    /// 取消开球模式并恢复进场前桌面。
    func cancelBreakFlow() {
        guard let runner = breakRunner else { return }
        runner.cancel()
        let restore = boardBeforeBreak
        let perspective = perspectiveBeforeBreak
        teardownBreakFlow()
        if let restore {
            scene.hideAllBalls()
            for (key, point) in restore.onTable { place(key: key, normalized: point) }
            refreshOnTableKeys()
            renderConstraint()
            refreshOverlays()
            if let solution = currentSolution { presentDisplayedSolution(solution) }
            if let perspective { scene.restorePerspectiveView(perspective) }
        }
        scene.railInventory.restore(runner.railsBeforeBreak)
    }

    private func teardownBreakFlow() {
        breakRunner = nil
        breakChangeForwarder = nil
        boardBeforeBreak = nil
        perspectiveBeforeBreak = nil
    }
}


extension SiluTrainerViewModel {
    struct SavedBoard: Codable {
        let board: BoardSnapshot
        let target: String?
        let pocket: Int
        let draft: SolveConstraintDraft?
        let tool: Tool
        let shape: RegionShape
        let passVMin, tolerance: Double
        let allowSideSpin, basicOnly: Bool
        let input: SavedSolveInput?
        let preparedBreak: BreakFlowRunner.SavedInput?
        var selectionSource: AimSelectionSource?
    }
    var savedBoard: SavedBoard? {
        guard !isPlaying, !isDragging, !isDrawingConstraint,
              breakRunner?.isBusy != true, breakRunner?.isMemoryDragging != true else { return nil }
        let input = pendingMemoryInput ?? (solutions.indices.contains(currentIndex) ? currentSolution.map {
            var requested = $0.shot
            requested.velocity = velocity; requested.spinX = spinX; requested.spinY = spinY
            return SavedSolveInput(catalog: solutions[currentIndex].shot, adjusted: requested)
        } : nil)
        return .init(board: boardBeforeBreak ?? currentSnapshot(), target: selectedTargetKey, pocket: selectedPocketIndex,
            draft: draft, tool: activeTool, shape: regionShape, passVMin: passVMin, tolerance: pointTolerance,
            allowSideSpin: allowSideSpin, basicOnly: basicPositionOnly, input: input, preparedBreak: breakRunner?.savedInput,
            selectionSource: selectionSource)
    }
    func restoreSavedBoard(_ value: SavedBoard) throws {
        teachingCameraDecision?.cancel()
        restoringCameraDecision = true
        defer { restoringCameraDecision = false; resetTeachingCameraDecision() }
        try BoardMemoryValidation.check(value.board)
        try BoardMemoryValidation.check(value.draft)
        try BoardMemoryValidation.check(value.input)
        try value.preparedBreak?.validate()
        guard value.passVMin.isFinite, value.passVMin >= 0, value.tolerance.isFinite, value.tolerance > 0 else { throw CocoaError(.coderReadCorrupt) }
        guard (-1..<6).contains(value.pocket), value.target.map({ value.board.onTable[$0] != nil && !PositionPlayBall.isCue($0) }) ?? true else { throw CocoaError(.coderReadCorrupt) }
        stopForDismissal(); cancelBreakFlow()
        resumeSolve = false; resumeAdjustment = false
        pendingMemoryInput = nil
        lastShotContext = nil; canUndoShot = false; canPlayback = false
        scene.hideAllBalls(); scene.railInventory.clear()
        for (key, point) in value.board.onTable { place(key: key, normalized: point) }
        refreshOnTableKeys()
        allowSideSpin = value.allowSideSpin; basicPositionOnly = value.basicOnly
        selectionSource = value.selectionSource ?? .manualPair
        selectedTargetKey = automaticRecommendationEnabled || selectionSource != .automatic ? value.target : nil
        selectedPocketIndex = automaticRecommendationEnabled || selectionSource == .manualPair ? value.pocket : -1
        draft = value.draft; hasConstraint = value.draft != nil
        activeTool = value.tool; regionShape = value.shape
        passVMin = value.passVMin; pointTolerance = value.tolerance
        invalidateSolutions(automatically: false)
        pendingMemoryInput = value.input
        renderConstraint(); refreshOverlays()
        activitySuspended = false
        if let input = value.preparedBreak {
            startBreakFlow(game: BreakFlowRunner.game(forBallCount: input.count), seed: input.seed)
            breakRunner?.restoreInput(input)
        } else { scheduleAutomaticSolve() }
    }
    private func applyRememberedInput() {
        guard let input = pendingMemoryInput else { return }
        pendingMemoryInput = nil
        guard let index = solutions.firstIndex(where: { input.matches($0.shot) }) else {
            setStatus("球形已恢复，原微调路线已失效，请选择当前解", kind: .feedback)
            return
        }
        // Restoring persisted input is not a new user selection.
        currentIndex = index
        showSolution(at: index)
        if !input.matches(input.adjusted) {
            adjustCurrentSolution(velocity: input.adjusted.velocity, spinX: input.adjusted.spinX, spinY: input.adjusted.spinY)
        }
    }
    func resetRememberedBoard() {
        teachingCameraDecision?.cancel()
        restoringCameraDecision = true
        defer { restoringCameraDecision = false; resetTeachingCameraDecision() }
        stopForDismissal(); cancelBreakFlow()
        resumeSolve = false; resumeAdjustment = false; pendingMemoryInput = nil
        lastShotContext = nil; canUndoShot = false; canPlayback = false
        allowSideSpin = true; basicPositionOnly = false
        passVMin = 0.3; pointTolerance = 0.02; regionShape = .rect
        activeTool = .region
        activitySuspended = false
        resetAll()
    }
}
