import XCTest
import SceneKit
import Metal
@testable import CuePhys

/// Ball reflection probe (room-baked environment) — deterministic checks plus
/// optional evidence renders (`TEST_RUNNER_V62_SHOT_DIR`).
@MainActor
final class RoomReflectionProbeTests: XCTestCase {
    func testDailyAsyncProbeDoesNotBlockEntryAndRejectsOldAppearance() async throws {
        RoomReflectionProbe.resetCache()
        defer { RoomReflectionProbe.resetCache() }
        let subject = AngleTrainingScene()
        subject.configureDailyClearanceRendering(asynchronousReflection: true)
        subject.setupScene(mobileRendering: true, roomStyle: .walnut)
        XCTAssertNil(subject.roomReflectionProbe, "Cold setup returns before the main-thread completion")
        let rootIDs = subject.rootNode.childNodes.map(ObjectIdentifier.init)
        subject.applyClothColor(.burgundy)
        let finalInputs = RoomReflectionProbe.Inputs(style: .walnut, scene: subject)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let installed = subject.roomReflectionProbe else { return false }
            return installed === RoomReflectionProbe.cached(for: finalInputs)
        }, object: nil)
        await fulfillment(of: [ready], timeout: 30)
        XCTAssertEqual(rootIDs, subject.rootNode.childNodes.map(ObjectIdentifier.init))
        XCTAssertEqual(subject.installedClothColor, .burgundy)
        XCTAssertEqual(subject.roomReflectionProbe?.style, .walnut)
        XCTAssertNotNil(subject.roomReflectionProbe?.prefiltered())
    }

    func testAsyncProbeCacheResetInvalidatesPendingCompletion() async throws {
        let subject = try scene(style: .walnut)
        RoomReflectionProbe.resetCache()
        let inputs = RoomReflectionProbe.Inputs(style: .walnut, scene: subject)
        let finished = expectation(description: "cancelled bake returns without repopulating cache")
        RoomReflectionProbe.prepareAsync(inputs: inputs, scene: subject,
                                         usesPrefilteredReflection: true) { probe in
            XCTAssertTrue(Thread.isMainThread)
            XCTAssertNil(probe)
            finished.fulfill()
        }
        // Even if the GPU finishes early, delivery must recheck the purge generation.
        RoomReflectionProbe.resetCache()
        await fulfillment(of: [finished], timeout: 30)
        XCTAssertNil(RoomReflectionProbe.cached(for: inputs))
    }

    /// Measures first-consumer dependence without claiming a visual defect from cache identity alone.
    func testP01ProbeFirstConsumerOrderAudit() throws {
        defer { RoomReflectionProbe.resetCache() }
        var rows: [[String: Any]] = []
        for style in RoomStyle.allCases {
            var maps: [String: [Float]] = [:]
            for daily in [false, true] {
                RoomReflectionProbe.resetCache()
                let source = AngleTrainingScene()
                if daily { source.configureDailyClearanceRendering() }
                source.setupScene(mobileRendering: true)
                source.installReferenceRoom(style: style)
                let first = try XCTUnwrap(source.roomReflectionProbe)
                let key = daily ? "daily" : "default"
                maps[key] = readHalfTexture(first.texture)
                let repeated = try XCTUnwrap(RoomReflectionProbe.bake(scene:source,style:style))
                let repeatDiff = zip(readHalfTexture(repeated.texture),try XCTUnwrap(maps[key])).map { abs($0-$1) }
                rows.append(["room":style.rawValue,"case":"same-source repeat "+key,"meanAbsolute":repeatDiff.reduce(0,+)/Float(repeatDiff.count),"maxAbsolute":repeatDiff.max() ?? 0])
                let follower = AngleTrainingScene()
                if !daily { follower.configureDailyClearanceRendering() }
                follower.setupScene(mobileRendering: true)
                follower.installReferenceRoom(style: style)
                XCTAssertEqual(first === follower.roomReflectionProbe,
                    RoomReflectionProbe.Inputs(style: style, scene: source) == RoomReflectionProbe.Inputs(style: style, scene: follower))
                // Re-bake the follower to distinguish deterministic bake noise from cache reuse.
                let fresh = try XCTUnwrap(RoomReflectionProbe.bake(scene: follower, style: style))
                let actual = readHalfTexture(fresh.texture)
                let cached = try XCTUnwrap(maps[key])
                XCTAssertEqual(actual.count, cached.count)
                XCTAssertTrue(actual.allSatisfy(\.isFinite))
                let diffs = zip(actual, cached).map { abs($0 - $1) }
                rows.append(["room":style.rawValue,"first":key,"meanAbsolute":diffs.reduce(0,+)/Float(diffs.count),"maxAbsolute":diffs.max() ?? 0])
                if daily {
                    follower.applyTableStyle(.ivory)
                    follower.applyClothColor(.burgundy)
                    let changed = try XCTUnwrap(RoomReflectionProbe.bake(scene:follower,style:style))
                    let delta = zip(readHalfTexture(changed.texture),actual).map { abs($0-$1) }
                    rows.append(["room":style.rawValue,"case":"ivory-burgundy versus follower fresh","meanAbsolute":delta.reduce(0,+)/Float(delta.count),"maxAbsolute":delta.max() ?? 0])
                }
            }
        }
        let data = try JSONSerialization.data(withJSONObject: rows, options:[.prettyPrinted,.sortedKeys])
        print("P01_PROBE_ORDER " + String(decoding:data,as:UTF8.self))
        let a = XCTAttachment(data:data,uniformTypeIdentifier:"public.json");a.name="p01-probe-order";a.lifetime = .keepAlways;add(a)
    }

    func testP01AppearanceChangeRefreshesProbeAndRestoresCachedInput() throws {
        RoomReflectionProbe.resetCache()
        defer { RoomReflectionProbe.resetCache() }
        let first = AngleTrainingScene()
        first.configureReferenceTableRendering()
        first.applyTableStyle(.ivory, showsSights: false)
        first.applyClothColor(.burgundy)
        first.setupScene(mobileRendering: true, roomStyle: .walnut)
        let original = try XCTUnwrap(first.roomReflectionProbe)
        let peer = AngleTrainingScene()
        peer.configureDailyClearanceRendering()
        peer.applyTableStyle(.ivory, showsSights: false)
        peer.applyClothColor(.burgundy)
        peer.setupScene(mobileRendering: true, roomStyle: .walnut)
        XCTAssertTrue(original === peer.roomReflectionProbe, "Same static appearance shares resources across camera policies")
        let rootIDs = first.rootNode.childNodes.map(ObjectIdentifier.init)
        XCTAssertTrue(first.applyClothColor(.green))
        let green = try XCTUnwrap(first.roomReflectionProbe)
        XCTAssertFalse(green === original, "Changing cloth must refresh the installed probe immediately")
        XCTAssertTrue(peer.roomReflectionProbe === original, "Other scene keeps its own appearance")
        XCTAssertTrue(first.applyClothColor(.burgundy))
        XCTAssertTrue(first.roomReflectionProbe === original, "Returning to a retained input should reuse its texture")
        XCTAssertTrue(first.applyTableStyle(.charcoal, showsSights: false))
        let charcoal = try XCTUnwrap(first.roomReflectionProbe)
        XCTAssertFalse(charcoal === original)
        XCTAssertTrue(first.applyTableStyle(.charcoal, showsSights: true))
        XCTAssertFalse(first.roomReflectionProbe === charcoal, "Sight visibility is part of the static table")
        XCTAssertEqual(rootIDs, first.rootNode.childNodes.map(ObjectIdentifier.init), "Bake never inserts nodes in the host")
    }

    func testRoomMainLightDoesNotChangeFreshReflectionBakes() throws {
        let subject = try scene()
        for style in RoomStyle.allCases {
            // Bypass the cache so a stale probe cannot hide changed reflection inputs.
            subject.installReferenceRoom(style: style, mainLight: .on)
            let lit = try XCTUnwrap(RoomReflectionProbe.bake(scene: subject, style: style))
            subject.installReferenceRoom(style: style, mainLight: .off)
            let dim = try XCTUnwrap(RoomReflectionProbe.bake(scene: subject, style: style))
            XCTAssertEqual(lit.floorRadiance, dim.floorRadiance, style.rawValue)
            XCTAssertEqual(lit.irradianceSH, dim.irradianceSH, style.rawValue)
            XCTAssertTrue(readHalfTexture(lit.texture) == readHalfTexture(dim.texture), style.rawValue)
        }
    }

    func testP01ProbeBakeIgnoresBallLayoutAndPreservesLiveScene() throws {
        RoomReflectionProbe.resetCache()
        defer { RoomReflectionProbe.resetCache() }
        let subject = try scene(style: .walnut)
        subject.applyTableStyle(.ivory)
        subject.applyClothColor(.burgundy)
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = subject
        renderer.pointOfView = subject.cameraNode
        subject.contactOcclusion?.renderer(renderer, didApplyAnimationsAtTime: 0)
        let nodes = subject.rootNode.childNodes
        let visibility = nodes.map(\.isHidden)
        let pose = subject.cameraNode.transform
        let first = try XCTUnwrap(RoomReflectionProbe.bake(scene: subject, style: .walnut))
        XCTAssertEqual(visibility, nodes.map(\.isHidden))
        XCTAssertTrue(SCNMatrix4EqualToMatrix4(pose, subject.cameraNode.transform))
        let y = subject.surfaceY + AngleSceneCalculator.ballRadius
        subject.applyBallLayout(cueBallPosition: SCNVector3(0.9, y, -0.4), targetBallNumber: 13,
                                targetPosition: SCNVector3(-0.8, y, 0.3))
        subject.setPocketRoles(first: 0, second: 3)
        subject.confirmPocketSelection(at: 1)
        let pocketState = subject.pocketSelectionDescription
        var descendants: [SCNNode] = []
        subject.rootNode.enumerateChildNodes { node, _ in descendants.append(node) }
        let hiddenBefore = descendants.map(\.isHidden)
        let opacityBefore = descendants.map(\.opacity)
        subject.contactOcclusion?.renderer(renderer, didApplyAnimationsAtTime: 1)
        let second = try XCTUnwrap(RoomReflectionProbe.bake(scene: subject, style: .walnut))
        XCTAssertEqual(subject.pocketSelectionDescription, pocketState)
        XCTAssertEqual(hiddenBefore, descendants.map(\.isHidden))
        XCTAssertEqual(opacityBefore, descendants.map(\.opacity))
        let a = readHalfTexture(first.texture), b = readHalfTexture(second.texture)
        let delta = zip(a,b).map { abs($0-$1) }
        XCTAssertEqual(a.count,b.count)
        XCTAssertTrue(b.allSatisfy(\.isFinite))
        XCTAssertLessThan(delta.max() ?? 0, 0.001, "Balls, analytic shadows and pocket highlights cannot contaminate a shared static bake")
        subject.clearPocketHighlights()
        try capture(subject, name: "p01-probe-ivory-burgundy-current")
        subject.applyTableStyle(.charcoal)
        subject.applyClothColor(.green)
        try capture(subject, name: "p01-probe-charcoal-green-current")
    }

    func testP01ProbeCacheEvictionDoesNotRetainScenesOrBreakActiveProbes() throws {
        RoomReflectionProbe.resetCache()
        defer { RoomReflectionProbe.resetCache() }
        weak var releasedScene: AngleTrainingScene?
        var held: RoomReflectionProbe?
        autoreleasepool {
            let subject = AngleTrainingScene()
            releasedScene = subject
            subject.setupScene(mobileRendering: true, roomStyle: .eastern)
            held = subject.roomReflectionProbe
        }
        XCTAssertNil(releasedScene, "The cache owns textures, never scene hosts")
        let original = try XCTUnwrap(held)
        let subject = AngleTrainingScene()
        subject.setupScene(mobileRendering: true, roomStyle: .eastern)
        XCTAssertTrue(original === subject.roomReflectionProbe)
        for style in [TableStyle.ivory, .walnut, .blossom] {
            XCTAssertTrue(subject.applyTableStyle(style))
        }
        XCTAssertTrue(subject.applyTableStyle(.charcoal))
        XCTAssertFalse(original === subject.roomReflectionProbe, "The fourth appearance evicts the least recent cached entry")
        XCTAssertEqual(original.texture.width, RoomReflectionProbe.width, "Eviction leaves active consumers valid")
    }

    private var shotDirectory: URL? {
        guard let path = ProcessInfo.processInfo.environment["V62_SHOT_DIR"], path != "device" else { return nil }
        return URL(fileURLWithPath: path)
    }

    private func scene(style: RoomStyle = .tournament) throws -> AngleTrainingScene {
        let scene = AngleTrainingScene()
        scene.setupScene(mobileRendering: true)
        scene.installReferenceRoom(style: style)
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        scene.applyBallLayout(cueBallPosition: SCNVector3(-0.45, y, 0), targetBallNumber: 13,
                              targetPosition: SCNVector3(0.35, y, 0.12))
        scene.setCueBallHomeOrientation(simd_quatf(angle: 0, axis: SIMD3<Float>(0, 1, 0)))
        scene.setCameraMode(.perspective3D, animated: false)
        let rig = try XCTUnwrap(scene.cameraRig)
        rig.enterAiming(cueBallPosition: SCNVector3(-0.45, y, 0), targetDirection: SCNVector3(0.8, 0, 0.12))
        for _ in 0..<120 { rig.update(deltaTime: 1 / 60) }
        return scene
    }

    private func capture(_ scene: AngleTrainingScene, name: String, pointOfView: SCNNode? = nil) throws {
        guard let shotDirectory else { return }
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene
        renderer.pointOfView = pointOfView ?? scene.cameraNode
        renderer.delegate = scene.contactOcclusion
        renderer.autoenablesDefaultLighting = false
        let size = CGSize(width: 1176, height: 2000)
        _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        let shot = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .multisampling4X)
        let dest = shotDirectory.appendingPathComponent(name + ".png")
        try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
        try XCTUnwrap(shot.pngData()).write(to: dest)
    }

    // MARK: - Mapping

    func testEquirectMappingRoundTrip() {
        let samples: [SIMD3<Float>] = [
            SIMD3(1, 0, 0), SIMD3(-1, 0, 0), SIMD3(0, 0, 1), SIMD3(0, 0, -1),
            simd_normalize(SIMD3(0.3, 0.8, -0.5)), simd_normalize(SIMD3(-0.6, -0.2, 0.7))
        ]
        for d in samples {
            let uv = RoomReflectionProbe.uv(for: d)
            XCTAssert((0...1).contains(uv.x) && (0...1).contains(uv.y), "uv out of range for \(d)")
            let back = RoomReflectionProbe.direction(u: uv.x, v: uv.y)
            XCTAssertLessThan(simd_length(back - d), 1e-4, "round trip failed for \(d)")
        }
        // Convention anchors shared with the Metal side: -Z is the seam-free centre, +Y is the top row.
        XCTAssertEqual(RoomReflectionProbe.uv(for: SIMD3(0, 0, -1)).x, 0.5, accuracy: 1e-5)
        XCTAssertEqual(RoomReflectionProbe.uv(for: SIMD3(0, 1, 0)).y, 0, accuracy: 1e-5)
    }

    func testFaceProjectionPlacesSolidColours() {
        let size = 8
        let colours: [SIMD3<Float>] = [
            SIMD3(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1), SIMD3(1, 1, 0), SIMD3(0, 1, 1), SIMD3(1, 0, 1)
        ]
        let faces = zip(RoomReflectionProbe.faceBases, colours).map { basis, colour in
            RoomReflectionProbe.Face(forward: basis.forward, up: basis.up, size: size,
                                     linear: Array(repeating: colour, count: size * size))
        }
        let width = 64, height = 32
        let map = RoomReflectionProbe.equirect(faces: faces, width: width, height: height)
        func sample(_ d: SIMD3<Float>) -> SIMD3<Float> {
            let uv = RoomReflectionProbe.uv(for: d)
            let x = min(width - 1, Int(uv.x * Float(width)))
            let y = min(height - 1, Int(uv.y * Float(height)))
            return map[y * width + x]
        }
        XCTAssertEqual(sample(SIMD3(1, 0, 0)), colours[0])
        XCTAssertEqual(sample(SIMD3(-1, 0, 0)), colours[1])
        XCTAssertEqual(sample(SIMD3(0, 1, 0)), colours[2])
        XCTAssertEqual(sample(SIMD3(0, -1, 0)), colours[3])
        XCTAssertEqual(sample(SIMD3(0, 0, 1)), colours[4])
        XCTAssertEqual(sample(SIMD3(0, 0, -1)), colours[5])
    }

    func testFaceProjectionRespectsScreenOrientation() {
        // +X face with a bright top-left quadrant. SceneKit camera space is -Z forward /
        // +X right / +Y up, so world right = cross(forward, up) = cross(+X,+Y) = +Z and left = -Z.
        let size = 16
        var pixels = [SIMD3<Float>](repeating: .zero, count: size * size)
        for y in 0..<(size / 2) { for x in 0..<(size / 2) { pixels[y * size + x] = SIMD3(1, 1, 1) } }
        var faces = RoomReflectionProbe.faceBases.map {
            RoomReflectionProbe.Face(forward: $0.forward, up: $0.up, size: size,
                                     linear: Array(repeating: .zero, count: size * size))
        }
        faces[0] = RoomReflectionProbe.Face(forward: SIMD3(1, 0, 0), up: SIMD3(0, 1, 0), size: size, linear: pixels)
        let width = 128, height = 64
        let map = RoomReflectionProbe.equirect(faces: faces, width: width, height: height)
        func sample(_ d: SIMD3<Float>) -> Float {
            let uv = RoomReflectionProbe.uv(for: simd_normalize(d))
            return map[min(height - 1, Int(uv.y * Float(height))) * width + min(width - 1, Int(uv.x * Float(width)))].x
        }
        XCTAssertEqual(sample(SIMD3(1, 0.4, -0.4)), 1, "up-left of +X should be lit")
        XCTAssertEqual(sample(SIMD3(1, -0.4, -0.4)), 0, "down-left should be dark")
        XCTAssertEqual(sample(SIMD3(1, 0.4, 0.4)), 0, "up-right should be dark")
    }

    // MARK: - SH irradiance

    func testUniformHemisphereIrradiance() {
        let width = 128, height = 64
        let radiance: Float = 0.4
        let map = [SIMD3<Float>](repeating: SIMD3(repeating: radiance), count: width * height)
        let sh = RoomReflectionProbe.irradianceSH(equirect: map, width: width, height: height)
        // Full hemisphere seen by an upward normal: E/π == L.
        let up = RoomReflectionProbe.irradianceOverPi(sh, normal: SIMD3(0, 1, 0))
        XCTAssertEqual(up.x, radiance, accuracy: radiance * 0.05)
        // Sideways normal sees half of the lit hemisphere: E/π == L/2.
        let side = RoomReflectionProbe.irradianceOverPi(sh, normal: SIMD3(1, 0, 0))
        XCTAssertEqual(side.x, radiance / 2, accuracy: radiance * 0.06)
        // Downward normal sees only the (excluded) cloth hemisphere.
        let down = RoomReflectionProbe.irradianceOverPi(sh, normal: SIMD3(0, -1, 0))
        XCTAssertLessThan(down.x, radiance * 0.12)
        // Full sphere control: uniform everywhere ⇒ E/π == L for any normal.
        let full = RoomReflectionProbe.irradianceSH(equirect: map, width: width, height: height, upperHemisphereOnly: false)
        XCTAssertEqual(RoomReflectionProbe.irradianceOverPi(full, normal: simd_normalize(SIMD3(1, -1, 0.5))).y,
                       radiance, accuracy: radiance * 0.02)
    }

    func testHalfEncoding() {
        XCTAssertEqual(RoomReflectionProbe.half(0), 0)
        XCTAssertEqual(RoomReflectionProbe.half(1), 0x3C00)
        XCTAssertEqual(RoomReflectionProbe.half(-2), 0xC000)
        XCTAssertEqual(RoomReflectionProbe.half(0.5), 0x3800)
        XCTAssertEqual(RoomReflectionProbe.half(65504), 0x7BFF)
        XCTAssertEqual(RoomReflectionProbe.half(1e6), 0x7C00)
        // Subnormal: 2^-24 is the smallest half.
        XCTAssertEqual(RoomReflectionProbe.half(Float(pow(2.0, -24))), 0x0001)
    }

    // MARK: - Scene integration

    func testSceneBakesProbeAndBindsBallMaterials() throws {
        try XCTSkipUnless(MTLCreateSystemDefaultDevice() != nil, "Metal device required")
        RoomReflectionProbe.resetCache()
        let s = try scene(style: .walnut)
        let probe = try XCTUnwrap(s.roomReflectionProbe)
        XCTAssertEqual(probe.style, .walnut)
        XCTAssertEqual(probe.texture.width, RoomReflectionProbe.width)
        XCTAssertEqual(probe.texture.mipmapLevelCount, 10)
        // The room has real content: the map is neither black nor flat.
        let up = RoomReflectionProbe.irradianceOverPi(probe.irradianceSH, normal: SIMD3(0, 1, 0))
        XCTAssertGreaterThan(up.x + up.y + up.z, 0.01, "room irradiance should not be black")
        XCTAssertLessThan(up.x + up.y + up.z, 3, "room irradiance should stay within room brightness")
        // Floor under the table is a dark carpet: present, darker than the room above, not cloth-coloured.
        let floor = probe.floorRadiance
        XCTAssertGreaterThan(floor.x + floor.y + floor.z, 0.003, "floor radiance should not be black")
        XCTAssertLessThan(floor.x + floor.y + floor.z, up.x + up.y + up.z, "floor should be darker than the lit room")
        let clothG = ClothColor.green.linearAlbedo
        XCTAssertLessThan(floor.y / max(0.0001, floor.x + floor.y + floor.z), Float(clothG.y) / (clothG.x + clothG.y + clothG.z) * 0.8,
                          "floor must not carry the cloth's green dominance")
        // Every ball material carries the probe binding.
        var bound = 0, shaded = 0
        for node in s.allBallNodes.values {
            node.enumerateHierarchy { n, _ in
                for m in n.geometry?.materials ?? [] where m.shaderModifiers?[.surface]?.contains("roomReflection") == true {
                    shaded += 1
                    if (m.value(forKey: "roomReflection") as? SCNMaterialProperty) === probe.property,
                       m.value(forKey: "roomSH8") != nil, m.value(forKey: "roomFloor") != nil { bound += 1 }
                }
            }
        }
        XCTAssertGreaterThan(shaded, 0)
        XCTAssertEqual(bound, shaded)
        // Bake left visibility as it was.
        XCTAssertFalse(s.rootNode.childNode(withName: "reference_room", recursively: false)!.isHidden)
        XCTAssertNil(s.rootNode.childNode(withName: "roomReflectionProbeCamera", recursively: false))
        // Switching style swaps the binding on the same balls.
        s.installReferenceRoom(style: .eastern)
        let second = try XCTUnwrap(s.roomReflectionProbe)
        XCTAssertEqual(second.style, .eastern)
        XCTAssertFalse(second === probe)
        for node in s.allBallNodes.values {
            node.enumerateHierarchy { n, _ in
                for m in n.geometry?.materials ?? [] where m.shaderModifiers?[.surface]?.contains("roomReflection") == true {
                    XCTAssertTrue((m.value(forKey: "roomReflection") as? SCNMaterialProperty) === second.property)
                }
            }
        }
    }

    // MARK: - Evidence renders

    func testBallReflectionEvidence() throws {
        try XCTSkipUnless(shotDirectory != nil, "Explicit evidence run required")
        for style in RoomStyle.allCases {
            let s = try scene(style: style)
            try capture(s, name: "\(style.rawValue)-aiming")
            // Close-up on the two balls; camera placed directly so the rig cannot pull back.
            let y = s.surfaceY + AngleSceneCalculator.ballRadius
            let closeup = SCNNode()
            closeup.camera = s.cameraNode.camera?.copy() as? SCNCamera
            closeup.camera?.fieldOfView = 40
            closeup.position = SCNVector3(0.20, y + 0.07, 0.36)
            closeup.look(at: SCNVector3(0.35, y - 0.01, 0.12))
            s.rootNode.addChildNode(closeup)
            try capture(s, name: "\(style.rawValue)-closeup", pointOfView: closeup)
            closeup.position = SCNVector3(-0.60, y + 0.07, 0.24)
            closeup.look(at: SCNVector3(-0.45, y - 0.01, 0))
            try capture(s, name: "\(style.rawValue)-cueball", pointOfView: closeup)
            // Ball resting below the table plane at return-rail height (DR-303): the
            // cloth bounce / cloth reflection must be gone, replaced by the floor.
            if let ball = s.allBallNodes["_13"] {
                let railY = s.surfaceY - 0.25
                ball.position = SCNVector3(1.45, railY, 0.55)
                closeup.position = SCNVector3(1.30, railY + 0.06, 0.80)
                closeup.look(at: SCNVector3(1.45, railY, 0.55))
                try capture(s, name: "\(style.rawValue)-rail-ball", pointOfView: closeup)
            }
            closeup.removeFromParentNode()
        }
    }
}

