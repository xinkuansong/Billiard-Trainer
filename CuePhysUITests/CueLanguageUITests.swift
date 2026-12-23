import XCTest
import UIKit

@MainActor
final class CueLanguageUITests: XCTestCase {
    private let fixture = ["-v50.inMemoryStore", "-forcePremium", "-v54.todayState=single", "-languagePilot.lesson"]
    override func setUpWithError() throws { continueAfterFailure = false }

    private func capture(_ name: String, _ app: XCUIApplication, checkContent: Bool = false) {
        var screen = XCUIScreen.main.screenshot()
        if checkContent {
            // AX can become ready while the page is still fading in. Wait for
            // two populated frames with similar brightness outside the bars.
            var previous = pageBrightness(screen)
            var settled = false
            for _ in 0..<5 {
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
                screen = XCUIScreen.main.screenshot()
                let current = pageBrightness(screen)
                if current > 0, previous > 0, abs(current - previous) <= 0.03 * previous {
                    settled = true
                    break
                }
                previous = current
            }
            XCTAssertTrue(settled, name)
        }
        let image = XCTAttachment(screenshot: screen)
        image.name = name
        image.lifetime = .keepAlways
        add(image)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func pageBrightness(_ screen: XCUIScreenshot) -> Double {
        guard let image = screen.image.cgImage,
              let context = CGContext(data: nil, width: 32, height: 48, bitsPerComponent: 8,
                                      bytesPerRow: 32, space: CGColorSpaceCreateDeviceGray(),
                                      bitmapInfo: CGImageAlphaInfo.none.rawValue),
              let data = context.data else { return 0 }
        context.draw(image, in: CGRect(x: 0, y: 0, width: 32, height: 48))
        let samples = data.assumingMemoryBound(to: UInt8.self)
        let body = 32 * 8 ..< 32 * 40
        guard body.contains(where: { samples[$0] > 16 }) else { return 0 }
        return body.reduce(0.0) { $0 + Double(samples[$1]) } / Double(body.count)
    }

    private func element(_ app: XCUIApplication, _ id: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: id).firstMatch
    }

    private func tap(_ target: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<4 {
            if target.waitForExistence(timeout: 3), target.isHittable { target.tap(); return }
            app.swipeUp()
        }
        XCTFail("Unreachable control \(target)\n\(app.debugDescription.prefix(2400))")
    }

    private func openLanguages(_ app: XCUIApplication, profile: String, general: String) {
        tap(element(app, profile), in: app)
        tap(element(app, general), in: app)
        tap(element(app, "settings.language"), in: app)
        XCTAssertTrue(element(app, "settings.language.system").waitForExistence(timeout: 8))
    }

    private func initialChinesePreference(_ app: XCUIApplication) -> XCUIElement {
        let system = app.buttons["settings.language.system"]
        let original = system.isSelected ? system : app.buttons["settings.language.zh-Hans"]
        XCTAssertTrue(original.isSelected)
        return original
    }

