import XCTest
import CryptoKit

/// Native login layout and interaction checks using an isolated, offline guest.
@MainActor
final class LoginAppearanceUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func openLogin(wechatInstalled: Bool = false, language: String = "zh-Hans",
                           extraArgs: [String] = []) -> XCUIApplication {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-syncRepair.loginSheet", "-v50.inMemoryStore", "-v51.followSystemAppearance",
            "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", language
        ] + (wechatInstalled ? ["-login.fixtureWeChatInstalled"] : []) + extraArgs)
        let later = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["以后"]
        if later.waitForExistence(timeout: 2) { later.tap() }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        if language == "en" {
            let profile = app.descendants(matching: .any).matching(identifier: "Profile").firstMatch
            XCTAssertTrue(profile.waitForExistence(timeout: 10))
            profile.tap()
        } else {
            app.switchTab(.profile)
        }
        let entry = app.buttons["profile.login"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15))
        entry.tap()
        XCTAssertTrue(app.buttons["login.apple"].waitForExistence(timeout: 8))
        return app
    }

    private func capture(_ name: String, app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "login-" + name
        shot.lifetime = .keepAlways
        add(shot)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "login-" + name + "-accessibility"
        tree.lifetime = .keepAlways
        add(tree)
    }

    func testLoginWithoutWeChatKeepsAppleAndGuest() {
        let previous = XCUIDevice.shared.appearance
        defer { XCUIDevice.shared.appearance = previous }
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = appearance
            let app = openLogin(extraArgs: [appearance == .light ? "-v54.forceLight" : "-v54.forceDark"])
            XCTAssertFalse(app.buttons["login.wechat"].exists)
            XCTAssertTrue(app.buttons["login.apple"].isEnabled)
            let guest = app.buttons["login.anonymous"]
            XCTAssertGreaterThan(guest.frame.minY, app.buttons["login.apple"].frame.maxY)
            capture(appearance == .light ? "no-wechat-light" : "no-wechat-dark", app: app)
            verifyLegalFooter(app)
            for _ in 0..<4 where !guest.isHittable { app.swipeDown() }
            guest.tap()
            XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 5))
            app.terminate()
        }
    }

    func testLoginLayoutAndAnonymousExit() {
        let previous = XCUIDevice.shared.appearance
        defer { XCUIDevice.shared.appearance = previous }
        for appearance in [XCUIDevice.Appearance.light, .dark] {
            XCUIDevice.shared.appearance = appearance
            let app = openLogin(wechatInstalled: true, extraArgs: [appearance == .light ? "-v54.forceLight" : "-v54.forceDark"])
            let apple = app.buttons["login.apple"]
            let wechat = app.buttons["login.wechat"]
            XCTAssertTrue(wechat.exists)
            XCTAssertEqual(apple.frame.width, wechat.frame.width, accuracy: 1)
            XCTAssertEqual(apple.frame.height, 52, accuracy: 1)
            XCTAssertEqual(wechat.frame.height, 52, accuracy: 1)
            XCTAssertEqual(wechat.frame.minY - apple.frame.maxY, 12, accuracy: 1)
            XCTAssertGreaterThan(app.buttons["login.anonymous"].frame.minY, wechat.frame.maxY)
            capture(appearance == .light ? "after-light" : "after-dark", app: app)
            verifyLegalFooter(app)
            let anonymous = app.buttons["login.anonymous"]
            for _ in 0..<4 where !anonymous.isHittable { app.swipeDown() }
            XCTAssertTrue(anonymous.isHittable)
            anonymous.tap()
            XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 5))
            app.terminate()
        }
    }

    func testLanguageDoesNotDetermineWeChatAvailability() {
        for (language, apple, wechat, guest) in [
            ("en", "Sign in with Apple", "Log in with WeChat", "Continue as Guest"),
            ("zh-Hant", "使用 Apple 登入", "使用微信登入", "先以訪客身分體驗")
        ] {
            for installed in [false, true] {
                let app = openLogin(wechatInstalled: installed, language: language)
                defer { app.terminate() }
                XCTAssertEqual(app.buttons["login.apple"].label, apple)
                XCTAssertEqual(app.buttons["login.anonymous"].label, guest)
                let button = app.buttons["login.wechat"]
                XCTAssertEqual(button.exists, installed)
                if installed { XCTAssertEqual(button.label, wechat) }
                capture("\(language)-installed-\(installed)", app: app)
                verifyLegalFooter(app)
                let exit = app.buttons["login.anonymous"]
                for _ in 0..<4 where !exit.isHittable { app.swipeDown() }
                exit.tap()
                XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 5))
            }
        }
    }

    private func verifyLegalFooter(_ app: XCUIApplication) {
        let notice = app.staticTexts["login.legalNotice"]
        for _ in 0..<4 where !notice.isHittable { app.swipeUp() }
        XCTAssertTrue(notice.isHittable)
        let terms = app.descendants(matching: .any).matching(identifier: "login.terms").firstMatch
        let privacy = app.descendants(matching: .any).matching(identifier: "login.privacy").firstMatch
        XCTAssertTrue(terms.isHittable)
        XCTAssertTrue(privacy.isHittable)
        XCTAssertGreaterThan(notice.frame.minY, max(terms.frame.maxY, privacy.frame.maxY))
        capture("legal-footer", app: app)
    }

    func testLargeTextReachability() {
        let app = openLogin(extraArgs: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        capture("large-text-top", app: app)
        verifyLegalFooter(app)
        let anonymous = app.buttons["login.anonymous"]
        for _ in 0..<5 where !anonymous.isHittable { app.swipeDown() }
        XCTAssertTrue(anonymous.isHittable)
        anonymous.tap()
        XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 5))
    }

    func testLoginAgeGateAndMockAppleCompletion() {
        var app = openLogin(wechatInstalled: true)
        app.buttons["login.wechat"].tap()
        let ageChoice = app.buttons["已满 14 周岁"]
        XCTAssertTrue(ageChoice.waitForExistence(timeout: 5))
        let cancel = app.buttons["暂不回答，继续本机训练"]
        capture("wechat-age-gate", app: app)
        if cancel.exists {
            cancel.tap()
        } else {
            // iOS 26 presents a popover and omits the explicit cancel row.
            let outside = app.otherElements["PopoverDismissRegion"]
            XCTAssertTrue(outside.exists)
            outside.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.15)).tap()
            XCTAssertFalse(ageChoice.exists)
        }
        XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 5))
        app.terminate()

        app = openLogin()
        XCTAssertFalse(app.buttons["login.wechat"].exists)
        app.buttons["login.apple"].tap()
        let confirm = app.buttons["已满 14 周岁"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        let consent = app.alerts["开启训练数据云同步？"]
        XCTAssertTrue(consent.waitForExistence(timeout: 15))
        capture("mock-apple-sync-consent", app: app)
        consent.buttons["仅保存在本机"].tap()
        XCTAssertFalse(app.buttons["login.apple"].exists)
    }
}

/// Real-account acceptance only. Third-party authorization is always performed by the owner.
final class WeChatRealDeviceAcceptanceTests: XCTestCase {
    private let app = XCUIApplication()
    private var originalSync: String?

    override func setUpWithError() throws {
        continueAfterFailure = false
        #if targetEnvironment(simulator)
        throw XCTSkip("Requires the explicitly authorized physical iPhone")
        #else
        guard ProcessInfo.processInfo.environment["CUEPHYS_REAL_SERVICE_VALIDATION"] == "1" else {
            throw XCTSkip("Real-account validation must be explicitly enabled")
        }
        app.launchArguments = []
        app.launchEnvironment = [:]
        #endif
    }

    private func evidence(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name + "-private"; attachment.lifetime = .keepAlways; add(attachment)
    }