extension RoomReflectionProbeTests {
    private func readHalfTexture(_ texture: MTLTexture, mip: Int = 0) -> [Float] {
        let w = max(1, texture.width >> mip), h = max(1, texture.height >> mip)
        let channels = texture.pixelFormat == .rg16Float ? 2 : 4
        // Explicit sourceLevel readback: Simulator getBytes currently returns the
        // base-level rectangle for nonzero mips on this runtime.
        let rowBytes = ((w * channels * 2 + 255) / 256) * 256
        let buffer = texture.device.makeBuffer(length: rowBytes * h, options: .storageModeShared)!
        let command = texture.device.makeCommandQueue()!.makeCommandBuffer()!
        let blit = command.makeBlitCommandEncoder()!
        blit.copy(from: texture, sourceSlice: 0, sourceLevel: mip, sourceOrigin: MTLOrigin(x: 0,y: 0,z: 0),
                  sourceSize: MTLSize(width: w,height: h,depth: 1), to: buffer, destinationOffset: 0,
                  destinationBytesPerRow: rowBytes, destinationBytesPerImage: rowBytes*h)
        blit.endEncoding(); command.commit(); command.waitUntilCompleted()
        XCTAssertEqual(command.status, .completed)
        let values = buffer.contents().bindMemory(to: UInt16.self, capacity: rowBytes*h/2)
        return (0..<h).flatMap { y in (0..<(w*channels)).map { x in Float(Float16(bitPattern:values[y*rowBytes/2+x])) } }

    }

