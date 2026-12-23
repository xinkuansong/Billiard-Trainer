import XCTest
import SceneKit
@testable import CuePhys

@MainActor
final class MultiBallPracticeTests: XCTestCase {

    func testV79CompletePlanningDecisionFramesCurrentShotAndTemporaryRoles() throws {
        let vm = PositionPlayViewModel(); vm.usesAutomaticPocketFallback = true
        vm.setupScene(loadsDefaultLayout: false); vm.enablePlayerCameraControls(policy: .p01Replayable)
        defer { vm.suspendAuthoringActivity() }
        let c = MultiBallPracticeController(configuration: .init(), defaults: defaults, limiter: limiter())
        c.attach(to: vm)
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        XCTAssertTrue(ShotPlayCamera.setMode(.perspective3D, on: vm))
        vm.requestSurfaceOverview()
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        let before = vm.cameraDecisionSubmissionCount
        try chooseOpening(c)
        XCTAssertEqual(vm.cameraDecisionSubmissionCount, before, "The opening pocket alone is an incomplete plan")
        let first = try XCTUnwrap(vm.selectedTargetKey)
        c.beginPlanning(); XCTAssertTrue(c.selectContinuationPocket(4))
        XCTAssertTrue(c.hasValidPlan)
        XCTAssertEqual(vm.cameraDecisionSubmissionCount, before + 1)
        XCTAssertEqual(rig.playerView, .thirdPerson)
        XCTAssertEqual(vm.selectedTargetKey, first)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        vm.beginTemporaryTopDown()
        XCTAssertTrue(c.selectContinuationPocket(3))
        XCTAssertEqual(vm.cameraDecisionSubmissionCount, before + 1)
        vm.endTemporaryTopDown()
        XCTAssertEqual(vm.cameraDecisionSubmissionCount, before + 2)
        XCTAssertEqual(rig.playerView, .thirdPerson)
        XCTAssertEqual(vm.selectedTargetKey, first)
        c.finishAttempt(reason: "test")
    }

