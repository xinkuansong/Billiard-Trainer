import Foundation

struct TrainingHistoryAvailability: Sendable {
    let hasRecords: Bool
    /// Only the requested month, using the retained source creation date.
    let unreadable: [String: Int]
    var allUnreadable: [String: Int] = [:]
    var unreadableByDay: [Date: Int] = [:]
}

struct TrainingHistoryMarker: Sendable {
    // Transient only. The day cell should not infer a practice type from a saved title.
    let kind: TrainingReadKind?
    let label: String
    let isToolActivity: Bool
    fileprivate let priority: Int
    fileprivate let date: Date
    fileprivate let id: String
}

struct TrainingHistoryMonth: Sendable {
    let days: [Date: TrainingHistoryMarker]
    let availability: TrainingHistoryAvailability
    let rowsRead: Int
}

/// Date predicates read only the compact derived entity. Civil dates are resolved
/// in the request's timezone, so a manual entry stays on its chosen calendar day.
enum TrainingHistoryRead {
    enum Cached: Sendable {
        case month(TrainingHistoryMonth)
        case day(TrainingHistoryReadPage)
    }

    static func category(for row: TrainingRecordSummary, mapping: [String: String]) -> DrillCategory {
        var counts: [String: Int] = [:]
        for drill in row.drills { counts[mapping[drill.drillID] ?? "combined", default: 0] += 1 }
        return DrillCategory(rawValue: DrillCategory.dominantCategory(in: counts)) ?? .combined
    }

    private static func marker(_ row: TrainingRecordSummary, mapping: [String: String]) -> TrainingHistoryMarker {
        let label: String
        let priority: Int
        let tool: Bool
        switch TrainingReadKind(rawValue: row.kind) {
        case .drill:
            let manual = row.origin.sourceKind == "manualTraining"
            label = manual ? "补记" : category(for: row, mapping: mapping).shortNameZh
            priority = manual ? 1 : 0; tool = false
        case .cognitive: label = "角度"; priority = 2; tool = false
        case .kBallPractice: label = "K球练习"; priority = 3; tool = true
        case .kickPractice: label = "解球练习"; priority = 4; tool = true
        case .massePractice, .jumpPractice: label = row.title; priority = 5; tool = true
        case .bankPractice: label = "翻袋练习"; priority = 6; tool = true
        case .defensePractice: label = "防守练习"; priority = 7; tool = true
        case .twoBallPractice: label = "两球走位"; priority = 8; tool = true
        case .threeBallPractice: label = "三球走位"; priority = 9; tool = true
        case .separationPractice: label = "分离角"; priority = 10; tool = true
        case .simulatedAccuracy: label = "模拟"; priority = 11; tool = false
        default: label = "工具"; priority = 12; tool = true
        }
        return .init(kind: TrainingReadKind(rawValue: row.kind), label: label, isToolActivity: tool, priority: priority,
                     date: row.kind == TrainingSessionKind.drill ? row.sourceDate
                        : row.historySortDate.resolved(timeZone: TimeZone(secondsFromGMT: 0)!),
                     id: row.key.id.uuidString)
    }

    private static func scan(store: TrainingReadStore, lease: TrainingReadLease, generation: UInt64,
                             scope: TrainingReadScope, range: DateInterval,
                             consume: (TrainingRecordSummary) -> Void) async throws -> Int {
        // The persisted manual noon is in UTC. Include the neighboring day, then
        // apply the exact civil-day predicate to each value; never change the source.
        let candidates = DateInterval(start: range.start.addingTimeInterval(-86400),
                                      end: range.end.addingTimeInterval(86400))
        var after = "", rowsRead = 0
        repeat {
            try Task.checkCancellation()
            let page = try await store.page(lease: lease, after: after, generation: generation,
                                            limit: 128, historyRange: candidates)
            guard page.pendingKeys.isEmpty, page.unreadableKeys.isEmpty else {
                throw TrainingReadCache<String, Int>.Failure.staleRevision
            }
            rowsRead += page.rowsRead
            for row in page.sessions where row.appearsInHistory {
                let date = row.historyDayDate.resolved(timeZone: scope.calendar.timeZone)
                if date >= range.start && date < range.end { consume(row) }
            }
            guard let next = page.nextKey else { break }
            after = next
        } while true
        return rowsRead
    }

    static func month(store: TrainingReadStore, lease: TrainingReadLease, generation: UInt64,
                      scope: TrainingReadScope, range: DateInterval,
                      mapping: [String: String]) async throws -> TrainingHistoryMonth {
        var days: [Date: TrainingHistoryMarker] = [:]
        let rows = try await scan(store: store, lease: lease, generation: generation, scope: scope, range: range) { row in
            let day = scope.calendar.startOfDay(for: row.historyDayDate.resolved(timeZone: scope.calendar.timeZone))
            let candidate = marker(row, mapping: mapping)
            if let old = days[day] {
                guard candidate.priority < old.priority || (candidate.priority == old.priority
                    && (candidate.date > old.date || (candidate.date == old.date && candidate.id < old.id))) else { return }
            }
            days[day] = candidate
        }
        let availability = try await store.historyAvailability(lease: lease, generation: generation,
            range: range, calendar: scope.calendar)
        return .init(days: days, availability: availability, rowsRead: rows)
    }

    static func day(store: TrainingReadStore, lease: TrainingReadLease, generation: UInt64,
                    scope: TrainingReadScope, range: DateInterval,
                    cursor: TrainingHistoryCursor?, limit: Int = 64) async throws -> TrainingHistoryReadPage {
        precondition(limit > 0 && limit <= 128)
        var kept: [TrainingRecordSummary] = []
        func key(_ row: TrainingRecordSummary) -> TrainingHistoryCursor {
            .init(sortDate: row.historySortDate.resolved(timeZone: scope.calendar.timeZone),
                  recordID: row.key.id.uuidString)
        }
        func precedes(_ lhs: TrainingHistoryCursor, _ rhs: TrainingHistoryCursor) -> Bool {
            lhs.sortDate > rhs.sortDate || (lhs.sortDate == rhs.sortDate && lhs.recordID < rhs.recordID)
        }
        _ = try await scan(store: store, lease: lease, generation: generation, scope: scope, range: range) { row in
            if let cursor, !precedes(cursor, key(row)) { return }
            // Resolve mixed instant/civil sorting before selecting the page. Retain
            // at most limit+1 values, even if one day contains thousands of records.
            kept.append(row)
            kept.sort { precedes(key($0), key($1)) }
            if kept.count > limit + 1 { kept.removeLast() }
        }
        let more = kept.count > limit
        let rows = Array(kept.prefix(limit))
        return .init(rows: rows, nextCursor: more ? rows.last.map(key) : nil)
    }
}
