import XCTest
import SceneKit
import Metal
@testable import CuePhys

/// Rendered equivalence checks; simulator timings are not phone performance evidence.
@MainActor
final class Daily3DClothPerformanceTests: XCTestCase {
    func testLiveReferenceClothAcrossClearanceAndFreePlay() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        for page in [TablePreferencePage.dailyClearance, .freePlay] {
            let scene = AngleTrainingScene()
            scene.tablePreferencePage = page
            if page == .dailyClearance { scene.configureDailyClearanceRendering() }
            else { scene.configureReferenceTableRendering() }
            scene.setupScene()
            if !TableRenderBaseline.enabled {
                XCTAssertNil(scene.liveCloth)
                continue
            }
            let lighting = try XCTUnwrap(scene.liveCloth, "\(page) \(scene.safeClothSupportState)")
            let digest = device.supports32BitFloatFiltering
                ? LiveClothProgram.fieldDigest : LiveClothProgram.analyticDigest
            XCTAssertEqual(LiveClothProgram.hash(lighting.program), digest)
            XCTAssertNil(LiveClothProgram.make(from: lighting.original + " ", filtering: device.supports32BitFloatFiltering))
            XCTAssertEqual(lighting.contact.boundSlots(for: lighting.material)?.count, 16)
            let copy = scene.makeTemporaryTopDownRenderShell()
            var copies: [SCNNode: SCNNode] = [:]
            scene.synchronizeTemporaryTopDownScene(copy, copies: &copies)
            var mirrors: [SCNMaterial] = []
            copy.rootNode.enumerateChildNodes { node, _ in
                mirrors += (node.geometry?.materials ?? []).filter { $0.name == "TaiNi" }
            }
            XCTAssertFalse(mirrors.isEmpty)
            XCTAssertTrue(mirrors.allSatisfy { $0 !== lighting.material && $0.shaderModifiers?[.surface] == lighting.original })
            _ = scene.applyClothColor(.burgundy)
            scene.configureBallInstances(["_3", "_1"])
            lighting.contact.updateClonedPositions()
            scene.synchronizeTemporaryTopDownScene(copy, copies: &copies)
            let slots = try XCTUnwrap(lighting.contact.boundSlots(for: lighting.material))
            XCTAssertTrue(slots[1] === scene.allBallNodes["_3"])
            XCTAssertTrue(slots[2] === scene.allBallNodes["_1"])
            XCTAssertTrue(scene.liveCloth === lighting)
            XCTAssertEqual(lighting.material.shaderModifiers?[.surface], lighting.program)
            if page == .dailyClearance {
                lighting.restore(on: lighting.material)
                XCTAssertEqual(lighting.material.shaderModifiers?[.surface], lighting.original)
                XCTAssertEqual(lighting.contact.boundSlots(for: lighting.material)?.count, 16)
            } else {
                scene.configureBallInstances((0..<16).map { _ in PositionPlayBall.instanceKey(number: 1) })
                XCTAssertNil(scene.liveCloth)
                XCTAssertEqual(scene.contactOcclusion?.capacity, 32)
                XCTAssertNotEqual(lighting.material.shaderModifiers?[.surface], lighting.program)
            }
        }
    }

    /// Compare the installed program and the original on the same moving-ball
    /// fixture. A deliberately altered surface must also be visible in the pixels.
    func testReferenceTablePlaybackClothFrames() throws {
        try XCTSkipUnless(TableRenderBaseline.enabled, "Requires the baseline comparison build")
        let scene = AngleTrainingScene()
        scene.tablePreferencePage = .bankShot
        scene.configureReferenceTableRendering()
        scene.setupScene()
        let light = try XCTUnwrap(scene.liveCloth)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        let size = CGSize(width: 640, height: 400)
        renderer.scene = scene
        renderer.autoenablesDefaultLighting = false
        renderer.pointOfView = scene.cameraNode
        renderer.delegate = scene.contactOcclusion
        let rig = try XCTUnwrap(scene.cameraRig)
        rig.viewportSize = size
        scene.setCameraMode(.perspective3D, animated: false)
        scene.hideAllBalls()
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        scene.showBall(key: "_1", scenePosition: SCNVector3(0, y, 0))
        func capture(_ surface: String) throws -> [UInt8] {
            var mods = try XCTUnwrap(light.material.shaderModifiers)
            mods[.surface] = surface
            light.material.shaderModifiers = mods
            SCNTransaction.flush()
            _ = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .none)
            return try pixels(renderer.snapshot(atTime: 1, with: size, antialiasingMode: .none))
        }
        defer { light.material.shaderModifiers?[.surface] = light.program }
        for i in 0..<3 {
            let cue = SCNVector3(0, y, 0.4 - Float(i) * 0.11)
            scene.showBall(key: PositionPlayBall.cueKey, scenePosition: cue)
            if i == 0 {
                XCTAssertTrue(rig.observeWholeTable(yaw: .pi / 2))
            } else if i == 1 {
                rig.enterAiming(cueBallPosition: cue, targetDirection: SCNVector3(0, 0, -1), entryZoom: 0.25)
            }
            for _ in 0..<180 { rig.update(deltaTime: 1/60) }
            let original = try capture(light.original)
            let candidate = try capture(light.program)
            let control = try capture(light.original + "\n_surface.emission.rgb=float3(1.0,0.0,0.0);\n")
            XCTAssertNotEqual(original, control, "The camera must see the cloth")
            XCTAssertEqual(original.count, candidate.count)
            var peak = 0, changed = 0, total = 0, controlTotal = 0
            for j in original.indices where j % 4 != 3 {
                let delta = abs(Int(original[j]) - Int(candidate[j]))
                peak = max(peak, delta)
                total += delta
                if delta > 0 { changed += 1 }
                controlTotal += abs(Int(original[j]) - Int(control[j]))
            }
            XCTAssertLessThan(total, controlTotal)
            print("ClothFrame index=\(i) max=\(peak) changedRGB=\(changed) sum=\(total) control=\(controlTotal) pixels=\(original.count/4)")
        }
    }

    /// Exercises the real SCNNode subclass that crashed generic clone() on a hold.
    func testTemporaryTopDownSnapshotCopiesRealPocketMarkersWithoutSourceWrites() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(mobileRendering: false)
        scene.installReferenceRoom()
        let markers = scene.addPocketMarkers()
        XCTAssertEqual(markers.count, 6)
        XCTAssertTrue(markers.allSatisfy { $0 is PocketLeatherMarker })
        let table = try XCTUnwrap(scene.tableNode)
        scene.showBall(key: PositionPlayBall.cueKey,
            scenePosition: SCNVector3(0, scene.surfaceY + AngleSceneCalculator.ballRadius, 0))
        let cue = try XCTUnwrap(scene.cueBallNode)
        let cueStick = try XCTUnwrap(scene.cueStick)
        scene.updateCueStick(cueBallPosition: cue.position, aimDirection: SCNVector3(1, 0, 0))
        XCTAssertFalse(cueStick.rootNode.isHidden)
        let camera = try XCTUnwrap(scene.cameraNode)
        let originalFOV = camera.camera?.fieldOfView
        let originalProjection = camera.camera?.usesOrthographicProjection

        // Newly attached marker presentation nodes still have identity world matrices
        // until SceneKit evaluates this tree. Exercise the actual rendered fixture before
        // freezing it, just as a long press captures an already displayed live scene.
        let sourceRenderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        sourceRenderer.scene = scene
        sourceRenderer.pointOfView = camera
        sourceRenderer.autoenablesDefaultLighting = false
        SCNTransaction.flush()
        _ = sourceRenderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        for marker in markers {
            let presented = marker.presentation.simdWorldTransform
            let model = marker.simdWorldTransform
            var error: Float = 0
            for column in 0..<4 {
                for row in 0..<4 {
                    XCTAssertTrue(presented[column][row].isFinite && model[column][row].isFinite)
                    error = max(error, abs(presented[column][row] - model[column][row]))
                }
            }
            XCTAssertLessThanOrEqual(error, 1e-5,
                "Rendered static marker fixture must be synchronized: node=\(marker.name ?? "<unnamed>") maxElementDifference=\(error); presented=\(presented); model=\(model)")
        }

        var sourceNodes: [SCNNode] = []
        scene.rootNode.enumerateHierarchy { node, _ in sourceNodes.append(node) }
        let sourceState = sourceNodes.map { node in
            (node.parent, node.transform, node.pivot, node.isHidden, node.opacity,
             node.geometry, node.geometry?.materials ?? [])
        }
        let sourceMaterials = sourceNodes.flatMap { $0.geometry?.materials ?? [] }
        let materialState = sourceMaterials.map { ($0.shaderModifiers, $0.diffuse.contents as? NSObject) }

        let snapshot = scene.makeTemporaryTopDownRenderScene()
        XCTAssertTrue(snapshot !== scene)
        // TP08: only the exterior branding subtree is omitted. The separate
        // cloth print remains visible and must participate in the full comparison.
        let brandName = TableBranding.nodePrefix + "root"
        let exterior = try XCTUnwrap(table.childNode(withName: brandName, recursively: true))
        XCTAssertNil(snapshot.rootNode.childNode(withName: brandName, recursively: true))
        XCTAssertNotNil(snapshot.rootNode.childNode(withName: TableBranding.clothNodeName, recursively: true))
        XCTAssertNil(snapshot.rootNode.childNode(withName: "reference_room", recursively: true))
        XCTAssertNil(snapshot.rootNode.childNode(withName: "trainingCamera", recursively: true))
        let cueStickCopy = try XCTUnwrap(snapshot.rootNode.childNode(withName: "cueStick", recursively: true))
        XCTAssertNil(snapshot.rootNode.childNode(withName: "ground_visual", recursively: true))
        XCTAssertNil(snapshot.rootNode.childNode(withName: "ground_contact_shadow", recursively: true))
        for marker in markers {
            let copy = try XCTUnwrap(snapshot.rootNode.childNode(withName: try XCTUnwrap(marker.name), recursively: true))
            XCTAssertFalse(copy is PocketLeatherMarker, "Snapshot must use base nodes, not invoke marker initialization")
            XCTAssertTrue(copy !== marker)
            XCTAssertEqual(copy.childNodes.count, marker.childNodes.count)
        }
        var largestWorldElementDifference: Float = 0
        var largestWorldDifferenceNode = "none"
        func checkTree(_ source: SCNNode, _ copy: SCNNode) {
            XCTAssertTrue(copy !== source)
            XCTAssertTrue(type(of: copy) == SCNNode.self)
            if let sourceGeometry = source.geometry {
                guard let copiedGeometry = copy.geometry else { XCTFail("Missing mirrored geometry"); return }
                XCTAssertFalse(copiedGeometry === sourceGeometry, "Independent renderers must own independent mesh caches")
                XCTAssertEqual(copiedGeometry.sources.map(\.data),sourceGeometry.sources.map(\.data))
                XCTAssertEqual(copiedGeometry.elements.map(\.data),sourceGeometry.elements.map(\.data))
                XCTAssertEqual(copiedGeometry.materials,sourceGeometry.materials,"Selection feedback remains live")
            } else { XCTAssertNil(copy.geometry) }
            let actualWorld = copy.simdWorldTransform
            let expectedWorld = source.presentation.simdWorldTransform
            var maximumDifference: Float = 0
            var finiteElements = true
            for column in 0..<4 {
                for row in 0..<4 {
                    let actual = actualWorld[column][row]
                    let expected = expectedWorld[column][row]
                    finiteElements = finiteElements && actual.isFinite && expected.isFinite
                    maximumDifference = max(maximumDifference, abs(actual - expected))
                }
            }
            let nodeName = source.name ?? "<unnamed>"
            if maximumDifference > largestWorldElementDifference {
                largestWorldElementDifference = maximumDifference
                largestWorldDifferenceNode = nodeName
            }
            XCTAssertTrue(finiteElements, "Nonfinite world matrix at node=\(nodeName); actual=\(actualWorld); expected=\(expectedWorld)")
            // Parent multiplication can recompose frozen transforms with Float rounding.
            // This bound applies to each matrix element (translation entries are meters).
            XCTAssertLessThanOrEqual(maximumDifference, 1e-5,
                "node=\(nodeName) maxWorldElementDifference=\(maximumDifference); actual=\(actualWorld); expected=\(expectedWorld)")
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(copy.pivot, source.presentation.pivot))
            XCTAssertEqual(copy.isHidden, source.isHidden)
            XCTAssertEqual(copy.renderingOrder, source.renderingOrder)
            XCTAssertEqual(copy.categoryBitMask, source.categoryBitMask)
            XCTAssertFalse(copy.hasActions)
            XCTAssertTrue(copy.animationKeys.isEmpty)
            XCTAssertNil(copy.physicsBody)
            let expected = source.childNodes.filter { $0 !== exterior }
            XCTAssertEqual(copy.childNodes.count, expected.count)
            for (child, childCopy) in zip(expected, copy.childNodes) {
                XCTAssertEqual(childCopy.name, child.name)
                checkTree(child, childCopy)
            }
        }
        checkTree(table, try XCTUnwrap(snapshot.rootNode.childNode(withName: try XCTUnwrap(table.name), recursively: false)))
        checkTree(cue, try XCTUnwrap(snapshot.rootNode.childNode(withName: try XCTUnwrap(cue.name), recursively: false)))
        checkTree(cueStick.rootNode, cueStickCopy)
        print("TemporaryTopDownClone maxWorldElementDifference=\(largestWorldElementDifference) node=\(largestWorldDifferenceNode)")
        let sourceLightIDs = Set(sourceNodes.compactMap { $0.light }.map(ObjectIdentifier.init))
        var snapshotLights: [SCNLight] = []
        snapshot.rootNode.enumerateHierarchy { node, _ in
            if let light = node.light { snapshotLights.append(light) }
        }
        XCTAssertEqual(snapshotLights.count, sourceNodes.compactMap { $0.light }.count)
        XCTAssertTrue(snapshotLights.allSatisfy { !sourceLightIDs.contains(ObjectIdentifier($0)) })
        for (node, saved) in zip(sourceNodes, sourceState) {
            XCTAssertTrue(node.parent === saved.0)
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(node.transform, saved.1))
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(node.pivot, saved.2))
            XCTAssertEqual(node.isHidden, saved.3)
            XCTAssertEqual(node.opacity, saved.4)
            XCTAssertTrue(node.geometry === saved.5)
            XCTAssertEqual(node.geometry?.materials.map(ObjectIdentifier.init) ?? [], saved.6.map(ObjectIdentifier.init))
        }
        for (material, saved) in zip(sourceMaterials, materialState) {
            XCTAssertEqual(material.shaderModifiers, saved.0)
            XCTAssertEqual(material.diffuse.contents as? NSObject, saved.1)
        }
        XCTAssertEqual(camera.camera?.fieldOfView, originalFOV)
        XCTAssertEqual(camera.camera?.usesOrthographicProjection, originalProjection)
    }

    func testS8IndependentOverlayMeshMatchesNativeImportedGeometryPixels() throws {
        let source = AngleTrainingScene()
        source.configureDailyClearanceRendering(); source.setupScene()
        var pairs: [(SCNNode,SCNNode)] = []
        let overlay = source.makeTemporaryTopDownRenderScene { pairs.append(($0,$1)) }
        let camera = SCNNode(); camera.camera = SCNCamera()
        camera.camera!.usesOrthographicProjection = true
        camera.camera!.orthographicScale = 1.5
        camera.position = SCNVector3(0,5.8,0)
        camera.look(at:SCNVector3(0,0.8,0),up:SCNVector3(0,0,-1),localFront:SCNVector3(0,0,-1))
        overlay.rootNode.addChildNode(camera)
        let renderer = SCNRenderer(device:try XCTUnwrap(MTLCreateSystemDefaultDevice()),options:nil)
        renderer.scene = overlay; renderer.pointOfView = camera; renderer.autoenablesDefaultLighting = false
        let size = CGSize(width:640,height:320)
        _ = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
        let isolated = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
        // Sequential, single-renderer baseline uses the actual imported geometry. It
        // deliberately avoids the two-renderer sharing that caused the runtime abort.
        for (original,copy) in pairs { copy.geometry = original.geometry }
        SCNTransaction.flush()
        _ = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
        let native = renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling4X)
        let a = try pixels(isolated), b = try pixels(native)
        XCTAssertEqual(a.count,b.count)
        let error = zip(a,b).reduce(0.0) { $0 + abs(Double($1.0)-Double($1.1)) } / Double(a.count) / 255
        print("S8 imported overlay normalized pixel MAE=\(error)")
        for (name,image) in [("s8-independent-mesh",isolated),("s8-native-mesh-reference",native)] {
            let attachment = XCTAttachment(image:image); attachment.name = name; attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertLessThan(error,0.005,"Mesh isolation must preserve native vertex formats and rendering")
    }

    private var output: URL {
        #if targetEnvironment(simulator)
        return URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("build/daily-3d-20260927/cloth-visuals")
        #else
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("daily-3d-cloth-visuals")
        #endif
    }

    func testReferenceAndEquivalentClothVisuals() throws {
        try XCTSkipUnless(FileManager.default.fileExists(atPath: output.appendingPathComponent("run").path),
                          "Explicit daily 3D visual diagnostic required")
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering()
        scene.setupScene(mobileRendering: true)
        scene.hideAllBalls()
        let board = BreakSimulator.breakShot(rack: RackLayout.make(.chineseEightBall, seed: 52), power: 8)
        XCTAssertTrue(board.settled)
        XCTAssertGreaterThanOrEqual(board.board.onTable.count, 10)
        for (key, point) in board.board.onTable {
            scene.showBall(key: key, scenePosition: PositionPlayShotSolver.scenePoint(point, surfaceY: scene.surfaceY))
        }
        let size = CGSize(width: 1400, height: 800)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode; renderer.delegate = scene.contactOcclusion
        renderer.autoenablesDefaultLighting = false
        let rig = try XCTUnwrap(scene.cameraRig)
        rig.viewportSize = size
        scene.setCameraMode(.perspective3D, animated: false)
        let reference = MobileReferenceLighting.directShadowShader(ballCount: scene.allBallNodes.count, profile: .reflection)
        var seen = Set<ObjectIdentifier>()
        var materials: [(SCNMaterial, String)] = []
        scene.rootNode.enumerateHierarchy { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" && seen.insert(ObjectIdentifier(material)).inserted {
                if let source = material.shaderModifiers?[.surface] { materials.append((material, source)) }
            }
        }
        XCTAssertFalse(materials.isEmpty)
        for (_, source) in materials { XCTAssertTrue(source.contains(reference), "Reference shader must be the actual installed daily cloth") }
        func install(_ shader: String) {
            for (material, source) in materials {
                var modifiers = material.shaderModifiers ?? [:]
                modifiers[.surface] = source.replacingOccurrences(of: reference, with: shader)
                material.shaderModifiers = modifiers
            }
        }
        func capture() throws -> (UIImage, [UInt8]) {
            SCNTransaction.flush()
            let image = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X)
            return (image, try pixels(image))
        }
        func warmCapture() throws -> (UIImage, [UInt8]) {
            for _ in 0..<4 { _ = try capture() }
            return try capture()
        }
        var rows: [[String: Any]] = []
        for pose in ["overview", "low-aim", "pocket", "top-down-regression"] {
            if pose == "overview" { XCTAssertTrue(rig.observeWholeTable(yaw: .pi / 2)) }
            else if pose == "low-aim" {
                rig.enterAiming(cueBallPosition: SCNVector3(0, scene.surfaceY + AngleSceneCalculator.ballRadius, 0.4),
                                targetDirection: SCNVector3(0, 0, -1), entryZoom: 0.25)
            } else if pose == "pocket" {
                rig.observe(at: SCNVector3(1.2, scene.surfaceY, 0.58))
                rig.handlePinch(scale: 1.8)
            }
            for _ in 0..<180 { rig.update(deltaTime: 1/60) }
            if pose == "top-down-regression" { scene.setCameraMode(.topDown2D, animated: false) }
            install(reference)
            let before = try warmCapture()
            XCTAssertEqual(before.1, try capture().1, "Reference must be stable before comparison")
            if pose == "overview" {
                // A deliberate material change must be observable. Otherwise
                // stale pipelines or blank snapshots could falsely pass every variant.
                install(reference + "\n_surface.emission.rgb=float3(1.0,0.0,0.0);\n")
                let control = try warmCapture()
                XCTAssertNotEqual(before.1, control.1, "The capture must respond to the installed cloth shader")
                try XCTUnwrap(control.0.pngData()).write(to: output.appendingPathComponent("shader-change-control.png"))
                install(reference)
                XCTAssertEqual(before.1, try warmCapture().1, "Reference must recover after the control")
            }
            try XCTUnwrap(before.0.pngData()).write(to: output.appendingPathComponent("\(pose)-reference.png"))
            for (name, merge, factor) in [("merged", true, false), ("factored", false, true), ("combined", true, true)] {
                let candidate = MobileReferenceLighting.directShadowShader(ballCount: scene.allBallNodes.count,
                    profile: .reflection, mergesSupport: merge, factorsBRDF: factor)
                XCTAssertNotEqual(candidate, reference)
                install(candidate)
                let after = try warmCapture()
                var maximum = 0, changed = 0, total = 0
                for index in before.1.indices where index % 4 != 3 {
                    let difference = abs(Int(before.1[index]) - Int(after.1[index]))
                    maximum = max(maximum, difference); total += difference
                    if difference > 0 { changed += 1 }
                }
                rows.append(["pose": pose, "candidate": name, "maximumRGBDifference": maximum,
                             "changedChannels": changed, "meanRGBDifference": Double(total) / Double(Int(size.width * size.height) * 3)])
                try XCTUnwrap(after.0.pngData()).write(to: output.appendingPathComponent("\(pose)-\(name).png"))
                // Algebraically equivalent Float evaluation may cross one 8-bit
                // rounding boundary; larger changes require investigation.
                XCTAssertLessThanOrEqual(maximum, factor ? 1 : 0, "\(pose)/\(name) altered the reference image")
            }
            install(reference)
            XCTAssertEqual(before.1, try warmCapture().1, "Restored reference must match; shader warmup cannot hide drift")
        }
        try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
            .write(to: output.appendingPathComponent("comparison.json"))
    }

    private func pixels(_ image: UIImage) throws -> [UInt8] {
        let cg = try XCTUnwrap(image.cgImage)
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { raw in
            let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: cg.width, height: cg.height,
                bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        }
        return bytes
    }
}

