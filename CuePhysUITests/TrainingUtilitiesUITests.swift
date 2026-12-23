import StoreKitTest
import XCTest

final class TrainingUtilitiesUITests: XCTestCase {
    func testManualNotesReminderAndHelp() throws { try exercise(appearance: "Light") }
    func testManualNotesReminderAndHelpDark() throws { try exercise(appearance: "Dark") }

    private func exercise(appearance: String) throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-AppleLanguages", "(zh-Hans)", "-v50.inMemoryStore", "-appearanceMode", appearance.lowercased()]
        app.launch()
        let menu = app.buttons["trainingHome.moreMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 30))
        capture("home")
        menu.tap()
        XCTAssertFalse(app.buttons["好友"].exists)
        capture("menu")
        app.buttons["补记训练"].tap()
        XCTAssertTrue(app.navigationBars["补记训练"].waitForExistence(timeout: 5))
        let minutes = app.textFields["manualTraining.minutes"]
        minutes.tap(); minutes.typeText("45")
        app.buttons["manualTraining.dismissKeyboard"].tap()
        let content = app.textViews["manualTraining.content"]
        if content.exists { content.tap(); content.typeText("直线球与定杆练习") }
        else { let field = app.textFields["manualTraining.content"]; field.tap(); field.typeText("直线球与定杆练习") }
        app.buttons["manualTraining.dismissKeyboard"].tap()
        let note = app.textViews["manualTraining.note"]
        if note.exists { note.tap(); note.typeText("出杆放慢，注意击球后的停顿。") }
        else { let field = app.textFields["manualTraining.note"]; field.tap(); field.typeText("出杆放慢，注意击球后的停顿。") }
        XCTAssertTrue(app.buttons["manualTraining.save"].isHittable)
        capture("manual-keyboard")
        let dismissKeyboard = app.buttons["manualTraining.dismissKeyboard"]
        XCTAssertTrue(dismissKeyboard.waitForExistence(timeout: 5))
        dismissKeyboard.tap()
        capture("manual")
        app.buttons["manualTraining.save"].tap()
        XCTAssertTrue(menu.waitForExistence(timeout: 8))
        menu.tap(); app.buttons["训练心得"].tap()
        XCTAssertTrue(app.staticTexts["直线球与定杆练习"].waitForExistence(timeout: 8))
        capture("notes")
        app.staticTexts["直线球与定杆练习"].tap()
        XCTAssertTrue(app.buttons["trainingNotes.edit"].waitForExistence(timeout: 5))
        app.buttons["trainingNotes.edit"].tap()
        let editor = app.textViews["trainingNotes.editor"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        editor.tap(); editor.typeText("下次继续。")
        app.navigationBars.buttons["保存"].tap()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "下次继续。")).firstMatch.waitForExistence(timeout: 5))
        app.buttons["trainingNotes.record"].tap()
        XCTAssertTrue(app.buttons["编辑补记"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["补记训练"].exists)
        XCTAssertFalse(app.staticTexts["0%"].exists)
        capture("manual-detail")
        app.buttons["编辑补记"].tap()
        XCTAssertTrue(app.navigationBars["编辑补记"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.textFields["manualTraining.minutes"].value as? String, "45")
        app.navigationBars.buttons.firstMatch.tap()
        app.buttons["删除记录"].tap()
        app.buttons["删除"].tap()
        XCTAssertTrue(app.navigationBars["训练心得"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["直线球与定杆练习"].exists)
        app.navigationBars.buttons.firstMatch.tap()
        menu.tap(); app.buttons["训练提醒"].tap()
        XCTAssertTrue(app.navigationBars["训练提醒"].waitForExistence(timeout: 5))
        let toggle = app.switches["trainingReminder.enabled"]
        if toggle.value as? String == "0" {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        }
        capture("reminder-toggle")
        XCTAssertTrue(app.buttons["周一"].waitForExistence(timeout: 5))
        app.buttons["周二"].tap()
        capture("reminder")
        app.navigationBars.buttons.firstMatch.tap()
        menu.tap(); app.buttons["使用帮助"].tap()
        XCTAssertTrue(app.navigationBars["使用帮助"].waitForExistence(timeout: 5))
        app.buttons["练完后忘记记录怎么办？"].tap()
        capture("help")
    }

    func testJournalPagesLight() throws { try journalPages(appearance: "light") }
    func testJournalPagesDark() throws { try journalPages(appearance: "dark") }

    private func journalPages(appearance: String) throws {
        continueAfterFailure = false
        func waitUntilHittable(_ element: XCUIElement) {
            let ready = XCTNSPredicateExpectation(
                predicate: NSPredicate(format: "exists == true AND hittable == true AND enabled == true"),
                object: element)
            XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        }
        let app = XCUIApplication()
        app.launchArguments = ["-hasCompletedOnboarding", "YES", "-AppleLanguages", "(zh-Hans)", "-v50.inMemoryStore", "-appearanceMode", appearance, "-journal.fixture"]
        app.launch()
        let menu = app.buttons["trainingHome.moreMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 30))
        waitUntilHittable(menu)
        XCTAssertFalse(menu.frame.isEmpty)
        XCTAssertTrue(app.frame.contains(menu.frame))
        // Native runs returned {-1, -1} from tap() for this visible 44 pt control.
        menu.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let notes = app.buttons["训练心得"]
        waitUntilHittable(notes)
        notes.tap()
        let pages = app.buttons.matching(identifier: "trainingNotes.day")
        XCTAssertTrue(pages.firstMatch.waitForExistence(timeout: 10))
        XCTAssertEqual(pages.count, 2)
        XCTAssertFalse(app.staticTexts["空编号训练"].exists)
        capture("journal-list")
        pages.firstMatch.tap()
        let edit = app.buttons["trainingNotes.edit"]
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        capture("journal-detail")
        edit.tap()
        let note = app.textViews["trainingNotes.editor"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        note.tap(); note.typeText("未保存的修改")
        XCTAssertTrue(app.keyboards.firstMatch.exists)
        XCTAssertTrue(app.buttons["trainingNotes.save"].isHittable)
        capture("journal-keyboard")
        app.buttons["trainingNotes.dismissKeyboard"].tap()
        app.navigationBars.buttons["取消"].tap()
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "未保存的修改")).firstMatch.exists)
        edit.tap(); note.tap(); note.typeText("下次保持停顿。")
        app.buttons["trainingNotes.dismissKeyboard"].tap()
        let actionNote = app.textViews["trainingNotes.entry.0"]
        for _ in 0..<4 { if actionNote.isHittable { break }; app.swipeUp() }
        XCTAssertTrue(actionNote.isHittable)
        actionNote.tap(); actionNote.typeText("注意送杆。")
        app.buttons["trainingNotes.dismissKeyboard"].tap()
        capture("journal-edit")
        app.buttons["trainingNotes.save"].tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "注意送杆。")).firstMatch.exists)
        app.navigationBars.buttons.firstMatch.tap()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap(); search.typeText("重心")
        XCTAssertEqual(pages.count, 1)
        pages.firstMatch.tap()
        XCTAssertTrue(edit.waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["2次训练"].exists)
        capture("journal-day-multiple")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = "utilities-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