    func testPrefilterPreservesLinearHDREnergyAndReusesResources() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let colour = SIMD3<Float>(4, 0.5, 0.125)
        let probe = try XCTUnwrap(RoomReflectionProbe(linear: Array(repeating: colour, count: 64*32),
            width: 64, height: 32, sh: Array(repeating: .zero, count: 9), floorRadiance: .zero, style: nil, device: device))
        let filtered = try XCTUnwrap(probe.prefiltered())
        XCTAssertTrue(filtered === probe.prefiltered(), "Repeated bindings must not regenerate resources")
        for mip in 0..<filtered.environment.mipmapLevelCount {
            let pixels = readHalfTexture(filtered.environment, mip: mip)
            for i in stride(from: 0, to: pixels.count, by: 4) {
                for c in 0..<3 { XCTAssertEqual(pixels[i+c], colour[c], accuracy: 0.005, "mip \(mip)") }
            }
        }
        let response = readHalfTexture(filtered.response)
        XCTAssertTrue(response.allSatisfy { $0.isFinite && $0 >= 0 && $0 <= 1.02 })
        // At smooth normal incidence the split sum must reproduce dielectric F0.
        let lastX = (127*2)
        XCTAssertEqual(0.04*response[lastX]+response[lastX+1], 0.04, accuracy: 0.002)
        let other = try PrefilteredReflection(source: probe.texture)
        XCTAssertTrue(filtered.response === other.response, "LUT is device shared, not per material/probe")
        XCTAssertGreaterThan(filtered.texelBytes, 0)
        // Simulator can report allocatedSize=0; keep hardware accounting separate.
        XCTAssertGreaterThanOrEqual(filtered.allocatedBytes, 0)
    }

    func testPrefilterRoomStyleCacheAndRelease() throws {
        RoomReflectionProbe.resetCache()
        let s = try scene(style: .tournament)
        var resources: [RoomStyle: PrefilteredReflection] = [:]
        for _ in 0..<3 {
            for style in RoomStyle.allCases {
                s.installReferenceRoom(style: style)
                let resource = try XCTUnwrap(s.roomReflectionProbe?.prefiltered())
                if let previous = resources[style] { XCTAssertTrue(previous === resource) }
                resources[style] = resource
            }
        }
        XCTAssertEqual(resources.count, RoomStyle.allCases.count)
        weak var released: PrefilteredReflection?
        autoreleasepool {
            let texture = s.roomReflectionProbe!.texture
            do { let temporary = try PrefilteredReflection(source: texture); released = temporary }
            catch { XCTFail("\(error)") }
        }
        XCTAssertNil(released, "Uncached resources must release; shared LUT alone can remain")
    }

    func testPrefilterDirectionSeamAndRoughness() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let w=128, h=64
        var map=[SIMD3<Float>](repeating: .zero,count:w*h)
        for y in 0..<h { for x in 0..<w {
            let d=RoomReflectionProbe.direction(u:(Float(x)+0.5)/Float(w),v:(Float(y)+0.5)/Float(h))
            // Bright +Z lobe crosses the horizontal texture seam.
            map[y*w+x]=SIMD3(repeating:pow(max(0,d.z),16)*4)
        } }
        let probe=try XCTUnwrap(RoomReflectionProbe(linear:map,width:w,height:h,
            sh:Array(repeating:.zero,count:9),floorRadiance:.zero,style:nil,device:device))
        let filtered=try XCTUnwrap(probe.prefiltered())
        let sharp=readHalfTexture(filtered.environment)
        XCTAssertGreaterThan(sharp[(h/2*w)*4],3.8)
        XCTAssertLessThan(sharp[(h/2*w+w/2)*4],0.01)
        for mip in 0..<filtered.environment.mipmapLevelCount {
            let pixels=readHalfTexture(filtered.environment,mip:mip), mw=max(1,w>>mip), mh=max(1,h>>mip)
            XCTAssertTrue(pixels.allSatisfy(\.isFinite))
            #if targetEnvironment(simulator)
            let dump = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("build/daily-specialized-20260921/mip-\(mip).json")
            try JSONSerialization.data(withJSONObject: ["width":mw,"height":mh,"pixels":pixels]).write(to:dump)
            #endif
            for y in 0..<mh {
                XCTAssertEqual(pixels[(y*mw)*4],pixels[(y*mw+mw-1)*4],accuracy:0.12,"seam mip \(mip)")
            }
        }
        let broad=readHalfTexture(filtered.environment,mip:4)
        XCTAssertLessThan(broad.enumerated().filter{$0.offset%4==0}.map(\.element).max()!,3.0)
    }
}

