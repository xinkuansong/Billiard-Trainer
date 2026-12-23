// Staged by stage_missing_guide.py in a disposable UI-test source copy only.
// The actual HEIC is absent. Do not add these cases to a normal 704-image build.
extension CueLanguageUITests {
    func testMissingGuideEnglish() {
        checkMissingGuide("en", notice: "This guide is currently available in Simplified Chinese.",
                          missing: "Image unavailable", resume: "Resume timer")
    }

    func testMissingGuideTraditional() {
        checkMissingGuide("zh-Hant", notice: "本篇精講暫以簡體中文顯示。",
                          missing: "暫無配圖", resume: "繼續計時")
    }

    func testMissingGuideSimplified() {
        checkMissingGuide("zh-Hans", notice: nil, missing: "配图暂缺", resume: "继续计时")
    }

    private func checkMissingGuideNavigation(_ app: XCUIApplication, _ language: String, close: XCUIElement) {
        // Guide copy falls back as a unit. Sheet controls keep the app language.
        let title = "定杆停点"
        let bar = app.navigationBars[title].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertTrue(bar.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch.exists)
        XCTAssertEqual(close.label, language == "en" ? "Close" : (language == "zh-Hant" ? "關閉" : "关闭"))
        XCTAssertTrue(close.isHittable)
    }

    private func checkMissingGuide(_ language: String, notice: String?, missing: String, resume: String) {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", language])
        enterMissingGuideLesson(app, code: language)
        let timer = element(app, "activeTraining.timerToggle")
        tap(timer, in: app)
        let progress = element(app, "activeTrainingSetProgress")
        let prior = progress.label
        tap(element(app, "training.tutorial.open"), in: app)
        let close = app.buttons["training.tutorial.close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        let lower = element(app, "tutorialScrollBottomButton")
        XCTAssertTrue(lower.waitForExistence(timeout: 8))
        checkMissingGuideNavigation(app, language, close: close)
        let banner = element(app, "tutorialTranslationFallback")
        capture("lesson-missingTop-" + language, app)
        if let notice {
            XCTAssertTrue(banner.waitForExistence(timeout: 5))
            XCTAssertEqual(banner.label, notice)
            XCTAssertTrue(banner.isHittable)
            XCTAssertGreaterThanOrEqual(banner.frame.minY, close.frame.maxY)
        } else {
            XCTAssertFalse(banner.exists)
        }
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", "技术原理")).firstMatch.isHittable)
        let window = app.windows.firstMatch
        let bounds = window.frame
        func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
            window.coordinate(withNormalizedOffset: CGVector(dx: (x - bounds.minX) / bounds.width,
                                                            dy: (y - bounds.minY) / bounds.height))
        }
        func revealCard(_ target: XCUIElement) {
            for _ in 0..<14 {
                let top = close.frame.maxY + 12
                let bottom = lower.frame.maxY
                let room = bottom - top
                XCTAssertGreaterThan(room, 0)
                let dy = target.exists ? target.frame.minY - top : room
                if dy >= 0, dy < room * 0.48, target.isHittable { return }
                let y = dy < 0 ? top + room * 0.12 : bottom - room * 0.12
                let origin = point(close.frame.minX + 6, y)
                let delta = min(room * 0.68, max(-room * 0.68, dy - room * 0.18))
                origin.press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: 0, dy: -delta)),
                             withVelocity: .slow, thenHoldForDuration: 0.2)
            }
            capture("lesson-missingScrollError-" + language, app)
            XCTFail("Guide item not visible: \(target)")
        }
        let placeholder = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", missing)).firstMatch
        revealCard(placeholder)
        capture("lesson-missingCard-" + language, app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", "开局：从七个距离练习定杆")).firstMatch.isHittable)
        XCTAssertFalse(app.buttons["tutorialSection_开局与击球顺序"].firstMatch.exists)
        XCTAssertFalse(app.buttons["tutorialPoster_drill_c010_initial"].firstMatch.exists)
        placeholder.tap()
        XCTAssertFalse(element(app, "tutorialMediaPosition").exists)
        let title = "第一杆：8号球 · 左下角袋"
        let first = app.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch
        revealCard(first)
        capture("lesson-missingFirst-" + language, app)
        // SwiftUI can expose the section identifier or the button's own identifier.
        let poster = app.buttons.matching(NSPredicate(format: "identifier == %@ OR identifier == %@",
            "tutorialPoster_drill_c010_s01", "tutorialSection_" + title)).firstMatch
        XCTAssertTrue(poster.waitForExistence(timeout: 5))
        XCTAssertEqual(poster.label, title)
        let visible = poster.frame.intersection(CGRect(x: bounds.minX, y: close.frame.maxY, width: bounds.width,
                                                       height: lower.frame.maxY - close.frame.maxY))
        XCTAssertGreaterThan(visible.height, 0)
        point(visible.midX, visible.midY).tap()
        let dismiss = app.buttons["tutorialMediaClose"].firstMatch
        XCTAssertTrue(dismiss.waitForExistence(timeout: 8))
        XCTAssertEqual(dismiss.label, language == "en" ? "Close image preview" :
            (language == "zh-Hant" ? "關閉圖片預覽" : "关闭图片预览"))
        let readings = ["低33%, 中 · 2.2 m/s", "低33%, 中 · 2.2 m/s", "低34%, 中 · 2.2 m/s",
                        "低48%, 中 · 2.2 m/s", "低63%, 中 · 2.2 m/s", "低45%, 中 · 2.8 m/s", "低45%, 中 · 3.0 m/s"]
        for (index, reading) in readings.enumerated() {
            let shot = index + 1
            if index > 0 { app.swipeLeft() }
            let params = element(app, "tutorialMediaParams_drill_c010_s0\(shot)")
            XCTAssertTrue(params.waitForExistence(timeout: 5))
            XCTAssertEqual(element(app, "tutorialMediaPosition").label, "\(shot) / 7")
            XCTAssertEqual(params.label, reading)
            if [1, 4, 7].contains(shot) { capture("lesson-missingShot\(shot)-" + language, app) }
        }
        tap(dismiss, in: app)
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        tap(close, in: app)
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        XCTAssertEqual(timer.label, resume)
        XCTAssertEqual(progress.label, prior)
        capture("lesson-missingReturn-" + language, app)
    }
}

