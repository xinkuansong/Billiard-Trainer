import XCTest
import SwiftData
@testable import CuePhys

/// Run the identical commit/concurrency assertions against real SQLite stores.
/// Persist test stores for evidence; the managed simulator owns their lifecycle.
@MainActor private func v78DiskContainer() throws -> ModelContainer {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("v78-disk-" + UUID().uuidString)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let schema = Schema(versionedSchema: QiuJiSchemaV7.self)
    let url = folder.appendingPathComponent("training.store")
    print("V78_DISK_STORE", url.path)
    return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
}

@MainActor final class V78DiskCommitTests: TrainingReadCommitTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskReadStoreTests: TrainingReadStoreTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskPagedRestoreTests: V78PagedRestoreTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskReadAvailabilityTests: V78ReadAvailabilityTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskTrainingCompletionTests: V54TrainingTransactionTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

@MainActor final class V78DiskTrainingUtilitiesTests: TrainingUtilitiesTests {
    override func makeTestContainer() throws -> ModelContainer { try v78DiskContainer() }
}

/// Persist, release every writer, then reopen the SQLite file through the same
/// consumers used by the calendar, day list and overview/statistics cards.
@MainActor final class AccountDataDiskReopenTests: XCTestCase {
    func testReopenedStoreKeepsRelationshipsMarkersAndIndependentTotals() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("account-data-reopen-" + UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("training.store")
        let owner = "account:disk-reopen"
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        let day = try XCTUnwrap(calendar.date(from: .init(year: 2026, month: 12, day: 4, hour: 12)))
        func open() throws -> ModelContainer {
            let schema = Schema(versionedSchema: QiuJiSchemaV7.self)
            return try ModelContainer(for: schema, configurations: ModelConfiguration(schema: schema, url: url))
        }
        let drillID = UUID(), cognitiveID = UUID(), toolID = UUID(), answerID = UUID()
        func writeAndRelease() throws {
            let container = try open(), context = ModelContext(container)
            context.autosaveEnabled = false
            for (id, kind, minutes) in [(drillID, "drill", 7), (cognitiveID, "cognitive", 3), (toolID, "tool", 2)] {
                let row = TrainingSession(kind: kind, ownerKey: owner)
                row.id = id; row.date = day; row.totalDurationMinutes = minutes
                context.insert(row)
                if kind == "drill" {
                    let entry = DrillEntry(drillId: "disk-drill", drillNameZh: "磁盘练习")
                    let set = DrillSet(setNumber: 1, targetBalls: 10); set.madeBalls = 6
                    context.insert(entry); context.insert(set)
                    entry.session = row; row.drillEntries = [entry]; set.entry = entry; entry.sets = [set]
                }
            }
            let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner", sessionId: cognitiveID, ownerKey: owner)
            answer.id = answerID; answer.date = day; context.insert(answer)
            let foreign = TrainingSession(ownerKey: "account:other")
            foreign.date = day; foreign.totalDurationMinutes = 999; context.insert(foreign)
            try context.saveTrainingChanges()
        }
        try writeAndRelease()
        let reopened = try open(), reader = ModelContext(reopened)
        let rows = try reader.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate { $0.ownerKey == owner }))
        XCTAssertEqual(Set(rows.map(\.id)), [drillID, cognitiveID, toolID])
        let drill = try XCTUnwrap(rows.first { $0.id == drillID })
        XCTAssertEqual(drill.drillEntries.first?.drillId, "disk-drill")
        XCTAssertEqual(drill.drillEntries.first?.sets.first?.madeBalls, 6)
        let answers = try reader.fetch(FetchDescriptor<AngleTestResult>())
        XCTAssertEqual(answers.map(\.id), [answerID]); XCTAssertEqual(answers.first?.sessionId, cognitiveID)
        let store = await TrainingReadStore.make(container: reopened), lease = TrainingReadLease(ownerKey: owner)
        // Discovery also has durable completion state; run it after reopening.
        for _ in 0..<20 {
            _ = try await store.step(lease: lease)
            let ready = try await store.readiness(lease: lease, generation: TrainingReadCommit.generation(in: reopened))
            if ready.training && ready.cognitive { break }
        }
        let generation = TrainingReadCommit.generation(in: reopened)
        let scope = TrainingReadScope(ownerKey: owner, now: day, calendar: calendar, contentVersion: "disk-reopen")
        let monthRange = try XCTUnwrap(calendar.dateInterval(of: .month, for: day))
        let dayRange = try XCTUnwrap(calendar.dateInterval(of: .day, for: day))
        let month = try await TrainingHistoryRead.month(store: store, lease: lease, generation: generation,
            scope: scope, range: monthRange, mapping: ["disk-drill": "accuracy"])
        XCTAssertEqual(Set(month.days.keys), [dayRange.start])
        let list = try await TrainingHistoryRead.day(store: store, lease: lease, generation: generation,
            scope: scope, range: dayRange, cursor: nil)
        XCTAssertEqual(Set(list.rows.map { $0.key.id }), [drillID, cognitiveID, toolID])
        XCTAssertEqual(list.rows.reduce(0) { $0 + $1.durationMinutes }, 12)
        let overview = try await TrainingAnalyticsRead.monthly(store: store, lease: lease, generation: generation,
            scope: scope, interval: monthRange)
        XCTAssertEqual(overview.value.durationMinutes, 12); XCTAssertEqual(overview.value.activityDays, 1)
        let statistics = try await TrainingAnalyticsRead.statistics(store: store, lease: lease, generation: generation,
            scope: scope, start: calendar.date(byAdding: .day, value: -6, to: dayRange.start)!,
            previousStart: calendar.date(byAdding: .day, value: -13, to: dayRange.start)!,
            range: .week, mapping: ["disk-drill": "accuracy"])
        XCTAssertEqual(statistics.totalDurationMinutes, 10); XCTAssertEqual(statistics.minutesByKind.tool, 2)
        XCTAssertEqual(statistics.durationBars.reduce(0) { $0 + $1.minutes }, 10)
        XCTAssertEqual(statistics.categoryScores.first?.made, 6); XCTAssertEqual(statistics.categoryScores.first?.target, 10)
        print("ACCOUNT_DATA_REOPEN_STORE", url.path)
    }
}
