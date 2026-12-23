//
//  PositionPlayFreeAimTests.swift
//  CuePhysTests
//
//  走位编排台自由瞄准模式（ADR-P11-03）：坐标契约数值验证 + 自由球直瞄模拟不变量。
//
//  坐标契约（代码真源 `AngleSceneCalculator`，已与 table-geometry.md 交叉核对并以代码为准）：
//  canvasX 增 = sceneX 增；canvasY 增 = sceneZ 增；innerLength = 2×innerWidth ⇒ 方向向量
//  在两系间为均匀缩放且符号保持。
//

import XCTest
import SceneKit
@testable import CuePhys

final class PositionPlayFreeAimTests: XCTestCase {

    private let sY = BTTablePhysics.surfaceY
    private var R: Float { AngleSceneCalculator.ballRadius }

    // MARK: - 坐标契约（金标准样例，禁止脑算 → 数值验证）

    func test_canvasSceneDirectionContract() {
        // 金标准 1：canvas +x（向右）↔ scene +X。
        let right = PositionPlayShotSolver.sceneDirection(fromCanvas: CanvasPoint(x: 1, y: 0))
        XCTAssertEqual(right.x, 1, accuracy: 1e-5)
        XCTAssertEqual(right.z, 0, accuracy: 1e-5)

        // 金标准 2：canvas +y ↔ scene +Z（代码真源 sceneToNormalized：ny 随 z 增）。
        let down = PositionPlayShotSolver.sceneDirection(fromCanvas: CanvasPoint(x: 0, y: 1))
        XCTAssertEqual(down.x, 0, accuracy: 1e-5)
        XCTAssertEqual(down.z, 1, accuracy: 1e-5)

        // 金标准 3：与位置转换函数自洽——canvas 点 (0.5,0.25)→(0.75,0.375) 的位移方向
        // 应等于 sceneDirection(canvas(0.25,0.125)·norm)。
        let a = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: 0.5, y: 0.25), surfaceY: sY)
        let b = AngleSceneCalculator.normalizedToScene(point: CGPoint(x: 0.75, y: 0.375), surfaceY: sY)
        let dispLen = sqrtf(powf(b.x - a.x, 2) + powf(b.z - a.z, 2))
        let dispDir = SCNVector3((b.x - a.x) / dispLen, 0, (b.z - a.z) / dispLen)
        let viaContract = PositionPlayShotSolver.sceneDirection(fromCanvas: CanvasPoint(x: 0.25, y: 0.125))
        XCTAssertEqual(dispDir.x, viaContract.x, accuracy: 1e-4)
        XCTAssertEqual(dispDir.z, viaContract.z, accuracy: 1e-4)

        // 往返：scene → canvas → scene 不变。
        let dir = SCNVector3(0.6, 0, -0.8)
        let roundTrip = PositionPlayShotSolver.sceneDirection(
            fromCanvas: PositionPlayShotSolver.canvasDirection(fromScene: dir)
        )
        XCTAssertEqual(roundTrip.x, 0.6, accuracy: 1e-4)
        XCTAssertEqual(roundTrip.z, -0.8, accuracy: 1e-4)
    }

    // MARK: - 自由球直瞄模拟不变量

    func test_simulateFree_followsAimDirection_andStaysInBounds() {
        // 母球在台心，朝 +X 中速中心球：起始段应沿 +X，全部终位不出界。
        let pred = ShotPredictor.simulateFree(
            cueBall: SCNVector3(0, sY + R, 0),
            aimDir: SCNVector3(1, 0, 0),
            velocity: 2.0, spinX: 0, spinY: 0,
            surfaceY: sY, balls: []
        )
        XCTAssertTrue(pred.feasible)
        XCTAssertGreaterThanOrEqual(pred.cuePath.count, 2, "应有母球轨迹")

        let p0 = pred.cuePath[0], p1 = pred.cuePath[1]
        let dx = p1.x - p0.x, dz = p1.z - p0.z
        let len = sqrtf(dx * dx + dz * dz)
        XCTAssertGreaterThan(len, 0.001)
        XCTAssertGreaterThan(dx / len, 0.99, "起始段应沿 +X 方向")

        let halfL = AngleSceneCalculator.innerLength / 2 + 0.1
        let halfW = AngleSceneCalculator.innerWidth / 2 + 0.1
        for (_, p) in pred.finalPositions {
            XCTAssertLessThanOrEqual(abs(p.x), halfL, "终位不出界（含袋口余量）")
            XCTAssertLessThanOrEqual(abs(p.z), halfW, "终位不出界（含袋口余量）")
        }
    }

    func test_simulateFree_movesBlockingBall() {
        // 正前方 0.3m 摆一颗障碍球，直瞄击打应把它撞开。
        let blockerStart = SCNVector3(0.3, sY + R, 0)
        let pred = ShotPredictor.simulateFree(
            cueBall: SCNVector3(0, sY + R, 0),
            aimDir: SCNVector3(1, 0, 0),
            velocity: 2.5, spinX: 0, spinY: 0,
            surfaceY: sY,
            balls: [ObstacleBall(name: "_5", position: blockerStart)]
        )
        let final5 = pred.finalPositions["_5"]
        XCTAssertNotNil(final5, "被撞球应有终位")
        if let f = final5 {
            let moved = sqrtf(powf(f.x - blockerStart.x, 2) + powf(f.z - blockerStart.z, 2))
            XCTAssertGreaterThan(moved, 0.05, "正面直击应使障碍球明显位移")
        }
        XCTAssertNotNil(pred.firstContact, "应发生球-球碰撞")
        XCTAssertFalse(pred.extraBallPaths.isEmpty, "被带动的球应有轨迹折线")
    }

    // MARK: - 求解器分发 + 模型兼容

    func test_solver_freeShot_endToEnd() {
        let before = BoardSnapshot(onTable: [
            PositionPlayBall.cueKey: CanvasPoint(x: 0.3, y: 0.25),
            "_3": CanvasPoint(x: 0.6, y: 0.25)
        ])
        let shot = PlannedShot(targetKey: "", pocket: "", velocity: 2.2,
                               freeAim: CanvasPoint(x: 1, y: 0))
        let pred = PositionPlayShotSolver.solve(before: before, shot: shot, surfaceY: sY)
        XCTAssertNotNil(pred)
        XCTAssertTrue(pred?.feasible ?? false, "自由球恒可行")
        XCTAssertGreaterThanOrEqual(pred?.cuePath.count ?? 0, 2)
        // 母球朝 +x 直打 0.3m 外同高度的 _3：应发生碰撞并带动它。
        XCTAssertNotNil(pred?.firstContact, "应碰到 _3")
    }

    // MARK: - 球桌外框实测（#3 取景契约：禁止脑算，量出 USDZ 外框）

    @MainActor
    func test_diag_tableOuterBounds() {
        let scene = AngleTrainingScene()
        scene.setupScene(enhancedRendering: false)
        guard let table = scene.tableNode else { return XCTFail("无球桌节点") }
        var minV = SCNVector3(Float.greatestFiniteMagnitude, .greatestFiniteMagnitude, .greatestFiniteMagnitude)
        var maxV = SCNVector3(-Float.greatestFiniteMagnitude, -.greatestFiniteMagnitude, -.greatestFiniteMagnitude)
        table.enumerateHierarchy { node, _ in
            guard node.geometry != nil else { return }
            let (bMin, bMax) = node.boundingBox
            for corner in [SCNVector3(bMin.x, bMin.y, bMin.z), SCNVector3(bMax.x, bMin.y, bMin.z),
                           SCNVector3(bMin.x, bMin.y, bMax.z), SCNVector3(bMax.x, bMin.y, bMax.z),
                           SCNVector3(bMin.x, bMax.y, bMin.z), SCNVector3(bMax.x, bMax.y, bMin.z),
                           SCNVector3(bMin.x, bMax.y, bMax.z), SCNVector3(bMax.x, bMax.y, bMax.z)] {
                let w = node.convertPosition(corner, to: nil)
                minV = SCNVector3(min(minV.x, w.x), min(minV.y, w.y), min(minV.z, w.z))
                maxV = SCNVector3(max(maxV.x, w.x), max(maxV.y, w.y), max(maxV.z, w.z))
            }
        }
        print(String(format: "TABLE-BBOX x:[%.4f, %.4f] z:[%.4f, %.4f] (innerL/2=%.4f innerW/2=%.4f)",
                     minV.x, maxV.x, minV.z, maxV.z,
                     AngleSceneCalculator.innerLength / 2, AngleSceneCalculator.innerWidth / 2))
        // 取景契约（ADR-P11-08）：rig 实测外框半长/半宽应与场景包围盒一致，
        // 且自适应取景在任意竖屏视口下完整覆盖球桌双轴。
        guard let rig = scene.cameraRig else { return XCTFail("无相机 rig") }
        XCTAssertEqual(rig.tableOuterHalfLength, Double(max(abs(minV.x), abs(maxV.x))),
                       accuracy: 0.001, "rig 回填的外框半长与实测不一致")
        XCTAssertEqual(rig.tableOuterHalfWidth, Double(max(abs(minV.z), abs(maxV.z))),
                       accuracy: 0.001, "rig 回填的外框半宽与实测不一致")
        for size in [CGSize(width: 393, height: 700), CGSize(width: 393, height: 540),
                     CGSize(width: 320, height: 480), CGSize(width: 430, height: 800)] {
            rig.fitRotatedTable(viewSize: size)
            let halfV = rig.topDownOrthographicScale
            let halfH = rig.topDownOrthographicScale * Double(size.width / size.height)
            XCTAssertGreaterThanOrEqual(halfV, rig.tableOuterHalfLength, "竖轴未覆盖外框 \(size)")
            XCTAssertGreaterThanOrEqual(halfH, rig.tableOuterHalfWidth, "横轴未覆盖外框 \(size)")
        }
    }

    // MARK: - 障碍球遮挡判定（自动选袋几何闸，金标准样例）

    func test_isPathBlocked_goldenSamples() {
        // 路径：(0,0)→(1,0) 沿 +X，水平面 X–Z。2R = 0.05715。
        let from = SCNVector3(0, sY + R, 0)
        let to = SCNVector3(1, sY + R, 0)

        // 金标准 1：路径中点旁 z=0.03 < 2R ⇒ 挡。
        XCTAssertTrue(AngleSceneCalculator.isPathBlocked(
            from: from, to: to,
            obstacles: [SCNVector3(0.5, sY + R, 0.03)]
        ))
        // 金标准 2：z=0.06 > 2R ⇒ 不挡（刚好能擦过）。
        XCTAssertFalse(AngleSceneCalculator.isPathBlocked(
            from: from, to: to,
            obstacles: [SCNVector3(0.5, sY + R, 0.06)]
        ))
        // 金标准 3：障碍在线段延长线外（x=1.5）⇒ 投影钳到端点，距离 0.5 ⇒ 不挡。
        XCTAssertFalse(AngleSceneCalculator.isPathBlocked(
            from: from, to: to,
            obstacles: [SCNVector3(1.5, sY + R, 0)]
        ))
        // 金标准 4：贴端点（x=1.03, z=0）距端点 0.03 < 2R ⇒ 挡（保守闸）。
        XCTAssertTrue(AngleSceneCalculator.isPathBlocked(
            from: from, to: to,
            obstacles: [SCNVector3(1.03, sY + R, 0)]
        ))
        // 金标准 5：无障碍 ⇒ 不挡。
        XCTAssertFalse(AngleSceneCalculator.isPathBlocked(from: from, to: to, obstacles: []))
    }

    // MARK: - G13 瞄准拖动相对旋转语义（问题集合 v5 · V1）

    /// 屏幕点：绕轴心 `c`、半径 `r`、屏幕方位角 `degFromScreenRightCW`（+x 轴起、y 朝下顺时针为正）。
    private func screenPoint(around c: CGPoint, radius: CGFloat, deg: Double) -> CGPoint {
        let t = deg * .pi / 180
        return CGPoint(x: c.x + radius * CGFloat(cos(t)), y: c.y + radius * CGFloat(sin(t)))
    }

    /// 金标准：手指绕母球公转 Δ° ⇒ 瞄准相对旋转 Δ°（屏幕顺时针为正），远杠杆区增益 1:1。
    func test_aimNudge_relativeRotation_goldenAngles() {
        let cue = CGPoint(x: 200, y: 300)
        let r: CGFloat = 200   // > minLever(≈95.5) ⇒ 无衰减，公转角 == 旋转角

        // 起手在正上方（-90°）。顺时针公转 +15° ⇒ +15°。
        let up = screenPoint(around: cue, radius: r, deg: -90)
        let cw = screenPoint(around: cue, radius: r, deg: -75)
        XCTAssertEqual(AngleSceneCalculator.aimNudgeDegrees(cueScreen: cue, from: up, to: cw),
                       15, accuracy: 0.05, "顺时针公转 15° 应产生 +15° 相对旋转")

        // 逆时针公转 -15° ⇒ -15°。
        let ccw = screenPoint(around: cue, radius: r, deg: -105)
        XCTAssertEqual(AngleSceneCalculator.aimNudgeDegrees(cueScreen: cue, from: up, to: ccw),
                       -15, accuracy: 0.05, "逆时针公转 15° 应产生 -15° 相对旋转")

        // 径向拖动（沿同一射线远离母球）⇒ 不旋转。
        let radialOut = screenPoint(around: cue, radius: r + 60, deg: -90)
        XCTAssertEqual(AngleSceneCalculator.aimNudgeDegrees(cueScreen: cue, from: up, to: radialOut),
                       0, accuracy: 1e-4, "径向拖动不应改变瞄准方向")
    }

    /// 近母球杠杆封顶：半径 < minLever 时角位移按 r/minLever 线性衰减（避免发散）。
    func test_aimNudge_leverAttenuationNearCue() {
        let cue = CGPoint(x: 200, y: 300)
        let r: CGFloat = 50   // < minLever(≈95.493)
        let minLever = 180.0 / Double.pi / 0.6
        let atten = Double(r) / minLever
        let up = screenPoint(around: cue, radius: r, deg: -90)
        let cw = screenPoint(around: cue, radius: r, deg: -70)   // 顺时针公转 +20°
        let expected = 20 * atten
        XCTAssertEqual(Double(AngleSceneCalculator.aimNudgeDegrees(cueScreen: cue, from: up, to: cw)),
                       expected, accuracy: 0.05, "近母球处 20° 公转应衰减到 \(expected)°")
        XCTAssertLessThan(expected, 20, "衰减后应小于原始公转角")
    }

    /// 相对旋转端到端：给定拖动增量 → `rotatedAim` 后 bearing 变化量 == 该增量（屏幕顺时针为正）。
    func test_aimNudge_appliedViaRotatedAim_matchesBearingDelta() {
        let cue = CGPoint(x: 200, y: 300)
        let r: CGFloat = 220
        let from = screenPoint(around: cue, radius: r, deg: -90)
        let to = screenPoint(around: cue, radius: r, deg: -60)   // +30° 顺时针
        let delta = AngleSceneCalculator.aimNudgeDegrees(cueScreen: cue, from: from, to: to)
        XCTAssertEqual(delta, 30, accuracy: 0.1)

        // 当前瞄准 +X（bearing 0） → 旋转 delta → bearing 应恰好增加 delta。
        let base = SCNVector3(1, 0, 0)
        let rotated = AngleSceneCalculator.rotatedAim(base, byDegrees: delta)
        let b0 = AngleSceneCalculator.bearingDeg(of: base)
        let b1 = AngleSceneCalculator.bearingDeg(of: rotated)
        XCTAssertEqual(b1 - b0, delta, accuracy: 0.1, "bearing 变化量应等于拖动相对增量")
    }

    // MARK: - G14 求解触发去抖时序（拖动不求解、停 0.5s 触发）

    @MainActor
    func test_solveDebounce_dragSuppressesUntilIdle() {
        let sched = SolveDebounceScheduler(idleInterval: 0.5, fastInterval: 0.02)
        var captured: [(delay: TimeInterval, work: DispatchWorkItem)] = []
        sched.scheduleAfter = { delay, work in captured.append((delay, work)) }
        var fireCount = 0

        // 模拟一次连续拖动：5 次交互输入。
        for _ in 0..<5 { sched.schedule(interactive: true) { fireCount += 1 } }

        // 拖动过程中：绝不触发求解。
        XCTAssertEqual(fireCount, 0, "拖动中不应触发求解")
        // 交互态一律用 idle 间隔排程。
        XCTAssertEqual(sched.lastScheduledDelay ?? -1, 0.5, accuracy: 1e-9)
        // 前 4 次已被后续输入取消，只剩最后一次待跑。
        XCTAssertEqual(captured.count, 5)
        for i in 0..<4 { XCTAssertTrue(captured[i].work.isCancelled, "第 \(i) 次待跑应被取消") }
        XCTAssertFalse(captured[4].work.isCancelled, "最后一次待跑应存活")
        XCTAssertTrue(sched.hasPending)

        // 停止输入满 idleInterval：最后一次 work 触发一次求解。
        captured[4].work.perform()
        XCTAssertEqual(fireCount, 1, "停 0.5s（无新输入）后只触发一次求解")
    }

    @MainActor
    func test_solveDebounce_discreteUsesFastInterval() {
        let sched = SolveDebounceScheduler(idleInterval: 0.5, fastInterval: 0.02)
        var lastDelay: TimeInterval?
        sched.scheduleAfter = { delay, _ in lastDelay = delay }
        sched.schedule(interactive: false) { }
        XCTAssertEqual(lastDelay ?? -1, 0.02, accuracy: 1e-9, "离散变更应走快速去抖间隔")
        sched.schedule(interactive: true) { }
        XCTAssertEqual(lastDelay ?? -1, 0.5, accuracy: 1e-9, "交互变更应走 idle 去抖间隔")
    }

    func test_plannedShot_codable_backwardCompatible() throws {
        // 旧数据（无 freeAim 字段）应能解码且 isFree == false。
        let legacy = #"{"targetKey":"_1","pocket":"topRight","velocity":3.3,"spinX":0,"spinY":0}"#
        let decoded = try JSONDecoder().decode(PlannedShot.self, from: Data(legacy.utf8))
        XCTAssertFalse(decoded.isFree)
        XCTAssertEqual(decoded.targetKey, "_1")

        // 新自由球往返编解码。
        let free = PlannedShot(targetKey: "", pocket: "", velocity: 1.0,
                               freeAim: CanvasPoint(x: 0.6, y: -0.8))
        let data = try JSONEncoder().encode(free)
        let back = try JSONDecoder().decode(PlannedShot.self, from: data)
        XCTAssertTrue(back.isFree)
        XCTAssertEqual(back.freeAim?.x ?? 0, 0.6, accuracy: 1e-9)
    }
}

@MainActor
final class IdealDirectionIntegrationTests: XCTestCase {
    private var previousDetail: TrajectoryDetail = .full
    override func setUp() {
        super.setUp()
        previousDetail = UserPreferences.shared.trajectoryDetail
        UserPreferences.shared.trajectoryDetail = .full
    }
    override func tearDown() {
        UserPreferences.shared.trajectoryDetail = previousDetail
        super.tearDown()
    }
    func testAimPointExercisesNeverExposeIdealDirection() throws {
        let suite = "v61.exercise." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = AimPointSceneQuizViewModel(limiter: AngleUsageLimiter(defaults: defaults))
        for mode in [AngleTrainingScene.CameraMode.topDown2DRotated, .perspective3D] {
            vm.setupScene(cameraMode: mode)
            vm.setAimWheelDragging(true)
            XCTAssertNil(vm.scene.idealObjectLine)
            XCTAssertNil(vm.closeupSnapshot?.idealLine)
            vm.setAimWheelDragging(false)
        }
    }

    func testMinimalDetailOmitsIdealLayer() {
        let scene = AngleTrainingScene()
        scene.setupScene(enhancedRendering: false)
        UserPreferences.shared.trajectoryDetail = .minimal
        XCTAssertNil(scene.setIdealObjectLine(.init(start: .zero, end: CGPoint(x: 1, y: 0)), detail: .minimal))
        XCTAssertNil(scene.idealObjectLine)
    }

    func testPositionPlayPreviewUpdatesAndIsReplacedByPrediction() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.suspendAuthoringActivity() }
        vm.aimMode = .free
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        vm.handleTableTap(world: target.position)
        vm.setAimWheelDragging(true)
        vm.nudgeFreeAim(byDegrees: 0.2)
        XCTAssertNil(vm.scene.idealObjectLine)
        XCTAssertNil(vm.closeupSnapshot?.ghost)
        XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        vm.setAimWheelDragging(false)
        let deadline = Date().addingTimeInterval(15)
        while (vm.isComputing || vm.solvedShot?.shot.isFree != true), Date() < deadline { try await Task.sleep(for: .milliseconds(50)) }
        let p = try XCTUnwrap(vm.solvedShot?.prediction)
        XCTAssertNil(vm.scene.idealObjectLine)
        let ghost = try XCTUnwrap(vm.scene.ghostBallNode)
        XCTAssertEqual(ghost.isHidden, p.firstCueImpact == nil)
        if let center = p.firstCueImpact?.center {
            XCTAssertEqual(ghost.position.x, center.x, accuracy: 1e-6)
            XCTAssertEqual(ghost.position.z, center.z, accuracy: 1e-6)
        }
        vm.nudgeFreeAim(byDegrees: -0.2)
        XCTAssertTrue(ghost.isHidden, "A new direction invalidates the old predicted contact immediately")
        vm.aimMode = .pocket
        XCTAssertNil(vm.scene.idealObjectLine)
    }

    func testPreviewParameterBoardAndBreakTransitions() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.suspendAuthoringActivity() }
        vm.aimMode = .free
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        vm.handleTableTap(world: target.position)
        vm.velocity = 2.4; vm.spinX = 0.3; vm.spinY = -0.4
        XCTAssertNil(vm.scene.idealObjectLine)
        XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        let position = target.position
        vm.dragMoved(node: target, worldPosition: SCNVector3(position.x + 0.01, position.y, position.z))
        XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        vm.removeFromTable("_1")
        XCTAssertNil(vm.scene.idealObjectLine)
        vm.placeFromPalette("_1", atWorld: position)
        vm.handleTableTap(world: target.position)
        XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        vm.startBreakFlow(game: .nineBall, seed: 61)
        XCTAssertNil(vm.scene.idealObjectLine)
        vm.cancelBreakFlow()
        vm.clearTable()
        XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
    }

    func testSolversClearIdealLayerOnModeChange() async throws {
        let bank = BankShotViewModel(); bank.setupScene(); bank.toggleMode()
        let diamond = DiamondSystemViewModel(); diamond.setupScene(); diamond.toggleMode()
        defer { bank.stopForDismissal(); diamond.stopForDismissal() }
        bank.spinX = 0.5; diamond.spinX = -0.5
        XCTAssertNil(bank.scene.idealObjectLine); XCTAssertNil(diamond.scene.idealObjectLine)
        XCTAssertTrue(try XCTUnwrap(bank.scene.ghostBallNode).isHidden)
        XCTAssertTrue(try XCTUnwrap(diamond.scene.ghostBallNode).isHidden)
        let deadline = Date().addingTimeInterval(20)
        while (bank.freePreviewPrediction == nil || diamond.freePreviewPrediction == nil), Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        for (scene, prediction) in [(bank.scene, bank.freePreviewPrediction), (diamond.scene, diamond.freePreviewPrediction)] {
            let p = try XCTUnwrap(prediction), ghost = try XCTUnwrap(scene.ghostBallNode)
            XCTAssertNil(scene.idealObjectLine)
            XCTAssertEqual(ghost.isHidden, p.firstCueImpact == nil)
            if let hit = p.firstCueImpact {
                XCTAssertEqual(ghost.position.x, hit.center.x, accuracy: 1e-6)
                XCTAssertEqual(ghost.position.z, hit.center.z, accuracy: 1e-6)
            }
        }
        bank.toggleMode(); diamond.toggleMode()
        XCTAssertNil(bank.scene.idealObjectLine); XCTAssertNil(diamond.scene.idealObjectLine)
    }

    func testSharedLayerClearsWithVisualization() {
        let scene = AngleTrainingScene()
        scene.setupScene(enhancedRendering: false)
        let line = IdealObjectDirection.preview(target: .zero, ghost: CGPoint(x: -1, y: 0))?.line
        let node = scene.setIdealObjectLine(line)
        XCTAssertNotNil(node?.parent)
        scene.hideAllVisualization()
        XCTAssertNil(node?.parent)
        XCTAssertNil(scene.idealObjectLine)
    }
}

@MainActor
final class ShotSimulationCameraTests: XCTestCase {
    func testRecordedComposerDraftSurvivesPerspectiveRoundTrip() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 375, height: 480))
        view.scene = vm.scene
        view.pointOfView = vm.scene.cameraNode
        vm.scene.cameraRig?.viewportSize = view.bounds.size
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        let controller = UIViewController()
        controller.view = view
        window.rootViewController = controller
        window.makeKeyAndVisible()
        view.isPlaying = true
        defer { view.isPlaying = false; window.isHidden = true }
        vm.toggleAimMode()
        vm.velocity = 0.6
        let ready = Date().addingTimeInterval(30)
        while vm.isComputing, Date() < ready {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(vm.isComputing)
        XCTAssertNotNil(vm.solvedShot)
        vm.startRecording()
        vm.renameSequence("v63 编辑草稿")
        vm.play()
        let finished = Date().addingTimeInterval(45)
        while vm.isPlaying, Date() < finished {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(vm.isPlaying)
        XCTAssertEqual(vm.sequence.steps.count, 1)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let draft = try encoder.encode(vm.sequence)
        let board = try encoder.encode(vm.currentSnapshot())
        let target = vm.selectedTargetKey
        let pocket = vm.selectedPocketIndex
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        for _ in 0..<3 {
            ShotPlayCamera.setMode(.perspective3D, on: vm)
            XCTAssertTrue(rig.observeWholeTable())
            rig.handleHorizontalSwipe(delta: 40)
            rig.update(deltaTime: 1)
            ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
            XCTAssertTrue(vm.isRecording)
            XCTAssertEqual(try encoder.encode(vm.sequence), draft)
            XCTAssertEqual(try encoder.encode(vm.currentSnapshot()), board)
            XCTAssertEqual(vm.selectedTargetKey, target)
            XCTAssertEqual(vm.selectedPocketIndex, pocket)
        }
        let recorded = try XCTUnwrap(vm.stopRecording())
        XCTAssertEqual(try encoder.encode(recorded), draft)
        let recordedStep = try XCTUnwrap(recorded.steps.first)
        let savedObject = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(recordedStep)) as? [String: Any])
        XCTAssertNil(savedObject["trajectory"])
        // Exercise persisted bytes, not only the in-memory recorder.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".json")
        try draft.write(to: file, options: .atomic)
        defer { do { try FileManager.default.removeItem(at: file) } catch { XCTFail("cleanup: \(error)") } }
        let reloaded = try JSONDecoder().decode(PositionPlaySequence.self, from: Data(contentsOf: file))
        let replay = try XCTUnwrap(SequenceReplayResolver.solve(step: reloaded.steps[0], surfaceY: vm.scene.surfaceY))
        XCTAssertTrue(replay.hasFinalTableState)
        let loaded = vm.loadSequenceForEditing(reloaded)
        XCTAssertEqual(loaded.replayed, 1)
        XCTAssertEqual(try encoder.encode(vm.sequence.steps[0].before), try encoder.encode(recordedStep.before))
        XCTAssertEqual(try encoder.encode(vm.sequence.steps[0].shot), try encoder.encode(recordedStep.shot))
        XCTAssertEqual(try encoder.encode(vm.sequence.steps[0].after), try encoder.encode(recordedStep.after))
        for (key, point) in recordedStep.after.onTable {
            let final = try XCTUnwrap(replay.finalPositions[PositionPlayShotSolver.predName(boardKey: key, shot: recordedStep.shot)])
            let normalized = AngleSceneCalculator.sceneToNormalized(position: final)
            XCTAssertEqual(Double(normalized.x), point.x, accuracy: 0.000001)
            XCTAssertEqual(Double(normalized.y), point.y, accuracy: 0.000001)
        }
    }

    func testViewSwitchAndOrbitPreserveShotAndBoard() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        let editedBall = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        let originalPosition = editedBall.position
        // World X/Z table plane, Y up, metres: exercise an actual edit first.
        vm.dragBegan(node: editedBall)
        vm.dragMoved(node: editedBall, worldPosition: SCNVector3(
            originalPosition.x + 0.03, originalPosition.y, originalPosition.z))
        vm.dragEnded(node: editedBall)
        XCTAssertNotEqual(editedBall.position.x, originalPosition.x)
        vm.selectTarget(node: editedBall)
        vm.selectPocket(at: 2)
        vm.toggleAimMode()
        vm.velocity = 2.4
        vm.spinX = 0.2
        vm.spinY = -0.3
        let deadline = Date().addingTimeInterval(20)
        while vm.isComputing, Date() < deadline {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(vm.isComputing)
        let prediction = try XCTUnwrap(vm.solvedShot).prediction
        let direction = try XCTUnwrap(vm.freeAimDir)
        let balls = vm.scene.allBallNodes.mapValues { $0.position }
        let target = vm.selectedTargetKey
        let pocket = vm.selectedPocketIndex
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        for _ in 0..<3 {
            ShotPlayCamera.setMode(.perspective3D, on: vm)
            XCTAssertFalse(try XCTUnwrap(vm.scene.cameraNode.camera).usesOrthographicProjection)
            let yaw = rig.currentYaw
            rig.handleHorizontalSwipe(delta: 50)
            rig.handleVerticalSwipe(delta: 30)
            rig.update(deltaTime: 1)
            XCTAssertNotEqual(rig.currentYaw, yaw)
            ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
            XCTAssertTrue(try XCTUnwrap(vm.scene.cameraNode.camera).usesOrthographicProjection)
        }
        let afterDirection = try XCTUnwrap(vm.freeAimDir)
        XCTAssertEqual(afterDirection.x, direction.x)
        XCTAssertEqual(afterDirection.y, direction.y)
        XCTAssertEqual(afterDirection.z, direction.z)
        XCTAssertEqual(vm.selectedTargetKey, target)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertEqual(vm.velocity, 2.4)
        XCTAssertEqual(vm.spinX, 0.2)
        XCTAssertEqual(vm.spinY, -0.3)
        let afterPath = try XCTUnwrap(vm.solvedShot).prediction.cuePath
        XCTAssertEqual(afterPath.map { [$0.x, $0.y, $0.z] }, prediction.cuePath.map { [$0.x, $0.y, $0.z] })
        XCTAssertEqual(vm.scene.allBallNodes.mapValues { [$0.position.x, $0.position.y, $0.position.z] },
                       balls.mapValues { [$0.x, $0.y, $0.z] })
        XCTAssertFalse(vm.isPlaying)
        XCTAssertFalse(vm.canReplay)
    }
}


@MainActor
final class CameraModeInterruptionV63Tests: XCTestCase {
    func testInterruptedTopDownCannotOverwriteLatestPerspective() async throws {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 402, height: 600))
        view.scene = scene
        view.pointOfView = scene.cameraNode
        let windowScene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: windowScene)
        let controller = UIViewController()
        controller.view = view
        window.rootViewController = controller
        window.makeKeyAndVisible()
        view.isPlaying = true
        defer { view.isPlaying = false; window.isHidden = true }
        scene.setCameraMode(.perspective3D, animated: false)
        scene.setCameraMode(.topDown2DRotated, animated: true)
        SCNTransaction.flush()
        try await Task.sleep(for: .milliseconds(100))
        scene.setCameraMode(.perspective3D, animated: false)
        _ = view.snapshot()
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(scene.currentCameraMode, .perspective3D)
        XCTAssertFalse(try XCTUnwrap(scene.cameraNode.camera).usesOrthographicProjection)
        XCTAssertFalse(scene.isCameraModeTransitioning)
    }

    func testInterruptedPerspectiveCannotOverwriteLatestTopDown() async throws {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 402, height: 600))
        view.scene = scene
        view.pointOfView = scene.cameraNode
        let windowScene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: windowScene)
        let controller = UIViewController()
        controller.view = view
        window.rootViewController = controller
        window.makeKeyAndVisible()
        view.isPlaying = true
        defer { view.isPlaying = false; window.isHidden = true }
        scene.setCameraMode(.topDown2DRotated, animated: false)
        scene.setCameraMode(.perspective3D, animated: true)
        SCNTransaction.flush()
        try await Task.sleep(for: .milliseconds(100))
        scene.setCameraMode(.topDown2DRotated, animated: false)
        _ = view.snapshot()
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(scene.currentCameraMode, .topDown2DRotated)
        XCTAssertTrue(try XCTUnwrap(scene.cameraNode.camera).usesOrthographicProjection)
        XCTAssertFalse(scene.isCameraModeTransitioning)
    }
}


@MainActor
final class PerspectiveStateV63Tests: XCTestCase {
    func testRestorePreservesPendingDampingAndNextFrame() throws {
        let node = SCNNode()
        node.camera = SCNCamera()
        let rig = CameraRig(cameraNode: node, tableSurfaceY: 0.8)
        rig.handleHorizontalSwipe(delta: 120)
        rig.handleVerticalSwipe(delta: 30)
        rig.update(deltaTime: 1.0 / 60)
        let saved = rig.capturePerspectiveState()
        let position = node.position
        let yaw = rig.currentYaw
        rig.update(deltaTime: 1.0 / 60)
        let nextPosition = node.position
        let nextYaw = rig.currentYaw
        rig.applyTopDown2DRotated()
        rig.restorePerspectiveState(saved)
        XCTAssertEqual(node.position.x, position.x, accuracy: 1e-6)
        XCTAssertEqual(node.position.y, position.y, accuracy: 1e-6)
        XCTAssertEqual(node.position.z, position.z, accuracy: 1e-6)
        XCTAssertEqual(rig.currentYaw, yaw)
        XCTAssertTrue(rig.hasPendingDamping)
        rig.update(deltaTime: 1.0 / 60)
        XCTAssertEqual(node.position.x, nextPosition.x, accuracy: 1e-6)
        XCTAssertEqual(node.position.y, nextPosition.y, accuracy: 1e-6)
        XCTAssertEqual(node.position.z, nextPosition.z, accuracy: 1e-6)
        XCTAssertEqual(rig.currentYaw, nextYaw)
    }

