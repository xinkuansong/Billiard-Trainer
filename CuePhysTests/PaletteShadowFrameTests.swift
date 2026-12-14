import XCTest
import SceneKit
import Metal
@testable import CuePhys

/// Exercises the production contact uniforms at a real SceneKit transaction boundary.
@MainActor
final class PaletteShadowFrameTests: XCTestCase {
    private final class FrameProbe: NSObject, SCNSceneRendererDelegate {
        let contact: MobileContactOcclusion
        var editOnOtherThread: (() -> Void)?
        var afterContact: (() -> Void)?

        init(_ contact: MobileContactOcclusion) { self.contact = contact }

        func renderer(_ renderer: SCNSceneRenderer, didApplyAnimationsAtTime time: TimeInterval) {
            if let edit = editOnOtherThread {
                editOnOtherThread = nil
                // UI edits can commit after the renderer acquired its presentation tree.
                // A semaphore fixes that legal interleaving without timing-based sleeps.
                let done = DispatchSemaphore(value: 0)
                DispatchQueue.global().async { edit(); done.signal() }
                done.wait()
            }
            contact.renderer(renderer, didApplyAnimationsAtTime: time)
            afterContact?()
        }
    }

    private struct Fixture {
        let scene: AngleTrainingScene
        let renderer: SCNRenderer
        let probe: FrameProbe
        let cloth: SCNMaterial
        let keys: [String]
        let size = CGSize(width: 960, height: 600)

        func frame(_ time: Double) -> UIImage {
            renderer.snapshot(atTime: time, with: size, antialiasingMode: .multisampling4X)
        }

        func uniform(_ key: String) throws -> SIMD4<Float> {
            let index = try XCTUnwrap(keys.firstIndex(of: key))
            let data = try XCTUnwrap(cloth.value(forKey: "contactUniforms") as? NSData)
            var value = SIMD4<Float>.zero
            data.getBytes(&value, range: NSRange(location: index * 16, length: 16))
            return value
        }
    }

    private func fixture() throws -> Fixture {
        let scene = AngleTrainingScene()
        scene.configureDailyClearanceRendering()
        scene.setupScene(mobileRendering: true)
        scene.hideAllBalls()
        scene.setCameraMode(.topDown2D, animated: false)
        scene.cameraRig?.viewportSize = CGSize(width: 960, height: 600)
        var cloth: SCNMaterial?
        scene.tableNode?.enumerateChildNodes { node, _ in
            if let material = node.geometry?.materials.first(where: { $0.name == "TaiNi" }) {
                cloth = material
            }
        }
        let probe = FrameProbe(try XCTUnwrap(scene.contactOcclusion))
        let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
        renderer.scene = scene
        renderer.pointOfView = scene.cameraNode
        renderer.delegate = probe
        let result = Fixture(scene: scene, renderer: renderer, probe: probe,
                             cloth: try XCTUnwrap(cloth), keys: scene.allBallNodes.keys.sorted())
        SCNTransaction.flush()
        _ = result.frame(0)
        return result
    }

