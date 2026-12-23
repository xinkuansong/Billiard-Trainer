import XCTest
import SceneKit
import Metal
@testable import CuePhys

/// 问题集合 v5 · V6（G18）+ v8 · X3（K6–K8）验证：
/// - 随机性只保留球堆间距；去隐藏随机塞；默认力度 6 m/s
/// - K6：手动交付状态机 + seed 随机/跨局异局
/// - K7：`breakNow` 传入真实 spin（非恒 0）
/// - K8：瞄准线接 `AimLineGeometry`（接触红点 / 未接触到库边）截图落盘
final class BreakFlowRunnerV6Tests: XCTestCase {

    /// Retain the actual action closures to deterministically deliver obsolete work
    /// after cancellation, without depending on the renderer/main-thread race window.
    @MainActor
    func testCancelledStrokeCannotOverwriteNewRackAddress() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        let scene = vm.scene
        scene.setCameraMode(.perspective3D, animated: false)
        scene.hideAllBalls()
        let oldCue = SCNVector3(0.2, scene.surfaceY + AngleSceneCalculator.ballRadius, 0.25)
        scene.showBall(key: PositionPlayBall.cueKey, scenePosition: oldCue)
        var oldContacts = 0
        scene.runCueStroke(strikePosition: oldCue, aim: SCNVector3(0, 0, -1), velocity: 8) {
            oldContacts += 1
        }
        let stick = try XCTUnwrap(scene.cueStick)
        let obsoleteAction = try XCTUnwrap(stick.rootNode.action(forKey: "strokeAnim"))
        vm.beginDailyClearanceBreak(game: .nineBall, seed: 42, onOutcome: { _ in })
        defer { vm.cancelDailyAttempt() }
        let expectedPosition = stick.rootNode.simdPosition
        let expectedRotation = stick.rootNode.simdOrientation
        XCTAssertFalse(stick.rootNode.isHidden)
        XCTAssertNil(stick.rootNode.action(forKey: "strokeAnim"))

        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.cameraNode
        let lateDelivery = SCNNode()
        scene.rootNode.addChildNode(lateDelivery)
        lateDelivery.runAction(obsoleteAction, forKey: "lateDelivery", completionHandler: nil)
        var maxPositionError: Float = 0
        var maxRotationError: Float = 0
        var wasHidden = false
        for frame in 0...210 {
            let image = renderer.snapshot(atTime: 100 + Double(frame) / 60,
                with: CGSize(width: 640, height: 400), antialiasingMode: .none)
            await Task.yield()
            maxPositionError = max(maxPositionError, simd_distance(stick.rootNode.simdPosition, expectedPosition))
            maxRotationError = max(maxRotationError, 1 - abs(simd_dot(stick.rootNode.simdOrientation.vector, expectedRotation.vector)))
            wasHidden = wasHidden || stick.rootNode.isHidden
            if frame == 20 || frame == 210 {
                let attachment = XCTAttachment(image: image)
                attachment.name = "cancelled-stroke-new-rack-\(frame)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
        print("[Rerack stale stroke] positionError=\(maxPositionError) rotationError=\(maxRotationError) oldContacts=\(oldContacts) hidden=\(wasHidden)")
        XCTAssertLessThan(maxPositionError, 0.00001, "Cancelled frames must not restore the old strike origin")
        XCTAssertLessThan(maxRotationError, 0.00001, "Cancelled frames must not restore the old direction")
        XCTAssertEqual(oldContacts, 0, "Cancelled contact callbacks must not launch the old shot")
        XCTAssertFalse(wasHidden, "Cancelled fade callbacks must not hide the newly addressed cue")
    }

    @MainActor
    func testCancelledFadeCannotHideNewRack() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        let stick = try XCTUnwrap(vm.scene.cueStick)
        stick.show()
        stick.fadeOut(duration: 0.2)
        let obsoleteFade = try XCTUnwrap(stick.rootNode.action(forKey: "cueFade"))
        vm.beginDailyClearanceBreak(game: .nineBall, seed: 42, onOutcome: { _ in })
        let lateDelivery = SCNNode()
        vm.scene.rootNode.addChildNode(lateDelivery)
        lateDelivery.runAction(obsoleteFade, forKey: "lateFade")
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = vm.scene
        renderer.pointOfView = vm.scene.cameraNode
        for time in [0.0, 0.1, 0.3, 0.5] {
            _ = renderer.snapshot(atTime: time, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            XCTAssertFalse(stick.rootNode.isHidden)
            XCTAssertEqual(stick.fadeOpacity, 1)
        }
    }

    private func positions(_ game: RackGame, seed: UInt64) -> [SCNVector3] {
        RackLayout.make(game, seed: seed).balls.map { $0.position }
    }

    /// 两组球位的最大逐球逐轴偏差（X–Z 平面）。
    private func maxDelta(_ a: [SCNVector3], _ b: [SCNVector3]) -> Float {
        guard a.count == b.count else { return .greatestFiniteMagnitude }
        var m: Float = 0
        for (p, q) in zip(a, b) { m = max(m, max(abs(p.x - q.x), abs(p.z - q.z))) }
        return m
    }

    private func keepAimScreenshot(_ png:Data,name:String) throws {
        let attachment=XCTAttachment(data:png,uniformTypeIdentifier:"public.png")
        attachment.name=name;attachment.lifetime = .keepAlways;add(attachment)
        #if targetEnvironment(simulator)
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let dir=root.appendingPathComponent("build/x3-screenshots",isDirectory:true)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        try png.write(to:dir.appendingPathComponent(name))
        #endif
    }

    // MARK: - 球堆间距：唯一保留的随机源（seed 驱动、确定性）

    func test_sameSeed_identicalRackSpacing() {
        let a = positions(.chineseEightBall, seed: 42)
        let b = positions(.chineseEightBall, seed: 42)
        XCTAssertEqual(a.count, b.count)
        XCTAssertLessThan(maxDelta(a, b), 1e-6,
            "同 seed 球堆位置（含间距 jitter）应逐球完全一致（确定性 / WYSIWYG）")
    }

    func test_differentSeed_perturbsRackSpacing_boundedByJitterRadius() {
        let a = positions(.chineseEightBall, seed: 1)
        let b = positions(.chineseEightBall, seed: 2)
        let d = maxDelta(a, b)
        XCTAssertGreaterThan(d, 0, "异 seed 应扰动球堆间距（球位不同）——间距是唯一随机源")
        XCTAssertLessThanOrEqual(d, 2 * RackLayout.jitterRadius + 1e-6,
            "球位扰动幅度不得超过 jitterRadius 上界（不互穿护栏）")
    }

    // MARK: - 去随机塞：固定瞄准/力度/无塞 ⇒ 开球确定性

    func test_break_deterministic_noHiddenRandomSpin() {
        let rack = RackLayout.make(.chineseEightBall, seed: 7)
        let aim = BreakSimulator.aimAtApex(rack: rack, from: rack.cue)
        let a = BreakSimulator.breakShot(rack: rack, aimDirection: aim, power: 6.0)
        let b = BreakSimulator.breakShot(rack: rack, aimDirection: aim, power: 6.0)
        XCTAssertTrue(a.settled, "首次开球必须完整结束：\(a.termination)")
        XCTAssertTrue(b.settled, "重复开球必须完整结束：\(b.termination)")
        XCTAssertEqual(a.pocketed, b.pocketed, "同 rack/瞄准/力度 两次开球落袋集应一致（无随机塞）")
        XCTAssertEqual(a.board.onTable.count, b.board.onTable.count)
        for (k, p) in a.board.onTable {
            guard let q = b.board.onTable[k] else { XCTFail("球 \(k) 在第二次开球缺失"); continue }
            XCTAssertEqual(p.x, q.x, accuracy: 1e-4, "\(k) 终位 x 运行间不一致（疑有隐藏随机）")
            XCTAssertEqual(p.y, q.y, accuracy: 1e-4, "\(k) 终位 y 运行间不一致（疑有隐藏随机）")
        }
    }

    /// 瞄准方向可控：不同瞄准（如偏 6°）应产出不同散局（证明 aimDirection 真正参与开球）。
    func test_break_aimDirectionAffectsOutcome() {
        let rack = RackLayout.make(.chineseEightBall, seed: 7)
        let straight = BreakSimulator.aimAtApex(rack: rack, from: rack.cue)
        let skewed = AngleSceneCalculator.rotatedAim(straight, byDegrees: 6)
        let a = BreakSimulator.breakShot(rack: rack, aimDirection: straight, power: 6.0)
        let b = BreakSimulator.breakShot(rack: rack, aimDirection: skewed, power: 6.0)
        XCTAssertTrue(a.settled, "正向开球必须完整结束：\(a.termination)")
        XCTAssertTrue(b.settled, "偏向开球必须完整结束：\(b.termination)")
        var differs = a.pocketed != b.pocketed
        if !differs {
            for (k, p) in a.board.onTable {
                if let q = b.board.onTable[k],
                   abs(p.x - q.x) > 1e-3 || abs(p.y - q.y) > 1e-3 { differs = true; break }
            }
        }
        XCTAssertTrue(differs, "改变开球瞄准方向应改变散局（瞄准真正参与开球）")
    }

    // MARK: - 默认力度 10 m/s

    @MainActor
    func test_defaultBreakVelocity_isTen() {
        XCTAssertEqual(BreakFlowRunner.defaultBreakVelocity, 10.0, accuracy: 1e-9,
            "开球默认力度常量应为 10 m/s")
        let scene = AngleTrainingScene()
        let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall, seed: 1)
        XCTAssertNil(runner.actionRequiredMessage)
        XCTAssertEqual(runner.velocity, 10.0, accuracy: 1e-9,
            "runner 实例默认力度应为 10 m/s（参与开球速度）")
    }

