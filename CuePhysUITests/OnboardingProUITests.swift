import XCTest
import StoreKitTest

final class OnboardingProUITests: XCTestCase {

    @MainActor
    func testNativeIntroStyleSwitchingAndReference() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-intro.styles", "-v50.inMemoryStore"]
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        let viewport = app.descendants(matching: .any)["introLab.nativeViewport"]
        XCTAssertTrue(viewport.waitForExistence(timeout: 30))
        XCTAssertTrue(NSPredicate(format: "value BEGINSWITH 'ready;'").evaluate(with: viewport))
        let identity = try XCTUnwrap(viewport.value as? String)
        let menu = app.buttons["introLab.styles"]
        for orientation in (UIDevice.current.userInterfaceIdiom == .pad ? [UIDeviceOrientation.portrait, .landscapeLeft] : [.portrait]) {
            XCUIDevice.shared.orientation = orientation
            for style in ["minimal", "precision", "cinematic", "editorial", "training", "reference"] {
                menu.tap()
                let option = app.buttons["introLab.style.\(style)"]
                XCTAssertTrue(option.waitForExistence(timeout: 5))
                option.tap()
                XCTAssertTrue(app.staticTexts["introLab.title"].waitForExistence(timeout: 5))
                XCTAssertEqual(menu.value as? String, style)
                XCTAssertEqual(viewport.value as? String, identity, "Switching must preserve the same scene and SCNView")
                XCTAssertTrue(app.buttons["introLab.continue"].isHittable)
                if style != "reference", app.frame.height >= 800 {
                    XCTAssertLessThanOrEqual(app.staticTexts["introLab.explanation"].frame.maxY, app.buttons["introLab.continue"].frame.minY - 24, "Copy must fit above the fixed footer")
                }
                try introLabCapture("\(orientation == .portrait ? "portrait" : "landscape")-\(style)", app: app)
            }
        }
        app.buttons["introLab.continue"].tap()
        XCTAssertTrue(app.buttons["introLab.return"].waitForExistence(timeout: 5))
        app.buttons["introLab.return"].tap()
        menu.tap()
        app.buttons["introLab.original"].tap()
        XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 6))
        app.buttons["onboarding.skip"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertEqual(viewport.value as? String, identity)
        app.buttons["introLab.skip"].tap()
        XCTAssertTrue(app.buttons["introLab.return"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testNativeIntroAccessibilityText() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-intro.styles", "-v50.inMemoryStore", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["introLab.styles"].waitForExistence(timeout: 30))
        for style in ["minimal", "precision", "cinematic", "editorial", "training"] {
            app.buttons["introLab.styles"].tap()
            app.buttons["introLab.style.\(style)"].tap()
            XCTAssertTrue(app.staticTexts["introLab.title"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["introLab.continue"].isHittable)
            try introLabCapture("large-text-\(style)", app: app)
            let scroll = app.scrollViews.firstMatch
            for _ in 0..<3 { scroll.swipeUp() }
            try introLabCapture("large-text-\(style)-scrolled", app: app)
            for _ in 0..<3 { scroll.swipeDown() }
        }
    }

    @MainActor
    private func introLabCapture(_ name: String, app: XCUIApplication) throws {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
        let env = ProcessInfo.processInfo.environment
        guard let path = env["V50_SHOT_DIR"] ?? env["TEST_RUNNER_V50_SHOT_DIR"] else { return }
        let dir = URL(fileURLWithPath: path)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(to: dir.appendingPathComponent(name + ".png"))
        let elements = ["title": app.staticTexts["introLab.title"], "button": app.buttons["introLab.continue"], "scene": app.descendants(matching: .any)["introLab.nativeViewport"]]
        let frames = elements.mapValues { e in ["x": e.frame.minX, "y": e.frame.minY, "width": e.frame.width, "height": e.frame.height] }
        try JSONSerialization.data(withJSONObject: frames, options: [.prettyPrinted, .sortedKeys]).write(to: dir.appendingPathComponent(name + "-frames.json"))
    }

    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor
    func testFirstRunProfileSavePreservesExistingGuestAndReturnsToPersonalInfo() {
        let fixture = "-firstRun.fixture=\(UUID().uuidString)"
        let app = XCUIApplication.launchClean(extraArgs: [fixture, "-auth.deviceGuestID", UUID().uuidString, "-v50.inMemoryStore", "-syncRepair.loginSheet"])
        XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 15))
        app.buttons["onboarding.skip"].tap()
        for id in ["chinese8", "zhuifen", "both", "other"] {
            XCTAssertTrue(app.buttons["firstRun.sport.\(id)"].exists)
        }
        capture("r6-profile-sport")
        app.buttons["firstRun.sport.zhuifen"].tap()
        XCTAssertTrue(app.buttons["firstRun.years.oneToThree"].waitForExistence(timeout: 5))
        capture("r6-profile-years")
        app.buttons["firstRun.back"].tap()
        XCTAssertTrue(app.buttons["firstRun.sport.zhuifen"].waitForExistence(timeout: 5))
        app.buttons["firstRun.sport.zhuifen"].tap()
        app.buttons["firstRun.years.oneToThree"].tap()
        XCTAssertTrue(app.buttons["firstRun.gender.male"].waitForExistence(timeout: 5))
        capture("r6-profile-gender")
        app.buttons["firstRun.gender.male"].tap()
        let band = app.buttons["firstRun.ageBand.25-34"]
        XCTAssertTrue(band.waitForExistence(timeout: 5))
        band.tap()
        XCTAssertTrue(band.isSelected)
        let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        screen.name = "CuePhys-Age-Band"
        screen.lifetime = .keepAlways
        add(screen)
        app.buttons["firstRun.start"].tap()
        app.alerts["确认年龄范围"].buttons["确认"].tap()
        // iPad exposes top navigation without a TabBar; verify the destination's content.
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        capture("r6-real-home")
        app.switchTab(.profile)
        app.buttons["profile.login"].tap()
        app.buttons["通过 Apple 登录"].tap()
        XCTAssertTrue(app.alerts["开启训练数据云同步？"].waitForExistence(timeout: 8))
        app.alerts["开启训练数据云同步？"].buttons["仅保存在本机"].tap()
        app.terminate(); app.launch()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["onboarding.skip"].exists)
        app.terminate()
    }

    @MainActor
    func testAgeBandListAndLastOptionAtDefaultSize() {
        let previousOrientation = XCUIDevice.shared.orientation
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: ["-firstRun.fixture=\(UUID().uuidString)", "-v50.inMemoryStore"])
        defer {
            app.terminate()
            XCUIDevice.shared.orientation = previousOrientation
        }
        let skip = app.buttons["onboarding.skip"]
        XCTAssertTrue(skip.waitForExistence(timeout: 15))
        skip.tap()
        for _ in 0..<3 { app.buttons["firstRun.skip"].tap() }
        let rows = ["under14", "14-17", "18-24", "25-34", "35-44", "45-54", "55+"]
            .map { app.buttons["firstRun.ageBand.\($0)"] }
        XCTAssertTrue(rows[0].waitForExistence(timeout: 5))
        func capturePage(_ name: String) {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        capturePage("AgeList-entry")
        let scroll = app.scrollViews.containing(.button, identifier: "firstRun.ageBand.under14").firstMatch
        let start = app.buttons["firstRun.start"]
        XCTAssertTrue(start.isHittable)
        for (upper, lower) in zip(rows, rows.dropFirst()) {
            XCTAssertEqual(upper.frame.minX, lower.frame.minX, accuracy: 1)
            XCTAssertGreaterThanOrEqual(lower.frame.minY, upper.frame.maxY)
        }
        let last = rows[6]
        for _ in 0..<4 {
            if scroll.frame.contains(last.frame), last.isHittable { break }
            scroll.swipeUp()
        }
        XCTAssertTrue(scroll.frame.contains(last.frame))
        XCTAssertLessThanOrEqual(last.frame.maxY, start.frame.minY)
        last.tap()
        XCTAssertTrue(last.isSelected)
        capturePage("AgeList-last-selected")
        start.tap()
        app.alerts["确认年龄范围"].buttons["确认"].tap()
        XCTAssertTrue(app.buttons["login.anonymous"].waitForExistence(timeout: 8))
        app.buttons["login.anonymous"].tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
    }

    @MainActor
    func testFirstRunSkipResumeAndLargeText() {
        let fixture = "-firstRun.fixture=\(UUID().uuidString)"
        let app = XCUIApplication.launchClean(extraArgs: [fixture, "-v50.inMemoryStore",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 15))
        app.buttons["onboarding.skip"].tap()
        XCTAssertTrue(app.buttons["firstRun.sport.other"].waitForExistence(timeout: 5))
        app.terminate(); app.launch()
        XCTAssertTrue(app.buttons["firstRun.sport.other"].waitForExistence(timeout: 15))
        for _ in 0..<4 { app.buttons["firstRun.skip"].tap() }
        XCTAssertTrue(app.buttons["login.anonymous"].waitForExistence(timeout: 8))
        for _ in 0..<4 where !app.buttons["login.anonymous"].isHittable { app.swipeUp() }
        app.buttons["login.anonymous"].tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        app.terminate()
    }

    @MainActor
    func testProfileBrandPresentationAndDismissal() {
        defer { XCUIDevice.shared.orientation = .portrait }
        for active in [false, true] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-v54.forceLight"
            ] + (active ? ["-forcePremium"] : []))
            defer { app.terminate() }
            app.switchTab(.profile)
            let entry = app.buttons["profile.subscription"]
            reveal(entry, in: app)
            entry.tap()
            XCTAssertTrue(app.buttons["subscription.catalog.plans"].waitForExistence(timeout: 12))
            let purchase = app.buttons["subscription.purchase"]
            if active {
                XCTAssertFalse(purchase.exists)
                XCTAssertTrue(app.staticTexts["已解锁 Pro"].exists)
                capture("profile-status")
                app.navigationBars.buttons.element(boundBy: 0).tap()
            } else {
                XCTAssertTrue(purchase.isHittable)
                if min(app.frame.width, app.frame.height) >= 700 {
                    XCUIDevice.shared.orientation = .landscapeLeft
                    Thread.sleep(forTimeInterval: 1)
                    XCTAssertGreaterThan(purchase.frame.midX, app.frame.midX)
                }
                capture("profile-offer")
                app.buttons["subscription.close"].tap()
            }
            XCTAssertTrue(entry.waitForExistence(timeout: 8))
            XCTAssertTrue(entry.isHittable)
        }
    }

    @MainActor
    func testBrandEntryAndOffer() throws {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let session = try storeSession()
        defer { session.clearTransactions() }
        let app = XCUIApplication.launchClean(extraArgs: ["-subscription.preview", "-v50.inMemoryStore"])
        defer { app.terminate() }
        let product = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
        // Artwork and the catalogue must remain available even when StoreKit is offline.
        let retry = app.buttons["subscription.retry"]
        let offered = product.waitForExistence(timeout: 4)
        if !offered {
            XCTAssertTrue(retry.waitForExistence(timeout: 8))
            XCTAssertTrue(app.buttons["subscription.purchase"].label.contains("重新加载"))
        }
        let purchase = app.buttons["subscription.purchase"]
        XCTAssertTrue(purchase.isHittable)
        let isPad = min(app.frame.width, app.frame.height) >= 700
        if isPad {
            XCUIDevice.shared.orientation = .landscapeRight
            Thread.sleep(forTimeInterval: 0.7)
            XCUIDevice.shared.orientation = .portrait
            Thread.sleep(forTimeInterval: 1.0)
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 3))
            XCTAssertLessThan(app.frame.width, app.frame.height)
        }
        capture("offer-portrait")
        if isPad {
            XCUIDevice.shared.orientation = .landscapeLeft
            Thread.sleep(forTimeInterval: 1.0)
            XCTAssertTrue(purchase.isHittable)
            XCTAssertGreaterThan(app.frame.width, app.frame.height)
            capture("offer-landscape")
        }
        for (id, number) in [("plans", "9"), ("drills", "30"), ("tools", "8")] {
            let row = app.buttons["subscription.catalog.\(id)"]
            XCTAssertTrue(row.waitForExistence(timeout: 6))
            XCTAssertTrue(row.label.contains(number), row.label)
            row.tap()
            let done = app.buttons["subscription.catalog.done"]
            XCTAssertTrue(done.waitForExistence(timeout: 6))
            capture("catalog-\(id)")
            done.tap()
        }
        XCTAssertTrue(purchase.isHittable)
        app.terminate()
        let tour = XCUIApplication.launchClean(extraArgs: ["-intro.preview", "-v50.inMemoryStore"])
        defer { tour.terminate() }
        let playback = tour.buttons["onboarding.playback"]
        XCTAssertTrue(playback.waitForExistence(timeout: 12))
        playback.tap()
        capture("tour-held")
        playback.tap()
        tour.buttons["onboarding.continue"].tap()
        XCTAssertTrue(tour.staticTexts["onboarding.title.1"].waitForExistence(timeout: 5))
        XCUIDevice.shared.orientation = .portrait
        if isPad { Thread.sleep(forTimeInterval: 1.0) }
        XCTAssertTrue(tour.buttons["onboarding.continue"].isHittable)
        XCTAssertLessThan(tour.frame.width, tour.frame.height)
        capture("tour-return-portrait")
    }

    @MainActor
    func testTourPresentation() {
        let app = XCUIApplication.launchClean(extraArgs: ["-intro.preview", "-v54.forceLight", "-v50.inMemoryStore"])
        XCTAssertTrue(app.buttons["onboarding.playback"].waitForExistence(timeout: 8))
        for index in 0..<6 {
            XCTAssertTrue(app.staticTexts["onboarding.title.\(index)"].waitForExistence(timeout: 8))
            let art = app.descendants(matching: .any)["onboarding.image.\(index)"].firstMatch
            XCTAssertTrue(art.exists)
            XCTAssertTrue(app.buttons["onboarding.continue"].isHittable)
            XCTAssertLessThanOrEqual(art.frame.maxX, app.frame.maxX + 1)
            XCTAssertGreaterThanOrEqual(art.frame.minX, app.frame.minX - 1)
            if index == 4 {
                let angle = app.buttons["onboarding.angle"]
                XCTAssertTrue(angle.isHittable)
                angle.tap()
                XCTAssertEqual(angle.label, "跟拍")
                capture("tour-overhead")
                angle.tap()
            }
            capture("tour-intro-\(index)")
            if index < 5 { app.buttons["onboarding.continue"].tap() }
        }
        app.buttons["onboarding.back"].tap()
        XCTAssertTrue(app.staticTexts["onboarding.title.4"].waitForExistence(timeout: 5))
        app.terminate()
    }

    @MainActor
    func testButtonAndSwipePagingThenGuestTraining() {
        let fixture = "-firstRun.fixture=\(UUID().uuidString)"
        let app = XCUIApplication.launchClean(extraArgs: [fixture, "-auth.deviceGuestID", UUID().uuidString,
            "-v50.inMemoryStore"])
        defer { app.terminate() }
        XCTAssertTrue(app.staticTexts["onboarding.title.0"].waitForExistence(timeout: 15))
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["onboarding.title.1"].waitForExistence(timeout: 5))
        app.swipeRight()
        XCTAssertTrue(app.staticTexts["onboarding.title.0"].waitForExistence(timeout: 5))
        app.swipeRight()
        XCTAssertTrue(app.staticTexts["onboarding.title.0"].exists, "First page must not go before the beginning")
        app.buttons["onboarding.continue"].tap()
        XCTAssertTrue(app.staticTexts["onboarding.title.1"].waitForExistence(timeout: 5))
        capture("button-page-forward")
        app.buttons["onboarding.back"].tap()
        XCTAssertTrue(app.staticTexts["onboarding.title.0"].waitForExistence(timeout: 5))
        app.buttons["onboarding.skip"].tap()
        XCTAssertTrue(app.buttons["firstRun.sport.other"].waitForExistence(timeout: 5))
        app.swipeLeft()
        XCTAssertTrue(app.buttons["firstRun.years.oneToThree"].waitForExistence(timeout: 5))
        app.swipeRight()
        XCTAssertTrue(app.buttons["firstRun.sport.other"].waitForExistence(timeout: 5))
        capture("swipe-profile-back-arrow")
        app.swipeUp()
        app.buttons["firstRun.sport.other"].tap()
        app.buttons["firstRun.years.oneToThree"].tap()
        app.buttons["firstRun.gender.female"].tap()
        app.buttons["firstRun.ageBand.under14"].tap()
        app.buttons["firstRun.start"].tap()
        app.alerts["确认年龄范围"].buttons["确认"].tap()
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.datePickers["firstRun.birthday"].exists)
    }

    @MainActor
    func testDetailedBenefitsReachBankWithoutExpanding() {
        let app = XCUIApplication()
        app.launchArguments = ["-subscription.preview", "-v50.inMemoryStore", "-AppleLanguages", "(zh-Hans)"]
        app.launch()
        let scroll = app.scrollViews["subscription.scroll"]
        XCTAssertTrue(scroll.waitForExistence(timeout: 12))
        let aiming = scroll.descendants(matching: .any).matching(identifier: "subscription.feature.aiming").firstMatch
        revealProElement(aiming, in: app)
        XCTAssertTrue(aiming.label.contains("角度练习") && aiming.label.contains("准度练习") && aiming.label.contains("PRO"))
        let practiceTerms = app.staticTexts["subscription.practiceTerms"]
        XCTAssertTrue(practiceTerms.label.contains("5") && practiceTerms.label.contains("1") && practiceTerms.label.contains("2D"))
        capture("detailed-pro-benefits")
        let bank = scroll.descendants(matching: .any).matching(identifier: "subscription.feature.bank").firstMatch
        revealProElement(bank, in: app)
        XCTAssertTrue(bank.label.hasPrefix("翻袋") && bank.label.contains("目标球"))
    }

    @MainActor
    func testProBrandPremiumFeatures() async throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        for appearance in ["-v54.forceLight", "-v54.forceDark"] {
            let app = XCUIApplication.launchClean(extraArgs: [appearance, "-v50.inMemoryStore"])
            defer { app.terminate() }
            app.switchTab(.profile)
            let entry = app.buttons["profile.subscription"]
            reveal(entry, in: app)
            entry.tap()
            XCTAssertTrue(app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"].waitForExistence(timeout: 15))
            XCTAssertTrue(app.staticTexts["解锁 CuePhys Pro"].exists)
            capture("brand-purchase-\(appearance)-top")
            verifyBrandFeatures(in: app, scrollID: "subscription.scroll", unlocked: false,
                                prefix: "brand-purchase-\(appearance)")
            app.terminate()
        }
        _ = try await session.buyProduct(identifier: "com.youbilliards.cuephys.premium.lifetime", options: [.appAccountToken(profileFixturePurchaseToken)])
        XCUIApplication().terminate() // StoreKitTest may launch the app without our route/identity arguments.
        let app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-v54.forceLight"])
        defer { app.terminate() }
        app.switchTab(.profile)
        let membership = app.buttons["profile.subscription"]
        reveal(membership, in: app)
        membership.tap()
        XCTAssertTrue(app.staticTexts["已解锁 Pro"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["永久有效"].exists)
        XCTAssertFalse(app.buttons["管理订阅"].exists)
        XCTAssertFalse(app.buttons["subscription.upgradeLifetime"].exists)
        capture("brand-status-top")
        verifyBrandFeatures(in: app, scrollID: "subscription.statusScroll", unlocked: true,
                            prefix: "brand-status")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(membership.waitForExistence(timeout: 6))
        capture("brand-status-return-profile")
    }

    @MainActor
    private func verifyBrandFeatures(in app: XCUIApplication, scrollID: String, unlocked: Bool, prefix: String) {
        let scroll = app.scrollViews.matching(NSPredicate(format: "identifier == %@", scrollID)).firstMatch
        let ids = ["daily", "plans", "drills", "aiming", "atlases", "position", "positionPractice", "snake", "photo", "bank", "advancedPractice", "history", "statistics"]
        for (index, id) in ids.enumerated() {
            // Match only the explicit identifier inside this scroll view. The string
            // subscript also asks iOS 17 AX for label/placeholder aliases across
            // the whole app, which can flood the injected XCTest diagnostics.
            let row = scroll.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", "subscription.feature.\(id)"))
                .firstMatch
            revealProElement(row, in: app, scrollID: scrollID)
            XCTAssertTrue(row.exists, id)
            XCTAssertTrue(row.isHittable, id)
            let rowFrame = row.frame
            let scrollFrame = scroll.frame
            let label = row.label
            XCTAssertGreaterThanOrEqual(rowFrame.minX, scrollFrame.minX, id)
            XCTAssertLessThanOrEqual(rowFrame.maxX, scrollFrame.maxX, id)
            XCTAssertTrue(label.contains(unlocked ? "PRO · 已解锁" : "PRO"), label)
            if id == "aiming" { XCTAssertTrue(label.contains("角度练习") && label.contains("瞄准点练习") && label.contains("准度练习"), label) }
            if id == "position" { XCTAssertTrue(label.contains("走位求解") && label.contains("打一走二想三"), label) }
            if id == "bank" { XCTAssertTrue(label.contains("翻袋") && label.contains("颗星解球"), label) }
            if id == "history" { XCTAssertTrue(label.contains("60"), label) }
            capture("\(prefix)-row-\(index + 1)")
        }
    }

    /// Short, reversible drags avoid skipping a tall card at accessibility sizes.
    @MainActor
    private func revealProElement(_ element: XCUIElement, in app: XCUIApplication,
                                  scrollID: String = "subscription.scroll",
                                  including message: XCUIElement? = nil) {
        let scroll = app.scrollViews.matching(NSPredicate(format: "identifier == %@", scrollID)).firstMatch
        for _ in 0..<80 {
            let top = scroll.frame.minY + (scrollID == "subscription.scroll" && scroll.frame.width == app.frame.width ? 60 : 8)
            let purchase = app.buttons.matching(NSPredicate(format: "identifier == %@", "subscription.purchase")).firstMatch
            let bottom = (purchase.exists ? purchase.frame.minY : scroll.frame.maxY) - 8
            // Center the whole failure notice with its action. Centering only
            // the button can scroll the first lines under the header at AX5.
            var frame = element.frame
            if let message, message.exists {
                frame = frame.union(message.frame)
            }
            if element.exists && element.isHittable && frame.minY >= top && frame.maxY <= bottom { return }
            // safeAreaInset overlays part of the UIScrollView's accessibility frame.
            // Keep gestures inside the visible body, especially when the CTA wraps.
            let height = bottom - top
            let offset = element.exists && !frame.isEmpty ? frame.midY - (top + bottom) / 2 : height / 3
            let distance = min(max(offset, -height * 0.6), height * 0.6)
            let start: CGFloat = distance >= 0 ? 0.8 : 0.2
            let origin = scroll.coordinate(withNormalizedOffset: .zero)
            let startY = top - scroll.frame.minY + start * height
            origin.withOffset(CGVector(dx: scroll.frame.width / 2, dy: startY))
                .press(forDuration: 0.05,
                       thenDragTo: origin.withOffset(CGVector(dx: scroll.frame.width / 2, dy: startY - distance)),
                       withVelocity: .slow, thenHoldForDuration: 0.1)
        }
        XCTFail("Pro element never became fully visible: \(element.identifier), frame: \(element.frame)")
    }

    @MainActor
    func testProPresentation() throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        for appearance in ["-v54.forceLight", "-v54.forceDark"] {
            let pro = XCUIApplication.launchClean(extraArgs: ["-subscription.preview", appearance, "-v50.inMemoryStore"])
            let lifetime = pro.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
            XCTAssertTrue(lifetime.waitForExistence(timeout: 12))
            XCTAssertFalse(pro.buttons["subscription.product.com.youbilliards.cuephys.premium.monthly"].exists)
            XCTAssertFalse(pro.buttons["subscription.product.com.youbilliards.cuephys.premium.yearly"].exists)
            revealProElement(lifetime, in: pro)
            lifetime.tap()
            XCTAssertTrue(lifetime.isSelected)
            XCTAssertTrue(pro.buttons["subscription.purchase"].label.contains("一次性"))
            capture("\(appearance)-pro-plans")
            // The guest's chosen product survives entering and cancelling login.
            pro.buttons["subscription.purchase"].tap()
            let cancelLogin = pro.buttons["login.anonymous"]
            XCTAssertTrue(cancelLogin.waitForExistence(timeout: 6))
            cancelLogin.tap()
            XCTAssertTrue(lifetime.waitForExistence(timeout: 6))
            XCTAssertTrue(lifetime.isSelected)
            pro.terminate()
        }
    }

    @MainActor
    func testProfileOmitsOptionalTourAndPreservesAccount() {
        let app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore"])
        app.switchTab(.profile)
        let identity = app.descendants(matching: .any)["profile.accountHeader"].firstMatch
        XCTAssertTrue(identity.waitForExistence(timeout: 6))
        let originalIdentity = identity.label
        let entry = app.buttons["profile.dataManagement"]
        reveal(entry, in: app)
        XCTAssertFalse(app.buttons["profile.onboarding"].exists)
        entry.tap()
        XCTAssertTrue(app.navigationBars["数据管理"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        for _ in 0..<5 where !identity.isHittable { app.swipeDown() }
        XCTAssertTrue(identity.isHittable)
        XCTAssertEqual(identity.label, originalIdentity)
        app.terminate()
    }

    @MainActor
    func testCancelLocalLifetimePaymentSheetLeavesAccountFree() throws {
        let session = try storeSession()
        defer { session.clearTransactions(); session.resetToDefaultState() }
        session.disableDialogs = false
        let app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore"])
        app.switchTab(.profile)
        let entry = app.buttons["profile.subscription"]
        reveal(entry, in: app)
        entry.tap()
        let purchase = app.buttons["subscription.purchase"]
        let product = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
        XCTAssertTrue(product.waitForExistence(timeout: 12))
        XCTAssertTrue(purchase.label.contains("一次性"))
        purchase.tap()
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        XCTAssertTrue(system.staticTexts["Xcode"].waitForExistence(timeout: 12))
        let close = system.buttons.matching(NSPredicate(format: "label IN %@", ["关闭", "Close"])).firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 6))
        XCTAssertTrue(close.isHittable)
        XCTAssertTrue(system.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "CuePhys Pro")).firstMatch.exists)
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 10))
        let ready = NSPredicate(format: "enabled == true AND hittable == true")
        expectation(for: ready, evaluatedWith: purchase)
        waitForExpectations(timeout: 12)
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 0)
        app.buttons["subscription.close"].tap()
        XCTAssertTrue(entry.waitForExistence(timeout: 8))
        XCTAssertTrue(entry.label.contains("升级 Pro"))
    }

    @MainActor
    func testStoreKitLifetimePurchaseAndRestore() throws {
        let product = "lifetime"
        let session = try storeSession()
        defer { session.clearTransactions() }
        var app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-v51.followSystemAppearance"])
        app.switchTab(.profile)
        let subscription = app.buttons["profile.subscription"]
        reveal(subscription, in: app)
        subscription.tap()
        let selected = app.buttons["subscription.product.com.youbilliards.cuephys.premium.\(product)"]
        XCTAssertTrue(selected.waitForExistence(timeout: 12))
        revealProElement(selected, in: app)
        XCTAssertFalse(app.buttons["subscription.product.com.youbilliards.cuephys.premium.monthly"].exists)
        XCTAssertFalse(app.buttons["subscription.product.com.youbilliards.cuephys.premium.yearly"].exists)
        selected.tap()
        XCTAssertTrue(selected.isSelected)
        XCTAssertTrue(app.buttons["subscription.purchase"].label.contains("一次性"))
        app.buttons["subscription.purchase"].tap()
        let membership = app.buttons["profile.subscription"]
        XCTAssertTrue(membership.waitForExistence(timeout: 12), "Successful StoreKit purchase returns to profile")
        XCTAssertTrue(membership.label.contains("永久有效"))
        membership.tap()
        XCTAssertTrue(app.staticTexts["已解锁 Pro"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["subscription.upgradeLifetime"].exists)
        XCTAssertFalse(app.buttons["管理订阅"].exists)
        XCTAssertFalse(app.buttons["subscription.purchase"].exists)
        XCTAssertEqual(session.allTransactions().filter { $0.productIdentifier == "com.youbilliards.cuephys.premium.\(product)" }.count, 1)
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: ["-subscription.preview", "-v53.authenticatedProfileFixture", "-v50.inMemoryStore"])
        let restore = app.buttons["subscription.restore"]
        XCTAssertTrue(restore.waitForExistence(timeout: 10))
        let enabled = NSPredicate(format: "enabled == true")
        expectation(for: enabled, evaluatedWith: restore)
        waitForExpectations(timeout: 12)
        restore.tap()
        XCTAssertTrue(app.alerts["恢复购买"].waitForExistence(timeout: 12))
        XCTAssertTrue(app.alerts.staticTexts["已恢复购买，Pro 功能已解锁"].exists)
        XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
        capture("storekit-\(product)-restored")
        app.alerts.buttons["确定"].tap()
        app.terminate()
    }

    @MainActor
    func testProLargeTextKeepsPlansLegalStateAndPurchaseReachable() throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        for appearance in ["-v54.forceLight", "-v54.forceDark"] {
            let app = XCUIApplication.launchClean(extraArgs: ["-subscription.preview", appearance,
                "-v50.inMemoryStore", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
            XCTAssertTrue(app.buttons["subscription.close"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.buttons["subscription.restore"].isHittable)
            capture("\(appearance)-pro-large-top")
            let lifetime = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
            revealProElement(lifetime, in: app)
            XCTAssertTrue(lifetime.isHittable)
            lifetime.tap()
            XCTAssertTrue(lifetime.isSelected)
            let purchase = app.buttons.matching(NSPredicate(format: "identifier == %@", "subscription.purchase")).firstMatch
            XCTAssertTrue(purchase.isHittable)
            XCTAssertGreaterThanOrEqual(purchase.frame.minX, app.frame.minX)
            XCTAssertLessThanOrEqual(purchase.frame.maxX, app.frame.maxX)
            capture("\(appearance)-pro-large-plans")
            for group in ["training", "position", "advanced", "records"] {
                let heading = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "subscription.group.\(group)")).firstMatch
                revealProElement(heading, in: app)
                capture("\(appearance)-pro-large-\(group)")
            }
            let terms = app.descendants(matching: .any).matching(identifier: "subscription.terms").firstMatch
            let unpublished = app.staticTexts["法律文件链接待发布"]
            revealProElement(terms.exists ? terms : unpublished, in: app)
            if terms.exists {
                XCTAssertEqual(terms.label, "用户协议")
                XCTAssertTrue(terms.isHittable)
                XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label == '隐私政策'")).firstMatch.isHittable)
            } else {
                // H-09 is still open. This checks the honest fallback's layout,
                // never substitutes for published legal-link acceptance.
                XCTAssertTrue(unpublished.isHittable)
            }
            capture("\(appearance)-pro-large-legal")
            app.terminate()
        }
    }

    @MainActor
    func testFreeDestinationsOpenWithoutPurchase() throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        for route in ["composer", "scene3d", "aim3d"] {
            let app = XCUIApplication.launchClean(extraArgs: ["-forceNonPremium", "-v50.inMemoryStore", "-pro.route=\(route)"])
            XCTAssertTrue(app.descendants(matching: .any)["pro.authorized"].firstMatch.waitForExistence(timeout: 20), route)
            XCTAssertFalse(app.descendants(matching: .any)["pro.locked"].firstMatch.exists, route)
            app.terminate()
        }
    }

    @MainActor
    func testAllProDestinationsLockedWithoutPurchase() throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        let routes = ["separation", "cushion", "snake", "solver", "photo", "three", "bank", "diamond"]
        for route in routes {
            let app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-pro.route=\(route)"])
            XCTAssertTrue(app.descendants(matching: .any)["pro.locked"].firstMatch.waitForExistence(timeout: 12), route)
            XCTAssertFalse(app.descendants(matching: .any)["pro.authorized"].firstMatch.exists, route)
            if route == "separation" { capture("pro-route-free") }
            app.terminate()
        }
    }

    @MainActor
    func testAllProDestinationsOpenAfterPurchase() async throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        let routes = ["separation", "cushion", "snake", "solver", "photo", "three", "bank", "diamond"]
        _ = try await session.buyProduct(identifier: "com.youbilliards.cuephys.premium.monthly", options: [.appAccountToken(profileFixturePurchaseToken)])
        XCUIApplication().terminate() // Relaunch with the explicit test route and account fixture.
        for route in routes {
            let app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-pro.route=\(route)"])
            XCTAssertTrue(app.descendants(matching: .any)["pro.authorized"].firstMatch.waitForExistence(timeout: 20), route)
            XCTAssertFalse(app.descendants(matching: .any)["pro.locked"].firstMatch.exists, route)
            if route == "separation" { capture("pro-route-purchased") }
            app.terminate()
        }
    }

    @MainActor
    func testBankAndDiamondRealEntriesRespectPro() async throws {
        let session = try storeSession()
        defer { session.clearTransactions(); XCUIDevice.shared.orientation = .portrait }
        for purchased in [false, true] {
            if purchased {
                try await session.buyProduct(identifier: "com.youbilliards.cuephys.premium.monthly", options: [.appAccountToken(profileFixturePurchaseToken)])
                XCUIApplication().terminate()
            }
            for title in ["翻袋", "颗星解球"] {
                XCUIDevice.shared.orientation = .portrait
                let app = XCUIApplication.launchClean(extraArgs: ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-v54.forceLight"])
                app.switchTab(.angle)
                app.buttons["angleHomeTab_进阶"].tap()
                let card = app.buttons[title]
                for _ in 0..<5 {
                    if card.exists && card.isHittable { break }
                    app.swipeUp()
                }
                XCTAssertTrue(card.waitForExistence(timeout: 8))
                capture("solver-entry-\(title)-\(purchased ? "paid" : "free")")
                card.tap()
                if purchased {
                    XCTAssertTrue(app.buttons["solver.mode"].waitForExistence(timeout: 20), title)
                    XCTAssertFalse(app.buttons["subscription.close"].exists)
                    XCTAssertFalse(app.descendants(matching: .any)["pro.locked"].firstMatch.exists)
                } else {
                    XCTAssertTrue(app.buttons["subscription.close"].waitForExistence(timeout: 10), title)
                    XCTAssertFalse(app.buttons["solver.mode"].exists)
                    app.buttons["subscription.close"].tap()
                    XCTAssertTrue(card.waitForExistence(timeout: 5))
                    XCTAssertFalse(app.buttons["solver.mode"].exists)
                }
                capture("solver-result-\(title)-\(purchased ? "paid" : "free")")
                app.terminate()
            }
        }
    }

    @MainActor
    func testProRevocationClosesOpenDrillStatisticsAndTool() async throws {
        let session = try storeSession()
        defer { session.clearTransactions(); XCUIDevice.shared.orientation = .portrait }
        for destination in ["drill", "statistics", "tool"] {
            session.clearTransactions()
            try await session.buyProduct(identifier: "com.youbilliards.cuephys.premium.lifetime", options: [.appAccountToken(profileFixturePurchaseToken)])
            XCUIApplication().terminate() // StoreKitTest may launch the app without our route/identity arguments.
            let transaction = try XCTUnwrap(session.allTransactions().first)
            var args = ["-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-v54.forceLight"]
            if destination == "drill" { args.append("-deeplink.drillDetail=drill_c039") }
            if destination == "tool" { args.append("-pro.route=separation") }
            let app = XCUIApplication.launchClean(extraArgs: args)
            defer { app.terminate() }
            if destination == "statistics" {
                app.switchTab(.history)
                let tab = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '统计'")).firstMatch
                XCTAssertTrue(tab.waitForExistence(timeout: 10))
                tab.tap()
            }
            let unlocked = destination == "drill" ? app.buttons["bottomTryoutButton"] : app.descendants(matching: .any)["pro.authorized"].firstMatch
            XCTAssertTrue(unlocked.waitForExistence(timeout: 20), destination)
            capture("revocation-\(destination)-purchased")
            XCUIDevice.shared.press(.home)
            try session.refundTransaction(identifier: transaction.identifier)
            app.activate()
            let locked = destination == "drill" ? app.buttons["unlockProButton"] : app.descendants(matching: .any)["pro.locked"].firstMatch
            XCTAssertTrue(locked.waitForExistence(timeout: 15), destination)
            XCTAssertFalse(unlocked.exists, "Revoked content must leave the accessibility tree: \(destination)")
            if destination != "drill" {
                XCTAssertTrue(app.staticTexts["购买 Pro 或恢复已有的 Apple 购买权益"].exists)
                XCTAssertFalse(app.staticTexts["登录后可购买或恢复已有的 Apple 购买权益"].exists)
            }
            capture("revocation-\(destination)-locked")
            app.terminate()
        }
    }

    @MainActor
    func testProPurchaseRotationAndLargeText() throws {
        let session = try storeSession()
        defer { session.clearTransactions(); XCUIDevice.shared.orientation = .portrait }
        for largeText in [false, true] {
            var args = ["-subscription.preview", "-v54.forceLight", "-v50.inMemoryStore"]
            if largeText { args += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
            let app = XCUIApplication.launchClean(extraArgs: args)
            defer { app.terminate() }
            for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                XCUIDevice.shared.orientation = orientation
                let close = app.buttons["subscription.close"]
                XCTAssertTrue(close.waitForExistence(timeout: 10))
                XCTAssertTrue(close.isHittable)
                XCTAssertTrue(app.buttons["subscription.restore"].isHittable)
                let plan = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
                XCTAssertTrue(plan.waitForExistence(timeout: 15))
                revealProElement(plan, in: app)
                XCTAssertTrue(plan.isHittable)
                plan.tap()
                XCTAssertTrue(plan.isSelected)
                let purchase = app.buttons.matching(NSPredicate(format: "identifier == %@", "subscription.purchase")).firstMatch
                XCTAssertTrue(purchase.isHittable)
                XCTAssertTrue(app.frame.insetBy(dx: -1, dy: -1).contains(purchase.frame))
                capture("purchase-rotation-\(orientation.rawValue)-large-\(largeText)")
            }
            app.terminate()
        }
    }

    /// Layout-only fixture: these assertions never stand in for a StoreKit transaction.
    @MainActor
    func testProStatusReturnAppearanceTransitions() {
        XCUIDevice.shared.orientation = .portrait
        for appearance in ["-v54.forceLight", "-v54.forceDark", "-v51.followSystemAppearance"] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-forcePremium", "-v53.authenticatedProfileFixture", "-v50.inMemoryStore", appearance
            ])
            app.switchTab(.profile)
            let membership = app.buttons["profile.subscription"]
            reveal(membership, in: app)
            capture("return-\(appearance)-profile-before")
            for action in ["button", "cancel-swipe", "swipe"] {
                membership.tap()
                XCTAssertTrue(app.staticTexts["已解锁 Pro"].waitForExistence(timeout: 10))
                capture("return-\(appearance)-\(action)-pro")
                if action == "cancel-swipe" {
                    let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
                    let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.20, dy: 0.5))
                    start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.5)
                    XCTAssertTrue(app.staticTexts["已解锁 Pro"].exists)
                    XCTAssertTrue(app.buttons["恢复购买"].isHittable)
                    capture("return-\(appearance)-cancelled-pro")
                    app.navigationBars.buttons.element(boundBy: 0).tap()
                } else if action == "swipe" {
                    app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.5))
                        .press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)))
                } else {
                    app.navigationBars.buttons.element(boundBy: 0).tap()
                }
                XCTAssertTrue(membership.waitForExistence(timeout: 6))
                XCTAssertTrue(membership.isHittable)
                capture("return-\(appearance)-\(action)-profile-after")
            }
            app.terminate()
        }
    }

    /// Layout-only fixture: these assertions never stand in for a StoreKit transaction.
    @MainActor
    func testProStatusFixtureRotationAndLargeText() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        for largeText in [false, true] {
            var args = ["-forcePremium", "-v53.authenticatedProfileFixture", "-v50.inMemoryStore", "-v54.forceLight"]
            if largeText { args += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
            let app = XCUIApplication.launchClean(extraArgs: args)
            defer { app.terminate() }
            app.switchTab(.profile)
            let membership = app.buttons["profile.subscription"]
            reveal(membership, in: app)
            membership.tap()
            XCTAssertTrue(app.staticTexts["已解锁 Pro"].waitForExistence(timeout: 10))
            for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                XCUIDevice.shared.orientation = orientation
                XCTAssertFalse(app.buttons["管理订阅"].exists)
                let restore = app.buttons["恢复购买"]
                revealProElement(restore, in: app, scrollID: "subscription.statusScroll")
                XCTAssertTrue(restore.isHittable)
                capture("status-fixture-rotation-\(orientation.rawValue)-large-\(largeText)")
            }
            XCUIDevice.shared.orientation = .portrait
            for group in ["training", "position", "advanced", "records"] {
                let heading = app.staticTexts.matching(NSPredicate(format: "identifier == %@", "subscription.group.\(group)")).firstMatch
                revealProElement(heading, in: app, scrollID: "subscription.statusScroll")
                capture("status-fixture-\(group)-large-\(largeText)")
            }
            app.navigationBars.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(membership.waitForExistence(timeout: 6))
            capture("status-fixture-return-profile-large-\(largeText)")
            app.terminate()
        }
    }

    @MainActor
    private func storeSession() throws -> SKTestSession {
        let catalog = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit"))
        let session = try SKTestSession(contentsOf: catalog)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        return session
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<5 {
            let footer = app.buttons["subscription.purchase"]
            let visibleBottom = footer.exists ? footer.frame.minY : app.frame.maxY - 84
            if element.exists && element.isHittable && element.frame.maxY < visibleBottom { return }
            app.swipeUp()
        }
        XCTAssertTrue(element.isHittable)
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

@MainActor
extension OnboardingProUITests {
    private func recordMembership(_ app: XCUIApplication, _ scene: String, _ language: String) {
        let name = "language-membership-\(scene)-\(language)"
        let screenshot = XCTAttachment(screenshot: app.screenshot())
        screenshot.name = name
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-accessibility"
        for item in [screenshot, tree] {
            item.lifetime = .keepAlways
            add(item)
        }
    }

    private func membershipApp(_ language: String, _ flags: [String], locale: String = "zh_CN") -> XCUIApplication {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-app.language.v1", language, "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString
        ] + flags, locale: locale)
        let later = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.buttons["以后"]
        if later.waitForExistence(timeout: 1) { later.tap() }
        return app
    }

    func testMembershipChineseLegalLinksStayAbovePurchaseBar() throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        for (language, terms, privacy) in [
            ("zh-Hans", "用户协议", "隐私政策"),
            ("zh-Hant", "使用者條款", "隱私權政策")
        ] {
            let app = membershipApp(language, ["-subscription.preview", "-v53.authenticatedProfileFixture"])
            defer { app.terminate() }
            let action = app.buttons["subscription.purchase"]
            guard action.waitForExistence(timeout: 20) else { return XCTFail("Purchase bar missing") }
            let links = app.descendants(matching: .any)
            let agreement = links.matching(identifier: "subscription.terms").firstMatch
            let policy = links.matching(identifier: "subscription.privacy").firstMatch
            revealProElement(policy, in: app)
            for (link, label) in [(agreement, terms), (policy, privacy)] {
                XCTAssertEqual(link.label, label)
                XCTAssertTrue(link.isHittable && app.frame.contains(link.frame))
                XCTAssertGreaterThanOrEqual(link.frame.height, 44)
                XCTAssertLessThanOrEqual(link.frame.maxY, action.frame.minY)
            }
            XCTAssertFalse(agreement.frame.intersects(policy.frame))
            recordMembership(app, "legal", language)
            XCTAssertTrue(session.allTransactions().isEmpty)
        }
    }

    func testMembershipOfferLanguages() throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        for (language, restore, pricePrefix, priceSuffix, benefit) in [
            ("zh-Hans", "恢复购买", "解锁 Pro · ", " / 一次性", "每日清台不限局数"),
            ("zh-Hant", "恢復購買", "解鎖 Pro · ", " / 一次付清", "每日清檯不限局數"),
            ("en", "Restore Purchases", "Unlock Pro · ", " once", "Unlimited Daily Runout racks")
        ] {
            let app = membershipApp(language, ["-subscription.preview", "-v53.authenticatedProfileFixture"])
            defer { app.terminate() }
            let plan = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
            guard plan.waitForExistence(timeout: 20) else { return XCTFail("Lifetime plan missing") }
            let action = app.buttons["subscription.purchase"]
            expectation(for: NSPredicate(format: "enabled == true AND label BEGINSWITH %@ AND label ENDSWITH %@",
                                         pricePrefix, priceSuffix), evaluatedWith: action)
            waitForExpectations(timeout: 8)
            XCTAssertTrue(plan.isSelected)
            let label = action.label
            XCTAssertTrue(label.hasPrefix(pricePrefix) && label.hasSuffix(priceSuffix), label)
            let price = String(label.dropFirst(pricePrefix.count).dropLast(priceSuffix.count))
            XCTAssertTrue(price.contains(where: { $0.isNumber }) && plan.label.contains(price), plan.label)
            XCTAssertTrue(action.isHittable)
            let button = app.buttons["subscription.restore"]
            XCTAssertEqual(button.label, restore)
            XCTAssertGreaterThanOrEqual(button.frame.height, 44)
            let close = app.buttons["subscription.close"]
            XCTAssertTrue(button.isHittable && close.isHittable)
            XCTAssertGreaterThanOrEqual(close.frame.width, 44)
            XCTAssertGreaterThanOrEqual(close.frame.height, 44)
            recordMembership(app, "offer", language)
            let item = app.scrollViews["subscription.scroll"].descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", "subscription.feature.daily")).firstMatch
            guard item.waitForExistence(timeout: 5) else { return XCTFail("Daily benefit missing") }
            revealProElement(item, in: app)
            XCTAssertTrue(item.isHittable)
            XCTAssertTrue(item.label.contains(benefit), item.label)
            recordMembership(app, "benefits", language)
            button.tap()
            XCTAssertTrue(app.alerts[restore].waitForExistence(timeout: 12))
            let empty = ["zh-Hans": "未找到可恢复的购买记录", "zh-Hant": "找不到可恢復的購買紀錄",
                         "en": "No purchases were found to restore."]
            XCTAssertTrue(app.alerts.staticTexts[try XCTUnwrap(empty[language])].exists)
            recordMembership(app, "empty", language)
            XCTAssertTrue(session.allTransactions().isEmpty)
        }
    }

    private func assertMembershipHitArea(_ frame: CGRect, file: StaticString = #filePath, line: UInt = #line) {
        // AX subtracts fractional screen coordinates. Allow one ULP of the
        // larger edge, enough for 43.99999999999994 pt but not a missing pixel.
        XCTAssertGreaterThanOrEqual(frame.height + max(frame.minY.ulp, frame.maxY.ulp), 44, file: file, line: line)
        XCTAssertGreaterThanOrEqual(frame.width + max(frame.minX.ulp, frame.maxX.ulp), 44, file: file, line: line)
    }

    func testMembershipMonthlyStatusAndUpgradeInThreeLanguages() async throws {
        try await verifyExistingSubscription(annual: false)
    }

    func testMembershipAnnualStatusAndUpgradeInThreeLanguages() async throws {
        try await verifyExistingSubscription(annual: true)
    }

    private func verifyExistingSubscription(annual: Bool) async throws {
        continueAfterFailure = false
        let session = try storeSession()
        defer {
            session.clearTransactions()
            session.resetToDefaultState()
        }
        session.timeRate = .realTime
        let term = annual ? "yearly" : "monthly"
        let id = "com.youbilliards.cuephys.premium." + term
        let transaction = try await session.buyProduct(identifier: id,
                                                       options: [.appAccountToken(profileFixturePurchaseToken)])
        XCUIApplication().terminate()
        XCTAssertEqual(transaction.productID, id)
        let expiration = try XCTUnwrap(transaction.expirationDate)
        XCTAssertGreaterThan(expiration, transaction.purchaseDate)
        for (code, locale, title, type, manage, upgrade, prefix, suffix) in [
            ("en", annual ? "en_GB" : "en_US", "Manage subscription",
             annual ? "Annual subscription" : "Monthly subscription",
             "Manage subscription", "Upgrade to lifetime Pro", "Unlock Pro · ", " once"),
            ("zh-Hant", "zh_TW", "管理訂閱", annual ? "年度訂閱" : "月度訂閱",
             "管理訂閱", "升級終身 Pro", "解鎖 Pro · ", " / 一次付清"),
            ("zh-Hans", "zh_CN", "订阅管理", annual ? "年度订阅" : "月度订阅",
             "管理订阅", "升级终身 Pro", "解锁 Pro · ", " / 一次性")
        ] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: locale)
            formatter.dateFormat = code == "en" ? (annual ? "d MMM yyyy" : "MMM d, yyyy") : "yyyy年M月d日"
            let active = (code == "en" ? "Valid until " : "有效至 ") + formatter.string(from: expiration)
            print("MembershipExpiration", term, code, locale, expiration.timeIntervalSince1970, active)
            let app = membershipApp(code, ["-v53.authenticatedProfileFixture"], locale: locale)
            defer { app.terminate() }
            XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
            if code == "en" {
                let tab = app.descendants(matching: .any).matching(identifier: "Profile").firstMatch
                XCTAssertTrue(tab.waitForExistence(timeout: 10))
                tab.tap()
            } else {
                app.switchTab(.profile)
            }
            let entry = app.buttons["profile.subscription"]
            reveal(entry, in: app)
            let ready = expectation(for: NSPredicate(format: "label CONTAINS %@", active), evaluatedWith: entry)
            await fulfillment(of: [ready], timeout: 12)
            recordMembership(app, term + "-profile", code)
            entry.tap()
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 10))
            let renewal = app.staticTexts[active].firstMatch
            let option = app.buttons["subscription.upgradeLifetime"]
            XCTAssertTrue(renewal.waitForExistence(timeout: 8))
            recordMembership(app, term + "-status", code)
            XCTAssertTrue(renewal.isHittable && app.staticTexts[type].firstMatch.isHittable)
            let management = app.buttons["subscription.manage"]
            XCTAssertEqual(management.label, manage)
            XCTAssertTrue(management.isHittable)
            assertMembershipHitArea(management.frame)
            XCTAssertLessThanOrEqual(renewal.frame.maxY, management.frame.minY)
            XCTAssertLessThanOrEqual(management.frame.maxY, option.frame.minY)
            XCTAssertFalse(app.buttons["subscription.purchase"].exists)
            revealProElement(option, in: app, scrollID: "subscription.statusScroll")
            XCTAssertTrue(option.label.contains(upgrade), option.label)
            option.tap()
            let card = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
            let footer = app.buttons["subscription.purchase"]
            let available = expectation(for: NSPredicate(
                format: "enabled == true AND label BEGINSWITH %@ AND label ENDSWITH %@", prefix, suffix),
                evaluatedWith: footer)
            await fulfillment(of: [available], timeout: 12)
            revealProElement(card, in: app)
            recordMembership(app, term + "-upgrade", code)
            XCTAssertTrue(card.isSelected && card.isHittable && footer.isHittable)
            XCTAssertFalse(app.buttons["subscription.product.com.youbilliards.cuephys.premium.monthly"].exists)
            XCTAssertFalse(app.buttons["subscription.product.com.youbilliards.cuephys.premium.yearly"].exists)
            let price = String(footer.label.dropFirst(prefix.count).dropLast(suffix.count))
            XCTAssertTrue(price.contains(where: { $0.isNumber }) && card.label.contains(price))
            // Inspect the offer and dismiss it without buying or opening external subscription management.
            app.buttons["subscription.close"].tap()
            XCTAssertTrue(footer.waitForNonExistence(timeout: 8))
            XCTAssertTrue(renewal.isHittable && option.exists)
            bar.buttons.firstMatch.tap()
            XCTAssertTrue(entry.waitForExistence(timeout: 8))
            XCTAssertTrue(entry.label.contains(active))
            XCTAssertEqual(session.allTransactions().map(\.productIdentifier), [id])
        }
    }

    func testMembershipStatusLanguages() async throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        _ = try await session.buyProduct(identifier: "com.youbilliards.cuephys.premium.lifetime",
                                         options: [.appAccountToken(profileFixturePurchaseToken)])
        // A local StoreKit purchase may launch the app without the language fixture.
        XCUIApplication().terminate()
        for (language, title, active, restored, confirm) in [
            ("zh-Hans", "Pro 权益", "永久有效", "已恢复购买，Pro 功能已解锁", "确定"),
            ("zh-Hant", "Pro 權益", "永久有效", "已恢復購買，Pro 功能已解鎖", "確定"),
            ("en", "Pro benefits", "Lifetime access", "Purchases restored. Pro is unlocked.", "OK")
        ] {
            let app = membershipApp(language, ["-v53.authenticatedProfileFixture"])
            defer { app.terminate() }
            XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
            if language == "en" {
                let tab = app.descendants(matching: .any).matching(identifier: "Profile").firstMatch
                XCTAssertTrue(tab.waitForExistence(timeout: 10))
                tab.tap()
            } else {
                app.switchTab(.profile)
            }
            let entry = app.buttons["profile.subscription"]
            reveal(entry, in: app)
            let ready = expectation(for: NSPredicate(format: "label CONTAINS %@", active), evaluatedWith: entry)
            await fulfillment(of: [ready], timeout: 12)
            entry.tap()
            XCTAssertTrue(app.staticTexts[active].waitForExistence(timeout: 10))
            XCTAssertFalse(app.buttons["subscription.upgradeLifetime"].exists)
            XCTAssertFalse(app.buttons["subscription.purchase"].exists)
            recordMembership(app, "active", language)
            let bar = app.navigationBars[title]
            let back = bar.buttons.firstMatch
            let expectedBack = language == "en" ? "Back" : "返回"
            XCTAssertTrue(back.waitForExistence(timeout: 8))
            XCTAssertEqual(back.label, expectedBack)
            let restore = app.buttons["subscription.statusRestore"]
            revealProElement(restore, in: app, scrollID: "subscription.statusScroll")
            XCTAssertTrue(restore.isHittable)
            restore.tap()
            XCTAssertTrue(app.alerts.staticTexts[restored].waitForExistence(timeout: 12))
            recordMembership(app, "restored", language)
            XCTAssertEqual(session.allTransactions().filter { $0.state == .purchased }.count, 1)
            let dismiss = app.alerts.buttons[confirm]
            XCTAssertTrue(dismiss.waitForExistence(timeout: 5))
            dismiss.tap()
            XCTAssertTrue(app.alerts.firstMatch.waitForNonExistence(timeout: 8))
            XCTAssertEqual(back.label, expectedBack)
            XCTAssertTrue(back.isHittable)
            back.tap()
            XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
            XCTAssertTrue(entry.waitForExistence(timeout: 8))
            XCTAssertTrue(entry.label.contains(active))
            recordMembership(app, "return", language)
        }
    }

    func testMembershipReturnsFromLoginWithoutAutomaticPurchase() throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        let app = membershipApp("en", ["-syncRepair.loginSheet"])
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        let tab = app.descendants(matching: .any).matching(identifier: "Profile").firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        let promotion = app.buttons["profile.proPromotion"]
        reveal(promotion, in: app)
        promotion.tap()
        let plan = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
        guard plan.waitForExistence(timeout: 20) else { return XCTFail("Missing guest plan") }
        let purchase = app.buttons["subscription.purchase"]
        expectation(for: NSPredicate(format: "enabled == true AND label BEGINSWITH %@", "Unlock Pro · "),
                    evaluatedWith: purchase)
        waitForExpectations(timeout: 8)
        let priceLabel = purchase.label
        purchase.tap()
        let apple = app.buttons["login.apple"]
        XCTAssertTrue(apple.waitForExistence(timeout: 10))
        for _ in 0..<5 where !apple.isHittable { app.swipeUp() }
        apple.tap()
        let age = app.buttons["I’m 14 or older"]
        if age.waitForExistence(timeout: 3) { age.tap() }
        let consent = app.alerts["Turn on cloud sync?"]
        guard consent.waitForExistence(timeout: 12) else { return XCTFail("Missing cloud sync choice") }
        recordMembership(app, "login-consent", "en")
        consent.buttons["Keep local"].tap()
        guard plan.waitForExistence(timeout: 12) else { return XCTFail("Plan was not restored") }
        expectation(for: NSPredicate(format: "enabled == true AND label == %@", priceLabel), evaluatedWith: purchase)
        waitForExpectations(timeout: 8)
        XCTAssertTrue(plan.isSelected)
        XCTAssertFalse(apple.exists)
        XCTAssertFalse(app.staticTexts["Sign in to CuePhys to buy or restore your lifetime membership."].exists)
        XCTAssertTrue(app.buttons["subscription.restore"].isHittable)
        XCTAssertTrue(session.allTransactions().isEmpty)
        recordMembership(app, "login-return", "en")
    }

    func testMembershipLargeTextAndGuestLogin() throws {
        let session = try storeSession()
        defer { session.clearTransactions() }
        let app = membershipApp("en", ["-subscription.preview", "-syncRepair.loginSheet",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        defer { app.terminate() }
        let plan = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
        guard plan.waitForExistence(timeout: 20) else { return XCTFail("No StoreKit product") }
        let purchase = app.buttons["subscription.purchase"]
        expectation(for: NSPredicate(format: "enabled == true AND label BEGINSWITH %@", "Unlock Pro · "),
                    evaluatedWith: purchase)
        waitForExpectations(timeout: 8)
        recordMembership(app, "large", "en")
        revealProElement(plan, in: app)
        XCTAssertTrue(plan.isHittable && purchase.isHittable)
        XCTAssertLessThanOrEqual(plan.frame.maxY, purchase.frame.minY)
        recordMembership(app, "price-large", "en")
        let scroll = app.scrollViews["subscription.scroll"]
        // Advance through the long catalog without flicking the pinned footer.
        let bottom = app.buttons["subscription.simulatorLogin"]
        for _ in 0..<16 where !bottom.isHittable {
            let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.48))
            let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        }
        let privacy = scroll.descendants(matching: .any).matching(identifier: "subscription.privacy").firstMatch
        if privacy.exists {
            let terms = scroll.descendants(matching: .any).matching(identifier: "subscription.terms").firstMatch
            revealProElement(terms, in: app)
            XCTAssertTrue(terms.isHittable)
            XCTAssertEqual(terms.label, "User Agreement")
            revealProElement(privacy, in: app)
            XCTAssertTrue(privacy.isHittable)
            XCTAssertEqual(privacy.label, "Privacy Policy")
        } else {
            let unpublished = app.staticTexts["Legal links aren’t available yet."]
            guard unpublished.exists else { return XCTFail("Missing legal links and fallback") }
            revealProElement(unpublished, in: app)
            XCTAssertTrue(unpublished.isHittable)
        }
        recordMembership(app, "legal-large", "en")
        app.buttons["subscription.restore"].tap()
        XCTAssertTrue(app.buttons["login.anonymous"].waitForExistence(timeout: 12))
        recordMembership(app, "login-large", "en")
        XCTAssertTrue(session.allTransactions().isEmpty)
    }
}

