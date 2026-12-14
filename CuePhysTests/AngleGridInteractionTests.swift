import XCTest
import SceneKit
import Combine
import simd
@testable import CuePhys

@MainActor
final class AngleGridInteractionTests: XCTestCase {
    private func defaults() throws -> UserDefaults {
        let name = "AngleGridInteractionTests." + UUID().uuidString
        let value = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { value.removePersistentDomain(forName: name) }
        return value
    }
    private func model(_ defaults: UserDefaults? = nil, memory: BoardMemory? = nil) throws -> AngleDynamicViewModel {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults ?? self.defaults(), boardMemory: memory)
        vm.setupScene(); vm.finishGridRestoration()
        return vm
    }
    private func positions(_ vm: AngleDynamicViewModel) -> [String: SIMD3<Float>] {
        Dictionary(uniqueKeysWithValues: vm.onTableKeys.map { ($0, vm.scene.allBallNodes[$0]!.simdPosition) })
    }
    private func assertSnapped(_ vm: AngleDynamicViewModel, file: StaticString = #filePath, line: UInt = #line) {
        let grid = vm.activeGrid
        let balls = vm.draggableBalls
        XCTAssertEqual(Set(balls.compactMap { grid.node(at: $0.position)?.id }).count, balls.count, file: file, line: line)
        for ball in balls {
            XCTAssertEqual(ball.position.y, vm.scene.surfaceY + AngleSceneCalculator.ballRadius, accuracy: 0.000001, file: file, line: line)
            for other in balls where other !== ball {
                XCTAssertGreaterThanOrEqual(AngleGrid.squaredDistance(ball.position, other.position),
                    Double(AngleGrid.separation * AngleGrid.separation), file: file, line: line)
            }
        }
    }
    private func move(_ vm: AngleDynamicViewModel, _ key: String, _ point: SCNVector3) {
        let ball = vm.scene.allBallNodes[key]!
        vm.dragBegan(node: ball); vm.dragMoved(node: ball, worldPosition: point); vm.dragEnded(node: ball)
    }

    func testSwitchesPreservePocketAndPublishNoPartialBoard() throws {
        let defaults = try defaults(), vm = try model(defaults)
        let original = positions(vm)
        vm.selectPocket(at: 4)
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .fine, snapping: false)))
        XCTAssertEqual(positions(vm), original)
        var transactions = 0
        let token = vm.$gridConfiguration.dropFirst().sink { _ in
            transactions += 1
            XCTAssertTrue(vm.gridTransactionBusy)
            XCTAssertNil(vm.savedBoard, "No half-committed payload is observable")
        }
        defer { token.cancel() }
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .coarse, snapping: true)))
        assertSnapped(vm)
        let coarse = positions(vm)
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .fine, snapping: true)))
        XCTAssertEqual(positions(vm), coarse)
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .coarse, snapping: true)))
        XCTAssertEqual(positions(vm), coarse)
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .fine, snapping: false)))
        XCTAssertEqual(positions(vm), coarse)
        XCTAssertEqual(vm.selectedPocketIndex, 4)
        XCTAssertEqual(vm.selectedTargetKey, "_8")
        XCTAssertEqual(transactions, 4)
        XCTAssertNotNil(vm.savedBoard)
        XCTAssertFalse(vm.gridBusy)
        let store = TablePreferencesStore(defaults: defaults)
        store.apply(.grid, value: 1); store.reapply(.grid)
        XCTAssertEqual(store.angleGridConfiguration, .init(density: .fine, snapping: false))
        XCTAssertEqual(positions(vm), coarse)
    }

    func testStaleSceneInventoryRejectsTheEntireTransaction() throws {
        let defaults = try defaults(), vm = try model(defaults)
        let initial = positions(vm), pocket = vm.selectedPocketIndex
        let target = try XCTUnwrap(vm.targetNode)
        target.isHidden = true // Interrupted scene inventory; the VM still expects two balls.
        XCTAssertFalse(vm.setGridConfiguration(.init(density: .fine, snapping: true)))
        XCTAssertEqual(positions(vm), initial)
        XCTAssertEqual(vm.gridConfiguration, AngleGridConfiguration())
        XCTAssertEqual(TablePreferencesStore(defaults: defaults).angleGridConfiguration, AngleGridConfiguration())
        XCTAssertEqual(vm.scene.tableGridDensity, .coarse)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertNotNil(vm.gridError)
        XCTAssertFalse(vm.gridBusy)
        target.isHidden = false
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .fine, snapping: true)))
        XCTAssertNil(vm.gridError)
        assertSnapped(vm)
    }

    func testDragHysteresisOccupancyBusyStateAndLifecycle() throws {
        let vm = try model()
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .fine, snapping: true)))
        let cue = try XCTUnwrap(vm.scene.cueBallNode), target = try XCTUnwrap(vm.targetNode)
        let origin = cue.position, targetPosition = target.simdPosition, pocket = vm.selectedPocketIndex
        let step = vm.activeGrid.density.step
        vm.dragBegan(node: cue)
        XCTAssertNil(vm.savedBoard)
        XCTAssertFalse(vm.setGridConfiguration(.init(density: .coarse, snapping: false)))
        vm.dragMoved(node: cue, worldPosition: .init(origin.x + step * 0.52, origin.y, origin.z))
        XCTAssertEqual(cue.position.x, origin.x)
        vm.dragMoved(node: cue, worldPosition: .init(origin.x + step * 0.56, origin.y, origin.z))
        XCTAssertEqual(cue.position.x, origin.x + step, accuracy: 0.000001)
        vm.dragMoved(node: cue, worldPosition: target.position)
        XCTAssertNotEqual(cue.simdPosition, target.simdPosition)
        XCTAssertEqual(target.simdPosition, targetPosition)
        vm.dragMoved(node: cue, worldPosition: .init(step * 5, origin.y, step * 2))
        XCTAssertEqual(cue.position.x, step * 5, accuracy: 0.000001)
        XCTAssertNotNil(vm.scene.gridCandidatePosition)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        vm.dragEnded(node: cue)
        XCTAssertNil(vm.scene.gridCandidatePosition)
        XCTAssertNotNil(vm.savedBoard)
        let held = positions(vm)
        vm.dragBegan(node: cue); vm.suspendTeachingActivity()
        XCTAssertNil(vm.scene.gridCandidatePosition)
        XCTAssertFalse(vm.isDragging)
        vm.resumeTeachingActivity()
        XCTAssertEqual(positions(vm), held)
        assertSnapped(vm)
    }

    func testEveryRailNodeAndInfeasibleShotKeepManualPocket() throws {
        let vm = try model()
        vm.selectPocket(at: 0)
        for density in AngleGridDensity.allCases {
            XCTAssertTrue(vm.setGridConfiguration(.init(density: density, snapping: true)))
            for point in vm.activeGrid.nodes.filter(\.rail) {
                move(vm, PositionPlayBall.cueKey, point.position)
                XCTAssertEqual(vm.activeGrid.node(at: vm.scene.cueBallNode!.position)?.id, point.id)
                XCTAssertEqual(vm.selectedPocketIndex, 0)
                assertSnapped(vm)
            }
        }
        move(vm, "_8", .init(0, 0, 0))
        move(vm, PositionPlayBall.cueKey, .init(0.635, 0, -0.3175))
        let pocket = try XCTUnwrap(AngleSceneCalculator.pocketPositions(surfaceY: vm.scene.surfaceY)
            .firstIndex { $0.x > 0 && $0.z < 0 })
        vm.selectPocket(at: pocket)
        XCTAssertFalse(vm.isFeasible, "Legal placement does not imply a feasible forward cut")
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        assertSnapped(vm)
    }

    func testPalettePreviewSixteenBallsRandomAndReset() async throws {
        let vm = try model()
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .fine, snapping: true)))
        let original = positions(vm), requested = SCNVector3(0.21, 0, 0.23)
        let preview = try XCTUnwrap(vm.palettePlacement("_1", atWorld: requested))
        XCTAssertEqual(positions(vm), original)
        XCTAssertNil(vm.scene.gridCandidatePosition, "Preview calculation has no display side effects")
        vm.placeFromPalette("_1", atWorld: requested)
        XCTAssertEqual(AngleGrid.squaredDistance(vm.scene.allBallNodes["_1"]!.position, preview), 0)
        for key in PositionPlayBall.allKeys { vm.placeFromPalette(key) }
        XCTAssertEqual(vm.onTableKeys.count, 16)
        assertSnapped(vm)
        vm.randomizeBalls()
        XCTAssertTrue(vm.gridBusy)
        XCTAssertNil(vm.savedBoard)
        XCTAssertFalse(vm.setGridConfiguration(.init(density: .coarse, snapping: true)))
        assertSnapped(vm) // Model positions are final; animation presentation is not saved.
        try await Task.sleep(for: .milliseconds(450))
        XCTAssertFalse(vm.gridBusy)
        XCTAssertNotNil(vm.savedBoard)
        assertSnapped(vm)
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .coarse, snapping: true)))
        assertSnapped(vm)
        vm.resetToDefaults()
        XCTAssertEqual(vm.onTableKeys.count, 2)
        XCTAssertEqual(vm.gridConfiguration, .init(density: .coarse, snapping: true))
        assertSnapped(vm)
        let snapped = positions(vm)
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .coarse, snapping: false)))
        XCTAssertEqual(positions(vm), snapped)
        move(vm, PositionPlayBall.cueKey, .init(-0.123, 0, 0.245))
        XCTAssertNil(vm.activeGrid.node(at: vm.scene.cueBallNode!.position))
    }

    func testMemoryNormalizesOnceAndProtectsUnreadableOriginal() throws {
        let defaults = try defaults()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        func begin(_ vm: AngleDynamicViewModel, owner: String = "a") {
            vm.boardMemory.begin(owner: owner, changes: vm.objectWillChange,
                capture: { vm.savedBoard }, restore: { try vm.restoreSavedBoard($0) })
            vm.finishGridRestoration()
        }
        let seed = try model(defaults, memory: BoardMemory(page: "angle", root: root))
        begin(seed)
        move(seed, PositionPlayBall.cueKey, .init(-0.123, 0, 0.234))
        seed.selectPocket(at: 4); seed.boardMemory.save(); seed.boardMemory.end()
        TablePreferencesStore(defaults: defaults).setAngleGridConfiguration(.init(density: .fine, snapping: true))
        let restored = AngleDynamicViewModel(displayDefaults: defaults, boardMemory: BoardMemory(page: "angle", root: root))
        restored.setupScene()
        XCTAssertNil(restored.savedBoard, "Initial default board must not overwrite the remembered board")
        begin(restored)
        assertSnapped(restored)
        XCTAssertEqual(restored.selectedPocketIndex, 4)
        let stable = positions(restored)
        restored.finishGridRestoration(); restored.resumeTeachingActivity()
        XCTAssertEqual(positions(restored), stable)
        restored.boardMemory.end()
        let owner = try XCTUnwrap(FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil).first)
        let file = owner.appendingPathComponent("angle.json"), valid = try Data(contentsOf: file)
        let broken = Data("unreadable original".utf8); try broken.write(to: file)
        let retry = AngleDynamicViewModel(displayDefaults: defaults, boardMemory: BoardMemory(page: "angle", root: root))
        retry.setupScene(); begin(retry)
        XCTAssertEqual(retry.boardMemory.issue, .readFailed)
        retry.boardMemory.save()
        XCTAssertEqual(try Data(contentsOf: file), broken)
        try valid.write(to: file); retry.boardMemory.retry()
        XCTAssertNil(retry.boardMemory.issue)
        assertSnapped(retry)
        for (key, position) in positions(retry) {
            XCTAssertLessThan(simd_distance(position, stable[key]!), AngleGrid.tolerance)
        }
        XCTAssertEqual(retry.selectedPocketIndex, 4)
        retry.boardMemory.end()
        let other = AngleDynamicViewModel(displayDefaults: defaults, boardMemory: BoardMemory(page: "angle", root: root))
        other.setupScene(); begin(other, owner: "b")
        assertSnapped(other)
        XCTAssertNotEqual(positions(other), stable)
        XCTAssertEqual(other.gridConfiguration, retry.gridConfiguration)
        other.boardMemory.end()
    }

    func testCameraUsesFinalSnappedCueAndTemporaryViewKeepsConfiguration() throws {
        let vm = try model()
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .coarse, snapping: true)))
        let rig = try XCTUnwrap(vm.scene.cameraRig), cue = try XCTUnwrap(vm.scene.cueBallNode)
        rig.viewportSize = CGSize(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        XCTAssertTrue(vm.requestPlayerView(.thirdPerson, animated: false))
        let beforeDensity = vm.scene.cameraNode.simdTransform
        XCTAssertTrue(vm.setGridConfiguration(.init(density: .fine, snapping: true)))
        XCTAssertEqual(vm.scene.cameraNode.simdTransform, beforeDensity)
        XCTAssertFalse(rig.isTransitioning)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: true))
        XCTAssertTrue(vm.gridSettingsBusy)
        XCTAssertFalse(vm.setGridConfiguration(.init(density: .coarse, snapping: true)))
        XCTAssertTrue(vm.requestPlayerView(.thirdPerson, animated: false))
        let camera = vm.scene.cameraNode.simdTransform
        vm.beginTableBallDrag(cue)
        vm.dragMoved(node: cue, worldPosition: .init(-1.25, cue.position.y, 0))
        for _ in 0..<20 { rig.update(deltaTime: 1 / 60) }
        XCTAssertEqual(vm.scene.cameraNode.simdTransform, camera)
        XCTAssertEqual(cue.position.x, -AngleSceneCalculator.innerLength / 2 + AngleSceneCalculator.ballRadius, accuracy: AngleGrid.tolerance)
        vm.endTableBallDrag(cue)
        for _ in 0..<240 { rig.update(deltaTime: 1 / 60) }
        XCTAssertEqual(try XCTUnwrap(rig.p01Snapshot).shot.cue, cue.simdPosition)
        let pocket = vm.selectedPocketIndex
        vm.beginTemporaryTopDown()
        move(vm, "_8", .init(0.15875, 0, 0.15875))
        vm.endTemporaryTopDown()
        XCTAssertEqual(vm.gridConfiguration, .init(density: .fine, snapping: true))
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
        XCTAssertNil(vm.scene.gridCandidatePosition)
        assertSnapped(vm)
    }
}

