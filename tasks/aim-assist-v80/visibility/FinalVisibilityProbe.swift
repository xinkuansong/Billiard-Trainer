// Native evidence fixtures, appended only to the owned test snapshot.
@MainActor
final class FinalGhostVisibilityProbe: XCTestCase {
    private func capture(_ scene: AngleTrainingScene, _ name: String, topDown: Bool = false,
                         clone: Bool = false) throws {
        let ghost = try XCTUnwrap(scene.ghostBallNode)
        XCTAssertFalse(ghost.isHidden, name + " requires an eligible contact")
        let sphere = try XCTUnwrap(scene.ghostSphereNode)
        XCTAssertFalse(sphere.isHidden)
        let rendered = clone ? scene.makeTemporaryTopDownRenderScene() : scene
        let center = ghost.worldPosition
        let camera = SCNNode(); camera.camera = SCNCamera()
        camera.camera?.zNear = 0.01; camera.camera?.zFar = 30
        if topDown {
            camera.camera?.usesOrthographicProjection = true
            camera.camera?.orthographicScale = 0.5
            camera.position = .init(center.x, center.y + 2, center.z)
            camera.look(at: center, up: .init(0,0,-1), localFront: .init(0,0,-1))
        } else {
            camera.camera?.fieldOfView = 50
            camera.position = .init(center.x - 0.9, center.y + 0.35, center.z + 0.35)
            camera.look(at: center, up: .init(0,1,0), localFront: .init(0,0,-1))
        }
        rendered.rootNode.addChildNode(camera)
        defer { camera.removeFromParentNode() }
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = rendered; renderer.pointOfView = camera
        if !clone { renderer.delegate = scene.contactOcclusion }
        SCNTransaction.flush()
        let size = CGSize(width: 1200, height: 700)
        _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        let shot = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        let item = XCTAttachment(image: shot); item.name = name; item.lifetime = .keepAlways; add(item)
        let state = XCTAttachment(string: "ghost XYZ \(center); sphere hidden \(sphere.isHidden); parent hidden \(ghost.isHidden); cloth \(scene.installedClothColor)")
        state.name = name + "-state"; state.lifetime = .keepAlways; add(state)
    }

