import XCTest

final class SnakePracticeUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }
    override func tearDownWithError() throws { app?.terminate() }

    private func launch(direct: Bool = true) {
        var args = ["-forcePremium", "-v51.followSystemAppearance", "-3dDrag.probe", "-snakePractice.resetHistory",
                    "-showTableGrid", "NO", "-snakePractice.count", "5", "-snakePractice.mode", "沿线清台", "-snakePractice.view3D", "NO"]
        if direct { args.append("-deeplink.snakePractice") }
        app = .launchClean(extraArgs: args)
        if !direct {
            app.switchTab(.angle)
            app.buttons["angleHomeTab_走位"].tap()
            let card = app.buttons["蛇彩练习"]
            for _ in 0..<4 {
                if card.exists && card.isHittable { break }
                app.swipeUp()
            }
            XCTAssertTrue(card.waitForExistence(timeout: 10))
            do { try snap("00-train-entry-last") } catch { XCTFail("Entry screenshot: \(error)") }
            card.tap()
        }
        XCTAssertTrue(app.buttons["snake.start"].waitForExistence(timeout: 10))
    }
    private func ready(_ element: XCUIElement, timeout: TimeInterval = 45) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "exists == true AND enabled == true"), object: element)], timeout: timeout), .completed)
    }
    private func snap(_ name: String) throws {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
        let env = ProcessInfo.processInfo.environment
        if let path = env["V52_SHOT_DIR"] ?? env["TEST_RUNNER_V52_SHOT_DIR"] {
            try FileManager.default.createDirectory(atPath: path, withIntermediateDirectories: true)
            try shot.pngRepresentation.write(to: URL(fileURLWithPath: path).appendingPathComponent(name + ".png"))
        }
    }
    private var state: XCUIElement { app.descendants(matching: .any)["snake.landscape"] }
    private var table: XCUIElement { app.descendants(matching: .any)["table.scene"] }
    private func balls() throws -> [[String: Any]] {
        let text = try XCTUnwrap(table.value as? String)
        let data = try XCTUnwrap(text.data(using: .utf8))
        let value = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try XCTUnwrap(value["balls"] as? [[String: Any]])
    }
    private func ball(_ key: String) throws -> [String: Any] {
        try XCTUnwrap(try balls().first { $0["key"] as? String == key })
    }
    private func start() {
        app.buttons["snake.start"].tap()
        XCTAssertTrue(state.waitForExistence(timeout: 30))
        if UIDevice.current.userInterfaceIdiom != .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        ready(app.buttons["dailyClearance.strike"])
    }
    private func menu() {
        ready(app.buttons["freeplay.moreMenu"])
        app.buttons["freeplay.moreMenu"].tap()
        XCTAssertTrue(app.buttons["snake.settings"].waitForExistence(timeout: 5))
    }
    private func restart() {
        ready(app.buttons["snake.restart"])
        app.buttons["snake.restart"].tap()
        XCTAssertTrue(app.buttons["snake.restart.confirm"].waitForExistence(timeout: 5))
        app.buttons["snake.restart.confirm"].tap()
    }
    private func chooseCount(_ count: Int) {
        app.buttons["snake.count"].tap()
        let option = app.buttons["snake.count.\(count)"]
        for _ in 0..<3 {
            if option.exists && option.isHittable { break }
            let menu = app.collectionViews.containing(NSPredicate(format: "identifier BEGINSWITH %@", "snake.count.")).firstMatch
            if menu.exists { menu.swipeUp() }
        }
        XCTAssertTrue(option.waitForExistence(timeout: 5), app.debugDescription)
        option.tap()
    }
    private func checkPalette(_ count: Int) {
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "paletteBall_")).count, count)
        XCTAssertFalse(app.buttons["paletteBall_cueBall"].exists)
        XCTAssertFalse(app.buttons["paletteBall__\(count+1)"].exists)
        XCTAssertFalse(app.buttons["break.entry"].exists)
    }

    func testProEntryGatesFreeAndAllowsPremium() throws {
        app = .launchClean(extraArgs: ["-forceNonPremium", "-v54.forceLight"])
        app.switchTab(.angle)
        app.buttons["angleHomeTab_走位"].tap()
        let card = app.buttons["蛇彩练习"]
        for _ in 0..<4 {
            if card.exists && card.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        try snap("pro-01-locked-entry")
        card.tap()
        XCTAssertTrue(app.buttons["subscription.close"].waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["snake.start"].exists)
        try snap("pro-02-subscription")
        app.buttons["subscription.close"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["snake.start"].exists)
        app.terminate()

        launch(direct: false)
        XCTAssertFalse(app.buttons["subscription.close"].exists)
        try snap("pro-03-member-settings")
    }

    func testCountsRandomSettingsAndStandardViews() throws {
        launch()
        XCTAssertFalse(app.descendants(matching: .any)["snake.preview"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["snake.arrangement"].exists)
        try snap("01-settings-five")
        start(); checkPalette(5)
        try snap("02-five-2d")
        for count in [3, 4, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15] {
            menu(); app.buttons["snake.settings"].tap()
            chooseCount(count)
            if count == 15 {
                app.segmentedControls["snake.mode"].buttons["按号"].tap()
                XCTAssertFalse(app.descendants(matching: .any)["snake.preview"].exists)
                XCTAssertFalse(app.descendants(matching: .any)["snake.arrangement"].exists)
                try snap("05-settings-fifteen")
            }
            start(); checkPalette(count)
            try snap("table-\(count)-2d")
        }
        let before = try balls().map { $0["key"] as! String }.sorted()
        menu(); app.buttons["freeplay.cameraMode"].tap()
        XCTAssertEqual(app.buttons["freeplay.cameraMode"].value as? String, "3D")
        app.buttons["关闭菜单"].tap()
        ready(app.buttons["dailyClearance.strike"])
        XCTAssertEqual(try balls().map { $0["key"] as! String }.sorted(), before)
        checkPalette(15)
        try snap("07-fifteen-3d")
        menu(); try snap("08-standard-menu")
        XCTAssertFalse(app.buttons["snake.help"].exists)
        XCTAssertFalse(app.buttons["snake.next"].exists)
        app.buttons["关闭菜单"].tap()
        if UIDevice.current.userInterfaceIdiom == .pad {
            menu(); app.buttons["freeplay.cameraMode"].tap(); app.buttons["关闭菜单"].tap()
            XCUIDevice.shared.orientation = .portrait
            ready(app.buttons["dailyClearance.strike"])
            checkPalette(15); try snap("10-ipad-portrait")
            XCUIDevice.shared.orientation = .landscapeLeft
            ready(app.buttons["dailyClearance.strike"])
            checkPalette(15); try snap("11-ipad-landscape")
        }
    }

    func testRealEntryPlacementStrokeReplayUndoAndRestart() throws {
        launch(direct: false)
        start(); checkPalette(5)
        let cue = try ball("cueBall")
        XCTAssertEqual(cue["draggable"] as? Bool, true)
        for target in try balls() where target["key"] as? String != "cueBall" {
            XCTAssertEqual(target["draggable"] as? Bool, false)
        }
        let point = try XCTUnwrap(cue["screen"] as? [Double])
        let from = table.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: point[0], dy: point[1]))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(.init(dx: 90, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
        ready(app.buttons["dailyClearance.strike"])
        let placed = try XCTUnwrap(try ball("cueBall")["world"] as? [Double])
        let old = try XCTUnwrap(cue["world"] as? [Double])
        XCTAssertGreaterThan(abs(placed[0]-old[0])+abs(placed[2]-old[2]), 0.01)
        let beforeShot = try balls()
        app.buttons["paletteBall__3"].tap()
        XCTAssertTrue((state.value as? String ?? "").contains("目标_1"))
        app.buttons["dailyClearance.strike"].tap()
        let choice = app.buttons["snake.failure.retry"]
        XCTAssertTrue(choice.waitForExistence(timeout: 60))
        XCTAssertTrue(app.buttons["snake.failure.retry"].exists)
        XCTAssertTrue(app.buttons["snake.failure.restart"].exists)
        try snap("12-failure-choice")
        app.buttons["snake.failure.retry"].tap()
        ready(app.buttons["dailyClearance.strike"])
        XCTAssertTrue((state.value as? String ?? "").contains("母球可摆true"))
        for expected in beforeShot {
            let key = try XCTUnwrap(expected["key"] as? String)
            let a = try XCTUnwrap(expected["world"] as? [Double])
            let b = try XCTUnwrap(try ball(key)["world"] as? [Double])
            XCTAssertEqual(a[0],b[0],accuracy:0.0001); XCTAssertEqual(a[2],b[2],accuracy:0.0001)
        }
        try snap("13-undo")
        menu(); app.buttons["snake.settings"].tap()
        chooseCount(10)
        app.buttons["snake.settingsCancel"].tap()
        checkPalette(5)
        restart()
        ready(app.buttons["dailyClearance.strike"])
        XCTAssertTrue((state.value as? String ?? "").contains("母球可摆true"))
        checkPalette(5)
    }
    private var recordRows: XCUIElementQuery {
        // SwiftUI can expose the enclosing DisclosureGroup identifier on a combined row.
        app.descendants(matching: .any).matching(NSPredicate(
            format: "identifier BEGINSWITH %@ OR (identifier == %@ AND label MATCHES %@)",
            "snake.record.", "snake.recentPractice", ".*[0-9]+颗.*(成功|失败).* [0-9]+/[0-9]+.*"))
    }
    private func revealRecords() {
        for _ in 0..<4 {
            if recordRows.firstMatch.exists && recordRows.firstMatch.isHittable { return }
            app.collectionViews.firstMatch.swipeUp()
        }
        XCTAssertTrue(recordRows.firstMatch.isHittable, app.debugDescription)
    }
    private func relaunchWithoutConfigurationOverrides() {
        app.terminate()
        XCUIDevice.shared.orientation = .portrait
        var args = app.launchArguments
        for key in ["-snakePractice.count", "-snakePractice.mode"] {
            if let index = args.firstIndex(of: key) { args.removeSubrange(index...index+1) }
        }
        args.removeAll { $0 == "-snakePractice.resetHistory" }
        app.launchArguments = args
        app.launch()
        XCTAssertTrue(app.buttons["snake.start"].waitForExistence(timeout: 20))
    }
    func testChoiceMemoryAndUnplayedRestartExitDoNotCreateHistory() throws {
        launch()
        chooseCount(9)
        app.segmentedControls["snake.mode"].buttons["按号"].tap()
        relaunchWithoutConfigurationOverrides()
        XCTAssertTrue(app.buttons["snake.count"].label.contains("9") || (app.buttons["snake.count"].value as? String ?? "").contains("9"))
        XCTAssertTrue(app.segmentedControls["snake.mode"].buttons["按号"].isSelected)
        try snap("20-remembered-settings")
        start(); checkPalette(9)
        restart()
        ready(app.buttons["dailyClearance.strike"])
        menu(); app.buttons["snake.settings"].tap()
        XCTAssertTrue(app.staticTexts["暂无训练记录"].exists)
        XCTAssertEqual(recordRows.count, 0)
        try snap("21-unplayed-restart-no-record")
        app.buttons["snake.settingsCancel"].tap()
        app.buttons["dailyClearance.back"].tap()
        relaunchWithoutConfigurationOverrides()
        XCTAssertTrue(app.staticTexts["暂无训练记录"].exists)
        XCTAssertEqual(recordRows.count, 0)
        try snap("22-unplayed-exit-no-record")
        start()
        relaunchWithoutConfigurationOverrides()
        XCTAssertTrue(app.staticTexts["暂无训练记录"].exists)
        XCTAssertEqual(recordRows.count, 0)
    }

    func testW14SnakeMissRestoresObservationOnRetry() throws {
        launch(); start()
        menu()
        let camera = app.buttons["freeplay.cameraMode"]
        ready(camera)
        if camera.value as? String != "3D" { camera.tap() }
        app.buttons["关闭菜单"].tap()
        let power = app.descendants(matching: .any)["shotStage.powerBar"]
        power.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1)).press(forDuration: 0.05,
            thenDragTo: power.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)),
            withVelocity: .fast, thenHoldForDuration: 0.05)
        try verifyW14Observation(app, "A04-miss", reset: false)
        func anchor() throws -> [Double]? {
            let raw = try XCTUnwrap(table.value as? String)
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
            return json["cloth"] as? [Double]
        }
        let point = try XCTUnwrap(try anchor())
        ready(app.buttons["dailyClearance.strike"])
        app.buttons["dailyClearance.strike"].tap()
        let retry = app.buttons["snake.failure.retry"]
        XCTAssertTrue(retry.waitForExistence(timeout: 60))
        try snap("A04-failure")
        retry.tap()
        ready(app.buttons["dailyClearance.strike"])
        let restored = XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            (try? anchor()) == point
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [restored], timeout: 10), .completed)
        try snap("A04-retry")
    }

    func testFailureRestartChoiceRecordsAndRetryRestoresWithoutRecording() throws {
        launch(); start()
        let power = app.descendants(matching: .any)["shotStage.powerBar"]
        let from = power.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.1))
        from.press(forDuration: 0.05, thenDragTo: power.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)), withVelocity: .fast, thenHoldForDuration: 0.05)
        ready(app.buttons["dailyClearance.strike"])
        app.buttons["dailyClearance.strike"].tap()
        XCTAssertTrue(app.buttons["snake.failure.retry"].waitForExistence(timeout: 60))
        try snap("30-miss-choice")
        app.buttons["snake.failure.retry"].tap()
        ready(app.buttons["dailyClearance.strike"])
        menu(); app.buttons["snake.settings"].tap()
        XCTAssertTrue(app.staticTexts["暂无训练记录"].exists)
        app.buttons["snake.settingsCancel"].tap()
        app.buttons["dailyClearance.strike"].tap()
        XCTAssertTrue(app.buttons["snake.failure.retry"].waitForExistence(timeout: 60))
        app.buttons["snake.failure.restart"].tap()
        ready(app.buttons["dailyClearance.strike"])
        menu(); app.buttons["snake.settings"].tap()
        revealRecords()
        XCTAssertEqual(recordRows.count, 1)
        XCTAssertTrue(recordRows.firstMatch.label.contains("失败"))
        XCTAssertTrue(recordRows.firstMatch.label.contains("0/5"))
        try snap("31-failure-record")
    }

    private func aimSnakeAtUpperMiddle() throws {
        let value = try XCTUnwrap(table.value as? String).data(using: .utf8)!
        let probe = try XCTUnwrap(JSONSerialization.jsonObject(with: value) as? [String: Any])
        let pockets = try XCTUnwrap(probe["pockets"] as? [[String: Any]])
        let pocket = try XCTUnwrap(pockets.first { $0["index"] as? Int == 4 }?["screen"] as? [Double])
        // Aim a cut from below ball 2 toward the leftmost ball and upper middle
        // pocket; the earlier shallow/straight inputs actually scratched.
        let cue = try XCTUnwrap(try ball("cueBall")["screen"] as? [Double])
        let second = try XCTUnwrap(try ball("_2")["screen"] as? [Double])
        let origin = table.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(.init(dx: cue[0], dy: cue[1])).press(forDuration: 0.1,
            thenDragTo: origin.withOffset(.init(dx: second[0] + 60, dy: cue[1])), withVelocity: .slow, thenHoldForDuration: 0.1)
        let placed = try XCTUnwrap(try ball("cueBall")["world"] as? [Double])
        // Shared ball dragging reserves 52 pt for finger clearance, plus one
        // recognizer sample before tracking. Verify the actual result, not the finger endpoint.
        XCTAssertGreaterThan(placed[0], -0.05, "Cue must cross the drag dead zone")
        XCTAssertLessThan(placed[0], 0.1)
        XCTAssertEqual(placed[2], 0.3175, accuracy: 0.01)
        origin.withOffset(.init(dx: pocket[0], dy: pocket[1])).tap()
        ready(app.buttons["dailyClearance.strike"])
    }

    func testLegalStrokeReplayDoesNotChangeProgressOrRecord() throws {
        launch(); chooseCount(3); start()
        // Refresh the native probe after the forced landscape layout has settled.
        menu(); app.buttons["关闭菜单"].tap()
        try aimSnakeAtUpperMiddle()
        print("SNAKE_FIXTURE_STATE", state.value ?? "nil")
        print("SNAKE_FIXTURE_BALLS", try balls())
        try snap("38-legal-fixture-aim")
        app.buttons["dailyClearance.strike"].tap()
        ready(app.buttons["dailyClearance.playback"], timeout: 60)
        try snap("39-legal-fixture-outcome")
        XCTAssertFalse(app.buttons["snake.failure.retry"].exists, app.buttons["snake.failure.retry"].debugDescription)
        XCTAssertTrue((state.value as? String ?? "").contains("目标_2"))
        let settled = state.value as? String
        app.buttons["dailyClearance.playback"].tap()
        ready(app.buttons["dailyClearance.undo"], timeout: 60)
        XCTAssertEqual(state.value as? String, settled)
        try snap("40-legal-stroke-replayed")
        restart()
        ready(app.buttons["dailyClearance.strike"])
        menu(); app.buttons["snake.settings"].tap()
        revealRecords()
        XCTAssertTrue(recordRows.firstMatch.label.contains("1/3"))
        try snap("41-partial-score-record")
    }

    func testSettingsRestartGridAndTemporaryDrag() throws {
        launch()
        let modes = app.segmentedControls["snake.mode"]
        XCTAssertTrue(app.staticTexts["击球顺序"].exists)
        modes.buttons["从右到左"].tap()
        try snap("50-settings-three-orders")
        relaunchWithoutConfigurationOverrides()
        XCTAssertTrue(app.segmentedControls["snake.mode"].buttons["从右到左"].isSelected)
        start()
        XCTAssertTrue(app.staticTexts["母球自由球上手"].exists)
        let one = try XCTUnwrap(try ball("_1")["world"] as? [Double])
        let five = try XCTUnwrap(try ball("_5")["world"] as? [Double])
        XCTAssertGreaterThan(one[0], five[0])
        try snap("51-start-ball-in-hand")
        app.buttons["snake.restart"].tap()
        try snap("52-restart-confirmation")
        app.buttons["snake.restart.cancel"].tap()
        menu()
        XCTAssertFalse(app.buttons["snake.help"].exists)
        XCTAssertFalse(app.buttons["snake.next"].exists)
        app.scrollViews["dailyClearance.menuScroll"].swipeUp()
        try snap("53-practice-menu")
        app.scrollViews["dailyClearance.menuScroll"].swipeDown()
        // Repeated toggles must update the actual rendered table, including after idle.
        for index in 0..<4 {
            app.buttons["menu.tableGrid"].tap()
            try snap("54-grid-\(index)")
        }
        app.buttons["freeplay.cameraMode"].tap()
        app.buttons["关闭菜单"].tap()
        ready(app.buttons["shotCamera.temporaryTopDown"])
        app.buttons["shotCamera.temporaryTopDown"].tap()
        let cue = try XCTUnwrap(try ball("cueBall")["screen"] as? [Double])
        let origin = table.coordinate(withNormalizedOffset: .zero)
        let from = origin.withOffset(.init(dx: cue[0], dy: cue[1]))
        // Drag toward the center so all device sizes have enough legal table room.
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(.init(dx: -110, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.3)
        let after = try XCTUnwrap(try ball("cueBall")["screen"] as? [Double])
        let travel = cue[0] - after[0]
        XCTAssertGreaterThan(travel, 15)
        XCTAssertLessThan(travel, 65, "Temporary 2D must reserve at least 45pt of finger clearance")
        try snap("55-temporary-drag-clearance")
        app.buttons["shotCamera.temporaryTopDown"].tap()
        for index in 0..<3 {
            menu(); app.buttons["menu.tableGrid"].tap()
            try snap("57-grid-3d-\(index)")
            app.buttons["关闭菜单"].tap()
        }
        ready(app.buttons["snake.restart"])
        app.buttons["snake.restart"].tap()
        try snap("56-3d-restart-confirmation")
        app.buttons["snake.restart.confirm"].tap()
        menu(); app.buttons["snake.settings"].tap()
        XCTAssertTrue(app.staticTexts["暂无训练记录"].exists)
    }

    func testSharedDailyConfirmationsAndFreePlayDrag() throws {
        app = .launchClean(extraArgs: ["-forcePremium", "-v51.followSystemAppearance", "-deeplink.dailyClearance",
            "-dailyClearance.resetState", "-dailyClearance.resetHomeState", "-dailyClearance.fixture=progress"])
        let daily = app.descendants(matching: .any)["dailyClearance.landscape"]
        XCTAssertTrue(daily.waitForExistence(timeout: 30))
        XCUIDevice.shared.orientation = .landscapeLeft
        for dimension in ["2D", "3D"] {
            app.buttons["freeplay.moreMenu"].tap()
            let mode = app.buttons["freeplay.cameraMode"]
            if mode.value as? String != dimension { mode.tap() }
            app.buttons["关闭菜单"].tap()
            ready(app.buttons["break.entry"])
            app.buttons["break.entry"].tap()
            XCTAssertTrue(app.buttons["dailyClearance.confirmBreak"].waitForExistence(timeout: 5))
            try snap("60-daily-\(dimension)-restart")
            app.buttons["dailyClearance.confirmBreak"].tap()
            app.buttons["freeplay.moreMenu"].tap()
            app.buttons["dailyClearance.changeGame"].tap()
            app.buttons["dailyClearance.game.fourBall"].tap()
            XCTAssertTrue(app.buttons["dailyClearance.gameChangeCancel"].waitForExistence(timeout: 5))
            try snap("61-daily-\(dimension)-change-game")
            app.buttons["dailyClearance.gameChangeCancel"].tap()
        }
        app.terminate()
        app = .launchClean(extraArgs: ["-forcePremium", "-v51.followSystemAppearance", "-deeplink.freePlay", "-3dDrag.probe"])
        XCTAssertTrue(table.waitForExistence(timeout: 30))
        XCUIDevice.shared.orientation = .landscapeLeft
        app.buttons["freeplay.moreMenu"].tap()
        let mode = app.buttons["freeplay.cameraMode"]
        if mode.value as? String != "3D" { mode.tap() }
        app.buttons["关闭菜单"].tap()
        ready(app.buttons["shotCamera.temporaryTopDown"])
        app.buttons["shotCamera.temporaryTopDown"].tap()
        let cue = try XCTUnwrap(try ball("cueBall")["screen"] as? [Double])
        let from = table.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: cue[0], dy: cue[1]))
        let dx: Double = cue[0] > table.frame.width / 2 ? -110 : 110
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(.init(dx: dx, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.3)
        let after = try XCTUnwrap(try ball("cueBall")["screen"] as? [Double])
        let travel = abs(after[0] - cue[0])
        XCTAssertGreaterThan(travel, 15)
        XCTAssertLessThan(travel, 65)
        try snap("62-freeplay-temporary-drag")
        app.terminate()
        app = .launchClean(extraArgs: ["-forcePremium", "-v51.followSystemAppearance", "-dailyInteraction.sharedPage=composer"])
        XCTAssertTrue(table.waitForExistence(timeout: 30))
        XCUIDevice.shared.orientation = .landscapeLeft
        app.buttons["freeplay.moreMenu"].tap()
        let reset = app.buttons["composer.reset"]
        if !reset.isHittable { app.scrollViews["dailyClearance.menuScroll"].swipeUp() }
        reset.tap()
        XCTAssertTrue(app.buttons["composer.reset.cancel"].waitForExistence(timeout: 5))
        try snap("63-composer-reset")
        app.buttons["composer.reset.cancel"].tap()

    }

}


