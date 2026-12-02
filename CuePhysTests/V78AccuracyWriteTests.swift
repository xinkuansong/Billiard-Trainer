import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class V78AccuracyWriteTests: XCTestCase {
    private func eventually(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition() {
            if ContinuousClock.now >= deadline { XCTFail("Practice write did not settle"); throw CancellationError() }
            await Task.yield()
        }
    }

    func testStartAndViewSwitchWaitForDurabilityWithoutChangingQuestionOrQuota() async throws {
        let suite = "v78-accuracy-write-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15)
        limiter.isPremium = true
        let vm = AccuracyPracticeViewModel(is3D: false, limiter: limiter)
        vm.attach(repository: repo)
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31)
        let held = expectation(description: "background held"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        vm.start(.init(), prepared: prepared)
        vm.start(.init(), prepared: prepared)
        XCTAssertNil(vm.record); XCTAssertTrue(vm.isBusy)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
        release.signal(); try await blocker.value
        try await eventually { vm.record != nil && !vm.isBusy }
        let record = try XCTUnwrap(vm.record)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
        XCTAssertEqual(try repo.resumable(is3D: false)?.id, record.id)
        let before = TablePreferencesStore.shared.snapshot(for: vm.preferencePage).enabled(.view3D)
        let page = vm.preferencePage
        defer { TablePreferencesStore.shared.apply(.view3D, value: before ? 1 : 0, to: page) }
        let initialView = vm.is3D, targetView = !vm.is3D
        XCTAssertFalse(vm.switchTrainingView(to: targetView)) // Deferred callback has not applied yet.
        XCTAssertEqual(vm.is3D, initialView)
        try await eventually { vm.is3D == targetView && !vm.isBusy }
        let restored = try XCTUnwrap(repo.resumable(is3D: targetView))
        XCTAssertEqual(restored.id, record.id)
        XCTAssertEqual(restored.current?.id, record.current?.id)
        XCTAssertEqual(restored.attempts.count, record.attempts.count)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        XCTAssertEqual(vm.record?.id, restored.id)
        vm.ownerChanged()
    }

    func testQueuedStartIsDiscardedAfterOwnerChange() async throws {
        let suite = "v78-accuracy-cancel-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15); limiter.isPremium = true
        let vm = AccuracyPracticeViewModel(is3D: false, limiter: limiter)
        vm.attach(repository: repo)
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31)
        let held = expectation(description: "background held"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        vm.start(.init(), prepared: prepared)
        try await eventually { TrainingWriteAdmission.queuedCount(in: container) == 1 }
        owner.useAccount(userID: "after"); vm.ownerChanged()
        try await eventually { TrainingWriteAdmission.queuedCount(in: container) == 0 }
        release.signal(); try await blocker.value
        XCTAssertNil(vm.record)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), 0)
    }

    func testAutosaveWaitKeepsInputsEditableAndPersistsLatestDraft() async throws {
        let suite = "held-draft-accuracy-write-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15)
        limiter.isPremium = true
        let vm = AccuracyPracticeViewModel(is3D: false, limiter: limiter)
        vm.attach(repository: repo)
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31)
        vm.start(.init(), prepared: prepared)
        try await eventually { vm.record != nil && !vm.isBusy }
        vm.setupScene()
        try await eventually { vm.canAim }
        let question = vm.record?.current?.id
        let held = expectation(description: "storage occupied"), release = DispatchSemaphore(value: 0)
        defer { release.signal(); vm.ownerChanged() }
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 15), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        vm.velocity = 2.5
        // Wait for the real debounce and admission request, not a guessed delay.
        try await eventually { TrainingWriteAdmission.queuedCount(in: container) == 1 }
        XCTAssertTrue(vm.canAim, "An autosave must not disable a held instrument")
        XCTAssertFalse(vm.isBusy)
        vm.velocity = 3.25
        vm.updateSpin(0.15, 0.1)
        XCTAssertEqual(vm.velocity, 3.25, accuracy: 0.0001)
        XCTAssertEqual(vm.tip.x, 0.15, accuracy: 0.001)
        XCTAssertEqual(vm.tip.y, 0.1, accuracy: 0.001)
        let direction = vm.record?.draftDirection
        vm.nudgeAim(0.2)
        XCTAssertNotEqual(vm.record?.draftDirection, direction)
        let expectedVelocity = vm.velocity, expectedTip = vm.tip
        let expectedDirection = vm.record?.draftDirection
        XCTAssertTrue(vm.canAim)
        XCTAssertEqual(vm.record?.current?.id, question)
        let before = TrainingReadCommit.generation(in: container)
        release.signal(); try await blocker.value
        try await eventually { TrainingReadCommit.generation(in: container) > before }
        let restored = try XCTUnwrap(repo.resumable(is3D: vm.is3D))
        XCTAssertEqual(restored.draftVelocity, expectedVelocity)
        XCTAssertEqual(restored.currentTip, expectedTip)
        XCTAssertEqual(restored.draftDirection, expectedDirection)
        XCTAssertEqual(restored.current?.id, question)
        XCTAssertTrue(restored.attempts.isEmpty)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
    }
}
