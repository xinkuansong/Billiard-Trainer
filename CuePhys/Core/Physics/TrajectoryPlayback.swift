//
//  TrajectoryPlayback.swift
//  BilliardTrainer
//
//  基于事件快照 + AnalyticalMotion 解析演进的轨迹回放器
//  物理积分路径零改动：在任意时刻 t 精确计算球的位置和旋转
//

import SceneKit
import simd

struct PlaybackBallState {
    let position: SCNVector3
    let velocity: SCNVector3
    let motionState: BallMotionState
    /// 引擎解析演进出的瞬时角速度（SceneKit 世界系，rad/s）。
    ///
    /// 球体姿态由它逐帧积分驱动（v17）：竖轴分量 `y` 即加塞自转，滑动段的转/滑不匹配
    /// （低杆倒旋、定杆不转）也只在这里体现。旧口径「位移弧长 / R + 轴 = ŷ × v̂」只能表达
    /// 纯滚动，会把加塞与倒旋全部丢弃。
    let angularVelocity: SCNVector3
    /// 瞬时运动方向（轨迹/入洞方向用；姿态不再依赖它）
    let moveDirection: SCNVector3
}

/// 球体自转积分（v17）：把世界系角速度 ω 在 Δt 内的转动表示成四元数增量。
///
/// 用法固定为**左乘**——`node.simdOrientation = delta * node.simdOrientation`——因为 ω 在
/// 世界系（球节点父节点即场景根，无旋转），世界系增量须作用在既有姿态之外侧。
/// 不对 ω 做任何视觉缩放（D-v17-3：如实渲染，需要看清用回放倍率慢放）。
enum BallSpinIntegrator {

    static func delta(angularVelocity: SCNVector3, dt: Float) -> simd_quatf {
        let w = simd_float3(angularVelocity.x, angularVelocity.y, angularVelocity.z)
        let mag = simd_length(w)
        guard dt > 0, mag > 1e-6 else { return simd_quatf(angle: 0, axis: simd_float3(0, 1, 0)) }
        return simd_quatf(angle: mag * dt, axis: w / mag)
    }

    /// 逐帧推进球节点姿态。`from`/`to` 取**平均角速度**（梯形积分），使减速段的积分与
    /// 真实转过的角度一致；四元数每帧归一化，防止长回放累积漂移。
    static func advance(node: SCNNode, from: SCNVector3, to: SCNVector3, dt: Float) {
        guard dt > 0 else { return }
        let mean = SCNVector3((from.x + to.x) * 0.5, (from.y + to.y) * 0.5, (from.z + to.z) * 0.5)
        let q = delta(angularVelocity: mean, dt: dt)
        node.simdOrientation = simd_normalize(q * node.simdOrientation)
    }

    /// 单位姿态（目标球 / 测试确定性路径）。
    static let identityOrientation = simd_quatf(angle: 0, axis: simd_float3(0, 1, 0))

    /// 复位球体姿态为单位四元数（目标球；母球请走场景层 home 姿态）。
    static func resetPose(_ node: SCNNode) {
        node.simdOrientation = identityOrientation
    }

    /// 把节点姿态设为给定四元数（已归一化）。
    static func applyPose(_ node: SCNNode, _ orientation: simd_quatf) {
        node.simdOrientation = simd_normalize(orientation)
    }

    /// 均匀随机单位四元数（Shoemake），用于母球新摆球初始朝向。
    static func randomOrientation(
        using rng: inout some RandomNumberGenerator
    ) -> simd_quatf {
        let u1 = Float.random(in: 0..<1, using: &rng)
        let u2 = Float.random(in: 0..<1, using: &rng)
        let u3 = Float.random(in: 0..<1, using: &rng)
        let twoPi: Float = 2 * .pi
        let s1 = sqrt(1 - u1)
        let s2 = sqrt(u1)
        return simd_normalize(simd_quatf(
            ix: s1 * sin(twoPi * u2),
            iy: s1 * cos(twoPi * u2),
            iz: s2 * sin(twoPi * u3),
            r:  s2 * cos(twoPi * u3)
        ))
    }

    static func randomOrientation() -> simd_quatf {
        var rng = SystemRandomNumberGenerator()
        return randomOrientation(using: &rng)
    }
}

/// 球体姿态快照：球键（`cueBall` / `_n`）→ 节点四元数。与 `BoardSnapshot`（位置）配对使用，
/// 恢复某个局面时两者一起写回，姿态才不会在收尾时跳变。
typealias BallPoseSnapshot = [String: simd_quatf]

/// 一颗静止球的完整可见状态：位置 + 姿态。页面级「球形快照」应以它为值类型，恢复时两者一起写回。
struct BallRestState {
    var position: SCNVector3
    var orientation: simd_quatf

    init(position: SCNVector3, orientation: simd_quatf) {
        self.position = position
        self.orientation = orientation
    }

    init(node: SCNNode) {
        self.init(position: node.position, orientation: node.simdOrientation)
    }
}