@MainActor
final class AngleMultiTargetTests: XCTestCase {
    private func fixture() throws -> (AngleDynamicViewModel, UserDefaults) {
        let name = "AngleMultiTargetTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        addTeardownBlock { defaults.removePersistentDomain(forName: name) }
        let vm = AngleDynamicViewModel(displayDefaults: defaults)
        vm.setupScene(); vm.finishGridRestoration()
        func point(_ x: Float, _ z: Float) -> CanvasPoint {
            let p = AngleSceneCalculator.sceneToNormalized(position: .init(x, vm.scene.surfaceY, z))
            return .init(x: Double(p.x), y: Double(p.y))
        }
        try vm.restoreSavedBoard(.init(board: .init(onTable: ["cueBall": point(-0.8, 0),
            "_8": point(0, -0.3), "_1": point(0.1, 0.3)]), target: "_8", pockets: ["_8": 1, "_1": 3]))
        return (vm, defaults)
    }

    func testDefaultOffModeKeepsPositionsAndEachManualPocket() throws {
        let (vm, defaults) = try fixture()
        XCTAssertFalse(vm.multipleTargetsEnabled)
        let before = vm.scene.allBallNodes.mapValues(\.simdPosition)
        vm.setMultipleTargetsEnabled(true)
        XCTAssertTrue(vm.multipleTargetsEnabled)
        XCTAssertEqual(vm.targetReadings.count, 2)
        XCTAssertTrue(vm.targetReadings.allSatisfy(\.feasible))
        vm.selectTarget(key: "_1"); XCTAssertEqual(vm.selectedPocketIndex, 3)
        vm.selectPocket(at: 5)
        vm.selectTarget(key: "_8"); XCTAssertEqual(vm.selectedPocketIndex, 1)
        vm.selectTarget(key: "_1"); XCTAssertEqual(vm.selectedPocketIndex, 5)
        vm.setMultipleTargetsEnabled(false)
        XCTAssertTrue(vm.scene.additionalTargetDiagrams.isEmpty)
        XCTAssertEqual(vm.selectedTargetKey, "_1")
        XCTAssertEqual(vm.selectedPocketIndex, 5)
        vm.setMultipleTargetsEnabled(true)
        XCTAssertEqual(vm.targetPocketIndices, ["_8": 1, "_1": 5])
        XCTAssertEqual(vm.scene.allBallNodes.mapValues(\.simdPosition), before)
        XCTAssertTrue(AngleDynamicViewModel(displayDefaults: defaults).multipleTargetsEnabled)
    }

