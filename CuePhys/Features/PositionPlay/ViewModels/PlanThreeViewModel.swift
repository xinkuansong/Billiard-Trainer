import Foundation
import SceneKit
import SwiftUI
import Combine

// MARK: - Roles

/// 「打一走二想三」计划的五个角色，按引导填充顺序排列。
enum PlanThreeRole: Int, CaseIterable, Codable {
    case ball1, pocket1, ball2, pocket2, ball3

    var isBall: Bool { self == .ball1 || self == .ball2 || self == .ball3 }
    var isPocket: Bool { self == .pocket1 || self == .pocket2 }

    static let order: [PlanThreeRole] = [.ball1, .pocket1, .ball2, .pocket2, .ball3]
}

// MARK: - Sector (pure geometry)

/// 二号球的「白球停球扇形」——纯几何引导区（不反解、不跑物理）。
/// `inner`/`outer` 沿切角 5°→20° 取样的内外弧端点（场景 XZ，y 已抬到台面上方）。
struct PlanThreeSector {
    let inner: [SCNVector3]
    let outer: [SCNVector3]
    var isValid: Bool { inner.count >= 2 && inner.count == outer.count }
}

enum PlanThreeSectorSolver {
    /// 「正角度」区间（度）：用户拍板 5–20°。
    static let cutMinDeg: Float = 5
    static let cutMaxDeg: Float = 20
    /// 停球点距假想球的最近/最远距离（米）。
    static let sMin: Float = 0.11
    static let sMax: Float = 0.55
    /// 离库余量（米，含球半径外的净空）。
    static let railMargin: Float = 0.10
    static let samples = 14

    private static func rotate(_ x: Float, _ z: Float, byDeg deg: Float) -> (Float, Float) {
        let r = deg * .pi / 180
        return (x * cosf(r) - z * sinf(r), x * sinf(r) + z * cosf(r))
    }

    /// 生成扇形：`ball3 == nil` → 两侧完整扇形；否则收缩到朝三号那一侧。
    /// `aim2` = 二号球→二号袋的有效进球点。
    static func compute(ball2 t2: SCNVector3, aim2: SCNVector3,
                        ball3: SCNVector3?, surfaceY: Float) -> [PlanThreeSector] {
        let ux0 = aim2.x - t2.x, uz0 = aim2.z - t2.z
        let ulen = sqrtf(ux0 * ux0 + uz0 * uz0)
        guard ulen > 1e-5 else { return [] }
        let ux = ux0 / ulen, uz = uz0 / ulen

        let r = AngleSceneCalculator.ballRadius
        let gx = t2.x - 2 * r * ux, gz = t2.z - 2 * r * uz   // 假想球

        guard let t3 = ball3 else {
            // 无三号：两侧各一片。
            return [+1, -1].compactMap { buildSector(sign: $0, ux: ux, uz: uz, gx: gx, gz: gz, surfaceY: surfaceY) }
        }

        // 有三号：按「分离切线·朝三号」点积取大侧（不脑算手性）。
        let sign = preferredSide(ux: ux, uz: uz, ball2: t2, ball3: t3)
        return [buildSector(sign: sign, ux: ux, uz: uz, gx: gx, gz: gz, surfaceY: surfaceY)].compactMap { $0 }
    }

    /// 朝三号那一侧的符号（+1/−1）：把中值切角方向对 u 的横向分量投影到「t2→t3」方向，取大者。
    /// `compute`（视觉多段）与 `defaultRegion`（求解 SDF）共用，确保视觉扇形与求解扇形同侧（单一真源）。
    static func preferredSide(ux: Float, uz: Float, ball2 t2: SCNVector3, ball3 t3: SCNVector3) -> Float {
        var wx = t3.x - t2.x, wz = t3.z - t2.z
        let wlen = sqrtf(wx * wx + wz * wz)
        guard wlen > 1e-5 else { return 1 }
        wx /= wlen; wz /= wlen
        func score(sign: Float) -> Float {
            let mid = (cutMinDeg + cutMaxDeg) / 2
            let (dx, dz) = rotate(ux, uz, byDeg: sign * mid)
            let dot = dx * ux + dz * uz
            let px = dx - dot * ux, pz = dz - dot * uz
            let plen = sqrtf(px * px + pz * pz)
            guard plen > 1e-6 else { return -2 }
            return (px / plen) * wx + (pz / plen) * wz
        }
        return score(sign: 1) >= score(sign: -1) ? 1 : -1
    }

    /// 求解用**默认落区**（Q15.1）：把视觉扇形的**真实几何**打包为 `SolveRegion.sector`。
    ///
    /// 与视觉 `compute` 同源同参（同顶点=②假想球、同半径带 [sMin, sMax]、同角域 5°→20°、同朝③侧选择）。
    /// - 顶点 `apex` = ②号球假想球位 `t2 − 2R·u`（u = ②→②有效进球点单位向量）。
    /// - 停点方向 bearing = `bearing(u) + π + sign·θ`，θ∈[5°,20°]（母球从假想球外侧退出的方向）。
    /// - 无③号 → 两侧两个角区间；有③号 → 朝③单侧一个角区间。
    /// 半径带用**米**（sMin/sMax 物理停球距离，不做归一化）；视觉 `compute` 额外按库边裁剪多段折线，
    /// 求解 SDF 用未裁剪的解析环形扇区（台面外的点物理上母球到不了，故不影响可行解，且更忠实几何）。
    static func defaultRegion(ball2 t2: SCNVector3, aim2: SCNVector3,
                              ball3: SCNVector3?, surfaceY: Float) -> SolveRegion? {
        let ux0 = aim2.x - t2.x, uz0 = aim2.z - t2.z
        let ulen = sqrtf(ux0 * ux0 + uz0 * uz0)
        guard ulen > 1e-5 else { return nil }
        let ux = ux0 / ulen, uz = uz0 / ulen
        let r = AngleSceneCalculator.ballRadius
        let apexScene = SCNVector3(t2.x - 2 * r * ux, surfaceY + r, t2.z - 2 * r * uz)
        let apexN = AngleSceneCalculator.sceneToNormalized(position: apexScene)
        let base = atan2f(uz, ux) + .pi   // 停点基方向 = u 反向的 bearing
        let cmin = cutMinDeg * .pi / 180, cmax = cutMaxDeg * .pi / 180

        func interval(sign: Float) -> SolveRegion.SectorAngleInterval {
            let a = base + sign * cmin, b = base + sign * cmax
            return SolveRegion.SectorAngleInterval(lo: Double(min(a, b)), hi: Double(max(a, b)))
        }
        var intervals: [SolveRegion.SectorAngleInterval] = []
        if let t3 = ball3 {
            intervals = [interval(sign: preferredSide(ux: ux, uz: uz, ball2: t2, ball3: t3))]
        } else {
            intervals = [interval(sign: 1), interval(sign: -1)]
        }
        return .sector(apex: CanvasPoint(x: Double(apexN.x), y: Double(apexN.y)),
                       radiusMin: Double(sMin), radiusMax: Double(sMax), intervals: intervals)
    }

    /// 构建单侧扇形（沿切角 5°→20° 取样，离库裁剪）。
    private static func buildSector(sign: Float, ux: Float, uz: Float,
                                    gx: Float, gz: Float, surfaceY: Float) -> PlanThreeSector? {
        let halfL = AngleSceneCalculator.innerLength / 2
        let halfW = AngleSceneCalculator.innerWidth / 2
        let m = railMargin + AngleSceneCalculator.ballRadius
        let xmin = -halfL + m, xmax = halfL - m
        let zmin = -halfW + m, zmax = halfW - m

        var inner: [SCNVector3] = []
        var outer: [SCNVector3] = []
        let y = surfaceY + 0.003

        for i in 0...samples {
            let frac = Float(i) / Float(samples)
            let deg = cutMinDeg + (cutMaxDeg - cutMinDeg) * frac
            let (dx, dz) = rotate(ux, uz, byDeg: sign * deg)   // 入射方向 d
            let dirx = -dx, dirz = -dz                          // 假想球 → 停点

            var sMaxRay = sMax
            if dirx > 1e-6 { sMaxRay = min(sMaxRay, (xmax - gx) / dirx) }
            else if dirx < -1e-6 { sMaxRay = min(sMaxRay, (xmin - gx) / dirx) }
            if dirz > 1e-6 { sMaxRay = min(sMaxRay, (zmax - gz) / dirz) }
            else if dirz < -1e-6 { sMaxRay = min(sMaxRay, (zmin - gz) / dirz) }
            guard sMaxRay > sMin + 0.02 else { continue }

            let ix = gx + dirx * sMin, iz = gz + dirz * sMin
            guard ix >= xmin, ix <= xmax, iz >= zmin, iz <= zmax else { continue }
            let ox = gx + dirx * sMaxRay, oz = gz + dirz * sMaxRay

            inner.append(SCNVector3(ix, y, iz))
            outer.append(SCNVector3(ox, y, oz))
        }
        guard inner.count >= 2 else { return nil }
        return PlanThreeSector(inner: inner, outer: outer)
    }
}

// MARK: - Coarse recommended region (world XZ metres)

/// A 2 cm comfort contour filtered by the actual cue-to-ghost line.
/// This is a planning preference, not a proof of a subsequent physical route.
enum PlanThreeComfortRegion {
    static let gridSpacing = 0.02
    static let minimumComfort = 85.0
    static let minimumCutDegrees = 5.0
    typealias Point = SIMD2<Double>
    private static func cross(_ a: Point, _ b: Point) -> Double { a.x*b.y-a.y*b.x }
    private static func dot(_ a: Point, _ b: Point) -> Double { a.x*b.x+a.y*b.y }
    private static func length(_ a: Point) -> Double { hypot(a.x,a.y) }

