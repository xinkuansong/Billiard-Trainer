import XCTest
import SceneKit
import Metal
import simd
@testable import CuePhys

@MainActor
final class CueStyleTests: XCTestCase {
    func testIndependentBreakCuePreferencesAndPreviews() throws {
        let name = "BreakCueStyles.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("koi", forKey: CueStyle.preferenceKey)
        let prefs = UserPreferences(defaults: defaults)
        XCTAssertEqual(prefs.breakCueStyle, .ember)
        XCTAssertEqual(prefs.cueStyle, .koi)
        XCTAssertEqual(BreakCueStyle.allCases.count, 5)
        for style in BreakCueStyle.allCases {
            prefs.breakCueStyle = style
            let restored = UserPreferences(defaults: defaults)
            XCTAssertEqual(restored.breakCueStyle, style)
            XCTAssertEqual(restored.cueStyle, .koi)
            for section in CueStyleModel.BreakPreview.allCases {
                XCTAssertNotNil(CueStyleModel.preview(style, section: section))
            }
        }
        prefs.cueStyle = .original
        XCTAssertEqual(BreakCueStyle.selected(in: defaults), .polar)
        defaults.set("invalid", forKey: BreakCueStyle.preferenceKey)
        XCTAssertEqual(BreakCueStyle.selected(in: defaults), .ember)
    }

    func testAllBreakCueFinishesOnRackAndRestore() throws {
        let defaults = UserDefaults.standard
        let old = defaults.object(forKey: BreakCueStyle.preferenceKey)
        defer { defaults.set(old, forKey: BreakCueStyle.preferenceKey) }
        let scene = AngleTrainingScene()
        scene.setupScene(recipe: .liveReference)
        let cue = try XCTUnwrap(scene.cueStick)
        let runner = BreakFlowRunner(scene: scene, game: .nineBall, seed: 52)
        var images = [UIImage]()
        for style in BreakCueStyle.allCases {
            defaults.set(style.rawValue, forKey: BreakCueStyle.preferenceKey)
            runner.rackUp()
            XCTAssertEqual(cue.activeBreakStyle, style)
            let materials = geometryNodes(cue.rootNode).flatMap { $0.geometry?.materials ?? [] }
            let image = try XCTUnwrap(materials.first { $0.name == "White_Wood" }?.diffuse.contents as? UIImage)
            XCTAssertFalse(images.contains { $0 === image })
            images.append(image)
            let input = try XCTUnwrap(runner.savedInput)
            runner.cancel()
            XCTAssertNil(cue.activeBreakStyle)
            runner.restoreInput(input)
            XCTAssertEqual(cue.activeBreakStyle, style)
            runner.cancel()
        }
    }