    func testSharedCueUpdatesBothButEditingOnePocketKeepsTheOtherReading() throws {
        let (vm, _) = try fixture(); vm.setMultipleTargetsEnabled(true)
        let original = vm.targetReadings
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        vm.dragBegan(node: cue)
        vm.dragMoved(node: cue, worldPosition: .init(-0.7, cue.position.y, 0.1))
        vm.dragEnded(node: cue)
        XCTAssertEqual(vm.targetPocketIndices, ["_8": 1, "_1": 3])
        for old in original {
            XCTAssertNotEqual(try XCTUnwrap(vm.targetReadings.first { $0.key == old.key }).angle, old.angle)
        }
        let one = try XCTUnwrap(vm.targetReadings.first { $0.key == "_1" })
        vm.selectPocket(at: 4)
        XCTAssertEqual(try XCTUnwrap(vm.targetReadings.first { $0.key == "_1" }), one)
    }

    func testAdditionalTargetsUseTheExistingGhostPipesAndDisplaySwitches() throws {
        let (vm, _) = try fixture(); vm.setMultipleTargetsEnabled(true)
        vm.showsAimLine = true; vm.showsPotLine = true; vm.showsAngle = true
        for selected in ["_1", "_8"] {
            vm.selectTarget(key: selected)
            XCTAssertEqual(vm.scene.diagramVisibleLabelIndices, [0, 1, 2])
            let other = try XCTUnwrap(vm.scene.additionalTargetDiagrams.values.first)
            XCTAssertEqual(other.diagramVisibleLabelIndices, [0], "Comparison angles remain, but line names follow selection")
            XCTAssertFalse(try XCTUnwrap(other.strikeLineNode).isHidden)
            XCTAssertFalse(try XCTUnwrap(other.pocketLineNode).isHidden)
        }
        vm.setMultipleTargetsEnabled(false)
        XCTAssertEqual(vm.scene.diagramVisibleLabelIndices, [0, 1, 2], "Single-target labels retain their existing behavior")
        vm.setMultipleTargetsEnabled(true)
        let diagram = try XCTUnwrap(vm.scene.additionalTargetDiagrams["_1"])
        XCTAssertTrue(diagram.allBallNodes.isEmpty, "Comparison renderer must not load another table or ball set")
        XCTAssertNil(diagram.cameraNode)
        vm.applyGhostBallStyle(.init(ring: true, sphere: true))
        XCTAssertFalse(try XCTUnwrap(diagram.ghostBallNode).isHidden)
        XCTAssertFalse(try XCTUnwrap(diagram.ghostSphereNode).isHidden)
        XCTAssertTrue(diagram.ghostRingNodes.allSatisfy { !$0.isHidden })
        vm.showsAimPipe = true; vm.showsPotPipe = true
        let root = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "angleDynamic.target._1", recursively: false))
        XCTAssertFalse(try XCTUnwrap(root.childNode(withName: "angleDynamic.aimPipe", recursively: true)).isHidden)
        XCTAssertFalse(try XCTUnwrap(root.childNode(withName: "angleDynamic.potPipe", recursively: true)).isHidden)
        vm.showsAimLine = false; vm.showsPotLine = false; vm.showsAngle = false
        XCTAssertTrue(try XCTUnwrap(diagram.strikeLineNode).isHidden)
        XCTAssertTrue(try XCTUnwrap(diagram.pocketLineNode).isHidden)
        XCTAssertTrue(diagram.diagramVisibleLabelIndices.isEmpty)
        vm.applyGhostBallStyle(.none)
        XCTAssertTrue(diagram.ghostRingNodes.allSatisfy(\.isHidden))
        XCTAssertTrue(try XCTUnwrap(diagram.ghostSphereNode).isHidden)
        vm.suspendTeachingActivity()
        XCTAssertTrue(root.isHidden); XCTAssertTrue(vm.scene.additionalTargetDiagrams.isEmpty)
        vm.resumeTeachingActivity()
        XCTAssertEqual(vm.scene.additionalTargetDiagrams.count, 1)
    }

    func testPerTargetObstaclesExcludeSelfAndRemovingBallClearsOnlyItsAssociation() throws {
        let (vm, _) = try fixture(); vm.setMultipleTargetsEnabled(true)
        XCTAssertTrue(vm.targetReadings.allSatisfy(\.feasible), "A target must never block its own shot")
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let target = try XCTUnwrap(vm.scene.allBallNodes["_1"])
        let aim = AngleSceneCalculator.effectivePocketAimPoint(targetBall: target.position, pocketIndex: 3, surfaceY: vm.scene.surfaceY)
        let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: target.position, pocket: aim, ballRadius: AngleSceneCalculator.ballRadius)
        vm.placeFromPalette("_2", atWorld: .init((cue.position.x + ghost.x)/2, cue.position.y, (cue.position.z + ghost.z)/2))
        XCTAssertFalse(try XCTUnwrap(vm.targetReadings.first { $0.key == "_1" }).feasible)
        vm.removeFromTable("_2")
        XCTAssertNil(vm.targetPocketIndices["_2"])
        XCTAssertTrue(try XCTUnwrap(vm.targetReadings.first { $0.key == "_1" }).feasible)
        vm.selectTarget(key: "_1"); vm.removeFromTable("_1")
        XCTAssertEqual(vm.selectedTargetKey, "_8"); XCTAssertEqual(vm.selectedPocketIndex, 1)
        XCTAssertEqual(vm.targetPocketIndices, ["_8": 1])
        vm.resetToDefaults()
        XCTAssertEqual(vm.onTableKeys, ["cueBall", "_8"])
        XCTAssertTrue(vm.scene.additionalTargetDiagrams.isEmpty)
    }

    func testContinuousDraggingRetainsHostOwnedAssistNodesAndClothClipping() throws {
        let (vm, _) = try fixture()
        vm.setMultipleTargetsEnabled(true)
        vm.showsAimPipe = true; vm.showsPotPipe = true
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let diagram = try XCTUnwrap(vm.scene.additionalTargetDiagrams["_1"])
        let root = diagram.visualizationRootNode
        XCTAssertTrue(root.parent === vm.scene.rootNode)
        XCTAssertTrue(diagram.rootNode.childNodes.isEmpty, "No nodes may transit a secondary SCNScene")
        let arc = try XCTUnwrap(diagram.angleArcNode)
        let tangent = try XCTUnwrap(diagram.perpLineNode)
        let arcIDs = arc.childNodes.map(ObjectIdentifier.init)
        let tangentIDs = tangent.childNodes.map(ObjectIdentifier.init)
        XCTAssertEqual(arcIDs.count, 24)
        XCTAssertEqual(diagram.tableRouteHeight, vm.scene.tableRouteHeight, accuracy: 0.000001)
        vm.dragBegan(node: cue)
        for i in 0..<180 {
            autoreleasepool {
                let phase = Float(i) / 180 * 2 * Float.pi
                vm.dragMoved(node: cue, worldPosition: .init(-0.8 + 0.03 * sin(phase), cue.position.y, 0.03 * cos(phase)))
            }
            XCTAssertEqual(arc.childNodes.map(ObjectIdentifier.init), arcIDs)
            XCTAssertEqual(tangent.childNodes.map(ObjectIdentifier.init), tangentIDs)
            XCTAssertTrue(diagram.rootNode.childNodes.isEmpty)
            XCTAssertTrue(root.parent === vm.scene.rootNode)
            XCTAssertFalse(arc.childNodes.contains { $0.name == "angleValueLabel" || $0.name == "inlineLineLabel" })
            XCTAssertTrue(try XCTUnwrap(diagram.strikeLineNode?.geometry).sources(for: .vertex).count > 0)
        }
        vm.dragEnded(node: cue)
        // Changing the selected ball must hide, then reuse the same helper container.
        vm.selectTarget(key: "_1")
        XCTAssertTrue(root.isHidden)
        vm.selectTarget(key: "_8")
        XCTAssertTrue(vm.scene.additionalTargetDiagrams["_1"] === diagram)
        XCTAssertFalse(root.isHidden)
    }

    func testBoardRoundTripAndLegacySingleTargetRecord() throws {
        let (vm, defaults) = try fixture(); vm.setMultipleTargetsEnabled(true)
        vm.selectTarget(key: "_1"); vm.selectPocket(at: 5)
        let saved = try XCTUnwrap(vm.savedBoard)
        let data = try JSONEncoder().encode(saved)
        let restored = AngleDynamicViewModel(displayDefaults: defaults)
        restored.setupScene(); restored.finishGridRestoration()
        try restored.restoreSavedBoard(JSONDecoder().decode(SavedObservationBoard.self, from: data))
        XCTAssertEqual(restored.targetPocketIndices, ["_8": 1, "_1": 5])
        restored.selectTarget(key: "_8"); XCTAssertEqual(restored.selectedPocketIndex, 1)
        try restored.restoreSavedBoard(.init(board: saved.board, target: "_8", pockets: ["_8": 1]))
        XCTAssertEqual(restored.targetPocketIndices["_8"], 1)
        XCTAssertNotNil(restored.targetPocketIndices["_1"])
        XCTAssertEqual(restored.targetReadings.count, 2)
        try restored.restoreSavedBoard(.init(board: .init(onTable: [:]), target: nil, pockets: [:]))
        XCTAssertTrue(restored.targetPocketIndices.isEmpty)
        XCTAssertTrue(restored.scene.additionalTargetDiagrams.isEmpty)
    }
}

