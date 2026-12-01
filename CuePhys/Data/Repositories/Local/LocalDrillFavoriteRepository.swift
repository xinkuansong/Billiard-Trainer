import Foundation
import SwiftData

@MainActor
final class LocalDrillFavoriteRepository: DrillFavoriteRepositoryProtocol {
    private let context: ModelContext
    private let ownerContext: CurrentOwnerContext

    init(context: ModelContext, ownerContext: CurrentOwnerContext? = nil) {
        self.context = context
        self.ownerContext = ownerContext ?? .shared
    }

    static func setFavorite(_ enabled: Bool, drillID: String, ownerKey: String,
                            context: ModelContext,
                            persist: (ModelContext) throws -> Void = { try $0.save() }) throws {
        // A failed delete cannot be undone by re-inserting the same SwiftData
        // object. Isolate this small transaction from an active training draft.
        let writer = ModelContext(context.container)
        writer.autosaveEnabled = false
        let existing = try writer.fetch(FetchDescriptor<DrillFavorite>(predicate:
            #Predicate { $0.ownerKey == ownerKey && $0.drillId == drillID }))
        if enabled == !existing.isEmpty { return }
        if enabled { writer.insert(DrillFavorite(drillId: drillID, ownerKey: ownerKey)) }
        else { existing.forEach { writer.deleteTrainingModel($0) } }
        do { try TrainingReadCommit.save(writer, persist: persist) }
        catch { writer.rollback(); throw error }
    }

    func add(drillId: String) async throws {
        try await setFavorite(true, drillId: drillId)
    }

    func remove(drillId: String) async throws {
        try await setFavorite(false, drillId: drillId)
    }

    private func setFavorite(_ enabled: Bool, drillId: String) async throws {
        let owner = ownerContext.ownerKey
        try await TrainingWriteAdmission.perform(in: context.container) {
            guard ownerContext.ownerKey == owner else { throw CancellationError() }
            try Self.setFavorite(enabled, drillID: drillId, ownerKey: owner, context: context)
        }
    }

    func fetchAll() async throws -> [DrillFavorite] {
        let ownerKey = ownerContext.ownerKey
        let descriptor = FetchDescriptor<DrillFavorite>(
            predicate: #Predicate { $0.ownerKey == ownerKey },
            sortBy: [SortDescriptor(\.addedAt, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    func isFavorited(drillId: String) async throws -> Bool {
        let ownerKey = ownerContext.ownerKey
        let predicate = #Predicate<DrillFavorite> {
            $0.ownerKey == ownerKey && $0.drillId == drillId
        }
        let descriptor = FetchDescriptor<DrillFavorite>(predicate: predicate)
        let count = try context.fetchCount(descriptor)
        return count > 0
    }
}