    func test_breakFinish_restoresPlayingCueOnCancelAndDelivery() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(recipe: .liveReference)
        let cue = try XCTUnwrap(scene.cueStick)
        let selected = CueStyle.selected()
        let runner = BreakFlowRunner(scene: scene, game: .chineseEightBall, seed: 52)
        func shaft() throws -> UIImage {
            let materials = geometryNodes(cue.rootNode).flatMap { $0.geometry?.materials ?? [] }
            return try XCTUnwrap(materials.first { $0.name == "White_Wood" }?.diffuse.contents as? UIImage)
        }
        XCTAssertTrue(cue.applyStyle(.inkDragon))
        let playing = try shaft()
        runner.rackUp()
        let breaking = try shaft()
        XCTAssertFalse(breaking === playing)
        XCTAssertTrue(cue.showsBreakFinish)
        runner.reRack()
        XCTAssertTrue(cue.applyStyle(.inkDragon))
        XCTAssertTrue(try shaft() === breaking)
        runner.cancel()
        XCTAssertFalse(cue.showsBreakFinish)
        XCTAssertTrue(try shaft() === playing)
        runner.rackUp()
        runner.autoDeliverOnSettle = true
        var restoredAtDelivery = false
        runner.onSettled = { _ in restoredAtDelivery = !cue.showsBreakFinish }
        runner.applySettledBoardForTesting(BoardSnapshot(onTable: [:]))
        XCTAssertTrue(restoredAtDelivery)
        XCTAssertTrue(try shaft() === playing)
        XCTAssertEqual(CueStyle.selected(), selected)
    }

    func test_breakFinish_restoredInputAndRoomRefreshRespectLatestPreference() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(recipe: .liveReference)
        let cue = try XCTUnwrap(scene.cueStick)
        XCTAssertTrue(cue.applyStyle(.original))
        let runner = BreakFlowRunner(scene: scene, game: .nineBall, seed: 52)
        runner.managesCuePresentation = false
        runner.rackUp()
        let saved = try XCTUnwrap(runner.savedInput)
        runner.cancel()
        XCTAssertFalse(cue.showsBreakFinish)
        runner.restoreInput(saved)
        XCTAssertTrue(cue.showsBreakFinish)
        XCTAssertTrue(cue.applyStyle(.wave))
        XCTAssertTrue(cue.showsBreakFinish)
        runner.cancel()
        XCTAssertEqual(cue.style, .wave)
        XCTAssertFalse(cue.showsBreakFinish)
        let materials = geometryNodes(cue.rootNode).flatMap { $0.geometry?.materials ?? [] }
        let ferrule = try XCTUnwrap(materials.first { $0.name == "copp" })
        XCTAssertEqual(ferrule.diffuse.contents as? UIColor, UIColor(red: 0.945, green: 0.926, blue: 0.87, alpha: 1))
    }

    func testFerruleFinishSurvivesProductionLighting() throws {
        let defaults = UserDefaults.standard
        let previous = defaults.object(forKey: CueStyle.preferenceKey)
        defer { defaults.set(previous, forKey: CueStyle.preferenceKey) }
        defaults.set(CueStyle.inkDragon.rawValue, forKey: CueStyle.preferenceKey)
        let scene = AngleTrainingScene()
        scene.setupScene(mobileRendering: true)
        let cue = try XCTUnwrap(scene.cueStick)
        XCTAssertEqual(cue.style, .inkDragon)
        let leather = try XCTUnwrap(geometryNodes(cue.rootNode).flatMap { $0.geometry!.materials }.first { $0.name == "PiTou" })
        let chalk = try XCTUnwrap(leather.diffuse.contents as? UIImage)
        let ferrule = try XCTUnwrap(geometryNodes(cue.rootNode).flatMap { $0.geometry!.materials }.first { $0.name == "copp" })
        let roughness = try XCTUnwrap(ferrule.roughness.contents as? UIImage,
                                     "Scene setup must preserve the selected ferrule texture")
        MobileReferenceLighting.applySurfaceFinishes(to: scene)
        XCTAssertTrue((ferrule.roughness.contents as? UIImage) === roughness)
        XCTAssertTrue((leather.diffuse.contents as? UIImage) === chalk)
        XCTAssertEqual(ferrule.roughness.intensity, 0.65, accuracy: 0.0001)
        cue.update(cueBallPosition: SCNVector3(0, scene.surfaceY + AngleSceneCalculator.ballRadius, 0), aimDirection: SCNVector3(0, 0, -1))
        cue.show()
        // Keep production room, emitters, exposure and material processing;
        // only move the existing camera for a close view of the ferrule.
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        scene.cameraNode.camera?.usesOrthographicProjection = true
        scene.cameraNode.camera?.orthographicScale = 0.025
        scene.cameraNode.position = SCNVector3(0.12, y + 0.18, -0.08)
        scene.cameraNode.look(at: SCNVector3(0, y, 0.040))
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode; renderer.delegate = scene.contactOcclusion
        let output = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("output/cue-stickers/app-renders")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        for before in [true, false] {
            ferrule.roughness.contents = before ? NSNumber(value: 0.45) : roughness
            SCNTransaction.flush()
            let image = renderer.snapshot(atTime: 0, with: CGSize(width: 1200, height: 700), antialiasingMode: .multisampling4X)
            let attachment = XCTAttachment(image: image)
            attachment.name = before ? "ferrule-constant-roughness" : "cue-production-finish"
            attachment.lifetime = .keepAlways
            add(attachment)
            try XCTUnwrap(image.pngData()).write(to: output.appendingPathComponent(before ? "ferrule-room-before.png" : "ferrule-room-after.png"))
        }
        cue.prepareOpacityAnimation()
        for style in [CueStyle.circuit, .inkDragon, .heritage, .wave, .porcelain] {
            XCTAssertTrue(cue.applyStyle(style))
            XCTAssertTrue((leather.diffuse.contents as? UIImage) === chalk, style.rawValue)
            let fragment = try XCTUnwrap(ferrule.shaderModifiers?[.fragment])
            XCTAssertEqual(ferrule.roughness.intensity, style.kind == .small ? 0.65 : 1, accuracy: 0.0001)
            XCTAssertEqual(fragment.components(separatedBy: "float brassPeak").count - 1, style.kind == .small ? 1 : 0)
            XCTAssertTrue(fragment.contains("// cueOpacityAnimation"))
            XCTAssertTrue(fragment.contains("// v62HighlightHeadroom"))
        }
    }

    func testBrassHighlightInTrainingRoom() throws {
        let defaults = UserDefaults.standard
        let previous = defaults.object(forKey: CueStyle.preferenceKey)
        defer { defaults.set(previous, forKey: CueStyle.preferenceKey) }
        defaults.set(CueStyle.inkDragon.rawValue, forKey: CueStyle.preferenceKey)
        let scene = AngleTrainingScene()
        scene.setupScene(recipe: .liveReference)
        scene.hideAllBalls()
        let cue = try XCTUnwrap(scene.cueStick)
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        cue.update(cueBallPosition: SCNVector3(0, y, 0), aimDirection: SCNVector3(0, 0, -1))
        cue.show()
        let ferrule = try XCTUnwrap(geometryNodes(cue.rootNode).flatMap { $0.geometry!.materials }.first { $0.name == "copp" })
        let selected = try XCTUnwrap(ferrule.shaderModifiers)
        let fragment = try XCTUnwrap(selected[.fragment])
        let original = fragment.replacingOccurrences(of: CueStyleModel.brassReflection, with: "")
        XCTAssertNotEqual(original, fragment)
        let camera = try XCTUnwrap(scene.cameraNode)
        camera.camera?.usesOrthographicProjection = true
        camera.camera?.orthographicScale = 0.0133
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        renderer.delegate = scene.contactOcclusion
        // Capture the shipping material first. Change only the two ferrule
        // properties for the control, retaining the same tip, room and exposure.
        for label in ["D", "A"] {
            if label == "A" {
                var control = selected
                control[.fragment] = original
                ferrule.shaderModifiers = control
                ferrule.roughness.intensity = 1
            }
            for (pose, position) in [
                ("front", SCNVector3(0.12, y + 0.18, -0.08)),
                ("side", SCNVector3(0.20, y + 0.08, -0.003)),
                ("high", SCNVector3(0.001, y + 0.25, 0.037)),
                ("low", SCNVector3(0.20, y + 0.015, 0.095))
            ] {
                camera.position = position
                camera.look(at: SCNVector3(0, y, 0.037), up: SCNVector3(0, 0, -1), localFront: SCNVector3(0, 0, -1))
                SCNTransaction.flush()
                let image = renderer.snapshot(atTime: 0, with: CGSize(width: 328, height: 532), antialiasingMode: .multisampling4X)
                let attachment = XCTAttachment(data: try XCTUnwrap(image.pngData()), uniformTypeIdentifier: "public.png")
                attachment.name = "brass-\(label)-\(pose)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
    }

    func testFivePerKindAndPersistence() {
        XCTAssertEqual(CueStyle.allCases.filter { $0.kind == .small }.count, 5)
        XCTAssertEqual(CueStyle.allCases.filter { $0.kind == .large }.count, 5)
        let name = "CueStyles.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(CueStyle.selected(in: defaults), .inkDragon)
        for style in CueStyle.allCases {
            UserPreferences(defaults: defaults).cueStyle = style
            XCTAssertEqual(UserPreferences(defaults: defaults).cueStyle, style)
        }
        defaults.set("unknown", forKey: CueStyle.preferenceKey)
        XCTAssertEqual(CueStyle.selected(in: defaults), .inkDragon)
    }

    func testStylesPreserveOriginalDimensionsPoseAndRestore() throws {
        let model = try XCTUnwrap(TableModelLoader.loadTable()?.cueStickNode)
        let cue = CueStick(modelCueStickNode: model)
        XCTAssertTrue(cue.applyStyle(.original))
        cue.update(cueBallPosition: SCNVector3(0.2,0.8,-0.1), aimDirection: SCNVector3(0.8,0,0.6), pullBack: 0.1, elevation: 0.2)
        cue.show()
        let nodes = geometryNodes(cue.rootNode)
        let originals = nodes.map { $0.geometry! }
        let originalMaterials = originals.flatMap(\.materials)
        let originalColors = originalMaterials.map { String(describing: $0.diffuse.contents) }
        let originalNormals = originalMaterials.map { String(describing: $0.normal.contents) }
        let baseline = try worldVertices(nodes)
        let transforms = nodes.map(\.worldTransform)
        let rootTransform = cue.rootNode.transform
        let oldTip = CuePhysics.tipDiameter
        let oldLength = CueClearance.shaftLength
        for style in CueStyle.allCases where style != .original {
            XCTAssertTrue(cue.applyStyle(style), style.rawValue)
            XCTAssertEqual(cue.style, style)
            XCTAssertEqual(originalMaterials.map { String(describing: $0.diffuse.contents) }, originalColors)
            XCTAssertEqual(originalMaterials.map { String(describing: $0.normal.contents) }, originalNormals)
            XCTAssertNotNil(CueStyleModel.preview(style))
            let tip = try XCTUnwrap(nodes.flatMap { $0.geometry!.materials }.first { $0.name == "PiTou" })
            let tint = try XCTUnwrap(tip.multiply.contents as? UIColor)
            XCTAssertEqual(tint, UIColor.white, "Generated texture must not be tinted twice")
            XCTAssertNotNil(tip.diffuse.contents as? UIImage)
            XCTAssertNil(tip.normal.contents)
            XCTAssertEqual((tip.metalness.contents as? NSNumber)?.doubleValue, 0)
            if style.kind == .large {
                let ferrule = try XCTUnwrap(nodes.flatMap { $0.geometry!.materials }.first { $0.name == "copp" })
                XCTAssertEqual(ferrule.diffuse.contents as? UIColor, UIColor(red: 0.945, green: 0.926, blue: 0.87, alpha: 1))
                XCTAssertEqual((ferrule.metalness.contents as? NSNumber)?.doubleValue, 0)
                let roughness = try XCTUnwrap(ferrule.roughness.contents as? NSNumber)
                XCTAssertEqual(roughness.doubleValue, 0.28, accuracy: 0.0001)
                XCTAssertEqual(ferrule.roughness.intensity, 1, accuracy: 0.0001)
                XCTAssertFalse(ferrule.shaderModifiers?[.fragment]?.contains(CueStyleModel.brassReflection) == true)
            }
            let current=try worldVertices(nodes)
            // Original and UV-only USDZ sources differ below one micrometre.
            // Comparing independently rounded strings creates boundary failures
            // after a legitimate pole translation. Compare the quantized points
            // within one unit in each axis, in both directions; keep count exact.
            func covered(_ point:String,by cloud:Set<String>) -> Bool {
                if cloud.contains(point) { return true }
                let p=point.split(separator:",").compactMap { Int($0) }
                guard p.count == 3 else { return false }
                for x in -1...1 { for y in -1...1 { for z in -1...1 {
                    if cloud.contains("\(p[0]+x),\(p[1]+y),\(p[2]+z)") { return true }
                } } }
                return false
            }
            XCTAssertEqual(current.count,baseline.count)
            XCTAssertTrue(current.allSatisfy { covered($0,by:baseline) } && baseline.allSatisfy { covered($0,by:current) },
                "Vertex displacement exceeds 1 micrometre per axis for \(style)")
            for (node, transform) in zip(nodes, transforms) { XCTAssertTrue(SCNMatrix4EqualToMatrix4(node.worldTransform, transform)) }
            XCTAssertTrue(SCNMatrix4EqualToMatrix4(cue.rootNode.transform, rootTransform))
            XCTAssertFalse(cue.rootNode.isHidden)
            XCTAssertEqual(CuePhysics.tipDiameter, oldTip)
            XCTAssertEqual(CueClearance.shaftLength, oldLength)
        }
        XCTAssertTrue(cue.applyStyle(.original))
        for (node, original) in zip(nodes, originals) { XCTAssertTrue(node.geometry === original) }
    }

    func testRenderEveryStyleUsingAppCue() throws {
        let output = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("output/cue-stickers/app-renders")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let model = try XCTUnwrap(TableModelLoader.loadTable()?.cueStickNode)
        let cue = CueStick(modelCueStickNode: model)
        cue.update(cueBallPosition: SCNVector3Zero, aimDirection: SCNVector3(0,0,-1));cue.show()
        let scene = SCNScene();scene.rootNode.addChildNode(cue.rootNode)
        scene.background.contents = UIColor(white: 0.22, alpha: 1)
        let camera = SCNNode();camera.camera = SCNCamera();camera.camera?.usesOrthographicProjection = true
        camera.camera?.orthographicScale = 0.19
        camera.position = SCNVector3(0,2,0.76)
        camera.look(at: SCNVector3(0,0,0.76), up: SCNVector3(1,0,0), localFront: SCNVector3(0,0,-1))
        scene.rootNode.addChildNode(camera)
        let ambient = SCNNode();ambient.light = SCNLight();ambient.light?.type = .ambient;ambient.light?.intensity = 250
        scene.rootNode.addChildNode(ambient)
        let light = SCNNode();light.light = SCNLight();light.light?.type = .directional;light.light?.intensity = 600;light.eulerAngles = SCNVector3(-Float.pi / 4, 0, Float.pi / 4)
        scene.rootNode.addChildNode(light)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene;renderer.pointOfView = camera
        var signatures = Set<Data>()
        for style in CueStyle.allCases {
            XCTAssertTrue(cue.applyStyle(style))
            SCNTransaction.flush()
            let image = renderer.snapshot(atTime: 0, with: CGSize(width: 1600,height: 320), antialiasingMode: .multisampling4X)
            if style != .original {
                let pixels = try centerStrip(image)
                let colored = pixels.filter { max($0.x, max($0.y, $0.z)) - min($0.x, min($0.y, $0.z)) > 12 && max($0.x, max($0.y, $0.z)) < 245 }.count
                if style != .circuit {
                    XCTAssertGreaterThan(colored, 40, "Cue finish washed out or missing: \(style)")
                } else {
                    XCTAssertGreaterThan(pixels.filter { max($0.x, max($0.y, $0.z)) < 45 }.count, 200, "Carbon shaft must remain dark")
                }
            }
            let data = try XCTUnwrap(image.pngData());signatures.insert(data)
            try data.write(to: output.appendingPathComponent(style.rawValue + ".png"))
            if style == .inkDragon || style == .original {
                camera.camera?.orthographicScale = 0.015
                camera.position = SCNVector3(0, 2, 0.07)
                camera.look(at: SCNVector3(0, 0, 0.07), up: SCNVector3(1, 0, 0), localFront: SCNVector3(0, 0, -1))
                let closeup = renderer.snapshot(atTime: 0, with: CGSize(width: 1600, height: 480), antialiasingMode: .multisampling4X)
                try XCTUnwrap(closeup.pngData()).write(to: output.appendingPathComponent(style.rawValue + "-tip.png"))
                camera.camera?.orthographicScale = 0.19
                camera.position = SCNVector3(0, 2, 0.76)
                camera.look(at: SCNVector3(0, 0, 0.76), up: SCNVector3(1, 0, 0), localFront: SCNVector3(0, 0, -1))
            }
        }
        XCTAssertEqual(signatures.count, 11, "Every style must produce a different actual rendered cue")
    }

    private func centerStrip(_ image: UIImage) throws -> [SIMD3<Int>] {
        let cg = try XCTUnwrap(image.cgImage)
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: cg.width, height: cg.height,
            bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return (220..<1380).map { x in
            let offset = ((cg.height / 2) * cg.width + x) * 4
            return SIMD3(Int(bytes[offset]), Int(bytes[offset + 1]), Int(bytes[offset + 2]))
        }
    }

    private func geometryNodes(_ root: SCNNode) -> [SCNNode] {
        var result: [SCNNode] = []
        root.enumerateChildNodes { node, _ in if node.geometry != nil { result.append(node) } }
        return result
    }

    private func worldVertices(_ nodes: [SCNNode]) throws -> Set<String> {
        var result = Set<String>()
        for node in nodes {
            let source = try XCTUnwrap(node.geometry?.sources(for: .vertex).first)
            XCTAssertTrue(source.usesFloatComponents);XCTAssertEqual(source.bytesPerComponent,4)
            for index in 0..<source.vectorCount {
                let p = source.data.withUnsafeBytes { raw in
                    let offset = source.dataOffset + index * source.dataStride
                    return SCNVector3(raw.loadUnaligned(fromByteOffset: offset, as: Float.self),raw.loadUnaligned(fromByteOffset: offset+4, as: Float.self),raw.loadUnaligned(fromByteOffset: offset+8, as: Float.self))
                }
                let world = node.convertPosition(p, to: nil)
                // Micrometer grid is much finer than any physics tolerance.
                result.insert("\(Int((world.x*1e6).rounded())),\(Int((world.y*1e6).rounded())),\(Int((world.z*1e6).rounded()))")
            }
        }
        return result
    }
}


/// Actual rendered comparison against the former node-opacity implementation.
@MainActor
final class CueFadeRenderingTests: XCTestCase {
    private var output: URL {
        URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("build/cue-fade-20260927/final-\(UIDevice.current.systemVersion)")
    }

    private func legacyOpacity(_ cue: CueStick) {
        cue.rootNode.enumerateHierarchy { node, _ in
            for material in node.geometry?.materials ?? [] {
                var modifiers = material.shaderModifiers ?? [:]
                if let source = modifiers[.fragment] {
                    modifiers[.fragment] = source
                        .replacingOccurrences(of: "#pragma arguments\nfloat cueFadeOpacity;\n#pragma transparent\n", with: "")
                        .replacingOccurrences(of: "\n// cueOpacityAnimation\n_output.color *= cueFadeOpacity;\n", with: "")
                    material.shaderModifiers = modifiers
                }
            }
        }
    }

    private func pixels(_ image: UIImage) throws -> [UInt8] {
        let cg = try XCTUnwrap(image.cgImage)
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        try bytes.withUnsafeMutableBytes { raw in
            let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: cg.width, height: cg.height,
                bitsPerComponent: 8, bytesPerRow: cg.width * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
            context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        }
        return bytes
    }

    func testOpaqueAndFadeMatchLegacyAcrossStylesAndCameras() throws {
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        var report: [[String: Any]] = []
        for style in [CueStyle.original, .inkDragon, .circuit] {
            for perspective in [false, true] {
                var reference: [[UInt8]] = []
                let label = "\(style.rawValue)-\(perspective ? "3d" : "2d")"
                for legacy in [true, false] {
                    let scene = AngleTrainingScene()
                    scene.setupScene(mobileRendering: true)
                    let cue = try XCTUnwrap(scene.cueStick)
                    XCTAssertTrue(cue.applyStyle(style))
                    // Match the same installed production finish after style selection.
                    MobileReferenceLighting.applySurfaceFinishes(to: scene)
                    cue.prepareOpacityAnimation()
                    if legacy { legacyOpacity(cue) }
                    let point = SCNVector3(0, scene.surfaceY + AngleSceneCalculator.ballRadius, 0)
                    cue.update(cueBallPosition: point, aimDirection: SCNVector3(1, 0, 0)); cue.show()
                    scene.setCameraMode(perspective ? .perspective3D : .topDown2D, animated: false)
                    if perspective {
                        scene.cameraRig?.enterAiming(cueBallPosition: point, targetDirection: SCNVector3(1, 0, 0), entryZoom: 0.25)
                        scene.cameraRig?.snapToTarget()
                    }
                    let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
                    renderer.scene = scene; renderer.pointOfView = scene.cameraNode; renderer.delegate = scene.contactOcclusion
                    let size = CGSize(width: 1000, height: 600)
                    for _ in 0..<4 { _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X) }
                    for (index, opacity) in [CGFloat(1), 0.99, 0.5, 0.01, 0].enumerated() {
                        cue.rootNode.isHidden = opacity == 0
                        if legacy { cue.rootNode.opacity = opacity } else { cue.setFadeOpacity(opacity) }
                        SCNTransaction.flush()
                        let start = CACurrentMediaTime()
                        let image = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
                        let elapsed = (CACurrentMediaTime() - start) * 1000
                        let bytes = try pixels(image)
                        try XCTUnwrap(image.pngData()).write(to: output.appendingPathComponent("\(label)-\(legacy ? "before" : "after")-\(index).png"))
                        var row: [String: Any] = ["fixture": label, "legacy": legacy, "opacity": opacity, "snapshotMs": elapsed]
                        if legacy { reference.append(bytes) }
                        else {
                            var changed = 0, sum = 0, maxDifference = 0
                            for pixel in stride(from: 0, to: bytes.count, by: 4) {
                                var pixelChanged = false
                                for channel in 0..<3 {
                                    let d = abs(Int(bytes[pixel + channel]) - Int(reference[index][pixel + channel]))
                                    sum += d; maxDifference = max(maxDifference, d)
                                    if d > 1 { pixelChanged = true }
                                }
                                if pixelChanged { changed += 1 }
                            }
                            let mean = Double(sum) / Double(1000 * 600 * 3)
                            row["changedPixelsAboveOneLevel"] = changed; row["meanRGBDifference"] = mean; row["maxRGBDifference"] = maxDifference
                            // Explicit transparency changes MSAA blending at the cue's
                            // silhouette, even at alpha=1. Require exact untouched
                            // background, and less than one 8-bit level average error
                            // over actual cue pixels (not diluted by the whole frame).
                            var cuePixels = 0, outsideDifference = 0, cueDifference = 0, missingCueDifference = 0
                            for pixel in stride(from: 0, to: bytes.count, by: 4) {
                                let mask = (0..<3).contains { reference[0][pixel + $0] != reference[4][pixel + $0] }
                                for channel in 0..<3 {
                                    let d = abs(Int(bytes[pixel + channel]) - Int(reference[index][pixel + channel]))
                                    if mask {
                                        cueDifference += d
                                        missingCueDifference += abs(Int(reference[0][pixel + channel]) - Int(reference[4][pixel + channel]))
                                    } else { outsideDifference += d }
                                }
                                if mask { cuePixels += 1 }
                            }
                            XCTAssertGreaterThan(cuePixels, 0)
                            XCTAssertEqual(outsideDifference, 0, "Background changed: \(label)")
                            XCTAssertGreaterThan(Double(missingCueDifference) / Double(max(1, cuePixels * 3)), 1,
                                                 "An absent cue must fail this image criterion")
                            let cueMean = Double(cueDifference) / Double(max(1, cuePixels * 3))
                            row["cueMeanRGBDifference"] = cueMean
                            if opacity == 0 { XCTAssertEqual(sum, 0, label) }
                            else { XCTAssertLessThan(cueMean, 1, label) }
                            XCTAssertEqual(cue.rootNode.opacity, 1)
                        }
                        report.append(row)
                    }
                    if !legacy {
                        cue.hide(); cue.show()
                        XCTAssertEqual(cue.fadeOpacity, 1)
                        XCTAssertEqual(cue.rootNode.opacity, 1)
                        XCTAssertFalse(cue.rootNode.isHidden)
                    }
                }
                XCTAssertNotEqual(reference[0], reference[4], "Fixture must actually draw the cue")
            }
        }
        try JSONSerialization.data(withJSONObject: report, options: [.prettyPrinted, .sortedKeys])
            .write(to: output.appendingPathComponent("comparison.json"))
    }

    func testFadeActionCompletesAndNextShotRestoresVisibility() throws {
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
        let cue = try XCTUnwrap(scene.cueStick)
        cue.update(cueBallPosition: SCNVector3(0, scene.surfaceY + AngleSceneCalculator.ballRadius, 0), aimDirection: SCNVector3(1, 0, 0))
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode
        let size = CGSize(width: 320, height: 240)
        for shot in 0..<2 {
            cue.show()
            let start = Double(shot) * 2
            _ = renderer.snapshot(atTime: start, with: size, antialiasingMode: .none)
            var completed = false
            cue.fadeOut(duration: 0.2) { completed = true }
            _ = renderer.snapshot(atTime: start + 0.01, with: size, antialiasingMode: .none)
            _ = renderer.snapshot(atTime: start + 0.11, with: size, antialiasingMode: .none)
            XCTAssertGreaterThan(cue.fadeOpacity, 0); XCTAssertLessThan(cue.fadeOpacity, 1)
            XCTAssertEqual(cue.rootNode.opacity, 1)
            _ = renderer.snapshot(atTime: start + 0.4, with: size, antialiasingMode: .none)
            _ = renderer.snapshot(atTime: start + 0.5, with: size, antialiasingMode: .none)
            XCTAssertTrue(completed); XCTAssertTrue(cue.rootNode.isHidden)
            XCTAssertEqual(cue.fadeOpacity, 1)
        }
    }
}


