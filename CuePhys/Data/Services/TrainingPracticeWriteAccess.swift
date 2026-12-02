import Foundation
import SwiftData
import Observation

/// Practice repositories keep their synchronous mutation helpers inside one
/// admitted action. The wait happens before preparing/mutating SwiftData models.
@MainActor protocol TrainingPracticeWriteAccess {
    var ownerKey: String { get }
    var trainingWriteContext: ModelContext? { get }
}

extension TrainingPracticeWriteAccess {
    // Value-only test repositories have no shared persistent writer.
    var trainingWriteContext: ModelContext? { nil }
    var hasTrainingWriteAccess: Bool {
        guard let context = trainingWriteContext else { return true }
        return TrainingWriteAdmission.ownsAdmission(in: context.container)
    }
    func withTrainingWriteAccess<T>(_ body: () throws -> T) async throws -> T {
        let expectedOwner = ownerKey
        guard let context = trainingWriteContext else { return try body() }
        return try await TrainingWriteAdmission.perform(in: context.container) {
            guard ownerKey == expectedOwner else { throw CancellationError() }
            return try body()
        }
    }
}

/// One pending user action per practice page. Once admitted, its existing
/// synchronous state transition and durable save run without actor reentrancy.
@Observable @MainActor final class TrainingPracticeWriteQueue {
    enum Failure: Error { case busy }
    private var pendingID: UUID? { didSet { stateChanged() } }
    private var executing = false { didSet { stateChanged() } }
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var checkpointQueue: TrainingPracticeWriteQueue?
    @ObservationIgnored private let stateChanged: () -> Void
    init(stateChanged: @escaping () -> Void = {}) { self.stateChanged = stateChanged }
    var isWaiting: Bool { pendingID != nil && !executing }

    func cancel() {
        task?.cancel(); task = nil; pendingID = nil
        cancelCheckpoints()
    }

    func cancelCheckpoints() { checkpointQueue?.cancel() }

    /// Draft checkpoints still acquire the same serialized write admission, but
    /// waiting for storage must not disable a live direction/power/spin gesture.
    /// Keep their pending slot separate so a user action is never dropped behind
    /// an autosave. Replacing a checkpoint retains only the latest fallback values.


    func submit(using access: any TrainingPracticeWriteAccess,
                blocksInteraction: Bool = true,
                isCurrent: @escaping () -> Bool,
                _ body: @escaping () -> Void) {
        if !blocksInteraction {
            if checkpointQueue == nil { checkpointQueue = TrainingPracticeWriteQueue() }
            checkpointQueue?.cancel()
            checkpointQueue?.submit(using: access, isCurrent: isCurrent, body)
            return
        }
        if access.hasTrainingWriteAccess { if isCurrent() { body() }; return }
        guard pendingID == nil else { return }
        let requestedOwner = access.ownerKey
        let container = access.trainingWriteContext?.container
        let id = UUID(); pendingID = id
        task = Task { [self, container] in
            defer {
                withExtendedLifetime(container) { }
                if pendingID == id { pendingID = nil; task = nil }
            }
            do {
                guard access.ownerKey == requestedOwner else { return }
                try await access.withTrainingWriteAccess {
                    guard pendingID == id, access.ownerKey == requestedOwner, isCurrent() else { return }
                    executing = true; defer { executing = false }
                    body()
                }
            } catch is CancellationError { }
            catch { PracticeRecoveryDiagnostics.record(error, stage: "practice.writeAdmission") }
        }
    }

    func perform<T>(using access: any TrainingPracticeWriteAccess,
                    _ body: () throws -> T) async throws -> T {
        if access.hasTrainingWriteAccess { return try body() }
        guard pendingID == nil else { throw Failure.busy }
        let id = UUID(); pendingID = id
        defer { if pendingID == id { pendingID = nil } }
        return try await access.withTrainingWriteAccess {
            guard pendingID == id else { throw CancellationError() }
            executing = true; defer { executing = false }
            return try body()
        }
    }
}
