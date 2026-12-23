import XCTest
import SceneKit
import simd
@testable import CuePhys

@MainActor
final class AngleDynamicAssistTests: XCTestCase {
    func testGhostChoicesHaveExactlyThreeRowsAndFourStates() {
        XCTAssertEqual(GhostBallStyle.Choice.allCases.map(\.title), ["无假想球", "2D 虚线圈", "3D 半透明球"])
        let states: [GhostBallStyle] = [.none, .default, .init(ring: false, sphere: true), .init(ring: true, sphere: true)]
        // Indexes are an explicit truth table: none clears; appearance toggles keep the other bit.
        let transitions = [[0, 1, 2], [0, 0, 3], [0, 3, 0], [0, 2, 1]]
        for (i, state) in states.enumerated() {
            for (j, choice) in GhostBallStyle.Choice.allCases.enumerated() {
                XCTAssertEqual(state.selecting(choice), states[transitions[i][j]])
            }
            XCTAssertEqual(state.isSelected(.none), i == 0)
            XCTAssertFalse(state.isSelected(.none) && (state.ring || state.sphere))
        }
    }

    func testGhostMigrationPreservesEveryExplicitAndMissingLegacyCombination() throws {
        for ring: Bool? in [nil, false, true] {
            for sphere: Bool? in [nil, false, true] {
                let defaults = try defaults()
                // Migration must also run for users who already have the v1 table archive.
                defaults.set(Data("{\"version\":1,\"general\":{},\"pages\":{}}".utf8), forKey: TablePreferencesStore.storageKey)
                if let ring { defaults.set(ring, forKey: "angleDynamic.showsGhost") }
                if let sphere { defaults.set(sphere, forKey: "angleDynamic.showsGhost3D") }
                let store = TablePreferencesStore(defaults: defaults)
                XCTAssertEqual(store.snapshot(for: .angleDynamic).ghostBallStyle,
                               .init(ring: ring ?? true, sphere: sphere ?? false))
                store.setGhostBallStyle(.none, for: .angleDynamic)
                defaults.set(true, forKey: "angleDynamic.showsGhost")
                defaults.set(true, forKey: "angleDynamic.showsGhost3D")
                let restored = TablePreferencesStore(defaults: defaults)
                XCTAssertEqual(restored.snapshot(for: .angleDynamic).ghostBallStyle, GhostBallStyle.none)
                XCTAssertNil(restored.general.ghostBallStyle)
                restored.apply(.grid, value: 1)
                XCTAssertEqual(restored.snapshot(for: .angleDynamic).ghostBallStyle, GhostBallStyle.none)
                restored.setGhostBallStyle(.init(ring: true, sphere: true), for: .pocketTolerance)
                XCTAssertNil(restored.snapshot(for: .pocketTolerance).ghostBallStyle)
                restored.resetGhostBallStyle(for: .angleDynamic)
                XCTAssertEqual(restored.snapshot(for: .angleDynamic).ghostBallStyle, .default)
                XCTAssertTrue(restored.snapshot(for: .angleDynamic).enabled(.grid))
            }
        }
    }

