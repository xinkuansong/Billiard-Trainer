import XCTest
import SceneKit
@testable import CuePhys

/// 物理求解性能门槛（D-C4）。
///
/// 此前 predict 性能（单杆 ~150–200ms、满台数百 ms）仅在 `PROGRESS.md` 口头记录，无自动断言；
/// 后续任何改动若拖慢求解（如提高搜索保真度、增加事件数）都无 CI 告警。本套件钉死**绝对预算**
/// 上限，捕获数量级回归（而非微基准）。预算取得**宽松**以容忍 CI/模拟器机器抖动；同时打印实测
/// 中位数，便于人工据真实硬件逐步收紧。
///
/// 注：阈值偏宽是有意的——目标是「不让一次重构把单杆求解从 200ms 拖到 1s+ 而无人察觉」，
/// 而非精确测速。真要做微基准请在固定真机上跑 `measure {}` 指标。
final class PhysicsPerformanceTests: XCTestCase {

    private let R = BallPhysics.radius
    private var surfaceY: Float { BTTablePhysics.surfaceY }

    /// 单杆 predict（典型可进球形）中位耗时应在预算内。
    func test_perf_singlePredict_withinBudget() {
        let sY = surfaceY
        let input = ShotInput(
            cueBall: SCNVector3(-0.2, sY + R, 0.0),
            targetBall: SCNVector3(0.4, sY + R, 0.0),
            pocketIndex: 1, velocity: 3.3, spinX: 0, spinY: 0, surfaceY: sY)
        let median = medianPredictMs(input, warmup: 2, samples: 7)
        let budgetMs: Double = 800
        print(String(format: "[PERF-single] 单杆 predict 中位 %.0fms（预算 %.0fms，PROGRESS 记录 ~150–200ms）", median, budgetMs))
        XCTAssertLessThan(median, budgetMs, "单杆 predict 中位 \(median)ms 超预算 \(budgetMs)ms（疑似性能回归）")
    }

    /// 满台 predict（母球 + 8 障碍球，走位编排器场景）中位耗时应在预算内。
    func test_perf_fullTablePredict_withinBudget() {
        let sY = surfaceY
        let obstacleSpots: [SCNVector3] = [
            SCNVector3(-0.6, sY + R, 0.30), SCNVector3(-0.3, sY + R, -0.25),
            SCNVector3(0.1, sY + R, 0.40), SCNVector3(0.7, sY + R, 0.20),
            SCNVector3(0.9, sY + R, -0.30), SCNVector3(-0.9, sY + R, -0.10),
            SCNVector3(0.5, sY + R, -0.45), SCNVector3(-0.1, sY + R, -0.50),
        ]
        let obstacles = obstacleSpots.enumerated().map { ObstacleBall(name: "_\($0.offset + 1)", position: $0.element) }
        let input = ShotInput(
            cueBall: SCNVector3(-0.4, sY + R, 0.0),
            targetBall: SCNVector3(0.3, sY + R, 0.05),
            pocketIndex: 1, velocity: 3.3, spinX: 0, spinY: 0, surfaceY: sY,
            obstacles: obstacles)
        let median = medianPredictMs(input, warmup: 1, samples: 5)
        let budgetMs: Double = 3000
        print(String(format: "[PERF-fulltable] 满台(母球+8障碍) predict 中位 %.0fms（预算 %.0fms）", median, budgetMs))
        XCTAssertLessThan(median, budgetMs, "满台 predict 中位 \(median)ms 超预算 \(budgetMs)ms")
    }

    /// UI 进袋预测路径（`predictForPositionSolve`，瞄准预测性能优化 P1 后 PositionPlay 三页实时管线）
    /// 中位耗时，仅记录供前后对比，不设硬阈值。与 `test_perf_singlePredict_withinBudget` 同盘面，
    /// 便于直接对照 `predict`（三级网格 75 次模拟）与快路径（黄金分割解析评分 + 1 次全保真）的差距。
    func test_perf_positionSolvePredict_record() {
        let sY = surfaceY
        let input = ShotInput(
            cueBall: SCNVector3(-0.2, sY + R, 0.0),
            targetBall: SCNVector3(0.4, sY + R, 0.0),
            pocketIndex: 1, velocity: 3.3, spinX: 0, spinY: 0, surfaceY: sY)
        for _ in 0..<2 { _ = ShotPredictor.predictForPositionSolve(input, includePresentation: true) }
        var times: [Double] = []
        for _ in 0..<7 {
            let t0 = CFAbsoluteTimeGetCurrent()
            _ = ShotPredictor.predictForPositionSolve(input, includePresentation: true)
            times.append((CFAbsoluteTimeGetCurrent() - t0) * 1000)
        }
        times.sort()
        print(String(format: "[PERF-positionSolve] UI 进袋预测（快路径）中位 %.1fms", times[times.count / 2]))
    }

    /// Xcode 性能指标基线（供本地/真机回归对比，不设硬阈值，仅记录）。
    func test_perf_singlePredict_measureMetric() {
        let sY = surfaceY
        let input = ShotInput(
            cueBall: SCNVector3(-0.2, sY + R, 0.0),
            targetBall: SCNVector3(0.4, sY + R, 0.0),
            pocketIndex: 1, velocity: 3.3, spinX: 0, spinY: 0, surfaceY: sY)
        measure { _ = ShotPredictor.predict(input) }
    }

    // MARK: - Helpers

    private func medianPredictMs(_ input: ShotInput, warmup: Int, samples: Int) -> Double {
        for _ in 0..<warmup { _ = ShotPredictor.predict(input) }
        var times: [Double] = []
        for _ in 0..<samples {
            let t0 = CFAbsoluteTimeGetCurrent()
            _ = ShotPredictor.predict(input)
            times.append((CFAbsoluteTimeGetCurrent() - t0) * 1000)
        }
        times.sort()
        return times[times.count / 2]
    }
}

/// Wave 7: this class is deliberately separate from the existing budget suite.
/// Full stateAt remains the frozen position oracle; no frame-rate claim is made.
final class PolylinePositionQueryTests: XCTestCase {
    private let clothY: Float = 0.8
    private var centerY: Float { clothY + BallPhysics.radius }

    func testPositionOnlyMatchesFrozenStatePositions() throws {
        let states: [BallMotionState] = [.sliding, .rolling, .spinning, .stationary, .pocketed]
        var cases: [(String, [BallFrame])] = [("empty", [])]
        for state in states {
            cases.append(("single-\(state)", [frame(0.25, marker: 0.1, state: state)]))
            cases.append(("pair-\(state)", [frame(0.25, marker: 0.1, state: state), frame(1, marker: 0.6, state: state)]))
        }
        cases += [
            ("duplicate-first-and-later", [frame(0, marker: -0.4, state: .sliding),
                frame(0, marker: -0.3, state: .rolling), frame(0.5, marker: 0.1, state: .rolling),
                frame(0.5, marker: 0.2, state: .spinning), frame(1, marker: 0.3, state: .stationary)]),
            ("out-of-order", [frame(1, marker: 0.7, state: .stationary),
                frame(0, marker: -0.5, state: .sliding), frame(0.5, marker: 0.1, state: .rolling)]),
            ("nonfinite-frame-times", [frame(0, marker: 0.1, state: .sliding),
                frame(.nan, marker: 0.2, state: .rolling), frame(.infinity, marker: 0.3, state: .stationary)]),
            ("nonfinite-position", [frame(0, marker: .nan, state: .sliding),
                frame(1, marker: .infinity, state: .stationary)])
        ]
        for state: BallMotionState in [.sliding, .rolling] {
            for speed: Float in [0, Float(0.0001).nextDown, 0.0001, Float(0.0001).nextUp] {
                cases.append(("zero-threshold-\(state)-\(speed.bitPattern)", [
                    BallFrame(time: 0, position: SCNVector3(0.1, centerY, 0.2), velocity: SCNVector3(speed, 0, 0),
                              angularVelocity: SCNVector4(0, 0, 0, 0), state: state),
                    frame(1, marker: 0.1, state: .stationary)]))
            }
        }
        let queries: [Float] = [-.infinity, -1, -0.0, 0, Float.zero.nextUp,
            Float(0.25).nextDown, 0.25, Float(0.25).nextUp, Float(0.5).nextDown, 0.5, Float(0.5).nextUp,
            Float(1).nextDown, 1, Float(1).nextUp, 1.5, 3, .infinity, .nan]
        for (label, frames) in cases {
            let recorder = TrajectoryRecorder()
            for value in frames { recorder.recordFrame(ballName: "ball", frame: value) }
            for y: Float in [centerY, 1.125] {
                let playback = TrajectoryPlayback(recorder: recorder, surfaceY: y, preparePocketTails: false)
                assertQueryParity(playback, names: ["ball", "missing"], times: queries, label: label)
            }
        }
        let duplicate = TrajectoryRecorder()
        duplicate.recordFrame(ballName: "ball", frame: frame(0, marker: 0.1, state: .stationary))
        duplicate.recordFrame(ballName: "ball", frame: frame(0, marker: 0.2, state: .stationary))
        let duplicatePlayback = TrajectoryPlayback(recorder: duplicate, surfaceY: centerY, preparePocketTails: false)
        XCTAssertEqual(try XCTUnwrap(duplicatePlayback.positionAt(ballName: "ball", time: 0)).x.bitPattern, Float(0.1).bitPattern)
        XCTAssertEqual(try XCTUnwrap(duplicatePlayback.positionAt(ballName: "ball", time: Float.zero.nextUp)).x.bitPattern, Float(0.2).bitPattern)

        // No planar frames for "space"; mixed uses planar values outside local spans.
        for ranges: [(Double, Double)] in [[(0, 1), (1, 2), (1, 2), (3, 4)], [(0, 5), (1, 2)], [(2, 4), (0, 1)]] {
            let recorder = TrajectoryRecorder()
            let intervals = ranges.enumerated().map { interval($0.element.0, $0.element.1, marker: Double($0.offset)) }
            for name in ["space", "mixed"] { recorder.recordLocalIntervals(ballName: name, intervals: intervals) }
            recorder.recordFrame(ballName: "mixed", frame: frame(0, marker: -0.5, state: .rolling))
            recorder.recordFrame(ballName: "mixed", frame: frame(5, marker: 0.5, state: .stationary))
            let playback = TrajectoryPlayback(recorder: recorder, surfaceY: centerY, preparePocketTails: false)
            let times = queries + (0...50).map { Float($0) / 10 }
            assertQueryParity(playback, names: ["space", "mixed"], times: times, label: "unindexed-local")
            recorder.prepareLocalIntervalIndex()
            assertQueryParity(playback, names: ["space", "mixed"], times: times, label: "indexed-local")
            recorder.recordLocalIntervals(ballName: "space", intervals: [interval(0.5, 8, marker: 99)])
            assertQueryParity(playback, names: ["space"], times: times, label: "appended-local")
        }
        for sampled in [false, true] {
            let recorder = TrajectoryRecorder()
            recorder.recordLocalIntervals(ballName: "tail", intervals: [interval(0, 3, marker: -1)])
            let playback = TrajectoryPlayback(recorder: recorder, surfaceY: centerY, preparePocketTails: false)
            assertQueryParity(playback, names: ["tail"], times: queries, label: "before-tail")
            let tail = try installTail(on: recorder, sampled: sampled)
            let edge = Float(tail.start.time)
            let end = Float(tail.end.time)
            let times = queries + [edge.nextDown, edge, edge.nextUp, end.nextDown, end, end.nextUp, end + 1]
            assertQueryParity(playback, names: ["tail"], times: times, label: "tail-\(sampled)")
            let actualY = try XCTUnwrap(playback.positionAt(ballName: "tail", time: end + 1)).y
            XCTAssertNotEqual(actualY.bitPattern, centerY.bitPattern, "Spatial/tail world Y must not be flattened to the ball-center plane")
        }
    }

    func testActualPredictionPolylinesMatchFrozenSampling() throws {
        let free = try actualFreePrediction()
        try comparePrediction(free, freeAim: true, label: "actual-simulateFree-multi")
        let freePlayback = TrajectoryPlayback(recorder: try XCTUnwrap(free.recorder), surfaceY: centerY, preparePocketTails: false)
        for duration: Float in [0, 1e-4, Float(1e-4).nextUp, 0.2] {
            assertPath(candidatePolyline(freePlayback, ballName: ShotInput.cueBallName, duration: duration),
                       frozenPolyline(freePlayback, ballName: ShotInput.cueBallName, duration: duration), label: "short-duration-\(duration.bitPattern)")
        }
        let input = directInput()
        let direct = ShotPredictor.predict(input)
        try validatePrediction(direct, label: "actual-predict")
        try comparePrediction(direct, freeAim: false, label: "actual-predict")
        let materialized = ShotPredictor.materializeDirectPolylines(direct, surfaceY: clothY)
        try comparePrediction(materialized, freeAim: false, label: "actual-materializeDirectPolylines")
        XCTAssertTrue(materialized.recorder === direct.recorder, "Second consumer must reuse the completed recorder")
        XCTAssertEqual(materialized.duration.bitPattern, direct.duration.bitPattern)
        XCTAssertEqual(materialized.termination, direct.termination)
        XCTAssertEqual(materialized.pocketedBalls, direct.pocketedBalls)
        XCTAssertEqual(materialized.finalPositions.mapValues { bits($0) }, direct.finalPositions.mapValues { bits($0) })
    }