    private func restoreChinesePreference(_ original: XCUIElement, in app: XCUIApplication) {
        tap(original, in: app)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 6))
        XCTAssertTrue(original.isSelected)
    }

    private func handleRestPrompt() {
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let notification = board.alerts.matching(NSPredicate(format: "label CONTAINS[c] 'CuePhys'")).firstMatch
        if notification.waitForExistence(timeout: 3) {
            let grant = notification.buttons.matching(NSPredicate(format: "label IN %@", ["允许", "允許", "Allow"])).firstMatch
            if grant.exists { grant.tap() }
        }
    }

    func testRestSettingsSimplified() { checkSimplifiedRestSettings(large: false) }
    func testRestSettingsLargeSimplified() { checkSimplifiedRestSettings(large: true) }

    private func checkSimplifiedRestSettings(large: Bool) {
        checkRestSettings("zh-Hans", edit: "设置", done: "确定", timer: "每组计时", time: "时间",
                          rate: "显示成功率", percentage: "成功率", selected: "已选", off: "未选", layout: "球台示意", large: large)
    }

    func testRestSettingsTraditional() { checkTraditionalRestSettings(large: false) }
    func testRestSettingsLargeTraditional() { checkTraditionalRestSettings(large: true) }

    private func checkTraditionalRestSettings(large: Bool) {
        checkRestSettings("zh-Hant", edit: "設定", done: "確定", timer: "每組計時", time: "時間",
                          rate: "顯示成功率", percentage: "成功率", selected: "已選取", off: "未選取", layout: "球檯示意", large: large)
    }

    func testRestSettingsEnglish() { checkEnglishRestSettings(large: false) }
    func testRestSettingsLargeEnglish() { checkEnglishRestSettings(large: true) }

    private func expectRestWheel(_ wheel: XCUIElement, _ value: String) {
        let expected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: wheel)
        wait(for: [expected], timeout: 6)
    }

    // XCTest can read the current value while failing to enumerate the wheel's
    // choices. Tap the neighboring row, then verify every intermediate value.
    private func moveRestWheel(_ wheel: XCUIElement, from start: Int, to target: Int, code: String) {
        let values = [30, 45, 60, 90, 120]
        guard var index = values.firstIndex(of: start), let end = values.firstIndex(of: target) else {
            return XCTFail("Unknown rest duration")
        }
        let step = end > index ? 1 : -1
        while index != end {
            XCTAssertTrue(wheel.isHittable)
            let row = CGVector(dx: 0.5, dy: step > 0 ? 0.64 : 0.36)
            wheel.coordinate(withNormalizedOffset: row).tap()
            index += step
            expectRestWheel(wheel, String(values[index]) + (code == "en" ? " seconds" : "秒"))
        }
    }

    func testRecordOptionsSurviveMinimizeAndLanguageChanges() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        defer { app.terminate() }
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let minimize = element(app, "activeTraining.minimize")
        let rest = element(app, "activeTraining.rest")
        let edit = app.buttons["drillRecord.editRest"]
        let wheel = app.pickerWheels.firstMatch
        let play = app.buttons["drillPlayButton"].firstMatch
        func show(_ control: XCUIElement) {
            reveal(control, in: app, above: minimize, below: rest)
        }
        show(edit)
        edit.tap()
        expectRestWheel(wheel, "60秒")
        moveRestWheel(wheel, from: 60, to: 120, code: "zh-Hans")
        app.buttons["drillRecord.confirmRest"].tap()
        XCTAssertTrue(wheel.waitForNonExistence(timeout: 5))
        for title in ["每组计时", "显示成功率"] {
            let button = app.buttons[title].firstMatch
            show(button)
            button.tap()
            XCTAssertEqual(button.value as? String, "未选")
        }
        let table = app.buttons["球台示意"].firstMatch
        show(table)
        XCTAssertTrue(play.waitForExistence(timeout: 8))
        table.tap()
        XCTAssertTrue(play.waitForNonExistence(timeout: 5))
        capture("lesson-restFolded-zh-Hans", app)
        tap(minimize, in: app)
        openLanguages(app, profile: "我的", general: "通用设置")
        let originalLanguage = initialChinesePreference(app)

        for (code, title, shot, seconds, timer, rate, off, layout, time, percent) in [
            ("zh-Hant", "語言", "第 1/7 桿", "120秒", "每組計時", "顯示成功率", "未選取", "球檯示意", "時間", "成功率"),
            ("en", "Language", "Shot 1 of 7", "120 seconds", "Set timer", "Show success rate",
             "Not selected", "Table layout", "Time", "Success rate")
        ] {
            tap(element(app, "settings.language." + code), in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 6))
            tap(element(app, "minimizedTraining.resume"), in: app)
            show(edit)
            XCTAssertEqual(element(app, "activeTrainingSetProgress").label, shot)
            XCTAssertTrue(app.staticTexts[seconds].firstMatch.exists)
            capture("lesson-restResumed-" + code, app)
            edit.tap()
            expectRestWheel(wheel, seconds)
            app.buttons["drillRecord.confirmRest"].tap()
            XCTAssertTrue(wheel.waitForNonExistence(timeout: 5))
            let states = [timer, rate].map { app.buttons[$0].firstMatch.value as? String }
            let header = app.staticTexts.matching(NSPredicate(
                format: "identifier == 'setInputGrid' AND label IN %@", [time, percent]))
            let count = header.count
            let folded = app.buttons[layout].firstMatch
            show(folded)
            capture("lesson-restFolded-" + code, app)
            XCTAssertEqual(states, [off, off])
            XCTAssertEqual(count, 0)
            XCTAssertFalse(play.exists)
            if code == "en" {
                folded.tap()
                XCTAssertTrue(play.waitForExistence(timeout: 8))
            }
            tap(minimize, in: app)
        }
        restoreChinesePreference(originalLanguage, in: app)
    }

    private func checkEnglishRestSettings(large: Bool) {
        checkRestSettings("en", edit: "Edit", done: "Done", timer: "Set timer", time: "Time",
                          rate: "Show success rate", percentage: "Success rate", selected: "Selected",
                          off: "Not selected", layout: "Table layout", large: large)
    }

    private func checkRestSettings(_ code: String, edit: String, done: String, timer: String, time: String,
                                   rate: String, percentage: String, selected: String, off: String,
                                   layout: String, large: Bool) {
        let size = large ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", code] + size)
        defer { app.terminate() }
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let progress = element(app, "activeTrainingSetProgress")
        let initial = progress.label
        let toolbar = element(app, "activeTraining.minimize")
        let rest = element(app, "activeTraining.rest")
        let suffix = (large ? "-large-" : "-") + code
        func seconds(_ n: Int) -> String { String(n) + (code == "en" ? " seconds" : "秒") }
        func checkTarget(_ button: XCUIElement) {
            reveal(button, in: app, above: toolbar, below: rest)
            assertLanguageHitTarget(button.frame, button.label)
        }
        let change = app.buttons["drillRecord.editRest"]
        let wheel = app.pickerWheels.firstMatch
        let confirm = app.buttons["drillRecord.confirmRest"]
        var current = 60
        // Verify each committed value on the record and on the next presentation.
        for length in [45, 30, 60, 90, 120] {
            checkTarget(change)
            XCTAssertEqual(change.label, edit)
            XCTAssertTrue(app.staticTexts[seconds(current)].firstMatch.exists)
            change.tap()
            XCTAssertTrue(wheel.waitForExistence(timeout: 8))
            expectRestWheel(wheel, seconds(current))
            if length == 45 { capture("lesson-restPicker" + suffix, app) }
            moveRestWheel(wheel, from: current, to: length, code: code)
            XCTAssertEqual(confirm.label, done)
            XCTAssertTrue(confirm.isHittable)
            assertLanguageHitTarget(confirm.frame, done)
            if length == 120 {
                let title = code == "en" ? "Rest duration" : (code == "zh-Hant" ? "休息時間" : "休息时长")
                let heading = app.staticTexts[title].firstMatch
                XCTAssertTrue(heading.exists)
                XCTAssertLessThanOrEqual(heading.frame.maxY, wheel.frame.minY)
                XCTAssertLessThanOrEqual(wheel.frame.maxY, confirm.frame.minY)
                XCTAssertTrue(app.windows.firstMatch.frame.contains(heading.frame.union(confirm.frame)))
                if large {
                    XCTAssertGreaterThan(heading.frame.height, 30)
                    XCTAssertGreaterThan(confirm.frame.height, 52)
                }
                capture("lesson-restLongest" + suffix, app)
            }
            confirm.tap()
            XCTAssertTrue(wheel.waitForNonExistence(timeout: 6))
            XCTAssertTrue(app.staticTexts[seconds(length)].firstMatch.waitForExistence(timeout: 6))
            current = length
        }
        // Keep the entire value and its title clear of the pinned bars, even
        // when a large-type Edit button alone was already hittable.
        let heading = code == "en" ? "Rest interval" : (code == "zh-Hant" ? "休息設定" : "休息设置")
        let title = app.staticTexts[heading].firstMatch
        let value = app.staticTexts[seconds(120)].firstMatch
        let scroll = app.otherElements["pro.authorized"].scrollViews.firstMatch
        let viewport = scroll.frame.intersection(app.windows.firstMatch.frame)
        func rowFrame() -> CGRect { title.frame.union(value.frame).union(change.frame) }
        for _ in 0..<4 where !viewport.contains(rowFrame()) {
            let offset = max(-viewport.height * 0.35, min(viewport.height * 0.35, viewport.midY - rowFrame().midY))
            let from = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.84, dy: 0.5))
            from.press(forDuration: 0.05, thenDragTo: from.withOffset(CGVector(dx: 0, dy: offset)),
                       withVelocity: 350, thenHoldForDuration: 0.2)
        }
        capture("lesson-restUpdated" + suffix, app)
        XCTAssertTrue(viewport.contains(rowFrame()), "\(rowFrame()) outside \(viewport)")
        XCTAssertFalse(value.frame.intersects(change.frame))
        for (title, column) in [(timer, time), (rate, percentage)] {
            let button = app.buttons[title].firstMatch
            checkTarget(button)
            let header = app.staticTexts.matching(NSPredicate(
                format: "identifier == 'setInputGrid' AND label == %@", column)).firstMatch
            if !large { XCTAssertTrue(header.exists) }
            XCTAssertEqual(button.value as? String, selected)
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
            XCTAssertEqual(button.value as? String, off)
            if !large { XCTAssertTrue(header.waitForNonExistence(timeout: 5)) }
            button.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
            XCTAssertEqual(button.value as? String, selected)
            if !large { XCTAssertTrue(header.waitForExistence(timeout: 5)) }
        }
        capture("lesson-restColumns" + suffix, app)
        if !large {
            let table = app.buttons[layout].firstMatch
            checkTarget(table)
            let play = app.buttons["drillPlayButton"].firstMatch
            XCTAssertTrue(play.waitForExistence(timeout: 8))
            table.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
            XCTAssertTrue(play.waitForNonExistence(timeout: 5))
            checkTarget(table)
            table.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
            XCTAssertTrue(play.waitForExistence(timeout: 8))
            checkTarget(play)
            capture("lesson-restTable" + suffix, app)
        }
        XCTAssertEqual(progress.label, initial)
    }

    func testRestAccessibilitySimplified() throws { try checkRestAccessibility("zh-Hans", "组间休息", "最小化组间休息", "完成休息") }
    func testRestAccessibilityTraditional() throws { try checkRestAccessibility("zh-Hant", "組間休息", "最小化組間休息", "結束休息") }
    func testRestAccessibilityEnglish() throws { try checkRestAccessibility("en", "Rest break", "Minimize rest timer", "End rest") }

    func testLargeScoreEnglish() { checkLargeScore("en", "End rest") }
    func testLargeScoreTraditional() { checkLargeScore("zh-Hant", "結束休息") }
    func testLargeScoreSimplified() { checkLargeScore("zh-Hans", "完成休息") }

    // A partially exposed control can report isHittable underneath the floating start button.
    // Move within the real scroll view until the entire control clears both pinned edges.
    private func reveal(_ target: XCUIElement, in app: XCUIApplication, above bottom: XCUIElement,
                        below top: XCUIElement? = nil, bottomInset: CGFloat = 0) {
        XCTAssertTrue(bottom.waitForExistence(timeout: 8))
        let bounds = app.windows.firstMatch.frame
        let record = app.otherElements["pro.authorized"].scrollViews.firstMatch
        let region = top == nil ? bounds : record.frame
        let upper = max(top?.frame.maxY ?? (bounds.minY + 80), region.minY)
        let lower = min(bottom.frame.minY - bottomInset, region.maxY)
        let distance = min(170, (lower - upper) * 0.40)
        for attempt in 0..<12 {
            let exists = target.exists
            let rect = exists ? target.frame : .zero
            if exists, target.isHittable, rect.minY >= upper, rect.maxY <= lower { return }
            let up = rect.isEmpty || rect.maxY > lower || rect.minY >= upper
            if top != nil {
                print("Training scroll \(attempt), area \(region), field \(rect)")
                if attempt % 3 == 0 {
                    if up { record.swipeUp(velocity: 600) } else { record.swipeDown(velocity: 600) }
                } else {
                    let from = record.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: up ? 0.72 : 0.28))
                    let to = record.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: up ? 0.32 : 0.68))
                    from.press(forDuration: 0.05, thenDragTo: to, withVelocity: .default, thenHoldForDuration: 0.2)
                }
                continue
            }
            let y = up ? lower - 36 : upper + 36
            let from = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: bounds.width * 0.38, dy: y - bounds.minY))
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: up ? -distance : distance)),
                       withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        capture("lesson-unreachable", app)
        XCTFail("Could not reveal \(target) between \(upper) and \(lower)")
    }

    func testMixedTrainingGridEnglish() { checkMixedTrainingGrid("en") }
    func testMixedTrainingGridTraditional() { checkMixedTrainingGrid("zh-Hant") }
    func testMixedTrainingGridSimplified() { checkMixedTrainingGrid("zh-Hans") }

    private func checkMixedTrainingGrid(_ code: String) {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=planStatuses", "-app.language.v1", code
        ])
        defer { app.terminate() }
        func text(_ simplified: String, _ traditional: String, _ english: String) -> String {
            code == "en" ? english : (code == "zh-Hant" ? traditional : simplified)
        }
        let start = element(app, "trainingHome.freeTraining")
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        tap(start, in: app)
        let search = app.searchFields.firstMatch
        let done = app.buttons["drillPicker.done"].firstMatch
        // The home action requests the picker at presentation. If UIKit still shows
        // the empty session, enter through its visible add action.
        if !done.waitForExistence(timeout: 5) && !search.exists {
            let add = text("添加训练动作", "新增訓練動作", "Add a drill")
            tap(app.buttons.matching(NSPredicate(format: "label == %@", add)).firstMatch, in: app)
        }
        if !search.waitForExistence(timeout: 3) || !search.isHittable { app.swipeDown() }
        XCTAssertTrue(search.waitForExistence(timeout: 8))
        // Search the original English aliases even when pilot copy is unavailable.
        var previous = ""
        for (id, query) in [("drill_c010", "Stop"), ("drill_c065", "Ghost"), ("drill_c060", "Safety")] {
            search.tap()
            if !previous.isEmpty {
                search.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: previous.count))
            }
            search.typeText(query)
            let choice = app.buttons["drillPicker.row." + id].firstMatch
            tap(choice, in: app)
            XCTAssertTrue(choice.isSelected, id)
            previous = query
        }
        if !done.exists || !done.isHittable {
            let dismissSearch = app.buttons.matching(NSPredicate(
                format: "label IN %@", ["Cancel", "取消", "Close", "close", "关闭", "關閉"]
            )).firstMatch
            tap(dismissSearch, in: app)
        }
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertEqual(done.label, text("完成(3)", "完成（3）", "Done (3)"))
        tap(done, in: app)

        let cases = [
            ("ball", text("0/105 球", "進球 0/105", "shots made: 0/105"),
             text("杆1, 0/15球", "桿1, 0/15球", "Shot 1, 0/15 shots")),
            ("rack", text("成功 0/120局", "成功 0/120局", "Successes 0/120 racks"),
             text("第1组, 0/15局", "第1組, 0/15局", "Set 1, 0/15 racks")),
            ("attempt", text("成功 0/120次", "成功 0/120次", "Successes 0/120 attempts"),
             text("杆1, 0/15次", "桿1, 0/15次", "Shot 1, 0/15 attempts"))
        ]
        func card(_ suffix: String) -> XCUIElement {
            app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", suffix)).firstMatch
        }
        XCTAssertTrue(card(cases[0].1).waitForExistence(timeout: 10))
        capture("lesson-three-overview-" + code, app, checkContent: true)
        for (_, suffix, _) in cases {
            XCTAssertTrue(card(suffix).exists, suffix)
        }
        let back = text("切换到总览视图", "切換到總覽", "Show overview")
        for (kind, suffix, label) in cases {
            tap(card(suffix), in: app)
            let row = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 8), label)
            XCTAssertTrue(row.isHittable, label)
            capture("lesson-three-" + kind + "-" + code, app, checkContent: true)
            tap(app.buttons.matching(NSPredicate(format: "label == %@", back)).firstMatch, in: app)
        }
        // Keep a separate score per drill even though two grids share the same denominator.
        var totals = cases.map { $0.1 }
        for (index, score) in ["2", "1", "3"].enumerated() {
            let (kind, suffix, label) = cases[index]
            tap(card(suffix), in: app)
            let first = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
            XCTAssertTrue(first.waitForExistence(timeout: 6))
            let prefix = kind == "rack" ? text("第1组", "第1組", "Set 1, ") : text("杆1", "桿1", "Shot 1, ")
            let heading = kind == "ball" ? text("进球", "進球", "Made") : text("成功", "成功", "Success")
            let total = prefix + (kind == "ball" ? text("总球", "總球", "Total") : text("总数", "總數", "Total"))
            tapMadeCell(first, in: app, heading: heading)
            tap(app.buttons["setNumberKeyboard." + score], in: app)
            let edited = label.replacingOccurrences(of: "0/15", with: score + "/15")
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label == %@", edited))
                .firstMatch.waitForExistence(timeout: 5), edited)
            XCTAssertEqual(app.textFields[prefix + heading].firstMatch.value as? String, score)
            XCTAssertEqual(app.textFields[total].firstMatch.value as? String, "15")
            let scene = kind == "ball" ? "edited" : "edited-" + kind
            capture("lesson-three-" + scene + "-" + code, app, checkContent: true)
            // The keyboard's confirmation key submits a valid set and starts its rest timer.
            // The single-drill header also has a score, so prove we leave rest and return
            // to the overview before checking any card totals.
            tap(app.buttons["setNumberKeyboard.完成"], in: app)
            if index == 0 { handleRestPrompt() }
            let endRest = app.buttons[text("完成休息", "結束休息", "End rest")].firstMatch
            XCTAssertTrue(endRest.waitForExistence(timeout: 8))
            endRest.tap()
            XCTAssertTrue(endRest.waitForNonExistence(timeout: 5))
            let toggle = app.buttons["activeTraining.switch"].firstMatch
            XCTAssertEqual(toggle.label, back)
            tap(toggle, in: app)
            XCTAssertTrue(element(app, "training.tutorial.open").waitForNonExistence(timeout: 5))
            totals[index] = suffix.replacingOccurrences(of: "0/", with: score + "/")
            for expected in totals {
                XCTAssertTrue(card(expected).waitForExistence(timeout: 5), expected)
            }
        }
        capture("lesson-three-totals-" + code, app, checkContent: true)

        let finish = element(app, "activeTraining.end")
        if finish.exists && finish.isHittable {
            tap(finish, in: app)
        } else {
            tap(element(app, "activeTraining.more"), in: app)
            tap(app.buttons[text("结束训练", "結束訓練", "End training")].firstMatch, in: app)
        }
        tap(app.alerts.buttons[text("结束", "結束", "End")], in: app)
        // The note editor takes focus on entry. Its completion bar appears only after dismissal.
        tap(element(app, "trainingNote.dismissKeyboard"), in: app)
        tap(element(app, "trainingNote.skip"), in: app)
        XCTAssertTrue(element(app, "trainingSummary.save").waitForExistence(timeout: 10))
        capture("lesson-three-summary-" + code, app, checkContent: true)
        let completed = app.images.matching(identifier: "trainingSummary.completedSet")
        XCTAssertEqual(completed.count, 3)
        XCTAssertEqual(completed.firstMatch.label, text("已完成", "已完成", "Completed"))
        let values = code == "en" ? ["3/15 attempts", "2/15 shots", "1/15 racks"] : ["3/15次", "2/15球", "1/15局"]
        for value in values {
            XCTAssertTrue(app.staticTexts[value].firstMatch.exists, value)
        }
        app.swipeUp()
        capture("lesson-three-breakdown-" + code, app, checkContent: true)
        app.swipeUp()
        capture("lesson-three-last-" + code, app, checkContent: true)
        tap(element(app, "trainingSummary.share"), in: app)
        checkScorePreview(app, code: code, scene: "three", values: values)
        let previewBack = app.navigationBars[text("分享训练", "分享訓練", "Share session")]
            .buttons[text("返回", "返回", "Back")].firstMatch
        tap(previewBack, in: app)
        XCTAssertTrue(app.scrollViews["sharePreview"].firstMatch.waitForNonExistence(timeout: 8))
        let history = element(app, "trainingSummary.history")
        XCTAssertTrue(history.waitForExistence(timeout: 10))
        XCTAssertEqual(history.label, text("查看历史记录", "查看歷史紀錄", "View history"))
        tap(history, in: app)
        let saved = app.buttons.matching(identifier: "history.drill")
        XCTAssertTrue(saved.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(saved.count, 1)
    }

    private func checkScorePreview(_ app: XCUIApplication, code: String, scene: String, values: [String]) {
        let preview = app.scrollViews["sharePreview"].firstMatch
        XCTAssertTrue(preview.waitForExistence(timeout: 12))
        capture("lesson-" + scene + "-preview-" + code, app, checkContent: true)
        preview.swipeUp()
        capture("lesson-" + scene + "-card-" + code, app, checkContent: true)
        for value in values {
            XCTAssertTrue(preview.staticTexts[value].firstMatch.exists, value)
        }
    }

    func testTrainingGridUsesDrillScoringUnits() {
        for code in ["en", "zh-Hant", "zh-Hans"] {
            for id in ["drill_c065", "drill_c060"] {
                checkGridUnit(code, id: id, large: false)
            }
        }
    }

    func testTrainingGridLargeUnitFields() {
        checkGridUnit("en", id: "drill_c065", large: true)
        checkGridUnit("zh-Hant", id: "drill_c060", large: true)
    }

    func testStraightReturnScoreUsesSuccessWithoutPocketing() {
        for (code, toggle, field, aggregate) in [
            ("en", "Show individual drill", "Shot 1, Success", "Successes 0/105 shots"),
            ("zh-Hant", "切換到單項檢視", "桿1成功", "成功 0/105球"),
            ("zh-Hans", "切换到单项视图", "杆1成功", "成功 0/105球")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-app.language.v1", code, "-deeplink.activeTraining=drill_c022"
            ])
            defer { app.terminate() }
            tap(app.buttons[toggle].firstMatch, in: app)
            let header = element(app, "training.tutorial.open")
            XCTAssertTrue(header.waitForExistence(timeout: 12))
            capture("return-score-" + code, app, checkContent: true)
            if code == "en" {
                let grid = app.staticTexts.matching(identifier: "setInputGrid")
                let total = grid.matching(NSPredicate(format: "label == %@", "Total")).firstMatch
                XCTAssertTrue(total.waitForExistence(timeout: 5))
                for label in ["Success", "Success rate"] {
                    let column = grid.matching(NSPredicate(format: "label == %@", label)).firstMatch
                    XCTAssertTrue(column.waitForExistence(timeout: 5), label)
                    XCTAssertLessThanOrEqual(column.frame.height, total.frame.height + 1, label)
                }
            }
            XCTAssertTrue(header.label.hasSuffix(aggregate), header.label)
            let entry = app.textFields.matching(NSPredicate(format: "label == %@", field)).firstMatch
            XCTAssertTrue(entry.waitForExistence(timeout: 5), field)
            XCTAssertTrue(entry.isHittable)
        }
    }

    func testRetainedTrainingPositionAfterRemovingFirstSet() {
        for (id, initial, remaining) in [
            ("drill_c060", "Shot 1 of 8", "Shot 2"),
            ("drill_c022", "Layout 1 of 2 · Shot 1 · Set 1 of 5", "Layout 1 of 2 · Shot 1 · Set 1 of 4"),
            ("drill_c056", "Layout 1 of 3 · Shot 1 of 1", "Layout 2 · Shot 1 of 1")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-app.language.v1", "en", "-deeplink.activeTraining=" + id
            ])
            defer { app.terminate() }
            let toggle = app.buttons["Show individual drill"].firstMatch
            XCTAssertTrue(toggle.waitForExistence(timeout: 12))
            toggle.tap()
            let progress = element(app, "activeTrainingSetProgress")
            XCTAssertTrue(progress.waitForExistence(timeout: 10))
            capture("lesson-position-\(id)-before", app, checkContent: true)
            XCTAssertEqual(progress.label, initial)
            let menu = app.buttons.matching(NSPredicate(format: "label == %@", "More actions")).firstMatch
            tap(menu, in: app)
            let remove = app.buttons["Delete set"].firstMatch
            XCTAssertTrue(remove.waitForExistence(timeout: 4))
            remove.tap()
            let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", remaining),
                                                     object: progress)
            let result = XCTWaiter.wait(for: [changed], timeout: 6)
            capture("lesson-position-\(id)-after", app, checkContent: true)
            XCTAssertEqual(result, .completed, progress.label)
            if id == "drill_c060" {
                XCTAssertTrue(app.buttons["Shot 2, 0/15 attempts"].exists)
                XCTAssertFalse(app.buttons["Shot 1, 0/15 attempts"].exists)
            }
        }
    }

    func testTraditionalSafetyTrainingFields() {
        checkGridUnit("zh-Hant", id: "drill_c060", large: false)
    }

    func testSimplifiedRackTrainingFields() {
        checkGridUnit("zh-Hans", id: "drill_c065", large: false)
    }

    private func checkGridUnit(_ code: String, id: String, large: Bool) {
        let size = large ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-app.language.v1", code, "-deeplink.activeTraining=" + id
        ] + size)
        defer { app.terminate() }
        let switchLabel = code == "en" ? "Show individual drill" :
            (code == "zh-Hant" ? "切換到單項檢視" : "切换到单项视图")
        let toggle = app.buttons.matching(NSPredicate(format: "label == %@", switchLabel)).firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 12))
        toggle.tap()
        // The compact grid combines the fields into a button under its parent identifier.
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", ", 0/15")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        if large {
            reveal(app.textFields["setInputMade.1"].firstMatch, in: app,
                   above: element(app, "activeTraining.minimize"), below: element(app, "activeTraining.rest"))
        }
        let rack = id == "drill_c065"
        let english = code == "en"
        let unit = english ? (rack ? " racks" : " attempts") : (rack ? "局" : "次")
        let prefix = english ? (rack ? "Set 1" : "Shot 1") :
            (code == "zh-Hant" ? (rack ? "第1組" : "桿1") : (rack ? "第1组" : "杆1"))
        XCTAssertEqual(row.label, "\(prefix), 0/15\(unit)")
        let expected = english ? (rack ? "Set 1 of 8" : "Shot 1 of 8") :
            "第 1/8 " + (code == "zh-Hant" ? (rack ? "組" : "桿") : (rack ? "组" : "杆"))
        XCTAssertEqual(element(app, "activeTrainingSetProgress").label, expected)
        let aggregate = (english ? "Successes " : "成功 ") + "0/120" + unit
        XCTAssertTrue(element(app, "training.tutorial.open").label.hasSuffix(aggregate))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label == %@", aggregate)).firstMatch.exists)
        capture("lesson-unit-\(id)-\(code)" + (large ? "-large" : ""), app, checkContent: true)
        if large {
            let made = app.textFields["setInputMade.1"].firstMatch
            let total = app.textFields["setInputTotal.1"].firstMatch
            XCTAssertEqual(made.label, prefix + (english ? ", Success" : "成功"))
            XCTAssertTrue(made.isHittable && total.isHittable)
            XCTAssertFalse(made.frame.intersects(total.frame))
            // Both unbroken titles fit in a 375 pt portrait viewport.
            if app.windows.firstMatch.frame.width >= 375 {
                XCTAssertEqual(made.frame.minY, total.frame.minY, accuracy: 1)
            }
        }
    }

    private func checkLargeScore(_ code: String, _ finish: String) {
        let app = openRestEntry(code, captureHome: true)
        let progress = element(app, "activeTrainingSetProgress")
        let toolbar = element(app, "activeTraining.minimize")
        let rest = element(app, "activeTraining.rest")
        let made = app.textFields["setInputMade.1"].firstMatch
        let total = app.textFields["setInputTotal.1"].firstMatch
        let row = element(app, "setInputRow.1")
        func shot(_ i: Int) -> String {
            code == "en" ? "Shot \(i) of 7" : (code == "zh-Hant" ? "第 \(i)/7 桿" : "第 \(i)/7 杆")
        }
        XCTAssertEqual(progress.label, shot(1))
        XCTAssertGreaterThan(progress.frame.height, 23)
        let bounds = app.windows.firstMatch.frame
        for id in ["timerToggle", "rest", "more", "minimize", "toolbarMore", "add", "notes", "switch"] {
            let button = element(app, "activeTraining." + id)
            XCTAssertTrue(button.isHittable, id)
            let frame = button.frame
            XCTAssertTrue(bounds.contains(frame), id)
            XCTAssertGreaterThanOrEqual(min(frame.width, frame.height), 44, id)
        }
        reveal(made, in: app, above: toolbar, below: rest)
        capture("lesson-largeGrid-" + code, app)
        XCTAssertEqual(made.label, code == "en" ? "Shot 1, Made" : (code == "zh-Hant" ? "桿1進球" : "杆1进球"))
        XCTAssertTrue(total.isHittable)
        XCTAssertFalse(made.frame.intersects(total.frame))
        XCTAssertGreaterThan(made.frame.height, 44)
        XCTAssertEqual(total.value as? String, "15")
        let scoreHeight = max(made.frame.maxY, total.frame.maxY) - row.frame.minY
        made.tap()
        let two = app.buttons["setNumberKeyboard.2"]
        XCTAssertTrue(two.waitForExistence(timeout: 6))
        two.tap()
        let confirm = app.buttons["setNumberKeyboard.完成"]
        XCTAssertTrue(confirm.isHittable)
        capture("lesson-largeInput-" + code, app)
        XCTAssertEqual(made.value as? String, "2")
        XCTAssertEqual(progress.label, shot(1))
        confirm.tap()
        handleRestPrompt()
        let end = app.buttons[finish].firstMatch
        XCTAssertTrue(end.waitForExistence(timeout: 6))
        end.tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: end)
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 5), .completed)
        XCTAssertEqual(progress.label, shot(2))
        // A visible row title alone is not evidence of both submitted numbers.
        let scroll = app.otherElements["pro.authorized"].scrollViews.firstMatch
        let viewport = scroll.frame
        for attempt in 0..<4 {
            let y = row.frame.minY
            if y >= viewport.minY && y + scoreHeight <= viewport.maxY { break }
            // A full swipe can skip the first card on SE. Start inside the
            // scrolling content and use two independent, short drag endpoints.
            let delta = (viewport.midY - y - scoreHeight / 2) / viewport.height
            let distance = min(abs(delta), attempt.isMultiple(of: 2) ? 0.32 : 0.22)
            let x: CGFloat = attempt.isMultiple(of: 2) ? 0.5 : 0.88
            let start: CGFloat = delta > 0 ? 0.3 : 0.7
            let end = start + (delta > 0 ? distance : -distance)
            let from = scroll.coordinate(withNormalizedOffset: CGVector(dx: x, dy: start))
            let to = scroll.coordinate(withNormalizedOffset: CGVector(dx: x, dy: end))
            from.press(forDuration: 0.05, thenDragTo: to, withVelocity: 350, thenHoldForDuration: 0.2)
        }
        capture("lesson-largeResult-" + code, app)
        XCTAssertGreaterThanOrEqual(row.frame.minY, viewport.minY)
        XCTAssertLessThanOrEqual(row.frame.minY + scoreHeight, viewport.maxY)
        XCTAssertTrue(row.label.contains("2/15"), row.label)
        XCTAssertFalse(made.exists)
        XCTAssertTrue(app.textFields["setInputMade.2"].firstMatch.exists)
    }

    // The progress element enters the tree before the navigation fade finishes.
    // Observe two real clock changes before using a frame as entry evidence.
    private func openRestEntry(_ code: String, captureHome: Bool = false) -> XCUIApplication {
        let app = XCUIApplication.launchClean(extraArgs: fixture + [
            "-app.language.v1", code, "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01", homeLanguage: captureHome ? code : nil)
        waitForRunningTraining(app)
        XCTAssertTrue(element(app, "activeTraining.rest").isHittable)
        capture("lesson-axTraining-" + code, app)
        return app
    }

    private func waitForRunningTraining(_ app: XCUIApplication) {
        let clock = element(app, "activeTraining.timer")
        XCTAssertTrue(clock.waitForExistence(timeout: 5))
        for _ in 0..<2 {
            let tick = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", clock.label), object: clock)
            XCTAssertEqual(XCTWaiter.wait(for: [tick], timeout: 5), .completed)
        }
    }

    private func checkRestAccessibility(_ code: String, _ title: String, _ collapse: String, _ finish: String) throws {
        let app = openRestEntry(code)
        let rest = element(app, "activeTraining.rest")
        tap(rest, in: app)
        handleRestPrompt()
        let heading = app.staticTexts[title].firstMatch
        let minimize = app.buttons[collapse].firstMatch
        let done = app.buttons[finish].firstMatch
        XCTAssertTrue(heading.waitForExistence(timeout: 5))
        XCTAssertTrue(minimize.isHittable)
        let add = app.buttons["+30S"].firstMatch
        capture("lesson-axRest-" + code, app)
        // Fixed 17 pt text also passes a reachability-only check on this device.
        XCTAssertGreaterThan(heading.frame.height, 25)
        XCTAssertLessThanOrEqual(add.frame.maxY, done.frame.minY)
        for button in [minimize, add, done] {
            XCTAssertGreaterThanOrEqual(min(button.frame.width, button.frame.height), 44)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(button.frame), "\(code): \(button.frame)")
        }
        let remaining = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        XCTAssertGreaterThan(remaining, 0)
        tap(app.buttons["+30S"].firstMatch, in: app)
        let extended = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        XCTAssertGreaterThan(extended, remaining + 15)
        XCTAssertLessThanOrEqual(extended, remaining + 30)
        // Take the frame after a full tick rather than during the +30 numeric transition.
        let tick = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", rest.label), object: rest)
        XCTAssertEqual(XCTWaiter.wait(for: [tick], timeout: 5), .completed)
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        capture("lesson-axExtended-" + code, app)
        tap(minimize, in: app)
        let pill = app.buttons["activeTraining.restPill"].firstMatch
        XCTAssertTrue(pill.waitForExistence(timeout: 5))
        XCTAssertFalse(element(app, "minimizedTraining.resume").exists)
        capture("lesson-axPill-" + code, app)
        let before = pill.frame
        pill.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.45)))
        let window = app.windows.firstMatch.frame
        let docked = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            pill.exists && pill.frame.maxY < before.minY && abs(window.maxX - pill.frame.maxX - 12) < 1
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [docked], timeout: 5), .completed)
        capture("lesson-axDocked-" + code, app)
        tap(pill, in: app)
        tap(done, in: app)
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
        XCTAssertFalse(pill.exists)
        XCTAssertTrue(element(app, "activeTrainingSetProgress").exists)
        capture("lesson-axReturned-" + code, app)
    }

    func testRestResumeFromScheduleRow() throws {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", "en"])
        let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        enterFocusedDrill(app, id: id)
        let rest = element(app, "activeTraining.rest")
        tap(rest, in: app)
        handleRestPrompt()
        for _ in 0..<2 { tap(app.buttons["+30S"].firstMatch, in: app) }
        let start = Date()
        let remaining = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        tap(app.buttons["Minimize rest timer"].firstMatch, in: app)
        tap(element(app, "activeTraining.minimize"), in: app)
        let floating = element(app, "minimizedTraining.resume")
        XCTAssertTrue(floating.waitForExistence(timeout: 8))
        let row = element(app, id)
        let action = app.buttons[id + ".start"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        if !action.exists { tap(row, in: app) }
        XCTAssertTrue(action.waitForExistence(timeout: 5))
        if action.frame.intersects(floating.frame) {
            floating.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: 0.35)))
        }
        capture("lesson-rowResume-en", app)
        XCTAssertTrue(row.label.contains("In progress"), row.label)
        XCTAssertEqual(app.buttons.matching(identifier: id + ".start").count, 1)
        XCTAssertEqual(action.label, "Resume training")
        XCTAssertFalse(action.frame.intersects(floating.frame))
        tap(action, in: app)
        XCTAssertTrue(app.buttons["End rest"].firstMatch.waitForExistence(timeout: 8))
        let left = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        XCTAssertEqual(Double(remaining - left), Date().timeIntervalSince(start), accuracy: 3)
        XCTAssertGreaterThan(left, 60)
        XCTAssertEqual(element(app, "activeTrainingSetProgress").label, "Shot 1 of 7")
        capture("lesson-rowRestored-en", app)
        tap(app.buttons["End rest"].firstMatch, in: app)
    }

    func testRestNotificationUsesNewLanguage() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        // A previous navigation test can fail while a manual language remains selected.
        // Restore the fixture's system preference through the real settings screen.
        if !element(app, "动作库").waitForExistence(timeout: 5) {
            let english = element(app, "Drills").exists
            openLanguages(app, profile: english ? "Profile" : "我的", general: english ? "General" : "一般設定")
            tap(element(app, "settings.language.system"), in: app)
            XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
            app.terminate()
            app.launch()
        }
        XCTAssertTrue(element(app, "动作库").waitForExistence(timeout: 12))
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let rest = element(app, "activeTraining.rest")
        tap(rest, in: app)
        handleRestPrompt()
        tap(app.buttons["最小化组间休息"].firstMatch, in: app)
        tap(element(app, "activeTraining.minimize"), in: app)
        openLanguages(app, profile: "我的", general: "通用设置")
        tap(element(app, "settings.language.en"), in: app)
        XCTAssertTrue(app.navigationBars["Language"].waitForExistence(timeout: 5))
        XCUIDevice.shared.press(.home)
        XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let notification = board.staticTexts["Rest break over"].firstMatch
        XCTAssertTrue(notification.waitForExistence(timeout: 70))
        let body = board.staticTexts["You’re ready for the next set."].firstMatch
        XCTAssertTrue(body.waitForExistence(timeout: 3))
        // The accessibility tree can precede the banner's slide-in animation.
        RunLoop.current.run(until: Date().addingTimeInterval(0.75))
        capture("lesson-deliveredRest-en", board)
        XCTAssertTrue(notification.exists && body.exists)
        XCTAssertFalse(board.staticTexts["组间休息结束"].firstMatch.exists)
        app.activate()
        tap(element(app, "minimizedTraining.resume"), in: app)
        XCTAssertTrue(rest.waitForExistence(timeout: 10))
        XCTAssertEqual(rest.label, "Rest interval")
        XCTAssertFalse(app.buttons["+30S"].exists)
        tap(element(app, "activeTraining.minimize"), in: app)
        tap(element(app, "settings.language.system"), in: app)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
    }

    func testRestSessionFollowsLanguage() throws {
        try changeLanguageDuringRest(inspectActivity: false)
    }

    func testRestActivityFollowsLanguage() throws {
        try changeLanguageDuringRest(inspectActivity: true)
    }

    private func changeLanguageDuringRest(inspectActivity: Bool) throws {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let rest = element(app, "activeTraining.rest")
        let extend = app.buttons["+30S"].firstMatch
        let resume = element(app, "minimizedTraining.resume")
        tap(rest, in: app)
        handleRestPrompt()
        for _ in 0..<4 { tap(extend, in: app) }
        let start = Date()
        let remaining = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
        XCTAssertGreaterThan(remaining, 120)
        capture("lesson-restSession-zh-Hans", app)

        let board = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func notifications(_ code: String, title: String, drill: String) {
            XCUIDevice.shared.press(.home)
            XCTAssertTrue(app.wait(for: .runningBackground, timeout: 10))
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.005))
                .press(forDuration: 0.1, thenDragTo: board.coordinate(withNormalizedOffset: CGVector(dx: 0.08, dy: 0.8)))
            if code == "zh-Hans" {
                let grant = board.buttons.matching(NSPredicate(format: "label IN %@",
                    ["始终允许", "一律允許", "Always Allow", "允许", "允許", "Allow"])).firstMatch
                if grant.waitForExistence(timeout: 3), board.debugDescription.contains("CuePhys") { grant.tap() }
            }
            let shown = board.staticTexts[title].firstMatch.waitForExistence(timeout: 6)
            capture("lesson-systemRest-" + code, board)
            XCTAssertTrue(shown)
            XCTAssertTrue(board.staticTexts[drill].firstMatch.exists)
            // This selector runs on a phone with Dynamic Island.
            XCUIDevice.shared.press(.home)
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                board.icons.allElementsBoundByIndex.contains { $0.isHittable }
            }, object: nil)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 8), .completed)
            capture("lesson-compactRest-" + code, board)
            board.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.035)).press(forDuration: 1)
            let expanded = board.staticTexts[title].firstMatch.waitForExistence(timeout: 5)
            capture("lesson-islandRest-" + code, board)
            XCTAssertTrue(expanded)
            app.activate()
        }

        if inspectActivity { notifications("zh-Hans", title: "组间休息", drill: "定杆停点") }
        var collapse = "最小化组间休息"
        for (code, title, label, prefix, next) in [
            ("zh-Hant", "語言", "組間休息", "繼續訓練", "最小化組間休息"),
            ("en", "Language", "Rest break", "Resume training", "Minimize rest timer")
        ] {
            tap(app.buttons[collapse].firstMatch, in: app)
            tap(element(app, "activeTraining.minimize"), in: app)
            XCTAssertTrue(resume.waitForExistence(timeout: 8))
            if code == "zh-Hant" { openLanguages(app, profile: "我的", general: "通用设置") }
            tap(element(app, "settings.language." + code), in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            capture("lesson-restLanguage-" + code, app)
            XCTAssertTrue(resume.label.hasPrefix(prefix), resume.label)
            tap(resume, in: app)
            XCTAssertTrue(app.staticTexts[label].firstMatch.waitForExistence(timeout: 8))
            capture("lesson-restSession-" + code, app)
            let left = try XCTUnwrap(Int(rest.label.filter(\.isNumber)))
            XCTAssertEqual(Double(remaining - left), Date().timeIntervalSince(start), accuracy: 3)
            XCTAssertEqual(extend.label, code == "en" ? "Add 30 seconds to rest" : "增加 30 秒休息時間")
            if inspectActivity { notifications(code, title: label, drill: code == "en" ? "Stop Shots" : "定桿停點") }
            collapse = next
        }
        tap(app.buttons["End rest"].firstMatch, in: app)
        XCTAssertTrue(extend.waitForNonExistence(timeout: 5))
        XCTAssertEqual(element(app, "activeTrainingSetProgress").label, "Shot 1 of 7")
        tap(element(app, "activeTraining.minimize"), in: app)
        tap(element(app, "settings.language.system"), in: app)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
    }

    func test_tabSelection_afterLanguageChange_keepsEachPageState() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-accountData.uiFixture", "-v50.inMemoryStore", "-v53.authenticatedProfileFixture", "-forcePremium"
        ])
        defer { app.terminate() }
        let tabs = app.tabBars.firstMatch
        let home = app.buttons["trainingHome.dailyClearance"]
        let intro = app.buttons["levelFilter_入门"]
        let position = app.buttons["angleHomeTab_走位"]
        let loaded = app.staticTexts["statistics.ready"].firstMatch
        let simplified = ["训练", "动作库", "练习", "记录", "我的"]
        let traditional = ["訓練", "動作庫", "練習", "紀錄", "我的"]
        let english = ["Training", "Drills", "Practice", "History", "Profile"]

        func select(_ label: String) {
            let button = tabs.buttons[label]
            XCTAssertTrue(button.waitForExistence(timeout: 10), label)
            XCTAssertTrue(button.isHittable, label)
            button.tap()
            XCTAssertTrue(button.isSelected, label)
        }

        func checkTabs(_ labels: [String], selected: String) {
            XCTAssertTrue(tabs.waitForExistence(timeout: 10))
            let buttons = tabs.buttons.allElementsBoundByIndex
            XCTAssertEqual(buttons.map { $0.label }, labels)
            XCTAssertEqual(buttons.filter { $0.isSelected }.map { $0.label }, [selected])
            for button in buttons {
                XCTAssertTrue(button.isHittable, button.label)
            }
        }

        XCTAssertTrue(home.waitForExistence(timeout: 40))
        checkTabs(simplified, selected: "训练")
        select("动作库")
        tap(intro, in: app)
        XCTAssertTrue(intro.isSelected)
        select("练习")
        tap(position, in: app)
        XCTAssertTrue(position.isSelected)
        select("记录")
        tap(app.buttons["统计"].firstMatch, in: app)
        XCTAssertTrue(loaded.waitForExistence(timeout: 15))
        tap(app.buttons["月"].firstMatch, in: app)
        XCTAssertTrue(app.buttons["月"].firstMatch.isSelected)
        capture("lesson-tabs-start", app, checkContent: true)
        var previous = simplified
        var general = "通用设置"
        for (code, labels, title, parent, level, topic, stats, month) in [
            ("en", english, "Language", "General", "Introductory", "Position play", "Stats", "Month"),
            ("zh-Hant", traditional, "語言", "一般設定", "入門", "走位", "統計", "月"),
            ("system", simplified, "语言", "通用设置", "入门", "走位", "统计", "月")
        ] {
            select(previous[4])
            tap(element(app, general), in: app)
            tap(element(app, "settings.language"), in: app)
            let preference = app.buttons["settings.language." + code]
            tap(preference, in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 8))
            XCTAssertTrue(preference.isSelected)
            app.navigationBars[title].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars[parent].waitForExistence(timeout: 8))
            app.navigationBars[parent].buttons.firstMatch.tap()
            checkTabs(labels, selected: labels[4])
            capture("lesson-tabs-profile-" + code, app, checkContent: true)

            select(labels[3])
            XCTAssertTrue(loaded.waitForExistence(timeout: 15))
            XCTAssertTrue(app.buttons[stats].firstMatch.isSelected)
            XCTAssertTrue(app.buttons[month].firstMatch.isSelected)
            capture("lesson-tabs-stats-" + code, app, checkContent: true)
            select(labels[2])
            XCTAssertTrue(position.waitForExistence(timeout: 10))
            XCTAssertTrue(position.isSelected)
            XCTAssertEqual(position.label, topic)
            capture("lesson-tabs-practice-" + code, app, checkContent: true)
            select(labels[1])
            XCTAssertTrue(intro.waitForExistence(timeout: 10))
            XCTAssertTrue(intro.isSelected)
            XCTAssertEqual(intro.label, level)
            capture("lesson-tabs-drills-" + code, app, checkContent: true)
            select(labels[0])
            XCTAssertTrue(home.waitForExistence(timeout: 10))
            capture("lesson-tabs-training-" + code, app, checkContent: true)
            previous = labels
            general = parent
        }
    }

    func testNativeLanguageBackTitle() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        openLanguages(app, profile: "我的", general: "通用设置")
        for (code, title, previous) in [("zh-Hant", "語言", "一般設定"), ("en", "Language", "General"), ("system", "语言", "通用设置")] {
            tap(element(app, "settings.language." + code), in: app)
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 5))
            let back = bar.buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            let lang = code == "system" ? "zh-Hans" : code
            capture("lesson-nativeBack-" + lang, app)
            XCTAssertEqual(back.label, previous)
            if #available(iOS 26, *) {
                XCTAssertEqual(back.frame.width, 44, accuracy: 1)
                XCTAssertGreaterThanOrEqual(back.frame.height, 44)
            }
            back.tap()
            XCTAssertTrue(app.navigationBars[previous].waitForExistence(timeout: 5))
            capture("lesson-nativeGeneral-" + lang, app)
            if code != "system" { tap(element(app, "settings.language"), in: app) }
        }
    }

    func testUnknownLanguageShowsSystemSelectionAndEffectiveSecondPreference() {
        // An unknown raw preference in the launch domain exercises the picker UI only.
        // The isolated legacy-store test covers persistence without this override.
        let app = XCUIApplication()
        app.launchArguments += [
            "-AppleLanguages", #"(fr,"zh-HK",en)"#, "-AppleLocale", "zh_CN",
            "-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
            "-app.language.v1", "old-unsupported"
        ]
        app.launch()
        defer { app.terminate() }
        XCTAssertTrue(element(app, "動作庫").waitForExistence(timeout: 18))
        tap(element(app, "我的"), in: app)
        tap(element(app, "一般設定"), in: app)
        let row = app.buttons["settings.language"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        XCTAssertTrue(row.label.contains("語言") && row.label.contains("繁體中文"), row.label)
        capture("language-unknown-effective-zh-Hant", app)
        tap(row, in: app)
        XCTAssertTrue(app.navigationBars["語言"].waitForExistence(timeout: 8))
        let options = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "settings.language."))
        XCTAssertTrue(app.buttons["settings.language.system"].waitForExistence(timeout: 8))
        XCTAssertEqual(options.count, 4)
        for (key, title) in [("system", "跟隨系統"), ("zh-Hans", "简体中文"), ("zh-Hant", "繁體中文"), ("en", "English")] {
            let option = app.buttons["settings.language." + key]
            XCTAssertEqual(option.label, title)
            XCTAssertEqual(option.isSelected, key == "system", key)
        }
        capture("language-unknown-options-zh-Hant", app)
    }

    private func checkLanguageOptions(_ app: XCUIApplication, selected: String, automatic: String) {
        let choices = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "settings.language."))
        XCTAssertEqual(choices.count, 4)
        var previousBottom = -CGFloat.infinity
        for (id, label) in [("system", automatic), ("zh-Hans", "简体中文"), ("zh-Hant", "繁體中文"), ("en", "English")] {
            let row = app.buttons["settings.language." + id]
            XCTAssertEqual(row.label, label)
            XCTAssertEqual(row.isSelected, id == selected, id)
            XCTAssertTrue(row.isHittable, id)
            let bounds = row.frame
            XCTAssertGreaterThanOrEqual(bounds.height, 44)
            XCTAssertGreaterThanOrEqual(bounds.minY.nextUp, previousBottom, id)
            previousBottom = bounds.maxY
        }
    }

    func testLanguageSelectionInResizedPadWindow() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Requires an iPad window")
        guard #available(iOS 26.0, *) else { throw XCTSkip("Requires resizable windows") }
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        defer {
            XCUIDevice.shared.orientation = .portrait
            app.terminate()
        }
        app.maximizeTrainingTestWindow()
        openLanguages(app, profile: "我的", general: "通用设置")
        orientPad(app, landscape: true)
        let window = app.windows.firstMatch
        let full = window.frame
        capture("language-window-full", app, checkContent: true)

        // Use the system resize handle. A forced SwiftUI frame cannot test window controls or safe areas.
        let origin = window.coordinate(withNormalizedOffset: .zero)
        origin.withOffset(.init(dx: full.width - 7, dy: full.height - 7)).press(
            forDuration: 0.5,
            thenDragTo: origin.withOffset(.init(dx: full.width * 0.5, dy: full.height * 0.88)))
        let resized = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let frame = window.frame
            return frame.width > 0 && frame.width <= full.width * 0.60 && frame.height > full.height * 0.60
        }, object: window)
        XCTAssertEqual(XCTWaiter.wait(for: [resized], timeout: 10), .completed, "Expected actual narrow iPad window")
        for (id, title, automatic) in [("zh-Hans", "语言", "跟随系统"), ("zh-Hant", "語言", "跟隨系統"),
                                        ("en", "Language", "System default")] {
            let row = app.buttons["settings.language." + id]
            XCTAssertTrue(row.isHittable, id)
            row.tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            checkLanguageOptions(app, selected: id, automatic: automatic)
            XCTAssertLessThanOrEqual(window.frame.width, full.width * 0.60)
            capture("language-window-" + id, app, checkContent: true)
            if id == "en", window.frame.width <= 375 {
                let footer = app.staticTexts["language.preview.notice"]
                XCTAssertTrue(footer.exists)
                XCTAssertTrue(footer.label.hasSuffix("Simplified Chinese."))
                // UIKit reports the same 30-point footer for clipped and wrapped
                // text. Verify the visible line endings separately in the capture.
                XCTAssertTrue(footer.isHittable)
                XCTAssertTrue(window.frame.contains(footer.frame))
            }
        }
        // When the window touches the top of the display, the system clock adds
        // an inset above the traffic lights. Use the real toolbar as the anchor.
        let bar = app.navigationBars["Language"].frame
        let controlsY = bar.minY - window.frame.minY + 22
        let corner = window.coordinate(withNormalizedOffset: .zero)
        corner.withOffset(.init(dx: 42, dy: controlsY)).tap()
        func restored(within timeout: TimeInterval) -> Bool {
            let restored = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                abs(window.frame.width - full.width) < 1 && abs(window.frame.height - full.height) < 1
            }, object: window)
            return XCTWaiter.wait(for: [restored], timeout: timeout) == .completed
        }
        if !restored(within: 1) {
            capture("language-window-controls", app)
            corner.withOffset(.init(dx: 104, dy: controlsY)).tap()
        }
        XCTAssertTrue(restored(within: 8), "The system must restore the original landscape frame")
        XCTAssertEqual(window.frame.width, full.width, accuracy: 1)
        XCTAssertTrue(app.navigationBars["Language"].exists)
        checkLanguageOptions(app, selected: "en", automatic: "System default")
        capture("language-window-restored", app, checkContent: true)
        // launchClean sets AppleLanguages, but deliberately retains the in-app preference.
        // Leave the fixture in system mode through the same settings UI as the user.
        app.buttons["settings.language.system"].tap()
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
        checkLanguageOptions(app, selected: "system", automatic: "跟随系统")
        capture("language-window-system", app, checkContent: true)
    }

    func testLanguageSwitchPersistsAndReturnsToSystem() throws {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad {
            app.maximizeTrainingTestWindow()
            orientPad(app, landscape: false)
        }
        defer {
            if pad { XCUIDevice.shared.orientation = .portrait }
            app.terminate()
        }
        func checkOptions(_ selected: String, automatic: String) {
            checkLanguageOptions(app, selected: selected, automatic: automatic)
        }
        openLanguages(app, profile: "我的", general: "通用设置")
        let languages = [("zh-Hans", "语言", "跟随系统"), ("zh-Hant", "語言", "跟隨系統"), ("en", "Language", "System default")]
        func selectLanguage(_ id: String, _ title: String, _ automatic: String) {
            let choice = element(app, "settings.language." + id)
            tap(choice, in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            XCTAssertTrue(choice.isSelected)
            checkOptions(id, automatic: automatic)
        }
        for (id, title, automatic) in languages {
            selectLanguage(id, title, automatic)
            capture("language-" + id, app)
        }
        if pad {
            orientPad(app, landscape: true)
            XCTAssertEqual(XCUIDevice.shared.orientation, .landscapeLeft)
            XCTAssertTrue(app.navigationBars["Language"].exists)
            checkOptions("en", automatic: "System default")
            capture("language-en-device-turned", app, checkContent: true)
            for (id, title, automatic) in languages {
                if !XCUIDevice.shared.orientation.isLandscape { orientPad(app, landscape: true) }
                selectLanguage(id, title, automatic)
                let window = app.windows.firstMatch.frame
                XCTAssertGreaterThan(window.width, window.height)
                capture("language-" + id + "-wide", app, checkContent: true)
                orientPad(app, landscape: false)
                XCTAssertTrue(app.navigationBars[title].exists)
                checkOptions(id, automatic: automatic)
                capture("language-" + id + "-device-restored", app, checkContent: true)
            }
        }
        app.terminate()
        app.launch()
        XCTAssertTrue(element(app, "Drills").waitForExistence(timeout: 18))
        capture("language-relaunch", app)
        openLanguages(app, profile: "Profile", general: "General")
        checkOptions("en", automatic: "System default")
        tap(element(app, "settings.language.system"), in: app)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 5))
        checkOptions("system", automatic: "跟随系统")
        capture("language-system-zh-Hans", app)
        app.terminate()
        app.launch()
        XCTAssertTrue(element(app, "动作库").waitForExistence(timeout: 18))

        // Change only Apple's language list. Keep the region and the saved "system" option.
        let index = try XCTUnwrap(app.launchArguments.firstIndex(of: "-AppleLanguages")) + 1
        for (name, preferences, traditional) in [
            ("TW", #"("zh-TW")"#, true), ("HK", #"("zh-HK")"#, true),
            ("English", "(en)", false), ("Second", #"(fr,"zh-TW",en)"#, true)
        ] {
            app.terminate()
            app.launchArguments[index] = preferences
            app.launch()
            XCTAssertTrue(element(app, traditional ? "動作庫" : "Drills").waitForExistence(timeout: 18), name)
            openLanguages(app, profile: traditional ? "我的" : "Profile", general: traditional ? "一般設定" : "General")
            let system = element(app, "settings.language.system")
            XCTAssertTrue(system.isSelected)
            XCTAssertEqual(system.label, traditional ? "跟隨系統" : "System default")
            XCTAssertTrue(app.navigationBars[traditional ? "語言" : "Language"].exists)
            checkOptions("system", automatic: traditional ? "跟隨系統" : "System default")
            capture("lesson-system" + name + (traditional ? "-zh-Hant" : "-en"), app)
        }
    }

    func testPlanComposerAtLargestEnglishSize() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-deeplink.planDetail=plan_beginner",
            "-v54.planState=current", "-app.language.v1", "en",
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        let cta = app.buttons["planDetail.primaryCTA"].firstMatch
        XCTAssertTrue(cta.waitForExistence(timeout: 15))
        XCTAssertEqual(cta.label, "Plan today")
        XCTAssertTrue(cta.isHittable)
        capture("lesson-largePlan-en", app)
        let name = app.staticTexts.matching(NSPredicate(format: "label == %@", "Fundamentals")).firstMatch
        XCTAssertTrue(name.isHittable)
        // On the SE at AX5 a two-line "Fundamenta / ls" was 137.5 pt tall.
        XCTAssertLessThan(name.frame.height, 80, "Keep this single plan name intact")
        XCTAssertLessThanOrEqual(name.frame.maxX, app.windows.firstMatch.frame.maxX - 12)
        cta.tap()
        let action = app.buttons["planDetail.addToToday"].firstMatch
        XCTAssertTrue(action.waitForExistence(timeout: 8))
        XCTAssertTrue(action.isEnabled && action.isHittable)
        let list = app.collectionViews.firstMatch
        XCTAssertTrue(list.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(list.frame.height, 44)
        capture("lesson-largeArrange-en", app)
        let summary = element(app, "planDetail.arrangementSummary")
        for _ in 0..<12 {
            if summary.exists && summary.isHittable && summary.frame.maxY <= action.frame.minY { break }
            list.swipeUp()
        }
        capture("lesson-largeSelection-en", app)
        XCTAssertTrue(summary.label.contains("1"), summary.label)
        XCTAssertTrue(summary.isHittable)
        XCTAssertLessThanOrEqual(summary.frame.maxY, action.frame.minY + 1)
        XCTAssertTrue(action.isEnabled && action.isHittable)
        tap(app.buttons["planDetail.cancelArrangement"].firstMatch, in: app)
        XCTAssertTrue(cta.waitForExistence(timeout: 8))
    }

    func testDiagonalLessonTitlesInComposer() {
        for (code, basics, check) in [
            ("zh-Hans", "五分点入门", "五分点检验"),
            ("zh-Hant", "對角線控球入門", "對角線控球檢測"),
            ("en", "Diagonal Shot Basics", "Diagonal Shot Check")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-deeplink.planDetail=plan_beginner",
                "-v54.planState=current", "-app.language.v1", code
            ])
            let cta = app.buttons["planDetail.primaryCTA"].firstMatch
            XCTAssertTrue(cta.waitForExistence(timeout: 15))
            cta.tap()
            let action = app.buttons["planDetail.addToToday"].firstMatch
            XCTAssertTrue(action.waitForExistence(timeout: 8))
            let prefix = "planDetail.select.plan_beginner.stage03.lesson0"
            let second = app.buttons[prefix + "2"].firstMatch
            let third = app.buttons[prefix + "3"].firstMatch
            let list = app.collectionViews.firstMatch
            XCTAssertTrue(list.waitForExistence(timeout: 5))
            for _ in 0..<6 {
                if third.exists && third.isHittable && third.frame.maxY <= action.frame.minY { break }
                list.swipeUp()
            }
            capture("lesson-diagonal-" + code, app)
            XCTAssertTrue(second.isHittable && third.isHittable)
            XCTAssertTrue(second.label.hasPrefix(basics), second.label)
            XCTAssertTrue(third.label.hasPrefix(check), third.label)
            XCTAssertTrue(action.isEnabled)
            app.terminate()
        }
    }

    func testBuildTemplateEnglish() { checkTemplateFlow("en") }
    func testBuildTemplateTraditional() { checkTemplateFlow("zh-Hant") }
    func testBuildTemplateSimplified() { checkTemplateFlow("zh-Hans") }

    private func checkTemplateFlow(_ code: String) {
        func text(_ simplified: String, _ traditional: String, _ english: String) -> String {
            code == "en" ? english : code == "zh-Hant" ? traditional : simplified
        }
        let guest = "pilot-builder-" + UUID().uuidString.lowercased()
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=templateCard", "-v54.templateCount=1",
            "-syncRepair.loginSheet", "-auth.deviceGuestID", guest, "-app.language.v1", code
        ])
        func record(_ stage: String) { capture("language-builder-\(stage)-\(code)", app) }
        func press(_ id: String) {
            let target = app.buttons[id].firstMatch
            XCTAssertTrue(target.waitForExistence(timeout: 8), id)
            let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: target)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 5), .completed, id)
            target.tap()
        }
        func bar(_ title: String) {
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10), title)
        }
        let more = app.buttons["trainingHome.moreMenu"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 15))
        XCTAssertTrue(more.isHittable)
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let help = text("使用帮助", "使用說明", "Help")
        press(help)
        bar(help)
        let prompt = text("怎样安排今天的训练？", "今天的訓練要怎麼安排？", "How do I plan today’s training?")
        app.openScheduleQuestion(prompt)
        let browse = text("浏览训练计划", "瀏覽訓練計畫", "Browse training plans")
        XCTAssertTrue(app.buttons[browse].waitForExistence(timeout: 6))
        record("help")
        press(browse)
        let plans = text("训练计划", "訓練計畫", "Training plans")
        bar(plans)
        record("plans")
        let templateID = "planList.template.edit.11111111-2222-3333-4444-555555555555"
        let title = text("半台直线球", "半檯直線球", "Half-Table Straight Shots")
        func openTemplate() {
            let card = app.buttons[templateID].firstMatch
            for _ in 0..<16 {
                if card.exists && card.isHittable { break }
                app.swipeUp()
            }
            XCTAssertTrue(card.isHittable)
            XCTAssertTrue(card.label.contains("测试名字"))
            XCTAssertTrue(card.label.contains(title), card.label)
            card.tap()
            bar(text("编辑模版", "編輯範本", "Edit template"))
            let field = app.textFields["customPlanNameField"].firstMatch
            XCTAssertTrue(field.waitForExistence(timeout: 5))
            XCTAssertEqual(field.value as? String, "测试名字")
        }
        openTemplate()
        record("edit")
        press("customPlan.addDrill")
        bar(text("选择训练动作", "選擇練習動作", "Choose drills"))
        let row = app.buttons["drillPicker.row.drill_c001"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        XCTAssertTrue(row.isSelected)
        XCTAssertTrue(row.label.contains(title))
        record("picker")
        row.tap()
        XCTAssertFalse(row.isSelected)
        row.tap()
        XCTAssertTrue(row.isSelected)
        XCTAssertEqual(app.buttons["drillPicker.done"].firstMatch.label, text("完成(1)", "完成（1）", "Done (1)"))
        press("drillPicker.done")
        let settings = "customPlan.settings.drill_c001"
        let rounds = app.steppers["customPlan.rounds"].firstMatch
        func openRounds(_ count: String) {
            press(settings)
            bar(text("训练设置", "訓練設定", "Training settings"))
            XCTAssertTrue(rounds.waitForExistence(timeout: 6))
            XCTAssertEqual(rounds.label, text("遍数", "遍數", "Full passes"))
            XCTAssertEqual(rounds.value as? String, count)
            XCTAssertTrue(app.staticTexts[title].firstMatch.exists)
        }
        openRounds("1")
        XCTAssertEqual(rounds.buttons.count, 2)
        rounds.buttons.element(boundBy: 1).tap()
        XCTAssertEqual(rounds.value as? String, "2")
        record("rounds")
        press("customPlan.done")
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: rounds)
        XCTAssertEqual(XCTWaiter.wait(for: [dismissed], timeout: 8), .completed)
        let editor = app.navigationBars[text("编辑模版", "編輯範本", "Edit template")]
        let menu = editor.descendants(matching: .any).matching(identifier: "customPlan.save").firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        XCTAssertTrue(menu.isEnabled)
        XCTAssertEqual(menu.label, text("保存", "儲存", "Save"))
        XCTAssertTrue(editor.frame.contains(menu.frame))
        record("updated")
        // iOS 17 exposes both the toolbar menu and its nested label under the same identifier.
        // Exercise the on-screen menu and verify a separate menu action is actually presented.
        menu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let saveOnly = text("仅保存", "只儲存", "Save only")
        XCTAssertTrue(app.buttons[saveOnly].waitForExistence(timeout: 5))
        record("save")
        press(saveOnly)
        bar(plans)
        openTemplate()
        openRounds("2")
        record("reopened")
        press("customPlan.done")
    }

    func testTemplateDeletionFailurePreservesUserTitle() {
        for (code, manage, delete, cancel, warning, failed) in [
            ("zh-Hans", "管理模版，测试名字", "删除", "取消",
             "确定要删除「测试名字」吗？此操作不可撤销。", "删除失败，请稍后重试"),
            ("zh-Hant", "管理範本，测试名字", "刪除", "取消",
             "確定要刪除「测试名字」嗎？此操作無法復原。", "無法刪除範本，請稍後再試"),
            ("en", "Manage template, 测试名字", "Delete", "Cancel",
             "Delete “测试名字”? This can’t be undone.", "Couldn’t delete the template. Try again later.")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=templateCard", "-v54.templateCount=1",
                "-languagePilot.templateSaveFailure", "-app.language.v1", code
            ])
            let menu = app.buttons["trainingHome.template.menu.11111111-2222-3333-4444-555555555555"].firstMatch
            let start = element(app, "trainingHome.startTraining")
            XCTAssertTrue(start.waitForExistence(timeout: 15))
            let shelf = app.buttons["trainingHome.templates"].firstMatch
            reveal(shelf, in: app, above: start)
            XCTAssertEqual(shelf.label, code == "en" ? "My templates" : code == "zh-Hant" ? "我的範本" : "我的模版")
            shelf.tap()
            reveal(menu, in: app, above: start)
            XCTAssertEqual(menu.label, manage)
            let editID = "trainingHome.template.edit.11111111-2222-3333-4444-555555555555"
            let edit = app.buttons[editID].firstMatch
            // The menu alone can be visible while the floating start action
            // covers the practice count at the bottom of the same card.
            reveal(edit, in: app, above: start)
            let title = code == "en" ? "Edit template, 测试名字" : code == "zh-Hant" ? "編輯範本，测试名字" : "编辑模版，测试名字"
            let practiced = code == "en" ? "Practiced 3 times" : code == "zh-Hant" ? "已練習 3 次" : "已练 3 次"
            let scheduled = code == "en" ? "Scheduled today" : code == "zh-Hant" ? "已排入今日訓練" : "已在今日安排"
            XCTAssertEqual(app.buttons[editID + ".cover"].firstMatch.label, title)
            let status = app.staticTexts.matching(identifier: editID + ".status")
            for text in [scheduled, practiced] {
                let item = status.matching(NSPredicate(format: "label == %@", text)).firstMatch
                XCTAssertTrue(item.waitForExistence(timeout: 3))
                let frame = item.frame
                XCTAssertGreaterThanOrEqual(frame.minX, 0)
                XCTAssertLessThanOrEqual(frame.maxX, app.windows.firstMatch.frame.maxX)
                XCTAssertLessThanOrEqual(frame.maxY, start.frame.minY)
            }
            let editName = edit.label
            let actionName = code == "en" ? "Half-Table Straight Shots" : code == "zh-Hant" ? "半檯直線球" : "半台直线球"
            XCTAssertTrue(editName.hasPrefix(title) && editName.contains(actionName) && editName.hasSuffix(practiced), editName)
            if code != "zh-Hans" { XCTAssertFalse(editName.contains("半台直线球"), editName) }
            capture("lesson-templateName-" + code, app)
            for confirm in [false, true] {
                tap(menu, in: app)
                tap(app.buttons[delete].firstMatch, in: app)
                let message = app.staticTexts[warning].firstMatch
                XCTAssertTrue(message.waitForExistence(timeout: 5))
                if !confirm { capture("lesson-templateConfirm-" + code, app) }
                let choice = app.buttons[confirm ? delete : cancel].firstMatch
                if !confirm && !choice.exists {
                    // Newer system popovers dismiss outside the sheet and
                    // have no Cancel row. Require that specific system region.
                    let outside = app.otherElements["PopoverDismissRegion"].firstMatch
                    XCTAssertTrue(outside.waitForExistence(timeout: 3))
                    let popover = app.popovers.firstMatch
                    XCTAssertTrue(popover.exists)
                    let point = outside.coordinate(withNormalizedOffset: CGVector(dx: 0.05, dy: 0.15))
                    XCTAssertFalse(popover.frame.contains(point.screenPoint))
                    point.tap()
                } else {
                    tap(choice, in: app)
                }
                let toast = app.staticTexts[failed].firstMatch
                if confirm {
                    XCTAssertTrue(toast.waitForExistence(timeout: 3))
                    capture("lesson-templateFailure-" + code, app)
                    XCTAssertLessThanOrEqual(edit.frame.maxY, start.frame.minY)
                }
                XCTAssertTrue(message.waitForNonExistence(timeout: 5))
                if !confirm { XCTAssertFalse(toast.exists, "Cancel must not try to delete the template") }
                XCTAssertTrue(menu.waitForExistence(timeout: 5))
                XCTAssertEqual(menu.label, manage)
            }
            tap(menu, in: app)
            XCTAssertTrue(app.buttons[delete].firstMatch.waitForExistence(timeout: 5))
            capture("lesson-templateKept-" + code, app)
            app.terminate()
        }
    }

    func testPlanHomeEnglish() { checkPlanHome("en", "Introductory", "Fundamentals", "Plan today", "Stop Shots", "Current", "Add to today’s schedule") }
    func testPlanHomeTraditional() { checkPlanHome("zh-Hant", "入門", "基本功", "安排今天", "定桿停點", "目前", "加入今日安排") }
    func testPlanHomeSimplified() { checkPlanHome("zh-Hans", "入门", "基本功", "编排今天", "定杆停点", "当前", "加入今日安排") }

    func testAccuracyPlanIdenticalTraditionalNameHasNoFallbackBadge() {
        let app = XCUIApplication.launchClean(extraArgs: ["-forcePremium", "-v50.inMemoryStore", "-v54.forceLight",
            "-v54.todayState=planStatuses", "-app.language.v1", "zh-Hant"])
        defer { app.terminate() }
        let poster = app.buttons["planPoster-plan_accuracy"].firstMatch
        reveal(poster, in: app, above: element(app, "trainingHome.freeTraining"))
        poster.tap()
        let cta = app.buttons["planDetail.primaryCTA"].firstMatch
        XCTAssertTrue(cta.waitForExistence(timeout: 15))
        capture("accuracy-title", app, checkContent: true)
        let stage = app.buttons["planStage-plan_accuracy.stage02"].firstMatch
        let row = app.buttons["planDrillRow-drill_c013"].firstMatch
        reveal(stage, in: app, above: cta)
        if !row.exists { stage.tap() }
        reveal(row, in: app, above: cta)
        capture("accuracy-same-title", app, checkContent: true)
        XCTAssertTrue(row.label.contains("底袋小角度"), row.label)
        XCTAssertFalse(row.label.contains("簡中原文"), row.label)
        XCTAssertTrue(row.isHittable)
        app.navigationBars.firstMatch.buttons.firstMatch.tap()
        XCTAssertTrue(poster.waitForExistence(timeout: 8))
    }

    func testPlanCoverNavigationReturnsToLightHome() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-forcePremium", "-v50.inMemoryStore", "-v54.forceLight",
            "-v54.todayState=planStatuses", "-app.language.v1", "en"
        ])
        let bottom = element(app, "trainingHome.freeTraining")
        for planID in ["plan_beginner", "plan_accuracy"] {
            let poster = app.buttons["planPoster-" + planID].firstMatch
            reveal(poster, in: app, above: bottom)
            poster.tap()
            let cta = app.buttons["planDetail.primaryCTA"].firstMatch
            XCTAssertTrue(cta.waitForExistence(timeout: 15))
            let back = app.navigationBars.buttons.firstMatch
            XCTAssertTrue(back.isHittable)
            let stage = app.buttons["planStage-" + planID + ".stage01"].firstMatch
            XCTAssertTrue(stage.waitForExistence(timeout: 6))
            let initialY = stage.frame.minY
            let name = "lesson-cover-" + planID
            capture(name + "-top", app, checkContent: true)
            app.swipeUp()
            XCTAssertLessThan(stage.frame.minY, initialY)
            XCTAssertTrue(back.isHittable)
            capture(name + "-scrolled", app, checkContent: true)
            for _ in 0..<5 {
                if abs(stage.frame.minY - initialY) < 1 { break }
                app.swipeDown()
            }
            XCTAssertEqual(stage.frame.minY, initialY, accuracy: 1)
            capture(name + "-restored", app, checkContent: true)
            back.tap()
            XCTAssertTrue(cta.waitForNonExistence(timeout: 8))
            XCTAssertTrue(poster.waitForExistence(timeout: 8))
            capture(name + "-home", app, checkContent: true)
        }
    }

    func testPlanLessonReadingsDark() { checkPlanLessonReadings(light: false) }
    func testPlanLessonReadingsLight() { checkPlanLessonReadings(light: true) }

    func testPlanLessonAtLargestSizeEnglish() {
        checkAdaptivePlan("en", "Introductory", "Fundamentals", "Not started", "About 95 min", "90 min")
    }

    func testPlanLessonAtLargestSizeTraditional() {
        checkAdaptivePlan("zh-Hant", "入門", "基本功", "尚未開始", "約 95 分鐘", "90 分鐘")
    }

    func testPlanLessonAtLargestSizeSimplified() {
        checkAdaptivePlan("zh-Hans", "入门", "基本功", "未开始", "约 95 分钟", "90 分钟")
    }

    private func checkAdaptivePlan(_ code: String, _ level: String, _ plan: String,
                                   _ status: String, _ total: String, _ phase: String) {
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        defer { if pad { XCUIDevice.shared.orientation = .portrait } }
        let (app, _, filter, cta) = openBeginnerPlan(code, level, plan, appearance: [
            "-v54.forceDark", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        let bar = app.navigationBars.firstMatch
        let back = bar.buttons.firstMatch
        let title = app.staticTexts[plan].firstMatch
        let card = element(app, "planDetail.lesson.plan_beginner.stage01.lesson01")
        for wide in (pad ? [false, true] : [false]) {
            if wide { orientPad(app, landscape: true) }
            let scene = "lesson-planAX-" + code + (wide ? "-wide" : "-tall")
            capture(scene + "-cover", app, checkContent: true)
            XCTAssertTrue(back.isHittable && cta.isHittable)
            XCTAssertGreaterThan(cta.frame.height, 52, "The primary action must grow with the lesson text")
            XCTAssertTrue(title.exists)
            XCTAssertGreaterThanOrEqual(title.frame.minY, bar.frame.maxY)
            XCTAssertLessThanOrEqual(title.frame.maxY, cta.frame.minY)
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            XCTAssertTrue(card.label.contains(status) && card.label.contains(total), card.label)
            let state = card.staticTexts[status].firstMatch
            let duration = card.staticTexts[total].firstMatch
            let minutes = card.staticTexts[phase].firstMatch
            // AX sizes stack the readings. A longer lesson may require more than one viewport.
            reveal(duration, in: app, above: cta)
            capture(scene + "-duration", app, checkContent: true)
            XCTAssertGreaterThanOrEqual(state.frame.minY, bar.frame.maxY)
            XCTAssertLessThanOrEqual(state.frame.maxY, duration.frame.minY)
            XCTAssertLessThanOrEqual(duration.frame.maxY, cta.frame.minY)
            reveal(minutes, in: app, above: cta)
            capture(scene + "-phase", app, checkContent: true)
            XCTAssertGreaterThanOrEqual(minutes.frame.minY, bar.frame.maxY)
            XCTAssertLessThanOrEqual(minutes.frame.maxY, cta.frame.minY)
            if pad && !wide { app.swipeDown() }
        }
        if pad { orientPad(app, landscape: false) }
        let finalLesson = element(app, "planDetail.lesson.plan_beginner.stage03.lesson03")
        let finalDose = finalLesson.staticTexts["planDrillDoseDetail-drill_c023"].firstMatch
        for _ in 0..<24 {
            if finalDose.exists && finalDose.frame.maxY <= cta.frame.minY { break }
            app.swipeUp(velocity: .fast)
        }
        capture("lesson-planAX-" + code + "-last", app, checkContent: true)
        XCTAssertTrue(finalDose.exists)
        XCTAssertTrue(finalDose.label.contains("8 × 12"), finalDose.label)
        XCTAssertGreaterThanOrEqual(finalDose.frame.minY, bar.frame.maxY)
        XCTAssertLessThanOrEqual(finalDose.frame.maxY, cta.frame.minY)
        let primaryHeight = cta.frame.height
        cta.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        let addToToday = app.buttons["planDetail.addToToday"].firstMatch
        XCTAssertTrue(addToToday.waitForExistence(timeout: 8))
        XCTAssertEqual(addToToday.label, code == "en" ? "Add to today’s schedule" : "加入今日安排")
        XCTAssertGreaterThan(addToToday.frame.height, 52)
        XCTAssertTrue(addToToday.isHittable)
        capture("lesson-planAX-" + code + "-arrange", app, checkContent: true)
        // The full accessible name also survived the old two-line "today’s sch…" truncation.
        // Compare to the same screen's one-line action, then check the actual words in the PNG.
        if code == "en", addToToday.frame.width >= 343 {
            XCTAssertEqual(addToToday.frame.height, primaryHeight, accuracy: 1,
                           "Use the existing short action when the full title will not fit")
        }
        app.buttons["planDetail.cancelArrangement"].firstMatch.tap()
        XCTAssertTrue(cta.waitForExistence(timeout: 8) && cta.isHittable)
        back.tap()
        XCTAssertTrue(filter.waitForExistence(timeout: 8) && filter.isSelected)
        XCTAssertFalse(cta.exists)
    }

    private func checkPlanLessonReadings(light: Bool) {
        let appearance = light ? "Light" : "Dark"
        for (code, level, plan, status, total, phase) in [
            ("zh-Hans", "入门", "基本功", "未开始", "约 95 分钟", "· 90 分钟"),
            ("zh-Hant", "入門", "基本功", "尚未開始", "約 95 分鐘", "· 90 分鐘"),
            ("en", "Introductory", "Fundamentals", "Not started", "About 95 min", "· 90 min")
        ] {
            let (app, _, _, cta) = openBeginnerPlan(code, level, plan, appearance: ["-v54.force" + appearance])
            let card = element(app, "planDetail.lesson.plan_beginner.stage01.lesson01")
            XCTAssertTrue(card.waitForExistence(timeout: 5))
            XCTAssertTrue(card.label.contains(status) && card.label.contains(total), card.label)
            let pad = UIDevice.current.userInterfaceIdiom == .pad
            defer { if pad { XCUIDevice.shared.orientation = .portrait } }
            for wide in (pad ? [false, true] : [false]) {
                if wide { orientPad(app, landscape: true) }
                capture("lesson-planRead" + appearance + "-" + code + (wide ? "-wide" : ""), app, checkContent: true)
                for text in [status, total, phase] {
                    let item = card.staticTexts[text].firstMatch
                    XCTAssertTrue(item.exists, text)
                    XCTAssertFalse(item.frame.isEmpty, text)
                    XCTAssertGreaterThanOrEqual(item.frame.minY, app.navigationBars.firstMatch.frame.maxY, text)
                    XCTAssertLessThanOrEqual(item.frame.maxY, cta.frame.minY, text)
                }
            }
            if pad { orientPad(app, landscape: false) }
            app.terminate()
        }
    }

    private func openBeginnerPlan(
        _ code: String, _ level: String, _ plan: String, appearance: [String] = []
    ) -> (app: XCUIApplication, suggestion: XCUIElement, filter: XCUIElement, cta: XCUIElement) {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=suggestion", "-languagePilot.lesson",
            "-app.language.v1", code
        ] + appearance)
        let top = app.buttons["trainingHome.suggestion"].firstMatch
        XCTAssertTrue(top.waitForExistence(timeout: 15))
        if UIDevice.current.userInterfaceIdiom == .pad {
            app.maximizeTrainingTestWindow()
            orientPad(app, landscape: false)
        }
        let bottom = element(app, "trainingHome.freeTraining")
        let filter = app.buttons["filterChip_入门"].firstMatch
        reveal(filter, in: app, above: bottom)
        XCTAssertEqual(filter.label, level)
        filter.tap()
        XCTAssertTrue(filter.isSelected)
        let poster = app.buttons["planPoster-plan_beginner"].firstMatch
        reveal(poster, in: app, above: bottom)
        if appearance.isEmpty { capture("lesson-browse-" + code, app) }
        XCTAssertTrue(poster.label.contains(plan), poster.label)
        poster.tap()
        let cta = app.buttons["planDetail.primaryCTA"].firstMatch
        XCTAssertTrue(cta.waitForExistence(timeout: 15))
        return (app, top, filter, cta)
    }

    private func checkPlanHome(_ code: String, _ level: String, _ plan: String, _ arrange: String,
                               _ drill: String, _ current: String, _ add: String) {
        let (app, top, filter, cta) = openBeginnerPlan(code, level, plan)
        capture("lesson-plan-" + code, app)
        XCTAssertEqual(cta.label, arrange)
        let back = app.navigationBars.buttons.firstMatch
        let backTitle = code == "en" ? "Back" : "返回"
        XCTAssertEqual(back.label, backTitle)
        XCTAssertTrue(cta.isHittable && cta.frame.height >= 44)
        for ordinal in ["01", "02"] {
            let stage = app.buttons["planStage-plan_beginner.stage" + ordinal].firstMatch
            reveal(stage, in: app, above: cta)
            stage.tap()
            XCTAssertEqual(stage.value as? String, code == "en" ? "Collapsed" : code == "zh-Hant" ? "已收合" : "已收起")
        }
        let lessonID = "plan_beginner.stage03.lesson01"
        let lesson = element(app, "planDetail.lesson." + lessonID)
        reveal(element(app, "planLessonTitle-" + lessonID), in: app, above: cta)
        capture("lesson-stage-" + code, app)
        XCTAssertTrue(lesson.label.contains(drill) && lesson.label.contains(current), lesson.label)
        for (id, dose) in [("drill_c001", "5 × 10"), ("drill_c010", "7 × 15")] {
            let row = app.buttons["planDrillRow-" + id].firstMatch
            reveal(row, in: app, above: cta)
            XCTAssertTrue(row.label.contains(dose), row.label)
            if id == "drill_c010" { XCTAssertTrue(row.label.contains(drill), row.label) }
        }
        capture("lesson-dose-" + code, app)
        cta.tap()
        let action = app.buttons["planDetail.addToToday"].firstMatch
        XCTAssertTrue(action.waitForExistence(timeout: 8))
        XCTAssertEqual(action.label, add)
        XCTAssertTrue(action.isEnabled && action.isHittable)
        let summary = element(app, "planDetail.arrangementSummary")
        XCTAssertTrue(summary.label.contains("1"), summary.label)
        let choice = app.buttons["planDetail.select." + lessonID].firstMatch
        for _ in 0..<5 {
            if choice.exists && choice.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(choice.isHittable)
        XCTAssertTrue(choice.label.contains(drill) && choice.label.contains(current), choice.label)
        capture("lesson-arrange-" + code, app)
        choice.tap()
        XCTAssertFalse(action.isEnabled)
        choice.tap()
        XCTAssertTrue(action.isEnabled)
        action.tap()
        XCTAssertTrue(action.waitForNonExistence(timeout: 8))
        XCTAssertEqual(back.label, backTitle)
        back.tap()
        let id = "trainingHome.scheduleItem." + lessonID
        XCTAssertTrue(element(app, id).waitForExistence(timeout: 10))
        XCTAssertEqual(app.buttons.matching(identifier: id).count, 1)
        XCTAssertTrue(filter.isSelected)
        XCTAssertFalse(top.exists)
        capture("lesson-arranged-" + code, app)
    }

    private func assertRecordedDrill(_ app: XCUIApplication, language: String, warmup: Bool) {
        let title: String
        if warmup {
            title = language == "en" ? "Half-Table Straight Shots" : language == "zh-Hant" ? "半檯直線球" : "半台直线球"
        } else {
            title = language == "en" ? "Stop Shots" : language == "zh-Hant" ? "定桿停點" : "定杆停点"
        }
        XCTAssertTrue(app.staticTexts[title].firstMatch.waitForExistence(timeout: 5), title)
        if language != "zh-Hans" {
            XCTAssertFalse(app.staticTexts[warmup ? "半台直线球" : "定杆停点"].firstMatch.exists)
        }
    }

    func testChinesePersonalTemplateKeepsItsNameBesideTranslatedDrills() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=unifiedHistory", "-app.language.v1", "en"
        ])
        let saved = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@",
            "trainingHome.savedTraining.", "赛前热身 · Template")).firstMatch
        XCTAssertTrue(saved.waitForExistence(timeout: 15))
        let bottom = element(app, "trainingHome.startTraining")
        reveal(saved, in: app, above: bottom)
        saved.tap()
        let detail = app.buttons[saved.identifier + ".detail"].firstMatch
        reveal(detail, in: app, above: bottom)
        XCTAssertEqual(detail.label, "View training record")
        assertRecordedDrill(app, language: "en", warmup: true)
        capture("personal-template-original-en", app)
        detail.tap()
        let source = app.buttons["trainingDetail.sourceBreadcrumb"].firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 8))
        XCTAssertTrue(source.label.contains("赛前热身"), source.label)
        XCTAssertTrue(source.label.contains("1 drill"), source.label)
        assertRecordedDrill(app, language: "en", warmup: true)
        capture("personal-source-original-en", app)
    }

    func testStoredRecordLabelsAndDisclosure() {
        for (code, suffix, status, expanded, title) in [
            ("zh-Hans", "模版", "已完成", "已展开", "查看训练记录"),
            ("zh-Hant", "範本", "已完成", "已展開", "查看訓練紀錄"),
            ("en", "Template", "Completed", "Expanded", "View training record")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=unifiedHistory", "-languagePilot.personalTemplate", "-app.language.v1", code
            ])
            let saved = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@",
                "trainingHome.savedTraining.", "Cue Lab ② · " + suffix)).firstMatch
            XCTAssertTrue(saved.waitForExistence(timeout: 15))
            let bottom = element(app, "trainingHome.startTraining")
            reveal(saved, in: app, above: bottom)
            XCTAssertTrue(saved.label.hasSuffix(status), saved.label)
            let detail = app.buttons[saved.identifier + ".detail"].firstMatch
            XCTAssertFalse(detail.exists)
            capture("lesson-saved-" + code, app)
            saved.tap()
            reveal(detail, in: app, above: bottom)
            XCTAssertEqual(saved.value as? String, expanded)
            XCTAssertEqual(detail.label, title)
            XCTAssertFalse(element(app, "activeTraining.timer").exists)
            capture("lesson-record-" + code, app)
            let lesson = code == "en" ? "Fundamentals · Lesson 1" : (code == "zh-Hant" ? "基本功 · 第 1 課" : "基本功 · 第 1 课")
            XCTAssertTrue(app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@",
                "trainingHome.savedTraining.", lesson)).firstMatch.exists, lesson)
            assertRecordedDrill(app, language: code, warmup: true)
            detail.tap()
            XCTAssertTrue(element(app, "trainingDetail.close").waitForExistence(timeout: 8))
            capture("lesson-savedDetail-" + code, app)
            let category = code == "en" ? "Fundamentals" : code == "zh-Hant" ? "基本功訓練" : "基本功训练"
            XCTAssertEqual(element(app, "trainingDetail.title").label, category)
            let source = app.buttons["trainingDetail.sourceBreadcrumb"].firstMatch
            XCTAssertTrue(source.isEnabled && source.isHittable)
            XCTAssertTrue(source.label.contains("Cue Lab ②"), source.label)
            app.terminate()
        }
    }

    func testScheduleRemovalFailureRetainsLessonUntilRetry() {
        for (code, delete, failure, free) in [
            ("zh-Hans", "删除", "删除失败，请稍后重试", "自由训练"),
            ("zh-Hant", "刪除", "無法刪除，請稍後再試", "自由訓練"),
            ("en", "Delete", "Couldn’t delete the session. Try again later.", "Free practice")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: fixture + [
                "-app.language.v1", code, "-languagePilot.failScheduleRemovalOnce"
            ])
            let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
            let row = app.buttons[id].firstMatch
            let menu = app.buttons[id + ".manage"].firstMatch
            let start = app.buttons["trainingHome.startTraining"].firstMatch
            let empty = app.buttons["trainingHome.freeTraining"].firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 15))
            let original = row.label
            XCTAssertFalse(original.isEmpty)
            XCTAssertTrue(start.isEnabled)
            let notice = app.staticTexts[failure].firstMatch
            tap(menu, in: app)
            tap(app.buttons[delete].firstMatch, in: app)
            XCTAssertTrue(notice.waitForExistence(timeout: 3))
            capture("lesson-scheduleFailure-" + code, app)
            XCTAssertTrue(notice.waitForNonExistence(timeout: 5))
            XCTAssertEqual(row.label, original)
            XCTAssertTrue(start.isEnabled)
            XCTAssertFalse(empty.exists)
            tap(menu, in: app)
            tap(app.buttons[delete].firstMatch, in: app)
            XCTAssertTrue(empty.waitForExistence(timeout: 8))
            XCTAssertEqual(empty.label, free)
            XCTAssertTrue(empty.isEnabled)
            XCTAssertFalse(row.exists || menu.exists || start.exists || notice.exists)
            capture("lesson-scheduleRemoved-" + code, app)
            app.terminate()
        }
    }

    func testLastPlanAboveFreeTrainingEnglish() {
        checkLastPlanAboveFreeTraining("en", title: "All-Around Practice", add: "Add a drill", dark: true)
    }

    func testLastPlanAboveFreeTrainingTraditional() {
        checkLastPlanAboveFreeTraining("zh-Hant", title: "綜合訓練精選", add: "新增訓練動作", dark: false)
    }

    func testLongEnglishPlanNamesFromHelp() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-forcePremium", "-v50.inMemoryStore", "-v54.todayState=empty",
            "-app.language.v1", "en", "-v54.forceLight"
        ])
        defer { app.terminate() }
        let more = app.buttons["trainingHome.moreMenu"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 15))
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        tap(app.buttons["Help"].firstMatch, in: app)
        XCTAssertTrue(app.navigationBars["Help"].waitForExistence(timeout: 8))
        app.openScheduleQuestion("How do I plan today’s training?")
        tap(app.buttons["Browse training plans"].firstMatch, in: app)
        XCTAssertTrue(app.navigationBars["Training plans"].waitForExistence(timeout: 8))
        checkEnglishPlanTitles(app, prefix: "planListPoster")
    }

    private func checkEnglishPlanTitles(_ app: XCUIApplication, prefix: String) {
        // A truncated label can still expose its full name to VoiceOver.
        // Reserve at least the text's measured height below the 4:3 cover.
        let font = UIFont.systemFont(ofSize: 17, weight: .semibold)
        let window = app.windows.firstMatch
        for (id, title) in [
            ("accuracy3", "Accuracy III · Shots with Sidespin"),
            ("positioning", "Position Play I · Short and One-Rail Routes"),
            ("positioning2", "Position Play II · Multi-Rail Routes and Snake Drills")
        ] {
            let card = app.buttons["\(prefix)-plan_\(id)"].firstMatch
            let free = app.buttons["trainingHome.freeTraining"].firstMatch
            let bottom = prefix == "planPoster" ? free.frame.minY : window.frame.maxY - 88
            for _ in 0..<14 {
                if card.exists && card.frame.maxY <= bottom && card.isHittable { break }
                let start = window.coordinate(withNormalizedOffset: CGVector(dx: 0.42, dy: 0.7))
                start.press(forDuration: 0.1, thenDragTo: start.withOffset(CGVector(dx: 0, dy: -180)),
                            withVelocity: .slow, thenHoldForDuration: 0.25)
            }
            XCTAssertTrue(card.exists && card.isHittable, id)
            let frame = card.frame
            capture("home-title-\(prefix)-\(id)", app, checkContent: true)
            XCTAssertTrue(card.label.contains(title), card.label)
            XCTAssertLessThanOrEqual(frame.maxY, bottom)
            XCTAssertGreaterThanOrEqual(frame.minY, window.frame.minY + 80)
            // 12 pt on each side. Allow 1 pt for the rounded accessibility frame.
            let required = (title as NSString).boundingRect(
                with: CGSize(width: frame.width - 24 + 1, height: .greatestFiniteMagnitude),
                options: .usesLineFragmentOrigin, attributes: [.font: font], context: nil)
            let caption = UIFont.systemFont(ofSize: 12).lineHeight
            let space = frame.height - frame.width * 0.75 - 16 - 4 - caption
            XCTAssertGreaterThanOrEqual(space + 1, required.height, title)
        }
    }

    private func checkLastPlanAboveFreeTraining(_ code: String, title: String, add: String, dark: Bool) {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-forcePremium", "-v50.inMemoryStore", "-v54.todayState=empty",
            "-app.language.v1", code, dark ? "-v54.forceDark" : "-v54.forceLight"
        ])
        defer { app.terminate() }
        let free = app.buttons["trainingHome.freeTraining"].firstMatch
        let plans = app.scrollViews.containing(.button, identifier: "planPoster-plan_beginner").firstMatch
        XCTAssertTrue(free.waitForExistence(timeout: 15))
        XCTAssertTrue(plans.waitForExistence(timeout: 8))
        capture("home-free-first-" + code, app, checkContent: true)
        XCTAssertGreaterThanOrEqual(plans.frame.maxY, free.frame.maxY)
        if code == "en" { checkEnglishPlanTitles(app, prefix: "planPoster") }

        let last = app.buttons["planPoster-plan_fullskill"].firstMatch
        reveal(last, in: app, above: free)
        capture("home-free-last-" + code, app, checkContent: true)
        XCTAssertTrue(last.label.contains(title), last.label)
        XCTAssertTrue(plans.frame.contains(last.frame))
        XCTAssertLessThanOrEqual(last.frame.maxY, free.frame.minY)
        XCTAssertTrue(last.isHittable && free.isHittable)
        free.tap()
        let picker = app.buttons["drillPicker.done"].firstMatch
        if !picker.waitForExistence(timeout: 5) && !app.searchFields.firstMatch.exists {
            tap(app.buttons[add].firstMatch, in: app)
        }
        XCTAssertTrue(picker.waitForExistence(timeout: 8))
        capture("home-free-picker-" + code, app)
    }

    func testHomeWithoutPlanInAllLanguages() { checkHomeWeek(state: "empty", streak: 0) }
    func testHomeCompletedScheduleInAllLanguages() { checkHomeWeek(state: "completed", streak: 1) }
    func testHomeMultipleSessionsCountDistinctDaysInAllLanguages() {
        checkHomeWeek(state: "multipleFree", streak: 2)
    }

    private func checkHomeWeek(state: String, streak: Int) {
        for code in ["zh-Hans", "zh-Hant", "en"] {
            let english = code == "en"
            let hant = code == "zh-Hant"
            let calendar = Calendar.current
            let date = Date()
            let today = (calendar.component(.weekday, from: date) + 5) % 7
            // Monday's streak can include Sunday, but the current goal cannot.
            let days = min(today + 1, streak)
            let args = fixture.filter { !$0.hasPrefix("-v54.todayState=") }
            let app = XCUIApplication.launchClean(extraArgs: args + ["-v54.todayState=" + state, "-app.language.v1", code])
            let primary = app.buttons["trainingHome.freeTraining"].firstMatch
            XCTAssertTrue(primary.waitForExistence(timeout: 15))
            let progress = element(app, "trainingHome.weeklyProgress")
            let expected = english
                ? "This week, \(days) / 3 days, Streak, \(streak) " + (streak == 1 ? "day" : "days")
                : (hant ? "本週訓練 \(days) / 3 天，連續訓練 \(streak) 天" : "本周训练 \(days) / 3 天，连续训练 \(streak) 天")
            let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", expected), object: progress)
            XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 12), .completed, progress.label)
            capture("lesson-week-" + state + "-" + code, app)
            XCTAssertTrue(primary.isHittable)
            XCTAssertFalse(app.buttons["trainingHome.startTraining"].exists)
            let header = element(app, "trainingHome.slogan")
            if state == "empty" {
                XCTAssertEqual(header.label, english ? "No training scheduled yet" : (hant ? "今日訓練待安排" : "今日训练待安排"))
                XCTAssertTrue(app.buttons["trainingHome.freeRecord"].firstMatch.isHittable)
                XCTAssertFalse(element(app, "trainingHome.suggestion").exists)
            } else if state == "completed" {
                XCTAssertEqual(header.label, english ? "Today’s training is complete" : (hant ? "今日訓練已完成" : "今日训练已完成"))
                XCTAssertEqual(element(app, "trainingHome.todaySummary").label, english ? "All done" : "全部完成")
            }
            let labels = english ? ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
                : ["一", "二", "三", "四", "五", "六", "日"].map { (hant ? "週" : "周") + $0 }
            let done = english ? "Trained" : (hant ? "已訓練" : "已训练")
            let pending = english ? "No training" : (hant ? "未訓練" : "未训练")
            var previous: CGFloat = 0
            for (index, day) in labels.enumerated() {
                let trained = index <= today && index > today - days
                var parts = [day, trained ? done : pending]
                if index == today { parts.append(english ? "Today" : "今天") }
                let label = parts.joined(separator: english ? ", " : "，")
                let cells = app.otherElements.matching(NSPredicate(format: "label == %@", label))
                XCTAssertEqual(cells.count, 1, label)
                let rect = cells.firstMatch.frame
                XCTAssertGreaterThan(rect.minX, previous, label)
                XCTAssertTrue(app.frame.contains(rect), label)
                previous = rect.maxX
            }
            XCTAssertTrue(calendar.isDateInToday(date), "Midnight crossed while checking the current week")
            app.terminate()
        }
    }

    func testMountedHomeAcrossMidnight() {
        checkCarryYesterday(overnight: true)
    }

    func testCarryYesterdayPreservesSourceLesson() {
        checkCarryYesterday(overnight: false)
    }

    private func checkCarryYesterday(overnight: Bool) {
        for (code, day) in [("zh-Hans", "昨日"), ("zh-Hant", "昨天"), ("en", "yesterday")] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=yesterday", "-languagePilot.lesson",
                "-app.language.v1", code
            ] + (overnight ? ["-languagePilot.overnight"] : []))
            let carry = app.buttons["trainingHome.carryYesterday"].firstMatch
            let lessonID = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
            if overnight {
                XCTAssertTrue(element(app, lessonID).waitForExistence(timeout: 15))
                XCTAssertFalse(carry.exists)
                capture("lesson-priorDay-" + code, app)
                XCUIDevice.shared.press(.home)
                XCTAssertTrue(app.wait(for: .runningBackground, timeout: 5) || app.state == .runningBackgroundSuspended)
                app.activate()
            }
            XCTAssertTrue(carry.waitForExistence(timeout: 15))
            XCTAssertTrue(carry.label.contains(day), carry.label)
            XCTAssertFalse(element(app, lessonID).exists)
            capture((overnight ? "lesson-overnight-" : "lesson-yesterday-") + code, app)
            tap(carry, in: app)
            XCTAssertTrue(element(app, lessonID).waitForExistence(timeout: 10))
            XCTAssertEqual(app.buttons.matching(identifier: lessonID).count, 1)
            XCTAssertTrue(carry.waitForNonExistence(timeout: 6))
            XCTAssertTrue(element(app, "trainingHome.startTraining").isHittable)
            capture((overnight ? "lesson-overnightCarried-" : "lesson-carried-") + code, app)
            app.terminate()
        }
    }

    func testSuggestedMultiLayoutShowsOriginalTotalsInAllLanguages() {
        for (code, dose) in [("zh-Hans", "2 球形 · 共 105 球"),
                             ("zh-Hant", "2 種球形 · 105 球"),
                             ("en", "2 layouts · 105 shots")] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=suggestion",
                "-languagePilot.multiLayout", "-app.language.v1", code
            ])
            defer { app.terminate() }
            let suggestion = app.buttons["trainingHome.suggestion"].firstMatch
            XCTAssertTrue(suggestion.waitForExistence(timeout: 15))
            let footer = element(app, "trainingHome.freeTraining")
            reveal(suggestion, in: app, above: footer)
            suggestion.tap()
            let focus = element(app, "trainingHome.drillDetail.drill_c022")
            XCTAssertTrue(focus.waitForExistence(timeout: 8))
            reveal(focus, in: app, above: footer)
            capture("lesson-multi-layout-" + code, app)
            XCTAssertTrue(focus.label.contains(dose), focus.label)
            XCTAssertGreaterThanOrEqual(focus.frame.height, 44)
            XCTAssertTrue(focus.isHittable)
            XCTAssertFalse(element(app, "trainingHome.scheduleItem.plan_beginner.stage02.lesson01").exists)
        }
    }

    func testSuggestedLessonSchedulesOnce() {
        for (code, pending, planned, add, name) in [
            ("zh-Hans", "今日训练待安排", "今日训练已安排", "加入今日安排", "定杆停点"),
            ("zh-Hant", "今日訓練待安排", "已安排今日訓練", "加入今日安排", "定桿停點"),
            ("en", "No training scheduled yet", "Training scheduled for today", "Add to today’s schedule", "Stop Shots")
        ] {
            let args = fixture.filter { !$0.hasPrefix("-v54.todayState=") }
            let app = XCUIApplication.launchClean(extraArgs: args + ["-v54.todayState=suggestion", "-app.language.v1", code])
            let suggestion = app.buttons["trainingHome.suggestion"].firstMatch
            let state = element(app, "trainingHome.slogan")
            let free = element(app, "trainingHome.freeTraining")
            let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
            XCTAssertTrue(suggestion.waitForExistence(timeout: 15))
            XCTAssertEqual(state.label, pending)
            XCTAssertFalse(element(app, id).exists)
            capture("lesson-suggest-" + code, app)
            reveal(suggestion, in: app, above: free)
            suggestion.tap()
            let action = element(app, "trainingHome.suggestion.start")
            XCTAssertTrue(action.waitForExistence(timeout: 6))
            reveal(action, in: app, above: free)
            capture("lesson-adding-" + code, app)
            XCTAssertEqual(action.label, add)
            let focus = element(app, "trainingHome.drillDetail.drill_c010")
            XCTAssertTrue(focus.label.contains(name), focus.label)
            action.tap()
            let scheduled = element(app, id)
            XCTAssertTrue(scheduled.waitForExistence(timeout: 8))
            XCTAssertEqual(state.label, planned)
            XCTAssertFalse(suggestion.exists)
            XCTAssertEqual(app.buttons.matching(identifier: id).count, 1)
            XCTAssertTrue(element(app, "trainingHome.startTraining").isHittable)
            capture("lesson-planned-" + code, app)
            app.terminate()
        }
    }

    func testWeeklyStreakClearOfPhoto() {
        for (code, streak) in [("zh-Hans", "连续训练"), ("zh-Hant", "連續訓練"), ("en", "Streak")] {
            let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", code])
            let progress = element(app, "trainingHome.weeklyProgress")
            let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", streak), object: progress)
            XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 12), .completed)
            capture("weekly-streak-" + code, app)
            XCTAssertTrue(progress.label.contains("0 / 3"), progress.label)
            XCTAssertGreaterThan(progress.frame.height, 32)
            XCTAssertTrue(element(app, "trainingHome.dailyClearance").isHittable)
            app.terminate()
        }
    }

    func testWeeklyChallengeStatesAndRotation() {
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        for (code, title, running, completed, game) in [
            ("zh-Hans", "每日清台", "进行中", "已完成", "中八"),
            ("zh-Hant", "每日清檯", "進行中", "已完成", "中式八號球"),
            ("en", "Daily Runout", "In progress", "Completed", "Chinese 8-Ball")
        ] {
            for (seed, status) in [("progress", running), ("completed", completed)] {
                var args = fixture + ["-app.language.v1", code, "-dailyClearance.seedHomeState=" + seed]
                if seed == "completed" { args.append("-v49.forceLight") }
                let app = XCUIApplication.launchClean(extraArgs: args)
                let entry = app.buttons["trainingHome.dailyClearance"].firstMatch
                let heading = element(app, "trainingHome.weeklyTitle")
                XCTAssertTrue(entry.waitForExistence(timeout: 12))
                let current = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", status), object: entry)
                XCTAssertEqual(XCTWaiter.wait(for: [current], timeout: 6), .completed, entry.label)
                let label = entry.label
                XCTAssertTrue(label.hasPrefix(title) && label.contains(game), label)
                for wide in pad ? [false, true] : [false] {
                    if pad { orientPad(app, landscape: wide) }
                    XCTAssertTrue(entry.isHittable)
                    XCTAssertEqual(entry.label, label)
                    XCTAssertGreaterThanOrEqual(entry.frame.height, 44)
                    XCTAssertFalse(entry.frame.intersects(heading.frame))
                    XCTAssertTrue(app.windows.firstMatch.frame.contains(entry.frame))
                    capture("lesson-" + seed + (wide ? "Wide-" : "-") + code, app)
                }
                if pad { orientPad(app, landscape: false) }
                app.terminate()
            }
        }
    }

    func testGuideFormationFallbackAndReturn() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-deeplink.drillDetail=drill_c076",
            "-languagePilot.missingSidespin", "-app.language.v1", "en"
        ])
        XCTAssertTrue(app.staticTexts["小角度带塞"].waitForExistence(timeout: 15))
        tap(app.buttons["drillDetail.guide"].firstMatch, in: app)
        let picker = app.segmentedControls["tutorialFormationPicker"].firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 12))
        XCTAssertEqual(picker.buttons.count, 2)
        let fallback = element(app, "tutorialTranslationFallback")
        XCTAssertTrue(fallback.waitForExistence(timeout: 5))
        XCTAssertEqual(fallback.label, "This guide is currently available in Simplified Chinese.")
        let current = app.staticTexts["tutorialSelectedFormation"].firstMatch
        if app.windows.firstMatch.frame.width <= 375 {
            XCTAssertTrue(current.waitForExistence(timeout: 4))
        }
        capture("lesson-fallback-en", app)
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad { orientPad(app, landscape: true) }
        defer { if pad && XCUIDevice.shared.orientation.isLandscape { orientPad(app, landscape: false) } }
        for (index, scene) in [(0, "middle"), (1, "corner"), (0, "return")] {
            let choice = picker.buttons.element(boundBy: index)
            if !choice.isSelected { choice.tap() }
            // SwiftUI passes the section's identifier to its poster button on iOS 17.
            let titles = ["第一杆：8号球 · 左侧中袋", "第一杆：8号球 · 左下角袋"]
            let title = titles[index]
            if current.exists {
                XCTAssertEqual(current.label, index == 0 ? "球形1：左侧中袋·左右塞对打" : "球形2：左下角袋·左右塞对打")
            }
            let poster = app.buttons["tutorialSection_" + title].firstMatch
            let heading = app.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch
            XCTAssertTrue(poster.waitForExistence(timeout: 8))
            XCTAssertEqual(poster.label, title)
            XCTAssertFalse(app.buttons["tutorialSection_" + titles[1 - index]].firstMatch.exists)
            let top = (current.exists ? current.frame : picker.frame).maxY + 32
            let bottom = app.windows.firstMatch.frame.maxY - 80
            for _ in 0..<12 {
                let distance = heading.frame.minY - top
                if distance >= -10, heading.isHittable, poster.isHittable, poster.frame.minY < bottom { break }
                let travel = min(0.8 * (bottom - top), abs(distance))
                let origin = app.coordinate(withNormalizedOffset: .zero).withOffset(
                    CGVector(dx: 22, dy: distance > 0 ? bottom : top))
                origin.press(forDuration: 0.05, thenDragTo: origin.withOffset(
                    CGVector(dx: 0, dy: distance > 0 ? -travel : travel)),
                    withVelocity: .slow, thenHoldForDuration: 0.22)
            }
            XCTAssertTrue(heading.isHittable)
            XCTAssertTrue(poster.isHittable)
            capture("lesson-" + scene + (pad ? "Wide-en" : "-en"), app)
        }
        if pad {
            orientPad(app, landscape: false)
            XCTAssertTrue(picker.buttons.element(boundBy: 0).isSelected)
            XCTAssertTrue(app.buttons["tutorialSection_第一杆：8号球 · 左侧中袋"].firstMatch.exists)
            capture("lesson-rotatedBack-en", app)
        }
    }


    func testSharedTableLanguageSimplified() { verifySharedTableLanguage("zh-Hans") }
    func testSharedTableLanguageTraditional() { verifySharedTableLanguage("zh-Hant") }
    func testSharedTableLanguageEnglish() { verifySharedTableLanguage("en") }

    private func verifySharedTableLanguage(_ code: String) {
        func word(_ zh: String, _ tw: String, _ en: String) -> String {
            code == "en" ? en : (code == "zh-Hant" ? tw : zh)
        }
        let args = ["-forcePremium", "-v50.inMemoryStore", "-v53.authenticatedProfileFixture",
                    "-dailyClearance.resetState", "-app.language.v1", code]
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        for (route, name, expected) in [
            ("-dailyInteraction.sharedPage=shot", "shotSimulation", word("分离角与走位状态", "分離角與走位狀態", "Separation angles and position play status")),
            ("-deeplink.dailyClearance", "dailyClearance", word("每日清台状态", "每日清檯狀態", "Daily Runout status")),
            ("-deeplink.freePlay", "freeplay", word("自由击球状态", "自由擊球狀態", "Free play status"))
        ] {
            let extra = name == "dailyClearance" ? ["-dailyClearance.fixture=selection"] : []
            let app = XCUIApplication.launchClean(extraArgs: args + [route] + extra)
            defer { app.terminate() }
            let state = element(app, name + ".landscape")
            XCTAssertTrue(state.waitForExistence(timeout: 25))
            XCTAssertEqual(state.label, expected)
            let strike = app.buttons["dailyClearance.strike"].firstMatch
            let settled = XCTNSPredicateExpectation(predicate: NSPredicate(
                format: "exists == true AND label == %@", word("击球", "擊球", "Shoot")), object: strike)
            XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 20), .completed)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(strike.frame))
            if name == "shotSimulation" {
                let reading = element(app, "shotSimulation.readout")
                XCTAssertTrue(reading.waitForExistence(timeout: 5))
                XCTAssertTrue(reading.label.contains(word("切角", "切角", "Cut")))
                XCTAssertFalse(reading.label.contains("、"), reading.label)
                XCTAssertFalse(reading.label.hasSuffix("—"), reading.label)
                XCTAssertEqual(app.buttons["dailyClearance.undo"].firstMatch.label, word("重打", "重打", "Retry shot"))
            }
            capture("language-table-" + name + "-" + code, app)
            if name == "freeplay" || name == "dailyClearance" {
                let entries = app.buttons.matching(identifier: "break.entry")
                let start = entries.firstMatch
                XCTAssertTrue(start.waitForExistence(timeout: 5), "The break control must be a button in the accessibility tree")
                XCTAssertEqual(entries.count, 1)
                XCTAssertTrue(start.isHittable)
                XCTAssertEqual(start.label, word("开球", "開球", "Break"))
                XCTAssertTrue(app.windows.firstMatch.frame.contains(start.frame))
            }
            if name == "freeplay" {
                app.buttons["break.entry"].firstMatch.tap()
                let nine = app.buttons["break.game.9"].firstMatch
                XCTAssertTrue(nine.waitForExistence(timeout: 8))
                nine.tap()
                let button = app.buttons["break.strike"].firstMatch
                XCTAssertTrue(button.waitForExistence(timeout: 12))
                XCTAssertEqual(button.label, word("开球", "開球", "Break"))
                capture("language-table-break-" + code, app)
                button.tap()
                let done = app.buttons["break.confirm"].firstMatch
                let ready = XCTNSPredicateExpectation(
                    predicate: NSPredicate(format: "exists == true AND enabled == true"), object: done)
                XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 75), .completed)
                XCTAssertEqual(done.label, word("完成", "完成", "Done"))
                XCTAssertEqual(app.buttons["break.rerack"].firstMatch.label, word("重开", "重新排球開球", "Rack again"))
                capture("language-table-settled-" + code, app)
                done.tap()
                XCTAssertTrue(element(app, "freeplay.gameStatus").waitForExistence(timeout: 10))
                capture("language-table-play-" + code, app)
            }
        }
    }


    func testSceneLimitCardInAllLanguages() {
        // Isolated card preview. The settings flow can intercept a full quota before scene entry.
        for (code, allowance) in [
            ("zh-Hans", "每日可免费练习 5 题，升级 Pro 后不限次数。"),
            ("zh-Hant", "每天可免費練習 5 題。升級 Pro 即可不限次數練習。"),
            ("en", "You get 5 free questions a day. Upgrade to Pro for unlimited practice.")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-app.language.v1", code, "-w29.dailyLimit"
            ])
            defer { app.terminate() }
            let label = app.staticTexts[allowance].firstMatch
            XCTAssertTrue(label.waitForExistence(timeout: 10))
            capture("language-scene-allowance-" + code, app)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(label.frame))
        }
    }

    func testSimplifiedAnglePredictionLastQuestion() { lastAnglePrediction("zh-Hans") }
    func testTraditionalAnglePredictionLastQuestion() { lastAnglePrediction("zh-Hant") }
    func testEnglishAnglePredictionLastQuestion() { lastAnglePrediction("en") }

    private func lastAnglePrediction(_ code: String) {
        func text(_ hans: String, _ hant: String, _ english: String) -> String {
            code == "en" ? english : (code == "zh-Hant" ? hant : hans)
        }
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
            "-forceNonPremium", "-w7.forceDailyLimitNear", "-geometricQuiz.forcedAngle", "47.6",
            "-app.language.v1", code
        ])
        defer { app.terminate() }
        let answer = app.buttons[text("答题", "作答", "Answer")].firstMatch
        let shuffle = app.buttons[text("换题", "換題", "New")].firstMatch
        let next = app.buttons[text("下一题", "下一題", "Next question")].firstMatch
        let left = app.staticTexts[text("剩余", "剩餘", "Left")].firstMatch
        let result = element(app, "geometric.answer")
        let limit = app.staticTexts[text("今日免费次数已用完", "今天的免費次數已用完。",
                                          "You’ve used today’s free attempts.")].firstMatch
        let daily = app.staticTexts[text("每日可免费练习 20 题，升级 Pro 后不限次数。",
                                        "每天可免費練習 20 題。升級至 Pro 後不限次數。",
                                        "Practice up to 20 questions free each day. Pro gives you unlimited practice.")].firstMatch
        let unlock = app.buttons[text("解锁 Pro", "解鎖 Pro", "Unlock Pro")].firstMatch
        func checkRemaining(_ count: Int) {
            XCTAssertTrue(left.waitForExistence(timeout: 8))
            let frame = left.frame
            let nearby = app.staticTexts.matching(NSPredicate(format: "label == %@", String(count)))
                .allElementsBoundByIndex.filter {
                    abs($0.frame.midY - frame.midY) < 4 && (0...16).contains($0.frame.minX - frame.maxX)
                }
            XCTAssertEqual(nearby.count, 1, "Missing remaining count beside " + left.label)
        }
        func checkLimit(_ stage: String, full: Bool) {
            XCTAssertTrue(limit.waitForExistence(timeout: 8))
            for _ in 0..<4 where !unlock.isHittable || unlock.frame.maxY > app.windows.firstMatch.frame.maxY {
                app.swipeUp()
            }
            capture("language-quiz-limit-" + code + "-" + stage, app, checkContent: true)
            checkRemaining(0)
            XCTAssertEqual(daily.exists, full)
            XCTAssertEqual(result.exists, !full)
            XCTAssertFalse(element(app, "geometric.recent.empty").exists)
            XCTAssertEqual(element(app, "geometric.recent.row.1").exists, !full)
            XCTAssertTrue(shuffle.exists && !shuffle.isEnabled)
            XCTAssertFalse(answer.exists || next.exists || element(app, "angleKeypad.submit").exists)
            XCTAssertTrue(unlock.isHittable && app.windows.firstMatch.frame.contains(unlock.frame))
            assertLanguageHitTarget(unlock.frame, unlock.label)
        }
        tap(element(app, text("练习", "練習", "Practice")), in: app)
        tap(app.buttons["angleHomeTab_准度"].firstMatch, in: app)
        let entry = app.buttons["角度预测"].firstMatch
        tap(entry, in: app)
        XCTAssertTrue(answer.waitForExistence(timeout: 10))
        capture("language-quiz-limit-" + code + "-last", app, checkContent: true)
        checkRemaining(1)
        XCTAssertEqual(element(app, "geometric.recent.empty").label,
                       text("先判断大致角度，再点击答题", "先估一下角度，再點「作答」", "Estimate the angle, then tap Answer"))
        XCTAssertTrue(shuffle.isEnabled)
        XCTAssertFalse(limit.exists)
        answer.tap()
        let submit = element(app, "angleKeypad.submit")
        let readout = element(app, "angleKeypad.readout")
        XCTAssertTrue(submit.waitForExistence(timeout: 8))
        XCTAssertFalse(submit.isEnabled)
        XCTAssertFalse(readout.exists, readout.debugDescription)
        let cancel = element(app, "angleKeypad.cancel")
        assertLanguageHitTarget(cancel.frame, cancel.label)
        tap(element(app, "angleKeypad.digit.0"), in: app)
        XCTAssertTrue(submit.isEnabled)
        XCTAssertEqual(readout.label, "0°")
        for key in ["digit.9", "digit.1"] {
            tap(element(app, "angleKeypad." + key), in: app)
        }
        XCTAssertEqual(readout.label, "91°")
        XCTAssertFalse(submit.isEnabled || result.exists)
        XCTAssertTrue(app.staticTexts[text("范围 0° – 90°", "範圍 0° – 90°", "Range 0° – 90°")].isHittable)
        capture("language-quiz-limit-" + code + "-invalid", app, checkContent: true)
        for key in ["erase", "digit.0"] {
            tap(element(app, "angleKeypad." + key), in: app)
        }
        XCTAssertEqual(readout.label, "90°")
        XCTAssertTrue(submit.isEnabled)
        cancel.coordinate(withNormalizedOffset: .init(dx: 0.12, dy: 0.15)).tap()
        XCTAssertTrue(answer.waitForExistence(timeout: 8))
        checkRemaining(1)
        tap(answer, in: app)
        for key in ["digit.4", "digit.5", "submit"] {
            tap(element(app, "angleKeypad." + key), in: app)
        }
        XCTAssertTrue(result.waitForExistence(timeout: 8))
        XCTAssertEqual(result.label, text("你答了 45°，实际是 48°", "你答了 45°，實際是 48°",
                                          "Your answer 45° · Actual 48°"))
        checkLimit("result", full: false)
        app.navigationBars.firstMatch.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["angleHomeTab_准度"].firstMatch.waitForExistence(timeout: 8))
        tap(entry, in: app)
        checkLimit("reopened", full: true)
    }

    func testAnglePredictionLanguagesPreserveInputAndReview() {
        for (code, answer, card, review, reset, cancel) in [
            ("zh-Hans", "答题", "你答了 45°，实际是 48°", "第1题，估角45度，实际47.6度，偏小 2.6°", "重置统计", "取消"),
            ("zh-Hant", "作答", "你答了 45°，實際是 48°", "第 1 題，估計 45 度，實際 47.6 度，低估 2.6°", "重設統計", "取消"),
            ("en", "Answer", "Your answer 45° · Actual 48°", "Question 1. Estimate 45°. Actual 47.6°. 2.6° low", "Reset stats", "Cancel")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-forcePremium",
                "-geometricQuiz.forcedAngle", "47.6", "-app.language.v1", code])
            defer { app.terminate() }
            tap(element(app, code == "en" ? "Practice" : code == "zh-Hant" ? "練習" : "练习"), in: app)
            tap(app.buttons["angleHomeTab_准度"].firstMatch, in: app)
            tap(app.buttons["角度预测"].firstMatch, in: app)
            let enter = app.buttons[answer].firstMatch
            XCTAssertTrue(enter.waitForExistence(timeout: 10))
            capture("language-quiz-ready-" + code, app)
            enter.tap()
            for key in ["digit.4", "digit.6", "erase", "digit.5"] {
                tap(element(app, "angleKeypad." + key), in: app)
            }
            capture("language-quiz-entry-" + code, app)
            tap(element(app, "angleKeypad.submit"), in: app)
            let result = element(app, "geometric.answer")
            XCTAssertTrue(result.waitForExistence(timeout: 8))
            XCTAssertEqual(result.label, card)
            let practice = app.buttons["geometric.anglePractice"].firstMatch
            XCTAssertTrue(practice.waitForExistence(timeout: 6))
            XCTAssertEqual(practice.label, code == "en" ? "Angle practice" : code == "zh-Hant" ? "角度練習" : "角度练习")
            assertLanguageHitTarget(practice.frame, practice.label)
            XCTAssertFalse(app.buttons["geometric.reviewAiming"].firstMatch.exists)
            capture("language-quiz-answer-" + code, app)
            let recent = element(app, "geometric.recent.row.1")
            for _ in 0..<4 where !recent.isHittable { app.swipeUp() }
            XCTAssertTrue(recent.waitForExistence(timeout: 5))
            XCTAssertEqual(recent.label, review)
            capture("language-quiz-recent-" + code, app)
            app.buttons[reset].firstMatch.tap()
            let action = app.buttons[code == "en" ? "Reset" : code == "zh-Hant" ? "重設" : "重置"].firstMatch
            XCTAssertTrue(action.waitForExistence(timeout: 5))
            let keep = app.buttons[cancel].firstMatch
            capture("language-quiz-reset-" + code, app)
            if keep.exists {
                keep.tap()
            } else {
                // The anchored iOS 26 confirmation sheet exposes its backdrop
                // instead of a Cancel button. Never tap the destructive row.
                let dismiss = app.otherElements["PopoverDismissRegion"].firstMatch
                let sheet = app.sheets[reset].firstMatch
                XCTAssertTrue(dismiss.waitForExistence(timeout: 5))
                XCTAssertTrue(sheet.exists)
                let point = dismiss.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
                guard !sheet.frame.contains(point.screenPoint) else {
                    return XCTFail("Dismiss point is inside the reset sheet")
                }
                point.tap()
            }
            XCTAssertTrue(action.waitForNonExistence(timeout: 5))
            XCTAssertTrue(recent.waitForExistence(timeout: 5))
            XCTAssertEqual(recent.label, review)
            let quizTitle = code == "en" ? "Angle prediction" : code == "zh-Hant" ? "預測角度" : "角度预测"
            let back = app.navigationBars[quizTitle].buttons.firstMatch
            XCTAssertTrue(back.waitForExistence(timeout: 5))
            if code == "en" { XCTAssertEqual(back.label, "Back") }
            back.tap()
            XCTAssertTrue(app.buttons["angleHomeTab_准度"].firstMatch.waitForExistence(timeout: 8))
            XCTAssertTrue(app.buttons["角度预测"].firstMatch.exists)
            capture("language-quiz-back-" + code, app)
        }
    }

    func testAngleSaveRetryInAllLanguages() {
        for (code, tab, answer, result, notice, retry, large) in [
            ("zh-Hans", "练习", "答题", "你答了 45°，实际是 48°", "成绩未能保存。本题答案已保留，请重试。", "重试", false),
            ("zh-Hant", "練習", "作答", "你答了 45°，實際是 48°", "無法儲存成績。這一題的答案已保留，請再試一次。", "重試", false),
            ("en", "Practice", "Answer", "Your answer 45° · Actual 48°", "Couldn’t save your score. Your answer is still here. Try again.", "Try again", false),
            ("en", "Practice", "Answer", "Your answer 45° · Actual 48°", "Couldn’t save your score. Your answer is still here. Try again.", "Try again", true)
        ] {
            let size = large ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-languagePilot.failAngleSaveOnce",
                "-trainingQuota.testNamespace=" + UUID().uuidString, "-auth.deviceGuestID", UUID().uuidString,
                "-geometricQuiz.forcedAngle", "47.6", "-app.language.v1", code
            ] + size)
            defer { app.terminate() }
            tap(element(app, tab), in: app)
            tap(app.buttons["angleHomeTab_准度"].firstMatch, in: app)
            tap(app.buttons["角度预测"].firstMatch, in: app)
            tap(app.buttons[answer].firstMatch, in: app)
            for key in ["digit.4", "digit.5", "submit"] {
                tap(element(app, "angleKeypad." + key), in: app)
            }
            let label = element(app, "angleRecovery.message")
            let button = app.buttons["angleRecovery.retry"].firstMatch
            let displayed = element(app, "geometric.answer")
            let suffix = code + (large ? "-large" : "")
            XCTAssertTrue(button.waitForExistence(timeout: 8))
            capture("angle-save-error-" + suffix, app, checkContent: true)
            XCTAssertEqual(label.label, notice)
            XCTAssertEqual(button.label, retry)
            XCTAssertEqual(displayed.label, result)
            let window = app.windows.firstMatch.frame
            XCTAssertTrue(window.contains(label.frame) && window.contains(button.frame))
            XCTAssertFalse(label.frame.intersects(button.frame))
            assertLanguageHitTarget(button.frame, retry)
            XCTAssertTrue(button.isHittable)
            // Touch the padding beyond the glyphs, not the center of the label.
            button.coordinate(withNormalizedOffset: .init(dx: 0.12, dy: 0.12)).tap()
            let gone = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: button)
            wait(for: [gone], timeout: 8)
            capture("angle-save-recovered-" + suffix, app, checkContent: true)
            XCTAssertFalse(label.exists || button.exists)
            XCTAssertEqual(displayed.label, result)
            XCTAssertTrue(element(app, "geometric.recent.row.1").exists)
            XCTAssertFalse(element(app, "geometric.recent.row.2").exists)
        }
    }

    func testAnglePredictionBothLinksEnglish() { checkPredictionLinks(large: false) }
    func testAnglePredictionBothLinksLargeEnglish() { checkPredictionLinks(large: true) }

    private func checkPredictionLinks(large: Bool) {
        let size = large ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
        let suffix = large ? "-large-en" : "-en"
        let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-forcePremium",
            "-geometricQuiz.forcedAngle", "47.6", "-app.language.v1", "en"] + size)
        defer { app.terminate() }
        tap(element(app, "Practice"), in: app)
        tap(app.buttons["angleHomeTab_准度"].firstMatch, in: app)
        tap(app.buttons["角度预测"].firstMatch, in: app)
        tap(app.buttons["Answer"].firstMatch, in: app)
        tap(element(app, "angleKeypad.digit.5"), in: app)
        tap(element(app, "angleKeypad.submit"), in: app)
        let review = app.buttons["geometric.reviewAiming"].firstMatch
        let practice = app.buttons["geometric.anglePractice"].firstMatch
        XCTAssertTrue(review.waitForExistence(timeout: 8))
        XCTAssertTrue(practice.waitForExistence(timeout: 6))
        // A partially exposed button can already be hittable at accessibility sizes.
        let window = app.windows.firstMatch.frame
        for _ in 0..<4 {
            if practice.isHittable && review.isHittable &&
                window.contains(practice.frame) && window.contains(review.frame) { break }
            app.swipeUp()
        }
        capture("language-quiz-links" + suffix, app)
        XCTAssertEqual(review.label, "How aiming works")
        XCTAssertEqual(practice.label, "Angle practice")
        for link in [review, practice] {
            XCTAssertTrue(link.isHittable)
            assertLanguageHitTarget(link.frame, link.label)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(link.frame))
        }
        XCTAssertFalse(review.frame.intersects(practice.frame))
        if large { XCTAssertLessThanOrEqual(review.frame.maxY, practice.frame.minY) }
        let link = large ? review : practice
        link.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)).tap()
        let destination = large ? "How aiming works" : "Training settings"
        XCTAssertTrue(app.navigationBars[destination].firstMatch.waitForExistence(timeout: 12))
        capture("language-quiz-destination" + suffix, app)
    }

    func testEnglishDrillIndexUnderTurkishLocale() { checkEnglishDrillIndex(light: false) }
    func testEnglishDrillPickerInLightMode() { checkEnglishDrillIndex(light: true) }

    private func checkEnglishDrillIndex(light: Bool) {
        let prefix = light ? "language-search-tr-light-" : "language-search-tr-"
        let app = XCUIApplication()
        app.launchArguments = [
            "-AppleLanguages", #"(tr-TR,en)"#, "-AppleLocale", "tr_TR", "-app.language.v1", "en",
            "-hasCompletedOnboarding", "YES", "-firstRun.profileFlow.v1", "completed",
            "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
            "-forcePremium", "-v54.todayState=planStatuses", light ? "-v54.forceLight" : "-v54.forceDark"
        ]
        app.launch()
        defer { app.terminate() }
        let free = element(app, "trainingHome.freeTraining")
        XCTAssertTrue(free.waitForExistence(timeout: 20))
        tap(app.tabBars.buttons["Drills"], in: app)
        let field = app.textFields["librarySearchField"]
        let query = "Intermediate"
        tap(field, in: app)
        field.typeText(query + "\n")
        XCTAssertEqual(field.value as? String, query)
        let card = app.buttons["drillCard_drill_c069"]
        XCTAssertTrue(card.waitForExistence(timeout: 12))
        XCTAssertTrue(card.isHittable)
        let title = "Intermediate Snake Drill"
        XCTAssertTrue(card.label.contains(title), card.label)
        capture(prefix + "library", app, checkContent: true)
        tap(app.tabBars.buttons["Training"], in: app)
        tap(free, in: app)
        let search = app.searchFields.firstMatch
        if !app.buttons["drillPicker.done"].waitForExistence(timeout: 5) && !search.exists {
            tap(app.buttons["Add a drill"], in: app)
        }
        if !search.waitForExistence(timeout: 3) || !search.isHittable { app.swipeDown() }
        tap(search, in: app)
        search.typeText(query)
        XCTAssertEqual(search.value as? String, query)
        let row = app.buttons["drillPicker.row.drill_c069"]
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        XCTAssertTrue(row.label.contains(title), row.label)
        XCTAssertTrue((row.value as? String)?.contains("2 layouts · 200 shots") == true, String(describing: row.value))
        XCTAssertFalse(row.isSelected)
        tap(row, in: app)
        XCTAssertTrue(row.isSelected)
        XCTAssertTrue(row.label.hasPrefix("Deselect"), row.label)
        XCTAssertTrue(row.label.contains(title), row.label)
        capture(prefix + "selected", app, checkContent: true)
        tap(row, in: app)
        XCTAssertFalse(row.isSelected)
        XCTAssertTrue(row.label.hasPrefix("Add"), row.label)
        XCTAssertTrue(row.label.contains(title), row.label)
        XCTAssertEqual(search.value as? String, query)
        capture(prefix + "removed", app, checkContent: true)
    }

    func testLibraryKeepsSearchFavoriteAndScrollAcrossSettings() throws {
        let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-forcePremium"])
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        tap(element(app, "动作库"), in: app)
        let field = app.textFields["librarySearchField"]
        let level = app.buttons["levelFilter_入门"]
        let card = app.buttons["drillCard_drill_c010"]
        tap(level, in: app)
        tap(field, in: app)
        field.typeText("Stop Shots77")
        XCTAssertTrue(app.staticTexts["没有找到相关动作"].waitForExistence(timeout: 10))
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2) + "\n")
        XCTAssertTrue(card.waitForExistence(timeout: 12))
        XCTAssertEqual(card.value as? String, "未收藏")
        card.tap()
        let save = app.buttons["drillDetail.favorite"]
        XCTAssertTrue(save.waitForExistence(timeout: 18))
        save.tap()
        let saved = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "取消收藏"), object: save)
        XCTAssertEqual(XCTWaiter.wait(for: [saved], timeout: 8), .completed)
        app.navigationBars["定杆停点"].buttons.firstMatch.tap()

        func checkList(_ code: String, _ title: String, _ filter: String, _ value: String) {
            XCTAssertTrue(card.waitForExistence(timeout: 12))
            capture("lesson-librarySaved-" + code, app)
            XCTAssertTrue(level.isSelected)
            XCTAssertEqual(level.label, filter)
            XCTAssertEqual(field.value as? String, "Stop Shots")
            XCTAssertTrue(card.isHittable)
            XCTAssertTrue(card.label.contains(title), card.label)
            XCTAssertEqual(card.value as? String, value)
            let favorite = app.buttons["drill.favorite.drill_c010"]
            XCTAssertTrue(favorite.isHittable)
            XCTAssertTrue(card.frame.contains(favorite.frame))
            XCTAssertFalse(app.buttons["drillCard_drill_c001"].exists)
        }
        func changeLanguage(_ code: String, from profile: String, general: String,
                            to title: String, parent: String, library: String) {
            openLanguages(app, profile: profile, general: general)
            let option = element(app, "settings.language." + code)
            tap(option, in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            XCTAssertTrue(option.isSelected)
            app.navigationBars[title].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars[parent].waitForExistence(timeout: 5))
            app.navigationBars[parent].buttons.firstMatch.tap()
            tap(element(app, library), in: app)
        }
        checkList("zh-Hans", "定杆停点", "入门", "已收藏")
        changeLanguage("zh-Hant", from: "我的", general: "通用设置", to: "語言", parent: "一般設定", library: "動作庫")
        checkList("zh-Hant", "定桿停點", "入門", "已收藏")
        changeLanguage("en", from: "我的", general: "一般設定", to: "Language", parent: "General", library: "Drills")
        checkList("en", "Stop Shots", "Introductory", "In favorites")

        // Use a different, unfiltered viewport. A single search result cannot prove scroll retention.
        let clear = app.buttons["Clear search"]
        XCTAssertTrue(clear.isHittable)
        clear.coordinate(withNormalizedOffset: .init(dx: 0.15, dy: 0.5)).tap()
        tap(app.buttons["levelFilter_全部"], in: app)
        // c012 leads this category. c001 is the fourth card, below the fold on a narrow phone.
        let firstID = "drillCard_drill_c012"
        let first = app.buttons[firstID]
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "hittable == true"), object: first)
        XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 10), .completed)
        capture("lesson-libraryTop-en", app)
        let grid = app.scrollViews.containing(NSPredicate(format: "identifier BEGINSWITH %@", "drillCard_drill_")).firstMatch
        // A single English screen can still fit above the fold after returning
        // to two columns. Choose an anchor beyond the first Chinese grid rows.
        grid.swipeUp()
        grid.swipeUp()
        grid.swipeUp()
        let cards = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "drillCard_drill_"))
        let middle = app.frame.midY
        let visible = try cards.allElementsBoundByIndex.compactMap { card -> (id: String, distance: CGFloat)? in
            let sample = try card.snapshot()
            let distance = abs(sample.frame.midY - middle)
            guard distance < 160, card.isHittable else { return nil }
            return (sample.identifier, distance)
        }
        let id = try XCTUnwrap(visible.min { $0.distance < $1.distance }).id
        XCTAssertFalse(first.isHittable)
        XCTAssertFalse(["c012", "c009", "c022", "c001", "c010", "c023"].contains { id == "drillCard_drill_" + $0 }, id)
        capture("lesson-libraryScroll-en", app)
        changeLanguage("system", from: "Profile", general: "General", to: "语言", parent: "通用设置", library: "动作库")
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        capture("lesson-libraryScroll-zh-Hans", app)
        XCTAssertTrue(app.buttons["levelFilter_全部"].isSelected)
        XCTAssertFalse(first.isHittable)
        XCTAssertTrue(app.buttons[id].isHittable, "Lost the visible drill " + id)
    }

    func testExpandedLibraryCornerPocketGuide() {
        for (code, tab, name, guide, heading, drillID, tag) in [
            ("en", "Drills", "Straight Strokes to a Corner Pocket", "View guide", "Less room for error as you move right", "drill_c009", "en"),
            ("zh-Hant", "動作庫", "底袋直線出桿", "查看詳解", "越靠右，出桿方向越要準", "drill_c009", "zh-Hant"),
            ("en", "Drills", "Playing Position with Separation Angles", "View guide", "Plan for the next ball", "drill_c030", "longest")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-forcePremium", "-app.language.v1", code])
            defer { app.terminate() }
            tap(element(app, tab), in: app)
            let field = app.textFields["librarySearchField"]
            tap(field, in: app)
            let query = code == "en" ? name : "Straight Strokes to a Corner Pocket"
            field.typeText(query + "\n")
            let card = app.buttons["drillCard_" + drillID]
            XCTAssertTrue(card.waitForExistence(timeout: 15))
            XCTAssertTrue(card.label.contains(name), card.label)
            capture("expanded-card-" + tag, app)
            tap(card, in: app)
            let button = app.buttons[guide].firstMatch
            XCTAssertTrue(button.waitForExistence(timeout: 16))
            if code == "en" {
                let heading = app.staticTexts["drillDetail.fullTitle"].firstMatch
                XCTAssertTrue(heading.waitForExistence(timeout: 5))
                XCTAssertEqual(heading.label, name)
                XCTAssertTrue(heading.isHittable)
                XCTAssertTrue(app.windows.firstMatch.frame.contains(heading.frame))
            }
            capture("expanded-detail-" + tag, app)
            if !button.isHittable { app.swipeUp() }
            tap(button, in: app)
            XCTAssertTrue(element(app, "tutorialScrollBottomButton").waitForExistence(timeout: 12))
            capture("expanded-guide-" + tag, app)
            if code == "en" {
                let title = app.staticTexts["tutorialFullTitle"].firstMatch
                XCTAssertTrue(title.waitForExistence(timeout: 5))
                XCTAssertEqual(title.label, name)
                XCTAssertTrue(title.isHittable)
                XCTAssertGreaterThanOrEqual(title.frame.minY, app.navigationBars.firstMatch.frame.maxY)
            }
            XCTAssertTrue(app.staticTexts[heading].firstMatch.waitForExistence(timeout: 6), heading)
            app.navigationBars.firstMatch.buttons.firstMatch.tap()
            XCTAssertTrue(button.waitForExistence(timeout: 8))
        }
    }

    func testLibraryDetailAndTutorialNavigation() {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", "zh-Hans"])
        app.switchTab(.drillLibrary)
        let field = app.textFields["搜索动作"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        field.tap()
        field.typeText("定杆停点")
        tap(element(app, "drillCard_drill_c010"), in: app)
        let guide = app.buttons["查看精讲"].firstMatch
        XCTAssertTrue(guide.waitForExistence(timeout: 18))
        capture("library-detail", app)
        tap(guide, in: app)
        XCTAssertTrue(element(app, "tutorialScrollBottomButton").waitForExistence(timeout: 10))
        capture("library-guide", app)
        let heading = app.staticTexts.matching(identifier: "tutorialSection_第一杆：8号球 · 左下角袋").firstMatch
        for _ in 0..<8 {
            let distance = heading.exists ? heading.frame.minY - 135 : 300
            if abs(distance) < 55 { break }
            let origin = app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: distance > 0 ? 0.75 : 0.3))
            origin.press(forDuration: 0.1, thenDragTo: origin.withOffset(CGVector(dx: 0, dy: max(-360, min(300, -distance)))), withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        XCTAssertTrue(heading.isHittable)
        capture("library-shot", app)
        app.navigationBars.firstMatch.buttons.firstMatch.tap()
        XCTAssertTrue(guide.waitForExistence(timeout: 8))
    }

    func testEnglishScoreGrid() { checkPilotGrid("en", lesson: "Stop Shots", first: "Shot 1, 0/15 shots") }
    func testTraditionalScoreGrid() { checkPilotGrid("zh-Hant", lesson: "定桿停點", first: "桿1, 0/15球") }
    func testSimplifiedScoreGrid() { checkPilotGrid("zh-Hans", lesson: "第 1 课", first: "杆1, 0/15球") }

    private func checkWeekHeader(_ app: XCUIApplication, _ code: String) {
        let expected = code == "en" ? ("This week", "Daily Runout", "Today’s schedule") :
            (code == "zh-Hant" ? ("本週訓練", "每日清檯", "今日安排") : ("本周训练", "每日清台", "今日安排"))
        let daily = element(app, "trainingHome.dailyClearance")
        XCTAssertEqual(element(app, "trainingHome.weeklyTitle").label, expected.0)
        XCTAssertTrue(daily.label.hasPrefix(expected.1), daily.label)
        XCTAssertTrue(daily.isHittable)
        XCTAssertGreaterThanOrEqual(daily.frame.height, 44)
        let week = element(app, "trainingHome.weeklyProgress")
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS %@", expected.0), object: week)
        XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 5), .completed, week.label)
        XCTAssertTrue(week.label.contains("0 / 3"), week.label)
        XCTAssertEqual(element(app, "trainingHome.todaySchedule").label, expected.2)
        let summary = element(app, "trainingHome.todaySummary")
        XCTAssertTrue(summary.label.contains("0 / 2") && summary.label.contains("70"), summary.label)
    }

    // The ordinary grid combines each row for VoiceOver. The column width grows
    // with the window, while the editable area stays 44 pt wide.
    private func tapMadeCell(_ row: XCUIElement, in app: XCUIApplication, heading: String? = nil) {
        let header = app.staticTexts.matching(NSPredicate(
            format: "label IN %@", heading.map { [$0] } ?? ["进球", "進球", "Made"]
        )).firstMatch
        XCTAssertTrue(header.waitForExistence(timeout: 5))
        let point = CGPoint(x: header.frame.midX, y: row.frame.midY)
        XCTAssertTrue(row.frame.contains(point))
        XCTAssertTrue(app.windows.firstMatch.frame.contains(point))
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: point.x - app.frame.minX, dy: point.y - app.frame.minY)).tap()
    }

    private func checkPilotGrid(_ language: String, lesson: String, first: String) {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", language])
        let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        let header = element(app, id)
        XCTAssertTrue(header.waitForExistence(timeout: 15))
        capture("lesson-home-" + language, app)
        checkWeekHeader(app, language)
        XCTAssertTrue(header.label.contains(lesson), header.label)
        header.tap()
        let start = app.buttons[id + ".start"].firstMatch
        let floating = element(app, "trainingHome.startTraining")
        XCTAssertTrue(start.waitForExistence(timeout: 8))
        XCTAssertTrue(floating.waitForExistence(timeout: 8))
        capture("lesson-open-" + language, app)
        let anchor = app.coordinate(withNormalizedOffset: CGVector(dx: 0.4, dy: 0.60))
        for _ in 0..<4 {
            if start.isHittable && start.frame.maxY <= floating.frame.minY { break }
            anchor.press(forDuration: 0.1, thenDragTo: anchor.withOffset(CGVector(dx: 0, dy: -110)),
                         withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        capture("lesson-start-" + language, app)
        XCTAssertEqual(app.buttons.matching(identifier: id + ".start").count, 1)
        XCTAssertEqual(start.label, language == "en" ? "Start training" : (language == "zh-Hant" ? "開始訓練" : "开始训练"))
        XCTAssertTrue(start.isHittable && floating.isHittable)
        XCTAssertFalse(start.frame.intersects(floating.frame))
        XCTAssertGreaterThanOrEqual(start.frame.height, 44)
        start.tap()
        let drill = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "0/105")).firstMatch
        XCTAssertTrue(drill.waitForExistence(timeout: 10))
        capture("lesson-overview-" + language, app)
        tap(drill, in: app)
        let row = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", first)).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        capture("lesson-grid-" + language, app)
        tapMadeCell(row, in: app)
        let two = app.buttons["setNumberKeyboard.2"]
        XCTAssertTrue(two.waitForExistence(timeout: 6))
        two.tap()
        let done = app.buttons["setNumberKeyboard.完成"]
        XCTAssertTrue(done.isHittable)
        capture("lesson-input-" + language, app)
        let madeName = language == "en" ? "Shot 1, Made" : (language == "zh-Hant" ? "桿1進球" : "杆1进球")
        let totalName = language == "en" ? "Shot 1, Total" : (language == "zh-Hant" ? "桿1總球" : "杆1总球")
        XCTAssertEqual(app.textFields[madeName].firstMatch.value as? String, "2")
        XCTAssertEqual(app.textFields[totalName].firstMatch.value as? String, "15")
        XCTAssertEqual(done.label, language == "en" ? "Hide keyboard" : (language == "zh-Hant" ? "收起鍵盤" : "收起键盘"))
        let edited = first.replacingOccurrences(of: "0/15", with: "2/15")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", edited))
            .firstMatch.waitForExistence(timeout: 5))
    }

    func testChineseLessonMinimizeAndBackground() {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", "zh-Hans"])
        let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        enterFocusedDrill(app, id: id)
        tap(element(app,"activeTraining.timerToggle"), in:app)
        tap(element(app, "activeTraining.minimize"),in:app)
        let resume = element(app,"minimizedTraining.resume")
        XCTAssertTrue(resume.waitForExistence(timeout: 10))
        XCUIDevice.shared.press(.home)
        app.activate()
        tap(resume,in:app)
        XCTAssertTrue(element(app,"activeTrainingSetProgress").waitForExistence(timeout: 12))
        let timer = element(app, "activeTraining.timerToggle")
        XCTAssertEqual(timer.label, "继续计时")
        capture("lesson-resumed", app)
        tap(timer, in: app)
        XCTAssertEqual(timer.label, "暂停计时")
        app.terminate()
        app.launch()
        XCTAssertTrue(element(app,id).waitForExistence(timeout: 15))
        capture("lesson-new-process-memory-fixture",app)
    }

    private func enterFocusedDrill(_ app: XCUIApplication, id: String, homeLanguage: String? = nil) {
        let lesson = element(app, id)
        let floating = element(app, "trainingHome.startTraining")
        XCTAssertTrue(floating.waitForExistence(timeout: 15))
        if let code = homeLanguage {
            XCTAssertTrue(element(app, "trainingHome.weeklyTitle").waitForExistence(timeout: 10))
            XCTAssertTrue(lesson.waitForExistence(timeout: 12))
            capture("lesson-weekHome-" + code, app)
            let daily = element(app, "trainingHome.dailyClearance")
            reveal(daily, in: app, above: floating)
            checkWeekHeader(app, code)
            reveal(element(app, "trainingHome.weeklyProgress"), in: app, above: floating)
            capture("lesson-weekGoal-" + code, app)
        }
        reveal(lesson, in: app, above: floating)
        if let code = homeLanguage { capture("lesson-weekSchedule-" + code, app) }
        lesson.tap()
        let start = app.buttons[id + ".start"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        reveal(start, in: app, above: floating)
        capture(homeLanguage.map { "lesson-weekOpen-" + $0 } ?? "lesson-expanded", app)
        XCTAssertGreaterThanOrEqual(start.frame.height, 44)
        start.tap()
        let row = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "0/105")).firstMatch
        tap(row,in:app)
        XCTAssertTrue(element(app,"activeTrainingSetProgress").waitForExistence(timeout: 10))
    }

    func testCorrectTotalAfterLanguageSwitch() throws {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        defer { app.terminate() }
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let timer = element(app, "activeTraining.timerToggle")
        tap(timer, in: app)
        let progress = element(app, "activeTrainingSetProgress")
        let original = progress.label
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "杆1, 0/15")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tapMadeCell(first, in: app)
        let two = app.buttons["setNumberKeyboard.2"]
        tap(two, in: app)
        let total = app.textFields["杆1总球"].firstMatch
        XCTAssertEqual(total.value as? String, "15")
        capture("lesson-totalStart-zh-Hans", app)
        // Tapping the middle of a centered field can leave the caret before
        // the first digit. Focus it, then place the caret beyond the last one.
        XCTAssertTrue(total.isHittable)
        let trailing = total.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.5))
        trailing.tap()
        trailing.tap()
        tap(app.buttons["setNumberKeyboard.删除"], in: app)
        func checkVisibleIssue(_ message: String, field: XCUIElement) {
            let issue = app.staticTexts[message].firstMatch
            XCTAssertTrue(issue.waitForExistence(timeout: 5))
            XCTAssertTrue(issue.isHittable)
            XCTAssertTrue(field.isHittable)
            XCTAssertGreaterThanOrEqual(issue.frame.minY, field.frame.maxY)
            // The first key is inset 8 pt from the actual top of SetNumberKeyboard.
            XCTAssertLessThanOrEqual(issue.frame.maxY, app.buttons["setNumberKeyboard.1"].frame.minY - 8)
        }
        capture("lesson-totalDraft-zh-Hans", app)
        checkVisibleIssue("进球数不能大于总数（1）", field: total)
        XCTAssertEqual(total.value as? String, "1")
        let done = app.buttons["setNumberKeyboard.完成"]
        tap(done, in: app)
        let minimize = element(app, "activeTraining.minimize")
        XCTAssertTrue(minimize.waitForExistence(timeout: 6))
        capture("lesson-totalConfirm-zh-Hans", app)
        XCTAssertEqual(progress.label, original)
        let error = app.staticTexts["进球数不能大于总数（1）"].firstMatch
        XCTAssertTrue(error.isHittable)
        XCTAssertEqual(app.textFields["杆1进球"].firstMatch.value as? String, "2")
        tap(element(app, "activeTraining.switch"), in: app)
        XCTAssertTrue(progress.waitForNonExistence(timeout: 5))
        let end = element(app, "activeTraining.end")
        if end.exists && end.isHittable {
            tap(end, in: app)
        } else {
            tap(element(app, "activeTraining.more"), in: app)
            tap(app.buttons["结束训练"].firstMatch, in: app)
        }
        let alert = app.alerts.firstMatch
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        capture("lesson-totalBlocked-zh-Hans", app)
        XCTAssertTrue(alert.staticTexts["有 1 处数据不合法，请先修正标红的组。"].exists)
        XCTAssertFalse(alert.buttons["结束"].exists)
        alert.buttons["继续训练"].tap()
        XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
        XCTAssertTrue(error.waitForExistence(timeout: 6))
        XCTAssertTrue(error.isHittable)
        XCTAssertEqual(progress.label, original)
        capture("lesson-totalReturn-zh-Hans", app)
        // Per-set time uses the wall clock independently of the paused session timer.
        // Both trips through Settings must fit within the completed first set.
        let beforeMinimize = ProcessInfo.processInfo.systemUptime
        tap(minimize, in: app)
        openLanguages(app, profile: "我的", general: "通用设置")
        let originalLanguage = initialChinesePreference(app)
        for (code, title, made, target, issue, step) in [
            ("zh-Hant", "語言", "桿1進球", "桿1總球", "成功數不能超過總數（1）", "第 1/7 桿"),
            ("en", "Language", "Shot 1, Made", "Shot 1, Total", "Successes can’t exceed the total (1).", "Shot 1 of 7")
        ] {
            tap(element(app, "settings.language." + code), in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 6))
            tap(element(app, "minimizedTraining.resume"), in: app)
            XCTAssertTrue(progress.waitForExistence(timeout: 8))
            capture("lesson-totalConfirm-" + code, app)
            XCTAssertEqual(progress.label, step)
            XCTAssertEqual(timer.label, code == "en" ? "Resume timer" : "繼續計時")
            XCTAssertTrue(app.staticTexts[issue].firstMatch.isHittable)
            XCTAssertEqual(app.textFields[made].firstMatch.value as? String, "2")
            XCTAssertEqual(app.textFields[target].firstMatch.value as? String, "1")
            if code == "zh-Hant" { tap(minimize, in: app) }
        }
        let english = app.textFields["Shot 1, Total"].firstMatch
        XCTAssertTrue(english.isHittable)
        english.coordinate(withNormalizedOffset: CGVector(dx: 0.88, dy: 0.5)).tap()
        XCTAssertTrue(two.waitForExistence(timeout: 5))
        capture("lesson-totalRefocus-en", app)
        checkVisibleIssue("Successes can’t exceed the total (1).", field: english)
        tap(two, in: app)
        XCTAssertEqual(english.value as? String, "12")
        XCTAssertEqual(app.textFields["Shot 1, Made"].firstMatch.value as? String, "2")
        XCTAssertFalse(app.staticTexts["Successes can’t exceed the total (1)."].exists)
        capture("lesson-totalCorrected-en", app)
        let minimumSeconds = Int(ProcessInfo.processInfo.systemUptime - beforeMinimize)
        tap(done, in: app)
        handleRestPrompt()
        let endRest = app.buttons["End rest"].firstMatch
        XCTAssertTrue(endRest.waitForExistence(timeout: 6))
        endRest.tap()
        XCTAssertTrue(endRest.waitForNonExistence(timeout: 5))
        let advanced = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Shot 2 of 7"), object: progress)
        XCTAssertEqual(XCTWaiter.wait(for: [advanced], timeout: 6), .completed)
        capture("lesson-totalAdvanced-en", app)
        let completed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Shot 1, 2/12")).firstMatch
        XCTAssertTrue(completed.exists)
        let duration = completed.staticTexts.matching(NSPredicate(
            format: "label MATCHES %@", "^[0-9]+:[0-5][0-9]$")).firstMatch
        XCTAssertTrue(duration.exists)
        let parts = duration.label.split(separator: ":")
        let minutes = try XCTUnwrap(parts.first.flatMap { Int($0) })
        let seconds = try XCTUnwrap(parts.last.flatMap { Int($0) })
        print("First set duration", duration.label, "minimum seconds", minimumSeconds)
        XCTAssertGreaterThanOrEqual(minutes * 60 + seconds, minimumSeconds)
        tap(minimize, in: app)
        restoreChinesePreference(originalLanguage, in: app)
    }

    func testDraftScoreAndNoteAfterSwitch() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let timer = element(app, "activeTraining.timerToggle")
        tap(timer, in: app)
        let progress = element(app, "activeTrainingSetProgress")
        let original = progress.label
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "杆1, 0/15")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tapMadeCell(first, in: app)
        let digit = app.buttons["setNumberKeyboard.2"]
        XCTAssertTrue(digit.waitForExistence(timeout: 6))
        digit.tap()
        // Switch focus without pressing Done on the numeric keyboard. Done commits the set.
        let editor = app.textViews["drillNote.editor"].firstMatch
        XCTAssertTrue(editor.waitForExistence(timeout: 6))
        editor.tap()
        editor.typeText("steady stroke")
        tap(app.buttons["drillNote.dismissKeyboard"].firstMatch, in: app)
        let note = editor.value as? String
        XCTAssertEqual(note, "1. steady stroke")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "杆1, 2/15")).firstMatch.exists)
        XCTAssertEqual(progress.label, original)
        capture("lesson-draft-before", app)
        let minimize = element(app, "activeTraining.minimize")
        let resume = element(app, "minimizedTraining.resume")
        tap(minimize, in: app)
        openLanguages(app, profile: "我的", general: "通用设置")
        for (code, title, prefix) in [("zh-Hant", "語言", "桿1, 2/15"),
                                      ("en", "Language", "Shot 1, 2/15"),
                                      ("system", "语言", "杆1, 2/15")] {
            tap(element(app, "settings.language." + code), in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 6))
            tap(resume, in: app)
            XCTAssertTrue(progress.waitForExistence(timeout: 8))
            capture("lesson-draft-" + code, app)
            XCTAssertEqual(progress.label, code == "en" ? "Shot 1 of 7" : code == "zh-Hant" ? "第 1/7 桿" : original)
            XCTAssertEqual(timer.label, code == "en" ? "Resume timer" : code == "zh-Hant" ? "繼續計時" : "继续计时")
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", prefix)).firstMatch.exists)
            XCTAssertEqual(editor.value as? String, note)
            if code != "system" { tap(minimize, in: app) }
        }
    }

    func testMinimizedSessionSurvivesLanguageChange() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let progress = element(app, "activeTrainingSetProgress")
        let original = progress.label
        let timer = element(app, "activeTraining.timerToggle")
        let minimize = element(app, "activeTraining.minimize")
        let resume = element(app, "minimizedTraining.resume")
        let playing = timer.label
        XCTAssertEqual(playing, "暂停计时")
        tap(minimize, in: app)
        XCTAssertTrue(resume.waitForExistence(timeout: 8))
        openLanguages(app, profile: "我的", general: "通用设置")
        for (option, title) in [("zh-Hant", "語言"), ("en", "Language"), ("system", "语言")] {
            tap(element(app, "settings.language." + option), in: app)
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 5))
            capture("minimized-" + option, app)
            tap(resume, in: app)
            XCTAssertTrue(progress.waitForExistence(timeout: 10))
            XCTAssertEqual(progress.label, option == "en" ? "Shot 1 of 7" : option == "zh-Hant" ? "第 1/7 桿" : original)
            if option == "zh-Hant" {
                XCTAssertEqual(timer.label, "暫停計時")
                tap(timer, in: app)
            } else {
                XCTAssertEqual(timer.label, option == "en" ? "Resume timer" : "继续计时")
            }
            capture("restored-" + option, app)
            if option != "system" { tap(minimize, in: app) }
        }
    }

    func testGuideEnglish() { checkGuide("en", "Shot 4 · 8 ball to the bottom left corner", "Low 48%, Medium · 2.2 m/s") }
    func testGuideTraditional() { checkGuide("zh-Hant", "第 4 桿 · 8 號球進左下角袋", "低48%, 中 · 2.2 m/s") }
    func testGuideSimplified() { checkGuide("zh-Hans", "第四杆：8号球 · 左下角袋", "低48%, 中 · 2.2 m/s") }

    private func orientPad(_ app: XCUIApplication, landscape: Bool) {
        XCUIDevice.shared.orientation = landscape ? .landscapeLeft : .portrait
        let window = app.windows.firstMatch
        let resized = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            let bounds = window.frame
            return bounds.width > 0 && bounds.height > 0 &&
                (landscape ? bounds.width > bounds.height : bounds.height > bounds.width)
        }, object: window)
        XCTAssertEqual(XCTWaiter.wait(for: [resized], timeout: 8), .completed)
    }

    private func checkGuide(_ language: String, _ heading: String, _ reading: String) {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", language])
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad {
            app.maximizeTrainingTestWindow()
            orientPad(app, landscape: false)
        }
        defer { if pad { XCUIDevice.shared.orientation = .portrait } }
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let timer = element(app, "activeTraining.timerToggle")
        tap(timer, in: app)
        if pad {
            let status = language == "en" ? "In progress" : language == "zh-Hant" ? "訓練進行中" : "训练进行中"
            XCTAssertTrue(app.staticTexts[status].waitForExistence(timeout: 5))
            let step = element(app, "drillScene.step")
            XCTAssertTrue(step.waitForExistence(timeout: 5))
            XCTAssertEqual(step.label, language == "en" ? "Shot 1 of 7" : language == "zh-Hant" ? "第 1/7 桿" : "第 1/7 杆")
            capture("lesson-trainingPortrait-" + language, app)
            orientPad(app, landscape: true)
            capture("lesson-trainingLandscape-" + language, app)
            orientPad(app, landscape: false)
        }
        checkOpenGuide(app, language, heading, reading, pad: pad)
    }

    private func captureReadingColumn(_ app: XCUIApplication, language: String, stage: String) {
        let up = app.buttons["tutorialScrollTopButton"].firstMatch
        let down = app.buttons["tutorialScrollBottomButton"].firstMatch
        capture("lesson-" + stage + "-" + language, app)
        let upper = up.frame
        let lower = down.frame
        XCTAssertTrue(up.isHittable && down.isHittable)
        for frame in [upper, lower] {
            XCTAssertGreaterThanOrEqual(frame.width, 44)
            XCTAssertGreaterThanOrEqual(frame.height, 44)
        }
        XCTAssertLessThanOrEqual(upper.maxY, lower.minY)
        // An application snapshot may omit deep sheet descendants even when
        // XCTest can query the article by identifier. Inspect the text directly.
        let intro = app.staticTexts.matching(identifier: "tutorialSection_技术原理")
        let texts = app.staticTexts.matching(NSPredicate(format: "identifier BEGINSWITH %@", "tutorialSection_"))
        let close = app.buttons["training.tutorial.close"].firstMatch
        let viewport = CGRect(x: close.frame.minX, y: close.frame.maxY,
                              width: lower.maxX - close.frame.minX, height: lower.maxY - close.frame.maxY)
        XCTAssertGreaterThan(viewport.height, 0)
        if stage == "readerInitial" {
            XCTAssertTrue(intro.firstMatch.waitForExistence(timeout: 5))
            XCTAssertGreaterThan(intro.count, 1)
        }
        // The article lists text in reading order. Stop at the first item
        // below both arrows, even if the next diagram fills the whole sheet.
        var checked = 0
        for node in texts.allElementsBoundByIndex {
            let frame = node.frame
            if frame.minY >= viewport.maxY { break }
            guard !frame.isEmpty, frame.intersects(viewport) else { continue }
            checked += 1
            XCTAssertFalse(upper.intersects(frame) || lower.intersects(frame), node.label)
        }
        if stage == "readerInitial" { XCTAssertGreaterThan(checked, 1) }
    }

    private func checkOpenGuide(_ app: XCUIApplication, _ language: String, _ heading: String, _ reading: String,
                                pad: Bool, cycleLanguages: Bool = false, fourthOnly: Bool = false) {
        let timer = element(app, "activeTraining.timerToggle")
        tap(element(app, "training.tutorial.open"), in: app)
        let close = app.buttons["training.tutorial.close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        let id = "tutorialSection_第四杆：8号球 · 左下角袋"
        let poster = app.buttons[id].firstMatch
        let title = app.staticTexts.matching(NSPredicate(format: "label == %@", heading)).firstMatch
        let bar = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", reading)).firstMatch
        let window = app.windows.firstMatch
        let bounds = window.frame
        // The sheet can start at half height. Track the sheet boundaries after
        // each gesture. Use the gutter outside the poster button and system edge.
        let bottomControl = element(app, "tutorialScrollBottomButton")
        XCTAssertTrue(bottomControl.waitForExistence(timeout: 5))
        let position = element(app, "tutorialMediaPosition")
        if !cycleLanguages { captureReadingColumn(app, language: language, stage: "readerInitial") }
        for stepIndex in 0..<24 {
            // A large article can take many drags. Avoid requesting a fresh
            // accessibility snapshot for every property of offscreen elements.
            let closeFrame = close.frame
            let top = closeFrame.maxY + 24
            let bottom = bottomControl.frame.maxY
            let room = bottom - top
            XCTAssertGreaterThan(room, 0)
            let distance = title.exists ? title.frame.minY - top : room
            // Check hit targets only when the heading and part of the image
            // could fit. The sheet can change height during the first drag.
            // Language restoration follows the card at the viewport center.
            // A visible sliver of shot 4 can still leave shot 3 at that point.
            if distance >= -10, distance + 80 < room, (!cycleLanguages || distance < room * 0.25),
               title.isHittable,
               bar.isHittable, poster.isHittable, poster.frame.minY + 80 < bottom { break }
            let y = distance >= 0 ? bottom - room * 0.08 : top + room * 0.08
            let x = closeFrame.minX + 6
            let origin = window.coordinate(withNormalizedOffset: CGVector(
                dx: (x - bounds.minX) / bounds.width, dy: (y - bounds.minY) / bounds.height))
            let dy = min(room * 0.78, max(-room * 0.78, -distance))
            // Flick past distant diagrams, then place the target precisely without inertia.
            let distant = (cycleLanguages || fourthOnly) && distance > 2 * room
            let velocity: XCUIGestureVelocity = distant ? .fast : (abs(dy) < 260 ? .slow : .default)
            origin.press(forDuration: 0.05, thenDragTo: origin.withOffset(CGVector(dx: 0, dy: dy)),
                         withVelocity: velocity, thenHoldForDuration: distant ? 0 : 0.22)
            if !cycleLanguages && stepIndex < 2 {
                captureReadingColumn(app, language: language, stage: stepIndex == 0 ? "readerFirstDrag" : "readerSecondDrag")
            }
            if position.exists {
                capture("lesson-unexpected-preview-" + language, app)
                XCTFail("Scrolling opened a preview")
                return
            }
        }
        capture("lesson-guide-" + language, app)
        XCTAssertTrue(title.isHittable)
        XCTAssertTrue(bar.isHittable)
        XCTAssertTrue(poster.isHittable)
        if cycleLanguages {
            let middle = (close.frame.maxY + bottomControl.frame.maxY) / 2
            XCTAssertLessThan(title.frame.minY, middle)
            XCTAssertGreaterThan(poster.frame.maxY, middle)
        }
        if fourthOnly {
            XCTAssertEqual(bar.label, reading)
            tap(close, in: app)
            XCTAssertTrue(close.waitForNonExistence(timeout: 6))
            XCTAssertTrue(timer.waitForExistence(timeout: 5))
            XCTAssertEqual(timer.label, language == "en" ? "Resume timer" : "继续计时")
            return
        }
        if cycleLanguages {
            // iOS 17 treats a tap on the sheet's navigation title as a detent change.
            var trigger = title
            for (code, text, parameters) in [
                ("en", "Shot 4 · 8 ball to the bottom left corner", "Low 48%, Medium · 2.2 m/s"),
                ("zh-Hant", "第 4 桿 · 8 號球進左下角袋", "低48%, 中 · 2.2 m/s"),
                ("zh-Hans", heading, reading)
            ] {
                XCTAssertTrue(trigger.waitForExistence(timeout: 5))
                trigger.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                let shot = app.staticTexts.matching(NSPredicate(format: "label == %@", text)).firstMatch
                let params = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", parameters)).firstMatch
                XCTAssertTrue(shot.waitForExistence(timeout: 5))
                trigger = shot
                capture("lesson-sectionSwitch-" + code, app)
                XCTAssertTrue(shot.isHittable && params.isHittable && poster.isHittable)
                XCTAssertGreaterThanOrEqual(shot.frame.minY, close.frame.maxY - 1)
            }
        }
        // Tap the visible part of the tall diagram, away from the floating arrows.
        // On iPad the bottom of a centered sheet can be well above the
        // window edge. A tap below the sheet dismisses it.
        let visible = CGRect(x: bounds.minX, y: close.frame.maxY, width: bounds.width,
                             height: bottomControl.frame.maxY - close.frame.maxY)
        let point = poster.frame.intersection(visible)
        XCTAssertGreaterThan(point.height, 0)
        window.coordinate(withNormalizedOffset: CGVector(dx: (point.midX - bounds.minX) / bounds.width,
                                                       dy: (point.midY - bounds.minY) / bounds.height)).tap()
        let dismiss = app.buttons["tutorialMediaClose"].firstMatch
        XCTAssertTrue(dismiss.waitForExistence(timeout: 8))
        let fourth = element(app, "tutorialMediaParams_drill_c010_s04")
        XCTAssertTrue(fourth.waitForExistence(timeout: 5))
        XCTAssertEqual(fourth.label, reading)
        XCTAssertEqual(element(app, "tutorialMediaPosition").label, "5 / 8")
        let zoom = element(app, "tutorialMediaZoom")
        XCTAssertEqual(zoom.label, language == "en" ? "Guide media" : language == "zh-Hant" ? "精講媒體" : "精讲媒体")
        XCTAssertEqual(zoom.value as? String, language == "en" ? "Zoom 100%" : language == "zh-Hant" ? "縮放 100%" : "缩放 100%")
        capture("lesson-full-" + language, app)
        if pad {
            orientPad(app, landscape: true)
            XCTAssertTrue(fourth.waitForExistence(timeout: 5))
            XCTAssertEqual(fourth.label, reading)
            capture("lesson-fullLandscape-" + language, app)
            orientPad(app, landscape: false)
        }
        app.swipeLeft()
        let fifth = element(app, "tutorialMediaParams_drill_c010_s05")
        XCTAssertTrue(fifth.waitForExistence(timeout: 5))
        XCTAssertEqual(fifth.label, reading.replacingOccurrences(of: "48%", with: "63%"))
        XCTAssertEqual(element(app, "tutorialMediaPosition").label, "6 / 8")
        capture("lesson-next-" + language, app)
        if cycleLanguages { cycleMediaLanguages(app) }
        tap(dismiss, in: app)
        XCTAssertTrue(close.waitForExistence(timeout: 5))
        XCTAssertTrue(title.isHittable)
        tap(close, in: app)
        XCTAssertTrue(timer.waitForExistence(timeout: 5))
        XCTAssertEqual(timer.label, language == "en" ? "Resume timer" : language == "zh-Hant" ? "繼續計時" : "继续计时")
    }


    /// This test-only gesture changes the same preference observed by the app.
    /// The values below belong to the fifth shot, not the fourth shot underneath.
    private func cycleMediaLanguages(_ app: XCUIApplication) {
        let position = element(app, "tutorialMediaPosition")
        let fifth = element(app, "tutorialMediaParams_drill_c010_s05")
        let zoom = element(app, "tutorialMediaZoom")
        for (code, reading, name) in [
            ("en", "Low 63%, Medium · 2.2 m/s", "Guide media"),
            ("zh-Hant", "低63%, 中 · 2.2 m/s", "精講媒體"),
            ("zh-Hans", "低63%, 中 · 2.2 m/s", "精讲媒体")
        ] {
            position.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            let updated = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", name), object: zoom)
            XCTAssertEqual(XCTWaiter.wait(for: [updated], timeout: 5), .completed)
            XCTAssertEqual(position.label, "6 / 8")
            XCTAssertEqual(fifth.label, reading)
            capture("lesson-mediaSwitch-" + code, app)
        }
    }

    func testGuideReopensAfterChangingLanguageInSettings() {
        let app = XCUIApplication.launchClean(extraArgs: fixture)
        defer { app.terminate() }
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        tap(element(app, "activeTraining.timerToggle"), in: app)
        checkOpenGuide(app, "zh-Hans", "第四杆：8号球 · 左下角袋", "低48%, 中 · 2.2 m/s",
                       pad: false, fourthOnly: true)
        let minimize = element(app, "activeTraining.minimize")
        tap(minimize, in: app)
        openLanguages(app, profile: "我的", general: "通用设置")
        tap(element(app, "settings.language.en"), in: app)
        XCTAssertTrue(app.navigationBars["Language"].waitForExistence(timeout: 8))
        tap(element(app, "minimizedTraining.resume"), in: app)
        XCTAssertTrue(minimize.waitForExistence(timeout: 8))
        XCTAssertEqual(element(app, "drillScene.step").label, "Shot 1 of 7")
        checkOpenGuide(app, "en", "Shot 4 · 8 ball to the bottom left corner", "Low 48%, Medium · 2.2 m/s",
                       pad: false, fourthOnly: true)
        tap(minimize, in: app)
        tap(element(app, "settings.language.system"), in: app)
        XCTAssertTrue(app.navigationBars["语言"].waitForExistence(timeout: 6))
    }

    func testReaderChangesLanguageWhilePresented() {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-languagePilot.readerSwitch"])
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        tap(element(app, "activeTraining.timerToggle"), in: app)
        checkOpenGuide(app, "zh-Hans", "第四杆：8号球 · 左下角袋", "低48%, 中 · 2.2 m/s",
                       pad: false, cycleLanguages: true)
    }

    func testSidespinTranslationKeepsSelectedFormation() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-deeplink.drillDetail=drill_c076", "-languagePilot.readerSwitch"
        ])
        XCTAssertTrue(app.staticTexts["小角度带塞"].waitForExistence(timeout: 15))
        tap(app.buttons["drillDetail.guide"].firstMatch, in: app)
        let picker = app.segmentedControls["tutorialFormationPicker"].firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 12))
        XCTAssertEqual(picker.buttons.count, 2)
        let second = picker.buttons.element(boundBy: 1)
        second.tap()
        let source = ["第一杆：8号球 · 左侧中袋", "第一杆：8号球 · 左下角袋"]
        let title = element(app, "tutorialLanguageSwitch")
        func verify(_ index: Int, formation: String, shot: String) {
            let selected = picker.buttons.element(boundBy: index)
            XCTAssertTrue(selected.isSelected)
            let summary = element(app, "tutorialSelectedFormation")
            XCTAssertEqual(summary.exists ? summary.label : selected.label, formation)
            let token = index == 0 ? "manual01" : "manual02"
            let image = "tutorialPoster_drill_c076_" + token + "_s01"
            let poster = app.buttons.matching(NSPredicate(format: "identifier == %@ OR identifier == %@",
                image, "tutorialSection_" + source[index])).firstMatch
            XCTAssertTrue(poster.waitForExistence(timeout: 8))
            XCTAssertEqual(poster.label, shot)
            XCTAssertFalse(app.buttons["tutorialSection_" + source[1 - index]].firstMatch.exists)
            XCTAssertFalse(element(app, "tutorialTranslationFallback").exists)
        }
        verify(1, formation: "球形2：左下角袋·左右塞对打", shot: source[1])
        for (code, name, layouts, shots) in [
            ("en", "Small-Angle Cuts with Sidespin", ["Layout 1 · Left side pocket", "Layout 2 · Bottom left corner"],
             ["Shot 1 · 8 ball to the left side pocket", "Shot 1 · 8 ball to the bottom left corner"]),
            ("zh-Hant", "小角度加側旋", ["球形 1 · 左側中袋", "球形 2 · 左下角袋"],
             ["第 1 桿 · 8 號球進左側中袋", "第 1 桿 · 8 號球進左下角袋"]),
            ("zh-Hans", "小角度带塞", ["球形1：左侧中袋·左右塞对打", "球形2：左下角袋·左右塞对打"], source)
        ] {
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", name), object: title)
            XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed)
            verify(1, formation: layouts[1], shot: shots[1])
            XCTAssertEqual(app.navigationBars.buttons.firstMatch.label, code == "en" ? "Back" : "返回")
            capture("lesson-c076-corner-" + code, app)
            picker.buttons.element(boundBy: 0).tap()
            verify(0, formation: layouts[0], shot: shots[0])
            if code == "en" {
                let heading = app.staticTexts["tutorialFullTitle"].firstMatch
                XCTAssertTrue(heading.waitForExistence(timeout: 5))
                XCTAssertEqual(heading.label, name)
                XCTAssertTrue(heading.isHittable)
                XCTAssertLessThanOrEqual(heading.frame.maxX, app.frame.maxX)
            }
            capture("lesson-c076-side-" + code, app)
            second.tap()
            verify(1, formation: layouts[1], shot: shots[1])
        }
    }

    func testReaderPreservesSecondFormationDuringLanguageChanges() {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-deeplink.drillDetail=drill_c076",
            "-languagePilot.missingSidespin", "-languagePilot.readerSwitch"
        ])
        XCTAssertTrue(app.staticTexts["小角度带塞"].waitForExistence(timeout: 15))
        tap(app.buttons["drillDetail.guide"].firstMatch, in: app)
        let picker = app.segmentedControls["tutorialFormationPicker"].firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 12))
        let second = picker.buttons.element(boundBy: 1)
        second.tap()
        let poster = app.buttons["tutorialSection_第一杆：8号球 · 左下角袋"].firstMatch
        XCTAssertTrue(poster.waitForExistence(timeout: 6))
        for (code, fallback) in [("en", "This guide is currently available in Simplified Chinese."),
                                 ("zh-Hant", "本篇精講暫以簡體中文顯示。"), ("zh-Hans", "")] {
            let title = element(app, "tutorialLanguageSwitch")
            XCTAssertTrue(title.waitForExistence(timeout: 5))
            title.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            let warning = element(app, "tutorialTranslationFallback")
            if fallback.isEmpty {
                XCTAssertTrue(warning.waitForNonExistence(timeout: 5))
            } else {
                let changed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", fallback), object: warning)
                XCTAssertEqual(XCTWaiter.wait(for: [changed], timeout: 5), .completed)
                let selection = element(app, "tutorialSelectedFormation")
                XCTAssertTrue(warning.isHittable)
                XCTAssertGreaterThanOrEqual(warning.frame.minY, selection.frame.maxY - 1)
                XCTAssertLessThanOrEqual(warning.frame.maxY, app.windows.firstMatch.frame.maxY)
            }
            XCTAssertTrue(second.isSelected)
            XCTAssertTrue(poster.exists)
            XCTAssertFalse(app.buttons["tutorialSection_第一杆：8号球 · 左侧中袋"].firstMatch.exists)
            capture("lesson-formationSwitch-" + code, app)
            XCTAssertEqual(app.navigationBars.buttons.firstMatch.label, code == "en" ? "Back" : "返回")
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    func testLegacyV4TemplateSurvivesRelaunch() {
        let run = UUID().uuidString
        let app = XCUIApplication()
        app.launchEnvironment["CUEPHYS_LANGUAGE_TEST_STORE"] = run
        let common = [
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-forcePremium",
            "-firstRun.fixture=" + run, "-firstRun.profileFlow.v1", "completed",
            "-hasCompletedOnboarding", "YES", "-auth.deviceGuestID", run,
            "-languagePilot.requireV4Store"
        ]
        for (language, suffix, action, first, second) in [
            ("en", "Template, Not started", "Start training",
             "Stop Shots, sets completed: 0/14, shots made: 0/210", "Half-Table Straight Shots, sets completed: 0/15, shots made: 0/225"),
            ("zh-Hant", "範本，進行中", "繼續訓練", "定桿停點，完成 0/14 組，進球 0/210", "半檯直線球，完成 0/15 組，進球 0/225"),
            ("zh-Hans", "模版，进行中", "继续训练", "定杆停点, 0/14 组, 0/210 球", "半台直线球, 0/15 组, 0/225 球")
        ] {
            app.launchArguments = common + ["-app.language.v1", language]
            if language == "en" { app.launchArguments.append("-languagePilot.seedV4Template") }
            app.launch()
            if UIDevice.current.userInterfaceIdiom == .pad { app.maximizeTrainingTestWindow() }
            openMigratedTemplate(app, id: run, language: language, suffix: suffix, action: action)
            // No resolvedDrills in V4. The original alias stays in the snapshot while the UI
            // uses Bundle names and expands two and three rounds into 14 and 15 sets.
            let firstRow = app.buttons.matching(NSPredicate(format: "label == %@", first)).firstMatch
            let secondRow = app.buttons.matching(NSPredicate(format: "label == %@", second)).firstMatch
            XCTAssertTrue(firstRow.waitForExistence(timeout: 12), first)
            XCTAssertTrue(secondRow.waitForExistence(timeout: 8), second)
            XCTAssertLessThanOrEqual(firstRow.frame.maxY, secondRow.frame.minY)
            capture("language-v4-overview-" + language, app)
            tap(language == "zh-Hant" ? secondRow : firstRow, in: app)
            XCTAssertTrue(element(app, "activeTrainingSetProgress").waitForExistence(timeout: 10))
            capture("language-v4-drill-" + language, app)
            app.terminate()
        }
    }

    private func openMigratedTemplate(_ app: XCUIApplication, id: String, language: String,
                                      suffix: String, action: String) {
        let title = "定杆停点 · 我的小课 Slow ②"
        let key = "trainingHome.scheduleItem." + id
        let primary = element(app, "trainingHome.startTraining")
        XCTAssertTrue(primary.waitForExistence(timeout: 18))
        let cards = app.buttons.matching(identifier: key)
        let card = cards.firstMatch
        reveal(card, in: app, above: primary)
        XCTAssertEqual(cards.count, 1)
        XCTAssertEqual(card.label, title + " · " + suffix)
        capture("language-v4-home-" + language, app)
        card.tap()
        let start = app.buttons[key + ".start"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 6))
        reveal(start, in: app, above: primary)
        XCTAssertEqual(start.label, action)
        XCTAssertGreaterThanOrEqual(start.frame.height, 44)
        capture("language-v4-expanded-" + language, app)
        start.tap()
        let heading = element(app, "activeTraining.title")
        XCTAssertTrue(heading.waitForExistence(timeout: 12))
        XCTAssertEqual(heading.label, title)
    }
    #endif

    /// Measure unsaved work separately from persistence after a successful save.
    func testLessonUnsavedRelaunch() {
        let args = fixture.filter { $0 != "-v50.inMemoryStore" } + ["-app.language.v1", "zh-Hans"]
        let app = XCUIApplication.launchClean(extraArgs: args,
            environment: ["CUEPHYS_LANGUAGE_TEST_STORE": UUID().uuidString])
        let id = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        enterFocusedDrill(app, id: id)
        let first = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "杆1, ")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tapMadeCell(first, in: app)
        tap(app.buttons["setNumberKeyboard.2"], in: app)
        let editor = app.textViews["drillNote.editor"].firstMatch
        tap(editor, in: app)
        editor.typeText("draft")
        tap(app.buttons["drillNote.dismissKeyboard"].firstMatch, in: app)
        XCTAssertTrue(first.label.contains("2/15"))
        XCTAssertEqual(editor.value as? String, "1. draft")
        capture("lesson-unsaved-zh-Hans", app)
        app.terminate()
        app.launchArguments.removeAll { $0.hasPrefix("-v54.todayState=") || $0 == "-languagePilot.lesson" }
        app.launch()
        let row = element(app, id)
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        capture("lesson-restart-zh-Hans", app)
        tap(row, in: app)
        tap(app.buttons[id + ".start"].firstMatch, in: app)
        tap(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "/105")).firstMatch, in: app)
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        waitForRunningTraining(app)
        capture("lesson-reentry-zh-Hans", app)
        // A fresh entry and a restored draft are different product states. Flag partial restoration.
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        let note = editor.value as? String ?? ""
        XCTAssertTrue((first.label.contains("2/15") && note == "1. draft") ||
                      (first.label.contains("0/15") && note.isEmpty),
                      "Expected both the score and note to be restored together, or both to be empty")
    }

    func testLessonSaveAfterSwitch() { checkLessonRecord("en", end: "End", history: "History", switching: true) }
    func testLessonSaveEnglish() { checkLessonRecord("en", end: "End", history: "History") }
    func testLessonSaveSimplified() { checkLessonRecord("zh-Hans", end: "结束", history: "记录") }
    func testLessonSaveTraditional() { checkLessonRecord("zh-Hant", end: "結束", history: "紀錄") }

    #if DEBUG && targetEnvironment(simulator)
    func testSavedOfficialLessonSurvivesAccountRelaunch() {
        let run = UUID().uuidString
        // The profile shows seven characters. Keep the entire synthetic ID verifiable on both launches.
        let account = String(UUID().uuidString.prefix(7))
        let app = XCUIApplication()
        app.launchEnvironment["CUEPHYS_LANGUAGE_TEST_STORE"] = run
        app.launchEnvironment["CUEPHYS_ACCOUNT_FIXTURE_ID"] = account
        // Local account backends only. The account-data seed requires an in-memory store, which is absent.
        let base = [
            "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN",
            "-firstRun.fixture=" + run, "-firstRun.profileFlow.v1", "completed",
            "-hasCompletedOnboarding", "YES", "-auth.deviceGuestID", run,
            "-accountData.uiFixture", "-v53.authenticatedProfileFixture", "-profile.fixtureOffline",
            "-forcePremium", "-app.language.v1"
        ]
        func verifyAccount(_ tab: String, phase: String) {
            XCTAssertTrue(element(app, "trainingHome.dailyClearance").waitForExistence(timeout: 40))
            tap(element(app, tab), in: app)
            let identity = app.staticTexts["profile.accountID"]
            XCTAssertTrue(identity.waitForExistence(timeout: 12))
            capture("lesson-owner-" + phase, app)
            XCTAssertEqual(identity.label, "ID: " + account)
            XCTAssertFalse(app.buttons["profile.login"].exists)
        }

        app.launchArguments = base + ["zh-Hans", "-v54.todayState=single", "-languagePilot.lesson"]
        app.launch()
        defer { app.terminate() }
        verifyAccount("我的", phase: "before-zh-Hans")
        app.switchTab(.training)
        let scheduled = element(app, "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let ready = scheduled.waitForExistence(timeout: 15)
        capture("lesson-account-home-zh-Hans", app)
        XCTAssertTrue(ready)
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        openLessonSummary(app, language: "zh-Hans", end: "结束", switching: false, pad: pad,
                          captureID: "account-zh-Hans")
        XCTAssertEqual(element(app, "trainingSummary.itemNote").value as? String, "1. 慢 slow")
        XCTAssertEqual(element(app, "trainingSummary.note").label, "1. session note")
        let save = element(app, "trainingSummary.save")
        tap(save, in: app)
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: save)
        wait(for: [dismissed], timeout: 15)
        XCTAssertTrue(element(app, "trainingHome.dailyClearance").waitForExistence(timeout: 15))
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))

        // Keep the same file and owner. Do not recreate today's schedule or supply any history rows.
        app.launchArguments = base + ["en"]
        app.launch()
        verifyAccount("Profile", phase: "reopened-en")
        tap(element(app, "History"), in: app)
        XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
        let rows = app.buttons.matching(identifier: "history.drill")
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["history.nextPage"].exists)
        if !rows.firstMatch.isHittable { app.swipeUp() }
        XCTAssertTrue(rows.firstMatch.isHittable)
        let note = openLessonDetail(app, rows: rows, pad: pad, captureID: "account-reopened-en")
        XCTAssertEqual(element(app, "trainingDetail.sourceBreadcrumb").label,
                       "Official plan › Stop Shots and Diagonal Shots · Lesson 1 › Stop Shots, view source")
        XCTAssertEqual(note.label, "1. session note")
        XCTAssertTrue(app.staticTexts["Drill notes, 1. 慢 slow"].firstMatch.exists)

        changeFirstScoredSet(app, pad: pad, captureID: "account-en")
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        app.launchArguments = base + ["zh-Hant"]
        app.launch()
        verifyAccount("我的", phase: "edited-zh-Hant")
        tap(element(app, "紀錄"), in: app)
        XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(rows.count, 1)
        XCTAssertFalse(app.buttons["history.nextPage"].exists)
        tap(rows.firstMatch, in: app)
        XCTAssertTrue(element(app, "trainingDetail.sourceBreadcrumb").waitForExistence(timeout: 10))
        for _ in 0..<5 where !note.isHittable { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["4/15"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["4/105"].firstMatch.exists)
        XCTAssertEqual(note.label, "1. session note")
        XCTAssertTrue(app.staticTexts["1. 慢 slow"].firstMatch.exists)
        capture("lesson-reopened-account-zh-Hant", app)
    }
    #endif

    func testCognitiveHistoryDetail() {
        for (code, tab, answers, pocket) in [
            ("zh-Hans", "记录", "题目明细", "角袋"),
            ("zh-Hant", "紀錄", "作答明細", "角袋"),
            ("en", "History", "Answer details", "Corner pocket")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: ["-accountData.uiFixture", "-v50.inMemoryStore",
                "-v53.authenticatedProfileFixture", "-forcePremium", "-app.language.v1", code])
            tap(element(app, tab), in: app)
            let cognitive = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'history.cognitive.'")).firstMatch
            tap(cognitive, in: app)
            XCTAssertTrue(app.staticTexts[answers].firstMatch.waitForExistence(timeout: 8))
            capture("language-cognitive-detail-" + code, app)
            for text in [pocket, "30°", "31°", "账号数据隔离夹具"] {
                XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch.exists, text)
            }
        }
    }

    func testAngleStatisticsEnglish() {
        checkAngleStatistics("en", "History", "Stats", "Results by angle", "Latest group", "No results for this filter")
    }
    func testAngleStatisticsTraditional() {
        checkAngleStatistics("zh-Hant", "紀錄", "統計", "角度區間分析", "最近一次的分組", "這個題型暫無資料")
    }
    func testAngleStatisticsSimplified() {
        checkAngleStatistics("zh-Hans", "记录", "统计", "角度区间分析", "最近口径", "该类型暂无数据")
    }

    private func checkAngleStatistics(_ code: String, _ tab: String, _ stats: String,
                                      _ ranges: String, _ latest: String, _ empty: String) {
        let app = XCUIApplication.launchClean(extraArgs: ["-accountData.uiFixture", "-v50.inMemoryStore",
            "-v53.authenticatedProfileFixture", "-forcePremium", "-app.language.v1", code])
        defer { app.terminate() }
        tap(element(app, tab), in: app)
        tap(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", stats)).firstMatch, in: app)
        XCTAssertTrue(element(app, "statistics.ready").waitForExistence(timeout: 15))
        let allResults = app.buttons["statistics.allCognitive"]
        for _ in 0..<10 { if allResults.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(allResults.isHittable)
        XCTAssertGreaterThanOrEqual(allResults.frame.height, 44)
        allResults.coordinate(withNormalizedOffset: .init(dx: 0.50, dy: 0.5)).tap()
        XCTAssertTrue(app.buttons["statistics.closeCognitive"].waitForExistence(timeout: 8))
        let cohort = app.buttons["history.trainingCohort"].firstMatch
        // Scroll in short steps so the filters above the group control remain visible.
        for _ in 0..<12 {
            if cohort.exists && cohort.isHittable && cohort.frame.midY < app.frame.height * 0.63 { break }
            let origin = app.coordinate(withNormalizedOffset: .init(dx: 0.50, dy: 0.72))
            let end = app.coordinate(withNormalizedOffset: .init(dx: 0.50, dy: 0.41))
            origin.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.15)
        }
        guard cohort.exists && cohort.isHittable else {
            capture("language-cohort-unreachable-" + code, app)
            return XCTFail("Group menu not reachable in " + code)
        }
        XCTAssertTrue(cohort.label.contains(latest) || (cohort.value as? String) == latest, cohort.debugDescription)
        capture("language-angles-" + code, app)
        XCTAssertTrue(app.staticTexts[ranges].firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '1.0°'")).firstMatch.exists)
        tap(cohort, in: app)
        let current = app.buttons[latest].firstMatch
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        let legacyTitle = code == "en" ? "Table angle practice · Legacy scoring · Assistance unknown"
            : code == "zh-Hant" ? "球檯角度練習 · 舊版 · 未記錄是否使用輔助" : "球台角度练习 · 旧版 · 辅助状态未知"
        let legacy = app.buttons[legacyTitle].firstMatch
        XCTAssertTrue(legacy.waitForExistence(timeout: 5), legacyTitle)
        XCTAssertTrue(legacy.isHittable && current.isSelected)
        XCTAssertFalse(legacy.frame.intersects(current.frame))
        capture("language-cohorts-" + code, app)
        legacy.tap()
        XCTAssertTrue(current.waitForNonExistence(timeout: 5))
        let chosen = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", legacyTitle), object: cohort)
        wait(for: [chosen], timeout: 8)
        // Dismissing the picker can leave only the first 8 pt above the tab bar.
        revealRow(cohort)
        XCTAssertEqual(cohort.value as? String, legacyTitle)
        capture("language-cohort-selected-" + code, app)
        tap(cohort, in: app)
        XCTAssertTrue(current.waitForExistence(timeout: 5))
        XCTAssertTrue(legacy.isSelected)
        current.tap()
        XCTAssertTrue(legacy.waitForNonExistence(timeout: 5))
        XCTAssertEqual(cohort.value as? String, latest)
        // A button can be hittable through a narrow strip below the pinned
        // header. Bring the entire row into view before tapping or capturing.
        func revealRow(_ row: XCUIElement) {
            let window = app.windows.firstMatch
            let top = app.buttons["statistics.closeCognitive"].frame.maxY + 8
            let bottom = app.frame.maxY - 32
            for _ in 0..<5 {
                let bounds = row.frame
                if bounds.minY >= top && bounds.maxY <= bottom && row.isHittable { return }
                let start = window.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5))
                let end = start.withOffset(.init(dx: 0, dy: bounds.minY < top ? 135 : -135))
                start.press(forDuration: 0.08, thenDragTo: end, withVelocity: .slow, thenHoldForDuration: 0.15)
            }
            XCTFail("Row \(row.frame) outside visible stats content \(top)...\(bottom)")
        }
        tap(element(app, "statistics.quizFilter.geometric"), in: app)
        XCTAssertTrue(app.staticTexts[empty].firstMatch.waitForExistence(timeout: 8))
        let hint = code == "en" ? "Try a different question type or time range." :
            (code == "zh-Hant" ? "請改選其他題型或時間範圍。" : "尝试切换类型筛选或时间范围")
        let detail = app.staticTexts[hint].firstMatch
        XCTAssertTrue(detail.waitForExistence(timeout: 5))
        revealRow(detail)
        XCTAssertTrue(app.staticTexts[empty].firstMatch.isHittable)
        capture("language-angle-empty-" + code, app)
        // Reading the second line can scroll the type filters above the header.
        let allTypes = element(app, "statistics.quizFilter.all")
        revealRow(allTypes)
        allTypes.tap()
        XCTAssertTrue(app.staticTexts[ranges].firstMatch.waitForExistence(timeout: 8))

        let periods = code == "en" ? ["1 week", "1 month"] :
            (code == "zh-Hant" ? ["近一週", "近一個月"] : ["近一周", "近一个月"])
        for (index, label) in periods.enumerated() {
            let button = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
            guard button.waitForExistence(timeout: 8) else { return XCTFail("Missing period \(label)") }
            revealRow(button)
            tap(button, in: app)
            let selected = app.buttons.matching(NSPredicate(format: "label == %@ AND selected == true", label)).firstMatch
            XCTAssertTrue(selected.waitForExistence(timeout: 8), label)
            revealRow(button)
            capture("language-angle-period-\(index)-" + code, app)
            if code == "en" {
                let untranslated = app.descendants(matching: .any).matching(
                    NSPredicate(format: "label == %@", "基础")).firstMatch
                XCTAssertFalse(untranslated.exists)
            }
        }
    }

    func testStatisticsEnglish() { checkStatistics("en", "History", "Stats", "Month", "Year", "Duration", "Success rate by category") }
    func testStatisticsTraditional() { checkStatistics("zh-Hant", "紀錄", "統計", "月", "年", "訓練時間", "各類別成功率") }
    func testStatisticsSimplified() { checkStatistics("zh-Hans", "记录", "统计", "月", "年", "训练时长", "分类成功率") }

    private func checkStatistics(_ code: String, _ tab: String, _ stats: String, _ month: String,
                                 _ year: String, _ overview: String, _ rates: String) {
        let app = XCUIApplication.launchClean(extraArgs: ["-accountData.uiFixture", "-v50.inMemoryStore",
            "-v53.authenticatedProfileFixture", "-forcePremium", "-app.language.v1", code])
        defer { app.terminate() }
        tap(element(app, tab), in: app)
        tap(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", stats)).firstMatch, in: app)
        let ready = app.staticTexts["statistics.ready"].firstMatch
        XCTAssertTrue(ready.waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts[overview].firstMatch.waitForExistence(timeout: 5))
        let week = code == "en" ? "Week" : code == "zh-Hant" ? "週" : "周"
        for (tag, title) in [("month", month), ("year", year), ("week", week)] {
            let option = app.buttons[title].firstMatch
            assertLanguageHitTarget(option.frame, title)
            XCTAssertTrue(option.isHittable)
            option.coordinate(withNormalizedOffset: CGVector(dx: tag == "year" ? 0.97 : 0.03, dy: 0.5)).tap()
            XCTAssertTrue(ready.waitForExistence(timeout: 12))
            XCTAssertTrue(option.isSelected)
            assertLanguageHitTarget(option.frame, title)
            capture("language-stats-" + tag + "-" + code, app)
        }
        app.swipeUp()
        capture("language-stats-chart-" + code, app)
        let rateTitle = app.staticTexts[rates].firstMatch
        for _ in 0..<4 {
            if rateTitle.isHittable && rateTitle.frame.minY < app.frame.midY { break }
            app.swipeUp()
        }
        capture("language-stats-rates-" + code, app)
        XCTAssertTrue(rateTitle.exists)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'statistics.category.' AND label CONTAINS '6/10'")).firstMatch.exists)
    }

    func testAccountHistoryMetrics() {
        for (code, tab, question, error, correct, tool, minutes) in [
            ("zh-Hans", "记录", "1 题", "平均 1.0°", "正确率 100%", "工具使用", "2164 分钟"),
            ("zh-Hant", "紀錄", "1 題", "平均誤差 1.0°", "答對率 100%", "工具使用", "2164 分鐘"),
            ("en", "History", "1 question", "Avg. error 1.0°", "100% correct", "Tool use", "2164 min")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: ["-accountData.uiFixture", "-v50.inMemoryStore",
                "-v53.authenticatedProfileFixture", "-forcePremium", "-app.language.v1", code])
            tap(element(app, tab), in: app)
            XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
            func find(_ text: String) -> XCUIElement {
                app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", text)).firstMatch
            }
            for _ in 0..<4 {
                if find(question).isHittable && find(minutes).isHittable { break }
                app.swipeUp()
            }
            capture("history-metrics-" + code, app)
            for value in [question, error, correct, tool, minutes, "直线练习"] {
                XCTAssertTrue(find(value).exists, value)
            }
        }
    }

    func testHistoryUnreadableDayIsNotAnEmptyMonth() { checkHistoryAvailability(mixed: false) }

    func testHistoryReadableToolsKeepLiteralNoteBesideGeneratedTitle() { checkHistoryAvailability(mixed: true) }

    func testHistoryReadableToolsInLightMode() { checkHistoryAvailability(mixed: true, light: true) }

    private func checkHistoryAvailability(mixed: Bool, light: Bool = false) {
        let state = mixed ? "languageMixedTools" : "languageUnreadable"
        for (code, tab, unavailable, noDay, noMonth, unit) in [
            ("zh-Hans", "记录", "暂无可显示的记录", "当天无训练记录", "本月暂无记录", "分钟"),
            ("zh-Hant", "紀錄", "暫無可顯示的紀錄", "這天沒有訓練紀錄", "本月尚無紀錄", "分鐘"),
            ("en", "History", "No records available to display", "No training records for this day",
             "No records this month", "min")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-forcePremium", "-v54.todayState=" + state, "-app.language.v1", code,
                light ? "-v54.forceLight" : "-v54.forceDark"
            ])
            XCTAssertTrue(element(app, "trainingHome.weeklyProgress").waitForExistence(timeout: 15))
            tap(element(app, tab), in: app)
            XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
            let message = app.staticTexts[unavailable].firstMatch
            let tool = element(app, "history.tool")
            if mixed {
                let duration = app.staticTexts["8 " + unit].firstMatch
                XCTAssertTrue(duration.waitForExistence(timeout: 8))
                if !duration.isHittable { app.swipeUp() }
                XCTAssertTrue(duration.isHittable)
                XCTAssertTrue(app.staticTexts["11 " + unit].firstMatch.isHittable)
                XCTAssertTrue(tool.exists)
                XCTAssertFalse(message.exists)
                // The two title labels and both metric labels are separate in the real row.
                let literal = app.staticTexts.matching(NSPredicate(format: "label == %@", "工具使用"))
                let generated = app.staticTexts.matching(NSPredicate(format: "label == %@", "Tool use"))
                XCTAssertEqual(literal.count, code == "en" ? 1 : 4)
                XCTAssertEqual(generated.count, code == "en" ? 3 : 0)
                if code == "en" {
                    XCTAssertLessThan(literal.firstMatch.frame.midY, app.staticTexts["11 min"].firstMatch.frame.midY)
                    XCTAssertLessThan(app.staticTexts["11 min"].firstMatch.frame.midY, duration.frame.midY)
                }
            } else {
                XCTAssertTrue(message.waitForExistence(timeout: 8))
                if !message.isHittable { app.swipeUp() }
                XCTAssertTrue(message.isHittable)
                XCTAssertFalse(tool.exists)
            }
            XCTAssertFalse(app.staticTexts[noDay].firstMatch.exists)
            XCTAssertFalse(app.staticTexts[noMonth].firstMatch.exists)
            capture("lesson-" + state + (light ? "Light-" : "-") + code, app)
            app.terminate()
        }
    }

    func testMixedHistoryScoreHeadingsAndFields() {
        for (code, tab, metric, first, second, field) in [
            ("zh-Hans", "记录", "成功数", "累计进球 3", "累计成功数 3", "第1组成功数"),
            ("zh-Hant", "紀錄", "成功數", "累計成功數 3", "累計成功數 3", "第 1 組成功數"),
            ("en", "History", "Successes", "Total successes 3", "Total successes 3", "Set 1, successes")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-forcePremium",
                "-v54.todayState=languageHistory", "-languagePilot.mixedUnits", "-app.language.v1", code])
            defer { app.terminate() }
            tap(element(app, tab), in: app)
            let history = app.buttons.matching(identifier: "history.drill").firstMatch
            XCTAssertTrue(history.waitForExistence(timeout: 15))
            tap(history, in: app)
            let edit = element(app, "trainingDetail.editData")
            XCTAssertTrue(edit.waitForExistence(timeout: 10))
            capture("lesson-mixed-detail-" + code, app, checkContent: true)
            func verifyRecordedScores() {
                // Historical scores cannot tell us which sets were confirmed.
                XCTAssertEqual(app.images.matching(identifier: "checkmark.circle.fill").count, 0)
                // Each value appears once in its own drill header and once on its only set.
                for score in code == "en" ? ["3/10 shots", "3/10 attempts"] : ["3/10球", "3/10次"] {
                    XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", score)).count, 2, score)
                }
                XCTAssertFalse(app.staticTexts["3/10"].exists)
            }
            verifyRecordedScores()
            XCTAssertTrue(app.staticTexts[metric].exists)
            XCTAssertTrue(app.staticTexts[first].exists)
            XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label == %@", second)).count,
                           code == "zh-Hans" ? 1 : 2)
            tap(edit, in: app)
            let save = element(app, "dataEditorSave")
            XCTAssertTrue(save.waitForExistence(timeout: 8))
            let fields = app.textFields.matching(identifier: "editSetMade_1")
            XCTAssertEqual(fields.count, 2)
            capture("lesson-mixed-editor-" + code, app, checkContent: true)
            for unit in code == "en" ? ["shots", "attempts"] : ["球", "次"] {
                XCTAssertTrue(app.staticTexts[unit].firstMatch.exists, unit)
            }
            XCTAssertEqual(fields.element(boundBy: 1).label, field)
            XCTAssertEqual(fields.element(boundBy: 0).label, code == "zh-Hans" ? "第1组进球数" : field)
            tap(save, in: app)
            XCTAssertTrue(edit.waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts[second].exists)
            verifyRecordedScores()
            let more = code == "en" ? "More options" : (code == "zh-Hant" ? "更多選項" : "更多选项")
            let share = code == "en" ? "Create share image" : (code == "zh-Hant" ? "產生分享圖" : "生成分享图")
            tap(app.buttons[more].firstMatch, in: app)
            tap(app.buttons[share].firstMatch, in: app)
            checkScorePreview(app, code: code, scene: "mixed",
                              values: code == "en" ? ["3/10 shots", "3/10 attempts"] : ["3/10球", "3/10次"])
            // Both the overview and the individual cards follow the saved training order.
            let preview = app.scrollViews["sharePreview"].firstMatch
            let names = preview.staticTexts.matching(NSPredicate(format: "label IN %@", ["旧动作 A", "旧动作 B"]))
            let ordered = names.allElementsBoundByIndex.sorted { $0.frame.midY < $1.frame.midY }
            XCTAssertEqual(ordered.map(\.label), ["旧动作 A", "旧动作 B", "旧动作 A", "旧动作 B"], code)
        }
    }

    func testHistoryFormationSnapshots() {
        for (code, tab) in [("zh-Hans", "记录"), ("zh-Hant", "紀錄"), ("en", "History")] {
            let app = XCUIApplication.launchClean(extraArgs: ["-v50.inMemoryStore", "-forcePremium",
                "-v54.todayState=languageHistory", "-app.language.v1", code])
            tap(element(app, tab), in: app)
            let rows = app.buttons.matching(identifier: "history.drill")
            XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15))
            XCTAssertEqual(rows.count, 1)
            tap(rows.firstMatch, in: app)
            let edit = element(app, "trainingDetail.editData")
            XCTAssertTrue(edit.waitForExistence(timeout: 10))
            func checkNames(_ stage: String) {
                for name in ["旧球形 A", "舊球形 B"] {
                    let label = app.descendants(matching: .any).matching(
                        NSPredicate(format: "label CONTAINS %@", name)).firstMatch
                    XCTAssertTrue(label.waitForExistence(timeout: 5), name)
                    for _ in 0..<3 where !label.isHittable { app.swipeUp() }
                    XCTAssertTrue(label.isHittable, name)
                }
                capture("lesson-" + stage + "-" + code, app)
            }
            checkNames("originalLayouts")
            tap(edit, in: app)
            let save = element(app, "dataEditorSave")
            XCTAssertTrue(save.waitForExistence(timeout: 8))
            checkNames("editLayouts")
            tap(save, in: app)
            XCTAssertTrue(element(app, "trainingDetail.close").waitForExistence(timeout: 8))
            checkNames("savedLayouts")
            app.terminate()
        }
    }

    func testUnconfirmedLessonSummaryLight() {
        let app = XCUIApplication.launchClean(extraArgs: fixture + ["-app.language.v1", "en", "-v54.forceLight"])
        defer { app.terminate() }
        openLessonSummary(app, language: "en", end: "End", switching: false, pad: false, captureID: "draftLight-en")
        XCTAssertTrue(app.staticTexts["2/15"].firstMatch.exists)
        XCTAssertFalse(app.images["trainingSummary.completedSet"].firstMatch.exists)
        XCTAssertEqual(app.buttons["trainingSummary.history"].firstMatch.label, "Save and view history")
    }

    func testSummaryHistoryEnglishRetry() {
        checkSummaryHistory("en", end: "End", action: "Save and view history", route: .retry)
    }

    func testSummaryHistoryAfterSwitchRetry() {
        checkSummaryHistory("en", end: "End", action: "Save and view history", route: .retry, switching: true)
    }

    func testSummaryHistoryAfterSwitchRelaunch() {
        checkSummaryHistory("en", end: "End", action: "Save and view history", switching: true)
    }

    func testSummaryHistorySimplifiedRetry() {
        checkSummaryHistory("zh-Hans", end: "结束", action: "保存并查看历史", route: .retry)
    }

    func testSummaryHistoryTraditionalRetry() {
        checkSummaryHistory("zh-Hant", end: "結束", action: "儲存並查看紀錄", route: .retry)
    }

    func testSummaryHistoryEnglish() {
        checkSummaryHistory("en", end: "End", action: "Save and view history")
    }

    func testSummaryHistorySimplified() {
        checkSummaryHistory("zh-Hans", end: "结束", action: "保存并查看历史")
    }

    func testSummaryHistoryTraditional() {
        checkSummaryHistory("zh-Hant", end: "結束", action: "儲存並查看紀錄")
    }

    func testSummaryHistoryAfterSharePreview() {
        checkSummaryHistory("zh-Hans", end: "结束", action: "保存并查看历史", route: .preview)
    }

    func testSummaryHistoryAfterEnglishSharePreview() {
        checkSummaryHistory("en", end: "End", action: "Save and view history", route: .preview)
    }

    func testSummaryHistoryAfterTraditionalSharePreview() {
        checkSummaryHistory("zh-Hant", end: "結束", action: "儲存並查看紀錄", route: .preview)
    }

    func testSummaryPhotoErrorsKeepPreviewAndSavedRecord() {
        for (language, end, action) in [
            ("zh-Hans", "结束", "保存并查看历史"),
            ("zh-Hant", "結束", "儲存並查看紀錄"),
            ("en", "End", "Save and view history")
        ] {
            checkSummaryHistory(language, end: end, action: action, route: .preview, photoErrors: true)
        }
    }

    private func checkSimulatedPhotoErrors(_ app: XCUIApplication, language: String, preview: XCUIElement) {
        let title: String, ok: String, messages: [String]
        switch language {
        case "zh-Hans":
            title = "保存失败"
            ok = "确定"
            messages = ["未获得相册权限，请在系统设置中允许 CuePhys 写入照片", "相册访问受限，无法保存分享卡。", "保存到相册失败，请稍后重试"]
        case "zh-Hant":
            title = "儲存失敗"
            ok = "確定"
            messages = ["請在「設定」中允許 CuePhys 將照片加入相簿。", "照片取用受限，無法儲存分享卡。", "無法儲存到相簿，請稍後再試。"]
        default:
            title = "Couldn’t save"
            ok = "OK"
            messages = ["In Settings, allow CuePhys to add photos.", "Access to Photos is restricted. The card couldn’t be saved.",
                        "Couldn’t save to Photos. Try again later."]
        }
        // The production Photos button never has this identifier.
        let save = app.buttons["share.simulatedPhotos"].firstMatch
        XCTAssertFalse(app.buttons["shareSaveToPhotos"].exists)
        for (state, message) in zip(["Denied", "Restricted", "Failed"], messages) {
            XCTAssertTrue(save.isEnabled && save.isHittable)
            save.tap()
            let alert = app.alerts[title].firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 12))
            capture("lesson-photo" + state + "-" + language, app)
            XCTAssertTrue(alert.staticTexts[message].exists)
            alert.buttons[ok].tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 8))
            XCTAssertTrue(preview.exists)
            XCTAssertTrue(save.isEnabled && save.isHittable)
        }
    }

    func testSavedSummaryLeavesPreviousMonthStatisticsAndOpensCommittedDay() {
        checkSummaryHistory("zh-Hans", end: "结束", action: "保存并查看历史",
                            route: .preview, fromStatistics: true)
    }

    private enum HistoryRoute { case direct, retry, preview }

    private func checkSummaryHistory(_ language: String, end: String, action: String,
                                     route: HistoryRoute = .direct, fromStatistics: Bool = false,
                                     photoErrors: Bool = false, switching: Bool = false) {
        let failure = route == .retry ? ["-languagePilot.failSummarySaveOnce"] : []
        let photos = photoErrors ? ["-languagePilot.photoErrors"] : []
        // Failure injection is deliberately restricted to in-memory transactions.
        let reopen = switching && route == .direct
        let storage = reopen ? fixture.filter { $0 != "-v50.inMemoryStore" } : fixture
        let preference = switching ? [] : ["-app.language.v1", language]
        let app = XCUIApplication.launchClean(
            extraArgs: storage + preference + failure + photos,
            environment: reopen ? ["CUEPHYS_LANGUAGE_TEST_STORE": UUID().uuidString] : [:])
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad { app.maximizeTrainingTestWindow(); orientPad(app, landscape: false) }
        defer {
            if pad { XCUIDevice.shared.orientation = .portrait }
            if switching { app.terminate() }
        }
        if switching {
            // A preceding test may have left a manual preference on this installation.
            XCTAssertTrue(element(app, "trainingHome.startTraining").waitForExistence(timeout: 15))
            let english = element(app, "Profile").exists
            if english || element(app, "動作庫").exists {
                openLanguages(app, profile: english ? "Profile" : "我的", general: english ? "General" : "一般設定")
                restoreChinesePreference(app.buttons["settings.language.system"], in: app)
                app.navigationBars["语言"].buttons.firstMatch.tap()
                XCTAssertTrue(app.navigationBars["通用设置"].waitForExistence(timeout: 5))
                app.navigationBars["通用设置"].buttons.firstMatch.tap()
                app.switchTab(.training)
            }
            XCTAssertTrue(element(app, "动作库").waitForExistence(timeout: 8))
        }
        let prefix: String
        switch route {
        case .direct: prefix = "direct-"
        case .preview: prefix = "preview-"
        case .retry: prefix = "retry-"
        }
        let captureID = (switching ? "switch-" : "") + (fromStatistics ? "stats-" : "") + prefix + language
        if fromStatistics {
            app.switchTab(.history)
            let month = app.staticTexts["history.monthReady"]
            XCTAssertTrue(month.waitForExistence(timeout: 15))
            let initialMonth = month.label
            tap(app.buttons["history.previousMonth"], in: app)
            let previous = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == true AND label != %@", initialMonth), object: month)
            wait(for: [previous], timeout: 15)
            XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
            let stats = app.buttons["统计"].firstMatch
            tap(stats, in: app)
            XCTAssertTrue(stats.isSelected)
            XCUIDevice.shared.press(.home)
            app.activate()
            XCTAssertTrue(stats.waitForExistence(timeout: 8))
            XCTAssertTrue(stats.isSelected)
            app.switchTab(.training)
        }
        openLessonSummary(app, language: language, end: end, switching: switching, pad: pad, captureID: captureID)
        let save = app.buttons["trainingSummary.save"].firstMatch
        let share = app.buttons["trainingSummary.share"].firstMatch
        let history = app.buttons["trainingSummary.history"].firstMatch
        let rows = app.buttons.matching(identifier: "history.drill")

        func checkActions(_ expected: String) {
            let window = app.windows.firstMatch.frame
            for button in [save, share, history] {
                XCTAssertTrue(button.isEnabled && button.isHittable)
                let frame = button.frame
                XCTAssertTrue(window.contains(frame), "Button \(frame) outside \(window)")
                XCTAssertGreaterThanOrEqual(frame.width, 44)
                XCTAssertGreaterThanOrEqual(frame.height, 44)
            }
            XCTAssertLessThanOrEqual(save.frame.maxY, share.frame.minY)
            XCTAssertLessThanOrEqual(share.frame.maxY, history.frame.minY)
            XCTAssertEqual(history.label, expected)
        }

        checkActions(action)
        switch route {
        case .retry:
            let expected: (title: String, message: String, dismiss: String, save: String)
            switch language {
            case "zh-Hans":
                expected = ("保存失败", "训练记录保存失败，请确认设备存储空间充足后重试", "确定", "保存训练")
            case "zh-Hant":
                expected = ("儲存失敗", "無法儲存訓練紀錄，請確認裝置有足夠的儲存空間後再試。", "確定", "儲存訓練")
            case "en":
                expected = ("Couldn’t save", "Couldn’t save your session. Check the available storage on your device and try again.", "OK", "Save training")
            default:
                XCTFail("Missing retry expectations for \(language)")
                return
            }
            history.tap()
            let alert = app.alerts[expected.title].firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 10))
            capture("lesson-summaryFailure-" + language, app)
            XCTAssertTrue(alert.staticTexts[expected.message].firstMatch.exists)
            let ok = alert.buttons[expected.dismiss].firstMatch
            XCTAssertTrue(ok.isHittable)
            ok.tap()
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: alert)
            wait(for: [closed], timeout: 8)
            capture("lesson-summaryRetry-" + language, app)
            XCTAssertFalse(rows.firstMatch.exists)
            XCTAssertFalse(element(app, "trainingSummary.saved").exists)
            XCTAssertEqual(save.label, expected.save)
            XCTAssertEqual(element(app, "trainingSummary.note").label, "1. session note")
            XCTAssertEqual(element(app, "trainingSummary.itemNote").value as? String, "1. 慢 slow")
            XCTAssertTrue(app.staticTexts["2/15"].firstMatch.exists)
            checkActions(action)
        case .preview:
            share.tap()
            let preview = app.scrollViews["sharePreview"].firstMatch
            XCTAssertTrue(preview.waitForExistence(timeout: 12))
            let english = language == "en"
            let traditional = language == "zh-Hant"
            let title = english ? "Share session" : (traditional ? "分享訓練" : "分享训练")
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 8))
            let back = bar.buttons[english ? "Back" : "返回"].firstMatch
            XCTAssertTrue(back.isHittable)
            let hide = app.buttons["share.hideRate"].firstMatch
            XCTAssertTrue(hide.waitForExistence(timeout: 5))
            XCTAssertEqual(hide.label, english ? "Hide success rate" : (traditional ? "隱藏成功率" : "隐藏成功率"))
            let photoButton = photoErrors ? "share.simulatedPhotos" : "shareSaveToPhotos"
            XCTAssertEqual(app.buttons[photoButton].firstMatch.label,
                           english ? "Save to Photos" : (traditional ? "儲存到相簿" : "保存相册"))
            let heading = english ? "Training record" : (traditional ? "訓練紀錄" : "训练记录")
            XCTAssertTrue(preview.staticTexts[heading].firstMatch.waitForExistence(timeout: 5))
            let purple = app.buttons[english ? "Deep purple" : "深紫"].firstMatch
            let rounded = app.buttons[english ? "Rounded" : (traditional ? "圓體" : "圆角字体")].firstMatch
            for option in [rounded, purple] {
                XCTAssertTrue(option.isHittable)
                assertLanguageHitTarget(option.frame, option.label)
            }
            rounded.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.15)).tap()
            XCTAssertTrue(rounded.isSelected)
            XCTAssertTrue(purple.isHittable)
            XCTAssertLessThanOrEqual(purple.frame.maxX, app.frame.maxX - 16)
            purple.coordinate(withNormalizedOffset: .init(dx: 0.06, dy: 0.35)).tap()
            XCTAssertTrue(purple.isSelected)
            capture("lesson-summaryPreview-" + language, app)
            if photoErrors { checkSimulatedPhotoErrors(app, language: language, preview: preview) }
            back.tap()
            let closed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: preview)
            wait(for: [closed], timeout: 8)
            capture("lesson-summarySaved-" + language, app)
            assertRecordedDrill(app, language: language, warmup: true)
            XCTAssertEqual(save.label, english ? "Done" : "完成")
            checkActions(english ? "View history" : (traditional ? "查看歷史紀錄" : "查看历史记录"))
        case .direct:
            break
        }

        history.tap()
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: history)
        wait(for: [dismissed], timeout: 15)
        XCTAssertFalse(save.exists)
        if fromStatistics {
            let segment = app.buttons["历史"].firstMatch
            let selected = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == true AND selected == true"), object: segment)
            wait(for: [selected], timeout: 15)
            XCTAssertTrue(segment.isHittable)
        }
        XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 10))
        capture("lesson-historyArrival-" + captureID, app)
        // The first row can be partly underneath the tab bar on a compact phone.
        if !pad { app.swipeUp() }
        XCTAssertTrue(rows.firstMatch.isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(rows.firstMatch.frame))
        let note = openLessonDetail(app, rows: rows, pad: pad, captureID: captureID)
        assertRecordedDrill(app, language: language, warmup: false)
        guard switching else { return }
        XCTAssertEqual(note.label, "1. session note")
        XCTAssertTrue(app.staticTexts["Drill notes, 1. 慢 slow"].firstMatch.exists)
        let source = element(app, "trainingDetail.sourceBreadcrumb")
        let original = "Official plan › Stop Shots and Diagonal Shots · Lesson 1 › Stop Shots, view source"
        XCTAssertEqual(source.label, original)
        guard reopen else { return }
        changeFirstScoredSet(app, pad: pad, captureID: captureID)
        app.terminate()
        XCTAssertTrue(app.wait(for: .notRunning, timeout: 10))
        app.launchArguments.removeAll { $0.hasPrefix("-v54.todayState=") || $0 == "-languagePilot.lesson" }
        XCTAssertFalse(app.launchArguments.contains("-app.language.v1"))
        app.launch()
        if pad { app.maximizeTrainingTestWindow() }
        tap(element(app, "History"), in: app)
        XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(rows.count, 1)
        XCTAssertFalse(app.buttons["history.nextPage"].exists)
        if !rows.firstMatch.isHittable { app.swipeUp() }
        tap(rows.firstMatch, in: app)
        XCTAssertTrue(source.waitForExistence(timeout: 10))
        XCTAssertEqual(source.label, original)
        for _ in 0..<5 where !note.isHittable { app.swipeUp() }
        capture("lesson-reopened-" + captureID, app)
        XCTAssertTrue(app.staticTexts["4/15"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["4/105"].firstMatch.exists)
        XCTAssertEqual(note.label, "1. session note")
        XCTAssertTrue(app.staticTexts["Drill notes, 1. 慢 slow"].firstMatch.exists)
    }

    private func openLessonSummary(_ app: XCUIApplication, language: String, end: String,
                                   switching: Bool, pad: Bool, captureID: String) {
        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        let timer = element(app, "activeTraining.timerToggle")
        let clock = element(app, "activeTraining.timer")
        let first = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "0/15")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tapMadeCell(first, in: app)
        tap(app.buttons["setNumberKeyboard.2"], in: app)
        // Changing focus preserves the draft without completing the set.
        let editor = app.textViews["drillNote.editor"].firstMatch
        tap(editor, in: app)
        editor.typeText("慢 slow")
        tap(app.buttons["drillNote.dismissKeyboard"].firstMatch, in: app)
        XCTAssertEqual(editor.value as? String, "1. 慢 slow")
        if switching {
            tap(element(app, "activeTraining.minimize"), in: app)
            openLanguages(app, profile: "我的", general: "通用设置")
            tap(element(app, "settings.language.zh-Hant"), in: app)
            XCTAssertTrue(app.navigationBars["語言"].waitForExistence(timeout: 6))
            tap(element(app, "minimizedTraining.resume"), in: app)
            XCTAssertTrue(timer.waitForExistence(timeout: 8))
            XCTAssertEqual(timer.label, "暫停計時")
            XCTAssertEqual(editor.value as? String, "1. 慢 slow")
            XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "2/15")).firstMatch.exists)
            capture("lesson-resumed-zh-Hant-" + captureID, app)
        }
        tap(timer, in: app)
        let paused = clock.label.filter(\.isNumber)
        XCTAssertFalse(paused.isEmpty)
        if switching {
            tap(element(app, "activeTraining.minimize"), in: app)
            tap(element(app, "settings.language.en"), in: app)
            XCTAssertTrue(app.navigationBars["Language"].waitForExistence(timeout: 6))
            tap(element(app, "minimizedTraining.resume"), in: app)
            XCTAssertTrue(timer.waitForExistence(timeout: 8))
            XCUIDevice.shared.press(.home)
            app.activate()
            XCTAssertEqual(timer.label, "Resume timer")
            XCTAssertEqual(element(app, "activeTrainingSetProgress").label, "Shot 1 of 7")
            checkOpenGuide(app, "en", "Shot 4 · 8 ball to the bottom left corner", "Low 48%, Medium · 2.2 m/s", pad: pad)
        }
        XCTAssertEqual(clock.label.filter(\.isNumber), paused)
        XCTAssertEqual(editor.value as? String, "1. 慢 slow")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "2/15")).firstMatch.exists)
        capture("lesson-score-" + captureID, app)
        if element(app, "activeTraining.end").exists && element(app, "activeTraining.end").isHittable {
            tap(element(app, "activeTraining.end"), in: app)
        } else {
            tap(element(app, "activeTraining.more"), in: app)
            let action = language == "en" ? "End training" : language == "zh-Hant" ? "結束訓練" : "结束训练"
            tap(app.buttons[action].firstMatch, in: app)
        }
        tap(app.alerts.buttons[end], in: app)
        let journal = app.textViews["trainingNote.editor"].firstMatch
        tap(journal, in: app)
        journal.typeText("session note")
        tap(element(app, "trainingNote.dismissKeyboard"), in: app)
        XCTAssertTrue(element(app, "trainingNote.complete").waitForExistence(timeout: 8))
        let skip = element(app, "trainingNote.skip")
        XCTAssertTrue(skip.isHittable)
        XCTAssertGreaterThanOrEqual(skip.frame.width, 44)
        XCTAssertGreaterThanOrEqual(skip.frame.height, 44)
        capture("lesson-note-" + captureID, app)
        tap(element(app, "trainingNote.complete"), in: app)
        let save = element(app, "trainingSummary.save")
        XCTAssertTrue(save.waitForExistence(timeout: 8))
        capture("lesson-summary-" + captureID, app)
        if pad {
            orientPad(app, landscape: true)
            XCTAssertTrue(save.isHittable)
            capture("lesson-summaryWide-" + captureID, app)
            orientPad(app, landscape: false)
        }
        let summaryNote = element(app, "trainingSummary.note")
        for _ in 0..<5 where !summaryNote.isHittable { app.swipeUp() }
        XCTAssertTrue(summaryNote.exists)
        capture("lesson-summaryNotes-" + captureID, app)
    }

    private func openLessonDetail(_ app: XCUIApplication, rows: XCUIElementQuery, pad: Bool,
                                  captureID: String) -> XCUIElement {
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 18))
        XCTAssertEqual(rows.count, 1)
        capture("lesson-history-" + captureID, app)
        tap(rows.firstMatch, in: app)
        XCTAssertTrue(element(app, "trainingDetail.sourceBreadcrumb").waitForExistence(timeout: 10))
        let time = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]{2}:[0-9]{2}–[0-9]{2}:[0-9]{2}")).firstMatch
        XCTAssertTrue(time.waitForExistence(timeout: 5))
        XCTAssertTrue(app.windows.firstMatch.frame.contains(time.frame))
        XCTAssertTrue(time.isHittable)
        capture("lesson-detail-" + captureID, app)
        if pad {
            orientPad(app, landscape: true)
            XCTAssertTrue(time.isHittable)
            XCTAssertTrue(app.windows.firstMatch.frame.contains(time.frame))
            capture("lesson-detailWide-" + captureID, app)
            orientPad(app, landscape: false)
        }
        let note = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "session note")).firstMatch
        for _ in 0..<5 where !note.isHittable { app.swipeUp() }
        capture("lesson-results-" + captureID, app)
        XCTAssertTrue(app.staticTexts["2/15"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["2/105"].firstMatch.exists)
        XCTAssertTrue(note.exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "慢 slow")).firstMatch.exists)
        return note
    }

    private func changeFirstScoredSet(_ app: XCUIApplication, pad: Bool, captureID: String) {
        tap(element(app, "trainingDetail.editData"), in: app)
        XCTAssertTrue(element(app, "dataEditorSave").waitForExistence(timeout: 8))
        capture("lesson-editor-" + captureID, app)
        if captureID == "en" || captureID.hasSuffix("-en") {
            assertRecordedDrill(app, language: "en", warmup: true)
            for phrase in ["Pocket the object ball from all five positions.", "To pass, make 3 successful shots"] {
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", phrase)).firstMatch.exists, phrase)
            }
        }
        if pad {
            orientPad(app, landscape: true)
            XCTAssertTrue(element(app, "dataEditorSave").isHittable)
            capture("lesson-editorWide-" + captureID, app)
            orientPad(app, landscape: false)
        }
        // Both drills have a first set. Select the only one with a score of 2.
        let field = app.textFields.matching(NSPredicate(format: "identifier == %@ AND value == %@", "editSetMade_1", "2")).firstMatch
        for _ in 0..<5 {
            if field.exists && field.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(field.isHittable)
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap()
        app.typeText(XCUIKeyboardKey.delete.rawValue)
        app.typeText("4")
        let changed = app.textFields.matching(NSPredicate(format: "identifier == %@ AND value == %@", "editSetMade_1", "4")).firstMatch
        XCTAssertTrue(changed.waitForExistence(timeout: 5))
        capture("lesson-change-" + captureID, app)
        tap(element(app, "dataEditorSave"), in: app)
        XCTAssertTrue(element(app, "trainingDetail.close").waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["4/15"].firstMatch.waitForExistence(timeout: 8))
    }

    private func checkLessonRecord(_ language: String, end: String, history: String, switching: Bool = false) {
        let initial = switching ? [] : ["-app.language.v1", language]
        let app = XCUIApplication.launchClean(
            extraArgs: fixture.filter { $0 != "-v50.inMemoryStore" } + initial,
            environment: ["CUEPHYS_LANGUAGE_TEST_STORE": UUID().uuidString])
        let pad = UIDevice.current.userInterfaceIdiom == .pad
        if pad { app.maximizeTrainingTestWindow(); orientPad(app, landscape: false) }
        defer { if pad { XCUIDevice.shared.orientation = .portrait } }
        openLessonSummary(app, language: language, end: end, switching: switching, pad: pad, captureID: language)
        let save = element(app, "trainingSummary.save")
        tap(save, in: app)
        let dismissed = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: save)
        wait(for: [dismissed], timeout: 15)
        app.terminate()
        app.launchArguments.removeAll { $0.hasPrefix("-v54.todayState=") || $0 == "-languagePilot.lesson" }
        app.launch()
        if pad { app.maximizeTrainingTestWindow() }
        tap(element(app, history), in: app)
        let rows = app.buttons.matching(identifier: "history.drill")
        let note = openLessonDetail(app, rows: rows, pad: pad, captureID: language)
        changeFirstScoredSet(app, pad: pad, captureID: language)
        app.terminate()
        app.launch()
        if pad { app.maximizeTrainingTestWindow() }
        tap(element(app, history), in: app)
        XCTAssertTrue(rows.firstMatch.waitForExistence(timeout: 15))
        XCTAssertEqual(rows.count, 1)
        tap(rows.firstMatch, in: app)
        XCTAssertTrue(element(app, "trainingDetail.sourceBreadcrumb").waitForExistence(timeout: 10))
        for _ in 0..<5 where !note.isHittable { app.swipeUp() }
        XCTAssertTrue(app.staticTexts["4/15"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["4/105"].firstMatch.exists)
        XCTAssertTrue(note.exists)
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "慢 slow")).firstMatch.exists)
        capture("lesson-reopened-" + language, app)
    }
}

