import XCTest

final class AngleDynamicAssistUITests: XCTestCase {
    func testV80W8TabletOrientationAndSharedStyles() {
        continueAfterFailure=false
        let domain=UUID().uuidString
        XCUIDevice.shared.orientation = .landscapeLeft
        let app=XCUIApplication.launchClean(extraArgs:["-forcePremium","-freeLayout.ephemeral",
            "-dailyInteraction.sharedPage=angleDynamic","-angleDynamic.showsAimPipe","NO","-angleDynamic.showsPotPipe","NO"],
            environment:["BOARD_MEMORY_TEST_DOMAIN":domain,"TABLE_PREFERENCES_TEST_DOMAIN":domain])
        defer { app.terminate();XCUIDevice.shared.orientation = .portrait }
        let more=app.buttons["angleDynamic.more"]
        XCTAssertTrue(more.waitForExistence(timeout:30))
        func menu() {
            XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate(format:"hittable == true AND enabled == true"),object:more)],timeout:25),.completed)
            more.tap()
        }
        func close() { app.buttons["dailyClearance.menuClose"].tap() }
        func snap(_ name:String) {
            let a=XCTAttachment(screenshot:XCUIScreen.main.screenshot());a.name="v80-w8-tablet-"+name;a.lifetime = .keepAlways;add(a)
        }
        menu();reachableItem("menu.ghostBall",in:app).tap();app.buttons["menu.ghostBall.sphere"].tap();close()
        for (orientation,label) in [(UIDeviceOrientation.landscapeLeft,"landscape"),(.portrait,"portrait")] {
            XCUIDevice.shared.orientation=orientation
            XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in
                let f=app.windows.firstMatch.frame
                return orientation == .portrait ? f.height>f.width : f.width>f.height
            },object:app)],timeout:20),.completed)
            for view in ["2D","3D"] {
                menu();let camera=reachableItem("angleDynamic.cameraMode",in:app)
                if camera.value as? String != view { camera.tap() }
                reachableItem("menu.ghostBall",in:app).tap()
                for key in ["ring","sphere"] {
                    XCTAssertTrue(app.buttons["menu.ghostBall."+key].isHittable)
                    XCTAssertEqual(app.buttons["menu.ghostBall."+key].value as? String,"已选")
                }
                snap(label+"-"+view+"-menu");close();snap(label+"-"+view+"-both")
            }
        }
    }

    func testV80W6AngleQuestionAssistAndResult() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let domain = UUID().uuidString
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral"],
            environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
        defer { app.terminate() }
        func tap(_ id: String) {
            let e = app.buttons[id]
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
                NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: e)], timeout: 30), .completed)
            e.tap()
        }
        func snap(_ state: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "v80-w6-angle-" + state
            a.lifetime = .keepAlways; add(a)
        }
        app.switchTab(.angle); tap("angleHomeTab_准度")
        let card = app.buttons["角度练习"]
        for _ in 0..<6 where !card.isHittable { app.swipeUp() }
        tap("角度练习"); tap("angleTraining.start")
        XCTAssertTrue(app.buttons["angleTraining.settings"].waitForExistence(timeout: 30))
        XCUIDevice.shared.orientation = .landscapeLeft
        tap("angleTraining.settings"); reachableItem("menu.ghostBall", in: app).tap()
        tap("menu.ghostBall.sphere"); snap("menu-both"); tap("dailyClearance.menuClose")
        snap("independent-no-answer")
        tap("angleTraining.assist"); snap("allowed-assist")
        tap("angleTraining.settings"); reachableItem("angleTraining.cameraMode", in: app).tap()
        app.buttons["angleTraining.dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
        snap("assist-other-view")
        tap("angleTraining.settings"); reachableItem("menu.ghostBall", in: app).tap()
        XCTAssertEqual(app.buttons["menu.ghostBall.ring"].value as? String, "已选")
        XCTAssertEqual(app.buttons["menu.ghostBall.sphere"].value as? String, "已选")
        tap("dailyClearance.menuClose"); tap("angleTraining.assist")
        tap("angleTraining.primaryAction"); tap("4"); tap("5"); tap("提交")
        XCTAssertTrue(app.buttons["angleTraining.primaryAction"].waitForExistence(timeout: 30)); snap("result")
        tap("angleTraining.primaryAction"); snap("next-no-answer")
    }

    func testV80W5SeparationAtlas() { verifyV80GeometricPage("separationAngleAtlas") }
    func testV80W5CushionAtlas() { verifyV80GeometricPage("cushionEnglishAtlas") }
    func testV80W5SeparationPractice() { verifyV80GeometricPage("separation") }
    func testV80W5TwoBall() { verifyV80GeometricPage("twoBall") }
    func testV80W5ThreeBall() { verifyV80GeometricPage("threeBall") }
    func testV80W5KBall() { verifyV80GeometricPage("kBall") }
    func testV81SeparationAtlasContinuousPower() { verifyV80GeometricPage("separationAngleAtlas", continuous: true) }
    func testV81CushionAtlasContinuousPower() { verifyV80GeometricPage("cushionEnglishAtlas", continuous: true) }
    private func verifyV80GeometricPage(_ page: String, continuous: Bool = false) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let atlas = page.hasSuffix("Atlas"), domain = UUID().uuidString
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral",
            "-" + page + ".fixedSeed", "-" + page + ".probe", "-dailyLayout.probe"],
            environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
        defer { app.terminate() }
        func ready(_ e: XCUIElement) {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
                NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: e)], timeout: 90), .completed)
        }
        func reveal(_ e: XCUIElement) {
            for _ in 0..<12 {
                let f = app.windows.firstMatch.frame
                let top = app.navigationBars.firstMatch.exists ? app.navigationBars.firstMatch.frame.maxY : f.minY
                let bottom = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame.minY : f.maxY
                if e.exists && e.isHittable && e.frame.midY > top && e.frame.midY < bottom { break }
                let up = !e.exists || e.frame.midY > bottom
                let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: up ? 0.72 : 0.4))
                start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: up ? 0.4 : 0.72)))
            }
            ready(e)
        }
        func tap(_ id: String) { let e = app.buttons[id]; ready(e); e.tap() }
        func snap(_ state: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "v80-w5-" + page + "-" + state
            a.lifetime = .keepAlways; add(a)
        }
        app.switchTab(.angle); tap("angleHomeTab_" + (atlas ? "控球" : page == "kBall" ? "进阶" : "走位"))
        let titles = ["separationAngleAtlas": "分离角图谱", "cushionEnglishAtlas": "加塞吃库图谱",
                      "separation": "分离角练习", "twoBall": "两球走位", "threeBall": "三球走位", "kBall": "K球练习"]
        let entry = app.buttons[titles[page]!]; reveal(entry); entry.tap()
        if !atlas { let start = app.buttons[page + ".start"]; reveal(start); start.tap() }
        ready(app.buttons[page + ".more"])
        XCUIDevice.shared.orientation = .landscapeLeft
        tap(page + ".more")
        let view = reachableItem(page + ".cameraMode", in: app)
        if view.value as? String != "2D" { view.tap() }
        app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
        snap("2d-default")
        tap(page + ".more"); reachableItem("menu.ghostBall", in: app).tap()
        XCTAssertTrue(app.staticTexts["几何接触参考"].exists)
        XCTAssertEqual(app.buttons["menu.ghostBall.ring"].value as? String, "已选")
        tap("menu.ghostBall.sphere"); snap("menu-both")
        tap("dailyClearance.menuClose"); snap("2d-both")
        tap(page + ".more"); reachableItem(page + ".cameraMode", in: app).tap()
        app.buttons[page + ".dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
        snap("3d-both")
        tap(page + ".more"); reachableItem("menu.ghostBall", in: app).tap()
        XCTAssertEqual(app.buttons["menu.ghostBall.ring"].value as? String, "已选")
        XCTAssertEqual(app.buttons["menu.ghostBall.sphere"].value as? String, "已选")
        if continuous {
            tap("dailyClearance.menuClose")
            let power = app.descendants(matching: .any).matching(identifier: "shotStage.powerBar").firstMatch
            ready(power)
            let before = power.value as? String
            let start = power.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.6))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 0, dy: -24)),
                withVelocity: XCUIGestureVelocity(rawValue: 12), thenHoldForDuration: 0)
            XCTAssertNotEqual(power.value as? String, before)
            snap("v81-continuous-power")
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 0, dy: 24)),
                withVelocity: XCUIGestureVelocity(rawValue: 150), thenHoldForDuration: 0.3)
            snap("v81-reversed-power")
        }
    }

    func testV80W4BeforeMenus() {
        continueAfterFailure = false
        for (page, prefix) in [("silu", "silu"), ("planThree", "planthree"), ("bank", "bankshot"), ("diamond", "reflection")] {
            XCUIDevice.shared.orientation = .landscapeLeft
            let route = page == "silu" ? ["-deeplink.silu"] : page == "planThree" ? ["-deeplink.planThree", "-planThree.twoBall"] : ["-dailyInteraction.sharedPage=" + page]
            let domain = UUID().uuidString
            let app = XCUIApplication.launchClean(extraArgs: route + ["-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral"],
                environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
            let more = app.buttons[prefix + ".more"]
            XCTAssertTrue(more.waitForExistence(timeout: 30))
            more.tap()
            let camera = reachableItem(prefix + ".cameraMode", in: app)
            if camera.value as? String != "3D" { camera.tap() }
            let menu = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); menu.name = "v80-w4-before-" + page + "-menu"; menu.lifetime = .keepAlways; add(menu)
            app.buttons[prefix + ".dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
            let table = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); table.name = "v80-w4-before-" + page + "-table"; table.lifetime = .keepAlways; add(table)
            app.terminate()
        }
    }

    func testV80W4CandidateMenus() {
        continueAfterFailure = false
        for (page, prefix) in [("silu", "silu"), ("planThree", "planthree"), ("bank", "bankshot"), ("diamond", "reflection")] {
            XCUIDevice.shared.orientation = .landscapeLeft
            let route = page == "silu" ? ["-deeplink.silu"] : page == "planThree" ? ["-deeplink.planThree", "-planThree.twoBall"] : ["-dailyInteraction.sharedPage=" + page]
            let domain = UUID().uuidString
            let app = XCUIApplication.launchClean(extraArgs: route + ["-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral"],
                environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
            let more = app.buttons[prefix + ".more"]
            XCTAssertTrue(more.waitForExistence(timeout: 30))
            more.tap()
            let camera = reachableItem(prefix + ".cameraMode", in: app)
            if camera.value as? String != "3D" { camera.tap() }
            reachableItem("menu.ghostBall", in: app).tap()
            XCTAssertTrue(app.staticTexts["预测碰撞位置"].exists)
            XCTAssertEqual(app.buttons["menu.ghostBall.ring"].value as? String, "已选")
            app.buttons["menu.ghostBall.sphere"].tap()
            XCTAssertEqual(app.buttons["menu.ghostBall.sphere"].value as? String, "已选")
            let menu = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); menu.name = "v80-w4-after-" + page + "-menu"; menu.lifetime = .keepAlways; add(menu)
            app.buttons["dailyClearance.menuClose"].tap()
            let table = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); table.name = "v80-w4-after-" + page + "-table"; table.lifetime = .keepAlways; add(table)
            app.terminate()
        }
    }

    func testV80SnakeFormalMenu() { verifyV80SharedPage("snake") }
    func testV80MultiBallFreeFormalMenu() { verifyV80SharedPage("multiFree") }
    func testV80MultiBallPlanningFormalMenu() { verifyV80SharedPage("multiPlan") }
    func testV80CustomFormationEditorToPracticeMenu() { verifyV80SharedPage("formation") }
    func testV80TryoutFrozenAndFreeMenu() { verifyV80SharedPage("tryout") }

    private func verifyV80SharedPage(_ page: String) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let domain = UUID().uuidString
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-3dDrag.probe",
            "-dailyLayout.probe", "-v63.cameraDiagnostics", "-freeLayout.ephemeral",
            "-drillTryout.hasSeenGestureHint", "YES", "-snakePractice.count", "5", "-snakePractice.mode", "沿线清台",
            "-customFormation.owner=v80-" + domain],
            environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
        defer { app.terminate() }
        func ready(_ e: XCUIElement) {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: e)], timeout: 30), .completed)
        }
        func tap(_ id: String) { let e = app.buttons[id]; ready(e); e.tap() }
        func dismiss() {
            let button = app.buttons["dailyClearance.menuClose"]
            if button.exists { ready(button); button.tap() }
            else {
                let backdrop = app.buttons.matching(identifier: "关闭菜单").firstMatch
                ready(backdrop); backdrop.coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
            }
        }
        func reveal(_ e: XCUIElement) {
            for _ in 0..<8 { if e.exists && e.isHittable { break }; app.swipeUp() }
            ready(e)
        }
        func snap(_ name: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            a.name = "v80-w3-" + page + "-" + name; a.lifetime = .keepAlways; add(a)
        }
        if page == "tryout" {
            app.switchTab(.drillLibrary)
            let search = app.textFields["搜索动作"]; ready(search); search.tap(); search.typeText("中袋直线出杆")
            let card = app.descendants(matching: .any).matching(identifier: "drillCard_drill_c012").firstMatch
            ready(card); card.tap(); tap("bottomTryoutButton")
            if app.buttons["tryoutFormation_0"].waitForExistence(timeout: 2) { tap("tryoutFormation_0") }
        } else {
            app.switchTab(.angle); tap("angleHomeTab_走位")
            let title = page == "snake" ? "蛇彩练习" : (page == "formation" ? "自定义球形" : "多球走位")
            let card = app.buttons[title]; reveal(card); card.tap()
            if page == "snake" { tap("snake.start") }
            else if page.hasPrefix("multi") {
                let picker = app.segmentedControls["multiBall.positionMode"]
                reveal(picker); picker.buttons[page == "multiPlan" ? "规划走位" : "自主走位"].tap()
                let start = app.buttons["multiBall.start"]; reveal(start); start.tap()
            } else {
                let new = app.buttons["formation.new"]; reveal(new); new.tap()
                ready(app.buttons["paletteBall__1"])
                XCUIDevice.shared.orientation = .landscapeLeft
                tap("paletteBall__1"); tap("paletteBall__2")
                tap("freeplay.moreMenu")
                XCTAssertFalse(app.buttons["menu.ghostBall"].exists, "Template editing has no optional prediction aid")
                dismiss()
                tap("formation.edit.save")
                let alert = app.alerts["保存模板"]
                let field = alert.textFields.firstMatch; ready(field); field.tap()
                let old = field.value as? String ?? ""
                field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count) + "v80双球")
                let save = alert.buttons.matching(identifier: "formation.save.confirm").element(boundBy: 0)
                ready(save); save.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
                tap("formation.start")
            }
        }
        ready(app.buttons["freeplay.moreMenu"])
        XCUIDevice.shared.orientation = .landscapeLeft
        if page.hasPrefix("multi") { tap("paletteBall__1") }
        func menu() { tap("freeplay.moreMenu") }
        func close() { dismiss() }
        menu()
        let camera = reachableItem("freeplay.cameraMode", in: app)
        if camera.value as? String != "2D" { camera.tap() }
        reachableItem("menu.ghostBall", in: app).tap()
        XCTAssertTrue(app.staticTexts["预测碰撞位置"].exists)
        XCTAssertEqual(app.buttons["menu.ghostBall.ring"].value as? String, "已选")
        tap("menu.ghostBall.sphere"); snap("menu-both"); close(); snap("2d-both")
        menu(); reachableItem("freeplay.cameraMode", in: app).tap(); close(); snap("3d-both")
        menu(); reachableItem("menu.ghostBall", in: app).tap()
        XCTAssertEqual(app.buttons["menu.ghostBall.ring"].value as? String, "已选")
        XCTAssertEqual(app.buttons["menu.ghostBall.sphere"].value as? String, "已选")
        close()
        if page == "tryout" {
            menu(); let mode = reachableItem("tryout.mode", in: app)
            XCTAssertEqual(mode.value as? String, "序列"); mode.tap(); close(); snap("free-both")
            menu(); reachableItem("tryout.mode", in: app).tap(); close(); snap("frozen-restored")
        }
    }

    func testV80DailyClearancePredictionAndGhostMenu() { verifyV80PhysicalPage(daily: true) }
    func testV80FormalComposerPredictionAndGhostMenu() { verifyV80PhysicalPage(daily: false) }
    func testV80PhysicalPowerChanges() {
        verifyV80PhysicalPage(daily: true, powerOnly: true)
        verifyV80PhysicalPage(daily: false, powerOnly: true)
    }

    func testV81DailyContinuousPreview() { verifyV80PhysicalPage(daily: true, continuous: true) }
    func testV81ComposerContinuousPreview() { verifyV80PhysicalPage(daily: false, continuous: true) }

    func testV81DailyFastReversePreview() { verifyV80PhysicalPage(daily: true, continuous: true, rapidReversal: true) }
    func testV81DailyFullTrajectoryContinuity() {
        verifyV80PhysicalPage(daily: true, continuous: true, rapidReversal: true, trajectoryDetail: 0)
    }

    private func verifyV80PhysicalPage(daily: Bool, powerOnly: Bool = false, continuous: Bool = false, rapidReversal: Bool = false, trajectoryDetail: Int = 2) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        let domain = UUID().uuidString
        let route = daily ? ["-deeplink.dailyClearance", "-dailyClearance.fixture=selection", "-dailyClearance.resetState"]
            : []
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-dailyLayout.probe", "-3dDrag.probe", "-v63.cameraDiagnostics"] + route,
            environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
        defer { app.terminate() }
        if !daily {
            app.switchTab(.angle)
            let tab = app.buttons["angleHomeTab_走位"]
            XCTAssertTrue(tab.waitForExistence(timeout: 8)); tab.tap()
            let card = app.buttons["分离角与走位"]
            XCTAssertTrue(card.waitForExistence(timeout: 8)); card.tap()
            let page = app.descendants(matching: .any).matching(identifier: "composer.landscape").firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: 20))
            XCTAssertTrue(page.label.contains("分离角与走位"))
        }
        let more = app.buttons["freeplay.moreMenu"]
        XCTAssertTrue(more.waitForExistence(timeout: 30))
        func ready(_ element: XCUIElement) {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: element)], timeout: 25), .completed)
        }
        func menu() { ready(more); more.tap() }
        func close() { app.buttons["dailyClearance.menuClose"].tap() }
        func snap(_ suffix: String) {
            let diagnostics = app.descendants(matching: .any).matching(identifier: "v63.cameraDiagnostics").firstMatch
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                let value = diagnostics.value as? String ?? ""
                return value.contains("twoViewComputing=false") && value.contains("twoViewCameraBusy=false") && value.contains("twoViewMoving=false")
            }, object: nil)], timeout: 20), .completed)
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            a.name = "v80-" + (daily ? "daily-" : "composer-") + suffix; a.lifetime = .keepAlways; add(a)
            let controls = app.descendants(matching: .any).matching(identifier: "dailyLayout.controlsProbe").firstMatch
            let state = XCTAttachment(string: (diagnostics.value as? String ?? diagnostics.label) + "\n" + (controls.value as? String ?? controls.label))
            state.name = (a.name ?? "v80-capture") + "-state"; state.lifetime = .keepAlways; add(state)
        }
        for dimension in (rapidReversal ? ["2D"] : ["2D", "3D"]) {
            menu()
            let camera = reachableItem("freeplay.cameraMode", in: app)
            if camera.value as? String != dimension { camera.tap() }
            reachableItem("menu.ghostBall", in: app).tap()
            XCTAssertTrue(app.staticTexts["预测碰撞位置"].exists)
            XCTAssertEqual(app.buttons["menu.ghostBall.ring"].value as? String, "已选")
            app.buttons["menu.ghostBall.sphere"].tap()
            snap(dimension + "-menu-both")
            close()
            for aim in (rapidReversal ? ["free"] : ["pocket", "free"]) {
                menu(); reachableItem("dailyClearance.aimModeMenu", in: app).tap()
                app.buttons["dailyClearance.aim." + aim].tap(); close()
                ready(more)
                app.buttons["shotStage.spinEntry"].tap()
                let disc = app.descendants(matching: .any).matching(identifier: "spinPad.disc").firstMatch
                XCTAssertTrue(disc.waitForExistence(timeout: 4))
                disc.coordinate(withNormalizedOffset: .init(dx: aim == "pocket" ? 0.92 : 0.08, dy: 0.5)).tap()
                app.buttons["shotStage.spinEntry"].tap()
                ready(more)
                if continuous {
                    menu(); reachableItem("dailyClearance.trajectoryMenu", in: app).tap()
                    app.buttons["dailyClearance.trajectory.\(trajectoryDetail)"].tap(); close()
                    snap(dimension + "-" + aim + "-continuous-before")
                    for control in ["spinPad.disc", "shotStage.powerBar", "shotStage.aimWheel"] {
                        let spin = control == "spinPad.disc"
                        if spin {
                            app.buttons["shotStage.spinEntry"].tap()
                            app.buttons["回中"].tap()
                            snap(dimension + "-" + aim + "-spin-reset")
                        }
                        let element = app.descendants(matching: .any).matching(identifier: control).firstMatch
                        XCTAssertTrue(element.waitForExistence(timeout: 5))
                        XCTAssertTrue(element.isHittable)
                        let diagnostics = app.descendants(matching: .any).matching(identifier: "v63.cameraDiagnostics").firstMatch
                        func deliveries() -> Int {
                            (diagnostics.value as? String ?? "").split(separator: " ")
                                .first { $0.hasPrefix("livePreviewDeliveries=") }
                                .flatMap { Int($0.split(separator: "=").last ?? "") } ?? 0
                        }
                        let before = deliveries()
                        let start = element.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
                        // SpinPadDragSession starts following only after the 52pt finger-clearance gate.
                        let offset = spin ? CGVector(dx: 85, dy: -15) : CGVector(dx: 0, dy: -24)
                        start.press(forDuration: 0.1, thenDragTo: start.withOffset(offset),
                            withVelocity: XCUIGestureVelocity(rawValue: spin ? 24 : 12), thenHoldForDuration: 0)
                        XCTAssertGreaterThan(deliveries(), before + 1, dimension + " " + aim + " " + control)
                        if rapidReversal {
                            let reverseBefore = deliveries()
                            // Reverse quickly, pause with the finger held, then release.
                            start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: -offset.dx, dy: -offset.dy)),
                                withVelocity: XCUIGestureVelocity(rawValue: 150), thenHoldForDuration: 0.4)
                            XCTAssertGreaterThan(deliveries(), reverseBefore, "Fast reverse must deliver: " + control)
                        }
                        if spin { app.buttons["shotStage.spinEntry"].tap() }
                        snap(dimension + "-" + aim + "-continuous-" + control)
                    }
                    if dimension == "3D" {
                        let overhead = app.buttons["shotCamera.temporaryTopDown"]
                        ready(overhead); overhead.tap()
                        snap(dimension + "-" + aim + "-temporary-overhead")
                        overhead.tap()
                        snap(dimension + "-" + aim + "-returned")
                    }
                    continue
                }
                if powerOnly {
                    menu(); reachableItem("dailyClearance.trajectoryMenu", in: app).tap()
                    app.buttons["dailyClearance.trajectory.2"].tap(); close()
                    snap(dimension + "-" + aim + "-power-before")
                    let power = app.descendants(matching: .any).matching(identifier: "shotStage.powerBar").firstMatch
                    ready(power)
                    let before = power.value as? String
                    power.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.70)).press(forDuration: 0.1,
                        thenDragTo: power.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.57)),
                        withVelocity: XCUIGestureVelocity(rawValue: 60), thenHoldForDuration: 0.1)
                    XCTAssertNotEqual(power.value as? String, before)
                    snap(dimension + "-" + aim + "-power-after")
                    continue
                }
                for detail in [2, 1, 0] {
                    menu(); reachableItem("dailyClearance.trajectoryMenu", in: app).tap()
                    app.buttons["dailyClearance.trajectory.\(detail)"].tap(); close()
                    snap(dimension + "-" + aim + "-detail\(detail)")
                    if dimension == "3D", detail == 2 {
                        let first = app.buttons["shotCamera.firstPerson"]
                        ready(first); first.tap(); snap(dimension + "-" + aim + "-firstPerson")
                        app.buttons["shotCamera.thirdPerson"].tap()
                    }
                }
            }
            menu(); reachableItem("menu.ghostBall", in: app).tap()
            app.buttons["menu.ghostBall.none"].tap(); close(); snap(dimension + "-none")
            menu(); reachableItem("menu.ghostBall", in: app).tap()
            app.buttons["menu.ghostBall.ring"].tap(); close()
        }
    }

    func testTargetContactPointPersistsAcrossViewAndRelaunch() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-dailyInteraction.sharedPage=angleDynamic"])
        func openMenu() {
            let more = app.buttons["angleDynamic.more"]
            XCTAssertTrue(more.waitForExistence(timeout: 25))
            more.tap()
        }
        func closeMenu() {
            app.buttons["angleDynamic.dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
        }
        func capture(_ name: String) {
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = name
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        openMenu()
        let item = app.buttons["menu.targetContactPoint"]
        if item.value as? String == "已选" { item.tap() }
        XCTAssertEqual(item.value as? String, "未选")
        closeMenu()
        capture("table-contact-off")
        openMenu()
        item.tap()
        XCTAssertEqual(item.value as? String, "已选")
        capture("contact-setting-enabled")
        closeMenu()
        capture("table-contact-on")
        openMenu()
        app.buttons["angleDynamic.cameraMode"].tap()
        XCTAssertEqual(item.value as? String, "已选")
        app.terminate()
        app.launch()
        openMenu()
        XCTAssertEqual(item.value as? String, "已选")
        item.tap()
        app.buttons["angleDynamic.cameraMode"].tap()
        XCTAssertEqual(item.value as? String, "未选")
    }

    func testAngleAndGhostSettingsOrderAndCameraRoundTrip() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        let domain = UUID().uuidString
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium",
            "-dailyInteraction.sharedPage=angleDynamic", "-v54.forceDark",
            "-angleDynamic.showsAngle", "YES", "-angleDynamic.showsAimLine", "YES",
            "-angleDynamic.showsPotLine", "YES", "-angleDynamic.showsAimPipe", "NO", "-angleDynamic.showsPotPipe", "NO"],
            environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
        let more = app.buttons["angleDynamic.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 25))
        let metrics = app.descendants(matching: .any).matching(identifier: "angleDynamic.metrics").firstMatch
        let original = metrics.label
        func snap(_ name: String) {
            let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            a.name = "v80-" + name; a.lifetime = .keepAlways; add(a)
        }
        func open() { more.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap() }
        func close() {
            app.buttons["angleDynamic.dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
        }
        func ghostMenu() { open(); reachableItem("menu.ghostBall", in: app).tap() }
        func assertChoices(_ ring: Bool, _ sphere: Bool) {
            let choices = ["none", "ring", "sphere"].map { "menu.ghostBall." + $0 }
            XCTAssertEqual(app.buttons.allElementsBoundByIndex.map(\.identifier).filter { choices.contains($0) }, choices)
            for (key, selected) in [("none", !ring && !sphere), ("ring", ring), ("sphere", sphere)] {
                XCTAssertEqual(app.buttons["menu.ghostBall." + key].value as? String, selected ? "已选" : "未选")
                XCTAssertTrue(app.buttons["menu.ghostBall." + key].isHittable)
            }
        }
        for mode in ["2d", "3d"] {
            snap(mode + "-ring")
            open(); let entry = reachableItem("menu.ghostBall", in: app); snap(mode + "-root")
            entry.tap(); assertChoices(true, false); snap(mode + "-menu-ring")
            app.buttons["menu.ghostBall.sphere"].tap(); assertChoices(true, true); snap(mode + "-menu-both")
            app.buttons["dailyClearance.menuBack"].tap()
            XCTAssertTrue(app.buttons["menu.ghostBall"].isHittable, "Back keeps the parent scroll offset")
            close(); snap(mode + "-both")
            XCTAssertEqual(metrics.label, original)
            ghostMenu(); app.buttons["menu.ghostBall.ring"].tap(); assertChoices(false, true)
            close(); snap(mode + "-sphere")
            ghostMenu(); app.buttons["menu.ghostBall.sphere"].tap(); assertChoices(false, false)
            app.buttons["menu.ghostBall.none"].tap(); assertChoices(false, false)
            close(); snap(mode + "-none")
            ghostMenu(); app.buttons["menu.ghostBall.ring"].tap(); assertChoices(true, false)
            close()
            XCTAssertEqual(metrics.label, original)
            if mode == "2d" {
                open(); reachableItem("angleDynamic.cameraMode", in: app).tap(); close()
            }
        }
        // Last state survives a relaunch, but a different page never shares this key.
        ghostMenu(); app.buttons["menu.ghostBall.sphere"].tap(); assertChoices(true, true)
        app.terminate(); app.launch()
        XCTAssertTrue(more.waitForExistence(timeout: 25))
        ghostMenu(); assertChoices(true, true); snap("relaunch-both")
        close(); app.terminate()
    }

    private func reachableItem(_ id: String, in app: XCUIApplication) -> XCUIElement {
        let item = app.buttons[id]
        let scroll = app.scrollViews["dailyClearance.menuScroll"]
        for _ in 0..<20 {
            if item.exists && item.isHittable && scroll.frame.insetBy(dx: -1, dy: -1).contains(item.frame) {
                XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: item)], timeout: 25), .completed)
                return item
            }
            let down = item.exists && item.frame.minY < scroll.frame.minY
            let gap = down ? scroll.frame.minY - item.frame.minY + 6 : item.frame.maxY - scroll.frame.maxY + 6
            let distance = min(scroll.frame.height * 0.4, max(12, gap))
            let start = scroll.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: down ? 0.3 : 0.7))
            let end = start.withOffset(.init(dx: 0, dy: down ? distance : -distance))
            start.press(forDuration: 0.15, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.3)
        }
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = "unreachable-" + id; a.lifetime = .keepAlways; add(a)
        let tree = XCTAttachment(string: app.debugDescription); tree.name = "unreachable-tree"; tree.lifetime = .keepAlways; add(tree)
        XCTFail("Menu row unreachable: \(id), item=\(item.frame), scroll=\(scroll.frame)")
        return item
    }

    private func menuItem(_ key: String, in app: XCUIApplication) -> XCUIElement {
        reachableItem("angleDynamic." + key, in: app)
    }

    func testIndependentLineOptionsAndLabels() {
        continueAfterFailure=false
        XCUIDevice.shared.orientation = .landscapeLeft
        let domain=UUID().uuidString
        let app=XCUIApplication.launchClean(extraArgs:["-forcePremium","-dailyInteraction.sharedPage=angleDynamic","-v54.forceDark","-dailyLayout.probe",
            "-angleDynamic.showsAimLine","YES","-angleDynamic.showsPotLine","YES","-angleDynamic.showsAngle","YES",
            "-angleDynamic.showsAimPipe","NO","-angleDynamic.showsPotPipe","NO"],
            environment:["BOARD_MEMORY_TEST_DOMAIN":domain,"TABLE_PREFERENCES_TEST_DOMAIN":domain])
        defer { app.terminate() }
        let more=app.buttons["angleDynamic.more"];XCTAssertTrue(more.waitForExistence(timeout:30))
        func menu() { more.tap() }
        func close() { app.buttons["angleDynamic.dismissMenu"].coordinate(withNormalizedOffset:.init(dx:0.1,dy:0.5)).tap() }
        func snap(_ name:String) {
            let a=XCTAttachment(screenshot:XCUIScreen.main.screenshot());a.name="v80-w8-lines-"+name;a.lifetime = .keepAlways;add(a)
        }
        func label(_ index:Int, visible:Bool) {
            // Native diagram labels are not touch targets. Check the live display state;
            // actual label visibility is covered by scene tests and the captures below.
            if index == 0 { XCTAssertTrue(app.staticTexts["angleDiagram.label.0"].exists);return }
            let probe=app.descendants(matching:.any).matching(identifier:"angleDynamic.layoutState").firstMatch
            let expected=(index == 1 ? "aim=" : "pot=")+(visible ? "true" : "false")
            XCTAssertEqual(XCTWaiter.wait(for:[XCTNSPredicateExpectation(predicate:NSPredicate { _,_ in
                (probe.value as? String ?? "").contains(expected)
            },object:app)],timeout:5),.completed)
        }
        menu();let camera=reachableItem("angleDynamic.cameraMode",in:app)
        if camera.value as? String != "2D" { camera.tap() }
        let aim=menuItem("aimLine",in:app);XCTAssertEqual(aim.value as? String,"已选");aim.tap()
        XCTAssertEqual(aim.value as? String,"未选");close()
        label(1,visible:false);label(2,visible:true);label(0,visible:true);snap("pot-only")
        menu();menuItem("potLine",in:app).tap();close()
        label(1,visible:false);label(2,visible:false);label(0,visible:true);snap("both-off")
        menu();reachableItem("menu.ghostBall",in:app).tap();app.buttons["menu.ghostBall.sphere"].tap();close()
        menu();menuItem("aimPipe",in:app).tap();menuItem("potPipe",in:app).tap();close()
        label(1,visible:false);label(2,visible:false);snap("pipes-on")
        menu();reachableItem("angleDynamic.cameraMode",in:app).tap();close();snap("3d-pipes")
        menu();menuItem("aimLine",in:app).tap();close();snap("3d-aim-only")
        menu();XCTAssertEqual(menuItem("aimLine",in:app).value as? String,"已选")
        XCTAssertEqual(menuItem("potLine",in:app).value as? String,"未选")
        menuItem("potLine",in:app).tap();close();snap("3d-both")
    }

    func testOtherTeachingPageHasNoNewOptions() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-dailyInteraction.sharedPage=separation", "-v54.forceLight"])
        let more = app.buttons["separationAngleAtlas.more"]
        XCTAssertTrue(more.waitForExistence(timeout: 25))
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["menu.tableGrid"].exists)
        for key in ["aimLine", "potLine", "ghost3D", "aimPipe", "potPipe"] { XCTAssertFalse(app.buttons["angleDynamic." + key].exists) }
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "separation-settings-unchanged"; attachment.lifetime = .keepAlways; add(attachment)
        app.terminate()
    }
}

