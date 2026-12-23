import XCTest
import SwiftUI
import UIKit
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

extension TrainingReadProjectionTests {
    private func insightsWeek() -> TrainingStatisticsAccumulator {
        TrainingStatisticsAccumulator(ownerKey: "a", start: calendar.startOfDay(for: date(21)),
            previousStart: calendar.startOfDay(for: date(14)), now: date(27), range: .week,
            calendar: calendar, categoryMapping: [:])
    }

    func testInsightsVolumeAndComparableMoves() throws {
        var stats = insightsWeek()
        for value in [
            row("drill", day: 14, minutes: 15, drills: [
                entry("up", made: 12, target: 20), entry("down", made: 15, target: 20),
                entry("small", made: 0, target: 19), entry("changed", made: 1, target: 20)]),
            row("drill", day: 21, minutes: 80, drills: [
                entry("up", made: 17, target: 20), entry("down", made: 14, target: 20),
                entry("small", made: 20, target: 20), entry("changed", made: 20, target: 20, units: ["局"])]),
            row("cognitive", day: 21, minutes: 30), row("drill", day: 22, minutes: 15, manual: true),
            row("tool", day: 23, minutes: 40), row("drill", day: 24, minutes: 5),
            row("drill", day: 27, minutes: 50, owner: "b"), row("drill", day: 28, minutes: 100)
        ] { stats.add(TrainingStatisticsRecord(value)) }
        let report = stats.result(), info = report.insights
        XCTAssertEqual(report.totalDurationMinutes, 130)
        XCTAssertEqual(report.previousDurationMinutes, 15)
        XCTAssertEqual(info.buckets.map { $0.cognitive.minutes + $0.table.minutes }, report.durationBars.map(\.minutes))
        XCTAssertEqual(info.buckets.first?.dayCount, 1)
        XCTAssertEqual(info.buckets.first?.sets, 8)
        XCTAssertEqual(info.peakMinutes, 110)
        XCTAssertEqual(info.longest, 2)
        XCTAssertEqual(info.tools.minutes, 40)
        XCTAssertEqual(info.manual.minutes, 15)
        XCTAssertEqual(info.gain?.key.drill, "up")
        XCTAssertEqual(info.gain?.change, 25)
        XCTAssertEqual(info.loss?.change, -5)
        XCTAssertEqual(info.categories["combined"]?.parts["局"]?.target, 20)
        XCTAssertEqual(info.categories["combined"]?.moves.count, 4)
    }

    func testInsightsCognitiveCohortsAndPocketTrend() throws {
        var stats = insightsWeek()
        let group = "瞄准点 · 2D · 独立"
        stats.add(answer(day: 15, error: 3, cohort: group))
        for day in 21...25 { stats.add(answer(day: day, error: 2, cohort: group)) }
        stats.add(answer(day: 26, error: nil, cohort: group))
        stats.add(answer(day: 26, error: 20, cohort: group, first: false))
        stats.add(answer(day: 26, error: 10, cohort: group, owner: "b"))
        stats.add(answer(day: 27, error: 1, cohort: "瞄准点 · 2D · 辅助"))
        stats.add(answer(day: 28, error: 30, cohort: group))
        let report = stats.result().insights
        let groups = try XCTUnwrap(report.quizzes["aimPoint2D"])
        let quiz = try XCTUnwrap(groups.first)
        XCTAssertEqual(groups.count, 2)
        XCTAssertEqual(report.questions, 7)
        XCTAssertTrue(quiz.independent)
        XCTAssertEqual(quiz.total, 6)
        XCTAssertEqual(quiz.unit, "mm")
        XCTAssertEqual(quiz.measured, 5)
        XCTAssertEqual(quiz.correct, 5)
        XCTAssertEqual(quiz.average, 2)
        XCTAssertEqual(quiz.previous, 3)
        XCTAssertEqual(quiz.corner, [2])
        XCTAssertTrue(quiz.side.isEmpty)
        XCTAssertEqual(quiz.ranges.last?.sampleCount, 6)
    }

