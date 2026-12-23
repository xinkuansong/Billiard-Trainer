import XCTest

final class SceneTrainingRulesUITests: XCTestCase {
    private var trainingTitle = ""
    private var app: XCUIApplication!
    override func setUpWithError() throws { continueAfterFailure = false }
    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name; attachment.lifetime = .keepAlways; add(attachment)
    }
    private func open(_ title: String, nearLimit: Bool = false, light: Bool = false) {
        XCUIDevice.shared.orientation = .portrait
        app = XCUIApplication.launchClean(extraArgs: [nearLimit ? "-w7.forceDailyLimitNear" : "-forcePremium", "-v50.inMemoryStore", "-dailyLayout.probe"] + (light ? ["-v54.forceLight"] : []))
        app.switchTab(.angle)
        let training = app.buttons["angleHomeTab_准度"]
        XCTAssertTrue(training.waitForExistence(timeout: 10)); training.tap()
        trainingTitle = title
        let card = app.buttons[XCUIApplication.trainingCardTitle(title)]
        XCTAssertTrue(card.waitForExistence(timeout: 10)); card.tap()
    }
    func testAngle2D() { checkAngle("2D") }
    func testAngle3D() { checkAngle("3D") }
    func testAimPoint2D() { checkAimPoint("2D") }
    func testAimPoint3D() { checkAimPoint("3D") }
    func testLastFreeAnswerKeepsResultAndAllowsSummary() { checkAimPoint("2D", nearLimit: true) }

    func testNewAimPointHistoryUsesMillimetresAndSeparateSummary() {
        open("2D瞄准点",light:true); start("aimPointTraining", name: "history-point")
        let submit = app.buttons["aimPointTraining.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout:40)); submit.tap()
        XCTAssertTrue(app.buttons["aimPointTraining.next"].waitForExistence(timeout:5))
        app.buttons["aimPointTraining.settings"].tap(); app.buttons["aimPointTraining.finish"].tap()
        let summary = app.descendants(matching:.any).matching(identifier:"training.summary").firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout:5))
        capture("point-current-round-summary")
        app.buttons["training.complete"].tap()
        XCUIDevice.shared.orientation = .portrait
        app.switchTab(.history)
        let row = app.descendants(matching: .any).matching(identifier: "history.cognitive.aimPoint2D").firstMatch
        for _ in 0..<4 where !row.isHittable { app.swipeUp() }
        XCTAssertTrue(row.waitForExistence(timeout:10))
        // SwiftUI propagates the row identifier to its static children; collect
        // every matching field instead of treating the title as a container.
        let fields = app.descendants(matching: .any).matching(identifier: "history.cognitive.aimPoint2D")
        let rowText = fields.allElementsBoundByIndex.map(\.label).joined(separator: " ")
        XCTAssertTrue(rowText.contains("mm"), rowText)
        capture("point-history-list-mm")
        // Scene-training history is a read-only aggregate. The current round owns
        // its summary; merging views does not grant historical question browsing.
        XCTAssertFalse(app.buttons["history.cognitive.aimPoint2D"].exists)
        let stats = app.descendants(matching:.any).matching(NSPredicate(format:"label == '统计'")).firstMatch
        stats.tap()
        let cohort = app.descendants(matching:.any).matching(identifier:"history.trainingCohort").firstMatch
        for _ in 0..<7 where !(cohort.exists && cohort.isHittable) { app.swipeUp() }
        capture("point-history-statistics")
        print(app.debugDescription)
        XCTAssertTrue(cohort.isHittable)
    }

    func testFreePracticeRestartAppliesDraftOnConfirmation() {
        open("2D瞄准点")
        XCTAssertTrue(app.buttons["aimPointTraining.start"].waitForExistence(timeout:10))
        app.buttons["持续练习"].tap()
        app.buttons["training.range.straight"].tap()
        app.buttons["aimPointTraining.start"].tap(); app.selectTrainingView(trainingTitle)
        let submit = app.buttons["aimPointTraining.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout:40))
        let info = app.descendants(matching:.any).matching(identifier:"aimPointTraining.questionInfo").firstMatch
        XCTAssertFalse(info.label.contains("/15"))
        app.buttons["aimPointTraining.angleHint"].tap()
        let hint = app.descendants(matching:.any).matching(identifier:"aimPointTraining.angleHintText").firstMatch
        let degrees = hint.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
        XCTAssertTrue((0...10).contains(degrees.first ?? -1))
        submit.tap(); app.buttons["aimPointTraining.next"].tap()
        XCTAssertTrue(submit.waitForExistence(timeout:5))
        app.buttons["aimPointTraining.settings"].tap(); app.buttons["aimPointTraining.trainingSettings"].tap()
        app.buttons["15题"].tap()
        app.buttons["training.range.mixed"].tap()
        app.buttons["training.range.small"].tap()
        app.buttons["aimPointTraining.start"].tap(); app.selectTrainingView(trainingTitle)
        XCTAssertTrue(submit.waitForExistence(timeout:20))
        XCTAssertTrue(info.label.contains("1/15"))
        app.buttons["aimPointTraining.angleHint"].tap()
        let changed = hint.label.components(separatedBy: CharacterSet.decimalDigits.inverted).compactMap(Int.init)
        XCTAssertTrue((11...30).contains(changed.first ?? -1))
        capture("2D-point-restarted-with-new-range")
    }

    private func start(_ prefix: String, name: String) {
        let button = app.buttons[prefix + ".start"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        XCTAssertFalse(app.descendants(matching: .any).matching(identifier: prefix + ".scene").firstMatch.exists)
        XCTAssertTrue(app.staticTexts["训练量"].exists)
        for mode in ["持续练习", "15题"] {
            for _ in 0..<3 where !app.buttons[mode].isHittable { app.swipeDown() }
            app.buttons[mode].tap()
            capture(name + "-settings-" + mode)
            for id in ["training.cueDistance", "training.pocketDistance", "training.pockets"] {
                let condition = app.buttons[id]
                for _ in 0..<3 where !condition.isHittable { app.swipeUp() }
                XCTAssertTrue(condition.exists, "球形条件默认展开，可滚动到达")
                let content = ([condition] + condition.descendants(matching: .any).allElementsBoundByIndex)
                    .map { $0.label + " " + ($0.value as? String ?? "") }.joined(separator: " ")
                XCTAssertTrue(content.contains("综合"), condition.debugDescription)
            }
        }
        capture(name + "-settings")
        button.tap(); app.selectTrainingView(trainingTitle)
        if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
    }
    private func checkAngle(_ mode: String) {
        open(mode + "角度"); start("angleTraining", name: mode + "-angle")
        let answer = app.buttons["答题"]
        XCTAssertTrue(answer.waitForExistence(timeout: 40))
        capture(mode + "-angle-observe")
        let assist = app.buttons["angleTraining.assist"]
        assist.tap(); assist.tap()
        answer.tap(); app.buttons["取消"].tap()
        XCTAssertTrue(answer.exists)
        answer.tap(); app.buttons["2"].firstMatch.tap(); app.buttons["0"].firstMatch.tap(); app.buttons["提交"].tap()
        XCTAssertTrue(app.buttons["angleTraining.primaryAction"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["angleTraining.retry"].exists)
        XCTAssertFalse(app.buttons["重试"].exists)
        XCTAssertFalse(answer.exists)
        capture(mode + "-angle-result")
        app.buttons["angleTraining.primaryAction"].tap()
        XCTAssertTrue(app.staticTexts["2/15"].waitForExistence(timeout: 5))
        checkSettingsCancel(prefix: "angleTraining", action: answer)
        checkRotations(prefix: "angleTraining", action: answer, name: mode + "-angle")
        app.buttons["angleTraining.settings"].tap(); app.buttons["angleTraining.finish"].tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"training.summary").firstMatch.waitForExistence(timeout:5))
        capture(mode + "-angle-summary")
    }
    private func checkAimPoint(_ mode: String, nearLimit: Bool = false) {
        open(mode + "瞄准点", nearLimit: nearLimit)
        if nearLimit {
            // The free-tier fixture must stay in 15-question mode; free practice opens Pro.
            let start = app.buttons["aimPointTraining.start"]
            XCTAssertTrue(start.waitForExistence(timeout: 10)); start.tap(); app.selectTrainingView(trainingTitle)
            if UIDevice.current.userInterfaceIdiom == .pad { XCUIDevice.shared.orientation = .landscapeLeft }
        } else { start("aimPointTraining", name: mode + "-point") }
        let submit = app.buttons["aimPointTraining.submit"]
        XCTAssertTrue(submit.waitForExistence(timeout: 40))
        let hint = app.buttons["aimPointTraining.angleHint"]
        XCTAssertFalse(app.staticTexts["aimPointTraining.angleHintText"].exists)
        hint.tap()
        let hintText = app.descendants(matching:.any).matching(identifier:"aimPointTraining.angleHintText").firstMatch
        XCTAssertTrue(hintText.waitForExistence(timeout:3))
        let originalHint = hintText.label
        capture(mode + "-point-hint")
        let wheel = app.descendants(matching:.any).matching(identifier:"aimPointTraining.aimWheel").firstMatch
        wheel.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.4)).press(forDuration:0.1,
            thenDragTo:wheel.coordinate(withNormalizedOffset:CGVector(dx:0.5,dy:0.6)))
        XCTAssertEqual(hintText.label, originalHint, "提示不随用户方向改变")
        hint.tap()
        if mode == "3D" {
            let top = app.buttons["shotCamera.temporaryTopDown"]
            top.tap(); capture("3D-point-temporary"); top.tap()
        }
        let resultInfo = app.descendants(matching: .any).matching(identifier: "aimPointTraining.result").firstMatch
        let deviation = app.descendants(matching: .any).matching(identifier: "aimPointTraining.deviation").firstMatch
        XCTAssertFalse(resultInfo.exists, "The result must remain hidden before submission")
        XCTAssertFalse(deviation.exists)
        submit.tap()
        let comparison = app.descendants(matching: .any).matching(identifier: "aimCloseup.hud").firstMatch
        XCTAssertTrue(comparison.waitForExistence(timeout: 5))
        XCTAssertTrue(comparison.label.contains("橙线为目标方向"))
        // TP37 now shows grade/deviation and two separate route labels.
        // The retired combined cut-angle legend is not the answer contract.
        XCTAssertTrue(resultInfo.waitForExistence(timeout: 5))
        XCTAssertTrue(resultInfo.label.contains("评级"))
        XCTAssertTrue(deviation.exists)
        XCTAssertTrue(app.staticTexts["实际"].exists)
        XCTAssertTrue(app.staticTexts["目标"].exists)
        XCTAssertLessThanOrEqual(comparison.frame.width, 130, "沿用128pt圆形特写，AX边框允许像素取整")
        XCTAssertTrue(app.windows.firstMatch.frame.contains(comparison.frame))
        XCTAssertFalse(app.buttons["aimPointTraining.closeResultCloseup"].exists)
        capture(mode + "-point-answer-closeup")
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .portrait
            XCTAssertTrue(comparison.waitForExistence(timeout: 5))
            capture(mode + "-point-answer-closeup-portrait")
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        if nearLimit {
            XCTAssertFalse(app.buttons["training.restart"].exists, "末题先查看答案，不被总结覆盖")
            app.buttons["aimPointTraining.next"].coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
            XCTAssertTrue(app.buttons["training.restart"].waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["training.complete"].exists)
            capture("2D-point-quota-summary")
            return
        }
        let next = app.buttons["aimPointTraining.next"]
        XCTAssertTrue(next.waitForExistence(timeout:5))
        XCTAssertGreaterThanOrEqual(next.frame.width,44)
        XCTAssertGreaterThanOrEqual(next.frame.height,44)
        let info = app.descendants(matching:.any).matching(identifier:"aimPointTraining.questionInfo").firstMatch
        let result = info.label
        capture(mode + "-point-result")
        sleep(3)
        XCUIDevice.shared.press(.home)
        app.activate()
        // Activation can return before UIKit finishes restoring the forced landscape frame.
        sleep(2)
        capture(mode + "-point-resumed")
        XCTAssertEqual(info.label,result)
        XCTAssertTrue(comparison.exists, "后台返回保留本题标准点")
        XCTAssertTrue(next.exists); XCTAssertFalse(submit.exists, "结果不得定时切题或出杆")
        XCTAssertFalse(app.staticTexts["验证中"].exists)
        XCTAssertTrue(app.buttons["aimPointTraining.retry"].exists)
        XCTAssertTrue(app.buttons["aimPointTraining.retry"].isEnabled, "TP37 permits practice after the first answer")
        XCTAssertFalse(app.buttons["重试"].exists)
        next.tap()
        if nearLimit {
            XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"training.summary").firstMatch.waitForExistence(timeout:5))
            capture("2D-point-quota-summary")
            return
        }
        XCTAssertTrue(submit.waitForExistence(timeout:5))
        XCTAssertTrue(info.label.contains("2/15"))
        submit.tap()
        XCTAssertTrue(comparison.waitForExistence(timeout: 5))
        next.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        XCTAssertTrue(submit.waitForExistence(timeout: 5))
        XCTAssertTrue(info.label.contains("3/15"))
        XCTAssertFalse(comparison.exists, "下一题清理本题对照")
        checkSettingsCancel(prefix:"aimPointTraining",action:submit)
        checkRotations(prefix:"aimPointTraining",action:submit,name:mode + "-point")
        app.buttons["aimPointTraining.settings"].tap(); app.buttons["aimPointTraining.finish"].tap()
        XCTAssertTrue(app.descendants(matching:.any).matching(identifier:"training.summary").firstMatch.waitForExistence(timeout:5))
        capture(mode + "-point-summary")
    }

    private func checkSettingsCancel(prefix: String, action: XCUIElement) {
        app.buttons[prefix + ".settings"].tap()
        app.buttons[prefix + ".trainingSettings"].tap()
        XCTAssertTrue(app.buttons["training.range.straight"].waitForExistence(timeout:5))
        app.buttons["training.range.straight"].tap()
        app.buttons["training.settingsCancel"].tap()
        XCTAssertTrue(action.waitForExistence(timeout:5))
    }
    private func checkRotations(prefix: String, action: XCUIElement, name: String) {
        guard UIDevice.current.userInterfaceIdiom == .pad else { return }
        XCUIDevice.shared.orientation = .portrait; sleep(2)
        XCTAssertTrue(action.isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(action.frame))
        capture(name + "-portrait")
        XCUIDevice.shared.orientation = .landscapeLeft; sleep(2)
        XCTAssertTrue(action.isHittable); capture(name + "-landscape")
    }
}