    private func verifyAccount() {
        let header = app.buttons["profile.accountHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 300), "Waiting for owner authorization and server login")
        let id = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "ID: ")).firstMatch
        XCTAssertTrue(id.waitForExistence(timeout: 15), "Account ID must be visible for identity comparison")
        let hash = SHA256.hash(data: Data(id.label.utf8)).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(hash, ProcessInfo.processInfo.environment["CUEPHYS_EXPECTED_ACCOUNT_LABEL_SHA256"])
        XCTAssertFalse(app.alerts["尚未关联 CuePhys 账号"].exists)
        XCTAssertFalse(app.buttons["profile.login"].exists)
    }

    private func verifySettings() {
        let settings = app.staticTexts["数据管理"]
        for _ in 0..<6 where !settings.isHittable { app.swipeUp() }
        XCTAssertTrue(settings.isHittable); settings.tap()
        let sync = app.switches["settings.cloudSync"]
        XCTAssertTrue(sync.waitForExistence(timeout: 45), "Online authentication must complete")
        let value = sync.value as? String
        XCTAssertTrue(["0", "1"].contains(value ?? ""))
        if let originalSync { XCTAssertEqual(value, originalSync) }
        else { originalSync = value }
        app.navigationBars.buttons.firstMatch.tap()
        let security = app.staticTexts["账号安全"]
        for _ in 0..<6 where !security.isHittable { app.swipeUp() }
        XCTAssertTrue(security.isHittable); security.tap()
        for method in ["apple", "wechat"] {
            let binding = app.buttons["settings.bind." + method]
            for _ in 0..<6 where !binding.isHittable { app.swipeUp() }
            XCTAssertTrue(binding.exists)
            XCTAssertFalse(binding.isEnabled, "Already linked provider must remain linked")
            XCTAssertTrue(binding.label.contains("已绑定"))
        }
        evidence("account-settings-both-providers")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(settings.isHittable); settings.tap()
    }

    private func openProfile() {
        app.terminate(); app.launch(); app.switchTab(.profile)
    }

    private func verifyCancelledLogin() {
        let wechat = app.buttons["login.wechat"]
        XCTAssertTrue(wechat.waitForExistence(timeout: 20))
        let enabled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: wechat)
        XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 20), .completed)
        XCTAssertFalse(app.buttons["profile.accountHeader"].exists)
    }

    private func logoutAndOpenLogin() {
        openProfile(); verifyAccount()
        let logout = app.buttons["退出登录"]
        for _ in 0..<8 where !logout.isHittable { app.swipeUp() }
        XCTAssertTrue(logout.isHittable); logout.tap()
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForNonExistence(timeout: 30))
        openProfile()
        XCTAssertFalse(app.buttons["profile.accountHeader"].exists, "Explicit logout must survive cold launch")
        let login = app.buttons["profile.login"]
        for _ in 0..<6 where !login.isHittable { app.swipeDown() }
        XCTAssertTrue(login.isHittable); login.tap()
    }

    func test01CurrentAccountAndColdLaunch() {
        openProfile(); verifyAccount(); evidence("account-baseline")
        verifySettings()
        openProfile(); verifyAccount(); verifySettings()
        print("WECHAT_ACCEPTANCE baselineAndColdLaunch=passed")
    }

    func test02WeChatLoginAndSessionPersistence() {
        openProfile(); verifyAccount(); verifySettings()
        logoutAndOpenLogin()
        let wechat = app.buttons["login.wechat"]
        XCTAssertTrue(wechat.waitForExistence(timeout: 15)); wechat.tap()
        print("WECHAT_ACCEPTANCE NEEDS_USER_WECHAT_ALLOW")
        verifyAccount(); evidence("wechat-login-success")
        verifySettings()
        openProfile(); verifyAccount(); verifySettings()
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(app.switches["settings.cloudSync"].waitForExistence(timeout: 30))
        print("WECHAT_ACCEPTANCE wechatLoginColdLaunchForeground=passed")
    }

    func test03AppleLoginAndSessionPersistence() {
        openProfile(); verifyAccount(); verifySettings()
        logoutAndOpenLogin()
        let apple = app.buttons["通过 Apple 登录"]
        XCTAssertTrue(apple.waitForExistence(timeout: 15)); apple.tap()
        print("WECHAT_ACCEPTANCE NEEDS_USER_APPLE_ALLOW")
        verifyAccount(); evidence("apple-login-success")
        verifySettings()
        openProfile(); verifyAccount(); verifySettings()
        print("WECHAT_ACCEPTANCE appleLoginAndColdLaunch=passed")
    }

    func test04WeChatCancellationAndRetry() {
        openProfile(); verifyAccount(); verifySettings()
        logoutAndOpenLogin()
        let wechat = app.buttons["login.wechat"]
        XCTAssertTrue(wechat.waitForExistence(timeout: 15)); wechat.tap()
        print("WECHAT_ACCEPTANCE NEEDS_USER_WECHAT_CANCEL")
        let wx = XCUIApplication(bundleIdentifier: "com.tencent.xin")
        XCTAssertTrue(wx.wait(for: .runningForeground, timeout: 300))
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 300))
        verifyCancelledLogin()
        evidence("wechat-cancelled-no-session")
        wechat.tap()
        print("WECHAT_ACCEPTANCE NEEDS_USER_WECHAT_ALLOW_AFTER_CANCEL")
        verifyAccount(); verifySettings()
        openProfile(); verifyAccount(); verifySettings()
        print("WECHAT_ACCEPTANCE wechatCancellationRetry=passed")
    }

    func test05AppCancellationTimeoutAndRetry() {
        openProfile(); verifyAccount(); verifySettings()
        logoutAndOpenLogin()
        let wechat = app.buttons["login.wechat"]
        XCTAssertTrue(wechat.waitForExistence(timeout: 15)); wechat.tap()
        print("WECHAT_ACCEPTANCE NEEDS_USER_LEAVE_WECHAT_PENDING")
        let wx = XCUIApplication(bundleIdentifier: "com.tencent.xin")
        XCTAssertTrue(wx.wait(for: .runningForeground, timeout: 300))
        app.activate()
        let cancel = app.buttons["取消授权"]
        XCTAssertTrue(cancel.waitForExistence(timeout: 15)); cancel.tap()
        verifyCancelledLogin(); evidence("app-cancelled-no-session")
        print("WECHAT_ACCEPTANCE appCancellation=passed")

        wechat.tap()
        XCTAssertTrue(wx.wait(for: .runningForeground, timeout: 45))
        app.activate()
        let expired = app.staticTexts["微信授权已超时，请重新尝试"]
        XCTAssertTrue(expired.waitForExistence(timeout: 150))
        verifyCancelledLogin(); evidence("wechat-timeout-no-session")
        print("WECHAT_ACCEPTANCE timeout=passed")

        wechat.tap()
        print("WECHAT_ACCEPTANCE NEEDS_USER_WECHAT_ALLOW_AFTER_TIMEOUT")
        verifyAccount(); verifySettings()
        openProfile(); verifyAccount(); verifySettings()
        XCUIDevice.shared.press(.home); app.activate()
        XCTAssertTrue(app.switches["settings.cloudSync"].waitForExistence(timeout: 30))
        print("WECHAT_ACCEPTANCE appCancellationTimeoutRetryForeground=passed")
    }

    func test06AuthorizationProcessInterruptionAndRetry() {
        openProfile(); verifyAccount(); verifySettings()
        logoutAndOpenLogin()
        let wechat = app.buttons["login.wechat"]
        XCTAssertTrue(wechat.waitForExistence(timeout: 15)); wechat.tap()
        let wx = XCUIApplication(bundleIdentifier: "com.tencent.xin")
        print("WECHAT_ACCEPTANCE NEEDS_USER_LEAVE_WECHAT_PENDING_FOR_INTERRUPTION")
        XCTAssertTrue(wx.wait(for: .runningForeground, timeout: 300))
        app.terminate()
        print("WECHAT_ACCEPTANCE NEEDS_USER_COMPLETE_OLD_WECHAT_AUTHORIZATION")
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 300))
        app.switchTab(.profile)
        let login = app.buttons["profile.login"]
        XCTAssertTrue(login.waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["profile.accountHeader"].exists)
        evidence("interrupted-authorization-remains-guest")
        login.tap()
        XCTAssertTrue(wechat.waitForExistence(timeout: 15)); wechat.tap()
        print("WECHAT_ACCEPTANCE NEEDS_USER_WECHAT_ALLOW_AFTER_INTERRUPTION")
        verifyAccount(); verifySettings()
        openProfile(); verifyAccount(); verifySettings()
        print("WECHAT_ACCEPTANCE processInterruptionRetry=passed")
    }
}

/// Explicitly opted-in, individually selected checks against a real device/account.
/// No launch fixtures or account deletion. Mutation flows restore settings and only
/// delete the explicitly named verification record after server-side verification.
final class RealServiceDeviceUITests: XCTestCase {
    private let recordMarker = "CuePhys验收-20261125-REAL01"

