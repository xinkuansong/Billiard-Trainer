import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class TrainingWriteAdmissionTests: XCTestCase {
    private func container() throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }
    private final class Events: @unchecked Sendable {
        private let lock = NSLock()
        private var items: [String] = []
        func append(_ item: String) { lock.lock(); items.append(item); lock.unlock() }
        func values() -> [String] { lock.lock(); defer { lock.unlock() }; return items }
    }
    private func queued(_ expected: Int, in container: ModelContainer) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while TrainingWriteAdmission.queuedCount(in: container) != expected {
            if ContinuousClock.now >= deadline { XCTFail("Admission queue did not converge"); throw CancellationError() }
            await Task.yield()
        }
    }

    func testForegroundRunsBeforeQueuedBackgroundAndKeepsActorIsolation() async throws {
        let container = try container(), started = expectation(description: "background admitted")
        let release = DispatchSemaphore(value: 0), events = Events()
        let first = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                XCTAssertFalse(Thread.isMainThread)
                events.append("first"); started.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        defer { release.signal() }
        await fulfillment(of: [started], timeout: 5)
        let background = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) { events.append("background") }
        }
        try await queued(1, in: container)
        let foreground = Task { @MainActor in
            try await TrainingWriteAdmission.perform(in: container) {
                XCTAssertTrue(Thread.isMainThread)
                XCTAssertTrue(TrainingWriteAdmission.ownsAdmission(in: container))
                events.append("foreground")
            }
        }
        try await queued(2, in: container)
        // Reaching this line while a background transaction owns admission proves
        // the main actor was suspended rather than blocked on its lock.
        XCTAssertEqual(events.values(), ["first"])
        release.signal()
        try await first.value; try await foreground.value; try await background.value
        XCTAssertEqual(events.values(), ["first", "foreground", "background"])
        XCTAssertFalse(TrainingWriteAdmission.ownsAdmission(in: container))
    }

    func testCancelledWaiterNeverRunsAndDoesNotLeakPermit() async throws {
        let container = try container(), started = expectation(description: "admitted")
        let release = DispatchSemaphore(value: 0), events = Events()
        let first = Task.detached {
            try await TrainingWriteAdmission.perform(in: container) {
                started.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        defer { release.signal() }
        await fulfillment(of: [started], timeout: 5)
        let cancelled = Task { @MainActor in
            try await TrainingWriteAdmission.perform(in: container) { events.append("cancelled") }
        }
        try await queued(1, in: container)
        cancelled.cancel()
        do { try await cancelled.value; XCTFail("Cancelled waiter was admitted") }
        catch is CancellationError { }
        XCTAssertEqual(TrainingWriteAdmission.queuedCount(in: container), 0)
        release.signal(); try await first.value
        try await TrainingWriteAdmission.perform(in: container) { events.append("next") }
        XCTAssertEqual(events.values(), ["next"])
    }

    func testNotificationChildOnMainActorCannotInheritBackgroundAdmission() async throws {
        let container = try container(), release = DispatchSemaphore(value: 0)
        let requested = expectation(description: "main child requested"), finished = expectation(description: "main child committed")
        let events = Events()
        defer { release.signal() }
        let parent = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                Task { @MainActor in
                    XCTAssertFalse(TrainingWriteAdmission.ownsAdmission(in: container))
                    requested.fulfill()
                    try await TrainingWriteAdmission.perform(in: container) { events.append("child") }
                    finished.fulfill()
                }
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [requested], timeout: 5)
        try await queued(1, in: container)
        XCTAssertTrue(events.values().isEmpty)
        release.signal(); try await parent.value
        await fulfillment(of: [finished], timeout: 5)
        XCTAssertEqual(events.values(), ["child"])
    }

    func testThrowingTransactionReleasesAdmissionAndAsyncSaveIsAtomic() async throws {
        enum Injected: Error { case failed }
        let container = try container(), context = ModelContext(container)
        context.autosaveEnabled = false
        let row = TrainingSession(ownerKey: "account:v78-gate")
        row.totalDurationMinutes = 79; context.insert(row)
        do {
            try await TrainingReadCommit.saveAsync(context, persist: { _ in throw Injected.failed })
            XCTFail("Injected save unexpectedly succeeded")
        } catch Injected.failed { }
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 0)
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingReadRecord>()), 0)
        XCTAssertEqual(row.totalDurationMinutes, 79)
        try await TrainingReadCommit.saveAsync(context)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 1)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingSession>()), 1)
        let summary = try XCTUnwrap(fresh.fetch(FetchDescriptor<TrainingReadRecord>()).first?.summary)
        XCTAssertEqual(try JSONDecoder().decode(TrainingRecordSummary.self, from: summary).durationMinutes, 79)
    }

    func testAccountSwitchWhileQueuedDoesNotCreateInEitherOwner() async throws {
        let container = try container(), started = expectation(description: "held")
        let release = DispatchSemaphore(value: 0)
        let suite = "v78-admission-owner-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite); release.signal() }
        let owner = CurrentOwnerContext(defaults: defaults)
        owner.useAccount(userID: "before")
        let context = ModelContext(container); context.autosaveEnabled = false
        let repository = LocalTrainingSessionRepository(context: context, ownerContext: owner)
        let first = Task.detached {
            try await TrainingWriteAdmission.perform(in: container) {
                started.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [started], timeout: 5)
        let pending = Task { try await repository.create(ballType: "chinese8") }
        try await queued(1, in: container)
        owner.useAccount(userID: "after")
        release.signal(); try await first.value
        do { _ = try await pending.value; XCTFail("Stale owner operation succeeded") }
        catch is CancellationError { }
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 0)
    }

    func testReaderRejectsSaveBeforeRevisionPublicationWithoutBlockingMainActor() async throws {
        let container = try container(), context = ModelContext(container)
        context.autosaveEnabled = false
        let row = TrainingSession(ownerKey: "account:v78-fence")
        row.totalDurationMinutes = 3; context.insert(row)
        try context.saveTrainingChanges()
        let id = row.id, owner = row.ownerKey
        let generation = TrainingReadCommit.generation(in: container)
        let worker = await TrainingReadStore.make(container: container)
        let lease = TrainingReadLease(ownerKey: owner)
        _ = try await worker.page(lease: lease, generation: generation)
        let durable = expectation(description: "durable but revision not yet published")
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let writer = Task.detached {
            let context = ModelContext(container); context.autosaveEnabled = false
            let stored = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id })).first)
            stored.totalDurationMinutes = 9
            try TrainingReadCommit.save(context, persist: {
                try $0.save(); durable.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            })
        }
        await fulfillment(of: [durable], timeout: 5)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        XCTAssertTrue(TrainingReadCommit.readStamp(in: container).writing)
        do {
            _ = try await worker.page(lease: lease, generation: generation)
            XCTFail("Unpublished transaction was presented as the old generation")
        } catch TrainingReadStoreSession.Failure.staleContext { }
        release.signal(); try await writer.value
        let page = try await worker.page(lease: lease, generation: TrainingReadCommit.generation(in: container))
        XCTAssertEqual(page.sessions.first?.durationMinutes, 9)
    }

    func testCancellationDoesNotWaitForReadBodyAndDiscardsItsResult() async throws {
        let lease = TrainingReadLease(ownerKey: "account:v78-lease")
        let started = expectation(description: "read started"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let reader = Task.detached {
            try lease.readWhileActive {
                started.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
                return 17
            }
        }
        await fulfillment(of: [started], timeout: 5)
        lease.cancel()
        release.signal()
        do { _ = try await reader.value; XCTFail("Cancelled read returned a value") }
        catch is CancellationError { }
    }
}