    func testPositionOnlyPolylinePairedTiming() throws {
        let prediction = try actualFreePrediction()
        let actualRecorder = try XCTUnwrap(prediction.recorder)
        let actual = TrajectoryPlayback(recorder: actualRecorder, surfaceY: centerY, preparePocketTails: false)
        let stationaryRecorder = TrajectoryRecorder()
        stationaryRecorder.recordFrame(ballName: "still", frame: frame(0, marker: 0.3, state: .stationary))
        stationaryRecorder.recordFrame(ballName: "still", frame: frame(2, marker: 0.3, state: .stationary))
        let stationary = TrajectoryPlayback(recorder: stationaryRecorder, surfaceY: centerY, preparePocketTails: false)
        let tailRecorder = TrajectoryRecorder()
        let tail = try installTail(on: tailRecorder, sampled: true)
        let tailPlayback = TrajectoryPlayback(recorder: tailRecorder, surfaceY: centerY, preparePocketTails: false)
        let fixtures: [(String, TrajectoryPlayback, [String], Float)] = [
            ("actual-free-moving-cue", actual, [ShotInput.cueBallName], prediction.duration),
            ("actual-free-multi-all-recorded-balls", actual, actualRecorder.framesByBallName.keys.sorted(), prediction.duration),
            ("synthetic-stationary-control-not-current-free-extra-path-work", stationary, ["still"], 2),
            ("synthetic-sampled-collection-tail", tailPlayback, ["tail"], Float(tail.end.time) + 1)
        ]
        var reports: [[String: Any]] = []
        for (label, playback, names, duration) in fixtures {
            XCTAssertTrue(duration.isFinite && duration > 0)
            let expected = names.map { frozenPolyline(playback, ballName: $0, duration: duration) }
            let candidate = names.map { candidatePolyline(playback, ballName: $0, duration: duration) }
            assertPathGroups(candidate, expected, label: label)
            let scheduledCalls = queryTimes(duration: duration).count * names.count
            func run(candidate: Bool) -> (Double, [[SCNVector3]]) {
                let start = DispatchTime.now().uptimeNanoseconds
                let paths = candidate
                    ? names.map { candidatePolyline(playback, ballName: $0, duration: duration) }
                    : names.map { frozenPolyline(playback, ballName: $0, duration: duration) }
                let end = DispatchTime.now().uptimeNanoseconds
                return (Double(end - start) / 1_000_000, paths)
            }
            // Both arms consume only positions. No old-only noinline or state-field sink.
            for _ in 0..<2 { _ = run(candidate: false); _ = run(candidate: true) }
            var pairs: [[String: Any]] = []
            var referenceMs: [Double] = [], candidateMs: [Double] = []
            for pair in 0..<30 {
                let old: (Double, [[SCNVector3]])
                let new: (Double, [[SCNVector3]])
                if pair.isMultiple(of: 2) { old = run(candidate: false); new = run(candidate: true) }
                else { new = run(candidate: true); old = run(candidate: false) }
                assertPathGroups(old.1, expected, label: "\(label)/old/\(pair)")
                assertPathGroups(new.1, expected, label: "\(label)/new/\(pair)")
                let oldChecksum = checksum(old.1), newChecksum = checksum(new.1)
                XCTAssertEqual(oldChecksum, newChecksum)
                referenceMs.append(old.0); candidateMs.append(new.0)
                pairs.append(["pair": pair, "order": pair.isMultiple(of: 2) ? "AB" : "BA",
                    "referenceMilliseconds": old.0, "candidateMilliseconds": new.0,
                    "referenceChecksum": String(oldChecksum), "candidateChecksum": String(newChecksum),
                    "scheduledQueryCallsPerArm": scheduledCalls,
                    "returnedPoints": new.1.reduce(0) { $0 + $1.count }])
            }
            let row: [String: Any] = ["fixture": label, "duration": duration, "ballNames": names,
                "pairs": pairs, "referenceP50Ms": percentile(referenceMs, 0.5),
                "referenceP95Ms": percentile(referenceMs, 0.95), "candidateP50Ms": percentile(candidateMs, 0.5),
                "candidateP95Ms": percentile(candidateMs, 0.95), "extraWarmupPairsAfterParity": 2,
                "scheduledNewAPICallsPerArm": scheduledCalls, "scheduledReferenceStateAPICallsPerArm": scheduledCalls,
                "machineInstructionOrAllocationReductionMeasured": false]
            reports.append(row)
            print("Wave7 \(label) referenceP50Ms=\(percentile(referenceMs, 0.5)) candidateP50Ms=\(percentile(candidateMs, 0.5)) pairs=30")
        }
        let evidence: [String: Any] = ["scope": "paired position-query plus original 120Hz sampling, array allocation and simplify; physics/setup/assertions/checksum excluded",
            "boundary": "XCTest may call across a module boundary; production WMO may already remove unused old state fields. Local query timing is not whole-solver, FPS or thermal evidence.",
            "workAccounting": "Query counts are derived from the preserved time loop, not a runtime instruction counter. API calls are equal. Candidate source omits unused PlaybackBallState/moveDirection/isBallPocketed work; optimized instruction elimination and heap allocations are not measured.",
            "frozenStateAtSHA256": "6fa1285bb76c84d16acf8a89d914cc26a9d91ce3b3618b598c964fa87cc868f0",
            "frozenPolylineSHA256": "35a1f4a845e39588fa430c0e020a4d1f575b05ac2aac91da6cf43c847a08cb49",
            "fixtures": reports]
        let data = try JSONSerialization.data(withJSONObject: evidence, options: [.prettyPrinted, .sortedKeys])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = "wave7-position-query-paired-timing.json"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    private func frame(_ time: Float, marker: Float, state: BallMotionState) -> BallFrame {
        let moving = state == .sliding || state == .rolling
        let spin = state == .spinning || moving
        return BallFrame(time: time, position: SCNVector3(marker, centerY, -0.15),
            velocity: moving ? SCNVector3(0.7, 0, -0.1) : SCNVector3Zero,
            angularVelocity: spin ? SCNVector4(2, -3, -9, 0) : SCNVector4(0, 0, 0, 0), state: state)
    }

    private func interval(_ start: Double, _ end: Double, marker: Double) -> LocalPocketSimulation.Interval {
        let initial = LocalPocketSimulation.State(time: start, position: .init(marker, 1.2, 0.1), velocity: .init(0.2, -0.1, 0.3), omega: .init(1, 2, 3))
        return .init(start: initial, duration: end - start, acceleration: .init(0.1, -0.2, 0), angularAcceleration: .init(0, -0.1, 0),
            end: .init(time: end, position: .init(marker + 0.25, 1.1, 0.3), velocity: .zero, omega: .zero))
    }

    private func installTail(on recorder: TrajectoryRecorder, sampled: Bool) throws -> PocketCollectionTail {
        let start = LocalPocketSimulation.State(time: 1, position: .init(0.3, 0.81, 0.2), velocity: .init(0.2, -0.4, 0), omega: .init(1, 2, 3))
        let tail: PocketCollectionTail
        if sampled {
            tail = try PocketCollectionTail(samples: [start,
                .init(time: 1.25, position: .init(0.32, 0.55, 0.2), velocity: .init(0.1, -0.2, 0), omega: .init(0.5, 1, 2)),
                .init(time: 1.5, position: .init(0.34, 0.3, 0.2), velocity: .zero, omega: .zero)], gravity: 9.81)
        } else { tail = try PocketCollectionTail(start: start, restingCenterY: 0.3, gravity: 9.81) }
        try recorder.recordConfirmedCapture(.init(ballName: "tail", pocketID: "test-pocket", geometryVersion: "query-contract", state: start))
        try recorder.recordCollectionTail(ballName: "tail", tail: tail)
        return tail
    }

    private func actualFreePrediction() throws -> ShotPrediction {
        let prediction = ShotPredictor.simulateFree(cueBall: SCNVector3(-0.7, centerY, 0), aimDir: SCNVector3(1, 0, 0),
            velocity: 1.5, spinX: 0, spinY: -0.1, surfaceY: clothY,
            balls: [ObstacleBall(name: "_1", position: SCNVector3(-0.1, centerY, 0)),
                    ObstacleBall(name: "_2", position: SCNVector3(0.45, centerY, 0.28)),
                    ObstacleBall(name: "_3", position: SCNVector3(0.65, centerY, -0.3))])
        try validatePrediction(prediction, label: "actual-free")
        XCTAssertGreaterThan(try XCTUnwrap(prediction.recorder).framesByBallName.count, 1)
        return prediction
    }

    private func directInput() -> ShotInput {
        let target = SCNVector3(0.55, centerY, -0.25)
        let pocket = AngleSceneCalculator.pocketPositions(surfaceY: clothY)[1]
        let direction = SCNVector3(pocket.x - target.x, 0, pocket.z - target.z).normalized()
        let cue = target - direction * 0.55
        XCTAssertGreaterThan((target - cue).length(), 2 * BallPhysics.radius)
        XCTAssertLessThan(abs(cue.x), 1.270 - BallPhysics.radius)
        XCTAssertLessThan(abs(cue.z), 0.635 - BallPhysics.radius)
        return ShotInput(cueBall: cue, targetBall: target, pocketIndex: 1, velocity: 1.5,
                         spinX: 0, spinY: 0, surfaceY: clothY)
    }

    private enum FixtureFailure: Error { case incompletePrediction }

    private func validatePrediction(_ prediction: ShotPrediction, label: String) throws {
        XCTAssertTrue(prediction.feasible, label)
        XCTAssertTrue(prediction.hasFinalTableState, "\(label): invalid/incomplete fixture must not enter a parity or timing claim")
        XCTAssertTrue(prediction.duration.isFinite && prediction.duration > 0, label)
        _ = try XCTUnwrap(prediction.recorder)
        XCTAssertFalse(prediction.cuePath.isEmpty, label)
        guard prediction.feasible, prediction.hasFinalTableState,
              prediction.duration.isFinite, prediction.duration > 0, !prediction.cuePath.isEmpty else {
            throw FixtureFailure.incompletePrediction
        }
    }

    private func comparePrediction(_ prediction: ShotPrediction, freeAim: Bool, label: String) throws {
        let recorder = try XCTUnwrap(prediction.recorder)
        let playback = TrajectoryPlayback(recorder: recorder, surfaceY: centerY, preparePocketTails: false)
        let times = queryTimes(duration: prediction.duration)
        assertQueryParity(playback, names: recorder.framesByBallName.keys.sorted(), times: times, label: "\(label)/raw")
        assertPath(prediction.cuePath, frozenPolyline(playback, ballName: ShotInput.cueBallName, duration: prediction.duration), label: "\(label)/cue")
        if freeAim { XCTAssertTrue(prediction.objectPath.isEmpty) }
        else { assertPath(prediction.objectPath, frozenPolyline(playback, ballName: ShotInput.targetBallName, duration: prediction.duration), label: "\(label)/object") }
        var expectedExtras: [String: [SCNVector3]] = [:]
        for (name, frames) in recorder.framesByBallName where name != ShotInput.cueBallName {
            if !freeAim && name == ShotInput.targetBallName { continue }
            // The existing Wave 3 short-circuit is unchanged; do not count it as Wave 7 work.
            if freeAim && ShotPredictor.hasConstantStationaryPlanarPath(frames, ballName: name, recorder: recorder) { continue }
            let path = frozenPolyline(playback, ballName: name, duration: prediction.duration)
            if frozenPathLengthXZ(path) > 0.02 { expectedExtras[name] = path }
        }
        XCTAssertEqual(Set(prediction.extraBallPaths.keys), Set(expectedExtras.keys), label)
        for (name, path) in expectedExtras { assertPath(try XCTUnwrap(prediction.extraBallPaths[name]), path, label: "\(label)/\(name)") }
    }

    private func assertQueryParity(_ playback: TrajectoryPlayback, names: [String], times: [Float], label: String) {
        for name in names {
            for time in times {
                let old = playback.stateAt(ballName: name, time: time)?.position
                let new = playback.positionAt(ballName: name, time: time)
                XCTAssertEqual(new.map(bits), old.map(bits), "\(label)/\(name)/timeBits=\(time.bitPattern)")
            }
        }
    }

    private func queryTimes(duration: Float) -> [Float] {
        guard duration > 1e-4 else { return [0] }
        let dt: Float = 1.0 / 120.0
        var times: [Float] = [], t: Float = 0
        while t <= duration + 1e-4 { times.append(min(t, duration)); t += dt }
        return times
    }

    private func bits(_ position: SCNVector3) -> [UInt32] { [position.x.bitPattern, position.y.bitPattern, position.z.bitPattern] }
    private func assertPath(_ actual: [SCNVector3], _ expected: [SCNVector3], label: String) {
        XCTAssertEqual(actual.count, expected.count, label)
        for (index, pair) in zip(actual, expected).enumerated() { XCTAssertEqual(bits(pair.0), bits(pair.1), "\(label)/\(index)") }
    }
    private func assertPathGroups(_ actual: [[SCNVector3]], _ expected: [[SCNVector3]], label: String) {
        XCTAssertEqual(actual.count, expected.count, label)
        for (index, pair) in zip(actual, expected).enumerated() { assertPath(pair.0, pair.1, label: "\(label)/path\(index)") }
    }
    private func checksum(_ paths: [[SCNVector3]]) -> UInt64 {
        var result: UInt64 = 1469598103934665603
        for path in paths {
            result = (result ^ UInt64(path.count)) &* 1099511628211
            for position in path { for value in bits(position) { result = (result ^ UInt64(value)) &* 1099511628211 } }
        }
        return result
    }
    private func percentile(_ values: [Double], _ fraction: Double) -> Double {
        let sorted = values.sorted()
        return sorted[max(0, min(sorted.count - 1, Int(ceil(Double(sorted.count) * fraction)) - 1))]
    }

    // Frozen from ShotPredictor SHA d04144222d0bb0b223390e38d40b797e87f0740ce91ee2905afce5ce076371d8.
    private func frozenPolyline(_ playback: TrajectoryPlayback, ballName: String, duration: Float) -> [SCNVector3] {
        guard duration > 1e-4 else {
            if let s = playback.stateAt(ballName: ballName, time: 0) { return [s.position] }
            return []
        }
        let dt: Float = 1.0 / 120.0
        var raw: [SCNVector3] = []
        var t: Float = 0
        while t <= duration + 1e-4 {
            if let s = playback.stateAt(ballName: ballName, time: min(t, duration)) {
                raw.append(s.position)
            }
            t += dt
        }
        return frozenSimplify(raw)
    }

    private func candidatePolyline(_ playback: TrajectoryPlayback, ballName: String, duration: Float) -> [SCNVector3] {
        guard duration > 1e-4 else {
            if let position = playback.positionAt(ballName: ballName, time: 0) { return [position] }
            return []
        }
        let dt: Float = 1.0 / 120.0
        var raw: [SCNVector3] = []
        var t: Float = 0
        while t <= duration + 1e-4 {
            if let position = playback.positionAt(ballName: ballName, time: min(t, duration)) {
                raw.append(position)
            }
            t += dt
        }
        return frozenSimplify(raw)
    }

    private func frozenSimplify(_ pts: [SCNVector3]) -> [SCNVector3] {
        guard pts.count > 2 else { return pts }
        var out: [SCNVector3] = [pts[0]]
        var anchor = pts[0]
        let turnThreshold: Float = 0.045   // rad ≈ 2.6°
        let maxSegment: Float = 0.12       // m
        for i in 1..<(pts.count - 1) {
            let a = SCNVector3(pts[i].x - anchor.x, 0, pts[i].z - anchor.z)
            let b = SCNVector3(pts[i + 1].x - pts[i].x, 0, pts[i + 1].z - pts[i].z)
            let la = sqrtf(a.x * a.x + a.z * a.z)
            let lb = sqrtf(b.x * b.x + b.z * b.z)
            guard la > 1e-5, lb > 1e-5 else { continue }
            let dot = max(-1, min(1, (a.x * b.x + a.z * b.z) / (la * lb)))
            let turn = acosf(dot)
            if turn > turnThreshold || la > maxSegment {
                out.append(pts[i])
                anchor = pts[i]
            }
        }
        out.append(pts[pts.count - 1])
        return out
    }

    private func frozenPathLengthXZ(_ pts: [SCNVector3]) -> Float {
        guard pts.count >= 2 else { return 0 }
        var total: Float = 0
        for i in 0..<(pts.count - 1) {
            let dx = pts[i + 1].x - pts[i].x, dz = pts[i + 1].z - pts[i].z
            total += sqrtf(dx * dx + dz * dz)
        }
        return total
    }

}

// Wave14: exact roots against the complete pre-change solver; no App timing here.
final class QuarticCubicDeferralTests: XCTestCase {
    func testProductionRootsMatchCompleteFrozenOracle() throws {
        let input=Wave14RootInputs(schema:1,speeds:[0.035,0.12,0.75,2.0],
            headings:[[1,0],[0,1],[0.6,0.8],[-0.8,0.6]],
            positions:[[-0.7,0.15],[0.1,-0.59],[0.9,0.4]],probeSeed:1514)
        let corpus=Wave14RootCorpus.make(input)
        XCTAssertEqual(corpus.count,638)
        var rows: [[String:Any]]=[]
        var branchCounts: [String:Int]=[:]
        for p in corpus {
            let expected=Wave14FrozenQuarticSolver.solveQuartic(a:p.a,b:p.b,c:p.c,d:p.d,e:p.e)
            let actual=QuarticSolver.solveQuartic(a:p.a,b:p.b,c:p.c,d:p.d,e:p.e)
            XCTAssertEqual(expected.map(\.bitPattern),actual.map(\.bitPattern),p.id)
            branchCounts[p.branch,default:0] += 1
            rows.append(["id":p.id,"origin":p.origin,
                "coefficientBits":p.coefficients.map { String($0.bitPattern,radix:16) },
                "qBits":p.qBits.map { $0 as Any } ?? NSNull(),"branch":p.branch,
                "oldRootBits":expected.map { String($0.bitPattern,radix:16) },
                "productionRootBits":actual.map { String($0.bitPattern,radix:16) }])
        }
        XCTAssertGreaterThan(branchCounts["hit",default:0],0)
        XCTAssertGreaterThan(branchCounts["miss",default:0],0)
        XCTAssertGreaterThan(branchCounts["degenerate",default:0],0)
        let document: [String:Any]=[
            "schema":1,"caseCount":corpus.count,"cases":rows,"branchCounts":branchCounts,
            "oracleSHA256":"a957699de3bda954b2f2a695dbcd73e85e5e208f5d0cea15a8b15f2428c426b5",
            "scope":"Current production solver versus complete frozen old implementation. Generated algebra and physical-expression inputs; not actual query frequencies. No timing."]
        let attachment=XCTAttachment(data:try JSONSerialization.data(withJSONObject:document,options:[.sortedKeys]),
            uniformTypeIdentifier:"public.json")
        attachment.name="wave14-quartic-root-bit-equivalence"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

import Foundation

private struct Wave14RootInputs: Decodable {
    let schema: Int
    let speeds: [Float]
    let headings: [[Float]]
    let positions: [[Float]]
    let probeSeed: Int
}

private struct Wave14RootPolynomial {
    let id: String
    let origin: String
    let a: Double, b: Double, c: Double, d: Double, e: Double
    var coefficients: [Double] { [a,b,c,d,e] }
    var branch: String {
        if abs(a) < 1e-12 { return "degenerate" }
        let invA=1.0/a, bNorm=b*invA, cNorm=c*invA, dNorm=d*invA
        let q=bNorm*bNorm*bNorm/8.0-bNorm*cNorm/2.0+dNorm
        return abs(q)<1e-10 ? "hit" : "miss"
    }
    var qBits: String? {
        guard !(abs(a)<1e-12) else { return nil }
        let invA=1.0/a, bNorm=b*invA, cNorm=c*invA, dNorm=d*invA
        return String((bNorm*bNorm*bNorm/8.0-bNorm*cNorm/2.0+dNorm).bitPattern,radix:16)
    }
}

private enum Wave14RootCorpus {
    // Current Pocket.entryTime expression, including Float intermediate rounding.
    static func pocket(id: String, position: SIMD3<Float>, center: SIMD3<Float>,
                       radius: Float, velocity: SIMD3<Float>, acceleration: SIMD3<Float>) -> Wave14RootPolynomial {
        let dx=position.x-center.x, dz=position.z-center.z
        let vx=velocity.x, vz=velocity.z
        let ax=acceleration.x*0.5, az=acceleration.z*0.5
        return Wave14RootPolynomial(id:id,origin:"generated-pocket-float-expression",
            a:Double(ax*ax+az*az),b:2*Double(vx*ax+vz*az),
            c:Double(vx*vx+vz*vz)+2*Double(dx*ax+dz*az),
            d:2*Double(dx*vx+dz*vz),e:Double(dx*dx+dz*dz)-Double(radius*radius))
    }

    // Current CollisionDetector SCNVector3 conversion, followed by its Double overload.
    static func pair(id: String, p1: SIMD3<Float>, p2: SIMD3<Float>, v1: SIMD3<Float>,
                     v2: SIMD3<Float>, a1: SIMD3<Float>, a2: SIMD3<Float>, radius: Double) -> Wave14RootPolynomial {
        func convert(_ x: SIMD3<Float>) -> SIMD3<Double> { SIMD3(Double(x.x),Double(x.y),Double(x.z)) }
        let dp=convert(p1)-convert(p2),dv=convert(v1)-convert(v2),da=convert(a1)-convert(a2)
        func dot(_ a: SIMD3<Double>,_ b: SIMD3<Double>) -> Double { a.x*b.x+a.y*b.y+a.z*b.z }
        let daDotDa=dot(da,da),daDotDv=dot(da,dv),dvDotDv=dot(dv,dv)
        let daDotDp=dot(da,dp),dvDotDp=dot(dv,dp),dpDotDp=dot(dp,dp)
        return Wave14RootPolynomial(id:id,origin:"generated-ball-pair-double-expression",
            a:daDotDa/4.0,b:daDotDv,c:dvDotDv+daDotDp,d:2.0*dvDotDp,e:dpDotDp-4.0*radius*radius)
    }

    static func make(_ input: Wave14RootInputs) -> [Wave14RootPolynomial] {
        var result: [Wave14RootPolynomial]=[]
        func add(_ id: String,_ c: [Double],_ origin: String="algebra") {
            result.append(Wave14RootPolynomial(id:id,origin:origin,a:c[0],b:c[1],c:c[2],d:c[3],e:c[4]))
        }
        let threshold=Double(1e-10)
        let qs: [Double]=[0,-0.0,threshold.nextDown,threshold,threshold.nextUp,
            -threshold.nextDown,-threshold,-threshold.nextUp,1e-7,-0.25,0.5]
        for a in [0.01,1.0,100.0] {
            for c in [-5.0,-2.0,2.0] {
                for q in qs {
                    add("q-\(result.count)",[a,0,c*a,q*a,a])
                }
            }
        }
        for e in [Double(1).nextDown,1.0,Double(1).nextUp,0,Double.leastNonzeroMagnitude] {
            add("repeated-\(result.count)",[1,0,-2,0,e])
            add("near-repeated-\(result.count)",[1,0,-2,threshold.nextUp,e])
        }
        let degreeRows: [[Double]]=[[1,-3,2,-0.1],[0,1,-3,2],[0,0,2,-1],[0,0,0,1]]
        for a in [0,1e-13,-1e-13,Double(1e-12).nextDown,1e-12,Double(1e-12).nextUp] {
            for row in degreeRows {
                add("degree-\(result.count)",[a]+row)
            }
        }
        let special: [Double]=[.nan,.infinity,-.infinity,.greatestFiniteMagnitude,-.greatestFiniteMagnitude]
        for index in 0..<5 {
            for value in special {
                var c: [Double]=[1,0,-5,0,4]
                c[index]=value
                add("nonfinite-\(result.count)",c,"exceptional-algebra")
            }
        }
        // Generated legal-scale inputs. These are not captured App states or a frequency sample.
        for (pi,xy) in input.positions.enumerated() {
            let p=SIMD3<Float>(xy[0],0.828575,xy[1])
            for (hi,heading) in input.headings.enumerated() {
                for (si,speed) in input.speeds.enumerated() {
                    let v=SIMD3<Float>(heading[0]*speed,0,heading[1]*speed)
                    for friction: Float in [0.01,0.2] {
                        let decel=friction*Float(9.81)
                        let a=SIMD3<Float>(-heading[0]*decel,0,-heading[1]*decel)
                        let label="\(pi)-\(hi)-\(si)-\(friction)"
                        for (ci,center) in [SIMD3<Float>(-1.312,0.8,-0.677),SIMD3<Float>(0,0.8,-0.67596474),SIMD3<Float>(1.312,0.8,0.677)].enumerated() {
                            result.append(pocket(id:"pocket-\(label)-\(ci)",position:p,center:center,
                                radius:ci==1 ? 0.043:0.042,velocity:v,acceleration:a))
                        }
                        result.append(pair(id:"pair-rest-\(label)",p1:p,p2:SIMD3<Float>(0.2,0.828575,0.13),
                            v1:v,v2:.zero,a1:a,a2:.zero,radius:Double(Float(0.028575))))
                        result.append(pair(id:"pair-moving-\(label)",p1:p,p2:SIMD3<Float>(0.2,0.828575,0.13),
                            v1:v,v2:SIMD3<Float>(0.15,0,-0.21),a1:a,a2:SIMD3<Float>(-0.06,0,0.08),
                            radius:Double(Float(0.028575))))
                    }
                }
            }
        }
        return result
    }
}

// Complete frozen pre-change source; only the struct name and access modifier differ.
//
//  QuarticSolver.swift
//  BilliardTrainer
//
//  Solver for quartic equations: ax^4 + bx^3 + cx^2 + dx + e = 0
//  Used for Continuous Collision Detection (CCD)
//

import Foundation

/// Solver for quartic equations
private struct Wave14FrozenQuarticSolver {

    /// Solve quartic equation: ax^4 + bx^3 + cx^2 + dx + e = 0
    /// - Parameters:
    ///   - a: Coefficient of x^4
    ///   - b: Coefficient of x^3
    ///   - c: Coefficient of x^2
    ///   - d: Coefficient of x^1
    ///   - e: Constant term
    /// - Returns: Array of real roots sorted in ascending order
    static func solveQuartic(a: Double, b: Double, c: Double, d: Double, e: Double) -> [Double] {
        // Handle degenerate cases
        if abs(a) < 1e-12 {
            // Cubic: bx^3 + cx^2 + dx + e = 0
            if abs(b) < 1e-12 {
                // Quadratic: cx^2 + dx + e = 0
                if abs(c) < 1e-12 {
                    // Linear: dx + e = 0
                    if abs(d) < 1e-12 {
                        return []
                    }
                    return [-e / d]
                }
                return solveQuadratic(a: c, b: d, c: e)
            }
            return solveCubic(a: b, b: c, c: d, d: e)
        }

        // Normalize to monic form: x^4 + (b/a)x^3 + (c/a)x^2 + (d/a)x + (e/a) = 0
        let invA = 1.0 / a
        let bNorm = b * invA
        let cNorm = c * invA
        let dNorm = d * invA
        let eNorm = e * invA

        // Use Ferrari's method: convert to depressed quartic
        // Substitute x = y - b/4 to eliminate cubic term
        let p = cNorm - 3.0 * bNorm * bNorm / 8.0
        let q = bNorm * bNorm * bNorm / 8.0 - bNorm * cNorm / 2.0 + dNorm
        let r = -3.0 * bNorm * bNorm * bNorm * bNorm / 256.0 + bNorm * bNorm * cNorm / 16.0 - bNorm * dNorm / 4.0 + eNorm

        // Depressed quartic: y^4 + py^2 + qy + r = 0
        // Find resolvent cubic: u^3 + 2pu^2 + (p^2 - 4r)u - q^2 = 0
        let cubicA = 1.0
        let cubicB = 2.0 * p
        let cubicC = p * p - 4.0 * r
        let cubicD = -q * q

        let cubicRoots = solveCubic(a: cubicA, b: cubicB, c: cubicC, d: cubicD)

        // Handle biquadratic case (q ≈ 0): y^4 + py^2 + r = 0
        // 注意（ADR-P10-09 根因修复）：|q|<1e-10 常来自 b³/8 − bc/2 + d 的**浮点大项抵消**
        // （各项 ~1e4 时绝对误差可达 1e-11），此时真实 q 未必为 0，且 y² 二次判别式
        // p²−4r 也可能因同源误差略负——直接返回空会漏掉真实存在的根对
        // （CCD 实测：球贴库反弹后逼近 jaw 弧的方程即此配置，漏根 ⇒ 球穿进橡皮）。
        // 处理：判别式略负时用双重根 y² = −p/2 兜底；并加 x0=0 种子（逼近几何下
        // f(0)>0 且 f'(0)<0，Newton 从 0 收敛到最小正根）。refineRoot 的相对残差
        // 检查保证只留真实根。
        if abs(q) < 1e-10 {
            var quadRoots = solveQuadratic(a: 1.0, b: p, c: r)
            if quadRoots.isEmpty, p < 0 {
                quadRoots = [-p / 2.0]
            }
            var seeds: [Double] = []
            for y2 in quadRoots {
                if y2 >= -1e-10 {
                    let y2Clamped = max(0, y2)
                    seeds.append(sqrt(y2Clamped))
                    if y2Clamped > 1e-14 {
                        seeds.append(-sqrt(y2Clamped))
                    }
                }
            }
            let offset = bNorm / 4.0
            var candidates = seeds.map { $0 - offset }
            candidates.append(0)
            let roots = candidates.compactMap { refineRoot(a: a, b: b, c: c, d: d, e: e, x0: $0) }
            return removeDuplicates(roots.sorted(), tolerance: 1e-8)
        }

        // Find a real positive root u of the resolvent cubic (u = alpha^2).
        // We need alpha = sqrt(u) to be large enough that beta and gamma (which contain
        // q / (2*alpha)) are numerically stable. Choosing the SMALLEST positive u can
        // make alpha ≈ 0 and cause catastrophic cancellation when q ≠ 0.
        // Strategy: prefer the largest positive root so alpha is well-separated from 0.
        let positiveRoots = cubicRoots.filter { $0 > 1e-14 }
        // Pick the root that maximises alpha while keeping beta and gamma real.
        // Try each candidate from largest to smallest and use the first that yields
        // finite beta and gamma.
        var chosenU: Double? = nil
        for candidate in positiveRoots.reversed() {   // reversed() gives largest first
            let alphaCand = sqrt(candidate)
            guard alphaCand > 1e-10 else { continue }
            let betaCand  = (p + candidate) / 2.0 - q / (2.0 * alphaCand)
            let gammaCand = (p + candidate) / 2.0 + q / (2.0 * alphaCand)
            if betaCand.isFinite && gammaCand.isFinite {
                chosenU = candidate
                break
            }
        }
        guard let u = chosenU else {
            // 近双二次塌缩兜底（ADR-P10-09 根因修复）：q ≠ 0 但极小（未进上面的 |q|<1e-10 分支）时，
            // 预解三次的唯一实根 u ≈ q²/(p²-4r) 可小于 1e-14 被过滤，Ferrari 无法分解——
            // 但真实实根存在（np.roots 对拍确证：慢速球贴近弧面的 CCD 方程即此配置，漏根 ⇒
            // 弧碰撞漏检 ⇒ 球穿弧出台）。此时按双二次近似 y⁴+py²+r=0 取初值，
            // Newton 精修（refineRoot）收敛到真实根。
            let quadRoots = solveQuadratic(a: 1.0, b: p, c: r)
            var approx: [Double] = []
            for y2 in quadRoots where y2 >= -1e-10 {
                let y = sqrt(max(0, y2))
                approx.append(y)
                if y > 1e-14 { approx.append(-y) }
            }
            let offset = bNorm / 4.0
            let polished = approx.compactMap {
                refineRoot(a: a, b: b, c: c, d: d, e: e, x0: $0 - offset)
            }
            return removeDuplicates(polished.sorted(), tolerance: 1e-8)
        }

        // Factor depressed quartic: (y^2 + alpha*y + beta)(y^2 - alpha*y + gamma) = 0
        let alpha = sqrt(u)
        let beta  = (p + u) / 2.0 - q / (2.0 * alpha)
        let gamma = (p + u) / 2.0 + q / (2.0 * alpha)

        var roots: [Double] = []

        // First quadratic: y^2 + alpha*y + beta = 0
        let disc1 = alpha * alpha - 4.0 * beta
        if disc1 >= -1e-10 {
            let sqrtDisc1 = sqrt(max(0, disc1))
            roots.append((-alpha + sqrtDisc1) / 2.0)
            roots.append((-alpha - sqrtDisc1) / 2.0)
        }

        // Second quadratic: y^2 - alpha*y + gamma = 0
        let disc2 = alpha * alpha - 4.0 * gamma
        if disc2 >= -1e-10 {
            let sqrtDisc2 = sqrt(max(0, disc2))
            roots.append((alpha + sqrtDisc2) / 2.0)
            roots.append((alpha - sqrtDisc2) / 2.0)
        }

        // Convert back from y to x: x = y - b/(4a)
        let offset = bNorm / 4.0
        roots = roots.map { $0 - offset }

        // Polish roots with Newton-Raphson and filter non-real artifacts
        roots = roots.compactMap { refineRoot(a: a, b: b, c: c, d: d, e: e, x0: $0) }

        return removeDuplicates(roots.sorted(), tolerance: 1e-8)
    }

    /// Isolate real roots on a finite physical time window. Derivative roots split
    /// the normalized interval into monotone pieces, including repeated roots.
    /// This entry point is used by arc CCD; ball-pair Ferrari behavior is unchanged.
    static func boundedRealRoots(coefficients: [Double], maxTime: Double) -> [Double] {
        guard maxTime.isFinite, maxTime > 0, coefficients.allSatisfy({ $0.isFinite }) else { return [] }
        var power = 1.0
        let scaled = coefficients.reversed().map { c -> Double in
            defer { power *= maxTime }
            return c * power
        }.reversed()
        func isolate(_ input: [Double]) -> [Double] {
            var c = input
            while c.count > 1 && c[0] == 0 { c.removeFirst() }
            guard c.count > 1, let scale = c.map({ abs($0) }).max(), scale > 0 else { return [] }
            c = c.map { $0 / scale }
            let degree = c.count - 1
            if degree == 1 {
                let root = -c[1] / c[0]
                return root >= 0 && root <= 1 ? [root] : []
            }
            func value(_ x: Double) -> Double { c.reduce(0) { $0 * x + $1 } }
            func tolerance(_ x: Double) -> Double {
                32 * Double.ulpOfOne * c.reduce(0) { $0 * abs(x) + abs($1) }
            }
            let derivative = (0..<degree).map { c[$0] * Double(degree - $0) }
            let knots = [0.0] + isolate(derivative).filter { $0 > 0 && $0 < 1 } + [1.0]
            var roots = knots.filter { abs(value($0)) <= tolerance($0) }
            for i in 0..<(knots.count - 1) {
                var lo = knots[i], hi = knots[i + 1], fLo = value(lo)
                let fHi = value(hi)
                guard fLo != 0, fHi != 0, (fLo < 0) != (fHi < 0) else { continue }
                // Retain the bracket even if a Newton seed would cross a turning point.
                for _ in 0..<80 {
                    let mid = lo + (hi - lo) / 2
                    if mid == lo || mid == hi { break }
                    let f = value(mid)
                    if f == 0 { lo = mid; hi = mid; break }
                    if (f < 0) == (fLo < 0) { lo = mid; fLo = f } else { hi = mid }
                }
                roots.append(lo + (hi - lo) / 2)
            }
            return roots.sorted().reduce(into: []) { result, root in
                if result.last.map({ abs(root - $0) <= 8 * Double.ulpOfOne * max(abs(root), abs($0)) }) != true {
                    result.append(root)
                }
            }
        }
        return isolate(Array(scaled)).map { $0 * maxTime }
    }

    // MARK: - Helper Methods (internal use + exposed for degenerate-case callers)

    /// Solve quadratic equation: ax^2 + bx + c = 0
    static func solveQuadraticPublic(a: Double, b: Double, c: Double) -> [Double] {
        return solveQuadratic(a: a, b: b, c: c)
    }

    /// Solve cubic equation: ax^3 + bx^2 + cx + d = 0
    static func solveCubicPublic(a: Double, b: Double, c: Double, d: Double) -> [Double] {
        return solveCubic(a: a, b: b, c: c, d: d)
    }

    /// Solve quadratic equation: ax^2 + bx + c = 0
    private static func solveQuadratic(a: Double, b: Double, c: Double) -> [Double] {
        if abs(a) < 1e-12 {
            // Linear: bx + c = 0
            if abs(b) < 1e-12 {
                return []
            }
            return [-c / b]
        }

        let discriminant = b * b - 4.0 * a * c

        if discriminant < 0 {
            return []
        } else if abs(discriminant) < 1e-12 {
            return [-b / (2.0 * a)]
        } else {
            let sqrtDisc = sqrt(discriminant)
            let root1 = (-b + sqrtDisc) / (2.0 * a)
            let root2 = (-b - sqrtDisc) / (2.0 * a)
            return [root1, root2].sorted()
        }
    }

    /// Solve cubic equation: ax^3 + bx^2 + cx + d = 0
    private static func solveCubic(a: Double, b: Double, c: Double, d: Double) -> [Double] {
        if abs(a) < 1e-12 {
            return solveQuadratic(a: b, b: c, c: d)
        }

        // Normalize to monic form: x^3 + (b/a)x^2 + (c/a)x + (d/a) = 0
        let invA = 1.0 / a
        let bNorm = b * invA
        let cNorm = c * invA
        let dNorm = d * invA

        // Depressed cubic: y^3 + py + q = 0 where y = x + b/3
        let p = cNorm - bNorm * bNorm / 3.0
        let q = 2.0 * bNorm * bNorm * bNorm / 27.0 - bNorm * cNorm / 3.0 + dNorm

        let discriminant = (q / 2.0) * (q / 2.0) + (p / 3.0) * (p / 3.0) * (p / 3.0)

        var roots: [Double] = []

        if discriminant > 0 {
            // One real root
            let sqrtDisc = sqrt(discriminant)
            let u = cbrt(-q / 2.0 + sqrtDisc)
            let v = cbrt(-q / 2.0 - sqrtDisc)
            let root = u + v - bNorm / 3.0
            roots.append(root)
        } else if abs(discriminant) < 1e-12 {
            // Three real roots, two equal
            let u = cbrt(-q / 2.0)
            let root1 = 2.0 * u - bNorm / 3.0
            let root2 = -u - bNorm / 3.0
            roots.append(root1)
            roots.append(root2)
        } else {
            // Three distinct real roots
            let angle = acos(-q / 2.0 * sqrt(-27.0 / (p * p * p))) / 3.0
            let r = 2.0 * sqrt(-p / 3.0)
            let root1 = r * cos(angle) - bNorm / 3.0
            let root2 = r * cos(angle - 2.0 * .pi / 3.0) - bNorm / 3.0
            let root3 = r * cos(angle + 2.0 * .pi / 3.0) - bNorm / 3.0
            roots.append(contentsOf: [root1, root2, root3])
        }

        // Filter and sort
        roots = roots.filter { $0.isFinite && !$0.isNaN }
        return roots.sorted()
    }

    /// Newton-Raphson polishing: refine an approximate root of ax^4+bx^3+cx^2+dx+e
    /// Returns nil if the root diverges or is not actually near a real root.
    private static func refineRoot(a: Double, b: Double, c: Double, d: Double, e: Double, x0: Double, maxIter: Int = 12) -> Double? {
        var x = x0
        var bestX = x0
        var bestResidual = abs(((((a * x + b) * x + c) * x + d) * x + e))

        for _ in 0..<maxIter {
            let f  = ((((a * x + b) * x + c) * x + d) * x + e)
            let df = (((4 * a * x + 3 * b) * x + 2 * c) * x + d)
            if abs(df) < 1e-30 { break }
            let dx = f / df
            x -= dx
            guard x.isFinite && !x.isNaN else { break }
            let res = abs(((((a * x + b) * x + c) * x + d) * x + e))
            if res < bestResidual {
                bestResidual = res
                bestX = x
            }
            if abs(dx) < 1e-14 { break }
        }
        guard bestX.isFinite && !bestX.isNaN else { return nil }

        // Relative residual check: scale by the largest individual term at bestX.
        // For large roots (t >> 1s) the polynomial terms are large, so a fixed
        // absolute tolerance would incorrectly reject valid roots. Using a relative
        // tolerance of 1e-4 (vs the previous 1e-6) keeps large-t roots while still
        // filtering genuine non-roots where residual/scale >> 1e-4.
        let xv = bestX
        let termA = abs(a * xv * xv * xv * xv)
        let termB = abs(b * xv * xv * xv)
        let termC = abs(c * xv * xv)
        let termD = abs(d * xv)
        let termE = abs(e)
        let maxTerm = max(termA.isFinite ? termA : 0,
                         termB.isFinite ? termB : 0,
                         termC.isFinite ? termC : 0,
                         termD.isFinite ? termD : 0,
                         termE)
        let scale = max(1.0, maxTerm.isFinite ? maxTerm : 0)
        if bestResidual / scale > 1e-4 { return nil }
        return bestX
    }

    /// Remove duplicate roots within a tolerance
    private static func removeDuplicates(_ sorted: [Double], tolerance: Double) -> [Double] {
        guard !sorted.isEmpty else { return [] }
        var result = [sorted[0]]
        for i in 1..<sorted.count {
            if abs(sorted[i] - result.last!) > tolerance {
                result.append(sorted[i])
            }
        }
        return result
    }
}

// Wave14: unchanged seq950 daily fixture inputs and full prediction/recorder serializers.
// The original evidence is compared offline without reordering arrays or removing semantic fields.
final class QuarticDailyPredictionWave14Tests: XCTestCase {
    private func emit(_ name: String, _ document: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func input(_ label: String, cue: SCNVector3, target: SCNVector3?, aim: SCNVector3,
                       speed: Double, spinY: Double = 0) -> (String, BoardSnapshot, PlannedShot) {
        func point(_ p: SCNVector3) -> CanvasPoint {
            let n = AngleSceneCalculator.sceneToNormalized(position: p)
            return .init(x: Double(n.x), y: Double(n.y))
        }
        var balls = [PositionPlayBall.cueKey: point(cue)]
        if let target { balls["_1"] = point(target) }
        return (label, .init(onTable: balls), .init(targetKey: "", pocket: "", velocity: speed,
            spinX: 0, spinY: spinY, freeAim: PositionPlayShotSolver.canvasDirection(fromScene: aim)))
    }

    func testExportQuarticCandidateFullDailyPredictionsForSeq950Comparison() throws {
        let surface = BTTablePhysics.surfaceY, y = surface + BallPhysics.radius
        let cases = [
            input("ordinary-collision", cue: .init(-0.7,y,0), target: .init(-0.1,y,0), aim: .init(1,0,0), speed: 1.5, spinY: -0.1),
            input("middle-capture", cue: .init(0,y,0.30), target: nil, aim: .init(0,0,-1), speed: 1.2),
            input("near-middle-no-capture", cue: .init(0.10,y,-0.59), target: nil, aim: .init(1,0,0), speed: 0.35)
        ]
        var rows: [[String: Any]] = []
        for (name, before, shot) in cases {
            let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before: before, shot: shot, surfaceY: surface), name)
            let recorder = try XCTUnwrap(prediction.recorder, name)
            XCTAssertTrue(prediction.hasFinalTableState, "\(name): \(String(describing: prediction.termination))")
            XCTAssertFalse(prediction.cuePath.isEmpty)
            XCTAssertTrue(recorder.localStaticContacts.isEmpty); XCTAssertTrue(recorder.localHandoffs.isEmpty)
            XCTAssertTrue(recorder.localIntervalsByBallName.isEmpty); XCTAssertTrue(recorder.spatialDomainExits.isEmpty)
            if name == "middle-capture" {
                XCTAssertTrue(prediction.cuePocketed); XCTAssertFalse(prediction.pocketedBalls.isEmpty)
                XCTAssertFalse(recorder.pocketEntries.isEmpty); XCTAssertFalse(recorder.collectionTailsByBallName.isEmpty)
                XCTAssertTrue(prediction.events.contains { if case .pocket = $0.kind { return true }; return false })
            } else if name == "near-middle-no-capture" {
                XCTAssertFalse(prediction.cuePocketed); XCTAssertTrue(prediction.pocketedBalls.isEmpty)
                XCTAssertTrue(recorder.pocketEntries.isEmpty)
            } else {
                XCTAssertFalse(recorder.firstBallContacts.isEmpty)
                XCTAssertTrue(prediction.events.contains { if case .ballBall = $0.kind { return true }; return false })
            }
            let predictionValue = w12Prediction(prediction)
            XCTAssertEqual(Set(Mirror(reflecting: prediction).children.compactMap(\.label)), Set(predictionValue.keys),
                "Every stored ShotPrediction field must remain in the established adapter")
            var row: [String: Any] = ["name": name, "before": w12Board(before), "intent": w12Intent(shot),
                "prediction": predictionValue,
                "predictionStoredFields": Mirror(reflecting: prediction).children.compactMap(\.label),
                "recorderStoredFields": Mirror(reflecting: recorder).children.compactMap(\.label)]
            row["derivedPresentation"] = ["firstCueImpact": w12Optional(prediction.firstCueImpact.map {
                ["time": String($0.time.bitPattern), "ball": $0.ball, "center": w12V($0.center),
                 "targetCenter": w12Optional($0.targetCenter.map(w12V))] as [String: Any]
            }), "cueRouteBoundary": w12Optional(prediction.cueRouteBoundary.map(w12V)),
                "solid": prediction.cueRouteSections.solid.map(w12V), "dashed": prediction.cueRouteSections.dashed.map(w12V)]
            rows.append(row)
        }
        try emit("wave14-quartic-full-daily-evidence", ["schema": 1, "cases": rows,
            "geometry": w12Geometry(TableGeometry.chineseEightBallCuePhys(surfaceY: surface)),
            "pocketSemanticFields": ["id","center","radius","isCorner","captureLip"],
            "arrayPolicy": "preserve original order, including pocketedBalls; JSON object keys sorted only",
            "boundary": "candidate result compared against immutable seq950 baseline; no baseline rerun, OS gestures, FPS or thermal claim"])
    }

    private func w12Optional<T>(_ value: T?) -> Any { value.map { $0 as Any } ?? NSNull() }
    private func w12V(_ v: SCNVector3) -> [String] { [String(v.x.bitPattern), String(v.y.bitPattern), String(v.z.bitPattern)] }
    private func w12D(_ v: SIMD3<Double>) -> [String] { [String(v.x.bitPattern), String(v.y.bitPattern), String(v.z.bitPattern)] }
    private func w12Point(_ p: CanvasPoint) -> [String] { [String(p.x.bitPattern), String(p.y.bitPattern)] }
    private func w12Board(_ board: BoardSnapshot) -> [[String: Any]] {
        board.onTable.keys.sorted().map { ["key": $0, "position": w12Point(board.onTable[$0]!)] }
    }
    private func w12Intent(_ p: PlannedShot) -> [String: Any] {
        ["targetKey": p.targetKey, "pocket": p.pocket, "velocity": String(p.velocity.bitPattern),
         "spinX": String(p.spinX.bitPattern), "spinY": String(p.spinY.bitPattern),
         "freeAim": w12Optional(p.freeAim.map(w12Point)), "pocketAim": w12Optional(p.pocketAim.map(w12Point)),
         "selectionContext": w12Optional(p.selectionContext.map { c -> [String: Any] in
            ["prefersPocketAssist": c.prefersPocketAssist, "isManual": c.isManual,
             "requestedTargetKey": w12Optional(c.requestedTargetKey), "requestedPocketIndex": w12Optional(c.requestedPocketIndex),
             "temporaryFreeReason": w12Optional(c.temporaryFreeReason), "selectionSource": w12Optional(c.selectionSource?.rawValue)] })]
    }
    private func w12Ball(_ p: BallState) -> [String: Any] {
        ["name": p.name, "position": w12V(p.position), "velocity": w12V(p.velocity),
         "angularVelocity": w12V(p.angularVelocity), "state": p.state.rawValue]
    }
    private func w12Sound(_ p: ContactSoundEvent) -> [String: Any] {
        ["time": String(p.time.bitPattern), "ball": p.ball, "other": p.other,
         "surface": p.surface.rawValue, "approachSpeed": String(p.approachSpeed.bitPattern)]
    }
    private func w12LocalState(_ p: LocalPocketSimulation.State) -> [String: Any] {
        ["time": String(p.time.bitPattern), "position": w12D(p.position), "velocity": w12D(p.velocity), "omega": w12D(p.omega)]
    }
    private func w12Geometry(_ g: TableGeometry) -> [String: Any] {
        ["linearCushions": g.linearCushions.map { p -> [String: Any] in
            ["soundSurface": p.soundSurface.rawValue, "start": w12V(p.start), "end": w12V(p.end),
             "normal": w12V(p.normal), "restitution": w12Optional(p.restitution.map { String($0.bitPattern) })] },
         "circularCushions": g.circularCushions.map { p -> [String: Any] in
            ["center": w12V(p.center), "radius": String(p.radius.bitPattern), "startAngle": String(p.startAngle.bitPattern),
             "endAngle": String(p.endAngle.bitPattern), "restitution": w12Optional(p.restitution.map { String($0.bitPattern) })] },
         "pockets": g.pockets.map { p -> [String: Any] in
            ["id": p.id, "center": w12V(p.center), "radius": String(p.radius.bitPattern), "isCorner": p.isCorner,
             "captureLip": p.captureLip.map { [String($0.x.bitPattern), String($0.y.bitPattern)] }] }]
    }
    private func w12Recorder(_ r: TrajectoryRecorder) -> [String: Any] {
        // Spatial-only collections must be empty for the appDefault planar branch;
        // their real cardinalities remain exported and are asserted before acceptance.
        var result: [String: Any] = ["duration": String(r.duration.bitPattern), "framesByBallName": r.framesByBallName.mapValues { frames in
            frames.map { f -> [String: Any] in ["time": String(f.time.bitPattern), "position": w12V(f.position),
                "velocity": w12V(f.velocity), "angularVelocity": [String(f.angularVelocity.x.bitPattern),
                    String(f.angularVelocity.y.bitPattern), String(f.angularVelocity.z.bitPattern), String(f.angularVelocity.w.bitPattern)],
                "state": f.state.rawValue] } },
         "firstBallContacts": r.firstBallContacts.mapValues { ["time": String($0.time.bitPattern), "incoming": w12Ball($0.incoming), "other": w12Ball($0.other)] },
         "hasPlanarAnalysisFacts": r.hasPlanarAnalysisFacts, "contactSounds": r.contactSounds.map(w12Sound),
         "pocketContactSounds": r.pocketContactSounds.mapValues { $0.map(w12Sound) },
         "hasContactSoundFacts": r.hasContactSoundFacts, "cueStrikeSpeed": w12Optional(r.cueStrikeSpeed.map { String($0.bitPattern) }),
         "confirmedCaptures": r.confirmedCaptures.map { ["ballName": $0.ballName, "pocketID": $0.pocketID,
             "geometryVersion": $0.geometryVersion, "state": w12LocalState($0.state)] },
         "collectionTailsByBallName": r.collectionTailsByBallName.mapValues { p -> [String: Any] in
             ["start": w12LocalState(p.start), "end": w12LocalState(p.end), "gravity": String(p.gravity.bitPattern),
              "samples": w12Optional(p.samples.map { $0.map(w12LocalState) }), "fadeStart": w12Optional(p.fadeStart.map { String($0.bitPattern) })] },
         "planarTailOccupancy": w12Optional(r.planarTailOccupancy),
         "spatialDomainExits": r.spatialDomainExits.mapValues(w12LocalState),
         "localStaticContactCount": r.localStaticContacts.count, "localHandoffCount": r.localHandoffs.count,
         "localIntervalsCounts": r.localIntervalsByBallName.mapValues { $0.count },
         "pocketEntries": r.pocketEntries.map { p -> [String: Any] in
             ["time": String(p.time.bitPattern), "ball": w12Ball(p.ball), "pocketID": p.pocketID,
              "source": String(describing: p.source), "geometry": w12Geometry(p.geometry)] }]
        let stored = Dictionary(uniqueKeysWithValues: Mirror(reflecting: r).children.compactMap { item in
            item.label.map { ($0, item.value) }
        })
        let indexes = stored["indexedLocalCounts"] as? [String: Int]
        let linear = stored["linearQueryBallNames"] as? Set<String>
        XCTAssertNotNil(indexes); XCTAssertNotNil(linear)
        result["indexedLocalCounts"] = w12Optional(indexes)
        result["linearQueryBallNames"] = w12Optional(linear.map { $0.sorted() })
        XCTAssertEqual(Set(stored.keys), Set(["firstBallContacts", "hasPlanarAnalysisFacts", "contactSounds",
            "pocketContactSounds", "hasContactSoundFacts", "cueStrikeSpeed", "capturesByBall", "collectionTailsByBallName",
            "planarTailOccupancy", "indexedLocalCounts", "spatialDomainExits", "localStaticContacts", "localHandoffs",
            "localIntervalsByBallName", "framesByBallName", "linearQueryBallNames", "duration", "pocketEntries"]),
            "Recorder field additions must be explicitly reviewed, not silently omitted")
        return result
    }
    private func w12Prediction(_ p: ShotPrediction) -> [String: Any] {
        var result: [String: Any] = [
            "termination": w12Optional(p.termination.map { String(describing: $0) }),
            "ordinaryShotCameraPlan": w12Optional(p.ordinaryShotCameraPlan.map { ["reason": $0.reason.rawValue,
                "time": String($0.time.bitPattern), "targets": $0.targets.sorted(), "requiredBallNames": $0.requiredBallNames.sorted()] }),
            "feasible": p.feasible, "infeasibleReason": p.infeasibleReason,
            "cuePath": p.cuePath.map(w12V), "objectPath": p.objectPath.map(w12V),
            "separationAngleDeg": w12Optional(p.separationAngleDeg.map { String($0.bitPattern) }),
            "cutAngleDeg": w12Optional(p.cutAngleDeg.map { String($0.bitPattern) }),
            "pocketAimPoint": w12V(p.pocketAimPoint), "tangentDir": w12Optional(p.tangentDir.map(w12V)),
            "aimDirection": w12V(p.aimDirection), "strikeDirection": w12Optional(p.strikeDirection.map(w12V)),
            "ghost": w12V(p.ghost), "firstContact": w12Optional(p.firstContact.map(w12V)),
            "cuePocketed": p.cuePocketed, "objectPocketed": p.objectPocketed, "simObjectPotted": p.simObjectPotted,
            "cueCushionCount": p.cueCushionCount, "objectCushionCount": p.objectCushionCount,
            "cueCushionsBeforeContact": p.cueCushionsBeforeContact, "recorder": w12Optional(p.recorder.map(w12Recorder)),
            "duration": String(p.duration.bitPattern), "finalPositions": p.finalPositions.mapValues(w12V),
            "cueFinalSpeed": String(p.cueFinalSpeed.bitPattern), "extraBallPaths": p.extraBallPaths.mapValues { $0.map(w12V) },
            "pocketedBalls": p.pocketedBalls,
            "aimOffsetUsed": w12Optional(p.aimOffsetUsed.map { String($0.bitPattern) }),
            "kickContactMade": p.kickContactMade, "bankFrozenRailSeed": p.bankFrozenRailSeed,
            "bankFrozenRailSeedRail": w12Optional(p.bankFrozenRailSeedRail.map { String(describing: $0) }),
            "objectRailContacts": p.objectRailContacts.map { String(describing: $0) },
            "objectDepartureDir": w12Optional(p.objectDepartureDir.map(w12V))]
        result["events"] = p.events.map { e -> [String: Any] in
            let kind: [String]
            switch e.kind {
            case let .ballBall(a, b): kind = ["ballBall", a, b]
            case let .ballCushion(ball): kind = ["ballCushion", ball]
            case let .pocket(ball, pocketID): kind = ["pocket", ball, pocketID]
            }
            return ["time": String(e.time.bitPattern), "kind": kind, "contactNormal": w12Optional(e.contactNormal.map(w12V)),
                    "cushionIndex": w12Optional(e.cushionIndex)]
        }
        return result
    }
}

// MARK: - Wave19 outer-ball lookup reuse; only these two new methods are scheduled.
// Wave19: same-search outer-ball lookup reuse only; frozen full old/new engines share this test module and current dependencies.
final class EventPairOuterLookupWave19Tests: XCTestCase {
    private var geometry: TableGeometry { .chineseEightBallCuePhys(surfaceY: BTTablePhysics.surfaceY) }
    private struct Fixture { let name: String; let balls: [BallState] }
    private func ball(_ name: String, _ x: Float, _ z: Float,
                      state: BallMotionState = .stationary,
                      vx: Float = 0, vz: Float = 0, spin: Float = 0) -> BallState {
        let omega: SCNVector3
        switch state {
        case .rolling: omega = SCNVector3(vz / BallPhysics.radius, spin, -vx / BallPhysics.radius)
        case .spinning: omega = SCNVector3(0, spin, 0)
        default: omega = SCNVector3(0, spin, 0)
        }
        return BallState(position: SCNVector3(x, BTTablePhysics.surfaceY + BallPhysics.radius, z),
                         velocity: SCNVector3(vx, 0, vz), angularVelocity: omega, state: state, name: name)
    }
    private func grid(moving: Int) -> [BallState] {
        (0..<16).map { i in
            let active = i < moving
            return ball("b\(i)", -0.55 + Float(i % 4) * 0.35, -0.33 + Float(i / 4) * 0.22,
                        state: active ? (i % 2 == 0 ? .sliding : .rolling) : .stationary,
                        vx: active ? 1.25 - Float(i % 3) * 0.13 : 0,
                        vz: active ? 0.09 + Float(i % 4) * 0.07 : 0,
                        spin: active ? Float(i % 3) * 3 : 0)
        }
    }
    // Exact W6 values and insertion order; no rejected acceleration candidate or counters.
    private var fixtures: [Fixture] { [
        Fixture(name: "oneSliding", balls: [ball("b0", -0.4, 0.1, state: .sliding, vx: 0.8, vz: 0.07, spin: 3)]),
        Fixture(name: "positivePairCache", balls: [ball("b0", -0.2, 0, state: .rolling, vx: 1), ball("b1", 0.2, 0)]),
        Fixture(name: "negativePairEntries", balls: [ball("b0", -0.4, -0.3, state: .rolling, vx: -0.5), ball("b1", 0.4, 0.3)]),
        Fixture(name: "immediateOverlap", balls: [ball("b0", 0, 0, state: .spinning), ball("b1", BallPhysics.radius, 0)]),
        Fixture(name: "zeroTimeTie", balls: [ball("b0", -0.2, 0, state: .spinning), ball("b1", 0.2, 0, state: .spinning)]),
        Fixture(name: "cushion", balls: [ball("b0", 0.45, 0.45, state: .rolling, vz: 1)]),
        Fixture(name: "sidePocket", balls: [ball("b0", 0, 0.4, state: .rolling, vz: 1)]),
        Fixture(name: "sixteenStationary", balls: grid(moving: 0)),
        Fixture(name: "oneMovingFifteenStatic", balls: grid(moving: 1)),
        Fixture(name: "sixteenMoving", balls: grid(moving: 16)),
        Fixture(name: "empty", balls: []),
        Fixture(name: "singleStationary", balls: [ball("b0", 0.2, 0.1)]),
        Fixture(name: "pocketedA", balls: [ball("b0", -0.2, 0, state: .pocketed), ball("b1", 0.2, 0, state: .rolling, vx: -0.5)]),
        Fixture(name: "pocketedB", balls: [ball("b0", -0.2, 0, state: .rolling, vx: 0.5), ball("b1", 0.2, 0, state: .pocketed)])
    ] }
    private func oldEngine(_ fixture: Fixture) -> FrozenPairOuterLookupEngineWave19 {
        let engine = FrozenPairOuterLookupEngineWave19(tableGeometry: geometry)
        for ball in fixture.balls { engine.setBall(ball) }; return engine
    }
    private func mirrorEngine(_ fixture: Fixture) -> CandidatePairOuterLookupEngineWave19 {
        let engine = CandidatePairOuterLookupEngineWave19(tableGeometry: geometry)
        for ball in fixture.balls { engine.setBall(ball) }; return engine
    }
    private func productionEngine(_ fixture: Fixture) -> EventDrivenEngine {
        let engine = EventDrivenEngine(tableGeometry: geometry)
        for ball in fixture.balls { engine.setBall(ball) }; return engine
    }
    private func canonical(_ value: Any) -> String {
        if let value = value as? Float { return "F:\(value.bitPattern)" }
        if let value = value as? Double { return "D:\(value.bitPattern)" }
        if let value = value as? String { return "S:\(value.debugDescription)" }
        let mirror = Mirror(reflecting: value)
        if mirror.children.isEmpty { return String(reflecting: value) }
        var children = mirror.children.map { ($0.label ?? "_") + ":" + canonical($0.value) }
        if mirror.displayStyle == .dictionary || mirror.displayStyle == .set { children.sort() }
        return String(reflecting: type(of: value)) + "[" + children.joined(separator: ",") + "]"
    }
    private func same(_ a: Any, _ b: Any, _ context: String,
                      file: StaticString = #filePath, line: UInt = #line) {
        let lhs = canonical(a), rhs = canonical(b)
        guard lhs != rhs else { return }
        let first = zip(lhs.utf8, rhs.utf8).enumerated().first { $0.element.0 != $0.element.1 }?.offset
        XCTFail("\(context): full payload mismatch, bytes \(lhs.utf8.count)/\(rhs.utf8.count), first \(String(describing: first))", file: file, line: line)
    }
    private func cache(_ engine: Any) throws -> EventCache {
        try XCTUnwrap(Mirror(reflecting: engine).children.first { $0.label == "eventCache" }?.value as? EventCache)
    }
    private func cacheCount(_ engine: Any, _ label: String) throws -> Int {
        let value = try XCTUnwrap(Mirror(reflecting: try cache(engine)).children.first { $0.label == label }?.value)
        return Mirror(reflecting: value).children.count
    }