    func testPilotRoundTripRestoresObservationInsteadOfRefocusing() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.handleHorizontalSwipe(delta: 180)
        rig.handleVerticalSwipe(delta: 40)
        rig.snapToTarget()
        let position = vm.scene.cameraNode.position
        let yaw = rig.currentYaw
        let zoom = rig.zoom
        for _ in 0..<3 {
            ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
            ShotPlayCamera.setMode(.perspective3D, on: vm)
            XCTAssertEqual(rig.currentYaw, yaw)
            XCTAssertEqual(rig.zoom, zoom)
            XCTAssertEqual(vm.scene.cameraNode.position.x, position.x, accuracy: 1e-6)
            XCTAssertEqual(vm.scene.cameraNode.position.z, position.z, accuracy: 1e-6)
        }
    }
    private func readyFreeBoard() async throws -> PositionPlayViewModel {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.toggleAimMode()
        let deadline = Date().addingTimeInterval(20)
        while vm.isComputing, Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertFalse(vm.isComputing)
        XCTAssertNotNil(vm.solvedShot)
        return vm
    }

    func testExplicitFocusReplacesSavedObservation() async throws {
        let vm = try await readyFreeBoard()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.handleHorizontalSwipe(delta: 200)
        rig.snapToTarget()
        let observedYaw = rig.currentYaw
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        ShotPlayCamera.focus(on: vm)
        rig.update(deltaTime: 1)
        let focusedYaw = rig.currentYaw
        XCTAssertNotEqual(focusedYaw, observedYaw)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertEqual(rig.currentYaw, focusedYaw, accuracy: 1e-5)
        rig.handleHorizontalSwipe(delta: 80)
        rig.snapToTarget()
        let newObservedYaw = rig.currentYaw
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertEqual(rig.currentYaw, newObservedYaw, accuracy: 1e-5)
    }

    func testNewBoardInvalidatesOldViewButIgnoredEmptyLoadDoesNot() async throws {
        let vm = try await readyFreeBoard()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        vm.loadBoard(BoardSnapshot(onTable: [:]))
        XCTAssertTrue(vm.scene.hasPerspectiveView)
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        vm.loadBoard(BoardSnapshot(onTable: [
            "cueBall": CanvasPoint(x: 0.2, y: 0.2),
            "_1": CanvasPoint(x: 0.7, y: 0.25)
        ]))
        XCTAssertFalse(vm.scene.hasPerspectiveView)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        XCTAssertEqual(rig.currentPivot.x, cue.position.x, accuracy: 1e-5)
        XCTAssertEqual(rig.currentPivot.z, cue.position.z, accuracy: 1e-5)
    }

    func testSwitchDuringStrokePreservesActiveShot() async throws {
        let vm = try await readyFreeBoard()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let prediction = try XCTUnwrap(vm.solvedShot).prediction
        vm.play()
        XCTAssertTrue(vm.isPlaying)
        let status = vm.statusText
        let positions = vm.scene.allBallNodes.mapValues { [$0.position.x, $0.position.y, $0.position.z] }
        for _ in 0..<3 {
            ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
            ShotPlayCamera.setMode(.perspective3D, on: vm)
        }
        XCTAssertTrue(vm.isPlaying)
        XCTAssertEqual(vm.statusText, status)
        XCTAssertEqual(vm.scene.allBallNodes.mapValues { [$0.position.x, $0.position.y, $0.position.z] }, positions)
        XCTAssertEqual(try XCTUnwrap(vm.solvedShot).prediction.cuePath.map { [$0.x, $0.y, $0.z] },
                       prediction.cuePath.map { [$0.x, $0.y, $0.z] })
        XCTAssertFalse(vm.canReplay)
    }

    func testSequencePreparationKeepsStepAndIntentAcrossModes() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        let board = BoardSnapshot(onTable: ["cueBall": CanvasPoint(x: 0.3, y: 0.2)])
        let shot = PlannedShot(targetKey: "", pocket: "", velocity: 1.5,
                               freeAim: CanvasPoint(x: 1, y: 0))
        vm.configureSequence([SequenceStep(before: board, shot: shot, after: board,
            recordedDirection: .init(x: 1, z: 0))])
        vm.enterSequenceMode()
        XCTAssertTrue(vm.isSequenceMode)
        let index = vm.sequenceStepIndex
        let positions = vm.scene.allBallNodes.mapValues { [$0.position.x, $0.position.y, $0.position.z] }
        let direction = try XCTUnwrap(vm.freeAimDir)
        for _ in 0..<3 {
            ShotPlayCamera.setMode(.perspective3D, on: vm)
            ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        }
        XCTAssertTrue(vm.isSequenceMode)
        XCTAssertFalse(vm.isSequencePlaying)
        XCTAssertEqual(vm.sequenceStepIndex, index)
        XCTAssertFalse(vm.sequenceFinished)
        XCTAssertEqual(vm.velocity, shot.velocity)
        XCTAssertEqual(try XCTUnwrap(vm.freeAimDir).x, direction.x)
        XCTAssertEqual(try XCTUnwrap(vm.freeAimDir).z, direction.z)
        XCTAssertEqual(vm.scene.allBallNodes.mapValues { [$0.position.x, $0.position.y, $0.position.z] }, positions)
    }

    func testQuizSubmittedAnswerAndScoreSurviveSharedCameraSwitch() throws {
        let suite = "PerspectiveStateV63Tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults)
        limiter.isPremium = true
        let vm = AimingQuizViewModel(limiter: limiter)
        vm.setupScene(initialCameraMode: .perspective3D)
        vm.userInput = "30"
        vm.submitAnswer()
        let answer = try XCTUnwrap(vm.sessionResults.last)
        let question = try XCTUnwrap(vm.currentQuestion)
        let index = vm.questionIndex
        for _ in 0..<3 {
            vm.scene.setCameraMode(.topDown2DRotated, animated: false)
            vm.scene.setCameraMode(.perspective3D, animated: false)
        }
        XCTAssertEqual(vm.questionIndex, index)
        XCTAssertEqual(vm.userInput, "30")
        XCTAssertEqual(try XCTUnwrap(vm.currentQuestion).cueBall, question.cueBall)
        XCTAssertEqual(try XCTUnwrap(vm.currentQuestion).targetBall, question.targetBall)
        XCTAssertEqual(try XCTUnwrap(vm.sessionResults.last).userAngle, answer.userAngle)
        XCTAssertEqual(try XCTUnwrap(vm.sessionResults.last).error, answer.error)
        XCTAssertEqual(vm.sessionResults.count, 1)
    }

    func testClearResetAndBreakDiscardPreviousViewContext() async throws {
        let vm = try await readyFreeBoard()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        vm.clearTable()
        XCTAssertFalse(vm.scene.hasPerspectiveView)
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        vm.resetAll()
        XCTAssertFalse(vm.scene.hasPerspectiveView)
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        vm.startBreakFlow(game: .chineseEightBall, seed: 63)
        XCTAssertNotNil(vm.breakRunner)
        XCTAssertFalse(vm.scene.hasPerspectiveView)
        vm.cancelBreakFlow()
    }

    func testFirstPerspectiveEntryDuringTwoDimensionalBreakUsesWholeTable() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.startBreakFlow(game: .nineBall, seed: 6302)
        defer { vm.cancelBreakFlow() }
        let runner = try XCTUnwrap(vm.breakRunner)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = CGSize(width: 402, height: 600)
        runner.breakNow()
        XCTAssertEqual(runner.phase, .computing)
        XCTAssertFalse(vm.scene.hasPerspectiveView)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        rig.snapToTarget()
        XCTAssertEqual(rig.currentPivot.x, 0, accuracy: 1e-6)
        XCTAssertEqual(rig.currentPivot.z, 0, accuracy: 1e-6)
        XCTAssertEqual(rig.orbitElevation, abs(AimingCameraConfig.standPitchRad), accuracy: 1e-6)
        XCTAssertTrue(vm.scene.hasPerspectiveView)
        rig.handleHorizontalSwipe(delta: 120)
        rig.snapToTarget()
        let yaw = rig.currentYaw
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertEqual(rig.currentYaw, yaw, accuracy: 1e-6)
        XCTAssertEqual(runner.phase, .computing)
    }

    func testRepeatedModeRequestDoesNotRestoreStaleObservation() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.handleHorizontalSwipe(delta: 200)
        rig.snapToTarget()
        let yaw = rig.currentYaw
        vm.scene.setCameraMode(.perspective3D)
        XCTAssertEqual(rig.currentYaw, yaw)
        XCTAssertFalse(vm.scene.isCameraModeTransitioning)
    }

    func testBallInspectionPreservesShotAndManualCamera() async throws {
        let vm = try await readyFreeBoard()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let key = try XCTUnwrap(vm.selectedTargetKey)
        let target = try XCTUnwrap(vm.scene.allBallNodes[key])
        let aim = try XCTUnwrap(vm.freeAimDir)
        let pocket = vm.selectedPocketIndex
        ShotPlayCamera.inspectBall(key, on: vm)
        rig.snapToTarget()
        let direction = rig.aimDirectionForCurrentYaw()
        let dx = target.position.x - cue.position.x
        let dz = target.position.z - cue.position.z
        let length = hypotf(dx, dz)
        XCTAssertEqual(direction.x, dx / length, accuracy: 0.0001)
        XCTAssertEqual(direction.z, dz / length, accuracy: 0.0001)
        XCTAssertEqual(vm.freeAimDir?.x, aim.x)
        XCTAssertEqual(vm.freeAimDir?.z, aim.z)
        XCTAssertEqual(vm.selectedTargetKey, key)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        rig.handleHorizontalSwipe(delta: 100)
        rig.snapToTarget()
        let manualYaw = rig.targetYaw
        vm.nudgeFreeAim(byDegrees: 1)
        for _ in 0..<120 { rig.update(deltaTime: 1 / 60) }
        XCTAssertEqual(rig.targetYaw, manualYaw)
        ShotPlayCamera.inspectBall(PositionPlayBall.cueKey, on: vm)
        rig.snapToTarget()
        let currentAim = try XCTUnwrap(vm.freeAimDir)
        XCTAssertEqual(rig.aimDirectionForCurrentYaw().x, currentAim.x, accuracy: 0.0001)
        XCTAssertEqual(rig.aimDirectionForCurrentYaw().z, currentAim.z, accuracy: 0.0001)
        let yaw = rig.targetYaw
        ShotPlayCamera.inspectBall("missing", on: vm)
        XCTAssertEqual(rig.targetYaw, yaw)
    }

    func testObservationTargetsDoNotChangeShotSelection() async throws {
        let vm = try await readyFreeBoard()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let target = try XCTUnwrap(vm.selectedTargetKey)
        let pocket = vm.selectedPocketIndex
        let direction = try XCTUnwrap(vm.freeAimDir)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        for key in ["cueBall", target] {
            ShotPlayCamera.observeBall(key, on: vm)
            rig.snapToTarget()
            let node = try XCTUnwrap(vm.scene.allBallNodes[key])
            let center = vm.scene.visualCenter(of: node)
            XCTAssertEqual(rig.currentPivot.x, center.x, accuracy: 1e-5)
            XCTAssertEqual(rig.currentPivot.y, center.y, accuracy: 1e-5)
            XCTAssertEqual(rig.currentPivot.z, center.z, accuracy: 1e-5)
        }
        ShotPlayCamera.observePocket(5, on: vm)
        rig.snapToTarget()
        let focus = AngleSceneCalculator.pocketPositions(surfaceY:vm.scene.surfaceY)[5]
        XCTAssertEqual(rig.currentPivot.z, focus.z, accuracy: 1e-5)
        rig.viewportSize = CGSize(width:402,height:600)
        ShotPlayCamera.observeWholeTable(on: vm)
        rig.snapToTarget()
        XCTAssertEqual(vm.selectedTargetKey, target)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertEqual(try XCTUnwrap(vm.freeAimDir).x, direction.x)
        XCTAssertEqual(try XCTUnwrap(vm.freeAimDir).z, direction.z)
        let pivot = rig.currentPivot
        ShotPlayCamera.observePocket(-1, on: vm)
        ShotPlayCamera.observeBall("missing", on: vm)
        XCTAssertEqual(rig.targetPivot.x, pivot.x)
        XCTAssertEqual(rig.targetPivot.z, pivot.z)
    }

}


@MainActor
final class OrbitInputV63Tests: XCTestCase {
    private func rig() -> (CameraRig, SCNNode) {
        let node = SCNNode(); node.camera = SCNCamera()
        return (CameraRig(cameraNode: node, tableSurfaceY: 0.8), node)
    }

    func testPinchChangesDistanceWithoutPitchOrFOV() throws {
        let (rig, node) = rig()
        let elevation = rig.orbitElevation
        let distance = rig.orbitDistance
        let fov = try XCTUnwrap(node.camera).fieldOfView
        let pitch = node.eulerAngles.x
        rig.handlePinch(scale: 1.2)
        rig.snapToTarget()
        XCTAssertLessThan(rig.orbitDistance, distance)
        XCTAssertEqual(rig.orbitElevation, elevation, accuracy: 1e-6)
        XCTAssertEqual(node.eulerAngles.x, pitch, accuracy: 1e-6)
        XCTAssertEqual(try XCTUnwrap(node.camera).fieldOfView, fov, accuracy: 1e-5)
    }

    func testVerticalDragChangesElevationWithoutDistance() {
        let (rig, node) = rig()
        let distance = rig.orbitDistance
        let elevation = rig.orbitElevation
        let height = node.position.y
        rig.handleVerticalSwipe(delta: 60)
        rig.snapToTarget()
        XCTAssertEqual(rig.orbitDistance, distance, accuracy: 1e-6)
        XCTAssertGreaterThan(rig.orbitElevation, elevation)
        XCTAssertGreaterThan(node.position.y, height)
    }

    func testGestureCancelsAutomaticMoveAtVisiblePose() {
        let (rig, node) = rig()
        rig.enterAiming(cueBallPosition: SCNVector3(0.3,0.8,0.1), targetDirection: SCNVector3(1,0,0))
        rig.update(deltaTime: 0.2)
        let position = node.position
        rig.handleHorizontalSwipe(delta: 0)
        XCTAssertFalse(rig.isTransitioning)
        rig.snapToTarget()
        XCTAssertEqual(node.position.x, position.x, accuracy: 1e-5)
        XCTAssertEqual(node.position.y, position.y, accuracy: 1e-5)
        XCTAssertEqual(node.position.z, position.z, accuracy: 1e-5)
    }

    func testManualObservationDisablesAutomaticCueAnchorUntilAimReturns() {
        let (rig, _) = rig()
        let cue = SCNVector3(0.3, 0.828575, 0.1)
        let direction = SCNVector3(1, 0, 0)
        rig.enterAiming(cueBallPosition: cue, targetDirection: direction)
        XCTAssertFalse(rig.allowsCueScreenAnchor)
        rig.update(deltaTime: 1)
        XCTAssertTrue(rig.allowsCueScreenAnchor)
        rig.handleHorizontalSwipe(delta: 80)
        rig.snapToTarget()
        XCTAssertFalse(rig.allowsCueScreenAnchor)
        let saved = rig.capturePerspectiveState()
        rig.applyTopDown2DRotated()
        rig.restorePerspectiveState(saved)
        XCTAssertFalse(rig.allowsCueScreenAnchor)
        rig.enterAiming(cueBallPosition: cue, targetDirection: direction)
        rig.update(deltaTime: 1)
        XCTAssertTrue(rig.allowsCueScreenAnchor)
        rig.observe(at: SCNVector3(-1.27, 0.8, -0.635))
        XCTAssertFalse(rig.allowsCueScreenAnchor)
    }

    func testIndependentOrbitRestoresAndSettles() {
        let (rig, _) = rig()
        rig.handleVerticalSwipe(delta: 60)
        rig.handlePinch(scale: 1.2)
        let saved = rig.capturePerspectiveState()
        rig.applyTopDown2DRotated()
        rig.restorePerspectiveState(saved)
        for _ in 0..<200 { rig.update(deltaTime: 1.0 / 60) }
        XCTAssertFalse(rig.hasPendingDamping)
        let distance = rig.orbitDistance
        rig.handleVerticalSwipe(delta: 20)
        rig.snapToTarget()
        XCTAssertEqual(rig.orbitDistance, distance, accuracy: 1e-5)
    }
    func testElevationBoundsKeepOpticalAxisAboveInversion() {
        let (rig, node) = rig()
        rig.enterObservation(cueBallPosition: SCNVector3(0,0.8,0), aimDirection: SCNVector3(1,0,0))
        rig.update(deltaTime: 1)
        for delta: Float in [10000, -10000] {
            rig.handleVerticalSwipe(delta: delta)
            rig.snapToTarget()
            XCTAssertGreaterThanOrEqual(node.eulerAngles.x, -.pi / 2 - 1e-5)
            XCTAssertLessThan(node.eulerAngles.x, 0)
            XCTAssertGreaterThan(node.position.y, 0.8)
        }
    }

    func testObservationCentersActualWorldPoint() throws {
        let (rig, camera) = rig()
        let scene = SCNScene(); scene.rootNode.addChildNode(camera)
        let view = SCNView(frame: CGRect(x:0,y:0,width:402,height:600))
        view.scene = scene; view.pointOfView = camera
        let point = SCNVector3(0.4,0.828575,-0.3)
        rig.observe(at: point); rig.snapToTarget()
        SCNTransaction.flush(); view.layoutIfNeeded(); _ = view.snapshot()
        let projected = view.projectPoint(point)
        XCTAssertEqual(projected.x, 201, accuracy: 1)
        XCTAssertEqual(projected.y, 300, accuracy: 1)
    }

    func testClosestLowestOrbitClearsLoadedTableAcrossPocketPivots() throws {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let table = try XCTUnwrap(scene.tableNode)
        let rig = try XCTUnwrap(scene.cameraRig)
        let camera = try XCTUnwrap(scene.cameraNode.camera)
        let bounds = table.boundingBox
        var highestY = -Float.greatestFiniteMagnitude
        for x in [bounds.min.x, bounds.max.x] {
            for y in [bounds.min.y, bounds.max.y] {
                for z in [bounds.min.z, bounds.max.z] {
                    highestY = max(highestY, table.convertPosition(SCNVector3(x,y,z), to: nil).y)
                }
            }
        }
        let pivots = AngleSceneCalculator.pocketPositions(surfaceY: scene.surfaceY)
            + [SCNVector3(0, scene.surfaceY, 0)]
        for pivot in pivots {
            for yaw: Float in [0, .pi / 2, .pi, 3 * .pi / 2] {
                rig.observe(at: pivot)
                rig.targetYaw = yaw
                rig.handleVerticalSwipe(delta: -10000)
                rig.handlePinch(scale: 100)
                rig.snapToTarget()
                // Bound the whole near plane by its corner radius, including
                // the widest tested viewport (iPad 744 × 900).
                let tanV = tan(Double(camera.fieldOfView) * .pi / 360)
                let tanH = tanV * 744 / 900
                let nearRadius = Float(camera.zNear * sqrt(1 + tanV*tanV + tanH*tanH))
                XCTAssertGreaterThan(scene.cameraNode.position.y - nearRadius, highestY,
                                     "Closest low orbit must stay above the loaded table, pivot=\(pivot), yaw=\(yaw)")
            }
        }
    }

    func testWholeTableFitsActualViewportAcrossYawAndSizes() {
        for size in [CGSize(width:375,height:500), CGSize(width:402,height:650), CGSize(width:744,height:900)] {
            for yaw: Float in [0, .pi/4, .pi/2, .pi] {
                let (rig,camera) = rig()
                let scene = SCNScene(); scene.rootNode.addChildNode(camera)
                let view = SCNView(frame: CGRect(origin:.zero,size:size))
                view.scene = scene; view.pointOfView = camera
                rig.viewportSize = size
                rig.setAimYaw(yaw)
                XCTAssertTrue(rig.observeWholeTable())
                rig.snapToTarget()
                SCNTransaction.flush(); view.layoutIfNeeded(); _ = view.snapshot()
                let opticalCenter = view.projectPoint(rig.currentPivot)
                XCTAssertEqual(opticalCenter.x, Float(size.width/2), accuracy:1)
                XCTAssertEqual(opticalCenter.y, Float(size.height/2), accuracy:1)
                for x in [-Float(rig.tableOuterHalfLength), Float(rig.tableOuterHalfLength)] {
                    for z in [-Float(rig.tableOuterHalfWidth), Float(rig.tableOuterHalfWidth)] {
                        for y: Float in [0.8, 0.8 + 2*BallPhysics.radius] {
                            let p = view.projectPoint(SCNVector3(x,y,z))
                            XCTAssertGreaterThanOrEqual(p.x, 0)
                            XCTAssertLessThanOrEqual(p.x, Float(size.width))
                            XCTAssertGreaterThanOrEqual(p.y, 0)
                            XCTAssertLessThanOrEqual(p.y, Float(size.height))
                            XCTAssertGreaterThan(p.z,0)
                            XCTAssertLessThan(p.z,1)
                        }
                    }
                }
            }
        }
    }

}

extension IdealDirectionIntegrationTests {
    func testP01AimPointPanEditsDraftAndPreservesSubmittedAnswer() throws {
        let suite = "p01-aim-point-\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = AimPointSceneQuizViewModel(limiter: AngleUsageLimiter(defaults: defaults))
        vm.setupScene(cameraMode: .topDown2D, autoStart: false)
        let geometry = AngleQuestion(targetBall: .init(x: 0.66, y: 0.40), cueBall: .init(x: 0.44, y: 0.45),
                                     pocket: AngleCalculator.pockets[1], actualAngle: 15,
                                     pocketType: .corner, pocketIndex: 1)
        vm.startTest(questions: [.init(id: UUID(), geometry: geometry, side: 1, cueBand: .middle, pocketBand: .middle)])
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = CGSize(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        XCTAssertTrue(vm.requestPlayerView(.thirdPerson, animated: false))
        let before = try XCTUnwrap(vm.currentPlayerAim)
        XCTAssertTrue(vm.canNudgeP01DraftAim)
        vm.nudgeP01DraftAim(byDegrees: 8)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        vm.nudgeP01DraftAim(byDegrees: -0.5)
        let submittedAim = try XCTUnwrap(vm.currentPlayerAim)
        XCTAssertNotEqual(SIMD2(before.x, before.z), SIMD2(submittedAim.x, submittedAim.z))
        XCTAssertEqual(rig.p01Snapshot?.shot.aim.x ?? .nan, submittedAim.x, accuracy: 0.0001)
        let address = try XCTUnwrap(rig.p01Snapshot)
        vm.beginTemporaryTopDown()
        XCTAssertTrue(vm.temporaryTopDownActive)
        XCTAssertFalse(vm.canNudgeP01DraftAim)
        vm.nudgeP01DraftAim(byDegrees: 30)
        vm.endTemporaryTopDown()
        XCTAssertEqual(rig.p01Snapshot?.pose, address.pose)
        XCTAssertEqual(rig.p01Snapshot?.shot, address.shot)
        XCTAssertTrue(vm.run.firstAnswers.isEmpty)
        vm.submit()
        XCTAssertEqual(vm.phase, .showingResult)
        XCTAssertFalse(vm.canNudgeP01DraftAim)
        vm.nudgeP01DraftAim(byDegrees: 12)
        XCTAssertEqual(vm.currentPlayerAim?.x, submittedAim.x)
        XCTAssertEqual(vm.currentPlayerAim?.z, submittedAim.z)
        XCTAssertEqual(vm.run.firstAnswers.count, 1)
    }

    func testAimResultKeepsUserDirectionAndQuestion() throws {
        let suite = "sceneRules." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = AimPointSceneQuizViewModel(limiter: AngleUsageLimiter(defaults: defaults))
        vm.setupScene(cameraMode: .topDown2D)
        let direction = try XCTUnwrap(vm.currentPlayerAim)
        vm.submit()
        let question = try XCTUnwrap(vm.question)
        vm.submit()
        XCTAssertEqual(vm.phase, .showingResult)
        XCTAssertEqual(vm.sessionResults.count, 1)
        XCTAssertEqual(vm.currentPlayerAim?.x, direction.x)
        XCTAssertEqual(vm.currentPlayerAim?.z, direction.z)
        XCTAssertEqual(vm.question?.cueBall, question.cueBall)
        XCTAssertEqual(vm.phase, .showingResult)
        vm.submit()
        XCTAssertEqual(vm.sessionResults.count, 1)
    }

}

@MainActor
final class CueScratchLifecycleV63Tests: XCTestCase {
    func testScratchPlaybackRedoAndPaletteRestoreAcrossViews() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.clearTable()
        vm.toggleAimMode()
        let cueKey = PositionPlayBall.cueKey
        let cuePosition = SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, -0.45)
        vm.placeFromPalette(cueKey, atWorld: cuePosition)
        vm.velocity = 1.5
        vm.handleTableTap(world: AngleSceneCalculator.pocketPositions(surfaceY: vm.scene.surfaceY)[4])
        let solveDeadline = Date().addingTimeInterval(30)
        while vm.isComputing, Date() < solveDeadline {
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTAssertFalse(vm.isComputing)
        let prediction = try XCTUnwrap(vm.solvedShot?.prediction)
        XCTAssertTrue(prediction.hasFinalTableState)
        XCTAssertTrue(prediction.cuePocketed)
        // W17-D: the planar scratch gets a deterministic net tail on playback — cue rests
        // on the lowest slot of the tapped middle pocket and never fades.
        let scratchRecorder = try XCTUnwrap(prediction.recorder)
        let scratchPlayback = TrajectoryPlayback(recorder: scratchRecorder, surfaceY: vm.scene.surfaceY + BallPhysics.radius)
        let scratchTail = try XCTUnwrap(scratchRecorder.collectionTailsByBallName[ShotInput.cueBallName])
        XCTAssertNil(scratchTail.fadeStart)
        let scratchPocket = try XCTUnwrap(TableGeometry.chineseEightBallCuePhys(surfaceY: vm.scene.surfaceY).pockets.first { $0.id == "pocket_4" })
        let scratchNet = PocketNetPresentation.NetPocket(pocket: scratchPocket, surfaceY: Double(vm.scene.surfaceY))
        XCTAssertEqual(scratchTail.end.position, scratchNet.slots(ballRadius: Double(BallPhysics.radius))[0])
        XCTAssertEqual(scratchPlayback.collectionOpacity(ballName: ShotInput.cueBallName, time: scratchPlayback.duration + 2), 1)

        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 402, height: 700))
        view.scene = vm.scene
        view.pointOfView = vm.scene.cameraNode
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        let controller = UIViewController()
        controller.view = view
        window.rootViewController = controller
        window.makeKeyAndVisible()
        view.isPlaying = true
        defer { view.isPlaying = false; window.isHidden = true }
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        try await Task.sleep(for: .milliseconds(600))
        try XCTUnwrap(vm.scene.cameraRig).snapToTarget()
        let shotView = vm.scene.cameraNode.transform
        let rules = ChineseEightBallRules()
        var settledCount = 0
        vm.onShotSettled = { facts in
            settledCount += 1
            XCTAssertTrue(facts.cuePocketed)
            XCTAssertTrue(rules.judge(facts).ballInHand)
        }
        func waitForPlayback() async throws {
            let deadline = Date().addingTimeInterval(20)
            while vm.isPlaying, Date() < deadline {
                try await Task.sleep(for: .milliseconds(100))
            }
            XCTAssertFalse(vm.isPlaying, "Scene playback must reach its completion callback")
        }
        vm.play()
        XCTAssertTrue(vm.isPlaying)
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        try await waitForPlayback()
        XCTAssertEqual(settledCount, 1)
        XCTAssertFalse(vm.onTableKeys.contains(cueKey))
        XCTAssertTrue(try XCTUnwrap(vm.scene.allBallNodes[cueKey]).isHidden)
        XCTAssertTrue(vm.canPlayback)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.handleHorizontalSwipe(delta: 160)
        rig.snapToTarget()
        let observationView = vm.scene.cameraNode.transform
        XCTAssertFalse(SCNMatrix4EqualToMatrix4(observationView, shotView))
        for _ in 0..<2 {
            vm.replayLastShot()
            XCTAssertTrue(vm.isPlaying)
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(vm.scene.cameraNode.transform, shotView),
                          "Replay must restore the original shot view before cue stroke")
            try await waitForPlayback()
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(vm.scene.cameraNode.transform, observationView),
                          "Replay must return to the view captured by this replay")
        }
        XCTAssertEqual(settledCount, 1, "Replay must not judge the shot again")
        XCTAssertFalse(vm.onTableKeys.contains(cueKey))
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        try await Task.sleep(for: .milliseconds(600))
        vm.replayLastShot()
        XCTAssertEqual(vm.cameraMode, .topDown2DRotated)
        XCTAssertTrue(try XCTUnwrap(vm.scene.cameraNode.camera).usesOrthographicProjection)
        try await waitForPlayback()
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(vm.scene.cameraNode.transform, observationView),
                      "A 2D replay must preserve the observation saved for the next 3D entry")
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        try await Task.sleep(for: .milliseconds(600))
        vm.replayCurrent()
        XCTAssertEqual(vm.cameraMode, .topDown2DRotated, "Undo must keep the selected 2D mode")
        XCTAssertTrue(try XCTUnwrap(vm.scene.cameraNode.camera).usesOrthographicProjection)
        XCTAssertTrue(vm.onTableKeys.contains(cueKey))
        let restored = try XCTUnwrap(vm.scene.allBallNodes[cueKey])
        XCTAssertFalse(restored.isHidden)
        XCTAssertEqual(restored.position.z, cuePosition.z, accuracy: 0.0001)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(vm.scene.cameraNode.transform, shotView),
                      "Returning to 3D after undo must recover the pre-shot camera")
        vm.removeFromTable(cueKey)
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        vm.placeFromPalette(cueKey)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertTrue(vm.onTableKeys.contains(cueKey))
        XCTAssertFalse(restored.isHidden)
        XCTAssertEqual(restored.opacity, 1)
        XCTAssertEqual(settledCount, 1)
    }
}


@MainActor
final class DailyPreviewWorkTests: XCTestCase {
    func testRetainedLinesReuseNodesMaterialsAndUnchangedGeometry() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(mobileRendering: true)
        let a = AimCloseupSegment(start: CGPoint(x: -0.4, y: 0), end: CGPoint(x: 0.4, y: 0.1))
        let b = AimCloseupSegment(start: CGPoint(x: -0.4, y: 0), end: CGPoint(x: 0.5, y: 0.2))
        let solid = try XCTUnwrap(scene.setFreeAimPreviewLine(a))
        let dashed = try XCTUnwrap(scene.setIdealObjectLine(a))
        let dash = try XCTUnwrap(dashed.childNodes.first)
        let solidGeometry = try XCTUnwrap(solid.geometry)
        let dashGeometry = try XCTUnwrap(dash.geometry)
        let solidMaterial = try XCTUnwrap(solidGeometry.firstMaterial)
        let dashMaterial = try XCTUnwrap(dashGeometry.firstMaterial)
        for _ in 0..<100 {
            XCTAssertTrue(scene.setFreeAimPreviewLine(a) === solid)
            XCTAssertTrue(scene.setIdealObjectLine(a) === dashed)
            XCTAssertTrue(solid.geometry === solidGeometry)
            XCTAssertTrue(dash.geometry === dashGeometry)
        }
        XCTAssertTrue(scene.setFreeAimPreviewLine(b) === solid)
        XCTAssertTrue(scene.setIdealObjectLine(b) === dashed)
        XCTAssertTrue(dashed.childNodes.first === dash)
        XCTAssertTrue(solid.geometry?.firstMaterial === solidMaterial)
        XCTAssertTrue(dash.geometry?.firstMaterial === dashMaterial)
        scene.hideAllVisualization()
        XCTAssertNil(solid.parent)
        XCTAssertNil(dashed.parent)
        XCTAssertTrue(scene.setFreeAimPreviewLine(b) === solid)
        XCTAssertTrue(scene.setIdealObjectLine(b) === dashed)
        // Completely clipped input must clear old geometry, and re-entry must restore it.
        let outside = AimCloseupSegment(start: CGPoint(x: 5, y: 5), end: CGPoint(x: 6, y: 6))
        _ = scene.setFreeAimPreviewLine(outside)
        _ = scene.setIdealObjectLine(outside)
        XCTAssertNil(solid.geometry)
        XCTAssertNil(dash.geometry)
        _ = scene.setFreeAimPreviewLine(a)
        _ = scene.setIdealObjectLine(a)
        XCTAssertNotNil(solid.geometry)
        XCTAssertNotNil(dash.geometry)
        XCTAssertEqual(scene.rootNode.childNodes.filter { $0.name == "freeAimPreview" }.count, 1)
        XCTAssertEqual(scene.rootNode.childNodes.filter { $0.name == "idealObjectDirection" }.count, 1)
    }

    func testGeometryDependenciesIgnorePowerButInvalidateForAimAndBoard() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene(mobileRendering: true)
        vm.aimMode = .free
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        vm.handleTableTap(world: target.position)
        vm.recompute(interactive: true) // settle the near-band hysteresis input
        let first = try XCTUnwrap(vm.freeAimContact)
        var emissions = 0
        let subscription = vm.$freeAimContact.dropFirst().sink { _ in emissions += 1 }
        defer { subscription.cancel(); vm.clearTable() }
        for _ in 0..<20 { vm.recompute(interactive: true) }
        vm.velocity += 0.1
        vm.spinX += 0.1
        vm.spinY += 0.1
        XCTAssertEqual(emissions, 0, "Power/spin do not change the first-contact geometry")
        XCTAssertEqual(vm.freeAimContact?.targetKey, first.targetKey)
        vm.nudgeFreeAim(byDegrees: 0.2)
        XCTAssertGreaterThan(emissions, 0)
        let aimEmissions = emissions
        vm.dragMoved(node: target, worldPosition: SCNVector3(target.position.x + 0.01, target.position.y, target.position.z))
        XCTAssertGreaterThan(emissions, aimEmissions)
        vm.clearTable()
        XCTAssertNil(vm.freeAimContact)
        XCTAssertNil(vm.scene.rootNode.childNode(withName: "freeAimPreview", recursively: false))
    }

    func testUnrelatedUpdatesDoNotExtendRenderWindowButActivityDoes() {
        let scene = AngleTrainingScene()
        let coordinator = AngleSceneView.Coordinator(scene: scene, cameraMode: .topDown2DRotated, interactionMode: .cameraControl)
        coordinator.updateContentActivity(false, cameraMode: .topDown2DRotated)
        let initial = coordinator.interactiveUntil
        for _ in 0..<100 { coordinator.updateContentActivity(false, cameraMode: .topDown2DRotated) }
        XCTAssertEqual(coordinator.interactiveUntil, initial)
        coordinator.updateContentActivity(true, cameraMode: .topDown2DRotated)
        XCTAssertGreaterThan(coordinator.interactiveUntil, initial)
        XCTAssertEqual(coordinator.contentIsAnimating, true)
        let playing = coordinator.interactiveUntil
        coordinator.updateContentActivity(true, cameraMode: .perspective3D)
        XCTAssertGreaterThan(coordinator.interactiveUntil, playing)
        coordinator.updateContentActivity(nil, cameraMode: .perspective3D)
        XCTAssertNil(coordinator.contentIsAnimating, "Legacy consumers retain continuous activity")
        coordinator.updateContentActivity(false, cameraMode: .topDown2DRotated)
        coordinator.updateViewport(CGSize(width: 400, height: 700))
        let layout = coordinator.interactiveUntil
        coordinator.updateViewport(CGSize(width: 400, height: 700))
        XCTAssertEqual(coordinator.interactiveUntil, layout)
        coordinator.updateViewport(CGSize(width: 700, height: 400))
        XCTAssertGreaterThan(coordinator.interactiveUntil, layout, "A stationary view must wake to refit after resize")
    }
}