    // MARK: - K6：手动交付状态机

    @MainActor
    func test_manualDeliver_settleStateMachine() {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall, seed: 11)
        XCTAssertFalse(runner.autoDeliverOnSettle,
                       "K6：默认手动交付（autoDeliverOnSettle == false）")
        runner.rackUp()
        XCTAssertEqual(runner.phase, .racked)
        XCTAssertFalse(runner.showsConfirm)

        var delivered: BoardSnapshot?
        runner.onSettled = { delivered = $0 }

        let board = BoardSnapshot(onTable: [
            PositionPlayBall.cueKey: CanvasPoint(x: 0.75, y: 0.25),
            "_1": CanvasPoint(x: 0.4, y: 0.2),
        ])
        runner.applySettledBoardForTesting(board)

        XCTAssertEqual(runner.phase, .settled, "手动交付：停稳进 .settled，不立刻 onSettled")
        XCTAssertTrue(runner.showsConfirm, "settled 时应显示「完成」")
        XCTAssertNil(delivered, "未点「完成」前不得交付宿主")

        runner.confirmSettled()
        XCTAssertNotNil(delivered, "点「完成」后应交付散局")
        XCTAssertEqual(delivered?.onTable.count, 2)
    }

    @MainActor
    func test_autoDeliver_callsOnSettledImmediately() {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall, seed: 12)
        runner.autoDeliverOnSettle = true
        var delivered = false
        runner.onSettled = { _ in delivered = true }
        runner.applySettledBoardForTesting(BoardSnapshot(onTable: [:]))
        XCTAssertTrue(delivered, "autoDeliverOnSettle=true 时应立即 onSettled")
        XCTAssertNotEqual(runner.phase, .settled, "自动交付不停留在 .settled")
        XCTAssertFalse(runner.showsConfirm)
    }

    // MARK: - K6：seed 随机性

    @MainActor
    func test_sameRunner_reRack_producesDifferentRack() {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall, seed: 1)
        runner.rackUp()
        let seedBefore = runner.seed
        let before = positions(.chineseEightBall, seed: seedBefore)
        runner.reRack()
        XCTAssertEqual(runner.seed, seedBefore &+ 1, "reRack 应 seed++")
        let after = positions(.chineseEightBall, seed: runner.seed)
        XCTAssertGreaterThan(maxDelta(before, after), 0,
                             "同 runner reRack 后球堆应异局（seed 驱动 jitter）")
        XCTAssertEqual(runner.phase, .racked)
        XCTAssertFalse(runner.showsConfirm)
    }

    @MainActor
    func test_newRunners_firstRackNotAlwaysIdentical() {
        let scene = AngleTrainingScene()
        scene.setupScene()
        var seeds = Set<UInt64>()
        var racks: [[SCNVector3]] = []
        for _ in 0..<8 {
            let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall)
            seeds.insert(runner.seed)
            racks.append(positions(.chineseEightBall, seed: runner.seed))
        }
        XCTAssertGreaterThan(seeds.count, 1,
                             "新 runner 初值 seed 不得恒为同一值（旧行为 seed≡1）")
        var anyDiff = false
        for i in 1..<racks.count {
            if maxDelta(racks[0], racks[i]) > 0 { anyDiff = true; break }
        }
        XCTAssertTrue(anyDiff, "新 runner 首局球堆不得恒同（跨 runner 异 seed）")
    }

    // MARK: - K7：spin 传入 breakNow

    @MainActor
    func test_breakNow_passesNonZeroSpin() {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall, seed: 3)
        runner.rackUp()
        runner.spinX = 0.35
        runner.spinY = -0.22
        runner.breakNow()
        XCTAssertNotNil(runner.lastBreakSpin, "breakNow 应记录传入 spin")
        XCTAssertEqual(runner.lastBreakSpin!.x, 0.35, accuracy: 1e-6,
                       "K7：breakNow 不得恒传 spinX=0")
        XCTAssertEqual(runner.lastBreakSpin!.y, -0.22, accuracy: 1e-6,
                       "K7：breakNow 不得恒传 spinY=0")
        // 取消异步回放，避免测试收尾时场景仍在跑。
        runner.cancel()
    }

    func test_breakSimulator_spinAffectsOutcome() {
        let rack = RackLayout.make(.chineseEightBall, seed: 7)
        let aim = BreakSimulator.aimAtApex(rack: rack, from: rack.cue)
        let a = BreakSimulator.breakShot(rack: rack, aimDirection: aim, power: 6.0,
                                         spinX: 0, spinY: 0)
        let b = BreakSimulator.breakShot(rack: rack, aimDirection: aim, power: 6.0,
                                         spinX: 0.4, spinY: -0.3)
        var differs = a.pocketed != b.pocketed
        if !differs {
            for (k, p) in a.board.onTable {
                if let q = b.board.onTable[k],
                   abs(p.x - q.x) > 1e-3 || abs(p.y - q.y) > 1e-3 { differs = true; break }
            }
        }
        XCTAssertTrue(differs, "BreakSimulator.breakShot 的 spin 参数应影响散局")
    }

    // MARK: - K8：瞄准线两态截图（接触红点 / 未接触到库边）

    @MainActor
    func test_k8_aimLine_touchAndMiss_screenshots() throws {
        guard let device = MTLCreateSystemDefaultDevice() else {
            throw XCTSkip("Metal unavailable — skip K8 aim-line screenshots")
        }
        let scene = AngleTrainingScene()
        scene.setupScene()
        let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall, seed: 21)
        runner.rackUp()

        // 默认锁顶球：垂距 ≈ 0 < R ⇒ 接触态（线停球面 + 红点）。
        let touchPNG = try snapshotPNG(scene: scene, device: device)
        try keepAimScreenshot(touchPNG,name:"x3-k8-aim-touch-reddot.png")

        // 大幅偏转瞄准 ⇒ 垂距 ≥ R ⇒ 未接触，线延伸库边、无红点。
        runner.nudgeAim(byDegrees: 28)
        let missPNG = try snapshotPNG(scene: scene, device: device)
        try keepAimScreenshot(missPNG,name:"x3-k8-aim-miss-to-rail.png")

        // 数值不变量：锁顶球应 touches；大偏转应 miss（与草稿一致）。
        let rack = RackLayout.make(.chineseEightBall, seed: 21)
        let cue = rack.cue
        let apex = rack.balls.max { $0.position.x < $1.position.x }!.position
        let aimTouch = BreakSimulator.aimAtApex(rack: rack, from: cue)
        let railTouch = AngleSceneCalculator.rayToInnerRail(from: cue, dir: aimTouch)
        let resTouch = AimLineGeometry.resolve(
            cue: CGPoint(x: CGFloat(cue.x), y: CGFloat(cue.z)),
            dir: CGPoint(x: CGFloat(aimTouch.x), y: CGFloat(aimTouch.z)),
            target: CGPoint(x: CGFloat(apex.x), y: CGFloat(apex.z)),
            ballRadius: CGFloat(AngleSceneCalculator.ballRadius),
            railEnd: CGPoint(x: CGFloat(railTouch.x), y: CGFloat(railTouch.z)))
        XCTAssertTrue(resTouch.touchesBall, "锁顶球瞄准应接触顶球（红点态）")
        XCTAssertNotNil(resTouch.contactPoint)

        let aimMiss = AngleSceneCalculator.rotatedAim(aimTouch, byDegrees: 28)
        let railMiss = AngleSceneCalculator.rayToInnerRail(from: cue, dir: aimMiss)
        let resMiss = AimLineGeometry.resolve(
            cue: CGPoint(x: CGFloat(cue.x), y: CGFloat(cue.z)),
            dir: CGPoint(x: CGFloat(aimMiss.x), y: CGFloat(aimMiss.z)),
            target: CGPoint(x: CGFloat(apex.x), y: CGFloat(apex.z)),
            ballRadius: CGFloat(AngleSceneCalculator.ballRadius),
            railEnd: CGPoint(x: CGFloat(railMiss.x), y: CGFloat(railMiss.z)))
        XCTAssertFalse(resMiss.touchesBall, "偏转 28° 应未接触顶球（延伸库边态）")
        XCTAssertEqual(resMiss.lineEnd.x, CGFloat(railMiss.x), accuracy: 1e-5)
        XCTAssertEqual(resMiss.lineEnd.y, CGFloat(railMiss.z), accuracy: 1e-5)
    }

    @MainActor
    private func snapshotPNG(scene: AngleTrainingScene, device: MTLDevice) throws -> Data {
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.cameraNode
        renderer.autoenablesDefaultLighting = false
        let img = renderer.snapshot(atTime: 0, with: CGSize(width: 900, height: 600),
                                    antialiasingMode: .multisampling4X)
        guard let png = img.pngData() else {
            struct E: Error {}
            throw E()
        }
        return png
    }
}

