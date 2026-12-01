import Foundation

/// One streaming pass serves both overview pages. Only aggregates survive a page
/// boundary; no history array, source model or replay payload is retained.
struct TrainingOverviewRead: Sendable {
    let home: TrainingHomeReadSummary
    let library: TrainingLibraryReadSummary
    let estimatedBytes: Int

    static func load(store: TrainingReadStore, lease: TrainingReadLease,
                     generation: UInt64, scope: TrainingReadScope) async throws -> Self {
        var days = Set<Date>()
        var templateIDs = Set<UUID>()
        var entryIDs = Set<UUID>()
        var templates: [UUID: Int] = [:]
        var drills: [String: Int] = [:]
        var after = ""
        repeat {
            try Task.checkCancellation()
            let page = try await store.page(lease: lease, after: after, generation: generation,
                                            limit: 128, entity: "TrainingSession")
            guard page.pendingKeys.isEmpty else { throw TrainingReadCache<String, Int>.Failure.staleRevision }
            for row in page.sessions {
                if row.countsTowardGoal {
                    days.insert(scope.calendar.startOfDay(for: row.reportingDate.resolved(timeZone: scope.calendar.timeZone)))
                }
                for drill in row.drills where !drill.drillID.isEmpty && entryIDs.insert(drill.id).inserted {
                    drills[drill.drillID, default: 0] += 1
                }
                guard row.kind == TrainingSessionKind.drill, !row.drills.isEmpty,
                      row.origin.sourceKind == nil || row.origin.sourceKind == TodayScheduleSourceKind.template,
                      let raw = row.origin.sourceKind == TodayScheduleSourceKind.template
                        ? (row.origin.sourceID ?? row.origin.planID) : row.origin.planID,
                      let id = UUID(uuidString: raw), templateIDs.insert(row.key.id).inserted else { continue }
                templates[id, default: 0] += 1
            }
            guard let next = page.nextKey else { break }
            after = next
        } while true
        let today = scope.calendar.startOfDay(for: scope.now)
        let offset = (scope.calendar.component(.weekday, from: today) + 5) % 7
        let monday = scope.calendar.date(byAdding: .day, value: -offset, to: today) ?? today
        var cursor = today
        if !days.contains(cursor) { cursor = scope.calendar.date(byAdding: .day, value: -1, to: cursor) ?? cursor }
        var streak = 0
        while days.contains(cursor) {
            streak += 1
            guard let previous = scope.calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = previous
        }
        return .init(home: .init(goalDays: days, daysSinceWeekStart: days.filter { $0 >= monday }.count,
                                 currentStreak: streak, templateCounts: templates),
                     library: .init(practiceCounts: drills),
                     estimatedBytes: 256 + days.count * 48 + templates.count * 80
                        + drills.reduce(0) { $0 + 96 + $1.key.utf8.count })
    }
}