@MainActor
extension OnboardingProUITests {
    func testLocalizedProductFailureAndInlineRetry() async throws {
        try await exerciseProductRetry(fromFooter: false)
    }

    func testLocalizedProductFailureAndFooterRetry() async throws {
        try await exerciseProductRetry(fromFooter: true)
    }

    private func exerciseProductRetry(fromFooter: Bool) async throws {
        continueAfterFailure = false
        let session = try storeSession()
        defer {
            session.resetToDefaultState()
            session.clearTransactions()
        }
        let path = fromFooter ? "footer" : "inline"
        for (code, message, retry, reload, prefix, suffix) in [
            ("zh-Hans", "模拟器没有返回会员商品。请检查 StoreKit 配置后重新加载。", "重新加载", "重新加载会员商品", "解锁 Pro · ", " / 一次性"),
            ("zh-Hant", "模擬器未傳回會員商品。請檢查 StoreKit 設定後重新載入。", "重新載入", "重新載入會員商品", "解鎖 Pro · ", " / 一次付清"),
            ("en", "The simulator returned no membership products. Check the StoreKit configuration and reload.", "Reload", "Reload membership", "Unlock Pro · ", " once")
        ] {
            // With the local catalog on iOS 26.2, this yields an empty
            // product list. A thrown error has a separate message.
            try await session.setSimulatedError(.generic(.unknown), forAPI: .loadProducts)
            let failure = await session.simulatedError(forAPI: .loadProducts)
            XCTAssertNotNil(failure)
            var flags = ["-subscription.preview", "-v53.authenticatedProfileFixture"]
            if fromFooter && code == "en" {
                flags += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
            }
            let app = membershipApp(code, flags)
            defer { app.terminate() }
            let bar = app.buttons["subscription.purchase"]
            let inline = app.buttons["subscription.retry"]
            let plan = app.buttons["subscription.product.com.youbilliards.cuephys.premium.lifetime"]
            let error = app.staticTexts[message].firstMatch
            guard inline.waitForExistence(timeout: 20) else {
                recordMembership(app, "unexpected-\(path)", code)
                return XCTFail("Missing retry option for \(code)")
            }
            revealProElement(inline, in: app, including: error)
            recordMembership(app, "failed-\(path)", code)
            XCTAssertEqual(inline.label, retry)
            XCTAssertTrue(error.exists && error.isHittable)
            XCTAssertGreaterThanOrEqual(error.frame.minY, app.scrollViews["subscription.scroll"].firstMatch.frame.minY)
            XCTAssertLessThanOrEqual(error.frame.maxY, inline.frame.minY)
            assertMembershipHitArea(inline.frame)
            XCTAssertLessThanOrEqual(inline.frame.maxY, bar.frame.minY)
            XCTAssertEqual(bar.label, reload)
            XCTAssertTrue(bar.isEnabled && bar.isHittable)
            XCTAssertFalse(plan.exists)
            try await session.setSimulatedError(nil, forAPI: .loadProducts)
            let cleared = await session.simulatedError(forAPI: .loadProducts)
            XCTAssertNil(cleared)
            // No product is selected. Only the reload action may run on this tap.
            guard bar.label == reload, !plan.exists else { return XCTFail("Unexpected product before retry") }
            (fromFooter ? bar : inline).tap()
            let offer = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "enabled == true AND label BEGINSWITH %@ AND label ENDSWITH %@", prefix, suffix),
                object: bar)
            await fulfillment(of: [offer], timeout: 15)
            XCTAssertTrue(plan.exists)
            XCTAssertFalse(error.exists || inline.exists)
            let price = String(bar.label.dropFirst(prefix.count).dropLast(suffix.count))
            XCTAssertTrue(price.contains(where: { $0.isNumber }) && plan.label.contains(price))
            revealProElement(plan, in: app)
            recordMembership(app, "reloaded-\(path)", code)
            XCTAssertTrue(session.allTransactions().isEmpty)
        }
    }
}