/// 球体姿态策略（`showBall` 用）。`.reseat` / `.home` 仅对母球有意义，目标球在这两种策略下
/// 回单位姿态；`.unchanged` 对**所有球**生效。
enum CueBallPosePolicy {
    /// 新摆球：抽随机朝向并记为本局 home。
    case reseat
    /// 静帧 / 载入局面：母球恢复 home、目标球单位姿态（确定性画面）。
    case home
    /// 只改位置/显隐，不碰任何球的朝向（击球 / 回放收尾：球停在哪、朝向如何都是事实）。
    case unchanged
}

final class TrajectoryPlayback {
    
    let recorder: TrajectoryRecorder
    let surfaceY: Float
    
    /// 每个球的帧数据缓存（按时间排序，来自 recorder）
    private let sortedFrames: [String: [BallFrame]]
    
    /// 已触发进袋的球名称集合（防止重复触发）
    private(set) var pocketedBalls: Set<String> = []
    
    /// 已触发淡出动画的球（进袋后需要一小段淡出时间）
    private(set) var fadingBalls: [String: Float] = [:]
    
    private let fadeOutDuration: Float = 0.25

    /// 进袋入洞段（#4 v2）单段行程时长上限：入洞以**进袋时真实速度匀速**冲入，不应提前减速；
    /// 上限只为慢速 settle 兜底，避免拖太久。
    static let pocketEntryLegMaxDuration: TimeInterval = 0.30
    /// 撞远端袋弧后回落到袋心的短促 settle 时长。
    static let pocketSettleBackDuration: TimeInterval = 0.12
    /// 进袋后先停顿一拍再淡出（直接消失体验差）：球落到袋心静置 `pocketPauseDuration` 秒后才开始淡出。
    static let pocketPauseDuration: TimeInterval = 0.35
    /// 进袋淡出时长（停顿之后）。
    static let pocketFadeDuration: TimeInterval = 0.25
    /// 进袋收尾总时长上限（入洞 + 回落 + 停顿 + 淡出），供回放/导出收尾对齐。
    static var pocketSettleDuration: TimeInterval {
        pocketEntryLegMaxDuration + pocketSettleBackDuration + pocketPauseDuration + pocketFadeDuration
    }

    // MARK: - Pocket entry (#4 v2：捕获点 → 远端袋弧 → 袋心)

    /// 入洞段路标：依次 move 的目标点与时长。`eased = true` 表示该段 easeOut（撞弧后回落）。
    struct PocketEntryLeg {
        let to: SCNVector3
        let duration: TimeInterval
        let eased: Bool
    }

    /// 求进袋入洞段（显示层，与物理引擎解耦）。
    ///
    /// 引擎在球心抵达落袋孔圈（0.042/0.043m，ADR-P10-09）时捕获球并停止记录，
    /// 「捕获点 → 洞内」这段需要显示层补：球以**进袋时的真实水平速度匀速**冲入洞内
    /// （绝不提前减速）；若速度射线穿过袋口圆，则先在**远端袋弧**处撞壁，再短促回落到袋心；
    /// 射线不穿圆（慢速 settle / 方向缺失）则直接匀速滑到袋心。
    /// - Parameter speedScale: 回放速度倍率（与轨迹回放一致，保证入洞速度视觉连续）。
    static func solvePocketEntry(
        capture: SCNVector3,
        velocity: SCNVector3,
        pocketCenter: SCNVector3,
        pocketRadius: Float,
        speedScale: Float
    ) -> [PocketEntryLeg] {
        let y = capture.y
        let center = SCNVector3(pocketCenter.x, y, pocketCenter.z)
        let vLen = sqrtf(velocity.x * velocity.x + velocity.z * velocity.z)
        let speed = vLen * max(0.05, speedScale)
        // Keep the existing duration cap and zero-speed settle behavior without a speed floor.
        func entryDuration(distance: Float) -> TimeInterval {
            guard speed > 0 else { return pocketEntryLegMaxDuration }
            return min(TimeInterval(distance / speed), pocketEntryLegMaxDuration)
        }

        // 入洞方向：优先沿进袋时速度方向；速度缺失（settle）退化为指向袋心。
        var dirX = velocity.x, dirZ = velocity.z
        if vLen < 0.05 {
            dirX = center.x - capture.x
            dirZ = center.z - capture.z
        }
        let dLen = sqrtf(dirX * dirX + dirZ * dirZ)
        guard dLen > 1e-4 else {
            return [PocketEntryLeg(to: center, duration: pocketSettleBackDuration, eased: true)]
        }
        dirX /= dLen; dirZ /= dLen

        // 远端袋弧碰撞点：射线 capture + t·dir 与「球心可达弧」（袋口圆半径收 0.3R，
        // 球鼻触壁时球心略在弧内）的远交点。
        let rHit = pocketRadius - 0.3 * AngleSceneCalculator.ballRadius
        let fx = capture.x - center.x
        let fz = capture.z - center.z
        let b = fx * dirX + fz * dirZ
        let c = fx * fx + fz * fz - rHit * rHit
        let disc = b * b - c
        var legs: [PocketEntryLeg] = []
        if disc > 0 {
            let tFar = -b + sqrtf(disc)
            if tFar > 1e-3 {
                let hit = SCNVector3(capture.x + dirX * tFar, y, capture.z + dirZ * tFar)
                legs.append(PocketEntryLeg(
                    to: hit,
                    duration: entryDuration(distance: tFar),
                    eased: false
                ))
                legs.append(PocketEntryLeg(to: center, duration: pocketSettleBackDuration, eased: true))
                return legs
            }
        }
        // 射线不穿袋口圆：直接匀速滑到袋心。
        let dist = sqrtf(fx * fx + fz * fz)
        return [PocketEntryLeg(
            to: center,
            duration: entryDuration(distance: dist),
            eased: false
        )]
    }

