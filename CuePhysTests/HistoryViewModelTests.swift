import XCTest
import SwiftData
import Combine
@testable import CuePhys

@MainActor
final class HistoryViewModelTests: XCTestCase {

    private var vm: HistoryViewModel!

    override func setUp() {
        super.setUp()
        vm = HistoryViewModel()
    }

    override func tearDown() {
        vm = nil
        super.tearDown()
    }

    func testMonthNavigationClampsDayAndReturnsToTodayWithoutSplitState() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
            cal.date(from: .init(year: year, month: month, day: day))!
        }
        var clockReads = 0
        let model = HistoryViewModel(calendar: cal, now: { clockReads += 1; return date(2026, 12, 4) })
        XCTAssertEqual(clockReads, 1)
        model.selectedDate = date(2024, 1, 31)
        model.nextMonth()
        XCTAssertEqual(model.selectedDate, date(2024, 2, 29))
        XCTAssertEqual(model.currentMonth, date(2024, 2, 1))
        model.selectedDate = date(2025, 1, 31)
        model.nextMonth()
        XCTAssertEqual(model.selectedDate, date(2025, 2, 28))
        model.selectedDate = date(2026, 11, 30)
        model.nextMonth()
        XCTAssertEqual(model.selectedDate, date(2026, 12, 4))
        model.selectedDate = date(2026, 1, 31)
        model.previousMonth()
        XCTAssertEqual(model.selectedDate, date(2025, 12, 31))
        XCTAssertEqual(model.monthTitle, "2025年12月")
        XCTAssertTrue(model.weeksInMonth.flatMap { $0 }.contains { $0.isCurrentMonth && model.isSelected($0.date) })
    }

    func testChangingMonthResetsDailyPaginationAndRefreshKeepsSelection() async throws {
        let suite = "history-navigation-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(true, forKey: CognitiveSessionBackfill.completedFlagKey)
        let owner = CurrentOwnerContext(defaults: defaults)
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = ModelContext(container); context.autosaveEnabled = false
        let calendar = Calendar.current, now = Date()
        let previous = calendar.date(byAdding: .month, value: -1, to: calendar.startOfDay(for: now))!
        for _ in 0..<70 {
            let row = TrainingSession(ownerKey: owner.ownerKey); row.date = now; context.insert(row)
        }
        let older = TrainingSession(ownerKey: owner.ownerKey); older.date = previous; context.insert(older)
        try context.saveTrainingChanges()
        let service = TrainingReadService(container: container, owner: owner, defaults: defaults)
        service.setActive(true); defer { service.setActive(false) }
        let deadline = ContinuousClock.now + .seconds(10)
        while service.isPreparing && ContinuousClock.now < deadline { await Task.yield() }
        XCTAssertFalse(service.isPreparing)
        let model = HistoryViewModel(calendar: calendar, now: { now })
        await model.loadReadCategories()
        let scope = TrainingReadScope(ownerKey: owner.ownerKey, now: calendar.startOfDay(for: now), calendar: calendar, contentVersion: model.readContentVersion)
        await model.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(model.readRows.count, 64)
        XCTAssertNotNil(model.readNextCursor)
        model.nextReadPage()
        await model.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(model.readPageIndex, 1); XCTAssertEqual(model.readRows.count, 6)
        model.previousMonth()
        XCTAssertEqual(model.selectedDate, previous)
        XCTAssertEqual(model.readPageIndex, 0)
        XCTAssertTrue(model.readRows.isEmpty); XCTAssertNil(model.readNextCursor)
        await model.loadReadMonth(service: service, scope: scope)
        await model.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(model.readRows.map(\.key.id), [older.id])
        XCTAssertNotNil(model.readMonth?.days[previous])
        model.resetReadPage() // Same action used by the successful-restore notification.
        await model.loadReadMonth(service: service, scope: scope)
        await model.loadReadDay(service: service, scope: scope)
        XCTAssertEqual(model.selectedDate, previous)
        XCTAssertEqual(model.readRows.map(\.key.id), [older.id])
    }

    // MARK: - Initial State

    func test_initial_state() {
        XCTAssertTrue(vm.sessions.isEmpty)
        XCTAssertFalse(vm.isLoading)
        XCTAssertNil(vm.errorMessage)
    }

    // MARK: - datesWithSessions

    func test_datesWithSessions_empty() {
        XCTAssertTrue(vm.datesWithSessions.isEmpty)
    }

    func test_datesWithSessions_unique_days() {
        let cal = Calendar.current
        let today = Date()
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!

        vm.sessions = [
            makeSession(date: today),
            makeSession(date: today),
            makeSession(date: yesterday),
        ]

        XCTAssertEqual(vm.datesWithSessions.count, 2)
    }

    // MARK: - selectedDateSessions

    func test_selectedDateSessions_filters_by_selected_date() {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!

        let s1 = makeSession(date: today.addingTimeInterval(3600))
        let s2 = makeSession(date: today.addingTimeInterval(7200))
        let s3 = makeSession(date: yesterday)

        vm.sessions = [s1, s2, s3]
        vm.selectedDate = today

        let selected = vm.selectedDateSessions
        XCTAssertEqual(selected.count, 2)
        XCTAssertTrue(selected.allSatisfy { cal.isDate($0.date, inSameDayAs: today) })
    }

    func test_selectedDateSessions_sorted_descending() {
        let today = Calendar.current.startOfDay(for: Date())
        let earlier = today.addingTimeInterval(3600)
        let later = today.addingTimeInterval(7200)

        vm.sessions = [
            makeSession(date: earlier),
            makeSession(date: later),
        ]
        vm.selectedDate = today

        let selected = vm.selectedDateSessions
        XCTAssertEqual(selected.count, 2)
        XCTAssertTrue(selected[0].date > selected[1].date)
    }

    // MARK: - hasAnySessions

    func test_hasAnySessions_empty() {
        XCTAssertFalse(vm.hasAnySessions)
    }

    func test_hasAnySessions_with_data() {
        vm.sessions = [makeSession(date: Date())]
        XCTAssertTrue(vm.hasAnySessions)
    }

    // MARK: - monthTitle

    func test_monthTitle_format() {
        let cal = Calendar.current
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 4
        comps.day = 1
        vm.currentMonth = cal.date(from: comps)!

        XCTAssertEqual(vm.monthTitle, "2026年4月")
    }

    // MARK: - weeksInMonth

    func test_weeksInMonth_always_6_rows_42_cells() {
        let cal = Calendar.current
        var comps = DateComponents()
        comps.year = 2026
        comps.month = 4
        comps.day = 1
        vm.currentMonth = cal.date(from: comps)!

        let weeks = vm.weeksInMonth
        XCTAssertEqual(weeks.count, 6)

        let allDays = weeks.flatMap { $0 }
        XCTAssertEqual(allDays.count, 42)

        let currentMonthDays = allDays.filter(\.isCurrentMonth)
        XCTAssertEqual(currentMonthDays.count, 30)

        for week in weeks {
            XCTAssertEqual(week.count, 7)
        }
    }

    func test_weeksInMonth_february_28_days() {
        let cal = Calendar.current
        var comps = DateComponents()
        comps.year = 2025
        comps.month = 2
        comps.day = 1
        vm.currentMonth = cal.date(from: comps)!

        let weeks = vm.weeksInMonth
        XCTAssertEqual(weeks.count, 6)

        let currentMonthDays = weeks.flatMap { $0 }.filter(\.isCurrentMonth)
        XCTAssertEqual(currentMonthDays.count, 28)
    }

    // MARK: - hasSession

    func test_hasSession_returns_true_for_matching_date() {
        let today = Date()
        vm.sessions = [makeSession(date: today)]
        XCTAssertTrue(vm.hasSession(on: today))
    }

    func test_hasSession_returns_false_for_no_match() {
        let today = Date()
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: today)!
        vm.sessions = [makeSession(date: today)]
        XCTAssertFalse(vm.hasSession(on: yesterday))
    }

    // MARK: - isToday / isSelected

    func test_isToday_correct() {
        XCTAssertTrue(vm.isToday(Date()))
        let yesterday = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        XCTAssertFalse(vm.isToday(yesterday))
    }

    func test_isSelected_matches_selectedDate() {
        let date = Calendar.current.startOfDay(for: Date())
        vm.selectedDate = date
        XCTAssertTrue(vm.isSelected(date))
        XCTAssertTrue(vm.isSelected(date.addingTimeInterval(3600)))

        let other = Calendar.current.date(byAdding: .day, value: -1, to: date)!
        XCTAssertFalse(vm.isSelected(other))
    }

    // MARK: - Month Navigation

    func test_previousMonth() {
        let cal = Calendar.current
        let original = vm.currentMonth
        vm.previousMonth()
        let diff = cal.dateComponents([.month], from: vm.currentMonth, to: original)
        XCTAssertEqual(diff.month, 1)
    }

    func test_nextMonth() {
        let cal = Calendar.current
        let original = vm.currentMonth
        vm.nextMonth()
        let diff = cal.dateComponents([.month], from: original, to: vm.currentMonth)
        XCTAssertEqual(diff.month, 1)
    }

    func test_previousMonth_then_nextMonth_returns_to_same() {
        let cal = Calendar.current
        let originalComps = cal.dateComponents([.year, .month], from: vm.currentMonth)
        vm.previousMonth()
        vm.nextMonth()
        let finalComps = cal.dateComponents([.year, .month], from: vm.currentMonth)
        XCTAssertEqual(originalComps.year, finalComps.year)
        XCTAssertEqual(originalComps.month, finalComps.month)
    }

    // MARK: - loadSessions (SwiftData)

    func test_loadSessions_populates_sessions() async {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        SyncQueueManager.shared.configure(context: context)

        let repo = LocalTrainingSessionRepository(context: context)
        _ = try! await repo.create(ballType: "chinese8")
        _ = try! await repo.create(ballType: "snooker")

        await vm.loadSessions(context: context)

        XCTAssertEqual(vm.sessions.count, 2)
        XCTAssertFalse(vm.isLoading)
        XCTAssertNil(vm.errorMessage)
    }

    func test_loadSessions_empty_database() async {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext

        await vm.loadSessions(context: context)

        XCTAssertTrue(vm.sessions.isEmpty)
        XCTAssertFalse(vm.isLoading)
    }

    func test_loadSessions_firstLoadShowsLoadingThenRetainsEmptyContentOnRefresh() async {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let model = vm!
        var loadingRequiresPlaceholder: [Bool] = []
        let observation = model.$isLoading.dropFirst().sink { loading in
            if loading { loadingRequiresPlaceholder.append(!model.hasLoadedSessions) }
        }
        defer { observation.cancel() }

        XCTAssertFalse(model.hasLoadedSessions)
        await model.loadSessions(context: container.mainContext)
        XCTAssertTrue(model.hasLoadedSessions, "An empty result is a completed load")
        await model.loadSessions(context: container.mainContext)

        XCTAssertEqual(loadingRequiresPlaceholder, [true, false])
        XCTAssertTrue(model.sessions.isEmpty)
        XCTAssertFalse(model.isLoading)
        XCTAssertNil(model.errorMessage)
    }

    func test_loadSessions_refreshRetainsContentAndReadsNewRecords() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let model = vm!
        let existing = TrainingSession(ownerKey: CurrentOwnerContext.shared.ownerKey)
        context.insert(existing)
        try context.save()
        await model.loadSessions(context: context)

        let originalDate = model.selectedDate
        model.previousMonth()
        XCTAssertFalse(Calendar.current.isDate(model.selectedDate, equalTo: originalDate, toGranularity: .month))
        let selectedDate = model.selectedDate
        let selectedMonth = model.currentMonth
        let added = TrainingSession(ownerKey: CurrentOwnerContext.shared.ownerKey)
        context.insert(added)
        try context.save()

        var contentDuringRefresh: [[UUID]] = []
        var loadedDuringRefresh: [Bool] = []
        let observation = model.$isLoading.dropFirst().sink { loading in
            if loading {
                contentDuringRefresh.append(model.sessions.map(\.id))
                loadedDuringRefresh.append(model.hasLoadedSessions)
            }
        }
        defer { observation.cancel() }
        await model.loadSessions(context: context)

        XCTAssertEqual(contentDuringRefresh, [[existing.id]])
        XCTAssertEqual(loadedDuringRefresh, [true])
        XCTAssertEqual(Set(model.sessions.map(\.id)), Set([existing.id, added.id]))
        XCTAssertEqual(model.selectedDate, selectedDate)
        XCTAssertEqual(model.currentMonth, selectedMonth)
        XCTAssertFalse(model.isLoading)
        XCTAssertNil(model.errorMessage)
    }

    func test_loadSessions_refreshAfterDeletingLastRecordRemainsLoaded() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let model = vm!
        let session = TrainingSession(ownerKey: CurrentOwnerContext.shared.ownerKey)
        context.insert(session)
        try context.save()
        await model.loadSessions(context: context)
        XCTAssertEqual(model.sessions.count, 1)

        context.delete(session)
        try context.save()
        await model.loadSessions(context: context)

        XCTAssertTrue(model.sessions.isEmpty)
        XCTAssertTrue(model.hasLoadedSessions)
        XCTAssertFalse(model.isLoading)
        XCTAssertNil(model.errorMessage)
    }

    // MARK: - Helpers

    private func makeSession(date: Date) -> TrainingSession {
        let session = TrainingSession(ballType: "chinese8")
        session.date = date
        return session
    }
}

