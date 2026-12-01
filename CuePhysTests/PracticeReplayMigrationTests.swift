import XCTest
import SwiftData
@testable import CuePhys

extension PracticeReplayRetentionTests {
    func testReplayDecompressionPreservesBytesAndRejectsFullDestination() throws {
        let limit = 4_096
        for count in [1, 1_024, limit - 1, limit, limit + 1, limit * 32] {
            let raw = Data((0..<count).map { UInt8($0 % 251) })
            let compressed = try (raw as NSData).compressed(using: .lzfse) as Data
            let decoded = try PracticeReplayMigration.decompressReplay(compressed, limit: limit)
            if count < limit { XCTAssertEqual(decoded, raw) }
            else { XCTAssertNil(decoded, "Oversized source must be retained, never partially migrated") }
        }
        for invalid in [Data(), Data("not an lzfse stream".utf8)] {
            XCTAssertThrowsError(try PracticeReplayMigration.decompressReplay(invalid, limit: limit)) { error in
                guard case PracticeReplayMigration.Failure.invalidCompressedPayload = error else {
                    return XCTFail("Unexpected decompression failure: \(error)")
                }
            }
        }
    }

    func testTokenEditorPreservesUnknownFieldsAndExactNumericBytes() throws {
        let original = #"{ "score":0.123456789012345678901, "huge":9007199254740993, "latestShot":{"physical":{"frames":{"cue":[1,2]},"future":{"frames":[3],"text":"quote\" brace} slash/"},"sounds":[]}}, "latestShot/physical":{"frames":[99]} }"#
        let expected = original.replacingOccurrences(of: #""frames":{"cue":[1,2]}"#, with: #""frames":{}"#)
            .replacingOccurrences(of: #""sounds":[]}"#, with: #""sounds":[],"replayDiscarded":true}"#)
        let targets = [["latestShot", "physical"]: ["frames": "{}", "replayDiscarded": "true"]]
        var editor = ReplayJSONEditor(data: Data(original.utf8), targets: targets)
        let data = try XCTUnwrap(editor.replacingPlayback())
        XCTAssertEqual(data, Data(expected.utf8))
        XCTAssertNoThrow(try JSONSerialization.jsonObject(with: data))
        var again = ReplayJSONEditor(data: data, targets: targets)
        XCTAssertNil(try again.replacingPlayback())
        var duplicate = ReplayJSONEditor(data: Data(#"{"latestShot":{"physical":{"frames":{},"frames":{}}}}"#.utf8), targets: targets)
        XCTAssertThrowsError(try duplicate.replacingPlayback())
    }

    func legacyRow(_ fixture: Fixture, owner: String, status: String = "ended") throws -> TrainingSession {
        var tree = try XCTUnwrap(JSONSerialization.jsonObject(with: variant(fixture, status: status)) as? [String: Any])
        tree["ownerKey"] = owner
        tree["futureExtension"] = ["id": "keep-me", "opaque": [1,2,3]]
        let raw = try JSONSerialization.data(withJSONObject: tree, options: [.sortedKeys])
        let row = TrainingSession(kind: fixture.kind, ownerKey: owner)
        row.id = try XCTUnwrap(UUID(uuidString: tree["id"] as? String ?? ""))
        row.date = Date(timeIntervalSinceReferenceDate: (tree["startedAt"] as? NSNumber)?.doubleValue ?? 0)
        row.totalDurationMinutes = 12; row.note = "冻结历史"
        row.sourceKind = fixture.kind; row.sourceId = fixture.kind; row.sourcePayloadVersion = 1
        row.sourcePayloadSnapshot = fixture.kind == "simulatedAccuracy" ? raw : fixture.payload.prefix(4) + (try (raw as NSData).compressed(using: .lzfse) as Data)
        return row
    }

    func testLegacyAllKindsPreserveUnknownFieldsAndSummariesAndAreIdempotent() throws {
        for fixture in try fixtures() {
            let row = try legacyRow(fixture, owner: "guest:replay-migration")
            let source = TrainingSummarySource(session: row, revision: UUID())
            let change = try PracticeReplayMigration.prepare(source)
            if fixture.kind == "simulatedAccuracy" { XCTAssertNil(change); continue }
            let changed = try XCTUnwrap(change, fixture.kind)
            XCTAssertGreaterThan(changed.bytesRemoved, 0)
            let before = try XCTUnwrap(JSONSerialization.jsonObject(with: raw(.init(kind: fixture.kind, payload: try XCTUnwrap(source.payload)))) as? [String: Any])
            let after = try XCTUnwrap(JSONSerialization.jsonObject(with: raw(.init(kind: fixture.kind, payload: changed.payload))) as? [String: Any])
            XCTAssertEqual(withoutReplay(before, kind: fixture.kind), withoutReplay(after, kind: fixture.kind), fixture.kind)
            XCTAssertEqual(TrainingSummaryBuilder.build(source), TrainingSummaryBuilder.build(source.replacingPayload(changed.payload)), fixture.kind)
            XCTAssertNil(try PracticeReplayMigration.prepare(source.replacingPayload(changed.payload)), fixture.kind)
            let active = try legacyRow(fixture, owner: row.ownerKey, status: "active")
            XCTAssertNil(try PracticeReplayMigration.prepare(.init(session: active, revision: UUID())), "current playback kept: " + fixture.kind)
        }
    }

    func testMaintenanceFailureRollbackReopenResumeAndNoOpDoNotChangeStatistics() async throws {
        enum Injected: Error { case failed }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("v78-maintenance-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        // Core Data may retain SQLite handles beyond this method on iOS 17.
        // Keep the owned test store for post-process evidence/lifecycle cleanup;
        // unlinking it here can invalidate live WAL/SHM file descriptors.
        print("V78_DISK_STORE", directory.appendingPathComponent("store").path)
        let schema = ModelContainerFactory.currentSchema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: directory.appendingPathComponent("store")))
        let context = ModelContext(container); context.autosaveEnabled = false
        let owner = "guest:v78-maintenance", lease = TrainingReadLease(ownerKey: "guest:v78-maintenance")
        let revision = UUID()
        var old: [UUID: Data] = [:], expected: [UUID: TrainingRecordSummary] = [:]
        for fixture in try fixtures() {
            let row = try legacyRow(fixture, owner: owner)
            context.insert(row); old[row.id] = row.sourcePayloadSnapshot
            expected[row.id] = TrainingSummaryBuilder.build(.init(session: row, revision: revision))
        }
        try await TrainingWriteAdmission.perform(in: container) { try context.saveTrainingChanges() }
        let store = await TrainingReadStore.make(container: container)
        while !(try await store.step(lease: lease)).complete { await Task.yield() }
        let before = TrainingReadCommit.generation(in: container)
        let sourceBefore = TrainingReadCommit.sourceGeneration(in: container)
        let summaryBytes = Dictionary(uniqueKeysWithValues: try ModelContext(container).fetch(FetchDescriptor<TrainingReadRecord>())
            .filter { $0.sourceEntity == "TrainingSession" }.map { ($0.key, $0.summary) })
        let notification = expectation(description: "Business caches stay valid during replay cleanup")
        notification.isInverted = true
        let observer = NotificationCenter.default.addObserver(forName: TrainingReadCommit.didCommit, object: nil, queue: nil) { note in
            if let changed = note.object as? ModelContainer, changed === container { notification.fulfill() }
        }
        defer { NotificationCenter.default.removeObserver(observer) }
        do {
            _ = try await PracticeReplayMaintenance.step(container: container, lease: lease, persist: { _ in throw Injected.failed })
            XCTFail("Injected failure must escape")
        } catch Injected.failed { }
        XCTAssertEqual(TrainingReadCommit.generation(in: container), before)
        for row in try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()) { XCTAssertEqual(row.sourcePayloadSnapshot, old[row.id]) }
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
        var changed = 0, bytes = 0
        for iteration in 0..<30 {
            let report = try await PracticeReplayMaintenance.step(container: container, lease: lease)
            changed += report.changed; bytes += report.bytesRemoved
            if report.complete { break }
            XCTAssertLessThan(iteration, 29, "bounded fixture must finish")
        }
        XCTAssertEqual(changed, 9); XCTAssertGreaterThan(bytes, 100_000)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), before, "No invalidation of unchanged history/statistics")
        XCTAssertGreaterThan(TrainingReadCommit.sourceGeneration(in: container), sourceBefore, "Still fences stale writers")
        let retainedSummaries = Dictionary(uniqueKeysWithValues: try ModelContext(container).fetch(FetchDescriptor<TrainingReadRecord>())
            .filter { $0.sourceEntity == "TrainingSession" }.map { ($0.key, $0.summary) })
        XCTAssertEqual(retainedSummaries, summaryBytes)
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetchCount(FetchDescriptor<TrainingSession>()), 10)
        for row in try fresh.fetch(FetchDescriptor<TrainingSession>()) {
            XCTAssertEqual(TrainingSummaryBuilder.build(.init(session: row, revision: revision)), expected[row.id])
        }
        let queue = try fresh.fetch(FetchDescriptor<SyncPendingItem>())
        XCTAssertEqual(queue.count, 9); XCTAssertTrue(queue.allSatisfy { $0.ownerKey == owner && $0.operation == "update" })
        let generation = TrainingReadCommit.generation(in: container)
        let reopened = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: directory.appendingPathComponent("store")))
        let repeated = try await PracticeReplayMaintenance.step(container: reopened, lease: lease)
        XCTAssertTrue(repeated.complete); XCTAssertEqual(repeated.scanned, 0); XCTAssertEqual(repeated.changed, 0)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 9)
        await fulfillment(of: [notification], timeout: 0.05)
    }

    func testMaintenanceRejectsAnyChangedBusinessSummary() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        // The actual writer and reader share exactly one container.
        let writer = ModelContext(container); writer.autosaveEnabled = false
        let fixture = try XCTUnwrap(fixtures().first { $0.kind == "jumpPractice" })
        let row = try legacyRow(fixture, owner: "guest:replay-summary-guard")
        writer.insert(row); try writer.saveTrainingChanges()
        let lease = TrainingReadLease(ownerKey: row.ownerKey), store = await TrainingReadStore.make(container: container)
        while !(try await store.step(lease: lease)).complete { await Task.yield() }
        let change = try XCTUnwrap(PracticeReplayMigration.prepare(.init(session: row, revision: UUID())))
        let originalDate = row.date, generation = TrainingReadCommit.generation(in: container)
        row.date = row.date.addingTimeInterval(86_400)
        row.sourcePayloadSnapshot = change.payload
        XCTAssertThrowsError(try TrainingReadCommit.save(writer, origin: .maintenance, simulations: [change.summary.key: change.summary])) { error in
            guard case TrainingReadCommit.Failure.maintenanceChangedSummary = error else { return XCTFail("Unexpected failure: \(error)") }
        }
        writer.rollback()
        XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TrainingSession>()).first?.date, originalDate)
    }

    func testMaintenanceRejectsLatePayloadAndWrongOwnerAndCancellation() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer(), owner = "guest:replay-race"
        let context = ModelContext(container); context.autosaveEnabled = false
        let fixture = try XCTUnwrap(fixtures().first { $0.kind == "jumpPractice" })
        let row = try legacyRow(fixture, owner: owner); context.insert(row)
        try context.saveTrainingChanges()
        let lease = TrainingReadLease(ownerKey: owner), store = await TrainingReadStore.make(container: container)
        while !(try await store.step(lease: lease)).complete { await Task.yield() }
        let reader = await PracticeReplayMaintenance.make(container: container)
        let batch = try await reader.prepare(lease: lease)
        XCTAssertEqual(batch.items.count, 1)
        let wrong = await PracticeReplayMaintenance.make(container: container)
        do { _ = try await wrong.commit(batch, lease: TrainingReadLease(ownerKey: "guest:other")); XCTFail("wrong owner") }
        catch is CancellationError { }
        row.note = "新的用户编辑"; try context.saveTrainingChanges()
        let writer = await PracticeReplayMaintenance.make(container: container)
        do { _ = try await writer.commit(batch, lease: lease); XCTFail("stale source") }
        catch PracticeReplayMaintenance.Failure.stale { }
        lease.cancel()
        do { _ = try await PracticeReplayMaintenance.step(container: container, lease: lease); XCTFail("cancelled") }
        catch is CancellationError { }
        XCTAssertEqual(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first?.note, "新的用户编辑")
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 0)
    }

    func testRestoreNormalizesOldReplayAndRepeatedRestoreCannotBringItBack() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer(), owner = "guest:restore-replay"
        let row = try legacyRow(try XCTUnwrap(fixtures().first { $0.kind == "jumpPractice" }), owner: owner)
        let dto = TrainingSessionDTO(from: row)
        let records = [SyncedRecord(payload: dto, updatedAt: Date())]
        let lease = TrainingReadLease(ownerKey: owner)
        let worker = await SyncRestoreWorker.make(container: container)
        let result = try await worker.sessions(records[...], limits: .init(), lease: lease, authorize: {}, persist: { try $0.save() })
        XCTAssertEqual(result.inserted, 1)
        let fresh = ModelContext(container)
        let saved = try XCTUnwrap(fresh.fetch(FetchDescriptor<TrainingSession>()).first)
        XCTAssertLessThan(try XCTUnwrap(saved.sourcePayloadSnapshot).count, try XCTUnwrap(row.sourcePayloadSnapshot).count)
        let revision = UUID()
        XCTAssertEqual(TrainingSummaryBuilder.build(.init(session: saved, revision: revision)), TrainingSummaryBuilder.build(.init(session: row, revision: revision)))
        let data = saved.sourcePayloadSnapshot, generation = TrainingReadCommit.generation(in: container)
        let repeatedWorker = await SyncRestoreWorker.make(container: container)
        let repeated = try await repeatedWorker.sessions(records[...], limits: .init(), lease: lease, authorize: {}, persist: { try $0.save() })
        XCTAssertEqual(repeated.inserted, 0); XCTAssertEqual(TrainingReadCommit.generation(in: container), generation)
        XCTAssertEqual(try ModelContext(container).fetch(FetchDescriptor<TrainingSession>()).first?.sourcePayloadSnapshot, data)
        XCTAssertEqual(try ModelContext(container).fetchCount(FetchDescriptor<SyncPendingItem>()), 1)
    }

    func testPendingDeletionWinsOverPreparedReplayCleanup() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let writer = ModelContext(container); writer.autosaveEnabled = false
        let row = try legacyRow(try XCTUnwrap(fixtures().first { $0.kind == "jumpPractice" }), owner: "guest:replay-delete")
        writer.insert(row); try writer.saveTrainingChanges()
        let original = row.sourcePayloadSnapshot
        let lease = TrainingReadLease(ownerKey: row.ownerKey), store = await TrainingReadStore.make(container: container)
        while !(try await store.step(lease: lease)).complete { await Task.yield() }
        let preparer = await PracticeReplayMaintenance.make(container: container)
        let batch = try await preparer.prepare(lease: lease)
        XCTAssertEqual(batch.items.count, 1)
        writer.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: row.id,
                                     operation: SyncOperation.delete, ownerKey: row.ownerKey))
        try writer.saveTrainingChanges()
        let commit = await PracticeReplayMaintenance.make(container: container)
        let result = try await commit.commit(batch, lease: lease)
        XCTAssertEqual(result.changed, 0)
        let fresh = ModelContext(container)
        XCTAssertEqual(try fresh.fetch(FetchDescriptor<TrainingSession>()).first?.sourcePayloadSnapshot, original)
        let queue = try fresh.fetch(FetchDescriptor<SyncPendingItem>())
        XCTAssertEqual(queue.count, 1); XCTAssertEqual(queue.first?.operation, SyncOperation.delete)
    }
}
