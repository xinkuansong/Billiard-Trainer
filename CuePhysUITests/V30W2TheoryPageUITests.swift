import XCTest

/// v30 W2：物理定理批四篇（T01 / T02 / T09 / T04）上线可点 + 页内说明图 + Light/Dark 截图。
///
/// 返工 r1（主控验收 R2）：配图截图必须滚到对应 `accessibilityIdentifier` 后落盘，
/// 且与页顶截图 md5 不得相同。策略：
/// 1. 先滚到 `isHittable`；
/// 2. 优先 `XCUIElement.screenshot()`（真台图有效）；
/// 3. 若元素截图过小（抽象图 + `accessibilityElement(children: .ignore)` 常见黑块），
///    改存**该屏全页**截图，并在必要时再微滚一屏以与 top 区分。
///
/// 外观切换：事先 `xcrun simctl ui booted appearance light|dark`。
/// 截图落盘 `build/v30-w2-screenshots/`。
final class V30W2TheoryPageUITests: XCTestCase {

    private let outDir = TheoryFigureEvidence.outputDirectory(
        fallback: "/Users/song/projects/13.billiard_trainer/build/v30-w2-screenshots"
    )

    /// 元素截图过小视为失败（黑块 / 空框）；改走全屏。
    private let minElementBytes = 20_000

    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        app = XCUIApplication.launchClean(extraArgs: ["-v51.followSystemAppearance"])
    }

    func testV30W2_TheoryPagesLight() {
        openIndex()
        capturePage(pageID: "t01", title: "30° 法则", suffix: "Light",
                    figureIdentifiers: ["theoryT01.rollFigure"])
        capturePage(pageID: "t02", title: "90° 法则", suffix: "Light",
                    figureIdentifiers: ["theoryT02.stunFigure"])
        capturePage(pageID: "t09", title: "最少加塞原则", suffix: "Light",
                    figureIdentifiers: ["theoryT09.errorFigure", "theoryT09.levelFigure"])
        capturePage(pageID: "t04", title: "母球速度分级", suffix: "Light",
                    figureIdentifiers: ["theoryT04.spectrumFigure"])
        savePNG(app.screenshot(), name: "theory-index-published-Light")
    }

    func testV30W2_TheoryPagesDark() {
        openIndex()
        capturePage(pageID: "t01", title: "30° 法则", suffix: "Dark",
                    figureIdentifiers: ["theoryT01.rollFigure"])
        capturePage(pageID: "t02", title: "90° 法则", suffix: "Dark",
                    figureIdentifiers: ["theoryT02.stunFigure"])
        capturePage(pageID: "t09", title: "最少加塞原则", suffix: "Dark",
                    figureIdentifiers: ["theoryT09.errorFigure", "theoryT09.levelFigure"])
        capturePage(pageID: "t04", title: "母球速度分级", suffix: "Dark",
                    figureIdentifiers: ["theoryT04.spectrumFigure"])
        savePNG(app.screenshot(), name: "theory-index-published-Dark")
    }

    // MARK: - Steps

    private func openIndex() {
        XCTAssertTrue(TheoryIndexNavigation.openTheorySection(in: app))
    }

    private func capturePage(pageID: String, title: String, suffix: String,
                             figureIdentifiers: [String]) {
        XCTAssertTrue(
            TheoryIndexNavigation.openPage(in: app, cardTitle: title, navigationTitle: title)
        )
        sleep(3)
        let topName = "theory-\(pageID)-top-\(suffix)"
        let topData = savePNG(app.screenshot(), name: topName)
        if pageID == "t01" || pageID == "t02" {
            TheoryFigureEvidence.exerciseAngleSlider("theory\(pageID.uppercased()).thetaSlider", app: app, title: title)
        }

        for identifier in figureIdentifiers {
            let fileStem = "theory-\(pageID)-figure-\(identifier.replacingOccurrences(of: ".", with: "-"))-\(suffix)"
            let figureData = captureTheoryFigure(identifier, app: app, navigationTitle: title,
                                                  fileStem: fileStem, outDir: outDir)

            XCTAssertNotEqual(
                figureData, topData,
                "\(pageID) 配图截图 \(fileStem) 不得与页顶截图内容相同（R2）"
            )
        }

        for _ in 0..<6 { app.swipeUp() }
        sleep(1)
        savePNG(app.screenshot(), name: "theory-\(pageID)-bottom-\(suffix)")

        XCTAssertTrue(app.staticTexts["常见误区"].exists, "\(pageID) 应有常见误区卡")
        XCTAssertTrue(app.staticTexts["相关页面"].exists, "\(pageID) 页尾应有「相关页面」")

        app.navigationBars[title].buttons.firstMatch.tap()
        XCTAssertTrue(TheoryIndexNavigation.openTheorySection(in: app))
        XCTAssertTrue(
            app.descendants(matching: .any)
                .matching(NSPredicate(format: "identifier == %@", title))
                .firstMatch.waitForExistence(timeout: 6),
            "返回理区后应仍能看到「\(title)」卡"
        )
    }

    @discardableResult
    private func savePNG(_ shot: XCUIScreenshot, name: String) -> Data {
        let data = shot.pngRepresentation
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        try? data.write(to: outDir.appendingPathComponent("\(name).png"))
        return data
    }
}

