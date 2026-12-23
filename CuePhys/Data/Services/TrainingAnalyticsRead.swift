import Foundation

struct TrainingCognitivePage: Sendable {
    let answers: [TrainingCognitiveAnswer]
    let nextOffset: Int?
}

/// Immutable card results. Source models and simulation payloads never cross to UI.
enum TrainingAnalyticsRead {
    enum Cached: Sendable {
        case statistics(TrainingStatisticsReadSummary)
        case monthly(TrainingReadResult<TrainingMonthlySummary>)
        case cognitive(TrainingCognitiveReadSummary)
    }

    static func statistics(store: TrainingReadStore, lease: TrainingReadLease, generation: UInt64,
                           scope: TrainingReadScope, start: Date, previousStart: Date,
                           range: TrainingStatisticsRange, mapping: [String: String]) async throws -> TrainingStatisticsReadSummary {
        var aggregate = TrainingStatisticsAccumulator(ownerKey: scope.ownerKey, start: start,
            previousStart: previousStart, now: scope.now, range: range,
            calendar: scope.calendar, categoryMapping: mapping)
        aggregate.hasTraining = try await store.statisticsAvailability(lease: lease, generation: generation)
        var cursor = TrainingReadStoreSession.ReportingCursor()
        repeat {
            let page = try await store.reportingPage(lease: lease, generation: generation,
                window: .init(start: min(start, previousStart),
                              end: TrainingStatisticsBuckets.end(now: scope.now, calendar: scope.calendar)), statisticsOnly: false, cursor: cursor,
                as: TrainingStatisticsRecord.self)
            for row in page.sessions { aggregate.add(row) }
            guard let next = page.next else { break }
            cursor = next
        } while true
        // Pages are ordered newest first. Stop at the end of the comparison
        // period, including the page crossing that boundary.
        var offset = 0
        repeat {
            try Task.checkCancellation()
            let page = try await store.cognitivePage(lease: lease, generation: generation, offset: offset)
            for answer in page.answers { aggregate.add(answer) }
            guard let next = page.nextOffset, let last = page.answers.last, last.date >= previousStart else { break }
            offset = next
        } while true
        try Task.checkCancellation()
        return aggregate.result()
    }

    static func monthly(store: TrainingReadStore, lease: TrainingReadLease, generation: UInt64,
                        scope: TrainingReadScope, interval: DateInterval) async throws -> TrainingReadResult<TrainingMonthlySummary> {
        var days = Set<Date>(), minutes = 0, unreadable = 0
        var cursor = TrainingReadStoreSession.ReportingCursor()
        repeat {
            let page = try await store.reportingPage(lease: lease, generation: generation,
                window: .init(start: interval.start, end: interval.end), cursor: cursor, as: TrainingMonthlyRecord.self)
            for row in page.sessions {
                let date = row.reportingDate.resolved(timeZone: scope.calendar.timeZone)
                guard date >= interval.start && date < interval.end else { continue }
                switch row.state {
                case .recorded:
                    days.insert(scope.calendar.startOfDay(for: date)); minutes += row.durationMinutes
                case .unreadable: unreadable += 1
                case .pending: throw TrainingReadCache<String, Int>.Failure.staleRevision
                case .draft: break
                }
            }
            guard let next = page.next else { break }
            cursor = next
        } while true
        var previous: Date?, streak = 0, longest = 0
        for day in days.sorted() {
            if let previous, let next = scope.calendar.date(byAdding: .day, value: 1, to: previous),
               scope.calendar.isDate(next, inSameDayAs: day) { streak += 1 }
            else { streak = 1 }
            longest = max(longest, streak); previous = day
        }
        return .init(value: .init(activityDays: days.count, durationMinutes: minutes, longestStreak: longest),
                     revision: generation, pendingRecordCount: 0, unreadableRecordCount: unreadable)
    }

    static func cognitive(store: TrainingReadStore, lease: TrainingReadLease, generation: UInt64,
                          scope: TrainingReadScope, start: Date?, quizType: String?,
                          cohort: String?) async throws -> TrainingCognitiveReadSummary {
        // The chart contract groups every five measured answers in chronological
        // order. Retain compact eligible values only during this background job;
        // cached/UI state contains aggregates, never answers or SwiftData models.
        var answers: [TrainingCognitiveAnswer] = []
        var hasResults = false
        var offset = 0
        repeat {
            let page = try await store.cognitivePage(lease:lease,generation:generation,offset:offset)
            hasResults = hasResults || !page.answers.isEmpty
            answers.append(contentsOf: page.answers.filter {
                $0.firstAnswer && (start == nil || $0.date >= start!) && (quizType == nil || $0.quizType == quizType!)
            })
            guard let next = page.nextOffset else { break }
            offset = next
        } while true
        try Task.checkCancellation()
        // The reader preserves LocalAngleTestRepository's descending source
        // order, including ties. The projection then builds chronological bins.
        return TrainingReadProjection.cognitive(answers, ownerKey: scope.ownerKey, start: start,
            quizType: quizType, cohort: cohort, hasResults: hasResults)
    }
}