    func testPairOuterLookupKeepsExactEventsCachesSimulationsAndDailyOutputs() throws {
        var rows: [[String: Any]] = []
        for fixture in fixtures {
            let horizon: Float = ["immediateOverlap", "zeroTimeTie"].contains(fixture.name) ? 0 : 1
            let old = oldEngine(fixture), observed = oldEngine(fixture)
            let mirror = mirrorEngine(fixture), production = productionEngine(fixture)
            let observedMirror = mirrorEngine(fixture)
            for pass in 0..<2 {
                let expected = old.findNextEvent(maxTimeRemaining: horizon)
                let actual = production.findNextEvent(maxTimeRemaining: horizon)
                let copied = mirror.findNextEvent(maxTimeRemaining: horizon)
                let traced = observed.observedCandidates(maxTimeRemaining: horizon)
                let copiedTrace = observedMirror.observedCandidates(maxTimeRemaining: horizon)
                let label = "\(fixture.name)/\(pass)"
                same(expected as Any, actual as Any, label + "/production-event")
                same(expected as Any, copied as Any, label + "/mirror-event")
                same(expected as Any, traced.winner as Any, label + "/observer-event")
                same(expected as Any, copiedTrace.winner as Any, label + "/candidate-observer-event")
                same(traced.candidates, copiedTrace.candidates, label + "/all-candidates-in-order")
                if fixture.balls.count < 2 {
                    XCTAssertTrue(traced.aReads.isEmpty); XCTAssertTrue(traced.bReads.isEmpty)
                    XCTAssertTrue(copiedTrace.aReads.isEmpty); XCTAssertTrue(copiedTrace.bReads.isEmpty)
                }
                if ["sixteenStationary", "oneMovingFifteenStatic", "sixteenMoving"].contains(fixture.name) {
                    XCTAssertEqual(traced.aReads.count, 120); XCTAssertEqual(copiedTrace.aReads.count, 15)
                    XCTAssertEqual(traced.bReads.count, 120); same(traced.bReads, copiedTrace.bReads, label + "/B read order")
                    same(copiedTrace.aReads, Array(fixture.balls.dropLast()).map(\.name), label + "/A read order")
                }
                if fixture.name == "pocketedA" {
                    XCTAssertEqual(traced.aReads, ["b0"]); XCTAssertEqual(traced.bReads, ["b1"])
                    XCTAssertEqual(copiedTrace.aReads, ["b0"]); XCTAssertTrue(copiedTrace.bReads.isEmpty)
                }
                if fixture.name == "pocketedB" {
                    XCTAssertEqual(traced.aReads, ["b0"]); XCTAssertEqual(traced.bReads, ["b1"])
                    same(traced.aReads, copiedTrace.aReads, label + "/pocketed B A reads")
                    same(traced.bReads, copiedTrace.bReads, label + "/pocketed B B reads")
                }
                for engine in [production as Any, mirror as Any, observed as Any, observedMirror as Any] {
                    same(try cache(old), try cache(engine), label + "/all-cache-fields")
                }
                same(fixture.balls, production.getAllBalls(), label + "/readonly-balls")
                same(old.currentTime, production.currentTime, label + "/readonly-clock")
                rows.append(["fixture": fixture.name, "pass": pass, "horizonBits": String(horizon.bitPattern),
                    "candidateCount": traced.candidates.count, "candidatesInOriginalOrder": canonical(traced.candidates),
                    "oldAReads": traced.aReads, "newAReads": copiedTrace.aReads,
                    "oldBReads": traced.bReads, "newBReads": copiedTrace.bReads,
                    "selected": canonical(expected as Any), "cache": canonical(try cache(old))])
            }
            if fixture.name == "positivePairCache" { XCTAssertEqual(try cacheCount(old, "ballBallCache"), 1) }
            if fixture.name == "negativePairEntries" { XCTAssertGreaterThan(try cacheCount(old, "ballBallNoCollisionCache"), 0) }
            if fixture.name == "immediateOverlap" {
                let event = try XCTUnwrap(production.findNextEvent(maxTimeRemaining: 0))
                XCTAssertEqual(event.time.bitPattern, Float(0).bitPattern); XCTAssertEqual(event.priority, -1)
                same(event.type, PhysicsEventType.ballBall(ballA: "b0", ballB: "b1"), "overlap winner")
            }
            if fixture.name == "zeroTimeTie" {
                let event = try XCTUnwrap(production.findNextEvent(maxTimeRemaining: 0))
                same(event.type, PhysicsEventType.transition(ball: "b0", fromState: .spinning, toState: .stationary), "stable first tie")
                XCTAssertEqual(event.time.bitPattern, Float(0).bitPattern)
            }
        }

        // Real excluded-ball and empty-horizon branches, not only a standalone reducer.
        let moving = try XCTUnwrap(fixtures.first { $0.name == "sixteenMoving" })
        let exclusions: [Set<String>] = [["b0"], Set(moving.balls.map(\.name))]
        for excluded in exclusions {
            let old = oldEngine(moving), mirror = mirrorEngine(moving), production = productionEngine(moving)
            for horizon in [Float(-0.1), 0, 1] {
                let expected = old.findNextEvent(maxTimeRemaining: horizon, excluding: excluded)
                same(expected as Any, mirror.findNextEvent(maxTimeRemaining: horizon, excluding: excluded) as Any, "excluded/mirror")
                same(expected as Any, production.findNextEvent(maxTimeRemaining: horizon, excluding: excluded) as Any, "excluded/production")
                same(try cache(old), try cache(mirror), "excluded/mirror cache")
                same(try cache(old), try cache(production), "excluded/production cache")
                if excluded.count == moving.balls.count { XCTAssertNil(expected) }
            }
        }

        // Actual cache API, stale timestamp at an unchanged engine clock; no production hook.
        for name in ["positivePairCache", "oneSliding", "cushion"] {
            let fixture = try XCTUnwrap(fixtures.first { $0.name == name })
            let old = oldEngine(fixture), mirror = mirrorEngine(fixture), production = productionEngine(fixture)
            for engine in [old as Any, mirror as Any, production as Any] {
                let store = try cache(engine)
                if name == "positivePairCache" {
                    store.setBallBall(ballA: "b0", ballB: "b1", event: .init(type: .ballBall(ballA: "b0", ballB: "b1"), time: 0.1, priority: 0), currentTime: -1)
                } else if name == "oneSliding" {
                    store.setTransition(ball: "b0", transitionType: "slideToRoll", event: .init(type: .transition(ball: "b0", fromState: .sliding, toState: .rolling), time: 0.1, priority: 2), currentTime: -1)
                } else {
                    store.setBallCushion(ball: "b0", cushionIndex: 0, event: .init(type: .ballCushion(ball: "b0", cushionIndex: 0, normal: .init(1, 0, 0)), time: 0.1, priority: 1), currentTime: -1)
                }
            }
            let stale = canonical(try cache(old))
            let expected = old.findNextEvent(maxTimeRemaining: 1)
            same(expected as Any, mirror.findNextEvent(maxTimeRemaining: 1) as Any, name + "/expired mirror")
            same(expected as Any, production.findNextEvent(maxTimeRemaining: 1) as Any, name + "/expired production")
            same(try cache(old), try cache(mirror), name + "/expired mirror writes")
            same(try cache(old), try cache(production), name + "/expired production writes")
            XCTAssertNotEqual(stale, canonical(try cache(old)), name + "/expiry must be exercised")
        }

        var simulationRows: [[String: Any]] = []
        for fixture in fixtures where ["positivePairCache", "cushion", "sidePocket", "oneMovingFifteenStatic", "sixteenMoving"].contains(fixture.name) {
            let old = oldEngine(fixture), mirror = mirrorEngine(fixture), production = productionEngine(fixture)
            let expected = old.simulatePrediction(model: .appDefault, maxEvents: 500, maxTime: 3, highFidelityBounds: true)
            let copied = mirror.simulatePrediction(model: .appDefault, maxEvents: 500, maxTime: 3, highFidelityBounds: true)
            let actual = production.simulatePrediction(model: .appDefault, maxEvents: 500, maxTime: 3, highFidelityBounds: true)
            XCTAssertEqual(String(describing: expected), String(describing: copied), fixture.name)
            XCTAssertEqual(String(describing: expected), String(describing: actual), fixture.name)
            same(old.currentTime, mirror.currentTime, fixture.name + "/mirror clock")
            same(old.currentTime, production.currentTime, fixture.name + "/clock")
            same(old.firstBallBallCollisionTime as Any, mirror.firstBallBallCollisionTime as Any, fixture.name + "/mirror contact")
            same(old.firstBallBallCollisionTime as Any, production.firstBallBallCollisionTime as Any, fixture.name + "/contact")
            same(old.resolvedEvents, mirror.resolvedEvents, fixture.name + "/mirror ordered events")
            same(old.resolvedEvents, production.resolvedEvents, fixture.name + "/ordered events")
            same(old.resolvedEventTimes, mirror.resolvedEventTimes, fixture.name + "/mirror ordered times")
            same(old.resolvedEventTimes, production.resolvedEventTimes, fixture.name + "/ordered times")
            same(old.getAllBalls(), mirror.getAllBalls(), fixture.name + "/mirror finals")
            same(old.getAllBalls(), production.getAllBalls(), fixture.name + "/finals")
            same(old.getTrajectoryRecorder(), mirror.getTrajectoryRecorder(), fixture.name + "/mirror full recorder")
            same(old.getTrajectoryRecorder(), production.getTrajectoryRecorder(), fixture.name + "/full recorder")
            same(try cache(old), try cache(mirror), fixture.name + "/mirror final cache")
            same(try cache(old), try cache(production), fixture.name + "/final cache")
            simulationRows.append(["fixture": fixture.name, "termination": String(describing: expected),
                "clockBits": String(old.currentTime.bitPattern), "events": old.resolvedEvents.count,
                "frames": old.getTrajectoryRecorder().framesByBallName.values.reduce(0) { $0 + $1.count }])
        }
        try emit("wave19-pair-outer-lookup-equivalence", ["schema": 1, "searchRows": rows,
            "simulations": simulationRows, "pairLookupBoundaryFixtures": 4, "cacheExpiryCases": 3,
            "baselineEngineSHA256": "f1ee4ab0ef3d09ec5ebcad1de7c68dee460035294b3e26850ad8b65db57652fe",
            "candidateEngineSHA256": "9baf23f691122419403d73d43f12c880064e50468a268fd6de3400c2ba63f609",
            "readCountBoundary": "Only A/B dictionary read sites inside the pair loop, recorded outside timing; not machine load/hash counts or measured allocation.",
            "boundary": "Exact stored values and ordered events/recorder payloads. No gesture, image, FPS, thermal or allocation claim."])
        try exportDailyEvidence()
    }

    // Shared complete-payload fold, identical on both timing arms.
    private func consume(_ event: PhysicsEvent?, into checksum: inout UInt64) {
        func word(_ value: UInt64) { checksum = (checksum ^ value) &* 1099511628211 }
        func string(_ value: String) { word(UInt64(value.utf8.count)); for byte in value.utf8 { word(UInt64(byte)) } }
        guard let event else { word(0); return }
        word(1); word(UInt64(event.time.bitPattern)); word(UInt64(bitPattern: Int64(event.priority)))
        switch event.type {
        case .ballBall(let a, let b): word(2); string(a); string(b)
        case .ballCushion(let ball, let index, let normal):
            word(3); string(ball); word(UInt64(bitPattern: Int64(index)))
            word(UInt64(normal.x.bitPattern)); word(UInt64(normal.y.bitPattern)); word(UInt64(normal.z.bitPattern))
        case .transition(let ball, let from, let to): word(4); string(ball); string(from.rawValue); string(to.rawValue)
        case .pocket(let ball, let pocket): word(5); string(ball); string(pocket)
        }
    }
    private func median(_ values: [Double]) -> Double {
        let sorted = values.sorted(), middle = sorted.count / 2
        return sorted.count % 2 == 0 ? (sorted[middle - 1] + sorted[middle]) / 2 : sorted[middle]
    }
    private func p95(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        return sorted[Int(ceil(Double(sorted.count - 1) * 0.95))]
    }
    private func timed(_ body: () -> UInt64) -> (milliseconds: Double, checksum: UInt64) {
        let start = DispatchTime.now().uptimeNanoseconds
        let checksum = body()
        let end = DispatchTime.now().uptimeNanoseconds
        return (Double(end - start) / 1_000_000, checksum)
    }

    func testFixedThirtyPairWholeSearchTimingRecordsAcceptanceGate() throws {
        struct Group { let fixture: String; let warm: Bool; let repetitions: Int; let primary: Bool }
        let groups = [
            Group(fixture: "oneMovingFifteenStatic", warm: false, repetitions: 512, primary: true),
            Group(fixture: "oneMovingFifteenStatic", warm: true, repetitions: 2048, primary: true),
            Group(fixture: "sixteenMoving", warm: true, repetitions: 128, primary: false),
            Group(fixture: "oneSliding", warm: true, repetitions: 4096, primary: false),
            Group(fixture: "sixteenStationary", warm: true, repetitions: 4096, primary: false),
            Group(fixture: "positivePairCache", warm: true, repetitions: 2048, primary: false)]
        var groupRows: [[String: Any]] = [], rawRows: [[String: Any]] = []
        var keepGate = true
        for group in groups {
            let fixture = try XCTUnwrap(fixtures.first { $0.name == group.fixture })
            let id = group.fixture + (group.warm ? "/warm" : "/cold")
            // One fixed eight-call warmup per group, no calibration or retry.
            let warmOld = oldEngine(fixture), warmNew = mirrorEngine(fixture)
            var warmOldChecksum: UInt64 = 1469598103934665603, warmNewChecksum = warmOldChecksum
            for _ in 0..<8 {
                let old = group.warm ? warmOld : oldEngine(fixture)
                let new = group.warm ? warmNew : mirrorEngine(fixture)
                consume(old.findNextEvent(maxTimeRemaining: 1), into: &warmOldChecksum)
                consume(new.findNextEvent(maxTimeRemaining: 1), into: &warmNewChecksum)
            }
            XCTAssertEqual(warmOldChecksum, warmNewChecksum, id + "/warmup")
            // Candidate count/order is observed outside the timer.
            let observed = oldEngine(fixture), proof = mirrorEngine(fixture), actual = productionEngine(fixture)
            if group.warm {
                _ = observed.findNextEvent(maxTimeRemaining: 1)
                _ = proof.findNextEvent(maxTimeRemaining: 1)
                _ = actual.findNextEvent(maxTimeRemaining: 1)
            }
            let traced = observed.observedCandidates(maxTimeRemaining: 1)
            let observedNew = mirrorEngine(fixture)
            if group.warm { _ = observedNew.findNextEvent(maxTimeRemaining: 1) }
            let copiedTrace = observedNew.observedCandidates(maxTimeRemaining: 1)
            same(traced.candidates, copiedTrace.candidates, id + "/all ordered candidates")
            same(traced.winner as Any, copiedTrace.winner as Any, id + "/observer winner")
            same(try cache(observed), try cache(observedNew), id + "/observer cache")
            same(traced.winner as Any, proof.findNextEvent(maxTimeRemaining: 1) as Any, id + "/mirror proof")
            same(traced.winner as Any, actual.findNextEvent(maxTimeRemaining: 1) as Any, id + "/production proof")
            same(try cache(observed), try cache(proof), id + "/mirror cache proof")
            same(try cache(observed), try cache(actual), id + "/production cache proof")
            var oldTimes: [Double] = [], newTimes: [Double] = [], changes: [Double] = []
            var allArmsAtLeastOneMS = true
            for pair in 0..<30 {
                // Cold queries each get an independent prepared engine; setup is outside timing.
                let count = group.warm ? 1 : group.repetitions
                let oldPool = (0..<count).map { _ in oldEngine(fixture) }
                let newPool = (0..<count).map { _ in mirrorEngine(fixture) }
                if group.warm {
                    same(oldPool[0].findNextEvent(maxTimeRemaining: 1) as Any,
                         newPool[0].findNextEvent(maxTimeRemaining: 1) as Any, id + "/prefill")
                }
                func runOld() -> (milliseconds: Double, checksum: UInt64) {
                    timed {
                        var checksum: UInt64 = 1469598103934665603
                        for index in 0..<group.repetitions {
                            consume(oldPool[group.warm ? 0 : index].findNextEvent(maxTimeRemaining: 1), into: &checksum)
                        }
                        return checksum
                    }
                }
                func runNew() -> (milliseconds: Double, checksum: UInt64) {
                    timed {
                        var checksum: UInt64 = 1469598103934665603
                        for index in 0..<group.repetitions {
                            consume(newPool[group.warm ? 0 : index].findNextEvent(maxTimeRemaining: 1), into: &checksum)
                        }
                        return checksum
                    }
                }
                let old: (milliseconds: Double, checksum: UInt64), new: (milliseconds: Double, checksum: UInt64)
                if pair % 2 == 0 { old = runOld(); new = runNew() } else { new = runNew(); old = runOld() }
                XCTAssertEqual(old.checksum, new.checksum, id + "/pair\(pair)")
                XCTAssertGreaterThan(old.milliseconds, 0); XCTAssertGreaterThan(new.milliseconds, 0)
                let change = 100 * (new.milliseconds / old.milliseconds - 1)
                oldTimes.append(old.milliseconds); newTimes.append(new.milliseconds); changes.append(change)
                allArmsAtLeastOneMS = allArmsAtLeastOneMS && old.milliseconds >= 1 && new.milliseconds >= 1
                rawRows.append(["group": id, "pair": pair, "order": pair % 2 == 0 ? "AB" : "BA",
                    "oldMilliseconds": old.milliseconds, "newMilliseconds": new.milliseconds,
                    "pairedChangePercent": change, "oldChecksum": String(old.checksum), "newChecksum": String(new.checksum),
                    "callsPerArm": group.repetitions, "candidateCountPerCall": traced.candidates.count])
            }
            let pairedMedian = median(changes), oldP95 = p95(oldTimes), newP95 = p95(newTimes)
            let p95Change = 100 * (newP95 / oldP95 - 1)
            let performancePassed = group.primary ? pairedMedian <= -5 : p95Change <= 5
            let passed = performancePassed && allArmsAtLeastOneMS
            keepGate = keepGate && passed
            groupRows.append(["group": id, "primary": group.primary, "callsPerArm": group.repetitions,
                 "pairs": 30, "candidateCountPerCall": traced.candidates.count, "orderedCandidates": canonical(traced.candidates),
                "oldAReads": traced.aReads, "newAReads": copiedTrace.aReads,
                "oldBReads": traced.bReads, "newBReads": copiedTrace.bReads,
                "pairedMedianChangePercent": pairedMedian,
                "oldMedianMilliseconds": median(oldTimes), "newMedianMilliseconds": median(newTimes),
                "oldP95Milliseconds": oldP95, "newP95Milliseconds": newP95, "p95ChangePercent": p95Change,
                "minimumOldArmMilliseconds": oldTimes.min()!, "minimumNewArmMilliseconds": newTimes.min()!,
                "allArmsAtLeastOneMillisecond": allArmsAtLeastOneMS, "performancePassed": performancePassed, "passed": passed])
        }
#if DEBUG
        let debugEnabled = true
#else
        let debugEnabled = false
#endif
        XCTAssertTrue(debugEnabled, "Frozen contract is optimized Debug, not Release")
        try emit("wave19-pair-outer-lookup-fixed-timing", ["schema": 1, "groups": groupRows, "rawPairs": rawRows,
            "keepGate": keepGate, "debugEnabled": debugEnabled, "requestedOptimization": "-O; parent verifies actual swiftc flags",
            "configurationBoundary": "Optimized Debug with unchanged DEBUG profiler calls in both same-module mirrors; not Release or end-to-end latency",
            "primaryGate": "Each primary: median of 30 paired changes <= -5 percent",
            "controlGate": "Each control: 100*(p95(new durations)/p95(old durations)-1) <= +5 percent",
            "p95Definition": "sorted durations at zero-based ceil((N-1)*0.95)",
            "minimumArmMilliseconds": 1, "warmupCallsPerGroup": 8, "pairsPerGroup": 30,
            "allocationBoundary": "Only complete findNextEvent timed. Engine/table setup excluded. K observed outside timing. No full allocation/peak memory measurement.",
            "failurePolicy": "False keepGate rejects candidate; preserve raw samples; no retest, calibration, or relaxed gate.",
            "deviceBoundary": "No iPad FPS, thermal, gestures, Release throughput or total solve benefit inferred."])
        print("[Wave19] keepGate=\(keepGate); six fixed groups, 180 pairs; optimized Debug pending build-log identity")
    }

    private func emit(_ name: String, _ document: [String: Any]) throws {
        let data = try JSONSerialization.data(withJSONObject: document, options: [.sortedKeys])
        let attachment = XCTAttachment(data: data, uniformTypeIdentifier: "public.json")
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func input(_ label: String, cue: SCNVector3, target: SCNVector3?, aim: SCNVector3,
                       speed: Double, spinY: Double = 0) -> (String, BoardSnapshot, PlannedShot) {
        func point(_ p: SCNVector3) -> CanvasPoint {
            let n = AngleSceneCalculator.sceneToNormalized(position: p)
            return .init(x: Double(n.x), y: Double(n.y))
        }
        var balls = [PositionPlayBall.cueKey: point(cue)]
        if let target { balls["_1"] = point(target) }
        return (label, .init(onTable: balls), .init(targetKey: "", pocket: "", velocity: speed,
            spinX: 0, spinY: spinY, freeAim: PositionPlayShotSolver.canvasDirection(fromScene: aim)))
    }

    private func exportDailyEvidence() throws {
        let surface = BTTablePhysics.surfaceY, y = surface + BallPhysics.radius
        let cases = [
            input("ordinary-collision", cue: .init(-0.7,y,0), target: .init(-0.1,y,0), aim: .init(1,0,0), speed: 1.5, spinY: -0.1),
            input("middle-capture", cue: .init(0,y,0.30), target: nil, aim: .init(0,0,-1), speed: 1.2),
            input("near-middle-no-capture", cue: .init(0.10,y,-0.59), target: nil, aim: .init(1,0,0), speed: 0.35)
        ]
        var rows: [[String: Any]] = []
        for (name, before, shot) in cases {
            let prediction = try XCTUnwrap(PositionPlayShotSolver.solve(before: before, shot: shot, surfaceY: surface), name)
            let recorder = try XCTUnwrap(prediction.recorder, name)
            XCTAssertTrue(prediction.hasFinalTableState, "\(name): \(String(describing: prediction.termination))")
            XCTAssertFalse(prediction.cuePath.isEmpty)
            XCTAssertTrue(recorder.localStaticContacts.isEmpty); XCTAssertTrue(recorder.localHandoffs.isEmpty)
            XCTAssertTrue(recorder.localIntervalsByBallName.isEmpty); XCTAssertTrue(recorder.spatialDomainExits.isEmpty)
            if name == "middle-capture" {
                XCTAssertTrue(prediction.cuePocketed); XCTAssertFalse(prediction.pocketedBalls.isEmpty)
                XCTAssertFalse(recorder.pocketEntries.isEmpty); XCTAssertFalse(recorder.collectionTailsByBallName.isEmpty)
                XCTAssertTrue(prediction.events.contains { if case .pocket = $0.kind { return true }; return false })
            } else if name == "near-middle-no-capture" {
                XCTAssertFalse(prediction.cuePocketed); XCTAssertTrue(prediction.pocketedBalls.isEmpty)
                XCTAssertTrue(recorder.pocketEntries.isEmpty)
            } else {
                XCTAssertFalse(recorder.firstBallContacts.isEmpty)
                XCTAssertTrue(prediction.events.contains { if case .ballBall = $0.kind { return true }; return false })
            }
            let predictionValue = w12Prediction(prediction)
            XCTAssertEqual(Set(Mirror(reflecting: prediction).children.compactMap(\.label)), Set(predictionValue.keys),
                "Every stored ShotPrediction field must remain in the established adapter")
            var row: [String: Any] = ["name": name, "before": w12Board(before), "intent": w12Intent(shot),
                "prediction": predictionValue,
                "predictionStoredFields": Mirror(reflecting: prediction).children.compactMap(\.label),
                "recorderStoredFields": Mirror(reflecting: recorder).children.compactMap(\.label)]
            row["derivedPresentation"] = ["firstCueImpact": w12Optional(prediction.firstCueImpact.map {
                ["time": String($0.time.bitPattern), "ball": $0.ball, "center": w12V($0.center),
                 "targetCenter": w12Optional($0.targetCenter.map(w12V))] as [String: Any]
            }), "cueRouteBoundary": w12Optional(prediction.cueRouteBoundary.map(w12V)),
                "solid": prediction.cueRouteSections.solid.map(w12V), "dashed": prediction.cueRouteSections.dashed.map(w12V)]
            rows.append(row)
        }
        try emit("wave19-pair-outer-lookup-full-daily-evidence", ["schema": 1, "cases": rows,
            "geometry": w12Geometry(TableGeometry.chineseEightBallCuePhys(surfaceY: surface)),
            "pocketSemanticFields": ["id","center","radius","isCorner","captureLip"],
            "arrayPolicy": "preserve original order, including pocketedBalls; JSON object keys sorted only",
            "boundary": "candidate result compared against immutable seq954 evidence; no baseline rerun, OS gestures, FPS or thermal claim"])
    }

    private func w12Optional<T>(_ value: T?) -> Any { value.map { $0 as Any } ?? NSNull() }
    private func w12V(_ v: SCNVector3) -> [String] { [String(v.x.bitPattern), String(v.y.bitPattern), String(v.z.bitPattern)] }
    private func w12D(_ v: SIMD3<Double>) -> [String] { [String(v.x.bitPattern), String(v.y.bitPattern), String(v.z.bitPattern)] }
    private func w12Point(_ p: CanvasPoint) -> [String] { [String(p.x.bitPattern), String(p.y.bitPattern)] }
    private func w12Board(_ board: BoardSnapshot) -> [[String: Any]] {
        board.onTable.keys.sorted().map { ["key": $0, "position": w12Point(board.onTable[$0]!)] }
    }
    private func w12Intent(_ p: PlannedShot) -> [String: Any] {
        ["targetKey": p.targetKey, "pocket": p.pocket, "velocity": String(p.velocity.bitPattern),
         "spinX": String(p.spinX.bitPattern), "spinY": String(p.spinY.bitPattern),
         "freeAim": w12Optional(p.freeAim.map(w12Point)), "pocketAim": w12Optional(p.pocketAim.map(w12Point)),
         "selectionContext": w12Optional(p.selectionContext.map { c -> [String: Any] in
            ["prefersPocketAssist": c.prefersPocketAssist, "isManual": c.isManual,
             "requestedTargetKey": w12Optional(c.requestedTargetKey), "requestedPocketIndex": w12Optional(c.requestedPocketIndex),
             "temporaryFreeReason": w12Optional(c.temporaryFreeReason), "selectionSource": w12Optional(c.selectionSource?.rawValue)] })]
    }
    private func w12Ball(_ p: BallState) -> [String: Any] {
        ["name": p.name, "position": w12V(p.position), "velocity": w12V(p.velocity),
         "angularVelocity": w12V(p.angularVelocity), "state": p.state.rawValue]
    }
    private func w12Sound(_ p: ContactSoundEvent) -> [String: Any] {
        ["time": String(p.time.bitPattern), "ball": p.ball, "other": p.other,
         "surface": p.surface.rawValue, "approachSpeed": String(p.approachSpeed.bitPattern)]
    }
    private func w12LocalState(_ p: LocalPocketSimulation.State) -> [String: Any] {
        ["time": String(p.time.bitPattern), "position": w12D(p.position), "velocity": w12D(p.velocity), "omega": w12D(p.omega)]
    }
    private func w12Geometry(_ g: TableGeometry) -> [String: Any] {
        ["linearCushions": g.linearCushions.map { p -> [String: Any] in
            ["soundSurface": p.soundSurface.rawValue, "start": w12V(p.start), "end": w12V(p.end),
             "normal": w12V(p.normal), "restitution": w12Optional(p.restitution.map { String($0.bitPattern) })] },
         "circularCushions": g.circularCushions.map { p -> [String: Any] in
            ["center": w12V(p.center), "radius": String(p.radius.bitPattern), "startAngle": String(p.startAngle.bitPattern),
             "endAngle": String(p.endAngle.bitPattern), "restitution": w12Optional(p.restitution.map { String($0.bitPattern) })] },
         "pockets": g.pockets.map { p -> [String: Any] in
            ["id": p.id, "center": w12V(p.center), "radius": String(p.radius.bitPattern), "isCorner": p.isCorner,
             "captureLip": p.captureLip.map { [String($0.x.bitPattern), String($0.y.bitPattern)] }] }]
    }
    private func w12Recorder(_ r: TrajectoryRecorder) -> [String: Any] {
        // Spatial-only collections must be empty for the appDefault planar branch;
        // their real cardinalities remain exported and are asserted before acceptance.
        var result: [String: Any] = ["duration": String(r.duration.bitPattern), "framesByBallName": r.framesByBallName.mapValues { frames in
            frames.map { f -> [String: Any] in ["time": String(f.time.bitPattern), "position": w12V(f.position),
                "velocity": w12V(f.velocity), "angularVelocity": [String(f.angularVelocity.x.bitPattern),
                    String(f.angularVelocity.y.bitPattern), String(f.angularVelocity.z.bitPattern), String(f.angularVelocity.w.bitPattern)],
                "state": f.state.rawValue] } },
         "firstBallContacts": r.firstBallContacts.mapValues { ["time": String($0.time.bitPattern), "incoming": w12Ball($0.incoming), "other": w12Ball($0.other)] },
         "hasPlanarAnalysisFacts": r.hasPlanarAnalysisFacts, "contactSounds": r.contactSounds.map(w12Sound),
         "pocketContactSounds": r.pocketContactSounds.mapValues { $0.map(w12Sound) },
         "hasContactSoundFacts": r.hasContactSoundFacts, "cueStrikeSpeed": w12Optional(r.cueStrikeSpeed.map { String($0.bitPattern) }),
         "confirmedCaptures": r.confirmedCaptures.map { ["ballName": $0.ballName, "pocketID": $0.pocketID,
             "geometryVersion": $0.geometryVersion, "state": w12LocalState($0.state)] },
         "collectionTailsByBallName": r.collectionTailsByBallName.mapValues { p -> [String: Any] in
             ["start": w12LocalState(p.start), "end": w12LocalState(p.end), "gravity": String(p.gravity.bitPattern),
              "samples": w12Optional(p.samples.map { $0.map(w12LocalState) }), "fadeStart": w12Optional(p.fadeStart.map { String($0.bitPattern) })] },
         "planarTailOccupancy": w12Optional(r.planarTailOccupancy),
         "spatialDomainExits": r.spatialDomainExits.mapValues(w12LocalState),
         "localStaticContactCount": r.localStaticContacts.count, "localHandoffCount": r.localHandoffs.count,
         "localIntervalsCounts": r.localIntervalsByBallName.mapValues { $0.count },
         "pocketEntries": r.pocketEntries.map { p -> [String: Any] in
             ["time": String(p.time.bitPattern), "ball": w12Ball(p.ball), "pocketID": p.pocketID,
              "source": String(describing: p.source), "geometry": w12Geometry(p.geometry)] }]
        let stored = Dictionary(uniqueKeysWithValues: Mirror(reflecting: r).children.compactMap { item in
            item.label.map { ($0, item.value) }
        })
        let indexes = stored["indexedLocalCounts"] as? [String: Int]
        let linear = stored["linearQueryBallNames"] as? Set<String>
        XCTAssertNotNil(indexes); XCTAssertNotNil(linear)
        result["indexedLocalCounts"] = w12Optional(indexes)
        result["linearQueryBallNames"] = w12Optional(linear.map { $0.sorted() })
        XCTAssertEqual(Set(stored.keys), Set(["firstBallContacts", "hasPlanarAnalysisFacts", "contactSounds",
            "pocketContactSounds", "hasContactSoundFacts", "cueStrikeSpeed", "capturesByBall", "collectionTailsByBallName",
            "planarTailOccupancy", "indexedLocalCounts", "spatialDomainExits", "localStaticContacts", "localHandoffs",
            "localIntervalsByBallName", "framesByBallName", "linearQueryBallNames", "duration", "pocketEntries"]),
            "Recorder field additions must be explicitly reviewed, not silently omitted")
        return result
    }
    private func w12Prediction(_ p: ShotPrediction) -> [String: Any] {
        var result: [String: Any] = [
            "termination": w12Optional(p.termination.map { String(describing: $0) }),
            "ordinaryShotCameraPlan": w12Optional(p.ordinaryShotCameraPlan.map { ["reason": $0.reason.rawValue,
                "time": String($0.time.bitPattern), "targets": $0.targets.sorted(), "requiredBallNames": $0.requiredBallNames.sorted()] }),
            "feasible": p.feasible, "infeasibleReason": p.infeasibleReason,
            "cuePath": p.cuePath.map(w12V), "objectPath": p.objectPath.map(w12V),
            "separationAngleDeg": w12Optional(p.separationAngleDeg.map { String($0.bitPattern) }),
            "cutAngleDeg": w12Optional(p.cutAngleDeg.map { String($0.bitPattern) }),
            "pocketAimPoint": w12V(p.pocketAimPoint), "tangentDir": w12Optional(p.tangentDir.map(w12V)),
            "aimDirection": w12V(p.aimDirection), "strikeDirection": w12Optional(p.strikeDirection.map(w12V)),
            "ghost": w12V(p.ghost), "firstContact": w12Optional(p.firstContact.map(w12V)),
            "cuePocketed": p.cuePocketed, "objectPocketed": p.objectPocketed, "simObjectPotted": p.simObjectPotted,
            "cueCushionCount": p.cueCushionCount, "objectCushionCount": p.objectCushionCount,
            "cueCushionsBeforeContact": p.cueCushionsBeforeContact, "recorder": w12Optional(p.recorder.map(w12Recorder)),
            "duration": String(p.duration.bitPattern), "finalPositions": p.finalPositions.mapValues(w12V),
            "cueFinalSpeed": String(p.cueFinalSpeed.bitPattern), "extraBallPaths": p.extraBallPaths.mapValues { $0.map(w12V) },
            "pocketedBalls": p.pocketedBalls,
            "aimOffsetUsed": w12Optional(p.aimOffsetUsed.map { String($0.bitPattern) }),
            "kickContactMade": p.kickContactMade, "bankFrozenRailSeed": p.bankFrozenRailSeed,
            "bankFrozenRailSeedRail": w12Optional(p.bankFrozenRailSeedRail.map { String(describing: $0) }),
            "objectRailContacts": p.objectRailContacts.map { String(describing: $0) },
            "objectDepartureDir": w12Optional(p.objectDepartureDir.map(w12V))]
        result["events"] = p.events.map { e -> [String: Any] in
            let kind: [String]
            switch e.kind {
            case let .ballBall(a, b): kind = ["ballBall", a, b]
            case let .ballCushion(ball): kind = ["ballCushion", ball]
            case let .pocket(ball, pocketID): kind = ["pocket", ball, pocketID]
            }
            return ["time": String(e.time.bitPattern), "kind": kind, "contactNormal": w12Optional(e.contactNormal.map(w12V)),
                    "cushionIndex": w12Optional(e.cushionIndex)]
        }
        return result
    }

}

//
//  EventDrivenEngine.swift
//  BilliardTrainer
//
//  Event-driven physics engine implementing P3.1-P3.4
//

import Foundation
import SceneKit

// MARK: - Event-Driven Engine

/// Event-driven physics engine for billiard simulation
private class FrozenPairOuterLookupEngineWave19 {
    /// Why the requested simulation stopped; a time/event limit is not a rest state.
    enum Termination: Equatable {
        case settled, timeLimit, eventLimit, contactResolved, interestResolved, candidateRejected, cancelled
        case failed(String)
    }

    /// Per-job cancellation only; incomplete runs must never be published as shots.
    /// Nil preserves the existing simulation path and numerical work.
    var predictionCancellationRequested: (() -> Bool)?

    enum SimulationModel: Equatable {
        case planarReference
        case spatialPractice
        case localPockets(material:PocketStaticMaterial)

        /// Shared immutable policy for prediction, search, break shots and rule
        /// decisions. v63 W17-A (user decision, 2026-09-14): pocket outcome is
        /// decided by the shared planar capture region (measured cloth lip plus
        /// the legacy deep collector), used by both search and playback entry.
        /// Spatial pocket physics is presentation-only (W17-B/D) and must never
        /// feed back into a verdict. Explicit `spatialPockets` remains available
        /// for that presentation pass and for its own regression tests.
        static let appDefault: SimulationModel = .planarReference
        /// Local spatial pocket solver (DR-292 liner sink, soft-bag capture).
        /// Cloth vertical restitution is the v63 candidate; device calibration is separate.
        static let spatialPockets: SimulationModel = .localPockets(material: .tablePhysics(clothRestitution: 0.3))
    }

    /// Shared prediction entry. A failed local solve never silently substitutes
    /// the planar pocket rule or publishes a successful termination.
    @discardableResult
    func simulatePrediction(model:SimulationModel,maxEvents:Int=1000,maxTime:Float=10,
                            highFidelityBounds:Bool=false,earlyStopBallNames:Set<String>?=nil,
                            stopAfterContactBetween:(String,String)?=nil,maxLocalSteps:Int=100000,
                            rejectCushionBeforeAnyContactFor:String?=nil)->Termination {
        if predictionCancellationRequested?() == true { return .cancelled }
        switch model {
        case .planarReference:
            return simulate(maxEvents:maxEvents,maxTime:maxTime,highFidelityBounds:highFidelityBounds,
                earlyStopBallNames:earlyStopBallNames,stopAfterContactBetween:stopAfterContactBetween,
                rejectCushionBeforeAnyContactFor:rejectCushionBeforeAnyContactFor)
        case .localPockets, .spatialPractice:
            let material: PocketStaticMaterial
            if case .localPockets(let value) = model { material = value }
            else { material = .tablePhysics(clothRestitution: 0.3) }
            do {
                if spatialTime == nil { separateOverlappingBalls(maxIterations:50) }
                return try simulateMixedWithLocalPockets(maxTime:Double(maxTime),
                    pairRestitution:Double(BallPhysics.restitution),pairFriction:0,maxEvents:maxLocalSteps,
                    includesExterior:model == .spatialPractice,
                    collectsPocketedBalls:true,ballMaterial:.ballPhysics,staticMaterial:material,
                    earlyStopBallNames:earlyStopBallNames,stopAfterContactBetween:stopAfterContactBetween,
                    maxResolvedEvents:maxEvents,rejectCushionBeforeAnyContactFor:rejectCushionBeforeAnyContactFor)
            } catch {
                let diagnostic=String(describing:error)
                print("[Physics] Local prediction failed: \(diagnostic)")
                return .failed(diagnostic)
            }
        }
    }

