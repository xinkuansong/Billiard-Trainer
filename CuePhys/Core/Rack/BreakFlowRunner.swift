import Foundation
import SceneKit
import SwiftUI
import Combine

/// 开球停稳后的增量结果。旧宿主可继续只消费 `BoardSnapshot`；每日清台用这些事实决定是否重开。
struct BreakOutcome {
    let board: BoardSnapshot
    let game: RackGame
    let seed: UInt64
    let pocketedKeys: [String]
    let cueScratched: Bool
    let terminalBallPocketed: Bool
    let settled: Bool
    var facts: ShotFacts? = nil
}

/// 内置开球流程（T-P18-47，设计稿 §3.3-⑨/§5-6）：球形生成器页下线后，其「摆架 →
/// 开球区拖母球 → 真实物理开球 → 散局就地落座」闭环下沉为可嵌入任意场景页的共享 runner。
///
/// 宿主契约（编排台 / 思路训练器 / 打一走二想三）：
/// 1. 宿主创建 runner 并 `rackUp()`（会清台摆架，宿主应先自存 `currentSnapshot()` 供取消恢复）；
/// 2. 开球模式期间把拖拽路由到 `draggableCue`/`dragBegan/Moved/Ended`，其余台面交互挂起；
/// 3. 主按钮调 `breakNow()`；停稳后 runner 回调 `onSettled(board)`，宿主 `loadBoard` 落座并销毁 runner；
/// 4. 取消调 `cancel()` 后由宿主恢复进场前球形。
///
/// 逻辑迁自 `RackGeneratorViewModel`（ADR-P17-01，WYSIWYG：废局只提示不筛选，「换一局」换 seed）。
@MainActor
final class BreakFlowRunner: ObservableObject {

    enum Phase: Equatable {
        /// 球架摆好、母球可拖、待开球。
        case racked
        /// 物理求解中（后台）。
        case computing
        /// 开球动画回放中。
        case breaking
        /// 已停稳待确认（仅 `autoDeliverOnSettle == false`）：可「重开」换局或「完成」落座。
        case settled
    }

    /// 内置开球可选玩法（Z7 玩法选择 sheet 选项，斯诺克不加——用户拍板）。
    static let gameOptions: [(title: String, game: RackGame)] = [
        ("中式八球", .chineseEightBall),
        ("9 球", .nineBall),
        ("6 球", .zhuifen(balls: 6)),
        ("5 球", .zhuifen(balls: 5)),
        ("4 球", .zhuifen(balls: 4)),
    ]

    /// 玩法显示名（顶部信息行 pill 用）。
    static func title(for game: RackGame) -> String {
        gameOptions.first(where: { $0.game == game })?.title ?? "\(game.ballCount) 球"
    }

    /// A page remembers the next rack independently of the active board.
    static func game(forBallCount count: Int) -> RackGame {
        gameOptions.first(where: { $0.game.ballCount == count })?.game ?? .chineseEightBall
    }

    static func gameSettingItems(selection: Binding<Int>, disabled: Bool = false) -> [DailyHUDMenuItem] {
        gameOptions.map { option in
            DailyHUDMenuItem(id: "break.game.\(option.game.ballCount)", title: option.title,
                selected: game(forBallCount: selection.wrappedValue) == option.game, disabled: disabled,
                action: { selection.wrappedValue = option.game.ballCount })
        }
    }

    /// Shared break-shot tuning, in m/s, across all break hosts.
    static let defaultBreakVelocity: Double = 10.0
    static let breakVelocityRange: ClosedRange<Double> = ShotTuning.velocityRange.lowerBound...10.0

    @Published private(set) var game: RackGame
    /// Restored by the host after it restores the pre-break board.
    let railsBeforeBreak: PocketRailSnapshot
    @Published private(set) var phase: Phase = .racked
    @Published private(set) var simulationFailure: EventDrivenEngine.Termination?
    @Published private(set) var statusText = "拖屏调方向 · 拖母球定开球点 · 点「开球」散局"

    /// Camera observation and shot aiming use separate controls in perspective mode.
    func statusText(isPerspective: Bool) -> String {
        if statusText == CueStrikeAccess.unavailableMessage { return statusText }
        if isPerspective && phase == .racked && simulationFailure == nil {
            return "瞄准轮调方向 · 2D摆开球点 · 点「开球」散局"
        }
        return statusText
    }

    /// Quiet hosts show actionable failures, not narration of the visible animation.
    var actionRequiredMessage: String? {
        if simulationFailure != nil || statusText == CueStrikeAccess.unavailableMessage { return statusText }
        return nil
    }

    /// 开球杆头速度 (m/s)：右侧力度柱绑定（G18）。默认 10.0，量程使用 `breakVelocityRange`。
    @Published var velocity: Double = BreakFlowRunner.defaultBreakVelocity

    /// 开球打点（接触点偏移/R，K7）：右侧迷你图 + `BTSpinPadOverlay` 绑定；`breakNow` 传入物理。
    @Published var spinX: Double = 0
    @Published var spinY: Double = 0

