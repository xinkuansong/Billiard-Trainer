import XCTest

/// 问题集合 v3 §S3 瞄准点概念修正（G1）验收截图：
/// - 瞄准点训练页（P8.1–P8.6：水平线 / 无假想球红点 / 红色小瞄准点 / 占比放大 / 统计单行）；
/// - 2D 瞄准点训练页（P9.1：G1 垂线随瞄准线旋转 + 提交后正确瞄准点红点）；
/// - 瞄准原理页（G1 名词与配图口径）。
final class S3_AimPointUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication.launchClean()
    }

    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let att = XCTAttachment(screenshot: shot)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
    }

    @discardableResult
    private func switchAngleHomeTab(_ name: String) -> Bool {
        let seg = app.buttons["angleHomeTab_\(name)"]
        guard seg.waitForExistence(timeout: 4) else { return false }
        seg.tap(); usleep(600_000); return true
    }

    private func openCard(homeTab: String, title: String) -> Bool {
        app.switchTab(.angle)
        sleep(1)
        guard switchAngleHomeTab(homeTab) else { return false }
        let card = app.buttons[title]
        guard card.waitForExistence(timeout: 4) else { return false }
        card.tap()
        sleep(2)
        return true
    }

    /// P8：瞄准点训练页——出题态 + 提交后结果态。
    func testAimPointTrainingLayout() throws {
        guard openCard(homeTab: "准度", title: "瞄准点训练") else {
            XCTFail("未能进入瞄准点训练"); return
        }
        sleep(1)
        snap("s3-01-aimpoint-training-aiming")

        // Drag within the figure to inspect the tangent marker on both sides.
        let window = app.windows.firstMatch
        let center = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.44))
        center.press(forDuration: 0.1, thenDragTo:
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.43)))
        snap("s3-01b-aimpoint-training-left-contact")
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.32, dy: 0.43))
            .press(forDuration: 0.1, thenDragTo:
                window.coordinate(withNormalizedOffset: CGVector(dx: 0.68, dy: 0.43)))
        snap("s3-01c-aimpoint-training-right-contact")

        let submit = app.buttons["提交瞄准点"]
        if submit.waitForExistence(timeout: 4) {
            submit.tap()
            sleep(1)
            snap("s3-02-aimpoint-training-result")
        }
    }

    /// P9.1：2D 瞄准点训练——瞄准态（G1 垂线）+ 提交后（红线 + 正确瞄准点红点）。
    func testAimPointScene2DLayout() throws {
        guard openCard(homeTab: "准度", title: "2D 瞄准点训练") else {
            XCTFail("未能进入 2D 瞄准点训练"); return
        }
        sleep(2)
        snap("s3-03-aimpoint-2d-aiming")

        let submit = app.buttons["提交"]
        if submit.waitForExistence(timeout: 4) {
            submit.tap()
            sleep(1)
            snap("s3-04-aimpoint-2d-result")
        }
    }

    /// G1 文档：瞄准原理页名词系统配图（垂线 + 垂足红点）。
    func testAimingPrincipleG1Figure() throws {
        guard openCard(homeTab: "基础", title: "瞄准原理") else {
            XCTFail("未能进入瞄准原理"); return
        }
        sleep(2)
        snap("s3-05-aiming-principle-terms")
    }
}