    /// Presentation-only completion after a bounded simulation. This is not an
    /// extension of the collision search budget: all remaining motion must be
    /// independent cloth-normal spin, with no pending spatial ownership.
    func completePlanarSpinTail(after termination: Termination, surfaceY: Float) -> Termination {
        guard termination == .timeLimit, localOwnership.entries.isEmpty,
              pendingLocalResult == nil else { return termination }
        if let pending = pendingMixedStep {
            guard pending.predictions.isEmpty, pending.staticContacts.isEmpty, pending.localEnd.isEmpty,
                  pending.promoted.isEmpty, pending.pairEvents.isEmpty, pending.entry == nil,
                  pending.capture == nil else { return termination }
            if let event = pending.event {
                guard case .transition(_, .spinning, .stationary) = event.type else { return termination }
            }
        }
        let active = ballOrder.compactMap { balls[$0] }.filter { !$0.isPocketed }
        guard !active.isEmpty, active.allSatisfy({ ball in
            (ball.state == .stationary || ball.state == .spinning) &&
            ball.velocity.x == 0 && ball.velocity.y == 0 && ball.velocity.z == 0 &&
            ball.angularVelocity.x == 0 && ball.angularVelocity.z == 0 &&
            ball.angularVelocity.y.isFinite && ball.position.y == surfaceY + BallPhysics.radius
        }) else { return termination }
        do {
            let asset = try PocketGeometryAsset.load()
            guard active.allSatisfy({ ball in
                let point = SIMD3<Double>(Double(ball.position.x), Double(ball.position.y), Double(ball.position.z))
                return !asset.regionsByPocketID.values.contains { $0.contains(point) }
            }) else { return termination }
        } catch {
            return .failed("Spin tail geometry: \(error)")
        }
        let start = currentTime
        var stops: [(name: String, dt: Float)] = []
        for ball in active where ball.state == .spinning {
            stops.append((ball.name, AnalyticalMotion.spinToStationaryTime(angularVelocity: ball.angularVelocity)))
        }
        stops.sort { left, right in
            if left.dt == right.dt { return left.name < right.name }
            return left.dt < right.dt
        }
        guard !stops.isEmpty, stops.allSatisfy({ $0.dt.isFinite && $0.dt >= 0 && (start + $0.dt).isFinite }) else {
            return termination
        }
        // Any retained mixed step now contains only the same analytic spin
        // transitions. Rebuild them from the committed state, never replay it.
        pendingMixedStep = nil
        recordSnapshot()
        for stop in stops {
            let end = start + stop.dt
            for name in ballOrder {
                if let ball = balls[name] { balls[name] = evolvePlanarBall(ball, dt: end - currentTime) }
            }
            currentTime = end
            if spatialTime != nil { spatialTime = Double(end) }
            resolveEvent(PhysicsEvent(type: .transition(ball: stop.name, fromState: .spinning, toState: .stationary),
                                      time: 0, priority: 2))
            recordSnapshot()
        }
        eventCache.clear()
        return .settled
    }

    // Ball states indexed by name
    private var balls: [String: BallState] = [:]

    /// 球名的**插入有序**列表（D-A3 第三梯队：引擎遍历确定性化）。
    /// Swift `Dictionary` 的遍历顺序受每次进程启动的哈希种子随机化影响——同一输入两次运行
    /// 字典遍历顺序可能不同。引擎多处在遍历后做「取最早事件 `candidates.min()`」「按 names 顺序
    /// 逐对推开重叠球」等**对顺序敏感**的操作（min() 在并列时返回首个、separate 顺序影响逐次推位），
    /// 字典随机序会让同一杆每次预测的事件并列裁决/分离顺序漂移（FL-020 残留根因）。改为始终遍历
    /// 本插入有序列表（与 `setBall` 调用顺序一致、跨运行稳定），即可消除该路径的非确定性。
    private var ballOrder: [String] = []

    // Current simulation time
    private(set) var currentTime: Float = 0
    private var planarGeometryFailure: String?
    private var localOwnership=LocalPocketOwnership()
    private var pendingLocalResult:(revision:UInt64,pocketID:String,result:LocalPocketSimulation.Result)?
    private struct SpatialCushionEventKey:Hashable { let ball:String;let time:Double;let cushion:Int }
    private var spatialCushionEventKeys:Set<SpatialCushionEventKey>=[]
    private struct PendingMixedStep {
        let start:Double
        let end:Double
        let predictions:[String:LocalPocketSimulation.Result]
        let staticContacts:[String:[LocalPocketSimulation.Contact]]
        let localEnd:[String:LocalPocketSimulation.State]
        let planarStart:[String:BallState]
        let planarEnd:[String:BallState]
        let promoted:[String:LocalPocketOwnership.Domain]
        let pairEvents:[PhysicsEventType]
        let entry:(name:String,id:String)?
        let event:PhysicsEvent?
        let capture:(name:String,id:String,geometryVersion:String)?
        let collectsPocketedBalls:Bool
        let ballMaterial:SpatialBallContact.MaterialSource
        let staticMaterial:PocketStaticMaterial
        let maxStep:Double
        let restitution:Double
        let friction:Double
        let inputRevision:UInt64
        var revisions:[String:UInt64]
        var emittedStaticCounts:[String:Int] = [:]
    }
    private var pendingMixedStep:PendingMixedStep?
    private var ballInputRevision:UInt64=0
    private(set) var spatialTime:Double?

    enum LocalIntegrationFailure:Error {
        case invalidInput, groupIntegrationPending, geometryMismatch, eventBudget, uncoveredCapture
    }

    struct LocalPlanarContact {
        let localBall:String
        let planarBall:String
        let time:Double
        let normal:SIMD3<Double> // local ball -> planar ball
        let localState:LocalPocketSimulation.State
        let planarState:LocalPocketSimulation.State
    }

    /// Speculative cross-owner CCD. The caller must resolve the earlier planar
    /// event first, then rebuild; these predictions never cross that event.
    func firstLocalPlanarContact(local:[String:LocalPocketSimulation.Result],until:Double) throws -> LocalPlanarContact? {
        typealias V=SIMD3<Double>
        func vector(_ v:SCNVector3)->V { V(Double(v.x),Double(v.y),Double(v.z)) }
        let time=spatialTime ?? Double(currentTime)
        guard until.isFinite,until>time,Float(until-time).isFinite,
              Set(local.keys).isSubset(of:Set(ballOrder)) else { throw LocalIntegrationFailure.invalidInput }
        let owners=Set(local.keys)
        let next=findNextEvent(maxTimeRemaining:Float(until-time),excluding:owners)
        let end=min(until,time+Double(next?.time ?? .infinity))
        guard end>time else { return nil }
        for result in local.values {
            guard result.states.first?.time==time,let last=result.states.last,last.time>=end else {
                throw LocalIntegrationFailure.invalidInput
            }
        }
        var earliest:LocalPlanarContact?
        for name in ballOrder where !owners.contains(name) {
            guard let ball=balls[name],!ball.isPocketed else { continue }
            let start=LocalPocketSimulation.State(time:time,position:vector(ball.position),velocity:vector(ball.velocity),
                omega:vector(ball.angularVelocity))
            let evolved=evolvePlanarBall(ball,dt:Float(end-time))
            let finish=LocalPocketSimulation.State(time:end,position:vector(evolved.position),velocity:vector(evolved.velocity),
                omega:vector(evolved.angularVelocity))
            let span=LocalPocketSimulation.Interval(start:start,duration:end-time,
                acceleration:vector(EngineNumerics.acceleration(for:ball)),angularAcceleration:.zero,end:finish)
            let planar=LocalPocketSimulation.Result(states:[start,finish],contacts:[],maxCorrection:0,rejectedSteps:0,intervals:[span])
            for localName in ballOrder {
                guard let prediction=local[localName],let hit=try LocalPocketSimulation.firstPairContact(prediction,planar,radius:Double(BallPhysics.radius)),
                      hit.time<(earliest?.time ?? .infinity) else { continue }
                var planarState=hit.b
                // Spin decay can finish inside a rolling segment. Query the
                // actual planar equation at impact instead of interpolating it.
                planarState.omega=vector(evolvePlanarBall(ball,dt:Float(hit.time-time)).angularVelocity)
                earliest=LocalPlanarContact(localBall:localName,planarBall:name,time:hit.time,normal:hit.normal,
                    localState:hit.a,planarState:planarState)
            }
        }
        return earliest
    }

    /// W06 integration seam. Explicit opt-in while mixed-group scheduling and
    /// authoritative capture are still under validation; the public App path
    /// is not switched until those requirements are complete.
    func simulateWithLocalPockets(maxTime:Double,maxLocalStep:Double=0.0025,maxEvents:Int=10000) throws {
        typealias V=SIMD3<Double>
        func vector(_ v:SCNVector3)->V { V(Double(v.x),Double(v.y),Double(v.z)) }
        func scene(_ v:V)->SCNVector3 { SCNVector3(Float(v.x),Float(v.y),Float(v.z)) }
        let initialTime=spatialTime ?? Double(currentTime)
        guard maxTime.isFinite,Float(maxTime).isFinite,maxTime>=initialTime,maxLocalStep.isFinite,maxLocalStep>0,maxEvents>0 else {
            throw LocalIntegrationFailure.invalidInput
        }
        // Never silently run independent spatial balls while omitting their
        // contacts. This restriction is removed with the shared-group step.
        guard pendingMixedStep == nil else { throw LocalPocketOwnership.Failure.staleUpdate }
        guard ballOrder.count == 1,let name=ballOrder.first else { throw LocalIntegrationFailure.groupIntegrationPending }
        guard maxTime>initialTime else { return }
        let asset=try PocketGeometryAsset.load()
        guard Set(asset.regionsByPocketID.keys)==Set(tableGeometry.pockets.map(\.id)),
              tableGeometry.pockets.allSatisfy({ pocket in
                  guard let region=asset.regionsByPocketID[pocket.id] else { return false }
                  return region.center.x==Double(pocket.center.x) && region.center.z==Double(pocket.center.z)
              }) else { throw LocalIntegrationFailure.geometryMismatch }
        var time=initialTime,epochs=0
        var solvers:[String:LocalPocketSimulation]=[:]
        func solver(_ id:String) throws -> LocalPocketSimulation {
            if let value=solvers[id] { return value }
            guard let mesh=asset.pockets.first(where:{$0.pocketID==id}) else { throw LocalIntegrationFailure.geometryMismatch }
            let value=LocalPocketSimulation(surfaces:mesh.patches.map{.init(triangle:$0.triangle,restitution:0.3,friction:0.2)},
                radius:Double(BallPhysics.radius),gravity:V(0,-Double(TablePhysics.gravity),0),tolerance:1e-6)
            solvers[id]=value;return value
        }
        func publish(_ state:LocalPocketSimulation.State) {
            guard var ball=balls[name] else { return }
            ball.position=scene(state.position);ball.velocity=scene(state.velocity);ball.angularVelocity=scene(state.omega)
            // Motion phase remains in localOwnership; this compatibility mirror
            // must not be used to evolve or capture the spatial ball.
            ball.state = .sliding;balls[name]=ball
            time=state.time;spatialTime=time;currentTime=Float(time)
        }
        recordSnapshot()
        while time<maxTime {
            epochs+=1
            guard epochs<=maxEvents else { throw LocalIntegrationFailure.eventBudget }
            if let owner=localOwnership.entries[name] {
                guard let pocketID=owner.pocketID,let region=asset.regionsByPocketID[pocketID] else { throw LocalIntegrationFailure.geometryMismatch }
                let local=try solver(pocketID)
                if pendingLocalResult == nil,let returned=try localOwnership.returnToPlanar(ballName:name,pocketID:pocketID,
                    revision:owner.revision,solver:local,region:region,surfaceY:Double(asset.surfaceY)) {
                    publish(returned)
                    var ball=balls[name]!
                    ball.state=EngineNumerics.determineMotionState(ball);balls[name]=ball
                    trajectoryRecorder.recordLocalHandoff(.init(ballName:name,pocketID:pocketID,kind:.returned,state:returned))
                    eventCache.clear();recordSnapshot();continue
                }
                let dt=maxLocalStep
                var result:LocalPocketSimulation.Result
                if let pending=pendingLocalResult {
                    guard pending.revision==owner.revision,pending.pocketID==owner.pocketID else {
                        throw LocalPocketOwnership.Failure.staleUpdate
                    }
                    result=pending.result
                } else {
                    do { result=try local.run(from:owner.state,duration:dt,maxStep:maxLocalStep) }
                    catch {
                        #if DEBUG
                        print("[W06 engine local failure] pocket=\(String(describing: owner.pocketID)) state=\(owner.state) dt=\(dt) error=\(error)")
                        #endif
                        throw error
                    }
                    // Cut the speculative local path at its first outgoing
                    // boundary. The next iteration checks actual support.
                    var crossing:Double?
                    for span in result.intervals {
                        if let t=region.firstCrossing(position:span.start.position,velocity:span.start.velocity,
                            acceleration:span.acceleration,horizon:span.duration,direction:.leaving) {
                            let absolute=span.start.time+t
                            if absolute>time { crossing=absolute;break }
                        }
                    }
                    if let crossing,crossing<time+dt {
                        result=try local.run(from:owner.state,duration:crossing-time,maxStep:maxLocalStep)
                    }
                }
                guard let predictedEnd=result.states.last else { throw LocalIntegrationFailure.eventBudget }
                let acceptedTime=min(predictedEnd.time,maxTime)
                var accepted:[LocalPocketSimulation.Interval]=[]
                for span in result.intervals {
                    let begin=max(time,span.start.time),end=min(acceptedTime,span.end.time)
                    guard end>begin,let start=span.sample(at:begin),let finish=span.sample(at:end) else { continue }
                    accepted.append(.init(start:start,duration:end-begin,acceleration:span.acceleration,
                        angularAcceleration:span.angularAcceleration,end:finish))
                }
                guard let end=accepted.last?.end,end.time>time else { throw LocalIntegrationFailure.eventBudget }
                try localOwnership.commit(states:[name:end],revisions:[name:owner.revision])
                if acceptedTime<predictedEnd.time {
                    pendingLocalResult=(localOwnership.entries[name]!.revision,pocketID,result)
                } else { pendingLocalResult=nil }
                trajectoryRecorder.recordLocalIntervals(ballName:name,intervals:accepted)
                publish(end);recordSnapshot();continue
            }
            guard let ball=balls[name],!ball.isPocketed else { break }
            let remaining=maxTime-time
            let acceleration=EngineNumerics.acceleration(for:ball)
            let p=vector(ball.position),v=vector(ball.velocity),a=vector(acceleration)
            var entry:(id:String,dt:Double)?
            for mesh in asset.pockets {
                let region=asset.regionsByPocketID[mesh.pocketID]!
                let departure=region.firstCrossing(position:p,velocity:v,acceleration:a,horizon:remaining,direction:.leaving)
                let crossing=region.contains(p) && departure != 0 ? 0 :
                    region.firstCrossing(position:p,velocity:v,acceleration:a,horizon:remaining,direction:.entering)
                if let crossing,crossing<=remaining,crossing<(entry?.dt ?? .infinity) { entry=(mesh.pocketID,crossing) }
            }
            if entry == nil && ball.state == .stationary { break }
            eventCache.clear()
            let event=findNextEvent(maxTimeRemaining:Float(remaining),excluding:Set(localOwnership.entries.keys))
            let enter=entry.map{$0.dt<=Double(event?.time ?? .infinity)} ?? false
            let dt=enter ? entry!.dt : min(remaining,Double(event?.time ?? .infinity))
            if dt>0 { balls[name]=evolvePlanarBall(ball,dt:Float(dt));time+=dt;currentTime=Float(time);spatialTime=time }
            if enter,let entry {
                let evolved=balls[name]!
                let state=LocalPocketSimulation.State(time:time,position:p+v*dt+a*(0.5*dt*dt),
                    velocity:vector(evolved.velocity),omega:vector(evolved.angularVelocity))
                try localOwnership.enter(ballName:name,pocketID:entry.id,state:state)
                trajectoryRecorder.recordLocalHandoff(.init(ballName:name,pocketID:entry.id,kind:.entered,state:state))
                publish(state)
            } else if let event,Double(event.time)<=dt {
                if case .pocket=event.type { throw LocalIntegrationFailure.uncoveredCapture }
                resolveEvent(event)
            }
            recordSnapshot()
        }
        spatialTime=time;currentTime=Float(time)
    }

    /// Mixed-group validation entry. Contact coefficients are explicit until
    /// the spatial material contract is calibrated for production rollout.
    /// Constraint normals point B -> A. Match the cross-owner event contract:
    /// resting or separating support is not a new rule-level collision.
    static func spatialImpactEvents(names:[String],incoming:[LocalPocketSimulation.State],
                                    constraints:[SpatialBallContact.Constraint])->[PhysicsEventType] {
        constraints.compactMap { c in
            guard let b=c.b else { return nil }
            let relative=incoming[c.a].velocity-incoming[b].velocity
            let closing=relative.x*c.normal.x+relative.y*c.normal.y+relative.z*c.normal.z
            guard closing<0 else { return nil }
            return .ballBall(ballA:names[c.a],ballB:names[b])
        }
    }

    @discardableResult
    func simulateMixedWithLocalPockets(maxTime:Double,maxStep:Double=0.0025,
                                      pairRestitution:Double,pairFriction:Double,maxEvents:Int=100000,
                                      includesExterior:Bool=false,
                                      collectsPocketedBalls:Bool=false,
                                      ballMaterial:SpatialBallContact.MaterialSource = .supplied,
                                      staticMaterial:PocketStaticMaterial = .prototype,
                                      earlyStopBallNames:Set<String>? = nil,
                                      stopAfterContactBetween:(String,String)? = nil,
                                      maxResolvedEvents:Int? = nil,
                                      rejectCushionBeforeAnyContactFor:String? = nil) throws -> Termination {
        // Experimental spatial contacts do not yet carry the planar audio facts contract.
        trajectoryRecorder.hasContactSoundFacts = false
        typealias V=SIMD3<Double>
        typealias State=LocalPocketSimulation.State
        func v(_ x:SCNVector3)->V { V(Double(x.x),Double(x.y),Double(x.z)) }
        func scn(_ x:V)->SCNVector3 { SCNVector3(Float(x.x),Float(x.y),Float(x.z)) }
        func length(_ x:V)->Double { sqrt(x.x*x.x+x.y*x.y+x.z*x.z) }
        var time=spatialTime ?? Double(currentTime)
        guard maxTime.isFinite,maxTime>=time,Float(maxTime).isFinite,maxStep.isFinite,maxStep>0,maxEvents>0,
              pairRestitution.isFinite,(0...1).contains(pairRestitution),pairFriction.isFinite,pairFriction>=0,
              pendingLocalResult == nil,(maxResolvedEvents ?? 0)>=0 else { throw LocalIntegrationFailure.invalidInput }
        guard time<maxTime else { return .timeLimit }
        let asset=try PocketGeometryAsset.load(),radius=Double(BallPhysics.radius)
        let surfaceRoles=try asset.surfaceRoles()
        let collection=collectsPocketedBalls ? try asset.captureBoundaries() : [:]
        guard Set(asset.regionsByPocketID.keys)==Set(tableGeometry.pockets.map(\.id)),
              tableGeometry.pockets.allSatisfy({p in
                  guard let r=asset.regionsByPocketID[p.id] else { return false }
                  return r.center.x==Double(p.center.x) && r.center.z==Double(p.center.z)
              }) else { throw LocalIntegrationFailure.geometryMismatch }
        let solver = try includesExterior
            ? SpatialPracticeGeometry.solver(asset:asset,material:staticMaterial,ballMaterial:ballMaterial)
            : asset.localSimulation(material:staticMaterial,ballMaterial:ballMaterial)
        func state(_ ball:BallState,at t:Double)->State {
            .init(time:t,position:v(ball.position),velocity:v(ball.velocity),omega:v(ball.angularVelocity))
        }
        func mirror(_ name:String,_ s:State) {
            var ball=balls[name]!
            ball.position=scn(s.position);ball.velocity=scn(s.velocity);ball.angularVelocity=scn(s.omega)
            ball.state = .sliding;balls[name]=ball
        }
        if pendingMixedStep == nil {
            for name in ballOrder where localOwnership.entries[name] == nil {
                guard let ball=balls[name],!ball.isPocketed else { continue }
                let heightError=abs(Double(ball.position.y)-(Double(asset.surfaceY)+radius))
                if ball.velocity.y != 0 || heightError>4*solver.tolerance {
                    let initial=state(ball,at:time)
                    try localOwnership.enter(ballName:name,domain:.airborne,state:initial)
                    trajectoryRecorder.recordLocalHandoff(.init(ballName:name,domain:.airborne,kind:.entered,state:initial))
                }
            }
        }
        func affected(_ type:PhysicsEventType)->Set<String> {
            switch type {
            case .ballBall(let a,let b): return [a,b]
            case .ballCushion(let ball,_,_),.transition(let ball,_,_),.pocket(let ball,_): return [ball]
            }
        }
        var termination:Termination = .timeLimit
        let firstResolvedEvent=resolvedEvents.count
        var epochs=0
        var phaseClock=MixedLoopPhaseClock()
        defer { phaseClock.flush() }
        recordSnapshot()
        while time<maxTime {
            if includesExterior,pendingMixedStep == nil {
                let exits=ballOrder.filter { name in
                    guard let ball=balls[name],!ball.isPocketed else { return false }
                    return !SpatialPracticeGeometry.contains(localOwnership.entries[name]?.state.position ?? v(ball.position))
                }
                for name in exits {
                    guard let ball=balls[name] else { continue }
                    let boundary=SpatialPracticeGeometry.exitState(trajectoryRecorder.localIntervalsByBallName[name] ?? [],fallback:state(ball,at:time))
                    trajectoryRecorder.recordSpatialDomainExit(ballName:name,state:boundary)
                    localOwnership.leaveSpatialDomain(ballName:name)
                    balls.removeValue(forKey:name);ballOrder.removeAll { $0 == name }
                    ballInputRevision+=1;eventCache.clear()
                }
                if !exits.isEmpty,balls.values.allSatisfy({ $0.isPocketed || $0.state == .stationary }) && localOwnership.entries.isEmpty {
                    termination = .settled;break
                }
            }
            if predictionCancellationRequested?() == true { termination = .cancelled; break }
            if rejectsDirectCandidate(cue: rejectCushionBeforeAnyContactFor) {
                termination = .candidateRejected; break
            }
            if let limit=maxResolvedEvents,resolvedEvents.count-firstResolvedEvent>=limit {
                termination = .eventLimit;break
            }
            let tSettle=MixedLoopPhaseClock.now()
            let allLocallySettled = pendingMixedStep == nil && !localOwnership.entries.isEmpty &&
               ballOrder.allSatisfy({ name in
                   guard let ball=balls[name],!ball.isPocketed else { return true }
                   if let owner=localOwnership.entries[name] {
                       // Friction can leave sub-roundoff residuals instead of
                       // exact zero. Compare rim speed in the same units as v.
                       let roundoff=64*Double.ulpOfOne
                       guard length(owner.state.velocity)<=roundoff, length(owner.state.omega)*radius<=roundoff else { return false }
                       if solver.planarSupport(from:owner.state,surfaceY:Double(asset.surfaceY)) != nil { return true }
                       // A pocket lip can support static moment balance without
                       // being a horizontal bed. Require an accepted equilibrium
                       // interval, not merely an instant of zero velocity.
                       guard let span=trajectoryRecorder.localIntervalsByBallName[name]?.last,
                             span.end.time==owner.state.time,span.end.position==owner.state.position,
                             span.duration>0 else { return false }
                       let accelerationRoundoff=roundoff*max(1,Double(TablePhysics.gravity))
                       return length(span.start.velocity)<=roundoff && length(span.start.omega)*radius<=roundoff &&
                           length(span.acceleration)<=accelerationRoundoff &&
                           length(span.angularAcceleration)*radius<=accelerationRoundoff &&
                           length(span.end.position-span.start.position)<=roundoff*max(1,length(span.end.position))
                   }
                   return ball.state == .stationary &&
                       !asset.regionsByPocketID.values.contains(where:{$0.contains(v(ball.position))})
               })
            phaseClock.add(.settleCheck,since:tSettle)
            if allLocallySettled {
                var resting:[String:State]=[:],revisions:[String:UInt64]=[:]
                for (name,owner) in localOwnership.entries {
                    var stopped=owner.state
                    stopped.velocity = .zero;stopped.omega = .zero
                    resting[name]=stopped;revisions[name]=owner.revision
                    mirror(name,stopped);balls[name]!.state = .stationary
                }
                try localOwnership.commit(states:resting,revisions:revisions)
                recordSnapshot()
                termination = .settled;break
            }
            // The planar range proof omits gravitational potential energy.
            // Reuse it only after all active spatial owners have returned.
            if let interest=earlyStopBallNames,pendingMixedStep == nil,localOwnership.entries.isEmpty,
               balls.values.allSatisfy({ball in ball.isPocketed ||
                   (ball.position.y==asset.surfaceY+BallPhysics.radius && ball.velocity.y==0 &&
                    !asset.regionsByPocketID.values.contains(where:{$0.contains(v(ball.position))}))}),
               canEarlyStop(interest:interest) { termination = .interestResolved; break }
            let acceptedEventStart=resolvedEvents.count
            epochs+=1
            guard epochs<=maxEvents else { throw LocalIntegrationFailure.eventBudget }
            if let pending=pendingMixedStep {
                let tCommit=MixedLoopPhaseClock.now()
                phaseClock.tick(.commitEpochs)
                defer { phaseClock.add(.commit,since:tCommit) }
                guard pending.inputRevision==ballInputRevision,pending.maxStep==maxStep,
                      pending.collectsPocketedBalls==collectsPocketedBalls,
                      pending.ballMaterial==ballMaterial,
                      pending.staticMaterial==staticMaterial,
                      pending.restitution==pairRestitution,pending.friction==pairFriction,
                      pending.revisions.allSatisfy({localOwnership.entries[$0.key]?.revision==$0.value}) else {
                    throw LocalPocketOwnership.Failure.staleUpdate
                }
                let stop=min(maxTime,pending.end),complete=stop==pending.end
                var localEnd:[String:State]=[:]
                if complete { localEnd=pending.localEnd }
                else {
                    for (name,result) in pending.predictions {
                        guard let span=result.intervals.first(where:{$0.start.time<=stop && $0.end.time>=stop}),
                              let s=span.sample(at:stop) else { throw LocalIntegrationFailure.invalidInput }
                        localEnd[name]=s
                    }
                }
                var updated=localOwnership
                if complete {
                    for name in ballOrder {
                        if let id=pending.promoted[name],let s=localEnd[name] {
                            try updated.enter(ballName:name,domain:id,state:s)
                        }
                    }
                }
                if !localEnd.isEmpty {
                    let revisions=Dictionary(uniqueKeysWithValues:localEnd.keys.map{($0,updated.entries[$0]!.revision)})
                    try updated.commit(states:localEnd,revisions:revisions)
                }
                localOwnership=updated
                for (name,start) in pending.planarStart {
                    balls[name]=complete ? pending.planarEnd[name]! : evolvePlanarBall(start,dt:Float(stop-pending.start))
                }
                for name in ballOrder {
                    guard let end=localEnd[name] else { continue }
                    if complete,let id=pending.promoted[name] {
                        trajectoryRecorder.recordLocalHandoff(.init(ballName:name,domain:id,kind:.entered,state:end))
                    }
                    if let result=pending.predictions[name] {
                        var accepted:[LocalPocketSimulation.Interval]=[]
                        for span in result.intervals {
                            let begin=max(time,span.start.time),finish=min(stop,span.end.time)
                            guard finish>begin,let a=span.sample(at:begin),let b=span.sample(at:finish) else { continue }
                            accepted.append(.init(start:a,duration:finish-begin,acceleration:span.acceleration,
                                angularAcceleration:span.angularAcceleration,end:finish==stop ? end:b))
                        }
                        trajectoryRecorder.recordLocalIntervals(ballName:name,intervals:accepted)
                    }
                    mirror(name,end)
                }
                var emitted=pending.emittedStaticCounts
                var contacts:[TrajectoryRecorder.LocalStaticContact]=[]
                for name in ballOrder {
                    guard let source=pending.staticContacts[name] else { continue }
                    let begin=emitted[name,default:0]
                    var count=begin
                    for contact in source.dropFirst(begin) {
                        guard contact.time<=stop else { break }
                        contacts.append(.init(ballName:name,geometryID:"table-contact-geometry",contact:contact));count+=1
                    }
                    emitted[name]=count
                }
                for contact in contacts.sorted(by:{$0.contact.time<$1.contact.time}) {
                    trajectoryRecorder.recordLocalStaticContact(contact)
                    guard surfaceRoles.indices.contains(contact.contact.surface),
                          surfaceRoles[contact.contact.surface] == .cushion else { continue }
                    let t=contact.contact.time,name=contact.ballName,n=contact.contact.normal
                    let horizontal=sqrt(n.x*n.x+n.z*n.z)
                    guard horizontal>0 else { continue }
                    let sample=pending.predictions[name]?.intervals.last(where:{$0.start.time<=t && $0.end.time>=t})?.sample(at:t,beforeEndpoint:true)
                    // Newly promoted neighbours have no earlier local path.
                    let state=sample ?? pending.localEnd[name]
                    guard let state,state.time==t,
                          let cushion=tableGeometry.nearestCushionIndex(to:state.position-n*radius) else {
                        throw LocalIntegrationFailure.invalidInput
                    }
                    if spatialCushionEventKeys.insert(.init(ball:name,time:t,cushion:cushion)).inserted {
                        resolvedEvents.append(.ballCushion(ball:name,cushionIndex:cushion,normal:SCNVector3(Float(n.x/horizontal),0,Float(n.z/horizontal))))
                        resolvedEventTimes.append(Float(t))
                    }
                }
                time=stop;spatialTime=time;currentTime=Float(time);eventCache.clear()
                if complete {
                    pendingMixedStep=nil
                    for event in pending.pairEvents {
                        resolvedEvents.append(event);resolvedEventTimes.append(Float(time))
                        if firstBallBallCollisionTime == nil { firstBallBallCollisionTime=Float(time) }
                    }
                    if let entry=pending.entry {
                        let s=state(balls[entry.name]!,at:time)
                        try localOwnership.enter(ballName:entry.name,pocketID:entry.id,state:s)
                        trajectoryRecorder.recordLocalHandoff(.init(ballName:entry.name,pocketID:entry.id,kind:.entered,state:s))
                    }
                    if let event=pending.event {
                        if case .pocket=event.type { throw LocalIntegrationFailure.uncoveredCapture }
                        resolveEvent(event)
                    }
                    if let capture=pending.capture {
                        guard let owner=localOwnership.entries[capture.name] else { throw LocalIntegrationFailure.invalidInput }
                        let end=try localOwnership.completeCapture(ballName:capture.name,pocketID:capture.id,revision:owner.revision)
                        try trajectoryRecorder.recordConfirmedCapture(.init(ballName:capture.name,pocketID:capture.id,
                            geometryVersion:capture.geometryVersion,state:end))
                        guard let boundary=collection[capture.id] else { throw LocalIntegrationFailure.geometryMismatch }
                        let tail=try PocketCollectionTail(start:end,restingCenterY:boundary.restingCenterY,
                                                          gravity:Double(TablePhysics.gravity))
                        try trajectoryRecorder.recordCollectionTail(ballName:capture.name,tail:tail)
                        balls[capture.name]!.state = .pocketed
                        balls[capture.name]!.velocity=SCNVector3Zero
                        balls[capture.name]!.angularVelocity=SCNVector3Zero
                        resolvedEvents.append(.pocket(ball:capture.name,pocketId:capture.id))
                        resolvedEventTimes.append(Float(time))
                    }
                } else {
                    var remaining=pending
                    remaining.emittedStaticCounts=emitted
                    remaining.revisions=Dictionary(uniqueKeysWithValues:localOwnership.entries.map{($0.key,$0.value.revision)})
                    pendingMixedStep=remaining
                }
                recordSnapshot()
                if resolvedEvents.dropFirst(acceptedEventStart).contains(where:{
                    isContactStopEvent($0,pair:stopAfterContactBetween)
                }) { termination = .contactResolved; break }
                continue
            }
            // A supported ball may return only after leaving its region and
            // separating from the spatial contact group.
            let tReturn=MixedLoopPhaseClock.now()
            var returnedToPlanar=false
            for name in ballOrder {
                guard let owner=localOwnership.entries[name] else { continue }
                let touching=localOwnership.entries.contains { other in
                    other.key != name && length(other.value.state.position-owner.state.position)<=2*radius+4*solver.tolerance
                }
                guard !touching else { continue }
                let returned:State?
                switch owner.domain {
                case .airborne:
                    returned=try localOwnership.returnAirborneToPlanar(ballName:name,revision:owner.revision,
                        solver:solver,surfaceY:Double(asset.surfaceY))
                case .pocket(let id):
                    guard let region=asset.regionsByPocketID[id] else { throw LocalIntegrationFailure.geometryMismatch }
                    returned=try localOwnership.returnToPlanar(ballName:name,pocketID:id,
                        revision:owner.revision,solver:solver,region:region,surfaceY:Double(asset.surfaceY))
                }
                if let returned {
                    mirror(name,returned);balls[name]!.state=EngineNumerics.determineMotionState(balls[name]!)
                    trajectoryRecorder.recordLocalHandoff(.init(ballName:name,domain:owner.domain,kind:.returned,state:returned))
                    returnedToPlanar=true
                }
            }
            // Spatial practice must publish the new analytical motion owner at
            // the handoff time. The preceding local mirror is tagged sliding;
            // evolving that stale frame with zero slip freezes a rolling ball
            // until the next event. Legacy planar/pocket recorders are unchanged.
            if includesExterior && returnedToPlanar { recordSnapshot() }
            phaseClock.add(.returnCheck,since:tReturn)
            eventCache.clear()
            let owners=Set(localOwnership.entries.keys)
            phaseClock.tick(owners.isEmpty ? .epochsNoLocalOwner : .epochsLocalOwnerActive)
            // Local integration needs small steps only while a local owner is
            // active. Else retain the existing planar motion budget; the exact
            // region crossing below still interrupts before pocket takeover.
            let tPlanar=MixedLoopPhaseClock.now()
            let planarCap=EngineNumerics.adaptiveEvolveCap(balls:getAllBalls(),
                minX:tableBounds.minX,maxX:tableBounds.maxX,
                minZ:tableBounds.minZ,maxZ:tableBounds.maxZ,pockets:tableGeometry.pockets)
            let stepCap=owners.isEmpty ? Double(planarCap) : maxStep
            let event=findNextEvent(maxTimeRemaining:Float(stepCap),excluding:owners)
            phaseClock.add(owners.isEmpty ? .planarEventsIdle : .planarEventsLocalActive,since:tPlanar)
            var horizon=min(stepCap,Double(event?.time ?? .infinity))
            var entry:(name:String,id:String,dt:Double)?
            let tRegion=MixedLoopPhaseClock.now()
            for name in ballOrder where !owners.contains(name) {
                guard let ball=balls[name],!ball.isPocketed else { continue }
                let p=v(ball.position),velocity=v(ball.velocity),a=v(EngineNumerics.acceleration(for:ball))
                for mesh in asset.pockets {
                    let region=asset.regionsByPocketID[mesh.pocketID]!
                    let departure=region.firstCrossing(position:p,velocity:velocity,acceleration:a,horizon:horizon,direction:.leaving)
                    let dt=region.contains(p) && departure != 0 ? 0 : region.firstCrossing(position:p,velocity:velocity,
                        acceleration:a,horizon:horizon,direction:.entering)
                    if let dt,dt<(entry?.dt ?? .infinity) { entry=(name,mesh.pocketID,dt) }
                }
            }
            phaseClock.add(.regionScan,since:tRegion)
            if let entry { horizon=min(horizon,entry.dt) }
            if horizon==0 {
                if let entry,entry.dt==0 {
                    let s=state(balls[entry.name]!,at:time)
                    try localOwnership.enter(ballName:entry.name,pocketID:entry.id,state:s)
                    trajectoryRecorder.recordLocalHandoff(.init(ballName:entry.name,pocketID:entry.id,kind:.entered,state:s))
                }
                if let event,event.time==0,affected(event.type).isDisjoint(with:Set(localOwnership.entries.keys)) {
                    if case .pocket=event.type { throw LocalIntegrationFailure.uncoveredCapture }
                    resolveEvent(event)
                }
                recordSnapshot()
                if resolvedEvents.dropFirst(acceptedEventStart).contains(where:{
                    isContactStopEvent($0,pair:stopAfterContactBetween)
                }) { termination = .contactResolved; break }
                continue
            }
            if owners.isEmpty && entry == nil && balls.values.allSatisfy({$0.isPocketed || $0.state == .stationary}) { termination = .settled; break }
            if !owners.isEmpty { horizon=min(horizon,maxStep) }
            let names=ballOrder.filter{owners.contains($0)}
            var predictions:[String:LocalPocketSimulation.Result]=[:]
            var localEnd:[String:State]=[:]
            var pairEvents:[PhysicsEventType]=[]
            var stop=time+horizon
            let tLocal=MixedLoopPhaseClock.now()
            if !names.isEmpty {
                let start=names.map{localOwnership.entries[$0]!.state}
                let trial=try solver.advanceTogether(from:start,duration:horizon,maxStep:maxStep,
                                                     pairRestitution:pairRestitution,pairFriction:pairFriction)
                stop=trial.time
                if !trial.constraints.isEmpty {
                    let incoming=try names.indices.map { i -> State in
                        if trial.time==start[i].time { return start[i] }
                        guard let span=trial.intervals[i].last(where:{$0.start.time<=trial.time && $0.end.time>=trial.time}),
                              let state=span.sample(at:trial.time,beforeEndpoint:true) else {
                            throw LocalIntegrationFailure.invalidInput
                        }
                        return state
                    }
                    pairEvents=Self.spatialImpactEvents(names:names,incoming:incoming,constraints:trial.constraints)
                }
                for i in names.indices {
                    predictions[names[i]] = .init(states:[start[i],trial.states[i]],contacts:trial.staticContacts[i],maxCorrection:0,
                                                   rejectedSteps:trial.rejectedTrials,intervals:trial.intervals[i])
                    localEnd[names[i]]=trial.states[i]
                }
            }
            phaseClock.add(.localAdvance,since:tLocal)
            var capture:(name:String,id:String,geometryVersion:String,time:Double)?
            let tCapture=MixedLoopPhaseClock.now()
            if collectsPocketedBalls {
                for name in names {
                    guard let owner=localOwnership.entries[name],let prediction=predictions[name] else { continue }
                    let pocketIDs=owner.pocketID.map{[$0]} ?? tableGeometry.pockets.map(\.id)
                    for pocketID in pocketIDs {
                    guard let boundary=collection[pocketID] else { continue }
                    for span in prediction.intervals {
                        guard let candidate=boundary.firstCandidate(in:span),candidate.time<=stop,
                              candidate.time<(capture?.time ?? .infinity) else { continue }
                        var others:[State]=[]
                        for other in ballOrder where other != name && !(balls[other]?.isPocketed ?? true) {
                            if let path=predictions[other] {
                                guard let interval=path.intervals.first(where:{$0.start.time<=candidate.time && $0.end.time>=candidate.time}),
                                      let sampled=interval.sample(at:candidate.time) else { throw LocalIntegrationFailure.invalidInput }
                                others.append(sampled)
                            } else {
                                others.append(state(evolvePlanarBall(balls[other]!,dt:Float(candidate.time-time)),at:candidate.time))
                            }
                        }
                        if boundary.isClearOfActiveBalls(candidate,others:others,positionUncertainty:4*solver.tolerance) {
                            capture=(name,pocketID,boundary.geometryVersion,candidate.time)
                        }
                    }
                    }
                }
                if let capture,capture.time<stop {
                    stop=capture.time;pairEvents=[]
                    for name in names {
                        guard let interval=predictions[name]!.intervals.first(where:{$0.start.time<=stop && $0.end.time>=stop}),
                              let sampled=interval.sample(at:stop) else { throw LocalIntegrationFailure.invalidInput }
                        localEnd[name]=sampled
                    }
                }
            }
            phaseClock.add(.captureScan,since:tCapture)
            let tCross=MixedLoopPhaseClock.now()
            let cross=stop>time && !names.isEmpty ? try firstLocalPlanarContact(local:predictions,until:stop) : nil
            phaseClock.add(.crossDetect,since:tCross)
            if let cross { stop=cross.time;capture=nil }
            let startTime=time
            let dt=stop-time
            let tBook=MixedLoopPhaseClock.now()
            var evolved:[String:BallState]=[:]
            for name in ballOrder where !owners.contains(name) {
                evolved[name]=evolvePlanarBall(balls[name]!,dt:Float(dt))
            }
            phaseClock.add(.bookkeeping,since:tBook)
            var promoted:[String:LocalPocketOwnership.Domain]=[:]
            var promotedContacts:[String:[LocalPocketSimulation.Contact]]=[:]
            let tGroup=MixedLoopPhaseClock.now()
            if let cross {
                var group=names,states:[State]=[],accelerations:[V]=[]
                for name in names {
                    guard let span=predictions[name]!.intervals.first(where:{$0.start.time<=stop && $0.end.time>=stop}),
                          let s=span.sample(at:stop,beforeEndpoint:true) else { throw LocalIntegrationFailure.invalidInput }
                    states.append(s);accelerations.append(span.acceleration)
                }
                // Transitive touching neighbours join the same impulse solve.
                // Full-table geometry supplies their support outside the pocket.
                var i=0
                while i<group.count {
                    for name in ballOrder where !group.contains(name) && !(evolved[name]?.isPocketed ?? true) {
                        var s=state(evolved[name]!,at:stop)
                        if name==cross.planarBall { s=cross.planarState }
                        let rounding=64*Double.ulpOfOne*max(1,length(s.position),length(states[i].position))
                        if name==cross.planarBall || length(s.position-states[i].position)<=2*radius+rounding {
                            let id=name==cross.planarBall ? localOwnership.entries[cross.localBall]!.domain :
                                (localOwnership.entries[group[i]]?.domain ?? promoted[group[i]]!)
                            promoted[name]=id;group.append(name);states.append(s)
                            accelerations.append(v(EngineNumerics.acceleration(for:balls[name]!)))
                        }
                    }
                    i+=1
                }
                let response=try solver.resolveContactGroup(states,accelerations:accelerations,
                    pairRestitution:pairRestitution,pairFriction:pairFriction)
                pairEvents=Self.spatialImpactEvents(names:group,incoming:states,constraints:response.constraints)
                for i in group.indices {
                    let name=group[i]
                    localEnd[name]=response.states[i]
                    if let prediction=predictions[name] {
                        predictions[name] = .init(states:prediction.states,
                            contacts:prediction.contacts.filter{$0.time<stop}+response.staticContacts[i],
                            maxCorrection:prediction.maxCorrection,rejectedSteps:prediction.rejectedSteps,intervals:prediction.intervals)
                    } else { promotedContacts[name]=response.staticContacts[i] }
                }
            }
            phaseClock.add(.contactGroup,since:tGroup)
            let tPending=MixedLoopPhaseClock.now()
            defer { phaseClock.add(.bookkeeping,since:tPending) }
            let dueEntry:(name:String,id:String)? = cross == nil && entry.map({stop==startTime+$0.dt}) == true
                ? (entry!.name,entry!.id) : nil
            var finalOwners=owners.union(promoted.keys)
            if let dueEntry { finalOwners.insert(dueEntry.name) }
            // Independent events remain due even when a different ball enters
            // local ownership or collides at this same absolute instant.
            let dueEvent:PhysicsEvent? = event.flatMap { candidate in
                stop==startTime+Double(candidate.time) && affected(candidate.type).isDisjoint(with:finalOwners) ? candidate:nil
            }
            pendingMixedStep=PendingMixedStep(start:startTime,end:stop,predictions:predictions,
                staticContacts:predictions.mapValues(\.contacts).merging(promotedContacts,uniquingKeysWith:{$1}),localEnd:localEnd,
                planarStart:Dictionary(uniqueKeysWithValues:ballOrder.filter{!owners.contains($0)}.map{($0,balls[$0]!)}),
                planarEnd:evolved,promoted:promoted,pairEvents:pairEvents,entry:dueEntry,event:dueEvent,
                capture:capture.map{($0.name,$0.id,$0.geometryVersion)},collectsPocketedBalls:collectsPocketedBalls,
                ballMaterial:ballMaterial,
                staticMaterial:staticMaterial,
                maxStep:maxStep,restitution:pairRestitution,friction:pairFriction,inputRevision:ballInputRevision,
                revisions:Dictionary(uniqueKeysWithValues:localOwnership.entries.map{($0.key,$0.value.revision)}))

        }
        spatialTime=time;currentTime=Float(time)
        return termination
    }

