import XCTest
import SceneKit
@testable import CuePhys

final class DirectPolylineMaterializationTests: XCTestCase {
    private var inputs: [ShotInput] {
        let y = BTTablePhysics.surfaceY
        let centerY = y + BallPhysics.radius
        func input(_ cue: SIMD2<Float>, _ target: SIMD2<Float>, _ pocket: Int,
                   _ speed: Float, _ spin: SIMD2<Float> = .zero) -> ShotInput {
            ShotInput(cueBall: .init(cue.x, centerY, cue.y),
                      targetBall: .init(target.x, centerY, target.y), pocketIndex: pocket,
                      velocity: speed, spinX: spin.x, spinY: spin.y, surfaceY: y)
        }
        var collision = input(.init(-0.65, -0.22), .init(0.10, 0.10), 3, 3.2, .init(0.1, -0.15))
        collision.obstacles = [.init(name: "_2", position: .init(0.45, centerY, 0.34)),
                              .init(name: "_3", position: .init(-0.7, centerY, 0.4))]
        return [input(.init(0, 0.32), .init(0, -0.15), 4, 0.8),
                input(.init(0, 0.32), .init(0, -0.15), 4, 2.0),
                input(.init(-0.5, -0.2), .init(0.2, 0.1), 3, 2.5, .init(-0.2, 0.3)),
                input(.init(0.5, -0.2), .init(1.20, 0.24), 3, 2.0),
                input(.init(-0.5, 0.2), .init(-1.20, -0.24), 0, 1.1), collision]
    }

    // Compare every stored prediction/recorder value, with exact floating-point bits.
    // Dictionary/set order is not semantic; the pocketed list is derived from a dictionary.
    private func canonical(_ value: Any) -> String {
        if let x = value as? Float { return "f:\(x.bitPattern)" }
        if let x = value as? Double { return "d:\(x.bitPattern)" }
        if let x = value as? String { return "s:\(x.debugDescription)" }
        let mirror = Mirror(reflecting: value)
        if mirror.children.isEmpty { return String(reflecting: value) }
        var children = mirror.children.map { child -> String in
            if child.label == "pocketedBalls", let names = child.value as? [String] {
                return "pocketedBalls:" + canonical(names.sorted())
            }
            return (child.label ?? "") + ":" + canonical(child.value)
        }
        if mirror.displayStyle == .dictionary || mirror.displayStyle == .set { children.sort() }
        return String(reflecting: type(of: value)) + "[" + children.joined(separator: ",") + "]"
    }

    private func assertSame(_ a: ShotPrediction, _ b: ShotPrediction, _ context: String,
                            file: StaticString = #filePath, line: UInt = #line) {
        let left = Array(Mirror(reflecting: a).children)
        let right = Array(Mirror(reflecting: b).children)
        XCTAssertEqual(left.count, right.count, file: file, line: line)
        for (a, b) in zip(left, right) {
            if a.label == "pocketedBalls" {
                XCTAssertEqual((a.value as! [String]).sorted(), (b.value as! [String]).sorted(),
                               context, file: file, line: line)
                continue
            }
            XCTAssertEqual(canonical(a.value), canonical(b.value), "\(context) / \(a.label ?? "?")",
                           file: file, line: line)
        }
    }

