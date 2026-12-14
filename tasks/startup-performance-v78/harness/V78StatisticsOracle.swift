// Diagnostic-only comparison with the retained raw-model statistics consumer.
import Foundation

enum V78StatisticsOracle {
    @MainActor static func verify(_ actual: TrainingStatisticsReadSummary,
        sessions: [TrainingSession], mapping: [String: String]) throws -> [String: Any] {
        let old = StatisticsViewModel()
        old.sessions = sessions.filter { $0.ownerKey == TabPerformanceFixture.owner }
        old.categoryMapping = mapping
        switch actual.range {
        case .week: old.timeRange = .week
        case .month: old.timeRange = .month
        case .year: old.timeRange = .year
        }
        // The isolated host freezes this consumer's clock, not its formulas.
        try V78MixedReadAudit.require(Calendar.current.timeZone.secondsFromGMT(for: actual.now)
            == TabPerformanceFixture.calendar.timeZone.secondsFromGMT(for: actual.now), "legacyOracleTimeZone")
        try V78MixedReadAudit.require(actual.hasTrainingSessions == old.hasTrainingSessions, "legacyHasTraining")
        try V78MixedReadAudit.require(actual.hasDrillScores == old.hasDrillScores, "legacyHasScores")
        try V78MixedReadAudit.require(actual.trainingDays == old.trainingDays, "legacyTrainingDays")
        let days = old.daysByKind, minutes = old.minutesByKind
        try V78MixedReadAudit.require(actual.daysByKind.drill == days.drill
            && actual.daysByKind.cognitive == days.cognitive && actual.daysByKind.tool == days.tool, "legacyKindDays")
        try V78MixedReadAudit.require(actual.minutesByKind.drill == minutes.drill
            && actual.minutesByKind.cognitive == minutes.cognitive && actual.minutesByKind.tool == minutes.tool, "legacyKindMinutes")
        try V78MixedReadAudit.require(actual.totalDurationMinutes == old.totalDurationMinutes
            && actual.totalSets == old.totalSets, "legacyDurationAndSets")
        let prior = old.sessions.filter {
            ($0.kind == "drill" || $0.kind == "cognitive")
                && $0.reportingDate >= actual.previousStart && $0.reportingDate < actual.start
        }.reduce(0) { $0 + $1.totalDurationMinutes }
        try V78MixedReadAudit.require(actual.previousDurationMinutes == prior, "legacyPreviousDuration")
        let bars = old.durationBarData
        try V78MixedReadAudit.require(bars.count == actual.durationBars.count, "legacyBarCount")
        for (oldBar, bar) in zip(bars, actual.durationBars) {
            try V78MixedReadAudit.require(oldBar.date == bar.start && oldBar.hours == Double(bar.minutes) / 60,
                                         "legacyBarDatesAndValues")
        }
        let scores = old.categorySuccessRates
        try V78MixedReadAudit.require(scores.map(\.id) == actual.categoryScores.map(\.category), "legacyScoreOrder")
        for (reference, score) in zip(scores, actual.categoryScores) {
            try V78MixedReadAudit.require(reference.made == score.made && reference.target == score.target
                && reference.rate == score.rate && reference.totalSets == score.sets && reference.units == score.units,
                "legacyScoresAndDenominators")
        }
        let comparisons = old.categoryComparison
        try V78MixedReadAudit.require(comparisons.map(\.id) == actual.categoryComparisons.map(\.category), "legacyComparisonOrder")
        for (reference, comparison) in zip(comparisons, actual.categoryComparisons) {
            try V78MixedReadAudit.require(reference.currentValue == comparison.currentPercent
                && reference.previousValue == comparison.previousPercent && reference.isNew == comparison.isNew,
                "legacyComparisonValues")
        }
        // v78.2 explicitly fixes ties using the existing category order.
        // The raw-model consumer and projected consumer must now agree exactly;
        // repeated raw-model evaluations must also be stable.
        var observed: Set<String> = []
        for _ in 0..<10 {
            let values = old.trainingDaysBreakdown.map { "\($0.category):\($0.days)" }
            observed.insert(values.joined(separator: "|"))
        }
        let candidate = actual.trainingDaysBreakdown.map {
            "\(DrillCategory(rawValue: $0.category)?.shortNameZh ?? $0.category):\($0.days)"
        }.joined(separator: "|")
        try V78MixedReadAudit.require(observed.count == 1, "authorizedCategoryDaysStable")
        try V78MixedReadAudit.require(observed.contains(candidate), "authorizedCategoryDaysExactMatch")
        return ["stableFieldsPassed": true, "legacyCategoryDayOutputs": observed.sorted(),
            "candidateCategoryDays": candidate, "categoryDaysExactMatch": observed.contains(candidate),
            "legacyCategoryDaysVaried": observed.count > 1]
    }
}
