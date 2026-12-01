import SwiftData
import Observation

/// A page action waits without blocking the main thread, then performs all of
/// its synchronous mutations under one permit. Repeated taps coalesce while
/// waiting; account changes invalidate the action before any model is touched.
@Observable @MainActor final class TrainingForegroundAction {
    private(set) var isPending = false

    func submit(context: ModelContext, ownerKey: String, _ action: @escaping () -> Void) {
        guard !isPending else { return }
        isPending = true
        Task { @MainActor in
            defer { isPending = false }
            do {
                try await TrainingWriteAdmission.perform(in: context.container) {
                    guard CurrentOwnerContext.shared.ownerKey == ownerKey else { throw CancellationError() }
                    action()
                }
            } catch is CancellationError { }
            catch { PracticeRecoveryDiagnostics.record(error, stage: "foreground.writeAdmission") }
        }
    }
}
