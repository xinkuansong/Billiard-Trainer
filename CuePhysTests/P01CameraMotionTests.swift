import XCTest
import SceneKit
import UIKit
import simd
@testable import CuePhys

final class P01CameraMotionTests: XCTestCase {
    private var layout: P01CameraMotion.Layout {
        .init(viewport:.init(874,402),insets:.init(128,42,128,18),surfaceY:0.8,
              tableHalfExtents:.init(1.405481,0.7775),roomHalfExtents:.init(3.65,2.65),ceilingY:3.6,ballRadius:0.028575)
    }
    private func shot(x:Float=0,z:Float=0,yaw:Float=0,side:Float=0) -> P01CameraMotion.Shot {
        let aim=SIMD3<Float>(cos(yaw),0,sin(yaw)),cue=SIMD3<Float>(x,0.828575,z)
        return .init(cue:cue,strike:cue+SIMD3(-aim.z,0,aim.x)*side,aim:aim,elevation:0.05)
    }
    func testPocketPreviewFromOrbitAndCloth() throws {
        let target = SIMD3<Float>(0.2, 0.828575, -0.12)
        for cloth in [false, true] {
            var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
            let anchor = cloth ? SIMD3<Float>(0.12, target.y, 0.1) : c.shot.cue
            if cloth { XCTAssertTrue(c.observeCloth(.init(anchor.x, layout.surfaceY, anchor.z), animated: false)) }
            c.pan(.init(150, 0))
            c.pan(.init(0, 40))
            c.pinch(1.25, preservingPitch: true)
            let home = c.snapshot()
            for pocket in [SIMD3<Float>(0, 0.8, -0.676), .init(1.30, 0.8, 0.66), .init(-1.30, 0.8, -0.66)] {
                var view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: true))
                XCTAssertEqual(view.pose, home.pose)
                for _ in 0..<240 {
                    view.advance(1 / 120)
                    XCTAssertTrue(layout.legalEye(view.pose.eye))
                    XCTAssertEqual(view.pose.eye.y, home.pose.eye.y)
                }
                XCTAssertFalse(view.moving)
                let pose = view.pose
                let back = pose.eye - target
                let forward = simd_normalize(SIMD2(pocket.x - target.x, pocket.z - target.z))
                XCTAssertEqual(simd_dot(forward, simd_normalize(SIMD2(back.x, back.z))), -1, accuracy: 0.00001)
                XCTAssertEqual(back.y, home.pose.eye.y - target.y, accuracy: 0.00001)
                XCTAssertEqual(pose.verticalFOV, home.pose.verticalFOV)
                let outside = simd_max(simd_abs(SIMD2(pose.eye.x, pose.eye.z)) - layout.tableHalfExtents, .zero)
                XCTAssertEqual(simd_length(outside), 0.8, accuracy: 0.00002)
                let screen = try XCTUnwrap(pose.project(target, layout: layout))
                XCTAssertEqual(screen.x, 0.5, accuracy: 0.00001)
                XCTAssertEqual(screen.y, 0.67, accuracy: 0.00001)
                view.advance(3)
                XCTAssertEqual(view.pose, pose)
                view.setHeld(false, animated: true)
                view.advance(3)
                XCTAssertTrue(view.finished)
                XCTAssertEqual(view.pose, home.pose)
                XCTAssertEqual(c.state, home.state)
                XCTAssertEqual(c.shot, home.shot)
            }
        }
    }

    func testPocketPreviewEarlyReleaseAndRepress() throws {
        let c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        let target = SIMD3<Float>(0.6, 0.828575, 0.1)
        var view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target,
            pocket: .init(-1.3, 0.8, 0.66), animated: true))
        view.advance(0.24)
        let partial = view.pose
        XCTAssertNotEqual(partial, c.pose)
        view.setHeld(false, animated: true)
        XCTAssertEqual(view.pose, partial)
        view.advance(0.10)
        let returning = view.pose
        XCTAssertLessThan(simd_distance(returning.eye, c.pose.eye), simd_distance(partial.eye, c.pose.eye))
        view.setHeld(true, animated: true)
        XCTAssertEqual(view.pose, returning)
        view.advance(3)
        view.setHeld(false, animated: false)
        XCTAssertEqual(view.pose, c.pose)
        XCTAssertTrue(view.finished)
    }

    func testPocketPreviewEligibilityAndEyeHeight() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true,
                                             followsCueElevation: true))
        let target = SIMD3<Float>(0.6, 0.828575, 0.1)
        let pocket = SIMD3<Float>(0, 0.8, 0.676)
        let view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: false))
        XCTAssertGreaterThan(c.pose.eye.y, layout.surfaceY + c.state.height)
        XCTAssertEqual(view.pose.eye.y, c.pose.eye.y)
        XCTAssertNil(P01CameraMotion.PocketPreview(from: c, target: target, pocket: target, animated: true))
        XCTAssertTrue(c.select(.overview, animated: false))
        XCTAssertNil(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: true))
    }

    func testPocketPreviewFirstPersonReturnsToTurnedAndDolliedEye() throws {
        let target = SIMD3<Float>(1.239, 0.828575, 0.60)
        let pocket = SIMD3<Float>(1.312, 0.8, 0.677)
        for yaw: Float in [0.45, .pi] {
            var c = try XCTUnwrap(P01CameraMotion(shot: shot(yaw: yaw, side: 0.012), layout: layout,
                                                 anchoredTransitions: true))
            XCTAssertTrue(c.select(.firstPerson, animated: false))
            c.pinch(1.4)
            c.pan(.init(60, 0))
            let home = c.snapshot()
            XCTAssertGreaterThan(try XCTUnwrap(home.state.firstPersonDolly), 0)
            XCTAssertNotEqual(home.state.headYaw, 0)
            var view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: true))
            XCTAssertEqual(view.pose, home.pose)
            func advance(_ frames: Int) {
                for _ in 0..<frames {
                    view.advance(1 / 120)
                    XCTAssertEqual(view.pose.eye.y, home.pose.eye.y)
                    XCTAssertEqual(view.pose.verticalFOV, home.pose.verticalFOV)
                    XCTAssertTrue(layout.legalEye(view.pose.eye))
                }
            }
            advance(12)
            let partial = view.pose
            view.setHeld(false, animated: true)
            XCTAssertEqual(view.pose, partial)
            advance(4)
            view.setHeld(true, animated: true)
            advance(360)
            XCTAssertFalse(view.moving)
            XCTAssertEqual(try XCTUnwrap(view.pose.project(target, layout: layout)).x, 0.5, accuracy: 0.00001)
            XCTAssertEqual(try XCTUnwrap(view.pose.project(pocket, layout: layout)).x, 0.5, accuracy: 0.00001)
            let outside = simd_max(simd_abs(SIMD2(view.pose.eye.x, view.pose.eye.z)) - layout.tableHalfExtents, .zero)
            XCTAssertEqual(simd_length(outside), 0.8, accuracy: 0.00002)
            view.setHeld(false, animated: true)
            advance(360)
            XCTAssertTrue(view.finished)
            XCTAssertEqual(view.pose, home.pose)
            XCTAssertEqual(c.state, home.state)
            XCTAssertEqual(c.shot, home.shot)
            XCTAssertEqual(c.snapshot().headBase, home.headBase)
        }
    }

    func testPocketPreviewLongPotFromHighNearView() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        c.pan(.init(0, 800))
        let target = SIMD3<Float>(-1.1, 0.828575, -0.4)
        let pocket = SIMD3<Float>(1.3, 0.8, 0.66)
        let home = c.pose
        var view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: false))
        let near = try XCTUnwrap(view.pose.project(target, layout: layout))
        let far = try XCTUnwrap(view.pose.project(pocket, layout: layout))
        XCTAssertGreaterThan(far.y * layout.viewport.y, layout.insets.y)
        XCTAssertLessThan(near.y * layout.viewport.y, layout.viewport.y - layout.insets.w)
        XCTAssertGreaterThan(near.y, far.y)
        XCTAssertEqual(view.pose.eye.y, home.eye.y)
        XCTAssertEqual(view.pose.verticalFOV, home.verticalFOV)
        view.setHeld(false, animated: true)
        view.advance(3)
        XCTAssertEqual(view.pose, home)
    }

    func testPocketPreviewRailStations() throws {
        let target = SIMD3<Float>(0, 0.828575, 0)
        let c = try XCTUnwrap(P01CameraMotion(shot: shot(x: -0.35), layout: layout, anchoredTransitions: true))
        let half = layout.tableHalfExtents
        // The ray through a corner must meet the quarter-circle, not an expanded rectangle.
        for sign: Float in [-1, 1] {
            for slope: Float in [-1, 1] {
                let corner = SIMD2(sign * half.x, slope * half.y)
                let direction = simd_normalize(corner)
                let cases: [(SIMD2<Float>, SIMD2<Float>)] = [
                    (.init(sign, 0), .init(sign * (half.x + 0.8), 0)),
                    (.init(0, slope), .init(0, slope * (half.y + 0.8))),
                    (direction, corner + direction * 0.8)
                ]
                for (ray, expected) in cases {
                    let pocket = SIMD3<Float>(-ray.x, 0.8, -ray.y)
                    let view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: false))
                    XCTAssertEqual(view.pose.eye.x, expected.x, accuracy: 0.00002)
                    XCTAssertEqual(view.pose.eye.z, expected.y, accuracy: 0.00002)
                    XCTAssertEqual(view.pose.eye.y, c.pose.eye.y)
                }
            }
        }
        // Zoom changes the original camera, not where the observer stands.
        var zoomed = c
        zoomed.pinch(1.6, preservingPitch: true)
        let pocket = SIMD3<Float>(1.31, 0.8, 0.676)
        let a = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: false))
        let b = try XCTUnwrap(P01CameraMotion.PocketPreview(from: zoomed, target: target, pocket: pocket, animated: false))
        XCTAssertNotEqual(c.pose.eye, zoomed.pose.eye)
        XCTAssertEqual(a.pose.eye.x, b.pose.eye.x, accuracy: 0.00002)
        XCTAssertEqual(a.pose.eye.z, b.pose.eye.z, accuracy: 0.00002)
    }

    func testPocketPreviewObjectOrbitAndReturn() throws {
        let c = try XCTUnwrap(P01CameraMotion(shot: shot(x: -0.45), layout: layout, anchoredTransitions: true))
        let target = SIMD3<Float>(0.55, 0.828575, 0.08)
        let pocket = SIMD3<Float>(0, 0.8, 0.676)
        var view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: true))
        let start = c.pose.eye - target
        let projected = try XCTUnwrap(c.pose.project(target, layout: layout))
        let bearing = atan2(start.z, start.x)
        let angle = P01CameraMotion.angleDelta(bearing, atan2(target.z - pocket.z, target.x - pocket.x))
        var last: Float = 0
        for _ in 0..<240 {
            view.advance(1 / 120)
            let now = view.pose.eye - target
            let fraction = P01CameraMotion.angleDelta(bearing, atan2(now.z, now.x)) / angle
            XCTAssertGreaterThanOrEqual(fraction, last - 0.00001)
            last = fraction
            let screen = try XCTUnwrap(view.pose.project(target, layout: layout))
            XCTAssertEqual(screen.x, projected.x + (0.5 - projected.x) * fraction, accuracy: 0.00002)
        }
        XCTAssertEqual(last, 1, accuracy: 0.00001)
        view.setHeld(false, animated: true)
        view.advance(2)
        XCTAssertEqual(view.pose, c.pose)
    }

    func testPocketPreviewNearRailAndPocket() throws {
        let c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        for x: Float in [-1.239, 1.239] {
            let target = SIMD3<Float>(x, 0.828575, x.sign == .minus ? -0.60 : 0.60)
            let pocket = SIMD3<Float>(1.312, 0.8, 0.677)
            let view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: false))
            let ball = try XCTUnwrap(view.pose.project(target, layout: layout))
            let mouth = try XCTUnwrap(view.pose.project(pocket, layout: layout))
            XCTAssertEqual(ball.x, 0.5, accuracy: 0.00001)
            XCTAssertEqual(mouth.x, 0.5, accuracy: 0.00001)
            XCTAssertLessThan(max(ball.y, mouth.y) * layout.viewport.y, layout.viewport.y - layout.insets.w)
            XCTAssertGreaterThan(min(ball.y, mouth.y) * layout.viewport.y, layout.insets.y)
            let eye = view.pose.eye
            XCTAssertEqual(eye.y, c.pose.eye.y)
            XCTAssertEqual(view.pose.verticalFOV, c.pose.verticalFOV)
            let distance = hypot(eye.x - target.x, eye.z - target.z)
            let center = atan2(target.y - eye.y, distance)
            let halfBall = asin(layout.ballRadius / simd_distance(eye, target))
            let entry = atan2(pocket.y - eye.y, hypot(eye.x - pocket.x, eye.z - pocket.z))
            if x > 0 {
                // From the opposite rail the entry point is behind the ball.
                XCTAssertLessThan(abs(entry - center), halfBall)
            } else {
                XCTAssertGreaterThan(entry, center + halfBall)
            }
            XCTAssertTrue(layout.legalEye(view.pose.eye))
            let outside = simd_max(simd_abs(SIMD2(view.pose.eye.x, view.pose.eye.z)) - layout.tableHalfExtents, .zero)
            XCTAssertEqual(simd_length(outside), 0.8, accuracy: 0.00002)
        }
    }

    func testPocketPreviewHangerKeepsHeightThroughoutTurnAndReturn() throws {
        let target = SIMD3<Float>(1.239, 0.828575, 0.60)
        let pocket = SIMD3<Float>(1.312, 0.8, 0.677)
        for dy: Float in [-800, 0, 800] {
            var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
            c.pan(.init(0, dy))
            let home = c.pose
            var view = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: true))
            func advance(_ frames: Int) {
                for _ in 0..<frames {
                    view.advance(1 / 120)
                    XCTAssertEqual(view.pose.eye.y, home.eye.y)
                    XCTAssertEqual(view.pose.verticalFOV, home.verticalFOV)
                }
            }
            advance(12)
            view.setHeld(false, animated: true)
            advance(4)
            view.setHeld(true, animated: true)
            advance(360)
            XCTAssertFalse(view.moving)
            XCTAssertNotEqual(view.pose.pitch, home.pitch)
            view.setHeld(false, animated: true)
            advance(360)
            XCTAssertTrue(view.finished)
            XCTAssertEqual(view.pose, home)
        }
    }

    func testLookClockAndEndpoints() throws {
        let c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        let target = c.shot.cue
        let pocket = SIMD3<Float>(0.35, 0.8, 0.35 * sqrt(3))
        var instant = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket, animated: false))
        var trial = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket,
                                                               animated: true))
        for entering in [true, false] {
            trial.setHeld(entering, animated: true)
            XCTAssertEqual(trial.pose, entering ? c.pose : instant.pose)
            instant.setHeld(entering, animated: false)
            var frames = 0
            let start = trial.pose.yaw
            var previous = start
            let seconds = entering ? 1.025 : 0.95
            while trial.moving && frames < 2400 {
                trial.advance(0.001); frames += 1
                XCTAssertEqual(trial.pose.eye.y, c.pose.eye.y)
                XCTAssertEqual(trial.pose.verticalFOV, c.pose.verticalFOV)
                let yaw = trial.pose.yaw
                XCTAssertLessThan(abs(yaw - previous), 0.00211)
                previous = yaw
                if frames == Int(seconds * 500) {
                    XCTAssertEqual(abs(yaw - start) / (.pi / 3), entering ? 0.54 : 0.47, accuracy: 0.003)
                }
            }
            XCTAssertEqual(Double(frames) / 1000, seconds, accuracy: 0.002)
            XCTAssertEqual(trial.pose, instant.pose)
        }
        XCTAssertEqual(trial.pose, c.pose)
    }

    func testLookReversalVelocityAndCancellation() throws {
        for first in [true, false] {
            var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
            if first { XCTAssertTrue(c.select(.firstPerson, animated: false)) }
            for target in [SIMD3<Float>(0.4, 0.828575, 0.05), .init(-1.18, 0.828575, 0.54)] {
                let pocket = SIMD3<Float>(0, 0.8, -0.676)
                var v = try XCTUnwrap(P01CameraMotion.PocketPreview(from: c, target: target, pocket: pocket,
                                                                    animated: true))
                v.advance(0.42)
                let before = v.pose.eye
                v.advance(0.001)
                let current = v.pose
                v.setHeld(false, animated: true)
                XCTAssertEqual(current, v.pose)
                v.advance(0.001)
                XCTAssertLessThan(simd_distance(v.pose.eye - current.eye, current.eye - before), 0.00006)
                for i in 0..<12 {
                    v.advance(0.021)
                    let prior = v.pose
                    v.setHeld(i.isMultiple(of: 2), animated: true)
                    XCTAssertEqual(prior, v.pose)
                }
                v.advance(3)
                XCTAssertTrue(v.finished)
                XCTAssertEqual(v.pose, c.pose)
                v.setHeld(true, animated: true)
                v.advance(0.14)
                v.setHeld(false, animated: false)
                XCTAssertEqual(v.pose, c.pose)
                XCTAssertTrue(v.finished)
            }
        }
    }

    @MainActor func testPocketPreviewSubjectRequiresVisibleCurrentBall() throws {
        let node = SCNNode()
        XCTAssertNil(PocketPreviewLine(node: nil, pocketIndex: 0))
        for index in [-1, 6] { XCTAssertNil(PocketPreviewLine(node: node, pocketIndex: index)) }
        let original = try XCTUnwrap(PocketPreviewLine(node: node, pocketIndex: 0))
        XCTAssertNotEqual(original, PocketPreviewLine(node: SCNNode(), pocketIndex: 0))
        XCTAssertNotEqual(original, PocketPreviewLine(node: node, pocketIndex: 5))
        node.position.x = 0.5
        XCTAssertNotEqual(original, PocketPreviewLine(node: node, pocketIndex: 0))
        node.isHidden = true
        XCTAssertNil(PocketPreviewLine(node: node, pocketIndex: 0))
    }

    func testPocketPreviewPageSlotsAndLegacyLayout() throws {
        let id = "camera.pocketPreview"
        let supported: Set<TablePreferencePage> = [
            .dailyClearance, .freePlay, .shotSimulation, .snakePractice, .multiBallPractice3D,
            .composer, .drillTryout, .customFormationPractice, .silu, .planThree,
            .pocketTolerance, .angleDynamic, .separationAngleAtlas, .cushionEnglishAtlas,
            .sceneAiming3D, .aimPointScene3D, .accuracy3D, .separationPractice3D,
            .kBallPractice3D, .twoBallPractice3D, .threeBallPractice3D
        ]
        let questions: Set<TablePreferencePage> = [
            .sceneAiming3D, .aimPointScene3D, .accuracy3D, .separationPractice3D,
            .kBallPractice3D, .twoBallPractice3D, .threeBallPractice3D
        ]
        for page in TablePreferencePage.allCases {
            XCTAssertEqual(page.pocketPreviewPolicy == .question, questions.contains(page), page.rawValue)
            XCTAssertEqual(page.supportsPocketPreview, supported.contains(page), page.rawValue)
            XCTAssertEqual(FreeControlCatalog.ids(page: page, mode: .threeD).contains(id),
                           supported.contains(page) && page != .pocketTolerance, page.rawValue)
            XCTAssertFalse(FreeControlCatalog.ids(page: page, mode: .twoD).contains(id), page.rawValue)
        }
        let keys = ["camera.temporaryTopDown", id, "camera.thirdPerson", "camera.firstPerson"]
        let frames = Dictionary(uniqueKeysWithValues: keys.enumerated().map { i, key in
            (key, CGRect(x: 500, y: 50 + i * 48, width: 44, height: 44))
        })
        let old = [keys[0]: FreeControlPlacement(x: 0.7, y: 120.0 / 375)]
        let result = FreeCameraColumnLayout.ordered(old, frames: frames, window: .init(width: 667, height: 375))
        for (i, key) in keys.enumerated() {
            XCTAssertEqual(try XCTUnwrap(result[key]).y * 375, Double(72 + 48 * i), accuracy: 0.001)
        }
    }

    func testClothHorizontalTurnMatchesThirdPersonAroundVirtualCue() throws {
        for point: SIMD2<Float> in [.zero, .init(1.2, 0.57), .init(-1.2, 0), .init(0, -0.57)] {
            var c = try XCTUnwrap(P01CameraMotion(shot: shot(yaw: 0.7), layout: layout, anchoredTransitions: true))
            XCTAssertTrue(c.observeCloth(.init(point.x, layout.surfaceY, point.y), animated: false))
            for scale: Float in [1, 1.6, 0.5] {
                if scale != 1 { c.pinch(scale, preservingPitch: true); c.pan(.init(0, 45)) }
                let start = c.pose
                let radius = hypot(start.eye.x - point.x, start.eye.z - point.y)
                let cue = SIMD3(point.x, layout.surfaceY + layout.ballRadius, point.y)
                let anchor = try XCTUnwrap(start.project(cue, layout: layout))
                var real = try XCTUnwrap(P01CameraMotion(shot: shot(x: point.x, z: point.y, yaw: 0.7),
                                                         layout: layout, anchoredTransitions: true))
                for i in 1...720 {
                    let dx = (i <= 360 ? Float.pi : -Float.pi) / 180 / P01CameraMotion.panRadiansPerPoint
                    c.pan(.init(dx, 0))
                    real.pan(.init(dx, 0))
                    XCTAssertTrue(layout.legalEye(c.pose.eye))
                    XCTAssertEqual(P01CameraMotion.angleDelta(real.pose.yaw, c.pose.yaw), 0, accuracy: 0.0001)
                    XCTAssertEqual(hypot(c.pose.eye.x - point.x, c.pose.eye.z - point.y), radius, accuracy: 0.00001)
                    XCTAssertEqual(c.pose.eye.y, start.eye.y)
                    XCTAssertEqual(c.pose.pitch, start.pitch, accuracy: 0.00001)
                    XCTAssertEqual(c.pose.verticalFOV, start.verticalFOV)
                    let projected = try XCTUnwrap(c.pose.project(cue, layout: layout))
                    XCTAssertLessThan(simd_distance(anchor, projected), 0.00001)
                }
                XCTAssertLessThan(simd_distance(c.pose.eye, start.eye), 0.0001)
            }
        }
    }

    func testClothTrackFullCircleAndProjection() throws {
        for gap: Float in [0.24, 0.8, 1.7] {
            let track = P01CameraMotion.RailTrack(half: layout.tableHalfExtents, gap: gap)
            for point: SIMD2<Float> in [.zero, .init(1.2, 0.57), .init(-1.2, 0), .init(0, -0.57)] {
                for degree in 0..<360 {
                    let yaw = Float(degree) * .pi / 180
                    let eye = track.intersection(point, yaw: yaw)
                    let dx = max(0, abs(eye.x) - layout.tableHalfExtents.x)
                    let dz = max(0, abs(eye.y) - layout.tableHalfExtents.y)
                    XCTAssertEqual(hypot(dx, dz), gap, accuracy: 0.00001)
                    XCTAssertLessThan(simd_distance(track.eye(at: track.station(eye)), eye), 0.00001)
                    let camera = P01CameraMotion.ClothObservation(point: point, gap: gap, yaw: yaw,
                        height: 0.65, fov: 32, turnSign: 1)
                    let pose = try XCTUnwrap(camera.camera(layout))
                    let b = SIMD3(point.x, layout.surfaceY + layout.ballRadius, point.y)
                    let screen = try XCTUnwrap(pose.project(b, layout: layout))
                    XCTAssertEqual(screen.x, 0.5, accuracy: 0.00001)
                    XCTAssertEqual(screen.y, 0.67, accuracy: 0.00001)
                }
            }
        }
    }

    func testClothDiagonalEntryAndResetHaveOneProgress() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        for side: Float in [0.46, -0.39] {
            XCTAssertTrue(c.select(.thirdPerson, animated: false))
            let origin = c.pose
            let start = c.time
            XCTAssertTrue(c.observeCloth(.init(0.2, layout.surfaceY, side), animated: true))
            let motion = try XCTUnwrap(c.snapshot().motion)
            let end = try XCTUnwrap(motion.fixedTarget)
            let delta = end.eye - origin.eye
            XCTAssertGreaterThan(abs(delta.x), 0.1)
            XCTAssertGreaterThan(abs(delta.z), 0.1)
            for frame in 1...60 {
                let now = start + motion.duration * Double(frame) / 60
                c.advance(to: now)
                let progress = motion.blend(at: now)
                XCTAssertEqual((c.pose.eye.x - origin.eye.x) / delta.x, progress, accuracy: 0.00001)
                XCTAssertEqual((c.pose.eye.z - origin.eye.z) / delta.z, progress, accuracy: 0.00001)
                XCTAssertEqual(P01CameraMotion.angleDelta(origin.yaw, c.pose.yaw), 0, accuracy: 0.00001)
                XCTAssertEqual(c.pose.pitch, origin.pitch + (end.pitch - origin.pitch) * progress, accuracy: 0.00001)
            }
        }
    }

    func testClothCornerEntryFromTableAndWallKeepsClearance() throws {
        for gap: Float in [0.24, 0.8, 1.70] {
            let track = P01CameraMotion.RailTrack(half: layout.tableHalfExtents, gap: gap)
            for from: SIMD2<Float> in [.init(0.24, 0.51), .init(1.7, 0.69), .init(3.649, 2.649), .init(-2.46, 2.649)] {
                for i in 0..<16 {
                    let end = track.eye(at: Float(i) * track.quarter / 4)
                    let walk = P01CameraMotion.Walk(track: track, from: from, to: end, turnSign: 1)
                    var outside = track.distance(from) > 0
                    var previous = from
                    for frame in 0...240 {
                        let eye = walk.eye(from: from, blend: Float(frame) / 240)
                        XCTAssertTrue(layout.legalEye(.init(eye.x, layout.surfaceY + 0.6, eye.y)))
                        if outside { XCTAssertGreaterThan(track.distance(eye), 0) }
                        outside = track.distance(eye) > 0
                        if frame == 0 { XCTAssertLessThan(simd_distance(eye, from), 0.00001) }
                        previous = eye
                    }
                    XCTAssertLessThan(simd_distance(previous, end), 0.00001)
                }
            }
        }
    }

    func testClothWalkCentreAndRetarget() throws {
        try verifyClothRetarget(fixedOrbit: true)
        try verifyClothRetarget(fixedOrbit: false)
    }

    private func verifyClothRetarget(fixedOrbit: Bool) throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout))
        let initial = c.pose
        for x: Float in [0, -0.01, 0.01] {
            XCTAssertTrue(c.observeCloth(.init(x, layout.surfaceY, 0), animated: false, fixedOrbit: fixedOrbit))
            XCTAssertGreaterThan(simd_dot(initial.forward, c.pose.forward), 0.995)
        }
        c.pinch(1.6)
        c.pan(.init(480, 12))
        let rotated = c.pose
        XCTAssertGreaterThan(abs(P01CameraMotion.angleDelta(initial.yaw, rotated.yaw)), 0.6)
        var crossedCorner = false
        for xz: SIMD2<Float> in [.init(1.1, 0), .init(0, -0.5), .init(0, 0.5), .init(-1, 0.5)] {
            XCTAssertTrue(c.observeCloth(.init(xz.x, layout.surfaceY, xz.y), animated: true, fixedOrbit: fixedOrbit))
            let start = c.time
            for i in 1...450 {
                let old = c.pose.eye
                c.advance(to: start + Double(i) / 120)
                let eye = c.pose.eye
                XCTAssertTrue(layout.legalEye(eye))
                crossedCorner = crossedCorner || (abs(eye.x) > layout.tableHalfExtents.x && abs(eye.z) > layout.tableHalfExtents.y)
                XCTAssertEqual(P01CameraMotion.angleDelta(rotated.yaw, c.pose.yaw), 0, accuracy: 0.00001)
                XCTAssertEqual(eye.y, rotated.eye.y, accuracy: 0.00001)
                XCTAssertEqual(c.pose.verticalFOV, rotated.verticalFOV)
                XCTAssertLessThan(simd_distance(old, eye), 0.027)
                if !fixedOrbit {
                    XCTAssertEqual(hypot(max(0, abs(eye.x) - layout.tableHalfExtents.x),
                                         max(0, abs(eye.z) - layout.tableHalfExtents.y)), 0.5, accuracy: 0.00001)
                }
            }
            XCTAssertFalse(c.hasPendingMotion)
            let end = SIMD2(c.pose.eye.x, c.pose.eye.z)
            let gap = simd_length(simd_max(simd_abs(end) - layout.tableHalfExtents, .zero))
            let limit = min(layout.roomHalfExtents.x - abs(xz.x), layout.roomHalfExtents.y - abs(xz.y)) - 0.001
            if fixedOrbit && gap < 0.5 - 0.00001 {
                XCTAssertEqual(simd_distance(end, xz), limit, accuracy: 0.00001)
            } else {
                XCTAssertEqual(gap, 0.5, accuracy: 0.00001)
            }
            let cue = SIMD3(xz.x, layout.surfaceY + layout.ballRadius, xz.y)
            let projected = try XCTUnwrap(c.pose.project(cue, layout: layout))
            XCTAssertEqual(projected.x, 0.5, accuracy: 0.00001)
            XCTAssertEqual(projected.y, 0.67, accuracy: 0.00001)
        }
        XCTAssertTrue(crossedCorner)
    }

    func testClothFirstTapAndDepthOnlyRetargetKeepHeading() throws {
        for yaw: Float in [0, .pi / 2, .pi, -.pi + 0.001] {
            // Isolate depth-only targeting from the whole-circle wall limit.
            var spacious = layout
            spacious.roomHalfExtents = .init(4, 4)
            var c = try XCTUnwrap(P01CameraMotion(shot: shot(yaw: yaw), layout: spacious))
            let initial = c.pose
            let a = SIMD3<Float>(0.35, layout.surfaceY, -0.23)
            XCTAssertTrue(c.observeCloth(a, animated: false))
            XCTAssertEqual(P01CameraMotion.angleDelta(initial.yaw, c.pose.yaw), 0, accuracy: 0.00001)
            let first = c.pose
            let b = a + SIMD3(cos(first.yaw), 0, sin(first.yaw)) * 0.25
            XCTAssertTrue(c.observeCloth(b, animated: true))
            XCTAssertTrue(c.hasPendingMotion)
            for i in 1...60 {
                c.advance(to: Double(i) / 120)
                XCTAssertLessThan(simd_distance(first.eye, c.pose.eye), 0.00001)
                XCTAssertEqual(P01CameraMotion.angleDelta(first.yaw, c.pose.yaw), 0, accuracy: 0.00001)
            }
            XCTAssertFalse(c.hasPendingMotion)
            XCTAssertNotEqual(first.pitch, c.pose.pitch, accuracy: 0.0001)
        }
    }

    func testClothWallLimitedRetargetAndLegacyRecording() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout))
        let p = SIMD3<Float>(0.35, layout.surfaceY, -0.23)
        let heading = c.pose.yaw
        XCTAssertTrue(c.observeCloth(p, animated: true))
        c.advance(to: 5)
        let radius = layout.roomHalfExtents.y - abs(p.z) - 0.001
        XCTAssertEqual(hypot(c.pose.eye.x - p.x, c.pose.eye.z - p.z), radius, accuracy: 0.00001)
        XCTAssertEqual(P01CameraMotion.angleDelta(heading, c.pose.yaw), 0, accuracy: 0.00001)
        c.pinch(0.5)
        XCTAssertEqual(hypot(c.pose.eye.x - p.x, c.pose.eye.z - p.z), radius, accuracy: 0.00001)
        c.pinch(1.01)
        XCTAssertLessThan(hypot(c.pose.eye.x - p.x, c.pose.eye.z - p.z), radius)
        let saved = try JSONDecoder().decode(P01CameraMotion.Snapshot.self, from: JSONEncoder().encode(c.snapshot()))
        let before = c.pose
        c.pan(.init(130, 0))
        XCTAssertTrue(c.restore(saved))
        XCTAssertEqual(c.pose, before)
        c.pan(.init(750, 0))
        XCTAssertEqual(simd_distance(before.eye, p), simd_distance(c.pose.eye, p), accuracy: 0.00001)

        var legacy = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout))
        let tap = P01CameraMotion.Input(time: 0, kind: .observeCloth, animated: false, point: p, fixedClothOrbit: nil)
        legacy.apply(try JSONDecoder().decode(P01CameraMotion.Input.self, from: JSONEncoder().encode(tap)))
        XCTAssertNil(try XCTUnwrap(legacy.state.cloth).orbitRadius)
        for _ in 0..<36 {
            legacy.pan(.init(110, 0))
            let eye = SIMD2(legacy.pose.eye.x, legacy.pose.eye.z)
            XCTAssertEqual(simd_length(simd_max(simd_abs(eye) - layout.tableHalfExtents, .zero)), 0.8, accuracy: 0.00001)
        }
    }

    func testClothRetargetAfterOrbitAboveTableAndNearCornerKeepsWalkingSpeed() throws {
        for steps in [1, 32] {
            var c = try XCTUnwrap(P01CameraMotion(shot: shot(yaw: .pi), layout: layout, anchoredTransitions: true))
            XCTAssertTrue(c.observeCloth(.init(-1.25, layout.surfaceY, -0.62), animated: false))
            c.pinch(0.25, preservingPitch: true)
            for _ in 0..<steps { c.pan(.init(Float.pi / 36 / P01CameraMotion.panRadiansPerPoint, 0)) }
            let to = steps == 1 ? SIMD3<Float>(-1.25, layout.surfaceY, 0.62) : .init(1.25, layout.surfaceY, 0)
            XCTAssertTrue(c.observeCloth(to, animated: true))
            let move = try XCTUnwrap(c.snapshot().motion)
            let frames = Int(ceil(move.duration * 120))
            for i in 1...frames {
                let before = c.pose.eye
                c.advance(to: move.duration * Double(i) / Double(frames))
                XCTAssertLessThan(simd_distance(c.pose.eye, before), 0.027)
                XCTAssertTrue(layout.legalEye(c.pose.eye))
            }
            XCTAssertLessThan(simd_distance(c.pose.eye, try XCTUnwrap(move.fixedTarget).eye), 0.00001)
        }
    }

    func testClothRetapAndGestureDuringWalkUseVisibleHeading() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout))
        XCTAssertTrue(c.observeCloth(.init(0, layout.surfaceY, -0.55), animated: false))
        c.pan(.init(95, 0))
        let heading = c.pose.yaw
        XCTAssertTrue(c.observeCloth(.init(0, layout.surfaceY, 0.55), animated: true))
        c.advance(to: 0.17)
        let visible = c.pose
        XCTAssertTrue(c.hasPendingMotion)
        XCTAssertTrue(c.observeCloth(.init(0.1, layout.surfaceY, -0.45), animated: true))
        XCTAssertEqual(c.pose, visible)
        c.advance(to: 0.23)
        XCTAssertTrue(c.hasPendingMotion)
        XCTAssertEqual(P01CameraMotion.angleDelta(heading, c.pose.yaw), 0, accuracy: 0.00001)
        c.pinch(1.1)
        XCTAssertFalse(c.hasPendingMotion)
        XCTAssertEqual(P01CameraMotion.angleDelta(heading, c.pose.yaw), 0, accuracy: 0.00001)
        c.pan(.init(0, 24))
        XCTAssertEqual(P01CameraMotion.angleDelta(heading, c.pose.yaw), 0, accuracy: 0.00001)
        c.pan(.init(36, 0))
        XCTAssertEqual(P01CameraMotion.angleDelta(heading, c.pose.yaw), 36 * P01CameraMotion.panRadiansPerPoint, accuracy: 0.00001)
    }

    func testClothResizeAndResetFromVirtualCue() throws {
        var camera = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        let point = SIMD3<Float>(0.9, layout.surfaceY, 0.32)
        XCTAssertTrue(camera.observeCloth(point, animated: false))
        var compact = layout
        compact.viewport = SIMD2(512, 400)
        compact.roomHalfExtents = compact.tableHalfExtents + SIMD2(repeating: 0.6)
        camera.setLayout(compact)
        XCTAssertEqual(try XCTUnwrap(camera.state.cloth).gap, 0.59, accuracy: 0.0001)
        XCTAssertTrue(compact.legalEye(camera.pose.eye))
        camera.setLayout(layout)
        let origin = camera.pose
        XCTAssertTrue(camera.select(.thirdPerson, animated: true))
        camera.advance(to: 0.001)
        XCTAssertLessThan(simd_distance(origin.forward, camera.pose.forward), 0.01)
        camera.advance(to: 12)
        XCTAssertNil(camera.state.cloth)
        XCTAssertFalse(camera.hasPendingMotion)
    }

    func testClothShotReplayAndExit() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        let a = SIMD3<Float>(0, layout.surfaceY, 0.4)
        c.apply(.init(time: 0, kind: .observeCloth, animated: false, point: a))
        c.pinch(2)
        c.pan(.init(60, 15))
        let original = c.snapshot()
        XCTAssertFalse(c.observeCloth(a, animated: true))
        c.setContext(UUID())
        c.updateShot(shot(x: 0.6), manuallyAimed: false)
        XCTAssertEqual(c.pose, original.pose)
        XCTAssertTrue(c.observeCloth(.init(0, layout.surfaceY, -0.4), animated: true))
        c.advance(to: 0.35)
        let visible = c.pose
        c.pan(.init(1, 0))
        XCTAssertFalse(c.hasPendingMotion)
        XCTAssertLessThan(simd_distance(visible.eye, c.pose.eye), 0.02)
        XCTAssertLessThan(simd_distance(visible.forward, c.pose.forward), 0.05)
        c.pinch(0.5)
        let current = c.snapshot()
        let decoded = try JSONDecoder().decode(P01CameraMotion.Snapshot.self, from: JSONEncoder().encode(original))
        XCTAssertTrue(c.restore(decoded, requireSameContext: false))
        XCTAssertEqual(c.pose, original.pose)
        XCTAssertEqual(c.state.cloth, original.state.cloth)
        XCTAssertTrue(c.restore(current))
        XCTAssertEqual(c.pose, current.pose)
        XCTAssertTrue(c.select(.thirdPerson, animated: false))
        XCTAssertNil(c.state.cloth)
        XCTAssertTrue(c.observeCloth(a, animated: false))
        XCTAssertEqual(c.state.cloth?.gap, P01CameraMotion.ClothObservation.defaultGap)
        c.updateShot(shot(x: -0.5), manuallyAimed: true)
        XCTAssertNil(c.state.cloth)
        XCTAssertTrue(c.select(.firstPerson, animated: false))
        XCTAssertFalse(c.observeCloth(a, animated: false))
    }

    func testGeometryIndependentAxesShaftAndLowerAnchor() throws {
        var count=0
        for x:Float in [-1.20,0,1.20] { for z:Float in [-0.57,0,0.57] {
            for degrees in stride(from:0,through:360,by:15) { for side:Float in [-0.02,0,0.02] {
                let s=shot(x:x,z:z,yaw:Float(degrees)*(.pi/180),side:side)
                let base=try XCTUnwrap(P01CameraMotion.evaluate(state:.init(),shot:s,layout:layout))
                let forward=simd_normalize(SIMD2(base.forward.x,base.forward.z))
                XCTAssertEqual(simd_dot(forward,SIMD2(s.aim.x,s.aim.z)),1,accuracy:0.00001)
                let offset=base.eye-s.strike
                XCTAssertEqual(offset.x*s.aim.z-offset.z*s.aim.x,0,accuracy:0.00001)
                XCTAssertLessThan(simd_dot(offset,s.aim),0)
                let screen=try XCTUnwrap(base.project(s.cue,layout:layout))
                XCTAssertEqual(screen.y,0.67,accuracy:0.00001)
                if side != 0 { XCTAssertGreaterThan(abs(screen.x-0.5),0.001) }
                var raised=P01CameraMotion.State();raised.height=1.2
                let high=try XCTUnwrap(P01CameraMotion.evaluate(state:raised,shot:s,layout:layout))
                XCTAssertEqual(high.eye.x,base.eye.x);XCTAssertEqual(high.eye.z,base.eye.z)
                var close=P01CameraMotion.State();close.distance=1.1
                let near=try XCTUnwrap(P01CameraMotion.evaluate(state:close,shot:s,layout:layout))
                XCTAssertEqual(near.eye.y,base.eye.y);XCTAssertEqual(near.verticalFOV,base.verticalFOV)
                XCTAssertTrue(layout.legalEye(base.eye));count += 1
            }}
        }}
        XCTAssertEqual(count,675)
    }

    func testThirdPersonElevationFollowsRestingButtAndReturnsWithoutChangingManualAxes() throws {
        for yaw: Float in [0, 0.7, 2.2, 4.1] {
            var s = shot(yaw: yaw, side: 0.019)
            s.elevation = 0
            s.addressButtOffset = 1.482575
            var c = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true,
                                                 followsCueElevation: true))
            c.pan(.init(130, 50)); c.pinch(1.1, preservingPitch: true)
            let level = c.pose, manual = c.state
            var previousHeight = level.eye.y
            for degrees: Float in [0, 15, 30, 60, 85] {
                s.elevation = degrees * .pi / 180
                c.updateShot(s, manuallyAimed: false)
                XCTAssertGreaterThanOrEqual(c.pose.eye.y, previousHeight)
                // Independent physical reference: the resting shaft's vertical component.
                let butt = s.strike + SIMD3<Float>(-cos(yaw) * cos(s.elevation), sin(s.elevation),
                                                  -sin(yaw) * cos(s.elevation)) * 1.482575
                XCTAssertEqual(c.pose.eye.y - level.eye.y, butt.y - s.strike.y, accuracy: 0.00001)
                XCTAssertEqual(c.pose.eye.x, level.eye.x); XCTAssertEqual(c.pose.eye.z, level.eye.z)
                XCTAssertEqual(c.pose.yaw, level.yaw, accuracy: 0.00001)
                XCTAssertEqual(c.pose.verticalFOV, level.verticalFOV)
                XCTAssertEqual(c.state.height, manual.height); XCTAssertEqual(c.state.distance, manual.distance)
                XCTAssertEqual(c.state.observationYaw, manual.observationYaw)
                XCTAssertTrue(layout.legalEye(c.pose.eye))
                previousHeight = c.pose.eye.y
            }
            s.elevation = 0; c.updateShot(s, manuallyAimed: false)
            XCTAssertEqual(c.pose, level)
        }
    }

    func testThirdPersonElevationObservationRestoreAndInterruptionDoNotAccumulateLift() throws {
        var s = shot(); s.elevation = .pi / 3; s.addressButtOffset = 1.482575
        var c = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true,
                                             followsCueElevation: true))
        let original = c.pose
        for _ in 0..<4 {
            let snapshot = c.snapshot()
            XCTAssertTrue(c.restore(snapshot))
            c.beginObservation(); c.pan(.init(1, 0)); c.pan(.init(-1, 0))
            XCTAssertLessThan(simd_distance(c.pose.eye, original.eye), 0.00001)
        }
        XCTAssertTrue(c.select(.firstPerson, animated: false))
        XCTAssertTrue(c.select(.thirdPerson, resetThirdPerson: true))
        let move = try XCTUnwrap(c.snapshot().motion)
        c.advance(to: move.start + move.duration * 0.5)
        let interrupted = c.pose
        c.beginObservation(); c.pan(.init(1, 0)); c.pan(.init(-1, 0))
        XCTAssertLessThan(simd_distance(c.pose.eye, interrupted.eye), 0.00001)
        XCTAssertEqual(c.pose.pitch, interrupted.pitch, accuracy: 0.00001)
        let manualHeight = c.state.height
        s.elevation = .pi / 6; c.updateShot(s, manuallyAimed: false)
        XCTAssertEqual(c.state.height, manualHeight)
        XCTAssertTrue(c.select(.thirdPerson, animated: false, resetThirdPerson: true))
        XCTAssertEqual(try XCTUnwrap(c.pose.project(s.cue, layout: layout)).y, 0.67, accuracy: 0.00001)
    }

    func testThirdPersonElevationCeilingAllowsImmediateReverseAndLowering() throws {
        var s = shot(); s.elevation = 0; s.addressButtOffset = 1.482575
        var c = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true,
                                             followsCueElevation: true))
        c.pan(.init(0, 2000))
        s.elevation = 85 * .pi / 180; c.updateShot(s, manuallyAimed: false)
        XCTAssertEqual(c.pose.eye.y, layout.ceilingY - 0.2, accuracy: 0.00001)
        let atCeiling = c.pose
        c.pan(.init(0, -5))
        XCTAssertLessThan(c.pose.eye.y, atCeiling.eye.y)
        XCTAssertTrue(layout.legalEye(c.pose.eye))
        s.elevation = 0; c.updateShot(s, manuallyAimed: false)
        XCTAssertEqual(c.pose.eye.y, layout.surfaceY + c.state.height, accuracy: 0.00001)
    }

    func testElevationFollowingLeavesFirstPersonAndObservationOnlyPosesIdentical() throws {
        for degrees: Float in [0, 15, 45, 85] {
            var s = shot(yaw: 0.7, side: -0.018)
            s.elevation = degrees * .pi / 180; s.addressButtOffset = 1.482575
            var old = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true))
            var new = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true,
                                                   followsCueElevation: true))
            XCTAssertTrue(old.select(.firstPerson, animated: false))
            XCTAssertTrue(new.select(.firstPerson, animated: false))
            XCTAssertEqual(new.pose, old.pose)
            for scale: Float in [1.15, 1 / 1.15] {
                old.pinch(scale); new.pinch(scale); XCTAssertEqual(new.pose, old.pose)
            }
            old.pan(.init(40, 0)); new.pan(.init(40, 0)); XCTAssertEqual(new.pose, old.pose)
            for view: P01CameraMotion.View in [.overview, .thirdPerson] {
                s.observationOnlyAddress = true
                XCTAssertTrue(old.select(view, animated: false, shot: s, resetThirdPerson: true))
                XCTAssertTrue(new.select(view, animated: false, shot: s, resetThirdPerson: true))
                XCTAssertEqual(new.pose, old.pose)
            }
            old.watchBreak(animated: false, duration: nil); new.watchBreak(animated: false, duration: nil)
            XCTAssertEqual(new.pose, old.pose)
        }
    }

    func testLegacyRecordingWithoutElevationFollowingRetainsOriginalEye() throws {
        var s = shot(); s.elevation = .pi / 3; s.addressButtOffset = 1.482575
        let c = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true,
                                             followsCueElevation: true))
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(c.state)) as? [String: Any])
        object.removeValue(forKey: "followsCueElevation")
        let decoded = try JSONDecoder().decode(P01CameraMotion.State.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertNil(decoded.followsCueElevation)
        let original = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true))
        XCTAssertEqual(P01CameraMotion.evaluate(state: decoded, shot: s, layout: layout), original.pose)
    }
    func testThirdPersonPinchKeepsPitchAndManualPresetResets() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        let standard = c.pose
        c.pan(.init(200, 75))
        let observed = c.pose
        for scale: Float in [1.45, 0.78] {
            c.apply(.init(time: 0, kind: .pinch, scale: scale, preservePinchPitch: true))
            XCTAssertEqual(c.pose.pitch, observed.pitch, accuracy: 0.00001)
            XCTAssertEqual(c.pose.eye.y, observed.eye.y)
            XCTAssertNotEqual(c.pose.eye, observed.eye)
        }
        c.updateShot(shot(yaw: 0.5), manuallyAimed: true)
        c.advance(to: 10)
        XCTAssertEqual(c.pose.pitch, observed.pitch, accuracy: 0.00001)
        c.updateShot(shot(), manuallyAimed: true)
        c.advance(to: 20)
        XCTAssertTrue(c.select(.firstPerson, animated: false))
        c.apply(.init(time: 20, kind: .view, animated: false, view: .thirdPerson, resetThirdPerson: true))
        XCTAssertEqual(c.pose, standard)
        c.pinch(1.5, preservingPitch: true)
        XCTAssertTrue(c.select(.thirdPerson, animated: false, resetThirdPerson: true))
        XCTAssertEqual(c.pose, standard)
    }

    func testFirstPersonPinchMovesAlongShaftKeepsLensAndReverses() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(yaw: 0.7, side: 0.019), layout: layout,
                                              anchoredTransitions: true))
        XCTAssertTrue(c.select(.firstPerson, animated: false))
        let initial = c.pose
        let initialFOV = initial.verticalFOV
        c.pinch(1.4)
        let advanced = c.pose
        XCTAssertGreaterThan(simd_dot(advanced.eye - initial.eye, initial.forward), 0.01)
        XCTAssertEqual(advanced.verticalFOV, initialFOV, accuracy: 0.00001)
        XCTAssertEqual(advanced.pitch, initial.pitch, accuracy: 0.00001)
        c.pinch(1 / 1.4)
        XCTAssertLessThan(simd_distance(c.pose.eye, initial.eye), 0.00001)
        XCTAssertEqual(c.state.firstPersonDolly ?? 0, 0, accuracy: 0.00001)

        c.pinch(1.4)
        XCTAssertTrue(c.select(.firstPerson, animated: false, shot: c.shot))
        XCTAssertLessThan(simd_distance(c.pose.eye, initial.eye), 0.00001)
        c.pinch(1.4)
        XCTAssertTrue(c.select(.thirdPerson, animated: false))
        XCTAssertTrue(c.select(.firstPerson, animated: false, shot: c.shot))
        XCTAssertLessThan(simd_distance(c.pose.eye, initial.eye), 0.00001)
    }

    func testFirstPersonPinchStopsAtGeometryBoundsAndCanReverse() throws {
        var c = try XCTUnwrap(P01CameraMotion(shot: shot(x: 1.2, z: 0.57, yaw: 1.3), layout: layout,
                                              anchoredTransitions: true))
        XCTAssertTrue(c.select(.firstPerson, animated: false))
        let initialFOV = c.pose.verticalFOV
        for _ in 0..<40 { c.pinch(20) }
        let forwardStop = c.pose
        XCTAssertTrue(layout.legalEye(forwardStop.eye))
        XCTAssertEqual(forwardStop.verticalFOV, initialFOV, accuracy: 0.00001)
        for _ in 0..<40 { c.pinch(0.05) }
        let backwardStop = c.pose
        XCTAssertTrue(layout.legalEye(backwardStop.eye))
        XCTAssertEqual(backwardStop.verticalFOV, initialFOV, accuracy: 0.00001)
        XCTAssertGreaterThan(simd_distance(forwardStop.eye, backwardStop.eye), 0.1)
    }

    func testLegacyStateWithoutFirstPersonDollyUsesDefaultEye() throws {
        var current = P01CameraMotion.State()
        current.firstPersonDolly = 0.4
        let encoded = try JSONEncoder().encode(current)
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        object.removeValue(forKey: "firstPersonDolly")
        let legacy = try JSONSerialization.data(withJSONObject: object)
        let decoded = try JSONDecoder().decode(P01CameraMotion.State.self, from: legacy)
        XCTAssertNil(decoded.firstPersonDolly)
        XCTAssertEqual(decoded.shaftSetback(for: shot()), 0.90, accuracy: 0.00001)
    }

    func testThirdPersonZoomClipsAtReadableBoundsWithoutTilting() throws {
        var compact = layout
        compact.viewport = .init(667, 375)
        compact.insets = .init(92, 165, 92, 30)
        for viewport in [layout, compact] {
            for (x, z): (Float, Float) in [(0, 0), (1.2, 0.57), (-1.2, -0.57)] {
                let s = shot(x: x, z: z, yaw: 1.3, side: 0.019)
                var c = try XCTUnwrap(P01CameraMotion(shot: s, layout: viewport, anchoredTransitions: true))
                c.pan(.init(105, 0.55 / 0.67 * viewport.viewport.y))
                let initial = c.pose
                for (index, scale): (Int, Float) in [(0, 20), (1, 0.02)] {
                    c.pinch(scale, preservingPitch: true)
                    let stop = c.pose
                    XCTAssertEqual(stop.eye.y, initial.eye.y)
                    XCTAssertEqual(stop.pitch, initial.pitch, accuracy: 0.00001)
                    XCTAssertEqual(stop.yaw, initial.yaw, accuracy: 0.00001)
                    XCTAssertEqual(stop.verticalFOV, initial.verticalFOV)
                    XCTAssertGreaterThan(simd_distance(stop.eye, initial.eye), 0.1)
                    if index == 0 { XCTAssertGreaterThan(c.state.distance, 0.9) }
                    let shaftBack = -s.aim * cos(s.elevation) + SIMD3<Float>(0, sin(s.elevation), 0)
                    let furthestTip = s.strike + shaftBack * (CueStroke.addressPull + CueClearance.tipOffset)
                    for (point, radius) in [(s.cue, viewport.ballRadius), (furthestTip, CueClearance.tipRadius)] {
                        for axis in [SIMD3<Float>(1, 0, 0), .init(0, 1, 0), .init(0, 0, 1)] {
                            for sign: Float in [-1, 1] {
                                let screen = try XCTUnwrap(stop.project(point + axis * radius * sign, layout: viewport))
                                XCTAssertGreaterThanOrEqual(screen.x, viewport.insets.x / viewport.viewport.x - 0.00001)
                                XCTAssertGreaterThanOrEqual(screen.y, viewport.insets.y / viewport.viewport.y - 0.00001)
                                XCTAssertLessThanOrEqual(screen.x, 1 - viewport.insets.z / viewport.viewport.x + 0.00001)
                                XCTAssertLessThanOrEqual(screen.y, 1 - viewport.insets.w / viewport.viewport.y + 0.00001)
                            }
                        }
                    }
                    c.pinch(scale, preservingPitch: true)
                    XCTAssertLessThan(simd_distance(c.pose.eye, stop.eye), 0.00001)
                }
            }
        }
    }

    func testThirdPersonRaiseAndZoomLoopsHaveTheSamePoseInBothOrders() throws {
        for position: SIMD2<Float> in [.zero, .init(0, 0.57), .init(1.2, 0), .init(1.2, 0.57)] {
            let s = shot(x: position.x, z: position.y, yaw: 0.7, side: 0.019)
            let rise = SIMD2<Float>(110, layout.viewport.y * 0.55 / 0.67)
            let scale: Float = 1.10
            let initial = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true))
            var firstRaise = initial
            var firstZoom = initial
            for _ in 0..<4 {
                firstRaise.pan(rise)
                firstRaise.pinch(scale, preservingPitch: true)
                firstZoom.pinch(scale, preservingPitch: true)
                firstZoom.pan(rise)
                XCTAssertLessThan(simd_distance(firstRaise.pose.eye, firstZoom.pose.eye), 0.00001)
                XCTAssertEqual(firstRaise.pose.pitch, firstZoom.pose.pitch, accuracy: 0.00001)

                firstRaise.pan(-rise)
                firstRaise.pinch(1 / scale, preservingPitch: true)
                firstZoom.pinch(1 / scale, preservingPitch: true)
                firstZoom.pan(-rise)
                for camera in [firstRaise, firstZoom] {
                    XCTAssertEqual(camera.state.distance, initial.state.distance, accuracy: 0.00001)
                    XCTAssertEqual(camera.state.height, initial.state.height, accuracy: 0.00001)
                    XCTAssertEqual(camera.state.observationYaw, initial.state.observationYaw, accuracy: 0.00001)
                    XCTAssertLessThan(simd_distance(camera.pose.eye, initial.pose.eye), 0.00001)
                    XCTAssertEqual(camera.pose.pitch, initial.pose.pitch, accuracy: 0.00001)
                }
            }
        }
    }

    func testThirdPersonAtNearStopKeepsCueReadableAndCanMoveAwayFromTheStop() throws {
        let s = shot(x: 1.2, z: 0.57, yaw: 1.3, side: 0.019)
        var c = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true))
        let rise = SIMD2<Float>(0, 0.55 / 0.67 * layout.viewport.y)
        c.pinch(20, preservingPitch: true)
        let nearDistance = c.state.distance
        let ballBottom = s.cue - SIMD3<Float>(0, layout.ballRadius, 0)
        let bottomEdge = 1 - layout.insets.w / layout.viewport.y
        c.pan(rise)
        let blockedHeight = c.state.height
        XCTAssertEqual(c.state.distance, nearDistance)
        XCTAssertLessThan(blockedHeight, 1.2)
        XCTAssertLessThanOrEqual(try XCTUnwrap(c.pose.project(ballBottom, layout: layout)).y, bottomEdge)
        for _ in 0..<4 {
            c.pan(rise)
            c.pinch(20, preservingPitch: true)
        }
        XCTAssertEqual(c.state.height, blockedHeight, accuracy: 0.00001)
        XCTAssertEqual(c.state.distance, nearDistance, accuracy: 0.00001)
        c.pan(-rise)
        XCTAssertLessThan(c.state.height, blockedHeight)
        XCTAssertLessThan(try XCTUnwrap(c.pose.project(ballBottom, layout: layout)).y, bottomEdge - 0.05)
        c.pinch(0.7, preservingPitch: true)
        XCTAssertGreaterThan(c.state.distance, nearDistance)
        let lowered = c.state.height
        c.pan(rise)
        XCTAssertEqual(c.state.height, lowered + 0.55, accuracy: 0.00001)
        XCTAssertLessThanOrEqual(try XCTUnwrap(c.pose.project(ballBottom, layout: layout)).y, bottomEdge)
    }

    func testFiveCentimetreEyeGapAllowsFlatAndLowContactAddress() throws {
        for contactHeight: Float in [0.01, layout.ballRadius, 0.05] {
            for elevation: Float in [0, 0.05, 0.45] {
                var s = shot()
                s.strike.y = layout.surfaceY + contactHeight
                s.elevation = elevation
                s.addressButtOffset = 1.48
                var camera = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true))
                XCTAssertTrue(camera.select(.firstPerson, animated: false))
                let shaftY = s.strike.y + 1.48 * sin(elevation)
                XCTAssertEqual(camera.pose.eye.y - shaftY, 0.05, accuracy: 0.00001)
                XCTAssertTrue(layout.legalEye(camera.pose.eye))
                XCTAssertTrue(camera.select(.thirdPerson, animated: false))
                XCTAssertTrue(layout.legalEye(camera.pose.eye))
            }
        }
    }

    func testPilotFirstPersonEyeSitsAboveTheAddressButt() throws {
        for z: Float in [-0.74, 0.74] {
            for degrees in stride(from: 0, to: 360, by: 30) {
                for length: Float in [1.38, 1.51] {
                    var s = shot(x: 1.37, z: z, yaw: Float(degrees) * .pi / 180, side: 0.017)
                    s.addressButtOffset = length
                    s.elevation = 0.25
                    var camera = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true))
                    XCTAssertTrue(camera.select(.firstPerson, animated: false))
                    let butt = s.strike - s.aim * (length * cos(s.elevation))
                        + SIMD3<Float>(0, length * sin(s.elevation), 0)
                    XCTAssertEqual(simd_distance(camera.pose.eye, butt + SIMD3(0, 0.05, 0)), 0, accuracy: 0.00001)
                    XCTAssertEqual(try XCTUnwrap(camera.pose.project(s.cue, layout: layout)).y, 0.70, accuracy: 0.0001)
                    XCTAssertTrue(layout.legalEye(camera.pose.eye))
                }
            }
        }
    }

    func testFirstPersonFixedEyeAndBoundedOcclusion() throws {
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(x:1.1,z:0.55,yaw:0.8),layout:layout))
        XCTAssertTrue(c.select(.firstPerson,animated:false))
        let base=c.pose
        XCTAssertEqual(try XCTUnwrap(base.project(c.shot.cue,layout:layout)).y,0.7,accuracy:0.00001)
        c.beginObservation();c.pan(.init(80,500))
        XCTAssertEqual(c.pose.eye,base.eye);XCTAssertEqual(c.pose.verticalFOV,base.verticalFOV)
        XCTAssertGreaterThan(simd_dot(c.pose.forward,base.orientation.act(.init(1,0,0))),0)
        c.pan(.init(10000,0));XCTAssertEqual(c.state.headYaw,.pi/6,accuracy:0.00001)
        c.release();c.advance(to:10)
        XCTAssertLessThan(simd_distance(c.pose.eye,base.eye),0.00001)
        XCTAssertLessThan(simd_distance(c.pose.forward,base.forward),0.00001)
        var state=P01CameraMotion.State();state.view = .firstPerson
        let lifted=try XCTUnwrap(P01CameraMotion.evaluate(state:state,shot:c.shot,layout:layout,clear:{ eye,_ in eye.y >= base.eye.y+0.08 }))
        XCTAssertGreaterThanOrEqual(lifted.eye.y,base.eye.y+0.08)
        XCTAssertLessThan(lifted.eye.y,base.eye.y+0.09)
        XCTAssertNil(P01CameraMotion.evaluate(state:state,shot:c.shot,layout:layout,clear:{_,_ in false}))
    }
    func testOverviewCircleAndFrozenLens() throws {
        XCTAssertEqual(P01CameraMotion.legacyRadius(0),3.5,accuracy:0.00001)
        XCTAssertEqual(P01CameraMotion.legacyRadius(.pi/2),2.5,accuracy:0.00001)
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(),layout:layout))
        XCTAssertTrue(c.select(.overview,animated:false));let fov=c.pose.verticalFOV, pitch=c.pose.pitch, eye=c.pose.eye
        for _ in 0..<1440 {
            c.pan(.init(2 * .pi / (1440*0.00135),0))
            XCTAssertEqual(hypot(c.pose.eye.x,c.pose.eye.z),hypot(eye.x,eye.z),accuracy:0.00001)
            XCTAssertEqual(c.pose.eye.y,eye.y)
            XCTAssertEqual(c.pose.pitch,pitch,accuracy:0.00001)
            XCTAssertEqual(c.pose.verticalFOV,fov)
            XCTAssertTrue(layout.legalEye(c.pose.eye))
            for x in [-layout.tableHalfExtents.x,layout.tableHalfExtents.x] {
                for z in [-layout.tableHalfExtents.y,layout.tableHalfExtents.y] {
                    let p=try XCTUnwrap(c.pose.project(.init(x,layout.surfaceY,z),layout:layout))
                    XCTAssertGreaterThan(p.x,128/874);XCTAssertLessThan(p.x,1-128/874)
                    XCTAssertGreaterThan(p.y,42/402);XCTAssertLessThan(p.y,1-18/402)
                }
            }
        }
    }
    func testCadenceReplayContinuousAimAndInterrupt() throws {
        let initial=try XCTUnwrap(P01CameraMotion(shot:shot(x:0.3,z:0.2),layout:layout,anchoredTransitions:true))
        var events=[P01CameraMotion.Input(time:0,kind:.view,view:.overview),
                    .init(time:0.723,kind:.pan,delta:.init(70,0)),
                    .init(time:0.9,kind:.aim,shot:shot(x:0.3,z:0.2,yaw:0.1))]
        for i in 1...100 { events.append(.init(time:0.9+Double(i)*0.01,kind:.aim,shot:shot(x:0.3,z:0.2,yaw:Float(i)*0.08))) }
        events.append(.init(time:2.2,kind:.view,view:.firstPerson))
        events.append(.init(time:3.1,kind:.pan,delta:.init(-50,0)))
        events.append(.init(time:3.4,kind:.release))
        func replay(_ fps:Int) -> [P01CameraMotion.Pose] {
            var c=initial,index=0,result=[P01CameraMotion.Pose]()
            for frame in 0...fps*6 {
                let now=Double(frame)/Double(fps)
                while index<events.count && events[index].time<=now { c.apply(events[index]);index += 1 }
                c.advance(to:now)
                XCTAssertTrue(layout.legalEye(c.pose.eye))
                if frame % (fps/30)==0 { result.append(c.pose) }
            }
            XCTAssertFalse(c.hasPendingMotion)
            return result
        }
        let a=replay(30)
        for fps in [60,120] { let b=replay(fps)
            XCTAssertEqual(a.count,b.count)
            for (x,y) in zip(a,b) {
                XCTAssertLessThan(simd_distance(x.eye,y.eye),0.0001)
                XCTAssertLessThan(simd_distance(x.forward,y.forward),0.0001)
                XCTAssertEqual(x.verticalFOV,y.verticalFOV,accuracy:0.0001)
            }
        }
        var c=initial;_ = c.select(.overview);c.advance(to:0.1);let shown=c.pose
        c.beginObservation();XCTAssertEqual(c.pose,shown)
        c.pan(.init(0,0));c.advance(to:10);XCTAssertEqual(c.pose,shown)
    }
    func testSnapshotsInvalidInputsAndContextCancellation() throws {
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(),layout:layout))
        c.beginObservation();c.pan(.init(100,-20))
        let saved=c.snapshot(),data=try JSONEncoder().encode(saved)
        let restored=try JSONDecoder().decode(P01CameraMotion.Snapshot.self,from:data)
        _ = c.select(.firstPerson);c.advance(to:0.1)
        XCTAssertTrue(c.restore(restored));XCTAssertEqual(c.pose,saved.pose)
        c.pan(.init(.nan,0));c.pinch(0);XCTAssertEqual(c.pose,saved.pose)
        _ = c.select(.overview);c.advance(to:0.2);c.setContext(UUID());let pose=c.pose
        c.advance(to:20);XCTAssertEqual(c.pose,pose)
        XCTAssertFalse(c.restore(saved))
    }
    func testSmoothTransitionSpeedBoundsAndStationaryEnd() throws {
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(x:-1.1,z:-0.5,yaw:1.1),layout:layout,anchoredTransitions:true))
        XCTAssertTrue(c.select(.overview));var previous=c.pose
        var maxSpeed:Float=0,maxAngular:Float=0
        for i in 1...2400 {
            c.advance(to:Double(i)/240)
            maxSpeed=max(maxSpeed,simd_distance(c.pose.eye,previous.eye)*240)
            // atan2 cross/dot avoids acos float amplification at tiny frame angles.
            let a=previous.forward,b=c.pose.forward
            maxAngular=max(maxAngular,atan2(simd_length(simd_cross(a,b)),simd_dot(a,b))*240)
            previous=c.pose
        }
        XCTAssertLessThanOrEqual(maxSpeed,1.801)
        XCTAssertLessThanOrEqual(maxAngular,.pi/2+0.001)
        XCTAssertFalse(c.hasPendingMotion);let final=c.pose;c.advance(to:100);XCTAssertEqual(c.pose,final)
    }

    func testAimViewSwitchKeepsCueProjectionBetweenEndpoints() throws {
        let s = shot(x: -1.1, z: 0.6, yaw: 0.8, side: 0.02)
        for start in [P01CameraMotion.View.thirdPerson, .firstPerson] {
            for observation in [Float(0), 300, -1_450] {
                var camera = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true))
                XCTAssertTrue(camera.select(start, animated: false))
                if observation != 0 {
                    camera.beginObservation()
                    camera.pan(.init(observation, 0))
                }
                let origin = camera.pose
                let last = start == .firstPerson ? P01CameraMotion.View.thirdPerson : .firstPerson
                XCTAssertTrue(camera.select(last))
                let move = try XCTUnwrap(camera.snapshot().motion)
                let target = try XCTUnwrap(P01CameraMotion.evaluate(state: camera.state, shot: s, layout: layout))
                let startY = try XCTUnwrap(origin.project(s.cue, layout: layout)).y
                let endY = try XCTUnwrap(target.project(s.cue, layout: layout)).y
                var previousY = startY
                for frame in 1...120 {
                    camera.advance(to: move.start + move.duration * Double(frame) / 120)
                    let eye = camera.pose.eye
                    XCTAssertTrue(layout.legalEye(eye))
                    XCTAssertLessThanOrEqual(eye.y, max(origin.eye.y, target.eye.y) + 0.00001)
                    XCTAssertGreaterThanOrEqual(eye.y, min(origin.eye.y, target.eye.y) - 0.00001)
                    let y = try XCTUnwrap(camera.pose.project(s.cue, layout: layout)).y
                    XCTAssertGreaterThanOrEqual(y, min(startY, endY) - 0.00001)
                    XCTAssertLessThanOrEqual(y, max(startY, endY) + 0.00001)
                    if endY >= startY { XCTAssertGreaterThanOrEqual(y, previousY - 0.00001) }
                    else { XCTAssertLessThanOrEqual(y, previousY + 0.00001) }
                    previousY = y
                }
                XCTAssertEqual(camera.pose, target)
                XCTAssertFalse(camera.hasPendingMotion)
            }
        }
    }

    func testOverviewHandoffIsReversibleAndInterruptible() throws {
        let s = shot(x: 0.7, z: 0.45, yaw: 1.2, side: -0.02)
        var camera = try XCTUnwrap(P01CameraMotion(shot: s, layout: layout, anchoredTransitions: true))
        let tableCenter = SIMD3<Float>(0, layout.surfaceY, 0)
        XCTAssertTrue(camera.select(.overview))
        func sample(_ camera: inout P01CameraMotion, from start: SIMD3<Float>, to end: SIMD3<Float>) throws -> [P01CameraMotion.Pose] {
            let origin = camera.pose
            let move = try XCTUnwrap(camera.snapshot().motion)
            let target = try XCTUnwrap(P01CameraMotion.evaluate(state: camera.state, shot: camera.shot, layout: layout))
            let from = try XCTUnwrap(origin.project(start, layout: layout))
            let to = try XCTUnwrap(target.project(end, layout: layout))
            var result = [P01CameraMotion.Pose]()
            for frame in 0...60 {
                let u = Double(frame) / 60
                camera.advance(to: move.start + move.duration * u)
                let t = Float(6 * pow(u, 5) - 15 * pow(u, 4) + 10 * pow(u, 3))
                let screen = try XCTUnwrap(camera.pose.project(start + (end - start) * t, layout: layout))
                XCTAssertEqual(screen.x, from.x + (to.x - from.x) * t, accuracy: 0.00001)
                XCTAssertEqual(screen.y, from.y + (to.y - from.y) * t, accuracy: 0.00001)
                XCTAssertTrue(layout.legalEye(camera.pose.eye))
                result.append(camera.pose)
            }
            return result
        }
        let toOverview = try sample(&camera, from: s.cue, to: tableCenter)
        XCTAssertTrue(camera.select(.thirdPerson))
        let back = try sample(&camera, from: tableCenter, to: s.cue)
        for (a, b) in zip(toOverview, back.reversed()) {
            XCTAssertLessThan(simd_distance(a.eye, b.eye), 0.00001)
            XCTAssertLessThan(simd_distance(a.forward, b.forward), 0.00001)
        }

        XCTAssertTrue(camera.select(.overview))
        let move = try XCTUnwrap(camera.snapshot().motion)
        camera.advance(to: move.start + move.duration * 0.35)
        let visible = camera.pose
        XCTAssertTrue(camera.select(.firstPerson))
        XCTAssertEqual(camera.pose, visible)
        let record = P01CameraMotion.Recording(geometryID: "interrupted-handoff", initial: camera.snapshot(), layout: layout, inputs: [])
        let decoded = try JSONDecoder().decode(P01CameraMotion.Recording.self, from: JSONEncoder().encode(record))
        var replay = try XCTUnwrap(P01CameraMotion(recording: decoded))
        for offset in [0.001, 0.25, 1, 10] {
            camera.advance(to: record.initial.time + offset)
            replay.advance(to: record.initial.time + offset)
            XCTAssertEqual(camera.pose, replay.pose)
        }
    }

    func testOldRecordingKeepsOriginalLiftAndDecodesWithoutFraming() throws {
        var camera = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
        var initial = camera.snapshot()
        initial.state.anchoredTransitions = nil
        let record = P01CameraMotion.Recording(geometryID: "legacy-lift", initial: initial, layout: layout, inputs: [])
        let decoded = try JSONDecoder().decode(P01CameraMotion.Recording.self, from: JSONEncoder().encode(record))
        XCTAssertNil(decoded.initial.state.anchoredTransitions)
        camera = try XCTUnwrap(P01CameraMotion(recording: decoded))
        XCTAssertTrue(camera.select(.firstPerson))
        let move = try XCTUnwrap(camera.snapshot().motion)
        XCTAssertNil(move.framing)
        XCTAssertEqual(move.lift, 0.15)
        let target = try XCTUnwrap(P01CameraMotion.evaluate(state: camera.state, shot: camera.shot, layout: layout))
        camera.advance(to: move.start + move.duration * 0.5)
        XCTAssertEqual(camera.pose.eye.y, (move.origin.eye.y + target.eye.y) / 2 + 0.15, accuracy: 0.00001)
    }

    func testLiveStandUpUsesManualSpeedEvenWhenNextTargetSuppliesTurnPace() throws {
        for size in [SIMD2<Float>(874, 402), .init(667, 375), .init(768, 1024)] {
            var viewport = layout
            viewport.viewport = size
            viewport.aimLensAspect = P01CameraMotion.dailyAimLensAspect
            for angle: Float in [0, 0.1, .pi / 2] {
                let source = shot()
                let target = shot(x: angle == 0 ? 0 : 0.3, yaw: angle)
                var manual = try XCTUnwrap(P01CameraMotion(shot: source, layout: viewport,
                    anchoredTransitions: true, firstPersonSetback: 1.482575,
                    generalTiming: .selectionMatchedV1, followsCueElevation: true))
                XCTAssertTrue(manual.select(.firstPerson, animated: false))
                var automatic = manual
                var historical = manual
                let initial = automatic.snapshot()
                let pace = automatic.playerViewTurnPace(to: .thirdPerson, requested: .selection120)
                XCTAssertNil(pace)
                XCTAssertTrue(manual.select(.thirdPerson, shot: target, resetThirdPerson: true))
                let input = P01CameraMotion.Input(time: 0, kind: .view, view: .thirdPerson,
                    shot: target, resetThirdPerson: true, turnPace: pace, naturalStance: true)
                automatic.apply(input)
                let duration = try XCTUnwrap(manual.snapshot().motion).duration
                XCTAssertEqual(automatic.snapshot().motion?.duration, duration)
                let recording = P01CameraMotion.Recording(geometryID: "manual-speed",
                    initial: initial, layout: viewport, inputs: [input])
                let decoded = try JSONDecoder().decode(P01CameraMotion.Recording.self,
                    from: JSONEncoder().encode(recording))
                var replay = try XCTUnwrap(P01CameraMotion(recording: decoded))
                replay.apply(try XCTUnwrap(decoded.inputs.first))
                for sample in 0...240 {
                    let time = duration * Double(sample) / 240
                    manual.advance(to: time); automatic.advance(to: time); replay.advance(to: time)
                    XCTAssertEqual(automatic.pose, manual.pose)
                    XCTAssertEqual(replay.pose, manual.pose)
                }
                // Preserve the old recorded input semantics and demonstrate the
                // shortened rise that a live selection override previously caused.
                XCTAssertTrue(historical.select(.thirdPerson, shot: target,
                    turnPace: .selection120, resetThirdPerson: true))
                if angle == 0 {
                    let oldDuration = try XCTUnwrap(historical.snapshot().motion).duration
                    XCTAssertLessThan(oldDuration, duration)
                    print("Stand-up timing: selection override=\(oldDuration), manual/live=\(duration), viewport=\(size)")
                }
            }
        }
    }

    func testLiveThirdPersonTargetTurnRetainsExistingPace() throws {
        var reference = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout,
            anchoredTransitions: true, generalTiming: .selectionMatchedV1))
        var live = reference
        let pace = live.playerViewTurnPace(to: .thirdPerson, requested: .selection120)
        XCTAssertEqual(pace, .selection120)
        XCTAssertTrue(reference.select(.thirdPerson, shot: shot(yaw: .pi / 2),
            turnPace: .selection120, resetThirdPerson: true))
        XCTAssertTrue(live.select(.thirdPerson, shot: shot(yaw: .pi / 2),
            turnPace: pace, resetThirdPerson: true))
        let duration = try XCTUnwrap(reference.snapshot().motion).duration
        for sample in 0...120 {
            let time = duration * Double(sample) / 120
            reference.advance(to: time); live.advance(to: time)
            XCTAssertEqual(live.pose, reference.pose)
        }
    }

    func testTargetTurnAcceleratesCruisesAndDeceleratesAtTheSameAngularRate() throws {
        for angle in [Float.pi / 2, Float.pi * 0.95] {
            var camera = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
            XCTAssertTrue(camera.selectTarget(shot: shot(yaw: angle), preservesVisiblePose: false, turnPace: .selection120))
            let move = try XCTUnwrap(camera.snapshot().motion)
            XCTAssertEqual(move.duration, Double(angle / .pi) * 1.5 + 0.16, accuracy: 0.001)
            func speed(_ time: Double) -> Float {
                angle * (move.blend(at: time + 0.001) - move.blend(at: time)) / 0.001
            }
            XCTAssertLessThan(speed(0), 0.01)
            XCTAssertEqual(speed(0.08), .pi / 3, accuracy: 0.04)
            XCTAssertEqual(speed(move.duration / 2), 2 * .pi / 3, accuracy: 0.01)
            XCTAssertLessThan(speed(move.duration - 0.001), 0.01)
            camera.advance(to: move.duration)
            XCTAssertFalse(camera.hasPendingMotion)
        }
    }

    func testRecordedTargetTurnUsesItsOriginalTiming() throws {
        for pace in [P01CameraMotion.TurnPace?.none, .selection120] {
            var camera = try XCTUnwrap(P01CameraMotion(shot: shot(), layout: layout, anchoredTransitions: true))
            let input = P01CameraMotion.Input(time: 0, kind: .target, shot: shot(yaw: .pi / 2),
                                              pacedTargetTurn: pace == nil ? true : nil, turnPace: pace)
            camera.apply(try JSONDecoder().decode(P01CameraMotion.Input.self, from: JSONEncoder().encode(input)))
            XCTAssertEqual(try XCTUnwrap(camera.snapshot().motion).duration, pace == nil ? 0.62 : 0.91, accuracy: 0.001)
        }
    }

    func testTargetSelectionAlignsOrPreservesThePresentedPose() throws {
        let original = shot(x: 0.7, z: 0.45, yaw: 1.2, side: -0.02)
        let selected = shot(x: 0.7, z: 0.45, yaw: -0.9, side: -0.02)
        var camera = try XCTUnwrap(P01CameraMotion(shot: original, layout: layout, anchoredTransitions: true))
        camera.beginObservation()
        camera.pan(.init(300, 0))
        let visible = camera.pose
        let record = P01CameraMotion.Recording(geometryID: "selected-target", initial: camera.snapshot(), layout: layout, inputs: [])
        var replay = try XCTUnwrap(P01CameraMotion(recording: record))
        let input = P01CameraMotion.Input(time: camera.time, kind: .target, shot: selected, preservesVisiblePose: true)
        replay.apply(try JSONDecoder().decode(P01CameraMotion.Input.self, from: JSONEncoder().encode(input)))
        XCTAssertTrue(camera.selectTarget(shot: selected, preservesVisiblePose: true))
        XCTAssertEqual(camera.pose, visible)
        XCTAssertEqual(camera.pose, replay.pose)
        XCTAssertEqual(camera.shot, selected)
        XCTAssertFalse(camera.hasPendingMotion)
        camera.pan(.init(0.03, 0))
        XCTAssertLessThan(simd_distance(camera.pose.forward, visible.forward), 0.001)
        XCTAssertLessThan(simd_distance(camera.pose.eye, visible.eye), 0.001)

        let observed = camera.pose
        XCTAssertTrue(camera.selectTarget(shot: original, preservesVisiblePose: false))
        XCTAssertEqual(camera.pose, observed)
        XCTAssertEqual(camera.shot, original)
        XCTAssertTrue(camera.hasPendingMotion)
        camera.advance(to: 20)
        XCTAssertEqual(camera.pose, P01CameraMotion.evaluate(state: camera.state, shot: original, layout: layout))
        XCTAssertFalse(camera.hasPendingMotion)

        XCTAssertTrue(camera.select(.firstPerson, animated: false))
        camera.beginObservation()
        camera.pan(.init(70, 0))
        let headTurn = camera.pose
        XCTAssertTrue(camera.selectTarget(shot: selected, preservesVisiblePose: true))
        XCTAssertEqual(camera.pose, headTurn)
        XCTAssertEqual(camera.state.view, .firstPerson)
        camera.pan(.init(0.03, 0))
        XCTAssertEqual(camera.pose.eye, headTurn.eye)
        XCTAssertLessThan(simd_distance(camera.pose.forward, headTurn.forward), 0.001)

        XCTAssertTrue(camera.select(.overview, animated: false))
        let wholeTable = camera.pose
        XCTAssertTrue(camera.selectTarget(shot: original, preservesVisiblePose: true))
        XCTAssertEqual(camera.pose, wholeTable)
        XCTAssertEqual(camera.state.view, .overview)
        XCTAssertEqual(camera.shot, original)
    }

    func testIntermediateTakeoverPreservesVisiblePoseAndFirstDelta() throws {
        for start in [P01CameraMotion.View.firstPerson,.overview] {
        for view in [P01CameraMotion.View.firstPerson,.thirdPerson,.overview] {
            for input in 0..<(view == .firstPerson ? 2 : 3) {
                var c=try XCTUnwrap(P01CameraMotion(shot:shot(x:0.7,z:0.4,yaw:1),layout:layout))
                _=c.select(start,animated:false);c.advance(to:1)
                _=c.select(view);c.advance(to:1.03)
                let visible=c.pose;c.beginObservation()
                XCTAssertEqual(c.pose,visible)
                if input == 2 { c.pinch(1.00001) }
                else { c.pan(input == 0 ? .init(0.01,0) : .init(0,0.01)) }
                c.advance(to:10)
                XCTAssertLessThan(simd_distance(c.pose.eye,visible.eye),0.001)
                XCTAssertLessThan(simd_distance(c.pose.forward,visible.forward),0.001)
                XCTAssertEqual(c.pose.verticalFOV,visible.verticalFOV,accuracy:0.00001)
            }
        }}
    }
    func testAllRailPositionsFullOrbitAndLayoutChanges() throws {
        for x:Float in [-1.2,0,1.2] { for z:Float in [-0.57,0,0.57] {
            var c=try XCTUnwrap(P01CameraMotion(shot:shot(x:x,z:z,yaw:1.3,side:0.02),layout:layout))
            c.pinch(0.5) // Include orbits limited by the nearest room wall.
            let start = c.pose, anchor = try XCTUnwrap(start.project(c.shot.cue, layout: layout))
            let radius = hypot(start.eye.x - x, start.eye.z - z)
            var previous=c.pose
            for _ in 0..<1440 {
                c.pan(.init(2 * .pi/(1440*0.00135),0))
                XCTAssertTrue(layout.legalEye(c.pose.eye))
                XCTAssertLessThan(simd_distance(previous.eye,c.pose.eye),0.03)
                let screen = try XCTUnwrap(c.pose.project(c.shot.cue, layout: layout))
                XCTAssertEqual(hypot(c.pose.eye.x - x, c.pose.eye.z - z), radius, accuracy: 0.00001)
                XCTAssertEqual(screen.x, anchor.x, accuracy: 0.00001)
                XCTAssertEqual(screen.y, anchor.y, accuracy: 0.00001)
                XCTAssertEqual(c.pose.pitch, start.pitch, accuracy: 0.00001)
                XCTAssertEqual(c.pose.eye.y,previous.eye.y)
                XCTAssertEqual(c.pose.verticalFOV,previous.verticalFOV)
                previous=c.pose
            }
            for size in [SIMD2<Float>(667,375),.init(1024,768),.init(768,1024),.init(600,768)] {
                var next=layout;next.viewport=size;next.insets = .init(60,42,60,18)
                c.setLayout(next)
                XCTAssertEqual(c.state.view,.thirdPerson)
                XCTAssertTrue(next.legalEye(c.pose.eye))
                XCTAssertEqual(c.state.height,0.65)
            }
        }}
    }
    func testOrbitReversalAndOldRecordingWithoutAxisVersion() throws {
        var camera = try XCTUnwrap(P01CameraMotion(shot: shot(x: 0.9, z: -0.5, side: 0.02), layout: layout))
        let start = camera.pose
        camera.pan(.init(100, 0))
        XCTAssertEqual(camera.state.observationYaw, 0.135, accuracy: 0.00001)
        camera.pan(.init(-100, 0))
        XCTAssertLessThan(simd_distance(start.eye, camera.pose.eye), 0.00001)
        XCTAssertLessThan(simd_distance(start.forward, camera.pose.forward), 0.00001)
        camera.pan(.init(0, -60))
        XCTAssertEqual(start.eye.y - camera.pose.eye.y, 0.1, accuracy: 0.001)

        // An omitted optional key is the wire format of an original v67 recording.
        var initial = camera.snapshot()
        initial.state.fixedAxisOrbit = nil
        initial.pose = try XCTUnwrap(P01CameraMotion.evaluate(state: initial.state, shot: initial.shot, layout: layout))
        let record = P01CameraMotion.Recording(geometryID: "old-orbit", initial: initial, layout: layout, inputs: [])
        let decoded = try JSONDecoder().decode(P01CameraMotion.Recording.self, from: JSONEncoder().encode(record))
        var replay = try XCTUnwrap(P01CameraMotion(recording: decoded))
        replay.pan(.init(100, 0))
        XCTAssertEqual(replay.state.observationYaw, 0.25, accuracy: 0.00001)
        let eye = replay.pose.eye - replay.shot.strike
        let expected = initial.state.distance * P01CameraMotion.legacyRadius(replay.shot.bearing + 0.25) / P01CameraMotion.legacyRadius(replay.shot.bearing)
        XCTAssertEqual(hypot(eye.x, eye.z), expected, accuracy: 0.00001)
    }

    func testRecordingRoundTripAndFocusDoesNotChangeAim() throws {
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(),layout:layout))
        _=c.select(.overview,animated:true);c.advance(to:0.2)
        let moving=P01CameraMotion.Recording(geometryID:"mid-transition",initial:c.snapshot(),layout:layout,inputs:[])
        var restored=try XCTUnwrap(P01CameraMotion(recording:JSONDecoder().decode(P01CameraMotion.Recording.self,from:JSONEncoder().encode(moving))))
        c.advance(to:0.5);restored.advance(to:0.5);XCTAssertEqual(c.pose,restored.pose)
        _=c.select(.thirdPerson,animated:false)
        XCTAssertFalse(c.hasPendingMotion)
        XCTAssertEqual(c.pose,P01CameraMotion.evaluate(state:c.state,shot:c.shot,layout:c.layout))
        c.advance(to:25)
        let initial=c.snapshot()
        let inputs=[P01CameraMotion.Input(time:25,kind:.view,animated:false,clearanceLift:0.08,view:.firstPerson),
                    .init(time:25.1,kind:.beginObservation),.init(time:25.2,kind:.pan,delta:.init(80,0)),
                    .init(time:25.5,kind:.release),.init(time:28,kind:.view,view:.thirdPerson),
                    .init(time:32,kind:.focus,point:.init(0.6,0.828575,0.3))]
        let record=P01CameraMotion.Recording(geometryID:"unit-test",initial:initial,layout:layout,inputs:inputs)
        let decoded=try JSONDecoder().decode(P01CameraMotion.Recording.self,from:JSONEncoder().encode(record))
        var replay=try XCTUnwrap(P01CameraMotion(recording:decoded))
        for event in inputs { c.apply(event); replay.apply(event) }
        c.advance(to:40);replay.advance(to:40)
        XCTAssertEqual(c.pose,replay.pose);XCTAssertEqual(c.shot,initial.shot)
        XCTAssertEqual(c.state.view,.thirdPerson)
        let target=try XCTUnwrap(c.pose.project(.init(0.6,0.828575,0.3),layout:layout))
        XCTAssertEqual(target.x,0.5,accuracy:0.00001);XCTAssertEqual(target.y,0.5,accuracy:0.00001)
    }

    func testInterruptedFirstPersonHeadReturnKeepsPresentedEye() throws {
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(),layout:layout))
        _=c.select(.overview,animated:false)
        _=c.select(.firstPerson,animated:true);c.advance(to:0.4)
        let visible=c.pose
        c.beginObservation();c.pan(.init(50,0));c.release()
        for frame in 1...240 {
            c.advance(to:0.4+Double(frame)/120)
            XCTAssertEqual(c.pose.eye,visible.eye)
            XCTAssertEqual(c.pose.verticalFOV,visible.verticalFOV)
        }
        XCTAssertLessThan(simd_distance(c.pose.forward,visible.forward),0.00001)
    }

    func testSnapshotResizesFromCurrentViewportAndRetainsDistancePreference() throws {
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(x:1.2,z:0.55,yaw:3.1),layout:layout))
        c.pinch(0.5);let saved=c.snapshot(),distance=c.state.distance
        c.beginObservation();XCTAssertEqual(c.state.distance,distance)
        var portrait=layout;portrait.viewport = .init(768,1024);portrait.insets = .init(80,60,80,40)
        c.setLayout(portrait)
        XCTAssertTrue(c.restore(saved))
        XCTAssertEqual(c.state.distance,distance)
        XCTAssertEqual(try XCTUnwrap(c.pose.project(c.shot.cue,layout:portrait)).y,0.67,accuracy:0.00001)
        XCTAssertNotEqual(c.pose.verticalFOV,saved.pose.verticalFOV)
        XCTAssertTrue(c.select(.firstPerson,animated:false))
        let fp=c.snapshot();c.setLayout(layout);XCTAssertTrue(c.restore(fp))
        XCTAssertEqual(try XCTUnwrap(c.pose.project(c.shot.cue,layout:layout)).y,0.70,accuracy:0.00001)
        c.beginObservation();c.pan(.init(50,0));c.setLayout(portrait)
        let resized=c.pose;c.pan(.init(0.01,0))
        XCTAssertEqual(c.pose.eye,resized.eye);XCTAssertEqual(c.pose.verticalFOV,resized.verticalFOV)
        XCTAssertLessThan(simd_distance(c.pose.forward,resized.forward),0.001)
    }

    func testCompactOverviewFramesHUDWithoutChangingRequestedHeight() throws {
        var compact=layout;compact.viewport = .init(667,375)
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(),layout:compact))
        XCTAssertTrue(c.select(.overview,animated:false))
        XCTAssertEqual(c.state.overviewHeight,1.8)
        XCTAssertEqual(c.state.overviewFramingLift,0)
        XCTAssertEqual(c.pose.eye.y,compact.surfaceY+1.8,accuracy:0.00001)
        for _ in 0..<720 {
            c.pan(.init(2 * .pi/(720*0.00135),0))
            for x in [-compact.tableHalfExtents.x,compact.tableHalfExtents.x] {
                for z in [-compact.tableHalfExtents.y,compact.tableHalfExtents.y] {
                    let p=try XCTUnwrap(c.pose.project(.init(x,compact.surfaceY,z),layout:compact))
                    XCTAssertGreaterThan(p.x,(compact.insets.x+8)/compact.viewport.x)
                    XCTAssertLessThan(p.x,1-(compact.insets.z+8)/compact.viewport.x)
                    XCTAssertGreaterThan(p.y,(compact.insets.y+8)/compact.viewport.y)
                    XCTAssertLessThan(p.y,1-(compact.insets.w+8)/compact.viewport.y)
                }
            }
        }
        c.setLayout(layout);XCTAssertEqual(c.state.overviewHeight,1.8)
        XCTAssertEqual(c.state.overviewFramingLift,0)
        var portrait=layout;portrait.viewport = .init(834,1194)
        c.setLayout(portrait);let saved=c.snapshot()
        XCTAssertTrue(c.restore(saved));XCTAssertEqual(c.pose,saved.pose)
    }
    func testManualAimAfterFocusConnectsFromVisiblePose() throws {
        var c=try XCTUnwrap(P01CameraMotion(shot:shot(),layout:layout))
        let initial=c.pose
        XCTAssertTrue(c.select(.thirdPerson,shot:shot(yaw:1)))
        XCTAssertEqual(c.pose,initial,"Selecting a different shaft must not publish a new pose before the connector")
        c.advance(to:10)
        c.focus(on:.init(0.5,0.828575,0.6));c.advance(to:20)
        let visible=c.pose
        c.updateShot(shot(yaw:0.1),manuallyAimed:true)
        XCTAssertEqual(c.pose,visible);XCTAssertTrue(c.hasPendingMotion)
        c.advance(to:30)
        XCTAssertGreaterThan(simd_dot(simd_normalize(SIMD2(c.pose.forward.x,c.pose.forward.z)),SIMD2(c.shot.aim.x,c.shot.aim.z)),0.99999)
    }

}

