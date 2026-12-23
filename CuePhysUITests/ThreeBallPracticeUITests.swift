import XCTest

final class ThreeBallPracticeUITests: XCTestCase {
    private var app: XCUIApplication!
    private var requestedView = "2D三球走位"
    override func setUp() { continueAfterFailure = false }
    private func node(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func ready(_ e: XCUIElement, timeout: TimeInterval = 100) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: e)], timeout: timeout), .completed, e.debugDescription)
    }
    private func probe() throws -> [String: Any] {
        let text = try XCTUnwrap(node("threeBall.probe").value as? String)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
    }
    private func phase(_ value: String) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            (try? self.probe()["phase"] as? String) == value
        }, object: nil)], timeout: 120), .completed)
    }
    private func capture(_ label: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = label; a.lifetime = .keepAlways; add(a)
    }
    private func revealEntry(_ entry: XCUIElement) {
        for _ in 0..<8 {
            let window = app.windows.firstMatch.frame
            let top = app.navigationBars.firstMatch.exists ? app.navigationBars.firstMatch.frame.maxY : window.minY
            let bottom = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame.minY : window.maxY
            if entry.exists, entry.isHittable, entry.frame.midY > top, entry.frame.midY < bottom { return }
            let height = window.height
            let target = (top + bottom) / 2
            let delta = entry.exists ? target - entry.frame.midY : -height / 4
            let bounded = min(height / 4, max(-height / 4, delta))
            print("THREE_ENTRY_REVEAL", entry.frame, "window", window, "delta", bounded)
            let start = app.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
            start.press(forDuration: 0.1, thenDragTo: start.withOffset(.init(dx: 0, dy: bounded)))
        }
    }
    private func open(_ is3D: Bool, animated: Bool = false, largeText: Bool = false, cameraAudit: Bool = false) throws {
        requestedView = (is3D ? "3D" : "2D") + "三球走位"
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-freeLayout.ephemeral", "-forcePremium",
            "-threeBall.probe", "-threeBall.fixedSeed", "-3dDrag.probe", "-AppleInterfaceStyle", is3D ? "Dark" : "Light"]
            + (largeText ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []) + (is3D && !cameraAudit ? ["-pro.route=mergeThree3D"] : []) + (cameraAudit ? ["-v63.cameraDiagnostics", "-v67.cameraBaseline"] : []))
        if !is3D || cameraAudit {
        app.switchTab(.angle); app.buttons["angleHomeTab_走位"].tap()
        let entry = app.buttons["三球走位"]
        revealEntry(entry)
        ready(entry); entry.tap()
        }
        ready(app.buttons["threeBall.start"])
        XCTAssertFalse(app.switches["training.verticalSpin"].exists)
        XCTAssertFalse(app.segmentedControls["twoBall.mode"].exists)
        // Three-ball always plays the stroke; the removed demonstration controls
        // must remain absent even at the bottom of the form.
        for _ in 0..<8 where !app.buttons["training.resetDefaults"].isHittable { app.swipeUp() }
        ready(app.buttons["training.resetDefaults"])
        XCTAssertFalse(app.switches["separation.playsStroke"].exists)
        XCTAssertFalse(app.switches["separation.showsReference"].exists)
        capture("threeBall-settings-\(is3D)")
        app.buttons["threeBall.start"].tap(); phase("aiming")
        app.waitForTrainingControlFrame(app.buttons["threeBall.strike"])
        ready(app.buttons["threeBall.strike"])
        app.selectTrainingView(requestedView)
        XCTAssertFalse(node("threeBall.question").exists)
        let initial = try probe()
        let firstNumber = try XCTUnwrap(initial["ballNumber"] as? Int)
        let secondNumber = try XCTUnwrap(initial["nextBallNumber"] as? Int)
        XCTAssertNotEqual(firstNumber, secondNumber)
        XCTAssertTrue((1...7).contains(firstNumber) || (9...15).contains(firstNumber))
        XCTAssertTrue((1...7).contains(secondNumber) || (9...15).contains(secondNumber))
        XCTAssertEqual(firstNumber > 8, secondNumber > 8)
        XCTAssertEqual(initial["thirdBallNumber"] as? Int, 8)
        XCTAssertEqual(initial["bankCount"] as? Int, 111025)
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "paletteBall_")).count, 3)
        XCTAssertEqual(node("paletteBall__\(firstNumber)").value as? String, "当前击打球")
        XCTAssertEqual(node("paletteBall__\(secondNumber)").value as? String, "下一颗目标球")
        let expectedView = is3D ? "3D" : "2D"
        if (try probe()["view"] as? String) != expectedView {
            app.buttons["threeBall.more"].tap()
            let mode = node("threeBall.cameraMode"); ready(mode); mode.tap()
            node("threeBall.dismissMenu").tap()
        }
        XCTAssertEqual(try probe()["view"] as? String, expectedView)
        // TP17 uses the shared temporary overhead control inside selectPocket.
        if is3D { ready(app.buttons["shotCamera.temporaryTopDown"]) }
        capture("threeBall-await-pocket-\(is3D)")
    }
    private func selectPocket(_ index: Int) throws {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            (try? self.probe()["cameraBusy"] as? Bool) == false
        }, object: nil)], timeout: 20), .completed)
        let overview = app.buttons["shotCamera.temporaryTopDown"]
        let usesTemporaryView = overview.exists
        if usesTemporaryView { ready(overview); overview.tap() }
        let table = node("table.scene"); ready(table)
        let json = try XCTUnwrap(table.value as? String)
        let state = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let pockets = try XCTUnwrap(state["pockets"] as? [[String: Any]])
        let pocket = try XCTUnwrap(pockets.first { ($0["index"] as? Int) == index })
        let point = try XCTUnwrap(pocket["screen"] as? [Double])
        table.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: point[0], dy: point[1])).tap()
        if usesTemporaryView {
            XCTAssertFalse(app.buttons["threeBall.strike"].isEnabled)
            capture("threeBall-temporary-pocket-\(index)")
            overview.tap()
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                (try? self.probe()["cameraBusy"] as? Bool) == false
            }, object: nil)], timeout: 20), .completed)
        }
    }
    func testV79FirstPersonOrdinaryShotReturnsThirdPerson() throws {
        try open(true, animated: true, cameraAudit: true); try selectPocket(1)
        try v79VerifyOrdinaryShot(in: app, page: "threeBall", strike: {
            self.ready(self.app.buttons["threeBall.strike"]); self.app.buttons["threeBall.strike"].tap()
        }, settled: {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let p = try? self.probe() else { return false }
                return p["phase"] as? String == "result" || (p["stage"] as? Int == 1 && p["phase"] as? String == "aiming")
            }, object: nil)], timeout: 120), .completed)
        })
    }
    func testV79BothStagesReturnThirdPersonWithoutChangingFirstAnswer() throws {
        try open(true, cameraAudit: true); try selectPocket(5)
        try v79VerifyOrdinaryShot(in: app, page: "threeBall-firstStage", strike: {
            self.ready(self.app.buttons["threeBall.strike"]); self.app.buttons["threeBall.strike"].tap()
        }, settled: {
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard let state = try? self.probe() else { return false }
                return state["stage"] as? Int == 1 && state["phase"] as? String == "aiming"
            }, object: nil)], timeout: 120), .completed)
        })
        let first = try probe()
        XCTAssertEqual(first["attempts"] as? Int, 1)
        try selectPocket(1)
        try v79VerifyOrdinaryShot(in: app, page: "threeBall-secondStage", strike: {
            self.ready(self.app.buttons["threeBall.strike"]); self.app.buttons["threeBall.strike"].tap()
        }, settled: { self.phase("result") })
        let last = try probe()
        XCTAssertEqual(last["stage"] as? Int, 1)
        XCTAssertEqual(last["attempts"] as? Int, 2)
        XCTAssertEqual(last["firstScore"] as? Double, first["firstScore"] as? Double)
        XCTAssertEqual(last["quota"] as? Int, first["quota"] as? Int)
        XCTAssertEqual(last["ballNumber"] as? Int, first["ballNumber"] as? Int)
    }

    func testV79TemporaryPlanPocketFramesCurrentShot() throws {
        try open(true, cameraAudit: true)
        ready(app.buttons["shotCamera.firstPerson"]); app.buttons["shotCamera.firstPerson"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "firstPerson"
        }, object: nil)], timeout: 10), .completed)
        capture("v79-threeBall-plan-before")
        let before = try probe()
        try selectPocket(1)
        _ = XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? self.v79CameraState(in: self.app)["playerView"] as? String) == "thirdPerson"
        }, object: nil)], timeout: 5)
        capture("v79-threeBall-plan-pocket-submitted")
        let camera = try v79CameraState(in: app)
        try attachV79CameraState(camera, name: "threeBall-v79-plan-camera")
        XCTAssertEqual(camera["playerView"] as? String, "thirdPerson")
        XCTAssertEqual(try probe()["ballNumber"] as? Int, before["ballNumber"] as? Int)
        XCTAssertEqual(try probe()["stage"] as? Int, before["stage"] as? Int)
    }

    func testGeometryReference2D() throws { try geometryReference(false) }
    func testGeometryReference3D() throws { try geometryReference(true) }
    private func geometryReference(_ is3D: Bool) throws {
        try open(is3D)
        try selectPocket(1)
        func geometry() throws -> [String: Any] { try XCTUnwrap(probe()["geometry"] as? [String: Any]) }
        let menu = app.buttons["threeBall.geometry"]; ready(menu); menu.tap()
        let option = app.buttons["threeBall.geometry.2"]; ready(option); option.tap()
        let first = try XCTUnwrap(geometry()["first"] as? [Double])
        XCTAssertEqual(try geometry()["visible"] as? Bool, true)
        capture("threeBall-geometry-\(is3D)")
        app.buttons["threeBall.strike"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
            guard let s = try? self.probe() else { return false }
            return s["phase"] as? String == "result" || s["stage"] as? Int == 1
        }, object: nil)], timeout: 60), .completed)
        XCTAssertEqual(try geometry()["visible"] as? Bool, false)
        if try probe()["stage"] as? Int == 1 { XCTAssertEqual(try geometry()["count"] as? Int, 0) }
        let retry = app.buttons["threeBall.retry"]; ready(retry); retry.tap(); phase("aiming")
        XCTAssertEqual(try geometry()["visible"] as? Bool, true)
        XCTAssertEqual(try geometry()["first"] as? [Double], first)
        capture("threeBall-geometry-restored-\(is3D)")
        app.terminate()
    }

    func test2DTwoStagePlanning() throws { try exercise(false) }
    func test3DTwoStagePlanning() throws { try exercise(true) }
    func test2DUnplayableContinuationNoticeAndRetry() throws { try unplayableContinuation(false) }
    func test3DUnplayableContinuationNoticeAndRetry() throws { try unplayableContinuation(true) }
    private func unplayableContinuation(_ is3D: Bool) throws {
        try open(is3D)
        let initial = try probe()
        var found = false
        for pocket in 0..<6 {
            try selectPocket(pocket)
            app.buttons["threeBall.strike"].tap()
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
                guard let state = try? self.probe() else { return false }
                return state["phase"] as? String == "result" || state["stage"] as? Int == 1
            }, object: nil)], timeout: 60), .completed)
            XCTAssertFalse(app.alerts.firstMatch.exists)
            if try probe()["phase"] as? String == "result" {
                found = true
                let notice = node("threeBall.result")
                XCTAssertTrue(notice.waitForExistence(timeout: 2))
                XCTAssertEqual(notice.label, "0分，无法进指定袋，请重打")
                XCTAssertEqual(try probe()["stage"] as? Int, 0)
                XCTAssertEqual(try probe()["score"] as? Double, 0)
                capture("unplayable-notice-\(is3D)")
                XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
                    NSPredicate(format: "exists == false"), object: notice)], timeout: 4), .completed)
                XCTAssertFalse(app.alerts.firstMatch.exists)
                let quota = try probe()["quota"] as? Int
                capture("unplayable-expired-\(is3D)")
                let detail = scoreDetails("threeBall.latestScore", name: "unplayable-details-\(is3D)")
                XCTAssertTrue(detail.contains("本杆直接记0分"))
                // Native two-column rows expose labels and values separately in AX.
                XCTAssertNotNil(detail.range(of: #"角度分[\s,，]*—"#, options: .regularExpression), detail)
                app.buttons["threeBall.retry"].tap(); phase("aiming")
                let restored = try probe()
                XCTAssertEqual(restored["question"] as? String, initial["question"] as? String)
                XCTAssertEqual(restored["positions"] as? [String:[Double]], initial["positions"] as? [String:[Double]])
                XCTAssertEqual(restored["plannedPocket"] as? Int, pocket)
                XCTAssertEqual(restored["quota"] as? Int, quota)
                XCTAssertEqual(restored["attempts"] as? Int, 1)
                capture("unplayable-retry-\(is3D)")
                break
            }
            app.buttons["threeBall.retry"].tap(); phase("aiming")
        }
        XCTAssertTrue(found, "The fixed real shot must expose an unreachable chosen pocket")
    }
    private func exercise(_ is3D: Bool) throws {
        try open(is3D)
        let initial = try probe(), question = initial["question"] as? String
        let originalKeys = initial["onTableKeys"] as? [String]
        let secondNumber = try XCTUnwrap(initial["nextBallNumber"] as? Int)
        let currentPocket = try XCTUnwrap(initial["currentPocket"] as? Int)
        ready(app.buttons["threeBall.strike"])
        app.buttons["threeBall.strike"].tap()
        XCTAssertTrue(node("threeBall.question").waitForExistence(timeout: 2))
        XCTAssertTrue(node("threeBall.question").label.contains("\(secondNumber)号"))
        XCTAssertEqual(try probe()["attempts"] as? Int, 0)
        XCTAssertEqual(try probe()["quota"] as? Int, initial["quota"] as? Int)
        capture("threeBall-missing-pocket-on-demand-\(is3D)")
        try selectPocket(currentPocket)
        XCTAssertEqual((try probe()["pocketStyles"] as? [String:String])?[String(currentPocket)], "practiceBoth")
        capture("threeBall-same-pocket-\(is3D)")
        try selectPocket(5)
        XCTAssertFalse(node("threeBall.question").exists)
        Thread.sleep(forTimeInterval: 3.3)
        XCTAssertEqual((try probe()["pocketStyles"] as? [String:String])?[String(currentPocket)], currentPocket == 5 ? "practiceBoth" : "practiceCurrent")
        capture("threeBall-persistent-roles-\(is3D)")
        app.buttons["threeBall.strike"].tap(); phase("aiming")
        XCTAssertEqual(try probe()["stage"] as? Int, 1)
        XCTAssertEqual(try probe()["ballNumber"] as? Int, secondNumber)
        XCTAssertEqual(try probe()["currentPocket"] as? Int, 5)
        XCTAssertEqual(node("paletteBall__\(secondNumber)").value as? String, "当前击打球")
        XCTAssertEqual(node("paletteBall__8").value as? String, "下一颗目标球")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "paletteBall_")).count, 3)
        let quota = try probe()["quota"] as? Int
        capture("threeBall-auto-second-stage-\(is3D)")
        let firstDetail = scoreDetails("threeBall.firstScore", name: "threeBall-first-details-\(is3D)")
        // Persist the checkpoint, then return to the first stroke through the actual retry button.
        app.buttons["threeBall.back"].tap()
        ready(app.buttons["angleHomeTab_走位"]); app.buttons["angleHomeTab_走位"].tap()
        let entry = app.buttons["三球走位"]; revealEntry(entry); ready(entry); entry.tap(); phase("aiming")
        XCTAssertEqual(scoreDetails("threeBall.firstScore", name: "threeBall-restored-details-\(is3D)"), firstDetail)
        ready(app.buttons["threeBall.retry"]); app.buttons["threeBall.retry"].tap(); phase("aiming")
        XCTAssertEqual(try probe()["stage"] as? Int, 0)
        XCTAssertEqual(try probe()["onTableKeys"] as? [String], originalKeys)
        XCTAssertEqual(try probe()["plannedPocket"] as? Int, 5)

        try selectPocket(4); XCTAssertEqual(try probe()["plannedPocket"] as? Int, 4)
        try selectPocket(5)
        app.buttons["threeBall.strike"].tap(); phase("aiming")
        XCTAssertEqual(try probe()["stage"] as? Int, 1)
        XCTAssertEqual(try probe()["attempts"] as? Int, 1)
        XCTAssertEqual(try probe()["question"] as? String, question)
        let first = try XCTUnwrap(probe()["firstScore"] as? Double)
        ready(app.buttons["threeBall.strike"])
        app.buttons["threeBall.strike"].tap()
        XCTAssertTrue(node("threeBall.question").waitForExistence(timeout: 2))
        XCTAssertEqual(try probe()["attempts"] as? Int, 1)
        try selectPocket(1)
        XCTAssertFalse(app.buttons["threeBall.playback"].exists)
        XCTAssertTrue(app.buttons["threeBall.geometry"].exists)
        XCTAssertEqual(try probe()["stage"] as? Int, 1)
        XCTAssertEqual(try probe()["plannedPocket"] as? Int, 1)
        XCUIDevice.shared.press(.home); app.activate(); phase("aiming")
        XCTAssertEqual(try probe()["plannedPocket"] as? Int, 1)
        capture("threeBall-second-plan-\(is3D)")
        app.buttons["threeBall.strike"].tap(); phase("result")
        let second = try XCTUnwrap(probe()["score"] as? Double)
        XCTAssertEqual(try XCTUnwrap(probe()["average"] as? Double), (first + second)/2, accuracy: 0.0001)
        XCTAssertEqual(try probe()["quota"] as? Int, quota)
        XCTAssertEqual(try probe()["attempts"] as? Int, 2)
        capture("threeBall-final-\(is3D)")
        XCTAssertTrue(app.scrollViews["threeBall.sidebarScroll"].frame.contains(app.buttons["threeBall.latestScore"].frame),
            "本杆分数应完整显示在侧栏当前视口内")
        let viewport = app.scrollViews["threeBall.sidebarScroll"].frame
        XCTAssertTrue(viewport.contains(node("threeBall.questionInfo").frame), "题目进度不应被结果栏挤出视口")
        XCTAssertTrue(viewport.contains(app.buttons["threeBall.firstScore"].frame),
            "首杆分数应无需滚动即可查看：viewport=\(viewport), button=\(app.buttons["threeBall.firstScore"].frame)")
        XCTAssertFalse(app.buttons["threeBall.latestScore"].frame.intersects(app.buttons["threeBall.firstScore"].frame),
            "收紧间距不能让两杆详情的点击区域重叠")
        if !is3D {
            app.selectTrainingView("3D三球走位")
            phase("result")
            XCTAssertEqual(try probe()["question"] as? String, question)
            XCTAssertTrue(app.scrollViews["threeBall.sidebarScroll"].frame.contains(app.buttons["threeBall.firstScore"].frame))
            capture("threeBall-final-switched-3D")
            app.selectTrainingView("2D三球走位")
            phase("result")
        }
        _ = scoreDetails("threeBall.latestScore", name: "threeBall-second-details-\(is3D)")
        XCTAssertEqual(scoreDetails("threeBall.firstScore", name: "threeBall-first-frozen-\(is3D)"), firstDetail)
        app.buttons["threeBall.retry"].tap(); phase("aiming")
        XCTAssertEqual(try probe()["stage"] as? Int, 1)
        try selectPocket(2); XCTAssertEqual(try probe()["plannedPocket"] as? Int, 2)
        app.buttons["threeBall.strike"].tap(); phase("result")
        XCTAssertEqual(try probe()["attempts"] as? Int, 2)
        app.buttons["threeBall.strike"].tap(); phase("aiming")
        XCTAssertEqual(try probe()["stage"] as? Int, 0); XCTAssertEqual(try probe()["plannedPocket"] as? Int, -1)
        app.terminate()
    }
    @discardableResult private func scoreDetails(_ id: String, name: String) -> String {
        let button = app.buttons[id]
        XCTAssertTrue(button.waitForExistence(timeout: 5))
        let scroll = app.scrollViews["threeBall.sidebarScroll"]
        for _ in 0..<4 {
            let viewport = scroll.frame.intersection(app.windows.firstMatch.frame)
            if viewport.contains(button.frame) { break }
            let down = button.frame.midY > viewport.midY
            let origin = app.windows.firstMatch.coordinate(withNormalizedOffset: .zero)
            let x = viewport.midX - app.windows.firstMatch.frame.minX
            let top = viewport.minY - app.windows.firstMatch.frame.minY + 10
            let bottom = viewport.maxY - app.windows.firstMatch.frame.minY - 10
            origin.withOffset(.init(dx: x, dy: down ? bottom : top)).press(forDuration: 0.15,
                thenDragTo: origin.withOffset(.init(dx: x, dy: down ? top : bottom)))
        }
        ready(button); button.tap()
        let alert = app.descendants(matching: .any)["scoreDetails.panel"].firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 3))
        let text = alert.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: "\n")
        for label in ["角度分", "球距分", "出杆空间分", "得分"] { XCTAssertTrue(text.contains(label)) }
        XCTAssertEqual(text.contains("分离方向系数"), id == "threeBall.firstScore")
        capture(name)
        XCTAssertFalse(alert.buttons["scoreDetails.close"].exists)
        // Tap a physical point just outside the panel; the scrim is outside the AX modal.
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: .zero)
            .withOffset(.init(dx: alert.frame.minX - 16 - window.frame.minX,
                              dy: alert.frame.midY - window.frame.minY)).tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 3))
        return text
    }

    func testSettingsCancelAndAdaptiveStates() throws {
        try open(false, animated: true, largeText: true)
        try selectPocket(5)
        let question = try probe()["question"] as? String
        let pocket = try probe()["plannedPocket"] as? Int
        if UIDeviceIsPad {
            for orientation in [UIDeviceOrientation.portrait, .landscapeLeft] {
                XCUIDevice.shared.orientation = orientation
                XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
                    let f = self.app.windows.firstMatch.frame
                    return orientation == .portrait ? f.height > f.width : f.width > f.height
                }, object: nil)], timeout: 10), .completed)
                ready(app.buttons["threeBall.strike"])
                capture("threeBall-pad-rotation-\(orientation.rawValue)")
                XCTAssertEqual(try probe()["question"] as? String, question)
            }
            let full = app.windows.firstMatch.frame
            let origin = app.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(.init(dx: full.width-7, dy: full.height-7)).press(forDuration: 0.5,
                thenDragTo: origin.withOffset(.init(dx: full.width*0.7, dy: full.height*0.78)))
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
                let f = self.app.windows.firstMatch.frame
                return f.width < full.width-80 || f.height < full.height-80
            }, object: nil)], timeout: 10), .completed)
            ready(app.buttons["threeBall.strike"]); capture("threeBall-pad-small-window")
            XCTAssertEqual(try probe()["question"] as? String, question)
            let window = app.windows.firstMatch, small = window.frame
            window.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: 52, dy: 32)).tap()
            if abs(window.frame.width-small.width) < 1 {
                window.coordinate(withNormalizedOffset: .zero).withOffset(.init(dx: 104, dy: 32)).tap()
            }
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _,_ in
                abs(self.app.windows.firstMatch.frame.width-full.width) < 1
            }, object: nil)], timeout: 10), .completed)
            ready(app.buttons["threeBall.strike"]); capture("threeBall-pad-restored-window")
            XCTAssertEqual(try probe()["plannedPocket"] as? Int, pocket)
        }
        app.buttons["threeBall.more"].tap()
        for _ in 0..<5 where !app.buttons["threeBall.trainingSettings"].isHittable {
            app.scrollViews["dailyClearance.menuScroll"].swipeUp()
        }
        ready(app.buttons["threeBall.trainingSettings"])
        app.buttons["threeBall.trainingSettings"].tap(); ready(app.buttons["threeBall.start"])
        capture("threeBall-settings-reopen")
        app.buttons["training.settingsCancel"].tap(); phase("aiming")
        XCTAssertEqual(try probe()["question"] as? String, question)
        XCTAssertEqual(try probe()["plannedPocket"] as? Int, pocket)
        app.buttons["threeBall.more"].tap()
        let layout = app.buttons["controlLayout.open"]
        for _ in 0..<5 where !layout.isHittable { app.scrollViews["dailyClearance.menuScroll"].swipeUp() }
        ready(layout); layout.tap()
        let strikeControl = app.buttons["freeLayout.select.shot.strike"]
        ready(strikeControl); let original = strikeControl.frame
        strikeControl.tap(); app.buttons["freeLayout.larger"].tap()
        XCTAssertGreaterThan(strikeControl.frame.width, original.width)
        capture("threeBall-layout-draft")
        app.buttons["freeLayout.cancel"].tap()
        ready(app.buttons["threeBall.strike"])
        XCTAssertEqual(try probe()["question"] as? String, question)
        XCTAssertEqual(try probe()["plannedPocket"] as? Int, pocket)
        ready(app.buttons["shotStage.spinEntry"]); app.buttons["shotStage.spinEntry"].tap()
        ready(node("spinPad.disc")); capture("threeBall-spin-expanded")
        app.buttons["关闭打点"].coordinate(withNormalizedOffset: .init(dx: 0.05, dy: 0.5)).tap()
        app.buttons["threeBall.strike"].tap(); phase("aiming"); XCTAssertEqual(try probe()["stage"] as? Int, 1); capture("threeBall-animated-continuation")
        app.terminate()
    }
    private var UIDeviceIsPad: Bool { min(app.windows.firstMatch.frame.width, app.windows.firstMatch.frame.height) >= 600 }
}


