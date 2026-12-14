import XCTest

final class V78ContinuousUITests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    func testTenMinutesWithRestore() throws { try run(restoring: true) }
    func testTenMinutesWithoutRestore() throws { try run(restoring: false) }
    private func run(restoring: Bool) throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["V76_COUNT":"32850", "V76_PROFILE": restoring ? "v78-r2-live-restore" : "v78-r2-live-control",
            "V76_AUDIT":"0", "V76_PROBE":"0", "V78_LIVE":"1", "V78_LIVE_RESTORE": restoring ? "1" : "0"]
        app.launchArguments = ["-hasCompletedOnboarding","YES","-firstRun.profileFlow.v1","completed",
            "-v53.authenticatedProfileFixture","-forcePremium","-v54.forceLight"]
        app.launch()
        let phase = app.staticTexts["v78.live.phase"]
        XCTAssertTrue(phase.waitForExistence(timeout: 60))
        func waitLabel(_ element: XCUIElement, _ label: String, timeout: TimeInterval) -> Bool {
            let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", label), object: element)
            return XCTWaiter.wait(for: [expectation], timeout: timeout) == .completed
        }
        XCTAssertTrue(waitLabel(phase, "running", timeout: 180), phase.label)
        let start = ProcessInfo.processInfo.systemUptime
        let names = ["训练","动作库","练习","记录","我的"]
        let selected = app.staticTexts["v78.live.tab"]
        var count = 0
        repeat {
            let index = (count + 1) % names.count
            let tab = app.tabBars.firstMatch.exists ? app.tabBars.buttons[names[index]]
                : app.buttons.matching(NSPredicate(format:"label == %@",names[index])).firstMatch
            tab.tap()
            XCTAssertTrue(waitLabel(selected, String(index), timeout: 10))
            count += 1
            XCTAssertNotEqual(phase.label, "failed")
            if count % 20 == 0 {
                let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                attachment.name = "live-switch-\(count)"; attachment.lifetime = .keepAlways; add(attachment)
            }
            Thread.sleep(forTimeInterval: 2.5)
        } while phase.label == "running" && ProcessInfo.processInfo.systemUptime - start < 720
        XCTAssertGreaterThanOrEqual(count, 100)
        XCTAssertGreaterThanOrEqual(ProcessInfo.processInfo.systemUptime - start, 595)
        XCTAssertTrue(waitLabel(phase, "passed", timeout: 180), phase.label)
        let report = XCTAttachment(string: "effectiveSwitches=\(count), seconds=\(ProcessInfo.processInfo.systemUptime-start)")
        report.name = "continuous-ui-operations"; report.lifetime = .keepAlways; add(report)
        app.terminate()
    }
}