extension RoomReflectionProbeTests {
    func testAnalyticSphereShadowMetalMatchesDoublePrecisionOracle() throws {
        #if targetEnvironment(simulator)
        let file=URL(fileURLWithPath:#filePath).deletingLastPathComponent().appendingPathComponent("Fixtures/AnalyticSphereShadow.json")
        struct Case:Decodable {let point:[Float];let center:[Float];let panel:Int;let expected:Float;let oracle:Float}
        let cases=try JSONDecoder().decode([Case].self,from:Data(contentsOf:file))
        let device=try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let shader="""
        #include <metal_stdlib>
        using namespace metal;
        \(MobileReferenceLighting.analyticPanelDiffuse)
        \(MobileReferenceLighting.analyticShadowFunctions)
        kernel void verifyShadow(const device float4 *inputs [[buffer(0)]],device float *output [[buffer(1)]],uint i [[thread_position_in_grid]]) {
            float3 p=inputs[i*2].xyz;int panel=int(inputs[i*2].w);
            output[i]=v2SphereBlocked(p,float3(0,1,0),inputs[i*2+1],panel,v62RectIrradiance(p,float3(0,1,0),panel));
        }
        """
        let library=try device.makeLibrary(source:shader,options:nil)
        let pipeline=try device.makeComputePipelineState(function:XCTUnwrap(library.makeFunction(name:"verifyShadow")))
        let values=cases.flatMap { c in [SIMD4<Float>(c.point[0],c.point[1],c.point[2],Float(c.panel)),SIMD4<Float>(c.center[0],c.center[2],c.center[1]-0.8,0.85)] }
        let input=try XCTUnwrap(device.makeBuffer(bytes:values,length:values.count*16,options:.storageModeShared))
        let output=try XCTUnwrap(device.makeBuffer(length:cases.count*4,options:.storageModeShared))
        let command=try XCTUnwrap(device.makeCommandQueue()?.makeCommandBuffer()),encoder=try XCTUnwrap(command.makeComputeCommandEncoder())
        encoder.setComputePipelineState(pipeline);encoder.setBuffer(input,offset:0,index:0);encoder.setBuffer(output,offset:0,index:1)
        encoder.dispatchThreads(MTLSize(width:cases.count,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:1,height:1,depth:1))
        encoder.endEncoding();command.commit();command.waitUntilCompleted()
        XCTAssertEqual(command.status,.completed)
        let actual=output.contents().bindMemory(to:Float.self,capacity:cases.count)
        for (i,c) in cases.enumerated() {
            XCTAssertTrue(actual[i].isFinite && actual[i]>=0 && actual[i]<=1)
            XCTAssertEqual(actual[i],c.expected,accuracy:0.001,"Case \(i) point \(c.point), center \(c.center), reference \(c.oracle)")
        }
        #else
        throw XCTSkip("Offline oracle fixture is a host-side numeric validation")
        #endif
    }
}

import CryptoKit

/// Wave10: exact equirect reuse plus current same-faces map/SH/half texture consumption.
@MainActor
final class RoomReflectionProjectionReuseTests: XCTestCase {
    private typealias Face = RoomReflectionProbe.Face
    private let oracleSourceSHA = "a5ecd4e133da185c2e2f45111d796ef304401ba7915cdc2899da5d6eddf1bcb4"

    // Frozen original arithmetic and loops; local names and literal default dimensions adapted.
    // Face.right is unchanged production value geometry, outside the candidate scope.
    private static func frozenDirection(u: Float, v: Float) -> SIMD3<Float> {
        let phi = (u - 0.5) * 2 * .pi
        let theta = v * .pi
        let st = sin(theta)
        return SIMD3<Float>(st * sin(phi), cos(theta), -st * cos(phi))
    }

    private static func frozenEquirect(faces: [Face], width: Int = 512, height: Int = 256) -> [SIMD3<Float>] {
        precondition(faces.count == 6)
        let rights = faces.map(\.right)
        var out = [SIMD3<Float>](repeating: .zero, count: width * height)
        out.withUnsafeMutableBufferPointer { out in
            for y in 0..<height {
                let v = (Float(y) + 0.5) / Float(height)
                for x in 0..<width {
                    let u = (Float(x) + 0.5) / Float(width)
                    let d = frozenDirection(u: u, v: v)
                    var best = 0
                    var bestDepth: Float = -1
                    for i in 0..<6 {
                        let depth = simd_dot(d, faces[i].forward)
                        if depth > bestDepth { bestDepth = depth; best = i }
                    }
                    let face = faces[best]
                    let sx = simd_dot(d, rights[best]) / bestDepth
                    let sy = simd_dot(d, face.up) / bestDepth
                    let px = min(face.size - 1, max(0, Int((sx + 1) * 0.5 * Float(face.size))))
                    let py = min(face.size - 1, max(0, Int((1 - sy) * 0.5 * Float(face.size))))
                    out[y * width + x] = face.linear[py * face.size + px]
                }
            }
        }
        return out
    }

