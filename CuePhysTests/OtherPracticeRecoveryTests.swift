import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class OtherPracticeRecoveryTests: XCTestCase {
    private func withStore(_ body: (ModelContext, CurrentOwnerContext, UserDefaults, AngleUsageLimiter) throws -> Void) throws {
        let suite = "other-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults), container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        try body(context, owner, defaults, limiter); withExtendedLifetime(container) {}
    }
    private func withStoreAsync(_ body: (ModelContext, CurrentOwnerContext, UserDefaults, AngleUsageLimiter) async throws -> Void) async throws {
        let suite = "other-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults), container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = true
        try await body(context, owner, defaults, limiter); withExtendedLifetime(container) {}
    }
    func testKBallMixedHistoryAndRejectedRestorationPreserveBytesInBothViews() async throws {
        let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 31)
        for is3D in [false, true] {
            for future in [false, true] {
                try await withStoreAsync { context, owner, defaults, limiter in
                    let repo = LocalKBallPracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("No submitted attempts") })
                    let valid = KBallPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
                    try repo.save(valid)
                    var old = KBallPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
                    if future { old.version += 1 } else { old.judgementVersion = nil }
                    let oldBytes = try old.encodedPayload()
                    let oldRow = TrainingSession(kind: TrainingSessionKind.kBallPractice, ownerKey: owner.ownerKey)
                    oldRow.id = old.id; oldRow.sourceId = "kBallPractice2D"; oldRow.sourcePayloadSnapshot = oldBytes
                    context.insert(oldRow)
                    let bad = TrainingSession(kind: TrainingSessionKind.kBallPractice, ownerKey: owner.ownerKey)
                    bad.sourceId = "kBallPractice2D"; bad.sourcePayloadSnapshot = Data("corrupt old record".utf8); context.insert(bad)
                    try context.saveTrainingChanges()
                    let recovery = try repo.recovery(is3D: is3D, compatible: { $0.canResumeCurrentTraining })
                    XCTAssertEqual(recovery.candidate?.id, valid.id); XCTAssertEqual(recovery.rejectedCandidate?.id, old.id)
                    XCTAssertEqual(recovery.unreadableCount, 1); XCTAssertEqual(recovery.incompatibleCount, 1)
                    let goodVM = KBallPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    goodVM.attach(repository: repo)
                    XCTAssertEqual(goodVM.phase, .aiming); XCTAssertEqual(goodVM.record?.id, valid.id)
                    XCTAssertNil(goodVM.message); XCTAssertNil(goodVM.recoveryIssue); XCTAssertFalse(context.hasChanges)
                    // Remove only the valid fixture, to exercise the rejected-only branch independently.
                    let goodRow = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == valid.id })
                    context.deleteTrainingModel(goodRow); try context.saveTrainingChanges()
                    let vm = KBallPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    vm.attach(repository: repo)
                    XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
                    XCTAssertEqual(vm.record?.id, old.id); XCTAssertFalse(vm.cancelSettings())
                    vm.suspendTeachingActivity()
                    XCTAssertNil(vm.message); XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes); XCTAssertFalse(context.hasChanges)
                    vm.start(.init(), prepared: prepared)
                    for _ in 0..<200 where vm.phase != .aiming { try await Task.sleep(for: .milliseconds(10)) }
                    XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue); XCTAssertNotEqual(vm.record?.id, old.id)
                    if future { XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes) }
                    else {
                        let ended = try KBallPracticeRecord.decodePayload(XCTUnwrap(oldRow.sourcePayloadSnapshot))
                        XCTAssertEqual(ended.status, .ended); XCTAssertEqual(ended.attempts.count, old.attempts.count)
                        XCTAssertEqual(ended.judgementVersion, old.judgementVersion)
                    }
                    XCTAssertEqual(bad.sourcePayloadSnapshot, Data("corrupt old record".utf8))
                    XCTAssertEqual(limiter.questionsUsedToday, 0)
                }
            }
        }
    }
    private final class KBallRepository: KBallPracticeRepository {
        var ownerKey = "test", failing = true
        var saved: KBallPracticeRecord?, writes = 0
        var failSubmitted = false
        func save(_ record: KBallPracticeRecord) throws {
            if failSubmitted && !record.attempts.isEmpty { throw CocoaError(.fileWriteOutOfSpace) }
            saved = record; writes += 1
        }
        func saveAtomically(_ records: [KBallPracticeRecord]) throws { if let last = records.last { try save(last) } }
        func resumable(is3D: Bool) throws -> KBallPracticeRecord? {
            if failing { throw CocoaError(.fileReadCorruptFile) }; return saved
        }
    }
    func testKBallReadFailureRequiresSuccessfulRetryBeforeStart() throws {
        let prepared = try KBallQuestionPreparer.prepare(.init(), seed: 31)
        try withStore { _, _, defaults, limiter in
            let repo = KBallRepository(), vm = KBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
            vm.attach(repository: repo)
            XCTAssertEqual(vm.recoveryIssue, .readFailed); XCTAssertNil(vm.message)
            vm.start(.init(), prepared: prepared); XCTAssertNil(vm.record); XCTAssertEqual(repo.writes, 0)
            repo.failing = false; vm.retryRecovery()
            XCTAssertNil(vm.recoveryIssue); XCTAssertEqual(vm.phase, .settings)
            XCTAssertEqual(repo.writes, 0); XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }
    func testKickMixedHistoryAndRejectedRestorationPreserveBytesInBothViews() async throws {
        let prepared = try KickQuestionPreparer.prepare(.init(), seed: 31)
        for is3D in [false, true] {
            for future in [false, true] {
                try await withStoreAsync { context, owner, defaults, limiter in
                    let repo = LocalKickPracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("No submitted attempts") })
                    let valid = KickPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
                    try repo.save(valid)
                    var old = KickPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
                    if future { old.version += 1 } else { old.judgementVersion = nil }
                    let oldBytes = try old.encodedPayload()
                    let oldRow = TrainingSession(kind: TrainingSessionKind.kickPractice, ownerKey: owner.ownerKey)
                    oldRow.id = old.id; oldRow.sourceId = "kickPractice2D"; oldRow.sourcePayloadSnapshot = oldBytes
                    context.insert(oldRow)
                    let bad = TrainingSession(kind: TrainingSessionKind.kickPractice, ownerKey: owner.ownerKey)
                    bad.sourceId = "kickPractice2D"; bad.sourcePayloadSnapshot = Data("corrupt old record".utf8); context.insert(bad)
                    try context.saveTrainingChanges()
                    let recovery = try repo.recovery(is3D: is3D, compatible: { $0.canResumeCurrentTraining })
                    XCTAssertEqual(recovery.candidate?.id, valid.id); XCTAssertEqual(recovery.rejectedCandidate?.id, old.id)
                    XCTAssertEqual(recovery.unreadableCount, 1); XCTAssertEqual(recovery.incompatibleCount, 1)
                    let goodVM = KickPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    goodVM.attach(repository: repo)
                    XCTAssertEqual(goodVM.phase, .aiming); XCTAssertEqual(goodVM.record?.id, valid.id)
                    XCTAssertNil(goodVM.message); XCTAssertNil(goodVM.recoveryIssue); XCTAssertFalse(context.hasChanges)
                    // Remove only the valid fixture, to exercise the rejected-only branch independently.
                    let goodRow = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == valid.id })
                    context.deleteTrainingModel(goodRow); try context.saveTrainingChanges()
                    let vm = KickPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    vm.attach(repository: repo)
                    XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
                    XCTAssertEqual(vm.record?.id, old.id); XCTAssertFalse(vm.cancelSettings())
                    vm.suspendTeachingActivity()
                    XCTAssertNil(vm.message); XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes); XCTAssertFalse(context.hasChanges)
                    vm.start(.init(), prepared: prepared)
                    for _ in 0..<200 where vm.phase != .aiming { try await Task.sleep(for: .milliseconds(10)) }
                    XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue); XCTAssertNotEqual(vm.record?.id, old.id)
                    if future { XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes) }
                    else {
                        let ended = try KickPracticeRecord.decodePayload(XCTUnwrap(oldRow.sourcePayloadSnapshot))
                        XCTAssertEqual(ended.status, .ended); XCTAssertEqual(ended.attempts.count, old.attempts.count)
                        XCTAssertEqual(ended.judgementVersion, old.judgementVersion)
                    }
                    XCTAssertEqual(bad.sourcePayloadSnapshot, Data("corrupt old record".utf8))
                    XCTAssertEqual(limiter.questionsUsedToday, 0)
                }
            }
        }
    }
    private final class KickRepository: KickPracticeRepository {
        var ownerKey = "test", failing = true
        var saved: KickPracticeRecord?, writes = 0
        var failSubmitted = false
        func save(_ record: KickPracticeRecord) throws {
            if failSubmitted && !record.attempts.isEmpty { throw CocoaError(.fileWriteOutOfSpace) }
            saved = record; writes += 1
        }
        func saveAtomically(_ records: [KickPracticeRecord]) throws { if let last = records.last { try save(last) } }
        func resumable(is3D: Bool) throws -> KickPracticeRecord? {
            if failing { throw CocoaError(.fileReadCorruptFile) }; return saved
        }
    }
    func testKickReadFailureRequiresSuccessfulRetryBeforeStart() throws {
        let prepared = try KickQuestionPreparer.prepare(.init(), seed: 31)
        try withStore { _, _, defaults, limiter in
            let repo = KickRepository(), vm = KickPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
            vm.attach(repository: repo)
            XCTAssertEqual(vm.recoveryIssue, .readFailed); XCTAssertNil(vm.message)
            vm.start(.init(), prepared: prepared); XCTAssertNil(vm.record); XCTAssertEqual(repo.writes, 0)
            repo.failing = false; vm.retryRecovery()
            XCTAssertNil(vm.recoveryIssue); XCTAssertEqual(vm.phase, .settings)
            XCTAssertEqual(repo.writes, 0); XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }
    func testBankMixedHistoryAndRejectedRestorationPreserveBytesInBothViews() async throws {
        let prepared = try BankQuestionPreparer.prepare(.init(), seed: 31)
        for is3D in [false, true] {
            for future in [false, true] {
                try await withStoreAsync { context, owner, defaults, limiter in
                    let repo = LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("No submitted attempts") })
                    let valid = BankPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
                    try repo.save(valid)
                    var old = BankPracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
                    if future { old.version += 1 } else { old.judgementVersion = nil }
                    let oldBytes = try old.encodedPayload()
                    let oldRow = TrainingSession(kind: TrainingSessionKind.bankPractice, ownerKey: owner.ownerKey)
                    oldRow.id = old.id; oldRow.sourceId = "bankPractice2D"; oldRow.sourcePayloadSnapshot = oldBytes
                    context.insert(oldRow)
                    let bad = TrainingSession(kind: TrainingSessionKind.bankPractice, ownerKey: owner.ownerKey)
                    bad.sourceId = "bankPractice2D"; bad.sourcePayloadSnapshot = Data("corrupt old record".utf8); context.insert(bad)
                    try context.saveTrainingChanges()
                    let recovery = try repo.recovery(is3D: is3D, compatible: { $0.canResumeCurrentTraining })
                    XCTAssertEqual(recovery.candidate?.id, valid.id); XCTAssertEqual(recovery.rejectedCandidate?.id, old.id)
                    XCTAssertEqual(recovery.unreadableCount, 1); XCTAssertEqual(recovery.incompatibleCount, 1)
                    let goodVM = BankPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    goodVM.attach(repository: repo)
                    XCTAssertEqual(goodVM.phase, .aiming); XCTAssertEqual(goodVM.record?.id, valid.id)
                    XCTAssertNil(goodVM.message); XCTAssertNil(goodVM.recoveryIssue); XCTAssertFalse(context.hasChanges)
                    // Remove only the valid fixture, to exercise the rejected-only branch independently.
                    let goodRow = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == valid.id })
                    context.deleteTrainingModel(goodRow); try context.saveTrainingChanges()
                    let vm = BankPracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    vm.attach(repository: repo)
                    XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
                    XCTAssertEqual(vm.record?.id, old.id); XCTAssertFalse(vm.cancelSettings())
                    vm.suspendTeachingActivity()
                    XCTAssertNil(vm.message); XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes); XCTAssertFalse(context.hasChanges)
                    vm.start(.init(), prepared: prepared)
                    for _ in 0..<200 where vm.phase != .aiming { try await Task.sleep(for: .milliseconds(10)) }
                    XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue); XCTAssertNotEqual(vm.record?.id, old.id)
                    if future { XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes) }
                    else {
                        let ended = try BankPracticeRecord.decodePayload(XCTUnwrap(oldRow.sourcePayloadSnapshot))
                        XCTAssertEqual(ended.status, .ended); XCTAssertEqual(ended.attempts.count, old.attempts.count)
                        XCTAssertEqual(ended.judgementVersion, old.judgementVersion)
                    }
                    XCTAssertEqual(bad.sourcePayloadSnapshot, Data("corrupt old record".utf8))
                    XCTAssertEqual(limiter.questionsUsedToday, 0)
                }
            }
        }
    }
    private final class BankRepository: BankPracticeRepository {
        var ownerKey = "test", failing = true
        var saved: BankPracticeRecord?, writes = 0
        var failSubmitted = false
        func save(_ record: BankPracticeRecord) throws {
            if failSubmitted && !record.attempts.isEmpty { throw CocoaError(.fileWriteOutOfSpace) }
            saved = record; writes += 1
        }
        func saveAtomically(_ records: [BankPracticeRecord]) throws { if let last = records.last { try save(last) } }
        func resumable(is3D: Bool) throws -> BankPracticeRecord? {
            if failing { throw CocoaError(.fileReadCorruptFile) }; return saved
        }
    }
    func testBankReadFailureRequiresSuccessfulRetryBeforeStart() throws {
        let prepared = try BankQuestionPreparer.prepare(.init(), seed: 31)
        try withStore { _, _, defaults, limiter in
            let repo = BankRepository(), vm = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
            vm.attach(repository: repo)
            XCTAssertEqual(vm.recoveryIssue, .readFailed); XCTAssertNil(vm.message)
            vm.start(.init(), prepared: prepared); XCTAssertNil(vm.record); XCTAssertEqual(repo.writes, 0)
            repo.failing = false; vm.retryRecovery()
            XCTAssertNil(vm.recoveryIssue); XCTAssertEqual(vm.phase, .settings)
            XCTAssertEqual(repo.writes, 0); XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }
    func testDefenseMixedHistoryAndRejectedRestorationPreserveBytesInBothViews() async throws {
        let prepared = try DefenseQuestionPreparer.prepare(.init(), seed: 31)
        for is3D in [false, true] {
            for future in [false, true] {
                try await withStoreAsync { context, owner, defaults, limiter in
                    let repo = LocalDefensePracticeRepository(context: context, owner: owner, enqueue: { _, _ in XCTFail("No submitted attempts") })
                    let valid = DefensePracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
                    try repo.save(valid)
                    var old = DefensePracticeRecord(ownerKey: owner.ownerKey, is3D: is3D, configuration: .init(), prepared: prepared)
                    if future { old.version += 1 } else { old.judgementVersion = nil }
                    let oldBytes = try old.encodedPayload()
                    let oldRow = TrainingSession(kind: TrainingSessionKind.defensePractice, ownerKey: owner.ownerKey)
                    oldRow.id = old.id; oldRow.sourceId = "defensePractice2D"; oldRow.sourcePayloadSnapshot = oldBytes
                    context.insert(oldRow)
                    let bad = TrainingSession(kind: TrainingSessionKind.defensePractice, ownerKey: owner.ownerKey)
                    bad.sourceId = "defensePractice2D"; bad.sourcePayloadSnapshot = Data("corrupt old record".utf8); context.insert(bad)
                    try context.saveTrainingChanges()
                    let recovery = try repo.recovery(is3D: is3D, compatible: { $0.canResumeCurrentTraining })
                    XCTAssertEqual(recovery.candidate?.id, valid.id); XCTAssertEqual(recovery.rejectedCandidate?.id, old.id)
                    XCTAssertEqual(recovery.unreadableCount, 1); XCTAssertEqual(recovery.incompatibleCount, 1)
                    let goodVM = DefensePracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    goodVM.attach(repository: repo)
                    XCTAssertEqual(goodVM.phase, .aiming); XCTAssertEqual(goodVM.record?.id, valid.id)
                    XCTAssertNil(goodVM.message); XCTAssertNil(goodVM.recoveryIssue); XCTAssertFalse(context.hasChanges)
                    // Remove only the valid fixture, to exercise the rejected-only branch independently.
                    let goodRow = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == valid.id })
                    context.deleteTrainingModel(goodRow); try context.saveTrainingChanges()
                    let vm = DefensePracticeViewModel(is3D: is3D, limiter: limiter, defaults: defaults)
                    vm.attach(repository: repo)
                    XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue)
                    XCTAssertEqual(vm.record?.id, old.id); XCTAssertFalse(vm.cancelSettings())
                    vm.suspendTeachingActivity()
                    XCTAssertNil(vm.message); XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes); XCTAssertFalse(context.hasChanges)
                    vm.start(.init(), prepared: prepared)
                    for _ in 0..<200 where vm.phase != .aiming { try await Task.sleep(for: .milliseconds(10)) }
                    XCTAssertEqual(vm.phase, .aiming); XCTAssertNil(vm.recoveryIssue); XCTAssertNotEqual(vm.record?.id, old.id)
                    if future { XCTAssertEqual(oldRow.sourcePayloadSnapshot, oldBytes) }
                    else {
                        let ended = try DefensePracticeRecord.decodePayload(XCTUnwrap(oldRow.sourcePayloadSnapshot))
                        XCTAssertEqual(ended.status, .ended); XCTAssertEqual(ended.attempts.count, old.attempts.count)
                        XCTAssertEqual(ended.judgementVersion, old.judgementVersion)
                    }
                    XCTAssertEqual(bad.sourcePayloadSnapshot, Data("corrupt old record".utf8))
                    XCTAssertEqual(limiter.questionsUsedToday, 0)
                }
            }
        }
    }
    private final class DefenseRepository: DefensePracticeRepository {
        var ownerKey = "test", failing = true
        var saved: DefensePracticeRecord?, writes = 0
        var failSubmitted = false
        func save(_ record: DefensePracticeRecord) throws {
            if failSubmitted && !record.attempts.isEmpty { throw CocoaError(.fileWriteOutOfSpace) }
            saved = record; writes += 1
        }
        func saveAtomically(_ records: [DefensePracticeRecord]) throws { if let last = records.last { try save(last) } }
        func resumable(is3D: Bool) throws -> DefensePracticeRecord? {
            if failing { throw CocoaError(.fileReadCorruptFile) }; return saved
        }
    }
    func testDefenseReadFailureRequiresSuccessfulRetryBeforeStart() throws {
        let prepared = try DefenseQuestionPreparer.prepare(.init(), seed: 31)
        try withStore { _, _, defaults, limiter in
            let repo = DefenseRepository(), vm = DefensePracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
            vm.attach(repository: repo)
            XCTAssertEqual(vm.recoveryIssue, .readFailed); XCTAssertNil(vm.message)
            vm.start(.init(), prepared: prepared); XCTAssertNil(vm.record); XCTAssertEqual(repo.writes, 0)
            repo.failing = false; vm.retryRecovery()
            XCTAssertNil(vm.recoveryIssue); XCTAssertEqual(vm.phase, .settings)
            XCTAssertEqual(repo.writes, 0); XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }
    func testKBallSaveRetryAndNextIncompatibilityKeepFirstAnswerAndQuota() async throws {
        let suite = "kBall-save-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = false
        let repo = KBallRepository(); repo.failing = false
        var configuration = KBallConfiguration(); configuration.playsStroke = false
        let prepared = try KBallQuestionPreparer.prepare(configuration, seed: 31)
        let vm = KBallPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults,
            prepareQuestion: { _, _ in throw SeparationQuestionGenerator.Failure.incompatible })
        defer { vm.suspendTeachingActivity() }
        vm.attach(repository: repo); vm.start(configuration, prepared: prepared); vm.setupScene()
        let id = vm.record?.id, question = vm.record?.current?.id
        repo.failSubmitted = true; vm.velocity = 0.5; vm.strike()
        for _ in 0..<1000 where vm.phase == .preparing { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .saveFailed, vm.diagnostic)
        XCTAssertEqual(vm.record?.id, id); XCTAssertEqual(repo.saved?.attempts.count, 0)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        repo.failSubmitted = false; vm.retrySave()
        XCTAssertEqual(vm.phase, .result); XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(limiter.questionsUsedToday, 1)
        vm.retrySave(); XCTAssertEqual(vm.record?.attempts.count, 1); XCTAssertEqual(limiter.questionsUsedToday, 1)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let saved = try encoder.encode(XCTUnwrap(repo.saved)), writes = repo.writes
        vm.next()
        for _ in 0..<500 where vm.phase != .settings { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue); XCTAssertNil(vm.message)
        XCTAssertEqual(vm.record?.current?.id, question); XCTAssertEqual(vm.record?.status, .active)
        XCTAssertEqual(try encoder.encode(XCTUnwrap(repo.saved)), saved); XCTAssertEqual(repo.writes, writes)
        XCTAssertEqual(limiter.questionsUsedToday, 1)
        XCTAssertTrue(vm.cancelSettings()); XCTAssertEqual(vm.phase, .result)
    }
    func testKickSaveRetryAndNextIncompatibilityKeepFirstAnswerAndQuota() async throws {
        let suite = "kick-save-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = false
        let repo = KickRepository(); repo.failing = false
        var configuration = KickConfiguration(); configuration.playsStroke = false
        let prepared = try KickQuestionPreparer.prepare(configuration, seed: 31)
        let vm = KickPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults,
            prepareQuestion: { _, _ in throw SeparationQuestionGenerator.Failure.incompatible })
        defer { vm.suspendTeachingActivity() }
        vm.attach(repository: repo); vm.start(configuration, prepared: prepared); vm.setupScene()
        let id = vm.record?.id, question = vm.record?.current?.id
        repo.failSubmitted = true; vm.velocity = 0.5; vm.strike()
        for _ in 0..<1000 where vm.phase == .preparing { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .saveFailed, vm.diagnostic)
        XCTAssertEqual(vm.record?.id, id); XCTAssertEqual(repo.saved?.attempts.count, 0)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        repo.failSubmitted = false; vm.retrySave()
        XCTAssertEqual(vm.phase, .result); XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(limiter.questionsUsedToday, 1)
        vm.retrySave(); XCTAssertEqual(vm.record?.attempts.count, 1); XCTAssertEqual(limiter.questionsUsedToday, 1)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let saved = try encoder.encode(XCTUnwrap(repo.saved)), writes = repo.writes
        vm.next()
        for _ in 0..<500 where vm.phase != .settings { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue); XCTAssertNil(vm.message)
        XCTAssertEqual(vm.record?.current?.id, question); XCTAssertEqual(vm.record?.status, .active)
        XCTAssertEqual(try encoder.encode(XCTUnwrap(repo.saved)), saved); XCTAssertEqual(repo.writes, writes)
        XCTAssertEqual(limiter.questionsUsedToday, 1)
        XCTAssertTrue(vm.cancelSettings()); XCTAssertEqual(vm.phase, .result)
    }
    func testBankSaveRetryAndNextIncompatibilityKeepFirstAnswerAndQuota() async throws {
        let suite = "bank-save-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = false
        let repo = BankRepository(); repo.failing = false
        var configuration = BankConfiguration(); configuration.playsStroke = false
        let prepared = try BankQuestionPreparer.prepare(configuration, seed: 31)
        let vm = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults,
            prepareQuestion: { _, _, _ in throw SeparationQuestionGenerator.Failure.incompatible })
        defer { vm.suspendTeachingActivity() }
        vm.attach(repository: repo); vm.start(configuration, prepared: prepared); vm.setupScene()
        let id = vm.record?.id, question = vm.record?.current?.id
        repo.failSubmitted = true; vm.velocity = 0.5; vm.strike()
        for _ in 0..<1000 where vm.phase == .preparing { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .saveFailed, vm.diagnostic)
        XCTAssertEqual(vm.record?.id, id); XCTAssertEqual(repo.saved?.attempts.count, 0)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        repo.failSubmitted = false; vm.retrySave()
        XCTAssertEqual(vm.phase, .result); XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(limiter.questionsUsedToday, 1)
        vm.retrySave(); XCTAssertEqual(vm.record?.attempts.count, 1); XCTAssertEqual(limiter.questionsUsedToday, 1)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let saved = try encoder.encode(XCTUnwrap(repo.saved)), writes = repo.writes
        vm.next()
        for _ in 0..<500 where vm.phase != .settings { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue); XCTAssertNil(vm.message)
        XCTAssertEqual(vm.record?.current?.id, question); XCTAssertEqual(vm.record?.status, .active)
        XCTAssertEqual(try encoder.encode(XCTUnwrap(repo.saved)), saved); XCTAssertEqual(repo.writes, writes)
        XCTAssertEqual(limiter.questionsUsedToday, 1)
        XCTAssertTrue(vm.cancelSettings()); XCTAssertEqual(vm.phase, .result)
    }
    func testDefenseSaveRetryAndNextIncompatibilityKeepFirstAnswerAndQuota() async throws {
        let suite = "defense-save-recovery-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite)); defer { defaults.removePersistentDomain(forName: suite) }
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite); limiter.isPremium = false
        let repo = DefenseRepository(); repo.failing = false
        var configuration = DefenseConfiguration(); configuration.playsStroke = false
        let prepared = try DefenseQuestionPreparer.prepare(configuration, seed: 31)
        let vm = DefensePracticeViewModel(is3D: false, limiter: limiter, defaults: defaults,
            prepareQuestion: { _, _, _ in throw SeparationQuestionGenerator.Failure.incompatible })
        defer { vm.suspendTeachingActivity() }
        vm.attach(repository: repo); vm.start(configuration, prepared: prepared); vm.setupScene()
        let id = vm.record?.id, question = vm.record?.current?.id
        repo.failSubmitted = true; vm.velocity = 0.5; vm.strike()
        for _ in 0..<1000 where vm.phase == .preparing { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .saveFailed, vm.diagnostic)
        XCTAssertEqual(vm.record?.id, id); XCTAssertEqual(repo.saved?.attempts.count, 0)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        repo.failSubmitted = false; vm.retrySave()
        XCTAssertEqual(vm.phase, .result); XCTAssertEqual(vm.record?.attempts.count, 1)
        XCTAssertEqual(limiter.questionsUsedToday, 1)
        vm.retrySave(); XCTAssertEqual(vm.record?.attempts.count, 1); XCTAssertEqual(limiter.questionsUsedToday, 1)
        let encoder = JSONEncoder(); encoder.outputFormatting = [.sortedKeys]
        let saved = try encoder.encode(XCTUnwrap(repo.saved)), writes = repo.writes
        vm.next()
        for _ in 0..<500 where vm.phase != .settings { try await Task.sleep(for: .milliseconds(10)) }
        XCTAssertEqual(vm.phase, .settings); XCTAssertEqual(vm.recoveryIssue, .cannotContinue); XCTAssertNil(vm.message)
        XCTAssertEqual(vm.record?.current?.id, question); XCTAssertEqual(vm.record?.status, .active)
        XCTAssertEqual(try encoder.encode(XCTUnwrap(repo.saved)), saved); XCTAssertEqual(repo.writes, writes)
        XCTAssertEqual(limiter.questionsUsedToday, 1)
        XCTAssertTrue(vm.cancelSettings()); XCTAssertEqual(vm.phase, .result)
    }

}