    func testStartingNewRunsRetiresOnlyTheReplacedControllerCheckpoint() throws {
        let first = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        let second = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        first.premiumProvider = { true }; second.premiumProvider = { true }
        let domain = try XCTUnwrap(defaults.string(forKey: "multiBall.testCheckpointID"))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("multiBall-tests-" + domain)
        func files() -> [URL] {
            FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL }
                .filter { $0.pathExtension == "json" } ?? []
        }
        first.start(.init()); XCTAssertEqual(files().count, 1)
        let firstFiles = Set(files())
        second.start(.init()); XCTAssertEqual(files().count, 2)
        let other = try XCTUnwrap(files().first { !firstFiles.contains($0) })
        let otherBytes = try Data(contentsOf: other)
        for _ in 0..<6 { first.start(.init()); XCTAssertEqual(files().count, 2) }
        XCTAssertEqual(try Data(contentsOf: other), otherBytes)
        let before = try Dictionary(uniqueKeysWithValues: files().map { ($0.lastPathComponent, try Data(contentsOf: $0)) })
        first.requestNewSession() // Opening settings is not a committed restart.
        XCTAssertEqual(try Dictionary(uniqueKeysWithValues: files().map { ($0.lastPathComponent, try Data(contentsOf: $0)) }), before)
    }

    func testIndependentCheckpointRetryRemindsOriginalTargetWithoutShotCache() async throws {
        func waitForPrediction(_ vm: PositionPlayViewModel) async throws {
            for _ in 0..<200 where vm.isComputing { try await Task.sleep(for: .milliseconds(100)) }
            XCTAssertFalse(vm.isComputing, "Checkpoint writes require the prediction to finish")
        }
        var config = MultiBallConfiguration(); config.positionMode = .independent
        let host = PositionPlayViewModel(); host.setupScene()
        let fixedBoard = host.currentSnapshot()
        defer { host.suspendAuthoringActivity() }
        let controller = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        controller.attach(to: host)
        // A random rack can legitimately fall back to free aim, which has no target pulse.
        host.loadBoard(fixedBoard)
        host.setPreferredAimMode(.pocket)
        XCTAssertEqual(host.aimMode, .pocket)
        let target = try XCTUnwrap(host.selectedTargetKey), pocket = host.selectedPocketIndex
        XCTAssertTrue((0..<6).contains(pocket)); XCTAssertTrue(controller.requestStrike())
        let board = host.currentSnapshot()
        try await waitForPrediction(host)
        controller.prepareShot()
        var prediction = ShotPrediction(); prediction.termination = .settled
        controller.settle(.init(before: board,
            shot: .init(targetKey: target, pocket: try XCTUnwrap(ShotIntent.pocketId(for: pocket)), velocity: 2),
            prediction: prediction))
        try await waitForPrediction(host)
        controller.saveCheckpoint(); XCTAssertNil(controller.checkpointError)

        let restoredHost = PositionPlayViewModel(); restoredHost.setupScene(loadsDefaultLayout: false)
        defer { restoredHost.suspendAuthoringActivity() }
        let restored = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        restored.attach(to: restoredHost)
        try await waitForPrediction(restoredHost)
        XCTAssertTrue(restored.canUndo, "The checkpoint must contain the preceding shot")
        XCTAssertFalse(restoredHost.canReplay, "Restored practice uses the controller's board fallback")
        restoredHost.scene.cancelPocketSelectionFeedback()
        var haptics = 0; restoredHost.scene.pocketSelectionHaptic = { haptics += 1 }
        restored.undo()
        XCTAssertEqual(restoredHost.aimMode, .pocket)
        XCTAssertEqual(restoredHost.selectedTargetKey, target)
        XCTAssertEqual(restoredHost.selectedPocketIndex, pocket)
        let markers = restoredHost.scene.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
        XCTAssertEqual(markers.filter {
            $0.childNode(withName: "leather_selectionPulse", recursively: true)?.isHidden == false
        }.map(\.pocketIndex), [pocket], "styles: \(markers.map { $0.style }), visible: \(restoredHost.scene.allBallNodes[target]?.isHidden as Any)")
        XCTAssertEqual(haptics, 1, "loadBoard keeps its existing automatic selection feedback; the retry reminder adds none")
    }

    func testCheckpointReadFailureCannotStartUntilSuccessfulRetry() throws {
        let usage=limiter()
        let controller=MultiBallPracticeController(configuration:.init(),defaults:defaults,limiter:usage)
        let root=FileManager.default.temporaryDirectory.appendingPathComponent("multiBall-tests-"+(try XCTUnwrap(defaults.string(forKey:"multiBall.testCheckpointID"))))
        defer { try? FileManager.default.removeItem(at:root) }
        let store=TrainingCheckpointStore<String>(project:.multiBall,owner:CurrentOwnerContext.shared.ownerKey,root:root)
        try store.save("wrong schema",id:UUID())
        let host=PositionPlayViewModel();host.setupScene(loadsDefaultLayout:false)
        defer { host.suspendAuthoringActivity() }
        controller.attach(to:host)
        XCTAssertNotNil(controller.checkpointError);XCTAssertNil(controller.rack)
        controller.start(.init());XCTAssertNil(controller.rack)
        XCTAssertEqual(usage.questionsUsedToday,0)
        // External storage repair becomes visible only through an explicit retry.
        try FileManager.default.removeItem(at:root)
        controller.retryCheckpoint()
        XCTAssertNil(controller.checkpointError);XCTAssertNotNil(controller.rack)
        XCTAssertEqual(usage.questionsUsedToday,1)
    }

    func testPaletteCapacityUsesConfigurationAndMaximumRandomOpponents() {
        var config = MultiBallConfiguration()
        config.game = .rotation
        for count in MultiBallConfiguration.rotationCounts {
            config.rotationCount = count
            XCTAssertEqual(config.maximumPaletteCount, count)
        }
        config.game = .chineseEight
        for own in 4...8 {
            config.ownCount = own
            config.randomOpponents = false
            XCTAssertEqual(config.maximumPaletteCount, own)
            config.randomOpponents = true
            XCTAssertEqual(config.maximumPaletteCount, own + 7)
        }
    }

    func testPlanningRingPreferenceMigratesAndRetainsRoleMarkers() throws {
        let legacy = Data(#"{"positionMode":"planned","game":"rotation","rotationCount":4,"ownCount":4,"randomOpponents":false,"freePractice":false}"#.utf8)
        var config = try JSONDecoder().decode(MultiBallConfiguration.self, from: legacy)
        XCTAssertTrue(config.showsPlanningMarkers)
        config.showsPlanningMarkers = false
        XCTAssertFalse(try JSONDecoder().decode(MultiBallConfiguration.self, from: JSONEncoder().encode(config)).showsPlanningMarkers)
        config.showsPlanningMarkers = true
        let controller = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        controller.premiumProvider = { true } // Multiple racks in one day. Free quota has a dedicated test.
        let host = PositionPlayViewModel(); host.setupScene()
        defer { host.suspendAuthoringActivity() }
        controller.attach(to: host); controller.start(config)
        func rings() -> [SCNNode] { host.scene.rootNode.childNodes.filter { $0.name?.hasPrefix("multiBall.planningRing.") == true } }
        controller.refreshPresentation()
        XCTAssertEqual(rings().count, 3)
        let positions = rings().map(\.position)
        controller.selectPaletteBall(try XCTUnwrap(controller.roleKey(1)))
        controller.refreshPresentation()
        XCTAssertEqual(rings().count, 3)
        for (node, point) in zip(rings(), positions) {
            XCTAssertEqual(node.position.x, point.x); XCTAssertEqual(node.position.z, point.z)
            XCTAssertEqual(node.position.y, host.scene.surfaceY + 0.0007, accuracy: 1e-6)
            XCTAssertTrue(node.parent === host.scene.rootNode)
        }
        config.showsPlanningMarkers = false; controller.start(config); controller.refreshPresentation()
        XCTAssertTrue(rings().isEmpty)
    }

    func testManualPlanningFeedbackAndPersistentPocketColours() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight
        let controller = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        let host = PositionPlayViewModel(); host.setupScene()
        defer { host.suspendAuthoringActivity() }
        controller.attach(to: host); controller.start(config)
        try chooseOpening(controller)
        var balls = 0, pockets = 0
        host.scene.ballSelectionHaptic = { balls += 1 }
        host.scene.pocketSelectionHaptic = { pockets += 1 }
        let next = try XCTUnwrap(controller.continuationKeys.first)
        let node = try XCTUnwrap(host.scene.allBallNodes[next])
        XCTAssertTrue(controller.selectPlanningBall(next))
        XCTAssertEqual(balls, 1); XCTAssertEqual(pockets, 0)
        XCTAssertNotNil(node.action(forKey: TableBallPulse.actionKey))
        XCTAssertTrue(controller.selectContinuationPocket(2))
        XCTAssertEqual(pockets, 1)
        let markers = host.scene.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
        let styles = markers.map(\.style)
        for _ in 0..<3 { controller.refreshPresentation() }
        XCTAssertEqual(pockets, 1); XCTAssertEqual(balls, 1)
        XCTAssertEqual(markers.map(\.style), styles)
        XCTAssertTrue(controller.selectContinuationPocket(2))
        XCTAssertEqual(pockets, 2, "A repeated manual tap is one new acknowledgement")
        let third = try XCTUnwrap(controller.thirdKeys.first)
        XCTAssertTrue(controller.selectPlanningBall(third)); XCTAssertEqual(balls, 2)
        controller.selectPaletteBall(third); XCTAssertEqual(balls, 3)
        controller.selectPaletteBall(next); XCTAssertEqual(balls, 4)
        XCTAssertFalse(controller.selectPlanningBall("_8"))
        XCTAssertFalse(controller.selectContinuationPocket(99))
        XCTAssertEqual(balls, 4); XCTAssertEqual(pockets, 2)
        controller.goToPreviousStep()
        XCTAssertEqual(balls, 4); XCTAssertEqual(pockets, 2, "Navigation is not a selection")
    }

    func testAcceptedCurrentBallFeedbackDoesNotDoubleAcknowledgeAutomaticPocket() throws {
        let host = PositionPlayViewModel(); host.setupScene()
        defer { host.suspendAuthoringActivity() }
        var balls = 0, pockets = 0
        host.scene.ballSelectionHaptic = { balls += 1 }
        host.scene.pocketSelectionHaptic = { pockets += 1 }
        let key = try XCTUnwrap(host.onTableKeys.first { !PositionPlayBall.isCue($0) })
        XCTAssertTrue(host.selectTarget(key: key)); XCTAssertTrue(host.selectTarget(key: key))
        XCTAssertEqual(balls, 2); XCTAssertEqual(pockets, 0)
        host.selectPocket(at: host.selectedPocketIndex)
        XCTAssertEqual(pockets, 1)
        XCTAssertFalse(host.selectTarget(key: "missing"))
        XCTAssertEqual(balls, 2)
    }


    private func chooseOpening(_ controller: MultiBallPracticeController, pocket: Int = 2) throws {
        if controller.configuration.game == .chineseEight {
            XCTAssertTrue(controller.selectPlanningBall(try XCTUnwrap(controller.legalKeys.sorted().first)))
        }
        controller.selectPlanningPocket(pocket)
        XCTAssertEqual(controller.currentSelection.pocket, pocket)
    }

    func testOpeningSelectionIsExplicitAndSurvivesHostRefreshAndRelaunch() async throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight
        let host = PositionPlayViewModel(); host.usesAutomaticPocketFallback = true
        host.usesShotComfortRanking = true; host.setupScene(loadsDefaultLayout: false)
        defer { host.suspendAuthoringActivity() }
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.attach(to: host)
        XCTAssertNil(c.currentTarget); XCTAssertNil(host.selectedTargetKey)
        XCTAssertEqual(host.selectedPocketIndex, -1); XCTAssertEqual(c.planningStep, .ball1)
        XCTAssertTrue(c.canPlaceCue); XCTAssertFalse(c.requestStrike())
        c.selectPlanningPocket(2)
        XCTAssertNil(c.currentSelection.pocket); XCTAssertNil(c.plan)
        c.beginPlanning(); XCTAssertEqual(c.planningStep, .ball1)
        host.refreshLegalAimSelection()
        XCTAssertNil(host.selectedTargetKey)
        let first = try XCTUnwrap(c.legalKeys.sorted().first)
        c.selectPaletteBall(first)
        XCTAssertEqual(c.currentTarget, first); XCTAssertEqual(host.selectedTargetKey, first)
        XCTAssertEqual(host.selectedPocketIndex, -1); XCTAssertEqual(c.planningStep, .pocket1)
        XCTAssertFalse(c.requestStrike())
        XCTAssertFalse(c.selectContinuationBall(try XCTUnwrap(c.continuationKeys.first)))
        c.saveCheckpoint()
        let restoredHost = PositionPlayViewModel(); restoredHost.setupScene(loadsDefaultLayout: false)
        defer { restoredHost.suspendAuthoringActivity() }
        let restored = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        restored.attach(to: restoredHost)
        XCTAssertEqual(restored.currentTarget, first); XCTAssertEqual(restoredHost.selectedPocketIndex, -1)
        XCTAssertEqual(restored.planningStep, .pocket1)
        restored.selectPlanningPocket(4)
        XCTAssertEqual(restored.planningStep, .ball2)
        XCTAssertEqual(restored.resultNotice, restored.planningStepPrompt)
        let chosen = restored.currentSelection
        restoredHost.refreshLegalAimSelection()
        restoredHost.setPreferredAimMode(.free); restoredHost.setPreferredAimMode(.pocket)
        XCTAssertEqual(restoredHost.selectedPocketIndex, 4); XCTAssertEqual(restored.currentSelection, chosen)
        for _ in 0..<200 where restoredHost.isComputing { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertFalse(restoredHost.isComputing)
        restored.saveCheckpoint()
        XCTAssertNil(restored.checkpointError)
        let finalHost = PositionPlayViewModel(); finalHost.setupScene(loadsDefaultLayout: false)
        defer { finalHost.suspendAuthoringActivity() }
        let final = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        final.attach(to: finalHost)
        XCTAssertEqual(final.currentSelection, chosen); XCTAssertEqual(finalHost.selectedPocketIndex, 4)
        final.restart()
        XCTAssertNil(final.currentTarget); XCTAssertNil(finalHost.selectedTargetKey)
        XCTAssertEqual(finalHost.selectedPocketIndex, -1); XCTAssertEqual(final.planningStep, .ball1)
        XCTAssertTrue(final.canPlaceCue)
    }

    func testLegalMultiPotRemovingPlannedNextBallReopensSelection() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight
        let host = PositionPlayViewModel(); host.setupScene(loadsDefaultLayout: false)
        defer { host.suspendAuthoringActivity() }
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.attach(to: host); try chooseOpening(c)
        let first = try XCTUnwrap(c.currentTarget), second = try XCTUnwrap(c.continuationKeys.first)
        XCTAssertTrue(c.selectContinuationBall(second)); XCTAssertTrue(c.selectContinuationPocket(4))
        XCTAssertTrue(c.selectPlanningBall(try XCTUnwrap(c.thirdKeys.first)))
        c.prepareShot()
        var prediction = ShotPrediction(); prediction.termination = .settled
        prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName))]
        prediction.pocketedBalls = [ShotInput.targetBallName, second]
        c.settle(.init(before: try XCTUnwrap(c.rack?.board), shot: .init(targetKey: first, pocket: "topLeft", velocity: 2), prediction: prediction))
        XCTAssertNil(c.failure); XCTAssertTrue(c.advancePlannedAim())
        XCTAssertEqual(host.nextObservationShot?(), .hold)
        XCTAssertNil(c.currentTarget); XCTAssertNil(host.selectedTargetKey)
        XCTAssertEqual(host.selectedPocketIndex, -1); XCTAssertNil(host.practiceLockedPocket)
        XCTAssertEqual(c.planningStep, .ball1); XCTAssertFalse(c.requestStrike())
        XCTAssertFalse(c.canPlaceCue)
        XCTAssertTrue(c.selectPlanningBall(try XCTUnwrap(c.legalKeys.first)))
        c.selectPlanningPocket(2)
        XCTAssertEqual(c.planningStep, .ball2)
    }

    func testLegacyOpeningDropsRecommendationButKeepsExistingPlan() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.start(config)
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("multiBall-tests-" + (try XCTUnwrap(defaults.string(forKey: "multiBall.testCheckpointID"))))
        let store = TrainingCheckpointStore<MultiBallPracticeController.Checkpoint>(project: .multiBall,
            owner: CurrentOwnerContext.shared.ownerKey, root: root)
        var legacy = try XCTUnwrap(store.latest(where: { _ in true }))
        let colors = c.legalKeys.sorted()
        legacy.target = colors[0]; legacy.pocket = 2; legacy.step = .ball2
        legacy.currentSelection = nil
        legacy.input = .init(preference: "pocket", mode: "pocket", target: colors[0], pocket: 2,
            direction: nil, velocity: 2, spinX: 0, spinY: 0)
        try store.save(legacy, id: legacy.runID)
        let host = PositionPlayViewModel(); host.setupScene(loadsDefaultLayout: false)
        defer { host.suspendAuthoringActivity() }
        let reopened = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        reopened.attach(to: host)
        XCTAssertNil(reopened.currentTarget); XCTAssertNil(host.selectedTargetKey)
        XCTAssertEqual(host.selectedPocketIndex, -1); XCTAssertEqual(reopened.planningStep, .ball1)
        legacy.plan = .init(current: colors[0], next: colors[1], pocket: 4, third: colors[2])
        legacy.next = colors[1]; legacy.third = colors[2]; legacy.step = .ball3
        legacy.hasStruck = true; legacy.lockedPocket = 2
        try store.save(legacy, id: legacy.runID)
        let plannedHost = PositionPlayViewModel(); plannedHost.setupScene(loadsDefaultLayout: false)
        defer { plannedHost.suspendAuthoringActivity() }
        let planned = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        planned.attach(to: plannedHost)
        XCTAssertEqual(planned.currentTarget, colors[0]); XCTAssertEqual(plannedHost.selectedPocketIndex, 2)
        XCTAssertEqual(planned.plan, legacy.plan); XCTAssertTrue(planned.requestStrike())
        XCTAssertNil(plannedHost.practiceLockedTarget); XCTAssertNil(plannedHost.practiceLockedPocket)
        for step in [PlanThreeRole.pocket2, .ball2, .pocket1, .ball1] {
            planned.goToPreviousStep(); XCTAssertEqual(planned.planningStep, step)
        }
        planned.selectPaletteBall(colors[1])
        XCTAssertEqual(planned.currentTarget, colors[1]); XCTAssertNil(planned.plan)
        XCTAssertEqual(plannedHost.selectedPocketIndex, -1)
        // Old final-ball saves could point at a now nonexistent second-ball step.
        legacy.remaining = ["_8"]; legacy.target = "_8"; legacy.pocket = 2
        legacy.plan = nil; legacy.next = nil; legacy.third = nil; legacy.input = nil
        legacy.step = .ball2
        try store.save(legacy, id: legacy.runID)
        let finalHost = PositionPlayViewModel(); finalHost.setupScene(loadsDefaultLayout: false)
        defer { finalHost.suspendAuthoringActivity() }
        let finalBall = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        finalBall.attach(to: finalHost)
        XCTAssertEqual(finalBall.planningStep, .pocket1)
        finalBall.goToPreviousStep(); XCTAssertEqual(finalBall.planningStep, .ball1)
        finalBall.selectPaletteBall("_8"); XCTAssertEqual(finalBall.planningStep, .pocket1)
        finalBall.selectPlanningPocket(4)
        XCTAssertEqual(finalHost.selectedPocketIndex, 4)
    }

    func testChangingOpeningBallClearsItsPocketAndLaterPlan() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight
        let host = PositionPlayViewModel(); host.setupScene(loadsDefaultLayout: false)
        defer { host.suspendAuthoringActivity() }
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.attach(to: host); try chooseOpening(c)
        let second = try XCTUnwrap(c.continuationKeys.first)
        XCTAssertTrue(c.selectContinuationBall(second)); XCTAssertTrue(c.selectContinuationPocket(4))
        XCTAssertTrue(c.selectPlanningBall(try XCTUnwrap(c.thirdKeys.first)))
        XCTAssertTrue(c.requestStrike())
        c.selectRole(0); XCTAssertTrue(c.selectPlanningBall(second))
        XCTAssertEqual(c.currentTarget, second); XCTAssertNil(c.currentSelection.pocket)
        XCTAssertEqual(host.selectedPocketIndex, -1); XCTAssertNil(c.plan)
        XCTAssertNil(c.draftNextKey); XCTAssertNil(c.thirdKey); XCTAssertFalse(c.requestStrike())
    }

    func testRotationOpeningFixesOnlyBallAndKeepsIndependentRecommendations() throws {
        let host = PositionPlayViewModel()
        host.scene.configureShotAwareCamera()
        host.setupScene(loadsDefaultLayout: false)
        host.enablePlayerCameraControls(policy: .p01Replayable)
        let rig = try XCTUnwrap(host.scene.cameraRig)
        rig.viewportSize = CGSize(width: 874, height: 402)
        defer { host.suspendAuthoringActivity() }
        var config = MultiBallConfiguration()
        config.game = .rotation
        config.positionMode = .planned
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.premiumProvider = { true } // Multiple racks in one day. Free quota has a dedicated test.
        c.attach(to: host)
        XCTAssertNil(c.checkpointError)
        XCTAssertEqual(c.configuration.game, .rotation)
        XCTAssertEqual(c.currentTarget, "_1"); XCTAssertEqual(host.selectedTargetKey, "_1")
        XCTAssertEqual(host.selectedPocketIndex, -1); XCTAssertEqual(c.planningStep, .pocket1)
        XCTAssertEqual(c.draftNextKey, "_2"); XCTAssertFalse(c.requestStrike())
        let rackBoard = host.currentSnapshot().onTable.mapValues { SIMD2($0.x, $0.y) }
        ShotPlayCamera.setMode(.perspective3D, on: host)
        XCTAssertTrue(host.requestPlayerView(.firstPerson, animated: false))
        XCTAssertTrue(host.requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true))
        XCTAssertFalse(host.selectTarget(key: "_2"))
        XCTAssertEqual(c.planningStep, .pocket1)
        XCTAssertEqual(c.currentTarget, "_1")
        XCTAssertEqual(c.draftNextKey, "_2")
        XCTAssertEqual(host.currentSnapshot().onTable.mapValues { SIMD2($0.x, $0.y) }, rackBoard)
        XCTAssertFalse(c.requestStrike())
        XCTAssertFalse(c.selectContinuationPocket(4))
        c.selectPlanningPocket(2)
        XCTAssertEqual(c.planningStep, .pocket2); XCTAssertTrue(c.selectContinuationPocket(4))
        XCTAssertTrue(c.requestStrike())
        config.positionMode = .independent
        c.start(config)
        XCTAssertFalse(host.practiceRequiresExplicitAim); XCTAssertNotNil(host.selectedTargetKey)
    }

    private let suite = "MultiBallPracticeTests.\(UUID())"
    private var defaults: UserDefaults { UserDefaults(suiteName: suite)! }
    override func tearDown() { defaults.removePersistentDomain(forName: suite) }
    func testSupportedCountsAndPreferencesRejectLegacySevenEight() throws {
        XCTAssertEqual(MultiBallConfiguration.rotationCounts, [4, 5, 6, 9])
        let name = "MultiBallTests.\(UUID())"
        let store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        var config = MultiBallConfiguration(); config.rotationCount = 7
        store.set(try JSONEncoder().encode(config), forKey: "multiBall.configuration.v1")
        XCTAssertEqual(MultiBallConfiguration.load(defaults: store), .init())
        config = .init(); config.game = .chineseEight; config.ownCount = 8; config.randomOpponents = true
        config.save(defaults: store)
        XCTAssertEqual(MultiBallConfiguration.load(defaults: store), config)
    }
    func testChineseRandomDeletionPreservesCoordinatesAndBothGroups() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight
        let rack = try MultiBallBank.shared.draw(configuration: config, excluding: nil)
        let url = try XCTUnwrap(Bundle.main.url(forResource: "bank-15", withExtension: "json", subdirectory: "MultiBallBank"))
        let bank = try JSONDecoder().decode(MultiBallBank.Envelope.self, from: Data(contentsOf: url))
        let base = try XCTUnwrap(bank.boards.first(where: { $0.id == rack.sourceID }))
        var random = SystemRandomNumberGenerator(), groups = Set<Bool>(), opponentCounts = Set<Int>(), variants = Set<Set<String>>()
        for count in 4...8 {
            config.ownCount = count
            for randomOpponents in [false, true] {
                config.randomOpponents = randomOpponents
                for _ in 0..<100 {
                    let value = MultiBallRack.make(base: base, configuration: config, using: &random)
                    XCTAssertEqual(value.ownKeys.count, count)
                    XCTAssertTrue(value.ownKeys.contains("_8"))
                    XCTAssertTrue(value.ownKeys.isDisjoint(with: value.opponentKeys))
                    XCTAssertEqual(value.board.onTable.count, count + value.opponentKeys.count + 1)
                    XCTAssertTrue(randomOpponents ? (1...7).contains(value.opponentKeys.count) : value.opponentKeys.isEmpty)
                    let solid = value.ownKeys.subtracting(["_8"]).allSatisfy { Int($0.dropFirst())! < 8 }
                    groups.insert(solid)
                    XCTAssertTrue(value.ownKeys.subtracting(["_8"]).allSatisfy { (Int($0.dropFirst())! < 8) == solid })
                    XCTAssertTrue(value.opponentKeys.allSatisfy { (Int($0.dropFirst())! < 8) != solid })
                    for key in value.paletteKeys {
                        XCTAssertEqual(value.board.onTable[key]?.x, base.balls[key]?[0])
                        XCTAssertEqual(value.board.onTable[key]?.y, base.balls[key]?[1])
                    }
                    let cue = try XCTUnwrap(value.board.onTable[PositionPlayBall.cueKey])
                    XCTAssertTrue(value.board.onTable.filter { $0.key != PositionPlayBall.cueKey }.values.allSatisfy { hypot($0.x-cue.x, $0.y-cue.y) > 0.0225 })
                    if randomOpponents { opponentCounts.insert(value.opponentKeys.count) }
                    variants.insert(value.ownKeys.union(value.opponentKeys))
                }
            }
        }
        XCTAssertEqual(groups.count, 2); XCTAssertEqual(opponentCounts, Set(1...7)); XCTAssertGreaterThan(variants.count, 20)
    }
    func testEveryRotationBankLoadsAndNextAvoidsImmediateRepeat() throws {
        var config = MultiBallConfiguration()
        for count in MultiBallConfiguration.rotationCounts {
            config.rotationCount = count
            let first = try MultiBallBank.shared.draw(configuration: config, excluding: nil)
            let second = try MultiBallBank.shared.draw(configuration: config, excluding: first.sourceID)
            XCTAssertNotEqual(first.sourceID, second.sourceID)
            XCTAssertEqual(first.ownKeys, Set(MultiBallConfiguration.numbers(count).map { "_\($0)" }))
            XCTAssertTrue(first.opponentKeys.isEmpty)
        }
    }
    func testRotationRequiresOrderButAllowsOtherCollisions() {
        XCTAssertEqual(MultiBallRuling.judge(game: .rotation, remaining: ["_1", "_2"], first: "_1", potted: ["_1"], complete: true), .continued(["_2"]))
        for (first, pots) in [("_2", Set(["_1"])), ("_1", Set(["_2"])), ("_1", Set(["_1", "_2"])), ("_1", Set<String>())] {
            if case .continued = MultiBallRuling.judge(game: .rotation, remaining: ["_1", "_2"], first: first, potted: pots, complete: true) { XCTFail("Out-of-order stroke accepted") }
        }
        XCTAssertEqual(MultiBallRuling.judge(game: .rotation, remaining: ["_9"], first: "_9", potted: ["_9"], complete: true), .continued([]))
    }
    func testChineseGroupBlackEightAndScratchPriority() {
        let own: Set<String> = ["_1", "_3", "_8"]
        XCTAssertEqual(MultiBallRuling.judge(game: .chineseEight, remaining: own, first: "_3", potted: ["_1", "_3", "_12"], complete: true), .continued(["_8"]))
        XCTAssertEqual(MultiBallRuling.judge(game: .chineseEight, remaining: ["_8"], first: "_8", potted: ["_8"], complete: true), .continued([]))
        for (remaining, first, pots, complete) in [(own, "_12", Set(["_1"]), true), (own, "_1", Set(["_12"]), true), (Set(["_1", "_8"]), "_1", Set(["_1", "_8"]), true), (Set(["_8"]), "_8", Set(["_8", PositionPlayBall.cueKey]), true), (own, "_1", Set(["_1"]), false)] {
            if case .continued = MultiBallRuling.judge(game: .chineseEight, remaining: remaining, first: first, potted: pots, complete: complete) { XCTFail("Illegal stroke accepted") }
        }
    }
    func testRestartFreezesActualSubsetAndLayoutIdentity() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight; config.randomOpponents = true
        let controller = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        controller.premiumProvider = { true } // Multiple racks in one day. Free quota has a dedicated test.
        controller.start(config)
        let rack = try XCTUnwrap(controller.rack)
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        let before = try encoder.encode(rack)
        for _ in 0..<5 { controller.restart(); XCTAssertEqual(try encoder.encode(controller.rack), before); XCTAssertTrue(controller.canPlaceCue) }
        controller.nextRack(); XCTAssertNotEqual(controller.rack?.sourceID, rack.sourceID)
        XCTAssertTrue(FreeControlCatalog.ids(page: .multiBallPractice, mode: .twoD).contains("multiBall.restart"))
        XCTAssertFalse(FreeControlCatalog.ids(page: .snakePractice, mode: .twoD).contains("multiBall.restart"))
    }
    func testCommittedFactsMapPocketAliasesAndIgnoreDuplicateCallbacks() throws {
        var config = MultiBallConfiguration(); config.positionMode = .independent
        let controller = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        controller.start(config)
        let board = try XCTUnwrap(controller.rack?.board)
        for (index, n) in [1, 2, 3, 9].enumerated() {
            controller.prepareShot()
            var prediction = ShotPrediction(); prediction.termination = .settled
            prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName)),
                                 .init(time: 1, kind: .ballBall(ballA: ShotInput.targetBallName, ballB: "_4"))]
            prediction.pocketedBalls = [ShotInput.targetBallName]
            let solved = PositionPlayViewModel.SolvedShot(before: board,
                shot: .init(targetKey: "_\(n)", pocket: "topLeft", velocity: 2), prediction: prediction)
            controller.settle(solved)
            let remaining = controller.remaining
            controller.settle(solved)
            XCTAssertEqual(controller.remaining, remaining)
            XCTAssertEqual(remaining.count, 3-index)
            XCTAssertFalse(controller.canPlaceCue)
        }
        XCTAssertTrue(controller.isComplete); XCTAssertFalse(controller.canStrike)
        controller.restart(); XCTAssertTrue(controller.canPlaceCue); XCTAssertEqual(controller.remaining.count, 4)
        controller.finishAttempt(reason: "退出")
    }
    func testFreeAimKeysAndLateScratchAreAuthoritative() {
        var prediction = ShotPrediction(); prediction.termination = .settled
        prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: "_2"))]
        prediction.pocketedBalls = ["_2"]
        let shot = PlannedShot(targetKey: "", pocket: "", velocity: 1.5, freeAim: .init(x: 1, y: 0))
        let solved = PositionPlayViewModel.SolvedShot(before: .init(onTable: [:]), shot: shot, prediction: prediction)
        XCTAssertEqual(MultiBallRuling.judge(game: .rotation, remaining: ["_2", "_3"], solved: solved), .continued(["_3"]))
        prediction.pocketedBalls.append(ShotInput.cueBallName)
        XCTAssertEqual(MultiBallRuling.judge(game: .rotation, remaining: ["_2", "_3"], solved: .init(before: solved.before, shot: shot, prediction: prediction)), .failed("母球落袋"))
    }

    private func limiter() -> AngleUsageLimiter { AngleUsageLimiter(defaults: defaults, namespace: "multi", limit: TrainingProject.multiBall.freeDailyLimit) }
    func testSharedQuotaAcrossGamesCountsAndRelaunch() throws {
        let usage = limiter()
        let c = MultiBallPracticeController(defaults: defaults, limiter: usage)
        c.start(.init()); XCTAssertEqual(usage.questionsUsedToday, 1)
        c.restart(); c.restart(); XCTAssertEqual(usage.questionsUsedToday, 1)
        var config = MultiBallConfiguration(); config.rotationCount = 9; config.positionMode = .independent
        c.start(config); XCTAssertTrue(c.showDailyLimit); XCTAssertEqual(usage.questionsUsedToday, 1)
        config.game = .chineseEight; config.ownCount = 8
        c.start(config); XCTAssertTrue(c.showDailyLimit); XCTAssertEqual(usage.questionsUsedToday, 1)
        let last = try XCTUnwrap(c.rack?.sourceID)
        c.nextRack(); XCTAssertTrue(c.showDailyLimit); XCTAssertEqual(c.rack?.sourceID, last)
        c.restart(); XCTAssertTrue(c.canStrike)
        let restored = limiter()
        let next = MultiBallPracticeController(defaults: defaults, limiter: restored)
        next.start(.init()); XCTAssertTrue(next.showDailyLimit); XCTAssertNil(next.rack)
        XCTAssertEqual(restored.remainingToday, 0)
        XCTAssertEqual(AngleUsageLimiter(defaults: defaults, namespace: "unrelated").remainingToday, 20)
    }
    func testProAccessAndFixedSessionBoundary() throws {
        let usage = limiter()
        for is3D in [false, true] {
            var config = MultiBallConfiguration(); config.freePractice = true
            let c = MultiBallPracticeController(configuration: config, defaults: defaults, is3D: is3D, limiter: usage)
            c.start(config); XCTAssertTrue(c.showUpgrade); XCTAssertNil(c.rack)
            var premium = true; c.premiumProvider = { premium }
            c.start(config)
            for _ in 0..<6 { c.nextRack() }
            XCTAssertEqual(c.questionNumber, 7); XCTAssertEqual(usage.questionsUsedToday, 0)
            premium = false
            XCTAssertFalse(c.canStrike); XCTAssertFalse(c.canPlaceCue)
            let id = c.rack?.sourceID; c.nextRack(); XCTAssertEqual(c.rack?.sourceID, id)
        }
        let c = MultiBallPracticeController(defaults: defaults, limiter: usage)
        c.premiumProvider = { true }; c.start(.init()); c.nextRack(); c.nextRack()
        XCTAssertEqual(c.questionNumber, 3); XCTAssertFalse(c.showSessionEnd)
        c.nextRack(); XCTAssertEqual(c.questionNumber, 4); XCTAssertFalse(c.showSessionEnd)
        c.nextRack(); XCTAssertEqual(c.questionNumber, 5)
        let id = c.rack?.sourceID; c.nextRack()
        XCTAssertTrue(c.showSessionEnd); XCTAssertEqual(c.questionNumber, 5); XCTAssertEqual(c.rack?.sourceID, id)
        c.start(.init()); XCTAssertEqual(c.questionNumber, 1); XCTAssertFalse(c.showSessionEnd)
        XCTAssertEqual(TablePreferencePage.multiBallPractice.fixedControlLayoutMode, .twoD)
        XCTAssertEqual(TablePreferencePage.multiBallPractice3D.fixedControlLayoutMode, .threeD)
        XCTAssertTrue(TablePreferencePage.multiBallPractice.fields.contains(.view3D))
        XCTAssertTrue(FreeControlCatalog.ids(page: .multiBallPractice3D, mode: .threeD).contains("multiBall.restart"))
        XCTAssertFalse(AngleRoute.multiBallPractice.requiresPremium)
        XCTAssertFalse(AngleRoute.multiBallPractice3D.requiresPremium)
    }
    func testOldThreeRackCheckpointKeepsCompletionAndActiveRoundContinuesToFive() throws {
        let c = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        c.premiumProvider = { true }; c.start(.init()); c.nextRack(); c.nextRack()
        let sourceID = c.rack?.sourceID
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("multiBall-tests-" + (try XCTUnwrap(defaults.string(forKey: "multiBall.testCheckpointID"))))
        let files = try XCTUnwrap(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "json" }
        let file = try XCTUnwrap(files.first)
        var envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        var value = try XCTUnwrap(envelope["value"] as? [String: Any])
        XCTAssertEqual(value["questionNumber"] as? Int, 3)
        for ended in [true, false] {
            value["ended"] = ended; envelope["value"] = value
            try JSONSerialization.data(withJSONObject: envelope).write(to: file, options: .atomic)
            let host = PositionPlayViewModel(); host.setupScene(loadsDefaultLayout: false)
            defer { host.suspendAuthoringActivity() }
            let restored = MultiBallPracticeController(defaults: defaults, limiter: limiter())
            restored.premiumProvider = { true }; restored.attach(to: host)
            XCTAssertEqual(restored.rack?.sourceID, sourceID)
            XCTAssertEqual(restored.questionNumber, 3)
            XCTAssertEqual(restored.showSessionEnd, ended)
            if ended {
                XCTAssertEqual(restored.sessionEndMessage, "已练习3局。")
                restored.nextRack(); XCTAssertEqual(restored.questionNumber, 3)
                XCTAssertEqual(restored.rack?.sourceID, sourceID)
            }
            else {
                restored.nextRack(); XCTAssertEqual(restored.questionNumber, 4)
                XCTAssertFalse(restored.showSessionEnd)
                restored.nextRack(); restored.nextRack()
                XCTAssertTrue(restored.showSessionEnd); XCTAssertEqual(restored.sessionEndMessage, "已练习5局。")
            }
        }
    }

    func testDailyRolloverAndLegacyConfigurationIsolation() throws {
        var date = Date(timeIntervalSince1970: 1800000000)
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let usage = AngleUsageLimiter(defaults: defaults, now: { date }, calendar: { calendar }, namespace: "rollover", limit: TrainingProject.multiBall.freeDailyLimit)
        for _ in 0..<3 { usage.recordQuestion() }
        XCTAssertTrue(usage.isLimitReached)
        date.addTimeInterval(86400); usage.refreshDay(); XCTAssertEqual(usage.remainingToday, 1)
        let legacy = Data(#"{"game":"rotation","rotationCount":4,"ownCount":4,"randomOpponents":false}"#.utf8)
        let config = try JSONDecoder().decode(MultiBallConfiguration.self, from: legacy)
        XCTAssertFalse(config.freePractice)
        var other = config; other.rotationCount = 9; other.freePractice = true
        config.save(defaults: defaults); other.save(defaults: defaults, is3D: true)
        XCTAssertEqual(MultiBallConfiguration.load(defaults: defaults), other)
        XCTAssertEqual(MultiBallConfiguration.load(defaults: defaults, is3D: true), other)
        let preferences = TablePreferencesStore(defaults: defaults)
        preferences.apply(.grid, value: 1, to: .multiBallPractice)
        preferences.apply(.transparency, value: 0.8, to: .multiBallPractice3D)
        let restored = TablePreferencesStore(defaults: defaults)
        XCTAssertTrue(restored.snapshot(for: .multiBallPractice).enabled(.grid))
        XCTAssertFalse(restored.snapshot(for: .multiBallPractice3D).enabled(.grid))
        XCTAssertEqual(restored.snapshot(for: .multiBallPractice3D)[.transparency], 0.8)
        XCTAssertEqual(restored.snapshot(for: .multiBallPractice)[.transparency], 0.5)
    }

    func testPlanningDefaultLegacyMigrationAndModePersistence() throws {
        XCTAssertEqual(MultiBallConfiguration().positionMode, .planned)
        let legacy = Data(#"{"game":"rotation","rotationCount":6,"ownCount":4,"randomOpponents":false}"#.utf8)
        let migrated = try JSONDecoder().decode(MultiBallConfiguration.self, from: legacy)
        XCTAssertEqual(migrated.positionMode, .planned)
        XCTAssertEqual(migrated.rotationCount, 6)
        var independent = migrated; independent.positionMode = .independent
        independent.save(defaults: defaults)
        migrated.save(defaults: defaults, is3D: true)
        XCTAssertEqual(MultiBallConfiguration.load(defaults: defaults).positionMode, .planned)
        XCTAssertEqual(MultiBallConfiguration.load(defaults: defaults, is3D: true).positionMode, .planned)
    }

    func testPlanningRotationRequiresOpeningPocketThenScoresNMinusOneStrokes() throws {
        let c = MultiBallPracticeController(configuration: .init(), defaults: defaults, limiter: limiter())
        c.start(.init())
        try chooseOpening(c)
        let board = try XCTUnwrap(c.rack?.board)
        for (index, number) in [1, 2, 3, 9].enumerated() {
            if index < 3 {
                XCTAssertTrue(c.canStrike)
                XCTAssertFalse(c.requestStrike())
                XCTAssertEqual(c.hasStruck, index > 0)
                XCTAssertEqual(c.scores.count, index)
                c.beginPlanning()
                XCTAssertEqual(c.draftNextKey, "_\([2,3,9][index])")
                XCTAssertFalse(c.selectContinuationBall("_9"))
                XCTAssertFalse(c.selectContinuationPocket(6))
                XCTAssertTrue(c.selectContinuationPocket(4))
            } else {
                XCTAssertFalse(c.needsContinuation)
                XCTAssertEqual(c.planningStep, .pocket1)
                XCTAssertFalse(c.canGoToPreviousStep)
                c.selectPlanningPocket(2)
                XCTAssertEqual(c.currentSelection.pocket, 2)
                XCTAssertEqual(c.scores.count, 3)
            }
            XCTAssertTrue(c.canStrike)
            c.prepareShot()
            var prediction = ShotPrediction(); prediction.termination = .settled
            prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName))]
            prediction.pocketedBalls = [ShotInput.targetBallName]
            prediction.finalPositions = [ShotInput.cueBallName: SCNVector3(0.013719136,0,0.32729938)]
            if let plan = c.plan {
                prediction.finalPositions[plan.next] = SCNVector3(0.070555556,0,-0.30966049)
                if let third = plan.third { prediction.finalPositions[third] = SCNVector3(-1.13280864,0,0.2841821) }
            }
            let solved = PositionPlayViewModel.SolvedShot(before: board,
                shot: .init(targetKey: "_\(number)", pocket: "topLeft", velocity: 2), prediction: prediction)
            c.settle(solved); c.settle(solved)
            if index == 0 {
                let frozen = c.scores
                c.undo()
                XCTAssertTrue(c.scores.isEmpty)
                XCTAssertEqual(c.plan?.pocket, 4)
                XCTAssertEqual(c.plan?.third, "_3")
                c.prepareShot(); c.settle(solved)
                XCTAssertEqual(c.scores, frozen)
            }
            XCTAssertEqual(c.scores.count, min(index + 1, 3))
            if index < 3 {
                let score = try XCTUnwrap(c.scores.last)
                XCTAssertGreaterThan(score.value, 0)
                if index < 2 {
                    XCTAssertLessThan(try XCTUnwrap(score.direction).coefficient, 0.8)
                } else {
                    XCTAssertNil(score.direction)
                    XCTAssertEqual(score.value, try XCTUnwrap(score.comfort).total)
                }
            }
        }
        XCTAssertTrue(c.isComplete)
        XCTAssertEqual(c.scores.count, 3)
        XCTAssertEqual(c.averageScore!, c.scores.map(\.value).reduce(0,+)/3, accuracy: 1e-10)
        XCTAssertTrue(c.completionSummary.contains("平均走位"))
        c.restart(); XCTAssertTrue(c.scores.isEmpty); XCTAssertNil(c.plan)
    }

    func testChinesePlanningExcludesCurrentOpponentsAndEarlyBlack() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight; config.randomOpponents = true
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.start(config); try chooseOpening(c); c.beginPlanning()
        XCTAssertNil(c.draftNextKey)
        XCTAssertFalse(c.selectContinuationPocket(0))
        XCTAssertFalse(c.selectContinuationBall(try XCTUnwrap(c.currentTarget)))
        XCTAssertFalse(c.selectContinuationBall("_8"))
        for key in try XCTUnwrap(c.rack).opponentKeys { XCTAssertFalse(c.selectContinuationBall(key)) }
        let next = try XCTUnwrap(c.continuationKeys.first)
        XCTAssertTrue(c.selectContinuationBall(next)); XCTAssertTrue(c.selectContinuationPocket(0))
        XCTAssertEqual(c.plan?.next, next); XCTAssertTrue(c.canStrike)
        XCTAssertFalse(c.requestStrike())
        let third = try XCTUnwrap(c.thirdKeys.first)
        XCTAssertNotEqual(third, next); XCTAssertNotEqual(third, c.currentTarget)
        XCTAssertTrue(c.selectPlanningBall(third))
        XCTAssertTrue(c.requestStrike())
        XCTAssertEqual(c.plan?.third, third)
    }

    func testPreviousStepNavigatesDraftRatherThanClickHistory() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.start(config)
        try chooseOpening(c)
        let second = try XCTUnwrap(c.continuationKeys.first)
        XCTAssertTrue(c.selectContinuationBall(second))
        XCTAssertEqual(c.planningStep, .pocket2)
        for pocket in [0, 2, 4] { XCTAssertTrue(c.selectContinuationPocket(pocket)) }
        let third = try XCTUnwrap(c.thirdKeys.first)
        XCTAssertTrue(c.selectPlanningBall(third))
        var plan = c.plan
        plan?.third = nil
        for expected in [PlanThreeRole.pocket2, .ball2, .pocket1, .ball1] {
            XCTAssertTrue(c.canGoToPreviousStep)
            c.goToPreviousStep()
            XCTAssertEqual(c.planningStep, expected)
            XCTAssertEqual(c.plan, expected == .pocket2 ? plan : nil)
            XCTAssertEqual(c.draftNextKey, expected.rawValue >= PlanThreeRole.ball2.rawValue ? second : nil)
            XCTAssertNil(c.thirdKey)
            if expected == .ball1 { XCTAssertNil(c.currentSelection.pocket) }
        }
        XCTAssertFalse(c.canGoToPreviousStep)
        c.goToPreviousStep(); XCTAssertEqual(c.planningStep, .ball1)
    }

    func testPreviousSecondPocketRequiresThirdBallSelectionAgain() throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.start(config)
        try chooseOpening(c)
        let current = c.currentSelection
        let second = try XCTUnwrap(c.continuationKeys.first)
        XCTAssertTrue(c.selectContinuationBall(second))
        XCTAssertTrue(c.selectContinuationPocket(2))
        let third = try XCTUnwrap(c.thirdKeys.first)
        XCTAssertTrue(c.selectPlanningBall(third))
        XCTAssertTrue(c.requestStrike())

        c.goToPreviousStep()
        XCTAssertEqual(c.planningStep, .pocket2)
        XCTAssertEqual(c.currentSelection, current)
        XCTAssertEqual(c.draftNextKey, second)
        XCTAssertNil(c.thirdKey); XCTAssertNil(c.plan?.third)
        XCTAssertNil(c.paletteRoleDescription(third))
        XCTAssertFalse(c.hasValidPlan)

        // Even choosing the same pocket must not restore the old third ball.
        XCTAssertTrue(c.selectContinuationPocket(2))
        XCTAssertEqual(c.planningStep, .ball3)
        XCTAssertNil(c.thirdKey); XCTAssertNil(c.plan?.third)
        XCTAssertFalse(c.requestStrike())
        XCTAssertEqual(c.resultNotice, "请选择第三颗球")
        c.selectPaletteBall(third)
        XCTAssertEqual(c.thirdKey, third); XCTAssertEqual(c.plan?.third, third)
        XCTAssertTrue(c.requestStrike())
    }

    func testBackToFirstPocketClearsLaterRolesAndPersistsWithoutMovingBalls() async throws {
        for game in [MultiBallConfiguration.Game.chineseEight, .rotation] {
            var config = MultiBallConfiguration(); config.game = game
            let host = PositionPlayViewModel(); host.setupScene(loadsDefaultLayout: false)
            defer { host.suspendAuthoringActivity() }
            let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
            c.premiumProvider = { true } // Multiple racks in one day. Free quota has a dedicated test.
            c.attach(to: host); c.start(config)
            try chooseOpening(c)
            let current = c.currentSelection
            if game == .chineseEight {
                XCTAssertTrue(c.selectContinuationBall(try XCTUnwrap(c.continuationKeys.first)))
            }
            XCTAssertTrue(c.selectContinuationPocket(2))
            if game == .chineseEight {
                XCTAssertTrue(c.selectPlanningBall(try XCTUnwrap(c.thirdKeys.first)))
            }
            XCTAssertTrue(c.hasValidPlan)
            let positions = host.scene.allBallNodes.mapValues(\.position)
            let remaining = c.remaining
            while c.planningStep != .pocket1 { c.goToPreviousStep() }
            XCTAssertEqual(c.currentSelection, current)
            XCTAssertNil(c.plan); XCTAssertNil(c.draftNextKey); XCTAssertNil(c.thirdKey)
            XCTAssertNil(host.continuationPocketIndex)
            XCTAssertFalse(c.hasValidPlan)
            if game == .rotation {
                XCTAssertFalse(c.requestStrike())
                XCTAssertEqual(c.planningStep, .pocket1, "Fixed ball order cannot enter a manual ball-selection step")
            }
            let rings = host.scene.rootNode.childNodes.filter { $0.name?.hasPrefix("multiBall.planningRing.") == true }
            XCTAssertEqual(rings.map(\.name), ["multiBall.planningRing.0"])
            XCTAssertFalse(host.scene.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
                .contains { [.continuationTarget, .practiceBoth].contains($0.style) })
            XCTAssertEqual(c.remaining, remaining)
            for (key, point) in positions {
                let node = try XCTUnwrap(host.scene.allBallNodes[key])
                XCTAssertEqual(node.position.x, point.x); XCTAssertEqual(node.position.z, point.z)
            }
            for _ in 0..<200 where host.isComputing { try await Task.sleep(for: .milliseconds(100)) }
            XCTAssertFalse(host.isComputing)
            c.saveCheckpoint(); XCTAssertNil(c.checkpointError)
            let restoredHost = PositionPlayViewModel(); restoredHost.setupScene(loadsDefaultLayout: false)
            defer { restoredHost.suspendAuthoringActivity() }
            let restored = MultiBallPracticeController(defaults: defaults, limiter: limiter())
            restored.premiumProvider = { true } // Multiple racks in one day. Free quota has a dedicated test.
            restored.attach(to: restoredHost)
            XCTAssertEqual(restored.planningStep, .pocket1)
            XCTAssertEqual(restored.currentSelection, current)
            XCTAssertNil(restored.plan); XCTAssertNil(restored.draftNextKey); XCTAssertNil(restored.thirdKey)
            restored.selectPlanningPocket(try XCTUnwrap(current.pocket))
            XCTAssertNil(restored.plan, "Reconfirming the same first pocket cannot restore the second pocket")
            if game == .chineseEight {
                XCTAssertNil(restored.draftNextKey); XCTAssertNil(restored.thirdKey)
                XCTAssertEqual(restored.planningStep, .ball2)
            } else {
                XCTAssertEqual(restored.draftNextKey, restored.continuationKeys.first)
                XCTAssertEqual(restored.thirdKey, restored.thirdKeys.first)
                XCTAssertEqual(restored.planningStep, .pocket2)
            }
            XCTAssertFalse(restored.requestStrike())
            c.finishAttempt(reason: "test")
        }
    }

    func testChineseOwnershipStaysFixedWithNoOpponentsAndAfterClearingOwnColors() throws {
        for opponents in [false, true] {
            var config = MultiBallConfiguration(); config.game = .chineseEight
            config.positionMode = .independent; config.randomOpponents = opponents
            let vm = PositionPlayViewModel(); vm.setupScene(loadsDefaultLayout: false)
            let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
            c.attach(to: vm)
            let rack = try XCTUnwrap(c.rack), colors = rack.ownKeys.subtracting(["_8"])
            XCTAssertEqual(c.legalKeys, colors)
            XCTAssertEqual(vm.legalAimTargets?(Set(vm.onTableKeys)), colors)
            for key in rack.opponentKeys { XCTAssertFalse(vm.selectTarget(key: key)) }
            let target = try XCTUnwrap(c.currentTarget)
            c.prepareShot()
            var prediction = ShotPrediction(); prediction.termination = .settled
            prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName))]
            prediction.pocketedBalls = [ShotInput.targetBallName] + colors.subtracting([target]).sorted()
            c.settle(.init(before: rack.board, shot: .init(targetKey: target, pocket: "topLeft", velocity: 2), prediction: prediction))
            XCTAssertNil(c.failure)
            XCTAssertEqual(c.legalKeys, ["_8"])
            XCTAssertEqual(vm.legalAimTargets?(Set(vm.onTableKeys)), ["_8"])
            XCTAssertEqual(c.rack?.ownKeys, rack.ownKeys)
            c.restart()
            XCTAssertEqual(c.legalKeys, colors)
            XCTAssertEqual(c.rack?.opponentKeys, rack.opponentKeys)
            c.finishAttempt(reason: "test")
        }
    }

    func testPlannedThirdDirectionUsesSettledBoardAndKeepsTwoBallScore() throws {
        var positions = [PositionPlayBall.cueKey: SCNVector3(0.013719136,0,0.32729938),
                         "_2": SCNVector3(0.070555556,0,-0.30966049), "_3": SCNVector3(-1.13280864,0,0.2841821)]
        let base = MultiBallPositionScore.evaluate(positions: positions, target: "_2", pocket: 4, surfaceY: 0)
        let scored = MultiBallPositionScore.evaluate(positions: positions, target: "_2", pocket: 4, third: "_3", surfaceY: 0)
        XCTAssertNil(base.direction); XCTAssertNil(scored.reason)
        let direction = try XCTUnwrap(scored.direction)
        XCTAssertLessThan(direction.coefficient, 0.8)
        XCTAssertEqual(scored.comfort, base.comfort)
        XCTAssertEqual(scored.value, base.value * direction.coefficient, accuracy: 1e-10)
        XCTAssertEqual(try JSONDecoder().decode(MultiBallPositionScore.Result.self, from: JSONEncoder().encode(scored)), scored)
        XCTAssertTrue(scored.details.contains("分离方向系数　×"))
        XCTAssertTrue(scored.details.hasSuffix(String(format: "得分　%.1f", scored.value)))
        for pocket in 0..<4 {
            XCTAssertNil(MultiBallPositionScore.evaluate(positions: positions, target: "_2", pocket: pocket, third: "_3", surfaceY: 0).direction)
        }
        positions["_3"] = SCNVector3(1,0,0.3)
        XCTAssertEqual(MultiBallPositionScore.evaluate(positions: positions, target: "_2", pocket: 4, third: "_3", surfaceY: 0).direction?.coefficient, 1)
        positions.removeValue(forKey: "_3")
        XCTAssertEqual(MultiBallPositionScore.evaluate(positions: positions, target: "_2", pocket: 4, third: "_3", surfaceY: 0), base)
        let failed = MultiBallPositionScore.evaluate(positions: positions, target: "_2", pocket: 4, third: "_3", failure: "母球落袋", surfaceY: 0)
        XCTAssertEqual(failed.value, 0); XCTAssertNil(failed.direction)
    }

    func testActualBoardObstructionBothLegsAndMovedBallScoring() throws {
        let cue = SCNVector3(0, 0, 0.35), ball = SCNVector3(0, 0, -0.1)
        var positions = [PositionPlayBall.cueKey: cue, "_2": ball]
        func score(_ values: [String: SCNVector3]) -> MultiBallPositionScore.Result {
            MultiBallPositionScore.evaluate(positions: values, target: "_2", pocket: 4, surfaceY: 0)
        }
        let clear = score(positions)
        XCTAssertNil(clear.reason)
        XCTAssertNotNil(clear.comfort)
        XCTAssertEqual(try JSONDecoder().decode(MultiBallPositionScore.Result.self, from: JSONEncoder().encode(clear)), clear)
        let legacy = try JSONDecoder().decode(MultiBallPositionScore.Result.self,
            from: Data(#"{"value":72.5}"#.utf8))
        XCTAssertEqual(legacy.value, 72.5)
        XCTAssertNil(legacy.comfort)
        XCTAssertNil(legacy.direction)
        XCTAssertTrue(legacy.details.contains("未保存评分分项"))
        XCTAssertEqual(clear.value, try XCTUnwrap(TwoBallComfortScore.evaluateFreePosition(
            cue: (Double(cue.x), Double(cue.z)), ball: (Double(ball.x), Double(ball.z)), pocket: 4)).total, accuracy: 1e-10)
        for blocker in [SCNVector3(0,0,0.15), SCNVector3(0,0,-0.4)] {
            positions["_12"] = blocker
            XCTAssertEqual(score(positions).value, 0)
            XCTAssertEqual(score(positions).reason, "下一球线路被遮挡")
            XCTAssertNil(score(positions).comfort)
            XCTAssertTrue(score(positions).details.contains("本杆直接记0分"))
        }
        positions["_12"] = SCNVector3(0.2,0,0.15)
        XCTAssertEqual(score(positions), clear)
        positions["_2"] = SCNVector3(0.25,0,-0.1)
        XCTAssertNotEqual(score(positions).value, clear.value)
        positions.removeValue(forKey: "_2")
        XCTAssertEqual(score(positions).value, 0)
        XCTAssertEqual(MultiBallPositionScore.evaluate(positions: [:], target: "_2", pocket: 4,
            failure: "母球落袋", surfaceY: 0).reason, "母球落袋")
    }

    func testW14PlannedContinuationAndFallbackUndoUseDifferentAnchors() throws {
        let vm = PositionPlayViewModel()
        vm.usesAutomaticPocketFallback = true
        vm.setupScene(loadsDefaultLayout: false)
        vm.enablePlayerCameraControls(policy: .p01Replayable)
        defer { vm.suspendAuthoringActivity() }
        let controller = MultiBallPracticeController(configuration: .init(), defaults: defaults, limiter: limiter())
        controller.attach(to: vm)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = .init(width: 874, height: 402)
        XCTAssertTrue(ShotPlayCamera.setMode(.perspective3D, on: vm))
        try chooseOpening(controller)
        controller.beginPlanning()
        XCTAssertTrue(controller.selectContinuationPocket(4))
        let plan = try XCTUnwrap(controller.plan)
        XCTAssertTrue(vm.requestPlayerView(.thirdPerson, animated: false, resetThirdPerson: true))
        XCTAssertTrue(rig.observeCloth(at: .init(-0.34, vm.scene.surfaceY, 0.17), animated: false))
        vm.didObserveCloth()
        let launch = try XCTUnwrap(rig.p01Snapshot?.state.cloth)
        let board = vm.currentSnapshot()
        controller.prepareShot()
        XCTAssertTrue(rig.observeCloth(at: .init(0.21, vm.scene.surfaceY, -0.22), animated: false))
        var prediction = ShotPrediction()
        prediction.termination = .settled
        prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName))]
        prediction.pocketedBalls = [ShotInput.targetBallName]
        prediction.finalPositions = [ShotInput.cueBallName: SCNVector3(0,0,0.35), plan.next: SCNVector3(0,0,-0.1)]
        controller.settle(.init(before: board, shot: .init(targetKey: plan.current, pocket: "topLeft", velocity: 2),
                                prediction: prediction))
        XCTAssertTrue(controller.advancePlannedAim())
        XCTAssertEqual(vm.nextObservationShot?(), .assigned(plan.next))
        XCTAssertFalse(vm.canReplay)
        XCTAssertNotEqual(rig.p01Snapshot?.state.cloth, launch)
        controller.undo()
        for _ in 0..<600 { rig.update(deltaTime: 1 / 120) }
        XCTAssertEqual(rig.p01Snapshot?.state.cloth, launch)
        XCTAssertEqual(controller.currentSelection.target, plan.current)
        XCTAssertEqual(controller.plan?.next, plan.next)
        XCTAssertTrue(controller.scores.isEmpty)
    }

    func testPlanningHostSelectionPreservesAimAndCarriesNextAim() throws {
        let vm = PositionPlayViewModel(); vm.usesAutomaticPocketFallback = true; vm.setupScene(loadsDefaultLayout: false)
        let c = MultiBallPracticeController(configuration: .init(), defaults: defaults, limiter: limiter())
        c.attach(to: vm)
        try chooseOpening(c)
        let target = vm.selectedTargetKey, pocket = vm.selectedPocketIndex
        c.beginPlanning(); XCTAssertTrue(c.selectContinuationPocket(4))
        XCTAssertEqual(vm.selectedTargetKey, target); XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertEqual(vm.continuationPocketIndex, 4)
        let plan = try XCTUnwrap(c.plan)
        c.prepareShot()
        var prediction = ShotPrediction(); prediction.termination = .settled
        prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName))]
        prediction.pocketedBalls = [ShotInput.targetBallName]
        prediction.finalPositions = [ShotInput.cueBallName: SCNVector3(0,0,0.35), plan.next: SCNVector3(0,0,-0.1)]
        let solved = PositionPlayViewModel.SolvedShot(before: try XCTUnwrap(c.rack?.board),
            shot: .init(targetKey: plan.current, pocket: "topLeft", velocity: 2), prediction: prediction)
        c.settle(solved)
        XCTAssertTrue(c.advancePlannedAim())
        XCTAssertEqual(vm.selectedTargetKey, plan.next); XCTAssertEqual(vm.selectedPocketIndex, plan.pocket)
        XCTAssertEqual(c.draftNextKey, plan.third)
        XCTAssertNil(vm.practiceLockedTarget); XCTAssertNil(vm.practiceLockedPocket)
        XCTAssertEqual(c.editingRole, 1)
        c.goToPreviousStep()
        XCTAssertEqual(c.planningStep, .pocket1)
        XCTAssertFalse(c.canGoToPreviousStep, "Rotation keeps the legal first ball fixed")
        c.selectPlanningPocket((plan.pocket + 1) % 6)
        XCTAssertEqual(vm.selectedPocketIndex, (plan.pocket + 1) % 6)
        XCTAssertEqual(c.currentSelection.pocket, vm.selectedPocketIndex)
        XCTAssertFalse(vm.selectTarget(key: "_9"))
        XCTAssertEqual(c.thirdKey, "_9")
        XCTAssertEqual(c.editingRole, 1)
        XCTAssertEqual(c.scores.count, 1)
        c.finishAttempt(reason: "test")
    }

    func testChineseRollingKeepsThirdAndDefersBlackUntilAllColors() async throws {
        var config = MultiBallConfiguration(); config.game = .chineseEight; config.ownCount = 4
        let vm = PositionPlayViewModel(); vm.usesAutomaticPocketFallback = true; vm.setupScene(loadsDefaultLayout: false)
        defer { vm.suspendAuthoringActivity() }
        let c = MultiBallPracticeController(configuration: config, defaults: defaults, limiter: limiter())
        c.attach(to: vm)
        try chooseOpening(c)
        let current = try XCTUnwrap(c.currentTarget)
        let second = try XCTUnwrap(c.continuationKeys.sorted().first)
        XCTAssertTrue(c.selectContinuationBall(second))
        XCTAssertFalse(c.thirdKeys.contains("_8"))
        let third = try XCTUnwrap(c.thirdKeys.first)
        XCTAssertEqual(c.planningStep, .pocket2)
        XCTAssertTrue(c.selectContinuationPocket(4))
        XCTAssertEqual(c.planningStep, .ball3)
        XCTAssertTrue(c.selectPlanningBall(third))
        let frozen = try XCTUnwrap(c.plan)
        c.prepareShot()
        XCTAssertFalse(c.selectContinuationPocket(0))
        XCTAssertFalse(c.selectPlanningBall("_8"))
        XCTAssertEqual(c.plan, frozen)
        var prediction = ShotPrediction(); prediction.termination = .settled
        prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName))]
        prediction.pocketedBalls = [ShotInput.targetBallName]
        prediction.finalPositions = [ShotInput.cueBallName: .init(0,0,0.35), second: .init(0,0,-0.1)]
        c.settle(.init(before: try XCTUnwrap(c.rack?.board), shot: .init(targetKey: current, pocket: "topLeft", velocity: 2), prediction: prediction))
        XCTAssertTrue(c.advancePlannedAim())
        XCTAssertEqual(c.currentTarget, second); XCTAssertEqual(c.draftNextKey, third)
        XCTAssertEqual(c.thirdKeys, ["_8"])
        XCTAssertNil(c.thirdKey); XCTAssertFalse(c.requestStrike())
        XCTAssertEqual(c.planningStep, .pocket2)
        c.goToPreviousStep()
        XCTAssertEqual(c.planningStep, .ball2)
        XCTAssertEqual(c.draftNextKey, third)
        XCTAssertTrue(c.canGoToPreviousStep)
        c.goToPreviousStep(); XCTAssertEqual(c.planningStep, .pocket1)
        c.goToPreviousStep(); XCTAssertEqual(c.planningStep, .ball1)
        XCTAssertFalse(c.canGoToPreviousStep)
        XCTAssertNil(c.currentSelection.pocket); XCTAssertEqual(vm.selectedPocketIndex, -1)
        c.selectPaletteBall(second)
        c.selectPlanningPocket(4)
        c.selectRole(1)
        XCTAssertTrue(c.selectContinuationBall(third))
        XCTAssertTrue(c.selectContinuationPocket(2))
        XCTAssertEqual(c.planningStep, .ball3)
        XCTAssertTrue(c.selectPlanningBall("_8"))
        XCTAssertEqual(c.plan?.next, third); XCTAssertEqual(c.plan?.third, "_8")
        vm.setPreferredAimMode(.free); vm.setPreferredAimMode(.pocket)
        XCTAssertEqual(vm.selectedTargetKey, second); XCTAssertEqual(vm.selectedPocketIndex, 4)
        XCTAssertTrue(c.requestStrike())
        let scoreEncoder = JSONEncoder(); scoreEncoder.outputFormatting = .sortedKeys
        let scoreData = try scoreEncoder.encode(c.scores)
        let cue = try XCTUnwrap(vm.scene.cueBallNode?.position)
        c.goToPreviousStep(); c.goToPreviousStep(); c.goToPreviousStep()
        XCTAssertEqual(c.planningStep, .pocket1)
        c.selectPlanningPocket(0)
        XCTAssertEqual(c.currentSelection.pocket, 0); XCTAssertEqual(vm.selectedPocketIndex, 0)
        c.goToPreviousStep(); c.goToPreviousStep(); c.goToPreviousStep()
        XCTAssertEqual(c.planningStep, .ball1)
        c.selectPaletteBall(third)
        XCTAssertEqual(c.currentTarget, third); XCTAssertEqual(vm.selectedTargetKey, third)
        XCTAssertNil(c.currentSelection.pocket); XCTAssertEqual(vm.selectedPocketIndex, -1)
        XCTAssertNil(c.plan); XCTAssertNil(c.draftNextKey); XCTAssertNil(c.thirdKey)
        XCTAssertFalse(c.canPlaceCue)
        XCTAssertEqual(try scoreEncoder.encode(c.scores), scoreData)
        XCTAssertEqual(vm.scene.cueBallNode?.position.x, cue.x)
        XCTAssertEqual(vm.scene.cueBallNode?.position.z, cue.z)
        for _ in 0..<200 where vm.isComputing { try await Task.sleep(for: .milliseconds(100)) }
        XCTAssertFalse(vm.isComputing)
        c.saveCheckpoint()
        XCTAssertNil(c.checkpointError)
        let resumedHost = PositionPlayViewModel(); resumedHost.setupScene(loadsDefaultLayout: false)
        defer { resumedHost.suspendAuthoringActivity() }
        let resumed = MultiBallPracticeController(defaults: defaults, limiter: limiter())
        resumed.attach(to: resumedHost)
        XCTAssertEqual(resumed.currentTarget, third); XCTAssertEqual(resumedHost.selectedPocketIndex, -1)
        XCTAssertNil(resumedHost.practiceLockedTarget); XCTAssertNil(resumedHost.practiceLockedPocket)
        XCTAssertEqual(try scoreEncoder.encode(resumed.scores), scoreData)
        resumed.goToPreviousStep(); XCTAssertEqual(resumed.planningStep, .ball1)
        c.undo()
        XCTAssertEqual(c.currentTarget, current); XCTAssertEqual(c.scores.count, 0)
        XCTAssertEqual(c.plan, frozen)
        c.finishAttempt(reason: "test")
    }

    func testPlanningSamePocketKeepsBothColorsWithoutTableRoleRings() throws {
        let vm = PositionPlayViewModel(); vm.usesAutomaticPocketFallback = true; vm.setupScene(loadsDefaultLayout: false)
        let c = MultiBallPracticeController(configuration: .init(), defaults: defaults, limiter: limiter())
        c.attach(to: vm)
        try chooseOpening(c)
        // This checks marker composition, independent of random rack recommendations.
        if vm.selectedPocketIndex < 0 { vm.selectPocket(at: 2) }
        let pocket = vm.selectedPocketIndex
        XCTAssertTrue((0..<6).contains(pocket))
        XCTAssertTrue(c.selectContinuationPocket(pocket))
        var markers: [PocketLeatherMarker] = []
        vm.scene.rootNode.enumerateChildNodes { node, _ in if let marker = node as? PocketLeatherMarker { markers.append(marker) } }
        XCTAssertEqual(markers.first { $0.pocketIndex == pocket }?.style, .practiceBoth)
        let rings = vm.scene.rootNode.childNodes.filter { $0.name?.hasPrefix("multiBall.role.") == true }
        XCTAssertTrue(rings.isEmpty)
        c.restart()
        XCTAssertNil(c.plan); XCTAssertNil(vm.practiceLockedPocket)
        XCTAssertEqual(vm.scene.rootNode.childNodes.filter { $0.name?.hasPrefix("multiBall.role.") == true }.count, 0)
        c.finishAttempt(reason: "test")
    }

}