    func testMonthlyOverviewIncludesRecordedActivity() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication(); app.launch(); app.switchTab(.profile)
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 45))
        for key in ["trainingDays", "duration", "longestStreak"] {
            let value = app.descendants(matching: .any)["profile.monthlyOverview.\(key)"].firstMatch
            XCTAssertTrue(value.waitForExistence(timeout: 20))
            print("MONTHLY_OVERVIEW \(key) label=\(value.label) value=\(value.value ?? "nil")")
            XCTAssertNotNil(value.label.range(of: "[1-9][0-9]*", options: .regularExpression), "Existing recorded activity must be counted")
        }
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "monthly-overview-real-account-private"; screenshot.lifetime = .keepAlways; add(screenshot)
    }

    func testRestoreAppleSessionWithUserAuthorization() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication(); app.launch(); app.switchTab(.profile)
        let account = app.buttons["profile.accountHeader"]
        if !account.waitForExistence(timeout: 10) {
            let login = app.buttons["profile.login"]
            for _ in 0..<6 where !login.isHittable { app.swipeDown() }
            XCTAssertTrue(login.waitForExistence(timeout: 15)); login.tap()
            let apple = app.buttons["通过 Apple 登录"]
            XCTAssertTrue(apple.waitForExistence(timeout: 15)); apple.tap()
            print("REAL_SERVICE appleAuthorizationNeedsUser=true")
            XCTAssertTrue(account.waitForExistence(timeout: 300))
        }
        let syncChoice = app.alerts["开启训练数据云同步？"]
        if syncChoice.exists { syncChoice.buttons["仅保存在本机"].tap() }
        app.terminate(); app.launch(); app.switchTab(.profile)
        XCTAssertTrue(account.waitForExistence(timeout: 45))
        print("REAL_SERVICE restoredAppleSession=true")
    }

    func testAppleReauthenticationWithUserAuthorization() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication(); app.launch(); app.switchTab(.profile)
        let account = app.buttons["profile.accountHeader"]
        XCTAssertTrue(account.waitForExistence(timeout: 45))
        let originalAccountLabel = account.label
        let logout = app.buttons["退出登录"]
        for _ in 0..<6 where !logout.isHittable { app.swipeUp() }
        XCTAssertTrue(logout.isHittable); logout.tap()
        let login = app.buttons["profile.login"]
        for _ in 0..<6 where !login.isHittable { app.swipeDown() }
        XCTAssertTrue(login.waitForExistence(timeout: 30)); login.tap()
        let apple = app.buttons["通过 Apple 登录"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10)); apple.tap()
        // Age confirmation and Apple biometric/password authorization belong to the user.
        let needsAgeConfirmation = app.buttons["已满 14 周岁"].waitForExistence(timeout: 3)
        print("REAL_SERVICE appleStep=" + (needsAgeConfirmation ? "age-confirmation" : "apple-authorization"))
        try app.screenshot().pngRepresentation.write(to: URL.documentsDirectory.appendingPathComponent("apple-authorization.png"))
        print("REAL_SERVICE appleAuthorizationNeedsUser=true")
        XCTAssertTrue(account.waitForExistence(timeout: 300), "Waiting for the user's real Apple authorization")
        XCTAssertEqual(account.label, originalAccountLabel)
        let syncChoice = app.alerts["开启训练数据云同步？"]
        if syncChoice.exists { syncChoice.buttons["仅保存在本机"].tap() }
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "jwt audience invalid")).firstMatch.exists)
        app.terminate(); app.launch(); app.switchTab(.profile)
        XCTAssertTrue(account.waitForExistence(timeout: 45))
        XCTAssertEqual(account.label, originalAccountLabel)
        print("REAL_SERVICE appleReauthenticationAndColdRestore=true")
    }

    func testInspectSystemNotificationSettings() throws {
        try requireRealDeviceConsent()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        let search = settings.searchFields.firstMatch
        if !search.exists { settings.swipeDown() }
        if !search.exists, settings.buttons["搜索"].exists { settings.buttons["搜索"].tap() }
        XCTAssertTrue(search.waitForExistence(timeout: 15)); search.tap()
        if search.buttons["清除文本"].exists { search.buttons["清除文本"].tap() }
        search.typeText("CuePhys")
        let entry = settings.buttons["OpenInstalledAppsSettingsDeepLinks.InstalledAppsSettingsDeepLinks.com.youbilliards.cuephys"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15)); entry.tap()
        let notifications = settings.staticTexts["通知"]
        XCTAssertTrue(notifications.waitForExistence(timeout: 15)); notifications.tap()
        print("REAL_SERVICE systemSettings=" + settings.debugDescription)
        let snapshot = XCTAttachment(screenshot: settings.screenshot())
        snapshot.name = "system-notification-settings-private"; snapshot.lifetime = .keepAlways; add(snapshot)
    }

    func testNotificationDeniedAndReenabled() throws {
        try requireRealDeviceConsent()
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        let app = XCUIApplication()
        settings.activate()
        let allowed = settings.switches["ALLOW_NOTIFICATIONS_ID"]
        XCTAssertTrue(allowed.waitForExistence(timeout: 15), "Open CuePhys notification settings before selecting this test")
        XCTAssertEqual(allowed.value as? String, "1")
        let originalSound = settings.switches["SOUNDS_ID"].value as? String
        let originalMac = settings.switches["ALLOW_REMOTE_NOTIFICATIONS_ID"].value as? String
        let originalDestinations = ["锁屏", "通知中心", "横幅"].map { settings.buttons[$0].isSelected }
        addTeardownBlock {
            settings.activate()
            if !allowed.exists, settings.staticTexts["通知"].exists { settings.staticTexts["通知"].tap() }
            XCTAssertTrue(allowed.waitForExistence(timeout: 15))
            if allowed.value as? String != "1" { allowed.switches.firstMatch.tap() }
            XCTAssertEqual(allowed.value as? String, "1")
            app.activate()
            print("REAL_SERVICE notificationPermissionRestored=allowed")
        }
        allowed.switches.firstMatch.tap()
        XCTAssertEqual(allowed.value as? String, "0")
        openReminder(app)
        let permission = app.staticTexts["trainingReminder.authorization"]
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "label == %@", "系统通知权限未开启"), object: permission)], timeout: 15), .completed)
        setReminderEnabled(true, app: app)
        app.navigationBars.buttons["保存"].tap()
        let error = app.alerts["提醒设置"]
        XCTAssertTrue(error.waitForExistence(timeout: 15))
        XCTAssertTrue(error.staticTexts["请在系统设置中允许 CuePhys 发送通知，然后返回保存。"].exists)
        let denied = XCTAttachment(screenshot: app.screenshot())
        denied.name = "real-notification-denied-private"; denied.lifetime = .keepAlways; add(denied)
        error.buttons["知道了"].tap()
        XCTAssertEqual(app.switches["trainingReminder.enabled"].value as? String, "0")
        app.buttons["前往系统设置"].tap()
        XCTAssertTrue(settings.wait(for: .runningForeground, timeout: 15))
        // Foreground can precede completion of the app-settings deep link; the
        // previous notification pane may still be present in the first snapshot.
        XCTAssertTrue(settings.navigationBars["CuePhys"].waitForExistence(timeout: 15))
        let notificationEntry = settings.buttons["NOTIFICATIONS"]
        XCTAssertTrue(notificationEntry.waitForExistence(timeout: 15)); notificationEntry.tap()
        XCTAssertTrue(allowed.waitForExistence(timeout: 15))
        allowed.switches.firstMatch.tap()
        XCTAssertEqual(allowed.value as? String, "1")
        XCTAssertEqual(settings.switches["SOUNDS_ID"].value as? String, originalSound)
        XCTAssertEqual(settings.switches["ALLOW_REMOTE_NOTIFICATIONS_ID"].value as? String, originalMac)
        XCTAssertEqual(["锁屏", "通知中心", "横幅"].map { settings.buttons[$0].isSelected }, originalDestinations)
        app.activate()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "label == %@", "系统通知权限已开启"), object: permission)], timeout: 15), .completed)
        XCTAssertEqual(app.switches["trainingReminder.enabled"].value as? String, "0")
        print("REAL_SERVICE deniedSaveAndSettingsRecovery=true")
    }

    private func openAccountSettings(_ app: XCUIApplication) {
        app.terminate(); app.launch(); app.switchTab(.profile)
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 45))
        let settings = app.staticTexts["数据管理"]
        for _ in 0..<5 where !settings.isHittable { app.swipeUp() }
        XCTAssertTrue(settings.isHittable); settings.tap()
        let toggle = app.switches["settings.cloudSync"]
        for _ in 0..<8 where !toggle.isHittable { app.swipeUp() }
        XCTAssertTrue(toggle.isHittable)
    }

    private func setCloudSync(_ enabled: Bool, app: XCUIApplication) {
        let toggle = app.switches["settings.cloudSync"]
        let expected = enabled ? "1" : "0"
        if toggle.value as? String != expected {
            let control = toggle.switches.firstMatch
            if control.exists { control.tap() } else { toggle.tap() }
        }
        let migration = app.alerts["合并本机游客记录？"]
        if enabled, migration.waitForExistence(timeout: 5) { migration.buttons["不合并"].tap() }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "value == %@", expected), object: toggle)], timeout: 10), .completed)
    }

    private func syncAccountAndWait(_ app: XCUIApplication) {
        setCloudSync(true, app: app)
        let status = app.staticTexts["settings.syncStatus"]
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "exists == true AND label BEGINSWITH %@", "同步完成"), object: status)], timeout: 180), .completed)
        XCTAssertFalse(app.alerts["同步失败"].exists)
        print("REAL_SERVICE actualCloudSyncCompleted=true")
        print("REAL_SERVICE restoreSummary=" + status.label)
    }

    func testFullAccountRestoreAfterPaginationFix() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication(); openAccountSettings(app)
        XCTAssertEqual(app.switches["settings.cloudSync"].value as? String, "0")
        addTeardownBlock {
            self.openAccountSettings(app); self.setCloudSync(false, app: app)
            print("REAL_SERVICE cloudSyncRestored=off")
        }
        syncAccountAndWait(app)
    }

    func testCreateMarkedManualTraining() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication(); app.launch(); app.switchTab(.profile)
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 45))
        app.switchTab(.training)
        let menu = app.buttons["trainingHome.moreMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15)); menu.tap()
        app.buttons["补记训练"].tap()
        let minutes = app.textFields["manualTraining.minutes"]
        XCTAssertTrue(minutes.waitForExistence(timeout: 10)); minutes.tap(); minutes.typeText("1")
        app.buttons["manualTraining.dismissKeyboard"].tap()
        let content = app.textViews["manualTraining.content"].exists
            ? app.textViews["manualTraining.content"] : app.textFields["manualTraining.content"]
        content.tap(); content.typeText(recordMarker)
        app.buttons["manualTraining.dismissKeyboard"].tap()
        let note = app.textViews["manualTraining.note"].exists
            ? app.textViews["manualTraining.note"] : app.textFields["manualTraining.note"]
        note.tap(); note.typeText("真机同步验收，验证后删除本条记录。")
        app.buttons["manualTraining.dismissKeyboard"].tap()
        app.buttons["manualTraining.save"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        app.terminate(); app.launch(); app.switchTab(.training)
        menu.tap(); app.buttons["训练心得"].tap()
        XCTAssertTrue(app.staticTexts[recordMarker].waitForExistence(timeout: 15), "Saved record must survive a normal relaunch")
        print("REAL_SERVICE markedManualRecordPersisted=true")
    }

    func testUploadMarkedTrainingThroughRealAccount() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication(); openAccountSettings(app)
        XCTAssertEqual(app.switches["settings.cloudSync"].value as? String, "0")
        addTeardownBlock {
            self.openAccountSettings(app)
            self.setCloudSync(false, app: app)
            print("REAL_SERVICE cloudSyncRestored=off")
        }
        syncAccountAndWait(app)
    }

    func testDeleteOnlyMarkedTrainingAndSync() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication(); app.launch(); app.switchTab(.training)
        let menu = app.buttons["trainingHome.moreMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15)); menu.tap(); app.buttons["训练心得"].tap()
        let marked = app.staticTexts[recordMarker]
        XCTAssertTrue(marked.waitForExistence(timeout: 15)); marked.tap()
        XCTAssertTrue(app.buttons["trainingNotes.record"].waitForExistence(timeout: 10))
        app.buttons["trainingNotes.record"].tap()
        XCTAssertTrue(app.staticTexts[recordMarker].waitForExistence(timeout: 10), "Only the explicitly marked test record may be deleted")
        app.buttons["删除记录"].tap(); app.buttons["删除"].tap()
        XCTAssertTrue(app.navigationBars["训练心得"].waitForExistence(timeout: 15))
        XCTAssertFalse(marked.exists)
        openAccountSettings(app)
        addTeardownBlock {
            self.openAccountSettings(app); self.setCloudSync(false, app: app)
            print("REAL_SERVICE cloudSyncRestored=off")
        }
        syncAccountAndWait(app)
        print("REAL_SERVICE markedRecordDeletedLocally=true")
    }

    private func requireRealDeviceConsent() throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("Requires the authorized physical device")
        #else
        let env = ProcessInfo.processInfo.environment
        guard env["CUEPHYS_REAL_SERVICE_VALIDATION"] == "1"
            || env["TEST_RUNNER_CUEPHYS_REAL_SERVICE_VALIDATION"] == "1" else {
            throw XCTSkip("Explicit real-account validation opt-in is required")
        }
        #endif
        continueAfterFailure = false
    }

    private func openReminder(_ app: XCUIApplication) {
        app.terminate()
        app.launch()
        app.switchTab(.profile)
        let goal = app.staticTexts["训练目标"]
        for _ in 0..<5 where !goal.isHittable { app.swipeUp() }
        XCTAssertTrue(goal.isHittable)
        goal.tap()
        let entry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "训练提醒")).firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 10))
        entry.tap()
        XCTAssertTrue(app.switches["trainingReminder.enabled"].waitForExistence(timeout: 10))
    }

    private func setReminderEnabled(_ enabled: Bool, app: XCUIApplication) {
        let row = app.switches["trainingReminder.enabled"]
        let expected = enabled ? "1" : "0"
        if row.value as? String != expected { row.switches.firstMatch.tap() }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "value == %@", expected), object: row)], timeout: 10), .completed)
    }

    private func setReminderTime(hour: Int, minute: Int, app: XCUIApplication) {
        let picker = app.datePickers.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        picker.tap()
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(app.pickerWheels.count, 2)
        app.pickerWheels.element(boundBy: 0).adjust(toPickerWheelValue: String(format: "%02d", hour))
        app.pickerWheels.element(boundBy: 1).adjust(toPickerWheelValue: String(format: "%02d", minute))
        XCTAssertEqual(app.pickerWheels.element(boundBy: 0).value as? String, "\(hour)点")
        XCTAssertEqual(app.pickerWheels.element(boundBy: 1).value as? String, String(format: "%02d分钟", minute))
        app.buttons["PopoverDismissRegion"].coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.65)).tap()
        XCTAssertTrue(app.pickerWheels.firstMatch.waitForNonExistence(timeout: 10))
    }

    private func saveReminder(_ app: XCUIApplication) {
        app.navigationBars.buttons["保存"].tap()
        XCTAssertTrue(app.navigationBars["训练目标"].waitForExistence(timeout: 15))
    }

    func testReminderDeliveryTapAndCancellation() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication()
        openReminder(app)
        XCTAssertEqual(app.switches["trainingReminder.enabled"].value as? String, "0", "Verified device baseline must still be disabled")
        // Restore the observed 19:00/off baseline even if the delivery assertion fails.
        addTeardownBlock {
            self.openReminder(app)
            self.setReminderEnabled(true, app: app)
            self.setReminderTime(hour: 19, minute: 0, app: app)
            self.saveReminder(app)
            self.openReminder(app)
            self.setReminderEnabled(false, app: app)
            self.saveReminder(app)
            self.openReminder(app)
            XCTAssertEqual(app.switches["trainingReminder.enabled"].value as? String, "0")
            app.terminate(); app.launch()
            print("REAL_SERVICE reminderRestored=19:00/off")
        }
        setReminderEnabled(true, app: app)
        let calendar = Calendar.current
        let target = calendar.date(bySetting: .second, value: 0, of: Date().addingTimeInterval(180))!
        setReminderTime(hour: calendar.component(.hour, from: target), minute: calendar.component(.minute, from: target), app: app)
        saveReminder(app)
        XCUIDevice.shared.press(.home)
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let title = springboard.staticTexts["今天练一会儿球吧"].firstMatch
        print("REAL_SERVICE waitingForNotification=" + target.ISO8601Format())
        XCTAssertTrue(title.waitForExistence(timeout: max(30, target.timeIntervalSinceNow + 45)), "Actual scheduled notification must be delivered")
        let notification = XCTAttachment(screenshot: springboard.screenshot())
        notification.name = "real-reminder-delivered-private"; notification.lifetime = .keepAlways; add(notification)
        title.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20))
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 20), "Notification must return to the training home")
        print("REAL_SERVICE notificationDeliveredAndRouted=true")

        openReminder(app)
        let cancelledTarget = calendar.date(bySetting: .second, value: 0, of: Date().addingTimeInterval(180))!
        setReminderTime(hour: calendar.component(.hour, from: cancelledTarget), minute: calendar.component(.minute, from: cancelledTarget), app: app)
        saveReminder(app)
        openReminder(app)
        setReminderEnabled(false, app: app)
        saveReminder(app)
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(title.waitForNonExistence(timeout: 10))
        let cancelled = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true"), object: title)
        cancelled.isInverted = true
        XCTAssertEqual(XCTWaiter.wait(for: [cancelled], timeout: max(30, cancelledTarget.timeIntervalSinceNow + 30)), .completed)
        print("REAL_SERVICE cancelledReminderDidNotDeliver=true")
    }

    func testReminderPermissionAndTimeControls() throws {
        try requireRealDeviceConsent()
        let app = XCUIApplication()
        app.launch()
        defer { app.terminate(); app.launch() }
        app.switchTab(.profile)
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 45))
        let goal = app.staticTexts["训练目标"]
        for _ in 0..<5 where !goal.isHittable { app.swipeUp() }
        XCTAssertTrue(goal.isHittable)
        goal.tap()
        let reminder = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "训练提醒")).firstMatch
        XCTAssertTrue(reminder.waitForExistence(timeout: 10))
        reminder.tap()
        let permission = app.staticTexts["trainingReminder.authorization"]
        XCTAssertTrue(permission.waitForExistence(timeout: 10))
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "label == %@", "系统通知权限已开启"), object: permission)], timeout: 15), .completed)
        let enabled = app.switches["trainingReminder.enabled"]
        XCTAssertTrue(enabled.waitForExistence(timeout: 10))
        print("REAL_SERVICE reminderOriginallyEnabled=\(enabled.value as? String ?? "unknown")")
        if enabled.value as? String == "0" {
            // On the physical phone the identified element spans the whole row;
            // its child is the actual UISwitch, while tapping the row is inert.
            let control = enabled.switches.firstMatch
            XCTAssertTrue(control.exists)
            control.tap()
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "value == %@", "1"), object: enabled)], timeout: 10), .completed)
        let picker = app.datePickers.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 10))
        picker.tap()
        let snapshot = XCTAttachment(screenshot: app.screenshot())
        snapshot.name = "real-reminder-controls-private"
        snapshot.lifetime = .keepAlways
        add(snapshot)
        print("REAL_SERVICE reminderControls=" + app.debugDescription)
    }

    func testExistingAccountSurvivesNormalColdLaunch() throws {
        #if targetEnvironment(simulator)
        throw XCTSkip("Requires the authorized physical device and existing account")
        #else
        let environment = ProcessInfo.processInfo.environment
        guard environment["CUEPHYS_REAL_SERVICE_VALIDATION"] == "1"
            || environment["TEST_RUNNER_CUEPHYS_REAL_SERVICE_VALIDATION"] == "1" else {
            throw XCTSkip("Explicit real-account validation opt-in is required")
        }
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = []
        app.launchEnvironment = [:]
        app.launch()
        app.switchTab(.profile)
        let account = app.buttons["profile.accountHeader"]
        XCTAssertTrue(account.waitForExistence(timeout: 45), "Existing real account should restore")
        XCTAssertFalse(app.buttons["profile.login"].exists)
        let settings = app.staticTexts["数据管理"]
        for _ in 0..<5 where !settings.isHittable { app.swipeUp() }
        XCTAssertTrue(settings.isHittable)
        settings.tap()
        let sync = app.switches["settings.cloudSync"]
        XCTAssertTrue(sync.waitForExistence(timeout: 30), "Online account settings require authenticated state")
        for _ in 0..<8 where !sync.isHittable { app.swipeUp() }
        XCTAssertTrue(sync.isHittable)
        XCTAssertTrue(["0", "1"].contains(sync.value as? String ?? ""))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "real-account-settings-private"
        screenshot.lifetime = .keepAlways
        add(screenshot)
        print("REAL_SERVICE existingAccount=true cloudSync=\(sync.value as? String ?? "unknown")")
        #endif
    }
}

