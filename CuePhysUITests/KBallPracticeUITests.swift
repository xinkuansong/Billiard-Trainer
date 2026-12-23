import XCTest

final class KBallPracticeUITests: XCTestCase {
    private var app: XCUIApplication!
    override func setUp() { continueAfterFailure = false }
    override func tearDown() { app?.terminate(); XCUIDevice.shared.orientation = .portrait }
    private func node(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func ready(_ element: XCUIElement, timeout: TimeInterval = 90) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND enabled == true AND hittable == true"), object: element)], timeout: timeout), .completed, element.debugDescription)
    }
    private func probe() throws -> [String: Any] {
        let value = try XCTUnwrap(node("kBall.probe").value as? String)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any])
    }
    private func phase(_ value: String) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? self.probe()["phase"] as? String) == value
        }, object: app)], timeout: 100), .completed)
    }
    private func waitForBaseline(_ visible: Bool) {
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            (try? self.probe()["referenceVisible"] as? Bool) == visible
        }, object: app)], timeout: 90), .completed)
    }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func open(animated: Bool, lastFree: Bool = false, cameraAudit: Bool = false, clothAudit: Bool = false) {
        app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-freeLayout.ephemeral", lastFree ? "-w7.forceDailyLimitNear" : "-forcePremium", "-kBall.probe", "-kBall.fixedSeed", "-showsTableSights.v1", "YES", "-tableStyle.v1", "charcoal", "-clothColor.v1", "green"] + (clothAudit ? ["-3dDrag.probe"] : []) + (cameraAudit ? ["-v63.cameraDiagnostics", "-v67.cameraBaseline"] : []))
        app.switchTab(.angle); app.buttons["angleHomeTab_进阶"].tap()
        let entry = app.buttons["K球练习"]
        for _ in 0..<4 where !entry.isHittable { app.swipeUp() }
        ready(entry); entry.tap()
        ready(app.buttons["kBall.start"])
        let toggle = app.switches["kBall.playsStroke"]
        for _ in 0..<5 where !toggle.isHittable { app.swipeUp() }
        ready(toggle)
        let colorHints = app.switches["kBall.railColors"]
        if colorHints.value as? String == "0" {
            for _ in 0..<3 where !colorHints.isHittable { app.swipeDown() }
            ready(colorHints)
            colorHints.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5)).withOffset(.init(dx: -25, dy: 0)).tap()
            for _ in 0..<3 where !toggle.isHittable { app.swipeUp() }
        }
        if (toggle.value as? String == "1") != animated {
            toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5)).withOffset(.init(dx: -25, dy: 0)).tap()
        }
        XCTAssertFalse(app.staticTexts["只统计每题首答；重打不改成绩。母球落袋和第二球碰后的位置不影响本题结果。"].exists)
        capture("kBall-settings")
        app.buttons["kBall.start"].tap()
        let entryNotice = node("kBall.question")
        XCTAssertTrue(entryNotice.waitForExistence(timeout: 15))
        XCTAssertTrue(entryNotice.label.contains("要求：两库"), entryNotice.label)
        XCTAssertFalse(entryNotice.label.contains("末库可选"), entryNotice.label)
        capture("kBall-entry-required-rail")
        phase("aiming")
        ready(app.buttons["kBall.strike"])
    }
    func testV79FirstPersonOrdinaryShotReturnsThirdPerson() throws {
        open(animated: true, cameraAudit: true)
        app.buttons["kBall.more"].tap()
        let cameraMode = node("kBall.cameraMode"); ready(cameraMode)
        if cameraMode.value as? String != "3D" { cameraMode.tap() }
        XCTAssertEqual(cameraMode.value as? String, "3D")
        node("kBall.dismissMenu").tap()
        try v79VerifyOrdinaryShot(in: app, page: "kBall", strike: {
            self.ready(self.app.buttons["kBall.strike"]); self.app.buttons["kBall.strike"].tap()
        }, settled: { self.phase("result") })
    }

    func testReferenceDemonstrationInMeasurementSlot() throws {
        open(animated: false)
        try verifyPracticeDemonstration(in: app, page: "kBall", phase: { phase($0) }, probe: probe)
    }

    func testRailColorHintsCanBeDisabled() throws {
        open(animated: false)
        XCTAssertTrue(node("kBall.railSequence").exists)
        XCTAssertEqual(node("kBall.requirement").label, "要求：两库")
        XCTAssertTrue(app.frame.contains(node("kBall.railSequence").frame))
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .portrait; ready(app.buttons["kBall.strike"])
            capture("kBall-colors-iPad-portrait")
            XCUIDevice.shared.orientation = .landscapeLeft; ready(app.buttons["kBall.strike"])
        }
        XCTAssertTrue(node("kBall.railSequence").label.contains("第1库，蓝色"))
        XCTAssertTrue(node("kBall.railSequence").label.contains("第2库，金色，可选"))
        XCTAssertFalse(node("kBall.railSequence").label.contains("出库后"))
        capture("kBall-colors-on")
        app.buttons["kBall.more"].tap(); ready(app.buttons["kBall.trainingSettings"])
        app.buttons["kBall.trainingSettings"].tap(); ready(app.buttons["kBall.start"])
        let toggle = app.switches["kBall.railColors"]
        for _ in 0..<5 where !toggle.isHittable { app.swipeUp() }
        ready(toggle)
        toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5)).withOffset(.init(dx: -25, dy: 0)).tap()
        app.buttons["kBall.start"].tap(); phase("aiming")
        XCTAssertFalse(node("kBall.railSequence").exists)
        capture("kBall-colors-off-unchanged-felt")
    }
    @MainActor
    func testContactLanguagesPreserveFixedQuestionAndFirstAnswer() throws {
        XCUIDevice.shared.orientation = .landscapeLeft
        for (code, start, rail, rate, sequence, failure, previous, currentReadout, previousReadout, retry) in [
            ("zh-Hans", "开始训练", "要求：两库", "成功率", "母球，第1库，蓝色，第2库，金色，可选",
             "本杆：未K到第二球 · 失败", "上杆：未K到第二球 · 失败", "本杆结果, 未成功", "上杆结果, 未成功", "重试"),
            ("zh-Hant", "開始訓練", "第 2 次碰庫", "成功率", "母球，第 1 庫，藍色，第 2 庫，金色，可省略",
             "這一桿：母球未碰到第二球 · 失敗", "上一桿：母球未碰到第二球 · 失敗", "這一桿, 未成功", "上一桿, 未成功", "重試"),
            ("en", "Start training", "2nd cushion", "Success rate", "Cue ball, Rail 1, Blue, Rail 2, Gold, optional",
             "This shot: Failed · The cue ball missed the second ball", "Last shot: Failed · The cue ball missed the second ball",
             "This shot, Missed", "Last shot, Missed", "Retry")
        ] {
            app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-freeLayout.ephemeral", "-forcePremium", "-kBall.probe",
                "-kBall.fixedSeed", "-pro.route=kBall", "-app.language.v1", code, "-3dDrag.probe"
            ], environment: ["TABLE_PREFERENCES_TEST_DOMAIN": UUID().uuidString])
            func evidence(_ stage: String) {
                let name = "language-contact-" + stage + "-" + code
                capture(name)
                let tree = XCTAttachment(string: app.debugDescription)
                tree.name = name + "-tree"
                tree.lifetime = .keepAlways
                add(tree)
            }
            let button = app.buttons["kBall.start"]
            ready(button)
            XCTAssertEqual(button.label, start)
            evidence("settings")
            // The seed is deterministic only for identical filters. Use the real settings action.
            let reset = app.buttons["training.resetDefaults"]
            for _ in 0..<5 where !reset.isHittable { app.swipeUp() }
            ready(reset)
            reset.tap()
            let toggle = app.switches["kBall.playsStroke"]
            for _ in 0..<5 where !toggle.isHittable { app.swipeUp() }
            ready(toggle)
            if toggle.value as? String == "1" {
                toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5)).withOffset(.init(dx: -25, dy: 0)).tap()
            }
            XCTAssertEqual(toggle.value as? String, "0")
            XCTAssertEqual(app.switches["kBall.railColors"].value as? String, "1")
            evidence("options")
            button.tap()
            let prompt = node("kBall.question")
            XCTAssertTrue(prompt.waitForExistence(timeout: 25))
            let prefix = "language-contact-" + code + "-"
            // On SE the AX frame becomes landscape before UIKit finishes rotating
            // the portrait settings screen. Require a stable table and window
            // during the transition, within the original three-second notice.
            let scene = node("table.scene")
            let deadline = Date().addingTimeInterval(2)
            var lastFrame = CGRect.zero
            var stableSince = Date()
            var settled = false
            repeat {
                let frame = scene.frame
                let window = app.frame
                if frame != lastFrame || frame.width <= frame.height || window.width <= window.height ||
                    !window.contains(frame) {
                    lastFrame = frame
                    stableSince = Date()
                } else if Date().timeIntervalSince(stableSince) >= 0.6 {
                    settled = true
                    break
                }
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            } while Date() < deadline
            XCTAssertTrue(settled, "Expected a stable landscape table before measuring the hint")
            XCTAssertTrue(prompt.exists)
            let instruction = prompt.label
            XCTAssertTrue(instruction.contains(rail), instruction)
            XCTAssertTrue(instruction.contains("①") && instruction.contains("②"), instruction)
            try assertNoticeClearsBalls(app, id: "kBall.question", name: prefix + "entry")
            evidence("entry")
            phase("aiming")
            XCTAssertTrue(node("kBall.requirement").label.contains(rail))
            XCTAssertTrue(node("kBall.successRate").label.contains(rate))
            let initial = try probe()
            let question = try XCTUnwrap(initial["question"] as? String)
            XCTAssertFalse(question.isEmpty)
            XCTAssertEqual(initial["view"] as? String, "2D")
            XCTAssertEqual(initial["attempts"] as? Int, 0)
            XCTAssertEqual(initial["input"] as? [Double], [0, 0, 2])
            let strike = app.buttons["kBall.strike"]
            ready(strike)
            strike.tap()
            phase("result")

            func checkMiss(_ stage: String, message: String, readout: String) throws -> [String: Any] {
                let feedback = app.staticTexts["kBall.result"].firstMatch
                XCTAssertTrue(feedback.waitForExistence(timeout: 5))
                XCTAssertEqual(feedback.label, message)
                try assertNoticeClearsBalls(app, id: "kBall.result", name: prefix + stage)
                evidence(stage)
                let state = try probe()
                XCTAssertEqual(state["question"] as? String, question)
                XCTAssertEqual(state["attempts"] as? Int, 1)
                XCTAssertEqual(state["successes"] as? Int, 0)
                XCTAssertEqual(state["actualVisible"] as? Bool, true)
                XCTAssertEqual(state["referenceVisible"] as? Bool, false)
                XCTAssertEqual(node("kBall.resultValue").label, readout)
                XCTAssertEqual(node("kBall.successRate").label, rate + ", 0.0%")
                XCTAssertEqual(node("kBall.railSequence").label, sequence)
                return state
            }
            let first = try checkMiss("result", message: failure, readout: currentReadout)
            let quota = try XCTUnwrap(first["quota"] as? Int)
            let roles = code == "en" ? ["1 ball", "8 ball", "Current ball", "Next object ball"]
                : code == "zh-Hant" ? ["1 號球", "8 號球", "目前要打的球", "下一顆目標球"]
                : ["1号球", "8号球", "当前击打球", "下一颗目标球"]
            let rails = node("kBall.railSequence").frame
            let window = app.windows.firstMatch.frame
            XCTAssertTrue(window.contains(rails) && !rails.isEmpty)
            var tags: [CGRect] = []
            for (index, ball) in [1, 8].enumerated() {
                let slot = app.buttons["paletteBall__" + String(ball)]
                XCTAssertEqual(slot.label, roles[index])
                XCTAssertEqual(slot.value as? String, roles[index + 2])
                XCTAssertFalse(slot.isEnabled)
                let tag = slot.staticTexts[index == 0 ? "①" : "②"].frame
                XCTAssertTrue(!tag.isEmpty && window.contains(tag))
                XCTAssertTrue(slot.frame.intersects(tag))
                XCTAssertFalse(rails.intersects(tag))
                tags.append(tag)
            }
            XCTAssertLessThanOrEqual(tags[0].maxX, tags[1].minX)
            let again = app.buttons["kBall.retry"]
            ready(again)
            XCTAssertEqual(again.label, retry)
            again.tap()
            phase("aiming")
            let retried = try checkMiss("retry", message: previous, readout: previousReadout)
            XCTAssertEqual(retried["quota"] as? Int, quota)
            XCTAssertEqual(retried["input"] as? [Double], [0, 0, 2])
            ready(strike)
            strike.tap()
            phase("result")
            let replay = try checkMiss("resubmitted", message: failure, readout: currentReadout)
            XCTAssertEqual(replay["quota"] as? Int, quota)
            XCTAssertEqual(replay["successes"] as? Int, first["successes"] as? Int)
            app.terminate()
        }
    }

    func testBaselineRetryAndSimplifiedMenu() throws {
        open(animated: false)
        waitForBaseline(true)
        XCTAssertTrue(node("kBall.referenceLegend").exists)
        XCTAssertEqual(try probe()["actualVisible"] as? Bool, false)
        XCTAssertTrue(node("kBall.requirement").label.contains("要求：两库"))
        XCTAssertTrue(node("kBall.successRate").label.contains("成功率"))
        XCTAssertFalse(node("kBall.successRate").label.contains("首答"))
        XCTAssertFalse(node("kBall.referenceParameters").exists)
        let question = try probe()["question"] as? String
        capture("kBall-2D-before-answer")
        app.buttons["kBall.more"].tap()
        XCTAssertFalse(app.buttons["kBall.reference"].exists)
        XCTAssertFalse(app.buttons["kBall.replay"].exists)
        capture("kBall-simplified-menu")
        app.buttons["kBall.trainingSettings"].tap(); ready(app.buttons["training.settingsCancel"])
        app.buttons["training.settingsCancel"].tap(); phase("aiming")
        XCTAssertEqual(try probe()["question"] as? String, question)
        app.buttons["kBall.strike"].tap(); phase("result")
        XCTAssertEqual(try probe()["attempts"] as? Int, 1)
        let successes = try probe()["successes"] as? Int
        capture("kBall-2D-result")
        ready(app.buttons["kBall.retry"]); app.buttons["kBall.retry"].tap(); phase("aiming")
        waitForBaseline(false)
        XCTAssertEqual(try probe()["actualVisible"] as? Bool, true)
        capture("kBall-2D-retry-actual-only")
        app.buttons["kBall.strike"].tap(); phase("result")
        XCTAssertEqual(try probe()["attempts"] as? Int, 1)
        XCTAssertEqual(try probe()["successes"] as? Int, successes)
        waitForBaseline(false)
        capture("kBall-after-retry")
        app.buttons["kBall.strike"].tap(); phase("aiming")
        XCTAssertNotEqual(try probe()["question"] as? String, question)
        waitForBaseline(true)
        XCTAssertTrue(node("kBall.referenceLegend").exists)
        XCTAssertEqual(try probe()["actualVisible"] as? Bool, false)
        capture("kBall-next-question-baseline")
    }
    func testLastFreeQuestionKeepsResultAndRetryBeforeSummary() throws {
        open(animated: false, lastFree: true)
        app.buttons["kBall.strike"].tap(); phase("result")
        XCTAssertEqual(try probe()["quota"] as? Int, 5)
        XCTAssertEqual(try probe()["primary"] as? String, "查看总结")
        XCTAssertFalse(node("kBall.summary").exists)
        app.buttons["kBall.retry"].tap(); phase("aiming")
        app.buttons["kBall.strike"].tap(); phase("result")
        XCTAssertEqual(try probe()["quota"] as? Int, 5)
        XCTAssertEqual(try probe()["attempts"] as? Int, 1)
        capture("kBall-last-free-result")
        app.buttons["kBall.strike"].tap(); phase("summary")
        XCTAssertTrue(node("kBall.summary").exists)
        capture("kBall-summary")
    }
    func testSharedViewAndAnimatedStroke() throws {
        open(animated: true)
        XCUIDevice.shared.orientation = .landscapeLeft
        ready(app.buttons["kBall.strike"])
        let question = try probe()["question"] as? String
        app.buttons["kBall.more"].tap(); ready(node("kBall.cameraMode")); node("kBall.cameraMode").tap()
        if node("kBall.dismissMenu").exists { node("kBall.dismissMenu").tap() }
        XCTAssertEqual(try probe()["question"] as? String, question)
        XCTAssertEqual(try probe()["view"] as? String, "3D")
        waitForBaseline(true)
        XCTAssertTrue(node("kBall.referenceLegend").exists)
        capture("kBall-3D-before-answer")
        ready(app.buttons["kBall.strike"]); app.buttons["kBall.strike"].tap(); phase("result")
        capture("kBall-3D-result")
        XCUIDevice.shared.press(.home); app.activate(); phase("result")
        XCTAssertEqual(try probe()["question"] as? String, question)
        ready(app.buttons["kBall.retry"]); app.buttons["kBall.retry"].tap(); phase("aiming")
        capture("kBall-3D-retry")
        waitForBaseline(false)
        XCTAssertEqual(try probe()["actualVisible"] as? Bool, true)
    }
}


extension KBallPracticeUITests {
    func testW14B07() throws {
        open(animated: true, cameraAudit: true, clothAudit: true)
        app.buttons["kBall.more"].tap()
        let cameraMode = node("kBall.cameraMode"); ready(cameraMode)
        if cameraMode.value as? String != "3D" { cameraMode.tap() }
        XCTAssertEqual(cameraMode.value as? String, "3D")
        node("kBall.dismissMenu").tap()
        try verifyW14Observation(app, "B07")
    }
}