extension CueLanguageUITests {
    func testBankLanguagesKeepObjectBallSequence() throws { try checkRailPractice(bank: true) }
    func testKickLanguagesKeepCueBallSequence() throws { try checkRailPractice(bank: false) }

    private func checkRailPractice(bank: Bool) throws {
        let page = bank ? "bank" : "kick"
        for (code, selected, cue, object, optional) in [
            ("zh-Hans", "已选", "母球", "目标球", "可选"),
            ("zh-Hant", "已選取", "母球", "目標球", "可省略"),
            ("en", "Selected", "Cue ball", "Object ball", "optional")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-freeLayout.ephemeral", "-forcePremium", "-app.language.v1", code,
                "-" + page + ".probe", bank ? "-bank.fixedSeed=31" : "-kick.fixedSeed",
                bank ? "-pro.route=bankPractice" : "-pro.route=kick", "-3dDrag.probe"
            ])
            defer { app.terminate() }
            let prefix = "language-" + page + "-" + code + "-"
            func ready(_ control: XCUIElement) {
                let found = XCTNSPredicateExpectation(
                    predicate: NSPredicate(format: "exists == true AND enabled == true AND hittable == true"),
                    object: control)
                XCTAssertEqual(XCTWaiter.wait(for: [found], timeout: 35), .completed, control.description)
            }
            func phase(_ name: String) throws -> [String: Any] {
                let state = element(app, page + ".probe")
                func read() throws -> [String: Any] {
                    let data = Data((state.value as? String ?? "").utf8)
                    return try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
                }
                if state.exists, let current = try? read(), current["phase"] as? String == name {
                    return current
                }
                let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    (try? read()["phase"] as? String) == name
                }, object: app)
                XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: 60), .completed, name)
                return try read()
            }
            let start = app.buttons[page + ".start"]
            ready(start)
            capture(prefix + "settings", app)
            let count = element(app, page + ".railCount.3")
            tap(count, in: app)
            XCTAssertEqual(count.value as? String, selected)
            for (setting, enabled) in [("railColors", true), ("playsStroke", false)] {
                let toggle = app.switches[page + "." + setting]
                for _ in 0..<4 where !toggle.isHittable { app.swipeUp() }
                ready(toggle)
                if (toggle.value as? String == "1") != enabled {
                    toggle.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5))
                        .withOffset(.init(dx: -25, dy: 0)).tap()
                }
                XCTAssertEqual(toggle.value as? String, enabled ? "1" : "0")
            }
            capture(prefix + "options", app)
            start.tap()
            // A three-second prompt can expire during sequential XCTest predicate waits.
            // Read the transient evidence first, once both the scene and prompt are visible.
            let table = element(app, "table.scene")
            let prompt = app.staticTexts[page + ".question"].firstMatch
            let deadline = ProcessInfo.processInfo.systemUptime + 8
            var inLandscape = false
            repeat {
                if table.exists {
                    let frame = table.frame
                    if frame.height > 0 && frame.width > frame.height && prompt.exists {
                        inLandscape = true
                        break
                    }
                }
                RunLoop.current.run(until: Date().addingTimeInterval(0.05))
            } while ProcessInfo.processInfo.systemUptime < deadline
            guard inLandscape else {
                capture(prefix + "missing-prompt", app)
                return XCTFail("Missing landscape question for " + prefix)
            }
            // AX adopts the final frame before the window finishes rotating onscreen.
            // Let the system animation finish within the original three-second lifetime.
            RunLoop.current.run(until: Date().addingTimeInterval(0.75))
            XCTAssertTrue(prompt.exists, prefix)
            try assertNoticeClearsBalls(app, id: page + ".question", name: prefix + "rails")
            capture(prefix + "rails", app)
            let initial = try phase("aiming")
            let id = try XCTUnwrap(initial["question"] as? String)
            XCTAssertFalse(id.isEmpty)
            let segments = try XCTUnwrap(initial["segments"] as? [Int])
            XCTAssertEqual(segments.count, 3)
            let sequence = element(app, page + ".railSequence")
            XCTAssertTrue(sequence.waitForExistence(timeout: 8))
            XCTAssertTrue(sequence.label.hasPrefix(bank ? object : cue), sequence.label)
            XCTAssertEqual(sequence.label.contains(optional), !bank, sequence.label)
            let strike = app.buttons[page + ".strike"]
            ready(strike)
            strike.tap()
            let answer = try phase("result")
            XCTAssertEqual(answer["attempts"] as? Int, 1)
            try assertNoticeClearsBalls(app, id: page + ".result", name: prefix + "result")
            capture(prefix + "result", app)
            let retry = app.buttons[page + ".retry"]
            ready(retry)
            retry.tap()
            let again = try phase("aiming")
            XCTAssertEqual(again["question"] as? String, id)
            XCTAssertEqual(again["segments"] as? [Int], segments)
            ready(strike)
            strike.tap()
            let retried = try phase("result")
            XCTAssertEqual(retried["attempts"] as? Int, 1)
            XCTAssertEqual(retried["successes"] as? Int, answer["successes"] as? Int)
        }
    }
}

