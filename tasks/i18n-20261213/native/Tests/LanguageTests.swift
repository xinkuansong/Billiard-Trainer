import XCTest

@MainActor final class LanguageTests: XCTestCase {
    private let app = XCUIApplication()
    private func launch(_ language:String="zh-Hans", fresh:Bool=true, big:Bool=false) {
        continueAfterFailure = false
        app.launchArguments=["--labTest","-AppleLanguages","(\(language))"] + (fresh ? ["--fresh"]:[])
            + (big ? ["-UIPreferredContentSizeCategoryName","UICTContentSizeCategoryAccessibilityM","-AppleInterfaceStyle","Dark"] : ["-AppleInterfaceStyle","Light"])
        app.launch()
        XCTAssertTrue(app.buttons["language"].waitForExistence(timeout:12),app.debugDescription)
    }
    private func tap(_ name:String) {
        let element=app.buttons[name].firstMatch
        for _ in 0..<6 {
            if element.waitForExistence(timeout:1),element.isHittable {
                element.tap()
                return
            }
            app.scrollViews.firstMatch.swipeUp()
        }
        XCTFail("Unreachable \(name) \(app.debugDescription)")
    }
    private func text(_ name:String, _ value:String) {
        let element=app.staticTexts[name].firstMatch
        let predicate=NSPredicate(format:"label == %@",value)
        let match=XCTNSPredicateExpectation(predicate:predicate,object:element)
        XCTAssertEqual(XCTWaiter.wait(for:[match],timeout:5),.completed,"\(name) expected \(value), actual \(element.label)")
    }
    private func shot(_ name:String) {
        let item=XCTAttachment(screenshot:XCUIScreen.main.screenshot())
        item.name=name;item.lifetime = .keepAlways;add(item)
    }
    private func choose(_ tag:String) {
        tap("language")
        tap("choose."+tag)
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:app.buttons["choose."+tag])],timeout:4),.completed)
    }
    private func title(_ s:String) { XCTAssertTrue(app.staticTexts[s].firstMatch.waitForExistence(timeout:5),app.debugDescription) }
    func testProgress() {
        launch()
        title("定杆停点")
        shot("home-cn")
        tap("language")
        XCTAssertTrue(app.buttons["choose.en"].waitForExistence(timeout:4))
        shot("choose-cn")
        tap("choose.en");title("Stop Shots")
        shot("home-en")
        tap("action");text("score","0 / 10")
        XCTAssertFalse(app.buttons["inc"].frame.intersects(app.buttons["action"].frame))
        XCTAssertFalse(app.buttons["dec"].isEnabled)
        for _ in 0..<5 { tap("inc");tap("action") }
        text("set","Main drill · Set 1 of 7")
        tap("inc");tap("inc");tap("timer")
        text("score","2 / 15")
        let timer=app.descendants(matching:.any)["elapsed"].firstMatch
        XCTAssertTrue(timer.exists)
        let paused=timer.label
        XCTAssertFalse(paused.isEmpty)
        shot("set-en")
        tap("read")
        text("chapter","Shot 1 · 8 ball to the bottom left corner")
        text("spin","Tip position · 33% low")
        tap("newer");tap("newer");tap("newer")
        text("spin","Tip position · 48% low");shot("shot4-en")
        app.scrollViews.firstMatch.swipeUp()
        XCTAssertTrue(app.staticTexts["spin"].isHittable)
        shot("readout-en")
        choose("zh-Hant")
        text("spin","擊球點 · 低 48%")
        text("chapter","第 4 桿 · 8 號球進左下角袋")
        shot("shot4-tw")
        app.terminate()
        launch("en",fresh:false)
        text("chapter","第 4 桿 · 8 號球進左下角袋")
        text("spin","擊球點 · 低 48%");tap("close")
        text("set","專項訓練 · 第 1 / 7 組");text("score","2 / 15")
        XCTAssertEqual(timer.label,paused)
        shot("set-tw")
        tap("timer")
        choose("zh-Hans");text("score","2 / 15");shot("set-cn")
        for _ in 0..<7 { tap("action") }
        text("total0","5 / 50");text("total1","2 / 105")
        tap("edit0");tap("dec");tap("action")
        text("total0","4 / 50");shot("review-cn")
        tap("action");title("本课已完成")
        app.terminate()
        launch("en",fresh:false)
        title("本课已完成")
        choose("en");title("Lesson complete")
        tap("history");title("History");text("savedTitle","定杆停点")
        XCTAssertEqual(app.staticTexts.matching(identifier:"savedTitle").count,1)
        title("Warm-up · 4 / 50");title("Main drill · 2 / 105")
        shot("history-en")
        tap("close");tap("action");text("score","0 / 10")
    }
    func testReading() {
        launch("en")
        title("Stop Shots")
        tap("read");text("chapter","How a stop shot works")
        XCTAssertFalse(app.buttons["older"].isEnabled)
        tap("newer");text("chapter","Setting up the shots")
        for (n,v) in [33,33,34,48,63,45,45].enumerated() {
            tap("newer");text("chapter","Shot \(n+1) · 8 ball to the bottom left corner")
            text("spin","Tip position · \(v)% low")
        }
        tap("newer");text("chapter","If the cue ball keeps moving")
        tap("newer");text("chapter","What to practice next")
        tap("return");title("Stop Shots")
        choose("zh-Hant");title("定桿停點")
        shot("home-tw")
        choose("auto");title("Stop Shots")
        tap("action");text("score","0 / 10")
        for _ in 0..<10 {tap("inc")}
        text("score","10 / 10");XCTAssertFalse(app.buttons["inc"].isEnabled)
        shot("warm-en")
        app.terminate()
        launch("zh-TW",fresh:false,big:true)
        text("score","10 / 10")
        title("半檯直線球")
        choose("en");title("Half-Table Straight Shots")
        shot("large-en")
        tap("action");text("set","Warm-up · Set 2 of 5")
    }
    func testTablet() {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        launch("zh-Hant")
        title("定桿停點");shot("portrait-tw")
        choose("en");tap("action")
        text("set","Warm-up · Set 1 of 5")
        XCTAssertFalse(app.buttons["inc"].frame.intersects(app.buttons["action"].frame))
        tap("inc")
        text("score","1 / 10")
        text("set","Warm-up · Set 1 of 5")
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertGreaterThan(app.frame.width,app.frame.height)
        text("score","1 / 10")
        shot("landscape-en")
        choose("zh-Hans");text("score","1 / 10");title("半台直线球")
        XCUIDevice.shared.orientation = .portrait
        XCTAssertGreaterThan(app.frame.height,app.frame.width)
        text("score","1 / 10");shot("portrait-cn")
    }
}
