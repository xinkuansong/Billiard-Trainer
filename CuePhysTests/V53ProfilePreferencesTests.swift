import XCTest
import UIKit
import Photos
import StoreKit
import StoreKitTest
import Combine
@testable import CuePhys

@MainActor
final class V53ProfilePreferencesTests: XCTestCase {
    func testAvatarAccessibilityDescribesOnlyProvidedGender() {
        for (language, expectedDefault, female, male) in [
            (CueLanguage.simplified, "默认头像", "默认头像，性别女", "用户头像，性别男"),
            (.traditional, "預設頭像", "預設頭像，性別女", "使用者頭像，性別男"),
            (.english, "Default profile picture", "Default profile picture, gender: Female", "Profile photo, gender: Male")
        ] {
            XCTAssertEqual(ProfileAvatarView.spokenStatus(.idle, in: language), "")
            XCTAssertEqual(ProfileAvatarView.spokenStatus(.loading, in: language), language.text(.profilePhotoLoading))
            XCTAssertEqual(ProfileAvatarView.spokenStatus(.uploading, in: language), language.text(.profilePhotoUploading))
            XCTAssertEqual(ProfileAvatarView.spokenStatus(.deleting, in: language), language.text(.profilePhotoDeleting))
            XCTAssertEqual(ProfileAvatarView.spokenLabel(hasPhoto: false, gender: .unspecified, in: language), expectedDefault)
            XCTAssertEqual(ProfileAvatarView.spokenLabel(hasPhoto: false, gender: .female, in: language), female)
            XCTAssertEqual(ProfileAvatarView.spokenLabel(hasPhoto: true, gender: .male, in: language), male)
        }
    }

    func testProfileNoticeUsesOperationAndStableReasonOnly() {
        let errors: [(Error, CueLanguage.Key)] = [
            (URLError(.timedOut), .accountTimeout),
            (URLError(.notConnectedToInternet), .accountOffline),
            (AppError.authRequired, .accountSignInAgain),
            (AppError.serverError(statusCode: 401, message: "secret"), .profileRetry),
            (AppError.serverError(statusCode: 403, message: "AGE_CONFIRMATION_REQUIRED"), .profileRetry),
            (AppError.serverError(statusCode: 409, message: ""), .profileRetry),
            (AppError.serverError(statusCode: 503, message: "secret"), .accountServiceUnavailable),
            (AppError.networkError("secret"), .accountConnectionFailed)
        ]
        for operation in [CueLanguage.Key.profileSaveFailed, .avatarLoadFailed, .avatarSaveFailed, .avatarDeleteFailed] {
            for (error, reason) in errors {
                XCTAssertEqual(ProfileNotice(operation, error: error), ProfileNotice(operation, reason))
            }
            XCTAssertNil(ProfileNotice(operation, error: CancellationError()))
            XCTAssertNil(ProfileNotice(operation, error: URLError(.cancelled)))
        }
        let invalid = AppError.serverError(statusCode: 400, message: "message from server")
        XCTAssertEqual(ProfileNotice(.profileSaveFailed, error: invalid)?.detail, .profileCheckFields)
        XCTAssertEqual(ProfileNotice(.avatarSaveFailed, error: invalid)?.detail, .avatarInvalidImage)
        XCTAssertEqual(ProfileNotice(.avatarLoadFailed, error: invalid)?.detail, .profileRetry)
        XCTAssertNil(ProfileNotice(photoError: PHPhotosError(.userCancelled)))
        XCTAssertNil(ProfileNotice(photoError: CocoaError(.userCancelled)))
        XCTAssertEqual(ProfileNotice(photoError: PHPhotosError(.accessUserDenied)),
                       ProfileNotice(.avatarReadFailed, .avatarPhotoAccess))
        XCTAssertEqual(ProfileNotice(photoError: TestFailure()), ProfileNotice(.avatarReadFailed, .avatarPhotoRetry))
    }