    func testDarkClothAndTemporaryClone() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString)))
        vm.setupScene(); vm.setCameraMode(.perspective3D); vm.showsGhost3D = true
        XCTAssertTrue(vm.scene.applyClothColor(.burgundy))
        vm.showsAimPipe = false; vm.showsPotPipe = false
        try capture(vm.scene, "P11-burgundy-3D")
        vm.setCameraMode(.topDown2D)
        try capture(vm.scene, "P11-burgundy-2D", topDown: true)
        vm.setCameraMode(.perspective3D)
        try capture(vm.scene, "P11-burgundy-temporary-clone", topDown: true, clone: true)
        vm.showsAimPipe = true; vm.showsPotPipe = true
        try capture(vm.scene, "P11-burgundy-pipes")
    }

    func testValidSolverContacts() async throws {
        let board = BoardSnapshot(onTable: [PositionPlayBall.cueKey: .init(x: 0.5, y: 0.36), "_1": .init(x: 0.5, y: 0.16)])
        let shot = PlannedShot(targetKey: "_1", pocket: "topCenter", velocity: 1.8, spinX: 0.65)
        let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before: board, shot: shot, surfaceY: BTTablePhysics.surfaceY))
        XCTAssertTrue(prediction.feasible); XCTAssertTrue(prediction.hasFinalTableState)
        let solution = PositionPlaySolution(shot: shot, prediction: prediction, cushionCount: 0,
            potted: prediction.objectPocketed, margin: 0, summary: "visibility fixture", satisfiesConstraint: true)
        let snap = SolveShotSnapshot(before: board, shot: shot, prediction: prediction, solutions: [solution], currentIndex: 0,
            draft: nil, velocity: shot.velocity, spinX: shot.spinX, spinY: shot.spinY, allowSideSpin: true, basicPositionOnly: false)
        let silu = SiluTrainerViewModel(); silu.setupScene()
        let three = PlanThreeViewModel(); three.setupScene()
        defer { silu.stopForDismissal(); three.stopForDismissal() }
        silu.restore(from: .init(snapshot: snap, selectedTargetKey: "_1", selectedPocketIndex: 4))
        three.restore(from: .init(snapshot: snap, ball1Key: "_1", ball2Key: nil, ball3Key: nil,
                                 pocket1Index: 4, pocket2Index: -1, armedRole: nil))
        for _ in 0..<400 where silu.isComputing || three.isComputing { try await Task.sleep(for: .milliseconds(50)) }
        silu.applyGhostBallStyle(.init(ring: true, sphere: true)); three.applyGhostBallStyle(.init(ring: true, sphere: true))
        silu.refreshShotAssistVisibility(); three.refreshShotAssistVisibility()
        try capture(silu.scene, "P07-valid-solution"); try capture(three.scene, "P08-valid-solution")
        let bank = BankShotViewModel(); bank.setupScene(); bank.requestPrimaryAction()
        let kick = DiamondSystemViewModel(); kick.setupScene(); kick.requestPrimaryAction()
        defer { bank.stopForDismissal(); kick.stopForDismissal() }
        for _ in 0..<1800 where bank.isSolving || kick.isSolving { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertNotNil(bank.currentSolution?.prediction.firstCueImpact)
        XCTAssertNotNil(kick.currentSolution?.prediction.firstCueImpact)
        bank.applyGhostBallStyle(.init(ring: true, sphere: true)); kick.applyGhostBallStyle(.init(ring: true, sphere: true))
        bank.refreshShotAssistVisibility(); kick.refreshShotAssistVisibility()
        try capture(bank.scene, "P09-valid-bank"); try capture(kick.scene, "P10-valid-kick")
    }

    func testPlannedMultiBallContact() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
        let vm = PositionPlayViewModel(); vm.usesAutomaticPocketFallback = true
        vm.setupScene(loadsDefaultLayout: false)
        let controller = MultiBallPracticeController(configuration: .init(), defaults: defaults,
            limiter: AngleUsageLimiter(defaults: defaults, namespace: "visibility", limit: 3))
        controller.premiumProvider = { true }; controller.attach(to: vm)
        defer { controller.finishAttempt(reason: "native visibility capture"); vm.suspendAuthoringActivity() }
        vm.loadBoard(.init(onTable: [PositionPlayBall.cueKey: .init(x: 0.5, y: 0.36),
            "_1": .init(x: 0.5, y: 0.16), "_2": .init(x: 0.2, y: 0.35),
            "_3": .init(x: 0.8, y: 0.4), "_9": .init(x: 0.3, y: 0.22)]))
        var valid: (pocket: Int, speed: Double, spin: Double)?
        let board = vm.currentSnapshot()
        let positions = board.onTable.values.map { AngleSceneCalculator.normalizedToScene(point: CGPoint(x: $0.x, y: $0.y), surfaceY: vm.scene.surfaceY) }
        for point in positions {
            XCTAssertLessThanOrEqual(abs(point.x), AngleSceneCalculator.innerLength / 2 - BallPhysics.radius)
            XCTAssertLessThanOrEqual(abs(point.z), AngleSceneCalculator.innerWidth / 2 - BallPhysics.radius)
        }
        for i in positions.indices { for j in positions.indices where j > i {
            XCTAssertGreaterThan(simd_distance(SIMD3(positions[i]), SIMD3(positions[j])), 2 * BallPhysics.radius)
        } }
        search: for spin in [0.0, 0.65] { for speed in [0.8, 1.2, 1.8, 2.4] { for pocket in 0..<6 {
            let intent = PlannedShot(targetKey: "_1", pocket: try XCTUnwrap(ShotIntent.pocketId(for: pocket)), velocity: speed, spinX: spin)
            if let prediction = PositionPlayShotSolver.solve(before: board, shot: intent, surfaceY: vm.scene.surfaceY),
               prediction.feasible, prediction.hasFinalTableState, prediction.firstCueImpact != nil {
                valid = (pocket, speed, spin); break search
            }
        } } }
        let input = try XCTUnwrap(valid, "Fixture needs a complete physical recording")
        vm.setPreferredAimMode(.pocket); vm.velocity = input.speed; vm.updateSpin(x: input.spin, y: 0)
        XCTAssertTrue(vm.selectTarget(key: "_1"))
        controller.selectPlanningPocket(input.pocket); controller.beginPlanning()
        XCTAssertTrue(controller.selectContinuationPocket(2)); XCTAssertTrue(controller.hasValidPlan)
        vm.recompute()
        print("[visibility planned input]", input)
        for _ in 0..<600 where vm.isComputing || vm.solvedShot == nil { try await Task.sleep(for: .milliseconds(50)) }
        print("[visibility planned after]", vm.statusText, vm.isComputing, vm.entryTiming)
        XCTAssertNotNil(vm.solvedShot?.prediction.firstCueImpact)
        vm.scene.tablePreferences = .init(ghostBallStyle: .init(ring: true, sphere: true))
        vm.refreshShotAssistVisibility()
        try capture(vm.scene, "P04-planned-valid-contact")
    }

    func testCustomFormationContact() async throws {
        let target = PositionPlayBall.instanceKey(number: 1, id: UUID())
        let template = CustomFormationTemplate(name: "visibility fixture", ballKeys: [target],
            board: .init(onTable: [PositionPlayBall.cueKey: .init(x: 0.5, y: 0.36), target: .init(x: 0.5, y: 0.16)]))
        let session = CustomFormationSession(template: template, editing: false)
        session.vm.setupScene(loadsDefaultLayout: false); session.setup()
        defer { session.vm.suspendAuthoringActivity() }
        XCTAssertTrue(session.vm.selectTarget(key: target))
        session.vm.selectPocket(at: 4)
        for _ in 0..<600 where session.vm.isComputing || session.vm.solvedShot == nil { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertNotNil(session.vm.solvedShot?.prediction.firstCueImpact)
        session.vm.scene.tablePreferences = .init(ghostBallStyle: .init(ring: true, sphere: true))
        session.vm.refreshShotAssistVisibility()
        try capture(session.vm.scene, "P05-custom-valid-contact")
    }

    func testSequenceContacts() throws {
        let steps = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c029").first).steps
        for (index, step) in steps.prefix(3).enumerated() {
            let vm = PositionPlayViewModel()
            vm.scene.tablePreferences = .init(ghostBallStyle: .init(ring: true, sphere: true))
            vm.setupScene(loadsDefaultLayout: false); vm.isGuidedTryout = true
            vm.configureSequence([step]); vm.enterSequenceMode()
            defer { vm.exitSequenceMode(); vm.suspendAuthoringActivity() }
            XCTAssertNotNil(vm.solvedShot?.prediction.firstCueImpact)
            vm.refreshShotAssistVisibility()
            try capture(vm.scene, "P06-sequence-step-\(index+1)")
        }
    }

    func testSpatialContact() async throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: UUID().uuidString))
        let vm = SpatialPracticeViewModel(defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        vm.setupScene(); defer { vm.suspendTeachingActivity() }; vm.loadExample(0)
        for _ in 0..<500 where vm.previewShot == nil { try await Task.sleep(for: .milliseconds(20)) }
        let shot = try XCTUnwrap(vm.previewShot)
        XCTAssertNotNil(SpatialPracticeRecord.ghostCenter(shot))
        vm.scene.ghostBallStyle = .init(ring: true, sphere: true)
        vm.applyPreferences(.init(ghostBallStyle: .init(ring: true, sphere: true)))
        try capture(vm.scene, "P24-spatial-contact")
    }
    func testAirAndGroundContactRendering() throws {
        let y = BTTablePhysics.surfaceY + BallPhysics.radius
        let cue = SCNVector3(-0.65, y, 0)
        var seen = Set<String>()
        for distance: Float in [0.12, 0.4, 1.1] { for elevation: Double in [15, 50] {
            let target = SCNVector3(cue.x + distance, y, 0)
            let input = SpatialPracticeRecord.Input(yaw: 0, speed: 4, spinX: 0, spinY: 0, elevation: elevation)
            let prediction = ShotPredictor.simulateFree(cueBall: cue, aimDir: input.aim, velocity: 4,
                spinX: 0, spinY: 0, surfaceY: BTTablePhysics.surfaceY, balls: [.init(name: "_1", position: target)],
                maxEvents: 3000, maxTime: 40, simulationModel: .spatialPractice,
                elevation: input.radians, buildPolylines: false)
            guard let hit = prediction.firstCueImpact else { continue }
            let kind = hit.center.y > y + 0.001 ? "air" : "ground"
            guard seen.insert(kind).inserted else { continue }
            let scene = AngleTrainingScene(); scene.setupScene(); scene.setupVisualizationNodes()
            scene.showBall(key: PositionPlayBall.cueKey, scenePosition: cue)
            scene.showBall(key: "_1", scenePosition: target)
            scene.ghostBallStyle = .init(ring: true, sphere: true)
            scene.placeSpatialGhost(at: hit.center)
            try capture(scene, "P24-physical-" + kind)
        } }
        XCTAssertEqual(seen, ["air", "ground"])
    }

    private func attachCandidate(_ image: UIImage, _ name: String) {
        let item = XCTAttachment(image: image); item.name = name; item.lifetime = .keepAlways; add(item)
    }
    func testWarmedCandidateComparison() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "visibility." + UUID().uuidString))
        let vm = AngleDynamicViewModel(displayDefaults: defaults)
        vm.setupScene()
        vm.setCameraMode(.perspective3D)
        vm.showsGhost3D = true
        let scene = vm.scene
        let material = try XCTUnwrap(scene.ghostSphereNode?.childNodes.first?.geometry?.firstMaterial)
        let original = try XCTUnwrap(material.shaderModifiers?[.fragment])
            .replacingOccurrences(of: "0.32 + 0.55", with: "0.20 + 0.67")
            .replacingOccurrences(of: "float3(0.98, 0.99, 1.0)", with: "float3(0.90, 0.96, 1.0)")
            .replacingOccurrences(of: "0.50 +", with: "0.43 +")
        let brighter = original.replacingOccurrences(of: "0.20 + 0.67", with: "0.32 + 0.55")
            .replacingOccurrences(of: "float3(0.90, 0.96, 1.0)", with: "float3(0.98, 0.99, 1.0)")
        let candidates = [("A", original), ("B", brighter),
                          ("C", brighter.replacingOccurrences(of: "0.43 +", with: "0.50 +"))]
        let camera = try XCTUnwrap(scene.cameraNode)
        let cue = try XCTUnwrap(scene.cueBallNode).position
        let target = try XCTUnwrap(scene.allBallNodes["_8"]).position
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        renderer.delegate = scene.contactOcclusion
        for number in [4, 8, 13] {
            scene.allBallNodes["_8"]?.isHidden = true
            scene.showBall(key: "_\(number)", scenePosition: target)
            let ghost = try XCTUnwrap(scene.ghostBallNode).position
            let direction = simd_normalize(SIMD3(ghost.x - cue.x, 0, ghost.z - cue.z))
            for (view, height, behind) in [("low", Float(0.15), Float(0.35)), ("third", 0.40, 0.28), ("side", 0.25, 0.10)] {
                camera.camera?.usesOrthographicProjection = false
                camera.position = SCNVector3(cue.x - behind * direction.x, scene.surfaceY + height, cue.z - behind * direction.z)
                if view == "side" { camera.position.z += 0.65 }
                camera.look(at: ghost, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
                for (label, shader) in candidates {
                    material.shaderModifiers = [.fragment: shader]
                    SCNTransaction.flush()
                    _ = renderer.snapshot(atTime: 0, with: CGSize(width: 1748, height: 804), antialiasingMode: .multisampling4X)
                    let shot = renderer.snapshot(atTime: 0, with: CGSize(width: 1748, height: 804), antialiasingMode: .multisampling4X)
                    attachCandidate(shot, "ghost-\(number)-\(view)-\(label)")
                }
            }
            scene.allBallNodes["_\(number)"]?.isHidden = true
        }
    }
}