extension SceneTrainingRulesUITests {
    func testSceneAngleLanguagesShowLastFreeQuestion() {
        for (code, daily, remaining) in [
            ("zh-Hans", "每日 5 题", "今日剩余 1 题"),
            ("zh-Hant", "每天 5 題", "今天剩餘 1 題"),
            ("en", "5 questions per day", "1 question left today")
        ] {
            XCUIDevice.shared.orientation = .portrait
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forceNonPremium", "-w7.forceDailyLimitNear",
                "-freeLayout.ephemeral", "-app.language.v1", code, "-pro.route=mergeAngle"
            ], environment: ["TABLE_PREFERENCES_TEST_DOMAIN": UUID().uuidString])
            defer { app.terminate() }
            app.maximizeTrainingTestWindow()
            let start = app.buttons["angleTraining.start"]
            guard start.waitForExistence(timeout: 30) else { return XCTFail("Missing angle settings") }
            let limit = app.staticTexts[daily].firstMatch
            let left = app.staticTexts[remaining].firstMatch
            for text in [limit, left] {
                XCTAssertTrue(text.waitForExistence(timeout: 6))
                XCTAssertTrue(text.isHittable && app.frame.contains(text.frame), text.debugDescription)
            }
            XCTAssertFalse(limit.frame.intersects(left.frame))
            let unlock = app.buttons["training.volume.unlock"].firstMatch
            XCTAssertTrue(unlock.isHittable)
            XCTAssertGreaterThanOrEqual(unlock.frame.width, 44)
            XCTAssertGreaterThanOrEqual(unlock.frame.height, 44)
            XCTAssertEqual(unlock.label, code == "en" ? "Unlock Pro" : (code == "zh-Hant" ? "解鎖 Pro" : "解锁 Pro"))
            XCTAssertTrue(start.isEnabled)
            let name = "language-angleTraining-" + code + "-free"
            capture(name)
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = name + "-tree"
            tree.lifetime = .keepAlways
            add(tree)
        }
    }

    func testSceneAngleLanguagesKeepGridAndFirstAnswer() throws {
        try checkSceneLanguages(aim: false)
    }

    func testSceneAimLanguagesKeepGridAndFirstAnswer() throws {
        try checkSceneLanguages(aim: true)
    }

    private func checkSceneLanguages(aim: Bool) throws {
        let prefix = aim ? "aimPointTraining" : "angleTraining"
        let route = aim ? "mergeAim" : "mergeAngle"
        let domain = UUID().uuidString
        var previousGrid: Bool?
        for (code, settings, angleTitle, aimTitle, active, target, grade, delta) in [
            ("zh-Hans", "训练设置", "角度练习", "瞄准点练习", "已开启", "目标袋", "评级", "误差"),
            ("zh-Hant", "訓練設定", "角度練習", "瞄準點練習", "已開啟", "目標袋", "評等", "誤差"),
            ("en", "Training settings", "Angle practice", "Aim point practice", "On", "Aim for the", "Grade", "Error")
        ] {
            XCUIDevice.shared.orientation = .portrait
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-freeLayout.ephemeral",
                "-trainingMerge.probe", "-app.language.v1", code, "-pro.route=" + route
            ] + (aim ? [] : ["-3dDrag.probe"]), environment: ["TABLE_PREFERENCES_TEST_DOMAIN": domain])
            defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
            app.maximizeTrainingTestWindow()
            func element(_ id: String) -> XCUIElement {
                app.descendants(matching: .any).matching(identifier: id).firstMatch
            }
            func evidence(_ stage: String) {
                let name = "language-" + prefix + "-" + code + "-" + stage
                let screenshot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                screenshot.name = name
                screenshot.lifetime = .keepAlways
                add(screenshot)
                let tree = XCTAttachment(string: app.debugDescription)
                tree.name = name + "-tree"
                tree.lifetime = .keepAlways
                add(tree)
            }
            func ready(_ button: XCUIElement) {
                let hit = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    button.exists && button.isHittable && button.isEnabled
                }, object: button)
                XCTAssertEqual(XCTWaiter.wait(for: [hit], timeout: 30), .completed, button.debugDescription)
            }
            func tap(_ id: String) {
                let button = app.buttons[id].firstMatch
                ready(button)
                button.tap()
            }
            func state() throws -> [String: Any] {
                let raw = element(aim ? "aimPoint.mergeState" : "angle.mergeState").value as? String
                return try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(raw?.data(using: .utf8))) as? [String: Any])
            }
            func angleBallFrames() throws -> (CGRect, [CGRect]) {
                let scene = element("angleTraining.scene")
                let data = try XCTUnwrap(scene.value as? String)
                let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(data.utf8)) as? [String: Any])
                let balls = try XCTUnwrap(json["balls"] as? [[String: Any]])
                XCTAssertEqual(balls.count, 2)
                let viewport = scene.frame
                let bounds = try balls.map { ball -> CGRect in
                    let pos = try XCTUnwrap(ball["screen"] as? [Double])
                    let diameter = CGFloat(try XCTUnwrap(ball["diameter"] as? Double))
                    XCTAssertGreaterThan(diameter, 0)
                    let x = viewport.minX + CGFloat(try XCTUnwrap(pos.first))
                    let y = viewport.minY + CGFloat(try XCTUnwrap(pos.dropFirst().first))
                    return CGRect(x: x - diameter/2, y: y - diameter/2, width: diameter, height: diameter)
                }.sorted { $0.minX < $1.minX }
                return (viewport, bounds)
            }
            let start = app.buttons[prefix + ".start"]
            ready(start)
            XCTAssertTrue(app.navigationBars[settings].waitForExistence(timeout: 10))
            evidence("settings")
            start.tap()
            XCTAssertTrue(start.waitForNonExistence(timeout: 180))
            let hintID = prefix + (aim ? ".angleHint" : ".assist")
            let hint = app.buttons[hintID]
            ready(hint)
            XCTAssertEqual(element("training.pageTitle").label, aim ? aimTitle : angleTitle)
            let initial = try state()
            if !aim {
                XCTAssertTrue(element("angleTraining.targetPocket").label.contains(target))
            }
            tap(prefix + ".settings")
            let grid = app.buttons["menu.tableGrid"]
            ready(grid)
            if let previousGrid { XCTAssertEqual(grid.isSelected, previousGrid, "Reopening in another language must preserve this page’s grid") }
            let expected = !grid.isSelected
            grid.tap()
            let changed = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                grid.exists && grid.isSelected == expected
            }, object: app)
            XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 8), .completed)
            previousGrid = expected
            evidence("menu")
            let trainingSettings = revealTableMenuItem(prefix + ".trainingSettings", in: app, capture: evidence)
            ready(trainingSettings)
            evidence("menu-trainingSettings")
            trainingSettings.tap()
            tap("training.settingsCancel")
            ready(hint)
            XCTAssertEqual(try state()["question"] as? String, initial["question"] as? String)
            if hint.value as? String != active { hint.tap() }
            XCTAssertEqual(hint.value as? String, active)
            if aim {
                let angle = element("aimPointTraining.angleHintText")
                XCTAssertTrue(angle.waitForExistence(timeout: 10))
                XCTAssertTrue(angle.label.contains("°"))
                evidence("hint")
                tap("aimPointTraining.submit")
            } else {
                tap("angleTraining.primaryAction")
                tap("angleKeypad.digit.2")
                tap("angleKeypad.digit.0")
                XCTAssertEqual(try state()["input"] as? String, "20")
                evidence("input")
                let prompt = element("angleTraining.targetPocket")
                XCTAssertTrue(prompt.label.contains(target))
                let first = app.buttons["angleKeypad.digit.1"].frame
                let last = app.buttons["angleKeypad.submit"].frame
                let cancel = app.buttons["angleKeypad.cancel"].frame
                for key in [first, last, cancel] {
                    XCTAssertGreaterThanOrEqual(key.width, 44)
                    XCTAssertGreaterThanOrEqual(key.height, 44)
                }
                // Include the rounded panel's actual insets, not just the digit hit targets.
                let panel = first.union(last).union(cancel).insetBy(dx: -12, dy: -8)
                XCTAssertFalse(prompt.frame.intersects(panel))
                XCTAssertTrue(app.frame.contains(prompt.frame))
                let (viewport, bounds) = try angleBallFrames()
                let item = XCTAttachment(string: "panel \(panel) prompt \(prompt.frame) balls \(bounds) viewport \(viewport)")
                item.name = "language-angleTraining-" + code + "-input-clearance"
                item.lifetime = .keepAlways
                add(item)
                // Generated questions vary. Only require clearance where a 220 pt panel fits.
                let left = try XCTUnwrap(bounds.first), right = try XCTUnwrap(bounds.last)
                if max(left.minX - viewport.minX - 4, viewport.maxX - right.maxX - 4,
                       floor(right.minX - 4) - ceil(left.maxX + 4)) >= 220 {
                    for ball in bounds {
                        XCTAssertFalse(panel.intersects(ball.insetBy(dx: -3, dy: -3)), "\(panel) vs \(ball)")
                    }
                }
                tap("angleKeypad.submit")
            }
            let result = element(prefix + ".result")
            XCTAssertTrue(result.waitForExistence(timeout: 20))
            XCTAssertTrue(result.label.contains(aim ? grade : delta), result.label)
            if !aim { XCTAssertTrue(result.label.contains("20°")) }
            evidence("result")
            if !aim {
                let readout = result.frame
                // Sample again after submit. The scene may have moved since the keypad was visible.
                let (viewport, balls) = try angleBallFrames()
                let attachment = XCTAttachment(string: "readout \(readout) balls \(balls) viewport \(viewport)")
                attachment.name = "language-angleTraining-" + code + "-result-clearance"
                attachment.lifetime = .keepAlways
                add(attachment)
                for ball in balls {
                    let dx = max(readout.minX - ball.midX, ball.midX - readout.maxX, 0)
                    let dy = max(readout.minY - ball.midY, ball.midY - readout.maxY, 0)
                    XCTAssertGreaterThanOrEqual(hypot(dx, dy) - ball.width / 2, 3, "\(readout) vs \(ball)")
                }
                for index in 0...2 {
                    let label = element("angleDiagram.label.\(index)")
                    XCTAssertTrue(label.waitForExistence(timeout: 5), "Missing angle annotation \(index)")
                    XCTAssertFalse(readout.insetBy(dx: -2, dy: -2).intersects(label.frame),
                                   "\(label.label) \(label.frame) overlaps \(readout)")
                }
            }
            let answered = try state()
            XCTAssertEqual(answered["question"] as? String, initial["question"] as? String)
            XCTAssertEqual(answered["answers"] as? Int, 1)
            XCTAssertEqual(answered["used"] as? Int, initial["used"] as? Int)
            if aim {
                tap("aimPointTraining.retry")
                tap("aimPointTraining.submit")
                XCTAssertTrue(result.waitForExistence(timeout: 20))
                XCTAssertEqual(try state()["answers"] as? Int, 1)
            }
            tap(prefix + ".settings")
            let finish = revealTableMenuItem(prefix + ".finish", in: app, capture: evidence)
            ready(finish)
            evidence("menu-finish")
            finish.tap()
            XCTAssertTrue(element("training.summary").waitForExistence(timeout: 15))
            evidence("summary")
        }
    }
}