@MainActor final class PracticeCheckpointQueueTests: XCTestCase {
    private final class Access: TrainingPracticeWriteAccess {
        var ownerKey = "guest:checkpoint"
        let context: ModelContext
        var trainingWriteContext: ModelContext? { context }
        init(_ container: ModelContainer) { context = ModelContext(container) }
    }
    private func settle(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition() {
            if ContinuousClock.now >= deadline { XCTFail("Checkpoint did not settle"); throw CancellationError() }
            await Task.yield()
        }
    }
    private func occupied(_ body: (ModelContainer, Access, TrainingPracticeWriteQueue, DispatchSemaphore) async throws -> Void) async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let access = Access(container), queue = TrainingPracticeWriteQueue()
        let held = expectation(description: "writer held"), release = DispatchSemaphore(value: 0)
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 10), .success)
            }
        }
        defer { release.signal(); queue.cancel() }
        await fulfillment(of: [held], timeout: 5)
        try await body(container, access, queue, release)
        release.signal(); try await blocker.value
    }
    func testCoalescedDraftDoesNotBlockOrDropUserAction() async throws {
        try await occupied { container, access, queue, release in
            var drafts: [Int] = [], actions = 0
            queue.submit(using: access, blocksInteraction: false, isCurrent: { true }) { drafts.append(1) }
            try await settle { TrainingWriteAdmission.queuedCount(in: container) == 1 }
            XCTAssertFalse(queue.isWaiting)
            queue.submit(using: access, blocksInteraction: false, isCurrent: { true }) { drafts.append(2) }
            queue.submit(using: access, isCurrent: { true }) { actions += 1 }
            try await settle { TrainingWriteAdmission.queuedCount(in: container) == 2 }
            XCTAssertTrue(queue.isWaiting, "Explicit actions still lock until admitted")
            XCTAssertTrue(drafts.isEmpty); XCTAssertEqual(actions, 0)
            release.signal()
            try await settle { !queue.isWaiting && actions == 1 && drafts == [2] }
        }
    }
    func testCancelDiscardsCheckpointAndForegroundAction() async throws {
        try await occupied { container, access, queue, release in
            var calls = 0
            queue.submit(using: access, blocksInteraction: false, isCurrent: { true }) { calls += 1 }
            queue.submit(using: access, isCurrent: { true }) { calls += 1 }
            try await settle { TrainingWriteAdmission.queuedCount(in: container) == 2 }
            queue.cancel()
            try await settle { TrainingWriteAdmission.queuedCount(in: container) == 0 }
            release.signal()
            try await access.withTrainingWriteAccess { XCTAssertEqual(calls, 0) }
            XCTAssertFalse(queue.isWaiting)
        }
    }
    func testCheckpointRejectsChangedOwnerAndStaleGeneration() async throws {
        try await occupied { container, access, queue, release in
            var calls = 0, current = true
            queue.submit(using: access, blocksInteraction: false, isCurrent: { current }) { calls += 1 }
            try await settle { TrainingWriteAdmission.queuedCount(in: container) == 1 }
            current = false
            release.signal()
            try await access.withTrainingWriteAccess { XCTAssertEqual(calls, 0) }
            queue.submit(using: access, blocksInteraction: false, isCurrent: { true }) { calls += 1 }
            access.ownerKey = "guest:changed-before-task"
            try await access.withTrainingWriteAccess { }
            try await settle { TrainingWriteAdmission.queuedCount(in: container) == 0 }
            XCTAssertEqual(calls, 0)
        }
    }
}
