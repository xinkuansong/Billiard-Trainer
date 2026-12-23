import Foundation
import UserNotifications

enum TrainingReminderAuthorization: Equatable {
    case notDetermined
    case allowed
    case denied
}

@MainActor
protocol TrainingReminderCenter: AnyObject {
    func authorization() async -> TrainingReminderAuthorization
    func requestAuthorization() async throws -> Bool
    func schedule(hour: Int, minute: Int) async throws
    func schedule(hour: Int, minute: Int, weekdays: Set<Int>) async throws
    func cancel()
}

extension TrainingReminderCenter {
    func schedule(hour: Int, minute: Int, weekdays: Set<Int>) async throws {
        try await schedule(hour: hour, minute: minute)
    }
}

@MainActor
protocol TrainingReminderContentUpdating: TrainingReminderCenter {
    func refreshLanguage(_ language: CueLanguage) async throws
}

@MainActor
final class SystemTrainingReminderCenter: TrainingReminderContentUpdating {
    enum Failure: Error { case restorationFailed }
    static let requestIdentifier = "cuephys.training.daily-reminder"
    static let legacyRequestIdentifier = "qiuji.training.daily-reminder"
    private let center = UNUserNotificationCenter.current()

    func authorization() async -> TrainingReminderAuthorization {
        let settings = await center.notificationSettings()
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral: return .allowed
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        @unknown default: return .denied
        }
    }

    func requestAuthorization() async throws -> Bool {
        try await center.requestAuthorization(options: [.alert, .sound, .badge])
    }

    func schedule(hour: Int, minute: Int) async throws {
        try await schedule(hour: hour, minute: minute, weekdays: Set(1...7))
    }

    func schedule(hour: Int, minute: Int, weekdays: Set<Int>) async throws {
        let previous = await center.pendingNotificationRequests().filter { Self.identifiers.contains($0.identifier) }
        let content = Self.notificationContent(language: .current)
        do {
            for weekday in weekdays.sorted() {
                let trigger = UNCalendarNotificationTrigger(dateMatching: DateComponents(hour: hour, minute: minute, weekday: weekday), repeats: true)
                try await center.add(UNNotificationRequest(identifier: "\(Self.requestIdentifier).\(weekday)", content: content, trigger: trigger))
            }
            let retained = Set(weekdays.map { "\(Self.requestIdentifier).\($0)" })
            center.removePendingNotificationRequests(withIdentifiers: Self.identifiers.filter { !retained.contains($0) })
        } catch {
            center.removePendingNotificationRequests(withIdentifiers: Self.identifiers)
            do { for request in previous { try await center.add(request) } }
            catch {
                center.removePendingNotificationRequests(withIdentifiers: Self.identifiers)
                throw Failure.restorationFailed
            }
            throw error
        }
    }

    static func notificationContent(language: CueLanguage) -> UNNotificationContent {
        let content = UNMutableNotificationContent()
        let text = language.notificationText(weekly: true, appName: AppMetadata.displayName)
        content.title = text.title
        content.body = text.body
        content.sound = .default
        return content
    }

    func refreshLanguage(_ language: CueLanguage) async throws {
        let pending = await center.pendingNotificationRequests()
        try await Self.refreshLanguage(language, in: pending) { try await self.center.add($0) }
    }

    // Change only the copy. Reuse the original trigger and ID, including legacy daily requests.
    static func refreshLanguage(_ language: CueLanguage, in pending: [UNNotificationRequest],
                                replace: (UNNotificationRequest) async throws -> Void) async throws {
        let text = language.notificationText(weekly: true, appName: AppMetadata.displayName)
        let owned = Set(identifiers)
        var replaced: [UNNotificationRequest] = []
        do {
            for request in pending where owned.contains(request.identifier) {
                guard let trigger = request.trigger as? UNCalendarNotificationTrigger, trigger.repeats,
                      request.content.title != text.title || request.content.body != text.body,
                      let content = request.content.mutableCopy() as? UNMutableNotificationContent else { continue }
                content.title = text.title
                content.body = text.body
                try await replace(UNNotificationRequest(identifier: request.identifier, content: content, trigger: trigger))
                replaced.append(request)
            }
        } catch {
            // Don't remove a valid schedule on a cosmetic failure.
            for original in replaced {
                do { try await replace(original) }
                catch { NSLog("Weekly reminder text rollback failed: %@", String(describing: error)) }
            }
            throw error
        }
    }

    static var identifiers: [String] {
        [requestIdentifier, legacyRequestIdentifier]
            .flatMap { prefix in [prefix] + (1...7).map { "\(prefix).\($0)" } }
    }

    func cancel() {
        center.removePendingNotificationRequests(withIdentifiers: Self.identifiers)
    }
}

