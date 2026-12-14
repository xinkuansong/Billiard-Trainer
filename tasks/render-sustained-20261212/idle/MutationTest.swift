import XCTest
final class IdleTests: XCTestCase {
    func testSeparateNodeWrites() {
        let app = XCUIApplication()
        app.launch()
        let phase = app.staticTexts["phase"]
        XCTAssertEqual(XCTWaiter.wait(for: [expectation(for: NSPredicate(format:"label == %@", "Complete"), evaluatedWith:phase)], timeout:55), .completed)
    }
}