    func testSelectedPredictionMatchesFrozenEagerSearch() {
        // The direct target transfers its motion to the ball blocking its pocket
        // line. This exercises the ordinary rejected-candidate fallback, unlike
        // clean pot fixtures that legitimately return their first candidate.
        var blocked = inputs[1]
        blocked.obstacles = [.init(name: "_2", position: .init(0.035, blocked.targetBall.y, -0.4))]
        let searchInputs = inputs + [blocked]
        var sampledCandidates = 0
        for (index, input) in searchInputs.enumerated() {
            FrozenDirectPolylinePredictor20261211.sampledCandidateCount = 0
            let oldPosition = FrozenDirectPolylinePredictor20261211.predictForPositionSolve(input)
            let count = FrozenDirectPolylinePredictor20261211.sampledCandidateCount
            let newPosition = ShotPredictor.predictForPositionSolve(input)
            assertSame(newPosition, oldPosition, "position \(index)")
            sampledCandidates += count
            print("DIRECT_POLYLINES case=\(index) positionOldCandidates=\(count) selectedRecorder=\(newPosition.recorder != nil) termination=\(String(describing: oldPosition.termination)) objectPocketed=\(oldPosition.objectPocketed)")
            let oldDirect = FrozenDirectPolylinePredictor20261211.predict(input)
            let newDirect = ShotPredictor.predict(input)
            assertSame(newDirect, oldDirect, "direct \(index)")
        }
        XCTAssertGreaterThan(sampledCandidates, searchInputs.count,
                             "Corpus must exercise rejected candidates, not only single-result searches")
    }

    func testDeferredSamplingKeepsRecorderIdentityAndPresentation() throws {
        var pocketTailChecks = 0
        for (index, input) in inputs.enumerated() {
            var seed = ShotPrediction()
            let context = try XCTUnwrap(ShotPredictor.prepareAim(input, into: &seed))
            let offset = ShotPredictor.positionAimOffset(input: input, context: context)
            seed.aimOffsetUsed = offset
            let direction = context.aimDir.rotatedY(offset)
            let eager = ShotPredictor.buildPrediction(finalAim: direction, context: context, input: input,
                result: seed, maxEvents: 500, maxTime: 15)
            let deferred = ShotPredictor.buildPrediction(finalAim: direction, context: context, input: input,
                result: seed, maxEvents: 500, maxTime: 15, buildPolylines: false)
            XCTAssertTrue(deferred.cuePath.isEmpty && deferred.objectPath.isEmpty && deferred.extraBallPaths.isEmpty)
            let recorder = try XCTUnwrap(deferred.recorder)
            XCTAssertEqual(canonical(recorder), canonical(try XCTUnwrap(eager.recorder)))
            let materialized = ShotPredictor.materializeDirectPolylines(deferred, surfaceY: input.surfaceY)
            XCTAssertTrue(materialized.recorder === recorder, "No second physics run or recorder copy")
            assertSame(materialized, eager, "same recorder \(index)")
            if let entry = recorder.pocketEntries.first {
                // Missing tails (including an earlier failed attempt) must not be
                // retried by the selected-recorder sampling stage.
                let missingTail = TrajectoryRecorder()
                missingTail.recordPocketEntry(ball: entry.ball, pocketID: entry.pocketID,
                    time: entry.time, source: entry.source, geometry: entry.geometry)
                _ = TrajectoryPlayback(recorder: missingTail, surfaceY: input.surfaceY + BallPhysics.radius,
                                       preparePocketTails: false)
                XCTAssertTrue(missingTail.collectionTailsByBallName.isEmpty)
                _ = TrajectoryPlayback(recorder: missingTail, surfaceY: input.surfaceY + BallPhysics.radius)
                XCTAssertFalse(missingTail.collectionTailsByBallName.isEmpty,
                               "The same recorder must exercise a real default tail attachment")
                pocketTailChecks += 1
            }
        }
        XCTAssertGreaterThan(pocketTailChecks, 0)
    }