extension AngleDynamicAssistUITests {
    func testDynamicLanguagesKeepReadingsAndIndependentDisplayChoices() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        var initialNumbers: [String]?
        for (code, title, hint, cut, aim, pot, multiple, yes, no) in [
            ("zh-Hans", "角度与瞄准", "母球和目标球都可以拖动，指标实时联动", "切角", "瞄准管道", "进球管道", "多目标球模式", "是", "否"),
            ("zh-Hant", "角度與瞄準", "拖曳母球或目標球，讀數會即時更新。", "切角", "瞄準通道", "進球通道", "多目標球模式", "是", "否"),
            ("en", "Angles and aiming", "Drag the cue ball or object ball to update the readings.", "Cut angle", "Aim corridor", "Object ball corridor", "Multiple object balls", "Yes", "No")
        ] {
            let domain = UUID().uuidString
            let app = XCUIApplication.launchClean(extraArgs: [
                "-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral", "-app.language.v1", code,
                "-dailyInteraction.sharedPage=angleDynamic", "-dailyLayout.probe", "-angleDynamic.hasDraggedOnce", "NO",
                "-angleDynamic.showsAngle", "YES", "-angleDynamic.showsAimLine", "YES", "-angleDynamic.showsPotLine", "YES",
                "-angleDynamic.showsAimPipe", "NO", "-angleDynamic.showsPotPipe", "NO"
            ], environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
            defer { app.terminate() }
            func element(_ suffix: String) -> XCUIElement {
                app.descendants(matching: .any).matching(identifier: "angleDynamic." + suffix).firstMatch
            }
            func evidence(_ stage: String) {
                let name = "language-angleDynamic-" + code + "-" + stage
                let screen = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                screen.name = name
                screen.lifetime = .keepAlways
                add(screen)
                let tree = XCTAttachment(string: app.debugDescription)
                tree.name = name + "-tree"
                tree.lifetime = .keepAlways
                add(tree)
            }
            let more = app.buttons["angleDynamic.more"]
            func close() {
                app.buttons["angleDynamic.dismissMenu"].coordinate(withNormalizedOffset: .init(dx: 0.1, dy: 0.5)).tap()
                XCTAssertTrue(app.buttons["angleDynamic.dismissMenu"].waitForNonExistence(timeout: 8))
            }
            XCTAssertTrue(more.waitForExistence(timeout: 45))
            let page = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", title)).firstMatch
            XCTAssertTrue(page.waitForExistence(timeout: 10))
            let guidance = element("status")
            XCTAssertTrue(guidance.waitForExistence(timeout: 10))
            XCTAssertEqual(guidance.label, hint)
            let metrics = element("metrics")
            XCTAssertTrue(metrics.waitForExistence(timeout: 10))
            let initial = metrics.label
            XCTAssertTrue(initial.contains(cut))
            for unit in ["°", "mm", "%"] { XCTAssertTrue(initial.contains(unit)) }
            let numbers = initial.matches(of: #/[0-9]+(?:\.[0-9]+)?(?:°|mm|%)?/#).map { String($0.output) }
            XCTAssertGreaterThanOrEqual(numbers.count, 4)
            if let initialNumbers { XCTAssertEqual(numbers, initialNumbers) } else { initialNumbers = numbers }
            evidence("table")
            more.tap()
            let aimRow = menuItem("aimPipe", in: app)
            XCTAssertEqual(aimRow.label, aim)
            aimRow.tap()
            XCTAssertEqual(menuItem("potPipe", in: app).label, pot)
            evidence("display")
            close()
            XCTAssertEqual(metrics.label, initial)
            let layout = try XCTUnwrap(element("layoutState").value as? String)
            XCTAssertTrue(layout.contains("aimPipe=true potPipe=false"))
            more.tap()
            let toggle = menuItem("multipleTargets", in: app)
            XCTAssertEqual(toggle.label, multiple)
            XCTAssertEqual(toggle.value as? String, no)
            toggle.tap()
            XCTAssertEqual(toggle.value as? String, yes)
            evidence("multiple-menu")
            close()
            XCTAssertTrue((element("multiTargetState").value as? String)?.contains("enabled=true selected=_8") == true)
            XCTAssertEqual(element("layoutState").value as? String, layout)
            evidence("multiple-table")
            more.tap()
            menuItem("multipleTargets", in: app).tap()
            close()
            XCTAssertEqual(metrics.label, initial)
            XCTAssertEqual(guidance.label, hint)
        }
    }
}