extension CueLanguageUITests {
    func testPhotoLayoutLanguagesKeepSaveAndCancel() {
        for (code, choose, use, save, name, cancel) in [
            ("zh-Hans", "选择一张球桌照片", "使用球形", "保存为自定义球形", "球形名称", "取消"),
            ("zh-Hant", "選一張球檯照片", "使用球形", "儲存為自訂球形", "球形名稱", "取消"),
            ("en", "Choose a photo of the table", "Use layout", "Save as a custom layout", "Layout name", "Cancel")
        ] {
            for confirm in [false, true] {
                let args = ["-forcePremium", "-v50.inMemoryStore", "-freeLayout.ephemeral", "-app.language.v1", code]
                let app = XCUIApplication.launchClean(extraArgs: args + (confirm ? ["-extract.confirmDemo"] : []))
                defer { app.terminate() }
                tap(element(app, code == "en" ? "Practice" : code == "zh-Hant" ? "練習" : "练习"), in: app)
                tap(app.buttons["angleHomeTab_走位"], in: app)
                // The English position-play grid can have one tall card per row.
                // Scroll that pane, not the whole app or the category sidebar.
                let grid = app.scrollViews.allElementsBoundByIndex
                    .filter { $0.exists }.max { $0.frame.width < $1.frame.width }
                guard let grid else { return XCTFail("Practice grid missing") }
                let photo = app.buttons["拍照建球形"].firstMatch
                for _ in 0..<12 {
                    if photo.exists && photo.isHittable { break }
                    grid.swipeUp()
                }
                guard photo.exists && photo.isHittable else {
                    capture("language-photo-unreachable-" + code, app)
                    return XCTFail("Photo card unreachable in the position-play grid")
                }
                photo.tap()
                let prefix = "language-photo-" + code + "-"
                func returnToPositionPlay() {
                    let title = code == "en" ? "Photo layout" : code == "zh-Hant" ? "照片建球形" : "拍照建球形"
                    let bar = app.navigationBars[title]
                    let back = bar.buttons.firstMatch
                    XCTAssertTrue(back.waitForExistence(timeout: 8))
                    XCTAssertEqual(back.label, code == "en" ? "Back" : "返回")
                    assertLanguageHitTarget(back.frame, title)
                    XCTAssertTrue(back.isHittable)
                    back.tap()
                    XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
                    XCTAssertTrue(app.buttons["angleHomeTab_走位"].waitForExistence(timeout: 8))
                    XCTAssertTrue(photo.waitForExistence(timeout: 8))
                    XCTAssertTrue(photo.isHittable)
                }
                if !confirm {
                    XCTAssertTrue(app.staticTexts[choose].waitForExistence(timeout: 15))
                    capture(prefix + "choose", app)
                    returnToPositionPlay()
                    continue
                }
                XCTAssertTrue(element(app, "table.scene").waitForExistence(timeout: 30))
                let menu = app.buttons[use].firstMatch
                XCTAssertTrue(menu.waitForExistence(timeout: 8))
                let remark = app.buttons["extraction.remark"].firstMatch
                for control in [menu, remark] {
                    XCTAssertTrue(control.isHittable)
                    XCTAssertGreaterThanOrEqual(control.frame.height, 44)
                    XCTAssertTrue(app.frame.contains(control.frame))
                }
                XCTAssertFalse(menu.frame.intersects(remark.frame))
                capture(prefix + "review", app)
                menu.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.85)).tap()
                XCTAssertTrue(app.buttons[save].firstMatch.waitForExistence(timeout: 6))
                capture(prefix + "menu", app)
                tap(app.buttons[save].firstMatch, in: app)
                let alert = app.alerts.firstMatch
                XCTAssertTrue(alert.waitForExistence(timeout: 5))
                XCTAssertEqual(alert.textFields.firstMatch.placeholderValue, name)
                capture(prefix + "name", app)
                alert.buttons[cancel].tap()
                XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
                XCTAssertTrue(menu.isEnabled)

                // No Photos access. The existing two-ball demo must support
                // returning to the real marking stage and undoing one removal.
                tap(remark, in: app)
                let cue = app.buttons["extraction.markSlot.cueBall"].firstMatch
                let three = app.buttons["extraction.markSlot._3"].firstMatch
                let ball = code == "en" ? "3 ball" : (code == "zh-Hant" ? "3 號球" : "3号球")
                let undo = code == "en" ? "Undo" : (code == "zh-Hant" ? "復原" : "撤销")
                let count = code == "en" ? "Marked 2" : (code == "zh-Hant" ? "已標 2 顆" : "已标 2 颗")
                XCTAssertTrue(cue.waitForExistence(timeout: 8))
                XCTAssertEqual(cue.label, code == "en" ? "Cue ball" : "母球")
                XCTAssertEqual(three.label, ball)
                XCTAssertTrue(app.staticTexts[count].exists)
                tap(three, in: app)
                XCTAssertTrue(three.isSelected)
                let remove = app.buttons["extraction.removeMark._3"].firstMatch
                XCTAssertTrue(remove.waitForExistence(timeout: 5))
                XCTAssertEqual(remove.label, code == "en" ? "Remove" : "移除")
                XCTAssertEqual(remove.value as? String, ball)
                capture(prefix + "mark", app)
                tap(remove, in: app)
                XCTAssertTrue(remove.waitForNonExistence(timeout: 5))
                let one = code == "en" ? "Marked 1" : (code == "zh-Hant" ? "已標 1 顆" : "已标 1 颗")
                XCTAssertTrue(app.staticTexts[one].exists)
                tap(app.buttons[undo].firstMatch, in: app)
                XCTAssertTrue(remove.waitForExistence(timeout: 5))
                XCTAssertTrue(app.staticTexts[count].exists)
                tap(app.buttons[code == "en" ? "Next" : "下一步"].firstMatch, in: app)
                XCTAssertTrue(menu.waitForExistence(timeout: 8))
                XCTAssertTrue(element(app, "table.scene").waitForExistence(timeout: 8))
                returnToPositionPlay()
            }
        }
    }
}