/// Wave 4 / R3: only the redundant initial reconciliation changes. These tests
/// compare that exact call sequence, not simulator frame rate or thermal behavior.
@MainActor
final class TemporaryTopDownSingleSyncTests: XCTestCase {
    func testSingleInitialSyncMatchesLegacyTreeAndMutationContracts() throws {
        for isolatedMaterials in [false, true] {
            let source = AngleTrainingScene()
            source.isolatesTemporaryTopDownMaterials = isolatedMaterials
            source.lightingEnvironment.contents = UIColor.gray
            source.lightingEnvironment.intensity = 1.3
            source.lightingEnvironment.contentsTransform = SCNMatrix4MakeRotation(0.3, 0, 1, 0)
            let material = SCNMaterial()
            material.lightingModel = .constant
            material.diffuse.contents = UIColor.blue
            material.transparency = 0.8
            material.isDoubleSided = true
            let parent = SCNNode(geometry: SCNBox(width: 0.4, height: 0.2, length: 0.3, chamferRadius: 0))
            parent.name = "singleSync.parent"
            parent.geometry?.materials = [material]
            parent.position = SCNVector3(0.2, 0.1, -0.3)
            parent.eulerAngles = SCNVector3(0.1, 0.2, 0.3)
            parent.pivot = SCNMatrix4MakeTranslation(0.02, 0.03, 0.04)
            parent.opacity = 0.7
            parent.castsShadow = false
            parent.renderingOrder = 17
            parent.categoryBitMask = 3
            parent.movabilityHint = .movable
            parent.constraints = [SCNBillboardConstraint(), SCNLookAtConstraint(target: source.rootNode)]
            parent.runAction(.wait(duration: 100), forKey: "source-clock")
            source.rootNode.addChildNode(parent)
            let child = SCNNode(geometry: SCNSphere(radius: 0.05))
            child.name = "singleSync.child"
            child.position = SCNVector3(0.1, 0.2, 0.3)
            child.isHidden = true
            parent.addChildNode(child)
            let removed = SCNNode(geometry: SCNBox(width: 0.02, height: 0.02, length: 0.02, chamferRadius: 0))
            removed.name = "singleSync.removed"
            child.addChildNode(removed)
            let room = SCNNode()
            room.name = "reference_room"
            room.isHidden = true
            source.rootNode.addChildNode(room)
            let light = SCNNode()
            light.name = "singleSync.roomLight"
            light.light = SCNLight()
            light.light?.type = .ambient
            light.light?.intensity = 250
            room.addChildNode(light)
            let sourceCamera = topDownCamera(surfaceY: 0)
            room.addChildNode(sourceCamera)
            let sourceRenderer = try renderer(scene: source, camera: sourceCamera)
            func evaluateSource() {
                SCNTransaction.flush()
                _ = sourceRenderer.snapshot(atTime: 0, with: CGSize(width: 32, height: 32), antialiasingMode: .none)
            }
            evaluateSource()

            var oldCopies: [SCNNode: SCNNode] = [:]
            let legacy = source.makeTemporaryTopDownRenderScene { oldCopies[$0] = $1 }
            XCTAssertFalse(legacy.rootNode.childNodes.isEmpty, "The existing one-shot API remains immediately populated")
            source.synchronizeTemporaryTopDownScene(legacy, copies: &oldCopies)
            let candidate = source.makeTemporaryTopDownRenderShell()
            XCTAssertTrue(candidate.rootNode.childNodes.isEmpty, "A shell must not perform the removed reconciliation")
            assertEnvironment(candidate, matches: source)
            assertEnvironment(legacy, matches: source)
            var newCopies: [SCNNode: SCNNode] = [:]
            source.synchronizeTemporaryTopDownScene(candidate, copies: &newCopies)
            try assertCopies(oldCopies, newCopies, isolatedMaterials: isolatedMaterials)
            XCTAssertNil(newCopies[room], "The 3D room is not part of the transparent cutout")
            XCTAssertTrue(try XCTUnwrap(newCopies[light]).isHidden, "Excluded-room ancestor visibility still applies to copied lights")
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(parent.pivot, SCNMatrix4MakeTranslation(0.02, 0.03, 0.04)))
            XCTAssertTrue(parent.geometry?.firstMaterial === material)
            XCTAssertNotNil(parent.action(forKey: "source-clock"))
            let initialCopy = try XCTUnwrap(newCopies[parent])
            let initialGeometry = try XCTUnwrap(initialCopy.geometry)
            let removedCopy = try XCTUnwrap(newCopies[removed])

            // A shared material remains live; isolated snapshots retain their copy.
            material.diffuse.contents = UIColor.orange
            XCTAssertEqual(initialGeometry.firstMaterial?.diffuse.contents as? UIColor,
                           isolatedMaterials ? UIColor.blue : UIColor.orange)
            SCNTransaction.begin()
            SCNTransaction.disableActions = true
            parent.position = SCNVector3(-0.3, 0.4, 0.2)
            parent.pivot = SCNMatrix4MakeScale(1.1, 0.9, 1.2)
            parent.opacity = 0.4
            parent.isHidden = true
            child.isHidden = false
            room.isHidden = false
            removed.removeFromParentNode()
            source.rootNode.addChildNode(child)
            let inserted = SCNNode(geometry: SCNCylinder(radius: 0.04, height: 0.1))
            inserted.name = "singleSync.inserted"
            parent.addChildNode(inserted)
            let replacement = SCNSphere(radius: 0.09)
            replacement.materials = [material]
            parent.geometry = replacement
            SCNTransaction.commit()
            evaluateSource()
            source.synchronizeTemporaryTopDownScene(legacy, copies: &oldCopies)
            source.synchronizeTemporaryTopDownScene(candidate, copies: &newCopies)
            try assertCopies(oldCopies, newCopies, isolatedMaterials: isolatedMaterials)
            XCTAssertTrue(newCopies[parent] === initialCopy, "Existing node identity survives reconciliation")
            XCTAssertFalse(initialCopy.geometry === initialGeometry, "A replaced source geometry gets an independent new mesh")
            XCTAssertFalse(initialCopy.geometry === replacement)
            XCTAssertNil(newCopies[removed])
            XCTAssertNil(removedCopy.parent)
            XCTAssertTrue(newCopies[inserted]?.parent === newCopies[parent])
            XCTAssertTrue(newCopies[child]?.parent === candidate.rootNode)
            XCTAssertFalse(try XCTUnwrap(newCopies[light]).isHidden)
            XCTAssertTrue(parent.geometry === replacement)
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(parent.pivot, SCNMatrix4MakeScale(1.1, 0.9, 1.2)))
            XCTAssertTrue(child.parent === source.rootNode)
        }
    }

    func testFirstOverlayFrameMatchesLegacyForSharedAndIsolatedMaterials() throws {
        let source = try dailyScene()
        let sourceRenderer = try renderer(scene: source, camera: try XCTUnwrap(source.cameraNode))
        SCNTransaction.flush()
        _ = sourceRenderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        for isolatedMaterials in [false, true] {
            source.isolatesTemporaryTopDownMaterials = isolatedMaterials
            var oldCopies: [SCNNode: SCNNode] = [:]
            let legacy = source.makeTemporaryTopDownRenderScene { oldCopies[$0] = $1 }
            source.synchronizeTemporaryTopDownScene(legacy, copies: &oldCopies)
            let candidate = source.makeTemporaryTopDownRenderShell()
            var newCopies: [SCNNode: SCNNode] = [:]
            source.synchronizeTemporaryTopDownScene(candidate, copies: &newCopies)
            try assertCopies(oldCopies, newCopies, isolatedMaterials: isolatedMaterials)
            let oldCamera = topDownCamera(surfaceY: source.surfaceY)
            let newCamera = topDownCamera(surfaceY: source.surfaceY)
            legacy.rootNode.addChildNode(oldCamera)
            candidate.rootNode.addChildNode(newCamera)
            let oldRenderer = try renderer(scene: legacy, camera: oldCamera)
            let newRenderer = try renderer(scene: candidate, camera: newCamera)
            SCNTransaction.flush()
            // No warmup snapshot of either overlay: compare each renderer's first frame.
            let size = CGSize(width: 640, height: 320)
            let before = oldRenderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
            let after = newRenderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
            let name = isolatedMaterials ? "isolated-materials" : "shared-materials"
            attach(before, name: "R3-\(name)-legacy-first-frame")
            attach(after, name: "R3-\(name)-single-sync-first-frame")
            let expected = try pixels(before)
            let actual = try pixels(after)
            assertNonemptyTransparentTable(expected)
            let changed = zip(actual, expected).filter { $0 != $1 }.count
            print("R3 \(name) firstFrameRGBAChangedBytes=\(changed) totalBytes=\(expected.count)")
            XCTAssertTrue(actual == expected, "R3 \(name): removing the duplicate sync must preserve every first-frame RGBA byte; changed=\(changed)")
        }
    }

    func testCoordinatorFirstPopulationReuseResizeAndReactivation() throws {
        let source = try dailyScene()
        let rig = try XCTUnwrap(source.cameraRig)
        // Daily's host opts the rig into P01 separately from scene rendering.
        // Mirror that production entry instead of setting individual control flags.
        rig.configurePlayerCameraControls(daily: true, policy: .p01Replayable, anchoredP01Transitions: true)
        rig.viewportSize = CGSize(width: 874, height: 402)
        XCTAssertTrue(rig.enterPlayerView(.thirdPerson, cue: try XCTUnwrap(source.cueBallNode).position,
                                         aim: SCNVector3(1, 0, 0), duration: 0))
        XCTAssertEqual(rig.cameraPolicy, .p01Replayable)
        XCTAssertNotNil(rig.p01Snapshot)
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 874, height: 402))
        window.addSubview(view)
        view.scene = source
        view.pointOfView = source.cameraNode
        view.autoenablesDefaultLighting = false
        view.antialiasingMode = .multisampling4X
        view.isPlaying = false
        view.rendersContinuously = false
        let coordinator = AngleSceneView.Coordinator(scene: source, cameraMode: .perspective3D, interactionMode: .cameraControl)
        coordinator.scnView = view
        defer {
            rig.endTemporaryTopDown()
            coordinator.removeTemporaryTopDownOverlay()
            coordinator.stopRenderLoop()
            view.pointOfView = nil
            view.scene = nil
            view.removeFromSuperview()
            window.isHidden = true
        }
        let sourceRenderer = try renderer(scene: source, camera: try XCTUnwrap(source.cameraNode))
        SCNTransaction.flush()
        _ = sourceRenderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        let table = try XCTUnwrap(source.tableNode)
        let tableName = try XCTUnwrap(table.name)
        let sourceCamera = try XCTUnwrap(source.cameraNode)
        XCTAssertTrue(rig.usesMergedCamera)
        XCTAssertTrue(rig.usesTwoViewCameraControls)
        func cameraState() -> (simd_float4x4, CGFloat?, Bool?) {
            (sourceCamera.simdTransform, sourceCamera.camera?.fieldOfView, sourceCamera.camera?.usesOrthographicProjection)
        }
        func assertCameraUnchanged(_ expected: (simd_float4x4, CGFloat?, Bool?)) {
            XCTAssertTrue(sourceCamera.simdTransform == expected.0, "The temporary renderer must not move the live 3D camera")
            XCTAssertEqual(sourceCamera.camera?.fieldOfView, expected.1)
            XCTAssertEqual(sourceCamera.camera?.usesOrthographicProjection, expected.2)
        }
        for standardTable in [false, true] {
            coordinator.usesStandardTemporaryTable = standardTable
            view.frame = CGRect(x: 0, y: 0, width: 874, height: 402)
            rig.viewportSize = view.bounds.size
            coordinator.twoViewReadableFrameInWindow = view.convert(view.bounds.insetBy(dx: 80, dy: 40), to: nil)
            let initialCamera = cameraState()
            XCTAssertTrue(rig.beginTemporaryTopDown(aim: SCNVector3(1, 0, 0)))
            coordinator.updateTemporaryTopDownOverlay()
            let overlay = try XCTUnwrap(view.subviews.compactMap { $0 as? SCNView }.first)
            let renderScene = try XCTUnwrap(overlay.scene)
            let tableCopy = try XCTUnwrap(renderScene.rootNode.childNode(withName: tableName, recursively: false))
            let overlayCamera = try XCTUnwrap(overlay.pointOfView)
            var expectedCopies: [SCNNode: SCNNode] = [:]
            let reference = source.makeTemporaryTopDownRenderScene { expectedCopies[$0] = $1 }
            source.synchronizeTemporaryTopDownScene(reference, copies: &expectedCopies)
            XCTAssertEqual(nodeCount(renderScene.rootNode), nodeCount(reference.rootNode) + 1,
                           "The first Coordinator update must include the full tree plus its camera")
            XCTAssertEqual(nodeCount(tableCopy), nodeCount(try XCTUnwrap(expectedCopies[table])))
            XCTAssertEqual(overlay.frame, standardTable ? view.bounds.insetBy(dx: 80, dy: 40) : view.bounds)
            XCTAssertFalse(overlay.isOpaque)
            XCTAssertEqual(overlay.backgroundColor, UIColor.clear)
            XCTAssertFalse(overlay.isPlaying)
            XCTAssertFalse(overlay.rendersContinuously)
            XCTAssertEqual(overlay.antialiasingMode, view.antialiasingMode)
            XCTAssertEqual(overlay.autoenablesDefaultLighting, view.autoenablesDefaultLighting)

            let firstRenderer = try renderer(scene: renderScene, camera: overlayCamera)
            let image = firstRenderer.snapshot(atTime: 0, with: overlay.bounds.size, antialiasingMode: overlay.antialiasingMode)
            attach(image, name: "R3-Coordinator-\(standardTable ? "inset" : "full")-first-frame")
            assertNonemptyTransparentTable(try pixels(image))
            coordinator.updateTemporaryTopDownOverlay()
            XCTAssertTrue(overlay.scene === renderScene)
            XCTAssertTrue(overlay.pointOfView === overlayCamera)
            XCTAssertTrue(renderScene.rootNode.childNode(withName: tableName, recursively: false) === tableCopy)
            assertCameraUnchanged(initialCamera)

            let oldScale = overlayCamera.camera?.orthographicScale
            view.frame = CGRect(x: 0, y: 0, width: 768, height: 1024)
            rig.viewportSize = view.bounds.size
            coordinator.twoViewReadableFrameInWindow = view.convert(view.bounds.insetBy(dx: 60, dy: 100), to: nil)
            // A viewport change may legitimately update the live camera. Only the
            // following overlay update must preserve that already-resolved pose.
            let resizedCamera = cameraState()
            coordinator.updateTemporaryTopDownOverlay()
            XCTAssertTrue(overlay.scene === renderScene, "Resizing reuses the populated scene")
            XCTAssertTrue(renderScene.rootNode.childNode(withName: tableName, recursively: false) === tableCopy)
            XCTAssertEqual(overlay.frame, standardTable ? view.bounds.insetBy(dx: 60, dy: 100) : view.bounds)
            XCTAssertNotEqual(overlayCamera.camera?.orthographicScale, oldScale)
            let resized = firstRenderer.snapshot(atTime: 0, with: overlay.bounds.size, antialiasingMode: overlay.antialiasingMode)
            attach(resized, name: "R3-Coordinator-\(standardTable ? "inset" : "full")-resized")
            assertNonemptyTransparentTable(try pixels(resized))

            rig.endTemporaryTopDown()
            coordinator.updateTemporaryTopDownOverlay()
            XCTAssertTrue(view.subviews.compactMap { $0 as? SCNView }.isEmpty)
            XCTAssertNil(overlay.scene)
            XCTAssertTrue(rig.beginTemporaryTopDown(aim: SCNVector3(1, 0, 0)))
            coordinator.updateTemporaryTopDownOverlay()
            let reactivated = try XCTUnwrap(view.subviews.compactMap { $0 as? SCNView }.first)
            XCTAssertFalse(reactivated === overlay)
            let reactivatedScene = try XCTUnwrap(reactivated.scene)
            XCTAssertFalse(reactivatedScene === renderScene)
            XCTAssertEqual(nodeCount(reactivatedScene.rootNode), nodeCount(reference.rootNode) + 1)
            XCTAssertNotNil(reactivatedScene.rootNode.childNode(withName: tableName, recursively: false))
            assertCameraUnchanged(resizedCamera)
            rig.endTemporaryTopDown()
            coordinator.updateTemporaryTopDownOverlay()
        }
    }

    func testCoordinatorReactivationWithInvalidStageKeepsCompleteTreeAndRecovers() throws {
        let source = try dailyScene()
        let rig = try XCTUnwrap(source.cameraRig)
        // Daily's host opts the rig into P01 separately from scene rendering.
        // Mirror that production entry instead of setting individual control flags.
        rig.configurePlayerCameraControls(daily: true, policy: .p01Replayable, anchoredP01Transitions: true)
        rig.viewportSize = CGSize(width: 874, height: 402)
        XCTAssertTrue(rig.enterPlayerView(.thirdPerson, cue: try XCTUnwrap(source.cueBallNode).position,
                                         aim: SCNVector3(1, 0, 0), duration: 0))
        XCTAssertEqual(rig.cameraPolicy, .p01Replayable)
        XCTAssertNotNil(rig.p01Snapshot)
        let window = UIWindow(windowScene: try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first))
        let view = SCNView(frame: CGRect(x: 0, y: 0, width: 874, height: 402))
        window.addSubview(view)
        view.scene = source
        view.pointOfView = source.cameraNode
        view.autoenablesDefaultLighting = false
        view.antialiasingMode = .multisampling4X
        view.isPlaying = false
        view.rendersContinuously = false
        let coordinator = AngleSceneView.Coordinator(scene: source, cameraMode: .perspective3D, interactionMode: .cameraControl)
        coordinator.scnView = view
        coordinator.usesStandardTemporaryTable = true
        defer {
            rig.endTemporaryTopDown()
            coordinator.removeTemporaryTopDownOverlay()
            coordinator.stopRenderLoop()
            view.isPlaying = false
            view.rendersContinuously = false
            view.pointOfView = nil
            view.scene = nil
            view.removeFromSuperview()
            window.isHidden = true
        }
        let stage = view.bounds.insetBy(dx: 80, dy: 40)
        coordinator.twoViewReadableFrameInWindow = view.convert(stage, to: nil)
        coordinator.updateViewport(view.bounds.size)
        let sourceRenderer = try renderer(scene: source, camera: try XCTUnwrap(source.cameraNode))
        SCNTransaction.flush()
        _ = sourceRenderer.snapshot(atTime: 0, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
        XCTAssertTrue(rig.beginTemporaryTopDown(aim: SCNVector3(1, 0, 0)))
        coordinator.updateTemporaryTopDownOverlay()
        let overlay = try XCTUnwrap(view.subviews.compactMap { $0 as? SCNView }.first)
        let initialScene = try XCTUnwrap(overlay.scene)
        let initialCamera = try XCTUnwrap(overlay.pointOfView)
        let initialCameraTransform = initialCamera.simdTransform
        let initialScale = initialCamera.camera?.orthographicScale
        let tableName = try XCTUnwrap(source.tableNode?.name)
        let initialTable = try XCTUnwrap(initialScene.rootNode.childNode(withName: tableName, recursively: false))
        let initialNodeCount = nodeCount(initialScene.rootNode)
        let initialTableCount = nodeCount(initialTable)
        let activation = rig.temporaryTopDownActivationCount
        XCTAssertFalse(rig.beginTemporaryTopDown(aim: SCNVector3(1, 0, 0)), "Beginning an active hold must not create a new activation")
        XCTAssertEqual(rig.temporaryTopDownActivationCount, activation)

        // VM end/begin callbacks can precede the next UIView/display-link update.
        // Keep the old SCNView attached, so rebuilding replaces a visible scene.
        rig.endTemporaryTopDown()
        XCTAssertTrue(rig.beginTemporaryTopDown(aim: SCNVector3(1, 0, 0)))
        XCTAssertEqual(rig.temporaryTopDownActivationCount, activation + 1)
        let offscreen = view.bounds.offsetBy(dx: view.bounds.width + 100, dy: 0)
        coordinator.twoViewReadableFrameInWindow = view.convert(offscreen, to: nil)
        coordinator.updateViewport(view.bounds.size)
        XCTAssertTrue(view.convert(try XCTUnwrap(coordinator.twoViewReadableFrameInWindow), from: nil).intersection(view.bounds).isNull)
        XCTAssertNotNil(rig.temporaryTopDownOverlayFrame,
                        "An invalid measured stage preserves the rig's last valid insets, so the outer overlay guard is reachable")
        // Frozen pre-R3 rebuild prefix: make() populated the scene before
        // publication; camera construction happened before the invalid-stage return.
        // That old branch did not initialize the camera's transform/ortho scale.
        let legacyInvalidScene = source.makeTemporaryTopDownRenderScene()
        let legacyInvalidCamera = SCNNode()
        legacyInvalidCamera.camera = (source.cameraNode?.camera?.copy() as? SCNCamera) ?? SCNCamera()
        legacyInvalidCamera.camera?.usesOrthographicProjection = true
        legacyInvalidCamera.camera?.projectionDirection = .vertical
        legacyInvalidCamera.camera?.zNear = 0.01
        legacyInvalidCamera.camera?.zFar = 100
        legacyInvalidScene.rootNode.addChildNode(legacyInvalidCamera)
        coordinator.updateTemporaryTopDownOverlay()
        XCTAssertTrue(overlay.superview === view)
        XCTAssertTrue(view.subviews.compactMap { $0 as? SCNView }.first === overlay)
        let invalidStageScene = try XCTUnwrap(overlay.scene)
        XCTAssertFalse(invalidStageScene === initialScene)
        XCTAssertEqual(nodeCount(invalidStageScene.rootNode), initialNodeCount,
                       "An early stage return must not publish an empty shell or camera-only scene")
        XCTAssertEqual(nodeCount(invalidStageScene.rootNode), nodeCount(legacyInvalidScene.rootNode))
        let invalidStageTable = try XCTUnwrap(invalidStageScene.rootNode.childNode(withName: tableName, recursively: false))
        XCTAssertEqual(nodeCount(invalidStageTable), initialTableCount)

        // Preserve the old, separately tracked same-stage camera limitation:
        // no new activation/frame change means no camera reconfiguration. This
        // equivalence assertion must not be reported as a repaired visual result.
        coordinator.twoViewReadableFrameInWindow = view.convert(stage, to: nil)
        coordinator.updateViewport(view.bounds.size)
        coordinator.updateTemporaryTopDownOverlay()
        let recoveredScene = try XCTUnwrap(overlay.scene)
        let recoveredCamera = try XCTUnwrap(overlay.pointOfView)
        XCTAssertEqual(overlay.frame, stage)
        XCTAssertEqual(nodeCount(recoveredScene.rootNode), initialNodeCount)
        XCTAssertTrue(recoveredCamera.simdTransform == legacyInvalidCamera.simdTransform)
        XCTAssertEqual(recoveredCamera.camera?.orthographicScale, legacyInvalidCamera.camera?.orthographicScale)
        XCTAssertFalse(legacyInvalidCamera.simdTransform == initialCameraTransform,
                       "The fixture must actually expose the old same-stage camera limitation")
        print("R3 invalid-stage same-size recovery matches frozen legacy camera behavior; existing camera-layout issue remains open")

        // A real stage-size change takes the normal camera-layout branch again.
        let changedStage = CGRect(x: stage.minX, y: stage.minY, width: stage.width * 0.6, height: stage.height)
        coordinator.twoViewReadableFrameInWindow = view.convert(changedStage, to: nil)
        coordinator.updateViewport(view.bounds.size)
        coordinator.updateTemporaryTopDownOverlay()
        XCTAssertEqual(overlay.frame, changedStage)
        XCTAssertTrue(overlay.scene === recoveredScene)
        XCTAssertTrue(overlay.pointOfView === recoveredCamera)
        XCTAssertTrue(recoveredCamera.simdTransform == initialCameraTransform)
        XCTAssertNotEqual(recoveredCamera.camera?.orthographicScale, initialScale)
        let recoveredRenderer = try renderer(scene: recoveredScene, camera: recoveredCamera)
        let recovered = recoveredRenderer.snapshot(atTime: 0, with: overlay.bounds.size, antialiasingMode: overlay.antialiasingMode)
        attach(recovered, name: "R3-Coordinator-invalid-stage-reactivation-recovered")
        assertNonemptyTransparentTable(try pixels(recovered))
    }

    private func dailyScene() throws -> AngleTrainingScene {
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering()
        scene.setupScene()
        scene.setCameraMode(.perspective3D, animated: false)
        scene.showBall(key: PositionPlayBall.cueKey, scenePosition: SCNVector3(-0.3, scene.surfaceY + AngleSceneCalculator.ballRadius, 0))
        scene.showBall(key: "_1", scenePosition: SCNVector3(0.3, scene.surfaceY + AngleSceneCalculator.ballRadius, 0.15))
        let cue = try XCTUnwrap(scene.cueBallNode)
        scene.updateCueStick(cueBallPosition: cue.position, aimDirection: SCNVector3(1, 0, 0))
        _ = scene.addPocketMarkers()
        return scene
    }

    private func topDownCamera(surfaceY: Float) -> SCNNode {
        let node = SCNNode()
        node.camera = SCNCamera()
        node.camera?.usesOrthographicProjection = true
        node.camera?.orthographicScale = 1.5
        node.camera?.projectionDirection = .vertical
        node.camera?.zNear = 0.01
        node.camera?.zFar = 100
        node.position = SCNVector3(0, surfaceY + 5, 0)
        node.look(at: SCNVector3(0, surfaceY, 0), up: SCNVector3(0, 0, -1), localFront: SCNVector3(0, 0, -1))
        return node
    }

    private func renderer(scene: SCNScene, camera: SCNNode) throws -> SCNRenderer {
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        renderer.autoenablesDefaultLighting = false
        renderer.isPlaying = false
        return renderer
    }

    private func assertEnvironment(_ actual: SCNScene, matches expected: SCNScene) {
        XCTAssertEqual(actual.background.contents as? UIColor, UIColor.clear)
        XCTAssertEqual(actual.lightingEnvironment.contents as? NSObject, expected.lightingEnvironment.contents as? NSObject)
        XCTAssertEqual(actual.lightingEnvironment.intensity, expected.lightingEnvironment.intensity)
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(actual.lightingEnvironment.contentsTransform, expected.lightingEnvironment.contentsTransform))
    }

    private func assertCopies(_ legacy: [SCNNode: SCNNode], _ candidate: [SCNNode: SCNNode], isolatedMaterials: Bool) throws {
        XCTAssertEqual(Set(candidate.keys), Set(legacy.keys))
        for (source, old) in legacy {
            let new = try XCTUnwrap(candidate[source], source.name ?? "unnamed source")
            XCTAssertFalse(new === source)
            XCTAssertEqual(new.name, old.name)
            XCTAssertTrue(new.simdTransform == old.simdTransform, source.name ?? "transform")
            XCTAssertTrue(new.simdPivot == matrix_identity_float4x4)
            XCTAssertTrue(old.simdPivot == matrix_identity_float4x4)
            XCTAssertEqual(new.opacity, old.opacity)
            XCTAssertEqual(new.isHidden, old.isHidden)
            XCTAssertEqual(new.castsShadow, old.castsShadow)
            XCTAssertEqual(new.renderingOrder, old.renderingOrder)
            XCTAssertEqual(new.categoryBitMask, old.categoryBitMask)
            XCTAssertEqual(new.movabilityHint, old.movabilityHint)
            XCTAssertEqual(new.childNodes.map(\.name), old.childNodes.map(\.name))
            if let parent = source.parent, let expectedParent = candidate[parent] { XCTAssertTrue(new.parent === expectedParent) }
            XCTAssertFalse(new.hasActions)
            XCTAssertTrue(new.animationKeys.isEmpty)
            XCTAssertNil(new.physicsBody)
            XCTAssertEqual(new.constraints?.count, old.constraints?.count)
            XCTAssertTrue(new.constraints?.allSatisfy { $0 is SCNBillboardConstraint } ?? true)
            if let originalLight = source.light {
                let copiedLight = try XCTUnwrap(new.light)
                XCTAssertFalse(copiedLight === originalLight)
                XCTAssertEqual(copiedLight.type, old.light?.type)
                XCTAssertEqual(copiedLight.intensity, old.light?.intensity)
            }
            if let originalGeometry = source.geometry {
                let a = try XCTUnwrap(old.geometry)
                let b = try XCTUnwrap(new.geometry)
                XCTAssertFalse(a === originalGeometry)
                XCTAssertFalse(b === originalGeometry)
                XCTAssertFalse(a === b)
                XCTAssertEqual(b.sources.map(\.data), a.sources.map(\.data))
                XCTAssertEqual(b.elements.map(\.data), a.elements.map(\.data))
                XCTAssertEqual(b.materials.count, originalGeometry.materials.count)
                XCTAssertEqual(b.materials.count, a.materials.count)
                for (index, material) in b.materials.enumerated() {
                    let original = originalGeometry.materials[index]
                    XCTAssertEqual(material === original, !isolatedMaterials)
                    XCTAssertEqual(a.materials[index] === original, !isolatedMaterials)
                    XCTAssertEqual(material.lightingModel, a.materials[index].lightingModel)
                    XCTAssertEqual(material.diffuse.contents as? NSObject, a.materials[index].diffuse.contents as? NSObject)
                    XCTAssertEqual(material.shaderModifiers, a.materials[index].shaderModifiers)
                    XCTAssertEqual(material.transparency, a.materials[index].transparency)
                    XCTAssertEqual(material.isDoubleSided, a.materials[index].isDoubleSided)
                }
            } else { XCTAssertNil(new.geometry) }
        }
    }

    private func nodeCount(_ root: SCNNode) -> Int {
        var count = 0
        root.enumerateHierarchy { _, _ in count += 1 }
        return count
    }

    private func attach(_ image: UIImage, name: String) {
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func assertNonemptyTransparentTable(_ bytes: [UInt8]) {
        let alpha = stride(from: 3, to: bytes.count, by: 4).map { bytes[$0] }
        XCTAssertGreaterThan(alpha.filter { $0 == 0 }.count, 100, "TP16 retains transparent pixels outside the table")
        XCTAssertGreaterThan(alpha.filter { $0 > 200 }.count, 100, "The first frame contains visible table content")
        XCTAssertGreaterThan(Set(stride(from: 0, to: bytes.count, by: 4).map { bytes[$0] }).count, 16,
                             "A blank or flat-color snapshot cannot establish first-frame completeness")
    }

    private func pixels(_ image: UIImage) throws -> [UInt8] {
        let cg = try XCTUnwrap(image.cgImage)
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { raw in
            let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: cg.width, height: cg.height,
                bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        }
        return bytes
    }
}

