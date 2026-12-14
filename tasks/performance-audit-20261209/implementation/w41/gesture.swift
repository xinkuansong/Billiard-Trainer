
extension V52DailyClearanceUITests {
    func testWave41Onset() throws {
        XCUIDevice.shared.orientation = .landscapeRight
        let app = XCUIApplication(bundleIdentifier: "com.youbilliards.lampmotion1212")
        print("W41 awaiting isolated app")
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 65))
        // The instrumented launch switches cameras and then arms an idle view.
        let first = app.buttons["shotCamera.firstPerson"]
        let fps = app.descendants(matching: .any)["dailyClearance.renderFPS"].firstMatch
        let stage = app.descendants(matching: .any)["freeplay.stage"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 25))
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: NSPredicate(format:"value == %@", "已选中"),
                       evaluatedWith:first)], timeout: 20), .completed)
        XCTAssertTrue(stage.waitForExistence(timeout: 12))
        XCTAssertTrue(stage.frame.width > stage.frame.height)
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: NSPredicate(format:"value == %@", "FPS · 静止"),
                       evaluatedWith:fps)], timeout: 15), .completed)
        sleep(3)
        XCTAssertEqual(first.value as? String, "已选中")
        XCTAssertEqual(fps.value as? String, "FPS · 静止")
        let start = stage.coordinate(withNormalizedOffset: .init(dx:0.34,dy:0.34))
        let end = stage.coordinate(withNormalizedOffset: .init(dx:0.46,dy:0.34))
        start.press(forDuration:0.15, thenDragTo:end, withVelocity:XCUIGestureVelocity(rawValue:85),
                    thenHoldForDuration:0.08)
        sleep(2)
        XCTAssertEqual(first.value as? String, "已选中")
        XCTAssertEqual(fps.value as? String, "FPS · 静止")
    }
}
