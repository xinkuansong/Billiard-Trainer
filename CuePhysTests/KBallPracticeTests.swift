import XCTest
import SceneKit
import SwiftData
@testable import CuePhys

final class KBallPracticeTests: XCTestCase {
    func testContactLanguagesPreserveJudgementAndRailOrder() throws {
        let failures: [KBallJudgement.Failure] = [.incomplete, .firstContact, .pocket, .missingK, .rail, .railOrder, .railFacts]
        for item in failures {
            let encoded = try JSONEncoder().encode(item)
            for language in CueLanguage.allCases {
                for previous in [true, false] {
                    let message = language.contactOutcome(previous: previous, failure: item, observedRail: nil)
                    XCTAssertFalse(message.contains("{"))
                    if language == .simplified {
                        XCTAssertEqual(message, (previous ? "上杆：" : "本杆：") + item.rawValue + " · 失败")
                    } else {
                        XCTAssertFalse(message.contains(item.rawValue))
                        XCTAssertTrue(message.contains(language == .english ? "Failed" : "失敗"))
                    }
                }
            }
            XCTAssertEqual(try JSONEncoder().encode(item), encoded)
            XCTAssertEqual(try JSONDecoder().decode(KBallJudgement.Failure.self, from: encoded), item)
        }
        XCTAssertEqual(CueLanguage.simplified.contactOutcome(previous: false, failure: nil, observedRail: nil),
                       "本杆：进A并按要求K到B · 成功")
        XCTAssertEqual(CueLanguage.simplified.contactOutcome(previous: true, failure: .rail, observedRail: 0),
                       "上杆：K球库次不符（本杆：0库） · 失败")
        XCTAssertFalse(CueLanguage.english.contactOutcome(previous: true, failure: .rail, observedRail: 0).contains("0"))
        for (index, ordinal) in ["1st", "2nd", "3rd"].enumerated() {
            let count = index + 1
            XCTAssertEqual(CueLanguage.english.contactRail(count, required: true), ordinal + " cushion")
            XCTAssertEqual(CueLanguage.simplified.contactRail(count, required: false), "\(count)库")
            for language in CueLanguage.allCases {
                let message = language.contactOutcome(previous: false, failure: .rail, observedRail: count)
                XCTAssertTrue(message.contains(String(count)))
                XCTAssertFalse(message.contains("{"))
            }
        }
    }