final class AimingDocumentLanguageUITests: XCTestCase {
    private func open(_ card: String, in section: String, code: String) throws -> XCUIApplication {
        let domain = "aiming.localized." + UUID().uuidString
        let app = XCUIApplication.launchClean(
            extraArgs: ["-v50.inMemoryStore", "-forcePremium", "-app.language.v1", code],
            environment: ["BOARD_MEMORY_TEST_DOMAIN": domain, "TABLE_PREFERENCES_TEST_DOMAIN": domain])
        let tab = code == "en" ? "Practice" : code == "zh-Hant" ? "練習" : "练习"
        let practice = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", tab)).firstMatch
        XCTAssertTrue(practice.waitForExistence(timeout: 10))
        practice.tap()
        let category = app.buttons["angleHomeTab_" + section].firstMatch
        XCTAssertTrue(category.waitForExistence(timeout: 8))
        category.tap()
        let item = app.buttons[card].firstMatch
        for _ in 0..<6 where !item.waitForExistence(timeout: 1) || !item.isHittable {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.70))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.7, dy: 0.35)))
        }
        XCTAssertTrue(item.isHittable)
        item.tap()
        if code == "en", let name = ["瞄准点对照表": "chart", "瞄准原理": "principle", "瞄准方法": "methods",
                                    "瞄准修正": "correction", "浅谈凭感觉瞄准": "feel"][card] {
            let back = app.navigationBars.buttons.matching(NSPredicate(format: "label == %@", "Back")).firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 8), card)
            XCTAssertTrue(back.isHittable, card)
            capture(app, "language-aiming-back-" + name + "-en")
        }
        return app
    }

    private func capture(_ app: XCUIApplication, _ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = name
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        for evidence in [image, tree] {
            evidence.lifetime = .keepAlways
            add(evidence)
        }
    }

    // A full flick can take a short control above the navigation bar on SE.
    // Use the vertical margin to avoid the sliders and the horizontal chart.
    private func revealControl(_ item: XCUIElement, in app: XCUIApplication, named name: String,
                               verticalInset: CGFloat = 70, requireHit: Bool = true) throws {
        let window = app.windows.firstMatch
        let frame = window.frame
        let visible = frame.insetBy(dx: 0, dy: verticalInset)
        for _ in 0..<24 {
            let rect = item.exists ? item.frame : .null
            if !rect.isEmpty, visible.contains(rect), !requireHit || item.isHittable { return }
            let delta = rect.isEmpty ? frame.height / 3 : rect.midY - visible.midY
            let distance = min(abs(delta), frame.height / 2)
            let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: delta < 0 ? 0.24 : 0.76))
            start.press(forDuration: 0.08,
                        thenDragTo: start.withOffset(CGVector(dx: 0, dy: delta < 0 ? distance : -distance)),
                        withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        capture(app, name + "-unreachable")
        throw NSError(domain: "AimingDocument", code: 1,
                      userInfo: [NSLocalizedDescriptionKey: "Cannot reveal \(name): \(item)"])
    }

    private func dragThumb(_ slider: XCUIElement, from: CGFloat, to: CGFloat) {
        let start = slider.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.5))
        start.press(forDuration: 0.12, thenDragTo: slider.coordinate(withNormalizedOffset:
            CGVector(dx: to, dy: 0.5)), withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    func testGhostLanguageShowsOffsetSubmitFeedbackAndNext() throws {
        for (code, current, submit, full, next) in [
            ("zh-Hans", "当前偏移 0.0 mm", "提交瞄准点", "瞄厚了一点（偏移偏小）", "下一题"),
            ("zh-Hant", "目前偏移 0.0 mm", "送出瞄準點", "瞄得太厚，偏移不足", "下一題"),
            ("en", "Offset 0.0 mm", "Submit aim point", "Aimed too full. The offset is too small.", "Next")
        ] {
            let app = try open("假想球练习", in: "准度", code: code)
            defer { app.terminate() }
            func checkEnglishBack(returnToPractice: Bool = false) {
                guard code == "en" else { return }
                let bar = app.navigationBars["Ghost ball practice"].firstMatch
                let back = bar.buttons.matching(NSPredicate(format: "label == %@", "Back")).firstMatch
                guard back.waitForExistence(timeout: 5) else { return XCTFail("Missing English ghost ball back button") }
                XCTAssertEqual(bar.buttons.firstMatch.label, "Back")
                XCTAssertTrue(back.isHittable)
                guard returnToPractice else { return }
                back.tap()
                XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
                let category = app.buttons["angleHomeTab_准度"].firstMatch
                XCTAssertTrue(category.waitForExistence(timeout: 8))
                XCTAssertTrue(category.isSelected)
            }
            let offset = app.staticTexts["aimPointDiagram.offset"].firstMatch
            XCTAssertTrue(offset.waitForExistence(timeout: 8))
            XCTAssertEqual(offset.label, current)
            let action = app.buttons[submit].firstMatch
            for _ in 0..<4 where !action.isHittable { app.swipeUp() }
            XCTAssertTrue(action.isHittable)
            capture(app, "ghost-ready-" + code)
            checkEnglishBack()
            action.tap()
            XCTAssertTrue(app.staticTexts[full].firstMatch.waitForExistence(timeout: 6))
            let advance = app.buttons[next].firstMatch
            for _ in 0..<3 where !advance.isHittable { app.swipeUp() }
            capture(app, "ghost-result-" + code)
            checkEnglishBack()
            advance.tap()
            XCTAssertTrue(offset.waitForExistence(timeout: 5))
            XCTAssertEqual(offset.label, current)
            checkEnglishBack(returnToPractice: true)
        }
    }
}

