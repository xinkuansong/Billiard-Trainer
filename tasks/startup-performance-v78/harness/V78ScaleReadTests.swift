import XCTest

final class V78ScaleReadTests: XCTestCase {
    override func setUp() { continueAfterFailure = false }
    func testD0Empty() throws { try run(count:0,profile:"v78-w4-D0") }
    func testD2Year() throws { try run(count:3650,profile:"v78-w4-D2-snake-combined") }
    func testD2FullRestoreFailureReplayAndReopen() throws { try run(count:3650,profile:"v78-w4-D2-snake-combined",restore:true) }
    func testD3HighFrequency() throws { try run(count:10950,profile:"v78-w4-D3-snake-combined") }
    func testL3FullRestoreFailureReplayAndReopen() throws { try run(count:32850,profile:"v78-w4-L3-snake-combined",span:1095,restore:true) }
    func testL3ThreeYears() throws { try run(count:32850,profile:"v78-v782-read-L3-snake-combined",span:1095) }
    func testD4LargePayloads() throws { try run(count:3650,profile:"v78-w4-D4-snake-combined-large") }
    func testD5SingleKind() throws { try run(count:3650,profile:"v78-w4-D5",domain:"drill") }
    func testD6SameDayDense() throws { try run(count:3650,profile:"v78-w4-D6-snake-combined",span:1) }
    private func run(count: Int, profile: String, span: Int = 365, domain: String = "", restore: Bool = false) throws {
        let app = XCUIApplication()
        app.launchEnvironment = ["V76_COUNT":String(count),"V76_PROFILE":profile,"V76_AUDIT":"0","V76_PROBE":"0","V78_SPAN_DAYS":String(span),"V76_DOMAIN":domain,"V78_RESTORE_AUDIT":restore ? "1" : "0"]
        app.launchArguments = ["-hasCompletedOnboarding","YES","-firstRun.profileFlow.v1","completed","-v53.authenticatedProfileFixture","-forcePremium","-v54.forceLight"]
        for pass in 0..<3 {
            // Separate fixture construction from read preparation so the generator's
            // main context and physics templates do not inflate reader memory.
            app.launchEnvironment["V78_PREPARE_ONLY"] = pass == 0 ? "1" : "0"
            app.launchEnvironment["V76_PREPARE"] = pass == 0 ? "1" : "0"
            app.launch()
            let prepared = XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in
                app.staticTexts["v76.ready"].exists || app.staticTexts["v76.failed"].exists
            },object:nil)
            XCTAssertEqual(XCTWaiter.wait(for:[prepared],timeout:3600),.completed)
            XCTAssertTrue(app.staticTexts["v76.ready"].exists,app.staticTexts["v76.failed"].exists ? app.staticTexts["v76.failed"].label : "Missing audit readiness")
            if pass == 0 { app.terminate(); continue }
            let tab: (String) -> XCUIElement = { name in
                app.tabBars.firstMatch.exists ? app.tabBars.buttons[name] : app.buttons.matching(NSPredicate(format:"label == %@",name)).firstMatch
            }
            XCTAssertTrue(tab("训练").waitForExistence(timeout:30))
            for name in ["动作库","练习","记录","我的"] { tab(name).tap() }
            XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"profile.monthly.ready").firstMatch.waitForExistence(timeout:120))
            let evidence = XCTAttachment(screenshot:XCUIScreen.main.screenshot()); evidence.name = "\(profile)-pass\(pass)"; evidence.lifetime = .keepAlways; add(evidence)
            app.terminate()
        }
    }
}
