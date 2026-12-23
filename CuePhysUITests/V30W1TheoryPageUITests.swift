import XCTest

/// v30 W1：试点两篇球理详情页（切线法则 / 风险报酬决策矩阵）的上线可点 + 渲染验收。
///
/// 返工 r1 追加：
/// - 断言四张页内说明图确实在页面上（T03 两张真台图 / T08 两张抽象图示）；
/// - 额外抓一张现有学页「瞄准原理」截图落同一目录，供风格并排对比（完成标准 k）。
///
/// 外观切换：事先 `xcrun simctl ui booted appearance light|dark`，再分别跑 light / dark 用例。
/// 截图落盘 `build/v30-w1-rework-screenshots/`。
final class V30W1TheoryPageUITests: XCTestCase {

    private let outDir = TheoryFigureEvidence.outputDirectory(
        fallback: "/Users/song/projects/13.billiard_trainer/build/v30-w1-rework-screenshots"
    )

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        app = XCUIApplication.launchClean(extraArgs: ["-v51.followSystemAppearance"])
    }

    func testV30W1_TheoryPagesLight() {
        openIndex()
        capturePage(pageID: "t03", title: "切线法则", suffix: "Light",
                    figureIdentifiers: ["theoryT03.tangentFigure", "theoryT03.pathsFigure"])
        capturePage(pageID: "t08", title: "风险报酬决策矩阵", suffix: "Light",
                    figureIdentifiers: ["theoryT08.zoneFigure", "theoryT08.flowFigure"])
    }

    func testV30W1_TheoryPagesDark() {
        openIndex()
        capturePage(pageID: "t03", title: "切线法则", suffix: "Dark",
                    figureIdentifiers: ["theoryT03.tangentFigure", "theoryT03.pathsFigure"])
        capturePage(pageID: "t08", title: "风险报酬决策矩阵", suffix: "Dark",
                    figureIdentifiers: ["theoryT08.zoneFigure", "theoryT08.flowFigure"])
    }

    /// 风格对比基准：现有文档学页「瞄准原理」首屏 + 一屏滚动。
    func testV30W1_ReferenceLearnPageLight() {
        app.switchTab(.angle)
        let learn = app.descendants(matching: .any)["angleHomeTab_基础"]
        XCTAssertTrue(learn.waitForExistence(timeout: 10), "练习 Tab「学」侧栏应出现")
        learn.tap()

        let card = app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == %@", "瞄准原理"))
            .firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 6), "「学」分组应有瞄准原理入口卡")
        card.tap()

        XCTAssertTrue(app.navigationBars["瞄准原理"].waitForExistence(timeout: 6))
        sleep(2)
        savePNG("reference-aimingPrinciple-top-Light")
        app.swipeUp()
        sleep(1)
        savePNG("reference-aimingPrinciple-mid-Light")
    }

    // MARK: - Steps

    private func openIndex() {
        XCTAssertTrue(TheoryIndexNavigation.openTheorySection(in: app))
    }

    /// 从理区网格进一篇详情页，取证后返回理区（v32.2：不再经索引页）。
    private func capturePage(pageID: String, title: String, suffix: String,
                             figureIdentifiers: [String]) {
        XCTAssertTrue(
            TheoryIndexNavigation.openPage(in: app, cardTitle: title, navigationTitle: title)
        )
        sleep(3)
        savePNG("theory-\(pageID)-top-\(suffix)")
        if pageID == "t03" {
            TheoryFigureEvidence.exerciseAngleSlider("theoryT03.thetaSlider", app: app, title: title)
        }

        for identifier in figureIdentifiers {
            captureTheoryFigure(identifier, app: app, navigationTitle: title,
                                fileStem: "theory-\(pageID)-figure-\(identifier.replacingOccurrences(of: ".", with: "-"))-\(suffix)",
                                outDir: outDir)
        }

        app.swipeUp()
        sleep(1)
        savePNG("theory-\(pageID)-mid-\(suffix)")

        app.swipeUp()
        sleep(1)
        savePNG("theory-\(pageID)-mid2-\(suffix)")

        for _ in 0..<6 { app.swipeUp() }
        sleep(1)
        savePNG("theory-\(pageID)-bottom-\(suffix)")

        XCTAssertTrue(
            app.staticTexts["常见误区"].exists,
            "\(pageID) 详情页应有常见误区卡"
        )
        XCTAssertTrue(
            app.staticTexts["相关页面"].exists,
            "\(pageID) 详情页页尾应有「相关页面」（对齐现有学页结构）"
        )

        app.navigationBars[title].buttons.firstMatch.tap()
        XCTAssertTrue(
            TheoryIndexNavigation.openTheorySection(in: app),
            "返回后应能再次打开理区"
        )
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", title))
                .firstMatch.waitForExistence(timeout: 6),
            "返回理区后应仍能看到「\(title)」卡"
        )
    }

    private func savePNG(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        try? shot.pngRepresentation.write(to: outDir.appendingPathComponent("\(name).png"))
    }
}

