import XCTest

final class PocketLeatherFlowUITests: XCTestCase {
    func testThreeAccuracyPocketTiming() throws {
        for (route, prefix, title) in [("mergeAngle", "angleTraining", "角度"),
                                        ("mergeAim", "aimPointTraining", "瞄准点"),
                                        ("mergeAccuracy", "accuracy", "准度")] {
            let app = launch(["-pocketSelection.probe", "-freeLayout.ephemeral", "-pro.route=" + route])
            defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
            app.maximizeTrainingTestWindow()
            let start = app.buttons[prefix + ".start"]
            retryReady(start); start.tap()
            for dimension in ["2D", "3D"] {
                app.selectTrainingView(dimension + title)
                let scene = app.descendants(matching: .any).matching(NSPredicate(format: "identifier IN %@",
                    ["table.scene", "aimPointTraining.scene", "angleTraining.scene"])).firstMatch
                XCTAssertTrue(scene.waitForExistence(timeout: 30))
                // Observe after the old three-second selection interval has elapsed.
                Thread.sleep(forTimeInterval: 4)
                let data = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(scene.value as? String).utf8)) as? [String: Any])
                let pockets = try XCTUnwrap(data["pockets"] as? [[String: Any]])
                XCTAssertEqual(pockets.count, 6)
                XCTAssertEqual(pockets.filter { ($0["style"] as? Int) == 6 }.count, 1)
                XCTAssertTrue(pockets.allSatisfy { ($0["pending"] as? Bool) == false })
                let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                a.name = prefix + "-" + dimension + "-after-four-seconds"; a.lifetime = .keepAlways; add(a)
                XCUIDevice.shared.press(.home)
                app.activate()
                // The scene is a read-only accessibility probe, not a tappable control.
                XCTAssertTrue(scene.waitForExistence(timeout: 30))
                let restored = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(try XCTUnwrap(scene.value as? String).utf8)) as? [String: Any])
                let restoredPockets = try XCTUnwrap(restored["pockets"] as? [[String: Any]])
                XCTAssertEqual(restoredPockets.filter { ($0["style"] as? Int) == 6 }.first?["index"] as? Int,
                               pockets.filter { ($0["style"] as? Int) == 6 }.first?["index"] as? Int)
                if dimension == "3D" {
                    let eye = app.buttons["shotCamera.temporaryTopDown"]
                    retryReady(eye); eye.tap()
                    XCTAssertEqual(eye.value as? String, "已选中")
                    let overhead = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                    overhead.name = prefix + "-temporary-top-down"; overhead.lifetime = .keepAlways; add(overhead)
                    eye.tap()
                }
            }
        }
    }

    func testRetryPocketAim() throws { try exerciseRetryPocket(title: "瞄准点练习", prefix: "aimPointTraining", action: "submit") }
    func testRetryPocketAccuracy() throws { try exerciseRetryPocket(title: "准度练习", prefix: "accuracy", action: "strike") }
    func testRetryPocketSeparation() throws { try exerciseRetryPocket(title: "分离角练习", prefix: "separation", action: "strike") }

    func testRetryPocketComposer() throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch(["-pocketSelection.probe", "-freeLayout.ephemeral", "-dailyInteraction.sharedPage=composer"])
        defer { app.terminate() }
        for dimension in ["2D", "3D"] {
            let more = app.buttons["freeplay.moreMenu"]
            retryReady(more); more.tap()
            let camera = app.buttons["freeplay.cameraMode"]
            XCTAssertTrue(camera.waitForExistence(timeout: 20))
            if camera.value as? String != dimension { camera.tap() }
            XCTAssertEqual(camera.value as? String, dimension)
            app.buttons["关闭菜单"].firstMatch.coordinate(withNormalizedOffset: .init(dx: 0.03, dy: 0.7)).tap()
            let strike = app.buttons["dailyClearance.strike"]
            retryReady(strike); retryWaitDark(app)
            let target = try XCTUnwrap(try retryPocketState(app).first { ($0["style"] as? Int) == 1 }?["index"] as? Int)
            strike.tap()
            let retry = app.buttons["dailyClearance.undo"]
            retryReady(retry); retryWaitDark(app)
            retryCapture("composer-" + dimension + "-before-retry")
            retry.tap()
            let after = try retryPocketState(app)
            retryCapture("composer-" + dimension + "-after-retry")
            XCTAssertEqual(after.first { ($0["index"] as? Int) == target }?["yellow"] as? Double, 1)
            XCTAssertEqual(after.filter { ($0["yellow"] as? Double ?? 0) > 0 }.count, 1)
            retryWaitDark(app)
            retryCapture("composer-" + dimension + "-expired")
        }
    }

    private func exerciseRetryPocket(title: String, prefix: String, action: String) throws {
        defer { XCUIDevice.shared.orientation = .portrait }
        for dimension in ["2D", "3D"] {
            let persistent = prefix != "separation"
            let selectedStyle = persistent ? 6 : 1
            let app = launch(["-pocketSelection.probe", "-freeLayout.ephemeral", "-separation.fixedSeed"])
            defer { app.terminate() }
            open(title, in: app)
            let start = app.buttons[prefix + ".start"]
            XCTAssertTrue(start.waitForExistence(timeout: 20)); start.tap()
            app.selectTrainingView(dimension + (prefix == "aimPointTraining" ? "瞄准点" : prefix == "accuracy" ? "准度" : "分离角"))
            let submit = app.buttons[prefix + "." + action]
            retryReady(submit)
            let initial = try retryPocketState(app)
            let target = try XCTUnwrap(initial.first { ($0["style"] as? Int) == selectedStyle }?["index"] as? Int)
            retryWaitDark(app)
            submit.tap()
            let retry = app.buttons[prefix + ".retry"]
            retryReady(retry)
            retryWaitDark(app)
            retryCapture(prefix + "-" + dimension + "-before-retry")
            retry.tap()
            let after = try retryPocketState(app)
            retryCapture(prefix + "-" + dimension + "-after-retry")
            let active = try XCTUnwrap(after.first { ($0["index"] as? Int) == target })
            XCTAssertEqual(active["style"] as? Int, selectedStyle)
            XCTAssertEqual(active["yellow"] as? Double, persistent ? 0 : 1, "Constant targets do not restart a pulse on retry")
            XCTAssertEqual(after.filter { ($0["yellow"] as? Double ?? 0) > 0 }.count, persistent ? 0 : 1)
            retryWaitDark(app)
            if persistent { Thread.sleep(forTimeInterval: 4) }
            retryCapture(prefix + "-" + dimension + "-expired")
            XCTAssertEqual(try retryPocketState(app).first { ($0["style"] as? Int) == selectedStyle }?["index"] as? Int, target)
        }
    }

    private func retryReady(_ element: XCUIElement) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: element)], timeout: 120), .completed)
    }
    private func retryPocketState(_ app: XCUIApplication) throws -> [[String: Any]] {
        let scene = app.descendants(matching: .any).matching(NSPredicate(format: "identifier IN %@", ["table.scene", "aimPointTraining.scene"])).firstMatch
        let value = try XCTUnwrap(scene.value as? String)
        let data = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any])
        return try XCTUnwrap(data["pockets"] as? [[String: Any]])
    }
    private func retryWaitDark(_ app: XCUIApplication) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard let pockets = try? self.retryPocketState(app), pockets.count == 6 else { return false }
            return pockets.allSatisfy { ($0["yellow"] as? Double) == 0 && ($0["pending"] as? Bool) == false }
        }, object: app)], timeout: 15), .completed)
    }
    private func retryCapture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "retry-pocket-" + name; attachment.lifetime = .keepAlways; add(attachment)
    }

    private var trainingTitle = ""
    private var evidence: URL {
        URL(fileURLWithPath: ProcessInfo.processInfo.environment["POCKET_UI_EVIDENCE"] ?? ProcessInfo.processInfo.environment["TEST_RUNNER_POCKET_UI_EVIDENCE"] ?? URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("output/pocket-leather/W4/standard").path)
    }
    private let args=["-v50.inMemoryStore","-v53.authenticatedProfileFixture","-forcePremium"]
    override func setUpWithError() throws { continueAfterFailure=false }
    private func table(_ app: XCUIApplication) -> XCUIElement { app.descendants(matching:.any)["table.scene"].firstMatch }
    private func launch(_ extra: [String]=[]) -> XCUIApplication { XCUIApplication.launchClean(extraArgs:args+extra) }
    private func open(_ title: String, in app: XCUIApplication) {
        app.switchTab(.angle)
        let search=app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout:15));search.tap();search.typeText(XCUIApplication.trainingCardTitle(title))
        trainingTitle = title
        let card = app.buttons[XCUIApplication.trainingCardTitle(title)];XCTAssertTrue(card.waitForExistence(timeout:10));card.tap()
    }
    private func snap(_ app: XCUIApplication,_ name: String, requiresTable: Bool = true) throws {
        try FileManager.default.createDirectory(at:evidence,withIntermediateDirectories:true)
        XCTAssertEqual(app.state,.runningForeground)
        if requiresTable { XCTAssertTrue(table(app).exists) }
        let image=XCUIScreen.main.screenshot()
        try image.pngRepresentation.write(to:evidence.appendingPathComponent(name+".png"))
        try app.debugDescription.write(to:evidence.appendingPathComponent(name+".txt"),atomically:true,encoding:.utf8)
        let attachment=XCTAttachment(screenshot:image);attachment.name=name;attachment.lifetime = .keepAlways;add(attachment)
    }
    private func assertTable(_ app: XCUIApplication) {
        XCTAssertTrue(table(app).waitForExistence(timeout:20),app.debugDescription)
        XCTAssertGreaterThan(table(app).frame.height,100)
    }

    /// 同一真实序列：横竖布局、2D/3D 与镜头转动不得换成另一个物理袋。
    func testAdaptivePocketNames() throws {
        XCUIDevice.shared.orientation = .portrait
        defer { XCUIDevice.shared.orientation = .portrait }
        let app = launch(["-deeplink.tryout=drill_c042"])
        assertTable(app)
        let frame = app.windows.firstMatch.frame
        let pad = min(frame.width, frame.height) > 600
        func expectedMiddle() -> String {
            let frame = app.windows.firstMatch.frame
            return frame.height > frame.width ? "左中袋" : "上中袋"
        }
        func assertGoal() {
            let goal = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "把目标球打进" + expectedMiddle())).firstMatch
            XCTAssertTrue(goal.waitForExistence(timeout: 10), app.debugDescription)
        }
        assertGoal()
        try snap(app, pad ? "names-pad-portrait-2d" : "names-phone-landscape-2d")
        app.buttons["freeplay.moreMenu"].tap()
        let mode = app.buttons["freeplay.cameraMode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 5))
        if mode.value as? String != "3D" { mode.tap() }
        app.buttons["关闭菜单"].tap()
        assertGoal()
        table(app).swipeLeft()
        assertGoal()
        try snap(app, pad ? "names-pad-portrait-3d" : "names-phone-landscape-3d")
        if pad {
            XCUIDevice.shared.orientation = .landscapeLeft
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
                predicate: NSPredicate { _, _ in
                    let frame = app.windows.firstMatch.frame
                    return frame.width > frame.height
                }, object: nil)], timeout: 10), .completed)
            assertGoal()
            try snap(app, "names-pad-landscape-3d")
            app.buttons["freeplay.moreMenu"].tap()
            app.buttons["freeplay.cameraMode"].tap()
            app.buttons["关闭菜单"].tap()
            assertGoal()
            try snap(app, "names-pad-landscape-2d")
        }
        app.terminate()

        let daily = launch(["-deeplink.dailyClearance", "-dailyClearance.resetState", "-dailyClearance.fixture=cueAccessRoom", "-dailyClearance.fixtureSettled"])
        assertTable(daily)
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "value CONTAINS %@", "袋：目标"), object: table(daily))], timeout: 15), .completed)
        let dailyValue = table(daily).value as? String ?? ""
        XCTAssertTrue(dailyValue.contains("袋：目标"), dailyValue)
        XCTAssertFalse(dailyValue.contains("号袋"), dailyValue)
        try snap(daily, pad ? "names-daily-pad" : "names-daily-phone")
        daily.terminate()

        let plan = launch(["-planThree.twoBall"])
        assertTable(plan)
        let firstPocket = plan.buttons["paletteBall__1"]
        XCTAssertTrue(firstPocket.waitForExistence(timeout: 5), plan.debugDescription)
        XCTAssertTrue((firstPocket.value as? String ?? "").contains("当前击打球"))
        let pocketValue = firstPocket.value as? String ?? ""
        XCTAssertTrue(pocketValue.contains("角袋") || pocketValue.contains("中袋"))
        try snap(plan, pad ? "names-plan-pad-menu" : "names-plan-phone-menu")
        firstPocket.tap()
        try snap(plan, pad ? "names-plan-pad-active" : "names-plan-phone-active")
        plan.terminate()
    }

    func testQuizPocketNames() throws {
        for title in ["2D角度", "3D角度"] {
            let app = launch()
            open(title, in: app)
            let start = app.buttons["开始训练"]
            XCTAssertTrue(start.waitForExistence(timeout: 10))
            start.tap(); app.selectTrainingView(trainingTitle)
            let name = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "(左上|右上|左下|右下)角袋|(上|下|左|右)中袋")).firstMatch
            XCTAssertTrue(name.waitForExistence(timeout: 10), app.debugDescription)
            XCTAssertFalse(app.staticTexts["高亮角袋"].exists)
            XCTAssertFalse(app.staticTexts["高亮中袋"].exists)
            try snap(app, "names-quiz-" + title, requiresTable: false)
            app.terminate()
        }
    }

    func testAllSingleTargetAndNeutralRoutes() throws {
        let titles=["自由击球","自由走位","分离角与走位","思路训练","2D 角度训练","3D 角度训练","2D 瞄准点训练","3D 瞄准点训练","角度与瞄准","分离角图谱","加塞吃库图谱","翻袋","颗星解球"]
        for (index,title) in titles.enumerated() {
            let app=launch();open(title,in:app)
            if title.contains("角度训练") {
                let start=app.buttons["开始训练"]
                XCTAssertTrue(start.waitForExistence(timeout:15));start.tap(); app.selectTrainingView(trainingTitle)
            }
            assertTable(app)
            Thread.sleep(forTimeInterval:1)
            if title == "颗星解球" {
                XCTAssertEqual(table(app).value as? String,"未选择目标袋")
            }
            try snap(app,String(format:"route-%02d",index)+"-"+title)
            app.terminate()
        }
    }

    func testDailyAndPlanRoles() throws {
        var app=launch(["-deeplink.dailyClearance","-dailyClearance.resetState","-dailyClearance.fixture=progress","-dailyClearance.fixtureSettled"])
        // Daily clearance now owns a landscape stage; the former portrait HUD
        // is intentionally absent. Verify the current page and both scene modes.
        XCTAssertTrue(app.descendants(matching:.any)["dailyClearance.landscape"].waitForExistence(timeout:20));assertTable(app)
        try snap(app,"daily-selected")
        let mode = app.buttons["freeplay.cameraMode"]
        XCTAssertTrue(mode.exists)
        if mode.value as? String != "3D" { mode.tap() }
        XCTAssertEqual(mode.value as? String, "3D")
        try snap(app,"daily-selected-3d")
        app.terminate()
        app=launch(["-planThree.twoBall"])
        XCTAssertTrue(app.buttons["清空计划"].waitForExistence(timeout:20));assertTable(app)
        XCTAssertTrue((table(app).value as? String ?? "").contains("第1杆目标"))
        XCTAssertTrue((table(app).value as? String ?? "").contains("第2杆目标"))
        try snap(app,"plan-different")
        let second=app.buttons.matching(NSPredicate(format:"label BEGINSWITH %@","第2杆目标袋")).firstMatch
        XCTAssertTrue(second.exists,app.debugDescription);second.tap()
        // Project the CAD corner through the documented rotated orthographic
        // framing, accounting for the actual viewport on phones and tablets.
        let scene=table(app)
        let aspect = scene.frame.width / scene.frame.height
        let scale = max(1.50, 0.7995 * 1.012 / aspect)
        scene.coordinate(withNormalizedOffset:CGVector(dx:0.5 - 0.665 / (2 * scale * aspect),dy:0.5 - 1.30 / (2 * scale))).tap()
        XCTAssertTrue((scene.value as? String ?? "").contains("第1、2杆共同目标"),app.debugDescription)
        try snap(app,"plan-same")
        app.buttons["清空计划"].tap()
        let cleared = scene.value as? String ?? ""
        XCTAssertTrue(cleared.hasPrefix("未选择目标袋"))
        XCTAssertFalse(cleared.contains("①")); XCTAssertFalse(cleared.contains("②"))
        try snap(app,"plan-cleared")
    }

    func testTemporaryYellowRetainsTargetAcross2DAnd3D() throws {
        let app = launch(["-deeplink.tryout=drill_c042"])
        assertTable(app)
        let pocketMode = app.buttons["tryoutMode_进袋"]
        XCTAssertTrue(pocketMode.waitForExistence(timeout: 10)); pocketMode.tap()
        let mode = app.buttons["tryout.cameraMode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 10))
        if mode.value as? String != "2D" { mode.tap() }
        Thread.sleep(forTimeInterval: 3)
        func target() -> String? { (table(app).value as? String)?.components(separatedBy: "，").first }
        let selected = try XCTUnwrap(target())
        XCTAssertTrue(selected.contains("袋：目标"), selected)
        try snap(app, "yellow-pulse-restored-2d")
        if mode.value as? String != "3D" { mode.tap() }
        Thread.sleep(forTimeInterval: 3)
        XCTAssertEqual(target(), selected)
        try snap(app, "yellow-pulse-restored-3d")
        mode.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertEqual(target(), selected)
        try snap(app, "yellow-pulse-returned-2d")
        app.terminate()
    }

    /// The probe only exposes the actual SceneKit projection and material state.
    /// Every choice below goes through a real coordinate tap and the page handler.
    func testNativePocketClickFallbackRecoveryAndPerspective() throws {
        for daily in [false, true] {
            let extra = daily
                ? ["-deeplink.dailyClearance", "-dailyClearance.resetState", "-dailyClearance.fixture=cueAccessRoom", "-dailyClearance.fixtureSettled"]
                : []
            let app = launch(extra + ["-pocketSelection.probe"])
            if !daily { open("自由击球", in: app) }
            assertTable(app)
            let camera = app.buttons["freeplay.cameraMode"]
            XCTAssertTrue(camera.waitForExistence(timeout: 10))
            if camera.value as? String != "2D" { camera.tap() }
            func probe() throws -> [String: Any] {
                let value = try XCTUnwrap(table(app).value as? String)
                return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any])
            }
            func pockets() throws -> [[String: Any]] { try XCTUnwrap(probe()["pockets"] as? [[String: Any]]) }
            func selected() throws -> Int? { try pockets().first { ($0["style"] as? Int) == 1 }?["index"] as? Int }
            func tap(_ index: Int) throws {
                let pocket = try XCTUnwrap(pockets().first { ($0["index"] as? Int) == index })
                let point = try XCTUnwrap(pocket["screen"] as? [NSNumber])
                let viewport = try XCTUnwrap(probe()["viewport"] as? [NSNumber])
                let scene = table(app)
                XCTAssertGreaterThanOrEqual(point[2].doubleValue, 0)
                XCTAssertLessThanOrEqual(point[2].doubleValue, 1)
                // SceneKit local points must be normalised before XCUI maps them
                // into a scaled iPad window's accessibility rectangle.
                scene.coordinate(withNormalizedOffset: CGVector(
                    dx: point[0].doubleValue / viewport[0].doubleValue,
                    dy: point[1].doubleValue / viewport[1].doubleValue)).tap()
            }
            let valid = try XCTUnwrap(selected())
            try snap(app, daily ? "ux-daily-initial" : "ux-freeplay-initial")
            var unavailable: Int?
            for index in 0..<6 where index != valid {
                try tap(index)
                if try selected() == nil { unavailable = index; break }
            }
            XCTAssertNotNil(unavailable, "The initial layout has backwards pockets")
            if daily {
                let hud = app.descendants(matching: .any)["dailyClearance.landscape"].firstMatch
                XCTAssertTrue((hud.value as? String ?? "").contains("自由模式"), app.debugDescription)
                XCTAssertFalse(app.staticTexts["dailyClearance.aimSelection"].exists)
            } else {
                XCTAssertTrue(app.staticTexts["navStatus.subtitle"].label.contains("自由"), app.debugDescription)
            }
            try snap(app, daily ? "ux-daily-unavailable-free" : "ux-freeplay-unavailable-free")
            try tap(valid)
            XCTAssertEqual(try selected(), valid)
            try tap(valid) // Same pocket is a new acknowledgement, retaining intent.
            Thread.sleep(forTimeInterval: 2)
            XCTAssertEqual(try selected(), valid)
            XCTAssertTrue(try pockets().allSatisfy { ($0["yellow"] as? Double) == 0 && ($0["pending"] as? Bool) == false })
            try snap(app, daily ? "ux-daily-restored-2d" : "ux-freeplay-restored-2d")
            camera.tap()
            XCTAssertEqual(camera.value as? String, "3D")
            Thread.sleep(forTimeInterval: 2)
            XCTAssertEqual(try selected(), valid)
            XCTAssertTrue(try pockets().allSatisfy { ($0["pending"] as? Bool) == false })
            try snap(app, daily ? "ux-daily-retained-3d" : "ux-freeplay-retained-3d")
            app.terminate()
        }
    }

    func testSavePhotoFormationStaysOnConfirmPage() throws {
        let app = launch(["-extract.confirmDemo", "-pro.route=photo"])
        let use = app.buttons["使用球形"]
        XCTAssertTrue(use.waitForExistence(timeout: 15))
        use.tap()
        app.buttons["保存为自定义球形"].tap()
        let prompt = app.alerts["保存为自定义球形"]
        XCTAssertFalse(prompt.buttons["保存"].isEnabled)
        prompt.buttons["取消"].tap()
        use.tap()
        app.buttons["保存为自定义球形"].tap()
        let name = "Photo-" + UUID().uuidString.prefix(8)
        prompt.textFields.firstMatch.tap()
        prompt.textFields.firstMatch.typeText(name)
        prompt.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts["已保存到自定义球形"].waitForExistence(timeout: 5))
        XCTAssertTrue(use.isHittable)
        open("自定义球形", in: launch())
        let row = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "formation.template.", name)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertTrue(row.label.contains("1颗目标球"))
        app.buttons[name + "，模板操作"].tap()
        app.buttons["删除"].tap()
        let confirmation = app.alerts["删除这个模板？"]
        XCTAssertTrue(confirmation.waitForExistence(timeout: 5))
        let confirmDelete = confirmation.buttons["删除模板"]
        var previousFrame = CGRect.null
        let readyToDelete = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            guard confirmDelete.exists, confirmDelete.isEnabled, confirmDelete.isHittable else { return false }
            let frame = confirmDelete.frame
            defer { previousFrame = frame }
            return !frame.isEmpty && frame == previousFrame
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [readyToDelete], timeout: 5), .completed)
        retryCapture("v79-photo-delete-confirm-ready")
        confirmDelete.tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: confirmation)
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 5), .completed)
        let removed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: row)
        XCTAssertEqual(XCTWaiter.wait(for: [removed], timeout: 5), .completed)
        retryCapture("v79-photo-delete-removed")
        // Verify the saved template was removed persistently, after the alert/list transition.
        open("自定义球形", in: launch())
        XCTAssertFalse(row.exists)
    }

    func testExternalFormationDestinations() throws {
        for (index,title) in ["分离角与走位","走位求解","打一走二想三"].enumerated() {
            let app=launch(["-extract.confirmDemo"]);open("拍照建球形",in:app)
            let send=app.buttons["使用球形"];XCTAssertTrue(send.waitForExistence(timeout:20));send.tap()
            let action=app.buttons[title];XCTAssertTrue(action.waitForExistence(timeout:5));action.tap()
            assertTable(app)
            let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            attachment.name = "external-\(index)-\(title)"
            attachment.lifetime = .keepAlways
            add(attachment)
            app.terminate()
        }
    }

    func testTryoutAndSequenceModes() throws {
        let app=launch(["-deeplink.tryout=drill_c042"])
        let sequence=app.buttons["tryoutMode_序列"]
        XCTAssertTrue(sequence.waitForExistence(timeout:20));assertTable(app)
        try snap(app,"tryout-sequence")
        let free=app.buttons["tryoutMode_自由"];XCTAssertTrue(free.exists);free.tap()
        XCTAssertEqual(table(app).value as? String,"未选择目标袋")
        try snap(app,"tryout-free")
        let pocket=app.buttons["tryoutMode_进袋"];XCTAssertTrue(pocket.exists);pocket.tap()
        XCTAssertNotEqual(table(app).value as? String,"未选择目标袋")
        try snap(app,"tryout-pocket")
        sequence.tap();try snap(app,"tryout-sequence-restored")
    }

    func testDrillDetailAndTryoutEntry() throws {
        let app=launch(["-deeplink.drillDetail=drill_c001","-v54.forceLight"])
        let entry=app.buttons["bottomTryoutButton"]
        XCTAssertTrue(entry.waitForExistence(timeout:20))
        XCTAssertTrue(app.buttons["drillPlayButton"].exists)
        try snap(app,"drill-detail-neutral",requiresTable:false)
        entry.tap()
        assertTable(app)
        try snap(app,"drill-detail-tryout")
    }

    func testBatchAuthoringWithoutSaving() throws {
        let app=launch();open("批量出片台",in:app)
        let row=app.buttons.matching(NSPredicate(format:"label CONTAINS %@","drill_c065")).firstMatch
        for _ in 0..<18 { if row.exists && row.isHittable { break };app.swipeUp() }
        XCTAssertTrue(row.exists && row.isHittable);row.tap()
        let plus=app.staticTexts["+ 新增球形"];XCTAssertTrue(plus.waitForExistence(timeout:8));plus.tap()
        let empty=app.buttons["空台面（仅母球）"];XCTAssertTrue(empty.waitForExistence(timeout:5));empty.tap()
        assertTable(app);XCTAssertTrue((table(app).value as? String ?? "").hasPrefix("未选择目标袋"))
        try snap(app,"batch-empty")
        // Do not press any save/export control: production content is outside this test.
    }
}


