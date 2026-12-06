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
