import XCTest
import SwiftData
@testable import CuePhys

@MainActor final class TrainingHistoryReadTests: XCTestCase {
    private let owner = "account:history-read-tests"
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return value
    }
    private var now: Date { calendar.date(from: .init(year: 2026, month: 11, day: 27, hour: 12))! }
    private func makeContainer() throws -> ModelContainer {
        try ModelContainer(for: Schema(versionedSchema: QiuJiSchemaV7.self),
                           configurations: ModelConfiguration(isStoredInMemoryOnly: true))
    }
    @discardableResult private func add(_ context: ModelContext, date: Date, kind: String = "drill",
                                        ownerKey: String? = nil) -> TrainingSession {
        let row = TrainingSession(kind: kind, ownerKey: ownerKey ?? owner)
        row.date = date; context.insert(row); return row
    }

    func testDateRangeAndPaginationExcludeOldHistoryAndHaveNoGapsOrDuplicates() async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        for index in 0..<400 { add(context, date: now.addingTimeInterval(-Double(index + 400) * 86400)) }
        var expected: [TrainingSession] = []
        for index in 0..<151 { expected.append(add(context, date: now.addingTimeInterval(Double(index / 3)))) }
        add(context, date: now, ownerKey: "account:other")
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "test")
        let generation = TrainingReadCommit.generation(in: container)
        let month = try await TrainingHistoryRead.month(store: worker, lease: lease, generation: generation,
            scope: scope, range: calendar.dateInterval(of: .month, for: now)!, mapping: [:])
        XCTAssertEqual(month.days.count, 1)
        XCTAssertEqual(month.rowsRead, 151, "Older history and other owners must not be materialized")
        var cursor: TrainingHistoryCursor?, ids: [UUID] = [], sizes: [Int] = []
        repeat {
            let page = try await TrainingHistoryRead.day(store: worker, lease: lease, generation: generation,
                scope: scope, range: calendar.dateInterval(of: .day, for: now)!, cursor: cursor)
            ids += page.rows.map { $0.key.id }; sizes.append(page.rows.count); cursor = page.nextCursor
        } while cursor != nil
        let sorted = expected.sorted { $0.date == $1.date ? $0.id.uuidString < $1.id.uuidString : $0.date > $1.date }
        XCTAssertEqual(ids, sorted.map(\.id)); XCTAssertEqual(Set(ids).count, 151)
        XCTAssertEqual(sizes, [64, 64, 23])
        context.deleteTrainingModel(expected[0]); add(context, date: now.addingTimeInterval(100))
        try context.saveTrainingChanges()
        do {
            _ = try await TrainingHistoryRead.day(store: worker, lease: lease, generation: generation,
                scope: scope, range: calendar.dateInterval(of: .day, for: now)!, cursor: nil)
            XCTFail("A page from before a same-count replacement must be rejected")
        } catch TrainingReadCache<String, Int>.Failure.staleRevision { }
    }

    func testManualCivilDateAndCognitiveEndDateUseDifferentDayAndSortKeys() async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        var cal = calendar; cal.timeZone = TimeZone(identifier: "Pacific/Kiritimati")!
        let day = cal.date(from: .init(year: 2026, month: 11, day: 27))!
        let morning = add(context, date: day.addingTimeInterval(9 * 3600))
        let afternoon = add(context, date: day.addingTimeInterval(15 * 3600))
        let manual = add(context, date: now.addingTimeInterval(-400 * 86400))
        manual.sourceKind = "manualTraining"; manual.sourcePayloadVersion = 1
        manual.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(year: 2026, month: 11, day: 27))
        let cognitive = add(context, date: day.addingTimeInterval(8 * 3600), kind: "cognitive")
        let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner",
                                    sessionId: cognitive.id, ownerKey: owner)
        answer.date = day.addingTimeInterval(30 * 3600); context.insert(answer)
        add(context, date: day.addingTimeInterval(-1)); add(context, date: day.addingTimeInterval(86400))
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let scope = TrainingReadScope(ownerKey: owner, now: day, calendar: cal, contentVersion: "test")
        var cursor: TrainingHistoryCursor?, ids: [UUID] = []
        repeat {
            let page = try await TrainingHistoryRead.day(store: worker, lease: lease,
                generation: TrainingReadCommit.generation(in: container), scope: scope,
                range: cal.dateInterval(of: .day, for: day)!, cursor: cursor, limit: 1)
            ids += page.rows.map { $0.key.id }; cursor = page.nextCursor
        } while cursor != nil
        XCTAssertEqual(ids, [cognitive.id, afternoon.id, manual.id, morning.id])
    }

    func testUnreadableAndUnknownRecordsDoNotPretendToBeHistoryActivity() async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        add(context, date: now, kind: "future-unknown-kind")
        let broken = add(context, date: now, kind: "twoBallPractice")
        broken.sourcePayloadSnapshot = Data("invalid payload".utf8); broken.sourcePayloadVersion = 1
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        for _ in 0..<100 { if try await worker.step(lease: lease).complete { break } }
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "test")
        let value = try await TrainingHistoryRead.month(store: worker, lease: lease,
            generation: TrainingReadCommit.generation(in: container), scope: scope,
            range: calendar.dateInterval(of: .month, for: now)!, mapping: [:])
        XCTAssertFalse(value.availability.hasRecords); XCTAssertTrue(value.days.isEmpty)
        XCTAssertEqual(value.availability.unreadable, ["twoBallPractice": 1])
        XCTAssertEqual(broken.sourcePayloadSnapshot, Data("invalid payload".utf8))
    }

    func testMissingDetailsAreScopedByMonthOwnerAndSourceDayAndDisappearAfterDeletion() async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        let month = calendar.dateInterval(of: .month, for: now)!
        let kinds = ["simulatedAccuracy", "separationPractice", "twoBallPractice", "threeBallPractice",
            "kBallPractice", "kickPractice", "bankPractice", "defensePractice", "massePractice", "jumpPractice"]
        var missing: [TrainingSession] = []
        for kind in kinds {
            missing.append(add(context, date: now, kind: kind))
            add(context, date: month.start.addingTimeInterval(-1), kind: kind)
            add(context, date: month.end, kind: kind)
            add(context, date: now, kind: kind, ownerKey: "account:foreign")
        }
        let valid = add(context, date: now); valid.totalDurationMinutes = 12
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        for _ in 0..<100 { if try await worker.step(lease: lease).complete { break } }
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "v77")
        func read() async throws -> TrainingHistoryMonth {
            try await TrainingHistoryRead.month(store: worker, lease: lease,
                generation: TrainingReadCommit.generation(in: container), scope: scope, range: month, mapping: [:])
        }
        let before = try await read()
        XCTAssertEqual(before.availability.unreadable, Dictionary(uniqueKeysWithValues: kinds.map { ($0, 1) }))
        XCTAssertEqual(before.availability.allUnreadable, Dictionary(uniqueKeysWithValues: kinds.map { ($0, 3) }))
        XCTAssertEqual(before.availability.unreadableByDay, [calendar.startOfDay(for: now): 10])
        XCTAssertEqual(before.days.count, 1)
        let day = try await TrainingHistoryRead.day(store: worker, lease: lease,
            generation: TrainingReadCommit.generation(in: container), scope: scope,
            range: calendar.dateInterval(of: .day, for: now)!, cursor: nil)
        XCTAssertEqual(day.rows.map(\.key.id), [valid.id])
        XCTAssertTrue(missing.allSatisfy { $0.sourcePayloadSnapshot == nil })
        for row in missing { context.deleteTrainingModel(row) }
        try context.saveTrainingChanges()
        let after = try await read()
        XCTAssertTrue(after.availability.unreadable.isEmpty)
        XCTAssertTrue(after.availability.unreadableByDay.isEmpty)
        XCTAssertEqual(after.availability.allUnreadable.values.reduce(0, +), 20)
        XCTAssertEqual(valid.totalDurationMinutes, 12)
    }

    func testCalendarMarkersPreservePriorityAndRespondToCategoryMappingChanges() async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        func day(_ offset: Int) -> Date { calendar.date(byAdding: .day, value: offset, to: now)! }
        func manual(_ offset: Int) throws {
            let row = add(context, date: now.addingTimeInterval(-400 * 86400))
            row.sourceKind = "manualTraining"; row.sourcePayloadVersion = 1
            row.sourcePayloadSnapshot = try JSONEncoder().encode(ManualTrainingSource(
                year: 2026, month: 11, day: 27 + offset))
        }
        let formal = add(context, date: day(0))
        for (index, id) in ["accuracy-a", "accuracy-b", "positioning-a"].enumerated() {
            let entry = DrillEntry(drillId: id, drillNameZh: "保存的项目标题", orderIndex: index)
            context.insert(entry); entry.session = formal; formal.drillEntries.append(entry)
        }
        try manual(0); try manual(-1)
        for offset in [0, -1, -2] { add(context, date: day(offset), kind: "cognitive") }
        for offset in [0, -1, -2, -3] { add(context, date: day(offset), kind: "tool") }
        try context.saveTrainingChanges()
        let worker = await TrainingReadStore.make(container: container), lease = TrainingReadLease(ownerKey: owner)
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: "mapping-1")
        let generation = TrainingReadCommit.generation(in: container)
        let range = calendar.dateInterval(of: .month, for: now)!
        let month = try await TrainingHistoryRead.month(store: worker, lease: lease, generation: generation,
            scope: scope, range: range,
            mapping: ["accuracy-a":"accuracy", "accuracy-b":"accuracy", "positioning-a":"positioning"])
        XCTAssertEqual(month.days[calendar.startOfDay(for: day(0))]?.label, "准度")
        XCTAssertEqual(month.days[calendar.startOfDay(for: day(-1))]?.label, "补记")
        XCTAssertEqual(month.days[calendar.startOfDay(for: day(-2))]?.label, "角度")
        XCTAssertEqual(month.days[calendar.startOfDay(for: day(-3))]?.label, "工具")
        XCTAssertEqual(month.days[calendar.startOfDay(for: day(-3))]?.isToolActivity, true)
        XCTAssertEqual(month.days.count, 4)
        let changed = try await TrainingHistoryRead.month(store: worker, lease: lease, generation: generation,
            scope: scope, range: range, mapping: [:])
        XCTAssertEqual(changed.days[calendar.startOfDay(for: now)]?.label, "综合")
        let page = try await TrainingHistoryRead.day(store: worker, lease: lease, generation: generation,
            scope: scope, range: calendar.dateInterval(of: .day, for: day(-2))!, cursor: nil)
        let cognitive = try XCTUnwrap(page.rows.first { $0.kind == "cognitive" })
        XCTAssertEqual(cognitive.measurement?.firstAnswerCount, 0)
        XCTAssertNil(cognitive.measurement?.averageError)
        XCTAssertEqual(formal.drillEntries.map(\.drillNameZh), Array(repeating: "保存的项目标题", count: 3))
    }

    func testCognitiveDetailFetchesOnlyTheSelectedRecordAndOwner() throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        let wanted = add(context, date: now, kind: "cognitive")
        wanted.note = "当时的训练标题"
        let other = add(context, date: now, kind: "cognitive")
        var selected: [UUID] = []
        for index in 0..<30 {
            let answer = AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner",
                sessionId: index < 2 ? wanted.id : other.id, ownerKey: owner)
            answer.date = now.addingTimeInterval(Double(index)); context.insert(answer)
            if index < 2 { selected.append(answer.id) }
        }
        context.insert(AngleTestResult(actualAngle: 30, userAngle: 31, pocketType: "corner",
            sessionId: wanted.id, ownerKey: "account:other"))
        try context.saveTrainingChanges()
        let detail = try XCTUnwrap(HistoryCognitiveDetailLoader.load(id: wanted.id, ownerKey: owner, context: context))
        XCTAssertEqual(detail.displayNameZh, "当时的训练标题"); XCTAssertEqual(detail.results.map(\.id), selected)
        XCTAssertNil(try HistoryCognitiveDetailLoader.load(id: wanted.id, ownerKey: "account:other", context: context))
        XCTAssertNil(try HistoryCognitiveDetailLoader.load(id: UUID(), ownerKey: owner, context: context))
    }

    func testPageStateSurvivesReturnAndResetsAfterSameCountEditOrDateChange() async throws {
        let container = try makeContainer(), context = ModelContext(container)
        context.autosaveEnabled = false
        let original = (0..<130).map { add(context, date: now.addingTimeInterval(Double($0))) }
        try context.saveTrainingChanges()
        let suite = "history-page-" + UUID().uuidString
        // Use a dedicated preferences domain; never touch the app's owner or backfill flags.
        let ownedDefaults = UserDefaults(suiteName: suite)!
        defer { ownedDefaults.removePersistentDomain(forName: suite) }
        ownedDefaults.set(true, forKey: CognitiveSessionBackfill.completedFlagKey)
        let ownerContext = CurrentOwnerContext(defaults: ownedDefaults); ownerContext.setOwnerKey(owner)
        let service = TrainingReadService(container: container, owner: ownerContext, defaults: ownedDefaults)
        service.setActive(true); defer { service.setActive(false) }
        func prepared() async throws {
            for _ in 0..<2000 {
                if !service.isPreparing { break }
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            XCTAssertFalse(service.isPreparing); XCTAssertFalse(service.preparationFailed)
        }
        try await prepared()
        let vm = HistoryViewModel(); vm.selectedDate = now
        await vm.loadReadCategories()
        let scope = TrainingReadScope(ownerKey: owner, now: now, calendar: calendar, contentVersion: vm.readContentVersion)
        await vm.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(vm.readRows.count, 64)
        let first = Set(vm.readRows.map { $0.key.id })
        vm.nextReadPage(); await vm.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(vm.readPageIndex, 1); XCTAssertEqual(vm.readRows.count, 64)
        let second = vm.readRows.map { $0.key.id }; XCTAssertTrue(first.isDisjoint(with: second))
        await vm.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(vm.readRows.map { $0.key.id }, second); XCTAssertEqual(vm.readPageIndex, 1)
        // Ordinary return preserves page two. An explicit visit from a saved
        // training summary should reveal the first page even on the same day.
        vm.focusSavedTraining(at: now)
        await vm.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(vm.readPageIndex, 0)
        XCTAssertEqual(Set(vm.readRows.map { $0.key.id }), first)
        vm.nextReadPage()
        await vm.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(vm.readRows.map { $0.key.id }, second)
        XCTAssertEqual(vm.readPageIndex, 1)
        context.deleteTrainingModel(original[0]); let newest = add(context, date: now.addingTimeInterval(300))
        try context.saveTrainingChanges()
        for _ in 0..<100 where service.generation != TrainingReadCommit.generation(in: container) {
            try await Task.sleep(nanoseconds: 5_000_000)
        }
        try await prepared(); await vm.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(vm.readPageIndex, 0); XCTAssertEqual(vm.readRows.first?.key.id, newest.id)
        vm.selectedDate = now.addingTimeInterval(86400)
        await vm.loadReadDay(service: service, scope: scope)
        XCTAssertTrue(vm.readDayLoaded); XCTAssertTrue(vm.readRows.isEmpty); XCTAssertNil(vm.readNextCursor)
    }
}