final class Shared3DBallDragUITests: XCTestCase {
    private struct Probe: Decodable {
        struct Ball: Decodable { let key: String; let screen: [Double]; let world: [Double]; let draggable: Bool }
        let balls: [Ball]
        let camera: [Double]
    }
    private func probe(_ table: XCUIElement) throws -> Probe {
        try JSONDecoder().decode(Probe.self, from: Data(try XCTUnwrap(table.value as? String).utf8))
    }
    private func capture(_ name: String) throws {
        let shot = XCUIScreen.main.screenshot()
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("output/3d-drag-20260915/" + (ProcessInfo.processInfo.environment["DRAG_PHASE"] ?? "after"))
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try shot.pngRepresentation.write(to: directory.appendingPathComponent(name + ".png"))
        try XCUIApplication().debugDescription.write(to: directory.appendingPathComponent(name + ".txt"), atomically: true, encoding: .utf8)
        let table = XCUIApplication().descendants(matching: .any)["table.scene"].firstMatch
        if let value = table.value as? String {
            try value.write(to: directory.appendingPathComponent(name + ".json"), atomically: true, encoding: .utf8)
        }
        let attachment = XCTAttachment(screenshot: shot); attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func runRoute(_ title: String, prefix: String, extra: [String] = [], selectFreeMode: Bool = false, verifyTargetAndCamera: Bool = false) throws {
        continueAfterFailure = false
        let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-v53.authenticatedProfileFixture", "-forcePremium", "-3dDrag.probe"] + extra)
        if extra.isEmpty {
            app.switchTab(.angle)
            let search = app.textFields["librarySearchField"]
            XCTAssertTrue(search.waitForExistence(timeout: 15)); search.tap(); search.typeText(title)
            let card = app.buttons[title]; XCTAssertTrue(card.waitForExistence(timeout: 10)); card.tap()
        }
        let capturePrefix = title == "每日清台" ? "daily" : prefix
        let table = app.descendants(matching: .any)["table.scene"].firstMatch
        XCTAssertTrue(table.waitForExistence(timeout: 20))
        if selectFreeMode { app.buttons["tryoutMode_自由"].tap() }
        let mode = app.buttons[prefix + ".cameraMode"]
        XCTAssertTrue(mode.waitForExistence(timeout: 10))
        if mode.value as? String != "3D" { mode.tap() }
        XCTAssertEqual(mode.value as? String, "3D")
        Thread.sleep(forTimeInterval: 2)
        let before = try probe(table)
        let ball = try XCTUnwrap(before.balls.first { $0.key == "cueBall" && $0.screen[2] >= 0 && $0.screen[2] <= 1 }
            ?? before.balls.first { $0.draggable })
        try capture(capturePrefix + "-before-drag")
        let origin = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: table.frame.minX, dy: table.frame.minY))
        let start = origin.withOffset(CGVector(dx: ball.screen[0], dy: ball.screen[1]))
        let direction = ball.screen[0] > table.frame.width / 2 ? -1.0 : 1.0
        start.press(forDuration: 0.15, thenDragTo: origin.withOffset(CGVector(dx: ball.screen[0] + 110 * direction, dy: ball.screen[1])))
        Thread.sleep(forTimeInterval: 1)
        let after = try probe(table)
        try capture(capturePrefix + "-after-drag")
        let moved = try XCTUnwrap(after.balls.first { $0.key == ball.key })
        XCTAssertGreaterThan(hypot(moved.world[0] - ball.world[0], moved.world[2] - ball.world[2]), 0.005)
        XCTAssertEqual(moved.world[1], ball.world[1], accuracy: 0.0001)
        for (a,b) in zip(before.camera, after.camera) { XCTAssertEqual(a,b,accuracy: 0.0001, "Dragging a ball must not move the camera") }
        mode.tap(); XCTAssertEqual(mode.value as? String, "2D")
        Thread.sleep(forTimeInterval: 1)
        let returned = try XCTUnwrap(try probe(table).balls.first { $0.key == ball.key })
        for (a,b) in zip(moved.world, returned.world) { XCTAssertEqual(a,b,accuracy: 0.0001) }
        try capture(capturePrefix + "-2d-retained")
        if verifyTargetAndCamera {
            let topDown = try probe(table)
            let cue = try XCTUnwrap(topDown.balls.first { $0.key == ball.key })
            let topOrigin = table.coordinate(withNormalizedOffset: .zero)
            topOrigin.withOffset(CGVector(dx: cue.screen[0], dy: cue.screen[1]))
                .press(forDuration: 0.15, thenDragTo: topOrigin.withOffset(CGVector(dx: cue.screen[0] - 110, dy: cue.screen[1])))
            Thread.sleep(forTimeInterval: 1)
            let topMoved = try XCTUnwrap(try probe(table).balls.first { $0.key == cue.key })
            XCTAssertGreaterThan(hypot(topMoved.world[0] - cue.world[0], topMoved.world[2] - cue.world[2]), 0.005)
            try capture(capturePrefix + "-2d-drag")
            mode.tap()
            Thread.sleep(forTimeInterval: 2)
            let targetBefore = try probe(table)
            let target = try XCTUnwrap(targetBefore.balls.first { $0.key != "cueBall" && $0.draggable })
            let targetOrigin = table.coordinate(withNormalizedOffset: .zero)
            targetOrigin.withOffset(CGVector(dx: target.screen[0], dy: target.screen[1]))
                .press(forDuration: 0.15, thenDragTo: targetOrigin.withOffset(CGVector(dx: target.screen[0] - 110, dy: target.screen[1])))
            Thread.sleep(forTimeInterval: 1)
            var targetAfter = try probe(table)
            let movedTarget = try XCTUnwrap(targetAfter.balls.first { $0.key == target.key })
            XCTAssertGreaterThan(hypot(movedTarget.world[0] - target.world[0], movedTarget.world[2] - target.world[2]), 0.005)
            for (a,b) in zip(targetBefore.camera, targetAfter.camera) { XCTAssertEqual(a,b,accuracy: 0.0001) }
            try capture(capturePrefix + "-target-drag")
            // Re-grab outside the visible ball, inside the shared 48pt allowance.
            targetOrigin.withOffset(CGVector(dx: movedTarget.screen[0], dy: movedTarget.screen[1] + 30))
                .press(forDuration: 0.15, thenDragTo: targetOrigin.withOffset(CGVector(dx: movedTarget.screen[0] + 110, dy: movedTarget.screen[1] + 30)))
            Thread.sleep(forTimeInterval: 1)
            let nearbyAfter = try probe(table)
            let nearbyTarget = try XCTUnwrap(nearbyAfter.balls.first { $0.key == target.key })
            XCTAssertGreaterThan(hypot(nearbyTarget.world[0] - movedTarget.world[0], nearbyTarget.world[2] - movedTarget.world[2]), 0.005)
            for (a,b) in zip(targetAfter.camera, nearbyAfter.camera) { XCTAssertEqual(a,b,accuracy: 0.0001) }
            targetAfter = nearbyAfter
            try capture(capturePrefix + "-target-nearby-drag")
            table.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.15))
                .press(forDuration: 0.15, thenDragTo: table.coordinate(withNormalizedOffset: CGVector(dx: 0.65, dy: 0.15)))
            Thread.sleep(forTimeInterval: 1)
            let rotated = try probe(table)
            XCTAssertTrue(zip(targetAfter.camera, rotated.camera).contains { abs($0 - $1) > 0.001 })
            for ball in targetAfter.balls {
                let afterRotation = try XCTUnwrap(rotated.balls.first { $0.key == ball.key })
                for (a,b) in zip(ball.world, afterRotation.world) { XCTAssertEqual(a,b,accuracy: 0.0001) }
            }
            try capture(capturePrefix + "-camera-orbit")
        }
        app.terminate()
    }
    func testAngle() throws { try runRoute("角度与瞄准", prefix: "angleDynamic") }
    func testTargetDragAndEmptySpaceCamera() throws { try runRoute("角度与瞄准", prefix: "angleDynamic", verifyTargetAndCamera: true) }
    func testTryoutFree() throws { try runRoute("试打", prefix: "tryout", extra: ["-deeplink.tryout=drill_c042"], selectFreeMode: true) }
    func testDaily() throws { try runRoute("每日清台", prefix: "freeplay", extra: ["-deeplink.dailyClearance", "-dailyClearance.resetState", "-dailyClearance.fixture=progress", "-dailyClearance.fixtureSettled"]) }
    func testTryoutSequenceStaysReadOnly() throws {
        continueAfterFailure = false
        let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-v53.authenticatedProfileFixture", "-forcePremium", "-3dDrag.probe", "-deeplink.tryout=drill_c042"])
        let table = app.descendants(matching: .any)["table.scene"].firstMatch
        XCTAssertTrue(table.waitForExistence(timeout: 20))
        let mode = app.buttons["tryout.cameraMode"]; XCTAssertTrue(mode.waitForExistence(timeout: 10))
        if mode.value as? String != "3D" { mode.tap() }
        Thread.sleep(forTimeInterval: 2)
        let before = try probe(table)
        XCTAssertFalse(before.balls.isEmpty)
        XCTAssertTrue(before.balls.allSatisfy { !$0.draggable })
        let ball = try XCTUnwrap(before.balls.first { $0.key == "cueBall" })
        let origin = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: table.frame.minX, dy: table.frame.minY))
        origin.withOffset(CGVector(dx: ball.screen[0], dy: ball.screen[1]))
            .press(forDuration: 0.15, thenDragTo: origin.withOffset(CGVector(dx: ball.screen[0] + 110, dy: ball.screen[1])))
        let after = try probe(table)
        for ball in before.balls {
            let retained = try XCTUnwrap(after.balls.first { $0.key == ball.key })
            for (a,b) in zip(ball.world, retained.world) { XCTAssertEqual(a,b,accuracy: 0.0001) }
        }
        try capture("tryout-sequence-readonly")
        app.terminate()
    }
    func testSeparation() throws { try runRoute("分离角图谱", prefix: "separationAngleAtlas") }
    func testCushion() throws { try runRoute("加塞吃库图谱", prefix: "cushionEnglishAtlas") }
    func testFreePlay() throws { try runRoute("自由击球", prefix: "freeplay") }
    func testComposer() throws { try runRoute("自由走位", prefix: "composer") }
    func testShotSimulation() throws { try runRoute("分离角与走位", prefix: "shotSimulation") }
    func testSilu() throws { try runRoute("思路训练", prefix: "silu") }
    func testPlanThree() throws { try runRoute("打一走二想三", prefix: "planthree", extra: ["-planThree.twoBall"]) }

    func testBank() throws { try runRoute("翻袋", prefix: "bankshot") }
    func testDiamond() throws { try runRoute("颗星解球", prefix: "reflection") }
}
