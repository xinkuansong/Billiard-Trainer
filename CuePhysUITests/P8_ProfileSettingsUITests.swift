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

    #if targetEnvironment(simulator)
    func testMissingWeChatNoticeAndGuestExitInEachLanguage() {
        for (language, age, notice) in [
            ("zh-Hans", "已满 14 周岁", "请先安装微信，再回来授权"),
            ("zh-Hant", "已滿 14 歲", "請先安裝微信，再回來授權。"),
            ("en", "I’m 14 or older", "Install WeChat, then return here to authorize access.")
        ] {
            // The fixture shows a stale button only. There is no WeChat app on the isolated simulator.
            let app = openLogin(wechatInstalled: true, language: language)
            defer { app.terminate() }
            let button = app.buttons["login.wechat"]
            XCTAssertTrue(button.waitForExistence(timeout: 8))
            button.tap()
            let confirm = app.buttons[age]
            XCTAssertTrue(confirm.waitForExistence(timeout: 8))
            confirm.tap()
            let message = app.staticTexts[notice].firstMatch
            XCTAssertTrue(message.waitForExistence(timeout: 10))
            for _ in 0..<3 where !app.windows.firstMatch.frame.contains(message.frame) { app.swipeDown() }
            capture("unavailable-" + language, app: app)
            XCTAssertTrue(message.isHittable)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(message.frame))
            XCTAssertTrue(button.isEnabled)
            XCTAssertTrue(app.buttons["login.apple"].isEnabled)
            let guest = app.buttons["login.anonymous"]
            for _ in 0..<3 where !guest.isHittable { app.swipeUp() }
            XCTAssertTrue(guest.isHittable)
            guest.tap()
            XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 10))
            XCTAssertFalse(app.buttons["profile.accountHeader"].exists)
        }
    }
    #endif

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
                verifyLegalFooter(app, language: language)
                let exit = app.buttons["login.anonymous"]
                for _ in 0..<4 where !exit.isHittable { app.swipeDown() }
                exit.tap()
                XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 5))
            }
        }
    }

    private func verifyLegalFooter(_ app: XCUIApplication, language: String = "zh-Hans") {
        let notice = app.staticTexts["login.legalNotice"]
        for _ in 0..<4 where !notice.isHittable { app.swipeUp() }
        XCTAssertTrue(notice.isHittable)
        let terms = app.descendants(matching: .any).matching(identifier: "login.terms").firstMatch
        let privacy = app.descendants(matching: .any).matching(identifier: "login.privacy").firstMatch
        XCTAssertTrue(terms.isHittable)
        XCTAssertTrue(privacy.isHittable)
        switch language {
        case "en":
            XCTAssertEqual(terms.label, "User Agreement")
            XCTAssertEqual(privacy.label, "Privacy Policy")
        case "zh-Hant":
            XCTAssertEqual(terms.label, "《使用者條款》")
            XCTAssertEqual(privacy.label, "《隱私權政策》")
        default:
            XCTAssertEqual(terms.label, "《用户协议》")
            XCTAssertEqual(privacy.label, "《隐私政策》")
        }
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

    private func checkGuestExit(restricted: Bool, dark: Bool, large: Bool, wechatInstalled: Bool = true) {
        let previous = XCUIDevice.shared.appearance
        defer { XCUIDevice.shared.appearance = previous }
        XCUIDevice.shared.appearance = dark ? .dark : .light
        let id = UUID().uuidString
        let name = (restricted ? "restricted" : "ordinary") + (large ? "-large" : "")
            + (wechatInstalled ? "" : "-apple-only")
        var args = ["-syncRepair.loginSheet", "-syncRepair.guestData", "-v50.inMemoryStore",
                    "-auth.deviceGuestID", id, "-app.language.v1", "zh-Hans", "-v51.followSystemAppearance",
                    dark ? "-v54.forceDark" : "-v54.forceLight"]
        if wechatInstalled { args.append("-login.fixtureWeChatInstalled") }
        let knownUnderageBirthday = large && restricted
        if large {
            args += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
            if knownUnderageBirthday { args += ["-ownerProfile.guest:\(id).birthDate", "2020-01-01"] }
        }
        let app = XCUIApplication.launchClean(extraArgs: args)
        defer { app.terminate() }
        let header = app.buttons["profile.login"]
        func openProfile() {
            if !header.exists {
                XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
                app.switchTab(.profile)
            }
            XCTAssertTrue(header.waitForExistence(timeout: 10))
        }
        openProfile()
        if restricted && !large {
            header.tap()
            app.buttons["login.apple"].tap()
            app.buttons["不满 14 周岁，继续本机训练"].tap()
            XCTAssertTrue(header.waitForExistence(timeout: 8))
        }
        let reenter = app.buttons["login.anonymous"]
        func checkLanding() {
            XCTAssertTrue(app.staticTexts["看懂球路，练出结果"].waitForExistence(timeout: 18))
            XCTAssertFalse(app.staticTexts["已退出游客模式"].exists)
            XCTAssertTrue(reenter.exists)
            XCTAssertEqual(reenter.label, "暂不登录，先体验")
            XCTAssertTrue(reenter.isEnabled)
            XCTAssertFalse(app.buttons["年龄信息有误"].exists)
            XCTAssertFalse(app.descendants(matching: .any)["login.age.contact"].firstMatch.exists)
            let apple = app.buttons["login.apple"]
            let wechat = app.buttons["login.wechat"]
            XCTAssertTrue(apple.exists)
            XCTAssertEqual(apple.isEnabled, !knownUnderageBirthday)
            XCTAssertEqual(wechat.exists, wechatInstalled)
            if wechatInstalled { XCTAssertEqual(wechat.isEnabled, !knownUnderageBirthday) }
            if knownUnderageBirthday {
                XCTAssertTrue(app.staticTexts["你可以继续本机训练。未满 14 周岁暂不开放登录、云同步和购买。"].exists)
            }
            XCTAssertFalse(app.alerts.firstMatch.exists)
        }
        func exitGuest() {
            XCTAssertTrue(header.label.contains(restricted ? "查看功能限制" : "点击登录"), header.label)
            let exit = app.buttons["profile.exitGuest"]
            for _ in 0..<9 where !exit.isHittable || exit.frame.maxY > app.frame.maxY - 84 { app.swipeUp() }
            XCTAssertTrue(exit.isHittable)
            XCTAssertGreaterThanOrEqual(exit.frame.height, large ? 60 : 44)
            XCTAssertEqual(exit.label, "退出游客模式")
            let about = app.staticTexts["关于与反馈"].firstMatch
            XCTAssertTrue(about.exists)
            XCTAssertGreaterThanOrEqual(exit.frame.minY, about.frame.maxY)
            capture(name + "-bottom", app: app)
            exit.tap()
            checkLanding()
        }
        exitGuest()
        capture(name + "-exit", app: app)
        if !restricted && !large && wechatInstalled {
            app.buttons["login.wechat"].tap()
            checkAgeDialog(app, captureAs: "ordinary-wechat-age")
            skipAgeDialog(app)
            exitGuest()
        }
        if restricted && !large {
            app.buttons["login.wechat"].tap()
            checkAgeDialog(app, captureAs: "recheck-wechat")
            app.buttons["不满 14 周岁，继续本机训练"].tap()
            XCTAssertTrue(header.waitForExistence(timeout: 10))
            exitGuest()
        }
        for _ in 0..<4 where !reenter.isHittable || reenter.frame.maxY > app.frame.maxY {
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(reenter.isHittable)
        if large {
            XCTAssertTrue(app.frame.contains(reenter.frame))
            capture(name + "-action", app: app)
        }
        reenter.tap()
        openProfile()
        XCTAssertTrue(header.label.contains(restricted ? "查看功能限制" : "点击登录"))
        capture(name + "-back", app: app)
        if knownUnderageBirthday {
            header.tap()
            XCTAssertTrue(app.buttons["年龄信息有误"].waitForExistence(timeout: 6))
            XCTAssertFalse(app.buttons["login.apple"].exists)
            return
        }
        guard !large && wechatInstalled else { return }
        exitGuest()
        app.terminate()
        app.launch()
        checkLanding()
        app.buttons["login.apple"].tap()
        checkAgeDialog(app, captureAs: restricted ? "recheck-apple" : "ordinary-age")
        app.buttons["已满 14 周岁"].tap()
        let consent = app.alerts["开启训练数据云同步？"]
        XCTAssertTrue(consent.waitForExistence(timeout: 15))
        let merge = app.alerts["合并本机游客记录？"]
        if restricted {
            capture("recheck-consent", app: app)
            consent.buttons["仅保存在本机"].tap()
            XCTAssertFalse(merge.exists)
        } else {
            consent.buttons["开启云同步"].tap()
            XCTAssertTrue(merge.waitForExistence(timeout: 12))
            capture("ordinary-merge", app: app)
            merge.buttons["不合并"].tap()
        }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        app.switchTab(.profile)
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["profile.exitGuest"].exists)
        if restricted { capture("recheck-account", app: app) }
    }

    func testOrdinaryGuestExitAndLogin() { checkGuestExit(restricted: false, dark: false, large: false) }
    func testGuestExitWithoutWeChat() { checkGuestExit(restricted: false, dark: true, large: false, wechatInstalled: false) }
    func testRestrictedGuestExitAndReturn() { checkGuestExit(restricted: true, dark: true, large: false) }
    func testLargeOrdinaryGuestExit() { checkGuestExit(restricted: false, dark: true, large: true) }
    func testLargeRestrictedGuestExit() { checkGuestExit(restricted: true, dark: false, large: true) }

    func testGuestExitAndCorrection() {
        let previous = XCUIDevice.shared.appearance
        defer { XCUIDevice.shared.appearance = previous }
        XCUIDevice.shared.appearance = .dark
        let app = openLogin(extraArgs: ["-v54.forceDark"])
        defer { app.terminate() }
        app.buttons["login.apple"].tap()
        let under = app.buttons["不满 14 周岁，继续本机训练"]
        checkAgeDialog(app, captureAs: "dark-apple")
        under.tap()
        let entry = app.buttons["profile.login"]
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        XCTAssertTrue(entry.label.contains("查看功能限制"))
        capture("restricted-profile", app: app)
        entry.tap()
        let correction = app.buttons["年龄信息有误"]
        XCTAssertTrue(correction.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["login.apple"].exists)
        capture("guest-exit", app: app)
        correction.tap()
        XCTAssertTrue(app.descendants(matching: .any)["login.age.contact"].firstMatch.waitForExistence(timeout: 5))
        capture("correction", app: app)
        app.buttons["login.anonymous"].tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 6))
        entry.tap()
        XCTAssertTrue(correction.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["login.apple"].exists)
        app.buttons["login.anonymous"].tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 6))
    }

    private func checkAgeDialog(_ app: XCUIApplication, captureAs name: String) {
        let eligible = app.buttons["已满 14 周岁"]
        let under = app.buttons["不满 14 周岁，继续本机训练"]
        XCTAssertTrue(eligible.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["你是否已满 14 周岁？"].firstMatch.exists)
        XCTAssertTrue(eligible.isHittable && under.isHittable)
        XCTAssertGreaterThanOrEqual(under.frame.minY, eligible.frame.maxY)
        for button in [eligible, under] {
            XCTAssertTrue(app.windows.firstMatch.frame.contains(button.frame))
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        }
        capture(name, app: app)
    }

    private func skipAgeDialog(_ app: XCUIApplication) {
        let skip = app.buttons["暂不回答，继续本机训练"]
        if skip.exists {
            skip.tap()
        } else {
            // iOS 26 uses the area outside the popover for the cancel action.
            let outside = app.otherElements["PopoverDismissRegion"]
            XCTAssertTrue(outside.exists)
            outside.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.15)).tap()
        }
        XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["profile.accountHeader"].exists)
    }

    func testAgeDialogLargeTextCanSkipAndRetry() {
        let previous = XCUIDevice.shared.appearance
        defer { XCUIDevice.shared.appearance = previous }
        for dark in [false, true] {
            XCUIDevice.shared.appearance = dark ? .dark : .light
            let app = openLogin(extraArgs: [dark ? "-v54.forceDark" : "-v54.forceLight",
                                            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            defer { app.terminate() }
            let apple = app.buttons["login.apple"]
            for attempt in 0..<2 {
                for _ in 0..<5 where !apple.isHittable { app.swipeUp() }
                XCTAssertTrue(apple.isHittable)
                apple.tap()
                checkAgeDialog(app, captureAs: (dark ? "dark-large" : "light-large") + (attempt == 0 ? "" : "-retry"))
                if attempt == 0 {
                    skipAgeDialog(app)
                    app.buttons["profile.login"].tap()
                    XCTAssertTrue(apple.waitForExistence(timeout: 6))
                } else {
                    let under = app.buttons["不满 14 周岁，继续本机训练"]
                    // A compact action sheet can scroll its choices independently of Cancel.
                    let choices = app.scrollViews.containing(.button, identifier: under.label).firstMatch
                    if choices.exists && under.frame.maxY > choices.frame.maxY + 1 {
                        choices.swipeUp()
                        XCTAssertLessThanOrEqual(under.frame.maxY, choices.frame.maxY + 1)
                        XCTAssertGreaterThanOrEqual(under.frame.minY, choices.frame.minY - 1)
                        capture(dark ? "dark-large-scrolled" : "light-large-scrolled", app: app)
                    }
                    XCTAssertTrue(under.isHittable)
                    under.tap()
                    XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 6))
                    XCTAssertFalse(app.buttons["profile.accountHeader"].exists)
                }
            }
        }
    }

    func testLoginAgeGateAndMockAppleCompletion() {
        let previous = XCUIDevice.shared.appearance
        defer { XCUIDevice.shared.appearance = previous }
        for dark in [false, true] {
            XCUIDevice.shared.appearance = dark ? .dark : .light
            let app = openLogin(wechatInstalled: true, extraArgs: [dark ? "-v54.forceDark" : "-v54.forceLight"])
            app.buttons["login.wechat"].tap()
            checkAgeDialog(app, captureAs: dark ? "dark-wechat" : "light-wechat")
            skipAgeDialog(app)
            app.terminate()
        }

        XCUIDevice.shared.appearance = .light
        let app = openLogin(extraArgs: ["-v54.forceLight"])
        XCTAssertFalse(app.buttons["login.wechat"].exists)
        app.buttons["login.apple"].tap()
        checkAgeDialog(app, captureAs: "light-apple")
        app.buttons["已满 14 周岁"].tap()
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
        app = XCUIApplication.launchClean(extraArgs: ["-syncRepair.loginSheet", "-syncRepair.guestData", "-syncRepair.restoreFailure",
                                                      "-auth.deviceGuestID", UUID().uuidString, "-v50.inMemoryStore", "-v51.followSystemAppearance"])
        app.switchTab(.profile)
        app.buttons["profile.login"].tap()
        app.buttons["login.apple"].tap()
        app.buttons["已满 14 周岁"].tap()
        let choice = app.alerts["开启训练数据云同步？"]
        XCTAssertTrue(choice.waitForExistence(timeout: 8))
        choice.buttons["开启云同步"].tap()
        let merge = app.alerts["合并本机游客记录？"]
        XCTAssertTrue(merge.waitForExistence(timeout: 8), "开启云同步后游客合并提示不可丢失")
        captureSyncChoice("repair-guest-merge")
        merge.buttons["合并并同步"].tap()
        let failure = app.alerts["同步失败"]
        XCTAssertTrue(merge.waitForNonExistence(timeout: 5))
        XCTAssertFalse(failure.exists)
        let data = app.buttons["profile.dataManagement"]
        for _ in 0..<5 where !data.isHittable { app.swipeUp() }
        data.tap()
        let sync = app.buttons["settings.syncNow"]
        for _ in 0..<5 where !sync.isHittable { app.swipeUp() }
        let status = app.staticTexts["settings.syncStatus"]
        XCTAssertTrue(status.waitForExistence(timeout: 5))
        XCTAssertTrue(status.label.contains("同步未完成"))
        XCTAssertFalse(failure.exists)
        captureSyncChoice("repair-failure-settings")
        sync.tap()
        XCTAssertTrue(failure.waitForExistence(timeout: 8), "设置内重试失败也必须可见")
        captureSyncChoice("repair-sync-failure")
        failure.buttons["确定"].tap()
        XCTAssertTrue(failure.waitForNonExistence(timeout: 5))
        XCTAssertFalse(failure.waitForExistence(timeout: 2), "关闭手动失败提示后不应立即再次弹窗")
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
        let general = app.buttons["通用设置"].firstMatch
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

    private func openGeneralSettings() {
        let settings = app.buttons["通用设置"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 8))
        for _ in 0..<6 where !settings.isHittable { app.swipeUp() }
        XCTAssertTrue(settings.isHittable)
        settings.tap()
        XCTAssertTrue(app.navigationBars["通用设置"].waitForExistence(timeout: 5))
    }

    func testSettingsOpens() {
        openGeneralSettings()
    }

    func testSettingsAppearancePills() {
        openGeneralSettings()
        for mode in ["跟随系统", "浅色", "深色"] {
            XCTAssertTrue(app.buttons[mode].waitForExistence(timeout: 5), mode)
        }

        let dark = app.buttons["深色"]
        XCTAssertTrue(dark.waitForExistence(timeout: 3), "深色选项必须存在")
        dark.tap()
        let content = app.scrollViews["settings.content"]
        XCTAssertTrue(content.waitForExistence(timeout: 3), "设置内容必须存在")
        XCTAssertEqual(content.value as? String, "深色", "选择深色后环境色彩方案必须立即更新")
    }

    func testSettingsAppearancePersistsAcrossColdRelaunch() {
        openGeneralSettings()
        let content = app.scrollViews["settings.content"]
        XCTAssertTrue(content.waitForExistence(timeout: 3), "设置内容必须存在")
        guard let current = content.value as? String, ["浅色", "深色"].contains(current) else {
            return XCTFail("外观必须读出当前语言的浅色或深色")
        }
        let targetLabel = current == "深色" ? "浅色" : "深色"
        let target = app.buttons[targetLabel]
        XCTAssertTrue(target.waitForExistence(timeout: 3), "目标外观选项必须存在")
        target.tap()
        XCTAssertEqual(content.value as? String, targetLabel, "外观必须立即切换")

        app.terminate()
        app.launch()
        app.switchTab(.profile)
        openGeneralSettings()
        let reopenedContent = app.scrollViews["settings.content"]
        XCTAssertTrue(reopenedContent.waitForExistence(timeout: 3), "冷启动后设置内容必须存在")
        XCTAssertEqual(
            reopenedContent.value as? String,
            targetLabel,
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

    func testChangeMistakenAgeBeforeSaving() {
        let app = launch(firstRun: true)
        defer { app.terminate() }
        for _ in 0..<3 { app.buttons["firstRun.skip"].tap() }
        app.buttons["firstRun.ageBand.under14"].tap()
        let next = app.buttons["firstRun.start"]
        next.tap()
        let alert = app.alerts["确认年龄范围"]
        alert.buttons["返回修改"].tap()
        let corrected = app.buttons["firstRun.ageBand.25-34"]
        corrected.tap()
        XCTAssertTrue(corrected.isSelected)
        next.tap()
        XCTAssertTrue(alert.staticTexts["25–34 岁"].waitForExistence(timeout: 5))
        alert.buttons["确认"].tap()
        XCTAssertTrue(app.buttons["login.apple"].waitForExistence(timeout: 8))
        app.buttons["login.anonymous"].tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        app.switchTab(.profile)
        let header = app.buttons["profile.login"]
        XCTAssertTrue(header.waitForExistence(timeout: 8))
        XCTAssertTrue(header.label.contains("点击登录"))
        capture(app, "guest-profile")
        header.tap()
        XCTAssertTrue(app.buttons["login.apple"].waitForExistence(timeout: 8))
        signIn(app)
        app.alerts["开启训练数据云同步？"].buttons["仅保存在本机"].tap()
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 8))
    }

    func testUnder14SkipsLoginAndKeepsLocalTraining() {
        let app = launch(firstRun: true)
        defer { app.terminate() }
        for _ in 0..<3 { app.buttons["firstRun.skip"].tap() }
        let age = app.buttons["firstRun.ageBand.under14"]
        XCTAssertTrue(age.waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts["firstRun.ageNotice"].exists)
        age.tap()
        capture(app, "age-intro")
        app.buttons["firstRun.start"].tap()
        let check = app.alerts["确认年龄范围"]
        XCTAssertTrue(check.waitForExistence(timeout: 6))
        capture(app, "age-confirm")
        check.buttons["返回修改"].tap()
        XCTAssertTrue(age.isSelected)
        app.buttons["firstRun.start"].tap()
        check.buttons["确认"].tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["login.apple"].exists)
        app.switchTab(.profile)
        let guest = app.buttons["profile.login"]
        XCTAssertTrue(guest.waitForExistence(timeout: 6))
        capture(app, "age-profile")
        guest.tap()
        XCTAssertTrue(app.buttons["年龄信息有误"].waitForExistence(timeout: 6))
        capture(app, "age-exit")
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