    /// 入洞段在真实播放秒 `real` 时的位置（导出器逐帧驱动用，与 SCNAction 版同源）。
    /// 超过总时长后停在最后一个路标（袋心）。
    static func pocketEntryPosition(
        start: SCNVector3, legs: [PocketEntryLeg], at real: TimeInterval
    ) -> SCNVector3 {
        var from = start
        var t = real
        for leg in legs {
            if t < leg.duration, leg.duration > 1e-6 {
                var u = Float(t / leg.duration)
                if leg.eased { u = 1 - (1 - u) * (1 - u) }   // easeOut，与 SCNAction 版一致
                return SCNVector3(from.x + (leg.to.x - from.x) * u,
                                  from.y,
                                  from.z + (leg.to.z - from.z) * u)
            }
            t -= leg.duration
            from = leg.to
        }
        return legs.last?.to ?? start
    }

    /// 入洞段总时长。
    static func pocketEntryDuration(_ legs: [PocketEntryLeg]) -> TimeInterval {
        legs.reduce(0) { $0 + $1.duration }
    }

    /// 最近袋口（CAD 孔心 + 孔半径）。入洞动画起点取进袋前一帧真实位置，
    /// 目标按最近袋口查找。
    static func nearestPocket(to p: SCNVector3, surfaceY: Float) -> (center: SCNVector3, radius: Float) {
        let pockets = AngleSceneCalculator.pocketPositions(surfaceY: surfaceY)
        var bestIndex = 0
        var bestDist = Float.greatestFiniteMagnitude
        for (i, c) in pockets.enumerated() {
            let dx = c.x - p.x, dz = c.z - p.z
            let d = dx * dx + dz * dz
            if d < bestDist { bestDist = d; bestIndex = i }
        }
        return (pockets[bestIndex], AngleSceneCalculator.pocketMarkerRadius(index: bestIndex))
    }
    
    var duration: Float {
        return max(recorder.duration, Float(railShot?.timeline.duration ?? 0), Float(recorder.collectionTailsByBallName.values.map(\.end.time).max() ?? 0))
    }

    /// Only the final, event-free interval with one spinning ball may run faster.
    struct BreakSpinTail {
        static let displayLength: Float = 2
        let ballName: String
        let start: Float
        let end: Float

        var displayEnd: Float { start + Self.displayLength }

        func simulationTime(at elapsed: Float) -> Float {
            guard elapsed > start else { return elapsed }
            if elapsed >= displayEnd { return end }
            return start + (elapsed - start) / Self.displayLength * (end - start)
        }
    }

    func finalBreakSpinTail() -> BreakSpinTail? {
        // Local 3D motion has its own intervals, outside the planar frame states.
        guard recorder.localIntervalsByBallName.isEmpty else { return nil }
        let end = recorder.duration
        var start = Float(railShot?.timeline.railMotionEnd ?? 0)
        var lastSpinner: String?
        for (name, frames) in sortedFrames {
            guard let last = frames.last, last.state == .stationary || last.state == .pocketed
            else { return nil }
            if last.state == .pocketed {
                if let tail = recorder.collectionTailsByBallName[name] {
                    start = max(start, Float(tail.end.time))
                    if let fade = Self.fadeStart(of: tail) {
                        start = max(start, Float(fade + Self.pocketFadeDuration))
                    }
                } else if let capture = frames.first(where: { $0.state == .pocketed }) {
                    start = max(start, capture.time + Float(Self.pocketSettleDuration))
                }
            }
            // Work backwards over positive-duration intervals. Equal-time event
            // snapshots are boundaries, not extra motion to show.
            let intervals = zip(frames.dropLast().reversed(), frames.dropFirst().reversed())
            var finalSpin = false
            for (frame, next) in intervals where next.time > frame.time {
                if next.time == end && frame.state == .spinning {
                    guard lastSpinner == nil else { return nil }
                    lastSpinner = name
                    finalSpin = true
                }
                if finalSpin && frame.state == .spinning { continue }
                if finalSpin || frame.state == .rolling || frame.state == .sliding || frame.state == .spinning {
                    start = max(start, next.time)
                    break
                }
            }
        }
        guard let spinner = lastSpinner else { return nil }
        for contact in recorder.contactSounds { start = max(start, contact.time) }
        for contacts in recorder.pocketContactSounds.values {
            for contact in contacts { start = max(start, contact.time) }
        }
        guard end - start > BreakSpinTail.displayLength else { return nil }
        return BreakSpinTail(ballName: spinner, start: start, end: end)
    }