extension AimingDocumentLanguageUITests {
    func testAimingAdjustmentsLanguagesShowLiveAxesAndThrow() throws {
        for (code, intro, speed, low, spin, heading) in [
            ("zh-Hans", "找到几何方向以后，还要看什么", "力度", "低杆", "左右塞", "投掷效应（Throw）"),
            ("zh-Hant", "找到幾何瞄準方向後，還要看什麼？", "力道", "低桿", "左右塞", "摩擦造成的目標球偏轉（Throw）"),
            ("en", "What changes after you find the geometric aim line?", "Speed", "Low", "Sidespin", "Object ball throw")
        ] {
            let app = try open("瞄准修正", in: "基础", code: code)
            defer { app.terminate() }
            XCTAssertTrue(app.staticTexts[intro].firstMatch.waitForExistence(timeout: 8))
            let velocity = app.sliders["aimingCorrection.velocitySlider"].firstMatch
            XCTAssertTrue(velocity.waitForExistence(timeout: 6))
            XCTAssertEqual(velocity.label, speed)
            let picker = app.segmentedControls["aimingCorrection.spinYPicker"].firstMatch
            let button = picker.buttons[low].firstMatch
            for _ in 0..<4 where !button.isHittable { app.swipeUp() }
            XCTAssertTrue(button.isHittable)
            button.tap()
            XCTAssertTrue(button.isSelected)
            let sidespin = app.sliders["aimingCorrection.spinXSlider"].firstMatch
            XCTAssertEqual(sidespin.label, spin)
            sidespin.adjust(toNormalizedSliderPosition: 0.75)
            capture(app, "adjustments-live-" + code)
            let section = app.staticTexts[heading].firstMatch
            for _ in 0..<7 where !section.isHittable { app.swipeUp() }
            XCTAssertTrue(section.isHittable)
            capture(app, "adjustments-throw-" + code)
        }
    }
}

extension AimingDocumentLanguageUITests {
    func testAimingByFeelLanguagesReachAllReferencesAndPractice() throws {
        for (code, heading, half, side, practice) in [
            ("zh-Hans", "一句「凭感觉」，省略了什么", "半球", "站位视角（3D）", "角度练习"),
            ("zh-Hant", "說「靠球感」時，省略了什麼？", "半顆球", "站位視角（3D）", "角度練習"),
            ("en", "What goes into aiming by feel?", "Half-ball hit", "At the table (3D)", "Angle practice")
        ] {
            let app = try open("浅谈凭感觉瞄准", in: "基础", code: code)
            defer { app.terminate() }
            func reveal(_ item: XCUIElement, _ page: String) {
                for _ in 0..<24 {
                    if item.exists, item.isHittable, app.frame.insetBy(dx: 0, dy: 76).contains(item.frame) {
                        capture(app, "language-feel-\(code)-\(page)")
                        return
                    }
                    app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.71))
                        .press(forDuration: 0.09, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.52, dy: 0.39)), withVelocity: .slow, thenHoldForDuration: 0.2)
                }
                XCTFail("Could not reveal \(page) in \(code)")
            }
            XCTAssertTrue(app.staticTexts[heading].firstMatch.waitForExistence(timeout: 10))
            capture(app, "language-feel-\(code)-intro")
            reveal(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@ AND label CONTAINS '30°'", half)).firstMatch, "hits")
            reveal(app.staticTexts[side].firstMatch, "perspective")
            let target = app.buttons[practice].firstMatch
            for _ in 0..<24 where !target.exists || !target.isHittable { app.swipeUp() }
            XCTAssertTrue(target.isHittable)
            capture(app, "language-feel-\(code)-practice")
            target.tap()
            XCTAssertTrue(target.waitForNonExistence(timeout: 10))
        }
    }
}