@MainActor
final class AngleCushionFeasibilityTests: XCTestCase {
    private let r = AngleSceneCalculator.ballRadius
    private let reason = "库边阻挡，无法直接瞄准该袋"

    private func model(multiple: Bool = false, sx: Float = 1, sz: Float = 1) throws -> AngleDynamicViewModel {
        let domain = "AngleCushionFeasibilityTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: domain))
        addTeardownBlock { defaults.removePersistentDomain(forName: domain) }
        let vm = AngleDynamicViewModel(displayDefaults: defaults)
        vm.setupScene(); vm.finishGridRestoration()
        func point(_ x: Float, _ z: Float) -> CanvasPoint {
            let p = AngleSceneCalculator.sceneToNormalized(position: .init(sx*x, 0, sz*z))
            return .init(x: Double(p.x), y: Double(p.y))
        }
        let pocket = sx > 0 ? (sz > 0 ? 1 : 3) : (sz > 0 ? 0 : 2)
        var balls = ["cueBall": point(-0.9525, 0.15875), "_6": point(0.47625, 0.635-r)]
        if multiple { balls["_8"] = point(0.47625, 0) }
        try vm.restoreSavedBoard(.init(board: .init(onTable: balls), target: "_6",
            pockets: multiple ? ["_6": pocket, "_8": pocket] : ["_6": pocket]))
        vm.showsAimLine = true; vm.showsPotLine = true; vm.showsAngle = true
        vm.applyGhostBallStyle(.init(ring: true, sphere: true))
        vm.showsAimPipe = true; vm.showsPotPipe = true
        vm.setMultipleTargetsEnabled(multiple)
        vm.updateCalculations()
        addTeardownBlock { @MainActor in vm.suspendTeachingActivity() }
        return vm
    }