/// Wave 8: the pre-C1 production fallback is a storage-only shader change.
/// These are wiring/image checks, not simulator GPU, FPS, or thermal measurements.
@MainActor
final class GuardComboContactArrayIntegrationTests: XCTestCase {
    private let originalSHA = "ca5acc70043f0da620e2c6501188063c78027c8e26b62233d128ced01f81aabd"
    private let candidateSHA = "8576121e91a43a17cc4268ff5af826eda4721fa38aa513507b88cc126e7b1b49"

    func testAnalyticClothStreamingLightingBoundaryBits() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering()
        scene.setupScene()
        let contact = MobileContactOcclusion(scene: scene)
        defer { withExtendedLifetime(contact) {} }
        MobileReferenceLighting.refreshClothLighting(in: scene, ballCount: contact.capacity, staticFieldRequested: false)
        let original = coreSource(try XCTUnwrap(cloth(in: scene).first?.shaderModifiers?[.surface]))
        XCTAssertEqual(GuardComboContactArrayShader.sha256(original), candidateSHA)
        let streamed = try XCTUnwrap(StreamingClothIrradiance.replacingPolygon(in: original))
        XCTAssertNil(StreamingClothIrradiance.replacingPolygon(in: original + "\n"))
        XCTAssertNil(StreamingClothIrradiance.replacingPolygon(in: streamed))
        XCTAssertFalse(StreamingClothIrradiance.isEnabled(for: .freePlay, supportsFloatFiltering: false))
        XCTAssertFalse(StreamingClothIrradiance.isEnabled(for: .dailyClearance, supportsFloatFiltering: nil))

