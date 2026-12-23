import XCTest

final class StartupProgressUITests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    private func launch(_ extra: [String] = [], firstRun: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
                               "-v50.inMemoryStore", "-resetDebugPremium"]
        if firstRun {
            app.launchArguments += ["-firstRun.fixture=startup-\(UUID().uuidString)",
                                    "-hasCompletedOnboarding", "NO"]
        } else {
            app.launchArguments += ["-firstRun.profileFlow.v1", "completed",
                                    "-hasCompletedOnboarding", "YES"]
        }
        app.launchArguments += extra
        app.launch()
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    func testPendingContentKeepsRealPercentageUntilHomeIsReady() {
        XCUIDevice.shared.orientation = .portrait
        let app = launch(["-startup.slowContent", "-v54.forceLight"])
        let progress = app.descendants(matching: .any)["startup.progress"].firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["CuePhys：台球训练"].exists)
        XCTAssertEqual(app.staticTexts["startup.slogan"].label, "让每一杆，都更有把握。")
        let value = progress.value as? String
        XCTAssertTrue(["50%", "75%"].contains(value ?? ""), "Actual prerequisites: \(value ?? "nil")")
        assertBottomPlacement(progress, in: app)
        capture(app, "welcome-real-pending-content")
        // No completion receipt is emitted during the suspended real content load.
        Thread.sleep(forTimeInterval: 0.5)
        XCTAssertNotEqual(progress.value as? String, "100%")
        XCTAssertTrue(progress.waitForNonExistence(timeout: 20))
        XCTAssertTrue(app.buttons["trainingHome.moreMenu"].waitForExistence(timeout: 10))
        capture(app, "home-after-real-completion")
        app.switchTab(.profile)
        app.switchTab(.training)
        XCTAssertFalse(progress.exists, "Welcome must not return on tab changes")
    }

    private func assertBottomPlacement(_ progress: XCUIElement, in app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        let frame = progress.frame
        let slogan = app.staticTexts["startup.slogan"].frame
        XCTAssertGreaterThan(frame.minY, slogan.maxY + 24)
        XCTAssertEqual(frame.midX, window.midX, accuracy: 2)
        // Measure the track, not the combined track-and-percentage group.
        XCTAssertEqual(frame.width, min(300, max(144, window.width * 0.43)), accuracy: 2)
        XCTAssertGreaterThan(frame.minX, window.minX + 24)
        XCTAssertLessThan(frame.maxX, window.maxX - 60)
        XCTAssertGreaterThan(window.maxY - frame.midY, 30)
        XCTAssertLessThan(window.maxY - frame.midY, 100)
        let note = XCTAttachment(string: "window=\(window) progress=\(frame) slogan=\(slogan)")
        note.name = "welcome-bottom-frames"
        note.lifetime = .keepAlways
        add(note)
    }

    func testWelcomeBottomPlacementLandscape() {
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch(["-startup.slowContent", "-v54.forceLight"])
        XCUIDevice.shared.orientation = .landscapeLeft
        let progress = app.descendants(matching: .any)["startup.progress"].firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(app.windows.firstMatch.frame.width, app.windows.firstMatch.frame.height)
        assertBottomPlacement(progress, in: app)
        capture(app, "welcome-bottom-landscape")
    }

    func testNormalLaunchAndForegroundReturn() {
        let app = launch()
        XCTAssertTrue(app.buttons["trainingHome.moreMenu"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.descendants(matching: .any)["startup.progress"].firstMatch.exists)
        XCUIDevice.shared.press(.home)
        app.activate()
        XCTAssertTrue(app.buttons["trainingHome.moreMenu"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any)["startup.progress"].firstMatch.exists)
    }

    func testColdLaunchImmediateBackgroundAndRepeatedForegroundReturn() {
        let app = launch()
        for cycle in 0..<3 {
            XCUIDevice.shared.press(.home)
            XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5))
            app.activate()
            XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
            XCTAssertTrue(app.buttons["trainingHome.moreMenu"].waitForExistence(timeout: 20))
            XCTAssertTrue(app.descendants(matching: .any)["startup.progress"].firstMatch.waitForNonExistence(timeout: 10))
            capture(app, "startup-background-return-\(cycle)")
        }
        app.switchTab(.profile)
        app.switchTab(.training)
        XCTAssertTrue(app.buttons["trainingHome.moreMenu"].isHittable)
    }

    func testLightHomeAfterWelcomeTransition() {
        assertHomeAfterWelcomeTransition(appearance: "-v54.forceLight", name: "light")
    }

    func testDarkHomeAfterWelcomeTransition() {
        assertHomeAfterWelcomeTransition(appearance: "-v54.forceDark", name: "dark")
    }

    private func assertHomeAfterWelcomeTransition(appearance: String, name: String) {
        let app = launch([appearance])
        let menu = app.buttons["trainingHome.moreMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 20))
        // The preloaded home can enter the AX tree before the welcome's
        // removal animation finishes; existence is not interaction readiness.
        let interactive = expectation(for: NSPredicate(format: "isHittable == true"), evaluatedWith: menu)
        wait(for: [interactive], timeout: 5)
        XCTAssertTrue(menu.isHittable)
        XCTAssertFalse(app.descendants(matching: .any)["startup.progress"].firstMatch.exists)
        capture(app, "home-after-welcome-\(name)")
        app.switchTab(.profile)
        app.switchTab(.training)
        XCTAssertTrue(menu.isHittable)
        XCTAssertFalse(app.descendants(matching: .any)["startup.progress"].firstMatch.exists)
    }

    func testFirstRunReachesIntroduction() {
        let app = launch(firstRun: true)
        XCTAssertTrue(app.buttons["onboarding.skip"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.descendants(matching: .any)["startup.progress"].firstMatch.exists)
        capture(app, "first-run-after-startup")
    }

    func testRoutedEntryDoesNotWaitForHiddenHome() {
        let app = launch(["-startup.slowContent", "-pro.route=mergeTwo", "-forcePremium",
                          "-freeLayout.ephemeral"])
        XCTAssertTrue(app.buttons["twoBall.start"].waitForExistence(timeout: 20))
        XCTAssertFalse(app.descendants(matching: .any)["startup.progress"].firstMatch.exists)
        capture(app, "routed-entry-after-startup")
    }
}
