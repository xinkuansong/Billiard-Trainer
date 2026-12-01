import XCTest

final class UserNoticeUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { app?.terminate(); XCUIDevice.shared.orientation = .portrait }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }

    private func mixedHistory(dark: Bool, large: Bool = false, previousOnly: Bool = false) {
        app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-forcePremium", "-v77.noticeFixture", "-v53.authenticatedProfileFixture",
            dark ? "-v54.forceDark" : "-v54.forceLight"]
        if large { app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] }
        if previousOnly { app.launchArguments.append("-v77.previousOnly") }
        app.launch(); app.switchTab(.history)
        XCTAssertTrue(app.staticTexts["history.monthReady"].waitForExistence(timeout: 60))
        XCTAssertTrue(app.staticTexts["history.dayReady"].waitForExistence(timeout: 60))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "原记录已保留")).firstMatch.exists)
        capture("w1-history-top-\(dark)-\(large)-\(previousOnly)")
        XCTAssertFalse(app.buttons["history.availability"].exists)
        XCTAssertFalse(app.staticTexts["history.unavailableDay"].exists)
        XCTAssertFalse(app.navigationBars["记录说明"].exists)
        for _ in 0..<3 { app.swipeUp() }
        XCTAssertFalse(app.buttons["history.availability"].exists)
        XCTAssertFalse(app.staticTexts["history.unavailableDay"].exists)
        capture("w1-history-records-\(dark)-\(large)-\(previousOnly)")
        app.switchTab(.profile)
        XCTAssertTrue(app.descendants(matching: .any).matching(identifier: "profile.monthly.ready").firstMatch.waitForExistence(timeout: 30))
        for _ in 0..<3 { app.swipeUp() }
        XCTAssertFalse(app.staticTexts["profile.monthly.incomplete"].exists)
        capture("w1-monthly-\(dark)-\(large)")
    }

    func testMixedHistoryLight() { mixedHistory(dark: false) }
    func testMixedHistoryDark() { mixedHistory(dark: true) }
    func testMixedHistoryLargeText() { mixedHistory(dark: false, large: true) }
    func testUnrelatedMonthDoesNotShowNotice() { mixedHistory(dark: false, previousOnly: true) }

    func testHistoryAndSpatialSettingsDoNotAnnounceNormalLoading() {
        app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-forcePremium", "-freeLayout.ephemeral"]
        app.launch()
        app.switchTab(.history)
        XCTAssertTrue(app.staticTexts["history.monthReady"].waitForExistence(timeout: 60))
        XCTAssertFalse(app.staticTexts["正在整理训练记录…"].exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
        capture("w0-history-normal")
        app.switchTab(.angle)
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 20)); search.tap(); search.typeText("扎杆练习")
        let card = app.buttons["扎杆练习"]
        XCTAssertTrue(card.waitForExistence(timeout: 20)); card.tap()
        XCTAssertTrue(app.buttons["massePractice.start"].waitForExistence(timeout: 60))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        capture("w0-spatial-settings-normal")
    }
    private func recoveryRestart(title: String, startID: String, probeID: String, is3D: Bool,
                                 position: Bool = false, compatible: Bool = false, other: String? = nil, spatial: Bool = false) throws {
        app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-forcePremium", "-v77.noticeFixture", "-v77.recoveryFixture",
            "-trainingMerge.probe", "-separation.probe", "-v54.forceLight"]
        if is3D { app.launchArguments.append("-v77.recovery3D") }
        if position {
            app.launchArguments += ["-v77.positionRecovery", "-twoBall.probe", "-threeBall.probe"]
            if is3D { app.launchArguments.append("-v77.freeMode") }
        }
        if compatible { app.launchArguments.append("-v77.compatibleRecovery") }
        if spatial { app.launchArguments += ["-v77.spatialRecovery","-spatialQuiz.probe"] }
        if let other { app.launchArguments += ["-v77.otherRecovery", other, "-\(other).probe"] }
        app.launch(); app.switchTab(.angle)
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 20)); search.tap(); search.typeText(title)
        let card = app.buttons[title]
        XCTAssertTrue(card.waitForExistence(timeout: 20)); card.tap()
        let issue = app.descendants(matching: .any).matching(identifier: "training.recoveryIssue").firstMatch
        let probe = app.descendants(matching: .any).matching(identifier: probeID).firstMatch
        func state() -> [String: Any] {
            guard let value = probe.value as? String, let data = value.data(using: .utf8),
                  let state = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
            return state
        }
        if compatible {
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                state()["phase"] as? String == "aiming"
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 60), .completed)
            XCTAssertFalse(issue.exists); XCTAssertFalse(app.alerts.firstMatch.exists)
            XCTAssertEqual(state()["view"] as? String, is3D ? "3D" : "2D")
            XCTAssertEqual(state()["attempts"] as? Int, 0)
            capture("w3-\(startID)-compatible-\(is3D)")
            return
        }
        XCTAssertTrue(issue.waitForExistence(timeout: 60)); XCTAssertFalse(app.alerts.firstMatch.exists)
        let previous = try XCTUnwrap(state()["session"] as? String)
        XCTAssertFalse(previous.isEmpty)
        capture("w2-\(startID)-blocked-\(is3D)")
        app.buttons["training.settingsCancel"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 20)); card.tap()
        XCTAssertTrue(issue.waitForExistence(timeout: 30))
        XCTAssertEqual(state()["session"] as? String, previous, "Returning must not replace the old practice")
        app.buttons[startID].tap()
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            state()["phase"] as? String == "aiming" && state()["session"] as? String != previous
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 60), .completed)
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:app.buttons[startID])],timeout:20),.completed)
        XCTAssertFalse(issue.exists); XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertEqual(state()["view"] as? String, is3D ? "3D" : "2D")
        XCTAssertEqual(state()["attempts"] as? Int, 0)
        capture("w2-\(startID)-new-\(is3D)")
    }
    func testMasseRecoveryRestart() throws {
        try recoveryRestart(title:"扎杆练习",startID:"massePractice.start",probeID:"massePractice.probe",is3D:true,spatial:true)
    }
    func testJumpRecoveryRestart() throws {
        try recoveryRestart(title:"跳球练习",startID:"jumpPractice.start",probeID:"jumpPractice.probe",is3D:true,spatial:true)
    }
    func testMasseCompatibleSilentRecovery() throws {
        try recoveryRestart(title:"扎杆练习",startID:"massePractice.start",probeID:"massePractice.probe",is3D:true,compatible:true,spatial:true)
    }
    func testJumpCompatibleSilentRecovery() throws {
        try recoveryRestart(title:"跳球练习",startID:"jumpPractice.start",probeID:"jumpPractice.probe",is3D:true,compatible:true,spatial:true)
    }
    private func boardRecovery(title:String,page:String,back:String) throws {
        app=XCUIApplication()
        app.launchArguments=["-hasCompletedOnboarding","YES","-firstRun.profileFlow.v1","completed",
            "-v50.inMemoryStore","-forcePremium","-freeLayout.ephemeral","-v77.noticeFixture","-v77.boardMemory",page]
        app.launchEnvironment["BOARD_MEMORY_TEST_DOMAIN"]=UUID().uuidString
        app.launch();app.switchTab(.angle)
        let search=app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout:20));search.tap();search.typeText(XCUIApplication.trainingCardTitle(title))
        let card=app.buttons[XCUIApplication.trainingCardTitle(title)]
        XCTAssertTrue(card.waitForExistence(timeout:20));card.tap()
        let issue=app.staticTexts["boardMemory.issue"]
        XCTAssertTrue(issue.waitForExistence(timeout:30));capture("w6-"+page+"-read-failed")
        app.buttons["boardMemory.retry"].tap();XCTAssertTrue(issue.exists)
        app.buttons["boardMemory.reset"].tap()
        app.buttons["保留原记录并恢复默认"].tap()
        XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"exists == false"),object:issue)],timeout:15),.completed)
        XCTAssertTrue(app.buttons[back].waitForExistence(timeout:20))
        capture("w6-"+page+"-recovered")
        app.buttons[back].tap();XCTAssertTrue(card.waitForExistence(timeout:20));card.tap()
        XCTAssertTrue(app.buttons[back].waitForExistence(timeout:30));XCTAssertFalse(issue.exists)
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }
    func testBoardRecoveryComposer() throws { try boardRecovery(title:"分离角与走位",page:"composer",back:"dailyClearance.back") }
    func testBoardRecoverySilu() throws { try boardRecovery(title:"走位求解",page:"silu",back:"silu.back") }
    func testBoardRecoveryPlanThree() throws { try boardRecovery(title:"打一走二想三",page:"planthree",back:"planthree.back") }
    func testBoardRecoveryBank() throws { try boardRecovery(title:"翻袋",page:"bank",back:"bankshot.back") }
    func testBoardRecoveryDiamond() throws { try boardRecovery(title:"颗星解球",page:"diamond",back:"reflection.back") }
    func testBoardRecoveryAngle() throws { try boardRecovery(title:"角度与瞄准",page:"angle",back:"angleDynamic.back") }
    func testBoardRecoveryTolerance() throws { try boardRecovery(title:"进球容错角",page:"tolerance",back:"pocketTolerance.back") }
    private func sceneCheckpointRecovery(_ project: String, title: String, start: String, probe: String) throws {
        app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-forcePremium", "-freeLayout.ephemeral", "-v77.noticeFixture", "-v77.sceneCheckpoint", project, "-trainingMerge.probe"]
        app.launch(); app.switchTab(.angle)
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 20)); search.tap(); search.typeText(title)
        let card = app.buttons[title]
        XCTAssertTrue(card.waitForExistence(timeout: 20)); card.tap()
        let issue = app.staticTexts["training.recoveryIssue"]
        XCTAssertTrue(issue.waitForExistence(timeout: 20))
        app.buttons["training.retryRecovery"].tap(); XCTAssertTrue(issue.exists)
        capture("w6-" + project + "-checkpoint-failed")
        app.buttons["training.newRecovery"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format:"exists == false"), object: issue)], timeout: 5), .completed)
        let button = app.buttons[start]
        XCTAssertTrue(button.waitForExistence(timeout: 10)); button.tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format:"exists == false"), object: button)], timeout: 30), .completed)
        XCTAssertTrue(app.otherElements[probe].waitForExistence(timeout: 10))
        XCTAssertFalse(issue.exists); XCTAssertFalse(app.alerts.firstMatch.exists)
        capture("w6-" + project + "-checkpoint-new")
    }
    func testAngleCheckpointRecovery() throws {
        try sceneCheckpointRecovery("angle", title: "角度练习", start: "angleTraining.start", probe: "angle.mergeState")
    }
    func testAimPointCheckpointRecovery() throws {
        try sceneCheckpointRecovery("aimPoint", title: "瞄准点练习", start: "aimPointTraining.start", probe: "aimPoint.mergeState")
    }
    func testMultiBallReadFailureRetriesAndReturns() {
        app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-forcePremium", "-freeLayout.ephemeral", "-v77.noticeFixture", "-v77.multiBallReadFailure"]
        app.launch(); app.switchTab(.angle)
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 20)); search.tap(); search.typeText("多球走位")
        let card = app.buttons["多球走位"]
        XCTAssertTrue(card.waitForExistence(timeout: 20)); card.tap()
        let issue = app.staticTexts["multiBall.restoreIssue"]
        XCTAssertTrue(issue.waitForExistence(timeout: 20)); capture("w6-multiBall-read-failed")
        app.buttons["multiBall.retryRestore"].tap()
        XCTAssertTrue(issue.exists)
        app.buttons["multiBall.exitRestore"].tap()
        XCTAssertTrue(search.waitForExistence(timeout: 15))
        XCTAssertFalse(app.alerts.firstMatch.exists)
    }
    func testFormationWriteFailureKeepsRetryAndConfirmsExit() {
        app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-forcePremium", "-freeLayout.ephemeral", "-v77.noticeFixture", "-v77.formationWriteFailure",
            "-deeplink.customFormation", "-customFormation.owner=v77-" + UUID().uuidString]
        app.launch()
        let template = app.buttons["formation.builtin.B4443000-0000-4000-8000-000000000001"]
        XCTAssertTrue(template.waitForExistence(timeout: 30)); template.tap()
        app.buttons["formation.start"].tap()
        let issue = app.staticTexts["formation.progressSaveIssue"]
        XCTAssertTrue(issue.waitForExistence(timeout: 30)); capture("w6-formation-save-failed")
        app.buttons["重试保存"].tap(); XCTAssertTrue(issue.exists)
        app.buttons["formation.progressExit"].tap()
        let confirm = app.sheets.buttons["返回"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 10)); confirm.tap()
        XCTAssertTrue(template.waitForExistence(timeout: 20))
    }
    func testLayoutReadFailureOffersRealRetry() {
        app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-forcePremium", "-v77.noticeFixture", "-v77.layoutReadFailure", "-deeplink.dailyClearance"]
        app.launch()
        let more = app.buttons["freeplay.moreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 30)); more.tap()
        let entry = app.buttons["controlLayout.open"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10)); entry.tap()
        let issue = app.staticTexts["freeLayout.readIssue"]
        XCTAssertTrue(issue.waitForExistence(timeout: 10)); capture("w6-layout-read-failed")
        app.buttons["freeLayout.retryRead"].tap()
        XCTAssertTrue(issue.exists)
        app.buttons["freeLayout.exitRead"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format:"exists == false"), object: issue)], timeout: 10), .completed)
        XCTAssertFalse(app.otherElements["freeLayout.editor"].exists)
    }
    func testDailyRestoreIsSilent() {
        app=XCUIApplication()
        app.launchArguments=["-hasCompletedOnboarding","YES","-firstRun.profileFlow.v1","completed",
            "-v50.inMemoryStore","-forcePremium","-v77.noticeFixture","-v77.dailyRestore","-deeplink.dailyClearance"]
        app.launch()
        XCTAssertTrue(app.buttons["dailyClearance.back"].waitForExistence(timeout:30))
        XCTAssertFalse(app.alerts.firstMatch.exists)
        XCTAssertFalse(app.staticTexts.containing(NSPredicate(format:"label CONTAINS %@","已恢复")).firstMatch.exists)
        capture("w6-daily-restored")
    }
    func testAccuracyRecoveryRestart2D() throws {
        try recoveryRestart(title: "准度练习", startID: "accuracy.start", probeID: "accuracy.mergeState", is3D: false)
    }
    func testAccuracyRecoveryRestart3D() throws {
        try recoveryRestart(title: "准度练习", startID: "accuracy.start", probeID: "accuracy.mergeState", is3D: true)
    }
    func testSeparationRecoveryRestart2D() throws {
        try recoveryRestart(title: "分离角练习", startID: "separation.start", probeID: "separation.probe", is3D: false)
    }
    func testSeparationRecoveryRestart3D() throws {
        try recoveryRestart(title: "分离角练习", startID: "separation.start", probeID: "separation.probe", is3D: true)
    }
    func testTwoBallRecoveryRestart2D() throws {
        try recoveryRestart(title: "两球走位", startID: "twoBall.start", probeID: "twoBall.probe", is3D: false, position: true)
    }
    func testTwoBallRecoveryRestart3DFree() throws {
        try recoveryRestart(title: "两球走位", startID: "twoBall.start", probeID: "twoBall.probe", is3D: true, position: true)
    }
    func testThreeBallRecoveryRestart2D() throws {
        try recoveryRestart(title: "三球走位", startID: "threeBall.start", probeID: "threeBall.probe", is3D: false, position: true)
    }
    func testThreeBallRecoveryRestart3D() throws {
        try recoveryRestart(title: "三球走位", startID: "threeBall.start", probeID: "threeBall.probe", is3D: true, position: true)
    }
    func testTwoBallCompatibleHistoryIsSilent() throws {
        try recoveryRestart(title: "两球走位", startID: "twoBall.start", probeID: "twoBall.probe", is3D: false, position: true, compatible: true)
    }
    func testThreeBallCompatibleHistoryIsSilent() throws {
        try recoveryRestart(title: "三球走位", startID: "threeBall.start", probeID: "threeBall.probe", is3D: true, position: true, compatible: true)
    }
    func testKBallRecoveryRestart2D() throws {
        try recoveryRestart(title: "K球练习", startID: "kBall.start", probeID: "kBall.probe", is3D: false, other: "kBall")
    }
    func testKBallRecoveryRestart3D() throws {
        try recoveryRestart(title: "K球练习", startID: "kBall.start", probeID: "kBall.probe", is3D: true, other: "kBall")
    }
    func testKickRecoveryRestart2D() throws {
        try recoveryRestart(title: "解球练习", startID: "kick.start", probeID: "kick.probe", is3D: false, other: "kick")
    }
    func testKickRecoveryRestart3D() throws {
        try recoveryRestart(title: "解球练习", startID: "kick.start", probeID: "kick.probe", is3D: true, other: "kick")
    }
    func testBankRecoveryRestart2D() throws {
        try recoveryRestart(title: "翻袋练习", startID: "bank.start", probeID: "bank.probe", is3D: false, other: "bank")
    }
    func testBankRecoveryRestart3D() throws {
        try recoveryRestart(title: "翻袋练习", startID: "bank.start", probeID: "bank.probe", is3D: true, other: "bank")
    }
    func testDefenseRecoveryRestart2D() throws {
        try recoveryRestart(title: "防守练习", startID: "defense.start", probeID: "defense.probe", is3D: false, other: "defense")
    }
    func testDefenseRecoveryRestart3D() throws {
        try recoveryRestart(title: "防守练习", startID: "defense.start", probeID: "defense.probe", is3D: true, other: "defense")
    }

}