    func testGhostAppearanceChangesOnlyDisplayChildrenAndCannotReviveInvalidGeometry() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults())
        vm.setupScene()
        let ghost = try XCTUnwrap(vm.scene.ghostBallNode)
        XCTAssertFalse(ghost.isHidden)
        let positions = vm.scene.allBallNodes.mapValues { $0.simdTransform }
        let camera = vm.scene.cameraNode.simdTransform
        let metrics = [vm.cutAngleDegrees, vm.dOverR, vm.displacementMM, vm.offsetPercent]
        let rings = vm.scene.ghostRingNodes
        let center = ghost.simdPosition
        for style: GhostBallStyle in [.none, .init(ring: false, sphere: true), .init(ring: true, sphere: true), .default] {
            vm.applyGhostBallStyle(style)
            XCTAssertEqual(rings.map(\.isHidden), Array(repeating: !style.ring, count: rings.count))
            XCTAssertEqual(vm.scene.ghostSphereNode?.isHidden ?? true, !style.sphere)
            XCTAssertEqual(ghost.simdPosition, center)
            if let sphere = vm.scene.ghostSphereNode {
                XCTAssertEqual(sphere.simdWorldPosition, ghost.simdWorldPosition)
                XCTAssertNil(sphere.physicsBody)
                let mesh = try XCTUnwrap(sphere.childNodes.first?.geometry as? SCNSphere)
                XCTAssertEqual(Float(mesh.radius), AngleSceneCalculator.ballRadius)
            }
            XCTAssertEqual(vm.scene.allBallNodes.mapValues { $0.simdTransform }, positions)
            XCTAssertEqual(vm.scene.cameraNode.simdTransform, camera)
            XCTAssertEqual([vm.cutAngleDegrees, vm.dOverR, vm.displacementMM, vm.offsetPercent], metrics)
        }
        vm.selectedPocketIndex = -1
        vm.updateCalculations()
        vm.applyGhostBallStyle(.init(ring: true, sphere: true))
        XCTAssertTrue(ghost.isHidden, "A style choice cannot grant missing geometry")
    }

    private func defaults() throws -> UserDefaults {
        try XCTUnwrap(UserDefaults(suiteName: "AngleDynamicAssistTests.\(UUID().uuidString)"))
    }

    func testCuePlacementMovesBallBeforeCameraFollowsLegalDrop() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults())
        vm.setupScene()
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = CGSize(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        XCTAssertTrue(vm.requestPlayerView(.thirdPerson, animated: false))
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        let camera = try XCTUnwrap(vm.scene.cameraNode)
        let start = cue.simdPosition
        let heldPose = camera.simdTransform
        let heldPosition = camera.simdPosition
        let displacement: Float = start.x >= 0 ? -0.15 : 0.15
        vm.beginTableBallDrag(cue)
        XCTAssertTrue(rig.isHoldingP01CueDrag)
        for step in 1...6 {
            let position = start + SIMD3<Float>(displacement * Float(step) / 6, 0, 0)
            vm.dragMoved(node: cue, worldPosition: SCNVector3(position))
            rig.update(deltaTime: 1 / 60)
            XCTAssertEqual(camera.simdTransform, heldPose)
        }
        XCTAssertGreaterThan(simd_distance(cue.simdPosition, start), 0.05)
        vm.endTableBallDrag(cue)
        XCTAssertFalse(rig.isHoldingP01CueDrag)
        for _ in 0..<240 { rig.update(deltaTime: 1 / 60) }
        XCTAssertEqual(try XCTUnwrap(rig.p01Snapshot).shot.cue, cue.simdPosition)
        XCTAssertGreaterThan(simd_distance(camera.simdPosition, heldPosition), 0.01)
    }

    func testPocketChangeInTemporaryViewReturnsAlongNewDiagramDirection() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults())
        vm.setupScene()
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = CGSize(width: 874, height: 402)
        vm.setCameraMode(.perspective3D)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        let pocket = (vm.selectedPocketIndex + 1) % 6
        vm.beginTemporaryTopDown()
        XCTAssertTrue(vm.temporaryTopDownActive)
        vm.selectPocket(at: pocket)
        vm.endTemporaryTopDown()
        for _ in 0..<360 { rig.update(deltaTime: 1 / 60) }
        let aim = try XCTUnwrap(vm.currentPlayerAim)
        let shot = try XCTUnwrap(rig.p01Snapshot).shot
        XCTAssertLessThan(simd_distance(shot.aim, SIMD3(aim.x, aim.y, aim.z)), 0.0001)
        XCTAssertEqual(vm.selectedPocketIndex, pocket)
    }

    func testAngleAndGhostOptionsStayIndependentAcrossViewsAndRestore() throws {
        let store = try defaults()
        let vm = AngleDynamicViewModel(displayDefaults: store)
        vm.setupScene()
        XCTAssertTrue(vm.showsAngle && vm.showsGhost)
        let angle = vm.cutAngleDegrees
        let balls = vm.scene.allBallNodes.mapValues { $0.simdPosition }
        vm.showsGhost3D = true
        let solidGhost = try XCTUnwrap(vm.scene.ghostSphereNode)
        for mode in [AngleTrainingScene.CameraMode.topDown2D, .perspective3D] {
            vm.setCameraMode(mode)
            for mask in [3, 2, 0, 1, 3] {
                vm.showsAngle = mask & 1 != 0
                vm.showsGhost = mask & 2 != 0
                for refresh in [false, true] {
                    if refresh { vm.updateCalculations() }
                    XCTAssertEqual(vm.scene.angleArcNode?.isHidden, !vm.showsAngle)
                    XCTAssertEqual(vm.scene.ghostRingNodes.allSatisfy(\.isHidden), !vm.showsGhost)
                    XCTAssertEqual(vm.scene.diagramVisibleLabelIndices, (vm.showsAngle ? [0] : []) + [1, 2])
                    XCTAssertEqual(vm.scene.strikeLineNode?.isHidden, false)
                    XCTAssertEqual(vm.scene.pocketLineNode?.isHidden, false)
                    XCTAssertFalse(solidGhost.isHidden)
                    XCTAssertEqual(vm.cutAngleDegrees, angle)
                    XCTAssertEqual(vm.scene.allBallNodes.mapValues { $0.simdPosition }, balls)
                }
            }
        }
        vm.showsAngle = false; vm.showsGhost = false
        vm.showsAimLine = false; vm.showsAimLine = true
        XCTAssertEqual(vm.scene.angleArcNode?.isHidden, true)
        XCTAssertTrue(vm.scene.ghostRingNodes.allSatisfy(\.isHidden))
        let restored = AngleDynamicViewModel(displayDefaults: store)
        restored.setupScene()
        XCTAssertFalse(restored.showsAngle || restored.showsGhost)
        XCTAssertTrue(restored.showsGhost3D)
        XCTAssertEqual(restored.scene.angleArcNode?.isHidden, true)
        XCTAssertTrue(restored.scene.ghostRingNodes.allSatisfy(\.isHidden))
        vm.selectedPocketIndex = -1; vm.updateCalculations()
        vm.showsAngle = true; vm.showsGhost = true
        XCTAssertEqual(vm.scene.angleArcNode?.isHidden, true, "No stale diagram after losing the pocket")
        XCTAssertEqual(vm.scene.ghostBallNode?.isHidden, true)
    }

    func testAngleToggleInvalidatesAdaptiveLabelAndArcWithoutHidingLineLabels() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults()); vm.setupScene()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 874, height: 402))
        view.scene = vm.scene; view.pointOfView = vm.scene.cameraNode
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = view.bounds.size
        vm.scene.setCameraMode(.topDown2D, animated: false)
        rig.snapToTarget(); SCNTransaction.flush()
        let overlay = DiagramLabelOverlay()
        for enabled in [true, false, true] {
            vm.showsAngle = enabled
            overlay.update(scene: vm.scene, in: view)
            for index in 0..<3 {
                let label = try XCTUnwrap(view.subviews.compactMap { $0 as? UILabel }.first {
                    $0.accessibilityIdentifier == "angleDiagram.label.\(index)"
                })
                XCTAssertEqual(label.isHidden, index == 0 && !enabled)
            }
            let arc = try XCTUnwrap(view.layer.sublayers?.first { $0.name == "angleDiagram.arc" })
            XCTAssertEqual(arc.isHidden, !enabled)
        }
    }

    func testAllCombinationsPreserveRingBallsAndMetricsInBothViews() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults())
        vm.setupScene()
        let ring = try XCTUnwrap(vm.scene.ghostBallNode)
        let children = vm.scene.ghostRingNodes
        let geometries = children.map { $0.geometry }
        let colors = children.map { $0.geometry?.firstMaterial?.diffuse.contents as? UIColor }
        let hidden = children.map(\.isHidden)
        let angle = vm.cutAngleDegrees, pocket = vm.selectedPocketIndex
        let balls = vm.scene.allBallNodes.mapValues { $0.simdPosition }
        let root = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "angleDynamic.assists", recursively: false))
        for mode in [AngleTrainingScene.CameraMode.topDown2D, .perspective3D] {
            vm.setCameraMode(mode)
            for mask in 0..<8 {
                vm.showsGhost3D = mask & 1 != 0
                vm.showsAimPipe = mask & 2 != 0
                vm.showsPotPipe = mask & 4 != 0
                vm.updateCalculations()
                XCTAssertEqual(root.isHidden, mask & 6 == 0)
                XCTAssertEqual(vm.scene.ghostSphereNode?.isHidden ?? true, mask & 1 == 0)
                for (name, bit) in [("aimPipe", 2), ("potPipe", 4)] where mask != 0 {
                    let group = try XCTUnwrap(root.childNode(withName: "angleDynamic." + name, recursively: false))
                    XCTAssertEqual(group.isHidden, mask & bit == 0)
                    if mask & bit != 0 { XCTAssertFalse(group.childNodes.isEmpty) }
                }
                XCTAssertFalse(ring.isHidden)
                XCTAssertEqual(vm.scene.ghostRingNodes, children)
                for i in children.indices {
                    XCTAssertTrue(children[i].geometry === geometries[i])
                    XCTAssertEqual(children[i].geometry?.firstMaterial?.diffuse.contents as? UIColor, colors[i])
                    XCTAssertEqual(children[i].isHidden, hidden[i])
                }
                XCTAssertEqual(vm.cutAngleDegrees, angle)
                XCTAssertEqual(vm.selectedPocketIndex, pocket)
                XCTAssertEqual(vm.scene.allBallNodes.mapValues { $0.simdPosition }, balls)
            }
        }
        XCTAssertEqual(root.childNodes.count, 2)
        XCTAssertEqual(root.childNode(withName: "angleDynamic.aimPipe", recursively: false)?.childNodes.count, 3)
        XCTAssertEqual(root.childNode(withName: "angleDynamic.potPipe", recursively: false)?.childNodes.count, 3)
        let unrelated = AngleTrainingScene()
        unrelated.setupVisualizationNodes()
        XCTAssertNil(unrelated.rootNode.childNode(withName: "angleDynamic.assists", recursively: true))
    }

    func testUpdatesInvalidationAndTemporaryViewClone() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults())
        vm.setupScene()
        vm.showsGhost3D = true; vm.showsAimPipe = true; vm.showsPotPipe = true
        let root = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "angleDynamic.assists", recursively: false))
        let volume = try XCTUnwrap(vm.scene.ghostSphereNode)
        let cue = try XCTUnwrap(vm.scene.cueBallNode)
        vm.dragBegan(node: cue)
        vm.dragMoved(node: cue, worldPosition: SCNVector3(-0.55, cue.position.y, 0.08))
        vm.dragEnded(node: cue)
        XCTAssertTrue(vm.isFeasible)
        XCTAssertEqual(volume.simdWorldPosition, vm.scene.ghostBallNode?.simdWorldPosition)
        let clone = vm.scene.makeTemporaryTopDownRenderScene()
        XCTAssertNotNil(clone.rootNode.childNode(withName: "angleDynamic.assists", recursively: true))
        vm.selectedPocketIndex = -1; vm.updateCalculations()
        XCTAssertTrue(root.isHidden)
        vm.showsGhost3D = false; vm.showsGhost3D = true
        XCTAssertTrue(root.isHidden, "Toggling cannot revive stale geometry")
        vm.resetToDefaults()
        XCTAssertFalse(root.isHidden)
        vm.selectedPocketIndex = 99; vm.updateCalculations()
        XCTAssertTrue(root.isHidden)
        vm.resetToDefaults()
        vm.removeFromTable(try XCTUnwrap(vm.selectedTargetKey))
        XCTAssertTrue(root.isHidden)
    }

    func testRandomizationHidesAssistsUntilNewPositionsSettle() async throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults())
        vm.setupScene(); vm.showsGhost3D = true; vm.showsAimPipe = true
        let root = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "angleDynamic.assists", recursively: false))
        vm.randomizeBalls()
        XCTAssertTrue(root.isHidden)
        vm.showsPotPipe = true
        XCTAssertTrue(root.isHidden)
        try await Task.sleep(nanoseconds: 500_000_000)
        XCTAssertEqual(root.isHidden, !vm.isFeasible)
    }

    func testPreferencesAreIndependentAndPageScoped() throws {
        let store = try defaults()
        let vm = AngleDynamicViewModel(displayDefaults: store)
        XCTAssertFalse(vm.showsGhost3D || vm.showsAimPipe || vm.showsPotPipe)
        XCTAssertTrue(vm.showsAimLine && vm.showsPotLine)
        vm.showsAimLine = false
        let aimOff = AngleDynamicViewModel(displayDefaults: store)
        XCTAssertFalse(aimOff.showsAimLine)
        XCTAssertTrue(aimOff.showsPotLine)
        vm.showsPotLine = false
        vm.showsGhost3D = true; vm.showsPotPipe = true
        let restored = AngleDynamicViewModel(displayDefaults: store)
        XCTAssertFalse(restored.showsAimLine || restored.showsPotLine)
        XCTAssertTrue(restored.showsGhost3D && restored.showsPotPipe)
        XCTAssertFalse(restored.showsAimPipe)
        vm.showsGhost3D = false; vm.showsPotPipe = false
        XCTAssertTrue(restored.showsGhost3D && restored.showsPotPipe, "Existing scenes own independent display state")
    }

    func testLineVisibilityPreservesRingPipesAndMetricsAcrossCameraChanges() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults())
        vm.setupScene()
        vm.showsGhost3D = true; vm.showsAimPipe = true; vm.showsPotPipe = true
        let ring = try XCTUnwrap(vm.scene.ghostBallNode)
        let ringChildren = vm.scene.ghostRingNodes
        let angle = vm.cutAngleDegrees
        let root = try XCTUnwrap(vm.scene.rootNode.childNode(withName: "angleDynamic.assists", recursively: false))
        for mode in [AngleTrainingScene.CameraMode.topDown2D, .perspective3D] {
            vm.setCameraMode(mode)
            for mask in 0..<4 {
                vm.showsAimLine = mask & 1 != 0; vm.showsPotLine = mask & 2 != 0
                vm.updateCalculations()
                XCTAssertEqual(vm.scene.strikeLineNode?.isHidden, !vm.showsAimLine)
                XCTAssertEqual(vm.scene.pocketLineNode?.isHidden, !vm.showsPotLine)
                if !vm.showsAimLine {
                    XCTAssertEqual(vm.scene.rootNode.childNode(withName: "strikeContinuation", recursively: true)?.isHidden, true)
                }
                XCTAssertEqual(vm.scene.diagramVisibleLabelIndices, [0] + (vm.showsAimLine ? [1] : []) + (vm.showsPotLine ? [2] : []))
                XCTAssertFalse(ring.isHidden)
                XCTAssertEqual(vm.scene.ghostRingNodes, ringChildren)
                XCTAssertFalse(root.isHidden)
                XCTAssertTrue(root.childNodes.allSatisfy { !$0.isHidden })
                XCTAssertEqual(vm.cutAngleDegrees, angle)
            }
        }
        vm.selectedPocketIndex = -1; vm.updateCalculations()
        vm.showsAimLine = false; vm.showsAimLine = true
        XCTAssertEqual(vm.scene.strikeLineNode?.isHidden, true)
        vm.showsAimLine = false; vm.showsPotLine = false
        vm.resetToDefaults()
        XCTAssertEqual(vm.scene.strikeLineNode?.isHidden, true)
        XCTAssertEqual(vm.scene.pocketLineNode?.isHidden, true)
        let g = try XCTUnwrap(vm.scene.diagramLabelGeometry)
        vm.scene.updateVisualization(cueBall: g.cue, targetBall: g.target, pocket: g.pocket)
        XCTAssertEqual(vm.scene.strikeLineNode?.isHidden, false, "Shared consumers retain visible defaults")
        XCTAssertEqual(vm.scene.pocketLineNode?.isHidden, false)
    }

    func testAdaptiveLabelsTrackIndependentLinesAndInvalidateCache() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults()); vm.setupScene()
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 874, height: 402))
        view.scene = vm.scene; view.pointOfView = vm.scene.cameraNode
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = view.bounds.size
        vm.scene.setCameraMode(.topDown2D, animated: false)
        rig.snapToTarget(); SCNTransaction.flush()
        let overlay = DiagramLabelOverlay()
        for mask in [3, 2, 0, 1, 3] {
            vm.showsAimLine = mask & 1 != 0; vm.showsPotLine = mask & 2 != 0
            overlay.update(scene: vm.scene, in: view)
            for index in 0..<3 {
                let label = try XCTUnwrap(view.subviews.compactMap { $0 as? UILabel }.first {
                    $0.accessibilityIdentifier == "angleDiagram.label.\(index)"
                })
                XCTAssertEqual(label.isHidden, !vm.scene.diagramVisibleLabelIndices.contains(index))
            }
        }
    }

    func testPipeWidthAndSharedJointAcrossAnglesAndDirections() throws {
        let r = AngleSceneCalculator.ballRadius
        for rotation in stride(from: 0.0, to: 360.0, by: 30) {
            for cut in stride(from: -85.0, through: 85.0, by: 5) {
                let a = Float(rotation * .pi / 180), p = Float((rotation + cut) * .pi / 180)
                let aim = SIMD3<Float>(cos(a), 0, sin(a)), pot = SIMD3<Float>(cos(p), 0, sin(p))
                let g = SIMD3<Float>(0.13, 0.828575, -0.09)
                let shape = try XCTUnwrap(AngleDynamicAssistOverlay.pipeOutline(cue: g - aim * 0.5,
                    ghost: g, pocket: g + pot * 0.4, radius: r))
                XCTAssertEqual(shape.aim.filter { shape.pot.contains($0) }.count, 2)
                for (vertices, direction) in [(shape.aim, aim), (shape.pot, pot)] {
                    let side = SIMD3(-direction.z, 0, direction.x)
                    for v in vertices { XCTAssertEqual(abs(simd_dot(v - g, side)), r, accuracy: 0.000001) }
                }
            }
        }
        XCTAssertNil(AngleDynamicAssistOverlay.pipeOutline(cue: .zero, ghost: .zero, pocket: SIMD3(1, 0, 0), radius: r))
    }

    func testShortPipeRemainsConvexAndInsideEndpointAndJointPlanes() throws {
        let r = AngleSceneCalculator.ballRadius
        for cut in [-85.0, -45, 0, 45, 85] {
            let a = SIMD3<Float>(1, 0, 0)
            let angle = Float(cut * .pi / 180), p = SIMD3<Float>(cos(angle), 0, sin(angle))
            for length: Float in [0.001, 0.01, 0.1] {
                let cue = -a * length, pocket = p * length
                let shape = try XCTUnwrap(AngleDynamicAssistOverlay.pipeOutline(cue: cue, ghost: .zero, pocket: pocket, radius: r))
                for (polygon, endpoint, normal, sign) in [(shape.aim, cue, a, Float(-1)), (shape.pot, pocket, -p, Float(1))] {
                    XCTAssertGreaterThanOrEqual(polygon.count, 3)
                    for i in polygon.indices {
                        let v = polygon[i], next = polygon[(i + 1) % polygon.count], after = polygon[(i + 2) % polygon.count]
                        XCTAssertGreaterThanOrEqual(simd_dot(v - endpoint, normal), -0.000001)
                        XCTAssertGreaterThanOrEqual(sign * simd_dot(v, a + p), -0.000001)
                        XCTAssertGreaterThanOrEqual(simd_cross(next - v, after - next).y, -0.000001)
                    }
                }
            }
        }
    }

    func testCaptureCurrentSceneWithRingAndOptionalAssists() throws {
        let vm = AngleDynamicViewModel(displayDefaults: try defaults())
        vm.setupScene(); vm.setCameraMode(.perspective3D)
        let scene = vm.scene
        let camera = try XCTUnwrap(scene.cameraNode)
        let cue = try XCTUnwrap(scene.cueBallNode).position
        let ghost = try XCTUnwrap(scene.ghostBallNode).position
        let direction = simd_normalize(SIMD3(ghost.x - cue.x, 0, ghost.z - cue.z))
        camera.position = SCNVector3(cue.x - 0.28 * direction.x, scene.surfaceY + 0.40, cue.z - 0.28 * direction.z)
        camera.look(at: ghost, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene; renderer.pointOfView = camera
        renderer.delegate = scene.contactOcclusion
        for enabled in [false, true, false] {
            vm.showsGhost3D = enabled; vm.showsAimPipe = enabled; vm.showsPotPipe = enabled
            SCNTransaction.flush()
            let shot = renderer.snapshot(atTime: 0, with: CGSize(width: 1600, height: 1000), antialiasingMode: .multisampling4X)
            let attachment = XCTAttachment(image: shot)
            attachment.name = enabled ? "angle-assists-on" : "angle-assists-off"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}

@MainActor
final class V80SharedHostTests: XCTestCase {
    func testPageChoicesRemainIsolatedAndMultiBallViewsShareOneIdentity() throws {
        let name = "v80.shared." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = TablePreferencesStore(defaults: defaults)
        let pages: [TablePreferencePage] = [.dailyClearance, .composer, .snakePractice, .multiBallPractice, .customFormationPractice, .drillTryout]
        for page in pages { XCTAssertEqual(store.snapshot(for: page).ghostBallStyle, .default) }
        for page in pages {
            store.setGhostBallStyle(.init(ring: false, sphere: true), for: page)
            for other in pages where other != page { XCTAssertEqual(store.snapshot(for: other).ghostBallStyle, .default) }
            XCTAssertEqual(TablePreferencesStore(defaults: defaults).snapshot(for: page).ghostBallStyle, .init(ring: false, sphere: true))
            store.resetGhostBallStyle(for: page)
        }
        store.setGhostBallStyle(.none, for: .multiBallPractice3D)
        XCTAssertEqual(store.snapshot(for: .multiBallPractice).ghostBallStyle, GhostBallStyle.none)
        _ = store.beginTraining(.multiBall, source3D: true)
        XCTAssertEqual(store.snapshot(for: .multiBallPractice3D).ghostBallStyle, GhostBallStyle.none)
        store.apply(.trajectory, value: 2)
        XCTAssertEqual(store.snapshot(for: .multiBallPractice).ghostBallStyle, GhostBallStyle.none)
        for page: TablePreferencePage in [.customFormationEditor, .drillDetailPreview, .drillRecordPreview, .pocketTolerance, .bankPractice3D] {
            store.setGhostBallStyle(.none, for: page)
            XCTAssertNil(store.snapshot(for: page).ghostBallStyle)
        }
    }

    func testFrozenSequenceRefreshUsesRecordedShaftWithoutChangingShotOrBoard() throws {
        let steps = try XCTUnwrap(DrillTryoutBoardStore.formations(for: "drill_c029").first).steps
        XCTAssertGreaterThanOrEqual(steps.count, 3)
        for step in steps.prefix(3) {
            let vm = PositionPlayViewModel()
            vm.scene.tablePreferences = .init(ghostBallStyle: .default)
            vm.setupScene(loadsDefaultLayout: false)
            vm.isGuidedTryout = true
            vm.configureSequence([step]); vm.enterSequenceMode()
            defer { vm.exitSequenceMode(); vm.suspendAuthoringActivity() }
            let solved = try XCTUnwrap(vm.solvedShot)
            let board = vm.currentSnapshot().onTable.mapValues { [$0.x, $0.y] }
            let solves = vm.entryTiming["solveRequests", default: 0]
            for detail in [TrajectoryDetail.minimal, .core, .full] {
                vm.scene.tablePreferences?.values[.trajectory] = Double(detail.rawValue)
                vm.scene.tablePreferences?.ghostBallStyle = .init(ring: true, sphere: true)
                vm.refreshShotAssistVisibility()
                XCTAssertTrue(vm.solvedShot?.prediction.recorder === solved.prediction.recorder)
                XCTAssertEqual(vm.entryTiming["solveRequests", default: 0], solves)
                XCTAssertEqual(vm.currentSnapshot().onTable.mapValues { [$0.x, $0.y] }, board)
                XCTAssertEqual(vm.velocity, step.shot.velocity)
                XCTAssertEqual(vm.spinX, step.shot.spinX); XCTAssertEqual(vm.spinY, step.shot.spinY)
                XCTAssertEqual(vm.scene.lastCueAim?.x, solved.prediction.cueStrikeDirection.x)
                XCTAssertEqual(vm.scene.lastCueAim?.z, solved.prediction.cueStrikeDirection.z)
                if let hit = solved.prediction.firstCueImpact {
                    XCTAssertFalse(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
                    XCTAssertEqual(vm.scene.ghostBallNode?.position.x, hit.center.x)
                }
            }
            // A later board must not inherit the old step's prediction on a style refresh.
            vm.scene.cueBallNode?.position.x += 0.1
            vm.refreshShotAssistVisibility()
            XCTAssertTrue(try XCTUnwrap(vm.scene.ghostBallNode).isHidden)
        }
    }
}

@MainActor
final class V80SolverDisplayTests: XCTestCase {
    private func fixture() throws -> SolveShotSnapshot {
        let before = BoardSnapshot(onTable: [PositionPlayBall.cueKey: .init(x: 0.5, y: 0.36), "_1": .init(x: 0.5, y: 0.16)])
        let shot = PlannedShot(targetKey: "_1", pocket: "topCenter", velocity: 1.8, spinX: 0.65)
        let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before: before, shot: shot, surfaceY: BTTablePhysics.surfaceY))
        XCTAssertTrue(prediction.feasible, "Strong-spin fixture must be geometrically feasible")
        XCTAssertTrue(prediction.hasFinalTableState, "Strong-spin fixture must be a completed recording")
        let sol = PositionPlaySolution(shot: shot, prediction: prediction, cushionCount: 0,
            potted: prediction.objectPocketed, margin: 0, summary: "v80 fixture", satisfiesConstraint: true)
        return SolveShotSnapshot(before: before, shot: shot, prediction: prediction, solutions: [sol], currentIndex: 0,
            draft: nil, velocity: shot.velocity, spinX: shot.spinX, spinY: shot.spinY, allowSideSpin: true, basicPositionOnly: false)
    }
    private func verify(_ scene: AngleTrainingScene, prediction: ShotPrediction) throws {
        let ghost = try XCTUnwrap(scene.ghostBallNode)
        let hit = try XCTUnwrap(prediction.firstCueImpact)
        XCTAssertFalse(ghost.isHidden)
        XCTAssertEqual(ghost.position.x, hit.center.x, accuracy: 1e-6)
        XCTAssertEqual(ghost.position.z, hit.center.z, accuracy: 1e-6)
        let aim = try XCTUnwrap(scene.lastCueAim)
        XCTAssertEqual(aim.x, prediction.cueStrikeDirection.x, accuracy: 1e-6)
        XCTAssertEqual(aim.z, prediction.cueStrikeDirection.z, accuracy: 1e-6)
    }
    func testCushionSolversGhostAndLoupeUseActualContactAndKeepIdentity() async throws {
        let bank = BankShotViewModel(); bank.setupScene(); bank.requestPrimaryAction()
        let kick = DiamondSystemViewModel(); kick.setupScene(); kick.requestPrimaryAction()
        defer { bank.stopForDismissal(); kick.stopForDismissal() }
        let deadline = Date().addingTimeInterval(90)
        while (bank.isSolving || kick.isSolving), Date() < deadline { try await Task.sleep(for: .milliseconds(50)) }
        let bankP = try XCTUnwrap(bank.currentSolution?.prediction)
        let kickP = try XCTUnwrap(kick.currentSolution?.prediction)
        for (scene, p, closeup) in [(bank.scene, bankP, bank.solvedContactCloseup(for: bankP)),
                                     (kick.scene, kickP, kick.solvedContactCloseup(for: kickP))] {
            try verify(scene, prediction: p)
            XCTAssertEqual(try XCTUnwrap(closeup).targetBallNumber, 8)
            let hit = try XCTUnwrap(p.firstCueImpact)
            XCTAssertEqual(try XCTUnwrap(closeup?.ghost).x, CGFloat(hit.center.x), accuracy: 1e-6)
        }
        bank.cameraMode = .perspective3D; kick.cameraMode = .perspective3D
        bank.hides3DShotAssists = true; kick.hides3DShotAssists = true
        bank.applyGhostBallStyle(.init(ring: true, sphere: true)); kick.applyGhostBallStyle(.none)
        try verify(bank.scene, prediction: bankP); try verify(kick.scene, prediction: kickP)
        XCTAssertTrue(bank.currentSolution?.prediction.recorder === bankP.recorder)
        XCTAssertTrue(kick.currentSolution?.prediction.recorder === kickP.recorder)
        bank.adjustCurrentSolution(spinX: 0.4); kick.adjustCurrentSolution(spinX: -0.4)
        bank.refreshShotAssistVisibility(); kick.refreshShotAssistVisibility()
        // v81: a reference may remain while execution is revoked.
        try verify(bank.scene, prediction: bankP); try verify(kick.scene, prediction: kickP)
        XCTAssertFalse(bank.canStrike); XCTAssertFalse(kick.canStrike)
    }

    func testPlanningSolversStylesKeepRecordedInputAndRetainPendingReference() async throws {
        let snap = try fixture()
        let silu = SiluTrainerViewModel(); silu.setupScene()
        let three = PlanThreeViewModel(); three.setupScene()
        defer { silu.stopForDismissal(); three.stopForDismissal() }
        silu.restore(from: .init(snapshot: snap, selectedTargetKey: "_1", selectedPocketIndex: 4))
        three.restore(from: .init(snapshot: snap, ball1Key: "_1", ball2Key: nil, ball3Key: nil,
                                 pocket1Index: 4, pocket2Index: -1, armedRole: nil))
        let ready = Date().addingTimeInterval(20)
        while (silu.isComputing || three.isComputing), Date() < ready { try await Task.sleep(for: .milliseconds(50)) }
        let siluP = try XCTUnwrap(silu.currentSolution?.prediction)
        let threeP = try XCTUnwrap(three.currentSolution?.prediction)
        for style in [GhostBallStyle.default, .init(ring: false, sphere: true), .init(ring: true, sphere: true), .none] {
            silu.applyGhostBallStyle(style); three.applyGhostBallStyle(style)
            silu.refreshShotAssistVisibility(); three.refreshShotAssistVisibility()
            try verify(silu.scene, prediction: siluP); try verify(three.scene, prediction: threeP)
            XCTAssertTrue(silu.currentSolution?.prediction.recorder === siluP.recorder)
            XCTAssertTrue(three.currentSolution?.prediction.recorder === threeP.recorder)
        }
        silu.cameraMode = .perspective3D; three.cameraMode = .perspective3D
        silu.hides3DShotAssists = true; three.hides3DShotAssists = true
        try verify(silu.scene, prediction: siluP); try verify(three.scene, prediction: threeP)
        silu.adjustCurrentSolution(spinX: -0.65); three.adjustCurrentSolution(spinX: -0.65)
        silu.refreshShotAssistVisibility(); three.refreshShotAssistVisibility()
        try verify(silu.scene, prediction: siluP); try verify(three.scene, prediction: threeP)
        XCTAssertFalse(silu.canStrike); XCTAssertFalse(three.canStrike)
        let closeup = try XCTUnwrap(silu.solvedContactCloseup)
        let hit = try XCTUnwrap(siluP.firstCueImpact)
        XCTAssertEqual(try XCTUnwrap(closeup.ghost).x, CGFloat(hit.center.x), accuracy: 1e-6)
        let deadline = Date().addingTimeInterval(20)
        while (silu.isComputing || three.isComputing), Date() < deadline { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertFalse(silu.isComputing); XCTAssertFalse(three.isComputing)
        try verify(silu.scene, prediction: XCTUnwrap(silu.currentSolution).prediction)
        try verify(three.scene, prediction: XCTUnwrap(three.currentSolution).prediction)
    }
}

@MainActor
final class V80GeometryPageTests: XCTestCase {
    func testGeometricChoicesShareOnlyTheirOwnTrainingIdentity() throws {
        let name = "v80-geometry-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name)); defer { defaults.removePersistentDomain(forName: name) }
        let store = TablePreferencesStore(defaults: defaults)
        let pairs: [(TablePreferencePage, TablePreferencePage)] = [(.separationPractice2D, .separationPractice3D),
            (.twoBallPractice2D, .twoBallPractice3D), (.threeBallPractice2D, .threeBallPractice3D), (.kBallPractice2D, .kBallPractice3D)]
        for (flat, space) in pairs {
            XCTAssertEqual(store.snapshot(for: flat).ghostBallStyle, .default)
            store.setGhostBallStyle(.init(ring: false, sphere: true), for: space)
            XCTAssertEqual(store.snapshot(for: flat).ghostBallStyle, .init(ring: false, sphere: true))
            XCTAssertEqual(flat.ghostBallReference, "几何接触参考")
        }
        for page: TablePreferencePage in [.separationAngleAtlas, .cushionEnglishAtlas, .angleDynamic, .dailyClearance] {
            XCTAssertEqual(store.snapshot(for: page).ghostBallStyle, .default)
        }
    }
    func testAtlasStyleChangePreservesGeometricCenterAndExistingRoutes() async throws {
        let separation = SeparationAngleAtlasViewModel(); separation.setupScene()
        let cushion = CushionEnglishAtlasViewModel(); cushion.setupScene()
        defer { separation.suspendTeachingActivity(); cushion.suspendTeachingActivity() }
        let deadline = Date().addingTimeInterval(30)
        while (separation.isComputing || cushion.isComputing), Date() < deadline { try await Task.sleep(for: .milliseconds(50)) }
        for scene in [separation.scene, cushion.scene] {
            let ghost = try XCTUnwrap(scene.ghostBallNode)
            XCTAssertFalse(ghost.isHidden)
            let center = ghost.position, roots = scene.rootNode.childNodes.map(ObjectIdentifier.init)
            let camera = scene.cameraNode.transform
            for style in [GhostBallStyle.none, .init(ring: false, sphere: true), .init(ring: true, sphere: true), .default] {
                scene.ghostBallStyle = style
                XCTAssertEqual(ghost.position.x, center.x); XCTAssertEqual(ghost.position.y, center.y); XCTAssertEqual(ghost.position.z, center.z)
                XCTAssertEqual(scene.rootNode.childNodes.map(ObjectIdentifier.init), roots)
                XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, camera))
            }
        }
    }
}