    // Table geometry bounds
    private let tableBounds: (minX: Float, maxX: Float, minZ: Float, maxZ: Float)

    // Event cache
    private let eventCache = EventCache()

    // Trajectory recorder
    private let trajectoryRecorder: TrajectoryRecorder = {
        let recorder = TrajectoryRecorder()
        recorder.hasContactSoundFacts = true
        return recorder
    }()

    // Table geometry for collision detection
    private let tableGeometry: TableGeometry

    // Resolved events history (for game rules and audio)
    private(set) var resolvedEvents: [PhysicsEventType] = []

    /// 每个 resolvedEvent 对应的绝对模拟时间（与 resolvedEvents 等长，下标一一对应）
    private(set) var resolvedEventTimes: [Float] = []

    /// 首次球-球碰撞的模拟时间（用于相机延迟切换观察视角）
    private(set) var firstBallBallCollisionTime: Float?

    /// Initialize engine with table geometry
    init(tableGeometry: TableGeometry) {
        self.tableGeometry = tableGeometry

        // Calculate table bounds from inner dimensions
        let halfLength = TablePhysics.innerLength / 2
        let halfWidth = TablePhysics.innerWidth / 2

        tableBounds = (
            minX: -halfLength,
            maxX: halfLength,
            minZ: -halfWidth,
            maxZ: halfWidth
        )
    }

    /// Begin a fresh simulation at an existing shot's absolute clock.
    /// This restores time only; callers must supply validated supported ball
    /// states and retain the preceding spatial records separately.
    convenience init(tableGeometry: TableGeometry, startingAt time: Double) throws {
        guard time.isFinite, time >= 0, Float(time).isFinite else {
            throw LocalIntegrationFailure.invalidInput
        }
        self.init(tableGeometry: tableGeometry)
        currentTime = Float(time)
        spatialTime = time
    }

    /// Add or update a ball state
    func setBall(_ ball: BallState) {
        ballInputRevision+=1
        if balls[ball.name] == nil { ballOrder.append(ball.name) }
        balls[ball.name] = ball
    }

    /// Get ball state by name
    func getBall(_ name: String) -> BallState? {
        return balls[name]
    }

    /// Get all ball states（按插入有序返回，确定性）
    func getAllBalls() -> [BallState] {
        return ballOrder.compactMap { balls[$0] }
    }

    /// Run simulation until maxEvents or maxTime is reached.
    /// - Parameter highFidelityBounds: 仅**展示用最终模拟**置 true → 启用近库自适应子步（ADR-P10-07），
    ///   让贴墙帧足够密、回放轨迹不外推穿墙。求解器的数十次短模拟保持 false（用固定 `maxEvolveStep`
    ///   粗步，避免把每杆求解拖慢一个数量级）——其只需结果（进/吃库/方向），且引擎级方向兜底/settle
    ///   收袋（见 `enforceTableBounds`，**始终生效**）已保证结果正确性（球不会停在台外）。
    /// - Parameter earlyStopBallNames: 反解搜索早停（B1，性能优化方案）：非 nil 时，当这些「兴趣球」
    ///   全部落袋/停稳，且其余仍在运动的球按**能量上界行程**（含碰撞链式接力）不可能再触及任何兴趣球
    ///   时提前结束模拟。保守判据 ⇒ **兴趣球的终态与不早停逐位一致**；代价是其余球的末位可能停在
    ///   「仍在滚动」的中间帧（走位反解不消费它们）。展示用最终模拟必须保持 nil。
    /// - Parameter stopAfterContactBetween: 瞄准评分专用早停（B1）：非 nil 时，两球间**首次碰撞**
    ///   解算并记帧后立即结束。瞄准评分只消费「碰前事件 + 碰后第一帧方向」——碰撞发生 ⇒ 之后的
    ///   演进对评分零贡献，直接截断；碰撞不发生 ⇒ 永不触发，回退整程模拟。评分值与整程逐位一致。
    @discardableResult
    func simulate(maxEvents: Int = 1000, maxTime: Float = 10.0, highFidelityBounds: Bool = false,
                  earlyStopBallNames: Set<String>? = nil,
                  stopAfterContactBetween: (String, String)? = nil,
                  rejectCushionBeforeAnyContactFor: String? = nil) -> Termination {
        trajectoryRecorder.hasPlanarAnalysisFacts = true
        PerformanceProfiler.begin(ProfilerLabel.simulate)
        defer { PerformanceProfiler.end(ProfilerLabel.simulate) }

        if predictionCancellationRequested?() == true { return .cancelled }

        for ball in getAllBalls() where !ball.isPocketed {
            let budget = 8 * max(ball.position.x.ulp, ball.position.z.ulp)
            if EngineNumerics.planarIntrusions(position: ball.position, geometry: tableGeometry).contains(where: { $0.depth > budget }) {
                return .failed("Initial ball intersects finite cushion: \(ball.name)")
            }
        }
        // Run a more thorough initial separation before the first event search.
        // A single pass of 6 iterations is not enough for a densely packed rack where
        // ball positions may carry up to ~16 mm of initial overlap. 50 iterations with
        // a convergence check handles even the worst-case rack layouts.
        separateOverlappingBalls(maxIterations: 50)
        recordSnapshot()
        var eventCount = 0
        var zeroTimeEventStreak = 0

        while eventCount < maxEvents && currentTime < maxTime {
            if predictionCancellationRequested?() == true { return .cancelled }
            if let reason = planarGeometryFailure { return .failed(reason) }
            if rejectsDirectCandidate(cue: rejectCushionBeforeAnyContactFor) { return .candidateRejected }
            // Zero-duration transitions can finish a ball at this same instant.
            // Once every ball is at rest, do not append an artificial maxTime tail.
            if balls.values.allSatisfy({ $0.isPocketed || $0.state == .stationary }) { return validatedPlanarRest() }
            // Find next event
            PerformanceProfiler.begin(ProfilerLabel.findNextEvent)
            let nextEvent = findNextEvent(maxTimeRemaining: maxTime - currentTime)
            PerformanceProfiler.end(ProfilerLabel.findNextEvent)

            guard let nextEvent else {
                // No more events, advance to maxTime
                let dt = maxTime - currentTime
                evolveAllBalls(dt: dt)
                currentTime = maxTime
                recordSnapshot()
                break
            }

            // Advance all balls to event time (relative time)
            let dt = nextEvent.time
            guard dt > 0 else {
                // Event at current time or in past, resolve immediately
                zeroTimeEventStreak += 1
                resolveEvent(nextEvent)
                invalidateCache(for: nextEvent)
                recordSnapshot()
                eventCount += 1
                if isContactStopEvent(nextEvent, pair: stopAfterContactBetween) { return .contactResolved }

                // A persistent unresolved contact must not be skipped by a time
                // nudge: doing so can step through a solid cushion or ball stack.
                if zeroTimeEventStreak > 80 {
                    return .failed("Repeated unresolved zero-time contacts")
                }
                continue
            }
            zeroTimeEventStreak = 0

            // 演进步长上限（ADR-P10-06 + P10-07 近库自适应子步）：若到下一事件的 dt 超过安全步长，
            // 先只推进一个安全步、记一帧、作废事件缓存后重新检测，不直接跨大步推进到事件。
            // 安全步长 = `adaptiveEvolveCap`：默认 maxEvolveStep；但若有球正朝某边界逼近（整步内会触墙），
            // 收紧到位移级（nearWallSafeStep/速度）。三重收益：
            //   (a) 漏检的袋口/jaw/喉腔角缝碰撞会在球贴墙时被重新检出（解析线交点落到有限段外的接缝漏检）；
            //   (b) recorder 帧足够密 → 回放 `TrajectoryPlayback.stateAt` 不会在空档里沿旧速度外推穿墙；
            //   (c) `enforceTableBounds` 每子步兜底，把残留越界球在 < nearWallSafeStep 内拉回并记真实帧。
            // 高保真（展示用最终模拟）：近库自适应子步 → 贴墙帧密、回放不外推穿墙。
            // 非高保真（求解器短模拟）：**不切步**（stepCap = +∞）→ 恢复 ADR-P10-06 前速度。
            //   切步本为「显示密帧 + 漏检兜底」而加；求解器只取结果量（进/方向/吃库），且 cueGhostMinDist
            //   已做段内线段-点采样、enforceTableBounds 每步兜底，无需密帧即可正确判结果。
            let stepCap = highFidelityBounds
                ? EngineNumerics.adaptiveEvolveCap(
                    balls: getAllBalls(),
                    minX: tableBounds.minX, maxX: tableBounds.maxX,
                    minZ: tableBounds.minZ, maxZ: tableBounds.maxZ,
                    pockets: tableGeometry.pockets)
                : Float.greatestFiniteMagnitude
            if dt > stepCap {
                evolveAllBalls(dt: stepCap)
                separateOverlappingBalls()
                currentTime += stepCap
                eventCache.clear()   // 从新位置重新检测：捕回从远处漏检/被 no-collision 缓存跳过的碰撞
                recordSnapshot()
                continue
            }

            PerformanceProfiler.begin(ProfilerLabel.evolveAllBalls)
            evolveAllBalls(dt: dt)
            PerformanceProfiler.end(ProfilerLabel.evolveAllBalls)

            separateOverlappingBalls()
            currentTime += dt

            // Resolve event
            PerformanceProfiler.begin(ProfilerLabel.resolveEvent)
            resolveEvent(nextEvent)
            PerformanceProfiler.end(ProfilerLabel.resolveEvent)

            // Invalidate cache for affected balls
            invalidateCache(for: nextEvent)

            // Record snapshot
            recordSnapshot()

            eventCount += 1

            // 瞄准评分早停（B1）：两具名球首次碰撞已解算并记帧 ⇒ 评分消费量齐备，截断尾部演进。
            if isContactStopEvent(nextEvent, pair: stopAfterContactBetween) { return .contactResolved }

            // 提前终止检查（Ref: pooltool event.time == np.inf → done）：
            // 每 8 步检查一次是否所有活动球已 stationary，以避免不必要的碰撞扫描。
            // 这是最主要的加速手段：开球后若球已全部静止，无需继续跑满 15s。
            if eventCount % 8 == 0 {
                let allAtRest = balls.values.allSatisfy { b in
                    b.isPocketed || b.state == .stationary
                }
                if allAtRest {
                    return validatedPlanarRest()
                }
                if let interest = earlyStopBallNames, canEarlyStop(interest: interest) {
                    return .interestResolved
                }
            }
        }
        if let reason = planarGeometryFailure { return .failed(reason) }
        if balls.values.allSatisfy({$0.isPocketed || $0.state == .stationary}) { return validatedPlanarRest() }
        // The early-stop criterion is a state predicate, not an event: a spin-only tail
        // (planar `.spinning`) can outlast `maxTime` with no further events, so the
        // periodic in-loop check never fires. Evaluate it once more before reporting
        // a horizon cutoff (W17-A: planar default made this reachable in search runs).
        if let interest = earlyStopBallNames, canEarlyStop(interest: interest) { return .interestResolved }
        return currentTime>=maxTime ? .timeLimit : .eventLimit
    }

    /// A lower-bound rejection used only once the caller already has a valid
    /// direct candidate. Match runShot's "before any ball-ball event" contract.
    private func rejectsDirectCandidate(cue: String?) -> Bool {
        guard let cue else { return false }
        for event in resolvedEvents {
            switch event {
            case .ballBall: return false
            case .ballCushion(let name, _, _) where name == cue: return true
            default: continue
            }
        }
        return false
    }

    /// 瞄准评分早停判定：本事件是否为 `pair` 两球间的球-球碰撞（无序匹配）。
    private func isContactStopEvent(_ event: PhysicsEvent, pair: (String, String)?) -> Bool {
        isContactStopEvent(event.type,pair:pair)
    }

    private func isContactStopEvent(_ event: PhysicsEventType, pair: (String, String)?) -> Bool {
        guard let (x, y) = pair else { return false }
        if case let .ballBall(a, b) = event {
            return (a == x && b == y) || (a == y && b == x)
        }
        return false
    }

    /// 早停保守判据（B1）：兴趣球全部「落袋或线速度归零（stationary/spinning 原地自转）」，
    /// 且其余运动球的**总行程预算**无法触及任何兴趣球。
    ///
    /// 行程预算 = Σ 每球动能上界行程：E/m = v²/2 + (I/m)·ω²/2 = v²/2 + R²ω²/5，全部转成线动能
    /// 后按**最宽松的滚动摩擦**减速可走 E/(μ_roll·g) 米。等质量碰撞 Σv² 不增（e≤1）、吃库只衰减
    /// ⇒ 链式接力的总路径 ≤ 该预算；接力换球每跳最多把「扰动前沿」额外推进 2R ⇒ 松弛量 = 球数·2R。
    /// 判据不满足则继续模拟——绝不改变兴趣球结果，只放弃可证明无关的尾部滚动。
    private func canEarlyStop(interest: Set<String>) -> Bool {
        let r = BallPhysics.radius
        var interestPositions: [SCNVector3] = []
        for name in interest {
            guard let b = balls[name] else { continue }   // 兴趣球不在场（如无该球）不阻塞
            if b.isPocketed { continue }
            guard b.state == .stationary || b.state == .spinning else { return false }
            interestPositions.append(b.position)
        }
        if interestPositions.isEmpty { return true }   // 兴趣球全落袋 ⇒ 命运已定

        var totalBudget: Float = 0
        var minDist = Float.greatestFiniteMagnitude
        var others = 0
        for name in ballOrder {
            guard let b = balls[name], !b.isPocketed, !interest.contains(name) else { continue }
            others += 1
            guard b.state == .sliding || b.state == .rolling else { continue }   // 原地自转不产生位移
            let v2 = b.velocity.x * b.velocity.x + b.velocity.z * b.velocity.z
            let w = b.angularVelocity
            let w2 = w.x * w.x + w.y * w.y + w.z * w.z
            let energyPerMass = v2 / 2 + r * r * w2 / 5
            totalBudget += energyPerMass / (SpinPhysics.rollingFriction * TablePhysics.gravity)
            for p in interestPositions {
                let dx = b.position.x - p.x, dz = b.position.z - p.z
                minDist = min(minDist, sqrtf(dx * dx + dz * dz))
            }
        }
        if totalBudget <= 0 { return true }   // 无运动球（仅原地自转）⇒ 兴趣球安全
        let slack = Float(others) * 2 * r + 0.05
        return totalBudget + slack < minDist - 2 * r
    }

    /// Get trajectory recorder
    func getTrajectoryRecorder() -> TrajectoryRecorder {
        return trajectoryRecorder
    }

    // MARK: - Private Methods

    /// Find the next event to occur
    func findNextEvent(maxTimeRemaining: Float, excluding:Set<String>=[]) -> PhysicsEvent? {
        var candidates: [PhysicsEvent] = []
        let names=ballOrder.filter { !excluding.contains($0) }

        // Align with pooltool: event detection always uses the remaining simulation horizon.
        // Do not shrink the search window heuristically; aggressive truncation can miss valid
        // later collisions and lead to overlap/penetration artifacts.
        let detectionMaxTime = maxTimeRemaining

        // Find next transition events. Zero is a valid analytical duration:
        // e.g. a rolling ball with no residual spin must become stationary
        // through spinning at this same instant, rather than remain stuck.
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            // Check slide-to-roll transition
            if ball.state == .sliding {
                let transitionType = "slideToRoll"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.slideToRollTime(
                        velocity: ball.velocity,
                        angularVelocity: ball.angularVelocity
                    )
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .sliding, toState: .rolling),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }

            // Check roll-to-spin transition
            if ball.state == .rolling {
                let transitionType = "rollToSpin"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.rollToSpinTime(velocity: ball.velocity)
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .rolling, toState: .spinning),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }

            // Check spin-to-stationary transition
            if ball.state == .spinning {
                let transitionType = "spinToStationary"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.spinToStationaryTime(angularVelocity: ball.angularVelocity)
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .spinning, toState: .stationary),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }
        }

        // Find ball-ball collisions
#if DEBUG
        // Each engine owns its timing start; shared labels race in parallel searches.
        let ballDetectionStart = CACurrentMediaTime()
#endif
        let ballNames = names
        for i in 0..<ballNames.count {
            for j in (i+1)..<ballNames.count {
                let nameA = ballNames[i]
                let nameB = ballNames[j]

                guard let ballA = balls[nameA], let ballB = balls[nameB] else { continue }
                guard !ballA.isPocketed && !ballB.isPocketed else { continue }

                // 已接触/重叠时立即触发一次碰撞，避免“穿透后只带走一点”
                if EngineNumerics.isBallPairOverlappingOrTouching(ballA, ballB) {
                    let immediate = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: 0,
                        priority: -1
                    )
                    candidates.append(immediate)
                    continue
                }

                // 运动学剪裁（Ref: pooltool solve.py skip_ball_ball_collision）：
                // 两球均不平动（stationary/spinning）时不产生碰撞，与 pooltool nontranslating 判断一致。
                // 注意：此处不做空间距离裁剪和方向裁剪——这类裁剪曾导致合法碰撞漏检，
                // 改由四次方程求解器（maxTime 截断）处理无效球对，保证正确性。
                let aIsNontranslating = ballA.state == .stationary || ballA.state == .spinning
                let bIsNontranslating = ballB.state == .stationary || ballB.state == .spinning
                if aIsNontranslating && bIsNontranslating {
                    continue
                }

                // Negative cache check（Ref: pooltool cache[pair] = np.inf）：
                // 已确认此球对在当前运动状态下不会碰撞，直接跳过
                if eventCache.isBallBallNoCollision(ballA: nameA, ballB: nameB,
                                                    stateA: ballA.state, stateB: ballB.state,
                                                    currentTime: currentTime) {
                    continue
                }

                // Check cache first
                if let cached = eventCache.getBallBall(ballA: nameA, ballB: nameB, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                // Compute acceleration for each ball based on state
                let aA = EngineNumerics.acceleration(for: ballA)
                let aB = EngineNumerics.acceleration(for: ballB)

                // Find collision time
                if let collisionTime = CollisionDetector.ballBallCollisionTime(
                    p1: ballA.position,
                    p2: ballB.position,
                    v1: ballA.velocity,
                    v2: ballB.velocity,
                    a1: aA,
                    a2: aB,
                    R: Double(BallPhysics.radius),
                    maxTime: Double(detectionMaxTime)
                ) {
                    let event = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: collisionTime,
                        priority: 3
                    )
                    eventCache.setBallBall(ballA: nameA, ballB: nameB, event: event, currentTime: currentTime)
                    candidates.append(event)
                } else if EngineNumerics.shouldRunFallbackBallBallCheck(
                    ballA: ballA,
                    ballB: ballB,
                    aA: aA,
                    aB: aB,
                    maxTime: detectionMaxTime
                ), let fallbackTime = EngineNumerics.fallbackBallBallCollisionTime(
                    ballA: ballA,
                    ballB: ballB,
                    aA: aA,
                    aB: aB,
                    maxTime: detectionMaxTime
                ) {
                    // Quartic missed but discrete fallback found collision.
                    let event = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: fallbackTime,
                        priority: 3
                    )
                    eventCache.setBallBall(ballA: nameA, ballB: nameB, event: event, currentTime: currentTime)
                    candidates.append(event)
                } else {
                    // 四次方程和 fallback 均未找到碰撞 → 写入 negative cache（Ref: pooltool np.inf 标记）
                    // 下次同一球对直接跳过，无需重新计算（仅对静止/自旋球对有效，见 isBallBallNoCollision）
                    eventCache.setBallBallNoCollision(ballA: nameA, ballB: nameB,
                                                     stateA: ballA.state, stateB: ballB.state,
                                                     currentTime: currentTime)
                }
            }
        }
#if DEBUG
        PerformanceProfiler.recordSample(ProfilerLabel.ballBallDetect,
            ms: (CACurrentMediaTime() - ballDetectionStart) * 1000)
#endif

        // Find ball-cushion collisions
#if DEBUG
        // Each engine owns its timing start; shared labels race in parallel searches.
        let cushionDetectionStart = CACurrentMediaTime()
#endif
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // Check linear cushions
            for (index, cushion) in tableGeometry.linearCushions.enumerated() {
                // Negative cache check：已知此球-直线库组合不会碰撞，直接跳过
                // Check cache first
                if let cached = eventCache.getBallCushion(ball: name, cushionIndex: index, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                // Compute line offset (distance from origin along normal)
                let lineOffset = Double(cushion.normal.dot(cushion.start))

                if let collisionTime = CollisionDetector.ballLinearCushionTime(
                    p: ball.position,
                    v: ball.velocity,
                    a: a,
                    lineNormal: cushion.normal,
                    lineOffset: lineOffset,
                    R: Double(BallPhysics.radius),
                    maxTime: Double(detectionMaxTime)
                ) {
                    // Convert infinite-line hit into finite-segment hit.
                    let collisionPos = ball.position
                        + ball.velocity * collisionTime
                        + a * (0.5 * collisionTime * collisionTime)

                    if EngineNumerics.isWithinLinearCushionSegment(point: collisionPos, segment: cushion) {
                        let contactNormal = cushion.soundSurface == .jaw &&
                            (collisionPos - cushion.start).dot(cushion.normal) < 0 ? -cushion.normal : cushion.normal
                        let event = PhysicsEvent(
                            type: .ballCushion(ball: name, cushionIndex: index, normal: contactNormal),
                            time: collisionTime,
                            priority: 3
                        )
                        eventCache.setBallCushion(ball: name, cushionIndex: index, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }
        }

        // Find ball-circular-cushion collisions (pocket jaw arcs)
        let linearCount = tableGeometry.linearCushions.count
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // This quadratic trajectory ends at its own analytical state transition.
            // Cache absence beyond this window must not outlive that transition.
            let arcHorizon: Float
            switch ball.state {
            case .sliding:
                arcHorizon = min(detectionMaxTime, AnalyticalMotion.slideToRollTime(
                    velocity: ball.velocity, angularVelocity: ball.angularVelocity))
            case .rolling:
                arcHorizon = min(detectionMaxTime, AnalyticalMotion.rollToSpinTime(velocity: ball.velocity))
            default: arcHorizon = detectionMaxTime
            }
            for (arcIdx, arc) in tableGeometry.circularCushions.enumerated() {
                let cushionIndex = linearCount + arcIdx

                if let cached = eventCache.getBallCushion(ball: name, cushionIndex: cushionIndex, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                if let collisionTime = CollisionDetector.ballCircularCushionTime(
                    p: ball.position,
                    v: ball.velocity,
                    a: a,
                    arc: arc,
                    R: BallPhysics.radius,
                    maxTime: Double(arcHorizon),
                    pockets: tableGeometry.pockets
                ) {
                    let t = collisionTime
                    let posAtT = ball.position + ball.velocity * t + a * (0.5 * t * t)
                    let normal = arc.normal(at: posAtT)

                    let event = PhysicsEvent(
                        type: .ballCushion(ball: name, cushionIndex: cushionIndex, normal: normal),
                        time: collisionTime,
                        priority: 3
                    )
                    eventCache.setBallCushion(ball: name, cushionIndex: cushionIndex, event: event, currentTime: currentTime)
                    candidates.append(event)
                }
            }
        }

        // Shared XZ capture CCD: exposed cloth lip + legacy deep collector.
        // The planar model captures at the actual support boundary; descent is presentation-only.
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // Check each pocket
            for pocket in tableGeometry.pockets {
                if let time = pocket.entryTime(position: ball.position, velocity: ball.velocity,
                                               acceleration: a, maxTime: detectionMaxTime) {
                    candidates.append(PhysicsEvent(
                        type: .pocket(ball: name, pocketId: pocket.id), time: time, priority: 2))
                }
            }
        }
#if DEBUG
        PerformanceProfiler.recordSample(ProfilerLabel.cushionDetect,
            ms: (CACurrentMediaTime() - cushionDetectionStart) * 1000)
#endif

        // Return earliest event
        return candidates.min()
    }

    /// Shared planar equations without bounds/capture side effects. The hybrid
    /// scheduler stops at ownership entry before calling any legacy capture.
    private func evolvePlanarBall(_ ball:BallState,dt:Float)->BallState {
        let evolved:(position:SCNVector3,velocity:SCNVector3,angularVelocity:SCNVector3)
        switch ball.state {
        case .sliding:
            evolved=AnalyticalMotion.evolveSliding(position:ball.position,velocity:ball.velocity,angularVelocity:ball.angularVelocity,dt:dt)
        case .rolling:
            evolved=AnalyticalMotion.evolveRolling(position:ball.position,velocity:ball.velocity,angularVelocity:ball.angularVelocity,dt:dt)
        case .spinning:
            let value=AnalyticalMotion.evolveSpinning(position:ball.position,angularVelocity:ball.angularVelocity,dt:dt)
            evolved=(value.position,ball.velocity,value.angularVelocity)
        case .stationary,.pocketed:return ball
        }
        return BallState(position:evolved.position,velocity:evolved.velocity,angularVelocity:evolved.angularVelocity,state:ball.state,name:ball.name)
    }

    /// Evolve all balls forward by dt
    private func evolveAllBalls(dt: Float) {
        for name in ballOrder {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            guard ball.state != .stationary else { continue }
            var nextState=evolvePlanarBall(ball,dt:dt)

            enforceTableBounds(for: &nextState, stateTime: currentTime + dt)
            balls[name] = nextState
        }
    }

    /// 修正重叠球，减少"穿插后无碰撞"的数值死区
    private func separateOverlappingBalls(maxIterations: Int = 6) {
        let names = ballOrder
        guard names.count >= 2 else { return }
        let twoR = 2 * BallPhysics.radius
        // Trigger only when balls genuinely penetrate (d < 2R).
        // Use (2R)² as the detection threshold to avoid treating make_kiss clearance as overlap.
        let triggerDistSq = twoR * twoR
        // Push to 2R + spacer so after separation d > 2R, preventing Float32 boundary oscillation
        // where d² = (2R)² - epsilon triggers another iteration.
        let spacer: Float = 3e-5   // 0.03 mm clearance beyond 2R
        let targetDist = twoR + spacer

        for _ in 0..<maxIterations {
            var adjusted = false

            for i in 0..<(names.count - 1) {
                for j in (i + 1)..<names.count {
                    let aName = names[i]
                    let bName = names[j]
                    guard var a = balls[aName], var b = balls[bName] else { continue }
                    if a.isPocketed || b.isPocketed { continue }

                    let delta = b.position - a.position
                    let d2 = delta.x * delta.x + delta.z * delta.z
                    // Only act on genuine penetration (d < 2R), not on spacer clearance.
                    if d2 >= triggerDistSq { continue }

                    let dist = sqrtf(max(d2, 1e-12))
                    let nx: Float
                    let nz: Float
                    if dist < 1e-6 {
                        nx = 1
                        nz = 0
                    } else {
                        nx = delta.x / dist
                        nz = delta.z / dist
                    }
                    // Compute push needed to reach targetDist (2R + spacer).
                    let push = (targetDist - max(dist, 1e-6)) * 0.5

                    let move = SCNVector3(nx * push, 0, nz * push)

                    a.position = a.position - move
                    b.position = b.position + move
                    EngineNumerics.constrainPairSeparation(&a, &b, geometry: tableGeometry)
                    balls[aName] = a; balls[bName] = b
                    eventCache.invalidate(affectedBalls: [aName, bName])
                    adjusted = true
                }
            }

            if !adjusted { break }
        }
    }

    /// 最终静止摆位重叠清理（#4）：球形生成器把开球结果作为「可编辑摆位」输出前调用，
    /// 联合满足球间距与有限库边约束，不改速度或增加碰撞事件。
    /// 验证后记入同一时钟的最终帧，使可编辑摆位与回放消费同一状态。
    /// 无法收敛时明确返回失败，由调用方拒绝发布停稳摆位。
    @discardableResult
    func resolveRestingOverlaps(maxIterations: Int = 16) -> Termination {
        for ball in getAllBalls() where !ball.isPocketed {
            let budget = 8 * max(ball.position.x.ulp, ball.position.z.ulp)
            if EngineNumerics.planarIntrusions(position: ball.position, geometry: tableGeometry)
                .contains(where: { $0.depth > budget }) {
                return .failed("Resting input intersects finite cushion: \(ball.name)")
            }
        }
        separateOverlappingBalls(maxIterations: maxIterations)
        let termination = validatedPlanarRest()
        recordSnapshot()
        return termination
    }

    /// 兜底边界约束：防止极端数值误差导致球“跑出台外”
    private func enforceTableBounds(for state: inout BallState, stateTime: Float) {
        guard !state.isPocketed else { return }

        if let pocket = tableGeometry.pockets.first(where: { $0.containsCapture(state.position) }) {
            trajectoryRecorder.recordPocketEntry(ball: state, pocketID: pocket.id, time: stateTime,
                source: .boundsFallback, geometry: tableGeometry)
            state.state = .pocketed
            state.velocity = SCNVector3Zero; state.angularVelocity = SCNVector3Zero
            resolvedEvents.append(.pocket(ball: state.name, pocketId: pocket.id))
            resolvedEventTimes.append(stateTime)
            return
        }
        // At meter-scale Float coordinates, 8 ULPs cover the contact evaluation
        // and projection roundoff (< 0.002 mm here). Never hide a missed collision
        // by moving a deeply penetrating ball back into the playable rectangle.
        let budget = 8 * max(state.position.x.ulp, state.position.z.ulp, BallPhysics.radius.ulp)
        let hits = EngineNumerics.planarIntrusions(position: state.position, geometry: tableGeometry)
        guard !hits.isEmpty else { return }
        if let worst = hits.max(by: { $0.depth < $1.depth }), worst.depth > budget {
            planarGeometryFailure = "Finite cushion penetration: \(state.name), \(worst.depth * 1000) mm at \(stateTime) s"
            return
        }
        for hit in hits { state.position = state.position + hit.normal * (hit.depth + budget) }
        eventCache.invalidate(affectedBalls: [state.name])
    }

    /// Validate the exact state which will be published and recorded as settled.
    private func validatedPlanarRest() -> Termination {
        if let reason = planarGeometryFailure { return .failed(reason) }
        for ball in getAllBalls() where !ball.isPocketed {
            if let hit = EngineNumerics.planarIntrusions(position: ball.position, geometry: tableGeometry)
                .first(where: { $0.depth > 8 * max(ball.position.x.ulp, ball.position.z.ulp) }) {
                return .failed("Invalid settled cushion contact: \(ball.name), \(hit.depth * 1000) mm")
            }
        }
        let active = getAllBalls().filter { !$0.isPocketed }
        for i in active.indices {
            for j in active.indices where j > i {
                if (active[j].position - active[i].position).length() < 2 * BallPhysics.radius - 1e-6 {
                    return .failed("Invalid settled ball overlap: \(active[i].name), \(active[j].name)")
                }
            }
        }
        return .settled
    }

    /// Resolve a physics event
    private func resolveEvent(_ event: PhysicsEvent) {
        if case .ballBall = event.type, firstBallBallCollisionTime == nil {
            // Event.time is relative to its prediction origin. Callers have
            // already advanced currentTime to the absolute impact time.
            firstBallBallCollisionTime = currentTime
        }

        switch event.type {
        case .ballBall(let ballA, let ballB):
            resolveBallBallCollision(ballA: ballA, ballB: ballB)
            resolvedEvents.append(event.type)
            resolvedEventTimes.append(currentTime)

        case .ballCushion(let ball, let cushionIndex, let normal):
            // 仅在冲量真正施加时记录事件（与 .pocket 同模式）：被「只推不拉」护栏跳过的
            // 过时事件不计入吃库数，避免下游（吃库计数/回放）看到未发生的碰撞。
            let applied = resolveBallCushionCollision(ball: ball, cushionIndex: cushionIndex, normal: normal)
            if applied {
                resolvedEvents.append(event.type)
                resolvedEventTimes.append(currentTime)
            }

        case .transition(let ball, let fromState, let toState):
            resolveTransition(ball: ball, fromState: fromState, toState: toState)
            resolvedEvents.append(event.type)
            resolvedEventTimes.append(currentTime)

        case .pocket(let ball, let pocketId):
            // Record the event only if the ball was actually pocketed.
            // Previously events were recorded before resolution, causing game-rule layers
            // to see false pockets when resolvePocket's suspicious-pocket guard rejected the event.
            let pocketed = resolvePocket(ball: ball, pocketId: pocketId)
            if pocketed {
                resolvedEvents.append(event.type)
                resolvedEventTimes.append(currentTime)
            }
        }
    }

    /// Resolve ball-ball collision using pure computation
    private func resolveBallBallCollision(ballA: String, ballB: String) {
        guard var stateA = balls[ballA], var stateB = balls[ballB] else { return }
        guard !stateA.isPocketed && !stateB.isPocketed else { return }

        // Ref: pooltool/physics/resolve/ball_ball/core.py CoreBallBallCollision.make_kiss
        // Precisely position both balls at 2R + MIN_DIST separation before resolving
        // the collision impulse. Without this, floating-point drift from event evolution
        // leaves the balls slightly interpenetrating, causing cascading zero-time events.
        EngineNumerics.makeBallBallKiss(stateA: &stateA, stateB: &stateB)
        EngineNumerics.constrainPairSeparation(&stateA, &stateB, geometry: tableGeometry)

        let approach = ContactSoundEvent.approach(stateA.velocity - stateB.velocity,
                                                  normal: stateA.position - stateB.position)
        let result = CollisionResolver.resolveBallBallPure(
            posA: stateA.position,
            posB: stateB.position,
            velA: stateA.velocity,
            velB: stateB.velocity,
            angVelA: stateA.angularVelocity,
            angVelB: stateB.angularVelocity
        )

        if (result.velA - stateA.velocity).length() > 0 || (result.velB - stateB.velocity).length() > 0 {
            trajectoryRecorder.recordBallContact(time: currentTime, a: stateA, b: stateB)
            trajectoryRecorder.recordContactSound(.init(time: currentTime, ball: ballA, other: ballB,
                                                         surface: .ball, approachSpeed: approach))
        }
        stateA.velocity = result.velA
        stateA.angularVelocity = result.angVelA
        stateB.velocity = result.velB
        stateB.angularVelocity = result.angVelB

        stateA.state = EngineNumerics.determineMotionState(stateA)
        stateB.state = EngineNumerics.determineMotionState(stateB)

        balls[ballA] = stateA
        balls[ballB] = stateB
    }

    /// Resolve ball-cushion collision using pure computation.
    /// 完整解算编排已抽至 `EngineNumerics.resolveCushionImpact`（B3 单一真源，
    /// 引擎与 `AnalyticShotRollout` 共用）；此处仅做引擎状态表的读写包装。
    /// - Returns: `true` 当冲量真正施加；`false` 当事件因球已退离库面而被跳过。
    @discardableResult
    private func resolveBallCushionCollision(ball: String, cushionIndex: Int, normal: SCNVector3) -> Bool {
        guard var state = balls[ball] else { return false }
        guard !state.isPocketed else { return false }
        let approach = ContactSoundEvent.approach(state.velocity, normal: normal)
        let applied = EngineNumerics.resolveCushionImpact(
            state: &state, cushionIndex: cushionIndex, normal: normal, geometry: tableGeometry)
        guard applied else { return false }
        let surface: ContactSoundEvent.Surface = tableGeometry.linearCushions.indices.contains(cushionIndex)
            ? tableGeometry.linearCushions[cushionIndex].soundSurface : .jaw
        trajectoryRecorder.recordContactSound(.init(time: currentTime, ball: ball, other: "cushion_\(cushionIndex)",
                                                     surface: surface, approachSpeed: approach))
        balls[ball] = state
        return true
    }

    /// Resolve state transition
    private func resolveTransition(ball: String, fromState: BallMotionState, toState: BallMotionState) {
        guard var state = balls[ball] else { return }
        guard state.state == fromState else { return }

        state.state = toState

        // When transitioning to rolling, ensure angular velocity matches rolling condition
        if toState == .rolling {
            let up = SCNVector3(0, 1, 0)
            let wRolling = up.cross(state.velocity) * (1.0 / BallPhysics.radius)
            state.angularVelocity = SCNVector3(wRolling.x, state.angularVelocity.y, wRolling.z)
        }

        // When transitioning to spinning, zero linear velocity
        if toState == .spinning {
            state.velocity = SCNVector3Zero
        }

        // When transitioning to stationary, zero everything
        if toState == .stationary {
            state.velocity = SCNVector3Zero
            state.angularVelocity = SCNVector3Zero
        }

        balls[ball] = state
    }

    /// Resolve pocket event. Returns true if the ball was actually pocketed, false if rejected.
    @discardableResult
    private func resolvePocket(ball: String, pocketId: String) -> Bool {
        guard var state = balls[ball], !state.isPocketed else { return false }

        // CCD 已到达共享捕获边界；只用 1µm 吸收 Float 演进误差，拒绝陈旧事件。
        if let pocket = tableGeometry.pockets.first(where: { $0.id == pocketId }) {
            if !pocket.containsCapture(state.position, tolerance: 0.000001) {
                return false
            }
            trajectoryRecorder.recordPocketEntry(ball: state, pocketID: pocketId, time: currentTime,
                                                 source: .event, geometry: tableGeometry)
            // 记录位置吸附到袋心：使轨迹终点明确「进洞」，下游（橙线终点/回放入洞段起点
            // 取进袋前一帧真实位置）与画面一致。
            state.position = SCNVector3(pocket.center.x, state.position.y, pocket.center.z)
        }
        state.state = .pocketed
        state.velocity = SCNVector3Zero
        state.angularVelocity = SCNVector3Zero

        balls[ball] = state
        return true
    }

    /// Invalidate cache for affected balls in an event
    private func invalidateCache(for event: PhysicsEvent) {
        var affectedBalls: Set<String> = []

        switch event.type {
        case .ballBall(let ballA, let ballB):
            affectedBalls.insert(ballA)
            affectedBalls.insert(ballB)
        case .ballCushion(let ball, _, _):
            affectedBalls.insert(ball)
        case .transition(let ball, _, _):
            affectedBalls.insert(ball)
        case .pocket(let ball, _):
            affectedBalls.insert(ball)
        }

        eventCache.invalidate(affectedBalls: affectedBalls)
    }

    /// Record current state snapshot to trajectory recorder
    private func recordSnapshot() {
        for name in ballOrder {
            guard let ball = balls[name] else { continue }
            let frame = BallFrame(
                time: currentTime,
                position: ball.position,
                velocity: ball.velocity,
                angularVelocity: SCNVector4(ball.angularVelocity.x, ball.angularVelocity.y, ball.angularVelocity.z, 0),
                state: ball.state
            )
            trajectoryRecorder.recordFrame(ballName: name, frame: frame)
        }
    }

    // Test-only full search observation; no stored counters and never used inside timing arms.
    func observedCandidates(maxTimeRemaining: Float, excluding:Set<String>=[]) -> (winner: PhysicsEvent?, candidates: [PhysicsEvent], aReads: [String], bReads: [String]) {
        var candidates: [PhysicsEvent] = []
        var aReads: [String] = [], bReads: [String] = []
        func readA(_ name: String) -> BallState? { aReads.append(name); return balls[name] }
        func readB(_ name: String) -> BallState? { bReads.append(name); return balls[name] }
        let names=ballOrder.filter { !excluding.contains($0) }

        // Align with pooltool: event detection always uses the remaining simulation horizon.
        // Do not shrink the search window heuristically; aggressive truncation can miss valid
        // later collisions and lead to overlap/penetration artifacts.
        let detectionMaxTime = maxTimeRemaining

        // Find next transition events. Zero is a valid analytical duration:
        // e.g. a rolling ball with no residual spin must become stationary
        // through spinning at this same instant, rather than remain stuck.
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            // Check slide-to-roll transition
            if ball.state == .sliding {
                let transitionType = "slideToRoll"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.slideToRollTime(
                        velocity: ball.velocity,
                        angularVelocity: ball.angularVelocity
                    )
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .sliding, toState: .rolling),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }

            // Check roll-to-spin transition
            if ball.state == .rolling {
                let transitionType = "rollToSpin"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.rollToSpinTime(velocity: ball.velocity)
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .rolling, toState: .spinning),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }

            // Check spin-to-stationary transition
            if ball.state == .spinning {
                let transitionType = "spinToStationary"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.spinToStationaryTime(angularVelocity: ball.angularVelocity)
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .spinning, toState: .stationary),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }
        }

        // Find ball-ball collisions