    /// Opt-in, final-bundle audit. Normal runs exercise the representative contract tests below.
    func testPromotedPocketJawReferencesInAppHost() throws {
        let env = ProcessInfo.processInfo.environment
        guard let folder = env["QJ_JAW_AUDIT"], let family = env["QJ_JAW_FAMILY"] else {
            throw XCTSkip("Run with the bulk pocket-jaw reference manifest")
        }
        let directory = URL(fileURLWithPath: folder)
        let keys = try JSONDecoder().decode([String].self,
            from: Data(contentsOf: directory.appendingPathComponent(family + "-changed.json")))
        let expected = Set(keys)
        XCTAssertEqual(expected.count, keys.count)
        XCTAssertFalse(expected.isEmpty)
        let y = BTTablePhysics.surfaceY
        var seen = Set<String>(), failed = [String]()
        func replay(_ id: String, _ operation: () throws -> ShotPrediction) {
            guard expected.contains(id) else { return }
            if !seen.insert(id).inserted { failed.append(id + ":duplicate"); return }
            do {
                let prediction = try autoreleasepool(invoking: operation)
                if ShotPredictor.bankPocketContactCount(events: prediction.events) != 0 { failed.append(id + ":jaw") }
            } catch { failed.append(id + ":" + String(describing: error)) }
        }
        switch family {
        case "bank":
            for entry in try BankPracticeBankStore.load().questions {
                replay(entry.id) { try BankQuestion(id: UUID(), source: entry).demonstrationShot(surfaceY: y).prediction() }
            }
        case "kball":
            let store = try KBallBankStore.load()
            for entry in store.index.layouts {
                let layout = try store.layout(entry)
                let board = try KBallQuestionPreparer.board(layout)
                for source in layout.questions {
                    replay(source.id) {
                        let q = KBallQuestion(id: UUID(), layout: layout, source: source, board: board)
                        let player = try KBallQuestionPreparer.solve(layout: layout, question: source,
                            input: q.demonstrationInput, surfaceY: y, profile: TwoBallQuestionPreparer.renderedProfile())
                        XCTAssertNil(KBallJudgement.failure(player, pocket: board.pocketIndex, question: source, requiresReferenceTiming: true), source.id)
                        XCTAssertEqual(ShotPredictor.bankPocketContactCount(events: player.events), 0, source.id)
                        return try q.demonstrationShot(surfaceY: y).prediction()
                    }
                }
            }
        case "two":
            let store = try TwoBallBankStore.load(), profile = TwoBallQuestionPreparer.renderedProfile()
            for entry in store.index.layouts {
                let layout = try store.layout(entry), board = try store.board(for: layout)
                let routes = Dictionary(uniqueKeysWithValues: layout.routes.map { ($0.id, $0) })
                for cell in layout.questions {
                    let second = TrainingBankPoint(SCNVector3(Float(cell.p[0]), 0, Float(cell.p[1])))
                    var perCell = Set<Int>()
                    let selected = (0..<4).flatMap { mask -> [(Int, [Int])] in
                        var config = SceneTrainingConfiguration()
                        config.allowsVerticalSpin = mask & 1 != 0
                        config.allowsSideSpin = mask & 2 != 0
                        return cell.references(for: config).enumerated().filter { _, pair in
                            guard let p = routes[pair[0]] else { return false }
                            return (config.allowsVerticalSpin || p.sy == 0) && (config.allowsSideSpin || p.sx == 0)
                        }
                    }
                    for (rank, ref) in selected {
                        guard perCell.insert(ref[0]).inserted else { continue }
                        let id = "\(layout.id)#\(cell.id)/\(ref[0])"
                        replay(id) {
                            let param = try XCTUnwrap(routes[ref[0]])
                            let route = try XCTUnwrap(TwoBallQuestionPreparer.materialize(board: board, second: second,
                                parameter: param, pocket: ref[1], rank: rank, profile: profile))
                            let q = TwoBallQuestion(id: UUID(), board: board, cellID: cell.id, second: second, routes: [route])
                            let player = try TwoBallQuestionPreparer.solve(board: board, second: second, input: param.input, surfaceY: y, profile: profile)
                            let shot = try TwoBallShot(question: q, input: param.input, prediction: player, surfaceY: y)
                            XCTAssertNil(shot.failure, id)
                            XCTAssertEqual(shot.continuationUnavailable, false, id)
                            XCTAssertEqual(ShotPredictor.bankPocketContactCount(events: player.events), 0, id)
                            return try q.demonstrationShot(surfaceY: y).prediction()
                        }
                    }
                }
            }
        default: XCTFail("Unknown family " + family)
        }
        XCTAssertEqual(seen, expected)
        XCTAssertTrue(failed.isEmpty, failed.prefix(10).joined(separator: ", "))
        let report: [String: Any] = ["family": family, "expected": keys.count, "seen": seen.count, "failed": failed]
        try JSONSerialization.data(withJSONObject: report).write(
            to: directory.appendingPathComponent(family + "-app-replay.json"), options: .atomic)
    }

    func testReferenceDemonstratesBothRequestedContactTimings() throws {
        for timing in KBallTiming.allCases {
            var configuration = KBallConfiguration()
            configuration.filter.timing = timing
            let question = try KBallQuestionPreparer.prepare(configuration, seed: 31).question
            let shot = try question.demonstrationShot(surfaceY: BTTablePhysics.surfaceY)
            XCTAssertEqual(shot.observedRail, question.source.rail)
            XCTAssertNil(shot.failure)
            XCTAssertEqual(shot.input, question.demonstrationInput)
        }
    }