    static func compute(ball: SCNVector3, aim: SCNVector3, third: SCNVector3?) -> SampledSolveRegion? {
        let g = ShotComfortScore.Geometry.qiuJi
        let b = Point(Double(ball.x),Double(ball.z)), p = Point(Double(aim.x),Double(aim.z))
        guard [b.x,b.y,p.x,p.y].allSatisfy(\.isFinite), length(p-b)>1e-8 else { return nil }
        let n = (p-b)/length(p-b), ghost = b-2*g.radius*n
        let z = third.map { Point(Double($0.x),Double($0.z)) }
        if let z, ![z.x, z.y].allSatisfy(\.isFinite) { return nil }
        if let third, AngleSceneCalculator.isPathBlocked(from: ball, to: aim, obstacles: [third]) { return nil }
        let nx = Int(ceil((g.length-2*g.radius)/gridSpacing))
        let nz = Int(ceil((g.width-2*g.radius)/gridSpacing))
        let dx = (g.length-2*g.radius)/Double(nx), dz = (g.width-2*g.radius)/Double(nz)
        var points: [Point] = [], scores: [Double] = [], clearance: [Double] = []
        for j in 0...nz { for i in 0...nx {
            let c = Point(-g.length/2+g.radius+Double(i)*dx, -g.width/2+g.radius+Double(j)*dz)
            points.append(c)
            scores.append((ShotComfortScore.evaluate(cue: (c.x,c.y), ball: (b.x,b.y), aim: (p.x,p.y))?.total ?? 0)-minimumComfort)
            clearance.append(z.map { SampledSolveRegion.segmentDistance($0, c, ghost)-2*g.radius } ?? 1)
        }}
        struct Vertex { var p: Point; var score: Double; var clearance: Double }
        func clip(_ polygon: [Vertex], by value: (Vertex)->Double) -> [Vertex] {
            guard polygon.count>=3 else { return [] }
            var output: [Vertex] = []
            for i in polygon.indices {
                let a=polygon[i], b=polygon[(i+1)%polygon.count], fa=value(a), fb=value(b)
                if fa>=0 { output.append(a) }
                if (fa<0) != (fb<0) {
                    let t=fa/(fa-fb)
                    output.append(Vertex(p:a.p+(b.p-a.p)*t,score:a.score+(b.score-a.score)*t,
                                         clearance:a.clearance+(b.clearance-a.clearance)*t))
                }
            }
            return output
        }
        let tangent = tan(minimumCutDegrees * .pi/180)
        var polygons: [[Point]] = []
        for j in 0..<nz { for i in 0..<nx {
            let a=j*(nx+1)+i, b=a+1, c=a+nx+1, d=c+1
            for ids in [[a,b,d],[a,d,c]] {
                let tri=ids.map { Vertex(p:points[$0],score:scores[$0],clearance:clearance[$0]) }
                let comfortable=clip(clip(tri,by:{$0.score}),by:{$0.clearance})
                for side in [-1.0,1.0] {
                    // Both filters are half planes within each cut side. They are
                    // exact between grid points; only comfort/clearance are sampled.
                    var poly=clip(comfortable,by:{ dot(ghost-$0.p,n) })
                    poly=clip(poly,by:{ side*cross(n,ghost-$0.p)-dot(ghost-$0.p,n)*tangent })
                    // Preserve both sides. Middle-pocket direction is a soft score
                    // on the actual first-shot rest position, not a feasibility cut.
                    let pp=poly.map(\.p)
                    if pp.count>=3 && abs(pp.indices.reduce(0.0) { $0+cross(pp[$1],pp[($1+1)%pp.count]) })>1e-12 {
                        polygons.append(pp)
                    }
                }
            }
        }}
        return SampledSolveRegion(polygons:polygons)
    }
}

// MARK: - ViewModel

/// 「打一走二想三」走位规划卡（增强版走位训练）。
///
/// 整合「思路训练器」反解能力：摆球 → 选 ①一号球+①袋 / ②二号球+②袋 / ③三号球（底部角色横排）；
/// ② + ②袋(+③) 自动画**白球停球扇形（引导）**；再用工具画真正的**落区/落点/过点**约束，
/// 由 `PositionPlaySolver` 反解出「打一」的塞与力度，可「下一解」翻档、击球。
/// 打进①后白球停下、窗口前滑（老②→新①、老②袋→新①袋、老③→新②）续打；角色随时可改派。
@MainActor
final class PlanThreeViewModel: TeachingTableHost, BoardMemoryHosting {
    let teachingCameraDecision: TeachingCameraDecisionState? = TeachingCameraDecisionState()
    var teachingCameraDecisionInput: TeachingCameraDecisionInput? {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return .init(scene: scene,
            choices: [ball1Key ?? "", String(pocket1Index), ball2Key ?? "", String(pocket2Index),
                      ball3Key ?? "", String(isBreakMode), String(passVMin), String(pointTolerance)],
            constraint: draft.flatMap { try? encoder.encode($0) })
    }
    var teachingCameraDecisionEnabled: Bool { !activitySuspended && !isPlaying && !isBreakMode }
    var teachingCameraDecisionReady: Bool { objectBallCount > 0 && missingSelection == nil }
    var teachingCameraDecisionResolvedAim: SCNVector3? {
        !isComputing && currentSolution?.prediction.hasFinalTableState == true
            && scene.cueStick?.rootNode.isHidden == false ? lastAimDirection : nil
    }
    func teachingTopDownDidEnd(contentChanged: Bool) {
        if teachingCameraDecisionEnabled && solutions.isEmpty && !isComputing { scheduleAutomaticSolve() }
    }
    let boardMemory = BoardMemory(page: "planthree")
    private var pendingMemoryInput: SavedSolveInput?
    private var regionCacheKey: [Float] = []
    private var regionCache: SolveRegion?

