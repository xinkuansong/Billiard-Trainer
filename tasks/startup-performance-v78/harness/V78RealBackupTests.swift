// Offline rehearsal of a stopped, hashed phone backup. No auth/network/UI bootstrap.
@MainActor final class V78RealBackupTests: XCTestCase {
    func testRealBackupRetentionPreservesHistoryAndStatistics() async throws {
        let root = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("v78-real-backup")
        XCTAssertTrue(FileManager.default.fileExists(atPath: root.appendingPathComponent("staged.json").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: root.appendingPathComponent("result.json").path))
        let schema = ModelContainerFactory.currentSchema
        let url = root.appendingPathComponent("working/default.store")
        let container = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        let context = ModelContext(container); context.autosaveEnabled = false
        let originals = try context.fetch(FetchDescriptor<TrainingSession>())
        XCTAssertEqual(originals.count, 1362)
        let owners = Set(originals.map(\.ownerKey))
        XCTAssertEqual(owners.count, 2)
        let now = Date(), calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let drills = await DrillContentService.shared.loadFallbackDrills()
        let mapping = Dictionary(uniqueKeysWithValues: drills.map { ($0.id, $0.category) })
        var changed = 0, bytes = 0, scanned = 0, verifiedSummaries = 0, retainedUnreadable = 0
        for owner in owners.sorted() {
            let lease = TrainingReadLease(ownerKey: owner)
            let worker = await TrainingReadStore.make(container: container)
            var steps = 0
            while true {
                let progress = try await worker.step(lease: lease)
                steps += 1; XCTAssertLessThan(steps, 10_000)
                if progress.complete { break }
            }
            let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "real-backup-offline")
            func summaries() async throws -> [UUID: Data] {
                var result: [UUID: Data] = [:], after = ""
                let generation = TrainingReadCommit.generation(in: container)
                repeat {
                    let page = try await worker.page(lease: lease, after: after, generation: generation, limit: 128, entity: "TrainingSession")
                    XCTAssertTrue(page.pendingKeys.isEmpty)
                    for row in page.sessions {
                        var value = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(row)) as? [String: Any])
                        value.removeValue(forKey: "sourceRevision")
                        XCTAssertNil(result.updateValue(try JSONSerialization.data(withJSONObject: value, options: .sortedKeys), forKey: row.key.id))
                    }
                    guard let next = page.nextKey else { break }; after = next
                } while true
                return result
            }
            func statistics() async throws -> [TrainingStatisticsReadSummary] {
                var result: [TrainingStatisticsReadSummary] = []
                for range in [TrainingStatisticsRange.week, .month, .year] {
                    let component: Calendar.Component = range == .week ? .day : range == .month ? .month : .year
                    let start = calendar.date(byAdding: component, value: range == .week ? -6 : -1, to: today)!
                    let prior = calendar.date(byAdding: component, value: range == .week ? -13 : -2, to: today)!
                    let stats = try await TrainingAnalyticsRead.statistics(store: worker, lease: lease,
                        generation: TrainingReadCommit.generation(in: container), scope: scope,
                        start: start, previousStart: prior, range: range, mapping: mapping)
                    try V78RealStatisticsOracle.verify(stats, sessions: originals.filter { $0.ownerKey == owner }, mapping: mapping)
                    result.append(stats)
                }
                return result
            }
            let before = try await summaries(), statsBefore = try await statistics()
            verifiedSummaries += before.count
            let overviewBefore = try await TrainingOverviewRead.load(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope)
            let cognitiveBefore = try await TrainingAnalyticsRead.cognitive(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope, start: nil, quizType: nil, cohort: nil)
            while true {
                let progress = try await PracticeReplayMaintenance.step(container: container, lease: lease)
                scanned += progress.scanned; changed += progress.changed; bytes += progress.bytesRemoved
                retainedUnreadable += progress.rejected
                if progress.complete { break }
            }
            let after = try await summaries(), statsAfter = try await statistics()
            XCTAssertTrue(after == before, "Every complete history/detail field remains identical")
            XCTAssertTrue(statsAfter == statsBefore, "All statistics fields remain identical")
            let overviewAfter = try await TrainingOverviewRead.load(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope)
            XCTAssertTrue(overviewAfter.home == overviewBefore.home && overviewAfter.library == overviewBefore.library)
            let cognitiveAfter = try await TrainingAnalyticsRead.cognitive(store: worker, lease: lease, generation: TrainingReadCommit.generation(in: container), scope: scope, start: nil, quizType: nil, cohort: nil)
            XCTAssertTrue(cognitiveAfter == cognitiveBefore)
            let reopened = try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
            let repeated = try await PracticeReplayMaintenance.step(container: reopened, lease: lease)
            XCTAssertTrue(repeated.complete); XCTAssertEqual(repeated.scanned, 0); XCTAssertEqual(repeated.changed, 0)
        }
        let audit = try ReplayScaleSQL.compare(original: root.appendingPathComponent("original/default.store"), candidate: url,
            expectedQueueOwners: owners)
        XCTAssertEqual(audit.changed, changed); XCTAssertEqual(audit.bytes, bytes)
        let result: [String: Any] = ["passed": true, "sourceSessions": originals.count, "ownersVerified": owners.count,
            "summaryCount": verifiedSummaries, "scanned": scanned, "changed": changed, "bytesRemoved": bytes,
            "businessTables": audit.tables, "retainedUnreadable": retainedUnreadable, "allStatisticsEqual": true, "legacyRawStatisticsEqual": true,
            "scope": "offline copy of stopped phone backup; original phone and cloud untouched"]
        try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys]).write(to: root.appendingPathComponent("result.json"), options: .atomic)
    }
}