final class TheoryTangentSpinLanguageUITests: XCTestCase {
    func testSimplifiedTangentSpin() { checkRules("zh-Hans") }
    func testTraditionalTangentSpin() { checkRules("zh-Hant") }
    func testEnglishTangentSpin() { checkRules("en") }

    func testEnglishAimChartBack() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
            "-app.language.v1", "en", "-forcePremium", "-v51.followSystemAppearance"
        ])
        defer { app.terminate() }
        let tab = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Practice")).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 15))
        tab.tap()
        PracticeHomeNavigation.select("基础", in: app)
        let card = app.buttons["瞄准点对照表"].firstMatch
        for _ in 0..<6 where !card.waitForExistence(timeout: 1) || !card.isHittable {
            app.coordinate(withNormalizedOffset: .init(dx: 0.7, dy: 0.70))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: .init(dx: 0.7, dy: 0.35)))
        }
        XCTAssertTrue(card.isHittable)
        card.tap()
        let bar = app.navigationBars["Aim point chart"]
        XCTAssertTrue(bar.waitForExistence(timeout: 8))
        XCTAssertTrue(app.sliders["contactPointTable.thetaSlider"].firstMatch.waitForExistence(timeout: 8))
        checkEnglishBack(bar)
        captureEvidence("chart-back", code: "en", app: app)
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["angleHomeTab_基础"].waitForExistence(timeout: 8))
    }

    private func checkEnglishBack(_ bar: XCUIElement) {
        // The native previous-item title can otherwise collapse to a Chinese system fallback.
        let back = bar.buttons.matching(NSPredicate(format: "label == %@", "Back")).firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        XCTAssertEqual(bar.buttons.firstMatch.label, "Back")
        XCTAssertTrue(back.isHittable)
    }

    private func captureEvidence(_ name: String, code: String, app: XCUIApplication, element: XCUIElement? = nil) {
        // A dot in the control ID can be interpreted as the attachment extension by exporters.
        let scene = name.replacingOccurrences(of: ".", with: "-")
        let stem = "language-theory-spin-\(code)-\(scene)"
        let full = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        full.name = stem
        full.lifetime = .keepAlways
        add(full)
        if let element {
            let clip = XCTAttachment(screenshot: element.screenshot())
            clip.name = stem + "-detail"
            clip.lifetime = .keepAlways
            add(clip)
        }
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = stem + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func checkRules(_ code: String) {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        func localized(_ hans: String, _ hant: String, _ en: String) -> String {
            code == "en" ? en : (code == "zh-Hant" ? hant : hans)
        }
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
            "-app.language.v1", code, "-forcePremium", "-v51.followSystemAppearance"
        ])
        defer { app.terminate() }
        func evidence(_ name: String, element: XCUIElement? = nil) {
            captureEvidence(name, code: code, app: app, element: element)
        }
        func show(_ item: XCUIElement, in area: XCUIElement) {
            for _ in 0..<36 {
                if item.exists && item.isHittable { return }
                if item.exists && item.frame.midY < area.frame.midY {
                    area.swipeDown(velocity: .slow)
                } else {
                    area.swipeUp(velocity: .slow)
                }
            }
            XCTAssertTrue(item.isHittable, item.debugDescription)
        }
        let tab = localized("练习", "練習", "Practice")
        let practice = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", tab)).firstMatch
        XCTAssertTrue(practice.waitForExistence(timeout: 15))
        practice.tap()
        PracticeHomeNavigation.select("控球", in: app)
        let side = localized("最少加塞原则", "最少加塞原則", "Minimum sidespin")
        let tangent = localized("切线法则", "切線法則", "The tangent line")
        let spin = localized("旋转与加塞", "旋轉與加塞", "Cue ball spin")
        let notice = localized("正文和图说以简体中文显示。", "內文和圖說以簡體中文顯示。",
                               "The article text and diagrams are in Simplified Chinese.")
        let card = app.buttons["最少加塞原则"]
        let grid = app.scrollViews.allElementsBoundByIndex.filter { $0.exists }
            .max { $0.frame.width < $1.frame.width } ?? app
        show(card, in: grid)
        XCTAssertTrue(card.label.hasPrefix(side), card.label)
        card.tap()
        if !app.navigationBars[side].waitForExistence(timeout: 5), card.isHittable {
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
        }
        func inspect(_ id: String, title: String, labels: [String] = [], prefix: String? = nil) {
            let item = app.descendants(matching: .any).matching(identifier: id).firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 6), id)
            let viewport = TheoryFigureEvidence.viewport(of: app, navigationTitle: title)
            if item.frame.height > viewport.height - 8 {
                show(item, in: app.scrollViews.firstMatch)
                evidence(id + "-large")
            } else {
                let visible = TheoryFigureEvidence.scrollFullyIntoView(
                    item, app: app, navigationTitle: title, maxAttempts: 36
                )
                if !visible { evidence(id + "-position-failure") }
                XCTAssertTrue(visible, id)
                evidence(id, element: item)
            }
            if let prefix { XCTAssertTrue(item.label.hasPrefix(prefix), item.label) }
            for label in labels {
                let tag = item.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch
                XCTAssertTrue(tag.waitForExistence(timeout: 5), label)
                XCTAssertTrue(item.frame.insetBy(dx: -1, dy: -1).contains(tag.frame), label)
            }
        }
        func followLink(_ title: String) {
            let link = app.buttons[title]
            show(link, in: app.scrollViews.firstMatch)
            link.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            if code == "en" { checkEnglishBack(app.navigationBars[title]) }
        }
        XCTAssertTrue(app.navigationBars[side].waitForExistence(timeout: 8))
        if code == "en" { checkEnglishBack(app.navigationBars[side]) }
        XCTAssertFalse(app.staticTexts[notice].exists)
        XCTAssertTrue(app.staticTexts[localized(
            "先明确加塞的目的，再选需要的塞量", "先想清楚為什麼要加側旋，再決定加多少",
            "Decide what you need sidespin for before choosing how much to use"
        )].waitForExistence(timeout: 5))
        evidence("t09-header")
        inspect("theoryT09.errorFigure", title: side, prefix: localized(
            "出手看挤偏", "出桿時看母球偏移", "Look for squirt"
        ))
        inspect("theoryT09.levelFigure", title: side, prefix: localized(
            "加塞的选择顺序", "先看不加側旋的路線", "Start without sidespin."
        ))
        followLink(tangent)
        XCTAssertFalse(app.staticTexts[notice].exists)
        XCTAssertTrue(app.staticTexts[localized(
            "先找切线，再判断母球会怎样偏离", "先找切線，再看母球會往哪一側偏",
            "Find the tangent, then predict how the cue ball will turn"
        )].waitForExistence(timeout: 5))
        evidence("t03-header")
        let slider = app.sliders["theoryT03.thetaSlider"]
        show(slider, in: app.scrollViews.firstMatch)
        XCTAssertEqual(slider.value as? String, "30°")
        TheoryFigureEvidence.exerciseAngleSlider("theoryT03.thetaSlider", app: app, title: tangent)
        inspect("theoryT03.tangentFigure", title: tangent, labels: [
            localized("切线与连心线成 90°", "切線和球心連線成 90°", "The tangent is at 90° to the line of centers"),
            localized("母球", "母球", "Cue ball")
        ])
        inspect("theoryT03.pathsFigure", title: tangent, labels: [
            localized("母球沿切线离开，示意分离角 90°", "母球沿切線方向離開，示意分離角 90°",
                      "The cue ball leaves along the tangent, shown at 90°"),
            localized("母球带前旋，碰后向前弯", "母球帶前旋，碰球後往前彎", "Topspin bends the cue ball’s path forward"),
            localized("母球带后旋，碰后向后弯", "母球帶後旋，碰球後往後彎", "Backspin bends the cue ball’s path back")
        ])
        followLink(spin)
        TheoryFigureEvidence.exerciseAngleSlider("spinAndEnglish.thetaSlider", app: app, title: spin)
        let picker = app.segmentedControls["spinAndEnglish.spinPicker"]
        for (text, angle) in [(localized("斯登", "無前後旋", "Stun"), 90),
                              (localized("前旋", "前旋", "Topspin"), 60),
                              (localized("后旋", "後旋", "Backspin"), 120)] {
            let button = picker.buttons[text]
            show(button, in: app.scrollViews.firstMatch)
            button.tap()
            let description = localized("示意角", "示意角", "Guide") + " ≈ \(angle)°"
            let readout = app.staticTexts[description]
            XCTAssertTrue(readout.waitForExistence(timeout: 5))
            let diagram = app.descendants(matching: .any).matching(identifier: "spinAndEnglish.figure").firstMatch
            XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(diagram, app: app, navigationTitle: spin))
            if !TheoryFigureEvidence.viewport(of: app, navigationTitle: spin).contains(readout.frame) {
                evidence("diagram-\(angle)")
                XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(readout, app: app, navigationTitle: spin))
            }
            evidence("spin-\(angle)")
        }
        inspect("spinAndEnglish.tipFigure", title: spin, labels: [
            localized("高杆 → 前旋", "高桿 → 前旋", "High → topspin"),
            localized("低杆 → 后旋", "低桿 → 後旋", "Low → backspin")
        ])
        inspect("spinAndEnglish.miscueFigure", title: spin, labels: [
            localized("打点范围 ≤ 0.5R", "擊球點偏移 ≤ 0.5R", "Offset ≤ 0.5R")
        ])
        inspect("spinAndEnglish.cushionFigure", title: spin, labels: [
            localized("顺塞通常让反弹角更大", "順塞通常讓反彈角變大", "Running sidespin usually widens the rebound"),
            localized("逆塞通常让反弹角更小", "逆塞通常讓反彈角變小", "Reverse sidespin usually narrows the rebound")
        ])
        show(app.buttons[localized("瞄准方法", "瞄準方法", "Aiming methods")], in: app.scrollViews.firstMatch)
        evidence("spin-footer")
        for title in [spin, tangent, side] {
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            if code == "en" { checkEnglishBack(app.navigationBars[title]) }
            app.navigationBars[title].buttons.firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["angleHomeTab_控球"].waitForExistence(timeout: 8))
    }
}