@MainActor
final class V80AssessmentGhostTests: XCTestCase {
    func testStyleCannotRevealUnsubmittedAngleAnswerAndNextQuestionResetsEligibility() async throws {
        let suite = "v80-answer-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults); limiter.isPremium = true
        for mode: AngleTrainingScene.CameraMode in [.topDown2D, .perspective3D] {
            let vm = AimingQuizViewModel(limiter: limiter)
            vm.setupScene(initialCameraMode: mode)
            let ghost = try XCTUnwrap(vm.scene.ghostBallNode)
            let id = vm.run.current?.id
            vm.scene.tablePreferences = .init(ghostBallStyle: .init(ring: true, sphere: true))
            XCTAssertTrue(ghost.isHidden)
            XCTAssertNil(vm.scene.diagramLabelGeometry)
            XCTAssertEqual(vm.run.current?.id, id); XCTAssertEqual(vm.run.firstAnswers.count, 0)
            vm.toggleAimingAssist()
            XCTAssertFalse(ghost.isHidden); XCTAssertNil(vm.scene.diagramLabelGeometry)
            let center = ghost.position
            vm.scene.ghostBallStyle = .none
            vm.scene.ghostBallStyle = .init(ring: false, sphere: true)
            XCTAssertEqual(ghost.position.x, center.x); XCTAssertEqual(ghost.position.z, center.z)
            XCTAssertEqual(vm.run.firstAnswers.count, 0)
            vm.toggleAimingAssist(); XCTAssertTrue(ghost.isHidden)
            vm.scene.ghostBallStyle = .init(ring: true, sphere: true)
            XCTAssertTrue(ghost.isHidden, "Appearance cannot undo the phase gate")
            vm.openAnswerInput(); vm.userInput = "45"; vm.submitAnswer()
            XCTAssertEqual(vm.phase, .showingResult); XCTAssertFalse(ghost.isHidden)
            XCTAssertNotNil(vm.scene.diagramLabelGeometry)
            XCTAssertEqual(vm.run.firstAnswers.count, 1)
            for _ in 0..<100 where !vm.canAdvance { try await Task.sleep(nanoseconds: 5_000_000) }
            XCTAssertTrue(vm.canAdvance)
            vm.advanceToNext()
            XCTAssertEqual(vm.phase, .observing); XCTAssertTrue(ghost.isHidden)
            XCTAssertNil(vm.scene.diagramLabelGeometry)
        }
    }
    func testAngleAndAccuracyOptIntoGhostWithoutEnablingOtherAssessments() throws {
        let suite = "v80-assessment-menu-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let store = TablePreferencesStore(defaults: defaults)
        store.setGhostBallStyle(.init(ring: true, sphere: true), for: .sceneAiming3D)
        XCTAssertEqual(store.snapshot(for: .sceneAiming2D).ghostBallStyle, .init(ring: true, sphere: true))
        store.setGhostBallStyle(.init(ring: false, sphere: true), for: .accuracy3D)
        XCTAssertEqual(store.snapshot(for: .accuracy2D).ghostBallStyle, .init(ring: false, sphere: true))
        XCTAssertEqual(store.snapshot(for: .sceneAiming2D).ghostBallStyle, .init(ring: true, sphere: true))
        for page: TablePreferencePage in [.aimPointScene2D, .aimPointScene3D,
            .bankPractice2D, .bankPractice3D, .kickPractice2D, .kickPractice3D, .defensePractice2D, .defensePractice3D,
            .pocketTolerance, .massePractice, .jumpPractice, .customFormationEditor, .drillDetailPreview, .drillRecordPreview] {
            store.setGhostBallStyle(.init(ring: true, sphere: true), for: page)
            XCTAssertNil(store.snapshot(for: page).ghostBallStyle)
        }
    }
}