final class ManualTrainingLanguageUITests: XCTestCase {
    func testMixedNotesAndDurationInAllLanguages() throws {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        for (code, create, edit, save, hide, journal, failed, ok, game, minutes) in [
            ("zh-Hans", "补记训练", "编辑补记", "保存", "收起键盘", "训练心得", "未能保存", "知道了", "美式九球", "45 分钟"),
            ("zh-Hant", "補登訓練", "編輯補登紀錄", "儲存", "收起鍵盤", "訓練心得", "無法儲存", "知道了", "美式九號球", "45 分鐘"),
            ("en", "Manual entry", "Edit manual entry", "Save", "Hide keyboard", "Training notes",
             "Couldn’t save", "OK", "9-ball", "45 min")
        ] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-auth.deviceGuestID", UUID().uuidString,
                "-app.language.v1", code, "-forcePremium"
            ])
            defer { app.terminate() }
            func evidence(_ step: String) {
                let name = "language-manual-\(code)-\(step)"
                let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
                image.name = name
                image.lifetime = .keepAlways
                add(image)
                let tree = XCTAttachment(string: app.debugDescription)
                tree.name = name + "-tree"
                tree.lifetime = .keepAlways
                add(tree)
            }
            func node(_ id: String) -> XCUIElement {
                app.descendants(matching: .any).matching(identifier: id).firstMatch
            }
            func ready(_ element: XCUIElement) {
                let predicate = NSPredicate(format: "exists == true AND enabled == true AND hittable == true")
                let expected = XCTNSPredicateExpectation(predicate: predicate, object: element)
                XCTAssertEqual(XCTWaiter.wait(for: [expected], timeout: 15), .completed, element.debugDescription)
            }
            func reveal(_ element: XCUIElement, towardTop: Bool = false) {
                for _ in 0..<5 {
                    if element.exists && element.isHittable { break }
                    if towardTop { app.swipeDown() } else { app.swipeUp() }
                }
                ready(element)
            }
            func choose(_ title: String) {
                let menu = app.buttons["trainingHome.moreMenu"]
                ready(menu)
                menu.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
                let action = app.buttons[title].firstMatch
                ready(action)
                action.tap()
            }
            func dismissKeyboard() {
                let button = app.buttons["manualTraining.dismissKeyboard"]
                ready(button)
                XCTAssertEqual(button.label, hide)
                button.tap()
            }

            choose(create)
            let duration = app.textFields["manualTraining.minutes"]
            let content = node("manualTraining.content")
            let note = node("manualTraining.note")
            let write = app.buttons["manualTraining.save"]
            let title = "定杆 Test 09"
            let memo = "走位 Test 45"
            ready(duration)
            XCTAssertEqual(duration.label, code == "en" ? "Duration" : (code == "zh-Hant" ? "訓練時間" : "训练用时"))
            XCTAssertTrue((duration.placeholderValue ?? "").isEmpty)
            XCTAssertEqual(write.label, save)
            XCTAssertFalse(write.isEnabled)
            evidence("new")
            let picker = node("manualTraining.game")
            ready(picker)
            picker.tap()
            let nine = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", game)).firstMatch
            ready(nine)
            nine.tap()
            ready(duration)
            duration.tap()
            duration.typeText("0")
            dismissKeyboard()
            reveal(content)
            content.tap()
            content.typeText(title)
            dismissKeyboard()
            reveal(note)
            note.tap()
            note.typeText(memo)
            evidence("keyboard")
            dismissKeyboard()
            ready(write)
            write.tap()
            let alert = app.alerts.firstMatch
            XCTAssertTrue(alert.waitForExistence(timeout: 8))
            XCTAssertTrue(alert.staticTexts[failed].exists || alert.label == failed)
            XCTAssertTrue(alert.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "1–1440")).firstMatch.exists)
            evidence("invalid")
            alert.buttons[ok].tap()
            XCTAssertTrue(alert.waitForNonExistence(timeout: 5))
            reveal(note)
            XCTAssertEqual(note.value as? String, memo)
            reveal(content, towardTop: true)
            XCTAssertEqual(content.value as? String, title)
            reveal(duration, towardTop: true)
            XCTAssertEqual(duration.value as? String, "0")
            // The number pad can ignore Command-A. Select the lone right-aligned
            // digit and verify removal before typing, even when the caret moved.
            let digit = duration.coordinate(withNormalizedOffset: .init(dx: 1, dy: 0.5))
                .withOffset(CGVector(dx: -5, dy: 0))
            digit.doubleTap()
            duration.typeText(XCUIKeyboardKey.delete.rawValue)
            XCTAssertTrue((duration.value as? String ?? "").isEmpty, duration.debugDescription)
            duration.typeText("45")
            dismissKeyboard()
            XCTAssertEqual(duration.value as? String, "45")
            ready(write)
            write.tap()
            XCTAssertTrue(write.waitForNonExistence(timeout: 10))

            choose(journal)
            let day = app.buttons["trainingNotes.day"].firstMatch
            ready(day)
            evidence("journal")
            day.tap()
            let record = app.buttons["trainingNotes.record"].firstMatch
            XCTAssertTrue(record.waitForExistence(timeout: 8))
            reveal(record)
            let journalDate = app.staticTexts["trainingNotes.reportingDate"].firstMatch
            XCTAssertTrue(journalDate.waitForExistence(timeout: 5))
            let displayedDate = journalDate.label
            XCTAssertFalse(displayedDate.isEmpty)
            if code == "en" {
                XCTAssertNil(displayedDate.rangeOfCharacter(from: CharacterSet(charactersIn: "年月日")))
            }
            evidence("day")
            assertLanguageHitTarget(record.frame, record.label)
            record.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.15)).tap()
            // The journal also contains the session title. Verify the destination
            // and its loaded manual-entry state before reading the saved fields.
            let arrival = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            arrival.name = "manual-arrival-\(code)"
            arrival.lifetime = .keepAlways
            add(arrival)
            XCTAssertTrue(node("trainingDetail.close").waitForExistence(timeout: 10))
            let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == true AND label == %@", create),
                                                   object: node("trainingDetail.title"))
            XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 10), .completed)
            let editButton = app.buttons[edit].firstMatch
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts[minutes].exists)
            XCTAssertTrue(app.staticTexts[game].exists)
            XCTAssertTrue(app.staticTexts[memo].exists)
            let detailDate = app.staticTexts["trainingDetail.reportingDate"].firstMatch
            XCTAssertTrue(detailDate.waitForExistence(timeout: 5))
            XCTAssertEqual(detailDate.label, displayedDate)
            evidence("detail")
            reveal(editButton)
            editButton.tap()
            ready(duration)
            XCTAssertEqual(duration.value as? String, "45")
            reveal(content)
            XCTAssertEqual(content.value as? String, title)
            reveal(note)
            XCTAssertEqual(note.value as? String, memo)
            evidence("edit")
            let back = app.navigationBars[edit].buttons.firstMatch
            ready(back)
            XCTAssertEqual(back.label, code == "en" ? "Back" : "返回")
            back.tap()
            XCTAssertTrue(write.waitForNonExistence(timeout: 10))
            XCTAssertTrue(node("trainingDetail.close").waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts[memo].exists)
            reveal(editButton)
            editButton.tap()
            ready(duration)
            XCTAssertEqual(duration.value as? String, "45")
            reveal(note)
            XCTAssertEqual(note.value as? String, memo)
            ready(write)
            write.tap()
            XCTAssertTrue(write.waitForNonExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 8))
            XCTAssertTrue(app.staticTexts[minutes].exists)
            XCTAssertTrue(app.staticTexts[game].exists)
            XCTAssertTrue(app.staticTexts[memo].exists)
            XCTAssertTrue(detailDate.waitForExistence(timeout: 5))
            XCTAssertEqual(detailDate.label, displayedDate)
            evidence("resaved")
            let close = app.buttons["trainingDetail.close"].firstMatch
            ready(close)
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 10))
            ready(record)
            XCTAssertTrue(app.staticTexts[title].exists)
            XCTAssertTrue(app.staticTexts[memo].exists)
            evidence("returned")

            // Only the entry created above exists in this in-memory guest store.
            record.tap()
            XCTAssertTrue(close.waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts[title].waitForExistence(timeout: 8))
            let remove = app.buttons[code == "en" ? "Delete record" : code == "zh-Hant" ? "刪除紀錄" : "删除记录"].firstMatch
            reveal(remove)
            remove.tap()
            let confirm = app.buttons[code == "en" ? "Delete" : code == "zh-Hant" ? "刪除" : "删除"].firstMatch
            ready(confirm)
            confirm.tap()
            XCTAssertTrue(app.navigationBars[journal].waitForExistence(timeout: 10))
            let empty = code == "en" ? "No training notes yet" : code == "zh-Hant" ? "還沒有訓練心得" : "还没有训练心得"
            XCTAssertTrue(app.staticTexts[empty].waitForExistence(timeout: 8))
            XCTAssertFalse(day.exists || record.exists || close.exists)
            evidence("empty")
        }
    }
}