/// Observe the same SceneKit nodes on either side of the production host callback.
@MainActor
private func checkSettledBalls(_ scene: AngleTrainingScene, across delivery: () -> Void) {
    let before = scene.visibleBalls().mapValues(BallRestState.init(node:))
    XCTAssertFalse(before.isEmpty)
    delivery()
    let after = scene.visibleBalls()
    XCTAssertEqual(Set(after.keys), Set(before.keys))
    for (key, rest) in before {
        guard let node = after[key] else { continue }
        XCTAssertEqual(node.position.x, rest.position.x, accuracy: 1e-6, key)
        XCTAssertEqual(node.position.y, rest.position.y, accuracy: 1e-6, key)
        XCTAssertEqual(node.position.z, rest.position.z, accuracy: 1e-6, key)
        // q and -q describe the same rotation.
        XCTAssertEqual(abs(simd_dot(node.simdOrientation.vector, rest.orientation.vector)),
                       1, accuracy: 1e-6, key)
    }
}

@MainActor
final class FreePlayPerspectiveBreakTests: XCTestCase {
    func testEveryBreakHostKeepsSettledBallPoses() throws {
        func deliver(_ scene: AngleTrainingScene, _ runner: BreakFlowRunner?) throws {
            let runner = try XCTUnwrap(runner)
            let host = try XCTUnwrap(runner.onSettled)
            var didDeliver = false
            runner.onSettled = { board in
                checkSettledBalls(scene) { host(board) }
                didDeliver = true
            }
            // Give every survivor a recognisable orientation, including the cue ball.
            var points: [String: CanvasPoint] = [:]
            for (index, key) in scene.visibleBalls().keys.sorted().enumerated() where key != "_1" {
                let node = try XCTUnwrap(scene.allBallNodes[key])
                node.simdOrientation = simd_quatf(angle: Float(index + 1) * 0.3,
                                                   axis: simd_normalize(SIMD3<Float>(1, 2, 3)))
                let point = AngleSceneCalculator.sceneToNormalized(position: node.position)
                points[key] = CanvasPoint(x: Double(point.x), y: Double(point.y))
            }
            runner.applySettledBoardForTesting(BoardSnapshot(onTable: points), pocketedKeys: ["_1"])
            if !runner.autoDeliverOnSettle { runner.confirmSettled() }
            XCTAssertTrue(didDeliver)
            XCTAssertEqual(Set(scene.visibleBalls().keys), Set(points.keys))
        }

        let composer = PositionPlayViewModel()
        composer.setupScene()
        composer.startBreakFlow(game: .chineseEightBall, manualDeliver: false)
        try deliver(composer.scene, composer.breakRunner)
        composer.startBreakFlow(game: .nineBall, manualDeliver: true)
        try deliver(composer.scene, composer.breakRunner)

        let daily = PositionPlayViewModel()
        daily.setupScene()
        daily.beginDailyClearanceBreak(game: .nineBall, seed: 42) { _ in }
        try deliver(daily.scene, daily.breakRunner)

        let solver = SiluTrainerViewModel()
        solver.setupScene()
        solver.startBreakFlow(game: .zhuifen(balls: 5))
        try deliver(solver.scene, solver.breakRunner)

        let planner = PlanThreeViewModel()
        planner.setupScene()
        planner.startBreakFlow(game: .zhuifen(balls: 6))
        try deliver(planner.scene, planner.breakRunner)
    }

    func testUnifiedHostsDeliverOnNaturalSettleWithoutConfirmation() throws {
        let board = BoardSnapshot(onTable: [PositionPlayBall.cueKey: CanvasPoint(x: 0.4, y: 0.2), "_9": CanvasPoint(x: 0.7, y: 0.2)])
        let composer = PositionPlayViewModel()
        composer.setupScene()
        composer.startBreakFlow(game: .nineBall, manualDeliver: false, seed: 61)
        let composerRunner = try XCTUnwrap(composer.breakRunner)
        XCTAssertTrue(composerRunner.autoDeliverOnSettle)
        composerRunner.applySettledBoardForTesting(board)
        XCTAssertFalse(composer.isBreakMode)
        XCTAssertEqual(Set(composer.onTableKeys), Set(board.onTable.keys))

        let planning = PlanThreeViewModel()
        planning.setupScene()
        planning.startBreakFlow(game: .nineBall)
        let planningRunner = try XCTUnwrap(planning.breakRunner)
        XCTAssertTrue(planningRunner.autoDeliverOnSettle)
        planningRunner.applySettledBoardForTesting(board)
        XCTAssertFalse(planning.isBreakMode)
        XCTAssertEqual(Set(planning.onTableKeys), Set(board.onTable.keys))
    }

    func testAllRacksKeepBreakIntentWhenChangingViewsAndCancel() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        func positions() -> [String: [Float]] {
            vm.scene.allBallNodes.filter { !$0.value.isHidden }
                .mapValues { [$0.position.x, $0.position.y, $0.position.z] }
        }
        let original = positions()
        for option in BreakFlowRunner.gameOptions {
            vm.startBreakFlow(game: option.game, seed: 42)
            let runner = try XCTUnwrap(vm.breakRunner)
            runner.velocity = 7
            runner.spinX = 0.1
            runner.spinY = -0.2
            runner.nudgeAim(byDegrees: 3)
            let direction = try XCTUnwrap(runner.aimDir)
            let before = positions()
            let cue = try XCTUnwrap(vm.scene.cueBallNode)
            ShotPlayCamera.setMode(.perspective3D, on: vm)
            let rig = try XCTUnwrap(vm.scene.cameraRig)
            XCTAssertEqual(rig.currentPivot.x, cue.position.x, accuracy: 0.00001)
            XCTAssertEqual(rig.currentPivot.z, cue.position.z, accuracy: 0.00001)
            XCTAssertEqual(rig.currentYaw, atan2(-direction.z, -direction.x), accuracy: 0.00001)
            rig.handleHorizontalSwipe(delta: 70)
            rig.handleVerticalSwipe(delta: 30)
            rig.update(deltaTime: 1)
            ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
            XCTAssertEqual(positions(), before)
            XCTAssertEqual(runner.seed, 42)
            XCTAssertEqual(runner.phase, .racked)
            XCTAssertEqual(runner.aimDir?.x, direction.x)
            XCTAssertEqual(runner.aimDir?.z, direction.z)
            XCTAssertEqual(runner.velocity, 7)
            XCTAssertEqual(runner.spinX, 0.1)
            XCTAssertEqual(runner.spinY, -0.2)
            vm.cancelBreakFlow()
            XCTAssertNil(vm.breakRunner)
            XCTAssertEqual(positions(), original)
        }
    }

    func testSettledViewSwitchDoesNotConfirmOrRerack() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        vm.startBreakFlow(game: .nineBall, seed: 61)
        let runner = try XCTUnwrap(vm.breakRunner)
        let board = BoardSnapshot(onTable: [PositionPlayBall.cueKey: CanvasPoint(x: 0.4, y: 0.2), "_9": CanvasPoint(x: 0.7, y: 0.2)])
        runner.applySettledBoardForTesting(board)
        ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertFalse(ShotPlayCamera.canFocus(on: vm))
        ShotPlayCamera.setMode(.topDown2DRotated, on: vm)
        XCTAssertTrue(vm.isBreakMode)
        XCTAssertEqual(runner.phase, .settled)
        XCTAssertEqual(runner.seed, 61)
        runner.confirmSettled()
        XCTAssertFalse(vm.isBreakMode)
        XCTAssertEqual(Set(vm.onTableKeys), Set(board.onTable.keys))
    }
}


