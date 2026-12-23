import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class PositionPracticeRecoveryTests: XCTestCase {
    private func withStore(_ body: (ModelContext, CurrentOwnerContext, UserDefaults, AngleUsageLimiter) throws -> Void) throws {
        let suite = "position-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        try body(context, owner, defaults, limiter)
        withExtendedLifetime(container) {}
    }
    private func twoPrepared() throws -> TwoBallQuestionPreparer.Prepared {
        var configuration = SceneTrainingConfiguration()
        configuration.allowsVerticalSpin = true; configuration.allowsSideSpin = true
        return try TwoBallQuestionPreparer.prepare(configuration, seed: 20261025)
    }
    private func threePrepared() throws -> ThreeBallQuestionPreparer.Prepared {
        let bank = try ThreeBallBank.load()
        return .init(fingerprint: bank.fingerprint, question: try XCTUnwrap(bank.auditQuestions(limit: 1).first))
    }
    @discardableResult private func raw(_ context: ModelContext, kind: String, owner: String,
                                        id: UUID = UUID(), bytes: Data?) -> TrainingSession {
        let row = TrainingSession(kind: kind, ownerKey: owner); row.id = id
        row.sourceId = kind + "2D"; row.sourcePayloadSnapshot = bytes; context.insert(row)
        return row
    }

    private final class TwoRepository: TwoBallPracticeRepository {
        var ownerKey = "test", failing = true
        var saved: TwoBallPracticeRecord?, writes = 0
        func save(_ record: TwoBallPracticeRecord) throws { saved = record; writes += 1 }
        func saveAtomically(_ records: [TwoBallPracticeRecord]) throws { if let last = records.last { try save(last) } }
        func resumable(is3D: Bool) throws -> TwoBallPracticeRecord? {
            if failing { throw CocoaError(.fileReadCorruptFile) }; return saved
        }
    }
    private final class ThreeRepository: ThreeBallPracticeRepository {
        var ownerKey = "test", failing = true
        var saved: ThreeBallPracticeRecord?, writes = 0
        func save(_ record: ThreeBallPracticeRecord) throws { saved = record; writes += 1 }
        func saveAtomically(_ records: [ThreeBallPracticeRecord]) throws { if let last = records.last { try save(last) } }
        func resumable(is3D: Bool) throws -> ThreeBallPracticeRecord? {
            if failing { throw CocoaError(.fileReadCorruptFile) }; return saved
        }
    }
    private func withStoreAsync(_ body: (ModelContext, CurrentOwnerContext, UserDefaults, AngleUsageLimiter) async throws -> Void) async throws {
        let suite = "position-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        try await body(context, owner, defaults, limiter)
        withExtendedLifetime(container) {}
    }
    func testWholeStoreFailuresRequireRetryBeforeStartingEitherPractice() throws {
        let two = try twoPrepared(), three = try threePrepared()
        try withStore { _, _, defaults, limiter in
            let twoRepo = TwoRepository(), threeRepo = ThreeRepository()
            let twoVM = TwoBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
            let threeVM = ThreeBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
            twoVM.attach(repository: twoRepo); threeVM.attach(repository: threeRepo)
            XCTAssertEqual(twoVM.recoveryIssue, .readFailed); XCTAssertEqual(threeVM.recoveryIssue, .readFailed)
            XCTAssertNil(twoVM.message); XCTAssertNil(threeVM.message)
            twoVM.start(.init(), prepared: two); threeVM.start(.init(), prepared: three)
            XCTAssertEqual(twoRepo.writes, 0); XCTAssertEqual(threeRepo.writes, 0)
            twoRepo.failing = false; threeRepo.failing = false
            twoVM.retryRecovery(); threeVM.retryRecovery()
            XCTAssertNil(twoVM.recoveryIssue); XCTAssertNil(threeVM.recoveryIssue)
            XCTAssertEqual(twoVM.phase, .settings); XCTAssertEqual(threeVM.phase, .settings)
            XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }

    func testTwoBallNextIncompatibilityPreservesOriginalResult() async throws {
        let suite = "two-next-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let repo = TwoRepository(); repo.failing = false
        let prepared = try twoPrepared()
        var record = TwoBallPracticeRecord(ownerKey: repo.ownerKey, is3D: false, configuration: .init(), mode: .free, prepared: prepared)
        record.accept(try prepared.question.demonstrationShot(surfaceY: BTTablePhysics.surfaceY))
        record.showingResult = true; repo.saved = record
        let vm = TwoBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults,
            prepareQuestion: { _, _ in throw SeparationQuestionGenerator.Failure.incompatible })
        defer { vm.suspendTeachingActivity() }
        vm.attach(repository: repo); vm.setupScene()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let before = try encoder.encode(XCTUnwrap(repo.saved)), writes = repo.writes
        XCTAssertEqual(vm.phase, .result); vm.next()
        for _ in 0..<500 where vm.phase != .settings { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue); XCTAssertNil(vm.message)
        XCTAssertEqual(try encoder.encode(XCTUnwrap(repo.saved)), before); XCTAssertEqual(repo.writes, writes)
        XCTAssertEqual(vm.record?.status, .active); XCTAssertEqual(vm.record?.attempts.count, record.attempts.count)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        XCTAssertTrue(vm.cancelSettings()); XCTAssertEqual(vm.phase, .result)
    }

    func testThreeBallNextIncompatibilityPreservesFirstAnswer() async throws {
        let suite = "three-next-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let repo = ThreeRepository(); repo.failing = false
        let prepared = try threePrepared()
        var question = prepared.question; question.plannedPocket = 5
        var prediction = try ThreeBallQuestionPreparer.solve(question: question, input: .init(),
            surfaceY: BTTablePhysics.surfaceY, profile: AccuracyTipSelector.renderedProfile())
        // A valid recorded miss leaves stage zero in result, ready for the next question.
        prediction.pocketedBalls.append(ShotInput.cueBallName); prediction.cuePocketed = true
        var record = ThreeBallPracticeRecord(ownerKey: repo.ownerKey, is3D: false, configuration: .init(),
            prepared: .init(fingerprint: prepared.fingerprint, question: question))
        record.accept(try ThreeBallShot(question: question, input: .init(), prediction: prediction, surfaceY: BTTablePhysics.surfaceY))
        record.showingResult = true; repo.saved = record
        let vm = ThreeBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults,
            prepareQuestion: { _, _ in throw SeparationQuestionGenerator.Failure.incompatible })
        defer { vm.suspendTeachingActivity() }
        vm.attach(repository: repo); vm.setupScene()
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let before = try encoder.encode(XCTUnwrap(repo.saved)), writes = repo.writes
        XCTAssertEqual(vm.phase, .result); vm.next()
        for _ in 0..<500 where vm.phase != .settings { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue); XCTAssertNil(vm.message)
        XCTAssertEqual(try encoder.encode(XCTUnwrap(repo.saved)), before); XCTAssertEqual(repo.writes, writes)
        XCTAssertEqual(vm.record?.status, .active); XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(vm.record?.attempts.first?.score, record.attempts.first?.score)
        XCTAssertEqual(vm.record?.current?.plannedPocket, 5); XCTAssertEqual(vm.record?.current?.stage, 0)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        XCTAssertTrue(vm.cancelSettings()); XCTAssertEqual(vm.phase, .result)
    }

    func testTwoBallMixedHistoryRestoresBothModesWithoutTouchingRejectedBytes() throws {
        let prepared = try twoPrepared()
        for mode in [TwoBallMode.free, .trajectory] {
            try withStore { context, owner, defaults, limiter in
                let repo = LocalTwoBallPracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("No submissions") })
                let good = TwoBallPracticeRecord(ownerKey: owner.ownerKey, is3D: false,
                    configuration: .init(), mode: mode, prepared: prepared)
                try repo.save(good)
                var old = good; old.version += 1
                // A separate identity keeps the valid record independently restorable.
                var future = TwoBallPracticeRecord(ownerKey: owner.ownerKey, is3D: false,
                    configuration: .init(), mode: mode, prepared: prepared)
                future.version = old.version
                let bytes = try future.encodedPayload()
                let rejected = raw(context, kind: TrainingSessionKind.twoBallPractice, owner: owner.ownerKey, id: future.id, bytes: bytes)
                let bad = raw(context, kind: TrainingSessionKind.twoBallPractice, owner: owner.ownerKey, bytes: Data("broken".utf8))
                try context.saveTrainingChanges()
                for is3D in [false, true] {
                    let result = try repo.recovery(is3D: is3D, compatible: { $0.canResumeCurrentTraining })
                    XCTAssertEqual(result.candidate?.id, good.id); XCTAssertEqual(result.rejectedCandidate?.id, future.id)
                    XCTAssertEqual(result.unreadableCount, 1); XCTAssertEqual(result.incompatibleCount, 1)
                    let vm = TwoBallPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    vm.attach(repository: repo)
                    XCTAssertEqual(vm.record?.id, good.id); XCTAssertEqual(vm.mode, mode)
                    XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue); XCTAssertNil(vm.message)
                }
                XCTAssertEqual(rejected.sourcePayloadSnapshot, bytes)
                XCTAssertEqual(bad.sourcePayloadSnapshot, Data("broken".utf8))
                XCTAssertFalse(context.hasChanges); XCTAssertEqual(limiter.questionsUsedToday, 0)
            }
        }
    }

    func testThreeBallMixedHistoryRestoresCurrentStageAndIgnoresUnrelatedBadRows() throws {
        let prepared = try threePrepared()
        try withStore { context, owner, defaults, limiter in
            let repo = LocalThreeBallPracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("No submissions") })
            var good = ThreeBallPracticeRecord(ownerKey: owner.ownerKey, is3D: true, configuration: .init(), prepared: prepared)
            good.questions[0].plannedPocket = 4
            try repo.save(good)
            raw(context, kind: TrainingSessionKind.threeBallPractice, owner: owner.ownerKey, bytes: nil)
            raw(context, kind: TrainingSessionKind.threeBallPractice, owner: "account:foreign", bytes: nil)
            try context.saveTrainingChanges()
            let rows = try context.fetch(FetchDescriptor<TrainingSession>())
            let before = rows.map(\.sourcePayloadSnapshot)
            for is3D in [false, true] {
                let result = try repo.recovery(is3D: is3D, compatible: { $0.bankFingerprint == prepared.fingerprint })
                XCTAssertEqual(result.candidate?.id, good.id); XCTAssertEqual(result.unreadableCount, 1)
                let vm = ThreeBallPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                vm.attach(repository: repo)
                XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue); XCTAssertNil(vm.message)
                XCTAssertEqual(vm.record?.current?.plannedPocket, 4); XCTAssertEqual(vm.record?.current?.stage, 0)
            }
            XCTAssertEqual(rows.map(\.sourcePayloadSnapshot), before)
            XCTAssertFalse(context.hasChanges); XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }

    func testTwoBallPolicyMismatchIsReadOnlyUntilExplicitRestart() async throws {
        let prepared = try twoPrepared()
        try await withStoreAsync { context, owner, defaults, limiter in
            let repo = LocalTwoBallPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            var old = TwoBallPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(), mode: .free, prepared: prepared)
            old.trainingBankPolicyVersion = nil
            try repo.save(old)
            let row = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first), bytes = row.sourcePayloadSnapshot
            let vm = TwoBallPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
            vm.attach(repository: repo)
            XCTAssertEqual(vm.recoveryIssue, .cannotContinue); XCTAssertEqual(vm.phase, .settings)
            XCTAssertEqual(vm.record?.id, old.id); XCTAssertFalse(vm.cancelSettings()); XCTAssertNil(vm.message)
            vm.suspendTeachingActivity()
            XCTAssertEqual(row.sourcePayloadSnapshot, bytes); XCTAssertFalse(context.hasChanges); XCTAssertNil(vm.message)
            vm.start(.init(), prepared: prepared)
                    for _ in 0..<200 where vm.phase != .aiming { try await Task.sleep(for: .milliseconds(10)) }
            XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue); XCTAssertNotEqual(vm.record?.id, old.id)
            let ended = try TwoBallPracticeRecord.decodePayload(XCTUnwrap(row.sourcePayloadSnapshot))
            XCTAssertEqual(ended.status, .ended); XCTAssertEqual(ended.attempts.count, old.attempts.count)
            XCTAssertEqual(ended.trainingBankPolicyVersion, old.trainingBankPolicyVersion)
            XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }

    func testThreeBallBankMismatchCannotEndPracticeOnEntryOrReturn() throws {
        let prepared = try threePrepared()
        try withStore { context, owner, defaults, limiter in
            let repo = LocalThreeBallPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            let old = ThreeBallPracticeRecord(ownerKey: owner.ownerKey, is3D: false, configuration: .init(),
                prepared: .init(fingerprint: "previous-bank", question: prepared.question))
            try repo.save(old)
            let row = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first), bytes = row.sourcePayloadSnapshot
            for is3D in [false, true] {
                let vm = ThreeBallPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                vm.attach(repository: repo)
                XCTAssertEqual(vm.record?.id, old.id); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
                XCTAssertEqual(vm.phase, .settings); XCTAssertFalse(vm.cancelSettings()); XCTAssertNil(vm.message)
                vm.suspendTeachingActivity()
                XCTAssertEqual(row.sourcePayloadSnapshot, bytes); XCTAssertFalse(context.hasChanges); XCTAssertNil(vm.message)
            }
            XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }
}
