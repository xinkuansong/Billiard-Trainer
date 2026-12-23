import Foundation

extension TrainingReadProjection {
    static func statistics(_ rows: [TrainingRecordSummary], ownerKey: String,
                           start: Date, previousStart: Date, now: Date,
                           range: TrainingStatisticsRange, calendar: Calendar,
                           categoryMapping: [String: String]) -> TrainingStatisticsReadSummary {
        var accumulator = TrainingStatisticsAccumulator(ownerKey: ownerKey, start: start,
            previousStart: previousStart, now: now, range: range, calendar: calendar, categoryMapping: categoryMapping)
        for row in rows { accumulator.add(TrainingStatisticsRecord(row)) }
        return accumulator.result()
    }
}

/// Sessions are consumed page by page. First answers are released after computing the trend summaries.
struct TrainingStatisticsAccumulator: Sendable {
    typealias Summary = TrainingStatisticsReadSummary
    let ownerKey: String
    let start: Date
    let previousStart: Date
    let now: Date
    let range: TrainingStatisticsRange
    let calendar: Calendar
    let categoryMapping: [String: String]
    let intervals: [DateInterval]
    var bars: [Int] = []
    var days = Set<Date>()
    var kindDays: [String: Set<Date>] = [:]
    var minutes: [String: Int] = [:]
    var categoryDays: [String: Set<Date>] = [:]
    var currentScores: [String: (made: Int, target: Int, sets: Int, units: Set<String>)] = [:]
    var previousScores: [String: (made: Int, target: Int)] = [:]
    var details = StatisticsInsightsBuilder()
    var previousMinutes = 0
    var totalSets = 0
    var hasTraining = false
    var hasScores = false

    init(ownerKey: String, start: Date, previousStart: Date, now: Date,
         range: TrainingStatisticsRange, calendar: Calendar, categoryMapping: [String: String]) {
        self.ownerKey = ownerKey; self.start = start; self.previousStart = previousStart
        self.now = now; self.range = range; self.calendar = calendar; self.categoryMapping = categoryMapping
        let intervals = TrainingStatisticsBuckets.intervals(start: start, now: now, range: range, calendar: calendar)
        self.intervals = intervals
        details.buckets = intervals.map { _ in .init() }
        self.bars = Array(repeating: 0, count: intervals.count)
    }

    mutating func add(_ row: TrainingStatisticsRecord) {
        guard row.key.ownerKey == ownerKey else { return }
        let date = row.reportingDate.resolved(timeZone: calendar.timeZone)
        let current = date >= start && date < TrainingStatisticsBuckets.end(now: now, calendar: calendar)
        if current && row.state == .unreadable { details.markUnreadable() }
        guard row.state == .recorded else { return }
        hasTraining = hasTraining || row.countsTowardGoal
        let previous = date >= previousStart && date < start
        if previous && row.countsTowardGoal { previousMinutes += row.durationMinutes }
        guard current || previous else { return }
        let day = calendar.startOfDay(for: date)
        details.add(row, day: day, current: current, mapping: categoryMapping)
        if current {
            if row.countsTowardGoal {
                days.insert(day)
                for index in intervals.indices where date >= intervals[index].start && date < intervals[index].end {
                    bars[index] += row.durationMinutes
                    details.buckets[index].add(row, day: day)
                }
            }
            if row.kind == "drill" || row.kind == "cognitive" || row.kind == "tool" {
                kindDays[row.kind, default: []].insert(day)
                minutes[row.kind, default: 0] += row.durationMinutes
            }
        }
        guard row.kind == "drill" else { return }
        var primaryCounts: [String: Int] = [:]
        for drill in row.drills {
            let category = categoryMapping[drill.drillID] ?? "combined"
            if current {
                primaryCounts[category, default: 0] += 1
                totalSets += drill.sets
                hasScores = hasScores || drill.hasPositiveTarget
                var score = currentScores[category, default: (0, 0, 0, [])]
                score.made += drill.made; score.target += drill.target; score.sets += drill.sets
                score.units.formUnion(drill.units)
                currentScores[category] = score
            } else {
                var score = previousScores[category, default: (0, 0)]
                score.made += drill.made; score.target += drill.target
                previousScores[category] = score
            }
        }
        if current && row.origin.sourceKind != "manualTraining" {
            // Match the existing dominant-entry-count rule, including its fallback.
            let primary = DrillCategory.dominantCategory(in: primaryCounts)
            categoryDays[primary, default: []].insert(calendar.startOfDay(for: date))
        }

    }