    func testProfileDraftFailureDoesNotWriteOrTranslateOwnedValues() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let store = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        let prefs = UserPreferences(defaults: defaults)
        let draft = InitialProfileDraft(displayName: "原名 • Cue", yearsPlaying: .fivePlus, birthDate: "2020-02-31")
        XCTAssertFalse(store.saveInitialProfile(draft, authState: auth, preferences: prefs))
        XCTAssertEqual(store.notice, ProfileNotice(.profileSaveFailed, .profileInvalidBirthday))
        XCTAssertEqual(store.yearsPlaying, .lessThan1)
        XCTAssertNil(store.birthDate)
        XCTAssertTrue(store.saveInitialProfile(InitialProfileDraft(displayName: draft.displayName, preferredSport: .chinese8,
                                                                 yearsPlaying: .fivePlus),
                                               authState: auth, preferences: prefs))
        XCTAssertNil(store.notice)
        XCTAssertEqual(store.personalInfoSummary(in: .simplified), "中八 · 球龄 5 年以上")
        #if DEBUG
        XCTAssertEqual(store.personalInfoSummary(in: .english), "Chinese 8-Ball · 5+ years")
        XCTAssertEqual(store.personalInfoSummary(in: .traditional), "中式八號球 · 球齡 5 年以上")
        #endif
        let restored = OwnerProfileStore(ownerKey: store.ownerKey, defaults: defaults)
        XCTAssertEqual(restored.displayName, draft.displayName)
        XCTAssertEqual(restored.yearsPlaying, .fivePlus)
    }

    func testWeeklyGoalOfflineRetryAndCancellationKeepPersonalInfoNoticeIntact() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        let id = UUID().uuidString
        auth.login(user: AppUser(id: id, provider: .apple, weeklyGoalDays: 4))
        let backend = WeeklyGoalUpdateBackend(userID: id)
        let store = OwnerProfileStore(ownerKey: owner.ownerKey, defaults: defaults, backend: backend)
        store.load(from: auth.currentUser)
        let previous = ProfileNotice(.profileSaveFailed, .profileNameLength)
        store.notice = previous
        let observer = store.$notice.dropFirst().sink { _ in
            XCTFail("A weekly goal update published a Personal Info notice change")
        }
        defer { observer.cancel() }

        func assertSavedDays(_ days: Int, line: UInt = #line) {
            XCTAssertFalse(store.isSaving, line: line)
            XCTAssertEqual(store.notice, previous, line: line)
            XCTAssertEqual(store.weeklyGoalDays, days, line: line)
            XCTAssertEqual(auth.currentUser?.weeklyGoalDays, days, line: line)
            let restored = OwnerProfileStore(ownerKey: OwnerKey.account(id), defaults: defaults, backend: backend)
            XCTAssertEqual(restored.weeklyGoalDays, days, line: line)
        }

        assertSavedDays(4)
        let failure = await store.setWeeklyGoalDays(2, authState: auth)
        XCTAssertEqual(failure, ProfileNotice(.saveFailed, .accountOffline))
        assertSavedDays(4)
        let retry = await store.setWeeklyGoalDays(2, authState: auth)
        XCTAssertNil(retry)
        assertSavedDays(2)
        let cancellation = await store.setWeeklyGoalDays(6, authState: auth)
        XCTAssertNil(cancellation)
        assertSavedDays(2)
        let requests = await backend.requests
        XCTAssertEqual(requests, [2, 2, 6])
    }

    func testGuestWeeklyGoalPersistsLocallyWithoutCallingBackend() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let backend = WeeklyGoalUpdateBackend(userID: UUID().uuidString)
        let store = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults, backend: backend)
        XCTAssertEqual(store.weeklyGoalDays, 3)
        let previous = ProfileNotice(.profileSaveFailed, .profileNameLength)
        store.notice = previous
        let result = await store.setWeeklyGoalDays(5, authState: auth)
        XCTAssertNil(result)
        XCTAssertFalse(store.isSaving)
        XCTAssertEqual(store.notice, previous)
        XCTAssertEqual(store.weeklyGoalDays, 5)
        let restored = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults, backend: backend)
        XCTAssertEqual(restored.weeklyGoalDays, 5)
        let requests = await backend.requests
        XCTAssertTrue(requests.isEmpty)
    }

    func testBirthdayFailureAndCancellationLeaveSavedValueAlone() async {
        let defaults = isolatedDefaults()
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        auth.login(user: AppUser(id: "user-a", provider: .apple, birthDate: "2000-02-29"))
        let failures: [(Error, ProfileNotice?)] = [
            (CancellationError(), nil),
            (AppError.serverError(statusCode: 400, message: "secret"), ProfileNotice(.profileSaveFailed, .profileCheckFields))
        ]
        for (error, notice) in failures {
            let store = OwnerProfileStore(ownerKey: OwnerKey.account("user-a"), defaults: defaults,
                                          backend: ProfileUpdateBackend(result: .failure(error)))
            store.load(from: auth.currentUser)
            let saved = await store.setBirthDate(nil, authState: auth)
            XCTAssertFalse(saved)
            XCTAssertEqual(store.notice, notice)
            XCTAssertFalse(store.isSaving)
            XCTAssertEqual(store.birthDate, "2000-02-29")
            XCTAssertEqual(auth.currentUser?.birthDate, "2000-02-29")
        }
    }

    func testAvatarFailuresDistinguishLoadSaveAndDeleteAndAllowRetry() async {
        let defaults = isolatedDefaults()
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        auth.login(user: AppUser(id: "user-a", provider: .apple, avatarRevision: 2))
        let owner = OwnerKey.account("user-a")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dir) }
        let backend = AvatarFailureBackend()
        let store = AvatarStore(backend: backend, directory: dir)
        await store.load(user: auth.currentUser, ownerKey: owner)
        XCTAssertEqual(store.notice, ProfileNotice(.avatarLoadFailed, .accountOffline))
        await backend.setPhoto(solidImage(.green).pngData())
        await store.load(user: auth.currentUser, ownerKey: owner)
        XCTAssertNil(store.notice)
        let original = store.image?.pngData()
        XCTAssertNotNil(original)
        let saved = await store.save(solidImage(.blue), user: auth.currentUser, ownerKey: owner, authState: auth)
        XCTAssertFalse(saved)
        XCTAssertEqual(store.notice, ProfileNotice(.avatarSaveFailed, .avatarTooLarge))
        XCTAssertEqual(store.image?.pngData(), original)
        let removed = await store.delete(user: auth.currentUser, ownerKey: owner, authState: auth)
        XCTAssertFalse(removed)
        XCTAssertEqual(store.notice, ProfileNotice(.avatarDeleteFailed, .accountTimeout))
        XCTAssertEqual(store.image?.pngData(), original)
        XCTAssertEqual(store.phase, .idle)
        XCTAssertEqual(auth.currentUser?.avatarRevision, 2)
    }

    func testDailySpinTransparencyDefaultsAndPersistsIncludingEndpoints() {
        let defaults = isolatedDefaults()
        let preferences = UserPreferences(defaults: defaults)
        XCTAssertEqual(preferences.dailySpinDiscTransparency, 0.5)
        for value in [0.0, 1.0, 0.73] {
            preferences.dailySpinDiscTransparency = value
            XCTAssertEqual(UserPreferences(defaults: defaults).dailySpinDiscTransparency, value)
        }
    }

    func testGuestPlaceholderNeverBecomesPersonalTextOnUnrelatedEdits() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        let store = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertNil(store.nickname(for: nil))
        await store.setYearsPlaying(.oneToThree, authState: auth)
        XCTAssertNil(defaults.object(forKey: "ownerProfile.\(store.ownerKey).displayName"))
        let restored = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        for language in CueLanguage.allCases {
            XCTAssertNil(restored.nickname(for: nil))
            XCTAssertEqual(restored.presentedName(for: nil, in: language),
                           language.text(.profileUnnamedAccount)
                            .replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
        }
        let explicit = AppMetadata.defaultUserName
        let saved = await restored.saveDisplayName(explicit, authState: auth)
        XCTAssertTrue(saved)
        let named = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertEqual(named.nickname(for: nil), explicit)
        XCTAssertEqual(named.presentedName(for: nil, in: .english), explicit)
    }

    func testMissingAccountNicknameLocalizesWithoutSubmittingThePlaceholder() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        let account = AppUser(id: "user-a", provider: .apple)
        auth.login(user: account)
        let backend = NicknameRecorder()
        let store = OwnerProfileStore(ownerKey: OwnerKey.account(account.id), defaults: defaults, backend: backend)
        store.load(from: auth.currentUser)
        XCTAssertNil(store.nickname(for: auth.currentUser))
        XCTAssertNil(store.nickname(for: AppUser(id: account.id, provider: .apple, displayName: "  ")))
        XCTAssertNil(store.nickname(for: AppUser(id: "other", provider: .apple, displayName: "Other")))
        let persistedKey = "ownerProfile.\(store.ownerKey).displayName"
        let cached = defaults.string(forKey: persistedKey)
        for language in CueLanguage.allCases {
            XCTAssertEqual(store.presentedName(for: auth.currentUser, in: language),
                           language.text(.profileUnnamedAccount)
                .replacingOccurrences(of: "{app}", with: AppMetadata.displayName))
        }
        XCTAssertEqual(defaults.string(forKey: persistedKey), cached)
        let blank = await store.saveDisplayName(store.nickname(for: auth.currentUser) ?? "", authState: auth)
        XCTAssertFalse(blank)
        let submissions = await backend.names
        XCTAssertTrue(submissions.isEmpty)
        let exact = AppMetadata.defaultUserName
        let saved = await store.saveDisplayName(exact, authState: auth)
        XCTAssertTrue(saved)
        let submitted = await backend.names
        XCTAssertEqual(submitted, [exact])
        XCTAssertEqual(store.nickname(for: auth.currentUser), exact)
        for language in CueLanguage.allCases {
            XCTAssertEqual(store.presentedName(for: auth.currentUser, in: language), exact)
        }
    }

    func testLoggedInDisplayNameCommitsOnlyServerResponse() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.login(user: AppUser(id: "user-a", provider: .apple, displayName: "旧昵称"))
        let backend = ProfileUpdateBackend(result: .success(userDTO(name: "服务端昵称")))
        let store = OwnerProfileStore(ownerKey: OwnerKey.account("user-a"),
                                      defaults: defaults, backend: backend)
        store.load(from: auth.currentUser)

        let saved = await store.saveDisplayName("本地输入", authState: auth)
        XCTAssertTrue(saved)
        XCTAssertEqual(store.displayName, "服务端昵称")
        XCTAssertEqual(auth.currentUser?.displayName, "服务端昵称")
    }

    func testFailedDisplayNameDoesNotShowFalseSuccess() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.login(user: AppUser(id: "user-a", provider: .apple, displayName: "旧昵称"))
        let store = OwnerProfileStore(ownerKey: OwnerKey.account("user-a"), defaults: defaults,
                                      backend: ProfileUpdateBackend(result: .failure(TestFailure())))
        store.load(from: auth.currentUser)

        let saved = await store.saveDisplayName("假成功", authState: auth)
        XCTAssertFalse(saved)
        XCTAssertEqual(store.displayName, "旧昵称")
        XCTAssertEqual(auth.currentUser?.displayName, "旧昵称")
    }

    func testDisplayNameValidationMatchesServerTwentyCharacterLimit() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let store = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)

        let accepted = await store.saveDisplayName(
            String(repeating: "球", count: 20), authState: auth
        )
        let rejected = await store.saveDisplayName(
            String(repeating: "球", count: 21), authState: auth
        )
        XCTAssertTrue(accepted)
        XCTAssertFalse(rejected)
        XCTAssertEqual(store.displayName, String(repeating: "球", count: 20))
        XCTAssertEqual(store.errorMessage, "昵称需为 1–20 个字符")
    }

    func testGuestProfilesAreSeparatedByOwner() async {
        let defaults = isolatedDefaults()
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        auth.loginAnonymously()
        let first = OwnerProfileStore(ownerKey: "guest:first", defaults: defaults)
        _ = await first.saveDisplayName("一号游客", authState: auth)
        let second = OwnerProfileStore(ownerKey: "guest:second", defaults: defaults)
        XCTAssertEqual(first.displayName, "一号游客")
        XCTAssertEqual(second.displayName, "CuePhys 用户")
    }

    func testLegacyGlobalProfileMigratesOnlyToDeviceGuest() {
        let defaults = isolatedDefaults()
        defaults.set("nineBall", forKey: "preferredSport")
        defaults.set("advanced", forKey: "skillLevel")
        defaults.set("fivePlus", forKey: "yearsPlaying")
        defaults.set(6, forKey: "weeklyGoalDays")
        let guestOwner = DeviceGuestIdentity.ownerKey(in: defaults)

        let guest = OwnerProfileStore(ownerKey: guestOwner, defaults: defaults)
        let account = OwnerProfileStore(ownerKey: OwnerKey.account("user-a"), defaults: defaults)

        XCTAssertEqual(guest.preferredSport, .nineBall)
        XCTAssertEqual(guest.skillLevel, .advanced)
        XCTAssertEqual(guest.yearsPlaying, .fivePlus)
        XCTAssertEqual(guest.weeklyGoalDays, 6)
        XCTAssertEqual(account.preferredSport, .chinese8)
        XCTAssertEqual(account.weeklyGoalDays, 3)
        XCTAssertNil(defaults.object(forKey: "preferredSport"))
        XCTAssertNil(defaults.object(forKey: "weeklyGoalDays"))
    }

    func testCanonicalServerYearsPlayingRestoresWithoutFallback() {
        let defaults = isolatedDefaults()
        let store = OwnerProfileStore(ownerKey: OwnerKey.account("user-a"), defaults: defaults)

        store.load(from: AppUser(
            id: "user-a",
            provider: .apple,
            yearsPlaying: YearsPlaying.threeToFive.rawValue
        ))

        XCTAssertEqual(store.yearsPlaying, .threeToFive)
    }

    func testAvatarUploadUpdatesRevisionAndFailureRollsBackPreview() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.login(user: AppUser(id: "user-a", provider: .apple, avatarRevision: nil))
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let backend = AvatarTestBackend(uploadResult: .success(userDTO(name: nil, revision: 2)))
        let store = AvatarStore(backend: backend, directory: dir)
        let image = solidImage(.red)
        let uploaded = await store.save(image, user: auth.currentUser,
                                        ownerKey: OwnerKey.account("user-a"), authState: auth)
        XCTAssertTrue(uploaded)
        XCTAssertEqual(auth.currentUser?.avatarRevision, 2)
        XCTAssertNotNil(store.image)

        backend.uploadResult = .failure(TestFailure())
        let previous = store.image?.pngData()
        let failed = await store.save(solidImage(.blue), user: auth.currentUser,
                                      ownerKey: OwnerKey.account("user-a"), authState: auth)
        XCTAssertFalse(failed)
        XCTAssertEqual(store.image?.pngData(), previous)
    }

    func testStaleAccountResponseCannotReplaceCurrentAuthenticatedUser() {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.login(user: AppUser(id: "user-b", provider: .apple, displayName: "账号 B"))

        auth.replaceAuthenticatedUser(
            AppUser(id: "user-a", provider: .apple, displayName: "迟到的账号 A")
        )

        XCTAssertEqual(auth.currentUser?.id, "user-b")
        XCTAssertEqual(auth.currentUser?.displayName, "账号 B")
    }

    func testDeletedAccountProfileCacheIsRemovedWithoutTouchingGuest() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let guest = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        _ = await guest.saveDisplayName("保留的游客", authState: auth)

        let accountKey = OwnerKey.account("user-a")
        let account = OwnerProfileStore(ownerKey: accountKey, defaults: defaults)
        account.load(from: AppUser(id: "user-a", provider: .apple,
                                   displayName: "应删除的账号昵称",
                                   preferredSport: PreferredSport.nineBall.rawValue,
                                   skillLevel: SkillLevel.advanced.rawValue,
                                   yearsPlaying: YearsPlaying.fivePlus.rawValue,
                                   weeklyGoalDays: 6))

        OwnerProfileStore.removeLocalProfile(ownerKey: accountKey, in: defaults)

        let restoredAccount = OwnerProfileStore(ownerKey: accountKey, defaults: defaults)
        let restoredGuest = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertEqual(restoredAccount.displayName, "CuePhys 用户")
        XCTAssertEqual(restoredAccount.preferredSport, .chinese8)
        XCTAssertEqual(restoredAccount.weeklyGoalDays, 3)
        XCTAssertEqual(restoredGuest.displayName, "保留的游客")
    }

    func testDeletedAccountAvatarCacheRemovesAllRevisionsAndKeepsOtherOwners() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("V53AvatarCleanup-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let jpeg = try XCTUnwrap(solidImage(.red).jpegData(compressionQuality: 0.8))
        try jpeg.write(to: directory.appendingPathComponent("account-user-a-r1.jpg"))
        try jpeg.write(to: directory.appendingPathComponent("account-user-a-r2.jpg"))
        try jpeg.write(to: directory.appendingPathComponent("account-user-b-r1.jpg"))
        try jpeg.write(to: directory.appendingPathComponent("guest-device-r1.jpg"))
        let store = AvatarStore(backend: AvatarTestBackend(uploadResult: .failure(TestFailure())),
                                directory: directory)

        await store.load(user: AppUser(id: "user-a", provider: .apple, avatarRevision: 1),
                         ownerKey: OwnerKey.account("user-a"))
        XCTAssertNotNil(store.image)
        XCTAssertGreaterThan(store.diskUsage, 0)

        XCTAssertTrue(store.removeCachedAccountData(userId: "user-a"))
        XCTAssertNil(store.image)
        let names = try Set(FileManager.default.contentsOfDirectory(atPath: directory.path))
        XCTAssertFalse(names.contains("account-user-a-r1.jpg"))
        XCTAssertFalse(names.contains("account-user-a-r2.jpg"))
        XCTAssertTrue(names.contains("account-user-b-r1.jpg"))
        XCTAssertTrue(names.contains("guest-device-r1.jpg"))
    }

    func testLateAvatarUploadFromADoesNotOverwriteLoadedAvatarForB() async throws {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("V53AvatarRace-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let accountAKey = OwnerKey.account("user-a")
        let accountBKey = OwnerKey.account("user-b")
        let red = try XCTUnwrap(solidImage(.red).jpegData(compressionQuality: 0.8))
        let blue = try XCTUnwrap(solidImage(.blue).jpegData(compressionQuality: 0.8))
        try red.write(to: directory.appendingPathComponent("account-user-a-r1.jpg"))
        let backend = DelayedAvatarUploadBackend()
        let store = AvatarStore(backend: backend, directory: directory)
        auth.login(user: AppUser(id: "user-a", provider: .apple, avatarRevision: 1))
        await store.load(user: auth.currentUser, ownerKey: accountAKey)

        let upload = Task {
            await store.save(solidImage(.green), user: auth.currentUser,
                             ownerKey: accountAKey, authState: auth)
        }
        await backend.waitUntilUploadStarts()
        auth.login(user: AppUser(id: "user-b", provider: .apple, avatarRevision: 1))
        let loadB = Task {
            await store.load(user: auth.currentUser, ownerKey: accountBKey)
        }
        await backend.waitUntilFetchStarts()
        await backend.finishUpload(with: userDTO(name: nil, revision: 2))

        let uploadSucceeded = await upload.value
        XCTAssertFalse(uploadSucceeded)
        XCTAssertEqual(auth.currentUser?.id, "user-b")
        XCTAssertEqual(store.phase, .loading)

        await backend.finishFetch(with: blue)
        await loadB.value
        XCTAssertEqual(store.image?.pngData(), UIImage(data: blue)?.pngData())
        XCTAssertEqual(store.phase, .idle)
    }

    func testAppearanceResolutionHonorsOverrideThenPreference() {
        XCTAssertEqual(RootView.resolvedColorScheme(testOverride: .light, mode: .dark), .light)
        XCTAssertEqual(RootView.resolvedColorScheme(testOverride: nil, mode: .dark), .dark)
        XCTAssertNil(RootView.resolvedColorScheme(testOverride: nil, mode: .system))
    }

    func testLegalLinksFailClosedUnlessTheyAreRealHTTPSURLs() {
        XCTAssertNil(AppConfig.validatedLegalURL(nil))
        XCTAssertNil(AppConfig.validatedLegalURL(""))
        XCTAssertNil(AppConfig.validatedLegalURL("http://qiuji.app/privacy"))
        XCTAssertNil(AppConfig.validatedLegalURL("https://example.com/privacy"))
        XCTAssertNil(AppConfig.validatedLegalURL("https://yourdomain.com/terms"))
        XCTAssertEqual(
            AppConfig.validatedLegalURL("https://qiuji.app/privacy")?.absoluteString,
            "https://qiuji.app/privacy"
        )
    }

    func testProfileOverviewUnitsAndBenefitsUseSelectedLanguage() throws {
        let duration = ProfileMonthlyOverviewCard.spokenDuration
        XCTAssertEqual(duration(0, .simplified), "0分钟")
        XCTAssertEqual(duration(61, .simplified), "1小时1分钟")
        XCTAssertEqual(duration(-1, .simplified), "0分钟")
        #if DEBUG
        XCTAssertEqual(duration(61, .traditional), "1小時1分鐘")
        XCTAssertEqual(duration(1, .english), "1 minute")
        XCTAssertEqual(duration(59, .english), "59 minutes")
        XCTAssertEqual(duration(60, .english), "1 hour")
        XCTAssertEqual(duration(61, .english), "1 hour 1 minute")
        XCTAssertEqual(duration(132, .english), "2 hours 12 minutes")
        XCTAssertTrue(AppMetadata.versionDisplay(in: .english).hasPrefix("Version "))
        XCTAssertEqual(AppMetadata.versionDisplay(in: .simplified), AppMetadata.versionDisplay)
        let monthly = StoreKitService.monthlyID
        let expiry = try XCTUnwrap(Calendar(identifier: .gregorian).date(from: DateComponents(year: 2099, month: 2, day: 3)))
        let active = StoreEntitlementSnapshot(productID: monthly, expirationDate: expiry, revocationDate: nil)
        let revoked = StoreEntitlementSnapshot(productID: monthly, expirationDate: expiry, revocationDate: Date())
        for language in CueLanguage.allCases {
            func label(_ products: Set<String>, _ snapshots: [StoreEntitlementSnapshot], _ premium: Bool) -> String {
                SubscriptionManager.entitlementStatusLabel(productIDs: products, snapshots: snapshots,
                                                           isPremium: premium, language: language)
            }
            XCTAssertEqual(label([], [], false), language.text(.profileNoSubscription))
            XCTAssertEqual(label([], [], true), language.text(.profileRefreshPro))
            XCTAssertEqual(label([monthly], [revoked], true), language.text(.profileRefreshSubscription))
            XCTAssertEqual(label([StoreKitService.lifetimeID], [active], true), language.text(.profileActiveForever))
            let dated = label([monthly], [active], true)
            XCTAssertTrue(dated.contains("2099"))
            XCTAssertFalse(dated.contains("{date}"))
            if language == .english { XCTAssertTrue(dated.hasPrefix("Valid until ")) }
        }
        #endif
    }

    func testEntitlementSnapshotShowsExpirationAndLifetimeTruthfully() {
        let expiry = Calendar(identifier: .gregorian).date(
            from: DateComponents(year: 2027, month: 2, day: 3)
        )!
        let subscription = SubscriptionManager.entitlementStatusLabel(
            productIDs: [StoreKitService.monthlyID],
            snapshots: [StoreEntitlementSnapshot(
                productID: StoreKitService.monthlyID,
                expirationDate: expiry,
                revocationDate: nil
            )],
            isPremium: true
        )
        XCTAssertEqual(subscription, "有效至 2027年2月3日")
        XCTAssertEqual(
            SubscriptionManager.entitlementStatusLabel(
                productIDs: [StoreKitService.lifetimeID], snapshots: [], isPremium: true
            ),
            "永久有效"
        )
    }

    func testRestoreLoadingTransitionsPreserveExistingEntitlementLabel() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        _ = try await session.buyProduct(identifier: StoreKitService.lifetimeID, options: [.appAccountToken(StoreKitService.accountToken(for: "storekit-test"))])
        _ = try await waitForEntitlement(StoreKitService.lifetimeID, present: true)
        let manager = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false)
        let auth = AuthState()
        auth.login(user: AppUser(id: "storekit-test", provider: .apple))
        manager.bind(to: auth)
        await manager.checkEntitlements()
        XCTAssertFalse(manager.isLoading)
        XCTAssertEqual(manager.entitlementStatusLabel, "永久有效")
        var loadingStates: [Bool] = []
        var statusLabels: [String] = []
        let observation = manager.$isTransacting.dropFirst().sink { value in
            loadingStates.append(value)
            statusLabels.append(manager.entitlementStatusLabel)
        }
        defer { observation.cancel() }
        let restored = await manager.restorePurchases()
        XCTAssertTrue(restored)
        XCTAssertEqual(loadingStates, [true, false])
        XCTAssertEqual(statusLabels, ["永久有效", "永久有效"])
        XCTAssertFalse(manager.isLoading)
    }

    func testProductTimeoutAllowsRetryBeforeUncooperativeResponseReturns() async throws {
        try await verifyCatalogWait(cancel: false)
    }

    func testLeavingMembershipCancelsWaitWithoutShowingAProductError() async throws {
        try await verifyCatalogWait(cancel: true)
    }

    private func verifyCatalogWait(cancel: Bool) async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer {
            session.resetToDefaultState()
            session.clearTransactions()
        }
        let started = expectation(description: "First product request suspended")
        let stopped = expectation(description: "Caller resumed before the provider")
        let finished = expectation(description: "Late request task finished publishing its response")
        let catalog = DelayedProductCatalog(started: started, returnEmpty: cancel)
        let manager = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false,
                                          productLoader: { try await catalog.load() })
        let waiter = Task {
            await DelayedProductCatalog.$scope.withValue(CatalogRequestScope(finished)) {
                await manager.loadProducts()
            }
            stopped.fulfill()
        }
        await fulfillment(of: [started], timeout: 3)
        XCTAssertTrue(manager.isLoadingProducts)
        await manager.loadProducts()
        let attempts = await catalog.requests
        XCTAssertEqual(attempts, 1)
        if cancel { waiter.cancel() }
        await fulfillment(of: [stopped], timeout: cancel ? 3 : 12)
        if manager.isLoadingProducts {
            // Always release the controlled provider, even on a regression.
            await catalog.release()
            await waiter.value
            return XCTFail("Product UI is waiting for cancellation to finish")
        }
        XCTAssertEqual(manager.productErrorKey, cancel ? nil : .proTimeout)
        XCTAssertTrue(manager.products.isEmpty)
        XCTAssertFalse(manager.isTransacting || manager.isPremium)

        await cancelledCatalogRetry(manager)
        XCTAssertEqual(manager.productErrorKey, cancel ? nil : .proTimeout)
        await manager.retryLoadProducts()
        let price = manager.lifetimeProduct?.displayPrice
        XCTAssertFalse(price?.isEmpty ?? true)
        XCTAssertNil(manager.productErrorKey)
        await cancelledCatalogRetry(manager)
        XCTAssertEqual(manager.lifetimeProduct?.displayPrice, price)
        await catalog.release()
        await fulfillment(of: [finished], timeout: 3)
        await waiter.value
        let total = await catalog.requests
        XCTAssertEqual(total, 2)
        XCTAssertEqual(manager.products.map(\.id), [StoreKitService.lifetimeID])
        XCTAssertEqual(manager.lifetimeProduct?.displayPrice, price)
        XCTAssertNil(manager.productErrorKey)
        XCTAssertFalse(manager.isLoading || manager.isPremium)
        XCTAssertTrue(session.allTransactions().isEmpty)
    }

    private func cancelledCatalogRetry(_ manager: SubscriptionManager) async {
        await Task {
            withUnsafeCurrentTask { $0?.cancel() }
            await manager.retryLoadProducts()
        }.value
    }

    func testOnlyLifetimeAvailableForNewPurchase() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        defer { session.resetToDefaultState() }
        let manager = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false)
        await manager.loadProducts()
        XCTAssertEqual(manager.products.map(\.id), [StoreKitService.lifetimeID])
        XCTAssertEqual(manager.lifetimeProduct?.type, .nonConsumable)
        XCTAssertFalse(manager.lifetimeProduct?.displayPrice.isEmpty ?? true)
        XCTAssertFalse(manager.canPurchase(productID: StoreKitService.monthlyID))
        XCTAssertFalse(manager.canPurchase(productID: StoreKitService.yearlyID))
    }

    func testStoreKitConfigurationLoadsMonthlyYearlyAndLifetimeProducts() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()

        let products = try await Product.products(for: StoreKitService.allProductIDs)
        // The current local catalog has three CuePhys products. Legacy IDs are
        // readable compatibility identifiers, not products in this prelaunch fixture.
        XCTAssertEqual(Set(products.map(\.id)), Set([StoreKitService.monthlyID,
            StoreKitService.yearlyID, StoreKitService.lifetimeID]))
        XCTAssertEqual(
            products.first(where: { $0.id == StoreKitService.monthlyID })?.type,
            .autoRenewable
        )
        XCTAssertEqual(
            products.first(where: { $0.id == StoreKitService.yearlyID })?.type,
            .autoRenewable
        )
        XCTAssertEqual(
            products.first(where: { $0.id == StoreKitService.lifetimeID })?.type,
            .nonConsumable
        )
    }

    func testStoreKitLocalSubscriptionsPurchaseAndExpire() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()

        let monthly = try await session.buyProduct(identifier: StoreKitService.monthlyID)
        XCTAssertEqual(monthly.productID, StoreKitService.monthlyID)
        let monthlySnapshots = try await waitForEntitlement(StoreKitService.monthlyID, present: true)
        XCTAssertNotNil(monthlySnapshots.first(where: { $0.productID == StoreKitService.monthlyID })?.expirationDate)

        try session.expireSubscription(productIdentifier: StoreKitService.monthlyID)
        _ = try await waitForEntitlement(StoreKitService.monthlyID, present: false)

        let yearly = try await session.buyProduct(identifier: StoreKitService.yearlyID)
        XCTAssertEqual(yearly.productID, StoreKitService.yearlyID)
        let yearlySnapshots = try await waitForEntitlement(StoreKitService.yearlyID, present: true)
        XCTAssertNotNil(yearlySnapshots.first(where: { $0.productID == StoreKitService.yearlyID })?.expirationDate)

        session.clearTransactions()
    }

    func testStoreKitLocalLifetimePurchaseSurvivesRestore() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()

        let lifetime = try await session.buyProduct(identifier: StoreKitService.lifetimeID)
        XCTAssertEqual(lifetime.productID, StoreKitService.lifetimeID)
        let purchased = try await waitForEntitlement(StoreKitService.lifetimeID, present: true)
        XCTAssertNil(purchased.first(where: { $0.productID == StoreKitService.lifetimeID })?.expirationDate)

        try await StoreKitService.shared.restorePurchases()
        let restored = try await waitForEntitlement(StoreKitService.lifetimeID, present: true)
        XCTAssertTrue(restored.contains(where: { $0.productID == StoreKitService.lifetimeID }))

        session.clearTransactions()
    }

    func testReminderPermissionDeniedDoesNotSchedule() async {
        let center = ReminderCenterMock(status: .denied)
        let result = await TrainingReminderScheduler(center: center).enable(at: .now)
        XCTAssertEqual(result, .permissionDenied)
        XCTAssertEqual(center.scheduleCount, 0)
    }

    func testReminderAllowedSchedulesAndDisableCancels() async {
        let center = ReminderCenterMock(status: .allowed)
        let scheduler = TrainingReminderScheduler(center: center)
        let result = await scheduler.enable(at: Date(timeIntervalSince1970: 0))
        XCTAssertEqual(result, .scheduled)
        XCTAssertEqual(center.scheduleCount, 1)
        scheduler.disable()
        XCTAssertEqual(center.cancelCount, 1)
    }

    func testDefaultGameFollowsSportUntilManuallySelectedAndSurvivesRestart() {
        let defaults = isolatedDefaults()
        let prefs = UserPreferences(defaults: defaults)
        XCTAssertEqual(prefs.dailyClearanceGame, .chineseEightBall)
        prefs.synchronizeDefaultGame(with: .nineBall)
        XCTAssertEqual(prefs.dailyClearanceGame, .nineBall)
        prefs.synchronizeDefaultGame(with: .both)
        XCTAssertEqual(prefs.dailyClearanceGame, .nineBall)
        let bothRestored = UserPreferences(defaults: defaults)
        bothRestored.synchronizeDefaultGame(with: .both)
        XCTAssertEqual(bothRestored.dailyClearanceGame, .nineBall)
        prefs.synchronizeDefaultGame(with: .chinese8)
        XCTAssertEqual(prefs.dailyClearanceGame, .chineseEightBall)
        // Even selecting the currently displayed value is an explicit choice.
        prefs.selectDailyClearanceGame(.chineseEightBall)
        prefs.synchronizeDefaultGame(with: .nineBall)
        XCTAssertEqual(prefs.dailyClearanceGame, .chineseEightBall)
        let restored = UserPreferences(defaults: defaults)
        restored.synchronizeDefaultGame(with: .nineBall)
        XCTAssertEqual(restored.dailyClearanceGame, .chineseEightBall)
    }

    func testDefaultGamePreservesLegacyExplicitSelection() {
        let defaults = isolatedDefaults()
        defaults.set(DailyClearanceGame.nineBall.rawValue, forKey: DailyClearanceStoreKey.preferredGame)
        let prefs = UserPreferences(defaults: defaults)
        prefs.synchronizeDefaultGame(with: .chinese8)
        XCTAssertEqual(prefs.dailyClearanceGame, .nineBall)
    }

    func testDefaultGameUsesCurrentOwnerProfileAfterLegacyMigrationAndAccountRestore() async {
        let defaults = isolatedDefaults()
        defaults.set(PreferredSport.nineBall.rawValue, forKey: "preferredSport")
        let prefs = UserPreferences(defaults: defaults)
        let guestKey = DeviceGuestIdentity.ownerKey(in: defaults)
        prefs.synchronizeDefaultGame(ownerKey: guestKey, user: nil)
        XCTAssertEqual(prefs.dailyClearanceGame, .nineBall)
        XCTAssertNil(defaults.object(forKey: "preferredSport"))
        let account = AppUser(id: "user-a", provider: .apple,
                              preferredSport: PreferredSport.chinese8.rawValue)
        prefs.synchronizeDefaultGame(ownerKey: OwnerKey.account("user-a"), user: account)
        XCTAssertEqual(prefs.dailyClearanceGame, .chineseEightBall)
        // Logging out restores the guest's choice, not the previous account's profile.
        prefs.synchronizeDefaultGame(ownerKey: guestKey, user: nil)
        XCTAssertEqual(prefs.dailyClearanceGame, .nineBall)
        let restored = UserPreferences(defaults: defaults)
        restored.synchronizeDefaultGame(ownerKey: guestKey, user: nil)
        XCTAssertEqual(restored.dailyClearanceGame, .nineBall)
    }

    func testGuestSportSaveUpdatesDefaultAndFailedAccountSaveDoesNot() async {
        let defaults = isolatedDefaults()
        let prefs = UserPreferences(defaults: defaults)
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let guest = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        await guest.setPreferredSport(.nineBall, authState: auth, preferences: prefs)
        XCTAssertEqual(prefs.dailyClearanceGame, .nineBall)
        let accountUser = AppUser(id: "user-a", provider: .apple,
                                  preferredSport: PreferredSport.nineBall.rawValue)
        auth.login(user: accountUser)
        let backend = ProfileUpdateBackend(result: .failure(TestFailure()))
        let account = OwnerProfileStore(ownerKey: OwnerKey.account("user-a"), defaults: defaults,
                                        backend: backend)
        account.load(from: accountUser)
        await account.setPreferredSport(.chinese8, authState: auth, preferences: prefs)
        XCTAssertEqual(account.preferredSport, .nineBall)
        XCTAssertEqual(prefs.dailyClearanceGame, .nineBall)
        XCTAssertNotNil(account.errorMessage)
    }

    func testProfileBasicsGuestPersistenceClearingAndOwnerIsolation() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(), defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let store = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        let genderSaved = await store.setGender(.female, authState: auth)
        let birthdaySaved = await store.setBirthDate("2000-02-29", authState: auth)
        XCTAssertTrue(genderSaved); XCTAssertTrue(birthdaySaved)
        let restored = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertEqual(restored.gender, .female); XCTAssertEqual(restored.birthDate, "2000-02-29")
        let account = OwnerProfileStore(ownerKey: OwnerKey.account("other"), defaults: defaults)
        XCTAssertEqual(account.gender, .unspecified); XCTAssertNil(account.birthDate)
        _ = await restored.setGender(.unspecified, authState: auth)
        _ = await restored.setBirthDate(nil, authState: auth)
        let cleared = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertEqual(cleared.gender, .unspecified); XCTAssertNil(cleared.birthDate)
        let invalid = await cleared.setBirthDate("2001-02-29", authState: auth)
        XCTAssertFalse(invalid); XCTAssertNil(cleared.birthDate)
    }

    func testProfileBasicsServerTruthAndFailurePreserveExistingValues() async {
        let defaults = isolatedDefaults()
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(), defaults: defaults,
                             ownerContext: CurrentOwnerContext(defaults: defaults))
        auth.login(user: AppUser(id: "user-a", provider: .apple, gender: "male", birthDate: "1990-01-01"))
        var response = userDTO(name: "服务端昵称")
        response.gender = "female"; response.birthDate = "2000-02-29"
        let store = OwnerProfileStore(ownerKey: OwnerKey.account("user-a"), defaults: defaults,
                                      backend: ProfileUpdateBackend(result: .success(response)))
        store.load(from: auth.currentUser)
        let saved = await store.setBirthDate("1999-01-01", authState: auth)
        XCTAssertTrue(saved); XCTAssertEqual(store.birthDate, "2000-02-29")
        XCTAssertEqual(store.gender, .female); XCTAssertEqual(auth.currentUser?.birthDate, "2000-02-29")
        let failing = OwnerProfileStore(ownerKey: store.ownerKey, defaults: defaults,
                                        backend: ProfileUpdateBackend(result: .failure(TestFailure())))
        failing.load(from: auth.currentUser)
        let failed = await failing.setBirthDate(nil, authState: auth)
        XCTAssertFalse(failed); XCTAssertEqual(failing.birthDate, "2000-02-29")
        let genderFailed = await failing.setGender(.male, authState: auth)
        XCTAssertFalse(genderFailed); XCTAssertEqual(failing.gender, .female)
        OwnerProfileStore.removeLocalProfile(ownerKey: store.ownerKey, in: defaults)
        let removed = OwnerProfileStore(ownerKey: store.ownerKey, defaults: defaults)
        XCTAssertNil(removed.birthDate); XCTAssertEqual(removed.gender, .unspecified)
    }

    func testProfileBasicsPartialPayloadAndLegacyDTOCompatibility() throws {
        func json(_ update: UserProfileUpdate) throws -> [String: Any] {
            try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(update)) as? [String: Any])
        }
        let nameOnly = try json(UserProfileUpdate(displayName: "昵称"))
        XCTAssertNil(nameOnly["gender"]); XCTAssertNil(nameOnly["birthDate"])
        let gender = try json(UserProfileUpdate(gender: .male))
        XCTAssertEqual(gender["gender"] as? String, "male"); XCTAssertEqual(gender.count, 1)
        let cleared = try json(UserProfileUpdate(gender: .unspecified, updatesBirthDate: true))
        XCTAssertTrue(cleared["gender"] is NSNull); XCTAssertTrue(cleared["birthDate"] is NSNull)
        let dto = try JSONDecoder().decode(UserDTO.self, from: Data(#"{"id":"old","provider":"apple","displayName":"保留昵称"}"#.utf8))
        XCTAssertNil(dto.birthDate); XCTAssertNil(dto.gender)
        XCTAssertEqual(AppUser(dto: dto).displayName, "保留昵称")
    }

    func testProfileBirthdayUsesCivilDatesAndWholeYears() throws {
        let calendar = Calendar(identifier: .gregorian)
        let before = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 10, day: 16)))
        let birthday = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 10, day: 17)))
        XCTAssertEqual(ProfileBirthday.age("2000-10-17", now: before), 25)
        XCTAssertEqual(ProfileBirthday.age("2000-10-17", now: birthday), 26)
        XCTAssertEqual(ProfileBirthday.age("2026-10-17", now: birthday), 0)
        XCTAssertNotNil(ProfileBirthday.date("2000-02-29", now: birthday))
        for invalid in ["2001-02-29", "2000-2-1", "1899-12-31", "2026-10-18"] {
            XCTAssertNil(ProfileBirthday.date(invalid, now: birthday), invalid)
        }
        XCTAssertEqual(ProfileBirthday.string(birthday), "2026-10-17")
    }

    func testFirstRunDetectsLegacyGuestsSettingsStoresAndCredentials() {
        func existing(_ keys: Set<String> = [], completed: Bool = false,
                      store: Bool = false, credentials: Bool = false) -> Bool {
            FirstRunProfileFlow.hasExistingInstallation(persistedKeys: keys,
                completedOnboarding: completed, hasStore: store, hasCredentials: credentials)
        }
        XCTAssertFalse(existing(["AppleLanguages", "NSLanguages"]))
        for key in [DeviceGuestIdentity.defaultsKey, "preferredSport", "appearanceMode",
                    "ownerProfile.guest:old.birthDate", "hasCompletedOnboarding"] {
            XCTAssertTrue(existing([key]), key)
        }
        XCTAssertTrue(existing(store: true))
        XCTAssertTrue(existing(credentials: true))
        XCTAssertTrue(existing(completed: true))
    }

    func testFirstRunResumesAndSkipIsTerminalDespiteStartupWrites() {
        let defaults = isolatedDefaults()
        let flow = FirstRunProfileFlow(defaults: defaults, hasExistingData: false)
        XCTAssertEqual(flow.stage, .introduction)
        _ = DeviceGuestIdentity.id(in: defaults)
        XCTAssertEqual(FirstRunProfileFlow(defaults: defaults, hasExistingData: true).stage, .introduction)
        flow.finishIntroduction()
        let resumed = FirstRunProfileFlow(defaults: defaults, hasExistingData: true)
        XCTAssertEqual(resumed.stage, .profile)
        let profileBefore = defaults.dictionaryRepresentation().filter { $0.key.hasPrefix("ownerProfile.") }
        resumed.finish()
        resumed.finishIntroduction()
        XCTAssertEqual(FirstRunProfileFlow(defaults: defaults, hasExistingData: false).stage, .completed)
        XCTAssertEqual(profileBefore as NSDictionary,
                       defaults.dictionaryRepresentation().filter { $0.key.hasPrefix("ownerProfile.") } as NSDictionary)
    }

    func testLoginChoiceResumesUntilCompletedAndUnder14BypassesIt() {
        let defaults = isolatedDefaults()
        let flow = FirstRunProfileFlow(defaults: defaults, hasExistingData: false)
        flow.finishIntroduction()
        flow.finishProfile(localTrainingOnly: false)
        XCTAssertEqual(flow.stage, .login)
        XCTAssertEqual(FirstRunProfileFlow(defaults: defaults, hasExistingData: true).stage, .login)
        flow.finish()
        XCTAssertEqual(FirstRunProfileFlow(defaults: defaults, hasExistingData: true).stage, .completed)
        let child = FirstRunProfileFlow(defaults: isolatedDefaults(), hasExistingData: false)
        child.finishIntroduction()
        child.finishProfile(localTrainingOnly: true)
        XCTAssertEqual(child.stage, .completed)
    }

    func testFirstRunUpgradeOnlyWritesProgressMarker() {
        let defaults = isolatedDefaults()
        defaults.set("已有昵称", forKey: "ownerProfile.guest:old.displayName")
        defaults.set("3d", forKey: "table.preferences.savedView")
        defaults.set(false, forKey: "hasCompletedOnboarding")
        let before = defaults.dictionaryRepresentation()
        let flow = FirstRunProfileFlow(defaults: defaults, hasExistingData: true)
        XCTAssertEqual(flow.stage, .completed)
        var after = defaults.dictionaryRepresentation()
        after.removeValue(forKey: FirstRunProfileFlow.progressKey)
        XCTAssertEqual(before as NSDictionary, after as NSDictionary)
    }

    func testFirstRunReturningCredentialsSuppressPendingProfileEvenOffline() {
        let defaults = isolatedDefaults()
        let flow = FirstRunProfileFlow(defaults: defaults, hasExistingData: false)
        flow.finishIntroduction()
        let restored = FirstRunProfileFlow(defaults: defaults, hasExistingData: true, hasCredentials: true)
        XCTAssertEqual(restored.stage, .completed)
        XCTAssertEqual(FirstRunProfileFlow(defaults: defaults, hasExistingData: true).stage, .completed)
    }

    func testInitialProfileOnlySavesChoicesAndPreservesExistingFieldsAndSettings() {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let prefix = "ownerProfile.\(owner.ownerKey)."
        defaults.set("旧昵称", forKey: prefix + "displayName")
        defaults.set("2000-01-01", forKey: prefix + "birthDate")
        defaults.set(ProfileGender.female.rawValue, forKey: prefix + "gender")
        defaults.set(YearsPlaying.fivePlus.rawValue, forKey: prefix + "yearsPlaying")
        defaults.set("3d", forKey: "table.preferences.savedView")
        defaults.set(DailyClearanceGame.chineseEightBall.rawValue, forKey: DailyClearanceStoreKey.preferredGame)
        let prefs = UserPreferences(defaults: defaults)
        let store = OwnerProfileStore(ownerKey: owner.ownerKey, defaults: defaults)
        XCTAssertTrue(store.saveInitialProfile(InitialProfileDraft(displayName: "新昵称",
            preferredSport: .nineBall, yearsPlaying: .lessThan1), authState: auth, preferences: prefs))
        let restored = OwnerProfileStore(ownerKey: owner.ownerKey, defaults: defaults)
        XCTAssertEqual(restored.displayName, "旧昵称")
        XCTAssertEqual(restored.preferredSport, .nineBall)
        XCTAssertEqual(restored.yearsPlaying, .fivePlus)
        XCTAssertEqual(restored.birthDate, "2000-01-01")
        XCTAssertEqual(restored.gender, .female)
        XCTAssertNil(defaults.object(forKey: prefix + "skillLevel"))
        XCTAssertNil(defaults.object(forKey: prefix + "weeklyGoalDays"))
        XCTAssertEqual(prefs.dailyClearanceGame, .chineseEightBall)
        XCTAssertEqual(defaults.string(forKey: "table.preferences.savedView"), "3d")
    }

    func testGuestSkippedChoicesStayAbsentUntilExplicitlySelected() async {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let prefs = UserPreferences(defaults: defaults)
        let store = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertTrue(store.saveInitialProfile(InitialProfileDraft(), authState: auth, preferences: prefs))
        let error = await store.setWeeklyGoalDays(5, authState: auth)
        XCTAssertNil(error)
        let reopened = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertNil(reopened.personalInfoSummary)
        XCTAssertNil(reopened.selectedSport)
        XCTAssertNil(reopened.selectedYears)
        XCTAssertNil(defaults.object(forKey: "ownerProfile.\(owner.guestOwnerKey).preferredSport"))
        XCTAssertNil(defaults.object(forKey: "ownerProfile.\(owner.guestOwnerKey).yearsPlaying"))
        await reopened.setPreferredSport(.chinese8, authState: auth, preferences: prefs)
        XCTAssertEqual(reopened.personalInfoSummary, "中八")
        XCTAssertNil(reopened.selectedYears)
        await reopened.setYearsPlaying(.lessThan1, authState: auth)
        let restored = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertEqual(restored.selectedSport, .chinese8)
        XCTAssertEqual(restored.selectedYears, .lessThan1)
        XCTAssertEqual(restored.personalInfoSummary, "中八 · 球龄 不到 1 年")
    }

    func testGuestYearsOnlyDoesNotInventPreferredSport() {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let store = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        XCTAssertTrue(store.saveInitialProfile(InitialProfileDraft(yearsPlaying: .fivePlus),
                                               authState: auth, preferences: UserPreferences(defaults: defaults)))
        XCTAssertNil(store.selectedSport)
        XCTAssertEqual(store.personalInfoSummary, "球龄 5 年以上")
        #if DEBUG
        XCTAssertEqual(store.personalInfoSummary(in: .traditional), "球齡 5 年以上")
        XCTAssertEqual(store.personalInfoSummary(in: .english), "5+ years")
        #endif
    }

    func testInitialProfileEmptyDraftWritesNothingAndInvalidNameIsAtomic() {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let prefs = UserPreferences(defaults: defaults)
        let store = OwnerProfileStore(ownerKey: owner.ownerKey, defaults: defaults)
        let before = defaults.dictionaryRepresentation()
        XCTAssertTrue(store.saveInitialProfile(InitialProfileDraft(), authState: auth, preferences: prefs))
        XCTAssertEqual(defaults.dictionaryRepresentation() as NSDictionary, before as NSDictionary)
        XCTAssertFalse(store.saveInitialProfile(InitialProfileDraft(displayName: String(repeating: "球", count: 21),
            preferredSport: .nineBall), authState: auth, preferences: prefs))
        XCTAssertEqual(defaults.dictionaryRepresentation() as NSDictionary, before as NSDictionary)
    }

    func testInitialProfileRestoredAccountRejectsStaleGuestDraft() {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        let prefs = UserPreferences(defaults: defaults)
        let guest = OwnerProfileStore(ownerKey: owner.guestOwnerKey, defaults: defaults)
        auth.login(user: AppUser(id: "returning", provider: .apple, displayName: "账号旧昵称"))
        let before = defaults.dictionaryRepresentation()
        XCTAssertFalse(guest.saveInitialProfile(InitialProfileDraft(displayName: "游客草稿",
            preferredSport: .nineBall), authState: auth, preferences: prefs))
        XCTAssertEqual(defaults.dictionaryRepresentation() as NSDictionary, before as NSDictionary)
        XCTAssertEqual(auth.currentUser?.displayName, "账号旧昵称")
    }

    func testInitialProfileNewChoicesPersistAndInferDefaultGame() {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let prefs = UserPreferences(defaults: defaults)
        let store = OwnerProfileStore(ownerKey: owner.ownerKey, defaults: defaults)
        XCTAssertTrue(store.saveInitialProfile(InitialProfileDraft(displayName: " 新球友 ",
            preferredSport: .nineBall, skillLevel: .intermediate, yearsPlaying: .oneToThree),
            authState: auth, preferences: prefs))
        let restored = OwnerProfileStore(ownerKey: owner.ownerKey, defaults: defaults)
        XCTAssertEqual(restored.displayName, "新球友")
        XCTAssertEqual(restored.preferredSport, .nineBall)
        XCTAssertEqual(restored.skillLevel, .intermediate)
        XCTAssertEqual(restored.yearsPlaying, .oneToThree)
        XCTAssertEqual(prefs.dailyClearanceGame, .nineBall)
        XCTAssertNil(defaults.object(forKey: DailyClearanceStoreKey.preferredGame))
    }

    func testInitialFourStepProfilePersistsExplicitFieldsWithoutOverwriting() {
        let defaults = isolatedDefaults()
        let owner = CurrentOwnerContext(defaults: defaults)
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: owner)
        auth.loginAnonymously()
        let prefs = UserPreferences(defaults: defaults)
        let store = OwnerProfileStore(ownerKey: owner.ownerKey, defaults: defaults)
        let before = defaults.dictionaryRepresentation()
        XCTAssertFalse(store.saveInitialProfile(InitialProfileDraft(preferredSport: .zhuifen,
            gender: .male, birthDate: "2999-01-01"), authState: auth, preferences: prefs))
        XCTAssertEqual(before as NSDictionary, defaults.dictionaryRepresentation() as NSDictionary)
        XCTAssertTrue(store.saveInitialProfile(InitialProfileDraft(preferredSport: .zhuifen,
            yearsPlaying: .threeToFive, gender: .male, birthDate: "1996-06-18"), authState: auth, preferences: prefs))
        let restored = OwnerProfileStore(ownerKey: owner.ownerKey, defaults: defaults)
        XCTAssertEqual(restored.preferredSport, .zhuifen)
        XCTAssertEqual(restored.gender, .male)
        XCTAssertEqual(restored.birthDate, "1996-06-18")
        XCTAssertEqual(restored.yearsPlaying, .threeToFive)
        XCTAssertNil(DailyClearanceGame.initialDefault(for: .zhuifen))
        XCTAssertNil(DailyClearanceGame.initialDefault(for: .other))
        XCTAssertTrue(store.saveInitialProfile(InitialProfileDraft(preferredSport: .other,
            gender: .female, birthDate: "2001-01-01"), authState: auth, preferences: prefs))
        XCTAssertEqual(store.preferredSport, .zhuifen)
        XCTAssertEqual(store.gender, .male)
        XCTAssertEqual(store.birthDate, "1996-06-18")
    }

    private func isolatedDefaults() -> UserDefaults {
        let name = "V53ProfilePreferencesTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private func solidImage(_ color: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 20, height: 30)).image { context in
            context.cgContext.setFillColor(color.cgColor)
            context.cgContext.fill(CGRect(x: 0, y: 0, width: 20, height: 30))
        }
    }

    private func waitForEntitlement(
        _ productID: String,
        present: Bool
    ) async throws -> [StoreEntitlementSnapshot] {
        var latest: [StoreEntitlementSnapshot] = []
        for _ in 0..<40 {
            latest = await StoreKitService.shared.currentEntitlements()
            if latest.contains(where: { $0.productID == productID }) == present {
                return latest
            }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        XCTFail("StoreKit entitlement \(productID) did not become present=\(present): \(latest)")
        return latest
    }
}

