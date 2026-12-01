import XCTest
import SwiftData
@testable import CuePhys

extension PracticeReplayRetentionTests {
    func activeCopy(_ fixture: Fixture, owner: String, id: UUID = UUID(), updated: Double,
                    bankSuffix: String = "") throws -> TrainingSession {
        let row = try legacyRow(fixture, owner: owner, status: "active")
        var tree = try XCTUnwrap(JSONSerialization.jsonObject(with: raw(.init(kind: fixture.kind,
            payload: try XCTUnwrap(row.sourcePayloadSnapshot)))) as? [String: Any])
        tree["id"] = id.uuidString; tree["updatedAt"] = updated
        if !bankSuffix.isEmpty { tree["bankFingerprint"] = (tree["bankFingerprint"] as? String ?? "") + bankSuffix }
        let data = try JSONSerialization.data(withJSONObject: tree, options: [.sortedKeys])
        row.id = id
        row.sourceId = ["jumpPractice", "massePractice"].contains(fixture.kind) ? fixture.kind : fixture.kind + "2D"
        row.sourcePayloadSnapshot = fixture.payload.prefix(4) + (try (data as NSData).compressed(using: .lzfse) as Data)
        return row
    }
    func maintain(_ container: ModelContainer, owner: String) async throws -> Int {
        let lease = TrainingReadLease(ownerKey: owner)
        let read = await TrainingReadStore.make(container: container)
        while !(try await read.step(lease: lease)).complete { await Task.yield() }
        var changes = 0
        for _ in 0..<100 {
            let result = try await PracticeReplayMaintenance.step(container: container, lease: lease)
            changes += result.changed
            if result.complete { return changes }
        }
        XCTFail("Small maintenance fixture did not terminate")
        return changes
    }
    func testSupersededActiveAllReplayKindsKeepFactsSummariesAndRecoveryHead() async throws {
        let schema = ModelContainerFactory.currentSchema
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("replay-lifecycle-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: directory.appendingPathComponent("store")))
        let writer = ModelContext(container); writer.autosaveEnabled = false
        let owner = "guest:lifecycle-" + UUID().uuidString, revision = UUID()
        var baseline: [UUID: (TrainingRecordSummary, Data, Bool, String)] = [:]
        for fixture in try fixtures() where fixture.kind != "simulatedAccuracy" {
            for (time, bank, retired) in [(1.0, "", true), (2.0, "", false), (3.0, "-different-bank", false)] {
                let row = try activeCopy(fixture, owner: owner, updated: time, bankSuffix: bank)
                let source = TrainingSummarySource(session: row, revision: revision)
                XCTAssertNotNil(try PracticeReplayMigration.recoveryHead(source), fixture.kind)
                baseline[row.id] = (TrainingSummaryBuilder.build(source), try XCTUnwrap(row.sourcePayloadSnapshot), retired, fixture.kind)
                writer.insert(row)
            }
        }
        try await TrainingWriteAdmission.perform(in: container) { try writer.saveTrainingChanges() }
        let changed = try await maintain(container, owner: owner)
        XCTAssertEqual(changed, 9)
        let fresh = ModelContext(container)
        let rows = try fresh.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.count, baseline.count)
        for row in rows {
            let (summary, original, retired, kind) = try XCTUnwrap(baseline[row.id])
            XCTAssertEqual(TrainingSummaryBuilder.build(.init(session: row, revision: revision)), summary, kind)
            let payload = try XCTUnwrap(row.sourcePayloadSnapshot)
            if !retired { XCTAssertEqual(payload, original, kind); continue }
            XCTAssertLessThan(payload.count, original.count, kind)
            var before = try XCTUnwrap(JSONSerialization.jsonObject(with: raw(.init(kind: kind, payload: original))) as? [String: Any])
            let after = try XCTUnwrap(JSONSerialization.jsonObject(with: raw(.init(kind: kind, payload: payload))) as? [String: Any])
            XCTAssertEqual(after["status"] as? String, "ended")
            before["status"] = "ended"
            XCTAssertEqual(withoutReplay(before, kind: kind), withoutReplay(after, kind: kind), kind)
        }
        let repeated = try await maintain(container, owner: owner)
        XCTAssertEqual(repeated, 0)
    }
    func testOpeningPracticeAfterPreparationCancelsOnlyItsRetirement() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let writer = ModelContext(container); writer.autosaveEnabled = false
        let owner = "guest:late-open-" + UUID().uuidString
        let fixture = try XCTUnwrap(fixtures().first { $0.kind == "jumpPractice" })
        let older = try activeCopy(fixture, owner: owner, updated: 1)
        let newer = try activeCopy(fixture, owner: owner, updated: 2)
        let original = older.sourcePayloadSnapshot
        writer.insert(older); writer.insert(newer); try writer.saveTrainingChanges()
        let lease = TrainingReadLease(ownerKey: owner)
        let store = await TrainingReadStore.make(container: container)
        while !(try await store.step(lease: lease)).complete { await Task.yield() }
        // Persist the discovery pass, then capture a prepared retirement.
        var batch: PracticeReplayMaintenance.Batch?
        for _ in 0..<10 {
            let reader = await PracticeReplayMaintenance.make(container: container)
            let candidate = try await reader.prepare(lease: lease)
            if candidate.items.contains(where: { $0.successor != nil }) { batch = candidate; break }
            let commit = await PracticeReplayMaintenance.make(container: container)
            _ = try await commit.commit(candidate, lease: lease)
        }
        let prepared = try XCTUnwrap(batch)
        PracticeReplayUse.protect(container: container, owner: owner, kind: "jumpPractice")
        let commit = await PracticeReplayMaintenance.make(container: container)
        let result = try await commit.commit(prepared, lease: lease)
        XCTAssertEqual(result.changed, 0)
        let rows = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.first { $0.id == older.id }?.sourcePayloadSnapshot, original)
        XCTAssertFalse(PracticeReplayUse.isProtected(container: container, owner: owner, kind: "massePractice"))
    }

    func testEqualTimestampAndOpenedPracticeNeverRetireAndNewImportsInvalidateCursor() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let writer = ModelContext(container); writer.autosaveEnabled = false
        let owner = "guest:protected-" + UUID().uuidString
        let fixture = try XCTUnwrap(fixtures().first { $0.kind == "jumpPractice" })
        let a = try activeCopy(fixture, owner: owner, updated: 1)
        let b = try activeCopy(fixture, owner: owner, updated: 1)
        writer.insert(a); writer.insert(b); try writer.saveTrainingChanges()
        let first = try await maintain(container, owner: owner)
        XCTAssertEqual(first, 0, "No arbitrary tie winner")
        let c = try activeCopy(fixture, owner: owner, updated: 2)
        writer.insert(c); try writer.saveTrainingChanges()
        let second = try await maintain(container, owner: owner)
        XCTAssertEqual(second, 2, "A new run resets the finished cursor")
        let d = try activeCopy(fixture, owner: owner, updated: 3)
        writer.insert(d); try writer.saveTrainingChanges()
        PracticeReplayUse.protect(container: container, owner: owner)
        let protected = try await maintain(container, owner: owner)
        XCTAssertEqual(protected, 0)
        let fresh = ModelContext(container)
        let stored = try fresh.fetch(FetchDescriptor<TrainingSession>()).first { $0.id == c.id }
        XCTAssertEqual(stored?.sourcePayloadSnapshot, c.sourcePayloadSnapshot)
    }

    func testSuccessorQueuedForDeletionCannotRetireEarlierRecovery() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let writer = ModelContext(container); writer.autosaveEnabled = false
        let owner = "guest:deleted-successor-" + UUID().uuidString
        let fixture = try XCTUnwrap(fixtures().first { $0.kind == "jumpPractice" })
        let older = try activeCopy(fixture, owner: owner, updated: 1)
        let newer = try activeCopy(fixture, owner: owner, updated: 2)
        writer.insert(older); writer.insert(newer); try writer.saveTrainingChanges()
        let original = older.sourcePayloadSnapshot
        let lease = TrainingReadLease(ownerKey: owner), store = await TrainingReadStore.make(container: container)
        while !(try await store.step(lease: lease)).complete { await Task.yield() }
        var batch: PracticeReplayMaintenance.Batch?
        for _ in 0..<10 {
            let reader = await PracticeReplayMaintenance.make(container: container)
            let candidate = try await reader.prepare(lease: lease)
            if candidate.items.contains(where: { $0.successor != nil }) { batch = candidate; break }
            let commit = await PracticeReplayMaintenance.make(container: container)
            _ = try await commit.commit(candidate, lease: lease)
        }
        writer.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: newer.id,
                                     operation: SyncOperation.delete, ownerKey: owner))
        try writer.saveTrainingChanges()
        let commit = await PracticeReplayMaintenance.make(container: container)
        do { _ = try await commit.commit(XCTUnwrap(batch), lease: lease); XCTFail("Deleted successor must invalidate cleanup") }
        catch PracticeReplayMaintenance.Failure.stale { }
        let changed = try await maintain(container, owner: owner)
        XCTAssertEqual(changed, 0)
        let rows = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.first { $0.id == older.id }?.sourcePayloadSnapshot, original)
    }

    func testNormalRepositoryRestartDoesNotRescanMaintainedHistory() async throws {
        let suite = "replay-normal-restart-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let writer = ModelContext(container); writer.autosaveEnabled = false
        let fixture = try XCTUnwrap(fixtures().first { $0.kind == "jumpPractice" })
        let old = try activeCopy(fixture, owner: owner.ownerKey, updated: 1)
        writer.insert(old); try writer.saveTrainingChanges()
        _ = try await maintain(container, owner: owner.ownerKey)
        var ended = try SpatialQuizRecord.decodePayload(XCTUnwrap(old.sourcePayloadSnapshot))
        ended.status = .ended
        let next = try activeCopy(fixture, owner: owner.ownerKey, updated: 2)
        let nextRecord = try SpatialQuizRecord.decodePayload(XCTUnwrap(next.sourcePayloadSnapshot))
        let repository = LocalSpatialQuizRepository(context: writer, owner: owner, enqueue: { _, _ in })
        try await TrainingWriteAdmission.perform(in: container) { try repository.saveAtomically([ended, nextRecord]) }
        let result = try await PracticeReplayMaintenance.step(container: container, lease: .init(ownerKey: owner.ownerKey))
        XCTAssertTrue(result.complete); XCTAssertEqual(result.scanned, 0); XCTAssertEqual(result.changed, 0)
        let rows = try ModelContext(container).fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.count, 2)
        let savedOld = try SpatialQuizRecord.decodePayload(XCTUnwrap(rows.first { $0.id == old.id }?.sourcePayloadSnapshot))
        let encoder = JSONEncoder(); encoder.outputFormatting = .sortedKeys
        XCTAssertEqual(try encoder.encode(savedOld.firstAnswers), try encoder.encode(ended.firstAnswers))
        XCTAssertEqual(savedOld.latestShot?.physical.replayDiscarded, true)
    }
}