#if DEBUG
        // Each engine owns its timing start; shared labels race in parallel searches.
        let ballDetectionStart = CACurrentMediaTime()
#endif
        let ballNames = names
        for i in 0..<ballNames.count {
            for j in (i+1)..<ballNames.count {
                let nameA = ballNames[i]
                let nameB = ballNames[j]

                guard let ballA = readA(nameA), let ballB = readB(nameB) else { continue }
                guard !ballA.isPocketed && !ballB.isPocketed else { continue }

                // 已接触/重叠时立即触发一次碰撞，避免“穿透后只带走一点”
                if EngineNumerics.isBallPairOverlappingOrTouching(ballA, ballB) {
                    let immediate = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: 0,
                        priority: -1
                    )
                    candidates.append(immediate)
                    continue
                }

                // 运动学剪裁（Ref: pooltool solve.py skip_ball_ball_collision）：
                // 两球均不平动（stationary/spinning）时不产生碰撞，与 pooltool nontranslating 判断一致。
                // 注意：此处不做空间距离裁剪和方向裁剪——这类裁剪曾导致合法碰撞漏检，
                // 改由四次方程求解器（maxTime 截断）处理无效球对，保证正确性。
                let aIsNontranslating = ballA.state == .stationary || ballA.state == .spinning
                let bIsNontranslating = ballB.state == .stationary || ballB.state == .spinning
                if aIsNontranslating && bIsNontranslating {
                    continue
                }

                // Negative cache check（Ref: pooltool cache[pair] = np.inf）：
                // 已确认此球对在当前运动状态下不会碰撞，直接跳过
                if eventCache.isBallBallNoCollision(ballA: nameA, ballB: nameB,
                                                    stateA: ballA.state, stateB: ballB.state,
                                                    currentTime: currentTime) {
                    continue
                }

                // Check cache first
                if let cached = eventCache.getBallBall(ballA: nameA, ballB: nameB, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                // Compute acceleration for each ball based on state
                let aA = EngineNumerics.acceleration(for: ballA)
                let aB = EngineNumerics.acceleration(for: ballB)

                // Find collision time
                if let collisionTime = CollisionDetector.ballBallCollisionTime(
                    p1: ballA.position,
                    p2: ballB.position,
                    v1: ballA.velocity,
                    v2: ballB.velocity,
                    a1: aA,
                    a2: aB,
                    R: Double(BallPhysics.radius),
                    maxTime: Double(detectionMaxTime)
                ) {
                    let event = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: collisionTime,
                        priority: 3
                    )
                    eventCache.setBallBall(ballA: nameA, ballB: nameB, event: event, currentTime: currentTime)
                    candidates.append(event)
                } else if EngineNumerics.shouldRunFallbackBallBallCheck(
                    ballA: ballA,
                    ballB: ballB,
                    aA: aA,
                    aB: aB,
                    maxTime: detectionMaxTime
                ), let fallbackTime = EngineNumerics.fallbackBallBallCollisionTime(
                    ballA: ballA,
                    ballB: ballB,
                    aA: aA,
                    aB: aB,
                    maxTime: detectionMaxTime
                ) {
                    // Quartic missed but discrete fallback found collision.
                    let event = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: fallbackTime,
                        priority: 3
                    )
                    eventCache.setBallBall(ballA: nameA, ballB: nameB, event: event, currentTime: currentTime)
                    candidates.append(event)
                } else {
                    // 四次方程和 fallback 均未找到碰撞 → 写入 negative cache（Ref: pooltool np.inf 标记）
                    // 下次同一球对直接跳过，无需重新计算（仅对静止/自旋球对有效，见 isBallBallNoCollision）
                    eventCache.setBallBallNoCollision(ballA: nameA, ballB: nameB,
                                                     stateA: ballA.state, stateB: ballB.state,
                                                     currentTime: currentTime)
                }
            }
        }
#if DEBUG
        PerformanceProfiler.recordSample(ProfilerLabel.ballBallDetect,
            ms: (CACurrentMediaTime() - ballDetectionStart) * 1000)
#endif

        // Find ball-cushion collisions
#if DEBUG
        // Each engine owns its timing start; shared labels race in parallel searches.
        let cushionDetectionStart = CACurrentMediaTime()
#endif
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // Check linear cushions
            for (index, cushion) in tableGeometry.linearCushions.enumerated() {
                // Negative cache check：已知此球-直线库组合不会碰撞，直接跳过
                // Check cache first
                if let cached = eventCache.getBallCushion(ball: name, cushionIndex: index, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                // Compute line offset (distance from origin along normal)
                let lineOffset = Double(cushion.normal.dot(cushion.start))

                if let collisionTime = CollisionDetector.ballLinearCushionTime(
                    p: ball.position,
                    v: ball.velocity,
                    a: a,
                    lineNormal: cushion.normal,
                    lineOffset: lineOffset,
                    R: Double(BallPhysics.radius),
                    maxTime: Double(detectionMaxTime)
                ) {
                    // Convert infinite-line hit into finite-segment hit.
                    let collisionPos = ball.position
                        + ball.velocity * collisionTime
                        + a * (0.5 * collisionTime * collisionTime)

                    if EngineNumerics.isWithinLinearCushionSegment(point: collisionPos, segment: cushion) {
                        let contactNormal = cushion.soundSurface == .jaw &&
                            (collisionPos - cushion.start).dot(cushion.normal) < 0 ? -cushion.normal : cushion.normal
                        let event = PhysicsEvent(
                            type: .ballCushion(ball: name, cushionIndex: index, normal: contactNormal),
                            time: collisionTime,
                            priority: 3
                        )
                        eventCache.setBallCushion(ball: name, cushionIndex: index, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }
        }

        // Find ball-circular-cushion collisions (pocket jaw arcs)
        let linearCount = tableGeometry.linearCushions.count
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // This quadratic trajectory ends at its own analytical state transition.
            // Cache absence beyond this window must not outlive that transition.
            let arcHorizon: Float
            switch ball.state {
            case .sliding:
                arcHorizon = min(detectionMaxTime, AnalyticalMotion.slideToRollTime(
                    velocity: ball.velocity, angularVelocity: ball.angularVelocity))
            case .rolling:
                arcHorizon = min(detectionMaxTime, AnalyticalMotion.rollToSpinTime(velocity: ball.velocity))
            default: arcHorizon = detectionMaxTime
            }
            for (arcIdx, arc) in tableGeometry.circularCushions.enumerated() {
                let cushionIndex = linearCount + arcIdx

                if let cached = eventCache.getBallCushion(ball: name, cushionIndex: cushionIndex, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                if let collisionTime = CollisionDetector.ballCircularCushionTime(
                    p: ball.position,
                    v: ball.velocity,
                    a: a,
                    arc: arc,
                    R: BallPhysics.radius,
                    maxTime: Double(arcHorizon),
                    pockets: tableGeometry.pockets
                ) {
                    let t = collisionTime
                    let posAtT = ball.position + ball.velocity * t + a * (0.5 * t * t)
                    let normal = arc.normal(at: posAtT)

                    let event = PhysicsEvent(
                        type: .ballCushion(ball: name, cushionIndex: cushionIndex, normal: normal),
                        time: collisionTime,
                        priority: 3
                    )
                    eventCache.setBallCushion(ball: name, cushionIndex: cushionIndex, event: event, currentTime: currentTime)
                    candidates.append(event)
                }
            }
        }

        // Shared XZ capture CCD: exposed cloth lip + legacy deep collector.
        // The planar model captures at the actual support boundary; descent is presentation-only.
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // Check each pocket
            for pocket in tableGeometry.pockets {
                if let time = pocket.entryTime(position: ball.position, velocity: ball.velocity,
                                               acceleration: a, maxTime: detectionMaxTime) {
                    candidates.append(PhysicsEvent(
                        type: .pocket(ball: name, pocketId: pocket.id), time: time, priority: 2))
                }
            }
        }
#if DEBUG
        PerformanceProfiler.recordSample(ProfilerLabel.cushionDetect,
            ms: (CACurrentMediaTime() - cushionDetectionStart) * 1000)
#endif

        // Return earliest event
        return (candidates.min(), candidates, aReads, bReads)
    }

}

//
//  EventDrivenEngine.swift
//  BilliardTrainer
//
//  Event-driven physics engine implementing P3.1-P3.4
//

import Foundation
import SceneKit

// MARK: - Event-Driven Engine

/// Event-driven physics engine for billiard simulation
private class CandidatePairOuterLookupEngineWave19 {
    /// Why the requested simulation stopped; a time/event limit is not a rest state.
    enum Termination: Equatable {
        case settled, timeLimit, eventLimit, contactResolved, interestResolved, candidateRejected, cancelled
        case failed(String)
    }

    /// Per-job cancellation only; incomplete runs must never be published as shots.
    /// Nil preserves the existing simulation path and numerical work.
    var predictionCancellationRequested: (() -> Bool)?

    enum SimulationModel: Equatable {
        case planarReference
        case spatialPractice
        case localPockets(material:PocketStaticMaterial)

        /// Shared immutable policy for prediction, search, break shots and rule
        /// decisions. v63 W17-A (user decision, 2026-09-14): pocket outcome is
        /// decided by the shared planar capture region (measured cloth lip plus
        /// the legacy deep collector), used by both search and playback entry.
        /// Spatial pocket physics is presentation-only (W17-B/D) and must never
        /// feed back into a verdict. Explicit `spatialPockets` remains available
        /// for that presentation pass and for its own regression tests.
        static let appDefault: SimulationModel = .planarReference
        /// Local spatial pocket solver (DR-292 liner sink, soft-bag capture).
        /// Cloth vertical restitution is the v63 candidate; device calibration is separate.
        static let spatialPockets: SimulationModel = .localPockets(material: .tablePhysics(clothRestitution: 0.3))
    }

    /// Shared prediction entry. A failed local solve never silently substitutes
    /// the planar pocket rule or publishes a successful termination.
    @discardableResult
    func simulatePrediction(model:SimulationModel,maxEvents:Int=1000,maxTime:Float=10,
                            highFidelityBounds:Bool=false,earlyStopBallNames:Set<String>?=nil,
                            stopAfterContactBetween:(String,String)?=nil,maxLocalSteps:Int=100000,
                            rejectCushionBeforeAnyContactFor:String?=nil)->Termination {
        if predictionCancellationRequested?() == true { return .cancelled }
        switch model {
        case .planarReference:
            return simulate(maxEvents:maxEvents,maxTime:maxTime,highFidelityBounds:highFidelityBounds,
                earlyStopBallNames:earlyStopBallNames,stopAfterContactBetween:stopAfterContactBetween,
                rejectCushionBeforeAnyContactFor:rejectCushionBeforeAnyContactFor)
        case .localPockets, .spatialPractice:
            let material: PocketStaticMaterial
            if case .localPockets(let value) = model { material = value }
            else { material = .tablePhysics(clothRestitution: 0.3) }
            do {
                if spatialTime == nil { separateOverlappingBalls(maxIterations:50) }
                return try simulateMixedWithLocalPockets(maxTime:Double(maxTime),
                    pairRestitution:Double(BallPhysics.restitution),pairFriction:0,maxEvents:maxLocalSteps,
                    includesExterior:model == .spatialPractice,
                    collectsPocketedBalls:true,ballMaterial:.ballPhysics,staticMaterial:material,
                    earlyStopBallNames:earlyStopBallNames,stopAfterContactBetween:stopAfterContactBetween,
                    maxResolvedEvents:maxEvents,rejectCushionBeforeAnyContactFor:rejectCushionBeforeAnyContactFor)
            } catch {
                let diagnostic=String(describing:error)
                print("[Physics] Local prediction failed: \(diagnostic)")
                return .failed(diagnostic)
            }
        }
    }

    /// Presentation-only completion after a bounded simulation. This is not an
    /// extension of the collision search budget: all remaining motion must be
    /// independent cloth-normal spin, with no pending spatial ownership.
    func completePlanarSpinTail(after termination: Termination, surfaceY: Float) -> Termination {
        guard termination == .timeLimit, localOwnership.entries.isEmpty,
              pendingLocalResult == nil else { return termination }
        if let pending = pendingMixedStep {
            guard pending.predictions.isEmpty, pending.staticContacts.isEmpty, pending.localEnd.isEmpty,
                  pending.promoted.isEmpty, pending.pairEvents.isEmpty, pending.entry == nil,
                  pending.capture == nil else { return termination }
            if let event = pending.event {
                guard case .transition(_, .spinning, .stationary) = event.type else { return termination }
            }
        }
        let active = ballOrder.compactMap { balls[$0] }.filter { !$0.isPocketed }
        guard !active.isEmpty, active.allSatisfy({ ball in
            (ball.state == .stationary || ball.state == .spinning) &&
            ball.velocity.x == 0 && ball.velocity.y == 0 && ball.velocity.z == 0 &&
            ball.angularVelocity.x == 0 && ball.angularVelocity.z == 0 &&
            ball.angularVelocity.y.isFinite && ball.position.y == surfaceY + BallPhysics.radius
        }) else { return termination }
        do {
            let asset = try PocketGeometryAsset.load()
            guard active.allSatisfy({ ball in
                let point = SIMD3<Double>(Double(ball.position.x), Double(ball.position.y), Double(ball.position.z))
                return !asset.regionsByPocketID.values.contains { $0.contains(point) }
            }) else { return termination }
        } catch {
            return .failed("Spin tail geometry: \(error)")
        }
        let start = currentTime
        var stops: [(name: String, dt: Float)] = []
        for ball in active where ball.state == .spinning {
            stops.append((ball.name, AnalyticalMotion.spinToStationaryTime(angularVelocity: ball.angularVelocity)))
        }
        stops.sort { left, right in
            if left.dt == right.dt { return left.name < right.name }
            return left.dt < right.dt
        }
        guard !stops.isEmpty, stops.allSatisfy({ $0.dt.isFinite && $0.dt >= 0 && (start + $0.dt).isFinite }) else {
            return termination
        }
        // Any retained mixed step now contains only the same analytic spin
        // transitions. Rebuild them from the committed state, never replay it.
        pendingMixedStep = nil
        recordSnapshot()
        for stop in stops {
            let end = start + stop.dt
            for name in ballOrder {
                if let ball = balls[name] { balls[name] = evolvePlanarBall(ball, dt: end - currentTime) }
            }
            currentTime = end
            if spatialTime != nil { spatialTime = Double(end) }
            resolveEvent(PhysicsEvent(type: .transition(ball: stop.name, fromState: .spinning, toState: .stationary),
                                      time: 0, priority: 2))
            recordSnapshot()
        }
        eventCache.clear()
        return .settled
    }

    // Ball states indexed by name
    private var balls: [String: BallState] = [:]

    /// 球名的**插入有序**列表（D-A3 第三梯队：引擎遍历确定性化）。
    /// Swift `Dictionary` 的遍历顺序受每次进程启动的哈希种子随机化影响——同一输入两次运行
    /// 字典遍历顺序可能不同。引擎多处在遍历后做「取最早事件 `candidates.min()`」「按 names 顺序
    /// 逐对推开重叠球」等**对顺序敏感**的操作（min() 在并列时返回首个、separate 顺序影响逐次推位），
    /// 字典随机序会让同一杆每次预测的事件并列裁决/分离顺序漂移（FL-020 残留根因）。改为始终遍历
    /// 本插入有序列表（与 `setBall` 调用顺序一致、跨运行稳定），即可消除该路径的非确定性。
    private var ballOrder: [String] = []

    // Current simulation time
    private(set) var currentTime: Float = 0
    private var planarGeometryFailure: String?
    private var localOwnership=LocalPocketOwnership()
    private var pendingLocalResult:(revision:UInt64,pocketID:String,result:LocalPocketSimulation.Result)?
    private struct SpatialCushionEventKey:Hashable { let ball:String;let time:Double;let cushion:Int }
    private var spatialCushionEventKeys:Set<SpatialCushionEventKey>=[]
    private struct PendingMixedStep {
        let start:Double
        let end:Double
        let predictions:[String:LocalPocketSimulation.Result]
        let staticContacts:[String:[LocalPocketSimulation.Contact]]
        let localEnd:[String:LocalPocketSimulation.State]
        let planarStart:[String:BallState]
        let planarEnd:[String:BallState]
        let promoted:[String:LocalPocketOwnership.Domain]
        let pairEvents:[PhysicsEventType]
        let entry:(name:String,id:String)?
        let event:PhysicsEvent?
        let capture:(name:String,id:String,geometryVersion:String)?
        let collectsPocketedBalls:Bool
        let ballMaterial:SpatialBallContact.MaterialSource
        let staticMaterial:PocketStaticMaterial
        let maxStep:Double
        let restitution:Double
        let friction:Double
        let inputRevision:UInt64
        var revisions:[String:UInt64]
        var emittedStaticCounts:[String:Int] = [:]
    }
    private var pendingMixedStep:PendingMixedStep?
    private var ballInputRevision:UInt64=0
    private(set) var spatialTime:Double?

    enum LocalIntegrationFailure:Error {
        case invalidInput, groupIntegrationPending, geometryMismatch, eventBudget, uncoveredCapture
    }

    struct LocalPlanarContact {
        let localBall:String
        let planarBall:String
        let time:Double
        let normal:SIMD3<Double> // local ball -> planar ball
        let localState:LocalPocketSimulation.State
        let planarState:LocalPocketSimulation.State
    }

    /// Speculative cross-owner CCD. The caller must resolve the earlier planar
    /// event first, then rebuild; these predictions never cross that event.
    func firstLocalPlanarContact(local:[String:LocalPocketSimulation.Result],until:Double) throws -> LocalPlanarContact? {
        typealias V=SIMD3<Double>
        func vector(_ v:SCNVector3)->V { V(Double(v.x),Double(v.y),Double(v.z)) }
        let time=spatialTime ?? Double(currentTime)
        guard until.isFinite,until>time,Float(until-time).isFinite,
              Set(local.keys).isSubset(of:Set(ballOrder)) else { throw LocalIntegrationFailure.invalidInput }
        let owners=Set(local.keys)
        let next=findNextEvent(maxTimeRemaining:Float(until-time),excluding:owners)
        let end=min(until,time+Double(next?.time ?? .infinity))
        guard end>time else { return nil }
        for result in local.values {
            guard result.states.first?.time==time,let last=result.states.last,last.time>=end else {
                throw LocalIntegrationFailure.invalidInput
            }
        }
        var earliest:LocalPlanarContact?
        for name in ballOrder where !owners.contains(name) {
            guard let ball=balls[name],!ball.isPocketed else { continue }
            let start=LocalPocketSimulation.State(time:time,position:vector(ball.position),velocity:vector(ball.velocity),
                omega:vector(ball.angularVelocity))
            let evolved=evolvePlanarBall(ball,dt:Float(end-time))
            let finish=LocalPocketSimulation.State(time:end,position:vector(evolved.position),velocity:vector(evolved.velocity),
                omega:vector(evolved.angularVelocity))
            let span=LocalPocketSimulation.Interval(start:start,duration:end-time,
                acceleration:vector(EngineNumerics.acceleration(for:ball)),angularAcceleration:.zero,end:finish)
            let planar=LocalPocketSimulation.Result(states:[start,finish],contacts:[],maxCorrection:0,rejectedSteps:0,intervals:[span])
            for localName in ballOrder {
                guard let prediction=local[localName],let hit=try LocalPocketSimulation.firstPairContact(prediction,planar,radius:Double(BallPhysics.radius)),
                      hit.time<(earliest?.time ?? .infinity) else { continue }
                var planarState=hit.b
                // Spin decay can finish inside a rolling segment. Query the
                // actual planar equation at impact instead of interpolating it.
                planarState.omega=vector(evolvePlanarBall(ball,dt:Float(hit.time-time)).angularVelocity)
                earliest=LocalPlanarContact(localBall:localName,planarBall:name,time:hit.time,normal:hit.normal,
                    localState:hit.a,planarState:planarState)
            }
        }
        return earliest
    }

    /// W06 integration seam. Explicit opt-in while mixed-group scheduling and
    /// authoritative capture are still under validation; the public App path
    /// is not switched until those requirements are complete.
    func simulateWithLocalPockets(maxTime:Double,maxLocalStep:Double=0.0025,maxEvents:Int=10000) throws {
        typealias V=SIMD3<Double>
        func vector(_ v:SCNVector3)->V { V(Double(v.x),Double(v.y),Double(v.z)) }
        func scene(_ v:V)->SCNVector3 { SCNVector3(Float(v.x),Float(v.y),Float(v.z)) }
        let initialTime=spatialTime ?? Double(currentTime)
        guard maxTime.isFinite,Float(maxTime).isFinite,maxTime>=initialTime,maxLocalStep.isFinite,maxLocalStep>0,maxEvents>0 else {
            throw LocalIntegrationFailure.invalidInput
        }
        // Never silently run independent spatial balls while omitting their
        // contacts. This restriction is removed with the shared-group step.
        guard pendingMixedStep == nil else { throw LocalPocketOwnership.Failure.staleUpdate }
        guard ballOrder.count == 1,let name=ballOrder.first else { throw LocalIntegrationFailure.groupIntegrationPending }
        guard maxTime>initialTime else { return }
        let asset=try PocketGeometryAsset.load()
        guard Set(asset.regionsByPocketID.keys)==Set(tableGeometry.pockets.map(\.id)),
              tableGeometry.pockets.allSatisfy({ pocket in
                  guard let region=asset.regionsByPocketID[pocket.id] else { return false }
                  return region.center.x==Double(pocket.center.x) && region.center.z==Double(pocket.center.z)
              }) else { throw LocalIntegrationFailure.geometryMismatch }
        var time=initialTime,epochs=0
        var solvers:[String:LocalPocketSimulation]=[:]
        func solver(_ id:String) throws -> LocalPocketSimulation {
            if let value=solvers[id] { return value }
            guard let mesh=asset.pockets.first(where:{$0.pocketID==id}) else { throw LocalIntegrationFailure.geometryMismatch }
            let value=LocalPocketSimulation(surfaces:mesh.patches.map{.init(triangle:$0.triangle,restitution:0.3,friction:0.2)},
                radius:Double(BallPhysics.radius),gravity:V(0,-Double(TablePhysics.gravity),0),tolerance:1e-6)
            solvers[id]=value;return value
        }
        func publish(_ state:LocalPocketSimulation.State) {
            guard var ball=balls[name] else { return }
            ball.position=scene(state.position);ball.velocity=scene(state.velocity);ball.angularVelocity=scene(state.omega)
            // Motion phase remains in localOwnership; this compatibility mirror
            // must not be used to evolve or capture the spatial ball.
            ball.state = .sliding;balls[name]=ball
            time=state.time;spatialTime=time;currentTime=Float(time)
        }
        recordSnapshot()
        while time<maxTime {
            epochs+=1
            guard epochs<=maxEvents else { throw LocalIntegrationFailure.eventBudget }
            if let owner=localOwnership.entries[name] {
                guard let pocketID=owner.pocketID,let region=asset.regionsByPocketID[pocketID] else { throw LocalIntegrationFailure.geometryMismatch }
                let local=try solver(pocketID)
                if pendingLocalResult == nil,let returned=try localOwnership.returnToPlanar(ballName:name,pocketID:pocketID,
                    revision:owner.revision,solver:local,region:region,surfaceY:Double(asset.surfaceY)) {
                    publish(returned)
                    var ball=balls[name]!
                    ball.state=EngineNumerics.determineMotionState(ball);balls[name]=ball
                    trajectoryRecorder.recordLocalHandoff(.init(ballName:name,pocketID:pocketID,kind:.returned,state:returned))
                    eventCache.clear();recordSnapshot();continue
                }
                let dt=maxLocalStep
                var result:LocalPocketSimulation.Result
                if let pending=pendingLocalResult {
                    guard pending.revision==owner.revision,pending.pocketID==owner.pocketID else {
                        throw LocalPocketOwnership.Failure.staleUpdate
                    }
                    result=pending.result
                } else {
                    do { result=try local.run(from:owner.state,duration:dt,maxStep:maxLocalStep) }
                    catch {
                        #if DEBUG
                        print("[W06 engine local failure] pocket=\(String(describing: owner.pocketID)) state=\(owner.state) dt=\(dt) error=\(error)")
                        #endif
                        throw error
                    }
                    // Cut the speculative local path at its first outgoing
                    // boundary. The next iteration checks actual support.
                    var crossing:Double?
                    for span in result.intervals {
                        if let t=region.firstCrossing(position:span.start.position,velocity:span.start.velocity,
                            acceleration:span.acceleration,horizon:span.duration,direction:.leaving) {
                            let absolute=span.start.time+t
                            if absolute>time { crossing=absolute;break }
                        }
                    }
                    if let crossing,crossing<time+dt {
                        result=try local.run(from:owner.state,duration:crossing-time,maxStep:maxLocalStep)
                    }
                }
                guard let predictedEnd=result.states.last else { throw LocalIntegrationFailure.eventBudget }
                let acceptedTime=min(predictedEnd.time,maxTime)
                var accepted:[LocalPocketSimulation.Interval]=[]
                for span in result.intervals {
                    let begin=max(time,span.start.time),end=min(acceptedTime,span.end.time)
                    guard end>begin,let start=span.sample(at:begin),let finish=span.sample(at:end) else { continue }
                    accepted.append(.init(start:start,duration:end-begin,acceleration:span.acceleration,
                        angularAcceleration:span.angularAcceleration,end:finish))
                }
                guard let end=accepted.last?.end,end.time>time else { throw LocalIntegrationFailure.eventBudget }
                try localOwnership.commit(states:[name:end],revisions:[name:owner.revision])
                if acceptedTime<predictedEnd.time {
                    pendingLocalResult=(localOwnership.entries[name]!.revision,pocketID,result)
                } else { pendingLocalResult=nil }
                trajectoryRecorder.recordLocalIntervals(ballName:name,intervals:accepted)
                publish(end);recordSnapshot();continue
            }
            guard let ball=balls[name],!ball.isPocketed else { break }
            let remaining=maxTime-time
            let acceleration=EngineNumerics.acceleration(for:ball)
            let p=vector(ball.position),v=vector(ball.velocity),a=vector(acceleration)
            var entry:(id:String,dt:Double)?
            for mesh in asset.pockets {
                let region=asset.regionsByPocketID[mesh.pocketID]!
                let departure=region.firstCrossing(position:p,velocity:v,acceleration:a,horizon:remaining,direction:.leaving)
                let crossing=region.contains(p) && departure != 0 ? 0 :
                    region.firstCrossing(position:p,velocity:v,acceleration:a,horizon:remaining,direction:.entering)
                if let crossing,crossing<=remaining,crossing<(entry?.dt ?? .infinity) { entry=(mesh.pocketID,crossing) }
            }
            if entry == nil && ball.state == .stationary { break }
            eventCache.clear()
            let event=findNextEvent(maxTimeRemaining:Float(remaining),excluding:Set(localOwnership.entries.keys))
            let enter=entry.map{$0.dt<=Double(event?.time ?? .infinity)} ?? false
            let dt=enter ? entry!.dt : min(remaining,Double(event?.time ?? .infinity))
            if dt>0 { balls[name]=evolvePlanarBall(ball,dt:Float(dt));time+=dt;currentTime=Float(time);spatialTime=time }
            if enter,let entry {
                let evolved=balls[name]!
                let state=LocalPocketSimulation.State(time:time,position:p+v*dt+a*(0.5*dt*dt),
                    velocity:vector(evolved.velocity),omega:vector(evolved.angularVelocity))
                try localOwnership.enter(ballName:name,pocketID:entry.id,state:state)
                trajectoryRecorder.recordLocalHandoff(.init(ballName:name,pocketID:entry.id,kind:.entered,state:state))
                publish(state)
            } else if let event,Double(event.time)<=dt {
                if case .pocket=event.type { throw LocalIntegrationFailure.uncoveredCapture }
                resolveEvent(event)
            }
            recordSnapshot()
        }
        spatialTime=time;currentTime=Float(time)
    }

    /// Mixed-group validation entry. Contact coefficients are explicit until
    /// the spatial material contract is calibrated for production rollout.
    /// Constraint normals point B -> A. Match the cross-owner event contract:
    /// resting or separating support is not a new rule-level collision.
    static func spatialImpactEvents(names:[String],incoming:[LocalPocketSimulation.State],
                                    constraints:[SpatialBallContact.Constraint])->[PhysicsEventType] {
        constraints.compactMap { c in
            guard let b=c.b else { return nil }
            let relative=incoming[c.a].velocity-incoming[b].velocity
            let closing=relative.x*c.normal.x+relative.y*c.normal.y+relative.z*c.normal.z
            guard closing<0 else { return nil }
            return .ballBall(ballA:names[c.a],ballB:names[b])
        }
    }