    func testLatestFiftyAnswersAreGroupedAfterTrimming() throws {
        let values = (0..<51).map { index -> TrainingCognitiveAnswer in
            let base = answer(day: 21, error: Double(index))
            return .init(key: base.key, sessionID: nil, date: base.date.addingTimeInterval(Double(index)),
                quizType: base.quizType, firstAnswer: true, measurementError: base.measurementError,
                measurementUnit: base.measurementUnit, measurementThreshold: base.measurementThreshold,
                cohort: base.cohort, pocketType: base.pocketType, angle: base.angle, hasMetadata: true,
                projectTitle: nil, observedViews: [])
        }
        var stats = insightsWeek()
        for value in values.reversed() { stats.add(value) }
        let group = try XCTUnwrap(stats.result().insights.quizzes["aimPoint2D"]?.first)
        XCTAssertEqual(group.total, 51)
        XCTAssertEqual(group.corner.first, 3)
        XCTAssertEqual(group.corner.last, 48)
        XCTAssertEqual(group.corner.count, 10)
        let all = TrainingReadProjection.cognitive(values, ownerKey: "a", start: nil, quizType: nil, cohort: nil)
        XCTAssertEqual(all.cornerTrend.count, 11)
    }

    func testInsightsSimulationUsesScoredSamplesAndPreservesTimeWhenScoreUnavailable() throws {
        var stats = insightsWeek()
        func simulation(_ detail: String, _ facts: TrainingSimulationFacts?, scored: Int? = nil,
                        kind: String = "simulatedAccuracy", state: TrainingSummaryState = .recorded) throws {
            let r = row(kind, day: 24, minutes: 7)
            let value = TrainingRecordSummary(key: r.key, sourceRevision: r.sourceRevision, kind: kind,
                state: state, sourceDate: r.sourceDate, reportingDate: r.reportingDate,
                historyDayDate: r.historyDayDate, historySortDate: r.historySortDate,
                durationMinutes: 7, title: r.title, measurement: nil,
                simulation: .init(detail: detail, activeMinutes: nil, facts: facts, scoredCount: scored),
                origin: r.origin, drills: [])
            stats.add(try JSONDecoder().decode(TrainingStatisticsRecord.self, from: JSONEncoder().encode(value)))
        }
        try simulation("10题 · 进球 7", .accuracy(10, made: 7))
        try simulation("2题 · 进球 2", .accuracy(2, made: 2))
        try simulation("旧记录", nil)
        try simulation("10题 · 进球 4", .accuracy(10, made: 5))
        try simulation("", nil, state: .draft)
        try simulation("", nil, state: .unreadable)
        try simulation("已练5题 · 防守均分 80.0", .defense(5, mean: 80), scored: 2, kind: "defensePractice")
        try simulation("已练3题 · 防守均分 50.0", .defense(3, mean: 50), scored: 1, kind: "defensePractice")
        let report = stats.result(), info = report.insights
        let accuracy = try XCTUnwrap(info.simulations["simulatedAccuracy"])
        XCTAssertEqual(report.totalDurationMinutes, 0)
        XCTAssertEqual(info.simulated.minutes, 42)
        XCTAssertEqual(info.unreadable, 1)
        XCTAssertEqual(accuracy.missing, 2)
        XCTAssertEqual(accuracy.results[.accuracy]?.mean, 0.75)
        XCTAssertEqual(info.simulations["defensePractice"]?.results[.defense]?.mean, 70)
    }
}

