import Foundation
import SwiftUI
import SceneKit

/// 驱动「翻袋」页：2D 顶视图，母球与目标球均可自由摆放，用户再选定要翻进的袋口。
/// 求解走真实物理引擎反解（W3，`ShotPredictor.predictBankAll` 四层管线）：解 = 引擎全保真
/// `ShotPrediction`，按「好打优先」（难度 + 扰动容错，`BankKickDifficulty`）排序，配 LRU 解缓存。
@MainActor
final class BankShotViewModel: ObservableObject, BoardMemoryHosting {
    let teachingCameraDecision: TeachingCameraDecisionState? = TeachingCameraDecisionState()
    var teachingCameraDecisionInput: TeachingCameraDecisionInput? {
        .init(scene: scene, choices: [selectedTargetKey ?? "", String(selectedPocket),
                                     selectedCushions.map(String.init) ?? "all", mode == .free ? "free" : "solve"])
    }
    var teachingCameraDecisionEnabled: Bool { !activitySuspended && !isPlaying }
    var teachingCameraDecisionReady: Bool {
        scene.cueBallNode?.isHidden == false && targetNode?.isHidden == false && (0..<6).contains(selectedPocket)
    }
    var teachingCameraDecisionResolvedAim: SCNVector3? {
        scene.cueStick?.rootNode.isHidden == false ? observationAim : nil
    }
    let boardMemory = BoardMemory(page: "bank")
    private var pendingMemoryInput: SavedCushionBoard?

    @Published var cameraTransitionBusy = false
    @Published var temporaryTopDownActive = false
    @Published var topDownContentRevision = 0
    @Published var topDownSelectionChanged = false
    @Published var hides3DShotAssists = false {
        didSet { if oldValue != hides3DShotAssists { refreshShotAssistVisibility() } }
    }
    @Published var cameraMode: AngleTrainingScene.CameraMode = .topDown2DRotated {
        didSet { if oldValue != cameraMode { refreshShotAssistVisibility() } }
    }
    func refreshShotAssistVisibility() {
        guard !isPlaying else { return }
        if mode == .free { refreshFreeAim() }
        else if (!isSolving || isAdjustingSolution), let solution = isAdjustingSolution ? (adjustmentPreview ?? currentSolution) : currentSolution { drawSolution(solution) }
        else { clearPath() }
    }
    private func finishGuideRefresh() {
        if cameraMode == .perspective3D && hides3DShotAssists {
            (pathNodes + freeAimNodes + freePreviewNodes).forEach { $0.isHidden = true }
        }
        topDownContentRevision &+= 1
        refreshObservationCameraContext()
    }
    func suspendTeachingActivity() { stopForDismissal() }
    func stopForDismissal() {
        guard !activitySuspended else { return }
        retirePlaybackFrames()
        activitySuspended = true
        teachingCameraDecision?.cancel()
        resumeAdjustment = isAdjustingSolution
        resumeSolve = isSolving && !isAdjustingSolution
        cancelSolve()
        playbackFinishTask?.cancel()
        adjustGeneration += 1
        cancelTemporaryTopDown()
        scene.rootNode.removeAllActions()
        scene.allBallNodes.values.forEach { $0.removeAllActions() }
        if isPlaying { ShotAudioScheduler.shared.cancel() }
        scene.hideCueStick()
        scene.railInventory.cancelPlayback()
        closeupGate.reset()
        isSolving = false
        isDragging = false
        if replayCamera.isActive { finishReplay() }
        else if isPlaying {
            if mode == .free, let before = interruptedFreeBoard { applyBoard(before); scene.railInventory.restore(interruptedFreeRails) }
            else if !strikeSnapshot.isEmpty { applyBoard(strikeSnapshot); scene.railInventory.restore(strikeRails) }
        }
        isPlaying = false
        freePreviewPrediction = nil
        displayedFreePrediction = nil
        scene.setFreeAimPreviewLine(nil)
        freePreviewKey = nil
        scene.clearResultNodes(nodes: &freePreviewNodes)
    }
    var observationPocket: Int? { selectedPocket }
    var observationAim: SCNVector3? {
        if mode == .free { return freeAimDir }
        return canStrike ? currentSolution?.prediction.cueStrikeDirection : nil
    }

    // MARK: - Published state

    @Published private(set) var selectedTargetKey: String? = "_8"

    /// Current target identity travels with every board restoration.
    struct BoardSnapshot {
        var targetKey: String = "_8"
        var poses: [String: BallRestState] = [:]
        var isEmpty: Bool { poses.isEmpty }
    }

    /// 当前选定的袋口（与 `AngleSceneCalculator.pocketPositions` 索引一致）。
    @Published private(set) var selectedPocket: Int = 0
    /// nil = 自动（好打优先全库数）；否则为用户指定库数。
    @Published private(set) var selectedCushions: Int? = nil
    @Published private(set) var solutionCount: Int = 0
    @Published private(set) var currentIndex: Int = 0
    @Published private(set) var currentCushions: Int = 0
    @Published private(set) var currentRailText: String = ""
    @Published private(set) var currentCutAngle: Int = 0
    /// 难度档（易/中/难，`BankKickDifficulty` 档位）。
    @Published private(set) var currentDifficultyTier: BankKickDifficultyTier = .easy
    /// 扰动容错（E5 同款「容错 N%」；nil = 该解未测出容错）。
    @Published private(set) var currentRobustnessPercent: Int? = nil
    @Published private(set) var hasSolution: Bool = false
    /// 拖动中：只清线不重算（松手后自动求解），pill 隐藏。
    @Published private(set) var isDragging: Bool = false
    /// 击打演示 / 自由击球回放中（W5/W6）：拖球/chips/力度柱/球库锁定。
    @Published private(set) var isPlaying: Bool = false {
        didSet { updateTeachingStrokeCamera(locked: isPlaying) }
    }
    @Published private(set) var simulationNotice: String?

    // MARK: - Mode（W6：求解 / 自由，方案 §1.1）

    @Published private(set) var mode: BankKickPageMode = .solve
    /// 打点（接触点偏移/R）：spinX +左/−右、spinY +高/−低。
    /// 自由模式：sheet 写入后刷新瞄准；求解模式：由 `adjustCurrentSolution` / `presentDisplayedSolution` 写入。
    @Published var spinX: Double = 0 { didSet { if mode == .free, !correctingCueSpin { refreshFreeAim() } } }
    @Published var spinY: Double = 0 { didSet { if mode == .free, !correctingCueSpin { refreshFreeAim() } } }
    /// 自由模式首碰预览（纯几何，`AngleSceneCalculator.freeAimFirstContact`）；
    /// nil = 空杆（当前方向碰不到球）。
    @Published private(set) var freeAimContact: AngleSceneCalculator.FreeAimContact?
    /// v23 W3：近区 ∧ 正在改瞄准时非 nil → 显示瞄准特写（自由模式）。
    @Published private(set) var closeupSnapshot: AimCloseupSnapshot?
    /// 自由模式「上一杆 / 回放」可用性。
    @Published private(set) var canUndoShot = false
    @Published private(set) var canPlaybackShot = false
    /// 求解模式「上一杆 / 回放」可用性（G17，条 17.5）。
    @Published private(set) var canUndoSolve = false
    @Published private(set) var canReplaySolve = false

    /// 自由模式瞄准方向（场景 XZ 单位向量）。
    private var freeAimDir: SCNVector3?
    private var freeAimNodes: [SCNNode] = []
    /// 选中解暗虚线参考（自由模式 hint token，照着练）。
    private var referenceNodes: [SCNNode] = []
    /// 最近求解快照（方案 §4.1）：每次求解成功存球位 + 袋口，供「恢复球形」。
    private var lastSolveSnapshot: (board: BoardSnapshot, pocket: Int)?
    /// 上一杆（自由击球）：击打前球形 + 引擎预测（供上一杆 / 回放）。
    private var lastShot: (before: BoardSnapshot, prediction: ShotPrediction, perspectiveView: CameraRig.PerspectiveState?)?
    /// Free simulation uses the actual ball key, including after a target change.
    private var freeTargetName: String { selectedTargetKey ?? "_8" }

    /// 求解模式「上一杆」完整上下文（G17，条 17.5）：击打（演示）前的**完整求解状态**——
    /// 球形 + 袋口 + 库数 + 已求出的全部解（缓存回填，免重解）+ 当前解档位 + 力度。页面特有
    /// 选择模型（袋口/库数/解索引）随本上下文携带。翻袋/反射引擎解为 `BankEngineSolution`
    /// （非 PositionPlay 的 `PositionPlaySolution`），与共享 `SolveShotSnapshot` 类型不兼容，
    /// 故按方案「用 VM 层已有 solutions 即可」以本页原生类型承载（如实说明选址取舍）。
    struct SolveUndoContext {
        var perspectiveView: CameraRig.PerspectiveState? = nil
        var rails = PocketRailSnapshot()
        var board: BoardSnapshot
        var pocket: Int
        var cushions: Int?
        var solutions: [BankEngineSolution]
        var currentIndex: Int
        /// Catalog 全量反解时的力度（恢复 catalog 展示用）。
        var catalogPower: Double
        /// K11：击打时展示/演示用的力度与塞（可能是草稿）。
        var struckPower: Double
        var struckSpinX: Double
        var struckSpinY: Double
        var struckPrediction: ShotPrediction
        var attemptedSolve = true
        var struckSolution: BankEngineSolution? = nil
    }
    private var lastSolveUndo: SolveUndoContext?
    /// 恢复期抑制 `reflectionPower.didSet` 触发重求解（「上一杆」= 免重解，G17）。
    private var isRestoringSolve = false
    /// 展示 catalog/草稿时写入力度/塞，禁止误触发全量重解。
    private var isPresentingSolution = false
    /// 最近一次 `applySolutions` 时的反解力度（catalog 真源，微调不改写）。
    private var catalogSolvePower: Double = Double(CushionReflectionSettings.power)

    // MARK: - Adjustment draft (K11 / X5 — transplant of X6 K13 semantics)
    //
    // Contract (same state machine as SiluTrainerViewModel):
    // - `solutions` / `displayed` catalog immutable after solve; fine-tune never mutates them.
    // - `adjustmentDraft` = forward-repredicted display/strike candidate for `currentIndex`.
    // - `currentSolution` = draft ?? displayed[currentIndex]
    // Transitions: adjust → Drafted; nextSolution / show catalog / recompute → Clean (draft discarded).