// MARK: - B6. Use the visible practice card and an actual legal shot.
extension SnakePracticeUITests {
    func testSnakeLanguageHans() throws { try exerciseSnakeLanguage("zh-Hans") }
    func testSnakeLanguageHant() throws { try exerciseSnakeLanguage("zh-Hant") }
    func testSnakeLanguageEnglish() throws { try exerciseSnakeLanguage("en") }

    private struct SnakeCopy {
        let code: String
        func text(_ hans: String, _ hant: String, _ english: String) -> String {
            code == "en" ? english : code == "zh-Hant" ? hant : hans
        }
        var nextOne: String { text("目标_1", "下一顆目標球是 1 號球", "Next ball 1") }
        var nextTwo: String { text("目标_2", "下一顆目標球是 2 號球", "Next ball 2") }
        var canPlace: String { text("母球可摆true", "可自由擺放母球", "Ball in hand") }
    }

    private func snakeEvidence(_ scene: String, _ copy: SnakeCopy) throws {
        let name = "language-snake-" + scene + "-" + copy.code
        try snap(name)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func exerciseSnakeLanguage(_ code: String) throws {
        #if targetEnvironment(simulator)
        let copy = SnakeCopy(code: code)
        app = .launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString, "-freeLayout.ephemeral",
            "-forcePremium", "-v54.forceLight", "-3dDrag.probe", "-showTableGrid", "NO",
            "-snakePractice.resetHistory", "-snakePractice.count", "3", "-snakePractice.mode", "沿线清台",
            "-snakePractice.view3D", "NO", "-app.language.v1", code
        ])
        try openSnakeCard(copy)
        try checkSnakeSettings(copy)
        start()
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let frame = self.app.windows.firstMatch.frame
            return frame.width > frame.height
        }, object: nil)], timeout: 10), .completed)
        menu()
        let close = app.buttons["dailyClearance.menuClose"]
        if close.exists { close.tap() } else {
            app.buttons[copy.text("关闭菜单", "關閉選單", "Close menu")].firstMatch
                .coordinate(withNormalizedOffset: .init(dx: 0.03, dy: 0.7)).tap()
        }
        ready(app.buttons["dailyClearance.strike"])
        XCTAssertEqual(state.label, copy.text("蛇彩练习状态", "蛇彩練習狀態", "Snake drill status"))
        checkPalette(3)
        try aimSnakeAtUpperMiddle()
        try checkSnakeReplayAndRetry(copy)
        #else
        throw XCTSkip("The history-reset fixture is limited to dedicated UI test simulators.")
        #endif
    }

    private func openSnakeCard(_ copy: SnakeCopy) throws {
        // The floating iPad tab can be a PopUpButton. The section and card keep their source IDs.
        let tab = copy.text("练习", "練習", "Practice")
        let tabs = app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ OR label == %@", tab, tab))
        XCTAssertTrue(tabs.firstMatch.waitForExistence(timeout: 10))
        let target = try XCTUnwrap(tabs.allElementsBoundByIndex.first { $0.isHittable })
        target.tap()
        let position = app.buttons["angleHomeTab_走位"]
        XCTAssertTrue(position.waitForExistence(timeout: 10))
        position.tap()
        let card = app.buttons["蛇彩练习"]
        for _ in 0..<5 {
            if card.exists && card.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(card.isHittable)
        XCTAssertTrue(card.label.contains(copy.text("蛇彩练习", "蛇彩練習", "Snake drill")), card.label)
        XCTAssertTrue(card.label.contains(copy.text("按指定顺序连续进球与走位", "依指定順序進球，為下一桿留好位置",
                                                     "Pocket each ball in order and leave a shot on the next.")), card.label)
        try snakeEvidence("entry", copy)
        card.tap()
    }

    private func checkSnakeSettings(_ copy: SnakeCopy) throws {
        let start = app.buttons["snake.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 10))
        XCTAssertEqual(start.label, copy.text("开始练习", "開始練習", "Start"))
        let control = app.segmentedControls["snake.mode"]
        let left = control.buttons[copy.text("从左到右", "從左到右", "Left to right")]
        XCTAssertTrue(left.isSelected)
        XCTAssertTrue(control.buttons[copy.text("从右到左", "從右到左", "Right to left")].exists)
        let numbered = control.buttons[copy.text("按号", "按球號", "By number")]
        numbered.tap()
        XCTAssertTrue(numbered.isSelected)
        let hint = copy.text("按所选的按号顺序", "球號隨機排列", "in numerical order")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", hint))
            .firstMatch.waitForExistence(timeout: 5))
        try snakeEvidence("settings", copy)
        left.tap()
        XCTAssertTrue(left.isSelected)
    }

    private func checkSnakeReplayAndRetry(_ copy: SnakeCopy) throws {
        let shoot = app.buttons["dailyClearance.strike"]
        let undo = app.buttons["dailyClearance.undo"]
        let replay = app.buttons["dailyClearance.playback"]
        XCTAssertEqual(shoot.label, copy.text("击球", "擊球", "Shoot"))
        XCTAssertEqual(undo.label, copy.text("重打", "重打", "Retry shot"))
        XCTAssertEqual(replay.label, copy.text("回放", "重播", "Replay"))
        XCTAssertEqual(app.buttons["snake.restart"].label, copy.text("重新开始", "重新開始", "Restart"))
        let before = try XCTUnwrap(state.value as? String)
        XCTAssertTrue(before.contains(copy.nextOne) && before.contains(copy.canPlace), before)
        let positions = try balls()
        try snakeEvidence("aim", copy)
        shoot.tap()
        ready(replay, timeout: 60)
        XCTAssertFalse(app.buttons["snake.failure.retry"].exists)
        let settled = try XCTUnwrap(state.value as? String)
        XCTAssertTrue(settled.contains(copy.nextTwo) && !settled.contains(copy.canPlace), settled)
        replay.tap()
        ready(undo, timeout: 60)
        XCTAssertEqual(state.value as? String, settled)
        try snakeEvidence("replayed", copy)
        undo.tap()
        ready(shoot)
        let restored = try XCTUnwrap(state.value as? String)
        XCTAssertTrue(restored.contains(copy.nextOne) && restored.contains(copy.canPlace), restored)
        XCTAssertFalse(undo.isEnabled)
        XCTAssertFalse(replay.isEnabled)
        XCTAssertEqual(try balls().count, positions.count)
        for expected in positions {
            let key = try XCTUnwrap(expected["key"] as? String)
            let a = try XCTUnwrap(expected["world"] as? [Double])
            let b = try XCTUnwrap(try ball(key)["world"] as? [Double])
            XCTAssertEqual(a[0], b[0], accuracy: 0.0001)
            XCTAssertEqual(a[2], b[2], accuracy: 0.0001)
        }
        try snakeEvidence("retry", copy)
    }
}

