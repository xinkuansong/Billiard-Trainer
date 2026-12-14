// Isolated diagnostic only. Requires stage_replay.py; never bundled in production.
import XCTest
import SwiftData
import SQLite3
import CryptoKit
@testable import CuePhys

@MainActor final class ReplayLibraryAuditTests: XCTestCase {
    func testThreeYearLibrary() async throws { try await audit("lifecycle-three-year", count: 32850) }
    func testRealPhoneBackup() async throws { try await audit("lifecycle-real", count: 1367) }
    private func audit(_ name: String, count: Int) async throws {
        continueAfterFailure = false
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "store", subdirectory: "ReplayLibraries"))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(name + "-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("working"), withIntermediateDirectories: true)
        let url = root.appendingPathComponent("working/default.store")
        try FileManager.default.copyItem(at: fixture, to: url)
        let schema = ModelContainerFactory.currentSchema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let context = ModelContext(container); context.autosaveEnabled = false
        var ownerQuery = FetchDescriptor<TrainingSession>(); ownerQuery.propertiesToFetch = [\.ownerKey]
        let owners = Set(try context.fetch(ownerQuery).map(\.ownerKey))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), count)
        // Complete the existing read-model backfill before freezing the cleanup
        // baseline. Real backups can contain pending derived rows; those are not
        // user facts and their normal pending -> decoded transition is separate.
        for owner in owners.sorted() {
            let worker = await TrainingReadStore.make(container: container)
            while !(try await worker.step(lease: .init(ownerKey: owner))).complete { await Task.yield() }
        }
        let maintainedSummaries = try ReplayScaleSQL.summaryRows(url)
        var totalChanged = 0, totalBytes = 0, totalSummaries = 0
        for owner in owners.sorted() {
        let lease = TrainingReadLease(ownerKey: owner)
        let worker = await TrainingReadStore.make(container: container)
        var calendar = Calendar(identifier: .gregorian); calendar.timeZone = TimeZone(secondsFromGMT: 8 * 3600)!
        let now = calendar.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 12))!
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "v78-frozen-fixture")
        let drills = await DrillContentService.shared.loadFallbackDrills()
        let mapping = Dictionary(uniqueKeysWithValues: drills.map { ($0.id, $0.category) })
        func summaries() async throws -> [UUID: TrainingRecordSummary] {
            let generation = TrainingReadCommit.generation(in: container)
            var result: [UUID: TrainingRecordSummary] = [:], after = ""
            repeat {
                let page = try await worker.page(lease: lease, after: after, generation: generation, limit: 128, entity: "TrainingSession")
                XCTAssertTrue(page.pendingKeys.isEmpty); XCTAssertTrue(page.unreadableKeys.isEmpty)
                for row in page.sessions {
                    // Revision is maintenance metadata, all business values compare exactly.
                    let value = TrainingRecordSummary(key: row.key, sourceRevision: UUID(uuid: (0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0)),
                        kind: row.kind, state: row.state, sourceDate: row.sourceDate, reportingDate: row.reportingDate,
                        historyDayDate: row.historyDayDate, historySortDate: row.historySortDate, durationMinutes: row.durationMinutes,
                        title: row.title, measurement: row.measurement, simulation: row.simulation, origin: row.origin, drills: row.drills)
                    XCTAssertNil(result.updateValue(value, forKey: row.key.id))
                }
                guard let next = page.nextKey else { break }; after = next
            } while true
            return result
        }
        func statistics() async throws -> [TrainingStatisticsReadSummary] {
            var values: [TrainingStatisticsReadSummary] = []
            for (range, component) in [(TrainingStatisticsRange.week, Calendar.Component.weekOfYear), (.month, .month), (.year, .year)] {
                let start = calendar.date(byAdding: component, value: -1, to: calendar.startOfDay(for: now))!
                let prior = calendar.date(byAdding: component, value: -2, to: calendar.startOfDay(for: now))!
                values.append(try await TrainingAnalyticsRead.statistics(store: worker, lease: lease,
                    generation: TrainingReadCommit.generation(in: container), scope: scope, start: start, previousStart: prior, range: range, mapping: mapping))
            }
            return values
        }
        let before = try await summaries(), statsBefore = try await statistics()
        let unchangedInputStatistics = try await statistics()
        totalSummaries += before.count
        let overviewBefore = try await TrainingOverviewRead.load(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope)
        let interval = calendar.dateInterval(of: .month, for: now)!
        let monthBefore = try await TrainingAnalyticsRead.monthly(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope, interval: interval)
        let cognitiveBefore = try await TrainingAnalyticsRead.cognitive(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope, start: nil, quizType: nil, cohort: nil)
        let start = ProcessInfo.processInfo.systemUptime
        var scanned = 0, changed = 0, bytes = 0, rejected = 0, timings: [Double] = []
        while true {
            let tick = ProcessInfo.processInfo.systemUptime
            let progress = try await PracticeReplayMaintenance.step(container: container, lease: lease)
            timings.append((ProcessInfo.processInfo.systemUptime - tick) * 1000)
            scanned += progress.scanned; changed += progress.changed; bytes += progress.bytesRemoved; rejected += progress.rejected
            if timings.count % 100 == 0 || progress.complete {
                try JSONSerialization.data(withJSONObject: ["batches": timings.count, "scanned": scanned, "changed": changed, "bytesRemoved": bytes, "complete": progress.complete]).write(to: root.appendingPathComponent("progress.json"), options: .atomic)
                print("V78 REPLAY", timings.count, scanned, changed, bytes, progress.complete)
            }
            if progress.complete { break }
            XCTAssertLessThan(timings.count, 40_000)
            await Task.yield()
        }
        let cleanupSeconds = ProcessInfo.processInfo.systemUptime - start
        XCTAssertGreaterThanOrEqual(scanned, before.count)
        totalChanged += changed; totalBytes += bytes
        let after = try await summaries(), statsAfter = try await statistics()
        XCTAssertEqual(after, before)
        // Keep the exact assertion and failure. Complete the independent raw
        // integrity audit even if the documented legacy tie selection varies.
        continueAfterFailure = true
        XCTAssertEqual(statsAfter, statsBefore)
        continueAfterFailure = false
        let overviewAfter = try await TrainingOverviewRead.load(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope)
        XCTAssertEqual(overviewAfter.home, overviewBefore.home); XCTAssertEqual(overviewAfter.library, overviewBefore.library)
        let monthAfter = try await TrainingAnalyticsRead.monthly(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope, interval: interval)
        XCTAssertEqual(monthAfter.value, monthBefore.value); XCTAssertEqual(monthAfter.unreadableRecordCount, monthBefore.unreadableRecordCount)
        let cognitiveAfter = try await TrainingAnalyticsRead.cognitive(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope, start: nil, quizType: nil, cohort: nil)
        XCTAssertEqual(cognitiveAfter, cognitiveBefore)
        // All tables and every changed JSON payload have a separate, raw source oracle.
        let report: [String: Any] = ["statisticsEqual": statsAfter == statsBefore, "summaryCount": before.count,
            "scanned": scanned, "changed": changed, "bytesRemoved": bytes, "cleanupSeconds": cleanupSeconds,
            "batches": timings.count, "maxBatchMS": timings.max() ?? 0, "rejected": rejected]
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = name + "-owner-audit"; attachment.lifetime = .keepAlways; add(attachment)
        }
        XCTAssertEqual(totalSummaries, count)
        // iOS 17 registers model metadata globally. Finish every operation on
        // the original container before reopening; never return to that writer.
        let reopened = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        for owner in owners.sorted() {
            let repeatResult = try await PracticeReplayMaintenance.step(container: reopened, lease: .init(ownerKey: owner))
            XCTAssertTrue(repeatResult.complete); XCTAssertEqual(repeatResult.scanned, 0); XCTAssertEqual(repeatResult.changed, 0)
        }
        let rawAudit = try ReplayScaleSQL.compare(original: fixture, candidate: url, expectedQueueOwners: owners,
                                                maintainedSummaries: maintainedSummaries)
        XCTAssertEqual(rawAudit.changed, totalChanged); XCTAssertEqual(rawAudit.bytes, totalBytes)
        let report: [String: Any] = ["name": name, "passed": true, "records": count, "owners": owners.count,
            "changed": totalChanged, "bytesRemoved": totalBytes, "businessTables": rawAudit.tables,
            "sourceFileBytes": try fixture.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0,
            "workingFileBytes": try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0,
            "storage": try ReplayScaleSQL.storage(url)]
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = name + "-full-audit"; attachment.lifetime = .keepAlways; add(attachment)
        print("REPLAY_LIBRARY_AUDIT", report)

    }
}