    func testDemonstrationUnlockUsesDistinctCompletedShotsAndSurvivesResume() throws {
        let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 31)
        var record = KBallPracticeRecord(ownerKey: "test", is3D: false, configuration: .init(), prepared: prepared)
        let first = try shot(prepared.question, succeeds: false)
        record.accept(first); record.accept(first)
        XCTAssertFalse(record.demonstrationUnlocked)
        record.accept(try shot(prepared.question, succeeds: false))
        record = try KBallPracticeRecord.decodePayload(record.encodedPayload())
        XCTAssertFalse(record.demonstrationUnlocked)
        var early = KBallPracticeRecord(ownerKey: "test", is3D: false, configuration: .init(), prepared: prepared)
        early.accept(try shot(prepared.question, succeeds: true))
        XCTAssertTrue(early.demonstrationUnlocked)
        record.accept(try shot(prepared.question, succeeds: false))
        XCTAssertTrue(record.demonstrationUnlocked)
        XCTAssertEqual(record.attempts.count, 1)
    }

    func testFilteringUsesObservedRailAndSelectedTiming() throws {
        var config = KBallConfiguration()
        config.filter = .init(rail: 3, timing: .before, grade: nil, pocket: .middle)
        let first = try KBallQuestionPreparer.prepare(config, seed: 29)
        XCTAssertEqual(first.question.source.rail, 3)
        XCTAssertEqual(first.question.source.railsBeforeK.count, 2)
        XCTAssertEqual(first.question.source.timing, .before)
        XCTAssertGreaterThanOrEqual(first.question.board.pocketIndex, 4)
        XCTAssertEqual(first.question.layout.questions.count, 1)
        let next = try KBallQuestionPreparer.prepare(config, excluding: [first.question.contentID], seed: 29)
        XCTAssertNotEqual(first.question.contentID, next.question.contentID)
    }
    func testRetryCannotChangeFirstAnswerAndPayloadRoundTrips() throws {
        let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 30)
        var record = KBallPracticeRecord(ownerKey: "test", is3D: false, configuration: .init(), prepared: prepared)
        let failed = try shot(prepared.question, succeeds: false)
        record.accept(failed)
        let success = try shot(prepared.question, succeeds: true)
        record.accept(success); record.accept(success)
        XCTAssertEqual(record.attempts.count, 1)
        XCTAssertEqual(record.successCount, 0)
        XCTAssertEqual(record.latestShot?.id, success.id)
        XCTAssertEqual(record.currentAttempt?.id, failed.id)
        let restored = try KBallPracticeRecord.decodePayload(record.encodedPayload())
        XCTAssertTrue(restored.isCompatible)
        XCTAssertEqual(restored.attempts.count, 1)
        XCTAssertEqual(restored.latestShot?.id, success.id)
        XCTAssertFalse(TrainingSessionKind.countsTowardAccuracy(TrainingSessionKind.kBallPractice))
        XCTAssertFalse(TrainingSessionKind.countsTowardGoal(TrainingSessionKind.kBallPractice))

        // Same bank and initial input as the language UI route. Both strokes go through the
        // player solver, including the retry with the bank's tip position and speed.
        let fixed = try KBallQuestionPreparer.prepare(.init(), seed: 29)
        let q = fixed.question
        XCTAssertEqual([q.ballNumber, q.secondBallNumber], [1, 8])
        XCTAssertEqual(q.railHintSegments.count, 2)
        let y = BTTablePhysics.surfaceY
        func playerShot(_ input: SeparationInput) throws -> KBallShot {
            let result = try KBallQuestionPreparer.solve(layout: q.layout, question: q.source,
                input: input, surfaceY: y, profile: AccuracyTipSelector.renderedProfile())
            return try KBallShot(question: q, input: input, prediction: result, surfaceY: y)
        }
        var actual = KBallPracticeRecord(ownerKey: "fixed", is3D: false, configuration: .init(), prepared: fixed)
        let miss = try playerShot(actual.draftInput)
        XCTAssertEqual(miss.failure, .missingK, q.contentID)
        actual.accept(miss)
        let hit = try playerShot(q.demonstrationInput)
        XCTAssertNil(hit.failure, q.contentID)
        actual.accept(hit)
        let decoded = try KBallPracticeRecord.decodePayload(actual.encodedPayload())
        XCTAssertTrue(decoded.canResumeCurrentTraining)
        XCTAssertEqual(decoded.current?.id, q.id)
        XCTAssertEqual(decoded.currentAttempt?.id, miss.id)
        XCTAssertEqual(decoded.currentAttempt?.failure, .missingK)
        XCTAssertEqual(decoded.latestShot?.id, hit.id)
        XCTAssertNil(decoded.latestShot?.failure)
        XCTAssertEqual(decoded.attempts.count, 1)
        XCTAssertEqual(decoded.successCount, 0)
        XCTAssertEqual(decoded.successRate, "0.0%")
    }
    func testShotUsesOrderedRailsWithoutIncomingDirectionAndPreservesLegacyHistory() throws {
        let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 30)
        let q = prepared.question
        for rails in [q.railHintSegments, Array(q.railHintSegments.dropLast())] {
            for approaching in [true, false] {
                let prediction = kBallRailPrediction(railID: q.source.railID, priorRails: rails,
                    approaching: approaching, pocket: q.board.pocketIndex)
                let accepted = try KBallShot(question: q, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY)
                XCTAssertNil(accepted.failure)
                var wrong = prediction
                wrong.events.insert(.init(time: 1.01, kind: .ballCushion(ball: ShotInput.cueBallName), cushionIndex: 6), at: 1)
                // Pocket jaws retain their previous non-main-rail treatment.
                XCTAssertNil(KBallJudgement.failure(wrong, pocket: q.board.pocketIndex, question: q.source))
                wrong.events.insert(.init(time: 1.02, kind: .ballCushion(ball: ShotInput.cueBallName), cushionIndex: nil), at: 2)
                XCTAssertEqual(KBallJudgement.failure(wrong, pocket: q.board.pocketIndex, question: q.source), .railFacts)
                var noIncomingState = prediction; noIncomingState.recorder = TrajectoryRecorder()
                XCTAssertNil(KBallJudgement.failure(noIncomingState, pocket: q.board.pocketIndex, question: q.source))
            }
        }
        var record = KBallPracticeRecord(ownerKey: "test", is3D: false, configuration: .init(), prepared: prepared)
        record.accept(try shot(q, succeeds: true))
        XCTAssertTrue(record.canResumeCurrentTraining)
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(record)) as? [String: Any])
        var versionTwo = record; versionTwo.judgementVersion = 2
        XCTAssertTrue(versionTwo.isCompatible); XCTAssertFalse(versionTwo.canResumeCurrentTraining)
        XCTAssertEqual(versionTwo.successCount, 1)
        json.removeValue(forKey: "judgementVersion")
        var oldShot = try XCTUnwrap(json["latestShot"] as? [String: Any]); oldShot.removeValue(forKey: "observedRail")
        json["latestShot"] = oldShot
        let old = try JSONDecoder().decode(KBallPracticeRecord.self, from: JSONSerialization.data(withJSONObject: json))
        XCTAssertTrue(old.isCompatible)
        XCTAssertFalse(old.canResumeCurrentTraining)
        XCTAssertEqual(old.successCount, 1)
        XCTAssertNil(old.latestShot?.observedRail)
    }
    func testOptionalLastRailAndStrictPrefixForEveryKBallCategory() throws {
        for count in 1...3 {
            for timing in KBallTiming.allCases {
                var config = KBallConfiguration(); config.filter.rail = count; config.filter.timing = timing
                let q = try KBallQuestionPreparer.prepare(config, seed: 31).question
                let expected = q.railHintSegments, prefix = Array(expected.dropLast())
                XCTAssertEqual(expected.count, count)
                func failure(_ rails: [Int], post: Bool = false) -> KBallJudgement.Failure? {
                    var prediction = kBallRailPrediction(railID: q.source.railID, priorRails: rails,
                        approaching: false, pocket: q.board.pocketIndex)
                    if post { prediction.events.append(.init(time: 6, kind: .ballCushion(ball: ShotInput.cueBallName), cushionIndex: q.source.railID)) }
                    return KBallJudgement.failure(prediction, pocket: q.board.pocketIndex, question: q.source)
                }
                XCTAssertNil(failure(prefix)) // includes direct K with no rails for one-rail questions
                XCTAssertNil(failure(prefix, post: true))
                XCTAssertNil(failure(expected))
                XCTAssertEqual(failure(expected + [expected.last!]), .railOrder)
                XCTAssertEqual(failure(prefix + [(expected.last! + 1) % 6]), .railOrder)
                if count > 1 { XCTAssertEqual(failure(Array(prefix.dropLast())), .railOrder) }
                if prefix.count > 1, prefix != Array(prefix.reversed()) {
                    XCTAssertEqual(failure(Array(prefix.reversed())), .railOrder)
                }
                let reference = try KBallQuestionPreparer.solve(layout: q.layout, question: q.source,
                    input: .init(), surfaceY: BTTablePhysics.surfaceY, profile: AccuracyTipSelector.renderedProfile(), reference: true)
                XCTAssertNil(KBallJudgement.failure(reference, pocket: q.board.pocketIndex, question: q.source), q.contentID)
                // Strict replay proves the actual prefix before B, including the zero-bounce
                // one-cushion case. The order shown to the player always includes the last hint.
                XCTAssertEqual(q.source.railsBeforeK, timing == .before ? prefix : expected)
                XCTAssertNil(KBallJudgement.failure(reference, pocket: q.board.pocketIndex,
                    question: q.source, requiresReferenceTiming: true), q.contentID)
            }
        }
    }
    @MainActor func testReferenceGateSettingsCancelAndSharedViewKeepQuestion() throws {
        let suite = "KBallPracticeTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: "kBallTests.\(UUID())", limit: 15)
        limiter.isPremium = true
        let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 31)
        let repo = MemoryKBallRepository()
        let vm = KBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo); vm.start(.init(), prepared: prepared)
        let id = vm.record?.id, question = vm.record?.current?.id
        XCTAssertTrue(vm.shouldShowReference)
        vm.velocity = 2.5; vm.setSpin(0.1, -0.1)
        let input = vm.input
        vm.openSettings(); XCTAssertTrue(vm.cancelSettings())
        XCTAssertEqual(vm.record?.id, id); XCTAssertEqual(vm.input, input)
        XCTAssertTrue(vm.switchTrainingView(to: true))
        XCTAssertEqual(vm.record?.current?.id, question); XCTAssertEqual(vm.input, input)
        XCTAssertEqual(vm.record?.attempts.count, 0)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        vm.ownerChanged()
        XCTAssertNil(vm.record)
    }
    @MainActor func testNeutralBaselinePersistsAcrossInputViewAndResume() async throws {
        let suite = "KBallBaselineTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15)
        limiter.isPremium = true
        let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 31)
        let vm = KBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: MemoryKBallRepository()); vm.start(.init(), prepared: prepared)
        vm.velocity = 3; vm.setSpin(0.2, -0.2)
        vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        XCTAssertTrue(vm.shouldShowReference)
        for _ in 0..<200 where vm.referenceTrajectory == nil { try await Task.sleep(for: .milliseconds(50)) }
        let baseline = try XCTUnwrap(vm.referenceTrajectory)
        let neutral = try KBallQuestionPreparer.solve(layout: prepared.question.layout,
            question: prepared.question.source, input: .init(), surfaceY: vm.scene.surfaceY,
            profile: AccuracyTipSelector.renderedProfile())
        let expected = try SeparationTrajectory.extract(neutral)
        XCTAssertEqual(baseline.count, expected.count)
        for (actual, point) in zip(baseline, expected) {
            XCTAssertEqual(actual.time, point.time, accuracy: 0.00001)
            XCTAssertEqual(actual.position.x, point.position.x, accuracy: 0.00001)
            XCTAssertEqual(actual.position.z, point.position.z, accuracy: 0.00001)
        }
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
        vm.suspendTeachingActivity(); vm.resumeTeachingActivity()
        for _ in 0..<200 where vm.referenceTrajectory == nil { try await Task.sleep(for: .milliseconds(50)) }
        XCTAssertTrue(vm.shouldShowReference)
        XCTAssertEqual(vm.referenceTrajectory?.count, baseline.count)
        XCTAssertNotNil(vm.scene.rootNode.childNode(withName: "kBall.reference", recursively: true))
        XCTAssertEqual(vm.input.velocity, 3)
        XCTAssertEqual(vm.record?.attempts.count, 0)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
    }
    func testKLayoutAndPreferencesRemainIndependent() {
        XCTAssertEqual(TrainingProject.from(route: "kBallPractice3D"), .kBall)
        XCTAssertEqual(TablePreferencePage.kBallPractice2D.trainingProject, .kBall)
        XCTAssertTrue(FreeControlCatalog.ids(page: .kBallPractice2D, mode: .twoD).contains("shot.strike"))
        XCTAssertTrue(FreeControlCatalog.ids(page: .kBallPractice3D, mode: .threeD).contains("shot.strike"))
        XCTAssertFalse(FreeControlCatalog.ids(page: .kBallPractice2D, mode: .threeD).contains("shot.strike"))
    }
    @MainActor func testRepositoryRestorationOwnerIsolationAndAtomicRollback() throws {
        let suite = "KBallRepoTests.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let context = ModelContext(ModelContainerFactory.makeInMemoryContainer())
        var uploads = 0
        let repository = LocalKBallPracticeRepository(context: context, owner: owner, enqueue: { _, _ in uploads += 1 })
        let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 32)
        var record = KBallPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), prepared: prepared)
        try repository.save(record); XCTAssertEqual(uploads, 0)
        record.accept(try shot(prepared.question, succeeds: true)); try repository.save(record)
        var changed = record; changed.activeSeconds = 120
        var invalid = record.continuation(prepared: prepared); invalid.ownerKey = "other-owner"
        XCTAssertThrowsError(try repository.saveAtomically([changed, invalid]))
        XCTAssertEqual(try repository.resumable(is3D: true)?.activeSeconds, 0)
        let sessions = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 1); XCTAssertEqual(uploads, 1)
        XCTAssertEqual(HistoryViewModel.assembleKBallSessions(sessions: sessions).records.count, 1)
        let dto = TrainingSessionDTO(from: sessions[0])
        XCTAssertEqual(try JSONDecoder().decode(TrainingSessionDTO.self, from: JSONEncoder().encode(dto)).sourcePayloadSnapshot,
                       sessions[0].sourcePayloadSnapshot)
        sessions[0].sourcePayloadSnapshot = Data("broken".utf8)
        XCTAssertNil(try repository.resumable(is3D: false))
        XCTAssertEqual(try repository.recovery(is3D: false, compatible: { _ in true }).unreadableCount, 1)
        XCTAssertEqual(sessions[0].sourcePayloadSnapshot, Data("broken".utf8))
        XCTAssertEqual(HistoryViewModel.assembleKBallSessions(sessions: sessions).unreadableCount, 1)
    }
    @MainActor func testHistoricalRouteRetryReplayAndRestoration() throws {
        let suite="KBallHistory."+UUID().uuidString,defaults=try XCTUnwrap(UserDefaults(suiteName:suite))
        defer { defaults.removePersistentDomain(forName:suite) }
        let limiter=AngleUsageLimiter(defaults:defaults,namespace:suite);limiter.isPremium=true
        let prepared=try KBallQuestionPreparer.prepare(.init(),seed:31),q=prepared.question
        let prediction=try KBallQuestionPreparer.solve(layout:q.layout,question:q.source,input:.init(),
            surfaceY:BTTablePhysics.surfaceY,profile:AccuracyTipSelector.renderedProfile(),reference:true)
        let shot=try KBallShot(question:q,input:.init(),prediction:prediction,surfaceY:BTTablePhysics.surfaceY)
        let repo=MemoryKBallRepository()
        var record=KBallPracticeRecord(ownerKey:repo.ownerKey,is3D:false,configuration:.init(),prepared:prepared)
        record.accept(shot);record.showingResult=true;try repo.save(record)
        let vm=KBallPracticeViewModel(is3D:false,limiter:limiter,defaults:defaults)
        vm.attach(repository:repo);vm.setupScene();defer { vm.suspendTeachingActivity() }
        assertRecordedRouteColor(vm.scene,names:["kBall.actual"],historical:false)
        vm.retry()
        assertRecordedRouteColor(vm.scene,names:["kBall.actual"],historical:true)
        vm.replayLastShot()
        assertRecordedRouteColor(vm.scene,names:["kBall.actual"],historical:false)
        vm.stopPlayback()
        assertRecordedRouteColor(vm.scene,names:["kBall.actual"],historical:true)
        vm.suspendTeachingActivity()
        let restored=KBallPracticeViewModel(is3D:false,limiter:limiter,defaults:defaults)
        restored.attach(repository:repo);restored.setupScene();defer { restored.suspendTeachingActivity() }
        assertRecordedRouteColor(restored.scene,names:["kBall.actual"],historical:true)
        XCTAssertEqual(restored.record?.attempts.count,1)
    }

    private func shot(_ question: KBallQuestion, succeeds: Bool) throws -> KBallShot {
        var prediction = ShotPrediction()
        prediction.termination = .settled; prediction.recorder = TrajectoryRecorder()
        prediction.strikeDirection = .init(1, 0, 0)
        prediction.finalPositions = [ShotInput.cueBallName: .init(0,0,0)]
        prediction.events = [
            .init(time: 1, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName)),
            .init(time: 3, kind: .pocket(ball: ShotInput.targetBallName, pocketId: "pocket_\(question.board.pocketIndex)"))]
        if succeeds {
            prediction = kBallRailPrediction(railID: question.source.railID,
                priorRails: question.railHintSegments,
                approaching: false, pocket: question.board.pocketIndex)
        }
        return try .init(question: question, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY)
    }
}

