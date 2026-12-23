import XCTest

/// v30 W4：流程与速查两篇（清台 5 步决策流程 / 清台速查手册）上线可点 + 页内说明图 +
/// Light/Dark 截图 + 索引页 12 条全部可进入 + 速查表逐条深链可达。
///
/// 配图取证走 `captureTheoryFigure`（X-v30-9 修复口径：滚到图完整可见 → 断言 frame
/// 落在可视区内 → 直接截该元素）。外观切换：事先
/// `xcrun simctl ui booted appearance light|dark`。截图落盘 `build/v30-w4-screenshots/`。
final class V30W4TheoryPageUITests: XCTestCase {

    private let outDir = TheoryFigureEvidence.outputDirectory(
        fallback: "/Users/song/projects/13.billiard_trainer/build/v30-w4-screenshots"
    )

    /// 索引页 12 条：id → 页名（与 `TheoryCatalog.entries` 逐字一致）。
    private let pageTitles: [(id: String, title: String)] = [
        ("t01", "30° 法则"),
        ("t02", "90° 法则"),
        ("t03", "切线法则"),
        ("t04", "母球速度分级"),
        ("t09", "最少加塞原则"),
        ("t05", "反向规划"),
        ("t06", "关键球原理"),
        ("t07", "球团管理"),
        ("t08", "风险报酬决策矩阵"),
        ("t10", "安全球三维度模型"),
        ("flow", "清台 5 步决策流程"),
        ("quickRef", "清台速查手册"),
    ]

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        app = XCUIApplication.launchClean(extraArgs: ["-v51.followSystemAppearance"])
    }

    // MARK: - 两篇页面 + 配图（Light / Dark）

    func testV30W4_TheoryPagesLight() {
        openIndex()
        capturePage(pageID: "flow", title: "清台 5 步决策流程", suffix: "Light",
                    figureIdentifiers: ["theoryFlow.stepsFigure", "theoryFlow.timeFigure"])
        capturePage(pageID: "quickRef", title: "清台速查手册", suffix: "Light",
                    figureIdentifiers: ["theoryQuickRef.routeFigure"])
        saveTheoryPNG(app.screenshot(), name: "theory-index-12published-Light", outDir: outDir)
    }

    func testV30W4_TheoryPagesDark() {
        openIndex()
        capturePage(pageID: "flow", title: "清台 5 步决策流程", suffix: "Dark",
                    figureIdentifiers: ["theoryFlow.stepsFigure", "theoryFlow.timeFigure"])
        capturePage(pageID: "quickRef", title: "清台速查手册", suffix: "Dark",
                    figureIdentifiers: ["theoryQuickRef.routeFigure"])
        saveTheoryPNG(app.screenshot(), name: "theory-index-12published-Dark", outDir: outDir)
    }

    // MARK: - 索引页 12 条全部可进入（完成标准 e）

    func testV30W4_AllTwelveIndexEntriesOpen() {
        openIndex()
        saveTheoryPNG(app.screenshot(), name: "theory-home-entries-top", outDir: outDir)

        for page in pageTitles {
            XCTAssertTrue(
                TheoryIndexNavigation.openPage(
                    in: app,
                    cardTitle: page.title,
                    navigationTitle: page.title
                ),
                "\(page.id) 应从理区卡进入「\(page.title)」"
            )
            app.navigationBars[page.title].buttons.firstMatch.tap()
            XCTAssertTrue(
                TheoryIndexNavigation.openTheorySection(in: app, section: "策略"),
                "从 \(page.id) 返回后应回到理区"
            )
        }
        saveTheoryPNG(app.screenshot(), name: "theory-home-entries-after-all", outDir: outDir)
    }

    // MARK: - 速查表逐条深链可达（完成标准 f）

    func testV30W4_QuickRefDeepLinksAllReachable() {
        openIndex()
        openPage(id: "quickRef", title: "清台速查手册")

        // 速查表上的 11 条深链（除本页外的 11 篇），逐条点开 → 校验页名 → 返回。
        let linked = pageTitles.filter { $0.id != "quickRef" }
        for target in linked {
            let link = app.descendants(matching: .any)["quickRefLink_\(target.id)"].firstMatch
            XCTAssertTrue(
                link.waitForExistence(timeout: 8),
                "速查表应有指向「\(target.title)」的深链条目"
            )
            scrollToHittable(link)
            link.tap()
            XCTAssertTrue(
                app.navigationBars[target.title].waitForExistence(timeout: 8),
                "速查表深链 \(target.id) 应进入「\(target.title)」"
            )
            saveTheoryPNG(
                app.screenshot(),
                name: "quickref-deeplink-\(target.id)",
                outDir: outDir
            )
            app.navigationBars[target.title].buttons.firstMatch.tap()
            XCTAssertTrue(
                app.navigationBars["清台速查手册"].waitForExistence(timeout: 8),
                "从 \(target.id) 返回后应回到速查手册"
            )
        }
    }

    // MARK: - Steps

    private func openIndex() {
        XCTAssertTrue(TheoryIndexNavigation.openTheorySection(in: app, section: "策略"))
    }

    private func openPage(id: String, title: String) {
        XCTAssertTrue(
            TheoryIndexNavigation.openPage(in: app, cardTitle: title, navigationTitle: title),
            "\(id) 应从理区卡进入「\(title)」"
        )
    }

    private func scrollToHittable(_ element: XCUIElement, maxSwipes: Int = 8) {
        var swipes = 0
        while !element.isHittable && swipes < maxSwipes {
            app.swipeUp()
            swipes += 1
            usleep(400_000)
        }
    }

    private func capturePage(pageID: String, title: String, suffix: String,
                             figureIdentifiers: [String]) {
        openPage(id: pageID, title: title)
        sleep(2)

        let topData = saveTheoryPNG(
            app.screenshot(), name: "theory-\(pageID)-top-\(suffix)", outDir: outDir
        )

        for identifier in figureIdentifiers {
            let stem = identifier.replacingOccurrences(of: ".", with: "-")
            let figureData = captureTheoryFigure(
                identifier,
                app: app,
                navigationTitle: title,
                fileStem: "theory-\(pageID)-figure-\(stem)-\(suffix)",
                outDir: outDir
            )
            XCTAssertNotEqual(figureData, topData, "\(identifier) 配图截图不应与页顶截图相同")
        }

        for _ in 0..<8 { app.swipeUp() }
        sleep(1)
        saveTheoryPNG(app.screenshot(), name: "theory-\(pageID)-bottom-\(suffix)", outDir: outDir)

        XCTAssertTrue(app.staticTexts["常见误区"].exists, "\(pageID) 应有常见误区卡")
        XCTAssertTrue(app.staticTexts["相关页面"].exists, "\(pageID) 页尾应有「相关页面」")

        app.navigationBars[title].buttons.firstMatch.tap()
        XCTAssertTrue(TheoryIndexNavigation.openTheorySection(in: app, section: "策略"))
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", title))
                .firstMatch.waitForExistence(timeout: 6),
            "返回理区后应仍能看到「\(title)」卡"
        )
    }
}

