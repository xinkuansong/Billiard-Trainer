import XCTest
import StoreKitTest

@MainActor final class RealTests: XCTestCase {
    let app = XCUIApplication()
    let lang = "LANGUAGE_CODE"
    var isEnglish: Bool { lang == "en" }
    var isTraditional: Bool { lang == "zh-Hant" }
    func start(_ route:String, _ premium: Bool = false, large:Bool=false) {
        continueAfterFailure = false
        app.launchArguments = ["-AppleLanguages","(\(lang))","-AppleLocale",isEnglish ? "en_US" : (isTraditional ? "zh_TW" : "zh_CN"),
          "-hasCompletedOnboarding","YES","-firstRun.profileFlow.v1","completed",
          "-resetDebugPremium","-v50.inMemoryStore","-v54.forceLight",route]
        if premium {app.launchArguments.append("-forcePremium")}
        if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityM"] }
        app.launch()
        XCTAssertTrue(app.wait(for:.runningForeground,timeout:15))
    }
    func element(_ id:String)->XCUIElement {app.descendants(matching:.any).matching(identifier:id).firstMatch}
    func capture(_ name:String) {
        let snap=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        snap.name="page-"+name; snap.lifetime = .keepAlways; add(snap)
        let tree=XCTAttachment(string:app.debugDescription)
        tree.name="tree-"+name;tree.lifetime = .keepAlways;add(tree)
    }
    func testHome() {
        start("-v54.todayState=single")
        XCTAssertTrue(element("trainingHome.moreMenu").waitForExistence(timeout:18))
        sleep(2);capture("home")
    }
    func testLesson() {
        start("-v54.todayState=single")
        let lesson=element("trainingHome.scheduleItem.plan_beginner.stage01.lesson01")
        XCTAssertTrue(lesson.waitForExistence(timeout:18))
        sleep(1);lesson.tap()
        sleep(1);capture("lesson")
    }
    func testLarge() {
        start("-deeplink.activeTraining=drill_c010",true,large:true)
        XCTAssertTrue(element("activeTraining.timer").waitForExistence(timeout:18))
        let row = app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "0/105")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout:10))
        row.tap()
        XCTAssertTrue(element("activeTrainingSetProgress").waitForExistence(timeout:12))
        sleep(4);capture("large")
    }
    func testTraining() {
        start("-deeplink.activeTraining=drill_c010",true)
        XCTAssertTrue(element("activeTraining.timer").waitForExistence(timeout:18))
        sleep(1);capture("overview")
        let row = app.buttons.matching(NSPredicate(format:"label CONTAINS %@", "0/105")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout:8))
        row.tap()
        XCTAssertTrue(element("activeTrainingSetProgress").waitForExistence(timeout:12))
        sleep(4);capture("training")
    }
    func testHistory() {
        start("-v54.historySource=official")
        XCTAssertTrue(element("trainingDetail.sourceBreadcrumb").waitForExistence(timeout:18))
        sleep(1);capture("history")
    }
    func testDetail() {
        start("-deeplink.drillDetail=drill_c010",true)
        let link = app.buttons[isEnglish ? "Shot guide" : (isTraditional ? "查看精講" : "查看精讲")].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout:15))
        sleep(1);capture("detail")
        for _ in 0..<4 {
            if link.exists && link.isHittable {break}
            app.swipeUp()
        }
        XCTAssertTrue(link.isHittable)
        link.tap()
        XCTAssertTrue(element("tutorialScrollBottomButton").waitForExistence(timeout:12))
        sleep(1);capture("guide")
        let section = "tutorialSection_第一杆：8号球 · 左下角袋"
        let heading = app.staticTexts.matching(identifier:section).firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout:5))
        for _ in 0..<9 {
            let dy = heading.frame.minY - 100
            if abs(dy) < 35 { break }
            let origin=app.coordinate(withNormalizedOffset:CGVector(dx:0.4,dy:dy>0 ? 0.77 : 0.25))
            origin.press(forDuration:0.08,thenDragTo:origin.withOffset(CGVector(dx:0,dy:-min(320,max(-310,dy)))),withVelocity:.slow,thenHoldForDuration:0.25)
        }
        XCTAssertTrue(heading.isHittable)
        XCTAssertTrue(app.buttons.matching(identifier:section).firstMatch.exists)
        capture("shot")
    }
    func testTable() {
        start("-deeplink.freePlay",true)
        XCTAssertTrue(element("table.scene").waitForExistence(timeout:22))
        sleep(3);capture("table")
    }
    func testProLarge() throws { try capturePro(large:true) }
    func testPro() throws { try capturePro(large:false) }
    private func capturePro(large:Bool) throws {
        let url=try XCTUnwrap(Bundle(for:Self.self).url(forResource:"Products",withExtension:"storekit"))
        let session=try SKTestSession(contentsOf:url)
        session.resetToDefaultState()
        session.disableDialogs=true
        defer { withExtendedLifetime(session){} }
        start("-subscription.preview", large:large)
        XCTAssertTrue(element("subscription.close").waitForExistence(timeout:15))
        let plan=element("subscription.product.com.youbilliards.cuephys.premium.lifetime")
        let loaded=plan.waitForExistence(timeout:12)
        sleep(1);capture(large ? "prolarge" : "pro")
        if large { XCTAssertTrue(loaded);return }
        XCTAssertTrue(loaded)
        XCTAssertTrue(plan.isHittable)
        app.swipeUp()
        sleep(1);capture("terms")
    }
}