    @discardableResult
    func simulateMixedWithLocalPockets(maxTime:Double,maxStep:Double=0.0025,
                                      pairRestitution:Double,pairFriction:Double,maxEvents:Int=100000,
                                      includesExterior:Bool=false,
                                      collectsPocketedBalls:Bool=false,
                                      ballMaterial:SpatialBallContact.MaterialSource = .supplied,
                                      staticMaterial:PocketStaticMaterial = .prototype,
                                      earlyStopBallNames:Set<String>? = nil,
                                      stopAfterContactBetween:(String,String)? = nil,
                                      maxResolvedEvents:Int? = nil,
                                      rejectCushionBeforeAnyContactFor:String? = nil) throws -> Termination {
        // Experimental spatial contacts do not yet carry the planar audio facts contract.
        trajectoryRecorder.hasContactSoundFacts = false
        typealias V=SIMD3<Double>
        typealias State=LocalPocketSimulation.State
        func v(_ x:SCNVector3)->V { V(Double(x.x),Double(x.y),Double(x.z)) }
        func scn(_ x:V)->SCNVector3 { SCNVector3(Float(x.x),Float(x.y),Float(x.z)) }
        func length(_ x:V)->Double { sqrt(x.x*x.x+x.y*x.y+x.z*x.z) }
        var time=spatialTime ?? Double(currentTime)
        guard maxTime.isFinite,maxTime>=time,Float(maxTime).isFinite,maxStep.isFinite,maxStep>0,maxEvents>0,
              pairRestitution.isFinite,(0...1).contains(pairRestitution),pairFriction.isFinite,pairFriction>=0,
              pendingLocalResult == nil,(maxResolvedEvents ?? 0)>=0 else { throw LocalIntegrationFailure.invalidInput }
        guard time<maxTime else { return .timeLimit }
        let asset=try PocketGeometryAsset.load(),radius=Double(BallPhysics.radius)
        let surfaceRoles=try asset.surfaceRoles()
        let collection=collectsPocketedBalls ? try asset.captureBoundaries() : [:]
        guard Set(asset.regionsByPocketID.keys)==Set(tableGeometry.pockets.map(\.id)),
              tableGeometry.pockets.allSatisfy({p in
                  guard let r=asset.regionsByPocketID[p.id] else { return false }
                  return r.center.x==Double(p.center.x) && r.center.z==Double(p.center.z)
              }) else { throw LocalIntegrationFailure.geometryMismatch }
        let solver = try includesExterior
            ? SpatialPracticeGeometry.solver(asset:asset,material:staticMaterial,ballMaterial:ballMaterial)
            : asset.localSimulation(material:staticMaterial,ballMaterial:ballMaterial)
        func state(_ ball:BallState,at t:Double)->State {
            .init(time:t,position:v(ball.position),velocity:v(ball.velocity),omega:v(ball.angularVelocity))
        }
        func mirror(_ name:String,_ s:State) {
            var ball=balls[name]!
            ball.position=scn(s.position);ball.velocity=scn(s.velocity);ball.angularVelocity=scn(s.omega)
            ball.state = .sliding;balls[name]=ball
        }
        if pendingMixedStep == nil {
            for name in ballOrder where localOwnership.entries[name] == nil {
                guard let ball=balls[name],!ball.isPocketed else { continue }
                let heightError=abs(Double(ball.position.y)-(Double(asset.surfaceY)+radius))
                if ball.velocity.y != 0 || heightError>4*solver.tolerance {
                    let initial=state(ball,at:time)
                    try localOwnership.enter(ballName:name,domain:.airborne,state:initial)
                    trajectoryRecorder.recordLocalHandoff(.init(ballName:name,domain:.airborne,kind:.entered,state:initial))
                }
            }
        }
        func affected(_ type:PhysicsEventType)->Set<String> {
            switch type {
            case .ballBall(let a,let b): return [a,b]
            case .ballCushion(let ball,_,_),.transition(let ball,_,_),.pocket(let ball,_): return [ball]
            }
        }
        var termination:Termination = .timeLimit
        let firstResolvedEvent=resolvedEvents.count
        var epochs=0
        var phaseClock=MixedLoopPhaseClock()
        defer { phaseClock.flush() }
        recordSnapshot()
        while time<maxTime {
            if includesExterior,pendingMixedStep == nil {
                let exits=ballOrder.filter { name in
                    guard let ball=balls[name],!ball.isPocketed else { return false }
                    return !SpatialPracticeGeometry.contains(localOwnership.entries[name]?.state.position ?? v(ball.position))
                }
                for name in exits {
                    guard let ball=balls[name] else { continue }
                    let boundary=SpatialPracticeGeometry.exitState(trajectoryRecorder.localIntervalsByBallName[name] ?? [],fallback:state(ball,at:time))
                    trajectoryRecorder.recordSpatialDomainExit(ballName:name,state:boundary)
                    localOwnership.leaveSpatialDomain(ballName:name)
                    balls.removeValue(forKey:name);ballOrder.removeAll { $0 == name }
                    ballInputRevision+=1;eventCache.clear()
                }
                if !exits.isEmpty,balls.values.allSatisfy({ $0.isPocketed || $0.state == .stationary }) && localOwnership.entries.isEmpty {
                    termination = .settled;break
                }
            }
            if predictionCancellationRequested?() == true { termination = .cancelled; break }
            if rejectsDirectCandidate(cue: rejectCushionBeforeAnyContactFor) {
                termination = .candidateRejected; break
            }
            if let limit=maxResolvedEvents,resolvedEvents.count-firstResolvedEvent>=limit {
                termination = .eventLimit;break
            }
            let tSettle=MixedLoopPhaseClock.now()
            let allLocallySettled = pendingMixedStep == nil && !localOwnership.entries.isEmpty &&
               ballOrder.allSatisfy({ name in
                   guard let ball=balls[name],!ball.isPocketed else { return true }
                   if let owner=localOwnership.entries[name] {
                       // Friction can leave sub-roundoff residuals instead of
                       // exact zero. Compare rim speed in the same units as v.
                       let roundoff=64*Double.ulpOfOne
                       guard length(owner.state.velocity)<=roundoff, length(owner.state.omega)*radius<=roundoff else { return false }
                       if solver.planarSupport(from:owner.state,surfaceY:Double(asset.surfaceY)) != nil { return true }
                       // A pocket lip can support static moment balance without
                       // being a horizontal bed. Require an accepted equilibrium
                       // interval, not merely an instant of zero velocity.
                       guard let span=trajectoryRecorder.localIntervalsByBallName[name]?.last,
                             span.end.time==owner.state.time,span.end.position==owner.state.position,
                             span.duration>0 else { return false }
                       let accelerationRoundoff=roundoff*max(1,Double(TablePhysics.gravity))
                       return length(span.start.velocity)<=roundoff && length(span.start.omega)*radius<=roundoff &&
                           length(span.acceleration)<=accelerationRoundoff &&
                           length(span.angularAcceleration)*radius<=accelerationRoundoff &&
                           length(span.end.position-span.start.position)<=roundoff*max(1,length(span.end.position))
                   }
                   return ball.state == .stationary &&
                       !asset.regionsByPocketID.values.contains(where:{$0.contains(v(ball.position))})
               })
            phaseClock.add(.settleCheck,since:tSettle)
            if allLocallySettled {
                var resting:[String:State]=[:],revisions:[String:UInt64]=[:]
                for (name,owner) in localOwnership.entries {
                    var stopped=owner.state
                    stopped.velocity = .zero;stopped.omega = .zero
                    resting[name]=stopped;revisions[name]=owner.revision
                    mirror(name,stopped);balls[name]!.state = .stationary
                }
                try localOwnership.commit(states:resting,revisions:revisions)
                recordSnapshot()
                termination = .settled;break
            }
            // The planar range proof omits gravitational potential energy.
            // Reuse it only after all active spatial owners have returned.
            if let interest=earlyStopBallNames,pendingMixedStep == nil,localOwnership.entries.isEmpty,
               balls.values.allSatisfy({ball in ball.isPocketed ||
                   (ball.position.y==asset.surfaceY+BallPhysics.radius && ball.velocity.y==0 &&
                    !asset.regionsByPocketID.values.contains(where:{$0.contains(v(ball.position))}))}),
               canEarlyStop(interest:interest) { termination = .interestResolved; break }
            let acceptedEventStart=resolvedEvents.count
            epochs+=1
            guard epochs<=maxEvents else { throw LocalIntegrationFailure.eventBudget }
            if let pending=pendingMixedStep {
                let tCommit=MixedLoopPhaseClock.now()
                phaseClock.tick(.commitEpochs)
                defer { phaseClock.add(.commit,since:tCommit) }
                guard pending.inputRevision==ballInputRevision,pending.maxStep==maxStep,
                      pending.collectsPocketedBalls==collectsPocketedBalls,
                      pending.ballMaterial==ballMaterial,
                      pending.staticMaterial==staticMaterial,
                      pending.restitution==pairRestitution,pending.friction==pairFriction,
                      pending.revisions.allSatisfy({localOwnership.entries[$0.key]?.revision==$0.value}) else {
                    throw LocalPocketOwnership.Failure.staleUpdate
                }
                let stop=min(maxTime,pending.end),complete=stop==pending.end
                var localEnd:[String:State]=[:]
                if complete { localEnd=pending.localEnd }
                else {
                    for (name,result) in pending.predictions {
                        guard let span=result.intervals.first(where:{$0.start.time<=stop && $0.end.time>=stop}),
                              let s=span.sample(at:stop) else { throw LocalIntegrationFailure.invalidInput }
                        localEnd[name]=s
                    }
                }
                var updated=localOwnership
                if complete {
                    for name in ballOrder {
                        if let id=pending.promoted[name],let s=localEnd[name] {
                            try updated.enter(ballName:name,domain:id,state:s)
                        }
                    }
                }
                if !localEnd.isEmpty {
                    let revisions=Dictionary(uniqueKeysWithValues:localEnd.keys.map{($0,updated.entries[$0]!.revision)})
                    try updated.commit(states:localEnd,revisions:revisions)
                }
                localOwnership=updated
                for (name,start) in pending.planarStart {
                    balls[name]=complete ? pending.planarEnd[name]! : evolvePlanarBall(start,dt:Float(stop-pending.start))
                }
                for name in ballOrder {
                    guard let end=localEnd[name] else { continue }
                    if complete,let id=pending.promoted[name] {
                        trajectoryRecorder.recordLocalHandoff(.init(ballName:name,domain:id,kind:.entered,state:end))
                    }
                    if let result=pending.predictions[name] {
                        var accepted:[LocalPocketSimulation.Interval]=[]
                        for span in result.intervals {
                            let begin=max(time,span.start.time),finish=min(stop,span.end.time)
                            guard finish>begin,let a=span.sample(at:begin),let b=span.sample(at:finish) else { continue }
                            accepted.append(.init(start:a,duration:finish-begin,acceleration:span.acceleration,
                                angularAcceleration:span.angularAcceleration,end:finish==stop ? end:b))
                        }
                        trajectoryRecorder.recordLocalIntervals(ballName:name,intervals:accepted)
                    }
                    mirror(name,end)
                }
                var emitted=pending.emittedStaticCounts
                var contacts:[TrajectoryRecorder.LocalStaticContact]=[]
                for name in ballOrder {
                    guard let source=pending.staticContacts[name] else { continue }
                    let begin=emitted[name,default:0]
                    var count=begin
                    for contact in source.dropFirst(begin) {
                        guard contact.time<=stop else { break }
                        contacts.append(.init(ballName:name,geometryID:"table-contact-geometry",contact:contact));count+=1
                    }
                    emitted[name]=count
                }
                for contact in contacts.sorted(by:{$0.contact.time<$1.contact.time}) {
                    trajectoryRecorder.recordLocalStaticContact(contact)
                    guard surfaceRoles.indices.contains(contact.contact.surface),
                          surfaceRoles[contact.contact.surface] == .cushion else { continue }
                    let t=contact.contact.time,name=contact.ballName,n=contact.contact.normal
                    let horizontal=sqrt(n.x*n.x+n.z*n.z)
                    guard horizontal>0 else { continue }
                    let sample=pending.predictions[name]?.intervals.last(where:{$0.start.time<=t && $0.end.time>=t})?.sample(at:t,beforeEndpoint:true)
                    // Newly promoted neighbours have no earlier local path.
                    let state=sample ?? pending.localEnd[name]
                    guard let state,state.time==t,
                          let cushion=tableGeometry.nearestCushionIndex(to:state.position-n*radius) else {
                        throw LocalIntegrationFailure.invalidInput
                    }
                    if spatialCushionEventKeys.insert(.init(ball:name,time:t,cushion:cushion)).inserted {
                        resolvedEvents.append(.ballCushion(ball:name,cushionIndex:cushion,normal:SCNVector3(Float(n.x/horizontal),0,Float(n.z/horizontal))))
                        resolvedEventTimes.append(Float(t))
                    }
                }
                time=stop;spatialTime=time;currentTime=Float(time);eventCache.clear()
                if complete {
                    pendingMixedStep=nil
                    for event in pending.pairEvents {
                        resolvedEvents.append(event);resolvedEventTimes.append(Float(time))
                        if firstBallBallCollisionTime == nil { firstBallBallCollisionTime=Float(time) }
                    }
                    if let entry=pending.entry {
                        let s=state(balls[entry.name]!,at:time)
                        try localOwnership.enter(ballName:entry.name,pocketID:entry.id,state:s)
                        trajectoryRecorder.recordLocalHandoff(.init(ballName:entry.name,pocketID:entry.id,kind:.entered,state:s))
                    }
                    if let event=pending.event {
                        if case .pocket=event.type { throw LocalIntegrationFailure.uncoveredCapture }
                        resolveEvent(event)
                    }
                    if let capture=pending.capture {
                        guard let owner=localOwnership.entries[capture.name] else { throw LocalIntegrationFailure.invalidInput }
                        let end=try localOwnership.completeCapture(ballName:capture.name,pocketID:capture.id,revision:owner.revision)
                        try trajectoryRecorder.recordConfirmedCapture(.init(ballName:capture.name,pocketID:capture.id,
                            geometryVersion:capture.geometryVersion,state:end))
                        guard let boundary=collection[capture.id] else { throw LocalIntegrationFailure.geometryMismatch }
                        let tail=try PocketCollectionTail(start:end,restingCenterY:boundary.restingCenterY,
                                                          gravity:Double(TablePhysics.gravity))
                        try trajectoryRecorder.recordCollectionTail(ballName:capture.name,tail:tail)
                        balls[capture.name]!.state = .pocketed
                        balls[capture.name]!.velocity=SCNVector3Zero
                        balls[capture.name]!.angularVelocity=SCNVector3Zero
                        resolvedEvents.append(.pocket(ball:capture.name,pocketId:capture.id))
                        resolvedEventTimes.append(Float(time))
                    }
                } else {
                    var remaining=pending
                    remaining.emittedStaticCounts=emitted
                    remaining.revisions=Dictionary(uniqueKeysWithValues:localOwnership.entries.map{($0.key,$0.value.revision)})
                    pendingMixedStep=remaining
                }
                recordSnapshot()
                if resolvedEvents.dropFirst(acceptedEventStart).contains(where:{
                    isContactStopEvent($0,pair:stopAfterContactBetween)
                }) { termination = .contactResolved; break }
                continue
            }
            // A supported ball may return only after leaving its region and
            // separating from the spatial contact group.
            let tReturn=MixedLoopPhaseClock.now()
            var returnedToPlanar=false
            for name in ballOrder {
                guard let owner=localOwnership.entries[name] else { continue }
                let touching=localOwnership.entries.contains { other in
                    other.key != name && length(other.value.state.position-owner.state.position)<=2*radius+4*solver.tolerance
                }
                guard !touching else { continue }
                let returned:State?
                switch owner.domain {
                case .airborne:
                    returned=try localOwnership.returnAirborneToPlanar(ballName:name,revision:owner.revision,
                        solver:solver,surfaceY:Double(asset.surfaceY))
                case .pocket(let id):
                    guard let region=asset.regionsByPocketID[id] else { throw LocalIntegrationFailure.geometryMismatch }
                    returned=try localOwnership.returnToPlanar(ballName:name,pocketID:id,
                        revision:owner.revision,solver:solver,region:region,surfaceY:Double(asset.surfaceY))
                }
                if let returned {
                    mirror(name,returned);balls[name]!.state=EngineNumerics.determineMotionState(balls[name]!)
                    trajectoryRecorder.recordLocalHandoff(.init(ballName:name,domain:owner.domain,kind:.returned,state:returned))
                    returnedToPlanar=true
                }
            }
            // Spatial practice must publish the new analytical motion owner at
            // the handoff time. The preceding local mirror is tagged sliding;
            // evolving that stale frame with zero slip freezes a rolling ball
            // until the next event. Legacy planar/pocket recorders are unchanged.
            if includesExterior && returnedToPlanar { recordSnapshot() }
            phaseClock.add(.returnCheck,since:tReturn)
            eventCache.clear()
            let owners=Set(localOwnership.entries.keys)
            phaseClock.tick(owners.isEmpty ? .epochsNoLocalOwner : .epochsLocalOwnerActive)
            // Local integration needs small steps only while a local owner is
            // active. Else retain the existing planar motion budget; the exact
            // region crossing below still interrupts before pocket takeover.
            let tPlanar=MixedLoopPhaseClock.now()
            let planarCap=EngineNumerics.adaptiveEvolveCap(balls:getAllBalls(),
                minX:tableBounds.minX,maxX:tableBounds.maxX,
                minZ:tableBounds.minZ,maxZ:tableBounds.maxZ,pockets:tableGeometry.pockets)
            let stepCap=owners.isEmpty ? Double(planarCap) : maxStep
            let event=findNextEvent(maxTimeRemaining:Float(stepCap),excluding:owners)
            phaseClock.add(owners.isEmpty ? .planarEventsIdle : .planarEventsLocalActive,since:tPlanar)
            var horizon=min(stepCap,Double(event?.time ?? .infinity))
            var entry:(name:String,id:String,dt:Double)?
            let tRegion=MixedLoopPhaseClock.now()
            for name in ballOrder where !owners.contains(name) {
                guard let ball=balls[name],!ball.isPocketed else { continue }
                let p=v(ball.position),velocity=v(ball.velocity),a=v(EngineNumerics.acceleration(for:ball))
                for mesh in asset.pockets {
                    let region=asset.regionsByPocketID[mesh.pocketID]!
                    let departure=region.firstCrossing(position:p,velocity:velocity,acceleration:a,horizon:horizon,direction:.leaving)
                    let dt=region.contains(p) && departure != 0 ? 0 : region.firstCrossing(position:p,velocity:velocity,
                        acceleration:a,horizon:horizon,direction:.entering)
                    if let dt,dt<(entry?.dt ?? .infinity) { entry=(name,mesh.pocketID,dt) }
                }
            }
            phaseClock.add(.regionScan,since:tRegion)
            if let entry { horizon=min(horizon,entry.dt) }
            if horizon==0 {
                if let entry,entry.dt==0 {
                    let s=state(balls[entry.name]!,at:time)
                    try localOwnership.enter(ballName:entry.name,pocketID:entry.id,state:s)
                    trajectoryRecorder.recordLocalHandoff(.init(ballName:entry.name,pocketID:entry.id,kind:.entered,state:s))
                }
                if let event,event.time==0,affected(event.type).isDisjoint(with:Set(localOwnership.entries.keys)) {
                    if case .pocket=event.type { throw LocalIntegrationFailure.uncoveredCapture }
                    resolveEvent(event)
                }
                recordSnapshot()
                if resolvedEvents.dropFirst(acceptedEventStart).contains(where:{
                    isContactStopEvent($0,pair:stopAfterContactBetween)
                }) { termination = .contactResolved; break }
                continue
            }
            if owners.isEmpty && entry == nil && balls.values.allSatisfy({$0.isPocketed || $0.state == .stationary}) { termination = .settled; break }
            if !owners.isEmpty { horizon=min(horizon,maxStep) }
            let names=ballOrder.filter{owners.contains($0)}
            var predictions:[String:LocalPocketSimulation.Result]=[:]
            var localEnd:[String:State]=[:]
            var pairEvents:[PhysicsEventType]=[]
            var stop=time+horizon
            let tLocal=MixedLoopPhaseClock.now()
            if !names.isEmpty {
                let start=names.map{localOwnership.entries[$0]!.state}
                let trial=try solver.advanceTogether(from:start,duration:horizon,maxStep:maxStep,
                                                     pairRestitution:pairRestitution,pairFriction:pairFriction)
                stop=trial.time
                if !trial.constraints.isEmpty {
                    let incoming=try names.indices.map { i -> State in
                        if trial.time==start[i].time { return start[i] }
                        guard let span=trial.intervals[i].last(where:{$0.start.time<=trial.time && $0.end.time>=trial.time}),
                              let state=span.sample(at:trial.time,beforeEndpoint:true) else {
                            throw LocalIntegrationFailure.invalidInput
                        }
                        return state
                    }
                    pairEvents=Self.spatialImpactEvents(names:names,incoming:incoming,constraints:trial.constraints)
                }
                for i in names.indices {
                    predictions[names[i]] = .init(states:[start[i],trial.states[i]],contacts:trial.staticContacts[i],maxCorrection:0,
                                                   rejectedSteps:trial.rejectedTrials,intervals:trial.intervals[i])
                    localEnd[names[i]]=trial.states[i]
                }
            }
            phaseClock.add(.localAdvance,since:tLocal)
            var capture:(name:String,id:String,geometryVersion:String,time:Double)?
            let tCapture=MixedLoopPhaseClock.now()
            if collectsPocketedBalls {
                for name in names {
                    guard let owner=localOwnership.entries[name],let prediction=predictions[name] else { continue }
                    let pocketIDs=owner.pocketID.map{[$0]} ?? tableGeometry.pockets.map(\.id)
                    for pocketID in pocketIDs {
                    guard let boundary=collection[pocketID] else { continue }
                    for span in prediction.intervals {
                        guard let candidate=boundary.firstCandidate(in:span),candidate.time<=stop,
                              candidate.time<(capture?.time ?? .infinity) else { continue }
                        var others:[State]=[]
                        for other in ballOrder where other != name && !(balls[other]?.isPocketed ?? true) {
                            if let path=predictions[other] {
                                guard let interval=path.intervals.first(where:{$0.start.time<=candidate.time && $0.end.time>=candidate.time}),
                                      let sampled=interval.sample(at:candidate.time) else { throw LocalIntegrationFailure.invalidInput }
                                others.append(sampled)
                            } else {
                                others.append(state(evolvePlanarBall(balls[other]!,dt:Float(candidate.time-time)),at:candidate.time))
                            }
                        }
                        if boundary.isClearOfActiveBalls(candidate,others:others,positionUncertainty:4*solver.tolerance) {
                            capture=(name,pocketID,boundary.geometryVersion,candidate.time)
                        }
                    }
                    }
                }
                if let capture,capture.time<stop {
                    stop=capture.time;pairEvents=[]
                    for name in names {
                        guard let interval=predictions[name]!.intervals.first(where:{$0.start.time<=stop && $0.end.time>=stop}),
                              let sampled=interval.sample(at:stop) else { throw LocalIntegrationFailure.invalidInput }
                        localEnd[name]=sampled
                    }
                }
            }
            phaseClock.add(.captureScan,since:tCapture)
            let tCross=MixedLoopPhaseClock.now()
            let cross=stop>time && !names.isEmpty ? try firstLocalPlanarContact(local:predictions,until:stop) : nil
            phaseClock.add(.crossDetect,since:tCross)
            if let cross { stop=cross.time;capture=nil }
            let startTime=time
            let dt=stop-time
            let tBook=MixedLoopPhaseClock.now()
            var evolved:[String:BallState]=[:]
            for name in ballOrder where !owners.contains(name) {
                evolved[name]=evolvePlanarBall(balls[name]!,dt:Float(dt))
            }
            phaseClock.add(.bookkeeping,since:tBook)
            var promoted:[String:LocalPocketOwnership.Domain]=[:]
            var promotedContacts:[String:[LocalPocketSimulation.Contact]]=[:]
            let tGroup=MixedLoopPhaseClock.now()
            if let cross {
                var group=names,states:[State]=[],accelerations:[V]=[]
                for name in names {
                    guard let span=predictions[name]!.intervals.first(where:{$0.start.time<=stop && $0.end.time>=stop}),
                          let s=span.sample(at:stop,beforeEndpoint:true) else { throw LocalIntegrationFailure.invalidInput }
                    states.append(s);accelerations.append(span.acceleration)
                }
                // Transitive touching neighbours join the same impulse solve.
                // Full-table geometry supplies their support outside the pocket.
                var i=0
                while i<group.count {
                    for name in ballOrder where !group.contains(name) && !(evolved[name]?.isPocketed ?? true) {
                        var s=state(evolved[name]!,at:stop)
                        if name==cross.planarBall { s=cross.planarState }
                        let rounding=64*Double.ulpOfOne*max(1,length(s.position),length(states[i].position))
                        if name==cross.planarBall || length(s.position-states[i].position)<=2*radius+rounding {
                            let id=name==cross.planarBall ? localOwnership.entries[cross.localBall]!.domain :
                                (localOwnership.entries[group[i]]?.domain ?? promoted[group[i]]!)
                            promoted[name]=id;group.append(name);states.append(s)
                            accelerations.append(v(EngineNumerics.acceleration(for:balls[name]!)))
                        }
                    }
                    i+=1
                }
                let response=try solver.resolveContactGroup(states,accelerations:accelerations,
                    pairRestitution:pairRestitution,pairFriction:pairFriction)
                pairEvents=Self.spatialImpactEvents(names:group,incoming:states,constraints:response.constraints)
                for i in group.indices {
                    let name=group[i]
                    localEnd[name]=response.states[i]
                    if let prediction=predictions[name] {
                        predictions[name] = .init(states:prediction.states,
                            contacts:prediction.contacts.filter{$0.time<stop}+response.staticContacts[i],
                            maxCorrection:prediction.maxCorrection,rejectedSteps:prediction.rejectedSteps,intervals:prediction.intervals)
                    } else { promotedContacts[name]=response.staticContacts[i] }
                }
            }
            phaseClock.add(.contactGroup,since:tGroup)
            let tPending=MixedLoopPhaseClock.now()
            defer { phaseClock.add(.bookkeeping,since:tPending) }
            let dueEntry:(name:String,id:String)? = cross == nil && entry.map({stop==startTime+$0.dt}) == true
                ? (entry!.name,entry!.id) : nil
            var finalOwners=owners.union(promoted.keys)
            if let dueEntry { finalOwners.insert(dueEntry.name) }
            // Independent events remain due even when a different ball enters
            // local ownership or collides at this same absolute instant.
            let dueEvent:PhysicsEvent? = event.flatMap { candidate in
                stop==startTime+Double(candidate.time) && affected(candidate.type).isDisjoint(with:finalOwners) ? candidate:nil
            }
            pendingMixedStep=PendingMixedStep(start:startTime,end:stop,predictions:predictions,
                staticContacts:predictions.mapValues(\.contacts).merging(promotedContacts,uniquingKeysWith:{$1}),localEnd:localEnd,
                planarStart:Dictionary(uniqueKeysWithValues:ballOrder.filter{!owners.contains($0)}.map{($0,balls[$0]!)}),
                planarEnd:evolved,promoted:promoted,pairEvents:pairEvents,entry:dueEntry,event:dueEvent,
                capture:capture.map{($0.name,$0.id,$0.geometryVersion)},collectsPocketedBalls:collectsPocketedBalls,
                ballMaterial:ballMaterial,
                staticMaterial:staticMaterial,
                maxStep:maxStep,restitution:pairRestitution,friction:pairFriction,inputRevision:ballInputRevision,
                revisions:Dictionary(uniqueKeysWithValues:localOwnership.entries.map{($0.key,$0.value.revision)}))

        }
        spatialTime=time;currentTime=Float(time)
        return termination
    }

    // Table geometry bounds
    private let tableBounds: (minX: Float, maxX: Float, minZ: Float, maxZ: Float)

    // Event cache
    private let eventCache = EventCache()

    // Trajectory recorder
    private let trajectoryRecorder: TrajectoryRecorder = {
        let recorder = TrajectoryRecorder()
        recorder.hasContactSoundFacts = true
        return recorder
    }()

    // Table geometry for collision detection
    private let tableGeometry: TableGeometry

    // Resolved events history (for game rules and audio)
    private(set) var resolvedEvents: [PhysicsEventType] = []

    /// 每个 resolvedEvent 对应的绝对模拟时间（与 resolvedEvents 等长，下标一一对应）
    private(set) var resolvedEventTimes: [Float] = []

    /// 首次球-球碰撞的模拟时间（用于相机延迟切换观察视角）
    private(set) var firstBallBallCollisionTime: Float?

    /// Initialize engine with table geometry
    init(tableGeometry: TableGeometry) {
        self.tableGeometry = tableGeometry

        // Calculate table bounds from inner dimensions
        let halfLength = TablePhysics.innerLength / 2
        let halfWidth = TablePhysics.innerWidth / 2

        tableBounds = (
            minX: -halfLength,
            maxX: halfLength,
            minZ: -halfWidth,
            maxZ: halfWidth
        )
    }

    /// Begin a fresh simulation at an existing shot's absolute clock.
    /// This restores time only; callers must supply validated supported ball
    /// states and retain the preceding spatial records separately.
    convenience init(tableGeometry: TableGeometry, startingAt time: Double) throws {
        guard time.isFinite, time >= 0, Float(time).isFinite else {
            throw LocalIntegrationFailure.invalidInput
        }
        self.init(tableGeometry: tableGeometry)
        currentTime = Float(time)
        spatialTime = time
    }

    /// Add or update a ball state
    func setBall(_ ball: BallState) {
        ballInputRevision+=1
        if balls[ball.name] == nil { ballOrder.append(ball.name) }
        balls[ball.name] = ball
    }

    /// Get ball state by name
    func getBall(_ name: String) -> BallState? {
        return balls[name]
    }

    /// Get all ball states（按插入有序返回，确定性）
    func getAllBalls() -> [BallState] {
        return ballOrder.compactMap { balls[$0] }
    }

    /// Run simulation until maxEvents or maxTime is reached.
    /// - Parameter highFidelityBounds: 仅**展示用最终模拟**置 true → 启用近库自适应子步（ADR-P10-07），
    ///   让贴墙帧足够密、回放轨迹不外推穿墙。求解器的数十次短模拟保持 false（用固定 `maxEvolveStep`
    ///   粗步，避免把每杆求解拖慢一个数量级）——其只需结果（进/吃库/方向），且引擎级方向兜底/settle
    ///   收袋（见 `enforceTableBounds`，**始终生效**）已保证结果正确性（球不会停在台外）。
    /// - Parameter earlyStopBallNames: 反解搜索早停（B1，性能优化方案）：非 nil 时，当这些「兴趣球」
    ///   全部落袋/停稳，且其余仍在运动的球按**能量上界行程**（含碰撞链式接力）不可能再触及任何兴趣球
    ///   时提前结束模拟。保守判据 ⇒ **兴趣球的终态与不早停逐位一致**；代价是其余球的末位可能停在
    ///   「仍在滚动」的中间帧（走位反解不消费它们）。展示用最终模拟必须保持 nil。
    /// - Parameter stopAfterContactBetween: 瞄准评分专用早停（B1）：非 nil 时，两球间**首次碰撞**
    ///   解算并记帧后立即结束。瞄准评分只消费「碰前事件 + 碰后第一帧方向」——碰撞发生 ⇒ 之后的
    ///   演进对评分零贡献，直接截断；碰撞不发生 ⇒ 永不触发，回退整程模拟。评分值与整程逐位一致。
    @discardableResult
    func simulate(maxEvents: Int = 1000, maxTime: Float = 10.0, highFidelityBounds: Bool = false,
                  earlyStopBallNames: Set<String>? = nil,
                  stopAfterContactBetween: (String, String)? = nil,
                  rejectCushionBeforeAnyContactFor: String? = nil) -> Termination {
        trajectoryRecorder.hasPlanarAnalysisFacts = true
        PerformanceProfiler.begin(ProfilerLabel.simulate)
        defer { PerformanceProfiler.end(ProfilerLabel.simulate) }

        if predictionCancellationRequested?() == true { return .cancelled }

        for ball in getAllBalls() where !ball.isPocketed {
            let budget = 8 * max(ball.position.x.ulp, ball.position.z.ulp)
            if EngineNumerics.planarIntrusions(position: ball.position, geometry: tableGeometry).contains(where: { $0.depth > budget }) {
                return .failed("Initial ball intersects finite cushion: \(ball.name)")
            }
        }
        // Run a more thorough initial separation before the first event search.
        // A single pass of 6 iterations is not enough for a densely packed rack where
        // ball positions may carry up to ~16 mm of initial overlap. 50 iterations with
        // a convergence check handles even the worst-case rack layouts.
        separateOverlappingBalls(maxIterations: 50)
        recordSnapshot()
        var eventCount = 0
        var zeroTimeEventStreak = 0

        while eventCount < maxEvents && currentTime < maxTime {
            if predictionCancellationRequested?() == true { return .cancelled }
            if let reason = planarGeometryFailure { return .failed(reason) }
            if rejectsDirectCandidate(cue: rejectCushionBeforeAnyContactFor) { return .candidateRejected }
            // Zero-duration transitions can finish a ball at this same instant.
            // Once every ball is at rest, do not append an artificial maxTime tail.
            if balls.values.allSatisfy({ $0.isPocketed || $0.state == .stationary }) { return validatedPlanarRest() }
            // Find next event
            PerformanceProfiler.begin(ProfilerLabel.findNextEvent)
            let nextEvent = findNextEvent(maxTimeRemaining: maxTime - currentTime)
            PerformanceProfiler.end(ProfilerLabel.findNextEvent)

            guard let nextEvent else {
                // No more events, advance to maxTime
                let dt = maxTime - currentTime
                evolveAllBalls(dt: dt)
                currentTime = maxTime
                recordSnapshot()
                break
            }

            // Advance all balls to event time (relative time)
            let dt = nextEvent.time
            guard dt > 0 else {
                // Event at current time or in past, resolve immediately
                zeroTimeEventStreak += 1
                resolveEvent(nextEvent)
                invalidateCache(for: nextEvent)
                recordSnapshot()
                eventCount += 1
                if isContactStopEvent(nextEvent, pair: stopAfterContactBetween) { return .contactResolved }

                // A persistent unresolved contact must not be skipped by a time
                // nudge: doing so can step through a solid cushion or ball stack.
                if zeroTimeEventStreak > 80 {
                    return .failed("Repeated unresolved zero-time contacts")
                }
                continue
            }
            zeroTimeEventStreak = 0

            // 演进步长上限（ADR-P10-06 + P10-07 近库自适应子步）：若到下一事件的 dt 超过安全步长，
            // 先只推进一个安全步、记一帧、作废事件缓存后重新检测，不直接跨大步推进到事件。
            // 安全步长 = `adaptiveEvolveCap`：默认 maxEvolveStep；但若有球正朝某边界逼近（整步内会触墙），
            // 收紧到位移级（nearWallSafeStep/速度）。三重收益：
            //   (a) 漏检的袋口/jaw/喉腔角缝碰撞会在球贴墙时被重新检出（解析线交点落到有限段外的接缝漏检）；
            //   (b) recorder 帧足够密 → 回放 `TrajectoryPlayback.stateAt` 不会在空档里沿旧速度外推穿墙；
            //   (c) `enforceTableBounds` 每子步兜底，把残留越界球在 < nearWallSafeStep 内拉回并记真实帧。
            // 高保真（展示用最终模拟）：近库自适应子步 → 贴墙帧密、回放不外推穿墙。
            // 非高保真（求解器短模拟）：**不切步**（stepCap = +∞）→ 恢复 ADR-P10-06 前速度。
            //   切步本为「显示密帧 + 漏检兜底」而加；求解器只取结果量（进/方向/吃库），且 cueGhostMinDist
            //   已做段内线段-点采样、enforceTableBounds 每步兜底，无需密帧即可正确判结果。
            let stepCap = highFidelityBounds
                ? EngineNumerics.adaptiveEvolveCap(
                    balls: getAllBalls(),
                    minX: tableBounds.minX, maxX: tableBounds.maxX,
                    minZ: tableBounds.minZ, maxZ: tableBounds.maxZ,
                    pockets: tableGeometry.pockets)
                : Float.greatestFiniteMagnitude
            if dt > stepCap {
                evolveAllBalls(dt: stepCap)
                separateOverlappingBalls()
                currentTime += stepCap
                eventCache.clear()   // 从新位置重新检测：捕回从远处漏检/被 no-collision 缓存跳过的碰撞
                recordSnapshot()
                continue
            }

            PerformanceProfiler.begin(ProfilerLabel.evolveAllBalls)
            evolveAllBalls(dt: dt)
            PerformanceProfiler.end(ProfilerLabel.evolveAllBalls)

            separateOverlappingBalls()
            currentTime += dt

            // Resolve event
            PerformanceProfiler.begin(ProfilerLabel.resolveEvent)
            resolveEvent(nextEvent)
            PerformanceProfiler.end(ProfilerLabel.resolveEvent)

            // Invalidate cache for affected balls
            invalidateCache(for: nextEvent)

            // Record snapshot
            recordSnapshot()

            eventCount += 1

            // 瞄准评分早停（B1）：两具名球首次碰撞已解算并记帧 ⇒ 评分消费量齐备，截断尾部演进。
            if isContactStopEvent(nextEvent, pair: stopAfterContactBetween) { return .contactResolved }

            // 提前终止检查（Ref: pooltool event.time == np.inf → done）：
            // 每 8 步检查一次是否所有活动球已 stationary，以避免不必要的碰撞扫描。
            // 这是最主要的加速手段：开球后若球已全部静止，无需继续跑满 15s。
            if eventCount % 8 == 0 {
                let allAtRest = balls.values.allSatisfy { b in
                    b.isPocketed || b.state == .stationary
                }
                if allAtRest {
                    return validatedPlanarRest()
                }
                if let interest = earlyStopBallNames, canEarlyStop(interest: interest) {
                    return .interestResolved
                }
            }
        }
        if let reason = planarGeometryFailure { return .failed(reason) }
        if balls.values.allSatisfy({$0.isPocketed || $0.state == .stationary}) { return validatedPlanarRest() }
        // The early-stop criterion is a state predicate, not an event: a spin-only tail
        // (planar `.spinning`) can outlast `maxTime` with no further events, so the
        // periodic in-loop check never fires. Evaluate it once more before reporting
        // a horizon cutoff (W17-A: planar default made this reachable in search runs).
        if let interest = earlyStopBallNames, canEarlyStop(interest: interest) { return .interestResolved }
        return currentTime>=maxTime ? .timeLimit : .eventLimit
    }

    /// A lower-bound rejection used only once the caller already has a valid
    /// direct candidate. Match runShot's "before any ball-ball event" contract.
    private func rejectsDirectCandidate(cue: String?) -> Bool {
        guard let cue else { return false }
        for event in resolvedEvents {
            switch event {
            case .ballBall: return false
            case .ballCushion(let name, _, _) where name == cue: return true
            default: continue
            }
        }
        return false
    }