@MainActor
final class PersonalInfoBindingUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    func testAppleOnlyBinding() {
        verifyBindings(wechatLogin: false, both: false, dark: false)
    }

    func testWeChatOnlyBinding() {
        verifyBindings(wechatLogin: true, both: false, dark: false)
    }

    func testBothBindingsFromWeChatLogin() {
        verifyBindings(wechatLogin: true, both: true, dark: false)
    }

    func testBothBindingsDarkAppearance() {
        verifyBindings(wechatLogin: false, both: true, dark: true)
    }

    func testWeChatOnlyBindingHintInEnglishAndTraditionalChinese() {
        for (language, tab, linked, tip) in [
            ("en", "Profile", "Linked", "Link Apple"),
            ("zh-Hant", "我的", "已連結", "建議連結 Apple")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-profile.fixtureWeChat",
                "-app.language.v1", language, "-v54.forceDark",
                "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
            ])
            defer { app.terminate() }
            let profile = app.descendants(matching: .any).matching(identifier: tab).firstMatch
            XCTAssertTrue(profile.waitForExistence(timeout: 40))
            profile.tap()
            let security = app.buttons["profile.accountSecurity"]
            for _ in 0..<8 where !security.isHittable { app.swipeUp() }
            XCTAssertTrue(security.isHittable)
            security.tap()
            let hint = app.staticTexts["settings.bind.appleTip"]
            XCTAssertTrue(hint.waitForExistence(timeout: 10))
            XCTAssertTrue(hint.label.contains(tip))
            capture("security-tip-\(language)", app: app)
            let apple = app.buttons["settings.bind.apple"]
            let wechat = app.buttons["settings.bind.wechat"]
            for _ in 0..<6 where !wechat.isHittable { app.swipeUp() }
            XCTAssertTrue(apple.isHittable && apple.isEnabled)
            XCTAssertTrue(wechat.isHittable && !wechat.isEnabled)
            XCTAssertTrue(wechat.label.contains(linked))
            capture("security-bindings-\(language)", app: app)
        }
    }

    private func verifyBindings(wechatLogin: Bool, both: Bool, dark: Bool) {
        var args = ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore",
                    "-profile.fixtureBasics", dark ? "-v54.forceDark" : "-v54.forceLight"]
        if wechatLogin { args.append("-profile.fixtureWeChat") }
        if both { args.append("-profile.fixtureBothProviders") }
        let app = XCUIApplication.launchClean(extraArgs: args)
        defer { app.terminate() }
        app.switchTab(.profile)
        let info = app.staticTexts["个人信息"]
        XCTAssertTrue(info.waitForExistence(timeout: 10))
        capture(dark ? "menu-top-dark" : "menu-top-light", app: app)
        info.tap()
        XCTAssertTrue(app.buttons["personalInfo.avatarPicker"].waitForExistence(timeout: 10))
        capture("profile-top", app: app)
        let wechat = app.descendants(matching: .any).matching(identifier: "personalInfo.binding.wechat").firstMatch
        for _ in 0..<6 where !wechat.isHittable { app.swipeUp() }
        XCTAssertTrue(wechat.isHittable)
        let expected = [("apple", both || !wechatLogin), ("wechat", both || wechatLogin)]
        for (provider, bound) in expected {
            let row = app.descendants(matching: .any).matching(identifier: "personalInfo.binding." + provider).firstMatch
            XCTAssertEqual(row.value as? String, bound ? "已绑定" : "未绑定")
        }
        XCTAssertFalse(app.staticTexts["手机号"].exists)
        XCTAssertFalse(app.staticTexts["即将支持"].exists)
        XCTAssertFalse(app.staticTexts["当前水平"].exists)
        XCTAssertFalse(app.staticTexts["球种与水平"].exists)
        XCTAssertTrue(app.staticTexts["球龄"].exists)
        capture("profile-bindings", app: app)

        app.navigationBars.buttons.firstMatch.tap()
        let security = app.buttons["profile.accountSecurity"]
        for _ in 0..<6 where !security.isHittable { app.swipeUp() }
        XCTAssertTrue(security.isHittable)
        capture(dark ? "menu-bottom-dark" : "menu-bottom-light", app: app)
        security.tap()
        XCTAssertTrue(app.buttons["settings.bind.apple"].waitForExistence(timeout: 10))
        for (provider, bound) in expected {
            let row = app.buttons["settings.bind." + provider]
            XCTAssertEqual(row.label.contains("已绑定"), bound)
            if bound { XCTAssertFalse(row.isEnabled) }
        }
        XCTAssertEqual(app.staticTexts["settings.bind.appleTip"].exists, wechatLogin && !both)
        XCTAssertEqual(app.buttons["settings.bind.apple"].isEnabled, wechatLogin && !both)
        if !wechatLogin && !both {
            XCTAssertTrue(app.buttons["settings.bind.wechat"].label.contains("未安装微信"))
            XCTAssertFalse(app.buttons["settings.bind.wechat"].isEnabled)
        }
        capture("account-security", app: app)
    }

    private func capture(_ name: String, app: XCUIApplication) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}