    func testEquirectExactColumnRowReuseAgainstFrozenCurrentOracle() throws {
        let size = RoomReflectionProbe.faceSize
        XCTAssertEqual(size, 128)
        let faces: [Face] = RoomReflectionProbe.faceBases.enumerated().map { face, basis in
            let pixels = (0..<(size * size)).map { index -> SIMD3<Float> in
                let address = face * size * size + index
                // Exact dyadic values; every source address has a distinct RGB identity.
                return SIMD3(Float(address + 1) / 131072,
                             Float((address * 17) % 131071 + 1) / 131072, Float(face + 1) / 8)
            }
            return Face(forward: basis.forward, up: basis.up, size: size, linear: pixels)
        }
        var rows = [[String:Any]]()
        for (width, height) in [(512,256), (1,1), (17,9), (0,9), (17,0)] {
            let expected = Self.frozenEquirect(faces: faces, width: width, height: height)
            let actual = RoomReflectionProbe.equirect(faces: faces, width: width, height: height)
            var row = compareFloatBits(actual, expected, label: "address-map-\(width)x\(height)")
            row["width"] = width; row["height"] = height
            row["inputFaces"] = faceMetadata(faces)
            rows.append(row)
            if width == 512 && height == 256 {
                XCTAssertEqual(Set(actual.map { $0.z.bitPattern }).count, 6, "All six distinct face domains must be sampled")
                XCTAssertGreaterThan(Set(actual.map { $0.x.bitPattern }).count, 6, "A solid-face result cannot prove pixel addresses")
            }
        }
        let special: [Face] = RoomReflectionProbe.faceBases.enumerated().map { index, basis in
            Face(forward: basis.forward, up: basis.up, size: 1,
                 linear: [SIMD3(Float(bitPattern: 0x80000000), Float(bitPattern: 0x7fc00042 + UInt32(index)), Float(index))])
        }
        let actual = RoomReflectionProbe.equirect(faces: special, width: 17, height: 9)
        let expected = Self.frozenEquirect(faces: special, width: 17, height: 9)
        XCTAssertTrue(actual.allSatisfy { $0.x.bitPattern == 0x80000000 && $0.y.isNaN })
        rows.append(compareFloatBits(actual, expected, label: "copy-negative-zero-and-NaN-payload"))
        try attachJSON(["oracleSourceSHA256":oracleSourceSHA,"candidateEntry":"RoomReflectionProbe.equirect",
                        "scope":"all output Float bits; no timing/GPU/FPS assertion","rows":rows], name: "wave10-core-projection-exactness")
    }

    func testRealPreparedBakeFacesPreserveMapSHAndHalfTextureBits() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering(asynchronousReflection: false)
        scene.setupScene(recipe: .liveReference, roomStyle: .tournament)
        XCTAssertEqual(scene.renderingProfile, .reflection)
        let input = try XCTUnwrap(RoomReflectionProbe.prepareBake(scene: scene, style: .tournament))
        XCTAssertNotNil(input.scene.rootNode.childNode(withName: "reference_room", recursively: false))
        XCTAssertNotNil(input.table)
        XCTAssertEqual(input.centre.y, scene.surfaceY + AngleSceneCalculator.ballRadius)
        let capture = try captureCompletedFaces(input, device: device)
        let faces = capture.faces
        XCTAssertEqual(faces.count, 6)
        XCTAssertTrue(faces.allSatisfy { $0.size == 128 && $0.linear.count == 128 * 128 })
        let allPixels = faces.flatMap(\.linear)
        XCTAssertTrue(allPixels.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })
        XCTAssertTrue(allPixels.contains { $0.x != 0 || $0.y != 0 || $0.z != 0 }, "The actual room capture cannot be empty")
        XCTAssertGreaterThan(Set(allPixels.map { $0.x.bitPattern }).count, 1, "Actual faces must contain distinguishable radiance")
        XCTAssertEqual(capture.floorPixels.count, 128 * 128)
        XCTAssertTrue(capture.floorPixels.allSatisfy { $0.x.isFinite && $0.y.isFinite && $0.z.isFinite })