/// Real gestures, world-position assertions and permission parity across camera modes.
final class LegalBallMovementUITests: XCTestCase {
    private var app: XCUIApplication!
    private var prefix = "freeplay"
    private var route = ""
    private var evidenceRun = ""
    private struct Probe: Decodable {
        struct Ball: Decodable {
            let key: String
            let screen: [Double]
            let world: [Double]
            let draggable: Bool
        }
        let balls: [Ball]
        let camera: [Double]
        let panCount: Int
        struct Pocket: Decodable {
            let index: Int?
            let screen: [Double]
        }
        let pockets: [Pocket]?
        let cloth: [Double]?
        let virtualCue: [Double]?
        let verticalFOV: Double?
        let clothMoving: Bool?
        let previewFrames: Int?
        let addressAxis: [[Double]]?
        let diagramSurface: String
    }
    override func setUpWithError() throws { continueAfterFailure = false }
    override func tearDownWithError() throws { app?.terminate() }
    private var table: XCUIElement {
        let id = switch route {
        case "anglequiz3d": "angleTraining.scene"
        case "aimpoint3d": "aimPointTraining.scene"
        default: "table.scene"
        }
        return app.descendants(matching: .any).matching(identifier: id).firstMatch
    }
    private func ready(_ e: XCUIElement) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true"), object: e)], timeout: 45), .completed)
    }
    private func probe() throws -> Probe {
        try JSONDecoder().decode(Probe.self, from: Data(try XCTUnwrap(table.value as? String).utf8))
    }
    private func capture(_ label: String) throws {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = route + "-" + label; a.lifetime = .keepAlways; add(a)
        let p = XCTAttachment(string: try XCTUnwrap(table.value as? String))
        p.name = route + "-" + label + "-world"; p.lifetime = .keepAlways; add(p)
    }
    private func launch(_ page: String, extra: [String] = [], cameraAudit: Bool = false, viaTab: Bool = false) throws {
        route = page + evidenceRun
        XCUIDevice.shared.orientation = .landscapeLeft
        prefix = ["bank": "bankshot", "diamond": "reflection", "separation": "separationAngleAtlas", "cushion": "cushionEnglishAtlas"][page] ?? page
        var args = ["-forcePremium", "-v50.inMemoryStore", "-3dDrag.probe", "-v54.forceDark", "-drillTryout.hasSeenGestureHint", "YES"]
        switch page {
        case "formalComposer": prefix = "freeplay"
        case "freeplay": args += ["-deeplink.freePlay"]
        case "daily": prefix = "freeplay"; args += ["-deeplink.dailyClearance", "-dailyClearance.resetState", "-dailyClearance.resetHomeState"]
        case "snake": prefix = "freeplay"; args += ["-deeplink.snakePractice", "-snakePractice.count", "3"]
        case "multiball": prefix = "freeplay"; args += cameraAudit ? ["-multiBall.fixedSeed"] : ["-pro.route=multiBall", "-multiBall.fixedSeed"]
        case "photo": prefix = "freeplay"; args += ["-extract.confirmDemo"]
        case "silu": args += ["-deeplink.silu"]
        case "planthree": args += ["-deeplink.planThree", "-planThree.twoBall"]
        case "tryout": prefix = "freeplay"; args += ["-deeplink.tryout=drill_c042"]
        case "formation", "formationEditor": prefix = "freeplay"; args += ["-deeplink.customFormation", "-customFormation.owner=drag-audit-\(UUID())"]
        default:
            if ["composer", "shot"].contains(page) { prefix = "freeplay" }
            args += ["-dailyInteraction.sharedPage=" + page]
        }
        if viaTab { args.removeAll { $0.hasPrefix("-deeplink.") } }
        app = .launchClean(extraArgs: args + extra)
        if viaTab {
            if page == "daily" {
                app.switchTab(.training)
                let daily = app.buttons["trainingHome.dailyClearance"]
                ready(daily); daily.tap()
            } else if page == "tryout" {
                app.switchTab(.drillLibrary)
                let field = app.textFields["搜索动作"]
                ready(field); field.tap(); field.typeText("初级蛇彩")
                let card = app.descendants(matching: .any)["drillCard_drill_c042"]
                ready(card); card.tap()
                let entry = app.buttons["bottomTryoutButton"]
                ready(entry); entry.tap()
                let first = app.buttons["tryoutFormation_0"]
                ready(first); first.tap()
                let brief = app.descendants(matching: .any)["tryout.briefCard"]
                if brief.waitForExistence(timeout: 4) && brief.isHittable { brief.tap() }
            } else {
                app.switchTab(.angle)
                let tab = app.buttons["angleHomeTab_走位"]
                ready(tab); tab.tap()
                let card = app.buttons[page == "snake" ? "蛇彩练习" : "自定义球形"]
                for _ in 0..<5 { if card.exists && card.isHittable { break }; app.swipeUp() }
                ready(card); card.tap()
                if page == "formation" {
                    let new = app.buttons["formation.new"]
                    for _ in 0..<5 { if new.exists && new.isHittable { break }; app.swipeUp() }
                }
            }
        }
        if page == "photo" || (page == "multiball" && cameraAudit) {
            app.switchTab(.angle); ready(app.buttons["angleHomeTab_走位"]); app.buttons["angleHomeTab_走位"].tap()
            let card = app.buttons[page == "photo" ? "拍照建球形" : "多球走位"]
            for _ in 0..<6 { if card.exists && card.isHittable { break }; app.swipeUp() }
            ready(card); card.tap()
            if page == "photo" {
                ready(app.buttons["使用球形"]); app.buttons["使用球形"].tap()
                ready(app.buttons["分离角与走位"]); app.buttons["分离角与走位"].tap()
            }
        }
        if page == "formalComposer" {
            app.switchTab(.angle)
            let tab = app.buttons["angleHomeTab_走位"]
            ready(tab); tab.tap()
            let card = app.buttons["分离角与走位"]
            ready(card); card.tap()
        }
        if page == "formation" || page == "formationEditor" {
            ready(app.buttons["formation.new"]); app.buttons["formation.new"].tap()
            ready(app.buttons["paletteBall__1"]); app.buttons["paletteBall__1"].tap()
            if page == "formation" {
                ready(app.buttons["formation.edit.save"]); app.buttons["formation.edit.save"].tap()
                let save = app.alerts["保存模板"].buttons.matching(identifier: "formation.save.confirm").firstMatch
                ready(save); save.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                ready(app.buttons["formation.start"]); app.buttons["formation.start"].tap()
            }
        }
        if page == "snake" { ready(app.buttons["snake.start"]); app.buttons["snake.start"].tap() }
        if page == "multiball" {
            if cameraAudit {
                let mode = app.segmentedControls["multiBall.positionMode"].buttons["自主走位"]
                for _ in 0..<4 { if mode.exists && mode.isHittable { break }; app.swipeUp() }
                ready(mode); mode.tap()
            }
            let game = app.segmentedControls["multiBall.game"]
            ready(game.buttons["追分"]); game.buttons["追分"].tap()
            let start = app.buttons["multiBall.start"]
            ready(start); start.tap()
        }
        XCTAssertTrue(table.waitForExistence(timeout: 45))
        XCUIDevice.shared.orientation = .landscapeLeft
        if page == "tryout" {
            openMenu(); ready(app.buttons["tryout.mode"]); app.buttons["tryout.mode"].tap(); closeMenu()
        }
    }
    private func openMenu() {
        let more = app.buttons[prefix + (prefix == "freeplay" ? ".moreMenu" : ".more")]
        ready(more)
        // The floating button's AX activation point can be invalid after rotation;
        // use its actual visible centre, as for the existing menu backdrop tests.
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
    }
    private func closeMenu() {
        let dismiss = app.buttons[prefix == "freeplay" ? "关闭菜单" : prefix + ".dismissMenu"]
        if !dismiss.exists { return } // Some menu actions close their own panel.
        ready(dismiss); dismiss.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.8)).tap()
    }
    private func mode(_ value: String) {
        openMenu()
        let button = app.buttons[prefix + ".cameraMode"]; ready(button)
        if button.value as? String != value { button.tap() }
        // Solver pages apply stored view changes when the pending solve finishes.
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: button)], timeout: 15), .completed)
        closeMenu()
        if value == "3D" {
            let third = app.buttons["shotCamera.thirdPerson"]
            let observe = app.buttons["dailyClearance.observeTable"]
            if third.waitForExistence(timeout: 5) && !observe.exists {
                ready(third); third.tap()
            } else {
                ready(observe); observe.tap()
            }
        }
    }
    private func openClothOffsets(in original: Probe) -> [CGVector] {
        let size = table.frame.size
        let xs: [CGFloat] = [0.38, 0.62, 0.32, 0.68]
        let ys: [CGFloat] = [0.57, 0.50, 0.64]
        return  xs.flatMap { x in ys.map { CGVector(dx: x, dy: $0) } }.filter { offset in
            let x = Double(size.width * offset.dx), y = Double(size.height * offset.dy)
            func clear(_ point: [Double], _ radius: Double) -> Bool {
                hypot(x - point[0], y - point[1]) > radius
            }
            return original.balls.allSatisfy { clear($0.screen, 45) }
                && (original.pockets ?? []).allSatisfy { clear($0.screen, 55) }
        }
    }

    func testDailyFreeAimClothAndReturnToAim() throws {
        try launch("daily", extra: ["-dailyClearance.fixture=selection"], cameraAudit: true)
        mode("3D")
        openMenu()
        let menu = app.buttons["dailyClearance.aimModeMenu"]
        ready(menu)
        let scroll = app.scrollViews["dailyClearance.menuScroll"].firstMatch
        for _ in 0..<6 {
            if menu.isHittable && scroll.frame.contains(menu.frame) { break }
            let dy: CGFloat = menu.frame.midY < scroll.frame.midY ? 0.25 : -0.25
            let middle = scroll.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
            middle.press(forDuration: 0.1, thenDragTo: middle.withOffset(.init(dx: 0, dy: dy * scroll.frame.height)),
                         withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        menu.tap()
        let free = app.buttons["dailyClearance.aim.free"]
        ready(free)
        free.tap()
        XCTAssertEqual(free.value as? String, "已选")
        app.buttons["dailyClearance.menuClose"].tap()
        XCTAssertTrue(app.scrollViews["dailyClearance.menuScroll"].firstMatch.waitForNonExistence(timeout: 3))
        let third = app.buttons["shotCamera.thirdPerson"]
        ready(third)
        third.tap()
        waitForCameraToSettle()

        func aim(_ state: Probe) throws -> Double {
            let axis = try XCTUnwrap(state.addressAxis)
            return atan2(axis[1][2] - axis[0][2], axis[1][0] - axis[0][0])
        }
        func swipe(_ state: Probe) throws -> Probe {
            let offset = try XCTUnwrap(openClothOffsets(in: state).first)
            let start = table.coordinate(withNormalizedOffset: offset)
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 62, dy: 0)))
            waitForCameraToSettle()
            return try probe()
        }
        func retap(_ state: Probe) throws -> Probe {
            for offset in openClothOffsets(in: state).prefix(6) {
                table.coordinate(withNormalizedOffset: offset).tap()
                if try probe().cloth != state.cloth { break }
            }
            waitForCameraToSettle()
            let result = try probe()
            XCTAssertNotNil(result.cloth)
            XCTAssertNotEqual(result.cloth, state.cloth)
            XCTAssertEqual(try aim(result), try aim(state), accuracy: 0.00001)
            let heading = try clothHeading(state.camera)
            let after = try clothHeading(result.camera)
            XCTAssertEqual(after.x, heading.x, accuracy: 0.0001)
            XCTAssertEqual(after.y, heading.y, accuracy: 0.0001)
            return result
        }

        let initial = try probe()
        try capture("free-before")
        let aimed = try swipe(initial)
        XCTAssertNil(aimed.cloth)
        XCTAssertNotEqual(try aim(initial), try aim(aimed), accuracy: 0.00001)
        let observed = try retap(aimed)
        try capture("free-observed")
        let rotated = try swipe(observed)
        XCTAssertEqual(rotated.cloth, observed.cloth)
        XCTAssertEqual(try aim(rotated), try aim(aimed), accuracy: 0.00001)
        XCTAssertNotEqual(try clothHeading(rotated.camera), try clothHeading(observed.camera))
        let adjusted = try retap(rotated)
        XCTAssertEqual(adjusted.cloth?.last, observed.cloth?.last)
        try capture("free-adjusted")
        third.tap()
        waitForCameraToSettle()
        let reset = try probe()
        XCTAssertNil(reset.cloth)
        XCTAssertEqual(try aim(reset), try aim(aimed), accuracy: 0.00001)
        let resumed = try swipe(reset)
        XCTAssertNil(resumed.cloth)
        XCTAssertNotEqual(try aim(resumed), try aim(reset), accuracy: 0.00001)
        try assertRetained(initial, resumed)
        try capture("free-resumed")
    }

    private func exercisePocketPreview(_ name: String, duration: Double) throws {
        let button = app.buttons["shotCamera.pocketPreview"]
        ready(button)
        XCTAssertTrue(button.isHittable)
        let before = try probe()
        try capture(name + "-before")
        if duration > 1 {
            let held = expectation(description: "Held camera")
            DispatchQueue.global().asyncAfter(deadline: .now() + 2.2) {
                let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                a.name = self.route + "-" + name + "-held"
                a.lifetime = .keepAlways
                self.add(a)
                held.fulfill()
            }
            button.press(forDuration: duration)
            wait(for: [held], timeout: 6)
        } else {
            button.press(forDuration: duration)
        }
        waitForCameraToSettle()
        let after = try probe()
        try capture(name + "-restored")
        XCTAssertGreaterThan(try XCTUnwrap(after.previewFrames), before.previewFrames ?? 0)
        XCTAssertEqual(after.camera, before.camera)
        XCTAssertEqual(after.cloth, before.cloth)
        XCTAssertEqual(after.addressAxis, before.addressAxis)
        try assertRetained(before, after)
    }

    private func exerciseFirstPersonPreview() throws {
        let first = app.buttons["shotCamera.firstPerson"]
        ready(first)
        let before = try probe().camera
        first.tap()
        waitForCameraToSettle()
        XCTAssertNotEqual(try probe().camera, before)
        try exercisePocketPreview("first", duration: 3.5)
    }

    private func verifyPocketPreview(_ page: String, extra: [String] = []) throws {
        try launch(page, extra: extra, cameraAudit: true)
        mode("3D")
        waitForCameraToSettle()
        try exercisePocketPreview("line", duration: 3.5)
        try exerciseFirstPersonPreview()
    }

    func testPocketPreviewObjectOnly() throws {
        try launch("pocketTolerance", extra: ["-pocketTolerance.probe"], cameraAudit: true)
        mode("3D")
        waitForCameraToSettle()
        let button = app.buttons["shotCamera.pocketPreview"]
        XCTAssertTrue(button.exists)
        XCTAssertFalse(button.isEnabled)
        mode("2D")
        XCTAssertFalse(button.exists)
        let pockets = try XCTUnwrap(try probe().pockets)
        let point = try XCTUnwrap(pockets.first { $0.index == 4 }?.screen)
        table.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: point[0], dy: point[1])).tap()
        mode("3D")
        waitForCameraToSettle()
        try exercisePocketPreview("object", duration: 3.5)
        XCTAssertFalse(app.buttons["shotCamera.firstPerson"].isEnabled)
    }

    func testPocketPreviewShot() throws {
        try verifyPocketPreview("shot", extra: ["-dailyLayout.probe"])
        assertPocketPreviewColumn(app)
    }

    func testPocketPreviewComposer() throws {
        try verifyPocketPreview("formalComposer", extra: ["-dailyLayout.probe"])
        assertPocketPreviewColumn(app)
    }

    func testPocketPreviewMultiBall() throws { try verifyPocketPreview("multiball") }
    func testPocketPreviewTryout() throws { try verifyPocketPreview("tryout") }

    func testPocketPreviewCushionDiagram() throws { try verifyPocketPreview("cushion") }
    func testPocketPreviewSnake() throws { try verifyPocketPreview("snake") }
    func testPocketPreviewPlanThree() throws { try verifyPocketPreview("planthree") }
    func testPocketPreviewAngleDiagram() throws {
        try verifyPocketPreview("angleDynamic", extra: ["-angleDynamic.hasDraggedOnce", "YES"])
    }
    func testPocketPreviewSeparationDiagram() throws { try verifyPocketPreview("separation") }

    private func verifyQuestionPreview() throws {
        let third = app.buttons["shotCamera.thirdPerson"]
        ready(third)
        third.tap()
        waitForCameraToSettle()
        try exercisePocketPreview("question", duration: 3.5)
    }

    private func verifyQuizPreview(_ page: String, prefix: String) throws {
        route = page
        XCUIDevice.shared.orientation = .landscapeLeft
        app = .launchClean(extraArgs: ["-v50.inMemoryStore", "-forcePremium", "-freeLayout.ephemeral",
                                      "-3dDrag.probe", "-dailyInteraction.sharedPage=" + page])
        let start = app.buttons[prefix + ".start"]
        ready(start)
        start.tap()
        ready(app.buttons[prefix + ".settings"])
        try verifyQuestionPreview()
    }

    func testPocketPreviewAngleQuiz() throws {
        try verifyQuizPreview("anglequiz3d", prefix: "angleTraining")
        XCTAssertFalse(app.buttons["shotCamera.firstPerson"].isEnabled)
        app.buttons["angleTraining.primaryAction"].tap()
        ready(app.buttons["angleKeypad.digit.3"])
        XCTAssertFalse(app.buttons["shotCamera.pocketPreview"].isEnabled)
    }

    func testPocketPreviewAimPointQuiz() throws {
        try verifyQuizPreview("aimpoint3d", prefix: "aimPointTraining")
        try exerciseFirstPersonPreview()
    }

    func testPocketPreviewTwoBall() throws {
        route = "twoBall"
        XCUIDevice.shared.orientation = .portrait
        app = .launchClean(extraArgs: ["-v50.inMemoryStore", "-freeLayout.ephemeral", "-forcePremium",
                                      "-twoBall.probe", "-twoBall.fixedSeed", "-3dDrag.probe"])
        app.switchTab(.angle)
        app.buttons["angleHomeTab_走位"].tap()
        let entry = app.buttons["两球走位"]
        for _ in 0..<4 where !entry.isHittable { app.swipeUp() }
        ready(entry)
        entry.tap()
        let start = app.buttons["twoBall.start"]
        ready(start)
        start.tap()
        app.selectTrainingView("3D两球走位")
        try verifyQuestionPreview()
        try exerciseFirstPersonPreview()
    }

    func testDailyPocketPreviewHoldAndRestore() throws {
        try launch("daily", extra: ["-dailyClearance.fixture=selection"], cameraAudit: true)
        mode("3D")
        waitForCameraToSettle()
        let button = app.buttons["shotCamera.pocketPreview"]
        ready(button)
        let eye = app.buttons["shotCamera.temporaryTopDown"]
        let third = app.buttons["shotCamera.thirdPerson"]
        let first = app.buttons["shotCamera.firstPerson"]
        XCTAssertTrue(button.isHittable)
        XCTAssertLessThanOrEqual(eye.frame.maxY, button.frame.minY + 0.5)
        XCTAssertLessThanOrEqual(button.frame.maxY, third.frame.minY + 0.5)
        XCTAssertLessThanOrEqual(third.frame.maxY, first.frame.minY + 0.5)
        try exercisePocketPreview("normal", duration: 3.5)
        try exercisePocketPreview("early", duration: 0.15)
        for offset in openClothOffsets(in: try probe()).prefix(4) {
            table.coordinate(withNormalizedOffset: offset).tap()
            if try probe().cloth != nil { break }
        }
        waitForCameraToSettle()
        XCTAssertNotNil(try probe().cloth)
        try exercisePocketPreview("cloth", duration: 3.5)
        third.tap()
        waitForCameraToSettle()
        XCTAssertNil(try probe().cloth)
        first.tap()
        waitForCameraToSettle()
        try exercisePocketPreview("first", duration: 3.5)
        try exercisePocketPreview("first-early", duration: 0.15)
        third.tap()
        waitForCameraToSettle()
        ready(button)
        eye.tap()
        XCTAssertFalse(button.isEnabled)
        eye.tap()
        ready(button)
        mode("2D")
        XCTAssertFalse(button.exists)
    }

    private func verifyClothTap(_ page: String, extra: [String] = []) throws {
        try launch(page, extra: extra, cameraAudit: true)
        mode("3D")
        waitForCameraToSettle()
        if page == "bank" || page == "diamond" {
            XCTAssertFalse(app.buttons["shotCamera.pocketPreview"].exists)
            let control = app.buttons["solver.mode"]
            ready(control)
            if control.value as? String != "自由" { control.tap() }
            XCTAssertEqual(control.value as? String, "自由")
            waitForCameraToSettle()
            // The same visible cloth remains unavailable while a swipe aims the cue.
            let offset = CGVector(dx: page == "bank" ? 0.62 : 0.38, dy: 0.57)
            table.coordinate(withNormalizedOffset: offset).tap()
            waitForCameraToSettle()
            XCTAssertNil(try probe().cloth)
            try capture("cloth-free-aim")
            control.tap()
            XCTAssertEqual(control.value as? String, "求解")
            waitForCameraToSettle()
        }
        let original = try probe()
        XCTAssertEqual(original.clothMoving, false)
        let empty = openClothOffsets(in: original)
        try capture("cloth-before")
        for offset in empty.prefix(4) {
            table.coordinate(withNormalizedOffset: offset).tap()
            if try probe().cloth != nil { break }
        }
        waitForCameraToSettle()
        try capture("cloth-after")
        let observed = try probe()
        let before = try clothHeading(original.camera)
        let after = try clothHeading(observed.camera)
        XCTAssertEqual(after.x, before.x, accuracy: 0.0001)
        XCTAssertEqual(after.y, before.y, accuracy: 0.0001)
        let anchor = try XCTUnwrap(observed.virtualCue)
        XCTAssertEqual(anchor[0], 0.5, accuracy: 0.003)
        XCTAssertEqual(anchor[1], 0.67, accuracy: 0.003)
        try assertRetained(original, observed)
        if page == "daily" {
            let point = try XCTUnwrap(observed.cloth)
            let start = table.coordinate(withNormalizedOffset: try XCTUnwrap(openClothOffsets(in: observed).first))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 95, dy: 0)))
            waitForCameraToSettle()
            let turned = try probe()
            XCTAssertEqual(turned.cloth, point)
            XCTAssertNotEqual(try clothHeading(turned.camera), after)
            guard point.count >= 2, observed.camera.count == 12, turned.camera.count == 12 else {
                return XCTFail("Missing camera or virtual cue coordinates")
            }
            let r0 = hypot(observed.camera[9] - point[0], observed.camera[11] - point[1])
            let r1 = hypot(turned.camera[9] - point[0], turned.camera[11] - point[1])
            XCTAssertEqual(r0, r1, accuracy: 0.0001)
            XCTAssertEqual(observed.camera[10], turned.camera[10], accuracy: 0.0001)
            XCTAssertEqual(observed.camera[7], turned.camera[7], accuracy: 0.0001)
            XCTAssertEqual(try XCTUnwrap(observed.verticalFOV), try XCTUnwrap(turned.verticalFOV), accuracy: 0.0001)
            try capture("cloth-rotated")
        }
        let third = app.buttons["shotCamera.thirdPerson"]
        ready(third)
        third.tap()
        waitForCameraToSettle()
        let reset = try probe()
        XCTAssertNil(reset.cloth)
        try assertRetained(original, reset)
        try capture("cloth-reset")
    }

    func testClothBank() throws { try verifyClothTap("bank") }
    func testClothDiamond() throws { try verifyClothTap("diamond") }
    func testClothMultiBall() throws { try verifyClothTap("multiball") }
    func testClothSnake() throws { try verifyClothTap("snake") }
    func testClothDaily() throws { try verifyClothTap("daily", extra: ["-dailyClearance.fixture=selection"]) }

    private func verifyV79OrdinaryShot(_ page: String, extra: [String] = []) throws {
        try launch(page, extra: extra + ["-v63.cameraDiagnostics", "-v67.cameraBaseline"], cameraAudit: true)
        mode("3D")
        let first = app.buttons["shotCamera.firstPerson"]
        ready(first); first.tap()
        func waitForView(_ name: String) {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
                (try? self.v79CameraState(in: self.app)["playerView"] as? String) == name
            }, object: nil)], timeout: 60), .completed)
        }
        waitForView("firstPerson")
        let before = try probe()
        try capture("v79-before-shot")
        try attachV79CameraState(v79CameraState(in: app), name: page + "-v79-before-camera")
        let strike = app.buttons["dailyClearance.strike"]
        ready(strike); strike.tap()
        waitForView("thirdPerson")
        let result = try v79CameraState(in: app)
        XCTAssertEqual(result["policy"] as? String, "p01Replayable")
        try attachV79CameraState(result, name: page + "-v79-after-camera")
        try capture("v79-after-shot")
        let after = try probe()
        XCTAssertTrue(before.balls.count != after.balls.count || zip(before.balls, after.balls).contains { $0.world != $1.world },
                      "The actual page must play the ball transaction")
    }
    func testV79SharedEditedTargetAndBackgroundCancellation() throws {
        try launch("formalComposer", extra: ["-v63.cameraDiagnostics", "-v67.cameraBaseline"], cameraAudit: true)
        mode("3D")
        let first = app.buttons["shotCamera.firstPerson"], top = app.buttons["shotCamera.temporaryTopDown"]
        func moveTarget() throws {
            ready(top); top.tap()
            let before = try probe()
            let ball = try XCTUnwrap(before.balls.first { $0.key != "cueBall" && $0.draggable })
            let start = table.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: ball.screen[0], dy: ball.screen[1]))
            start.press(forDuration: 0.15, thenDragTo: start.withOffset(.init(dx: 100, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.1)
            let moved = try XCTUnwrap(try probe().balls.first { $0.key == ball.key })
            XCTAssertNotEqual(moved.world, ball.world)
        }
        ready(first); first.tap(); try moveTarget(); top.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "thirdPerson"
        }, object: nil)], timeout: 20), .completed)
        try capture("v79-edited-target-third-person")
        ready(first); first.tap(); try moveTarget()
        XCUIDevice.shared.press(.home); sleep(2); app.activate()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson"
                && top.value as? String != "已选中"
        }, object: nil)], timeout: 20), .completed)
        try capture("v79-background-cancelled-edit")
    }

    func testV79DailyOrdinaryShot() throws { try verifyV79OrdinaryShot("daily", extra: ["-dailyClearance.fixture=selection"]) }
    func testV79FormationOrdinaryShot() throws { try verifyV79OrdinaryShot("formation") }
    func testV79MultiBallOrdinaryShot() throws { try verifyV79OrdinaryShot("multiball") }
    func testV79SnakeOrdinaryShot() throws { try verifyV79OrdinaryShot("snake") }
    func testV79TryoutOrdinaryShot() throws { try verifyV79OrdinaryShot("tryout") }
    func testV79PhotoComposerOrdinaryShot() throws { try verifyV79OrdinaryShot("photo") }

    private func verifyFormalCamera(_ page: String, extra: [String] = []) throws {
        try launch(page, extra: extra + ["-v63.cameraDiagnostics", "-v67.cameraBaseline"])
        let first = app.buttons["shotCamera.firstPerson"]
        let third = app.buttons["shotCamera.thirdPerson"]
        let top = app.buttons["shotCamera.temporaryTopDown"]
        if !third.waitForExistence(timeout: 3) {
            openMenu()
            let viewMode = app.buttons[prefix + ".cameraMode"]
            ready(viewMode)
            XCTAssertEqual(viewMode.value as? String, "2D")
            viewMode.tap()
            closeMenu()
        }
        ready(first)
        ready(third)
        ready(top)
        XCTAssertFalse(app.buttons["dailyClearance.observeTable"].exists)
        third.tap()
        waitForCameraToSettle()
        let before = try probe()
        try capture("camera-before-swipe")
        let size = table.frame.size
        // Stay below the centre rule-information button and away from the HUD columns.
        let candidates = [CGPoint(x: 0.30, y: 0.44), CGPoint(x: 0.62, y: 0.44),
                          CGPoint(x: 0.30, y: 0.65), CGPoint(x: 0.62, y: 0.65)]
        func clearance(_ point: CGPoint) -> CGFloat {
            before.balls.filter { $0.screen.count >= 2 }.map {
                hypot(point.x * size.width - $0.screen[0], point.y * size.height - $0.screen[1])
            }.min() ?? .infinity
        }
        let point = try XCTUnwrap(candidates.max { clearance($0) < clearance($1) })
        XCTAssertGreaterThan(clearance(point), 45, "Start the camera swipe outside the ball pickup zone")
        let start = table.coordinate(withNormalizedOffset: .init(dx: point.x, dy: point.y))
        let direction: CGFloat = point.x < 0.5 ? 1 : -1
        let end = start.withOffset(.init(dx: direction * size.width * 0.17, dy: 0))
        start.press(forDuration: 0.1, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.1)
        waitForCameraToSettle()
        let observed = try probe()
        try capture("camera-after-swipe")
        XCTAssertGreaterThan(observed.panCount, before.panCount, "The scene must receive the real swipe")
        XCTAssertTrue(zip(before.camera, observed.camera).contains { abs($0 - $1) > 0.01 })
        try assertRetained(before, observed)
        XCTAssertEqual(third.value as? String, "已选中")
        XCTAssertTrue(first.isHittable)
        first.tap()
        waitForCameraToSettle()
        let aimed = try probe()
        try capture("camera-first-person")
        let diagnostic = app.descendants(matching: .any)["v63.cameraDiagnostics"].firstMatch
        let details = XCTAttachment(string: "first: \(first.debugDescription)\n" +
            "third: \(third.debugDescription)\n" + "scene: \(diagnostic.debugDescription)")
        details.name = page + "-camera-first-person-controls"
        details.lifetime = .keepAlways
        add(details)
        XCTAssertEqual(first.value as? String, "已选中")
        XCTAssertTrue(zip(observed.camera, aimed.camera).contains { abs($0 - $1) > 0.01 })
        top.tap()
        XCTAssertEqual(top.value as? String, "已选中")
        XCTAssertFalse(first.isEnabled)
        XCTAssertFalse(third.isEnabled)
        waitForCameraToSettle()
        try capture("camera-temporary-top-down")
        top.tap()
        XCTAssertEqual(top.value as? String, "未选中")
        XCTAssertEqual(first.value as? String, "已选中")
        waitForCameraToSettle()
        let returned = try probe()
        try assertRetained(before, returned)
        XCTAssertEqual(returned.camera.count, aimed.camera.count)
        for (actual, expected) in zip(returned.camera, aimed.camera) {
            XCTAssertEqual(actual, expected, accuracy: 0.002)
        }
    }

    func testDailyAimLensAcrossWindowOrientations() throws {
        try launch("daily", extra: ["-dailyClearance.fixture=cueAccessRoom", "-dailyClearance.fixtureSettled", "-v63.cameraDiagnostics"])
        let third = app.buttons["shotCamera.thirdPerson"]
        let first = app.buttons["shotCamera.firstPerson"]
        if !third.waitForExistence(timeout: 3) { mode("3D") }
        app.maximizeTrainingTestWindow()
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        let orientations: [UIDeviceOrientation] = isPad ? [.landscapeLeft, .portrait] : [.landscapeLeft]
        var referenceBoard: [Probe.Ball]?
        for orientation in orientations {
            XCUIDevice.shared.orientation = orientation
            let landscape = orientation.isLandscape
            let oriented = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                let size = self.table.frame.size
                return size.width > 0 && (size.width > size.height) == landscape
            }, object: table)
            XCTAssertEqual(XCTWaiter.wait(for: [oriented], timeout: 15), .completed)
            let window = (isPad ? "ipad" : "iphone") + (landscape ? "-landscape" : "-portrait")
            for (button, name, lens) in [(third, "third", 32.0705), (first, "first", 27.48525)] {
                ready(button); button.tap(); waitForCameraToSettle()
                XCTAssertEqual(button.value as? String, "已选中")
                try capture(window + "-" + name)
                let raw = try XCTUnwrap(table.value as? String)
                let frame = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
                XCTAssertEqual(try XCTUnwrap(frame["verticalFOV"] as? Double), lens, accuracy: 0.03)
                let board = try probe().balls
                if let referenceBoard {
                    XCTAssertEqual(board.map(\.key), referenceBoard.map(\.key))
                    XCTAssertEqual(board.map(\.world), referenceBoard.map(\.world))
                } else { referenceBoard = board }
                let diag = app.descendants(matching: .any)["v63.cameraDiagnostics"].firstMatch
                let attachment = XCTAttachment(string: diag.debugDescription)
                attachment.name = window + "-" + name + "-selection"
                attachment.lifetime = .keepAlways; add(attachment)
            }
        }
    }

    func testV681FormalCustomCamera() throws { try verifyFormalCamera("formation") }
    func testV681FormalDailyCamera() throws {
        try verifyFormalCamera("daily", extra: ["-dailyClearance.fixture=cueAccessRoom", "-dailyClearance.fixtureSettled"])
    }
    func testV681FormalDailyProgressCamera() throws {
        try verifyFormalCamera("daily", extra: ["-dailyClearance.fixture=progress"])
    }
    func testV681FormalDailyLegalRailCamera() throws {
        try verifyFormalCamera("daily", extra: ["-dailyClearance.fixture=progressLegalRail"])
    }
    func testV681FormalSnakeCamera() throws { try verifyFormalCamera("snake") }
    func testV681FormalMultiBallCamera() throws { try verifyFormalCamera("multiball") }

    private func permissions(_ p: Probe) -> Set<String> { Set(p.balls.filter(\.draggable).map(\.key)) }
    private func assertRetained(_ before: Probe, _ after: Probe) throws {
        for ball in before.balls {
            let b = try XCTUnwrap(after.balls.first { $0.key == ball.key })
            for i in 0..<3 { XCTAssertEqual(ball.world[i], b.world[i], accuracy: 0.0001, "Camera switch changed " + ball.key) }
        }
    }
    private func waitForCameraToSettle() {
        var previous: [Double] = []
        var stableSince = Date()
        let condition = NSPredicate { [weak self] _, _ in
            guard let p = try? self?.probe() else { return false }
            let current = p.camera + p.balls.flatMap { Array($0.screen.prefix(2)) }
            if previous.count != current.count || zip(previous, current).contains(where: { abs($0 - $1) > 0.0001 }) {
                previous = current; stableSince = Date(); return false
            }
            return Date().timeIntervalSince(stableSince) >= 0.4
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: condition, object: nil)], timeout: 15), .completed,
                       "Read drag coordinates only after the actual camera and ball projections settle")
    }
    private func drag(_ key: String, label: String, offset: Double = 0, distance: Double = 120, moves: Bool = true, vertical: Bool = false) throws {
        if label.hasPrefix("3D-") { waitForCameraToSettle() }
        let before = try probe()
        let ball = try XCTUnwrap(before.balls.first { $0.key == key })
        let x = ball.screen[0], y = ball.screen[1]
        XCTAssertTrue(CGRect(origin: .zero, size: table.frame.size).contains(CGPoint(x: x, y: y)))
        let dx = vertical ? 0 : (x > table.frame.width / 2 ? -distance : distance)
        let dy = vertical ? (y > table.frame.height / 2 ? -distance : distance) : 0
        let start = table.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y + offset))
        try capture(label + "-before")
        start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: dx, dy: dy)), withVelocity: .slow, thenHoldForDuration: 0.3)
        let after = try probe()
        try capture(label + "-after")
        let moved = try XCTUnwrap(after.balls.first { $0.key == key })
        let travel = hypot(moved.world[0] - ball.world[0], moved.world[2] - ball.world[2])
        if moves { XCTAssertGreaterThan(travel, 0.002, label + ": legal ball did not move") }
        else { XCTAssertLessThan(travel, 0.0001, label + ": finger-clearance gate or permission violated") }
        XCTAssertEqual(ball.world[1], moved.world[1], accuracy: 0.0001)
        if moves && vertical && label.hasPrefix("temporary-") {
            let displayedTravel = hypot(moved.screen[0] - ball.screen[0], moved.screen[1] - ball.screen[1])
            XCTAssertEqual(displayedTravel, distance - 52, accuracy: 2,
                           "Temporary 2D must reserve exactly 52pt, even when drag events are coalesced")
        }
        for other in before.balls where other.key != key {
            let b = try XCTUnwrap(after.balls.first { $0.key == other.key })
            for i in 0..<3 { XCTAssertEqual(other.world[i], b.world[i], accuracy: 0.0001, label + ": moved another ball " + other.key) }
        }
    }
    private func check(_ page: String, extra: [String] = [], cueOnly: Bool = false, restricted: Bool = false, nearHit: Bool = false, kitchen: Bool = false, prepare: (() -> Void)? = nil) throws {
        try launch(page, extra: extra)
        prepare?()
        mode("2D")
        let baseline = try probe(), allowed = permissions(baseline)
        if restricted { XCTAssertTrue(allowed.isEmpty) }
        else if cueOnly { XCTAssertEqual(allowed, ["cueBall"]) }
        else { XCTAssertTrue(allowed.contains("cueBall")); XCTAssertGreaterThan(allowed.count, 1) }
        let keys = restricted ? ["cueBall"] : ["cueBall"] + (cueOnly ? [] : Array(allowed.filter { $0 != "cueBall" }.sorted().prefix(1)))
        for dimension in ["2D", "3D", "temporary"] {
            let prior = try probe()
            if dimension == "3D" { mode("3D") }
            if dimension == "temporary" { ready(app.buttons["shotCamera.temporaryTopDown"]); app.buttons["shotCamera.temporaryTopDown"].tap() }
            let current = try probe()
            try assertRetained(prior, current)
            let expected = dimension == "3D" && page != "daily" ? allowed.intersection(["cueBall"]) : allowed
            XCTAssertEqual(permissions(current), expected, dimension + " drag permissions")
            if dimension == "temporary" { XCTAssertEqual(current.diagramSurface, "temporaryTopDown") }
            for key in keys {
                if dimension != "3D" && !restricted { try drag(key, label: dimension + "-short-" + key, distance: 30, moves: false) }
                // This drill starts with collinear targets. Move its first target
                // sideways on the table before the perspective pass, so its centre
                // is not covered by the nearer ball (which correctly wins the hit).
                let separateTryoutTarget = page == "tryout" && key != "cueBall" && dimension == "2D"
                try drag(key, label: dimension + "-" + key, moves: expected.contains(key),
                         vertical: (kitchen && dimension != "3D") || separateTryoutTarget)
                if kitchen {
                    let cue = try XCTUnwrap(probe().balls.first { $0.key == "cueBall" })
                    XCTAssertGreaterThanOrEqual(cue.world[0], 2.54 / 4 - 0.0001, "Cue escaped the legal kitchen")
                }
            }
            if nearHit && dimension != "3D" { try drag("cueBall", label: dimension + "-near-hit", offset: 30) }
        }
        let held = try probe()
        app.buttons["shotCamera.temporaryTopDown"].tap()
        try assertRetained(held, probe())
        mode("2D")
        try assertRetained(held, probe())
        try capture("returned-2D")
    }
    private func checkPerspectivePlacement(_ page: String) throws {
        try launch(page)
        app.maximizeTrainingTestWindow()
        mode("2D")
        let slot = app.buttons["paletteBall__7"]
        ready(slot)
        let topDownFrame = slot.frame
        try capture("palette-2D")
        mode("3D")
        waitForCameraToSettle()
        let perspectiveFrame = slot.frame
        let more = app.buttons[prefix + (prefix == "freeplay" ? ".moreMenu" : ".more")]
        XCTAssertGreaterThan(table.frame.width, table.frame.height)
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCTAssertEqual(perspectiveFrame.midY, more.frame.midY, accuracy: 1)
            XCTAssertLessThan(perspectiveFrame.midY, topDownFrame.midY)
        } else {
            XCTAssertEqual(perspectiveFrame.midY, topDownFrame.midY, accuracy: 1)
        }
        XCTAssertEqual(perspectiveFrame.size, topDownFrame.size)
        try capture("palette-3D")
        let target = try XCTUnwrap(probe().balls.first { $0.key != "cueBall" })
        let before = try probe()
        try drag(target.key, label: "3D-target-swipe", distance: 84, moves: false)
        XCTAssertNotEqual(try probe().camera, before.camera, "A swipe from the target must reach the camera")
        try drag("cueBall", label: "3D-direct-cue", distance: 85)

        waitForCameraToSettle()
        ready(slot)
        XCTAssertEqual(slot.frame, perspectiveFrame)
        let slotCenter = slot.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
        // Release near an existing ball to guarantee a visible part of the table.
        let cue = try XCTUnwrap(probe().balls.first { $0.key == "cueBall" })
        let origin = table.coordinate(withNormalizedOffset: .zero)
        let drop = origin.withOffset(.init(dx: cue.screen[0] + 38, dy: cue.screen[1]))
        slotCenter.press(forDuration: 0.1, thenDragTo: drop)
        XCTAssertTrue(try probe().balls.contains { $0.key == "_7" })
        let top = app.buttons["shotCamera.temporaryTopDown"]
        ready(top); top.tap()
        XCTAssertEqual(slot.frame, topDownFrame)
        let added = try XCTUnwrap(probe().balls.first { $0.key == "_7" })
        XCTAssertTrue(added.draggable)
        try drag("_7", label: "temporary-target", distance: 90)
        let moved = try XCTUnwrap(probe().balls.first { $0.key == "_7" })
        origin.withOffset(.init(dx: moved.screen[0], dy: moved.screen[1]))
            .press(forDuration: 0.1, thenDragTo: slot.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)))
        XCTAssertFalse(try probe().balls.contains { $0.key == "_7" })
        try capture("temporary-returned-to-palette")
        top.tap()
        XCTAssertEqual(slot.frame, perspectiveFrame)
        XCTAssertEqual(permissions(try probe()), ["cueBall"])
    }

    func testComposerPerspectivePlacementAndReturn() throws { try checkPerspectivePlacement("formalComposer") }
    func testSolverPerspectivePlacementAndReturn() throws { try checkPerspectivePlacement("silu") }

    func testAngleDiagram() throws { try check("angleDynamic") }
    func testSeparationDiagram() throws { try check("separation") }
    func testCushionDiagram() throws { try check("cushion") }
    func testBank() throws { try check("bank") }
    func testDiamond() throws { try check("diamond") }
    func testSilu() throws { try check("silu") }
    func testPlanThree() throws { try check("planthree") }

    func testFreePlay() throws { try check("freeplay", cueOnly: true) }
    func testComposer() throws { try check("composer") }
    func testSimulation() throws { try check("shot") }
    func testTryoutFree() throws { try check("tryout") }
    func testSnakeOpening() throws { try check("snake", cueOnly: true) }
    func testDailyBallInHand() throws { try check("daily", extra: ["-dailyClearance.fixture=ballInHand"], cueOnly: true) }
    func testDailyBehindHeadString() throws { try check("daily", extra: ["-dailyClearance.fixture=behindHeadString"], cueOnly: true, kitchen: true) }
    func testDailyBehindHeadStringRepeated() throws {
        // A tablet-only zero-movement observation needs repeated complete flows,
        // with the original gesture and clearance assertions retained.
        for iteration in 1...3 {
            evidenceRun = "-repeat\(iteration)"
            try check("daily", extra: ["-dailyClearance.fixture=behindHeadString"], cueOnly: true, kitchen: true)
            app.terminate()
        }
    }
    func testDailyLocked() throws { try check("daily", extra: ["-dailyClearance.fixture=selection"], restricted: true) }
    func testTemporaryNearHitMatchesOrdinary() throws { try check("freeplay", cueOnly: true, nearHit: true) }
    func testFormationPractice() throws { try check("formation") }
    func testFormationArrange() throws {
        // The current editor is a dedicated 2D surface; 3D/temporary views are
        // exercised by testFormationPractice after saving the same template.
        try launch("formationEditor")
        // Editors start with object-ball instances; practice adds the cue ball.
        let target = try XCTUnwrap(try probe().balls.first { $0.key != "cueBall" })
        try drag(target.key, label: "editor-target")
        let arranged = try probe()
        try capture("editor-arranged")
        openMenu()
        XCTAssertFalse(app.buttons["freeplay.cameraMode"].exists)
        closeMenu()
        ready(app.buttons["formation.edit.save"]); app.buttons["formation.edit.save"].tap()
        let save = app.alerts["保存模板"].buttons.matching(identifier: "formation.save.confirm").firstMatch
        ready(save); save.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        ready(app.buttons["formation.start"]); app.buttons["formation.start"].tap()
        XCTAssertTrue(table.waitForExistence(timeout: 30))
        try assertRetained(arranged, probe())
        try capture("editor-saved-practice")
    }
    private func checkBreak(_ page: String) throws {
        try check(page, cueOnly: true, kitchen: true, prepare: {
            let entry = self.app.buttons["break.entry"]
            if !entry.exists { self.openMenu() }
            self.ready(entry); entry.tap()
            if page == "freeplay" {
                self.ready(self.app.buttons["break.game.9"]); self.app.buttons["break.game.9"].tap()
            } else {
                self.ready(self.app.buttons["break.rerack"])
            }
            self.ready(self.app.buttons[self.prefix == "freeplay" ? "break.strike" : self.prefix + ".strike"])
        })
    }
    func testFreePlayBreak() throws { try checkBreak("freeplay") }
    func testComposerBreak() throws { try checkBreak("composer") }
    func testSiluBreak() throws { try checkBreak("silu") }
    func testPlanThreeBreak() throws { try checkBreak("planthree") }
    func testDailyBreak() throws { try check("daily", extra: ["-dailyClearance.fixture=manual"], cueOnly: true, kitchen: true) }
}


