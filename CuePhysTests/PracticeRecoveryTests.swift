import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class PracticeRecoveryTests: XCTestCase {
    private func accuracy(owner: String, fingerprint: String = "accepted") throws -> AccuracyPracticeRecord {
        let boards = try TrainingBankStore.load().draw(.init(), seed: 77, count: TrainingProject.ordinaryRoundCount).boards
        return try .init(ownerKey: owner, is3D: false, configuration: .init(), bankFingerprint: fingerprint,
            questions: boards.map { AccuracyPracticeQuestion(board: $0, selectedTip: .center) })
    }
    private func separation(owner: String, fingerprint: String = "accepted") throws -> SeparationPracticeRecord {
        let board = try XCTUnwrap(TrainingBankStore.load().draw(.init(), seed: 77).boards.first)
        let q = SeparationQuestion(id: UUID(), board: board, minimumCenterSpeed: 1, answer: .init(),
            answerDirection: .init(AccuracyTipSelector.referenceDirection(board)), target: [], audit: .init())
        return .init(ownerKey: owner, is3D: false, configuration: .init(),
            prepared: .init(fingerprint: fingerprint, question: q))
    }
    @discardableResult private func insert(_ context: ModelContext, kind: String, owner: String,
                                          id: UUID = UUID(), payload: Data?) -> TrainingSession {
        let row = TrainingSession(kind: kind, ownerKey: owner); row.id = id
        row.sourceId = kind == TrainingSessionKind.simulatedAccuracy ? "accuracy2D" : "separationPractice2D"
        row.sourcePayloadSnapshot = payload; context.insert(row)
        return row
    }
    private func withStore(_ body: (ModelContext, CurrentOwnerContext) throws -> Void) throws {
        let suite = "recovery-tests-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        try body(context, owner)
        withExtendedLifetime(container) {}
    }

    func testAccuracyMixedHistoryResumesValidCandidateAndPreservesEverySourceByte() throws {
        try withStore { context, owner in
            let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("Read must not upload") })
            let valid = try accuracy(owner: owner.ownerKey)
            try repo.save(valid)
            let kind = TrainingSessionKind.simulatedAccuracy
            insert(context, kind: kind, owner: owner.ownerKey, payload: nil)
            insert(context, kind: kind, owner: owner.ownerKey, payload: Data("malformed".utf8))
            let mismatch = try accuracy(owner: owner.ownerKey)
            insert(context, kind: kind, owner: owner.ownerKey, payload: try JSONEncoder().encode(mismatch))
            var future = try accuracy(owner: owner.ownerKey); future.version += 1
            insert(context, kind: kind, owner: owner.ownerKey, id: future.id, payload: try JSONEncoder().encode(future))
            insert(context, kind: kind, owner: "account:foreign", payload: nil)
            try context.saveTrainingChanges()
            let rows = try context.fetch(FetchDescriptor<TrainingSession>())
            let before = rows.map { ($0.id, $0.sourcePayloadSnapshot, $0.totalDurationMinutes, $0.ownerKey) }
            for mode in [false, true] {
                let result = try repo.recovery(is3D: mode, compatible: { $0.bankFingerprint == "accepted" })
                XCTAssertEqual(result.candidate?.id, valid.id)
                XCTAssertEqual(result.rejectedCandidate?.id, future.id)
                XCTAssertEqual(result.unreadableCount, 3); XCTAssertEqual(result.incompatibleCount, 1)
            }
            XCTAssertFalse(context.hasChanges)
            XCTAssertEqual(rows.count, before.count)
            for (row, old) in zip(rows, before) {
                XCTAssertEqual(row.id, old.0); XCTAssertEqual(row.sourcePayloadSnapshot, old.1)
                XCTAssertEqual(row.totalDurationMinutes, old.2); XCTAssertEqual(row.ownerKey, old.3)
            }
        }
    }

    func testAccuracyRejectedActiveRecordIsNotConfusedWithEmptyHistory() throws {
        try withStore { context, owner in
            let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            let empty = try repo.recovery(is3D: false)
            XCTAssertNil(empty.candidate); XCTAssertNil(empty.rejectedCandidate)
            let old = try accuracy(owner: owner.ownerKey, fingerprint: "old")
            try repo.save(old)
            let result = try repo.recovery(is3D: false, compatible: { $0.bankFingerprint == "new" })
            XCTAssertNil(result.candidate); XCTAssertEqual(result.rejectedCandidate?.id, old.id)
            XCTAssertEqual(result.incompatibleCount, 1); XCTAssertEqual(result.unreadableCount, 0)
        }
    }

    func testSeparationSkipsCorruptionButRetainsReadableIncompatibleRecord() throws {
        try withStore { context, owner in
            let repo = LocalSeparationPracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("Read must not upload") })
            let valid = try separation(owner: owner.ownerKey); try repo.save(valid)
            let kind = TrainingSessionKind.separationPractice
            var old = try separation(owner: owner.ownerKey); old.physicsVersion = "old-physics"
            let oldBytes = try old.encodedPayload()
            let oldRow = insert(context, kind: kind, owner: owner.ownerKey, id: old.id, payload: oldBytes)
            let missing = insert(context, kind: kind, owner: owner.ownerKey, payload: nil)
            let broken = insert(context, kind: kind, owner: owner.ownerKey, payload: Data("bad".utf8))
            try context.saveTrainingChanges()
            for mode in [false, true] {
                let result = try repo.recovery(is3D: mode, compatible: { _ in true })
                XCTAssertEqual(result.candidate?.id, valid.id); XCTAssertEqual(result.rejectedCandidate?.id, old.id)
                XCTAssertEqual(result.unreadableCount, 2); XCTAssertEqual(result.incompatibleCount, 1)
            }
            XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes)
            XCTAssertNil(missing.sourcePayloadSnapshot); XCTAssertEqual(broken.sourcePayloadSnapshot, Data("bad".utf8))
            XCTAssertFalse(context.hasChanges)
            owner.useAccount(userID: "different")
            let foreign = try repo.recovery(is3D: false, compatible: { _ in true })
            XCTAssertNil(foreign.candidate); XCTAssertNil(foreign.rejectedCandidate); XCTAssertEqual(foreign.unreadableCount, 0)
        }
    }

    func testDefaultRecoveryPropagatesRepositoryFailure() throws {
        enum Failure: Error { case unavailable }
        final class FailingRepository: SeparationPracticeRepository {
            var ownerKey = "test"
            func save(_ record: SeparationPracticeRecord) throws {}
            func saveAtomically(_ records: [SeparationPracticeRecord]) throws {}
            func resumable(is3D: Bool) throws -> SeparationPracticeRecord? { throw Failure.unavailable }
        }
        XCTAssertThrowsError(try FailingRepository().recovery(is3D: false, compatible: { _ in true })) {
            XCTAssertTrue($0 is Failure)
        }
    }
    func testAccuracyEntryRestoresValidPracticeWithoutAnnouncingOtherBadRows() throws {
        try withStore { context, owner in
            let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            let valid = try accuracy(owner: owner.ownerKey, fingerprint: TrainingBankStore.load().sourceFingerprint)
            try repo.save(valid)
            insert(context, kind: TrainingSessionKind.simulatedAccuracy, owner: owner.ownerKey, payload: nil)
            try context.saveTrainingChanges()
            let suite = "accuracy-entry-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
            let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
            for mode in [false, true] {
                let vm = AccuracyPracticeViewModel(is3D: mode, limiter: limiter)
                vm.attach(repository: repo)
                XCTAssertEqual(vm.record?.id, valid.id); XCTAssertEqual(vm.phase, .aiming)
                XCTAssertNil(vm.recoveryIssue); XCTAssertNil(vm.message)
                XCTAssertEqual(limiter.questionsUsedToday, 0)
            }
            XCTAssertFalse(context.hasChanges)
        }
    }

    func testAccuracyUnsupportedEntryPreservesBytesUntilExplicitNewPractice() throws {
        try withStore { context, owner in
            let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            var old = try accuracy(owner: owner.ownerKey); old.version += 1
            let bytes = try JSONEncoder().encode(old)
            let oldRow = insert(context, kind: TrainingSessionKind.simulatedAccuracy, owner: owner.ownerKey,
                id: old.id, payload: bytes)
            try context.saveTrainingChanges()
            let suite = "accuracy-restart-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
            let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
            let vm = AccuracyPracticeViewModel(is3D: false, limiter: limiter)
            vm.attach(repository: repo)
            XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
            XCTAssertNil(vm.message); XCTAssertFalse(vm.cancelSettings())
            XCTAssertEqual(oldRow.sourcePayloadSnapshot, bytes); XCTAssertFalse(context.hasChanges)
            let fresh = try accuracy(owner: owner.ownerKey, fingerprint: TrainingBankStore.load().sourceFingerprint)
            vm.start(.init(), prepared: .init(fingerprint: fresh.bankFingerprint, questions: fresh.questions))
            XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue)
            XCTAssertNotEqual(vm.record?.id, old.id); XCTAssertEqual(oldRow.sourcePayloadSnapshot, bytes)
            XCTAssertEqual(limiter.questionsUsedToday, 0)
            XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).count, 2)
        }
    }

    func testSeparationEntryReadFailureIsRetryableAndDoesNotAllowNewPractice() throws {
        enum Failure: Error { case unavailable }
        final class Repository: SeparationPracticeRepository {
            var ownerKey = "test"
            var failing = true
            var saves = 0
            func save(_ record: SeparationPracticeRecord) throws { saves += 1 }
            func saveAtomically(_ records: [SeparationPracticeRecord]) throws { saves += 1 }
            func resumable(is3D: Bool) throws -> SeparationPracticeRecord? {
                if failing { throw Failure.unavailable }; return nil
            }
        }
        let suite = "separation-read-retry-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        let vm = SeparationPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        let repo = Repository(); vm.attach(repository: repo)
        XCTAssertEqual(vm.recoveryIssue, .readFailed); XCTAssertEqual(vm.phase, .settings); XCTAssertNil(vm.message)
        let fresh = try separation(owner: repo.ownerKey)
        vm.start(.init(), prepared: .init(fingerprint: fresh.bankFingerprint, question: try XCTUnwrap(fresh.current)))
        XCTAssertEqual(repo.saves, 0); XCTAssertNil(vm.record)
        repo.failing = false; vm.retryRecovery()
        XCTAssertNil(vm.recoveryIssue); XCTAssertEqual(vm.phase, .settings)
        XCTAssertEqual(repo.saves, 0); XCTAssertEqual(limiter.questionsUsedToday, 0)
    }

    func testAccuracyNextAfterBankChangeDoesNotEndOrRecalculateSavedPractice() throws {
        try withStore { context, owner in
            let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            var old = try accuracy(owner: owner.ownerKey, fingerprint: "previous-bank")
            let attempt = try old.freezeAttempt()
            var prediction = ShotPrediction(); prediction.termination = .settled
            let pocket = try XCTUnwrap(old.current).board.pocketIndex
            prediction.events = [
                .init(time: 1, kind: .ballBall(ballA: ShotInput.cueBallName, ballB: ShotInput.targetBallName)),
                .init(time: 2, kind: .pocket(ball: ShotInput.targetBallName, pocketId: "pocket_\(pocket)"))]
            XCTAssertTrue(old.accept(.init(prediction: prediction, pocketIndex: pocket), attemptID: attempt.id))
            try repo.save(old)
            let row = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first)
            let bytes = row.sourcePayloadSnapshot
            let suite = "accuracy-next-update-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
            let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
            let vm = AccuracyPracticeViewModel(is3D: false, limiter: limiter); vm.attach(repository: repo)
            XCTAssertEqual(vm.phase, .result); XCTAssertEqual(vm.record?.successCount, 1)
            vm.next()
            XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
            XCTAssertEqual(vm.record?.status, .active); XCTAssertEqual(vm.record?.successCount, 1)
            XCTAssertEqual(row.sourcePayloadSnapshot, bytes); XCTAssertFalse(context.hasChanges)
            XCTAssertTrue(vm.cancelSettings()); XCTAssertEqual(vm.phase, .result)
            XCTAssertEqual(vm.record?.currentAttempt?.id, attempt.id)
        }
    }

    func testIncompleteCurrentQuestionDoesNotBecomeAnEmptyPlayableTable() throws {
        try withStore { context, owner in
            let accuracyRepo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            let separationRepo = LocalSeparationPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            let fingerprint = try TrainingBankStore.load().sourceFingerprint
            var accuracyRecord = try accuracy(owner: owner.ownerKey, fingerprint: fingerprint)
            accuracyRecord.questions[0].exactTip = nil
            var separationRecord = try separation(owner: owner.ownerKey, fingerprint: fingerprint)
            separationRecord.cursor = separationRecord.questions.count
            let aBytes = try JSONEncoder().encode(accuracyRecord), sBytes = try separationRecord.encodedPayload()
            let aRow = insert(context, kind: TrainingSessionKind.simulatedAccuracy, owner: owner.ownerKey,
                id: accuracyRecord.id, payload: aBytes)
            let sRow = insert(context, kind: TrainingSessionKind.separationPractice, owner: owner.ownerKey,
                id: separationRecord.id, payload: sBytes)
            try context.saveTrainingChanges()
            let suite = "incomplete-practice-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
            let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
            let aVM = AccuracyPracticeViewModel(is3D: false, limiter: limiter)
            let sVM = SeparationPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
            aVM.attach(repository: accuracyRepo); sVM.attach(repository: separationRepo)
            XCTAssertEqual(aVM.recoveryIssue, .cannotContinue); XCTAssertEqual(aVM.phase, .settings)
            XCTAssertEqual(sVM.recoveryIssue, .cannotContinue); XCTAssertEqual(sVM.phase, .settings)
            XCTAssertNil(aVM.message); XCTAssertNil(sVM.message)
            XCTAssertFalse(aVM.cancelSettings()); XCTAssertFalse(sVM.cancelSettings())
            aVM.suspendTeachingActivity(); sVM.suspendTeachingActivity()
            XCTAssertNil(aVM.message); XCTAssertNil(sVM.message)
            XCTAssertEqual(aRow.sourcePayloadSnapshot, aBytes); XCTAssertEqual(sRow.sourcePayloadSnapshot, sBytes)
            XCTAssertFalse(context.hasChanges); XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }

    func testSeparationUnsupportedPhysicsRemainsReadOnlyWhenStartingNewPractice() throws {
        try withStore { context, owner in
            let repo = LocalSeparationPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            var old = try separation(owner: owner.ownerKey); old.physicsVersion = "previous-physics"
            let bytes = try old.encodedPayload()
            let row = insert(context, kind: TrainingSessionKind.separationPractice, owner: owner.ownerKey,
                id: old.id, payload: bytes)
            try context.saveTrainingChanges()
            let suite = "separation-restart-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
            let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
            let vm = SeparationPracticeViewModel(is3D: true, limiter: limiter, defaults: defaults)
            vm.attach(repository: repo)
            XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
            XCTAssertNil(vm.message); XCTAssertFalse(vm.cancelSettings()); XCTAssertFalse(context.hasChanges)
            let fresh = try separation(owner: owner.ownerKey)
            vm.start(.init(), prepared: .init(fingerprint: fresh.bankFingerprint, question: try XCTUnwrap(fresh.current)))
            XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue)
            XCTAssertEqual(row.sourcePayloadSnapshot, bytes); XCTAssertNotEqual(vm.record?.id, old.id)
            XCTAssertEqual(limiter.questionsUsedToday, 0)
            XCTAssertEqual(try context.fetch(FetchDescriptor<TrainingSession>()).count, 2)
        }
    }

}