        let original = Self.frozenEquirect(faces: faces)
        let candidate = RoomReflectionProbe.equirect(faces: faces)
        let mapReport = compareFloatBits(candidate, original, label: "real-faces-final-map")
        let originalSH = RoomReflectionProbe.irradianceSH(equirect: original)
        let candidateSH = RoomReflectionProbe.irradianceSH(equirect: candidate)
        XCTAssertEqual(originalSH.count, 9); XCTAssertEqual(candidateSH.count, 9)
        let shReport = compareFloatBits(candidateSH, originalSH, label: "real-faces-SH9")
        // Exactly the original floor reduction, computed once from the same completed downward face.
        let floor = capture.floorPixels.reduce(SIMD3<Float>.zero, +) / Float(capture.floorPixels.count)
        let before = try XCTUnwrap(RoomReflectionProbe(linear: original, sh: originalSH, floorRadiance: floor, style: input.style, device: device))
        let after = try XCTUnwrap(RoomReflectionProbe(linear: candidate, sh: candidateSH, floorRadiance: floor, style: input.style, device: device))
        XCTAssertEqual(before.style, input.style); XCTAssertEqual(after.style, input.style)
        _ = compareFloatBits([before.floorRadiance], [floor], label: "original-floor")
        _ = compareFloatBits([after.floorRadiance], [floor], label: "candidate-floor")
        _ = compareFloatBits(after.irradianceSH, before.irradianceSH, label: "stored-SH9")
        for probe in [before, after] {
            XCTAssertEqual(probe.texture.pixelFormat, .rgba16Float)
            XCTAssertEqual(probe.texture.width, 512); XCTAssertEqual(probe.texture.height, 256)
            XCTAssertEqual(probe.texture.mipmapLevelCount, 10)
            let propertyTexture = try XCTUnwrap(probe.property.contents as? MTLTexture)
            XCTAssertTrue(propertyTexture === probe.texture)
            XCTAssertTrue(probe.texture.device === device)
        }
        XCTAssertEqual(before.texture.mipmapLevelCount, after.texture.mipmapLevelCount)
        var mipReports = [[String:Any]]()
        for mip in 0..<before.texture.mipmapLevelCount {
            let a = try readHalfBits(before.texture, mip: mip)
            let b = try readHalfBits(after.texture, mip: mip)
            var row = compareHalfBits(b, a, label: "real-half-mip-\(mip)")
            row["mip"] = mip
            row["width"] = max(1, before.texture.width >> mip)
            row["height"] = max(1, before.texture.height >> mip)
            if mip == 0 {
                let expected = original.flatMap { [RoomReflectionProbe.half($0.x), RoomReflectionProbe.half($0.y), RoomReflectionProbe.half($0.z), RoomReflectionProbe.half(1)] }
                row["originalUploadVersusCPU"] = compareHalfBits(a, expected, label: "original-upload-versus-CPU")
                row["candidateUploadVersusCPU"] = compareHalfBits(b, expected, label: "candidate-upload-versus-CPU")
            }
            mipReports.append(row)
        }
        try attachJSON(["oracleSourceSHA256":oracleSourceSHA,"candidateEntry":"RoomReflectionProbe.equirect",
            "device":device.name,"registryID":device.registryID,"os":ProcessInfo.processInfo.operatingSystemVersionString,
            "style":input.style.rawValue,"profile":String(describing:scene.renderingProfile),
            "captureCentre":[input.centre.x,input.centre.y,input.centre.z],"faceSize":128,"mapWidth":512,"mapHeight":256,
            "capturePasses":1,"faces":faceMetadata(faces),"floorInputSHA256":hash(floatWords(capture.floorPixels)),
            "map":mapReport,"SH9":shReport,"halfMips":mipReports,
            "boundary":"Real prepareBake input; one frozen capture implementation; same completed faces through actual equirect/SH/texture constructor. Not a private-bake hook, cache/async test, prefilter rerun or performance measurement."], name: "wave10-real-bake-consumer-exactness")
    }

    private struct CompletedCapture {
        let faces: [Face]
        let floorPixels: [SIMD3<Float>]
    }

    /// Frozen camera/render ordering from original bake(input:), without projecting its private faces.
    /// Production prepareBake supplies the real isolated inputs; no runtime production switches/hooks.
    private func captureCompletedFaces(_ input: RoomReflectionProbe.BakeInput, device: MTLDevice) throws -> CompletedCapture {
        let (bakeScene, tableCopy, centre) = (input.scene, input.table, input.centre)
        let camera = SCNCamera()
        camera.fieldOfView = 90
        camera.projectionDirection = .vertical
        camera.zNear = 0.01; camera.zFar = 50
        camera.wantsHDR = false; camera.wantsExposureAdaptation = false
        let cameraNode = SCNNode()
        cameraNode.name = "roomReflectionProbeCamera"
        cameraNode.camera = camera; cameraNode.position = centre
        bakeScene.rootNode.addChildNode(cameraNode)
        defer { cameraNode.removeFromParentNode() }
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = bakeScene; renderer.pointOfView = cameraNode
        renderer.autoenablesDefaultLighting = false
        let size = CGSize(width: RoomReflectionProbe.faceSize, height: RoomReflectionProbe.faceSize)
        var faces = [Face]()
        for (index, basis) in RoomReflectionProbe.faceBases.enumerated() {
            let target = SCNVector3(centre.x + basis.forward.x, centre.y + basis.forward.y, centre.z + basis.forward.z)
            cameraNode.look(at: target, up: SCNVector3(basis.up.x, basis.up.y, basis.up.z), localFront: SCNVector3(0, 0, -1))
            let shot = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
            let linear = try XCTUnwrap(RoomReflectionProbe.linearPixels(of: shot, size: RoomReflectionProbe.faceSize))
            faces.append(Face(forward: basis.forward, up: basis.up, size: RoomReflectionProbe.faceSize, linear: linear))
            attachImage(shot, name: "wave10-actual-input-face-\(index)")
        }
        let wasHidden = tableCopy?.isHidden
        tableCopy?.isHidden = true
        defer { if let wasHidden { tableCopy?.isHidden = wasHidden } }
        cameraNode.look(at: SCNVector3(centre.x, centre.y - 1, centre.z), up: SCNVector3(0, 0, 1), localFront: SCNVector3(0, 0, -1))
        let floorShot = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
        let floorPixels = try XCTUnwrap(RoomReflectionProbe.linearPixels(of: floorShot, size: RoomReflectionProbe.faceSize))
        attachImage(floorShot, name: "wave10-actual-input-floor")
        return CompletedCapture(faces: faces, floorPixels: floorPixels)
    }

    /// Preserve original half bits. Explicit sourceLevel avoids the known nonzero-mip getBytes issue.
    private func readHalfBits(_ texture: MTLTexture, mip: Int) throws -> [UInt16] {
        XCTAssertEqual(texture.pixelFormat, .rgba16Float)
        let width = max(1, texture.width >> mip), height = max(1, texture.height >> mip)
        let rowBytes = ((width * 8 + 255) / 256) * 256
        let buffer = try XCTUnwrap(texture.device.makeBuffer(length: rowBytes * height, options: .storageModeShared))
        let queue = try XCTUnwrap(texture.device.makeCommandQueue())
        let command = try XCTUnwrap(queue.makeCommandBuffer())
        let blit = try XCTUnwrap(command.makeBlitCommandEncoder())
        blit.copy(from: texture, sourceSlice: 0, sourceLevel: mip, sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                  sourceSize: MTLSize(width: width, height: height, depth: 1), to: buffer, destinationOffset: 0,
                  destinationBytesPerRow: rowBytes, destinationBytesPerImage: rowBytes * height)
        blit.endEncoding(); command.commit(); command.waitUntilCompleted()
        XCTAssertEqual(command.status, .completed)
        XCTAssertNil(command.error)
        guard command.status == .completed && command.error == nil else { throw ReadbackFailure.failedCommand }
        let words = buffer.contents().bindMemory(to: UInt16.self, capacity: rowBytes * height / 2)
        let result = (0..<height).flatMap { y in (0..<(width * 4)).map { x in words[y * rowBytes / 2 + x] } }
        XCTAssertEqual(result.count, width * height * 4)
        return result
    }
    private enum ReadbackFailure: Error { case failedCommand }

    private func floatWords(_ values: [SIMD3<Float>]) -> [UInt32] {
        values.flatMap { [$0.x.bitPattern, $0.y.bitPattern, $0.z.bitPattern] }
    }
    private func hash<T: FixedWidthInteger>(_ words: [T]) -> String {
        let littleEndian = words.map(\.littleEndian)
        let data = littleEndian.withUnsafeBytes { Data($0) }
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
    private func compareFloatBits(_ actual: [SIMD3<Float>], _ expected: [SIMD3<Float>], label: String) -> [String:Any] {
        let a = floatWords(actual), b = floatWords(expected)
        XCTAssertEqual(a.count, b.count, label)
        var mismatches = 0, first = [[String:Any]]()
        for (index, pair) in zip(a, b).enumerated() where pair.0 != pair.1 {
            mismatches += 1
            if first.count < 4 { first.append(["component":index,"actual":pair.0,"expected":pair.1]) }
        }
        XCTAssertEqual(mismatches, 0, "\(label); first differences=\(first)")
        return ["label":label,"actualComponents":a.count,"expectedComponents":b.count,"differentComponents":mismatches,
                "actualSHA256":hash(a),"expectedSHA256":hash(b),"firstDifferences":first]
    }
    private func compareHalfBits(_ actual: [UInt16], _ expected: [UInt16], label: String) -> [String:Any] {
        XCTAssertEqual(actual.count, expected.count, label)
        var mismatches = 0, first = [[String:Any]]()
        for (index, pair) in zip(actual, expected).enumerated() where pair.0 != pair.1 {
            mismatches += 1
            if first.count < 4 { first.append(["component":index,"actual":pair.0,"expected":pair.1]) }
        }
        XCTAssertEqual(mismatches, 0, "\(label); first differences=\(first)")
        return ["label":label,"actualComponents":actual.count,"expectedComponents":expected.count,"differentComponents":mismatches,
                "actualSHA256":hash(actual),"expectedSHA256":hash(expected),"firstDifferences":first]
    }
    private func faceMetadata(_ faces: [Face]) -> [[String:Any]] {
        faces.enumerated().map { index, face in
            ["index":index,"size":face.size,"pixels":face.linear.count,"inputSHA256":hash(floatWords(face.linear)),
             "forward":[face.forward.x,face.forward.y,face.forward.z],"up":[face.up.x,face.up.y,face.up.z]]
        }
    }
    private func attachImage(_ image: UIImage, name: String) {
        let item = XCTAttachment(image: image); item.name = name; item.lifetime = .keepAlways; add(item)
    }
    private func attachJSON(_ value: [String:Any], name: String) throws {
        let item = XCTAttachment(data: try JSONSerialization.data(withJSONObject: value, options: [.prettyPrinted,.sortedKeys]), uniformTypeIdentifier: "public.json")
        item.name = name; item.lifetime = .keepAlways; add(item)
    }
}

// W21: remove identical SceneKit shader submissions; legacy install is frozen from SHA 43738f06e9a1a11c808dd465603356fe38cfbeb375afeb48def857e8acf1ea83.
private final class W21ReflectionCountingMaterial: SCNMaterial {
    var shaderWrites = 0
    var bindingWrites: [String] = []
    override var shaderModifiers: [SCNShaderModifierEntryPoint: String]? {
        get { super.shaderModifiers }
        set { shaderWrites += 1; super.shaderModifiers = newValue }
    }
    override func setValue(_ value: Any?, forKey key: String) {
        bindingWrites.append(key); super.setValue(value, forKey: key)
    }
    func resetWrites() { shaderWrites = 0; bindingWrites = [] }
}

@MainActor
final class RoomReflectionInstallWave21Tests: XCTestCase {
    private func legacyInstall(_ probe: RoomReflectionProbe, on material: SCNMaterial, usesPrefilteredReflection: Bool? = nil) {
        let property = probe.property, floorRadiance = probe.floorRadiance, irradianceSH = probe.irradianceSH
        func prefiltered() -> PrefilteredReflection? { probe.prefiltered() }
        if let source = material.shaderModifiers?[.surface],
           (usesPrefilteredReflection ?? MobileReferenceLighting.specializedProfile.usesReflection) || source.contains("// v2SplitSum") {
            if let filtered = prefiltered() {
                material.shaderModifiers?[.surface] = MobileReferenceLighting.filteredBallShader(source)
                filtered.install(on: material)
            } else {
                material.shaderModifiers?[.surface] = MobileReferenceLighting.referenceBallShader(source)
            }
        }
        material.setValue(property, forKey: "roomReflection")
        material.setValue(NSValue(scnVector3: SCNVector3(floorRadiance.x, floorRadiance.y, floorRadiance.z)), forKey: "roomFloor")
        for (i, c) in irradianceSH.enumerated() {
            material.setValue(NSValue(scnVector3: SCNVector3(c.x, c.y, c.z)), forKey: "roomSH\(i)")
        }
    }