@MainActor
final class DailyPocketCameraTimingTests: XCTestCase {
    private func ready(_ vm: PositionPlayViewModel, until predicate: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(15)
        while !predicate(), Date() < deadline {
            vm.scene.cameraRig?.update(deltaTime: 0.02)
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertTrue(predicate(), "Timed out: \(vm.statusText)")
    }

    private func fixture(policy: ShotCameraPolicy = .legacy) async throws -> (PositionPlayViewModel, SCNView, UIWindow) {
        let vm = PositionPlayViewModel()
        vm.scene.configureDailyClearanceRendering()
        vm.setupScene(); vm.enablePlayerCameraControls(policy: policy); vm.clearTable()
        vm.placeFromPalette(PositionPlayBall.cueKey,
            atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, 0.35))
        vm.placeFromPalette("_1",
            atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, -0.1))
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        vm.selectPocket(at: 4); vm.velocity = 1.4
        try await ready(vm) { !vm.isComputing && vm.solvedShot != nil }
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 874, height: 402))
        view.scene = vm.scene; view.pointOfView = vm.scene.cameraNode
        vm.scene.cameraRig?.viewportSize = view.bounds.size
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        // Keep the host render surface at the declared landscape viewport even when
        // the XCTest application's window is portrait; a root SCNView is auto-resized.
        let controller = UIViewController(); controller.view = UIView(frame: window.bounds)
        controller.view.addSubview(view)
        window.rootViewController = controller; window.makeKeyAndVisible(); view.isPlaying = true
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        try await Task.sleep(for: .milliseconds(600))
        vm.requestPlayerView(.firstPerson)
        try await ready(vm) { !vm.cameraTransitionBusy }
        if policy == .p01Replayable { try await ready(vm) { vm.scene.cameraRig?.isTransitioning == false } }
        return (vm, view, window)
    }

    func testTargetCaptureKeepsFirstPersonAfterContactThenStandsAndUndoRestoresIt() async throws { try await verifyTargetCaptureAndUndo(policy: .legacy) }
    func testV79P01TargetCaptureAndUndo() async throws { try await verifyTargetCaptureAndUndo(policy: .p01Replayable) }

    private func verifyTargetCaptureAndUndo(policy: ShotCameraPolicy) async throws {
        let (vm, view, window) = try await fixture(policy: policy)
        defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
        vm.resetsVelocityAfterShot = true
        vm.updateSpin(x: 0, y: 0.12)
        try await ready(vm) { !vm.isComputing && vm.solvedShot?.shot.spinY == 0.12 }
        let struck = try XCTUnwrap(vm.solvedShot)
        let prediction = struck.prediction
        let capture = try XCTUnwrap(prediction.events.first {
            if case .pocket(let ball, _) = $0.kind { return ball == ShotInput.targetBallName }; return false
        })
        XCTAssertGreaterThan(capture.time, 0.3, "Fixture must leave an observable interval before the pot")
        var settlements = 0
        vm.onShotSettled = { _ in settlements += 1 }
        vm.play()
        try await ready(vm) { vm.statusText == "击球中…" }
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .firstPerson, "Contact must not stand the player up")
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .firstPerson)
        func attachView(_ name: String) {
            let attachment = XCTAttachment(image: view.snapshot())
            attachment.name = name + "-" + String(describing: policy)
            attachment.lifetime = .keepAlways; add(attachment)
        }
        attachView("before-target-capture")
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        let deadline = Date().addingTimeInterval(10)
        var samples = 0
        while !target.isHidden, Date() < deadline {
            XCTAssertEqual(vm.scene.cameraRig?.playerView, .firstPerson,
                           "The player must keep watching until the target leaves the table at capture")
            samples += 1
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertTrue(target.isHidden, "Actual target capture must occur")
        XCTAssertGreaterThan(samples, 3, "Sample the visible target throughout its approach")
        try await ready(vm) { vm.scene.cameraRig?.playerView == .thirdPerson }
        XCTAssertTrue(vm.isPlaying, "Stand at target capture, while the remaining playback continues")
        try await ready(vm) { !vm.isPlaying && !vm.isComputing }
        try await ready(vm) { !vm.cameraTransitionBusy }
        attachView("after-target-capture")
        XCTAssertEqual(settlements, 1)
        XCTAssertFalse(vm.onTableKeys.contains("_1"))
        vm.replayCurrent()
        XCTAssertEqual(vm.velocity, struck.shot.velocity)
        XCTAssertEqual(vm.spinX, struck.shot.spinX)
        XCTAssertEqual(vm.spinY, struck.shot.spinY)
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .firstPerson, "Undo restores the shot's original view")
    }

    func testReplayRestoresFirstPersonThenObservationAndInterruptionReturnsCurrentBoard() async throws {
        let (vm, view, window) = try await fixture()
        defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
        vm.resetsVelocityAfterShot = true
        vm.updateSpin(x: 0, y: 0.12)
        try await ready(vm) { !vm.isComputing && vm.solvedShot?.shot.spinY == 0.12 }
        let struck = try XCTUnwrap(vm.solvedShot).shot
        XCTAssertNotEqual(struck.velocity, ShotTuning.defaultVelocity)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        let shotView = vm.scene.cameraNode.transform
        func attachView(_ name: String) {
            let attachment = XCTAttachment(image: view.snapshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        attachView("replay-shot-view")
        var settlements = 0
        vm.onShotSettled = { _ in settlements += 1 }
        vm.play()
        XCTAssertTrue(vm.isPlaying)
        try await ready(vm) { !vm.isPlaying && !vm.isComputing && !vm.cameraTransitionBusy }
        XCTAssertEqual(vm.velocity, ShotTuning.defaultVelocity)
        XCTAssertEqual(vm.spinX, 0)
        XCTAssertEqual(vm.spinY, 0)
        XCTAssertEqual(rig.playerView, .thirdPerson)
        let observationView = vm.scene.cameraNode.transform
        let after = vm.currentSnapshot()
        let afterPoses = vm.scene.captureBallPoses()
        let afterRails = vm.scene.railInventory.snapshot()
        vm.velocity = 2.3
        try await ready(vm) { !vm.isComputing }
        XCTAssertFalse(SCNMatrix4EqualToMatrix4(shotView, observationView))
        attachView("replay-observation-before")

        func assertReturned() {
            XCTAssertFalse(vm.isPlaying)
            XCTAssertEqual(vm.currentSnapshot().onTable.mapValues { [$0.x, $0.y] },
                           after.onTable.mapValues { [$0.x, $0.y] })
            XCTAssertEqual(vm.scene.captureBallPoses(), afterPoses)
            XCTAssertEqual(vm.scene.railInventory.snapshot(), afterRails)
            XCTAssertEqual(vm.velocity, 2.3, "Replay returns to the draft for the next shot")
            XCTAssertEqual(vm.spinY, 0)
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(vm.scene.cameraNode.transform, observationView))
            XCTAssertEqual(rig.playerView, .thirdPerson)
            XCTAssertEqual(settlements, 1, "Replay must not produce a second training/rules result")
        }

        vm.replayLastShot()
        XCTAssertTrue(vm.isPlaying)
        XCTAssertEqual(rig.playerView, .firstPerson)
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(vm.scene.cameraNode.transform, shotView))
        attachView("replay-start-restored")
        try await ready(vm) { !vm.isPlaying && !vm.isComputing }
        assertReturned()
        attachView("replay-finished-restored")

        // Cover cancellation before the delayed cue stroke and after playback has started.
        for waitForMotion in [false, true] {
            vm.replayLastShot()
            XCTAssertTrue(vm.isPlaying)
            XCTAssertEqual(rig.playerView, .firstPerson)
            if waitForMotion {
                try await ready(vm) { vm.scene.cueBallNode?.hasActions == true }
                XCTAssertTrue(vm.isPlaying)
            }
            vm.suspendAuthoringActivity()
            assertReturned()
            vm.resumeAuthoringActivity()
            try await ready(vm) { !vm.isComputing }
            try await Task.sleep(for: .milliseconds(200))
            assertReturned()
        }
        vm.replayLastShot()
        vm.cancelDailyAttempt()
        assertReturned()
    }

    func testV79RealNoContactSettlementMergesRecommendationOnlyWhenEnabled() async throws {
        for recommendation in [false, true] {
            let (vm, view, window) = try await fixture(policy: .p01Replayable)
            defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
            vm.automaticRecommendationEnabled = recommendation
            vm.aimMode = .free
            vm.handleTableTap(world: SCNVector3(0.5, vm.scene.surfaceY, 0.35)); vm.velocity = 0.5
            try await ready(vm) { !vm.isComputing && vm.solvedShot?.shot.isFree == true }
            XCTAssertEqual(vm.solvedShot?.prediction.ordinaryShotCameraPlan?.reason, .shotEnd)
            XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
            vm.play()
            try await ready(vm) { !vm.isPlaying }
            let rig = try XCTUnwrap(vm.scene.cameraRig)
            XCTAssertEqual(rig.playerView, .thirdPerson)
            XCTAssertEqual(rig.ordinaryShotCameraRequestCount, recommendation ? 0 : 1)
            XCTAssertEqual(rig.ordinaryShotCameraMergedCount, recommendation ? 1 : 0)
            XCTAssertEqual(rig.lastOrdinaryShotCameraReason, .shotEnd)
            try await ready(vm) { !vm.isComputing }
            XCTAssertEqual(rig.ordinaryShotCameraRequestCount + rig.ordinaryShotCameraMergedCount, 1)
        }
    }

    func testV79ScratchWithoutRemainingTargetsStandsOnceAndAutomaticRespotIsNotADecision() async throws {
        for restoresCue in [false, true] {
            let (vm, view, window) = try await fixture(policy: .p01Replayable)
            defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
            vm.clearTable()
            vm.automaticRecommendationEnabled = false
            vm.setPreferredAimMode(.free)
            vm.placeFromPalette(PositionPlayBall.cueKey,
                atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, -0.45))
            vm.velocity = 1.5
            vm.handleTableTap(world: AngleSceneCalculator.pocketPositions(surfaceY: vm.scene.surfaceY)[4])
            try await ready(vm) { !vm.isComputing && vm.solvedShot != nil }
            let prediction = try XCTUnwrap(vm.solvedShot).prediction
            XCTAssertTrue(prediction.hasFinalTableState)
            XCTAssertTrue(prediction.cuePocketed)
            XCTAssertEqual(prediction.ordinaryShotCameraPlan?.reason, .shotEnd)
            XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
            let rig = try XCTUnwrap(vm.scene.cameraRig)
            let decisions = vm.cameraDecisionSubmissionCount
            let requests = rig.ordinaryShotCameraRequestCount
            var settlements = 0
            vm.onShotSettled = { facts in
                settlements += 1
                XCTAssertTrue(facts.cuePocketed)
                if restoresCue { vm.restoreDailyClearanceCueBall() }
            }
            vm.play()
            XCTAssertTrue(vm.isPlaying)
            XCTAssertEqual(rig.playerView, .firstPerson)
            try await ready(vm) { !vm.isPlaying && !vm.isComputing }
            XCTAssertEqual(settlements, 1)
            XCTAssertEqual(rig.playerView, .thirdPerson)
            XCTAssertEqual(rig.ordinaryShotCameraRequestCount, requests + 1)
            XCTAssertEqual(rig.lastOrdinaryShotCameraReason, .shotEnd)
            XCTAssertEqual(vm.cameraDecisionSubmissionCount, decisions)
            XCTAssertEqual(vm.onTableKeys, restoresCue ? [PositionPlayBall.cueKey] : [])
            XCTAssertNil(vm.selectedTargetKey)
            try await ready(vm) { !rig.isTransitioning }
            XCTAssertEqual(rig.playerView, .thirdPerson)
            XCTAssertEqual(rig.ordinaryShotCameraRequestCount, requests + 1)
        }
    }

    func testMissWaitsUntilSettlementBeforeStanding() async throws { try await verifyNoContactShotEnd(policy: .legacy) }
    func testV79P01NoContactShotEnd() async throws { try await verifyNoContactShotEnd(policy: .p01Replayable) }

    private func verifyNoContactShotEnd(policy: ShotCameraPolicy) async throws {
        let (vm, view, window) = try await fixture(policy: policy)
        defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
        vm.aimMode = .free
        vm.handleTableTap(world: SCNVector3(0.5, vm.scene.surfaceY, 0.35)); vm.velocity = 0.5
        try await ready(vm) { !vm.isComputing && vm.solvedShot?.shot.isFree == true }
        let prediction = try XCTUnwrap(vm.solvedShot).prediction
        XCTAssertTrue(prediction.hasFinalTableState)
        XCTAssertTrue(prediction.pocketedBalls.isEmpty)
        print("V79_NO_CONTACT", "policy", String(describing: policy), "duration", prediction.duration,
              "events", prediction.events.map { "\($0.time):\($0.kind)" })
        XCTAssertFalse(prediction.events.contains {
            if case .ballBall(let a, let b) = $0.kind {
                return a == ShotInput.cueBallName || b == ShotInput.cueBallName
            }
            return false
        }, "This existing fixture must remain the no-target-contact, shot-end fallback")
        vm.requestPlayerView(.firstPerson)
        try await ready(vm) { !vm.cameraTransitionBusy }
        vm.play()
        try await ready(vm) { vm.statusText == "击球中…" }
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .firstPerson)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertTrue(vm.isPlaying)
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .firstPerson)
        try await ready(vm) { !vm.isPlaying }
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .thirdPerson)
    }

    func testV79P01TargetRestBeforeCueEnds() async throws {
        let (vm, view, window) = try await fixture(policy: .p01Replayable)
        defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
        vm.automaticRecommendationEnabled = false
        vm.setPreferredAimMode(.free)
        vm.handleTableTap(world: .init(0.1, vm.scene.surfaceY, -0.65)); vm.velocity = 0.6
        try await ready(vm) { !vm.isComputing && vm.solvedShot?.shot.isFree == true }
        let prediction = try XCTUnwrap(vm.solvedShot).prediction
        XCTAssertTrue(prediction.hasFinalTableState)
        XCTAssertTrue(prediction.pocketedBalls.isEmpty)
        XCTAssertTrue(prediction.events.contains {
            if case .ballBall(let a, let b) = $0.kind { return Set([a,b]) == Set(["cueBall", "_1"]) }; return false
        })
        XCTAssertFalse(prediction.events.contains {
            if case .ballCushion(let ball) = $0.kind { return ball == "_1" }; return false
        })
        let final = try XCTUnwrap(prediction.finalPositions["_1"])
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        let initial = target.position
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        vm.play()
        try await ready(vm) { (target.position - initial).length() > 0.03 }
        XCTAssertGreaterThan((target.position - final).length(), 0.03)
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .firstPerson)
        let before = XCTAttachment(image: view.snapshot()); before.name = "v79-target-rest-before"
        before.lifetime = .keepAlways; add(before)
        try await ready(vm) { vm.scene.cameraRig?.playerView == .thirdPerson }
        XCTAssertTrue(vm.isPlaying, "The target rests before the cue finishes this real shot")
        XCTAssertLessThan((target.position - final).length(), 0.001)
        print("V79_P01_TARGET_REST", "duration", prediction.duration, "target", target.position)
        try await ready(vm) { !vm.isPlaying && vm.scene.cameraRig?.isTransitioning == false }
        let after = XCTAttachment(image: view.snapshot()); after.name = "v79-target-rest-after"
        after.lifetime = .keepAlways; add(after)
    }

    func testV79P01RollingManualTakeoverAndFormal2D() async throws {
        let (vm, view, window) = try await fixture(policy: .p01Replayable)
        defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
        vm.automaticRecommendationEnabled = false
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        let initial = target.position
        vm.play()
        try await ready(vm) { (target.position - initial).length() > 0.01 }
        XCTAssertTrue(vm.isPlaying)
        XCTAssertEqual(rig.playerView, .firstPerson)
        XCTAssertNotNil(rig.ordinaryShotCameraPlayback)
        let epoch = rig.manualCameraControlEpoch
        rig.handlePinch(scale: 1.1)
        XCTAssertGreaterThan(rig.manualCameraControlEpoch, epoch)
        try await ready(vm) { !vm.isPlaying && !vm.isComputing }
        XCTAssertEqual(rig.playerView, .firstPerson, "Rolling manual input cancels this real shot's automatic request")
        XCTAssertEqual(rig.ordinaryShotCameraRequestCount, 0)
        vm.replayCurrent()
        try await ready(vm) { !vm.isComputing && vm.solvedShot != nil }
        ShotPlayCamera.setMode(.topDown2D, on: vm)
        try await ready(vm) { !vm.cameraTransitionBusy }
        XCTAssertTrue(rig.presentsTopDown)
        vm.play()
        try await ready(vm) { vm.statusText == "击球中…" }
        XCTAssertNil(rig.ordinaryShotCameraPlayback)
        try await ready(vm) { !vm.isPlaying && !vm.isComputing }
        XCTAssertTrue(rig.presentsTopDown, "An ordinary shot cannot change formal 2D into 3D")
        XCTAssertEqual(rig.ordinaryShotCameraRequestCount, 0)
    }

    func testCancelledShotCannotStandUpReplacementAttempt() async throws { try await verifyCancelledShot(policy: .legacy) }
    func testV79P01CancelledShot() async throws { try await verifyCancelledShot(policy: .p01Replayable) }

    private func verifyCancelledShot(policy: ShotCameraPolicy) async throws {
        let (vm, view, window) = try await fixture(policy: policy)
        defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
        let before = vm.currentSnapshot(), prediction = try XCTUnwrap(vm.solvedShot).prediction
        vm.play()
        try await ready(vm) { vm.statusText == "击球中…" }
        vm.cancelDailyAttempt(); vm.loadBoard(before)
        try await ready(vm) { !vm.isComputing }
        vm.requestPlayerView(.firstPerson)
        try await ready(vm) { !vm.cameraTransitionBusy }
        try await Task.sleep(for: .seconds(Double(prediction.duration) + 0.3))
        XCTAssertFalse(vm.isPlaying)
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .firstPerson)
    }

    func testGlobalAndThirdPersonShotsKeepSelectedView() async throws { try await verifyUnchangedNonFirstPerson(policy: .legacy) }
    func testV79P01UnchangedNonFirstPerson() async throws { try await verifyUnchangedNonFirstPerson(policy: .p01Replayable) }

    private func verifyUnchangedNonFirstPerson(policy: ShotCameraPolicy) async throws {
        let (vm, view, window) = try await fixture(policy: policy)
        defer { vm.cancelDailyAttempt(); view.isPlaying = false; window.isHidden = true }
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        for global in [true, false] {
            if global { XCTAssertTrue(rig.observeWholeTable()) }
            else { XCTAssertTrue(vm.requestPlayerView(.thirdPerson)) }
            try await ready(vm) { !vm.cameraTransitionBusy && !rig.isTransitioning }
            // The pre-v79 native baseline reproduces the old nil assertion failure:
            // TwoView represents whole-table as TP + keepsWholeTableFramed, while
            // P01 has a distinct overview state. Assert each actual contract.
            let expectedView: CameraRig.PlayerView? = global && policy == .p01Replayable ? nil : .thirdPerson
            XCTAssertEqual(rig.playerView, expectedView)
            if policy == .p01Replayable { XCTAssertEqual(rig.overviewControlSelected, global) }
            else { XCTAssertEqual(rig.keepsWholeTableFramed, global) }
            let selectedPose = vm.scene.cameraNode.transform
            vm.play()
            try await ready(vm) { !vm.isPlaying && !vm.isComputing && !rig.isTransitioning }
            XCTAssertEqual(rig.playerView, expectedView)
            if policy == .p01Replayable {
                XCTAssertEqual(rig.overviewControlSelected, global)
                XCTAssertEqual(rig.ordinaryShotCameraRequestCount, 0)
            } else { XCTAssertEqual(rig.keepsWholeTableFramed, global) }
            if global {
                XCTAssertTrue(SCNMatrix4EqualToMatrix4(vm.scene.cameraNode.transform, selectedPose),
                              "Whole-table observation must retain its actual pose through the shot")
            }
            vm.replayCurrent()
            try await ready(vm) { !vm.isComputing }
        }
    }
}

@MainActor
final class DailyPowerReleaseTests: XCTestCase {
    private func makePocketVM() async throws -> PositionPlayViewModel {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.clearTable()
        vm.usesAutomaticPocketFallback = true
        vm.placeFromPalette(PositionPlayBall.cueKey,
            atWorld: SCNVector3(-0.5, vm.scene.surfaceY + BallPhysics.radius, 0))
        vm.placeFromPalette("_1", atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, 0))
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        try await waitUntil { vm.solvedShot != nil && !vm.isComputing }
        XCTAssertEqual(vm.aimMode, .pocket)
        XCTAssertTrue(vm.isFeasible)
        XCTAssertFalse(try XCTUnwrap(vm.scene.cueStick).rootNode.isHidden)
        return vm
    }

    func testPocketPowerDragKeepsCueAcrossIdleSolveReleaseAndReselection() async throws {
        let vm = try await makePocketVM()
        defer { vm.clearTable() }
        let cue = try XCTUnwrap(vm.scene.cueStick).rootNode
        let target = vm.selectedTargetKey, pocket = vm.selectedPocketIndex
        vm.beginPowerDrag()
        for value in [1.6, 1.7, 1.8] {
            vm.velocity = value
            XCTAssertFalse(cue.isHidden, "Power input must not hide the addressed cue")
            XCTAssertEqual(vm.aimMode, .pocket)
        }
        // A pause while still holding the control delivers the latest preview.
        try await waitUntil { vm.solvedShot?.shot.velocity == 1.8 && !vm.isComputing }
        XCTAssertFalse(cue.isHidden)
        vm.velocity = 1.9
        XCTAssertFalse(cue.isHidden)
        vm.endPowerDrag(commit: false)
        XCTAssertFalse(cue.isHidden)
        try await waitUntil { vm.solvedShot?.shot.velocity == 1.9 && !vm.isComputing }
        XCTAssertEqual(vm.selectedTargetKey, target)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertFalse(vm.isPlaying)

        vm.nudgeFreeAim(byDegrees: 1)
        XCTAssertEqual(vm.aimMode, .free)
        vm.beginPowerDrag()
        vm.velocity = 2.0
        XCTAssertFalse(cue.isHidden)
        vm.endPowerDrag(commit: false)
        try await waitUntil { vm.solvedShot?.shot.velocity == 2 && !vm.isComputing }
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        try await waitUntil { vm.solvedShot?.shot.isFree == false && !vm.isComputing }
        XCTAssertEqual(vm.aimMode, .pocket)
        vm.beginPowerDrag()
        vm.velocity = 2.1
        XCTAssertFalse(cue.isHidden, "Reselecting a target must not restore the disappearing-cue bug")
        vm.endPowerDrag(commit: false)
    }

    func testPocketPowerPreviewRejectsChangedBoardAndMissingCue() async throws {
        let vm = try await makePocketVM()
        defer { vm.clearTable() }
        let stick = try XCTUnwrap(vm.scene.cueStick).rootNode
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        target.position.x += 0.1
        vm.beginPowerDrag()
        vm.velocity = 1.8
        XCTAssertTrue(stick.isHidden, "An old solved direction must not be reused for a changed board")
        vm.endPowerDrag(commit: false)
        vm.removeFromTable(PositionPlayBall.cueKey)
        vm.beginPowerDrag()
        vm.velocity = 1.9
        XCTAssertTrue(stick.isHidden)
        XCTAssertFalse(vm.isPlaying)
    }

    func testPocketPowerCueRenderedBeforeDuringAndAfterDrag() async throws {
        let vm = try await makePocketVM()
        defer { vm.clearTable() }
        vm.scene.setCameraMode(.perspective3D, animated: false)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = vm.scene
        renderer.pointOfView = vm.scene.cameraNode
        func capture(_ name: String) throws {
            XCTAssertFalse(try XCTUnwrap(vm.scene.cueStick).rootNode.isHidden)
            SCNTransaction.flush()
            let image = renderer.snapshot(atTime: CACurrentMediaTime(),
                with: CGSize(width: 1000, height: 700), antialiasingMode: .multisampling4X)
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        try capture("power-before")
        vm.beginPowerDrag()
        vm.velocity = 1.8
        try capture("power-during")
        vm.endPowerDrag(commit: false)
        try await waitUntil { vm.solvedShot?.shot.velocity == 1.8 && !vm.isComputing }
        try capture("power-after")
    }

    private func makeVM() -> PositionPlayViewModel {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.clearTable()
        vm.placeFromPalette(PositionPlayBall.cueKey,
                            atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, 0))
        vm.aimMode = .free
        vm.handleTableTap(world: SCNVector3(0.5, vm.scene.surfaceY, 0))
        vm.velocity = 0.7
        return vm
    }

    private func waitUntil(_ predicate: () -> Bool, timeout: TimeInterval = 15) async throws {
        let end = Date().addingTimeInterval(timeout)
        while !predicate(), Date() < end { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(predicate())
    }

    func testPowerPreviewDebounceReplacesEarlierInputWithoutChangingAimDelay() {
        let scheduler = SolveDebounceScheduler()
        var jobs: [(TimeInterval, DispatchWorkItem)] = []
        scheduler.scheduleAfter = { jobs.append(($0, $1)) }
        var fired = 0
        for _ in 0..<5 {
            scheduler.schedule(interactive: true,
                               delayOverride: PositionPlayViewModel.powerPreviewIdleInterval) { fired += 1 }
        }
        XCTAssertEqual(fired, 0)
        XCTAssertEqual(jobs.last?.0, 0.18)
        XCTAssertTrue(jobs.dropLast().allSatisfy { $0.1.isCancelled })
        jobs.last?.1.perform()
        XCTAssertEqual(fired, 1)
        scheduler.schedule(interactive: true) {}
        XCTAssertEqual(jobs.last?.0, 0.5)
    }

    func testReleaseFinishesLatestPreviewWithoutStriking() async throws {
        let vm = makeVM()
        try await waitUntil { vm.solvedShot != nil && !vm.isComputing }
        vm.beginPowerDrag()
        vm.velocity = 0.9
        vm.velocity = 0.8
        vm.endPowerDrag(commit: true)
        XCTAssertFalse(vm.powerReleasePending)
        XCTAssertFalse(vm.isPlaying)
        try await waitUntil { vm.solvedShot?.shot.velocity == 0.8 && !vm.isComputing }
        XCTAssertFalse(vm.isPlaying, "Late solve completion must not fire a released power control")
        vm.endPowerDrag(commit: true)
        XCTAssertFalse(vm.isPlaying, "Duplicate release must not shoot")
        vm.play()
        XCTAssertTrue(vm.isPlaying, "The explicit strike action still starts the stroke")
    }

    func testCancelledDragMayPreviewButNeverStrikes() async throws {
        let vm = makeVM()
        try await waitUntil { vm.solvedShot != nil && !vm.isComputing }
        vm.beginPowerDrag()
        vm.velocity = 0.9
        vm.endPowerDrag(commit: false)
        try await waitUntil { vm.solvedShot?.shot.velocity == 0.9 && !vm.isComputing }
        XCTAssertFalse(vm.isPlaying)
        XCTAssertFalse(vm.powerReleasePending)
    }

    func testNewIntentAndLeavingCancelPendingRelease() async throws {
        let vm = makeVM()
        try await waitUntil { vm.solvedShot != nil && !vm.isComputing }
        vm.beginPowerDrag()
        vm.velocity = 0.9
        vm.endPowerDrag(commit: true)
        vm.spinY = 0.2
        XCTAssertFalse(vm.powerReleasePending)
        try await waitUntil { vm.solvedShot?.shot.spinY == 0.2 && !vm.isComputing }
        XCTAssertFalse(vm.isPlaying)
        vm.beginPowerDrag()
        vm.velocity = 1.0
        vm.endPowerDrag(commit: true)
        vm.cancelPowerRelease()
        try await waitUntil { vm.solvedShot?.shot.velocity == 1.0 && !vm.isComputing }
        XCTAssertFalse(vm.isPlaying)
        XCTAssertFalse(vm.powerReleasePending)
    }
}

@MainActor
final class DailyAimSelectionTests: XCTestCase {
    func testNoticeCallbacksResolveLanguageAtDeliveryAndPreserveEvents() {
        let vm = PositionPlayViewModel()
        let rules = FreePlayRulesSession(), daily = DailyClearanceController()
        var spoken: [String] = []
        let center = BTRuleNoticeCenter(announce: { spoken.append($0) })
        var language = CueLanguage.simplified
        FreePlayRulesSession.connect(vm: vm, rules: rules, daily: daily, notices: center,
                                     mode: .shotSimulation, isEditor: false, isTryout: false,
                                     noticeLanguage: { language })
        let raw = CueLanguage.simplified.text(.freeCueLocked)
        for next in [CueLanguage.english, .traditional, .simplified] {
            language = next
            center.clear()
            spoken.removeAll()
            vm.onAimSelectionNotice?(raw)
            vm.onAimSelectionNotice?(raw)
            vm.onAutomaticPocketFallback?("lower priority")
            XCTAssertEqual(spoken, [language.text(.freeCueLocked)])
            XCTAssertEqual(center.message?.text, raw)
            center.clearSelectionNotice()
            vm.onAimSelectionNotice?("My note · 保留原句")
            XCTAssertEqual(spoken.last, "My note · 保留原句")
        }
    }

    func testSimulationSuspensionInvalidatesPendingStrokeAndRestoresBoard() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.loadBoard(ShotSimulationView.defaultBoard)
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        let deadline = Date().addingTimeInterval(15)
        while vm.isComputing, Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(vm.isFeasible)
        let original = vm.currentSnapshot().onTable.mapValues { [$0.x, $0.y] }
        var settlements = 0
        vm.onShotSettled = { _ in settlements += 1 }
        vm.play()
        XCTAssertTrue(vm.isPlaying)
        vm.suspendAuthoringActivity()
        XCTAssertFalse(vm.isPlaying)
        XCTAssertEqual(vm.currentSnapshot().onTable.mapValues { [$0.x, $0.y] }, original)
        vm.resumeAuthoringActivity()
        // The delayed cue-stroke completion must not restart playback after resume.
        try await Task.sleep(for: .milliseconds(650))
        XCTAssertFalse(vm.isPlaying)
        XCTAssertEqual(settlements, 0)
        XCTAssertEqual(vm.currentSnapshot().onTable.mapValues { [$0.x, $0.y] }, original)
    }

    private func makeVM() -> PositionPlayViewModel {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.clearTable()
        vm.usesAutomaticPocketFallback = true
        vm.placeFromPalette(PositionPlayBall.cueKey,
            atWorld: SCNVector3(-0.5, vm.scene.surfaceY + BallPhysics.radius, 0))
        vm.placeFromPalette("_1", atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, 0))
        vm.placeFromPalette("_9", atWorld: SCNVector3(0.7, vm.scene.surfaceY + BallPhysics.radius, 0.3))
        return vm
    }

    func testIllegalSelectionPreservesAllAimInputsAndEmptyLegalSetRejectsEverything() {
        let vm = makeVM()
        vm.legalAimTargets = { _ in ["_1"] }
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        let target = vm.selectedTargetKey, pocket = vm.selectedPocketIndex, mode = vm.aimMode
        vm.spinX = 0.1
        vm.velocity = 2
        XCTAssertFalse(vm.selectTarget(key: "_9"))
        XCTAssertEqual(vm.selectedTargetKey, target)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertEqual(vm.aimMode, mode)
        XCTAssertEqual(vm.spinX, 0.1)
        XCTAssertEqual(vm.velocity, 2)
        vm.legalAimTargets = { _ in [] }
        XCTAssertFalse(vm.selectTarget(key: "_1"))
        vm.refreshLegalAimSelection()
        XCTAssertNil(vm.selectedTargetKey)
    }

    func testDirectionAdjustmentIsTemporaryButExplicitFreeModePersistsAcrossSelection() {
        let vm = makeVM()
        vm.selectTarget(key: "_1")
        XCTAssertEqual(vm.aimMode, .pocket)
        vm.nudgeFreeAim(byDegrees: 1)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.preferredAimMode, .pocket)
        XCTAssertNotNil(vm.temporaryFreeReason)
        vm.selectTarget(key: "_1")
        XCTAssertEqual(vm.aimMode, .pocket)
        XCTAssertNil(vm.temporaryFreeReason)
        vm.toggleAimMode()
        XCTAssertEqual(vm.preferredAimMode, .free)
        vm.selectTarget(key: "_9")
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.selectedTargetKey, "_9")
    }

    func testSimulationExplainsAutomaticFallbackButNotExplicitOrManualModes() throws {
        let vm = makeVM()
        let notices = BTRuleNoticeCenter()
        let rules = FreePlayRulesSession(), daily = DailyClearanceController()
        FreePlayRulesSession.connect(vm: vm, rules: rules, daily: daily, notices: notices,
                                     mode: .shotSimulation, isEditor: false, isTryout: false)
        vm.selectTarget(key: "_1")
        notices.clear()
        vm.setPreferredAimMode(.free)
        XCTAssertNil(notices.message)
        vm.setPreferredAimMode(.pocket)
        vm.nudgeFreeAim(byDegrees: 1)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertNil(notices.message)
        vm.setPreferredAimMode(.pocket)
        let invalid = try XCTUnwrap((0..<6).first { !vm.isStraightPocketAvailable($0) })
        vm.selectPocket(at: invalid)
        XCTAssertEqual(notices.message?.text, "该袋口无法直进，已切到自由模式")
        XCTAssertEqual(vm.preferredAimMode, .pocket)
        vm.cancelInteractiveTrajectoryPreview()
        notices.clear()
    }

    func testUnavailableExplicitPocketAcceptsIntentAndSwitchesFree() {
        let vm = makeVM()
        vm.selectTarget(key: "_1")
        let invalid = (0..<6).first { !vm.isStraightPocketAvailable($0) }
        XCTAssertNotNil(invalid)
        var notice: String?
        vm.onAimModeNotice = { notice = $0 }
        if let invalid { vm.selectPocket(at: invalid) }
        XCTAssertEqual(vm.selectedPocketIndex, invalid)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.preferredAimMode, .pocket)
        XCTAssertNotNil(notice)
    }

    func testBlockedPocketTemporarilyFallsBackAndNextLegalTargetRestoresPocket() {
        let vm = makeVM()
        // A close ring around the target blocks every straight object-ball path.
        for index in 0..<6 {
            let angle = Float(index) * .pi / 3
            vm.placeFromPalette("_\(index + 2)", atWorld: SCNVector3(
                cos(angle) * 0.07, vm.scene.surfaceY + BallPhysics.radius, sin(angle) * 0.07))
        }
        vm.selectTarget(key: "_1")
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.preferredAimMode, .pocket)
        XCTAssertNotNil(vm.temporaryFreeReason)
        vm.selectTarget(key: "_9")
        XCTAssertEqual(vm.aimMode, .pocket)
        XCTAssertNil(vm.temporaryFreeReason)
    }
}