extension SceneTrainingRulesUITests {
    func testSimplifiedLastSceneAngle() throws { try lastSceneQuestion("zh-Hans", aim: false) }
    func testTraditionalLastSceneAngle() throws { try lastSceneQuestion("zh-Hant", aim: false) }
    func testEnglishLastSceneAngle() throws { try lastSceneQuestion("en", aim: false) }
    func testSimplifiedLastSceneAim() throws { try lastSceneQuestion("zh-Hans", aim: true) }
    func testTraditionalLastSceneAim() throws { try lastSceneQuestion("zh-Hant", aim: true) }
    func testEnglishLastSceneAim() throws { try lastSceneQuestion("en", aim: true) }

    private func lastSceneQuestion(_ code: String, aim: Bool) throws {
        let prefix = aim ? "aimPointTraining" : "angleTraining"
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forceNonPremium", "-w7.forceDailyLimitNear", "-freeLayout.ephemeral",
            "-trainingMerge.probe", "-app.language.v1", code, "-pro.route=" + (aim ? "mergeAim" : "mergeAngle"),
            "-auth.deviceGuestID", UUID().uuidString, "-trainingQuota.testNamespace=" + UUID().uuidString
        ], environment: ["TABLE_PREFERENCES_TEST_DOMAIN": UUID().uuidString])
        defer { app.terminate(); XCUIDevice.shared.orientation = .portrait }
        app.maximizeTrainingTestWindow()
        func text(_ hans: String, _ hant: String, _ en: String) -> String {
            code == "en" ? en : (code == "zh-Hant" ? hant : hans)
        }
        func element(_ id: String) -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: id).firstMatch
        }
        func ready(_ id: String) -> XCUIElement {
            let button = app.buttons[id].firstMatch
            let enabled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                button.exists && button.isEnabled && button.isHittable
            }, object: button)
            XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 45), .completed, id)
            return button
        }
        func state() throws -> [String: Any] {
            let raw = try XCTUnwrap(element(aim ? "aimPoint.mergeState" : "angle.mergeState").value as? String)
            return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
        }
        func record(_ stage: String) {
            let name = "language-last-" + prefix + "-" + code + "-" + stage
            capture(name)
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = name + "-tree"
            tree.lifetime = .keepAlways
            add(tree)
        }
        let start = ready(prefix + ".start")
        XCTAssertTrue(app.staticTexts[text("今日剩余 1 题", "今天剩餘 1 題", "1 question left today")].exists)
        start.tap()
        XCTAssertTrue(start.waitForNonExistence(timeout: 180))
        let action = ready(aim ? "aimPointTraining.submit" : "angleTraining.primaryAction")
        let first = try state()
        let question = try XCTUnwrap(first["question"] as? String)
        let session = try XCTUnwrap(first["session"] as? String)
        XCTAssertFalse(question.isEmpty || session.isEmpty)
        func check(_ count: Int) throws {
            let current = try state()
            XCTAssertEqual(current["session"] as? String, session)
            XCTAssertEqual(current["question"] as? String, question)
            XCTAssertEqual(current["answers"] as? Int, count)
            XCTAssertEqual(current["used"] as? Int, 4 + count)
        }
        try check(0)
        action.tap()
        if !aim {
            let key = ready("angleKeypad.digit.9")
            for _ in 0..<3 { key.tap() }
            let readout = element("angleKeypad.readout")
            XCTAssertEqual(readout.label, "999°")
            XCTAssertFalse(app.buttons["angleKeypad.submit"].isEnabled)
            let range = app.staticTexts[text("范围 0° – 90°", "範圍 0° – 90°", "Range 0° – 90°")].firstMatch
            XCTAssertTrue(range.isHittable && app.frame.contains(range.frame))
            XCTAssertFalse(range.frame.intersects(readout.frame))
            try check(0)
            record("invalid")
            for _ in 0..<2 { app.buttons["angleKeypad.erase"].tap() }
            app.buttons["angleKeypad.digit.0"].tap()
            XCTAssertEqual(readout.label, "90°")
            ready("angleKeypad.submit").tap()
        }
        let result = element(prefix + ".result")
        XCTAssertTrue(result.waitForExistence(timeout: 20))
        let next = ready(aim ? "aimPointTraining.next" : "angleTraining.primaryAction")
        XCTAssertEqual(next.label, text("总结", "總結", "Summary"))
        XCTAssertFalse(element("training.summary").exists || element("subscription.close").exists)
        if !aim { XCTAssertTrue(result.label.contains("90°")) }
        try check(1)
        record("result")
        next.tap()
        let restart = ready("training.restart")
        XCTAssertEqual(restart.label, text("重新开始", "重新開始", "Restart"))
        XCTAssertEqual(ready("training.complete").label, text("完成", "完成", "Done"))
        let summary = element("training.summary")
        for caption in [text("题数", "題數", "Questions"), text("正确率", "答對率", "Percent correct"),
                        text("均差", "平均誤差", "Avg. error"), "1"] {
            XCTAssertTrue(summary.staticTexts[caption].exists, caption)
        }
        if !aim {
            XCTAssertTrue(element("angleTraining.questionInfo").staticTexts["1"].exists)
            XCTAssertFalse(result.exists, "The answer must not show through the summary metrics")
            XCTAssertFalse(element("angleTraining.targetPocket").exists)
        }
        try check(1)
        record("summary")
        restart.tap()
        let close = ready("subscription.close")
        XCTAssertEqual(close.label, text("关闭", "關閉", "Close"))
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 15))
        _ = ready("training.restart")
        XCTAssertTrue(summary.staticTexts["1"].exists)
        if !aim { XCTAssertFalse(result.exists || element("angleTraining.targetPocket").exists) }
        try check(1)
        record("returned")
    }
}
