import XCTest
import SwiftData
@testable import CuePhys

@MainActor
class TrainingDeletionWorkerTests: XCTestCase {
    func makeContainer() throws -> ModelContainer {
        ModelContainerFactory.makeInMemoryContainer()
    }

    private func owner() throws -> (CurrentOwnerContext, UserDefaults, String) {
        let name = "v78-delete-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: name))
        let owner = CurrentOwnerContext(defaults: defaults)
        owner.useAccount(userID: "delete-owner")
        return (owner, defaults, name)
    }

    func testDeletionRunsOffMainAndPreservesOtherOwnerAndUnrelatedDraft() async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        let (owner, defaults, name) = try owner()
        defer { defaults.removePersistentDomain(forName: name) }
        let target = TrainingSession(ownerKey: owner.ownerKey)
        let draft = TrainingSession(ownerKey: owner.ownerKey)
        let other = TrainingSession(ownerKey: "account:another-owner")
        other.id = target.id
        for row in [target, draft, other] { context.insert(row) }
        let entry = DrillEntry(drillId: "retained-score", drillNameZh: "历史动作")
        let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: 7)
        context.insert(entry); context.insert(set)
        entry.session = target; set.entry = entry
        try context.saveTrainingChanges()
        let id = target.id, generation = TrainingReadCommit.generation(in: container)
        draft.note = "unsaved unrelated draft"
        let repo = LocalTrainingSessionRepository(context: context, ownerContext: owner, persist: { writer in
            XCTAssertFalse(Thread.isMainThread)
            try writer.save()
        })
        try await repo.delete(target)
        let fresh = ModelContext(container)
        let rows = try fresh.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.count, 2)
        XCTAssertTrue(rows.contains { $0.id == id && $0.ownerKey == "account:another-owner" })
        XCTAssertEqual(rows.first { $0.id == draft.id }?.note, "")
        XCTAssertEqual(draft.note, "unsaved unrelated draft")
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<DrillEntry>()), 0)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<DrillSet>()), 0)
        let queue = try fresh.fetch(FetchDescriptor<SyncPendingItem>())
        XCTAssertEqual(queue.count, 1)
        XCTAssertEqual(queue.first?.entityId, id)
        XCTAssertEqual(queue.first?.ownerKey, owner.ownerKey)
        XCTAssertEqual(queue.first?.operation, SyncOperation.delete)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation + 1)
        let summaries = try fresh.fetch(FetchDescriptor<TrainingReadRecord>())
        XCTAssertFalse(summaries.contains { $0.sourceID == id && $0.ownerKey == owner.ownerKey })
        XCTAssertTrue(summaries.contains { $0.sourceID == id && $0.ownerKey == "account:another-owner" })
    }

    func testMissingRecordRemainsNoOpForDetachedAndUnsavedModels() async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        let (owner, defaults, name) = try owner()
        defer { defaults.removePersistentDomain(forName: name) }
        let repo = LocalTrainingSessionRepository(context: context, ownerContext: owner, persist: { _ in
            XCTFail("Absent records must not save")
        })
        let detached = TrainingSession(ownerKey: owner.ownerKey)
        let draft = TrainingSession(ownerKey: owner.ownerKey)
        context.insert(draft); draft.note = "unsaved draft"
        let generation = TrainingReadCommit.generation(in: container)
        try await repo.delete(detached)
        try await repo.delete(draft)
        XCTAssertEqual(draft.note, "unsaved draft")
        XCTAssertTrue(context.insertedModelsArray.contains { $0.persistentModelID == draft.persistentModelID })
        XCTAssertTrue(context.deletedModelsArray.isEmpty)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
    }

    func testFailedDeletionRollsBackSourceSummaryAndQueueThenRetrySucceeds() async throws {
        enum Injected: Error { case save }
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        let (owner, defaults, name) = try owner()
        defer { defaults.removePersistentDomain(forName: name) }
        let row = TrainingSession(ownerKey: owner.ownerKey)
        row.note = "original fact"; row.sourcePayloadSnapshot = Data([0, 1, 255])
        context.insert(row); try context.saveTrainingChanges()
        let generation = TrainingReadCommit.generation(in: container)
        let bytes = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingReadRecord>()).first?.summary)
        let failing = LocalTrainingSessionRepository(context: context, ownerContext: owner, persist: { _ in
            XCTAssertFalse(Thread.isMainThread); throw Injected.save
        })
        do { try await failing.delete(row); XCTFail("Failure must propagate") }
        catch Injected.save { }
        let fresh = ModelContext(container)
        let stored = try XCTUnwrap(fresh.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(stored.note, "original fact")
        XCTAssertEqual(stored.sourcePayloadSnapshot, Data([0, 1, 255]))
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TrainingReadRecord>()).first?.summary, bytes)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        try await LocalTrainingSessionRepository(context: context, ownerContext: owner).delete(row)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
    }

    func testOwnerChangeWhileQueuedRejectsDeletionWithoutTouchingSource() async throws {
        try await queuedDeletion(cancel: false)
    }

    func testCancellationWhileQueuedRejectsDeletionWithoutTouchingSource() async throws {
        try await queuedDeletion(cancel: true)
    }

    private func queuedDeletion(cancel: Bool) async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        let (owner, defaults, name) = try owner()
        defer { defaults.removePersistentDomain(forName: name) }
        let row = TrainingSession(ownerKey: owner.ownerKey)
        context.insert(row); try context.saveTrainingChanges()
        let generation = TrainingReadCommit.generation(in: container)
        let held = expectation(description: "admission held"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: container) {
                held.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        let repo = LocalTrainingSessionRepository(context: context, ownerContext: owner)
        let deletion = Task { try await repo.delete(row) }
        let deadline = ContinuousClock.now.advanced(by: .seconds(3))
        while TrainingWriteAdmission.queuedCount(in: container) == 0 && ContinuousClock.now < deadline {
            await Task.yield()
        }
        XCTAssertEqual(TrainingWriteAdmission.queuedCount(in: container), 1)
        if cancel { deletion.cancel() } else { owner.useAccount(userID: "next-owner") }
        release.signal(); try await blocker.value
        do { try await deletion.value; XCTFail("Queued stale deletion must fail") }
        catch is CancellationError { }
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingReadRecord>()), 1)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
    }
}

@MainActor final class TrainingDeletionDiskWorkerTests: TrainingDeletionWorkerTests {
    override func makeContainer() throws -> ModelContainer {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("v78-delete-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = ModelContainerFactory.currentSchema
        let url = folder.appendingPathComponent("training.store")
        print("V78_DISK_STORE", url.path)
        return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
    }
}