/// These scenarios use only the simulator's in-memory store and offline account fixtures.
#if targetEnvironment(simulator)
@MainActor
final class AccountLanguageUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func launch(_ language: String, _ flags: [String],
                        environment: [String: String] = [:]) -> XCUIApplication {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", language
        ] + flags, environment: environment)
        let later = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["以后"]
        if later.waitForExistence(timeout: 1) { later.tap() }
        return app
    }

    private func openProfile(_ app: XCUIApplication, _ language: String) {
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        if language == "en" {
            let tab = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Profile")).firstMatch
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                tab.exists && tab.isHittable && app.windows.firstMatch.frame.contains(tab.frame)
            }, object: tab)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
            tab.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        } else {
            app.switchTab(.profile)
        }
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        // XCUIApplication.screenshot() cropped the right side after iPad
        // rotation even when the accessibility window had the correct width.
        let screenshot = XCUIScreen.main.screenshot()
        let image = XCTAttachment(screenshot: screenshot)
        image.name = "language-" + name
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "language-" + name + "-accessibility"
        for item in [image, tree] {
            item.lifetime = .keepAlways
            add(item)
        }
    }

    private struct BindingCopy {
        let code, info, general, language, security, apple, wechat, linked, unlinked, link, missing, tip, delete: String

        static let simplified = BindingCopy(
            code: "zh-Hans", info: "个人信息", general: "通用设置", language: "语言", security: "账号安全",
            apple: "Apple登录", wechat: "微信登录", linked: "已绑定", unlinked: "未绑定",
            link: "绑定", missing: "未安装微信", tip: "建议绑定 Apple", delete: "注销账号")
        static let traditional = BindingCopy(
            code: "zh-Hant", info: "個人資料", general: "一般設定", language: "語言", security: "帳號安全",
            apple: "Apple 登入", wechat: "微信登入", linked: "已連結", unlinked: "未連結",
            link: "連結", missing: "未安裝微信", tip: "建議連結 Apple", delete: "刪除帳號")
        static let english = BindingCopy(
            code: "en", info: "Personal info", general: "General", language: "Language", security: "Account Security",
            apple: "Sign in with Apple", wechat: "WeChat", linked: "Linked", unlinked: "Not linked",
            link: "Link", missing: "Not installed", tip: "Link Apple", delete: "Delete account")
    }

    private let bindingFixture = ["-v53.authenticatedProfileFixture", "-profile.fixtureBasics"]

    func testUntitledTabBackNamesInEnglish() {
        let app = launch("en", bindingFixture)
        defer { app.terminate() }
        let menu = app.buttons["trainingHome.moreMenu"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 40))
        menu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let help = app.buttons["Help"].firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 8))
        help.tap()
        func returnFrom(_ title: String, _ scene: String) {
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 8))
            let back = bar.buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            capture(app, "back-" + scene + "-en")
            XCTAssertEqual(back.label, "Back", title)
            XCTAssertTrue(back.isHittable)
            back.tap()
            XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
        }
        returnFrom("Help", "help")
        openProfile(app, "en")
        for (id, title, scene) in [
            ("profile.accountHeader", "Personal info", "info"),
            ("General", "General", "general"),
            ("profile.accountSecurity", "Account Security", "security"),
            ("About and feedback", "About and feedback", "about")
        ] {
            let row = app.buttons[id].firstMatch
            revealBindingRow(row, in: app)
            row.tap()
            returnFrom(title, scene)
            XCTAssertTrue(row.waitForExistence(timeout: 8))
        }
    }

    // A previous push can leave the profile menu scrolled in either direction.
    private func revealBindingRow(_ row: XCUIElement, in app: XCUIApplication) {
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        let window = app.windows.firstMatch.frame
        let bar = app.navigationBars.firstMatch
        let top = bar.exists ? bar.frame.maxY : window.minY
        for _ in 0..<8 {
            let frame = row.frame
            if row.isHittable, frame.minY >= top, frame.maxY <= window.maxY { return }
            if frame.minY < top { app.swipeDown() } else { app.swipeUp() }
        }
        XCTFail("Cannot reveal \(row) inside \(window)")
    }

    private func returnToProfile(_ app: XCUIApplication, from title: String, language: String) {
        let bar = app.navigationBars[title]
        let back = bar.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 8))
        XCTAssertEqual(back.label, language == "en" ? "Back" : "返回", title)
        XCTAssertTrue(back.isHittable)
        back.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["profile.accountHeader"].waitForExistence(timeout: 8))
    }

    private func checkBindingPages(_ app: XCUIApplication, _ copy: BindingCopy, scene: String,
                                   apple: Bool, wechat: Bool, installed: Bool = false) {
        let header = app.buttons["profile.accountHeader"]
        revealBindingRow(header, in: app)
        XCTAssertTrue(header.label.contains("服务端球友"))
        let shortID = app.staticTexts["profile.accountID"].label
        header.tap()
        XCTAssertTrue(app.navigationBars[copy.info].waitForExistence(timeout: 8))
        let infoID = app.staticTexts["personalInfo.accountID"]
        XCTAssertTrue(infoID.waitForExistence(timeout: 8))
        XCTAssertEqual(infoID.label, shortID)

        let providers = [("apple", apple, "Apple ID", copy.apple),
                         ("wechat", wechat, copy.code == "en" ? "WeChat" : "微信", copy.wechat)]
        for (provider, linked, title, _) in providers {
            let id = "personalInfo.binding." + provider
            let row = app.descendants(matching: .any).matching(identifier: id).firstMatch
            revealBindingRow(row, in: app)
            XCTAssertEqual(row.label, title)
            XCTAssertEqual(row.value as? String, linked ? copy.linked : copy.unlinked)
            XCTAssertFalse(app.buttons[id].exists, "Profile binding details must be read-only")
        }
        capture(app, "binding-info-" + scene + "-" + copy.code)
        returnToProfile(app, from: copy.info, language: copy.code)

        let security = app.buttons["profile.accountSecurity"]
        revealBindingRow(security, in: app)
        XCTAssertEqual(security.label, copy.security)
        security.tap()
        XCTAssertTrue(app.navigationBars[copy.security].waitForExistence(timeout: 8))
        let hint = app.staticTexts["settings.bind.appleTip"]
        XCTAssertEqual(hint.exists, wechat && !apple)
        if wechat && !apple {
            XCTAssertTrue(hint.label.hasPrefix(copy.tip))
            if scene.hasPrefix("tip-large") { capture(app, "binding-" + scene + "-" + copy.code) }
        }
        for (provider, linked, _, title) in providers {
            let row = app.buttons["settings.bind." + provider]
            revealBindingRow(row, in: app)
            let available = provider == "apple" || installed
            let status = linked ? copy.linked : available ? copy.link : copy.missing
            XCTAssertTrue(row.label.contains(title), row.label)
            XCTAssertTrue(row.label.hasSuffix(status), row.label)
            XCTAssertEqual(row.label.contains(copy.linked), linked, row.label)
            XCTAssertEqual(row.isEnabled, !linked && available)
            XCTAssertGreaterThanOrEqual(row.frame.height, 44)
            XCTAssertGreaterThanOrEqual(row.frame.width, 44)
        }
        // Never activate an authorization or account deletion action.
        revealBindingRow(app.buttons[copy.delete], in: app)
        capture(app, "binding-security-" + scene + "-" + copy.code)
        returnToProfile(app, from: copy.security, language: copy.code)
    }

    func testAppearanceValueFollowsLanguageAndColorScheme() {
        // Only the system starts in Simplified Chinese. An App locale argument would
        // override the user's selection for the entire lifetime of this process.
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString
        ])
        XCTAssertFalse(app.launchArguments.contains("-app.language.v1"))
        defer { app.terminate() }
        openProfile(app, "zh-Hans")
        let general = app.buttons[BindingCopy.simplified.general].firstMatch
        revealBindingRow(general, in: app)
        general.tap()
        let content = app.scrollViews["settings.content"]
        func verify(_ label: String) {
            let predicate = NSPredicate(format: "value == %@", label)
            let changed = XCTNSPredicateExpectation(predicate: predicate, object: content)
            wait(for: [changed], timeout: 6)
            XCTAssertTrue(app.buttons[label].isSelected)
        }

        var initialLanguage = "system"
        for (copy, light, dark, automatic) in [
            (BindingCopy.simplified, "浅色", "深色", "跟随系统"),
            (.traditional, "淺色", "深色", "跟隨系統"),
            (.english, "Light", "Dark", "System default")
        ] {
            if copy.code != "zh-Hans" {
                let languages = app.buttons["settings.language"].firstMatch
                revealBindingRow(languages, in: app)
                languages.tap()
                if copy.code == "zh-Hant" {
                    let system = app.buttons["settings.language.system"]
                    XCTAssertTrue(system.waitForExistence(timeout: 8))
                    if !system.isSelected {
                        XCTAssertTrue(app.buttons["settings.language.zh-Hans"].isSelected)
                        initialLanguage = "zh-Hans"
                    }
                }
                let choice = app.buttons["settings.language." + copy.code]
                XCTAssertTrue(choice.waitForExistence(timeout: 8))
                choice.tap()
                let back = app.navigationBars[copy.language].buttons.firstMatch
                XCTAssertTrue(back.waitForExistence(timeout: 8))
                XCTAssertTrue(choice.isSelected)
                back.tap()
                XCTAssertTrue(app.navigationBars[copy.general].waitForExistence(timeout: 8))
                verify(light)
            }
            for title in [automatic, light, dark] {
                let button = app.buttons[title]
                XCTAssertTrue(button.waitForExistence(timeout: 8))
                assertLanguageHitTarget(button.frame, title)
            }
            if copy.code == "zh-Hans" {
                app.buttons[light].tap()
                verify(light)
            }
            for (title, mode, edge) in [(dark, "dark", 0.04), (light, "light", 0.96)] {
                let button = app.buttons[title]
                XCTAssertTrue(button.isHittable)
                button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: edge)).tap()
                verify(title)
                capture(app, "appearance-" + mode + "-" + copy.code)
            }
            let unit = copy.code == "en" ? " fps" : copy.code == "zh-Hant" ? " 幀" : " 帧"
            for title in ["30" + unit, "120" + unit, "60" + unit, "3D", "2D"] {
                let button = app.buttons[title].firstMatch
                revealBindingRow(button, in: app)
                assertLanguageHitTarget(button.frame, title)
                button.tap()
                XCTAssertTrue(button.isSelected, title)
            }
            capture(app, "appearance-view-" + copy.code)
        }
        let languages = app.buttons["settings.language"].firstMatch
        revealBindingRow(languages, in: app)
        languages.tap()
        let original = app.buttons["settings.language." + initialLanguage]
        XCTAssertTrue(original.waitForExistence(timeout: 8))
        original.tap()
        let back = app.navigationBars[BindingCopy.simplified.language].buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 8))
        back.tap()
        verify("浅色")
        app.buttons["跟随系统"].tap()
        XCTAssertTrue(app.buttons["跟随系统"].isSelected)
    }

    func testBindingLanguageSwitch() {
        // Do not pass -app.language.v1: the argument domain would mask preference changes.
        let app = XCUIApplication.launchClean(extraArgs: bindingFixture + [
            "-v50.inMemoryStore", "-profile.fixtureWeChat", "-auth.deviceGuestID", UUID().uuidString
        ])
        defer { app.terminate() }
        openProfile(app, "zh-Hans")
        var current = BindingCopy.simplified
        checkBindingPages(app, current, scene: "wechat", apple: false, wechat: true)
        for copy in [BindingCopy.traditional, .english, .simplified] {
            let general = app.buttons[current.general].firstMatch
            revealBindingRow(general, in: app)
            general.tap()
            let languages = app.descendants(matching: .any).matching(identifier: "settings.language").firstMatch
            revealBindingRow(languages, in: app)
            languages.tap()
            let choice = app.buttons["settings.language." + copy.code]
            XCTAssertTrue(choice.waitForExistence(timeout: 8))
            choice.tap()
            XCTAssertTrue(app.navigationBars[copy.language].waitForExistence(timeout: 8))
            XCTAssertTrue(choice.isSelected)
            let back = app.navigationBars[copy.language].buttons.firstMatch
            capture(app, "binding-picker-" + copy.code)
            XCTAssertEqual(back.label, copy.general)
            XCTAssertTrue(back.isHittable)
            back.tap()
            XCTAssertTrue(app.navigationBars[copy.general].waitForExistence(timeout: 8))
            capture(app, "binding-general-" + copy.code)
            returnToProfile(app, from: copy.general, language: copy.code)
            checkBindingPages(app, copy, scene: copy.code == "zh-Hans" ? "returned" : "wechat",
                              apple: false, wechat: true)
            current = copy
        }
    }

    func testBindingProviderStates() {
        for copy in [BindingCopy.simplified, .traditional, .english] {
            for (scene, flags) in [("apple", [String]()), ("installed", ["-login.fixtureWeChatInstalled"]),
                                   ("both", ["-profile.fixtureBothProviders", "-profile.fixtureWeChat"])] {
                let app = launch(copy.code, bindingFixture + flags)
                defer { app.terminate() }
                openProfile(app, copy.code)
                checkBindingPages(app, copy, scene: scene, apple: true, wechat: scene == "both",
                                  installed: scene == "installed")
            }
        }
    }

    func testBindingLargeText() {
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        defer { if pad { XCUIDevice.shared.orientation = .portrait } }
        for (copy, scene, wechat) in [(BindingCopy.english, "large", false), (.traditional, "tip-large", true)] {
            let flags = bindingFixture + ["-v54.forceDark", "-UIPreferredContentSizeCategoryName",
                                          "UICTContentSizeCategoryAccessibilityXXXL"]
            let app = launch(copy.code, flags + (wechat ? ["-profile.fixtureWeChat"] : []))
            defer { app.terminate() }
            if pad { app.maximizeTrainingTestWindow() }
            openProfile(app, copy.code)
            for wide in pad ? [false, true] : [false] {
                if pad {
                    XCUIDevice.shared.orientation = wide ? .landscapeLeft : .portrait
                    let window = app.windows.firstMatch
                    let resized = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                        let frame = window.frame
                        return !frame.isEmpty && (wide ? frame.width > frame.height : frame.height > frame.width)
                    }, object: window)
                    XCTAssertEqual(XCTWaiter.wait(for: [resized], timeout: 8), .completed)
                }
                checkBindingPages(app, copy, scene: wide ? scene + "-wide" : scene, apple: !wechat, wechat: wechat)
            }
        }
    }

    func testBindingGuestAndOffline() {
        for offline in [false, true] {
            let scene = offline ? "offline-en" : "guest-en"
            let app = launch("en", offline ? bindingFixture + ["-profile.fixtureOffline"] : ["-syncRepair.loginSheet"])
            defer { app.terminate() }
            openProfile(app, "en")
            let header = app.buttons[offline ? "profile.accountHeader" : "profile.login"]
            XCTAssertTrue(header.waitForExistence(timeout: 8))
            if offline {
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "You’re offline.")).firstMatch.exists)
            }
            let about = app.buttons["About and feedback"].firstMatch
            revealBindingRow(about, in: app)
            XCTAssertTrue(app.buttons["profile.dataManagement"].exists)
            XCTAssertFalse(app.buttons["profile.accountSecurity"].exists)
            capture(app, "binding-menu-" + scene)
            let info = app.staticTexts["Personal info"].firstMatch
            revealBindingRow(info, in: app)
            info.tap()
            XCTAssertTrue(app.navigationBars["Personal info"].waitForExistence(timeout: 8))
            revealBindingRow(app.staticTexts["Years playing"].firstMatch, in: app)
            for id in ["personalInfo.binding.apple", "personalInfo.binding.wechat"] {
                XCTAssertFalse(app.descendants(matching: .any).matching(identifier: id).firstMatch.exists)
            }
            capture(app, "binding-info-" + scene)
            if !offline {
                let name = app.buttons["personalInfo.displayNameButton"]
                XCTAssertEqual(name.value as? String, "CuePhys user")
                revealBindingRow(name, in: app)
                name.tap()
                let field = app.textFields["personalInfo.displayNameField"]
                XCTAssertTrue(field.waitForExistence(timeout: 5))
                XCTAssertFalse((field.value as? String ?? "").contains("CuePhys"))
            }
        }
    }

    private struct EquipmentCopy {
        let language: BindingCopy
        let selected, unselected, music, effects, room, table, cloth, blue, ball, cue: String

        var code: String { language.code }
        var rows: [(scene: String, entry: String, title: String, name: String, option: String)] {
            let titles = code == "en"
                ? ["Room style", "Table style", "Cloth color", "Ball designs", "Playing cue designs", "Break cue designs"]
                : code == "zh-Hant" ? ["球房風格", "球檯風格", "檯布顏色", "球面圖案", "打桿外觀", "衝桿外觀"]
                : ["球房风格", "球桌风格", "台呢颜色", "球贴纸", "打杆外观", "冲杆外观"]
            return [("room", "roomStyle", titles[0], room, "roomStyle.tournament"),
                    ("table", "tableStyle", titles[1], table, "tableStyle.charcoal"),
                    ("cloth", "clothColor", titles[2], cloth, "clothColor.green"),
                    ("ball", "ballSticker.open", titles[3], ball, "ballSticker.modern"),
                    ("cue", "cueStyle.open", titles[4], cue, "cue.inkDragon"),
                    ("breakCue", "breakCueStyle.open", titles[5], code == "en" ? "Ember" : "赤焰", "breakCue.ember")]
        }

        static let simplified = EquipmentCopy(
            language: .simplified, selected: "已选择", unselected: "未选择", music: "背景音乐", effects: "击球音效",
            room: "极简赛事", table: "标准", cloth: "经典绿", blue: "赛事蓝", ball: "现代赛事", cue: "墨龙")
        static let traditional = EquipmentCopy(
            language: .traditional, selected: "已選取", unselected: "未選取", music: "背景音樂", effects: "擊球音效",
            room: "極簡賽場", table: "標準", cloth: "經典綠", blue: "比賽藍", ball: "現代賽事", cue: "墨龍")
        static let english = EquipmentCopy(
            language: .english, selected: "Selected", unselected: "Not selected", music: "Background music",
            effects: "Shot sound effects", room: "Tournament", table: "Standard", cloth: "Classic Green",
            blue: "Tournament Blue", ball: "Modern Tournament", cue: "Ink Dragon")
    }

    private var equipmentFixture: [String] {
        bindingFixture + ["-roomStyle.v1", "tournament", "-tableStyle.v1", "charcoal", "-showsTableSights.v1", "YES",
                          "-ballStickerStyle.v1", "modern", "-cueStyle.v1", "inkDragon", "-breakCueStyle.v1", "ember",
                          "-soundEffectsEnabled", "YES", "-backgroundMusicEnabled", "NO"]
    }

    private func openEquipmentSettings(_ app: XCUIApplication, _ copy: EquipmentCopy) {
        openProfile(app, copy.code)
        let general = app.buttons[copy.language.general].firstMatch
        revealBindingRow(general, in: app)
        general.tap()
        XCTAssertTrue(app.navigationBars[copy.language.general].waitForExistence(timeout: 10))
    }

    // Short, bounded drags keep a middle row of the long settings page from being skipped.
    private func showEquipment(_ row: XCUIElement, in app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        let top = app.navigationBars.firstMatch.frame.maxY
        let lower = window.maxY
        for _ in 0..<10 {
            let frame = row.exists ? row.frame : .zero
            if !frame.isEmpty, frame.minY >= top, frame.maxY <= lower, row.isHittable { return }
            let up = frame.isEmpty || frame.minY >= top
            let from = app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: up ? 0.72 : 0.28))
            let to = app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: up ? 0.28 : 0.72))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .default, thenHoldForDuration: 0.2)
        }
        XCTFail("Cannot bring \(row) into view")
    }

    private func verifySetup(_ app: XCUIApplication, _ copy: EquipmentCopy, preview: String, cloth: String) {
        let node = app.images[preview + ".preview"]
        XCTAssertTrue(node.waitForExistence(timeout: 10))
        let room = copy.room, table = copy.table
        let spoken, combination: String
        switch copy.code {
        case "en":
            spoken = "\(room) room, \(table) table, \(cloth) cloth, table sights visible"
            combination = "Current setup · \(room) · \(table) · \(cloth)"
        case "zh-Hant":
            spoken = "球房：\(room)，球檯：\(table)，檯布：\(cloth)，顯示球檯刻度點"
            combination = "目前搭配：\(room) · \(table) · \(cloth)"
        default:
            spoken = "球房：\(room)，球桌：\(table)，台呢：\(cloth)，颗星参考点显示"
            combination = "当前搭配：\(room) · \(table) · \(cloth)"
        }
        let applied = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", spoken), object: node)
        XCTAssertEqual(XCTWaiter.wait(for: [applied], timeout: 8), .completed)
        XCTAssertTrue(app.staticTexts[combination].exists)
        XCTAssertTrue(node.label.contains(preview == "roomStyle" ? room : preview == "tableStyle" ? table : cloth))
    }

    func testAppearanceLanguages() {
        for copy in [EquipmentCopy.simplified, .traditional, .english] {
            let app = launch(copy.code, equipmentFixture + ["-clothColor.v1", "green"])
            defer { app.terminate() }
            openEquipmentSettings(app, copy)
            let music = app.switches["settings.backgroundMusic"]
            let effects = app.switches["settings.shotSoundEffects"]
            showEquipment(effects, in: app)
            XCTAssertTrue(music.label.contains(copy.music))
            XCTAssertTrue(effects.label.contains(copy.effects))
            XCTAssertEqual(music.value as? String, "0")
            XCTAssertEqual(effects.value as? String, "1")
            capture(app, "style-sound-" + copy.code)
            showEquipment(app.buttons["settings.cueStyle.open"], in: app)
            capture(app, "style-settings-" + copy.code)
            for row in copy.rows {
                let entry = app.buttons["settings." + row.entry]
                showEquipment(entry, in: app)
                XCTAssertTrue(entry.label.contains(row.title), entry.label)
                XCTAssertTrue(entry.label.contains(row.name), entry.label)
                entry.tap()
                XCTAssertTrue(app.navigationBars[row.title].waitForExistence(timeout: 12))
                let option = app.buttons["settings." + row.option]
                if ["room", "table", "cloth"].contains(row.scene) {
                    verifySetup(app, copy, preview: row.entry, cloth: copy.cloth)
                } else {
                    showEquipment(option, in: app)
                }
                XCTAssertTrue(option.label.contains(row.name), option.label)
                XCTAssertEqual(option.value as? String, copy.selected)
                capture(app, "style-" + row.scene + "-" + copy.code)
                app.navigationBars[row.title].buttons.firstMatch.tap()
                XCTAssertTrue(entry.waitForExistence(timeout: 8))
                XCTAssertTrue(entry.label.contains(row.name), entry.label)
            }
        }
    }

    func testAppearanceSelectionAcrossLanguages() throws {
        // Leave the language and cloth keys out of the argument domain. Both change via real controls.
        let app = XCUIApplication.launchClean(extraArgs: equipmentFixture + [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString
        ])
        defer { app.terminate() }
        openEquipmentSettings(app, .simplified)
        let entry = app.buttons["settings.clothColor"]
        let colors = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "settings.clothColor."))
        let green = app.buttons["settings.clothColor.green"]
        let blue = app.buttons["settings.clothColor.tournamentBlue"]
        showEquipment(entry, in: app)
        entry.tap()
        XCTAssertTrue(green.waitForExistence(timeout: 10))
        let originalID = try XCTUnwrap(colors.allElementsBoundByIndex.first(where: { $0.isSelected })?.identifier)
        let original = app.buttons[originalID]
        let originalName = original.label
        let useBlue = originalID == "settings.clothColor.green"
        let replacement = useBlue ? blue : green
        showEquipment(replacement, in: app)
        replacement.tap()
        var previous = EquipmentCopy.simplified
        var originalLanguageID: String?
        for copy in [EquipmentCopy.simplified, .traditional, .english] {
            XCTAssertEqual(replacement.value as? String, previous.selected)
            XCTAssertEqual(original.value as? String, previous.unselected)
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(entry.waitForExistence(timeout: 8))
            if copy.code != previous.code {
                let languages = app.buttons["settings.language"]
                showEquipment(languages, in: app)
                languages.tap()
                XCTAssertTrue(app.navigationBars[previous.language.language].waitForExistence(timeout: 8))
                if originalLanguageID == nil {
                    let options = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "settings.language."))
                    originalLanguageID = try XCTUnwrap(options.allElementsBoundByIndex.first(where: { $0.isSelected })?.identifier)
                }
                let choice = app.buttons["settings.language." + copy.code]
                XCTAssertTrue(choice.waitForExistence(timeout: 8))
                choice.tap()
                XCTAssertTrue(app.navigationBars[copy.language.language].waitForExistence(timeout: 8))
                XCTAssertTrue(choice.isSelected)
                app.navigationBars[copy.language.language].buttons.firstMatch.tap()
                XCTAssertTrue(app.navigationBars[copy.language.general].waitForExistence(timeout: 8))
            }
            let name = useBlue ? copy.blue : copy.cloth
            showEquipment(entry, in: app)
            XCTAssertTrue(entry.label.contains(name), entry.label)
            entry.tap()
            verifySetup(app, copy, preview: "clothColor", cloth: name)
            XCTAssertTrue(replacement.isSelected)
            XCTAssertEqual(replacement.value as? String, copy.selected)
            capture(app, "style-changed-" + copy.code)
            previous = copy
        }
        app.navigationBars.buttons.firstMatch.tap()
        let languages = app.buttons["settings.language"]
        showEquipment(languages, in: app)
        languages.tap()
        let originalLanguage = app.buttons[try XCTUnwrap(originalLanguageID)]
        XCTAssertTrue(originalLanguage.waitForExistence(timeout: 8))
        originalLanguage.tap()
        XCTAssertTrue(originalLanguage.isSelected)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 8))
        app.navigationBars["语言"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["通用设置"].waitForExistence(timeout: 8))
        showEquipment(entry, in: app)
        entry.tap()
        XCTAssertTrue(original.waitForExistence(timeout: 10))
        showEquipment(original, in: app)
        original.tap()
        XCTAssertTrue(original.isSelected)
        XCTAssertEqual(original.value as? String, EquipmentCopy.simplified.selected)
        verifySetup(app, .simplified, preview: "clothColor", cloth: originalName)
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        XCTAssertTrue(entry.label.contains(originalName), entry.label)
        showEquipment(entry, in: app)
        capture(app, "style-restored-zh-Hans")
    }

    func testAboutLanguages() {
        for (code, title, feedback, rate, terms, privacy, pending) in [
            ("zh-Hans", "关于与反馈", "意见反馈", "给个好评", "用户协议", "隐私政策", "用户协议与隐私政策尚未发布。"),
            ("zh-Hant", "關於與意見回饋", "提供意見", "為 App 評分", "使用者條款", "隱私權政策", "使用者條款與隱私權政策尚未發布。"),
            ("en", "About and feedback", "Send feedback", "Rate the app", "User Agreement", "Privacy Policy",
             "The user agreement and privacy policy haven’t been published yet.")
        ] {
            let app = launch(code, bindingFixture)
            defer { app.terminate() }
            openProfile(app, code)
            let about = app.buttons[title].firstMatch
            revealBindingRow(about, in: app)
            about.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            let version = app.staticTexts["about.version"]
            XCTAssertTrue(version.waitForExistence(timeout: 8))
            let pattern = code == "en" ? #"^Version [0-9.]+ \([0-9.]+\)$"# : #"^版本 [0-9.]+（[0-9.]+）$"#
            XCTAssertNotNil(version.label.range(of: pattern, options: .regularExpression), version.label)
            capture(app, "about-top-" + code)

            // Inspect links and actions without opening an external URL, sending mail or requesting a review.
            let elements = app.descendants(matching: .any)
            let placeholder = elements.matching(identifier: "about.legalPending").firstMatch
            var controls = [("about.feedback", feedback), ("about.rate", rate)]
            if placeholder.exists {
                XCTAssertFalse(elements.matching(identifier: "about.terms").firstMatch.exists)
                XCTAssertFalse(elements.matching(identifier: "about.privacy").firstMatch.exists)
            } else {
                controls += [("about.terms", terms), ("about.privacy", privacy)]
            }
            for (id, text) in controls {
                let row = elements.matching(identifier: id).firstMatch
                revealBindingRow(row, in: app)
                XCTAssertTrue(row.label.contains(text), row.label)
                XCTAssertTrue(row.isEnabled)
                XCTAssertGreaterThanOrEqual(row.frame.height, 44)
            }
            if placeholder.exists {
                revealBindingRow(placeholder, in: app)
                XCTAssertTrue(placeholder.label.hasPrefix(pending))
            }
            capture(app, "about-bottom-" + code)
            returnToProfile(app, from: title, language: code)
            XCTAssertTrue(about.waitForExistence(timeout: 8))
        }
    }

    func testLanguagePreferenceAcrossLoginAndLogout() {
        // Dedicated simulator only. Reuse the same guest ID and launch arguments on cold start.
        // A language launch argument would mask the preference written by the real menu.
        let app = XCUIApplication.launchClean(extraArgs: [
            "-syncRepair.loginSheet", "-v50.inMemoryStore", "-forceNonPremium",
            "-auth.deviceGuestID", UUID().uuidString
        ])
        defer { app.terminate() }
        XCTAssertFalse(app.launchArguments.contains("-app.language.v1"))
        let guest = app.buttons["profile.login"]
        let account = app.buttons["profile.accountHeader"]
        let row = app.buttons["settings.language"]

        func checkEffectiveLanguage(_ copy: BindingCopy) {
            XCTAssertTrue(app.navigationBars[copy.general].waitForExistence(timeout: 8))
            revealBindingRow(row, in: app)
            XCTAssertTrue(row.label.contains(copy.language), row.label)
            XCTAssertTrue(row.label.contains(copy.code == "en" ? "English" : "简体中文"), row.label)
        }

        func openChoices(_ copy: BindingCopy, signedIn: Bool = false) {
            let header = signedIn ? account : guest
            XCTAssertTrue(header.waitForExistence(timeout: 10))
            XCTAssertFalse((signedIn ? guest : account).exists)
            if copy.code == "en" {
                let expected = signedIn ? "Personal info, 同步测试球友" : "Guest mode, Sign in"
                XCTAssertTrue(header.label.contains(expected), header.label)
            }
            let general = app.buttons[copy.general].firstMatch
            revealBindingRow(general, in: app)
            general.tap()
            checkEffectiveLanguage(copy)
            row.tap()
            XCTAssertTrue(app.navigationBars[copy.language].waitForExistence(timeout: 8))
        }

        func checkChoices(_ copy: BindingCopy, selected: String, scene: String) {
            XCTAssertTrue(app.navigationBars[copy.language].waitForExistence(timeout: 8))
            let options = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "settings.language."))
            XCTAssertEqual(options.count, 4)
            let system = copy.code == "en" ? "System default" : "跟随系统"
            for (key, title) in [("system", system), ("zh-Hans", "简体中文"), ("zh-Hant", "繁體中文"), ("en", "English")] {
                let option = app.buttons["settings.language." + key]
                XCTAssertEqual(option.label, title)
                XCTAssertEqual(option.isSelected, key == selected, key)
            }
            capture(app, "owner-" + scene + "-" + copy.code)
        }

        func backToProfile(_ copy: BindingCopy) {
            app.navigationBars[copy.language].buttons.firstMatch.tap()
            checkEffectiveLanguage(copy)
            app.navigationBars[copy.general].buttons.firstMatch.tap()
        }

        openProfile(app, "zh-Hans")
        openChoices(.simplified)
        let system = app.buttons["settings.language.system"]
        XCTAssertTrue(system.waitForExistence(timeout: 8))
        // The earlier binding tour can leave explicit Simplified Chinese on a shared simulator.
        let original = system.isSelected ? "system" : "zh-Hans"
        if original != "system" {
            XCTAssertTrue(app.buttons["settings.language.zh-Hans"].isSelected)
            system.tap()
        }
        checkChoices(.simplified, selected: "system", scene: "guest")
        app.buttons["settings.language.en"].tap()
        checkChoices(.english, selected: "en", scene: "chosen")
        backToProfile(.english)

        revealBindingRow(guest, in: app)
        XCTAssertTrue(guest.label.contains("Guest mode, Sign in"), guest.label)
        guest.tap()
        let apple = app.buttons["login.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10))
        for _ in 0..<4 where !apple.isHittable { app.swipeUp() }
        XCTAssertTrue(apple.isHittable)
        apple.tap()
        let age = app.buttons["I’m 14 or older"]
        XCTAssertTrue(age.waitForExistence(timeout: 8))
        age.tap()
        let consent = app.alerts["Turn on cloud sync?"]
        XCTAssertTrue(consent.waitForExistence(timeout: 12))
        consent.buttons["Keep local"].tap()
        XCTAssertTrue(consent.waitForNonExistence(timeout: 8))
        openChoices(.english, signedIn: true)
        checkChoices(.english, selected: "en", scene: "account")
        backToProfile(.english)

        let signOut = app.buttons["Sign out"]
        revealBindingRow(signOut, in: app)
        signOut.tap()
        openChoices(.english)
        checkChoices(.english, selected: "en", scene: "signed-out")
        backToProfile(.english)

        app.terminate()
        app.launch()
        openProfile(app, "en")
        openChoices(.english)
        checkChoices(.english, selected: "en", scene: "relaunch")
        app.buttons["settings.language." + original].tap()
        checkChoices(.simplified, selected: original, scene: "restored")
        backToProfile(.simplified)
        XCTAssertTrue(guest.waitForExistence(timeout: 8))
    }

    /// Dedicated simulator. Set the three device preferences through real controls
    /// before touching the language picker, then read them back in two fresh processes.
    func testSavedEquipmentAndAudioSurviveLanguageAndOwnerRelaunch() throws {
        let app = XCUIApplication()
        let base = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
                    "-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
                    "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString]
        let originalOwner = "a-" + UUID().uuidString
        let otherOwner = "b-" + UUID().uuidString
        defer { app.terminate() }

        func launchSettings(_ copy: EquipmentCopy, other: Bool) {
            let fixtureID = other ? otherOwner : originalOwner
            app.launchEnvironment["CUEPHYS_ACCOUNT_FIXTURE_ID"] = fixtureID
            app.launchArguments = base + ["-v53.authenticatedProfileFixture", "-profile.fixtureOffline"]
            if other { app.launchArguments.append("-v57.longProfileName") }
            for key in ["app.language.v1", "cueStyle.v1", "soundEffectsEnabled", "backgroundMusicEnabled"] {
                XCTAssertFalse(app.launchArguments.contains("-" + key))
            }
            app.launch()
            openProfile(app, copy.code)
            let header = app.buttons["profile.accountHeader"]
            XCTAssertTrue(header.waitForExistence(timeout: 10))
            XCTAssertFalse(app.buttons["profile.login"].exists)
            let name = other ? "认真练球" : "服务端球友"
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", name), object: header)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed)
            let identifier = app.staticTexts["profile.accountID"]
            XCTAssertTrue(identifier.waitForExistence(timeout: 8))
            XCTAssertEqual(identifier.label, "ID: " + String(fixtureID.prefix(7)))
            capture(app, "prefs-" + (other ? "accountB" : "accountA") + "-identity-" + copy.code)
            let general = app.buttons[copy.language.general].firstMatch
            revealBindingRow(general, in: app)
            general.tap()
            XCTAssertTrue(app.navigationBars[copy.language.general].waitForExistence(timeout: 10))
        }

        func readSwitch(_ key: String, set value: String? = nil) throws -> String {
            let toggle = app.switches["settings." + key]
            showEquipment(toggle, in: app)
            let prior = try XCTUnwrap(toggle.value as? String)
            XCTAssertTrue(["0", "1"].contains(prior))
            if let value, prior != value {
                toggle.tap()
                XCTAssertEqual(toggle.value as? String, value)
            }
            return prior
        }

        func picker(_ key: String, title: String) {
            let link = app.buttons["settings." + key]
            showEquipment(link, in: app)
            link.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10))
        }

        func back(_ copy: EquipmentCopy) {
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars[copy.language.general].waitForExistence(timeout: 8))
        }

        launchSettings(.simplified, other: false)
        picker("language", title: "语言")
        let original = app.buttons["settings.language.system"].isSelected ? "system" : "zh-Hans"
        XCTAssertTrue(app.buttons["settings.language." + original].isSelected)
        back(.simplified)

        // Refuse to change an unexpected existing cue selection on a shared device.
        picker("cueStyle.open", title: "打杆外观")
        let ink = app.buttons["settings.cue.inkDragon"]
        showEquipment(ink, in: app)
        guard ink.isSelected else { return XCTFail("Use a dedicated simulator with the default Ink Dragon cue") }
        let porcelain = app.buttons["settings.cue.porcelain"]
        showEquipment(porcelain, in: app)
        porcelain.tap()
        XCTAssertTrue(porcelain.isSelected)
        back(.simplified)
        let music = try readSwitch("backgroundMusic", set: "1")
        let effects = try readSwitch("shotSoundEffects", set: "0")
        capture(app, "prefs-seeded-zh-Hans")
        picker("language", title: "语言")
        app.buttons["settings.language.en"].tap()
        XCTAssertTrue(app.navigationBars["Language"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["settings.language.en"].isSelected)

        for other in [true, false] {
            app.terminate()
            launchSettings(.english, other: other)
            let owner = other ? "accountB" : "accountA"
            picker("language", title: "Language")
            XCTAssertTrue(app.buttons["settings.language.en"].isSelected)
            back(.english)
            XCTAssertEqual(try readSwitch("backgroundMusic"), "1")
            XCTAssertEqual(try readSwitch("shotSoundEffects"), "0")
            capture(app, "prefs-" + owner + "-sound-en")
            picker("cueStyle.open", title: "Playing cue designs")
            showEquipment(porcelain, in: app)
            XCTAssertTrue(porcelain.label.contains("Blue Porcelain"))
            XCTAssertTrue(porcelain.isSelected)
            XCTAssertEqual(porcelain.value as? String, "Selected")
            capture(app, "prefs-" + owner + "-cue-en")
        }
        showEquipment(ink, in: app)
        ink.tap()
        XCTAssertTrue(ink.isSelected)
        back(.english)
        _ = try readSwitch("backgroundMusic", set: music)
        _ = try readSwitch("shotSoundEffects", set: effects)
        picker("language", title: "Language")
        let restore = app.buttons["settings.language." + original]
        restore.tap()
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 8))
        XCTAssertTrue(restore.isSelected)
    }

    func testProfileGuestAndAccountMenus() {
        for (language, monthly, favorites, about, signOut, lifetime) in [
            ("zh-Hans", "本月概览", "收藏", "关于与反馈", "退出登录", "永久会员"),
            ("zh-Hant", "本月概覽", "收藏", "關於與意見回饋", "登出", "永久會員"),
            ("en", "This month", "Favorites", "About and feedback", "Sign out", "Lifetime membership")
        ] {
            for guest in [true, false] {
                let flags = guest ? ["-syncRepair.loginSheet"] : ["-v53.authenticatedProfileFixture", "-profile.fixtureBasics"]
                let app = launch(language, flags)
                defer { app.terminate() }
                openProfile(app, language)
                let scene = guest ? "menu-guest-" : "menu-account-"
                let header = app.buttons[guest ? "profile.login" : "profile.accountHeader"]
                XCTAssertTrue(header.waitForExistence(timeout: 10))
                if !guest {
                    let metric = app.descendants(matching: .any).matching(identifier: "profile.monthlyOverview.duration").firstMatch
                    XCTAssertTrue(metric.waitForExistence(timeout: 12))
                    XCTAssertTrue(app.staticTexts[monthly].exists)
                    if language == "en" { XCTAssertTrue(metric.label.contains("minutes")) }
                }
                XCTAssertTrue(app.staticTexts[favorites].exists)
                XCTAssertTrue(app.buttons["profile.subscription"].label.contains(lifetime))
                capture(app, scene + "top-" + language)
                let aboutRow = app.staticTexts[about].firstMatch
                for _ in 0..<4 where !aboutRow.isHittable { app.swipeUp() }
                XCTAssertTrue(aboutRow.isHittable)
                XCTAssertEqual(app.buttons["profile.exitGuest"].exists, guest)
                XCTAssertEqual(app.buttons[signOut].exists, !guest)
                if !guest { XCTAssertGreaterThanOrEqual(app.buttons[signOut].frame.height, 44) }
                capture(app, scene + "bottom-" + language)
            }
        }
    }

    func testProfileRejectsLongNicknameAndKeepsDraft() {
        for (language, title, years, message) in [
            ("zh-Hans", "个人信息", "球龄", "昵称需为 1–20 个字符"),
            ("zh-Hant", "個人資料", "球齡", "暱稱須為 1–20 個字元"),
            ("en", "Personal info", "Years playing", "Use 1–20 characters for your nickname.")
        ] {
            let app = launch(language, ["-v53.authenticatedProfileFixture", "-profile.fixtureBasics"])
            defer { app.terminate() }
            openProfile(app, language)
            let info = app.staticTexts[title].firstMatch
            XCTAssertTrue(info.waitForExistence(timeout: 10))
            info.tap()
            let name = app.buttons["personalInfo.displayNameButton"]
            XCTAssertTrue(name.waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts[years].exists)
            capture(app, "profile-" + language)
            name.tap()
            let field = app.textFields["personalInfo.displayNameField"]
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            let suffix = "123456789012345678901"
            field.typeText(suffix)
            let draft = field.value as? String
            XCTAssertTrue(draft?.contains(suffix) == true)
            app.buttons["personalInfo.displayNameSave"].tap()
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 8))
            XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label == %@", message)).firstMatch.exists)
            capture(app, "nickname-" + language)
            alert.buttons.firstMatch.tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
            XCTAssertEqual(field.value as? String, draft)
        }
    }

    func testConsentMergeAndRestoreFailure() {
        for (language, age, consent, enable, merge, accept, failure) in [
            ("zh-Hans", "已满 14 周岁", "开启训练数据云同步？", "开启云同步", "合并本机游客记录？", "合并并同步", "同步失败"),
            ("zh-Hant", "已滿 14 歲", "開啟訓練資料雲端同步？", "開啟雲端同步", "合併此裝置上的訪客紀錄？", "合併並同步", "同步失敗"),
            ("en", "I’m 14 or older", "Turn on cloud sync?", "Turn on sync", "Merge guest data?", "Merge and sync", "Sync failed")
        ] {
            let app = launch(language, ["-syncRepair.loginSheet", "-syncRepair.guestData", "-syncRepair.restoreFailure"])
            defer { app.terminate() }
            openProfile(app, language)
            app.buttons["profile.login"].tap()
            let apple = app.buttons["login.apple"]
            XCTAssertTrue(apple.waitForExistence(timeout: 10))
            apple.tap()
            XCTAssertTrue(app.buttons[age].waitForExistence(timeout: 5))
            app.buttons[age].tap()
            for (title, choice, scene) in [(consent, enable, "sync"), (merge, accept, "merge")] {
                let alert = app.alerts[title]
                XCTAssertTrue(alert.waitForExistence(timeout: 12))
                XCTAssertTrue(alert.buttons[choice].isHittable)
                capture(app, scene + "-" + language)
                alert.buttons[choice].tap()
            }
            let alert = app.alerts[failure]
            XCTAssertTrue(app.alerts[merge].waitForNonExistence(timeout: 5))
            XCTAssertFalse(alert.exists)
            let data = app.buttons["profile.dataManagement"]
            revealBindingRow(data, in: app)
            data.tap()
            let sync = app.buttons["settings.syncNow"]
            revealBindingRow(sync, in: app)
            XCTAssertTrue(app.staticTexts["settings.syncStatus"].waitForExistence(timeout: 5))
            XCTAssertFalse(alert.exists)
            sync.tap()
            XCTAssertTrue(alert.waitForExistence(timeout: 12))
            capture(app, "sync-failure-" + language)
            alert.buttons.firstMatch.tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        }
    }

    func testPostDeletionNoticeOnly() {
        for (language, title, detail) in [
            ("zh-Hans", "账号已注销", "自动尝试"),
            ("zh-Hant", "帳號已刪除", "自動嘗試"),
            ("en", "Account deleted", "guest mode")
        ] {
            let app = launch(language, ["-syncRepair.loginSheet", "-syncRepair.deletionNotice"])
            defer { app.terminate() }
            let alert = app.alerts[title]
            XCTAssertTrue(alert.waitForExistence(timeout: 20))
            let body = alert.staticTexts.matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@", "Apple", detail))
            XCTAssertTrue(body.firstMatch.exists)
            capture(app, "deleted-" + language)
            alert.buttons.firstMatch.tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
            XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 30))
        }
    }

    func testFirstRunTourAndCaptions() {
        for language in ["zh-Hans", "zh-Hant", "en"] {
            let app = launch(language, ["-syncRepair.loginSheet", "-firstRun.fixture=\(UUID().uuidString)"])
            defer { app.terminate() }
            let next = app.buttons["onboarding.continue"]
            for i in 0..<6 {
                let title = app.staticTexts["onboarding.title.\(i)"]
                XCTAssertTrue(title.waitForExistence(timeout: 20))
                let image = app.descendants(matching: .any).matching(identifier: "onboarding.image.\(i)").firstMatch
                XCTAssertTrue(image.waitForExistence(timeout: 5))
                XCTAssertFalse(image.label.isEmpty)
                XCTAssertEqual(image.label, title.label)
                XCTAssertTrue(next.isHittable)
                if language == "en" {
                    let titles = ["Line up the shot", "Where does the cue ball go?", "Add sidespin", "Leave the right angle", "Connect two shots", "See your progress"]
                    XCTAssertEqual(title.label, titles[i])
                }
                let message = app.staticTexts["onboarding.message.\(i)"]
                XCTAssertTrue(message.waitForExistence(timeout: 5))
                XCTAssertFalse(message.label.isEmpty)
                if language == "zh-Hant", i == 2 || i == 3 {
                    XCTAssertTrue(message.label.contains(i == 2 ? "碰庫" : "兩庫"), message.label)
                    XCTAssertFalse(message.label.contains("顆星"))
                }
                let region = app.scrollViews.containing(.staticText, identifier: "onboarding.message.\(i)").firstMatch
                if !message.isHittable && region.exists { region.swipeUp() }
                XCTAssertTrue(message.isHittable)
                XCTAssertLessThanOrEqual(message.frame.maxY, next.frame.minY + 1)
                XCTAssertTrue(app.buttons["onboarding.playback"].exists)
                capture(app, "tour-\(i)-" + language)
                if i < 5 { next.tap() }
            }
            app.buttons["onboarding.back"].tap()
            XCTAssertTrue(app.staticTexts["onboarding.title.4"].waitForExistence(timeout: 5))
            next.tap()
            XCTAssertTrue(app.staticTexts["onboarding.title.5"].waitForExistence(timeout: 5))
            next.tap()
            XCTAssertTrue(app.buttons["firstRun.sport.zhuifen"].waitForExistence(timeout: 8))
        }
    }

    func testLegacySportRemainsVisibleAndDistinct() {
        for (language, previous, game) in [("zh-Hans", "9 球", "追分"), ("zh-Hant", "九號球", "追分"), ("en", "9-Ball", "Zhuifen")] {
            let app = launch(language, ["-v53.authenticatedProfileFixture", "-profile.fixtureBasics"])
            defer { app.terminate() }
            openProfile(app, language)
            let header = app.buttons["profile.accountHeader"]
            XCTAssertTrue(header.waitForExistence(timeout: 10))
            header.tap()
            let current = app.staticTexts["personalInfo.currentSport"]
            XCTAssertTrue(current.waitForExistence(timeout: 10))
            XCTAssertTrue(current.label.contains(previous))
            let option = app.buttons[game].firstMatch
            for _ in 0..<4 where !option.isHittable { app.swipeUp() }
            XCTAssertTrue(option.isHittable)
            XCTAssertFalse(option.isSelected)
            capture(app, "legacy-sport-" + language)
        }
    }

    func testFirstProfileBackAndSkip() {
        for (language, skip, back) in [("zh-Hans", "跳过", "返回"), ("zh-Hant", "略過", "返回"), ("en", "Skip", "Back")] {
            let app = launch(language, ["-syncRepair.loginSheet", "-firstRun.fixture=\(UUID().uuidString)"])
            defer { app.terminate() }
            XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 20))
            let skipTour = app.buttons["onboarding.skip"]
            XCTAssertGreaterThanOrEqual(skipTour.frame.height, 44)
            skipTour.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).tap()
            let sport = app.buttons["firstRun.sport.zhuifen"]
            XCTAssertTrue(sport.waitForExistence(timeout: 8))
            XCTAssertEqual(app.buttons["firstRun.skip"].label, skip)
            capture(app, "first-sport-" + language)
            sport.tap()
            XCTAssertTrue(app.buttons["firstRun.years.oneToThree"].waitForExistence(timeout: 8))
            let previous = app.buttons["firstRun.back"]
            XCTAssertEqual(previous.label, back)
            capture(app, "first-years-" + language)
            previous.tap()
            XCTAssertTrue(sport.waitForExistence(timeout: 8))
            for next in ["years.oneToThree", "gender.male", "ageBand.25-34"] {
                let skipStep = app.buttons["firstRun.skip"]
                XCTAssertGreaterThanOrEqual(skipStep.frame.width, 44)
                XCTAssertGreaterThanOrEqual(skipStep.frame.height, 44)
                skipStep.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)).tap()
                XCTAssertTrue(app.buttons["firstRun." + next].waitForExistence(timeout: 8))
            }
            capture(app, "first-age-" + language)
            app.buttons["firstRun.start"].tap()
            let guest = app.buttons["login.anonymous"]
            XCTAssertTrue(guest.waitForExistence(timeout: 12))
            guest.tap()
            XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 30))
        }
    }
}