extension BreakFlowRunnerV6Tests {
    @MainActor
    func testRestartWhileCueMovesKeepsNewBreakAddress() async throws {
        try await verifyRestartWhileMoving(previousWasBreak: false)
    }

    @MainActor
    func testRestartDuringBreakKeepsNewBreakAddress() async throws {
        try await verifyRestartWhileMoving(previousWasBreak: true)
    }

    @MainActor
    func testImmediateMovingRestartWithLiveRendererKeepsBreakAddress() async throws {
        try await verifyRestartWhileMoving(previousWasBreak: false, liveRendering: true)
        try await verifyRestartWhileMoving(previousWasBreak: true, liveRendering: true)
    }

    @MainActor
    private func verifyRestartWhileMoving(previousWasBreak: Bool, liveRendering: Bool = false) async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        defer { vm.cancelDailyAttempt() }
        vm.clearTable()
        vm.placeFromPalette(PositionPlayBall.cueKey,
            atWorld: SCNVector3(0, vm.scene.surfaceY + BallPhysics.radius, 0))
        vm.aimMode = .free
        vm.handleTableTap(world: SCNVector3(0, vm.scene.surfaceY, 0.5))
        vm.velocity = 3
        let readyDeadline = Date().addingTimeInterval(15)
        while (vm.solvedShot == nil || vm.isComputing), Date() < readyDeadline {
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertNotNil(vm.solvedShot)
        if previousWasBreak {
            vm.beginDailyClearanceBreak(game: .chineseEightBall, seed: 7, onOutcome: { _ in })
            vm.breakRunner?.nudgeAim(byDegrees: 12)
            vm.breakRunner?.breakNow()
        } else {
            vm.play()
            XCTAssertTrue(vm.isPlaying)
        }
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = vm.scene
        renderer.pointOfView = vm.scene.cameraNode
        let liveView = SCNView(frame: CGRect(x: 0, y: 0, width: 640, height: 360))
        if liveRendering {
            let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows).first(where: \.isKeyWindow))
            liveView.scene = vm.scene
            liveView.pointOfView = vm.scene.cameraNode
            liveView.isPlaying = true
            liveView.rendersContinuously = true
            window.addSubview(liveView)
        }
        defer { liveView.isPlaying = false; liveView.removeFromSuperview(); liveView.scene = nil }
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let initial = cue.simdPosition
        func frame() {
            guard !liveRendering else { return }
            _ = renderer.snapshot(atTime: CACurrentMediaTime(), with: CGSize(width: 64, height: 64),
                antialiasingMode: .none)
        }
        let movingDeadline = Date().addingTimeInterval(8)
        while simd_distance(cue.simdPosition, initial) < 0.05, Date() < movingDeadline {
            frame()
            try await Task.sleep(for: .milliseconds(16))
        }
        XCTAssertGreaterThan(simd_distance(cue.simdPosition, initial), 0.05)
        XCTAssertTrue(vm.isPlaying || vm.breakRunner?.phase == .breaking,
            "Restart must interrupt a still-moving shot")
        vm.beginDailyClearanceBreak(game: .nineBall, seed: 42, onOutcome: { _ in })
        let runner = try XCTUnwrap(vm.breakRunner)
        let stick = try XCTUnwrap(vm.scene.cueStick).rootNode
        let expectedCue = cue.simdPosition
        let expectedPivot = stick.simdPosition
        let expectedAngles = stick.simdEulerAngles
        // Allow queued callbacks and presentation updates from the old shot to drain.
        for _ in 0..<(liveRendering ? 150 : 30) {
            frame()
            try await Task.sleep(for: .milliseconds(16))
            XCTAssertEqual(cue.simdPosition, expectedCue)
            XCTAssertEqual(stick.simdPosition, expectedPivot)
            XCTAssertEqual(stick.simdEulerAngles, expectedAngles)
            XCTAssertFalse(stick.isHidden)
        }
        runner.breakNow()
        let breakDeadline = Date().addingTimeInterval(20)
        while runner.phase == .computing, Date() < breakDeadline {
            frame()
            try await Task.sleep(for: .milliseconds(16))
            XCTAssertEqual(cue.simdPosition, expectedCue)
            XCTAssertEqual(stick.simdPosition, expectedPivot)
            XCTAssertEqual(stick.simdEulerAngles, expectedAngles)
        }
        XCTAssertEqual(runner.phase, .breaking)
        XCTAssertEqual(stick.simdPosition, expectedPivot)
        XCTAssertEqual(stick.simdEulerAngles, expectedAngles)
    }

    @MainActor
    func testIncompleteBreakKeepsRackAndCannotBeConfirmed() {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let runner = BreakFlowRunner(scene: scene, game: .nineBall, seed: 7)
        runner.rackUp()
        let before = scene.allBallNodes.mapValues { $0.position }
        let aim = runner.aimDir
        runner.spinX = 0.2
        runner.spinY = -0.3
        runner.velocity = 4
        var delivered = false
        runner.onSettled = { _ in delivered = true }
        let rack = RackLayout.make(.nineBall, seed: 7)
        // Even an unfinished very slow shot is not a final table state.
        let partial = BreakSimulator.breakShot(rack: rack, power: 0.1, maxTime: 0)
        XCTAssertEqual(partial.termination, .timeLimit)
        XCTAssertFalse(partial.settled)
        XCTAssertFalse(runner.acceptCompletedSimulation(partial))
        XCTAssertEqual(scene.cueStick?.rootNode.isHidden, false, "Failed computation restores the address")
        XCTAssertEqual(runner.simulationFailure, .timeLimit)
        XCTAssertEqual(runner.phase, .racked)
        XCTAssertFalse(runner.showsConfirm)
        runner.confirmSettled()
        XCTAssertFalse(delivered)
        XCTAssertEqual(runner.spinX, 0.2)
        XCTAssertEqual(runner.spinY, -0.3)
        XCTAssertEqual(runner.velocity, 4)
        XCTAssertEqual(runner.aimDir?.x, aim?.x)
        XCTAssertEqual(runner.aimDir?.z, aim?.z)
        for (key, position) in before {
            XCTAssertEqual(scene.allBallNodes[key]?.position.x, position.x)
            XCTAssertEqual(scene.allBallNodes[key]?.position.z, position.z)
        }
        XCTAssertTrue(runner.statusText.contains("未完成"))
        XCTAssertEqual(runner.actionRequiredMessage, runner.statusText)
        XCTAssertEqual(runner.statusText(isPerspective: true), runner.statusText)
        XCTAssertEqual(runner.statusText(isPerspective: false), runner.statusText)
        let complete = BreakSimulator.breakShot(rack: rack, power: 4)
        XCTAssertEqual(complete.termination, .settled)
        XCTAssertTrue(runner.acceptCompletedSimulation(complete))
        XCTAssertNil(runner.simulationFailure)
        XCTAssertFalse(runner.acceptCompletedSimulation(partial))
        runner.reRack()
        XCTAssertNil(runner.simulationFailure)
    }

    func testNineBallPageSeedCompletesAtDefaultPower() throws {
        // Captured from the real SE/AX5 page failure; preserve the actual seed,
        // direction and power instead of replacing the rack with an easier one.
        let rack = RackLayout.make(.nineBall, seed: 17829163102452725902)
        let result = BreakSimulator.breakShot(rack: rack,
            cuePosition: SCNVector3(0.635, 0.828575, 0),
            aimDirection: SCNVector3(-1, 0, 3.304183e-05), power: 8,
            spinX: 0, spinY: 0, simulationModel: .spatialPockets)   // spatial handoff budget test (W17-A)
        print("[W09 captured nine-ball] termination=\(result.termination) duration=\(result.recorder.duration)")
        XCTAssertTrue(result.settled, "Actual default-power page rack must complete: \(result.termination)")
        let asset = try PocketGeometryAsset.load()
        let entries = result.recorder.localHandoffs.filter { $0.kind == .entered }
        XCTAssertFalse(entries.isEmpty)
        for entry in entries {
            let minimumGap = asset.tablePatches.map { patch -> Double in
                let delta = entry.state.position - patch.triangle.closestPoint(to: entry.state.position)
                return sqrt(delta.x*delta.x + delta.y*delta.y + delta.z*delta.z) - Double(BallPhysics.radius)
            }.min()!
            XCTAssertGreaterThanOrEqual(minimumGap, -4e-6,
                "Handoff must fit the existing 4 × 1µm spatial correction budget: \(entry.ballName) at \(entry.state.time)")
        }
        print("[W09 entry clearance] checked=\(entries.count)")
    }

    func testFifteenBallPageSeedCompletesAtDefaultPower() {
        let rack = RackLayout.make(.chineseEightBall, seed: 4712397786635757473)
        let result = BreakSimulator.breakShot(rack: rack,
            cuePosition: SCNVector3(0.635, 0.828575, 0),
            aimDirection: SCNVector3(-1, 0, 3.777294e-05), power: 8,
            spinX: 0, spinY: 0)
        XCTAssertTrue(result.settled, "Previously completed page rack must stay resolved: \(result.termination)")
    }

    func testBreakUsesExplicitLocalModelAndPropagatesFailure() {
        let rack = RackLayout.make(.nineBall, seed: 7)
        let failed = BreakSimulator.breakShot(rack: rack, power: 4,
            simulationModel: .localPockets(material: .tablePhysics(clothRestitution: .nan)))
        guard case .failed = failed.termination else {
            return XCTFail("Invalid local material must fail without planar fallback: \(failed.termination)")
        }
        XCTAssertFalse(failed.settled)
    }
}

