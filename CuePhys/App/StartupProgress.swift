import SwiftUI

/// A count of completed entry prerequisites, never an elapsed-time estimate.
/// Receipts are scoped to the destination so an old owner's async work cannot
/// finish a newly selected owner's welcome screen.
struct StartupProgress {
    enum Destination: Hashable {
        case home(owner: String)
        case routed(owner: String)
        case introduction
        case login
        case profile(owner: String)
        case resolvingFirstRun

        var required: Set<Event> {
            switch self {
            case .home: return [.contentLoaded, .overviewLoaded, .presented]
            default: return [.presented]
            }
        }
    }

    enum Event: Hashable {
        case contentLoaded, overviewLoaded, presented, failed
    }

    private var receipts: [Destination: Set<Event>] = [:]

    mutating func record(_ event: Event, for destination: Destination) {
        guard destination != .resolvingFirstRun else { return }
        receipts[destination, default: []].insert(event)
    }

    func percentage(for destination: Destination, servicesReady: Bool) -> Int {
        let required = destination.required
        let finished = required.intersection(receipts[destination] ?? []).count
            + (servicesReady ? 1 : 0)
        return finished * 100 / (required.count + 1)
    }

    func canEnter(_ destination: Destination, servicesReady: Bool) -> Bool {
        guard servicesReady, destination != .resolvingFirstRun else { return false }
        let received = receipts[destination] ?? []
        // A failed read opens the page's existing recovery UI without inventing
        // successful data receipts or displaying a synthetic 100%.
        return destination.required.isSubset(of: received)
            || (received.contains(.failed) && received.contains(.presented))
    }
}

private struct StartupServicesReadyKey: EnvironmentKey {
    static let defaultValue = false
}

private struct StartupReportKey: EnvironmentKey {
    static let defaultValue: (StartupProgress.Event) -> Void = { _ in }
}

extension EnvironmentValues {
    var startupServicesReady: Bool {
        get { self[StartupServicesReadyKey.self] }
        set { self[StartupServicesReadyKey.self] = newValue }
    }
    var startupReport: (StartupProgress.Event) -> Void {
        get { self[StartupReportKey.self] }
        set { self[StartupReportKey.self] = newValue }
    }
}