// MARK: - v83 W14. Operate visible controls, then read the rendered scene independently.
extension XCTestCase {
    func verifyW14Observation(_ app: XCUIApplication, _ route: String, embedded: Bool = false,
                              locked: Bool = false, aimsOnTap: Bool = false, reset: Bool = true) throws {
        continueAfterFailure = false
        let viewport = embedded ? "drillScene.renderViewport" :
            (route.hasPrefix("E01") ? "angleTraining.scene" :
             route.hasPrefix("E02") ? "aimPointTraining.scene" : "table.scene")
        let scene = app.descendants(matching: .any).matching(identifier: viewport).firstMatch
        let third = app.buttons["shotCamera.thirdPerson"].firstMatch
        struct Reading: Decodable {
            struct Ball: Decodable { let key: String; let screen: [Double]; let world: [Double] }
            struct Pocket: Decodable { let screen: [Double] }
            let balls: [Ball]
            let pockets: [Pocket]?
            let addressAxis: [[Double]]?
            let camera: [Double]
            let cloth, virtualCue, clothTap: [Double]?
            let clothMoving: Bool?
            let cameraMode: String
        }
        func read() throws -> Reading {
            let data = try XCTUnwrap(scene.value as? String)
            return try JSONDecoder().decode(Reading.self, from: Data(data.utf8))
        }
        func save(_ step: String) {
            print("W14 " + route + " " + step)
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = route + "-" + step; shot.lifetime = .keepAlways; add(shot)
            let probe = XCTAttachment(string: scene.value as? String ?? "no scene")
            probe.name = route + "-" + step + "-world"; probe.lifetime = .keepAlways; add(probe)
        }
        func stable() throws -> Reading {
            var previous: [Double] = []
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
                guard let value = scene.value as? String,
                      let p = try? JSONDecoder().decode(Reading.self, from: Data(value.utf8)) else { return false }
                defer { previous = p.camera }
                return p.cameraMode == "3D" && p.clothMoving != true && p.camera == previous
            }, object: nil)
            let result = XCTWaiter.wait(for: [ready], timeout: 12)
            if result != .completed { save("unstable") }
            XCTAssertEqual(result, .completed, route)
            return try read()
        }
        if !embedded {
            XCTAssertTrue(third.waitForExistence(timeout: 10), route)
            if third.isEnabled { third.tap() }
        }
        XCTAssertTrue(scene.waitForExistence(timeout: 10), route)
        let before = try stable()
        XCTAssertNil(before.cloth)
        save("before")
        let size = scene.frame.size
        let points: [CGFloat] = route.hasPrefix("F02") ? [0.78,0.69,0.61,0.39,0.31,0.54] :
            [0.39,0.61,0.31,0.69,0.46,0.54]
        let heights: [CGFloat] = embedded ? (route == "F01" ? [0.42,0.51,0.36] : [0.76,0.72,0.51,0.48]) :
            (route == "B02" ? [0.82,0.76,0.68,0.59] : [0.59,0.68,0.51,0.76,0.44])
        var taps = 0
        outer: for y in heights {
            for x in points {
                let p = CGPoint(x: x * size.width, y: y * size.height)
                func clear(_ vector: [Double], _ radius: Double) -> Bool {
                    hypot(p.x - vector[0], p.y - vector[1]) > radius
                }
                guard before.balls.allSatisfy({clear($0.screen, embedded ? 22 : 45)}),
                      (before.pockets ?? []).allSatisfy({clear($0.screen, embedded ? 36 : 55)}) else { continue }
                scene.coordinate(withNormalizedOffset: CGVector(dx:x,dy:y)).tap()
                taps += 1
                if try read().cloth != nil || taps >= (locked ? 1 : 7) { break outer }
            }
        }
        XCTAssertGreaterThan(taps, 0)
        let after = try stable()
        save(locked ? "locked" : "observed")
        for ball in before.balls {
            let b = try XCTUnwrap(after.balls.first { $0.key == ball.key })
            for axis in 0...2 { XCTAssertEqual(b.world[axis], ball.world[axis], accuracy: 0.0001) }
        }
        if locked {
            XCTAssertNil(after.cloth)
            if aimsOnTap {
                // Draft aim follows this touch. The camera is allowed to follow the new cue axis.
                let start = try XCTUnwrap(before.addressAxis)
                let end = try XCTUnwrap(after.addressAxis)
                XCTAssertNotEqual(start, end)
                XCTAssertNotEqual(try clothHeading(before.camera), try clothHeading(after.camera))
            } else {
                XCTAssertEqual(before.camera, after.camera)
            }
            return
        }
        let target = try XCTUnwrap(after.cloth)
        let tap = try XCTUnwrap(after.clothTap)
        XCTAssertEqual(tap.count, 4)
        XCTAssertEqual(tap[2], target[0], accuracy: 0.00001)
        XCTAssertEqual(tap[3], target[1], accuracy: 0.00001)
        let projection = try XCTUnwrap(after.virtualCue)
        XCTAssertEqual(projection[0], 0.50, accuracy: 0.003)
        XCTAssertEqual(projection[1], 0.67, accuracy: 0.003)
        let from = try clothHeading(before.camera), to = try clothHeading(after.camera)
        XCTAssertEqual(from.x, to.x, accuracy: 0.0001)
        XCTAssertEqual(from.y, to.y, accuracy: 0.0001)
        if embedded || !reset { return }
        XCTAssertTrue(third.isEnabled)
        third.tap()
        let restored = try stable()
        XCTAssertNil(restored.cloth)
        save("reset")
    }
}