@MainActor
final class TrainingReminderScheduler {
    enum EnableResult: Equatable {
        case scheduled
        case permissionDenied
        case failed(CueLanguage.Key)

        // Keep a pending alert in sync with the screen without rescheduling or prompting.
        func message(in language: CueLanguage) -> String? {
            switch self {
            case .scheduled:
                return nil
            case .permissionDenied:
                return language.text(.goalReminderAllow)
                    .replacingOccurrences(of: "{app}", with: AppMetadata.displayName)
            case .failed(let key):
                return language.text(key)
            }
        }
    }

    static let shared = TrainingReminderScheduler()
    private let center: any TrainingReminderCenter
    private let preferences: UserPreferences
    private let language: () -> CueLanguage
    private var updating = false
    private var refreshRequested = false
    private var cancelled = false

    init(center: (any TrainingReminderCenter)? = nil, preferences: UserPreferences? = nil,
         language: @escaping () -> CueLanguage = { .current }) {
        self.center = center ?? SystemTrainingReminderCenter()
        self.preferences = preferences ?? .shared
        self.language = language
    }

    func authorization() async -> TrainingReminderAuthorization {
        await center.authorization()
    }

    func enable(at date: Date, calendar: Calendar = .current, weekdays: Set<Int> = Set(1...7)) async -> EnableResult {
        guard !updating else { return .failed(.reminderBusy) }
        guard !weekdays.isEmpty, weekdays.isSubset(of: Set(1...7)) else {
            return .failed(.reminderDayRequired)
        }
        updating = true
        defer { finishUpdate() }
        let result = await schedule(at: date, calendar: calendar, weekdays: weekdays, mayPrompt: true)
        // The caller persists the new preferences after this method returns.
        if result == .scheduled || preferences.reminderEnabled { await applyPendingLanguage() }
        return cancelled ? .failed(.reminderSaveFailed) : result
    }

    private func schedule(at date: Date, calendar: Calendar, weekdays: Set<Int>, mayPrompt: Bool) async -> EnableResult {
        do {
            let status = await center.authorization()
            guard !cancelled else { return .failed(.reminderSaveFailed) }
            let allowed: Bool
            switch status {
            case .allowed:
                allowed = true
            case .notDetermined where mayPrompt:
                allowed = try await center.requestAuthorization()
            case .notDetermined, .denied:
                allowed = false
            }
            guard allowed, !cancelled else { return .permissionDenied }
            let components = calendar.dateComponents([.hour, .minute], from: date)
            try await center.schedule(hour: components.hour ?? 19, minute: components.minute ?? 0, weekdays: weekdays)
            return .scheduled
        } catch SystemTrainingReminderCenter.Failure.restorationFailed {
            preferences.persistReminder(enabled: false)
            return .failed(.reminderRestoreFailed)
        } catch {
            return .failed(.reminderSaveFailed)
        }
    }

    /// No permission prompt during lifecycle reconciliation.
    func reconcile() async {
        guard preferences.reminderEnabled, !updating else { return }
        updating = true
        defer { finishUpdate() }
        let days = preferences.reminderWeekdays
        guard !days.isEmpty, days.isSubset(of: Set(1...7)),
              await schedule(at: preferences.localReminderTime, calendar: .current, weekdays: days,
                             mayPrompt: false) == .scheduled else {
            center.cancel()
            preferences.persistReminder(enabled: false)
            return
        }
        await applyPendingLanguage()
    }

    /// Coalesce rapid changes. Never recreate a user's schedule from stale preferences.
    func refreshLanguage() async {
        if updating {
            refreshRequested = true
            return
        }
        guard preferences.reminderEnabled else { return }
        updating = true
        defer { finishUpdate() }
        refreshRequested = true
        await applyPendingLanguage()
    }

    private func applyPendingLanguage() async {
        guard let updater = center as? any TrainingReminderContentUpdating else { return }
        while refreshRequested, !cancelled {
            refreshRequested = false
            guard await center.authorization() == .allowed, !cancelled else { return }
            do { try await updater.refreshLanguage(language()) }
            catch { NSLog("Weekly reminder language update failed: %@", String(describing: error)) }
        }
    }

    private func finishUpdate() {
        // A disable operation can arrive while UNUserNotificationCenter.add is suspended.
        if cancelled { center.cancel() }
        cancelled = false
        refreshRequested = false
        updating = false
    }

    func disable() {
        if updating { cancelled = true }
        center.cancel()
    }
}