    private func probe(_ colour: SIMD3<Float>, device: MTLDevice) throws -> RoomReflectionProbe {
        let sh = (0..<9).map { colour * (Float($0 + 1) / 20) }
        return try XCTUnwrap(RoomReflectionProbe(linear: Array(repeating: colour, count: 16 * 8), width: 16, height: 8,
            sh: sh, floorRadiance: colour / 10, style: nil, device: device))
    }
    private func material(probe: RoomReflectionProbe) -> W21ReflectionCountingMaterial {
        let material = W21ReflectionCountingMaterial()
        material.diffuse.contents = UIColor.white
        let ball = SCNNode(geometry: SCNSphere(radius: CGFloat(BallPhysics.radius)))
        ball.geometry?.materials = [material]
        MobileReferenceLighting.applyBall(to: ball, exposureOffset: 0, probe: probe, profile: .reference)
        material.resetWrites()
        return material
    }
    private func assertBindings(_ old: W21ReflectionCountingMaterial, _ new: W21ReflectionCountingMaterial,
                                probe: RoomReflectionProbe, filtered: Bool = true) throws {
        XCTAssertEqual(old.shaderModifiers, new.shaderModifiers, "All shader entries must remain identical")
        XCTAssertEqual(old.bindingWrites, new.bindingWrites, "Do not skip or reorder any binding")
        let cloth = ClothColor.green.linearAlbedo
        for m in [old, new] {
            let value = try XCTUnwrap(m.value(forKey: "selectedClothAlbedo") as? NSValue).scnVector3Value
            XCTAssertEqual([value.x.bitPattern, value.y.bitPattern, value.z.bitPattern], [cloth.x.bitPattern, cloth.y.bitPattern, cloth.z.bitPattern])
        }
        var properties = ["roomReflection": probe.property]
        if filtered {
            let f = try XCTUnwrap(probe.prefiltered())
            properties["filteredRoom"] = f.environmentProperty; properties["reflectionResponse"] = f.responseProperty
        }
        for (key, expected) in properties {
            XCTAssertTrue((old.value(forKey: key) as? SCNMaterialProperty) === expected)
            XCTAssertTrue((new.value(forKey: key) as? SCNMaterialProperty) === expected)
            XCTAssertTrue(((old.value(forKey: key) as? SCNMaterialProperty)?.contents as AnyObject?) === (expected.contents as AnyObject?))
            XCTAssertTrue(((new.value(forKey: key) as? SCNMaterialProperty)?.contents as AnyObject?) === (expected.contents as AnyObject?))
        }
        for (key, value) in [("roomFloor", probe.floorRadiance)] + probe.irradianceSH.enumerated().map({ ("roomSH\($0.offset)", $0.element) }) {
            let expected = [value.x.bitPattern, value.y.bitPattern, value.z.bitPattern]
            for m in [old, new] {
                let actual = try XCTUnwrap(m.value(forKey: key) as? NSValue).scnVector3Value
                XCTAssertEqual([actual.x.bitPattern, actual.y.bitPattern, actual.z.bitPattern], expected, key)
            }
        }
    }
    private func attach(_ value: [String: Any], name: String) throws {
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: value, options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testInstallPreservesBindingsAndSkipsOnlyIdenticalShaderWrites() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let a = try probe(SIMD3(0.15, 0.25, 0.7), device: device), b = try probe(SIMD3(3, 0.03, 0.01), device: device)
        _ = try XCTUnwrap(a.prefiltered()); _ = try XCTUnwrap(b.prefiltered())
        let old = material(probe: a), new = material(probe: a)
        var allEntries = try XCTUnwrap(old.shaderModifiers)
        allEntries[.geometry] = "#pragma body\n_geometry.position.xyz += float3(0.0);"
        allEntries[.lightingModel] = "#pragma body\n"
        allEntries[.fragment] = "#pragma body\n_output.color += float4(0.0);"
        old.shaderModifiers = allEntries; new.shaderModifiers = allEntries
        var steps: [[String: Any]] = []
        for (label, next, expected) in [("initial", a, 1), ("repeat", a, 0), ("changed-probe", b, 0)] {
            old.resetWrites(); new.resetWrites()
            legacyInstall(next, on: old, usesPrefilteredReflection: true)
            next.install(on: new, usesPrefilteredReflection: true)
            XCTAssertEqual(old.shaderWrites, 1); XCTAssertEqual(new.shaderWrites, expected)
            try assertBindings(old, new, probe: next)
            XCTAssertEqual(new.bindingWrites.count, 13)
            steps.append(["step": label, "legacyShaderWrites": old.shaderWrites, "candidateShaderWrites": new.shaderWrites,
                          "bindingWrites": new.bindingWrites])
        }
        // Real source replacement must still reinstall the filtered shader, even on an existing material.
        old.shaderModifiers = allEntries; new.shaderModifiers = allEntries
        old.resetWrites(); new.resetWrites()
        legacyInstall(b, on: old, usesPrefilteredReflection: true); b.install(on: new, usesPrefilteredReflection: true)
        XCTAssertEqual(old.shaderWrites, 1); XCTAssertEqual(new.shaderWrites, 1)
        try assertBindings(old, new, probe: b)
        for source in [nil, "#pragma body\n_surface.diffuse = float4(1.0);"] as [String?] {
            old.shaderModifiers = source.map { [.surface: $0] }; new.shaderModifiers = old.shaderModifiers
            old.resetWrites(); new.resetWrites()
            legacyInstall(a, on: old, usesPrefilteredReflection: true); a.install(on: new, usesPrefilteredReflection: true)
            XCTAssertEqual(old.shaderWrites, source == nil ? 0 : 1); XCTAssertEqual(new.shaderWrites, 0)
            try assertBindings(old, new, probe: a, filtered: source != nil)
        }
        old.shaderModifiers = allEntries; new.shaderModifiers = allEntries
        old.resetWrites(); new.resetWrites()
        legacyInstall(a, on: old, usesPrefilteredReflection: false); a.install(on: new, usesPrefilteredReflection: false)
        XCTAssertEqual(old.shaderWrites, 0); XCTAssertEqual(new.shaderWrites, 0)
        try assertBindings(old, new, probe: a, filtered: false)

        // Fixed warm material-binding scope; preparation and first conversion are outside this timer.
        let oldBatch = (0..<16).map { _ in material(probe: a) }, newBatch = (0..<16).map { _ in material(probe: a) }
        for m in oldBatch { legacyInstall(a, on: m, usesPrefilteredReflection: true) }
        for m in newBatch { a.install(on: m, usesPrefilteredReflection: true) }
        var raw: [[String: Any]] = []
        defer { do { try attach(["steps": steps, "rawPairs": raw, "materialsPerArm": 16, "pairs": 10,
            "device": device.name, "registryID": String(device.registryID), "supports32BitFloatFiltering": device.supports32BitFloatFiltering,
            "scope": "Prepared 16x8 probes and already-filtered real materials; full warm install with string transformation/comparison and all binding costs. No GPU render in timed arms, no speed threshold, no FPS conclusion.",
            "oracleSHA256": "43738f06e9a1a11c808dd465603356fe38cfbeb375afeb48def857e8acf1ea83"], name: "wave21-reflection-install") } catch { XCTFail("Attachment: \(error)") } }
        for pair in 0..<10 {
            let next = pair.isMultiple(of: 2) ? b : a
            oldBatch.forEach { $0.resetWrites() }; newBatch.forEach { $0.resetWrites() }
            var oldTime = 0.0, newTime = 0.0
            for candidate in pair.isMultiple(of: 2) ? [false, true] : [true, false] {
                let start = CACurrentMediaTime()
                if candidate { for m in newBatch { next.install(on: m, usesPrefilteredReflection: true) } }
                else { for m in oldBatch { legacyInstall(next, on: m, usesPrefilteredReflection: true) } }
                let elapsed = CACurrentMediaTime() - start
                if candidate { newTime = elapsed } else { oldTime = elapsed }
            }
            let oldWrites = oldBatch.reduce(0) { $0 + $1.shaderWrites }, newWrites = newBatch.reduce(0) { $0 + $1.shaderWrites }
            raw.append(["pair": pair, "order": pair.isMultiple(of: 2) ? "old-new" : "new-old", "legacySeconds": oldTime,
                        "candidateSeconds": newTime, "legacyShaderWrites": oldWrites, "candidateShaderWrites": newWrites])
            XCTAssertEqual(oldWrites, 16); XCTAssertEqual(newWrites, 0)
            for i in 0..<16 { try assertBindings(oldBatch[i], newBatch[i], probe: next) }
        }
    }

    func testRepeatedInstallAndProbeChangeKeepRenderedRGBAIdentical() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let a = try probe(SIMD3(0.15, 0.25, 0.7), device: device), b = try probe(SIMD3(3, 0.03, 0.01), device: device)
        let old = material(probe: a), new = material(probe: a)
        let scene = SCNScene(); scene.background.contents = UIColor(white: 0.04, alpha: 1)
        let sphere = SCNSphere(radius: CGFloat(BallPhysics.radius)); sphere.segmentCount = 48
        let ball = SCNNode(geometry: sphere); ball.position = SCNVector3(0, BTTablePhysics.surfaceY + BallPhysics.radius, 0)
        scene.rootNode.addChildNode(ball)
        let camera = SCNNode(); camera.camera = SCNCamera(); camera.camera?.zNear = 0.01; camera.camera?.zFar = 10
        camera.camera?.fieldOfView = 38; camera.camera?.wantsHDR = false
        camera.position = ball.position + SCNVector3(0.10, 0.06, 0.12); camera.look(at: ball.position)
        scene.rootNode.addChildNode(camera)
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene; renderer.pointOfView = camera; renderer.autoenablesDefaultLighting = false; renderer.isJitteringEnabled = false
        func render(_ material: SCNMaterial, label: String) throws -> Data {
            sphere.materials = [material]; SCNTransaction.flush()
            let size = CGSize(width: 160, height: 160)
            _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
            let image = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
            let attachment = XCTAttachment(image: image); attachment.name = label; attachment.lifetime = .keepAlways; add(attachment)
            let cg = try XCTUnwrap(image.cgImage)
            var bytes = [UInt8](repeating: 0, count: 160 * 160 * 4)
            try bytes.withUnsafeMutableBytes { raw in
                let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: 160, height: 160, bitsPerComponent: 8,
                    bytesPerRow: 160 * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(cg, in: CGRect(x: 0, y: 0, width: 160, height: 160))
            }
            return Data(bytes)
        }
        var first: Data?, final: Data?, hashes: [[String: Any]] = []
        for (label, next) in [("initial", a), ("repeat", a), ("changed-probe", b)] {
            legacyInstall(next, on: old, usesPrefilteredReflection: true); next.install(on: new, usesPrefilteredReflection: true)
            let expected = try render(old, label: "wave21-legacy-\(label)")
            let actual = try render(new, label: "wave21-candidate-\(label)")
            XCTAssertEqual(actual, expected, "Strict all-RGBA byte equality for \(label)")
            if label == "initial" { first = actual }; if label == "changed-probe" { final = actual }
            hashes.append(["step": label, "bytes": actual.count, "differentBytes": zip(expected, actual).filter { $0.0 != $0.1 }.count,
                "legacySHA256": SHA256.hash(data: expected).map { String(format: "%02x", $0) }.joined(),
                "candidateSHA256": SHA256.hash(data: actual).map { String(format: "%02x", $0) }.joined()])
        }
        XCTAssertNotEqual(try XCTUnwrap(first), try XCTUnwrap(final), "Changed probe must visibly reach the actual shader")
        legacyInstall(a, on: old, usesPrefilteredReflection: true); a.install(on: new, usesPrefilteredReflection: true)
        let restoredOld = try render(old, label: "wave21-legacy-restored"), restored = try render(new, label: "wave21-candidate-restored")
        XCTAssertEqual(restoredOld, restored); XCTAssertEqual(restored, try XCTUnwrap(first))
        try attach(["device": device.name, "registryID": String(device.registryID), "frames": hashes, "rgbaSize": [160, 160],
            "scope": "One deterministic sphere at actual ball radius/height, actual shared production ball surface and same renderer. Probe-change positive control restored. No table/room screenshot matrix, GPU timing or device-performance claim."], name: "wave21-reflection-rgba")
    }
}