private enum ReplayScaleSQL {
    private static func group(_ value: [String: Any], kind: String) throws -> Data {
        var fields: [String: Any] = ["kind": kind]
        for key in ["ownerKey", "bankFingerprint", "version", "physicsVersion", "judgementVersion", "geometryVersion", "scoringVersion", "trainingBankPolicyVersion", "mode"] {
            fields[key] = value[key] ?? NSNull()
        }
        return try JSONSerialization.data(withJSONObject: fields, options: [.sortedKeys])
    }
    private static var successors: [Data: Double] = [:]
    private static func prepareSuccessors(_ db: OpaquePointer) throws {
        successors = [:]
        try read(db, "SELECT a.ZKIND,a.ZSOURCEPAYLOADSNAPSHOT,b.ZSOURCEPAYLOADSNAPSHOT FROM baseline.ZTRAININGSESSION a JOIN main.ZTRAININGSESSION b ON a.Z_PK=b.Z_PK WHERE a.ZSOURCEPAYLOADSNAPSHOT IS NOT NULL") { s in
            let old = blob(s, 1), new = blob(s, 2)
            let kind = String(cString: sqlite3_column_text(s, 0))
            guard ["separationPractice", "bankPractice", "kickPractice", "kBallPractice", "defensePractice", "twoBallPractice", "threeBallPractice", "jumpPractice", "massePractice"].contains(kind) else { return }
            let tree = try unpack(old), after = try unpack(new)
            guard tree["status"] as? String == "active", after["status"] as? String == "active",
                  facts(tree, kind: kind) == facts(after, kind: kind),
                  let updated = tree["updatedAt"] as? Double else { return }
            let key = try group(tree, kind: kind)
            successors[key] = max(successors[key] ?? -.infinity, updated)
        }
    }
    private static func newerUnchangedActiveExists(_ db: OpaquePointer, _ value: [String: Any], kind: String) throws -> Bool {
        guard let date = value["updatedAt"] as? Double else { return false }
        return (successors[try group(value, kind: kind)] ?? -.infinity) > date
    }
    static func storage(_ url: URL) throws -> [String: Int64] {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db = handle else { throw NSError(domain: "storage", code: 1) }
        defer { sqlite3_close(db) }
        var result: [String: Int64] = [:]
        for (key, query) in [("payloadBytes", "select sum(length(ZSOURCEPAYLOADSNAPSHOT)) from ZTRAININGSESSION"), ("pages", "pragma page_count"), ("freePages", "pragma freelist_count"), ("pageSize", "pragma page_size")] {
            try read(db, query) { result[key] = sqlite3_column_int64($0, 0) }
        }
        return result
    }
    static func summaryRows(_ url: URL) throws -> [Int64: String] {
        var handle: OpaquePointer?
        guard sqlite3_open_v2(url.path, &handle, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, let db = handle else { throw NSError(domain: "summarySnapshot", code: 1) }
        defer { sqlite3_close(db) }
        return try rows(db, "ZTRAININGREADRECORD", schema: "main")
    }
    static func require(_ value: Bool, _ detail: String) throws {
        guard value else { throw NSError(domain: "V78.replay." + detail, code: 1) }
    }
    static func read(_ db: OpaquePointer, _ sql: String, body: (OpaquePointer) throws -> Void) throws {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw NSError(domain: "V78.replay.SQL", code: 1, userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
        }
        defer { sqlite3_finalize(statement) }
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { break }
            guard status == SQLITE_ROW else {
                throw NSError(domain: "V78.replay.SQLstep", code: Int(status),
                              userInfo: [NSLocalizedDescriptionKey: String(cString: sqlite3_errmsg(db))])
            }
            try body(statement)
        }
    }
    static func blob(_ s: OpaquePointer, _ column: Int32) -> Data {
        let count = Int(sqlite3_column_bytes(s, column))
        return count == 0 ? Data() : Data(bytes: sqlite3_column_blob(s, column)!, count: count)
    }
    static func hash(_ data: Data) -> String { SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined() }
    static func rows(_ db: OpaquePointer, _ table: String, schema: String) throws -> [Int64: String] {
        var result: [Int64: String] = [:]
        try read(db, "SELECT * FROM \(schema).\"\(table)\"") { s in
            var fields: [String: String] = [:], id: Int64 = -1
            for i in 0..<sqlite3_column_count(s) {
                let name = String(cString: sqlite3_column_name(s, i))
                if name == "Z_PK" { id = sqlite3_column_int64(s, i) }
                if name == "Z_OPT" || (table == "ZTRAININGSESSION" && name == "ZSOURCEPAYLOADSNAPSHOT") { continue }
                let value: String
                switch sqlite3_column_type(s, i) {
                case SQLITE_INTEGER: value = "i:\(sqlite3_column_int64(s, i))"
                case SQLITE_FLOAT: value = "f:\(sqlite3_column_double(s, i).bitPattern)"
                case SQLITE_TEXT: value = "t:" + String(cString: sqlite3_column_text(s, i))
                case SQLITE_BLOB: value = "b:" + hash(blob(s, i))
                default: value = "null"
                }
                fields[name] = value
            }
            result[id] = hash(try JSONSerialization.data(withJSONObject: fields, options: .sortedKeys))
        }
        return result
    }
    static func unpack(_ data: Data) throws -> [String: Any] {
        let compressed = ["SP01", "TB01", "3B01", "BP01", "KP01", "KB01", "DP01", "SQ01"].contains(String(data: data.prefix(4), encoding: .utf8) ?? "")
        let raw = compressed ? try (Data(data.dropFirst(4)) as NSData).decompressed(using: .lzfse) as Data : data
        guard let tree = try JSONSerialization.jsonObject(with: raw) as? [String: Any] else { throw NSError(domain: "V78.replay.JSON", code: 1) }
        return tree
    }
    // Independent allowlist based on lifecycle, never calls the production editor.
    static func facts(_ input: [String: Any], kind: String) -> NSDictionary {
        var value = input
        let closed = input["status"] as? String != "active"
        func strip(_ object: Any?, keys: [String]) -> Any? {
            guard var object = object as? [String: Any] else { return object }
            for key in keys { object.removeValue(forKey: key) }; return object
        }
        let planar = ["trajectory", "frames", "captures", "sounds", "replayDiscarded"]
        let display = ["initialPoses", "finalPoses", "viewBookmark", "shotBookmark"]
        if kind == "separationPractice" {
            let questions = input["questions"] as? [[String: Any]] ?? []
            let cursor = input["cursor"] as? Int ?? -1
            let current = questions.indices.contains(cursor) ? questions[cursor]["id"] as? String : nil
            value["attempts"] = (input["attempts"] as? [[String: Any]])?.map { row -> Any in
                closed || row["questionID"] as? String != current ? strip(row, keys: planar)! : row
            }
            if closed { value["latestShot"] = strip(value["latestShot"], keys: planar) }
        } else if closed, var latest = value["latestShot"] as? [String: Any] {
            latest["physical"] = strip(latest["physical"], keys: ["jumpPractice", "massePractice"].contains(kind) ? ["paths", "sounds", "camera", "replayDiscarded"] : planar)
            value["latestShot"] = latest
        }
        if closed {
            for key in ["jumpPractice", "massePractice"].contains(kind) ? ["bookmark"] : display { value.removeValue(forKey: key) }
            if kind == "threeBallPractice", var checkpoint = value["firstStageCheckpoint"] as? [String: Any] {
                for key in display { checkpoint.removeValue(forKey: key) }
                if var shot = checkpoint["shot"] as? [String: Any] { shot["physical"] = strip(shot["physical"], keys: planar); checkpoint["shot"] = shot }
                value["firstStageCheckpoint"] = checkpoint
            }
        }
        return value as NSDictionary
    }
    static func compare(original: URL, candidate: URL, expectedQueueOwners: Set<String> = ["account:v53-server-user"],
                        maintainedSummaries: [Int64: String]? = nil) throws -> (changed: Int, bytes: Int, tables: Int) {
        var pointer: OpaquePointer?
        try require(sqlite3_open_v2(candidate.path, &pointer, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK, "open")
        guard let db = pointer else { throw NSError(domain: "V78.replay.open", code: 1) }; defer { sqlite3_close(db) }
        // The frozen fixture is a checkpointed, single-file DB in the read-only
        // test bundle. Immutable opens must not attempt to create WAL/SHM there.
        let baseline = original.absoluteString + "?mode=ro&immutable=1"
        try read(db, "ATTACH DATABASE '\(baseline.replacingOccurrences(of: "'", with: "''"))' AS baseline") { _ in }
        var tables: [String] = []
        try read(db, "SELECT name FROM sqlite_master WHERE type='table' AND name GLOB 'Z*'") { s in
            let name = String(cString: sqlite3_column_text(s, 0))
            if !["Z_METADATA", "Z_PRIMARYKEY", "Z_MODELCACHE", "ZTRAININGREADRECORD"].contains(name) { tables.append(name) }
        }
        try require(tables.count == 11, "businessTableCount")
        for table in tables where table != "ZSYNCPENDINGITEM" {
            try require(try rows(db, table, schema: "main") == rows(db, table, schema: "baseline"), "allColumns/" + table)
        }
        try prepareSuccessors(db)
        var ids = Set<Data>(), sourceOwners: [Data: String] = [:], changed = 0, bytes = 0
        try read(db, "SELECT a.ZID,a.ZKIND,a.ZSOURCEPAYLOADSNAPSHOT,b.ZSOURCEPAYLOADSNAPSHOT,a.ZOWNERKEY FROM baseline.ZTRAININGSESSION a JOIN main.ZTRAININGSESSION b ON a.Z_PK=b.Z_PK") { s in
            let old = blob(s, 2), new = blob(s, 3)
            guard old != new else { return }
            let kind = String(cString: sqlite3_column_text(s, 1))
            try require(["separationPractice", "bankPractice", "kickPractice", "kBallPractice", "defensePractice", "twoBallPractice", "threeBallPractice", "jumpPractice", "massePractice"].contains(kind), "changedKind")
            let oldJSON = try unpack(old), newJSON = try unpack(new)
            var normalized = oldJSON
            if oldJSON["status"] as? String == "active", newJSON["status"] as? String == "ended" {
                try require(try newerUnchangedActiveExists(db, oldJSON, kind: kind), "supersededProof/" + kind)
                normalized["status"] = "ended"
            }
            try require(facts(normalized, kind: kind) == facts(newJSON, kind: kind), "allPayloadFacts/" + kind)
            try require(new.count < old.count, "payloadShrank")
            let id = blob(s, 0), owner = String(cString: sqlite3_column_text(s, 4))
            try require(sourceOwners.updateValue(owner, forKey: id) == nil, "uniqueChangedSourceIDs")
            ids.insert(id); changed += 1; bytes += old.count - new.count
        }
        let oldSummaries = try rows(db, "ZTRAININGREADRECORD", schema: "baseline")
        let newSummaries = try rows(db, "ZTRAININGREADRECORD", schema: "main")
        // Already decoded baseline summaries must survive both backfill and
        // cleanup unchanged. Every warmed row must survive cleanup unchanged.
        try read(db, "SELECT Z_PK FROM baseline.ZTRAININGREADRECORD WHERE ZSTATE != 'pending'") { s in
            let key = sqlite3_column_int64(s, 0)
            try require(newSummaries[key] == oldSummaries[key], "allOriginalReadySummariesExact")
        }
        for (key, hash) in maintainedSummaries ?? oldSummaries { try require(newSummaries[key] == hash, "allMaintainedSummariesExact") }
        let oldQueue = try rows(db, "ZSYNCPENDINGITEM", schema: "baseline"), newQueue = try rows(db, "ZSYNCPENDINGITEM", schema: "main")
        for (key, value) in oldQueue { try require(newQueue[key] == value, "oldQueueUnchanged") }
        var queued = Set<Data>(), inserted = 0
        try read(db, "SELECT Z_PK,ZENTITYID,ZOPERATION,ZOWNERKEY,ZENTITYTYPE FROM main.ZSYNCPENDINGITEM") { s in
            if oldQueue[sqlite3_column_int64(s, 0)] != nil { return }
            let id = blob(s, 1)
            try require(String(cString: sqlite3_column_text(s, 2)) == "update", "queueOnlyUpdates")
            let owner = String(cString: sqlite3_column_text(s, 3))
            try require(expectedQueueOwners.contains(owner) && sourceOwners[id] == owner, "queueOwnerMatchesSource")
            try require(String(cString: sqlite3_column_text(s, 4)) == "TrainingSession", "queueEntity")
            try require(ids.contains(id) && queued.insert(id).inserted, "queueMatchesChangedRows")
            inserted += 1
        }
        try require(inserted == changed && queued == ids, "queueExactMembership")
        return (changed, bytes, tables.count)
    }
}
