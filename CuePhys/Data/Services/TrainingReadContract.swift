import Foundation

/// Values crossing the reader executor boundary. Never carries a SwiftData model.
struct TrainingRecordKey: Hashable, Codable, Sendable {
    let ownerKey: String
    let id: UUID
}

enum TrainingReadKind: String, CaseIterable, Codable, Sendable {
    case drill, cognitive, tool, simulatedAccuracy, separationPractice
    case twoBallPractice, threeBallPractice, kBallPractice, kickPractice
    case bankPractice, defensePractice, massePractice, jumpPractice

    var countsTowardGoal: Bool { self == .drill || self == .cognitive }
    var requiresPayloadValidation: Bool { self != .drill && self != .cognitive && self != .tool }
}

/// Missing work must not look like a validated empty practice or a corrupt record.
enum TrainingSummaryState: String, Codable, Sendable {
    case pending, draft, recorded, unreadable
}

/// Manual entries represent a civil day, not a UTC instant. Persisting only the
/// resolved noon would move that day when the user later changes time zones.
enum TrainingReportingDate: Equatable, Codable, Sendable {
    case instant(Date)
    case manual(year: Int, month: Int, day: Int, fallback: Date)

    func resolved(timeZone: TimeZone) -> Date {
        switch self {
        case .instant(let date): return date
        case let .manual(year, month, day, fallback):
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = timeZone
            return calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? fallback
        }
    }
}

struct TrainingMeasurementSummary: Equatable, Codable, Sendable {
    let firstAnswerCount: Int
    let measuredAnswerCount: Int
    let accurateAnswerCount: Int
    let errorSum: Double
    let bestError: Double?
    let unit: String
    /// Original quiz type used by history icons; never inferred from current content.
    let quizType: String

    init(firstAnswerCount: Int, measuredAnswerCount: Int, accurateAnswerCount: Int,
         errorSum: Double, bestError: Double?, unit: String, quizType: String = "") {
        self.firstAnswerCount = firstAnswerCount
        self.measuredAnswerCount = measuredAnswerCount
        self.accurateAnswerCount = accurateAnswerCount
        self.errorSum = errorSum
        self.bestError = bestError
        self.unit = unit
        self.quizType = quizType
    }

    var averageError: Double? {
        measuredAnswerCount == 0 ? nil : errorSum / Double(measuredAnswerCount)
    }

    /// The existing cognitive denominator includes first answers with missing measurements.
    var accurateRate: Double? {
        firstAnswerCount == 0 ? nil : Double(accurateAnswerCount) / Double(firstAnswerCount)
    }
}

struct TrainingSimulationSummary: Equatable, Codable, Sendable {
    let detail: String
    /// Spatial history displays activeSeconds, while monthly totals use session minutes.
    let activeMinutes: Int?
    // Legacy or incompatible summaries can lack validated measurements.
    var facts: TrainingSimulationFacts? = nil
    var scoredCount: Int? = nil
}

extension TrainingSimulationSummary {
    init(from decoder: Decoder) throws {
        let row = try decoder.container(keyedBy: CodingKeys.self)
        detail = try row.decode(String.self, forKey: .detail)
        activeMinutes = try row.decodeIfPresent(Int.self, forKey: .activeMinutes)
        // An unknown optional projection must never invalidate an otherwise readable history page.
        facts = try? row.decode(TrainingSimulationFacts.self, forKey: .facts)
        scoredCount = try? row.decode(Int.self, forKey: .scoredCount)
    }
}

struct TrainingSessionOrigin: Equatable, Codable, Sendable {
    let planID: String?
    let scheduleItemID: UUID?
    let sourceKind: String?
    let sourceID: String?
    let sourceParentID: String?
    let sourceTitle: String?
    let sourceSubtitle: String?
    let progressRole: String?
    let lessonID: String?

    init(planID: String? = nil, scheduleItemID: UUID? = nil, sourceKind: String? = nil,
         sourceID: String? = nil, sourceParentID: String? = nil, sourceTitle: String? = nil,
         sourceSubtitle: String? = nil, progressRole: String? = nil, lessonID: String? = nil) {
        self.planID = planID; self.scheduleItemID = scheduleItemID; self.sourceKind = sourceKind
        self.sourceID = sourceID; self.sourceParentID = sourceParentID; self.sourceTitle = sourceTitle
        self.sourceSubtitle = sourceSubtitle; self.progressRole = progressRole; self.lessonID = lessonID
    }
}