// Keep the approved floating arrows. Check the *whole* text, not just an
// isHittable title at the edge of a partially presented sheet.
extension CueLanguageUITests {
    func testMissingGuideReadingEnglish() { checkReadingClearance("en") }
    func testMissingGuideReadingTraditional() { checkReadingClearance("zh-Hant") }
    func testMissingGuideReadingSimplified() { checkReadingClearance("zh-Hans") }

    private func checkReadingClearance(_ language: String) {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", language])
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        tap(element(app, "activeTraining.timerToggle"), in: app)
        tap(element(app, "training.tutorial.open"), in: app)
        let close = app.buttons["training.tutorial.close"].firstMatch
        let upper = app.buttons["tutorialScrollTopButton"].firstMatch
        let lower = app.buttons["tutorialScrollBottomButton"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        XCTAssertTrue(lower.waitForExistence(timeout: 8))
        checkMissingGuideNavigation(app, language, close: close)
        let window = app.windows.firstMatch
        let bounds = window.frame
        if close.frame.maxY > bounds.midY {
            let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.91))
            let end = window.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.27))
            start.press(forDuration: 0.05, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        for arrow in [upper, lower] {
            XCTAssertTrue(arrow.isHittable)
            XCTAssertTrue(bounds.contains(arrow.frame))
            XCTAssertGreaterThanOrEqual(arrow.frame.width, 44)
            XCTAssertGreaterThanOrEqual(arrow.frame.height, 44)
        }
        func captureReadingPosition(_ section: String, count: Int, name: String) {
            let paragraphs = app.staticTexts.matching(identifier: "tutorialSection_" + section)
            XCTAssertEqual(paragraphs.count, count)
            let y = close.frame.maxY
            let stop = upper.frame.minY
            func frames() -> [CGRect] {
                (0..<count).map { paragraphs.element(boundBy: $0).frame }
            }
            // XCUI may return from tap before SwiftUI's scrollTo animation ends.
            // Require the complete text inside the reading area on consecutive snapshots.
            let deadline = Date().addingTimeInterval(8)
            var previous = [CGRect]()
            repeat {
                let current = frames()
                if current == previous, current.allSatisfy({
                    !$0.isEmpty && bounds.contains($0) && $0.minY >= y && $0.maxY <= stop
                }) {
                    for index in 0..<count {
                        XCTAssertTrue(paragraphs.element(boundBy: index).isHittable)
                    }
                    capture(name + language, app)
                    XCTAssertEqual(frames(), current)
                    return
                }
                previous = current
            } while Date() < deadline
            capture("lesson-missingScrollError-" + language, app)
            XCTFail("Reading position did not settle for \(section): \(previous)")
        }
        lower.tap()
        captureReadingPosition("继续练习", count: 2, name: "lesson-missingEnd-")
        upper.tap()
        captureReadingPosition("技术原理", count: 4, name: "lesson-missingExpanded-")
        if language != "zh-Hans" {
            let info = element(app, "tutorialTranslationFallback")
            XCTAssertTrue(info.isHittable)
            XCTAssertGreaterThanOrEqual(info.frame.minY, close.frame.maxY)
            XCTAssertLessThanOrEqual(info.frame.maxY, upper.frame.minY)
        }
        close.tap()
        XCTAssertTrue(element(app, "activeTraining.timerToggle").waitForExistence(timeout: 5))
    }
}