extension BreakFlowRunnerV6Tests {
    /// Exact input from the SE UI timeout; measure optimized builds separately
    /// from Debug and never equate simulator wall time with device performance.
    func testRecordedSlowFifteenBallBreakCompletes() {
        let rack = RackLayout.make(.chineseEightBall,
            seed: 844924979980821639, surfaceY: 0.8)
        let start = CFAbsoluteTimeGetCurrent()
        let result = BreakSimulator.breakShot(rack: rack,
            cuePosition: SCNVector3(0.635, 0.828575, 0),
            aimDirection: SCNVector3(-1, 0, -1.4691563e-05),
            power: 6, spinX: 0, spinY: 0, simulationModel: .spatialPockets)
        // W17-A: this run opts into the spatial solver for its collection tails; the default
        // planar break's net tails are covered by `testRecordedBreakDefaultPathAttachesNetTails`.
        print("[W09 recorded break] elapsed=\(CFAbsoluteTimeGetCurrent() - start)s termination=\(result.termination) duration=\(result.recorder.duration)")
        XCTAssertEqual(result.termination, .settled)
        XCTAssertEqual(result.board.onTable.count + result.pocketed.count, 16)
        for key in result.pocketed {
            XCTAssertNotNil(result.recorder.collectionTailsByBallName[key])
        }
    }

    /// W17-D: on the default (planar) model every potted ball gets a deterministic net tail
    /// once a playback is built; each rail holds `slots.count` balls, older ones are evicted FIFO.
    func testRecordedBreakDefaultPathAttachesNetTails() throws {
        let rack = RackLayout.make(.chineseEightBall,
            seed: 844924979980821639, surfaceY: 0.8)
        let result = BreakSimulator.breakShot(rack: rack,
            cuePosition: SCNVector3(0.635, 0.828575, 0),
            aimDirection: SCNVector3(-1, 0, -1.4691563e-05),
            power: 6, spinX: 0, spinY: 0)
        XCTAssertEqual(result.termination, .settled)
        XCTAssertTrue(result.recorder.confirmedCaptures.isEmpty, "default path must not run bag physics")
        XCTAssertEqual(Set(result.pocketed), Set(result.recorder.pocketEntries.map(\.ball.name)))
        XCTAssertTrue(result.recorder.collectionTailsByBallName.isEmpty, "tails are presentation, attached by playback")
        let playback = TrajectoryPlayback(recorder: result.recorder, surfaceY: 0.828575)
        for key in result.pocketed {
            let tail = try XCTUnwrap(result.recorder.collectionTailsByBallName[key], key)
            XCTAssertNotNil(tail.samples)
            XCTAssertEqual(tail.end.velocity, .zero)
            XCTAssertNotNil(playback.collectionOpacity(ballName: key, time: 0))
        }
        // No pocket keeps more visible balls than its capacity.
        var visibleByPocket: [String: Int] = [:]
        for entry in result.recorder.pocketEntries where result.recorder.collectionTailsByBallName[entry.ball.name]?.fadeStart == nil {
            visibleByPocket[entry.pocketID, default: 0] += 1
        }
        let geometry = TableGeometry.chineseEightBallCuePhys(surfaceY: 0.8)
        for (pocketID, count) in visibleByPocket {
            let pocket = try XCTUnwrap(geometry.pockets.first { $0.id == pocketID }, pocketID)
            let capacity = PocketNetPresentation.NetPocket(pocket: pocket, surfaceY: 0.8).slots(ballRadius: Double(BallPhysics.radius)).count
            XCTAssertLessThanOrEqual(count, capacity, pocketID)
        }
        print("[W17-D recorded break] pocketed=\(result.pocketed) visibleByPocket=\(visibleByPocket)")
    }

    func testNineBallBreakCompletesWithLocalPockets() {
        let rack = RackLayout.make(.nineBall, seed: 7)
        let start = CFAbsoluteTimeGetCurrent()
        let result = BreakSimulator.breakShot(rack: rack, power: 6,
            simulationModel: .localPockets(material: .tablePhysics(clothRestitution: 0.3)))
        print("[W07 nine-ball local break] elapsed=\(CFAbsoluteTimeGetCurrent()-start)s termination=\(result.termination) pocketed=\(result.pocketed)")
        XCTAssertEqual(result.termination, .settled)
        XCTAssertEqual(result.board.onTable.count + result.pocketed.count, 10)
        for key in result.pocketed {
            XCTAssertNotNil(result.recorder.collectionTailsByBallName[key])
        }
    }
}