    private func assertHidden(_ scene: AngleTrainingScene, file: StaticString = #filePath, line: UInt = #line) throws {
        func hidden(_ node: SCNNode) -> Bool {
            node.isHidden || (node.parent.map { hidden($0) } ?? false)
        }
        for node in [scene.strikeLineNode, scene.pocketLineNode, scene.ghostBallNode,
                     scene.ghostSphereNode, scene.angleArcNode] {
            XCTAssertTrue(hidden(try XCTUnwrap(node)), file: file, line: line)
        }
        XCTAssertTrue(scene.ghostRingNodes.allSatisfy { hidden($0) }, file: file, line: line)
        XCTAssertNil(scene.diagramLabelGeometry, "No geometry is available to the label renderer", file: file, line: line)
    }

    func testSingleTargetOnRailRejectsGhostAndRestoresAfterMovingInward() throws {
        let vm = try model()
        XCTAssertLessThan(vm.cutAngleDegrees, 89, "The cut-angle gate alone must accept this regression fixture")
        XCTAssertFalse(vm.isFeasible); XCTAssertFalse(vm.showsFeasibleMetrics)
        XCTAssertEqual(vm.infeasibleReason, reason)
        try assertHidden(vm.scene)
        let target = try XCTUnwrap(vm.targetNode)
        vm.dragBegan(node: target)
        vm.dragMoved(node: target, worldPosition: .init(0.47625, target.position.y, 0.47625))
        vm.dragEnded(node: target)
        XCTAssertEqual(vm.selectedPocketIndex, 1, "Do not replace a manual pocket to conceal infeasibility")
        XCTAssertTrue(vm.isFeasible); XCTAssertTrue(vm.showsFeasibleMetrics)
        XCTAssertEqual(vm.infeasibleReason, "")
        XCTAssertFalse(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        XCTAssertFalse(try XCTUnwrap(vm.scene.angleArcNode).isHidden)
    }

    func testRailRegressionMirrorsAcrossBothAxes() throws {
        for sx: Float in [-1, 1] { for sz: Float in [-1, 1] {
            let vm = try model(sx: sx, sz: sz)
            XCTAssertLessThan(vm.cutAngleDegrees, 89)
            XCTAssertFalse(vm.isFeasible, "mirror \(sx),\(sz)")
            XCTAssertEqual(vm.infeasibleReason, reason)
            try assertHidden(vm.scene)
        } }
    }

    func testMultiTargetRejectsOnlyBlockedBallAcrossSelectionModesAndRecovery() throws {
        let vm = try model(multiple: true)
        XCTAssertEqual(vm.targetReadings.count, 2)
        XCTAssertFalse(try XCTUnwrap(vm.targetReadings.first { $0.key == "_6" }).feasible)
        XCTAssertTrue(try XCTUnwrap(vm.targetReadings.first { $0.key == "_8" }).feasible)
        XCTAssertNotNil(vm.scene.additionalTargetDiagrams["_8"])
        try assertHidden(vm.scene)
        vm.selectTarget(key: "_8")
        XCTAssertTrue(vm.isFeasible); XCTAssertTrue(vm.showsFeasibleMetrics)
        XCTAssertNil(vm.scene.additionalTargetDiagrams["_6"])
        let root = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "angleDynamic.target._6", recursively: false))
        XCTAssertTrue(root.isHidden)
        vm.showsAimPipe = false; vm.showsAimPipe = true
        vm.applyGhostBallStyle(.init(ring: true, sphere: true))
        XCTAssertTrue(root.isHidden, "Display settings must not revive an invalid comparison")
        vm.selectTarget(key: "_6")
        vm.setMultipleTargetsEnabled(false)
        XCTAssertFalse(vm.isFeasible); XCTAssertFalse(vm.showsFeasibleMetrics)
        try assertHidden(vm.scene)
        vm.setMultipleTargetsEnabled(true)
        vm.suspendTeachingActivity(); vm.resumeTeachingActivity()
        XCTAssertFalse(vm.isFeasible); try assertHidden(vm.scene)
        let target = try XCTUnwrap(vm.targetNode)
        vm.dragBegan(node: target)
        vm.dragMoved(node: target, worldPosition: .init(0.47625, target.position.y, 0.47625))
        vm.dragEnded(node: target)
        XCTAssertTrue(vm.targetReadings.allSatisfy(\.feasible))
        XCTAssertTrue(vm.showsFeasibleMetrics)
        XCTAssertNotNil(vm.scene.additionalTargetDiagrams["_8"])
    }

    func testAllFourStraightRailsAllowTangencyAndRejectFullBallPenetration() {
        for sign: Float in [-1, 1] {
            for inset: Float in [-0.0001, 0, 0.0001] {
                let z = sign * (0.635-r-inset)
                XCTAssertEqual(AngleSceneCalculator.isCuePathBlockedByCushion(
                    from: .init(0.2, 0, z), to: .init(0.8, 0, z)), inset < 0)
                let x = sign * (1.27-r-inset)
                XCTAssertEqual(AngleSceneCalculator.isCuePathBlockedByCushion(
                    from: .init(x, 0, -0.2), to: .init(x, 0, 0.2)), inset < 0)
            }
        }
    }

    func testGhostCenterInsideClothCanStillIntersectCushion() {
        XCTAssertTrue(AngleSceneCalculator.isCuePathBlockedByCushion(
            from: .init(-0.8, 0, 0), to: .init(0.4, 0, 0.635-r/2)))
    }

    func testIncomingSegmentCannotCrossCushionEvenWhenEndpointsAreClear() {
        let start = SCNVector3(0.4, 0, 0.4), end = SCNVector3(0.4, 0, 0.75)
        XCTAssertFalse(AngleSceneCalculator.isCuePathBlockedByCushion(from: start, to: start))
        XCTAssertFalse(AngleSceneCalculator.isCuePathBlockedByCushion(from: end, to: end))
        XCTAssertTrue(AngleSceneCalculator.isCuePathBlockedByCushion(from: start, to: end))
    }

    func testPocketOpeningIsNotAnInfiniteRailAndJawArcStillBlocks() throws {
        XCTAssertFalse(AngleSceneCalculator.isCuePathBlockedByCushion(
            from: .init(0, 0, 0.4), to: .init(0, 0, 0.65)), "The middle opening must not be sealed by a rectangular clamp")
        let table = TableGeometry.chineseEightBallCuePhys(surfaceY: 0)
        let arc = try XCTUnwrap(table.circularCushions.first)
        let angle = (arc.startAngle + arc.endAngle) / 2
        let p = SCNVector3(arc.center.x + (arc.radius+r-0.001)*cos(angle), 0,
                           arc.center.z + (arc.radius+r-0.001)*sin(angle))
        XCTAssertTrue(AngleSceneCalculator.isCuePathBlockedByCushion(from: p, to: p), "Actual jaw arc clearance includes the ball radius")
    }
}
