// Isolated diagnostic only. Requires stage_replay.py; never bundled in production.
import XCTest
import SwiftData
import SQLite3
import CryptoKit
@testable import CuePhys

@MainActor final class V78ReplayScaleTests: XCTestCase {
    func testThreeYearCleanupPreservesAllBusinessFactsAndStatistics() async throws {
        continueAfterFailure = false
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("v78-r2-L3")
        let url = root.appendingPathComponent("working/default.store")
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("staged.json").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("result.json").path), "Use a new staged input, never silently reuse a cleaned store")
        let schema = ModelContainerFactory.currentSchema
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let owner = "account:v53-server-user", lease = TrainingReadLease(ownerKey: "account:v53-server-user")
        let worker = await TrainingReadStore.make(container: container)
        let ready = try await worker.step(lease: lease)
        XCTAssertTrue(ready.complete); XCTAssertEqual(ready.decoded, 0)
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
        XCTAssertEqual(before.count, 32_850)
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
        XCTAssertEqual(scanned, 32_850); XCTAssertGreaterThan(changed, 0); XCTAssertEqual(rejected, 0)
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
        let reopened = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let repeatResult = try await PracticeReplayMaintenance.step(container: reopened, lease: lease)
        XCTAssertTrue(repeatResult.complete); XCTAssertEqual(repeatResult.scanned, 0); XCTAssertEqual(repeatResult.changed, 0)
        // All tables and every changed JSON payload have a separate, raw source oracle.
        let rawAudit = try ReplayScaleSQL.compare(original: root.appendingPathComponent("original/default.store"), candidate: url)
        XCTAssertEqual(rawAudit.changed, changed); XCTAssertEqual(rawAudit.bytes, bytes)
        try JSONSerialization.data(withJSONObject: ["passed": statsAfter == statsBefore, "rawIntegrityPassed": true,
            "statisticsEqual": statsAfter == statsBefore, "legacyPreCleanupRepeatEqual": unchangedInputStatistics == statsBefore,
            "scanned": scanned, "changed": changed, "bytesRemoved": bytes,
            "rejected": rejected, "cleanupSeconds": cleanupSeconds, "batchMS": timings, "tables": rawAudit.tables,
            "summaryCount": before.count, "statisticRanges": ["week", "month", "year"], "reopenScanned": repeatResult.scanned], options: [.prettyPrinted, .sortedKeys])
            .write(to: root.appendingPathComponent("result.json"), options: .atomic)
    }
}

private enum ReplayScaleSQL {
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
            try require(status == SQLITE_ROW, "SQLstep"); try body(statement)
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
    static func compare(original: URL, candidate: URL, expectedQueueOwners: Set<String> = ["account:v53-server-user"]) throws -> (changed: Int, bytes: Int, tables: Int) {
        var pointer: OpaquePointer?
        try require(sqlite3_open_v2(candidate.path, &pointer, SQLITE_OPEN_READONLY, nil) == SQLITE_OK, "open")
        guard let db = pointer else { throw NSError(domain: "V78.replay.open", code: 1) }; defer { sqlite3_close(db) }
        try read(db, "ATTACH DATABASE '\(original.path.replacingOccurrences(of: "'", with: "''"))' AS baseline") { _ in }
        var tables: [String] = []
        try read(db, "SELECT name FROM sqlite_master WHERE type='table' AND name GLOB 'Z*'") { s in
            let name = String(cString: sqlite3_column_text(s, 0))
            if !["Z_METADATA", "Z_PRIMARYKEY", "Z_MODELCACHE", "ZTRAININGREADRECORD"].contains(name) { tables.append(name) }
        }
        try require(tables.count == 11, "businessTableCount")
        for table in tables where table != "ZSYNCPENDINGITEM" {
            try require(try rows(db, table, schema: "main") == rows(db, table, schema: "baseline"), "allColumns/" + table)
        }
        var ids = Set<Data>(), sourceOwners: [Data: String] = [:], changed = 0, bytes = 0
        try read(db, "SELECT a.ZID,a.ZKIND,a.ZSOURCEPAYLOADSNAPSHOT,b.ZSOURCEPAYLOADSNAPSHOT,a.ZOWNERKEY FROM baseline.ZTRAININGSESSION a JOIN main.ZTRAININGSESSION b ON a.Z_PK=b.Z_PK") { s in
            let old = blob(s, 2), new = blob(s, 3)
            guard old != new else { return }
            let kind = String(cString: sqlite3_column_text(s, 1))
            try require(["separationPractice", "bankPractice", "kickPractice", "kBallPractice", "defensePractice", "twoBallPractice", "threeBallPractice", "jumpPractice", "massePractice"].contains(kind), "changedKind")
            let oldJSON = try unpack(old), newJSON = try unpack(new)
            try require(facts(oldJSON, kind: kind) == facts(newJSON, kind: kind), "allPayloadFacts/" + kind)
            try require(new.count < old.count, "payloadShrank")
            let id = blob(s, 0), owner = String(cString: sqlite3_column_text(s, 4))
            try require(sourceOwners.updateValue(owner, forKey: id) == nil, "uniqueChangedSourceIDs")
            ids.insert(id); changed += 1; bytes += old.count - new.count
        }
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