    /// 当前开球瞄准方向（XZ 单位向量，SceneKit 世界系）。nil 时以「锁顶球」兜底。
    /// G18：默认锁顶球，用户可拖屏（G13 相对语义）或左侧刻度轮调整。
    @Published private(set) var aimDir: SCNVector3?
    /// 用户是否手动调过瞄准。false = 自动锁顶球（母球移动即重瞄顶角）；一旦手动调过则固定方向。
    private var aimManuallyAdjusted = false

    private(set) var isMemoryDragging = false
    struct SavedInput: Codable, Equatable {
        let count: Int
        let seed: UInt64
        let cue: CanvasPoint
        let direction: [Float]?
        let manual: Bool
        let velocity, spinX, spinY: Double
        static func == (lhs:Self,rhs:Self)->Bool {
            lhs.count==rhs.count && lhs.seed==rhs.seed && lhs.cue.x==rhs.cue.x && lhs.cue.y==rhs.cue.y &&
            lhs.direction==rhs.direction && lhs.manual==rhs.manual && lhs.velocity==rhs.velocity &&
            lhs.spinX==rhs.spinX && lhs.spinY==rhs.spinY
        }
    }
    var savedInput: SavedInput? {
        guard phase == .racked, !isMemoryDragging, let cue = scene.cueBallNode else { return nil }
        let point = AngleSceneCalculator.sceneToNormalized(position: cue.position)
        return .init(count: game.ballCount, seed: seed, cue: .init(x: Double(point.x), y: Double(point.y)),
                     direction: aimDir.map { [$0.x, $0.y, $0.z] }, manual: aimManuallyAdjusted,
                     velocity: velocity, spinX: spinX, spinY: spinY)
    }
    func restoreInput(_ input: SavedInput) {
        scene.cueStick?.setBreakFinish(true)
        if let cue = scene.cueBallNode {
            let position = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: input.cue.x, y: input.cue.y), surfaceY: scene.surfaceY)
            dragMoved(node: cue, worldPosition: position)
        }
        velocity = input.velocity; spinX = input.spinX; spinY = input.spinY
        aimManuallyAdjusted = input.manual
        aimDir = input.direction.map { SCNVector3($0[0], $0[1], $0[2]) }
        drawAimLine()
    }

    /// 底部条主按钮是否显示为「完成」（仅手动交付宿主、且已停稳时）。
    var showsConfirm: Bool { phase == .settled && !autoDeliverOnSettle }

    /// Publish only committed inventories, never intermediate playback visibility.
    var onInventoryChanged: (() -> Void)?
    /// 停稳交付：散开球形（刮杆已补回开球区）。宿主负责 loadBoard + 销毁 runner。
    var onSettled: ((BoardSnapshot) -> Void)?
    /// 带开球事实的增量回调；不替代 `onSettled`，两者可独立使用。
    var onOutcomeSettled: ((BreakOutcome) -> Void)?

    /// 停稳后是否立即交付宿主。全 App 开球统一手动交付（K6 / D-v8-3a）：
    /// 停稳进 `.settled`，用户可「重开」换局或点「完成」手动送入击打阶段。
    /// 默认 `false`；仅测试或特殊宿主显式改回 `true`。
    var autoDeliverOnSettle = false
    /// `.settled` 阶段暂存的散局（等待「完成」交付）。
    private var settledBoard: BoardSnapshot? {
        didSet { if settledBoard != nil { onInventoryChanged?() } }
    }
    private var settledOutcome: BreakOutcome?

    var isBusy: Bool { phase == .computing || phase == .breaking }

    private unowned let scene: AngleTrainingScene
    private var rack: Rack
    /// 球架 seed（洗球号 + 球堆间距 jitter）。初值随机，避免每次进开球首局恒同（K6）。
    private(set) var seed: UInt64
    /// 最近一次 `breakNow` 传入模拟器的打点（单测用，证明非恒 0）。
    private(set) var lastBreakSpin: (x: Float, y: Float)?
    private var aimNodes: [SCNNode] = []
    /// Presentation only: the cue and shot direction remain available when guides are hidden.
    var showsAimAssist = true {
        didSet { if oldValue != showsAimAssist, phase == .racked { drawAimLine() } }
    }
    /// A host with its own strike model may reuse preparation without changing
    /// its explicit contact point/cue pose or cancelling another audio owner.
    var managesCuePresentation = true
    var managesPlaybackAudio = true
    private let breakQueue = DispatchQueue(label: "com.qiuji.break-flow", qos: .userInitiated)
    private var waitingForCueToHide = false
    private var breakGeneration = 0
    private var breakFinishTask: Task<Void, Never>?
    private var surfaceY: Float { scene.surfaceY }
    private var allKeys: [String] { [PositionPlayBall.cueKey] + rack.balls.map { $0.key } }

    /// - Parameter seed: 可选固定 seed（单测确定性）；nil = 随机初值（K6）。
    init(scene: AngleTrainingScene, game: RackGame, seed: UInt64? = nil) {
        self.scene = scene
        self.railsBeforeBreak = scene.railInventory.snapshot()
        self.game = game
        self.seed = seed ?? UInt64.random(in: 1...UInt64.max)
        self.rack = RackLayout.make(game, seed: self.seed, surfaceY: scene.surfaceY)
    }

    // MARK: - Rack

    /// Change the prepared rack in place, retaining host callbacks and the original restore snapshot.
    func selectGame(_ game: RackGame) {
        guard !isBusy, self.game != game else { return }
        self.game = game
        rackUp()
    }

    /// 清台摆架：按玩法 + 当前 seed 摆球架，母球落默认开球点，画锁顶球瞄准线。
    func rackUp() {
        simulationFailure = nil
        cancelPlayback()
        scene.cueStick?.setBreakFinish(true)
        scene.railInventory.clear()
        settledBoard = nil
        settledOutcome = nil
        rack = RackLayout.make(game, seed: seed, surfaceY: surfaceY)
        scene.hideAllBalls()
        for b in rack.balls { scene.showBall(key: b.key, scenePosition: b.position) }
        scene.showBall(key: PositionPlayBall.cueKey, scenePosition: rack.cue, cuePose: .reseat)
        onInventoryChanged?()
        phase = .racked
        statusText = "拖屏调方向 · 拖母球定开球点 · 点「开球」散局"
        // G18：每次摆架回到「自动锁顶球」默认瞄准（用户随后可拖屏/刻度轮微调）。
        aimManuallyAdjusted = false
        aimDir = BreakSimulator.aimAtApex(rack: rack, from: rack.cue)
        drawAimLine()
    }

    /// 当前生效的开球瞄准方向：用户调过则用 `aimDir`，否则实时锁顶球（随母球位置）。
    private func resolvedAim(cuePos: SCNVector3) -> SCNVector3 {
        aimDir ?? BreakSimulator.aimAtApex(rack: rack, from: cuePos)
    }

    // MARK: - Cue dragging

    var draggableCue: [SCNNode] {
        guard phase == .racked,
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else { return [] }
        return [cue]
    }

    func dragBegan(node: SCNNode) {
        guard phase == .racked else { return }
        objectWillChange.send()
        isMemoryDragging = true
        if scene.currentCameraMode == .perspective3D, node === scene.cueBallNode {
            scene.cameraRig?.beginP01CueDrag(at: node.simdPosition)
        }
        TableBallPulse.beginDrag(node)
    }

    func dragMoved(node: SCNNode, worldPosition: SCNVector3) {
        guard phase == .racked else { return }
        node.position = clampToBreakBox(worldPosition)
        // 未手动调向时，母球移动即重锁顶球（默认瞄准跟随开球点）；已手动调向则保持绝对方向。
        if !aimManuallyAdjusted {
            aimDir = BreakSimulator.aimAtApex(rack: rack, from: node.position)
        }
        drawAimLine()
    }

    // MARK: - Aim adjustment（G18：开放瞄准方向，遵循 G13 相对调整语义）

    /// 相对微调开球瞄准方向：`delta > 0` = 屏幕顺时针（向右）旋转。
    /// 台面空白处拖屏（`onAimNudged`，绕母球公转增益）与左缘刻度轮（`BTAimWheel`）共用本入口，
    /// 均为对**当前**方向的增量旋转（第一落点只选中不转向由手势层保证，见 `AngleSceneView`）。
    func nudgeAim(byDegrees delta: Float) {
        guard phase == .racked, delta.isFinite, delta != 0 else { return }
        let cuePos = scene.allBallNodes[PositionPlayBall.cueKey]?.position ?? rack.cue
        let base = resolvedAim(cuePos: cuePos)
        aimDir = AngleSceneCalculator.rotatedAim(base, byDegrees: delta)
        aimManuallyAdjusted = true
        drawAimLine()
    }

    func dragEnded(node: SCNNode) {
        guard phase == .racked else { return }
        isMemoryDragging = false
        objectWillChange.send()
        TableBallPulse.endDrag(node)
        drawAimLine()
        if node === scene.cueBallNode, let rig = scene.cameraRig, rig.isHoldingP01CueDrag {
            rig.endP01CueDrag(at: node.simdPosition, animated: !UIAccessibility.isReduceMotionEnabled)
        }
    }

    /// v23 W2：瞄准轮毫米口径增益（°/pt）——杠杆臂 = 母球→首碰球（通常为球堆顶球）。
    var aimWheelDegreesPerPoint: Float {
        let cuePos = scene.allBallNodes[PositionPlayBall.cueKey]?.position ?? rack.cue
        let balls = rack.balls.enumerated().map { (key: "rack\($0.offset)", pos: $0.element.position) }
        guard let lever = AngleSceneCalculator.aimLeverMeters(
            cue: cuePos, dir: resolvedAim(cuePos: cuePos), balls: balls
        ) else { return AimWheelGain.defaultDegreesPerPoint }
        return AimWheelGain.degreesPerPoint(distanceMeters: lever)
    }

    /// 母球钳在开球区（厨房半区）并避开袋口。
    private func clampToBreakBox(_ pos: SCNVector3) -> SCNVector3 {
        let r = AngleSceneCalculator.ballRadius
        let halfL = AngleSceneCalculator.innerLength / 2
        let halfW = AngleSceneCalculator.innerWidth / 2
        let headLine = AngleSceneCalculator.innerLength / 4
        var p = AngleSceneCalculator.clampAwayFromPockets(pos, surfaceY: surfaceY)
        p.x = max(headLine, min(halfL - r, p.x))
        p.z = max(-halfW + r, min(halfW - r, p.z))
        return SCNVector3(p.x, surfaceY + r, p.z)
    }

    // MARK: - Aim line（K8：接 AimLineGeometry；接触→停球面 + 红点，否则延伸库边）

    /// 顶球世界坐标（与 `BreakSimulator.aimAtApex` 一致：x 最大者）。
    private var apexBallPosition: SCNVector3? {
        rack.balls.max { $0.position.x < $1.position.x }?.position
    }

    private func drawAimLine() {
        scene.clearResultNodes(nodes: &aimNodes)
        guard phase == .racked,
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else {
            if managesCuePresentation { scene.hideCueStick() }
            return
        }
        // 坐标契约（SceneKit 水平面 X–Z，Y 朝上）→ AimLineGeometry 平面点：x→x、z→y。
        let dir = resolvedAim(cuePos: cue.position)
        if managesCuePresentation {
            if let point = scene.correctedCueSpin(aim: dir, spinX: spinX, spinY: spinY) {
                spinX = point.x; spinY = point.y
            }
            scene.updateCueStick(
                cueBallPosition: CueStroke.strikePosition(cue: cue.position, aim: dir, spinX: spinX, spinY: spinY),
                aimDirection: dir
            )
        }
        if scene.currentCameraMode == .perspective3D, let rig = scene.cameraRig,
           rig.p01Snapshot?.state.watchingBreak == true {
            rig.enterPlayerView(.thirdPerson, cue: cue.position, aim: dir, resetThirdPerson: true)
        }
        guard showsAimAssist else { return }
        let y = cue.position.y
        let railEnd = AngleSceneCalculator.rayToInnerRail(from: cue.position, dir: dir)
        let forward: SCNVector3
        if let apex = apexBallPosition {
            let res = AimLineGeometry.resolve(
                cue: CGPoint(x: CGFloat(cue.position.x), y: CGFloat(cue.position.z)),
                dir: CGPoint(x: CGFloat(dir.x), y: CGFloat(dir.z)),
                target: CGPoint(x: CGFloat(apex.x), y: CGFloat(apex.z)),
                ballRadius: CGFloat(AngleSceneCalculator.ballRadius),
                railEnd: CGPoint(x: CGFloat(railEnd.x), y: CGFloat(railEnd.z)))
            forward = SCNVector3(Float(res.lineEnd.x), y, Float(res.lineEnd.y))
            if res.touchesBall {
                // 球上红色瞄准点 = 垂足（G1 / Q7.1）；线终点已是球面第一交点。
                let foot = SCNVector3(Float(res.aimPoint.x), y, Float(res.aimPoint.y))
                aimNodes.append(scene.addAimPointMarker(at: foot,
                                                        color: TrajectoryStyle.aimPointColor))
            }
        } else {
            forward = railEnd
        }
        aimNodes.append(scene.addLine(from: cue.position, to: forward,
                                      color: TrajectoryStyle.TrainingAssist.aimLine,
                                      radius: scene.trajectoryWidths.mainRadius, placement: .table))
        let tail = SCNVector3(cue.position.x - dir.x * AngleSceneCalculator.ballRadius * 2,
                              cue.position.y,
                              cue.position.z - dir.z * AngleSceneCalculator.ballRadius * 2)
        aimNodes.append(scene.addLine(from: tail, to: cue.position,
                                      color: TrajectoryStyle.contactColor.withAlphaComponent(0.85),
                                      radius: scene.trajectoryWidths.mainRadius))
    }

    // MARK: - Break

    private var lifecycleSuspended = false
    private var interruptedRack: [String: BallRestState] = [:]
    private var interruptedRails = PocketRailSnapshot()

    /// A background transition is not a request to abandon the user's rack.
    func suspendActivity() {
        isMemoryDragging = false
        guard !lifecycleSuspended else { return }
        lifecycleSuspended = true
        let interrupted = isBusy
        cancelPlayback(stopAudio: phase == .breaking)
        if interrupted {
            for (key, rest) in interruptedRack {
                scene.showBall(key: key, scenePosition: rest.position, cuePose: .unchanged)
                if let node = scene.allBallNodes[key] { BallSpinIntegrator.applyPose(node, rest.orientation) }
            }
            scene.railInventory.restore(interruptedRails)
            phase = .racked
            statusText = "开球已暂停 · 保留原球形与参数"
        }
    }

    func resumeActivity() {
        guard lifecycleSuspended else { return }
        lifecycleSuspended = false
        if phase == .racked { drawAimLine() }
    }

    /// Called only after physical strike eligibility is established, before any
    /// simulation or shot state mutates. Other break consumers need no gate.
    var authorizeStrike: (() -> Bool)?
    var onBeforeShot: (() -> Void)?

    func breakNow() {
        guard !lifecycleSuspended, phase == .racked, scene.cameraRig?.isHoldingP01CueDrag != true,
              let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden else { return }
        let cuePos = cueNode.position
        let theRack = rack
        // G18：无隐藏随机塞；用户可控打点（K7）+ 瞄准 + 力度；球堆间距仍由 seed jitter。
        let aim = resolvedAim(cuePos: cuePos)
        let power = Float(velocity)
        if let point = scene.correctedCueSpin(aim: aim, spinX: spinX, spinY: spinY) {
            spinX = point.x; spinY = point.y
        }
        guard scene.permitsCueStrike(aim:aim,spinX:spinX,spinY:spinY) else {
            statusText = CueStrikeAccess.unavailableMessage
            return
        }
        guard authorizeStrike?() ?? true else { return }
        onBeforeShot?()
        let sx = Float(spinX), sy = Float(spinY)
        lastBreakSpin = (sx, sy)
        breakGeneration += 1
        let gen = breakGeneration
        interruptedRack = Dictionary(uniqueKeysWithValues: allKeys.compactMap { key in
            guard let node = scene.allBallNodes[key], !node.isHidden else { return nil }
            return (key, BallRestState(node: node))
        })
        interruptedRails = scene.railInventory.snapshot()
        phase = .computing
        statusText = "开球计算中…"
        scene.clearResultNodes(nodes: &aimNodes)
        // Keep the addressed cue visible while computing, then hand it directly
        // to runCueStroke. Prediction latency must not create a hide/show gap.

        #if DEBUG
        let diagnosticInput = "seed=\(seed) game=\(game) surfaceY=\(surfaceY) cue=\(cuePos.x),\(cuePos.y),\(cuePos.z) aim=\(aim.x),\(aim.y),\(aim.z) power=\(power) spin=\(sx),\(sy)"
        NSLog("%@", "[W09 break begin] \(diagnosticInput)")
        #endif
        breakQueue.async { [weak self] in
            let result = BreakSimulator.breakShot(
                rack: theRack, cuePosition: cuePos, aimDirection: aim, power: power,
                spinX: sx, spinY: sy)
            #if DEBUG
            NSLog("%@", "[W09 break end] \(diagnosticInput) termination=\(result.termination) duration=\(result.recorder.duration)")
            #endif
            DispatchQueue.main.async {
                guard let self, self.breakGeneration == gen, self.phase == .computing else { return }
                self.startPlayback(result)
            }
        }
    }

    /// Validate before cue motion: an incomplete board must never be delivered.
    @discardableResult
    func acceptCompletedSimulation(_ result: BreakResult) -> Bool {
        guard result.settled else {
            simulationFailure = result.termination
            phase = .racked
            settledBoard = nil
            settledOutcome = nil
            drawAimLine()
            statusText = "本次开球模拟未完成，请调整击球参数后重试"
            return false
        }
        simulationFailure = nil
        return true
    }

    private func startPlayback(_ result: BreakResult) {
        guard acceptCompletedSimulation(result) else { return }
        phase = .breaking
        guard let cueNode = scene.allBallNodes[PositionPlayBall.cueKey], !cueNode.isHidden else {
            runBreakMotion(result)
            if scene.currentCameraMode == .perspective3D { scene.cameraRig?.watchP01Break() }
            return
        }
        statusText = "运杆…"
        let aim = resolvedAim(cuePos: cueNode.position)
        let strikePos = CueStroke.strikePosition(cue: cueNode.position, aim: aim, spinX: spinX, spinY: spinY)
        let generation = breakGeneration
        waitingForCueToHide = scene.currentCameraMode == .perspective3D && scene.cameraRig?.p01AnchoredTransitions == true
        let onHidden: (() -> Void)? = waitingForCueToHide ? { [weak self] in
            guard let self, self.breakGeneration == generation, self.phase == .breaking else { return }
            self.waitingForCueToHide = false
            if self.scene.currentCameraMode == .perspective3D { self.scene.cameraRig?.watchP01Break() }
        } : nil
        scene.runCueStroke(strikePosition: strikePos, aim: aim,
                           onCueHidden: onHidden, velocity: Float(velocity)) { [weak self] in
            guard let self, self.breakGeneration == generation, self.phase == .breaking else { return }
            self.runBreakMotion(result)
        }
    }

    // A removed action can still be finishing a render-thread write.
    // Drain that callback before handing the same nodes to a new rack.
    private var breakPlayback: TrajectoryPlayback?

    private func retireBreakPlayback() {
        breakPlayback?.cancelFrameWrites()
        breakPlayback = nil
    }

    private func runBreakMotion(_ result: BreakResult) {
        statusText = "开球中…"
        let playback = TrajectoryPlayback(recorder: result.recorder,
                                          surfaceY: surfaceY + AngleSceneCalculator.ballRadius,
                                          railInventory: scene.railInventory,
                                          cancellableFrameWrites: TableRenderBaseline.enabled)
        if TableRenderBaseline.enabled { breakPlayback = playback }
        let spinTail = playback.finalBreakSpinTail()
        let generation = breakGeneration
        var finishesWithSpin = false
        for key in allKeys {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            let tail = key == spinTail?.ballName ? spinTail : nil
            if let action = playback.action(for: node, ballName: key, removeOnPocket: false, breakSpinTail: tail) {
                if tail != nil {
                    finishesWithSpin = true
                    let finish: @MainActor @Sendable () -> Void = { [weak self] in
                        guard let self, self.breakGeneration == generation else { return }
                        self.finishBreak(result)
                    }
                    node.runAction(action) { Task { @MainActor in finish() } }
                } else {
                    node.runAction(action)
                }
            }
        }
        ShotAudioScheduler.shared.play(recorder: result.recorder, cueSpeed: Float(velocity))
        if finishesWithSpin { return }
        // G15：开球收尾等到引擎自然静止（不做 0.07 感知截断），球停止前无最后一跳/瞬移。
        let settle = playback.duration
        let tail: TimeInterval = result.pocketed.isEmpty ? 0.15
            : TrajectoryPlayback.pocketSettleDuration + 0.15
        let finishAfter = max(0.05, TimeInterval(settle) + tail)
        breakFinishTask?.cancel()
        breakFinishTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(finishAfter * 1_000_000_000))
            guard !Task.isCancelled else { return }
            self?.finishBreak(result)
        }
    }

    /// 收尾：进袋球离场、存活球钉终点、刮杆补回开球区，然后把散开板交付宿主。
    private func finishBreak(_ result: BreakResult) {
        guard phase == .breaking else { return }
        // A low-power break can settle before the cue fades or the pullback finishes.
        if isWaitingForBreakCamera {
            let generation = breakGeneration
            breakFinishTask = Task { @MainActor [weak self] in
                while self?.breakGeneration == generation && self?.isWaitingForBreakCamera == true {
                    do { try await Task.sleep(for: .milliseconds(16)) } catch { return }
                }
                guard let self, self.breakGeneration == generation else { return }
                self.finishBreak(result)
            }
            return
        }
        retireBreakPlayback()
        scene.railInventory.finishPlayback()
        for key in allKeys { if let node = scene.allBallNodes[key] { TableBallPulse.restore(node); node.removeAllActions() } }
        for key in result.pocketed { scene.hideBall(key: key) }

        var board = result.board
        for (key, pt) in board.onTable {
            let pos = AngleSceneCalculator.normalizedToScene(
                point: CGPoint(x: pt.x, y: pt.y), surfaceY: surfaceY)
            // 散局落定：保留回放终态朝向；刮杆补点另走 reseat。
            scene.showBall(key: key, scenePosition: pos, cuePose: .unchanged)
        }
        if result.cueScratched {
            scene.showBall(key: PositionPlayBall.cueKey, scenePosition: rack.cue,
                           cuePose: .reseat)
            let c = AngleSceneCalculator.sceneToNormalized(position: rack.cue)
            board.onTable[PositionPlayBall.cueKey] = CanvasPoint(x: Double(c.x), y: Double(c.y))
        }
        let terminalKey = game == .chineseEightBall ? "_8" : "_9"
        let outcome = BreakOutcome(
            board: board,
            game: game,
            seed: seed,
            pocketedKeys: result.pocketed,
            cueScratched: result.cueScratched,
            terminalBallPocketed: result.pocketed.contains(terminalKey),
            settled: result.settled,
            facts: result.facts
        )
        scene.cueStick?.setBreakFinish(false)
        if autoDeliverOnSettle {
            statusText = settledHint(result)
            deliver(outcome)
        } else {
            // 条 15.8/15.9：停稳不自动进击打阶段——「重开」换局 / 「完成」手动交付。
            settledBoard = board
            settledOutcome = outcome
            phase = .settled
            statusText = settledHint(result) + " · 点「完成」进入击打，或「重开」换局"
        }
    }

    /// 「重开」（G18 统一：合并原「换一局」+「重开」为单一语义）：换 seed 重摆——
    /// 重新洗球号 + 重新扰动球堆间距（`RackLayout` jitter）。`.racked` 与 `.settled` 均可用。
    func reRack() {
        guard phase == .settled || phase == .racked else { return }
        seed &+= 1
        rackUp()
    }

    /// 「完成」（条 15.9）：把停稳散局交付宿主，进入击打阶段。
    func confirmSettled() {
        guard phase == .settled, let outcome = settledOutcome else { return }
        settledBoard = nil
        settledOutcome = nil
        deliver(outcome)
    }

    /// 测试缝：跳过物理回放，直接走停稳交付分支（与 `finishBreak` 交付语义一致）。
    func applySettledBoardForTesting(_ board: BoardSnapshot,
                                     pocketedKeys: [String] = [],
                                     cueScratched: Bool = false,
                                     settled: Bool = true) {
        // finishBreak normally leaves this exact board visible before calling the host.
        for key in scene.visibleBalls().keys where board.onTable[key] == nil {
            scene.hideBall(key: key)
        }
        for (key, pt) in board.onTable {
            let pos = AngleSceneCalculator.normalizedToScene(
                point: CGPoint(x: pt.x, y: pt.y), surfaceY: surfaceY)
            scene.showBall(key: key, scenePosition: pos, cuePose: .unchanged)
        }
        let terminalKey = game == .chineseEightBall ? "_8" : "_9"
        let outcome = BreakOutcome(
            board: board,
            game: game,
            seed: seed,
            pocketedKeys: pocketedKeys,
            cueScratched: cueScratched,
            terminalBallPocketed: pocketedKeys.contains(terminalKey),
            settled: settled,
            facts: ShotFacts(firstContactKey: "_1", pocketedKeys: pocketedKeys.filter { $0 != PositionPlayBall.cueKey },
                cuePocketed: cueScratched, railOrPocketAfterContact: true,
                tableKeysBefore: Set(rack.balls.map(\.key)), railContactKeys: ["_1", "_2", "_3", "_9"])
        )
        scene.cueStick?.setBreakFinish(false)
        if autoDeliverOnSettle {
            statusText = "已停稳"
            deliver(outcome)
        } else {
            settledBoard = board
            settledOutcome = outcome
            phase = .settled
            statusText = "已停稳 · 点「完成」进入击打，或「重开」换局"
        }
    }

    private func deliver(_ outcome: BreakOutcome) {
        onSettled?(outcome.board)
        onOutcomeSettled?(outcome)
    }

    /// 取消开球模式：停动画、清瞄准线。桌面恢复由宿主负责（回填进场前球形）。
    func cancel() {
        cancelPlayback()
        scene.clearResultNodes(nodes: &aimNodes)
        scene.hideCueStick()
        scene.cueStick?.setBreakFinish(false)
    }

    private var isWaitingForBreakCamera: Bool {
        guard scene.currentCameraMode == .perspective3D, let rig = scene.cameraRig,
              rig.p01AnchoredTransitions, !rig.temporaryTopDownActive else { return false }
        return waitingForCueToHide || (rig.isTransitioning && rig.p01Snapshot?.state.watchingBreak == true)
    }

    private func cancelPlayback(stopAudio: Bool = true) {
        retireBreakPlayback()
        waitingForCueToHide = false
        if let rig = scene.cameraRig, rig.isHoldingP01CueDrag {
            rig.suspendP01Motion()
            isMemoryDragging = false
        }
        if stopAudio && managesPlaybackAudio { ShotAudioScheduler.shared.cancel() }
        breakGeneration += 1
        scene.hideCueStick()
        breakFinishTask?.cancel()
        breakFinishTask = nil
        scene.railInventory.cancelPlayback()
        for key in allKeys { if let node = scene.allBallNodes[key] { TableBallPulse.restore(node); node.removeAllActions() } }
    }

    private func settledHint(_ result: BreakResult) -> String {
        if result.eightOnBreak { return "8 号开球落袋（按规则废局）· 可换一局重开" }
        if result.cueScratched { return "母球进袋（刮杆）· 已补回开球区" }
        return "已停稳"
    }
}