    private var adjustmentDraft: BankEngineSolution?
    /// Fine-tune re-predict generation (discard stale async results).
    private let adjustmentScheduler = LatestPredictionScheduler<ShotPrediction>()
    private let solutionAdjustmentScheduler = LatestPredictionScheduler<BankEngineSolution>()
    private var adjustmentIsValid = true
    @Published private(set) var isAdjustingSolution = false
    private var adjustGeneration = 0 {
        didSet { adjustmentScheduler.invalidate(); solutionAdjustmentScheduler.invalidate(); isAdjustingSolution = false }
    }

    var canRestoreSnapshot: Bool { lastSolveSnapshot != nil }
    var canFreeStrike: Bool {
        mode == .free && !isPlaying && freeAimDir != nil && freePreviewPrediction != nil && !activitySuspended
            && !(scene.cueBallNode?.isHidden ?? true)
    }

    /// 力度（m/s）：无解时 = 全量反解输入；有解时由 Chrome 走 `adjustCurrentSolution` 草稿微调。
    /// 直接赋值（摆球后首解 / 恢复）仍触发去抖重解。
    @Published var reflectionPower: Double = Double(CushionReflectionSettings.power) {
        didSet {
            CushionReflectionSettings.power = Float(reflectionPower)
            if isRestoringSolve || isPresentingSolution { return }
            if mode == .solve { invalidateSolve() } else { refreshFreeAim() }
        }
    }

    let cushionOptions = [1, 2, 3]


    // MARK: - Obstacles（W4 球库带：拖入 = 真实碰撞体，方案 §4.3）

    /// Every numbered ball may be placed; the current target cannot be duplicated.
    static let paletteKeys: [String] = PositionPlayBall.objectKeys

    /// 在桌障碍球（名序稳定，供求解装配与球库变暗）。
    @Published private(set) var onTableObstacleKeys: [String] = []

    // MARK: - Scene

    let scene = AngleTrainingScene(trajectoryWidths: .interactiveTable)
    private var pathNodes: [SCNNode] = []
    private var pocketMarkers: [SCNNode] = []

    private var solutions: [BankEngineSolution] = []
    private var displayed: [BankEngineSolution] = []
    /// 引擎反解后台求解任务（并行全枚举较重，需离开主线程并去抖）。
    private var solveTask: Task<Void, Never>?
    private var automaticSolveTask: Task<Void, Never>?
    private(set) var solveCancellation: PredictionCancellation?
    private func cancelSolve() {
        automaticSolveTask?.cancel()
        automaticSolveTask = nil
        solveCancellation?.cancel()
        solveTask?.cancel()
    }

    /// 正在后台求解（供 UI 显示加载态）。
    @Published private(set) var isSolving = false
    @Published private(set) var isAimTableDragging = false
    @Published private(set) var hasAttemptedSolve = false

    var canSolve: Bool {
        !activitySuspended && !temporaryTopDownActive && !cameraTransitionBusy
            && mode == .solve && !isPlaying && !isSolving && !isDragging
            && scene.cueBallNode?.isHidden == false && scene.targetBallNodes.first?.isHidden == false
    }
    var primaryActionTitle: String { primaryKind.legacyTitle }
    var primaryKind: TeachingPrimaryAction {
        isPlaying ? .shooting : (isSolving && !isAimTableDragging ? .calculating : .shoot)
    }
    func requestPrimaryAction() {
        if canStrike { strike() }
    }

    /// Revoke stale results immediately; coalesce completed edits before searching.
    func invalidateSolve(automatically: Bool = true) {
        pendingMemoryInput = nil
        cancelSolve()
        adjustGeneration += 1
        isSolving = false
        hasAttemptedSolve = false
        adjustmentDraft = nil; adjustmentPreview = nil
        adjustmentIsValid = true
        solutions = []
        displayed = []
        solutionCount = 0
        currentIndex = 0
        currentCushions = 0
        currentRailText = ""
        currentRobustnessPercent = nil
        hasSolution = false
        simulationNotice = nil
        clearPath()
        scene.hideCueStick()
        if automatically { scheduleAutomaticSolve() }
    }

