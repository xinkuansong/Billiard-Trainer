import Foundation
import Combine

/// One visible page owns one request. Retained state never owns source models.
@MainActor final class TrainingAnalyticsPageState: ObservableObject {
    @Published private(set) var value: TrainingAnalyticsRead.Cached?
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?
    private let gate = TrainingReadPublicationGate()
    private var displayedRequest: TrainingReadRequest?
    private var loadedRevision: UInt64?
    private var loadedMemory: UInt64?
    private var loadedLocal: UInt64?

    func isCurrent(_ request: TrainingReadRequest, revision: UInt64, memory: UInt64) -> Bool {
        displayedRequest == request && loadedRevision == revision && loadedMemory == memory && value != nil
    }

    func visibleValue(service: TrainingReadService, request: TrainingReadRequest) -> TrainingAnalyticsRead.Cached? {
        guard displayedRequest == request, let loadedLocal, let loadedMemory,
              service.canRetain(scope: request.scope, local: loadedLocal, memory: loadedMemory) else { return nil }
        return value
    }

    func load(service: TrainingReadService, request: TrainingReadRequest,
              mapping: [String: String] = [:]) async -> TrainingAnalyticsRead.Cached? {
        let revision = service.generation, memory = service.memoryRevision, local = service.currentLocalRevision
        let ticket = gate.begin(request, revision: revision)
        // A refresh can keep its last value. A different filter/month/account
        // cannot display the old number under a new heading while loading.
        if visibleValue(service: service, request: request) == nil { value = nil }
        if displayedRequest != request { errorMessage = nil }
        if displayedRequest == request, loadedRevision == revision, loadedMemory == memory, let value {
            do {
                try Task.checkCancellation()
                try service.validateOverviewPublication(ownerKey: request.scope.ownerKey,
                    generation: revision, memoryRevision: memory)
                return value
            } catch { return nil }
        }
        isLoading = true
        defer { if gate.accepts(ticket, currentRevision: revision) { isLoading = false } }
        do {
            let result = try await service.analytics(request: request, mapping: mapping, revision: revision)
            try Task.checkCancellation()
            guard gate.accepts(ticket, currentRevision: service.generation) else { return nil }
            try service.validateOverviewPublication(ownerKey: request.scope.ownerKey,
                generation: revision, memoryRevision: memory)
            displayedRequest = request; loadedRevision = revision; loadedMemory = memory
            loadedLocal = local
            value = result; errorMessage = nil
            return result
        } catch is CancellationError { return nil }
        catch TrainingReadCacheFailure.staleRevision { return nil }
        catch {
            guard gate.accepts(ticket, currentRevision: service.generation), !Task.isCancelled else { return nil }
            errorMessage = "统计数据暂时无法更新，请重试"
            return nil
        }
    }
}
