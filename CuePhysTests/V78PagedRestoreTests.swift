import XCTest
import SwiftData
@testable import CuePhys

@MainActor class V78PagedRestoreTests: XCTestCase {
    actor Pages: SyncRestoreBackend {
        let records: [SyncedRecord<TrainingSessionDTO>]
        let angles: [SyncedRecord<AngleTestDTO>]
        var failingPage: Int?, repeatedCursor = false
        var requests = 0
        let check: @MainActor @Sendable (Int) throws -> Void
        init(_ records: [SyncedRecord<TrainingSessionDTO>], angles: [SyncedRecord<AngleTestDTO>] = [], failingPage: Int? = nil,
             check: @escaping @MainActor @Sendable (Int) throws -> Void = { _ in }) {
            self.records = records; self.angles = angles; self.failingPage = failingPage; self.check = check
        }
        func fail(_ page: Int?) { failingPage = page }
        func repeatCursor() { repeatedCursor = true }
        func fetchSessions(after: Date?, accountID: String) async throws -> [SyncedRecord<TrainingSessionDTO>] {
            XCTFail("Restore must never aggregate all remote pages"); throw URLError(.unsupportedURL)
        }
        func fetchAngleTests(after: Date?, accountID: String) async throws -> [SyncedRecord<AngleTestDTO>] {
            XCTFail("Restore must consume angle pages"); throw URLError(.unsupportedURL)
        }
        func anglePage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<AngleTestDTO> {
            let start = (cursor.flatMap(Int.init) ?? 0) * 200, end = min(start + 200, angles.count)
            return .init(items: Array(angles[start..<end]), nextCursor: end < angles.count ? String(end / 200) : nil)
        }
        func sessionPage(after: Date?, cursor: String?, accountID: String) async throws -> SyncRestorePage<TrainingSessionDTO> {
            let index = cursor.flatMap(Int.init) ?? 0
            requests += 1
            try await check(index)
            if index == failingPage { throw URLError(.notConnectedToInternet) }
            let start = index * 200, end = min(start + 200, records.count)
            let next = end < records.count ? String(repeatedCursor ? 1 : index + 1) : nil
            return .init(items: Array(records[start..<end]), nextCursor: next)
        }
    }
    enum Injected: Error { case save }
    final class Saves: @unchecked Sendable {
        private let lock = NSLock()
        private var count = 0
        let failAt: Int?
        init(failAt: Int? = nil) { self.failAt = failAt }
        func persist(_ context: ModelContext) throws {
            XCTAssertFalse(Thread.isMainThread)
            lock.lock(); count += 1; let number = count; lock.unlock()
            if number == failAt { throw Injected.save }
            try context.save()
        }
    }
    var container: ModelContainer!, context: ModelContext!, defaults: UserDefaults!, suite: String!
    let user = "v78-paged", timestamp = Date(timeIntervalSince1970: 1_790_000_000.125)
    func makeTestContainer() throws -> ModelContainer { ModelContainerFactory.makeInMemoryContainer() }
    override func setUpWithError() throws {
        container = try makeTestContainer()
        context = ModelContext(container); context.autosaveEnabled = false
        suite = "v78-pages-" + UUID().uuidString; defaults = UserDefaults(suiteName: suite)
        SyncRestoreService.shared.configure(context: context)
        SyncRestoreService.shared.defaults = defaults
        SyncRestoreService.shared.limits = .init(records: 32, bytes: 16_384, seconds: 0.008)
    }
    override func tearDown() {
        let service = SyncRestoreService.shared
        service.cancelActiveRestores(); service.backend = LiveSyncRestoreBackend(); service.defaults = .standard
        service.persist = { try $0.save() }; service.limits = .init()
        defaults.removePersistentDomain(forName: suite)
        context = nil; container = nil
    }
    func rows(_ count: Int, largeAt: Int? = nil) -> [SyncedRecord<TrainingSessionDTO>] {
        (0..<count).map { index in
            let row = TrainingSession(kind: "tool", ownerKey: OwnerKey.account(user))
            row.note = "fixture-\(index)"; row.totalDurationMinutes = index
            row.sourceTitleSnapshot = "frozen-\(index)"; row.date = timestamp.addingTimeInterval(Double(-index))
            if index == largeAt { row.sourcePayloadSnapshot = Data(repeating: 0x7b, count: 128_000) }
            return .init(payload: TrainingSessionDTO(from: row), updatedAt: timestamp)
        }
    }
    func test601SameTimestampRowsBackpressureExactFieldsDraftIsolationAndZeroWriteReplay() async throws {
        let records = rows(601)
        let draft = TrainingSession(ownerKey: OwnerKey.account(user)); context.insert(draft)
        draft.note = "uncommitted"; draft.totalDurationMinutes = 999
        let backend = Pages(records) { [container] page in
            // This is checked at request time, so network page N+1 cannot race
            // the commits of page N. No sleep-based timing assumption.
            let reader = ModelContext(container!)
            XCTAssertEqual(try reader.fetchCount(FetchDescriptor<TrainingSession>()), page * 200)
        }
        let service = SyncRestoreService.shared; service.backend = backend; service.persist = Saves().persist
        let before = TrainingReadCommit.generation(in: container)
        let summary = await service.restore(userId: user, mode: .full)
        XCTAssertFalse(summary.hasFailures); XCTAssertEqual(summary.insertedSessions, 601)
        XCTAssertEqual(service.anchor(.sessions, userId: user), timestamp)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), before + UInt64(service.metrics.commits))
        let durable = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        let byID = Dictionary(uniqueKeysWithValues: records.map { ($0.payload.clientId, $0.payload) })
        XCTAssertEqual(Set(durable.map(\.id.uuidString)), Set(byID.keys))
        for row in durable {
            let expected = try XCTUnwrap(byID[row.id.uuidString])
            XCTAssertEqual(row.ownerKey, OwnerKey.account(user)); XCTAssertEqual(row.note, expected.note)
            XCTAssertEqual(row.totalDurationMinutes, expected.totalDurationMinutes)
            XCTAssertEqual(row.date, expected.date); XCTAssertEqual(row.sourceTitleSnapshot, expected.sourceTitleSnapshot)
        }
        XCTAssertEqual(draft.totalDurationMinutes, 999); XCTAssertEqual(draft.note, "uncommitted")
        XCTAssertTrue(context.hasChanges)
        let generation = TrainingReadCommit.generation(in: container)
        service.backend = Pages(records)
        let repeated = await service.restore(userId: user, mode: .full)
        XCTAssertFalse(repeated.hasFailures); XCTAssertEqual(repeated.insertedSessions, 0); XCTAssertEqual(repeated.skippedSessions, 601)
        XCTAssertEqual(service.metrics.commits, 0); XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
    }
    func testLaterPageFailureRetainsCommittedRowsDoesNotAnchorAndReplaysWithoutDuplicates() async throws {
        let records = rows(401)
        let pages = Pages(records, failingPage: 1), service = SyncRestoreService.shared
        service.backend = pages
        let failed = await service.restore(userId: user, mode: .full)
        XCTAssertTrue(failed.failedSessions); XCTAssertEqual(failed.insertedSessions, 200)
        XCTAssertNil(service.anchor(.sessions, userId: user))
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 200)
        await pages.fail(nil)
        let replay = await service.restore(userId: user, mode: .full)
        XCTAssertFalse(replay.hasFailures); XCTAssertEqual(replay.insertedSessions, 201); XCTAssertEqual(replay.skippedSessions, 200)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 401)
        XCTAssertEqual(service.anchor(.sessions, userId: user), timestamp)
    }
    func testSaveFailureDoesNotPublishFailedBatchAndLargePayloadRunsIntact() async throws {
        let records = rows(4, largeAt: 1), service = SyncRestoreService.shared
        service.backend = Pages(records); service.persist = Saves(failAt: 2).persist
        let result = await service.restore(userId: user, mode: .full)
        XCTAssertTrue(result.failedSessions); XCTAssertEqual(result.insertedSessions, 1)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 1)
        XCTAssertNil(service.anchor(.sessions, userId: user))
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
        service.persist = Saves().persist
        let retried = await service.restore(userId: user, mode: .full)
        XCTAssertFalse(retried.hasFailures); XCTAssertEqual(retried.insertedSessions, 3)
        let id = try XCTUnwrap(UUID(uuidString: records[1].payload.clientId))
        let stored = try XCTUnwrap(ModelContext(container).fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id })).first)
        XCTAssertEqual(stored.sourcePayloadSnapshot, records[1].payload.sourcePayloadSnapshot)
        XCTAssertGreaterThan(service.metrics.maxBatchBytes, service.limits.bytes)
    }
    func testRepeatedCursorAndMissingTimestampNeverAdvanceAnchor() async throws {
        let pages = Pages(rows(601)), service = SyncRestoreService.shared
        await pages.repeatCursor(); service.backend = pages
        let result = await service.restore(userId: user, mode: .full)
        XCTAssertTrue(result.failedSessions); XCTAssertEqual(result.insertedSessions, 200)
        XCTAssertNil(service.anchor(.sessions, userId: user))
        let records = rows(2)
        service.backend = Pages([records[0], .init(payload: records[1].payload, updatedAt: nil)])
        let missing = await service.restore(userId: user, mode: .full)
        XCTAssertFalse(missing.hasFailures); XCTAssertNil(service.anchor(.sessions, userId: user))
    }
    func testRevokedAuthorizationWhileWaitingDoesNotCommitOrAnchor() async throws {
        let service = SyncRestoreService.shared; service.backend = Pages(rows(1))
        let held = expectation(description: "held"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let container = self.container!
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .foreground) {
                held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 10), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        var allowed = true
        let restore = Task { await service.restore(userId: user, mode: .full, shouldContinue: { allowed }) }
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while TrainingWriteAdmission.queuedCount(in: container) == 0 && ContinuousClock.now < deadline { await Task.yield() }
        XCTAssertEqual(TrainingWriteAdmission.queuedCount(in: container), 1)
        allowed = false; release.signal(); try await blocker.value
        let result = await restore.value
        XCTAssertEqual(result.insertedSessions, 0)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertNil(service.anchor(.sessions, userId: user))
    }

    func testCancellationDuringAuthorizedSaveKeepsOldOwnerCommitButNeverAdvancesAnchor() async throws {
        let service = SyncRestoreService.shared; service.backend = Pages(rows(2))
        service.limits.records = 1
        let saving = expectation(description: "authorized save"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        service.persist = {
            XCTAssertFalse(Thread.isMainThread); saving.fulfill()
            XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            try $0.save()
        }
        let restore = Task { await service.restore(userId: user, mode: .full) }
        await fulfillment(of: [saving], timeout: 5)
        service.cancelActiveRestores() // Must return while the SQLite batch is paused.
        release.signal()
        let result = await restore.value
        XCTAssertTrue(result.wasCancelled); XCTAssertEqual(result.insertedSessions, 1)
        XCTAssertNil(service.anchor(.sessions, userId: user))
        let durable = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(durable.count, 1); XCTAssertEqual(durable.first?.ownerKey, OwnerKey.account(user))
    }

    func testIndependentOwnerTransferPublishesOnlySuccessAndPreservesDirtyNote() throws {
        let source = "guest:v78-transfer", destination = OwnerKey.account(user)
        let row = TrainingSession(kind: "tool", ownerKey: source)
        row.note = "durable"; row.sourcePayloadSnapshot = Data([1, 2, 3]); context.insert(row)
        try context.saveTrainingChanges(); row.note = "unsaved note"
        let before = TrainingReadCommit.generation(in: container)
        let failing = OwnerTransferService(context: ModelContext(container), publishingTo: context,
            saveAction: { _ in throw Injected.save })
        XCTAssertThrowsError(try failing.transfer(from: source, to: destination))
        XCTAssertEqual(row.ownerKey, source); XCTAssertEqual(row.note, "unsaved note")
        XCTAssertEqual(TrainingReadCommit.generation(in: container), before)
        try OwnerTransferService(context: ModelContext(container), publishingTo: context).transfer(from: source, to: destination)
        XCTAssertEqual(row.ownerKey, destination); XCTAssertEqual(row.note, "unsaved note")
        let durable = try XCTUnwrap(ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(durable.ownerKey, destination); XCTAssertEqual(durable.note, "durable")
        XCTAssertEqual(durable.sourcePayloadSnapshot, Data([1, 2, 3]))
    }

    func testUncommittedSameIDIsNotOverwrittenOrSkippedPastAnchor() async throws {
        let records = rows(1), service = SyncRestoreService.shared
        service.backend = Pages(records)
        let draft = TrainingSession(kind: "tool", ownerKey: OwnerKey.account(user))
        draft.id = try XCTUnwrap(UUID(uuidString: records[0].payload.clientId))
        draft.note = "pending local decision"; context.insert(draft)
        let result = await service.restore(userId: user, mode: .full)
        XCTAssertTrue(result.failedSessions); XCTAssertEqual(result.insertedSessions, 0)
        XCTAssertNil(service.anchor(.sessions, userId: user))
        XCTAssertEqual(draft.note, "pending local decision")
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
        context.delete(draft); context.processPendingChanges()
        let replay = await service.restore(userId: user, mode: .full)
        XCTAssertFalse(replay.hasFailures); XCTAssertEqual(replay.insertedSessions, 1)
        XCTAssertEqual(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first?.note, records[0].payload.note)
    }

    func testSourceChangeAfterPreparationRejectsStaleExistenceSnapshot() async throws {
        let records = rows(1), owner = OwnerKey.account(user)
        let id = try XCTUnwrap(UUID(uuidString: records[0].payload.clientId))
        let lease = TrainingReadLease(ownerKey: owner)
        let worker = await SyncRestoreWorker.make(container: container)
        var checks = 0
        do {
            _ = try await worker.sessions(records[...], limits: .init(), lease: lease, authorize: {
                checks += 1
                if checks == 2 {
                    // This callback precedes write admission: simulate a local
                    // transaction that wins after the worker's existence read.
                    XCTAssertFalse(TrainingWriteAdmission.ownsAdmission(in: self.container))
                    let local = TrainingSession(kind: "tool", ownerKey: owner)
                    local.id = id; local.note = "local won after preparation"
                    self.context.insert(local); try self.context.saveTrainingChanges()
                }
            }, persist: Saves().persist)
            XCTFail("A stale snapshot must never insert a duplicate source")
        } catch SyncRestoreWorker.Failure.stalePreparation { }
        let durable = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(durable.count, 1); XCTAssertEqual(durable.first?.note, "local won after preparation")
        let retry = await SyncRestoreWorker.make(container: container)
        let result = try await retry.sessions(records[...], limits: .init(), lease: lease, authorize: {}, persist: Saves().persist)
        XCTAssertEqual(result.inserted, 0); XCTAssertEqual(result.skipped, 1)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
    }

    func testAnswerChangeAfterPreparationPreservesLocalScore() async throws {
        let owner = OwnerKey.account(user), lease = TrainingReadLease(ownerKey: OwnerKey.account(user))
        let remote = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner", ownerKey: owner)
        let id = remote.id
        let records = [SyncedRecord(payload: AngleTestDTO(from: remote), updatedAt: timestamp)]
        let worker = await SyncRestoreWorker.make(container: container)
        var checks = 0
        do {
            _ = try await worker.angles(records[...], limits: .init(), lease: lease, authorize: {
                checks += 1
                if checks == 2 {
                    let local = AngleTestResult(actualAngle: 30, userAngle: 42, pocketType: "side", ownerKey: owner)
                    local.id = id; self.context.insert(local); try self.context.saveTrainingChanges()
                }
            }, persist: Saves().persist)
            XCTFail("A stale answer snapshot must be rejected")
        } catch SyncRestoreWorker.Failure.stalePreparation { }
        let retry = await SyncRestoreWorker.make(container: container)
        let result = try await retry.angles(records[...], limits: .init(), lease: lease, authorize: {}, persist: Saves().persist)
        XCTAssertEqual(result.inserted, 0); XCTAssertEqual(result.skipped, 1)
        let durable = try ModelContext(container).fetch(FetchDescriptor<AngleTestResult>())
        XCTAssertEqual(durable.count, 1); XCTAssertEqual(durable.first?.userAngle, 42)
        XCTAssertEqual(durable.first?.pocketType, "side")
    }

    func testPendingDeleteAddedAfterPreparationIsRecheckedInsideAdmission() async throws {
        let records = rows(1), owner = OwnerKey.account(user)
        let id = try XCTUnwrap(UUID(uuidString: records[0].payload.clientId))
        let lease = TrainingReadLease(ownerKey: owner)
        let generation = TrainingReadCommit.sourceGeneration(in: container)
        var checks = 0
        let worker = await SyncRestoreWorker.make(container: container)
        let result = try await worker.sessions(records[...], limits: .init(), lease: lease, authorize: {
            checks += 1
            if checks == 2 {
                self.context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession,
                    entityId: id, operation: SyncOperation.delete, ownerKey: owner))
                try self.context.saveTrainingChanges()
                XCTAssertEqual(TrainingReadCommit.sourceGeneration(in: self.container), generation,
                               "Queue-only changes need their own in-admission recheck")
            }
        }, persist: Saves().persist)
        XCTAssertEqual(result.inserted, 0); XCTAssertEqual(result.skipped, 1)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 1)
    }

    func test601AngleRowsPreserveValuesMetadataLocalWinsAndZeroWriteReplay() async throws {
        let owner = OwnerKey.account(user)
        let records: [SyncedRecord<AngleTestDTO>] = (0..<601).map { index in
            let row = AngleTestResult(actualAngle: Double(index % 90), userAngle: Double(index % 90) + 1.25,
                pocketType: index % 2 == 0 ? "corner" : "side", ownerKey: owner)
            row.date = timestamp.addingTimeInterval(Double(-index))
            row.trainingMetadataJSON = "{\"fixture\":\(index)}"
            return .init(payload: AngleTestDTO(from: row), updatedAt: timestamp)
        }
        let local = AngleTestResult(actualAngle: 41, userAngle: 43, pocketType: "corner", ownerKey: owner)
        local.id = try XCTUnwrap(UUID(uuidString: records[0].payload.clientId))
        context.insert(local); try context.saveTrainingChanges()
        let service = SyncRestoreService.shared; service.backend = Pages([], angles: records)
        service.persist = Saves().persist
        let result = await service.restore(userId: user, mode: .full)
        XCTAssertFalse(result.hasFailures); XCTAssertEqual(result.insertedAngleTests, 600); XCTAssertEqual(result.skippedAngleTests, 1)
        XCTAssertEqual(service.anchor(.angleTests, userId: user), timestamp)
        let durable = try ModelContext(container).fetch(FetchDescriptor<AngleTestResult>())
        let expected = Dictionary(uniqueKeysWithValues: records.map { ($0.payload.clientId, $0.payload) })
        XCTAssertEqual(Set(durable.map(\.id.uuidString)), Set(expected.keys))
        for row in durable {
            XCTAssertEqual(row.ownerKey, owner)
            if row.id == local.id { XCTAssertEqual(row.actualAngle, 41); XCTAssertEqual(row.userAngle, 43); continue }
            let dto = try XCTUnwrap(expected[row.id.uuidString])
            XCTAssertEqual(row.actualAngle, dto.actualAngle); XCTAssertEqual(row.userAngle, dto.userAngle)
            XCTAssertEqual(row.date, dto.date); XCTAssertEqual(row.pocketType, dto.pocketType)
            XCTAssertEqual(row.trainingMetadataJSON, dto.trainingMetadataJSON)
        }
        let generation = TrainingReadCommit.generation(in: container)
        let repeated = await service.restore(userId: user, mode: .full)
        XCTAssertEqual(repeated.insertedAngleTests, 0); XCTAssertEqual(service.metrics.commits, 0)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
    }
}