    func testScoringExplicitOffsetAndCancellationRemainEquivalent() {
        for (index, input) in inputs.enumerated() {
            for presentation in [false, true] {
                let old = FrozenDirectPolylinePredictor20261211.predictForPositionSolve(
                    input, aimOffset: 0.001, includePresentation: presentation)
                let new = ShotPredictor.predictForPositionSolve(
                    input, aimOffset: 0.001, includePresentation: presentation)
                assertSame(new, old, "explicit \(index) / \(presentation)")
            }
            assertSame(ShotPredictor.predictForPositionSolve(input, includePresentation: false),
                       FrozenDirectPolylinePredictor20261211.predictForPositionSolve(input, includePresentation: false),
                       "scoring \(index)")
        }
        let cancellation = PredictionCancellation()
        cancellation.cancel()
        let cancelled = ShotPredictor.predict(inputs[0], bankCancellation: cancellation)
        XCTAssertEqual(cancelled.termination, .cancelled)
        XCTAssertNil(cancelled.recorder)
        let empty = ShotPredictor.materializeDirectPolylines(ShotPrediction(), surfaceY: 0.8,
                                                            cancellation: cancellation)
        XCTAssertEqual(empty.termination, .cancelled)
        XCTAssertNil(empty.recorder)
    }

    func testFreeStationaryElisionMatchesCompleteFrozenPredictions() throws {
        let surface = BTTablePhysics.surfaceY
        let y = surface + BallPhysics.radius
        var balls: [ObstacleBall] = [.init(name: "_1", position: .init(0, y, 0))]
        for z: Float in [-0.45, 0.25, 0.45] {
            for x: Float in [-0.9, -0.3, 0.3, 0.9] {
                balls.append(.init(name: "_\(balls.count + 1)", position: .init(x, y, z)))
            }
        }
        let cue = SCNVector3(-0.8, y, 0)
        for (index, a) in balls.enumerated() {
            XCTAssertGreaterThan((a.position - cue).length(), 2 * BallPhysics.radius)
            for b in balls.dropFirst(index + 1) {
                XCTAssertGreaterThan((a.position - b.position).length(), 2 * BallPhysics.radius)
            }
        }
        var skippedBalls = 0
        var avoidedQueries = 0
        for (index, values) in [(Float(0.8), Float(0), Float(0)),
                               (2, 0, 0), (3.2, 0.2, -0.3), (1.6, -0.2, 0.3)].enumerated() {
            for presentation in [false, true] {
                let old = FrozenDirectPolylinePredictor20261211.simulateFree(cueBall: cue,
                    aimDir: .init(1, 0, 0), velocity: values.0, spinX: values.1, spinY: values.2,
                    surfaceY: surface, balls: balls, includePresentation: presentation)
                let new = ShotPredictor.simulateFree(cueBall: cue,
                    aimDir: .init(1, 0, 0), velocity: values.0, spinX: values.1, spinY: values.2,
                    surfaceY: surface, balls: balls, includePresentation: presentation)
                assertSame(new, old, "free \(index) / \(presentation)")
                if presentation {
                    let recorder = try XCTUnwrap(new.recorder)
                    let count = recorder.framesByBallName.filter { name, frames in
                        name != ShotInput.cueBallName && ShotPredictor.hasConstantStationaryPlanarPath(
                            frames, ballName: name, recorder: recorder)
                    }.count
                    // Exact old loop count; this is work avoided, not a timing measurement.
                    var queries = 0
                    var t: Float = 0
                    if new.duration <= 1e-4 { queries = 1 }
                    else { while t <= new.duration + 1e-4 { queries += 1; t += 1.0 / 120.0 } }
                    skippedBalls += count
                    avoidedQueries += count * queries
                    print("FREE_STATIONARY case=\(index) skippedBalls=\(count) oldQueriesPerBall=\(queries) duration=\(new.duration) retainedMovingPaths=\(new.extraBallPaths.count)")
                }
            }
        }
        XCTAssertGreaterThan(skippedBalls, 0)
        XCTAssertGreaterThan(avoidedQueries, skippedBalls)
        let cancellation = PredictionCancellation()
        cancellation.cancel()
        assertSame(ShotPredictor.simulateFree(cueBall: cue, aimDir: .init(1, 0, 0), velocity: 2,
            spinX: 0, spinY: 0, surfaceY: surface, balls: balls, cancellation: cancellation),
            FrozenDirectPolylinePredictor20261211.simulateFree(cueBall: cue, aimDir: .init(1, 0, 0),
            velocity: 2, spinX: 0, spinY: 0, surfaceY: surface, balls: balls, cancellation: cancellation),
            "cancelled free")
        print("FREE_STATIONARY_TOTAL skippedBalls=\(skippedBalls) avoidedStateQueries=\(avoidedQueries)")
    }