@MainActor
final class RuleNoticeTests: XCTestCase {
    func testPracticeAnnouncementsUseDisplayLanguageAndRetainRawIdentity() {
        var spoken: [String] = []
        let center = BTRuleNoticeCenter(announce: { spoken.append($0) })
        for language in [CueLanguage.simplified, .traditional, .english] {
            center.clear()
            spoken.removeAll()
            center.show(TrainingPracticeNotice.cannotPot, tone: .info, priority: .ruling, localize: language.positionMessage)
            center.show("当前方向受库边或球遮挡，请调整瞄准方向。", tone: .info, priority: .ruling, localize: language.shotPracticeMessage)
            center.show("当前线路无法进指定袋，请重打", tone: .info, priority: .ruling, localize: language.defenseMessage)
            center.show("目标球未进指定袋", tone: .info, priority: .ruling, localize: language.positionMessage)
            center.show("本杆轨迹暂时无法显示，请重试。", tone: .warning, priority: .ruling, localize: language.defenseMessage)
            center.show("视角未能保存，请重试。", tone: .warning, priority: .ruling, localize: language.shotPracticeMessage)
            XCTAssertEqual(center.message?.text, "视角未能保存，请重试。")
            center.show(language.text(.practiceDefaultsRestored), tone: .success, priority: .terminal)
            // Accuracy and position events share translations but have distinct original wording.
            let viewWarning = language == .simplified ? "视角未能保存，请重试。" : language.text(.positionViewUnsaved)
            XCTAssertEqual(spoken, [language.text(.positionCannotPot), language.text(.accuracyAimBlocked),
                                    language.text(.positionRouteBlocked), language.text(.positionObjectMiss),
                                    language.text(.defensePathFailed), viewWarning, language.text(.practiceDefaultsRestored)])
        }
    }

    func testModeCannotReplaceFoulAndOldExpiryCannotClearNewNotice() async throws {
        let center = BTRuleNoticeCenter()
        center.show("首次", tone: .info, priority: .mode, duration: 0.05)
        center.show("白球进袋，换手，自由球", tone: .warning, priority: .ruling, duration: 0.25)
        center.show("进袋模式", tone: .info, priority: .mode)
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(center.message?.text, "白球进袋，换手，自由球")
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertNil(center.message)
    }
}

@MainActor
final class DailyPlacementAndNoticeTests: XCTestCase {
    func testRepeatedSelectionExtendsNoticeWithoutChangingItsPayload() async throws {
        let center = BTRuleNoticeCenter()
        center.show("当前打全色球", tone: .warning, priority: .selection, duration: 0.08)
        let message = center.message
        try await Task.sleep(for: .milliseconds(40))
        center.show("当前打全色球", tone: .warning, priority: .selection, duration: 0.2)
        XCTAssertEqual(center.message, message)
        try await Task.sleep(for: .milliseconds(80))
        XCTAssertEqual(center.message?.text, "当前打全色球")
        try await Task.sleep(for: .milliseconds(180))
        XCTAssertNil(center.message)
    }

    func testBallInHandRejectsNoPermissionOverlapOutsideAndHeadString() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.loadBoard(BoardSnapshot(onTable: [PositionPlayBall.cueKey: CanvasPoint(x: 0.8, y: 0.5),
                                            "_1": CanvasPoint(x: 0.5, y: 0.5)]))
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let before = cue.position
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        XCTAssertFalse(vm.moveDailyCue(node: cue, world: SCNVector3(0.9, before.y, 0.2), placement: .none))
        XCTAssertFalse(vm.moveDailyCue(node: cue, world: target.position, placement: .anywhere))
        XCTAssertFalse(vm.moveDailyCue(node: cue, world: SCNVector3(2, before.y, 0), placement: .anywhere))
        XCTAssertFalse(vm.moveDailyCue(node: cue, world: SCNVector3(0.2, before.y, 0.2), placement: .behindHeadString))
        XCTAssertEqual(cue.position.x, before.x)
        XCTAssertEqual(cue.position.z, before.z)
        XCTAssertTrue(vm.moveDailyCue(node: cue, world: SCNVector3(0.9, before.y, 0.2), placement: .behindHeadString))
        XCTAssertTrue(vm.moveDailyCue(node: cue, world: SCNVector3(-0.3, before.y, 0.2), placement: .anywhere))
        vm.cancelDailyAttempt()
    }

    func testRespotAvoidsOccupiedFootSpotAndRestoresPocketedNine() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.loadBoard(BoardSnapshot(onTable: [PositionPlayBall.cueKey: CanvasPoint(x: 0.8, y: 0.25),
                                            "_1": CanvasPoint(x: 0.25, y: 0.25)]))
        let occupied = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        vm.respotDailyBalls(["_9"])
        let nine = try XCTUnwrap(vm.scene.allBallNodes["_9"])
        XCTAssertFalse(nine.isHidden)
        XCTAssertTrue(vm.onTableKeys.contains("_9"))
        XCTAssertLessThan(nine.position.x, occupied.position.x)
        XCTAssertEqual(occupied.position.x - nine.position.x, 2 * BallPhysics.radius, accuracy: 0.0001)
        XCTAssertGreaterThanOrEqual((nine.position - occupied.position).length(), 2 * BallPhysics.radius - 0.0001)
        XCTAssertEqual(nine.position.z, 0, accuracy: 0.0001)
        vm.cancelDailyAttempt()
    }
}

final class DailyCombinationRecommendationTests: XCTestCase {
    private let y = BTTablePhysics.surfaceY

    private func screenshotBoard() -> BoardSnapshot {
        // Screenshot reconstruction: landscape right=+X, down=+Z, metres.
        // Both diagonal corner centres determine the projection, not the cloth rim.
        let pixels: [String: (Double, Double)] = ["cueBall": (1368,404), "_15": (1264,405),
            "_8": (399,361), "_9": (478,369), "_11": (402,463), "_4": (439,410),
            "_2": (475,425), "_13": (584,591), "_10": (815,822)]
        return BoardSnapshot(onTable: pixels.mapValues { x, z in
            let p = SCNVector3(Float((x-909.5)*2.624/1121), y,
                              Float((z-623.5)*1.354/585))
            let n = AngleSceneCalculator.sceneToNormalized(position: p)
            return CanvasPoint(x: Double(n.x), y: Double(n.y))
        })
    }

    func test_combinationUsesContactsNotPocketOrderOrOutcome() {
        let c = ShotInput.cueBallName, t = ShotInput.targetBallName
        func route(_ pairs: [(String,String)]) -> ShotPrediction {
            var p = ShotPrediction()
            p.events = pairs.enumerated().map { i, pair in
                ShotEvent(time: Float(i), kind: .ballBall(ballA: pair.0, ballB: pair.1))
            }
            return p
        }
        XCTAssertTrue(route([(c,t),(t,"_8")]).hasCombinationRoute)
        XCTAssertTrue(route([(c,"_8"),("_8",t)]).hasCombinationRoute)
        XCTAssertFalse(route([(c,t),(c,"_8")]).hasCombinationRoute,
                       "Incidental cue contact after the direct hit is not an object combination")
        var direct = route([(c,t)])
        direct.cuePocketed = true
        direct.objectPocketed = false
        direct.pocketedBalls = ["_8",c]
        XCTAssertFalse(direct.hasCombinationRoute, "Scratch, miss and another pot alone do not select a new target")
        direct.events.append(ShotEvent(time: 1, kind: .pocket(ball: t, pocketId: "pocket_0")))
        direct.events.append(ShotEvent(time: 2, kind: .ballBall(ballA: t, ballB: "_8")))
        XCTAssertFalse(direct.hasCombinationRoute, "Only contacts before the target's pot belong to its route")
    }

    func test_screenshotCombinationIsSkippedForTenWithoutChangingPower() throws {
        let board = screenshotBoard()
        let shot = PlannedShot(targetKey: "_15", pocket: try XCTUnwrap(ShotIntent.pocketId(for: 0)),
                               velocity: 3.37, spinX: 0, spinY: 0)
        let original = try XCTUnwrap(PositionPlayShotSolver.solve(before: board, shot: shot, surfaceY: y))
        XCTAssertTrue(original.hasCombinationRoute)
        let selected = try XCTUnwrap(PositionPlayShotSolver.solveDailyDirectRecommendation(before: board,
            preferred: shot, orderedTargetKeys: ["_15","_10","_13","_9","_11"], surfaceY: y))
        XCTAssertEqual(selected.shot.targetKey, "_10")
        XCTAssertFalse(selected.prediction.hasCombinationRoute)
        XCTAssertEqual(selected.shot.velocity, shot.velocity)
        XCTAssertEqual(selected.shot.spinX, shot.spinX)
        XCTAssertEqual(selected.shot.spinY, shot.spinY)
        print("DIRECT_REVIEW original=15 combination=\(original.hasCombinationRoute) selected=\(selected.shot.targetKey) pot=\(selected.prediction.objectPocketed)")
        let env = ProcessInfo.processInfo.environment
        if let out = env["DIRECT_REVIEW_OUTPUT"] ?? env["TEST_RUNNER_DIRECT_REVIEW_OUTPUT"] {
            let plots: [[String:Any]] = [(shot,original),(selected.shot,selected.prediction)].map { s,p in
                ["target": s.targetKey, "pocket": s.pocket, "combination": p.hasCombinationRoute,
                 "objectPotted": p.objectPocketed, "cuePath": p.cuePath.map { [$0.x,$0.z] },
                 "objectPath": p.objectPath.map { [$0.x,$0.z] },
                 "extras": p.extraBallPaths.mapValues { $0.map { [$0.x,$0.z] } }]
            }
            try JSONSerialization.data(withJSONObject: plots, options: [.prettyPrinted,.sortedKeys])
                .write(to: URL(fileURLWithPath: out).appendingPathComponent("routes.json"))
        }
    }

    func test_allCombinationFallsBackAndCancellationReturnsNoResult() throws {
        let board = screenshotBoard()
        let shot = PlannedShot(targetKey: "_15", pocket: try XCTUnwrap(ShotIntent.pocketId(for: 0)),
                               velocity: 3.37, spinX: 0, spinY: 0)
        let result = try XCTUnwrap(PositionPlayShotSolver.solveDailyDirectRecommendation(before: board,
            preferred: shot, orderedTargetKeys: ["_15"], surfaceY: y))
        XCTAssertEqual(result.shot.targetKey, "_15")
        XCTAssertTrue(result.prediction.hasCombinationRoute)
        let cancellation = PredictionCancellation()
        cancellation.cancel()
        XCTAssertNil(PositionPlayShotSolver.solveDailyDirectRecommendation(before: board,
            preferred: shot, orderedTargetKeys: ["_15","_10"], surfaceY: y, cancellation: cancellation))
    }

    @MainActor
    func test_asyncAutomaticReviewAndManualOwnership() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        vm.usesShotComfortRanking = true
        vm.usesAutomaticPocketFallback = true
        vm.legalAimTargets = { $0.intersection(["_9","_10","_11","_13","_15"]) }
        vm.velocity = 3.37
        vm.loadBoard(screenshotBoard())
        func ready() async throws {
            let deadline = Date().addingTimeInterval(15)
            while Date() < deadline && (vm.isComputing || vm.solvedShot == nil) {
                try await Task.sleep(for: .milliseconds(50))
            }
            XCTAssertFalse(vm.isComputing)
        }
        let initialTarget = vm.selectedTargetKey
        try await ready()
        XCTAssertEqual(vm.selectedTargetKey, initialTarget)
        if vm.aimMode == .pocket { XCTAssertEqual(vm.solvedShot?.shot.targetKey, initialTarget) }
        XCTAssertEqual(vm.entryTiming["physicalRecommendationCalls"], 0)
        XCTAssertEqual(vm.entryTiming["bankSearchCalls"], 0)
        let pocket = vm.selectedPocketIndex
        vm.velocity = 2.2
        try await ready()
        XCTAssertEqual(vm.selectedTargetKey, initialTarget)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        vm.velocity = 3.37
        XCTAssertTrue(vm.selectTarget(key: "_15"))
        vm.selectPocket(at: 0)
        try await ready()
        XCTAssertEqual(vm.selectedTargetKey, "_15")
        XCTAssertEqual(vm.selectedPocketIndex, 0)
        if vm.aimMode == .pocket { XCTAssertEqual(vm.solvedShot?.shot.targetKey, "_15") }
        XCTAssertEqual(vm.entryTiming["physicalRecommendationCalls"], 0)
        XCTAssertEqual(vm.entryTiming["bankSearchCalls"], 0)
        vm.refreshLegalAimSelection()
        XCTAssertEqual(vm.selectedTargetKey, "_15")
    }
}

final class DailyShotRankingTests: XCTestCase {
    private let y = BTTablePhysics.surfaceY
    private func p(_ x: Float, _ z: Float) -> SCNVector3 { SCNVector3(x, y + AngleSceneCalculator.ballRadius, z) }
    private func c(_ key: String, _ angle: Double, _ pocket: Int = 0) -> AngleSceneCalculator.DailyPocketCandidate {
        .init(targetKey: key, pocketIndex: pocket, aim: p(0, 0), cutDegrees: angle)
    }

    func test_seventyFiveDegreesAcceptedAndStopsBeforeFurtherTargets() {
        var visited: [String] = []
        let result = AngleSceneCalculator.recommendDailyTarget(orderedKeys: ["near", "far"]) {
            visited.append($0)
            return [self.c($0, $0 == "near" ? 75 : 0)]
        }
        XCTAssertEqual(result?.targetKey, "near")
        XCTAssertEqual(visited, ["near"])
    }

    func test_skipsBlockedAndHardTargetsInDistanceOrder() {
        var visited: [String] = []
        let result = AngleSceneCalculator.recommendDailyTarget(orderedKeys: ["blocked", "hard", "acceptable", "further"]) {
            visited.append($0)
            switch $0 {
            case "blocked": return []
            case "hard": return [self.c($0, 75.001)]
            default: return [self.c($0, 40)]
            }
        }
        XCTAssertEqual(result?.targetKey, "acceptable")
        XCTAssertEqual(visited, ["blocked", "hard", "acceptable"])
    }

    func test_allHardUsesSmallestCutAndAllBlockedReturnsNil() {
        let result = AngleSceneCalculator.recommendDailyTarget(orderedKeys: ["near", "far"]) {
            [self.c($0, $0 == "near" ? 85 : 80)]
        }
        XCTAssertEqual(result?.targetKey, "far")
        XCTAssertNil(AngleSceneCalculator.recommendDailyTarget(orderedKeys: ["near"]) { _ in [] })
    }

    func test_manualPocketRankingKeepsHardCandidatesAvailable() {
        let result = AngleSceneCalculator.easiestDailyPocket([c("_1", 80, 0), c("_1", 70, 1)])
        XCTAssertEqual(result?.pocketIndex, 1)
        XCTAssertEqual(result?.cutDegrees, 70)
    }

    func test_jointScoreBalancesAngleAndPocketDistance() {
        var straightLong = c("_1", 10, 0)
        straightLong.cueTargetDistance = Double(AngleSceneCalculator.innerLength) * 0.2
        straightLong.targetPocketDistance = Double(AngleSceneCalculator.innerLength) * 0.8
        var cutShort = c("_1", 40, 1)
        cutShort.cueTargetDistance = straightLong.cueTargetDistance
        cutShort.targetPocketDistance = Double(AngleSceneCalculator.innerLength) * 0.2
        XCTAssertEqual(straightLong.score, (1 - 10.0 / 90) * 0.8 * 0.2, accuracy: 1e-12)
        XCTAssertEqual(AngleSceneCalculator.easiestDailyPocket([straightLong, cutShort])?.pocketIndex, 1)
        cutShort.cueTargetDistance = Double(AngleSceneCalculator.innerLength) * 2
        XCTAssertEqual(cutShort.score, 0)
        XCTAssertTrue(cutShort.score.isFinite)
    }

    func test_comfortablePocketWinsBeforeScoreAndHardFallbackUsesScore() {
        var comfortable = c("_1", 75, 0)
        comfortable.targetPocketDistance = Double(AngleSceneCalculator.innerLength) * 0.95
        let hard = c("_1", 76, 1)
        XCTAssertGreaterThan(hard.score, comfortable.score)
        XCTAssertEqual(AngleSceneCalculator.easiestDailyPocket([hard, comfortable])?.pocketIndex, 0)
        let result = AngleSceneCalculator.recommendDailyTarget(orderedKeys: ["near", "far"]) {
            var candidate = self.c($0, $0 == "near" ? 76 : 80)
            candidate.targetPocketDistance = Double(AngleSceneCalculator.innerLength) * ($0 == "near" ? 0.9 : 0.1)
            return [candidate]
        }
        XCTAssertEqual(result?.targetKey, "far")
    }

    func test_candidateDistancesUseBallCentresAndPocketCentreInMetres() throws {
        let cue = p(-0.4, 0), target = p(0, 0)
        let candidate = try XCTUnwrap(AngleSceneCalculator.dailyPocketCandidate(cue: cue,
            target: target, targetKey: "_1", pocketIndex: 1, obstacles: [], surfaceY: y))
        let pocket = AngleSceneCalculator.pocketPositions(surfaceY: y)[1]
        XCTAssertEqual(candidate.cueTargetDistance, 0.4, accuracy: 1e-6)
        XCTAssertEqual(candidate.targetPocketDistance, hypot(Double(pocket.x), Double(pocket.z)), accuracy: 1e-6)
    }

    @MainActor
    func test_dailyBlockedPocketSwitchesFreeWithoutChangingTargetOrPower() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        vm.usesShotComfortRanking = true; vm.usesAutomaticPocketFallback = true
        let nominal = AngleSceneCalculator.pocketPositions(surfaceY: y)[1]
        let positions = [PositionPlayBall.cueKey: p(-0.4, 0), "_1": p(0, 0),
                         "_9": p(nominal.x / 2, nominal.z / 2)]
        vm.loadBoard(BoardSnapshot(onTable: positions.mapValues {
            let n = AngleSceneCalculator.sceneToNormalized(position: $0)
            return CanvasPoint(x: Double(n.x), y: Double(n.y))
        }))
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        vm.velocity = 2.2
        vm.selectPocket(at: 1)
        XCTAssertEqual(vm.selectedPocketIndex, 1)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertNotNil(vm.freeAimDir)
        try await Task.sleep(for: .milliseconds(750))
        XCTAssertEqual(vm.selectedTargetKey, "_1")
        XCTAssertEqual(vm.selectedPocketIndex, 1)
        XCTAssertEqual(vm.velocity, 2.2)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertTrue(vm.bankAlternatives.isEmpty)
    }

    func test_geometryAllowsThinBallButRejectsBothBlockedPaths() throws {
        let cue = p(-0.4, 0.05), target = p(0, 0.25)
        func candidate(_ obstacles: [SCNVector3]) -> AngleSceneCalculator.DailyPocketCandidate? {
            AngleSceneCalculator.dailyPocketCandidate(cue: cue, target: target, targetKey: "_1",
                pocketIndex: 5, obstacles: obstacles, surfaceY: y)
        }
        let thin = try XCTUnwrap(candidate([]))
        XCTAssertGreaterThan(thin.cutDegrees, 60)
        let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: target, pocket: thin.aim,
            ballRadius: AngleSceneCalculator.ballRadius)
        XCTAssertNil(candidate([p((cue.x + ghost.x) / 2, (cue.z + ghost.z) / 2)]))
        XCTAssertNil(candidate([p(0, 0.45)]))
    }

    func test_sixPocketIndicesAndStraightGeometryAreSymmetric() throws {
        for (i, pocket) in AngleSceneCalculator.pocketPositions(surfaceY: y).enumerated() {
            let target = p(pocket.x * 0.5, pocket.z * 0.5)
            let cue = p(pocket.x * 0.2, pocket.z * 0.2)
            let candidate = try XCTUnwrap(AngleSceneCalculator.dailyPocketCandidate(cue: cue,
                target: target, targetKey: "_1", pocketIndex: i, obstacles: [], surfaceY: y))
            XCTAssertEqual(candidate.pocketIndex, i)
            XCTAssertEqual(candidate.cutDegrees, 0, accuracy: 0.01)
        }
    }

    func test_fullBoardGeometryTiming() {
        let balls = (0..<15).map { i in p(-0.9 + Float(i % 5) * 0.4, -0.4 + Float(i / 5) * 0.35) }
        let start = CACurrentMediaTime()
        var count = 0
        for (i, ball) in balls.enumerated() {
            for pocket in 0..<6 {
                if AngleSceneCalculator.dailyPocketCandidate(cue: p(-1.1, 0.5), target: ball,
                    targetKey: "_\(i + 1)", pocketIndex: pocket,
                    obstacles: balls.enumerated().filter { $0.offset != i }.map { $0.element }, surfaceY: y) != nil { count += 1 }
            }
        }
        print("DAILY_GEOMETRY 90 candidates ms=\((CACurrentMediaTime() - start) * 1000) viable=\(count)")
        XCTAssertGreaterThan(count, 0)
    }

    @MainActor
    func test_manualThinPocketSurvivesParametersAndAsyncPrediction() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        vm.usesShotComfortRanking = true
        vm.usesAutomaticPocketFallback = true
        vm.clearTable()
        let positions = [PositionPlayBall.cueKey: p(-0.4, 0.05), "_1": p(0, 0.25)]
        vm.loadBoard(BoardSnapshot(onTable: positions.mapValues {
            let n = AngleSceneCalculator.sceneToNormalized(position: $0)
            return CanvasPoint(x: Double(n.x), y: Double(n.y))
        }))
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        XCTAssertTrue(vm.isStraightPocketAvailable(5))
        vm.selectPocket(at: 5)
        vm.velocity = 1.8
        vm.spinY = 0.2
        vm.refreshLegalAimSelection()
        try await Task.sleep(for: .seconds(2))
        XCTAssertEqual(vm.selectedTargetKey, "_1")
        XCTAssertEqual(vm.selectedPocketIndex, 5)
        XCTAssertEqual(vm.aimMode, .pocket)
    }
}

extension DailyShotRankingTests {
    @MainActor
    func test_dailySkipsBlockedNearestBallAndRespectsManualIntent() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        vm.usesShotComfortRanking = true
        vm.usesAutomaticPocketFallback = true
        vm.legalAimTargets = { $0.intersection(["_1", "_2"]) }
        vm.clearTable()
        var positions: [String: SCNVector3] = [PositionPlayBall.cueKey: p(-0.5, 0), "_1": p(0, 0), "_2": p(0.3, -0.3)]
        for i in 0..<6 {
            let a = Float(i) * .pi / 3
            positions["_\(i + 3)"] = p(0.07 * cosf(a), 0.07 * sinf(a))
        }
        let board = BoardSnapshot(onTable: positions.mapValues {
            let n = AngleSceneCalculator.sceneToNormalized(position: $0)
            return CanvasPoint(x: Double(n.x), y: Double(n.y))
        })
        vm.loadBoard(board)
        vm.refreshLegalAimSelection()
        XCTAssertEqual(vm.selectedTargetKey, "_2", "Blocked nearest target must not force free aim")
        XCTAssertEqual(vm.aimMode, .pocket)
        let pocket = vm.selectedPocketIndex
        vm.selectPocket(at: pocket)
        vm.velocity = 2
        vm.refreshLegalAimSelection()
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertEqual(vm.selectedTargetKey, "_2")
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        XCTAssertEqual(vm.aimMode, .free, "No direct candidate must provide usable free aim")
        XCTAssertNotNil(vm.temporaryFreeReason)
        XCTAssertEqual(vm.selectedPocketIndex, -1)
        vm.refreshLegalAimSelection()
        XCTAssertEqual(vm.selectedTargetKey, "_1", "Explicit target must remain selected even if blocked")
        vm.legalAimTargets = { $0.intersection(["_2"]) }
        vm.refreshLegalAimSelection()
        XCTAssertEqual(vm.selectedTargetKey, "_2", "Rule legality overrides stale manual intent")
        vm.nudgeFreeAim(byDegrees: 3)
        let direction = try XCTUnwrap(vm.freeAimDir)
        vm.refreshLegalAimSelection()
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.freeAimDir?.x, direction.x)
        XCTAssertEqual(vm.freeAimDir?.z, direction.z)
    }
}


extension DailyShotRankingTests {
    func test_railTangentIsNotRejectedForZeroClearance() {
        let z = AngleSceneCalculator.innerWidth / 2 - AngleSceneCalculator.ballRadius
        let corners: [(Int, Float, Float)] = [(0, -1, -1), (1, 1, -1), (2, -1, 1), (3, 1, 1)]
        for (index, sx, sz) in corners {
            XCTAssertNotNil(AngleSceneCalculator.dailyPocketCandidate(cue: p(0.3 * sx, z * sz),
                target: p(0.8 * sx, z * sz), targetKey: "_1", pocketIndex: index, obstacles: [], surfaceY: y))
            let x = AngleSceneCalculator.innerLength / 2 - AngleSceneCalculator.ballRadius
            XCTAssertNotNil(AngleSceneCalculator.dailyPocketCandidate(cue: p(x * sx, 0),
                target: p(x * sx, 0.3 * sz), targetKey: "_1", pocketIndex: index, obstacles: [], surfaceY: y))
        }
    }
}

extension DailyShotRankingTests {
    /// Consumer-contract fixtures deliberately vary outcome flags on one solved
    /// board. They test selection isolation, not physical truth of those outcomes.
    @MainActor
    func test_predictionOutcomesCannotFilterAutomaticOrManualSelection() throws {
        for manual in [false, true] {
            let vm = PositionPlayViewModel()
            vm.setupScene()
            defer { vm.cancelDailyAttempt() }
            vm.usesShotComfortRanking = true
            vm.usesAutomaticPocketFallback = true
            vm.refreshLegalAimSelection()
            let target = try XCTUnwrap(vm.selectedTargetKey)
            let pocket = vm.selectedPocketIndex
            if manual {
                XCTAssertTrue(vm.selectTarget(key: target))
                vm.selectPocket(at: pocket)
            }
            let availability = (0..<6).map { vm.isStraightPocketAvailable($0) }
            let before = vm.currentSnapshot()
            let shot = PlannedShot(targetKey: target, pocket: try XCTUnwrap(ShotIntent.pocketId(for: pocket)),
                                   velocity: vm.velocity, spinX: vm.spinX, spinY: vm.spinY)
            let base = try XCTUnwrap(PositionPlayShotSolver.solve(before: before, shot: shot, surfaceY: y))
            XCTAssertTrue(base.feasible)
            XCTAssertTrue(base.hasFinalTableState)
            for scratch in [false, true] {
                for pot in [false, true] {
                    var outcome = base
                    outcome.cuePocketed = scratch
                    outcome.objectPocketed = pot
                    outcome.simObjectPotted = pot
                    vm.applySolvedShot(.init(before: before, shot: shot, prediction: outcome))
                    XCTAssertEqual(vm.cuePocketed, scratch, "Prediction must still report scratch risk")
                    XCTAssertEqual(vm.objectPocketed, pot, "Prediction must still report this shot's outcome")
                    XCTAssertEqual(vm.selectedTargetKey, target)
                    XCTAssertEqual(vm.selectedPocketIndex, pocket)
                    XCTAssertEqual(vm.aimMode, .pocket)
                    XCTAssertEqual((0..<6).map { vm.isStraightPocketAvailable($0) }, availability)
                    vm.refreshLegalAimSelection()
                    XCTAssertEqual(vm.selectedTargetKey, target)
                    XCTAssertEqual(vm.selectedPocketIndex, pocket)
                }
            }
            var failed = base
            failed.feasible = false
            failed.infeasibleReason = "Injected prediction failure"
            vm.applySolvedShot(.init(before: before, shot: shot, prediction: failed))
            XCTAssertFalse(vm.isFeasible)
            XCTAssertEqual(vm.selectedTargetKey, target)
            XCTAssertEqual(vm.selectedPocketIndex, pocket)
            XCTAssertEqual(vm.aimMode, .pocket)
            XCTAssertEqual((0..<6).map { vm.isStraightPocketAvailable($0) }, availability)
            vm.refreshLegalAimSelection()
            XCTAssertEqual(vm.selectedTargetKey, target)
            XCTAssertEqual(vm.selectedPocketIndex, pocket)
        }
    }
}

extension DailyShotRankingTests {
    func test_nearRailPhysicalPotsAreNotRejectedByRecommendation() throws {
        var checked = 0
        var plots: [[String: Any]] = []
        for (sx, sz, pocket) in [(Float(-1), Float(1), 0), (1, 1, 1), (-1, -1, 2), (1, -1, 3)] {
            for z in [-0.594, -0.58, -0.56, -0.54] as [Float] {
                for x in [0.4, 0.516, 0.7, 0.9] as [Float] {
                    let cue = p(0.067 * sx, -0.313 * sz), target = p(x * sx, z * sz)
                    let candidate = AngleSceneCalculator.dailyPocketCandidate(cue: cue, target: target,
                        targetKey: "_13", pocketIndex: pocket, obstacles: [], surfaceY: y)
                    let prediction = ShotPredictor.predictForPositionSolve(ShotInput(cueBall: cue,
                        targetBall: target, pocketIndex: pocket, velocity: 3.73, spinX: 0, spinY: 0,
                        surfaceY: y, obstacles: []))
                    XCTAssertTrue(prediction.objectPocketed, "Physical near-rail pot P\(pocket), \(x), \(z)")
                    XCTAssertNotNil(candidate, "Recommendation must admit physical pot P\(pocket), \(x), \(z)")
                    checked += 1
                    if x == 0.516 && z == -0.594 {
                        let candidates = (0..<6).compactMap {
                            AngleSceneCalculator.dailyPocketCandidate(cue: cue, target: target,
                                targetKey: "_13", pocketIndex: $0, obstacles: [], surfaceY: y)
                        }
                        XCTAssertEqual(AngleSceneCalculator.easiestDailyPocket(candidates)?.pocketIndex, pocket)
                        plots.append(["pocket": pocket, "cue": [cue.x, cue.z], "target": [target.x, target.z],
                            "objectPath": prediction.objectPath.map { [$0.x, $0.z] },
                            "cuePath": prediction.cuePath.map { [$0.x, $0.z] }, "potted": prediction.objectPocketed,
                            "aim": [prediction.pocketAimPoint.x, prediction.pocketAimPoint.z]])
                    }
                }
            }
        }
        XCTAssertEqual(checked, 64)
        print("RAIL_REGRESSION physicalPots=\(checked) geometryAccepted=\(checked)")
        let env = ProcessInfo.processInfo.environment
        if let folder = env["RAIL_REVIEW_OUTPUT"] ?? env["TEST_RUNNER_RAIL_REVIEW_OUTPUT"] {
            try JSONSerialization.data(withJSONObject: plots, options: [.prettyPrinted, .sortedKeys])
                .write(to: URL(fileURLWithPath: folder).appendingPathComponent("physical-paths.json"))
        }
    }

    @MainActor
    func test_manualNearRailPocketReachesPredictionWithoutChangingIntent() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        vm.usesShotComfortRanking = true
        vm.usesAutomaticPocketFallback = true
        vm.clearTable()
        let positions = [PositionPlayBall.cueKey: p(0.067, -0.313), "_13": p(0.516, -0.594)]
        vm.loadBoard(BoardSnapshot(onTable: positions.mapValues {
            let n = AngleSceneCalculator.sceneToNormalized(position: $0)
            return CanvasPoint(x: Double(n.x), y: Double(n.y))
        }))
        XCTAssertTrue(vm.selectTarget(key: "_13"))
        var notices: [String] = []
        vm.onAimSelectionNotice = { notices.append($0) }
        vm.velocity = 3.73
        vm.spinX = 0
        vm.spinY = 0
        // Start without a pocket so accepting the tap is observable independently
        // of the automatic recommendation already having selected P1.
        vm.selectedPocketIndex = -1
        vm.selectPocket(at: 1)
        XCTAssertTrue(notices.isEmpty)
        XCTAssertEqual(vm.selectedPocketIndex, 1)
        XCTAssertEqual(vm.aimMode, .pocket)
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline && (vm.isComputing || vm.solvedShot?.shot.pocket != ShotIntent.pocketId(for: 1)) {
            try await Task.sleep(for: .milliseconds(50))
        }
        let solved = try XCTUnwrap(vm.solvedShot)
        XCTAssertEqual(solved.shot.pocket, ShotIntent.pocketId(for: 1))
        XCTAssertTrue(solved.prediction.objectPocketed)
        XCTAssertEqual(vm.selectedTargetKey, "_13")
        XCTAssertEqual(vm.selectedPocketIndex, 1)
        XCTAssertEqual(vm.velocity, 3.73)
    }

    func test_exportPocketSelectionReview() throws {
        let out = URL(fileURLWithPath: "/Users/song/projects/13.billiard_trainer/output/pocket-selection-review-20261001")
        try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
        func xy(_ v: SCNVector3) -> [Float] { [v.x, v.z] }
        var layouts: [(String, SCNVector3, SCNVector3, [SCNVector3])] = [
            ("01 中袋直球", p(0,-0.35), p(0,0.22), []),
            ("02 普通斜球", p(-0.6,-0.2), p(0.3,0.12), []),
            ("03 两球近距离", p(-0.1,-0.1), p(0,0), []),
            ("04 目标靠近中袋", p(-0.45,0.1), p(0.06,0.48), []),
            ("05 长库贴库球", p(0.15,0.606425), p(0.8,0.606425), []),
            ("06 障碍遮住小角度袋", p(0,-0.35), p(0,0.22), [p(0,0.46)])
        ]
        // Deterministic scan: find largest disagreement between recommendation
        // cut and the effective aim point later used by prediction. No physics.
        var mismatches: [(Double, SCNVector3, SCNVector3)] = []
        for tx in [-0.9, -0.3, 0.3, 0.9] as [Float] {
            for tz in [-0.55, -0.25, 0.25, 0.55] as [Float] {
                for cx in [-0.8, 0, 0.8] as [Float] {
                    for cz in [-0.4, 0.4] as [Float] {
                        let cue = p(cx,cz), target = p(tx,tz)
                        guard AngleSceneCalculator.horizontalDistance(cue,target) > 0.07 else { continue }
                        let candidates = (0..<6).compactMap {
                            AngleSceneCalculator.dailyPocketCandidate(cue:cue,target:target,targetKey:"_1",
                                pocketIndex:$0,obstacles:[],surfaceY:y)
                        }
                        guard let best = AngleSceneCalculator.easiestDailyPocket(candidates) else { continue }
                        let effective = AngleSceneCalculator.effectivePocketAimPoint(targetBall:target,
                            pocketIndex:best.pocketIndex,surfaceY:y)
                        let angle = AngleSceneCalculator.cutAngle(cueBall:cue,targetBall:target,pocket:effective)
                        mismatches.append((abs(angle-best.cutDegrees),cue,target))
                    }
                }
            }
        }
        for (index, item) in mismatches.sorted(by: {$0.0 > $1.0}).prefix(2).enumerated() {
            layouts.append(("0\(7+index) 推荐与预测选点差异",item.1,item.2,[]))
        }
        var rows: [[String:Any]] = []
        for (title,cue,target,obstacles) in layouts {
            let candidates = (0..<6).compactMap {
                AngleSceneCalculator.dailyPocketCandidate(cue:cue,target:target,targetKey:"_1",
                    pocketIndex:$0,obstacles:obstacles,surfaceY:y)
            }
            let best = AngleSceneCalculator.easiestDailyPocket(candidates)
            let pockets: [[String:Any]] = (0..<6).map { i in
                let nominal = AngleSceneCalculator.pocketPositions(surfaceY:y)[i]
                let effective = AngleSceneCalculator.effectivePocketAimPoint(targetBall:target,pocketIndex:i,surfaceY:y)
                let candidate = candidates.first {$0.pocketIndex == i}
                return ["index":i,"nominal":xy(nominal),"effective":xy(effective),
                        "nominalAngle":AngleSceneCalculator.cutAngle(cueBall:cue,targetBall:target,pocket:nominal),
                        "effectiveAngle":AngleSceneCalculator.cutAngle(cueBall:cue,targetBall:target,pocket:effective),
                        "viable":candidate != nil,"angle":candidate?.cutDegrees ?? -1,
                        "aim":xy(candidate?.aim ?? nominal)]
            }
            rows.append(["title":title,"cue":xy(cue),"target":xy(target),
                         "obstacles":obstacles.map(xy),"selected":best?.pocketIndex ?? -1,"pockets":pockets])
        }
        let data = try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys])
        try data.write(to:out.appendingPathComponent("results.json"))
        print("POCKET_REVIEW exported \(rows.count) layouts; scan=\(mismatches.count) largestDelta=\(mismatches.map{$0.0}.max() ?? 0)")
        XCTAssertEqual(rows.count,8)
    }
}

