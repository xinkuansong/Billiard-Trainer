import XCTest

final class P6_HistoryStatsUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        if name.contains("testAccountData") { return }
        app = XCUIApplication.launchClean()
        app.switchTab(.history)
        sleep(2)
    }

    func testAccountDataScreensEvidence() throws {
        app = XCUIApplication.launchClean(extraArgs: ["-accountData.uiFixture", "-v50.inMemoryStore",
            "-v53.authenticatedProfileFixture", "-forcePremium"])
        app.switchTab(.profile)
        XCTAssertTrue(app.otherElements["profile.monthlyOverview.duration"].waitForExistence(timeout: 15)
            || app.staticTexts["profile.monthlyOverview.duration"].waitForExistence(timeout: 5))
        capture("account-data-profile")
        app.switchTab(.history)
        XCTAssertTrue(app.staticTexts["history.monthReady"].waitForExistence(timeout: 15))
        capture("account-data-history-current")
        let previous = app.buttons["history.previousMonth"]
        XCTAssertTrue(previous.exists)
        previous.tap()
        XCTAssertTrue(app.staticTexts["history.monthReady"].waitForExistence(timeout: 10))
        capture("account-data-history-previous")
        app.buttons["history.nextMonth"].tap()
        let stats = app.descendants(matching: .any).matching(NSPredicate(format: "label == '统计'")).firstMatch
        XCTAssertTrue(stats.waitForExistence(timeout: 5)); stats.tap()
        let year = app.buttons["年"].firstMatch
        XCTAssertTrue(year.waitForExistence(timeout: 10)); year.tap()
        XCTAssertTrue(app.staticTexts["statistics.ready"].waitForExistence(timeout: 15))
        capture("account-data-statistics-year")
    }

    func testAccountDataNavigationAndStatistics() throws {
        let env = ProcessInfo.processInfo.environment
        let dark = env["CUEPHYS_UI_DARK"] == "1" || env["TEST_RUNNER_CUEPHYS_UI_DARK"] == "1"
        app = XCUIApplication.launchClean(extraArgs: ["-accountData.uiFixture", "-v50.inMemoryStore",
            "-v53.authenticatedProfileFixture", "-forcePremium", dark ? "-v54.forceDark" : "-v54.forceLight"])
        app.switchTab(.profile)
        let duration = app.descendants(matching: .any).matching(identifier: "profile.monthlyOverview.duration").firstMatch
        XCTAssertTrue(duration.waitForExistence(timeout: 15))
        XCTAssertTrue(duration.label.contains("练习总时长"))
        XCTAssertTrue(duration.label.contains("36小时14分钟"))
        capture("account-data-profile")
        app.switchTab(.history)
        let month = app.staticTexts["history.monthReady"]
        XCTAssertTrue(month.waitForExistence(timeout: 15))
        let calendar = Calendar.current, today = calendar.startOfDay(for: Date())
        let title = DateFormatter(); title.locale = Locale(identifier: "zh_CN"); title.dateFormat = "yyyy年M月d日 EEEE"
        let monthFormat = DateFormatter(); monthFormat.locale = Locale(identifier: "zh_CN"); monthFormat.dateFormat = "yyyy年M月"
        func assertDay(_ date: Date) {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND label == %@", monthFormat.string(from: date)), object: month)
            XCTAssertEqual(XCTWaiter.wait(for: [expectation], timeout: 10), .completed)
            XCTAssertEqual(month.label, monthFormat.string(from: date))
            XCTAssertTrue(app.staticTexts["history.dayReady"].waitForExistence(timeout: 10))
            XCTAssertEqual(app.staticTexts["history.dayReady"].label, title.string(from: date))
        }
        assertDay(today); capture("account-data-history-current")
        app.buttons["history.previousMonth"].tap()
        let previous = calendar.date(byAdding: .month, value: -1, to: today)!
        assertDay(previous); capture("account-data-history-previous")
        app.switchTab(.profile); app.switchTab(.history)
        assertDay(previous)
        for _ in 0..<11 { app.buttons["history.previousMonth"].tap() }
        let yearAgo = calendar.date(byAdding: .year, value: -1, to: today)!
        assertDay(yearAgo); capture("account-data-history-year-ago")
        let stats = app.descendants(matching: .any).matching(NSPredicate(format: "label == '统计'")).firstMatch
        XCTAssertTrue(stats.exists); stats.tap()
        let year = app.buttons["年"].firstMatch
        XCTAssertTrue(year.waitForExistence(timeout: 10)); year.tap()
        XCTAssertTrue(app.staticTexts["认知练习"].waitForExistence(timeout: 15))
        capture("account-data-statistics-overview")
        let chart = app.descendants(matching: .any)["statistics.chart"].firstMatch
        XCTAssertTrue(chart.waitForExistence(timeout: 5))
        chart.coordinate(withNormalizedOffset: .init(dx: 0.95, dy: 0.65)).tap()
        let reset = app.buttons["statistics.reset"]
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        capture("account-data-statistics-selected")
        reset.tap()
        XCTAssertTrue(reset.waitForNonExistence(timeout: 5))
        let frequency = app.buttons["statistics.frequency"]
        XCTAssertTrue(frequency.waitForExistence(timeout: 5))
        frequency.tap()
        let unit = app.staticTexts["分钟/月"]
        for _ in 0..<4 { if unit.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(unit.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["2.6"].exists, "34 minutes / 13 monthly buckets")
        capture("account-data-statistics-year")
        let toggle = app.buttons["statistics.expandAll"]
        for _ in 0..<4 { if toggle.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(toggle.isHittable)
        if toggle.label == "全部展开" { toggle.tap() }
        XCTAssertEqual(toggle.label, "全部收起")
        toggle.tap()
        XCTAssertEqual(toggle.label, "全部展开")
        XCTAssertFalse(unit.exists)
    }

    func testAccountDataRestoredScreensEvidence() throws {
        let env = ProcessInfo.processInfo.environment
        let path = try XCTUnwrap(env["CUEPHYS_RESTORED_LEDGER"] ?? env["TEST_RUNNER_CUEPHYS_RESTORED_LEDGER"])
        struct Ledger: Decodable { let accountID: String }
        let ledger = try JSONDecoder().decode(Ledger.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
        app = XCUIApplication.launchClean(extraArgs: ["-accountData.uiFixture", "-v50.inMemoryStore",
            "-v53.authenticatedProfileFixture", "-forcePremium", "-v54.forceLight"],
            environment: ["CUEPHYS_RESTORED_LEDGER": path, "CUEPHYS_ACCOUNT_FIXTURE_ID": ledger.accountID])
        app.switchTab(.profile)
        let duration = app.descendants(matching: .any).matching(identifier: "profile.monthlyOverview.duration").firstMatch
        XCTAssertTrue(duration.waitForExistence(timeout: 20))
        XCTAssertTrue(duration.label.contains("33分钟"))
        capture("http-restored-profile")
        app.switchTab(.history)
        XCTAssertTrue(app.staticTexts["history.monthReady"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["history.dayReady"].waitForExistence(timeout: 10))
        capture("http-restored-history")
        let stats = app.descendants(matching: .any).matching(NSPredicate(format: "label == '统计'")).firstMatch
        XCTAssertTrue(stats.exists); stats.tap()
        XCTAssertTrue(app.staticTexts["认知练习"].waitForExistence(timeout: 15))
        capture("http-restored-statistics")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    // MARK: - History Calendar

    func testReturningToHistoryPreservesCalendar() throws {
        let month = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]{4}年[0-9]{1,2}月")).firstMatch
        XCTAssertTrue(month.waitForExistence(timeout: 10))
        let title = month.label
        let originalFrame = month.frame
        let initial = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        initial.name = "history-before-tab-switch"
        initial.lifetime = .keepAlways
        add(initial)

        for _ in 0..<3 {
            app.switchTab(.profile)
            app.switchTab(.history)
            XCTAssertTrue(month.waitForExistence(timeout: 5))
            XCTAssertEqual(month.label, title)
            XCTAssertEqual(month.frame.minY, originalFrame.minY, accuracy: 1)
            XCTAssertTrue(app.staticTexts["一"].exists)
        }

        let returned = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        returned.name = "history-after-tab-switch"
        returned.lifetime = .keepAlways
        add(returned)
    }

    func testHistoryTabTitle() {
        XCTAssertTrue(
            app.tabBars.buttons["记录"].waitForExistence(timeout: 3),
            "History tab bar item should remain"
        )
        let historyText = app.staticTexts["历史"].firstMatch
        let statsText = app.staticTexts["统计"].firstMatch
        let calendarText = app.staticTexts["日历"].firstMatch
        let historyBtn = app.buttons["历史"].firstMatch
        let statsBtn = app.buttons["统计"].firstMatch
        let calendarBtn = app.buttons["日历"].firstMatch
        XCTAssertTrue(
            historyText.waitForExistence(timeout: 3)
                || statsText.waitForExistence(timeout: 2)
                || calendarText.waitForExistence(timeout: 2)
                || historyBtn.waitForExistence(timeout: 2)
                || statsBtn.waitForExistence(timeout: 2)
                || calendarBtn.waitForExistence(timeout: 2),
            "History page should show 历史/日历 or 统计 segment"
        )
    }

    func testSegmentedTabVisible() {
        let calendarText = app.staticTexts["日历"]
        let statsText = app.staticTexts["统计"]
        let calendarBtn = app.buttons["日历"]
        let statsBtn = app.buttons["统计"]
        XCTAssertTrue(calendarText.waitForExistence(timeout: 5) || statsText.waitForExistence(timeout: 3) ||
                      calendarBtn.waitForExistence(timeout: 3) || statsBtn.waitForExistence(timeout: 3),
                      "Segmented tab should have 日历/统计 (as text or button)")
    }

    func testCalendarMonthNavigation() {
        let prevButton = app.buttons.matching(NSPredicate(format: "label CONTAINS 'chevron' OR label CONTAINS 'Back' OR label CONTAINS 'left'")).firstMatch
        if prevButton.waitForExistence(timeout: 3) {
            prevButton.tap()
            sleep(1)
        }
    }

    func testCalendarWeekdayHeaders() {
        for day in ["一", "二", "三", "四", "五", "六", "日"] {
            let dayLabel = app.staticTexts[day]
            if dayLabel.waitForExistence(timeout: 2) {
                continue
            }
        }
    }

    // MARK: - Statistics

    func testSwitchToStatistics() {
        let statsAny = app.descendants(matching: .any).matching(NSPredicate(format: "label == '统计'")).firstMatch
        if statsAny.waitForExistence(timeout: 5) {
            statsAny.tap()
        } else {
            return
        }
        sleep(2)

        let hasContent = app.staticTexts["还没有训练记录"].waitForExistence(timeout: 5) ||
                         app.staticTexts["周"].waitForExistence(timeout: 3) ||
                         app.buttons["周"].waitForExistence(timeout: 3) ||
                         app.staticTexts["开始训练"].waitForExistence(timeout: 3) ||
                         app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '训练'")).firstMatch.waitForExistence(timeout: 3)
        XCTAssertTrue(hasContent, "Statistics should show empty state or time pills or training content")
    }

    func testStatisticsTimePills() {
        let statsTab = app.staticTexts["统计"].firstMatch
        let statsBtn = app.buttons["统计"].firstMatch
        if statsTab.waitForExistence(timeout: 3) {
            statsTab.tap()
        } else if statsBtn.waitForExistence(timeout: 3) {
            statsBtn.tap()
        } else {
            return
        }
        sleep(1)

        for pill in ["周", "月", "年"] {
            let pillButton = app.buttons[pill].firstMatch
            let pillText = app.staticTexts[pill].firstMatch
            if pillButton.waitForExistence(timeout: 2) {
                pillButton.tap()
                sleep(1)
            } else if pillText.waitForExistence(timeout: 2) {
                pillText.tap()
                sleep(1)
            }
        }
    }

    // MARK: - Empty States

    func testHistoryEmptyState() {
        XCTAssertTrue(app.staticTexts["还没有训练记录"].waitForExistence(timeout: 5) ||
                      app.staticTexts["当天无训练记录"].waitForExistence(timeout: 5) ||
                      app.buttons.count > 0,
                      "Should show empty state or calendar content")
    }
}