extension RoomReflectionInstallWave21Tests {
    func testNondefaultClothSurvivesRepeatedAndChangedProbeInstall() throws {
        continueAfterFailure = true
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let a = try probe(SIMD3(0.15, 0.25, 0.7), device: device), b = try probe(SIMD3(3, 0.03, 0.01), device: device)
        let old = material(probe: a), new = material(probe: a)
        // Complete the first real conversion before setting the nondefault uniform.
        legacyInstall(a, on: old, usesPrefilteredReflection: true); a.install(on: new, usesPrefilteredReflection: true)
        func vectorBits(_ material: SCNMaterial, _ key: String) -> [UInt32]? {
            guard let value = material.value(forKey: key) as? NSValue else { return nil }
            let v = value.scnVector3Value; return [v.x.bitPattern, v.y.bitPattern, v.z.bitPattern]
        }
        let burgundy = ClothColor.burgundy.linearAlbedo
        let burgundyBits = [burgundy.x.bitPattern, burgundy.y.bitPattern, burgundy.z.bitPattern]
        let green = ClothColor.green.linearAlbedo
        XCTAssertNotEqual(burgundyBits, [green.x.bitPattern, green.y.bitPattern, green.z.bitPattern])
        for material in [old, new] {
            let node = SCNNode(geometry: SCNSphere(radius: CGFloat(BallPhysics.radius)))
            node.geometry?.materials = [material]
            // Two real API calls cross the existing equal-colour submission guard.
            MobileReferenceLighting.applyClothBounce(.green, to: node)
            MobileReferenceLighting.applyClothBounce(.burgundy, to: node)
            XCTAssertEqual(vectorBits(material, "selectedClothAlbedo"), burgundyBits, "Nondefault precondition before repeated install")
        }
        let scene = SCNScene(); scene.background.contents = UIColor(white: 0.04, alpha: 1)
        let sphere = SCNSphere(radius: CGFloat(BallPhysics.radius)); sphere.segmentCount = 48
        let ball = SCNNode(geometry: sphere); ball.position = SCNVector3(0, BTTablePhysics.surfaceY + BallPhysics.radius, 0)
        scene.rootNode.addChildNode(ball)
        let camera = SCNNode(); camera.camera = SCNCamera(); camera.camera?.zNear = 0.01; camera.camera?.zFar = 10
        camera.camera?.fieldOfView = 38; camera.camera?.wantsHDR = false
        camera.position = ball.position + SCNVector3(0.10, 0.06, 0.12); camera.look(at: ball.position)
        scene.rootNode.addChildNode(camera)
        let renderer = SCNRenderer(device: device, options: nil)
        renderer.scene = scene; renderer.pointOfView = camera; renderer.autoenablesDefaultLighting = false; renderer.isJitteringEnabled = false
        func render(_ material: SCNMaterial, _ label: String) throws -> Data {
            sphere.materials = [material]; SCNTransaction.flush()
            let size = CGSize(width: 160, height: 160)
            _ = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
            let image = renderer.snapshot(atTime: 0, with: size, antialiasingMode: .none)
            let item = XCTAttachment(image: image); item.name = "wave21-nondefault-\(label)"; item.lifetime = .keepAlways; add(item)
            let cg = try XCTUnwrap(image.cgImage)
            var bytes = [UInt8](repeating: 0, count: 160 * 160 * 4)
            try bytes.withUnsafeMutableBytes { raw in
                let context = try XCTUnwrap(CGContext(data: raw.baseAddress, width: 160, height: 160, bitsPerComponent: 8,
                    bytesPerRow: 160 * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                context.draw(cg, in: CGRect(x: 0, y: 0, width: 160, height: 160))
            }
            return Data(bytes)
        }
        var frames: [[String: Any]] = []
        defer { do { try attach(["frames": frames, "preBindClothBits": burgundyBits, "device": device.name,
            "scope": "Only the new nondefault-uniform gap; no timing and no rerun of the two original selectors. Post-install values compare against actual frozen legacy behavior, not an assumption that setters retain or reset uniforms."], name: "wave21-nondefault-cloth") } catch { XCTFail("Attachment: \(error)") } }
        let beforeOld = try render(old, "before-legacy"), beforeNew = try render(new, "before-candidate")
        XCTAssertEqual(beforeOld, beforeNew)
        XCTAssertEqual(vectorBits(old, "selectedClothAlbedo"), burgundyBits, "Nondefault immediately before repeated install")
        XCTAssertEqual(vectorBits(new, "selectedClothAlbedo"), burgundyBits, "Nondefault immediately before repeated install")
        var repeatedOld: Data?, repeatedNew: Data?
        for (label, next) in [("repeat", a), ("changed-probe", b), ("restored-probe", a)] {
            old.resetWrites(); new.resetWrites()
            legacyInstall(next, on: old, usesPrefilteredReflection: true); next.install(on: new, usesPrefilteredReflection: true)
            XCTAssertEqual(old.shaderModifiers, new.shaderModifiers)
            XCTAssertEqual(old.bindingWrites, new.bindingWrites)
            XCTAssertEqual(old.shaderWrites, 1); XCTAssertEqual(new.shaderWrites, 0)
            let filtered = try XCTUnwrap(next.prefiltered())
            for (key, expected) in ["roomReflection": next.property, "filteredRoom": filtered.environmentProperty, "reflectionResponse": filtered.responseProperty] {
                for material in [old, new] {
                    let actual = try XCTUnwrap(material.value(forKey: key) as? SCNMaterialProperty)
                    XCTAssertTrue(actual === expected)
                    XCTAssertTrue((actual.contents as AnyObject?) === (expected.contents as AnyObject?))
                }
            }
            var uniforms: [String: Any] = [:]
            for key in ["selectedClothAlbedo", "roomFloor"] + (0..<9).map({ "roomSH\($0)" }) {
                let oldBits = vectorBits(old, key), newBits = vectorBits(new, key)
                XCTAssertEqual(oldBits, newBits, "Actual legacy vs candidate after \(label): \(key)")
                uniforms[key] = ["legacy": oldBits.map { $0 as Any } ?? NSNull(), "candidate": newBits.map { $0 as Any } ?? NSNull()]
            }
            let expected = try render(old, "\(label)-legacy"), actual = try render(new, "\(label)-candidate")
            XCTAssertEqual(expected, actual, "All RGBA bytes must match actual legacy behavior")
            frames.append(["step": label, "uniforms": uniforms, "legacyShaderWrites": old.shaderWrites, "candidateShaderWrites": new.shaderWrites,
                "differentBytes": zip(expected, actual).filter { $0.0 != $0.1 }.count,
                "legacySHA256": SHA256.hash(data: expected).map { String(format: "%02x", $0) }.joined(),
                "candidateSHA256": SHA256.hash(data: actual).map { String(format: "%02x", $0) }.joined()])
            if label == "repeat" { repeatedOld = expected; repeatedNew = actual }
            if label == "changed-probe" {
                XCTAssertNotEqual(expected, try XCTUnwrap(repeatedOld), "Legacy probe-change positive control")
                XCTAssertNotEqual(actual, try XCTUnwrap(repeatedNew), "Candidate probe-change positive control")
            }
            if label == "restored-probe" {
                XCTAssertEqual(expected, try XCTUnwrap(repeatedOld)); XCTAssertEqual(actual, try XCTUnwrap(repeatedNew))
            }
        }
    }
}
