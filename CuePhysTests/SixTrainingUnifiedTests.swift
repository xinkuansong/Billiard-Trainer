import XCTest
import SceneKit
import SwiftData
@testable import CuePhys

@MainActor
final class SixTrainingUnifiedTests: XCTestCase {

    private func waitForAccuracy(_ vm: AccuracyPracticeViewModel, playing: Bool = false,
                                 file: StaticString = #filePath, line: UInt = #line) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(20))
        while playing ? vm.phase != .playing : vm.isBusy {
            if ContinuousClock.now >= deadline {
                XCTFail("Accuracy action did not settle: \(vm.phase)", file: file, line: line)
                throw CancellationError()
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    func testAccuracySpinSettingsMutualExclusionPersistenceAndLegacyMigration() throws {
        var settings = SceneTrainingConfiguration()
        XCTAssertTrue(settings.allowsManualVerticalSpin); XCTAssertTrue(settings.allowsManualSideSpin)
        XCTAssertFalse(settings.allowsVerticalSpin); XCTAssertFalse(settings.allowsSideSpin)
        settings.allowsVerticalSpin = true
        XCTAssertFalse(settings.allowsManualVerticalSpin); XCTAssertTrue(settings.allowsManualSideSpin)
        settings.allowsSideSpin = true
        XCTAssertFalse(settings.allowsManualSideSpin); XCTAssertTrue(settings.allowsVerticalSpin)
        settings.allowsManualVerticalSpin = true
        XCTAssertFalse(settings.allowsVerticalSpin); XCTAssertTrue(settings.allowsSideSpin)
        settings.allowsManualSideSpin = true
        XCTAssertFalse(settings.allowsSideSpin)
        settings.allowsManualVerticalSpin = false; settings.allowsManualSideSpin = false
        XCTAssertFalse(settings.allowsVerticalSpin); XCTAssertFalse(settings.allowsSideSpin)
        let encoder = JSONEncoder(), decoder = JSONDecoder()
        let restored = try decoder.decode(SceneTrainingConfiguration.self, from: encoder.encode(settings))
        XCTAssertFalse(restored.allowsManualVerticalSpin); XCTAssertFalse(restored.allowsManualSideSpin)
        for vertical in [false, true] {
            for side in [false, true] {
                var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: encoder.encode(settings)) as? [String: Any])
                legacy.removeValue(forKey: "allowsManualVerticalSpin")
                legacy.removeValue(forKey: "allowsManualSideSpin")
                legacy["allowsVerticalSpin"] = vertical; legacy["allowsSideSpin"] = side
                let migrated = try decoder.decode(SceneTrainingConfiguration.self, from: JSONSerialization.data(withJSONObject: legacy))
                XCTAssertEqual(migrated.allowsVerticalSpin, vertical)
                XCTAssertEqual(migrated.allowsSideSpin, side)
                XCTAssertEqual(migrated.allowsManualVerticalSpin, !vertical)
                XCTAssertEqual(migrated.allowsManualSideSpin, !side)
                legacy["allowsManualVerticalSpin"] = true; legacy["allowsManualSideSpin"] = true
                let conflicting = try decoder.decode(SceneTrainingConfiguration.self, from: JSONSerialization.data(withJSONObject: legacy))
                XCTAssertEqual(conflicting.allowsManualVerticalSpin, !vertical)
                XCTAssertEqual(conflicting.allowsManualSideSpin, !side)
            }
        }
        let route = "accuracy-spin-test-" + UUID().uuidString
        defer { UserDefaults.standard.removeObject(forKey: "sceneTraining.rules2.mixedDefaults." + route) }
        settings.allowsSideSpin = true
        settings.save(for: route)
        let saved = SceneTrainingConfiguration.load(for: route)
        XCTAssertTrue(saved.allowsSideSpin); XCTAssertFalse(saved.allowsManualSideSpin)
        XCTAssertFalse(saved.allowsManualVerticalSpin); XCTAssertFalse(saved.allowsVerticalSpin)
    }

    func testAccuracySpinAxesPreservePrescribedTipAndRoundTripDraft() throws {
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 20261021)
        for vertical in [false, true] {
            for side in [false, true] {
                var settings = SceneTrainingConfiguration()
                settings.allowsManualVerticalSpin = vertical; settings.allowsManualSideSpin = side
                var questions = prepared.questions
                questions[0].exactTip = .init(x: 0.3, y: 0.2)
                var record = try AccuracyPracticeRecord(ownerKey: "spin-test", is3D: false,
                    configuration: settings, bankFingerprint: prepared.fingerprint, questions: questions)
                let adjusted = try XCTUnwrap(record.constrainedTip(x: -1, y: -1))
                if !vertical { XCTAssertEqual(adjusted.y, 0.2) }
                if !side { XCTAssertEqual(adjusted.x, 0.3) }
                XCTAssertLessThanOrEqual(hypot(adjusted.x, adjusted.y), CuePhysics.miscueLimitFraction + 1e-6)
                XCTAssertNil(record.constrainedTip(x: .nan, y: 0))
                record.draftTip = adjusted
                let restored = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: JSONEncoder().encode(record))
                XCTAssertEqual(restored.currentTip.x, adjusted.x, accuracy: 1e-6)
                XCTAssertEqual(restored.currentTip.y, adjusted.y, accuracy: 1e-6)
                let attempt = try record.freezeAttempt()
                XCTAssertEqual(attempt.fixedTip.x, adjusted.x, accuracy: 1e-6)
                XCTAssertEqual(attempt.fixedTip.y, adjusted.y, accuracy: 1e-6)
                record.draftTip = .center
                XCTAssertEqual(try record.freezeAttempt().id, attempt.id)
                XCTAssertEqual(try record.freezeAttempt().fixedTip, attempt.fixedTip)
                var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(restored)) as? [String: Any])
                legacy.removeValue(forKey: "draftTip")
                let oldRecord = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: JSONSerialization.data(withJSONObject: legacy))
                XCTAssertEqual(oldRecord.currentTip, questions[0].fixedTip)
            }
        }
    }

    func testAccuracyManualSpinReachesPhysicsAndRetryInBothModes() async throws {
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 20261021)
        for is3D in [false, true] {
            let container = ModelContainerFactory.makeInMemoryContainer()
            let vm = AccuracyPracticeViewModel(is3D: is3D)
            let wasPremium = vm.limiter.isPremium
            vm.limiter.isPremium = true
            defer { vm.suspendTeachingActivity(); vm.limiter.isPremium = wasPremium }
            vm.attach(context: ModelContext(container)); vm.setupScene()
            let board = TrainingBankBoard(gridID: "manual-spin-fixture", seed: 1,
                cue: SCNVector3(0, 0, -0.35), target: SCNVector3(0.15, 0, 0.25),
                aim: SCNVector3(0.6, 0, 1.2), pocket: 0, angle: 20, side: 1,
                cueBand: .short, pocketBand: .short, combinationID: "spin-fixture",
                qualification: "test-only", generationAngle: 20)
            var questions = prepared.questions
            questions[0] = .init(board: board, selectedTip: .center)
            // Exercise both mixed modes and both locked, including nonzero prescribed values.
            for vertical in [false, true] {
                for side in [false, true] {
                    var settings = SceneTrainingConfiguration()
                    settings.allowsManualVerticalSpin = vertical; settings.allowsManualSideSpin = side
                    questions[0].exactTip = .init(x: 0.1, y: 0.2)
                    vm.start(settings, prepared: .init(fingerprint: prepared.fingerprint, questions: questions))
            try await waitForAccuracy(vm)
                    vm.cameraTransitionBusy = false
                    vm.updateSpin(-0.15, -0.1)
                    XCTAssertEqual(vm.tip.x, side ? -0.15 : 0.1, accuracy: 1e-6)
                    XCTAssertEqual(vm.tip.y, vertical ? -0.1 : 0.2, accuracy: 1e-6)
                }
            }
            questions[0].exactTip = .center
            vm.start(.init(), prepared: .init(fingerprint: prepared.fingerprint, questions: questions))
            try await waitForAccuracy(vm)
            vm.cameraTransitionBusy = false
            vm.updateSpin(0.15, -0.2); vm.velocity = 1.8
            let tip = vm.tip
            XCTAssertEqual(tip.x, 0.15, accuracy: 1e-6); XCTAssertEqual(tip.y, -0.2, accuracy: 1e-6)
            vm.suspendTeachingActivity(); vm.resumeTeachingActivity(); vm.cameraTransitionBusy = false
            try await waitForAccuracy(vm)
            XCTAssertEqual(vm.tip, tip)
            let direction = try XCTUnwrap(vm.currentPlayerAim)
            let expected = ShotPredictor.simulateFree(cueBall: board.cue.vector, aimDir: direction,
                velocity: 1.8, spinX: tip.x, spinY: tip.y, surfaceY: vm.scene.surfaceY,
                balls: [.init(name: ShotInput.targetBallName, position: board.target.vector)],
                recordedStrikeDirection: direction)
            let center = ShotPredictor.simulateFree(cueBall: board.cue.vector, aimDir: direction,
                velocity: 1.8, spinX: 0, spinY: 0, surfaceY: vm.scene.surfaceY,
                balls: [.init(name: ShotInput.targetBallName, position: board.target.vector)],
                recordedStrikeDirection: direction)
            XCTAssertTrue(vm.scene.permitsCueStrike(aim: direction, spinX: Double(tip.x), spinY: Double(tip.y)), "Spin must remain reachable after suspension")
            vm.strike()
            try await waitForAccuracy(vm, playing: true)
            XCTAssertNotEqual(vm.phase, .aiming, vm.message ?? "No strike message")
            let deadline = Date().addingTimeInterval(20)
            while vm.phase == .computing && Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertEqual(vm.phase, .playing)
            XCTAssertEqual(vm.record?.currentAttempt?.fixedTip, tip)
            let actual = try XCTUnwrap(vm.lastPrediction)
            XCTAssertEqual(actual.cuePath.count, expected.cuePath.count)
            for (a, b) in zip(actual.cuePath, expected.cuePath) { XCTAssertLessThan((a - b).length(), 1e-5) }
            XCTAssertGreaterThan((try XCTUnwrap(actual.cuePath.last) - XCTUnwrap(center.cuePath.last)).length(), 0.01,
                                 "Manual spin must change actual physical motion")
            vm.suspendTeachingActivity(); vm.resumeTeachingActivity(); vm.cameraTransitionBusy = false
            try await waitForAccuracy(vm)
            let first = try XCTUnwrap(vm.record?.currentAttempt)
            vm.retry(); try await waitForAccuracy(vm); XCTAssertEqual(vm.tip, tip)
            vm.updateSpin(-0.1, 0.25)
            let retryTip = vm.tip
            XCTAssertNotEqual(retryTip, tip)
            vm.replayLastShot(); XCTAssertEqual(vm.tip, tip)
            vm.stopPlayback(); XCTAssertEqual(vm.tip, retryTip)
            vm.strike()
            try await waitForAccuracy(vm, playing: true)
            let retryDeadline = Date().addingTimeInterval(20)
            while vm.phase == .computing && Date() < retryDeadline { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertEqual(vm.phase, .playing); XCTAssertEqual(vm.tip, retryTip)
            vm.suspendTeachingActivity(); vm.resumeTeachingActivity(); vm.cameraTransitionBusy = false
            try await waitForAccuracy(vm)
            vm.retry(); try await waitForAccuracy(vm); XCTAssertEqual(vm.tip, retryTip)
            XCTAssertEqual(vm.record?.currentAttempt?.id, first.id)
            XCTAssertEqual(vm.record?.currentAttempt?.fixedTip, tip)
            XCTAssertEqual(vm.record?.validAttempts.count, 1)
            var advanced = try XCTUnwrap(vm.record)
            try advanced.advance()
            XCTAssertEqual(advanced.cursor, 1); XCTAssertNil(advanced.draftTip)
            XCTAssertEqual(advanced.currentTip, advanced.current?.fixedTip)
            withExtendedLifetime(container) {}
        }
    }
    func testAccuracyPocketHeightContinuityFromBothPageModesAcrossSixPockets() async throws {
        let bank = try TrainingBankStore.load()
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 20261021)
        for is3D in [false, true] {
            let container = ModelContainerFactory.makeInMemoryContainer()
            let vm = AccuracyPracticeViewModel(is3D: is3D)
            let wasPremium = vm.limiter.isPremium
            vm.limiter.isPremium = true
            defer { vm.suspendTeachingActivity(); vm.limiter.isPremium = wasPremium }
            vm.attach(context: ModelContext(container))
            vm.setupScene()
            for pocket in TableGeometry.chineseEightBallCuePhys(surfaceY: vm.scene.surfaceY).pockets {
                let index = try XCTUnwrap(Int(pocket.id.replacingOccurrences(of: "pocket_", with: "")))
                let direction = SCNVector3(pocket.isCorner ? (pocket.center.x > 0 ? Float(1) : -1) : 0,
                                           0, pocket.center.z > 0 ? 1 : -1).normalized()
                let target = pocket.center - direction * 0.30
                let cue = target - direction * 0.40
                let board = TrainingBankBoard(gridID: "height-fixture-\(index)", seed: UInt64(index),
                    cue: cue, target: target, aim: pocket.center, pocket: index, angle: 0, side: 1,
                    cueBand: .short, pocketBand: .short, combinationID: "height-fixture",
                    qualification: "test-only", generationAngle: 0)
                var questions = prepared.questions
                questions[0] = .init(board: board, selectedTip: .center)
                vm.start(.init(), prepared: .init(fingerprint: bank.sourceFingerprint, questions: questions))
                vm.cameraTransitionBusy = false
                vm.velocity = 1.5
                vm.strike()
                let deadline = Date().addingTimeInterval(20)
                while vm.phase == .computing && Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
                XCTAssertEqual(vm.phase, .playing)
                let prediction = try XCTUnwrap(vm.lastPrediction)
                let recorder = try XCTUnwrap(prediction.recorder)
                let name = ShotInput.targetBallName
                let entry = try XCTUnwrap(recorder.pocketEntries.first { $0.ball.name == name })
                XCTAssertEqual(entry.pocketID, pocket.id)
                let tail = try XCTUnwrap(recorder.collectionTailsByBallName[name])
                let ballY = vm.scene.surfaceY + BallPhysics.radius
                XCTAssertEqual(tail.start.position.y, Double(ballY), accuracy: 1e-6)
                XCTAssertEqual(entry.ball.position.y, ballY, accuracy: 1e-6)
                let playback = TrajectoryPlayback(recorder: recorder, surfaceY: ballY, railInventory: vm.scene.railInventory)
                let before = try XCTUnwrap(playback.stateAt(ballName: name, time: Float(tail.start.time) - 0.0001))
                let after = try XCTUnwrap(playback.stateAt(ballName: name, time: Float(tail.start.time) + 0.0001))
                XCTAssertLessThan((after.position - before.position).length(), 0.001, "No height jump: \(is3D), \(pocket.id)")
                let railShot = try XCTUnwrap(playback.railShot)
                let track = try XCTUnwrap(railShot.timeline.incoming[name])
                XCTAssertEqual(try XCTUnwrap(track.frame(at: tail.start.time)).position.y, Double(ballY), accuracy: 1e-6)
                XCTAssertLessThan(tail.end.position.y, Double(vm.scene.surfaceY))
                XCTAssertGreaterThan(tail.end.position.y, 0)

                // Height correction must not change planar verdicts or contact times.
                let old = ShotPredictor.simulateFree(cueBall: cue, aimDir: direction, velocity: 1.5,
                    spinX: 0, spinY: 0, surfaceY: 0, balls: [.init(name: name, position: target)])
                XCTAssertEqual(Set(prediction.pocketedBalls), Set(old.pocketedBalls))
                XCTAssertEqual(AccuracyShotJudgement.evaluate(prediction, pocketIndex: index),
                               AccuracyShotJudgement.evaluate(old, pocketIndex: index))
                XCTAssertEqual(entry.time, try XCTUnwrap(old.recorder?.pocketEntries.first { $0.ball.name == name }).time, accuracy: 1e-5)
                let wrongTail = try XCTUnwrap(old.recorder?.collectionTailsByBallName[name])
                XCTAssertGreaterThan(abs(wrongTail.start.position.y - Double(ballY)), 0.79,
                                     "The old zero-height input must fail the same continuity criterion")
                vm.suspendTeachingActivity()
            }
            withExtendedLifetime(container) {}
        }
    }

    func testAccuracyCloseupOnlyMagnifiesCurrentAimAndClearsOnSuspension() async throws {
        for is3D in [false, true] {
            let container = ModelContainerFactory.makeInMemoryContainer()
            let context = ModelContext(container)
            let repository = LocalAccuracyPracticeRepository(context: context)
            let vm = AccuracyPracticeViewModel(is3D: is3D)
            let wasPremium = vm.limiter.isPremium
            vm.limiter.isPremium = true
            defer { vm.suspendTeachingActivity(); vm.limiter.isPremium = wasPremium; withExtendedLifetime(container) {} }
            vm.attach(repository: repository)
            vm.start(.init(), prepared: try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 20261021))
            try await waitForAccuracy(vm)
            vm.setupScene(); vm.cameraTransitionBusy = false
            try await repository.withTrainingWriteAccess {
                XCTAssertTrue(vm.switchTrainingView(to: is3D))
            }
            vm.cameraTransitionBusy = false
            XCTAssertEqual(vm.is3D, is3D)
            do {
                @MainActor func verify() throws -> AimCloseupSnapshot {
                    let snapshot = try XCTUnwrap(vm.closeupSnapshot)
                    let cue = try XCTUnwrap(vm.scene.cueBallNode).position
                    let target = try XCTUnwrap(vm.targetNode).position
                    let direction = try XCTUnwrap(vm.currentPlayerAim)
                    func point(_ p: SCNVector3) -> CGPoint { .init(x: CGFloat(p.x), y: CGFloat(p.z)) }
                    let line = AimLineGeometry.resolve(cue: point(cue), dir: point(direction), target: point(target),
                        ballRadius: CGFloat(BallPhysics.radius), railEnd: point(AngleSceneCalculator.rayToInnerRail(from: cue, dir: direction)))
                    XCTAssertEqual(snapshot.aimLine?.end, line.lineEnd)
                    XCTAssertEqual(snapshot.centerReferenceLine, .init(start: point(cue), end: point(target)))
                    XCTAssertEqual(snapshot.targetReferenceRadius, 2 * snapshot.ballRadius)
                    XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "accuracy.centerReferenceLine", recursively: true))
                    XCTAssertNil(snapshot.ghost); XCTAssertNil(snapshot.idealLine)
                    XCTAssertNil(snapshot.potLine)
                    let auxiliary = try XCTUnwrap(snapshot.auxLine)
                    XCTAssertEqual((auxiliary.start.x + auxiliary.end.x) / 2, CGFloat(target.x), accuracy: 1e-9)
                    XCTAssertEqual((auxiliary.start.y + auxiliary.end.y) / 2, CGFloat(target.z), accuracy: 1e-9)
                    let dot = (auxiliary.end.x - auxiliary.start.x) * CGFloat(target.x - cue.x)
                        + (auxiliary.end.y - auxiliary.start.y) * CGFloat(target.z - cue.z)
                    XCTAssertEqual(dot, 0, accuracy: 1e-7, "Center reference is perpendicular to the actual center line, not an answer")
                    XCTAssertNil(snapshot.aimPointMarker); XCTAssertNil(snapshot.contactMarker)
                    XCTAssertFalse(snapshot.showMissCaption)
                    return snapshot
                }
                let initial = try verify()
                vm.nudgeAim(0.25)
                let moved = try verify()
                XCTAssertNotEqual(moved.aimLine, initial.aimLine)
                XCTAssertEqual(moved.centerReferenceLine, initial.centerReferenceLine)
                XCTAssertEqual(moved.auxLine, initial.auxLine)
                let draft = vm.record?.draftDirection
                vm.suspendTeachingActivity(); XCTAssertNil(vm.closeupSnapshot)
                XCTAssertNil(vm.scene.rootNode.childNode(withName: "accuracy.centerReferenceLine", recursively: true))
                vm.resumeTeachingActivity()
                try await waitForAccuracy(vm)
                XCTAssertEqual(try verify(), moved)
                XCTAssertEqual(vm.record?.draftDirection, draft)
                vm.nudgeAim(180); XCTAssertNil(vm.closeupSnapshot)
            }
        }
    }

    func testAccuracyCloseupPreferencePersistsIndependently() throws {
        let name = "accuracy-closeup-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = TablePreferencesStore(defaults: defaults)
        XCTAssertTrue(store.snapshot(for: .accuracy2D).enabled(.closeup))
        store.apply(.closeup, value: 0, to: .accuracy2D)
        let restored = TablePreferencesStore(defaults: defaults)
        XCTAssertFalse(restored.snapshot(for: .accuracy2D).enabled(.closeup))
        XCTAssertTrue(restored.snapshot(for: .accuracy3D).enabled(.closeup))
        XCTAssertFalse(restored.snapshot(for: .freePlay).enabled(.closeup))
        restored.apply(.closeup, value: 0, to: .accuracy3D)
        restored.apply(.closeup, value: 1, to: .accuracy2D)
        XCTAssertFalse(TablePreferencesStore(defaults: defaults).snapshot(for: .accuracy3D).enabled(.closeup))
    }

    func testAccuracyReplayRestoresTableAndNeverChangesFirstAttempt() async throws {
        for is3D in [false, true] {
            let container = ModelContainerFactory.makeInMemoryContainer()
            var uptime: TimeInterval = 0
            let vm = AccuracyPracticeViewModel(is3D: is3D, uptime: { uptime })
            let wasPremium = vm.limiter.isPremium
            vm.limiter.isPremium = true
            defer { vm.suspendTeachingActivity(); vm.limiter.isPremium = wasPremium }
            vm.attach(context: ModelContext(container))
            vm.start(.init(), prepared: try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 20261021))
            try await waitForAccuracy(vm)
            vm.setupScene(); vm.setCameraMode(vm.cameraMode); vm.cameraTransitionBusy = false
            _ = vm.switchTrainingView(to: is3D)
            try await waitForAccuracy(vm)
            XCTAssertEqual(vm.is3D, is3D)
            vm.cameraTransitionBusy = false
            XCTAssertFalse(vm.canPlayback); XCTAssertFalse(vm.canRetry)
            vm.strike()
            try await waitForAccuracy(vm, playing: true)
            let deadline = Date().addingTimeInterval(20)
            while vm.phase == .computing && Date() < deadline { try await Task.sleep(for: .milliseconds(20)) }
            XCTAssertEqual(vm.phase, .playing)
            XCTAssertNil(vm.scene.rootNode.childNode(withName: "accuracy.centerReferenceLine", recursively: true))
            vm.suspendTeachingActivity(); vm.resumeTeachingActivity()
            try await waitForAccuracy(vm)
            XCTAssertTrue(vm.canPlayback); XCTAssertTrue(vm.canRetry)
            let first = try XCTUnwrap(vm.record)
            let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
            let encoded = try encoder.encode(first)
            let quota = vm.limiter.remainingToday
            let cue = try XCTUnwrap(vm.scene.cueBallNode), target = try XCTUnwrap(vm.targetNode)
            let cuePosition = cue.simdPosition, targetPosition = target.simdPosition
            let cueHidden = cue.isHidden, targetHidden = target.isHidden
            cue.opacity = 0.6
            let opacity = cue.opacity
            cue.eulerAngles = SCNVector3(0.3, 0.6, 0.2)
            let pose = cue.simdOrientation.vector
            let camera = vm.scene.cameraNode.simdTransform
            vm.replayLastShot()
            XCTAssertTrue(vm.isReplaying); XCTAssertFalse(vm.canRetry); XCTAssertFalse(vm.canPlayback)
            XCTAssertEqual(vm.primaryTitle, "停止") // Matches the frozen pre-v78 UI label.
            XCTAssertEqual(vm.scene.currentCameraMode, is3D ? .perspective3D : .topDown2D)
            uptime += 3600 // Standalone replay must not count as another practice hour.
            vm.stopPlayback()
            XCTAssertFalse(vm.isReplaying); XCTAssertEqual(vm.phase, .result)
            XCTAssertEqual(cue.simdPosition, cuePosition); XCTAssertEqual(target.simdPosition, targetPosition)
            XCTAssertEqual(cue.isHidden, cueHidden); XCTAssertEqual(target.isHidden, targetHidden)
            XCTAssertEqual(cue.opacity, opacity); XCTAssertEqual(cue.simdOrientation.vector, pose)
            XCTAssertEqual(vm.scene.cameraNode.simdTransform, camera)
            XCTAssertEqual(try encoder.encode(vm.record), encoded)
            XCTAssertEqual(vm.record?.activeSeconds, 0)
            XCTAssertEqual(vm.limiter.remainingToday, quota)

            vm.retry(); try await waitForAccuracy(vm); vm.nudgeAim(2); vm.velocity = 2.25
            let draft = vm.record?.draftDirection, retryPosition = cue.simdPosition
            vm.replayLastShot(); vm.suspendTeachingActivity(); vm.resumeTeachingActivity()
            try await waitForAccuracy(vm)
            XCTAssertFalse(vm.isReplaying); XCTAssertEqual(vm.phase, .aiming)
            XCTAssertTrue(vm.isRetrying); XCTAssertEqual(vm.record?.draftDirection, draft)
            XCTAssertEqual(vm.velocity, 2.25); XCTAssertEqual(cue.simdPosition, retryPosition)
            XCTAssertEqual(vm.record?.currentAttempt?.id, first.currentAttempt?.id)
            XCTAssertEqual(vm.record?.validAttempts.count, 1); XCTAssertEqual(vm.limiter.remainingToday, quota)
            XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: true))

            // Consecutive retries follow the immediately preceding strike, not the scored first shot.
            let firstAttemptData = try encoder.encode(first.currentAttempt)
            for adjustment: Float in [0.5, -0.75, 1.25] {
                vm.cameraTransitionBusy = false
                vm.nudgeAim(adjustment)
                vm.velocity += 0.1
                let previousDirection = try XCTUnwrap(vm.record?.draftDirection)
                let previousVelocity = Float(vm.velocity)
                XCTAssertNotEqual(previousDirection, first.currentAttempt?.direction)
                vm.strike()
            try await waitForAccuracy(vm, playing: true)
                let retryDeadline = Date().addingTimeInterval(20)
                while vm.phase == .computing && Date() < retryDeadline {
                    try await Task.sleep(for: .milliseconds(20))
                }
                XCTAssertEqual(vm.phase, .playing)
                vm.suspendTeachingActivity(); vm.resumeTeachingActivity()
            try await waitForAccuracy(vm)
                vm.cameraTransitionBusy = false
                XCTAssertTrue(vm.canRetry)
                vm.retry()
                try await waitForAccuracy(vm)
                XCTAssertEqual(vm.phase, .aiming)
                XCTAssertEqual(vm.record?.draftDirection, previousDirection)
                XCTAssertEqual(vm.velocity, Double(previousVelocity), accuracy: 1e-6)
                XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: true))
                XCTAssertEqual(try encoder.encode(vm.record?.currentAttempt), firstAttemptData)
                XCTAssertEqual(vm.record?.validAttempts.count, 1)
                XCTAssertEqual(vm.limiter.remainingToday, quota)
            }
            vm.ownerChanged(); XCTAssertFalse(vm.canPlayback)
            withExtendedLifetime(container) {}
        }
    }

    private func withAccuracyScene(is3D: Bool, _ check: (AccuracyPracticeViewModel) throws -> Void) throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container)
        let vm = AccuracyPracticeViewModel(is3D: is3D)
        let wasPremium = vm.limiter.isPremium
        vm.limiter.isPremium = true
        defer { vm.suspendTeachingActivity(); vm.limiter.isPremium = wasPremium }
        vm.attach(context: context)
        vm.start(.init(), prepared: try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 20261021))
        vm.setupScene()
        vm.cameraTransitionBusy = false
        XCTAssertTrue(vm.switchTrainingView(to: is3D))
        vm.cameraTransitionBusy = false
        XCTAssertEqual(vm.is3D, is3D)
        try check(vm)
        withExtendedLifetime(container) {}
    }

    func testAccuracyContinuousAimKeepsInputEnabledInBothPlayerViews() throws {
        try withAccuracyScene(is3D: true) { vm in
            let rig = try XCTUnwrap(vm.scene.cameraRig)
            rig.viewportSize = CGSize(width: 874, height: 402)
            rig.setTwoViewReadableInsets(UIEdgeInsets(top: 44, left: 116, bottom: 24, right: 116))
            XCTAssertTrue(rig.p01AnchoredTransitions)
            XCTAssertTrue(vm.canPanToAim)
            let question = vm.record?.current?.id
            let fixedTip = vm.tip
            for view: CameraRig.PlayerView in [.thirdPerson, .firstPerson] {
                XCTAssertTrue(vm.requestPlayerView(view, animated: false))
                if view == .thirdPerson { try assertTeachingRollingCameraLifecycle(vm) }
                XCTAssertTrue(vm.canAim)
                let initial = try XCTUnwrap(vm.record?.draftDirection)
                for delta: Float in Array(repeating: 0.2, count: 20) + Array(repeating: -0.2, count: 20) {
                    let previous = try XCTUnwrap(vm.record?.draftDirection)
                    vm.nudgeAim(delta)
                    XCTAssertTrue(vm.canAim, "\(view): a direction sample must not cancel the wheel gesture")
                    XCTAssertFalse(vm.cameraTransitionBusy)
                    XCTAssertNotEqual(vm.record?.draftDirection, previous)
                    let direction = try XCTUnwrap(vm.currentPlayerAim)
                    let camera = try XCTUnwrap(rig.p01Snapshot)
                    XCTAssertEqual(camera.shot.aim.x, direction.x, accuracy: 0.00001)
                    XCTAssertEqual(camera.shot.aim.z, direction.z, accuracy: 0.00001)
                    rig.update(deltaTime: 1 / 60)
                }
                XCTAssertEqual(try XCTUnwrap(vm.record?.draftDirection.x), initial.x, accuracy: 0.00001)
                XCTAssertEqual(try XCTUnwrap(vm.record?.draftDirection.z), initial.z, accuracy: 0.00001)
                XCTAssertEqual(vm.record?.current?.id, question)
                XCTAssertEqual(rig.twoViewMode, view)
            }
            XCTAssertEqual(vm.tip, fixedTip)
            vm.beginTemporaryTopDown()
            XCTAssertTrue(vm.temporaryTopDownActive)
            XCTAssertFalse(vm.canPanToAim)
            let draft = vm.record?.draftDirection
            vm.nudgeAim(20)
            XCTAssertEqual(vm.record?.draftDirection, draft)
            vm.endTemporaryTopDown()
        }
    }

    func testBackgroundRestoresAimWithoutChangingQuestionDraftOrPoses() throws {
        for is3D in [false, true] {
            try withAccuracyScene(is3D: is3D) { vm in
                vm.nudgeAim(1.5); vm.velocity = 2.25
                let record = try XCTUnwrap(vm.record)
                let cue = try XCTUnwrap(vm.scene.cueBallNode)
                let target = try XCTUnwrap(vm.targetNode)
                let cuePosition = cue.simdPosition, targetPosition = target.simdPosition
                let cuePose = cue.simdOrientation, targetPose = target.simdOrientation
                for _ in 0..<3 {
                    XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: true))
                    vm.suspendTeachingActivity()
                    XCTAssertNil(vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: true))
                    vm.resumeTeachingActivity()
                    XCTAssertEqual(vm.phase, .aiming)
                    XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: true))
                    XCTAssertFalse(try XCTUnwrap(vm.scene.cueStick).rootNode.isHidden)
                    XCTAssertEqual(vm.record?.id, record.id)
                    XCTAssertEqual(vm.record?.cursor, record.cursor)
                    XCTAssertEqual(vm.record?.draftDirection, record.draftDirection)
                    XCTAssertEqual(vm.velocity, 2.25)
                    XCTAssertEqual(vm.tip.x, record.current?.fixedTip.x)
                    XCTAssertEqual(vm.tip.y, record.current?.fixedTip.y)
                    XCTAssertEqual(vm.record?.validAttempts.count, 0)
                    XCTAssertEqual(cue.simdPosition, cuePosition); XCTAssertEqual(target.simdPosition, targetPosition)
                    XCTAssertEqual(cue.simdOrientation.vector, cuePose.vector)
                    XCTAssertEqual(target.simdOrientation.vector, targetPose.vector)
                }
            }
        }
    }

    func testInterruptedCalculationRetainsFrozenAttemptWithoutScoringIt() throws {
        for is3D in [false, true] {
            try withAccuracyScene(is3D: is3D) { vm in
                vm.strike()
                XCTAssertEqual(vm.phase, .computing)
                let record = try XCTUnwrap(vm.record)
                let attempt = try XCTUnwrap(record.currentAttempt)
                vm.suspendTeachingActivity()
                vm.setupScene(); vm.resumeTeachingActivity()
                XCTAssertEqual(vm.phase, .result)
                XCTAssertEqual(vm.primaryTitle, "重试")
                XCTAssertEqual(vm.record?.currentAttempt?.id, attempt.id)
                XCTAssertEqual(vm.record?.cursor, record.cursor)
                XCTAssertEqual(vm.record?.draftDirection, record.draftDirection)
                XCTAssertNil(vm.record?.currentAttempt?.result)
                XCTAssertEqual(vm.record?.validAttempts.count, 0)
                XCTAssertNil(vm.scene.rootNode.action(forKey: "accuracy.clock"))
            }
        }
    }

    func testCancellingRestartPreservesSummaryAcrossHostRecreation() throws {
        for is3D in [false, true] {
            try withAccuracyScene(is3D: is3D) { vm in
                vm.finish()
                let record = try XCTUnwrap(vm.record)
                XCTAssertEqual(vm.phase, .summary)
                vm.openSettings(); vm.suspendTeachingActivity()
                XCTAssertTrue(vm.cancelSettings())
                vm.setupScene()
                vm.resumeTeachingActivity()
                XCTAssertEqual(vm.phase, .summary)
                XCTAssertEqual(vm.record?.id, record.id)
                XCTAssertEqual(vm.record?.status, .ended)
                XCTAssertEqual(vm.record?.validAttempts.count, 0)
                XCTAssertNil(vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: true))
            }
        }
    }

    func testCancellingSettingsDuringAimingPreservesDraftAcrossHostRecreation() throws {
        for is3D in [false, true] {
            try withAccuracyScene(is3D: is3D) { vm in
                vm.nudgeAim(-2); vm.velocity = 3
                let direction = vm.record?.draftDirection
                let question = vm.record?.current?.id
                vm.openSettings(); vm.suspendTeachingActivity()
                XCTAssertTrue(vm.cancelSettings())
                vm.setupScene()
                XCTAssertEqual(vm.phase, .aiming)
                XCTAssertEqual(vm.record?.draftDirection, direction)
                XCTAssertEqual(vm.record?.current?.id, question)
                XCTAssertEqual(vm.velocity, 3)
                XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: true))
            }
        }
    }
    func testIndependentAllowancesPersistAndRollOverWithoutChangingPredictionQuota() throws {
        let name = "six-training-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        var now = Date(timeIntervalSince1970: 1_790_000_000)
        let prediction = AngleUsageLimiter(defaults: defaults, now: { now })
        let angle = AngleUsageLimiter(defaults: defaults, now: { now }, namespace: "scene2D")
        let aim = AngleUsageLimiter(defaults: defaults, now: { now }, namespace: "aimPoint2D")
        let accuracy = AngleUsageLimiter(defaults: defaults, now: { now }, namespace: "accuracy2D")
        for _ in 0..<20 { angle.recordQuestion() }
        XCTAssertTrue(angle.isLimitReached)
        XCTAssertEqual(aim.remainingToday, 20); XCTAssertEqual(accuracy.remainingToday, 20)
        XCTAssertEqual(prediction.remainingToday, 20)
        let id = UUID(), submitted = now
        accuracy.recordQuestion(attemptID: id, submittedAt: now)
        let restored = AngleUsageLimiter(defaults: defaults, now: { now }, namespace: "accuracy2D")
        restored.recordQuestion(attemptID: id, submittedAt: now)
        XCTAssertEqual(restored.remainingToday, 19)
        XCTAssertEqual(AngleUsageLimiter(defaults: defaults, now: { now }, namespace: "scene2D").remainingToday, 0)
        angle.isPremium = true; XCTAssertFalse(angle.isLimitReached)
        angle.isPremium = false; XCTAssertTrue(angle.isLimitReached)
        now = now.addingTimeInterval(86400)
        angle.refreshDay(); XCTAssertEqual(angle.remainingToday, 20)
        restored.recordQuestion(attemptID: id, submittedAt: submitted)
        XCTAssertEqual(restored.remainingToday, 20)
    }

    func testMetricsCountInvalidAnswersButAverageOnlyFiniteAbsoluteErrors() {
        let samples: [SceneTrainingSample] = [2.0, -4.0, nil, .nan].map {
            .init(angle: 20, error: $0, signedError: $0, assisted: false)
        }
        let metrics = SceneTrainingMetrics(samples: samples, unit: "mm")
        XCTAssertEqual(metrics.rate, "25.0%")
        XCTAssertEqual(metrics.mean, "3.0mm")
        XCTAssertEqual(SceneTrainingMetrics(samples: [], unit: "°").rate, "—")
        XCTAssertEqual(SceneTrainingMetrics(samples: [], unit: "°").mean, "—")
        XCTAssertEqual(SceneTrainingMetrics.percentage(7, of: 8), "87.5%")
    }

    func testAccuracyTransparencyPersistsSeparatelyForBothModes() throws {
        let name = "six-preferences-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = TablePreferencesStore(defaults: defaults)
        store.apply(.transparency, value: 0.25, to: .accuracy2D)
        store.apply(.transparency, value: 0.75, to: .accuracy3D)
        let restored = TablePreferencesStore(defaults: defaults)
        XCTAssertEqual(restored.snapshot(for: .accuracy2D)[.transparency], 0.25)
        XCTAssertEqual(restored.snapshot(for: .accuracy3D)[.transparency], 0.75)
        XCTAssertEqual(restored.snapshot(for: .freePlay)[.transparency], 0.5)
    }

    func testStatisticsUseActualAngleAndMeanErrorWithoutCombiningAssistance() throws {
        var generator = SceneTrainingGenerator(seed: 15)
        var run = SceneTrainingRun(queue: try generator.batch(.init()))
        let question = try run.next()
        let values: [Double?] = [1, -5, nil]
        let results = try values.map { value -> AngleTestResult in
            let result = AngleTestResult(actualAngle: 0, userAngle: 0, pocketType: "corner", quizType: "aimPoint2D")
            let score = SceneAimScore(status: value == nil ? .backwards : .valid, millimetres: value, straight: false)
            result.trainingMetadataJSON = try XCTUnwrap(run.metadata(unit: "mm", score: score)).json
            return result
        }
        let history = AngleHistoryViewModel()
        history.allResults = results; history.timeRange = .all
        let range = try XCTUnwrap(history.rangeStats.first { $0.sampleCount == 3 })
        XCTAssertEqual(try XCTUnwrap(range.meanError), 3, accuracy: 0.0001)
        XCTAssertEqual(history.invalidCount, 1)
        XCTAssertEqual(history.unit, "mm")
        XCTAssertEqual(results[0].trainingMetadata?.angle, question.actualAngle)
        XCTAssertEqual(history.rangeStats.compactMap(\.sampleCount).reduce(0,+), 3)
        run.assistance.insert("angleHint")
        let assisted = AngleTestResult(actualAngle: 0, userAngle: 0, pocketType: "corner", quizType: "aimPoint2D")
        assisted.trainingMetadataJSON = try XCTUnwrap(run.metadata(unit: "mm", score: .init(status: .valid, millimetres: 30, straight: false))).json
        XCTAssertNotEqual(assisted.cohort, results[0].cohort)
        var payload = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(results[0].trainingMetadataJSON).utf8)) as? [String: Any])
        payload["angle"] = 90
        results[0].trainingMetadataJSON = String(data: try JSONSerialization.data(withJSONObject: payload), encoding: .utf8)
        history.allResults = [results[0]]
        history.timeRange = .all
        XCTAssertEqual(history.rangeStats.last?.sampleCount, 1)
        XCTAssertTrue(history.rangeStats.last?.label.contains("90") == true)
    }

    func testRetryKeepsFirstMissAndExactTipIncludingLastQuestion() throws {
        var generator = SceneTrainingGenerator(seed: 20261021)
        let tip = AccuracyTip(x: 0, y: 0.4)
        let questions = try generator.batch(.init()).prefix(15).enumerated().map {
            AccuracyPracticeQuestion(board: TrainingBankBoard(question: $0.element, seed: UInt64($0.offset)), selectedTip: tip)
        }
        var record = try AccuracyPracticeRecord(ownerKey: "guest:test", is3D: false,
            configuration: .init(), bankFingerprint: "fixture", questions: questions)
        for _ in 0..<15 {
            let first = try record.freezeAttempt()
            var missed = ShotPrediction(); missed.termination = .settled
            let pocket = try XCTUnwrap(record.current).board.pocketIndex
            XCTAssertTrue(record.accept(.init(prediction: missed, pocketIndex: pocket), attemptID: first.id))
            let count = record.validAttempts.count
            record.draftVelocity = 2
            let retry = try record.practiceAttempt()
            XCTAssertNotEqual(retry.id, first.id)
            XCTAssertEqual(retry.fixedTip.x, tip.x); XCTAssertEqual(retry.fixedTip.y, tip.y)
            XCTAssertEqual(retry.velocity, 2)
            var success = missed
            success.events = [.init(time: 1, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName)),
                .init(time: 2, kind: .pocket(ball: ShotInput.targetBallName, pocketId: "pocket_\(pocket)"))]
            let result = AccuracyPracticeAttempt.Result(prediction: success, pocketIndex: pocket)
            XCTAssertFalse(record.accept(result, attemptID: retry.id))
            XCTAssertFalse(record.accept(result, attemptID: first.id))
            XCTAssertEqual(record.validAttempts.count, count)
            XCTAssertEqual(record.successCount, 0)
            try record.advance()
        }
        XCTAssertEqual(record.status, .completed)
        XCTAssertNoThrow(try record.practiceAttempt(), "The fifteenth question can still be retried")
        let restored = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: JSONEncoder().encode(record))
        XCTAssertEqual(restored.validAttempts.count, 15); XCTAssertEqual(restored.successCount, 0)
    }
}