extension LegalBallMovementUITests {
    func testW14A02() throws {
        try launch("daily", extra: ["-dailyClearance.fixture=selection"], cameraAudit: true, viaTab: true)
        mode("3D")
        try verifyW14Observation(app, "A02")
    }
    func testW14A03() throws {
        try launch("multiball", cameraAudit: true)
        mode("3D")
        try verifyW14Observation(app, "A03")
    }
    func testW14A04() throws {
        try launch("snake", cameraAudit: true, viaTab: true)
        mode("3D")
        try verifyW14Observation(app, "A04")
    }
    func testW14A05() throws {
        try launch("formation", cameraAudit: true, viaTab: true)
        mode("3D")
        try verifyW14Observation(app, "A05")
    }
    func testW14A06() throws {
        try launch("tryout", cameraAudit: true, viaTab: true)
        mode("3D")
        try verifyW14Observation(app, "A06")
    }
    func testW14A07() throws {
        try launch("photo", cameraAudit: true)
        mode("3D")
        try verifyW14Observation(app, "A07")
    }
}

// MARK: - B6 fixed target, adjacent hit boundaries and restart vs a new order
extension SnakePracticeUITests {
    func testSnakePaletteEdgesAndOrderHans() throws { try exerciseSnakeEdges("zh-Hans") }
    func testSnakePaletteEdgesAndOrderHant() throws { try exerciseSnakeEdges("zh-Hant") }
    func testSnakePaletteEdgesAndOrderEnglish() throws { try exerciseSnakeEdges("en") }

