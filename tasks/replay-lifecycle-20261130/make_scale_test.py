from pathlib import Path
R=Path(__file__).resolve().parents[2]
s=(R/'tasks/startup-performance-v78/harness/V78ReplayScaleTests.swift').read_text()
a=s.index('@MainActor final class');b=s.index('        let schema =',a)
s=s[:a]+'''@MainActor final class ReplayLibraryAuditTests: XCTestCase {
    func testThreeYearLibrary() async throws { try await audit("lifecycle-three-year", count: 32850) }
    func testRealPhoneBackup() async throws { try await audit("lifecycle-real", count: 1367) }
    private func audit(_ name: String, count: Int) async throws {
        continueAfterFailure = false
        let fixture = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "store"))
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(name + "-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: root.appendingPathComponent("working"), withIntermediateDirectories: true)
        let url = root.appendingPathComponent("working/default.store")
        try FileManager.default.copyItem(at: fixture, to: url)
''' +s[b:]
s=s.replace('''        let owner = "account:v53-server-user", lease = TrainingReadLease(ownerKey: "account:v53-server-user")
''','''        let context = ModelContext(container); context.autosaveEnabled = false
        var ownerQuery = FetchDescriptor<TrainingSession>(); ownerQuery.propertiesToFetch = [\\.ownerKey]
        let owners = Set(try context.fetch(ownerQuery).map(\\.ownerKey))
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), count)
        var totalChanged = 0, totalBytes = 0, totalSummaries = 0
        for owner in owners.sorted() {
        let lease = TrainingReadLease(ownerKey: owner)
''')
s=s.replace('''        let ready = try await worker.step(lease: lease)
        XCTAssertTrue(ready.complete); XCTAssertEqual(ready.decoded, 0)''','''        while !(try await worker.step(lease: lease)).complete { await Task.yield() }''')
s=s.replace('XCTAssertEqual(before.count, 32_850)','totalSummaries += before.count')
s=s.replace('XCTAssertEqual(scanned, 32_850); XCTAssertGreaterThan(changed, 0); XCTAssertEqual(rejected, 0)','XCTAssertGreaterThanOrEqual(scanned, before.count)\n        totalChanged += changed; totalBytes += bytes')
s=s.replace('''        let rawAudit = try ReplayScaleSQL.compare(original: root.appendingPathComponent("original/default.store"), candidate: url)
        XCTAssertEqual(rawAudit.changed, changed); XCTAssertEqual(rawAudit.bytes, bytes)''','''        let report: [String: Any] = ["statisticsEqual": statsAfter == statsBefore, "summaryCount": before.count,
            "scanned": scanned, "changed": changed, "bytesRemoved": bytes, "cleanupSeconds": cleanupSeconds,
            "batches": timings.count, "maxBatchMS": timings.max() ?? 0, "rejected": rejected]
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = name + "-owner-audit"; attachment.lifetime = .keepAlways; add(attachment)
        }
        XCTAssertEqual(totalSummaries, count)
        let rawAudit = try ReplayScaleSQL.compare(original: fixture, candidate: url, expectedQueueOwners: owners)
        XCTAssertEqual(rawAudit.changed, totalChanged); XCTAssertEqual(rawAudit.bytes, totalBytes)
        let report: [String: Any] = ["name": name, "passed": true, "records": count, "owners": owners.count,
            "changed": totalChanged, "bytesRemoved": totalBytes, "businessTables": rawAudit.tables,
            "sourceFileBytes": try fixture.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0,
            "workingFileBytes": try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0,
            "storage": try ReplayScaleSQL.storage(url)]
        let attachment = XCTAttachment(data: try JSONSerialization.data(withJSONObject: report, options: [.sortedKeys]), uniformTypeIdentifier: "public.json")
        attachment.name = name + "-full-audit"; attachment.lifetime = .keepAlways; add(attachment)
        print("REPLAY_LIBRARY_AUDIT", report)''')
a=s.index('        try JSONSerialization.data(withJSONObject: ["passed": statsAfter');b=s.index('\n    }\n}',a);s=s[:a]+s[b:]
# Allow status transition only with an independent newer-active proof, then
# compare every other non-playback JSON field exactly.
s=s.replace('''            try require(facts(oldJSON, kind: kind) == facts(newJSON, kind: kind), "allPayloadFacts/" + kind)''','''            var normalized = oldJSON
            if oldJSON["status"] as? String == "active", newJSON["status"] as? String == "ended" {
                try require(try newerUnchangedActiveExists(db, oldJSON, kind: kind), "supersededProof/" + kind)
                normalized["status"] = "ended"
            }
            try require(facts(normalized, kind: kind) == facts(newJSON, kind: kind), "allPayloadFacts/" + kind)''')
anchor='    static func require(_ value: Bool, _ detail: String) throws {'
s=s.replace(anchor,'''    private static func group(_ value: [String: Any], kind: String) throws -> Data {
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
            guard old == new else { return }
            let tree = try unpack(old)
            guard tree["status"] as? String == "active", let updated = tree["updatedAt"] as? Double else { return }
            let kind = String(cString: sqlite3_column_text(s, 0)), key = try group(tree, kind: kind)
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
'''+anchor)
s=s.replace('''        var ids = Set<Data>(), sourceOwners:''','''        try prepareSuccessors(db)
        var ids = Set<Data>(), sourceOwners:''')
# Existing summary rows are compared as well; only derived V2 cursor may be new.
s=s.replace('''        let oldQueue = try rows''','''        let oldSummaries = try rows(db, "ZTRAININGREADRECORD", schema: "baseline")
        let newSummaries = try rows(db, "ZTRAININGREADRECORD", schema: "main")
        for (key, hash) in oldSummaries { try require(newSummaries[key] == hash, "allOriginalSummariesExact") }
        let oldQueue = try rows''')
(R/'tasks/replay-lifecycle-20261130/ReplayLibraryAuditTests.swift').write_text(s)