extension SixTrainingUnifiedTests {
    func testV79AccuracyFormal2DOrdinaryShotHasNoCameraRequest() async throws {
        let suite = "v79-accuracy-2d-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let repo = LocalAccuracyPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in })
        let vm = AccuracyPracticeViewModel(is3D: false, limiter: limiter)
        vm.attach(repository: repo)
        vm.start(.init(), prepared: try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31))
        try await waitForAccuracy(vm)
        // attach restores the project's shared view preference, which can override
        // the constructor. Enter formal 2D through the durable page action before
        // installing its scene, as the real host does on entry.
        _ = vm.switchTrainingView(to: false)
        try await waitForAccuracy(vm)
        XCTAssertFalse(vm.is3D)
        vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        try await verifyV79Formal2DPlayback(vm, strike: { vm.strike() }, playing: { vm.phase == .playing },
                                           settled: { vm.phase == .result })
        XCTAssertFalse(vm.is3D)
        XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(try repo.resumable(is3D: false)?.validAttempts.count, 1)
    }

    func testAccuracyClothRollingAndRetry() async throws {
        let suite = "v83-accuracy-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = AccuracyPracticeViewModel(is3D: true, limiter: limiter)
        vm.attach(repository: LocalAccuracyPracticeRepository(context: container.mainContext, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31))
        try await waitForAccuracy(vm); vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        vm.velocity = 2
        try await verifyClothStroke(vm, strike: { vm.strike() }, settled: { vm.phase == .result },
                                    startInCloth: false, undo: vm.retry)
        XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(vm.phase, .aiming)
    }

    func testV79AccuracyOrdinaryCameraUsesAppliedClockAndPracticeKeepsFirstAnswer() async throws {
        let suite = "v79-accuracy-clock-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = AccuracyPracticeViewModel(is3D: true, limiter: limiter)
        vm.attach(repository: LocalAccuracyPracticeRepository(context: container.mainContext, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31))
        try await waitForAccuracy(vm); vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        var firstID: UUID?
        for velocity in [2.0, 0.5] {
            vm.velocity = velocity
            _ = try await verifyV79OrdinaryPlayback(vm, strike: { vm.strike() }, settled: { vm.phase == .result })
            XCTAssertEqual(vm.record?.attempts.count, 1)
            if firstID == nil { firstID = vm.record?.currentAttempt?.id }
            XCTAssertEqual(vm.record?.currentAttempt?.id, firstID)
            vm.retry(); XCTAssertEqual(vm.phase, .aiming)
        }
    }
}