@MainActor
final class PocketSelectionUXTests: XCTestCase {
    private func makeVM(daily: Bool = false) -> PositionPlayViewModel {
        let vm = PositionPlayViewModel(); vm.setupScene()
        vm.usesAutomaticPocketFallback = true; vm.usesShotComfortRanking = daily
        let y = vm.scene.surfaceY + AngleSceneCalculator.ballRadius
        let points = [PositionPlayBall.cueKey: SCNVector3(-0.5, y, 0), "_1": SCNVector3(0, y, 0)]
        vm.loadBoard(.init(onTable: points.mapValues {
            let p = AngleSceneCalculator.sceneToNormalized(position: $0)
            return CanvasPoint(x: Double(p.x), y: Double(p.y))
        }))
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        return vm
    }
    private func ready(_ vm: PositionPlayViewModel) async throws {
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline && (vm.isComputing || vm.solvedShot == nil) {
            try await Task.sleep(for: .milliseconds(40))
        }
        XCTAssertFalse(vm.isComputing)
        XCTAssertNotNil(vm.solvedShot)
    }

    func testUnavailableClickPreservesDirectionAndRestoresOnlyOnNewValidClick() async throws {
        for daily in [false, true] {
            let vm = makeVM(daily: daily)
            defer { vm.cancelDailyAttempt() }
            try await ready(vm)
            let original = try XCTUnwrap(vm.currentPlayerAim)
            let valid = vm.selectedPocketIndex
            vm.selectPocket(at: 0) // The target would have to travel back towards the cue.
            XCTAssertEqual(vm.aimMode, .free)
            XCTAssertEqual(vm.preferredAimMode, .pocket)
            XCTAssertEqual(vm.selectedPocketIndex, 0)
            let direction = try XCTUnwrap(vm.freeAimDir)
            XCTAssertEqual(direction.x, original.x, accuracy: 1e-5)
            XCTAssertEqual(direction.z, original.z, accuracy: 1e-5)
            try await ready(vm)
            XCTAssertEqual(vm.aimMode, .free)
            XCTAssertEqual(vm.selectedTargetKey, "_1")
            XCTAssertEqual(vm.selectedPocketIndex, 0)
            XCTAssertEqual(vm.entryTiming["bankSearchCalls"], 0)
            XCTAssertEqual(vm.entryTiming["physicalRecommendationCalls"], 0)
            XCTAssertEqual(vm.entryTiming["shotPredictionCalls"], 1)
            vm.selectPocket(at: valid)
            XCTAssertEqual(vm.aimMode, .pocket)
            XCTAssertNil(vm.temporaryFreeReason)
            try await ready(vm)
            XCTAssertEqual(vm.selectedPocketIndex, valid)
        }
    }

    func testAtomicRequestRepeatClickAndModeSwitchCancellation() async throws {
        let vm = makeVM(); defer { vm.cancelDailyAttempt() }
        try await ready(vm)
        let valid = vm.selectedPocketIndex
        vm.selectedPocketIndex = -1
        let requests = vm.entryTiming["solveRequests", default: 0]
        vm.selectPocket(at: valid)
        XCTAssertEqual(vm.entryTiming["solveRequests"], requests + 1)
        let marker = try XCTUnwrap(vm.scene.addPocketMarkers()[valid] as? PocketLeatherMarker)
        let pulse = try XCTUnwrap(marker.childNode(withName: "leather_selectionPulse", recursively: true))
        let firstAction = try XCTUnwrap(pulse.action(forKey: "pocketSelectionPulse"))
        vm.selectPocket(at: valid)
        XCTAssertEqual(vm.entryTiming["solveRequests"], requests + 1, "Repeated intent only acknowledges the click")
        XCTAssertFalse(firstAction === pulse.action(forKey: "pocketSelectionPulse"))
        vm.selectPocket(at: 0)
        XCTAssertFalse(pulse.hasActions, "Only the latest pocket may acknowledge")
        let newPulse = try XCTUnwrap(vm.scene.addPocketMarkers()[0].childNode(withName: "leather_selectionPulse", recursively: true))
        XCTAssertTrue(newPulse.hasActions)
        vm.cameraMode = .perspective3D
        XCTAssertFalse(newPulse.hasActions)
        XCTAssertEqual(vm.selectedPocketIndex, 0)
        vm.selectPocket(at: valid)
        vm.beginPowerDrag()
        XCTAssertFalse(pulse.hasActions)
    }

    func testParameterUpdatesUseCachedGeometryAndNeverRewriteIntent() async throws {
        let vm = makeVM(daily: true); defer { vm.cancelDailyAttempt() }
        try await ready(vm)
        let target = vm.selectedTargetKey, pocket = vm.selectedPocketIndex
        let geometry = vm.entryTiming["geometryEvaluations"]
        vm.velocity = 2.2
        vm.spinX = 0.1
        try await ready(vm)
        XCTAssertEqual(vm.entryTiming["geometryEvaluations"], geometry)
        XCTAssertEqual(vm.selectedTargetKey, target); XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertEqual(vm.velocity, 2.2); XCTAssertEqual(vm.spinX, 0.1)
        XCTAssertEqual(vm.entryTiming["physicalRecommendationCalls"], 0)
        XCTAssertEqual(vm.entryTiming["bankSearchCalls"], 0)
    }

    func testEditingPlannedAimPreservesExplicitFreePreference() throws {
        let vm = makeVM(); defer { vm.cancelDailyAttempt() }
        vm.practiceRequiresExplicitAim = true
        vm.setPreferredAimMode(.free)
        vm.clearPracticeAimSelection()
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        vm.selectPocket(at: 1)
        vm.clearPracticeAimSelection(preservingTarget: true)
        XCTAssertEqual(vm.selectedTargetKey, "_1")
        XCTAssertEqual(vm.selectedPocketIndex, -1)
        XCTAssertEqual(vm.preferredAimMode, .free)
        XCTAssertEqual(vm.aimMode, .free)
    }

    func testExplicitFreeControlWhileAlreadyTemporaryFreeRemainsFreeAfterPocketTap() throws {
        let vm = makeVM(); defer { vm.cancelDailyAttempt() }
        vm.selectPocket(at: 0)
        XCTAssertNotNil(vm.temporaryFreeReason)
        vm.setPreferredAimMode(.free)
        XCTAssertNil(vm.temporaryFreeReason)
        XCTAssertEqual(vm.preferredAimMode, .free)
        vm.selectPocket(at: 1)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.preferredAimMode, .free)
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let pocket = AngleSceneCalculator.pocketPositions(surfaceY: vm.scene.surfaceY)[1]
        let expected = SCNVector3(pocket.x - cue.position.x, 0, pocket.z - cue.position.z)
        let length = hypotf(expected.x, expected.z)
        XCTAssertEqual(vm.freeAimDir?.x ?? 0, expected.x / length, accuracy: 1e-5)
        XCTAssertEqual(vm.freeAimDir?.z ?? 0, expected.z / length, accuracy: 1e-5)
    }

    func testReplacementBoardRecommendsAgainEvenWhenOldTargetStillExists() throws {
        let vm = makeVM(daily: true); defer { vm.cancelDailyAttempt() }
        vm.legalAimTargets = { $0.intersection(["_1", "_9"]) }
        let y = vm.scene.surfaceY + AngleSceneCalculator.ballRadius
        var points = [PositionPlayBall.cueKey: SCNVector3(-0.5, y, 0), "_1": SCNVector3(0, y, 0),
                      "_9": SCNVector3(0.7, y, 0.3)]
        for index in 0..<6 {
            let a = Float(index) * .pi / 3
            points["_\(index + 2)"] = SCNVector3(cos(a) * 0.07, y, sin(a) * 0.07)
        }
        let requests = vm.entryTiming["solveRequests", default: 0]
        vm.loadBoard(.init(onTable: points.mapValues {
            let p = AngleSceneCalculator.sceneToNormalized(position: $0)
            return CanvasPoint(x: Double(p.x), y: Double(p.y))
        }))
        XCTAssertEqual(vm.selectedTargetKey, "_9")
        XCTAssertEqual(vm.aimMode, .pocket)
        XCTAssertTrue(vm.isStraightPocketAvailable(vm.selectedPocketIndex))
        XCTAssertEqual(vm.entryTiming["solveRequests"], requests + 1)
    }

    func testPersistedSelectionContextRestoresTemporaryFreeAndLegacyStillDecodes() async throws {
        let vm = makeVM(); defer { vm.cancelDailyAttempt() }
        vm.selectPocket(at: 0)
        try await ready(vm)
        let solved = try XCTUnwrap(vm.solvedShot)
        let encoded = try JSONEncoder().encode(solved.shot)
        let decoded = try JSONDecoder().decode(PlannedShot.self, from: encoded)
        XCTAssertTrue(decoded.isFree)
        XCTAssertEqual(decoded.selectionContext?.prefersPocketAssist, true)
        XCTAssertEqual(decoded.selectionContext?.requestedTargetKey, "_1")
        XCTAssertEqual(decoded.selectionContext?.requestedPocketIndex, 0)
        XCTAssertNotNil(decoded.selectionContext?.temporaryFreeReason)
        let legacy = #"{"targetKey":"_1","pocket":"topRight","velocity":1.5,"spinX":0,"spinY":0}"#
        XCTAssertNil(try JSONDecoder().decode(PlannedShot.self, from: Data(legacy.utf8)).selectionContext)
        let restored = PositionPlayViewModel(); restored.setupScene()
        defer { restored.cancelDailyAttempt() }
        restored.usesAutomaticPocketFallback = true
        restored.configureSequence([.init(before: solved.before, shot: decoded, after: solved.before)])
        restored.enterSequenceMode()
        restored.exitSequenceMode()
        XCTAssertEqual(restored.preferredAimMode, .pocket)
        XCTAssertEqual(restored.aimMode, .free)
        XCTAssertEqual(restored.selectedTargetKey, "_1")
        XCTAssertEqual(restored.selectedPocketIndex, 0)
        XCTAssertNotNil(restored.temporaryFreeReason)
    }

    func testManualSelectionHapticsImmediatelyAndDelaysPocketColour() throws {
        let vm = makeVM(); defer { vm.cancelDailyAttempt() }
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        let ball = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        XCTAssertNotNil(ball.action(forKey: TableBallPulse.actionKey))
        let index = vm.selectedPocketIndex
        var haptics = 0
        vm.scene.pocketSelectionHaptic = { haptics += 1 }
        vm.selectPocket(at:index)
        XCTAssertEqual(haptics, 1)
        let marker = try XCTUnwrap(vm.scene.addPocketMarkers()[index] as? PocketLeatherMarker)
        let pulse = try XCTUnwrap(marker.childNode(withName:"leather_selectionPulse",recursively:true))
        XCTAssertEqual(pulse.opacity,0)
        XCTAssertTrue(pulse.isHidden)
        XCTAssertNotNil(pulse.action(forKey:"pocketSelectionPulse"))
        vm.selectPocket(at:index)
        XCTAssertEqual(haptics, 2, "Repeated accepted clicks each acknowledge once")
    }

    func testAutomaticDefaultAcknowledgesOnceAndParameterRedrawDoesNotReplay() throws {
        let vm = PositionPlayViewModel()
        var haptics = 0
        vm.scene.pocketSelectionHaptic = { haptics += 1 }
        vm.setupScene()
        XCTAssertEqual(haptics, 1)
        defer { vm.cancelDailyAttempt() }
        let marker = try XCTUnwrap(vm.scene.addPocketMarkers()[vm.selectedPocketIndex] as? PocketLeatherMarker)
        let pulse = try XCTUnwrap(marker.childNode(withName: "leather_selectionPulse", recursively: true))
        let initial = try XCTUnwrap(pulse.action(forKey: "pocketSelectionPulse"))
        vm.velocity = 2.2
        XCTAssertTrue(initial === pulse.action(forKey: "pocketSelectionPulse"))
        XCTAssertEqual(pulse.opacity, 1, "Automatic red begins immediately")
        XCTAssertEqual(haptics, 1, "Parameter redraw must not replay feedback")
    }

    func testRapidTargetThenUnavailablePocketKeepsVisiblePreviewInsteadOfOldPrediction() async throws {
        let vm = makeVM(); defer { vm.cancelDailyAttempt() }
        let y = vm.scene.surfaceY + AngleSceneCalculator.ballRadius
        vm.placeFromPalette("_9", atWorld: SCNVector3(0.7, y, 0.3))
        try await ready(vm)
        XCTAssertTrue(vm.selectTarget(key: "_9"))
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let target = try XCTUnwrap(vm.scene.allBallNodes["_9"])
        let candidate = try XCTUnwrap(AngleSceneCalculator.dailyPocketCandidate(cue: cue.position,
            target: target.position, targetKey: "_9", pocketIndex: vm.selectedPocketIndex,
            obstacles: [try XCTUnwrap(vm.scene.allBallNodes["_1"]).position], surfaceY: vm.scene.surfaceY))
        let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: target.position,
            pocket: candidate.aim, ballRadius: AngleSceneCalculator.ballRadius)
        let length = hypotf(ghost.x - cue.position.x, ghost.z - cue.position.z)
        vm.selectPocket(at: 0)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.selectedTargetKey, "_9")
        XCTAssertEqual(vm.freeAimDir?.x ?? 0, (ghost.x - cue.position.x) / length, accuracy: 1e-5)
        XCTAssertEqual(vm.freeAimDir?.z ?? 0, (ghost.z - cue.position.z) / length, accuracy: 1e-5)
        try await ready(vm)
        XCTAssertEqual(vm.selectedTargetKey, "_9")
        XCTAssertEqual(vm.selectedPocketIndex, 0)
        XCTAssertEqual(vm.aimMode, .free)
    }

    func testMissingTargetRejectsPocketAndAllBlockedHasNoFakeRecommendation() throws {
        let vm = makeVM(daily: true); defer { vm.cancelDailyAttempt() }
        for index in 0..<6 {
            let angle = Float(index) * .pi / 3
            vm.placeFromPalette("_\(index + 2)", atWorld: SCNVector3(
                cos(angle) * 0.07, vm.scene.surfaceY + AngleSceneCalculator.ballRadius, sin(angle) * 0.07))
        }
        vm.selectTarget(key: "_1")
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.selectedPocketIndex, -1)
        vm.clearTable()
        vm.selectPocket(at: 1)
        XCTAssertEqual(vm.selectedPocketIndex, -1)
        XCTAssertTrue(vm.scene.addPocketMarkers().allSatisfy { !$0.childNode(withName: "leather_selectionPulse", recursively: true)!.hasActions })
    }
}

@MainActor
final class Daily3DTrajectoryVisibilityTests: XCTestCase {
    private func waitForPrediction(_ vm: PositionPlayViewModel) async throws {
        let deadline = Date().addingTimeInterval(15)
        while vm.solvedShot == nil, Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertNotNil(vm.solvedShot, "Exercise the completed prediction, not an empty scene")
    }

    private func assertNoAssists(_ vm: PositionPlayViewModel, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(vm.scene.ghostBallNode?.isHidden == true, file: file, line: line)
        XCTAssertTrue(vm.scene.contactDotNode?.isHidden == true, file: file, line: line)
        XCTAssertNil(vm.scene.idealObjectLine, file: file, line: line)
        XCTAssertNil(vm.closeupSnapshot, file: file, line: line)
        XCTAssertFalse(vm.scene.rootNode.childNodes.contains { ["tableProjectedAssist", "freeAimPreview", "aimPointMarker"].contains($0.name ?? "") }, file: file, line: line)
    }

    private func assertNoLines(_ vm: PositionPlayViewModel, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertNil(vm.scene.idealObjectLine, file: file, line: line)
        XCTAssertNil(vm.closeupSnapshot, file: file, line: line)
        XCTAssertFalse(vm.scene.rootNode.childNodes.contains { ["tableProjectedAssist", "freeAimPreview", "aimPointMarker"].contains($0.name ?? "") }, file: file, line: line)
    }

    func testPreferencePersistsWithoutChangingSharedDetail() throws {
        let name = "daily.3d.trajectory." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let preferences = UserPreferences(defaults: defaults)
        XCTAssertFalse(preferences.daily3DTrajectoryHidden)
        preferences.trajectoryDetail = .core
        preferences.daily3DTrajectoryHidden = true
        let restored = UserPreferences(defaults: defaults)
        XCTAssertTrue(restored.daily3DTrajectoryHidden)
        XCTAssertEqual(restored.trajectoryDetail, .core)
    }

    func testSolvedPotVisibilityDoesNotChangeShotAndRestoresIn2D() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.scene.tablePreferences = .init(ghostBallStyle: .default)
        try await waitForPrediction(vm)
        let solved = try XCTUnwrap(vm.solvedShot)
        let target = vm.selectedTargetKey, pocket = vm.selectedPocketIndex
        let power = vm.velocity, spinX = vm.spinX, spinY = vm.spinY
        vm.cameraMode = .perspective3D
        let cueHidden = vm.scene.cueStick?.rootNode.isHidden
        vm.hides3DShotAssists = true
        assertNoLines(vm)
        XCTAssertEqual(vm.scene.cueStick?.rootNode.isHidden, cueHidden)
        XCTAssertEqual(vm.selectedTargetKey, target)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertEqual(vm.velocity, power)
        XCTAssertEqual(vm.spinX, spinX)
        XCTAssertEqual(vm.spinY, spinY)
        XCTAssertEqual(vm.solvedShot?.prediction.aimDirection.x, solved.prediction.aimDirection.x)
        XCTAssertEqual(vm.solvedShot?.prediction.aimDirection.z, solved.prediction.aimDirection.z)
        vm.cameraMode = .topDown2D
        XCTAssertTrue(vm.showsShotAssists)
        XCTAssertFalse(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        vm.cameraMode = .perspective3D
        assertNoLines(vm)
        vm.hides3DShotAssists = false
        XCTAssertFalse(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
    }

    func testFreeAimPreviewAndLatePredictionStayHiddenButCueStillWorks() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.scene.tablePreferences = .init(ghostBallStyle: .default)
        vm.aimMode = .free
        vm.cameraMode = .perspective3D
        vm.hides3DShotAssists = true
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        vm.handleTableTap(world: target.position)
        vm.setAimWheelDragging(true)
        vm.nudgeFreeAim(byDegrees: 0.1)
        assertNoLines(vm)
        XCTAssertFalse(try XCTUnwrap(vm.scene.cueStick).rootNode.isHidden)
        vm.setAimWheelDragging(false)
        // Wait for the new intent rather than accepting setupScene's old result.
        let deadline = Date().addingTimeInterval(15)
        while (vm.solvedShot?.shot.isFree != true || vm.isComputing), Date() < deadline {
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(vm.solvedShot?.shot.isFree, true)
        assertNoLines(vm)
        vm.cameraMode = .topDown2D
        vm.nudgeFreeAim(byDegrees: 0.1)
        XCTAssertNil(vm.scene.idealObjectLine)
        XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
    }

    func testReenablingWhileNewAimIsPendingDoesNotDrawPreviousPrediction() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.scene.tablePreferences = .init(ghostBallStyle: .default)
        try await waitForPrediction(vm)
        vm.cameraMode = .perspective3D
        vm.hides3DShotAssists = true
        vm.aimMode = .free
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        vm.handleTableTap(world: target.position)
        vm.nudgeFreeAim(byDegrees: 0.2)
        let direction = try XCTUnwrap(vm.freeAimDir)
        vm.hides3DShotAssists = false
        XCTAssertFalse(vm.scene.rootNode.childNodes.contains { $0.name == "tableProjectedAssist" },
                       "Only the current geometric preview is valid while the new shot is pending")
        XCTAssertNil(vm.scene.idealObjectLine)
        XCTAssertEqual(vm.freeAimDir?.x, direction.x)
        XCTAssertEqual(vm.freeAimDir?.z, direction.z)
    }

    func testOpeningRackGuidesFollowDimensionWithoutChangingBreakIntent() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.scene.tablePreferences = .init(ghostBallStyle: .default)
        vm.hides3DShotAssists = true
        vm.cameraMode = .perspective3D
        vm.startBreakFlow(game: .nineBall, seed: 42)
        let runner = try XCTUnwrap(vm.breakRunner)
        runner.nudgeAim(byDegrees: 0.2)
        let aim = try XCTUnwrap(runner.aimDir)
        XCTAssertFalse(runner.showsAimAssist)
        assertNoAssists(vm)
        XCTAssertFalse(try XCTUnwrap(vm.scene.cueStick).rootNode.isHidden)
        vm.cameraMode = .topDown2D
        XCTAssertTrue(runner.showsAimAssist)
        XCTAssertTrue(vm.scene.rootNode.childNodes.contains { $0.name == "tableProjectedAssist" })
        XCTAssertEqual(runner.aimDir?.x, aim.x)
        XCTAssertEqual(runner.aimDir?.z, aim.z)
        XCTAssertEqual(runner.seed, 42)
        XCTAssertEqual(runner.phase, .racked)
        vm.cancelBreakFlow()
    }
}

@MainActor
final class ContinuousTrajectoryPreviewTests: XCTestCase {
    private func ready(file: StaticString = #filePath, line: UInt = #line, _ predicate: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(15)
        while !predicate(), Date() < deadline { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertTrue(predicate(), "Timed out waiting for preview state", file: file, line: line)
    }

    private func makeVM() async throws -> PositionPlayViewModel {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.clearTable()
        vm.usesContinuousTrajectoryPreview = true
        vm.placeFromPalette(PositionPlayBall.cueKey, atWorld: SCNVector3(-0.5, vm.scene.surfaceY + BallPhysics.radius, 0))
        vm.placeFromPalette("_1", atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, 0))
        vm.aimMode = .free
        vm.handleTableTap(world: SCNVector3(0.5, vm.scene.surfaceY, 0))
        vm.velocity = 1.5
        try await ready { vm.solvedShot != nil && !vm.isComputing }
        return vm
    }

    private func assertSteadyPreviewOpacity(_ vm: PositionPlayViewModel,
                                           file: StaticString = #filePath, line: UInt = #line) {
        let routes = vm.scene.rootNode.childNodes.filter { $0.name == "tableProjectedAssist" }
        XCTAssertFalse(routes.isEmpty, file: file, line: line)
        XCTAssertTrue(routes.allSatisfy { $0.opacity == 1 }, "Physical routes must not pulse with solve state", file: file, line: line)
        XCTAssertEqual(vm.scene.ghostBallNode?.opacity, 1, file: file, line: line)
        XCTAssertEqual(vm.scene.contactDotNode?.opacity, 1, file: file, line: line)
    }

    /// Pause between input samples long enough for real physics to finish while
    /// the finger remains down. This is the gap that used to re-enable the HUD.
    private func checkStableControlsDuringAdjustment(power: Bool) async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        XCTAssertFalse(vm.shotControlsBusy)
        if power { vm.beginPowerDrag() } else { vm.setAimWheelDragging(true) }
        XCTAssertTrue(vm.shotControlsBusy, "Finger-down must publish before the first value change")
        for sample in 1...3 {
            if power { vm.velocity = 1.5 + Double(sample) * 0.1 }
            else { vm.nudgeFreeAim(byDegrees: 0.1) }
            XCTAssertTrue(vm.isComputing)
            assertSteadyPreviewOpacity(vm)
            XCTAssertTrue(vm.shotControlsBusy)
            XCTAssertFalse(vm.showsShotComputationStatus, "Keep the action title stable during adjustment")
            try await ready { !vm.isComputing }
            assertSteadyPreviewOpacity(vm)
            XCTAssertNotNil(vm.solvedShot)
            XCTAssertTrue(vm.shotControlsBusy, "A completed preview must not unlock controls under the finger")
            XCTAssertFalse(vm.showsShotComputationStatus)
            vm.play()
            XCTAssertFalse(vm.isPlaying, "Even a current result cannot shoot before finger-up")
        }
        if power { vm.endPowerDrag(commit: false) } else { vm.setAimWheelDragging(false) }
        XCTAssertFalse(vm.isAdjustingShot)
        XCTAssertTrue(vm.shotControlsBusy, "The final requested result must still gate actions")
        XCTAssertTrue(vm.showsShotComputationStatus)
        vm.play()
        XCTAssertFalse(vm.isPlaying)
        try await ready { !vm.shotControlsBusy }
        XCTAssertNotNil(vm.solvedShot)
        vm.play()
        try await ready { vm.isPlaying }
    }

    func testPowerControlsStayBusyAcrossCompletedPreviews() async throws {
        try await checkStableControlsDuringAdjustment(power: true)
    }

    func testDirectionControlsStayBusyAcrossCompletedPreviews() async throws {
        try await checkStableControlsDuringAdjustment(power: false)
    }

    func testTableAimControlsStayBusyAcrossCompletedPreviews() async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        vm.setAimTableDragging(true)
        XCTAssertTrue(vm.isAdjustingShot)
        XCTAssertTrue(vm.shotControlsBusy)
        vm.nudgeFreeAim(byDegrees: 0.1)
        try await ready { !vm.isComputing }
        XCTAssertTrue(vm.shotControlsBusy, "A completed preview must not unlock controls under the finger")
        XCTAssertFalse(vm.showsShotComputationStatus)
        vm.setAimTableDragging(false)
        XCTAssertTrue(vm.showsShotComputationStatus)
        try await ready { !vm.shotControlsBusy }
    }

    func testBackgroundCancelsAdjustmentWithoutLeavingControlsBusy() async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        for power in [true, false] {
            if power { vm.beginPowerDrag(); vm.velocity += 0.1 }
            else { vm.setAimWheelDragging(true); vm.nudgeFreeAim(byDegrees: 0.1) }
            XCTAssertTrue(vm.shotControlsBusy)
            vm.suspendAuthoringActivity()
            XCTAssertFalse(vm.isAdjustingShot)
            XCTAssertFalse(vm.shotControlsBusy)
            vm.play()
            XCTAssertFalse(vm.isPlaying)
            try await Task.sleep(for: .milliseconds(250))
            XCTAssertFalse(vm.shotControlsBusy, "Cancelled callbacks must not revive busy state")
            vm.resumeAuthoringActivity()
            try await ready { !vm.shotControlsBusy }
            XCTAssertNotNil(vm.solvedShot)
        }
    }

    func testSpinSampleInvalidatesTrajectoryAndCommitsBothAxesOnce() async throws {
        let vm = try await makeVM()
        defer { vm.clearTable() }
        let routes = vm.scene.rootNode.childNodes.filter { $0.name == "tableProjectedAssist" }
        XCTAssertFalse(routes.isEmpty)
        let requests = vm.entryTiming["solveRequests", default: 0]
        vm.updateSpin(x: 0.12, y: 0.18)
        XCTAssertEqual(vm.entryTiming["solveRequests", default: 0], requests + 1)
        XCTAssertEqual(vm.spinX, 0.12)
        XCTAssertEqual(vm.spinY, 0.18)
        XCTAssertTrue(routes.allSatisfy { $0.parent != nil && $0.opacity > 0 }, "The pending input retains its physical reference")
        XCTAssertFalse(vm.isFeasible, "The displayed reference has no execution authority")
        vm.play()
        XCTAssertFalse(vm.isPlaying, "The retained preview must not authorize the old spin")
        try await ready { !vm.isComputing }
        XCTAssertNotNil(vm.livePreviewShot, "The first completed preview is cached after delivery")
        XCTAssertEqual(vm.solvedShot?.shot.spinX, 0.12)
        XCTAssertEqual(vm.solvedShot?.shot.spinY, 0.18)
    }

    func testContinuousSpinDeliversAndFinalResetMatchesPhysics() async throws {
        let vm = try await makeVM()
        defer { vm.clearTable() }
        let before = vm.currentSnapshot()
        for i in 1...70 {
            vm.updateSpin(x: Double(i) / 500, y: Double(i) / 400)
            assertSteadyPreviewOpacity(vm)
            XCTAssertTrue(vm.scene.rootNode.childNodes.contains { $0.name == "tableProjectedAssist" && !$0.isHidden })
            XCTAssertFalse(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
            XCTAssertFalse(vm.isFeasible)
            vm.play()
            XCTAssertFalse(vm.isPlaying)
            try await Task.sleep(for: .milliseconds(10))
        }
        try await ready { !vm.isComputing }
        XCTAssertGreaterThan(vm.entryTiming["livePreviewDeliveries", default: 0], 0)
        XCTAssertEqual(vm.solvedShot?.shot.spinX, vm.spinX)
        XCTAssertEqual(vm.solvedShot?.shot.spinY, vm.spinY)
        vm.updateSpin(x: 0, y: 0)
        XCTAssertNotNil(vm.livePreviewShot)
        try await ready { !vm.isComputing }
        let final = try XCTUnwrap(vm.solvedShot)
        XCTAssertEqual(final.shot.spinX, 0)
        XCTAssertEqual(final.shot.spinY, 0)
        let independent = try XCTUnwrap(PositionPlayShotSolver.solve(before: before, shot: final.shot, surfaceY: vm.scene.surfaceY))
        XCTAssertEqual(final.prediction.cuePath.map { [$0.x, $0.y, $0.z] }, independent.cuePath.map { [$0.x, $0.y, $0.z] })
        XCTAssertFalse(vm.isPlaying)
    }

    func testSpinPreviewInvalidatesOnLeavingAndOtherHostsStayDiscrete() async throws {
        let vm = try await makeVM()
        defer { vm.clearTable() }
        vm.updateSpin(x: 0.1, y: 0.2)
        vm.cancelInteractiveTrajectoryPreview()
        let deliveries = vm.entryTiming["livePreviewDeliveries", default: 0]
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertNil(vm.livePreviewShot)
        XCTAssertEqual(vm.entryTiming["livePreviewDeliveries", default: 0], deliveries)
        vm.play()
        XCTAssertFalse(vm.isPlaying)
        vm.usesContinuousTrajectoryPreview = false
        vm.updateSpin(x: 0.2, y: 0.1)
        XCTAssertNil(vm.livePreviewShot)
        try await ready { !vm.isComputing }
        XCTAssertEqual(vm.solvedShot?.shot.spinX, 0.2)
        XCTAssertEqual(vm.solvedShot?.shot.spinY, 0.1)
    }

    func testContinuousPowerDeliversBeforeReleaseAndFinalShotMatches() async throws {
        let vm = try await makeVM()
        defer { vm.clearTable() }
        let before = vm.currentSnapshot()
        vm.beginPowerDrag()
        let start = CACurrentMediaTime()
        for i in 0..<70 {
            vm.velocity = 1.5 + Double(i) / 100
            vm.play()
            XCTAssertFalse(vm.isPlaying, "A changing preview must never authorize a shot")
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertGreaterThan(vm.entryTiming["livePreviewDuringDrag", default: 0], 1,
                             "Continuous input must not starve every solve until release")
        let preview = try XCTUnwrap(vm.livePreviewShot)
        XCTAssertTrue(preview.prediction.hasFinalTableState)
        XCTAssertFalse(preview.prediction.extraBallPaths.isEmpty, "The struck object ball also needs its full trajectory")
        XCTAssertEqual(vm.currentSnapshot().onTable.mapValues { [$0.x, $0.y] }, before.onTable.mapValues { [$0.x, $0.y] })
        vm.endPowerDrag(commit: true)
        try await ready { !vm.isComputing && vm.solvedShot?.shot.velocity == vm.velocity }
        XCTAssertFalse(vm.isPlaying)
        let final = try XCTUnwrap(vm.solvedShot)
        let independent = try XCTUnwrap(PositionPlayShotSolver.solve(before: before, shot: final.shot, surfaceY: vm.scene.surfaceY))
        XCTAssertEqual(final.prediction.cuePath.map { [$0.x, $0.y, $0.z] }, independent.cuePath.map { [$0.x, $0.y, $0.z] })
        print("LIVE_POWER deliveries=\(vm.entryTiming["livePreviewDuringDrag", default: 0]) wall=\(CACurrentMediaTime()-start) finalMs=\(vm.entryTiming["directMs", default: 0])")
    }

    func testSlowPhysicsRetainsVisiblePreviewAndDeliversDuringInput() async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        vm.previewSolveDelayForTesting = 0.1
        vm.beginPowerDrag()
        let initialDeliveries = vm.entryTiming["livePreviewDuringDrag", default: 0]
        for sample in 0..<60 {
            vm.velocity = 1.6 + Double(sample) / 200
            assertSteadyPreviewOpacity(vm)
            XCTAssertFalse(vm.isFeasible)
            XCTAssertFalse(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
            XCTAssertTrue(vm.scene.rootNode.childNodes.contains { $0.name == "tableProjectedAssist" && !$0.isHidden && $0.opacity > 0 })
            let preview = try XCTUnwrap(vm.livePreviewShot)
            let impact = try XCTUnwrap(preview.prediction.firstCueImpact)
            XCTAssertEqual(vm.scene.ghostBallNode?.position.x, impact.center.x)
            XCTAssertEqual(vm.scene.ghostBallNode?.position.z, impact.center.z)
            vm.play()
            XCTAssertFalse(vm.isPlaying)
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertGreaterThan(vm.entryTiming["livePreviewDuringDrag", default: 0], initialDeliveries + 1)
        vm.endPowerDrag(commit: true)
        try await ready { !vm.isComputing }
        XCTAssertEqual(vm.solvedShot?.shot.velocity, vm.velocity)
        assertSteadyPreviewOpacity(vm)
    }

    func testSlowPreviewCancellationRejectsLateDelivery() async throws {
        let vm = try await makeVM()
        defer { vm.clearTable() }
        vm.previewSolveDelayForTesting = 0.15
        vm.beginPowerDrag()
        vm.velocity = 2
        try await Task.sleep(for: .milliseconds(50))
        vm.suspendAuthoringActivity()
        let deliveries = vm.entryTiming["livePreviewDeliveries", default: 0]
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertNil(vm.livePreviewShot)
        XCTAssertEqual(vm.entryTiming["livePreviewDeliveries", default: 0], deliveries)
        XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        XCTAssertFalse(vm.isComputing)
    }

    func testMinimalAimLineKeepsLatestInputAcrossLatePhysicsDelivery() async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        vm.scene.tablePreferences = .init(values: [.trajectory: Double(TrajectoryDetail.minimal.rawValue)])
        vm.refreshShotAssistVisibility()
        vm.previewSolveDelayForTesting = 0.12
        vm.setAimWheelDragging(true)
        let before = vm.entryTiming["livePreviewDeliveries", default: 0]
        vm.nudgeFreeAim(byDegrees: 0.2)
        let line = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "freeAimPreview", recursively: false))
        XCTAssertFalse(vm.scene.rootNode.childNodes.contains { $0.name == "tableProjectedAssist" },
                       "Minimal mode must not draw an older physical direction beside the input line")
        try await Task.sleep(for: .milliseconds(50))
        vm.nudgeFreeAim(byDegrees: 0.2)
        let latestGeometry = try XCTUnwrap(line.geometry)
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let direction = try XCTUnwrap(vm.freeAimDir)
        let expectedEnd = TrajectoryRenderer.directionLineEnd(cue: cue.position, direction: direction, scene: vm.scene)
        try await ready { vm.entryTiming["livePreviewDeliveries", default: 0] > before }
        XCTAssertTrue(line.parent === vm.scene.rootNode, "Late physics must not remove the live input line")
        XCTAssertTrue(line.geometry === latestGeometry, "A prediction may not rewind current input geometry")
        XCTAssertFalse(vm.scene.rootNode.childNodes.contains { $0.name == "tableProjectedAssist" })
        XCTAssertEqual(vm.scene.closeupCuePath.last?.x ?? .nan, expectedEnd.x, accuracy: 0.00001)
        XCTAssertEqual(vm.scene.closeupCuePath.last?.z ?? .nan, expectedEnd.z, accuracy: 0.00001)
        vm.setAimWheelDragging(false)
        try await ready { !vm.isComputing }
        XCTAssertTrue(line.parent === vm.scene.rootNode)
        XCTAssertTrue(line.geometry === latestGeometry)
        XCTAssertEqual(line.opacity, 1)
    }

    func testFullTrajectoryDoesNotAlternateWithInputDirectionLine() async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        vm.scene.tablePreferences = .init(values: [.trajectory: Double(TrajectoryDetail.full.rawValue)])
        vm.refreshShotAssistVisibility()
        vm.previewSolveDelayForTesting = 0.1
        vm.setAimWheelDragging(true)
        vm.nudgeFreeAim(byDegrees: 0.2)
        XCTAssertNil(vm.scene.rootNode.childNode(withName: "freeAimPreview", recursively: false),
                     "A complete physical route must not be overlaid with a second input direction")
        XCTAssertNotNil(vm.livePreviewShot)
        XCTAssertTrue(vm.scene.rootNode.childNodes.contains { $0.name == "tableProjectedAssist" })
    }

    func testContinuousPreviewReplacesHitWithNoHitAndKeepsFinalRoute() async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        vm.previewSolveDelayForTesting = 0.1
        vm.setAimWheelDragging(true)
        vm.nudgeFreeAim(byDegrees: 90)
        XCTAssertFalse(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        vm.setAimWheelDragging(false)
        try await ready { !vm.isComputing }
        let prediction = try XCTUnwrap(vm.solvedShot?.prediction)
        XCTAssertNil(prediction.firstCueImpact)
        XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        XCTAssertTrue(vm.scene.rootNode.childNodes.contains { $0.name == "tableProjectedAssist" })
    }

    func testSlowPreviewModeChangeRejectsEarlierFreeShot() async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        vm.previewSolveDelayForTesting = 0.1
        vm.beginPowerDrag()
        vm.velocity = 1.8
        try await Task.sleep(for: .milliseconds(50))
        vm.setPreferredAimMode(.pocket)
        let deliveries = vm.entryTiming["livePreviewDeliveries", default: 0]
        try await ready { !vm.isComputing }
        XCTAssertNil(vm.livePreviewShot)
        XCTAssertEqual(vm.entryTiming["livePreviewDeliveries", default: 0], deliveries)
        XCTAssertEqual(vm.aimMode, .pocket)
    }

    func testWheelSwitchFromPocketStartsANewPreviewContext() async throws {
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        vm.usesAutomaticPocketFallback = true
        vm.setPreferredAimMode(.pocket)
        _ = vm.selectTarget(key: "_1")
        vm.selectPocket(at: 1)
        try await ready { !vm.isComputing }
        vm.previewSolveDelayForTesting = 0.1
        vm.beginPowerDrag()
        vm.velocity = 1.8
        try await Task.sleep(for: .milliseconds(50))
        vm.nudgeFreeAim(byDegrees: 0.1)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertNil(vm.livePreviewShot, "A pocket reference cannot survive the wheel's batched mode change")
        try await ready { !vm.isComputing }
        XCTAssertEqual(vm.solvedShot?.shot.isFree, true)
    }

    func testContinuousDirectionDeliversAndClearRejectsLateResults() async throws {
        let vm = try await makeVM()
        defer { vm.clearTable() }
        vm.setAimWheelDragging(true)
        for _ in 0..<70 {
            vm.nudgeFreeAim(byDegrees: 0.01)
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertGreaterThan(vm.entryTiming["livePreviewDuringDrag", default: 0], 1)
        vm.setAimWheelDragging(false)
        try await ready { !vm.isComputing }
        let shot = try XCTUnwrap(vm.solvedShot?.shot)
        let dir = try XCTUnwrap(vm.freeAimDir)
        let expected = PositionPlayShotSolver.canvasDirection(fromScene: dir)
        XCTAssertEqual(shot.freeAim?.x, expected.x)
        XCTAssertEqual(shot.freeAim?.y, expected.y)
        vm.nudgeFreeAim(byDegrees: 1)
        vm.clearTable()
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertNil(vm.livePreviewShot)
        XCTAssertNil(vm.solvedShot)
        XCTAssertFalse(vm.isComputing)
        XCTAssertFalse(vm.isPlaying)
    }

    func testSelectionAndLeavingInvalidatePreview() async throws {
        let vm = try await makeVM()
        defer { vm.clearTable() }
        vm.beginPowerDrag()
        vm.velocity = 2.0
        try await ready { vm.livePreviewShot != nil }
        vm.velocity = 2.1
        vm.cancelPowerRelease()
        vm.usesAutomaticPocketFallback = true
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        XCTAssertNil(vm.livePreviewShot)
        try await ready { !vm.isComputing && vm.solvedShot?.shot.targetKey == "_1" }
        vm.beginPowerDrag()
        vm.velocity = 2.2
        vm.cancelInteractiveTrajectoryPreview()
        let count = vm.entryTiming["livePreviewDeliveries", default: 0]
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertNil(vm.livePreviewShot)
        XCTAssertEqual(vm.entryTiming["livePreviewDeliveries", default: 0], count)
        XCTAssertFalse(vm.isComputing)
        vm.play()
        XCTAssertFalse(vm.isPlaying, "A cancelled preview cannot play a stale solved shot")
    }
}