extension XCTestCase {
    /// Subtracting screen coordinates can yield 43.999999999999886 pt for
    /// a 132 px button. Allow only rounding of the two edges, never a pixel.
    func assertLanguageHitTarget(_ frame: CGRect, _ name: String,
                                 file: StaticString = #filePath, line: UInt = #line) {
        let xError = max(abs(frame.minX), abs(frame.maxX)).ulp * 2
        let yError = max(abs(frame.minY), abs(frame.maxY)).ulp * 2
        XCTAssertGreaterThanOrEqual(frame.width, 44 - xError, "\(name) \(frame)", file: file, line: line)
        XCTAssertGreaterThanOrEqual(frame.height, 44 - yError, "\(name) \(frame)", file: file, line: line)
    }

    /// Compare the rendered text and projected balls in window points during the same notice.
    @MainActor
    func assertNoticeClearsBalls(_ app: XCUIApplication, id: String, name: String,
                                 expectedBallKeys: [String]? = nil, isButton: Bool = false) throws {
        let label = try (isButton ? app.buttons : app.staticTexts)[id].firstMatch.snapshot()
        let element = app.descendants(matching: .any).matching(identifier: "table.scene").firstMatch
        let scene = try element.snapshot()
        // Snapshot values can truncate the 3D projection JSON. Use the full AX value.
        let raw = try XCTUnwrap(element.value as? String)
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any])
        let balls = try XCTUnwrap(json["balls"] as? [[String: Any]])
        let text = label.frame
        XCTAssertFalse(text.isEmpty)
        XCTAssertFalse(scene.frame.isEmpty)
        if let expectedBallKeys {
            XCTAssertEqual(balls.count, expectedBallKeys.count)
            XCTAssertEqual(balls.compactMap { $0["key"] as? String }.sorted(), expectedBallKeys.sorted())
        } else {
            XCTAssertGreaterThanOrEqual(balls.count, 2)
        }
        var gaps = [(String, CGFloat)]()
        var observations = ["text \(text) scene \(scene.frame) probeBytes \(raw.utf8.count)"]
        if id.hasPrefix("kBall.") {
            let geometry = app.descendants(matching: .any).matching(identifier: "kBall.noticeGeometry").firstMatch
            if geometry.exists, let value = geometry.value as? String { observations.append(value) }
        }
        for ball in balls {
            let pos = try XCTUnwrap(ball["screen"] as? [Double])
            let diameter = CGFloat(try XCTUnwrap(ball["diameter"] as? Double))
            XCTAssertGreaterThan(diameter, 0)
            guard pos.count >= 2 else { return XCTFail("Missing screen coordinates") }
            let x = scene.frame.minX + CGFloat(pos[0])
            let y = scene.frame.minY + CGFloat(pos[1])
            let dx = max(0, text.minX - x, x - text.maxX)
            let dy = max(0, text.minY - y, y - text.maxY)
            let gap = hypot(dx, dy) - diameter / 2
            let key = try XCTUnwrap(ball["key"] as? String)
            observations.append("\(key) at \(x),\(y) diameter \(diameter) gap \(gap)")
            gaps.append((key, gap))
        }
        let item = XCTAttachment(string: observations.joined(separator: "\n"))
        item.name = name + "-clearance"
        item.lifetime = .keepAlways
        add(item)
        // Preserve all projected positions before a stop-on-first-failure assertion.
        if gaps.contains(where: { $0.1 < 3 }) {
            let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            let tree = XCTAttachment(string: app.debugDescription)
            image.name = name + "-overlap"
            tree.name = name + "-overlap-tree"
            for attachment in [image, tree] {
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
        for (key, gap) in gaps {
            XCTAssertGreaterThanOrEqual(gap, 3, "\(name) \(key) \(text)")
        }
    }
}