extension BreakFlowRunnerV6Tests {
    @MainActor
    func testBreakKeepsCueVisibleFromComputingIntoStroke() async throws {
        let scene = AngleTrainingScene()
        scene.setupScene()
        let runner = BreakFlowRunner(scene: scene, game: .nineBall, seed: 42)
        defer { runner.cancel() }
        runner.rackUp()
        scene.setCameraMode(.perspective3D, animated: false)
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.cameraNode
        func capture(_ name: String) {
            SCNTransaction.flush()
            let image = renderer.snapshot(atTime: CACurrentMediaTime(),
                with: CGSize(width: 1000, height: 700), antialiasingMode: .multisampling4X)
            let attachment = XCTAttachment(image: image)
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        let cue = try XCTUnwrap(scene.cueStick).rootNode
        XCTAssertFalse(cue.isHidden)
        capture("break-before")
        let before = cue.simdTransform
        runner.breakNow()
        XCTAssertEqual(runner.phase, .computing)
        XCTAssertFalse(cue.isHidden, "Computing must preserve the visible address")
        XCTAssertEqual(cue.simdTransform, before)
        capture("break-computing")
        let deadline = Date().addingTimeInterval(30)
        while runner.phase == .computing, Date() < deadline {
            XCTAssertFalse(cue.isHidden)
            try await Task.sleep(for: .milliseconds(20))
        }
        XCTAssertEqual(runner.phase, .breaking)
        XCTAssertFalse(cue.isHidden)
        XCTAssertNotNil(cue.action(forKey: "strokeAnim"), "The same cue must enter the stroke")
        capture("break-stroke-start")
    }

    @MainActor
    func testRealBreakHandsBackControlWhenCompressedSpinFinishes() async throws {
        let seed: UInt64 = 1972274182705165791
        let vm = PositionPlayViewModel()
        vm.setupScene()
        var delivery: BreakOutcome?
        vm.startBreakFlow(game: .chineseEightBall, manualDeliver: false, seed: seed) { delivery = $0 }
        let runner = try XCTUnwrap(vm.breakRunner)
        let host = try XCTUnwrap(runner.onSettled)
        runner.onSettled = { board in
            checkSettledBalls(vm.scene) { host(board) }
        }
        runner.velocity = 10
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = vm.scene
        renderer.pointOfView = vm.scene.cameraNode
        let rack = RackLayout.make(.chineseEightBall, seed: seed, surfaceY: vm.scene.surfaceY)
        let expected = BreakSimulator.breakShot(rack: rack, power: 10)
        let tail = try XCTUnwrap(TrajectoryPlayback(recorder: expected.recorder,
                                                    surfaceY: expected.surfaceY).finalBreakSpinTail())
        runner.breakNow()
        var playbackStart: Double?
        let origin = CACurrentMediaTime()
        var elapsed = 0.0
        while delivery == nil && CACurrentMediaTime() - origin < 35 {
            let now = CACurrentMediaTime()
            _ = renderer.snapshot(atTime: now, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            if playbackStart == nil && runner.statusText == "开球中…" { playbackStart = now }
            if let playbackStart { elapsed = now - playbackStart }
            try await Task.sleep(for: .milliseconds(16))
        }
        XCTAssertNotNil(playbackStart)
        let outcome = try XCTUnwrap(delivery)
        XCTAssertNil(vm.breakRunner)
        XCTAssertEqual(outcome.pocketedKeys, expected.pocketed)
        XCTAssertEqual(Set(outcome.board.onTable.keys), Set(expected.board.onTable.keys))
        for (name, position) in expected.board.onTable {
            let delivered = try XCTUnwrap(outcome.board.onTable[name])
            XCTAssertEqual(delivered.x, position.x, accuracy: 0.00001)
            XCTAssertEqual(delivered.y, position.y, accuracy: 0.00001)
        }
        XCTAssertEqual(elapsed, Double(tail.displayEnd), accuracy: 0.75, "Renderer handoff uses the displayed end")
        print("Break spin handoff: displayed=\(elapsed)s expected=\(tail.displayEnd)s natural=\(tail.end)s")
    }

    @MainActor
    func testRealBreakKeepsRailsThroughDeliveryAndCancelledRerack() async throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        // Require a real object-ball pot even if physics revisions change a particular rack.
        func pocketingRack() -> (UInt64, BreakResult)? {
            let seeds: [UInt64] = [1180286254055038828, 52, 1221, 66] + (1...32).map { UInt64($0) }
            for seed in seeds {
                let rack = RackLayout.make(.chineseEightBall, seed: seed, surfaceY: vm.scene.surfaceY)
                let result = BreakSimulator.breakShot(rack: rack, power: 10)
                if result.settled, !result.cueScratched, !result.eightOnBreak, !result.pocketed.isEmpty {
                    return (seed, result)
                }
            }
            return nil
        }
        let (seed, expected) = try XCTUnwrap(pocketingRack(), "No completed break with an object-ball pot")
        print("Break palette seed \(seed), pocketed \(expected.pocketed)")
        XCTAssertFalse(expected.pocketed.isEmpty)
        vm.startBreakFlow(game: .chineseEightBall, seed: seed)
        let runner = try XCTUnwrap(vm.breakRunner)
        runner.velocity = 10
        let renderer = SCNRenderer(device: MTLCreateSystemDefaultDevice(), options: nil)
        renderer.scene = vm.scene
        renderer.pointOfView = vm.scene.cameraNode
        runner.breakNow()
        let deadline = Date().addingTimeInterval(45)
        while runner.phase != .settled && Date() < deadline {
            _ = renderer.snapshot(atTime: CACurrentMediaTime(), with: CGSize(width: 64, height: 64),
                                  antialiasingMode: .none)
            try await Task.sleep(for: .milliseconds(50))
        }
        XCTAssertEqual(runner.phase, .settled)
        let rails = vm.scene.railInventory.snapshot()
        XCTAssertEqual(Set(rails.balls.map(\.key)), Set(expected.pocketed))
        XCTAssertEqual(Set(vm.onTableKeys), Set(vm.scene.visibleBalls().keys))
        for ball in rails.balls {
            XCTAssertFalse(vm.onTableKeys.contains(ball.key))
            XCTAssertTrue(try XCTUnwrap(vm.scene.allBallNodes[ball.key]).isHidden)
        }
        checkSettledBalls(vm.scene) { runner.confirmSettled() }
        XCTAssertNil(vm.breakRunner)
        XCTAssertEqual(vm.scene.railInventory.snapshot(), rails, "Delivery is the same game")
        let board = vm.currentSnapshot()
        vm.startBreakFlow(game: .nineBall, seed: 7)
        XCTAssertEqual(Set(vm.onTableKeys), Set(DailyClearanceGame.nineBall.paletteKeys))
        XCTAssertTrue(vm.scene.railInventory.snapshot().balls.isEmpty, "A new rack clears every chain")
        vm.breakRunner?.reRack()
        XCTAssertTrue(vm.scene.railInventory.snapshot().balls.isEmpty)
        vm.cancelBreakFlow()
        let restored = vm.currentSnapshot().onTable
        XCTAssertEqual(Set(restored.keys), Set(board.onTable.keys))
        for (key, point) in board.onTable {
            XCTAssertEqual(try XCTUnwrap(restored[key]).x, point.x, accuracy: 1e-6)
            XCTAssertEqual(try XCTUnwrap(restored[key]).y, point.y, accuracy: 1e-6)
        }
        XCTAssertEqual(vm.scene.railInventory.snapshot(), rails, "Cancel restores the game before entering break mode")
        // Both planning hosts must restore rails only after restoring their board.
        let silu = SiluTrainerViewModel()
        silu.setupScene()
        for ball in rails.balls { silu.scene.hideBall(key: ball.key) }
        silu.scene.railInventory.restore(rails)
        silu.startBreakFlow(game: .nineBall)
        XCTAssertTrue(silu.scene.railInventory.snapshot().balls.isEmpty)
        silu.cancelBreakFlow()
        XCTAssertEqual(silu.scene.railInventory.snapshot(), rails)
        let plan = PlanThreeViewModel()
        plan.setupScene()
        for ball in rails.balls { plan.scene.hideBall(key: ball.key) }
        plan.scene.railInventory.restore(rails)
        plan.startBreakFlow(game: .nineBall)
        XCTAssertTrue(plan.scene.railInventory.snapshot().balls.isEmpty)
        plan.cancelBreakFlow()
        XCTAssertEqual(plan.scene.railInventory.snapshot(), rails)
        print("[W17 break rails] retained=\(rails.balls.map(\.key)) delivery/rerack/cancel checked")
    }
}

// Test-only GPU timing for the real shared break/playback pipeline.
import MetalKit

extension BreakFlowRunnerV6Tests {
    @MainActor
    func testDailyBreakPlaybackGPU() async throws {
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("build/daily-performance-20260920/expanded")
        try XCTSkipUnless(FileManager.default.fileExists(atPath: directory.appendingPathComponent("run-diagnostics").path),
                          "Explicit daily-clearance diagnostic run required")
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let window = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first(where: \.isKeyWindow))
        for (trial, is3D) in [false, true, false, true].enumerated() {
            let label = "break-\(is3D ? "3d" : "2d")-trial\(trial)"
            let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
            scene.setupVisualizationNodes()
            let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall, seed: 52)
            runner.velocity = 8; runner.rackUp()
            let rack = RackLayout.make(.chineseEightBall, seed: 52, surfaceY: scene.surfaceY)
            scene.setCameraMode(is3D ? .perspective3D : .topDown2DRotated, animated: false)
            if is3D {
                scene.cameraRig?.enterAiming(cueBallPosition: rack.cue, targetDirection: BreakSimulator.aimAtApex(rack: rack, from: rack.cue))
                for _ in 0..<120 { scene.cameraRig?.update(deltaTime: 1/60) }
            } else {
                scene.cameraRig?.fitRotatedTable(viewSize: window.bounds.size)
                scene.cameraRig?.applyTopDown2DRotated()
            }
            let view = MTKView(frame: window.bounds, device: device)
            view.colorPixelFormat = .bgra8Unorm_srgb; view.depthStencilPixelFormat = .depth32Float_stencil8
            view.sampleCount = 4; view.preferredFramesPerSecond = 60; view.framebufferOnly = false
            let probe = DailyBreakGPUProbe(scene: scene, device: device, runner: runner)
            view.delegate = probe; window.addSubview(view)
            defer { runner.cancel(); view.isPaused = true; view.delegate = nil; view.removeFromSuperview() }
            try await Task.sleep(for: .seconds(2))
            let startFrame = probe.frame
            let start = CACurrentMediaTime()
            runner.breakNow()
            var phases: [[String: Any]] = []
            var previous: BreakFlowRunner.Phase?
            while runner.phase != .settled && CACurrentMediaTime()-start < 40 {
                if previous != runner.phase {
                    previous = runner.phase
                    phases.append(["time": CACurrentMediaTime()-start, "phase": String(describing: runner.phase)])
                }
                try await Task.sleep(for: .milliseconds(50))
            }
            phases.append(["time": CACurrentMediaTime()-start, "phase": String(describing: runner.phase)])
            try await Task.sleep(for: .seconds(1))
            view.isPaused = true
            try await Task.sleep(for: .milliseconds(500))
            let rows = probe.samples.snapshot().filter { ($0["frame"] ?? -1) >= Double(startFrame) }
            let report: [String: Any] = ["name": label, "gpuDevice": device.name,
                "phases": phases, "frames": rows, "width": view.drawableSize.width, "height": view.drawableSize.height,
                "requestedFPS": 60, "screenMaximumFPS": window.screen.maximumFramesPerSecond,
                "duration": CACurrentMediaTime()-start, "allocatedStart": 0, "allocatedEnd": 0,
                "note": "Real BreakFlowRunner seed52 power8, same board/trajectory in 2D and 3D; MTKView replaces SCNView for command-buffer timing. Phase1=computing, phase2=breaking, phase3=settled. Host GPU, not device energy/presented frames."]
            let data = try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            try data.write(to: directory.appendingPathComponent(label + ".json"))
            XCTAssertEqual(runner.phase, .settled)
            XCTAssertGreaterThan(rows.filter { $0["phase"] == 2 }.count, 60)
            XCTAssertEqual(rows.filter { ($0["error"] ?? 0) > 0 }.count, 0)
        }
    }
}