// MARK: - 开球模式底部条（四宿主唯一共享条，K6/G18：取消 / 重开 / 开球|完成）
//
// 全 App 开球统一手动交付（D-v8-3a）：Silu / PlanThree / Composer / FreePlay。
// 按钮语义（问题集合 v5·G18-5 + v8·K6）：
// - **取消**：退出开球模式，宿主恢复进场前球形（恒在最左）。
// - **重开**：换 seed 重摆（重洗球号 + 重扰球堆间距），`.racked`/`.settled` 均可用。
// - **主按钮**：已停稳（`showsConfirm`）⇒「完成」交付击打；否则 ⇒「开球」。
// 「重开」与「完成」位置：完成在最右主位、重开在其左。

struct BreakControlBar: View {
    @Environment(\.cueLanguage) private var language
    @ObservedObject var runner: BreakFlowRunner
    var showsCancel = true
    var onRerack: (() -> Void)? = nil
    let onCancel: () -> Void

    var body: some View {
        HStack(spacing: Spacing.md) {
            if showsCancel {
                Button(language.text(.layoutCancel)) { onCancel() }
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(.white.opacity(0.8))
                .padding(.horizontal, Spacing.lg)
                .frame(height: 42)
                .background(Color.white.opacity(0.10), in: Capsule())
                .buttonStyle(.plain)
                .disabled(runner.isBusy)
            }

            Spacer(minLength: 0)

            // 重开（次级）：换 seed 重摆——恒显（racked/settled 均可）。
            Button {
                if let onRerack { onRerack() } else { runner.reRack() }
            } label: {
                Label(language.text(.spatialRackShort), systemImage: "arrow.2.squarepath")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white)
                    .padding(.horizontal, Spacing.lg)
                    .frame(height: 42)
                    .background(Color.white.opacity(0.14), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(runner.isBusy)
            .accessibilityIdentifier("break.rerack")

            // 主按钮（最右）：停稳待手动交付 ⇒ 「完成」；否则 ⇒ 「开球」。
            if runner.showsConfirm {
                Button {
                    runner.confirmSettled()
                } label: {
                    Text(language.text(.layoutFinish))
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)
                        .frame(width: 92, height: 42)
                        .background(Color.btPrimary, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("break.confirm")
            } else {
                Button {
                    runner.breakNow()
                } label: {
                    HStack(spacing: 5) {
                        CueStickShape().frame(width: 15, height: 15).foregroundStyle(.white)
                        Text(language.text(runner.isBusy ? .layoutBreaking : .layoutBreak))
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 92, height: 42)
                    .background(runner.isBusy ? Color.btPrimary.opacity(0.3) : Color.btPrimary,
                                in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(runner.isBusy)
                .accessibilityIdentifier("break.strike")
            }
        }
        .padding(.horizontal, Spacing.lg)
        .padding(.vertical, 12)
    }
}

// MARK: - 开球模式贴边仪表（四宿主共享，G18/V6）
//
// 左侧瞄准刻度轮（`BTAimWheel`，G13 相对调瞄）+ 右侧力度柱（`BTShotInstrumentColumn`，默认 10 m/s）。
// 遵循既有 `ShotStageProxy` 贴边标准（G4/G5/G7：右缘/左缘贴球桌、同底）。宿主开球模式统一叠加，
// 避免逐页复制开球控件逻辑（单一真源）。

struct BreakInstrumentsOverlay: View {
    @ObservedObject var runner: BreakFlowRunner
    let proxy: ShotStageProxy
    let scene: AngleTrainingScene
    let projector: TableProjector
    var isPerspective = false
    @State private var showSpinPad = false

    var body: some View {
        // 铺满 stage（origin 左上），使内部 `.position` 与球桌矩形同一坐标系 ⇒ 两竖条严格同底（G5）。
        ZStack(alignment: .topLeading) {
            if proxy.isValid {
                // 仅摆架待开球（`.racked`）时可调；计算/回放/停稳期禁用（避免中途改参）。
                let editable = runner.phase == .racked
                let wf = isPerspective ? ShotPerspectiveLayout(sceneSize: proxy.sceneSize).aimWheelFrame : proxy.aimWheelFrame()
                BTAimWheel(
                    onNudge: { runner.nudgeAim(byDegrees: $0) },
                    degreesPerPoint: runner.aimWheelDegreesPerPoint,
                    degreeHapticEnabled: false
                )
                    .frame(width: wf.width, height: wf.height)
                    .position(x: wf.midX, y: wf.midY)
                    .allowsHitTesting(editable)
                    .disabled(!editable)
                    .opacity(editable ? 1 : 0.5)

                let inf = isPerspective ? ShotPerspectiveLayout(sceneSize: proxy.sceneSize).instrumentFrame : proxy.instrumentFrame()
                BTShotInstrumentColumn(
                    spinX: runner.spinX, spinY: runner.spinY,
                    onSpinTap: { showSpinPad = true },
                    velocity: $runner.velocity,
                    range: BreakFlowRunner.breakVelocityRange,
                    isDisabled: !editable
                )
                .frame(width: inf.width, height: inf.height)
                .position(x: inf.midX, y: inf.midY)
            }

            if isPerspective && !showSpinPad {
                ShotSceneCameraButtons(scene: scene, aim: runner.aimDir,
                    isEnabled: runner.phase == .racked) { showSpinPad = false }
                    .btStageFrame(ShotPerspectiveLayout(sceneSize: proxy.sceneSize).instrumentFrame)
                    .offset(x: -52)
            }

            // K7：开球打点盘（抄 FreePlay 非开球态范例；绑定 runner.spin*）。
            if showSpinPad {
                BTProjectedSpinPadOverlay(spinX: $runner.spinX, spinY: $runner.spinY,
                                 scene: scene, projector: projector,
                                 onClose: { showSpinPad = false })
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(20)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .animation(BTMotion.springPanel, value: showSpinPad)
        .onChange(of: isPerspective) { _, _ in showSpinPad = false }
        .onChange(of: runner.phase) { _, phase in
            // 离开摆架态（开球中/停稳）自动收起打点盘，避免挡住「完成/重开」。
            if phase != .racked { showSpinPad = false }
        }
    }
}

// MARK: - Z7 玩法选择 sheet（暗材质，§1.6/§4-5）
//
// C32：原 `BreakEntryTile`（球库行首开球块）零消费死代码已删；开球入口统一 `BTBreakSideButton`。

/// 内置开球的玩法选择浮出层：选中即开始摆架。
struct BreakGamePickerSheet: View {
    @Environment(\.cueLanguage) private var language
    let onSelect: (RackGame) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.lg) {
            Text(language.text(.tableBreakGame))
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.btPrimary)

            ForEach(Array(BreakFlowRunner.gameOptions.enumerated()), id: \.offset) { _, option in
                Button {
                    dismiss()
                    onSelect(option.game)
                } label: {
                    HStack {
                        Text(option.game.hudTitle(in: language))
                            .font(.system(size: 15, weight: .semibold, design: .rounded))
                            .foregroundStyle(.white)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.35))
                    }
                    .padding(.horizontal, Spacing.lg)
                    .padding(.vertical, 12)
                    .background(Color.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("break.game.\(option.game.ballCount)")
            }

            Text(language.text(.dailyRuleBreakHelp)).fixedSize(horizontal: false, vertical: true)
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.45))
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Color(white: 0.09).ignoresSafeArea())
        .environment(\.colorScheme, .dark)
    }
}

extension BreakFlowRunner.SavedInput {
    func validate() throws {
        guard ((2...10).contains(count) || count == 15), cue.x.isFinite, cue.y.isFinite,
              (0...1).contains(cue.x), (0...0.5).contains(cue.y),
              direction.map({ $0.count == 3 && $0.allSatisfy(\.isFinite) }) ?? true,
              velocity.isFinite, spinX.isFinite, spinY.isFinite else { throw CocoaError(.coderReadCorrupt) }
    }
}