extension XCTestCase {
    /// A row partially hidden by the tab bar can already report isHittable.
    func revealHistoryCard(_ row: XCUIElement, in app: XCUIApplication) throws {
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        let scroll = app.scrollViews.containing(.staticText, identifier: "history.dayReady").firstMatch
        let bounds = try scroll.snapshot().frame
        let bar = app.tabBars.firstMatch
        let bottom = bar.exists ? min(bounds.maxY, bar.frame.minY) : bounds.maxY
        for _ in 0..<3 {
            if row.frame.maxY <= bottom { break }
            scroll.swipeUp()
        }
        let frame = try row.snapshot().frame
        XCTAssertFalse(frame.isEmpty)
        XCTAssertGreaterThanOrEqual(frame.minY, bounds.minY)
        XCTAssertLessThanOrEqual(frame.maxY, bottom)
        XCTAssertTrue(row.isHittable)
    }
}

extension CueLanguageUITests {
    func testDailyRulesSimplified() throws { try checkDailyRules("zh-Hans") }
    func testDailyRulesTraditional() throws { try checkDailyRules("zh-Hant") }
    func testDailyRulesEnglish() throws { try checkDailyRules("en") }

    /// The fixture supplies an opening decision or a board only. In the two
    /// nine-ball cases, the actual strike and ruling must produce the result.
    private func checkDailyRules(_ code: String) throws {
        func word(_ hans: String, _ hant: String, _ en: String) -> String {
            code == "en" ? en : (code == "zh-Hant" ? hant : hans)
        }
        XCUIDevice.shared.orientation = .landscapeRight
        defer { XCUIDevice.shared.orientation = .portrait }
        for scenario in ["weakBreak", "scratch", "lastBall"] {
            let game = scenario == "weakBreak" ? "chineseEightBall" : "nineBall"
            let app = XCUIApplication.launchClean(extraArgs: [
                "-forcePremium", "-v50.inMemoryStore", "-v53.authenticatedProfileFixture",
                "-app.language.v1", code, "-deeplink.dailyClearance", "-dailyClearance.resetState",
                "-dailyClearance.preferredGame.v1", game, "-dailyClearance.fixture=" + scenario, "-dailyLayout.probe"
            ] + (scenario == "lastBall" ? ["-3dDrag.probe"] : []))
            defer { app.terminate() }
            let state = element(app, "dailyClearance.landscape")
            let probe = element(app, "dailyLayout.controlsProbe")
            XCTAssertTrue(state.waitForExistence(timeout: 25))
            XCTAssertEqual(state.label, word("每日清台状态", "每日清檯狀態", "Daily Runout status"))
            XCTAssertTrue(probe.waitForExistence(timeout: 10))
            func checkState(_ fields: [String], timeout: TimeInterval = 12) {
                let expected = fields + ["game=" + game]
                let settled = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                    guard let raw = probe.value as? String else { return false }
                    let tokens = Set(raw.split(separator: " ").map(String.init))
                    return tokens.isSuperset(of: expected)
                }, object: nil)
                XCTAssertEqual(XCTWaiter.wait(for: [settled], timeout: timeout), .completed,
                               "\(scenario) \(expected) \(String(describing: probe.value))")
            }
            func action(_ suffix: String, _ title: String) -> XCUIElement {
                let buttons = app.buttons.matching(identifier: "dailyClearance." + suffix)
                let button = buttons.firstMatch
                let enabled = XCTNSPredicateExpectation(
                    predicate: NSPredicate(format: "exists == true AND enabled == true AND label == %@", title),
                    object: button)
                XCTAssertEqual(XCTWaiter.wait(for: [enabled], timeout: 20), .completed, suffix)
                XCTAssertEqual(buttons.count, 1)
                XCTAssertTrue(button.isHittable)
                XCTAssertTrue(app.windows.firstMatch.frame.contains(button.frame))
                return button
            }
            let again = word("重新开球", "重新開球", "Break again")
            let keep = word("继续击球", "繼續擊球", "Keep playing")
            let shoot = word("击球", "擊球", "Shoot")
            let prefix = "language-daily-" + scenario + "-" + code
            if scenario == "weakBreak" {
                checkState(["phase=playing", "breakChoiceCount=3", "dailyShotCount=0"])
                let accept = action("ruleChoice.acceptBallInHand", keep)
                let repeatBreak = action("ruleChoice.rerack", again)
                XCTAssertFalse(accept.frame.intersects(repeatBreak.frame))
                capture(prefix + "-decision", app)
                accept.tap()
                checkState(["phase=playing", "cuePlacement=anywhere", "breakChoiceCount=0", "dailyShotCount=0"])
                XCTAssertFalse(accept.exists)
                capture(prefix + "-accepted", app)
                continue
            }
            checkState(["phase=playing", "dailyShotCount=0"])
            let strike = action("strike", shoot)
            capture(prefix + "-before", app)
            strike.tap()
            if scenario == "scratch" {
                checkState(["phase=playing", "dailyShotCount=1", "cuePlacement=anywhere"], timeout: 60)
                let foul = word("1 次犯规", "犯規 1 次", "Fouls 1")
                XCTAssertTrue((state.value as? String)?.contains(foul) == true)
                _ = action("strike", shoot)
                let noticeID = "dailyClearance.notice"
                let expected = word("犯规：白球落袋。本次上手结束，自由球", "犯規（母球落袋）。這次上手結束，自由球",
                                    "Foul (Scratch). Visit over · Ball in hand")
                let notice = try app.staticTexts[noticeID].firstMatch.snapshot()
                XCTAssertEqual(notice.label, expected)
                capture(prefix + "-returned", app)
                XCTAssertFalse(app.images[noticeID].exists)
                let rack = app.buttons["break.entry"].firstMatch
                XCTAssertEqual(rack.label, word("开球", "開球", "Break"))
                rack.tap()
                let cancel = action("confirmBreak", keep)
                _ = action("rerackAfterBreak", again)
                capture(prefix + "-confirmation", app)
                cancel.tap()
                XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
                checkState(["phase=playing", "dailyShotCount=1"])
                XCTAssertTrue((state.value as? String)?.contains(foul) == true)
                rack.tap()
                action("rerackAfterBreak", again).tap()
            } else {
                checkState(["phase=none", "dailyShotCount=1"], timeout: 60)
                let replay = action("replay", word("再来一局", "再打一局", "Play another rack"))
                XCTAssertFalse(app.buttons["dailyClearance.rerack"].exists)
                XCTAssertTrue((state.value as? String)?.contains(word("0 次犯规", "犯規 0 次", "Fouls 0")) == true)
                capture(prefix + "-completed", app)
                // This fixed 9-ball finish leaves just the cue ball on the table.
                let notice = app.staticTexts["dailyClearance.notice"].firstMatch
                let card = element(app, "dailyClearance.confirmation")
                XCTAssertTrue(notice.waitForExistence(timeout: 5))
                XCTAssertTrue(card.waitForExistence(timeout: 5))
                XCTAssertTrue(notice.label.contains(word("9 球清台", "九號球清檯", "9-Ball runout")), notice.label)
                XCTAssertLessThanOrEqual(notice.frame.maxY + 3, card.frame.minY)
                try assertNoticeClearsBalls(app, id: "dailyClearance.notice", name: prefix + "-completed",
                                            expectedBallKeys: ["cueBall"])
                replay.tap()
            }
            checkState(["phase=manualRacked", "dailyShotCount=0", "breakChoiceCount=0"])
            XCTAssertFalse(app.buttons["dailyClearance.replay"].exists)
            capture(prefix + "-newRack", app)
        }
    }
}