@MainActor
final class P01CameraIdleTransitionTests: XCTestCase {
    func testPlayerViewButtonsWakeIdleRendererInBothDirections() async throws {
        let vm = PositionPlayViewModel()
        vm.setAutomaticRecommendation(false)
        vm.setupScene()
        vm.enablePlayerCameraControls(policy: .p01Replayable)
        // Five-ball position captured while the standing and low-view buttons appeared unresponsive.
        let savedBoard = """
        {"board":{"onTable":{
          "cueBall":{"x":0.2922879457473755,"y":0.08993548154830933},
          "_1":{"x":0.3469245731830597,"y":0.48367851972579956},
          "_2":{"x":0.20072606205940247,"y":0.20295055210590363},
          "_4":{"x":0.06728388369083405,"y":0.44482749700546265},
          "_7":{"x":0.30602380633354187,"y":0.3154478371143341}}},
          "input":{"direction":[-0.47090733,0,0.8821827],"mode":"free","pocket":2,
                   "preference":"pocket","selectionSource":"automatic","spinX":0,"spinY":0,
                   "target":"_2","velocity":2},"manual":true}
        """
        let board = try JSONDecoder().decode(PositionPlayViewModel.SavedBoard.self, from: Data(savedBoard.utf8))
        try vm.restoreSavedBoard(board)
        XCTAssertEqual(Set(vm.onTableKeys), ["cueBall", "_1", "_2", "_4", "_7"])
        _ = ShotPlayCamera.setMode(.perspective3D, on: vm)
        XCTAssertEqual(vm.cameraMode, .perspective3D)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        let camera = try XCTUnwrap(vm.scene.cameraNode)
        XCTAssertTrue(rig.p01AnchoredTransitions)
        XCTAssertEqual(rig.twoViewMode, .thirdPerson)

        let windowScene = try XCTUnwrap(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        let window = UIWindow(windowScene: windowScene)
        let previousKeyWindow = windowScene.windows.first { $0.isKeyWindow }
        let view = SCNView()
        let controller = UIViewController()
        controller.view = view
        window.rootViewController = controller
        let coordinator = AngleSceneView.Coordinator(scene: vm.scene, cameraMode: .perspective3D,
                                                     interactionMode: .cameraControl)
        coordinator.scnView = view
        view.scene = vm.scene
        view.pointOfView = camera
        view.delegate = coordinator.frameDelegate
        window.makeKeyAndVisible()
        coordinator.startRenderLoop()
        defer {
            AngleSceneView.dismantleUIView(view, coordinator: coordinator)
            window.isHidden = true
            previousKeyWindow?.makeKey()
        }

        coordinator.updateContentActivity(false, cameraMode: .perspective3D)
        try await waitFor("initial rendered scene to become idle") {
            coordinator.frameDelegate.completedFrameNumber > 0
                && coordinator.isDisplayLinkPaused && !view.isPlaying && !rig.isTransitioning
        }
        var previousEye = camera.simdWorldPosition
        for selected: CameraRig.PlayerView in [.firstPerson, .thirdPerson] {
            let initialFrame = coordinator.frameDelegate.completedFrameNumber
            let initialCallback = coordinator.displayLinkCallbackCount

            // Use the same request and third-person reset policy as the P01 button.
            XCTAssertTrue(vm.requestPlayerView(selected, resetThirdPerson: selected == .thirdPerson))
            XCTAssertFalse(coordinator.isDisplayLinkPaused, "The view selection must wake the idle clock")
            try await waitFor("\(selected) to render and return to idle") {
                coordinator.displayLinkCallbackCount > initialCallback
                    && coordinator.frameDelegate.completedFrameNumber > initialFrame
                    && coordinator.isDisplayLinkPaused && !view.isPlaying && !rig.isTransitioning
            }
            XCTAssertEqual(rig.twoViewMode, selected)
            XCTAssertTrue(view.pointOfView === camera)
            XCTAssertGreaterThan(simd_distance(camera.simdWorldPosition, previousEye), 0.05)
            previousEye = camera.simdWorldPosition
        }
    }

    private func waitFor(_ condition: String, until predicate: () -> Bool) async throws {
        let deadline = CACurrentMediaTime() + 8
        while !predicate() {
            guard CACurrentMediaTime() < deadline else {
                throw WaitTimeout(condition: condition)
            }
            try await Task.sleep(nanoseconds: 16_000_000)
        }
    }

    private struct WaitTimeout: Error {
        let condition: String
    }
}
final class P01StanceTests: XCTestCase {
    typealias Camera = P01CameraMotion

