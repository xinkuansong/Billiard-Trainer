import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class V78BankWriteTests: XCTestCase {
    private func eventually(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while !condition() {
            if ContinuousClock.now >= deadline { XCTFail("Practice write did not settle"); throw CancellationError() }
            await Task.yield()
        }
    }

    func testStartAndViewSwitchWaitForDurabilityWithoutChangingQuestionOrQuota() async throws {
        let suite = "v78-bank-write-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15)
        limiter.isPremium = true
        let vm = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo)
        let prepared = try BankQuestionPreparer.prepare(.init(), seed: 31)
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
        XCTAssertFalse(vm.switchTrainingView(to: true)) // Deferred callback has not applied yet.
        XCTAssertFalse(vm.is3D)
        try await eventually { vm.is3D && !vm.isBusy }
        let restored = try XCTUnwrap(repo.resumable(is3D: true))
        XCTAssertEqual(restored.id, record.id)
        XCTAssertEqual(restored.current?.id, record.current?.id)
        XCTAssertEqual(restored.attempts.count, record.attempts.count)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        XCTAssertEqual(vm.record?.id, restored.id)
        vm.ownerChanged()
    }

    func testQueuedStartIsDiscardedAfterOwnerChange() async throws {
        let suite = "v78-bank-cancel-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15); limiter.isPremium = true
        let vm = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo)
        let prepared = try BankQuestionPreparer.prepare(.init(), seed: 31)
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
    func testLeavingPageCancelsQueuedViewSwitchButFlushesLatestDraft() async throws {
        let suite = "v78-bank-leave-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15); limiter.isPremium = true
        let vm = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo)
        vm.start(.init(), prepared: try BankQuestionPreparer.prepare(.init(), seed: 31))
        try await eventually { vm.record != nil && !vm.isBusy }
        let id = try XCTUnwrap(vm.record?.id)
        vm.velocity = 3; vm.nudgeAim(12)
        let input = vm.input, direction = vm.record?.draftDirection
        let held = expectation(description: "background held"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        XCTAssertFalse(vm.switchTrainingView(to: true))
        try await eventually { TrainingWriteAdmission.queuedCount(in: container) == 1 }
        vm.suspendTeachingActivity()
        XCTAssertFalse(vm.is3D)
        release.signal(); try await blocker.value
        try await eventually { !vm.isBusy }
        let restored = try XCTUnwrap(repo.resumable(is3D: false))
        XCTAssertEqual(restored.id, id)
        XCTAssertEqual(restored.draftInput, input)
        XCTAssertEqual(restored.draftDirection, direction)
        XCTAssertEqual(restored.presentation?.current.is3D, false)
        XCTAssertGreaterThan(restored.activeSeconds, 0)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
        vm.ownerChanged()
    }

    func testOwnerIsFrozenAtButtonInvocationBeforeTaskStarts() async throws {
        let suite = "v78-bank-immediate-owner-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15); limiter.isPremium = true
        let vm = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo)
        vm.start(.init(), prepared: try BankQuestionPreparer.prepare(.init(), seed: 31))
        owner.useAccount(userID: "changed-before-scheduled-task")
        // Deliberately do not deliver the view's ownerChanged callback yet.
        try await eventually { !vm.isBusy }
        XCTAssertNil(vm.record)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 0)
        vm.ownerChanged()
    }

    func testClosedPageReleasesSceneBeforeQueuedCheckpointCommits() async throws {
        let suite = "v78-bank-release-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15); limiter.isPremium = true
        var vm: BankPracticeViewModel? = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        weak var released = vm
        vm?.attach(repository: repo)
        vm?.start(.init(), prepared: try BankQuestionPreparer.prepare(.init(), seed: 31))
        try await eventually { vm?.record != nil && vm?.isBusy == false }
        vm?.velocity = 3
        let id = try XCTUnwrap(vm?.record?.id), input = try XCTUnwrap(vm?.input)
        let held = expectation(description: "background held"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        vm?.suspendTeachingActivity(); vm = nil
        XCTAssertNil(released, "A queued checkpoint must retain values, not the page/scene")
        release.signal(); try await blocker.value
        try await eventually { TrainingReadCommit.generation(in: container) >= 2 }
        let restored = try XCTUnwrap(repo.resumable(is3D: false))
        XCTAssertEqual(restored.id, id); XCTAssertEqual(restored.draftInput, input)
        XCTAssertGreaterThan(restored.activeSeconds, 0)
    }


    func testAutosaveWaitKeepsInputsEditableAndPersistsLatestDraft() async throws {
        let suite = "held-draft-bank-write-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        let context = ModelContext(container); context.autosaveEnabled = false
        let repo = LocalBankPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15)
        limiter.isPremium = true
        let vm = BankPracticeViewModel(is3D: false, limiter: limiter, defaults: defaults)
        vm.attach(repository: repo)
        let prepared = try BankQuestionPreparer.prepare(.init(), seed: 31)
        vm.start(.init(), prepared: prepared)
        try await eventually { vm.record != nil && !vm.isBusy }
        try await eventually { vm.canAdjust }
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
        XCTAssertTrue(vm.canAdjust, "An autosave must not disable a held instrument")
        XCTAssertFalse(vm.isBusy)
        vm.velocity = 3.25
        vm.setSpin(0.15, 0.1)
        XCTAssertEqual(vm.velocity, 3.25, accuracy: 0.0001)
        XCTAssertEqual(vm.input.spinX, 0.15, accuracy: 0.001)
        XCTAssertEqual(vm.input.spinY, 0.1, accuracy: 0.001)
        let direction = vm.record?.draftDirection
        vm.nudgeAim(0.2)
        XCTAssertNotEqual(vm.record?.draftDirection, direction)
        let expectedInput = vm.input
        XCTAssertTrue(vm.canAdjust)
        XCTAssertEqual(vm.record?.current?.id, question)
        let before = TrainingReadCommit.generation(in: container)
        release.signal(); try await blocker.value
        try await eventually { TrainingReadCommit.generation(in: container) > before }
        let restored = try XCTUnwrap(repo.resumable(is3D: vm.is3D))
        XCTAssertEqual(restored.draftInput, expectedInput)
        XCTAssertEqual(restored.current?.id, question)
        XCTAssertTrue(restored.attempts.isEmpty)
        XCTAssertEqual(limiter.questionsUsedToday, 0)
    }
}