extension SixTrainingUnifiedTests {
    func testV79AccuracySaveRetryRetainsOrdinaryCameraPlan() async throws {
        let suite = "v79-accuracy-save-camera-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let container = ModelContainerFactory.makeInMemoryContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        var rejectResult = false
        // Corrupt only this in-memory destination after the durable input write.
        // The production repository rejects the result save; no production failure hook is needed.
        let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { id, _ in
            guard rejectResult else { return }
            rejectResult = false
            do {
                let session = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == id })
                session.kind = "v79-test-rejected-result"
                try context.save()
            } catch { XCTFail("Could not establish isolated save failure: \(error)") }
        })
        let vm = AccuracyPracticeViewModel(is3D: true, limiter: limiter)
        vm.attach(repository: repo)
        vm.start(.init(), prepared: try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31))
        try await waitForAccuracy(vm); vm.setupScene(); vm.setCameraMode(.perspective3D)
        defer { vm.suspendTeachingActivity() }
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false)); vm.cameraTransitionBusy = false
        rejectResult = true; vm.strike()
        let deadline = Date().addingTimeInterval(60)
        while vm.phase != .saveFailed && Date() < deadline { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .saveFailed)
        XCTAssertEqual(rig.playerView, .firstPerson)
        XCTAssertNil(rig.ordinaryShotCameraPlayback)
        XCTAssertEqual(rig.ordinaryShotCameraRequestCount, 0)
        XCTAssertTrue(vm.lastPrediction?.hasFinalTableState == true)
        let firstID = vm.record?.currentAttempt?.id
        let session = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first)
        session.kind = LocalAccuracyPracticeRepository.kind; try context.save()
        _ = try await verifyV79OrdinaryPlayback(vm, prepareAddress: false,
            strike: { vm.retrySave() }, settled: { vm.phase == .result })
        XCTAssertEqual(vm.record?.currentAttempt?.id, firstID)
        XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(try repo.resumable(is3D: true)?.validAttempts.count, 1)
    }
}