    func testFreeStationaryGuardRejectsMovementInvalidFramesAndSpatialOverrides() throws {
        let surface = BTTablePhysics.surfaceY
        let y = surface + BallPhysics.radius
        func frame(_ time: Float, _ x: Float = 0.3, _ state: BallMotionState = .stationary) -> BallFrame {
            .init(time: time, position: .init(x, y, 0.2), velocity: SCNVector3Zero,
                  angularVelocity: SCNVector4(0, 0, 0, 0), state: state)
        }
        let recorder = TrajectoryRecorder()
        let frames = [frame(1), frame(0), frame(1)]
        for f in frames { recorder.recordFrame(ballName: "still", frame: f) }
        XCTAssertTrue(ShotPredictor.hasConstantStationaryPlanarPath(frames, ballName: "still", recorder: recorder))
        let playback = TrajectoryPlayback(recorder: recorder, surfaceY: y)
        for t: Float in [0, 0.5, 1, 2, 15] {
            let value = try XCTUnwrap(playback.stateAt(ballName: "still", time: t))
            XCTAssertEqual(value.position.x.bitPattern, Float(0.3).bitPattern)
            XCTAssertEqual(value.position.z.bitPattern, Float(0.2).bitPattern)
        }
        for invalid in [[], [frame(0), frame(1, 0.300001)],
                        [frame(0), frame(1, 0.3, .sliding)], [frame(0), frame(1, 0.3, .rolling)],
                        [frame(0), frame(1, 0.3, .spinning)], [frame(0), frame(1, 0.3, .pocketed)],
                        [frame(Float.nan)], [frame(0, Float.infinity)], [frame(0, Float.nan)],
                        [frame(0, Float(0)), frame(1, -Float(0))]] {
            XCTAssertFalse(ShotPredictor.hasConstantStationaryPlanarPath(invalid, ballName: "still", recorder: recorder))
        }
        typealias S = LocalPocketSimulation.State
        let start = S(time: 0, position: .init(0.3, Double(y), 0.2), velocity: .init(1, 0, 0), omega: .zero)
        let end = S(time: 1, position: .init(1.3, Double(y), 0.2), velocity: .init(1, 0, 0), omega: .zero)
        recorder.recordLocalIntervals(ballName: "still", intervals: [
            .init(start: start, duration: 1, acceleration: .zero, angularAcceleration: .zero, end: end)])
        XCTAssertFalse(ShotPredictor.hasConstantStationaryPlanarPath(frames, ballName: "still", recorder: recorder))
        XCTAssertNotEqual(playback.stateAt(ballName: "still", time: 0.5)?.position.x.bitPattern,
                          Float(0.3).bitPattern)

        // Real default pocket-tail attachment overrides otherwise stationary frames.
        let predicted = FrozenDirectPolylinePredictor20261211.predict(inputs[1])
        let oldRecorder = try XCTUnwrap(predicted.recorder)
        let entry = try XCTUnwrap(oldRecorder.pocketEntries.first)
        let tailRecorder = TrajectoryRecorder()
        tailRecorder.recordPocketEntry(ball: entry.ball, pocketID: entry.pocketID, time: entry.time,
                                       source: entry.source, geometry: entry.geometry)
        for f in frames { tailRecorder.recordFrame(ballName: entry.ball.name, frame: f) }
        _ = TrajectoryPlayback(recorder: tailRecorder, surfaceY: y)
        XCTAssertNotNil(tailRecorder.collectionTailsByBallName[entry.ball.name])
        XCTAssertFalse(ShotPredictor.hasConstantStationaryPlanarPath(frames,
            ballName: entry.ball.name, recorder: tailRecorder))
    }
}
