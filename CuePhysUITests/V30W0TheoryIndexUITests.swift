import XCTest

/// v30 W0 / v32.2：理区每篇一卡直达详情（不再经「球理」索引总卡）。
///
/// 外观切换：事先 `xcrun simctl ui booted appearance light|dark`，再分别跑 light / dark 用例。
/// 截图落盘 `build/v30-w0-screenshots/`。
final class V30W0TheoryIndexUITests: XCTestCase {

    private let outDir = URL(
        fileURLWithPath: "/Users/song/projects/13.billiard_trainer/build/v30-w0-screenshots"
    )

    /// 与 `TheoryCatalog` 已上线条目标题一致（accessibilityIdentifier = title）。
    private let publishedCardTitles = [
        "30° 法则",
        "90° 法则",
        "切线法则",
        "母球速度分级",
        "最少加塞原则",
        "反向规划",
        "关键球原理",
        "球团管理",
        "风险报酬决策矩阵",
        "安全球三维度模型",
        "清台 5 步决策流程",
        "清台速查手册",
    ]

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        app = XCUIApplication.launchClean()
    }

    func testV30W0_TheoryIndexLight() {
        captureAndVerify(suffix: "Light")
    }

    func testV30W0_TheoryIndexDark() {
        captureAndVerify(suffix: "Dark")
    }

    private func captureAndVerify(suffix: String) {
        app.switchTab(.angle)

        // 学区不应有球理总卡，也不应有定理卡（定理只在理区）。
        let learn = app.descendants(matching: .any)["angleHomeTab_基础"]
        XCTAssertTrue(learn.waitForExistence(timeout: 10), "练习 Tab「学」侧栏应出现")
        learn.tap()
        sleep(1)
        savePNG("practice-learn-no-theory-card-\(suffix)")
        XCTAssertFalse(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", "球理"))
                .firstMatch.exists,
            "学区不应再有球理入口卡"
        )
        XCTAssertFalse(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", "切线法则"))
                .firstMatch.exists,
            "学区不应出现理区定理卡"
        )

        XCTAssertTrue(TheoryIndexNavigation.openTheorySection(in: app))
        sleep(1)
        // 首页不再放「球理」总卡。
        XCTAssertFalse(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", "球理"))
                .firstMatch.exists,
            "理区不应再有「球理」索引总卡（v32.2）"
        )
        savePNG("practice-theory-grid-\(suffix)")

        // 12 张已上线卡均可定位（必要时滚动）。
        for title in publishedCardTitles {
            PracticeHomeNavigation.select(PracticeHomeNavigation.section(for: title), in: app)
            let card = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", title))
                .firstMatch
            var scrolls = 0
            while !card.exists, scrolls < 10 {
                app.swipeUp(velocity: .slow)
                scrolls += 1
            }
            XCTAssertTrue(card.waitForExistence(timeout: 3), "理区应有卡片「\(title)」")
        }
        savePNG("practice-theory-grid-scrolled-\(suffix)")

        // 点一篇直达详情（不再经索引页）。
        XCTAssertTrue(
            TheoryIndexNavigation.openPage(
                in: app,
                cardTitle: "切线法则",
                navigationTitle: "切线法则"
            )
        )
        sleep(1)
        savePNG("theory-t03-from-home-\(suffix)")
    }

    /// 12 篇全部上线：理区卡数与清单一致（替代旧「索引页无置灰行」断言）。
    func testV30W4_NoUpcomingEntriesRemain() {
        XCTAssertEqual(publishedCardTitles.count, 12, "v30 W4 起应有 12 张理区卡")
        XCTAssertTrue(TheoryIndexNavigation.openTheorySection(in: app))
        for title in publishedCardTitles {
            PracticeHomeNavigation.select(PracticeHomeNavigation.section(for: title), in: app)
            let card = app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", title))
                .firstMatch
            var scrolls = 0
            while !card.exists, scrolls < 10 {
                app.swipeUp(velocity: .slow)
                scrolls += 1
            }
            XCTAssertTrue(card.exists, "理区应有「\(title)」")
        }
        savePNG("theory-home-12-cards")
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

final class TheoryNavigationLanguageUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
    }

    func testSimplifiedTheoryNavigation() { checkCatalog("zh-Hans", tab: "练习", notice: nil) }
    func testTraditionalTheoryNavigation() { checkCatalog("zh-Hant", tab: "練習", notice: "內文和圖說以簡體中文顯示。") }
    func testEnglishTheoryNavigation() { checkCatalog("en", tab: "Practice", notice: "The article text and diagrams are in Simplified Chinese.") }

    func testTraditionalSafetyPlacement() {
        checkCatalog("zh-Hant", tab: "練習", notice: "內文和圖說以簡體中文顯示。", safetyOnly: true)
    }

    func testEnglishSafetyEscapes() {
        checkCatalog("en", tab: "Practice", notice: "The article text and diagrams are in Simplified Chinese.", safetyOnly: true)
    }

    func testSimplifiedRiskSafetyLinks() { checkCatalog("zh-Hans", tab: "练习", notice: nil, linksOnly: true) }
    func testTraditionalRiskSafetyLinks() { checkCatalog("zh-Hant", tab: "練習", notice: nil, linksOnly: true) }
    func testEnglishRiskSafetyLinks() { checkCatalog("en", tab: "Practice", notice: nil, linksOnly: true) }

    private func checkCatalog(_ code: String, tab: String, notice: String?, safetyOnly: Bool = false,
                              linksOnly: Bool = false) {
        let pages: [(id: String, stable: String, traditional: String, english: String)] = [
            ("t01", "30° 法则", "30° 法則", "The 30° rule"),
            ("t02", "90° 法则", "90° 法則", "The 90° rule"),
            ("t03", "切线法则", "切線法則", "The tangent line"),
            ("t04", "母球速度分级", "母球速度分級", "Cue ball speed levels"),
            ("t09", "最少加塞原则", "最少加塞原則", "Minimum sidespin"),
            ("t05", "反向规划", "反向規劃", "Planning backward"),
            ("t06", "关键球原理", "關鍵球原理", "The key ball"),
            ("t07", "球团管理", "處理球堆", "Managing clusters"),
            ("t08", "风险报酬决策矩阵", "風險與回報決策表", "Risk and reward matrix"),
            ("t10", "安全球三维度模型", "安全球的三個面向", "Three factors in safety play"),
            ("flow", "清台 5 步决策流程", "清檯決策 5 步驟", "5 steps to plan a runout"),
            ("quickRef", "清台速查手册", "清檯速查手冊", "Runout quick reference")
        ]
        let titles = Dictionary(uniqueKeysWithValues: pages.map {
            ($0.id, code == "en" ? $0.english : (code == "zh-Hant" ? $0.traditional : $0.stable))
        })
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
            "-app.language.v1", code, "-forcePremium", "-v51.followSystemAppearance"
        ])
        defer { app.terminate() }

        func evidence(_ step: String) {
            let name = "language-theory-nav-\(code)-\(step)"
            let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            shot.name = name
            shot.lifetime = .keepAlways
            add(shot)
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = name + "-tree"
            tree.lifetime = .keepAlways
            add(tree)
        }
        func reveal(_ element: XCUIElement, in area: XCUIElement) {
            for _ in 0..<12 {
                if element.exists && element.isHittable { return }
                if element.exists && element.frame.midY < area.frame.midY {
                    area.swipeDown(velocity: .slow)
                } else {
                    area.swipeUp(velocity: .slow)
                }
            }
            XCTAssertTrue(element.isHittable, element.debugDescription)
        }

        let practice = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", tab)).firstMatch
        XCTAssertTrue(practice.waitForExistence(timeout: 15))
        practice.tap()
        var current = ""
        for page in pages where !safetyOnly || page.id == "t10" {
            if linksOnly && page.id != "t08" { continue }
            let section = PracticeHomeNavigation.section(for: page.stable)
            if section != current {
                PracticeHomeNavigation.select(section, in: app)
                current = section
            }
            let area = app.scrollViews.allElementsBoundByIndex
                .filter { $0.exists }.max { $0.frame.width < $1.frame.width } ?? app
            let card = app.buttons[page.stable]
            reveal(card, in: area)
            let title = titles[page.id]!
            XCTAssertTrue(card.label.hasPrefix(title), card.label)
            let bar = app.navigationBars[title]
            card.tap()
            if !bar.waitForExistence(timeout: 5), card.isHittable {
                card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
            }
            XCTAssertTrue(bar.waitForExistence(timeout: 8), page.id)
            XCTAssertFalse(app.staticTexts[notice ?? "正文和图说以简体中文显示。"].exists, page.id)
            if linksOnly {
                func copy(_ hans: String, _ hant: String, _ english: String) -> String {
                    code == "en" ? english : (code == "zh-Hant" ? hant : hans)
                }
                func footer(_ label: String, detail: String, stage: String) -> XCUIElement {
                    let link = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
                    let window = app.windows.firstMatch
                    let scroll = app.scrollViews.firstMatch
                    let visible = window.frame.intersection(scroll.frame)
                    for _ in 0..<14 {
                        if link.exists && link.isHittable && visible.contains(link.frame) { break }
                        if link.exists && link.frame.minY < visible.minY {
                            scroll.swipeDown(velocity: .slow)
                        } else {
                            scroll.swipeUp()
                        }
                    }
                    evidence(stage)
                    XCTAssertTrue(link.exists && link.isHittable && visible.contains(link.frame), label)
                    let caption = link.staticTexts.matching(NSPredicate(format: "label == %@", detail)).firstMatch
                    XCTAssertTrue(caption.exists && visible.contains(caption.frame), detail)
                    return link
                }
                let safety = titles["t10"]!
                let factors = copy("从距离、库位和障碍比较防守方案", "從距離、庫邊位置和障礙球比較防守選擇。",
                                   "Compare safeties by distance, rail position and blocking balls.")
                let outcome = copy("比较进攻与防守的后果", "比較進攻和防守的後果",
                                   "Compare the outcomes of attacking and playing safe")
                let riskDetail = copy(title + "：进得了吗、走得到位吗、代价扛得住吗",
                                      "看「" + title + "」，比較進球和走位的把握，想想失手的代價能不能承受。",
                                      "Open " + title + ". Can you pocket the ball? Can you get position? Can you afford a miss?")
                footer(safety, detail: factors, stage: "risk-link").tap()
                let safetyBar = app.navigationBars[safety]
                XCTAssertTrue(safetyBar.waitForExistence(timeout: 8))
                footer(outcome, detail: riskDetail, stage: "safety-link").tap()
                XCTAssertTrue(bar.waitForExistence(timeout: 8))
                XCTAssertTrue(safetyBar.waitForNonExistence(timeout: 5))
                evidence("nested-risk")
                bar.buttons.firstMatch.tap()
                XCTAssertTrue(safetyBar.waitForExistence(timeout: 8))
                XCTAssertTrue(bar.waitForNonExistence(timeout: 5))
                evidence("back-safety")
                safetyBar.buttons.firstMatch.tap()
                XCTAssertTrue(bar.waitForExistence(timeout: 8))
                XCTAssertTrue(safetyBar.waitForNonExistence(timeout: 5))
                evidence("back-risk")
                bar.buttons.firstMatch.tap()
                XCTAssertTrue(app.buttons["angleHomeTab_" + section].waitForExistence(timeout: 8))
                XCTAssertTrue(bar.waitForNonExistence(timeout: 5))
                reveal(card, in: area)
                let heading = card.staticTexts[title].firstMatch
                if heading.exists && !app.windows.firstMatch.frame.contains(heading.frame) {
                    area.swipeUp(velocity: .slow)
                }
                evidence("back-practice")
                XCTAssertTrue(heading.exists)
                XCTAssertTrue(app.windows.firstMatch.frame.contains(heading.frame))
                if code != "en", card.frame.width < 150 {
                    // At the SE default text size the full eight characters require two lines.
                    // The combined button label remains complete even when the title is clipped.
                    let shorter = app.buttons["球团管理"].staticTexts[titles["t07"]!].firstMatch
                    XCTAssertTrue(shorter.exists)
                    XCTAssertGreaterThan(heading.frame.height, shorter.frame.height * 1.5)
                }
                return
            }
            if ["t01", "t08", "t10", "quickRef"].contains(page.id) { evidence(page.id) }

            if page.id == "t08" || page.id == "t10" {
                let captions: [(String, String, String, String)] = page.id == "t08" ? [
                    ("theoryT08.zoneFigure", "风险与把握", "比較風險", "High confidence"),
                    ("theoryT08.flowFigure", "依次考虑", "依序考慮", "Consider the make")
                ] : [
                    ("theoryT10.dimensionFigure", "防守的三个", "從距離", "Consider distance"),
                    ("theoryT10.ladderFigure", "检查三种", "檢查三種", "Look for all three")
                ]
                for (id, hans, hant, en) in captions {
                    let figure = app.descendants(matching: .any).matching(identifier: id).firstMatch
                    XCTAssertTrue(figure.waitForExistence(timeout: 8), id)
                    XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(
                        figure, app: app, navigationTitle: title, maxAttempts: 36
                    ), id)
                    let prefix = code == "en" ? en : (code == "zh-Hant" ? hant : hans)
                    XCTAssertTrue(figure.label.hasPrefix(prefix), figure.label)
                    evidence(safetyOnly ? id.replacingOccurrences(of: ".", with: "-") : id)
                }
            }

            if safetyOnly && code == "zh-Hant" {
                let phrase = "先決定哪顆球的停點要抓得準，另一顆多留點餘地。如果兩顆球都得停得很準，再想想自己有沒有把握。"
                let detail = app.staticTexts[phrase].firstMatch
                XCTAssertTrue(detail.waitForExistence(timeout: 5))
                XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(
                    detail, app: app, navigationTitle: title, maxAttempts: 36
                ))
                XCTAssertTrue(detail.isHittable)
                XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "兩顆都得準時")).firstMatch.exists)
                evidence("safety-placement")
            } else if safetyOnly {
                // General escapes include options other than kicking. Keep the specific one-rail example.
                let checks = [
                    ("rail", "A ball on a rail can still be playable. Check for a thin cut, a bank or a one-rail kick."),
                    ("control", "Check for balls dropping, combinations and easy escapes."),
                    ("check", "Check for combinations, banks and easy escapes."),
                    ("opponent", "When the balls are spread out, use distance, angles and rails."),
                    ("alternatives", "What shots or escapes does your opponent have?")
                ]
                for (name, phrase) in checks {
                    let text = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", phrase)).firstMatch
                    XCTAssertTrue(text.waitForExistence(timeout: 5), phrase)
                    XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(
                        text, app: app, navigationTitle: title, maxAttempts: 36
                    ), phrase)
                    XCTAssertTrue(text.isHittable, phrase)
                    if name == "opponent" {
                        XCTAssertTrue(text.label.contains("good at escaping safeties"))
                        XCTAssertFalse(text.label.localizedCaseInsensitiveContains("open table"))
                    }
                    evidence("safety-" + name)
                }
            }

            if page.id == "quickRef" {
                let speed = app.descendants(matching: .any).matching(identifier: "quickRefLink_t04").firstMatch
                reveal(speed, in: app.scrollViews.firstMatch)
                XCTAssertEqual(speed.label, titles["t04"])
                XCTAssertTrue((speed.value as? String)?.contains("9") == true)
                evidence("speed-link")
                speed.tap()
                let target = app.navigationBars[titles["t04"]!]
                XCTAssertTrue(target.waitForExistence(timeout: 8))
                if let notice { XCTAssertFalse(app.staticTexts[notice].exists) }
                evidence("speed")
                target.buttons.firstMatch.tap()
                XCTAssertTrue(bar.waitForExistence(timeout: 8))
            }
            bar.buttons.firstMatch.tap()
            XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
            XCTAssertTrue(app.buttons["angleHomeTab_" + section].waitForExistence(timeout: 8))
        }
    }
}