/// Physical article links with the current app language. Keep the original light/dark suite independent.
final class TheoryRoutineLanguageUITests: XCTestCase {
    func testSimplifiedRoutineAndReferences() { checkRoutine("zh-Hans") }
    func testTraditionalRoutineAndReferences() { checkRoutine("zh-Hant") }
    func testEnglishRoutineAndReferences() { checkRoutine("en") }

    func testSimplifiedFlowStepsAndRiskTable() { checkRoutine("zh-Hans", inspectSteps: true) }
    func testTraditionalFlowStepsAndRiskTable() { checkRoutine("zh-Hant", inspectSteps: true) }
    func testEnglishFlowStepsAndRiskTable() { checkRoutine("en", inspectSteps: true) }

    private func readSteps(_ app: XCUIApplication, title: String, word: (String, String, String) -> String,
                           capture: (String) -> Void) {
        let headings = [
            word("第 1 步 · 全桌扫描", "第 1 步 · 觀察全檯", "1 · Scan the table"),
            word("第 2 步 · 反向规划", "第 2 步 · 反向規劃", "2 · Plan backward"),
            word("第 3 步 · 风险评估", "第 3 步 · 評估風險", "3 · Assess the risk"),
            word("第 4 步 · 执行", "第 4 步 · 執行", "4 · Execute"),
            word("第 5 步 · 复盘", "第 5 步 · 回顧", "5 · Review")
        ]
        func text(_ label: String) -> XCUIElement {
            app.staticTexts.matching(NSPredicate(format: "label == %@", label)).firstMatch
        }
        let viewport = TheoryFigureEvidence.viewport(of: app, navigationTitle: title)
        func show(_ item: XCUIElement) {
            XCTAssertTrue(item.waitForExistence(timeout: 6))
            XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(item, app: app, navigationTitle: title, maxAttempts: 36))
            XCTAssertTrue(viewport.contains(item.frame), item.debugDescription)
        }
        for (index, label) in headings.enumerated() {
            let heading = text(label)
            show(heading)
            if index > 0 {
                XCTAssertGreaterThan(heading.frame.minY, text(headings[index - 1]).frame.maxY)
            }
            capture("step-" + String(index + 1))
            guard index == 2 else { continue }

            let first = text(word("重点看", "先看", "Check first"))
            let last = text(word("别只看", "別只看", "Look beyond"))
            let pressure = text(word("压力较大", "壓力較大", "Pressure"))
            let compare = text(word("再比较", "再比較", "Compare"))
            let control = text(word("实际执行把握", "實際把握", "Reliability"))
            let confidence = text(word("一时的信心", "一時的信心", "Confidence alone"))
            let blocked = text(word("会被挡住吗？", "會被擋住嗎？", "Could I get blocked?"))
            show(blocked)
            let top = heading.frame.maxY
            let bottom = first.frame.minY
            let numbers = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]+$"))
                .allElementsBoundByIndex.filter { (top..<bottom).contains($0.frame.midY) }
            XCTAssertEqual(numbers.map(\.label), ["1", "2", "3"])
            let prompts = [
                word("进得了吗？", "打得進嗎？", "Can I make it?"),
                word("走得到位吗？", "走得到位嗎？", "Can I get position?"),
                word("打不进的代价扛得住吗？", "打不進的代價能承受嗎？", "Can I afford the miss?")
            ]
            for (number, prompt) in zip(numbers, prompts) {
                let frame = text(prompt).frame
                XCTAssertEqual(number.frame.midY, frame.midY, accuracy: 2)
                XCTAssertLessThan(frame.maxY, blocked.frame.minY)
            }
            XCTAssertLessThan(blocked.frame.maxY, bottom)
            capture("checks")
            show(first)
            XCTAssertTrue(last.exists && pressure.exists && confidence.exists)
            let table = app.scrollViews.allElementsBoundByIndex.first {
                $0.frame.width < viewport.width && $0.frame.contains(first.frame)
            }
            if let table { show(table) }
            let visible = table?.frame ?? viewport
            let start = first.frame
            // Read the row label before it scrolls outside the accessibility viewport.
            let startRow = pressure.frame
            XCTAssertTrue(visible.contains(start) && visible.contains(startRow))
            capture("risk-first")
            if let table { table.swipeLeft(velocity: .slow) }
            capture("risk-last")
            XCTAssertTrue(visible.contains(last.frame) && visible.contains(confidence.frame))
            XCTAssertTrue(visible.contains(compare.frame) && visible.contains(control.frame))
            XCTAssertGreaterThan(last.frame.minX, compare.frame.maxX)
            XCTAssertEqual(start.minY, last.frame.minY, accuracy: 2)
            XCTAssertEqual(startRow.minY, confidence.frame.minY, accuracy: 2)
            XCTAssertEqual(control.frame.minY, confidence.frame.minY, accuracy: 2)
            if let table { table.swipeRight(velocity: .slow) }
            XCTAssertEqual(first.frame.minX, start.minX, accuracy: 1)
            XCTAssertTrue(visible.contains(pressure.frame))
            XCTAssertEqual(pressure.frame.minY, startRow.minY, accuracy: 2)
            capture("risk-back")
        }
    }

    private func checkRoutine(_ code: String, inspectSteps: Bool = false) {
        continueAfterFailure = false
        func word(_ hans: String, _ hant: String, _ english: String) -> String {
            code == "en" ? english : code == "zh-Hant" ? hant : hans
        }
        let reference = word("清台速查手册", "清檯速查手冊", "Runout quick reference")
        let flow = word("清台 5 步决策流程", "清檯決策 5 步驟", "5 steps to plan a runout")
        let targets = [
            ("flow", flow), ("t01", word("30° 法则", "30° 法則", "The 30° rule")),
            ("t02", word("90° 法则", "90° 法則", "The 90° rule")),
            ("t03", word("切线法则", "切線法則", "The tangent line")),
            ("t04", word("母球速度分级", "母球速度分級", "Cue ball speed levels")),
            ("t09", word("最少加塞原则", "最少加塞原則", "Minimum sidespin")),
            ("t05", word("反向规划", "反向規劃", "Planning backward")),
            ("t06", word("关键球原理", "關鍵球原理", "The key ball")),
            ("t07", word("球团管理", "處理球堆", "Managing clusters")),
            ("t08", word("风险报酬决策矩阵", "風險與回報決策表", "Risk and reward matrix")),
            ("t10", word("安全球三维度模型", "安全球的三個面向", "Three factors in safety play"))
        ]
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
            "-app.language.v1", code, "-forcePremium", "-v51.followSystemAppearance"
        ])
        defer { app.terminate() }

        func element(_ id: String) -> XCUIElement {
            app.descendants(matching: .any).matching(identifier: id).firstMatch
        }

        func capture(_ state: String) {
            let stem = "routine-\(code)-\(state)"
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            let tree = XCTAttachment(string: app.debugDescription)
            shot.name = stem
            tree.name = stem + "-tree"
            for item in [shot, tree] {
                item.lifetime = .keepAlways
                add(item)
            }
        }

        func reveal(_ target: XCUIElement, in area: XCUIElement) {
            for _ in 0..<20 {
                if target.exists && target.isHittable { return }
                if target.exists && target.frame.midY < area.frame.midY {
                    area.swipeDown(velocity: .slow)
                } else {
                    area.swipeUp(velocity: .slow)
                }
            }
            XCTAssertTrue(target.isHittable, target.debugDescription)
        }

        func showFigure(_ id: String, in article: String, prefix: String) {
            let figure = element(id)
            XCTAssertTrue(figure.waitForExistence(timeout: 8))
            XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(
                figure, app: app, navigationTitle: article, maxAttempts: 42), id)
            XCTAssertTrue(figure.label.hasPrefix(prefix), figure.label)
            capture(id)
        }

        let tab = word("练习", "練習", "Practice")
        let practice = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", tab)).firstMatch
        XCTAssertTrue(practice.waitForExistence(timeout: 15))
        practice.tap()
        PracticeHomeNavigation.select("策略", in: app)
        let area = app.scrollViews.allElementsBoundByIndex
            .filter { $0.exists }.max { $0.frame.width < $1.frame.width } ?? app
        let card = app.buttons["清台速查手册"]
        reveal(card, in: area)
        XCTAssertTrue(card.label.hasPrefix(reference), card.label)
        card.tap()
        let bar = app.navigationBars[reference]
        XCTAssertTrue(bar.waitForExistence(timeout: 8))
        XCTAssertFalse(element("theoryLanguageNotice_quickRef").exists)
        XCTAssertTrue(app.staticTexts[word("上场前，回想这些判断要点", "上檯前，先想想這些判斷重點", "A quick check before you play")].firstMatch.exists)
        if inspectSteps {
            let link = element("quickRefLink_flow")
            XCTAssertTrue(link.waitForExistence(timeout: 6))
            XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(link, app: app, navigationTitle: reference))
            XCTAssertTrue(link.isHittable)
            XCTAssertEqual(link.label, flow)
            let origin = link.frame
            capture("steps-link")
            link.tap()
            let article = app.navigationBars[flow]
            XCTAssertTrue(article.waitForExistence(timeout: 8))
            readSteps(app, title: flow, word: word, capture: capture)
            article.buttons.firstMatch.tap()
            XCTAssertTrue(bar.waitForExistence(timeout: 8))
            XCTAssertTrue(article.waitForNonExistence(timeout: 6))
            XCTAssertTrue(link.isHittable)
            XCTAssertEqual(link.frame.minY, origin.minY, accuracy: 1)
            capture("steps-back")
            return
        }
        showFigure("theoryQuickRef.routeFigure", in: reference,
                   prefix: word("五步流程", "觀察全檯", "Scan for clusters"))
        for (id, title) in targets {
            let link = element("quickRefLink_" + id)
            reveal(link, in: app)
            XCTAssertEqual(link.label, title)
            let summary = link.value as? String ?? ""
            XCTAssertFalse(summary.isEmpty, id)
            if code == "en" { XCTAssertNil(summary.range(of: #"\p{Han}"#, options: .regularExpression)) }
            if id == "t04" { XCTAssertTrue(summary.contains("9")) }
            link.tap()
            let target = app.navigationBars[title]
            XCTAssertTrue(target.waitForExistence(timeout: 8), title)
            XCTAssertFalse(element("theoryLanguageNotice_" + id).exists)
            if id == "flow" {
                showFigure("theoryFlow.stepsFigure", in: flow,
                           prefix: word("五步主链", "五個步驟", "Scan the table"))
                showFigure("theoryFlow.timeFigure", in: flow,
                           prefix: word("练习用时", "三種練習", "Three examples"))
                for seconds in [80, 43, 28] {
                    XCTAssertTrue(element("theoryFlow.timeFigure").label.contains(String(seconds)))
                    XCTAssertTrue(app.staticTexts["\(seconds) " + (code == "en" ? "s" : "秒")].firstMatch.exists)
                }
                let total = app.staticTexts[word("总计", "總計", "Total")].firstMatch
                reveal(total, in: app)
                capture("totals")
                let backLink = app.buttons[word("把五步压成一页带上场", "一頁掌握上場要用的五個步驟", "Take all five steps to the table on one page")].firstMatch
                reveal(backLink, in: app)
                backLink.tap()
                XCTAssertTrue(bar.waitForExistence(timeout: 8))
                bar.buttons.firstMatch.tap()
                XCTAssertTrue(target.waitForExistence(timeout: 8))
            }
            target.buttons.firstMatch.tap()
            XCTAssertTrue(bar.waitForExistence(timeout: 8))
        }
        let notes = app.staticTexts[word("分清这几个参照", "分清楚這些參照", "What the numbers mean")].firstMatch
        reveal(notes, in: app)
        XCTAssertTrue(app.staticTexts["33.7°"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts[word("5/7 与 2/7", "5/7 和 2/7", "5/7 and 2/7")].firstMatch.exists)
        capture("reference-values")
    }
}