/// Production cue geometry and close-up evidence for the detached-tip regression.
@MainActor
final class CueTipGeometryTests: XCTestCase {
    func testUnavailableContactHidesCueButRetainsAccessAndRecovers() throws {
        let scene=AngleTrainingScene(); scene.setupScene(); scene.hideAllBalls()
        let r=AngleSceneCalculator.ballRadius, aim=SCNVector3(1,0,0)
        let cue=SCNVector3(0,scene.surfaceY+r,0)
        scene.showBall(key:PositionPlayBall.cueKey,scenePosition:cue)
        scene.showBall(key:"_1",scenePosition:SCNVector3(-2*r,cue.y,0))
        // An explicitly horizontal cue cannot pass through a touching rear ball.
        // Exercise the production scene rejection, then recover without recreating it.
        scene.explicitCueElevation=0
        let strike=CueStroke.strikePosition(cue:cue,aim:aim,spinX:0,spinY:0.5)
        scene.updateCueStick(cueBallPosition:strike,aimDirection:aim)
        XCTAssertTrue(try XCTUnwrap(scene.cueStick).rootNode.isHidden)
        let blocked=try XCTUnwrap(scene.cueAccessSnapshot)
        XCTAssertFalse(blocked.isAvailable(spinX:0,spinY:0.5))
        XCTAssertNil(blocked.resolvedPose(spinX:0,spinY:0.5))
        scene.explicitCueElevation=nil
        scene.updateCueStick(cueBallPosition:strike,aimDirection:aim)
        XCTAssertFalse(try XCTUnwrap(scene.cueStick).rootNode.isHidden)
        XCTAssertTrue(try XCTUnwrap(scene.cueAccessSnapshot).isAvailable(spinX:0,spinY:0.5))
        XCTAssertNil(scene.cueStick?.rootNode.childNode(withName:"contactCrown",recursively:true))
    }

