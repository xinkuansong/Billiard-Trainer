import XCTest
import SwiftData
@testable import CuePhys

@MainActor class V78ReadAvailabilityTests: XCTestCase {
    var container: ModelContainer!, context: ModelContext!
    let owner = "account:v78-availability"
    let now = Date(timeIntervalSince1970: 1_795_900_000)
    var calendar: Calendar { var value = Calendar(identifier: .gregorian); value.timeZone = TimeZone(secondsFromGMT: 0)!; return value }
    func makeTestContainer() throws -> ModelContainer { ModelContainerFactory.makeInMemoryContainer() }
    override func setUpWithError() throws {
        container = try makeTestContainer(); context = ModelContext(container); context.autosaveEnabled = false
    }
    override func tearDown() { context = nil; container = nil }
    @discardableResult func add(_ minutes: Int = 7) -> TrainingSession {
        let row = TrainingSession(ownerKey: owner); row.date = now; row.totalDurationMinutes = minutes
        context.insert(row); return row
    }
    func drain(_ service: TrainingReadService) async throws {
        for _ in 0..<2000 {
            if !service.isPreparing && service.generation == TrainingReadCommit.generation(in: container) { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertFalse(service.isPreparing); XCTAssertFalse(service.preparationFailed)
        XCTAssertEqual(service.generation, TrainingReadCommit.generation(in: container))
    }
    func testEmptyStoreNeedsDiscoveryEvidenceBeforePublishingZero() async throws {
        let store = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        func state() async throws -> TrainingReadStoreSession.Readiness {
            try await store.readiness(lease: lease, generation: TrainingReadCommit.generation(in: container))
        }
        let before = try await state(); XCTAssertFalse(before.training); XCTAssertFalse(before.cognitive)
        let generation = TrainingReadCommit.generation(in: container)
        _ = try await store.step(lease: lease)
        let training = try await state(); XCTAssertTrue(training.training); XCTAssertFalse(training.cognitive)
        XCTAssertGreaterThan(TrainingReadCommit.generation(in: container), generation,
                             "Empty discovery completion must wake pending consumers")
        _ = try await store.step(lease: lease)
        let complete = try await state(); XCTAssertTrue(complete.training); XCTAssertTrue(complete.cognitive)
    }
    func testTrainingReadinessDoesNotWaitForUnrelatedCognitiveDiscovery() async throws {
        add(7); add(11)
        for _ in 0..<90 {
            let answer = AngleTestResult(actualAngle: 30, userAngle: 32, pocketType: "corner", ownerKey: owner)
            answer.sessionId = UUID(); context.insert(answer)
        }
        try context.save() // Legacy store without any summaries.
        let store = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        for _ in 0..<2 { _ = try await store.step(lease: lease, limits: .init(discoveryRows: 2, decodeRows: 2)) }
        let revision = TrainingReadCommit.generation(in: container)
        let ready = try await store.readiness(lease: lease, generation: revision)
        XCTAssertTrue(ready.training); XCTAssertFalse(ready.cognitive)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "v78")
        let month = calendar.dateInterval(of: .month, for: now)!
        let value = try await TrainingAnalyticsRead.monthly(store: store, lease: lease, generation: revision,
                                                           scope: scope, interval: month)
        XCTAssertEqual(value.value.durationMinutes, 18)
    }
    func testPendingTrainingOutsideVisibleMonthCannotProveHistoryComplete() async throws {
        add()
        try context.saveTrainingChanges()
        let store = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        for _ in 0..<3 { _ = try await store.step(lease: lease) }
        let raw = TrainingSession(kind: "bankPractice", ownerKey: owner)
        raw.date = now.addingTimeInterval(-500 * 86400); context.insert(raw)
        try context.saveTrainingChanges()
        let incomplete = try await store.readiness(lease: lease, generation: TrainingReadCommit.generation(in: container))
        XCTAssertFalse(incomplete.training)
        for _ in 0..<3 { _ = try await store.step(lease: lease) }
        let complete = try await store.readiness(lease: lease, generation: TrainingReadCommit.generation(in: container))
        XCTAssertTrue(complete.training, "Unreadable is a terminal v77 classification, not an endless pending state")
        let durable = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(Set(durable.map(\.id)), [raw.id, try XCTUnwrap(durable.first { $0.id != raw.id }).id])
    }
    func testRemoteAppendRetainsVerifiedValueLocalEditInvalidatesBeforeNotificationAndFailureDoesNot() async throws {
        let row = add(); try context.saveTrainingChanges()
        let suite = "v78-read-" + UUID().uuidString
        let owned = UserDefaults(suiteName: suite)!; defer { owned.removePersistentDomain(forName: suite) }
        let ownerContext = CurrentOwnerContext(defaults: owned); ownerContext.setOwnerKey(owner)
        let service = TrainingReadService(container: container, owner: ownerContext, defaults: owned)
        service.setActive(true); defer { service.setActive(false) }; try await drain(service)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "v78")
        let range = calendar.dateInterval(of: .month, for: now)!
        let request = TrainingReadRequest(scope: scope, purpose: .monthlyOverview(start: range.start, end: range.end))
        let page = TrainingAnalyticsPageState()
        guard case .monthly(let first) = await page.load(service: service, request: request) else { return XCTFail("Missing initial complete result") }
        XCTAssertEqual(first.value.durationMinutes, 7)
        service.setActive(false)
        let local = service.currentLocalRevision
        add(11); try TrainingReadCommit.save(context, origin: .remoteRestore)
        XCTAssertEqual(service.currentLocalRevision, local)
        guard case .monthly(let retained) = page.visibleValue(service: service, request: request) else { return XCTFail("Remote append must retain verified snapshot") }
        XCTAssertEqual(retained.value.durationMinutes, 7)
        row.totalDurationMinutes = 99
        enum Injected: Error { case save }
        XCTAssertThrowsError(try TrainingReadCommit.save(context, persist: { _ in throw Injected.save }))
        XCTAssertNotNil(page.visibleValue(service: service, request: request), "Failed save cannot invalidate committed value")
        try context.saveTrainingChanges()
        XCTAssertNil(page.visibleValue(service: service, request: request), "Immediate authoritative check, before main notification")
        _ = await page.load(service: service, request: request); XCTAssertNil(page.value)
        service.setActive(true); try await drain(service)
        guard case .monthly(let updated) = await page.load(service: service, request: request) else { return XCTFail("Missing updated result") }
        XCTAssertEqual(updated.value.durationMinutes, 110)
        let remapped = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "new-map")
        XCTAssertNil(page.visibleValue(service: service, request: .init(scope: remapped, purpose: request.purpose)))
        var zone = calendar; zone.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let rezoned = TrainingReadScope(ownerKey: owner, now: now, calendar: zone, contentVersion: "v78")
        XCTAssertNil(page.visibleValue(service: service, request: .init(scope: rezoned, purpose: request.purpose)))
        ownerContext.setOwnerKey("account:other")
        XCTAssertNil(page.visibleValue(service: service, request: request))
    }

    func testContendedPageRetriesWithoutAnErrorOrBusinessRevisionChange() async throws {
        add(37); try context.saveTrainingChanges()
        let suite = "v78-read-contention-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let ownerContext = CurrentOwnerContext(defaults: defaults); ownerContext.setOwnerKey(owner)
        let service = TrainingReadService(container: container, owner: ownerContext, defaults: defaults)
        service.setActive(true); defer { service.setActive(false) }; try await drain(service)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "contention")
        let range = try XCTUnwrap(calendar.dateInterval(of: .month, for: now))
        let request = TrainingReadRequest(scope: scope, purpose: .monthlyOverview(start: range.start, end: range.end))
        let storedContainer = container!, generation = TrainingReadCommit.generation(in: container)
        let entered = expectation(description: "writer holds a transaction")
        let release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let writer = Task.detached {
            TrainingReadCommit.transaction(in: storedContainer) {
                entered.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 2), .success)
            }
        }
        await fulfillment(of: [entered], timeout: 2)
        let page = TrainingAnalyticsPageState()
        let unavailable = await page.load(service: service, request: request)
        XCTAssertNil(unavailable)
        XCTAssertNil(page.errorMessage, "Ordinary write contention must not become a user error")
        let readiness = service.readinessRevision
        release.signal(); await writer.value
        for _ in 0..<400 {
            if service.readinessRevision > readiness { break }
            try await Task.sleep(for: .milliseconds(5))
        }
        XCTAssertGreaterThan(service.readinessRevision, readiness, "Visible pages must be woken without a new business revision")
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        guard case .monthly(let result) = await page.load(service: service, request: request) else {
            return XCTFail("Read must recover once the writer finishes")
        }
        XCTAssertEqual(result.value.durationMinutes, 37)
        XCTAssertNil(page.errorMessage)
    }
    func testGlobalLegacyFlagCannotHideNewUnassignedAnswers() async throws {
        let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner", ownerKey: owner)
        answer.date = now; context.insert(answer); try context.save()
        let suite = "v78-repair-" + UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!; defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: CognitiveSessionBackfill.completedFlagKey)
        let current = CurrentOwnerContext(defaults: defaults); current.setOwnerKey(owner)
        let service = TrainingReadService(container: container, owner: current, defaults: defaults)
        service.setActive(true); defer { service.setActive(false) }; try await drain(service)
        let reader = ModelContext(container)
        let saved = try XCTUnwrap(reader.fetch(FetchDescriptor<AngleTestResult>()).first)
        let session = try XCTUnwrap(reader.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertEqual(saved.sessionId, session.id); XCTAssertEqual(saved.actualAngle, 30); XCTAssertEqual(saved.userAngle, 31)
        XCTAssertEqual(session.ownerKey, owner); XCTAssertEqual(try reader.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
    }
    func testImportNotificationBurstHasBoundedRefreshDeadline() async throws {
        let suite = "v78-notifications-" + UUID().uuidString
        let owned = UserDefaults(suiteName: suite)!; defer { owned.removePersistentDomain(forName: suite) }
        let current = CurrentOwnerContext(defaults: owned); current.setOwnerKey(owner)
        let service = TrainingReadService(container: container, owner: current, defaults: owned)
        service.setActive(true); defer { service.setActive(false) }; try await drain(service)
        let initial = service.generation, local = service.currentLocalRevision
        var publishedBeforeEnd = false
        for index in 0..<30 {
            TrainingReadCommit.publishDerived(in: container)
            try await Task.sleep(for: .milliseconds(20))
            if index < 25 && service.generation > initial { publishedBeforeEnd = true }
        }
        XCTAssertTrue(publishedBeforeEnd, "New arrivals cannot reset a debounce forever")
        try await drain(service)
        XCTAssertEqual(service.currentLocalRevision, local)
    }

    func testHistoryCannotRenderDeletedRowsBeforeRefreshTaskRuns() async throws {
        let row = add(); try context.saveTrainingChanges()
        let suite = "v78-history-" + UUID().uuidString
        let owned = UserDefaults(suiteName: suite)!; defer { owned.removePersistentDomain(forName: suite) }
        let current = CurrentOwnerContext(defaults: owned); current.setOwnerKey(owner)
        let service = TrainingReadService(container: container, owner: current, defaults: owned)
        service.setActive(true); defer { service.setActive(false) }; try await drain(service)
        let vm = HistoryViewModel(); vm.selectedDate = now; vm.currentMonth = now
        await vm.loadReadCategories()
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: vm.readContentVersion)
        await vm.loadReadMonth(service: service, scope: scope); await vm.loadReadDay(service: service, scope: scope)
        XCTAssertTrue(vm.canRetainMonth(service: service, scope: scope)); XCTAssertTrue(vm.canRetainDay(service: service, scope: scope))
        XCTAssertEqual(vm.readRows.map(\.key.id), [row.id])
        service.setActive(false)
        let remote = add(11); try TrainingReadCommit.save(context, origin: .remoteRestore)
        XCTAssertTrue(vm.canRetainDay(service: service, scope: scope))
        context.deleteTrainingModel(row); try context.saveTrainingChanges()
        XCTAssertFalse(vm.canRetainMonth(service: service, scope: scope))
        XCTAssertFalse(vm.canRetainDay(service: service, scope: scope))
        await vm.loadReadMonth(service: service, scope: scope); await vm.loadReadDay(service: service, scope: scope)
        XCTAssertNil(vm.readMonth); XCTAssertFalse(vm.readDayLoaded); XCTAssertTrue(vm.readRows.isEmpty)
        service.setActive(true); try await drain(service)
        await vm.loadReadMonth(service: service, scope: scope); await vm.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(vm.readRows.map(\.key.id), [remote.id]); XCTAssertTrue(vm.readDayLoaded)
    }

}
