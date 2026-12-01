import Foundation
import SwiftData

/// A foreground action has foreground admission, but owns a background context.
/// Only values and MainActor-isolated authorization/publication cross executors.
actor TrainingForegroundWriter: ModelActor {
    nonisolated let modelContainer: ModelContainer
    nonisolated let modelExecutor: any ModelExecutor

    private init(container: ModelContainer) {
        precondition(!Thread.isMainThread)
        modelContainer = container
        let context = ModelContext(container)
        context.autosaveEnabled = false
        modelExecutor = DefaultSerialModelExecutor(modelContext: context)
    }

    static func perform<Value: Sendable>(in container: ModelContainer,
        authorize: @escaping @MainActor @Sendable () throws -> Void,
        publish: @escaping @MainActor @Sendable (Value) -> Void,
        work: @escaping @Sendable (ModelContext) throws -> Value) async throws -> Value {
        let worker: TrainingForegroundWriter = await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                continuation.resume(returning: TrainingForegroundWriter(container: container))
            }
        }
        return try await worker.commit(authorize: authorize, publish: publish, work: work)
    }

    private func commit<Value: Sendable>(
        authorize: @escaping @MainActor @Sendable () throws -> Void,
        publish: @escaping @MainActor @Sendable (Value) -> Void,
        work: @escaping @Sendable (ModelContext) throws -> Value) async throws -> Value {
        try await TrainingWriteAdmission.performOnActor(in: modelContainer, actor: self,
            priority: .foreground, validate: { try await authorize() }, publish: publish) { writer in
            precondition(!Thread.isMainThread)
            do { return try work(writer.modelContext) }
            catch { writer.modelContext.rollback(); throw error }
        }
    }
}