    func camera(_ size: SIMD2<Float> = .init(874,402), elevation: Float = 0.05,
                x: Float = 0, z: Float = 0, side: Float = 0) throws -> Camera {
        let layout = Camera.Layout(viewport: size, insets: .zero, surfaceY: 0.8,
            tableHalfExtents: .init(1.405481,0.7775), roomHalfExtents: .init(3.65,2.65),
            ceilingY: 3.6, ballRadius: 0.028575, aimLensAspect: Camera.dailyAimLensAspect)
        let cue = SIMD3<Float>(x,0.828575,z)
        return try XCTUnwrap(Camera(shot: .init(cue: cue, strike: cue + SIMD3(0,0,side),
            aim: .init(1,0,0), elevation: elevation), layout: layout, anchoredTransitions: true,
            firstPersonSetback: 1.482575, generalTiming: .selectionMatchedV1, followsCueElevation: true))
    }

    func testBothDirections() throws {
        var c = try camera()
        for view in [Camera.View.firstPerson, .thirdPerson] {
            let start = c.pose
            var original = c
            XCTAssertTrue(original.select(view, resetThirdPerson: true, naturalStance: false))
            let old = try XCTUnwrap(original.snapshot().motion)
            original.advance(to: old.start + old.duration + 0.01)
            let end = original.pose
            XCTAssertTrue(c.select(view, resetThirdPerson: true))
            XCTAssertEqual(c.pose, start)
            let m = try XCTUnwrap(c.snapshot().motion)
            let down = view == .firstPerson
            XCTAssertEqual(m.duration, down ? 1.025 : 0.95, accuracy: 0.001)
            let sign: Float = down ? -1 : 1
            var prior = c.pose
            var maxSpeed: Float = 0
            for frame in 0...240 {
                c.advance(to: m.start + m.duration * Double(frame)/240)
                XCTAssertTrue(c.layout.legalEye(c.pose.eye))
                let dy = (c.pose.eye.y - prior.eye.y) * sign
                XCTAssertGreaterThanOrEqual(dy, -0.000001)
                maxSpeed = max(maxSpeed, dy * 240 / Float(m.duration))
                if frame == 120 {
                    let progress = (c.pose.eye.y-start.eye.y)/(end.eye.y-start.eye.y)
                    let forward = (c.pose.eye.x-start.eye.x)/(end.eye.x-start.eye.x)
                    XCTAssertEqual(progress, down ? 0.54 : 0.47, accuracy: 0.002)
                    XCTAssertEqual(forward, down ? 0.627 : 0.384, accuracy: 0.004)
                }
                prior = c.pose
            }
            XCTAssertLessThanOrEqual(maxSpeed, 1.81)
            XCTAssertEqual(c.pose, end)
            XCTAssertFalse(c.hasPendingMotion)
            print("Stance", view, old.duration, m.duration, "peak", maxSpeed)
        }
    }