extension ThreeBallPracticeUITests {
    func testW14B05() throws {
        try open(true, animated: true, cameraAudit: true); try selectPocket(1)
        try verifyW14Observation(app, "B05")
    }
}

extension ThreeBallPracticeUITests {
    func testThreeBallLanguageHans() throws { try languageFlow("zh-Hans") }
    func testThreeBallLanguageHant() throws { try languageFlow("zh-Hant") }
    func testThreeBallLanguageEnglish() throws { try languageFlow("en") }

    private struct LanguageCase {
        let code: String

        func text(_ simplified: String, _ traditional: String, _ english: String) -> String {
            code == "en" ? english : code == "zh-Hant" ? traditional : simplified
        }
    }

    private func languageEvidence(_ stage: String, _ copy: LanguageCase) {
        let name = "language-three-" + stage + "-" + copy.code
        capture(name)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func languageFlow(_ code: String) throws {
        let copy = LanguageCase(code: code)
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-freeLayout.ephemeral", "-forcePremium",
            "-auth.deviceGuestID", UUID().uuidString, "-pro.route=mergeThree",
            "-threeBall.fixedSeed", "-threeBall.probe", "-3dDrag.probe",
            "-AppleInterfaceStyle", "Light", "-app.language.v1", code
        ])
        defer { app.terminate() }
        app.maximizeTrainingTestWindow()
        let start = app.buttons["threeBall.start"]
        ready(start)
        XCTAssertEqual(start.label, copy.text("开始训练", "開始訓練", "Start training"))
        XCTAssertFalse(app.segmentedControls["twoBall.mode"].exists)
        languageEvidence("settings", copy)
        // Restore the form's own defaults so the fixed bank row is independent of a previous run.
        let reset = app.buttons["training.resetDefaults"]
        for _ in 0..<8 where !reset.isHittable { app.swipeUp() }
        ready(reset)
        XCTAssertFalse(app.switches["training.verticalSpin"].exists)
        XCTAssertFalse(app.switches["separation.playsStroke"].exists)
        reset.tap()
        ready(start)
        start.tap()
        phase("aiming")
        app.waitForTrainingControlFrame(app.buttons["threeBall.strike"])
        // The helper resolves this internal route name to stable control identifiers.
        if try probe()["view"] as? String != "2D" { app.selectTrainingView("2D三球走位") }
        let strike = app.buttons["threeBall.strike"]
        ready(strike)
        let initial = try probe()
        XCTAssertEqual(initial["view"] as? String, "2D")
        XCTAssertEqual(initial["bankCount"] as? Int, 111025)
        let question = try XCTUnwrap(initial["question"] as? String)
        let first = try XCTUnwrap(initial["ballNumber"] as? Int)
        let next = try XCTUnwrap(initial["nextBallNumber"] as? Int)
        XCTAssertFalse(question.isEmpty)
        XCTAssertNotEqual(first, next)
        XCTAssertTrue((1...7).contains(first) || (9...15).contains(first))
        XCTAssertTrue((1...7).contains(next) || (9...15).contains(next))
        XCTAssertEqual(first > 8, next > 8)
        XCTAssertEqual(initial["thirdBallNumber"] as? Int, 8)
        XCTAssertEqual(node("threeBall.questionInfo").label, copy.text("题目", "題目", "Question"))
        XCTAssertEqual(node("threeBall.questionInfo").value as? String, "1/15")
        assertLanguageStage(copy, stage: 1, current: first, next: next)
        languageEvidence("ready", copy)
        try checkLanguagePrompt(copy, number: next)
        try selectPocket(5)
        XCTAssertEqual(try probe()["plannedPocket"] as? Int, 5)
        ready(strike)
        strike.tap()
        waitForThreeBallStage(1, phase: "aiming")
        let advanced = try probe()
        XCTAssertEqual(advanced["question"] as? String, question)
        XCTAssertEqual(advanced["currentPocket"] as? Int, 5)
        XCTAssertEqual(advanced["attempts"] as? Int, 1)
        XCTAssertEqual(advanced["ballNumber"] as? Int, next)
        XCTAssertEqual(advanced["nextBallNumber"] as? Int, 8)
        let score = try XCTUnwrap(advanced["firstScore"] as? Double)
        XCTAssertGreaterThanOrEqual(score, 0)
        assertLanguageStage(copy, stage: 2, current: next, next: 8)
        languageEvidence("second", copy)
        let frozen = try languageScoreDetails(copy, first: true, captureAs: "first-score")
        try checkLanguagePrompt(copy, number: 8)
        try selectPocket(1)
        XCTAssertEqual(try probe()["plannedPocket"] as? Int, 1)
        ready(strike)
        strike.tap()
        waitForThreeBallStage(1, phase: "result")
        try checkLanguageResult(copy, question: question, firstScore: score, quota: advanced["quota"] as? Int,
                                firstDetails: frozen)
    }

    private func waitForThreeBallStage(_ stage: Int, phase expected: String) {
        let condition = NSPredicate { _, _ in
            guard let state = try? self.probe() else { return false }
            return state["phase"] as? String == expected && state["stage"] as? Int == stage
                && state["cameraBusy"] as? Bool == false
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: condition, object: nil)],
                                      timeout: 45), .completed)
    }

    private func assertLanguageStage(_ copy: LanguageCase, stage: Int, current: Int, next: Int) {
        XCTAssertEqual(node("threeBall.stage").label, copy.text("第\(stage)/2杆", "第 \(stage)/2 桿", "Shot \(stage)/2"))
        XCTAssertEqual(node("paletteBall__\(current)").value as? String, copy.text("当前击打球", "目前要打的球", "Current ball"))
        XCTAssertEqual(node("paletteBall__\(next)").value as? String, copy.text("下一颗目标球", "下一顆目標球", "Next object ball"))
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "paletteBall_")).count, 3)
    }

    private func checkLanguagePrompt(_ copy: LanguageCase, number: Int) throws {
        let strike = app.buttons["threeBall.strike"]
        ready(strike)
        let before = try probe()
        XCTAssertEqual(before["plannedPocket"] as? Int, -1)
        strike.tap()
        let notice = node("threeBall.question")
        XCTAssertTrue(notice.waitForExistence(timeout: 2))
        XCTAssertEqual(notice.label, copy.text("请先选择下一球（\(number)号）的目标袋口",
            "請先為下一顆球（\(number) 號球）選擇袋口", "Choose a pocket for the next ball (No. \(number)) before you shoot."))
        languageEvidence(number == 8 ? "choose-eight" : "choose-next", copy)
        let after = try probe()
        XCTAssertEqual(after["attempts"] as? Int, before["attempts"] as? Int)
        XCTAssertEqual(after["quota"] as? Int, before["quota"] as? Int)
        XCTAssertEqual(after["phase"] as? String, "aiming")
    }

    private func languageScoreDetails(_ copy: LanguageCase, first: Bool, captureAs scene: String?) throws -> String {
        let button = app.buttons[first ? "threeBall.firstScore" : "threeBall.latestScore"]
        ready(button)
        XCTAssertGreaterThanOrEqual(button.frame.width, 44)
        XCTAssertGreaterThanOrEqual(button.frame.height, 44)
        // Probe both sides of the gap. The score details must belong to the intended shot.
        button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: first ? 0.08 : 0.92)).tap()
        let panel = node("scoreDetails.panel")
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        let text = panel.staticTexts.allElementsBoundByIndex.map(\.label).joined(separator: "\n")
        for label in [copy.text("角度分", "角度分數", "Cut angle"), copy.text("球距分", "球距分數", "Ball distance"),
                      copy.text("出杆空间分", "出桿空間分數", "Cueing room"), copy.text("得分", "得分", "Score")] {
            XCTAssertTrue(text.contains(label), text)
        }
        XCTAssertEqual(text.contains(copy.text("分离方向系数", "分離方向係數", "Separation direction factor")), first, text)
        if copy.code == "en" { XCTAssertNil(text.range(of: "[一-鿿]", options: .regularExpression), text) }
        if let scene { languageEvidence(scene, copy) }
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: .zero)
            .withOffset(.init(dx: panel.frame.minX - 16 - window.frame.minX, dy: panel.frame.midY - window.frame.minY)).tap()
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        return text
    }

    private func checkLanguageResult(_ copy: LanguageCase, question: String, firstScore: Double,
                                     quota: Int?, firstDetails: String) throws {
        let result = try probe()
        XCTAssertEqual(result["question"] as? String, question)
        XCTAssertEqual(result["attempts"] as? Int, 2)
        XCTAssertEqual(result["quota"] as? Int, quota)
        let second = try XCTUnwrap(result["score"] as? Double)
        let mean = try XCTUnwrap(result["average"] as? Double)
        XCTAssertEqual(mean, (firstScore + second) / 2, accuracy: 0.0001)
        let viewport = app.scrollViews["threeBall.sidebarScroll"].frame
        let latest = app.buttons["threeBall.latestScore"]
        let first = app.buttons["threeBall.firstScore"]
        XCTAssertTrue(viewport.contains(node("threeBall.questionInfo").frame))
        XCTAssertTrue(viewport.contains(latest.frame))
        languageEvidence("result", copy)
        XCTAssertTrue(viewport.contains(first.frame), "Shot 1 \(first.frame), latest \(latest.frame), viewport \(viewport)")
        XCTAssertFalse(latest.frame.intersects(first.frame))
        XCTAssertTrue(node("threeBall.questionAverage").label.contains(copy.text("本题均分", "本題平均", "Question avg.")))
        XCTAssertTrue(first.label.contains(copy.text("首杆", "第一桿", "Shot 1")))
        XCTAssertTrue(latest.label.contains(copy.text("本杆得分", "本桿得分", "Shot score")))
        _ = try languageScoreDetails(copy, first: false, captureAs: "second-score")
        XCTAssertEqual(try languageScoreDetails(copy, first: true, captureAs: nil), firstDetails)
        let retry = app.buttons["threeBall.retry"]
        ready(retry)
        retry.tap()
        waitForThreeBallStage(1, phase: "aiming")
        try selectPocket(2)
        XCTAssertEqual(try probe()["plannedPocket"] as? Int, 2)
        let strike = app.buttons["threeBall.strike"]
        ready(strike)
        strike.tap()
        waitForThreeBallStage(1, phase: "result")
        let retried = try probe()
        XCTAssertEqual(retried["attempts"] as? Int, 2)
        XCTAssertEqual(retried["quota"] as? Int, quota)
        XCTAssertEqual(retried["question"] as? String, question)
        XCTAssertEqual(retried["firstScore"] as? Double, firstScore)
        XCTAssertTrue(node("threeBall.averageScore").label.contains(String(format: "%.1f", mean)))
        let menu = app.buttons["threeBall.more"]
        ready(menu)
        menu.tap()
        let finish = app.buttons["threeBall.finish"]
        for _ in 0..<5 where !finish.isHittable { app.scrollViews["dailyClearance.menuScroll"].swipeUp() }
        ready(finish)
        XCTAssertTrue(finish.label.contains(copy.text("结束练习", "結束練習", "End practice")))
        finish.tap()
        phase("summary")
        let done = app.buttons["training.complete"]
        ready(done)
        XCTAssertEqual(done.label, copy.text("完成", "完成", "Done"))
        XCTAssertTrue(app.staticTexts[copy.text("已练题数", "已練題數", "Questions practiced")].exists)
        XCTAssertTrue(app.staticTexts[copy.text("首答均分", "首次作答平均分", "First attempt average")].exists)
        XCTAssertEqual(app.buttons["threeBall.reviewLast"].label,
                       copy.text("返回最后一题", "回到最後一題", "Back to the last question"))
        languageEvidence("summary", copy)
    }
}