final class TrainingHelpLanguageUITests: XCTestCase {
    private struct Topic {
        let question: String
        let ending: String
        let link: String
        let destination: String
        init(_ question: String, _ ending: String, _ link: String, _ destination: String) {
            self.question = question
            self.ending = ending
            self.link = link
            self.destination = destination
        }
    }

    private struct Copy {
        let code: String
        let help: String
        let about: String
        let count: String
        let empty: String
        let guest: String
        let topics: [Topic]
    }

    private let copies = [
        Copy(code: "zh-Hans", help: "使用帮助", about: "关于与反馈", count: "2次训练",
             empty: "没有找到相关心得", guest: "游客记录只保存在本机。", topics: [
            Topic("怎样安排今天的训练？", "稍后通过训练胶囊继续。", "浏览训练计划", "训练计划"),
            Topic("练完后忘记记录怎么办？", "也不推进计划。", "补记训练", "补记训练"),
            Topic("在哪里回看训练心得？", "Pro 可查看全部历史。", "查看训练心得", "训练心得"),
            Topic("为什么没有收到训练提醒？", "可能影响提醒展示。", "设置训练提醒", "训练提醒"),
            Topic("换手机后如何恢复记录？", "收藏、计划和训练安排只保存在本机。", "打开数据管理", "数据管理")
        ]),
        Copy(code: "zh-Hant", help: "使用說明", about: "關於與意見回饋", count: "2 次訓練",
             empty: "找不到符合的心得", guest: "訪客紀錄只存在這部裝置。", topics: [
            Topic("今天的訓練要怎麼安排？", "點選訓練膠囊繼續。", "瀏覽訓練計畫", "訓練計畫"),
            Topic("練完忘了記錄怎麼辦？", "計畫進度也不會改變。", "補登訓練", "補登訓練"),
            Topic("在哪裡回顧訓練心得？", "Pro 可查看全部紀錄。", "查看訓練心得", "訓練心得"),
            Topic("為什麼沒收到訓練提醒？", "可能會影響提醒的顯示。", "設定訓練提醒", "訓練提醒"),
            Topic("換手機後要怎麼還原紀錄？", "收藏、計畫和訓練安排只存在原本的裝置。", "開啟資料管理", "資料管理")
        ]),
        Copy(code: "en", help: "Help", about: "About and feedback", count: "2 sessions",
             empty: "No matching notes", guest: "Guest records stay on this device.", topics: [
            Topic("How do I plan today’s training?", "to resume later.", "Browse training plans", "Training plans"),
            Topic("What if I forgot to log a session?", "or advance your plan.", "Manual entry", "Manual entry"),
            Topic("Where can I read my training notes?", "Pro shows your full history.", "View training notes", "Training notes"),
            Topic("Why didn’t I get a training reminder?", "when reminders appear.", "Set training reminders", "Training reminders"),
            Topic("How do I restore my records on a new phone?", "stay on the original device.", "Open Data Management", "Data Management")
        ])
    ]