    func testReversalAndManualControl() throws {
        for t in [0.08, 0.26, 0.34, 0.55, 0.62] {
            var c = try camera()
            let home = c.pose
            XCTAssertTrue(c.select(.firstPerson))
            c.advance(to: t-0.001)
            let y = c.pose.eye.y
            c.advance(to: t)
            let start = c.pose
            XCTAssertTrue(c.select(.thirdPerson, resetThirdPerson: true))
            XCTAssertEqual(c.pose, start)
            c.advance(to: t+0.001)
            XCTAssertEqual((c.pose.eye.y-start.eye.y)*1000, (start.eye.y-y)*1000, accuracy: 0.03)
            var manual = c
            let visible = manual.pose
            manual.beginObservation()
            XCTAssertEqual(visible, manual.pose)
            manual.pan(.init(30,0))
            let taken = manual.pose
            XCTAssertNotEqual(taken, visible)
            manual.advance(to: 3)
            XCTAssertEqual(taken, manual.pose)
            var repeated = c
            for i in 1...8 {
                repeated.advance(to: t+Double(i)*0.015)
                let from = repeated.pose
                XCTAssertTrue(repeated.select(i%2 == 1 ? .firstPerson : .thirdPerson,
                                               resetThirdPerson: true))
                XCTAssertEqual(repeated.pose, from)
            }
            repeated.advance(to: 3)
            XCTAssertEqual(repeated.pose, home)
            c.advance(to: 3)
            XCTAssertEqual(home, c.pose)
        }
    }

    func testLayoutOrbitAndClearance() throws {
        var count = 0
        for size in [SIMD2<Float>(874,402), .init(667,375), .init(1024,768), .init(768,1024)] {
            for elevation: Float in [0.05,0.25,0.4] {
                for offset: Float in [0, 500, -1400] {
                    var c = try camera(size, elevation: elevation, x: -1.1, z: 0.57, side: 0.01)
                    if offset != 0 { c.pan(.init(offset, 40)); c.pinch(1.15, preservingPitch: true) }
                    for view in [Camera.View.firstPerson,.thirdPerson] {
                        let start = c.pose
                        var baseline = c
                        let threshold = Float(0.98)
                        let clear: (SIMD3<Float>, [SIMD3<Float>]) -> Bool = { eye,_ in eye.y > threshold }
                        XCTAssertTrue(baseline.select(view, animated: false, resetThirdPerson: true, clear: clear))
                        XCTAssertTrue(c.select(view, resetThirdPerson: true, clear: clear))
                        XCTAssertEqual(start,c.pose)
                        let m = try XCTUnwrap(c.snapshot().motion)
                        XCTAssertNotNil(m.stance)
                        if elevation >= 0.25 { XCTAssertEqual(m.stance?.bend, 0) }
                        for i in 1...120 {
                            c.advance(to: m.start + m.duration * Double(i)/120, clear: clear)
                            XCTAssertTrue(c.layout.legalEye(c.pose.eye))
                            XCTAssertNotNil(c.pose.project(c.shot.cue, layout: c.layout))
                        }
                        XCTAssertEqual(baseline.pose, c.pose)
                        XCTAssertEqual(c.shot,baseline.shot)
                        count += 1
                    }
                }
            }
        }
        XCTAssertEqual(count,72)
    }

