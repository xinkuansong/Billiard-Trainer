import XCTest
import SwiftData
@testable import CuePhys

final class TrainingReadProjectionTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "Asia/Shanghai")!
        return value
    }
    private func date(_ day: Int, month: Int = 11) -> Date {
        calendar.date(from: .init(year: 2026, month: month, day: day, hour: 12))!
    }
    private func entry(_ id: String, made: Int, target: Int, units: Set<String> = ["球"]) -> TrainingDrillReadSummary {
        .init(id: UUID(), drillID: id, title: "已保存名称", orderIndex: 0, sets: 2,
              made: made, target: target, units: units, hasPositiveTarget: target > 0,
              uniformTarget: nil, firstUnit: units.sorted().first)
    }
    private func row(_ kind: String, day: Int, month: Int = 11, minutes: Int,
                     owner: String = "a", manual: Bool = false,
                     drills: [TrainingDrillReadSummary] = [], id: UUID = UUID()) -> TrainingRecordSummary {
        let instant = date(day, month: month)
        return .init(key: .init(ownerKey: owner, id: id), sourceRevision: UUID(), kind: kind,
                     state: .recorded, sourceDate: instant, reportingDate: .instant(instant),
                     historyDayDate: .instant(instant), historySortDate: .instant(instant),
                     durationMinutes: minutes, title: "快照", measurement: nil, simulation: nil,
                     origin: .init(sourceKind: manual ? "manualTraining" : nil), drills: drills)
    }

    func testConsumerDecodersPreserveEveryStatisticsAndMonthlyInput() throws {
        let dates: [TrainingReportingDate] = [.instant(date(27)),
            .manual(year: 2024, month: 2, day: 29, fallback: date(1))]
        for kind in TrainingReadKind.allCases.map(\.rawValue) + ["futureKind"] {
            for state in [TrainingSummaryState.pending, .draft, .recorded, .unreadable] {
                for reporting in dates {
                    let full = TrainingRecordSummary(key: .init(ownerKey: "account:测:~100", id: UUID()),
                        sourceRevision: UUID(), kind: kind, state: state, sourceDate: date(1),
                        reportingDate: reporting, historyDayDate: .instant(date(2)), historySortDate: .instant(date(3)),
                        durationMinutes: 71, title: "历史名称", measurement: nil,
                        simulation: .init(detail: "历史详情", activeMinutes: 19),
                        origin: .init(planID: "plan", sourceKind: "manualTraining", sourceTitle: "原名称"),
                        drills: [entry("a", made: 7, target: 13, units: ["球", "局"])])
                    let data = try JSONEncoder().encode(full)
                    let monthly = try JSONDecoder().decode(TrainingMonthlyRecord.self, from: data)
                    let statistics = try JSONDecoder().decode(TrainingStatisticsRecord.self, from: data)
                    XCTAssertEqual(monthly.state, full.state)
                    XCTAssertEqual(monthly.reportingDate, full.reportingDate)
                    XCTAssertEqual(monthly.durationMinutes, full.durationMinutes)
                    XCTAssertEqual(statistics.key, full.key)
                    XCTAssertEqual(statistics.kind, full.kind)
                    XCTAssertEqual(statistics.reportingDate, full.reportingDate)
                    XCTAssertEqual(statistics.durationMinutes, full.durationMinutes)
                    XCTAssertEqual(statistics.origin.sourceKind, full.origin.sourceKind)
                    XCTAssertEqual(statistics.drills.count, full.drills.count)
                    for (actual, expected) in zip(statistics.drills, full.drills) {
                        XCTAssertEqual(actual.drillID, expected.drillID)
                        XCTAssertEqual(actual.sets, expected.sets)
                        XCTAssertEqual(actual.made, expected.made)
                        XCTAssertEqual(actual.target, expected.target)
                        XCTAssertEqual(actual.units, expected.units)
                        XCTAssertEqual(actual.hasPositiveTarget, expected.hasPositiveTarget)
                    }
                    // Full history decoding still preserves every detail field.
                    XCTAssertEqual(try JSONDecoder().decode(TrainingRecordSummary.self, from: data), full)
                    XCTAssertEqual(statistics.countsTowardGoal, full.countsTowardGoal)
                }
            }
        }
    }

    func testStatisticsKeepsKindsOwnersManualDaysAndUnitsSeparate() throws {
        let rows = [row("drill", day: 21, minutes: 30, drills: [entry("a", made: 6, target: 10)]),
                    row("drill", day: 22, minutes: 10, manual: true),
                    row("cognitive", day: 21, minutes: 15), row("tool", day: 23, minutes: 50),
                    row("jumpPractice", day: 24, minutes: 100),
                    row("drill", day: 24, minutes: 100, owner: "b"),
                    row("drill", day: 20, minutes: 20, drills: [entry("a", made: 2, target: 10)]),
                    row("drill", day: 25, minutes: 5, drills: [entry("a", made: 1, target: 2, units: ["局"])])]
        let value = TrainingReadProjection.statistics(rows, ownerKey: "a", start: calendar.startOfDay(for: date(21)),
            previousStart: calendar.startOfDay(for: date(14)), now: date(27), range: .week,
            calendar: calendar, categoryMapping: ["a": "combined"])
        XCTAssertEqual(value.trainingDays, 3)
        XCTAssertEqual(value.totalDurationMinutes, 60)
        XCTAssertEqual(value.minutesByKind.tool, 50)
        XCTAssertEqual(value.daysByKind.drill, 3)
        XCTAssertEqual(value.daysByKind.cognitive, 1)
        XCTAssertEqual(value.previousDurationMinutes, 20)
        XCTAssertEqual(value.totalSets, 4)
        XCTAssertEqual(value.durationBars.map(\.minutes), [45, 10, 0, 0, 5, 0, 0])
        XCTAssertEqual(value.trainingDaysBreakdown.first?.days, 2, "Manual days are excluded only from category breakdown")
        let score = try XCTUnwrap(value.categoryScores.first)
        XCTAssertEqual(score.made, 7); XCTAssertEqual(score.target, 12)
        XCTAssertEqual(score.units, ["球", "局"])
        let comparison = try XCTUnwrap(value.categoryComparisons.first)
        XCTAssertEqual(comparison.previousPercent, 20)
        XCTAssertFalse(comparison.isNew)
    }

    func testRollingMonthOverviewDoesNotBecomeFourWeekChartRange() {
        let rows = [row("drill", day: 28, month: 10, minutes: 9),
                    row("cognitive", day: 31, month: 10, minutes: 11),
                    row("cognitive", day: 27, minutes: 13),
                    row("drill", day: 28, minutes: 17)]
        let value = TrainingReadProjection.statistics(rows, ownerKey: "a",
            start: calendar.startOfDay(for: date(27, month: 10)),
            previousStart: calendar.startOfDay(for: date(27, month: 9)),
            now: date(27), range: .month, calendar: calendar, categoryMapping: [:])
        XCTAssertEqual(value.totalDurationMinutes, 33, "The declared window includes its leading days and excludes tomorrow")
        XCTAssertEqual(value.durationBars.map(\.minutes), [9, 11, 0, 0, 13])
        XCTAssertEqual(value.durationBars.first?.start, calendar.startOfDay(for: date(27, month: 10)))
        XCTAssertEqual(value.durationBars.last?.end, calendar.startOfDay(for: date(28)))
    }

    func testStatisticsEmptyPeriodStillDistinguishesAnOlderTrainingHistory() {
        let value = TrainingReadProjection.statistics([row("drill", day: 1, minutes: 5)], ownerKey: "a",
            start: date(21), previousStart: date(14), now: date(27), range: .week,
            calendar: calendar, categoryMapping: [:])
        XCTAssertTrue(value.hasTrainingSessions)
        XCTAssertFalse(value.hasDrillScores)
        XCTAssertEqual(value.trainingDays, 0)
        XCTAssertEqual(value.totalDurationMinutes, 0)
    }

    func testSameIDAndCountDateDurationAndScoreEditInvalidatesStatistics() async throws {
        let id = UUID()
        let before = [row("drill", day: 20, minutes: 20, drills: [entry("a", made: 1, target: 10)], id: id)]
        let after = [row("drill", day: 21, minutes: 45, drills: [entry("a", made: 8, target: 10)], id: id)]
        let calendar = calendar
        let start = date(21), previous = date(14), now = date(27)
        let project: @Sendable ([TrainingRecordSummary]) -> TrainingStatisticsReadSummary = { rows in
            TrainingReadProjection.statistics(rows, ownerKey: "a", start: start,
                previousStart: previous, now: now, range: .week, calendar: calendar, categoryMapping: ["a": "combined"])
        }
        let cache = TrainingReadCache<String, TrainingStatisticsReadSummary>()
        let old = try await cache.value(for: "statistics", revision: 0) { .init(value: project(before), cost: 1024) }
        XCTAssertEqual(old.trainingDays, 0)
        XCTAssertEqual(old.previousDurationMinutes, 20)
        await cache.invalidate(to: 1)
        let fresh = try await cache.value(for: "statistics", revision: 1) { .init(value: project(after), cost: 1024) }
        XCTAssertEqual(before.map(\.key), after.map(\.key))
        XCTAssertEqual(fresh.trainingDays, 1)
        XCTAssertEqual(fresh.totalDurationMinutes, 45)
        XCTAssertEqual(fresh.previousDurationMinutes, 0)
        XCTAssertEqual(fresh.categoryScores.first?.made, 8)
    }

    private func answer(day: Int, error: Double?, cohort: String = "v2", first: Bool = true,
                        angle: Double = 90, owner: String = "a") -> TrainingCognitiveAnswer {
        .init(key: .init(ownerKey: owner, id: UUID()), sessionID: UUID(), date: date(day),
              quizType: "aimPoint2D", firstAnswer: first, measurementError: error,
              measurementUnit: "mm", measurementThreshold: 2, cohort: cohort,
              pocketType: PocketType.corner.rawValue, angle: angle, hasMetadata: true,
              projectTitle: "已存项目", observedViews: ["2D"])
    }

    func testCognitiveCohortFirstAnswerMissingScoreAndThinAngleBoundary() throws {
        let values = [answer(day: 21, error: 1), answer(day: 22, error: nil), answer(day: 23, error: 5),
                      answer(day: 24, error: 0, first: false), answer(day: 25, error: 0, owner: "b"),
                      answer(day: 20, error: 0, cohort: "legacy")]
        let result = TrainingReadProjection.cognitive(values, ownerKey: "a", start: date(20),
                                                      quizType: "aimPoint2D", cohort: "missing")
        XCTAssertEqual(result.availableCohorts, ["legacy", "v2"])
        XCTAssertEqual(result.selectedCohort, "v2")
        XCTAssertEqual(result.totalQuestions, 3)
        XCTAssertEqual(result.validSampleCount, 2); XCTAssertEqual(result.invalidCount, 1)
        XCTAssertEqual(result.averageError, 3); XCTAssertEqual(result.bestError, 1)
        XCTAssertEqual(result.accurateRate, 1.0 / 3.0)
        XCTAssertEqual(result.overallTrend.map(\.averageError), [3])
        XCTAssertEqual(result.cornerTrend, result.overallTrend)
        XCTAssertTrue(result.sideTrend.isEmpty)
        let thin = try XCTUnwrap(result.rangeStats.last)
        XCTAssertEqual(thin.label, "极薄球 · 71–90°")
        XCTAssertEqual(thin.sampleCount, 3)
        XCTAssertEqual(thin.meanError, 3)
    }

    func testCognitiveEmptyAndAllMissingAreDifferentFromMeasuredZero() {
        let empty = TrainingReadProjection.cognitive([], ownerKey: "a", start: nil, quizType: nil, cohort: nil)
        XCTAssertFalse(empty.hasResults)
        XCTAssertNil(empty.averageError); XCTAssertNil(empty.accurateRate)
        let missing = TrainingReadProjection.cognitive([answer(day: 20, error: nil)], ownerKey: "a",
                                                       start: nil, quizType: nil, cohort: nil)
        XCTAssertNil(missing.averageError); XCTAssertNil(missing.bestError)
        XCTAssertEqual(missing.accurateRate, 0)
        XCTAssertEqual(missing.invalidCount, 1)
        XCTAssertTrue(missing.hasResults)
    }

    func testRepeatOnlyCohortDoesNotReplaceLatestFirstAnswerCohort() {
        let values = [answer(day: 20, error: 1, cohort: "older"),
                      answer(day: 21, error: 0, cohort: "newer", first: false)]
        let result = TrainingReadProjection.cognitive(values, ownerKey: "a", start: nil,
                                                      quizType: nil, cohort: nil)
        XCTAssertEqual(result.availableCohorts, ["older"])
        XCTAssertEqual(result.selectedCohort, "older")
        XCTAssertEqual(result.totalQuestions, 1)
        XCTAssertEqual(result.averageError, 1)
        XCTAssertTrue(result.hasResults)
    }
    func testDominantCategoryAndDayRankUseExistingOrderOnlyForTies() {
        let categories = DrillCategory.allCases.map(\.rawValue)
        XCTAssertEqual(categories, ["fundamentals", "accuracy", "cueAction", "separation",
            "positioning", "forceControl", "specialShots", "combined"])
        for offset in categories.indices {
            let order = Array(categories[offset...]) + Array(categories[..<offset])
            let tied = Dictionary(uniqueKeysWithValues: order.map { ($0, 2) })
            XCTAssertEqual(DrillCategory.dominantCategory(in: tied), "fundamentals")
            var unequal = tied; unequal["positioning"] = 3
            XCTAssertEqual(DrillCategory.dominantCategory(in: unequal), "positioning")
            XCTAssertEqual(order.sorted(by: DrillCategory.precedesInReportingOrder), categories)
        }
        XCTAssertEqual(DrillCategory.dominantCategory(in: [:]), "combined")
        XCTAssertEqual(DrillCategory.dominantCategory(in: ["future-z": 2, "future-a": 2]), "future-a")
        XCTAssertEqual(DrillCategory.dominantCategory(in: ["future-a": 2, "combined": 2]), "combined")
        XCTAssertEqual(DrillCategory.dominantCategory(in: ["future-a": 3, "combined": 2]), "future-a")
    }

    func testCategoryTiesHaveExplicitStableHistoryAndStatisticsExpectations() {
        let categories = DrillCategory.allCases.map(\.rawValue)
        let mapping = Dictionary(uniqueKeysWithValues: categories.map { ($0, $0) })
        for offset in categories.indices {
            let order = Array(categories[offset...]) + Array(categories[..<offset])
            let mixed = row("drill", day: 21, minutes: 10,
                drills: order.map { entry($0, made: 3, target: 5) })
            XCTAssertEqual(TrainingHistoryRead.category(for: mixed, mapping: mapping), .fundamentals)
            let rows = order.map { row("drill", day: 21, minutes: 10, drills: [entry($0, made: 3, target: 5)]) }
            let result = TrainingReadProjection.statistics(rows, ownerKey: "a", start: date(1),
                previousStart: date(1, month: 10), now: date(27), range: .month,
                calendar: calendar, categoryMapping: mapping)
            XCTAssertEqual(result.trainingDaysBreakdown.map(\.category), ["fundamentals", "accuracy", "cueAction"])
            XCTAssertEqual(result.trainingDaysBreakdown.map(\.days), [1, 1, 1])
            XCTAssertEqual(result.trainingDays, 1)
            XCTAssertEqual(result.totalDurationMinutes, 80)
            XCTAssertEqual(result.totalSets, 16)
            XCTAssertEqual(result.categoryScores.map(\.made), Array(repeating: 3, count: 8))
            XCTAssertEqual(result.categoryScores.map(\.target), Array(repeating: 5, count: 8))
        }
    }

    @MainActor func testRawModelHistoryAndStatisticsUseTheSameAuthorizedTieRule() async throws {
        let container = ModelContainerFactory.makeInMemoryContainer()
        let context = container.mainContext
        let categories = DrillCategory.allCases.map(\.rawValue)
        let mapping = Dictionary(uniqueKeysWithValues: categories.map { ($0, $0) })
        var sessions: [TrainingSession] = []
        for category in categories.reversed() {
            let session = TrainingSession(ownerKey: "a")
            session.date = Date(); session.totalDurationMinutes = 10
            context.insert(session)
            let drill = DrillEntry(drillId: category, drillNameZh: category)
            context.insert(drill); drill.session = session
            sessions.append(session)
        }
        let statistics = StatisticsViewModel(); statistics.sessions = sessions
        statistics.categoryMapping = mapping
        XCTAssertEqual(statistics.trainingDaysBreakdown.map(\.category), ["基础", "准度", "杆法"])
        XCTAssertEqual(statistics.trainingDaysBreakdown.map(\.days), [1, 1, 1])
        XCTAssertEqual(statistics.trainingDays, 1)
        XCTAssertEqual(statistics.totalDurationMinutes, 80)
        let mixed = TrainingSession(ownerKey: "a"); context.insert(mixed)
        for category in categories.reversed() {
            let drill = DrillEntry(drillId: category, drillNameZh: category)
            context.insert(drill); drill.session = mixed
        }
        statistics.sessions = [mixed]
        XCTAssertEqual(statistics.trainingDaysBreakdown.map(\.category), ["基础"])
        // Exercise the real history mapping through its public loader.
        let content = await DrillContentService.shared.loadFallbackDrills()
        let history = HistoryViewModel(); await history.loadReadCategories()
        let realMixed = TrainingSession(ownerKey: "a"); context.insert(realMixed)
        for category in ["accuracy", "fundamentals"] {
            let source = try XCTUnwrap(content.first { $0.category == category })
            let drill = DrillEntry(drillId: source.id, drillNameZh: source.nameZh)
            context.insert(drill); drill.session = realMixed
        }
        XCTAssertEqual(history.primaryCategory(for: realMixed), .fundamentals)
    }

}