    @Published var cameraTransitionBusy = false
    @Published var temporaryTopDownActive = false
    @Published var topDownContentRevision = 0
    @Published var topDownSelectionChanged = false
    @Published private(set) var isDragging = false
    var selectedTargetKey: String? { ball1Key }
    var allowsCueOnlyObservation: Bool { true }
    var selectedPocketIndex: Int { pocket1Index }
    var targetNode: SCNNode? { isBreakMode ? nil : selectedTargetKey.flatMap { scene.allBallNodes[$0] } }
    var currentPlayerAim: SCNVector3? {
        if let runner = breakRunner { return runner.aimDir }
        if let lastAimDirection, scene.cueStick?.rootNode.isHidden == false { return lastAimDirection }
        guard let cue = scene.cueBallNode, !cue.isHidden, let targetNode, !targetNode.isHidden,
              selectedPocketIndex >= 0 else { return nil }
        let aim = AngleSceneCalculator.effectivePocketAimPoint(targetBall: targetNode.position,
            pocketIndex: selectedPocketIndex, surfaceY: scene.surfaceY)
        let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: targetNode.position,
            pocket: aim, ballRadius: AngleSceneCalculator.ballRadius)
        let dx = ghost.x - cue.position.x, dz = ghost.z - cue.position.z
        let length = sqrtf(dx * dx + dz * dz)
        return length > 0.0001 ? SCNVector3(dx / length, 0, dz / length) : nil
    }
    var permitsFirstPersonAddress: Bool {
        if let runner = breakRunner { return runner.phase == .racked && runner.aimDir != nil }
        return lastAimDirection != nil && scene.cueStick?.rootNode.isHidden == false
    }

    var canNudgeP01BreakAim: Bool {
        cameraMode == .perspective3D && !temporaryTopDownActive
            && scene.cameraRig?.p01AnchoredTransitions == true
            && scene.cameraRig?.playerView == .firstPerson && breakRunner?.phase == .racked
    }

    func nudgeP01BreakAim(byDegrees delta: Float) {
        guard !temporaryTopDownActive, let runner = breakRunner, runner.phase == .racked,
              delta.isFinite, delta != 0 else { return }
        guard cameraMode == .perspective3D, let rig = scene.cameraRig, rig.p01AnchoredTransitions,
              let cue = scene.cueBallNode, !cue.isHidden, let base = runner.aimDir else {
            runner.nudgeAim(byDegrees: delta)
            return
        }
        let aim = AngleSceneCalculator.rotatedAim(base, byDegrees: delta)
        rig.followP01TableAim(cue: cue.position, aim: aim, fallbackStrike: {
            CueStroke.strikePosition(cue: cue.position, aim: aim, spinX: runner.spinX, spinY: runner.spinY)
        }) {
            runner.nudgeAim(byDegrees: delta)
        }
    }

    func selectTarget(key: String) {
        guard !isBreakMode, activeTool == .none, let node = scene.allBallNodes[key] else { return }
        selectBall(node: node)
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
    func suspendTeachingActivity() { stopForDismissal() }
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
        isDrawingConstraint = false
        playbackGeneration += 1
        resumeAdjustment = isAdjustingSolution
        resumeSolve = isComputing && !isAdjustingSolution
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



    // MARK: - Tools (复用思路训练器约束工具)

    enum Tool: Equatable, Codable { case none, region, restPoint, passPoint }
    enum RegionShape: String, CaseIterable, Codable { case rect = "矩形", circle = "圆" }
    /// 约束草稿（归一化系）。共享定义见 `SolveConstraintDraft`（G17，跨反解页统一口径）。
    typealias Draft = SolveConstraintDraft

    // MARK: - Scene

    let scene = AngleTrainingScene.interactiveEntry()
    private var pocketMarkers: [SCNNode] = []
    private var trajectoryNodes: [SCNNode] = []
    private var constraintNodes: [SCNNode] = []
    private var selectionNodes: [SCNNode] = []   // 角色环 + 扇形 + 几何预览

    // MARK: - Published board / roles

    @Published private(set) var onTableKeys: [String] = []
    @Published private(set) var ball1Key: String?
    @Published private(set) var ball2Key: String?
    @Published private(set) var ball3Key: String?
    @Published private(set) var pocket1Index: Int = -1
    @Published private(set) var pocket2Index: Int = -1
    @Published private(set) var armedRole: PlanThreeRole? = .ball1
    // Kept for old undo-context compatibility; inherited choices remain editable.
    @Published private(set) var currentRoleLocked = false
    private var settlementConsumed = false

    // MARK: - Published tool state

    @Published var activeTool: Tool = .none { didSet { if oldValue != activeTool && informationEvent.kind != .failure { setStatus(hintForState())} } }
    @Published var regionShape: RegionShape = .rect
    @Published private(set) var hasConstraint = false
    var draft: Draft?
    var passVMin: Double = 0.3
    var pointTolerance: Double = 0.02

    // MARK: - Published solve options (K12: UI removed; snapshot-compat only; solve always full)

    /// Retained for `SolveShotSnapshot` round-trip. Solve ignores this flag (always full capability).
    @Published var allowSideSpin: Bool = true { didSet { if oldValue != allowSideSpin { invalidateSolutions() } } }
    /// Retained for `SolveShotSnapshot` round-trip. Solve ignores this flag (always full capability).
    @Published var basicPositionOnly: Bool = false { didSet { if oldValue != basicPositionOnly { invalidateSolutions() } } }

    // MARK: - Published shot params (当前解只读指示)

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
            updateTeachingStrokeCamera(locked: isPlaying)
            if isPlaying {
                scene.clearPocketHighlights()
                scene.clearResultNodes(nodes: &selectionNodes)
                topDownContentRevision &+= 1
            }
        }
    }
    @Published private(set) var isComputing = false
    @Published private(set) var isAimTableDragging = false
    @Published private(set) var solutions: [PositionPlaySolution] = []
    @Published private(set) var currentIndex = 0
    @Published private(set) var statusText = "从球库选择当前球，再选择袋口"

    // MARK: - Adjustment draft (K13 / X6 — same contract as SiluTrainerViewModel; X5 transplant source)
    //
    // `solutions[]` immutable after solve; `adjustmentDraft` holds forward-recomputed display/strike
    // candidate. `currentSolution` = draft ?? catalog. adjust → Drafted (further tweak on draft);
    // nextSolution / showSolution / invalidate / solve → Clean (draft discarded).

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
    var canStrike: Bool {
        !activitySuspended && !temporaryTopDownActive && !isPlaying && !isComputing && adjustmentIsValid && (currentSolution?.prediction.feasible ?? false)
            && (currentSolution?.prediction.hasFinalTableState ?? false)
            && (currentSolution?.prediction.duration ?? 0) > 0.05
    }

    // MARK: - Internals

    var lastAimDirection: SCNVector3?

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
    let solveQueue = DispatchQueue(label: "com.qiuji.planthree-solve", qos: .userInitiated)
    private var solveWork: DispatchWorkItem?
    private var automaticSolveTask: Task<Void, Never>?
    private var isDrawingConstraint = false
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
    var solveGeneration = 0 {
        didSet { automaticSolveTask?.cancel(); automaticSolveTask = nil; solveWork?.cancel(); solveWork = nil; adjustmentScheduler.invalidate(); adjustmentPreview = nil; isAdjustingSolution = false }
    }
    var surfaceY: Float { scene.surfaceY }

    // MARK: - Last shot（条 21.3 + G17：上一杆完整恢复 / 回放）

    /// 打三页「上一杆」完整上下文 = 共享求解快照 + 本页选择模型（①②③ 角色指派）。
    /// 上一杆 = 回到击打前**完整状态**（球形 + ①②③角色 + 约束 + 解 + 打点/力度/瞄准，免重解）。
    /// （internal 而非 private：供单测直接验证「快照→恢复」逐字段一致，见 `PositionPlayUndoSnapshotTests`。）
    struct UndoContext {
        var snapshot: SolveShotSnapshot
        var ball1Key: String?
        var ball2Key: String?
        var ball3Key: String?
        var pocket1Index: Int
        var pocket2Index: Int
        var armedRole: PlanThreeRole?
        var currentRoleLocked = false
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
    private var replayAfterContext: UndoContext?
    @Published private(set) var canUndoShot = false
    @Published private(set) var canPlayback = false

    static let color1 = PocketLeatherAppearance.firstRoleTint
    static let color2 = PocketLeatherAppearance.secondRoleTint
    static let color3 = BallRoleStyle.upcoming.uiColor

    // MARK: - Setup

    func setupScene() {
        scene.configureReferenceTableRendering()
        scene.configureShotAwareCamera()
        scene.usesAdaptiveDiagramLabels = true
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
        ball1Key = nil; ball2Key = nil; ball3Key = nil
        pocket1Index = -1; pocket2Index = -1
        invalidateShotHistory()
        currentRoleLocked = false
        place(key: PositionPlayBall.cueKey, normalized: CanvasPoint(x: 0.24, y: 0.30),
              cuePose: .reseat)
        place(key: "_1", normalized: CanvasPoint(x: 0.52, y: 0.16))
        place(key: "_2", normalized: CanvasPoint(x: 0.70, y: 0.34))
        place(key: "_3", normalized: CanvasPoint(x: 0.86, y: 0.16))
        place(key: "_4", normalized: CanvasPoint(x: 0.46, y: 0.40))
        refreshOnTableKeys()
        armedRole = .ball1
        refreshOverlays()
    }

    /// 导入外部球形（球形生成器 / 拍照建球形交付的散开快照）。清空角色与约束，回到「选①」起点。
    func loadBoard(_ snapshot: BoardSnapshot) {
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        guard !isPlaying, !snapshot.onTable.isEmpty else { return }
        scene.cameraRig?.resetClothForNewBoard()
        scene.hideAllBalls()
        for (key, pt) in snapshot.onTable { place(key: key, normalized: pt) }
        prepareForPlanning()
    }

    private func prepareForPlanning() {
        invalidateShotHistory()
        currentRoleLocked = false
        clearConstraint(userInitiated: false)
        refreshOnTableKeys()
        ball1Key = nil; ball2Key = nil; ball3Key = nil
        pocket1Index = -1; pocket2Index = -1
        armedRole = .ball1
        activeTool = .none
        setStatus(hint(for: .ball1))
        refreshOverlays()
        invalidateSolutions()
    }

    // MARK: - Board queries

    func currentSnapshot() -> BoardSnapshot {
        var dict: [String: CanvasPoint] = [:]
        for key in onTableKeys {
            guard let node = scene.allBallNodes[key], !node.isHidden else { continue }
            let n = AngleSceneCalculator.sceneToNormalized(position: node.position)
            dict[key] = CanvasPoint(x: Double(n.x), y: Double(n.y))
        }
        return BoardSnapshot(onTable: dict)
    }

    var draggableBalls: [SCNNode] {
        guard !isPlaying, !isComputing else { return [] }
        if let runner = breakRunner { return runner.draggableCue }
        return activeTool == .none ? onTableKeys.compactMap { scene.allBallNodes[$0] } : []
    }
    var selectableBalls: [SCNNode] {
        guard !isPlaying, !isComputing, !isBreakMode, activeTool == .none else { return [] }
        return onTableKeys.filter { !PositionPlayBall.isCue($0) }.compactMap { scene.allBallNodes[$0] }
    }

    // MARK: - Palette place / remove / drag

    private func refreshOnTableKeys() {
        onTableKeys = PositionPlayBall.allKeys.filter { !(scene.allBallNodes[$0]?.isHidden ?? true) }
    }

    func placeFromPalette(_ key: String) {
        guard !isPlaying else { return }
        invalidateShotHistory()
        place(key: key, normalized: freeNormalizedSlot(), cuePose: .reseat)
        activeTool = .none
        refreshOnTableKeys()
        invalidateSolutions()
        commitTeachingCameraDecision()
    }

    func placeFromPalette(_ key: String, atWorld world: SCNVector3) {
        guard !isPlaying, let node = scene.allBallNodes[key] else { return }
        invalidateShotHistory()
        let clamped = clampMultiBall(world, movingNode: node)
        let n = AngleSceneCalculator.sceneToNormalized(position: clamped)
        place(key: key, normalized: CanvasPoint(x: Double(n.x), y: Double(n.y)),
              cuePose: .reseat)
        activeTool = .none
        refreshOnTableKeys()
        invalidateSolutions()
        commitTeachingCameraDecision()
    }

    func removeFromTable(_ key: String) {
        guard !isPlaying, !PositionPlayBall.isCue(key) else { return }
        guard !(currentRoleLocked && ball1Key == key) else { setStatus(lockedRoleMessage, kind: .feedback); return }
        invalidateShotHistory()
        scene.hideBall(key: key)
        clearRolesReferencing(key)
        refreshOnTableKeys()
        invalidateSolutions()
        commitTeachingCameraDecision()
        if onTableKeys.allSatisfy(PositionPlayBall.isCue) { selectionCameraChanged() }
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
        boardMemory.save()
        guard !isPlaying else { return }
        teachingCameraDecision?.cancel()
        isDragging = true
        if let runner = breakRunner { runner.dragBegan(node: node); return }
        TableBallPulse.beginDrag(node)
        invalidateSolutions(automatically: false)
    }

    func dragMoved(node: SCNNode, worldPosition: SCNVector3) {
        guard !isPlaying else { return }
        if let runner = breakRunner { runner.dragMoved(node: node, worldPosition: worldPosition); return }
        node.position = clampMultiBall(worldPosition, movingNode: node)
        refreshOverlays()
    }

    func dragEnded(node: SCNNode) {
        defer { boardMemory.save() }
        isDragging = false
        if let runner = breakRunner { runner.dragEnded(node: node); return }
        guard !isPlaying else { return }
        TableBallPulse.endDrag(node)
        invalidateShotHistory()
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

    // MARK: - Break flow state（T-P18-47，方法见下方 extension）

    /// 开球模式 runner。非 nil = 开球模式：角色计划/约束/求解/摆球交互全部挂起。
    @Published private(set) var breakRunner: BreakFlowRunner? {
        didSet { if breakRunner != nil { scene.clearPocketHighlights() } }
    }
    var isBreakMode: Bool { breakRunner != nil }
    /// 进开球模式前的桌面（取消开球时恢复）。
    var boardBeforeBreak: BoardSnapshot?
    private var perspectiveBeforeBreak: CameraRig.PerspectiveState?
    var breakChangeForwarder: AnyCancellable?
}

// MARK: - Role selection + constraint tools + solve

extension PlanThreeViewModel {

    var editingRole: Int {
        switch armedRole {
        case .ball1, .pocket1: 0
        case .ball2, .pocket2: 1
        case .ball3: 2
        case nil: ball1Key != nil && pocket1Index >= 0 && objectBallCount > 1 ? 1 : 0
        }
    }
    var paletteRoles: [String: BTTeachingBallRole] {
        var result: [String: BTTeachingBallRole] = [:]
        if let ball1Key { result[ball1Key] = .current }
        if let ball2Key { result[ball2Key] = .next }
        if let ball3Key { result[ball3Key] = .upcoming }
        return result
    }
    private var canEditPlan: Bool { !activitySuspended && !isPlaying && !isBreakMode }
    private var lockedRoleMessage: String { "当前球和袋承接上一杆；点击重打后调整" }

    private var editablePlanningSteps: [PlanThreeRole] {
        Array(PlanThreeRole.order.prefix(objectBallCount > 2 ? 5 : objectBallCount > 1 ? 4 : 2))

    }
    var canGoToPreviousStep: Bool {
        guard canEditPlan, objectBallCount > 0, let step = armedRole ?? editablePlanningSteps.last,
              let index = editablePlanningSteps.firstIndex(of: step) else { return false }
        return index > 0
    }
    func goToPreviousStep() {
        guard canGoToPreviousStep, let step = armedRole ?? editablePlanningSteps.last,
              let index = editablePlanningSteps.firstIndex(of: step) else { return }
        let previous = editablePlanningSteps[index - 1]
        // Returning to a step revokes everything planned after it, including
        // inherited choices. Physical balls and the previous-shot snapshot stay.
        for later in editablePlanningSteps.dropFirst(index) {
            switch later {
            case .ball1: ball1Key = nil
            case .pocket1: pocket1Index = -1
            case .ball2: ball2Key = nil
            case .pocket2: pocket2Index = -1
            case .ball3: ball3Key = nil
            }
        }
        armRole(previous)
        invalidateSolutions()
        setStatus(hint(for: previous), kind: .feedback)
    }

    func armRole(_ role: PlanThreeRole) {
        guard canEditPlan else { return }
        activeTool = .none
        armedRole = role
        if currentRoleLocked && editingRole == 0 {
            setStatus(lockedRoleMessage, kind: .feedback)
        } else if !isFilled(role) {
            setStatus(hint(for: role), kind: .feedback)
        } else { setStatus("") }
    }

    /// The palette owns role focus; no duplicate controls float above the cloth.
    func selectPaletteBall(_ key: String) {
        guard canEditPlan, onTableKeys.contains(key), !PositionPlayBall.isCue(key) else { return }
        if editingRole == 0 {
            assignBall(key, to: .ball1)
            return
        }
        if let role = roleForBall(key) {
            armRole(role)
            scene.confirmBallSelection(key: key)
            return
        }
        activeTool = .none
        assignBall(key, to: [.ball1, .ball2, .ball3][editingRole])
    }

    private func roleForBall(_ key: String) -> PlanThreeRole? {
        if ball1Key == key { return .ball1 }
        if ball2Key == key { return .ball2 }
        if ball3Key == key { return .ball3 }
        return nil
    }

    func clearPaletteRole(_ key: String) {
        if let role = roleForBall(key) { clearRole(role) }
    }

    func paletteRoleDescription(_ key: String, orientation: PocketDisplay.Orientation = .landscape) -> String? {
        paletteRoleDescription(key, orientation: orientation, language: .simplified)
    }

    func paletteRoleDescription(_ key: String, orientation: PocketDisplay.Orientation, language: CueLanguage) -> String? {
        guard let role = roleForBall(key), let badge = paletteRoles[key] else { return nil }
        let label = badge.label(in: language)
        guard role != .ball3 else { return label }
        let pocket = role == .ball1 ? pocket1Index : pocket2Index
        let name = pocket < 0 ? language.text(.planningPocketMissing)
            : PocketDisplay.name(index: pocket, orientation: orientation, language: language)
        let description = language.text(.planningRolePocket)
            .replacingOccurrences(of: "{role}", with: label)
            .replacingOccurrences(of: "{pocket}", with: name)
        guard role == .ball1 && currentRoleLocked else { return description }
        return language.text(.planningLockedValue).replacingOccurrences(of: "{role}", with: description)
    }

    func selectBall(node: SCNNode) {
        guard canEditPlan, activeTool == .none, !node.isHidden,
              let key = scene.ballKey(for: node), !PositionPlayBall.isCue(key) else { return }
        assignBall(key, to: [.ball1, .ball2, .ball3][editingRole])
    }

    /// The focused current slot owns its pocket; all later slots edit the next pocket.
    func selectPocket(at index: Int) {
        guard canEditPlan, activeTool == .none, (0..<6).contains(index) else { return }
        if editingRole == 0 {
            guard !currentRoleLocked else { setStatus(lockedRoleMessage, kind: .feedback); return }
            guard ball1Key != nil else { setStatus("先选择当前球", kind: .feedback); return }
            pocket1Index = index
        } else {
            guard ball2Key != nil else { setStatus("先选择下一颗球", kind: .feedback); return }
            pocket2Index = index
        }
        advanceAndArm()
        scene.confirmRolePocketSelection(at: index)
    }

    private func assignBall(_ key: String, to role: PlanThreeRole) {
        if role == .ball1 && currentRoleLocked { setStatus(lockedRoleMessage, kind: .feedback); return }
        if role == .ball1, ball1Key != key {
            ball2Key = nil; pocket2Index = -1; ball3Key = nil
        }
        let entries: [(PlanThreeRole, String?, String)] = [(.ball1, ball1Key, "当前球"), (.ball2, ball2Key, "下一球"), (.ball3, ball3Key, "后续球")]
        if let occupied = entries.first(where: { $0.0 != role && $0.1 == key }) {
            setStatus("这颗球已用于" + occupied.2, kind: .feedback); return
        }
        switch role {
        case .ball1:
            if ball1Key != key { pocket1Index = -1 }; ball1Key = key
            armedRole = .pocket1
        case .ball2:
            if ball2Key != key { pocket2Index = -1; ball3Key = nil }; ball2Key = key
            armedRole = .pocket2
        case .ball3: ball3Key = key; armedRole = .ball3
        default: return
        }
        invalidateSolutions()
        setStatus("")
        scene.confirmBallSelection(key: key)
        commitTeachingCameraDecision()
    }

    func clearRole(_ role: PlanThreeRole) {
        guard canEditPlan else { return }
        if (role == .ball1 || role == .pocket1) && currentRoleLocked {
            setStatus(lockedRoleMessage, kind: .feedback); return
        }
        switch role {
        case .ball1: ball1Key = nil; pocket1Index = -1
        case .ball2: ball2Key = nil; pocket2Index = -1
        case .ball3: ball3Key = nil
        case .pocket1: pocket1Index = -1
        case .pocket2: pocket2Index = -1
        }
        armedRole = role
        invalidateSolutions()
        commitTeachingCameraDecision()
        setStatus("")
    }

    private func advanceAndArm() {
        if editingRole == 0 { armedRole = objectBallCount > 1 ? .ball2 : .pocket1 }
        else { armedRole = objectBallCount > 2 ? .ball3 : .pocket2 }
        invalidateSolutions()
        commitTeachingCameraDecision()
        setStatus("")
    }

    private func nextEmptyRole() -> PlanThreeRole? {
        let required = Array(PlanThreeRole.order.prefix(objectBallCount > 2 ? 5 : objectBallCount > 1 ? 4 : 2))
        return required.first { !isFilled($0) }
    }

    var missingSelection: String? {
        if !onTableKeys.contains(PositionPlayBall.cueKey) { return "请摆上母球" }
        if objectBallCount == 0 { return nil }
        if ball1Key == nil { return hint(for: .ball1) }
        if pocket1Index < 0 { return hint(for: .pocket1) }
        if objectBallCount > 1 {
            if ball2Key == nil { return hint(for: .ball2) }
            if pocket2Index < 0 { return hint(for: .pocket2) }
        }
        if objectBallCount > 2 && ball3Key == nil { return hint(for: .ball3) }
        return nil
    }

    var primaryActionTitle: String { primaryKind.legacyTitle }
    var primaryKind: TeachingPrimaryAction {
        isComputing ? .calculating : .shoot
    }

    func requestPrimaryAction() {
        guard !temporaryTopDownActive, !cameraTransitionBusy, canEditPlan else { return }
        requestStrike()
    }

    private func reportMissingSelection() -> Bool {
        guard objectBallCount > 0 else { setStatus(""); return true }
        guard let missingSelection else { return false }
        armedRole = nextEmptyRole()
        setStatus(missingSelection, kind: .feedback)
        return true
    }

    func requestStrike() {
        guard !temporaryTopDownActive, !cameraTransitionBusy, canEditPlan else { return }
        if reportMissingSelection() { return }
        guard canStrike else {
            setStatus(hasSolutions ? "当前方案无法出杆，请调整或切换下一解" : "未找到可用方案，请调整球形或计划", kind: .feedback); return
        }
        play()
    }

    func isFilled(_ role: PlanThreeRole) -> Bool {
        switch role {
        case .ball1: return ball1Key != nil
        case .pocket1: return pocket1Index >= 0
        case .ball2: return ball2Key != nil
        case .pocket2: return pocket2Index >= 0
        case .ball3: return ball3Key != nil
        }
    }

    func ballKey(for role: PlanThreeRole) -> String? {
        switch role {
        case .ball1: return ball1Key
        case .ball2: return ball2Key
        case .ball3: return ball3Key
        default: return nil
        }
    }

    func pocketIndex(for role: PlanThreeRole) -> Int {
        role == .pocket1 ? pocket1Index : (role == .pocket2 ? pocket2Index : -1)
    }

    func clearPlan() {
        guard canEditPlan else { return }
        teachingCameraDecision?.cancel()
        if !currentRoleLocked { ball1Key = nil; pocket1Index = -1 }
        ball2Key = nil; ball3Key = nil; pocket2Index = -1
        armedRole = currentRoleLocked ? .ball2 : .ball1
        activeTool = .none
        invalidateSolutions()
        setStatus(currentRoleLocked ? "已清除后续选择，当前球承接上一杆" : "已清除选择", kind: .feedback)
    }

    private func clearRolesReferencing(_ key: String) {
        if ball1Key == key { ball1Key = nil; pocket1Index = -1; currentRoleLocked = false }
        if ball2Key == key { ball2Key = nil; pocket2Index = -1 }
        if ball3Key == key { ball3Key = nil }
        if armedRole == nil { armedRole = nextEmptyRole() }
    }

    private func invalidateShotHistory() {
        playbackGeneration += 1
        lastShotContext = nil; canUndoShot = false; canPlayback = false
        settlementConsumed = false
    }

    /// 点击球库中已在桌的球 → 桌上对应球放大脉冲提示位置。
    func pulseTableBall(_ key: String) {
        guard !isPlaying, let node = scene.allBallNodes[key], !node.isHidden else { return }
        TableBallPulse.pulse(node)
    }

    // MARK: Constraint drawing

    func toolDrag(startNormalized start: CanvasPoint, currentNormalized cur: CanvasPoint, ended: Bool) {
        guard !isPlaying, activeTool != .none else { return }
        isDrawingConstraint = !ended
        invalidateSolutions(automatically: false)
        switch activeTool {
        case .none: return
        case .passPoint: draft = .passPoint(cur)
        case .restPoint: draft = .restPoint(cur)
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
        if ended { commitTeachingCameraDecision(); scheduleAutomaticSolve() }
    }

    func clearConstraint(userInitiated: Bool = true) {
        draft = nil
        hasConstraint = false
        clearConstraintNodes()
        invalidateSolutions()
        setStatus(hintForState())
        if userInitiated { commitTeachingCameraDecision() }
    }

    /// 台面在桌目标球数（不含母球）。
    var objectBallCount: Int {
        onTableKeys.filter { !PositionPlayBall.isCue($0) }.count
    }

    /// Cached 2 cm comfort contour, filtered by cut angle and the third ball.
    var recommendedRegion: SolveRegion? {
        guard let b2 = ball2Key, let n2 = scene.allBallNodes[b2], !n2.isHidden,
              (0..<6).contains(pocket2Index) else { return nil }
        let third = ball3Key.flatMap { scene.allBallNodes[$0] }.flatMap { $0.isHidden ? nil : $0.position }
        let key = [n2.position.x, n2.position.z, Float(pocket2Index)] + (third.map { [$0.x, $0.z] } ?? [])
        if key != regionCacheKey {
            regionCacheKey = key
            let aim = AngleSceneCalculator.effectivePocketAimPoint(
                targetBall: n2.position, pocketIndex: pocket2Index, surfaceY: surfaceY)
            regionCache = PlanThreeComfortRegion.compute(ball: n2.position, aim: aim, third: third).map(SolveRegion.sampled)
        }
        return regionCache
    }

    /// <3 球终局降级（Q15.2）：台面仅剩 ① 一颗目标球时，无②可走位 ⇒ 只求「打进①」，
    /// 落区放开为全台面（任意停点均合格），母球停哪都行。
    var canPotOnly: Bool {
        ball1Key != nil && pocket1Index >= 0 && objectBallCount <= 1
    }

    /// 全台面落区（pot-only 用）：中心 = 台面中心、覆盖整个 playfield。
    private var potOnlyRegion: SolveRegion {
        .rect(center: CanvasPoint(x: 0.5, y: 0.25), halfWidth: 0.5, halfHeight: 0.25)
    }

    /// 当前是否可求解（工具/角色/球数任一路径就绪）。驱动「求解」按钮启用。
    var canSolve: Bool { objectBallCount > 0 && missingSelection == nil && currentConstraint() != nil }

    /// 推荐区域当前是否作为默认落区生效（未画自选约束且② 就绪）。用于视觉：默认=高亮、被自选降级=灰。
    var recommendedRegionIsDefault: Bool { draft == nil && recommendedRegion != nil }

    func currentConstraint() -> SolveConstraint? {
        switch draft {
        case .region(let r): return .restRegion(r)
        case .restPoint(let p): return .restRegion(.point(center: p, tolerance: pointTolerance))
        case .passPoint(let p): return .passThrough(point: p, vMin: passVMin)
        case nil:
            // 未画自选约束：② 就绪 ⇒ 推荐落区；否则 <3 球 pot-only 兜底。
            if let sector = recommendedRegion { return .restRegion(sector) }
            if canPotOnly { return .restRegion(potOnlyRegion) }
            return nil
        }
    }

    // MARK: Solve

    func invalidateSolutions(automatically: Bool = true) {
        pendingMemoryInput = nil
        solveGeneration += 1
        isComputing = false
        solutions = []
        currentIndex = 0
        adjustmentDraft = nil; adjustmentPreview = nil
        clearTrajectory()
        scene.hideCueStick()
        velocity = 3.0; spinX = 0; spinY = 0
        refreshOverlays()
        setStatus(hintForState())
        if automatically { scheduleAutomaticSolve() }
    }

    private func scheduleAutomaticSolve() {
        guard !activitySuspended, !isBreakMode, !isPlaying, !isDragging, !isDrawingConstraint,
              objectBallCount > 0, missingSelection == nil, currentConstraint() != nil else { return }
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
        guard !temporaryTopDownActive, canEditPlan else { return }
        if reportMissingSelection() { return }
        guard let targetKey = ball1Key, pocket1Index >= 0,
              let pocketId = ShotIntent.pocketId(for: pocket1Index),
              let constraint = currentConstraint() else {
            setStatus(hintForState(), kind: .feedback)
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
            // 走位反解空结果 + 直击几何不可行 → 翻袋备选（不声称满足①后走位约束）。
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
            if !params.protectedBallKeys.isEmpty {
                final.sort { PositionPlaySolver.preferredSolution($0, $1,
                    protectedBallKeys: params.protectedBallKeys) }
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
                        positionHint: "未找到解（试着放大区域或换第1杆目标袋）"), kind: .failure)
                    self.velocity = 3.0; self.spinX = 0; self.spinY = 0
                } else {
                    self.showP01SelectedSolution(at: 0, preservingObservation: true)
                }
                self.applyRememberedInput()
            }
        }
        solveWork = work
        solveQueue.async(execute: work)
    }

    /// K12: always full capability (`allowSideSpin` / `basicPositionOnly` ignored; snapshot-compat only).
    private func searchParams(for constraint: SolveConstraint) -> PositionPlaySolver.SearchParams {
        switch constraint {
        case .restRegion:
            var params = PositionPlaySolver.SearchParams.standard
            params.allowsMissedPotFallback = false
            params.requiresDirectPot = true
            params.protectedBallKeys = Set([ball2Key, ball3Key].compactMap { $0 })
            if let second = ball2Key, (0..<6).contains(pocket2Index) {
                let pocket = pocket2Index, third = ball3Key, y = surfaceY
                params.continuation = { positions in
                    MultiBallPositionScore.evaluate(positions: positions, target: second,
                        pocket: pocket, third: third, surfaceY: y).value
                }
            }
            return params
        case .passThrough:
            var params = PositionPlaySolver.SearchParams.passThrough
            params.allowsMissedPotFallback = false
            params.requiresDirectPot = true
            return params
        }
    }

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
        showP01SelectedSolution(at: index)
    }

    private func showP01SelectedSolution(at index: Int, preservingObservation: Bool = false) {
        presentTeachingCameraDecision { showSolution(at: index) }
    }

    private func showSolution(at index: Int) {
        guard solutions.indices.contains(index) else { return }
        adjustmentDraft = nil; adjustmentPreview = nil
        adjustmentIsValid = true
        presentDisplayedSolution(solutions[index])
    }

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

    // MARK: Hints

    func hintForState() -> String {
        if objectBallCount == 0 { return "" }
        if scene.allBallNodes[PositionPlayBall.cueKey]?.isHidden ?? true { return "请在桌面上把母球摆上桌" }
        if ball1Key == nil { return hint(for: .ball1) }
        if pocket1Index < 0 { return hint(for: .pocket1) }
        // ①+①袋 就绪：优先推荐区域/自选约束，其次 <3 球 pot-only。
        if draft != nil { return "约束已就绪" }
        if recommendedRegion != nil {
            return "推荐区域为默认落区"
        }
        if canPotOnly { return "台面仅剩此球，自动求解进袋" }
        if ball2Key != nil && pocket2Index >= 0 { return "暂无推荐区域，请调整球形或袋口" }
        // ≥2 球但②未就绪：引导设②走位，或自画约束。
        if let role = nextEmptyRole() { return hint(for: role) }
        return "请选齐计划"
    }

    func hint(for role: PlanThreeRole) -> String {
        switch role {
        case .ball1: return "请选择第一颗球"
        case .pocket1: return "请选择第一颗球的袋口"
        case .ball2: return "请选择第二颗球"
        case .pocket2: return "请选择第二颗球的袋口"
        case .ball3: return "请选择第三颗球"
        }
    }
}

