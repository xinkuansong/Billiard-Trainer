import XCTest
import SceneKit
import SwiftData
@testable import CuePhys

@MainActor
final class ThreeBallPracticeTests: XCTestCase {

    func testMiddlePocketDirectionReviewedExamplesAndMirrors() throws {
        // Independent expected values from the accepted Python v2 atlas; world X/Z metres.
        let cases: [((Double, Double), (Double, Double), (Double, Double), Double)] = [
            ((-0.96659178082192,0.073416438356164), (-0.37647671232877,-0.29540547945205), (-1.1447397260274,-0.30375616438356), 0.8885107986011), // A1
            ((0.013719135802469,0.32729938271605), (0.070555555555555,-0.30966049382716), (-1.1328086419753,0.28418209876543), 0.75796747872099), // A2
            ((0.013719135802469,0.32729938271605), (0.070555555555555,-0.30966049382716), (1.016,0.1778), 1), // A3
            ((0.11060286798259,0.32897133347594), (0.07112,-0.3048), (-1.13284,0.28448), 0.70791693103051), // B1
            ((0.0096052163476654,0.32721339494682), (0.07112,-0.3048), (-1.13284,0.28448), 0.76021388840366), // B2
            ((-0.11001253705667,0.30381811016385), (0.07112,-0.3048), (-1.13284,0.28448), 0.78310964913593), // B3
            ((0.015307564304917,-0.057007804760153), (0.07112,-0.3048), (-1.13284,0.28448), 0.82508842672252), // C1
            ((-0.084983298867737,0.23175307294117), (0.07112,-0.3048), (-1.13284,0.28448), 0.79150540465325), // C2
            ((-0.16839305782803,0.47190929898506), (0.07112,-0.3048), (-1.13284,0.28448), 0.76351955292885), // C3
            ((-0.11001253705667,0.30381811016385), (0.07112,-0.3048), (-0.18077056119441,0.19787547497035), 0.97521253132982), // D1
            ((-0.11001253705667,0.30381811016385), (0.07112,-0.3048), (-0.61266299886741,0.047872934055616), 0.86366892231401), // D2
            ((-0.11001253705667,0.30381811016385), (0.07112,-0.3048), (-1.1645255581162,-0.14379697933543), 0.78310964913593), // D3
            ((0.14076354626012,0.3263693722483), (0.07112,-0.3048), (-1.13284,0.28448), 0.68625695609527), // E1
            ((0.039899954795669,0.32943206224334), (0.07112,-0.3048), (-1.13284,0.28448), 0.74772185657782), // E2
            ((-0.060611775926021,0.31638575258241), (0.07112,-0.3048), (-1.13284,0.28448), 0.77880406882985), // E3
            ((-0.15844783396365,0.28725034381313), (0.07112,-0.3048), (-1.13284,0.28448), 0.78001580888139), // E4
            ((-0.25120613506392,0.24231138048368), (0.07112,-0.3048), (-1.13284,0.28448), 0.80304723261808), // E5
            ((-0.33641276432553,0.18217232570362), (0.07112,-0.3048), (-1.13284,0.28448), 0.82872154124701), // E6
        ]
        for (c, b, z, expected) in cases {
            for mx in [-1.0, 1.0] {
                for mz in [-1.0, 1.0] {
                    let result = try XCTUnwrap(MiddlePocketDirectionScore.evaluate(
                        cue: (c.0*mx,c.1*mz), ball: (b.0*mx,b.1*mz), third: (z.0*mx,z.1*mz), pocket: mz == 1 ? 4 : 5))
                    XCTAssertEqual(result.coefficient, expected, accuracy: 1e-7)
                    XCTAssertTrue((0.6...1).contains(result.coefficient))
                    XCTAssertTrue((0...1).contains(result.thirdSideArea))
                    XCTAssertEqual(result.version, MiddlePocketDirectionScore.version)
                }
            }
        }
        XCTAssertEqual(MiddlePocketDirectionScore.evaluate(cue: (0,0.4), ball: (0,-0.2), third: (-1,0.2), pocket: 4)?.coefficient, 1)
        XCTAssertNil(MiddlePocketDirectionScore.evaluate(cue: (0,0.4), ball: (0,-0.2), third: (-1,0.2), pocket: 0))
        XCTAssertNil(MiddlePocketDirectionScore.evaluate(cue: (.nan,0), ball: (0,-0.2), third: (-1,0.2), pocket: 4))
        XCTAssertNil(MiddlePocketDirectionScore.evaluate(cue: (0,-0.2), ball: (0,-0.2), third: (-1,0.2), pocket: 4))
    }