extension CueLanguageUITests {
    func testSidespinGalleryEnglishAtLargeSize() {
        verifySidespinGallery("en", captions: [
            "Layout 1 · From each cue ball position, compare left and right sidespin on cuts to the left side pocket.",
            "Layout 2 · Cut to the bottom left corner pocket. Compare cue ball paths with left and right sidespin on fuller and thinner hits."
        ])
    }

    func testSidespinGalleryTraditionalAtLargeSize() {
        verifySidespinGallery("zh-Hant", captions: [
            "球形 1 · 換幾個母球位置打左側中袋，比較左塞和右塞的效果。",
            "球形 2 · 用左塞和右塞打左下角袋，比較不同厚薄下的母球路線。"
        ])
    }

    private func verifySidespinGallery(_ code: String, captions: [String]) {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-forcePremium", "-deeplink.drillDetail=drill_c076",
            code == "zh-Hant" ? "-v54.forceLight" : "-v54.forceDark",
            "-app.language.v1", code, "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        defer { app.terminate() }
        let guide = app.buttons["drillDetail.guide"].firstMatch
        XCTAssertTrue(guide.waitForExistence(timeout: 15))
        // At accessibility sizes the two fixed actions stack above the safe area.
        // A sliver of the guide can report isHittable while its center is covered.
        let firstAction = app.buttons["addToTrainingButton"].firstMatch
        capture("language-sidespin-before-guide-" + code, app)
        reveal(guide, in: app, above: firstAction, bottomInset: 12)
        XCTAssertGreaterThanOrEqual(guide.frame.minY, app.navigationBars.firstMatch.frame.maxY)
        XCTAssertLessThanOrEqual(guide.frame.maxY, firstAction.frame.minY - 12)
        XCTAssertGreaterThanOrEqual(guide.frame.height, 44)
        capture("language-sidespin-guide-" + code, app)
        guide.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let picker = app.segmentedControls["tutorialFormationPicker"].firstMatch
        guard picker.waitForExistence(timeout: 10) else {
            capture("language-sidespin-picker-unavailable-" + code, app)
            return XCTFail("Missing formation picker after opening the guide")
        }
        let window = app.windows.firstMatch
        let bounds = window.frame
        let summary = app.staticTexts["tutorialSelectedFormation"].firstMatch
        let down = app.buttons["tutorialScrollBottomButton"].firstMatch
        for index in captions.indices {
            let selected = picker.buttons.element(boundBy: index)
            if !selected.isSelected { selected.tap() }
            XCTAssertTrue(selected.isSelected)
            let id = "tutorialPoster_drill_c076_manual0\(index + 1)_initial"
            let poster = app.buttons.matching(NSPredicate(format: "identifier IN %@",
                [id, "tutorialSection_开局与击球顺序"])).firstMatch
            XCTAssertTrue(poster.waitForExistence(timeout: 8))
            XCTAssertTrue(down.waitForExistence(timeout: 5))
            for _ in 0..<18 {
                let top = (summary.exists ? summary.frame.maxY : picker.frame.maxY) + 18
                let bottom = down.frame.maxY - 16
                let gap = poster.frame.midY - (top + bottom) / 2
                if abs(gap) < (bottom - top) * 0.28, poster.isHittable { break }
                let origin = window.coordinate(withNormalizedOffset: .zero).withOffset(
                    .init(dx: 24, dy: (gap > 0 ? bottom : top) - bounds.minY))
                let dy = min(abs(gap), (bottom - top) * 0.75)
                origin.press(forDuration: 0.08, thenDragTo: origin.withOffset(
                    .init(dx: 0, dy: gap > 0 ? -dy : dy)), withVelocity: .slow, thenHoldForDuration: 0.25)
            }
            XCTAssertTrue(poster.isHittable)
            poster.tap()
            let position = element(app, "tutorialMediaPosition")
            let dismiss = app.buttons["tutorialMediaClose"].firstMatch
            XCTAssertTrue(dismiss.waitForExistence(timeout: 8))
            XCTAssertEqual(position.label, "1 / 15")
            // The article underneath the full-screen viewer retains a second copy.
            let caption = app.staticTexts.matching(NSPredicate(
                format: "label == %@ AND NOT (identifier BEGINSWITH 'tutorialSection_')", captions[index])).firstMatch
            XCTAssertTrue(caption.waitForExistence(timeout: 5))
            XCTAssertTrue(caption.isHittable)
            XCTAssertTrue(bounds.contains(caption.frame))
            XCTAssertFalse(caption.frame.intersects(dismiss.frame))
            XCTAssertFalse(caption.frame.intersects(position.frame))
            capture("lesson-gallery-\(index + 1)-large-" + code, app)
            // The opening layout has no tip readout. Check both shots at the same position.
            for shot in 1...2 {
                app.swipeLeft()
                let key = "tutorialMediaParams_drill_c076_manual0\(index + 1)_s0\(shot)"
                let params = element(app, key)
                guard params.waitForExistence(timeout: 6) else {
                    capture("lesson-missing-readout-\(index + 1)-\(shot)-" + code, app)
                    return XCTFail("Missing full-screen readout \(key)")
                }
                let side = code == "en" ? (shot == 1 ? "Left " : "Right ") : (shot == 1 ? "左" : "右")
                let speed = index == 0 ? "1.5" : "2.0"
                let power = code == "en" ? "Soft" : "輕"
                XCTAssertEqual(position.label, "\(shot + 1) / 15")
                XCTAssertEqual(params.label, "\(side)50%, \(power) · \(speed) m/s")
                XCTAssertTrue(bounds.contains(params.frame))
                XCTAssertTrue(params.isHittable)
                XCTAssertFalse(params.frame.intersects(dismiss.frame))
                capture("lesson-sidespin-\(index + 1)-\(shot)-" + code, app)
            }
            dismiss.tap()
            XCTAssertTrue(dismiss.waitForNonExistence(timeout: 8))
        }
    }
}