#if DEBUG
extension MultiBallPracticeTests {
    func testMultiBallLiveLanguagesKeepRackOrderScoresAndAllowance() throws {
        let usage = limiter()
        let controller = MultiBallPracticeController(defaults: defaults, limiter: usage)
        controller.start(.init())
        let initial = try XCTUnwrap(controller.rack)
        XCTAssertEqual(controller.remaining, ["_1", "_2", "_3", "_9"])
        let score = MultiBallPositionScore.Result(value: 6.25, reason: nil,
            comfort: .init(distance: 9, space: 8.5, angle: 7, total: 7.8125),
            direction: .init(coefficient: 0.8, cutAngle: 30, reverseDepth: 0.3, thirdSideArea: 0.4, cueDistance: 1))
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let saved = try encoder.encode(score)
        for language in [CueLanguage.simplified, .traditional, .english, .simplified] {
            let original = controller.progressTitle + "母球自由球上手 · " + controller.groupTitle
            let title = controller.ballInHand(in: language)
            let quota = language.multiAmount(.multiDailyLimit, count: TrainingProject.multiBall.freeDailyLimit)
            let played = language.multiAmount(.multiSessionPlayed, count: TrainingProject.multiBall.roundCount)
            let details = score.multiDetails(in: language)
            XCTAssertTrue(details.contains("　×0.80\n得分　"))
            let old = MultiBallPositionScore.Result(value: 7, reason: nil)
            XCTAssertTrue(old.multiDetails(in: language).contains("　—"))
            switch language {
            case .english:
                XCTAssertEqual(title, "Rack 1 · Ball in hand · Pocket the balls in order")
                XCTAssertEqual(quota, "You get 1 rack free per day across all multi-ball modes.")
                XCTAssertEqual(played, "You played 5 racks.")
                XCTAssertTrue(details.hasPrefix("Cut angle　7.0\nBall distance　9.0\nCueing room　8.5"))
                XCTAssertEqual(language.multiMessage("母球落袋"), "Scratch")
            case .traditional:
                XCTAssertEqual(title, "第 1 局 · 可自由擺放母球 · 依號碼順序清檯")
                XCTAssertEqual(quota, "所有多球走位玩法每天合計可免費練習 1 局。")
                XCTAssertEqual(played, "已練習 5 局。")
                XCTAssertTrue(details.contains("分離方向係數"))
            case .simplified:
                XCTAssertEqual(title, original)
                XCTAssertEqual(played, "已练习5局。")
                XCTAssertEqual(details, score.details)
            }
            XCTAssertEqual(language.multiMessage("自订 · 母球落袋"), "自订 · 母球落袋")
            XCTAssertEqual(try encoder.encode(score), saved)
            XCTAssertEqual(controller.legalKeys, ["_1"])
            XCTAssertEqual(controller.rack?.sourceID, initial.sourceID)
            XCTAssertEqual(controller.rack?.ownKeys, initial.ownKeys)
            XCTAssertEqual(usage.questionsUsedToday, 1)
        }
        controller.restart()
        XCTAssertEqual(controller.rack?.sourceID, initial.sourceID)
        XCTAssertEqual(controller.legalKeys, ["_1"])
        controller.nextRack()
        XCTAssertTrue(controller.showDailyLimit)
        XCTAssertEqual(usage.questionsUsedToday, 1)
        XCTAssertEqual(controller.rack?.sourceID, initial.sourceID)
    }
}
#endif

