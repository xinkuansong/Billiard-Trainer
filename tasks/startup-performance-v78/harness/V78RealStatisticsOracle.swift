// Diagnostic-only comparison with the retained raw-model statistics consumer.
import Foundation

enum V78RealStatisticsOracle {
    @discardableResult @MainActor static func verify(_ actual: TrainingStatisticsReadSummary,
        sessions: [TrainingSession], mapping: [String: String]) throws -> [String: Any] {
        let old = StatisticsViewModel()
        old.sessions = sessions
        old.categoryMapping = mapping
        switch actual.range {
        case .week: old.timeRange = .week
        case .month: old.timeRange = .month
        case .year: old.timeRange = .year
        }
        // The isolated host freezes this consumer's clock, not its formulas.

        try ReplayScaleSQL.require(actual.hasTrainingSessions == old.hasTrainingSessions, "legacyHasTraining")
        try ReplayScaleSQL.require(actual.hasDrillScores == old.hasDrillScores, "legacyHasScores")
        try ReplayScaleSQL.require(actual.trainingDays == old.trainingDays, "legacyTrainingDays")
        let days = old.daysByKind, minutes = old.minutesByKind
        try ReplayScaleSQL.require(actual.daysByKind.drill == days.drill
            && actual.daysByKind.cognitive == days.cognitive && actual.daysByKind.tool == days.tool, "legacyKindDays")
        try ReplayScaleSQL.require(actual.minutesByKind.drill == minutes.drill
            && actual.minutesByKind.cognitive == minutes.cognitive && actual.minutesByKind.tool == minutes.tool, "legacyKindMinutes")
        try ReplayScaleSQL.require(actual.totalDurationMinutes == old.totalDurationMinutes
            && actual.totalSets == old.totalSets, "legacyDurationAndSets")
        let prior = old.sessions.filter {
            ($0.kind == "drill" || $0.kind == "cognitive")
                && $0.reportingDate >= actual.previousStart && $0.reportingDate < actual.start
        }.reduce(0) { $0 + $1.totalDurationMinutes }
        try ReplayScaleSQL.require(actual.previousDurationMinutes == prior, "legacyPreviousDuration")
        let bars = old.durationBarData
        try ReplayScaleSQL.require(bars.count == actual.durationBars.count, "legacyBarCount")
        for (oldBar, bar) in zip(bars, actual.durationBars) {
            try ReplayScaleSQL.require(oldBar.date == bar.start && oldBar.hours == Double(bar.minutes) / 60,
                                         "legacyBarDatesAndValues")
        }
        let scores = old.categorySuccessRates
        try ReplayScaleSQL.require(scores.map(\.id) == actual.categoryScores.map(\.category), "legacyScoreOrder")
        for (reference, score) in zip(scores, actual.categoryScores) {
            try ReplayScaleSQL.require(reference.made == score.made && reference.target == score.target
                && reference.rate == score.rate && reference.totalSets == score.sets && reference.units == score.units,
                "legacyScoresAndDenominators")
        }
        let comparisons = old.categoryComparison
        try ReplayScaleSQL.require(comparisons.map(\.id) == actual.categoryComparisons.map(\.category), "legacyComparisonOrder")
        for (reference, comparison) in zip(comparisons, actual.categoryComparisons) {
            try ReplayScaleSQL.require(reference.currentValue == comparison.currentPercent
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
        try ReplayScaleSQL.require(observed.count == 1, "authorizedCategoryDaysStable")
        try ReplayScaleSQL.require(observed.contains(candidate), "authorizedCategoryDaysExactMatch")
        return ["stableFieldsPassed": true, "legacyCategoryDayOutputs": observed.sorted(),
            "candidateCategoryDays": candidate, "categoryDaysExactMatch": observed.contains(candidate),
            "legacyCategoryDaysVaried": observed.count > 1]
    }
}