// MARK: - Rendering (role rings + sector + ① preview + constraint + trajectory)

extension PlanThreeViewModel {

    func refreshOverlays() {
        defer { topDownContentRevision &+= 1; refreshObservationCameraContext() }
        scene.clearResultNodes(nodes: &selectionNodes)
        guard !isPlaying, !isBreakMode else { scene.clearPocketHighlights(); return }
        scene.setPocketRoles(first: ball1Key == nil ? nil : pocket1Index,
                             second: ball2Key == nil ? nil : pocket2Index)
        let showingSolution = currentSolution != nil && (!isComputing || isAdjustingSolution)

        drawRecommendedRegion()
        drawRoleRings()

        if showingSolution || !showsShotAssists { return }   // Pocket roles and sectors remain visible.
        drawBall1Preview()
    }

    private func drawRoleRings() {
        for (key, role) in [(ball1Key, BallRoleStyle.current), (ball2Key, .next), (ball3Key, .upcoming)] {
            guard let key, let ball = scene.allBallNodes[key], !ball.isHidden else { continue }
            let ring = SceneStroke.roleRing(role: role)
            ring.name = "planthree.roleRing.\(role.rawValue)"
            ring.position = SCNVector3(ball.position.x, surfaceY + 0.0007, ball.position.z)
            scene.rootNode.addChildNode(ring); selectionNodes.append(ring)
        }
    }

