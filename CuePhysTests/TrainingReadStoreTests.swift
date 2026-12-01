import XCTest
import SwiftData
@testable import CuePhys

@MainActor class TrainingReadStoreTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private let owner = "account:v76-background"
    func makeTestContainer() throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }
    override func setUpWithError() throws {
        container = try makeTestContainer()
        context = ModelContext(container); context.autosaveEnabled = false
    }
    override func tearDown() { context = nil; container = nil }
    private func add(_ kind: String = "drill", minutes: Int = 7) -> TrainingSession {
        let row = TrainingSession(kind: kind, ownerKey: owner)
        row.totalDurationMinutes = minutes; context.insert(row); return row
    }
    private func candidate(_ id: UUID) throws -> TrainingReadStore.Candidate {
        let fresh = ModelContext(container)
        let row = try XCTUnwrap(fresh.fetch(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.sourceID == id })).first)
        return .init(entity: row.sourceEntity, key: .init(ownerKey: row.ownerKey, id: id), revision: row.sourceRevision)
    }
    private func drain(_ worker: TrainingReadStore, lease: TrainingReadLease,
                       limit: Int = 7) async throws -> [TrainingReadStore.Progress] {
        var reports: [TrainingReadStore.Progress] = []
        for _ in 0..<100 {
            let report = try await worker.step(lease: lease, limits: .init(discoveryRows: limit, decodeRows: limit))
            reports.append(report)
            XCTAssertTrue(report.offMainThread)
            XCTAssertLessThanOrEqual(report.discovered, limit); XCTAssertLessThanOrEqual(report.decoded, limit)
            if report.complete { return reports }
            await Task.yield()
        }
        XCTFail("Backfill did not converge"); return reports
    }

    func testReadYieldsToBriefCommitWithoutChangingRevisionOrReturningEmptyData() async throws {
        let row = add(minutes: 37); try context.saveTrainingChanges()
        let storedContainer = container!, id = row.id
        let lease = TrainingReadLease(ownerKey: owner)
        let worker = await TrainingReadStore.make(container: storedContainer)
        let revision = TrainingReadCommit.generation(in: storedContainer)
        _ = try await worker.page(lease: lease, generation: revision)
        let entered = expectation(description: "bounded maintenance commit entered")
        let writer = Task.detached {
            TrainingReadCommit.transaction(in: storedContainer) {
                XCTAssertFalse(Thread.isMainThread)
                entered.fulfill()
                // Inject a short occupied transaction with unchanged business
                // generation, as with replay maintenance. This is not a UI wait.
                Thread.sleep(forTimeInterval: 0.025)
            }
        }
        await fulfillment(of: [entered], timeout: 2)
        let page = try await worker.page(lease: lease, generation: revision)
        await writer.value
        XCTAssertEqual(page.sessions.map(\.key.id), [id])
        XCTAssertEqual(page.sessions.first?.durationMinutes, 37)
        XCTAssertEqual(TrainingReadCommit.generation(in: storedContainer), revision)
    }

    func testLegacyDiscoveryResumesAndSecondReaderDoesNotDecodeAgain() async throws {
        for index in 0..<31 { let row = add(minutes: index); row.date = Date(timeIntervalSince1970: Double(index)) }
        try context.save() // Frozen legacy store: intentionally no summaries.
        let lease = TrainingReadLease(ownerKey: owner)
        let worker = await TrainingReadStore.make(container: container)
        let first = try await worker.step(lease: lease, limits: .init(discoveryRows: 5, decodeRows: 3))
        XCTAssertEqual(first.discovered, 5); XCTAssertEqual(first.decoded, 3)
        lease.cancel()
        let resumed = await TrainingReadStore.make(container: container)
        let nextLease = TrainingReadLease(ownerKey: owner)
        let reports = try await drain(resumed, lease: nextLease)
        XCTAssertEqual(reports.reduce(first.decoded) { $0 + $1.decoded }, 31)
        let another = await TrainingReadStore.make(container: container)
        let repeatReport = try await another.step(lease: nextLease)
        XCTAssertTrue(repeatReport.complete); XCTAssertEqual(repeatReport.discovered, 0); XCTAssertEqual(repeatReport.decoded, 0)
        let generation = TrainingReadCommit.generation(in: container)
        var after = "", all: [TrainingRecordSummary] = []
        repeat {
            let page = try await another.page(lease: nextLease, after: after, generation: generation, limit: 4)
            XCTAssertLessThanOrEqual(page.rowsRead, 4)
            all += page.sessions
            guard let next = page.nextKey else { break }; after = next
        } while true
        XCTAssertEqual(Set(all.map(\.key)).count, 31)
        XCTAssertEqual(all.reduce(0) { $0 + $1.durationMinutes }, (0..<31).reduce(0,+))
    }

    func testLateResultsCannotOverwriteEditOrResurrectDeletion() async throws {
        let row = add(); try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let work = try await worker.capture(candidate(row.id), lease: lease)
        let built = try await worker.build(XCTUnwrap(work), lease: lease)
        row.totalDurationMinutes = 93; try context.saveTrainingChanges()
        let acceptedEdit = try await worker.publish([built], lease: lease)
        XCTAssertEqual(acceptedEdit, 0)
        let page = try await worker.page(lease: lease, generation: TrainingReadCommit.generation(in: container))
        XCTAssertEqual(page.sessions.first?.durationMinutes, 93)
        let newer = try await worker.capture(candidate(row.id), lease: lease)
        let newerBuilt = try await worker.build(XCTUnwrap(newer), lease: lease)
        context.deleteTrainingModel(row); try context.saveTrainingChanges()
        let acceptedDelete = try await worker.publish([newerBuilt], lease: lease)
        XCTAssertEqual(acceptedDelete, 0)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<TrainingReadRecord>()), 0)
    }

    func testBatchedPublicationSeparatesEntitiesAndRollsBackAllChunks() async throws {
        let sessions = (0..<160).map { add(minutes: $0) }
        let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner",
                                     sessionId: sessions[0].id, ownerKey: owner)
        answer.id = sessions[0].id // The same business UUID in another entity is legal.
        context.insert(answer)
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let frozen = try ModelContext(container).fetch(FetchDescriptor<TrainingReadRecord>())
        var values: [TrainingReadStore.Built] = []
        for row in frozen {
            let key = TrainingReadStore.Candidate(entity: row.sourceEntity,
                key: .init(ownerKey: owner, id: row.sourceID), revision: row.sourceRevision)
            let work = try await worker.capture(key, lease: lease)
            values.append(try await worker.build(XCTUnwrap(work), lease: lease))
        }
        let foreign = try XCTUnwrap(values.first)
        values.append(.init(candidate: .init(entity: foreign.candidate.entity,
            key: .init(ownerKey: "account:foreign", id: foreign.candidate.key.id), revision: foreign.candidate.revision),
            state: foreign.state, data: foreign.data, historyDay: foreign.historyDay, historySort: foreign.historySort))
        sessions[0].totalDurationMinutes = 93
        let deletedID = sessions[1].id
        context.deleteTrainingModel(sessions[1])
        try context.saveTrainingChanges()
        func snapshot() throws -> [String: Data] {
            Dictionary(uniqueKeysWithValues: try ModelContext(container).fetch(FetchDescriptor<TrainingReadRecord>())
                .map { ($0.key, $0.summary ?? Data()) })
        }
        let before = try snapshot(), generation = TrainingReadCommit.generation(in: container)
        do {
            _ = try await worker.publish(values, lease: lease, persist: { _ in throw CocoaError(.fileWriteOutOfSpace) })
            XCTFail("Expected the complete multi-chunk transaction to fail")
        } catch { XCTAssertEqual((error as NSError).code, CocoaError.fileWriteOutOfSpace.rawValue) }
        XCTAssertEqual(try snapshot(), before)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        let accepted = try await worker.publish(values, lease: lease)
        XCTAssertEqual(accepted, 159) // 158 untouched sessions plus the same-ID answer.
        let current = TrainingReadCommit.generation(in: container)
        XCTAssertEqual(current, generation + 1)
        var after = "", rows: [TrainingRecordSummary] = [], answers: [TrainingCognitiveAnswer] = []
        repeat {
            let page = try await worker.page(lease: lease, after: after, generation: current)
            rows += page.sessions; answers += page.answers
            guard let next = page.nextKey else { break }; after = next
        } while true
        XCTAssertEqual(rows.count, 159)
        XCTAssertFalse(rows.contains { $0.key.id == deletedID })
        XCTAssertEqual(rows.first { $0.key.id == sessions[0].id }?.durationMinutes, 93)
        XCTAssertEqual(answers.count, 1)
        XCTAssertEqual(answers.first?.key.id, sessions[0].id)
        XCTAssertEqual(answers.first?.measurementError, 1)
        // Successful publication may reorder JSON object keys. Compare every
        // derived field canonically; the failed save above still requires exact bytes.
        func canonical(_ values: [String: Data]) throws -> [String: Data] {
            try values.mapValues {
                try JSONSerialization.data(withJSONObject: JSONSerialization.jsonObject(with: $0), options: [.sortedKeys])
            }
        }
        XCTAssertEqual(try canonical(snapshot()), try canonical(before))
    }

    func testEntityKeyBoundsIncludeExtremeUUIDsAndUnicodeOwner() async throws {
        let unicodeOwner = "account:测:~100"
        let ids = [UUID(uuidString: "00000000-0000-0000-0000-000000000000")!,
                   UUID(uuidString: "FFFFFFFF-FFFF-FFFF-FFFF-FFFFFFFFFFFF")!]
        for id in ids {
            let row = TrainingSession(ownerKey: unicodeOwner); row.id = id
            context.insert(row)
            let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner", ownerKey: unicodeOwner)
            answer.id = id; context.insert(answer)
            let foreign = TrainingSession(ownerKey: unicodeOwner + "x"); foreign.id = id; context.insert(foreign)
        }
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: unicodeOwner)
        let generation = TrainingReadCommit.generation(in: container)
        for entity in ["TrainingSession", "AngleTestResult"] {
            var after = "", seen: [UUID] = []
            repeat {
                let page = try await worker.page(lease: lease, after: after, generation: generation, limit: 1, entity: entity)
                seen += page.sessions.map { $0.key.id } + page.answers.map { $0.key.id }
                XCTAssertTrue(page.sessions.allSatisfy { $0.key.ownerKey == unicodeOwner })
                XCTAssertTrue(page.answers.allSatisfy { $0.key.ownerKey == unicodeOwner })
                guard let next = page.nextKey else { break }; after = next
            } while true
            XCTAssertEqual(seen, ids)
        }
    }

    func testOwnerTransferRemovesOldProjectionAndRejectsOldWorker() async throws {
        let row = add(); try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let input = try await worker.capture(candidate(row.id), lease: lease)
        let built = try await worker.build(XCTUnwrap(input), lease: lease)
        let target = "guest:v76-destination"
        let result = try OwnerTransferService(context: context).transfer(from: owner, to: target)
        XCTAssertEqual(result.sessions, 1)
        let accepted = try await worker.publish([built], lease: lease)
        XCTAssertEqual(accepted, 0)
        let fresh = ModelContext(container), oldOwner = owner
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.ownerKey == oldOwner })), 0)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.ownerKey == target })), 1)
        XCTAssertEqual(try OwnerTransferService(context: context).transfer(from: owner, to: target).total, 0)
    }

    func testCancelledOwnerLeaseCannotPublishAndNewOwnerCanRead() async throws {
        let row = add(); try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let input = try await worker.capture(candidate(row.id), lease: lease)
        let built = try await worker.build(XCTUnwrap(input), lease: lease)
        let before = TrainingReadCommit.generation(in: container)
        lease.cancel()
        do { _ = try await worker.publish([built], lease: lease); XCTFail("Cancelled publication accepted") }
        catch is CancellationError { }
        XCTAssertEqual(TrainingReadCommit.generation(in: container), before)
        let other = TrainingReadLease(ownerKey: "account:other")
        let page = try await worker.page(lease: other, generation: before)
        XCTAssertTrue(page.sessions.isEmpty)
    }

    func testFailedDerivedSaveKeepsPendingAndRetriesWithoutSourceMutation() async throws {
        let row = add("jumpPractice"); let payload = Data([0xff, 0x11, 0x00]); row.sourcePayloadSnapshot = payload
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let input = try await worker.capture(candidate(row.id), lease: lease)
        let built = try await worker.build(XCTUnwrap(input), lease: lease)
        let before = TrainingReadCommit.generation(in: container)
        do {
            _ = try await worker.publish([built], lease: lease, persist: { _ in throw CocoaError(.fileWriteOutOfSpace) })
            XCTFail("Injected failure ignored")
        } catch { XCTAssertEqual((error as NSError).code, CocoaError.fileWriteOutOfSpace.rawValue) }
        XCTAssertEqual(TrainingReadCommit.generation(in: container), before)
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TrainingReadRecord>()).first?.state, "pending")
        let accepted = try await worker.publish([built], lease: lease)
        XCTAssertEqual(accepted, 1)
        let page = try await worker.page(lease: lease, generation: TrainingReadCommit.generation(in: container))
        XCTAssertEqual(page.sessions.first?.state, .unreadable)
        XCTAssertEqual(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first?.sourcePayloadSnapshot, payload)
    }

    func testAccountCancellationDoesNotWaitForAlreadyAuthorizedSQLiteCommit() async throws {
        let row = add("jumpPractice"); row.sourcePayloadSnapshot = Data([0xff])
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let input = try await worker.capture(candidate(row.id), lease: lease)
        let built = try await worker.build(XCTUnwrap(input), lease: lease)
        let started = expectation(description: "SQLite commit entered"), release = DispatchSemaphore(value: 0)
        defer { release.signal() }
        let writer = Task {
            try await worker.publish([built], lease: lease, persist: { context in
                started.fulfill()
                XCTAssertEqual(release.wait(timeout: .now() + 5), .success)
                try context.save()
            })
        }
        await fulfillment(of: [started], timeout: 5)
        lease.cancel() // Must return before releasing SQLite on the worker actor.
        release.signal()
        _ = try await writer.value
        do {
            _ = try await worker.page(lease: lease, generation: TrainingReadCommit.generation(in: container))
            XCTFail("A revoked owner lease must never publish its completed result")
        } catch is CancellationError { }
        let rows = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.count, 1); XCTAssertEqual(rows.first?.ownerKey, owner)
        XCTAssertEqual(rows.first?.sourcePayloadSnapshot, Data([0xff]))
    }

    func testKeysetPaginationRejectsSameCountEdits() async throws {
        for _ in 0..<9 { _ = add() }; try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let generation = TrainingReadCommit.generation(in: container)
        let page = try await worker.page(lease: lease, generation: generation, limit: 3)
        XCTAssertEqual(page.sessions.count, 3)
        let source = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>()).first)
        source.totalDurationMinutes = 88; try context.saveTrainingChanges()
        do { _ = try await worker.page(lease: lease, after: XCTUnwrap(page.nextKey), generation: generation, limit: 3); XCTFail("Mixed generations") }
        catch TrainingReadCache<String, Int>.Failure.staleRevision { }
    }

    func testVisibleRangeIsDiscoveredBeforeOlderHistory() async throws {
        for i in 0..<20 { let row = add(); row.date = Date(timeIntervalSince1970: Double(i) * 86400) }
        try context.save()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let range = DateInterval(start: Date(timeIntervalSince1970: 18 * 86400), end: Date(timeIntervalSince1970: 20 * 86400))
        let report = try await worker.step(lease: lease, preferredRange: range,
            limits: .init(discoveryRows: 4, decodeRows: 4))
        XCTAssertEqual(report.discovered, 2); XCTAssertEqual(report.decoded, 2)
        let page = try await worker.page(lease: lease, generation: TrainingReadCommit.generation(in: container))
        XCTAssertEqual(page.sessions.count, 2)
        XCTAssertTrue(page.sessions.allSatisfy { range.contains($0.sourceDate) })
    }

    func testOversizedPayloadRunsAloneAndQueuedReadsSurviveCancellation() async throws {
        let small = add("jumpPractice")
        small.date = Date(timeIntervalSince1970: 200)
        small.sourcePayloadSnapshot = Data([0xff, 0xff, 0xff])
        let large = add("jumpPractice")
        large.date = Date(timeIntervalSince1970: 100)
        large.sourcePayloadSnapshot = Data(repeating: 0xff, count: 5)
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let first = try await worker.step(lease: lease, limits: .init(payloadBytes: 4))
        XCTAssertEqual(first.decoded, 1); XCTAssertEqual(first.payloadBytes, 3)
        let second = try await worker.step(lease: lease, limits: .init(payloadBytes: 4))
        XCTAssertEqual(second.decoded, 1); XCTAssertEqual(second.payloadBytes, 5)
        let generation = TrainingReadCommit.generation(in: container)
        let requests = (0..<8).map { _ in Task {
            try await worker.page(lease: lease, generation: generation)
        } }
        requests[0].cancel()
        for request in requests.dropFirst() {
            let page = try await request.value
            XCTAssertEqual(page.sessions.count, 2)
            XCTAssertTrue(page.sessions.allSatisfy { $0.state == .unreadable })
        }
        do { _ = try await requests[0].value }
        catch is CancellationError { }
        await worker.releaseCachedModels()
        let page = try await worker.page(lease: lease, generation: generation)
        XCTAssertEqual(page.sessions.count, 2)
    }
    func testLegacyCognitiveRepairPreservesGroupingAcrossBatchesAndOwners() async throws {
        let base = Date(timeIntervalSince1970: 100000)
        for (index, minute) in [0, 10, 20, 80].enumerated() {
            let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner", ownerKey: owner)
            answer.date = base.addingTimeInterval(Double(minute) * 60)
            answer.quizType = "cutAngle"; context.insert(answer)
            if index == 1 {
                let other = AngleTestResult(actualAngle: 20, userAngle: 23, pocketType: "corner", ownerKey: "guest:other")
                other.date = answer.date; other.quizType = answer.quizType; context.insert(other)
            }
        }
        try context.save()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let first = try await worker.repairLegacyCognitiveBatch(lease: lease, limit: 2)
        XCTAssertEqual(first, 2)
        lease.cancel()
        let resumed = await TrainingReadStore.make(container: container), next = TrainingReadLease(ownerKey: owner)
        while try await resumed.repairLegacyCognitiveBatch(lease: next, limit: 2) > 0 { await Task.yield() }
        let fresh = ModelContext(container)
        let sessions = try fresh.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(sessions.count, 3)
        XCTAssertEqual(sessions.filter { $0.ownerKey == owner }.map(\.totalDurationMinutes).sorted(), [1,20])
        let answers = try fresh.fetch(FetchDescriptor<AngleTestResult>())
        XCTAssertTrue(answers.allSatisfy { $0.sessionId != nil })
        for answer in answers { XCTAssertEqual(sessions.first { $0.id == answer.sessionId }?.ownerKey, answer.ownerKey) }
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        let repeatCount = try await resumed.repairLegacyCognitiveBatch(lease: next)
        XCTAssertEqual(repeatCount, 0)
    }

    func testServiceCancelsAccountAndBackgroundAccessSynchronously() async throws {
        let suite = "v76-service-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: CognitiveSessionBackfill.completedFlagKey)
        let ownerContext = CurrentOwnerContext(defaults: defaults); ownerContext.setOwnerKey(owner)
        let service = TrainingReadService(container: container, owner: ownerContext, defaults: defaults)
        service.setActive(true)
        let old = try await service.access(ownerKey: owner)
        let memory = service.memoryRevision
        let currentGeneration = TrainingReadCommit.generation(in: container)
        try service.validateOverviewPublication(ownerKey: owner, generation: currentGeneration, memoryRevision: memory)
        _ = add(); try context.saveTrainingChanges()
        // The authoritative commit is checked even before the coalesced UI
        // notification has updated service.generation.
        XCTAssertThrowsError(try service.validateOverviewPublication(ownerKey: owner,
            generation: currentGeneration, memoryRevision: memory))
        ownerContext.setOwnerKey("account:new")
        XCTAssertThrowsError(try old.lease.withActive { })
        let current = try await service.access(ownerKey: "account:new")
        service.setActive(false)
        XCTAssertThrowsError(try current.lease.withActive { })
        service.setActive(true)
        let resumed = try await service.access(ownerKey: "account:new")
        service.handleMemoryPressure()
        XCTAssertThrowsError(try resumed.lease.withActive { })
        XCTAssertEqual(service.memoryRevision, 3)
        service.setActive(false)
    }

    func testBulkRestorePublishesEachCommittedBatchAndRepeatedRestoreIsIdempotent() async throws {
        let suite = "v76-restore-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let restore = SyncRestoreService.shared
        let previousBackend = restore.backend, previousDefaults = restore.defaults
        defer { restore.backend = previousBackend; restore.defaults = previousDefaults; defaults.removePersistentDomain(forName: suite) }
        let destinationOwner = "account:v76-restore"
        var dtos: [TrainingSessionDTO] = []
        for index in 0..<100 {
            let row = TrainingSession(ownerKey: destinationOwner)
            // DTO generation needs no second store. Mixing factory/migration and
            // direct schemas in one iOS 17 process changes entity registration.
            row.totalDurationMinutes = index
            dtos.append(TrainingSessionDTO(from: row))
        }
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy
        let records = try decoder.decode([SyncedRecord<TrainingSessionDTO>].self, from: encoder.encode(dtos))
        restore.configure(context: context); restore.defaults = defaults
        restore.backend = V36W3RestoreSyncTests.MockRestoreBackend(sessions: records)
        let before = TrainingReadCommit.generation(in: container)
        let result = await restore.restore(userId: "v76-restore", mode: .full)
        XCTAssertEqual(result.insertedSessions, 100); XCTAssertFalse(result.hasFailures)
        let committed = restore.metrics.commits
        XCTAssertGreaterThan(committed, 1)
        let after = TrainingReadCommit.generation(in: container)
        XCTAssertEqual(after, before + UInt64(committed))
        let durable = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(Set(durable.map(\.id.uuidString)), Set(dtos.map(\.clientId)))
        let expected = Dictionary(uniqueKeysWithValues: dtos.map { ($0.clientId, $0.totalDurationMinutes) })
        for row in durable { XCTAssertEqual(row.totalDurationMinutes, expected[row.id.uuidString]) }
        let worker = await TrainingReadStore.make(container: container)
        let page = try await worker.page(lease: .init(ownerKey: destinationOwner),
            generation: TrainingReadCommit.generation(in: container), limit: 128)
        XCTAssertEqual(page.sessions.count, 100)
        XCTAssertEqual(page.sessions.reduce(0) { $0 + $1.durationMinutes }, (0..<100).reduce(0,+))
        let repeated = await restore.restore(userId: "v76-restore", mode: .full)
        XCTAssertEqual(repeated.insertedSessions, 0)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), after)
        XCTAssertEqual(restore.metrics.commits, 0)
    }

}
