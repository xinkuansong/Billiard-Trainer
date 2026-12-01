import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class TrainingOverviewReadTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return value
    }
    private let owner = "account:overview-tests"
    private var now: Date { calendar.date(from: DateComponents(year: 2026, month: 11, day: 27, hour: 12))! }
    private func container() throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }

    func testTodayQueryKeepsCrossDayLinksButExcludesOtherHistoryAndOwners() throws {
        let container = try container(), context = ModelContext(container)
        context.autosaveEnabled = false
        let itemID = UUID()
        var all: [TrainingSession] = []
        for index in 0..<200 {
            let row = TrainingSession(ownerKey: owner)
            row.date = now.addingTimeInterval(-Double(index) * 86400)
            context.insert(row); all.append(row)
        }
        all[40].scheduleItemId = itemID
        let other = TrainingSession(ownerKey: "account:other")
        other.date = now; other.scheduleItemId = itemID; context.insert(other)
        let cognitive = TrainingSession(kind: "cognitive", ownerKey: owner)
        cognitive.date = now; context.insert(cognitive)
        try context.saveTrainingChanges()
        let selected = try TrainingTodayRead.sessions(in: context, ownerKey: owner, day: now,
            calendar: calendar, scheduleItemIDs: [itemID], sessionIDs: [all[90].id])
        XCTAssertEqual(Set(selected.map(\.id)), Set([all[0].id, all[40].id, all[90].id]))
        let nextDay = try TrainingTodayRead.sessions(in: context, ownerKey: owner,
            day: now.addingTimeInterval(86400), calendar: calendar, scheduleItemIDs: [], sessionIDs: [])
        XCTAssertTrue(nextDay.isEmpty)
    }

    func testStreamingOverviewReflectsSameCountEditsManualDatesAndDeletion() async throws {
        let container = try container(), context = ModelContext(container)
        context.autosaveEnabled = false
        let templateID = UUID()
        var sessions: [TrainingSession] = []
        for index in 0..<150 {
            let row = TrainingSession(ownerKey: owner)
            row.date = now.addingTimeInterval(-Double(index % 3) * 86400)
            row.planId = templateID.uuidString
            let entry = DrillEntry(drillId: "drill_c001", drillNameZh: "测试动作")
            context.insert(row); context.insert(entry)
            entry.session = row; row.drillEntries = [entry]
            sessions.append(row)
        }
        let manual = TrainingSession(ownerKey: owner)
        manual.date = now.addingTimeInterval(-100 * 86400)
        manual.sourceKind = "manualTraining"; manual.sourcePayloadVersion = 1
        manual.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(year: 2026, month: 11, day: 24))
        context.insert(manual)
        let other = TrainingSession(ownerKey: "account:other"); other.date = now; context.insert(other)
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container)
        let lease = TrainingReadLease(ownerKey: owner)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "tests")
        func read() async throws -> TrainingOverviewRead {
            try await TrainingOverviewRead.load(store: worker, lease: lease,
                generation: TrainingReadCommit.generation(in: container), scope: scope)
        }
        let initial = try await read()
        XCTAssertEqual(initial.library.practiceCounts, ["drill_c001": 150])
        XCTAssertEqual(initial.home.templateCounts, [templateID: 150])
        XCTAssertEqual(initial.home.currentStreak, 4)
        XCTAssertEqual(initial.home.daysSinceWeekStart, 4)
        sessions[0].drillEntries[0].drillId = "drill_c002"
        sessions[0].sourceKind = TodayScheduleSourceKind.libraryDrill
        try context.saveTrainingChanges()
        let edited = try await read()
        XCTAssertEqual(edited.library.practiceCounts, ["drill_c001": 149, "drill_c002": 1])
        XCTAssertEqual(edited.home.templateCounts, [templateID: 149])
        context.deleteTrainingModel(sessions[0]); try context.saveTrainingChanges()
        let deleted = try await read()
        XCTAssertEqual(deleted.library.practiceCounts, ["drill_c001": 149])
        XCTAssertEqual(deleted.home.currentStreak, 4)
    }

    func testTodaySnapshotRetainsValuesWithoutReadingDeletedModels() throws {
        let container = try container(), context = ModelContext(container)
        context.autosaveEnabled = false
        let row = TrainingSession(ownerKey: owner)
        row.date = now; row.totalDurationMinutes = 17
        let entry = DrillEntry(drillId: "drill_c001", drillNameZh: "保存时名称")
        let balls = DrillSet(setNumber: 1, targetBalls: 5)
        let games = DrillSet(setNumber: 2, targetBalls: 3, unitLabel: "局")
        context.insert(row); context.insert(entry); context.insert(balls); context.insert(games)
        entry.session = row; row.drillEntries = [entry]
        balls.entry = entry; games.entry = entry; entry.sets = [balls, games]
        try context.saveTrainingChanges()
        let id = row.id
        let snapshot = TrainingTodaySnapshot(TodayTrainingProjection.make(ownerKey: owner,
            schedules: [], sessions: [row], suggestion: nil, now: now, timeZone: calendar.timeZone))
        context.deleteTrainingModel(row); try context.saveTrainingChanges()
        context.processPendingChanges()
        XCTAssertEqual(snapshot.history.map(\.id), [id])
        XCTAssertEqual(snapshot.history.first?.entries.first?.drillNameZh, "保存时名称")
        XCTAssertEqual(snapshot.history.first?.entries.first?.dose, "2组 · 3局 · 5球")
        XCTAssertEqual(snapshot.totalCount, 1)
        XCTAssertEqual(snapshot.completedCount, 1)
        XCTAssertEqual(snapshot.recordedMinutes, 17)
        XCTAssertTrue(snapshot.allActionsCompleted)
        XCTAssertEqual(try context.fetchCount(FetchDescriptor<TrainingSession>()), 0)
    }
}