private final class DailyBreakGPUSamples: @unchecked Sendable {
    private let lock = NSLock()
    private var rows: [Int: [String: Double]] = [:]
    func set(_ id: Int, _ values: [String: Double]) {
        lock.lock(); defer { lock.unlock() }
        for (key, value) in values { rows[id, default: [:]][key] = value }
    }
    func snapshot() -> [[String: Double]] {
        lock.lock(); defer { lock.unlock() }
        return rows.keys.sorted().compactMap { rows[$0] }
    }
}
@MainActor private final class DailyBreakGPUProbe: NSObject, MTKViewDelegate {
    let samples = DailyBreakGPUSamples()
    let renderer: SCNRenderer
    let queue: MTLCommandQueue
    let runner: BreakFlowRunner
    var frame = 0
    init(scene: AngleTrainingScene, device: MTLDevice, runner: BreakFlowRunner) {
        self.runner = runner
        renderer = SCNRenderer(device: device, options: nil)
        queue = device.makeCommandQueue()!
        super.init()
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode
        renderer.delegate = scene.contactOcclusion
        renderer.autoenablesDefaultLighting = false
    }
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}
    func draw(in view: MTKView) {
        let start = CACurrentMediaTime()
        guard let drawable = view.currentDrawable, let pass = view.currentRenderPassDescriptor,
              let command = queue.makeCommandBuffer() else { return }
        let id = frame; frame += 1
        let phase: Double
        switch runner.phase { case .racked: phase=0; case .computing: phase=1; case .breaking: phase=2; case .settled: phase=3 }
        renderer.render(atTime: start, viewport: CGRect(origin: .zero, size: view.drawableSize), commandBuffer: command, passDescriptor: pass)
        samples.set(id, ["frame": Double(id), "phase": phase, "start": start, "cpuMS": (CACurrentMediaTime()-start)*1000])
        let samples = samples
        command.addCompletedHandler { buffer in
            samples.set(id, ["gpuMS": (buffer.gpuEndTime-buffer.gpuStartTime)*1000,
                             "error": buffer.status == .error ? 1 : 0])
        }
        command.present(drawable); command.commit()
    }
}


@MainActor
final class BreakGameplaySelectionTests: XCTestCase {
    private func assertRack(_ scene: AngleTrainingScene, game: RackGame, file: StaticString = #filePath, line: UInt = #line) {
        let visible = Set(PositionPlayBall.objectKeys.filter { scene.allBallNodes[$0]?.isHidden == false })
        let expected = Set(RackLayout.make(game, seed: 1, surfaceY: scene.surfaceY).balls.map(\.key))
        XCTAssertEqual(visible, expected, file: file, line: line)
        XCTAssertFalse(scene.allBallNodes[PositionPlayBall.cueKey]?.isHidden ?? true, file: file, line: line)
    }
    func testSiluSettingsReplaceRackThenDeliverWithoutConfirmation() throws {
        let vm = SiluTrainerViewModel(); vm.setupScene()
        defer { vm.stopForDismissal() }
        vm.selectBreakGame(.nineBall)
        let runner = try XCTUnwrap(vm.breakRunner)
        for game in [RackGame.chineseEightBall, .zhuifen(balls: 6), .zhuifen(balls: 5), .zhuifen(balls: 4)] {
            vm.selectBreakGame(game)
            XCTAssertTrue(vm.breakRunner === runner)
            XCTAssertEqual(runner.game, game)
            XCTAssertTrue(runner.autoDeliverOnSettle)
            XCTAssertEqual(runner.phase, .racked)
            assertRack(vm.scene, game: game)
            XCTAssertEqual(Set(vm.onTableKeys.filter { $0 != PositionPlayBall.cueKey }),
                           Set(RackLayout.make(game, seed: 1, surfaceY: vm.scene.surfaceY).balls.map(\.key)))
        }
        runner.velocity = 7
        vm.selectBreakGame(.zhuifen(balls: 4))
        XCTAssertEqual(runner.velocity, 7, "Selecting the current gameplay must preserve tuning")
        let board = BoardSnapshot(onTable: [PositionPlayBall.cueKey: CanvasPoint(x: 0.4, y: 0.2), "_9": CanvasPoint(x: 0.7, y: 0.2)])
        runner.applySettledBoardForTesting(board)
        XCTAssertFalse(vm.isBreakMode)
        XCTAssertFalse(runner.showsConfirm)
        XCTAssertEqual(Set(vm.onTableKeys), Set(board.onTable.keys))
        XCTAssertFalse(vm.hasConstraint)
        XCTAssertTrue(vm.solutions.isEmpty)
        XCTAssertNotNil(vm.selectedTargetKey, "The delivered board must return to the solving workflow")
    }