    var collectionPresentationEnd:Float {
        return Float((recorder.collectionTailsByBallName.values.map(\.end.time).max() ?? 0)+Self.pocketPauseDuration+Self.pocketFadeDuration)
    }

    /// Shared by live playback and export; physical position and visual removal
    /// are separate, both addressed by the same simulation clock.
    func collectionOpacity(ballName:String,time:Float)->CGFloat? {
        guard let tail=recorder.collectionTailsByBallName[ballName] else { return nil }
        guard let fadeStart=Self.fadeStart(of:tail) else { return 1 }
        return CGFloat(max(0,min(1,1-(Double(time)-fadeStart)/Self.pocketFadeDuration)))
    }

    /// Spatial (confirmed-capture) tails fade after the pause; W17-D net tails stay
    /// visible in the net unless the FIFO overflow evicted them (`fadeStart` set).
    static func fadeStart(of tail:PocketCollectionTail)->Double? {
        if tail.samples != nil { return tail.fadeStart }
        return tail.end.time+Self.pocketPauseDuration
    }

    /// All recorded ball names (cue + object + colliders) for clearance probes.
    var ballNames: [String] { Array(sortedFrames.keys) }

    /// World centres of **every** ball at simulation time `t`, keyed by ball name
    /// (cue clearance D2 — ids required for per-ball separation latch).
    func allBallCentersByName(at time: Float) -> [String: SCNVector3] {
        var result: [String: SCNVector3] = [:]
        for name in ballNames {
            if let p = stateAt(ballName: name, time: time)?.position {
                result[name] = p
            }
        }
        return result
    }
    
    /// W17-D (DR-299): balls already resting on the pocket rails from earlier shots. Present
    /// only for live scene playback; solver / export playbacks leave it `nil`.
    let railInventory: PocketRailInventory?
    /// Rail occupancy the tails were laid out against (per pocket id).
    let railShot: PocketRailInventory.Shot?
    private let frameWrites: FrameWrites?
    private let cadence: PlaybackCadence?
    private let boundaries: [Double]

    init(recorder: TrajectoryRecorder, surfaceY: Float, railInventory: PocketRailInventory? = nil,
         cancellableFrameWrites: Bool = false, preparePocketTails: Bool = true,
         cadence: PlaybackCadence? = nil, events: [ShotEvent] = []) {
        self.recorder = recorder
        self.surfaceY = surfaceY
        self.railInventory = railInventory
        self.frameWrites = cancellableFrameWrites ? FrameWrites() : nil
        // W17-D: planar pots get their scripted net descent here, once per recorder.
        // Presentation only — verdicts and frames are untouched. Rail residents from earlier
        // shots occupy the lowest slots and are the first the FIFO recycles.
        // A solver / preview playback (no inventory) may already have laid the tails out at
        // the end stop; a scene playback re-lays them against the real rail occupancy.
        self.railShot = railInventory?.beginShot(recorder: recorder)
        // Direct-shot candidate selection may already have attempted this step.
        // Skipping it also preserves the original single attempt on failure.
        if railInventory == nil && preparePocketTails { PocketNetPresentation.attach(to: recorder) }
        
        var sorted: [String: [BallFrame]] = [:]
        for (name, frames) in recorder.framesByBallName {
            sorted[name] = frames.sorted { $0.time < $1.time }
        }
        self.sortedFrames = sorted
        self.cadence = cadence
        // beginShot above can lay out new net/rail tails for this inventory.
        let tails = recorder.collectionTailsByBallName.values
        boundaries = cadence == nil ? [] : (events.map { Double($0.time) }
            + tails.flatMap { [$0.start.time, $0.end.time] }).sorted()
    }
    
