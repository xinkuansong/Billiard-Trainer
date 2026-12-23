import Foundation

/// Persist neither the translated message nor the raw response. The same failure can
/// be shown on the initial survey, the profile page, or its birthday sheet.
struct ProfileNotice: Equatable {
    let title: CueLanguage.Key
    let detail: CueLanguage.Key

    init(_ title: CueLanguage.Key, _ detail: CueLanguage.Key) {
        self.title = title
        self.detail = detail
    }

    init?(_ title: CueLanguage.Key, error: Error) {
        guard !Task.isCancelled else { return nil }
        self.title = title
        let fallback: CueLanguage.Key = title == .avatarReadFailed ? .avatarPhotoRetry : .profileRetry
        switch error {
        case is CancellationError, URLError.cancelled, CocoaError.userCancelled:
            return nil
        case URLError.notConnectedToInternet:
            detail = .accountOffline
        case URLError.timedOut:
            detail = .accountTimeout
        case is URLError, AppError.networkError:
            detail = .accountConnectionFailed
        case AppError.authRequired:
            detail = .accountSignInAgain
        case AppError.serverError(let status, _):
            // A bare 401 or 403 does not establish session expiry or an age restriction.
            switch status {
            case 400 where title == .profileSaveFailed: detail = .profileCheckFields
            case 400 where title == .avatarSaveFailed, 415 where title == .avatarSaveFailed: detail = .avatarInvalidImage
            case 413 where title == .avatarSaveFailed: detail = .avatarTooLarge
            case 408, 504: detail = .accountTimeout
            case 500...599: detail = .accountServiceUnavailable
            default: detail = fallback
            }
        default:
            detail = fallback
        }
    }
}

extension PreferredSport {
    func profileLabel(in language: CueLanguage) -> String {
        switch self {
        case .chinese8: language.text(.homeRunoutEight)
        case .nineBall: language.text(.homeRunoutNine)
        case .zhuifen: language.text(.profileZhuifen)
        case .both: language.text(.profileBoth)
        case .other: language.text(.profileOther)
        }
    }
}

extension YearsPlaying {
    func profileLabel(in language: CueLanguage) -> String {
        switch self {
        case .lessThan1: language.text(.profileFirstYear)
        case .oneToThree: language.text(.profileOneToThree)
        case .threeToFive: language.text(.profileThreeToFive)
        case .fivePlus: language.text(.profileFivePlus)
        }
    }
}

extension ProfileGender {
    func profileLabel(in language: CueLanguage) -> String {
        switch self {
        case .male: language.text(.profileMale)
        case .female: language.text(.profileFemale)
        case .unspecified: language.text(.profilePrivate)
        }
    }
}

protocol UserProfileBackend: Sendable {
    func updateProfile(_ update: UserProfileUpdate) async throws -> UserDTO
}

extension BackendSyncService: UserProfileBackend {}

/// 当前 owner 的资料状态。账号资料以服务端响应为真源；游客资料只存本机且按
/// guest ownerKey 隔离，切换账号不会互相覆盖。
@MainActor
final class OwnerProfileStore: ObservableObject {
    @Published private(set) var displayName: String
    @Published private(set) var preferredSport: PreferredSport
    @Published private(set) var skillLevel: SkillLevel
    @Published private(set) var yearsPlaying: YearsPlaying
    @Published private(set) var gender: ProfileGender = .unspecified
    @Published private(set) var birthDate: String?
    @Published private(set) var weeklyGoalDays: Int
    @Published private(set) var isSaving = false
    @Published var notice: ProfileNotice?
    // Compatibility for existing callers. Views resolve both keys in their current language.
    var errorMessage: String? { notice.map { CueLanguage.simplified.text($0.detail) } }

    let ownerKey: String
    private var guestNickname: String?
    private let defaults: UserDefaults
    private let backend: any UserProfileBackend
    private static let persistedFields = [
        "displayName", "preferredSport", "skillLevel", "yearsPlaying", "weeklyGoalDays", "gender", "birthDate",
    ]

