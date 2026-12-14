import XCTest
final class IdleTests: XCTestCase {
    func testSeparateTouchAndSceneChanges() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let phase = app.staticTexts["phase"]
        for i in [1,2,3,4,5,6,8] {
            XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: NSPredicate(format:"label == %@", "Phase \(i)"), evaluatedWith:phase)], timeout:20), .completed)
            if i == 8 { break }
            let from = app.coordinate(withNormalizedOffset:.init(dx:0.35,dy:0.45))
            let to = app.coordinate(withNormalizedOffset:.init(dx:0.65,dy:0.45))
            from.press(forDuration:0.15, thenDragTo:to, withVelocity:XCUIGestureVelocity(rawValue:260), thenHoldForDuration:0.08)
        }
    }
}