    private func snakePositions() throws -> [String: [Double]] {
        var result = [String: [Double]]()
        for row in try balls() {
            let key = try XCTUnwrap(row["key"] as? String)
            let point = try XCTUnwrap(row["world"] as? [Double])
            XCTAssertEqual(point.count, 3)
            XCTAssertNil(result.updateValue(point, forKey: key))
        }
        XCTAssertEqual(Set(result.keys), Set(["cueBall", "_1", "_2", "_3"]))
        return result
    }

    private func tapSnakeEdges(_ copy: SnakeCopy, board: [String: [Double]]) throws {
        let before = try XCTUnwrap(state.value as? String)
        XCTAssertTrue(before.contains(copy.nextOne) && before.contains(copy.canPlace), before)
        XCTAssertFalse(before.contains(" | pulse="))
        let window = app.windows.firstMatch
        let keys = ["_1", "_2", "_3"]
        let buttons = keys.map { app.buttons["paletteBall_" + $0] }
        for (index, button) in buttons.enumerated() {
            XCTAssertTrue(button.isHittable && button.isEnabled)
            let n = index + 1
            let value = index == 0 ? copy.text("本轮可击打", "這一輪可擊打", "Available to play")
                                   : copy.text("在桌上", "在球檯上", "On the table")
            XCTAssertEqual(button.value as? String, value)
            XCTAssertEqual(button.label, copy.text("\(n)号球", "\(n) 號球", "\(n) ball"))
        }
        // Derive adjacency from the real hit frames, not the on-table numerical order.
        let slots = buttons.enumerated().sorted { $0.element.frame.midX < $1.element.frame.midX }
        var serial = 0
        for (i, slot) in slots.enumerated() {
            let f = slot.element.frame
            XCTAssertTrue(window.frame.contains(f))
            XCTAssertGreaterThan(f.width, 4)
            XCTAssertGreaterThanOrEqual(f.height, 44)
            if i > 0 {
                let prev = slots[i - 1].element.frame
                XCTAssertEqual(prev.midY, f.midY, accuracy: 1)
                XCTAssertLessThanOrEqual(prev.maxX, f.minX + 0.5)
            }
            var taps = [CGPoint(x: f.minX + 2, y: f.midY), CGPoint(x: f.maxX - 2, y: f.midY)]
            if i == 1 { taps += [CGPoint(x: f.midX, y: f.minY + 2), CGPoint(x: f.midX, y: f.maxY - 2)] }
            for p in taps {
                serial += 1
                let expected = before + " | pulse=\(serial):\(keys[slot.offset])"
                print("SNAKE_EDGE", copy.code, serial, slot.element.identifier, f, p)
                window.coordinate(withNormalizedOffset: .zero)
                    .withOffset(.init(dx: p.x - window.frame.minX, dy: p.y - window.frame.minY)).tap()
                let received = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", expected), object: state)
                XCTAssertEqual(XCTWaiter.wait(for: [received], timeout: 4), .completed, "\(expected) vs \(state.value ?? "nil")")
            }
        }
        XCTAssertEqual(try snakePositions(), board)
        XCTAssertFalse(app.buttons["dailyClearance.undo"].isEnabled)
        XCTAssertFalse(app.buttons["dailyClearance.playback"].isEnabled)
        try snakeEvidence("edges", copy)
    }