@MainActor
final class GuidedTryoutControlTests: XCTestCase {
    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = Date().addingTimeInterval(30)
        while !condition(), Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
        XCTAssertTrue(condition())
    }

    func testScratchRetryRestoresActualPreShotBoardAndParameters() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene(); vm.isGuidedTryout = true
        vm.clearTable(); vm.setPreferredAimMode(.free)
        let cueKey = PositionPlayBall.cueKey
        let position = SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, -0.45)
        vm.placeFromPalette(cueKey, atWorld: position)
        vm.velocity = 1.5; vm.spinY = -0.2
        vm.handleTableTap(world: AngleSceneCalculator.pocketPositions(surfaceY: vm.scene.surfaceY)[4])
        try await waitUntil { !vm.isComputing && vm.solvedShot != nil }
        XCTAssertTrue(try XCTUnwrap(vm.solvedShot).prediction.cuePocketed)
        let direction = try XCTUnwrap(vm.freeAimDir)
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 402, height: 700))
        view.scene = vm.scene; view.pointOfView = vm.scene.cameraNode
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        let controller = UIViewController(); controller.view = view
        window.rootViewController = controller; window.makeKeyAndVisible(); view.isPlaying = true
        defer { view.isPlaying = false; window.isHidden = true; vm.clearTable() }
        var settled = 0
        vm.onShotSettled = { _ in settled += 1 }
        vm.play(); XCTAssertTrue(vm.isPlaying)
        try await waitUntil { !vm.isPlaying }
        XCTAssertEqual(settled, 1)
        XCTAssertFalse(vm.onTableKeys.contains(cueKey), "Tryout preserves the scratch result for inspection")
        XCTAssertTrue(vm.canReplay)
        vm.play(); XCTAssertFalse(vm.isPlaying, "A result must be restored before another hit")
        vm.replayCurrent()
        XCTAssertFalse(vm.canReplay)
        XCTAssertEqual(vm.onTableKeys, [cueKey])
        let actual = try XCTUnwrap(vm.scene.allBallNodes[cueKey]).position
        XCTAssertEqual(actual.x, position.x, accuracy: 0.0001)
        XCTAssertEqual(actual.z, position.z, accuracy: 0.0001)
        XCTAssertEqual(vm.velocity, 1.5)
        XCTAssertEqual(vm.spinY, -0.2)
        XCTAssertEqual(vm.preferredAimMode, .free)
        XCTAssertEqual(try XCTUnwrap(vm.freeAimDir).x, direction.x, accuracy: 0.0001)
        XCTAssertEqual(try XCTUnwrap(vm.freeAimDir).z, direction.z, accuracy: 0.0001)
        try await waitUntil { !vm.isComputing }
        XCTAssertTrue(vm.isFeasible)
    }

    func testPauseDuringInterShotHoldDoesNotStartNextShot() async throws {
        let formation = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c029").first)
        let vm = PositionPlayViewModel(); vm.setupScene(); vm.isGuidedTryout = true
        vm.configureSequence(formation.steps); vm.enterSequenceMode()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 402, height: 700))
        view.scene = vm.scene; view.pointOfView = vm.scene.cameraNode
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        let controller = UIViewController(); controller.view = view
        window.rootViewController = controller; window.makeKeyAndVisible(); view.isPlaying = true
        defer { vm.exitSequenceMode(); view.isPlaying = false; window.isHidden = true; vm.clearTable() }
        vm.playSequence()
        try await waitUntil { vm.isSequencePlaying && !vm.isPlaying }
        vm.requestSequencePause()
        XCTAssertTrue(vm.isSequencePaused)
        try await Task.sleep(for: .seconds(1))
        XCTAssertEqual(vm.sequenceStepIndex, 0)
        XCTAssertFalse(vm.isPlaying)
        vm.resumeSequence()
        // Resume preserves the remaining result hold; wait for the next shot before pausing it.
        try await waitUntil { vm.sequenceStepIndex == 1 && vm.guidedSequencePhase == .aiming }
        vm.requestSequencePause()
        try await waitUntil { vm.isSequencePaused }
        XCTAssertEqual(vm.sequenceStepIndex, 1)
    }

    func testFreeStepNavigationRestoresAuthoredBoardAndModeSwitchResetsFirstStep() throws {
        let formation = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c029").first)
        let vm = PositionPlayViewModel(); vm.setupScene(); vm.isGuidedTryout = true
        defer { vm.exitSequenceMode(); vm.clearTable() }
        vm.configureSequence(formation.steps)
        vm.enterSequenceMode()
        vm.enterTryoutFreeMode(aimMode: .free)
        XCTAssertFalse(vm.canGoToPreviousTryoutStep)
        XCTAssertTrue(vm.canGoToNextTryoutStep)
        vm.moveTryoutStep(by: 1); vm.moveTryoutStep(by: 1)
        XCTAssertEqual(vm.sequenceStepIndex, 2)
        XCTAssertEqual(vm.preferredAimMode, .free)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertFalse(vm.isPlaying)
        XCTAssertNotNil(vm.freeAimDir, "Loading a pocket reference in free aim must keep a playable direction")
        let expected = formation.steps[2]
        XCTAssertEqual(Set(vm.onTableKeys), Set(expected.before.onTable.keys))
        for (key, point) in expected.before.onTable {
            let actual = try XCTUnwrap(vm.scene.allBallNodes[key]).position
            let reference = PositionPlayShotSolver.scenePoint(point, surfaceY: vm.scene.surfaceY)
            XCTAssertEqual(actual.x, reference.x, accuracy: 0.00001)
            XCTAssertEqual(actual.z, reference.z, accuracy: 0.00001)
        }
        XCTAssertEqual(vm.velocity, expected.shot.velocity)
        vm.moveTryoutStep(by: -1); vm.moveTryoutStep(by: -1); vm.moveTryoutStep(by: -1)
        XCTAssertEqual(vm.sequenceStepIndex, 0)
        vm.moveTryoutStep(by: 1)
        vm.enterSequenceMode()
        XCTAssertEqual(vm.sequenceStepIndex, 0)
        XCTAssertTrue(vm.isSequenceMode)
        vm.enterTryoutFreeMode(aimMode: .pocket)
        XCTAssertEqual(vm.sequenceStepIndex, 0)
        XCTAssertEqual(vm.selectedTargetKey, formation.steps[0].shot.targetKey)
        XCTAssertEqual(vm.selectedPocketIndex, ShotIntent.pocketIndex(for: formation.steps[0].shot.pocket))
        for _ in 0..<formation.steps.count + 1 { vm.moveTryoutStep(by: 1) }
        XCTAssertEqual(vm.sequenceStepIndex, formation.steps.count - 1)
        XCTAssertFalse(vm.canGoToNextTryoutStep)
        XCTAssertFalse(vm.canReplay)
    }

    func testUnavailableSequenceStepStopsInsteadOfSkippingOrApplyingRecordedOutcome() {
        let vm = PositionPlayViewModel(); vm.setupScene(); vm.isGuidedTryout = true
        defer { vm.exitSequenceMode(); vm.clearTable() }
        let before = BoardSnapshot(onTable: ["_1": CanvasPoint(x: 0.5, y: 0.25)])
        let shot = PlannedShot(targetKey: "_1", pocket: "topLeft", velocity: 1)
        vm.configureSequence([.init(before: before, shot: shot, after: .init(onTable: [:])),
                              .init(before: before, shot: shot, after: before)])
        vm.enterSequenceMode(); vm.toggleSequencePlayback()
        XCTAssertTrue(vm.isSequencePaused)
        XCTAssertFalse(vm.isPlaying)
        XCTAssertEqual(vm.sequenceStepIndex, 0)
        XCTAssertFalse(vm.canContinueTryoutSequence)
        XCTAssertEqual(Set(vm.onTableKeys), Set(before.onTable.keys))
        vm.resumeSequence()
        XCTAssertEqual(vm.sequenceStepIndex, 0)
        XCTAssertTrue(vm.canGoToNextTryoutStep)
        vm.moveTryoutStep(by: 1)
        XCTAssertEqual(vm.sequenceStepIndex, 1)
        XCTAssertFalse(vm.sequenceFinished)
        XCTAssertFalse(vm.canGoToNextTryoutStep)
    }
}

@MainActor
final class GuidedTryoutSequenceCameraTests: XCTestCase {
    private func make(_ id: String) throws -> (PositionPlayViewModel, [SequenceStep], SCNRenderer) {
        let steps = try XCTUnwrap(DrillTryoutBoardStore.formations(for: id).first).steps
        let vm = PositionPlayViewModel()
        vm.scene.configureShotAwareCamera()
        vm.setupScene(loadsDefaultLayout: false)
        vm.enablePlayerCameraControls()
        vm.isGuidedTryout = true
        vm.configureSequence(steps); vm.enterSequenceMode()
        vm.scene.cameraRig?.viewportSize = CGSize(width: 700, height: 350)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        let r = SCNRenderer(device: nil, options: nil)
        r.scene = vm.scene; r.pointOfView = vm.scene.cameraNode
        return (vm, steps, r)
    }