final class P8_ProfileSettingsUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication.launchClean()
        app.switchTab(.profile)
        sleep(3)
    }

    func testUnder14ChoiceReturnsToGuestTraining() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-auth.deviceGuestID", UUID().uuidString, "-v50.inMemoryStore"])
        app.switchTab(.profile)
        app.buttons["profile.login"].tap()
        app.buttons["通过 Apple 登录"].tap()
        let child = app.buttons["不满 14 周岁，继续本机训练"]
        XCTAssertTrue(child.waitForExistence(timeout: 5))
        child.tap()
        XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 8))
        app.buttons["profile.login"].tap()
        XCTAssertTrue(app.buttons["login.anonymous"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["通过 Apple 登录"].exists)
        app.buttons["login.anonymous"].tap()
        app.switchTab(.training)
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 8))
    }

    func testStartupWithoutOnboardingGoesStraightToMain() {
        app.terminate()
        app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "NO", "-v50.inMemoryStore", "-AppleLanguages", "(zh-Hans)"]
        app.launch()
        app.switchTab(.profile)
        XCTAssertFalse(app.otherElements["auth.launching"].exists)
        XCTAssertFalse(app.staticTexts["正在恢复账号…"].exists)
        XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 5))
        captureSyncChoice("startup-profile")
    }

    func testCloudSyncChoiceAndSettingsPersist() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-syncChoice.explicitLogin", "-v50.inMemoryStore", "-v49.forceLight"])
        let prompt = app.alerts["开启训练数据云同步？"]
        if !prompt.waitForExistence(timeout: 2) { app.switchTab(.profile) }
        XCTAssertTrue(prompt.waitForExistence(timeout: 5))
        captureSyncChoice("cloud-sync-choice")
        prompt.buttons["仅保存在本机"].tap()
        app.switchTab(.profile)
        app.staticTexts["数据管理"].tap()
        let toggle = app.switches["settings.cloudSync"]
        for _ in 0..<4 where !toggle.isHittable { app.swipeUp() }
        XCTAssertTrue(toggle.isHittable)
        XCTAssertEqual(toggle.value as? String, "0")
        captureSyncChoice("settings-sync-off")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "1")
        captureSyncChoice("settings-sync-on")
        app.terminate()
        app.launchArguments.removeAll { $0 == "-syncChoice.explicitLogin" }
        app.launch()
        app.switchTab(.profile)
        XCTAssertFalse(app.alerts["开启训练数据云同步？"].exists)
        app.staticTexts["数据管理"].tap()
        for _ in 0..<4 where !toggle.isHittable { app.swipeUp() }
        XCTAssertEqual(toggle.value as? String, "1")
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "0")
    }

    func testDeclineLogoutReloginThenEnableRestoresTraining() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-syncRepair.loginSheet", "-v50.inMemoryStore", "-v51.followSystemAppearance"])
        app.switchTab(.profile)
        let login = app.buttons["profile.login"]
        XCTAssertTrue(login.waitForExistence(timeout: 5))
        login.tap()
        app.buttons["通过 Apple 登录"].tap()
        app.buttons["已满 14 周岁"].tap()
        let prompt = app.alerts["开启训练数据云同步？"]
        XCTAssertTrue(prompt.waitForExistence(timeout: 8), "登录 sheet 关闭后必须呈现同步选择")
        captureSyncChoice("repair-login-choice")
        prompt.buttons["仅保存在本机"].tap()
        app.switchTab(.history)
        XCTAssertFalse(app.staticTexts["23 分钟"].exists)
        app.switchTab(.profile)
        let logout = app.buttons["退出登录"]
        for _ in 0..<4 where !logout.isHittable { app.swipeUp() }
        logout.tap()
        if app.alerts.buttons["退出登录"].waitForExistence(timeout: 2) {
            app.alerts.buttons["退出登录"].tap()
        }
        XCTAssertTrue(login.waitForExistence(timeout: 8))
        login.tap()
        app.buttons["通过 Apple 登录"].tap()
        app.buttons["已满 14 周岁"].tap()
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 8))
        XCTAssertFalse(prompt.exists, "拒绝的选择应保留，设置仍可重新开启")
        app.staticTexts["数据管理"].tap()
        let toggle = app.switches["settings.cloudSync"]
        for _ in 0..<5 where !toggle.isHittable { app.swipeUp() }
        XCTAssertEqual(toggle.value as? String, "0")
        toggle.tap()
        let status = app.staticTexts["settings.syncStatus"]
        for _ in 0..<3 where !status.isHittable { app.swipeUp() }
        XCTAssertTrue(status.waitForExistence(timeout: 8))
        XCTAssertTrue(status.label.contains("恢复 1 条训练记录"), status.label)
        captureSyncChoice("repair-settings-restored")
        let sync = app.buttons["settings.syncNow"]
        XCTAssertTrue(sync.isHittable)
        sync.tap()
        XCTAssertTrue(status.label.contains("恢复 0 条训练记录"), "重复恢复不能产生重复记录")
        app.navigationBars.buttons.firstMatch.tap()
        app.switchTab(.history)
        XCTAssertTrue(app.staticTexts["23 分钟"].waitForExistence(timeout: 8))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts["23 分钟"].isHittable)
        captureSyncChoice("repair-history-restored")
    }

    func testRestoreFailureAndGuestMergeAreVisible() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-syncRepair.loginSheet", "-syncRepair.guestData", "-syncRepair.restoreFailure", "-v50.inMemoryStore", "-v51.followSystemAppearance"])
        app.switchTab(.profile)
        app.buttons["profile.login"].tap()
        app.buttons["通过 Apple 登录"].tap()
        app.buttons["已满 14 周岁"].tap()
        let choice = app.alerts["开启训练数据云同步？"]
        XCTAssertTrue(choice.waitForExistence(timeout: 8))
        choice.buttons["开启云同步"].tap()
        let merge = app.alerts["合并本机游客记录？"]
        XCTAssertTrue(merge.waitForExistence(timeout: 8), "开启云同步后游客合并提示不可丢失")
        captureSyncChoice("repair-guest-merge")
        merge.buttons["合并并同步"].tap()
        let failure = app.alerts["同步失败"]
        XCTAssertTrue(failure.waitForExistence(timeout: 8))
        captureSyncChoice("repair-sync-failure")
        failure.buttons["确定"].tap()
        app.staticTexts["数据管理"].tap()
        let sync = app.buttons["settings.syncNow"]
        for _ in 0..<5 where !sync.isHittable { app.swipeUp() }
        let status = app.staticTexts["settings.syncStatus"]
        XCTAssertTrue(status.label.contains("同步未完成"))
        captureSyncChoice("repair-failure-settings")
        sync.tap()
        XCTAssertTrue(failure.waitForExistence(timeout: 8), "设置内重试失败也必须可见")
        failure.buttons["确定"].tap()
    }

    private func captureSyncChoice(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    // MARK: - PersonalInfoView

    func testPersonalInfoOpens() {
        let personalInfo = app.staticTexts["个人信息"]
        XCTAssertTrue(personalInfo.waitForExistence(timeout: 5), "个人信息入口必须存在")
        personalInfo.tap()
        sleep(2)
        XCTAssertTrue(app.navigationBars["个人信息"].waitForExistence(timeout: 5), "PersonalInfoView should open")
        XCTAssertTrue(
            app.buttons["personalInfo.avatarPicker"].waitForExistence(timeout: 3),
            "个人信息页必须提供可操作的头像选择入口"
        )
    }

    func testPersonalInfoSportPills() {
        let personalInfo = app.staticTexts["个人信息"]
        XCTAssertTrue(personalInfo.waitForExistence(timeout: 5), "个人信息入口必须存在")
        personalInfo.tap()
        sleep(2)
        var found = false
        for sport in ["中八", "追分", "两者"] {
            if app.staticTexts[sport].waitForExistence(timeout: 3) ||
               app.buttons[sport].waitForExistence(timeout: 2) {
                found = true
            }
        }
        XCTAssertTrue(found, "At least one sport pill should exist")
    }

    func testPersonalInfoOmitsSelfRatedLevel() {
        let personalInfo = app.staticTexts["个人信息"]
        XCTAssertTrue(personalInfo.waitForExistence(timeout: 5), "个人信息入口必须存在")
        personalInfo.tap()
        XCTAssertTrue(app.navigationBars["个人信息"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["当前水平"].exists)
        XCTAssertFalse(app.staticTexts["球种与水平"].exists)
        for level in ["入门", "初级", "中级", "高级"] {
            XCTAssertFalse(app.buttons[level].exists)
        }
        XCTAssertTrue(app.staticTexts["主打球种"].exists)
        XCTAssertTrue(app.staticTexts["球龄"].exists)
    }

    func testPersonalInfoBallAge() {
        let personalInfo = app.staticTexts["个人信息"]
        XCTAssertTrue(personalInfo.waitForExistence(timeout: 5), "个人信息入口必须存在")
        personalInfo.tap()
        sleep(2)
        app.scrollDown(times: 2)
        sleep(1)
        XCTAssertTrue(app.staticTexts["不到 1 年"].waitForExistence(timeout: 3) ||
                      app.staticTexts["1-3 年"].waitForExistence(timeout: 3) ||
                      app.staticTexts.matching(NSPredicate(format: "label CONTAINS '年'")).count > 0,
                      "Ball age options should be visible")
    }

    // MARK: - TrainingGoalView

    func testTrainingGoalOpens() {
        let goal = app.staticTexts["训练目标"]
        XCTAssertTrue(goal.waitForExistence(timeout: 5), "训练目标入口必须存在")
        goal.tap()
        sleep(2)
        XCTAssertTrue(app.navigationBars["训练目标"].waitForExistence(timeout: 5), "TrainingGoalView should open")
    }

    func testTrainingGoalWeeklyDays() {
        let goal = app.staticTexts["训练目标"]
        XCTAssertTrue(goal.waitForExistence(timeout: 5), "训练目标入口必须存在")
        goal.tap()
        sleep(2)
        app.scrollDown(times: 1)
        sleep(1)
        let dayOptions = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '天'"))
        XCTAssertTrue(dayOptions.count > 0, "Weekly day options should be visible")
    }

    func testTrainingGoalHasNoDurationTarget() {
        let goal = app.staticTexts["训练目标"]
        XCTAssertTrue(goal.waitForExistence(timeout: 5), "训练目标入口必须存在")
        goal.tap()
        sleep(2)
        app.scrollDown(times: 2)
        sleep(1)
        XCTAssertFalse(app.staticTexts["每次训练时长目标"].exists)
        XCTAssertFalse(app.staticTexts["30 分钟"].exists)
        XCTAssertFalse(app.staticTexts["不限"].exists)
    }

    func testTrainingGoalReminder() {
        let goal = app.staticTexts["训练目标"]
        XCTAssertTrue(goal.waitForExistence(timeout: 5), "训练目标入口必须存在")
        goal.tap()
        sleep(2)
        app.scrollDown(times: 3)
        sleep(1)
        let reminderEntry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "训练提醒")).firstMatch
        XCTAssertTrue(reminderEntry.waitForExistence(timeout: 5))
        reminderEntry.tap()
        let reminderToggle = app.switches["trainingReminder.enabled"]
        XCTAssertTrue(reminderToggle.waitForExistence(timeout: 3), "训练提醒开关必须存在")
        let authorization = app.staticTexts["trainingReminder.authorization"]
        XCTAssertTrue(authorization.waitForExistence(timeout: 3), "必须显示系统通知权限状态")
        XCTAssertTrue(
            ["保存并开启提醒时，将请求系统通知权限。", "系统通知权限已开启", "系统通知权限未开启"]
                .contains(authorization.label),
            "通知权限状态不能是空白或伪成功：\(authorization.label)"
        )
    }

    func testTrainingReminderRealSystemPromptAllowed() throws {
        try exerciseTrainingReminderPermission(allow: true)
    }

    func testTrainingReminderRealSystemPromptDenied() throws {
        try exerciseTrainingReminderPermission(allow: false)
    }

    // MARK: - SettingsView

    func testWeChatLoginWithoutInstalledWeChatRecoversToGuest() {
        app.terminate()
        // A stale visible button must still be safe if WeChat disappears before authorization.
        app = XCUIApplication.launchClean(extraArgs: ["-auth.deviceGuestID", UUID().uuidString,
                                                      "-v50.inMemoryStore", "-login.fixtureWeChatInstalled"])
        app.switchTab(.profile)
        let login = app.buttons["profile.login"]
        XCTAssertTrue(login.waitForExistence(timeout: 10))
        login.tap()
        let wechat = app.buttons["login.wechat"]
        XCTAssertTrue(wechat.waitForExistence(timeout: 10))
        XCTAssertTrue(wechat.isEnabled)
        let entry = XCTAttachment(screenshot: app.screenshot())
        entry.name = "wechat-login-entry"; entry.lifetime = .keepAlways; add(entry)
        wechat.tap()
        let age = app.buttons["已满 14 周岁"]
        XCTAssertTrue(age.waitForExistence(timeout: 5))
        age.tap()
        XCTAssertTrue(app.staticTexts["请先安装微信，再回来授权"].waitForExistence(timeout: 10))
        XCTAssertTrue(wechat.isEnabled)
        XCTAssertTrue(app.buttons["通过 Apple 登录"].isEnabled)
        let unavailable = XCTAttachment(screenshot: app.screenshot())
        unavailable.name = "wechat-not-installed-recovery"; unavailable.lifetime = .keepAlways; add(unavailable)
        app.buttons["login.anonymous"].tap()
        XCTAssertTrue(login.waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["profile.accountHeader"].exists)
    }

    func testAccountSecurityShowsBindingAvailability() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore",
                                                      "-login.fixtureWeChatInstalled"])
        app.switchTab(.profile)
        let settings = app.staticTexts["账号安全"]
        for _ in 0..<6 where !settings.isHittable { app.swipeUp() }
        settings.tap()
        let apple = app.buttons["settings.bind.apple"]
        for _ in 0..<10 where !apple.isHittable { app.swipeUp() }
        XCTAssertTrue(apple.exists)
        XCTAssertTrue(apple.label.contains("已绑定"))
        XCTAssertFalse(apple.isEnabled)
        let wechat = app.buttons["settings.bind.wechat"]
        XCTAssertTrue(wechat.exists)
        XCTAssertTrue(wechat.isEnabled)
        XCTAssertFalse(app.staticTexts["settings.bind.appleTip"].exists)
        XCTAssertFalse(wechat.label.contains("暂未开放"))
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = "wechat-account-binding-entry"; screenshot.lifetime = .keepAlways; add(screenshot)
    }

    func testReorganizedSettingsNavigationAndPersistence() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore"])
        app.switchTab(.profile)
        let general = app.staticTexts["通用设置"]
        for _ in 0..<6 where !general.isHittable { app.swipeUp() }
        XCTAssertTrue(general.isHittable)
        XCTAssertFalse(app.buttons["profile.onboarding"].exists)
        XCTAssertTrue(app.buttons["profile.dataManagement"].exists)
        XCTAssertTrue(app.buttons["profile.accountSecurity"].exists)
        let accountEntry = app.buttons["profile.accountSecurity"]
        for _ in 0..<5 where !accountEntry.isHittable { app.swipeUp() }
        XCTAssertTrue(accountEntry.isHittable)
        captureSyncChoice("reorganized-profile-menu")
        general.tap()
        XCTAssertTrue(app.navigationBars["通用设置"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["跟随系统"].isHittable)
        XCTAssertTrue(app.buttons["30 帧"].isHittable)
        XCTAssertFalse(app.switches["settings.cloudSync"].exists)
        XCTAssertFalse(app.buttons["settings.bind.apple"].exists)
        app.buttons["浅色"].tap()
        app.buttons["30 帧"].tap()
        XCTAssertTrue(app.buttons["30 帧"].isSelected)
        captureSyncChoice("reorganized-display-light")
        app.buttons["深色"].tap()
        captureSyncChoice("reorganized-display-dark")
        app.buttons["浅色"].tap()
        for _ in 0..<2 { scrollGeneralSettings(); captureSyncChoice("reorganized-general-middle") }
        let rehearsal = app.switches["settings.cueRehearsal"]
        for _ in 0..<6 where !rehearsal.isHittable { scrollGeneralSettings() }
        XCTAssertTrue(rehearsal.isHittable)
        XCTAssertTrue(app.switches["settings.tableSights"].exists)
        captureSyncChoice("reorganized-general-bottom")
        app.navigationBars.buttons.firstMatch.tap()
        let data = app.buttons["profile.dataManagement"]
        for _ in 0..<6 where !data.isHittable { app.swipeUp() }
        data.tap()
        XCTAssertTrue(app.navigationBars["数据管理"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.switches["settings.cloudSync"].exists)
        XCTAssertFalse(app.buttons["统一应用设置"].exists)
        let cache = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "清除缓存")).firstMatch
        for _ in 0..<5 where !cache.isHittable { app.swipeUp() }
        XCTAssertTrue(cache.isHittable)
        captureSyncChoice("reorganized-data")
        cache.tap()
        XCTAssertTrue(app.buttons["确认清除"].waitForExistence(timeout: 5))
        dismissSettingsConfirmation()
        app.navigationBars.buttons.firstMatch.tap()
        let security = app.buttons["profile.accountSecurity"]
        for _ in 0..<5 where !security.isHittable { app.swipeUp() }
        security.tap()
        XCTAssertTrue(app.navigationBars["账号安全"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["settings.bind.apple"].exists)
        XCTAssertFalse(app.switches["settings.cloudSync"].exists)
        captureSyncChoice("reorganized-account")
        app.buttons["注销账号"].tap()
        XCTAssertTrue(app.buttons["确认注销"].waitForExistence(timeout: 5))
        dismissSettingsConfirmation()
        XCTAssertTrue(app.buttons["settings.bind.apple"].exists)
        app.terminate(); app.launch()
        app.switchTab(.profile)
        for _ in 0..<6 where !general.isHittable { app.swipeUp() }
        general.tap()
        XCTAssertTrue(app.buttons["30 帧"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["30 帧"].isSelected)
        app.buttons["60 帧"].tap()
        app.buttons["跟随系统"].tap()
    }

    private func scrollGeneralSettings() {
        let content = app.scrollViews["settings.content"]
        // Keep the gesture outside the transparency slider and other controls.
        content.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.85))
            .press(forDuration: 0.05, thenDragTo: content.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.25)))
    }

    private func dismissSettingsConfirmation() {
        // iOS may present a compact popover without a visible cancel action.
        let cancel = app.buttons["取消"]
        if cancel.exists {
            cancel.tap()
        } else {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.9)).tap()
        }
        XCTAssertTrue(app.buttons["确认清除"].waitForNonExistence(timeout: 3))
        XCTAssertTrue(app.buttons["确认注销"].waitForNonExistence(timeout: 3))
    }

    func testSettingsOpens() {
        app.scrollDown(times: 2)
        sleep(1)
        let settings = app.staticTexts["通用设置"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5), "设置入口必须存在")
        settings.tap()
        sleep(2)
        XCTAssertTrue(app.navigationBars["通用设置"].waitForExistence(timeout: 5), "SettingsView should open")
    }

    func testSettingsAppearancePills() {
        app.scrollDown(times: 2)
        sleep(1)
        let settings = app.staticTexts["通用设置"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5), "设置入口必须存在")
        settings.tap()
        sleep(2)
        var found = false
        for mode in ["跟随系统", "浅色", "深色"] {
            if app.staticTexts[mode].waitForExistence(timeout: 3) ||
               app.buttons[mode].waitForExistence(timeout: 2) {
                found = true
            }
        }
        XCTAssertTrue(found, "At least one appearance mode should exist")

        let dark = app.buttons["深色"]
        XCTAssertTrue(dark.waitForExistence(timeout: 3), "深色选项必须存在")
        dark.tap()
        let content = app.scrollViews["settings.content"]
        XCTAssertTrue(content.waitForExistence(timeout: 3), "设置内容必须存在")
        XCTAssertEqual(content.value as? String, "dark", "选择深色后环境色彩方案必须立即更新")
    }

    func testSettingsAppearancePersistsAcrossColdRelaunch() {
        app.scrollDown(times: 2)
        let settings = app.staticTexts["通用设置"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5), "设置入口必须存在")
        settings.tap()

        let content = app.scrollViews["settings.content"]
        XCTAssertTrue(content.waitForExistence(timeout: 3), "设置内容必须存在")
        let targetLabel = (content.value as? String) == "dark" ? "浅色" : "深色"
        let expectedValue = targetLabel == "深色" ? "dark" : "light"
        let target = app.buttons[targetLabel]
        XCTAssertTrue(target.waitForExistence(timeout: 3), "目标外观选项必须存在")
        target.tap()
        XCTAssertEqual(content.value as? String, expectedValue, "外观必须立即切换")

        app.terminate()
        app.launch()
        app.switchTab(.profile)
        app.scrollDown(times: 2)
        let reopenedSettings = app.staticTexts["通用设置"]
        XCTAssertTrue(reopenedSettings.waitForExistence(timeout: 5), "冷启动后设置入口必须存在")
        reopenedSettings.tap()
        let reopenedContent = app.scrollViews["settings.content"]
        XCTAssertTrue(reopenedContent.waitForExistence(timeout: 3), "冷启动后设置内容必须存在")
        XCTAssertEqual(
            reopenedContent.value as? String,
            expectedValue,
            "冷启动后必须恢复用户选择的外观"
        )
    }

    func testAuthenticatedProfileUsesServerIdentityAcrossColdRelaunch() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture"])
        app.switchTab(.profile)

        let header = app.descendants(matching: .any)["profile.accountHeader"]
        XCTAssertTrue(header.waitForExistence(timeout: 5), "恢复登录后必须展示账号头卡")
        XCTAssertTrue(header.label.contains("服务端球友"), "头卡必须使用服务端恢复的昵称")
        XCTAssertFalse(app.buttons["profile.login"].exists, "恢复账号后不能仍显示游客登录头卡")

        app.terminate()
        app.launch()
        app.switchTab(.profile)
        let relaunchedHeader = app.descendants(matching: .any)["profile.accountHeader"]
        XCTAssertTrue(relaunchedHeader.waitForExistence(timeout: 5), "冷启动恢复后必须再次展示账号头卡")
        XCTAssertTrue(relaunchedHeader.label.contains("服务端球友"), "冷启动后昵称仍须来自恢复的服务端资料")
    }

    func testSettingsClearCache() {
        app.scrollDown(times: 2)
        sleep(1)
        let settings = app.staticTexts["数据管理"]
        XCTAssertTrue(settings.waitForExistence(timeout: 5), "设置入口必须存在")
        settings.tap()
        sleep(2)
        XCTAssertTrue(app.staticTexts["清除缓存"].waitForExistence(timeout: 3), "Clear cache row should exist")
    }

    // MARK: - AboutView

    func testAboutOpens() {
        app.scrollDown(times: 2)
        sleep(1)
        let about = app.staticTexts["关于与反馈"]
        XCTAssertTrue(about.waitForExistence(timeout: 5), "关于与反馈入口必须存在")
        about.tap()
        sleep(2)
        XCTAssertTrue(app.navigationBars["关于与反馈"].waitForExistence(timeout: 5), "AboutView should open")
    }

    func testAboutContent() {
        app.scrollDown(times: 2)
        sleep(1)
        let about = app.staticTexts["关于与反馈"]
        XCTAssertTrue(about.waitForExistence(timeout: 5), "关于与反馈入口必须存在")
        about.tap()
        sleep(2)
        XCTAssertTrue(app.staticTexts["CuePhys"].waitForExistence(timeout: 3), "App name should be visible")
        XCTAssertTrue(app.staticTexts["意见反馈"].waitForExistence(timeout: 3), "Feedback row should exist")
        XCTAssertTrue(app.staticTexts["给个好评"].waitForExistence(timeout: 3), "Rate app row should exist")
        captureSyncChoice("about-contact-current")
    }

    func testAboutLegalLinks() {
        app.scrollDown(times: 2)
        sleep(1)
        let about = app.staticTexts["关于与反馈"]
        XCTAssertTrue(about.waitForExistence(timeout: 5), "关于与反馈入口必须存在")
        about.tap()
        sleep(2)
        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label CONTAINS '尚未发布'")).firstMatch
                .waitForExistence(timeout: 3),
            "未发布法律页时必须明确提示，不能展示伪链接"
        )
        XCTAssertFalse(app.links["about.terms"].exists)
        XCTAssertFalse(app.links["about.privacy"].exists)
        captureSyncChoice("about-legal-unpublished")
    }

    // MARK: - OnboardingView (fresh install)

    func testOnboardingFlowOnFreshInstall() {
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10), "App should launch without crash")
    }

    private func exerciseTrainingReminderPermission(allow: Bool) throws {
        let goal = app.staticTexts["训练目标"]
        XCTAssertTrue(goal.waitForExistence(timeout: 5), "训练目标入口必须存在")
        goal.tap()
        app.scrollDown(times: 3)

        let reminderEntry = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "训练提醒")).firstMatch
        XCTAssertTrue(reminderEntry.waitForExistence(timeout: 5))
        reminderEntry.tap()
        let reminderToggle = app.switches["trainingReminder.enabled"]
        XCTAssertTrue(reminderToggle.waitForExistence(timeout: 5), "训练提醒开关必须存在")
        XCTAssertTrue(
            app.staticTexts["保存并开启提醒时，将请求系统通知权限。"].waitForExistence(timeout: 3),
            "全新模拟器必须从通知权限未决定态开始"
        )

        // On iPad the switch accessibility frame spans the full row.
        let trailingEdge = reminderToggle.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
        trailingEdge.withOffset(CGVector(dx: -25, dy: 0)).tap()
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 3), "开启开关后应出现提醒时间")
        app.navigationBars.buttons["保存"].tap()
        let systemAlert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        XCTAssertTrue(systemAlert.waitForExistence(timeout: 8), "必须看到真实通知权限弹框")
        let labels = allow ? ["允许", "好", "OK", "Allow"] : ["不允许", "Don’t Allow", "Don't Allow"]
        let action = systemAlert.buttons.matching(NSPredicate(format: "label IN %@", labels)).firstMatch
        XCTAssertTrue(action.exists, systemAlert.debugDescription)
        action.tap()

        if allow {
            XCTAssertTrue(reminderEntry.waitForExistence(timeout: 8), "保存后返回训练目标")
            reminderEntry.tap()
            XCTAssertTrue(app.staticTexts["系统通知权限已开启"].waitForExistence(timeout: 5))
            XCTAssertEqual(reminderToggle.value as? String, "1", "允许后提醒开关必须保持开启")
        } else {
            let failure = app.alerts["提醒设置"]
            XCTAssertTrue(failure.waitForExistence(timeout: 5), "拒绝后必须解释无法开启提醒")
            XCTAssertTrue(failure.buttons["知道了"].waitForExistence(timeout: 3))
            failure.buttons["知道了"].tap()
            XCTAssertEqual(reminderToggle.value as? String, "0", "拒绝后提醒开关必须回退关闭")
        }
    }
}