@MainActor
final class V80SpatialGhostTests: XCTestCase {
    typealias R = SpatialPracticeRecord
    func testRealSpatialContactsKeepXYZAndMissesNeverUseLandingAsGhost() throws {
        let y=BTTablePhysics.surfaceY+BallPhysics.radius, cue=SCNVector3(-0.65,y,0)
        var airHits=0, groundedHits=0
        for distance:Float in [0.12,0.4,1.1] { for elevation:Double in [15,50] {
            let target=SCNVector3(cue.x+distance,y,0)
            let input=R.Input(yaw:0,speed:4,spinX:0,spinY:0,elevation:elevation)
            let board=[PositionPlayBall.cueKey:R.Pose(position:.init(cue),rotation:[0,0,0,1],disposition:"bed"),
                "_1":R.Pose(position:.init(target),rotation:[0,0,0,1],disposition:"bed")]
            let prediction=ShotPredictor.simulateFree(cueBall:cue,aimDir:input.aim,velocity:4,spinX:0,spinY:0,
                surfaceY:BTTablePhysics.surfaceY,balls:[.init(name:"_1",position:target)],maxEvents:3000,maxTime:40,
                simulationModel:.spatialPractice,elevation:input.radians,buildPolylines:false)
            let shot=try XCTUnwrap(R.freeze(prediction:prediction,input:input,before:board))
            if let impact=prediction.firstCueImpact {
                let center=try XCTUnwrap(R.ghostCenter(shot))
                XCTAssertEqual(center.x,impact.center.x,accuracy:1e-5)
                XCTAssertEqual(center.y,impact.center.y,accuracy:1e-5)
                XCTAssertEqual(center.z,impact.center.z,accuracy:1e-5)
                if center.y>y+0.001 { airHits+=1 } else { groundedHits+=1 }
                let scene=AngleTrainingScene();scene.setupScene();scene.setupVisualizationNodes()
                scene.ghostBallStyle = .init(ring:true,sphere:true);scene.placeSpatialGhost(at:center)
                XCTAssertEqual(scene.ghostBallNode!.position.y,center.y)
                for ring in scene.ghostRingNodes {
                    XCTAssertLessThan(abs(ring.worldPosition.y-scene.surfaceY),0.01)
                }
                scene.ghostBallStyle = .none;scene.ghostBallStyle = .init(ring:true,sphere:true)
                XCTAssertEqual(scene.ghostBallNode!.position.y,center.y)
            } else { XCTAssertNil(R.ghostCenter(shot)) }
            let decoded=try PropertyListDecoder().decode(R.Shot.self,from:PropertyListEncoder().encode(shot))
            XCTAssertEqual(decoded.firstCollisionTime,shot.firstCollisionTime)
        } }
        XCTAssertGreaterThan(airHits,0);XCTAssertGreaterThan(groundedHits,0)
        let input=R.Input(yaw:0,speed:4,spinX:0,spinY:0,elevation:50)
        let p=ShotPredictor.simulateFree(cueBall:cue,aimDir:input.aim,velocity:4,spinX:0,spinY:0,
            surfaceY:BTTablePhysics.surfaceY,balls:[],maxEvents:3000,maxTime:40,simulationModel:.spatialPractice,
            elevation:input.radians,buildPolylines:false)
        let miss=try XCTUnwrap(R.freeze(prediction:p,input:input,before:[PositionPlayBall.cueKey:
            .init(position:.init(cue),rotation:[0,0,0,1],disposition:"bed")]))
        XCTAssertNotNil(miss.landing);XCTAssertNil(R.ghostCenter(miss))
    }
    func testSpatialCollisionBoundaryUsesCushionAndRenderedMeshKeepsHeight() throws {
        let scene=AngleTrainingScene();scene.setupScene(recipe:.plainLegacy)
        let y=scene.surfaceY+BallPhysics.radius, cue=PositionPlayBall.cueKey
        let samples=(0...3).map { i in R.Sample(time:Float(i),position:.init(SCNVector3(Float(i)*0.1,y+Float(i)*0.02,0)),rotation:[0,0,0,1],hidden:false) }
        let shot=R.Shot(firstCollisionTime:1,firstContactTime:2,firstContactKeys:["_1"],id:UUID(),
            geometryVersion:SpatialPracticeGeometry.version,input:.init(),before:[:],after:[:],paths:[cue:samples],duration:3,maximumHeight:0.06,landing:nil)
        let parts=SpatialShotRendering.segments(shot,key:cue,detail:.full,usesFirstCollision:true)
        XCTAssertEqual(parts.map(\.dashed),[false,true]);XCTAssertEqual(parts[0].points.count,2)
        XCTAssertEqual(parts[1].points.first!.x,0.1);XCTAssertEqual(parts[1].points.last!.y,y+0.06,accuracy:1e-6)
        let root=SCNNode()
        XCTAssertTrue(SpatialShotRendering.appendBallRoute(shot,key:cue,detail:.full,to:root,scene:scene,usesFirstCollision:true))
        let source=try XCTUnwrap(root.childNodes.first?.childNodes.first?.geometry?.sources(for:.vertex).first)
        let ys:[Float]=source.data.withUnsafeBytes { bytes in (0..<source.vectorCount).map {
            bytes.loadUnaligned(fromByteOffset:source.dataOffset+$0*source.dataStride+4,as:Float.self) } }
        // User correction: display lift is relative to cloth, not ball-center Y.
        // The source XYZ and first-collision boundary remain unchanged.
        XCTAssertEqual(ys.reduce(0,+)/Float(ys.count),scene.tableRouteHeight+0.01,accuracy:1e-6)
        XCTAssertEqual(samples[0].position.scene.y,y,accuracy:1e-6)
        XCTAssertEqual(samples[3].position.scene.y,y+0.06,accuracy:1e-6)
        let events:[ShotEvent]=[.init(time:2,kind:.ballBall(ballA:ShotInput.cueBallName,ballB:"_1")),
            .init(time:1,kind:.ballCushion(ball:ShotInput.cueBallName))]
        XCTAssertEqual(R.firstCueCollisionTime(events),1)
    }
    func testSpatialStyleLineModesAndPendingPreviewShareIdentity() async throws {
        let suite="v80-spatial-"+UUID().uuidString
        let defaults=try XCTUnwrap(UserDefaults(suiteName:suite));defer { defaults.removePersistentDomain(forName:suite) }
        let vm=SpatialPracticeViewModel(defaults:defaults,ownerContext:CurrentOwnerContext(defaults:defaults))
        vm.setupScene();defer { vm.suspendTeachingActivity() };vm.loadExample(0)
        for _ in 0..<500 where vm.previewShot == nil { try await Task.sleep(for:.milliseconds(20)) }
        let shot=try XCTUnwrap(vm.previewShot),count=vm.completedSolves,input=vm.input
        let expected=try XCTUnwrap(R.ghostCenter(shot))
        for style:GhostBallStyle in [.default,.init(ring:true,sphere:true),.init(ring:false,sphere:true),.none] {
            vm.scene.ghostBallStyle=style
            for mode:TrajectoryDetail in [.minimal,.core,.full] {
                var prefs=TablePreferenceSnapshot(ghostBallStyle:style)
                prefs.values[.trajectory]=Double(mode.rawValue);prefs.values[.shows3DTrajectory]=1
                vm.applyPreferences(prefs)
                XCTAssertEqual(vm.previewShot?.id,shot.id);XCTAssertEqual(vm.completedSolves,count)
                XCTAssertEqual(vm.input,input);XCTAssertFalse(vm.scene.ghostBallNode!.isHidden)
                XCTAssertEqual(vm.scene.ghostBallNode!.position.y,expected.y)
                if mode == .minimal { XCTAssertNotNil(vm.scene.rootNode.childNode(withName:"freeAimPreview",recursively:false)) }
                prefs.values[.shows3DTrajectory]=0;vm.applyPreferences(prefs)
                XCTAssertFalse(vm.scene.ghostBallNode!.isHidden,"Line switch cannot hide the independent ghost")
            }
        }
        vm.updateInput { $0.speed=3.5 }
        XCTAssertNil(vm.previewShot, "The old display cannot authorize the new input")
        XCTAssertEqual(vm.displayedShotForTesting?.id, shot.id)
        XCTAssertFalse(vm.scene.ghostBallNode!.isHidden)
        XCTAssertEqual(vm.scene.ghostBallNode!.position.y, expected.y)
        for _ in 0..<500 where vm.previewShot == nil { try await Task.sleep(for:.milliseconds(20)) }
        XCTAssertEqual(vm.previewShot?.input.speed,3.5)
    }
}

