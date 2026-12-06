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

/// Effective timing is exercised through the real page VM and repository, with
/// a process-local elapsed clock independent of record metadata dates.
@MainActor final class AccuracyEffectiveTimeTests: XCTestCase {
    final class Time { var uptime: TimeInterval = 100 }
    enum Injected: Error { case save }
    private var suite = ""
    private var defaults: UserDefaults!
    private var owner: CurrentOwnerContext!
    private var container: ModelContainer!
    private var context: ModelContext!
    private var repo: LocalAccuracyPracticeRepository!
    private var vm: AccuracyPracticeViewModel!
    private var time = Time()
    private var failSave = false

    override func setUpWithError() throws {
        suite = "accuracy-time-" + UUID().uuidString
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        owner = CurrentOwnerContext(defaults: defaults)
        container = ModelContainerFactory.makeInMemoryContainer()
        context = ModelContext(container); context.autosaveEnabled = false
        repo = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in }, persist: { [unowned self] context in
            if failSave { throw Injected.save }
            try context.save()
        })
        time = Time()
        vm = makeVM()
    }
    override func tearDown() {
        vm?.ownerChanged(); vm = nil; repo = nil; context = nil; container = nil; owner = nil
        defaults?.removePersistentDomain(forName: suite); defaults = nil
    }
    private func makeVM() -> AccuracyPracticeViewModel {
        let limiter = AngleUsageLimiter(defaults: defaults, namespace: suite, limit: 15)
        limiter.isPremium = true
        let elapsed = time
        let result = AccuracyPracticeViewModel(is3D: false, limiter: limiter, uptime: { elapsed.uptime })
        result.attach(repository: repo)
        return result
    }
    private func start() async throws {
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31)
        try await repo.withTrainingWriteAccess { vm.start(.init(), prepared: prepared) }
        vm.setupScene()
        XCTAssertEqual(vm.phase, .aiming)
    }
    private func row() throws -> TrainingSession {
        try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == vm.record?.id })
    }
    private func suspend() async throws {
        try await repo.withTrainingWriteAccess { vm.suspendTeachingActivity() }
    }

    func testOvernightResumeAndRepeatedCheckpointsAccumulateOnly180Seconds() async throws {
        try await start()
        time.uptime += 120
        try await suspend()
        try await suspend()
        XCTAssertEqual(try row().totalDurationMinutes, 2)
        time.uptime += 36 * 3600
        vm.resumeTeachingActivity(); vm.resumeTeachingActivity()
        time.uptime += 60
        try await suspend(); try await suspend()
        XCTAssertEqual(try XCTUnwrap(vm.record?.activeSeconds), 180, accuracy: 0.0001)
        XCTAssertEqual(try row().totalDurationMinutes, 3)
        XCTAssertTrue(vm.record?.attempts.isEmpty == true)
        XCTAssertEqual(vm.limiter.questionsUsedToday, 0)
        XCTAssertTrue(HistoryViewModel.assembleAccuracySessions(sessions: [try row()]).records.isEmpty)
    }

    func testShortSegmentsAreSummedBeforeMinuteRounding() async throws {
        try await start()
        for index in 1...3 {
            vm.resumeTeachingActivity()
            time.uptime += 20
            try await suspend()
            XCTAssertEqual(try row().totalDurationMinutes, index == 3 ? 1 : 0)
            time.uptime += 3600
        }
        XCTAssertEqual(vm.record?.activeSeconds, 60)
    }

    func testSettingsLayoutBackgroundViewSwitchFinishAndRestart() async throws {
        try await start()
        time.uptime += 30
        vm.openSettings()
        time.uptime += 3600
        XCTAssertTrue(vm.cancelSettings())
        time.uptime += 30
        try await repo.withTrainingWriteAccess { vm.layoutEditingChanged(true) }
        time.uptime += 3600
        try await repo.withTrainingWriteAccess { vm.applicationActivityChanged(false) }
        vm.layoutEditingChanged(false) // Still background: must not resume.
        time.uptime += 3600
        vm.applicationActivityChanged(true)
        time.uptime += 30
        try await repo.withTrainingWriteAccess { XCTAssertTrue(vm.switchTrainingView(to: !vm.is3D)) }
        time.uptime += 30
        try await repo.withTrainingWriteAccess { vm.finish() }
        XCTAssertEqual(vm.phase, .summary)
        XCTAssertEqual(try row().totalDurationMinutes, 2)
        let previousID = try XCTUnwrap(vm.record?.id)
        time.uptime += 36 * 3600
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 32)
        try await repo.withTrainingWriteAccess { vm.start(.init(), prepared: prepared) }
        XCTAssertNotEqual(vm.record?.id, previousID)
        XCTAssertEqual(vm.record?.activeSeconds, 0)
        time.uptime += 60
        try await suspend()
        XCTAssertEqual(try row().totalDurationMinutes, 1)
        let previous = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == previousID })
        XCTAssertEqual(previous.totalDurationMinutes, 2)
    }

    func testFailedCheckpointThenRetryDoesNotLoseOrDoubleElapsedTime() async throws {
        try await start()
        time.uptime += 120; failSave = true
        try await suspend()
        XCTAssertEqual(try row().totalDurationMinutes, 0, "Failed transaction keeps its durable baseline")
        XCTAssertEqual(vm.record?.activeSeconds, 120)
        time.uptime += 3600; failSave = false
        try await suspend(); try await suspend()
        XCTAssertEqual(try row().totalDurationMinutes, 2)
        vm.resumeTeachingActivity(); time.uptime += 60
        try await repo.withTrainingWriteAccess { vm.finish() }
        XCTAssertEqual(try row().totalDurationMinutes, 3)
    }

    func testRelaunchRestoresAccumulatedTimeWithoutAnOldRunningOrigin() async throws {
        try await start(); time.uptime += 120; try await suspend()
        let id = vm.record?.id
        vm.ownerChanged(); vm = nil
        time.uptime = 5 // A fresh process clock cannot be compared with the old one.
        vm = makeVM(); vm.setupScene()
        XCTAssertEqual(vm.record?.id, id)
        time.uptime += 60; try await suspend()
        XCTAssertEqual(try row().totalDurationMinutes, 3)
        XCTAssertEqual(vm.record?.activeSeconds, 180)
    }

    func testLegacy2085MinuteBaselineIsFrozenAcrossBrowseFinishAndRepeatedSave() async throws {
        try await start()
        let session = try row()
        var json = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(session.sourcePayloadSnapshot)) as? [String: Any])
        json.removeValue(forKey: "activeSeconds"); json.removeValue(forKey: "legacyDurationMinutes")
        let oldBytes = try JSONSerialization.data(withJSONObject: json)
        session.sourcePayloadSnapshot = oldBytes; session.totalDurationMinutes = 2085
        try context.saveTrainingChanges()
        vm.ownerChanged(); vm = makeVM()
        XCTAssertEqual(vm.record?.legacyDurationMinutes, 2085)
        XCTAssertEqual(vm.record?.activeSeconds, 0)
        XCTAssertEqual(session.sourcePayloadSnapshot, oldBytes, "Browsing must not rewrite history")
        vm.setupScene(); time.uptime += 120
        try await suspend(); time.uptime += 36 * 3600
        try await repo.withTrainingWriteAccess { vm.finish() }
        XCTAssertEqual(session.totalDurationMinutes, 2087)
        try repo.save(try XCTUnwrap(vm.record)); try repo.save(try XCTUnwrap(vm.record))
        XCTAssertEqual(session.totalDurationMinutes, 2087)
        var old = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: oldBytes)
        old.updatedAt = Date().addingTimeInterval(365 * 86400)
        try repo.save(old)
        XCTAssertEqual(session.totalDurationMinutes, 2087, "An old snapshot cannot repeatedly add the baseline")
    }

    func testWallClockMetadataAndOwnerChangesCannotInflateTime() async throws {
        try await start(); time.uptime += 120; try await suspend()
        var record = try XCTUnwrap(vm.record)
        for offset in [-365.0 * 86400, 365.0 * 86400] {
            record.updatedAt = record.startedAt.addingTimeInterval(offset)
            try repo.save(record)
            XCTAssertEqual(try row().totalDurationMinutes, 2)
        }
        owner.useAccount(userID: "another-timing-owner")
        vm.resumeTeachingActivity(); time.uptime += 3600
        try await suspend()
        XCTAssertEqual(try row().totalDurationMinutes, 2)
        vm.ownerChanged()
        XCTAssertNil(vm.record)
    }

    func testQueuedExitCheckpointPreservesElapsedTimeAndLatestInput() async throws {
        try await start()
        let held = expectation(description: "writer held")
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let store = try XCTUnwrap(container)
        let blocker = Task.detached {
            try await TrainingWriteAdmission.perform(in: store, priority: .background) {
                held.fulfill(); XCTAssertEqual(release.wait(timeout: .now() + 15), .success)
            }
        }
        await fulfillment(of: [held], timeout: 5)
        time.uptime += 120
        vm.velocity = 3.25
        vm.suspendTeachingActivity()
        XCTAssertEqual(vm.record?.activeSeconds, 120)
        time.uptime += 36 * 3600
        release.signal(); try await blocker.value
        let deadline = ContinuousClock.now.advanced(by: .seconds(5))
        while try row().totalDurationMinutes != 2 {
            if ContinuousClock.now >= deadline { XCTFail("Exit checkpoint did not commit"); throw CancellationError() }
            await Task.yield()
        }
        let restored = try XCTUnwrap(repo.resumable(is3D: vm.is3D))
        XCTAssertEqual(restored.activeSeconds, 120)
        XCTAssertEqual(restored.draftVelocity, 3.25)
        vm.resumeTeachingActivity(); time.uptime += 60
        try await suspend()
        XCTAssertEqual(try row().totalDurationMinutes, 3)
    }

    func testAnsweredPracticeAndUploadIntentCommitTogetherAndRollbackTogether() async throws {
        try await start()
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<SyncPendingItem>()), 0, "Drafts stay local")
        var record = try XCTUnwrap(vm.record)
        let attempt = try record.freezeAttempt()
        var shot = ShotPrediction(); shot.termination = .settled
        _ = record.accept(.init(prediction: shot, pocketIndex: 0), attemptID: attempt.id)
        failSave = true
        XCTAssertThrowsError(try repo.save(record))
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        failSave = false
        var intentsAtCommit = 0
        let atomic = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in }, persist: { context in
            intentsAtCommit = try context.fetchCount(FetchDescriptor<SyncPendingItem>())
            try context.save()
        })
        try atomic.save(record)
        XCTAssertEqual(intentsAtCommit, 1, "The intent must exist BEFORE the same durable save")
        let reader = ModelContext(container)
        XCTAssertEqual(try reader.fetchCount(FetchDescriptor<SyncPendingItem>()), 1)
        XCTAssertEqual(try reader.fetch(FetchDescriptor<SyncPendingItem>()).first?.entityId, record.id)
    }

    func testSQLiteReopenDTOAndFreshRestorePreserveEffectiveSecondsAndSummary() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("accuracy-time-disk-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("training.store")
        let schema = Schema(versionedSchema: QiuJiSchemaV7.self)
        let key = owner.ownerKey
        let prepared = try AccuracyPreparedRound.prepare(.init(), excluding: [], seed: 31)
        func writeDisk() throws -> UUID {
            let disk = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let context = ModelContext(disk); context.autosaveEnabled = false
            let repository = LocalAccuracyPracticeRepository(context: context, owner: owner, enqueue: { _, _ in })
            var record = try AccuracyPracticeRecord(ownerKey: key, is3D: false, configuration: .init(), bankFingerprint: prepared.fingerprint, questions: prepared.questions)
            record.activeSeconds = 181.25
            let attempt = try record.freezeAttempt()
            var shot = ShotPrediction(); shot.termination = .settled
            _ = record.accept(.init(prediction: shot, pocketIndex: 0), attemptID: attempt.id)
            try repository.save(record)
            return record.id
        }
        let id = try writeDisk()
        let reopened = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let reopenedContext = ModelContext(reopened)
        let source = try XCTUnwrap(reopenedContext.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(source.id, id); XCTAssertEqual(source.totalDurationMinutes, 3)
        let dto = try JSONDecoder().decode(TrainingSessionDTO.self, from: JSONEncoder().encode(TrainingSessionDTO(from: source)))
        let restoredContainer = ModelContainerFactory.makeInMemoryContainer()
        let worker = await SyncRestoreWorker.make(container: restoredContainer)
        let result = try await worker.sessions([SyncedRecord(payload: dto, updatedAt: Date())][...], limits: .init(),
            lease: TrainingReadLease(ownerKey: key), authorize: {}, persist: { try $0.save() })
        XCTAssertEqual(result.inserted, 1)
        let reader = ModelContext(restoredContainer)
        let restored = try XCTUnwrap(reader.fetch(FetchDescriptor<TrainingSession>()).first)
        let payload = try JSONDecoder().decode(AccuracyPracticeRecord.self, from: XCTUnwrap(restored.sourcePayloadSnapshot))
        XCTAssertEqual(payload.activeSeconds, 181.25)
        XCTAssertEqual(restored.totalDurationMinutes, 3)
        // Restore intentionally saves pending projections. Use the production
        // bounded reader to build them before asserting the published summary.
        let readStore = await TrainingReadStore.make(container: restoredContainer)
        let lease = TrainingReadLease(ownerKey: key)
        var complete = false
        for _ in 0..<10 {
            if try await readStore.step(lease: lease).complete { complete = true; break }
        }
        XCTAssertTrue(complete)
        let page = try await readStore.page(lease: lease,
            generation: TrainingReadCommit.generation(in: restoredContainer))
        XCTAssertEqual(page.sessions.count, 1)
        XCTAssertEqual(page.sessions.first?.durationMinutes, 3)
    }
}