    func testReplayAndScope() throws {
        var c = try camera()
        let input = Camera.Input(time: 0, kind: .view, view: .firstPerson, naturalStance: true)
        let record = Camera.Recording(geometryID: "stance", initial: c.snapshot(), layout: c.layout, inputs: [input])
        let decoded = try JSONDecoder().decode(Camera.Recording.self, from: JSONEncoder().encode(record))
        var replay = try XCTUnwrap(Camera(recording: decoded))
        replay.apply(try XCTUnwrap(decoded.inputs.first))
        XCTAssertTrue(c.select(.firstPerson))
        c.advance(to: 0.31)
        let m = try XCTUnwrap(c.snapshot().motion)
        XCTAssertTrue(c.select(.firstPerson))
        XCTAssertEqual(c.snapshot().motion?.start,m.start)
        for i in 32...120 {
            replay.advance(to: Double(i)/100)
            c.advance(to: Double(i)/100)
            XCTAssertEqual(c.pose, replay.pose)
        }
        var old = try camera()
        let oldInput = Camera.Input(time: 0, kind: .view, view: .firstPerson)
        let encoded = try JSONEncoder().encode(oldInput)
        XCTAssertFalse(String(decoding: encoded, as: UTF8.self).contains("naturalStance"))
        old.apply(try JSONDecoder().decode(Camera.Input.self, from: encoded))
        XCTAssertNil(old.snapshot().motion?.stance)
        XCTAssertEqual(try XCTUnwrap(old.snapshot().motion).duration, 0.477458, accuracy: 0.001)
        XCTAssertTrue(c.select(.thirdPerson, animated: false))
        XCTAssertFalse(c.hasPendingMotion)
        c.pan(.init(400,0))
        XCTAssertTrue(c.select(.thirdPerson))
        XCTAssertNil(c.snapshot().motion?.stance)
        c.watchBreak(animated: true, duration: 1.5)
        XCTAssertNil(c.snapshot().motion?.stance)
    }
}

final class P01CameraTimingV74Tests: XCTestCase {
    private let layout = P01CameraMotion.Layout(viewport: .init(874,402), insets: .init(128,42,128,18),
        surfaceY: 0.8, tableHalfExtents: .init(1.405481,0.7775), roomHalfExtents: .init(3.65,2.65),
        ceilingY: 3.6, ballRadius: 0.028575, aimLensAspect: P01CameraMotion.dailyAimLensAspect)
    private func shot(_ degrees: Float = 0) -> P01CameraMotion.Shot {
        let a = degrees * .pi / 180, p = SIMD3<Float>(0,0.828575,0)
        return .init(cue:p,strike:p,aim:.init(cos(a),0,sin(a)),elevation:0.05)
    }
    private func camera(modern: Bool = true) throws -> P01CameraMotion {
        try XCTUnwrap(P01CameraMotion(shot:shot(),layout:layout,anchoredTransitions:true,
            firstPersonSetback:1.482575,generalTiming:modern ? .selectionMatchedV1 : nil))
    }
    func testSelectionSamplesRemainUnchanged() throws {
        for angle: Float in [0.1,1,5,15,30,90,150,180] {
            var old=try camera(modern:false), new=try camera()
            for c in [false,true] {
                if c { XCTAssertTrue(new.selectTarget(shot:shot(angle),preservesVisiblePose:false,turnPace:.selection120)) }
                else { XCTAssertTrue(old.selectTarget(shot:shot(angle),preservesVisiblePose:false,turnPace:.selection120)) }
            }
            let duration=try XCTUnwrap(old.snapshot().motion).duration
            XCTAssertEqual(try XCTUnwrap(new.snapshot().motion).duration,duration)
            for i in 0...100 {
                let time=duration * Double(i)/100
                old.advance(to:time);new.advance(to:time)
                XCTAssertEqual(new.pose,old.pose,"Selection path and clock must remain bit-identical")
            }
        }
    }
    func testGeneralOrbitMatchesSelectionTiming() throws {
        for angle: Float in [0.1,1,5,15,30,90,150,180] {
            var a=try camera(),b=a
            XCTAssertTrue(a.select(.thirdPerson,shot:shot(angle),resetThirdPerson:true))
            XCTAssertTrue(b.select(.thirdPerson,shot:shot(angle),turnPace:.selection120,resetThirdPerson:true))
            let duration=try XCTUnwrap(a.snapshot().motion).duration
            XCTAssertEqual(duration,try XCTUnwrap(b.snapshot().motion).duration,accuracy:0.00002)
            for i in 0...100 {
                a.advance(to:duration*Double(i)/100);b.advance(to:duration*Double(i)/100)
                XCTAssertLessThan(simd_distance(a.pose.eye,b.pose.eye),0.0001)
            }
        }
    }
    func testInterruptsStartAtVisiblePoseAndDoNotAccumulateDelay() throws {
        for fraction in [0.2,0.5,0.8] {
            var c=try camera()
            XCTAssertTrue(c.selectTarget(shot:shot(150),preservesVisiblePose:false,turnPace:.selection120))
            let first=try XCTUnwrap(c.snapshot().motion)
            c.advance(to:first.duration*fraction)
            c.beginObservation();c.pan(.init(80,25));c.release()
            XCTAssertFalse(c.hasPendingMotion)
            let visible=c.pose
            XCTAssertTrue(c.select(.thirdPerson,resetThirdPerson:true))
            let m=try XCTUnwrap(c.snapshot().motion)
            XCTAssertEqual(m.origin,visible)
            XCTAssertLessThanOrEqual(m.duration,1.17)
            c.advance(to:m.start+m.duration)
            XCTAssertFalse(c.hasPendingMotion)
            for _ in 0..<3 {
                c.pan(.init(80,25));let visible=c.pose
                XCTAssertTrue(c.select(.thirdPerson,resetThirdPerson:true))
                let m=try XCTUnwrap(c.snapshot().motion)
                XCTAssertEqual(m.origin,visible)
                XCTAssertLessThan(m.duration,0.4)
                c.advance(to:m.start+m.duration)
            }
        }
    }
    func testRepeatedRequestKeepsArrivalButChangedTargetRedirects() throws {
        var c=try camera()
        XCTAssertTrue(c.select(.thirdPerson,shot:shot(150),resetThirdPerson:true))
        let original=try XCTUnwrap(c.snapshot().motion)
        for i in 1...10 {
            c.advance(to:Double(i)*0.1)
            XCTAssertTrue(c.select(.thirdPerson,resetThirdPerson:true))
            let m=try XCTUnwrap(c.snapshot().motion)
            XCTAssertEqual(m.start,original.start);XCTAssertEqual(m.duration,original.duration)
        }
        let visible=c.pose
        XCTAssertTrue(c.select(.thirdPerson,shot:shot(-120),resetThirdPerson:true))
        let redirected=try XCTUnwrap(c.snapshot().motion)
        XCTAssertEqual(redirected.start,c.time);XCTAssertEqual(redirected.origin,visible)
        c.advance(to:redirected.start+redirected.duration)
        XCTAssertFalse(c.hasPendingMotion)
        XCTAssertTrue(c.select(.thirdPerson,resetThirdPerson:true));XCTAssertFalse(c.hasPendingMotion)
        c.pan(.init(80,0));XCTAssertTrue(c.select(.thirdPerson,resetThirdPerson:true));XCTAssertTrue(c.hasPendingMotion)
    }
    func testLayoutAndContextAreNotDeduplicated() throws {
        var rebound=try camera()
        XCTAssertTrue(rebound.select(.thirdPerson,shot:shot(150),resetThirdPerson:true))
        rebound.advance(to:0.3)
        rebound.updateShot(shot(90),manuallyAimed:false)
        rebound.updateShot(shot(150),manuallyAimed:false)
        XCTAssertTrue(rebound.select(.thirdPerson,resetThirdPerson:true))
        XCTAssertEqual(rebound.snapshot().motion?.start,0.3,"A shot revision invalidates an earlier request identity")
        var c=try camera()
        XCTAssertTrue(c.select(.thirdPerson,shot:shot(150),resetThirdPerson:true));c.advance(to:0.3)
        var changed=layout;changed.viewport = .init(600,500)
        c.setLayout(changed)
        c.setLayout(layout) // Returning to the old size still represents a new layout revision.
        XCTAssertTrue(c.select(.thirdPerson,resetThirdPerson:true))
        XCTAssertEqual(c.snapshot().motion?.start,0.3)
        let context=UUID();c.setContext(context)
        XCTAssertFalse(c.hasPendingMotion)
        XCTAssertTrue(c.select(.thirdPerson,resetThirdPerson:true))
        XCTAssertEqual(c.snapshot().motion?.destination?.context,context)
    }
    func testRadialHeightLensAndFirstPersonDollyHaveFiniteBudgets() throws {
        for (distance,height,fov) in [(Float(2.6),Float(0.65),Float(0)),(1.65,1.4,0),(1.65,0.65,75)] {
            let base=try camera();var snap=base.snapshot()
            snap.state.distance=distance;snap.state.height=height
            if fov>0 { snap.state.observationHorizontalFOV=fov }
            snap.pose=try XCTUnwrap(P01CameraMotion.evaluate(state:snap.state,shot:snap.shot,layout:layout))
            var c=try XCTUnwrap(P01CameraMotion(recording:.init(geometryID:"v74",initial:snap,layout:layout,inputs:[])))
            XCTAssertTrue(c.select(.thirdPerson,resetThirdPerson:true))
            let m=try XCTUnwrap(c.snapshot().motion)
            XCTAssertGreaterThanOrEqual(m.duration,0.32);XCTAssertLessThan(m.duration,0.6)
            var prior=c.pose
            let dt=m.duration/1000
            for i in 1...1000 {
                c.advance(to:m.start+Double(i)*dt)
                XCTAssertTrue(layout.legalEye(c.pose.eye))
                XCTAssertLessThanOrEqual(abs(c.pose.eye.y-prior.eye.y)/Float(dt),1.81)
                XCTAssertLessThanOrEqual(abs(c.pose.pitch-prior.pitch)/Float(dt),.pi/2+0.02)
                XCTAssertLessThanOrEqual(abs(c.pose.verticalFOV-prior.verticalFOV)/Float(dt),40.1)
                prior=c.pose
            }
        }
        var c=try camera();XCTAssertTrue(c.select(.firstPerson,animated:false));c.pinch(0.5,preservingPitch:true)
        XCTAssertTrue(c.select(.firstPerson));XCTAssertGreaterThanOrEqual(try XCTUnwrap(c.snapshot().motion).duration,0.32)
    }
    func testRecordingAndInFlightSnapshotAreCadenceIndependent() throws {
        let base=try camera()
        let inputs: [P01CameraMotion.Input] = [
            .init(time:0,kind:.view,view:.thirdPerson,shot:shot(150),resetThirdPerson:true),
            .init(time:0.35,kind:.beginObservation),.init(time:0.35,kind:.pan,delta:.init(80,25)),
            .init(time:0.5,kind:.view,view:.thirdPerson,resetThirdPerson:true),
            .init(time:0.7,kind:.view,view:.thirdPerson,resetThirdPerson:true)]
        let recording=P01CameraMotion.Recording(geometryID:"v74",initial:base.snapshot(),layout:layout,inputs:inputs)
        let encoded=try JSONEncoder().encode(recording)
        let decoded=try JSONDecoder().decode(P01CameraMotion.Recording.self,from:encoded)
        let checkpoints=[0.2,0.4,0.6,0.8,1.0,1.2,1.4,2.0]
        var expected:[Double:P01CameraMotion.Pose]=[:]
        for t in checkpoints {
            var reference=try XCTUnwrap(P01CameraMotion(recording:decoded))
            for input in inputs where input.time<=t { reference.apply(input) }
            reference.advance(to:t);expected[t]=reference.pose
        }
        let schedules=[30.0,60,120].map { hz in (0...Int(hz*2)).map { Double($0)/hz } }
            + [[0,0.037,0.113,0.277,0.301,0.411,0.778,1.24,1.256,1.97,2]]
        for schedule in schedules {
            var c=try XCTUnwrap(P01CameraMotion(recording:decoded));var cursor=0
            for t in Set(schedule+checkpoints).sorted() {
                while cursor<inputs.count && inputs[cursor].time<=t { c.apply(inputs[cursor]);cursor+=1 }
                c.advance(to:t)
                if let pose=expected[t] { XCTAssertEqual(c.pose,pose) }
            }
            XCTAssertFalse(c.hasPendingMotion)
        }
        var c=try camera();XCTAssertTrue(c.select(.thirdPerson,shot:shot(150),resetThirdPerson:true));c.advance(to:0.4)
        let saved=P01CameraMotion.Recording(geometryID:"v74",initial:c.snapshot(),layout:layout,inputs:[])
        let replay=try JSONDecoder().decode(P01CameraMotion.Recording.self,from:JSONEncoder().encode(saved))
        var resumed=try XCTUnwrap(P01CameraMotion(recording:replay))
        for time in [0.41,0.55,0.9,1.1,1.41,2] {
            c.advance(to:time);resumed.advance(to:time);XCTAssertEqual(c.pose,resumed.pose)
        }
    }
    func testBoundaryMixedPathsAndMovingAnchorsStayLegal() throws {
        for x: Float in [-1.2,0,1.2] { for z: Float in [-0.57,0.57] {
            for angle: Float in [-175,-90,90,175] {
                var c=try camera();var target=shot(angle)
                target.cue += .init(x,0,z);target.strike=target.cue
                c.pinch(0.5,preservingPitch:true);c.pan(.init(250,120))
                XCTAssertTrue(c.select(.thirdPerson,shot:target,resetThirdPerson:true))
                let m=try XCTUnwrap(c.snapshot().motion)
                XCTAssertLessThan(m.duration,4)
                var previous=c.pose
                var previousCenter=m.framing!.start
                let dt=Float(m.duration/500)
                for i in 0...500 {
                    c.advance(to:m.start+m.duration*Double(i)/500)
                    XCTAssertTrue(layout.legalEye(c.pose.eye))
                    XCTAssertTrue([c.pose.rotation.x,c.pose.rotation.y,c.pose.rotation.z,c.pose.rotation.w].allSatisfy(\.isFinite))
                    XCTAssertTrue(c.pose.verticalFOV.isFinite)
                    let center=m.framing!.point(at:m.blend(at:c.time))
                    XCTAssertGreaterThan(hypot(c.pose.eye.x-center.x,c.pose.eye.z-center.z),0.1)
                    if i>0 {
                        let from=previous.eye-previousCenter,to=c.pose.eye-center
                        let radial=abs(hypot(to.x,to.z)-hypot(from.x,from.z))/dt
                        XCTAssertLessThanOrEqual(radial,3.15,"Sampled radial rate near a clipped boundary")
                        XCTAssertLessThanOrEqual(abs(c.pose.eye.y-previous.eye.y)/dt,1.89)
                        XCTAssertLessThanOrEqual(abs(c.pose.pitch-previous.pitch)/dt,.pi/2*1.05)
                    }
                    previous=c.pose;previousCenter=center
                }
                XCTAssertFalse(c.hasPendingMotion)
            }
        }}
    }
    func testSynchronousFocusCancelsNewMotionAndOldFocusRecordingsKeepTiming() throws {
        var modern=try camera(),old=try camera(modern:false)
        XCTAssertTrue(modern.select(.thirdPerson,shot:shot(150),resetThirdPerson:true))
        modern.advance(to:0.2)
        let input=P01CameraMotion.Input(time:0.2,kind:.focus,animated:false,point:.init(0.4,0.828575,0.3))
        modern.apply(input)
        XCTAssertFalse(modern.hasPendingMotion)
        let expected=try XCTUnwrap(P01CameraMotion.evaluate(state:modern.state,shot:modern.shot,layout:layout))
        XCTAssertEqual(modern.pose,expected)
        old.apply(input)
        XCTAssertTrue(old.hasPendingMotion,"Old recorded focus inputs keep their historical animated behavior")
    }
    func testOldRecordingsAndDedicatedBreakTimingRemainUnchanged() throws {
        var old=try camera(modern:false)
        let data=try JSONEncoder().encode(old.snapshot())
        XCTAssertFalse(String(decoding:data,as:UTF8.self).contains("generalTiming"))
        let decoded=try JSONDecoder().decode(P01CameraMotion.Snapshot.self,from:data)
        var replay=try XCTUnwrap(P01CameraMotion(recording:.init(geometryID:"old",initial:decoded,layout:layout,inputs:[])))
        XCTAssertTrue(replay.select(.thirdPerson,shot:shot(150),resetThirdPerson:true))
        XCTAssertEqual(try XCTUnwrap(replay.snapshot().motion).duration,4.6116,accuracy:0.001)
        var modern=try camera()
        old.pan(.init(200,60));modern.pan(.init(200,60))
        old.watchBreak(animated:true,duration:1.5);modern.watchBreak(animated:true,duration:1.5)
        XCTAssertEqual(modern.snapshot().motion?.duration,1.5)
        for i in 0...100 { let t=Double(i)*1.5/100;old.advance(to:t);modern.advance(to:t);XCTAssertEqual(old.pose,modern.pose) }
        modern.pan(.init(200,0));XCTAssertTrue(modern.select(.thirdPerson,animated:false,resetThirdPerson:true))
        XCTAssertFalse(modern.hasPendingMotion)
    }
}


/// Exact comparison against the frozen pre-optimization sampling formulas.
/// Reference source SHA-256: 6745cbfaea93086a5382715ec7ebac7d42abd50299fca5aff81e20ebc6d50041.
final class P01PreparedFramingEquivalenceTests: XCTestCase {
    private typealias Pose = P01CameraMotion.Pose
    private typealias Layout = P01CameraMotion.Layout
    private typealias FramingPath = P01CameraMotion.FramingPath
    private typealias TurnPace = P01CameraMotion.TurnPace

    private func camera(layout: Layout, variant: Int, modern: Bool) throws -> P01CameraMotion {
        let cue = SIMD3<Float>(0, layout.surfaceY + layout.ballRadius, 0)
        let shot = P01CameraMotion.Shot(cue: cue, strike: cue, aim: .init(1, 0, 0), elevation: 0.05)
        var camera = try XCTUnwrap(P01CameraMotion(shot: shot, layout: layout, anchoredTransitions: true,
            firstPersonSetback: 1.482575, generalTiming: modern ? .selectionMatchedV1 : nil,
            followsCueElevation: true))
        if variant == 1 { XCTAssertTrue(camera.select(.firstPerson, animated: false)) }
        if variant == 2 {
            camera.pan(.init(230, 85))
            camera.pinch(0.65, preservingPitch: true)
        }
        if variant == 3 { XCTAssertTrue(camera.select(.overview, animated: false)) }
        let degrees: [Float] = [150, -175, 90, 30]
        let x: [Float] = [0.8, -1.15, 1.2, -0.3]
        let z: [Float] = [-0.3, 0.57, -0.57, 0.4]
        let elevations: [Float] = [0.05, 0.6, 0.9, 0.05]
        let yaw = degrees[variant] * .pi / 180
        let targetCue = SIMD3<Float>(x[variant], cue.y, z[variant])
        let target = P01CameraMotion.Shot(cue: targetCue, strike: targetCue,
            aim: .init(cos(yaw), 0, sin(yaw)), elevation: elevations[variant], addressButtOffset: 1.482575)
        // This reference evaluates the recorded pre-stance clock and unbent path.
        XCTAssertTrue(camera.select(.thirdPerson, shot: target, resetThirdPerson: true, naturalStance: false))
        return camera
    }

    private var layouts: [Layout] {
        [SIMD2<Float>(874, 402), SIMD2<Float>(1366, 1024)].map {
            .init(viewport: $0, insets: .init(128, 42, 128, 18), surfaceY: 0.8,
                  tableHalfExtents: .init(1.405481, 0.7775), roomHalfExtents: .init(3.65, 2.65),
                  ceilingY: 3.6, ballRadius: 0.028575, aimLensAspect: P01CameraMotion.dailyAimLensAspect)
        }
    }

    private func assertSameBits(_ actual: Pose, _ expected: Pose, file: StaticString = #filePath, line: UInt = #line) {
        let a = [actual.eye.x, actual.eye.y, actual.eye.z, actual.rotation.x, actual.rotation.y,
                 actual.rotation.z, actual.rotation.w, actual.verticalFOV]
        let e = [expected.eye.x, expected.eye.y, expected.eye.z, expected.rotation.x, expected.rotation.y,
                 expected.rotation.z, expected.rotation.w, expected.verticalFOV]
        XCTAssertEqual(a.map(\.bitPattern), e.map(\.bitPattern), file: file, line: line)
    }

    func testPreparedFramingKeepsAll96ChannelTimesAndVisiblePosesExact() throws {
        for layout in layouts { for variant in 0..<4 {
            var camera = try camera(layout: layout, variant: variant, modern: true)
            let motion = try XCTUnwrap(camera.snapshot().motion)
            let framing = try XCTUnwrap(motion.framing)
            let target = try XCTUnwrap(P01CameraMotion.evaluate(state: camera.state, shot: camera.shot, layout: layout))
            let expected = try XCTUnwrap(Self.channelTimes(from: motion.origin, to: target, framing: framing, layout: layout))
            let actual = try XCTUnwrap(motion.channelTimes)
            XCTAssertEqual(actual.count, 97)
            XCTAssertEqual(actual.map(\.bitPattern), expected.map(\.bitPattern))
            XCTAssertEqual(motion.duration.bitPattern, max(0.32, expected.last! + 0.16).bitPattern)
            for step in 0...96 {
                let time = motion.start + motion.duration * Double(step) / 96
                let reference = try XCTUnwrap(Self.framedPose(from: motion.origin, to: target, along: framing,
                    at: motion.blend(at: time), layout: layout))
                camera.advance(to: time)
                assertSameBits(camera.pose, reference)
            }
            XCTAssertFalse(camera.hasPendingMotion)
        }}
    }

    func testPreparedFramingKeeps48SampleLegacyDurationAndVisiblePosesExact() throws {
        for layout in layouts { for variant in 0..<4 {
            var camera = try camera(layout: layout, variant: variant, modern: false)
            let motion = try XCTUnwrap(camera.snapshot().motion)
            let framing = try XCTUnwrap(motion.framing)
            let target = try XCTUnwrap(P01CameraMotion.evaluate(state: camera.state, shot: camera.shot, layout: layout))
            XCTAssertNil(motion.channelTimes)
            let length = simd_distance(motion.origin.eye, target.eye) + 4 * motion.lift
            let angle = abs(Self.angleDelta(motion.origin.yaw, target.yaw)) + abs(target.pitch - motion.origin.pitch) + 2 * motion.lift
            let base = max(0.25, 1.875 * Double(length) / 1.8, 1.875 * Double(angle) / (.pi / 2),
                1.875 * Double(abs(target.verticalFOV - motion.origin.verticalFOV)) / 40)
            let expected = max(base, Self.framedDuration(from: motion.origin, to: target, along: framing, layout: layout))
            XCTAssertEqual(motion.duration.bitPattern, expected.bitPattern)
            for step in 0...48 {
                let time = motion.start + motion.duration * Double(step) / 48
                let reference = try XCTUnwrap(Self.framedPose(from: motion.origin, to: target, along: framing,
                    at: motion.blend(at: time), layout: layout))
                camera.advance(to: time)
                assertSameBits(camera.pose, reference)
            }
            XCTAssertFalse(camera.hasPendingMotion)
        }}
    }

    // Frozen formulas below deliberately do not use PreparedFraming.
    private static func angleDelta(_ a: Float, _ b: Float) -> Float { atan2(sin(b-a),cos(b-a)) }
    private static func framedPose(from origin: Pose, to target: Pose, along framing: FramingPath,
                                   at blend: Float, layout: Layout) -> Pose? {
        if blend <= 0 { return layout.legalEye(origin.eye) ? origin : nil }
        if blend >= 1 { return layout.legalEye(target.eye) ? target : nil }
        guard let start = origin.project(framing.start, layout: layout),
              let end = target.project(framing.end, layout: layout) else { return nil }

        // Interpolate around the framed subject so switching from the other side
        // of the table cannot send the eye through that point.
        let point = framing.point(at: blend)
        let from = origin.eye - framing.start, to = target.eye - framing.end
        let fromYaw = atan2(from.z, from.x), toYaw = atan2(to.z, to.x)
        let bearing = fromYaw + angleDelta(fromYaw, toYaw) * blend
        let back = SIMD2<Float>(cos(bearing), sin(bearing))
        let fromRadius = hypot(from.x, from.z), toRadius = hypot(to.x, to.z)
        let preferredRadius = fromRadius + (toRadius - fromRadius) * blend
        let wallX = abs(back.x) > 0.00001
            ? (layout.roomHalfExtents.x - (back.x > 0 ? point.x : -point.x)) / abs(back.x) : Float.infinity
        let wallZ = abs(back.y) > 0.00001
            ? (layout.roomHalfExtents.y - (back.y > 0 ? point.z : -point.z)) / abs(back.y) : Float.infinity
        let radius = min(preferredRadius, min(wallX, wallZ) - 0.0001)
        guard radius > 0.001 else { return nil }
        let eye = SIMD3<Float>(point.x + radius * back.x,
                               origin.eye.y + (target.eye.y - origin.eye.y) * blend,
                               point.z + radius * back.y)
        guard layout.legalEye(eye) else { return nil }

        let screen = start + (end - start) * blend
        let fov = origin.verticalFOV + (target.verticalFOV - origin.verticalFOV) * blend
        let tangent = tan(fov * .pi / 360)
        let ray = simd_normalize(SIMD3<Float>((2 * screen.x - 1) * tangent * layout.aspect,
                                              (1 - 2 * screen.y) * tangent, -1))
        let delta = point - eye
        // With zero roll the camera's right vector stays in XZ. Match that
        // component first, then solve pitch from the remaining forward depth.
        let rightRatio = simd_length(delta) * ray.x / radius
        let yaw = bearing - asin(min(0.999999, max(-0.999999, rightRatio)))
        let forwardDepth = -cos(yaw) * delta.x - sin(yaw) * delta.z
        let pitch = atan2(delta.y, forwardDepth) + atan((2 * screen.y - 1) * tangent)
        return .looking(eye: eye, yaw: yaw, pitch: pitch, verticalFOV: fov)
    }