    func testSiluBusyBreakRejectsGameplayChangesAndCancelsCleanly() throws {
        let vm = SiluTrainerViewModel(); vm.setupScene()
        defer { vm.stopForDismissal() }
        let original = vm.currentSnapshot()
        vm.startBreakFlow(game: .nineBall)
        let runner = try XCTUnwrap(vm.breakRunner)
        runner.breakNow()
        XCTAssertTrue(runner.isBusy)
        vm.selectBreakGame(.chineseEightBall)
        XCTAssertTrue(vm.breakRunner === runner)
        XCTAssertEqual(runner.game, .nineBall)
        vm.cancelBreakFlow()
        XCTAssertFalse(vm.isBreakMode)
        XCTAssertEqual(Set(vm.onTableKeys), Set(original.onTable.keys))
        vm.selectBreakGame(.zhuifen(balls: 4))
        XCTAssertFalse(vm.breakRunner === runner)
        assertRack(vm.scene, game: .zhuifen(balls: 4))
        vm.cancelBreakFlow()
    }

    func testPlanSettingsImmediatelyReplaceRackAndKeepDelivery() throws {
        let vm = PlanThreeViewModel(); vm.setupScene()
        defer { vm.stopForDismissal() }
        vm.selectBreakGame(.nineBall)
        let runner = try XCTUnwrap(vm.breakRunner)
        for game in [RackGame.chineseEightBall, .zhuifen(balls: 4), .zhuifen(balls: 6), .nineBall] {
            vm.selectBreakGame(game)
            XCTAssertTrue(vm.breakRunner === runner)
            XCTAssertEqual(runner.game, game)
            XCTAssertTrue(runner.autoDeliverOnSettle)
            XCTAssertEqual(runner.phase, .racked)
            assertRack(vm.scene, game: game)
            XCTAssertEqual(Set(vm.onTableKeys.filter { $0 != PositionPlayBall.cueKey }), Set(RackLayout.make(game, seed: 1, surfaceY: vm.scene.surfaceY).balls.map(\.key)))
        }
        vm.selectBreakGame(.nineBall)
        assertRack(vm.scene, game: .nineBall)
    }
    func testComposerSettingsImmediatelyReplaceRackAndKeepDelivery() async throws {
        let vm = PositionPlayViewModel(); vm.setupScene()
        let deadline = Date().addingTimeInterval(15)
        while vm.isComputing && Date() < deadline { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertFalse(vm.isComputing, "Initial preview must finish before gameplay selection is enabled")
        defer { vm.cancelBreakFlow() }
        vm.selectBreakGame(.nineBall)
        let runner = try XCTUnwrap(vm.breakRunner)
        for game in [RackGame.chineseEightBall, .zhuifen(balls: 4), .zhuifen(balls: 5), .nineBall] {
            vm.selectBreakGame(game)
            XCTAssertTrue(vm.breakRunner === runner)
            XCTAssertEqual(runner.game, game)
            XCTAssertTrue(runner.autoDeliverOnSettle)
            XCTAssertEqual(runner.phase, .racked)
            assertRack(vm.scene, game: game)
        }
        runner.breakNow()
        XCTAssertTrue(runner.isBusy)
        vm.selectBreakGame(.chineseEightBall)
        XCTAssertEqual(runner.game, .nineBall, "A busy break cannot be replaced by a settings action")
    }
}

@MainActor
final class BallPaletteStateTests: XCTestCase {
    func testSelectionCannotOverrideMissingBallsOrPreparedBreaks() {
        for mode in [BTBallPaletteState.Mode.remaining, .placement] {
            let placed = BTBallPaletteState(mode, onTable: true)
            let off = BTBallPaletteState(mode, onTable: false, selected: true)
            XCTAssertEqual(placed.opacity, mode == .remaining ? 1 : 0.3)
            XCTAssertEqual(off.opacity, mode == .remaining ? 0.3 : 1)
            XCTAssertFalse(off.showsSelection)
            let selected = BTBallPaletteState(mode, onTable: true, selected: true)
            XCTAssertTrue(selected.showsSelection)
            XCTAssertEqual(selected.opacity, 1)
            let racked = BTBallPaletteState(mode, onTable: true, selected: true, preparingBreak: true)
            XCTAssertFalse(racked.showsSelection)
            XCTAssertEqual(racked.opacity, placed.opacity)
        }
    }

    func testDailyColdRackMatchesTheActualGameAndSettledInventory() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene(loadsDefaultLayout: false)
        defer { vm.cancelDailyAttempt() }
        for game in DailyClearanceGame.allCases {
            vm.beginDailyClearanceBreak(game: game.rackGame, seed: 1221) { _ in }
            let runner = try XCTUnwrap(vm.breakRunner)
            let inventory = Set(game.paletteKeys)
            XCTAssertEqual(Set(vm.onTableKeys), inventory)
            XCTAssertEqual(Set(vm.scene.visibleBalls().keys), inventory)
            runner.reRack()
            XCTAssertEqual(Set(vm.onTableKeys), inventory)
            let potted = "_1"
            var board = vm.currentSnapshot()
            board.onTable.removeValue(forKey: potted)
            runner.applySettledBoardForTesting(board, pocketedKeys: [potted])
            XCTAssertEqual(Set(vm.onTableKeys), inventory.subtracting([potted]))
            XCTAssertFalse(vm.isBreakMode)
        }
    }

    func testDirectRackManualDeliveryAndCancelRestorePriorBoard() throws {
        let vm = PositionPlayViewModel()
        vm.setupScene()
        let original = Set(vm.onTableKeys)
        vm.startBreakFlow(game: .nineBall, manualDeliver: true)
        let runner = try XCTUnwrap(vm.breakRunner)
        let rack = Set(DailyClearanceGame.nineBall.paletteKeys)
        XCTAssertEqual(Set(vm.onTableKeys), rack)
        var board = vm.currentSnapshot()
        board.onTable.removeValue(forKey: "_2")
        runner.applySettledBoardForTesting(board, pocketedKeys: ["_2"])
        XCTAssertEqual(Set(vm.onTableKeys), rack.subtracting(["_2"]))
        runner.reRack()
        XCTAssertEqual(Set(vm.onTableKeys), rack)
        vm.cancelBreakFlow()
        XCTAssertEqual(Set(vm.onTableKeys), original)
    }

    func testSpatialBreakPaletteMatchesEveryRackAndResetsAfterClear() throws {
        let suite = "palette-spatial-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let vm = SpatialPracticeViewModel(defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = CGSize(width: 844, height: 390)
        for game in DailyClearanceGame.allCases {
            vm.prepareBreak(ballCount: game.paletteKeys.count - 1, seed: 66)
            for _ in 0..<240 { rig.update(deltaTime: 1.0 / 120) }
            XCTAssertTrue(vm.isBreakMode)
            XCTAssertEqual(Set(vm.onTableKeys), Set(game.paletteKeys))
            XCTAssertEqual(Set(vm.scene.visibleBalls().keys), Set(game.paletteKeys))
            let requested = Double(CueStick.minElevationRadians) * 180 / .pi
            XCTAssertEqual(vm.input.preferredElevation ?? vm.input.elevation, requested, accuracy: 1e-8)
            var access = try XCTUnwrap(vm.scene.cueStrikeAccess(aim: vm.input.aim))
            access.fixedElevation = CueStick.minElevationRadians
            let clearsAtMinimum = access.isAvailable(spinX: vm.input.spinX, spinY: vm.input.spinY)
            XCTAssertEqual(vm.input.elevation == requested, clearsAtMinimum)
            XCTAssertTrue(vm.cueAccessible)
            print("Spatial rack \(game): requested \(requested), clears \(clearsAtMinimum), effective \(vm.input.elevation)")
        }
        vm.clear()
        XCTAssertFalse(vm.isBreakMode)
        XCTAssertTrue(vm.onTableKeys.isEmpty)
        XCTAssertTrue(vm.scene.visibleBalls().isEmpty)
    }

    func testPracticeNamesFollowRolesAndRetryRestoresAllNumbers() {
        let vm = PlanThreeViewModel()
        let slots: [(String?, String)] = [("_6", ShotInput.targetBallName),
            ("_4", ThreeBallQuestionPreparer.secondBallName), ("_8", ThreeBallQuestionPreparer.thirdBallName)]
        let all = [PositionPlayBall.cueKey, "_6", "_4", "_8"]
        for (index, name) in ([ShotInput.cueBallName] + slots.map { $0.1 }).enumerated() {
            XCTAssertEqual(vm.practiceTableKeys(slots, pocketed: [name]), all.filter { $0 != all[index] })
            XCTAssertEqual(vm.practiceTableKeys(slots, pocketed: []), all)
        }
    }
}