    private func drawRecommendedRegion() {
        guard case .sampled(let mesh) = recommendedRegion else { return }
        let dimmed = draft != nil
        let color = dimmed ? UIColor(white: 0.62, alpha: 1) : BTScenePalette.recommendedRegionAmber
        func point(_ p: SampledSolveRegion.Point) -> SCNVector3 { SCNVector3(Float(p.x), surfaceY, Float(p.y)) }
        let triangles = mesh.polygons.flatMap { p in
            (1..<(p.count - 1)).map { [point(p[0]), point(p[$0]), point(p[$0 + 1])] }
        }
        if let fill = scene.makeTableFill(triangles: triangles, color: color.withAlphaComponent(dimmed ? 0.06 : 0.16)) {
            fill.name = "planthree.recommendedRegion"
            scene.rootNode.addChildNode(fill); selectionNodes.append(fill)
        }
        for loop in mesh.boundaryLoops {
            scene.addDashedPolyline(loop.map(point), color: color.withAlphaComponent(dimmed ? 0.45 : 0.9),
                                    radius: 0.0024, placement: .table, into: &selectionNodes)
        }
    }

    private func drawBall1Preview() {
        guard let tkey = ball1Key, let tn = scene.allBallNodes[tkey], !tn.isHidden,
              pocket1Index >= 0,
              let cue = scene.allBallNodes[PositionPlayBall.cueKey], !cue.isHidden else {
            scene.ghostBallNode?.isHidden = true
            scene.hideContactDot()
            return
        }
        let pockets = AngleSceneCalculator.pocketPositions(surfaceY: surfaceY)
        guard pockets.indices.contains(pocket1Index) else {
            scene.ghostBallNode?.isHidden = true
            scene.hideContactDot()
            return
        }
        let aim = AngleSceneCalculator.effectivePocketAimPoint(
            targetBall: tn.position, pocketIndex: pocket1Index, surfaceY: surfaceY)
        let ghost = AngleSceneCalculator.ghostBallPosition(
            targetBall: tn.position, pocket: aim, ballRadius: AngleSceneCalculator.ballRadius)
        selectionNodes.append(scene.addLine(from: cue.position, to: ghost,
                                            color: UIColor.white.withAlphaComponent(0.45),
                                            radius: scene.trajectoryWidths.mainRadius, placement: .table))
        // 进球线预览：本色虚线（线语言 v2）。
        scene.addDashedPolyline([tn.position, pockets[pocket1Index]],
                                color: TrajectoryStyle.potColor(for: tkey, alpha: 0.55),
                                radius: scene.trajectoryWidths.mainRadius, placement: .table, into: &selectionNodes)
        // Selection geometry is not a predicted collision. Only a current solve owns the ghost.
        scene.ghostBallNode?.isHidden = true
        scene.hideContactDot()
    }