final class TheorySpeedLanguageUITests: XCTestCase {
    func testFiveCueTipSpeedsInAllLanguages() {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        for (code, tab, page, heading, nine, column, labels, mistakes, practice, atlas) in [
            ("zh-Hans", "练习", "母球速度分级", "把常用力度练成能重复的几档", "完整 9 档怎么记", "杆头速度",
             ["轻", "中轻", "中", "中重", "大力"], "常见误区", "五档力度上手试", "分离角图谱"),
            ("zh-Hant", "練習", "母球速度分級", "把常用的幾種力道練到每次都打得出來", "怎麼記住 9 段力道？", "桿頭速度",
             ["輕", "中輕", "中", "中重", "大力"], "常見誤區", "試打五段力道", "分離角圖譜"),
            ("en", "Practice", "Cue ball speed levels", "Build a set of speeds you can repeat", "How to remember the 9 levels", "Cue tip speed",
             ["Soft", "Medium-soft", "Medium", "Medium-hard", "Hard"], "Common mistakes", "Try the five speeds", "Separation angle chart")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
                "-app.language.v1", code, "-forcePremium", "-v51.followSystemAppearance"
            ])
            defer { app.terminate() }

            func evidence(_ step: String) {
                let name = "language-theory-t04-\(code)-\(step)"
                let shot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                shot.name = name
                shot.lifetime = .keepAlways
                add(shot)
                let tree = XCTAttachment(string: app.debugDescription)
                tree.name = name + "-tree"
                tree.lifetime = .keepAlways
                add(tree)
            }
            func element(_ id: String) -> XCUIElement {
                app.descendants(matching: .any).matching(identifier: id).firstMatch
            }
            func reveal(_ target: XCUIElement, on scroll: XCUIElement) {
                for _ in 0..<18 {
                    if target.exists && target.isHittable { return }
                    if target.exists && target.frame.midY < scroll.frame.midY {
                        scroll.swipeDown(velocity: .slow)
                    } else {
                        scroll.swipeUp(velocity: .slow)
                    }
                }
                XCTAssertTrue(target.isHittable, target.debugDescription)
            }

