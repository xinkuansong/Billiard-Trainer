import XCTest

final class V78ReadBenchmarkTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    func testD1TenProcesses() throws { try run(count: 1280, profile: "v78-w3-r3") }
    func testD2TenProcesses() throws { try run(count: 3650, profile: "v78-w4-D2-snake-combined") }
    func testD3TenProcesses() throws { try run(count: 10950, profile: "v78-w4-D3-snake-combined") }
    func testL3TenProcesses() throws { try run(count: 32850, profile: "v78-w4-L3-snake-combined") }
    private func run(count: Int, profile: String) throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["V76_COUNT": String(count), "V76_PROFILE": profile,
            "V76_AUDIT": "0", "V76_PROBE": "0", "V78_READ_BENCHMARK": "1"]
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v53.authenticatedProfileFixture", "-forcePremium", "-v54.forceLight"]
        for _ in 0..<10 {
            app.launch()
            let done = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                app.staticTexts["v76.ready"].exists || app.staticTexts["v76.failed"].exists
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [done], timeout: 120), .completed)
            XCTAssertTrue(app.staticTexts["v76.ready"].exists,
                app.staticTexts["v76.failed"].exists ? app.staticTexts["v76.failed"].label : "No read report")
            app.terminate()
        }
    }
}

final class V78ReadProfileTests: XCTestCase {
    func testL3YearSamplingWindow() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchEnvironment = ["V76_COUNT": "32850", "V76_PROFILE": "v78-w4-L3-snake-combined",
            "V76_AUDIT": "0", "V76_PROBE": "0", "V78_READ_BENCHMARK": "1", "V78_PROFILE_YEAR": "1"]
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v53.authenticatedProfileFixture", "-forcePremium", "-v54.forceLight"]
        app.launch()
        XCTAssertTrue(app.staticTexts["v76.ready"].waitForExistence(timeout: 120))
        app.terminate()
    }
}
