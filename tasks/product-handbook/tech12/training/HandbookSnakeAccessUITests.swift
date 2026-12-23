import XCTest

// Isolated simulator target only. No purchase or activation.
final class HandbookSnakeAccessUITests: XCTestCase {
    func testFreeCourse() { course(false) }
    func testProCourse() { course(true) }
    func testFreePlan() { plan(false) }
    func testProPlan() { plan(true) }
    func testFreeFavorites() { favorites(false) }
    func testProFavorites() { favorites(true) }

    private func launch(_ pro: Bool) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: [
            "-app.language.v1", "zh-Hans", "-v50.inMemoryStore", "-v53.authenticatedProfileFixture",
            "-freeLayout.ephemeral", "-drillTryout.hasSeenGestureHint", "YES",
            pro ? "-forcePremium" : "-forceNonPremium"
        ])
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        return app
    }

    private func capture(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private func press(_ e: XCUIElement) {
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(
            format: "exists == true AND hittable == true AND enabled == true"), object: e)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed, e.description)
        e.tap()
    }

    private func openCourse(_ app: XCUIApplication) {
        app.switchTab(.drillLibrary)
        let field = app.textFields["librarySearchField"]
        press(field)
        field.typeText("初级蛇彩\n")
        let card = app.buttons["drillCard_drill_c042"]
        XCTAssertTrue(card.waitForExistence(timeout: 12))
        XCTAssertTrue(card.label.contains("初级蛇彩"))
        press(card)
        XCTAssertTrue(app.navigationBars["初级蛇彩"].waitForExistence(timeout: 18))
        XCTAssertTrue(app.buttons["addToTrainingButton"].waitForExistence(timeout: 12))
        XCTAssertFalse(app.buttons["subscription.close"].exists)
        capture("c042-open")
    }

    private func course(_ pro: Bool) {
        let app = launch(pro)
        defer { app.terminate() }
        openCourse(app)
        press(app.buttons["bottomTryoutButton"])
        for (index, count) in [8,5].enumerated() {
            let option = app.buttons["tryoutFormation_\(index)"]
            XCTAssertTrue(option.waitForExistence(timeout: 10))
            XCTAssertTrue(option.label.contains("\(count) 杆"), option.label)
        }
        capture("c042-options")
        press(app.buttons[pro ? "tryoutFormation_1" : "tryoutFormation_0"])
        let brief = app.descendants(matching: .any).matching(identifier: "tryout.briefCard").firstMatch
        XCTAssertTrue(brief.waitForExistence(timeout: 30))
        XCTAssertFalse(app.buttons["subscription.close"].exists)
        capture("c042-arrived")
        press(brief)
        XCTAssertTrue(app.buttons["dailyClearance.strike"].waitForExistence(timeout: 12))
        XCTAssertTrue(brief.waitForNonExistence(timeout: 8))
        capture("c042-table")
    }

    private func favorites(_ pro: Bool) {
        let app = launch(pro)
        defer { app.terminate() }
        openCourse(app)
        let favorite = app.buttons["drillDetail.favorite"]
        XCTAssertEqual(favorite.label, "收藏")
        press(favorite)
        let saved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "取消收藏"), object: favorite)
        XCTAssertEqual(XCTWaiter.wait(for: [saved], timeout: 10), .completed)
        press(app.navigationBars["初级蛇彩"].buttons.firstMatch)
        let card = app.buttons["drillCard_drill_c042"]
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        XCTAssertEqual(card.value as? String, "已收藏")
        XCTAssertEqual(app.textFields["librarySearchField"].value as? String, "初级蛇彩")
        app.switchTab(.profile)
        let list = app.buttons["收藏"].firstMatch
        for _ in 0..<4 where !list.isHittable { app.swipeUp() }
        press(list)
        XCTAssertTrue(app.navigationBars["收藏"].waitForExistence(timeout: 10))
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "初级蛇彩")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        capture("c042-favorites")
        press(row)
        XCTAssertTrue(app.navigationBars["初级蛇彩"].waitForExistence(timeout: 18))
        XCTAssertTrue(favorite.waitForExistence(timeout: 10))
        XCTAssertEqual(favorite.label, "取消收藏")
        press(app.buttons["bottomTryoutButton"])
        XCTAssertTrue(app.buttons["tryoutFormation_1"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["subscription.close"].exists)
        capture("c042-favorites-unlocked")
    }

    private func plan(_ pro: Bool) {
        let app = launch(pro)
        defer { app.terminate() }
        let poster = app.buttons["planPoster-plan_positioning2"]
        for _ in 0..<16 {
            if poster.exists && poster.isHittable && poster.frame.midY < app.frame.height - 110 { break }
            app.swipeUp(velocity: 620)
        }
        press(poster)
        let first = app.buttons["planStage-plan_positioning2.stage01"]
        XCTAssertTrue(first.waitForExistence(timeout: 15))
        let primary = app.buttons["planDetail.primaryCTA"]
        let locked = app.buttons["解锁此计划"]
        let expected = pro ? primary : locked
        XCTAssertTrue(expected.waitForExistence(timeout: 10))
        XCTAssertFalse((pro ? locked : primary).exists)
        capture("positioning2-detail")
        press(expected)
        if pro {
            XCTAssertTrue(app.alerts.buttons["确定激活"].waitForExistence(timeout: 10))
            XCTAssertFalse(app.buttons["subscription.close"].exists)
            capture("positioning2-confirm")
            press(app.alerts.buttons["取消"])
        } else {
            let close = app.buttons["subscription.close"]
            XCTAssertTrue(close.waitForExistence(timeout: 12))
            XCTAssertFalse(app.alerts.buttons["确定激活"].exists)
            capture("positioning2-locked")
            press(close)
        }
        XCTAssertTrue(expected.waitForExistence(timeout: 10))
    }
}
