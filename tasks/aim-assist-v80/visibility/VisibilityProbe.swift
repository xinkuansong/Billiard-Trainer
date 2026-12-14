// Diagnostic overlay appended to the owned test snapshot, never shipped in the App.
@MainActor
final class GhostVisibilityProbe: XCTestCase {
    private func attach(_ image: UIImage, _ name: String) {
        let item = XCTAttachment(image: image)
        item.name = name
        item.lifetime = .keepAlways
        add(item)
    }

    func testAlphaCalibration() throws {
        let scene = SCNScene()
        scene.background.contents = UIColor.black
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.usesOrthographicProjection = true
        camera.camera?.orthographicScale = 1
        camera.position = SCNVector3(0, 0, 3)
        scene.rootNode.addChildNode(camera)
        let root = SCNNode()
        GhostBallAppearance.populate(root, radius: 0.65)
        root.childNodes.last?.removeFromParentNode()
        scene.rootNode.addChildNode(root)
        let material = try XCTUnwrap(root.childNodes.first?.geometry?.firstMaterial)
        let renderer = SCNRenderer(device: nil, options: nil)
        renderer.scene = scene
        renderer.pointOfView = camera
        for (name, value) in [("opaque-half", "float4(0.5, 0.5, 0.5, 1.0)"),
                              ("straight-half", "float4(1.0, 1.0, 1.0, 0.5)"),
                              ("premult-half", "float4(0.5, 0.5, 0.5, 0.5)")] {
            material.shaderModifiers = [.fragment: "#pragma transparent\n#pragma body\n_output.color = \(value);"]
            SCNTransaction.flush()
            let shot = renderer.snapshot(atTime: 0, with: CGSize(width: 256, height: 256), antialiasingMode: .none)
            attach(shot, "calibration-" + name)
        }
    }

    func testNativeCandidateComparison() throws {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: "visibility." + UUID().uuidString))
        let vm = AngleDynamicViewModel(displayDefaults: defaults)
        vm.setupScene()
        vm.setCameraMode(.perspective3D)
        vm.showsGhost3D = true
        let scene = vm.scene
        let material = try XCTUnwrap(scene.ghostSphereNode?.childNodes.first?.geometry?.firstMaterial)
        let original = try XCTUnwrap(material.shaderModifiers?[.fragment])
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
                    let shot = renderer.snapshot(atTime: 0, with: CGSize(width: 1748, height: 804), antialiasingMode: .multisampling4X)
                    attach(shot, "ghost-\(number)-\(view)-\(label)")
                }
            }
            scene.allBallNodes["_\(number)"]?.isHidden = true
        }
    }
}