extension AimingDocumentLanguageUITests {
    func testAimChartLanguagesMoveBothSlidersAndKeepHalfBallReference() throws {
        for (code, heading, half, distance, table) in [
            ("zh-Hans", "拖动查看瞄准点与接触点", "半球", "到假想球的距离", "对照表"),
            ("zh-Hant", "拖曳比較瞄準點和接觸點", "半顆球", "到假想球的距離", "對照表"),
            ("en", "Compare the aim point and contact point", "Half-ball hit", "Distance to ghost ball", "Reference chart")
        ] {
            let app = try open("瞄准点对照表", in: "基础", code: code)
            defer { app.terminate() }
            XCTAssertTrue(app.staticTexts[heading].firstMatch.waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts[half].firstMatch.exists)
            let theta = app.sliders["contactPointTable.thetaSlider"].firstMatch
            try revealControl(theta, in: app, named: "language-chart-theta-" + code)
            XCTAssertTrue(theta.isHittable)
            XCTAssertEqual(theta.label, code == "en" ? "Cut angle" : "切角")
            capture(app, "language-chart-half-" + code)
            let value = theta.value as? String
            XCTAssertEqual(value, "30°")
            dragThumb(theta, from: 30.0 / 90.0, to: 0.75)
            XCTAssertNotEqual(theta.value as? String, value)
            let reading = try XCTUnwrap(theta.value as? String)
            XCTAssertTrue(reading.hasSuffix("°"))
            let degrees = try XCTUnwrap(Int(reading.dropLast()))
            XCTAssertTrue((31...90).contains(degrees))
            capture(app, "language-chart-cut-" + code)
            let slider = app.sliders["contactPointTable.estimationSlider"].firstMatch
            try revealControl(slider, in: app, named: "language-chart-slider-" + code)
            XCTAssertTrue(slider.isHittable)
            XCTAssertEqual(slider.label, distance)
            XCTAssertEqual(slider.value as? String, "0.55 m")
            dragThumb(slider, from: (0.55 - 0.30) / (1.60 - 0.30), to: 0.85)
            XCTAssertNotEqual(slider.value as? String, "0.55 m")
            let metres = try XCTUnwrap(slider.value as? String)
            XCTAssertTrue(metres.hasSuffix(" m"))
            let distanceValue = try XCTUnwrap(Double(metres.dropLast(2)))
            XCTAssertGreaterThan(distanceValue, 0.55)
            XCTAssertLessThanOrEqual(distanceValue, 1.60)
            capture(app, "language-chart-distance-" + code)
            let header = app.staticTexts[table].firstMatch
            try revealControl(header, in: app, named: "language-chart-header-" + code)
            XCTAssertTrue(header.isHittable)
            capture(app, "language-chart-table-" + code)
        }
    }

