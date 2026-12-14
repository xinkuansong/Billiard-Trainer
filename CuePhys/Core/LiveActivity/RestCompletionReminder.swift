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
    private let currentLanguage: () -> CueLanguage

    // A new deadline gets a new revision. Language edits only replace that
    // revision's completion. The 10...1 cues belong exclusively to the active app.
    private final class Completion {
        let revision = "cuephys.rest." + UUID().uuidString
        var identifier: String { revision + ".0" }
        let end: Date
        var language: CueLanguage
        var submitted: CueLanguage?

        init(end: Date, language: CueLanguage) {
            self.end = end
            self.language = language
        }
    }

    private var completion: Completion?
    private var scheduling: Task<Void, Never>?
    private var permissionRequested = false

    init(center: (any RestNotificationCenter)? = nil,
         currentLanguage: @escaping () -> CueLanguage = { .current },
         now: @escaping () -> Date = Date.init) {
        self.center = center ?? SystemRestNotificationCenter()
        self.currentLanguage = currentLanguage
        self.now = now
    }

    func schedule(at end: Date, requestPermission: Bool) {
        let mayPrompt = requestPermission || permissionRequested
        cancel()
        permissionRequested = mayPrompt
        let next = Completion(end: end, language: currentLanguage())
        completion = next
        submit(next)
    }

    func refreshLanguage(_ language: CueLanguage) {
        guard let completion, completion.language != language, completion.end > now() else { return }
        completion.language = language
        // The original task reads the latest language after authorization and
        // again after each in-flight add. Never reopen a denied permission flow.
        guard scheduling == nil, completion.submitted != nil else { return }
        submit(completion)
    }

    private func submit(_ item: Completion) {
        scheduling = Task { [weak self, center, now, permissionRequested] in
            defer {
                if !Task.isCancelled { self?.scheduling = nil }
            }
            guard !Task.isCancelled else { return }
            if item.submitted == nil {
                await center.removeStaleReminders(keeping: item.revision)
                guard !Task.isCancelled, await center.allowed(requestPermission: permissionRequested) else { return }
            }
            // Serialize replacements of the same ID. A slow write must not
            // overwrite a later choice, nor should it restart the countdown.
            while !Task.isCancelled, item.language != item.submitted {
                let seconds = item.end.timeIntervalSince(now())
                guard seconds > 0 else { return }
                let language = item.language
                let text = language.notificationText(weekly: false)
                let content = UNMutableNotificationContent()
                content.title = text.title
                content.body = text.body
                content.threadIdentifier = "cuephys.rest"
                content.sound = UNNotificationSound(named: .init(rawValue: "complete.wav"))
                let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
                do {
                    try await center.add(.init(identifier: item.identifier, content: content, trigger: trigger))
                    item.submitted = language
                } catch {
                    if Task.isCancelled {
                        center.remove(item.identifier)
                        return
                    }
                    print("[RestTimer] Notification scheduling failed (0s): \(error)")
                    // A failed refresh must not cancel a previously scheduled completion.
                    if item.submitted == nil { center.remove(item.identifier) }
                    if item.language == language { return }
                }
                if Task.isCancelled {
                    center.remove(item.identifier)
                    return
                }
            }
        }
    }

    func cancel() {
        scheduling?.cancel()
        scheduling = nil
        permissionRequested = false
        if let completion { center.remove(completion.identifier) }
        completion = nil
    }
}
