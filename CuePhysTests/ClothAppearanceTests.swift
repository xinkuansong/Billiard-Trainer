import XCTest
import SceneKit
import Metal
import CryptoKit
@testable import CuePhys

@MainActor
final class ClothAppearanceTests: XCTestCase {
    #if DEBUG
    func testClothBounceChecksShaderBeforeEachRequiredWrite() throws {
        let material = SCNMaterial()
        let node = SCNNode(geometry: SCNSphere(radius: 0.03))
        node.geometry?.materials = [material]
        let child = SCNNode(geometry: SCNSphere(radius: 0.03))
        child.geometry?.materials = [material]
        node.addChildNode(child)
        MobileReferenceLighting.applyBall(to: node, exposureOffset: 0)
        let surface = try XCTUnwrap(material.shaderModifiers?[.surface])
        XCTAssertTrue(surface.contains("selectedClothAlbedo"))
        let initial = MobileReferenceLighting.clothAlbedoWriteCount(for: material)

        // Replacing a shader on the same object must not let old metadata
        // authorize a new uniform write or consume a pending colour change.
        material.shaderModifiers = [.surface: "_surface.diffuse.rgb *= 0.5;"]
        MobileReferenceLighting.applyClothBounce(.green, to: node)
        MobileReferenceLighting.applyClothBounce(.camel, to: node)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), initial)
        material.shaderModifiers = [.surface: surface]
        MobileReferenceLighting.applyClothBounce(.camel, to: node)
        assertClothAlbedo(material, equals: .camel)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), initial + 1)

        let replacement = try XCTUnwrap(material.copy() as? SCNMaterial)
        child.geometry?.materials = [replacement]
        MobileReferenceLighting.applyClothBounce(.camel, to: node)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), initial + 1)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: replacement), 1)
        assertClothAlbedo(replacement, equals: .camel)
        MobileReferenceLighting.applyBall(to: node, exposureOffset: 0)
        for item in [material, replacement] {
            assertClothAlbedo(item, equals: .green)
            XCTAssertEqual(item.shaderModifiers?[.surface], surface)
        }
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), initial + 2)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: replacement), 2)
    }

    func testClothBounceSceneEntrySkipsRepeatedWritesAndHandlesNewMaterials() throws {
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering(asynchronousReflection: false)
        scene.setupScene(recipe: .liveReference, roomStyle: .tournament)
        func balls() -> [SCNMaterial] {
            var seen = Set<ObjectIdentifier>()
            return scene.allBallNodes.values.flatMap { clothBounceMaterials(in: $0) }
                .filter { seen.insert(ObjectIdentifier($0)).inserted }
        }
        let initial = balls()
        XCTAssertFalse(initial.isEmpty)
        let before = initial.map { MobileReferenceLighting.clothAlbedoWriteCount(for: $0) }
        let shaders = initial.map(\.shaderModifiers)
        let positions = scene.allBallNodes.mapValues(\.simdPosition)
        for _ in 0..<120 { XCTAssertTrue(scene.applyClothColor(.camel)) }
        for (index, material) in initial.enumerated() {
            XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material) - before[index], 1)
            assertClothAlbedo(material, equals: .camel)
            XCTAssertEqual(material.shaderModifiers, shaders[index])
        }
        XCTAssertEqual(scene.allBallNodes.mapValues(\.simdPosition), positions)

        // This is the real instance-creation path, not only SCNMaterial.copy().
        scene.configureBallInstances((1...3).map { PositionPlayBall.instanceKey(number: $0) })
        let added = balls().filter { material in !initial.contains { $0 === material } }
        XCTAssertFalse(added.isEmpty)
        XCTAssertTrue(added.allSatisfy { MobileReferenceLighting.clothAlbedoWriteCount(for: $0) == 0 })
        XCTAssertTrue(scene.applyClothColor(.camel))
        for material in added {
            XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), 1)
            assertClothAlbedo(material, equals: .camel)
        }
        let liveIDs = Set(balls().map(ObjectIdentifier.init))
        let shared = clothBounceMaterials(in: scene.makeTemporaryTopDownRenderScene().rootNode)
        XCTAssertFalse(shared.isEmpty)
        XCTAssertTrue(Set(shared.map(ObjectIdentifier.init)).isSubset(of: liveIDs))

        scene.isolatesTemporaryTopDownMaterials = true
        let isolated = scene.makeTemporaryTopDownRenderScene()
        let copies = clothBounceMaterials(in: isolated.rootNode)
        XCTAssertFalse(copies.isEmpty)
        XCTAssertTrue(Set(copies.map(ObjectIdentifier.init)).isDisjoint(with: liveIDs))
        XCTAssertTrue(copies.allSatisfy { MobileReferenceLighting.clothAlbedoWriteCount(for: $0) == 0 })
        for _ in 0..<120 { MobileReferenceLighting.applyClothBounce(.camel, to: isolated.rootNode) }
        for material in copies {
            XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), 1)
            assertClothAlbedo(material, equals: .camel)
        }
        let proof: [String: Any] = [
            "sameColorCalls": 120,
            "initialUniqueMaterials": initial.count,
            "observedInitialWriteDeltas": initial.enumerated().map {
                MobileReferenceLighting.clothAlbedoWriteCount(for: $0.element) - before[$0.offset]
            },
            "newInstanceMaterials": added.count,
            "observedNewInstanceWrites": added.map { MobileReferenceLighting.clothAlbedoWriteCount(for: $0) },
            "isolatedMaterials": copies.count,
            "observedIsolatedWrites": copies.map { MobileReferenceLighting.clothAlbedoWriteCount(for: $0) }
        ]
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: proof, options: [.sortedKeys]),
                                      uniformTypeIdentifier: "public.json")
        attachment.name = "R1b-real-material-write-counts"; attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testClothBounceMatchesOriginalWritesAcrossCopyAndShaderReinstallation() throws {
        let node = SCNNode(geometry: SCNSphere(radius: 0.03))
        let material = try XCTUnwrap(node.geometry?.firstMaterial)
        MobileReferenceLighting.applyBall(to: node, exposureOffset: 0)
        let original = try XCTUnwrap(material.copy() as? SCNMaterial)
        let child = SCNNode(geometry: SCNSphere(radius: 0.03))
        child.geometry?.materials = [material] // a shared descendant must not write twice
        node.addChildNode(child)
        for color in ClothColor.allCases {
            original.setValue(NSValue(scnVector3: color.linearAlbedo), forKey: "selectedClothAlbedo")
            MobileReferenceLighting.applyClothBounce(color, to: node)
            let actual = try XCTUnwrap((material.value(forKey: "selectedClothAlbedo") as? NSValue)?.scnVector3Value)
            let expected = try XCTUnwrap((original.value(forKey: "selectedClothAlbedo") as? NSValue)?.scnVector3Value)
            XCTAssertEqual(actual.x, expected.x); XCTAssertEqual(actual.y, expected.y); XCTAssertEqual(actual.z, expected.z)
            XCTAssertEqual(material.shaderModifiers, original.shaderModifiers)
        }
        let copy = try XCTUnwrap(material.copy() as? SCNMaterial)
        let copiedNode = SCNNode(geometry: SCNSphere(radius: 0.03))
        copiedNode.geometry?.materials = [copy]
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: copy), 0)
        MobileReferenceLighting.applyClothBounce(.camel, to: copiedNode)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: copy), 1)
        MobileReferenceLighting.applyClothBounce(.burgundy, to: copiedNode)
        assertClothAlbedo(material, equals: .camel)
        assertClothAlbedo(copy, equals: .burgundy)

        let count = MobileReferenceLighting.clothAlbedoWriteCount(for: material)
        MobileReferenceLighting.applyBall(to: node, exposureOffset: 0)
        // Two installation visits (root and shared child) remain real installs.
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), count + 2)
        assertClothAlbedo(material, equals: .green)
        MobileReferenceLighting.applyClothBounce(.camel, to: node)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), count + 3)
        assertClothAlbedo(material, equals: .camel)
        MobileReferenceLighting.applyClothBounce(.camel, to: node)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: material), count + 3)

        let incompatible = SCNNode(geometry: SCNSphere(radius: 0.03))
        let untouched = try XCTUnwrap(incompatible.geometry?.firstMaterial)
        MobileReferenceLighting.applyClothBounce(.camel, to: incompatible)
        XCTAssertEqual(MobileReferenceLighting.clothAlbedoWriteCount(for: untouched), 0)
    }

    func testClothBounceSubmissionDoesNotRetainMaterial() async throws {
        final class LifetimeProbe {
            weak var node: SCNNode?
            weak var geometry: SCNGeometry?
            weak var material: SCNMaterial?
            var isReleased: Bool { node == nil && geometry == nil && material == nil }
        }
        let original = LifetimeProbe(), candidate = LifetimeProbe()
        let started = ProcessInfo.processInfo.systemUptime
        var stages: [[String: Any]] = []
        var writes: [String: Int] = [:]
        var polls = 0
        defer {
            do {
                let evidence: [String: Any] = ["construction": "explicit-independent-SCNMaterial",
                    "submissionsPerLane": 120, "submissionMetadataWrites": writes,
                    "maximumDrainSeconds": 3, "polls": polls, "stages": stages]
                let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: evidence, options: [.sortedKeys]),
                                               uniformTypeIdentifier: "public.json")
                attachment.name = "cloth-bounce-original-and-candidate-lifetimes"
                attachment.lifetime = .keepAlways
                add(attachment)
            } catch { XCTFail("Unable to encode material lifetime evidence: \(error)") }
        }
        func record(_ stage: String) {
            stages.append(["stage": stage,
                "elapsedMs": (ProcessInfo.processInfo.systemUptime - started) * 1000,
                "originalNodeAlive": original.node != nil, "originalGeometryAlive": original.geometry != nil,
                "originalMaterialAlive": original.material != nil,
                "candidateNodeAlive": candidate.node != nil, "candidateGeometryAlive": candidate.geometry != nil,
                "candidateMaterialAlive": candidate.material != nil])
        }
        func exercise(_ probe: LifetimeProbe, optimized: Bool) throws {
            try autoreleasepool {
                SCNTransaction.begin()
                SCNTransaction.disableActions = true
                defer { SCNTransaction.commit() }
                // Own a unique material; SceneKit's implicit default is not a
                // test-owned allocation whose lifetime this assertion can define.
                let material = SCNMaterial()
                let geometry = SCNSphere(radius: 0.03)
                geometry.materials = [material]
                let node = SCNNode(geometry: geometry)
                probe.node = node; probe.geometry = geometry; probe.material = material
                let shader = "#pragma arguments\nfloat3 selectedClothAlbedo;"
                material.shaderModifiers = [.surface: shader]
                let albedo = ClothColor.camel.linearAlbedo
                func originalApply(_ root: SCNNode) {
                    func update(_ node: SCNNode) {
                        for material in node.geometry?.materials ?? [] {
                            guard material.shaderModifiers?[.surface]?.contains("selectedClothAlbedo") == true else { continue }
                            material.setValue(NSValue(scnVector3: albedo), forKey: "selectedClothAlbedo")
                        }
                    }
                    update(root); root.enumerateChildNodes { node, _ in update(node) }
                }
                for _ in 0..<120 {
                    if optimized { MobileReferenceLighting.applyClothBounce(.camel, to: node) }
                    else { originalApply(node) }
                    assertClothAlbedo(material, equals: .camel)
                }
                XCTAssertTrue(try XCTUnwrap(probe.material) === material)
                XCTAssertEqual(material.shaderModifiers?[.surface], shader)
                let count = MobileReferenceLighting.clothAlbedoWriteCount(for: material)
                writes[optimized ? "candidate" : "original"] = count
                XCTAssertEqual(count, optimized ? 1 : 0, "The candidate must install and then reuse its own submission metadata")
                // Apply the same explicit scene teardown to both lanes. Do not
                // erase shader arguments or associated metadata to force release.
                node.geometry = nil
            }
        }
        try exercise(original, optimized: false)
        try exercise(candidate, optimized: true)
        record("after-committed-scopes")
        autoreleasepool { SCNTransaction.flush() }
        record("after-flush")
        let deadline = ProcessInfo.processInfo.systemUptime + 3
        while !(original.isReleased && candidate.isReleased), ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(for: .milliseconds(20))
            polls += 1
            autoreleasepool { SCNTransaction.flush() }
        }
        record("after-bounded-drain")
        XCTAssertNil(original.node, "Original SceneKit control node must release")
        XCTAssertNil(original.geometry, "Original SceneKit control geometry must release")
        XCTAssertNil(original.material, "Original SceneKit control material must release")
        XCTAssertNil(candidate.node, "Candidate node must release")
        XCTAssertNil(candidate.geometry, "Candidate geometry must release")
        XCTAssertNil(candidate.material, "Submission metadata must not retain a retired material")
    }

    private func clothBounceMaterials(in root: SCNNode) -> [SCNMaterial] {
        var result: [SCNMaterial] = []
        var seen = Set<ObjectIdentifier>()
        func visit(_ node: SCNNode) {
            for material in node.geometry?.materials ?? []
            where material.shaderModifiers?[.surface]?.contains("selectedClothAlbedo") == true {
                if seen.insert(ObjectIdentifier(material)).inserted { result.append(material) }
            }
        }
        visit(root); root.enumerateChildNodes { node, _ in visit(node) }
        return result
    }

    private func assertClothAlbedo(_ material: SCNMaterial, equals color: ClothColor,
                                   file: StaticString = #filePath, line: UInt = #line) {
        let value = (material.value(forKey: "selectedClothAlbedo") as? NSValue)?.scnVector3Value
        XCTAssertEqual(value?.x, color.linearAlbedo.x, file: file, line: line)
        XCTAssertEqual(value?.y, color.linearAlbedo.y, file: file, line: line)
        XCTAssertEqual(value?.z, color.linearAlbedo.z, file: file, line: line)
    }
    #endif

    func testRailAppearanceSurvivesMaterialLifecycles() throws {
        let device = try XCTUnwrap(MTLCreateSystemDefaultDevice())
        let supportsRail = device.supports32BitFloatFiltering
        var stages: [[String: Any]] = []
        var evidence: [String: Any] = [
            "deviceName": device.name,
            "deviceRegistryID": String(device.registryID),
            "supports32BitFloatFiltering": supportsRail,
            "expectedLiveRailInstalled": supportsRail
        ]
        defer {
            evidence["stages"] = stages
            do {
                let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: evidence, options: [.sortedKeys]),
                                               uniformTypeIdentifier: "public.json")
                attachment.name = "rail-lifecycle-capability-and-stages"
                attachment.lifetime = .keepAlways
                add(attachment)
            } catch { XCTFail("Unable to encode rail lifecycle evidence: \(error)") }
        }
        func sha256(_ data: Data) -> String {
            SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        }
        // Capability must never turn a missing/changed model, emitter or resource
        // into a passing fallback test. Verify the bundled bytes first.
        let modelURL = try XCTUnwrap(ModelAssetTrial.url("TaiQiuZhuo", logsSelection: false))
        let modelIdentity = modelURL.lastPathComponent + ":" + sha256(try Data(contentsOf: modelURL, options: .mappedIfSafe))
        XCTAssertEqual(modelIdentity, MobileRailAppearance.modelIdentity)
        XCTAssertEqual(ModelAssetTrial.identity("TaiQiuZhuo"), MobileRailAppearance.modelIdentity)
        let emitterSHA = sha256(Data(MobileReferenceLighting.emitterGeometry.utf8))
        XCTAssertEqual(emitterSHA, StaticClothIrradiance.expectedEmitterSHA256)
        let fieldURL = try XCTUnwrap(Bundle.main.url(forResource: MobileRailAppearance.assetName, withExtension: "bin"))
        let fieldData = try Data(contentsOf: fieldURL, options: .mappedIfSafe)
        XCTAssertEqual(fieldData.count, 1024 * 512 * 4)
        XCTAssertEqual(sha256(fieldData), MobileRailAppearance.assetSHA256)
        evidence["modelIdentity"] = modelIdentity
        evidence["emitterSHA256"] = emitterSHA
        evidence["fieldSHA256"] = sha256(fieldData)
        evidence["fieldByteCount"] = fieldData.count
        if !supportsRail {
            XCTAssertThrowsError(try MobileRailAppearance.texture(emitter: MobileReferenceLighting.emitterGeometry, device: device)) { error in
                guard case MobileRailAppearance.Failure.unsupportedContract = error else {
                    return XCTFail("Capability fallback must reject the validated contract explicitly: \(error)")
                }
            }
        }

        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering(asynchronousReflection: false)
        scene.setupScene(recipe: .liveReference, roomStyle: .tournament)
        func check(_ table: SCNNode, stage: String, liveReference: Bool = true) throws {
            // Expected state is determined before inspecting any installed material.
            let installed = liveReference && supportsRail
            var materials: [[String: Any]] = []
            table.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                    let message = "\(stage), node=\(node.name ?? "unnamed"), supports32BitFloatFiltering=\(supportsRail)"
                    let installedSource = material.shaderModifiers?[.surface] ?? ""
                    let surface = StaticClothRailReuse.restoring(in: installedSource) ?? installedSource
                    let geometry = material.shaderModifiers?[.geometry] ?? ""
                    let attenuation = surface.components(separatedBy: MobileRailAppearance.attenuation).count - 1
                    let finish = surface.components(separatedBy: MobileRailAppearance.finish).count - 1
                    let uv = geometry.components(separatedBy: MobileRailAppearance.uvFinish).count - 1
                    let declaration = surface.components(separatedBy: MobileRailAppearance.declaration).count - 1
                    let binding = material.value(forKey: "bedRailVisibility")
                    let field = (binding as? SCNMaterialProperty)?.contents as? MTLTexture
                    XCTAssertEqual(attenuation, installed ? 1 : 0, message)
                    XCTAssertEqual(finish, installed ? 1 : 0, message)
                    XCTAssertEqual(uv, installed ? 1 : 0, message)
                    XCTAssertEqual(declaration, installed ? 1 : 0, message)
                    XCTAssertEqual(field != nil, installed, message)
                    if let field {
                        XCTAssertEqual(field.width, 1024, message)
                        XCTAssertEqual(field.height, 512, message)
                        XCTAssertEqual(field.pixelFormat, .r32Float, message)
                    }
                    if !installed {
                        // Check the complete absence of bindings/references, not
                        // merely a failed cast or a zero count of one exact snippet.
                        XCTAssertNil(binding, message)
                        XCTAssertFalse(surface.contains("bedRailVisibility"), message)
                        XCTAssertFalse(geometry.contains("railUVWorld"), message)
                    }
                    if liveReference {
                        // The unsupported path must still install a real cloth
                        // lighting program. An empty/broken shader cannot pass.
                        XCTAssertEqual(surface.components(separatedBy: "#pragma body").count - 1, 1, message)
                        XCTAssertEqual(surface.components(separatedBy: "_surface.emission.rgb = ").count - 1, 1, message)
                        XCTAssertEqual(surface.components(separatedBy: "_surface.diffuse.rgb=float3(0.0);").count - 1, 1, message)
                        XCTAssertEqual(material.lightingModel, .physicallyBased, message)
                    }
                    materials.append([
                        "node": node.name ?? "unnamed", "material": material.name ?? "unnamed",
                        "attenuationCount": attenuation, "finishCount": finish, "uvCount": uv,
                        "declarationCount": declaration, "hasBinding": binding != nil, "hasTexture": field != nil,
                        "textureWidth": field?.width ?? 0, "textureHeight": field?.height ?? 0,
                        "texturePixelFormat": field.map { String($0.pixelFormat.rawValue) } ?? "none",
                        "surfaceSHA256": sha256(Data(installedSource.utf8))
                    ])
                }
            }
            XCTAssertGreaterThan(materials.count, 0, stage)
            stages.append(["stage": stage, "liveReference": liveReference,
                           "expectedInstalled": installed, "materials": materials])
        }
        try check(XCTUnwrap(scene.tableNode), stage: "initial.tournament")
        MobileReferenceLighting.apply(to: scene)
        try check(XCTUnwrap(scene.tableNode), stage: "initial.reapply.tournament")
        for color in ClothColor.allCases {
            XCTAssertTrue(scene.applyClothColor(color))
            try check(XCTUnwrap(scene.tableNode), stage: "cloth." + color.rawValue)
        }
        let instances = (1...40).map { PositionPlayBall.instanceKey(number: ($0 % 15) + 1) }
        scene.configureBallInstances(instances)
        XCTAssertTrue(instances.allSatisfy { scene.allBallNodes[$0] != nil })
        try check(XCTUnwrap(scene.tableNode), stage: "instances.40")
        let overlay = scene.makeTemporaryTopDownRenderScene()
        try check(overlay.rootNode, stage: "temporaryTopDown")
        let probe = try XCTUnwrap(RoomReflectionProbe.prepareBake(scene: scene, style: .tournament))
        try check(XCTUnwrap(probe.table), stage: "reflectionBake", liveReference: false)
        for style in [RoomStyle.walnut, .tournament] {
            scene.setupScene(recipe: .liveReference, roomStyle: style)
            try check(XCTUnwrap(scene.tableNode), stage: "rebuild." + style.rawValue)
            MobileReferenceLighting.apply(to: scene)
            try check(XCTUnwrap(scene.tableNode), stage: "rebuild.reapply." + style.rawValue)
        }
        let legacy = AngleTrainingScene()
        legacy.setupScene(recipe: .legacyMobile, roomStyle: .tournament)
        try check(XCTUnwrap(legacy.tableNode), stage: "legacy", liveReference: false)
        XCTAssertThrowsError(try MobileRailAppearance.texture(emitter: "different lamps", device: device))
    }

    func testGreenFinishIsLimitedToLiveClothAndExcludedFromReflections() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(recipe: .liveReference, roomStyle: .tournament)
        let table = try XCTUnwrap(scene.tableNode)
        var cloth = Set<SCNMaterial>()
        table.enumerateHierarchy { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                cloth.insert(material)
            }
        }
        XCTAssertFalse(cloth.isEmpty)
        for color in ClothColor.allCases + [.green] {
            XCTAssertTrue(scene.applyClothColor(color))
            for material in cloth {
                let fragment = try XCTUnwrap(material.shaderModifiers?[.fragment])
                XCTAssertTrue(fragment.hasSuffix(MobileReferenceLighting.greenBedFragment))
                XCTAssertEqual((material.value(forKey: "classicGreenBed") as? NSNumber)?.floatValue,
                               color == .green ? 1 : 0)
            }
        }
        let probe = try XCTUnwrap(RoomReflectionProbe.prepareBake(scene: scene, style: .tournament))
        let reflectedTable = try XCTUnwrap(probe.table)
        reflectedTable.enumerateHierarchy { node, _ in
            for material in node.geometry?.materials ?? [] {
                XCTAssertFalse(material.shaderModifiers?[.fragment]?.contains("classicGreenBed") == true)
            }
        }
    }

    func testApprovedBrightnessSurvivesAppearanceAndSceneRebuilds() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(recipe: .liveReference, roomStyle: .tournament)
        func assertBrightness(_ root: SCNNode, expected: Bool, file: StaticString = #filePath, line: UInt = #line) {
            var count = 0
            func check(_ node: SCNNode) {
                for material in node.geometry?.materials ?? [] {
                    let fragment = material.shaderModifiers?[.fragment] ?? ""
                    let occurrences = fragment.components(separatedBy: "// trainingBrightnessApproved").count - 1
                    XCTAssertEqual(occurrences, expected ? 1 : 0, file: file, line: line)
                    count += 1
                }
            }
            check(root); root.enumerateChildNodes { node, _ in check(node) }
            XCTAssertGreaterThan(count, 0, file: file, line: line)
        }
        func assertScene() throws {
            var clothCount = 0
            scene.tableNode?.enumerateChildNodes { node, _ in
                for material in node.geometry?.materials ?? [] {
                    let count = (material.shaderModifiers?[.fragment] ?? "").components(separatedBy: "// trainingBrightnessApproved").count - 1
                    XCTAssertEqual(count, material.name == "TaiNi" ? 1 : 0, "Material \(material.name ?? "unnamed") on \(node.name ?? "unnamed")")
                    if material.name == "TaiNi" { clothCount += 1 }
                }
            }
            XCTAssertGreaterThan(clothCount, 0)
            for ball in scene.allBallNodes.values { assertBrightness(ball, expected: true) }
            let room = try XCTUnwrap(scene.rootNode.childNode(withName: "reference_room", recursively: false))
            assertBrightness(room, expected: false)
            let probe = try XCTUnwrap(RoomReflectionProbe.prepareBake(scene: scene, style: .tournament))
            assertBrightness(try XCTUnwrap(probe.table), expected: false)
        }
        try assertScene()
        for color in ClothColor.allCases { XCTAssertTrue(scene.applyClothColor(color)) }
        for style in BallStickerStyle.allCases { scene.applyBallStickerStyle(style) }
        scene.configureBallInstances((1...15).map { PositionPlayBall.instanceKey(number: $0) })
        try assertScene()
        scene.setCameraMode(.perspective3D, animated: false)
        let overlay = scene.makeTemporaryTopDownRenderScene()
        let copies = overlay.rootNode.childNodes.filter { $0.name == "cueBall" }
        XCTAssertEqual(copies.count, 1)
        if let cue = copies.first { assertBrightness(cue, expected: true) }
        scene.setupScene(recipe: .liveReference, roomStyle: .walnut)
        try assertScene()
        let legacy = AngleTrainingScene()
        legacy.setupScene(recipe: .legacyMobile, roomStyle: .tournament)
        assertBrightness(try XCTUnwrap(legacy.tableNode), expected: false)
        for ball in legacy.allBallNodes.values { assertBrightness(ball, expected: false) }
    }

    func testPreferencePersistenceAndFallback() throws {
        let name = "ClothColors." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        XCTAssertEqual(UserPreferences(defaults: defaults).clothColor, .green)
        for color in ClothColor.allCases {
            UserPreferences(defaults: defaults).clothColor = color
            XCTAssertEqual(UserPreferences(defaults: defaults).clothColor, color)
        }
        defaults.set("unknown", forKey: ClothColor.preferenceKey)
        XCTAssertEqual(UserPreferences(defaults: defaults).clothColor, .green)
    }

    func testIsolationRestorationAndShadowBindingsAcrossPipelines() throws {
        for pipeline in 0..<3 {
            let scene = AngleTrainingScene()
            scene.setupScene(enhancedRendering: pipeline == 1, mobileRendering: pipeline == 2)
            let untouched = AngleTrainingScene(); untouched.setupScene()
            let table = try XCTUnwrap(scene.tableNode)
            var originals: [(SCNGeometry, SCNMaterial, SCNMaterial)] = []
            table.enumerateChildNodes { node, _ in
                for m in node.geometry?.materials ?? [] { originals.append((node.geometry!, m, m.copy() as! SCNMaterial)) }
            }
            let camera = scene.cameraNode.transform
            let positions = scene.allBallNodes.mapValues { $0.simdPosition }
            for color in ClothColor.allCases {
                XCTAssertTrue(scene.applyClothColor(color))
                XCTAssertEqual(untouched.installedClothColor, .green)
                XCTAssertEqual(scene.allBallNodes.mapValues { $0.simdPosition }, positions)
                XCTAssertTrue(SCNMatrix4EqualToMatrix4(scene.cameraNode.transform, camera))
                for (geometry, material, original) in originals {
                    XCTAssertTrue(geometry.materials.contains { $0 === material }, "Preserve live shadow bindings")
                    XCTAssertEqual(material.shaderModifiers, original.shaderModifiers)
                    XCTAssertTrue(SCNMatrix4EqualToMatrix4(material.normal.contentsTransform, original.normal.contentsTransform))
                    if material.name != "TaiNi" {
                        XCTAssertEqual(String(describing: material.diffuse.contents), String(describing: original.diffuse.contents))
                    }
                }
            }
            XCTAssertTrue(scene.applyClothColor(.green))
            for (_, material, original) in originals {
                XCTAssertEqual(String(describing: material.diffuse.contents), String(describing: original.diffuse.contents))
                XCTAssertEqual(String(describing: material.multiply.contents), String(describing: original.multiply.contents))
            }
            _ = scene.addPocketMarkers()
            XCTAssertTrue(scene.applyClothColor(.burgundy))
            XCTAssertTrue(scene.applyTableStyle(.ivory))
            XCTAssertEqual(scene.installedClothColor, .burgundy)
            scene.setupScene(mobileRendering: pipeline == 2)
            XCTAssertEqual(scene.installedClothColor, .burgundy)
        }
        let early = AngleTrainingScene()
        XCTAssertFalse(early.applyClothColor(.camel))
        early.setupScene()
        XCTAssertEqual(early.installedClothColor, .camel)
    }

    func testRenderPaletteAndGreenRestoration() throws {
        try renderPalette()
    }

    func testReferenceLightingPaletteAndBounce() throws {
        let previous = ProcessInfo.processInfo.environment["V62_REFERENCE_LIGHTING"]
        setenv("V62_REFERENCE_LIGHTING", "1", 1)
        defer {
            if let previous { setenv("V62_REFERENCE_LIGHTING", previous, 1) }
            else { unsetenv("V62_REFERENCE_LIGHTING") }
        }
        try renderPalette()
    }

    private func renderPalette() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(mobileRendering: true)
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        scene.setCameraMode(.perspective3D, animated: false)
        scene.rootNode.childNode(withName: "reference_room", recursively: false)?.isHidden = true
        let y = scene.surfaceY + AngleSceneCalculator.ballRadius
        scene.applyBallLayout(cueBallPosition: SCNVector3(-0.45, y, 0), targetBallNumber: 3,
                              targetPosition: SCNVector3(0.35, y, 0.12))
        scene.cameraNode.position = SCNVector3(2.9, 2.9, 3.5)
        scene.cameraNode.look(at: SCNVector3(0, 0.55, 0))
        scene.cameraNode.camera?.usesOrthographicProjection = true
        scene.cameraNode.camera?.orthographicScale = 1.35
        scene.background.contents = UIColor(white: 0.14, alpha: 1)
        SCNTransaction.commit()
        SCNTransaction.flush()
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene; renderer.pointOfView = scene.cameraNode
        renderer.delegate = scene.contactOcclusion
        XCTAssertTrue(renderer.prepare(scene, shouldAbortBlock: nil))
        func snapshot() -> UIImage {
            SCNTransaction.flush()
            _ = renderer.snapshot(atTime: 0, with: CGSize(width: 1000, height: 640), antialiasingMode: .multisampling4X)
            return renderer.snapshot(atTime: 0, with: CGSize(width: 1000, height: 640), antialiasingMode: .multisampling4X)
        }
        let original = snapshot().pngData()
        var images = Set<Data>()
        for color in ClothColor.allCases {
            XCTAssertTrue(scene.applyClothColor(color))
            if MobileReferenceLighting.requested {
                for node in scene.allBallNodes.values {
                    node.enumerateChildNodes { child, _ in
                        for material in child.geometry?.materials ?? [] {
                            let value = material.value(forKey: "selectedClothAlbedo") as? NSValue
                            XCTAssertEqual(value?.scnVector3Value.x, color.linearAlbedo.x)
                            XCTAssertEqual(value?.scnVector3Value.y, color.linearAlbedo.y)
                            XCTAssertEqual(value?.scnVector3Value.z, color.linearAlbedo.z)
                        }
                    }
                }
            }
            let image = snapshot()
            try assertNoShaderErrorColor(image)
            images.insert(try XCTUnwrap(image.pngData()))
            let attachment = XCTAttachment(image: image)
            attachment.name = color.previewName; attachment.lifetime = .keepAlways; add(attachment)
        }
        XCTAssertEqual(images.count, ClothColor.allCases.count)
        XCTAssertTrue(scene.applyClothColor(.green))
        let restored = snapshot().pngData()
        if restored != original {
            for (name, data) in [("green-original", original), ("green-restored", restored)] {
                let proof = XCTAttachment(data: try XCTUnwrap(data), uniformTypeIdentifier: "public.png")
                proof.name = name; proof.lifetime = .keepAlways; add(proof)
            }
        }
        XCTAssertEqual(restored, original)
    }

    private func assertNoShaderErrorColor(_ image: UIImage) throws {
        let cg = try XCTUnwrap(image.cgImage)
        var rgba = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let context = try XCTUnwrap(CGContext(data: &rgba, width: cg.width, height: cg.height,
            bitsPerComponent: 8, bytesPerRow: cg.width * 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        let magentaPixels = stride(from: 0, to: rgba.count, by: 4).filter {
            rgba[$0] > 220 && rgba[$0 + 1] < 35 && rgba[$0 + 2] > 220
        }.count
        XCTAssertEqual(magentaPixels, 0, "SceneKit shader compilation fallback must fail visual verification")
    }
}