    func testAimingPrincipleLanguagesDistinguishAimPointAndContact() throws {
        for (code, heading, aim, contact, practice) in [
            ("zh-Hans", "先看清一杆球里的点和线", "瞄准点", "接触点", "角度预测"),
            ("zh-Hant", "先認識一桿球裡的點和線", "瞄準點", "接觸點", "預測角度"),
            ("en", "The points and lines of a shot", "Aim point", "Contact point", "Angle prediction")
        ] {
            let app = try open("瞄准原理", in: "基础", code: code)
            defer { app.terminate() }
            XCTAssertTrue(app.staticTexts[heading].firstMatch.waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts[aim].firstMatch.exists)
            XCTAssertTrue(app.staticTexts[contact].firstMatch.exists)
            capture(app, "aim-terms-" + code)
            let left = app.staticTexts[heading].firstMatch.frame.minX
            for figure in ["terms", "cut"] {
                let cue = app.staticTexts["aim.\(figure).cue"].firstMatch
                if figure == "cut" {
                    try revealControl(cue, in: app, named: "aim-cut-" + code, verticalInset: 230)
                    capture(app, "aim-cut-" + code)
                }
                XCTAssertTrue(cue.waitForExistence(timeout: 5))
                XCTAssertEqual(cue.label, code == "en" ? "Cue ball" : "母球")
                // The identifier is on the padded capsule (15 pt high), outside its 12 pt text.
                let bounds = cue.frame
                XCTAssertGreaterThanOrEqual(bounds.height, 14.5)
                XCTAssertGreaterThanOrEqual(bounds.minX - left, 3.5, "\(figure) \(code)")
                XCTAssertTrue(app.windows.firstMatch.frame.contains(cue.frame))
            }
            let exercise = app.buttons[practice].firstMatch
            for _ in 0..<24 {
                if exercise.exists && exercise.isHittable { break }
                app.swipeUp()
            }
            XCTAssertTrue(exercise.isHittable)
            capture(app, "aim-practice-" + code)
            exercise.tap()
            XCTAssertTrue(exercise.waitForNonExistence(timeout: 8))
            let quiz = app.navigationBars[practice]
            XCTAssertTrue(quiz.waitForExistence(timeout: 8))
            capture(app, "language-quiz-lesson-" + code)
            let parent = code == "en" ? "How aiming works" : code == "zh-Hant" ? "瞄準原理" : "瞄准原理"
            XCTAssertEqual(quiz.buttons.firstMatch.label, parent)
            quiz.buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars[parent].waitForExistence(timeout: 8))
            XCTAssertTrue(exercise.waitForExistence(timeout: 5))
            XCTAssertTrue(exercise.isHittable)
            capture(app, "language-quiz-return-" + code)
        }
    }
}

extension AimingDocumentLanguageUITests {
    func testAimingMethodsLanguagesKeepTrialAndReplayIndependent() throws {
        for (code, heading, trial, tangent, thin, play) in [
            ("zh-Hans", "三种常用瞄准法", "试瞄角 φ", "✓ 相切 · 切点 = 接触点 Q", "太薄 · 管道相离", "重播碰合过程"),
            ("zh-Hant", "三種常用瞄準法", "試瞄角 φ", "✓ 相切，兩管在接觸點 Q 相碰", "太薄，管道分開", "重播兩點碰合的過程"),
            ("en", "Three ways to aim", "Trial angle φ", "✓ Paths touch at Q", "Too thin · Paths separate", "Replay the contact")
        ] {
            let app = try open("瞄准方法", in: "基础", code: code)
            defer { app.terminate() }
            XCTAssertTrue(app.staticTexts[heading].firstMatch.waitForExistence(timeout: 8))
            let theta = app.sliders["aimingMethods.thetaSlider"].firstMatch
            let original = try XCTUnwrap(theta.value as? String)
            XCTAssertEqual(original, "30°")
            let local = app.sliders["aimingMethods.pipe.trialSlider"].firstMatch
            try revealControl(local, in: app, named: "methods-trial-" + code)
            XCTAssertTrue(local.isHittable)
            XCTAssertEqual(local.label, trial)
            XCTAssertEqual(local.value as? String, "30°")
            XCTAssertTrue(app.staticTexts[tangent].firstMatch.exists)
            capture(app, "methods-tangent-" + code)
            dragThumb(local, from: (30.0 - 5) / (75 - 5), to: 0.72)
            let reading = try XCTUnwrap(local.value as? String)
            XCTAssertTrue(reading.hasSuffix("°"))
            let angle = try XCTUnwrap(Int(reading.dropLast()))
            XCTAssertTrue((31...75).contains(angle))
            XCTAssertTrue(app.staticTexts[thin].firstMatch.waitForExistence(timeout: 5))
            XCTAssertEqual(theta.value as? String, original)
            capture(app, "methods-trial-" + code)
            let replay = app.buttons["aimingMethods.contact.play"].firstMatch
            try revealControl(replay, in: app, named: "methods-replay-" + code)
            XCTAssertTrue(replay.isHittable)
            XCTAssertEqual(replay.label, play)
            assertLanguageHitTarget(replay.frame, replay.label)
            replay.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.15)).tap()
            let cue = app.staticTexts["aimingMethods.contact.cue"].firstMatch
            let aim = app.staticTexts["aimingMethods.contact.aim"].firstMatch
            XCTAssertTrue(cue.exists && aim.exists)
            XCTAssertGreaterThanOrEqual(cue.frame.minY - aim.frame.maxY, 4, code)
            capture(app, "methods-replay-" + code)
        }
    }
}