extension CueLanguageUITests {
    func testHandbookRoundedTrainingRates() {
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(
            extraArgs: fixture + ["-app.language.v1", "zh-Hans", "-v54.forceLight"],
            environment: ["CUEPHYS_ACCOUNT_FIXTURE_ID": "rates-" + UUID().uuidString])
        defer { app.terminate() }

        enterFocusedDrill(app, id: "trainingHome.scheduleItem.plan_beginner.stage03.lesson01")
        tap(element(app, "activeTraining.timerToggle"), in: app)
        let first = app.buttons.matching(identifier: "setInputGrid")
            .matching(NSPredicate(format: "label BEGINSWITH %@", "杆1, 0/15")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        tapMadeCell(first, in: app)
        tap(app.buttons["setNumberKeyboard.4"], in: app)
        // Move focus without confirming a set, which would start a rest timer.
        tap(app.textViews["drillNote.editor"].firstMatch, in: app)
        tap(element(app, "drillNote.dismissKeyboard"), in: app)
        let finish = element(app, "activeTraining.end")
        if finish.exists && finish.isHittable {
            finish.tap()
        } else {
            tap(element(app, "activeTraining.more"), in: app)
            tap(app.buttons["结束训练"].firstMatch, in: app)
        }
        tap(app.alerts.buttons["结束"].firstMatch, in: app)
        tap(element(app, "trainingNote.dismissKeyboard"), in: app)
        tap(element(app, "trainingNote.skip"), in: app)

        let history = element(app, "trainingSummary.history")
        XCTAssertTrue(history.waitForExistence(timeout: 12))
        let text = app.staticTexts
        let overall = text["整体成功率"].firstMatch
        XCTAssertTrue(overall.waitForExistence(timeout: 8))
        capture("rates-summary", app)
        // The overall card renders the number and percent sign as separate labels.
        let unit = text["%"].firstMatch
        XCTAssertTrue(unit.exists)
        XCTAssertGreaterThan(unit.frame.minY, overall.frame.maxY)
        XCTAssertLessThan(unit.frame.maxY, text["训练明细"].firstMatch.frame.minY)
        let sign = unit.frame
        XCTAssertTrue(text.matching(NSPredicate(format: "label == %@", "3")).allElementsBoundByIndex.contains {
            let number = $0.frame
            return number.maxX <= sign.minX && (number.minY...number.maxY).contains(sign.midY)
        }, "整课 4/155 应显示 3%")
        let summaryScore = text["7 组 · 4/105"].firstMatch
        XCTAssertTrue(summaryScore.exists)
        XCTAssertTrue(text["5 组 · 0/50"].firstMatch.exists)
        XCTAssertTrue(text["4/15"].firstMatch.exists)
        let drillRate = text["4%"].firstMatch
        XCTAssertTrue(drillRate.exists)
        XCTAssertGreaterThan(drillRate.frame.minX, summaryScore.frame.maxX)
        XCTAssertLessThan(abs(drillRate.frame.midY - summaryScore.frame.midY), drillRate.frame.height,
                          "定杆 4/105 应显示 4%")

        tap(history, in: app)
        XCTAssertTrue(element(app, "history.dayReady").waitForExistence(timeout: 15))
        let records = app.buttons.matching(identifier: "history.drill")
        XCTAssertTrue(records.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(records.count, 1)
        tap(records.firstMatch, in: app)
        let close = element(app, "trainingDetail.close")
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        XCTAssertTrue(text["4/105"].firstMatch.waitForExistence(timeout: 8))
        capture("rates-history", app)
        XCTAssertTrue(text["0/50"].firstMatch.exists)
        let totalRate = text["3%"].firstMatch
        let heading = text["成功率"].firstMatch
        XCTAssertTrue(totalRate.exists && heading.exists)
        XCTAssertLessThanOrEqual(totalRate.frame.maxY, heading.frame.minY)
        XCTAssertTrue((heading.frame.minX...heading.frame.maxX).contains(totalRate.frame.midX))
        let detailScore = text["4/105"].firstMatch
        let detailRate = text["4%"].firstMatch
        XCTAssertTrue(detailRate.exists)
        XCTAssertTrue((detailScore.frame.minY...detailScore.frame.maxY).contains(detailRate.frame.midY))
        XCTAssertGreaterThan(detailRate.frame.minX, detailScore.frame.maxX)

        tap(close, in: app)
        XCTAssertTrue(records.firstMatch.waitForExistence(timeout: 8))
        tap(app.buttons["统计"].firstMatch, in: app)
        XCTAssertTrue(element(app, "statistics.ready").waitForExistence(timeout: 14))
        tap(element(app, "statistics.expandAll"), in: app)
        app.swipeUp()
        let category = app.buttons["statistics.category.fundamentals"].firstMatch
        XCTAssertTrue(category.waitForExistence(timeout: 8))
        capture("rates-statistics", app)
        XCTAssertTrue(category.label.contains("基础、12 组、4/155 球、3%"), category.label)
        XCTAssertTrue(text["定杆停点、4%、1 天 · 7 组 · 4/105球"].firstMatch.exists)
        XCTAssertTrue(text["半台直线球、0%、1 天 · 5 组 · 0/50球"].firstMatch.exists)
    }
}