final class TheorySidespinLinkLanguageUITests: XCTestCase {
    func testLessonLinksAndReturn() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        for code in ["zh-Hans", "zh-Hant", "en"] {
            func word(_ hans: String, _ hant: String, _ english: String) -> String {
                code == "en" ? english : (code == "zh-Hant" ? hant : hans)
            }
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
                "-app.language.v1", code, "-v51.followSystemAppearance"
            ])
            defer { app.terminate() }
            func save(_ stage: String) {
                let name = "language-spin-route-" + code + "-" + stage
                let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                shot.name = name
                shot.lifetime = .keepAlways
                add(shot)
                let tree = XCTAttachment(string: app.debugDescription)
                tree.name = name + "-tree"
                tree.lifetime = .keepAlways
                add(tree)
            }
            let tab = word("练习", "練習", "Practice")
            let practice = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", tab)).firstMatch
            XCTAssertTrue(practice.waitForExistence(timeout: 15))
            practice.tap()
            PracticeHomeNavigation.select("控球", in: app)
            let title = word("最少加塞原则", "最少加塞原則", "Minimum sidespin")
            let card = app.buttons["最少加塞原则"]
            let grid = app.scrollViews.allElementsBoundByIndex.filter { $0.exists }
                .max { $0.frame.width < $1.frame.width } ?? app
            for _ in 0..<12 {
                if card.exists && card.isHittable { break }
                grid.swipeUp(velocity: .slow)
            }
            XCTAssertTrue(card.isHittable && card.label.hasPrefix(title))
            card.tap()
            let article = app.navigationBars[title]
            if !article.waitForExistence(timeout: 5), card.isHittable {
                card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
            }
            XCTAssertTrue(article.waitForExistence(timeout: 8))
            let spin = word("旋转与加塞", "旋轉與加塞", "Cue ball spin")
            let prompt = word("先认清到球时的旋转", "先判斷母球碰球時的旋轉", "Identify the spin at contact")
            let question = word("挤偏、弧线、投掷在击球面上怎么对上",
                                "瞄準時，怎麼分辨母球起初的偏移、途中的彎曲和目標球受摩擦的偏轉？",
                                "How should you aim to allow for squirt, swerve and throw?")
            func follow(_ label: String, destination: String, heading: String, stage: String) {
                let link = stage == "adjust" ? app.buttons["theoryT09.aimingCorrection"] :
                    app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
                XCTAssertTrue(link.waitForExistence(timeout: 6))
                XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(link, app: app, navigationTitle: title, maxAttempts: 36))
                XCTAssertTrue(link.isHittable)
                XCTAssertEqual(link.label, label)
                if stage == "adjust" {
                    let caption = link.staticTexts.matching(NSPredicate(format: "label == %@", question)).firstMatch
                    XCTAssertTrue(caption.exists && link.frame.insetBy(dx: -1, dy: -1).contains(caption.frame))
                }
                save(stage + "-link")
                link.tap()
                let bar = app.navigationBars[destination]
                XCTAssertTrue(bar.waitForExistence(timeout: 8))
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", heading)).firstMatch.waitForExistence(timeout: 6))
                save(stage + "-open")
                bar.buttons.firstMatch.tap()
                XCTAssertTrue(article.waitForExistence(timeout: 8))
                XCTAssertTrue(bar.waitForNonExistence(timeout: 6))
                XCTAssertTrue(link.isHittable)
                save(stage + "-back")
            }
            let spinHeading = word("看打点，也要看碰球时的旋转", "看擊球點，也看碰球時的旋轉", "Check tip position and spin at contact")
            follow(prompt, destination: spin, heading: spinHeading, stage: "spin")
            let correction = word("瞄准修正", "瞄準修正", "Aiming adjustments")
            let adjustmentHeading = word("找到几何方向以后，还要看什么", "找到幾何瞄準方向後，還要看什麼？",
                                         "What changes after you find the geometric aim line?")
            follow(correction, destination: correction, heading: adjustmentHeading, stage: "adjust")
        }
    }
}