        // Compare the two full-precision scalar lamp integrals independently,
        // including normals crossing a clipping plane by a few Float ulps.
        let count = 16384
        let queue = try XCTUnwrap(device.makeCommandQueue())
        func run(_ source: String, fast: Bool, input: MTLBuffer? = nil) throws -> MTLBuffer {
            let options = MTLCompileOptions()
            if #available(iOS 18, *) { options.mathMode = fast ? .fast : .safe }
            else { options.fastMathEnabled = fast }
            let library = try device.makeLibrary(source: source, options: options)
            let function = try XCTUnwrap(library.makeFunction(name: "compareLamp"))
            let pipeline = try device.makeComputePipelineState(function: function)
            let out = try XCTUnwrap(device.makeBuffer(length: count * (input == nil ? 32 : 4), options: .storageModeShared))
            let command = try XCTUnwrap(queue.makeCommandBuffer())
            let encoder = try XCTUnwrap(command.makeComputeCommandEncoder())
            encoder.setComputePipelineState(pipeline)
            encoder.setBuffer(out, offset: 0, index: 0)
            if let input { encoder.setBuffer(input, offset: 0, index: 1) }
            encoder.dispatchThreads(MTLSize(width: count, height: 1, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: 32, height: 1, depth: 1))
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            XCTAssertEqual(command.status, .completed)
            return out
        }
        // Generate once per math mode. Otherwise each compiler can fuse the
        // synthetic grazing normal with the very same corner used for clipping.
        let emitter = try XCTUnwrap(original.range(of: "float3 v62EmitterCenter("))
        let integral = try XCTUnwrap(original.range(of: "float v62RectIrradiance("))
        let generator = """
        #include <metal_stdlib>
        using namespace metal;
        \(original[emitter.lowerBound..<integral.lowerBound])
        kernel void compareLamp(device float4 *pairs [[buffer(0)]], uint i [[thread_position_in_grid]]) {
            int panel=int(i&1);
            float3 p=float3((float((i*37u)%257u)-128.0)*0.012,
                            0.62+float(i%43u)*0.01,(float((i*11u)%263u)-131.0)*0.008);
            float3 n=normalize(float3(float(i%23u)-11.0,float(i%29u)-13.5,float(i%37u)-18.0));
            if((i&2u)!=0u) {
                float3 corner=v62EmitterCenter(panel)-p-v62EmitterU(panel)-v62EmitterV(panel);
                n=normalize(float3(corner.y,-corner.x+float(int(i%9u)-4)*1.1920929e-7,0.0));
            }
            pairs[2*i]=float4(p,1);pairs[2*i+1]=float4(n,1);
        }
        """
        func sample(_ surface: String, fast: Bool, input: MTLBuffer) throws -> [UInt32] {
            let a = try XCTUnwrap(surface.range(of: "float3 v62EmitterCenter("))
            let b = try XCTUnwrap(surface.range(of: "float3 v62PanelDiffuse("))
            let source = """
            #include <metal_stdlib>
            using namespace metal;
            \(surface[a.lowerBound..<b.lowerBound])
            kernel void compareLamp(device uint *out [[buffer(0)]], device const float4 *pairs [[buffer(1)]],
                                    uint i [[thread_position_in_grid]]) {
                out[i]=as_type<uint>(v62RectIrradiance(pairs[2*i].xyz,pairs[2*i+1].xyz,int(i&1)));
            }
            """
            let out = try run(source, fast: fast, input: input)
            return Array(UnsafeBufferPointer(start: out.contents().assumingMemoryBound(to: UInt32.self), count: count))
        }
        for fast in [false, true] {
            let input = try run(generator, fast: fast)
            let before = try sample(original, fast: fast, input: input)
            let after = try sample(streamed, fast: fast, input: input)
            XCTAssertTrue(before.contains(0) && before.contains { $0 != 0 })
            XCTAssertTrue(before.allSatisfy { Float(bitPattern: $0).isFinite })
            let differences = zip(before, after).filter { $0 != $1 }
            XCTAssertEqual(differences.count, 0, "fast=\(fast), first=\(String(describing: differences.first))")
        }
    }

    func testDailyAnalyticClothCapabilitySelection() throws {
        for page in TablePreferencePage.allCases {
            XCTAssertEqual(StreamingClothIrradiance.isEnabled(for: page, supportsFloatFiltering: false),
                           page == .dailyClearance)
            XCTAssertFalse(StreamingClothIrradiance.isEnabled(for: page, supportsFloatFiltering: true))
            XCTAssertFalse(StreamingClothIrradiance.isEnabled(for: page, supportsFloatFiltering: nil))
        }
        XCTAssertFalse(StreamingClothIrradiance.isEnabled(for: nil, supportsFloatFiltering: false))
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let scene = AngleTrainingScene()
        scene.tablePreferencePage = .dailyClearance
        scene.configureDailyClearanceRendering()
        scene.setupScene()
        let installed = coreSource(try XCTUnwrap(cloth(in: scene).first?.shaderModifiers?[.surface]))
        XCTAssertEqual(GuardComboContactArrayShader.sha256(installed) == StreamingClothIrradiance.outputSHA256,
                       !device.supports32BitFloatFiltering)
    }

    func testDailyStreamingClothWiringAndPixels() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let enabled = StreamingClothIrradiance.isEnabled(for: .dailyClearance, supportsFloatFiltering: device.supports32BitFloatFiltering)
        for room in RoomStyle.allCases {
            let scene = AngleTrainingScene()
            scene.tablePreferencePage = .dailyClearance
            scene.configureDailyClearanceRendering()
            scene.setupScene(roomStyle: room)
            let materials = try cloth(in: scene)
            let installed = try XCTUnwrap(materials.first?.shaderModifiers?[.surface])
            if enabled {
                XCTAssertEqual(GuardComboContactArrayShader.sha256(coreSource(installed)), StreamingClothIrradiance.outputSHA256)
            }
            scene.tablePreferencePage = .freePlay
            let contact = MobileContactOcclusion(scene: scene)
            MobileReferenceLighting.refreshClothLighting(in: scene, ballCount: contact.capacity, staticFieldRequested: false)
            let reference = try materials.map { try XCTUnwrap($0.shaderModifiers?[.surface]) }
            let candidate = try reference.map { try XCTUnwrap(StreamingClothIrradiance.replacingPolygon(in: $0)) }
            if enabled { XCTAssertEqual(installed, candidate[0]) }
            let renderer = SCNRenderer(device: device, options: nil)
            renderer.scene = scene
            renderer.pointOfView = scene.cameraNode
            renderer.delegate = contact
            renderer.autoenablesDefaultLighting = false
            defer { renderer.delegate = nil; withExtendedLifetime(contact) {} }
            let size = CGSize(width: 700, height: 400)
            let rig = try XCTUnwrap(scene.cameraRig)
            rig.configurePlayerCameraControls(daily: true, policy: .p01Replayable, anchoredP01Transitions: true)
            rig.viewportSize = size
            scene.setCameraMode(.perspective3D, animated: false)
            scene.hideAllBalls()
            var previous: [UInt8]?
            for (i, color) in ClothColor.allCases.enumerated() {
                scene.applyClothColor(color)
                let cue = SCNVector3(Float(i) * 0.035, scene.surfaceY + AngleSceneCalculator.ballRadius, 0.4)
                scene.showBall(key: PositionPlayBall.cueKey, scenePosition: cue)
                scene.showBall(key: "_1", scenePosition: SCNVector3(cue.x - 0.07, cue.y, 0.2))
                contact.updateClonedPositions()
                if i % 3 == 2 {
                    XCTAssertTrue(rig.observeWholeTable(yaw: .pi / 2))
                } else {
                    XCTAssertTrue(rig.enterPlayerView(i % 3 == 0 ? .thirdPerson : .firstPerson,
                                                      cue: cue, aim: SCNVector3(0, 0, -1), duration: 0))
                }
                for _ in 0..<180 { rig.update(deltaTime: 1 / 60) }
                install(reference, on: materials)
                let before = try warmCapture(renderer, size: size).1
                install(candidate, on: materials)
                let after = try warmCapture(renderer, size: size).1
                let label = "\(room.rawValue)/\(color.rawValue)"
                XCTAssertTrue(before == after, "RGBA mismatch in \(label)")
                if let previous { XCTAssertTrue(before != previous, "Unchanged control in \(label)") }
                previous = before
            }
        }
    }

    func testRealFallbackCapacityExpansionAndDefaultCapablePath() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering(); scene.setupScene()
        let contact = MobileContactOcclusion(scene: scene)
        defer { withExtendedLifetime(contact) {} }
        MobileReferenceLighting.refreshClothLighting(in: scene, ballCount: contact.capacity, staticFieldRequested: false)
        XCTAssertEqual(contact.capacity, 16)
        XCTAssertEqual(scene.renderingProfile, .reflection)
        XCTAssertNil(scene.staticClothIrradiance)
        XCTAssertNil(scene.clothSpecularLTC)
        let mats = try cloth(in: scene)
        let installed = try XCTUnwrap(mats.first?.shaderModifiers?[.surface])
        let candidate = coreSource(installed)
        XCTAssertEqual(GuardComboContactArrayShader.sha256(candidate), candidateSHA)
        let original = try originalStorage(in: candidate)
        XCTAssertEqual(GuardComboContactArrayShader.sha256(original), originalSHA)
        XCTAssertEqual(GuardComboContactArrayShader.replacingLocalBalls(in: original), candidate)
        XCTAssertNil(GuardComboContactArrayShader.replacingLocalBalls(in: original + "\n"))
        XCTAssertNil(GuardComboContactArrayShader.replacingLocalBalls(in: candidate))
        for material in mats {
            XCTAssertEqual(coreSource(try XCTUnwrap(material.shaderModifiers?[.surface])), candidate)
            XCTAssertEqual((material.value(forKey: "contactUniforms") as? NSData)?.length, 256)
            XCTAssertFalse(candidate.contains("temporalField"))
            XCTAssertFalse(candidate.contains("h18Table"))
            XCTAssertFalse(candidate.contains("nearLampMasks"))
        }
        var rows: [[String:Any]] = [try metadata(scene, mats, device: device, capacity: contact.capacity, mode: "forced-pre-C1-16")]

        // Seventeen real attached nodes cause the real contact initializer to round to 32.
        let extra = try XCTUnwrap(scene.cueBallNode).clone()
        extra.name = "wave8-expanded-ball"; scene.rootNode.addChildNode(extra)
        let tracked = scene.allBallNodes.sorted { $0.key < $1.key }.map(\.value) + [extra]
        XCTAssertEqual(tracked.count, 17)
        let expanded = MobileContactOcclusion(scene: scene, trackedBalls: tracked)
        defer { withExtendedLifetime(expanded) {} }
        MobileReferenceLighting.refreshClothLighting(in: scene, ballCount: expanded.capacity, staticFieldRequested: false)
        XCTAssertEqual(expanded.capacity, 32)
        XCTAssertNil(scene.staticClothIrradiance)
        XCTAssertNil(scene.clothSpecularLTC)
        for material in mats {
            let source = coreSource(try XCTUnwrap(material.shaderModifiers?[.surface]))
            XCTAssertTrue(source.contains("float4x4 contactGroup7;"))
            XCTAssertTrue(source.contains("float4 contactBall31 = contactUniforms.contactGroup7[3];"))
            XCTAssertFalse(source.contains("float4 contactBalls[16];"))
            XCTAssertFalse(source.contains("temporalField"))
            XCTAssertFalse(source.contains("h18Table"))
            XCTAssertNil(GuardComboContactArrayShader.replacingLocalBalls(in: source))
            XCTAssertEqual((material.value(forKey: "contactUniforms") as? NSData)?.length, 512)
        }
        rows.append(try metadata(scene, mats, device: device, capacity: expanded.capacity, mode: "forced-pre-C1-32-reference-fallback"))

        // One new default consumer checks that adding the else branch does not replace C1/H9/LTC.
        // The expected existing chain starts at the independently restored, SHA-frozen original.
        XCTAssertTrue(StaticClothIrradiance.requested())
        XCTAssertTrue(ClothShadowProgram.requested())
        XCTAssertTrue(ClothSpecularLTC.requested())
        let normal = AngleTrainingScene()
        normal.configureDailyClearanceRendering(); normal.setupScene()
        let normalMats = try cloth(in: normal)
        let c1 = try XCTUnwrap(StaticClothIrradiance.replacingDiffuse(in: original))
        XCTAssertEqual(GuardComboContactArrayShader.sha256(c1), ClothShadowProgram.inputSHA256)
        let h9 = try XCTUnwrap(ClothShadowProgram.replacingLocalBalls(in: c1))
        XCTAssertEqual(GuardComboContactArrayShader.sha256(h9), ClothShadowProgram.outputSHA256)
        let ltc = try XCTUnwrap(ClothSpecularLTC.replacingSpecular(in: h9))
        if device.supports32BitFloatFiltering {
            XCTAssertNotNil(normal.staticClothIrradiance)
            XCTAssertNotNil(normal.clothSpecularLTC)
            XCTAssertEqual(normal.clothLTCState, ClothSpecularLTC.identity)
            for material in normalMats {
                XCTAssertEqual(coreSource(try XCTUnwrap(material.shaderModifiers?[.surface])), ltc)
            }
        } else {
            XCTAssertNil(normal.staticClothIrradiance)
            XCTAssertNil(normal.clothSpecularLTC)
            for material in normalMats {
                XCTAssertEqual(coreSource(try XCTUnwrap(material.shaderModifiers?[.surface])), candidate)
            }
        }
        rows.append(try metadata(normal, normalMats, device: device, capacity: try XCTUnwrap(normal.contactOcclusion).capacity,
                                 mode: device.supports32BitFloatFiltering ? "default-C1-H9-LTC" : "default-unsupported-device-fallback"))
        try attach(rows, name: "wave8-real-wiring-capacity-default-metadata")
    }

    func testCurrentDailySceneFallbackPreservesAllRGBAAcrossMovingBallsAndViews() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering(); scene.setupScene()
        scene.hideAllBalls()
        let contact = MobileContactOcclusion(scene: scene)
        MobileReferenceLighting.refreshClothLighting(in: scene, ballCount: contact.capacity, staticFieldRequested: false)
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode
        renderer.delegate = contact; renderer.autoenablesDefaultLighting = false
        defer { renderer.delegate = nil; withExtendedLifetime(contact) {} }
        let size = CGSize(width: 700, height: 400)
        let rig = try XCTUnwrap(scene.cameraRig)
        rig.configurePlayerCameraControls(daily: true, policy: .p01Replayable, anchoredP01Transitions: true)
        rig.viewportSize = size
        scene.setCameraMode(.perspective3D, animated: false)
        var rows = [[String:Any]]()
        for pose in ["near-aim", "whole-table", "temporary-top-down"] {
            for state in 0..<3 {
                let shift = Float(state) * 0.035
                let y = scene.surfaceY + AngleSceneCalculator.ballRadius
                scene.showBall(key: PositionPlayBall.cueKey, scenePosition: SCNVector3(shift, y, 0.4))
                scene.showBall(key: "_1", scenePosition: SCNVector3(shift - 0.07, y, 0.2))
                scene.showBall(key: "_2", scenePosition: SCNVector3(shift + 0.08, y, -0.1))
                contact.updateClonedPositions()
                if pose == "near-aim" {
                    XCTAssertTrue(rig.enterPlayerView(.thirdPerson, cue: SCNVector3(shift, y, 0.4), aim: SCNVector3(0, 0, -1), duration: 0))
                } else {
                    XCTAssertTrue(rig.observeWholeTable(yaw: .pi / 2))
                }
                for _ in 0..<180 { rig.update(deltaTime: 1 / 60) }
                _ = try capture(renderer, size: size)
                _ = try capture(renderer, size: size)

                let drawScene: SCNScene
                let drawRenderer: SCNRenderer
                let drawContact: MobileContactOcclusion
                if pose == "temporary-top-down" {
                    // Actual Daily TP16 clone path: independent meshes, shared live materials, clear exterior.
                    XCTAssertFalse(scene.isolatesTemporaryTopDownMaterials)
                    drawScene = scene.makeTemporaryTopDownRenderScene()
                    let camera = SCNNode(); camera.camera = SCNCamera()
                    camera.camera?.usesOrthographicProjection = true
                    camera.camera?.orthographicScale = 1.5
                    camera.camera?.projectionDirection = .vertical
                    camera.camera?.zNear = 0.01; camera.camera?.zFar = 100
                    camera.position = SCNVector3(0, scene.surfaceY + 5, 0)
                    camera.look(at: SCNVector3(0, scene.surfaceY, 0), up: SCNVector3(0, 0, -1), localFront: SCNVector3(0, 0, -1))
                    drawScene.rootNode.addChildNode(camera)
                    let table = try XCTUnwrap(drawScene.rootNode.childNode(withName: try XCTUnwrap(scene.tableNode?.name), recursively: false))
                    let balls = try scene.allBallNodes.sorted { $0.key < $1.key }.map {
                        try XCTUnwrap(drawScene.rootNode.childNode(withName: try XCTUnwrap($0.value.name), recursively: false))
                    }
                    drawContact = MobileContactOcclusion(tableNode: table, surfaceY: scene.surfaceY, balls: balls, installsShader: false)
                    drawRenderer = SCNRenderer(device: device, options: nil)
                    drawRenderer.scene = drawScene; drawRenderer.pointOfView = camera
                    drawRenderer.autoenablesDefaultLighting = false; drawRenderer.delegate = drawContact
                } else {
                    drawScene = scene; drawRenderer = renderer; drawContact = contact
                }
                defer { withExtendedLifetime(drawContact) {} }
                let materials = try cloth(in: drawScene)
                let candidates = try materials.map { try XCTUnwrap($0.shaderModifiers?[.surface]) }
                let originals = try candidates.map { source -> String in
                    XCTAssertEqual(GuardComboContactArrayShader.sha256(coreSource(source)), candidateSHA)
                    let original = try originalStorage(in: source)
                    XCTAssertEqual(GuardComboContactArrayShader.sha256(coreSource(original)), originalSHA)
                    return original
                }
                let retainedStages = materials.map { material -> [SCNShaderModifierEntryPoint:String] in
                    var result = material.shaderModifiers ?? [:]; result.removeValue(forKey: .surface); return result
                }
                install(originals, on: materials)
                let before = try warmCapture(drawRenderer, size: size)
                let repeatFrame = try capture(drawRenderer, size: size)
                XCTAssertEqual(before.1, repeatFrame.1, "Stable original required: \(pose)/\(state)")
                try requireVisible(before.1, transparentExterior: pose == "temporary-top-down")
                install(candidates, on: materials)
                let after = try warmCapture(drawRenderer, size: size)
                XCTAssertEqual(before.1, after.1, "All RGBA bytes must match: \(pose)/\(state)")
                for (index, material) in materials.enumerated() {
                    var stages = material.shaderModifiers ?? [:]; stages.removeValue(forKey: .surface)
                    XCTAssertEqual(stages, retainedStages[index], "Geometry/fragment stages must stay unchanged")
                }
                attach(before.0, name: "wave8-\(pose)-\(state)-original")
                attach(after.0, name: "wave8-\(pose)-\(state)-constant-array")
                if pose == "near-aim" && state == 0 {
                    install(originals.map { $0 + "\n_surface.emission.rgb=float3(1.0,0.0,0.0);\n" }, on: materials)
                    let control = try warmCapture(drawRenderer, size: size)
                    XCTAssertNotEqual(before.1, control.1, "Actual original shader replacement must change visible pixels")
                    attach(control.0, name: "wave8-current-material-positive-control")
                }
                install(originals, on: materials)
                XCTAssertEqual(before.1, try warmCapture(drawRenderer, size: size).1, "Original must restore byte-exactly")
                install(candidates, on: materials)
                let camera = try XCTUnwrap(drawRenderer.pointOfView)
                var row = try metadata(scene, materials, device: device, capacity: drawContact.capacity, mode: pose)
                row["state"] = state; row["comparedRGBABytes"] = before.1.count
                row["changedRGBABytes"] = zip(before.1, after.1).filter { pair in pair.0 != pair.1 }.count
                row["candidateInstalledSHA256"] = candidates.map(GuardComboContactArrayShader.sha256)
                row["originalInstalledSHA256"] = originals.map(GuardComboContactArrayShader.sha256)
                row["cameraPosition"] = [camera.position.x, camera.position.y, camera.position.z]
                row["cameraTransform"] = (0..<4).flatMap { column in (0..<4).map { camera.simdWorldTransform[column][$0] } }
                row["orthographic"] = camera.camera?.usesOrthographicProjection ?? false
                row["fieldOfView"] = camera.camera?.fieldOfView ?? -1
                row["orthographicScale"] = camera.camera?.orthographicScale ?? -1
                rows.append(row)
            }
        }
        try attach(rows, name: "wave8-current-scene-RGBA-metadata")
    }

    private func cloth(in scene: SCNScene) throws -> [SCNMaterial] {
        var result = [SCNMaterial](), seen = Set<ObjectIdentifier>()
        scene.rootNode.enumerateHierarchy { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" && seen.insert(ObjectIdentifier(material)).inserted {
                result.append(material)
            }
        }
        XCTAssertFalse(result.isEmpty, "Real imported cloth is required")
        return result
    }

    /// Inspect a string copy only; actual renders retain all current rail/geometry/fragment finishing.
    private func coreSource(_ source: String) -> String {
        let original = StaticClothRailReuse.restoring(in: source) ?? source
        return original.replacingOccurrences(of: MobileRailAppearance.declaration, with: "")
            .replacingOccurrences(of: MobileRailAppearance.attenuation, with: "")
            .replacingOccurrences(of: MobileRailAppearance.finish, with: "")
    }

    /// Independent inverse of the storage-only patch; frozen original SHA is the oracle.
    private func originalStorage(in source: String) throws -> String {
        func once(_ value: String, _ anchor: String, _ replacement: String) throws -> String {
            XCTAssertEqual(value.components(separatedBy: anchor).count, 2, "Unique inverse anchor required: \(anchor)")
            guard value.components(separatedBy: anchor).count == 2 else { throw NSError(domain: "Wave8Inverse", code: 1) }
            return value.replacingOccurrences(of: anchor, with: replacement)
        }
        var result = try once(source, "float4 contactBalls[16];", "float4x4 contactGroup0;\nfloat4x4 contactGroup1;\nfloat4x4 contactGroup2;\nfloat4x4 contactGroup3;")
        for index in 0..<16 {
            result = try once(result, "float4 contactBall\(index) = contactUniforms.contactBalls[\(index)];",
                              "float4 contactBall\(index) = contactUniforms.contactGroup\(index / 4)[\(index % 4)];")
        }
        result = result.replacingOccurrences(of: "contactUniforms.contactBalls[", with: "shadowBalls[")
        result = try once(result, "legacyConeDomain(float3 p,constant float4 *balls)", "legacyConeDomain(float3 p,thread const float4 *balls)")
        result = try once(result, "legacyConeDomain(p,contactUniforms.contactBalls)", "legacyConeDomain(p,shadowBalls)")
        return try once(result, "// Wave8: read the same 256-byte ball payload directly from constant memory.",
                        "float4 shadowBalls[16]={" + (0..<16).map { "contactBall\($0)" }.joined(separator: ",") + "};")
    }

    private func install(_ sources: [String], on materials: [SCNMaterial]) {
        XCTAssertEqual(sources.count, materials.count)
        for (material, source) in zip(materials, sources) {
            var modifiers = material.shaderModifiers ?? [:]; modifiers[.surface] = source; material.shaderModifiers = modifiers
        }
        SCNTransaction.flush()
    }

    private func capture(_ renderer: SCNRenderer, size: CGSize) throws -> (UIImage, [UInt8]) {
        SCNTransaction.flush()
        let image = renderer.snapshot(atTime: 1, with: size, antialiasingMode: .multisampling4X)
        let cg = try XCTUnwrap(image.cgImage)
        XCTAssertEqual(cg.width, Int(size.width)); XCTAssertEqual(cg.height, Int(size.height))
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        try bytes.withUnsafeMutableBytes { raw in
            let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: cg.width, height: cg.height,
                bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: space,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        }
        return (image, bytes)
    }

    private func warmCapture(_ renderer: SCNRenderer, size: CGSize) throws -> (UIImage, [UInt8]) {
        for _ in 0..<3 { _ = try capture(renderer, size: size) }
        return try capture(renderer, size: size)
    }

    private func requireVisible(_ bytes: [UInt8], transparentExterior: Bool) throws {
        var green = 0, transparent = 0, unique = Set<UInt32>()
        for offset in stride(from: 0, to: bytes.count, by: 4) {
            let r = Int(bytes[offset]), g = Int(bytes[offset + 1]), b = Int(bytes[offset + 2])
            if g > 35 && g * 10 > r * 11 && g * 10 > b * 11 { green += 1 }
            if bytes[offset + 3] == 0 { transparent += 1 }
            unique.insert(UInt32(r << 16 | g << 8 | b))
        }
        XCTAssertGreaterThan(green, 100, "Nonempty visible cloth is required")
        XCTAssertGreaterThan(unique.count, 32, "Blank/flat-color frames cannot prove equivalence")
        if transparentExterior { XCTAssertGreaterThan(transparent, 100, "TP16 keeps the table exterior transparent") }
    }

    private func metadata(_ scene: AngleTrainingScene, _ materials: [SCNMaterial], device: MTLDevice, capacity: Int, mode: String) throws -> [String:Any] {
        let stages = materials.map { material -> [String:Any] in
            var hashes = [String:String]()
            for (key, source) in material.shaderModifiers ?? [:] { hashes[key.rawValue] = GuardComboContactArrayShader.sha256(source) }
            return ["name":material.name ?? "", "stages":hashes,"uniformBytes":(material.value(forKey: "contactUniforms") as? NSData)?.length ?? -1]
        }
        return ["mode":mode,"device":device.name,"registryID":device.registryID,
                "supports32BitFloatFiltering":device.supports32BitFloatFiltering,"capacity":capacity,
                "profile":String(describing: scene.renderingProfile),"C1Installed":scene.staticClothIrradiance != nil,
                "LTCState":scene.clothLTCState,"materials":stages,"inputCoreSHA256":originalSHA,"candidateCoreSHA256":candidateSHA,
                "scope":"current App scene/material equivalence only; no GPU timing or FPS/thermal inference"]
    }

    private func attach(_ image: UIImage, name: String) {
        let item = XCTAttachment(image: image); item.name = name; item.lifetime = .keepAlways; add(item)
    }

    private func attach(_ rows: [[String:Any]], name: String) throws {
        let data = try JSONSerialization.data(withJSONObject: rows, options: [.prettyPrinted, .sortedKeys])
        let item = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        item.name = name; item.lifetime = .keepAlways; add(item)
    }
}
