import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class V78SpatialWriteTests: XCTestCase {
    private func settle(_ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now.advanced(by: .seconds(10))
        while !condition() {
            if ContinuousClock.now >= deadline { XCTFail("Spatial write did not settle"); throw CancellationError() }
            await Task.yield()
        }
    }

    func testBothModesWaitBeforeStartAndDiscardQueuedOldOwnerAction() async throws {
        let originalOwner = CurrentOwnerContext.shared.ownerKey
        defer { CurrentOwnerContext.shared.setOwnerKey(originalOwner) }
        for mode in SpatialQuizMode.allCases {
            let suite = "v78-spatial-write-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            let owner = "guest:" + suite
            CurrentOwnerContext.shared.setOwnerKey(owner)
            let container = ModelContainerFactory.makeInMemoryContainer()
            let context = ModelContext(container); context.autosaveEnabled = false
            SyncQueueManager.shared.configure(context: context)
            let limiter = AngleUsageLimiter(defaults: defaults, namespace: mode.kind, limit: 15); limiter.isPremium = true
            let vm = SpatialQuizViewModel(mode: mode, limiter: limiter, settingsDefaults: defaults)
            vm.attach(context: context)
            try await settle { !vm.loading }
            let held = expectation(description: "background held"), release = DispatchSemaphore(value: 0)
            defer { release.signal() }
            let blocker = Task.detached {
                try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                    held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
                }
            }
            await fulfillment(of: [held], timeout: 5)
            vm.start(.init()); vm.start(.init())
            XCTAssertTrue(vm.busy); XCTAssertNil(vm.record)
            XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
            release.signal(); try await blocker.value
            try await settle { vm.record != nil && !vm.busy }
            let id = try XCTUnwrap(vm.record?.id)
            XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
            XCTAssertEqual(vm.record?.firstAnswers.count, 0); XCTAssertEqual(limiter.questionsUsedToday, 0)
            // The request retains its button-time owner even before the task runs.
            vm.start(.init())
            CurrentOwnerContext.shared.setOwnerKey("guest:changed-" + suite)
            try await settle { !vm.busy }
            XCTAssertEqual(vm.record?.id, id)
            XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingSession>()), 1)
            XCTAssertEqual(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first?.ownerKey, owner)
            vm.ownerChanged()
        }
    }

    func testBothModesAutosaveWaitKeepsAllInputsEditableAndSavesLatest() async throws {
        let originalOwner = CurrentOwnerContext.shared.ownerKey
        defer { CurrentOwnerContext.shared.setOwnerKey(originalOwner) }
        for mode in SpatialQuizMode.allCases {
            let suite = "held-spatial-" + UUID().uuidString
            let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
            defer { defaults.removePersistentDomain(forName: suite) }
            CurrentOwnerContext.shared.setOwnerKey("guest:" + suite)
            let container = ModelContainerFactory.makeInMemoryContainer()
            let context = ModelContext(container); context.autosaveEnabled = false
            SyncQueueManager.shared.configure(context: context)
            let limiter = AngleUsageLimiter(defaults: defaults, namespace: mode.kind, limit: 15)
            limiter.isPremium = true
            let vm = SpatialQuizViewModel(mode: mode, limiter: limiter, settingsDefaults: defaults)
            vm.attach(context: context)
            try await settle { !vm.loading }
            vm.start(.init())
            try await settle { vm.record != nil && !vm.busy }
            vm.setupScene()
            try await settle { vm.canAdjust }
            let question = vm.record?.current.id
            let held = expectation(description: "storage occupied"), release = DispatchSemaphore(value: 0)
            defer { release.signal(); vm.suspendTeachingActivity() }
            let blocker = Task.detached {
                try await TrainingWriteAdmission.perform(in: container, priority: .background) {
                    held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 15), .success)
                }
            }
            await fulfillment(of: [held], timeout: 5)
            vm.updateInput { $0.speed = 2.5 }
            try await settle { TrainingWriteAdmission.queuedCount(in: container) == 1 }
            XCTAssertTrue(vm.canAdjust); XCTAssertFalse(vm.busy)
            let oldYaw = vm.input.yaw
            vm.nudgeAim(0.2); vm.setSpin(0.15, 0.1)
            vm.updateInput { $0.speed = 3.25; $0.elevation = 40 }
            XCTAssertNotEqual(vm.input.yaw, oldYaw)
            XCTAssertEqual(vm.input.spinX, 0.15, accuracy: 0.001)
            XCTAssertEqual(vm.input.spinY, 0.1, accuracy: 0.001)
            XCTAssertEqual(vm.input.speed, 3.25)
            XCTAssertEqual(vm.input.preferredElevation ?? vm.input.elevation, 40)
            let expected = vm.input, before = TrainingReadCommit.generation(in: container)
            release.signal(); try await blocker.value
            try await settle { TrainingReadCommit.generation(in: container) > before }
            let repo = LocalSpatialQuizRepository(context: ModelContext(container), enqueue: { _, _ in })
            let restored = try XCTUnwrap(repo.resumable(mode: mode))
            XCTAssertEqual(restored.draft, expected)
            XCTAssertEqual(restored.current.id, question)
            XCTAssertTrue(restored.firstAnswers.isEmpty)
            XCTAssertEqual(limiter.questionsUsedToday, 0)
        }
    }
}