    // MARK: Trajectory

    func drawTrajectory(_ p: ShotPrediction, shot: PlannedShot) {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        defer { SCNTransaction.commit() }
        clearTrajectory()
        guard p.feasible else { scene.hideCueStick(); return }
        var options = TrajectoryRenderer.Options.positionPlay
        options.includesSeparationLine = false
        TrajectoryRenderer.draw(
            prediction: p,
            options: options,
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

    func clearTrajectory() {
        scene.clearResultNodes(nodes: &trajectoryNodes)
        scene.hideAllVisualization()
    }

    // MARK: Constraint rendering (青/琥珀，与角色色区分)

    func renderConstraint() {
        defer { topDownContentRevision &+= 1 }
        clearConstraintNodes()
        let color = BTScenePalette.constraintCyan
        let y = surfaceY + 0.002
        switch draft {
        case .region(let region):
            switch region {
            case let .circle(center, radius):
                let c = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: center.x, y: center.y), surfaceY: y)
                SceneStroke.strokeCircle(center: c, radius: Float(radius) * SolveRegion.sceneScale,
                                         color: color, scene: scene, into: &constraintNodes)
            case let .rect(center, hw, hh):
                let c = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: center.x, y: center.y), surfaceY: y)
                SceneStroke.strokeRect(center: c, halfX: Float(hw) * SolveRegion.sceneScale,
                                       halfZ: Float(hh) * SolveRegion.sceneScale, color: color,
                                       scene: scene, into: &constraintNodes)
            case let .point(center, tol):
                let c = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: center.x, y: center.y), surfaceY: y)
                SceneStroke.strokeCircle(center: c, radius: Float(tol) * SolveRegion.sceneScale,
                                         color: color, scene: scene, into: &constraintNodes)
            case .sector, .sampled:
                // 扇形默认落区由 `renderSelection`/`addSector` 画，不进 draft；此处仅穷尽分支。
                break
            }
        case .passPoint(let pt):
            let c = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: pt.x, y: pt.y), surfaceY: y)
            SceneStroke.strokeCircle(center: c, radius: AngleSceneCalculator.ballRadius,
                                     color: color, scene: scene, into: &constraintNodes)
            let r = AngleSceneCalculator.ballRadius * 1.6
            constraintNodes.append(scene.addLine(from: SCNVector3(c.x - r, c.y, c.z),
                                                  to: SCNVector3(c.x + r, c.y, c.z), color: color,
                                                  radius: SceneStroke.lineRadius, placement: .table))
            constraintNodes.append(scene.addLine(from: SCNVector3(c.x, c.y, c.z - r),
                                                  to: SCNVector3(c.x, c.y, c.z + r), color: color,
                                                  radius: SceneStroke.lineRadius, placement: .table))
        case .restPoint(let pt):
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

    private func clearConstraintNodes() { scene.clearResultNodes(nodes: &constraintNodes) }

    // MARK: - Break flow（T-P18-47：内置开球，替代球形生成器页；状态见类体）

    /// 进入开球模式：存当前桌面 → 清计划/约束/解 → 摆架。
    func startBreakFlow(game: RackGame, seed: UInt64? = nil) {
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        guard !isPlaying, !isComputing, breakRunner == nil else { return }
        boardBeforeBreak = currentSnapshot()
        perspectiveBeforeBreak = scene.capturePerspectiveView()
        clearConstraintNodes()
        clearTrajectory()
        scene.clearResultNodes(nodes: &selectionNodes)
        scene.hideAllVisualization()
        scene.hideCueStick()
        let runner = BreakFlowRunner(scene: scene, game: game, seed: seed)
        runner.onInventoryChanged = { [weak self] in self?.refreshOnTableKeys() }
        runner.onBeforeShot = { [weak self] in self?.boardMemory.save() }
        runner.showsAimAssist = showsShotAssists
        // 两页统一开球：实际回放停稳后直接交付散局，恢复规划控件。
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

// MARK: - Cue stick + strike + rolling window

extension PlanThreeViewModel {

    func updateCueStickAiming(_ p: ShotPrediction) {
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
        scene.updateCueStick(cueBallPosition: strikePosition(cue: cue.position), aimDirection: aim)
    }

    private func strikePosition(cue: SCNVector3) -> SCNVector3 {
        guard let aim = lastAimDirection else { return cue }
        return CueStroke.strikePosition(cue: cue, aim: aim, spinX: spinX, spinY: spinY)
    }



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

        // 记录上一杆上下文（条 21.3 + G17）：击打前完整求解快照 + ①②③ 角色指派，供上一杆完整恢复/回放。
        settlementConsumed = false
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
            guard let self, self.playbackGeneration == generation, self.isPlaying else { return }
            self.beginTeachingRollingCamera(aim: aim, replaying: false,
                automaticPlan: sol.prediction.ordinaryShotCameraPlan,
                waitsForSettlement: (sol.prediction.ordinaryShotCameraPlan?.time ?? -.infinity) >= sol.prediction.duration)
            self.launchBalls(sol: sol, recorder: recorder)
        }
    }

    /// 微调当前解（K13 草稿层，与 Silu 同契约）：正向重算写入 `adjustmentDraft`，不改 `solutions[]`。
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
        let assessmentParams = constraint.map { searchParams(for: $0) }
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
                    PositionPlaySolver.assess(prediction: pred, constraint: $0, surfaceY: y, params: assessmentParams)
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
                    beyondSpinBudget: beyondSpin, isBankFallback: catalog.isBankFallback,
                    continuationScore: assessment?.continuationScore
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

    /// 上一杆（条 21.3 + G17）：回到上次击打前的**完整状态**——球形、①②③ 角色指派、约束、
    /// 已求出的解（缓存回填，无需重画重求解）、打点/力度/瞄准，均逐字段还原。
    func undoLastShot() {
        guard !isComputing, !temporaryTopDownActive, !isPlaying, canUndoShot, let ctx = lastShotContext else { return }
        restore(from: ctx)
        canUndoShot = false
        canPlayback = false
        lastShotContext = nil
        setStatus("")
    }

    /// 组装当前状态为「上一杆」完整上下文（击打前调用；`play()` 与单测共用同一处捕获逻辑）。
    func makeUndoContext(shot: PlannedShot, prediction: ShotPrediction) -> UndoContext {
        UndoContext(
            snapshot: SolveShotSnapshot(
                before: currentSnapshot(), shot: shot, prediction: prediction,
                solutions: solutions, currentIndex: currentIndex, draft: draft,
                velocity: velocity, spinX: spinX, spinY: spinY,
                allowSideSpin: allowSideSpin, basicPositionOnly: basicPositionOnly),
            ball1Key: ball1Key, ball2Key: ball2Key, ball3Key: ball3Key,
            pocket1Index: pocket1Index, pocket2Index: pocket2Index, armedRole: armedRole, currentRoleLocked: currentRoleLocked,
            perspectiveView: ShotReplayCamera.capture(in: scene),
            ballPoses: scene.captureBallPoses(), rails: scene.railInventory.snapshot())
    }

    /// 把击打前完整快照原样恢复到场景与状态（不重解）。
    func restore(from ctx: UndoContext) {
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        playbackGeneration += 1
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

        // 求解选项须先于 solutions 恢复（同思路页顺序理由）。
        allowSideSpin = snap.allowSideSpin
        basicPositionOnly = snap.basicPositionOnly

        // 选择模型（①②③ 角色指派）。
        ball1Key = ctx.ball1Key
        ball2Key = ctx.ball2Key
        ball3Key = ctx.ball3Key
        pocket1Index = ctx.pocket1Index
        pocket2Index = ctx.pocket2Index
        armedRole = ctx.armedRole
        currentRoleLocked = false
        settlementConsumed = false
        adjustmentIsValid = true

        // 约束草稿（保留落点/落区/过点的视觉与语义分叉）。
        draft = snap.draft
        hasConstraint = snap.draft != nil
        activeTool = .none

        // 解回填（「解还在」，免重解）。catalog 原样回填；击打若用微调则重建草稿层。
        solveGeneration += 1
        isComputing = false
        solutions = snap.solutions
        currentIndex = snap.currentIndex
        adjustmentDraft = nil; adjustmentPreview = nil

        if solutions.indices.contains(currentIndex) {
            let catalog = solutions[currentIndex]
            if Self.shotParamsDiffer(catalog.shot, snap.shot) {
                let assessment = currentConstraint().map {
                    PositionPlaySolver.assess(prediction: snap.prediction, constraint: $0, surfaceY: surfaceY,
                                            params: searchParams(for: $0))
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
                    beyondSpinBudget: catalog.beyondSpinBudget, isBankFallback: catalog.isBankFallback,
                    continuationScore: assessment?.continuationScore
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

    private static func shotParamsDiffer(_ a: PlannedShot, _ b: PlannedShot) -> Bool {
        abs(a.velocity - b.velocity) > 1e-9
            || abs(a.spinX - b.spinX) > 1e-9
            || abs(a.spinY - b.spinY) > 1e-9
    }

    /// 回放上一杆击打过程：退回击打前重播动画，播完回到击打后局面。
    func replayLastShot() {
        boardMemory.save()
        guard !isComputing, !temporaryTopDownActive, !isPlaying, canPlayback, let ctx = lastShotContext else { return }
        let snap = ctx.snapshot
        guard acceptCompletePrediction(snap.prediction),
              let recorder = snap.prediction.recorder, snap.prediction.duration > 0.05 else { return }
        let after = currentSnapshot()
        replayAfterBoard = after
        replayCamera.begin(in: scene)
        replayAfterContext = makeUndoContext(shot: currentSolution?.shot ?? snap.shot, prediction: currentSolution?.prediction ?? snap.prediction)
        ball1Key = ctx.ball1Key; ball2Key = ctx.ball2Key; ball3Key = ctx.ball3Key
        pocket1Index = ctx.pocket1Index; pocket2Index = ctx.pocket2Index
        currentRoleLocked = false; armedRole = ctx.armedRole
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
        if let replayAfterContext { restore(from: replayAfterContext) }
        else { loadBoard(after) }
        replayAfterContext = nil
        scene.railInventory.restore(replayAfterRails)
        scene.restoreBallPoses(replayAfterPoses)
        replayAfterPoses = [:]
        replayCamera.finish(in: scene)
        lastShotContext = ctx
        canUndoShot = ctx != nil
        canPlayback = ctx != nil
        setStatus("回放结束", kind: .feedback)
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
            node.runAction(action) { Task { @MainActor in didFinishBall() } }
        }
        // Start audio after every actual ball action is attached.
        ShotAudioScheduler.shared.play(prediction: sol.prediction)
    }

    /// 回放结束：球停在终点。进袋球离场；若①进袋则**窗口前滑**（老②→新①、老②袋→新①袋、老③→新②），
    /// 否则保留原计划。解/约束随旧布局失效。
    // Internal completion boundary also exercised by deterministic role/undo regression tests.
    func finishStrike(sol: PositionPlaySolution) {
        guard !settlementConsumed else { return }
        settlementConsumed = true
        let cameraSettlement = scene.cameraRig?.takeOrdinaryShotCameraSettlement()
        defer { scene.cameraRig?.completeOrdinaryShotCameraSettlement(cameraSettlement) }
        activeOrdinaryPlayback?.cancelFrameWrites()
        activeOrdinaryPlayback = nil
        scene.railInventory.finishPlayback()
        ShotAudioScheduler.shared.cancel()
        for key in onTableKeys { scene.allBallNodes[key]?.removeAllActions() }
        let potted = Set(sol.prediction.pocketedBalls.map { boardKey(forPredName: $0, shot: sol.shot) })
        for key in potted { scene.hideBall(key: key) }
        let cueScratched = sol.prediction.cuePocketed
        if cueScratched {
            scene.hideBall(key: PositionPlayBall.cueKey)
            place(key: PositionPlayBall.cueKey, normalized: freeNormalizedSlot(), cuePose: .reseat)
        }

        isPlaying = false
        refreshOnTableKeys()

        let ball1Potted = sol.prediction.objectPocketed
        if ball1Potted { rollWindow() } else { dropMissingRoles() }

        solveGeneration += 1
        isComputing = false
        solutions = []
        currentIndex = 0
        draft = nil
        hasConstraint = false
        activeTool = .none
        velocity = 3.0; spinX = 0; spinY = 0
        clearTrajectory()
        clearConstraintNodes()
        scene.hideCueStick()
        refreshOverlays()

        canUndoShot = lastShotContext != nil
        canPlayback = lastShotContext?.snapshot.prediction.recorder != nil

        // An empty table is quiet, including a last-shot scratch with cue reset.
        if objectBallCount == 0 {
            setStatus("")
        } else {
            let prompt = objectBallCount > 2 ? "请选择第二颗球袋口和第三颗球"
                : objectBallCount > 1 ? "请选择第二颗球的袋口" : "请选择第一颗球的袋口"
            setStatus(prompt, kind: .feedback)
        }
        if scene.cameraRig?.observesCloth == true, ball1Potted, !cueScratched,
           ball1Key != nil, pocket1Index >= 0, currentPlayerAim != nil {
            settleTeachingCamera(frameRecommendedTarget: true)
        }
        scheduleAutomaticSolve()
    }

    /// 窗口前滑：老②→新①、老②袋→新①袋、老③→新②；新②袋/新③清空待选。
    private func rollWindow() {
        let onTable = Set(onTableKeys)
        let nb1 = ball2Key.flatMap { onTable.contains($0) ? $0 : nil }
        let nb2 = ball3Key.flatMap { onTable.contains($0) ? $0 : nil }
        ball1Key = nb1
        pocket1Index = nb1 != nil ? pocket2Index : -1
        currentRoleLocked = false
        ball2Key = nb2
        pocket2Index = -1
        ball3Key = nil
        armedRole = nextEmptyRole()
    }

    /// ①未进袋：仅清掉已离场的角色引用。
    private func dropMissingRoles() {
        let onTable = Set(onTableKeys)
        if let k = ball1Key, !onTable.contains(k) { clearRolesReferencing(k) }
        if let k = ball2Key, !onTable.contains(k) { clearRolesReferencing(k) }
        if let k = ball3Key, !onTable.contains(k) { clearRolesReferencing(k) }
        if armedRole == nil { armedRole = nextEmptyRole() }
    }

    private func boardKey(forPredName name: String, shot: PlannedShot) -> String {
        if name == ShotInput.cueBallName { return PositionPlayBall.cueKey }
        if name == ShotInput.targetBallName { return shot.targetKey }
        return name
    }

    // MARK: Reset

    func clearTable() {
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        guard !isPlaying else { return }
        scene.cameraRig?.resetClothForNewBoard()
        invalidateShotHistory()
        currentRoleLocked = false
        scene.hideAllBalls()
        place(key: PositionPlayBall.cueKey, normalized: CanvasPoint(x: 0.3, y: 0.3), cuePose: .reseat)
        ball1Key = nil; ball2Key = nil; ball3Key = nil
        pocket1Index = -1; pocket2Index = -1
        armedRole = .ball1
        refreshOnTableKeys()
        clearConstraint(userInitiated: false)
        invalidateSolutions()
    }

    func resetAll() {
        teachingCameraDecision?.cancel()
        defer { resetTeachingCameraDecision() }
        guard !isPlaying else { return }
        scene.railInventory.clear()
        scene.hideAllBalls()
        clearConstraint(userInitiated: false)
        applyDefaultLayout()
        invalidateSolutions()
    }

    // MARK: - UITest hooks（仅 UI 测试注入确定性状态；生产无对应 launch arg 时永不触发，行为不变）

    /// 直接指派①②③角色（绕过点选流程），供 UITest 确定性摆好扇形/pot-only 局面取证。
    private func setPlanDirect(ball1: String?, pocket1: Int, ball2: String?, pocket2: Int, ball3: String?) {
        ball1Key = ball1; pocket1Index = pocket1
        ball2Key = ball2; pocket2Index = pocket2
        ball3Key = ball3
        armedRole = nextEmptyRole()
        setStatus(hintForState())
        invalidateSolutions()
    }

    /// UITest 场景注入（Q15.1/Q15.2 截图取证）。scenario 见 `PlanThreeView` onAppear。
    func uiTestConfigure(_ scenario: String) {
        guard !isPlaying else { return }
        let cue = CanvasPoint(x: 0.24, y: 0.30)
        let b1 = CanvasPoint(x: 0.52, y: 0.16)
        let b2 = CanvasPoint(x: 0.70, y: 0.34)
        switch scenario {
        case "cornerReturn":
            // Approximate landscape screenshot regression, not an exact user save.
            loadBoard(BoardSnapshot(onTable: [PositionPlayBall.cueKey: .init(x: 0.2056, y: 0.2387),
                "_12": .init(x: 0.5447, y: 0.1580), "_11": .init(x: 0.7038, y: 0.2370),
                "_13": .init(x: 0.8873, y: 0.2683)]))
            setPlanDirect(ball1: "_12", pocket1: 1, ball2: "_11", pocket2: 1, ball3: "_13")
        case "threeBall", "threeBallDimmed":
            loadBoard(BoardSnapshot(onTable: [PositionPlayBall.cueKey: cue, "_1": b1, "_2": b2,
                                             "_3": CanvasPoint(x: 0.86, y: 0.16)]))
            setPlanDirect(ball1: "_1", pocket1: 1, ball2: "_2", pocket2: 3, ball3: "_3")
            if scenario == "threeBallDimmed" {
                activeTool = .region
                toolDrag(startNormalized: CanvasPoint(x: 0.40, y: 0.24),
                         currentNormalized: CanvasPoint(x: 0.58, y: 0.40), ended: true)
            }
        case "twoBall", "twoBallDimmed":
            loadBoard(BoardSnapshot(onTable: [PositionPlayBall.cueKey: cue, "_1": b1, "_2": b2]))
            setPlanDirect(ball1: "_1", pocket1: 1, ball2: "_2", pocket2: 3, ball3: nil)
            if scenario == "twoBallDimmed" {
                activeTool = .region
                toolDrag(startNormalized: CanvasPoint(x: 0.40, y: 0.24),
                         currentNormalized: CanvasPoint(x: 0.58, y: 0.40), ended: true)
            }
        case "oneBall":
            loadBoard(BoardSnapshot(onTable: [PositionPlayBall.cueKey: cue, "_1": b1]))
            setPlanDirect(ball1: "_1", pocket1: 4, ball2: nil, pocket2: -1, ball3: nil)
        case "cleared":
            loadBoard(BoardSnapshot(onTable: [PositionPlayBall.cueKey: cue, "_1": b1]))
            setPlanDirect(ball1: "_1", pocket1: 4, ball2: nil, pocket2: -1, ball3: nil)
            removeFromTable("_1")   // 打进最后一颗（母球留台）⇒ 清台终局
        default:
            break
        }
    }
}


extension PlanThreeViewModel {
    struct SavedBoard: Codable {
        let board: BoardSnapshot
        let ball1, ball2, ball3: String?
        let pocket1, pocket2: Int
        let armed: PlanThreeRole?
        let locked: Bool
        let draft: SolveConstraintDraft?
        let tool: Tool
        let shape: RegionShape
        let passVMin, tolerance: Double
        let allowSideSpin, basicOnly: Bool
        let input: SavedSolveInput?
        let preparedBreak: BreakFlowRunner.SavedInput?
    }
    var savedBoard: SavedBoard? {
        guard !isPlaying, !isDragging, !isDrawingConstraint,
              breakRunner?.isBusy != true, breakRunner?.isMemoryDragging != true else { return nil }
        let input = pendingMemoryInput ?? (solutions.indices.contains(currentIndex) ? currentSolution.map {
            var requested = $0.shot
            requested.velocity = velocity; requested.spinX = spinX; requested.spinY = spinY
            return SavedSolveInput(catalog: solutions[currentIndex].shot, adjusted: requested)
        } : nil)
        return .init(board: boardBeforeBreak ?? currentSnapshot(), ball1: ball1Key, ball2: ball2Key, ball3: ball3Key, pocket1: pocket1Index, pocket2: pocket2Index, armed: armedRole, locked: currentRoleLocked,
            draft: draft, tool: activeTool, shape: regionShape, passVMin: passVMin, tolerance: pointTolerance,
            allowSideSpin: allowSideSpin, basicOnly: basicPositionOnly, input: input, preparedBreak: breakRunner?.savedInput)
    }
    func restoreSavedBoard(_ value: SavedBoard) throws {
        defer { resetTeachingCameraDecision() }
        try BoardMemoryValidation.check(value.board)
        try BoardMemoryValidation.check(value.draft)
        try BoardMemoryValidation.check(value.input)
        try value.preparedBreak?.validate()
        guard value.passVMin.isFinite, value.passVMin >= 0, value.tolerance.isFinite, value.tolerance > 0 else { throw CocoaError(.coderReadCorrupt) }
        let keys = [value.ball1, value.ball2, value.ball3].compactMap { $0 }
        guard Set(keys).count == keys.count, keys.allSatisfy({ value.board.onTable[$0] != nil && !PositionPlayBall.isCue($0) }),
              (-1..<6).contains(value.pocket1), (-1..<6).contains(value.pocket2) else { throw CocoaError(.coderReadCorrupt) }
        stopForDismissal(); cancelBreakFlow()
        resumeSolve = false; resumeAdjustment = false
        pendingMemoryInput = nil
        lastShotContext = nil; canUndoShot = false; canPlayback = false
        scene.hideAllBalls(); scene.railInventory.clear()
        for (key, point) in value.board.onTable { place(key: key, normalized: point) }
        refreshOnTableKeys()
        allowSideSpin = value.allowSideSpin; basicPositionOnly = value.basicOnly
        ball1Key = value.ball1; ball2Key = value.ball2; ball3Key = value.ball3
        pocket1Index = value.pocket1; pocket2Index = value.pocket2
        armedRole = value.armed; currentRoleLocked = value.locked; settlementConsumed = false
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
        defer { resetTeachingCameraDecision() }
        stopForDismissal(); cancelBreakFlow()
        resumeSolve = false; resumeAdjustment = false; pendingMemoryInput = nil
        lastShotContext = nil; canUndoShot = false; canPlayback = false
        allowSideSpin = true; basicPositionOnly = false
        passVMin = 0.3; pointTolerance = 0.02; regionShape = .rect
        activeTool = .none
        activitySuspended = false
        resetAll()
    }
}
