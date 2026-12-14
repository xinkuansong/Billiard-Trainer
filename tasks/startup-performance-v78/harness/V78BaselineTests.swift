import XCTest
import SwiftData
import CoreFoundation
@testable import CuePhys

/// Independent formula oracle. Disk database, reopened context, no real account/network.
@MainActor final class V78BaselineTests: XCTestCase {
    func testImportAndRepeatWithUnrelatedPendingEdit() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // Export the complete test store and frozen remote input for A/B replay.
        let schema = Schema(versionedSchema: QiuJiSchemaV7.self)
        let container = try ModelContainer(for: schema, configurations:
            ModelConfiguration(schema: schema, url: folder.appendingPathComponent("baseline.store")))
        let context = ModelContext(container); context.autosaveEnabled = false
        let restore = SyncRestoreService.shared
        let priorBackend = restore.backend, priorDefaults = restore.defaults
        let suite = "v78-isolated-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { restore.backend = priorBackend; restore.defaults = priorDefaults; defaults.removePersistentDomain(forName: suite) }
        restore.configure(context: context); restore.defaults = defaults
        let count = 1280, owner = "account:v78-baseline"
        var dtos: [TrainingSessionDTO] = []
        for index in 0..<count {
            let row = TrainingSession(kind: index % 2 == 0 ? "drill" : "tool", ownerKey: owner)
            row.id = UUID(uuidString: String(format: "00000000-0000-4000-8000-%012d", index))!
            row.date = Date(timeIntervalSince1970: 1_700_000_000 + Double(index * 86400))
            row.totalDurationMinutes = index % 47
            row.note = "source-\(index)"
            dtos.append(TrainingSessionDTO(from: row))
        }
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = APIDateCoding.decodingStrategy
        let records = try decoder.decode([SyncedRecord<TrainingSessionDTO>].self, from: encoder.encode(dtos))
        try encoder.encode(dtos).write(to: folder.appendingPathComponent("remote-input.json"))
        print("V78_FIXTURE directory=\(folder.path) jsonBytes=\(try encoder.encode(dtos).count)")
        restore.backend = V36W3RestoreSyncTests.MockRestoreBackend(sessions: records)
        V78FetchProbe.reset()
        let start = CFAbsoluteTimeGetCurrent()
        let imported = await restore.restore(userId: "v78-baseline", mode: .full)
        print("V78_BASELINE import seconds=\(CFAbsoluteTimeGetCurrent()-start) refreshCalls=\(V78FetchProbe.count) refreshSeconds=\(V78FetchProbe.elapsed)")
        XCTAssertEqual(imported.insertedSessions, count); XCTAssertFalse(imported.hasFailures)
        try verify(container, count: count, edited: false)
        let revision = TrainingReadCommit.generation(in: container)
        V78FetchProbe.reset()
        let repeatStart = CFAbsoluteTimeGetCurrent()
        let repeated = await restore.restore(userId: "v78-baseline", mode: .full)
        print("V78_BASELINE repeat seconds=\(CFAbsoluteTimeGetCurrent()-repeatStart) refreshCalls=\(V78FetchProbe.count)")
        XCTAssertEqual(repeated.insertedSessions, 0); XCTAssertFalse(repeated.hasFailures)
        XCTAssertEqual(TrainingReadCommit.generation(in: container), revision)
        let id = UUID(uuidString: "00000000-0000-4000-8000-000000000000")!
        let row = try XCTUnwrap(context.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.id == id })).first)
        row.totalDurationMinutes = 999
        _ = await restore.restore(userId: "v78-baseline", mode: .full)
        // Baseline documents the existing shared-context flush; candidate must
        // isolate restore and preserve the draft until its own explicit save.
        XCTAssertEqual(TrainingReadCommit.generation(in: container), revision + 1)
        try verify(container, count: count, edited: true)
    }
    private func verify(_ container: ModelContainer, count: Int, edited: Bool) throws {
        let fresh = ModelContext(container)
        let rows = try fresh.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(rows.count, count)
        for row in rows {
            let index = try XCTUnwrap(Int(row.id.uuidString.suffix(12)))
            XCTAssertEqual(row.ownerKey, "account:v78-baseline")
            XCTAssertEqual(row.kind, index % 2 == 0 ? "drill" : "tool")
            XCTAssertEqual(row.note, "source-\(index)")
            XCTAssertEqual(row.totalDurationMinutes, edited && index == 0 ? 999 : index % 47)
            XCTAssertEqual(row.date, Date(timeIntervalSince1970: 1_700_000_000 + Double(index * 86400)))
        }
        let summaries = try fresh.fetch(FetchDescriptor<TrainingReadRecord>())
        XCTAssertEqual(summaries.count, count)
        for stored in summaries {
            let index = try XCTUnwrap(Int(stored.sourceID.uuidString.suffix(12)))
            let value = try JSONDecoder().decode(TrainingRecordSummary.self, from: XCTUnwrap(stored.summary))
            XCTAssertEqual(value.durationMinutes, edited && index == 0 ? 999 : index % 47)
        }
    }
}