@MainActor final class TrainingTemporaryCheckpointTests: XCTestCase {
    func testExplicitReplacementRetiresOnlyAcknowledgedRunOfThisController() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("checkpoint-replace-" + UUID().uuidString)
        let owner = CurrentOwnerContext.shared.ownerKey
        let first = try SceneTrainingPersistence(project: .angle, owner: owner, root: root, resume: false)
        let other = try SceneTrainingPersistence(project: .angle, owner: owner, root: root, resume: false)
        func run() throws -> SceneTrainingRun { var value = SceneTrainingRun(); _ = try value.next(); return value }
        func files() -> [URL] {
            (FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? [])
                .filter { $0.pathExtension == "json" }
        }
        let otherRun = try run()
        try other.save(run: otherRun, presentation: .init(is3D: false), targetNumber: 8)
        let otherFile = try XCTUnwrap(files().first), otherBytes = try Data(contentsOf: otherFile)
        for _ in 0..<6 {
            try first.save(run: run(), presentation: .init(is3D: false), targetNumber: 8)
            XCTAssertEqual(files().count, 2)
            XCTAssertEqual(try Data(contentsOf: otherFile), otherBytes)
        }
        let pendingRun = try run()
        let answer = AngleTestResult(actualAngle: 30, userAngle: 25, pocketType: "corner", ownerKey: owner)
        try first.save(run: pendingRun, presentation: .init(is3D: false), targetNumber: 8,
                       accepting: SavedTrainingAnswer(answer))
        let pendingFile = try XCTUnwrap(files().first { $0.lastPathComponent == pendingRun.id.uuidString + ".json" })
        let pendingBytes = try Data(contentsOf: pendingFile)
        try first.save(run: run(), presentation: .init(is3D: false), targetNumber: 8)
        XCTAssertEqual(files().count, 3)
        XCTAssertEqual(try Data(contentsOf: pendingFile), pendingBytes)
    }
    func testFinishedCheckpointWaitsForLastAcknowledgedAnswerThenIsRemoved() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("checkpoint-lifecycle-" + UUID().uuidString)
        let owner = CurrentOwnerContext.shared.ownerKey
        let persistence = try SceneTrainingPersistence(project: .angle, owner: owner, root: root)
        var run = SceneTrainingRun(); _ = try run.next()
        let answer = AngleTestResult(actualAngle: 30, userAngle: 25, pocketType: "corner", ownerKey: owner)
        try persistence.save(run: run, presentation: .init(is3D: false), targetNumber: 8,
                             finished: true, accepting: SavedTrainingAnswer(answer))
        let resumed = try SceneTrainingPersistence(project: .angle, owner: owner, root: root)
        XCTAssertEqual(resumed.current?.pending.map(\.id), [answer.id])
        try persistence.acknowledge(answer.id)
        let completed = try SceneTrainingPersistence(project: .angle, owner: owner, root: root)
        XCTAssertNil(completed.current)
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
        XCTAssertFalse(files.contains { ($0 as? URL)?.pathExtension == "json" })
    }
    func testRetiredCheckpointCleanupPreservesPendingAndUnknownBytes() throws {
        struct Value: Codable { let finished: Bool; let pending: Int }
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("checkpoint-retired-" + UUID().uuidString)
        let store = TrainingCheckpointStore<Value>(project: .angle, owner: "guest:test", root: root)
        let retired = UUID(), pending = UUID()
        try store.save(.init(finished: true, pending: 0), id: retired)
        try store.save(.init(finished: true, pending: 1), id: pending)
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "json" }
        let folder = try XCTUnwrap(files.first).deletingLastPathComponent()
        let unknown = folder.appendingPathComponent(UUID().uuidString + ".json")
        let bytes = Data("future format".utf8); try bytes.write(to: unknown)
        let restored = try store.latest(where: { $0.pending > 0 }, retiringWhere: { $0.finished && $0.pending == 0 })
        XCTAssertEqual(restored?.pending, 1)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent(retired.uuidString + ".json").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent(pending.uuidString + ".json").path))
        XCTAssertEqual(try Data(contentsOf: unknown), bytes)
    }
}