    init(ownerKey: String,
         defaults: UserDefaults = .standard,
         backend: any UserProfileBackend = BackendSyncService.shared) {
        if ownerKey == DeviceGuestIdentity.ownerKey(in: defaults) {
            Self.migrateLegacyGuestProfile(in: defaults)
        }
        self.ownerKey = ownerKey
        self.defaults = defaults
        self.backend = backend
        // An absent guest field is a localized placeholder, never a nickname.
        // Treat already stored names as personal, even when equal to the default.
        let savedName = defaults.string(forKey: Self.key(ownerKey, "displayName"))?.nilIfBlank
        guestNickname = OwnerKey.isAccount(ownerKey) ? nil : savedName
        displayName = savedName ?? AppMetadata.defaultUserName
        preferredSport = PreferredSport(rawValue:
            defaults.string(forKey: Self.key(ownerKey, "preferredSport")) ?? "") ?? .chinese8
        skillLevel = SkillLevel(rawValue:
            defaults.string(forKey: Self.key(ownerKey, "skillLevel")) ?? "") ?? .beginner
        yearsPlaying = YearsPlaying(rawValue:
            defaults.string(forKey: Self.key(ownerKey, "yearsPlaying")) ?? "") ?? .lessThan1
        gender = ProfileGender(rawValue: defaults.string(forKey: Self.key(ownerKey, "gender")) ?? "") ?? .unspecified
        birthDate = defaults.string(forKey: Self.key(ownerKey, "birthDate")).flatMap { ProfileBirthday.date($0) != nil ? $0 : nil }
        let days = defaults.integer(forKey: Self.key(ownerKey, "weeklyGoalDays"))
        weeklyGoalDays = (1...7).contains(days) ? days : 3
    }

    // A fallback game or duration is not an answer to a skipped guest question.
    var selectedSport: PreferredSport? {
        if OwnerKey.isAccount(ownerKey) { return preferredSport }
        return defaults.string(forKey: Self.key(ownerKey, "preferredSport")).flatMap(PreferredSport.init(rawValue:))
    }

    var selectedYears: YearsPlaying? {
        if OwnerKey.isAccount(ownerKey) { return yearsPlaying }
        return defaults.string(forKey: Self.key(ownerKey, "yearsPlaying")).flatMap(YearsPlaying.init(rawValue:))
    }

    var personalInfoSummary: String? { personalInfoSummary(in: .simplified) }
    func personalInfoSummary(in language: CueLanguage) -> String? {
        guard let sport = selectedSport else {
            guard let years = selectedYears else { return nil }
            let label = years.profileLabel(in: language)
            return language == .english ? label : language.text(.profileYears) + " " + label
        }
        guard let years = selectedYears else { return sport.profileLabel(in: language) }
        return language.text(.profileSummary)
            .replacingOccurrences(of: "{sport}", with: sport.profileLabel(in: language))
            .replacingOccurrences(of: "{years}", with: years.profileLabel(in: language))
    }
    var goalSummary: String { "每周 \(weeklyGoalDays) 天" }

    /// First-use submission only fills explicitly selected, absent guest fields. It never
    /// applies a whole default profile or sends a guest draft to a restored account.
    func saveInitialProfile(_ draft: InitialProfileDraft, authState: AuthState,
                            preferences: UserPreferences? = nil) -> Bool {
        let preferences = preferences ?? .shared
        guard !authState.isLoading, !authState.isLoggedIn,
              ownerKey == DeviceGuestIdentity.ownerKey(in: defaults) else {
            notice = ProfileNotice(.profileSaveFailed, .profileChanged)
            return false
        }
        let name = draft.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count <= 20 else {
            notice = ProfileNotice(.profileSaveFailed, .profileNameTooLong)
            return false
        }
        if let date = draft.birthDate, ProfileBirthday.date(date) == nil {
            notice = ProfileNotice(.profileSaveFailed, .profileInvalidBirthday)
            return false
        }
        func fill(_ field: String, value: String?, apply: () -> Void) {
            guard let value, defaults.object(forKey: Self.key(ownerKey, field)) == nil else { return }
            defaults.set(value, forKey: Self.key(ownerKey, field))
            apply()
        }
        fill("displayName", value: name.isEmpty ? nil : name) { guestNickname = name; displayName = name }
        fill("preferredSport", value: draft.preferredSport?.rawValue) {
            preferredSport = draft.preferredSport!
            preferences.synchronizeDefaultGame(with: preferredSport)
        }
        fill("skillLevel", value: draft.skillLevel?.rawValue) { skillLevel = draft.skillLevel! }
        fill("yearsPlaying", value: draft.yearsPlaying?.rawValue) { yearsPlaying = draft.yearsPlaying! }
        fill("gender", value: draft.gender?.rawValue) { gender = draft.gender! }
        fill("birthDate", value: draft.birthDate) { birthDate = draft.birthDate }
        if draft.ageBand == .under14 {
            authState.chooseLocalTrainingForAge()
        } else if let band = draft.ageBand, authState.canImportGuestData, !authState.localTrainingOnly {
            GuestAgeAnswer.save(band, in: defaults)
        }
        notice = nil
        return true
    }

    static func shortID(_ user: AppUser?) -> String {
        user.map { String($0.id.prefix(7)) } ?? "—"
    }

    // Account caches can contain a generated default. Only the matching account
    // can distinguish a missing nickname from a user who actually chose that text.
    func nickname(for user: AppUser?) -> String? {
        guard OwnerKey.isAccount(ownerKey) else { return guestNickname }
        guard let user, OwnerKey.account(user.id) == ownerKey else { return nil }
        return user.displayName?.nilIfBlank
    }

