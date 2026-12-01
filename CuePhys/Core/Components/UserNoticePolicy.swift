import Foundation

/// Domain facts are classified before a view chooses a surface. A silent event
/// must not be converted into a toast or a permanent banner by a consumer.
enum UserNoticePolicy {
    enum Reason: Equatable, Sendable {
        case contentUpdated, compatibleMigration, backgroundRefresh
        case initialRead, readFailed, incompleteHistory
        case cannotResume, saveFailed, operationUnavailable
    }
    enum Surface: Equatable, Sendable {
        case silent, loading, inline, decision, blocking, transient
    }
    struct Context: Equatable, Sendable {
        var isVisible = true
        var affectsCurrentTask = true
        var hasUsableContent = false
    }
    static func surface(for reason: Reason, context: Context = .init()) -> Surface {
        guard context.isVisible, context.affectsCurrentTask else { return .silent }
        switch reason {
        case .contentUpdated, .compatibleMigration, .backgroundRefresh: return .silent
        case .initialRead: return context.hasUsableContent ? .silent : .loading
        case .incompleteHistory: return .silent
        case .readFailed: return .inline
        case .cannotResume: return .decision
        case .saveFailed: return .blocking
        case .operationUnavailable: return .transient
        }
    }
}

/// Page-owned presentation identity. Changing scope invalidates old async work;
/// acknowledging a notice never resolves its underlying data/save state.
struct UserNoticeDelivery: Sendable {
    struct Ticket: Equatable, Sendable {
        fileprivate let generation: UUID
    }
    private var generation = UUID()
    private var delivered: [String] = []
    var ticket: Ticket { .init(generation: generation) }
    mutating func resetScope() { generation = UUID(); delivered.removeAll() }
    mutating func shouldPresent(_ key: String, ticket: Ticket,
                                reason: UserNoticePolicy.Reason,
                                context: UserNoticePolicy.Context = .init()) -> Bool {
        guard ticket.generation == generation,
              UserNoticePolicy.surface(for: reason, context: context) != .silent else { return false }
        // A new explicit save attempt may fail again; it must remain actionable.
        if reason == .saveFailed { return true }
        guard !delivered.contains(key) else { return false }
        delivered.append(key)
        if delivered.count > 32 { delivered.removeFirst(delivered.count - 32) }
        return true
    }
}