extension AimingDocumentLanguageUITests {
    func testParallelLabelsSimplified() throws {
        try checkParallelLabels("zh-Hans", prefix: "当前 ", labels: [
            "母球", "接触点连线 Pc→Pt", "Q（点对称）", "瞄准线（平行）", "假想球 G"
        ])
    }

    func testParallelLabelsTraditional() throws {
        try checkParallelLabels("zh-Hant", prefix: "目前 ", labels: [
            "母球", "接觸點連線 Pc→Pt", "Q（對稱中心）", "瞄準線（平行）", "假想球 G"
        ])
    }

    func testParallelLabelsEnglish() throws {
        try checkParallelLabels("en", prefix: "", labels: [
            "Cue ball", "Pc→Pt", "Q · Midpoint", "Parallel aim", "Ghost G"
        ])
    }

    private func checkParallelLabels(_ code: String, prefix: String, labels: [String]) throws {
        let app = try open("瞄准方法", in: "基础", code: code)
        defer { app.terminate() }
        let slider = app.sliders["aimingMethods.thetaSlider"].firstMatch
        let id = "aimingMethods.parallel.figure"
        let figure = app.images[id].firstMatch
        let titles = app.staticTexts.matching(identifier: "aimingMethods.sectionTheta")
        XCTAssertTrue(slider.waitForExistence(timeout: 8))
        var previous: CGFloat = 30
        for angle in [30, 5, 75] {
            let name = "parallel-" + code + "-" + String(angle)
            if angle != 30 {
                try revealControl(slider, in: app, named: name + "-cut")
                dragThumb(slider, from: (previous - 5) / 70, to: angle == 5 ? 0 : 1)
            }
            previous = CGFloat(angle)
            let value = String(angle) + "°"
            XCTAssertEqual(slider.value as? String, value)
            XCTAssertEqual(titles.allElementsBoundByIndex.map { $0.label },
                           Array(repeating: prefix + "θ = " + value, count: 4))
            try revealControl(figure, in: app, named: name, requireHit: false)
            capture(app, name)
            let bounds = figure.frame
            let tags = app.staticTexts.matching(identifier: id).allElementsBoundByIndex
            var occupied = [String: CGRect]()
            for label in labels + ["Pc", "Pt"] {
                let tag = try XCTUnwrap(tags.first { $0.label == label }, name + " " + label)
                // Include BTFigureTag's capsule padding, beyond the text in the AX frame.
                let rect = tag.frame.insetBy(dx: -5, dy: -1.5)
                XCTAssertTrue(bounds.contains(rect), name + " " + label)
                for (other, frame) in occupied {
                    XCTAssertFalse(frame.intersects(rect), name + " " + other + " / " + label)
                }
                occupied[label] = rect
            }
        }
    }
}