// Real local writes and the production page projection order; no manual view repair.
@MainActor
final class V79PracticeEntryTests: XCTestCase {
    private func waitUntil(_ ready: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(20))
        while !ready() {
            if ContinuousClock.now >= deadline { XCTFail("Entry did not finish its local write"); throw CancellationError() }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
    private func verifyEntry<H: TeachingTableHost>(_ vm: H, ready: () -> Bool) async throws {
        vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        vm.setCameraMode(.perspective3D)
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = CGSize(width: 874, height: 402)
        try await waitUntil(ready)
        rig.update(deltaTime: 1)
        XCTAssertEqual(vm.scene.currentCameraMode, .perspective3D)
        XCTAssertFalse(try XCTUnwrap(vm.scene.cameraNode.camera).usesOrthographicProjection)
        XCTAssertEqual(try XCTUnwrap(rig.p01Snapshot).state.view, .thirdPerson)
        XCTAssertFalse(rig.overviewControlSelected)
    }
    private func withPendingTwoBallEntry(_ body: (TwoBallPracticeViewModel) async throws -> Void) async throws {
        let suite = "v79-entry-lifecycle-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let container = ModelContainerFactory.makeInMemoryContainer()
        let owner = CurrentOwnerContext(defaults: defaults)
        let vm = TwoBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: LocalTwoBallPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _,_ in }))
        vm.start(.init(), prepared: try TwoBallQuestionPreparer.prepare(.init(), seed: 31))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        vm.scene.cameraRig?.viewportSize = .init(width: 874,height: 402)
        XCTAssertEqual(vm.teachingQuestionCameraEntry?.questionID, vm.record?.current?.id)
        try await body(vm)
    }
    func testLocalEntryWaitsForProjectionAfterWriteThenRespectsManualChoice() async throws {
        try await withPendingTwoBallEntry { vm in
            try await waitUntil { !vm.isBusy }
            XCTAssertNotNil(vm.teachingQuestionCameraEntry?.questionID)
            vm.setCameraMode(.perspective3D)
            let rig = try XCTUnwrap(vm.scene.cameraRig)
            rig.update(deltaTime: 1)
            XCTAssertEqual(try XCTUnwrap(rig.p01Snapshot).state.view, .thirdPerson)
            XCTAssertNil(vm.teachingQuestionCameraEntry?.questionID)
            XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
            vm.updateTeachingStrokeCamera(locked: false)
            vm.presentTeachingQuestionCameraEntry()
            XCTAssertEqual(try XCTUnwrap(rig.p01Snapshot).state.view, .firstPerson)
        }
    }
    func testLocalEntryExplicit2DCancelsBeforeWriteUnlock() async throws {
        try await withPendingTwoBallEntry { vm in
            vm.setCameraMode(.topDown2D)
            try await waitUntil { !vm.isBusy }
            XCTAssertNil(vm.teachingQuestionCameraEntry?.questionID)
            XCTAssertEqual(vm.scene.currentCameraMode, .topDown2D)
            XCTAssertEqual(vm.scene.cameraNode.camera?.usesOrthographicProjection, true)
        }
    }
    func testLocalEntryOwnerChangeCancelsBeforeWriteUnlock() async throws {
        try await withPendingTwoBallEntry { vm in
            vm.setCameraMode(.perspective3D)
            let rig = try XCTUnwrap(vm.scene.cameraRig)
            // Entry is still write-locked: no P01 snapshot should exist yet.
            // ownerChanged must revoke the entry before cancel() unlocks writes.
            XCTAssertTrue(rig.p01ShotFrozen)
            XCTAssertNotNil(vm.teachingQuestionCameraEntry?.questionID)
            XCTAssertNil(rig.p01Snapshot)
            vm.ownerChanged()
            try await waitUntil { !vm.isBusy }
            XCTAssertNil(vm.record)
            XCTAssertNil(vm.teachingQuestionCameraEntry?.questionID)
            XCTAssertNil(rig.p01Snapshot, "Write cancellation must not install the old question camera")
        }
    }
    func testLocalEntryLeavingCancelsBeforeWriteUnlock() async throws {
        try await withPendingTwoBallEntry { vm in
            vm.suspendTeachingActivity()
            try await waitUntil { !vm.isBusy }
            XCTAssertNil(vm.teachingQuestionCameraEntry?.questionID)
            XCTAssertEqual(vm.scene.currentCameraMode, .topDown2D)
        }
    }
    func testAccuracyLocalWriteEntryUsesThirdPerson() async throws {
        let suite = "v79-entry-accuracy-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = AccuracyPracticeViewModel(is3D: true, limiter: limiter)
        vm.attach(repository: LocalAccuracyPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        try await verifyEntry(vm, ready: { !vm.isBusy })
    }
    func testSeparationLocalWriteEntryUsesThirdPerson() async throws {
        let suite = "v79-entry-separation-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = SeparationPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: LocalSeparationPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try SeparationQuestionGenerator.prepare(.init(), seed: 31))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        try await verifyEntry(vm, ready: { !vm.isBusy })
    }
    func testTwoBallLocalWriteEntryUsesThirdPerson() async throws {
        let suite = "v79-entry-twoball-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = TwoBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: LocalTwoBallPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try TwoBallQuestionPreparer.prepare(.init(), seed: 31))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        try await verifyEntry(vm, ready: { !vm.isBusy })
    }
    func testThreeBallLocalWriteEntryUsesThirdPerson() async throws {
        let suite = "v79-entry-threeball-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = ThreeBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: LocalThreeBallPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try ThreeBallQuestionPreparer.prepare(.init()))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        try await verifyEntry(vm, ready: { !vm.isBusy })
    }
    func testKBallLocalWriteEntryUsesThirdPerson() async throws {
        let suite = "v79-entry-kball-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = KBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: LocalKBallPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try KBallQuestionPreparer.prepare(.init(), seed: 31))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        try await verifyEntry(vm, ready: { !vm.isBusy })
    }
    func testBankLocalWriteEntryUsesThirdPerson() async throws {
        let suite = "v79-entry-bank-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = BankPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: LocalBankPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try BankQuestionPreparer.prepare(.init(), seed: 31))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        try await verifyEntry(vm, ready: { !vm.isBusy })
    }
    func testKickLocalWriteEntryUsesThirdPerson() async throws {
        let suite = "v79-entry-kick-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = KickPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: LocalKickPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try KickQuestionPreparer.prepare(.init(), seed: 31))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        try await verifyEntry(vm, ready: { !vm.isBusy })
    }
    func testDefenseLocalWriteEntryUsesThirdPerson() async throws {
        let suite = "v79-entry-defense-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let vm = DefensePracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: LocalDefensePracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in }))
        vm.start(.init(), prepared: try DefenseQuestionPreparer.prepare(.init(), seed: 31))
        try await waitUntil { vm.record != nil && !vm.isBusy }
        _ = vm.switchTrainingView(to: true)
        try await waitUntil { !vm.isBusy }
        try await verifyEntry(vm, ready: { !vm.isBusy })
    }
}