            let practiceTab = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", tab)).firstMatch
            XCTAssertTrue(practiceTab.waitForExistence(timeout: 15))
            practiceTab.tap()
            PracticeHomeNavigation.select("控球", in: app)
            let grid = app.scrollViews.allElementsBoundByIndex
                .filter { $0.exists }.max { $0.frame.width < $1.frame.width } ?? app
            let entry = app.buttons["母球速度分级"]
            reveal(entry, on: grid)
            XCTAssertTrue(entry.label.hasPrefix(page), entry.label)
            let bar = app.navigationBars[page]
            entry.tap()
            if !bar.waitForExistence(timeout: 5), entry.isHittable {
                entry.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
            }
            XCTAssertTrue(bar.waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts[heading].waitForExistence(timeout: 8))
            evidence("header")
            let scroll = app.scrollViews.firstMatch
            XCTAssertTrue(scroll.waitForExistence(timeout: 5))
            reveal(app.staticTexts[nine], on: scroll)
            let figure = element("theoryT04.spectrumFigure")
            reveal(figure, on: scroll)
            let numbers = ["1.6", "2.4", "3.3", "4.4", "5.8"]
            let readings = zip(labels, numbers).map { label, number in
                switch code {
                case "en": "\(label), \(number) meters per second"
                case "zh-Hant": "\(label)，每秒 \(number) 公尺"
                default: "\(label) \(number) 米每秒"
                }
            }
            let spoken: String = switch code {
            case "en": "Five cue tip speeds in the app. " + readings.joined(separator: ". ")
            case "zh-Hant": "App 的五段桿頭速度，" + readings.joined(separator: "，")
            default: "App 五档杆头速度：" + readings.joined(separator: "，")
            }
            XCTAssertEqual(figure.label, spoken)
            fullyReveal(figure)
            evidence("spectrum")
            reveal(app.staticTexts[column], on: scroll)
            evidence("chart")
            var previous: XCUIElement?
            for (name, speed) in zip(labels, numbers) {
                let row = app.staticTexts[name].firstMatch
                let value = app.staticTexts["\(speed) m/s"].firstMatch
                reveal(row, on: scroll)
                XCTAssertTrue(value.exists)
                XCTAssertLessThan(abs(row.frame.minY - value.frame.minY), 10)
                XCTAssertGreaterThan(value.frame.minX, row.frame.minX)
                if let previous, previous.exists, previous.isHittable {
                    XCTAssertGreaterThan(row.frame.minY, previous.frame.minY)
                }
                previous = row
            }
            let lastUse = code == "en" ? "Long shots or strong separation"
                : (code == "zh-Hant" ? "長距離進球或大力分離" : "长台 / 强分离")
            let tableNote = code == "en" ? "The table shows how fast"
                : (code == "zh-Hant" ? "表中的數字是 App" : "表中是 App 的杆头速度")
            let footnote = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", tableNote)).firstMatch
            let lastCell = app.staticTexts[lastUse].firstMatch
            func fullyReveal(_ target: XCUIElement) {
                XCTAssertTrue(target.waitForExistence(timeout: 5))
                let window = app.windows.firstMatch
                for _ in 0..<12 {
                    let viewport = scroll.frame.intersection(TheoryFigureEvidence.viewport(of: app, navigationTitle: page))
                    let frame = target.frame
                    if viewport.contains(frame), target.isHittable { return }
                    let delta = frame.midY - viewport.midY
                    let origin = window.coordinate(withNormalizedOffset: .zero).withOffset(
                        .init(dx: viewport.midX - window.frame.minX,
                              dy: viewport.midY - window.frame.minY + (delta > 0 ? 0.25 : -0.25) * viewport.height))
                    let distance = min(viewport.height * 0.5, abs(delta))
                    origin.press(forDuration: 0.08, thenDragTo: origin.withOffset(
                        .init(dx: 0, dy: delta > 0 ? -distance : distance)), withVelocity: .slow, thenHoldForDuration: 0.25)
                }
                evidence("unreachable")
                XCTFail("Missing full row or footnote: \(target.debugDescription)")
            }
            fullyReveal(lastCell)
            evidence("speeds")
            fullyReveal(footnote)
            let guideSpeeds = code == "en" ? ["Medium · 2.4 m/s", "Firm · 4.4 m/s"]
                : ["中 · 2.4 m/s", "中大 · 4.4 m/s"]
            for value in guideSpeeds {
                XCTAssertTrue(footnote.label.contains(value), footnote.label)
            }
            evidence("table-note")
            reveal(app.staticTexts[mistakes], on: scroll)
            evidence("mistakes")
            let practiceLink = element("theoryT04.practice")
            reveal(practiceLink, on: scroll)
            XCTAssertEqual(practiceLink.label, practice)
            let chartLink = element("theoryT04.separation")
            fullyReveal(chartLink)
            XCTAssertEqual(chartLink.label, atlas)
            evidence("links")
            let closing = code == "en" ? "Try each speed in the demo" :
                (code == "zh-Hant" ? "到示範頁把五段" : "把五档在演示页")
            fullyReveal(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", closing)).firstMatch)
            evidence("closing")
            let back = bar.buttons.firstMatch
            XCTAssertEqual(back.label, code == "en" ? "Back" : "返回")
            XCTAssertTrue(back.isHittable)
            back.tap()
            XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
            XCTAssertTrue(app.buttons["angleHomeTab_控球"].waitForExistence(timeout: 8))
        }
    }
}