@MainActor
final class V80IllustrationBoundaryTests: XCTestCase {
    func testIllustrationPresetKeepsGeometricGhostAndLegacyRingWithoutPagePreference() throws {
        let scene=AngleTrainingScene();scene.setupScene(recipe:.plainLegacy);scene.setupVisualizationNodes()
        scene.tablePreferences = .init(values:[.separation:0])
        let y=scene.surfaceY+BallPhysics.radius
        var p=ShotPredictor.simulateFree(cueBall:SCNVector3(-0.4,y,0),aimDir:SCNVector3(1,0,0),velocity:1,
            spinX:0.65,spinY:0,surfaceY:scene.surfaceY,balls:[])
        p.ghost=SCNVector3(0.2,y,0.3)
        XCTAssertNil(p.firstCueImpact)
        var nodes:[SCNNode]=[]
        let context=TrajectoryRenderer.Context(prediction:p,targetKey:"_1",pocket:nil,surfaceY:scene.surfaceY)
        TrajectoryRenderer.draw(prediction:p,options:.illustration,context:context,scene:scene,into:&nodes,detailOverride:.full)
        let ghost=try XCTUnwrap(scene.ghostBallNode)
        XCTAssertFalse(ghost.isHidden);XCTAssertEqual(ghost.position.x,p.ghost.x);XCTAssertEqual(ghost.position.z,p.ghost.z)
        XCTAssertEqual(scene.ghostRingNodes.count,17);XCTAssertNil(scene.ghostSphereNode)
        XCTAssertTrue(scene.ghostRingNodes.allSatisfy { !$0.isHidden })
        nodes.forEach { $0.removeFromParentNode() };nodes=[]
        TrajectoryRenderer.draw(prediction:p,options:.positionPlay,context:context,scene:scene,into:&nodes,detailOverride:.full)
        XCTAssertTrue(ghost.isHidden,"Interactive no-hit preview cannot reuse an illustration's geometric ghost")
    }
}