    private func pump(_ vm: PositionPlayViewModel, _ r: SCNRenderer,
                      timeout: TimeInterval = 90, until condition: () -> Bool) async throws {
        let deadline = ProcessInfo.processInfo.systemUptime + timeout
        while !condition(), ProcessInfo.processInfo.systemUptime < deadline {
            r.update(atTime: ProcessInfo.processInfo.systemUptime)
            vm.scene.cameraRig?.update(deltaTime: 0.02)
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertTrue(condition(), "Timeout: \(vm.guidedSequencePhase), \(vm.sequenceStepIndex), \(vm.statusText)")
    }

    func testMiddlePocketDetailAndTryoutUseTheRecordedFirstAndThirdStrokes() async throws {
        let id = "drill_c012"
        let loaded = await DrillContentService.shared.loadDrillFromBundle(id: id)
        let detail = DrillSceneController()
        detail.setup(drill: try XCTUnwrap(loaded))
        let card = try XCTUnwrap(detail.scene.cameraRig)
        card.viewportSize = CGSize(width: 386, height: 220)
        detail.setCameraMode(.perspective3D)
        let detailRenderer = SCNRenderer(device: nil, options: nil)
        detailRenderer.scene = detail.scene
        detailRenderer.pointOfView = detail.scene.cameraNode

        let (tryout, steps, fullRenderer) = try make(id)
        defer { tryout.exitSequenceMode() }
        let full = try XCTUnwrap(tryout.scene.cameraRig)
        full.viewportSize = CGSize(width: 874, height: 402)

        func check(_ rig: CameraRig, step: SequenceStep, name: String) throws {
            let snapshot = try XCTUnwrap(rig.p01Snapshot)
            let layout = try XCTUnwrap(snapshot.layout)
            let solved = try XCTUnwrap(SequenceReplayResolver.solve(step: step, before: step.before,
                                                                   surfaceY: layout.surfaceY))
            let authored = try XCTUnwrap(step.before.onTable[PositionPlayBall.cueKey])
            let cue = PositionPlayShotSolver.scenePoint(authored, surfaceY: layout.surfaceY)
            XCTAssertLessThan(simd_distance(snapshot.shot.cue, SIMD3(cue)), 0.001, name)
            XCTAssertLessThan(simd_distance(snapshot.shot.aim, SIMD3(solved.aimDirection)), 0.001, name)
            // Formal third-person cameras follow the resting cue elevation.
            // Compare card and full-window framing under that same contract.
            XCTAssertEqual(snapshot.state.followsCueElevation, true, name)
            let shaftSetback = CueClearance.tipOffset + CueStroke.addressPull + CueClearance.shaftLength
            XCTAssertEqual(snapshot.state.firstPersonSetback, shaftSetback, name)
            let standard = try XCTUnwrap(P01CameraMotion(shot: snapshot.shot, layout: layout,
                anchoredTransitions: true, firstPersonSetback: shaftSetback, followsCueElevation: true))
            XCTAssertLessThan(simd_distance(snapshot.pose.eye, standard.pose.eye), 0.001, name)
            XCTAssertLessThan(simd_distance(snapshot.pose.forward, standard.pose.forward), 0.001, name)
            let projected = try XCTUnwrap(snapshot.pose.project(snapshot.shot.cue, layout: layout))
            let strike = CueStroke.strikePosition(cue: cue, aim: solved.aimDirection, spinX: step.shot.spinX, spinY: step.shot.spinY)
            XCTAssertLessThan(simd_distance(snapshot.shot.strike, SIMD3(strike)), 0.001, name)
            XCTAssertEqual(projected.x, 0.5, accuracy: 0.002, name) // Both recorded strokes use centre ball.
            // A card with the same camera position can still reveal more shaft and floor.
            // Compare its vertical framing with the full-window camera for this exact address.
            var fullWindow = layout
            fullWindow.viewport = SIMD2(874, 402)
            fullWindow.aimLensAspect = nil
            let reference = try XCTUnwrap(P01CameraMotion(shot: snapshot.shot, layout: fullWindow,
                anchoredTransitions: true, firstPersonSetback: shaftSetback, followsCueElevation: true))
            XCTAssertEqual(snapshot.pose.verticalFOV, reference.pose.verticalFOV, accuracy: 0.001, name)
            XCTAssertLessThan(simd_distance(snapshot.pose.eye, reference.pose.eye), 0.001, name)
            let shaftPoint = snapshot.shot.strike - snapshot.shot.aim * 0.4
            let framedShaft = try XCTUnwrap(snapshot.pose.project(shaftPoint, layout: layout))
            let referenceShaft = try XCTUnwrap(reference.pose.project(shaftPoint, layout: fullWindow))
            XCTAssertEqual(framedShaft.y, referenceShaft.y, accuracy: 0.001, name)
            let evidence = XCTAttachment(string: "viewport=\(layout.viewport) aim=\(snapshot.shot.aim) eye=\(snapshot.pose.eye) pitchRadians=\(snapshot.pose.pitch) cueUV=\(projected)")
            evidence.name = name
            evidence.lifetime = .keepAlways
            add(evidence)
        }

        try check(card, step: steps[0], name: "c012-detail-first")
        try check(full, step: steps[0], name: "c012-tryout-first")
        detail.play()
        let deadline = ProcessInfo.processInfo.systemUptime + 60
        while !(detail.stepLabel.contains("3/8") && detail.playbackPhase == .aiming),
              ProcessInfo.processInfo.systemUptime < deadline {
            detailRenderer.update(atTime: ProcessInfo.processInfo.systemUptime)
            card.update(deltaTime: 0.02)
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(detail.playbackPhase, .aiming)
        XCTAssertTrue(detail.stepLabel.contains("3/8"))
        try check(card, step: steps[2], name: "c012-detail-third")
        detail.togglePlayback()
        tryout.playSequence()
        try await pump(tryout, fullRenderer) { tryout.sequenceStepIndex == 2 && tryout.guidedSequencePhase == .aiming }
        try check(full, step: steps[2], name: "c012-tryout-third")
    }

    func testSwitchBetweenAuthoredSequenceAndFreeCameraOnSameBoard() throws {
        let (vm, steps, _) = try make("drill_c029")
        defer { vm.exitSequenceMode(); vm.clearTable() }
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        XCTAssertEqual(rig.cameraPolicy, .p01Replayable)
        for _ in 0..<2 {
            vm.enterTryoutFreeMode(aimMode: .free)
            XCTAssertTrue(rig.p01AnchoredTransitions)
            XCTAssertTrue(vm.canNudgeP01TableAim)
            let before = try XCTUnwrap(vm.freeAimDir)
            vm.nudgeP01TableFreeAim(byDegrees: 10)
            let after = try XCTUnwrap(vm.freeAimDir)
            XCTAssertGreaterThan(simd_distance(SIMD3(before), SIMD3(after)), 0.1)
            let shot = try XCTUnwrap(rig.p01Snapshot?.shot)
            XCTAssertLessThan(simd_distance(simd_normalize(shot.aim), simd_normalize(SIMD3(after))), 0.001)
            vm.enterSequenceMode()
            XCTAssertEqual(rig.cameraPolicy, .p01Replayable)
            XCTAssertEqual(rig.p01Snapshot?.state.view, .thirdPerson)
            XCTAssertFalse(vm.canNudgeP01TableAim)
            XCTAssertEqual(vm.sequenceStepIndex, 0)
            for (key, point) in steps[0].before.onTable {
                let actual = try XCTUnwrap(vm.scene.allBallNodes[key]).position
                let expected = PositionPlayShotSolver.scenePoint(point, surfaceY: vm.scene.surfaceY)
                XCTAssertEqual(actual.x, expected.x, accuracy: 0.0001)
                XCTAssertEqual(actual.z, expected.z, accuracy: 0.0001)
            }
        }
    }

    func testIndependentEightShotsArrangeBeforeCameraAndPauseResumesSameStage() async throws {
        let (vm, steps, r) = try make("drill_c042")
        defer { vm.exitSequenceMode() }
        vm.playSequence()
        try await pump(vm, r) { vm.guidedSequencePhase == .aiming }
        vm.requestSequencePause()
        try await pump(vm, r) { vm.isSequencePaused }
        let target = try XCTUnwrap(vm.scene.allBallNodes[steps[1].shot.targetKey])
        XCTAssertTrue(target.isHidden)
        let oldCamera = try XCTUnwrap(vm.scene.cameraRig?.p01Snapshot?.pose)
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let rest = cue.simdPosition
        vm.resumeSequence()
        XCTAssertEqual(vm.guidedSequencePhase, .arranging)
        XCTAssertEqual(cue.simdPosition, rest)
        XCTAssertEqual(target.opacity, 0, accuracy: 0.0001)
        XCTAssertEqual(vm.scene.cameraRig?.p01Snapshot?.pose.eye, oldCamera.eye)
        vm.requestSequencePause()
        XCTAssertTrue(vm.isSequencePaused)
        let paused = cue.simdPosition
        try await Task.sleep(for: .milliseconds(150))
        r.update(atTime: ProcessInfo.processInfo.systemUptime)
        XCTAssertEqual(cue.simdPosition, paused)
        vm.resumeSequence()
        try await pump(vm, r) { vm.guidedSequencePhase == .transitioning }
        for (key, pt) in steps[1].before.onTable {
            let node = try XCTUnwrap(vm.scene.allBallNodes[key])
            let expected = PositionPlayShotSolver.scenePoint(pt, surfaceY: vm.scene.surfaceY)
            XCTAssertFalse(node.isHidden)
            XCTAssertEqual(node.opacity, 1, accuracy: 0.0001)
            XCTAssertEqual(node.position.x, expected.x, accuracy: 0.00001)
            XCTAssertEqual(node.position.z, expected.z, accuracy: 0.00001)
        }
        vm.requestSequencePause()
        let camera = vm.scene.cameraRig?.p01Snapshot?.pose
        ShotPlayCamera.setMode(.topDown2D, on: vm)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertTrue(vm.isSequencePaused)
        XCTAssertEqual(vm.scene.cameraRig?.p01Snapshot?.pose.eye, camera?.eye)
        vm.resumeSequence()
        try await pump(vm, r) { vm.sequenceFinished }
        XCTAssertEqual(vm.sequenceStepIndex, 7)
        XCTAssertTrue(vm.canContinueTryoutSequence)
        XCTAssertEqual(vm.guidedSequencePhase, .finished)
    }

    func testContinuousFourShotsPreserveRestAndBackgroundThenManualReplay() async throws {
        let (vm, _, r) = try make("drill_c081")
        defer { vm.exitSequenceMode() }
        vm.playSequence()
        try await pump(vm, r) { vm.guidedSequencePhase == .moving }
        vm.suspendGuidedSequence()
        let frozen = vm.scene.allBallNodes.mapValues(\.simdPosition)
        let poses = vm.scene.captureBallPoses()
        try await Task.sleep(for: .milliseconds(150))
        r.update(atTime: ProcessInfo.processInfo.systemUptime)
        for (key, point) in frozen { XCTAssertEqual(vm.scene.allBallNodes[key]?.simdPosition, point) }
        for (key, pose) in poses { XCTAssertEqual(vm.scene.allBallNodes[key]?.simdOrientation.vector, pose.vector) }
        vm.resumeSequence(); vm.requestSequencePause()
        try await pump(vm, r) { vm.isSequencePaused }
        let stopped = vm.scene.allBallNodes.mapValues(\.simdPosition)
        let stoppedPoses = vm.scene.captureBallPoses()
        vm.resumeSequence()
        XCTAssertEqual(vm.guidedSequencePhase, .transitioning)
        for (key, point) in stopped { XCTAssertEqual(vm.scene.allBallNodes[key]?.simdPosition, point) }
        try await pump(vm, r) { vm.guidedSequencePhase == .aiming }
        for (key, point) in stopped { XCTAssertEqual(vm.scene.allBallNodes[key]?.simdPosition, point) }
        for (key, pose) in stoppedPoses { XCTAssertEqual(vm.scene.allBallNodes[key]?.simdOrientation.vector, pose.vector) }
        try await pump(vm, r) { vm.sequenceFinished }
        XCTAssertEqual(vm.sequenceStepIndex, 3)
        XCTAssertTrue(vm.canContinueTryoutSequence)
        vm.moveTryoutStep(by: -1)
        XCTAssertEqual(vm.guidedSequencePhase, .arranging)
        try await pump(vm, r) { vm.isSequencePaused }
        XCTAssertEqual(vm.sequenceStepIndex, 2)
        XCTAssertTrue(vm.canContinueTryoutSequence)
    }

    func testExitDuringArrangementCancelsOldCallbacksAndMissingTargetDoesNotReseat() async throws {
        let (vm, steps, r) = try make("drill_c081")
        defer { vm.exitSequenceMode() }
        vm.playSequence()
        try await pump(vm, r) { vm.guidedSequencePhase == .aiming }
        vm.requestSequencePause()
        try await pump(vm, r) { vm.isSequencePaused }
        let target = try XCTUnwrap(vm.scene.allBallNodes[steps[1].shot.targetKey])
        target.isHidden = true
        let rest = vm.scene.allBallNodes.mapValues(\.simdPosition)
        vm.resumeSequence()
        XCTAssertFalse(vm.canContinueTryoutSequence)
        XCTAssertTrue(target.isHidden)
        for (key, point) in rest { XCTAssertEqual(vm.scene.allBallNodes[key]?.simdPosition, point) }
        vm.moveTryoutStep(by: -1)
        XCTAssertEqual(vm.guidedSequencePhase, .arranging)
        vm.exitSequenceMode()
        let exited = vm.scene.allBallNodes.mapValues(\.simdPosition)
        try await Task.sleep(for: .milliseconds(600))
        r.update(atTime: ProcessInfo.processInfo.systemUptime)
        XCTAssertFalse(vm.isSequenceMode)
        XCTAssertFalse(vm.isPlaying)
        XCTAssertFalse(vm.scene.rootNode.hasActions)
        for (key, point) in exited { XCTAssertEqual(vm.scene.allBallNodes[key]?.simdPosition, point) }
    }
}

@MainActor
final class BatchSelectiveRerecordingTests: XCTestCase {
    private func archive() -> PositionPlaySequence {
        let steps = (0..<3).map { index in
            let before = BoardSnapshot(onTable: [PositionPlayBall.cueKey: .init(x: 0.35 + Double(index) * 0.08, y: 0.25)])
            let after = BoardSnapshot(onTable: [PositionPlayBall.cueKey: .init(x: 0.4 + Double(index) * 0.08, y: 0.25)])
            return SequenceStep(before: before, shot: .init(targetKey: "", pocket: "", velocity: 0.45,
                freeAim: .init(x: 1, y: 0)), after: after, note: "Original \(index)",
                recordedDirection: .init(x: 1, z: 0))
        }
        return PositionPlaySequence(name: "Selective edit", initial: steps[0].before, steps: steps)
    }
    private func bytes<T: Encodable>(_ value: T) throws -> Data {
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(value)
    }
    private func ready(_ vm: PositionPlayViewModel) async throws {
        let deadline = Date().addingTimeInterval(20)
        while (vm.isComputing || !vm.isFeasible), Date() < deadline { try await Task.sleep(for: .milliseconds(25)) }
        XCTAssertFalse(vm.isComputing)
        XCTAssertTrue(vm.isFeasible, vm.statusText)
    }
    private func record(_ vm: PositionPlayViewModel) async throws {
        try await ready(vm)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = vm.scene; renderer.pointOfView = vm.scene.cameraNode
        let expectedDirection = try XCTUnwrap(vm.solvedShot?.prediction.recordedDirection)
        let solved = try XCTUnwrap(vm.solvedShot)
        let expectedAnalysis = try XCTUnwrap(ShotAnalysis.make(prediction: solved.prediction, shot: solved.shot, before: solved.before, surfaceY: vm.scene.surfaceY))
        let recordedIndex = vm.rerecordingStepIndex ?? vm.stepCount
        vm.play()
        XCTAssertTrue(vm.isPlaying)
        XCTAssertFalse(vm.beginRerecording(at: 0), "Cannot change selection during a shot")
        let deadline = Date().addingTimeInterval(25)
        while vm.isPlaying, Date() < deadline {
            renderer.update(atTime: ProcessInfo.processInfo.systemUptime)
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertFalse(vm.isPlaying, vm.statusText)
        let saved = try XCTUnwrap(vm.sequence.steps.indices.contains(recordedIndex) ? vm.sequence.steps[recordedIndex].recordedDirection : nil)
        XCTAssertEqual(saved.x.bitPattern, expectedDirection.x.bitPattern)
        XCTAssertEqual(saved.z.bitPattern, expectedDirection.z.bitPattern)
        XCTAssertEqual(vm.sequence.steps[recordedIndex].analysis, expectedAnalysis)
        let decoded = try JSONDecoder().decode(SequenceStep.self, from: bytes(vm.sequence.steps[recordedIndex]))
        XCTAssertEqual(decoded.analysis, expectedAnalysis)
    }
    private func assertEngineAfter(_ step: SequenceStep, surfaceY: Float) throws {
        let encoded = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes(step)) as? [String: Any])
        XCTAssertNil(encoded["trajectory"])
        XCTAssertTrue(try XCTUnwrap(step.recordedDirection).isValid)
        let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before: step.before, shot: step.shot, surfaceY: surfaceY))
        XCTAssertTrue(prediction.hasFinalTableState)
        for (key, point) in step.after.onTable {
            let stop = try XCTUnwrap(prediction.finalPositions[PositionPlayShotSolver.predName(boardKey: key, shot: step.shot)])
            let normalized = AngleSceneCalculator.sceneToNormalized(position: stop)
            XCTAssertEqual(point.x, Double(normalized.x), accuracy: 0.000001)
            XCTAssertEqual(point.y, Double(normalized.y), accuracy: 0.000001)
        }
    }
    private func recordedArchive(surfaceY: Float) throws -> PositionPlaySequence {
        var result = archive()
        for index in result.steps.indices {
            var step = result.steps[index]
            let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before: step.before, shot: step.shot, surfaceY: surfaceY))
            XCTAssertTrue(prediction.hasFinalTableState)
            XCTAssertTrue(prediction.pocketedBalls.isEmpty)
            let stop = AngleSceneCalculator.sceneToNormalized(position: try XCTUnwrap(prediction.finalPositions[ShotInput.cueBallName]))
            step.after = BoardSnapshot(onTable: [PositionPlayBall.cueKey: .init(x: Double(stop.x), y: Double(stop.y))])
            step.recordedDirection = prediction.recordedDirection
            result.steps[index] = step
        }
        return result
    }

    func testSingleShotReplacementKeepsOtherShotsAndPreviewsEveryAuthoredBoard() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = try recordedArchive(surfaceY: vm.scene.surfaceY)
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 1, scope: .singleStep))
        vm.nudgeBall(key: PositionPlayBall.cueKey, direction: .right)
        vm.velocity = 0.65
        try await record(vm)
        XCTAssertNil(vm.rerecordingStepIndex)
        XCTAssertEqual(vm.stepCount, 3)
        XCTAssertEqual(vm.authoringCurrentStepIndex, 1)
        XCTAssertEqual(vm.authoringCurrentRerecordingScope, .singleStep)
        for index in [0, 2] { XCTAssertEqual(try bytes(vm.sequence.steps[index]), try bytes(original.steps[index])) }
        XCTAssertEqual(try bytes(vm.sequence.initial), try bytes(original.initial))
        XCTAssertEqual(vm.sequence.id, original.id)
        XCTAssertEqual(vm.sequence.steps[1].note, original.steps[1].note)
        XCTAssertNotEqual(vm.sequence.steps[1].id, original.steps[1].id)
        XCTAssertNotEqual(try bytes(vm.sequence.steps[1].after), try bytes(original.steps[1].after))
        XCTAssertTrue(SequenceSceneTransition.requiresBoardChange(after: vm.sequence.steps[1].after, before: vm.sequence.steps[2].before))
        let updated = vm.sequence
        let savedBytes = try bytes(updated)
        let reloaded = try JSONDecoder().decode(PositionPlaySequence.self, from: savedBytes)
        XCTAssertEqual(try bytes(reloaded), savedBytes, "Round-trip must preserve every retained shot")
        vm.loadSequenceForSelectiveRerecording(reloaded)
        let editorBoard = vm.currentSnapshot()
        var starts: [UUID: BoardSnapshot] = [:]
        vm.sequenceShotEventsObserver = { id, _ in starts[id] = vm.currentSnapshot() }
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = vm.scene; renderer.pointOfView = vm.scene.cameraNode
        vm.previewPlayRecordedSequence()
        var checked = Set<Int>()
        let deadline = Date().addingTimeInterval(45)
        while vm.isSequencePlaying, Date() < deadline {
            let index = vm.sequenceStepIndex
            if vm.isPlaying, !checked.contains(index), let played = vm.solvedShot?.prediction {
                let expected = try XCTUnwrap(SequenceReplayResolver.solve(step: updated.steps[index], surfaceY: vm.scene.surfaceY))
                XCTAssertEqual(played.finalPositions[ShotInput.cueBallName]?.x, expected.finalPositions[ShotInput.cueBallName]?.x)
                XCTAssertEqual(played.finalPositions[ShotInput.cueBallName]?.z, expected.finalPositions[ShotInput.cueBallName]?.z)
                checked.insert(index)
            }
            renderer.update(atTime: ProcessInfo.processInfo.systemUptime)
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertFalse(vm.isSequencePlaying)
        XCTAssertFalse(vm.isSequenceMode, vm.statusText)
        XCTAssertEqual(checked, Set(updated.steps.indices))
        XCTAssertEqual(starts.count, updated.steps.count)
        for step in updated.steps {
            let actual = try XCTUnwrap(starts[step.id]?.onTable[PositionPlayBall.cueKey])
            XCTAssertEqual(actual.x, step.before.onTable[PositionPlayBall.cueKey]!.x, accuracy: 0.000001)
            XCTAssertEqual(actual.y, step.before.onTable[PositionPlayBall.cueKey]!.y, accuracy: 0.000001)
        }
        XCTAssertEqual(try bytes(vm.sequence), savedBytes)
        XCTAssertEqual(try bytes(vm.currentSnapshot()), try bytes(editorBoard))
    }

    func testSingleFirstAndLastReplacementRetryNeverRemovesOtherShots() async throws {
        for index in [0, 2] {
            let vm = PositionPlayViewModel(); vm.setupScene()
            let original = try recordedArchive(surfaceY: vm.scene.surfaceY)
            vm.loadSequenceForSelectiveRerecording(original)
            XCTAssertTrue(vm.beginRerecording(at: index, scope: .singleStep))
            try await record(vm)
            XCTAssertEqual(vm.stepCount, 3)
            for other in original.steps.indices where other != index {
                XCTAssertEqual(try bytes(vm.sequence.steps[other]), try bytes(original.steps[other]))
            }
            let replaced = try bytes(vm.sequence)
            vm.replayCurrent()
            XCTAssertEqual(vm.rerecordingStepIndex, index)
            XCTAssertEqual(vm.rerecordingScope, .singleStep)
            XCTAssertEqual(try bytes(vm.sequence), replaced)
            vm.resumeSequenceAppending()
            XCTAssertNil(vm.rerecordingStepIndex)
            XCTAssertEqual(vm.authoringCurrentStepIndex, 2)
            XCTAssertEqual(vm.authoringCurrentRerecordingScope, .followingSteps)
            XCTAssertEqual(try bytes(vm.sequence), replaced)
            vm.cancelDailyAttempt()
        }
    }

    func testSingleSelectionFailureInitialPreviewAndSwitchDoNotCommit() throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = archive()
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 1, scope: .singleStep))
        vm.showAuthoringInitialBoard(); vm.returnFromAuthoringInitialBoard()
        XCTAssertEqual(vm.rerecordingScope, .singleStep)
        XCTAssertEqual(vm.rerecordingStepIndex, 1)
        vm.removeFromTable(PositionPlayBall.cueKey); vm.play()
        XCTAssertFalse(vm.isPlaying)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        XCTAssertFalse(vm.beginRerecording(at: 99, scope: .followingSteps))
        XCTAssertEqual(vm.rerecordingScope, .singleStep)
        XCTAssertTrue(vm.beginRerecording(at: 1, scope: .followingSteps))
        XCTAssertEqual(vm.rerecordingScope, .followingSteps)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        XCTAssertTrue(vm.beginRerecording(at: 2, scope: .singleStep))
        XCTAssertTrue(vm.restorePreviousBoardForAppending())
        XCTAssertNil(vm.rerecordingStepIndex)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
    }

    func testInitialPreviewReturnsExactEditingStateWithoutChangingArchive() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        var original = archive()
        original.initial = BoardSnapshot(onTable: [PositionPlayBall.cueKey: .init(x: 0.2, y: 0.2)])
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 1))
        vm.nudgeBall(key: PositionPlayBall.cueKey, direction: .up)
        vm.velocity = 0.55
        vm.updateSpin(x: 0.1, y: 0.2)
        vm.nudgeFreeAim(byDegrees: 3)
        try await ready(vm)
        let board = vm.currentSnapshot(), poses = vm.scene.captureBallPoses()
        let direction = try XCTUnwrap(vm.freeAimDir)
        let velocity = vm.velocity, spinX = vm.spinX, spinY = vm.spinY
        vm.showAuthoringInitialBoard()
        XCTAssertTrue(vm.isViewingAuthoringInitial)
        XCTAssertEqual(vm.currentSnapshot().onTable[PositionPlayBall.cueKey]!.x, original.steps[0].before.onTable[PositionPlayBall.cueKey]!.x, accuracy: 0.000001)
        vm.play()
        XCTAssertFalse(vm.isPlaying, "Viewing must not append or replace any shot")
        XCTAssertFalse(vm.beginRerecording(at: 99))
        XCTAssertTrue(vm.isViewingAuthoringInitial)
        vm.returnFromAuthoringInitialBoard()
        XCTAssertFalse(vm.isViewingAuthoringInitial)
        XCTAssertEqual(vm.rerecordingStepIndex, 1)
        XCTAssertEqual(vm.velocity, velocity); XCTAssertEqual(vm.spinX, spinX); XCTAssertEqual(vm.spinY, spinY)
        XCTAssertEqual(vm.freeAimDir!.x, direction.x); XCTAssertEqual(vm.freeAimDir!.z, direction.z)
        XCTAssertEqual(try bytes(vm.currentSnapshot()), try bytes(board))
        for (key, pose) in poses { XCTAssertEqual(vm.scene.captureBallPoses()[key], pose) }
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
    }

    func testInitialPreviewCanStartAgainOrSelectAnotherShotWithoutEarlyTruncation() throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = archive()
        vm.loadSequenceForSelectiveRerecording(original)
        vm.showAuthoringInitialBoard(); vm.beginAuthoringFromInitial()
        XCTAssertFalse(vm.isViewingAuthoringInitial)
        XCTAssertEqual(vm.rerecordingStepIndex, 0)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        vm.showAuthoringInitialBoard()
        XCTAssertTrue(vm.beginRerecording(at: 2))
        XCTAssertFalse(vm.isViewingAuthoringInitial)
        XCTAssertEqual(vm.rerecordingStepIndex, 2)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        vm.showAuthoringInitialBoard(); vm.resumeSequenceAppending()
        XCTAssertFalse(vm.isViewingAuthoringInitial)
        XCTAssertNil(vm.rerecordingStepIndex)
    }

    func testInitialOnlyArchivePreviewAndResetDoNotLeakReturnState() throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = PositionPlaySequence(name: "Initial only", initial: archive().initial)
        vm.loadSequenceForSelectiveRerecording(original)
        vm.nudgeBall(key: PositionPlayBall.cueKey, direction: .right)
        vm.showAuthoringInitialBoard(); vm.beginAuthoringFromInitial()
        XCTAssertFalse(vm.isViewingAuthoringInitial)
        XCTAssertTrue(vm.sequence.steps.isEmpty)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        XCTAssertEqual(vm.currentSnapshot().onTable[PositionPlayBall.cueKey]!.x, original.initial.onTable[PositionPlayBall.cueKey]!.x, accuracy: 0.000001)
        vm.showAuthoringInitialBoard(); vm.resetAll()
        let reset = vm.currentSnapshot()
        vm.returnFromAuthoringInitialBoard()
        XCTAssertFalse(vm.isViewingAuthoringInitial)
        XCTAssertEqual(try bytes(vm.currentSnapshot()), try bytes(reset))
    }

    func testLoadSelectRetryAndCancelNeverRewriteArchive() throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = archive()
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        XCTAssertFalse(vm.beginRerecording(at: -1)); XCTAssertFalse(vm.beginRerecording(at: 3))
        for index in [0, 1, 2] {
            XCTAssertTrue(vm.beginRerecording(at: index))
            XCTAssertEqual(vm.rerecordingStepIndex, index)
            XCTAssertEqual(vm.velocity, original.steps[index].shot.velocity)
            XCTAssertEqual(vm.currentSnapshot().onTable[PositionPlayBall.cueKey]!.x,
                           original.steps[index].before.onTable[PositionPlayBall.cueKey]!.x, accuracy: 0.000001)
            vm.replayCurrent()
            XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        }
        vm.resumeSequenceAppending()
        XCTAssertNil(vm.rerecordingStepIndex)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        XCTAssertEqual(vm.currentSnapshot().onTable[PositionPlayBall.cueKey]!.x,
                       original.currentBoard.onTable[PositionPlayBall.cueKey]!.x, accuracy: 0.000001)
    }
    func testFollowingTemplateUsesEachOriginalInputAndNewRestIncludingRetry() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        var original = archive()
        for i in original.steps.indices {
            original.steps[i].shot.velocity = 0.4 + Double(i) * 0.1
            original.steps[i].shot.spinX = Double(i) * 0.03
            original.steps[i].shot.spinY = Double(i) * 0.05
            original.steps[i].shot.freeAim = .init(x: i == 1 ? -1 : 1, y: 0)
        }
        let originalBytes = try bytes(original)
        vm.loadSequenceForSelectiveRerecording(original)
        vm.beginAuthoringFromInitial()
        XCTAssertEqual(vm.authoringTemplateStepIndex, 0)
        XCTAssertEqual(try bytes(vm.authoringLandingReference?.point), try bytes(original.steps[0].after.onTable[PositionPlayBall.cueKey]))
        vm.velocity = 0.48 // An author's adjustment must be kept on retry, not reset to the template.
        try await record(vm)
        XCTAssertEqual(vm.sequence.steps[0].shot.velocity, 0.48)
        XCTAssertEqual(vm.authoringTemplateStepIndex, 1)
        XCTAssertEqual(vm.velocity, original.steps[1].shot.velocity)
        XCTAssertEqual(vm.spinX, original.steps[1].shot.spinX)
        XCTAssertEqual(vm.spinY, original.steps[1].shot.spinY)
        XCTAssertEqual(vm.aimMode, .free)
        XCTAssertEqual(vm.freeAimDir!.x, -1, accuracy: 0.00001)
        let stop = vm.sequence.steps[0].after
        XCTAssertEqual(try bytes(vm.currentSnapshot()), try bytes(stop))
        XCTAssertNotEqual(try bytes(stop), try bytes(original.steps[1].before))
        vm.replayCurrent()
        XCTAssertEqual(vm.authoringTemplateStepIndex, 0)
        XCTAssertEqual(try bytes(vm.authoringLandingReference?.point), try bytes(original.steps[0].after.onTable[PositionPlayBall.cueKey]))
        XCTAssertEqual(vm.velocity, 0.48)
        try await record(vm)
        for i in 1..<3 {
            XCTAssertEqual(vm.authoringTemplateStepIndex, i)
            XCTAssertEqual(try bytes(vm.authoringLandingReference?.point), try bytes(original.steps[i].after.onTable[PositionPlayBall.cueKey]))
            let previous = vm.sequence.steps.last!.after
            XCTAssertEqual(vm.velocity, original.steps[i].shot.velocity)
            XCTAssertEqual(vm.spinX, original.steps[i].shot.spinX)
            XCTAssertEqual(vm.spinY, original.steps[i].shot.spinY)
            try await record(vm)
            XCTAssertEqual(try bytes(vm.sequence.steps[i].before), try bytes(previous))
            try assertEngineAfter(vm.sequence.steps[i], surfaceY: vm.scene.surfaceY)
        }
        XCTAssertNil(vm.authoringTemplateStepIndex)
        XCTAssertNil(vm.authoringLandingReference)
        XCTAssertEqual(vm.stepCount, 3)
        XCTAssertEqual(try bytes(original), originalBytes)
    }

    func testOriginalLandingReferenceSingleRetryPreviewCancelAndPocketed() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = archive()
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertNil(vm.authoringLandingReference)
        XCTAssertTrue(vm.beginRerecording(at: 1, scope: .singleStep))
        let oldPoint = original.steps[1].after.onTable[PositionPlayBall.cueKey]
        XCTAssertEqual(try bytes(vm.authoringLandingReference?.point), try bytes(oldPoint))
        XCTAssertNotEqual(try bytes(oldPoint), try bytes(original.steps[2].before.onTable[PositionPlayBall.cueKey]))
        vm.showAuthoringInitialBoard()
        XCTAssertNil(vm.authoringLandingReference)
        vm.returnFromAuthoringInitialBoard()
        XCTAssertEqual(try bytes(vm.authoringLandingReference?.point), try bytes(oldPoint))
        try await record(vm)
        XCTAssertNil(vm.authoringLandingReference)
        XCTAssertNotEqual(try bytes(vm.sequence.steps[1].after.onTable[PositionPlayBall.cueKey]), try bytes(oldPoint))
        vm.replayCurrent()
        XCTAssertEqual(try bytes(vm.authoringLandingReference?.point), try bytes(oldPoint), "Retry must retain the original goal")
        vm.resumeSequenceAppending()
        XCTAssertNil(vm.authoringLandingReference)
        var pocketed = original
        pocketed.steps[0].cuePocketed = true
        vm.loadSequenceForSelectiveRerecording(pocketed)
        XCTAssertTrue(vm.beginRerecording(at: 0))
        XCTAssertNil(vm.authoringLandingReference?.point, "Even an inconsistent stored point must not depict a potted cue on the table")
        XCTAssertEqual(vm.authoringLandingReference?.cuePocketed, true)
        XCTAssertTrue(vm.authoringLandingHint?.contains("落袋") == true)
        var missing = original
        missing.steps[0].after.onTable.removeValue(forKey: PositionPlayBall.cueKey)
        vm.loadSequenceForSelectiveRerecording(missing)
        XCTAssertTrue(vm.beginRerecording(at: 0))
        XCTAssertNil(vm.authoringLandingReference?.point)
        XCTAssertTrue(vm.authoringLandingHint?.contains("未记录") == true)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(missing))
    }

    func testFollowingTemplateMissingTargetRequiresSelectionAndCancelClearsTemplate() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        var original = archive()
        original.steps[1].shot = .init(targetKey: "_2", pocket: "topLeft", velocity: 0.6, spinX: 0.1, spinY: -0.1)
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 0))
        try await record(vm)
        XCTAssertEqual(vm.aimMode, .pocket)
        XCTAssertNil(vm.selectedTargetKey)
        XCTAssertTrue(vm.authoringTemplateHint!.contains("请重新选择"))
        XCTAssertEqual(vm.spinX, 0.1)
        XCTAssertEqual(vm.velocity, 0.6)
        vm.play(); XCTAssertFalse(vm.isPlaying)
        vm.resumeSequenceAppending()
        XCTAssertNil(vm.authoringTemplateStepIndex)
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 0, scope: .singleStep))
        XCTAssertNil(vm.authoringTemplateStepIndex)
    }

    func testFollowingTemplateRestoresPocketSelectionAgainstNewBoard() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        var original = archive()
        original.steps[0].before.onTable["_2"] = .init(x: 0.7, y: 0.35)
        original.steps[1].shot = .init(targetKey: "_2", pocket: "topRight", velocity: 0.6, spinX: 0.05, spinY: 0.1)
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 0))
        try await record(vm)
        XCTAssertEqual(vm.authoringTemplateStepIndex, 1)
        XCTAssertEqual(vm.aimMode, .pocket)
        XCTAssertEqual(vm.selectedTargetKey, "_2")
        XCTAssertEqual(vm.selectedPocketIndex, ShotIntent.pocketIndex(for: "topRight"))
        XCTAssertEqual(vm.velocity, 0.6); XCTAssertEqual(vm.spinX, 0.05); XCTAssertEqual(vm.spinY, 0.1)
        XCTAssertEqual(try bytes(vm.currentSnapshot()), try bytes(vm.sequence.steps[0].after))
        vm.showAuthoringInitialBoard(); vm.returnFromAuthoringInitialBoard()
        XCTAssertEqual(vm.authoringTemplateStepIndex, 1)
        XCTAssertEqual(vm.selectedTargetKey, "_2")
        vm.restorePreviousBoardForAppending()
        XCTAssertNil(vm.authoringTemplateStepIndex)
    }

    func testArchiveBackupPreservesExactBytesForRenameAndSameFilename() throws {
        #if targetEnvironment(simulator)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let original = archive()
        let first = try BatchSequenceArchive.archive(original, drillId: "drill_c999", imageStem: "manual01", directory: root.path)
        let oldBytes = try Data(contentsOf: first)
        var changed = original; changed.steps.removeLast()
        let second = try BatchSequenceArchive.archive(changed, drillId: "drill_c999", imageStem: "manual01", directory: root.path)
        XCTAssertFalse(FileManager.default.fileExists(atPath: first.path))
        let secondBytes = try Data(contentsOf: second)
        changed.steps[0].shot.velocity = 0.8
        _ = try BatchSequenceArchive.archive(changed, drillId: "drill_c999", imageStem: "manual01", directory: root.path)
        let backups = try XCTUnwrap(FileManager.default.enumerator(at: root.appendingPathComponent("_backups"), includingPropertiesForKeys: nil))
        let jsons = backups.allObjects.compactMap { $0 as? URL }.filter { $0.pathExtension == "json" }
        let bytes = try jsons.map { try Data(contentsOf: $0) }
        XCTAssertEqual(bytes.count, 2)
        XCTAssertTrue(bytes.contains(oldBytes)); XCTAssertTrue(bytes.contains(secondBytes))
        XCTAssertNotEqual(try Data(contentsOf: second), secondBytes)
        #else
        throw XCTSkip("BatchSequenceArchive is a simulator-only content-authoring tool")
        #endif
    }

    func testBackupFailureDoesNotOverwriteOriginal() throws {
        #if targetEnvironment(simulator)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        var original = archive()
        let file = try BatchSequenceArchive.archive(original, drillId: "drill_c999", imageStem: "manual01", directory: root.path)
        let before = try Data(contentsOf: file)
        try Data().write(to: root.appendingPathComponent("_backups"))
        original.steps.removeLast()
        XCTAssertThrowsError(try BatchSequenceArchive.archive(original, drillId: "drill_c999", imageStem: "manual01", directory: root.path))
        XCTAssertEqual(try Data(contentsOf: file), before)
        #else
        throw XCTSkip("BatchSequenceArchive is a simulator-only content-authoring tool")
        #endif
    }

    func testMiddleShotCommitsOnlyPrefixThenContinuesRecording() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = archive()
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 1))
        vm.velocity = 0.5
        try await record(vm)
        XCTAssertNil(vm.rerecordingStepIndex)
        XCTAssertEqual(vm.stepCount, 2)
        XCTAssertEqual(try bytes(vm.sequence.steps[0]), try bytes(original.steps[0]))
        XCTAssertEqual(try bytes(vm.sequence.initial), try bytes(original.initial))
        XCTAssertNotEqual(vm.sequence.steps[1].id, original.steps[1].id)
        try assertEngineAfter(vm.sequence.steps[1], surfaceY: vm.scene.surfaceY)
        let stop = vm.sequence.steps[1].after
        try await record(vm)
        XCTAssertEqual(vm.stepCount, 3)
        XCTAssertEqual(vm.sequence.steps[2].before.onTable[PositionPlayBall.cueKey]!.x,
                       stop.onTable[PositionPlayBall.cueKey]!.x, accuracy: 0.000001)
    }
    func testFirstAndLastShotTruncateAtSelectedBoundary() async throws {
        for index in [0, 2] {
            let vm = PositionPlayViewModel(); vm.setupScene()
            let original = archive()
            vm.loadSequenceForSelectiveRerecording(original)
            XCTAssertTrue(vm.beginRerecording(at: index))
            try await record(vm)
            XCTAssertEqual(vm.stepCount, index + 1)
            for prefix in 0..<index { XCTAssertEqual(try bytes(vm.sequence.steps[prefix]), try bytes(original.steps[prefix])) }
            try assertEngineAfter(vm.sequence.steps[index], surfaceY: vm.scene.surfaceY)
            vm.cancelDailyAttempt()
        }
    }
    func testInvalidShotKeepsSelectedSuffix() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = archive()
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 1))
        vm.removeFromTable(PositionPlayBall.cueKey)
        vm.play()
        XCTAssertFalse(vm.isPlaying)
        XCTAssertEqual(vm.rerecordingStepIndex, 1)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
    }

    func testPreviousBoardKeepsShotsAndAppendsAfterCueMoveEvenFromRerecording() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let original = archive()
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 0))
        XCTAssertTrue(vm.restorePreviousBoardForAppending())
        XCTAssertNil(vm.rerecordingStepIndex)
        XCTAssertEqual(try bytes(vm.sequence), try bytes(original))
        XCTAssertEqual(vm.currentSnapshot().onTable[PositionPlayBall.cueKey]!.x,
                       original.steps.last!.before.onTable[PositionPlayBall.cueKey]!.x, accuracy: 0.000001)
        vm.nudgeBall(key: PositionPlayBall.cueKey, direction: .right)
        let moved = vm.currentSnapshot()
        try await record(vm)
        XCTAssertEqual(vm.stepCount, original.steps.count + 1)
        for index in original.steps.indices {
            XCTAssertEqual(try bytes(vm.sequence.steps[index]), try bytes(original.steps[index]))
        }
        let appended = vm.sequence.steps.last!
        XCTAssertEqual(appended.before.onTable[PositionPlayBall.cueKey]!.x,
                       moved.onTable[PositionPlayBall.cueKey]!.x, accuracy: 0.000001)
        XCTAssertEqual(appended.before.onTable[PositionPlayBall.cueKey]!.y,
                       moved.onTable[PositionPlayBall.cueKey]!.y, accuracy: 0.000001)
        try assertEngineAfter(appended, surfaceY: vm.scene.surfaceY)
        let recorded = try bytes(vm.sequence)
        XCTAssertTrue(vm.restorePreviousBoardForAppending())
        XCTAssertEqual(try bytes(vm.sequence), recorded)
        XCTAssertEqual(vm.currentSnapshot().onTable[PositionPlayBall.cueKey]!.y,
                       moved.onTable[PositionPlayBall.cueKey]!.y, accuracy: 0.000001)
        vm.showAuthoringInitialBoard()
        XCTAssertFalse(vm.restorePreviousBoardForAppending())
        XCTAssertTrue(vm.isViewingAuthoringInitial)
        XCTAssertEqual(try bytes(vm.sequence), recorded)
    }
}


extension BatchSelectiveRerecordingTests {
    func testPocketAuthoringRecordsActualDirectionAndRoundTrips() async throws {
        let formation = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c001").first)
        let original = PositionPlaySequence(name: "Pocket direction recording",
            initial: formation.initial, steps: formation.steps)
        let vm = PositionPlayViewModel(); vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        vm.loadSequenceForSelectiveRerecording(original)
        XCTAssertTrue(vm.beginRerecording(at: 0, scope: .singleStep))
        try await ready(vm)
        XCTAssertEqual(vm.aimMode, .pocket)
        try await record(vm)
        let step = vm.sequence.steps[0]
        XCTAssertFalse(step.shot.isFree)
        let decoded = try JSONDecoder().decode(SequenceStep.self, from: bytes(step))
        let prediction = try XCTUnwrap(SequenceReplayResolver.solve(step: decoded, surfaceY: vm.scene.surfaceY))
        XCTAssertTrue(prediction.hasFinalTableState)
        try assertEngineAfter(decoded, surfaceY: vm.scene.surfaceY)
        for index in 1..<original.steps.count {
            XCTAssertEqual(try bytes(original.steps[index]), try bytes(vm.sequence.steps[index]))
        }
    }
}

