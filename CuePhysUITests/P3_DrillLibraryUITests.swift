import XCTest

final class P3_DrillLibraryUITests: XCTestCase {

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication.launchClean()
        app.switchTab(.drillLibrary)
        sleep(3)
    }

    // MARK: - Visual & Layout

    func testV01_BallTypeChipsVisible() {
        let allChip = app.buttons.matching(NSPredicate(format: "label == '全部'")).firstMatch
        let chineseChip = app.buttons.matching(NSPredicate(format: "label == '中式台球'")).firstMatch
        let nineBallChip = app.buttons.matching(NSPredicate(format: "label == '9球'")).firstMatch
        XCTAssertTrue(allChip.waitForExistence(timeout: 5) || app.staticTexts["全部"].waitForExistence(timeout: 3),
                      "Ball type chip '全部' should be visible")
        XCTAssertTrue(chineseChip.waitForExistence(timeout: 3) || app.staticTexts["中式台球"].waitForExistence(timeout: 3),
                      "Ball type chip '中式台球' should be visible")
        XCTAssertTrue(nineBallChip.waitForExistence(timeout: 3) || app.staticTexts["9球"].waitForExistence(timeout: 3),
                      "Ball type chip '9球' should be visible")
    }

    func testV02_CategorySidebarVisible() {
        sleep(1)
        let sidebarAll = app.descendants(matching: .any)["sidebar_全部"]
        let allFound = sidebarAll.waitForExistence(timeout: 5) ||
                       app.buttons.matching(NSPredicate(format: "label == '全部'")).firstMatch.waitForExistence(timeout: 3) ||
                       app.staticTexts["全部"].firstMatch.waitForExistence(timeout: 3)
        XCTAssertTrue(allFound, "Sidebar '全部' should exist")

        // 侧栏标识来自 DrillCategory.nameZh（如「准度」「杆法」）。
        let sidebarCat = app.descendants(matching: .any)["sidebar_准度"]
        let categoryFound = sidebarCat.waitForExistence(timeout: 5) ||
                            app.descendants(matching: .any)["sidebar_杆法"].waitForExistence(timeout: 3) ||
                            app.descendants(matching: .any)["sidebar_走位"].waitForExistence(timeout: 3)
        XCTAssertTrue(categoryFound, "At least one sidebar category should exist")
    }

    func testV03_SearchBarVisible() {
        let searchField = app.textFields["搜索动作"]
        XCTAssertTrue(searchField.waitForExistence(timeout: 3), "Search bar should be visible")
    }

    func testV05_GridLayoutWithSectionHeaders() {
        let scrollViews = app.scrollViews
        XCTAssertTrue(scrollViews.count > 0, "Should have scroll views for grid content")
    }

    func testV17_DrillDetailNavigable() {
        let drillCard = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'drillCard_'")).firstMatch
        if drillCard.waitForExistence(timeout: 5) {
            drillCard.tap()
        } else {
            let cell = app.cells.firstMatch
            guard cell.waitForExistence(timeout: 5) else { return }
            cell.tap()
        }
        sleep(3)
        let detailLoaded = app.staticTexts["训练要点"].waitForExistence(timeout: 5) ||
                           app.buttons["关闭"].waitForExistence(timeout: 5) ||
                           app.buttons["解锁 Pro"].waitForExistence(timeout: 5) ||
                           app.staticTexts["点击此处输入备注"].waitForExistence(timeout: 5) ||
                           app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS 'heart' OR label CONTAINS 'Heart'")).firstMatch.waitForExistence(timeout: 5)
        XCTAssertTrue(detailLoaded, "Should navigate to drill detail")
    }

    // MARK: - Search

    func testSearchFilters() {
        let searchField = app.textFields["搜索动作"]
        guard searchField.waitForExistence(timeout: 3) else { return }
        searchField.tap()
        searchField.typeText("直线")
        sleep(1)

        let clearButton = app.buttons.matching(NSPredicate(format: "label CONTAINS 'xmark'")).firstMatch
        if clearButton.waitForExistence(timeout: 2) {
            clearButton.tap()
            sleep(1)
        }
    }

    func testSearchEmptyState() {
        let searchField = app.textFields["搜索动作"]
        guard searchField.waitForExistence(timeout: 3) else { return }
        searchField.tap()
        searchField.typeText("zzzzz")
        sleep(1)
        XCTAssertTrue(app.staticTexts["没有找到相关动作"].waitForExistence(timeout: 3),
                      "Empty state should show for no results")
    }

    // MARK: - Sidebar Filtering

    func testSidebarCategorySwitch() {
        let cueAction = app.buttons.matching(NSPredicate(format: "label == '杆法'")).firstMatch
        let cueText = app.staticTexts["杆法"].firstMatch
        if cueAction.waitForExistence(timeout: 3) {
            cueAction.tap()
        } else if cueText.waitForExistence(timeout: 3) {
            cueText.tap()
        }
        sleep(1)

        let allButton = app.buttons.matching(NSPredicate(format: "label == '全部'")).firstMatch
        let allText = app.staticTexts["全部"].firstMatch
        if allButton.waitForExistence(timeout: 3) {
            allButton.tap()
        } else if allText.waitForExistence(timeout: 3) {
            allText.tap()
        }
        sleep(1)
    }

    // MARK: - Favorites

    func testFavoriteToggle() {
        let drillCell = app.cells.firstMatch
        if drillCell.waitForExistence(timeout: 5) {
            drillCell.tap()
        } else {
            return
        }
        sleep(2)

        let heart = app.navigationBars.buttons.matching(NSPredicate(format: "label CONTAINS 'heart' OR label CONTAINS 'Heart'")).firstMatch
        guard heart.waitForExistence(timeout: 3) else { return }
        heart.tap()
        sleep(1)
        heart.tap()
        sleep(1)
    }

    // MARK: - Detail Page Elements

    func testDetailPageElements() {
        let drillCell = app.cells.firstMatch
        if drillCell.waitForExistence(timeout: 5) {
            drillCell.tap()
        } else {
            return
        }
        sleep(2)

        let actionRowOrBottom = app.staticTexts["要点"].waitForExistence(timeout: 3) ||
                                app.staticTexts["历史"].waitForExistence(timeout: 3) ||
                                app.buttons["关闭"].waitForExistence(timeout: 3) ||
                                app.buttons["解锁 Pro"].waitForExistence(timeout: 3)
        XCTAssertTrue(actionRowOrBottom, "Action icon row or bottom bar should be visible")
    }

    func testDetailNotesCard() {
        let drillCell = app.cells.firstMatch
        if drillCell.waitForExistence(timeout: 5) {
            drillCell.tap()
        } else {
            return
        }
        sleep(2)

        app.scrollDown(times: 1)
        sleep(1)
        let notesOrCoaching = app.staticTexts["点击此处输入备注"].waitForExistence(timeout: 3) ||
                              app.staticTexts["训练要点"].waitForExistence(timeout: 3) ||
                              app.buttons["关闭"].waitForExistence(timeout: 3)
        XCTAssertTrue(notesOrCoaching, "Notes card or coaching section should be visible after scroll")
    }

    /// 动作库：打开靠后的卡片再返回，应仍停在该卡附近（与训练货架记位同一口径）。
    func testLibraryScrollRestoredAfterClosingDrill() {
        let sidebar = app.buttons["sidebar_杆法"]
        XCTAssertTrue(sidebar.waitForExistence(timeout: 8), "侧栏应有杆法")
        sidebar.tap()
        // 侧栏筛选去抖 300ms + Q19.1 补滚 0.36s，等网格切到杆法再滑。
        sleep(1)

        let card = app.buttons["drillCard_drill_c073"]
        XCTAssertTrue(scrollUntilOnScreen(card), "应能滑到杆法卡片 c073")
        tapEvenIfOccluded(card)
        // 详情页 SceneKit 会拖垮整树 AX 查询，只等导航返回键。
        let back = app.navigationBars.buttons.firstMatch
        XCTAssertTrue(back.waitForExistence(timeout: 8), "应进入动作详情")
        back.tap()
        XCTAssertTrue(
            app.buttons["sidebar_杆法"].waitForExistence(timeout: 8),
            "应回到动作库"
        )
        let backCard = app.buttons["drillCard_drill_c073"]
        XCTAssertTrue(
            backCard.waitForExistence(timeout: 3) && isOnScreen(backCard),
            "返回后 c073 仍应在视口内，无需从顶部再滑"
        )
    }

    private func isOnScreen(_ element: XCUIElement) -> Bool {
        guard element.exists else { return false }
        let frame = element.frame
        let screen = app.frame
        return frame.width > 0
            && frame.maxY > 80
            && frame.minY < screen.height - 40
    }

    private func scrollUntilOnScreen(_ element: XCUIElement, maxSwipes: Int = 16) -> Bool {
        for _ in 0..<maxSwipes {
            if isOnScreen(element) { return true }
            app.windows.firstMatch.swipeUp()
        }
        return isOnScreen(element)
    }

    private func tapEvenIfOccluded(_ element: XCUIElement) {
        if element.isHittable {
            element.tap()
        } else {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        }
    }
}

