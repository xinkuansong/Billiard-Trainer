import XCTest

final class V78NativeReadTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    func tab(_ name: String, _ app: XCUIApplication) -> XCUIElement {
        if app.tabBars.firstMatch.exists { return app.tabBars.buttons[name] }
        return app.buttons.matching(NSPredicate(format: "label == %@", name)).firstMatch
    }
    func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    func testFiveNativeTabsAndVerifiedMonthlyValue() throws { try run(dark: false) }
    func testDarkNativeTabsAndVerifiedMonthlyValue() throws { try run(dark: true) }
    private func run(dark: Bool) throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["V76_COUNT":"1280", "V76_PROFILE":"v78-v782-read-D1", "V76_AUDIT":"0", "V76_PROBE":"0"]
        app.launchArguments = ["-hasCompletedOnboarding","YES","-firstRun.profileFlow.v1","completed", "-v53.authenticatedProfileFixture","-forcePremium", dark ? "-v54.forceDark" : "-v54.forceLight"]
        app.launch()
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let reminder = springboard.alerts.matching(NSPredicate(format:"label CONTAINS[c] 'Apple' AND (label CONTAINS '验证' OR label CONTAINS[c] 'Verification')")).firstMatch
        if reminder.exists {
            if reminder.buttons["以后"].exists { reminder.buttons["以后"].tap() }
            else if reminder.buttons["Not Now"].exists { reminder.buttons["Not Now"].tap() }
        }
        let prepared = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            app.staticTexts["v76.ready"].exists || app.staticTexts["v76.failed"].exists
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [prepared], timeout: 600), .completed)
        XCTAssertTrue(app.staticTexts["v76.ready"].exists, app.staticTexts["v76.failed"].exists ? app.staticTexts["v76.failed"].label : app.debugDescription)
        let expected = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(app.descendants(matching: .any).matching(identifier: "v78.expected").firstMatch.label.utf8)) as? [String:Any])
        let expectedMinutes = try XCTUnwrap(expected["monthlyMinutes"] as? Int)
        let expectedDays = try XCTUnwrap(expected["monthlyOffsets"] as? [Int]).count
        XCTAssertTrue(tab("训练",app).waitForExistence(timeout: 30)); capture("01-training")
        tab("动作库",app).tap(); XCTAssertTrue(app.textFields["搜索动作"].waitForExistence(timeout: 20)); capture("02-library")
        tab("练习",app).tap(); capture("03-practice")
        tab("记录",app).tap()
        XCTAssertTrue(app.staticTexts["history.dayReady"].waitForExistence(timeout: 120), app.debugDescription); capture("04-history")
        app.buttons["统计"].tap()
        XCTAssertTrue(app.staticTexts["statistics.ready"].waitForExistence(timeout: 120), app.debugDescription); capture("05-statistics")
        tab("我的",app).tap()
        let monthly = app.descendants(matching: .any).matching(identifier:"profile.monthly.ready").firstMatch
        XCTAssertTrue(monthly.waitForExistence(timeout: 120), app.debugDescription)
        let hours = expectedMinutes / 60, minutes = expectedMinutes % 60
        let duration = hours == 0 ? "\(minutes)分钟" : minutes == 0 ? "\(hours)小时" : "\(hours)小时\(minutes)分钟"
        let durationNode = app.descendants(matching: .any).matching(identifier: "profile.monthlyOverview.duration").firstMatch
        let daysNode = app.descendants(matching: .any).matching(identifier: "profile.monthlyOverview.trainingDays").firstMatch
        XCTAssertEqual(durationNode.label, "训练时长，" + duration)
        XCTAssertEqual(daysNode.label, "练习天数，\(expectedDays)天")
        let offsets = try XCTUnwrap(expected["monthlyOffsets"] as? [Int]).sorted()
        var longest = 0, current = 0, previous: Int?
        for day in offsets { current = previous.map { day == $0 + 1 ? current + 1 : 1 } ?? 1; longest = max(longest, current); previous = day }
        let streakNode = app.descendants(matching: .any).matching(identifier: "profile.monthlyOverview.longestStreak").firstMatch
        XCTAssertEqual(streakNode.label, "连续练习，本月最长连续\(longest)天")
        capture("06-profile")
        for _ in 0..<3 {
            for name in ["训练","动作库","练习","记录","我的"] { tab(name,app).tap() }
        }
        XCTAssertTrue(monthly.exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format:"label CONTAINS '暂时无法读取' OR label CONTAINS '查看说明'")).firstMatch.exists)
        app.terminate()
    }
}