final class TheoryCutLanguageUITests: XCTestCase {
    func testSimplifiedCutRules() { checkRules("zh-Hans") }
    func testTraditionalCutRules() { checkRules("zh-Hant") }
    func testEnglishCutRules() { checkRules("en") }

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
            let stem = "language-theory-cut-\(code)-\(name)"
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
        let roll = localized("30° 法则", "30° 法則", "The 30° rule")
        let stun = localized("90° 法则", "90° 法則", "The 90° rule")
        let notice = localized("正文和图说以简体中文显示。", "內文和圖說以簡體中文顯示。",
                               "The article text and diagrams are in Simplified Chinese.")
        let card = app.buttons["30° 法则"]
        let grid = app.scrollViews.allElementsBoundByIndex.filter { $0.exists }
            .max { $0.frame.width < $1.frame.width } ?? app
        show(card, in: grid)
        XCTAssertTrue(card.label.hasPrefix(roll), card.label)
        card.tap()
        if !app.navigationBars[roll].waitForExistence(timeout: 5), card.isHittable {
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
        }
        for title in [roll, stun] {
            let first = title == roll
            let id = first ? "theoryT01" : "theoryT02"
            let heading = first
                ? localized("自然滚动的母球，在合适厚度里碰后偏约 30°", "厚度適中時，自然滾動的母球碰球後會偏約 30°",
                            "A rolling cue ball turns about 30° on a medium cut")
                : localized("到球时没有前后旋，先用 90° 判断走向", "碰球時沒有前後旋，先用 90° 估計走向",
                            "With no topspin or backspin at contact, start with 90°")
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts[heading].waitForExistence(timeout: 5))
            XCTAssertFalse(app.staticTexts[notice].exists)
            evidence(id + "-header")
            let scroll = app.scrollViews.firstMatch
            let slider = app.sliders[id + ".thetaSlider"]
            show(slider, in: scroll)
            XCTAssertEqual(slider.label, localized("切角", "切角", "Cut angle"))
            XCTAssertEqual(slider.value as? String, "30°")
            let figID = id + (first ? ".rollFigure" : ".stunFigure")
            let figure = app.descendants(matching: .any).matching(identifier: figID).firstMatch
            func checkFigure(_ step: String, angle: String) {
                XCTAssertTrue(figure.waitForExistence(timeout: 8))
                XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(figure, app: app, navigationTitle: title))
                let spoken = first
                    ? localized("母球偏折角 \(angle)°", "母球偏轉角 \(angle)°", "Cue ball turns \(angle)°")
                    : localized("两球分离角 90°", "兩球分離角 90°", "Separation angle of 90°")
                for label in [spoken, localized("母球", "母球", "Cue ball"),
                              localized("进球线", "進球線", "Object ball line")] {
                    let tag = figure.descendants(matching: .any)
                        .matching(NSPredicate(format: "label == %@", label)).firstMatch
                    XCTAssertTrue(tag.waitForExistence(timeout: 5), label)
                    XCTAssertTrue(figure.frame.insetBy(dx: -1, dy: -1).contains(tag.frame), label)
                }
                evidence(id + "-" + step, element: figure)
            }
            checkFigure("default", angle: "34")
            show(slider, in: scroll)
            slider.adjust(toNormalizedSliderPosition: 1)
            let value = (slider.value as? String) ?? ""
            let theta = Double(value.replacingOccurrences(of: "°", with: "")) ?? -1
            XCTAssertGreaterThan(theta, 49)
            let radians = theta * Double.pi / 180
            let turn = atan2(sin(radians) * cos(radians), pow(sin(radians), 2) + 0.4) * 180 / Double.pi
            let prefix = first ? localized("切角已超出", "切角超出", "This cut is outside")
                               : localized("改变切角", "改變切角", "Change the cut angle")
            let changed = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
            XCTAssertTrue(changed.waitForExistence(timeout: 4))
            if first { XCTAssertTrue(changed.label.contains("\(Int(turn.rounded()))°")) }
            // On a compact phone the full diagram can push either paragraph outside the viewport.
            func captureParagraph(_ paragraph: XCUIElement, step: String) {
                XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(paragraph, app: app, navigationTitle: title))
                let viewport = scroll.frame.intersection(TheoryFigureEvidence.viewport(of: app, navigationTitle: title))
                let frame = paragraph.frame
                XCTAssertFalse(frame.isEmpty)
                XCTAssertTrue(viewport.contains(frame), "\(id) \(step): \(frame) outside \(viewport)")
                XCTAssertEqual(slider.value as? String, value)
                evidence(id + "-" + step)
            }
            captureParagraph(changed, step: "thin-notice")
            checkFigure("thin", angle: String(Int(turn.rounded())))
            if first {
                let range = localized("厚度在四分之一球到四分之三球之间时", "厚度介於四分之一顆到四分之三顆球之間時",
                                      "from a quarter ball to three quarters of a ball")
                let annotation = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", range)).firstMatch
                XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(annotation, app: app, navigationTitle: title))
                evidence(id + "-range")
            } else {
                let legend = localized("绿色虚线表示母球", "綠色虛線表示母球", "The dashed green line shows")
                let caption = scroll.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", legend)).firstMatch
                XCTAssertTrue(caption.waitForExistence(timeout: 5))
                XCTAssertTrue(caption.label.contains("90°"))
                XCTAssertTrue(caption.label.contains(localized("切角", "切角", "cut angle")))
                captureParagraph(caption, step: "thin-legend")
            }
            let row = first ? localized("33.7°（极值）", "33.7°（最大值）", "33.7° (peak)")
                            : localized("距离增加", "距離拉長", "Longer gap")
            show(app.staticTexts[row], in: scroll)
            evidence(id + "-table")
            if first {
                let formula = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '5/7'")).firstMatch
                show(formula, in: scroll)
                XCTAssertTrue(formula.label.contains("2/7"))
                evidence(id + "-formula")
            }
            let mistakes = localized("常见误区", "常見誤區", "Common mistakes")
            show(app.staticTexts[mistakes], in: scroll)
            if !first {
                let stop = localized("直球斯登接近停球", "直球正碰時母球接近停住", "The hit fraction changes the result")
                let answer = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", stop)).firstMatch
                XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(answer, app: app, navigationTitle: title))
            }
            evidence(id + "-mistakes")
            let last = first ? localized("瞄准原理", "瞄準原理", "How aiming works")
                             : localized("分离角图谱", "分離角圖譜", "Separation angle chart")
            let link = app.buttons[last].firstMatch
            show(link, in: scroll)
            XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(link, app: app, navigationTitle: title))
            if !first {
                let prefix = localized("在演示页对比斯登与自然滚动", "先在示範頁比較碰球時沒有前後旋", "Compare stun and natural roll")
                let note = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch
                XCTAssertTrue(TheoryFigureEvidence.scrollFullyIntoView(note, app: app, navigationTitle: title))
            }
            evidence(id + "-footer")
            if first {
                show(app.buttons[stun], in: scroll)
                app.buttons[stun].tap()
            }
        }
        app.navigationBars[stun].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars[roll].waitForExistence(timeout: 8))
        app.navigationBars[roll].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["angleHomeTab_控球"].waitForExistence(timeout: 8))
    }
}

