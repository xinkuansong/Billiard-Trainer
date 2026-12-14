// Fixed-white opacity comparison; appended only to an owned test snapshot.
@MainActor
final class TransparencyGhostProbe: XCTestCase {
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
        let current = try XCTUnwrap(material.shaderModifiers?[.fragment])
        let original = current.replacingOccurrences(of: "0.64 + 0.28", with: "0.20 + 0.67")
            .replacingOccurrences(of: "float3(1.0) * shade", with: "float3(0.90, 0.96, 1.0) * shade")
            .replacingOccurrences(of: "0.70 + 0.12 * rim + 0.14 * highlight, 0.0, 0.90", with: "0.43 + 0.18 * rim + 0.24 * highlight, 0.0, 0.85")
        XCTAssertNotEqual(original, current)
        let slight = current.replacingOccurrences(of: "0.70 + 0.12 * rim", with: "0.62 + 0.12 * rim")
        let clearer = current.replacingOccurrences(of: "0.70 + 0.12 * rim", with: "0.54 + 0.12 * rim")
        XCTAssertNotEqual(current, slight)
        XCTAssertNotEqual(slight, clearer)
        let candidates = [("A", original), ("D", current), ("T62", slight), ("T54", clearer)]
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