private struct ProfileAuthBackend: AuthSessionBackend {
    func fetchProfile() async throws -> UserDTO { throw AppError.authRequired }
    func logout() async {}
}

private struct EmptyCredentials: AuthCredentialStore {
    var hasRefreshToken: Bool { false }
    func clearAll() {}
}

/// Inherited by the request and deadline tasks. Wait for both to exit, including
/// delivery to the stream, instead of signalling from inside the fake loader.
private final class CatalogRequestScope: Sendable {
    private let finished: XCTestExpectation
    init(_ finished: XCTestExpectation) { self.finished = finished }
    deinit { finished.fulfill() }
}

/// The first request deliberately ignores cancellation until the test releases it.
/// Retry uses the actual lifetime product from the local StoreKit session.
private actor DelayedProductCatalog {
    @TaskLocal static var scope: CatalogRequestScope?
    private let started: XCTestExpectation
    private let returnEmpty: Bool
    private var pending: CheckedContinuation<Void, Never>?
    private(set) var requests = 0

    init(started: XCTestExpectation, returnEmpty: Bool) {
        self.started = started
        self.returnEmpty = returnEmpty
    }

    func load() async throws -> [Product] {
        requests += 1
        if requests > 1 { return try await StoreKitService.shared.loadProducts() }
        await withCheckedContinuation { continuation in
            pending = continuation
            started.fulfill()
        }
        if returnEmpty { return [] }
        throw URLError(.timedOut)
    }

    func release() {
        pending?.resume()
        pending = nil
    }
}