#if DEBUG
extension AngleDynamicAssistTests {
    func testDynamicAngleReadingsKeepShiftOffsetAndOverlapSeparate() {
        let en = CueLanguage.english, cn = CueLanguage.simplified, tw = CueLanguage.traditional
        let angle = 30.0
        let radius = Double(AngleSceneCalculator.ballRadius) * 1000
        let values = AngleDynamicReadout(enabled: true, angle: angle, thickness: AngleSceneCalculator.thicknessName(cutAngle: angle),
            ratio: AngleSceneCalculator.lateralDisplacement(cutAngle: angle),
            millimeters: AngleSceneCalculator.lateralDisplacementMM(cutAngle: angle, ballRadius: radius),
            percent: AngleSceneCalculator.contactPointOffset(cutAngle: angle) * 100)
        XCTAssertEqual(values.cut, "30°")
        XCTAssertEqual(values.ratio, "1.00")
        XCTAssertEqual(values.distance, "28.6mm")
        XCTAssertEqual(values.offset, "50%")
        XCTAssertEqual(values.thickness, "半球")
        XCTAssertEqual(tw.dynamicThickness(values.thickness), "半顆球")
        XCTAssertEqual(en.dynamicThickness(values.thickness), "Half-ball hit")
        XCTAssertEqual(en.dynamicThickness(values.thickness, compact: true), "1/2 ball")
        let samples: [(Double, String, String)] = [(0,"全球","Full hit"), (14.5,"3/4 球","3/4 ball"),
            (30,"半球","1/2 ball"), (48.6,"1/4 球","1/4 ball"), (70,"—","—"), (81,"极薄球","Very thin")]
        for (degrees, raw, compact) in samples {
            XCTAssertEqual(AngleSceneCalculator.thicknessName(cutAngle: degrees), raw)
            XCTAssertEqual(cn.dynamicThickness(raw), raw)
            XCTAssertEqual(en.dynamicThickness(raw, compact: true), compact)
        }
        let hidden = AngleDynamicReadout(enabled: false, angle: angle, thickness: "半球", ratio: 1,
                                         millimeters: radius, percent: 50)
        XCTAssertEqual([hidden.cut, hidden.thickness, hidden.ratio, hidden.distance, hidden.offset],
                       ["—", "—", "—", "—", "—"])
        XCTAssertEqual(tw.dynamicMessage("白球遮挡进球路线"), tw.text(.multiCueInWay))
        XCTAssertEqual(en.dynamicMessage("有球遮挡进球路线"), "Another ball blocks the shot.")
        XCTAssertEqual(en.dynamicMessage("附近没有可用网格点，请先移开其它球。"), en.text(.dynamicGridNearby))
        XCTAssertEqual(en.dynamicMessage("暂时无法生成合法网格球形。"), en.text(.dynamicGridGenerate))
        XCTAssertTrue(en.dynamicMessage("球形暂时无法吸附，已保留原位并关闭吸附。").contains("snapping is now off"))
        XCTAssertEqual(tw.dynamicMessage("自訂 · 白球遮挡进球路线"), "自訂 · 白球遮挡进球路线")
        XCTAssertEqual(en.dynamicThickness("旧值"), "旧值")
    }