    private func exerciseSnakeEdges(_ code: String) throws {
        #if targetEnvironment(simulator)
        let copy = SnakeCopy(code: code)
        app = .launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString, "-freeLayout.ephemeral",
            "-forcePremium", "-v54.forceLight", "-3dDrag.probe", "-snakePractice.paletteProbe",
            "-deeplink.snakePractice", "-snakePractice.count", "3", "-snakePractice.mode", "按号清台",
            "-snakePractice.view3D", "NO", "-app.language.v1", code
        ])
        ready(app.buttons["snake.start"])
        let mode = app.segmentedControls["snake.mode"]
        XCTAssertTrue(mode.buttons[copy.text("按号", "按球號", "By number")].isSelected)
        start()
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let frame = self.app.windows.firstMatch.frame
            return frame.width > frame.height
        }, object: nil)], timeout: 10), .completed)
        ready(app.buttons["snake.restart"])
        checkPalette(3)
        let initial = try snakePositions()
        try tapSnakeEdges(copy, board: initial)
        let restart = app.buttons["snake.restart"]
        let cancel = app.buttons["snake.restart.cancel"]
        let confirm = app.buttons["snake.restart.confirm"]
        restart.tap()
        ready(cancel)
        XCTAssertEqual(cancel.label, copy.text("继续练习", "繼續練習", "Keep playing"))
        XCTAssertEqual(confirm.label, copy.text("重新开始", "重新開始", "Restart"))
        try snakeEvidence("restartChoice", copy)
        cancel.tap()
        ready(restart)
        XCTAssertEqual(try snakePositions(), initial)
        restart.tap()
        ready(confirm)
        confirm.tap()
        ready(app.buttons["dailyClearance.strike"])
        XCTAssertEqual(try snakePositions(), initial)
        // Numbered mode can legally shuffle to the same arrangement. Choose a deterministic
        // order different from this actual rack, then check all original slots and the cue.
        let ids = ["_1", "_2", "_3"]
        let sorted = try ids.map { id in (id, try XCTUnwrap(initial[id]?.first)) }
            .sorted { $0.1 < $1.1 }.map { $0.0 }
        let reverse = sorted == ids
        menu()
        app.buttons["snake.settings"].tap()
        let label = reverse ? copy.text("从右到左", "從右到左", "Right to left")
                            : copy.text("从左到右", "從左到右", "Left to right")
        ready(mode.buttons[label])
        mode.buttons[label].tap()
        XCTAssertTrue(mode.buttons[label].isSelected)
        start()
        let changed = try snakePositions()
        let order = reverse ? Array(ids.reversed()) : ids
        for (slot, key) in order.enumerated() {
            XCTAssertEqual(try XCTUnwrap(changed[key]), try XCTUnwrap(initial[sorted[slot]]))
        }
        let cueX = try XCTUnwrap(changed["cueBall"]?.first)
        XCTAssertEqual(cueX, try XCTUnwrap(changed["_1"]?.first), accuracy: 0.0001)
        let status = try XCTUnwrap(state.value as? String)
        XCTAssertTrue(status.contains(copy.nextOne) && status.contains(copy.canPlace), status)
        try snakeEvidence("ordered", copy)
        #else
        throw XCTSkip("The pulse probe only exists in dedicated debug simulator builds.")
        #endif
    }
}