    private func scheduleAutomaticSolve() {
        guard !activitySuspended, mode == .solve, !isPlaying, !isDragging,
              scene.cueBallNode?.isHidden == false,
              scene.targetBallNodes.first?.isHidden == false else { return }
        isSolving = true
        automaticSolveTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(150)) } catch { return }
            guard let self, !Task.isCancelled, !self.activitySuspended,
                  self.mode == .solve, !self.isPlaying, !self.isDragging else { return }
            self.isSolving = false
            self.recompute()
        }
    }
    /// 解缓存（方案 §4.1）：key = 全部球位毫米 + 袋口 + 力度步进；LRU 8 条，页面退出释放。
    private var solveCache = BankKickSolveCache<BankKickSolveKey, [BankEngineSolution]>()

    var draggableNodes: [SCNNode] {
        guard !isPlaying else { return [] }   // 演示中锁拖球（W5）。
        return [scene.cueBallNode, scene.targetBallNodes.first].compactMap { $0 }
            + onTableObstacleKeys.compactMap { scene.allBallNodes[$0] }
    }

    // MARK: - Setup

    func setupScene() {
        scene.usesAdaptiveDiagramLabels = true
        scene.configureReferenceTableRendering()
        scene.configureShotAwareCamera()
        scene.setupScene()
        configureTeachingCamera(policy: .p01Replayable)
        // L0 假想球虚线圈 + 接触点绿点（与思路训练 / 编排台 / 打三同口径）。
        // 未调用则 `ghostBallNode == nil`，TrajectoryRenderer 的 showGhost 静默空转。
        scene.setupVisualizationNodes()
        pocketMarkers = scene.addPocketMarkers()
        scene.setCameraMode(cameraMode, animated: false)
        placeBalls()
        updatePocketHighlights(confirmsSelection: false)
        invalidateSolve()
        resetTeachingCameraDecision()
    }

    /// 长库钻石刻度点（无数字）。数字标注已去掉——翻袋页不依赖钻石计数。
    private func placeBalls() {
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        let cuePos = SCNVector3(BankShotCalculator.halfL * 0.35, y, -BankShotCalculator.halfW * 0.3)
        let objPos = SCNVector3(-BankShotCalculator.halfL * 0.05, y, BankShotCalculator.halfW * 0.4)
        selectedTargetKey = "_8"
        scene.applyBallLayout(cueBallPosition: cuePos, targetBallNumber: 8, targetPosition: objPos)
    }

    // MARK: - Dragging (both balls free)

    var selectableBalls: [SCNNode] {
        guard !activitySuspended, !isPlaying, !isDragging else { return [] }
        return PositionPlayBall.objectKeys.compactMap { key in
            guard let node = scene.allBallNodes[key], !node.isHidden else { return nil }
            return node
        }
    }

    func selectTarget(key: String) {
        guard !activitySuspended, !isPlaying, !isDragging,
              PositionPlayBall.objectKeys.contains(key),
              let node = scene.allBallNodes[key], !node.isHidden else { return }
        guard key != selectedTargetKey else { pulseTableBall(key); return }
        guard scene.setPrimaryTarget(key: key) else { return }
        selectedTargetKey = key
        onTableObstacleKeys = PositionPlayBall.objectKeys.filter {
            $0 != key && scene.allBallNodes[$0]?.isHidden == false
        }.sorted()
        topDownSelectionChanged = true
        invalidateSolve(automatically: mode == .solve)
        commitTeachingCameraDecision(resolvedByUpdate: mode == .free)
        scene.clearResultNodes(nodes: &referenceNodes)
        freePreviewKey = nil
        if mode == .free {
            freeAimDir = defaultFreeAim()
            presentP01SolverSelection { refreshFreeAim() }
        } else {
            finishGuideRefresh()
        }
        scene.confirmBallSelection(key: key)
    }

    func removeFromTable(_ key: String) {
        guard key != selectedTargetKey, !PositionPlayBall.isCue(key) else { return }
        removeObstacle(key)
    }

    /// 拖动中只清线不重算（引擎反解重于旧追迹，拖动中连续重算无意义）；松手后自动求解。
    func dragBegan(node: SCNNode) {
        boardMemory.save()
        teachingCameraDecision?.cancel()
        TableBallPulse.beginDrag(node)
        invalidateSolve(automatically: false)
        isDragging = true
    }

    func dragEnded(node: SCNNode) {
        defer { boardMemory.save() }
        TableBallPulse.endDrag(node)
        isDragging = false
        if mode == .free {
            refreshFreeAim()   // 自由模式拖球只刷新瞄准预览，不触发反解。
        } else {
            invalidateSolve()
        }
        commitTeachingCameraDecision()
    }

    func handleDrag(node: SCNNode, to worldPos: SCNVector3) {
        node.position = clampMultiBall(worldPos, movingNode: node)
        if mode == .free { refreshFreeAim() }
    }

    /// 多球摆位钳制（编排台同款）：库内 + 远离袋口 + 不与任意其他在桌球重叠（迭代推开）。
    /// Pure preview: same constraints as the committed palette placement.
    func palettePlacement(_ key: String, atWorld world: SCNVector3) -> SCNVector3? {
        guard let node = scene.allBallNodes[key] else { return nil }
        return clampMultiBall(world, movingNode: node)
    }

    private func clampMultiBall(_ pos: SCNVector3, movingNode: SCNNode) -> SCNVector3 {
        var p = AngleSceneCalculator.clampAwayFromPockets(pos, surfaceY: scene.surfaceY)
        let halfL = AngleSceneCalculator.innerLength / 2
        let halfW = AngleSceneCalculator.innerWidth / 2
        let r = AngleSceneCalculator.ballRadius
        let minDist: Float = 2 * r + 0.001
        let others = ([scene.cueBallNode, scene.targetBallNodes.first].compactMap { $0 }
            + onTableObstacleKeys.compactMap { scene.allBallNodes[$0] })
            .filter { $0 !== movingNode && !$0.isHidden }
        for _ in 0..<6 {
            var moved = false
            for other in others {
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
        return SCNVector3(p.x, scene.surfaceY + r, p.z)
    }

    // MARK: - Obstacle palette（拖入落位 / 点击落空位 / 拖回移除，编排台同款交互）

    /// 从球库放一颗障碍球到指定世界坐标（nil = 自动找空位）。
    func placeObstacle(_ key: String, atWorld world: SCNVector3? = nil) {
        guard !isPlaying else { return }
        guard Self.paletteKeys.contains(key), key != selectedTargetKey, !onTableObstacleKeys.contains(key),
              let node = scene.allBallNodes[key] else { return }
        let target = world ?? freeObstacleSlot()
        scene.showBall(key: key, scenePosition: target)
        node.position = clampMultiBall(node.position, movingNode: node)
        onTableObstacleKeys = (onTableObstacleKeys + [key]).sorted()
        if mode == .free { refreshFreeAim() } else { invalidateSolve() }
        commitTeachingCameraDecision()
    }

    /// 把一颗在桌障碍球撤下回库。
    func removeObstacle(_ key: String) {
        guard !isPlaying, onTableObstacleKeys.contains(key) else { return }
        scene.hideBall(key: key)
        onTableObstacleKeys.removeAll { $0 == key }
        if mode == .free { refreshFreeAim() } else { invalidateSolve() }
        commitTeachingCameraDecision()
    }

    /// 点在桌球的球库槽位 → 桌上对应球放大脉冲提示位置（编排台同款）。
    func pulseTableBall(_ key: String) {
        guard let node = scene.allBallNodes[key], !node.isHidden else { return }
        TableBallPulse.pulse(node)
    }

    /// 台面上找一个不与在桌球重叠的空位（场景系网格扫描）。
    private func freeObstacleSlot() -> SCNVector3 {
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        let halfL = AngleSceneCalculator.innerLength / 2
        let halfW = AngleSceneCalculator.innerWidth / 2
        let occupied = ([scene.cueBallNode, scene.targetBallNodes.first].compactMap { $0 }
            + onTableObstacleKeys.compactMap { scene.allBallNodes[$0] })
            .filter { !$0.isHidden }.map(\.position)
        for x in stride(from: -halfL * 0.7, through: halfL * 0.7, by: halfL * 0.2) {
            for z in stride(from: -halfW * 0.6, through: halfW * 0.6, by: halfW * 0.3) {
                let p = SCNVector3(x, y, z)
                let clear = occupied.allSatisfy {
                    AngleSceneCalculator.horizontalDistance(p, $0) > 2.5 * AngleSceneCalculator.ballRadius
                }
                if clear { return p }
            }
        }
        return SCNVector3(0, y, 0)
    }

    /// 当前在桌障碍球 → 引擎碰撞体（名序稳定，与缓存 key 同序）。
    private func currentObstacles() -> [ObstacleBall] {
        onTableObstacleKeys.compactMap { key in
            guard let node = scene.allBallNodes[key], !node.isHidden else { return nil }
            return ObstacleBall(name: key, position: node.position)
        }
    }

    // MARK: - Strike demo（W5：快照 → 出杆 → 播 ShotPrediction → 自动复位，方案 §1.1）

    /// Previous-shot replay returns to the current board; normal strikes keep their own settlement.
    private var replayCamera = ShotReplayCamera()
    private var freeShotPerspectiveView: CameraRig.PerspectiveState?
    private var replayReturnBoard: BoardSnapshot?
    private var replayReturnRails = PocketRailSnapshot()
    private var replayReturnSolve: SolveUndoContext?
    private var replayReturnNeedsSolve = false

    private func beginReplay() {
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        replayReturnBoard = captureBoard()
        replayReturnRails = scene.railInventory.snapshot()
        replayReturnSolve = nil
        replayReturnNeedsSolve = mode == .solve && isSolving
        if mode == .solve, let original = lastSolveUndo {
            replayReturnSolve = captureSolveState(fallback: original.struckPrediction)
        }
        replayCamera.begin(in: scene)
    }

    @discardableResult
    private func finishReplay() -> Bool {
        guard let board = replayReturnBoard else { return false }
        replayReturnBoard = nil
        retirePlaybackFrames()
        ShotAudioScheduler.shared.cancel()
        playbackFinishTask?.cancel()
        playbackFinishTask = nil
        scene.hideCueStick()
        scene.allBallNodes.values.forEach { $0.removeAllActions() }
        isPlaying = false
        if let context = replayReturnSolve {
            restoreSolve(from: context)
            // An empty or still-computing catalog can have a newer requested power.
            isRestoringSolve = true
            reflectionPower = context.struckPower
            isRestoringSolve = false
        }
        replayReturnSolve = nil
        // An absent primary ball may have been pocketed before replay started.
        scene.cueBallNode?.isHidden = true
        scene.targetBallNodes.first?.isHidden = true
        applyBoard(board)
        scene.railInventory.restore(replayReturnRails)
        strikeSnapshot = BoardSnapshot()
        if mode == .free {
            freePreviewKey = nil
            refreshFreeAim()
            drawReferenceSolution()
        } else if replayReturnNeedsSolve {
            if activitySuspended { resumeSolve = true }
            else { invalidateSolve() }
        } else { drawCurrent() }
        replayReturnNeedsSolve = false
        replayCamera.finish(in: scene)
        return true
    }

    /// 击打前球形快照（复位真源）：cue/target 用固定键，障碍球用球键。
    private var strikeRails = PocketRailSnapshot()
    private var activeBallPlayback: TrajectoryPlayback?

    private func retirePlaybackFrames() {
        activeBallPlayback?.cancelFrameWrites()
        activeBallPlayback = nil
    }

    private var freeBeforeRails = PocketRailSnapshot()
    private var lastShotRails = PocketRailSnapshot()
    private var solveSnapshotRails = PocketRailSnapshot()
    private var strikeSnapshot = BoardSnapshot()
    private var playbackFinishTask: Task<Void, Never>?
    private static let snapshotCueKey = "__cue"
    private static let snapshotTargetKey = "__target"

    var canStrike: Bool { !activitySuspended && !temporaryTopDownActive && hasSolution && adjustmentIsValid && !isPlaying && !isSolving && !isDragging }

    /// 求解模式「击打」= 演示：回放该解的引擎全保真 `ShotPrediction`（含母球碰后去向、
    /// 障碍球被扰动等全部真实物理），结束自动复原击打前球形。画面=物理=回放单一口径。
    func strike() {
        boardMemory.save()
        guard canStrike, mode == .solve, let sol = currentSolution else { return }
        guard scene.permitsCueStrike(aim:sol.prediction.cueStrikeDirection,spinX:Double(sol.spinX),spinY:0) else {
            simulationNotice = CueStrikeAccess.unavailableMessage
            return
        }

        // G17（条 17.5）：击打（演示）前捕获完整上下文，供「上一杆」全量恢复。
        lastSolveUndo = makeSolveUndo()
        canUndoSolve = false
        canReplaySolve = false
        runSolveDemo(sol)
    }

    /// 运行一次求解模式演示（出杆 → 回放 → 自动复位），不捕获上下文（供击打与「回放」复用）。
    private func runSolveDemo(_ sol: BankEngineSolution, replaying: Bool = false) {
        guard let cueNode = scene.cueBallNode,
              sol.prediction.hasFinalTableState, sol.prediction.recorder != nil, sol.prediction.duration > 0.05 else { return }
        cancelSolve()
        isSolving = false
        adjustGeneration += 1
        isPlaying = true

        strikeRails = scene.railInventory.snapshot()
        strikeSnapshot = captureBoard()

        // 出杆动画（运杆/出杆单一权威 `CueStroke`）：触球瞬间起播球体回放。
        // C7：击球点与瞄准态同用 `strikePosition(spinX:)`，禁止球心冒充。
        let aim = sol.prediction.cueStrikeDirection
        let strikePos = CueStroke.strikePosition(
            cue: cueNode.position, aim: aim, spinX: Double(sol.spinX)
        )
        scene.runCueStroke(
            strikePosition: strikePos,
            aim: aim,
            velocity: Float(reflectionPower),
            switchesPlayerCameraOnContact: false
        ) { [weak self, generation = adjustGeneration] in
            guard let self, self.adjustGeneration == generation, self.isPlaying else { return }
            self.beginTeachingRollingCamera(aim: aim, replaying: replaying, automaticPlan: sol.prediction.ordinaryShotCameraPlan)
            self.launchPlayback(sol)
        }
    }

    // MARK: - 求解模式「上一杆 / 回放」（G17，条 17.5）

    /// 捕获当前求解状态为「上一杆」上下文（仅在有解时有意义）。
    /// （internal：`strike()` 与单测共用同一处捕获逻辑，单一真源。）
    func makeSolveUndo() -> SolveUndoContext? {
        guard hasSolution, let shown = currentSolution else { return nil }
        return captureSolveState(fallback: shown.prediction)
    }

    /// Replay also preserves a filtered-out/empty catalog. Its fallback prediction is
    /// only a placeholder when no solution is displayed; restoreSolve never plays it.
    private func captureSolveState(fallback: ShotPrediction) -> SolveUndoContext {
        let shown = currentSolution
        return SolveUndoContext(
            perspectiveView: ShotReplayCamera.capture(in: scene),
            rails: scene.railInventory.snapshot(),
            board: captureBoard(), pocket: selectedPocket, cushions: selectedCushions,
            solutions: solutions, currentIndex: currentIndex,
            catalogPower: catalogSolvePower,
            struckPower: reflectionPower,
            struckSpinX: Double(shown?.spinX ?? Float(spinX)), struckSpinY: Double(shown?.spinY ?? Float(spinY)),
            struckPrediction: shown?.prediction ?? fallback, attemptedSolve: hasAttemptedSolve, struckSolution: shown)
    }

    /// 把击打前完整状态原样恢复（G17，免重解）。catalog 原样回填；原样恢复击打时草稿及其评分。
    func restoreSolve(from ctx: SolveUndoContext) {
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        guard mode == .solve, !isPlaying else { return }
        cancelSolve()
        isSolving = false
        adjustGeneration += 1
        catalogSolvePower = ctx.catalogPower
        hasAttemptedSolve = ctx.attemptedSolve
        isRestoringSolve = true
        reflectionPower = ctx.catalogPower
        isRestoringSolve = false
        applyBoard(ctx.board)
        scene.railInventory.restore(ctx.rails)
        selectedPocket = ctx.pocket
        selectedCushions = ctx.cushions
        solutions = ctx.solutions
        adjustmentDraft = nil; adjustmentPreview = nil
        displayed = Array((ctx.cushions.map { n in solutions.filter { $0.cushions == n } } ?? solutions)
            .prefix(BankKickSolvePipeline.bankSolutionLimit))
        solutionCount = displayed.count
        updatePocketHighlights()
        if displayed.isEmpty {
            hasSolution = false
            currentIndex = 0
            currentCushions = 0
            currentRailText = ""
            currentCutAngle = 0
            currentRobustnessPercent = nil
            clearPath()
            scene.hideCueStick()
        } else {
            currentIndex = min(max(ctx.currentIndex, 0), displayed.count - 1)
            if let struck = ctx.struckSolution {
                adjustmentDraft = struck
                presentDisplayedSolution(struck, power: ctx.struckPower)
            } else {
                showSolution(at: currentIndex)
            }
        }
    }

    /// 上一杆（G17）：回到上次击打（演示）前的完整状态（球形 + 袋口 + 库数 + 解集 + 档位 + 力度）。
    func undoSolveShot() {
        guard !temporaryTopDownActive, mode == .solve, !isPlaying, let ctx = lastSolveUndo else { return }
        restoreSolve(from: ctx)
        ShotReplayCamera.restoreClothOnUndo(ctx.perspectiveView, in: scene)
        lastSolveUndo = nil
        canUndoSolve = false
        canReplaySolve = false
    }

    /// 回放上一杆：恢复击打前状态并重放该解的演示。
    func replaySolveShot() {
        boardMemory.save()
        guard !temporaryTopDownActive, mode == .solve, !isPlaying, let ctx = lastSolveUndo,
              ctx.struckPrediction.hasFinalTableState, ctx.struckPrediction.recorder != nil,
              ctx.struckPrediction.duration > 0.05 else { return }
        beginReplay()
        restoreSolve(from: ctx)
        guard let sol = currentSolution, scene.cueBallNode != nil else {
            finishReplay()
            return
        }
        replayCamera.showShot(ctx.perspectiveView, in: scene, aim: sol.prediction.cueStrikeDirection)
        runSolveDemo(sol, replaying: true)
        if !isPlaying { finishReplay() }
    }

    /// 回放中「停止」：立即复位（快照即真源）。
    func stopStrike() {
        guard isPlaying else { return }
        scene.cameraRig?.endP01RollingShot()
        adjustGeneration += 1
        playbackFinishTask?.cancel()
        ShotAudioScheduler.shared.cancel()
        finishStrike()
    }

    private func launchPlayback(_ sol: BankEngineSolution) {
        guard isPlaying, sol.prediction.hasFinalTableState, let recorder = sol.prediction.recorder else {
            finishStrike()
            return
        }
        // Keep the selected prediction visible throughout its strike and replay.
        // Only contact markers retire at impact; both ball paths remain as reference.
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()
        ShotAudioScheduler.shared.play(prediction: sol.prediction)

        let playback = scene.shotPlayback(
            recorder: recorder, surfaceY: scene.surfaceY + AngleSceneCalculator.ballRadius,
            prediction: sol.prediction, cancellableFrameWrites: true
        )
        activeBallPlayback = playback
        // G15：播到引擎自然静止（不做 0.07 感知截断），球停止前无最后一跳/瞬移。
        let settle = playback.duration

        var pairs: [(SCNNode, String)] = []
        if let cue = scene.cueBallNode { pairs.append((cue, ShotInput.cueBallName)) }
        if let target = scene.targetBallNodes.first { pairs.append((target, ShotInput.targetBallName)) }
        for key in onTableObstacleKeys {
            if let node = scene.allBallNodes[key] { pairs.append((node, key)) }
        }
        var actions: [(SCNNode, SCNAction)] = []
        for (node, name) in pairs {
            if let action = playback.action(for: node, ballName: name, speed: 1.0,
                removeOnPocket: false, maxSimTime: settle,
                onSimulationTimeApplied: scene.cameraRig?.ordinaryShotCameraTimeObserver(ballName: name)) {
                actions.append((node, action))
            }
        }
        let generation = adjustGeneration
        let completed: () -> Void = { [weak self] in
            guard let self, self.adjustGeneration == generation, self.isPlaying else { return }
            self.scene.cameraRig?.finishOrdinaryShotCamera()
            // Preserve the page's result display pause after every ball has really finished.
            self.playbackFinishTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.45))
                guard !Task.isCancelled, let self, self.adjustGeneration == generation, self.isPlaying else { return }
                self.finishStrike()
            }
        }
        guard !actions.isEmpty else { completed(); return }
        var remaining = actions.count
        for (node, action) in actions {
            node.runAction(action, forKey: "strikeDemo") { [weak self] in
                Task { @MainActor in
                    guard let self, self.adjustGeneration == generation, self.isPlaying else { return }
                    remaining -= 1
                    if remaining == 0 { completed() }
                }
            }
        }
    }

    /// 复位：快照即真源（演示不改变球形）；解列表/序号不变，重绘当前解线。
    private func finishStrike() {
        if finishReplay() { return }
        scene.cameraRig?.finishOrdinaryShotCamera()
        retirePlaybackFrames()
        playbackFinishTask = nil
        scene.hideCueStick()
        applyBoard(strikeSnapshot)
        scene.railInventory.restore(strikeRails)
        strikeSnapshot = BoardSnapshot()
        isPlaying = false
        canUndoSolve = lastSolveUndo != nil
        canReplaySolve = lastSolveUndo != nil
        drawCurrent()
    }

    /// 按快照恢复一颗球：位置与姿态一起写回（姿态是桌面状态的一部分，禁止用 home / 单位姿态代替）。
    private func restoreBall(_ node: SCNNode, to rest: BallRestState) {
        node.removeAllActions()
        node.opacity = 1
        node.isHidden = false
        BallSpinIntegrator.applyPose(node, rest.orientation)
        node.position = rest.position
    }

    // MARK: - Board snapshot（W5/W6 共用：快照 = 复位 / 上一杆 / 恢复球形的真源）

    private func captureBoard() -> BoardSnapshot {
        var board: [String: BallRestState] = [:]
        if let cue = scene.cueBallNode, !cue.isHidden { board[Self.snapshotCueKey] = BallRestState(node: cue) }
        if let target = scene.targetBallNodes.first, !target.isHidden {
            board[Self.snapshotTargetKey] = BallRestState(node: target)
        }
        for key in onTableObstacleKeys {
            if let node = scene.allBallNodes[key], !node.isHidden { board[key] = BallRestState(node: node) }
        }
        return BoardSnapshot(targetKey: freeTargetName, poses: board)
    }

    /// 按快照恢复球形：cue/target 归位重显，障碍球增删同步 `onTableObstacleKeys`。
    private func applyBoard(_ snapshot: BoardSnapshot) {
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        scene.railInventory.cancelPlayback()
        guard scene.setPrimaryTarget(key: snapshot.targetKey) else { return }
        selectedTargetKey = snapshot.targetKey
        let board = snapshot.poses
        scene.cueBallNode?.isHidden = board[Self.snapshotCueKey] == nil
        scene.targetBallNodes.first?.isHidden = board[Self.snapshotTargetKey] == nil
        if let cue = scene.cueBallNode, let p = board[Self.snapshotCueKey] {
            restoreBall(cue, to: p)
        }
        if let target = scene.targetBallNodes.first, let p = board[Self.snapshotTargetKey] {
            restoreBall(target, to: p)
        }
        var keys: [String] = []
        for key in Self.paletteKeys where key != selectedTargetKey {
            if let p = board[key], let node = scene.allBallNodes[key] {
                restoreBall(node, to: p)
                keys.append(key)
            } else {
                scene.hideBall(key: key)
            }
        }
        onTableObstacleKeys = keys.sorted()
    }

    // MARK: - Free mode（W6：模式切换 / 瞄准 / simulateFree 试手 / 上一杆 / 恢复球形）

    /// 求解 ⇄ 自由切换。进自由默认沿用选中解瞄准方向（照着练，方案 §1.1）；
    /// 回求解自动更新目录，未变化的输入可命中缓存。
    func toggleMode() {
        guard !isPlaying else { return }
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        adjustGeneration += 1
        if mode == .solve {
            cancelSolve()
            isSolving = false
            if let aim = currentSolution?.prediction.cueStrikeDirection {
                freeAimDir = aim
            } else if freeAimDir == nil {
                freeAimDir = defaultFreeAim()
            }
            mode = .free
            updatePocketHighlights(confirmsSelection: false)
            clearPath()
            drawReferenceSolution()
            refreshFreeAim()
        } else {
            mode = .solve
            updatePocketHighlights(confirmsSelection: false)
            clearFreeOverlays()
            scene.hideCueStick()
            invalidateSolve()
        }
    }

    private func defaultFreeAim() -> SCNVector3 {
        guard let cue = scene.cueBallNode?.position,
              let target = scene.targetBallNodes.first?.position else { return SCNVector3(1, 0, 0) }
        let dx = target.x - cue.x, dz = target.z - cue.z
        let len = sqrtf(dx * dx + dz * dz)
        guard len > 1e-4 else { return SCNVector3(1, 0, 0) }
        return SCNVector3(dx / len, 0, dz / len)
    }

    /// 自由模式瞄准相对调整（G13）：`delta > 0` = 屏幕顺时针。台面空白处拖动（`onAimNudged`）与
    /// 左缘刻度齿轮（`BTAimWheel`）共用本入口——均为对**当前**瞄准方向的增量旋转（第一落点只选中
    /// 不转向由手势层保证）。自由模式先刷新几何提示，再由有界调度器计算完整物理预览。
    func nudgeFreeAim(byDegrees delta: Float) {
        guard mode == .free, !isPlaying, delta.isFinite, delta != 0 else { return }
        let base = freeAimDir ?? defaultFreeAim()
        freeAimDir = AngleSceneCalculator.rotatedAim(base, byDegrees: delta)
        closeupGate.noteAimChanged()
        refreshFreeAim()
    }

    /// 自由模式首碰查询的在桌球（目标球 + 障碍球，纯几何）。
    private func freeContactBalls() -> [(key: String, pos: SCNVector3)] {
        var balls: [(String, SCNVector3)] = []
        if let target = scene.targetBallNodes.first, !target.isHidden {
            balls.append((freeTargetName, target.position))
        }
        for key in onTableObstacleKeys {
            if let node = scene.allBallNodes[key], !node.isHidden { balls.append((key, node.position)) }
        }
        return balls
    }

    /// v23 W3：特写显隐门（近区 ∧ 正在改瞄准）。
    private lazy var closeupGate: AimCloseupGate = {
        let gate = AimCloseupGate()
        gate.onSnapshotChange = { [weak self] snap in
            self?.gatedFreeCloseup = snap
            self?.refreshPredictedCloseup()
        }
        return gate
    }()

    private var gatedFreeCloseup: AimCloseupSnapshot?
    private func refreshPredictedCloseup() {
        guard var snap = gatedFreeCloseup, let prediction = displayedFreePrediction else {
            closeupSnapshot = nil
            return
        }
        if let actual = solvedContactCloseup(for: prediction) { snap = actual }
        else { snap.ghost = nil; snap.contactMarker = nil; snap.idealLine = nil }
        let direction = freeAimDir ?? prediction.cueStrikeDirection
        snap.shotDirection = CGPoint(x: CGFloat(direction.x), y: CGFloat(direction.z))
        if scene.effectiveTrajectoryDetail == .minimal, let cue = scene.cueBallNode {
            let end = TrajectoryRenderer.directionLineEnd(cue: cue.position,
                direction: freeAimDir ?? prediction.cueStrikeDirection, scene: scene)
            snap.aimLine = .init(start: CGPoint(x: CGFloat(cue.position.x), y: CGFloat(cue.position.z)),
                                 end: CGPoint(x: CGFloat(end.x), y: CGFloat(end.z)))
            snap.cueSolidPath = []; snap.cueDashedPath = []
        } else {
            snap.aimLine = nil
            let route = prediction.cueRouteSections
            snap.cueSolidPath = route.solid.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.z)) }
            snap.cueDashedPath = route.dashed.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.z)) }
        }
        closeupSnapshot = snap
    }

    /// 瞄准轮拖动生命周期（松手后按 sticky 窗口收起特写）。
    func setAimWheelDragging(_ active: Bool) {
        closeupGate.setDragging(active)
    }

    func setAimTableDragging(_ active: Bool) {
        closeupGate.setDragging(active, source: .table)
        isAimTableDragging = active
    }

    /// v23 W3：与场景假想球/接触点同源的近区特写（层集 = 瞄准线 + 假想球 + 接触点）。
    private func updateCloseup(cue: SCNVector3, dir: SCNVector3,
                               balls: [(key: String, pos: SCNVector3)]) {
        let railEnd = rayToRail(from: cue, dir: dir)
        closeupGate.update(AimCloseupBuilder.freeAim(
            cue: CGPoint(x: CGFloat(cue.x), y: CGFloat(cue.z)),
            direction: CGPoint(x: CGFloat(dir.x), y: CGFloat(dir.z)),
            balls: balls.map {
                AimCloseupBuilder.Ball(
                    pos: CGPoint(x: CGFloat($0.pos.x), y: CGFloat($0.pos.z)),
                    number: PositionPlayBall.number(for: $0.key))
            },
            ballRadius: CGFloat(AngleSceneCalculator.ballRadius),
            railEnd: CGPoint(x: CGFloat(railEnd.x), y: CGFloat(railEnd.z)),
            halfLength: CGFloat(scene.cameraRig?.tableOuterHalfLength
                                ?? ShotTableLayout.defaultHalfLength),
            halfWidth: CGFloat(scene.cameraRig?.tableOuterHalfWidth
                               ?? ShotTableLayout.defaultHalfWidth),
            previouslyNear: closeupGate.isNear))
    }

    /// v23 W2：瞄准轮毫米口径增益（°/pt）——杠杆臂 = 母球→首碰球（空杆取前方最近球）。
    /// 桌面无其他球时回落旧固定档。
    var aimWheelDegreesPerPoint: Float {
        guard let cue = scene.cueBallNode, !cue.isHidden,
              let lever = AngleSceneCalculator.aimLeverMeters(
                  cue: cue.position, dir: freeAimDir, balls: freeContactBalls()
              ) else { return AimWheelGain.defaultDegreesPerPoint }
        return AimWheelGain.degreesPerPoint(distanceMeters: lever)
    }

    /// 刷新自由瞄准覆盖：瞄准线（至假想球 / 空杆至库边）+ 标准假想球（ghostBallNode）+ 接触点 + 球杆摆位；
    /// 首碰胶囊数据走 `freeAimFirstContact`（纯几何，方案 §1.3）。
    private var activitySuspended = false
    @Published private(set) var freePreviewPrediction: ShotPrediction?
    private var displayedFreePrediction: ShotPrediction?
    #if DEBUG
    private(set) var previewDeliveriesForTesting = 0
    var previewDelayForTesting: TimeInterval {
        get { adjustmentScheduler.delayForTesting }
        set { adjustmentScheduler.delayForTesting = newValue; solutionAdjustmentScheduler.delayForTesting = newValue }
    }
    #endif
    private var freePreviewKey: [Float]?
    private var freePreviewBoard: [Float] = []
    private var freePreviewNames: [String] = []
    private var freePreviewNodes: [SCNNode] = []
    private var interruptedFreeBoard: BoardSnapshot?
    private var interruptedFreeRails = PocketRailSnapshot()
    private var resumeAdjustment = false
    private var resumeSolve = false

    func updateFreeSpin(x: Double, y: Double) {
        correctingCueSpin = true
        spinX = x; spinY = y
        correctingCueSpin = false
        refreshFreeAim()
    }

    func resumeTeachingActivity() {
        guard activitySuspended else { return }
        activitySuspended = false
        if mode == .free { refreshFreeAim() }
        else if resumeAdjustment { resumeAdjustment = false; adjustCurrentSolution() }
        else if resumeSolve { resumeSolve = false; invalidateSolve() }
        else { drawCurrent() }
    }

    private func requestFreePreview(cue: SCNVector3, direction: SCNVector3) {
        guard !activitySuspended else { return }
        let balls = freeContactBalls().sorted { $0.key < $1.key }.map { ObstacleBall(name: $0.key, position: $0.pos) }
        let names = balls.map(\.name)
        let board = [cue.x, cue.y, cue.z] + balls.flatMap { [$0.position.x, $0.position.y, $0.position.z] }
        let v = Float(reflectionPower), x = Float(spinX), y = Float(spinY), surface = scene.surfaceY
        let key = board + [direction.x, direction.z, v, x, y]
        if freePreviewKey == key && freePreviewNames == names {
            if let prediction = displayedFreePrediction { drawFreePreview(prediction, current: freePreviewPrediction != nil) }
            return
        }
        if freePreviewBoard != board || freePreviewNames != names {
            adjustmentScheduler.invalidate()
            displayedFreePrediction = nil
            scene.clearResultNodes(nodes: &freePreviewNodes)
            scene.ghostBallNode?.isHidden = true
            scene.hideContactDot()
            closeupSnapshot = nil
        }
        freePreviewKey = key
        freePreviewBoard = board
        freePreviewNames = names
        // Revoke execution immediately; the last complete display remains available.
        freePreviewPrediction = nil
        adjustmentScheduler.submit(compute: {
            var prediction = ShotPredictor.simulateFree(cueBall: cue, aimDir: direction, velocity: v,
                                                        spinX: x, spinY: y, surfaceY: surface, balls: balls)
            prediction.ordinaryShotCameraPlan = ShotCameraTransitionPlan.make(prediction: prediction, target: .firstContact)
            return prediction
        }, receive: { [weak self] prediction, latest in
            guard let self, !self.activitySuspended, self.mode == .free, !self.isPlaying,
                  self.freePreviewBoard == board, self.freePreviewNames == names else { return }
            let current = latest && self.freePreviewKey == key
            guard prediction.hasFinalTableState, prediction.recorder != nil else {
                if current {
                    self.displayedFreePrediction = nil
                    self.scene.clearResultNodes(nodes: &self.freePreviewNodes)
                    self.scene.ghostBallNode?.isHidden = true
                    self.scene.hideContactDot()
                    self.closeupSnapshot = nil
                    self.simulationNotice = "本次模拟未完成，请调整击球参数后重试"
                }
                return
            }
            self.displayedFreePrediction = prediction
            if current {
                self.freePreviewPrediction = prediction
                self.simulationNotice = nil
            }
            #if DEBUG
            self.previewDeliveriesForTesting += 1
            #endif
            self.drawFreePreview(prediction, current: current)
        })
    }

    private func refreshInputDirectionLine() {
        guard mode == .free, !isPlaying, !activitySuspended,
              scene.effectiveTrajectoryDetail == .minimal,
              !(cameraMode == .perspective3D && hides3DShotAssists),
              let cue = scene.cueBallNode, !cue.isHidden, let dir = freeAimDir else {
            scene.setFreeAimPreviewLine(nil)
            return
        }
        let end = TrajectoryRenderer.directionLineEnd(cue: cue.position, direction: dir, scene: scene)
        scene.setFreeAimPreviewLine(.init(start: CGPoint(x: CGFloat(cue.position.x), y: CGFloat(cue.position.z)),
                                         end: CGPoint(x: CGFloat(end.x), y: CGFloat(end.z))))
    }

    private func drawFreePreview(_ prediction: ShotPrediction, current: Bool) {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        scene.clearResultNodes(nodes: &freePreviewNodes)
        scene.clearResultNodes(nodes: &freeAimNodes)
        TrajectoryRenderer.draw(prediction: prediction, options: .positionPlay,
            context: .init(prediction: prediction, targetKey: freeTargetName, pocket: nil,
                           surfaceY: scene.surfaceY, showGhost: true,
                           showLines: scene.effectiveTrajectoryDetail != .minimal && !(cameraMode == .perspective3D && hides3DShotAssists)),
            scene: scene, into: &freePreviewNodes)
        if let cue = scene.cueBallNode, let dir = freeAimDir {
            updateCloseup(cue: cue.position, dir: dir, balls: freeContactBalls())
        }
        refreshInputDirectionLine()
        refreshPredictedCloseup()
        finishGuideRefresh()
    }

    private var correctingCueSpin = false

    func refreshFreeAim() {
        defer { finishGuideRefresh() }
        // The selected solve reference is not the current free-aim prediction.
        // Do not mix its grey rebound path with the live single-segment guide.
        referenceNodes.forEach { $0.isHidden = true }
        scene.setIdealObjectLine(nil)
        scene.clearResultNodes(nodes: &freeAimNodes)
        guard mode == .free, !isPlaying,
              let cue = scene.cueBallNode, !cue.isHidden,
              let dir = freeAimDir else {
            freePreviewKey = nil
            freePreviewPrediction = nil
            displayedFreePrediction = nil
            scene.setFreeAimPreviewLine(nil)
            adjustmentScheduler.invalidate()
            solutionAdjustmentScheduler.invalidate()
            scene.clearResultNodes(nodes: &freePreviewNodes)
            freeAimContact = nil
            closeupGate.reset()
            scene.ghostBallNode?.isHidden = true
            scene.hideContactDot()
            if mode == .free { scene.hideCueStick() }
            return
        }
        if let point = scene.correctedCueSpin(aim: dir, spinX: spinX, spinY: spinY) {
            correctingCueSpin = true
            spinX = point.x; spinY = point.y
            correctingCueSpin = false
        }
        let freeBalls = freeContactBalls()
        let contact = AngleSceneCalculator.freeAimFirstContact(
            cue: cue.position, dir: dir, balls: freeBalls
        )
        freeAimContact = contact
        updateCloseup(cue: cue.position, dir: dir, balls: freeBalls)

        refreshInputDirectionLine()
        scene.updateCueStick(
            cueBallPosition: CueStroke.strikePosition(cue: cue.position, aim: dir, spinX: spinX, spinY: spinY),
            aimDirection: dir
        )
        requestFreePreview(cue: cue.position, direction: dir)
        refreshPredictedCloseup()
    }

    private func freeBallNode(for key: String) -> SCNNode? {
        key == freeTargetName ? scene.targetBallNodes.first : scene.allBallNodes[key]
    }

    /// 空杆瞄准线终点：射线与库内边界（缩一颗球半径）的首个交点（几何单一真源）。
    private func rayToRail(from p: SCNVector3, dir: SCNVector3) -> SCNVector3 {
        AngleSceneCalculator.rayToInnerRail(from: p, dir: dir)
    }

    /// 选中解暗虚线参考（hint token）：目标球翻袋路线 + 母球瞄准段，供照着练。
    private func drawReferenceSolution() {
        scene.clearResultNodes(nodes: &referenceNodes)
        guard mode == .free, let sol = currentSolution else { return }
        let pred = sol.prediction
        appendReferenceDashes(pred.objectPath)
        if let start = pred.cuePath.first {
            appendReferenceDashes([start, pred.ghost])
        }
    }

    private func appendReferenceDashes(_ path: [SCNVector3]) {
        guard path.count >= 2 else { return }
        for i in 0..<(path.count - 1) {
            referenceNodes.append(scene.addDashedLine(
                from: path[i], to: path[i + 1],
                color: TrajectoryStyle.hintColor, radius: scene.trajectoryWidths.hintRadius,
                dash: TrajectoryStyle.hintDash, gap: TrajectoryStyle.hintGap, placement: .table
            ))
        }
    }

    private func clearFreeOverlays() {
        adjustmentScheduler.invalidate()
        solutionAdjustmentScheduler.invalidate()
        freePreviewKey = nil
        freePreviewPrediction = nil
        displayedFreePrediction = nil
        scene.setFreeAimPreviewLine(nil)
        scene.clearResultNodes(nodes: &freePreviewNodes)
        scene.setIdealObjectLine(nil)
        scene.clearResultNodes(nodes: &freeAimNodes)
        scene.clearResultNodes(nodes: &referenceNodes)
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()
        freeAimContact = nil
    }

    /// 自由击球（试手）：`simulateFree` 真物理，球停在哪是哪；进袋球离场（恢复球形/上一杆可回）。
    func freeStrike() {
        boardMemory.save()
        guard !temporaryTopDownActive, canFreeStrike, let cueNode = scene.cueBallNode, let dir = freeAimDir, let pred = freePreviewPrediction else { return }
        guard scene.permitsCueStrike(aim:dir,spinX:spinX,spinY:spinY) else {
            simulationNotice = CueStrikeAccess.unavailableMessage
            return
        }

        simulationNotice=nil
        adjustGeneration += 1
        isPlaying = true
        interruptedFreeBoard = captureBoard()
        interruptedFreeRails = scene.railInventory.snapshot()
        adjustmentScheduler.invalidate()
        solutionAdjustmentScheduler.invalidate()
        scene.clearResultNodes(nodes: &freePreviewNodes)
        let before = captureBoard()
        freeBeforeRails = scene.railInventory.snapshot()
        scene.setIdealObjectLine(nil)
        scene.clearResultNodes(nodes: &freeAimNodes)
        scene.clearResultNodes(nodes: &referenceNodes)

        let cuePos = cueNode.position
        let velocity = Float(reflectionPower)
        let sx = Float(spinX), sy = Float(spinY)
            guard acceptFreePrediction(pred,before:before) else { return }
            freeShotPerspectiveView = ShotReplayCamera.capture(in: scene)
            let strikePos = CueStroke.strikePosition(cue: cuePos, aim: dir, spinX: Double(sx), spinY: Double(sy))
            scene.runCueStroke(strikePosition: strikePos, aim: dir,
                                    velocity: velocity, switchesPlayerCameraOnContact: false) { [weak self, generation = adjustGeneration] in
                guard let self, self.adjustGeneration == generation, self.isPlaying else { return }
                self.beginTeachingRollingCamera(aim: dir, replaying: false, automaticPlan: pred.ordinaryShotCameraPlan)
                self.launchFreePlayback(pred, before: before)
            }
    }

    /// 上一杆：恢复自由击打前球形（一步撤销）。
    func undoLastShot() {
        guard !temporaryTopDownActive, mode == .free, !isPlaying, let shot = lastShot else { return }
        applyBoard(shot.before)
        scene.railInventory.restore(lastShotRails)
        canUndoShot = false
        refreshFreeAim()
        drawReferenceSolution()
        ShotReplayCamera.restoreClothOnUndo(shot.perspectiveView, in: scene)
    }

    /// 回放上一杆：重播引擎 recorder，结束恢复点击回放时的球形和视角。
    func replayLastShot() {
        boardMemory.save()
        guard !temporaryTopDownActive, mode == .free, !isPlaying, let shot = lastShot,
              shot.prediction.hasFinalTableState, shot.prediction.recorder != nil else { return }
        beginReplay()
        adjustGeneration += 1
        isPlaying = true
        scene.setIdealObjectLine(nil)
        scene.clearResultNodes(nodes: &freeAimNodes)
        scene.clearResultNodes(nodes: &referenceNodes)
        applyBoard(shot.before)
        scene.railInventory.restore(lastShotRails)
        freeBeforeRails = lastShotRails
        replayCamera.showShot(shot.perspectiveView, in: scene, aim: shot.prediction.cueStrikeDirection)
        launchFreePlayback(shot.prediction, before: shot.before)
    }

    /// 恢复球形：回最近求解快照（含袋口，方案 §4.1）；切回求解模式必命中缓存直显。
    func restoreSolveSnapshot() {
        guard mode == .free, !isPlaying, let snap = lastSolveSnapshot else { return }
        applyBoard(snap.board)
        scene.railInventory.restore(solveSnapshotRails)
        selectedPocket = snap.pocket
        updatePocketHighlights()
        canUndoShot = false
        refreshFreeAim()
        drawReferenceSolution()
    }

    /// Validate before cue stroke and again when replaying a stored shot.
    @discardableResult
    func acceptFreePrediction(_ pred:ShotPrediction,before:BoardSnapshot)->Bool {
        guard pred.hasFinalTableState,pred.recorder != nil else {
            isPlaying=false
            applyBoard(before)
            scene.hideCueStick()
            refreshFreeAim()
            drawReferenceSolution()
            simulationNotice="本次模拟未完成，请调整击球参数后重试"
            return false
        }
        simulationNotice=nil
        return true
    }

    private func launchFreePlayback(_ pred: ShotPrediction, before: BoardSnapshot) {
        guard acceptFreePrediction(pred,before:before),let recorder=pred.recorder else { return }
        ShotAudioScheduler.shared.play(prediction: pred)
        let playback = scene.shotPlayback(
            recorder: recorder, surfaceY: scene.surfaceY + AngleSceneCalculator.ballRadius,
            prediction: pred, cancellableFrameWrites: true
        )
        activeBallPlayback = playback
        let settle = playback.duration   // G15：播到引擎自然静止（不做感知截断）

        var pairs: [(SCNNode, String)] = []
        if let cue = scene.cueBallNode { pairs.append((cue, ShotInput.cueBallName)) }
        if let target = scene.targetBallNodes.first, !target.isHidden {
            pairs.append((target, freeTargetName))
        }
        for key in onTableObstacleKeys {
            if let node = scene.allBallNodes[key] { pairs.append((node, key)) }
        }
        var actions: [(SCNNode, SCNAction)] = []
        for (node, name) in pairs {
            if let action = playback.action(for: node, ballName: name, speed: 1.0,
                removeOnPocket: false, maxSimTime: settle,
                onSimulationTimeApplied: scene.cameraRig?.ordinaryShotCameraTimeObserver(ballName: name)) {
                actions.append((node, action))
            }
        }
        let generation = adjustGeneration
        let completed: () -> Void = { [weak self] in
            guard let self, self.adjustGeneration == generation, self.isPlaying else { return }
            self.scene.cameraRig?.finishOrdinaryShotCamera()
            // Preserve the page's result display pause after every ball has really finished.
            self.playbackFinishTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.2))
                guard !Task.isCancelled, let self, self.adjustGeneration == generation, self.isPlaying else { return }
                self.settleFreeShot(pred, before: before)
            }
        }
        guard !actions.isEmpty else { completed(); return }
        var remaining = actions.count
        for (node, action) in actions {
            node.runAction(action, forKey: "freeShot") { [weak self] in
                Task { @MainActor in
                    guard let self, self.adjustGeneration == generation, self.isPlaying else { return }
                    remaining -= 1
                    if remaining == 0 { completed() }
                }
            }
        }
    }

    /// 自由击打收尾：终态取引擎 `finalPositions`（球停在哪是哪）；进袋球离场
    ///（母球自动回台；目标球进袋保留试手事实，靠上一杆 / 恢复球形找回）。
    private func settleFreeShot(_ pred: ShotPrediction, before: BoardSnapshot) {
        if finishReplay() { return }
        scene.cameraRig?.finishOrdinaryShotCamera()
        retirePlaybackFrames()
        scene.railInventory.finishPlayback()
        playbackFinishTask = nil
        scene.hideCueStick()
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        func settle(_ node: SCNNode, name: String) {
            node.removeAllActions()
            node.opacity = 1
            if pred.pocketedBalls.contains(name) {
                node.isHidden = true
            } else if let p = pred.finalPositions[name] {
                node.position = SCNVector3(p.x, y, p.z)
            }
        }
        if let cue = scene.cueBallNode { settle(cue, name: ShotInput.cueBallName) }
        if let target = scene.targetBallNodes.first { settle(target, name: freeTargetName) }
        for key in onTableObstacleKeys {
            if let node = scene.allBallNodes[key] { settle(node, name: key) }
        }
        onTableObstacleKeys.removeAll { pred.pocketedBalls.contains($0) }
        respotScratchedCue()
        lastShot = (before, pred, freeShotPerspectiveView)
        lastShotRails = freeBeforeRails
        canUndoShot = true
        canPlaybackShot = true
        isPlaying = false
        freePreviewKey = nil
        refreshFreeAim()
        drawReferenceSolution()
    }

    // MARK: - Pocket selection

    func selectPocket(_ index: Int) {
        guard !isPlaying, mode == .solve else { return }
        guard index >= 0, index < pocketMarkers.count else { return }
        selectedPocket = index
        currentIndex = 0
        updatePocketHighlights(confirmsSelection: false)
        scene.confirmRolePocketSelection(at: index)
        invalidateSolve()
        commitTeachingCameraDecision()
    }

    // MARK: - Cushion selection

    func selectCushions(_ n: Int?) {
        guard !isPlaying, mode == .solve else { return }
        selectedCushions = n
        currentIndex = 0
        commitTeachingCameraDecision(useResolvedAim: false)
        if hasAttemptedSolve && (!isSolving || isAdjustingSolution) {
            isSolving = false
            applySolutions(solutions, prevCushions: 0, isNewCatalog: false)
        }
    }

    // MARK: - Solving

    /// 引擎反解（全枚举并行 + 好打排序 + 容错）较重：先查解缓存（球位/袋口/力度精确 key，
    /// 命中直显），miss 才离开主线程求解；由完整编辑操作自动触发。
    func recompute() {
        simulationNotice=nil
        guard !activitySuspended, mode == .solve, !isPlaying, !isDragging, !isSolving,
              let cue = scene.cueBallNode?.position,
              let object = scene.targetBallNodes.first?.position else { return }

        let rememberedInput = pendingMemoryInput
        invalidateSolve(automatically: false)
        pendingMemoryInput = rememberedInput
        hasAttemptedSolve = true
        let prevCushions = currentCushions

        let obstacles = currentObstacles()
        let key = BankKickSolveKey.make(
            cue: cue, object: object, obstacles: obstacles,
            pocketIndex: selectedPocket, power: reflectionPower
        )
        if let cached = solveCache.value(for: key) {
            isSolving = false
            applySolutions(cached, prevCushions: prevCushions)
            return
        }

        isSolving = true
        let cx = cue.x, cz = cue.z, ox = object.x, oz = object.z
        let pocket = selectedPocket
        let surfaceY = scene.surfaceY
        let power = Float(reflectionPower)
        // 球位 y 必须是真实球心高度：管线的 ghost/瞄准几何直接沿用输入 y（画线用）。
        let ballY = surfaceY + AngleSceneCalculator.ballRadius
        let cancellation = PredictionCancellation()
        solveCancellation = cancellation
        solveTask = Task { [weak self] in
            if Task.isCancelled { return }
            let sols = await Task.detached(priority: .userInitiated) {
                BankKickSolvePipeline.solveBank(
                    cue: SCNVector3(cx, ballY, cz), object: SCNVector3(ox, ballY, oz),
                    pocketIndex: pocket, surfaceY: surfaceY, power: power,
                    obstacles: obstacles, cancellation: cancellation, limit: nil)
            }.value
            if Task.isCancelled { return }
            guard let self else { return }
            self.isSolving = false
            self.solveCache.insert(sols, for: key)
            self.applySolutions(sols, prevCushions: prevCushions)
        }
    }

    /// 应用求解结果（过滤、选路、绘制）。在主线程执行。
    private func applySolutions(_ sols: [BankEngineSolution], prevCushions: Int, isNewCatalog: Bool = true) {
        defer { applyRememberedInput() }
        simulationNotice = nil
        adjustGeneration += 1
        adjustmentDraft = nil; adjustmentPreview = nil
        solutions = sols.filter { $0.prediction.hasFinalTableState }
        if !sols.isEmpty && solutions.isEmpty { simulationNotice="本次模拟未完成，请调整击球参数后重试" }
        if isNewCatalog { catalogSolvePower = reflectionPower }
        // 最近求解快照（方案 §4.1）：求解成功即存球位 + 袋口，供自由模式「恢复球形」。
        if !solutions.isEmpty {
            solveSnapshotRails = scene.railInventory.snapshot()
            lastSolveSnapshot = (captureBoard(), selectedPocket)
        }

        // 库数过滤 = 展示层后处理（分桶，不进缓存 key）。
        if let n = selectedCushions {
            displayed = Array(solutions.filter { $0.cushions == n }.prefix(BankKickSolvePipeline.bankSolutionLimit))
        } else {
            displayed = Array(solutions.prefix(BankKickSolvePipeline.bankSolutionLimit))
        }
        solutionCount = displayed.count
        updatePocketHighlights()

        guard !displayed.isEmpty else {
            hasSolution = false
            currentIndex = 0
            currentCushions = 0
            currentRailText = ""
            currentCutAngle = 0
            currentRobustnessPercent = nil
            clearPath()
            scene.hideCueStick()
            return
        }

        if selectedCushions == nil, prevCushions > 0,
           let idx = displayed.firstIndex(where: { $0.cushions == prevCushions }) {
            currentIndex = idx
        } else if currentIndex >= displayed.count {
            currentIndex = 0
        }
        presentP01SolverSelection(preservingObservation: true) { showSolution(at: currentIndex) }
    }

    func nextSolution() {
        guard !displayed.isEmpty else { return }
        selectSolution(at: (currentIndex + 1) % displayed.count)
    }

    func selectSolution(at index: Int) {
        guard !isPlaying, !isSolving, displayed.indices.contains(index) else { return }
        adjustmentDraft = nil; adjustmentPreview = nil
        adjustmentIsValid = true
        currentIndex = index
        commitTeachingCameraDecision(force: true, resolvedByUpdate: true)
        presentP01SolverSelection { showSolution(at: index) }
    }

    /// K11 微调草稿层：改打点/力度后按当前解库序正向 `ShotPredictor.predict` 重算，
    /// 写入 `adjustmentDraft`，**不**改写 `solutions`/`displayed`。再次微调以草稿为基底。
    private var adjustmentPreview: BankEngineSolution?

    func adjustCurrentSolution(velocity v: Double? = nil,
                               spinX sx: Double? = nil, spinY sy: Double? = nil) {
        guard !activitySuspended, mode == .solve, !isPlaying, !isDragging,
              !isSolving || isAdjustingSolution else { return }
        guard displayed.indices.contains(currentIndex) else { return }
        let catalog = displayed[currentIndex]
        let newPower = v ?? reflectionPower
        let newSX = Float(sx ?? spinX)
        let newSY = Float(sy ?? spinY)
        guard let cue = scene.cueBallNode?.position,
              let object = scene.targetBallNodes.first?.position else { return }
        let surfaceY = scene.surfaceY
        let pocket = selectedPocket
        // 重算沿**种子库序**（搜索锚）predict；展示库序按重算结果实测重标。
        let rails = catalog.seedRails
        let obstacles = currentObstacles()
        let idx = currentIndex
        // Supersede in-flight adjust (spin-pad continuous updates).
        let gen = adjustGeneration
        isSolving = true
        isAdjustingSolution = true
        adjustmentIsValid = false
        isPresentingSolution = true
        reflectionPower = newPower
        spinX = Double(newSX)
        spinY = Double(newSY)
        isPresentingSolution = false
        // Keep the last complete route while the current intent is pending.

        solutionAdjustmentScheduler.submit(compute: {
            var input = ShotInput(
                cueBall: cue, targetBall: object, pocketIndex: pocket,
                velocity: Float(newPower), spinX: newSX, spinY: newSY,
                surfaceY: surfaceY, bankRails: rails
            )
            input.obstacles = obstacles
            return BankKickSolvePipeline.bankDraft(input: input, seedRails: rails,
                prediction: ShotPredictor.predict(input))
        }, receive: { [weak self] drafted, isLatest in
                let pred = drafted.prediction
                guard let self, self.adjustGeneration == gen, !self.isPlaying else { return }
                guard self.displayed.indices.contains(idx), self.currentIndex == idx else { return }
                if pred.hasFinalTableState {
                    self.adjustmentPreview = drafted
                    if !isLatest { self.drawSolution(drafted) }
                }
                guard isLatest else { return }
                self.isSolving = false
                self.isAdjustingSolution = false
                self.adjustmentIsValid = pred.hasFinalTableState
                guard self.displayed.indices.contains(idx), self.currentIndex == idx else { return }
                self.adjustmentDraft = drafted
                self.presentDisplayedSolution(drafted, power: newPower)
        })
    }

    func reset() {
        guard !isPlaying else { return }
        scene.cameraRig?.resetClothForNewBoard()
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        scene.railInventory.clear()
        // applyBallLayout 会隐藏全部非 cue/target 球 ⇒ 障碍球一并清场回库。
        placeBalls()
        onTableObstacleKeys = []
        selectedPocket = 0
        selectedCushions = nil
        currentCushions = 0
        currentIndex = 0
        invalidateSolve()
    }

    /// Display / strike path: draft overrides catalog at `currentIndex` (X6 same contract).
    var currentSolution: BankEngineSolution? {
        guard displayed.indices.contains(currentIndex) else { return nil }
        return adjustmentDraft ?? displayed[currentIndex]
    }

    /// Catalog entry at `currentIndex` (ignores draft) — for tests / immutability asserts.
    var catalogSolution: BankEngineSolution? {
        displayed.indices.contains(currentIndex) ? displayed[currentIndex] : nil
    }

    /// Present a catalog solution at `index`, clearing any fine-tune draft.
    private func showSolution(at index: Int) {
        guard displayed.indices.contains(index) else { return }
        adjustmentDraft = nil; adjustmentPreview = nil
        adjustmentIsValid = true
        currentIndex = index
        presentDisplayedSolution(displayed[index], power: catalogSolvePower)
    }

    /// Apply power/spin/trajectory from a solution (catalog or draft) without clearing draft.
    private func presentDisplayedSolution(_ sol: BankEngineSolution, power: Double) {
        adjustmentIsValid = sol.prediction.hasFinalTableState
        guard sol.prediction.hasFinalTableState else {
            currentRobustnessPercent = nil
            currentCushions = sol.cushions
            currentRailText = sol.railSequenceText
            hasSolution=false
            clearPath()
            scene.hideCueStick()
            simulationNotice="本次模拟未完成，请调整击球参数后重试"
            return
        }
        simulationNotice = BankKickValidity.bank(sol.prediction) ? nil
            : (sol.prediction.cuePocketed ? "母球落袋 · 可试打或重新调整"
                : "未完成翻袋 · 可试打或重新调整")
        isPresentingSolution = true
        reflectionPower = power
        spinX = Double(sol.spinX)
        spinY = Double(sol.spinY)
        isPresentingSolution = false
        hasSolution = true
        currentCushions = sol.cushions
        currentRailText = sol.railSequenceText
        currentCutAngle = Int((sol.prediction.cutAngleDeg ?? 0).rounded())
        currentDifficultyTier = sol.difficultyTier
        currentRobustnessPercent = sol.robustness.map { Int(($0 * 100).rounded()) }
        drawSolution(sol)
    }

    // MARK: - Status text（条 17.1/17.2/17.7：解描述 / 无解说明入 principal 副标题）

    /// 无解说明（含「暂无翻袋解」以便 UI 测试判定）。
    /// 贴库球形给出扎库语义提示——与求解门控 `maybePreReflectFrozenRailDeparture` 同口径。
    var noSolutionText: String {
        let frozen = scene.targetBallNodes.first.map {
            BankShotCalculator.isFrozenToAnyRail($0.position)
        } ?? false
        if frozen {
            if selectedCushions != nil {
                return "目标球贴库，该库数下无可行翻袋解（需先扎库弹出），换库数 / 袋口或移动球位"
            }
            return "目标球贴库，暂无可行翻袋解（贴库翻袋需先扎库弹出），换袋口或移动球位再试"
        }
        if selectedCushions != nil { return "该库数下无解，换库数 / 袋口或移动球位" }
        return "该袋暂无翻袋解，换袋口或移动球位再试"
    }

    /// principal 副标题文案：求解态 = 解读数 / 求解中 / 无解；自由态 = 首碰通称（替代原左下 pill）。
    var tableStatusIsReadout: Bool { simulationNotice == nil && mode == .free && freeAimContact != nil }

    var tableStatusText: String? {
        if let simulationNotice { return simulationNotice }
        if isPlaying || isDragging || isSolving { return nil }
        if mode == .free { return statusText }
        return hasSolution || !hasAttemptedSolve ? nil : noSolutionText
    }

    var statusText: String {
        if let simulationNotice { return simulationNotice }
        if mode == .free {
            if isPlaying { return "击球中…" }
            guard let c = freeAimContact else {
                return cameraMode == .perspective3D
                    ? "空杆 — 用刻度轮瞄准" : "空杆 — 拖动台面或刻度轮瞄准"
            }
            let name = BankKickFreePill.ballName(c.targetKey)
            let deg = Int(c.cutAngleDeg.rounded())
            let thick = AngleSceneCalculator.thicknessName(cutAngle: c.cutAngleDeg)
            return thick == "—" ? "首碰 \(name) · 切角 \(deg)°" : "首碰 \(name) · 切角 \(deg)° · \(thick)"
        }
        if isPlaying { return "演示中…" }
        if isDragging { return "拖动中" }
        if isSolving { return "真实物理求解中…" }
        guard hasAttemptedSolve else { return "摆好球后自动求解" }
        guard hasSolution, let sol = currentSolution else { return noSolutionText }
        var parts = ["解 \(currentIndex + 1)/\(solutionCount)", "\(currentCushions) 库"]
        if !currentRailText.isEmpty { parts.append(currentRailText) }
        parts.append("切角 \(currentCutAngle)°")
        parts.append(sol.spinLabel)
        return parts.joined(separator: " · ")
    }

    /// 球库点击在桌固定球（母球 / 黑 8）→ 桌上对应球放大脉冲提示位置（条 17.8）。
    func pulsePaletteBall(_ key: String) {
        let node: SCNNode? = key == PositionPlayBall.cueKey
            ? scene.cueBallNode
            : (key == freeTargetName ? scene.targetBallNodes.first : scene.allBallNodes[key])
        guard let node, !node.isHidden else { return }
        node.removeAction(forKey: "palettePulse")
        node.runAction(SCNAction.sequence([
            SCNAction.scale(by: 1.35, duration: 0.15),
            SCNAction.scale(by: 1.0 / 1.35, duration: 0.25)
        ]), forKey: "palettePulse")
    }

    private func drawCurrent() {
        guard let sol = currentSolution else {
            clearPath()
            scene.hideCueStick()
            return
        }
        presentDisplayedSolution(sol, power: adjustmentDraft == nil ? catalogSolvePower : reflectionPower)
    }

    // MARK: - Pocket highlight

    private func updatePocketHighlights(confirmsSelection: Bool = true) {
        scene.setPracticePocketRoles(current: mode == .solve ? selectedPocket : nil, next: nil)
    }

    // MARK: - Drawing

    /// Draw the solved route with the shared trajectory style and detail levels.
    private func drawSolution(_ sol: BankEngineSolution) {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        defer { finishGuideRefresh() }
        clearPath()
        guard let cue = scene.cueBallNode, !cue.isHidden else {
            scene.hideCueStick()
            return
        }
        let pred = sol.prediction
        guard pred.cuePath.count >= 2 || pred.objectPath.count >= 2 else {
            scene.hideCueStick()
            return
        }


        TrajectoryRenderer.draw(
            prediction: pred,
            options: .positionPlay,
            context: .init(
                prediction: pred,
                targetKey: freeTargetName,
                pocket: ShotIntent.pocketId(for: selectedPocket),
                surfaceY: scene.surfaceY,
                showGhost: true,
                showLines: !(cameraMode == .perspective3D && hides3DShotAssists)
            ),
            scene: scene,
            into: &pathNodes
        )

        // C2：求解画线同刻摆杆（与 `refreshFreeAim` 对齐）；aim + spinX 与出杆一致。
        let aim = pred.cueStrikeDirection
        scene.updateCueStick(
            cueBallPosition: CueStroke.strikePosition(
                cue: cue.position, aim: aim, spinX: Double(sol.spinX)
            ),
            aimDirection: aim, updatesCamera: !isAdjustingSolution
        )
    }

    private func clearPath() {
        scene.clearResultNodes(nodes: &pathNodes)
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()
    }
}