private actor WeeklyGoalUpdateBackend: UserProfileBackend {
    private let userID: String
    private(set) var requests: [Int?] = []

    init(userID: String) { self.userID = userID }

    func updateProfile(_ update: UserProfileUpdate) async throws -> UserDTO {
        requests.append(update.weeklyGoalDays)
        switch requests.count {
        case 1: throw URLError(.notConnectedToInternet)
        case 2:
            return UserDTO(id: userID, displayName: nil, email: nil, provider: "apple",
                           avatarRevision: nil, preferredSport: "chinese8", skillLevel: "beginner",
                           yearsPlaying: "lessThan1", weeklyGoalDays: update.weeklyGoalDays)
        default: throw CancellationError()
        }
    }
}

private actor NicknameRecorder: UserProfileBackend {
    private(set) var names: [String] = []

    func updateProfile(_ update: UserProfileUpdate) async throws -> UserDTO {
        names.append(update.displayName ?? "")
        return userDTO(name: update.displayName)
    }
}

private final class ProfileUpdateBackend: UserProfileBackend, @unchecked Sendable {
    let result: Result<UserDTO, Error>
    init(result: Result<UserDTO, Error>) { self.result = result }
    func updateProfile(_ update: UserProfileUpdate) async throws -> UserDTO { try result.get() }
}