// The lesson and the two drills have separate validation scopes. Only the
// missing artwork's drill should fall back, including before the reader opens.
extension CueLanguageUITests {
    private func enterMissingGuideLesson(_ app: XCUIApplication, code: String) {
        // The original Simplified Chinese schedule uses the numbered lesson.
        // Its expanded drill row still has the full title, checked separately below.
        let lesson = code == "en" ? "Stop Shots" : (code == "zh-Hant" ? "定桿停點" : "第 1 课")
        let warmup = code == "en" ? "Half-Table Straight Shots" : (code == "zh-Hant" ? "半檯直線球" : "半台直线球")
        let key = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        let item = element(app, key)
        let floating = element(app, "trainingHome.startTraining")
        XCTAssertTrue(floating.waitForExistence(timeout: 15))
        reveal(item, in: app, above: floating)
        XCTAssertTrue(item.label.contains(lesson), item.label)
        item.tap()
        let start = app.buttons[key + ".start"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        let first = element(app, "trainingHome.drillDetail.drill_c001")
        let second = element(app, "trainingHome.drillDetail.drill_c010")
        XCTAssertTrue(first.waitForExistence(timeout: 5) && second.waitForExistence(timeout: 5))
        XCTAssertLessThan(first.frame.minY, second.frame.minY)
        for (drill, expected, sets, shots) in [("drill_c001", warmup, 5, 50), ("drill_c010", "定杆停点", 7, 105)] {
            let row = element(app, "trainingHome.drillDetail." + drill)
            reveal(row, in: app, above: floating)
            XCTAssertTrue(row.label.contains(expected), row.label)
            let dose = code == "en" ? "\(sets) sets · \(shots) shots" :
                (code == "zh-Hant" ? "\(sets) 組 · \(shots) 球" : "\(sets)组 · \(shots)球")
            XCTAssertTrue(row.label.contains(dose), row.label)
            if drill == "drill_c010", code != "zh-Hans" { XCTAssertFalse(row.label.contains(lesson), row.label) }
            capture("lesson-linked-" + drill + "-" + code, app)
        }
        reveal(start, in: app, above: floating)
        start.tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "0/105")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 12))
        XCTAssertTrue(row.label.contains("定杆停点"), row.label)
        tap(row, in: app)
        XCTAssertTrue(element(app, "activeTrainingSetProgress").waitForExistence(timeout: 10))
        let guide = element(app, "training.tutorial.open")
        XCTAssertTrue(guide.label.contains("定杆停点"), guide.label)
        if code != "zh-Hans" { XCTAssertFalse(guide.label.contains(lesson), guide.label) }
        capture("lesson-linked-training-" + code, app)
    }
}
