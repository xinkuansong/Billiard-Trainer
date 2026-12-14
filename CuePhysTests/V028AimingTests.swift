import XCTest
import SceneKit
@testable import CuePhys

/// V028 W1. Top-down XZ metres. Keep the evidence in the test result, never in the app bundle.
final class V028AimingTests: XCTestCase {
    func test_contactPoint_correspondingPointsMatchGhost() {
        let r = CGFloat(BallPhysics.radius)
        for angle in 0...60 {
            let s = AimingMethodsGeometry.scene(cutAngleDeg: CGFloat(angle))
            let c = s.cue, t = s.target, g = s.ghost, q = s.targetContact, a = s.cueContact
            XCTAssertEqual(hypot(g.x-t.x, g.y-t.y), 2*r, accuracy: 1e-8)
            XCTAssertEqual(hypot(q.x-t.x, q.y-t.y), r, accuracy: 1e-8)
            XCTAssertEqual(q.x-a.x, g.x-c.x, accuracy: 1e-8)
            XCTAssertEqual(q.y-a.y, g.y-c.y, accuracy: 1e-8)
            let miss = AimingMethodsGeometry.misleadAngleDeg(scene: s)
            let theta = CGFloat(angle) * .pi / 180
            // In the C→G basis, G→Q contributes R cos θ along the shot and R sin θ across it.
            let expected = atan2(r*sin(theta), s.cueDistance + r*cos(theta)) * 180 / .pi
            XCTAssertEqual(miss, expected, accuracy: 0.00001)
            if angle == 30 {
                XCTAssertEqual(miss, 1.84, accuracy: 0.001)
                XCTAssertEqual(AimingMethodsGeometry.classicOverlap(cutAngleDegrees: 30), 0.5, accuracy: 1e-8)
            }
        }
    }

    private struct Result: Codable, Equatable {
        let offsetRadians: Float
        let shaftXZ, initialVelocityXZ, impactXZ, targetAtImpactXZ, departureXZ: [Float]
        let impactSeconds, durationSeconds: Float
        let events: [Event]
        let outcome: String
        let directPot, scratch: Bool
        let targetContacts: Int
        let termination: String
    }

    private struct Event: Codable, Equatable {
        let seconds: Float
        let kind, ball: String
        let other: String
    }

    private struct Pair: Codable {
        let id: String
        let speed, spinX, spinY, surfaceY: Float
        let pocket: Int
        let cueXZ, targetXZ, aimPointXZ, ghostXZ: [Float]
        let cutDegrees: Double
        let fixed, automatic: Result
        let replayMatched: Bool
    }

    private func xz(_ p: SCNVector3) -> [Float] { [p.x, p.z] }

    private func result(_ p: ShotPrediction, pocket: Int) throws -> Result {
        let cue = ShotInput.cueBallName, target = ShotInput.targetBallName
        XCTAssertTrue(p.hasFinalTableState, String(describing: p.termination))
        let record = try XCTUnwrap(p.recorder)
        let impact = try XCTUnwrap(p.firstCueImpact)
        XCTAssertEqual(impact.ball, target)
        let hitTarget = try XCTUnwrap(impact.targetCenter)
        // EventDrivenEngine.separateOverlappingBalls / EngineNumerics.makeBallBallKiss
        // preserve 30 or 10 µm of clearance. Geometry above still requires exactly 2R.
        let gap = hitTarget.distanceXZ(to: impact.center) - BallPhysics.diameter
        XCTAssertTrue(abs(gap - 1e-5) < 1e-7 || abs(gap - 3e-5) < 1e-7, "clearance in m: \(gap)")
        let impulse = try XCTUnwrap(record.firstBallContacts[cue])
        XCTAssertEqual(impulse.time, impact.time)
        XCTAssertEqual(impulse.other.name, target)
        XCTAssertEqual(xz(impulse.incoming.position), xz(impact.center))
        XCTAssertEqual(xz(impulse.other.position), xz(hitTarget))
        let events = p.events.map { e -> Event in
            switch e.kind {
            case let .ballBall(a,b): return Event(seconds: e.time, kind: "ball", ball: a, other: b)
            case let .ballCushion(a):
                return Event(seconds: e.time, kind: "rail", ball: a, other: e.cushionIndex.map { String($0) } ?? "unknown")
            case let .pocket(a,id): return Event(seconds: e.time, kind: "pocket", ball: a, other: id)
            }
        }
        let contacts = events.filter { $0.kind == "ball" && ($0.ball == target || $0.other == target) }
        let targetPocket = events.first { $0.kind == "pocket" && $0.ball == target }?.other
        let scratch = events.contains { $0.kind == "pocket" && $0.ball == cue }
        XCTAssertEqual(scratch, p.cuePocketed)
        let outcome = AccuracyShotJudgement.evaluate(p, pocketIndex: pocket)
        XCTAssertNotEqual(outcome, .technicalFailure)
        let direct = ShotPredictor.isDirectPot(p, pocketIndex: pocket)
        if direct {
            XCTAssertEqual(targetPocket, "pocket_\(pocket)")
            XCTAssertEqual(contacts.count, 1)
            XCTAssertFalse(scratch)
            XCTAssertEqual(outcome, .success)
        }
        return Result(offsetRadians: try XCTUnwrap(p.aimOffsetUsed),
                      shaftXZ: xz(try XCTUnwrap(p.strikeDirection)),
                      initialVelocityXZ: xz(try XCTUnwrap(record.framesByBallName[cue]?.first).velocity),
                      impactXZ: xz(impact.center), targetAtImpactXZ: xz(hitTarget),
                      departureXZ: xz(try XCTUnwrap(p.objectDepartureDir)),
                      impactSeconds: impact.time, durationSeconds: record.duration,
                      events: events, outcome: outcome.rawValue, directPot: direct, scratch: scratch,
                      targetContacts: contacts.count, termination: String(describing: try XCTUnwrap(p.termination)))
    }