    func testOriginalTipContactAcrossSpinElevationAndBearing() throws {
        let scene = AngleTrainingScene(); scene.setupScene(mobileRendering: true)
        let stick = try XCTUnwrap(scene.cueStick)
        let radius = AngleSceneCalculator.ballRadius
        let cue = SCNVector3(0.17, scene.surfaceY + radius, -0.11)
        let output = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("output/cue-access-full-20261206/geometry")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        // Independent indexed-face decoder for the bundled PiTou surface. Unlike
        // the production vertex envelope, this checks triangle interiors as well.
        func tipTriangles() throws -> [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)] {
            var triangles: [(SIMD3<Float>, SIMD3<Float>, SIMD3<Float>)] = []
            stick.rootNode.enumerateHierarchy { node, _ in
                guard let geometry = node.geometry, let source = geometry.sources(for: .vertex).first,
                      let sourceIndex = geometry.sources.firstIndex(where: { $0 === source }) else { return }
                let channel = geometry.geometrySourceChannels?[sourceIndex].intValue ?? 0
                for (i, element) in geometry.elements.enumerated() where geometry.materials[i % geometry.materials.count].name == "PiTou" {
                    element.data.withUnsafeBytes { indices in
                        source.data.withUnsafeBytes { positions in
                            func index(_ i: Int) -> Int {
                                let offset = i * element.bytesPerIndex
                                switch element.bytesPerIndex {
                                case 1: return Int(indices.loadUnaligned(fromByteOffset: offset, as: UInt8.self))
                                case 2: return Int(indices.loadUnaligned(fromByteOffset: offset, as: UInt16.self))
                                default: return Int(indices.loadUnaligned(fromByteOffset: offset, as: UInt32.self))
                                }
                            }
                            let counts = element.primitiveType == .polygon
                                ? (0..<element.primitiveCount).map(index) : Array(repeating: 3, count: element.primitiveCount)
                            let header = element.primitiveType == .polygon ? element.primitiveCount : 0
                            let total = counts.reduce(0,+), channels = element.indicesChannelCount
                            func vertex(_ corner: Int) -> SIMD3<Float> {
                                let offset = header + (element.hasInterleavedIndicesChannels ? corner*channels+channel : channel*total+corner)
                                let base = source.dataOffset + index(offset) * source.dataStride
                                let p = SCNVector3(positions.loadUnaligned(fromByteOffset: base, as: Float.self),
                                    positions.loadUnaligned(fromByteOffset: base+4, as: Float.self),
                                    positions.loadUnaligned(fromByteOffset: base+8, as: Float.self))
                                return SIMD3<Float>(node.convertPosition(p, to: stick.rootNode))
                            }
                            var corner = 0
                            for count in counts {
                                if count >= 3 {
                                    for j in 1..<(count-1) { triangles.append((vertex(corner),vertex(corner+j),vertex(corner+j+1))) }
                                }
                                corner += count
                            }
                        }
                    }
                }
            }
            XCTAssertGreaterThan(triangles.count, 100)
            return triangles
        }
        func closest(_ p: SIMD3<Float>, _ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) -> SIMD3<Float> {
            let ab=b-a, ac=c-a, ap=p-a
            let d1=simd_dot(ab,ap), d2=simd_dot(ac,ap)
            if d1 <= 0 && d2 <= 0 { return a }
            let bp=p-b, d3=simd_dot(ab,bp), d4=simd_dot(ac,bp)
            if d3 >= 0 && d4 <= d3 { return b }
            let vc=d1*d4-d3*d2
            if vc <= 0 && d1 >= 0 && d3 <= 0 { return a + ab*(d1/(d1-d3)) }
            let cp=p-c, d5=simd_dot(ab,cp), d6=simd_dot(ac,cp)
            if d6 >= 0 && d5 <= d6 { return c }
            let vb=d5*d2-d1*d6
            if vb <= 0 && d2 >= 0 && d6 <= 0 { return a + ac*(d2/(d2-d6)) }
            let va=d3*d6-d5*d4
            if va <= 0 && d4-d3 >= 0 && d5-d6 >= 0 { return b+(c-b)*((d4-d3)/((d4-d3)+(d5-d6))) }
            let sum=va+vb+vc
            if abs(sum) < 1e-24 { return a }
            return a+ab*(vb/sum)+ac*(vc/sum)
        }
        // Known face-interior and outside-edge distances protect the independent oracle.
        XCTAssertEqual(simd_distance(closest(.init(0.2,0.2,1),.zero,.init(1,0,0),.init(0,1,0)),.init(0.2,0.2,0)),0,accuracy:1e-6)
        XCTAssertEqual(simd_distance(closest(.init(2,0,0),.zero,.init(1,0,0),.init(0,1,0)),.init(1,0,0)),0,accuracy:1e-6)
        var spins: [(Double, Double)] = [(0,0)]
        for amplitude: Double in [0.1,0.25,0.4,0.5] {
            for i in 0..<16 {
                let angle = Double(i) * (2 * Double.pi / 16)
                spins.append((amplitude * cos(angle), amplitude * sin(angle)))
            }
        }
        var rows: [[String: Any]] = [], failures: [[String: Any]] = []
        var minimum=Float.infinity, maximum = -Float.infinity, maximumContactOffset: Float = 0
        for style in [CueStyle.original, .inkDragon, .circuit] {
            XCTAssertTrue(stick.applyStyle(style))
            let triangles = try tipTriangles()
            for degrees: Float in [0,5,15,30,45,60,75,85] {
                for bearing: Float in [0,45,135,270] {
                    let aim = SCNVector3(cosf(bearing * .pi/180),0,sinf(bearing * .pi/180))
                    let access = CueStrikeAccess(cue: cue, aim: aim, obstacles: [], surfaceY: scene.surfaceY, profile: stick.clearanceProfile)
                    for (x,y) in spins {
                        let pose=access.pose(spinX:x,spinY:y,elevation:degrees * .pi/180)
                        stick.update(cueBallPosition:pose.pivot,aimDirection:aim,elevation:pose.elevation,tipInset:pose.inset)
                        let center=SIMD3<Float>(stick.rootNode.convertPosition(cue, from: scene.rootNode))
                        let contact=SIMD3<Float>(stick.rootNode.convertPosition(pose.contact, from: scene.rootNode))
                        var distance=Float.infinity, contactDistance=Float.infinity
                        for (a,b,c) in triangles {
                            distance=min(distance,simd_distance(closest(center,a,b,c),center))
                            contactDistance=min(contactDistance,simd_distance(closest(contact,a,b,c),contact))
                        }
                        let gap=distance-radius
                        minimum=min(minimum,gap); maximum=max(maximum,gap)
                        maximumContactOffset=max(maximumContactOffset,contactDistance)
                        let row: [String:Any] = ["style":style.rawValue,"elevation":degrees,"bearing":bearing,
                            "spinX":x,"spinY":y,"gapMM":gap*1000,"nominalContactToMeshMM":contactDistance*1000]
                        rows.append(row)
                        if gap < -0.00005 || gap >= 0.0005 || !gap.isFinite { failures.append(row) }
                    }
                }
            }
        }
        let data: [String:Any] = ["cases":rows.count,"minimumGapMM":minimum*1000,"maximumGapMM":maximum*1000,
            "maximumNominalContactToMeshMM":maximumContactOffset*1000,"failures":failures,"samples":rows,
            "scope":"Contact only; explicit high elevations do not assert cloth/rail accessibility."]
        try JSONSerialization.data(withJSONObject:data,options:[.prettyPrinted,.sortedKeys]).write(to:output.appendingPathComponent("matrix.json"))
        XCTAssertEqual(rows.count,6240)
        XCTAssertTrue(failures.isEmpty,"Actual triangle surface contact failures: \(failures.prefix(4))")
    }

    func testOriginalTipFrozenRailAndRearTouchingEvidence() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(mobileRendering: true)
        let stick = try XCTUnwrap(scene.cueStick)
        XCTAssertTrue(stick.applyStyle(.inkDragon))
        XCTAssertNil(stick.rootNode.childNode(withName: "contactCrown", recursively: true))
        let radius = AngleSceneCalculator.ballRadius
        let halfLength = AngleSceneCalculator.innerLength / 2
        let aim = SCNVector3(1,0,0)
        let output = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("output/cue-tip-contact-20261206/native")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode; renderer.delegate = scene.contactOcclusion
        let camera = try XCTUnwrap(scene.cameraNode)
        camera.camera?.usesOrthographicProjection = true
        camera.camera?.zNear = 0.001
        var results: [[String: Any]] = []
        for rearBall in [false, true] {
            scene.hideAllBalls()
            let name = rearBall ? "rear-touching-high" : "frozen-rail-high"
            let cue = SCNVector3(rearBall ? 0 : -halfLength + radius, scene.surfaceY + radius, 0)
            let obstacle = SCNVector3(cue.x - 2 * radius, cue.y, 0)
            scene.showBall(key: PositionPlayBall.cueKey, scenePosition: cue)
            if rearBall { scene.showBall(key: "_1", scenePosition: obstacle) }
            // Use the production scene's actual visible balls and measured cue profile.
            let access = try XCTUnwrap(scene.cueStrikeAccess(aim: aim))
            let pose = try XCTUnwrap(access.resolvedPose(spinX: 0, spinY: 0.5))
            XCTAssertLessThan(pose.elevation, CueStrikeAccess.maximumElevation)
            XCTAssertTrue(access.isAvailable(spinX: 0, spinY: 0.5))
            XCTAssertFalse(access.isAvailable(spinX: 0, spinY: -0.5))
            let follow = CueStroke.clampedFollowThroughPull(cueBallPosition: pose.pivot, aimDirection: aim,
                obstacleCenters: rearBall ? [obstacle] : [], elevation: pose.elevation,
                tipInset: pose.inset, surfaceY: scene.surfaceY, profile: stick.clearanceProfile)
            var nearestCue = Float.infinity, nearestObstacle = Float.infinity, minimumRailHeight = Float.infinity
            var checkedVertices = 0
            // Address, full backswing, then a sampled forward sweep. The cue ball
            // leaves on contact, so only address is checked against its initial position.
            let pulls: [Float] = [0, CueStroke.maximumPullBack] + (1...20).map { follow * Float($0) / 20 }
            for pull in pulls {
                stick.update(cueBallPosition: pose.pivot, aimDirection: aim, pullBack: pull,
                    elevation: pose.elevation, tipInset: pose.inset)
                stick.rootNode.enumerateHierarchy { node, _ in
                    for vertex in CueStick.renderedVertices(node) {
                        let point = node.convertPosition(vertex, to: scene.rootNode)
                        func gap(to center: SCNVector3) -> Float {
                            sqrtf(powf(point.x-center.x,2)+powf(point.y-center.y,2)+powf(point.z-center.z,2)) - radius
                        }
                        if pull == 0 {
                            let gap = gap(to: cue)
                            nearestCue = min(nearestCue, gap)
                            XCTAssertGreaterThanOrEqual(gap, -0.00005, "Original tip must not enter cue ball")
                        }
                        if rearBall {
                            let gap = gap(to: obstacle)
                            nearestObstacle = min(nearestObstacle, gap)
                            XCTAssertGreaterThanOrEqual(gap, CueClearance.ballClearance - 0.00001)
                        } else if point.x <= -halfLength {
                            let gap = point.y - scene.surfaceY - BTTablePhysics.cushionHeight
                            minimumRailHeight = min(minimumRailHeight, gap)
                            XCTAssertGreaterThanOrEqual(gap, -0.00001, "Cue must clear the end rail")
                        }
                        checkedVertices += 1
                    }
                }
            }
            XCTAssertLessThan(nearestCue, 0.0005)
            XCTAssertGreaterThan(checkedVertices, 10000)
            stick.update(cueBallPosition: pose.pivot, aimDirection: aim,
                elevation: pose.elevation, tipInset: pose.inset)
            stick.show()
            // Production meshes/materials/light, with inspection cameras only;
            // no contact marker that might hide the tip/ball junction.
            for close in [false, true] {
                let target = close ? pose.contact : SCNVector3(cue.x - 0.055, scene.surfaceY + 0.055, 0)
                camera.camera?.orthographicScale = close ? 0.028 : 0.095
                camera.position = SCNVector3(target.x, target.y + (close ? 0.025 : 0.06), 0.5)
                camera.look(at: target)
                SCNTransaction.flush()
                let screenshot = renderer.snapshot(atTime: 0, with: CGSize(width: 1200, height: 720), antialiasingMode: .multisampling4X)
                let filename = name + (close ? "-contact" : "-side")
                try XCTUnwrap(screenshot.pngData()).write(to: output.appendingPathComponent(filename + ".png"))
                let attachment = XCTAttachment(image: screenshot); attachment.name = filename
                attachment.lifetime = .keepAlways; add(attachment)
            }
            var result: [String: Any] = ["scenario": name, "elevationDegrees": pose.elevation * 180 / .pi,
                "spinX": 0, "spinY": 0.5, "tipBallGapMM": nearestCue * 1000,
                "checkedVertices": checkedVertices, "poses": pulls.count, "followThroughM": follow]
            if rearBall { result["minimumObstacleGapMM"] = nearestObstacle * 1000 }
            else { result["minimumRailTopGapMM"] = minimumRailHeight * 1000 }
            results.append(result)
        }
        try JSONSerialization.data(withJSONObject: results, options: [.prettyPrinted, .sortedKeys])
            .write(to: output.appendingPathComponent("measurements.json"))
    }

    func testRenderedVerticesIgnoreIndexBufferPadding() {
        let vertices = [SCNVector3(9,9,9), SCNVector3(0,0,0), SCNVector3(1,0,0), SCNVector3(0,1,0)]
        let indices: [UInt16] = [1,2,3,0]
        let data = indices.withUnsafeBytes { Data($0) }
        let element = SCNGeometryElement(data: data, primitiveType: .triangles, primitiveCount: 1, bytesPerIndex: 2)
        let node = SCNNode(geometry: SCNGeometry(sources: [SCNGeometrySource(vertices: vertices)], elements: [element]))
        let rendered = CueStick.renderedVertices(node)
        XCTAssertEqual(rendered.count, 3)
        XCTAssertFalse(rendered.contains { $0.x == 9 }, "Buffer padding must not invent a far-away leather vertex")
    }

    func testPolygonHeadersAndUVChannelsAreNotPositionIndices() {
        let vertices = [SCNVector3(0,0,0), SCNVector3(1,0,0), SCNVector3(0,1,0), SCNVector3(9,9,9), SCNVector3(8,8,8)]
        let uv = SCNGeometrySource(textureCoordinates: Array(repeating: CGPoint.zero, count: 5))
        for (interleaved, positionChannel, indices): (Bool, Int, [UInt32]) in [
            (true, 0, [3, 0,4, 1,4, 2,4]), (false, 0, [3, 0,1,2, 4,4,4]),
            (true, 1, [3, 4,0, 4,1, 4,2]), (false, 1, [3, 4,4,4, 0,1,2])
        ] {
            let data = indices.withUnsafeBytes { Data($0) }
            let element = SCNGeometryElement(data: data, primitiveType: .polygon, primitiveCount: 1,
                indicesChannelCount: 2, interleavedIndicesChannels: interleaved, bytesPerIndex: 4)
            let geometry = SCNGeometry(sources: [SCNGeometrySource(vertices: vertices), uv], elements: [element],
                sourceChannels: [NSNumber(value: positionChannel), NSNumber(value: 1-positionChannel)])
            let rendered = CueStick.renderedVertices(SCNNode(geometry: geometry))
            XCTAssertEqual(rendered.count, 3)
            XCTAssertTrue(rendered.allSatisfy { $0.x <= 1 && $0.y <= 1 })
        }
    }

    func testOriginalAssetTipIsPreservedAcrossStylesAndPoses() throws {
        let model = try XCTUnwrap(TableModelLoader.loadTable()?.cueStickNode)
        let (lo, hi) = model.boundingBox
        let pole = model.convertPosition(SCNVector3((lo.x+hi.x)/2,(lo.y+hi.y)/2,lo.z), to: nil)
        func leatherPoints(_ root: SCNNode, in space: SCNNode?) -> [SCNVector3] {
            var points: [SCNVector3] = []
            root.enumerateHierarchy { node, _ in
                guard let geometry = node.geometry else { return }
                for (i, element) in geometry.elements.enumerated() where geometry.materials[i % geometry.materials.count].name == "PiTou" {
                    points += CueStick.renderedVertices(node, elements: [element]).map { node.convertPosition($0, to: space) }
                }
            }
            return points
        }
        let original = leatherPoints(model, in: nil).map { SCNVector3($0.x-pole.x,$0.y-pole.y,$0.z-pole.z) }
        XCTAssertFalse(original.isEmpty)
        let expectedRadius = try XCTUnwrap(original.map { hypotf($0.x,$0.y) }.max())
        let expectedLength = try XCTUnwrap(original.map(\.z).max())
        let cue = CueStick(modelCueStickNode: model)
        for pull: Float in [0, 0.10] {
            cue.update(cueBallPosition: SCNVector3(0.2,0.8,-0.1), aimDirection: SCNVector3(0.8,0,0.6), pullBack: pull, elevation: 0.2)
            for style in CueStyle.allCases {
                XCTAssertTrue(cue.applyStyle(style))
                XCTAssertNil(cue.rootNode.childNode(withName: "contactCrown", recursively: true))
                XCTAssertEqual(cue.rootNode.childNodes.count, 1, "Only the original asset may be rendered")
                let actual = leatherPoints(cue.rootNode, in: cue.rootNode).map {
                    SCNVector3($0.x,$0.y,$0.z-CueClearance.tipOffset-pull)
                }
                XCTAssertEqual(try XCTUnwrap(actual.map(\.z).min()), 0, accuracy: 0.000001, "No leftover crown extension")
                XCTAssertEqual(try XCTUnwrap(actual.map(\.z).max()), expectedLength, accuracy: 0.000001)
                XCTAssertEqual(try XCTUnwrap(actual.map { hypotf($0.x,$0.y) }.max()), expectedRadius, accuracy: 0.000001)
                // Compare to the independently loaded PiTou mesh, not a second
                // instance of the procedural implementation under test.
                for point in actual {
                    let nearest = original.map { p in
                        max(abs(p.x-point.x),max(abs(p.y-point.y),abs(p.z-point.z)))
                    }.min()!
                    XCTAssertLessThan(nearest, 0.000001, "Original leather contour changed for \(style)")
                }
            }
        }
    }

    func testProductionOriginalTipCloseups() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(mobileRendering: true)
        scene.hideAllBalls()
        let cue = try XCTUnwrap(scene.cueStick)
        XCTAssertTrue(cue.applyStyle(.original))
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        cue.update(cueBallPosition: SCNVector3(0,y,0), aimDirection: SCNVector3(0,0,-1))
        cue.show()
        XCTAssertNil(cue.rootNode.childNode(withName: "contactCrown", recursively: true))
        var surfaces: [[String: Any]] = []
        cue.rootNode.enumerateHierarchy { node, _ in
            guard let geometry = node.geometry else { return }
            for (i, element) in geometry.elements.enumerated() {
                let material = geometry.materials[i % geometry.materials.count]
                guard ["PiTou", "copp"].contains(material.name ?? "") else { continue }
                let points = CueStick.renderedVertices(node, elements: [element]).map { node.convertPosition($0, to: cue.rootNode) }
                surfaces.append(["node": node.name ?? "", "material": material.name ?? "",
                    "points": points.map { [Double($0.x), Double($0.y), Double($0.z - CueClearance.tipOffset)] }])
            }
        }
        let output = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("output/cue-tip-original-20261206/native")
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: surfaces, options: [.prettyPrinted, .sortedKeys])
            .write(to: output.appendingPathComponent("surfaces.json"))
        let camera = try XCTUnwrap(scene.cameraNode)
        camera.camera?.usesOrthographicProjection = true
        camera.camera?.orthographicScale = 0.018
        camera.camera?.zNear = 0.001
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = camera; renderer.delegate = scene.contactOcclusion
        for style in [CueStyle.original, .inkDragon, .circuit, .wave] {
            XCTAssertTrue(cue.applyStyle(style))
            for (label, height, longitudinal) in [("side", Float(0), Float(0)), ("oblique", 0.08, -0.04)] {
                camera.position = SCNVector3(0.20, y + height, 0.037 + longitudinal)
                camera.look(at: SCNVector3(0,y,0.037))
                do {
                    SCNTransaction.flush()
                    let image = renderer.snapshot(atTime: 0, with: CGSize(width: 1000, height: 600), antialiasingMode: .multisampling4X)
                    let name = "\(style.rawValue)-\(label)-original-tip"
                    try XCTUnwrap(image.pngData()).write(to: output.appendingPathComponent(name + ".png"))
                    let attachment = XCTAttachment(image: image); attachment.name = name
                    attachment.lifetime = .keepAlways; add(attachment)
                }
            }
        }
        // Keep the white ferrule visible next to the cue ball on both light and dark shafts.
        scene.showBall(key: PositionPlayBall.cueKey, scenePosition: SCNVector3(0, y, 0))
        camera.camera?.orthographicScale = 0.065
        camera.position = SCNVector3(0.25, y + 0.08, 0.025)
        camera.look(at: SCNVector3(0, y, 0.050))
        for style in [CueStyle.wave, .circuit] {
            XCTAssertTrue(cue.applyStyle(style))
            SCNTransaction.flush()
            let image = renderer.snapshot(atTime: 0, with: CGSize(width: 1100, height: 550), antialiasingMode: .multisampling4X)
            let attachment = XCTAttachment(image: image)
            attachment.name = "\(style.rawValue)-white-ferrule"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }
}