@MainActor
final class SharedShotReplayCameraTests: XCTestCase {
    private func waitUntil(_ predicate: () -> Bool, scene: AngleTrainingScene,
                           timeout: TimeInterval = 30) async throws {
        let deadline = Date().addingTimeInterval(timeout)
        while !predicate(), Date() < deadline {
            scene.cameraRig?.update(deltaTime: 0.02)
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertTrue(predicate(), "Playback/solve did not finish")
    }

    private func host(_ scene: AngleTrainingScene) throws -> (SCNView, UIWindow) {
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 874, height: 402))
        view.scene = scene; view.pointOfView = scene.cameraNode
        scene.cameraRig?.viewportSize = view.bounds.size
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene))
        let controller = UIViewController(); controller.view = view
        window.rootViewController = controller; window.makeKeyAndVisible(); view.isPlaying = true
        return (view, window)
    }

    private func snapshot(namedBalls: Bool = false, withNextTarget: Bool = false) throws -> SolveShotSnapshot {
        var before = BoardSnapshot(onTable: [
            PositionPlayBall.cueKey: CanvasPoint(x: 0.5, y: 0.36),
            "_1": CanvasPoint(x: 0.5, y: 0.16)])
        if withNextTarget { before.onTable["_2"] = CanvasPoint(x: 0.7, y: 0.23) }
        var shot = PlannedShot(targetKey: "_1", pocket: "topCenter", velocity: 1.4)
        if namedBalls { shot.freeAim = CanvasPoint(x: 0, y: -1) }
        let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before: before, shot: shot, surfaceY: BTTablePhysics.surfaceY))
        XCTAssertTrue(prediction.hasFinalTableState)
        let solution = PositionPlaySolution(shot: shot, prediction: prediction, cushionCount: 0,
            potted: prediction.objectPocketed, margin: 0, summary: "Replay fixture", satisfiesConstraint: true)
        return SolveShotSnapshot(before: before, shot: shot, prediction: prediction,
            solutions: [solution], currentIndex: 0, draft: nil, velocity: shot.velocity,
            spinX: 0, spinY: 0, allowSideSpin: true, basicPositionOnly: false)
    }

    /// Exercise real cue/action callbacks. A different observation angle makes a missing restore visible.
    private func exercise<Host: TeachingCameraHost>(host: Host, initialView: CameraRig.PlayerView = .firstPerson,
                          verifiesRollingView: Bool = false, dismissDuringReplayMotion: Bool = false,
                          play: () -> Void, replay: () -> Void, isPlaying: () -> Bool,
                          stop: (() -> Void)? = nil, prepareObservation: () -> Void = {},
                          prepareStoppedReplay: () -> Void = {},
                          verifyReturned: () -> Void = {}, dismiss: () -> Void) async throws {
        let scene = host.scene
        let (view, window) = try self.host(scene)
        defer { dismiss(); view.isPlaying = false; window.isHidden = true }
        host.setCameraMode(.perspective3D)
        let rig = try XCTUnwrap(scene.cameraRig)
        XCTAssertTrue(host.requestPlayerView(initialView, animated: false))
        for _ in 0..<100 { rig.update(deltaTime: 0.02) }
        try await waitUntil({ !rig.isTransitioning }, scene: scene)
        let shotView = scene.cameraNode.transform
        let strikeAim = scene.lastCueAim
        play()
        XCTAssertTrue(isPlaying(), "Original shot must start")
        if verifiesRollingView {
            XCTAssertFalse(host.isTeachingShotRolling)
            XCTAssertFalse(host.requestPlayerView(.thirdPerson, animated: false), "The cue stroke still owns the camera")
            try await waitUntil({ host.isTeachingShotRolling }, scene: scene, timeout: 5)
            XCTAssertTrue(isPlaying())
            let shot = try XCTUnwrap(rig.p01RollingShot)
            let aim = try XCTUnwrap(strikeAim)
            XCTAssertEqual(shot.aim.x, aim.x, accuracy: 0.0001)
            XCTAssertEqual(shot.aim.z, aim.z, accuracy: 0.0001)
            XCTAssertTrue(host.requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true))
            rig.handlePinch(scale: 1.25)
            host.beginTemporaryTopDown()
            XCTAssertFalse(host.temporaryTopDownActive, "An observation switch must not open board editing")
        }
        try await waitUntil({ !isPlaying() }, scene: scene)
        XCTAssertFalse(host.isTeachingShotRolling)
        prepareObservation()
        host.requestSurfaceOverview()
        for _ in 0..<100 { rig.update(deltaTime: 0.02) }
        try await waitUntil({ !rig.isTransitioning }, scene: scene)
        var returnView = scene.cameraNode.transform
        var returnOverview = rig.overviewControlSelected
        XCTAssertTrue(returnOverview)
        XCTAssertFalse(SCNMatrix4EqualToMatrix4(shotView, returnView), "Fixture needs distinct viewpoints")
        let poses = scene.captureBallPoses(), rails = scene.railInventory.snapshot()
        let visible = Set(scene.allBallNodes.filter { !$0.value.isHidden }.keys)
        let positions = scene.allBallNodes.filter { !$0.value.isHidden }.mapValues { [$0.position.x, $0.position.y, $0.position.z] }
        func assertBoard(_ stage: String) {
            verifyReturned()
            XCTAssertEqual(rig.overviewControlSelected, returnOverview, stage)
            XCTAssertEqual(scene.captureBallPoses(), poses, stage)
            XCTAssertEqual(scene.railInventory.snapshot(), rails, stage)
            XCTAssertEqual(Set(scene.allBallNodes.filter { !$0.value.isHidden }.keys), visible, stage)
            XCTAssertEqual(scene.allBallNodes.filter { !$0.value.isHidden }.mapValues { [$0.position.x, $0.position.y, $0.position.z] }, positions, stage)
        }
        for _ in 0..<2 {
            replay()
            XCTAssertTrue(isPlaying())
            XCTAssertFalse(host.isTeachingShotRolling, "Replay retains its recorded camera")
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, shotView), "Replay must begin at original view")
            XCTAssertEqual(rig.playerView, initialView)
            XCTAssertFalse(rig.overviewControlSelected)
            try await waitUntil({ !isPlaying() }, scene: scene)
            assertBoard("Natural finish in 3D")
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, returnView), "Replay must return observation")
            rig.update(deltaTime: 1 / 60)
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, returnView), "Restored camera must survive its next frame")
        }
        if let stop {
            prepareStoppedReplay()
            // v79: a changed solver filter is a fresh camera decision. Capture the
            // settled current view, which this replay must restore exactly.
            for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
            returnView = scene.cameraNode.transform
            returnOverview = rig.overviewControlSelected
            replay()
            XCTAssertTrue(isPlaying())
            stop()
            XCTAssertFalse(isPlaying())
            assertBoard("Immediate stop")
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, returnView))
            try await Task.sleep(for: .seconds(1))
            XCTAssertFalse(isPlaying())
            assertBoard("Immediate stop after one second")
        }
        host.setCameraMode(.topDown2DRotated)
        replay()
        XCTAssertTrue(isPlaying())
        XCTAssertTrue(scene.cameraNode.camera?.usesOrthographicProjection == true)
        try await waitUntil({ !isPlaying() }, scene: scene)
        assertBoard("Natural finish in 2D")
        XCTAssertEqual(scene.currentCameraMode, .topDown2DRotated)
        host.setCameraMode(.perspective3D)
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, returnView))
        replay()
        XCTAssertTrue(isPlaying())
        if dismissDuringReplayMotion {
            let cue = try XCTUnwrap(scene.cueBallNode)
            let start = cue.simdPosition
            try await waitUntil({ simd_distance(cue.simdPosition, start) > 0.03 }, scene: scene, timeout: 5)
        } else {
            // Dismiss while the recorded cue callback is still pending.
            try await Task.sleep(for: .milliseconds(150))
        }
        dismiss()
        XCTAssertFalse(isPlaying())
        assertBoard("Dismiss active replay")
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, returnView))
        try await Task.sleep(for: .seconds(1))
        XCTAssertFalse(isPlaying())
        assertBoard("Dismiss active replay after one second")
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, returnView))
    }

    func testSiluReplayLifecycle() async throws {
        let vm = SiluTrainerViewModel(); vm.setupScene()
        vm.restore(from: .init(snapshot: try snapshot(withNextTarget: true), selectedTargetKey: "_1", selectedPocketIndex: 5))
        try await exercise(host: vm, verifiesRollingView: true, play: vm.play,
            replay: vm.replayLastShot, isPlaying: { vm.isPlaying }, prepareObservation: {
                XCTAssertEqual(vm.selectedTargetKey, "_2")
                XCTAssertEqual(vm.scene.cameraRig?.p01Snapshot?.state.distance, P01CameraMotion.State().distance)
            }, dismiss: vm.stopForDismissal)
    }

    func testPlanThreeReplayLifecycle() async throws {
        let vm = PlanThreeViewModel(); vm.setupScene()
        vm.restore(from: .init(snapshot: try snapshot(), ball1Key: "_1", ball2Key: nil, ball3Key: nil,
            pocket1Index: 5, pocket2Index: -1, armedRole: nil))
        try await exercise(host: vm, verifiesRollingView: true, play: vm.play,
            replay: vm.replayLastShot, isPlaying: { vm.isPlaying }, dismiss: vm.stopForDismissal)
    }


    func testBankSolveReplayLifecycle() async throws {
        let vm = BankShotViewModel(); vm.setupScene(); vm.requestPrimaryAction()
        defer { vm.stopForDismissal() }
        try await waitUntil({ !vm.isSolving }, scene: vm.scene, timeout: 120)
        if !vm.hasSolution {
            for pocket in 0..<6 {
                vm.selectPocket(pocket); vm.requestPrimaryAction()
                try await waitUntil({ !vm.isSolving }, scene: vm.scene, timeout: 120)
                if vm.hasSolution { break }
            }
        }
        XCTAssertTrue(vm.canStrike)
        var returnIndex = vm.currentIndex
        var returnCushions = vm.selectedCushions
        var returnHasSolution = true
        try await exercise(host: vm, verifiesRollingView: true, play: vm.strike,
            replay: vm.replaySolveShot, isPlaying: { vm.isPlaying }, stop: vm.stopStrike,
            prepareObservation: { vm.nextSolution(); returnIndex = vm.currentIndex },
            prepareStoppedReplay: {
                vm.selectCushions(99)
                XCTAssertEqual(vm.scene.cameraRig?.playerView, .thirdPerson, "Filter choice is a new v79 camera decision")
                XCTAssertFalse(vm.hasSolution, "Fixture must preserve an empty filtered catalog")
                returnIndex = vm.currentIndex; returnCushions = vm.selectedCushions; returnHasSolution = false
            },
            verifyReturned: {
                XCTAssertEqual(vm.currentIndex, returnIndex)
                XCTAssertEqual(vm.selectedCushions, returnCushions)
                XCTAssertEqual(vm.hasSolution, returnHasSolution)
            }, dismiss: vm.stopForDismissal)
    }

    func testBankReplayRestoresDifferentCurrentTarget() async throws {
        let vm = BankShotViewModel(); vm.setupScene()
        let power = CushionReflectionSettings.power
        defer { vm.stopForDismissal(); CushionReflectionSettings.power = power }
        vm.toggleMode()
        let position = try XCTUnwrap(vm.scene.targetBallNodes.first).position
        vm.placeObstacle("_1", atWorld: nil)
        vm.selectTarget(key: "_1")
        vm.removeFromTable("_8")
        let target = try XCTUnwrap(vm.scene.targetBallNodes.first)
        vm.dragBegan(node: target); vm.handleDrag(node: target, to: position); vm.dragEnded(node: target)
        vm.reflectionPower = 3.6
        vm.toggleMode()
        try await waitUntil({ !vm.isSolving }, scene: vm.scene, timeout: 120)
        XCTAssertTrue(vm.canStrike)
        XCTAssertEqual(vm.selectedTargetKey, "_1")
        try await exercise(host: vm, verifiesRollingView: true, play: vm.strike,
            replay: {
                vm.replaySolveShot()
                XCTAssertEqual(vm.selectedTargetKey, "_1", "Replay uses the struck target")
                XCTAssertTrue(vm.scene.targetBallNodes.first === target)
            }, isPlaying: { vm.isPlaying }, stop: vm.stopStrike,
            prepareObservation: {
                vm.placeObstacle("_8", atWorld: nil)
                vm.selectTarget(key: "_8")
                XCTAssertEqual(vm.selectedTargetKey, "_8")
            }, verifyReturned: {
                XCTAssertEqual(vm.selectedTargetKey, "_8", "Replay returns to the current target")
                XCTAssertTrue(vm.scene.targetBallNodes.first === vm.scene.allBallNodes["_8"])
                XCTAssertEqual(vm.onTableObstacleKeys, ["_1"])
            }, dismiss: vm.stopForDismissal)
    }

    func testDiamondSolveReplayLifecycle() async throws {
        let vm = DiamondSystemViewModel(); vm.setupScene(); vm.requestPrimaryAction()
        defer { vm.stopForDismissal() }
        try await waitUntil({ !vm.isSolving }, scene: vm.scene, timeout: 120)
        XCTAssertTrue(vm.canStrike)
        var returnIndex = vm.currentIndex
        var returnCushions = vm.selectedCushions
        var returnHasSolution = true
        // This kick route has no clear first-person entry; exercise its supported shot view.
        try await exercise(host: vm, initialView: .thirdPerson, verifiesRollingView: true, play: vm.strike,
            replay: vm.replaySolveShot, isPlaying: { vm.isPlaying }, stop: vm.stopStrike,
            prepareObservation: { vm.nextSolution(); returnIndex = vm.currentIndex },
            prepareStoppedReplay: {
                vm.selectCushions(99)
                XCTAssertEqual(vm.scene.cameraRig?.playerView, .thirdPerson, "Filter choice is a new v79 camera decision")
                XCTAssertFalse(vm.hasSolution, "Fixture must preserve an empty filtered catalog")
                returnIndex = vm.currentIndex; returnCushions = vm.selectedCushions; returnHasSolution = false
            },
            verifyReturned: {
                XCTAssertEqual(vm.currentIndex, returnIndex)
                XCTAssertEqual(vm.selectedCushions, returnCushions)
                XCTAssertEqual(vm.hasSolution, returnHasSolution)
            }, dismiss: vm.stopForDismissal)
    }

    func testBankFreeReplayLifecycle() async throws {
        let vm = BankShotViewModel(); vm.setupScene(); vm.toggleMode()
        defer { vm.stopForDismissal() }
        vm.reflectionPower = 1.4
        try await waitUntil({ vm.canFreeStrike }, scene: vm.scene)
        try await exercise(host: vm, verifiesRollingView: true, dismissDuringReplayMotion: true, play: vm.freeStrike,
            replay: vm.replayLastShot, isPlaying: { vm.isPlaying }, stop: vm.stopStrike, dismiss: vm.stopForDismissal)
    }

    func testDiamondFreeReplayLifecycle() async throws {
        let vm = DiamondSystemViewModel(); vm.setupScene(); vm.toggleMode()
        defer { vm.stopForDismissal() }
        vm.reflectionPower = 1.4
        try await waitUntil({ vm.canFreeStrike }, scene: vm.scene)
        try await exercise(host: vm, verifiesRollingView: true, dismissDuringReplayMotion: true, play: vm.freeStrike,
            replay: vm.replayLastShot, isPlaying: { vm.isPlaying }, stop: vm.stopStrike, dismiss: vm.stopForDismissal)
    }

    func testReplayWithNoSaved3DViewDoesNotLeaveShotCameraCached() throws {
        let scene = AngleTrainingScene(); scene.setupScene()
        scene.setCameraMode(.perspective3D, animated: false)
        let original = try XCTUnwrap(ShotReplayCamera.capture(in: scene))
        scene.setCameraMode(.topDown2DRotated, animated: false)
        scene.discardSavedPerspectiveView()
        XCTAssertNil(scene.capturePerspectiveView())
        var replay = ShotReplayCamera()
        replay.begin(in: scene)
        replay.showShot(original, in: scene, aim: SCNVector3(0, 0, -1))
        XCTAssertNotNil(scene.capturePerspectiveView())
        replay.finish(in: scene)
        XCTAssertNil(scene.capturePerspectiveView())
        XCTAssertEqual(scene.currentCameraMode, .topDown2DRotated)
        replay.finish(in: scene)
        XCTAssertNil(scene.capturePerspectiveView())
    }
}

extension ContinuousTrajectoryPreviewTests {
    private func countDerivedWork(_ prefix: String, _ body: () throws -> Void) rethrows {
        #if DEBUG
        let previous = Thread.current.threadDictionary[PredictionDerivedWork.threadKey]
        Thread.current.threadDictionary[PredictionDerivedWork.threadKey] = prefix
        defer { Thread.current.threadDictionary[PredictionDerivedWork.threadKey] = previous }
        #endif
        try body()
    }

    func testCompletedMemoIsSharedByDeliveryRepaintAndContinuousInput() async throws {
        #if DEBUG && !CUE_SCRATCH_QUIET
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        var closeupStates: [[String: Any]] = []
        let preparationPrefix = "A1a.closeup.preparation." + UUID().uuidString
        // Read actual private gate state for this diagnostic; never mutate the gate
        // or use reflection to manufacture a production snapshot.
        @MainActor func recordCloseupState(_ phase: String, workPrefix: String? = nil) throws {
            func unwrapped(_ value: Any) -> Any? {
                let mirror = Mirror(reflecting: value)
                if mirror.displayStyle == .optional { return mirror.children.first.flatMap { unwrapped($0.value) } }
                return value
            }
            let storedGate = try XCTUnwrap(Mirror(reflecting: vm).children.first {
                $0.label?.contains("closeupGate") == true
            }, "The initialized production gate must be observable in this DEBUG test")
            let gate = try XCTUnwrap(unwrapped(storedGate.value) as? AimCloseupGate)
            func field(_ name: String) throws -> Any? {
                let stored = try XCTUnwrap(Mirror(reflecting: gate).children.first { $0.label == name },
                                           "Missing production gate diagnostic field \(name)")
                return unwrapped(stored.value)
            }
            let aiming = try XCTUnwrap(field("aiming") as? Bool)
            let drags = try XCTUnwrap(field("activeDrags") as? Set<AimCloseupGate.DragSource>)
            let pending = try field("pending") as? AimCloseupSnapshot
            let published = try field("published") as? AimCloseupSnapshot
            let pendingDirectionBits = pending?.shotDirection.map { [Double($0.x).bitPattern, Double($0.y).bitPattern] } ?? []
            let publishedDirectionBits = published?.shotDirection.map { [Double($0.x).bitPattern, Double($0.y).bitPattern] } ?? []
            var state: [String: Any] = [
                "phase": phase, "gateNear": gate.isNear, "gateAiming": aiming,
                "gateActiveDragCount": drags.count, "gatePendingPresent": pending != nil,
                "gatePublishedPresent": published != nil, "gatePendingEqualsPublished": pending == published,
                "gatePendingDirectionBits": pendingDirectionBits,
                "gatePublishedDirectionBits": publishedDirectionBits,
                "hostSnapshotPresent": vm.closeupSnapshot != nil,
                "hostNilWhileGatePublished": vm.closeupSnapshot == nil && published != nil,
                "hostSolidPoints": vm.closeupSnapshot?.cueSolidPath.count ?? 0,
                "hostDashedPoints": vm.closeupSnapshot?.cueDashedPath.count ?? 0,
                "showsShotAssists": vm.showsShotAssists, "trajectoryDetail": vm.scene.effectiveTrajectoryDetail.rawValue,
                "isPlaying": vm.isPlaying, "isBreakMode": vm.isBreakMode, "isSequenceMode": vm.isSequenceMode,
                "isFormationEditing": vm.isFormationEditing, "wheelDragging": vm.isAimWheelDragging,
                "cueHidden": vm.scene.cueBallNode?.isHidden ?? true, "aimMode": String(describing: vm.aimMode),
                "hasSolved": vm.solvedShot != nil, "isComputing": vm.isComputing,
                "hasFreeAimDirection": vm.freeAimDir != nil,
                "preparationPlanarCalls": PerformanceProfiler.callCount(for: preparationPrefix + ".planarPoint")
            ]
            if let workPrefix {
                state["measuredCounts"] = Dictionary(uniqueKeysWithValues:
                    ["routeSegment", "boundarySort", "impactSort", "planarPoint"].map {
                        ($0, PerformanceProfiler.callCount(for: workPrefix + "." + $0))
                    })
            }
            closeupStates.append(state)
        }
        defer {
            do {
                let data = try JSONSerialization.data(withJSONObject: closeupStates, options: [.prettyPrinted, .sortedKeys])
                let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
                attachment.name = "A1a-closeup-gate-continuous-input"
                attachment.lifetime = .keepAlways; add(attachment)
            } catch { XCTFail("Could not retain actual closeup gate states: \(error)") }
        }
        try recordCloseupState("after-makeVM")
        vm.scene.tablePreferences = .init(ghostBallStyle: .default,
            values: [.trajectory: Double(TrajectoryDetail.full.rawValue), .separation: 0])
        vm.setAimWheelDragging(true)
        try recordCloseupState("after-wheel-begin")
        vm.refreshShotAssistVisibility()
        try recordCloseupState("after-initial-refresh")
        // A discrete solve can clear the host snapshot while the gate retains its
        // equal published value. A real direction change exercises the normal emit
        // path; wait for that input's new completed result before measuring reuse.
        let previousPresentationID = ObjectIdentifier(try XCTUnwrap(vm.solvedShot).presentation)
        countDerivedWork(preparationPrefix) { vm.nudgeFreeAim(byDegrees: 0.01) }
        try recordCloseupState("after-preparation-nudge")
        try await ready {
            guard !vm.isComputing, let solved = vm.solvedShot, let direction = vm.freeAimDir else { return false }
            let currentAim = PositionPlayShotSolver.canvasDirection(fromScene: direction)
            let solvedBoard = solved.before.onTable.mapValues { [$0.x.bitPattern, $0.y.bitPattern] }
            let currentBoard = vm.currentSnapshot().onTable.mapValues { [$0.x.bitPattern, $0.y.bitPattern] }
            return ObjectIdentifier(solved.presentation) != previousPresentationID
                && solved.shot.targetKey == "" && solved.shot.pocket == ""
                && solved.shot.velocity == vm.velocity && solved.shot.spinX == vm.spinX && solved.shot.spinY == vm.spinY
                && solved.shot.freeAim?.x == currentAim.x && solved.shot.freeAim?.y == currentAim.y
                && solvedBoard == currentBoard
                && solved.prediction.feasible && solved.prediction.hasFinalTableState
                && vm.livePreviewShot?.presentation === solved.presentation && vm.closeupSnapshot != nil
        }
        try recordCloseupState("prepared-new-current-result")
        let initial = try XCTUnwrap(vm.solvedShot)
        XCTAssertNotNil(initial.prediction.firstCueImpact)
        XCTAssertNotNil(vm.closeupSnapshot, "The actual free-aim closeup consumer must participate")
        let raw = initial.prediction.cueRouteSections
        initial.presentation.discardDerivedStorage()
        let prefix = "A1a.vm." + UUID().uuidString
        countDerivedWork(prefix) {
            for _ in 0..<40 { vm.refreshShotAssistVisibility() }
        }
        XCTAssertEqual(PerformanceProfiler.callCount(for: prefix + ".routeSegment"), initial.prediction.cuePath.count - 1)
        XCTAssertEqual(PerformanceProfiler.callCount(for: prefix + ".boundarySort"), 1)
        XCTAssertEqual(PerformanceProfiler.callCount(for: prefix + ".impactSort"), 1)
        XCTAssertEqual(PerformanceProfiler.callCount(for: prefix + ".planarPoint"), raw.solid.count + raw.dashed.count)
        XCTAssertEqual(vm.closeupSnapshot?.cueSolidPath, raw.solid.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.z)) })
        XCTAssertEqual(vm.closeupSnapshot?.cueDashedPath, raw.dashed.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.z)) })
        assertSteadyPreviewOpacity(vm)
        try recordCloseupState("after-40-measured-repaints", workPrefix: prefix)

        vm.previewSolveDelayForTesting = 0.1
        let inputPrefix = prefix + ".input"
        countDerivedWork(inputPrefix) {
            for _ in 0..<12 {
                vm.nudgeFreeAim(byDegrees: 0.01)
                XCTAssertTrue(vm.livePreviewShot?.presentation === initial.presentation)
                XCTAssertFalse(vm.isFeasible)
                vm.play(); XCTAssertFalse(vm.isPlaying)
                assertSteadyPreviewOpacity(vm)
            }
        }
        XCTAssertEqual(PerformanceProfiler.callCount(for: inputPrefix + ".routeSegment"), 0)
        XCTAssertEqual(PerformanceProfiler.callCount(for: inputPrefix + ".impactSort"), 0)
        XCTAssertEqual(PerformanceProfiler.callCount(for: inputPrefix + ".planarPoint"), 0)
        try recordCloseupState("after-12-measured-inputs", workPrefix: inputPrefix)
        try await ready { !vm.isComputing && vm.solvedShot?.presentation !== initial.presentation }
        let replacement = try XCTUnwrap(vm.solvedShot)
        let preview = try XCTUnwrap(vm.livePreviewShot)
        XCTAssertTrue(replacement.presentation === preview.presentation, "One completion must serve both delivery branches")
        XCTAssertFalse(replacement.presentation === initial.presentation)
        XCTAssertEqual(vm.closeupSnapshot?.cueSolidPath, replacement.presentation.cueRoutePoints.solid)
        vm.setAimWheelDragging(false)
        try await ready { !vm.isComputing }
        XCTAssertEqual(vm.solvedShot?.shot.freeAim?.x, PositionPlayShotSolver.canvasDirection(fromScene: try XCTUnwrap(vm.freeAimDir)).x)
        #else
        XCTFail("A1a work counts require the production DEBUG profiler")
        #endif
    }

    func testCompletedMemoMemoryWarningClearAndLateDeliveryLifetimes() async throws {
        #if DEBUG && !CUE_SCRATCH_QUIET
        let vm = try await makeVM()
        defer { vm.suspendAuthoringActivity(); vm.clearTable() }
        var closeupStates: [[String: Any]] = []
        let preparationPrefix = "A1a.closeup.preparation." + UUID().uuidString
        // Read actual private gate state for this diagnostic; never mutate the gate
        // or use reflection to manufacture a production snapshot.
        @MainActor func recordCloseupState(_ phase: String, workPrefix: String? = nil) throws {
            func unwrapped(_ value: Any) -> Any? {
                let mirror = Mirror(reflecting: value)
                if mirror.displayStyle == .optional { return mirror.children.first.flatMap { unwrapped($0.value) } }
                return value
            }
            let storedGate = try XCTUnwrap(Mirror(reflecting: vm).children.first {
                $0.label?.contains("closeupGate") == true
            }, "The initialized production gate must be observable in this DEBUG test")
            let gate = try XCTUnwrap(unwrapped(storedGate.value) as? AimCloseupGate)
            func field(_ name: String) throws -> Any? {
                let stored = try XCTUnwrap(Mirror(reflecting: gate).children.first { $0.label == name },
                                           "Missing production gate diagnostic field \(name)")
                return unwrapped(stored.value)
            }
            let aiming = try XCTUnwrap(field("aiming") as? Bool)
            let drags = try XCTUnwrap(field("activeDrags") as? Set<AimCloseupGate.DragSource>)
            let pending = try field("pending") as? AimCloseupSnapshot
            let published = try field("published") as? AimCloseupSnapshot
            let pendingDirectionBits = pending?.shotDirection.map { [Double($0.x).bitPattern, Double($0.y).bitPattern] } ?? []
            let publishedDirectionBits = published?.shotDirection.map { [Double($0.x).bitPattern, Double($0.y).bitPattern] } ?? []
            var state: [String: Any] = [
                "phase": phase, "gateNear": gate.isNear, "gateAiming": aiming,
                "gateActiveDragCount": drags.count, "gatePendingPresent": pending != nil,
                "gatePublishedPresent": published != nil, "gatePendingEqualsPublished": pending == published,
                "gatePendingDirectionBits": pendingDirectionBits,
                "gatePublishedDirectionBits": publishedDirectionBits,
                "hostSnapshotPresent": vm.closeupSnapshot != nil,
                "hostNilWhileGatePublished": vm.closeupSnapshot == nil && published != nil,
                "hostSolidPoints": vm.closeupSnapshot?.cueSolidPath.count ?? 0,
                "hostDashedPoints": vm.closeupSnapshot?.cueDashedPath.count ?? 0,
                "showsShotAssists": vm.showsShotAssists, "trajectoryDetail": vm.scene.effectiveTrajectoryDetail.rawValue,
                "isPlaying": vm.isPlaying, "isBreakMode": vm.isBreakMode, "isSequenceMode": vm.isSequenceMode,
                "isFormationEditing": vm.isFormationEditing, "wheelDragging": vm.isAimWheelDragging,
                "cueHidden": vm.scene.cueBallNode?.isHidden ?? true, "aimMode": String(describing: vm.aimMode),
                "hasSolved": vm.solvedShot != nil, "isComputing": vm.isComputing,
                "hasFreeAimDirection": vm.freeAimDir != nil,
                "preparationPlanarCalls": PerformanceProfiler.callCount(for: preparationPrefix + ".planarPoint")
            ]
            if let workPrefix {
                state["measuredCounts"] = Dictionary(uniqueKeysWithValues:
                    ["routeSegment", "boundarySort", "impactSort", "planarPoint"].map {
                        ($0, PerformanceProfiler.callCount(for: workPrefix + "." + $0))
                    })
            }
            closeupStates.append(state)
        }
        defer {
            do {
                let data = try JSONSerialization.data(withJSONObject: closeupStates, options: [.prettyPrinted, .sortedKeys])
                let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
                attachment.name = "A1a-closeup-gate-memory-lifecycle"
                attachment.lifetime = .keepAlways; add(attachment)
            } catch { XCTFail("Could not retain actual closeup gate states: \(error)") }
        }
        try recordCloseupState("after-makeVM")
        vm.scene.tablePreferences = .init(ghostBallStyle: .default,
            values: [.trajectory: Double(TrajectoryDetail.full.rawValue), .separation: 0])
        vm.setAimWheelDragging(true)
        try recordCloseupState("after-wheel-begin")
        vm.refreshShotAssistVisibility()
        try recordCloseupState("after-initial-refresh")
        // A discrete solve can clear the host snapshot while the gate retains its
        // equal published value. A real direction change exercises the normal emit
        // path; wait for that input's new completed result before measuring reuse.
        let previousPresentationID = ObjectIdentifier(try XCTUnwrap(vm.solvedShot).presentation)
        countDerivedWork(preparationPrefix) { vm.nudgeFreeAim(byDegrees: 0.01) }
        try recordCloseupState("after-preparation-nudge")
        try await ready {
            guard !vm.isComputing, let solved = vm.solvedShot, let direction = vm.freeAimDir else { return false }
            let currentAim = PositionPlayShotSolver.canvasDirection(fromScene: direction)
            let solvedBoard = solved.before.onTable.mapValues { [$0.x.bitPattern, $0.y.bitPattern] }
            let currentBoard = vm.currentSnapshot().onTable.mapValues { [$0.x.bitPattern, $0.y.bitPattern] }
            return ObjectIdentifier(solved.presentation) != previousPresentationID
                && solved.shot.targetKey == "" && solved.shot.pocket == ""
                && solved.shot.velocity == vm.velocity && solved.shot.spinX == vm.spinX && solved.shot.spinY == vm.spinY
                && solved.shot.freeAim?.x == currentAim.x && solved.shot.freeAim?.y == currentAim.y
                && solvedBoard == currentBoard
                && solved.prediction.feasible && solved.prediction.hasFinalTableState
                && vm.livePreviewShot?.presentation === solved.presentation && vm.closeupSnapshot != nil
        }
        try recordCloseupState("prepared-new-current-result")
        XCTAssertNotNil(vm.closeupSnapshot, "The actual free-aim closeup consumer must participate")
        var solved = vm.solvedShot
        let rawRoute = try XCTUnwrap(solved).prediction.cueRouteSections
        weak var oldMemo = solved?.presentation
        let beforeBoard = vm.currentSnapshot().onTable
        let beforePurges = vm.entryTiming["derivedMemoryPurges", default: 0]
        NotificationCenter.default.post(name: UIApplication.didReceiveMemoryWarningNotification, object: nil)
        try await ready { vm.entryTiming["derivedMemoryPurges", default: 0] > beforePurges }
        XCTAssertTrue(vm.solvedShot?.presentation === solved?.presentation)
        try recordCloseupState("after-memory-purge-before-measured-repaints")
        let prefix = "A1a.purge." + UUID().uuidString
        countDerivedWork(prefix) { vm.refreshShotAssistVisibility(); vm.refreshShotAssistVisibility() }
        XCTAssertEqual(PerformanceProfiler.callCount(for: prefix + ".routeSegment"), try XCTUnwrap(solved).prediction.cuePath.count - 1)
        XCTAssertEqual(PerformanceProfiler.callCount(for: prefix + ".planarPoint"), rawRoute.solid.count + rawRoute.dashed.count)
        XCTAssertEqual(vm.currentSnapshot().onTable.mapValues { [$0.x.bitPattern, $0.y.bitPattern] },
                       beforeBoard.mapValues { [$0.x.bitPattern, $0.y.bitPattern] })
        XCTAssertEqual(vm.closeupSnapshot?.cueSolidPath, rawRoute.solid.map { CGPoint(x: CGFloat($0.x), y: CGFloat($0.z)) })
        try recordCloseupState("after-two-measured-repaints", workPrefix: prefix)
        vm.previewSolveDelayForTesting = 0.15
        vm.nudgeFreeAim(byDegrees: 0.1)
        try await Task.sleep(for: .milliseconds(50))
        vm.clearTable()
        solved = nil
        let deliveries = vm.entryTiming["livePreviewDeliveries", default: 0]
        try await Task.sleep(for: .milliseconds(350))
        XCTAssertNil(vm.solvedShot); XCTAssertNil(vm.livePreviewShot)
        XCTAssertNil(vm.closeupSnapshot); XCTAssertNil(oldMemo)
        XCTAssertEqual(vm.entryTiming["livePreviewDeliveries", default: 0], deliveries)
        XCTAssertFalse(vm.isPlaying)
        try recordCloseupState("after-clear-and-late-delivery-window")
        #else
        XCTFail("A1a work counts require the production DEBUG profiler")
        #endif
    }
}

extension PositionPlayFreeAimTests {
    func testFreeTableProjectionPreservesRulingsAndUnknownMessages() {
        for language in CueLanguage.allCases {
            for number in 1...15 {
                let raw = "按当前规则不能打 \(number) 号球"
                let expected = language.text(.freeIllegalBall).replacingOccurrences(of: "{number}", with: String(number))
                XCTAssertEqual(language.freeTableNotice(raw), expected)
            }
            for raw in ["按当前规则不能打 16 号球", "按当前规则不能打 01 号球", "自建标题 · 8", ""] {
                XCTAssertEqual(language.freeTableNotice(raw), raw)
            }
            let opening = "对局开始：玩家 A 先击球"
            XCTAssertEqual(language.dailyMessage(opening), language.text(.dailyRulePlayerAStarts))
            XCTAssertEqual(language.freeTableNotice(opening), language.text(.dailyRulePlayerAStarts))
            XCTAssertEqual(language.dailyMessage(opening + " · custom"), opening + " · custom")
            XCTAssertEqual(language.freeTableNotice("当前直进预测不可用，可调整方向或切换自由模式"), language.text(.multiNoPrediction))
            XCTAssertEqual(language.freeTableNotice("当前线路不可用，请重新选择目标球或袋口"), language.text(.freeNewTarget))
            XCTAssertEqual(language.freeTableNotice(CueStrikeAccess.unavailableMessage), language.text(.sceneBlocked))
            for angle in [0.0, 14.5, 30.0, 48.6, 61.0, 81.0] {
                let original = AngleSceneCalculator.thicknessName(cutAngle: angle)
                let compact = language.dynamicThickness(original, compact: true)
                if language == .simplified || original == "—" { XCTAssertEqual(compact, original) }
                else { XCTAssertFalse(compact.isEmpty) }
            }
        }
    }
}

#if DEBUG
extension GuidedTryoutControlTests {
    func testSequenceLanguagesKeepRecordedOrderAndLivePocket() throws {
        let formation = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c029").first)
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.isGuidedTryout = true
        defer { vm.exitSequenceMode(); vm.clearTable() }
        XCTAssertEqual(formation.stepCount, 6)
        vm.configureSequence(formation.steps)
        vm.enterSequenceMode()
        let original = vm.statusText
        XCTAssertEqual(vm.sequenceStatus(in: .english), "Shot 1 of 6 · Play the 8 ball · Low · Soft")
        XCTAssertEqual(vm.sequenceStatus(in: .traditional), "第 1/6 桿 · 打 8 號球 · 低桿 · 輕")
        XCTAssertEqual(vm.sequenceStatus(in: .simplified), original)
        XCTAssertEqual(vm.statusText, original)
        XCTAssertEqual(vm.sequenceStepIndex, 0)
        vm.enterTryoutFreeMode(aimMode: .pocket)
        XCTAssertEqual(vm.tryoutStatusText(orientation: .portrait, language: .english),
                       "Shot 1 of 6 · Pocketing · 8 ball → right side pocket")
        XCTAssertEqual(vm.tryoutStatusText(orientation: .landscape, language: .traditional),
                       "第 1/6 桿 · 進袋 · 8 號球 → 下中袋")
        XCTAssertEqual(vm.selectedTargetKey, "_8")
        XCTAssertEqual(vm.selectedPocketIndex, 5)
        vm.enterTryoutFreeMode(aimMode: .free)
        for index in 0..<6 {
            if index > 0 { vm.moveTryoutStep(by: 1) }
            XCTAssertEqual(vm.tryoutStatusText(orientation: .portrait, language: .english),
                           "Shot \(index + 1) of 6 · Free aim")
            XCTAssertEqual(vm.tryoutStatusText(orientation: .landscape, language: .simplified),
                           vm.tryoutStatusText(orientation: .landscape))
            XCTAssertEqual(vm.sequenceStepIndex, index)
            XCTAssertEqual(vm.velocity, formation.steps[index].shot.velocity)
        }
        XCTAssertFalse(vm.canGoToNextTryoutStep)
        vm.moveTryoutStep(by: -1)
        XCTAssertEqual(vm.tryoutStatusText(orientation: .portrait, language: .traditional), "第 5/6 桿 · 自由瞄準")
    }

    func testSequenceLanguagesKeepUnavailableStepPaused() {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.isGuidedTryout = true
        defer { vm.exitSequenceMode(); vm.clearTable() }
        let board = BoardSnapshot(onTable: ["_1": .init(x: 0.5, y: 0.25)])
        let shot = PlannedShot(targetKey: "_1", pocket: "topLeft", velocity: 1)
        vm.configureSequence([.init(before: board, shot: shot, after: board)])
        vm.enterSequenceMode()
        vm.toggleSequencePlayback()
        let raw = vm.statusText
        XCTAssertTrue(vm.sequenceStatus(in: .english).hasPrefix("Shot 1 of 1 · Play the 1 ball · Center · Very soft"))
        XCTAssertTrue(vm.sequenceStatus(in: .english).hasSuffix(CueLanguage.english.text(.sequenceCannotContinue)))
        XCTAssertTrue(vm.sequenceStatus(in: .traditional).hasSuffix(CueLanguage.traditional.text(.sequenceCannotContinue)))
        XCTAssertEqual(vm.statusText, raw)
        XCTAssertTrue(vm.isSequencePaused)
        XCTAssertFalse(vm.canContinueTryoutSequence)
        XCTAssertEqual(vm.sequenceStepIndex, 0)
        XCTAssertEqual(Set(vm.onTableKeys), Set(board.onTable.keys))
    }
}

extension BatchSelectiveRerecordingTests {
    func testSequenceLanguagesKeepLegacyArchiveBytesAndTitles() throws {
        var original = archive()
        original.name = "序列演示完成"
        original.steps[0].note = "自由球轨迹已就绪"
        original.steps[0].potted = [PositionPlayBall.cueKey]
        original.steps[1].after.onTable.removeValue(forKey: PositionPlayBall.cueKey)
        let saved = try bytes(original)
        let loaded = try JSONDecoder().decode(PositionPlaySequence.self, from: saved)
        XCTAssertNil(loaded.steps[0].shot.selectionContext)
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        vm.loadSequenceForSelectiveRerecording(loaded)
        XCTAssertTrue(vm.beginRerecording(at: 0))
        XCTAssertEqual(vm.authoringLandingHint(in: .simplified), vm.authoringLandingHint)
        XCTAssertTrue(try XCTUnwrap(vm.authoringLandingHint(in: .english)).contains("scratched on shot 1"))
        XCTAssertTrue(vm.beginRerecording(at: 1))
        XCTAssertTrue(try XCTUnwrap(vm.authoringLandingHint(in: .traditional)).contains("第 2 桿沒有記錄"))
        XCTAssertTrue(try XCTUnwrap(vm.authoringTemplateHint(in: .english)).hasPrefix("Shot 2 of 3"))
        XCTAssertEqual(vm.authoringTemplateHint(in: .simplified), vm.authoringTemplateHint)
        vm.resumeSequenceAppending()
        XCTAssertNil(vm.authoringLandingHint(in: .english))
        XCTAssertNil(vm.authoringTemplateHint(in: .traditional))
        XCTAssertEqual(vm.sequence.name, "序列演示完成")
        XCTAssertEqual(vm.sequence.steps[0].note, "自由球轨迹已就绪")
        XCTAssertEqual(try bytes(vm.sequence), saved)
    }
}
#endif

#if DEBUG
extension PositionPlayFreeAimTests {
    func testProjectionKeepsOriginalEditorNotifications() {
        let keys: [CueLanguage.Key] = [.sequenceModeFree, .sequenceModePocket, .sequenceSelectFirst,
                                       .sequenceNoLine, .sequenceNoPocket, .sequenceAimChanged, .sequenceNoRoute]
        for key in keys {
            let original = CueLanguage.simplified.text(key)
            for language in CueLanguage.allCases {
                XCTAssertEqual(language.freeTableNotice(original), language.text(key))
                let unknown = "我的走位 · " + original
                XCTAssertEqual(language.freeTableNotice(unknown), unknown)
            }
        }
    }
}
#endif