private final class AvatarTestBackend: AvatarBackend, @unchecked Sendable {
    var uploadResult: Result<UserDTO, Error>
    init(uploadResult: Result<UserDTO, Error>) { self.uploadResult = uploadResult }
    func uploadAvatar(_ jpegData: Data) async throws -> UserDTO { try uploadResult.get() }
    func fetchAvatar(revision: Int) async throws -> Data { Data() }
    func deleteAvatar() async throws -> UserDTO { userDTO(name: nil) }
}

private actor AvatarFailureBackend: AvatarBackend {
    private var photo: Data?
    func setPhoto(_ data: Data?) { photo = data }
    func uploadAvatar(_ jpegData: Data) async throws -> UserDTO {
        throw AppError.serverError(statusCode: 413, message: "secret")
    }
    func fetchAvatar(revision: Int) async throws -> Data {
        guard let photo else { throw URLError(.notConnectedToInternet) }
        return photo
    }
    func deleteAvatar() async throws -> UserDTO { throw URLError(.timedOut) }
}

private actor DelayedAvatarUploadBackend: AvatarBackend {
    private var started = false
    private var startWaiters: [CheckedContinuation<Void, Never>] = []
    private var uploadContinuation: CheckedContinuation<UserDTO, Never>?
    private var fetchStarted = false
    private var fetchWaiters: [CheckedContinuation<Void, Never>] = []
    private var fetchContinuation: CheckedContinuation<Data, Never>?

    func uploadAvatar(_ jpegData: Data) async throws -> UserDTO {
        started = true
        startWaiters.forEach { $0.resume() }
        startWaiters.removeAll()
        return await withCheckedContinuation { uploadContinuation = $0 }
    }

    func waitUntilUploadStarts() async {
        if started { return }
        await withCheckedContinuation { startWaiters.append($0) }
    }

    func finishUpload(with dto: UserDTO) {
        uploadContinuation?.resume(returning: dto)
        uploadContinuation = nil
    }

    func fetchAvatar(revision: Int) async throws -> Data {
        fetchStarted = true
        fetchWaiters.forEach { $0.resume() }
        fetchWaiters.removeAll()
        return await withCheckedContinuation { fetchContinuation = $0 }
    }

    func waitUntilFetchStarts() async {
        if fetchStarted { return }
        await withCheckedContinuation { fetchWaiters.append($0) }
    }

    func finishFetch(with data: Data) {
        fetchContinuation?.resume(returning: data)
        fetchContinuation = nil
    }

    func deleteAvatar() async throws -> UserDTO { userDTO(name: nil) }
}

@MainActor
private final class ReminderCenterMock: TrainingReminderCenter {
    var status: TrainingReminderAuthorization
    var scheduleCount = 0
    var cancelCount = 0
    init(status: TrainingReminderAuthorization) { self.status = status }
    func authorization() async -> TrainingReminderAuthorization { status }
    func requestAuthorization() async throws -> Bool { status == .allowed }
    func schedule(hour: Int, minute: Int) async throws { scheduleCount += 1 }
    func cancel() { cancelCount += 1 }
}

private struct TestFailure: LocalizedError {
    var errorDescription: String? { "测试失败" }
}

private func userDTO(name: String?, revision: Int? = nil) -> UserDTO {
    UserDTO(id: "user-a", displayName: name, email: nil, provider: "apple",
            avatarRevision: revision, preferredSport: "chinese8", skillLevel: "beginner",
            yearsPlaying: "lessThan1", weeklyGoalDays: 3)
}

