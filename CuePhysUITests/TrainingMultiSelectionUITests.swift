import XCTest

final class TrainingMultiSelectionUITests: XCTestCase {
    private var trainingTitle = ""
    func testResetSettingsVisualBaseline() {
        continueAfterFailure = false
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral", "-v54.forceLight"])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        for (category, title) in [("准度", "2D准度"), ("走位", "2D两球走位"), ("走位", "蛇彩练习")] {
            app.switchTab(.angle)
            app.buttons["angleHomeTab_" + category].tap()
            trainingTitle = title
            let card = app.buttons[XCUIApplication.trainingCardTitle(title)]
            for _ in 0..<5 where !card.isHittable { app.swipeUp() }
            XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
            let cancel = app.buttons[title == "蛇彩练习" ? "snake.settingsCancel" : "training.settingsCancel"]
            XCTAssertTrue(cancel.waitForExistence(timeout: 10))
            for position in ["top", "bottom"] {
                if position == "bottom" { app.swipeUp(); app.swipeUp(); app.swipeUp() }
                let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                shot.name = "settings-\(title)-\(position)"; shot.lifetime = .keepAlways; add(shot)
            }
            cancel.tap()
        }
    }

    func testAccuracyBothModesRestoreSavedResultAfterProcessRelaunch() throws {
        continueAfterFailure = false
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium"])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        func open(_ title: String) {
            app.switchTab(.angle)
            app.buttons["angleHomeTab_准度"].tap()
            trainingTitle = title
            let card = app.buttons[XCUIApplication.trainingCardTitle(title)]
            if !card.isHittable { app.swipeUp() }
            XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
        }
        for title in ["2D准度", "3D准度"] {
            open(title)
            let start = app.buttons["accuracy.start"]
            if !start.waitForExistence(timeout: 3) {
                // End a previous test draft through the same confirmed restart flow.
                app.buttons["accuracy.more"].tap()
                app.buttons["accuracy.trainingSettings"].tap()
            }
            XCTAssertTrue(start.waitForExistence(timeout: 5)); start.tap(); app.selectTrainingView(trainingTitle)
            let strike = app.buttons["accuracy.strike"]
            XCTAssertTrue(strike.waitForExistence(timeout: 20))
            expectation(for: NSPredicate { _, _ in strike.isHittable && strike.isEnabled }, evaluatedWith: app)
            waitForExpectations(timeout: 10)
            let questionInfo = app.descendants(matching: .any).matching(identifier: "accuracy.questionInfo").firstMatch
            XCTAssertTrue(questionInfo.label.contains("1/15"))
            strike.tap()
            let result = app.staticTexts["accuracy.result"]
            XCTAssertTrue(result.waitForExistence(timeout: 40))
            let savedResult = result.label
            app.terminate()
            app.launch()
            open(title)
            XCTAssertTrue(result.waitForExistence(timeout: 15))
            XCTAssertEqual(result.label, savedResult)
            XCTAssertTrue(questionInfo.label.contains("1/15"))
            strike.tap()
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "accuracy.questionInfo").firstMatch.label.contains("2/15"))
            app.buttons["accuracy.more"].tap()
            app.buttons["accuracy.finish"].tap()
            XCTAssertTrue(app.buttons["training.complete"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.staticTexts["题数"].exists)
            XCTAssertTrue(app.staticTexts["进球数量"].exists)
            let summary = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            summary.name = title + "-persisted-summary"; summary.lifetime = .keepAlways; add(summary)
            app.terminate(); app.launch()
        }
    }

    func testSixSceneSettingsKeepMultiSelectionPopoverOpen() throws {
        continueAfterFailure = false
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore"])
        for title in ["2D角度", "3D角度", "2D瞄准点", "3D瞄准点", "2D准度", "3D准度"] {
            app.switchTab(.angle)
            let category = app.buttons["angleHomeTab_准度"]
            XCTAssertTrue(category.waitForExistence(timeout: 5)); category.tap()
            trainingTitle = title
            let card = app.buttons[XCUIApplication.trainingCardTitle(title)]
            if !card.isHittable { app.swipeUp() }
            XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
            let random = app.buttons["training.range.mixed"]
            XCTAssertTrue(random.waitForExistence(timeout: 5))
            XCTAssertTrue(random.label.contains("综合"))
            XCTAssertTrue(random.label.contains("85"))
            random.tap()
            let small = app.buttons["training.range.small"], thin = app.buttons["training.range.thin"]
            // In Accuracy, shot settings put the last angle band below the
            // viewport. XCUI can report it as existing behind the home indicator.
            func revealRow(_ button: XCUIElement) {
                for _ in 0..<8 {
                    let screen = app.windows.firstMatch.frame
                    let top = max(screen.minY + 50, app.navigationBars.firstMatch.frame.maxY)
                    let bottom = screen.maxY - 42
                    if button.exists, button.frame.minY >= top, button.frame.maxY <= bottom,
                       button.isHittable { return }
                    let up = !button.exists || button.frame.maxY > bottom
                    let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: up ? 0.72 : 0.43))
                    let end = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: up ? 0.50 : 0.65))
                    start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.2)
                }
                XCTFail("Could not reveal \(button.identifier) in \(title)")
            }
            revealRow(small)
            small.tap()
            revealRow(thin)
            thin.tap()
            revealRow(random)
            XCTAssertEqual(small.value as? String, "已选")
            XCTAssertEqual(thin.value as? String, "已选")
            XCTAssertEqual(random.value as? String, "未选")
            let cue = app.buttons["training.cueDistance"]
            revealRow(cue)
            cue.tap()
            let short = app.buttons["training.cueDistance.short"]
            let long = app.buttons["training.cueDistance.long"]
            XCTAssertTrue(short.waitForExistence(timeout: 3)); short.tap(); long.tap()
            XCTAssertEqual(short.value as? String, "已选")
            XCTAssertEqual(long.value as? String, "已选")
            XCTAssertTrue(short.isHittable, "Selecting an option must leave the popup open")
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "\(title)-multi-distance"; attachment.lifetime = .keepAlways; add(attachment)
            // A physical tap over Start must only dismiss the popup, never start a round.
            let startID = title.contains("准度") ? "accuracy.start" : (title.contains("瞄准点") ? "aimPointTraining.start" : "angleTraining.start")
            app.buttons[startID].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(short.waitForNonExistence(timeout: 3))
            XCTAssertTrue(app.buttons["training.settingsCancel"].exists)
            XCTAssertTrue(random.exists, "Outside dismissal must not activate Start underneath")
            cue.tap()
            XCTAssertTrue(short.waitForExistence(timeout: 3))
            XCTAssertEqual(short.value as? String, "已选"); XCTAssertEqual(long.value as? String, "已选")
            short.tap(); long.tap()
            XCTAssertEqual(long.value as? String, "已选", "The last concrete selection cannot be removed")
            let mixed = app.buttons["training.cueDistance.mixed"]
            mixed.tap()
            XCTAssertEqual(short.value as? String, "未选"); XCTAssertEqual(long.value as? String, "未选")
            mixed.tap()
            XCTAssertEqual(mixed.value as? String, "已选", "Random is also protected as the last selection")
            app.navigationBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            let rail = app.buttons["training.railDistance"]
            if !rail.isHittable { app.swipeUp() }
            rail.tap()
            let near = app.buttons["training.railDistance.near"], frozen = app.buttons["training.railDistance.frozen"]
            XCTAssertTrue(near.waitForExistence(timeout: 3)); near.tap(); frozen.tap()
            XCTAssertEqual(near.value as? String, "已选"); XCTAssertEqual(frozen.value as? String, "已选")
            app.navigationBars.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            app.buttons["training.settingsCancel"].tap()
        }
        app.terminate()
    }
    func testAccuracyBothModesFreezeTipAndPreserveResultAcrossReturn() throws {
        continueAfterFailure = false
        for title in ["2D准度", "3D准度"] {
            // Each projection gets a fresh round. Returning within this case
            // must restore its result; the two modes now share one project.
            let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore"])
            defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
            app.switchTab(.angle)
            app.buttons["angleHomeTab_准度"].tap()
            trainingTitle = title
            let card = app.buttons[XCUIApplication.trainingCardTitle(title)]
            if !card.isHittable { app.swipeUp() }
            XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
            let start = app.buttons["accuracy.start"]
            XCTAssertTrue(start.waitForExistence(timeout: 5))
            // Explicitly choose locked spin; manual control is the current default.
            for id in ["accuracy.manualVerticalSpin", "accuracy.manualSideSpin"] {
                let toggle = app.switches[id]
                for _ in 0..<10 where !toggle.isHittable { app.swipeUp() }
                XCTAssertTrue(toggle.isHittable)
                if toggle.value as? String == "1" {
                    toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5)).withOffset(.init(dx: -30, dy: 0)).tap()
                }
                XCTAssertEqual(toggle.value as? String, "0")
            }
            if !start.isHittable { app.swipeUp() }
            start.tap(); app.selectTrainingView(trainingTitle)
            let strike = app.buttons["accuracy.strike"]
            XCTAssertTrue(strike.waitForExistence(timeout: 20), app.debugDescription)
            let ready = NSPredicate { _, _ in strike.isHittable && strike.isEnabled }
            expectation(for: ready, evaluatedWith: app); waitForExpectations(timeout: 10)
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "accuracy.questionInfo").firstMatch.label.contains("1/15"))
            app.buttons["shotStage.spinEntry"].tap()
            let disc = app.otherElements["打点盘"]
            XCTAssertTrue(disc.waitForExistence(timeout: 5))
            let tipValue = disc.value as? String
            disc.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.1, thenDragTo: disc.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.2)))
            XCTAssertEqual(disc.value as? String, tipValue, "The assigned tip cannot be edited")
            app.buttons["关闭打点"].coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.03)).tap()
            XCTAssertTrue(app.otherElements["accuracy.spinPad"].waitForNonExistence(timeout: 5))
            let aiming = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            aiming.name = title + "-aiming"; aiming.lifetime = .keepAlways; add(aiming)
            if UIDevice.current.userInterfaceIdiom == .pad {
                XCUIDevice.shared.orientation = .landscapeLeft
                expectation(for: NSPredicate { _, _ in app.frame.width > app.frame.height && strike.isHittable }, evaluatedWith: app)
                waitForExpectations(timeout: 10)
                XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "accuracy.questionInfo").firstMatch.label.contains("1/15"))
                let landscape = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                landscape.name = title + "-landscape"; landscape.lifetime = .keepAlways; add(landscape)
                XCUIDevice.shared.orientation = .portrait
                expectation(for: NSPredicate { _, _ in app.frame.height > app.frame.width && strike.isHittable }, evaluatedWith: app)
                waitForExpectations(timeout: 10)
            }
            app.buttons["accuracy.more"].tap()
            XCTAssertTrue(app.buttons["menu.aimCloseup"].exists, "Current contract allows magnifying the existing aiming information")
            XCTAssertTrue(app.buttons["accuracy.transparency"].exists)
            app.buttons["accuracy.dismissMenu"].tap()
            strike.tap()
            let result = app.staticTexts["accuracy.result"]
            XCTAssertTrue(result.waitForExistence(timeout: 40), app.debugDescription)
            let outcome = result.label
            let completed = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            completed.name = title + "-result"; completed.lifetime = .keepAlways; add(completed)
            let info = app.descendants(matching: .any).matching(identifier: "accuracy.questionInfo").firstMatch
            let firstMetrics = info.label
            app.buttons["accuracy.retry"].tap()
            XCTAssertTrue(result.waitForNonExistence(timeout: 5))
            strike.tap()
            XCTAssertTrue(result.waitForExistence(timeout: 40))
            XCTAssertEqual(info.label, firstMetrics)
            app.buttons["accuracy.back"].tap()
            if !card.isHittable { app.swipeUp() }
            XCTAssertTrue(card.waitForExistence(timeout: 10)); card.tap()
            XCTAssertTrue(result.waitForExistence(timeout: 15))
            XCTAssertEqual(result.label, outcome)
            app.buttons["accuracy.strike"].tap()
            XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "accuracy.questionInfo").firstMatch.label.contains("2/15"))
            app.buttons["accuracy.back"].tap()
        }
    }

    func testAccuracyExhaustedQuotaGatesStartingNotOpeningProject() throws {
        continueAfterFailure = false
        let app = XCUIApplication.launchClean(extraArgs: ["-forceNonPremium", "-w7.forceDailyLimit", "-v50.inMemoryStore"])
        defer { app.terminate() }
        app.switchTab(.angle); app.buttons["angleHomeTab_准度"].tap()
        XCTAssertFalse(app.buttons["2D准度"].exists); XCTAssertFalse(app.buttons["3D准度"].exists)
        let card = app.buttons["准度练习"]
        if !card.isHittable { app.swipeUp() }
        XCTAssertTrue(card.waitForExistence(timeout: 5)); card.tap()
        XCTAssertTrue(app.buttons["accuracy.start"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["subscription.close"].exists)
        app.buttons["accuracy.start"].tap()
        XCTAssertTrue(app.buttons["subscription.close"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["accuracy.strike"].exists)
        app.buttons["subscription.close"].tap()
        XCTAssertTrue(app.buttons["training.settingsCancel"].exists)
    }

}