/// Sufficient for count/category/volume cards. Set-level notes, formation scores
/// and replay state remain detail reads; they are not duplicated in overview caches.
struct TrainingDrillReadSummary: Equatable, Codable, Sendable {
    let id: UUID
    let drillID: String
    let title: String
    let orderIndex: Int
    let sets: Int
    let made: Int
    let target: Int
    let units: Set<String>
    let hasPositiveTarget: Bool
    let uniformTarget: Int?
    let firstUnit: String?
}

/// Per-record projection; source bytes remain in the original record, not in this cache.
struct TrainingRecordSummary: Equatable, Codable, Sendable {
    // Version 2 re-derives validated simulation measurements from the saved sources.
    static let formatVersion = 2
    let key: TrainingRecordKey
    let sourceRevision: UUID
    let kind: String
    let state: TrainingSummaryState
    let sourceDate: Date
    let reportingDate: TrainingReportingDate
    let historyDayDate: TrainingReportingDate
    let historySortDate: TrainingReportingDate
    let durationMinutes: Int
    let title: String
    let measurement: TrainingMeasurementSummary?
    let simulation: TrainingSimulationSummary?
    let origin: TrainingSessionOrigin
    let drills: [TrainingDrillReadSummary]
    // Present only for a generated tool title. Older summaries cannot prove its source.
    var usesToolTitleFallback: Bool? = nil

    var countsTowardGoal: Bool { TrainingReadKind(rawValue: kind)?.countsTowardGoal == true }
    var appearsInHistory: Bool { state == .recorded && TrainingReadKind(rawValue: kind) != nil }
    // Unknown kinds preserve the old monthly-overview default; they have no known history row.
    var countsInMonthlyOverview: Bool { state == .recorded }
}

/// Read-only views of the same versioned summary JSON. They do not introduce a
/// persisted format or replace source validation; each consumer decodes only
/// its inputs after the store has checked pending state and format version.
struct TrainingMonthlyRecord: Decodable, Sendable {
    let state: TrainingSummaryState
    let reportingDate: TrainingReportingDate
    let durationMinutes: Int
}

struct TrainingStatisticsRecord: Decodable, Sendable {
    struct Origin: Decodable, Sendable {
        let sourceKind: String?
    }
    /// Only the fields needed to group saved scores. No session notes or replay data.
    struct Drill: Decodable, Equatable, Sendable {
        let title: String
        let drillID: String
        let sets: Int
        let made: Int
        let target: Int
        let units: Set<String>
        let hasPositiveTarget: Bool
        init(_ value: TrainingDrillReadSummary) {
            title = value.title; drillID = value.drillID; sets = value.sets; made = value.made
            target = value.target; units = value.units; hasPositiveTarget = value.hasPositiveTarget
        }
    }
    let key: TrainingRecordKey
    let kind: String
    let reportingDate: TrainingReportingDate
    let durationMinutes: Int
    let origin: Origin
    let drills: [Drill]
    let state: TrainingSummaryState
    let simulation: TrainingSimulationSummary?
    var countsTowardGoal: Bool { TrainingReadKind(rawValue: kind)?.countsTowardGoal == true }

    init(_ summary: TrainingRecordSummary) {
        key = summary.key; kind = summary.kind; reportingDate = summary.reportingDate
        durationMinutes = summary.durationMinutes; origin = .init(sourceKind: summary.origin.sourceKind)
        drills = summary.drills.map(Drill.init)
        state = summary.state; simulation = summary.simulation
    }
}

/// Every time-dependent query supplies its effective clock. Calendar carries timezone,
/// first weekday and minimum days in the first week, all of which affect projections.
struct TrainingReadScope: Hashable, Sendable {
    let ownerKey: String
    let now: Date
    let calendar: Calendar
    let contentVersion: String

    init(ownerKey: String, now: Date, calendar: Calendar, contentVersion: String) {
        self.ownerKey = ownerKey
        self.now = now
        self.contentVersion = contentVersion
        // Snapshot autoupdating calendars/timezones so an existing dictionary key
        // cannot silently acquire different date semantics after a system change.
        var fixed = Calendar(identifier: calendar.identifier)
        fixed.locale = calendar.locale.map { Locale(identifier: $0.identifier) }
        fixed.timeZone = TimeZone(identifier: calendar.timeZone.identifier)
            ?? TimeZone(secondsFromGMT: calendar.timeZone.secondsFromGMT(for: now))!
        fixed.firstWeekday = calendar.firstWeekday
        fixed.minimumDaysInFirstWeek = calendar.minimumDaysInFirstWeek
        self.calendar = fixed
    }
}