    /// Independent channels preserve the accepted orbit speed. In particular,
    /// tangential eye travel is not subjected to the old 1.8 m/s chord limit.
    private static func channelTimes(from origin: Pose, to target: Pose, framing: FramingPath?,
                                     layout: Layout) -> [Double]? {
        let steps = 96
        var times = [0.0]
        var previous = origin
        for step in 1...steps {
            let u = Float(step) / Float(steps)
            let current: Pose
            var travel: Double
            if let framing {
                guard let p = framedPose(from: origin, to: target, along: framing, at: u, layout: layout) else { return nil }
                current = p
                let a = previous.eye - framing.point(at: Float(step - 1) / Float(steps))
                let b = current.eye - framing.point(at: u)
                let orbit = abs(angleDelta(atan2(a.z, a.x), atan2(b.z, b.x)))
                let radial = abs(hypot(b.x, b.z) - hypot(a.x, a.z))
                let anchor = simd_distance(framing.start, framing.end) / Float(steps)
                travel = max(Double(orbit) / TurnPace.selection120.radiansPerSecond,
                             Double(radial) / 3, Double(anchor) / 3)
            } else {
                current = .looking(eye: simd_mix(origin.eye, target.eye, SIMD3(repeating: u)),
                    yaw: origin.yaw + angleDelta(origin.yaw, target.yaw) * u,
                    pitch: origin.pitch + (target.pitch - origin.pitch) * u,
                    verticalFOV: origin.verticalFOV + (target.verticalFOV - origin.verticalFOV) * u)
                travel = Double(simd_distance(current.eye, previous.eye)) / 1.8
            }
            travel = max(travel,
                Double(abs(angleDelta(previous.yaw, current.yaw))) / TurnPace.selection120.radiansPerSecond,
                Double(abs(current.eye.y - previous.eye.y)) / 1.8,
                Double(abs(current.pitch - previous.pitch)) / (.pi / 2),
                Double(abs(current.verticalFOV - previous.verticalFOV)) / 40)
            times.append(times.last! + travel)
            previous = current
        }
        return times
    }

    private static func framedDuration(from origin: Pose, to target: Pose, along framing: FramingPath,
                                       layout: Layout) -> Double {
        // The moving anchor and room boundary bend the path. Estimate the
        // largest local rate at construction time instead of treating it as a chord.
        let steps = 48
        var previous = origin
        var maximumSeconds: Float = 0
        for step in 1...steps {
            guard let current = framedPose(from: origin, to: target, along: framing,
                                           at: Float(step) / Float(steps), layout: layout) else { return 0 }
            let distance = simd_distance(previous.eye, current.eye)
            let a = previous.forward, b = current.forward
            let angle = atan2(simd_length(simd_cross(a, b)), simd_dot(a, b))
            maximumSeconds = max(maximumSeconds, distance / 1.8, angle / (.pi / 2))
            previous = current
        }
        // A small margin covers the difference between adjacent samples and
        // the continuous path. The quintic ease has a peak derivative of 1.875.
        return Double(maximumSeconds) * Double(steps) * 1.875 * 1.025
    }

}

// Wave 3 compares complete event outcomes against the pre-change controller.
// It deliberately does not rerun the already-accepted framing formula tests.
final class P01HighFrequencyEquivalenceTests: XCTestCase {
    private typealias Old = FrozenP01HighFrequency20261211
    private typealias Layout = P01CameraMotion.Layout

    private var layouts: [Layout] {
        [SIMD2<Float>(874, 402), SIMD2<Float>(1366, 1024)].map {
            .init(viewport: $0, insets: .init(128, 42, 128, 18), surfaceY: 0.8,
                  tableHalfExtents: .init(1.405481, 0.7775), roomHalfExtents: .init(3.65, 2.65),
                  ceilingY: 3.6, ballRadius: 0.028575, aimLensAspect: P01CameraMotion.dailyAimLensAspect)
        }
    }

    private func converted<A: Encodable, B: Decodable>(_ value: A, to: B.Type) throws -> B {
        try JSONDecoder().decode(B.self, from: JSONEncoder().encode(value))
    }

    // Compare every stored value; type names differ only because the old
    // implementation lives in the test target. Float/Double retain exact bits.
    private func canonical(_ value: Any) -> String {
        if let x = value as? Float { return "f:\(x.bitPattern)" }
        if let x = value as? Double { return "d:\(x.bitPattern)" }
        if let x = value as? SIMD2<Float> { return canonical([x.x, x.y]) }
        if let x = value as? SIMD3<Float> { return canonical([x.x, x.y, x.z]) }
        if let x = value as? SIMD4<Float> { return canonical([x.x, x.y, x.z, x.w]) }
        if let x = value as? String { return "s:\(x.debugDescription)" }
        if let x = value as? UUID { return "uuid:\(x.uuidString)" }
        let mirror = Mirror(reflecting: value)
        if mirror.children.isEmpty { return String(describing: value) }
        var fields = mirror.children.map {
            ($0.label ?? "") + ":" + canonical($0.value)
        }
        // The frozen controller predates cloth observation. Require the new
        // fields to be nil on every non-cloth path, including nested destinations.
        if mirror.subjectType == Old.State.self { fields.append("cloth:nil") }
        if mirror.subjectType == Old.Transition.self, let index = fields.firstIndex(where: { $0.hasPrefix("rampSeconds:") }) {
            fields.insert("walk:nil", at: index)
            fields.append("stance:nil")
        }
        return String(describing: mirror.displayStyle) + "[" + fields.joined(separator: ",") + "]"
    }

    private func assertSame(_ current: P01CameraMotion, _ old: Old, _ label: String,
                            file: StaticString = #filePath, line: UInt = #line) {
        let actual = Array(Mirror(reflecting: current.snapshot()).children)
        let expected = Array(Mirror(reflecting: old.snapshot()).children)
        XCTAssertEqual(actual.count, expected.count, label, file: file, line: line)
        for (a, e) in zip(actual, expected) {
            XCTAssertEqual(a.label, e.label, label, file: file, line: line)
            XCTAssertEqual(canonical(a.value), canonical(e.value), "\(label)/\(a.label ?? "?")", file: file, line: line)
        }
        XCTAssertEqual(current.diagnostic, old.diagnostic, label, file: file, line: line)
        XCTAssertEqual(current.hasPendingMotion, old.hasPendingMotion, label, file: file, line: line)
    }

    private func pair(_ layout: Layout, variant: Int, modern: Bool) throws -> (P01CameraMotion, Old) {
        let context = try XCTUnwrap(UUID(uuidString: "18CA9E9B-C197-4BB2-9119-7AC331C6F313"))
        let cue = SIMD3<Float>(variant == 7 ? 1.2 : 0.15, layout.surfaceY + layout.ballRadius, variant == 7 ? 0.57 : -0.12)
        let shot = P01CameraMotion.Shot(cue: cue, strike: cue + SIMD3<Float>(0, 0, 0.019),
            aim: .init(1, 0, 0), elevation: 0.05, addressButtOffset: 1.482575)
        var current = try XCTUnwrap(P01CameraMotion(shot: shot, layout: layout, context: context,
            anchoredTransitions: variant != 9, firstPersonSetback: 1.482575,
            generalTiming: modern ? .selectionMatchedV1 : nil, followsCueElevation: true))
        switch variant {
        case 1: current.pan(.init(-160, 35))
        case 2: XCTAssertTrue(current.select(.overview, animated: false))
        case 3: current.focus(on: .init(0.5, cue.y, 0.4), animated: false)
        case 4:
            XCTAssertTrue(current.select(.firstPerson, animated: false))
            current.pan(.init(40, 0))
        case 5: current.watchBreak(animated: false, duration: nil)
        case 6:
            // The frozen implementation predates the new view input.
            XCTAssertTrue(current.select(.firstPerson, naturalStance: false))
            current.advance(to: 0.12)
        case 7: current.pinch(40, preservingPitch: true)
        case 10: XCTAssertTrue(current.select(.firstPerson, animated: false))
        default: break
        }
        var snapshot = current.snapshot()
        if variant == 8 {
            snapshot.state.gazeYawOffset = 0.13
            snapshot.state.gazePitchOffset = -0.08
            snapshot.state.observationHorizontalFOV = 58
            snapshot.pose = try XCTUnwrap(P01CameraMotion.evaluate(state: snapshot.state, shot: snapshot.shot, layout: layout))
        }
        if variant == 9 {
            snapshot.state.fixedAxisOrbit = nil
            snapshot.pose = try XCTUnwrap(P01CameraMotion.evaluate(state: snapshot.state, shot: snapshot.shot, layout: layout))
        }
        let recording = P01CameraMotion.Recording(geometryID: "wave3-event-equivalence", initial: snapshot, layout: layout, inputs: [])
        current = try XCTUnwrap(P01CameraMotion(recording: recording))
        let old = try XCTUnwrap(Old(recording: converted(recording, to: Old.Recording.self)))
        assertSame(current, old, "initial/\(variant)")
        return (current, old)
    }

    private final class ClearTrace {
        var samples = [[UInt32]]()
        let minimumY: Float?
        init(minimumY: Float?) { self.minimumY = minimumY }
        func call(_ eye: SIMD3<Float>, _ points: [SIMD3<Float>]) -> Bool {
            samples.append(([eye] + points).flatMap { [$0.x.bitPattern, $0.y.bitPattern, $0.z.bitPattern] })
            return minimumY.map { eye.y >= $0 } ?? false
        }
    }

    func testLazyDetachedKeepsShotUpdatesAndClearCallsExact() throws {
        var clearCalls = 0, failedUpdates = 0, headBaseCases = 0
        for layout in layouts { for modern in [false, true] { for variant in 0...10 { for firstManual in [false, true] {
            var (current, old) = try pair(layout, variant: variant, modern: modern)
            if current.snapshot().headBase != nil { headBaseCases += 1 }
            for index in 0..<6 {
                var shot = current.shot
                let yaw = Float(index + 1) * 0.19
                shot.aim = .init(cos(yaw), 0, sin(yaw))
                shot.elevation = index % 2 == 0 ? 0.05 : 0.28
                let oldShot = try converted(shot, to: Old.Shot.self)
                XCTAssertEqual(canonical(shot), canonical(oldShot), "Input conversion must preserve every bit")
                let manual = index == 0 ? firstManual : index % 2 == 0
                let a = ClearTrace(minimumY: variant == 10 ? nil : 1.14)
                let b = ClearTrace(minimumY: variant == 10 ? nil : 1.14)
                current.updateShot(shot, manuallyAimed: manual, clear: a.call)
                old.updateShot(oldShot, manuallyAimed: manual, clear: b.call)
                let label = "update/\(layout.viewport)/\(modern)/\(variant)/\(firstManual)/\(index)"
                assertSame(current, old, label)
                XCTAssertEqual(a.samples, b.samples, label)
                clearCalls += a.samples.count
                if current.diagnostic == "no-legal-pose" { failedUpdates += 1 }
                let time = current.time + 0.037
                current.advance(to: time, clear: a.call)
                old.advance(to: time, clear: b.call)
                assertSame(current, old, label + "/advance")
                XCTAssertEqual(a.samples, b.samples, label + "/advance-clear")
            }
            // Same-shot nonmanual and invalid-shot guards preserve their old outcome.
            current.updateShot(current.shot, manuallyAimed: false)
            old.updateShot(old.shot, manuallyAimed: false)
            assertSame(current, old, "same-shot")
            var invalid = current.shot
            var oldInvalid = old.shot
            invalid.aim.x = Float.nan; oldInvalid.aim.x = Float.nan
            current.updateShot(invalid, manuallyAimed: true)
            old.updateShot(oldInvalid, manuallyAimed: true)
            assertSame(current, old, "invalid-shot")
            current.advance(to: 100); old.advance(to: 100)
            assertSame(current, old, "settled")
        }}}}
        XCTAssertGreaterThan(clearCalls, 0)
        XCTAssertGreaterThan(failedUpdates, 0)
        XCTAssertGreaterThan(headBaseCases, 0)
        print("P01_WAVE3 shotClearCalls=\(clearCalls) failedUpdates=\(failedUpdates) headBaseCases=\(headBaseCases)")
    }

    func testPreparedPanKeepsBoundaryReversalAndSnapshotsExact() throws {
        let deltas: [SIMD2<Float>] = [.init(80, 0), .init(0, 420), .init(0, -420),
            .init(650, 300), .init(-650, -300), .init(0, 9000), .init(0, -9000),
            .init(1, -1), .init(-1, 1), .init(-160, 0), .zero, .init(Float.nan, 0)]
        var clippingEntries = 0, acceptedBoundaryCandidates = 0
        for layout in layouts { for variant in 0...10 {
            var (current, old) = try pair(layout, variant: variant, modern: true)
            for (index, delta) in deltas.enumerated() {
                current.pan(delta); old.pan(delta)
                let label = "pan/\(layout.viewport)/\(variant)/\(index)"
                assertSame(current, old, label)
                let time = current.time + 0.037
                current.advance(to: time); old.advance(to: time)
                assertSame(current, old, label + "/advance")
            }
            // A later live shot must still retarget; the prepared pose is not a fixed target.
            var shot = current.shot
            shot.aim = .init(cos(Float(1.1)), 0, sin(Float(1.1)))
            current.updateShot(shot, manuallyAimed: true)
            old.updateShot(try converted(shot, to: Old.Shot.self), manuallyAimed: true)
            assertSame(current, old, "pan/live-retarget")
            for step in 1...8 {
                let time = current.time + Double(step) * 0.17
                current.advance(to: time); old.advance(to: time)
                assertSame(current, old, "pan/retarget-advance/\(step)")
            }
            clippingEntries += old.wave3PanClippingEntries
            acceptedBoundaryCandidates += old.wave3PanAcceptedCandidates
        }}
        XCTAssertGreaterThan(clippingEntries, 0, "Fixtures must exercise the 16-step boundary branch")
        XCTAssertGreaterThan(acceptedBoundaryCandidates, 0)
        print("P01_WAVE3 panClipEntries=\(clippingEntries) acceptedBoundaryCandidates=\(acceptedBoundaryCandidates)")
    }
}


// Frozen before Wave 3: P01CameraMotion.swift SHA-256
// d4406d9141ec4413bbcfe1dcc97b1d90c0f222240d5c1a7335c5ab3279d8aaad
// Only the type/private SIMD helper names and two test-only pan coverage counters differ.
private struct FrozenP01HighFrequency20261211 {
    // Test-only branch coverage; no production behavior or snapshot field changed.
    var wave3PanClippingEntries = 0
    var wave3PanAcceptedCandidates = 0
    /// Vertical distance above the shaft, in metres (TP17).
    static let firstPersonEyeGap: Float = 0.05
    static let panRadiansPerPoint: Float = 0.00135
    private static let thirdPersonPresetDistance: Float = 1.65

    // Accepted Daily Clearance landscape lens, measured in its 874 × 402 pt scene.
    static let dailyAimLensAspect: Float = 874.0 / 402.0

    enum View: String, Codable { case firstPerson, thirdPerson, overview }
    struct Shot: Codable, Equatable {
        var cue: SIMD3<Float>
        var strike: SIMD3<Float>
        var aim: SIMD3<Float>
        var elevation: Float
        var addressButtOffset: Float? = nil
        // A pending selection can establish a camera bearing before a legal shaft exists.
        var observationOnlyAddress: Bool? = nil
        var bearing: Float { atan2(-aim.z, -aim.x) }
        var valid: Bool {
            [cue.x, cue.y, cue.z, strike.x, strike.y, strike.z, aim.x, aim.y, aim.z, elevation].allSatisfy(\.isFinite)
                && hypot(aim.x, aim.z) > 0.0001
        }
    }
    struct Layout: Codable, Equatable {
        var viewport: SIMD2<Float>
        var insets: SIMD4<Float> // left, top, right, bottom, in logical points
        var surfaceY: Float
        var tableHalfExtents: SIMD2<Float>
        var roomHalfExtents: SIMD2<Float>
        var ceilingY: Float
        var ballRadius: Float
        // Older recordings can carry the former card-only lens. New live layouts
        // carry a shared aim lens while projection and picking use the real viewport.
        var thirdPersonLensAspect: Float? = nil
        var aimLensAspect: Float? = nil
        var aspect: Float { viewport.x / viewport.y }
        var valid: Bool {
            [viewport.x, viewport.y, insets.x, insets.y, insets.z, insets.w, surfaceY,
             tableHalfExtents.x, tableHalfExtents.y, roomHalfExtents.x, roomHalfExtents.y, ceilingY, ballRadius].allSatisfy(\.isFinite)
                && viewport.x > 1 && viewport.y > 1 && tableHalfExtents.x > 0 && tableHalfExtents.y > 0
                && roomHalfExtents.x > tableHalfExtents.x && roomHalfExtents.y > tableHalfExtents.y
                && ballRadius > 0 && ceilingY > surfaceY + 0.4
        }
        // Flat/low contact first-person poses can sit below the former 12 cm floor.
        // Table occlusion is still checked independently by the host clearance callback.
        func legalEye(_ eye: SIMD3<Float>) -> Bool {
            eye.x.isFinite && eye.y.isFinite && eye.z.isFinite
                && abs(eye.x) <= roomHalfExtents.x && abs(eye.z) <= roomHalfExtents.y
                && eye.y >= surfaceY + FrozenP01HighFrequency20261211.firstPersonEyeGap && eye.y <= ceilingY - 0.2
        }
    }
    struct Pose: Codable, Equatable {
        var eye: SIMD3<Float>
        var rotation: SIMD4<Float>
        var verticalFOV: Float
        var orientation: simd_quatf { simd_quatf(vector: rotation) }
        var forward: SIMD3<Float> { orientation.act(.init(0, 0, -1)) }
        var yaw: Float { atan2(-forward.z, -forward.x) }
        var pitch: Float { asin(min(1, max(-1, forward.y))) }
        var transform: simd_float4x4 {
            var m = simd_float4x4(orientation); m.columns.3 = .init(eye, 1); return m
        }
        static func looking(eye: SIMD3<Float>, yaw: Float, pitch: Float, verticalFOV: Float) -> Pose {
            let forward = SIMD3<Float>(-cos(yaw)*cos(pitch), sin(pitch), -sin(yaw)*cos(pitch))
            let right = SIMD3<Float>(sin(yaw), 0, -cos(yaw))
            let up = simd_cross(right, forward)
            return .init(eye: eye, rotation: simd_quatf(simd_float3x3(columns: (right, up, -forward))).vector,
                         verticalFOV: verticalFOV)
        }
        func project(_ point: SIMD3<Float>, layout: Layout) -> SIMD2<Float>? {
            let local = orientation.inverse.act(point-eye), depth = -local.z
            guard depth > 0.001 else { return nil }
            let t = tan(verticalFOV * .pi / 360)
            return .init((1 + local.x / (depth*t*layout.aspect))/2,
                         (1 - local.y / (depth*t))/2)
        }
    }
    enum GeneralTiming: String, Codable { case selectionMatchedV1 }
    struct State: Codable, Equatable {
        // nil decodes old recordings with their original timing.
        var generalTiming: GeneralTiming? = nil
        // Missing from first-generation Codable snapshots. Keep their recorded geometry and gains.
        var fixedAxisOrbit: Bool? = true
        // Missing from snapshots made before transitions were composed around an anchor.
        var anchoredTransitions: Bool? = nil
        var view: View = .thirdPerson
        var watchingBreak: Bool? = nil
        var lastAimView: View = .thirdPerson
        var distance: Float = FrozenP01HighFrequency20261211.thirdPersonPresetDistance
        var height: Float = 0.65
        // Missing in older recordings: preserve their original third-person eye.
        var followsCueElevation: Bool? = nil
        var observationYaw: Float = 0
        var headYaw: Float = 0
        var gazeYawOffset: Float = 0
        var gazePitchOffset: Float = 0
        var thirdPersonZoomPitchOffset: Float? = nil
        // Older recordings retain their recorded pitch accumulation and zoom behavior.
        var boundedThirdPersonZoom: Bool? = nil
        var observationHorizontalFOV: Float? = nil
        var overviewYaw: Float = .pi
        var overviewHeight: Float = 1.8
        var overviewFramingLift: Float = 0
        var overviewScale: Float = 1
        var overviewHorizontalFOV: Float = 80
        var overviewInitialized = false
        // Stored with the camera so older trajectories keep their original eye position.
        var firstPersonSetback: Float? = nil
        // Positive values move the eye forward along the current shaft. The base
        // setback remains derived from the shot or the camera preset.
        var firstPersonDolly: Float? = nil
        func baseShaftSetback(for shot: Shot) -> Float { shot.addressButtOffset ?? firstPersonSetback ?? 0.90 }
        func shaftSetback(for shot: Shot) -> Float { baseShaftSetback(for: shot) - (firstPersonDolly ?? 0) }
        var firstPersonClearanceLift: Float = 0
        var focusPoint: SIMD3<Float>? = nil

        func thirdPersonElevationLift(for shot: Shot) -> Float {
            guard followsCueElevation == true, view == .thirdPerson,
                  fixedAxisOrbit == true, watchingBreak != true,
                  shot.observationOnlyAddress != true else { return 0 }
            // Resting butt rise relative to a level shaft. Dolly and stroke travel
            // do not participate; height remains the user's independent offset.
            return max(0, baseShaftSetback(for: shot)) * max(0, sin(shot.elevation))
        }

    }
    struct Snapshot: Codable {
        var schema = 1
        var context: UUID
        var time: Double
        var state: State
        var shot: Shot
        var pose: Pose
        var headBase: Pose?
        var layout: Layout? = nil
        var motion: Transition? = nil
    }
    struct Sample: Codable { var time: Double; var pose: Pose }
    enum TurnPace: String, Codable {
        case selection120, original180

        var radiansPerSecond: Double { self == .selection120 ? 2 * .pi / 3 : .pi }
        var rampSeconds: Double { self == .selection120 ? 0.16 : 0.12 }
    }

    struct Input: Codable {
        enum Kind: String, Codable { case watchBreak, beginObservation, pan, pinch, view, aim, shot, release, layout, context, focus, restore, target }
        var time: Double
        var kind: Kind
        var breakPullbackSeconds: Double? = nil
        var delta: SIMD2<Float> = .zero
        var scale: Float = 1
        var animated = true
        var clearanceLift: Float? = nil
        var view: View? = nil
        var shot: Shot? = nil
        var layout: Layout? = nil
        var context: UUID? = nil
        var point: SIMD3<Float>? = nil
        var snapshot: Snapshot? = nil
        var restoringBoard = false
        var preservesVisiblePose: Bool? = nil
        var resetThirdPerson: Bool? = nil
        var preservePinchPitch: Bool? = nil
        var pacedTargetTurn: Bool? = nil // Earlier recordings used the original 180°/s pace.
        var turnPace: TurnPace? = nil
    }
    struct Recording: Codable {
        var schema = 1
        var policy = ShotCameraPolicy.p01Replayable
        var geometryID: String
        var initial: Snapshot
        var layout: Layout
        var inputs: [Input]
        var samples: [Sample] = []
    }
    struct Destination: Codable, Equatable {
        var context: UUID
        var state: State
        var shot: Shot
        var layout: Layout
        var target: Pose
        var resetThirdPerson: Bool?
    }
    struct Transition: Codable {
        var origin: Pose
        var start: Double
        var duration: Double
        var lift: Float
        var targetYaw: Float
        var previousTargetYaw: Float
        var fixedTarget: Pose?
        var framing: FramingPath? = nil

        var rampSeconds: Double? = nil
        // Cumulative channel time at uniformly sampled path parameters. Stored in
        // snapshots so restoration and replay never depend on render cadence.
        var channelTimes: [Double]? = nil
        var destination: Destination? = nil

        func blend(at time: Double) -> Float {
            let distance = timeBlend(at: time)
            guard let times = channelTimes, times.count > 1, let total = times.last,
                  total > 0, distance > 0, distance < 1 else { return distance }
            let wanted = Double(distance) * total
            var low = 0, high = times.count - 1
            while high - low > 1 {
                let mid = (low + high) / 2
                if times[mid] < wanted { low = mid } else { high = mid }
            }
            let span = times[high] - times[low]
            let local = span > 0 ? (wanted - times[low]) / span : 1
            return Float((Double(low) + local) / Double(times.count - 1))
        }
        private func timeBlend(at time: Double) -> Float {
            if let ramp = rampSeconds, ramp > 0, duration >= 2 * ramp {
                let elapsed = min(duration, max(0, time - start))
                // Integrate a half-cosine velocity ramp on each end of the cruise.
                func rampDistance(_ t: Double) -> Double {
                    (t - ramp / .pi * sin(.pi * t / ramp)) * 0.5 / (duration - ramp)
                }
                if elapsed <= ramp { return Float(rampDistance(elapsed)) }
                if elapsed >= duration - ramp { return Float(1 - rampDistance(duration - elapsed)) }
                return Float((elapsed - ramp / 2) / (duration - ramp))
            }
            let u = Float(min(1, max(0, (time - start) / duration)))
            return u * u * u * (u * (u * 6 - 15) + 10)
        }
    }
    struct FramingPath: Codable {
        var start: SIMD3<Float>
        var end: SIMD3<Float>