extension BankShotViewModel {
    typealias SavedBoard = SavedCushionBoard
    var savedBoard: SavedBoard? {
        guard !isPlaying, !isDragging else { return nil }
        if let pendingMemoryInput { return pendingMemoryInput }
        let aim = catalogSolution?.prediction.cueStrikeDirection
        return .init(target: selectedTargetKey ?? "_8", poses: captureBoard().poses.mapValues(SavedBallRest.init),
            free: mode == .free, pocket: selectedPocket, cushions: selectedCushions,
            direction: freeAimDir.map { [$0.x, $0.y, $0.z] }, power: reflectionPower,
            spinX: spinX, spinY: spinY, catalogPower: catalogSolvePower,
            catalogDirection: aim.map { [$0.x, $0.y, $0.z] })
    }
    func restoreSavedBoard(_ value: SavedBoard) throws {
        defer { resetTeachingCameraDecision() }
        try value.validate()
        let poses = try value.poses.mapValues { try $0.restored() }
        stopForDismissal()
        lastShot = nil; lastSolveUndo = nil; lastSolveSnapshot = nil
        canUndoShot = false; canPlaybackShot = false; canUndoSolve = false; canReplaySolve = false
        resumeAdjustment = false; resumeSolve = false
        isRestoringSolve = true
        mode = value.free ? .free : .solve
        applyBoard(.init(targetKey: value.target, poses: poses))
        selectedPocket = value.pocket ?? 0
        updatePocketHighlights(confirmsSelection: false)
        selectedCushions = value.cushions
        freeAimDir = value.direction.map { SCNVector3($0[0], $0[1], $0[2]) }
        reflectionPower = value.free || value.catalogDirection == nil ? value.power : value.catalogPower
        spinX = value.spinX; spinY = value.spinY
        invalidateSolve(automatically: false)
        pendingMemoryInput = value.free ? nil : value
        scene.railInventory.clear()
        isRestoringSolve = false; activitySuspended = false
        if value.free { refreshFreeAim() } else { scheduleAutomaticSolve() }
    }
    private func applyRememberedInput() {
        guard let input = pendingMemoryInput else { return }
        pendingMemoryInput = nil
        guard input.catalogDirection != nil else { return }
        guard let index = displayed.firstIndex(where: { input.matches($0.prediction.cueStrikeDirection) }) else {
            simulationNotice = "球形已恢复，原微调路线已失效，请选择当前解"
            return
        }
        showSolution(at: index)
        if abs(reflectionPower - input.power) > 0.0001 || abs(spinX - input.spinX) > 0.0001 || abs(spinY - input.spinY) > 0.0001 {
            adjustCurrentSolution(velocity: input.power, spinX: input.spinX, spinY: input.spinY)
        }
    }
    func resetRememberedBoard() {
        defer { resetTeachingCameraDecision() }
        stopForDismissal()
        lastShot = nil; lastSolveUndo = nil; lastSolveSnapshot = nil
        canUndoShot = false; canPlaybackShot = false; canUndoSolve = false; canReplaySolve = false
        resumeAdjustment = false; resumeSolve = false; pendingMemoryInput = nil
        isRestoringSolve = true
        mode = .solve; selectedCushions = nil; freeAimDir = nil
        reflectionPower = Double(CushionReflectionSettings.defaultPower); spinX = 0; spinY = 0
        reset()
        isRestoringSolve = false; activitySuspended = false
        scheduleAutomaticSolve()
    }
}