    func presentedName(for user: AppUser?, in language: CueLanguage) -> String {
        nickname(for: user) ?? language.text(.profileUnnamedAccount)
            .replacingOccurrences(of: "{app}", with: AppMetadata.displayName)
    }

    func load(from user: AppUser?) {
        guard let user, OwnerKey.account(user.id) == ownerKey else { return }
        displayName = user.displayName?.nilIfBlank ?? AppMetadata.defaultUserName
        preferredSport = user.preferredSport.flatMap(PreferredSport.init(rawValue:)) ?? .chinese8
        skillLevel = user.skillLevel.flatMap(SkillLevel.init(rawValue:)) ?? .beginner
        yearsPlaying = user.yearsPlaying.flatMap(YearsPlaying.init(rawValue:)) ?? .lessThan1
        gender = user.gender.flatMap(ProfileGender.init(rawValue:)) ?? .unspecified
        birthDate = user.birthDate.flatMap { ProfileBirthday.date($0) != nil ? $0 : nil }
        weeklyGoalDays = user.weeklyGoalDays.flatMap { (1...7).contains($0) ? $0 : nil } ?? 3
        persistAll()
    }

    func saveDisplayName(_ value: String, authState: AuthState) async -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        // Keep this limit identical to backend/src/services/userProfile.js.
        // Validate before issuing the request so 21–40 character names cannot appear
        // accepted locally and then fail only after the server round trip.
        guard (1...20).contains(trimmed.count) else {
            notice = ProfileNotice(.profileSaveFailed, .profileNameLength)
            return false
        }
        return await save(
            update: UserProfileUpdate(displayName: trimmed),
            authState: authState,
            guestMutation: { self.guestNickname = trimmed; self.displayName = trimmed }
        )
    }

    func setPreferredSport(_ value: PreferredSport, authState: AuthState,
                           preferences: UserPreferences? = nil) async {
        let preferences = preferences ?? .shared
        guard !isSaving else { return }
        let old = preferredSport
        preferredSport = value
        if !(await save(update: UserProfileUpdate(preferredSport: value.rawValue), authState: authState)) {
            preferredSport = old
        } else {
            preferences.synchronizeDefaultGame(with: preferredSport)
        }
    }

    func setSkillLevel(_ value: SkillLevel, authState: AuthState) async {
        guard !isSaving else { return }
        let old = skillLevel
        skillLevel = value
        if !(await save(update: UserProfileUpdate(skillLevel: value.rawValue), authState: authState)) {
            skillLevel = old
        }
    }

    func setYearsPlaying(_ value: YearsPlaying, authState: AuthState) async {
        guard !isSaving else { return }
        let old = yearsPlaying
        yearsPlaying = value
        if !(await save(update: UserProfileUpdate(yearsPlaying: value.rawValue), authState: authState)) {
            yearsPlaying = old
        }
    }

    /// The goal screen owns this result. A late failure must not appear in Personal Info.
    func setWeeklyGoalDays(_ value: Int, authState: AuthState) async -> ProfileNotice? {
        guard !isSaving, (1...7).contains(value) else { return nil }
        let old = weeklyGoalDays
        weeklyGoalDays = value
        let result = await persist(update: UserProfileUpdate(weeklyGoalDays: value), authState: authState)
        if !result.saved { weeklyGoalDays = old }
        return result.failure.map { ProfileNotice(.saveFailed, $0.detail) }
    }

    func setGender(_ value: ProfileGender, authState: AuthState) async -> Bool {
        await save(update: UserProfileUpdate(gender: value), authState: authState,
                   guestMutation: { self.gender = value })
    }

    func setBirthDate(_ value: String?, authState: AuthState) async -> Bool {
        if let value, ProfileBirthday.date(value) == nil {
            notice = ProfileNotice(.profileSaveFailed, .profileInvalidBirthday); return false
        }
        if AuthState.requiresLocalTraining(birthday: value) {
            authState.keepGuestDataLocal()
            if authState.hasLocalAccount {
                authState.chooseLocalTrainingForAge(underageBirthday: true)
                notice = ProfileNotice(.profileSaveFailed, .loginAgeLocal)
                return false
            }
        }
        return await save(update: UserProfileUpdate(birthDate: value, updatesBirthDate: true),
                          authState: authState, guestMutation: { self.birthDate = value })
    }

    @discardableResult
    private func save(update: UserProfileUpdate,
                      authState: AuthState,
                      guestMutation: (() -> Void)? = nil) async -> Bool {
        guard !isSaving else { return false }
        notice = nil
        let result = await persist(update: update, authState: authState, guestMutation: guestMutation)
        if let failure = result.failure { notice = failure }
        return result.saved
    }

    private func persist(update: UserProfileUpdate, authState: AuthState,
                         guestMutation: (() -> Void)? = nil) async -> (saved: Bool, failure: ProfileNotice?) {
        if !authState.isLoggedIn {
            guestMutation?()
            if var guest = authState.currentUser {
                guest.displayName = guestNickname
                authState.replaceGuestUser(guest)
            }
            persistAll(guestUpdate: update)
            return (true, nil)
        }

        isSaving = true
        defer { isSaving = false }
        do {
            let user = AppUser(dto: try await backend.updateProfile(update))
            guard authState.isLoggedIn,
                  authState.currentUser?.id == user.id,
                  OwnerKey.account(user.id) == ownerKey else {
                return (false, ProfileNotice(.profileSaveFailed, .profileAccountChanged))
            }
            authState.replaceAuthenticatedUser(user)
            load(from: user)
            return (true, nil)
        } catch {
            return (false, ProfileNotice(.profileSaveFailed, error: error))
        }
    }

    private func persistAll(guestUpdate: UserProfileUpdate? = nil) {
        defaults.set(gender.rawValue, forKey: Self.key(ownerKey, "gender"))
        defaults.set(birthDate, forKey: Self.key(ownerKey, "birthDate"))
        if OwnerKey.isAccount(ownerKey) || guestNickname != nil {
            defaults.set(displayName, forKey: Self.key(ownerKey, "displayName"))
        }
        // Guest profile import reads these keys. Saving an unrelated field must not create them.
        if OwnerKey.isAccount(ownerKey) || guestUpdate?.preferredSport != nil {
            defaults.set(preferredSport.rawValue, forKey: Self.key(ownerKey, "preferredSport"))
        }
        defaults.set(skillLevel.rawValue, forKey: Self.key(ownerKey, "skillLevel"))
        if OwnerKey.isAccount(ownerKey) || guestUpdate?.yearsPlaying != nil {
            defaults.set(yearsPlaying.rawValue, forKey: Self.key(ownerKey, "yearsPlaying"))
        }
        defaults.set(weeklyGoalDays, forKey: Self.key(ownerKey, "weeklyGoalDays"))
    }

    private static func key(_ owner: String, _ field: String) -> String {
        "ownerProfile.\(owner).\(field)"
    }

    /// Account profile values are a server-backed cache. Once that account has been deleted,
    /// remove every account-scoped presentation value while leaving the device guest intact.
    static func removeLocalProfile(ownerKey: String, in defaults: UserDefaults = .standard) {
        guard ownerKey.hasPrefix("account:") else { return }
        persistedFields.forEach { defaults.removeObject(forKey: key(ownerKey, $0)) }
    }

    /// v53 之前个人资料误存为设备全局偏好。只迁到当前设备游客一次，避免登录账号
    /// 继承另一位用户的昵称、球种、水平和周目标。
    static func migrateLegacyGuestProfile(in defaults: UserDefaults = .standard) {
        let owner = DeviceGuestIdentity.ownerKey(in: defaults)
        let mappings = ["preferredSport", "skillLevel", "yearsPlaying"]
        for field in mappings {
            let destination = key(owner, field)
            if defaults.object(forKey: destination) == nil,
               let legacy = defaults.string(forKey: field) {
                defaults.set(legacy, forKey: destination)
            }
            defaults.removeObject(forKey: field)
        }

        let destination = key(owner, "weeklyGoalDays")
        if defaults.object(forKey: destination) == nil,
           let legacy = defaults.object(forKey: "weeklyGoalDays") as? Int,
           (1...7).contains(legacy) {
            defaults.set(legacy, forKey: destination)
        }
        defaults.removeObject(forKey: "weeklyGoalDays")
    }
}

private extension String {
    var nilIfBlank: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

/// Optional, explicitly supplied profile information; never inferred from avatars or names.
enum ProfileGender: String, CaseIterable, Identifiable {
    case unspecified, male, female
    var id: String { rawValue }
    var title: String {
        switch self { case .unspecified: "不透露"; case .male: "男"; case .female: "女" }
    }
    var symbol: String? {
        switch self { case .unspecified: nil; case .male: "♂"; case .female: "♀" }
    }
}

enum ProfileBirthday {
    private static var formatter: DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = .current
        f.dateFormat = "yyyy-MM-dd"
        f.isLenient = false
        return f
    }
    static func string(_ date: Date) -> String { formatter.string(from: date) }
    static func date(_ value: String, now: Date = .now) -> Date? {
        let f = formatter
        guard let date = f.date(from: value), f.string(from: date) == value,
              value >= "1900-01-01", value <= f.string(from: now) else { return nil }
        return date
    }
    static func age(_ value: String, now: Date = .now) -> Int? {
        guard let birth = date(value, now: now) else { return nil }
        return Calendar(identifier: .gregorian).dateComponents([.year], from: birth, to: now).year
    }
}