extension P8_ProfileSettingsUITests {
    func testInitialProfileAutomaticImportAndFourSports() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-syncRepair.loginSheet", "-profileImport.fixture", "-v50.inMemoryStore"])
        app.switchTab(.profile)
        app.buttons["profile.login"].tap()
        app.buttons["通过 Apple 登录"].tap()
        app.buttons["已满 14 周岁"].tap()
        let sync = app.alerts["开启训练数据云同步？"]
        XCTAssertTrue(sync.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["profileImport.confirm"].exists)
        sync.buttons["仅保存在本机"].tap()
        app.staticTexts["个人信息"].tap()
        XCTAssertTrue(app.navigationBars["个人信息"].waitForExistence(timeout: 5))
        captureSyncChoice("profile-import-personal-header")
        for _ in 0..<4 where !app.buttons["其他"].isHittable { app.swipeUp() }
        for label in ["中八", "追分", "两者", "其他"] {
            XCTAssertTrue(app.buttons[label].isHittable, "Sport must be visible and tappable: \(label)")
        }
        XCTAssertFalse(app.buttons["9 球"].exists)
        XCTAssertTrue(app.buttons["追分"].value as? String == "已选中" || app.buttons["追分"].isSelected)
        captureSyncChoice("profile-import-personal-info")
    }

    func testInitialProfileImportFailureDoesNotBlockLogin() {
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-syncRepair.loginSheet", "-profileImport.fixture", "-profileImport.failure", "-v50.inMemoryStore"])
        app.switchTab(.profile)
        app.buttons["profile.login"].tap()
        app.buttons["通过 Apple 登录"].tap()
        app.buttons["已满 14 周岁"].tap()
        let sync = app.alerts["开启训练数据云同步？"]
        XCTAssertTrue(sync.waitForExistence(timeout: 8))
        sync.buttons["仅保存在本机"].tap()
        XCTAssertFalse(app.buttons["profileImport.confirm"].exists)
        XCTAssertFalse(app.buttons["profileImport.decline"].exists)
        app.staticTexts["个人信息"].tap()
        XCTAssertTrue(app.navigationBars["个人信息"].waitForExistence(timeout: 5))
        captureSyncChoice("profile-import-offline-no-prompt")
    }
}