    mutating func add(_ answer: TrainingCognitiveAnswer) {
        guard answer.key.ownerKey == ownerKey, answer.firstAnswer, answer.date >= previousStart,
              let end = intervals.last?.end, answer.date < end else { return }
        details.add(answer, current: answer.date >= start)
        if let i = intervals.firstIndex(where: { $0.start <= answer.date && answer.date < $0.end }) {
            details.buckets[i].questions += 1
        }
    }

    func result() -> Summary {
        let scores = DrillCategory.allCases.compactMap { category -> Summary.CategoryScore? in
            guard let score = currentScores[category.rawValue], score.target > 0 else { return nil }
            return .init(category: category.rawValue, made: score.made, target: score.target,
                         sets: score.sets, units: score.units)
        }.sorted { $0.rate > $1.rate }
        let comparisons = DrillCategory.allCases.compactMap { category -> Summary.Comparison? in
            let current = currentScores[category.rawValue]
            let previous = previousScores[category.rawValue]
            guard current != nil || previous != nil else { return nil }
            let currentPercent = current.map { $0.target > 0 ? Double($0.made) / Double($0.target) * 100 : 0 } ?? 0
            let previousPercent = previous.map { $0.target > 0 ? Double($0.made) / Double($0.target) * 100 : 0 } ?? 0
            return .init(category: category.rawValue, currentPercent: currentPercent,
                         previousPercent: previousPercent, isNew: previous == nil && current != nil)
        }
        return .init(range: range, start: start, previousStart: previousStart, now: now,
            hasTrainingSessions: hasTraining, hasDrillScores: hasScores, trainingDays: days.count,
            daysByKind: .init(drill: kindDays["drill", default: []].count,
                             cognitive: kindDays["cognitive", default: []].count,
                             tool: kindDays["tool", default: []].count),
            minutesByKind: .init(drill: minutes["drill", default: 0], cognitive: minutes["cognitive", default: 0],
                                tool: minutes["tool", default: 0]), previousDurationMinutes: previousMinutes,
            totalSets: totalSets,
            trainingDaysBreakdown: Array(categoryDays.map { Summary.CategoryDays(category: $0.key, days: $0.value.count) }
                .sorted { $0.days == $1.days ? DrillCategory.precedesInReportingOrder($0.category, $1.category) : $0.days > $1.days }.prefix(3)),
            durationBars: intervals.indices.map { .init(start: intervals[$0].start, end: intervals[$0].end, minutes: bars[$0]) },
            categoryScores: scores, categoryComparisons: comparisons,
            insights: details.result(owner: ownerKey, calendar: calendar))
    }
}

/// Half-open buckets cover the complete declared range, including partial first/last buckets.
enum TrainingStatisticsBuckets {
    static func end(now: Date, calendar: Calendar) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: 1, to: today) ?? now
    }

    static func intervals(start: Date, now: Date, range: TrainingStatisticsRange,
                          calendar: Calendar) -> [DateInterval] {
        let end = end(now: now, calendar: calendar)
        guard start < end else { return [] }
        var result: [DateInterval] = []
        if range == .month {
            var cursor = end
            while cursor > start {
                guard let previous = calendar.date(byAdding: .day, value: -7, to: cursor), previous < cursor else { break }
                let begin = max(start, previous)
                result.append(DateInterval(start: begin, end: cursor))
                cursor = begin
            }
            return result.reversed()
        }
        var cursor = start
        while cursor < end {
            let next = range == .year
                ? calendar.dateInterval(of: .month, for: cursor)?.end
                : calendar.date(byAdding: .day, value: 1, to: cursor)
            guard let next, next > cursor else { break }
            let limit = min(end, next)
            result.append(DateInterval(start: cursor, end: limit))
            cursor = limit
        }
        return result
    }
}
