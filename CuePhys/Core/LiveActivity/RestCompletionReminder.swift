import Foundation
import UserNotifications

@MainActor
protocol RestNotificationCenter {
    func allowed(requestPermission: Bool) async -> Bool
    func removeStaleReminders(keeping revision: String) async
    func add(_ request: UNNotificationRequest) async throws
    func remove(_ identifier: String)
}

@MainActor
private final class SystemRestNotificationCenter: RestNotificationCenter {
    private let center = UNUserNotificationCenter.current()
    private var prompt: Task<Bool, Never>?

    func allowed(requestPermission: Bool) async -> Bool {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return true
        case .notDetermined:
            if let prompt { return await prompt.value }
            guard requestPermission, !Task.isCancelled else { return false }
            let request = Task {
                do {
                    return try await center.requestAuthorization(options: [.alert, .sound])
                } catch {
                    print("[RestTimer] Notification authorization failed: \(error)")
                    return false
                }
            }
            prompt = request
            let granted = await request.value
            prompt = nil
            return granted
        default: return false
        }
    }

    func add(_ request: UNNotificationRequest) async throws { try await center.add(request) }
    func removeStaleReminders(keeping revision: String) async {
        let pending = await center.pendingNotificationRequests()
        let delivered = await center.deliveredNotifications()
        // A newer schedule may have taken ownership while these queries suspended.
        guard !Task.isCancelled else { return }
        let stale = Set((pending + delivered.map(\.request)).map(\.identifier)).filter {
            $0.hasPrefix("cuephys.rest.") && !$0.hasPrefix(revision + ".")
        }
        center.removePendingNotificationRequests(withIdentifiers: Array(stale))
        center.removeDeliveredNotifications(withIdentifiers: Array(stale))
    }
    func remove(_ identifier: String) {
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }
}

/// Each revision owns its notification IDs, so a late add cannot overwrite the
/// latest deadline or remove the notification for a newly started rest.
@MainActor
final class RestCompletionReminder {
    static let countdownSeconds = 10
    private let center: any RestNotificationCenter
    private let now: () -> Date
    private var identifiers: [String] = []
    private var scheduling: Task<Void, Never>?
    private var permissionRequested = false

    init(center: (any RestNotificationCenter)? = nil, now: @escaping () -> Date = Date.init) {
        self.center = center ?? SystemRestNotificationCenter()
        self.now = now
    }

    func schedule(at end: Date, requestPermission: Bool) {
        let mayPrompt = requestPermission || permissionRequested
        cancel()
        permissionRequested = mayPrompt
        let revision = "cuephys.rest." + UUID().uuidString
        // Only completion is a system notification. Per-second notifications
        // pile up on the Lock Screen and cannot provide synchronized haptics.
        // The 10...1 countdown feedback belongs exclusively to the active app.
        let cues = [0]
        identifiers = cues.map { "\(revision).\($0)" }
        scheduling = Task { [center, now] in
            guard !Task.isCancelled else { return }
            await center.removeStaleReminders(keeping: revision)
            guard !Task.isCancelled, await center.allowed(requestPermission: mayPrompt), !Task.isCancelled else { return }
            for remaining in cues {
                guard !Task.isCancelled else { return }
                let seconds = end.addingTimeInterval(-Double(remaining)).timeIntervalSince(now())
                // Permission dialogs or a delayed scheduler must not replay old cues.
                guard seconds > 0 else { continue }
                let id = "\(revision).\(remaining)"
                let content = UNMutableNotificationContent()
                content.title = "组间休息结束"
                content.body = "可以开始下一组训练了。"
                content.threadIdentifier = "cuephys.rest"
                content.sound = UNNotificationSound(named: .init(rawValue: "complete.wav"))
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
                do {
                    try await center.add(.init(identifier: id, content: content, trigger: trigger))
                } catch {
                    if !Task.isCancelled { print("[RestTimer] Notification scheduling failed (\(remaining)s): \(error)") }
                }
                if Task.isCancelled {
                    center.remove(id)
                    return
                }
            }
        }
    }

    func cancel() {
        scheduling?.cancel()
        scheduling = nil
        permissionRequested = false
        for identifier in identifiers { center.remove(identifier) }
        identifiers = []
    }
}