#if targetEnvironment(simulator)
@MainActor
final class LibraryLanguageUITests: XCTestCase {
    private struct Copy {
        let language, tab, search, clear, empty, title: String
        let favorite, unfavorite, guide, goal: String
        let descriptionStart, criteriaStart, firstShot: String
        let add, suggestion, create, cancel: String

        static let simplified = Copy(
            language: "zh-Hans", tab: "动作库", search: "搜索动作", clear: "清除搜索", empty: "没有找到相关动作", title: "定杆停点",
            favorite: "收藏", unfavorite: "取消收藏", guide: "查看精讲", goal: "达标目标",
            descriptionStart: "把 8 号打进", criteriaStart: "七个距离中，每个距离连续 3 次", firstShot: "第一杆：8号球 · 左下角袋",
            add: "加入训练", suggestion: "从动作库 · 定杆停点", create: "创建并加入「定杆停点」", cancel: "取消")
        static let traditional = Copy(
            language: "zh-Hant", tab: "動作庫", search: "搜尋動作", clear: "清除搜尋", empty: "找不到相關動作", title: "定桿停點",
            favorite: "加入收藏", unfavorite: "移除收藏", guide: "查看詳解", goal: "達標條件",
            descriptionStart: "把 8 號球打進", criteriaStart: "七種距離都要各自連續成功 3 次", firstShot: "第 1 桿 · 8 號球進左下角袋",
            add: "加入練習", suggestion: "來自動作庫 · 定桿停點", create: "建立並加入「定桿停點」", cancel: "取消")
        static let english = Copy(
            language: "en", tab: "Drills", search: "Search drills", clear: "Clear search", empty: "No drills found", title: "Stop Shots",
            favorite: "Add to favorites", unfavorite: "Remove from favorites", guide: "View guide", goal: "Target",
            descriptionStart: "Send the 8 ball into", criteriaStart: "To pass, make 3 successful shots in a row at each of the seven distances.",
            firstShot: "Shot 1 · 8 ball to the bottom left corner", add: "Add to training", suggestion: "Drills · Stop Shots",
            create: "Create and add “Stop Shots”", cancel: "Cancel")
    }