extension AccountLanguageUITests {
    // Use the current frames for every tap. Enabling the next-reminder section may move the grid.
    private func tapGoalEdge(_ app: XCUIApplication, first: XCUIElement, second: XCUIElement,
                             horizontal: Bool, tapFirst: Bool) {
        revealBindingRow(first, in: app)
        revealBindingRow(second, in: app)
        let a = first.frame, b = second.frame
        for button in [first, second] {
            XCTAssertTrue(button.isEnabled && button.isHittable)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(button.frame))
            XCTAssertGreaterThanOrEqual(button.frame.width + 1e-9, 44)
            XCTAssertGreaterThanOrEqual(button.frame.height + 1e-9, 44)
        }
        if horizontal {
            XCTAssertLessThanOrEqual(a.maxX, b.minX)
            XCTAssertEqual(a.midY, b.midY, accuracy: 1)
        } else {
            XCTAssertLessThanOrEqual(a.maxY, b.minY)
            XCTAssertEqual(a.midX, b.midX, accuracy: 1)
        }
        let edge: CGFloat = tapFirst ? 1 : 0
        let inset: CGFloat = tapFirst ? -2 : 2
        let target = tapFirst ? first : second
        target.coordinate(withNormalizedOffset: .init(dx: horizontal ? edge : 0.5, dy: horizontal ? 0.5 : edge))
            .withOffset(.init(dx: horizontal ? inset : 0, dy: horizontal ? 0 : inset)).tap()
    }

    private func checkGoalSelection(_ app: XCUIApplication, prefix: String, selected: [Int]) {
        let rows = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", prefix))
        XCTAssertEqual(rows.count, 7)
        let chosen = rows.matching(NSPredicate(format: "selected == YES")).allElementsBoundByIndex
        XCTAssertEqual(chosen.map { $0.identifier }.sorted(), selected.map { prefix + String($0) }.sorted())
    }

    #if DEBUG
    func testWeeklyGoalFailureRollsBackAndStaysOutOfPersonalInfo() {
        for (code, title, failed, message, dismiss, info) in [
            ("zh-Hans", "训练目标", "保存失败", "当前未联网，请连接网络后重试。", "知道了", "个人信息"),
            ("zh-Hant", "訓練目標", "儲存失敗", "目前沒有網路連線，請連上網路後再試。", "知道了", "個人資料"),
            ("en", "Practice goals", "Couldn’t save", "You’re offline. Connect to the internet and try again.", "OK", "Personal info")
        ] {
            // Keep the fixture authenticated. The offline-account flag bypasses the update request.
            // APIClient rejects this identity fixture locally before transport on every attempt.
            let app = launch(code, ["-v53.authenticatedProfileFixture"],
                             environment: ["CUEPHYS_ACCOUNT_FIXTURE_ID": "goal-failure-" + UUID().uuidString])
            defer { app.terminate() }
            openProfile(app, code)
            let header = app.buttons["profile.accountHeader"]
            XCTAssertTrue(header.waitForExistence(timeout: 10))
            let goal = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
            revealBindingRow(goal, in: app)
            goal.tap()
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 8))
            let two = app.buttons["trainingGoal.days.2"]
            revealBindingRow(two, in: app)
            checkGoalSelection(app, prefix: "trainingGoal.days.", selected: [4])
            for attempt in 1...2 {
                XCTAssertTrue(two.isEnabled && two.isHittable)
                two.tap()
                let alert = app.alerts[failed].firstMatch
                XCTAssertTrue(alert.waitForExistence(timeout: 8))
                capture(app, "goals-failure-" + String(attempt) + "-" + code)
                // Native alerts can omit the SwiftUI identifier. Always require the complete message.
                XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label == %@", message)).firstMatch.exists)
                let close = alert.buttons[dismiss].firstMatch
                XCTAssertTrue(close.isHittable)
                close.tap()
                XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
                XCTAssertTrue(bar.exists)
                checkGoalSelection(app, prefix: "trainingGoal.days.", selected: [4])
                XCTAssertFalse(two.isSelected)
            }
            capture(app, "goals-rollback-" + code)
            let back = bar.buttons.firstMatch
            XCTAssertTrue(back.isHittable)
            back.tap()
            revealBindingRow(header, in: app)
            header.tap()
            XCTAssertTrue(app.navigationBars[info].waitForExistence(timeout: 10))
            let name = app.buttons["personalInfo.displayNameButton"]
            XCTAssertTrue(name.waitForExistence(timeout: 8))
            let stale = app.alerts.firstMatch.waitForExistence(timeout: 2)
            capture(app, "goals-personal-" + code)
            XCTAssertFalse(stale)
            XCTAssertFalse(app.staticTexts["personalInfo.error"].exists)
            XCTAssertTrue(name.isHittable)
        }
    }
    #endif

    func testWeeklyGoalAndReminderDraftInAllLanguages() {
        for (code, title, one, seven, reminders, monday, sunday, save) in [
            ("zh-Hans", "训练目标", "1 天", "7 天", "训练提醒", "周一", "周日", "保存"),
            ("zh-Hant", "訓練目標", "1 天", "7 天", "訓練提醒", "週一", "週日", "儲存"),
            ("en", "Practice goals", "1 day", "7 days", "Training reminders", "Mon", "Sun", "Save")
        ] {
            // Profile goals persist by owner even with an in-memory training store.
            let app = launch(code, ["-v53.authenticatedProfileFixture", "-profile.fixtureOffline", "-reminderEnabled", "NO"],
                             environment: ["CUEPHYS_ACCOUNT_FIXTURE_ID": "goal-edges-" + UUID().uuidString])
            defer { app.terminate() }
            openProfile(app, code)
            let goal = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", title)).firstMatch
            revealBindingRow(goal, in: app)
            goal.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            let first = app.buttons["trainingGoal.days.1"]
            XCTAssertTrue(first.waitForExistence(timeout: 8))
            XCTAssertTrue(first.label.contains(one))
            capture(app, "goals-start-" + code)
            let goalPrefix = "trainingGoal.days."
            checkGoalSelection(app, prefix: goalPrefix, selected: [4])
            let second = app.buttons[goalPrefix + "2"]
            for number in [1, 2, 1] {
                tapGoalEdge(app, first: first, second: second, horizontal: false, tapFirst: number == 1)
                checkGoalSelection(app, prefix: goalPrefix, selected: [number])
                if number == 2 { capture(app, "goals-edge-" + code) }
            }
            let original = app.buttons[goalPrefix + "4"]
            revealBindingRow(original, in: app)
            original.tap()
            checkGoalSelection(app, prefix: goalPrefix, selected: [4])
            let link = app.buttons["trainingGoal.reminder"]
            revealBindingRow(link, in: app)
            XCTAssertTrue(app.buttons["trainingGoal.days.7"].label.contains(seven))
            capture(app, "goals-end-" + code)
            link.tap()
            XCTAssertTrue(app.navigationBars[reminders].waitForExistence(timeout: 8))
            let toggle = app.switches["trainingReminder.enabled"]
            XCTAssertEqual(toggle.value as? String, "0")
            capture(app, "reminders-disabled-" + code)
            toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5)).withOffset(.init(dx: -25, dy: 0)).tap()
            XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 5))
            let done = app.navigationBars.buttons[save].firstMatch
            XCTAssertTrue(done.waitForExistence(timeout: 5))
            for number in 1...7 {
                let day = app.buttons["trainingReminder.weekday." + String(number)]
                revealBindingRow(day, in: app)
                if day.isSelected { day.tap() }
            }
            XCTAssertFalse(done.isEnabled)
            capture(app, "reminders-no-day-" + code)
            let weekdayPrefix = "trainingReminder.weekday."
            let mon = app.buttons[weekdayPrefix + "2"]
            let tue = app.buttons[weekdayPrefix + "3"]
            checkGoalSelection(app, prefix: weekdayPrefix, selected: [])
            let steps: [(Bool, [Int])] = [(true, [2]), (false, [2, 3]), (true, [3]), (false, [])]
            for (tapMonday, expected) in steps {
                tapGoalEdge(app, first: mon, second: tue, horizontal: true, tapFirst: tapMonday)
                checkGoalSelection(app, prefix: weekdayPrefix, selected: expected)
                XCTAssertEqual(done.isEnabled, !expected.isEmpty)
                if expected == [3] { capture(app, "reminders-edge-" + code) }
            }
            for (number, label) in [(1, sunday), (2, monday)] {
                let day = app.buttons["trainingReminder.weekday." + String(number)]
                XCTAssertEqual(day.label, label)
                day.tap()
                XCTAssertTrue(day.isSelected)
            }
            XCTAssertTrue(done.isEnabled)
            let next = app.staticTexts["trainingReminder.next"]
            for _ in 0..<3 where !next.isHittable { app.swipeUp() }
            XCTAssertTrue(next.exists)
            XCTAssertEqual(app.staticTexts["trainingReminder.days"].label, monday + (code == "en" ? ", " : "、") + sunday)
            capture(app, "reminders-next-" + code)
            // Discard the draft without requesting permission or scheduling a notification.
            let back = app.navigationBars[reminders].buttons.firstMatch
            guard back.isHittable, back.label != save, back.frame.maxX < done.frame.minX else {
                return XCTFail("Expected a separate back button before discarding the draft")
            }
            back.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            revealBindingRow(link, in: app)
            link.tap()
            XCTAssertEqual(toggle.value as? String, "0")
        }
    }
}
#endif
