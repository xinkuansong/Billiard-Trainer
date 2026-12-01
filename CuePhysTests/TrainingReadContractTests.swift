import XCTest
@testable import CuePhys

final class TrainingReadContractTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return value
    }

    private func date(_ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: day, hour: hour))!
    }

    private func row(kind: String, state: TrainingSummaryState = .recorded,
                     owner: String = "account:a", day: Int = 10, minutes: Int = 7,
                     origin: TrainingSessionOrigin = .init(), drills: [TrainingDrillReadSummary] = []) -> TrainingRecordSummary {
        .init(key: .init(ownerKey: owner, id: UUID()), sourceRevision: UUID(), kind: kind,
              state: state, sourceDate: date(day), reportingDate: .instant(date(day)),
              historyDayDate: .instant(date(day)), historySortDate: .instant(date(day)), durationMinutes: minutes,
              title: "保存时名称", measurement: nil, simulation: nil, origin: origin, drills: drills)
    }

    func testAllKindsKeepSeparateGoalAndActivityRules() {
        let persisted = [TrainingSessionKind.drill, TrainingSessionKind.cognitive, TrainingSessionKind.tool,
            TrainingSessionKind.simulatedAccuracy, TrainingSessionKind.separationPractice,
            TrainingSessionKind.twoBallPractice, TrainingSessionKind.threeBallPractice,
            TrainingSessionKind.kBallPractice, TrainingSessionKind.kickPractice,
            TrainingSessionKind.bankPractice, TrainingSessionKind.defensePractice,
            TrainingSessionKind.massePractice, TrainingSessionKind.jumpPractice]
        XCTAssertEqual(Set(TrainingReadKind.allCases.map(\.rawValue)), Set(persisted))
        for kind in persisted {
            let value = row(kind: kind)
            XCTAssertEqual(value.countsTowardGoal, TrainingSessionKind.countsTowardGoal(kind), kind)
            XCTAssertTrue(value.appearsInHistory, kind)
            XCTAssertTrue(value.countsInMonthlyOverview, kind)
        }
        let unknown = row(kind: "futureKind")
        XCTAssertFalse(unknown.appearsInHistory)
        XCTAssertFalse(unknown.countsTowardGoal)
        XCTAssertTrue(unknown.countsInMonthlyOverview)
    }

    func testMonthlyProjectionSeparatesPendingDraftUnreadableAndOtherOwner() {
        var values = TrainingReadKind.allCases.map { row(kind: $0.rawValue) }
        values += [row(kind: "tool", day: 11), row(kind: "drill", day: 13),
                   row(kind: "futureKind", day: 14),
                   row(kind: "jumpPractice", state: .pending, day: 15),
                   row(kind: "jumpPractice", state: .draft, day: 16),
                   row(kind: "jumpPractice", state: .unreadable, day: 17),
                   row(kind: "drill", owner: "account:b", day: 18)]
        let result = TrainingReadProjection.monthly(values, ownerKey: "account:a",
            interval: DateInterval(start: date(1, hour: 0), end: date(30, hour: 0)),
            calendar: calendar, revision: 4)
        XCTAssertEqual(result.value.activityDays, 4)
        XCTAssertEqual(result.value.durationMinutes, 112)
        XCTAssertEqual(result.value.longestStreak, 2)
        XCTAssertEqual(result.pendingRecordCount, 1)
        XCTAssertEqual(result.unreadableRecordCount, 1)
        XCTAssertFalse(result.isComplete)
        XCTAssertEqual(result.revision, 4)
    }

    func testHalfOpenRangeAndCalendarDays() {
        let rows = [row(kind: "drill", day: 1), row(kind: "drill", day: 2), row(kind: "drill", day: 3)]
        let result = TrainingReadProjection.monthly(rows, ownerKey: "account:a",
            interval: .init(start: date(1), end: date(3)), calendar: calendar, revision: 0)
        XCTAssertEqual(result.value.activityDays, 2)
        XCTAssertEqual(result.value.durationMinutes, 14)
        XCTAssertEqual(result.value.longestStreak, 2)
        XCTAssertTrue(result.isComplete)
    }

    func testMissingMeasurementsDoNotBecomeZeroScores() {
        let missing = TrainingMeasurementSummary(firstAnswerCount: 3, measuredAnswerCount: 0,
            accurateAnswerCount: 0, errorSum: 0, bestError: nil, unit: "mm")
        XCTAssertNil(missing.averageError)
        XCTAssertNil(missing.bestError)
        XCTAssertEqual(missing.accurateRate, 0)
        let mixed = TrainingMeasurementSummary(firstAnswerCount: 4, measuredAnswerCount: 2,
            accurateAnswerCount: 1, errorSum: 6, bestError: 1, unit: "°")
        XCTAssertEqual(mixed.averageError, 3)
        XCTAssertEqual(mixed.accurateRate, 0.25)
    }

    func testQueryScopeSeparatesOwnerTimeZoneClockAndContentMapping() {
        let a = TrainingReadScope(ownerKey: "account:a", now: date(10), calendar: calendar, contentVersion: "v1")
        var utc = calendar
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let variations = [
            TrainingReadScope(ownerKey: "account:b", now: date(10), calendar: calendar, contentVersion: "v1"),
            TrainingReadScope(ownerKey: "account:a", now: date(11), calendar: calendar, contentVersion: "v1"),
            TrainingReadScope(ownerKey: "account:a", now: date(10), calendar: utc, contentVersion: "v1"),
            TrainingReadScope(ownerKey: "account:a", now: date(10), calendar: calendar, contentVersion: "v2")]
        XCTAssertEqual(Set([a] + variations).count, 5)
        XCTAssertNotEqual(TrainingReadRequest(scope: a, purpose: .home),
                          TrainingReadRequest(scope: a, purpose: .library))
    }

    func testManualDayRemainsCivilDayAfterTimeZoneChange() {
        let day = TrainingReportingDate.manual(year: 2026, month: 11, day: 5, fallback: date(8))
        for zone in ["Asia/Shanghai", "America/Los_Angeles", "Pacific/Kiritimati"] {
            var local = calendar
            local.timeZone = TimeZone(identifier: zone)!
            let parts = local.dateComponents([.year, .month, .day, .hour], from: day.resolved(timeZone: local.timeZone))
            XCTAssertEqual(parts.year, 2026)
            XCTAssertEqual(parts.month, 11)
            XCTAssertEqual(parts.day, 5)
            XCTAssertEqual(parts.hour, 12)
        }
    }

    @MainActor func testPageRejectsOldFilterOwnerAndCommittedRevision() {
        let gate = TrainingReadPublicationGate()
        let a = TrainingReadScope(ownerKey: "account:a", now: date(10), calendar: calendar, contentVersion: "v1")
        let b = TrainingReadScope(ownerKey: "account:b", now: date(10), calendar: calendar, contentVersion: "v1")
        let home = gate.begin(.init(scope: a, purpose: .home), revision: 0)
        let library = gate.begin(.init(scope: a, purpose: .library), revision: 0)
        XCTAssertFalse(gate.accepts(home, currentRevision: 0))
        XCTAssertTrue(gate.accepts(library, currentRevision: 0))
        let otherOwner = gate.begin(.init(scope: b, purpose: .library), revision: 0)
        XCTAssertFalse(gate.accepts(library, currentRevision: 0))
        XCTAssertFalse(gate.accepts(otherOwner, currentRevision: 1))
        gate.cancel()
        XCTAssertFalse(gate.accepts(otherOwner, currentRevision: 0))
    }

    func testHomeAndLibraryUseTheirDifferentIdentityAndKindRules() {
        let template = UUID()
        let entry = TrainingDrillReadSummary(id: UUID(), drillID: "drill_c001", title: "快照",
            orderIndex: 0, sets: 2, made: 7, target: 10, units: ["球"], hasPositiveTarget: true,
            uniformTarget: 5, firstUnit: "球")
        let extra = TrainingDrillReadSummary(id: UUID(), drillID: "drill_c002", title: "旧内容",
            orderIndex: 0, sets: 1, made: 1, target: 3, units: ["局"], hasPositiveTarget: true,
            uniformTarget: 3, firstUnit: "局")
        let saved = row(kind: "drill", day: 10, origin: .init(planID: template.uuidString), drills: [entry])
        let rows = [saved, saved, row(kind: "cognitive", day: 11),
                    row(kind: "tool", day: 12, drills: [entry]),
                    row(kind: "futureKind", day: 12, drills: [extra]),
                    row(kind: "drill", owner: "account:b", day: 12, drills: [extra])]
        let home = TrainingReadProjection.home(rows, ownerKey: "account:a", now: date(12),
            weekStart: date(9), calendar: calendar)
        XCTAssertEqual(home.goalDays, [calendar.startOfDay(for: date(10)), calendar.startOfDay(for: date(11))])
        XCTAssertEqual(home.daysSinceWeekStart, 2)
        XCTAssertEqual(home.currentStreak, 2)
        XCTAssertEqual(home.templateCounts, [template: 1])
        let library = TrainingReadProjection.library(rows, ownerKey: "account:a")
        XCTAssertEqual(library.practiceCounts, ["drill_c001": 1, "drill_c002": 1])
    }
}