final class TheoryPatternLanguageUITests: XCTestCase {
    func testSimplifiedPatterns() { checkRules("zh-Hans") }
    func testTraditionalPatterns() { checkRules("zh-Hant") }
    func testEnglishPatterns() { checkRules("en") }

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
            // Use the same extension-safe scene names as the spin diagrams.
            let scene = name.replacingOccurrences(of: ".", with: "-")
            let stem = "language-theory-pattern-\(code)-\(scene)"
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
        PracticeHomeNavigation.select("策略", in: app)
        let plan = localized("反向规划", "反向規劃", "Planning backward")
        let key = localized("关键球原理", "關鍵球原理", "The key ball")
        let cluster = localized("球团管理", "處理球堆", "Managing clusters")
        let notice = localized("正文和图说以简体中文显示。", "內文和圖說以簡體中文顯示。",
                               "The article text and diagrams are in Simplified Chinese.")
        let card = app.buttons["反向规划"]
        let grid = app.scrollViews.allElementsBoundByIndex.filter { $0.exists }
            .max { $0.frame.width < $1.frame.width } ?? app
        show(card, in: grid)
        XCTAssertTrue(card.label.hasPrefix(plan), card.label)
        card.tap()
        if !app.navigationBars[plan].waitForExistence(timeout: 5), card.isHittable {
            card.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).tap()
        }
        func page(_ title: String, heading: String, id: String, prefix: String, step: String,
                  rows: [(heading: String, detailStart: String)]) {
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts[heading].waitForExistence(timeout: 5))
            XCTAssertFalse(app.staticTexts[notice].exists)
            evidence(id + "-header")
            let item = app.descendants(matching: .any).matching(identifier: id).firstMatch
            XCTAssertTrue(item.waitForExistence(timeout: 6), id)
            XCTAssertTrue(item.label.hasPrefix(prefix), item.label)
            let viewport = TheoryFigureEvidence.viewport(of: app, navigationTitle: title)
            if item.frame.height > viewport.height - 8 {
                show(item, in: app.scrollViews.firstMatch)
                evidence(id + "-large")
            } else {
                let visible = TheoryFigureEvidence.scrollFullyIntoView(item, app: app, navigationTitle: title,
                                                                        maxAttempts: 36)
                if !visible { evidence(id + "-position-failure") }
                XCTAssertTrue(visible, "Figure \(id) must clear the navigation bar and fit within the window")
                evidence(id, element: item)
            }
            // A hittable heading can still be cut off below the fold on SE.
            func reveal(_ target: XCUIElement, _ scene: String) {
                XCTAssertTrue(target.waitForExistence(timeout: 5), scene)
                let visible = TheoryFigureEvidence.scrollFullyIntoView(target, app: app, navigationTitle: title)
                if !visible { evidence(scene + "-failure") }
                XCTAssertTrue(visible && target.isHittable, scene)
                XCTAssertTrue(TheoryFigureEvidence.viewport(of: app, navigationTitle: title).contains(target.frame), scene)
            }
            reveal(app.staticTexts[step], id + "-steps")
            evidence(id + "-steps")
            for (offset, row) in rows.enumerated() {
                let scene = id + "-step-" + String(offset + 1)
                let heading = app.staticTexts[row.heading]
                reveal(heading, scene)
                let detail = app.staticTexts.matching(
                    NSPredicate(format: "label BEGINSWITH %@", row.detailStart)
                ).firstMatch
                XCTAssertTrue(detail.waitForExistence(timeout: 5), scene)
                let viewport = TheoryFigureEvidence.viewport(of: app, navigationTitle: title)
                if !viewport.insetBy(dx: 0, dy: 4).contains(detail.frame) {
                    evidence(scene + "-heading")
                }
                reveal(detail, scene + "-body")
                XCTAssertLessThanOrEqual(heading.frame.maxY, detail.frame.minY, scene)
                evidence(scene)
            }
        }
        func follow(_ title: String) {
            let link = app.buttons[title]
            show(link, in: app.scrollViews.firstMatch)
            evidence("to-" + title)
            link.tap()
        }
        page(plan,
             heading: localized("清台要从最后一颗球往回倒推", "想清檯，先從最後一顆球往回想",
                                "Plan your runout from the last ball back"),
             id: "theoryT05.chainFigure",
             prefix: localized("反向规划链条", "從最後一顆球往回想", "Work back from the last ball"),
             step: localized("把倒推分成五步", "用五個步驟往回規劃", "Five steps to plan backward"),
             rows: [
                 (localized("找到最后一颗", "找出最後一顆球", "Identify the last ball"),
                  localized("先确定收尾目标。八球通常围绕", "先決定怎麼收尾。打八號球通常", "Pick your fini")),
                 (localized("标出它的理想母球落位区", "選好打最後一顆球的停球區", "Choose your position zone"),
                  localized("选进球可靠、母球不容易落袋的", "選一個容易進球、母球又不容易", "Choose a spot ")),
                 (localized("找能自然走到那个区的球", "找能讓母球順勢走到那裡的球", "Find a natural route into that zone"),
                  localized("这颗可以作为收尾的关键球。优", "這顆球可以當收尾的關鍵球。優", "The ball that ")),
                 (localized("再倒推一层，找关键球二", "再往回找關鍵球的前一顆", "Work back one more ball"),
                  localized("也就是能为关键球留出合适角度", "打完這顆球，要替關鍵球留好角", "Find the ball ")),
                 (localized("让当前一杆对齐关键球二", "從眼前這一桿接到關鍵球的前一顆", "Connect your current shot to that ball"),
                  localized("检查当前路线能否接上这段顺序", "看看眼前的路線接不接得上。接", "Check that you"))
             ])
        follow(key)
        page(key,
             heading: localized("给最后一颗，留一颗好衔接的球", "留一顆能順利接到最後一顆的球",
                                "Save a ball that sets up your final shot"),
             id: "theoryT06.layerFigure",
             prefix: localized("关键球双层结构", "先選好打最後一顆球", "Choose the position zone"),
             step: localized("选关键球的四问", "選關鍵球前，先問四個問題", "Four questions for choosing a key ball"),
             rows: [
                 (localized("可达吗？", "打這顆球之前，母球能到位嗎？", "Can you get to it?"),
                  localized("前面的球能否把母球送到它需要", "前面的球能不能把母球送到需要", "Can an earlier")),
                 (localized("角度自然吗？", "這個角度走位順嗎？", "Is the angle natural?"),
                  localized("打完它，能否用熟悉的杆法走到", "打完這顆球，能不能用熟悉的桿", "Can a familiar")),
                 (localized("有保险吗？", "位置差一點還有辦法嗎？", "How much margin do you have?"),
                  localized("母球稍微走过或走不到，是否仍", "母球多走或少走一點，還有合適", "If the cue bal")),
                 (localized("不破局吗？", "會打亂原來的球形嗎？", "Will you disturb the layout?"),
                  localized("母球会不会撞动已经安排好的球", "母球會不會撞動排好的球、被擋", "Could the cue "))
             ])
        show(app.staticTexts[localized("能连到下一颗", "能接到下一顆球", "Good position on the next ball")],
             in: app.scrollViews.firstMatch)
        evidence("key-ball-table")
        let rule = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '30°'")).firstMatch
        show(rule, in: app.scrollViews.firstMatch)
        XCTAssertTrue(rule.label.contains(localized("半球", "半顆球", "half-ball")))
        follow(cluster)
        page(cluster,
             heading: localized("尽早看见球团，选好时机再处理", "早點看出哪些球擠在一起，選好時機再處理",
                                "Spot clusters early and choose when to open them"),
             id: "theoryT07.phaseFigure",
             prefix: localized("球团处理三段", "處理球堆分三步", "Three steps for clusters"),
             step: localized("处理球团的三段式", "處理球堆的三個步驟", "Three steps for managing clusters"),
             rows: [
                 (localized("识别", "找出問題球", "Identify the problem"),
                  localized("先找不能直接进袋、挡住必要通", "先找沒辦法直接進袋、擋住必要", "Find balls wit")),
                 (localized("绑定", "選好撞開的那一桿和保險球", "Pair the breakout with a backup"),
                  localized("寻找进球后母球能顺路碰到球团", "找一顆能打進、又能讓母球順勢", "Look for a sho")),
                 (localized("顺序", "安排時機", "Choose the timing"),
                  localized("尽量在收尾前处理，以便重新安", "盡量在收尾前處理，才有餘地重", "Try to deal wi"))
             ])
        let mistakes = localized("常见误区", "常見誤區", "Common mistakes")
        show(app.staticTexts[mistakes], in: app.scrollViews.firstMatch)
        evidence("cluster-mistakes")
        show(app.buttons[plan], in: app.scrollViews.firstMatch)
        evidence("cluster-footer")
        for title in [cluster, key, plan] {
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            app.navigationBars[title].buttons.firstMatch.tap()
        }
        XCTAssertTrue(app.buttons["angleHomeTab_策略"].waitForExistence(timeout: 8))
    }
}
