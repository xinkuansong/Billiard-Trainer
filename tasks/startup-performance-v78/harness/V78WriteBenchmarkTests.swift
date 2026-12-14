// Isolated diagnostic only: run the same workload on baseline and candidate.
import XCTest
import SwiftData
@testable import CuePhys

private final class V78PersistSamples: @unchecked Sendable {
    private let lock = NSLock()
    private var value: (milliseconds: Double, onMain: Bool)?
    func record(_ milliseconds: Double) {
        lock.lock(); defer { lock.unlock() }
        value = (milliseconds, Thread.isMainThread)
    }
    var last: (milliseconds: Double, onMain: Bool)? {
        lock.lock(); defer { lock.unlock() }; return value
    }
}

@MainActor final class V78WriteBenchmarkTests: XCTestCase {
    func testForegroundWritesOnThreeYearStore() async throws {
        continueAfterFailure = false
        let fm = FileManager.default
        let source = fm.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("v78-r2-L3/working")
        let folder = fm.temporaryDirectory.appendingPathComponent("v78-write-" + UUID().uuidString)
        try fm.createDirectory(at: folder, withIntermediateDirectories: true)
        // Copy a closed, previously audited store; never mutate the R2 evidence.
        for name in ["default.store", "default.store-wal", "default.store-shm"] {
            let input = source.appendingPathComponent(name)
            if fm.fileExists(atPath: input.path) {
                try fm.copyItem(at: input, to: folder.appendingPathComponent(name))
            }
        }
        let schema = ModelContainerFactory.currentSchema
        let container = try ModelContainer(for: schema,
            configurations: ModelConfiguration(schema: schema, url: folder.appendingPathComponent("default.store")))
        let context = container.mainContext
        context.autosaveEnabled = false
        func storeSizes() -> [String: Int64] {
            var sizes: [String: Int64] = [:]
            for name in ["default.store", "default.store-wal", "default.store-shm"] {
                if let attributes = try? fm.attributesOfItem(atPath: folder.appendingPathComponent(name).path),
                   let size = attributes[.size] as? NSNumber { sizes[name] = size.int64Value }
            }
            return sizes
        }
        let openedSizes = storeSizes()
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 32_850)
        let readCount = try context.fetchCount(FetchDescriptor<TrainingReadRecord>())
        let entryCount = try context.fetchCount(FetchDescriptor<DrillEntry>())
        let setCount = try context.fetchCount(FetchDescriptor<DrillSet>())
        let owner = CurrentOwnerContext()
        owner.useAccount(userID: "v53-server-user")
        let persistSamples = V78PersistSamples()
        let repo = LocalTrainingSessionRepository(context: context, ownerContext: owner) { writer in
            let start = ProcessInfo.processInfo.systemUptime
            try writer.save()
            persistSamples.record((ProcessInfo.processInfo.systemUptime - start) * 1000)
        }
        var timings: [[String: Any]] = []
        var rows: [TrainingSession] = []
        func measured<T>(_ operation: String, _ body: () async throws -> T) async throws -> T {
            // File metadata is sampled outside the timed interval. It only
            // distinguishes an inherited WAL from growth during this operation;
            // a retained WAL file's length is not its live frame count.
            let beforeSizes = storeSizes()
            V78WriteTiming.start()
            let start = ProcessInfo.processInfo.systemUptime
            let result = try await body()
            let wall = (ProcessInfo.processInfo.systemUptime - start) * 1000
            let main = V78WriteTiming.stop()
            let persisted = try XCTUnwrap(persistSamples.last)
            // Deletion now owns a background actor. Its SQL work must not enter
            // the main-admission timing series; verify the actual save thread too.
            XCTAssertEqual(main.count, operation == "delete" ? 0 : 1)
            XCTAssertEqual(persisted.onMain, operation != "delete")
            timings.append(["operation": operation, "wallMS": wall, "bodyMS": main,
                            "persistMS": persisted.milliseconds, "persistOnMain": persisted.onMain,
                            "filesBefore": beforeSizes, "filesAfter": storeSizes()])
            return result
        }
        for index in 0..<40 {
            let row = try await measured("create") { try await repo.create(ballType: "pool") }
            row.totalDurationMinutes = index + 1
            row.note = "write-benchmark-" + String(index)
            let entry = DrillEntry(drillId: "v78-benchmark", drillNameZh: "测试训练")
            let set = DrillSet(setNumber: 1, targetBalls: 10, madeBalls: index % 11)
            context.insert(entry); context.insert(set)
            entry.session = row; row.drillEntries = [entry]
            set.entry = entry; entry.sets = [set]
            try await measured("update") { try await repo.update(row) }
            rows.append(row)
        }
        let ids = rows.map(\.id)
        let fresh = ModelContext(container)
        let saved = try fresh.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { ids.contains($0.id) }))
        XCTAssertEqual(saved.count, 40)
        for row in saved {
            let index = try XCTUnwrap(ids.firstIndex(of: row.id))
            XCTAssertEqual(row.totalDurationMinutes, index + 1)
            XCTAssertEqual(row.drillEntries.count, 1)
            XCTAssertEqual(row.drillEntries.first?.sets.first?.madeBalls, index % 11)
            let key = TrainingReadRecord.key(entity: "TrainingSession", owner: owner.ownerKey, id: row.id)
            let summary = try XCTUnwrap(fresh.fetch(FetchDescriptor<TrainingReadRecord>(predicate: #Predicate { $0.key == key })).first?.summary)
            let value = try JSONDecoder().decode(TrainingRecordSummary.self, from: summary)
            XCTAssertEqual(value.durationMinutes, index + 1)
            XCTAssertEqual(value.drills.first?.made, index % 11)
        }
        for row in rows { try await measured("delete") { try await repo.delete(row) } }
        let reopened = ModelContext(container)
        XCTAssertEqual(try reopened.fetchCount(FetchDescriptor<TrainingSession>()), 32_850)
        XCTAssertEqual(try reopened.fetchCount(FetchDescriptor<TrainingReadRecord>()), readCount)
        XCTAssertEqual(try reopened.fetchCount(FetchDescriptor<DrillEntry>()), entryCount)
        XCTAssertEqual(try reopened.fetchCount(FetchDescriptor<DrillSet>()), setCount)
        let report = try JSONSerialization.data(withJSONObject: ["timings": timings,
            "store": folder.path, "openedFiles": openedSizes,
            "records": 32_850, "passed": true], options: [.prettyPrinted, .sortedKeys])
        let attachment = XCTAttachment(data: report, uniformTypeIdentifier: "public.json")
        attachment.name = "foreground-write-benchmark"; attachment.lifetime = .keepAlways; add(attachment)
        try report.write(to: folder.appendingPathComponent("result.json"), options: .atomic)
        print("V78_WRITE_REPORT", folder.appendingPathComponent("result.json").path)
    }
}