    private func attach(_ image: UIImage, _ name: String) {
        let attachment = XCTAttachment(image: image)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func pixels(_ image: UIImage) throws -> [UInt8] {
        let cg = try XCTUnwrap(image.cgImage)
        var bytes = [UInt8](repeating: 0, count: cg.width * cg.height * 4)
        let context = try XCTUnwrap(CGContext(data: &bytes, width: cg.width, height: cg.height,
            bitsPerComponent: 8, bytesPerRow: cg.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return bytes
    }

    func testPaletteRevealUsesOneRenderedState() throws {
        let f = try fixture()
        let y = f.scene.surfaceY + AngleSceneCalculator.ballRadius
        for (index, key) in ["_12", "_11"].enumerated() {
            let ball = try XCTUnwrap(f.scene.allBallNodes[key])
            let destination = SCNVector3(0.65, y, index == 0 ? -0.2 : 0.2)
            f.probe.editOnOtherThread = { f.scene.showBall(key: key, scenePosition: destination) }
            var state: (Bool, SCNVector3)?
            f.probe.afterContact = {
                state = (ball.presentation.isHidden, ball.presentation.worldPosition)
            }
            attach(f.frame(Double(index) + 0.1), "reveal-\(key)-first-frame")
            let sampled = try XCTUnwrap(state)
            let uniform = try f.uniform(key)
            print("SHADOW_REVEAL \(key) model=\(ball.worldPosition) modelHidden=\(ball.isHidden) rendered=\(sampled.1) renderedHidden=\(sampled.0) uniform=\(uniform)")
            XCTAssertTrue(sampled.0, "The controlled edit must exercise the old hidden presentation frame")
            XCTAssertEqual(uniform.w, 0, "A still-hidden rendered ball must not cast a shadow at its old position")
            f.probe.afterContact = nil
            SCNTransaction.flush()
            attach(f.frame(Double(index) + 0.2), "reveal-\(key)-committed")
            let committed = try f.uniform(key)
            XCTAssertFalse(ball.presentation.isHidden)
            XCTAssertEqual(committed.x, destination.x, accuracy: 0.00001)
            XCTAssertEqual(committed.y, destination.z, accuracy: 0.00001)
            XCTAssertGreaterThan(committed.w, 0)
        }
    }

    func testRemoveAndReplaceDoesNotShadowOldPosition() throws {
        let f = try fixture()
        let ball = try XCTUnwrap(f.scene.allBallNodes["_11"])
        let y = f.scene.surfaceY + AngleSceneCalculator.ballRadius
        f.scene.showBall(key: "_11", scenePosition: SCNVector3(-0.55, y, -0.2))
        SCNTransaction.flush(); _ = f.frame(0.1)
        f.probe.editOnOtherThread = { f.scene.hideBall(key: "_11") }
        var renderedHidden = true
        f.probe.afterContact = { renderedHidden = ball.presentation.isHidden }
        _ = f.frame(0.2)
        XCTAssertFalse(renderedHidden)
        XCTAssertGreaterThan(try f.uniform("_11").w, 0, "Visible presentation retains its shadow until the hide is rendered")
        f.probe.afterContact = nil
        SCNTransaction.flush(); _ = f.frame(0.3)
        XCTAssertEqual(try f.uniform("_11").w, 0)
        f.probe.editOnOtherThread = { f.scene.showBall(key: "_11", scenePosition: SCNVector3(0.65, y, 0.25)) }
        attach(f.frame(0.4), "replace-first-frame")
        XCTAssertEqual(try f.uniform("_11").w, 0, "Returning from the palette must not shadow the previous table position")
        SCNTransaction.flush(); _ = f.frame(0.5)
        XCTAssertEqual(try f.uniform("_11").x, 0.65, accuracy: 0.00001)
        XCTAssertGreaterThan(try f.uniform("_11").w, 0)
    }

    func testMovingAndFadingBallShadowFollowsPresentation() throws {
        let f = try fixture()
        let ball = try XCTUnwrap(f.scene.allBallNodes["_11"])
        let y = f.scene.surfaceY + AngleSceneCalculator.ballRadius
        f.scene.showBall(key: "_11", scenePosition: SCNVector3(-0.65, y, 0.15))
        SCNTransaction.flush(); _ = f.frame(0.1)
        ball.runAction(.group([.move(to: SCNVector3(0.65, y, 0.15), duration: 0.4),
                               .fadeOpacity(to: 0.3, duration: 0.4)]))
        var positions = Set<Float>()
        var lastImage: UIImage?
        for index in 0...24 {
            let time = 1 + Double(index) / 60
            SCNTransaction.flush()
            let image = f.frame(time)
            let p = ball.presentation.worldPosition
            let value = try f.uniform("_11")
            XCTAssertEqual(value.x, p.x, accuracy: 0.00001)
            XCTAssertEqual(value.y, p.z, accuracy: 0.00001)
            XCTAssertEqual(value.w, MobileContactOcclusion.encodedOpacityScale * Float(ball.presentation.opacity), accuracy: 0.00001)
            positions.insert(value.x)
            lastImage = image
            if [0, 12, 24].contains(index) { attach(image, "moving-\(index)") }
        }
        XCTAssertGreaterThan(positions.count, 12, "The test must observe actual intermediate animation positions")
        XCTAssertEqual(ball.presentation.position.x, 0.65, accuracy: 0.00001)
        let repeated = f.frame(1.4)
        let firstPixels = try pixels(XCTUnwrap(lastImage))
        let repeatedPixels = try pixels(repeated)
        let maxDifference = zip(firstPixels, repeatedPixels).map { abs(Int($0) - Int($1)) }.max() ?? 0
        XCTAssertLessThanOrEqual(maxDifference, 3,
            "The GPU shadow must not catch up on a second render of the identical pose and time (FL-076)")
        attach(repeated, "moving-final-repeat")
    }

    func testTemporarySceneMirrorsOneRenderedState() throws {
        for isolated in [false, true] {
            let f = try fixture()
            f.scene.isolatesTemporaryTopDownMaterials = isolated
            let clone = SCNScene()
            var copies: [SCNNode: SCNNode] = [:]
            f.scene.synchronizeTemporaryTopDownScene(clone, copies: &copies)
            let ball = try XCTUnwrap(f.scene.allBallNodes["_11"])
            let copiedBall = try XCTUnwrap(copies[ball])
            let destination = SCNVector3(0.65, f.scene.surfaceY + AngleSceneCalculator.ballRadius, 0.2)
            var renderedHidden: Bool?
            f.probe.afterContact = {
                // snapshot() may commit source edits before returning. Sample
                // the presentation inside the frame that the clone mirrors.
                renderedHidden = ball.presentation.isHidden
                f.scene.synchronizeTemporaryTopDownScene(clone, copies: &copies)
            }
            defer { f.probe.afterContact = nil }
            f.probe.editOnOtherThread = { f.scene.showBall(key: "_11", scenePosition: destination) }
            _ = f.frame(0.1)
            XCTAssertFalse(ball.isHidden)
            XCTAssertTrue(try XCTUnwrap(renderedHidden), "Exercise the uncommitted reveal")
            XCTAssertTrue(copiedBall.isHidden, "The overlay must not reveal a ball at its previous position")
            var cloth: SCNMaterial?
            clone.rootNode.enumerateChildNodes { node, _ in
                if let material = node.geometry?.materials.first(where: { $0.name == "TaiNi" }) {
                    cloth = material
                }
            }
            func weight() throws -> Float {
                let data = try XCTUnwrap(cloth?.value(forKey: "contactUniforms") as? NSData)
                let index = try XCTUnwrap(f.keys.firstIndex(of: "_11"))
                var value = SIMD4<Float>.zero
                data.getBytes(&value, range: NSRange(location: index * 16, length: 16))
                return value.w
            }
            XCTAssertEqual(try weight(), 0)
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = clone; renderer.pointOfView = f.scene.cameraNode
            attach(renderer.snapshot(atTime: 0.1, with: f.size, antialiasingMode: .multisampling4X),
                   "temporary-\(isolated ? "isolated" : "shared")-first-frame")
            SCNTransaction.flush(); _ = f.frame(0.2)
            XCTAssertFalse(copiedBall.isHidden)
            XCTAssertEqual(copiedBall.worldPosition.x, destination.x, accuracy: 0.00001)
            XCTAssertEqual(copiedBall.worldPosition.z, destination.z, accuracy: 0.00001)
            XCTAssertGreaterThan(try weight(), 0)
            f.probe.editOnOtherThread = { f.scene.hideBall(key: "_11") }
            _ = f.frame(0.3)
            XCTAssertTrue(ball.isHidden)
            XCTAssertFalse(try XCTUnwrap(renderedHidden))
            XCTAssertFalse(copiedBall.isHidden, "Hide only when the source's hide is rendered")
            XCTAssertGreaterThan(try weight(), 0)
            SCNTransaction.flush(); _ = f.frame(0.4)
            XCTAssertTrue(copiedBall.isHidden)
            XCTAssertEqual(try weight(), 0)
        }
    }

    func testTemporaryRendererModelUpdatesRemainImmediate() throws {
        let table = SCNNode()
        let cloth = SCNMaterial(); cloth.name = "TaiNi"
        let bed = SCNNode(geometry: SCNPlane(width: 2.54, height: 1.27))
        bed.geometry?.materials = [cloth]; table.addChildNode(bed)
        let scene = SCNScene(); scene.rootNode.addChildNode(table)
        let ball = SCNNode(); scene.rootNode.addChildNode(ball)
        let y = BTTablePhysics.surfaceY + AngleSceneCalculator.ballRadius
        ball.position = SCNVector3(0, y, 0); ball.isHidden = true
        let contact = MobileContactOcclusion(tableNode: table, surfaceY: BTTablePhysics.surfaceY,
                                            balls: [ball], installsShader: false)
        func value() throws -> SIMD4<Float> {
            let data = try XCTUnwrap(cloth.value(forKey: "contactUniforms") as? NSData)
            var v = SIMD4<Float>.zero; data.getBytes(&v, length: 16); return v
        }
        XCTAssertEqual(try value().w, 0)
        ball.position = SCNVector3(0.55, y, -0.25); ball.isHidden = false
        contact.updateClonedPositions()
        XCTAssertEqual(try value().x, 0.55, accuracy: 0.00001)
        XCTAssertEqual(try value().y, -0.25, accuracy: 0.00001)
        XCTAssertGreaterThan(try value().w, 0)
        ball.isHidden = true; contact.updateClonedPositions()
        XCTAssertEqual(try value().w, 0)
        ball.isHidden = false; ball.removeFromParentNode(); contact.updateClonedPositions()
        XCTAssertEqual(try value().w, 0, "Detached nodes never cast a table shadow")
    }
}

/// Exact CPU publication contract for the batched dirty flag. No shader/quality change.
@MainActor
final class ContactUniformChangeTrackingTests: XCTestCase {
    private struct Write: Equatable {
        let slot: Int
        let key: String
        let kind: String
        let bytes: Data
    }

    private final class WriteLog {
        private let lock = NSLock()
        private var entries = [Write]()
        func append(_ entry: Write) { lock.lock(); defer { lock.unlock() }; entries.append(entry) }
        func clear() { lock.lock(); defer { lock.unlock() }; entries.removeAll() }
        var snapshot: [Write] { lock.lock(); defer { lock.unlock() }; return entries }
    }

    private final class RecordingMaterial: SCNMaterial {
        var writeLog: WriteLog?
        var slot = 0

        static func payload(_ value: Any?) -> (String, Data)? {
            if let data = value as? NSData { return ("data", Data(bytes: data.bytes, count: data.length)) }
            if let value = value as? NSValue {
                var matrix = value.scnMatrix4Value
                return ("matrix", withUnsafeBytes(of: &matrix) { Data($0) })
            }
            return nil
        }

        override func setValue(_ value: Any?, forKey key: String) {
            super.setValue(value, forKey: key)
            guard key == "contactUniforms" || key.hasPrefix("contactGroup") else { return }
            let payload = Self.payload(value)
            writeLog?.append(.init(slot: slot, key: key, kind: payload?.0 ?? "unsupported", bytes: payload?.1 ?? Data()))
        }
    }

    private struct Fixture {
        let scene: SCNScene
        let balls: [SCNNode]
        let current: MobileContactOcclusion
        let old: FrozenContactOcclusion20261211
        let currentMaterials: [RecordingMaterial]
        let oldMaterials: [RecordingMaterial]
        let currentLog: WriteLog
        let oldLog: WriteLog
        let batched: Bool
        let capacity: Int

        func clearWrites() { currentLog.clear(); oldLog.clear() }
        func updateModel() { current.updateClonedPositions(); old.updateClonedPositions() }

        func assertSame(_ label: String, file: StaticString = #filePath, line: UInt = #line) {
            let actual = currentLog.snapshot, expected = oldLog.snapshot
            XCTAssertEqual(actual, expected, label + "/writes", file: file, line: line)
            XCTAssertFalse(actual.contains { $0.kind == "unsupported" }, label, file: file, line: line)
            let keys = batched ? ["contactUniforms"] : (0..<((capacity + 3) / 4)).map { "contactGroup\($0)" }
            for (a, b) in zip(currentMaterials, oldMaterials) {
                XCTAssertEqual(a.shaderModifiers, b.shaderModifiers, label + "/shader-source", file: file, line: line)
                for key in keys {
                    let av = RecordingMaterial.payload(a.value(forKey: key))
                    let bv = RecordingMaterial.payload(b.value(forKey: key))
                    if capacity > 0 {
                        XCTAssertNotNil(av, label + "/stored-current/\(key)", file: file, line: line)
                        XCTAssertNotNil(bv, label + "/stored-old/\(key)", file: file, line: line)
                    }
                    XCTAssertEqual(av?.0, bv?.0, label + "/kind/\(key)", file: file, line: line)
                    XCTAssertEqual(av?.1, bv?.1, label + "/bound/\(key)", file: file, line: line)
                }
            }
        }

        func uniform(at index: Int) throws -> SIMD4<Float> {
            if batched {
                let data = try XCTUnwrap(currentMaterials[0].value(forKey: "contactUniforms") as? NSData)
                var value = SIMD4<Float>.zero
                data.getBytes(&value, range: NSRange(location: index * 16, length: 16))
                return value
            }
            let value = try XCTUnwrap(currentMaterials[0].value(forKey: "contactGroup\(index / 4)") as? NSValue)
            let m = value.scnMatrix4Value
            let columns: [SIMD4<Float>] = [
                .init(Float(m.m11), Float(m.m12), Float(m.m13), Float(m.m14)),
                .init(Float(m.m21), Float(m.m22), Float(m.m23), Float(m.m24)),
                .init(Float(m.m31), Float(m.m32), Float(m.m33), Float(m.m34)),
                .init(Float(m.m41), Float(m.m42), Float(m.m43), Float(m.m44))]
            return columns[index % 4]
        }
    }

    private func fixture(capacity: Int, batched: Bool) -> Fixture {
        let scene = SCNScene()
        let currentLog = WriteLog(), oldLog = WriteLog()
        func table(_ log: WriteLog) -> (SCNNode, [RecordingMaterial]) {
            let materials = (0..<2).map { index -> RecordingMaterial in
                let material = RecordingMaterial()
                material.name = "TaiNi"; material.slot = index; material.writeLog = log
                return material
            }
            let table = SCNNode()
            let bed = SCNNode(geometry: SCNPlane(width: 2.54, height: 1.27))
            bed.geometry?.materials = materials; table.addChildNode(bed)
            // Preserve duplicate material slots and their existing submission order.
            let second = SCNNode(geometry: SCNPlane(width: 0.1, height: 0.1))
            second.geometry?.materials = [materials[0]]; table.addChildNode(second)
            return (table, materials)
        }
        let (currentTable, currentMaterials) = table(currentLog)
        let (oldTable, oldMaterials) = table(oldLog)
        let balls = (0..<capacity).map { index -> SCNNode in
            let ball = SCNNode(geometry: SCNSphere(radius: CGFloat(AngleSceneCalculator.ballRadius)))
            ball.position = .init(Float(index % 5) * 0.12 - 0.3,
                                  BTTablePhysics.surfaceY + AngleSceneCalculator.ballRadius, Float(index / 5) * 0.12)
            scene.rootNode.addChildNode(ball)
            return ball
        }
        let current = MobileContactOcclusion(tableNode: currentTable, surfaceY: BTTablePhysics.surfaceY,
            balls: balls, batchesUniforms: batched)
        let old = FrozenContactOcclusion20261211(tableNode: oldTable, surfaceY: BTTablePhysics.surfaceY,
            balls: balls, batchesUniforms: batched)
        return .init(scene: scene, balls: balls, current: current, old: old,
            currentMaterials: currentMaterials, oldMaterials: oldMaterials,
            currentLog: currentLog, oldLog: oldLog, batched: batched, capacity: capacity)
    }

    func testBatchedAndLegacyUniformBytesStayExactAcrossModelChanges() throws {
        for batched in [false, true] { for capacity in [0, 1, 5, 16, 17] {
            let f = fixture(capacity: capacity, batched: batched)
            let label = "model/\(batched)/\(capacity)"
            f.assertSame(label + "/initial")
            if capacity > 0 {
                let expectedKeys = batched ? ["contactUniforms"] : (0..<((capacity + 3) / 4)).map { "contactGroup\($0)" }
                XCTAssertEqual(f.currentLog.snapshot.map(\.key), expectedKeys.flatMap { Array(repeating: $0, count: 3) })
                XCTAssertEqual(f.currentLog.snapshot.map(\.slot), expectedKeys.flatMap { _ in [0, 1, 0] })
            }
            func sample(_ operation: String, unchanged: Bool = false) {
                f.clearWrites(); f.updateModel(); f.assertSame(label + "/" + operation)
                if unchanged { XCTAssertTrue(f.currentLog.snapshot.isEmpty, label + "/" + operation) }
            }
            sample("stationary", unchanged: true)
            guard let first = f.balls.first, let last = f.balls.last else { continue }
            first.position.x += 0.123; sample("first-position")
            last.position.z -= 0.217; sample("last-position")
            last.opacity = 0.31; sample("opacity")
            first.isHidden = true; sample("hidden")
            first.isHidden = false; sample("visible")
            first.removeFromParentNode(); sample("detached")
            f.scene.rootNode.addChildNode(first); sample("reattached")
            sample("stationary-after-edits", unchanged: true)

            let replacement = SCNNode()
            replacement.position = .init(0.61, BTTablePhysics.surfaceY + AngleSceneCalculator.ballRadius, -0.23)
            f.scene.rootNode.addChildNode(replacement)
            let nodes = [replacement] + Array(f.balls.dropFirst().dropLast())
            XCTAssertTrue(f.current.trackBallInstances(nodes))
            XCTAssertTrue(f.old.trackBallInstances(nodes))
            sample("rebound-padded-slots")
            XCTAssertFalse(f.currentLog.snapshot.isEmpty)
            sample("stationary-after-rebind", unchanged: true)
            XCTAssertFalse(f.current.trackBallInstances(Array(repeating: replacement, count: capacity + 1)))
            XCTAssertFalse(f.old.trackBallInstances(Array(repeating: replacement, count: capacity + 1)))
            sample("oversize-rejected", unchanged: true)
        }}
    }

    private final class PresentationProbe: NSObject, SCNSceneRendererDelegate {
        let current: MobileContactOcclusion
        let old: FrozenContactOcclusion20261211
        var editOnOtherThread: (() -> Void)?
        var afterUpdates: (() -> Void)?
        init(current: MobileContactOcclusion, old: FrozenContactOcclusion20261211) {
            self.current = current; self.old = old
        }
        func renderer(_ renderer: SCNSceneRenderer, didApplyAnimationsAtTime time: TimeInterval) {
            if let edit = editOnOtherThread {
                editOnOtherThread = nil
                let done = DispatchSemaphore(value: 0)
                DispatchQueue.global().async { edit(); done.signal() }
                done.wait()
            }
            current.renderer(renderer, didApplyAnimationsAtTime: time)
            old.renderer(renderer, didApplyAnimationsAtTime: time)
            afterUpdates?()
        }
    }

    func testPresentationFramesKeepUniformBytesAndSubmissionOrderExact() throws {
        for batched in [false, true] {
            let f = fixture(capacity: 5, batched: batched)
            let renderer = SCNRenderer(device: try XCTUnwrap(MTLCreateSystemDefaultDevice()), options: nil)
            renderer.scene = f.scene
            let camera = SCNNode(); camera.camera = SCNCamera(); camera.camera?.usesOrthographicProjection = true
            camera.camera?.orthographicScale = 2.0
            camera.position = .init(0, 3, 2); camera.look(at: .init(0, BTTablePhysics.surfaceY, 0))
            f.scene.rootNode.addChildNode(camera); renderer.pointOfView = camera
            let probe = PresentationProbe(current: f.current, old: f.old)
            renderer.delegate = probe
            let ball = f.balls[0]
            func frame(_ time: Double) {
                _ = renderer.snapshot(atTime: time, with: CGSize(width: 64, height: 64), antialiasingMode: .none)
            }
            SCNTransaction.flush(); frame(0)
            f.assertSame("presentation/\(batched)/initial")
            let oldX = ball.position.x
            let destination = SCNVector3(0.55, ball.position.y, -0.2)
            var sampledPosition = SCNVector3Zero, sampledOpacity: CGFloat = 0, sampledHidden = false
            probe.afterUpdates = {
                sampledPosition = ball.presentation.worldPosition
                sampledOpacity = ball.presentation.opacity
                sampledHidden = ball.presentation.isHidden
            }
            probe.editOnOtherThread = {
                ball.position = destination
                ball.opacity = 0.4
                ball.isHidden = true
            }
            f.clearWrites(); frame(0.1)
            f.assertSame("presentation/\(batched)/uncommitted")
            XCTAssertEqual(sampledPosition.x, oldX, accuracy: 0.00001)
            XCTAssertFalse(sampledHidden)
            XCTAssertNotEqual(ball.position.x, sampledPosition.x)
            XCTAssertEqual(try f.uniform(at: 0).x, sampledPosition.x)
            XCTAssertEqual(try f.uniform(at: 0).w,
                MobileContactOcclusion.encodedOpacityScale * Float(sampledOpacity)
                    * min(1, max(0, (sampledPosition.y - BTTablePhysics.surfaceY) / AngleSceneCalculator.ballRadius)))
            SCNTransaction.flush(); f.clearWrites(); frame(0.2)
            f.assertSame("presentation/\(batched)/committed")
            XCTAssertEqual(try f.uniform(at: 0).w, 0)

            ball.isHidden = false; ball.opacity = 1
            SCNTransaction.flush(); frame(0.3)
            ball.runAction(.group([.move(to: .init(-0.5, ball.position.y, 0.2), duration: 0.4),
                                   .fadeOpacity(to: 0.3, duration: 0.4)]))
            var positions = Set<Float>()
            for index in 0...12 {
                SCNTransaction.flush(); f.clearWrites(); frame(1 + Double(index) / 30)
                f.assertSame("presentation/\(batched)/animation/\(index)")
                let value = try f.uniform(at: 0)
                XCTAssertEqual(value.x, sampledPosition.x)
                XCTAssertEqual(value.y, sampledPosition.z)
                positions.insert(value.x)
            }
            XCTAssertGreaterThan(positions.count, 2, "Observe real intermediate presentation positions")
            f.clearWrites(); frame(1.4)
            f.assertSame("presentation/\(batched)/same-time")
            XCTAssertTrue(f.currentLog.snapshot.isEmpty, "An unchanged presented frame must not republish uniforms")
            renderer.delegate = nil
        }
    }
}

// Frozen MobileContactOcclusion before the boolean dirty flag.
// Parent source SHA256: 6a95b84e4b34e0068bcbc34aee0265f72368f87c2c83d25d9e2719dd06383c56
// Only the class name/access level changed.
private final class FrozenContactOcclusion20261211: NSObject, SCNSceneRendererDelegate {
    static let encodedOpacityScale: Float = 0.85
    private var balls: [SCNNode]
    var capacity: Int { balls.count }
    private let ballLock = NSLock()
    private let materials: [SCNMaterial]
    private let surfaceY: Float
    private let radius = AngleSceneCalculator.ballRadius
    private var previous: [SIMD4<Float>]
    private let batchesUniforms: Bool

    static func uniformDeclarations(ballCount: Int, batched: Bool) -> String {
        let fields = (0..<((ballCount + 3) / 4)).map { "float4x4 contactGroup\($0);\n" }.joined()
        return batched ? "#pragma declaration\nstruct QiuJiContactUniforms {\n" + fields
            + "};\n#pragma arguments\nQiuJiContactUniforms contactUniforms;\n" : fields
    }

    convenience init(scene: AngleTrainingScene, batchesUniforms: Bool = true, trackedBalls: [SCNNode]? = nil) {
        var balls = trackedBalls ?? scene.allBallNodes.sorted { $0.key < $1.key }.map(\.value)
        if trackedBalls != nil {
            let capacity = ((balls.count + 15) / 16) * 16
            balls += (balls.count..<capacity).map { _ in SCNNode() }
        }
        self.init(tableNode: scene.tableNode, surfaceY: scene.surfaceY,
                  balls: balls, batchesUniforms: batchesUniforms)
    }

    /// A renderer-local copy tracks its own nodes/materials. The primary renderer
    /// must never replace an NSData shader argument while another renderer reads it.
    init(tableNode: SCNNode?, surfaceY: Float, balls: [SCNNode], batchesUniforms: Bool = true,
         installsShader: Bool = true) {
        self.batchesUniforms = batchesUniforms
        self.balls = balls
        self.surfaceY = surfaceY
        previous = Array(repeating: SIMD4<Float>(repeating: .nan), count: balls.count)
        var shader = "#pragma arguments\n"
        let railTexture = MobileTableRendering.railOcclusion
        if railTexture != nil { shader += "texture2d<float> bakedRailAO;\n" }
        // SceneKit binds each custom argument separately. Pack four balls per
        // matrix to stay below older simulator constant-buffer limits.
        shader += Self.uniformDeclarations(ballCount: balls.count, batched: batchesUniforms)
        shader += "#pragma body\nfloat3 contactWorld = (scn_frame.inverseViewTransform * float4(_surface.position, 1.0)).xyz;\nfloat contactVisibility = 1.0;\n"
        for i in balls.indices {
            shader += """
            float4 contactBall\(i) = \(batchesUniforms ? "contactUniforms." : "")contactGroup\(i / 4)[\(i % 4)];
            if (contactBall\(i).w > 0.0) {
                float2 offset = contactWorld.xz - contactBall\(i).xy;
                float inverseDistance = rsqrt(dot(offset, offset) + contactBall\(i).z * contactBall\(i).z);
                contactVisibility *= 1.0 - contactBall\(i).w * \(radius * radius) * contactBall\(i).z * inverseDistance * inverseDistance * inverseDistance;
            }

            """
        }
        shader += "_surface.ambientOcclusion = contactVisibility;"
        if railTexture != nil {
            let halfX = AngleSceneCalculator.innerLength / 2
            let halfZ = AngleSceneCalculator.innerWidth / 2
            // This is a bed-plane bake. The cushion top is a separate surface
            // ~37mm higher and must not receive the bed's visibility values.
            shader += """

            if (abs(contactWorld.y - \(surfaceY)) < 0.0005) {
                constexpr sampler railSampler(coord::normalized, address::clamp_to_edge, filter::linear);
                float2 railUV = (contactWorld.xz + float2(\(halfX), \(halfZ))) / float2(\(2 * halfX), \(2 * halfZ));
                _surface.ambientOcclusion *= bakedRailAO.sample(railSampler, railUV).r;
            }
            """
        }
        // Reuse the already sampled fiber signal: S74's moderate contrast
        // adds cloth color variation without another texture or texture read.
        // This is an art-directed correlation, not a measured fabric BRDF.
        shader += """

        float clothFiber = clamp(1.0 + 4.0 * (_surface.roughness - 0.8), 0.5, 1.5);
        _surface.diffuse.rgb *= clothFiber;
        """
        var targets: [SCNMaterial] = []
        tableNode?.enumerateChildNodes { node, _ in
            for material in node.geometry?.materials ?? [] where material.name == "TaiNi" {
                if installsShader {
                    var modifiers = material.shaderModifiers ?? [:]
                    modifiers[.surface] = shader
                    material.shaderModifiers = modifiers
                    if let railTexture {
                        material.setValue(SCNMaterialProperty(contents: railTexture), forKey: "bakedRailAO")
                    }
                }
                targets.append(material)
            }
        }
        materials = targets
        super.init()
        update(usePresentation: false)
    }

    #if DEBUG
    /// Optional diagnostic; nil during normal application use.
    var didRenderFrame: (() -> Void)?
    func renderer(_ renderer: SCNSceneRenderer, didRenderScene scene: SCNScene, atTime time: TimeInterval) {
        didRenderFrame?()
    }
    #endif

    func renderer(_ renderer: SCNSceneRenderer, didApplyAnimationsAtTime time: TimeInterval) {
        update(usePresentation: true)
    }

    /// Used inside the clone reconciliation transaction; that scene has no actions.
    func updateClonedPositions() { update(usePresentation: false) }

    /// Keep the existing shader capacity while rebinding its slots to user-owned balls.
    /// Render callbacks and editor changes may arrive on different threads.
    @discardableResult
    func trackBallInstances(_ nodes: [SCNNode]) -> Bool {
        ballLock.lock(); defer { ballLock.unlock() }
        guard nodes.count <= balls.count else { return false }
        let emptySlots = (nodes.count..<balls.count).map { _ in SCNNode() }
        balls = nodes + emptySlots
        previous = Array(repeating: SIMD4<Float>(repeating: .nan), count: balls.count)
        return true
    }

    private func update(usePresentation: Bool) {
        ballLock.lock(); defer { ballLock.unlock() }
        // Renderer callbacks already run in the frame's transaction. A nested
        // explicit transaction delays these uniforms by one frame (FL-076).
        var changedGroups = Set<Int>()
        for (i, node) in balls.enumerated() {
            let rendered = usePresentation ? node.presentation : node
            let p = rendered.worldPosition
            let h = p.y - surfaceY
            // Visibility, position and opacity must describe the same rendered
            // frame. A palette reveal can update the model before its new pose
            // reaches presentation, otherwise casting a shadow at the old pose.
            let weight: Float = rendered.isHidden || node.parent == nil ? 0
                : Self.encodedOpacityScale * Float(rendered.opacity) * min(1, max(0, h / radius))
            let value = SIMD4(p.x, p.z, max(radius, h), weight)
            guard value != previous[i] else { continue }
            previous[i] = value
            changedGroups.insert(i / 4)
        }
        if batchesUniforms {
            guard !changedGroups.isEmpty else { return }
            // One immutable struct update keeps all groups in the same frame and
            // reduces per-material KVC/buffer bindings without changing ball data.
            var values = previous
            while values.count % 4 != 0 { values.append(.zero) }
            let data = values.withUnsafeBytes { Data($0) }
            for material in materials { material.setValue(data as NSData, forKey: "contactUniforms") }
            return
        }
        for group in 0..<((balls.count + 3) / 4) where changedGroups.contains(group) {
            let base = group * 4
            func column(_ offset: Int) -> SIMD4<Float> {
                base + offset < previous.count ? previous[base + offset] : .zero
            }
            let matrix = simd_float4x4(columns: (column(0), column(1), column(2), column(3)))
            let uniform = NSValue(scnMatrix4: SCNMatrix4(matrix))
            for material in materials { material.setValue(uniform, forKey: "contactGroup\(group)") }
        }
    }
}