@MainActor
final class AccuracyAnswerReviewTests: XCTestCase {
    private func waitUntil(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(25))
        while !condition() {
            guard ContinuousClock.now < deadline else { XCTFail("Accuracy review did not settle"); throw CancellationError() }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
    private func assertPoint(_ actual: SCNVector3?, _ expected: TrainingBankPoint,
                             file: StaticString = #filePath, line: UInt = #line) throws {
        let actual = try XCTUnwrap(actual, file: file, line: line)
        XCTAssertEqual(actual.x, expected.x, accuracy: 1e-6, file: file, line: line)
        XCTAssertEqual(actual.z, expected.z, accuracy: 1e-6, file: file, line: line)
    }
    private func fixture(is3D: Bool, outcome: AccuracyShotJudgement.Outcome = .success) async throws
        -> (AccuracyPracticeViewModel, ModelContainer, LocalAccuracyPracticeRepository, UserDefaults, String) {
        let suite = "accuracy-review-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let container = ModelContainerFactory.makeInMemoryContainer()
        let owner = CurrentOwnerContext(defaults: defaults)
        let repo = LocalAccuracyPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 311)
        var record = try AccuracyPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(),
            bankFingerprint: prepared.fingerprint, questions: prepared.questions)
        record.draftDirection = .init(record.draftDirection.vector.rotatedY(0.08))
        record.draftVelocity = 1.7
        let attempt = try record.freezeAttempt(), board = try XCTUnwrap(record.current).board
        // These fixtures exercise stored-result presentation, not physics qualification.
        var prediction = ShotPrediction(); prediction.termination = .settled
        prediction.finalPositions = [ShotInput.cueBallName: SCNVector3(0.2, 0, 0.1), ShotInput.targetBallName: SCNVector3(0.3, 0, 0.2)]
        prediction.events = [.init(time: 0.1, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName))]
        if outcome == .success || outcome == .scratch || outcome == .wrongPocket {
            let pocket = outcome == .wrongPocket ? (board.pocketIndex + 1) % 6 : board.pocketIndex
            prediction.events.append(.init(time: 0.5, kind: .pocket(ball: ShotInput.targetBallName, pocketId: "pocket_\(pocket)")))
            prediction.pocketedBalls = [ShotInput.targetBallName]
        }
        if outcome == .scratch {
            prediction.events.append(.init(time: 0.6, kind: .pocket(ball: ShotInput.cueBallName, pocketId: "pocket_0")))
            prediction.pocketedBalls.append(ShotInput.cueBallName)
        }
        let result = AccuracyPracticeAttempt.Result(prediction: prediction, pocketIndex: board.pocketIndex)
        XCTAssertEqual(result.outcome, outcome)
        XCTAssertTrue(record.accept(result, attemptID: attempt.id))
        try await repo.withTrainingWriteAccess { try repo.save(record) }
        let vm = AccuracyPracticeViewModel(is3D: is3D, limiter: limiter)
        vm.attach(repository: repo); vm.setupScene(); vm.setCameraMode(is3D ? .perspective3D : .topDown2D)
        vm.cameraTransitionBusy = false
        return (vm, container, repo, defaults, suite)
    }
    func testReviewSettingsPersistShareViewsAndStayPageOnly() throws {
        let suite = "accuracy-review-settings-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let store = TablePreferencesStore(defaults: defaults)
        XCTAssertEqual(store.snapshot(for: .accuracy2D).accuracyReviewLines, .init())
        XCTAssertEqual(store.snapshot(for: .accuracy3D).ghostBallStyle, .default)
        store.setAccuracyReviewLines(.init(aim: false, pocket: true), for: .accuracy3D)
        store.setGhostBallStyle(.init(ring: true, sphere: true), for: .accuracy2D)
        _ = store.beginTraining(.accuracy, source3D: true)
        store.apply(.grid, value: 1)
        let restored = TablePreferencesStore(defaults: defaults)
        for page: TablePreferencePage in [.accuracy2D, .accuracy3D] {
            XCTAssertEqual(restored.snapshot(for: page).accuracyReviewLines, .init(aim: false, pocket: true))
            XCTAssertEqual(restored.snapshot(for: page).ghostBallStyle, .init(ring: true, sphere: true))
        }
        restored.setAccuracyReviewLines(.init(aim: true, pocket: false), for: .dailyClearance)
        XCTAssertNil(restored.general.accuracyReviewLines)
        for page: TablePreferencePage in [.dailyClearance, .sceneAiming2D, .bankPractice2D] {
            XCTAssertNil(restored.snapshot(for: page).accuracyReviewLines)
        }
        XCTAssertEqual(restored.snapshot(for: .dailyClearance).ghostBallStyle, .default)
    }
    func testRestoredSuccessUsesStandardGeometryAndAllDisplayChoicesInBothViews() async throws {
        for is3D in [false, true] {
            let (vm, container, repo, defaults, suite) = try await fixture(is3D: is3D)
            defer { vm.suspendTeachingActivity(); defaults.removePersistentDomain(forName: suite); withExtendedLifetime(container) {} }
            let board = try XCTUnwrap(vm.record?.current?.board)
            let attempt = try XCTUnwrap(vm.record?.currentAttempt)
            let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
            let original = try encoder.encode(attempt)
            XCTAssertTrue(vm.showsStandardAnswer)
            try assertPoint(vm.scene.cueBallNode?.position, board.cue)
            try assertPoint(vm.targetNode?.position, board.target)
            XCTAssertFalse(try XCTUnwrap(vm.targetNode).isHidden)
            let ghost = try XCTUnwrap(vm.scene.ghostBallNode)
            let y = vm.scene.surfaceY + BallPhysics.radius
            let expected = AngleSceneCalculator.ghostBallPosition(targetBall: SCNVector3(board.target.x, y, board.target.z),
                pocket: SCNVector3(board.effectiveAim.x, y, board.effectiveAim.z), ballRadius: BallPhysics.radius)
            try assertPoint(ghost.position, .init(expected))
            XCTAssertEqual(ghost.position.y, y, accuracy: 1e-6)
            XCTAssertEqual(hypot(ghost.position.x - board.target.x, ghost.position.z - board.target.z), 2 * BallPhysics.radius, accuracy: 1e-6)
            for style: GhostBallStyle in [.none, .default, .init(ring: false, sphere: true), .init(ring: true, sphere: true)] {
                for aim in [false, true] { for pocket in [false, true] {
                    var preferences = TablePreferenceSnapshot()
                    preferences.ghostBallStyle = style
                    preferences.accuracyReviewLines = .init(aim: aim, pocket: pocket)
                    vm.applyReviewPreferences(preferences)
                    XCTAssertFalse(ghost.isHidden)
                    XCTAssertTrue(vm.scene.ghostRingNodes.allSatisfy { $0.isHidden == !style.ring })
                    if style.sphere { XCTAssertFalse(try XCTUnwrap(vm.scene.ghostSphereNode).isHidden) }
                    else { XCTAssertNotEqual(vm.scene.ghostSphereNode?.isHidden, false) }
                    XCTAssertEqual(vm.scene.strikeLineNode?.isHidden, !aim)
                    XCTAssertEqual(vm.scene.pocketLineNode?.isHidden, !pocket)
                    try assertPoint(ghost.position, .init(expected))
                    try assertPoint(vm.currentPlayerAim, attempt.direction)
                    XCTAssertEqual(try encoder.encode(try XCTUnwrap(vm.record?.currentAttempt)), original)
                } }
            }
            XCTAssertEqual(vm.outcomeText, "完成：\(Int(board.angle.rounded()))度")
            vm.suspendTeachingActivity(); vm.resumeTeachingActivity()
            try await waitUntil { !vm.isBusy }
            XCTAssertTrue(vm.showsStandardAnswer); XCTAssertFalse(ghost.isHidden)
            vm.openSettings(); XCTAssertEqual(vm.phase, .settings)
            XCTAssertTrue(vm.cancelSettings()); XCTAssertFalse(ghost.isHidden)
            try await waitUntil { vm.canRetry }
            vm.retry(); XCTAssertEqual(vm.phase, .aiming); XCTAssertFalse(vm.showsStandardAnswer)
            XCTAssertTrue(ghost.isHidden); XCTAssertEqual(vm.scene.strikeLineNode?.isHidden, true)
            XCTAssertEqual(vm.scene.pocketLineNode?.isHidden, true)
            try assertPoint(vm.currentPlayerAim, attempt.direction)
            XCTAssertEqual(vm.velocity, Double(attempt.velocity))
            XCTAssertEqual(vm.tip, attempt.fixedTip)
            XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "accuracy.aimLine", recursively: false))
            vm.applyReviewPreferences(.init(ghostBallStyle: .init(ring: true, sphere: true), accuracyReviewLines: .init()))
            XCTAssertTrue(ghost.isHidden, "Changing settings during retry must not reveal the answer")
            XCTAssertEqual(try repo.resumable(is3D: is3D)?.currentAttempt?.id, attempt.id)
        }
    }
    func testFailuresKeepFinalStateAndNeverRevealAnswer() async throws {
        for outcome: AccuracyShotJudgement.Outcome in [.missed, .wrongPocket, .scratch] {
            let (vm, container, _, defaults, suite) = try await fixture(is3D: false, outcome: outcome)
            defer { vm.suspendTeachingActivity(); defaults.removePersistentDomain(forName: suite); withExtendedLifetime(container) {} }
            vm.applyReviewPreferences(.init(ghostBallStyle: .init(ring: true, sphere: true), accuracyReviewLines: .init()))
            XCTAssertFalse(vm.showsStandardAnswer)
            XCTAssertEqual(vm.scene.ghostBallNode?.isHidden, true)
            XCTAssertEqual(vm.scene.strikeLineNode?.isHidden, true)
            XCTAssertEqual(vm.scene.pocketLineNode?.isHidden, true)
            XCTAssertEqual(vm.scene.cueBallNode?.position.x, 0.2)
            XCTAssertEqual(vm.targetNode?.isHidden, outcome != .missed)
        }
    }
    func testRealSuccessfulShotRestoresReviewAndReplayThenLatestRetryInput() async throws {
        #if DEBUG && targetEnvironment(simulator)
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 311)
        let fixture = try AccuracyPreparedRound.reviewFixture(replacing: prepared.questions, fingerprint: prepared.fingerprint)
        for is3D in [false, true] {
            let suite = "accuracy-review-real-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            let container = ModelContainerFactory.makeInMemoryContainer()
            let repo = LocalAccuracyPracticeRepository(context: container.mainContext, owner: CurrentOwnerContext(defaults: defaults), enqueue: { _, _ in })
            let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
            let vm = AccuracyPracticeViewModel(is3D: is3D, limiter: limiter)
            defer { vm.suspendTeachingActivity(); defaults.removePersistentDomain(forName: suite) }
            vm.attach(repository: repo); vm.start(.init(), prepared: fixture)
            try await waitUntil { vm.record != nil && !vm.isBusy }
            vm.setupScene(); vm.setCameraMode(is3D ? .perspective3D : .topDown2D); vm.cameraTransitionBusy = false
            let board = fixture.questions[0].board
            let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: board.target.vector, pocket: board.effectiveAim.vector, ballRadius: BallPhysics.radius)
            let desired = SCNVector3(ghost.x - board.cue.x, 0, ghost.z - board.cue.z)
            let current = try XCTUnwrap(vm.currentPlayerAim)
            // Use the project's XZ rotation convention: positive turns towards +z.
            let degrees = (atan2(desired.z, desired.x) - atan2(current.z, current.x)) * 180 / .pi
            vm.nudgeAim(degrees + 0.05); vm.velocity = 1.8
            try await waitUntil { !vm.isBusy }
            let player = try XCTUnwrap(vm.currentPlayerAim)
            let cue = try XCTUnwrap(vm.scene.cueBallNode)
            cue.eulerAngles = SCNVector3(0.12, 0.34, 0.56)
            let cueOrientation = cue.simdOrientation.vector
            vm.applyReviewPreferences(.init(ghostBallStyle: .init(ring: true, sphere: true), accuracyReviewLines: .init()))
            XCTAssertEqual(vm.scene.ghostBallNode?.isHidden, true)
            if is3D {
                _ = try await verifyV79OrdinaryPlayback(vm, strike: vm.strike, settled: { vm.phase == .result })
            } else {
                try await verifyV79Formal2DPlayback(vm, strike: vm.strike, playing: { vm.phase == .playing }, settled: { vm.phase == .result })
            }
            XCTAssertEqual(vm.record?.currentAttempt?.result?.outcome, .success, vm.outcomeText)
            XCTAssertTrue(vm.showsStandardAnswer)
            XCTAssertLessThan(simd_length(cue.simdOrientation.vector - cueOrientation), 1e-6)
            try assertPoint(vm.scene.cueBallNode?.position, board.cue)
            try assertPoint(vm.targetNode?.position, board.target)
            XCTAssertEqual(vm.scene.ghostBallNode?.isHidden, false)
            let firstID = vm.record?.currentAttempt?.id
            vm.cameraTransitionBusy = false
            XCTAssertTrue(vm.canPlayback)
            vm.replayLastShot(); XCTAssertTrue(vm.isReplaying)
            XCTAssertEqual(vm.scene.ghostBallNode?.isHidden, true)
            vm.stopPlayback(); XCTAssertFalse(vm.isReplaying); XCTAssertTrue(vm.showsStandardAnswer)
            XCTAssertEqual(vm.scene.ghostBallNode?.isHidden, false)
            try assertPoint(vm.scene.cueBallNode?.position, board.cue)
            vm.cameraTransitionBusy = false; vm.retry()
            try assertPoint(vm.currentPlayerAim, .init(player))
            vm.nudgeAim(25); vm.velocity = 0.7
            let retryDirection = try XCTUnwrap(vm.currentPlayerAim)
            try await waitUntil { !vm.isBusy }
            if is3D {
                _ = try await verifyV79OrdinaryPlayback(vm, strike: vm.strike, settled: { vm.phase == .result })
            } else {
                try await verifyV79Formal2DPlayback(vm, strike: vm.strike, playing: { vm.phase == .playing }, settled: { vm.phase == .result })
            }
            XCTAssertFalse(vm.showsStandardAnswer, "The first successful score cannot reveal an answer after a failed retry")
            XCTAssertEqual(vm.scene.ghostBallNode?.isHidden, true)
            vm.cameraTransitionBusy = false; vm.retry()
            try assertPoint(vm.currentPlayerAim, .init(retryDirection))
            XCTAssertEqual(vm.velocity, Double(Float(0.7)))
            XCTAssertEqual(vm.record?.currentAttempt?.id, firstID)
            XCTAssertEqual(vm.record?.successCount, 1)
            XCTAssertEqual(try repo.resumable(is3D: is3D)?.successCount, 1)
        }
        #else
        throw XCTSkip("The deterministic native UI board is a Debug simulator fixture")
        #endif
    }
}
