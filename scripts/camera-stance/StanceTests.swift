import XCTest
import simd

final class StanceTests: XCTestCase {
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
            XCTAssertTrue(original.select(view, resetThirdPerson: true))
            let old = try XCTUnwrap(original.snapshot().motion)
            original.advance(to: old.start + old.duration + 0.01)
            let end = original.pose
            XCTAssertTrue(c.select(view, resetThirdPerson: true, stanceTrial: true))
            XCTAssertEqual(c.pose, start)
            let m = try XCTUnwrap(c.snapshot().motion)
            let down = view == .firstPerson
            #if STANCE_MID
            XCTAssertEqual(m.duration, down ? 1.025 : 0.95, accuracy: 0.001)
            #elseif STANCE_B
            XCTAssertEqual(m.duration, down ? 1.15 : 1.05, accuracy: 0.001)
            #else
            XCTAssertEqual(m.duration, down ? 0.66 : 0.61, accuracy: 0.001)
            #endif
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
            XCTAssertTrue(c.select(.firstPerson, stanceTrial: true))
            c.advance(to: t-0.001)
            let y = c.pose.eye.y
            c.advance(to: t)
            let start = c.pose
            XCTAssertTrue(c.select(.thirdPerson, resetThirdPerson: true, stanceTrial: true))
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
                                               resetThirdPerson: true, stanceTrial: true))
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
                        XCTAssertTrue(c.select(view, resetThirdPerson: true, stanceTrial: true, clear: clear))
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
        let input = Camera.Input(time: 0, kind: .view, view: .firstPerson, stanceTrial: true)
        let record = Camera.Recording(geometryID: "stance", initial: c.snapshot(), layout: c.layout, inputs: [input])
        let decoded = try JSONDecoder().decode(Camera.Recording.self, from: JSONEncoder().encode(record))
        var replay = try XCTUnwrap(Camera(recording: decoded))
        replay.apply(try XCTUnwrap(decoded.inputs.first))
        XCTAssertTrue(c.select(.firstPerson, stanceTrial: true))
        c.advance(to: 0.31)
        let m = try XCTUnwrap(c.snapshot().motion)
        XCTAssertTrue(c.select(.firstPerson, stanceTrial: true))
        XCTAssertEqual(c.snapshot().motion?.start,m.start)
        for i in 32...120 {
            replay.advance(to: Double(i)/100)
            c.advance(to: Double(i)/100)
            XCTAssertEqual(c.pose, replay.pose)
        }
        var old = try camera()
        old.apply(.init(time: 0,kind: .view,view: .firstPerson))
        XCTAssertNil(old.snapshot().motion?.stance)
        XCTAssertEqual(try XCTUnwrap(old.snapshot().motion).duration, 0.477458, accuracy: 0.001)
        XCTAssertTrue(c.select(.thirdPerson, animated: false, stanceTrial: true))
        XCTAssertFalse(c.hasPendingMotion)
        c.pan(.init(400,0))
        XCTAssertTrue(c.select(.thirdPerson, stanceTrial: true))
        XCTAssertNil(c.snapshot().motion?.stance)
        c.watchBreak(animated: true, duration: 1.5)
        XCTAssertNil(c.snapshot().motion?.stance)
    }
}