    func testDirectionOnlyFirstStageAndSnapshotCompatibility() throws {
        let (source, original) = try fixture()
        var q = source; q.plannedPocket = 4
        var prediction = original
        // Reviewed A2 geometry, settled positions deliberately differ from question's starting board.
        prediction.finalPositions[ShotInput.cueBallName] = SCNVector3(0.013719136, 0, 0.32729938)
        prediction.finalPositions[ThreeBallQuestionPreparer.secondBallName] = SCNVector3(0.070555556, 0, -0.30966049)
        prediction.finalPositions[ThreeBallQuestionPreparer.thirdBallName] = SCNVector3(-1.13280864, 0, 0.2841821)
        let first = try ThreeBallShot(question: q, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY)
        XCTAssertNil(first.failure)
        let direction = try XCTUnwrap(first.directionAdjustment), comfort = try XCTUnwrap(first.comfort)
        XCTAssertLessThan(direction.coefficient, 0.8)
        XCTAssertEqual(first.freeScore, comfort.total * direction.coefficient, accuracy: 1e-10)
        XCTAssertTrue(first.scoreDetails.contains("分离方向系数　×"))
        XCTAssertTrue(first.scoreDetails.hasSuffix(String(format: "得分　%.1f", first.freeScore)))
        let decoded = try JSONDecoder().decode(ThreeBallShot.self, from: JSONEncoder().encode(first))
        XCTAssertEqual(decoded.directionAdjustment, direction)
        XCTAssertEqual(decoded.scoreDetails, first.scoreDetails)
        var legacy = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(first)) as? [String: Any])
        legacy.removeValue(forKey: "directionAdjustment")
        let old = try JSONDecoder().decode(ThreeBallShot.self, from: JSONSerialization.data(withJSONObject: legacy))
        XCTAssertNil(old.directionAdjustment); XCTAssertEqual(old.freeScore, first.freeScore)
        XCTAssertFalse(old.scoreDetails.contains("分离方向"))
        q.stage = 1; q.third = nil
        let second = try ThreeBallShot(question: q, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY)
        XCTAssertNil(second.directionAdjustment)
        XCTAssertEqual(second.freeScore, try XCTUnwrap(second.comfort).total)
        XCTAssertFalse(second.scoreDetails.contains("分离方向"))
        q.stage = 0; q.third = source.third
        prediction.pocketedBalls.append(ShotInput.cueBallName)
        let failed = try ThreeBallShot(question: q, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY)
        XCTAssertEqual(failed.freeScore, 0); XCTAssertNil(failed.directionAdjustment)
    }

    func testManualPocketFeedbackOnlyAfterAcceptedSelection() async throws {
        let (question, _) = try fixture()
        let suite = "ThreeBallSelectionFeedback.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: "feedback", limit: 3)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let repository = LocalThreeBallPracticeRepository(context: container.mainContext, enqueue: { _,_ in })
        let vm = ThreeBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: repository)
        // This test exercises synchronous accepted-action feedback. Acquire the
        // real write permit first; queued UI writes are covered by V78 tests.
        try await TrainingWriteAdmission.perform(in: container) {
        vm.start(.init(), prepared: .init(fingerprint: "test", question: question))
        var count = 0; vm.scene.pocketSelectionHaptic = { count += 1 }
        XCTAssertTrue(vm.canSelectPocket)
        vm.selectPocket(at: 2); vm.selectPocket(at: 2)
        XCTAssertEqual(count, 2)
        XCTAssertEqual(vm.record?.current?.plannedPocket, 2)
        vm.selectPocket(at: 99); XCTAssertEqual(count, 2)
        vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        XCTAssertTrue(vm.switchTrainingView(to: true))
        let rig = try XCTUnwrap(vm.scene.cameraRig)
        rig.viewportSize = .init(width: 874, height: 402)
        XCTAssertTrue(rig.p01AnchoredTransitions)
        XCTAssertTrue(vm.requestPlayerView(.thirdPerson, animated: false))
        try assertTeachingRollingCameraLifecycle(vm)
        let direction = try XCTUnwrap(vm.currentPlayerAim)
        let cameraBeforeObservation = try XCTUnwrap(rig.p01Snapshot).pose
        let questionBeforeObservation = vm.record?.current?.id
        let pocketBeforeObservation = vm.selectedPocketIndex
        rig.handleHorizontalSwipe(delta: 90)
        XCTAssertNotEqual(rig.p01Snapshot?.pose, cameraBeforeObservation)
        XCTAssertEqual(vm.currentPlayerAim?.x, direction.x)
        XCTAssertEqual(vm.currentPlayerAim?.z, direction.z)
        XCTAssertEqual(vm.record?.current?.id, questionBeforeObservation)
        XCTAssertEqual(vm.selectedPocketIndex, pocketBeforeObservation)
        XCTAssertEqual(vm.record?.current?.plannedPocket, 2)
        let countAfterObservation = count
        vm.openSettings(); vm.selectPocket(at: 3)
        XCTAssertEqual(count, countAfterObservation)
        XCTAssertEqual(vm.record?.current?.plannedPocket, 2)
        }
    }

    func testUnplayableContinuationEndsAtZeroAndRetryPreservesFirstAnswer() throws {
        let (source, prediction) = try fixture()
        var rejected: [Int] = []
        for pocket in 0..<6 {
            var q = source; q.plannedPocket = pocket
            let shot = try ThreeBallShot(question: q, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY)
            guard shot.failure == TrainingPracticeNotice.noDirectRoute else { continue }
            rejected.append(pocket)
            XCTAssertEqual(shot.freeScore, 0)
            XCTAssertEqual(shot.resultText, "0分，无法进指定袋，请重打")
            var record = ThreeBallPracticeRecord(ownerKey: "test", is3D: false, configuration: .init(),
                prepared: .init(fingerprint: "test", question: q))
            record.accept(shot)
            XCTAssertFalse(record.canAdvanceStage)
            XCTAssertTrue(record.questionComplete)
            XCTAssertEqual(record.averageScore, 0)
            record = try ThreeBallPracticeRecord.decodePayload(record.encodedPayload())
            record.retryLastStroke()
            XCTAssertEqual(record.current?.stage, 0)
            XCTAssertEqual(record.current?.board.cue.x, source.board.cue.x)
            XCTAssertEqual(record.current?.plannedPocket, pocket)
            XCTAssertFalse(record.showingResult)
            XCTAssertEqual(record.attempts.count, 1)
            XCTAssertEqual(record.consumed.count, 1)
        }
        XCTAssertFalse(rejected.isEmpty)
        print("NOTICE_REJECTED_POCKETS \(rejected)")
    }

    func testRecoverableNoticesDoNotSwallowSimulationOrStorageErrors() throws {
        XCTAssertNotNil(TrainingPracticeNotice.recoverable(SeparationQuestionGenerator.Failure.noDirectRoute))
        XCTAssertNotNil(TrainingPracticeNotice.recoverable(SeparationQuestionGenerator.Failure.inaccessible))
        XCTAssertFalse(try XCTUnwrap(TrainingPracticeNotice.recoverable(
            SeparationQuestionGenerator.Failure.inaccessible, reference: true)).text.contains("0分"))
        XCTAssertNil(TrainingPracticeNotice.recoverable(SeparationQuestionGenerator.Failure.incomplete))
        XCTAssertNil(TrainingPracticeNotice.recoverable(CocoaError(.fileWriteOutOfSpace)))
        XCTAssertNil(TrainingPracticeNotice.recoverable(CancellationError()))
        let q = try XCTUnwrap(ThreeBallBank.load().auditQuestions(limit: 1).first)
        let target = q.board.target.vector
        let aim = q.board.effectiveAim.vector
        let direction = SCNVector3(aim.x-target.x, 0, aim.z-target.z)
        let cue = SCNVector3(target.x+direction.x*0.4, target.y, target.z+direction.z*0.4)
        let board = ThreeBallQuestionPreparer.board(id: "impossible", cue: cue, target: target, pocket: q.board.pocketIndex)
        XCTAssertThrowsError(try SeparationQuestionGenerator.solve(board: board, input: .init(),
            surfaceY: BTTablePhysics.surfaceY, profile: AccuracyTipSelector.renderedProfile())) { error in
            guard case SeparationQuestionGenerator.Failure.noDirectRoute = error else {
                return XCTFail("Expected route rejection, got \(error)")
            }
        }
    }

    func testThreeSecondNoticeTimerAndOldTimerCannotClearReplacement() async throws {
        let center = BTRuleNoticeCenter()
        center.show("first", tone: .info, priority: .ruling)
        try await Task.sleep(for: .milliseconds(2000))
        XCTAssertEqual(center.message?.text, "first")
        center.show(TrainingPracticeNotice.cannotPot, tone: .info, priority: .ruling)
        try await Task.sleep(for: .milliseconds(1250))
        XCTAssertEqual(center.message?.text, TrainingPracticeNotice.cannotPot)
        try await Task.sleep(for: .milliseconds(1900))
        XCTAssertNil(center.message)
        XCTAssertNotEqual(TrainingPracticeNotice(text: "same"), TrainingPracticeNotice(text: "same"))
    }

    func testHistoricalRouteRetryReplayAndRestoration() async throws {
        let suite="ThreeBallHistory."+UUID().uuidString,defaults=try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { defaults.removePersistentDomain(forName:suite) }
        let limiter=AngleUsageLimiter(defaults:defaults,namespace:suite);limiter.isPremium=true
        let (q,prediction)=try fixture()
        let shot=try ThreeBallShot(question:q,input:.init(),prediction:prediction,surfaceY:BTTablePhysics.surfaceY)
        let container=ModelContainerFactory.makeInMemoryContainer()
        let repo=LocalThreeBallPracticeRepository(context:container.mainContext,enqueue:{ _,_ in })
        var record=ThreeBallPracticeRecord(ownerKey:repo.ownerKey,is3D:false,configuration:.init(),
            prepared:.init(fingerprint:try ThreeBallBank.currentFingerprint(),question:q))
        record.accept(shot);try repo.save(record)
        let vm=ThreeBallPracticeViewModel(is3D:false,limiter:limiter,defaults:defaults)
        vm.attach(repository:repo);vm.setupScene();defer { vm.suspendTeachingActivity() }
        try await waitForWrite { !vm.isBusy && vm.record?.current?.stage == 1 }
        // Successful first stroke automatically advances to the next stage.
        XCTAssertEqual(vm.record?.current?.stage, 1)
        XCTAssertEqual(vm.phase, .aiming)
        XCTAssertTrue(vm.canRetry)
        XCTAssertNil(vm.scene.rootNode.childNode(withName: "threeBall.actual", recursively: true))
        vm.retry()
        try await waitForWrite { !vm.isBusy && vm.record?.current?.stage == 0 }
        assertRecordedRouteColor(vm.scene,names:["threeBall.actual"],historical:true)
        vm.replayLastShot()
        try await waitForWrite { vm.isReplaying && vm.phase == .playing }
        assertRecordedRouteColor(vm.scene,names:["threeBall.actual"],historical:false)
        vm.stopPlayback()
        try await waitForWrite { !vm.isBusy }
        assertRecordedRouteColor(vm.scene,names:["threeBall.actual"],historical:true)
        vm.suspendTeachingActivity()
        try await waitForWrite { !vm.isBusy }
        let restored=ThreeBallPracticeViewModel(is3D:false,limiter:limiter,defaults:defaults)
        restored.attach(repository:repo);restored.setupScene();defer { restored.suspendTeachingActivity() }
        try await waitForWrite { !restored.isBusy }
        assertRecordedRouteColor(restored.scene,names:["threeBall.actual"],historical:true)
        XCTAssertEqual(restored.record?.consumed.count,1)
    }

    private func waitForWrite(_ condition: () -> Bool, file: StaticString = #filePath,
                              line: UInt = #line) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(10))
        while !condition() {
            if ContinuousClock.now >= deadline {
                XCTFail("Three-ball write did not settle", file: file, line: line)
                throw CancellationError()
            }
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    private func fixture() throws -> (ThreeBallQuestion, ShotPrediction) {
        let bank = try ThreeBallBank.load()
        for var q in try bank.auditQuestions(limit: 30) {
            q.plannedPocket = 5
            let p = try ThreeBallQuestionPreparer.solve(question: q, input: .init(),
                surfaceY: BTTablePhysics.surfaceY, profile: AccuracyTipSelector.renderedProfile())
            if ThreeBallQuestionPreparer.failure(p, pocket: q.board.pocketIndex) == nil { return (q,p) }
        }
        throw ThreeBallBank.Failure.unavailable
    }
    func testBankSourceAndAllFilters() throws {
        let bank = try ThreeBallBank.load()
        XCTAssertEqual(bank.fingerprint, try ThreeBallBank.currentFingerprint())
        let questions = try bank.auditQuestions()
        XCTAssertEqual(questions.count, 111025)
        let allIDs = Set(questions.map(\.contentID))
        XCTAssertEqual(allIDs.count, questions.count)
        for q in questions {
            XCTAssertEqual(q.stage, 0); XCTAssertNil(q.plannedPocket)
            XCTAssertTrue(q.third?.isFinite == true)
            XCTAssertNotEqual(q.ballNumber, q.secondBallNumber)
            XCTAssertEqual(q.ballNumber > 8, q.secondBallNumber > 8)
            XCTAssertEqual(q.thirdBallNumber, 8)
        }
        var c = SceneTrainingConfiguration(); c.angleSelection = [.small]
        for _ in 0..<20 { XCTAssertTrue(try bank.draw(c, excluding: []).board.matches(c)) }
        XCTAssertThrowsError(try bank.draw(c, excluding: allIDs)) { error in
            guard case ThreeBallBank.Failure.unavailable = error else { return XCTFail("\(error)") }
        }
        let last = try XCTUnwrap(questions.last { $0.board.matches(c) })
        XCTAssertEqual(try bank.draw(c, excluding: allIDs.subtracting([last.contentID])).contentID, last.contentID)
    }

    func testIndexPartitionsOriginalRowsWithoutChangingAnyFilter() throws {
        let bank = try ThreeBallBank.load()
        let questions = try bank.auditQuestions()
        var seen = Set<Int>()
        for pool in bank.pools {
            let b = pool.representative
            let angle = SceneTrainingConfiguration.AngleRange.allCases.map {
                $0.degrees.contains(Int((b.generationAngle ?? b.angle).rounded()))
            }
            let rails = SceneTrainingConfiguration.RailDistance.allCases.map {
                SceneTrainingRailGeometry.matches(b.target.vector, selection: [$0])
            }
            for i in pool.ordinals {
                guard questions.indices.contains(i), seen.insert(i).inserted else { return XCTFail("Duplicate or invalid ordinal \(i)") }
                let q = questions[i].board
                guard q.cueBand == b.cueBand, q.pocketBand == b.pocketBand,
                      (q.pocketIndex < 4) == (b.pocketIndex < 4),
                      angle == SceneTrainingConfiguration.AngleRange.allCases.map({
                          $0.degrees.contains(Int((q.generationAngle ?? q.angle).rounded()))
                      }), rails == SceneTrainingConfiguration.RailDistance.allCases.map({
                          SceneTrainingRailGeometry.matches(q.target.vector, selection: [$0])
                      }) else { return XCTFail("Filter mismatch at \(i)") }
            }
        }
        XCTAssertEqual(seen.count, questions.count)
    }

    func testIndexEvictionAndReloadDoNotInvalidatePractice() throws {
        let bank = try ThreeBallBank.load()
        XCTAssertTrue(try ThreeBallBank.load() === bank)
        ThreeBallBank.purge()
        XCTAssertEqual(ThreeBallBank.loadedCount, 0)
        let old = try bank.draw(.init(), excluding: [])
        let fresh = try ThreeBallBank.load()
        XCTAssertFalse(fresh === bank)
        XCTAssertEqual(bank.fingerprint, fresh.fingerprint)
        XCTAssertEqual(ThreeBallBank.loadedCount, 111025)
        XCTAssertNotEqual(try fresh.draw(.init(), excluding: [old.contentID]).contentID, old.contentID)
    }
    func testPreselectionFreezeTrueContinuationAndMean() throws {
        let (q,p) = try fixture()
        let prepared = ThreeBallQuestionPreparer.Prepared(fingerprint: "test", question: q)
        var record = ThreeBallPracticeRecord(ownerKey: "test", is3D: false, configuration: .init(), prepared: prepared)
        let shot = try ThreeBallShot(question: q, input: .init(), prediction: p, surfaceY: BTTablePhysics.surfaceY)
        record.accept(shot); record.showingResult = true
        XCTAssertEqual(record.attempts.count, 1); XCTAssertEqual(record.consumed.count, 1)
        XCTAssertNil(record.questionAverage); XCTAssertTrue(record.canAdvanceStage)
        record.selectPocket(0); XCTAssertEqual(record.current?.plannedPocket, 5)
        record.accept(shot); XCTAssertEqual(record.attempts.count, 1)
        try record.advanceStage()
        let next = try XCTUnwrap(record.current)
        XCTAssertEqual(next.stage, 1); XCTAssertNil(next.plannedPocket); XCTAssertNil(next.third)
        XCTAssertEqual(next.identity, q.identity)
        XCTAssertEqual(next.ballNumber, q.secondBallNumber); XCTAssertEqual(next.secondBallNumber, 8)
        XCTAssertEqual(next.board.pocketIndex, 5)
        XCTAssertEqual(next.board.cue.x, p.finalPositions[ShotInput.cueBallName]?.x)
        XCTAssertEqual(next.board.target.z, p.finalPositions[ThreeBallQuestionPreparer.secondBallName]?.z)
        XCTAssertEqual(next.second.x, p.finalPositions[ThreeBallQuestionPreparer.thirdBallName]?.x)
        record.selectPocket(1)
        let secondQ = try XCTUnwrap(record.current)
        let secondP = try ThreeBallQuestionPreparer.solve(question: secondQ, input: .init(),
            surfaceY: BTTablePhysics.surfaceY, profile: AccuracyTipSelector.renderedProfile())
        let second = try ThreeBallShot(question: secondQ, input: .init(), prediction: secondP, surfaceY: BTTablePhysics.surfaceY)
        record.accept(second); record.showingResult = true
        XCTAssertEqual(record.questionAverage, (shot.freeScore + second.freeScore)/2)
        XCTAssertEqual(record.averageScore, (shot.freeScore + second.freeScore)/2)
        XCTAssertEqual(record.consumed.count, 1); XCTAssertEqual(record.attempts.count, 2)
        let decoded = try ThreeBallPracticeRecord.decodePayload(record.encodedPayload())
        XCTAssertTrue(decoded.isCompatible); XCTAssertEqual(decoded.current?.plannedPocket, 1)
        XCTAssertEqual(decoded.firstStageScore, shot.freeScore)
        XCTAssertNotNil(shot.comfort)
        XCTAssertEqual(decoded.firstStageCheckpoint?.shot.comfort, shot.comfort)
        XCTAssertEqual(decoded.latestShot?.comfort, second.comfort)
        XCTAssertEqual(decoded.firstStageCheckpoint?.shot.scoreDetails, shot.scoreDetails)
        XCTAssertEqual(decoded.current?.identity, q.identity)
        XCTAssertEqual(decoded.latestShot?.secondPocket, 1)
        XCTAssertEqual(decoded.latestShot?.frames.keys.sorted(), second.frames.keys.sorted())
    }
    func testMissingPocketCannotSubmitAndRetryCannotRewriteFirstAnswer() throws {
        let (selected,p) = try fixture(); var q = selected; q.plannedPocket = nil
        XCTAssertThrowsError(try ThreeBallShot(question: q, input: .init(), prediction: p, surfaceY: BTTablePhysics.surfaceY))
        var record = ThreeBallPracticeRecord(ownerKey: "test", is3D: true, configuration: .init(),
            prepared: .init(fingerprint: "test", question: selected))
        let first = try ThreeBallShot(question: selected, input: .init(), prediction: p, surfaceY: BTTablePhysics.surfaceY)
        let retry = try ThreeBallShot(question: selected, input: .init(), prediction: p, surfaceY: BTTablePhysics.surfaceY)
        record.accept(first); record.accept(retry)
        XCTAssertEqual(record.attempts.count, 1); XCTAssertEqual(record.attempts.first?.id, first.id)
        XCTAssertEqual(record.latestShot?.id, retry.id); XCTAssertEqual(record.consumed.count, 1)
        record.selectPocket(0); XCTAssertEqual(record.current?.plannedPocket, 5)
        var legacy = first
        legacy.comfort = nil
        let restored = try JSONDecoder().decode(ThreeBallShot.self, from: JSONEncoder().encode(legacy))
        XCTAssertEqual(restored.freeScore, first.freeScore)
        XCTAssertNil(restored.comfort)
        XCTAssertTrue(restored.scoreDetails.contains("未保存评分分项"))
    }
    func testIdenticalComfortFormulaAndThirdBallObstruction() throws {
        let (_,p) = try fixture()
        let cue = try XCTUnwrap(p.finalPositions[ShotInput.cueBallName])
        let target = try XCTUnwrap(p.finalPositions[ThreeBallQuestionPreparer.secondBallName])
        for pocket in 0..<6 {
            let expected = TwoBallComfortScore.evaluateFreePosition(cue: (Double(cue.x),Double(cue.z)),
                ball: (Double(target.x),Double(target.z)), pocket: pocket)?.total ?? 0
            XCTAssertEqual(ThreeBallQuestionPreparer.score(cue: cue, target: target, pocket: pocket,
                obstacle: nil, surfaceY: BTTablePhysics.surfaceY), expected, accuracy: 1e-10)
        }
        let aim = AngleSceneCalculator.effectivePocketAimPoint(targetBall: target, pocketIndex: 5, surfaceY: BTTablePhysics.surfaceY)
        let ghost = AngleSceneCalculator.ghostBallPosition(targetBall: target, pocket: aim, ballRadius: BallPhysics.radius)
        let obstacle = SCNVector3((cue.x+ghost.x)/2, cue.y, (cue.z+ghost.z)/2)
        XCTAssertEqual(ThreeBallQuestionPreparer.score(cue: cue, target: target, pocket: 5,
            obstacle: obstacle, surfaceY: BTTablePhysics.surfaceY), 0)

    }
    func testRepositoryOwnerQuotaAndRoundTrip() throws {
        let (q,p) = try fixture()
        let container = ModelContainerFactory.makeInMemoryContainer()
        let repository = LocalThreeBallPracticeRepository(context: container.mainContext, enqueue: { _,_ in })
        var record = ThreeBallPracticeRecord(ownerKey: repository.ownerKey, is3D: false, configuration: .init(),
            prepared: .init(fingerprint: "test", question: q))
        record.accept(try ThreeBallShot(question: q, input: .init(), prediction: p, surfaceY: BTTablePhysics.surfaceY))
        record.showingResult = true
        try repository.save(record)
        XCTAssertEqual(try repository.resumable(is3D: false)?.current?.plannedPocket, 5)
        XCTAssertEqual(try repository.resumable(is3D: true)?.current?.plannedPocket, 5)
        let sessions = try container.mainContext.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.first?.kind, TrainingSessionKind.threeBallPractice)
        XCTAssertEqual(HistoryViewModel.assembleThreeBallSessions(sessions: sessions).records.count, 1)
        let pending = try container.mainContext.fetch(FetchDescriptor<SyncPendingItem>())
        XCTAssertEqual(pending.filter { $0.entityId == record.id }.count, 1)
        let suite = "threeball-test-\(UUID())", defaults = UserDefaults(suiteName: "threeball-test-temp")!
        defer { defaults.removePersistentDomain(forName: "threeball-test-temp") }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite)
        for _ in 0..<2 { for (id,date) in record.consumed { limiter.recordQuestion(attemptID: id, submittedAt: date) } }
        XCTAssertEqual(limiter.questionsUsedToday, 1)
    }
    func testOwnerTransferAndRollbackPreserveBothStageIntents() throws {
        let (q,p) = try fixture()
        let suite = "threeball-owner-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults), source = owner.ownerKey
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let repo = LocalThreeBallPracticeRepository(context: context, owner: owner, enqueue: { _,_ in })
        var record = ThreeBallPracticeRecord(ownerKey: source, is3D: true, configuration: .init(),
            prepared: .init(fingerprint: "test", question: q))
        record.accept(try ThreeBallShot(question: q, input: .init(), prediction: p, surfaceY: BTTablePhysics.surfaceY))
        record.showingResult = true
        try record.advanceStage(); record.selectPocket(1); try repo.save(record)
        let destination = OwnerKey.account("three-ball-transfer")
        XCTAssertThrowsError(try OwnerTransferService(context: context, saveAction: { _ in
            throw CocoaError(.fileWriteOutOfSpace)
        }).transfer(from: source, to: destination))
        XCTAssertEqual(try repo.resumable(is3D: true)?.ownerKey, source)
        XCTAssertEqual(try OwnerTransferService(context: context).transfer(from: source, to: destination).sessions, 1)
        owner.useAccount(userID: "three-ball-transfer")
        let restored = try XCTUnwrap(repo.resumable(is3D: true))
        XCTAssertEqual(restored.current?.plannedPocket, 1)
        XCTAssertEqual(restored.current?.board.pocketIndex, 5)
        XCTAssertEqual(restored.attempts.first?.pocket, 5)
    }

    func testEverySameGroupPairAndOrderIsFrozenInQuestion() throws {
        let (source, _) = try fixture()
        for first in 1...7 {
            for second in 1...7 where first != second {
                for stripes in [false, true] {
                    var q = source
                    q.identity = .init(solid: first, stripedFirst: stripes, secondInGroup: second)
                    let decoded = try JSONDecoder().decode(ThreeBallQuestion.self, from: JSONEncoder().encode(q))
                    XCTAssertEqual(decoded.identity, q.identity)
                    XCTAssertEqual(decoded.ballNumber, first + (stripes ? 8 : 0))
                    XCTAssertEqual(decoded.secondBallNumber, second + (stripes ? 8 : 0))
                    XCTAssertNotEqual(decoded.ballNumber, decoded.secondBallNumber)
                    XCTAssertEqual(decoded.ballNumber > 8, decoded.secondBallNumber > 8)
                    XCTAssertEqual(decoded.thirdKey, "_8")
                    var next = decoded; next.stage = 1; next.third = nil
                    XCTAssertEqual(next.ballNumber, decoded.secondBallNumber); XCTAssertEqual(next.secondKey, "_8")
                    XCTAssertEqual(next.board.cue.x, source.board.cue.x)
                    XCTAssertEqual(next.second.z, source.second.z)
                }
            }
        }
        for second in [0, 1, 8] {
            var invalid = source; invalid.identity = .init(solid: 1, stripedFirst: false, secondInGroup: second)
            let record = ThreeBallPracticeRecord(ownerKey: "test", is3D: false, configuration: .init(),
                prepared: .init(fingerprint: "test", question: invalid))
            XCTAssertFalse(record.isCompatible)
        }
    }

    func testRandomIdentityNeverMixesGroupsAndPreservesLegacyHistory() throws {
        var groups: Set<Bool> = []
        for _ in 0..<1000 {
            let identity = ThreeBallBallIdentity.random()
            groups.insert(identity.first > 8)
            XCTAssertTrue(identity.isValid)
            XCTAssertNotNil(identity.secondInGroup)
            XCTAssertNotEqual(identity.first, identity.second)
            XCTAssertEqual(identity.first > 8, identity.second > 8)
            XCTAssertNotEqual(identity.first, 8); XCTAssertNotEqual(identity.second, 8)
        }
        XCTAssertEqual(groups, [false, true])
        let old = try JSONDecoder().decode(ThreeBallBallIdentity.self,
            from: Data(#"{"solid":3,"stripedFirst":true}"#.utf8))
        XCTAssertEqual(old.first, 11); XCTAssertEqual(old.second, 3)
        XCTAssertEqual(try JSONDecoder().decode(ThreeBallBallIdentity.self, from: JSONEncoder().encode(old)), old)
        XCTAssertNotEqual(ThreeBallBank.appearancePolicy, "matching-pair-black8-v1")
    }

    func testRetryAcrossAutomaticStagePreservesPlanPosesAndFirstAnswer() throws {
        let (q,p) = try fixture()
        var record = ThreeBallPracticeRecord(ownerKey: "test", is3D: false, configuration: .init(),
            prepared: .init(fingerprint: "test", question: q))
        record.initialPoses = ["_white": [0,0,0,1]]
        let shot = try ThreeBallShot(question: q, input: .init(), prediction: p, surfaceY: BTTablePhysics.surfaceY)
        record.accept(shot)
        try record.advanceStage()
        record.selectPocket(2)
        record = try ThreeBallPracticeRecord.decodePayload(record.encodedPayload())
        XCTAssertTrue(record.canRetryPreviousStage)
        XCTAssertEqual(record.current?.board.pocketIndex, 5)
        record.retryLastStroke()
        XCTAssertEqual(record.current?.stage, 0)
        XCTAssertEqual(record.current?.plannedPocket, 5)
        XCTAssertEqual(record.current?.board.cue.x, q.board.cue.x)
        XCTAssertEqual(record.initialPoses["_white"], [0,0,0,1])
        XCTAssertFalse(record.plannedPocketLocked)
        record.selectPocket(2)
        XCTAssertEqual(record.current?.plannedPocket, 2)
        let retry = try ThreeBallShot(question: XCTUnwrap(record.current), input: .init(), prediction: p, surfaceY: BTTablePhysics.surfaceY)
        record.accept(retry)
        XCTAssertEqual(record.attempts.count, 1)
        XCTAssertEqual(record.attempts.first?.pocket, 5)
        XCTAssertEqual(record.attempts.first?.score, shot.freeScore)
        try record.advanceStage()
        XCTAssertEqual(record.current?.board.pocketIndex, 2)
        XCTAssertEqual(record.firstStageScore, retry.freeScore)
        XCTAssertEqual(record.consumed.count, 1)
    }

    func testPracticePocketRolesArePersistentAndShareBothColours() throws {
        let scene = AngleTrainingScene()
        scene.setupScene(enhancedRendering: false)
        let markers = scene.addPocketMarkers().compactMap { $0 as? PocketLeatherMarker }
        XCTAssertEqual(markers.count, 6)
        scene.setPracticePocketRoles(current: 0, next: 2)
        XCTAssertEqual(markers[0].style, .practiceCurrent)
        XCTAssertEqual(markers[2].style, .continuationTarget)
        scene.cancelPocketSelectionFeedback()
        XCTAssertEqual(markers[0].style, .practiceCurrent)
        scene.setPracticePocketRoles(current: 2, next: 2)
        XCTAssertEqual(markers[2].style, .practiceBoth)
        let both = try XCTUnwrap(markers[2].childNodes.first { $0.name == "leather_practiceBoth" })
        XCTAssertFalse(both.isHidden)
        XCTAssertEqual(both.geometry?.materials.count, 2)
        XCTAssertEqual(markers[0].style, .original)
    }

}

extension ThreeBallPracticeTests {
    func testV79Formal2DOrdinaryShotAdvancesStageWithoutCameraRequest() async throws {
        let suite = "v79-three-2d-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let container = ModelContainerFactory.makeInMemoryContainer()
        let owner = CurrentOwnerContext(defaults: defaults)
        let repo = LocalThreeBallPracticeRepository(context: container.mainContext, owner: owner, enqueue: { _, _ in })
        let (question, _) = try fixture()
        let vm = ThreeBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo)
        vm.start(.init(), prepared: .init(fingerprint: try ThreeBallBank.currentFingerprint(), question: question))
        try await waitForWrite { vm.record != nil && !vm.isBusy }
        vm.setupScene(); try await waitForWrite { !vm.isBusy }
        defer { vm.suspendTeachingActivity() }
        vm.setPlaysStroke(true)
        try await verifyV79Formal2DPlayback(vm, strike: { vm.strike() }, playing: { vm.phase == .playing }, settled: {
            vm.record?.current?.stage == 1 && vm.phase == .aiming && !vm.isBusy
        })
        XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(vm.record?.current?.ballNumber, question.secondBallNumber)
        XCTAssertEqual(vm.record?.current?.board.pocketIndex, question.plannedPocket)
        XCTAssertFalse(vm.is3D)
    }

    func testClothStageAdvanceAndRetry() async throws {
        let suite = "v83-three-camera-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let container = ModelContainerFactory.makeInMemoryContainer()
        let repo = LocalThreeBallPracticeRepository(context: container.mainContext, enqueue: { _, _ in })
        var (question, _) = try fixture(); question.plannedPocket = nil
        let vm = ThreeBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo)
        vm.start(.init(), prepared: .init(fingerprint: try ThreeBallBank.currentFingerprint(), question: question))
        try await waitForWrite { vm.record != nil && !vm.isBusy }
        vm.setupScene(); try await waitForWrite { !vm.isBusy }
        defer { vm.suspendTeachingActivity() }
        vm.setCameraMode(.perspective3D)
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        vm.selectPocket(at: 5)
        try await waitForWrite { vm.record?.current?.plannedPocket == 5 && !vm.isBusy }
        vm.setPlaysStroke(true)
        try await verifyClothStroke(vm, strike: { vm.strike() }, settled: {
            vm.record?.current?.stage == 1 && vm.phase == .aiming && !vm.isBusy
        }, advances: true) {
            vm.retry()
            try await self.waitForWrite { vm.record?.current?.stage == 0 && !vm.isBusy }
        }
    }

    func testV79PlanCommitCurrentShaftAndRealStagePlayback() async throws {
        let suite = "v79-three-camera-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let container = ModelContainerFactory.makeInMemoryContainer()
        let repo = LocalThreeBallPracticeRepository(context: container.mainContext, enqueue: { _, _ in })
        var (question, _) = try fixture(); question.plannedPocket = nil
        let vm = ThreeBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo)
        vm.start(.init(), prepared: .init(fingerprint: try ThreeBallBank.currentFingerprint(), question: question))
        try await waitForWrite { vm.record != nil && !vm.isBusy }
        vm.setupScene(); try await waitForWrite { !vm.isBusy }
        defer { vm.suspendTeachingActivity() }
        vm.setCameraMode(.perspective3D)
        let rig = try XCTUnwrap(vm.scene.cameraRig); rig.viewportSize = .init(width: 874, height: 402)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        let aim = try XCTUnwrap(vm.currentPlayerAim)
        vm.beginTemporaryTopDown(); XCTAssertTrue(vm.temporaryTopDownActive)
        // Entering the view persists its observation receipt. Respect that admission
        // before the next user action, as the native UI does across separate events.
        try await waitForWrite { !vm.isBusy }
        vm.selectPocket(at: 5)
        try await waitForWrite { vm.record?.current?.plannedPocket == 5 && !vm.isBusy }
        vm.endTemporaryTopDown()
        XCTAssertEqual(rig.playerView, .thirdPerson)
        XCTAssertEqual(vm.teachingCameraDecision?.submissionCount, 1)
        XCTAssertEqual(vm.record?.current?.stage, 0)
        XCTAssertEqual(rig.p01Snapshot?.shot.aim.x, aim.x)
        XCTAssertEqual(rig.p01Snapshot?.shot.aim.z, aim.z)
        for _ in 0..<240 { rig.update(deltaTime: 1 / 120) }
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        let before = try XCTUnwrap(rig.p01Snapshot)
        vm.beginTemporaryTopDown(); try await waitForWrite { !vm.isBusy }; vm.endTemporaryTopDown()
        XCTAssertEqual(rig.playerView, .firstPerson)
        XCTAssertEqual(rig.p01Snapshot?.pose, before.pose)
        XCTAssertEqual(vm.teachingCameraDecision?.submissionCount, 1)
        vm.setPlaysStroke(true)
        let plan = try await verifyV79OrdinaryPlayback(vm, strike: { vm.strike() }, settled: {
            vm.record?.current?.stage == 1 && vm.phase == .aiming && !vm.isBusy
        })
        XCTAssertEqual(plan.reason, .targetPocket)
        XCTAssertEqual(plan.targets, [ShotInput.targetBallName])
        XCTAssertFalse(plan.targets.contains(ThreeBallQuestionPreparer.secondBallName))
        XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(vm.record?.current?.stage, 1)
        vm.retry(); try await waitForWrite { vm.record?.current?.stage == 0 && !vm.isBusy }
        vm.setPlaysStroke(false)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false)); vm.cameraTransitionBusy = false
        vm.strike(); try await waitForWrite { vm.record?.current?.stage == 1 && !vm.isBusy }
        XCTAssertEqual(rig.playerView, .thirdPerson)
        XCTAssertEqual(rig.ordinaryShotCameraRequestCount + rig.ordinaryShotCameraMergedCount, 1)
        XCTAssertEqual(vm.record?.attempts.count, 1)
        vm.selectPocket(at: 1)
        try await waitForWrite { vm.record?.current?.plannedPocket == 1 && !vm.isBusy }
        vm.setPlaysStroke(true)
        let secondPlan = try await verifyV79OrdinaryPlayback(vm, strike: { vm.strike() }, settled: {
            vm.phase == .result && !vm.isBusy
        })
        XCTAssertEqual(vm.record?.current?.stage, 1)
        XCTAssertEqual(vm.record?.attempts.count, 2)
        XCTAssertEqual(secondPlan.targets, [ShotInput.targetBallName])
        XCTAssertFalse(secondPlan.targets.contains(ThreeBallQuestionPreparer.secondBallName))
    }
}
