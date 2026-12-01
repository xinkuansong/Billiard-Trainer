import Foundation
import SwiftData

/// The only source models retained by the training overview are today's drill
/// records and the current schedule's explicit links. Overview totals use DTOs.
@MainActor enum TrainingTodayRead {
    static func sessions(in context: ModelContext, ownerKey: String, day: Date,
                         calendar: Calendar, scheduleItemIDs: [UUID], sessionIDs: [UUID]) throws -> [TrainingSession] {
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return [] }
        let kind = TrainingSessionKind.drill
        return try context.fetch(FetchDescriptor<TrainingSession>(predicate: #Predicate {
            $0.ownerKey == ownerKey && $0.kind == kind &&
                (($0.date >= start && $0.date < end) || sessionIDs.contains($0.id)
                 || $0.scheduleItemId.flatMap { scheduleItemIDs.contains($0) } == true)
        }, sortBy: [SortDescriptor(\.date, order: .reverse)]))
    }
}

/// A cached page must not keep reading a deleted SwiftData object's properties.
/// Freeze IDs, doses and totals while the local query is valid; detail reads are
/// performed later by ID in their existing destination.
@MainActor struct TrainingTodaySnapshot {
    struct Selection: Identifiable { let id: UUID }
    struct Entry: Identifiable {
        let id: UUID
        let drillId: String
        let drillNameZh: String
        let dose: String
    }
    struct Saved: Identifiable {
        let id: UUID
        let entries: [Entry]
    }
    struct Queued: Identifiable {
        let id: UUID
        let drills: [ScheduledDrillSnapshot]
        let completedDrills: [Bool]
        let completedCount: Int
        let totalCount: Int
        let unavailableReason: String?
    }
    let queued: [Queued]
    let history: [Saved]
    let suggestion: TodaySessionInfo?
    let totalCount: Int
    let completedCount: Int
    let estimatedMinutes: Int
    let recordedMinutes: Int
    let allActionsCompleted: Bool
    let allArrangedTrainingEnded: Bool
    let hasUnavailableContent: Bool

    static var empty: Self { .init(TodayTrainingProjection(queued: [], suggestion: nil, history: [])) }
    init(_ projection: TodayTrainingProjection) {
        queued = projection.queued.map {
            .init(id: $0.id, drills: $0.drills, completedDrills: $0.completedDrills,
                  completedCount: $0.completedCount, totalCount: $0.totalCount,
                  unavailableReason: $0.unavailableReason)
        }
        history = projection.history.map { saved in
            .init(id: saved.id, entries: saved.entries.map { entry in
                let groups = Dictionary(grouping: entry.sets, by: \.unitLabel)
                let totals = groups.keys.sorted().map { unit in
                    "\(groups[unit, default: []].reduce(0) { $0 + max(0, $1.targetBalls) })\(unit)"
                }
                return Entry(id: entry.id, drillId: entry.drillId, drillNameZh: entry.drillNameZh,
                             dose: (["\(entry.sets.count)组"] + totals).joined(separator: " · "))
            })
        }
        suggestion = projection.suggestion
        totalCount = projection.totalCount; completedCount = projection.completedCount
        estimatedMinutes = projection.estimatedMinutes; recordedMinutes = projection.recordedMinutes
        allActionsCompleted = projection.allActionsCompleted
        allArrangedTrainingEnded = projection.allArrangedTrainingEnded
        hasUnavailableContent = projection.hasUnavailableContent
    }
}
