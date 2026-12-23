// Scratch simulator package only. The old 44-entry manifest is present, all 704 images exist.
// The three controls stay localized. The guide and its shot readouts must fall back together.
extension CueLanguageUITests {
    func testX1OldManifestGuideEnglish() {
        checkStaleGuide("en", notice: "This guide is currently available in Simplified Chinese.",
                          missing: "Image unavailable", resume: "Resume timer")
    }

    func testX1OldManifestGuideTraditional() {
        checkStaleGuide("zh-Hant", notice: "本篇精講暫以簡體中文顯示。",
                          missing: "暫無配圖", resume: "繼續計時")
    }

    func testX1OldManifestGuideSimplified() {
        checkStaleGuide("zh-Hans", notice: nil, missing: "配图暂缺", resume: "继续计时")
    }

    private func checkStaleGuideNavigation(_ app: XCUIApplication, _ language: String, close: XCUIElement) {
        // Guide copy falls back as a unit. Sheet controls keep the app language.
        let title = "定杆停点"
        let bar = app.navigationBars[title].firstMatch
        XCTAssertTrue(bar.waitForExistence(timeout: 5))
        XCTAssertTrue(bar.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch.exists)
        XCTAssertEqual(close.label, language == "en" ? "Close" : (language == "zh-Hant" ? "關閉" : "关闭"))
        XCTAssertTrue(close.isHittable)
    }

    private func checkStaleGuide(_ language: String, notice: String?, missing: String, resume: String) {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", language])
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let timer = element(app, "activeTraining.timerToggle")
        tap(timer, in: app)
        let progress = element(app, "activeTrainingSetProgress")
        let prior = progress.label
        tap(element(app, "training.tutorial.open"), in: app)
        let close = app.buttons["training.tutorial.close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        let lower = element(app, "tutorialScrollBottomButton")
        XCTAssertTrue(lower.waitForExistence(timeout: 8))
        checkStaleGuideNavigation(app, language, close: close)
        let banner = element(app, "tutorialTranslationFallback")
        capture("lesson-staleTop-" + language, app)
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
            capture("lesson-staleScrollError-" + language, app)
            XCTFail("Guide item not visible: \(target)")
        }
        let placeholder = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", missing)).firstMatch
        revealCard(placeholder)
        capture("lesson-staleCard-" + language, app)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", "开局：从七个距离练习定杆")).firstMatch.isHittable)
        XCTAssertFalse(app.buttons["tutorialSection_开局与击球顺序"].firstMatch.exists)
        XCTAssertFalse(app.buttons["tutorialPoster_drill_c010_initial"].firstMatch.exists)
        placeholder.tap()
        XCTAssertFalse(element(app, "tutorialMediaPosition").exists)
        let title = "第一杆：8号球 · 左下角袋"
        let first = app.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch
        revealCard(first)
        capture("lesson-staleFirst-" + language, app)
        let readout = app.descendants(matching: .any).matching(NSPredicate(
            format: "label == %@", "低33%, 中 · 2.2 m/s")).firstMatch
        XCTAssertTrue(readout.waitForExistence(timeout: 5))
        revealCard(readout)
        XCTAssertTrue(readout.isHittable)
        let notices = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", missing))
        let below = notices.allElementsBoundByIndex.first { $0.frame.minY >= readout.frame.maxY && $0.isHittable }
        capture("lesson-staleReading-" + language, app)
        guard let noticeBelow = below else {
            XCTFail("Missing-image label was not visible under the first shot readout")
            return
        }
        XCTAssertFalse(app.buttons["tutorialPoster_drill_c010_s01"].firstMatch.exists)
        XCTAssertFalse(app.buttons["tutorialSection_" + title].firstMatch.exists)
        noticeBelow.tap()
        XCTAssertFalse(element(app, "tutorialMediaPosition").exists)
        XCTAssertTrue(close.isHittable)
        tap(close, in: app)
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        XCTAssertEqual(timer.label, resume)
        XCTAssertEqual(progress.label, prior)
        capture("lesson-staleReturn-" + language, app)
    }
}