    override func setUpWithError() throws { continueAfterFailure = false }

    func testClearSearchPreservesActiveFilters() {
        for copy in [Copy.english, .traditional, .simplified] {
            checkClearSearch(copy)
        }
    }

    private func checkClearSearch(_ copy: Copy) {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-syncRepair.loginSheet", "-forceNonPremium",
            "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", copy.language
        ])
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        let tab = app.descendants(matching: .any).matching(identifier: copy.tab).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        let intro = app.buttons["levelFilter_入门"]
        XCTAssertTrue(intro.waitForExistence(timeout: 12))
        intro.tap()
        XCTAssertTrue(intro.isSelected)
        let field = app.textFields["librarySearchField"]
        let all = app.buttons["levelFilter_全部"]
        let browse = copy.language == "en" ? "Browse all drills" :
            copy.language == "zh-Hant" ? "瀏覽全部動作" : "浏览全部动作"
        for filtered in [true, false] {
            if !filtered { all.tap() }
            let level = filtered ? intro : all
            let scene = filtered ? "filtered" : "all"
            let label = filtered ? copy.clear : browse
            XCTAssertTrue(level.isSelected)
            field.tap()
            field.typeText("77777\n")
            let empty = app.staticTexts.matching(NSPredicate(format: "label == %@", copy.empty)).firstMatch
            XCTAssertTrue(empty.waitForExistence(timeout: 10))
            XCTAssertTrue(level.isSelected)
            capture(app, scene + "-search", copy)
            // The search field's clear button can share the localized label.
            let actions = app.buttons.matching(identifier: "drillListEmptyState")
            XCTAssertEqual(actions.count, 2)
            let icon = actions.element(boundBy: 0)
            let action = actions.element(boundBy: 1)
            XCTAssertEqual(icon.label, label)
            XCTAssertEqual(action.label, label)
            XCTAssertGreaterThan(action.frame.minY, empty.frame.maxY)
            XCTAssertTrue(action.isHittable)
            assertLanguageHitTarget(action.frame, label)
            action.tap()
            XCTAssertTrue(app.buttons["drillCard_drill_c010"].waitForExistence(timeout: 12))
            XCTAssertTrue(level.isSelected)
            XCTAssertEqual(field.value as? String, copy.search)
            capture(app, scene + "-cleared", copy)
        }
    }

    func testEnglishSearchWithKeyboard() throws {
        try checkEnglishSearch(large: false)
    }

    func testEnglishSearchWithLargestText() throws {
        try checkEnglishSearch(large: true)
    }

    private func checkEnglishSearch(large: Bool) throws {
        let mode = large ? "largest" : "regular"
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-syncRepair.loginSheet", "-forceNonPremium",
            "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", "en",
            large ? "-v54.forceDark" : "-v54.forceLight",
            "-UIPreferredContentSizeCategoryName",
            large ? "UICTContentSizeCategoryAccessibilityXXXL" : "UICTContentSizeCategoryL"
        ])
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        let window = app.windows.firstMatch
        let field = app.textFields["librarySearchField"].firstMatch
        func visit(_ name: String) {
            let tab = app.buttons[name].firstMatch
            XCTAssertTrue(tab.waitForExistence(timeout: 10) && tab.isHittable)
            tab.tap()
            XCTAssertTrue(field.waitForExistence(timeout: 10) && field.isHittable)
        }
        visit("Drills")
        field.tap()
        field.typeText("77777")
        let hint = app.staticTexts.matching(NSPredicate(format: "label == %@", "Try another search or browse by category.")).firstMatch
        XCTAssertTrue(hint.waitForExistence(timeout: 10))
        capture(app, mode + "-empty", .english)
        // SwiftUI does not always propagate a scroll container's identifier on iOS 17.
        let actions = app.buttons.matching(NSPredicate(format: "label == %@", "Browse all drills"))
        XCTAssertEqual(actions.count, 2)
        let reset = actions.element(boundBy: 1)
        XCTAssertLessThanOrEqual(actions.element(boundBy: 0).frame.maxY, hint.frame.minY)
        let keyboard = app.keyboards.firstMatch
        let top = keyboard.exists ? keyboard.frame.minY : window.frame.maxY
        print("SEARCH-EMPTY", mode, window.frame, keyboard.exists, top, hint.frame, reset.frame)
        if !large && window.frame.width == 375 {
            XCTAssertGreaterThan(hint.frame.height, 25)
        }
        if keyboard.exists && !large {
            XCTAssertLessThanOrEqual(reset.frame.maxY, top)
            XCTAssertTrue(reset.isHittable)
        }
        if keyboard.exists && (!reset.isHittable || reset.frame.maxY > top) {
            field.typeText("\n")
            XCTAssertTrue(keyboard.waitForNonExistence(timeout: 5))
        }
        XCTAssertTrue(reset.isHittable)
        XCTAssertTrue(window.frame.contains(reset.frame))
        XCTAssertLessThanOrEqual(hint.frame.maxY, reset.frame.minY)
        reset.tap()
        let first = app.buttons["drillCard_drill_c012"].firstMatch
        let second = app.buttons["drillCard_drill_c009"].firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 8))
        if keyboard.exists { field.typeText("\n") }
        XCTAssertTrue(second.waitForExistence(timeout: 8))
        XCTAssertEqual(field.placeholderValue, Copy.english.search)
        // Depending on the OS, an empty field exposes either "" or its placeholder.
        let value = try XCTUnwrap(field.value as? String)
        XCTAssertTrue(value.isEmpty || value == Copy.english.search)
        XCTAssertFalse(app.buttons[Copy.english.clear].exists)
        print("SEARCH-CLEAR", mode, first.frame, second.frame)
        if large {
            XCTAssertGreaterThanOrEqual(second.frame.minY, first.frame.maxY)
        } else {
            XCTAssertEqual(first.frame.minY, second.frame.minY, accuracy: 1)
            XCTAssertLessThanOrEqual(first.frame.maxX, second.frame.minX)
        }
        capture(app, mode + "-restored", .english)

        visit("Practice")
        field.tap()
        // Replay the six-per-em separator emitted by the iPad Pinyin keyboard before commit.
        let marked = "ai\u{2006}m"
        field.typeText(marked)
        XCTAssertEqual(field.value as? String, marked)
        let match = app.buttons["瞄准原理"].firstMatch
        XCTAssertTrue(match.waitForExistence(timeout: 6))
        XCTAssertTrue(match.label.contains("How aiming works"))
        XCTAssertFalse(app.staticTexts["No matching practice"].exists)
        capture(app, mode + "-composition", .english)
        field.typeText("\n")
        XCTAssertTrue(match.isHittable)
        let clear = app.buttons["Clear search"].firstMatch
        XCTAssertTrue(clear.isHittable)
        clear.tap()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 5))
    }

    func testLargestFiltersEnglish() {
        checkLargestFilters(.english, game: "9-ball", rules: "Rules and play",
                            initial: "Filter by game and drill type", active: "Filters, 2 selected",
                            noMatches: "No matching drills", reset: "Clear filters")
    }

    func testLargestFiltersTraditional() {
        checkLargestFilters(.traditional, game: "9 號球", rules: "規則與流程",
                            initial: "篩選球種與動作類型", active: "篩選，已選 2 項",
                            noMatches: "沒有符合篩選條件的動作", reset: "清除篩選")
    }

    func testLargestFiltersSimplified() {
        checkLargestFilters(.simplified, game: "9球", rules: "规则流程",
                            initial: "筛选球种与动作类型", active: "筛选，已选 2 项",
                            noMatches: "没有符合筛选的动作", reset: "清除筛选")
    }

    private func checkLargestFilters(_ copy: Copy, game: String, rules: String, initial: String,
                                     active: String, noMatches: String, reset: String) {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-syncRepair.loginSheet", "-forceNonPremium",
            "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", copy.language,
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        let tab = app.descendants(matching: .any).matching(identifier: copy.tab).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        let intro = app.buttons["levelFilter_入门"]
        let filters = app.buttons["badgeFilterMenu"]
        XCTAssertTrue(intro.waitForExistence(timeout: 12))
        intro.tap()
        XCTAssertTrue(intro.isSelected)
        XCTAssertEqual(filters.label, initial)
        assertLanguageHitTarget(filters.frame, initial)
        filters.tap()
        let nine = app.buttons["ballTypeMenu_9球"]
        XCTAssertTrue(nine.waitForExistence(timeout: 8))
        let english = copy.language == "en"
        let traditional = copy.language == "zh-Hant"
        let popover = app.popovers.firstMatch
        func fullyVisible(_ item: XCUIElement) -> Bool {
            guard item.exists, popover.exists, item.isHittable else { return false }
            return popover.frame.contains(item.frame) && app.frame.contains(item.frame)
        }
        let gameHeader = popover.staticTexts[english ? "Game" : traditional ? "球種" : "球种"]
        capture(app, "game", copy)
        XCTAssertTrue(fullyVisible(gameHeader))
        XCTAssertTrue(fullyVisible(app.buttons["ballTypeMenu_全部"]))
        XCTAssertTrue(fullyVisible(nine))
        XCTAssertEqual(nine.label, game)
        XCTAssertTrue(nine.isHittable)
        nine.tap()
        XCTAssertTrue(nine.waitForNonExistence(timeout: 8))
        filters.tap()
        let option = app.buttons.matching(NSPredicate(format: "label == %@", rules)).firstMatch
        XCTAssertTrue(option.waitForExistence(timeout: 8))
        capture(app, "type", copy)
        let menu = popover.scrollViews.firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 5))
        let last = popover.buttons.matching(NSPredicate(format: "label == %@", reset)).firstMatch
        XCTAssertTrue(last.waitForExistence(timeout: 5))
        for _ in 0..<4 {
            if fullyVisible(last) { break }
            menu.swipeUp()
        }
        capture(app, "bottom", copy)
        XCTAssertTrue(fullyVisible(last))
        XCTAssertTrue(fullyVisible(option))
        assertLanguageHitTarget(option.frame, rules)
        option.tap()
        waitForLabel(filters, active)
        let title = app.staticTexts.matching(NSPredicate(format: "label == %@", noMatches)).firstMatch
        XCTAssertTrue(title.waitForExistence(timeout: 8))
        capture(app, "empty", copy)
        // Exercise the text action itself. An icon can share its accessible name.
        let actions = app.buttons.matching(NSPredicate(format: "label == %@", reset))
        let count = actions.count
        XCTAssertGreaterThan(count, 0)
        guard count > 0 else { return }
        let clear = actions.element(boundBy: count - 1)
        if !clear.isHittable { title.swipeUp() }
        capture(app, "reset", copy)
        XCTAssertTrue(clear.isHittable)
        assertLanguageHitTarget(clear.frame, reset)
        clear.tap()
        waitForLabel(filters, initial)
        XCTAssertTrue(app.buttons["levelFilter_全部"].isSelected)
        XCTAssertTrue(title.waitForNonExistence(timeout: 8))
        XCTAssertTrue(app.buttons["drillCard_drill_c001"].waitForExistence(timeout: 12))
        capture(app, "restored", copy)

        // The practice tab uses the same anchored menu and search bar.
        let practice = english ? "Practice" : traditional ? "練習" : "练习"
        app.descendants(matching: .any).matching(identifier: practice).firstMatch.tap()
        let topics = app.buttons["practiceTopicFilterMenu"]
        XCTAssertTrue(topics.waitForExistence(timeout: 8))
        topics.tap()
        let safety = app.buttons["practiceTopicMenu_防守"]
        XCTAssertTrue(safety.waitForExistence(timeout: 8))
        capture(app, "topic", copy)
        XCTAssertTrue(fullyVisible(popover.staticTexts[english ? "Topic" : traditional ? "主題" : "主题"]))
        for _ in 0..<4 {
            if fullyVisible(safety) { break }
            menu.swipeUp()
        }
        capture(app, "safety", copy)
        XCTAssertTrue(fullyVisible(safety))
        XCTAssertEqual(safety.label, english ? "Safety play" : "防守")
        safety.tap()
        waitForLabel(topics, english ? "Filter by topic, Safety play selected" :
                     traditional ? "篩選主題，已選取 防守" : "筛选主题，已选 防守")
        capture(app, "filtered", copy)
    }

    func testStopShotsSimplified() { checkStopShots(.simplified) }
    func testPublishedReferencesFindTheOriginalDrillCard() {
        for copy in [Copy.traditional, .english] {
            let app = XCUIApplication.launchClean(extraArgs: [
                "-v50.inMemoryStore", "-syncRepair.loginSheet", "-forceNonPremium",
                "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", copy.language
            ])
            defer { app.terminate() }
            XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
            let tab = app.descendants(matching: .any).matching(identifier: copy.tab).firstMatch
            XCTAssertTrue(tab.waitForExistence(timeout: 10))
            tab.tap()
            let field = app.textFields["librarySearchField"]
            XCTAssertTrue(field.waitForExistence(timeout: 12))
            // Legacy search terms must find the same ID while the card uses the selected language.
            let queries: [(term: String, id: String, title: String)] = copy.language == "en"
                ? [("Sending the Cue Ball Straight", "drill_c022", "Sending the Cue Ball Straight"),
                   ("Diagonal Shots", "drill_c023", "Diagonal Shots"),
                   ("Straight Cue-Ball Push", "drill_c022", "Sending the Cue Ball Straight")]
                : [("定桿距離階梯", "drill_c014", "定桿距離階梯"), ("直線推母球", "drill_c022", "直線推母球"),
                   ("底袋直線出桿", "drill_c009", "底袋直線出桿"), ("對角線控球", "drill_c023", "對角線控球"),
                   ("五分点", "drill_c023", "對角線控球")]
            for (index, query) in queries.enumerated() {
                if index != 0 { app.buttons[copy.clear].tap() }
                field.tap()
                field.typeText(query.term + "77")
                XCTAssertTrue(app.staticTexts[copy.empty].waitForExistence(timeout: 10))
                field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2))
                let card = app.buttons["drillCard_" + query.id]
                XCTAssertTrue(card.waitForExistence(timeout: 12), query.term)
                XCTAssertEqual(field.value as? String, query.term)
                XCTAssertTrue(card.label.contains(query.title), card.label)
                capture(app, (query.term == query.title ? "reference-" : "legacy-") + query.id, copy)
            }
        }
    }

    func testStopShotsTraditional() { checkStopShots(.traditional) }
    func testStopShotsEnglish() { checkStopShots(.english) }

    func testStraightShotsEnglishGuideFromSearchAndBack() {
        let copy = Copy.english
        let title = "Half-Table Straight Shots"
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-syncRepair.loginSheet", "-forceNonPremium",
            "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", copy.language
        ])
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        let tab = app.descendants(matching: .any).matching(identifier: copy.tab).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()

        let field = app.textFields["librarySearchField"]
        let card = app.buttons["drillCard_drill_c001"]
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        XCTAssertEqual(field.placeholderValue, copy.search)
        // The first card is already present on an unfiltered list. Prove that search restored it.
        field.tap()
        field.typeText(title + "77")
        XCTAssertTrue(app.staticTexts[copy.empty].waitForExistence(timeout: 10))
        XCTAssertFalse(card.exists)
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2))
        XCTAssertTrue(card.waitForExistence(timeout: 12))
        field.typeText("\n")
        XCTAssertEqual(field.value as? String, title)
        XCTAssertTrue(card.label.contains(title), card.label)
        XCTAssertTrue(card.isHittable)
        capture(app, "straight-search", copy)
        card.tap()

        let bar = app.navigationBars[title]
        let favorite = app.buttons["drillDetail.favorite"]
        let guide = app.buttons["drillDetail.guide"]
        XCTAssertTrue(favorite.waitForExistence(timeout: 18))
        XCTAssertTrue(bar.waitForExistence(timeout: 8))
        let description = app.staticTexts["drillDetail.description"]
        XCTAssertTrue(description.waitForExistence(timeout: 10))
        XCTAssertTrue(description.label.contains("top left corner pocket"), description.label)
        XCTAssertTrue(guide.waitForExistence(timeout: 8))
        XCTAssertEqual(guide.label, copy.guide)
        reveal(guide, in: app, above: app.buttons["addToTrainingButton"])
        capture(app, "straight-detail", copy)
        guide.tap()

        // The visible navigation label is compact. VoiceOver and the body keep the full title.
        let heading = app.staticTexts["tutorialFullTitle"]
        XCTAssertTrue(heading.waitForExistence(timeout: 12))
        XCTAssertTrue(app.buttons["tutorialScrollBottomButton"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["tutorialTranslationFallback"].exists)
        XCTAssertEqual(heading.label, title)
        XCTAssertTrue(heading.isHittable)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(heading.frame))
        XCTAssertGreaterThanOrEqual(heading.frame.minY, bar.frame.maxY)
        let navTitle = bar.staticTexts.matching(NSPredicate(format: "label == %@", title)).firstMatch
        XCTAssertTrue(navTitle.waitForExistence(timeout: 5))
        XCTAssertEqual(bar.buttons.count, 1)
        let back = bar.buttons.firstMatch
        XCTAssertTrue(back.isHittable)
        XCTAssertLessThanOrEqual(back.frame.maxX, navTitle.frame.minX)
        capture(app, "straight-guide", copy)

        let first = app.staticTexts.matching(NSPredicate(format: "identifier == %@ AND label == %@",
            "tutorialSection_第一杆：1号球 · 左下角袋", "Shot 1 · 1 ball to the bottom left corner")).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        reveal(first, in: app, nearTop: true)
        capture(app, "straight-shot", copy)
        back.tap()
        XCTAssertTrue(favorite.waitForExistence(timeout: 12))
        XCTAssertFalse(heading.exists)
        XCTAssertTrue(bar.exists)
        XCTAssertTrue(guide.waitForExistence(timeout: 8))
        capture(app, "straight-return-detail", copy)
        bar.buttons.firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 12))
        XCTAssertEqual(field.value as? String, title)
        XCTAssertTrue(card.label.contains(title), card.label)
        XCTAssertTrue(card.isHittable)
        capture(app, "straight-return-search", copy)
    }

    private func capture(_ app: XCUIApplication, _ scene: String, _ copy: Copy) {
        let name = "language-library-" + scene + "-" + copy.language
        let png = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        png.name = name
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        for attachment in [png, tree] {
            attachment.lifetime = .keepAlways
            add(attachment)
        }
    }

    func testStopShotReplayEnglish() {
        checkReplay(.english, ready: "Replay", step: "Shot 1 of 7", tip: "Low 33%", speed: "Medium 2.2 m/s")
    }

    func testStopShotReplayTraditional() {
        checkReplay(.traditional, ready: "重播", step: "第 1/7 桿", tip: "低33%", speed: "中 2.2 m/s")
    }

    func testStopShotReplaySimplified() {
        checkReplay(.simplified, ready: "回放", step: "第 1/7 杆", tip: "低33%", speed: "中 2.2 m/s")
    }

    private func openStopShotReplay(_ copy: Copy) -> XCUIApplication {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-syncRepair.loginSheet", "-forceNonPremium",
            "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", copy.language
        ])
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        let tab = app.descendants(matching: .any).matching(identifier: copy.tab).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 12))
        search.tap()
        search.typeText("Stop Shots\n")
        let card = app.descendants(matching: .any).matching(identifier: "drillCard_drill_c010").firstMatch
        XCTAssertTrue(card.waitForExistence(timeout: 12))
        card.tap()
        return app
    }

    func testPerspectiveReplayIdleFrameLanguages() {
        for (copy, expected) in [
            (Copy.simplified, "渲染帧率，FPS · 静止"),
            (.traditional, "畫面更新率，FPS · 靜止"),
            (.english, "Frame rate, FPS · Idle")
        ] {
            let app = openStopShotReplay(copy)
            defer { app.terminate() }
            let mode = app.buttons["drillScene.cameraMode"]
            guard mode.waitForExistence(timeout: 18) else { return XCTFail("Missing replay camera") }
            if mode.value as? String == "2D" { mode.tap() }
            let rate = app.staticTexts["table.renderFPS"].firstMatch
            guard rate.waitForExistence(timeout: 12) else { return XCTFail("Missing perspective frame rate") }
            waitForLabel(rate, expected)
            XCTAssertEqual(mode.value as? String, "3D")
            XCTAssertTrue(app.frame.contains(rate.frame))
            capture(app, "perspective-idle", copy)
        }
    }

    private func checkReplay(_ copy: Copy, ready: String, step: String, tip: String, speed: String) {
        let app = openStopShotReplay(copy)
        defer { app.terminate() }
        let play = app.buttons["drillPlayButton"]
        let progress = app.staticTexts["drillScene.step"]
        let hud = app.otherElements["drillShotHUDBar"]
        XCTAssertTrue(play.waitForExistence(timeout: 18))
        waitForLabel(progress, step)
        XCTAssertEqual(play.label, ready)
        XCTAssertFalse(hud.exists)
        capture(app, "replay-ready", copy)
        play.tap()
        XCTAssertTrue(hud.waitForExistence(timeout: 6))
        XCTAssertTrue(hud.staticTexts[tip].waitForExistence(timeout: 3))
        XCTAssertTrue(hud.staticTexts[speed].exists)
        XCTAssertEqual(progress.label, step)
        capture(app, "replay", copy)
    }

    private func checkStopShots(_ copy: Copy) {
        let app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-syncRepair.loginSheet", "-forceNonPremium",
            "-auth.deviceGuestID", UUID().uuidString, "-app.language.v1", copy.language
        ])
        defer { app.terminate() }
        XCTAssertTrue(app.buttons["trainingHome.dailyClearance"].waitForExistence(timeout: 40))
        let tab = app.descendants(matching: .any).matching(identifier: copy.tab).firstMatch
        XCTAssertTrue(tab.waitForExistence(timeout: 10))
        tab.tap()
        let card = search(app, copy)
        card.tap()
        let favorite = app.buttons["drillDetail.favorite"]
        XCTAssertTrue(favorite.waitForExistence(timeout: 18))
        XCTAssertTrue(app.navigationBars[copy.title].waitForExistence(timeout: 8))
        XCTAssertEqual(favorite.label, copy.favorite)
        checkLandscape(app, copy)
        checkGuide(app, copy)

        favorite.tap()
        waitForLabel(favorite, copy.unfavorite)
        app.navigationBars[copy.title].buttons.firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 12))
        XCTAssertEqual(app.textFields["librarySearchField"].value as? String, copy.title)
        XCTAssertTrue(card.label.contains(copy.title), card.label)
        card.tap()
        XCTAssertTrue(favorite.waitForExistence(timeout: 18))
        waitForLabel(favorite, copy.unfavorite)
        XCTAssertTrue(app.navigationBars[copy.title].exists)
        capture(app, "favorite", copy)
        favorite.tap()
        waitForLabel(favorite, copy.favorite)
        checkAddSheet(app, copy)
    }

    private func search(_ app: XCUIApplication, _ copy: Copy) -> XCUIElement {
        let field = app.textFields["librarySearchField"]
        XCTAssertTrue(field.waitForExistence(timeout: 12))
        XCTAssertEqual(field.placeholderValue, copy.search)
        let card = app.buttons["drillCard_drill_c010"]
        var terms = ["Stop-Shot Hold (Fundamentals)"]
        if copy.language != "zh-Hans" { terms.append("定杆停点") }
        terms.append(copy.title)
        for (index, term) in terms.enumerated() {
            if index > 0 {
                let clear = app.buttons[copy.clear]
                assertLanguageHitTarget(clear.frame, copy.clear)
                clear.coordinate(withNormalizedOffset: .init(dx: 0.15, dy: 0.5)).tap()
            }
            field.tap()
            // Force every debounced query through zero results so the preceding card cannot pass it.
            field.typeText(term + "77")
            XCTAssertTrue(app.staticTexts[copy.empty].waitForExistence(timeout: 10))
            XCTAssertFalse(card.exists)
            field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 2))
            XCTAssertTrue(card.waitForExistence(timeout: 12), term)
            XCTAssertEqual(field.value as? String, term)
            XCTAssertTrue(card.label.contains(copy.title), card.label)
        }
        field.typeText("\n")
        XCTAssertTrue(card.isHittable)
        capture(app, "search", copy)
        return card
    }

    private func waitForLabel(_ element: XCUIElement, _ text: String) {
        let match = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", text), object: element)
        XCTAssertEqual(XCTWaiter.wait(for: [match], timeout: 8), .completed, text)
    }

    private func checkLandscape(_ app: XCUIApplication, _ copy: Copy) {
        let description = app.staticTexts["drillDetail.description"]
        XCTAssertTrue(description.waitForExistence(timeout: 10))
        XCTAssertTrue(description.label.hasPrefix(copy.descriptionStart), description.label)
        let top = copy.language == "en" ? "top left corner pocket" : "左上角袋"
        let bottom = copy.language == "en" ? "bottom left corner" : "左下角袋"
        XCTAssertTrue(description.label.contains(top), description.label)
        XCTAssertFalse(description.label.contains(bottom), description.label)
        let add = app.buttons["addToTrainingButton"]
        XCTAssertTrue(add.waitForExistence(timeout: 8))
        XCTAssertEqual(add.label, copy.add)
        reveal(description, in: app, above: add)
        capture(app, "detail", copy)

        // Older SwiftUI versions propagate the section identifier to the text children.
        let criteria = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", copy.criteriaStart)).firstMatch
        XCTAssertTrue(criteria.waitForExistence(timeout: 8))
        XCTAssertTrue(criteria.label.contains(top), criteria.label)
        XCTAssertFalse(criteria.label.contains(bottom), criteria.label)
        XCTAssertTrue(app.staticTexts[copy.goal].exists)
        reveal(criteria, in: app, above: add)
        capture(app, "criteria", copy)
    }

    private func checkGuide(_ app: XCUIApplication, _ copy: Copy) {
        let guide = app.buttons["drillDetail.guide"]
        XCTAssertTrue(guide.waitForExistence(timeout: 8))
        XCTAssertEqual(guide.label, copy.guide)
        reveal(guide, in: app, above: app.buttons["addToTrainingButton"])
        assertLanguageHitTarget(guide.frame, copy.guide)
        guide.coordinate(withNormalizedOffset: .init(dx: 0.5, dy: 0.15)).tap()
        XCTAssertTrue(app.buttons["tutorialScrollBottomButton"].waitForExistence(timeout: 12))
        XCTAssertTrue(app.navigationBars[copy.title].exists)
        let back = app.navigationBars[copy.title].buttons.firstMatch
        XCTAssertEqual(back.label, copy.language == "en" ? "Back" : "返回")
        XCTAssertTrue(back.isHittable)
        XCTAssertFalse(app.staticTexts["tutorialTranslationFallback"].exists)
        capture(app, "guide", copy)
        // The end of the third English paragraph used to sit underneath the
        // floating arrows on a 375pt phone even though scrolling still worked.
        let intro = app.staticTexts.matching(identifier: "tutorialSection_技术原理")
        XCTAssertGreaterThan(intro.count, 1)
        for control in ["tutorialScrollTopButton", "tutorialScrollBottomButton"] {
            let arrow = app.buttons[control]
            XCTAssertTrue(arrow.isHittable)
            let frame = arrow.frame
            assertLanguageHitTarget(frame, control)
            for paragraph in intro.allElementsBoundByIndex {
                XCTAssertFalse(paragraph.frame.intersects(frame), paragraph.label)
            }
        }
        let first = app.staticTexts.matching(NSPredicate(format: "identifier == %@ AND label == %@",
            "tutorialSection_第一杆：8号球 · 左下角袋", copy.firstShot)).firstMatch
        XCTAssertTrue(first.waitForExistence(timeout: 10))
        reveal(first, in: app, nearTop: true)
        capture(app, "shot", copy)
        app.navigationBars[copy.title].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["drillDetail.favorite"].waitForExistence(timeout: 12))
    }

    private func reveal(_ item: XCUIElement, in app: XCUIApplication, above footer: XCUIElement? = nil, nearTop: Bool = false) {
        let window = app.windows.firstMatch
        let bounds = window.frame
        let upper = app.navigationBars.firstMatch.frame.maxY + 8
        let lower = (footer?.frame.minY ?? bounds.maxY - 36) - 12
        let step = (lower - upper) * 0.68
        XCTAssertGreaterThan(step, 44)
        for _ in 0..<10 {
            let rect = item.frame
            if rect.minY >= upper, rect.maxY <= lower, (!nearTop || rect.minY <= upper + 90), item.isHittable { return }
            let delta = rect.minY - upper - 44
            let from = window.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
                dx: bounds.width * 0.08, dy: (delta > 0 ? lower - 24 : upper + 24) - bounds.minY))
            let to = from.withOffset(CGVector(dx: 0, dy: max(-step, min(step, -delta))))
            from.press(forDuration: 0.08, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.2)
        }
        XCTFail("Cannot reveal \(item) between \(upper) and \(lower)")
    }

    private func checkAddSheet(_ app: XCUIApplication, _ copy: Copy) {
        let add = app.buttons["addToTrainingButton"]
        let field = app.textFields["newPlanNameField"]
        let bar = app.navigationBars[copy.add]
        for edit in [true, false] {
            XCTAssertTrue(add.waitForExistence(timeout: 8))
            add.tap()
            XCTAssertTrue(bar.waitForExistence(timeout: 8))
            XCTAssertTrue(app.buttons["addToTodayTrainingRow"].waitForExistence(timeout: 8))
            if !field.isHittable { bar.swipeUp() }
            XCTAssertTrue(field.waitForExistence(timeout: 8))
            XCTAssertEqual(field.value as? String, copy.suggestion)
            let create = app.buttons["createPlanAndAddButton"]
            if !create.isHittable { bar.swipeUp() }
            XCTAssertTrue(create.waitForExistence(timeout: 8))
            XCTAssertEqual(create.label, copy.create)
            XCTAssertEqual(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'addToPlan_'")).count, 0)
            if edit {
                capture(app, "add", copy)
                field.tap()
                field.typeText("CuePilot16")
                XCTAssertEqual(field.value as? String, "CuePilot16")
            }
            bar.buttons[copy.cancel].tap()
            XCTAssertTrue(bar.waitForNonExistence(timeout: 8))
            XCTAssertTrue(app.navigationBars[copy.title].waitForExistence(timeout: 8))
        }
    }
}
#endif