    func test_sameInput_fixedVersusAuto_replaysFinalChoice() throws {
        let samples: [(String, CGFloat, Float, Float, Float)] = [
            ("straight", 0, 2, 0, 0), ("half", 30, 2, 0, 0),
            ("slow", 30, 1.2, 0, 0), ("fast", 30, 3, 0, 0),
            ("follow", 30, 2, 0, 0.3), ("draw", 30, 2, 0, -0.3),
            ("left", 30, 2, 0.3, 0), ("right", 30, 2, -0.3, 0)
        ]
        let setup = AimingCorrectionMath.teachingSetup()
        let pocket = setup.pocketIndex, y = setup.surfaceY
        let point = AngleSceneCalculator.effectivePocketAimPoint(targetBall: setup.target, pocketIndex: pocket, surfaceY: y)
        var pairs = [Pair]()
        for (id, angle, speed, sx, sy) in samples {
            XCTAssertLessThanOrEqual(hypotf(sx,sy), CuePhysics.miscueLimitFraction)
            let s = AimingMethodsGeometry.scene(cutAngleDeg: angle, target: CGPoint(x: CGFloat(setup.target.x), y: CGFloat(setup.target.z)),
                                                pocket: CGPoint(x: CGFloat(point.x), y: CGFloat(point.z)))
            var input = AimingCorrectionMath.makeInput(velocity: speed, spinX: sx, spinY: sy, setup: setup)
            input.cueBall = SCNVector3(Float(s.cue.x), y, Float(s.cue.y))
            var seed = ShotPrediction()
            let ctx = try XCTUnwrap(ShotPredictor.prepareAim(input, into: &seed), id)
            let cut = try XCTUnwrap(seed.cutAngleDeg)
            XCTAssertEqual(cut, Double(angle), accuracy: 0.03, id)
            XCTAssertEqual(ctx.ghost.x, Float(s.ghost.x), accuracy: 1e-6)
            XCTAssertEqual(ctx.ghost.z, Float(s.ghost.y), accuracy: 1e-6)
            func run(_ offset: Float?) throws -> Result {
                let p = ShotPredictor.predictForPositionSolve(input, aimOffset: offset, includePresentation: true)
                return try result(p, pocket: pocket)
            }
            let a = try run(0), b = try run(nil), replay = try run(b.offsetRadians)
            XCTAssertEqual(a.offsetRadians, 0)
            XCTAssertEqual(a.shaftXZ, xz(ctx.aimDir))
            XCTAssertEqual(b, replay, id)
            pairs.append(Pair(id: id, speed: speed, spinX: sx, spinY: sy, surfaceY: y, pocket: pocket,
                              cueXZ: xz(input.cueBall), targetXZ: xz(input.targetBall),
                              aimPointXZ: xz(ctx.aimPoint), ghostXZ: xz(ctx.ghost), cutDegrees: cut,
                              fixed: a, automatic: b, replayMatched: b == replay))
        }
        XCTAssertTrue(pairs.contains { $0.automatic.directPot && $0.automatic.shaftXZ != $0.fixed.shaftXZ })
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let attachment = XCTAttachment(data: try encoder.encode(pairs), uniformTypeIdentifier: "public.json")
        attachment.name = "V028-W1.json"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