struct TrainingHistoryCursor: Hashable, Codable, Sendable {
    let sortDate: Date
    let recordID: String
}

enum TrainingStatisticsRange: String, Hashable, Sendable { case week, month, year }

enum TrainingReadPurpose: Hashable, Sendable {
    case home
    case library
    case history(start: Date, end: Date, cursor: TrainingHistoryCursor?, limit: Int)
    case statistics(start: Date, previousStart: Date, range: TrainingStatisticsRange)
    case monthlyOverview(start: Date, end: Date)
    case cognitive(quizType: String?, cohort: String?, start: Date?)
}

struct TrainingReadRequest: Hashable, Sendable {
    let scope: TrainingReadScope
    let purpose: TrainingReadPurpose
}

/// Each page owns one gate. Cancelling work saves resources; checking the ticket
/// is still necessary when a decoder ignores cancellation or the filter changes.
@MainActor final class TrainingReadPublicationGate {
    struct Ticket: Equatable, Sendable {
        fileprivate let generation: UUID
        let request: TrainingReadRequest
        let revision: UInt64
    }
    private var current: Ticket?

    func begin(_ request: TrainingReadRequest, revision: UInt64) -> Ticket {
        let ticket = Ticket(generation: UUID(), request: request, revision: revision)
        current = ticket
        return ticket
    }

    func accepts(_ ticket: Ticket, currentRevision: UInt64) -> Bool {
        current == ticket && ticket.revision == currentRevision
    }

    func cancel() { current = nil }
}

/// A pending result can include already-known values, but consumers must show that
/// it is incomplete. It cannot be presented as the final zero-activity state.
struct TrainingReadResult<Value: Sendable>: Sendable {
    let value: Value
    let revision: UInt64
    let pendingRecordCount: Int
    let unreadableRecordCount: Int
    var isComplete: Bool { pendingRecordCount == 0 }
}

struct TrainingMonthlySummary: Equatable, Sendable {
    let activityDays: Int
    let durationMinutes: Int
    let longestStreak: Int
}

struct TrainingHomeReadSummary: Equatable, Sendable {
    let goalDays: Set<Date>
    let daysSinceWeekStart: Int
    let currentStreak: Int
    let templateCounts: [UUID: Int]
}

struct TrainingLibraryReadSummary: Equatable, Sendable {
    let practiceCounts: [String: Int]
}

struct TrainingHistoryReadPage: Sendable {
    let rows: [TrainingRecordSummary]
    let nextCursor: TrainingHistoryCursor?
}

/// One calculation supplies every statistics card. Labels/formatting remain UI work.
struct TrainingStatisticsReadSummary: Equatable, Sendable {
    struct KindTotals: Equatable, Sendable {
        let drill: Int
        let cognitive: Int
        let tool: Int
    }
    struct CategoryDays: Equatable, Sendable {
        let category: String
        let days: Int
    }
    struct DurationBar: Equatable, Sendable {
        let start: Date
        let end: Date
        let minutes: Int
    }
    struct CategoryScore: Equatable, Sendable {
        let category: String
        let made: Int
        let target: Int
        let sets: Int
        let units: Set<String>
        var rate: Double { target > 0 ? Double(made) / Double(target) : 0 }
    }
    struct Comparison: Equatable, Sendable {
        let category: String
        let currentPercent: Double
        let previousPercent: Double
        let isNew: Bool
    }
    let range: TrainingStatisticsRange
    let start: Date
    let previousStart: Date
    let now: Date
    /// The old empty-state check is across all dates, not only the selected range.
    let hasTrainingSessions: Bool
    let hasDrillScores: Bool
    let trainingDays: Int
    let daysByKind: KindTotals
    let minutesByKind: KindTotals
    let previousDurationMinutes: Int
    let totalSets: Int
    let trainingDaysBreakdown: [CategoryDays]
    let durationBars: [DurationBar]
    let categoryScores: [CategoryScore]
    let categoryComparisons: [Comparison]
    var insights = StatisticsInsights()
    var totalDurationMinutes: Int { minutesByKind.drill + minutesByKind.cognitive }
}