    /// 查询指定球在时刻 t 的精确状态
    func stateAt(ballName: String, time: Float) -> PlaybackBallState? {
        if let spatial=recorder.spatialStateAt(ballName:ballName,time:Double(time)) {
            func vector(_ v:SIMD3<Double>)->SCNVector3 { .init(Float(v.x),Float(v.y),Float(v.z)) }
            let velocity=vector(spatial.velocity)
            return PlaybackBallState(position:vector(spatial.position),velocity:velocity,
                motionState:recorder.isBallPocketed(ballName,at:Double(time)) ? .pocketed:.sliding,
                angularVelocity:vector(spatial.omega),moveDirection:velocity.length()>0 ? velocity.normalized():SCNVector3Zero)
        }
        guard let frames = sortedFrames[ballName], !frames.isEmpty else { return nil }
        
        let t = max(0, time)
        
        if frames.count == 1 {
            let f = frames[0]
            return PlaybackBallState(
                position: SCNVector3(f.position.x, surfaceY, f.position.z),
                velocity: f.velocity,
                motionState: f.state,
                angularVelocity: Self.omega(f),
                moveDirection: SCNVector3Zero
            )
        }
        
        if t <= frames[0].time {
            let f = frames[0]
            return PlaybackBallState(
                position: SCNVector3(f.position.x, surfaceY, f.position.z),
                velocity: f.velocity,
                motionState: f.state,
                angularVelocity: Self.omega(f),
                moveDirection: f.velocity.length() > 0.001 ? f.velocity.normalized() : SCNVector3Zero
            )
        }
        
        // 二分查找：找到最后一个 frame.time <= t 的索引
        let idx = binarySearchFloor(frames: frames, time: t)
        let baseFrame = frames[idx]
        
        if baseFrame.state == .pocketed {
            return PlaybackBallState(
                position: SCNVector3(baseFrame.position.x, surfaceY, baseFrame.position.z),
                velocity: SCNVector3Zero,
                motionState: .pocketed,
                angularVelocity: SCNVector3Zero,
                moveDirection: SCNVector3Zero
            )
        }
        
        if baseFrame.state == .stationary {
            return PlaybackBallState(
                position: SCNVector3(baseFrame.position.x, surfaceY, baseFrame.position.z),
                velocity: SCNVector3Zero,
                motionState: .stationary,
                angularVelocity: SCNVector3Zero,
                moveDirection: SCNVector3Zero
            )
        }
        
        // 解析演进：从 baseFrame 推进 dt 到时刻 t
        let dt = t - baseFrame.time
        
        // 限制 dt 不超过下一帧时刻（防止越过事件）
        let maxDt: Float
        if idx + 1 < frames.count {
            maxDt = frames[idx + 1].time - baseFrame.time
        } else {
            maxDt = dt
        }
        let clampedDt = min(dt, maxDt)
        
        let angularVel3 = Self.omega(baseFrame)
        
        let evolved: (position: SCNVector3, velocity: SCNVector3, angularVelocity: SCNVector3)
        
        switch baseFrame.state {
        case .sliding:
            evolved = AnalyticalMotion.evolveSliding(
                position: baseFrame.position,
                velocity: baseFrame.velocity,
                angularVelocity: angularVel3,
                dt: clampedDt
            )
        case .rolling:
            evolved = AnalyticalMotion.evolveRolling(
                position: baseFrame.position,
                velocity: baseFrame.velocity,
                angularVelocity: angularVel3,
                dt: clampedDt
            )
        case .spinning:
            let result = AnalyticalMotion.evolveSpinning(
                position: baseFrame.position,
                angularVelocity: angularVel3,
                dt: clampedDt
            )
            evolved = (result.position, baseFrame.velocity, result.angularVelocity)
        case .stationary, .pocketed:
            evolved = (baseFrame.position, baseFrame.velocity, angularVel3)
        }
        
        let segmentDisplacement = evolved.position - baseFrame.position
        let segmentDistance = segmentDisplacement.length()
        
        let moveDir: SCNVector3
        if evolved.velocity.length() > 0.001 {
            moveDir = evolved.velocity.normalized()
        } else if segmentDistance > 0.0001 {
            moveDir = segmentDisplacement.normalized()
        } else {
            moveDir = SCNVector3Zero
        }
        
        return PlaybackBallState(
            position: SCNVector3(evolved.position.x, surfaceY, evolved.position.z),
            velocity: evolved.velocity,
            motionState: baseFrame.state,
            angularVelocity: evolved.angularVelocity,
            moveDirection: moveDir
        )
    }
    
    /// Position-only consumer for prediction polylines. Keep stateAt's query
    /// precedence and motion arithmetic; playback still consumes the full state.
    func positionAt(ballName: String, time: Float) -> SCNVector3? {
        if let spatial = recorder.spatialStateAt(ballName: ballName, time: Double(time)) {
            return SCNVector3(Float(spatial.position.x), Float(spatial.position.y), Float(spatial.position.z))
        }
        guard let frames = sortedFrames[ballName], !frames.isEmpty else { return nil }
        let t = max(0, time)
        if frames.count == 1 {
            let f = frames[0]
            return SCNVector3(f.position.x, surfaceY, f.position.z)
        }
        if t <= frames[0].time {
            let f = frames[0]
            return SCNVector3(f.position.x, surfaceY, f.position.z)
        }
        let idx = binarySearchFloor(frames: frames, time: t)
        let baseFrame = frames[idx]
        if baseFrame.state == .pocketed || baseFrame.state == .stationary {
            return SCNVector3(baseFrame.position.x, surfaceY, baseFrame.position.z)
        }
        let dt = t - baseFrame.time
        let maxDt: Float
        if idx + 1 < frames.count {
            maxDt = frames[idx + 1].time - baseFrame.time
        } else {
            maxDt = dt
        }
        let clampedDt = min(dt, maxDt)
        let angularVel3 = Self.omega(baseFrame)
        let position: SCNVector3
        switch baseFrame.state {
        case .sliding:
            position = AnalyticalMotion.evolveSliding(
                position: baseFrame.position,
                velocity: baseFrame.velocity,
                angularVelocity: angularVel3,
                dt: clampedDt
            ).position
        case .rolling:
            position = AnalyticalMotion.evolveRolling(
                position: baseFrame.position,
                velocity: baseFrame.velocity,
                angularVelocity: angularVel3,
                dt: clampedDt
            ).position
        case .spinning:
            position = AnalyticalMotion.evolveSpinning(
                position: baseFrame.position,
                angularVelocity: angularVel3,
                dt: clampedDt
            ).position
        case .stationary, .pocketed:
            position = baseFrame.position
        }
        return SCNVector3(position.x, surfaceY, position.z)
    }