        func point(at blend: Float) -> SIMD3<Float> {
            simd_mix(start, end, SIMD3(repeating: blend))
        }
    }
    private(set) var state = State()
    private(set) var shot: Shot
    private(set) var layout: Layout
    private(set) var pose: Pose
    private(set) var context: UUID
    private(set) var time: Double = 0
    private(set) var diagnostic: String?
    private var transition: Transition?
    private var headBase: Pose?
    var hasPendingMotion: Bool { transition != nil }

    init?(shot: Shot, layout: Layout, context: UUID = UUID(), anchoredTransitions: Bool = false,
          firstPersonSetback: Float? = nil, generalTiming: GeneralTiming? = nil,
          followsCueElevation: Bool = false) {
        let initial = State(generalTiming: generalTiming, anchoredTransitions: anchoredTransitions ? true : nil,
                            followsCueElevation: followsCueElevation ? true : nil,
                            boundedThirdPersonZoom: anchoredTransitions ? true : nil,
                            firstPersonSetback: firstPersonSetback)
        guard let evaluated = Self.evaluate(state: initial, shot: shot, layout: layout) else { return nil }
        self.state = initial; self.shot = shot; self.layout = layout; self.context = context; self.pose = evaluated
    }
    init?(recording: Recording) {
        guard recording.schema == 1, recording.policy == .p01Replayable,
              recording.initial.schema == 1, recording.initial.time.isFinite,
              recording.initial.time >= 0 else { return nil }
        self.init(shot:recording.initial.shot,layout:recording.layout,context:recording.initial.context)
        guard restore(recording.initial) else { return nil }
        time=recording.initial.time
        state=recording.initial.state;headBase=recording.initial.headBase
        transition=recording.initial.motion
    }
    static func legacyRadius(_ yaw: Float) -> Float {
        let x = cos(yaw)/3.5, z = sin(yaw)/2.5
        return 1 / pow(x*x*x*x + z*z*z*z, 0.25)
    }
    private static func overviewBaseRadius(_ state: State, yaw: Float, layout: Layout) -> Float {
        if state.fixedAxisOrbit == true {
            return min(layout.roomHalfExtents.x, layout.roomHalfExtents.y) - 0.001
        }
        return legacyRadius(yaw)
    }

    private static func overviewPitch(_ state: State, radius: Float, layout: Layout) -> Float {
        let height = state.overviewHeight + state.overviewFramingLift
        guard state.fixedAxisOrbit == true else { return atan2(-height, radius) }
        // Frame the near rail and the far ball tops across the entire turn.
        let extent = simd_length(layout.tableHalfExtents)
        let near = atan2(-height, radius - extent)
        let far = atan2(layout.ballRadius * 2 - height, radius + extent)
        return (near + far) / 2
    }

    /// Components of the cue-to-strike offset in the shaft's horizontal frame.
    /// Rotate this offset with the eye so sidespin preserves the shaft framing during observation.
    private static func strikeOffset(_ shot: Shot) -> SIMD2<Float> {
        let back = SIMD2<Float>(cos(shot.bearing), sin(shot.bearing))
        let offset = SIMD2(shot.strike.x - shot.cue.x, shot.strike.z - shot.cue.z)
        return SIMD2(simd_dot(offset, back), simd_dot(offset, SIMD2(-back.y, back.x)))
    }

    static func verticalFOV(horizontal: Float, aspect: Float) -> Float {
        2 * atan(tan(horizontal * .pi / 360) / aspect) * 180 / .pi
    }
    static func observationSightlineTargets(shot: Shot, radius: Float) -> [SIMD3<Float>] {
        let towardTable = simd_normalize(SIMD3<Float>(shot.aim.x, 0, shot.aim.z))
        return [shot.cue + SIMD3<Float>(0, radius * 0.8, 0),
                shot.cue + towardTable * radius * 0.35 + SIMD3<Float>(0, radius * 0.55, 0)]
    }

    /// Setback limits are derived from the current shaft, room envelope and
    /// cue-ball clearance. They are intentionally independent of the page.
    private static func firstPersonSetbackBounds(shot: Shot, layout: Layout) -> ClosedRange<Float> {
        let axis = simd_normalize(SIMD3<Float>(shot.aim.x, 0, shot.aim.z))
        let horizontalStep = max(0.05, abs(cos(shot.elevation)))
        let minimum = max(CueClearance.tipOffset + CueStroke.addressPull,
                          layout.ballRadius * 2)
        var maximum = Float.infinity
        let xStep = abs(axis.x) * horizontalStep
        let zStep = abs(axis.z) * horizontalStep
        if xStep > 0.0001 {
            maximum = min(maximum, (layout.roomHalfExtents.x + abs(shot.strike.x)) / xStep)
        }
        if zStep > 0.0001 {
            maximum = min(maximum, (layout.roomHalfExtents.y + abs(shot.strike.z)) / zStep)
        }
        let verticalStep = sin(shot.elevation)
        if verticalStep > 0.0001 {
            maximum = min(maximum, (layout.ceilingY - 0.2 - shot.strike.y - firstPersonEyeGap) / verticalStep)
        } else if verticalStep < -0.0001 {
            maximum = min(maximum, (shot.strike.y + firstPersonEyeGap - (layout.surfaceY + FrozenP01HighFrequency20261211.firstPersonEyeGap)) / -verticalStep)
        }
        if !maximum.isFinite {
            maximum = minimum + 2 * max(layout.roomHalfExtents.x, layout.roomHalfExtents.y)
        }
        return minimum...max(minimum, maximum)
    }

    private static func boundedFirstPersonDolly(state: State, shot: Shot, layout: Layout,
                                                desired: Float,
                                                clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)?) -> Float {
        let bounds = firstPersonSetbackBounds(shot: shot, layout: layout)
        let base = state.baseShaftSetback(for: shot)
        let minimumDolly = base - bounds.upperBound
        let maximumDolly = base - bounds.lowerBound
        let target = min(maximumDolly, max(minimumDolly, desired))
        let current = min(maximumDolly, max(minimumDolly, state.firstPersonDolly ?? 0))
        func isValid(_ offset: Float) -> Bool {
            var candidate = state
            candidate.firstPersonDolly = offset
            return evaluate(state: candidate, shot: shot, layout: layout, clear: clear) != nil
        }
        guard isValid(current) else { return current }
        guard !isValid(target) else { return target }
        var valid = current
        var invalid = target
        for _ in 0..<18 {
            let middle = (valid + invalid) * 0.5
            if isValid(middle) {
                valid = middle
            } else {
                invalid = middle
            }
        }
        return valid
    }

    static func evaluate(state: State, shot: Shot, layout: Layout,
                         clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) -> Pose? {
        guard shot.valid, layout.valid else { return nil }
        let axis = simd_normalize(SIMD3<Float>(shot.aim.x, 0, shot.aim.z))
        let yaw = shot.bearing + state.observationYaw
        var eye: SIMD3<Float>, fov: Float, anchor: Float, heading: Float
        var referenceDepth: Float?
        if state.watchingBreak == true {
            // Centre the two short rails on the opening end of the table. At the reference
            // landscape aspect the visible near rail spans about 84% of the frame width.
            let eye = SIMD3<Float>(layout.tableHalfExtents.x + 1.24, layout.surfaceY + 0.72, 0)
            guard layout.legalEye(eye) else { return nil }
            return .looking(eye: eye, yaw: 0, pitch: -0.281,
                            verticalFOV: max(32, verticalFOV(horizontal: 64, aspect: layout.aspect)))
        }
        if state.view == .overview {
            let r = overviewBaseRadius(state, yaw: state.overviewYaw, layout: layout) * state.overviewScale
            eye = .init(cos(state.overviewYaw)*r, layout.surfaceY+state.overviewHeight+state.overviewFramingLift, sin(state.overviewYaw)*r)
            fov = verticalFOV(horizontal: state.observationHorizontalFOV ?? state.overviewHorizontalFOV, aspect: layout.aspect)
            guard layout.legalEye(eye) else { return nil }
            return .looking(eye: eye, yaw: state.overviewYaw + state.gazeYawOffset,
                            pitch: overviewPitch(state, radius: r, layout: layout) + state.gazePitchOffset, verticalFOV: fov)
        } else if state.view == .firstPerson {
            eye = shot.strike - axis*(state.shaftSetback(for: shot)*cos(shot.elevation))
            eye.y = shot.strike.y + state.shaftSetback(for: shot)*sin(shot.elevation) + firstPersonEyeGap + (clear == nil ? state.firstPersonClearanceLift : 0)
            fov = min(40, verticalFOV(horizontal: 56, aspect: layout.aimLensAspect ?? layout.aspect)); anchor = 0.70; heading = shot.bearing
            if let clear {
                let right = SIMD3<Float>(-axis.z, 0, axis.x), r = layout.ballRadius
                let low = shot.cue - axis*(r*0.4) + SIMD3<Float>(0, -r*0.5, 0)
                let fullAddress = [shot.strike, shot.cue + SIMD3<Float>(0,-r*0.85,0), low+right*(r*0.7), low-right*(r*0.7)]
                func clearHeight(_ samples: [SIMD3<Float>], maximumLift: Float) -> Float? {
                    if clear(eye, samples) { return eye.y }
                    let high = min(eye.y + maximumLift, layout.ceilingY - 0.2)
                    guard high >= eye.y, clear(.init(eye.x, high, eye.z), samples) else { return nil }
                    var lo = eye.y, hi = high
                    for _ in 0..<16 {
                        let mid = (lo+hi)/2
                        if clear(.init(eye.x,mid,eye.z),samples) { hi=mid } else { lo=mid }
                    }
                    return min(high, hi+0.005)
                }
                // Prefer the full address. At a cushion its contact and lower
                // hemisphere can be hidden even with a valid physical shaft.
                // Keep that shaft's pivot, inclination and setback when checking
                // whether the exposed cue-ball crown remains readable.
                let fullHeight = shot.observationOnlyAddress == true ? nil : clearHeight(fullAddress, maximumLift: 0.20)
                let readableHeight = fullHeight ?? ((state.anchoredTransitions == true || shot.observationOnlyAddress == true)
                    ? clearHeight(observationSightlineTargets(shot: shot, radius: r), maximumLift: 0.65) : nil)
                guard let readableHeight else { return nil }
                eye.y = readableHeight
            }
        } else if state.fixedAxisOrbit == true {
            let offset = strikeOffset(shot)
            let back = SIMD2<Float>(cos(yaw), sin(yaw))
            let side = SIMD2(-back.y, back.x)
            var depthLimit = Float.infinity
            if state.observationHorizontalFOV == nil {
                // Limit the whole orbit once, independently of yaw. At the wall a horizontal
                // drag should never push the camera towards and away from the ball.
                let clearance = min(layout.roomHalfExtents.x - abs(shot.cue.x),
                                    layout.roomHalfExtents.y - abs(shot.cue.z)) - 0.001
                guard clearance > abs(offset.y) else { return nil }
                depthLimit = sqrt(clearance * clearance - offset.y * offset.y)
            }
            let along = min(state.distance + offset.x, depthLimit)
            if state.boundedThirdPersonZoom == true {
                // Height changes tilt around the preset distance. Moving along the orbit's
                // radius does not add a pitch offset that could survive a gesture loop.
                referenceDepth = min(thirdPersonPresetDistance + offset.x, depthLimit)
            }
            let displacement = along * back + offset.y * side
            let requestedY = layout.surfaceY + state.height + state.thirdPersonElevationLift(for: shot)
            let eyeY = state.followsCueElevation == true ? min(layout.ceilingY - 0.2, requestedY) : requestedY
            eye = .init(shot.cue.x + displacement.x, eyeY,
                        shot.cue.z + displacement.y)
            let legacyAspect = state.observationHorizontalFOV == nil ? (layout.thirdPersonLensAspect ?? layout.aspect) : layout.aspect
            let lensAspect = layout.aimLensAspect ?? legacyAspect
            fov = verticalFOV(horizontal: state.observationHorizontalFOV ?? 64, aspect: lensAspect)
            anchor = 0.67
            heading = yaw
        } else {
            // Replay the original P01 direction-dependent orbit.
            let desired = state.distance * legacyRadius(yaw)/legacyRadius(shot.bearing)
            let back = SIMD3<Float>(cos(yaw),0,sin(yaw))
            let limitX = abs(back.x) > 0.00001 ? (layout.roomHalfExtents.x - (back.x > 0 ? shot.strike.x : -shot.strike.x)) / abs(back.x) : Float.infinity
            let limitZ = abs(back.z) > 0.00001 ? (layout.roomHalfExtents.y - (back.z > 0 ? shot.strike.z : -shot.strike.z)) / abs(back.z) : Float.infinity
            let d = min(desired, min(limitX,limitZ)-0.0001)
            guard d > 0.01 else { return nil }
            eye = shot.strike + back*d; eye.y = layout.surfaceY+state.height
            fov = verticalFOV(horizontal: state.observationHorizontalFOV ?? 64, aspect: layout.aspect); anchor = 0.67; heading = yaw
        }
        guard layout.legalEye(eye) else { return nil }
        if let point=state.focusPoint {
            let delta=point-eye, distance=hypot(delta.x,delta.z)
            guard distance > 0.01 else { return nil }
            return .looking(eye:eye,yaw:atan2(-delta.z,-delta.x),
                            pitch: atan2(delta.y,distance) + (state.view == .firstPerson ? state.gazePitchOffset : 0),
                            verticalFOV:fov)
        }
        // Use shaft-plane forward depth, not lateral distance, so sidespin keeps the shaft centred.
        let flatForward = SIMD3<Float>(-cos(heading),0,-sin(heading))
        let depth = simd_dot(shot.cue-eye,flatForward)
        guard depth > 0.01 else { return nil }
        let pitch = atan2(shot.cue.y-eye.y,referenceDepth ?? depth) + atan((2*anchor-1)*tan(fov * .pi/360))
        return .looking(eye: eye,
                        yaw: heading + (state.view == .firstPerson ? state.headYaw : state.gazeYawOffset),
                        pitch: pitch + state.gazePitchOffset + (state.view == .firstPerson ? 0 : (state.thirdPersonZoomPitchOffset ?? 0)),
                        verticalFOV: fov)
    }

    /// Fit the full heading envelope once for this H/scale/layout, never once per orbit frame.
    static func overviewLens(state: State, layout: Layout) -> Float? {
        guard layout.valid else { return nil }
        let left = 1-2*(layout.insets.x+8)/layout.viewport.x
        let right = 1-2*(layout.insets.z+8)/layout.viewport.x
        let top = 1-2*(layout.insets.y+8)/layout.viewport.y
        let bottom = 1-2*(layout.insets.w+8)/layout.viewport.y
        guard min(left,right,top,bottom) > 0 else { return nil }
        var tangent: Float = tan(64 * .pi/360)
        // One-degree sweep plus explicit optical margin. Eye safety is analytic over the envelope.
        for i in 0..<360 {
            let yaw = Float(i)*(.pi/180), r = overviewBaseRadius(state, yaw: yaw, layout: layout) * state.overviewScale
            let p = Pose.looking(eye: .init(cos(yaw)*r,layout.surfaceY+state.overviewHeight+state.overviewFramingLift,sin(yaw)*r),
                                 yaw: yaw,pitch: overviewPitch(state, radius: r, layout: layout),verticalFOV: 60)
            for x in [-layout.tableHalfExtents.x,layout.tableHalfExtents.x] {
                for z in [-layout.tableHalfExtents.y,layout.tableHalfExtents.y] {
                    for y in [layout.surfaceY,layout.surfaceY+layout.ballRadius*2] {
                        let v = p.orientation.inverse.act(SIMD3<Float>(x,y,z)-p.eye), depth = -v.z
                        guard depth > 0.01 else { return nil }
                        tangent=max(tangent,abs(v.x)/(depth*(v.x >= 0 ? right:left)),
                                    abs(v.y)*layout.aspect/(depth*(v.y >= 0 ? top:bottom)))
                    }
                }
            }
        }
        let result = 2*atan(tangent)*180 / .pi + 0.25
        if state.fixedAxisOrbit == true { return result < 120 ? result : nil }
        return result <= 84 ? result : nil
    }

    /// Preserve requested height; compact HUDs may need an explicit bounded framing lift.
    static func fittedOverview(_ state: State, layout: Layout) -> State? {
        var next=state;next.overviewFramingLift=0
        if state.fixedAxisOrbit == true {
            guard let lens = overviewLens(state: next, layout: layout) else { return nil }
            next.overviewHorizontalFOV = lens
            return next
        }
        for step in 0...40 {
            next.overviewFramingLift=Float(step)*0.05
            guard next.overviewHeight+next.overviewFramingLift <= 2.5001 else { return nil }
            if let lens=overviewLens(state:next,layout:layout) { next.overviewHorizontalFOV=lens;return next }
        }
        return nil
    }

    func snapshot() -> Snapshot { .init(context:context,time:time,state:state,shot:shot,pose:pose,headBase:headBase,layout:layout,motion:transition) }
    mutating func restore(_ snapshot: Snapshot, requireSameContext: Bool = true) -> Bool {
        guard snapshot.schema == 1, (!requireSameContext || snapshot.context == context),
              snapshot.shot.valid, layout.legalEye(snapshot.pose.eye),
              snapshot.pose.rotation.wave3FrozenAllFinite, snapshot.pose.verticalFOV.isFinite,
              snapshot.pose.verticalFOV > 1 && snapshot.pose.verticalFOV < 170 else { return false }
        state=snapshot.state; shot=snapshot.shot; pose=snapshot.pose; headBase=snapshot.headBase; transition=nil
        if state.view != .firstPerson && state.watchingBreak != true {
            let currentLayout=layout
            if let original=snapshot.layout, original.valid { layout=original }
            beginObservation();layout=currentLayout
        }
        if let original=snapshot.layout, original != layout {
            var next=state
            if next.view == .overview, next.observationHorizontalFOV == nil, let fitted=Self.fittedOverview(next,layout:layout) { next=fitted }
            guard let adapted=Self.evaluate(state:next,shot:shot,layout:layout) else { diagnostic="restore-layout-unavailable"; return false }
            state=next;pose=adapted
            if headBase != nil { var base=state;base.headYaw=0;headBase=Self.evaluate(state:base,shot:shot,layout:layout) }
        }
        diagnostic=nil; return true
    }
    mutating func setContext(_ id: UUID) {
        guard context != id else { return }
        context=id; transition=nil; headBase=nil; state.watchingBreak=nil; state.observationYaw=0; state.headYaw=0
        state.firstPersonDolly = nil
        state.firstPersonClearanceLift = 0
    }
    mutating func setLayout(_ value: Layout) {
        guard value != layout, value.valid else { return }
        let previous=layout; layout=value
        var next=state
        if state.view == .overview, state.observationHorizontalFOV == nil {
            guard let fitted=Self.fittedOverview(next,layout:value) else { layout=previous; diagnostic="overview-layout-unavailable"; return }
            next=fitted
        }
        _ = accept(next, animated:false)
        // A layout revision invalidates request identity even when a later resize
        // returns to the same dimensions. The visible motion may continue, but a
        // subsequent explicit reset must be rebuilt for that revised viewport.
        transition?.destination = nil
        if state.view == .firstPerson, headBase != nil {
            var base=state;base.headYaw=0
            headBase=Self.evaluate(state:base,shot:shot,layout:layout)
        }
    }
    mutating func updateShot(_ value: Shot, manuallyAimed: Bool,
                             clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        guard value.valid else { diagnostic="invalid-shot"; return }
        guard value != shot || manuallyAimed else { return }
        let old=shot
        // A live solver/board revision can retarget an existing transition without
        // restarting it. An earlier explicit request no longer owns that motion.
        if value != old { transition?.destination = nil }
        let detached=Self.evaluate(state:state,shot:old,layout:layout).map {
            simd_distance($0.eye,pose.eye)>0.001 || simd_distance($0.forward,pose.forward)>0.001
        } ?? true
        shot=value
        var next=state
        if manuallyAimed {
            next.watchingBreak=nil
            if next.view == .overview { next.view=next.lastAimView }
            next.focusPoint=nil
            next.observationYaw=0; next.headYaw=0; next.gazeYawOffset=0; next.gazePitchOffset=0; next.observationHorizontalFOV=nil
        } else {
            next.firstPersonDolly = nil
            next.firstPersonClearanceLift = 0
        }
        let needsReturn=manuallyAimed && (state.watchingBreak == true || state.view == .overview || abs(state.observationYaw)>0.0001 || headBase != nil || state.focusPoint != nil || abs(state.gazeYawOffset)>0.0001 || abs(state.gazePitchOffset)>0.0001 || state.observationHorizontalFOV != nil || detached)
        if !accept(next, animated:needsReturn, duration:0.35, restart:false, clear:clear) { shot=old }
        if manuallyAimed { headBase=nil }
        else if headBase != nil {
            var base=state; base.headYaw=0
            headBase=Self.evaluate(state:base,shot:shot,layout:layout,clear:clear)
        }
    }
    mutating func watchBreak(animated: Bool, duration: Double?) {
        var next = state
        next.watchingBreak = true
        next.view = .thirdPerson
        next.lastAimView = .thirdPerson
        next.distance = Self.thirdPersonPresetDistance
        next.height = State().height
        next.thirdPersonZoomPitchOffset = nil
        next.observationHorizontalFOV = nil
        next.observationYaw = 0
        next.gazeYawOffset = 0
        next.gazePitchOffset = 0
        next.headYaw = 0
        next.focusPoint = nil
        if !animated { transition = nil }
        if accept(next, animated: animated, generalTimingAllowed: false) {
            headBase = nil
            // Older recordings use the original distance-based timing.
            if let duration, duration.isFinite, duration > 0 { transition?.duration = duration }
        }
    }

    @discardableResult
    /// Live cross-person requests use the manual switch's complete channel timing.
    /// Resolve before recording the input; historical recordings keep their explicit pace.
    func playerViewTurnPace(to view: View, requested: TurnPace?) -> TurnPace? {
        state.view == .firstPerson && view == .thirdPerson ? nil : requested
    }