struct TrainingCognitiveReadSummary: Equatable, Sendable {
    struct TrendPoint: Equatable, Sendable {
        let groupIndex: Int
        let averageError: Double
    }
    struct RangeStat: Equatable, Sendable {
        let label: String
        let sampleCount: Int
        let accurateRate: Double
        let meanError: Double?
    }
    /// Distinguishes no saved answers from an empty selected filter/cohort.
    let hasResults: Bool
    let availableCohorts: [String]
    let selectedCohort: String?
    let unit: String
    let totalQuestions: Int
    let validSampleCount: Int
    let averageError: Double?
    let bestError: Double?
    let accurateRate: Double?
    let overallTrend: [TrendPoint]
    let cornerTrend: [TrendPoint]
    let sideTrend: [TrendPoint]
    let rangeStats: [RangeStat]
    var invalidCount: Int { totalQuestions - validSampleCount }
}

enum TrainingReadProjection {
    static func library(_ rows: [TrainingRecordSummary], ownerKey: String) -> TrainingLibraryReadSummary {
        var seen = Set<UUID>()
        var counts: [String: Int] = [:]
        // Existing library counts are entry-based and do not filter by session kind.
        for row in rows where row.key.ownerKey == ownerKey {
            for drill in row.drills where !drill.drillID.isEmpty && seen.insert(drill.id).inserted {
                counts[drill.drillID, default: 0] += 1
            }
        }
        return .init(practiceCounts: counts)
    }

    static func home(_ rows: [TrainingRecordSummary], ownerKey: String, now: Date,
                     weekStart: Date, calendar: Calendar) -> TrainingHomeReadSummary {
        var days = Set<Date>()
        var since = Set<Date>()
        var seen = Set<UUID>()
        var counts: [UUID: Int] = [:]
        for row in rows where row.key.ownerKey == ownerKey {
            let date = row.reportingDate.resolved(timeZone: calendar.timeZone)
            if row.countsTowardGoal {
                let day = calendar.startOfDay(for: date)
                days.insert(day)
                if date >= weekStart { since.insert(day) }
            }
            guard row.kind == TrainingSessionKind.drill, !row.drills.isEmpty,
                  row.origin.sourceKind == TodayScheduleSourceKind.template || row.origin.sourceKind == nil,
                  let rawID = row.origin.sourceKind == TodayScheduleSourceKind.template
                    ? (row.origin.sourceID ?? row.origin.planID) : row.origin.planID,
                  let id = UUID(uuidString: rawID), seen.insert(row.key.id).inserted else { continue }
            counts[id, default: 0] += 1
        }
        var cursor = calendar.startOfDay(for: now)
        if !days.contains(cursor), let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor) {
            cursor = yesterday
        }
        var streak = 0
        while days.contains(cursor) {
            streak += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return .init(goalDays: days, daysSinceWeekStart: since.count, currentStreak: streak, templateCounts: counts)
    }

    static func monthly(_ rows: [TrainingRecordSummary], ownerKey: String,
                        interval: DateInterval, calendar: Calendar,
                        revision: UInt64) -> TrainingReadResult<TrainingMonthlySummary> {
        var days = Set<Date>()
        var minutes = 0
        var pending = 0
        var unreadable = 0
        for row in rows where row.key.ownerKey == ownerKey {
            let date = row.reportingDate.resolved(timeZone: calendar.timeZone)
            guard date >= interval.start && date < interval.end else { continue }
            switch row.state {
            case .pending: pending += 1
            case .unreadable: unreadable += 1
            case .draft: break
            case .recorded:
                days.insert(calendar.startOfDay(for: date))
                minutes += row.durationMinutes
            }
        }
        var previous: Date?
        var streak = 0
        var longest = 0
        for day in days.sorted() {
            if let previous,
               let next = calendar.date(byAdding: .day, value: 1, to: previous),
               calendar.isDate(next, inSameDayAs: day) { streak += 1 }
            else { streak = 1 }
            longest = max(longest, streak)
            previous = day
        }
        return .init(value: .init(activityDays: days.count, durationMinutes: minutes,
                                  longestStreak: longest), revision: revision,
                     pendingRecordCount: pending, unreadableRecordCount: unreadable)
    }
}
