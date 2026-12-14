import XCTest

@MainActor
final class CueLanguageUITests: XCTestCase {
    private let fixture = ["-v50.inMemoryStore", "-forcePremium", "-v54.todayState=single", "-languagePilot.lesson"]
    override func setUpWithError() throws { continueAfterFailure = false }

    private func capture(_ name: String, _ app: XCUIApplication) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = name
        image.lifetime = .keepAlways
        add(image)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ target: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<4 {
            if target.waitForExistence(timeout: 3), target.isHittable { target.tap(); return }
            app.swipeUp()
        }
        XCTFail("Unreachable control \(target)\n\(app.debugDescription.prefix(2400))")
    }

    private func openLanguages(_ app: XCUIApplication, profile: String, general: String) {
        tap(element(app, profile), in: app)
        tap(element(app, general), in: app)
        tap(element(app, "settings.language"), in: app)
        XCTAssertTrue(element(app, "settings.language.system").waitForExistence(timeout: 8))
    }

    private func handleRestPrompt() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let notification = board.alerts.matching(NSPredicate(format: "label CONTAINS[c] 'CuePhys'")).firstMatch
        if notification.waitForExistence(timeout: 3) {
            let grant = notification.buttons.matching(NSPredicate(format: "label IN %@", ["允许", "允許", "Allow"])).firstMatch
            if grant.exists { grant.tap() }
        }
    }

    func testRestAccessibilitySimplified() throws { try checkRestAccessibility("zh-Hans", "组间休息", "最小化组间休息", "完成休息") }
    func testRestAccessibilityTraditional() throws { try checkRestAccessibility("zh-Hant", "組間休息", "最小化組間休息", "結束休息") }
    func testRestAccessibilityEnglish() throws { try checkRestAccessibility("en", "Rest break", "Minimize rest timer", "End rest") }

    func testLargeScoreEnglish() { checkLargeScore("en", "End rest") }
    func testLargeScoreTraditional() { checkLargeScore("zh-Hant", "結束休息") }
    func testLargeScoreSimplified() { checkLargeScore("zh-Hans", "完成休息") }

    // A partially exposed control can report isHittable underneath the floating start button.
    // Move within the real scroll view until the entire control clears both pinned edges.
    private func reveal(_ target: XCUIElement, in app: XCUIApplication, above bottom: XCUIElement,
                        below top: XCUIElement? = nil) {
        XCTAssertTrue(bottom.waitForExistence(timeout: 8))
        let bounds = app.windows.firstMatch.frame
        let record = app.otherElements["pro.authorized"].scrollViews.firstMatch
        let region = top == nil ? bounds : record.frame
        let upper = max(top?.frame.maxY ?? (bounds.minY + 80), region.minY)
        let lower = min(bottom.frame.minY, region.maxY)
        let distance = min(170, (lower - upper) * 0.40)
        for attempt in 0..<12 {
            let exists = target.exists
            let rect = exists ? target.frame : .zero
            if exists, target.isHittable, rect.minY >= upper, rect.maxY <= lower { return }
            let up = rect.isEmpty || rect.maxY > lower || rect.minY >= upper
            if top != nil {
                print("Training scroll \(attempt), area \(region), field \(rect)")
                if attempt % 3 == 0 {
                    if up { record.swipeUp(velocity: 600) } else { record.swipeDown(velocity: 600) }
                } else {
                    let from = record.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: up ? 0.72 : 0.28))
                    let to = record.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: up ? 0.32 : 0.68))
                    from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .default, thenHoldForDuration: 0.2)
                }
                continue
            }
            let y = up ? lower - 36 : upper + 36
            let from = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: bounds.width * 0.38, dy: y - bounds.minY))
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: up ? -distance : distance)),
                       withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        capture("lesson-unreachable", app)
        XCTFail("Could not reveal \(target) between \(upper) and \(lower)")
    }

    private func checkLargeScore(_ code: String, _ finish: String) {
        let app = openRestEntry(code, captureHome: true)
        let progress = element(app, "activeTrainingSetProgress")
        let toolbar = element(app, "activeTraining.minimize")
        let rest = element(app, "activeTraining.rest")
        let made = app.textFields["setInputMade.1"].firstMatch
        let total = app.textFields["setInputTotal.1"].firstMatch
        let row = element(app, "setInputRow.1")
        func shot(_ i: Int) -> String {
            code == "en" ? "Shot \(i) of 7" : (code == "zh-Hant" ? "第 \(i)/7 桿" : "第 \(i)/7 杆")
        }
        XCTAssertEqual(progress.label, shot(1))
        XCTAssertGreaterThan(progress.frame.height, 23)
        let bounds = app.windows.firstMatch.frame
        for id in ["timerToggle", "rest", "more", "minimize", "toolbarMore", "add", "notes", "switch"] {
            let button = element(app, "activeTraining." + id)
            XCTAssertTrue(button.isHittable, id)
            let frame = button.frame
            XCTAssertTrue(bounds.contains(frame), id)
            XCTAssertGreaterThanOrEqual(min(frame.width, frame.height), 44, id)
        }
        reveal(made, in: app, above: toolbar, below: rest)
        capture("lesson-largeGrid-" + code, app)
        XCTAssertEqual(made.label, code == "en" ? "Shot 1, Made" : (code == "zh-Hant" ? "桿1進球" : "杆1进球"))
        XCTAssertTrue(total.isHittable)
        XCTAssertFalse(made.frame.intersects(total.frame))
        XCTAssertGreaterThan(made.frame.height, 44)
        XCTAssertEqual(total.value as? String, "15")
        let scoreHeight = max(made.frame.maxY, total.frame.maxY) - row.frame.minY
        made.tap()
        let two = app.buttons["setNumberKeyboard.2"]
        XCTAssertTrue(two.waitForExistence(timeout: 6))
        two.tap()
        let confirm = app.buttons["setNumberKeyboard.完成"]
        XCTAssertTrue(confirm.isHittable)
        capture("lesson-largeInput-" + code, app)
        XCTAssertEqual(made.value as? String, "2")
        XCTAssertEqual(progress.label, shot(1))
        confirm.tap()
        handleRestPrompt()
        let end = app.buttons[finish].firstMatch
        XCTAssertTrue(end.waitForExistence(timeout: 6))
        end.tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: end)
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 5), .completed)
        XCTAssertEqual(progress.label, shot(2))
        // A visible row title alone is not evidence of both submitted numbers.
        let scroll = app.otherElements["pro.authorized"].scrollViews.firstMatch
        let viewport = scroll.frame
        for attempt in 0..<4 {
            let y = row.frame.minY
            if y >= viewport.minY && y + scoreHeight <= viewport.maxY { break }
            // A full swipe can skip the first card on SE. Start inside the
            // scrolling content and use two independent, short drag endpoints.
            let delta = (viewport.midY - y - scoreHeight / 2) / viewport.height
            let distance = min(abs(delta), attempt.isMultiple(of: 2) ? 0.32 : 0.22)
            let x: CGFloat = attempt.isMultiple(of: 2) ? 0.5 : 0.88
            let start: CGFloat = delta > 0 ? 0.3 : 0.7
            let end = start + (delta > 0 ? distance : -distance)
            let from = scroll.coordinate(withNormalizedOffset: CGVector(dx: x, dy: start))
            let to = scroll.coordinate(withNormalizedOffset: CGVector(dx: x, dy: end))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: 350, thenHoldForDuration: 0.2)
        }
        capture("lesson-largeResult-" + code, app)
        XCTAssertGreaterThanOrEqual(row.frame.minY, viewport.minY)
        XCTAssertLessThanOrEqual(row.frame.minY + scoreHeight, viewport.maxY)
        XCTAssertTrue(row.label.contains("2/15"), row.label)
        XCTAssertFalse(made.exists)
        XCTAssertTrue(app.textFields["setInputMade.2"].firstMatch.exists)
    }

    // The progress element enters the tree before the navigation fade finishes.
    // Observe two real clock changes before using a frame as entry evidence.
    private func openRestEntry(_ code: String, captureHome: Bool = false) -> XCUIApplication {
        let app = XCUIApplication.launchClean(extraArgs: fixture + [
            "-app.language.v1", code, "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01", homeLanguage: captureHome ? code : nil)
        waitForRunningTraining(app)
        XCTAssertTrue(element(app, "activeTraining.rest").isHittable)
        capture("lesson-axTraining-" + code, app)
        return app
    }

    private func waitForRunningTraining(_ app: XCUIApplication) {
        let clock = element(app, "activeTraining.timer")
        XCTAssertTrue(clock.waitForExistence(timeout: 5))
        for _ in 0..<2 {
            let tick = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", clock.label), object: clock)
            XCTAssertEqual(XCTWaiter.wait(for: [tick], timeout: 5), .completed)
        }
    }

    private func checkRestAccessibility(_ code: String, _ title: String, _ collapse: String, _ finish: String) throws {
        let app = openRestEntry(code)
        let rest = element(app, "activeTraining.rest")
        tap(rest, in: app)
        handleRestPrompt()
        let heading = app.staticTexts[title].firstMatch
        let minimize = app.buttons[collapse].firstMatch
        let done = app.buttons[finish].firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        XCTAssertTrue(minimize.isHittable)
        let add = app.buttons["+30S"].firstMatch
        capture("lesson-axRest-" + code, app)
        // Fixed 17 pt text also passes a reachability-only check on this device.
        XCTAssertGreaterThan(heading.frame.height, 25)
        XCTAssertLessThanOrEqual(add.frame.maxY, done.frame.minY)
        for button in [minimize, add, done] {
            XCTAssertGreaterThanOrEqual(min(button.frame.width, button.frame.height), 44)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(button.frame), "\(code): \(button.frame)")
        }
        let remaining = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        XCTAssertGreaterThan(remaining, 0)
        tap(app.buttons["+30S"].firstMatch, in: app)
        let extended = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        XCTAssertGreaterThan(extended, remaining + 15)
        XCTAssertLessThanOrEqual(extended, remaining + 30)
        // Take the frame after a full tick rather than during the +30 numeric transition.
        let tick = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", rest.label), object: rest)
        XCTAssertEqual(XCTWaiter.wait(for: [tick], timeout: 5), .completed)
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        capture("lesson-axExtended-" + code, app)
        tap(minimize, in: app)
        let pill = app.buttons["activeTraining.restPill"].firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 5))
        XCTAssertFalse(element(app, "minimizedTraining.resume").exists)
        capture("lesson-axPill-" + code, app)
        let before = pill.frame
        pill.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.45)))
        let window = app.windows.firstMatch.frame
        let docked = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            pill.exists && pill.frame.maxY < before.minY && abs(window.maxX - pill.frame.maxX - 12) < 1
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [docked], timeout: 5), .completed)
        capture("lesson-axDocked-" + code, app)
        tap(pill, in: app)
        tap(done, in: app)
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
        XCTAssertFalse(pill.exists)
        XCTAssertTrue(element(app, "activeTrainingSetProgress").exists)
        capture("lesson-axReturned-" + code, app)
    }

    func testRestResumeFromScheduleRow() throws {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", "en"])
        let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        enterFocusedDrill(app, id: id)
        let rest = element(app, "activeTraining.rest")
        tap(rest, in: app)
        handleRestPrompt()
        for _ in 0..<2 { tap(app.buttons["+30S"].firstMatch, in: app) }
        let start = Date()
        let remaining = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        tap(app.buttons["Minimize rest timer"].firstMatch, in: app)
        tap(element(app, "activeTraining.minimize"), in: app)
        let floating = element(app, "minimizedTraining.resume")
        XCTAssertTrue(floating.waitForExistence(timeout: 8))
        let row = element(app, id)
        let action = element(app, id + ".start")
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        if !action.exists { tap(row, in: app) }
        XCTAssertTrue(action.waitForExistence(timeout: 5))
        if action.frame.intersects(floating.frame) {
            floating.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.35)))
        }
        capture("lesson-rowResume-en", app)
        XCTAssertTrue(row.label.contains("In progress"), row.label)
        XCTAssertEqual(action.label, "Resume training")
        XCTAssertFalse(action.frame.intersects(floating.frame))
        tap(action, in: app)
        XCTAssertTrue(app.buttons["End rest"].firstMatch.waitForExistence(timeout: 8))
        let left = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        XCTAssertEqual(Double(remaining - left), Date().timeIntervalSince(start), accuracy: 3)
        XCTAssertGreaterThan(left, 60)
        XCTAssertEqual(element(app, "activeTrainingSetProgress").label, "Shot 1 of 7")
        capture("lesson-rowRestored-en", app)
        tap(app.buttons["End rest"].firstMatch, in: app)
    }

    func testRestNotificationUsesNewLanguage() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        // A previous navigation test can fail while a manual language remains selected.
        // Restore the fixture's system preference through the real settings screen.
        if !element(app, "动作库").waitForExistence(timeout: 5) {
            let english = element(app, "Drills").exists
            openLanguages(app, profile: english ? "Profile" : "我的", general: english ? "General" : "一般設定")
            tap(element(app, "settings.language.system"), in: app)
            XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
            app.terminate()
            app.launch()
        }
        XCTAssertTrue(element(app, "动作库").waitForExistence(timeout: 12))
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let rest = element(app, "activeTraining.rest")
        tap(rest, in: app)
        handleRestPrompt()
        tap(app.buttons["最小化组间休息"].firstMatch, in: app)
        tap(element(app, "activeTraining.minimize"), in: app)
        openLanguages(app, profile: "我的", general: "通用设置")
        tap(element(app, "settings.language.en"), in: app)
        XCTAssertTrue(app.navigationBars["Language"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let notification = board.staticTexts["Rest break over"].firstMatch
        XCTAssertTrue(notification.waitForExistence(timeout: 70))
        let body = board.staticTexts["You’re ready for the next set."].firstMatch
        XCTAssertTrue(body.waitForExistence(timeout: 3))
        // The accessibility tree can precede the banner's slide-in animation.
        RunLoop.current.run(until: Date().addingTimeInterval(0.75))
        capture("lesson-deliveredRest-en", board)
        XCTAssertTrue(notification.exists && body.exists)
        XCTAssertFalse(board.staticTexts["组间休息结束"].firstMatch.exists)
        app.activate()
        tap(element(app, "minimizedTraining.resume"), in: app)
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        XCTAssertEqual(rest.label, "Rest interval")
        XCTAssertFalse(app.buttons["+30S"].exists)
        tap(element(app, "activeTraining.minimize"), in: app)
        tap(element(app, "settings.language.system"), in: app)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
    }

    func testRestSessionFollowsLanguage() throws {
        try changeLanguageDuringRest(inspectActivity: false)
    }

    func testRestActivityFollowsLanguage() throws {
        try changeLanguageDuringRest(inspectActivity: true)
    }

    private func changeLanguageDuringRest(inspectActivity: Bool) throws {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let rest = element(app, "activeTraining.rest")
        let extend = app.buttons["+30S"].firstMatch
        let resume = element(app, "minimizedTraining.resume")
        tap(rest, in: app)
        handleRestPrompt()
        for _ in 0..<4 { tap(extend, in: app) }
        let start = Date()
        let remaining = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        XCTAssertGreaterThan(remaining, 120)
        capture("lesson-restSession-zh-Hans", app)

        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func notifications(_ code: String, title: String, drill: String) {
            XCUIDevice.shared.press(.home)
            XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.005))
                .press(forDuration: 0.1, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.8)))
            if code == "zh-Hans" {
                let grant = board.buttons.matching(NSPredicate(format: "label IN %@",
                    ["始终允许", "一律允許", "Always Allow", "允许", "允許", "Allow"])).firstMatch
                if grant.waitForExistence(timeout: 3), board.debugDescription.contains("CuePhys") { grant.tap() }
            }
            let shown = board.staticTexts[title].firstMatch.waitForExistence(timeout: 6)
            capture("lesson-systemRest-" + code, board)
            XCTAssertTrue(shown)
            XCTAssertTrue(board.staticTexts[drill].firstMatch.exists)
            // This selector runs on a phone with Dynamic Island.
            XCUIDevice.shared.press(.home)
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                board.icons.allElementsBoundByIndex.contains { $0.isHittable }
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed)
            capture("lesson-compactRest-" + code, board)
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1)
            let expanded = board.staticTexts[title].firstMatch.waitForExistence(timeout: 5)
            capture("lesson-islandRest-" + code, board)
            XCTAssertTrue(expanded)
            app.activate()
        }

        if inspectActivity { notifications("zh-Hans", title: "组间休息", drill: "定杆停点") }
        var collapse = "最小化组间休息"
        for (code, title, label, prefix, next) in [
            ("zh-Hant", "語言", "組間休息", "繼續訓練", "最小化組間休息"),
            ("en", "Language", "Rest break", "Resume training", "Minimize rest timer")
        ] {
            tap(app.buttons[collapse].firstMatch, in: app)
            tap(element(app, "activeTraining.minimize"), in: app)
            XCTAssertTrue(resume.waitForExistence(timeout: 8))
            if code == "zh-Hant" { openLanguages(app, profile: "我的", general: "通用设置") }
            tap(element(app, "settings.language." + code), in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            capture("lesson-restLanguage-" + code, app)
            XCTAssertTrue(resume.label.hasPrefix(prefix), resume.label)
            tap(resume, in: app)
            XCTAssertTrue(app.staticTexts[label].firstMatch.waitForExistence(timeout: 8))
            capture("lesson-restSession-" + code, app)
            let left = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
            XCTAssertEqual(Double(remaining - left), Date().timeIntervalSince(start), accuracy: 3)
            XCTAssertEqual(extend.label, code == "en" ? "Add 30 seconds to rest" : "增加 30 秒休息時間")
            if inspectActivity { notifications(code, title: label, drill: code == "en" ? "Stop Shots" : "定桿停點") }
            collapse = next
        }
        tap(app.buttons["End rest"].firstMatch, in: app)
        XCTAssertTrue(extend.waitForNonExistence(timeout: 5))
        XCTAssertEqual(element(app, "activeTrainingSetProgress").label, "Shot 1 of 7")
        tap(element(app, "activeTraining.minimize"), in: app)
        tap(element(app, "settings.language.system"), in: app)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
    }

    func testNativeLanguageBackTitle() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        openLanguages(app, profile: "我的", general: "通用设置")
        for (code, title, previous) in [("zh-Hant", "語言", "一般設定"), ("en", "Language", "General"), ("system", "语言", "通用设置")] {
            tap(element(app, "settings.language." + code), in: app)
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 5))
            let back = bar.buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            let lang = code == "system" ? "zh-Hans" : code
            capture("lesson-nativeBack-" + lang, app)
            XCTAssertEqual(back.label, previous)
            if #available(iOS 26, *) {
                XCTAssertEqual(back.frame.width, 44, accuracy: 1)
                XCTAssertGreaterThanOrEqual(back.frame.height, 44)
            }
            back.tap()
            XCTAssertTrue(app.navigationBars[previous].waitForExistence(timeout: 5))
            capture("lesson-nativeGeneral-" + lang, app)
            if code != "system" { tap(element(app, "settings.language"), in: app) }
        }
    }

    func testLanguageSwitchPersistsAndReturnsToSystem() throws {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        openLanguages(app, profile: "我的", general: "通用设置")
        for (id, title) in [("zh-Hans", "语言"), ("zh-Hant", "語言"), ("en", "Language")] {
            let choice = element(app, "settings.language." + id)
            tap(choice, in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            XCTAssertTrue(choice.isSelected)
            capture("language-" + id, app)
        }
        app.terminate()
        app.launch()
        XCTAssertTrue(element(app, "Drills").waitForExistence(timeout: 18))
        capture("language-relaunch", app)
        openLanguages(app, profile: "Profile", general: "General")
        tap(element(app, "settings.language.system"), in: app)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(element(app, "动作库").waitForExistence(timeout: 18))

        // Change only Apple's language list. Keep the region and the saved "system" option.
        let index = try XCTUnwrap(app.launchArguments.firstIndex(of: "-AppleLanguages")) + 1
        for (name, preferences, traditional) in [
            ("TW", #"("zh-TW")"#, true), ("HK", #"("zh-HK")"#, true),
            ("English", "(en)", false), ("Second", #"(fr,"zh-TW",en)"#, true)
        ] {
            app.terminate()
            app.launchArguments[index] = preferences
            app.launch()
            XCTAssertTrue(element(app, traditional ? "動作庫" : "Drills").waitForExistence(timeout: 18), name)
            openLanguages(app, profile: traditional ? "我的" : "Profile", general: traditional ? "一般設定" : "General")
            let system = element(app, "settings.language.system")
            XCTAssertTrue(system.isSelected)
            XCTAssertEqual(system.label, traditional ? "跟隨系統" : "System default")
            XCTAssertTrue(app.navigationBars[traditional ? "語言" : "Language"].exists)
            capture("lesson-system" + name + (traditional ? "-zh-Hant" : "-en"), app)
        }
    }

    func testPlanComposerAtLargestEnglishSize() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-deeplink.planDetail=plan_beginner",
            "-v54.planState=current", "-app.language.v1", "en",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        let cta = app.buttons["planDetail.primaryCTA"].firstMatch
        XCTAssertTrue(cta.waitForExistence(timeout: 15))
        XCTAssertEqual(cta.label, "Plan today")
        XCTAssertTrue(cta.isHittable)
        capture("lesson-largePlan-en", app)
        let name = app.staticTexts.matching(NSPredicate(format: "label == %@", "Fundamentals")).firstMatch
        XCTAssertTrue(name.isHittable)
        // On the SE at AX5 a two-line "Fundamenta / ls" was 137.5 pt tall.
        XCTAssertLessThan(name.frame.height, 80, "Keep this single plan name intact")
        XCTAssertLessThanOrEqual(name.frame.maxX, app.windows.firstMatch.frame.maxX - 12)
        cta.tap()
        let action = app.buttons["planDetail.addToToday"].firstMatch
        XCTAssertTrue(action.waitForExistence(timeout: 8))
        XCTAssertTrue(action.isEnabled && action.isHittable)
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(list.frame.height, 44)
        capture("lesson-largeArrange-en", app)
        let summary = element(app, "planDetail.arrangementSummary")
        for _ in 0..<12 {
            if summary.exists && summary.isHittable && summary.frame.maxY <= action.frame.minY { break }
            list.swipeUp()
        }
        capture("lesson-largeSelection-en", app)
        XCTAssertTrue(summary.label.contains("1"), summary.label)
        XCTAssertTrue(summary.isHittable)
        XCTAssertLessThanOrEqual(summary.frame.maxY, action.frame.minY + 1)
        XCTAssertTrue(action.isEnabled && action.isHittable)
        tap(app.buttons["planDetail.cancelArrangement"].firstMatch, in: app)
        XCTAssertTrue(cta.waitForExistence(timeout: 8))
    }

    func testDiagonalLessonTitlesInComposer() {
        for (code, basics, check) in [
            ("zh-Hans", "五分点入门", "五分点检验"),
            ("zh-Hant", "對角線控球入門", "對角線控球檢測"),
            ("en", "Diagonal Shot Basics", "Diagonal Shot Check")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-deeplink.planDetail=plan_beginner",
                "-v54.planState=current", "-app.language.v1", code
            ])
            let cta = app.buttons["planDetail.primaryCTA"].firstMatch
            XCTAssertTrue(cta.waitForExistence(timeout: 15))
            cta.tap()
            let action = app.buttons["planDetail.addToToday"].firstMatch
            XCTAssertTrue(action.waitForExistence(timeout: 8))
            let prefix = "planDetail.select.plan_beginner.stage03.lesson0"
            let second = app.buttons[prefix + "2"].firstMatch
            let third = app.buttons[prefix + "3"].firstMatch
            let list = app.collectionViews.firstMatch
            XCTAssertTrue(list.waitForExistence(timeout: 5))
            for _ in 0..<6 {
                if third.exists && third.isHittable && third.frame.maxY <= action.frame.minY { break }
                list.swipeUp()
            }
            capture("lesson-diagonal-" + code, app)
            XCTAssertTrue(second.isHittable && third.isHittable)
            XCTAssertTrue(second.label.hasPrefix(basics), second.label)
            XCTAssertTrue(third.label.hasPrefix(check), third.label)
            XCTAssertTrue(action.isEnabled)
            app.terminate()
        }
    }

    func testTemplateDeletionFailurePreservesUserTitle() {
        for (code, manage, delete, cancel, warning, failed) in [
            ("zh-Hans", "管理模版，测试名字", "删除", "取消",
             "确定要删除「测试名字」吗？此操作不可撤销。", "删除失败，请稍后重试"),
            ("zh-Hant", "管理範本，测试名字", "刪除", "取消",
             "確定要刪除「测试名字」嗎？此操作無法復原。", "無法刪除範本，請稍後再試"),
            ("en", "Manage template, 测试名字", "Delete", "Cancel",
             "Delete “测试名字”? This can’t be undone.", "Couldn’t delete the template. Try again later.")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=templateCard", "-v54.templateCount=1",
                "-languagePilot.templateSaveFailure", "-app.language.v1", code
            ])
            let menu = app.buttons["trainingHome.template.menu.11111111-2222-3333-4444-555555555555"].firstMatch
            let start = element(app, "trainingHome.startTraining")
            XCTAssertTrue(start.waitForExistence(timeout: 15))
            let shelf = app.buttons["trainingHome.templates"].firstMatch
            reveal(shelf, in: app, above: start)
            XCTAssertEqual(shelf.label, code == "en" ? "My templates" : code == "zh-Hant" ? "我的範本" : "我的模版")
            shelf.tap()
            reveal(menu, in: app, above: start)
            XCTAssertEqual(menu.label, manage)
            let editID = "trainingHome.template.edit.11111111-2222-3333-4444-555555555555"
            let edit = app.buttons[editID].firstMatch
            // The menu alone can be visible while the floating start action
            // covers the practice count at the bottom of the same card.
            reveal(edit, in: app, above: start)
            let title = code == "en" ? "Edit template, 测试名字" : code == "zh-Hant" ? "編輯範本，测试名字" : "编辑模版，测试名字"
            let practiced = code == "en" ? "Practiced 3 times" : code == "zh-Hant" ? "已練習 3 次" : "已练 3 次"
            let scheduled = code == "en" ? "Scheduled today" : code == "zh-Hant" ? "已排入今日訓練" : "已在今日安排"
            XCTAssertEqual(app.buttons[editID + ".cover"].firstMatch.label, title)
            let status = app.staticTexts.matching(identifier: editID + ".status")
            for text in [scheduled, practiced] {
                let item = status.matching(NSPredicate(format: "label == %@", text)).firstMatch
                XCTAssertTrue(item.waitForExistence(timeout: 3))
                let frame = item.frame
                XCTAssertGreaterThanOrEqual(frame.minX, 0)
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX)
                XCTAssertLessThanOrEqual(frame.maxY, start.frame.minY)
            }
            let editName = edit.label
            XCTAssertTrue(editName.hasPrefix(title) && editName.contains("半台直线球") && editName.hasSuffix(practiced))
            for confirm in [false, true] {
                tap(menu, in: app)
                tap(app.buttons[delete].firstMatch, in: app)
                let message = app.staticTexts[warning].firstMatch
                XCTAssertTrue(message.waitForExistence(timeout: 5))
                if !confirm { capture("lesson-templateConfirm-" + code, app) }
                tap(app.buttons[confirm ? delete : cancel].firstMatch, in: app)
                let toast = app.staticTexts[failed].firstMatch
                if confirm {
                    XCTAssertTrue(toast.waitForExistence(timeout: 3))
                    capture("lesson-templateFailure-" + code, app)
                    XCTAssertLessThanOrEqual(edit.frame.maxY, start.frame.minY)
                }
                XCTAssertTrue(message.waitForNonExistence(timeout: 5))
                XCTAssertTrue(menu.waitForExistence(timeout: 5))
                XCTAssertEqual(menu.label, manage)
            }
            tap(menu, in: app)
            XCTAssertTrue(app.buttons[delete].firstMatch.waitForExistence(timeout: 5))
            capture("lesson-templateKept-" + code, app)
            app.terminate()
        }
    }

    func testPlanHomeEnglish() { checkPlanHome("en", "Introductory", "Fundamentals", "Plan today", "Stop Shots", "Current", "Add to today’s schedule") }
    func testPlanHomeTraditional() { checkPlanHome("zh-Hant", "入門", "基本功", "安排今天", "定桿停點", "目前", "加入今日安排") }
    func testPlanHomeSimplified() { checkPlanHome("zh-Hans", "入门", "基本功", "编排今天", "定杆停点", "当前", "加入今日安排") }

    private func checkPlanHome(_ code: String, _ level: String, _ plan: String, _ arrange: String,
                               _ drill: String, _ current: String, _ add: String) {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=suggestion", "-languagePilot.lesson",
            "-app.language.v1", code
        ])
        let top = app.buttons["trainingHome.suggestion"].firstMatch
        XCTAssertTrue(top.waitForExistence(timeout: 15))
        let bottom = element(app, "trainingHome.freeTraining")
        let filter = app.buttons["filterChip_入门"].firstMatch
        reveal(filter, in: app, above: bottom)
        XCTAssertEqual(filter.label, level)
        filter.tap()
        XCTAssertTrue(filter.isSelected)
        let poster = app.buttons["planPoster-plan_beginner"].firstMatch
        reveal(poster, in: app, above: bottom)
        capture("lesson-browse-" + code, app)
        XCTAssertTrue(poster.label.contains(plan), poster.label)
        poster.tap()
        let cta = app.buttons["planDetail.primaryCTA"].firstMatch
        XCTAssertTrue(cta.waitForExistence(timeout: 15))
        capture("lesson-plan-" + code, app)
        XCTAssertEqual(cta.label, arrange)
        let back = app.navigationBars.buttons.firstMatch
        let backTitle = code == "en" ? "Back" : "返回"
        XCTAssertEqual(back.label, backTitle)
        XCTAssertTrue(cta.isHittable && cta.frame.height >= 44)
        for ordinal in ["01", "02"] {
            let stage = app.buttons["planStage-plan_beginner.stage" + ordinal].firstMatch
            reveal(stage, in: app, above: cta)
            stage.tap()
            XCTAssertEqual(stage.value as? String, code == "en" ? "Collapsed" : code == "zh-Hant" ? "已收合" : "已收起")
        }
        let lessonID = "plan_beginner.stage03.lesson01"
        let lesson = element(app, "planDetail.lesson." + lessonID)
        reveal(element(app, "planLessonTitle-" + lessonID), in: app, above: cta)
        capture("lesson-stage-" + code, app)
        XCTAssertTrue(lesson.label.contains(drill) && lesson.label.contains(current), lesson.label)
        for (id, dose) in [("drill_c001", "5 × 10"), ("drill_c010", "7 × 15")] {
            let row = app.buttons["planDrillRow-" + id].firstMatch
            reveal(row, in: app, above: cta)
            XCTAssertTrue(row.label.contains(dose), row.label)
            if id == "drill_c010" { XCTAssertTrue(row.label.contains(drill), row.label) }
        }
        capture("lesson-dose-" + code, app)
        cta.tap()
        let action = app.buttons["planDetail.addToToday"].firstMatch
        XCTAssertTrue(action.waitForExistence(timeout: 8))
        XCTAssertEqual(action.label, add)
        XCTAssertTrue(action.isEnabled && action.isHittable)
        let summary = element(app, "planDetail.arrangementSummary")
        XCTAssertTrue(summary.label.contains("1"), summary.label)
        let choice = app.buttons["planDetail.select." + lessonID].firstMatch
        for _ in 0..<5 {
            if choice.exists && choice.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(choice.isHittable)
        XCTAssertTrue(choice.label.contains(drill) && choice.label.contains(current), choice.label)
        capture("lesson-arrange-" + code, app)
        choice.tap()
        XCTAssertFalse(action.isEnabled)
        choice.tap()
        XCTAssertTrue(action.isEnabled)
        action.tap()
        XCTAssertTrue(action.waitForNonExistence(timeout: 8))
        XCTAssertEqual(back.label, backTitle)
        back.tap()
        let id = "trainingHome.scheduleItem." + lessonID
        XCTAssertTrue(element(app, id).waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: id).count, 1)
        XCTAssertTrue(filter.isSelected)
        XCTAssertFalse(top.exists)
        capture("lesson-arranged-" + code, app)
    }

    func testStoredRecordLabelsAndDisclosure() {
        for (code, suffix, status, expanded, title) in [
            ("zh-Hans", "模版", "已完成", "已展开", "查看训练记录"),
            ("zh-Hant", "範本", "已完成", "已展開", "查看訓練紀錄"),
            ("en", "Template", "Completed", "Expanded", "View training record")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=unifiedHistory", "-app.language.v1", code
            ])
            let saved = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@",
                "trainingHome.savedTraining.", "赛前热身 · " + suffix)).firstMatch
            XCTAssertTrue(saved.waitForExistence(timeout: 15))
            let bottom = element(app, "trainingHome.startTraining")
            reveal(saved, in: app, above: bottom)
            XCTAssertTrue(saved.label.hasSuffix(status), saved.label)
            let detail = app.buttons[saved.identifier + ".detail"].firstMatch
            XCTAssertFalse(detail.exists)
            capture("lesson-saved-" + code, app)
            saved.tap()
            reveal(detail, in: app, above: bottom)
            XCTAssertEqual(saved.value as? String, expanded)
            XCTAssertEqual(detail.label, title)
            XCTAssertFalse(element(app, "activeTraining.timer").exists)
            capture("lesson-record-" + code, app)
            detail.tap()
            XCTAssertTrue(element(app, "trainingDetail.close").waitForExistence(timeout: 8))
            capture("lesson-savedDetail-" + code, app)
            let category = code == "en" ? "Fundamentals" : code == "zh-Hant" ? "基本功訓練" : "基础功训练"
            XCTAssertEqual(element(app, "trainingDetail.title").label, category)
            let source = app.buttons["trainingDetail.sourceBreadcrumb"].firstMatch
            XCTAssertTrue(source.isEnabled && source.isHittable)
            XCTAssertTrue(source.label.contains("赛前热身"), source.label)
            app.terminate()
        }
    }

    func testCarryYesterdayPreservesSourceLesson() {
        for (code, day) in [("zh-Hans", "昨日"), ("zh-Hant", "昨天"), ("en", "yesterday")] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=yesterday", "-languagePilot.lesson",
                "-app.language.v1", code
            ])
            let carry = app.buttons["trainingHome.carryYesterday"].firstMatch
            let lessonID = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
            XCTAssertTrue(carry.waitForExistence(timeout: 15))
            XCTAssertTrue(carry.label.contains(day), carry.label)
            XCTAssertFalse(element(app, lessonID).exists)
            capture("lesson-yesterday-" + code, app)
            tap(carry, in: app)
            XCTAssertTrue(element(app, lessonID).waitForExistence(timeout: 10))
            XCTAssertEqual(app.buttons.matching(identifier: lessonID).count, 1)
            XCTAssertTrue(carry.waitForNonExistence(timeout: 6))
            XCTAssertTrue(element(app, "trainingHome.startTraining").isHittable)
            capture("lesson-carried-" + code, app)
            app.terminate()
        }
    }

    func testSuggestedLessonSchedulesOnce() {
        for (code, pending, planned, add, name) in [
            ("zh-Hans", "今日训练待安排", "今日训练已安排", "加入今日安排", "定杆停点"),
            ("zh-Hant", "今日訓練待安排", "已安排今日訓練", "加入今日安排", "定桿停點"),
            ("en", "No training scheduled yet", "Training scheduled for today", "Add to today’s schedule", "Stop Shots")
        ] {
            let args = fixture.filter { !$0.hasPrefix("-v54.todayState=") }
            let app = XCUIApplication.launchClean(extraArgs: args + ["-v54.todayState=suggestion", "-app.language.v1", code])
            let suggestion = app.buttons["trainingHome.suggestion"].firstMatch
            let state = element(app, "trainingHome.slogan")
            let free = element(app, "trainingHome.freeTraining")
            let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
            XCTAssertTrue(suggestion.waitForExistence(timeout: 15))
            XCTAssertEqual(state.label, pending)
            XCTAssertFalse(element(app, id).exists)
            capture("lesson-suggest-" + code, app)
            reveal(suggestion, in: app, above: free)
            suggestion.tap()
            let action = element(app, "trainingHome.suggestion.start")
            XCTAssertTrue(action.waitForExistence(timeout: 6))
            reveal(action, in: app, above: free)
            capture("lesson-adding-" + code, app)
            XCTAssertEqual(action.label, add)
            let focus = element(app, "trainingHome.drillDetail.drill_c010")
            XCTAssertTrue(focus.label.contains(name), focus.label)
            action.tap()
            let scheduled = element(app, id)
            XCTAssertTrue(scheduled.waitForExistence(timeout: 8))
            XCTAssertEqual(state.label, planned)
            XCTAssertFalse(suggestion.exists)
            XCTAssertEqual(app.buttons.matching(identifier: id).count, 1)
            XCTAssertTrue(element(app, "trainingHome.startTraining").isHittable)
            capture("lesson-planned-" + code, app)
            app.terminate()
        }
    }

    func testWeeklyChallengeStatesAndRotation() {
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        for (code, title, running, completed, game) in [
            ("zh-Hans", "每日清台", "进行中", "已完成", "中八"),
            ("zh-Hant", "每日清檯", "進行中", "已完成", "中式八號球"),
            ("en", "Daily Runout", "In progress", "Completed", "Chinese 8-Ball")
        ] {
            for (seed, status) in [("progress", running), ("completed", completed)] {
                var args = fixture + ["-app.language.v1", code, "-dailyClearance.seedHomeState=" + seed]
                if seed == "completed" { args.append("-v49.forceLight") }
                let app = XCUIApplication.launchClean(extraArgs: args)
                let entry = app.buttons["trainingHome.dailyClearance"].firstMatch
                let heading = element(app, "trainingHome.weeklyTitle")
                XCTAssertTrue(entry.waitForExistence(timeout: 12))
                let current = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", status), object: entry)
                XCTAssertEqual(XCTWaiter.wait(for: [current], timeout: 6), .completed, entry.label)
                let label = entry.label
                XCTAssertTrue(label.hasPrefix(title) && label.contains(game), label)
                for wide in pad ? [false, true] : [false] {
                    if pad { orientPad(app, landscape: wide) }
                    XCTAssertTrue(entry.isHittable)
                    XCTAssertEqual(entry.label, label)
                    XCTAssertGreaterThanOrEqual(entry.frame.height, 44)
                    XCTAssertFalse(entry.frame.intersects(heading.frame))
                    XCTAssertTrue(app.windows.firstMatch.frame.contains(entry.frame))
                    capture("lesson-" + seed + (wide ? "Wide-" : "-") + code, app)
                }
                if pad { orientPad(app, landscape: false) }
                app.terminate()
            }
        }
    }

    func testGuideFormationFallbackAndReturn() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-deeplink.drillDetail=drill_c076", "-app.language.v1", "en"
        ])
        XCTAssertTrue(app.staticTexts["小角度带塞"].waitForExistence(timeout: 15))
        tap(app.buttons["查看精讲"].firstMatch, in: app)
        let picker = app.segmentedControls["tutorialFormationPicker"].firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 12))
        XCTAssertEqual(picker.buttons.count, 2)
        let fallback = element(app, "tutorialTranslationFallback")
        XCTAssertTrue(fallback.waitForExistence(timeout: 5))
        XCTAssertEqual(fallback.label, "This guide is currently available in Simplified Chinese.")
        let current = app.staticTexts["tutorialSelectedFormation"].firstMatch
        if app.windows.firstMatch.frame.width <= 375 {
            XCTAssertTrue(current.waitForExistence(timeout: 4))
        }
        capture("lesson-fallback-en", app)
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad { orientPad(app, landscape: true) }
        defer { if pad && XCUIDevice.shared.orientation.isLandscape { orientPad(app, landscape: false) } }
        for (index, scene) in [(0, "middle"), (1, "corner"), (0, "return")] {
            let choice = picker.buttons.element(boundBy: index)
            if !choice.isSelected { choice.tap() }
            // SwiftUI passes the section's identifier to its poster button on iOS 17.
            let titles = ["第一杆：8号球 · 左侧中袋", "第一杆：8号球 · 左下角袋"]
            let title = titles[index]
            if current.exists {
                XCTAssertEqual(current.label, index == 0 ? "球形1：左侧中袋·左右塞对打" : "球形2：左下角袋·左右塞对打")
            }
            let poster = app.buttons["tutorialSection_" + title].firstMatch
            let heading = app.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch
            XCTAssertTrue(poster.waitForExistence(timeout: 8))
            XCTAssertEqual(poster.label, title)
            XCTAssertFalse(app.buttons["tutorialSection_" + titles[1 - index]].firstMatch.exists)
            let top = (current.exists ? current.frame : picker.frame).maxY + 32
            let bottom = app.windows.firstMatch.frame.maxY - 80
            for _ in 0..<12 {
                let distance = heading.frame.minY - top
                if distance >= -10, heading.isHittable, poster.isHittable, poster.frame.minY < bottom { break }
                let travel = min(0.8 * (bottom - top), abs(distance))
                let origin = app.coordinate(withNormalizedOffset: .zero).withOffset(
                    CGVector(dx: 22, dy: distance > 0 ? bottom : top))
                origin.press(forDuration: 0.05, thenDragTo: origin.withOffset(
                    CGVector(dx: 0, dy: distance > 0 ? -travel : travel)),
                    withVelocity: .slow, thenHoldForDuration: 0.22)
            }
            XCTAssertTrue(heading.isHittable)
            XCTAssertTrue(poster.isHittable)
            capture("lesson-" + scene + (pad ? "Wide-en" : "-en"), app)
        }
        if pad {
            orientPad(app, landscape: false)
            XCTAssertTrue(picker.buttons.element(boundBy: 0).isSelected)
            XCTAssertTrue(app.buttons["tutorialSection_第一杆：8号球 · 左侧中袋"].firstMatch.exists)
            capture("lesson-rotatedBack-en", app)
        }
    }

    func testLibraryDetailAndTutorialNavigation() {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", "zh-Hans"])
        app.switchTab(.drillLibrary)
        let field = app.textFields["搜索动作"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        field.typeText("定杆停点")
        tap(element(app, "drillCard_drill_c010"), in: app)
        let guide = app.buttons["查看精讲"].firstMatch
        XCTAssertTrue(guide.waitForExistence(timeout: 18))
        capture("library-detail", app)
        tap(guide, in: app)
        XCTAssertTrue(element(app, "tutorialScrollBottomButton").waitForExistence(timeout: 10))
        capture("library-guide", app)
        let heading = app.staticTexts.matching(identifier: "tutorialSection_第一杆：8号球 · 左下角袋").firstMatch
        for _ in 0..<8 {
            let distance = heading.exists ? heading.frame.minY - 135 : 300
            if abs(distance) < 55 { break }
            let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: distance > 0 ? 0.75 : 0.3))
            origin.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: 0, dy: max(-360, min(300, -distance)))), withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        XCTAssertTrue(heading.isHittable)
        capture("library-shot", app)
        app.navigationBars.firstMatch.buttons.firstMatch.tap()
        XCTAssertTrue(guide.waitForExistence(timeout: 8))
    }

    func testEnglishScoreGrid() { checkPilotGrid("en", lesson: "Stop Shots", first: "Shot 1, 0/15 shots") }
    func testTraditionalScoreGrid() { checkPilotGrid("zh-Hant", lesson: "定桿停點", first: "桿1, 0/15球") }
    func testSimplifiedScoreGrid() { checkPilotGrid("zh-Hans", lesson: "第 1 课", first: "杆1, 0/15球") }

    private func checkWeekHeader(_ app: XCUIApplication, _ code: String) {
        let expected = code == "en" ? ("This week", "Daily Runout", "Today’s schedule") :
            (code == "zh-Hant" ? ("本週訓練", "每日清檯", "今日安排") : ("本周训练", "每日清台", "今日安排"))
        let daily = element(app, "trainingHome.dailyClearance")
        XCTAssertEqual(element(app, "trainingHome.weeklyTitle").label, expected.0)
        XCTAssertTrue(daily.label.hasPrefix(expected.1), daily.label)
        XCTAssertTrue(daily.isHittable)
        XCTAssertGreaterThanOrEqual(daily.frame.height, 44)
        let week = element(app, "trainingHome.weeklyProgress")
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", expected.0), object: week)
        XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 5), .completed, week.label)
        XCTAssertTrue(week.label.contains("0 / 3"), week.label)
        XCTAssertEqual(element(app, "trainingHome.todaySchedule").label, expected.2)
        let summary = element(app, "trainingHome.todaySummary")
        XCTAssertTrue(summary.label.contains("0 / 2") && summary.label.contains("70"), summary.label)
    }

    // The ordinary grid combines each row for VoiceOver. The column width grows
    // with the window, while the editable area stays 44 pt wide.
    private func tapMadeCell(_ row: XCUIElement, in app: XCUIApplication) {
        let header = app.staticTexts.matching(NSPredicate(
            format: "label IN %@", ["进球", "進球", "Made"]
        )).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        let point = CGPoint(x: header.frame.midX, y: row.frame.midY)
        XCTAssertTrue(row.frame.contains(point))
        XCTAssertTrue(app.windows.firstMatch.frame.contains(point))
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: point.x - app.frame.minX, dy: point.y - app.frame.minY)).tap()
    }

    private func checkPilotGrid(_ language: String, lesson: String, first: String) {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", language])
        let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        let header = element(app, id)
        XCTAssertTrue(header.waitForExistence(timeout: 15))
        capture("lesson-home-" + language, app)
        checkWeekHeader(app, language)
        XCTAssertTrue(header.label.contains(lesson), header.label)
        header.tap()
        let start = element(app, id + ".start")
        let floating = element(app, "trainingHome.startTraining")
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        XCTAssertTrue(floating.waitForExistence(timeout: 8))
        capture("lesson-open-" + language, app)
        let anchor = app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.60))
        for _ in 0..<4 {
            if start.isHittable && start.frame.maxY <= floating.frame.minY { break }
            anchor.press(forDuration: 0.1, thenDragTo: anchor.withOffset(CGVector(dx: 0, dy: -110)),
                         withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        capture("lesson-start-" + language, app)
        XCTAssertTrue(start.isHittable && floating.isHittable)
        XCTAssertFalse(start.frame.intersects(floating.frame))
        XCTAssertGreaterThanOrEqual(start.frame.height, 44)
        start.tap()
        let drill = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "0/105")).firstMatch
        XCTAssertTrue(drill.waitForExistence(timeout: 10))
        capture("lesson-overview-" + language, app)
        tap(drill, in: app)
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", first)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        capture("lesson-grid-" + language, app)
        tapMadeCell(row, in: app)
        let two = app.buttons["setNumberKeyboard.2"]
        XCTAssertTrue(two.waitForExistence(timeout: 6))
        two.tap()
        let done = app.buttons["setNumberKeyboard.完成"]
        XCTAssertTrue(done.isHittable)
        capture("lesson-input-" + language, app)
        XCTAssertEqual(done.label, language == "en" ? "Hide keyboard" : (language == "zh-Hant" ? "收起鍵盤" : "收起键盘"))
        let edited = first.replacingOccurrences(of: "0/15", with: "2/15")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", edited))
            .firstMatch.waitForExistence(timeout: 5))
    }

    func testChineseLessonMinimizeAndBackground() {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", "zh-Hans"])
        let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        enterFocusedDrill(app, id: id)
        tap(element(app,"activeTraining.timerToggle"), in:app)
        tap(element(app, "activeTraining.minimize"),in:app)
        let resume = element(app,"minimizedTraining.resume")
        XCTAssertTrue(resume.waitForExistence(timeout: 10))
        XCUIDevice.shared.press(.home)
        app.activate()
        tap(resume,in:app)
        XCTAssertTrue(element(app,"activeTrainingSetProgress").waitForExistence(timeout: 12))
        let timer = element(app, "activeTraining.timerToggle")
        XCTAssertEqual(timer.label, "继续计时")
        capture("lesson-resumed", app)
        tap(timer, in: app)
        XCTAssertEqual(timer.label, "暂停计时")
        app.terminate()
        app.launch()
        XCTAssertTrue(element(app,id).waitForExistence(timeout: 15))
        capture("lesson-new-process-memory-fixture",app)
    }

    private func enterFocusedDrill(_ app: XCUIApplication, id: String, homeLanguage: String? = nil) {
        let lesson = element(app, id)
        let floating = element(app, "trainingHome.startTraining")
        XCTAssertTrue(floating.waitForExistence(timeout: 15))
        if let code = homeLanguage {
            XCTAssertTrue(element(app, "trainingHome.weeklyTitle").waitForExistence(timeout: 10))
            XCTAssertTrue(lesson.waitForExistence(timeout: 12))
            capture("lesson-weekHome-" + code, app)
            let daily = element(app, "trainingHome.dailyClearance")
            reveal(daily, in: app, above: floating)
            checkWeekHeader(app, code)
            reveal(element(app, "trainingHome.weeklyProgress"), in: app, above: floating)
            capture("lesson-weekGoal-" + code, app)
        }
        reveal(lesson, in: app, above: floating)
        if let code = homeLanguage { capture("lesson-weekSchedule-" + code, app) }
        lesson.tap()
        let start = element(app, id + ".start")
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        reveal(start, in: app, above: floating)
        capture(homeLanguage.map { "lesson-weekOpen-" + $0 } ?? "lesson-expanded", app)
        XCTAssertGreaterThanOrEqual(start.frame.height, 44)
        start.tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "0/105")).firstMatch
        tap(row,in:app)
        XCTAssertTrue(element(app,"activeTrainingSetProgress").waitForExistence(timeout: 10))
    }

    func testDraftScoreAndNoteAfterSwitch() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let timer = element(app, "activeTraining.timerToggle")
        tap(timer, in: app)
        let progress = element(app, "activeTrainingSetProgress")
        let original = progress.label
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "杆1, 0/15")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tapMadeCell(first, in: app)
        let digit = app.buttons["setNumberKeyboard.2"]
        XCTAssertTrue(digit.waitForExistence(timeout: 6))
        digit.tap()
        // Switch focus without pressing Done on the numeric keyboard. Done commits the set.
        let editor = app.textViews["drillNote.editor"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 6))
        editor.tap()
        editor.typeText("steady stroke")
        tap(app.buttons["drillNote.dismissKeyboard"].firstMatch, in: app)
        let note = editor.value as? String
        XCTAssertEqual(note, "1. steady stroke")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "杆1, 2/15")).firstMatch.exists)
        XCTAssertEqual(progress.label, original)
        capture("lesson-draft-before", app)
        let minimize = element(app, "activeTraining.minimize")
        let resume = element(app, "minimizedTraining.resume")
        tap(minimize, in: app)
        openLanguages(app, profile: "我的", general: "通用设置")
        for (code, title, prefix) in [("zh-Hant", "語言", "桿1, 2/15"),
                                      ("en", "Language", "Shot 1, 2/15"),
                                      ("system", "语言", "杆1, 2/15")] {
            tap(element(app, "settings.language." + code), in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 6))
            tap(resume, in: app)
            XCTAssertTrue(progress.waitForExistence(timeout: 8))
            capture("lesson-draft-" + code, app)
            XCTAssertEqual(progress.label, code == "en" ? "Shot 1 of 7" : code == "zh-Hant" ? "第 1/7 桿" : original)
            XCTAssertEqual(timer.label, code == "en" ? "Resume timer" : code == "zh-Hant" ? "繼續計時" : "继续计时")
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch.exists)
            XCTAssertEqual(editor.value as? String, note)
            if code != "system" { tap(minimize, in: app) }
        }
    }

    func testMinimizedSessionSurvivesLanguageChange() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let progress = element(app, "activeTrainingSetProgress")
        let original = progress.label
        let timer = element(app, "activeTraining.timerToggle")
        let minimize = element(app, "activeTraining.minimize")
        let resume = element(app, "minimizedTraining.resume")
        let playing = timer.label
        XCTAssertEqual(playing, "暂停计时")
        tap(minimize, in: app)
        XCTAssertTrue(resume.waitForExistence(timeout: 8))
        openLanguages(app, profile: "我的", general: "通用设置")
        for (option, title) in [("zh-Hant", "語言"), ("en", "Language"), ("system", "语言")] {
            tap(element(app, "settings.language." + option), in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            capture("minimized-" + option, app)
            tap(resume, in: app)
            XCTAssertTrue(progress.waitForExistence(timeout: 10))
            XCTAssertEqual(progress.label, option == "en" ? "Shot 1 of 7" : option == "zh-Hant" ? "第 1/7 桿" : original)
            if option == "zh-Hant" {
                XCTAssertEqual(timer.label, "暫停計時")
                tap(timer, in: app)
            } else {
                XCTAssertEqual(timer.label, option == "en" ? "Resume timer" : "继续计时")
            }
            capture("restored-" + option, app)
            if option != "system" { tap(minimize, in: app) }
        }
    }

    func testGuideEnglish() { checkGuide("en", "Shot 4 · 8 ball to the bottom left corner", "Low 48%, Medium · 2.2 m/s") }
    func testGuideTraditional() { checkGuide("zh-Hant", "第 4 桿 · 8 號球進左下角袋", "低48%, 中 · 2.2 m/s") }
    func testGuideSimplified() { checkGuide("zh-Hans", "第四杆：8号球 · 左下角袋", "低48%, 中 · 2.2 m/s") }

    private func orientPad(_ app: XCUIApplication, landscape: Bool) {
        XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
        let window = app.windows.firstMatch
        let resized = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let bounds = window.frame
            return bounds.width > 0 && bounds.height > 0 &&
                (landscape ? bounds.width > bounds.height : bounds.height > bounds.width)
        }, object: window)
        XCTAssertEqual(XCTWaiter.wait(for: [resized], timeout: 8), .completed)
    }

    private func checkGuide(_ language: String, _ heading: String, _ reading: String) {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", language])
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad {
            app.maximizeTrainingTestWindow()
            orientPad(app, landscape: false)
        }
        defer { if pad { XCUIDevice.shared.orientation = .portrait } }
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let timer = element(app, "activeTraining.timerToggle")
        tap(timer, in: app)
        if pad {
            let status = language == "en" ? "In progress" : language == "zh-Hant" ? "訓練進行中" : "训练进行中"
            XCTAssertTrue(app.staticTexts[status].waitForExistence(timeout: 5))
            let step = element(app, "drillScene.step")
            XCTAssertTrue(step.waitForExistence(timeout: 5))
            XCTAssertEqual(step.label, language == "en" ? "Shot 1 of 7" : language == "zh-Hant" ? "第 1/7 桿" : "第 1/7 杆")
            capture("lesson-trainingPortrait-" + language, app)
            orientPad(app, landscape: true)
            capture("lesson-trainingLandscape-" + language, app)
            orientPad(app, landscape: false)
        }
        checkOpenGuide(app, language, heading, reading, pad: pad)
    }

    private func checkOpenGuide(_ app: XCUIApplication, _ language: String, _ heading: String, _ reading: String,
                                pad: Bool, cycleLanguages: Bool = false) {
        let timer = element(app, "activeTraining.timerToggle")
        tap(element(app, "training.tutorial.open"), in: app)
        let close = app.buttons["training.tutorial.close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        let id = "tutorialSection_第四杆：8号球 · 左下角袋"
        let poster = app.buttons[id].firstMatch
        let title = app.staticTexts.matching(NSPredicate(format: "label == %@", heading)).firstMatch
        let bar = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", reading)).firstMatch
        let window = app.windows.firstMatch
        let bounds = window.frame
        // The sheet can start at half height. Track the sheet boundaries after
        // each gesture. Use the gutter outside the poster button and system edge.
        let bottomControl = element(app, "tutorialScrollBottomButton")
        XCTAssertTrue(bottomControl.waitForExistence(timeout: 5))
        let position = element(app, "tutorialMediaPosition")
        for _ in 0..<24 {
            // A large article can take many drags. Avoid requesting a fresh
            // accessibility snapshot for every property of offscreen elements.
            let closeFrame = close.frame
            let top = closeFrame.maxY + 24
            let bottom = bottomControl.frame.maxY
            let room = bottom - top
            XCTAssertGreaterThan(room, 0)
            let distance = title.exists ? title.frame.minY - top : room
            // Check hit targets only when the heading and part of the image
            // could fit. The sheet can change height during the first drag.
            if distance >= -10, distance + 80 < room, title.isHittable,
               bar.isHittable, poster.isHittable, poster.frame.minY + 80 < bottom { break }
            let y = distance >= 0 ? bottom - room * 0.08 : top + room * 0.08
            let x = closeFrame.minX + 6
            let origin = window.coordinate(withNormalizedOffset: CGVector(
                dx: (x - bounds.minX) / bounds.width, dy: (y - bounds.minY) / bounds.height))
            let dy = min(room * 0.78, max(-room * 0.78, -distance))
            // Flick past distant diagrams, then place the target precisely without inertia.
            let distant = cycleLanguages && distance > 2 * room
            let velocity: XCUIGestureVelocity = distant ? .fast : (abs(dy) < 260 ? .slow : .default)
            origin.press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: 0, dy: dy)),
                         withVelocity: velocity, thenHoldForDuration: distant ? 0 : 0.22)
            if position.exists {
                capture("lesson-unexpected-preview-" + language, app)
                XCTFail("Scrolling opened a preview")
                return
            }
        }
        capture("lesson-guide-" + language, app)
        XCTAssertTrue(title.isHittable)
        XCTAssertTrue(bar.isHittable)
        XCTAssertTrue(poster.isHittable)
        if cycleLanguages {
            // iOS 17 treats a tap on the sheet's navigation title as a detent change.
            var trigger = title
            for (code, text, parameters) in [
                ("en", "Shot 4 · 8 ball to the bottom left corner", "Low 48%, Medium · 2.2 m/s"),
                ("zh-Hant", "第 4 桿 · 8 號球進左下角袋", "低48%, 中 · 2.2 m/s"),
                ("zh-Hans", heading, reading)
            ] {
                XCTAssertTrue(trigger.waitForExistence(timeout: 5))
                trigger.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                let shot = app.staticTexts.matching(NSPredicate(format: "label == %@", text)).firstMatch
                let params = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", parameters)).firstMatch
                XCTAssertTrue(shot.waitForExistence(timeout: 5))
                trigger = shot
                capture("lesson-sectionSwitch-" + code, app)
                XCTAssertTrue(shot.isHittable && params.isHittable && poster.isHittable)
                XCTAssertGreaterThanOrEqual(shot.frame.minY, close.frame.maxY - 1)
            }
        }
        // Tap the visible part of the tall diagram, away from the floating arrows.
        // On iPad the bottom of a centered sheet can be well above the
        // window edge. A tap below the sheet dismisses it.
        let visible = CGRect(x: bounds.minX, y: close.frame.maxY, width: bounds.width,
                             height: bottomControl.frame.maxY - close.frame.maxY)
        let point = poster.frame.intersection(visible)
        XCTAssertGreaterThan(point.height, 0)
        window.coordinate(withNormalizedOffset: CGVector(dx: (point.midX - bounds.minX) / bounds.width,
                                                       dy: (point.midY - bounds.minY) / bounds.height)).tap()
        let dismiss = app.buttons["tutorialMediaClose"].firstMatch
        XCTAssertTrue(dismiss.waitForExistence(timeout: 8))
        let fourth = element(app, "tutorialMediaParams_drill_c010_s04")
        XCTAssertTrue(fourth.waitForExistence(timeout: 5))
        XCTAssertEqual(fourth.label, reading)
        XCTAssertEqual(element(app, "tutorialMediaPosition").label, "5 / 8")
        let zoom = element(app, "tutorialMediaZoom")
        XCTAssertEqual(zoom.label, language == "en" ? "Guide media" : language == "zh-Hant" ? "精講媒體" : "精讲媒体")
        XCTAssertEqual(zoom.value as? String, language == "en" ? "Zoom 100%" : language == "zh-Hant" ? "縮放 100%" : "缩放 100%")
        capture("lesson-full-" + language, app)
        if pad {
            orientPad(app, landscape: true)
            XCTAssertTrue(fourth.waitForExistence(timeout: 5))
            XCTAssertEqual(fourth.label, reading)
            capture("lesson-fullLandscape-" + language, app)
            orientPad(app, landscape: false)
        }
        app.swipeLeft()
        let fifth = element(app, "tutorialMediaParams_drill_c010_s05")
        XCTAssertTrue(fifth.waitForExistence(timeout: 5))
        XCTAssertEqual(fifth.label, reading.replacingOccurrences(of: "48%", with: "63%"))
        XCTAssertEqual(element(app, "tutorialMediaPosition").label, "6 / 8")
        capture("lesson-next-" + language, app)
        if cycleLanguages { cycleMediaLanguages(app) }
        tap(dismiss, in: app)
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(title.isHittable)
        tap(close, in: app)
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        XCTAssertEqual(timer.label, language == "en" ? "Resume timer" : language == "zh-Hant" ? "繼續計時" : "继续计时")
    }


    /// This test-only gesture changes the same preference observed by the app.
    /// The values below belong to the fifth shot, not the fourth shot underneath.
    private func cycleMediaLanguages(_ app: XCUIApplication) {
        let position = element(app, "tutorialMediaPosition")
        let fifth = element(app, "tutorialMediaParams_drill_c010_s05")
        let zoom = element(app, "tutorialMediaZoom")
        for (code, reading, name) in [
            ("en", "Low 63%, Medium · 2.2 m/s", "Guide media"),
            ("zh-Hant", "低63%, 中 · 2.2 m/s", "精講媒體"),
            ("zh-Hans", "低63%, 中 · 2.2 m/s", "精讲媒体")
        ] {
            position.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            let updated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", name), object: zoom)
            XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 5), .completed)
            XCTAssertEqual(position.label, "6 / 8")
            XCTAssertEqual(fifth.label, reading)
            capture("lesson-mediaSwitch-" + code, app)
        }
    }

    func testReaderChangesLanguageWhilePresented() {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-languagePilot.readerSwitch"])
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        tap(element(app, "activeTraining.timerToggle"), in: app)
        checkOpenGuide(app, "zh-Hans", "第四杆：8号球 · 左下角袋", "低48%, 中 · 2.2 m/s",
                       pad: false, cycleLanguages: true)
    }

    func testReaderPreservesSecondFormationDuringLanguageChanges() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-deeplink.drillDetail=drill_c076", "-languagePilot.readerSwitch"
        ])
        XCTAssertTrue(app.staticTexts["小角度带塞"].waitForExistence(timeout: 15))
        tap(app.buttons["查看精讲"].firstMatch, in: app)
        let picker = app.segmentedControls["tutorialFormationPicker"].firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 12))
        let second = picker.buttons.element(boundBy: 1)
        second.tap()
        let poster = app.buttons["tutorialSection_第一杆：8号球 · 左下角袋"].firstMatch
        XCTAssertTrue(poster.waitForExistence(timeout: 6))
        for (code, fallback) in [("en", "This guide is currently available in Simplified Chinese."),
                                 ("zh-Hant", "本篇精講暫以簡體中文顯示。"), ("zh-Hans", "")] {
            let title = element(app, "tutorialLanguageSwitch")
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            let warning = element(app, "tutorialTranslationFallback")
            if fallback.isEmpty {
                XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
            } else {
                let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", fallback), object: warning)
                XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed)
                let selection = element(app, "tutorialSelectedFormation")
                XCTAssertTrue(warning.isHittable)
                XCTAssertGreaterThanOrEqual(warning.frame.minY, selection.frame.maxY - 1)
                XCTAssertLessThanOrEqual(warning.frame.maxY, app.windows.firstMatch.frame.maxY)
            }
            XCTAssertTrue(second.isSelected)
            XCTAssertTrue(poster.exists)
            XCTAssertFalse(app.buttons["tutorialSection_第一杆：8号球 · 左侧中袋"].firstMatch.exists)
            capture("lesson-formationSwitch-" + code, app)
            XCTAssertEqual(app.navigationBars.buttons.firstMatch.label, code == "en" ? "Back" : "返回")
        }
    }

    /// Measure unsaved work separately from persistence after a successful save.
    func testLessonUnsavedRelaunch() {
        let args = fixture.filter { $0 != "-v50.inMemoryStore" } + ["-app.language.v1", "zh-Hans"]
        let app = XCUIApplication.launchClean(extraArgs: args,
            environment: ["CUEPHYS_LANGUAGE_TEST_STORE": UUID().uuidString])
        let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        enterFocusedDrill(app, id: id)
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "杆1, ")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tapMadeCell(first, in: app)
        tap(app.buttons["setNumberKeyboard.2"], in: app)
        let editor = app.textViews["drillNote.editor"].firstMatch
        tap(editor, in: app)
        editor.typeText("draft")
        tap(app.buttons["drillNote.dismissKeyboard"].firstMatch, in: app)
        XCTAssertTrue(first.label.contains("2/15"))
        XCTAssertEqual(editor.value as? String, "1. draft")
        capture("lesson-unsaved-zh-Hans", app)
        app.terminate()
        app.launchArguments.removeAll { $0.hasPrefix("-v54.todayState=") || $0 == "-languagePilot.lesson" }
        app.launch()
        let row = element(app, id)
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        capture("lesson-restart-zh-Hans", app)
        tap(row, in: app)
        tap(element(app, id + ".start"), in: app)
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "/105")).firstMatch, in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        waitForRunningTraining(app)
        capture("lesson-reentry-zh-Hans", app)
        // A fresh entry and a restored draft are different product states. Flag partial restoration.
        XCTAssertTrue(first.label.contains("2/15") || first.label.contains("0/15"))
        XCTAssertEqual(first.label.contains("2/15"), editor.value as? String == "1. draft")
    }

    func testLessonSaveAfterSwitch() { checkLessonRecord("en", end: "End", history: "History", switching: true) }
    func testLessonSaveEnglish() { checkLessonRecord("en", end: "End", history: "History") }
    func testLessonSaveSimplified() { checkLessonRecord("zh-Hans", end: "结束", history: "记录") }
    func testLessonSaveTraditional() { checkLessonRecord("zh-Hant", end: "結束", history: "紀錄") }

    func testHistoryFormationSnapshots() {
        for (code, tab) in [("zh-Hans", "记录"), ("zh-Hant", "紀錄"), ("en", "History")] {
            let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-forcePremium",
                "-v54.todayState=languageHistory", "-app.language.v1", code])
            tap(element(app, tab), in: app)
            let rows = app.buttons.matching(identifier: "history.drill")
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15))
            XCTAssertEqual(rows.count, 1)
            tap(rows.firstMatch, in: app)
            let edit = element(app, "trainingDetail.editData")
            XCTAssertTrue(edit.waitForExistence(timeout: 10))
            func checkNames(_ stage: String) {
                for name in ["旧球形 A", "舊球形 B"] {
                    let label = app.descendants(matching: .any).matching(
                        NSPredicate(format: "label CONTAINS %@", name)).firstMatch
                    XCTAssertTrue(label.waitForExistence(timeout: 5), name)
                    for _ in 0..<3 where !label.isHittable { app.swipeUp() }
                    XCTAssertTrue(label.isHittable, name)
                }
                capture("lesson-" + stage + "-" + code, app)
            }
            checkNames("originalLayouts")
            tap(edit, in: app)
            let save = element(app, "dataEditorSave")
            XCTAssertTrue(save.waitForExistence(timeout: 8))
            checkNames("editLayouts")
            tap(save, in: app)
            XCTAssertTrue(element(app, "trainingDetail.close").waitForExistence(timeout: 8))
            checkNames("savedLayouts")
            app.terminate()
        }
    }

    func testSummaryHistoryEnglishRetry() {
        checkSummaryHistory("en", end: "End", action: "Save and view history", route: .retry)
    }

    func testSummaryHistorySimplified() {
        checkSummaryHistory("zh-Hans", end: "结束", action: "保存并查看历史")
    }

    func testSummaryHistoryTraditional() {
        checkSummaryHistory("zh-Hant", end: "結束", action: "儲存並查看紀錄")
    }

    func testSummaryHistoryAfterSharePreview() {
        checkSummaryHistory("zh-Hans", end: "结束", action: "保存并查看历史", route: .preview)
    }

    private enum HistoryRoute { case direct, retry, preview }

    private func checkSummaryHistory(_ language: String, end: String, action: String, route: HistoryRoute = .direct) {
        let failure = route == .retry ? ["-languagePilot.failSummarySaveOnce"] : []
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", language] + failure)
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad { app.maximizeTrainingTestWindow(); orientPad(app, landscape: false) }
        defer { if pad { XCUIDevice.shared.orientation = .portrait } }
        let captureID = (route == .preview ? "preview-" : "direct-") + language
        openLessonSummary(app, language: language, end: end, switching: false, pad: pad, captureID: captureID)
        let save = app.buttons["trainingSummary.save"].firstMatch
        let share = app.buttons["trainingSummary.share"].firstMatch
        let history = app.buttons["trainingSummary.history"].firstMatch
        let rows = app.buttons.matching(identifier: "history.drill")

        func checkActions(_ expected: String) {
            let window = app.windows.firstMatch.frame
            for button in [save, share, history] {
                XCTAssertTrue(button.isEnabled && button.isHittable)
                let frame = button.frame
                XCTAssertTrue(window.contains(frame), "Button \(frame) outside \(window)")
                XCTAssertGreaterThanOrEqual(frame.width, 44)
                XCTAssertGreaterThanOrEqual(frame.height, 44)
            }
            XCTAssertLessThanOrEqual(save.frame.maxY, share.frame.minY)
            XCTAssertLessThanOrEqual(share.frame.maxY, history.frame.minY)
            XCTAssertEqual(history.label, expected)
        }

        checkActions(action)
        switch route {
        case .retry:
            history.tap()
            let alert = app.alerts["Couldn’t save"].firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 10))
            capture("lesson-summaryFailure-" + language, app)
            XCTAssertTrue(alert.staticTexts["Couldn’t save your session. Check the available storage on your device and try again."].firstMatch.exists)
            let ok = alert.buttons["OK"].firstMatch
            XCTAssertTrue(ok.isHittable)
            ok.tap()
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: alert)
            wait(for: [closed], timeout: 8)
            capture("lesson-summaryRetry-" + language, app)
            XCTAssertFalse(rows.firstMatch.exists)
            XCTAssertFalse(element(app, "trainingSummary.saved").exists)
            XCTAssertEqual(save.label, "Save training")
            XCTAssertEqual(element(app, "trainingSummary.note").label, "1. session note")
            XCTAssertEqual(element(app, "trainingSummary.itemNote").value as? String, "1. 慢 slow")
            XCTAssertTrue(app.staticTexts["2/15"].firstMatch.exists)
            checkActions(action)
        case .preview:
            share.tap()
            let preview = app.scrollViews["sharePreview"].firstMatch
            XCTAssertTrue(preview.waitForExistence(timeout: 12))
            let back = app.navigationBars.buttons["返回"].firstMatch
            XCTAssertTrue(back.isHittable)
            capture("lesson-summaryPreview-" + language, app)
            back.tap()
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: preview)
            wait(for: [closed], timeout: 8)
            capture("lesson-summarySaved-" + language, app)
            XCTAssertEqual(save.label, "完成")
            checkActions("查看历史记录")
        case .direct:
            break
        }

        history.tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: history)
        wait(for: [dismissed], timeout: 15)
        XCTAssertFalse(save.exists)
        XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
        capture("lesson-historyArrival-" + captureID, app)
        // The first row can be partly underneath the tab bar on a compact phone.
        if !pad { app.swipeUp() }
        XCTAssertTrue(rows.firstMatch.isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(rows.firstMatch.frame))
        _ = openLessonDetail(app, rows: rows, pad: pad, captureID: captureID)
    }

    private func openLessonSummary(_ app: XCUIApplication, language: String, end: String,
                                   switching: Bool, pad: Bool, captureID: String) {
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let timer = element(app, "activeTraining.timerToggle")
        let clock = element(app, "activeTraining.timer")
        let first = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "0/15")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tapMadeCell(first, in: app)
        tap(app.buttons["setNumberKeyboard.2"], in: app)
        // Changing focus preserves the draft without completing the set.
        let editor = app.textViews["drillNote.editor"].firstMatch
        tap(editor, in: app)
        editor.typeText("慢 slow")
        tap(app.buttons["drillNote.dismissKeyboard"].firstMatch, in: app)
        XCTAssertEqual(editor.value as? String, "1. 慢 slow")
        if switching {
            tap(element(app, "activeTraining.minimize"), in: app)
            openLanguages(app, profile: "我的", general: "通用设置")
            tap(element(app, "settings.language.zh-Hant"), in: app)
            XCTAssertTrue(app.navigationBars["語言"].waitForExistence(timeout: 6))
            tap(element(app, "minimizedTraining.resume"), in: app)
            XCTAssertTrue(timer.waitForExistence(timeout: 8))
            XCTAssertEqual(timer.label, "暫停計時")
            XCTAssertEqual(editor.value as? String, "1. 慢 slow")
        }
        tap(timer, in: app)
        let paused = clock.label.filter(\.isNumber)
        XCTAssertFalse(paused.isEmpty)
        if switching {
            tap(element(app, "activeTraining.minimize"), in: app)
            tap(element(app, "settings.language.en"), in: app)
            XCTAssertTrue(app.navigationBars["Language"].waitForExistence(timeout: 6))
            tap(element(app, "minimizedTraining.resume"), in: app)
            XCTAssertTrue(timer.waitForExistence(timeout: 8))
            XCUIDevice.shared.press(.home)
            app.activate()
            XCTAssertEqual(timer.label, "Resume timer")
            XCTAssertEqual(element(app, "activeTrainingSetProgress").label, "Shot 1 of 7")
            checkOpenGuide(app, "en", "Shot 4 · 8 ball to the bottom left corner", "Low 48%, Medium · 2.2 m/s", pad: pad)
        }
        XCTAssertEqual(clock.label.filter(\.isNumber), paused)
        XCTAssertEqual(editor.value as? String, "1. 慢 slow")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "2/15")).firstMatch.exists)
        capture("lesson-score-" + captureID, app)
        if element(app, "activeTraining.end").exists && element(app, "activeTraining.end").isHittable {
            tap(element(app, "activeTraining.end"), in: app)
        } else {
            tap(element(app, "activeTraining.more"), in: app)
            let action = language == "en" ? "End training" : language == "zh-Hant" ? "結束訓練" : "结束训练"
            tap(app.buttons[action].firstMatch, in: app)
        }
        tap(app.alerts.buttons[end], in: app)
        let journal = app.textViews["trainingNote.editor"].firstMatch
        tap(journal, in: app)
        journal.typeText("session note")
        tap(element(app, "trainingNote.dismissKeyboard"), in: app)
        XCTAssertTrue(element(app, "trainingNote.complete").waitForExistence(timeout: 8))
        let skip = element(app, "trainingNote.skip")
        XCTAssertTrue(skip.isHittable)
        XCTAssertGreaterThanOrEqual(skip.frame.width, 44)
        XCTAssertGreaterThanOrEqual(skip.frame.height, 44)
        capture("lesson-note-" + captureID, app)
        tap(element(app, "trainingNote.complete"), in: app)
        let save = element(app, "trainingSummary.save")
        XCTAssertTrue(save.waitForExistence(timeout: 8))
        capture("lesson-summary-" + captureID, app)
        if pad {
            orientPad(app, landscape: true)
            XCTAssertTrue(save.isHittable)
            capture("lesson-summaryWide-" + captureID, app)
            orientPad(app, landscape: false)
        }
        let summaryNote = element(app, "trainingSummary.note")
        for _ in 0..<5 where !summaryNote.isHittable { app.swipeUp() }
        XCTAssertTrue(summaryNote.exists)
        capture("lesson-summaryNotes-" + captureID, app)
    }

    private func openLessonDetail(_ app: XCUIApplication, rows: XCUIElementQuery, pad: Bool,
                                  captureID: String) -> XCUIElement {
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 18))
        XCTAssertEqual(rows.count, 1)
        capture("lesson-history-" + captureID, app)
        tap(rows.firstMatch, in: app)
        XCTAssertTrue(element(app, "trainingDetail.sourceBreadcrumb").waitForExistence(timeout: 10))
        let time = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]{2}:[0-9]{2}–[0-9]{2}:[0-9]{2}")).firstMatch
        XCTAssertTrue(time.waitForExistence(timeout: 5))
        XCTAssertTrue(app.windows.firstMatch.frame.contains(time.frame))
        XCTAssertTrue(time.isHittable)
        capture("lesson-detail-" + captureID, app)
        if pad {
            orientPad(app, landscape: true)
            XCTAssertTrue(time.isHittable)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(time.frame))
            capture("lesson-detailWide-" + captureID, app)
            orientPad(app, landscape: false)
        }
        let note = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "session note")).firstMatch
        for _ in 0..<5 where !note.isHittable { app.swipeUp() }
        capture("lesson-results-" + captureID, app)
        XCTAssertTrue(app.staticTexts["2/15"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["2/105"].firstMatch.exists)
        XCTAssertTrue(note.exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "慢 slow")).firstMatch.exists)
        return note
    }

    private func checkLessonRecord(_ language: String, end: String, history: String, switching: Bool = false) {
        let initial = switching ? [] : ["-app.language.v1", language]
        let app = XCUIApplication.launchClean(
            extraArgs: fixture.filter { $0 != "-v50.inMemoryStore" } + initial,
            environment: ["CUEPHYS_LANGUAGE_TEST_STORE": UUID().uuidString])
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad { app.maximizeTrainingTestWindow(); orientPad(app, landscape: false) }
        defer { if pad { XCUIDevice.shared.orientation = .portrait } }
        openLessonSummary(app, language: language, end: end, switching: switching, pad: pad, captureID: language)
        let save = element(app, "trainingSummary.save")
        tap(save, in: app)
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: save)
        wait(for: [dismissed], timeout: 15)
        app.terminate()
        app.launchArguments.removeAll { $0.hasPrefix("-v54.todayState=") || $0 == "-languagePilot.lesson" }
        app.launch()
        if pad { app.maximizeTrainingTestWindow() }
        tap(element(app, history), in: app)
        let rows = app.buttons.matching(identifier: "history.drill")
        let note = openLessonDetail(app, rows: rows, pad: pad, captureID: language)
        tap(element(app, "trainingDetail.editData"), in: app)
        XCTAssertTrue(element(app, "dataEditorSave").waitForExistence(timeout: 8))
        capture("lesson-editor-" + language, app)
        if pad {
            orientPad(app, landscape: true)
            XCTAssertTrue(element(app, "dataEditorSave").isHittable)
            capture("lesson-editorWide-" + language, app)
            orientPad(app, landscape: false)
        }
        // Both drills have a first set. Select the only one with a score of 2.
        let field = app.textFields.matching(NSPredicate(format: "identifier == %@ AND value == %@", "editSetMade_1", "2")).firstMatch
        for _ in 0..<5 {
            if field.exists && field.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(field.isHittable)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        app.typeText(XCUIKeyboardKey.delete.rawValue)
        app.typeText("4")
        let changed = app.textFields.matching(NSPredicate(format: "identifier == %@ AND value == %@", "editSetMade_1", "4")).firstMatch
        XCTAssertTrue(changed.waitForExistence(timeout: 5))
        capture("lesson-change-" + language, app)
        tap(element(app, "dataEditorSave"), in: app)
        XCTAssertTrue(element(app, "trainingDetail.close").waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["4/15"].firstMatch.waitForExistence(timeout: 8))
        app.terminate()
        app.launch()
        if pad { app.maximizeTrainingTestWindow() }
        tap(element(app, history), in: app)
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(rows.count, 1)
        tap(rows.firstMatch, in: app)
        XCTAssertTrue(element(app, "trainingDetail.sourceBreadcrumb").waitForExistence(timeout: 10))
        for _ in 0..<5 where !note.isHittable { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["4/15"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["4/105"].firstMatch.exists)
        XCTAssertTrue(note.exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "慢 slow")).firstMatch.exists)
        capture("lesson-reopened-" + language, app)
    }
}