@MainActor
final class TablePreferencesStoreTests: XCTestCase {
    private func defaults() -> UserDefaults {
        let name = "TablePreferencesStoreTests." + UUID().uuidString
        let result = UserDefaults(suiteName: name)!
        addTeardownBlock { result.removePersistentDomain(forName: name) }
        return result
    }
    func testPracticeCloseupDefaultsRespectGlobalAndLegacyOptOut() {
        let d = defaults()
        let store = TablePreferencesStore(defaults: d)
        let defaultOn: Set<TablePreferencePage> = [
            .massePractice, .jumpPractice,
            .aimPointScene2D, .aimPointScene3D, .accuracy2D, .accuracy3D,
            .bankPractice2D, .bankPractice3D, .defensePractice2D, .defensePractice3D,
            .multiBallPractice, .multiBallPractice3D, .snakePractice, .composer,
            .customFormationPractice, .silu, .bankShot
        ]
        for page in TablePreferencePage.allCases {
            XCTAssertEqual(store.snapshot(for: page).enabled(.closeup), defaultOn.contains(page), page.rawValue)
        }
        store.apply(.closeup, value: 0)
        let restored = TablePreferencesStore(defaults: d)
        XCTAssertTrue(defaultOn.allSatisfy { !restored.snapshot(for: $0).enabled(.closeup) })

        let legacy = defaults()
        legacy.set(false, forKey: PracticeStorageKey.showAimCloseup)
        let migrated = TablePreferencesStore(defaults: legacy)
        for page in defaultOn {
            XCTAssertFalse(migrated.snapshot(for: page).enabled(.closeup), page.rawValue)
        }
    }
    func testRehearsalDefaultsOffAndOnlyUsesGlobalSetting() throws {
        let d = defaults()
        XCTAssertFalse(TablePreferencesStore(defaults: d).general.enabled(.rehearsal))
        // Legacy page overrides must not become hidden settings after the UI is removed.
        let archive: [String: Any] = ["version": 1, "general": ["rehearsal": 0],
            "pages": [TablePreferencePage.freePlay.rawValue: ["rehearsal": 1, "grid": 1]]]
        d.set(try JSONSerialization.data(withJSONObject: archive), forKey: TablePreferencesStore.storageKey)
        let store = TablePreferencesStore(defaults: d)
        XCTAssertFalse(store.snapshot(for: .freePlay).enabled(.rehearsal))
        XCTAssertTrue(store.snapshot(for: .freePlay).enabled(.grid))
        store.apply(.rehearsal, value: 1, to: .freePlay)
        XCTAssertFalse(store.snapshot(for: .freePlay).enabled(.rehearsal))
        store.apply(.rehearsal, value: 1)
        let restarted = TablePreferencesStore(defaults: d)
        XCTAssertTrue(restarted.general.enabled(.rehearsal))
        XCTAssertTrue(restarted.snapshot(for: .freePlay).enabled(.rehearsal))
        for page: TablePreferencePage in [.accuracy2D, .accuracy3D, .separationPractice2D,
            .separationPractice3D, .twoBallPractice2D, .twoBallPractice3D] {
            XCTAssertFalse(restarted.snapshot(for: page).enabled(.rehearsal), "Assessment always strokes directly")
        }
    }
    func testLocalIsolationRestartAndSameValueGlobalOverride() {
        let d = defaults(), s = TablePreferencesStore(defaults: defaults())
        XCTAssertFalse(s.snapshot(for: .freePlay).enabled(.view3D))
        let first = TablePreferencesStore(defaults: d)
        first.apply(.view3D, value: 1, to: .freePlay)
        XCTAssertFalse(first.snapshot(for: .dailyClearance).enabled(.view3D))
        let reopened = TablePreferencesStore(defaults: d)
        XCTAssertTrue(reopened.snapshot(for: .freePlay).enabled(.view3D))
        reopened.apply(.view3D, value: 1)
        reopened.apply(.view3D, value: 0, to: .freePlay)
        reopened.apply(.grid, value: 1, to: .freePlay)
        let revision = reopened.revision
        reopened.reapply(.view3D)
        XCTAssertGreaterThan(reopened.revision, revision)
        XCTAssertTrue(reopened.snapshot(for: .freePlay).enabled(.view3D))
        XCTAssertTrue(reopened.snapshot(for: .freePlay).enabled(.grid))
        XCTAssertFalse(reopened.snapshot(for: .sceneAiming2D).enabled(.view3D))
    }
    func testLegacyMigrationSplitsSharedKeysAndNeverResurrectsThem() {
        let d = defaults()
        d.set(true, forKey: "snakePractice.view3D")
        d.set(0.73, forKey: "bankKick.spinTransparency")
        d.set(true, forKey: "composer.3DTrajectoryHidden")
        d.set(true, forKey: "showAimCloseup")
        d.set("ongoing-game", forKey: "dailyClearance.testDraft")
        let s = TablePreferencesStore(defaults: d)
        XCTAssertTrue(s.snapshot(for: .snakePractice).enabled(.view3D))
        XCTAssertEqual(s.snapshot(for: .bankShot)[.transparency], 0.73)
        XCTAssertEqual(s.snapshot(for: .diamondSystem)[.transparency], 0.73)
        XCTAssertFalse(s.snapshot(for: .drillTryout).enabled(.shows3DTrajectory))
        XCTAssertTrue(s.snapshot(for: .freePlay).enabled(.closeup))
        s.apply(.transparency, value: 0.2, to: .bankShot)
        XCTAssertEqual(s.snapshot(for: .diamondSystem)[.transparency], 0.73)
        s.apply(.transparency, value: 0.5)
        s.apply(.view3D, value: 0)
        let restarted = TablePreferencesStore(defaults: d)
        XCTAssertEqual(restarted.snapshot(for: .bankShot)[.transparency], 0.5)
        XCTAssertFalse(restarted.snapshot(for: .snakePractice).enabled(.view3D))
        XCTAssertTrue(d.bool(forKey: "snakePractice.view3D"))
        XCTAssertEqual(d.string(forKey: "dailyClearance.testDraft"), "ongoing-game")
    }
    func testTrajectoryVisibilityPreservesDetailsAndVisibleSelectionUnhides() {
        let s = TablePreferencesStore(defaults: defaults())
        s.apply(.trajectory, value: 2, to: .freePlay)
        s.apply(.trajectory, value: 1, to: .dailyClearance)
        s.apply(.shows3DTrajectory, value: 0)
        s.reapply(.shows3DTrajectory)
        XCTAssertEqual(s.snapshot(for: .freePlay).trajectoryDetail, .minimal)
        s.apply(.shows3DTrajectory, value: 1)
        XCTAssertEqual(s.snapshot(for: .dailyClearance).trajectoryDetail, .core)
        s.apply(.shows3DTrajectory, value: 0, to: .freePlay)
        s.reapply(.trajectory)
        for page in TablePreferencePage.allCases where page.fields.contains(.trajectory) {
            XCTAssertEqual(s.snapshot(for: page).trajectoryDetail, .full)
            XCTAssertTrue(s.snapshot(for: page).enabled(.shows3DTrajectory))
        }
        XCTAssertFalse(TablePreferencePage.separationAngleAtlas.fields.contains(.trajectory))
    }
    func testEveryFieldOverwritesOnlySupportedPageField() {
        let s = TablePreferencesStore(defaults: defaults())
        for field in TablePreferenceField.allCases {
            for page in TablePreferencePage.allCases where page.fields.contains(field) {
                s.apply(field, value: 1, to: page)
            }
            s.apply(field, value: field.initialValue)
            for page in TablePreferencePage.allCases where page.fields.contains(field) {
                XCTAssertEqual(s.snapshot(for: page)[field], field.initialValue, "\(page)/\(field)")
            }
        }
    }
    func testInvalidMigrationAndInputStayFiniteAndLegal() {
        let d = defaults()
        d.set(Double.nan, forKey: "freePlay.spinDiscTransparency")
        d.set(99, forKey: "trajectoryDetail")
        let s = TablePreferencesStore(defaults: d)
        XCTAssertEqual(s.snapshot(for: .freePlay)[.transparency], 0.5)
        XCTAssertEqual(s.general.trajectoryDetail, .full)
        s.apply(.transparency, value: 2)
        XCTAssertEqual(s.general[.transparency], 1)
        s.apply(.trajectory, value: .infinity)
        XCTAssertEqual(s.general.trajectoryDetail, .full)
    }
}

extension V53ProfilePreferencesTests {
    private func proTestAuth() -> AuthState {
        let defaults = isolatedDefaults()
        let auth = AuthState(backend: ProfileAuthBackend(), credentials: EmptyCredentials(),
                             defaults: defaults, ownerContext: CurrentOwnerContext(defaults: defaults))
        auth.login(user: AppUser(id: "pro-purchase-tests", provider: .apple))
        return auth
    }

    func testProPurchaseCancelledPendingAndConfirmingAreNotUnlocks() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState(); session.disableDialogs = true; session.clearTransactions()
        defer { session.clearTransactions() }
        let products = try await Product.products(for: [StoreKitService.lifetimeID])
        let product = try XCTUnwrap(products.first)
        for outcome in [SubscriptionManager.PurchaseOutcome.cancelled, .pending, .confirming] {
            let manager = SubscriptionManager(entitlementLoader: { [] }, listenForUpdates: false,
                useDebugOverrides: false, purchaseOperation: { _, _ in
                    if outcome == .cancelled { throw CancellationError() }
                    if outcome == .pending { throw StoreError.purchasePending }
                })
            let auth = proTestAuth()
            manager.bind(to: auth)
            await manager.checkEntitlements()
            let result = await manager.purchaseResult(product)
            XCTAssertEqual(result, outcome)
            XCTAssertFalse(manager.isPremium)
            XCTAssertNil(manager.errorMessage)
            XCTAssertFalse(manager.isTransacting)
            if outcome != .cancelled {
                XCTAssertFalse(manager.canPurchase(productID: product.id))
                XCTAssertFalse(manager.canPurchase(productID: StoreKitService.monthlyID))
                manager.resetWaitingPurchaseAfterCancellation()
                if outcome == .pending {
                    XCTAssertNil(manager.awaitingProductID)
                    XCTAssertTrue(manager.canPurchase(productID: product.id))
                } else {
                    XCTAssertEqual(manager.awaitingProductID, product.id)
                    XCTAssertFalse(manager.canPurchase(productID: product.id), "Completed purchases must refresh instead of buying again")
                }
                XCTAssertFalse(manager.isPremium, "Acknowledging cancellation cannot grant access")
            }
        }
        XCTAssertEqual(session.allTransactions().count, 0, "Injected outcomes never fabricate an Apple purchase")
    }

    func testProPurchaseAccountChangeAndConcurrentCallCannotReportSuccess() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState(); session.disableDialogs = true; session.clearTransactions()
        defer { session.clearTransactions() }
        let products = try await Product.products(for: [StoreKitService.lifetimeID])
        let product = try XCTUnwrap(products.first)
        var release: CheckedContinuation<Void, Never>?
        let entered = expectation(description: "purchase entered")
        let manager = SubscriptionManager(entitlementLoader: { [] }, listenForUpdates: false,
            useDebugOverrides: false, purchaseOperation: { _, _ in
                await withCheckedContinuation { continuation in release = continuation; entered.fulfill() }
            })
        let auth = proTestAuth()
        manager.bind(to: auth)
        let pending = Task { await manager.purchaseResult(product) }
        await fulfillment(of: [entered], timeout: 3)
        let duplicate = await manager.purchaseResult(product)
        XCTAssertEqual(duplicate, .busy)
        auth.login(user: AppUser(id: "other-purchase-user", provider: .apple))
        release?.resume()
        let result = await pending.value
        XCTAssertEqual(result, .sessionChanged)
        XCTAssertFalse(manager.isPremium)
    }

    func testProStoreKitPendingApprovalAndRevocation() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState(); session.disableDialogs = true; session.clearTransactions()
        session.askToBuyEnabled = true
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let products = try await Product.products(for: [StoreKitService.lifetimeID])
        let product = try XCTUnwrap(products.first)
        let manager = SubscriptionManager(useDebugOverrides: false)
        let auth = proTestAuth()
        manager.bind(to: auth)
        await manager.checkEntitlements()
        let result = await manager.purchaseResult(product)
        XCTAssertEqual(result, .pending)
        XCTAssertFalse(manager.isPremium)
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.approveAskToBuyTransaction(identifier: transaction.identifier)
        let approved = try await waitForEntitlement(product.id, present: true)
        let receipt = try XCTUnwrap(approved.first(where: { $0.productID == product.id }))
        await manager.checkEntitlements(coalescing: true)
        let owner = StoreKitService.accountToken(for: "pro-purchase-tests")
        if let token = receipt.appAccountToken {
            XCTAssertEqual(token, owner)
            XCTAssertTrue(manager.isPremium)
            print("W10 pending approval: StoreKit returned the purchaser token")
        } else {
            XCTAssertFalse(manager.isPremium)
            XCTAssertTrue(manager.purchaseOwnershipMessage?.contains("没有账号归属信息") == true)
            print("W10 pending approval: StoreKit returned an untagged purchase; ownership verification required")
        }
        XCTAssertNil(manager.awaitingProductID)
        try session.refundTransaction(identifier: transaction.identifier)
        _ = try await waitForEntitlement(product.id, present: false)
        await manager.checkEntitlements()
        XCTAssertFalse(manager.isPremium)
    }

    func testProStoreKitDeclinedApprovalDoesNotUnlockOrDuplicatePurchase() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState(); session.disableDialogs = true; session.clearTransactions()
        session.askToBuyEnabled = true
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let products = try await Product.products(for: [StoreKitService.lifetimeID])
        let product = try XCTUnwrap(products.first)
        let manager = SubscriptionManager(useDebugOverrides: false)
        let auth = proTestAuth()
        manager.bind(to: auth)
        await manager.checkEntitlements()
        let result = await manager.purchaseResult(product)
        XCTAssertEqual(result, .pending)
        let duplicate = await manager.purchaseResult(product)
        XCTAssertNotEqual(duplicate, .unlocked)
        XCTAssertEqual(manager.purchaseOutcome, .pending)
        XCTAssertEqual(session.allTransactions().count, 1)
        let transaction = try XCTUnwrap(session.allTransactions().first)
        try session.declineAskToBuyTransaction(identifier: transaction.identifier)
        await manager.checkEntitlements()
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.purchasedProductIDs.isEmpty)
        manager.resetWaitingPurchaseAfterCancellation()
        XCTAssertNil(manager.awaitingProductID)
        XCTAssertTrue(manager.canPurchase(productID: product.id))
    }

    func testLifetimeRestoresOnlyForPurchasingCuePhysAccount() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState(); session.disableDialogs = true; session.clearTransactions()
        defer { session.clearTransactions(); session.resetToDefaultState() }
        let auth = proTestAuth()
        let manager = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        await manager.loadProducts()
        let product = try XCTUnwrap(manager.lifetimeProduct)
        let bought = await manager.purchaseResult(product)
        XCTAssertEqual(bought, .unlocked)
        let current = await StoreKitService.shared.currentEntitlements()
        XCTAssertEqual(current.first?.appAccountToken, StoreKitService.accountToken(for: "pro-purchase-tests"))

        auth.login(user: AppUser(id: "other-account", provider: .wechat))
        let friend = await manager.restorePurchases()
        XCTAssertFalse(friend)
        XCTAssertFalse(manager.isPremium)
        XCTAssertFalse(manager.canPurchase(productID: product.id))
        XCTAssertEqual(manager.transactionErrorKey, .proOtherOwner)
        XCTAssertTrue(manager.errorMessage?.contains("购买时使用的 CuePhys 账号") == true)
        #if DEBUG
        XCTAssertTrue(CueLanguage.traditional.text(.proOtherOwner).contains("購買時使用的 CuePhys 帳號"))
        XCTAssertTrue(CueLanguage.english.text(.proOtherOwner).contains("CuePhys account you used"))
        #endif

        auth.login(user: AppUser(id: "pro-purchase-tests", provider: .wechat))
        let owner = await manager.restorePurchases()
        XCTAssertTrue(owner)
        XCTAssertNil(manager.ownershipKey)
        XCTAssertNil(manager.transactionErrorKey)
        XCTAssertEqual(manager.entitlementStatusLabel, "永久有效")
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
        let purchase = try XCTUnwrap(session.allTransactions().first(where: { $0.state == .purchased }))
        try session.refundTransaction(identifier: purchase.identifier)
        _ = try await waitForEntitlement(product.id, present: false)
        await manager.checkEntitlements()
        XCTAssertFalse(manager.isPremium)

    }

    func testUnattributedLifetimeCannotBeClaimedByCurrentLogin() async {
        let manager = SubscriptionManager(entitlementLoader: { [
            StoreEntitlementSnapshot(productID: StoreKitService.lifetimeID, expirationDate: nil, revocationDate: nil)
        ] }, listenForUpdates: false, useDebugOverrides: false, restoreOperation: {})
        let auth = proTestAuth()
        manager.bind(to: auth)
        await manager.checkEntitlements()
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.purchaseOwnershipMessage?.contains("没有账号归属信息") == true)
        XCTAssertEqual(manager.ownershipKey, .proNoOwner)
        let restore = await manager.restoreResult()
        XCTAssertEqual(restore.noticeKey, .proNoOwner)
        XCTAssertEqual(manager.transactionErrorKey, .proNoOwner)
        XCTAssertFalse(manager.isPremium)
        for language in CueLanguage.available {
            XCTAssertTrue(language.text(.proNoOwner).contains("contact@youbilliards.com"))
            XCTAssertFalse(language.text(.proOtherOwner).contains("contact@youbilliards.com"))
        }
        XCTAssertFalse(manager.canPurchase(productID: StoreKitService.lifetimeID))
    }

    func testProStoreKitMonthlyCanUpgradeLifetimeAndRestoreBoth() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState(); session.disableDialogs = true; session.clearTransactions()
        defer { session.clearTransactions() }
        _ = try await session.buyProduct(identifier: StoreKitService.monthlyID, options: [.appAccountToken(StoreKitService.accountToken(for: "pro-purchase-tests"))])
        _ = try await waitForEntitlement(StoreKitService.monthlyID, present: true)
        let manager = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false)
        let auth = proTestAuth()
        manager.bind(to: auth)
        await manager.checkEntitlements()
        XCTAssertTrue(manager.canPurchase(productID: StoreKitService.lifetimeID))
        XCTAssertFalse(manager.canPurchase(productID: StoreKitService.yearlyID))
        let products = try await Product.products(for: [StoreKitService.lifetimeID])
        let product = try XCTUnwrap(products.first)
        let result = await manager.purchaseResult(product)
        XCTAssertEqual(result, .unlocked)
        XCTAssertTrue(manager.purchasedProductIDs.contains(StoreKitService.monthlyID))
        XCTAssertTrue(manager.purchasedProductIDs.contains(StoreKitService.lifetimeID))
        XCTAssertFalse(manager.canPurchase(productID: product.id))
        let restored = await manager.restorePurchases()
        XCTAssertTrue(restored)
        XCTAssertEqual(manager.entitlementStatusLabel, "永久有效")
    }
}