    /// 帧内角速度取三分量（`SCNVector4` 的 `w` 位在记录侧未使用）。
    private static func omega(_ frame: BallFrame) -> SCNVector3 {
        SCNVector3(frame.angularVelocity.x, frame.angularVelocity.y, frame.angularVelocity.z)
    }
    
    /// 生成平滑回放动作（推荐替代 `TrajectoryRecorder.action`）。
    ///
    /// `TrajectoryRecorder` 只在**物理事件**（碰撞/吃库/停止）处记录快照，事件之间可能
    /// 跨越很长一段减速/曲线运动。若对事件帧做 `SCNAction.move` 线性插值（或固定步长预烘焙
    /// 关键帧），都会在低速段出现「分段匀速 + 端点突变」的卡顿——尤其末段减速到停。
    ///
    /// 这里改用 `SCNAction.customAction`：在**每一渲染帧**用 `stateAt` 的 `AnalyticalMotion`
    /// 解析解直接求当前时刻位置，按显示刷新率（ProMotion 可达 120Hz）连续插值，任何速度都顺滑；
    /// 球体姿态用引擎角速度 ω 逐帧四元数积分驱动（v17：加塞竖轴自转、低杆倒旋、定杆不转
    /// 都随之上屏，`.spinning` 段位置不动也照转）；进袋时淡出并移除。
    /// 求值与所绘轨迹折线同源、完全吻合。
    /// - Parameter removeOnPocket: 进袋后是否把节点从父节点移除。默认 `true`（一次性回放，
    ///   球进袋即消失）。**可复用回放场景（如分离角页：播放后要复位重显原球）应传 `false`**——
    ///   否则末尾的 `removeFromParentNode` 会与「播放结束复位」竞态，导致目标球被移除后无法恢复
    ///   （reset/拖动均无法重新挂回父节点 → 球永久消失）。`false` 时只淡出、保留节点。
    /// - Parameter maxSimTime: 截断回放的模拟时长上限（秒，模拟时间轴）。默认 `nil` = 整段
    ///   `duration`。**G15：回放/渲染一律播到引擎自然静止（`recorder.duration`），不做
    ///   0.07 m/s 感知截断**——旧「感知静止截断」会把仍在 creep 的球冻在非终点位置，随后
    ///   收尾快照瞬移到真实落点（肉眼「最后一跳」）；播满自然静止后落点已一致，无瞬移。
    ///   各调用方均传 `duration`（等价 `nil`）；此参数保留作通用截断能力。
    func action(for node: SCNNode, ballName: String, speed: Float = 1.0,
                removeOnPocket: Bool = true, maxSimTime: Float? = nil,
                breakSpinTail: BreakSpinTail? = nil,
                onSimulationTimeApplied: ((Float) -> Void)? = nil) -> SCNAction? {
        guard let frames = sortedFrames[ballName], frames.count > 1, duration > 1e-4 else { return nil }

        let cap = min(duration, maxSimTime ?? duration)
        let spd = max(0.05, speed)
        let realDuration = TimeInterval((breakSpinTail?.displayEnd ?? cap) / spd)
        let willPocket = willBePocketed(ballName)
        let clock = speed == 1 && cap == duration && breakSpinTail == nil ? cadence : nil

        // 逐帧回放需要跨帧的可变状态（上一帧模拟时刻与角速度 / 是否已触发淡出）。
        let cursor = PlaybackCursor()
        cursor.lastAngularVelocity = stateAt(ballName: ballName, time: 0)?.angularVelocity ?? SCNVector3Zero

        if let tail=recorder.collectionTailsByBallName[ballName] {
            let fadeEnd=(Self.fadeStart(of:tail) ?? tail.end.time)+Self.pocketFadeDuration
            let end=Double(cap)>=tail.start.time ? max(Double(cap),tail.end.time,fadeEnd):Double(cap)
            if let railAction=railResidencyAction(for:node,ballName:ballName,tail:tail,speed:spd,end:end,cursor:cursor,clock:clock,
                                                 onSimulationTimeApplied:onSimulationTimeApplied) {
                return railAction
            }
            let spatialAction=frameAction(clock: clock, duration:end/Double(spd)) { node,elapsed in
                let t=min(Float(end),Float(elapsed)*spd)
                guard let state=self.stateAt(ballName:ballName,time:t) else { return }
                node.position=state.position
                node.opacity=self.collectionOpacity(ballName:ballName,time:t) ?? 1
                BallSpinIntegrator.advance(node:node,from:cursor.lastAngularVelocity,to:state.angularVelocity,dt:t-cursor.lastSimTime)
                cursor.lastSimTime=t;cursor.lastAngularVelocity=state.angularVelocity
                onSimulationTimeApplied?(min(t, cap))
            }
            // A ball resting in the net (no fade) keeps its node; only faded balls are removed.
            if removeOnPocket,Double(cap)>=tail.start.time,Self.fadeStart(of:tail) != nil {
                return .sequence([spatialAction,.removeFromParentNode()])
            }
            return spatialAction
        }

        // 强引用 self：动画存续期间（绑定在节点上）保证 playback 不被释放；
        // playback 不持有节点，节点 `removeAllActions` 后即解除引用，无循环。
        let evaluate = frameAction(clock: clock, duration: realDuration) { node, elapsed in
            // 进袋后位置/透明度由「沉入 → 停顿 → 淡出」子动作接管，逐帧求值不再覆盖。
            let played = Float(elapsed) * spd
            let tSim = min(breakSpinTail?.simulationTime(at: played) ?? played, cap)
            if cursor.didFade { onSimulationTimeApplied?(tSim); return }
            guard let s = self.stateAt(ballName: ballName, time: tSim) else { return }

            if s.motionState == .pocketed {
                cursor.didFade = true
                // 入洞（#4 v2）：以进袋时的真实速度匀速冲入洞内（不提前减速），
                // 穿圆则先撞远端袋弧再短促回落袋心；球心到袋心后停顿一拍（#9）再淡出。
                let pocket = Self.nearestPocket(to: node.position, surfaceY: self.surfaceY)
                let legs = Self.solvePocketEntry(
                    capture: node.position, velocity: cursor.lastVelocity,
                    pocketCenter: pocket.center, pocketRadius: pocket.radius, speedScale: spd
                )
                var seq: [SCNAction] = legs.map { leg in
                    let move = SCNAction.move(to: leg.to, duration: leg.duration)
                    move.timingMode = leg.eased ? .easeOut : .linear
                    return move
                }
                seq.append(.wait(duration: Self.pocketPauseDuration))
                seq.append(.fadeOut(duration: Self.pocketFadeDuration))
                node.runAction(.sequence(seq))
                onSimulationTimeApplied?(tSim)
                return
            }

            node.position = s.position
            cursor.lastVelocity = s.velocity

            // 姿态按**模拟时间**积分 ω：慢放（speed < 1）时转速同比放慢，与位移一致。
            // 这里不设「有位移才转」的门槛——纯自转（`.spinning`）恰恰是位移为零的那一段。
            BallSpinIntegrator.advance(node: node, from: cursor.lastAngularVelocity,
                                       to: s.angularVelocity, dt: tSim - cursor.lastSimTime)
            cursor.lastSimTime = tSim
            cursor.lastAngularVelocity = s.angularVelocity
            onSimulationTimeApplied?(tSim)
        }

        if willPocket && removeOnPocket {
            // 留够「沉入 + 停顿 + 淡出」时间再移除节点，保证进袋过程可见。
            return SCNAction.sequence([
                evaluate,
                .wait(duration: Self.pocketSettleDuration),
                .removeFromParentNode()
            ])
        }
        return evaluate
    }