extension HistoryViewModelTests {
    func testNewYearMidnightFiltersLocalDayAndSelectsOneCell() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Asia/Shanghai"))
        let midnight = try XCTUnwrap(calendar.date(from: DateComponents(year: 2027, month: 1, day: 1)))
        let previousYear = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 1, day: 1)))
        let before = midnight.addingTimeInterval(-1)
        let after = midnight.addingTimeInterval(1)
        let model = HistoryViewModel(calendar: calendar, now: { after })
        model.sessions = [makeSession(date: before), makeSession(date: midnight),
                          makeSession(date: previousYear), makeSession(date: after)]

        model.selectedDate = before
        XCTAssertEqual(model.selectedDateItems.map(\.date), [before])
        XCTAssertFalse(model.isSelected(midnight))
        model.nextMonth()
        XCTAssertEqual(model.selectedDate, midnight)
        XCTAssertEqual(model.selectedDateItems.map(\.date), [after, midnight])
        XCTAssertFalse(model.isSelected(previousYear))
        let selected = model.weeksInMonth.flatMap { $0 }.filter { model.isSelected($0.date) }
        XCTAssertEqual(selected.map(\.date), [midnight])
        XCTAssertTrue(try XCTUnwrap(selected.first).isCurrentMonth)
    }
}