    func testDynamicLanguageProjectionPreservesLiveTableAndPreferenceState() throws {
        let prefs = try defaults()
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let vm = AngleDynamicViewModel(displayDefaults: prefs, boardMemory: BoardMemory(page: "angle", root: root))
        vm.setupScene()
        XCTAssertTrue(vm.showsFeasibleMetrics)
        let snapshot = [vm.cutAngleDegrees, vm.dOverR, vm.displacementMM, vm.offsetPercent]
        let positions = vm.scene.allBallNodes.mapValues { $0.simdTransform }
        let target = vm.selectedTargetKey, pocket = vm.selectedPocketIndex
        let raw = vm.thicknessName, error = vm.infeasibleReason
        let switches = [vm.showsAimLine, vm.showsPotLine, vm.showsAngle, vm.showsAimPipe, vm.showsPotPipe, vm.multipleTargetsEnabled]
        let config = vm.gridConfiguration
        for language in CueLanguage.allCases {
            let reading = AngleDynamicReadout(enabled: vm.showsFeasibleMetrics, angle: vm.cutAngleDegrees,
                thickness: vm.thicknessName, ratio: vm.dOverR, millimeters: vm.displacementMM, percent: vm.offsetPercent)
            XCTAssertEqual(reading.cut, "\(Int(snapshot[0].rounded()))°")
            XCTAssertEqual(reading.distance, String(format: "%.1fmm", snapshot[2]))
            XCTAssertFalse(language.dynamicThickness(reading.thickness).isEmpty)
            XCTAssertEqual(language.dynamicMessage(error), "")
            XCTAssertEqual(snapshot, [vm.cutAngleDegrees, vm.dOverR, vm.displacementMM, vm.offsetPercent])
            XCTAssertEqual(vm.thicknessName, raw)
            XCTAssertEqual(vm.infeasibleReason, error)
            XCTAssertEqual(vm.selectedTargetKey, target)
            XCTAssertEqual(vm.selectedPocketIndex, pocket)
            XCTAssertEqual(switches, [vm.showsAimLine, vm.showsPotLine, vm.showsAngle, vm.showsAimPipe, vm.showsPotPipe, vm.multipleTargetsEnabled])
            XCTAssertEqual(config.density, vm.gridConfiguration.density)
            XCTAssertEqual(config.snapping, vm.gridConfiguration.snapping)
            XCTAssertEqual(vm.scene.allBallNodes.mapValues { $0.simdTransform }, positions)
        }
        vm.selectedPocketIndex = -1
        XCTAssertFalse(vm.showsFeasibleMetrics)
    }
}
#endif