#if DEBUG
extension MultiBallPracticeTests {
    func testMultiBallFailureDetailsOnlyForThisStrokeAndNeverLastBall() throws {
        let usage = limiter()
        let controller = MultiBallPracticeController(configuration: .init(), defaults: defaults, limiter: usage)
        controller.start(.init())
        let rack = try XCTUnwrap(controller.rack)
        try chooseOpening(controller)
        for (index, ball) in ["_1", "_2", "_3", "_9"].enumerated() {
            if index < 3 {
                controller.beginPlanning()
                XCTAssertTrue(controller.selectContinuationPocket(4))
            } else {
                XCTAssertFalse(controller.needsContinuation)
                controller.selectPlanningPocket(2)
            }
            let frozen = controller.scores
            func settle(pocketed: [String]) {
                controller.prepareShot()
                var prediction = ShotPrediction()
                prediction.termination = .settled
                prediction.events = [.init(time: 0, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName))]
                prediction.pocketedBalls = pocketed
                prediction.finalPositions = [ShotInput.cueBallName: SCNVector3(0.013719136, 0, 0.32729938)]
                if let plan = controller.plan {
                    prediction.finalPositions[plan.next] = SCNVector3(0.070555556, 0, -0.30966049)
                    if let third = plan.third { prediction.finalPositions[third] = SCNVector3(-1.13280864, 0, 0.2841821) }
                }
                controller.settle(.init(before: rack.board, shot: .init(targetKey: ball, pocket: "topLeft", velocity: 2),
                                        prediction: prediction))
            }
            if index == 0 || index == 3 {
                settle(pocketed: [ShotInput.cueBallName])
                XCTAssertEqual(controller.failure, "母球落袋")
                XCTAssertTrue(controller.showFailureChoice)
                if index == 0 {
                    let failed = try XCTUnwrap(controller.failedShotScore)
                    XCTAssertEqual(failed.value, 0)
                    XCTAssertTrue(failed.multiDetails(in: .english).contains("Scratch. This shot scores zero."))
                    XCTAssertEqual(controller.noticeText(in: .traditional), "這一桿的走位 0 分 · 母球落袋")
                } else {
                    XCTAssertNil(controller.failedShotScore)
                    XCTAssertEqual(controller.noticeText(in: .english), "Scratch")
                    XCTAssertEqual(controller.scores, frozen)
                    XCTAssertEqual(controller.scores.count, 3)
                }
                controller.undo()
                XCTAssertNil(controller.failedShotScore)
                XCTAssertNil(controller.failure)
                XCTAssertEqual(controller.scores, frozen)
                XCTAssertEqual(controller.currentTarget, ball)
            }
            settle(pocketed: [ShotInput.targetBallName])
            XCTAssertNil(controller.failure)
            XCTAssertEqual(controller.scores.count, min(index + 1, 3))
            if index == 3 { XCTAssertEqual(controller.scores, frozen) }
        }
        XCTAssertTrue(controller.isComplete)
        XCTAssertEqual(controller.completionText(in: .simplified), controller.completionSummary)
        XCTAssertTrue(controller.completionText(in: .english).hasPrefix("Table cleared · Average position score "))
        XCTAssertTrue(controller.completionText(in: .traditional).hasPrefix("已清檯 · 平均走位 "))
        controller.restart()
        XCTAssertTrue(controller.scores.isEmpty)
        XCTAssertFalse(controller.isComplete)
        XCTAssertEqual(controller.legalKeys, ["_1"])
        XCTAssertEqual(controller.rack?.sourceID, rack.sourceID)
        XCTAssertEqual(usage.questionsUsedToday, 1)
    }
}
#endif