extension TrainingReadProjectionTests {
    /// Annual high-volume fixture. Exercise the native view with no changes to the app's data store.
    @MainActor func testAnnualInsightsLargeNumbersAndCompactWidth() async throws {
        let now = date(27), start = calendar.date(byAdding: .year, value: -1, to: now)!
        let prior = calendar.date(byAdding: .year, value: -1, to: start)!
        let categories = DrillCategory.allCases
        let mapping = Dictionary(uniqueKeysWithValues: categories.map { ($0.rawValue, $0.rawValue) })
        var stats = TrainingStatisticsAccumulator(ownerKey: "a", start: calendar.startOfDay(for: start),
            previousStart: calendar.startOfDay(for: prior), now: now, range: .year,
            calendar: calendar, categoryMapping: mapping)
        let names = ["直线停球", "长台准度", "低杆回拉", "薄球分离角", "三库走位", "定距控力", "翻袋练习", "连续清台"]
        let types = ["scene3D", "scene2D", "table2D", "geometric", "aimPoint2D", "aimPoint3D", "aimPoint"]
        for day in 0..<652 {
            let current = day < 326
            let stamp = calendar.date(byAdding: .day, value: -((day % 326) + (day % 326) / 9),
                                     to: current ? now : calendar.date(byAdding: .day, value: -366, to: now)!)!
            let moves = categories.enumerated().map { index, category in
                TrainingDrillReadSummary(id: UUID(), drillID: category.rawValue, title: names[index],
                    orderIndex: index, sets: 4, made: 140 - index * 10 + (current ? 4 - index : 0), target: 160,
                    units: ["球"], hasPositiveTarget: true, uniformTarget: 40, firstUnit: "球")
            }
            for kind in ["drill", "cognitive"] {
                let value = TrainingRecordSummary(key: .init(ownerKey: "a", id: UUID()), sourceRevision: UUID(),
                    kind: kind, state: .recorded, sourceDate: stamp, reportingDate: .instant(stamp),
                    historyDayDate: .instant(stamp), historySortDate: .instant(stamp),
                    durationMinutes: kind == "drill" ? (current ? 190 : 150) + day % 15 : 16,
                    title: "训练", measurement: nil, simulation: nil, origin: .init(),
                    drills: kind == "drill" ? moves : [])
                stats.add(TrainingStatisticsRecord(value))
            }
            guard current else { continue }
            for index in 0..<50 {
                let type = types[index % types.count], mm = type.hasPrefix("aimPoint")
                stats.add(TrainingCognitiveAnswer(key: .init(ownerKey: "a", id: UUID()), sessionID: nil,
                    date: stamp.addingTimeInterval(Double(index)), quizType: type, firstAnswer: true,
                    measurementError: Double((day + index) % 10) / 2, measurementUnit: mm ? "mm" : "°",
                    measurementThreshold: mm ? 2 : 3, cohort: type + " · v1 · " + (index < 35 ? "独立" : "辅助"),
                    pocketType: PocketType.corner.rawValue, angle: Double((index + day) % 90),
                    hasMetadata: true, projectTitle: nil, observedViews: []))
            }
        }
        let report = stats.result()
        XCTAssertEqual(report.trainingDays, 326)
        XCTAssertEqual(report.durationBars.count, 13)
        XCTAssertEqual(report.durationBars.map(\.minutes).reduce(0,+), report.totalDurationMinutes)
        XCTAssertGreaterThan(report.totalDurationMinutes, 60_000)
        XCTAssertEqual(report.categoryScores.count, 8)
        XCTAssertEqual(report.categoryScores.first?.target, 52_160)
        XCTAssertEqual(report.insights.questions, 16_300)
        XCTAssertEqual(report.insights.quizzes.count, 7)
        XCTAssertEqual(report.insights.quizzes["scene3D"]?.first?.corner.count, 10)
        XCTAssertNotNil(report.insights.gain)
        XCTAssertNotNil(report.insights.loss)
        for width: CGFloat in [320, 402] {
            let view = StatisticsDashboard(report: report, period: .constant(.year), ready: true,
                                           ownerKey: "a", isActive: true)
                .environment(AppRouter())
                .frame(width: width, height: 1150)
                .background(Color.btBG)
                .environment(\.cueLanguage, .simplified)
                .environment(\.colorScheme, width == 320 ? .light : .dark)
            // ImageRenderer omits the UIKit-backed ScrollView. Mount the real
            // hierarchy and draw it at its requested size after layout instead.
            let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
            let window = UIWindow(windowScene: scene)
            let root = UIViewController()
            window.rootViewController = root
            window.isHidden = false
            defer { window.isHidden = true; window.rootViewController = nil }
            let host = UIHostingController(rootView: view)
            root.addChild(host)
            root.view.addSubview(host.view)
            host.didMove(toParent: root)
            host.safeAreaRegions = []
            host.view.frame = CGRect(x: 0, y: 0, width: width, height: 1150)
            host.view.layoutIfNeeded()
            try await Task.sleep(for: .milliseconds(300))
            host.view.layoutIfNeeded()
            let format = UIGraphicsImageRendererFormat()
            format.scale = 2
            let image = UIGraphicsImageRenderer(bounds: host.view.bounds, format: format).image { _ in
                host.view.drawHierarchy(in: host.view.bounds, afterScreenUpdates: true)
            }
            XCTAssertEqual(image.size.width, width)
            let bytes = try XCTUnwrap(image.pngData())
            XCTAssertGreaterThan(bytes.count, 30_000, "A flat background cannot be used as layout evidence")
            let shot = XCTAttachment(data: bytes, uniformTypeIdentifier: "public.png")
            shot.name = "statistics-annual-\(Int(width))"
            shot.lifetime = .keepAlways
            add(shot)
        }
    }
}