extension V53ProfilePreferencesTests {
    func testMembershipDateUsesRegionAndLanguage() throws {
        let date = try XCTUnwrap(Calendar(identifier: .gregorian).date(
            from: DateComponents(year: 2099, month: 2, day: 3, hour: 12)))
        let product = StoreKitService.monthlyID
        let snapshot = StoreEntitlementSnapshot(productID: product, expirationDate: date, revocationDate: nil)
        func label(_ language: CueLanguage, _ region: String) -> String {
            SubscriptionManager.entitlementStatusLabel(
                productIDs: [product], snapshots: [snapshot], isPremium: true,
                language: language, region: Locale(identifier: region))
        }
        XCTAssertEqual(label(.simplified, "en_US"), "有效至 2099年2月3日")
        #if DEBUG
        XCTAssertEqual(label(.traditional, "en_GB"), "有效至 2099年2月3日")
        XCTAssertEqual(label(.english, "en_US"), "Valid until Feb 3, 2099")
        XCTAssertEqual(label(.english, "en_GB"), "Valid until 3 Feb 2099")
        #endif
    }

    #if DEBUG
    func testLegacySubscriptionsKeepGraceAndMissingDatesDistinctAcrossLanguages() async {
        let token = StoreKitService.accountToken(for: "pro-purchase-tests")
        let auth = proTestAuth()
        for (oldID, expectedID) in [
            (StoreKitService.legacyMonthlyID, StoreKitService.monthlyID),
            (StoreKitService.legacyYearlyID, StoreKitService.yearlyID)
        ] {
            let id = StoreKitService.canonicalProductID(oldID)
            XCTAssertEqual(id, expectedID)
            for expiration: Date? in [Date(timeIntervalSince1970: 1), nil] {
                let record = StoreEntitlementSnapshot(productID: id, expirationDate: expiration,
                    revocationDate: nil, appAccountToken: token)
                let manager = SubscriptionManager(entitlementLoader: { [record] },
                    listenForUpdates: false, useDebugOverrides: false)
                manager.bind(to: auth)
                await manager.checkEntitlements()
                for (language, pending, refresh) in [
                    (CueLanguage.simplified, "订阅有效，续订状态待确认", "订阅有效，状态待刷新"),
                    (.traditional, "訂閱有效，續訂狀態待確認", "訂閱有效，狀態待更新"),
                    (.english, "Subscription active. Renewal pending confirmation.", "Subscription active. Status update pending.")
                ] {
                    XCTAssertEqual(manager.entitlementStatusLabel(in: language), expiration == nil ? refresh : pending)
                }
                XCTAssertTrue(manager.isPremium)
                XCTAssertEqual(manager.entitlementSnapshots, [record])
            }
        }
    }

    func testRestoreRetryKeepsExistingAccessAndClearsLocalizedFailure() async {
        let auth = proTestAuth()
        let record = StoreEntitlementSnapshot(productID: StoreKitService.lifetimeID,
            expirationDate: nil, revocationDate: nil, appAccountToken: StoreKitService.accountToken(for: "pro-purchase-tests"))
        var calls = 0
        let manager = SubscriptionManager(entitlementLoader: { [record] }, listenForUpdates: false,
            useDebugOverrides: false, restoreOperation: {
                calls += 1
                if calls == 1 { throw StoreKitError.unknown }
            })
        manager.bind(to: auth)
        await manager.checkEntitlements()
        XCTAssertTrue(manager.isPremium)
        let failed = await manager.restoreResult()
        XCTAssertEqual(failed.noticeKey, .proRestoreFailed)
        XCTAssertEqual(manager.transactionErrorKey, .proRestoreFailed)
        for (language, message) in [
            (CueLanguage.simplified, "App Store 未能同步购买记录。请检查购买时使用的 Apple 账户，稍后重试。"),
            (.traditional, "App Store 未能同步購買紀錄。請檢查購買時使用的 Apple 帳號，稍後再試。"),
            (.english, "The App Store couldn’t sync purchases. Check the Apple Account you used to buy Pro and try again later.")
        ] {
            XCTAssertEqual(failed.noticeKey.map { language.text($0) }, message)
        }
        XCTAssertTrue(manager.isPremium)
        XCTAssertEqual(manager.entitlementSnapshots, [record])
        let retried = await manager.restoreResult()
        XCTAssertEqual(retried, .restored)
        XCTAssertEqual(calls, 2)
        XCTAssertNil(manager.transactionErrorKey)
        XCTAssertTrue(manager.isPremium)
        XCTAssertEqual(manager.entitlementSnapshots, [record])
    }
    #endif

    func testRestoreAfterSwitchOrCancellationNeverGrantsOldPurchaseToGuestOrNewAccount() async {
        let record = StoreEntitlementSnapshot(productID: StoreKitService.lifetimeID,
            expirationDate: nil, revocationDate: nil, appAccountToken: StoreKitService.accountToken(for: "pro-purchase-tests"))
        for failure: Error in [CancellationError(), StoreKitError.userCancelled, URLError(.timedOut)] {
            let auth = proTestAuth()
            var calls = 0
            let manager = SubscriptionManager(entitlementLoader: { [record] }, listenForUpdates: false,
                useDebugOverrides: false, restoreOperation: {
                    calls += 1
                    auth.login(user: AppUser(id: "other-restore-account", provider: .apple))
                    throw failure
                })
            let guest = await manager.restoreResult()
            XCTAssertEqual(guest.noticeKey, .proLoginRestore)
            XCTAssertEqual(calls, 0)
            manager.bind(to: auth)
            await manager.checkEntitlements()
            XCTAssertTrue(manager.isPremium)
            let result = await manager.restoreResult()
            XCTAssertEqual(result, failure is URLError ? .sessionChanged : .cancelled)
            XCTAssertEqual(calls, 1)
            await manager.checkEntitlements()
            XCTAssertFalse(manager.isPremium)
            XCTAssertTrue(manager.entitlementSnapshots.isEmpty)
            XCTAssertEqual(manager.ownershipKey, .proOtherOwner)
            XCTAssertNil(manager.transactionErrorKey)
            XCTAssertFalse(manager.isTransacting)
        }
    }

    func testRestoreNoticesDistinguishCancellationAndFailures() async {
        for (error, expected): (Error?, CueLanguage.Key?) in [
            (CancellationError(), nil), (StoreKitError.userCancelled, nil),
            (URLError(.notConnectedToInternet), .accountOffline),
            (StoreKitError.networkError(URLError(.timedOut)), .accountTimeout),
            (StoreKitError.unknown, .proRestoreFailed), (nil, .proMissing)
        ] {
            let manager = SubscriptionManager(entitlementLoader: { [] }, listenForUpdates: false,
                useDebugOverrides: false, restoreOperation: { if let error { throw error } })
            let auth = proTestAuth()
            manager.bind(to: auth)
            let outcome = await manager.restoreResult()
            XCTAssertEqual(outcome.noticeKey, expected)
            XCTAssertEqual(manager.transactionErrorKey, expected)
            XCTAssertNil(manager.productErrorKey)
            XCTAssertFalse(manager.isPremium)
            XCTAssertFalse(manager.isTransacting)
            if expected == nil { XCTAssertEqual(outcome, .cancelled) }
        }
    }

    func testRestoreNoticesDoNotCrossAccountsOrDuplicateCalls() async {
        let auth = proTestAuth()
        var second: SubscriptionManager.RestoreOutcome?
        weak var active: SubscriptionManager?
        let manager = SubscriptionManager(entitlementLoader: { [] }, listenForUpdates: false,
            useDebugOverrides: false, restoreOperation: {
                second = await active?.restoreResult()
                auth.login(user: AppUser(id: "another-owner", provider: .apple))
            })
        active = manager
        manager.bind(to: auth)
        let outcome = await manager.restoreResult()
        XCTAssertEqual(second, .busy)
        XCTAssertNil(second?.noticeKey)
        XCTAssertEqual(outcome, .sessionChanged)
        XCTAssertEqual(outcome.noticeKey, .proSwitched)
        XCTAssertNil(manager.transactionErrorKey)
        XCTAssertFalse(manager.isTransacting)
    }