    mutating func select(_ view: View, animated: Bool = true, shot newShot: Shot? = nil, turnPace: TurnPace? = nil, resetThirdPerson: Bool = false,
                         clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) -> Bool {
        let oldShot=shot
        if let newShot, !newShot.valid { diagnostic="invalid-shot";return false }
        let usesFraming = state.anchoredTransitions == true
        var framing: FramingPath?
        if usesFraming, animated {
            let tableCenter = SIMD3<Float>(0, layout.surfaceY, 0)
            let presentedAnchor = transition.flatMap { move in move.framing?.point(at: move.blend(at: time)) }
            let aimAnchor = pose.project(oldShot.cue, layout: layout) == nil ? (state.focusPoint ?? oldShot.cue) : oldShot.cue
            framing = .init(start: presentedAnchor ?? (state.view == .overview || state.watchingBreak == true ? tableCenter : aimAnchor),
                            end: view == .overview ? tableCenter : (newShot ?? shot).cue)
        }
        var next=state; next.watchingBreak=nil; next.view=view; next.headYaw=0; next.observationYaw=0
        next.gazeYawOffset=0; next.gazePitchOffset=0; next.focusPoint=nil;next.observationHorizontalFOV=nil
        if view == .firstPerson || (newShot != nil && newShot != oldShot) {
            next.firstPersonDolly = nil
            next.firstPersonClearanceLift = 0
        }
        if resetThirdPerson && view == .thirdPerson {
            next.distance = State().distance
            next.height = State().height
            next.thirdPersonZoomPitchOffset = nil
        }
        if view != .overview { next.lastAimView=view }
        else {
            next.overviewHeight=min(2.5,max(0.65,next.overviewHeight))
            next.overviewScale=min(1,max(0.7,next.overviewScale))
            if !next.overviewInitialized { next.overviewYaw=pose.yaw; next.overviewInitialized=true }
            guard let fitted=Self.fittedOverview(next,layout:layout) else {
                diagnostic = "overview-fit-unavailable"
                if !usesFraming { transition = nil }
                return false
            }
            next=fitted
        }
        shot = newShot ?? shot
        let oldTransition = transition
        if !animated { transition=nil }
        let result=accept(next,animated:animated,clear:clear,framing: framing, turnPace: turnPace, resetThirdPerson: resetThirdPerson)
        if result { headBase=nil } else { transition=usesFraming ? oldTransition : nil;shot=oldShot }
        return result
    }
    @discardableResult
    mutating func selectTarget(shot newShot: Shot, preservesVisiblePose: Bool, animated: Bool = true, turnPace: TurnPace? = nil,
                               clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) -> Bool {
        guard newShot.valid else { diagnostic="invalid-shot"; return false }
        if preservesVisiblePose {
            shot = newShot
            beginObservation()
            diagnostic = nil
            return true
        }
        let aimView = state.view == .overview ? state.lastAimView : state.view
        return select(aimView, animated: animated, shot: newShot, turnPace: turnPace, clear: clear)
    }
    mutating func focus(on point: SIMD3<Float>, animated: Bool = true) {
        guard point.x.isFinite, point.y.isFinite, point.z.isFinite else { return }
        if state.watchingBreak == true { beginObservation() }
        var next=state; next.focusPoint=point
        if next.view == .overview { next.view=next.lastAimView; next.observationYaw=0 }
        if !animated { transition=nil }
        if accept(next,animated:animated) { headBase=nil }
    }
    mutating func beginObservation() {
        let wasWatchingBreak = state.watchingBreak == true
        state.watchingBreak = nil
        let settled = !wasWatchingBreak && state.focusPoint == nil && Self.evaluate(state:state,shot:shot,layout:layout).map {
            simd_distance($0.eye,pose.eye) < 0.00001 && simd_distance($0.forward,pose.forward) < 0.00001
        } == true
        transition=nil; state.focusPoint=nil
        if state.view != .firstPerson && settled { return }
        if state.view == .firstPerson { headBase=pose; state.headYaw=0; return }
        let lensAspect = state.view == .thirdPerson && state.fixedAxisOrbit == true ? (layout.aimLensAspect ?? layout.aspect) : layout.aspect
        state.observationHorizontalFOV = 2*atan(tan(pose.verticalFOV * .pi/360)*lensAspect)*180 / .pi
        let center = state.view == .overview ? SIMD3<Float>(0,layout.surfaceY,0) : (state.fixedAxisOrbit == true ? shot.cue : shot.strike)
        let delta=pose.eye-center, yaw=atan2(delta.z,delta.x)
        if state.view == .overview {
            state.overviewYaw=yaw; state.overviewHeight=pose.eye.y-layout.surfaceY-state.overviewFramingLift
            state.overviewScale=hypot(delta.x,delta.z)/Self.overviewBaseRadius(state, yaw: yaw, layout: layout)
        } else if state.fixedAxisOrbit == true {
            let offset = Self.strikeOffset(shot)
            let radial = hypot(delta.x, delta.z)
            let along = sqrt(max(0, radial * radial - offset.y * offset.y))
            state.distance = along - offset.x
            state.observationYaw = Self.angleDelta(shot.bearing, yaw - atan2(offset.y, along))
            state.height = pose.eye.y - layout.surfaceY - state.thirdPersonElevationLift(for: shot)
        } else {
            state.observationYaw=Self.angleDelta(shot.bearing,yaw)
            state.distance=hypot(delta.x,delta.z)*Self.legacyRadius(shot.bearing)/Self.legacyRadius(yaw)
            state.height=pose.eye.y-layout.surfaceY
        }
        state.gazeYawOffset=0; state.gazePitchOffset=0
        if let reference=Self.evaluate(state:state,shot:shot,layout:layout) {
            state.gazeYawOffset=Self.angleDelta(reference.yaw,pose.yaw)
            state.gazePitchOffset=pose.pitch-reference.pitch
        }
    }
    private static func adjusted(_ value: Float, from current: Float, within range: ClosedRange<Float>) -> Float {
        // A connector may be interrupted outside a preset's preferred range. Allow
        // gradual travel back into that range without snapping the first input.
        min(max(range.upperBound,current),max(min(range.lowerBound,current),value))
    }
    mutating func pan(_ delta: SIMD2<Float>) {
        guard delta.x.isFinite && delta.y.isFinite else { return }
        if delta == .zero { return }
        if transition != nil || state.watchingBreak == true { beginObservation() }
        if state.view == .firstPerson {
            guard delta.x != 0 else { return }
            if headBase == nil { beginObservation() }
            guard let base=headBase else { return }
            state.headYaw=min(.pi/6,max(-.pi/6,state.headYaw+delta.x*0.0025))
            pose = .looking(eye:base.eye,yaw:base.yaw+state.headYaw,pitch:base.pitch,verticalFOV:base.verticalFOV)
            return
        }
        var next=state
        let yawGain: Float = next.fixedAxisOrbit == true ? Self.panRadiansPerPoint : 0.0025
        let heightGain: Float = next.fixedAxisOrbit == true ? 0.67 : 2
        if next.view == .overview {
            next.overviewYaw += delta.x*yawGain
            next.overviewHeight=Self.adjusted(next.overviewHeight+delta.y*heightGain/layout.viewport.y,from:next.overviewHeight,within:0.65...max(0.65,2.5-next.overviewFramingLift))
            // Lens is fixed during gesture, including vertical motion. Reject infeasible eye positions.
        } else {
            next.observationYaw += delta.x*yawGain
            let maximumHeight: Float = next.followsCueElevation == true ? min(1.8, max(0.18,
                layout.ceilingY - 0.2 - layout.surfaceY - next.thirdPersonElevationLift(for: shot))) : 1.8
            if delta.y != 0 {
                // A newly raised shaft can reach the ceiling before manual height
                // does. Start a reverse gesture at the visible eye, without a dead zone.
                let current = next.followsCueElevation == true ? min(next.height, maximumHeight) : next.height
                next.height=Self.adjusted(current+delta.y*heightGain/layout.viewport.y,from:current,within:0.18...maximumHeight)
            }
            if next.boundedThirdPersonZoom == true, state.focusPoint == nil,
               let target = Self.evaluate(state: next, shot: shot, layout: layout),
               visibleTravel(from: pose, to: pose, roundingTolerance: 0.00001) != nil,
               visibleTravel(from: target, to: target) == nil {
                wave3PanClippingEntries += 1
                // At a zoom stop keep the subject readable during vertical and diagonal pans.
                // Solve from the last visible state, so an immediate reverse remains available.
                var low: Float = 0
                var high: Float = 1
                var visible = state
                for _ in 0..<16 {
                    let blend = (low + high) / 2
                    var candidate = next
                    candidate.height = state.height + (next.height - state.height) * blend
                    candidate.observationYaw = state.observationYaw + (next.observationYaw - state.observationYaw) * blend
                    if let evaluated = Self.evaluate(state: candidate, shot: shot, layout: layout),
                       visibleTravel(from: evaluated, to: evaluated) != nil {
                        low = blend
                        visible = candidate
                        wave3PanAcceptedCandidates += 1
                    } else {
                        high = blend
                    }
                }
                next = visible
            }
        }
        _ = accept(next,animated:false)
    }
    mutating func pinch(_ scale: Float, preservingPitch: Bool = false,
                        clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        guard scale.isFinite, scale > 0 else { return }
        if state.view == .firstPerson {
            guard scale != 1 else { return }
            var next = state
            let desired = (state.firstPersonDolly ?? 0) + log(scale) * 0.45
            next.firstPersonDolly = Self.boundedFirstPersonDolly(state: state, shot: shot, layout: layout,
                                                                 desired: desired, clear: clear)
            guard (next.firstPersonDolly ?? 0) != (state.firstPersonDolly ?? 0) else { return }
            let previousPitch = pose.pitch
            next.gazePitchOffset = 0
            if let reprojected = Self.evaluate(state: next, shot: shot, layout: layout, clear: clear) {
                next.gazePitchOffset = previousPitch - reprojected.pitch
            }
            transition = nil
            if accept(next, animated: false, clear: clear), headBase != nil {
                headBase = .looking(eye: pose.eye, yaw: pose.yaw - state.headYaw,
                                    pitch: previousPitch, verticalFOV: pose.verticalFOV)
            }
            return
        }
        if transition != nil || state.watchingBreak == true || (preservingPitch && state.view == .thirdPerson && state.focusPoint != nil) { beginObservation() }
        var next=state
        if next.view == .overview { next.overviewScale=Self.adjusted(next.overviewScale/scale,from:next.overviewScale,within:0.7...1) }
        else {
            next.distance = Self.adjusted(next.distance / scale, from: next.distance, within: 0.9...3.5)
            if preservingPitch {
                guard let moved = Self.evaluate(state: next, shot: shot, layout: layout) else { return }
                if next.boundedThirdPersonZoom == true {
                    guard let blend = visibleTravel(from: pose, to: moved) else { return }
                    let travel = simd_distance(pose.eye, moved.eye)
                    next.distance = state.distance + (next.distance < state.distance ? -travel : travel) * blend
                } else {
                    next.thirdPersonZoomPitchOffset = (next.thirdPersonZoomPitchOffset ?? 0) + (pose.pitch - moved.pitch)
                }
            }
        }
        _ = accept(next,animated:false)
    }

    private func visibleTravel(from origin: Pose, to candidate: Pose, roundingTolerance: Float = 0) -> Float? {
        let tangent = tan(origin.verticalFOV * .pi / 360)
        let halfWidth = tangent * layout.aspect
        let insets = layout.insets / .init(layout.viewport.x, layout.viewport.y, layout.viewport.x, layout.viewport.y)
        guard insets.x + insets.z < 1, insets.y + insets.w < 1 else { return nil }
        let planes: [SIMD3<Float>] = [
            .init(1, 0, -(1 - 2 * insets.x) * halfWidth),
            .init(-1, 0, -(1 - 2 * insets.z) * halfWidth),
            .init(0, -1, -(1 - 2 * insets.y) * tangent),
            .init(0, 1, -(1 - 2 * insets.w) * tangent)
        ]
        let flatAim = simd_normalize(SIMD3<Float>(shot.aim.x, 0, shot.aim.z))
        let shaftBack = -flatAim * cos(shot.elevation) + SIMD3<Float>(0, sin(shot.elevation), 0)
        // The spin-dependent inset places the address tip between these endpoints.
        let nearTip = shot.strike + shaftBack * (CueStroke.addressPull + 0.0005)
        let farTip = shot.strike + shaftBack * (CueStroke.addressPull + CueClearance.tipOffset)
        let tipRadius = CueClearance.tipRadius + 0.001
        let subjects = [(shot.cue, layout.ballRadius), (nearTip, tipRadius), (farTip, tipRadius)]
        let localRotation = origin.orientation.inverse
        let localTravel = localRotation.act(candidate.eye - origin.eye)
        var lower: Float = 0
        var upper: Float = 1

        // At fixed pitch and heading the eye travels along a line. Each frustum plane
        // clips a linear interval; use the furthest visible point in the requested direction.
        for (center, radius) in subjects {
            let local = localRotation.act(center - origin.eye)
            for plane in planes {
                let clearance = simd_dot(plane, local) - (radius - roundingTolerance) * simd_length(plane)
                let loss = simd_dot(plane, localTravel)
                if loss > 0 {
                    upper = min(upper, clearance / loss)
                } else if loss < 0 {
                    lower = max(lower, clearance / loss)
                } else if clearance < 0 {
                    return nil
                }
            }
        }
        return lower <= upper ? upper : nil
    }
    mutating func release(clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        guard state.view == .firstPerson, headBase != nil else { return }
        var next=state; next.headYaw=0
        if accept(next,animated:true,duration:0.65,clear:clear,targetOverride:headBase) { headBase=nil }
    }
    private mutating func accept(_ next: State, animated: Bool, duration: Double? = nil, restart: Bool = true,
                                 clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil, targetOverride: Pose? = nil,
                                 framing: FramingPath? = nil, turnPace: TurnPace? = nil,
                                 resetThirdPerson: Bool? = nil, generalTimingAllowed: Bool = true) -> Bool {
        guard let target=targetOverride ?? Self.evaluate(state:next,shot:shot,layout:layout,clear:clear) else { diagnostic="no-legal-pose"; return false }
        state=next; diagnostic=nil
        if next.view == .firstPerson, clear != nil, targetOverride == nil {
            state.firstPersonClearanceLift=max(0,target.eye.y-(shot.strike.y+next.shaftSetback(for: shot)*sin(shot.elevation)+Self.firstPersonEyeGap))
        }
        let usesGeneral = next.generalTiming == .selectionMatchedV1 && generalTimingAllowed
        let destination = Destination(context: context, state: state, shot: shot, layout: layout,
                                      target: target, resetThirdPerson: resetThirdPerson)
        if usesGeneral && animated && restart {
            if transition?.destination == destination { return true }
            if simd_distance(pose.eye, target.eye) < 0.00001,
               abs(Self.angleDelta(pose.yaw, target.yaw)) < 0.00001,
               abs(pose.pitch - target.pitch) < 0.00001,
               abs(pose.verticalFOV - target.verticalFOV) < 0.0001 {
                pose = target; transition = nil; return true
            }
        }
        if animated {
            if restart || transition == nil || (transition?.framing != nil && framing == nil) {
                let framedPath = next.anchoredTransitions == true ? framing : nil
                let canLift = next.anchoredTransitions != true && simd_distance(pose.eye, target.eye) >= 0.0001
                let lift: Float = canLift ? min(0.15,max(0,layout.ceilingY-0.2-max(pose.eye.y,target.eye.y))) : 0
                let length=simd_distance(pose.eye,target.eye)+4*lift
                let angle=abs(Self.angleDelta(pose.yaw,target.yaw))+abs(target.pitch-pose.pitch)+2*lift
                var seconds=max(0.25,1.875*Double(length)/1.8,1.875*Double(angle)/(.pi/2),
                                1.875*Double(abs(target.verticalFOV-pose.verticalFOV))/40)
                var channelTimes: [Double]?
                if let turnPace, let framedPath {
                    let from = pose.eye - framedPath.start
                    let to = target.eye - framedPath.end
                    let orbitAngle = abs(Self.angleDelta(atan2(from.z, from.x), atan2(to.z, to.x)))
                    // A moving cue also limits anchor translation to 3 m/s.
                    let cruiseTime = max(Double(orbitAngle) / turnPace.radiansPerSecond, Double(simd_distance(framedPath.start, framedPath.end)) / 3)
                    seconds = max(2 * turnPace.rampSeconds, cruiseTime + turnPace.rampSeconds)
                } else if usesGeneral {
                    channelTimes = Self.channelTimes(from: pose, to: target, framing: framedPath, layout: layout)
                    if let total = channelTimes?.last {
                        seconds = max(0.32, total + 0.16)
                    }
                } else if let framedPath {
                    seconds = max(seconds, Self.framedDuration(from: pose, to: target, along: framedPath, layout: layout))
                }
                transition = .init(origin:pose,start:time,duration:max(duration ?? seconds,seconds),lift:lift,
                                   targetYaw:pose.yaw+Self.angleDelta(pose.yaw,target.yaw),previousTargetYaw:target.yaw,
                                   fixedTarget:targetOverride,framing:framedPath,
                                   rampSeconds: turnPace?.rampSeconds ?? (channelTimes == nil ? nil : 0.16),
                                   channelTimes: channelTimes, destination: usesGeneral ? destination : nil)
            }
        } else if transition == nil { pose=target }
        if var move=transition {
            move.fixedTarget=targetOverride
            move.targetYaw += Self.angleDelta(move.previousTargetYaw,target.yaw)
            move.previousTargetYaw=target.yaw; transition=move
        }
        if next.view == .thirdPerson {
            if next.fixedAxisOrbit == true {
                let offset = Self.strikeOffset(shot)
                let requestedRadius = hypot(next.distance + offset.x, offset.y)
                if hypot(target.eye.x - shot.cue.x, target.eye.z - shot.cue.z) < requestedRadius - 0.001 {
                    diagnostic = "room-distance-clamped"
                }
            } else {
                let desired = next.distance * Self.legacyRadius(shot.bearing + next.observationYaw) / Self.legacyRadius(shot.bearing)
                if hypot(target.eye.x-shot.strike.x,target.eye.z-shot.strike.z) < desired-0.001 { diagnostic="room-distance-clamped" }
            }
        } else if next.view == .firstPerson, state.firstPersonClearanceLift > 0.001 { diagnostic="table-clearance-lift" }
        if next.view == .overview, next.overviewFramingLift > 0 { diagnostic="overview-framing-lift" }
        // During a continuing aim return, only update the destination, never restart its clock.
        return true
    }
    /// Pure endpoint terms reused only while constructing one sampled motion.
    /// No scene visibility, live pose, or recording state is retained here.
    private struct PreparedFraming {
        let start: SIMD2<Float>
        let end: SIMD2<Float>
        let fromYaw: Float
        let toYaw: Float
        let fromRadius: Float
        let toRadius: Float

        init?(from origin: Pose, to target: Pose, along framing: FramingPath, layout: Layout) {
            guard let start = origin.project(framing.start, layout: layout),
                  let end = target.project(framing.end, layout: layout) else { return nil }
            self.start = start
            self.end = end
            let from = origin.eye - framing.start, to = target.eye - framing.end
            fromYaw = atan2(from.z, from.x)
            toYaw = atan2(to.z, to.x)
            fromRadius = hypot(from.x, from.z)
            toRadius = hypot(to.x, to.z)
        }
    }
    private static func framedPose(from origin: Pose, to target: Pose, along framing: FramingPath,
                                   at blend: Float, layout: Layout, prepared: PreparedFraming? = nil) -> Pose? {
        if blend <= 0 { return layout.legalEye(origin.eye) ? origin : nil }
        if blend >= 1 { return layout.legalEye(target.eye) ? target : nil }
        guard let prepared = prepared ?? PreparedFraming(from: origin, to: target, along: framing, layout: layout) else { return nil }
        let start = prepared.start, end = prepared.end

        // Interpolate around the framed subject so switching from the other side
        // of the table cannot send the eye through that point.
        let point = framing.point(at: blend)
        let fromYaw = prepared.fromYaw, toYaw = prepared.toYaw
        let bearing = fromYaw + angleDelta(fromYaw, toYaw) * blend
        let back = SIMD2<Float>(cos(bearing), sin(bearing))
        let fromRadius = prepared.fromRadius, toRadius = prepared.toRadius
        let preferredRadius = fromRadius + (toRadius - fromRadius) * blend
        let wallX = abs(back.x) > 0.00001
            ? (layout.roomHalfExtents.x - (back.x > 0 ? point.x : -point.x)) / abs(back.x) : Float.infinity
        let wallZ = abs(back.y) > 0.00001
            ? (layout.roomHalfExtents.y - (back.y > 0 ? point.z : -point.z)) / abs(back.y) : Float.infinity
        let radius = min(preferredRadius, min(wallX, wallZ) - 0.0001)
        guard radius > 0.001 else { return nil }
        let eye = SIMD3<Float>(point.x + radius * back.x,
                               origin.eye.y + (target.eye.y - origin.eye.y) * blend,
                               point.z + radius * back.y)
        guard layout.legalEye(eye) else { return nil }

        let screen = start + (end - start) * blend
        let fov = origin.verticalFOV + (target.verticalFOV - origin.verticalFOV) * blend
        let tangent = tan(fov * .pi / 360)
        let ray = simd_normalize(SIMD3<Float>((2 * screen.x - 1) * tangent * layout.aspect,
                                              (1 - 2 * screen.y) * tangent, -1))
        let delta = point - eye
        // With zero roll the camera's right vector stays in XZ. Match that
        // component first, then solve pitch from the remaining forward depth.
        let rightRatio = simd_length(delta) * ray.x / radius
        let yaw = bearing - asin(min(0.999999, max(-0.999999, rightRatio)))
        let forwardDepth = -cos(yaw) * delta.x - sin(yaw) * delta.z
        let pitch = atan2(delta.y, forwardDepth) + atan((2 * screen.y - 1) * tangent)
        return .looking(eye: eye, yaw: yaw, pitch: pitch, verticalFOV: fov)
    }

    /// Independent channels preserve the accepted orbit speed. In particular,
    /// tangential eye travel is not subjected to the old 1.8 m/s chord limit.
    private static func channelTimes(from origin: Pose, to target: Pose, framing: FramingPath?,
                                     layout: Layout) -> [Double]? {
        let steps = 96
        let prepared: PreparedFraming?
        if let framing {
            guard let endpoints = PreparedFraming(from: origin, to: target, along: framing, layout: layout) else { return nil }
            prepared = endpoints
        } else {
            prepared = nil
        }
        var times = [0.0]
        var previous = origin
        for step in 1...steps {
            let u = Float(step) / Float(steps)
            let current: Pose
            var travel: Double
            if let framing {
                guard let p = framedPose(from: origin, to: target, along: framing, at: u, layout: layout, prepared: prepared) else { return nil }
                current = p
                let a = previous.eye - framing.point(at: Float(step - 1) / Float(steps))
                let b = current.eye - framing.point(at: u)
                let orbit = abs(angleDelta(atan2(a.z, a.x), atan2(b.z, b.x)))
                let radial = abs(hypot(b.x, b.z) - hypot(a.x, a.z))
                let anchor = simd_distance(framing.start, framing.end) / Float(steps)
                travel = max(Double(orbit) / TurnPace.selection120.radiansPerSecond,
                             Double(radial) / 3, Double(anchor) / 3)
            } else {
                current = .looking(eye: simd_mix(origin.eye, target.eye, SIMD3(repeating: u)),
                    yaw: origin.yaw + angleDelta(origin.yaw, target.yaw) * u,
                    pitch: origin.pitch + (target.pitch - origin.pitch) * u,
                    verticalFOV: origin.verticalFOV + (target.verticalFOV - origin.verticalFOV) * u)
                travel = Double(simd_distance(current.eye, previous.eye)) / 1.8
            }
            travel = max(travel,
                Double(abs(angleDelta(previous.yaw, current.yaw))) / TurnPace.selection120.radiansPerSecond,
                Double(abs(current.eye.y - previous.eye.y)) / 1.8,
                Double(abs(current.pitch - previous.pitch)) / (.pi / 2),
                Double(abs(current.verticalFOV - previous.verticalFOV)) / 40)
            times.append(times.last! + travel)
            previous = current
        }
        return times
    }

    private static func framedDuration(from origin: Pose, to target: Pose, along framing: FramingPath,
                                       layout: Layout) -> Double {
        // The moving anchor and room boundary bend the path. Estimate the
        // largest local rate at construction time instead of treating it as a chord.
        let steps = 48
        guard let prepared = PreparedFraming(from: origin, to: target, along: framing, layout: layout) else { return 0 }
        var previous = origin
        var maximumSeconds: Float = 0
        for step in 1...steps {
            guard let current = framedPose(from: origin, to: target, along: framing,
                                           at: Float(step) / Float(steps), layout: layout, prepared: prepared) else { return 0 }
            let distance = simd_distance(previous.eye, current.eye)
            let a = previous.forward, b = current.forward
            let angle = atan2(simd_length(simd_cross(a, b)), simd_dot(a, b))
            maximumSeconds = max(maximumSeconds, distance / 1.8, angle / (.pi / 2))
            previous = current
        }
        // A small margin covers the difference between adjacent samples and
        // the continuous path. The quintic ease has a peak derivative of 1.875.
        return Double(maximumSeconds) * Double(steps) * 1.875 * 1.025
    }

    mutating func advance(to now: Double, clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        guard now.isFinite, now>=time else { return }; time=now
        let sightlines = state.anchoredTransitions == true && state.view == .firstPerson ? nil : clear
        guard let move=transition, let target=move.fixedTarget ?? Self.evaluate(state:state,shot:shot,layout:layout,clear:sightlines) else { return }
        let u=Float(min(1,max(0,(now-move.start)/move.duration)))
        let t=move.blend(at: now)
        if let framing = move.framing,
           let framed = Self.framedPose(from: move.origin, to: target, along: framing, at: t, layout: layout) {
            pose = framed
            if u >= 1 { transition = nil }
            return
        }
        var eye=simd_mix(move.origin.eye,target.eye,SIMD3(repeating:t))
        eye.y += 4*t*(1-t)*move.lift
        guard layout.legalEye(eye) else { transition=nil; diagnostic="path-outside-safe-volume"; return }
        // Follow a quaternion arc, then solve the gaze from the lifted eye. This
        // avoids the zero-length gaze produced by blending opposite look vectors.
        let rotation=Pose.looking(eye:eye, yaw:move.origin.yaw+(move.targetYaw-move.origin.yaw)*t,
                                  pitch:move.origin.pitch+(target.pitch-move.origin.pitch)*t,verticalFOV:60).orientation
        let gaze=rotation.act(SIMD3<Float>(0,0,-2)) - SIMD3<Float>(0,4*t*(1-t)*move.lift,0)
        let d=simd_normalize(gaze)
        pose = .looking(eye:eye,yaw:atan2(-d.z,-d.x),pitch:asin(min(1,max(-1,d.y))),
                        verticalFOV:move.origin.verticalFOV+(target.verticalFOV-move.origin.verticalFOV)*t)
        if u>=1 { pose=target; transition=nil }
    }
    mutating func apply(_ input: Input,
                        clear: ((SIMD3<Float>, [SIMD3<Float>]) -> Bool)? = nil) {
        advance(to:input.time)
        let maximumLift: Float = state.anchoredTransitions == true || (input.shot ?? shot).observationOnlyAddress == true ? 0.65 : 0.20
        if let lift=input.clearanceLift, lift.isFinite, (0...(maximumLift + 0.0001)).contains(lift) {
            state.firstPersonClearanceLift=lift
        }
        switch input.kind {
        case .restore: if let value=input.snapshot { _=restore(value,requireSameContext: !input.restoringBoard) }
        case .focus: if let point=input.point {
            // Historical focus inputs ignored animated; preserve those recordings.
            focus(on:point, animated:state.generalTiming == .selectionMatchedV1 ? input.animated : true)
        }
        case .target: if let shot=input.shot {
            selectTarget(shot: shot, preservesVisiblePose: input.preservesVisiblePose == true, animated: input.animated,
                         turnPace: input.turnPace ?? (input.pacedTargetTurn == true ? .original180 : nil))
        }
        case .watchBreak: watchBreak(animated: input.animated, duration: input.breakPullbackSeconds)
        case .beginObservation: beginObservation()
        case .pan: pan(input.delta)
        case .pinch: pinch(input.scale, preservingPitch: input.preservePinchPitch == true, clear: clear)
        case .view: if let view=input.view { _=select(view,animated:input.animated,shot:input.shot,turnPace:input.turnPace,resetThirdPerson:input.resetThirdPerson == true) }
        case .aim: if let shot=input.shot { updateShot(shot,manuallyAimed:true) }
        case .shot: if let shot=input.shot { updateShot(shot,manuallyAimed:false) }
        case .release: release()
        case .layout: if let layout=input.layout { setLayout(layout) }
        case .context: if let context=input.context { setContext(context) }
        }
    }
    static func angleDelta(_ a: Float, _ b: Float) -> Float { atan2(sin(b-a),cos(b-a)) }
}

private extension SIMD4 where Scalar == Float {
    var wave3FrozenAllFinite: Bool { x.isFinite && y.isFinite && z.isFinite && w.isFinite }
}