    /// W17-D (DR-299) rail residency. The board node plays the table leg and hides at the
    /// pocket mouth; the same action samples the clone's shared net/rail timeline.
    /// A completed page boundary commits the rail state before removing ball actions. Returns `nil` when no inventory
    /// is attached or the tail is not a scripted planar descent (legacy fade path applies).
    private func railResidencyAction(for node:SCNNode,ballName:String,tail:PocketCollectionTail,
                                     speed spd:Float,end:Double,cursor:PlaybackCursor,clock:PlaybackCadence?,
                                     onSimulationTimeApplied:((Float)->Void)?)->SCNAction? {
        guard let inventory = railInventory, let shot = railShot,
              tail.samples != nil, end >= tail.start.time,
              shot.timeline.incoming[ballName] != nil else { return nil }
        inventory.bind(node, alias: ballName, to: shot)
        // The clone is sampled by the board's action, so removing the board action also
        // stops its flight. No independent clone action can outlive a cancelled shot.
        let motion = frameAction(clock: clock, duration: end / Double(spd)) { node, elapsed in
            inventory.withActiveShot(shot) {
                let t = min(end, Double(elapsed) * Double(spd))
                let tableTime = Float(min(t, tail.start.time))
                if let state = self.stateAt(ballName: ballName, time: tableTime) {
                    node.position = state.position
                    BallSpinIntegrator.advance(node: node, from: cursor.lastAngularVelocity,
                        to: state.angularVelocity, dt: tableTime - cursor.lastSimTime)
                    cursor.lastSimTime = tableTime
                    cursor.lastAngularVelocity = state.angularVelocity
                }
                if t >= tail.start.time {
                    inventory.beginTail(alias: ballName, source: node, shot: shot)
                    node.isHidden = true
                }
                inventory.render(shot, at: t)
                onSimulationTimeApplied?(Float(min(t, Double(self.duration))))
            }
        }
        return .sequence([motion, .run { _ in inventory.render(shot, at: end, complete: true) }])
    }

    /// Retire pending and in-flight custom writes before restoring a reusable board node.
    func cancelFrameWrites() {
        frameWrites?.cancel()
    }

