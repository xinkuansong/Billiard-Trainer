import XCTest

/// Test-only source for an isolated UI test target. No real sign-in, receipt or device changes.
final class HandbookGuestRootsUITests: XCTestCase {
    @MainActor
    func testGuestRootsAndRelaunch() {
        continueAfterFailure = false
        let app = XCUIApplication.launchClean(extraArgs: [
            "-firstRun.fixture=\(UUID().uuidString)", "-app.language.v1", "zh-Hans",
            "-v50.inMemoryStore", "-forceNonPremium"
        ])
        defer { app.terminate() }
        func press(_ id: String) {
            let button = app.buttons[id].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 20), id)
            button.tap()
        }
        func check(_ element: XCUIElement, _ name: String) {
            XCTAssertTrue(element.waitForExistence(timeout: 20), name)
            let image = XCTAttachment(screenshot: app.screenshot())
            image.name = "guest-roots-" + name
            image.lifetime = .keepAlways
            add(image)
        }
        press("onboarding.skip")
        for _ in 0..<4 { press("firstRun.skip") }
        press("login.anonymous")
        check(app.buttons["trainingHome.dailyClearance"], "training")
        app.switchTab(.drillLibrary)
        check(app.textFields["librarySearchField"].firstMatch, "library")
        app.switchTab(.angle)
        check(app.buttons["angleHomeTab_走位"].firstMatch, "practice")
        app.switchTab(.history)
        check(app.buttons["统计"].firstMatch, "history")
        app.switchTab(.profile)
        check(app.buttons["profile.login"].firstMatch, "guest")
        app.switchTab(.training)
        app.terminate()
        app.launch()
        check(app.buttons["trainingHome.dailyClearance"], "relaunch")
        XCTAssertFalse(app.buttons["onboarding.skip"].exists)
        XCTAssertFalse(app.buttons["login.anonymous"].exists)
    }
}