    func testPurchaseErrorsNeverShowRawMessages() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let products = try await Product.products(for: [StoreKitService.lifetimeID])
        let product = try XCTUnwrap(products.first)
        for (error, expected): (Error, CueLanguage.Key?) in [
            (StoreError.failedVerification, .proVerification),
            (NSError(domain: "fixture", code: 7, userInfo: [NSLocalizedDescriptionKey: "raw"]), .proFailed),
            (StoreKitError.userCancelled, nil)
        ] {
            let manager = SubscriptionManager(entitlementLoader: { [] }, listenForUpdates: false,
                useDebugOverrides: false, purchaseOperation: { _, _ in throw error })
            let auth = proTestAuth()
            manager.bind(to: auth)
            await manager.checkEntitlements()
            let outcome = await manager.purchaseResult(product)
            XCTAssertEqual(outcome, expected == nil ? .cancelled : .failed)
            XCTAssertEqual(manager.transactionErrorKey, expected)
            XCTAssertNil(manager.productErrorKey)
            XCTAssertNil(manager.awaitingProductID)
            XCTAssertFalse(manager.isPremium)
        }
    }

    func testBenefitCatalogRetainsOrderAndFreeAllowancesAcrossLanguages() throws {
        let groupIDs = ["training", "library", "accuracy", "control", "position", "advanced", "records"]
        let itemIDs = [["daily", "plans"], ["drills"], ["aiming"], ["atlases"],
                       ["position", "positionPractice", "snake", "photo"],
                       ["bank", "advancedPractice"], ["history", "statistics"]]
        for language in CueLanguage.allCases {
            let groups = ProBenefits.groups(in: language)
            XCTAssertEqual(groups.map(\.id), groupIDs)
            XCTAssertEqual(groups.map { $0.items.map(\.id) }, itemIDs)
            let position = try XCTUnwrap(groups.first { $0.id == "position" })
            XCTAssertEqual(position.title, language.text(.proBenefitGroupPosition))
            XCTAssertEqual(position.items.first?.title, language.text(.proBenefitPosition))
            XCTAssertNotEqual(position.title, position.items.first?.title)
            let terms = try XCTUnwrap(groups.first { $0.id == "accuracy" }?.detail)
            let questions = TrainingProject.ordinaryFreeDailyLimit
            let racks = TrainingProject.multiBall.freeDailyLimit
            XCTAssertTrue(terms.contains(language.countText(questions == 1 ? .proBenefitQuestionOne : .proBenefitQuestionMany, questions)))
            XCTAssertTrue(terms.contains(language.countText(racks == 1 ? .proBenefitRackOne : .proBenefitRackMany, racks)))
            let items = groups.flatMap(\.items)
            let history = try XCTUnwrap(items.first { $0.id == "history" }?.subtitle)
            XCTAssertTrue(history.contains(language.homeDays(HistoryAccessController.freeDaysLimit)))
            let copy = groups.map(\.title) + [terms] + items.flatMap { [$0.title, $0.subtitle] }
            for text in copy {
                XCTAssertFalse(text.isEmpty || text.contains("{") || text.contains("}"), text)
                #if DEBUG
                if language == .english {
                    XCTAssertNil(text.range(of: #"[\p{Han}]"#, options: .regularExpression), text)
                }
                #endif
            }
        }
        XCTAssertEqual(ProBenefits.premium.map(\.subtitle), ProBenefits.groups(in: .simplified).flatMap(\.items).map(\.subtitle))
    }
}

extension V53ProfilePreferencesTests {
    private var lifetimeRecord: StoreEntitlementSnapshot {
        .init(productID: StoreKitService.lifetimeID, expirationDate: nil, revocationDate: nil,
              appAccountToken: StoreKitService.accountToken(for: "pro-purchase-tests"))
    }

    func testLifetimeRechecksBeforeCallingApplePurchase() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let products = try await Product.products(for: [StoreKitService.lifetimeID])
        let product = try XCTUnwrap(products.first)
        let auth = proTestAuth()
        var records: [StoreEntitlementSnapshot] = []
        var purchases = 0
        let manager = SubscriptionManager(entitlementLoader: { records }, listenForUpdates: false,
            useDebugOverrides: false, purchaseOperation: { _, _ in purchases += 1 })
        manager.bind(to: auth)
        await manager.checkEntitlements(coalescing: true)
        XCTAssertFalse(manager.isPremium)
        records = [lifetimeRecord]
        let result = await manager.purchaseResult(product)
        XCTAssertEqual(result, .unlocked)
        XCTAssertEqual(purchases, 0)
        XCTAssertTrue(manager.isPremium)
    }

    func testLifetimeAutomaticRecoveryAcrossRelaunchLoginAndRefund() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let id = StoreKitService.lifetimeID
        _ = try await session.buyProduct(identifier: id, options: [
            .appAccountToken(StoreKitService.accountToken(for: "pro-purchase-tests"))
        ])
        _ = try await waitForEntitlement(id, present: true)
        let auth = proTestAuth()
        for _ in 0..<2 {
            let manager = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false,
                restoreOperation: { XCTFail("Automatic checks cannot prompt for credentials") })
            manager.bind(to: auth)
            await manager.checkEntitlements(coalescing: true)
            XCTAssertTrue(manager.isPremium)
            XCTAssertFalse(manager.canPurchase(productID: id))
            await auth.logout()
            XCTAssertFalse(manager.isPremium)
            auth.login(user: AppUser(id: "other-purchase-user", provider: .wechat))
            await manager.checkEntitlements(coalescing: true)
            XCTAssertFalse(manager.isPremium)
            XCTAssertEqual(manager.ownershipKey, .proOtherOwner)
            auth.login(user: AppUser(id: "pro-purchase-tests", provider: .wechat))
            await manager.checkEntitlements(coalescing: true)
            XCTAssertTrue(manager.isPremium)
        }
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
        let original = try XCTUnwrap(session.allTransactions().first { $0.state == .purchased })
        try session.refundTransaction(identifier: original.identifier)
        _ = try await waitForEntitlement(id, present: false)
        let fresh = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false)
        fresh.bind(to: auth)
        await fresh.checkEntitlements(coalescing: true)
        XCTAssertFalse(fresh.isPremium)
    }
}

extension V53ProfilePreferencesTests {
    func testLifetimeTemporaryEmptyReadNeverPublishesDowngrade() async {
        let auth = proTestAuth()
        let valid = lifetimeRecord
        var reads = 0
        var lookups = 0
        let manager = SubscriptionManager(entitlementLoader: {
            reads += 1
            return reads == 2 ? [] : [valid]
        }, lifetimeLookup: {
            lookups += 1
            return .init()
        }, listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        await manager.checkEntitlements(coalescing: true)
        XCTAssertTrue(manager.isPremium)
        var lostAccess = false
        let observer = manager.$isPremium.sink { if !$0 { lostAccess = true } }
        await manager.checkEntitlements()
        XCTAssertEqual(lookups, 1)
        XCTAssertEqual(reads, 3)
        XCTAssertTrue(manager.isPremium)
        XCTAssertFalse(lostAccess)
        observer.cancel()
    }

    func testLifetimeColdStartHintCannotUnlockOrTriggerRepurchase() async {
        let auth = proTestAuth()
        let defaults = isolatedDefaults()
        let valid = lifetimeRecord
        let first = SubscriptionManager(entitlementLoader: { [valid] }, recoveryDefaults: defaults,
            listenForUpdates: false, useDebugOverrides: false)
        first.bind(to: auth)
        await first.checkEntitlements(coalescing: true)
        XCTAssertTrue(first.isPremium)

        var lookup = StoreEntitlementRead()
        let reopened = SubscriptionManager(entitlementLoader: { [] }, lifetimeLookup: { lookup },
            recoveryDefaults: defaults, listenForUpdates: false, useDebugOverrides: false)
        reopened.bind(to: auth)
        await reopened.checkEntitlements(coalescing: true)
        XCTAssertFalse(reopened.isPremium)
        XCTAssertTrue(reopened.needsLifetimeRecovery)
        XCTAssertFalse(reopened.canPurchase(productID: valid.productID))
        XCTAssertEqual(reopened.accessDecision(requiresPremium: true), .checkingEntitlements)
        lookup = .init(records: [valid])
        await reopened.checkEntitlements()
        XCTAssertTrue(reopened.isPremium)
        XCTAssertFalse(reopened.needsLifetimeRecovery)

        lookup = .init(revokedOwners: [StoreKitService.accountToken(for: "pro-purchase-tests")])
        await reopened.checkEntitlements()
        XCTAssertFalse(reopened.isPremium)
        XCTAssertFalse(reopened.needsLifetimeRecovery)
        XCTAssertTrue(reopened.canPurchase(productID: valid.productID))
        lookup = .init()
        await reopened.checkEntitlements()
        XCTAssertFalse(reopened.needsLifetimeRecovery)
    }

    func testLifetimeRecoveryRejectsUnverifiedAndMismatchedResults() async {
        let auth = proTestAuth()
        var lookup = StoreEntitlementRead(lifetimeUnverified: true)
        let manager = SubscriptionManager(entitlementLoader: { [] }, lifetimeLookup: { lookup },
            listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        await manager.checkEntitlements(coalescing: true)
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.needsLifetimeRecovery)
        var other = lifetimeRecord
        other.appAccountToken = StoreKitService.accountToken(for: "other")
        lookup = .init(records: [other])
        await manager.checkEntitlements()
        XCTAssertEqual(manager.ownershipKey, .proOtherOwner)
        XCTAssertFalse(manager.isPremium)
        XCTAssertFalse(manager.canPurchase(productID: other.productID))
    }
}

extension V53ProfilePreferencesTests {
    func testLifetimeReloginDuringOutageKeepsRepurchaseBlocked() async {
        let auth = proTestAuth()
        let defaults = isolatedDefaults()
        var records = [lifetimeRecord]
        let manager = SubscriptionManager(entitlementLoader: { records }, lifetimeLookup: { .init() },
            recoveryDefaults: defaults, listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        await manager.checkEntitlements(coalescing: true)
        XCTAssertTrue(manager.isPremium)
        await auth.logout()
        XCTAssertFalse(manager.isPremium)
        records = []
        auth.login(user: AppUser(id: "other", provider: .apple))
        await manager.checkEntitlements(coalescing: true)
        XCTAssertFalse(manager.isPremium)
        auth.login(user: AppUser(id: "pro-purchase-tests", provider: .wechat))
        await manager.checkEntitlements(coalescing: true)
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.needsLifetimeRecovery)
        XCTAssertFalse(manager.canPurchase(productID: StoreKitService.lifetimeID))
        records = [lifetimeRecord]
        await manager.checkEntitlements()
        XCTAssertTrue(manager.isPremium)
        XCTAssertFalse(manager.needsLifetimeRecovery)
    }

    private func unfinishedLifetimeIDs() async -> Set<UInt64> {
        var ids: Set<UInt64> = []
        for await result in Transaction.unfinished {
            if case .verified(let transaction) = result, transaction.productID == StoreKitService.lifetimeID {
                ids.insert(transaction.id)
            }
        }
        return ids
    }

    func testLifetimeUnfinishedWaitsForMatchingLoginThenFinishes() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let id = StoreKitService.lifetimeID
        let token = StoreKitService.accountToken(for: "pro-purchase-tests")
        // Simulate an interruption between a successful purchase and delivery.
        let products = try await Product.products(for: [id])
        let product = try XCTUnwrap(products.first)
        guard case .success(.verified(let purchase)) = try await product.purchase(options: [.appAccountToken(token)]) else {
            return XCTFail("The StoreKit test purchase must succeed before testing recovery")
        }
        XCTAssertEqual(purchase.appAccountToken, token)
        _ = try await waitForEntitlement(id, present: true)
        let initial = await unfinishedLifetimeIDs()
        XCTAssertEqual(initial.count, 1)
        let auth = proTestAuth()
        auth.login(user: AppUser(id: "other", provider: .apple))
        let manager = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        await manager.checkEntitlements(coalescing: true)
        XCTAssertFalse(manager.isPremium)
        let waiting = await unfinishedLifetimeIDs()
        XCTAssertEqual(waiting, initial)
        auth.login(user: AppUser(id: "pro-purchase-tests", provider: .wechat))
        await manager.checkEntitlements(coalescing: true)
        XCTAssertTrue(manager.isPremium)
        let completed = await unfinishedLifetimeIDs()
        XCTAssertTrue(completed.isEmpty)
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
    }
}

extension V53ProfilePreferencesTests {
    func testLifetimePurchaseFinishesExactlyAfterDelivery() async throws {
        let session = try SKTestSession(configurationFileNamed: "Products")
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        defer { session.clearTransactions() }
        let auth = proTestAuth()
        let productID = StoreKitService.lifetimeID
        let products = try await Product.products(for: [productID])
        let product = try XCTUnwrap(products.first)
        var finished: [UInt64] = []
        weak var observed: SubscriptionManager?
        let manager = SubscriptionManager(listenForUpdates: false, useDebugOverrides: false,
            finishOperation: { tx in
                XCTAssertEqual(observed?.isPremium, true)
                XCTAssertEqual(observed?.accessDecision(requiresPremium: true), .allowed)
                XCTAssertEqual(observed?.entitlementSnapshots.first?.transactionID, tx.id)
                XCTAssertEqual(tx.appAccountToken, StoreKitService.accountToken(for: "pro-purchase-tests"))
                finished.append(tx.id)
                await tx.finish()
            })
        observed = manager
        manager.bind(to: auth)
        let outcome = await manager.purchaseResult(product)
        XCTAssertEqual(outcome, .unlocked)
        await manager.checkEntitlements()
        XCTAssertEqual(finished.count, 1)
        let outstanding = await unfinishedLifetimeIDs()
        XCTAssertTrue(outstanding.isEmpty)
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
    }

    func testLifetimeHistoryOnNewDevicePreventsPaymentButCannotAuthorize() async {
        let auth = proTestAuth()
        let token = StoreKitService.accountToken(for: "pro-purchase-tests")
        var read = StoreEntitlementRead(lifetimeHistory: [token])
        let manager = SubscriptionManager(entitlementLoader: { [] }, lifetimeLookup: { read },
            listenForUpdates: false, useDebugOverrides: false)
        manager.bind(to: auth)
        await manager.checkEntitlements(coalescing: true)
        XCTAssertFalse(manager.isPremium)
        XCTAssertTrue(manager.needsLifetimeRecovery)
        XCTAssertFalse(manager.canPurchase(productID: StoreKitService.lifetimeID))
        read = .init(lifetimeHistory: [nil])
        await manager.checkEntitlements()
        XCTAssertEqual(manager.ownershipKey, .proNoOwner)
        XCTAssertFalse(manager.canPurchase(productID: StoreKitService.lifetimeID))
        read = .init(lifetimeHistory: [StoreKitService.accountToken(for: "other")])
        await manager.checkEntitlements()
        XCTAssertEqual(manager.ownershipKey, .proOtherOwner)
        XCTAssertFalse(manager.canPurchase(productID: StoreKitService.lifetimeID))
        read = .init(records: [lifetimeRecord])
        await manager.checkEntitlements()
        XCTAssertTrue(manager.isPremium)
        XCTAssertNil(manager.ownershipKey)
    }
}