    private func capture(_ app: XCUIApplication, _ name: String) {
        let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        image.name = "language-" + name
        image.lifetime = .keepAlways
        add(image)
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = "language-" + name + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    private func ready(_ node: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        let visible = NSPredicate(format: "exists == true AND hittable == true AND enabled == true")
        let gate = XCTNSPredicateExpectation(predicate: visible, object: node)
        XCTAssertEqual(XCTWaiter.wait(for: [gate], timeout: 10), .completed, node.debugDescription, file: file, line: line)
    }

    private func open(_ copy: Copy, _ item: String, flags: [String] = [], guestID: String = UUID().uuidString) -> XCUIApplication {
        continueAfterFailure = false
        XCUIDevice.shared.orientation = .portrait
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-auth.deviceGuestID", guestID, "-app.language.v1", copy.code
        ] + flags)
        let menu = app.buttons["trainingHome.moreMenu"].firstMatch
        ready(menu)
        menu.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.5)).tap()
        let row = app.buttons[item].firstMatch
        ready(row)
        row.tap()
        XCTAssertTrue(app.navigationBars[item].waitForExistence(timeout: 10))
        return app
    }

    private func reveal(_ app: XCUIApplication, _ node: XCUIElement) {
        for _ in 0..<7 {
            if node.exists && node.isHittable { return }
            app.swipeUp(velocity: .slow)
        }
        ready(node)
    }

    private func follow(_ topic: Topic, in app: XCUIApplication, name: String) {
        let row = app.descendants(matching: .any).matching(NSPredicate(
            format: "label == %@ AND (elementType == %d OR elementType == %d)",
            topic.question, XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.staticText.rawValue)).firstMatch
        reveal(app, row)
        app.openScheduleQuestion(topic.question)
        let text = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", topic.ending)).firstMatch
        reveal(app, text)
        XCTAssertFalse(text.label.contains("{app}"))
        let link = app.buttons[topic.link].firstMatch
        reveal(app, link)
        // On iOS 17 in compatibility mode the application reports 320 x 568,
        // while the navigation bar and rows use the offset main window.
        let window = app.windows.firstMatch.frame
        XCTAssertFalse(window.isEmpty)
        if link.frame.maxY > window.maxY {
            app.swipeUp(velocity: .slow)
            ready(link)
        }
        let top = app.navigationBars.firstMatch.frame.maxY
        let body = text.frame
        let action = link.frame
        capture(app, name)
        XCTAssertFalse(body.isEmpty)
        XCTAssertGreaterThanOrEqual(body.minY, top)
        XCTAssertTrue(window.contains(body), "Answer \(body) outside \(window)")
        XCTAssertTrue(window.contains(action), "Link \(action) outside \(window)")
        // CGRect adds origin and height to obtain maxY. Adjacent frames can differ
        // by one representable value at a shared edge on a 3x display.
        XCTAssertLessThanOrEqual(body.maxY, action.minY.nextUp)
        link.tap()
        XCTAssertTrue(app.navigationBars[topic.destination].waitForExistence(timeout: 10), topic.destination)
    }

    private func allTopics(_ copy: Copy) {
        let app = open(copy, copy.help)
        defer { app.terminate() }
        for (index, topic) in copy.topics.enumerated() {
            follow(topic, in: app, name: "help-\(index)-\(copy.code)")
            if index == 4 {
                let hint = app.staticTexts["settings.syncGuidance"].firstMatch
                XCTAssertTrue(hint.waitForExistence(timeout: 5))
                XCTAssertTrue(hint.label.hasPrefix(copy.guest))
                XCTAssertFalse(app.switches["settings.cloudSync"].exists)
            }
            capture(app, "help-target-\(index)-\(copy.code)")
            app.navigationBars[topic.destination].buttons.firstMatch.tap()
            XCTAssertTrue(app.navigationBars[copy.help].waitForExistence(timeout: 10))
            XCTAssertTrue(app.buttons[topic.link].firstMatch.waitForExistence(timeout: 5))
        }
        let about = app.buttons[copy.about].firstMatch
        reveal(app, about)
        about.tap()
        XCTAssertTrue(app.navigationBars[copy.about].waitForExistence(timeout: 8))
        app.navigationBars[copy.about].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars[copy.help].waitForExistence(timeout: 8))
    }

    func testHelpSimplified() { allTopics(copies[0]) }
    func testHelpTraditional() { allTopics(copies[1]) }
    func testHelpEnglish() { allTopics(copies[2]) }

    func testRestoreWithAccount() {
        for copy in copies {
            let app = open(copy, copy.help, flags: ["-v53.authenticatedProfileFixture", "-profile.fixtureBasics"])
            defer { app.terminate() }
            follow(copy.topics[4], in: app, name: "help-account-\(copy.code)")
            XCTAssertTrue(app.switches["settings.cloudSync"].firstMatch.waitForExistence(timeout: 8))
            XCTAssertFalse(app.staticTexts["settings.syncGuidance"].exists)
            capture(app, "help-sync-\(copy.code)")
        }
    }

    func testRestoreOffline() {
        let copy = copies[2]
        let app = open(copy, copy.help, flags: ["-v53.authenticatedProfileFixture", "-profile.fixtureOffline"])
        defer { app.terminate() }
        follow(copy.topics[4], in: app, name: "help-offline-en")
        let hint = app.staticTexts["settings.syncGuidance"].firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5))
        XCTAssertEqual(hint.label, "You’re offline. Connect to the internet and try again.")
        XCTAssertFalse(app.switches["settings.cloudSync"].exists)
        capture(app, "help-offline-data-en")
    }

    func testGuestSyncRestrictionFollowsTheRecordOwner() {
        for (copy, message) in zip(copies, [
            "这台设备上的游客记录仅保存在本机，以后登录也不会合并到账号。",
            "這部裝置上的訪客紀錄只會留在本機，日後登入也不會合併到帳號。",
            "These guest records stay on this device. They won’t merge into an account even if you sign in later."
        ]) {
            checkGuestRestriction(copy, message: message, ageRestricted: false)
        }
    }

    @MainActor
    func testCurrentAgeRestrictionDoesNotSuggestSignIn() throws {
        let catalog = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "Products", withExtension: "storekit"))
        let store = try SKTestSession(contentsOf: catalog)
        store.resetToDefaultState()
        defer { store.resetToDefaultState() }
        for (copy, message) in zip(copies, [
            "你可以继续本机训练。未满 14 周岁暂不开放登录、云同步和购买。",
            "你可以繼續在此裝置練習。未滿 14 歲無法登入、使用雲端同步或購買。",
            "You can still practice on this device. Sign-in, cloud sync, and purchases are unavailable to anyone under 14."
        ]) {
            checkGuestRestriction(copy, message: message, ageRestricted: true)
        }
    }

    private func checkGuestRestriction(_ copy: Copy, message: String, ageRestricted: Bool) {
        let guest = UUID().uuidString
        let owner = "guest:\(guest)"
        let flags = ageRestricted ? ["-ownerProfile.\(owner).birthDate", "2020-01-01"] : ["-localTrainingOnly.\(owner)", "YES"]
        let app = open(copy, copy.help, flags: flags, guestID: guest)
        defer { app.terminate() }
        let kind = ageRestricted ? "age" : "local"
        let topic = copy.topics[4]
        follow(Topic(topic.question, message, topic.link, topic.destination),
               in: app, name: "help-\(kind)-\(copy.code)")
        let hint = app.staticTexts["settings.syncGuidance"].firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 5))
        XCTAssertEqual(hint.label, message)
        XCTAssertFalse(app.switches["settings.cloudSync"].exists)
        capture(app, "sync-\(kind)-\(copy.code)")
        app.navigationBars[topic.destination].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars[copy.help].waitForExistence(timeout: 8))
        app.navigationBars[copy.help].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["trainingHome.moreMenu"].waitForExistence(timeout: 8))
        let profile = app.descendants(matching: .any).matching(identifier: copy.code == "en" ? "Profile" : "我的").firstMatch
        ready(profile)
        profile.tap()
        XCTAssertTrue(app.buttons["profile.login"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts[message].firstMatch.waitForExistence(timeout: 8))
        capture(app, "profile-\(kind)-\(copy.code)")
        let entry = app.buttons["profile.login"].firstMatch
        let en = copy.code == "en"
        let hant = copy.code == "zh-Hant"
        guard ageRestricted else {
            XCTAssertEqual(entry.label, en ? "Guest mode, Sign in" : (hant ? "訪客模式, 點一下登入" : "游客模式, 点击登录"))
            entry.tap()
            ready(app.buttons["login.apple"].firstMatch)
            capture(app, "login-local-\(copy.code)")
            return
        }
        XCTAssertEqual(entry.label, en ? "Guest mode, View restrictions" : (hant ? "訪客模式, 查看功能限制" : "游客模式, 查看功能限制"))
        let promo = app.buttons["profile.proPromotion"].firstMatch
        XCTAssertTrue(promo.label.contains(en ? "Pro benefits" : (hant ? "Pro 權益" : "Pro 权益")))
        XCTAssertTrue(app.buttons["profile.subscription"].firstMatch.label.contains(en ? "Learn more" : (hant ? "瞭解更多" : "了解更多")))
        func checkExplanation(_ name: String) {
            let resume = app.buttons["login.anonymous"].firstMatch
            XCTAssertTrue(resume.waitForExistence(timeout: 8))
            XCTAssertEqual(resume.label, en ? "Continue as guest" : (hant ? "繼續使用" : "继续使用"))
            XCTAssertFalse(app.buttons["login.apple"].exists)
            XCTAssertFalse(app.buttons["login.wechat"].exists)
            reveal(app, resume)
            let sheet = app.scrollViews.containing(.button, identifier: "login.anonymous").firstMatch
            XCTAssertTrue(sheet.staticTexts[message].firstMatch.exists)
            capture(app, name + "-" + copy.code)
        }
        entry.tap()
        checkExplanation("login-age")
        app.buttons["login.anonymous"].firstMatch.tap()
        ready(promo)
        promo.tap()
        let restore = app.buttons["subscription.restore"].firstMatch
        ready(restore)
        XCTAssertEqual(restore.label, en ? "Why can’t I restore purchases?" : (hant ? "為什麼無法恢復購買？" : "为什么无法恢复购买？"))
        let purchase = app.buttons["subscription.purchase"].firstMatch
        let reason = en ? "Why can’t I buy Pro?" : (hant ? "為什麼無法購買 Pro？" : "为什么无法购买 Pro？")
        let loaded = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", reason), object: purchase)
        XCTAssertEqual(XCTWaiter.wait(for: [loaded], timeout: 20), .completed)
        // The underlying profile also exposes this message while the sheet is open.
        let content = app.scrollViews["subscription.scroll"].firstMatch
        let notice = content.staticTexts[message].firstMatch
        let price = content.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "subscription.product.")).firstMatch
        XCTAssertTrue(price.waitForExistence(timeout: 8))
        XCTAssertTrue(notice.exists)
        XCTAssertGreaterThan(notice.frame.height, 0)
        XCTAssertGreaterThanOrEqual(notice.frame.minY.nextUp, restore.frame.maxY)
        XCTAssertLessThanOrEqual(notice.frame.maxY, price.frame.minY.nextUp)
        XCTAssertLessThanOrEqual(notice.frame.maxY, purchase.frame.minY.nextUp)
        capture(app, "pro-age-" + copy.code)
        // The guest action only presents the restriction sheet. Never start a transaction.
        restore.tap()
        checkExplanation("restore-age")
    }

    func testTrainingMenuNotesAndRemindersReturnToHome() {
        for copy in copies {
            for (index, scene) in [(2, "journal"), (3, "reminder")] {
                let title = copy.topics[index].destination
                let app = open(copy, title, flags: ["-forcePremium"])
                defer { app.terminate() }
                let bar = app.navigationBars[title]
                let back = bar.buttons.firstMatch
                ready(back)
                capture(app, "training-menu-" + scene + "-" + copy.code)
                XCTAssertEqual(back.label, copy.code == "en" ? "Back" : "返回")
                back.tap()
                XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
                ready(app.buttons["trainingHome.moreMenu"].firstMatch)
            }
        }
    }

    func testJournalSearchRetainsTheOtherSessionOnTheSameDay() {
        for copy in copies {
            let title = copy.topics[2].destination
            let app = open(copy, title, flags: ["-journal.fixture", "-forcePremium"])
            defer { app.terminate() }
            let search = app.searchFields.firstMatch
            let days = app.buttons.matching(identifier: "trainingNotes.day")
            XCTAssertTrue(days.firstMatch.waitForExistence(timeout: 8))
            if !search.isHittable { app.swipeDown() }
            ready(search)
            search.tap()
            search.typeText("ZZ999")
            XCTAssertTrue(app.staticTexts[copy.empty].firstMatch.waitForExistence(timeout: 5))
            XCTAssertEqual(days.count, 0)
            capture(app, "journal-no-match-\(copy.code)")
            search.buttons.firstMatch.tap()
            search.typeText("重心")
            let hit = days.firstMatch
            ready(hit)
            XCTAssertEqual(days.count, 1)
            capture(app, "journal-match-\(copy.code)")
            hit.tap()
            XCTAssertTrue(app.staticTexts[copy.count].firstMatch.waitForExistence(timeout: 8))
            XCTAssertEqual(app.buttons.matching(identifier: "trainingNotes.record").count, 2)
            let late = app.staticTexts["重心保持稳定，出杆比上次更顺了。"].firstMatch
            let early = app.staticTexts["先想好路线，再俯身出杆。"].firstMatch
            XCTAssertTrue(late.exists && early.exists)
            XCTAssertLessThan(late.frame.minY, early.frame.minY)
            capture(app, "journal-pair-\(copy.code)")
        }
    }
}