extension AimingDocumentLanguageUITests {
    func testCorrectionLabelsSimplified() throws {
        try checkCorrectionLabels("zh-Hans", low: "低杆", aim: "瞄准线", path: "实际轨迹")
    }

    func testCorrectionLabelsTraditional() throws {
        try checkCorrectionLabels("zh-Hant", low: "低桿", aim: "瞄準線", path: "實際路線")
    }

    func testCorrectionLabelsEnglish() throws {
        try checkCorrectionLabels("en", low: "Low", aim: "Aim line", path: "Actual path")
    }

    private func checkCorrectionLabels(_ code: String, low: String, aim: String, path: String) throws {
        let app = try open("瞄准修正", in: "基础", code: code)
        defer { app.terminate() }
        let picker = app.segmentedControls["aimingCorrection.spinYPicker"].firstMatch
        let lowTip = picker.buttons[low].firstMatch
        let spin = app.sliders["aimingCorrection.spinXSlider"].firstMatch
        try revealControl(lowTip, in: app, named: "correction-height-" + code)
        lowTip.tap()
        XCTAssertTrue(lowTip.isSelected)
        try revealControl(spin, in: app, named: "correction-spin-" + code)
        spin.adjust(toNormalizedSliderPosition: 0.75)
        XCTAssertTrue((spin.value as? String)?.contains("+") == true)
        capture(app, "correction-input-" + code)
        for (section, count) in [("delta", 1), ("throw", 7), ("thickness", 3), ("english", 4), ("compare", 3)] {
            let id = "aimingCorrection." + section + "Figure"
            let figure = app.images[id].firstMatch
            let name = "correction-" + section + "-" + code
            try revealControl(figure, in: app, named: name, requireHit: false)
            capture(app, name)
            let bounds = figure.frame
            // AX reports screen coordinates, including display scaling on the mini.
            let scale = bounds.height / (section == "english" ? 280 : 260)
            let tags = app.staticTexts.matching(identifier: id).allElementsBoundByIndex
            var occupied = [String: CGRect]()
            for tag in tags where tag.label != "1" {
                let label = tag.label
                let rect = tag.frame.insetBy(dx: -5 * scale, dy: -1.5 * scale)
                XCTAssertTrue(bounds.contains(rect), name + " " + label)
                for (other, frame) in occupied {
                    XCTAssertFalse(frame.intersects(rect), name + " " + label + " / " + other)
                }
                occupied[label] = rect
            }
            XCTAssertEqual(occupied.count, count, name)
            if section == "throw" {
                let ball = try XCTUnwrap(tags.first { $0.label == "1" }).frame
                let radius = bounds.height * 0.028575 / 0.28
                let object = CGPoint(x: ball.midX, y: ball.midY)
                // The ghost caption is anchored below the dashed circle. Recover its
                // center independently so an off-center crop cannot hide an overlap.
                let caption = try XCTUnwrap(occupied[code == "en" ? "Ghost ball" : "假想球"])
                let ghost = CGPoint(x: caption.midX, y: caption.midY - radius - 14 * scale)
                XCTAssertEqual(hypot(object.x - ghost.x, object.y - ghost.y), 2 * radius, accuracy: 1, name)
                XCTAssertEqual((object.x + ghost.x) / 2, bounds.midX, accuracy: 1, name)
                XCTAssertEqual((object.y + ghost.y) / 2, bounds.midY, accuracy: 1, name)
                for center in [object, ghost] {
                    for (label, rect) in occupied {
                        let dx = max(0, abs(rect.midX - center.x) - rect.width / 2)
                        let dy = max(0, abs(rect.midY - center.y) - rect.height / 2)
                        XCTAssertGreaterThan(hypot(dx, dy), radius, name + " " + label)
                    }
                }
            }
            if section == "english" {
                XCTAssertNotNil(occupied[aim])
                XCTAssertNotNil(occupied[path])
            }
        }
    }
}