    private func frameAction(clock: PlaybackCadence?, duration: TimeInterval,
                             update: @escaping (SCNNode, CGFloat) -> Void) -> SCNAction {
        let apply: (SCNNode, CGFloat) -> Void
        if let clock {
            var sampler = PlaybackSampleClock(boundaries: boundaries)
            apply = { node, elapsed in
                let time = sampler.sample(raw: Double(elapsed), duration: duration, history: clock.history())
                update(node, CGFloat(time))
            }
        } else {
            apply = update
        }
        guard let frameWrites else { return SCNAction.customAction(duration: duration, action: apply) }
        return SCNAction.customAction(duration: duration) { node, elapsed in
            frameWrites.perform { apply(node, elapsed) }
        }
    }

    /// Shared cancellation barrier for planar and spatial SceneKit node writes.
    final class FrameWrites: @unchecked Sendable {
        private let lock = NSLock()
        private var cancelled = false

        func cancel() {
            lock.lock()
            defer { lock.unlock() }
            cancelled = true
        }

        func perform(_ update: () -> Void) {
            lock.lock()
            defer { lock.unlock() }
            guard !cancelled else { return }
            update()
        }
    }

    /// 逐帧回放的跨帧可变游标（`customAction` 闭包按帧调用，需在闭包外保存状态）。
    private final class PlaybackCursor {
        /// 上一帧的模拟时刻（秒）——姿态积分的 Δt 来源。
        var lastSimTime: Float = 0
        /// 上一帧的角速度（梯形积分取两帧均值）。
        var lastAngularVelocity = SCNVector3Zero
        /// 最近一帧的真实速度（进袋瞬间用作入洞方向与速度）。
        var lastVelocity = SCNVector3Zero
        var didFade = false
    }

    /// 标记球已进袋并开始淡出
    func markPocketed(_ ballName: String, at time: Float) {
        guard !pocketedBalls.contains(ballName) else { return }
        pocketedBalls.insert(ballName)
        fadingBalls[ballName] = time
    }
    
    /// 获取球当前应有的不透明度（进袋淡出）
    func opacity(for ballName: String, at time: Float) -> Float {
        guard let fadeStart = fadingBalls[ballName] else { return 1.0 }
        let elapsed = time - fadeStart
        if elapsed >= fadeOutDuration { return 0.0 }
        return 1.0 - (elapsed / fadeOutDuration)
    }
    
    /// 检查球是否会在轨迹中被进袋
    func willBePocketed(_ ballName: String) -> Bool {
        recorder.isBallPocketed(ballName)
    }
    
    /// 检查回放是否已完成（所有球到达最终状态）
    func isComplete(at time: Float) -> Bool {
        return time >= duration
    }

    // MARK: - Binary Search
    
    /// 找到最后一个 frame.time <= targetTime 的索引
    private func binarySearchFloor(frames: [BallFrame], time targetTime: Float) -> Int {
        var lo = 0
        var hi = frames.count - 1
        var result = 0
        
        while lo <= hi {
            let mid = (lo + hi) / 2
            if frames[mid].time <= targetTime {
                result = mid
                lo = mid + 1
            } else {
                hi = mid - 1
            }
        }
        
        return result
    }
}

// Owned by one live scene. No samples from a mirror, another page or a previous interval.
final class PlaybackCadence: @unchecked Sendable {
    private let lock = NSLock()
    private var owner: ObjectIdentifier?
    private var stamps: [Double] = []
    func configure(_ renderer: ObjectIdentifier, requested: Int) {
        let active = requested == 120 ? renderer : nil
        lock.withLock {
            if active != owner {
                owner = active
                stamps.removeAll(keepingCapacity: true)
            }
        }
    }
    func detach(_ renderer: ObjectIdentifier) {
        lock.withLock {
            if owner == renderer {
                owner = nil
                stamps.removeAll(keepingCapacity: true)
            }
        }
    }
    func tick(_ renderer: ObjectIdentifier, at t: Double) {
        lock.withLock {
            guard owner == renderer else { return }
            if stamps.count == 9 { stamps.removeFirst() }
            stamps.append(t)
        }
    }
    func history() -> ArraySlice<Double> { lock.withLock { stamps[...] } }
}

/// Limit phase lag to one 60 Hz interval, never cross an event or the action end.
struct PlaybackSampleClock {
    var previous = 0.0, phase = 0.0, output = 0.0
    let boundaries: [Double]
    mutating func sample(raw: Double, duration: Double, history: ArraySlice<Double>) -> Double {
        if raw == previous { return output }
        defer { previous = raw }
        guard raw > previous, raw < duration, history.count == 9,
              zip(history,history.dropFirst()).allSatisfy({$1 > $0 && $1-$0 <= 1/20.0}) else {
            phase = raw; output = raw
            return raw
        }
        let interval = (history.last!-history.first!)/8
        let target = 1/60.0
        // Midpoints between possible 80, 60, and 48 Hz periods.
        if interval > (1/80.0+target)/2 && interval <= (target+1/48.0)/2 {
            phase = min(raw,max(raw-target,phase+target))
        } else { phase = raw }
        output = max(output,phase)
        if let bound = boundaries.last(where: { $0 <= raw || Float($0) <= Float(raw) }) {
            output = max(output,min(raw,bound))
        }
        return output
    }
}