@MainActor private final class MemoryKBallRepository: KBallPracticeRepository {
    var ownerKey = "test"
    var records: [UUID: KBallPracticeRecord] = [:]
    func save(_ record: KBallPracticeRecord) throws { records[record.id] = record }
    func saveAtomically(_ records: [KBallPracticeRecord]) throws { for record in records { try save(record) } }
    func resumable(is3D: Bool) throws -> KBallPracticeRecord? { records.values.first { $0.status == .active } }
}

@MainActor
extension KBallPracticeTests {
    func testClothStrokeSettlementAndRetry() async throws {
        let suite = "v83-KBall-clock-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let vm = KBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: MemoryKBallRepository())
        vm.start(.init(), prepared: try KBallQuestionPreparer.prepare(.init(), seed: 31)); vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        vm.setPlaysStroke(true)
        try await verifyClothStroke(vm, strike: { vm.strike() }, settled: { vm.phase == .result },
                                    undo: { vm.retry() })
        XCTAssertEqual(vm.phase, .aiming)
        XCTAssertEqual(vm.record?.attempts.count, 1)
    }

    func testV79OrdinaryCameraUsesAppliedBallClockAndRetry() async throws {
        let suite = "v79-KBall-clock-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let vm = KBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
        vm.attach(repository: MemoryKBallRepository())
        vm.start(.init(), prepared: try KBallQuestionPreparer.prepare(.init(), seed: 31)); vm.setupScene()
        defer { vm.suspendTeachingActivity() }
        vm.setPlaysStroke(true)
        let id = vm.record?.current?.id
        for velocity in [2.0, 0.5] {
            vm.velocity = velocity
            _ = try await verifyV79OrdinaryPlayback(vm, strike: { vm.strike() }, settled: { vm.phase == .result })
            XCTAssertEqual(vm.record?.current?.id, id)
            XCTAssertEqual(vm.record?.attempts.count, 1)
            vm.retry(); XCTAssertEqual(vm.phase, .aiming)
        }
        // Immediate submission and formal 2D retain the same scoring identity.
        vm.setPlaysStroke(false)
        XCTAssertTrue(vm.requestPlayerView(.firstPerson, animated: false))
        vm.cameraTransitionBusy = false; vm.strike()
        for _ in 0..<6000 where vm.phase == .preparing { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .result)
        XCTAssertEqual(vm.scene.cameraRig?.playerView, .thirdPerson)
        XCTAssertEqual(vm.scene.cameraRig?.ordinaryShotCameraRequestCount, 1)
        XCTAssertEqual(vm.record?.attempts.count, 1)
        vm.retry(); XCTAssertTrue(vm.switchTrainingView(to: false))
        vm.strike()
        for _ in 0..<6000 where vm.phase == .preparing { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .result); XCTAssertEqual(vm.cameraMode, .topDown2D)
        XCTAssertNil(vm.scene.cameraRig?.ordinaryShotCameraPlayback)
        XCTAssertEqual(vm.record?.attempts.count, 1)
    }
}