    /// 瞄准评分早停判定：本事件是否为 `pair` 两球间的球-球碰撞（无序匹配）。
    private func isContactStopEvent(_ event: PhysicsEvent, pair: (String, String)?) -> Bool {
        isContactStopEvent(event.type,pair:pair)
    }

    private func isContactStopEvent(_ event: PhysicsEventType, pair: (String, String)?) -> Bool {
        guard let (x, y) = pair else { return false }
        if case let .ballBall(a, b) = event {
            return (a == x && b == y) || (a == y && b == x)
        }
        return false
    }

    /// 早停保守判据（B1）：兴趣球全部「落袋或线速度归零（stationary/spinning 原地自转）」，
    /// 且其余运动球的**总行程预算**无法触及任何兴趣球。
    ///
    /// 行程预算 = Σ 每球动能上界行程：E/m = v²/2 + (I/m)·ω²/2 = v²/2 + R²ω²/5，全部转成线动能
    /// 后按**最宽松的滚动摩擦**减速可走 E/(μ_roll·g) 米。等质量碰撞 Σv² 不增（e≤1）、吃库只衰减
    /// ⇒ 链式接力的总路径 ≤ 该预算；接力换球每跳最多把「扰动前沿」额外推进 2R ⇒ 松弛量 = 球数·2R。
    /// 判据不满足则继续模拟——绝不改变兴趣球结果，只放弃可证明无关的尾部滚动。
    private func canEarlyStop(interest: Set<String>) -> Bool {
        let r = BallPhysics.radius
        var interestPositions: [SCNVector3] = []
        for name in interest {
            guard let b = balls[name] else { continue }   // 兴趣球不在场（如无该球）不阻塞
            if b.isPocketed { continue }
            guard b.state == .stationary || b.state == .spinning else { return false }
            interestPositions.append(b.position)
        }
        if interestPositions.isEmpty { return true }   // 兴趣球全落袋 ⇒ 命运已定

        var totalBudget: Float = 0
        var minDist = Float.greatestFiniteMagnitude
        var others = 0
        for name in ballOrder {
            guard let b = balls[name], !b.isPocketed, !interest.contains(name) else { continue }
            others += 1
            guard b.state == .sliding || b.state == .rolling else { continue }   // 原地自转不产生位移
            let v2 = b.velocity.x * b.velocity.x + b.velocity.z * b.velocity.z
            let w = b.angularVelocity
            let w2 = w.x * w.x + w.y * w.y + w.z * w.z
            let energyPerMass = v2 / 2 + r * r * w2 / 5
            totalBudget += energyPerMass / (SpinPhysics.rollingFriction * TablePhysics.gravity)
            for p in interestPositions {
                let dx = b.position.x - p.x, dz = b.position.z - p.z
                minDist = min(minDist, sqrtf(dx * dx + dz * dz))
            }
        }
        if totalBudget <= 0 { return true }   // 无运动球（仅原地自转）⇒ 兴趣球安全
        let slack = Float(others) * 2 * r + 0.05
        return totalBudget + slack < minDist - 2 * r
    }

    /// Get trajectory recorder
    func getTrajectoryRecorder() -> TrajectoryRecorder {
        return trajectoryRecorder
    }

    // MARK: - Private Methods

    /// Find the next event to occur
    func findNextEvent(maxTimeRemaining: Float, excluding:Set<String>=[]) -> PhysicsEvent? {
        var candidates: [PhysicsEvent] = []
        let names=ballOrder.filter { !excluding.contains($0) }

        // Align with pooltool: event detection always uses the remaining simulation horizon.
        // Do not shrink the search window heuristically; aggressive truncation can miss valid
        // later collisions and lead to overlap/penetration artifacts.
        let detectionMaxTime = maxTimeRemaining

        // Find next transition events. Zero is a valid analytical duration:
        // e.g. a rolling ball with no residual spin must become stationary
        // through spinning at this same instant, rather than remain stuck.
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            // Check slide-to-roll transition
            if ball.state == .sliding {
                let transitionType = "slideToRoll"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.slideToRollTime(
                        velocity: ball.velocity,
                        angularVelocity: ball.angularVelocity
                    )
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .sliding, toState: .rolling),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }

            // Check roll-to-spin transition
            if ball.state == .rolling {
                let transitionType = "rollToSpin"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.rollToSpinTime(velocity: ball.velocity)
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .rolling, toState: .spinning),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }

            // Check spin-to-stationary transition
            if ball.state == .spinning {
                let transitionType = "spinToStationary"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.spinToStationaryTime(angularVelocity: ball.angularVelocity)
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .spinning, toState: .stationary),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }
        }

        // Find ball-ball collisions
#if DEBUG
        // Each engine owns its timing start; shared labels race in parallel searches.
        let ballDetectionStart = CACurrentMediaTime()
#endif
        let ballNames = names
        for i in ballNames.indices.dropLast() {
            let nameA = ballNames[i]
            guard let ballA = balls[nameA], !ballA.isPocketed else { continue }
            for j in (i+1)..<ballNames.count {
                let nameB = ballNames[j]

                guard let ballB = balls[nameB], !ballB.isPocketed else { continue }

                // 已接触/重叠时立即触发一次碰撞，避免“穿透后只带走一点”
                if EngineNumerics.isBallPairOverlappingOrTouching(ballA, ballB) {
                    let immediate = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: 0,
                        priority: -1
                    )
                    candidates.append(immediate)
                    continue
                }

                // 运动学剪裁（Ref: pooltool solve.py skip_ball_ball_collision）：
                // 两球均不平动（stationary/spinning）时不产生碰撞，与 pooltool nontranslating 判断一致。
                // 注意：此处不做空间距离裁剪和方向裁剪——这类裁剪曾导致合法碰撞漏检，
                // 改由四次方程求解器（maxTime 截断）处理无效球对，保证正确性。
                let aIsNontranslating = ballA.state == .stationary || ballA.state == .spinning
                let bIsNontranslating = ballB.state == .stationary || ballB.state == .spinning
                if aIsNontranslating && bIsNontranslating {
                    continue
                }

                // Negative cache check（Ref: pooltool cache[pair] = np.inf）：
                // 已确认此球对在当前运动状态下不会碰撞，直接跳过
                if eventCache.isBallBallNoCollision(ballA: nameA, ballB: nameB,
                                                    stateA: ballA.state, stateB: ballB.state,
                                                    currentTime: currentTime) {
                    continue
                }

                // Check cache first
                if let cached = eventCache.getBallBall(ballA: nameA, ballB: nameB, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                // Compute acceleration for each ball based on state
                let aA = EngineNumerics.acceleration(for: ballA)
                let aB = EngineNumerics.acceleration(for: ballB)

                // Find collision time
                if let collisionTime = CollisionDetector.ballBallCollisionTime(
                    p1: ballA.position,
                    p2: ballB.position,
                    v1: ballA.velocity,
                    v2: ballB.velocity,
                    a1: aA,
                    a2: aB,
                    R: Double(BallPhysics.radius),
                    maxTime: Double(detectionMaxTime)
                ) {
                    let event = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: collisionTime,
                        priority: 3
                    )
                    eventCache.setBallBall(ballA: nameA, ballB: nameB, event: event, currentTime: currentTime)
                    candidates.append(event)
                } else if EngineNumerics.shouldRunFallbackBallBallCheck(
                    ballA: ballA,
                    ballB: ballB,
                    aA: aA,
                    aB: aB,
                    maxTime: detectionMaxTime
                ), let fallbackTime = EngineNumerics.fallbackBallBallCollisionTime(
                    ballA: ballA,
                    ballB: ballB,
                    aA: aA,
                    aB: aB,
                    maxTime: detectionMaxTime
                ) {
                    // Quartic missed but discrete fallback found collision.
                    let event = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: fallbackTime,
                        priority: 3
                    )
                    eventCache.setBallBall(ballA: nameA, ballB: nameB, event: event, currentTime: currentTime)
                    candidates.append(event)
                } else {
                    // 四次方程和 fallback 均未找到碰撞 → 写入 negative cache（Ref: pooltool np.inf 标记）
                    // 下次同一球对直接跳过，无需重新计算（仅对静止/自旋球对有效，见 isBallBallNoCollision）
                    eventCache.setBallBallNoCollision(ballA: nameA, ballB: nameB,
                                                     stateA: ballA.state, stateB: ballB.state,
                                                     currentTime: currentTime)
                }
            }
        }
#if DEBUG
        PerformanceProfiler.recordSample(ProfilerLabel.ballBallDetect,
            ms: (CACurrentMediaTime() - ballDetectionStart) * 1000)
#endif

        // Find ball-cushion collisions
#if DEBUG
        // Each engine owns its timing start; shared labels race in parallel searches.
        let cushionDetectionStart = CACurrentMediaTime()
#endif
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // Check linear cushions
            for (index, cushion) in tableGeometry.linearCushions.enumerated() {
                // Negative cache check：已知此球-直线库组合不会碰撞，直接跳过
                // Check cache first
                if let cached = eventCache.getBallCushion(ball: name, cushionIndex: index, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                // Compute line offset (distance from origin along normal)
                let lineOffset = Double(cushion.normal.dot(cushion.start))

                if let collisionTime = CollisionDetector.ballLinearCushionTime(
                    p: ball.position,
                    v: ball.velocity,
                    a: a,
                    lineNormal: cushion.normal,
                    lineOffset: lineOffset,
                    R: Double(BallPhysics.radius),
                    maxTime: Double(detectionMaxTime)
                ) {
                    // Convert infinite-line hit into finite-segment hit.
                    let collisionPos = ball.position
                        + ball.velocity * collisionTime
                        + a * (0.5 * collisionTime * collisionTime)

                    if EngineNumerics.isWithinLinearCushionSegment(point: collisionPos, segment: cushion) {
                        let contactNormal = cushion.soundSurface == .jaw &&
                            (collisionPos - cushion.start).dot(cushion.normal) < 0 ? -cushion.normal : cushion.normal
                        let event = PhysicsEvent(
                            type: .ballCushion(ball: name, cushionIndex: index, normal: contactNormal),
                            time: collisionTime,
                            priority: 3
                        )
                        eventCache.setBallCushion(ball: name, cushionIndex: index, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }
        }

        // Find ball-circular-cushion collisions (pocket jaw arcs)
        let linearCount = tableGeometry.linearCushions.count
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // This quadratic trajectory ends at its own analytical state transition.
            // Cache absence beyond this window must not outlive that transition.
            let arcHorizon: Float
            switch ball.state {
            case .sliding:
                arcHorizon = min(detectionMaxTime, AnalyticalMotion.slideToRollTime(
                    velocity: ball.velocity, angularVelocity: ball.angularVelocity))
            case .rolling:
                arcHorizon = min(detectionMaxTime, AnalyticalMotion.rollToSpinTime(velocity: ball.velocity))
            default: arcHorizon = detectionMaxTime
            }
            for (arcIdx, arc) in tableGeometry.circularCushions.enumerated() {
                let cushionIndex = linearCount + arcIdx

                if let cached = eventCache.getBallCushion(ball: name, cushionIndex: cushionIndex, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                if let collisionTime = CollisionDetector.ballCircularCushionTime(
                    p: ball.position,
                    v: ball.velocity,
                    a: a,
                    arc: arc,
                    R: BallPhysics.radius,
                    maxTime: Double(arcHorizon),
                    pockets: tableGeometry.pockets
                ) {
                    let t = collisionTime
                    let posAtT = ball.position + ball.velocity * t + a * (0.5 * t * t)
                    let normal = arc.normal(at: posAtT)

                    let event = PhysicsEvent(
                        type: .ballCushion(ball: name, cushionIndex: cushionIndex, normal: normal),
                        time: collisionTime,
                        priority: 3
                    )
                    eventCache.setBallCushion(ball: name, cushionIndex: cushionIndex, event: event, currentTime: currentTime)
                    candidates.append(event)
                }
            }
        }

        // Shared XZ capture CCD: exposed cloth lip + legacy deep collector.
        // The planar model captures at the actual support boundary; descent is presentation-only.
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // Check each pocket
            for pocket in tableGeometry.pockets {
                if let time = pocket.entryTime(position: ball.position, velocity: ball.velocity,
                                               acceleration: a, maxTime: detectionMaxTime) {
                    candidates.append(PhysicsEvent(
                        type: .pocket(ball: name, pocketId: pocket.id), time: time, priority: 2))
                }
            }
        }
#if DEBUG
        PerformanceProfiler.recordSample(ProfilerLabel.cushionDetect,
            ms: (CACurrentMediaTime() - cushionDetectionStart) * 1000)
#endif

        // Return earliest event
        return candidates.min()
    }

    /// Shared planar equations without bounds/capture side effects. The hybrid
    /// scheduler stops at ownership entry before calling any legacy capture.
    private func evolvePlanarBall(_ ball:BallState,dt:Float)->BallState {
        let evolved:(position:SCNVector3,velocity:SCNVector3,angularVelocity:SCNVector3)
        switch ball.state {
        case .sliding:
            evolved=AnalyticalMotion.evolveSliding(position:ball.position,velocity:ball.velocity,angularVelocity:ball.angularVelocity,dt:dt)
        case .rolling:
            evolved=AnalyticalMotion.evolveRolling(position:ball.position,velocity:ball.velocity,angularVelocity:ball.angularVelocity,dt:dt)
        case .spinning:
            let value=AnalyticalMotion.evolveSpinning(position:ball.position,angularVelocity:ball.angularVelocity,dt:dt)
            evolved=(value.position,ball.velocity,value.angularVelocity)
        case .stationary,.pocketed:return ball
        }
        return BallState(position:evolved.position,velocity:evolved.velocity,angularVelocity:evolved.angularVelocity,state:ball.state,name:ball.name)
    }

    /// Evolve all balls forward by dt
    private func evolveAllBalls(dt: Float) {
        for name in ballOrder {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            guard ball.state != .stationary else { continue }
            var nextState=evolvePlanarBall(ball,dt:dt)

            enforceTableBounds(for: &nextState, stateTime: currentTime + dt)
            balls[name] = nextState
        }
    }

    /// 修正重叠球，减少"穿插后无碰撞"的数值死区
    private func separateOverlappingBalls(maxIterations: Int = 6) {
        let names = ballOrder
        guard names.count >= 2 else { return }
        let twoR = 2 * BallPhysics.radius
        // Trigger only when balls genuinely penetrate (d < 2R).
        // Use (2R)² as the detection threshold to avoid treating make_kiss clearance as overlap.
        let triggerDistSq = twoR * twoR
        // Push to 2R + spacer so after separation d > 2R, preventing Float32 boundary oscillation
        // where d² = (2R)² - epsilon triggers another iteration.
        let spacer: Float = 3e-5   // 0.03 mm clearance beyond 2R
        let targetDist = twoR + spacer

        for _ in 0..<maxIterations {
            var adjusted = false

            for i in 0..<(names.count - 1) {
                for j in (i + 1)..<names.count {
                    let aName = names[i]
                    let bName = names[j]
                    guard var a = balls[aName], var b = balls[bName] else { continue }
                    if a.isPocketed || b.isPocketed { continue }

                    let delta = b.position - a.position
                    let d2 = delta.x * delta.x + delta.z * delta.z
                    // Only act on genuine penetration (d < 2R), not on spacer clearance.
                    if d2 >= triggerDistSq { continue }

                    let dist = sqrtf(max(d2, 1e-12))
                    let nx: Float
                    let nz: Float
                    if dist < 1e-6 {
                        nx = 1
                        nz = 0
                    } else {
                        nx = delta.x / dist
                        nz = delta.z / dist
                    }
                    // Compute push needed to reach targetDist (2R + spacer).
                    let push = (targetDist - max(dist, 1e-6)) * 0.5

                    let move = SCNVector3(nx * push, 0, nz * push)

                    a.position = a.position - move
                    b.position = b.position + move
                    EngineNumerics.constrainPairSeparation(&a, &b, geometry: tableGeometry)
                    balls[aName] = a; balls[bName] = b
                    eventCache.invalidate(affectedBalls: [aName, bName])
                    adjusted = true
                }
            }

            if !adjusted { break }
        }
    }

    /// 最终静止摆位重叠清理（#4）：球形生成器把开球结果作为「可编辑摆位」输出前调用，
    /// 联合满足球间距与有限库边约束，不改速度或增加碰撞事件。
    /// 验证后记入同一时钟的最终帧，使可编辑摆位与回放消费同一状态。
    /// 无法收敛时明确返回失败，由调用方拒绝发布停稳摆位。
    @discardableResult
    func resolveRestingOverlaps(maxIterations: Int = 16) -> Termination {
        for ball in getAllBalls() where !ball.isPocketed {
            let budget = 8 * max(ball.position.x.ulp, ball.position.z.ulp)
            if EngineNumerics.planarIntrusions(position: ball.position, geometry: tableGeometry)
                .contains(where: { $0.depth > budget }) {
                return .failed("Resting input intersects finite cushion: \(ball.name)")
            }
        }
        separateOverlappingBalls(maxIterations: maxIterations)
        let termination = validatedPlanarRest()
        recordSnapshot()
        return termination
    }

    /// 兜底边界约束：防止极端数值误差导致球“跑出台外”
    private func enforceTableBounds(for state: inout BallState, stateTime: Float) {
        guard !state.isPocketed else { return }

        if let pocket = tableGeometry.pockets.first(where: { $0.containsCapture(state.position) }) {
            trajectoryRecorder.recordPocketEntry(ball: state, pocketID: pocket.id, time: stateTime,
                source: .boundsFallback, geometry: tableGeometry)
            state.state = .pocketed
            state.velocity = SCNVector3Zero; state.angularVelocity = SCNVector3Zero
            resolvedEvents.append(.pocket(ball: state.name, pocketId: pocket.id))
            resolvedEventTimes.append(stateTime)
            return
        }
        // At meter-scale Float coordinates, 8 ULPs cover the contact evaluation
        // and projection roundoff (< 0.002 mm here). Never hide a missed collision
        // by moving a deeply penetrating ball back into the playable rectangle.
        let budget = 8 * max(state.position.x.ulp, state.position.z.ulp, BallPhysics.radius.ulp)
        let hits = EngineNumerics.planarIntrusions(position: state.position, geometry: tableGeometry)
        guard !hits.isEmpty else { return }
        if let worst = hits.max(by: { $0.depth < $1.depth }), worst.depth > budget {
            planarGeometryFailure = "Finite cushion penetration: \(state.name), \(worst.depth * 1000) mm at \(stateTime) s"
            return
        }
        for hit in hits { state.position = state.position + hit.normal * (hit.depth + budget) }
        eventCache.invalidate(affectedBalls: [state.name])
    }

    /// Validate the exact state which will be published and recorded as settled.
    private func validatedPlanarRest() -> Termination {
        if let reason = planarGeometryFailure { return .failed(reason) }
        for ball in getAllBalls() where !ball.isPocketed {
            if let hit = EngineNumerics.planarIntrusions(position: ball.position, geometry: tableGeometry)
                .first(where: { $0.depth > 8 * max(ball.position.x.ulp, ball.position.z.ulp) }) {
                return .failed("Invalid settled cushion contact: \(ball.name), \(hit.depth * 1000) mm")
            }
        }
        let active = getAllBalls().filter { !$0.isPocketed }
        for i in active.indices {
            for j in active.indices where j > i {
                if (active[j].position - active[i].position).length() < 2 * BallPhysics.radius - 1e-6 {
                    return .failed("Invalid settled ball overlap: \(active[i].name), \(active[j].name)")
                }
            }
        }
        return .settled
    }

    /// Resolve a physics event
    private func resolveEvent(_ event: PhysicsEvent) {
        if case .ballBall = event.type, firstBallBallCollisionTime == nil {
            // Event.time is relative to its prediction origin. Callers have
            // already advanced currentTime to the absolute impact time.
            firstBallBallCollisionTime = currentTime
        }

        switch event.type {
        case .ballBall(let ballA, let ballB):
            resolveBallBallCollision(ballA: ballA, ballB: ballB)
            resolvedEvents.append(event.type)
            resolvedEventTimes.append(currentTime)

        case .ballCushion(let ball, let cushionIndex, let normal):
            // 仅在冲量真正施加时记录事件（与 .pocket 同模式）：被「只推不拉」护栏跳过的
            // 过时事件不计入吃库数，避免下游（吃库计数/回放）看到未发生的碰撞。
            let applied = resolveBallCushionCollision(ball: ball, cushionIndex: cushionIndex, normal: normal)
            if applied {
                resolvedEvents.append(event.type)
                resolvedEventTimes.append(currentTime)
            }

        case .transition(let ball, let fromState, let toState):
            resolveTransition(ball: ball, fromState: fromState, toState: toState)
            resolvedEvents.append(event.type)
            resolvedEventTimes.append(currentTime)

        case .pocket(let ball, let pocketId):
            // Record the event only if the ball was actually pocketed.
            // Previously events were recorded before resolution, causing game-rule layers
            // to see false pockets when resolvePocket's suspicious-pocket guard rejected the event.
            let pocketed = resolvePocket(ball: ball, pocketId: pocketId)
            if pocketed {
                resolvedEvents.append(event.type)
                resolvedEventTimes.append(currentTime)
            }
        }
    }

    /// Resolve ball-ball collision using pure computation
    private func resolveBallBallCollision(ballA: String, ballB: String) {
        guard var stateA = balls[ballA], var stateB = balls[ballB] else { return }
        guard !stateA.isPocketed && !stateB.isPocketed else { return }

        // Ref: pooltool/physics/resolve/ball_ball/core.py CoreBallBallCollision.make_kiss
        // Precisely position both balls at 2R + MIN_DIST separation before resolving
        // the collision impulse. Without this, floating-point drift from event evolution
        // leaves the balls slightly interpenetrating, causing cascading zero-time events.
        EngineNumerics.makeBallBallKiss(stateA: &stateA, stateB: &stateB)
        EngineNumerics.constrainPairSeparation(&stateA, &stateB, geometry: tableGeometry)

        let approach = ContactSoundEvent.approach(stateA.velocity - stateB.velocity,
                                                  normal: stateA.position - stateB.position)
        let result = CollisionResolver.resolveBallBallPure(
            posA: stateA.position,
            posB: stateB.position,
            velA: stateA.velocity,
            velB: stateB.velocity,
            angVelA: stateA.angularVelocity,
            angVelB: stateB.angularVelocity
        )

        if (result.velA - stateA.velocity).length() > 0 || (result.velB - stateB.velocity).length() > 0 {
            trajectoryRecorder.recordBallContact(time: currentTime, a: stateA, b: stateB)
            trajectoryRecorder.recordContactSound(.init(time: currentTime, ball: ballA, other: ballB,
                                                         surface: .ball, approachSpeed: approach))
        }
        stateA.velocity = result.velA
        stateA.angularVelocity = result.angVelA
        stateB.velocity = result.velB
        stateB.angularVelocity = result.angVelB

        stateA.state = EngineNumerics.determineMotionState(stateA)
        stateB.state = EngineNumerics.determineMotionState(stateB)

        balls[ballA] = stateA
        balls[ballB] = stateB
    }

    /// Resolve ball-cushion collision using pure computation.
    /// 完整解算编排已抽至 `EngineNumerics.resolveCushionImpact`（B3 单一真源，
    /// 引擎与 `AnalyticShotRollout` 共用）；此处仅做引擎状态表的读写包装。
    /// - Returns: `true` 当冲量真正施加；`false` 当事件因球已退离库面而被跳过。
    @discardableResult
    private func resolveBallCushionCollision(ball: String, cushionIndex: Int, normal: SCNVector3) -> Bool {
        guard var state = balls[ball] else { return false }
        guard !state.isPocketed else { return false }
        let approach = ContactSoundEvent.approach(state.velocity, normal: normal)
        let applied = EngineNumerics.resolveCushionImpact(
            state: &state, cushionIndex: cushionIndex, normal: normal, geometry: tableGeometry)
        guard applied else { return false }
        let surface: ContactSoundEvent.Surface = tableGeometry.linearCushions.indices.contains(cushionIndex)
            ? tableGeometry.linearCushions[cushionIndex].soundSurface : .jaw
        trajectoryRecorder.recordContactSound(.init(time: currentTime, ball: ball, other: "cushion_\(cushionIndex)",
                                                     surface: surface, approachSpeed: approach))
        balls[ball] = state
        return true
    }

    /// Resolve state transition
    private func resolveTransition(ball: String, fromState: BallMotionState, toState: BallMotionState) {
        guard var state = balls[ball] else { return }
        guard state.state == fromState else { return }

        state.state = toState

        // When transitioning to rolling, ensure angular velocity matches rolling condition
        if toState == .rolling {
            let up = SCNVector3(0, 1, 0)
            let wRolling = up.cross(state.velocity) * (1.0 / BallPhysics.radius)
            state.angularVelocity = SCNVector3(wRolling.x, state.angularVelocity.y, wRolling.z)
        }

        // When transitioning to spinning, zero linear velocity
        if toState == .spinning {
            state.velocity = SCNVector3Zero
        }

        // When transitioning to stationary, zero everything
        if toState == .stationary {
            state.velocity = SCNVector3Zero
            state.angularVelocity = SCNVector3Zero
        }

        balls[ball] = state
    }

    /// Resolve pocket event. Returns true if the ball was actually pocketed, false if rejected.
    @discardableResult
    private func resolvePocket(ball: String, pocketId: String) -> Bool {
        guard var state = balls[ball], !state.isPocketed else { return false }

        // CCD 已到达共享捕获边界；只用 1µm 吸收 Float 演进误差，拒绝陈旧事件。
        if let pocket = tableGeometry.pockets.first(where: { $0.id == pocketId }) {
            if !pocket.containsCapture(state.position, tolerance: 0.000001) {
                return false
            }
            trajectoryRecorder.recordPocketEntry(ball: state, pocketID: pocketId, time: currentTime,
                                                 source: .event, geometry: tableGeometry)
            // 记录位置吸附到袋心：使轨迹终点明确「进洞」，下游（橙线终点/回放入洞段起点
            // 取进袋前一帧真实位置）与画面一致。
            state.position = SCNVector3(pocket.center.x, state.position.y, pocket.center.z)
        }
        state.state = .pocketed
        state.velocity = SCNVector3Zero
        state.angularVelocity = SCNVector3Zero

        balls[ball] = state
        return true
    }

    /// Invalidate cache for affected balls in an event
    private func invalidateCache(for event: PhysicsEvent) {
        var affectedBalls: Set<String> = []

        switch event.type {
        case .ballBall(let ballA, let ballB):
            affectedBalls.insert(ballA)
            affectedBalls.insert(ballB)
        case .ballCushion(let ball, _, _):
            affectedBalls.insert(ball)
        case .transition(let ball, _, _):
            affectedBalls.insert(ball)
        case .pocket(let ball, _):
            affectedBalls.insert(ball)
        }

        eventCache.invalidate(affectedBalls: affectedBalls)
    }

    /// Record current state snapshot to trajectory recorder
    private func recordSnapshot() {
        for name in ballOrder {
            guard let ball = balls[name] else { continue }
            let frame = BallFrame(
                time: currentTime,
                position: ball.position,
                velocity: ball.velocity,
                angularVelocity: SCNVector4(ball.angularVelocity.x, ball.angularVelocity.y, ball.angularVelocity.z, 0),
                state: ball.state
            )
            trajectoryRecorder.recordFrame(ballName: name, frame: frame)
        }
    }

    // Test-only full search observation; no stored counters and never used inside timing arms.
    func observedCandidates(maxTimeRemaining: Float, excluding:Set<String>=[]) -> (winner: PhysicsEvent?, candidates: [PhysicsEvent], aReads: [String], bReads: [String]) {
        var candidates: [PhysicsEvent] = []
        var aReads: [String] = [], bReads: [String] = []
        func readA(_ name: String) -> BallState? { aReads.append(name); return balls[name] }
        func readB(_ name: String) -> BallState? { bReads.append(name); return balls[name] }
        let names=ballOrder.filter { !excluding.contains($0) }

        // Align with pooltool: event detection always uses the remaining simulation horizon.
        // Do not shrink the search window heuristically; aggressive truncation can miss valid
        // later collisions and lead to overlap/penetration artifacts.
        let detectionMaxTime = maxTimeRemaining

        // Find next transition events. Zero is a valid analytical duration:
        // e.g. a rolling ball with no residual spin must become stationary
        // through spinning at this same instant, rather than remain stuck.
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            // Check slide-to-roll transition
            if ball.state == .sliding {
                let transitionType = "slideToRoll"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.slideToRollTime(
                        velocity: ball.velocity,
                        angularVelocity: ball.angularVelocity
                    )
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .sliding, toState: .rolling),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }

            // Check roll-to-spin transition
            if ball.state == .rolling {
                let transitionType = "rollToSpin"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.rollToSpinTime(velocity: ball.velocity)
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .rolling, toState: .spinning),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }

            // Check spin-to-stationary transition
            if ball.state == .spinning {
                let transitionType = "spinToStationary"
                if let cached = eventCache.getTransition(ball: name, transitionType: transitionType, currentTime: currentTime) {
                    if cached.time >= 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                } else {
                    let transitionTime = AnalyticalMotion.spinToStationaryTime(angularVelocity: ball.angularVelocity)
                    if transitionTime >= 0 && transitionTime <= detectionMaxTime {
                        let event = PhysicsEvent(
                            type: .transition(ball: name, fromState: .spinning, toState: .stationary),
                            time: transitionTime,
                            priority: 2
                        )
                        eventCache.setTransition(ball: name, transitionType: transitionType, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }
        }

        // Find ball-ball collisions
#if DEBUG
        // Each engine owns its timing start; shared labels race in parallel searches.
        let ballDetectionStart = CACurrentMediaTime()
#endif
        let ballNames = names
        for i in ballNames.indices.dropLast() {
            let nameA = ballNames[i]
            guard let ballA = readA(nameA), !ballA.isPocketed else { continue }
            for j in (i+1)..<ballNames.count {
                let nameB = ballNames[j]

                guard let ballB = readB(nameB), !ballB.isPocketed else { continue }

                // 已接触/重叠时立即触发一次碰撞，避免“穿透后只带走一点”
                if EngineNumerics.isBallPairOverlappingOrTouching(ballA, ballB) {
                    let immediate = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: 0,
                        priority: -1
                    )
                    candidates.append(immediate)
                    continue
                }

                // 运动学剪裁（Ref: pooltool solve.py skip_ball_ball_collision）：
                // 两球均不平动（stationary/spinning）时不产生碰撞，与 pooltool nontranslating 判断一致。
                // 注意：此处不做空间距离裁剪和方向裁剪——这类裁剪曾导致合法碰撞漏检，
                // 改由四次方程求解器（maxTime 截断）处理无效球对，保证正确性。
                let aIsNontranslating = ballA.state == .stationary || ballA.state == .spinning
                let bIsNontranslating = ballB.state == .stationary || ballB.state == .spinning
                if aIsNontranslating && bIsNontranslating {
                    continue
                }

                // Negative cache check（Ref: pooltool cache[pair] = np.inf）：
                // 已确认此球对在当前运动状态下不会碰撞，直接跳过
                if eventCache.isBallBallNoCollision(ballA: nameA, ballB: nameB,
                                                    stateA: ballA.state, stateB: ballB.state,
                                                    currentTime: currentTime) {
                    continue
                }

                // Check cache first
                if let cached = eventCache.getBallBall(ballA: nameA, ballB: nameB, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                // Compute acceleration for each ball based on state
                let aA = EngineNumerics.acceleration(for: ballA)
                let aB = EngineNumerics.acceleration(for: ballB)

                // Find collision time
                if let collisionTime = CollisionDetector.ballBallCollisionTime(
                    p1: ballA.position,
                    p2: ballB.position,
                    v1: ballA.velocity,
                    v2: ballB.velocity,
                    a1: aA,
                    a2: aB,
                    R: Double(BallPhysics.radius),
                    maxTime: Double(detectionMaxTime)
                ) {
                    let event = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: collisionTime,
                        priority: 3
                    )
                    eventCache.setBallBall(ballA: nameA, ballB: nameB, event: event, currentTime: currentTime)
                    candidates.append(event)
                } else if EngineNumerics.shouldRunFallbackBallBallCheck(
                    ballA: ballA,
                    ballB: ballB,
                    aA: aA,
                    aB: aB,
                    maxTime: detectionMaxTime
                ), let fallbackTime = EngineNumerics.fallbackBallBallCollisionTime(
                    ballA: ballA,
                    ballB: ballB,
                    aA: aA,
                    aB: aB,
                    maxTime: detectionMaxTime
                ) {
                    // Quartic missed but discrete fallback found collision.
                    let event = PhysicsEvent(
                        type: .ballBall(ballA: nameA, ballB: nameB),
                        time: fallbackTime,
                        priority: 3
                    )
                    eventCache.setBallBall(ballA: nameA, ballB: nameB, event: event, currentTime: currentTime)
                    candidates.append(event)
                } else {
                    // 四次方程和 fallback 均未找到碰撞 → 写入 negative cache（Ref: pooltool np.inf 标记）
                    // 下次同一球对直接跳过，无需重新计算（仅对静止/自旋球对有效，见 isBallBallNoCollision）
                    eventCache.setBallBallNoCollision(ballA: nameA, ballB: nameB,
                                                     stateA: ballA.state, stateB: ballB.state,
                                                     currentTime: currentTime)
                }
            }
        }
#if DEBUG
        PerformanceProfiler.recordSample(ProfilerLabel.ballBallDetect,
            ms: (CACurrentMediaTime() - ballDetectionStart) * 1000)
#endif

        // Find ball-cushion collisions
#if DEBUG
        // Each engine owns its timing start; shared labels race in parallel searches.
        let cushionDetectionStart = CACurrentMediaTime()
#endif
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // Check linear cushions
            for (index, cushion) in tableGeometry.linearCushions.enumerated() {
                // Negative cache check：已知此球-直线库组合不会碰撞，直接跳过
                // Check cache first
                if let cached = eventCache.getBallCushion(ball: name, cushionIndex: index, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                // Compute line offset (distance from origin along normal)
                let lineOffset = Double(cushion.normal.dot(cushion.start))

                if let collisionTime = CollisionDetector.ballLinearCushionTime(
                    p: ball.position,
                    v: ball.velocity,
                    a: a,
                    lineNormal: cushion.normal,
                    lineOffset: lineOffset,
                    R: Double(BallPhysics.radius),
                    maxTime: Double(detectionMaxTime)
                ) {
                    // Convert infinite-line hit into finite-segment hit.
                    let collisionPos = ball.position
                        + ball.velocity * collisionTime
                        + a * (0.5 * collisionTime * collisionTime)

                    if EngineNumerics.isWithinLinearCushionSegment(point: collisionPos, segment: cushion) {
                        let contactNormal = cushion.soundSurface == .jaw &&
                            (collisionPos - cushion.start).dot(cushion.normal) < 0 ? -cushion.normal : cushion.normal
                        let event = PhysicsEvent(
                            type: .ballCushion(ball: name, cushionIndex: index, normal: contactNormal),
                            time: collisionTime,
                            priority: 3
                        )
                        eventCache.setBallCushion(ball: name, cushionIndex: index, event: event, currentTime: currentTime)
                        candidates.append(event)
                    }
                }
            }
        }

        // Find ball-circular-cushion collisions (pocket jaw arcs)
        let linearCount = tableGeometry.linearCushions.count
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // This quadratic trajectory ends at its own analytical state transition.
            // Cache absence beyond this window must not outlive that transition.
            let arcHorizon: Float
            switch ball.state {
            case .sliding:
                arcHorizon = min(detectionMaxTime, AnalyticalMotion.slideToRollTime(
                    velocity: ball.velocity, angularVelocity: ball.angularVelocity))
            case .rolling:
                arcHorizon = min(detectionMaxTime, AnalyticalMotion.rollToSpinTime(velocity: ball.velocity))
            default: arcHorizon = detectionMaxTime
            }
            for (arcIdx, arc) in tableGeometry.circularCushions.enumerated() {
                let cushionIndex = linearCount + arcIdx

                if let cached = eventCache.getBallCushion(ball: name, cushionIndex: cushionIndex, currentTime: currentTime) {
                    if cached.time > 0 && cached.time <= detectionMaxTime {
                        candidates.append(cached)
                    }
                    continue
                }

                if let collisionTime = CollisionDetector.ballCircularCushionTime(
                    p: ball.position,
                    v: ball.velocity,
                    a: a,
                    arc: arc,
                    R: BallPhysics.radius,
                    maxTime: Double(arcHorizon),
                    pockets: tableGeometry.pockets
                ) {
                    let t = collisionTime
                    let posAtT = ball.position + ball.velocity * t + a * (0.5 * t * t)
                    let normal = arc.normal(at: posAtT)

                    let event = PhysicsEvent(
                        type: .ballCushion(ball: name, cushionIndex: cushionIndex, normal: normal),
                        time: collisionTime,
                        priority: 3
                    )
                    eventCache.setBallCushion(ball: name, cushionIndex: cushionIndex, event: event, currentTime: currentTime)
                    candidates.append(event)
                }
            }
        }

        // Shared XZ capture CCD: exposed cloth lip + legacy deep collector.
        // The planar model captures at the actual support boundary; descent is presentation-only.
        for name in names {
            guard let ball = balls[name] else { continue }
            guard !ball.isPocketed else { continue }

            let a = EngineNumerics.acceleration(for: ball)
            // A constant center cannot newly reach a fixed boundary. Ball-ball
            // events remain active and a subsequent impact re-evaluates this ball.
            guard ball.velocity.x != 0 || ball.velocity.y != 0 || ball.velocity.z != 0 ||
                  a.x != 0 || a.y != 0 || a.z != 0 else { continue }


            // Check each pocket
            for pocket in tableGeometry.pockets {
                if let time = pocket.entryTime(position: ball.position, velocity: ball.velocity,
                                               acceleration: a, maxTime: detectionMaxTime) {
                    candidates.append(PhysicsEvent(
                        type: .pocket(ball: name, pocketId: pocket.id), time: time, priority: 2))
                }
            }
        }
#if DEBUG
        PerformanceProfiler.recordSample(ProfilerLabel.cushionDetect,
            ms: (CACurrentMediaTime() - cushionDetectionStart) * 1000)
#endif

        // Return earliest event
        return (candidates.min(), candidates, aReads, bReads)
    }

}
