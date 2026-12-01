import Foundation
import SwiftData

@MainActor
final class LocalTrainingSessionRepository: TrainingSessionRepositoryProtocol {
    private let context: ModelContext
    private let ownerContext: CurrentOwnerContext
    private let persist: @Sendable (ModelContext) throws -> Void

    init(context: ModelContext, ownerContext: CurrentOwnerContext? = nil,
         persist: @escaping @Sendable (ModelContext) throws -> Void = { try $0.save() }) {
        self.context = context
        self.persist = persist
        self.ownerContext = ownerContext ?? .shared
    }

    func create(ballType: String) async throws -> TrainingSession {
        let ownerKey = ownerContext.ownerKey
        return try await TrainingWriteAdmission.perform(in: context.container) {
            guard self.ownerContext.ownerKey == ownerKey else { throw CancellationError() }
            return try createAdmitted(ballType: ballType, ownerKey: ownerKey)
        }
    }

    private func createAdmitted(ballType: String, ownerKey: String) throws -> TrainingSession {
        let session = TrainingSession(ballType: ballType, ownerKey: ownerKey)
        context.insert(session)
        let pending = SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: session.id,
            operation: SyncOperation.create, ownerKey: ownerKey)
        context.insert(pending)
        do { try TrainingReadCommit.save(context, persist: persist) }
        catch { context.deleteTrainingModel(pending); context.deleteTrainingModel(session); throw error }
        return session
    }

    func fetchAll() async throws -> [TrainingSession] {
        let ownerKey = ownerContext.ownerKey
        let descriptor = FetchDescriptor<TrainingSession>(
            predicate: #Predicate { $0.ownerKey == ownerKey },
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    func fetchByDate(from: Date, to: Date) async throws -> [TrainingSession] {
        let ownerKey = ownerContext.ownerKey
        let predicate = #Predicate<TrainingSession> { session in
            session.ownerKey == ownerKey && session.date >= from && session.date <= to
        }
        let descriptor = FetchDescriptor<TrainingSession>(
            predicate: predicate,
            sortBy: [SortDescriptor(\.date, order: .reverse)]
        )
        return try context.fetch(descriptor)
    }

    func update(_ session: TrainingSession) async throws {
        let ownerKey = ownerContext.ownerKey
        try await TrainingWriteAdmission.perform(in: context.container) {
            guard self.ownerContext.ownerKey == ownerKey, session.ownerKey == ownerKey else { throw CancellationError() }
            let pending = SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: session.id,
                operation: SyncOperation.update, ownerKey: ownerKey)
            context.insert(pending)
            do { try TrainingReadCommit.save(context, persist: persist) }
            catch { context.deleteTrainingModel(pending); throw error }
        }
    }

    func delete(_ session: TrainingSession) async throws {
        let ownerKey = ownerContext.ownerKey
        guard session.ownerKey == ownerKey else { throw CancellationError() }
        let sessionID = session.id, owner = ownerContext
        // A successful background score edit has published values into these
        // UI-owned objects. Capture the loaded graph before deletion can make
        // its backing rows unavailable; do not fault relationships afterwards.
        let observedContext = session.modelContext.flatMap { $0.container === context.container ? $0 : nil }
        let observedEntries = observedContext == nil ? [] : session.drillEntries
        let observedSets = observedEntries.flatMap(\.sets)
        let worker = await TrainingSessionDeletionWorker.make(container: context.container)
        try await worker.delete(id: sessionID, ownerKey: ownerKey, authorize: {
            guard owner.ownerKey == ownerKey else { throw CancellationError() }
        }, publish: { deleted in
            guard deleted, let observedContext else { return }
            // The durable transaction already deleted source and summaries.
            // Mark only this observed graph deleted so later shared-context
            // writes cannot treat its published score fields as pending edits.
            // Do not save/rollback unrelated drafts or read invalidated fields.
            for set in observedSets { observedContext.delete(set) }
            for entry in observedEntries { observedContext.delete(entry) }
            observedContext.delete(session)
        }, persist: persist)
    }
}

/// Deletion already uses an independent transaction to preserve unrelated drafts.
/// Keep that transaction on its own background executor as the history grows.
/// Only the immutable identity and isolated authorization callback cross actors.
private actor TrainingSessionDeletionWorker: ModelActor {
    nonisolated let modelContainer: ModelContainer
    nonisolated let modelExecutor: any ModelExecutor

    private init(container: ModelContainer) {
        precondition(!Thread.isMainThread)
        modelContainer = container
        let context = ModelContext(container)
        context.autosaveEnabled = false
        modelExecutor = DefaultSerialModelExecutor(modelContext: context)
    }

    static func make(container: ModelContainer) async -> TrainingSessionDeletionWorker {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: TrainingSessionDeletionWorker(container: container))
            }
        }
    }

    func delete(id sessionID: UUID, ownerKey: String,
                authorize: @escaping @MainActor @Sendable () throws -> Void,
                publish: @escaping @MainActor @Sendable (Bool) -> Void,
                persist: @escaping @Sendable (ModelContext) throws -> Void) async throws {
        _ = try await TrainingWriteAdmission.performOnActor(in: modelContainer, actor: self,
            priority: .foreground, validate: { try await authorize() }, publish: publish) { worker in
            precondition(!Thread.isMainThread)
            let context = worker.modelContext
            // Preserve the existing owner/business-ID query semantics, including
            // the absent-record no-op; a persistent ID alone is not an existence check.
            guard let stored = try context.fetch(FetchDescriptor<TrainingSession>(predicate:
                #Predicate { $0.id == sessionID && $0.ownerKey == ownerKey })).first else { return false }
            do {
                // Explicit children preserve the iOS 17 cascade contract.
                for entry in stored.drillEntries {
                    for set in entry.sets { context.deleteTrainingModel(set) }
                    context.deleteTrainingModel(entry)
                }
                context.deleteTrainingModel(stored)
                context.insert(SyncPendingItem(entityType: SyncEntityType.trainingSession, entityId: sessionID,
                    operation: SyncOperation.delete, ownerKey: ownerKey))
                try TrainingReadCommit.save(context, persist: persist)
                return true
            } catch { context.rollback(); throw error }
        }
    }
}