/// Real navigation and consent presentation; OAuth exchange is explicitly replaced by the offline fixture.
@MainActor
final class LoginFlowUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func launch(firstRun: Bool = false, guestData: Bool = false, largeText: Bool = false) -> XCUIApplication {
        var args = ["-syncRepair.loginSheet", "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString]
        if firstRun { args.append("-firstRun.fixture=\(UUID().uuidString)") }
        if guestData { args.append("-syncRepair.guestData") }
        if largeText { args += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        let app = XCUIApplication.launchClean(extraArgs: args)
        dismissSystemReminder()
        if firstRun {
            XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 40))
            app.buttons["onboarding.skip"].tap()
            XCTAssertTrue(app.buttons["firstRun.skip"].waitForExistence(timeout: 8))
        } else {
            XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        }
        return app
    }

    private func dismissSystemReminder() {
        let later = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["以后"]
        if later.waitForExistence(timeout: 2) { later.tap() }
    }

    private func skipProfile(_ app: XCUIApplication) {
        for _ in 0..<4 { app.buttons["firstRun.skip"].tap() }
        XCTAssertTrue(app.buttons["login.apple"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["login.wechat"].exists)
    }

    private func signIn(_ app: XCUIApplication) {
        let apple = app.buttons["login.apple"]
        for _ in 0..<5 where !apple.isHittable { app.swipeUp() }
        apple.tap()
        let age = app.buttons["已满 14 周岁"]
        if age.waitForExistence(timeout: 2) { age.tap() }
        XCTAssertTrue(app.alerts["开启训练数据云同步？"].waitForExistence(timeout: 10))
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "login-flow-" + name; attachment.lifetime = .keepAlways; add(attachment)
    }

    func testFirstRunLoginChoiceResumesAndSkipIsRemembered() {
        let app = launch(firstRun: true)
        defer { app.terminate() }
        skipProfile(app)
        capture(app, "first-entry")
        app.terminate(); app.launch(); dismissSystemReminder()
        XCTAssertTrue(app.buttons["login.apple"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["onboarding.skip"].exists)
        app.buttons["login.anonymous"].tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        app.terminate(); app.launch(); dismissSystemReminder()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["login.apple"].exists)
    }

    func testFirstRunLoginOffersSyncThenIndependentGuestMerge() {
        let app = launch(firstRun: true, guestData: true)
        defer { app.terminate() }
        skipProfile(app); signIn(app)
        capture(app, "first-login-sync-choice")
        app.alerts["开启训练数据云同步？"].buttons["开启云同步"].tap()
        let merge = app.alerts["合并本机游客记录？"]
        XCTAssertTrue(merge.waitForExistence(timeout: 10))
        capture(app, "first-login-merge-choice")
        merge.buttons["不合并"].tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 10))
        app.switchTab(.profile)
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["profile.login"].exists)
    }

    func testMembershipLoginReturnsAfterConsentWithoutAutomaticPurchase() {
        let app = launch()
        defer { app.terminate() }
        app.switchTab(.profile)
        let pro = app.buttons["profile.proPromotion"]
        for _ in 0..<4 where !pro.isHittable { app.swipeUp() }
        XCTAssertTrue(pro.isHittable); pro.tap()
        XCTAssertTrue(app.buttons["subscription.restore"].waitForExistence(timeout: 8))
        app.buttons["subscription.restore"].tap()
        XCTAssertTrue(app.buttons["login.apple"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["login.wechat"].exists)
        signIn(app)
        app.alerts["开启训练数据云同步？"].buttons["仅保存在本机"].tap()
        XCTAssertTrue(app.buttons["subscription.restore"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["login.apple"].exists)
        XCTAssertFalse(app.alerts["恢复购买"].exists)
        capture(app, "membership-return")
        app.buttons["subscription.close"].tap()
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 8))
    }

    func testProfileLoginReceivesGlobalSyncChoice() {
        let app = launch()
        defer { app.terminate() }
        app.switchTab(.profile); app.buttons["profile.login"].tap()
        XCTAssertTrue(app.buttons["login.apple"].waitForExistence(timeout: 8))
        signIn(app)
        app.alerts["开启训练数据云同步？"].buttons["仅保存在本机"].tap()
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 8))
        capture(app, "profile-login-completed")
    }

    func testUnder14SkipsLoginAndKeepsLocalTraining() {
        let app = launch(firstRun: true)
        defer { app.terminate() }
        for _ in 0..<3 { app.buttons["firstRun.skip"].tap() }
        app.buttons["firstRun.ageBand.under14"].tap()
        app.buttons["firstRun.start"].tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["login.apple"].exists)
    }

    func testFirstLoginLargeTextCanSkip() {
        let app = launch(firstRun: true, largeText: true)
        defer { app.terminate() }
        skipProfile(app)
        let skip = app.buttons["login.anonymous"]
        for _ in 0..<6 where !skip.isHittable { app.swipeUp() }
        XCTAssertTrue(skip.isHittable)
        capture(app, "first-entry-large-text")
        skip.tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
    }
}
