import XCTest
import UIKit

/// v54 product-state evidence. Run this class on each requested device/appearance;
/// V54_SHOT_DIR keeps every matrix lane isolated.
final class V54ScheduleUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testD1PlanListAndTrainingGoalThroughCurrentNavigation() throws {
        // Preserve the iPad geometry observed after the preceding V52 suite.
        // Standalone reruns must not silently change this fixture to portrait.
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        if isPad { XCUIDevice.shared.orientation = .landscapeRight }
        // templateCount is the number of actions in ONE template, not card count.
        // Keep the home fixture and both destinations on one isolated guest owner.
        // The authenticated fixture changes owner asynchronously after home can seed.
        // Existing syncRepair bootstrap stays guest; it does not present a login sheet.
        let guestID = "performance-d1-" + UUID().uuidString.lowercased()
        launch(["-v54.todayState=templateCard", "-v54.templateCount=4", "-syncRepair.loginSheet",
                "-auth.deviceGuestID", guestID,
                "-ownerProfile.guest:\(guestID).weeklyGoalDays", "4"])
        if isPad {
            let window = app.windows.firstMatch
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard window.exists else { return false }
                let frame = window.frame
                return frame.height > 0 && frame.width > frame.height
            }, object: nil)], timeout: 10), .completed, "The actual iPad window must be landscape")
            XCTAssertGreaterThan(window.frame.width, window.frame.height)
        }
        openPlansFromTrainingHelp()

        let card = app.buttons["planList.template.edit.11111111-2222-3333-4444-555555555555"]
        for _ in 0..<14 {
            if card.exists && card.isHittable && card.frame.maxY < app.windows.firstMatch.frame.maxY - 40 { break }
            app.swipeUp()
        }
        if !card.exists || !card.isHittable {
            let hierarchy = XCTAttachment(string: app.debugDescription)
            hierarchy.name = "d1-plan-list-missing-template-hierarchy"
            hierarchy.lifetime = .keepAlways
            add(hierarchy)
            try capture("d1-plan-list-missing-template")
        }
        XCTAssertTrue(card.isHittable, "The actual plan-list template must be visible")
        XCTAssertEqual(card.label, "编辑模版，测试名字，半台直线球、直线推白球、底袋直线出杆、中袋直线出杆，已练 3 次",
                       "Preserve the fixture's action order and whole-session count")
        try capture("d1-plan-list-count-and-order")

        app.navigationBars["训练计划"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["使用帮助"].waitForExistence(timeout: 8))
        app.navigationBars["使用帮助"].buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["trainingHome.moreMenu"].firstMatch.waitForExistence(timeout: 8))
        app.switchTab(.profile)
        let goal = app.staticTexts["训练目标"].firstMatch
        for _ in 0..<6 {
            if goal.exists && goal.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(goal.isHittable)
        XCTAssertTrue(app.staticTexts["每周 4 天"].firstMatch.waitForExistence(timeout: 8),
                      "The same isolated guest owner must retain the seeded four-day goal")
        goal.tap()
        XCTAssertTrue(app.navigationBars["训练目标"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["1 / 4"].firstMatch.waitForExistence(timeout: 8),
                      "Three sessions on the fixture's same day must count as one training day")
        XCTAssertTrue(app.staticTexts["/ 4 天"].firstMatch.exists)
        XCTAssertTrue(app.staticTexts["本月达成率"].firstMatch.exists)
        try capture("d1-training-goal-one-day-of-four")
    }

    func testV57SwitchPausedPlanUpdatesPrimaryAction() throws {
        launch(["-v54.todayState=planStatuses"])
        let paused = app.buttons["planPoster-plan_accuracy"]
        XCTAssertTrue(paused.waitForExistence(timeout: 15))
        for _ in 0..<6 {
            if paused.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(paused.isHittable)
        paused.tap()
        let cta = app.buttons["planDetail.primaryCTA"].firstMatch
        XCTAssertTrue(cta.waitForExistence(timeout: 20))
        XCTAssertEqual(cta.label, "切换到此计划")
        try capture("v57-switch-before")
        cta.tap()
        let confirm = app.alerts.buttons["确定激活"]
        XCTAssertTrue(confirm.waitForExistence(timeout: 5))
        confirm.tap()
        let changed = NSPredicate(format: "label == %@", "编排今天")
        expectation(for: changed, evaluatedWith: cta)
        waitForExpectations(timeout: 10)
        try capture("v57-switch-after")
        openComposer(from: cta)
        let add = app.buttons["planDetail.addToToday"]
        XCTAssertTrue(add.waitForExistence(timeout: 8))
        add.tap()
        let toast = app.staticTexts["已加入今日安排"].firstMatch
        XCTAssertTrue(toast.waitForExistence(timeout: 5))
        try capture("toast-plan-visible")
        XCTAssertTrue(toast.waitForNonExistence(timeout: 5), "加入成功提示必须自动消失")
        try capture("toast-plan-dismissed")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(paused.waitForExistence(timeout: 8))
        XCTAssertFalse(toast.exists, "返回训练首页不应残留加入提示")
        try capture("toast-plan-return-home")
    }

    func testPlanDetailFourBusinessStatesAndComposerAccessibility() throws {
        let states: [(String, String)] = [
            ("start", "开始此计划"),
            ("other", "切换到此计划"),
            ("current", "编排今天"),
            ("completed", "选择课程复练"),
        ]
        for (state, expectedCTA) in states {
            launch([
                "-deeplink.planDetail=plan_beginner",
                "-v54.planState=\(state)",
            ])
            let cta = app.buttons["planDetail.primaryCTA"].firstMatch
            XCTAssertTrue(cta.waitForExistence(timeout: 20), "\(state) 缺少计划主按钮")
            XCTAssertEqual(cta.label, expectedCTA)
            XCTAssertTrue(app.staticTexts.matching(
                NSPredicate(format: "label CONTAINS '个阶段'")
            ).firstMatch.exists)
            XCTAssertTrue(app.staticTexts.matching(
                NSPredicate(format: "label CONTAINS '预计约'")
            ).firstMatch.exists || state == "completed")
            try capture("plan-\(state)")

            if state == "current" {
                openComposer(from: cta)
                let summary = app.descendants(matching: .any)["planDetail.arrangementSummary"].firstMatch
                if !summary.waitForExistence(timeout: 5) {
                    app.sheets.firstMatch.swipeUp()
                }
                XCTAssertTrue(summary.waitForExistence(timeout: 8))
                XCTAssertTrue(summary.label.contains("将加入 1 项"), "当前课应默认选中：\(summary.label)")
                XCTAssertTrue(app.buttons["planDetail.addToToday"].isEnabled)
                XCTAssertTrue(app.descendants(matching: .any).matching(
                    NSPredicate(format: "label CONTAINS '当前' AND label CONTAINS '已选择'")
                ).firstMatch.exists, "VoiceOver 标签应同时表达课程状态和选择状态")
                try capture("plan-current-composer")
            }
        }
    }

    /// iPad may present the composer as a form sheet and occasionally consumes the
    /// first tap while the split-view column is settling. Require the sheet title,
    /// then retry once only when the button is still the active surface.
    private func openComposer(from cta: XCUIElement) {
        cta.tap()
        let composerTitle = app.navigationBars["编排今天"].firstMatch
        guard !composerTitle.waitForExistence(timeout: 5), cta.exists, cta.isHittable else { return }
        cta.tap()
        XCTAssertTrue(composerTitle.waitForExistence(timeout: 8), "编排今天未呈现")
    }

    func testTodayScheduleUnifiedTitlesAndHistoryDisclosure() throws {
        launch(["-v54.todayState=unifiedHistory"])
        let official = app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01"]
        XCTAssertTrue(official.waitForExistence(timeout: 15))
        XCTAssertEqual(official.label, "基本功 · 第 1 课，待训练")
        let template = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label == %@",
            "trainingHome.scheduleItem.", "赛前热身 · 模版，待训练")).firstMatch
        XCTAssertTrue(template.exists)
        XCTAssertEqual(app.buttons["trainingHome.scheduleItem.drill_c053"].label, "中袋角度球 · 自由，待训练")
        XCTAssertFalse(app.staticTexts["已保存"].exists)
        try capture("unified-queued-titles")
        for title in ["基本功 · 第 1 课", "赛前热身 · 模版", "自由训练 · 第1次"] {
            let row = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label == %@",
                "trainingHome.savedTraining.", "\(title)，已完成")).firstMatch
            revealTodayRow(row)
            XCTAssertEqual(row.value as? String, "已折叠")
            let detail = app.buttons[row.identifier + ".detail"]
            XCTAssertFalse(detail.exists)
            try capture("unified-history-\(title)-collapsed")
            row.tap()
            XCTAssertEqual(row.value as? String, "已展开")
            XCTAssertTrue(detail.waitForExistence(timeout: 5))
            XCTAssertFalse(app.descendants(matching: .any)["activeTraining.timer"].exists)
            try capture("unified-history-\(title)-expanded")
            row.tap()
            XCTAssertTrue(detail.waitForNonExistence(timeout: 5))
        }
    }

    func testAllCompletedSourcesExpandIndependentlyAndOpenRecords() throws {
        launch(["-v54.todayState=completed"])
        let titles = ["基本功 · 第 1 课", "赛前热身 · 模版", "自由训练 · 第1次"]
        var rows: [XCUIElement] = []
        for title in titles {
            let row = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label == %@",
                "trainingHome.scheduleItem.", "\(title)，已完成")).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 15))
            revealTodayRow(row)
            XCTAssertEqual(row.value as? String, "已折叠")
            row.tap()
            rows.append(row)
            for opened in rows { XCTAssertEqual(opened.value as? String, "已展开") }
            let detail = app.buttons[row.identifier + ".detail"]
            revealTodayRow(detail)
            XCTAssertTrue(detail.isHittable)
            try capture("multi-completed-\(rows.count)")
            detail.tap()
            let close = app.navigationBars.buttons["xmark"].firstMatch
            XCTAssertTrue(close.waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "累计进球")).firstMatch.exists)
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 5))
            for opened in rows { XCTAssertEqual(opened.value as? String, "已展开") }
        }
        revealTodayRow(rows[1])
        rows[1].tap()
        XCTAssertEqual(rows[0].value as? String, "已展开")
        XCTAssertEqual(rows[1].value as? String, "已折叠")
        XCTAssertEqual(rows[2].value as? String, "已展开")
        try capture("multi-middle-collapsed")
    }

    func testQueuedAndSavedDisclosuresDoNotCloseEachOther() throws {
        launch(["-v54.todayState=unifiedHistory"])
        let queued = app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01"]
        XCTAssertTrue(queued.waitForExistence(timeout: 15))
        revealTodayRow(queued)
        queued.tap()
        var opened = [queued]
        for (title, type) in [("基本功 · 第 1 课", "专项训练"), ("赛前热身 · 模版", "模版"), ("自由训练 · 第1次", "自由")] {
            let row = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label == %@",
                "trainingHome.savedTraining.", "\(title)，已完成")).firstMatch
            revealTodayRow(row)
            XCTAssertEqual(row.value as? String, "已折叠")
            row.tap()
            opened.append(row)
            for previous in opened { XCTAssertEqual(previous.value as? String, "已展开") }
            let detail = app.buttons[row.identifier + ".detail"]
            revealTodayRow(detail)
            XCTAssertTrue(app.staticTexts[type].firstMatch.exists)
            XCTAssertTrue(app.staticTexts["1组 · 10球"].firstMatch.exists)
            try capture("multi-saved-\(type)")
        }
        revealTodayRow(queued)
        queued.tap()
        XCTAssertEqual(queued.value as? String, "已折叠")
        for row in opened.dropFirst() { XCTAssertEqual(row.value as? String, "已展开") }
    }

    func testUnfinishedAndSuggestionsPrecedeCompletedAndSummaryIsConcise() throws {
        for state in ["partial", "suggestionAfterCompleted"] {
            launch(["-v54.todayState=\(state)"])
            let completed = app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01"]
            XCTAssertTrue(completed.waitForExistence(timeout: 15))
            let free = app.buttons["trainingHome.scheduleItem.drill_c053"]
            let template = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label BEGINSWITH %@",
                "trainingHome.scheduleItem.", "赛前热身 · 模版")).firstMatch
            XCTAssertLessThan(template.frame.minY, free.frame.minY)
            XCTAssertLessThan(free.frame.minY, completed.frame.minY)
            let summary = app.descendants(matching: .any)["trainingHome.todaySummary"].firstMatch
            XCTAssertTrue(summary.label.contains("已完成 2 / 4 动作"))
            XCTAssertTrue(summary.label.contains("预计共"))
            if state == "suggestionAfterCompleted" {
                let suggestion = app.buttons["trainingHome.suggestion"]
                XCTAssertTrue(suggestion.waitForExistence(timeout: 10))
                XCTAssertLessThan(free.frame.minY, suggestion.frame.minY)
                XCTAssertLessThan(suggestion.frame.minY, completed.frame.minY)
                revealTodayRow(suggestion)
            }
            try capture("priority-\(state)")
        }
        for state in ["completed", "freeCompleted"] {
            launch(["-v54.todayState=\(state)"])
            let summary = app.descendants(matching: .any)["trainingHome.todaySummary"].firstMatch
            XCTAssertTrue(summary.waitForExistence(timeout: 15))
            XCTAssertEqual(summary.label, "全部完成")
            try capture("concise-\(state)")
        }
    }

    func testTodayQueuedDrillThumbnailsReturnToExpandedRows() throws {
        launch(["-v54.todayState=completed"])
        for (title, drillID) in [("基本功 · 第 1 课", "drill_c012"), ("赛前热身 · 模版", "drill_c001"), ("自由训练 · 第1次", "drill_c053")] {
            let row = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label == %@",
                "trainingHome.scheduleItem.", "\(title)，已完成")).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 15))
            revealTodayRow(row)
            row.tap()
            try verifyTodayDrillLink(drillID, row: row, name: "queued-\(drillID)")
        }
    }

    func testTodaySavedSuggestedAndPendingDrillLinksReturn() throws {
        for (state, rowID, drillID) in [
            ("freeCompleted", "saved", "drill_c001"),
            ("suggestion", "trainingHome.suggestion", "drill_c012"),
            ("single", "trainingHome.scheduleItem.plan_beginner.stage01.lesson01", "drill_c012")
        ] {
            launch(["-v54.todayState=\(state)"])
            let row = rowID == "saved" ? app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label == %@",
                "trainingHome.savedTraining.", "自由训练 · 第1次，已完成")).firstMatch : app.buttons[rowID]
            XCTAssertTrue(row.waitForExistence(timeout: 15))
            revealTodayRow(row)
            row.tap()
            try verifyTodayDrillLink(drillID, row: row, name: state)
        }
    }

    private func verifyTodayDrillLink(_ drillID: String, row: XCUIElement, name: String) throws {
        let link = app.buttons["trainingHome.drillDetail.\(drillID)"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        revealTodayRow(link)
        XCTAssertGreaterThanOrEqual(link.frame.height, 44)
        let y = link.frame.minY
        try capture("drill-link-\(name)-before")
        // Tap within the thumbnail area of the combined accessible row.
        let thumbnailX: CGFloat = link.label.hasPrefix("专项训练") ? 110 : 84
        link.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5))
            .withOffset(CGVector(dx: thumbnailX, dy: 0)).tap()
        XCTAssertTrue(app.buttons["addToTrainingButton"].waitForExistence(timeout: 15))
        try capture("drill-link-\(name)-detail")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        XCTAssertEqual(row.value as? String, "已展开")
        XCTAssertEqual(link.frame.minY, y, accuracy: 2)
        XCTAssertFalse(app.descendants(matching: .any)["activeTraining.timer"].exists)
        try capture("drill-link-\(name)-return")
    }

    func testDailyFreeTrainingOrdinalsOpenTheirOwnRecords() throws {
        launch(["-v54.todayState=multipleFree"])
        for (ordinal, made) in [(1, 8), (2, 5)] {
            let row = app.buttons.matching(NSPredicate(
                format: "identifier BEGINSWITH %@ AND label == %@",
                "trainingHome.savedTraining.", "自由训练 · 第\(ordinal)次，已完成")).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 15))
            revealTodayRow(row)
            row.tap()
            let detail = app.buttons[row.identifier + ".detail"]
            revealTodayRow(detail)
            try capture("ordinal-\(ordinal)-expanded")
            detail.tap()
            let close = app.navigationBars.buttons["xmark"].firstMatch
            XCTAssertTrue(close.waitForExistence(timeout: 10))
            XCTAssertTrue(app.staticTexts["累计进球 \(made)"].exists)
            close.tap()
            XCTAssertTrue(close.waitForNonExistence(timeout: 5))
            XCTAssertEqual(row.value as? String, "已展开")
        }
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label == %@", "自由训练 · 第3次，已完成")).firstMatch.exists)
    }

    func testSavedFreeTrainingDisclosureAndRecordNavigation() throws {
        launch(["-v54.todayState=freeCompleted"])
        let row = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label == %@",
            "trainingHome.savedTraining.", "自由训练 · 第1次，已完成")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15))
        revealTodayRow(row)
        XCTAssertEqual(row.value as? String, "已折叠")
        XCTAssertFalse(app.staticTexts["直线球"].exists)
        row.tap()
        XCTAssertTrue(app.staticTexts["直线球"].waitForExistence(timeout: 5))
        let detail = app.buttons[row.identifier + ".detail"]
        revealTodayRow(detail)
        try capture("unified-free-expanded")
        detail.tap()
        XCTAssertTrue(app.navigationBars.firstMatch.waitForExistence(timeout: 10))
        let close = app.navigationBars.buttons["xmark"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        XCTAssertEqual(app.navigationBars.firstMatch.buttons.count, 1, "记录页导航栏只保留X")
        XCTAssertTrue(app.staticTexts["累计进球 8"].waitForExistence(timeout: 10))
        try capture("unified-free-record")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 5))
        XCTAssertEqual(row.value as? String, "已展开")
    }

    private func revealTodayRow(_ row: XCUIElement) {
        let window = app.windows.firstMatch
        for _ in 0..<10 {
            let top = app.buttons["trainingHome.moreMenu"].frame.maxY
            let primary = app.buttons["trainingHome.startTraining"].exists
                ? app.buttons["trainingHome.startTraining"] : app.buttons["trainingHome.freeTraining"]
            let bottom = primary.frame.minY
            let available = bottom - top
            XCTAssertGreaterThan(available, 0)
            if row.exists && row.isHittable && row.frame.minY >= top && row.frame.maxY <= bottom { return }
            let mid = (top + bottom) / 2
            let distance = row.exists ? row.frame.midY - mid : available / 3
            let drag = min(available / 3, max(-available / 3, distance))
            let origin = window.coordinate(withNormalizedOffset: .zero)
            origin.withOffset(CGVector(dx: window.frame.width / 2, dy: mid + drag / 2))
                .press(forDuration: 0.1, thenDragTo:
                    origin.withOffset(CGVector(dx: window.frame.width / 2, dy: mid - drag / 2)))
        }
        XCTFail("无法完整显示今日训练行：\(row.identifier)，\(row.frame)")
    }

    func testTodayScheduleSixStates() throws {
        for state in ["empty", "suggestion", "single", "mixed", "partial", "completed", "freeCompleted", "suggestionTemplate", "yesterday"] {
            launch(["-v54.todayState=\(state)"])
            let window = app.windows.firstMatch
            XCTAssertTrue(window.waitForExistence(timeout: 15))
            switch state {
            case "empty":
                XCTAssertTrue(app.buttons["trainingHome.freeRecord"].waitForExistence(timeout: 12))
            case "suggestion":
                XCTAssertTrue(app.buttons["trainingHome.freeTraining"].waitForExistence(timeout: 12))
                XCTAssertTrue(app.buttons["trainingHome.suggestion"].waitForExistence(timeout: 8))
                let suggestion = app.buttons["trainingHome.suggestion"]
                XCTAssertEqual(suggestion.value as? String, "已折叠")
                suggestion.tap()
                XCTAssertTrue(app.buttons["trainingHome.suggestion.start"].waitForExistence(timeout: 5))
                suggestion.tap()
                XCTAssertTrue(app.buttons["trainingHome.suggestion.start"].waitForNonExistence(timeout: 5))
                XCTAssertTrue(app.descendants(matching: .any)["trainingHome.todaySummary"].firstMatch.label.contains("尚未加入"))
            case "single":
                let row = app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01"]
                XCTAssertTrue(row.waitForExistence(timeout: 12))
                XCTAssertEqual(row.value as? String, "已折叠")
                XCTAssertFalse(app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01.start"].firstMatch.exists)
                row.tap()
                XCTAssertTrue(app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01.start"].firstMatch.waitForExistence(timeout: 5))
                row.tap()
                XCTAssertTrue(app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01.start"].firstMatch.waitForNonExistence(timeout: 5))
                row.tap()
                XCTAssertTrue(app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01.start"].firstMatch.waitForExistence(timeout: 5))
            case "mixed":
                try assertScheduleHasAccessibleSource("官方计划")
                try assertScheduleHasAccessibleSource("赛前热身")
                try assertScheduleHasAccessibleSource("中袋角度球")
                try assertMultiItemDisclosureDoesNotStartTraining()
            case "partial":
                XCTAssertTrue(app.descendants(matching: .any).matching(
                    NSPredicate(format: "label CONTAINS '已完成'")
                ).firstMatch.waitForExistence(timeout: 12))
                XCTAssertEqual(app.buttons["trainingHome.startTraining"].label, "开始训练")
            case "completed", "freeCompleted":
                XCTAssertTrue(app.descendants(matching: .any)["trainingHome.todaySchedule"].waitForExistence(timeout: 12))
                XCTAssertFalse(app.buttons["trainingHome.startTraining"].exists)
                XCTAssertTrue(app.buttons["trainingHome.freeTraining"].exists)
                XCTAssertTrue(app.descendants(matching: .any)["trainingHome.todaySummary"].firstMatch.label.contains("全部完成"))
            case "suggestionTemplate":
                XCTAssertTrue(app.buttons["trainingHome.suggestion"].waitForExistence(timeout: 12))
                try assertScheduleHasAccessibleSource("赛前热身")
                XCTAssertTrue(app.descendants(matching: .any)["trainingHome.todaySummary"].firstMatch.label.contains("0 / 1"))
            case "yesterday":
                XCTAssertTrue(app.buttons["trainingHome.carryYesterday"].waitForExistence(timeout: 12))
            default:
                XCTFail("unknown fixture")
            }
            try capture("today-\(state)")
        }
    }

    func testV57CompletedTrainingCanSaveAndStartFreeAgain() throws {
        for state in ["completed", "freeCompleted"] {
            launch(["-v54.todayState=\(state)"])
            let free = app.buttons["trainingHome.freeTraining"]
            XCTAssertTrue(free.waitForExistence(timeout: 15))
            free.tap()
            XCTAssertTrue(app.navigationBars["选择训练动作"].waitForExistence(timeout: 10))
            let add = app.buttons["添加中袋直线出杆"].firstMatch
            XCTAssertTrue(add.waitForExistence(timeout: 10))
            add.tap()
            XCTAssertTrue(app.buttons["完成(1)"].waitForExistence(timeout: 5))
            app.buttons["完成(1)"].tap()
            XCTAssertTrue(app.descendants(matching: .any)["activeTraining.timer"].firstMatch.waitForExistence(timeout: 8))
            try capture("v57-\(state)-free-active")
            let end = app.buttons["activeTraining.end"]
            if end.exists && end.isHittable {
                end.tap()
            } else {
                app.buttons["activeTraining.more"].tap()
                app.buttons["结束训练"].tap()
            }
            XCTAssertTrue(app.alerts.buttons["结束"].waitForExistence(timeout: 5))
            app.alerts.buttons["结束"].tap()
            XCTAssertTrue(app.navigationBars["训练心得"].waitForExistence(timeout: 8))
            app.buttons["跳过"].tap()
            let save = app.buttons["保存训练"]
            XCTAssertTrue(save.waitForExistence(timeout: 8))
            if !save.isHittable { app.swipeUp() }
            save.tap()
            XCTAssertTrue(free.waitForExistence(timeout: 10))
            XCTAssertTrue(app.descendants(matching: .any)["trainingHome.todaySummary"].firstMatch.label.contains("全部完成"))
            try capture("v57-\(state)-saved-home")
            free.tap()
            XCTAssertTrue(app.navigationBars["选择训练动作"].waitForExistence(timeout: 10))
            XCTAssertTrue(app.buttons["完成"].exists, "新一场训练应没有沿用上次选择")
            XCTAssertFalse(app.buttons["完成(1)"].exists)
            try capture("v57-\(state)-free-again")
        }
    }

    func testV57BrowseFiltersAndEmptyTemplateKeepPosition() throws {
        launch(["-v54.todayState=empty"])
        let official = app.buttons["官方计划"].firstMatch
        XCTAssertTrue(official.waitForExistence(timeout: 15))
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
            .press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)))
        let headerY = official.frame.minY
        XCTAssertTrue(official.isHittable)
        for label in ["入门", "全部", "初级", "全部", "中级", "全部"] {
            let filter = app.buttons[label].firstMatch
            XCTAssertTrue(filter.isHittable)
            filter.tap()
            XCTAssertEqual(official.frame.minY, headerY, accuracy: 2, "切换 \(label) 后货架位置应保留")
            try capture("v57-filter-\(label)")
        }
        app.buttons["我的模版"].firstMatch.tap()
        XCTAssertTrue(app.buttons["新建模版"].waitForExistence(timeout: 5))
        XCTAssertEqual(official.frame.minY, headerY, accuracy: 2, "空模版页也必须容纳当前滚动位置")
        try capture("v57-empty-template-anchor")
        official.tap()
        XCTAssertEqual(official.frame.minY, headerY, accuracy: 2)
    }

    private func openPlansFromTrainingHelp() {
        let more = app.buttons["trainingHome.moreMenu"].firstMatch
        XCTAssertTrue(more.waitForExistence(timeout: 15))
        XCTAssertTrue(more.isHittable)
        let moreFrame = more.frame
        XCTAssertFalse(moreFrame.isEmpty)
        XCTAssertTrue(app.windows.firstMatch.frame.contains(moreFrame), "The visible more button must be inside the app window")
        // This native button can report hitPoint {-1,-1} despite a visible frame.
        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let help = app.buttons["使用帮助"].firstMatch
        XCTAssertTrue(help.waitForExistence(timeout: 5))
        help.tap()
        XCTAssertTrue(app.navigationBars["使用帮助"].waitForExistence(timeout: 8))
        let questionTitle = "怎样安排今天的训练？"
        app.openScheduleQuestion(questionTitle)
        let browse = app.buttons["浏览训练计划"].firstMatch
        XCTAssertTrue(browse.waitForExistence(timeout: 5))
        XCTAssertTrue(browse.isHittable)
        browse.tap()
        XCTAssertTrue(app.navigationBars["训练计划"].waitForExistence(timeout: 15))
    }

    func testTemplateCardColumnsAndCount() throws {
        try checkTemplateCards([("trainingHome", 1), ("trainingHome", 2), ("trainingHome", 3), ("trainingHome", 4),
                                ("trainingHome", 6), ("trainingHome", 7), ("trainingHome", 9), ("planList", 8)])
    }

    func testPlanListTemplateBackStack() throws {
        try checkTemplateCards([("trainingHome", 1), ("planList", 8)])
        app.navigationBars["训练计划"].buttons.firstMatch.tap()
        XCTAssertTrue(app.navigationBars["使用帮助"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.buttons["浏览训练计划"].waitForExistence(timeout: 5))
    }

    private func checkTemplateCards(_ fixtures: [(String, Int)]) throws {
        var actionAreaHeight: CGFloat?
        var reservedStatusOffset: CGFloat?
        for (origin, count) in fixtures {
            launch(["-v54.todayState=templateCard", "-v54.templateCount=\(count)"])
            XCTAssertTrue(app.buttons["我的模版"].firstMatch.waitForExistence(timeout: 15))
            if origin == "trainingHome" {
                let shelf = app.buttons["我的模版"].firstMatch
                for _ in 0..<8 {
                    if shelf.frame.minY >= 100 && shelf.frame.maxY < app.windows.firstMatch.frame.maxY - 160 { break }
                    let window = app.windows.firstMatch
                    let dy: CGFloat = shelf.frame.minY < 100 ? 0.68 : 0.42
                    window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.55))
                        .press(forDuration: 0.05, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: dy)))
                }
                XCTAssertTrue(shelf.isHittable, "模版切换按钮未进入可视区：\(shelf.frame)")
                shelf.tap()
            } else {
                openPlansFromTrainingHelp()
            }
            let identifier = "\(origin).template.edit.11111111-2222-3333-4444-555555555555"
            let card = app.buttons[identifier]
            for _ in 0..<12 {
                if card.exists && card.isHittable && card.frame.maxY < app.windows.firstMatch.frame.height - 150 { break }
                app.swipeUp()
            }
            XCTAssertTrue(card.isHittable)
            XCTAssertTrue(card.label.contains("已练 3 次"), "动作数不能代替整次模版训练次数")
            if count >= 4 { XCTAssertTrue(card.label.contains("中袋直线出杆")) }
            if count > 4 { XCTAssertTrue(card.label.contains("近台小角度进球")) }
            XCTAssertGreaterThanOrEqual(card.frame.minX, 0)
            XCTAssertLessThanOrEqual(card.frame.maxX, app.windows.firstMatch.frame.maxX)
            let cover = app.buttons["\(identifier).cover"]
            XCTAssertEqual(cover.frame.width, cover.frame.height, accuracy: 1, "封面必须保持正方形")
            let title = app.buttons["\(identifier).title"]
            XCTAssertTrue(title.exists)
            XCTAssertEqual(title.frame.maxY - 24, cover.frame.minY, accuracy: 1, "标题可见行与封面顶边对齐")
            let first = app.staticTexts["\(identifier).action.0"]
            XCTAssertTrue(first.exists)
            let menu = app.buttons["\(origin).template.menu.11111111-2222-3333-4444-555555555555"]
            XCTAssertTrue(menu.exists)
            // Hit targets extend into the top padding. The visible title
            // and menu remain a 24pt row, immediately above the first drill.
            XCTAssertEqual(title.frame.height, 44, accuracy: 1)
            XCTAssertGreaterThanOrEqual(menu.frame.height, 44)
            XCTAssertGreaterThanOrEqual(menu.frame.width, 44)
            XCTAssertFalse(title.frame.intersects(menu.frame))
            XCTAssertEqual(first.frame.minY, title.frame.maxY, accuracy: 1, "首行动作紧接标题按钮")
            XCTAssertLessThanOrEqual(first.frame.minY - cover.frame.minY, 25, "不得恢复 44 点的视觉标题空行")
            XCTAssertLessThanOrEqual(menu.frame.maxY, first.frame.minY + 1)
            let status = app.descendants(matching: .any)["\(identifier).status"].firstMatch
            XCTAssertTrue(status.exists)
            let statusOffset = status.frame.minY - first.frame.minY
            if count == 1 {
                actionAreaHeight = card.frame.height
                reservedStatusOffset = statusOffset
            }
            if count <= 6 {
                XCTAssertEqual(statusOffset, try XCTUnwrap(reservedStatusOffset), accuracy: 1,
                               "一行、两行、三行动作的标签均固定在第四行")
            }
            if count >= 3 {
                let second = app.staticTexts["\(identifier).action.1"]
                let third = app.staticTexts["\(identifier).action.2"]
                XCTAssertTrue(second.exists && third.exists)
                XCTAssertEqual(first.frame.minY, second.frame.minY, accuracy: 1, "先横着排第1、2个")
                XCTAssertGreaterThan(second.frame.minX, first.frame.maxX)
                XCTAssertEqual(first.frame.minX, third.frame.minX, accuracy: 1, "第3个回到左列")
                let rowHeight = third.frame.minY - first.frame.minY
                XCTAssertGreaterThan(rowHeight, first.frame.height)
                let extraRows: CGFloat = count <= 6 ? 0 : (count <= 8 ? 1 : 2)
                XCTAssertEqual(card.frame.height, try XCTUnwrap(actionAreaHeight) + extraRows * rowHeight,
                               accuracy: 1, "标签在6项以内固定第四行，7/8项第五行，9项第六行")
                let last = app.staticTexts["\(identifier).action.\(count - 1)"]
                XCTAssertTrue(last.exists, "不能丢掉末尾动作")
            }
            if count >= 5 {
                let fifth = app.staticTexts["\(identifier).action.4"]
                XCTAssertTrue(fifth.exists)
                XCTAssertEqual(first.frame.minX, fifth.frame.minX, accuracy: 1)
                XCTAssertGreaterThan(fifth.frame.minY, first.frame.maxY)
                XCTAssertLessThanOrEqual(fifth.frame.height, 20, "七字名称不能拆行")
                XCTAssertGreaterThanOrEqual(fifth.frame.width, 90, "七字名称不能压缩或截断")
            }
            if origin == "trainingHome" {
                let create = app.buttons["trainingHome.createTemplate"]
                XCTAssertTrue(create.exists)
                XCTAssertLessThan(create.frame.width, 180, "新建模版按钮应随内容收拢")
                XCTAssertGreaterThanOrEqual(create.frame.height, 44)
                XCTAssertEqual(create.frame.midX, app.windows.firstMatch.frame.midX, accuracy: 1)
            }
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = "template-\(origin)-\(count)-tree"
            tree.lifetime = .keepAlways
            add(tree)
            try capture("template-\(origin)-\(count)")
            card.tap()
            let editor = app.navigationBars["编辑模版"]
            XCTAssertTrue(editor.waitForExistence(timeout: 8))
            editor.buttons.firstMatch.tap()
            if origin == "planList" {
                XCTAssertTrue(app.navigationBars["训练计划"].waitForExistence(timeout: 8))
            }
            XCTAssertTrue(card.waitForExistence(timeout: 8))
            XCTAssertTrue(card.label.contains("已练 3 次"), "浏览编辑页不新增训练次数")
            if count == 1 {
                app.buttons["trainingHome.createTemplate"].tap()
                XCTAssertTrue(app.navigationBars["新建模版"].waitForExistence(timeout: 8))
                app.navigationBars.buttons.firstMatch.tap()
                XCTAssertTrue(card.waitForExistence(timeout: 8))
            }
        }
    }

    func testV57TemplateBodyEditsAndMenuAddsOnce() throws {
        for origin in ["trainingHome", "planList"] {
            launch(["-v54.todayState=templateOnly"])
            XCTAssertTrue(app.buttons["trainingHome.suggestion"].waitForExistence(timeout: 15))
            if origin == "trainingHome" {
                app.buttons["我的模版"].firstMatch.tap()
            } else {
                openPlansFromTrainingHelp()
            }
            let body = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "\(origin).template.edit.")).firstMatch
            for _ in 0..<12 {
                if body.exists && body.isHittable { break }
                app.swipeUp()
            }
            XCTAssertTrue(body.isHittable)
            body.tap()
            XCTAssertTrue(app.navigationBars["编辑模版"].waitForExistence(timeout: 8))
            try capture("v57-\(origin)-template-edit")
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(body.waitForExistence(timeout: 8))
            let menu = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "\(origin).template.menu.")).firstMatch
            if !menu.isHittable { app.swipeUp() }
            XCTAssertTrue(menu.isHittable)
            menu.tap()
            let add = app.buttons["加入今日安排"].firstMatch
            XCTAssertTrue(add.waitForExistence(timeout: 5), "仅打开模版编辑不能把模版加入队列")
            add.tap()
            let toast = app.staticTexts["已加入今日安排"].firstMatch
            // Menu dismissal can keep XCTest idle until the 1.6s toast expires.
            // The queue assertion below proves the add happened; require no lingering toast.
            XCTAssertTrue(toast.waitForNonExistence(timeout: 5), "加入成功提示必须自动消失")
            try capture("toast-\(origin)-dismissed")
            XCTAssertFalse(app.navigationBars["编辑模版"].exists, "菜单操作不能同时触发主体编辑")
            menu.tap()
            let already = app.buttons["已在今日安排"].firstMatch
            XCTAssertTrue(already.waitForExistence(timeout: 5))
            already.tap()
            if origin == "planList" { app.navigationBars.buttons.firstMatch.tap() }
            // Return to the top to inspect the persisted queue projection.
            for _ in 0..<6 {
                let title = app.staticTexts["trainingHome.todaySchedule"]
                if title.exists && title.isHittable { break }
                app.swipeDown()
            }
            let summary = app.descendants(matching: .any)["trainingHome.todaySummary"].firstMatch
            XCTAssertTrue(summary.waitForExistence(timeout: 8))
            XCTAssertTrue(summary.label.contains("0 / 1"), "重复菜单加入不能创建第二份课块：\(summary.label)")
            try capture("v57-\(origin)-template-added-once")
        }
    }

    func testV57PlanShelfShowsSavedStatesAndCanSwitch() throws {
        launch(["-v54.todayState=planStatuses"])
        let active = app.buttons["planPoster-plan_beginner"]
        let paused = app.buttons["planPoster-plan_accuracy"]
        XCTAssertTrue(active.waitForExistence(timeout: 15))
        for _ in 0..<6 {
            if active.isHittable && paused.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(active.label.contains("进行中"))
        XCTAssertTrue(paused.label.contains("已激活"))
        try capture("v57-plan-shelf-active-paused")
        paused.tap()
        let cta = app.buttons["planDetail.primaryCTA"]
        XCTAssertTrue(cta.waitForExistence(timeout: 8))
        XCTAssertEqual(cta.label, "切换到此计划")
        cta.tap()
        XCTAssertTrue(app.alerts.buttons["确定激活"].waitForExistence(timeout: 5))
        app.alerts.buttons["确定激活"].tap()
        expectation(for: NSPredicate(format: "label == %@", "编排今天"), evaluatedWith: cta)
        waitForExpectations(timeout: 10)
        app.navigationBars.buttons.firstMatch.tap()
        for _ in 0..<6 {
            if active.exists && active.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(active.label.contains("已激活"))
        XCTAssertTrue(paused.label.contains("进行中"))
        let completed = app.buttons["planPoster-plan_force"]
        for _ in 0..<8 {
            if completed.exists && completed.isHittable { break }
            app.swipeUp()
        }
        XCTAssertTrue(completed.isHittable)
        XCTAssertTrue(completed.label.contains("已完成"))
        try capture("v57-plan-shelf-completed")
    }

    func testTrainingTitleUsesPlanAndTemplateNames() throws {
        for (state, title) in [("single", "基本功"), ("partial", "赛前热身"), ("oneRemaining", "赛前热身")] {
            launch(["-v54.todayState=\(state)"])
            let start = app.buttons["trainingHome.startTraining"]
            XCTAssertTrue(start.waitForExistence(timeout: 15))
            start.tap()
            if state == "partial" {
                XCTAssertTrue(app.buttons["courseSelection.option.0"].waitForExistence(timeout: 5))
                XCTAssertFalse(app.buttons["courseSelection.option.2"].exists)
                app.buttons["courseSelection.option.0"].tap()
                app.buttons["courseSelection.start"].tap()
            }
            let heading = app.staticTexts["activeTraining.title"]
            XCTAssertTrue(heading.waitForExistence(timeout: 10))
            XCTAssertEqual(heading.label, title)
            try capture("training-title-\(state)")
        }
    }

    func testUnstartedFreeTrainingExitsWithoutNoteFlow() throws {
        launch(["-v54.todayState=freeCompleted"])
        let free = app.buttons["trainingHome.freeTraining"]
        XCTAssertTrue(free.waitForExistence(timeout: 15))
        free.tap()
        let add = app.buttons["添加中袋直线出杆"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        app.buttons["完成(1)"].tap()
        let end = app.buttons["activeTraining.end"]
        XCTAssertTrue(end.waitForExistence(timeout: 8))
        end.tap()
        let alert = app.alerts["退出训练？"]
        XCTAssertTrue(alert.waitForExistence(timeout: 5))
        XCTAssertTrue(alert.buttons["退出"].exists)
        try capture("unstarted-exit-confirm")
        alert.buttons["继续训练"].tap()
        XCTAssertTrue(end.waitForExistence(timeout: 5))
        end.tap()
        alert.buttons["退出"].tap()
        XCTAssertTrue(free.waitForExistence(timeout: 8))
        XCTAssertFalse(app.textViews["trainingNote.editor"].exists)
        XCTAssertFalse(app.buttons["minimizedTraining.resume"].exists)
        try capture("unstarted-returned-home")
    }

    func testV57MinimizedFreeTrainingRestoresSelection() throws {
        launch(["-v54.todayState=freeCompleted"])
        let free = app.buttons["trainingHome.freeTraining"]
        XCTAssertTrue(free.waitForExistence(timeout: 15))
        free.tap()
        XCTAssertTrue(app.navigationBars["选择训练动作"].waitForExistence(timeout: 8))
        let add = app.buttons["添加中袋直线出杆"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        add.tap()
        XCTAssertTrue(app.buttons["完成(1)"].waitForExistence(timeout: 5))
        app.buttons["完成(1)"].tap()
        let minimize = app.buttons["最小化训练"]
        XCTAssertTrue(minimize.waitForExistence(timeout: 8))
        minimize.tap()
        let resume = app.buttons["minimizedTraining.resume"]
        XCTAssertTrue(resume.waitForExistence(timeout: 8))
        XCTAssertFalse(free.exists, "有最小化训练时应保留唯一的恢复入口")
        try capture("v57-minimized-home")
        resume.tap()
        XCTAssertTrue(minimize.waitForExistence(timeout: 8))
        XCTAssertFalse(app.navigationBars["选择训练动作"].exists)
        let addMore = app.buttons["添加训练动作"].firstMatch
        XCTAssertTrue(addMore.waitForExistence(timeout: 8))
        addMore.tap()
        XCTAssertTrue(app.buttons["完成(1)"].waitForExistence(timeout: 8), "恢复应保留原来的动作选择")
        try capture("v57-minimized-restored-selection")
    }

    func testV79HistorySourceOpensActualLibraryPlayback() throws {
        // Preserve the iPad geometry observed after the preceding V52 suite.
        // Standalone reruns must not silently change this fixture to portrait.
        let isPad = UIDevice.current.userInterfaceIdiom == .pad
        if isPad { XCUIDevice.shared.orientation = .landscapeRight }
        launch(["-v54.todayState=libraryCompleted"])
        if isPad {
            let window = app.windows.firstMatch
            XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
                guard window.exists else { return false }
                let frame = window.frame
                return frame.height > 0 && frame.width > frame.height
            }, object: nil)], timeout: 10), .completed, "The actual iPad window must be landscape")
            XCTAssertGreaterThan(window.frame.width, window.frame.height)
        }
        app.switchTab(.training)
        XCTAssertTrue(app.buttons["trainingHome.freeTraining"].waitForExistence(timeout: 20))
        app.switchTab(.history)
        let row = app.buttons["history.drill"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15)); row.tap()
        let source = app.buttons["trainingDetail.sourceBreadcrumb"].firstMatch
        XCTAssertTrue(source.waitForExistence(timeout: 10)); XCTAssertTrue(source.isEnabled)
        XCTAssertTrue(source.label.contains("半台直线球")); try capture("v79-history-source")
        source.tap()
        let play = app.buttons["drillPlayButton"]
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "exists == true AND hittable == true"), object: play)], timeout: 20), .completed)
        XCTAssertFalse(source.exists, "The history detail sheet must release the destination")
        // On the iPad landscape baseline, XCTest reports the embedded play button
        // hittable while the fixed bottom action bar covers it. Make the actual
        // control visible before tapping, and prove playback really starts.
        let addToTraining = app.buttons["addToTrainingButton"].firstMatch
        let tryout = app.buttons["bottomTryoutButton"].firstMatch
        let scroll = app.scrollViews.firstMatch
        XCTAssertTrue(scroll.exists)
        func playIsUncovered() -> Bool {
            guard play.exists, play.isHittable, !play.frame.isEmpty,
                  app.windows.firstMatch.frame.contains(play.frame) else { return false }
            let footerTop = [addToTraining, tryout].filter { $0.exists }.map { $0.frame.minY }.min()
            return footerTop.map { play.frame.maxY < $0 - 16 } ?? false
        }
        for _ in 0..<8 {
            if playIsUncovered() { break }
            scroll.swipeUp(velocity: .slow)
        }
        let geometry = XCTAttachment(string: app.debugDescription)
        geometry.name = "v79-history-play-visible-geometry"
        geometry.lifetime = .keepAlways
        add(geometry)
        XCTAssertTrue(playIsUncovered(), "The playback control must be entirely above the fixed action bar")
        try capture("v79-history-before-play")
        play.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        XCTAssertFalse(app.navigationBars["加入训练"].exists, "The actual playback button must receive the tap")
        let step = app.staticTexts["drillScene.step"]
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "exists == true AND value IN %@", ["切换球形", "观察球形", "转镜中", "瞄准中", "球运动中", "杆间停留", "播放结束"]), object: step)], timeout: 8), .completed,
            "Playback must leave the waiting state after the visible button is tapped")
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate:
            NSPredicate(format: "value == '播放结束'"), object: step)], timeout: 90), .completed)
        XCTAssertEqual(play.label, "回放"); try capture("v79-history-library-playback")
    }

    func testHistoryKeepsFrozenSourceWhenLiveSourceDisappears() throws {
        launch(["-v54.historySource=official"])
        let breadcrumb = app.buttons["trainingDetail.sourceBreadcrumb"].firstMatch
        XCTAssertTrue(breadcrumb.waitForExistence(timeout: 15))
        XCTAssertTrue(breadcrumb.label.contains("官方计划"))
        XCTAssertTrue(breadcrumb.label.contains("基本功 · 第 1 阶段"))
        XCTAssertTrue(breadcrumb.label.contains("中袋直线出杆与底袋直线出杆"))
        XCTAssertTrue(breadcrumb.isEnabled)
        try capture("history-source-existing")

        launch(["-v54.historySource=deleted"])
        let deleted = app.buttons["trainingDetail.sourceBreadcrumb"].firstMatch
        XCTAssertTrue(deleted.waitForExistence(timeout: 15))
        XCTAssertTrue(deleted.label.contains("我的模版"))
        XCTAssertTrue(deleted.label.contains("赛前热身模版"))
        XCTAssertTrue(deleted.label.contains("来源已删除"))
        XCTAssertFalse(deleted.isEnabled)
        try capture("history-source-deleted")
    }

    private func assertScheduleHasAccessibleSource(_ text: String) throws {
        let schedule = app.descendants(matching: .any)["trainingHome.todaySchedule"].firstMatch
        XCTAssertTrue(schedule.waitForExistence(timeout: 12))
        XCTAssertTrue(app.descendants(matching: .any).matching(
            NSPredicate(format: "label CONTAINS %@", text)
        ).firstMatch.exists, "队列应可访问地表达 \(text)")
    }

    private func assertMultiItemDisclosureDoesNotStartTraining() throws {
        let start = app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01.start"].firstMatch
        XCTAssertFalse(start.exists, "多课时应默认折叠")

        let firstItem = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH 'trainingHome.scheduleItem.'")
        ).firstMatch
        XCTAssertTrue(firstItem.waitForExistence(timeout: 8))
        firstItem.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5), "轻点课时应展开详细内容")
        XCTAssertFalse(app.descendants(matching: .any)["activeTraining.timer"].exists, "展开课时不应直接开始训练")
        firstItem.tap()
        XCTAssertTrue(start.waitForNonExistence(timeout: 5), "再次轻点应折叠详细内容")
    }

    func testCourseSelectionAddOnlyAndSingleStart() throws {
        launch(["-v54.todayState=suggestion"])
        let suggestion = app.buttons["trainingHome.suggestion"]
        XCTAssertTrue(suggestion.waitForExistence(timeout: 15))
        suggestion.tap()
        let add = app.buttons["trainingHome.suggestion.start"]
        XCTAssertTrue(add.waitForExistence(timeout: 5))
        XCTAssertEqual(add.label, "加入今日安排")
        add.tap()
        XCTAssertTrue(app.buttons["trainingHome.scheduleItem.plan_beginner.stage01.lesson01"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.staticTexts["activeTraining.title"].exists)
        try capture("add-only")
        app.buttons["trainingHome.startTraining"].tap()
        XCTAssertTrue(app.staticTexts["activeTraining.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["activeTraining.title"].label, "基本功")
        XCTAssertFalse(app.buttons["courseSelection.start"].exists)
        try capture("single-start")
    }

    func testCourseSelectionCancelSubsetOrderAndConcatenation() throws {
        launch(["-v54.todayState=mixed"])
        let primary = app.buttons["trainingHome.startTraining"]
        XCTAssertTrue(primary.waitForExistence(timeout: 15))
        primary.tap()
        let start = app.buttons["courseSelection.start"]
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(start.isEnabled)
        try capture("selection-empty")
        app.buttons["courseSelection.option.0"].tap()
        app.buttons["courseSelection.cancel"].tap()
        XCTAssertTrue(primary.waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["activeTraining.title"].exists)
        primary.tap()
        XCTAssertTrue(start.waitForExistence(timeout: 5))
        XCTAssertFalse(start.isEnabled, "取消后不保留未确认的选择")
        app.buttons["courseSelection.option.0"].tap()
        app.buttons["courseSelection.option.1"].tap()
        app.buttons["courseSelection.reorder.1"].tap()
        app.buttons["上移"].tap()
        XCTAssertTrue(app.buttons["courseSelection.option.0"].label.contains("赛前热身"))
        XCTAssertEqual(start.label, "开始训练（2 项）")
        try capture("selection-ordered")
        start.tap()
        XCTAssertTrue(app.staticTexts["activeTraining.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["activeTraining.title"].label, "连续训练 · 2 项")
        XCTAssertTrue(app.staticTexts["半台直线球"].firstMatch.exists)
        try capture("combined-training")
    }

    func testCourseSelectionOneChoiceKeepsSingleCourseTitle() throws {
        launch(["-v54.todayState=mixed"])
        let primary = app.buttons["trainingHome.startTraining"]
        XCTAssertTrue(primary.waitForExistence(timeout: 15))
        primary.tap()
        XCTAssertTrue(app.buttons["courseSelection.option.1"].waitForExistence(timeout: 5))
        app.buttons["courseSelection.option.1"].tap()
        app.buttons["courseSelection.start"].tap()
        XCTAssertTrue(app.staticTexts["activeTraining.title"].waitForExistence(timeout: 10))
        XCTAssertEqual(app.staticTexts["activeTraining.title"].label, "赛前热身")
        try capture("single-selection")
    }

    private func launch(_ args: [String]) {
        app?.terminate()
        let appearance = (ProcessInfo.processInfo.environment["V54_APPEARANCE"]
            ?? ProcessInfo.processInfo.environment["TEST_RUNNER_V54_APPEARANCE"]) == "dark"
            ? "-v54.forceDark" : "-v54.forceLight"
        app = XCUIApplication.launchClean(extraArgs: [
            "-forcePremium", "-v50.inMemoryStore", appearance,
        ] + args)
    }

    private func capture(_ name: String) throws {
        let screenshot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        guard let path = ProcessInfo.processInfo.environment["V54_SHOT_DIR"]
            ?? ProcessInfo.processInfo.environment["TEST_RUNNER_V54_SHOT_DIR"] else { return }
        let directory = URL(fileURLWithPath: path, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try screenshot.pngRepresentation.write(
            to: directory.appendingPathComponent("\(name).png"), options: .atomic
        )
    }
}


/// Verifies complete card visibility and the initially low shelf anchor.
/// These cover geometry not established by partial-card isHittable assertions.
final class V57HomeSupplementUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testFreeTrainingFloatsOverScrollablePlans() throws {
        launch("empty")
        let free = app.buttons["trainingHome.freeTraining"]
        XCTAssertTrue(free.waitForExistence(timeout: 15))
        let plans = app.scrollViews.containing(.button, identifier: "planPoster-plan_beginner").firstMatch
        XCTAssertTrue(plans.waitForExistence(timeout: 8))
        capture("home-free-first")
        XCTAssertGreaterThanOrEqual(plans.frame.maxY, free.frame.maxY)
        try revealCompleteCard(app.buttons["planPoster-plan_fullskill"])
        capture("home-free-last")
        free.tap()
        let picker = app.buttons["drillPicker.done"].firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 8) || app.buttons["添加训练动作"].firstMatch.exists)
    }

    func testCompletedBadgeAndLastPlanAreFullyReachable() throws {
        launch("planStatuses")
        let completed = app.buttons["planPoster-plan_force"]
        try revealCompleteCard(completed)
        XCTAssertTrue(completed.label.contains("已完成"))
        capture("v57-completed-full-card")

        let lastPlan = app.buttons["planPoster-plan_fullskill"]
        try revealCompleteCard(lastPlan)
        XCTAssertFalse(lastPlan.frame.intersects(primaryAction.frame),
                       "滚动到底部时，最后卡片必须能完全避开悬浮按钮")
        capture("v57-last-plan-above-primary")
        lastPlan.tap()
        XCTAssertTrue(app.buttons["planDetail.primaryCTA"].waitForExistence(timeout: 10))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(lastPlan.waitForExistence(timeout: 10))
        XCTAssertTrue(lastPlan.isHittable, "详情返回后末尾卡片仍应可达")
        capture("v57-last-plan-return")
    }

    func testLowShelfFilterAndEmptyTemplateKeepAnchor() throws {
        launch("empty")
        let official = app.buttons["官方计划"].firstMatch
        let beginner = app.buttons["filterChip_入门"].firstMatch
        XCTAssertTrue(official.waitForExistence(timeout: 15))
        let templates = app.buttons["我的模版"].firstMatch
        let controls = [official, beginner, templates]
        // Establish the anchor only after every control is exposed. XCTest
        // otherwise scrolls an obscured tab into view before delivering its tap.
        func controlsAreExposed() -> Bool {
            controls.allSatisfy {
                $0.exists && $0.isHittable
                    && $0.frame.maxY <= primaryAction.frame.minY
            }
        }
        for _ in 0..<10 {
            if controlsAreExposed() { break }
            dragContent(upBy: app.windows.firstMatch.frame.height * 0.12)
        }
        XCTAssertTrue(controlsAreExposed(), "先露出所有操作控件，再记录筛选锚点")
        let y = official.frame.minY
        capture("v57-low-shelf-before")
        beginner.tap()
        XCTAssertEqual(official.frame.minY, y, accuracy: 2)
        capture("v57-low-shelf-few")
        app.buttons["filterChip_全部"].firstMatch.tap()
        XCTAssertEqual(official.frame.minY, y, accuracy: 2)
        capture("v57-low-shelf-many")
        app.buttons["我的模版"].firstMatch.tap()
        XCTAssertTrue(app.buttons["新建模版"].waitForExistence(timeout: 5))
        XCTAssertEqual(official.frame.minY, y, accuracy: 2)
        capture("v57-low-shelf-empty")
        official.tap()
        XCTAssertEqual(official.frame.minY, y, accuracy: 2)
    }

    private var primaryAction: XCUIElement {
        let free = app.buttons["trainingHome.freeTraining"]
        return free.exists ? free : app.buttons["trainingHome.startTraining"]
    }

    private func revealCompleteCard(_ card: XCUIElement) throws {
        let window = app.windows.firstMatch
        XCTAssertTrue(primaryAction.waitForExistence(timeout: 15))
        let top = app.buttons["trainingHome.moreMenu"].frame.maxY
        let bottom = primaryAction.frame.minY
        let available = CGRect(x: window.frame.minX, y: top,
                               width: window.frame.width, height: bottom - top)
        XCTAssertGreaterThan(available.height, 0)
        for _ in 0..<16 {
            if card.exists {
                let frame = card.frame
                if frame.minY >= available.minY && frame.maxY <= available.maxY {
                    XCTAssertTrue(card.isHittable)
                    return
                }
                let distance = frame.midY - available.midY
                let bound = available.height / 3
                dragContent(upBy: min(bound, max(-bound, distance)))
            } else {
                dragContent(upBy: available.height / 3)
            }
        }
        XCTFail("无法完整显示卡片：\(card.identifier)，frame=\(card.frame)，可用范围=\(available)")
    }

    private func dragContent(upBy distance: CGFloat) {
        let window = app.windows.firstMatch
        let frame = window.frame
        let startY = frame.midY + distance / 2
        let endY = frame.midY - distance / 2
        window.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.width / 2, dy: startY - frame.minY))
            .press(forDuration: 0.1, thenDragTo:
                window.coordinate(withNormalizedOffset: .zero)
                    .withOffset(CGVector(dx: frame.width / 2, dy: endY - frame.minY)))
    }

    private func launch(_ fixture: String) {
        let dark = (ProcessInfo.processInfo.environment["TEST_RUNNER_V54_APPEARANCE"]
            ?? ProcessInfo.processInfo.environment["V54_APPEARANCE"]) == "dark"
        app = XCUIApplication.launchClean(extraArgs: [
            "-forcePremium", "-v50.inMemoryStore", dark ? "-v54.forceDark" : "-v54.forceLight",
            "-v54.todayState=\(fixture)",
        ])
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

final class V57PlanDetailUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws { continueAfterFailure = false }

    func testSingleFormationOpensAndReturnsToSameLesson() {
        launch("plan_beginner")
        let day = app.staticTexts["planLessonDay-plan_beginner.stage01.lesson01"]
        reveal(day)
        XCTAssertEqual(day.label, "第 1 天")
        XCTAssertEqual(app.staticTexts["planLessonTitle-plan_beginner.stage01.lesson01"].label,
                       "中底袋直线出杆")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "围绕")).firstMatch.exists)
        let row = app.buttons["planDrillRow-drill_c012"].firstMatch
        reveal(row)
        let y = row.frame.minY
        capture("v57-plan-single-before")
        row.tap()
        XCTAssertTrue(app.buttons["addToTrainingButton"].waitForExistence(timeout: 15))
        capture("v57-plan-single-detail")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(row.frame.minY, y, accuracy: 2)
        capture("v57-plan-single-return")
    }

    func testMultiFormationKeepsCollapsedDoseAfterDetailReturn() {
        launch("plan_separation")
        let toggle = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND identifier CONTAINS %@",
            "planDrillDoseToggle-", "drill_c026")).firstMatch
        reveal(toggle)
        XCTAssertEqual(toggle.value as? String, "已展开")
        let header = app.buttons["planDrillRow-drill_c026"].firstMatch
        let titleTop = header.frame.minY
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "已收起")
        XCTAssertEqual(header.frame.minY, titleTop, accuracy: 2, "折叠只改变详情高度，不移动标题")
        let row = app.buttons["planDrillRow-drill_c026"].firstMatch
        reveal(row)
        let y = row.frame.minY
        capture("v57-plan-multi-collapsed")
        row.tap()
        XCTAssertTrue(app.buttons["addToTrainingButton"].waitForExistence(timeout: 15))
        capture("v57-plan-multi-detail")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "已收起")
        XCTAssertEqual(row.frame.minY, y, accuracy: 2)
        capture("v57-plan-multi-return")
        let collapsedTop = row.frame.minY
        toggle.tap()
        XCTAssertEqual(toggle.value as? String, "已展开")
        XCTAssertEqual(row.frame.minY, collapsedTop, accuracy: 2, "展开不移动标题和球形数量")
        capture("v57-plan-multi-expanded")
        let detail = app.buttons["planDrillRow-drill_c026"].firstMatch
        reveal(detail)
        detail.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            .withOffset(CGVector(dx: -5, dy: 0)).tap()
        XCTAssertTrue(app.buttons["addToTrainingButton"].waitForExistence(timeout: 15))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "已展开")
        capture("v57-plan-multi-expanded-return")
    }

    func testStageDaysAndCollapsedStagesSurviveReturn() {
        launch("plan_beginner")
        for ordinal in 1...3 {
            let stageID = String(format: "plan_beginner.stage%02d", ordinal)
            let firstDay = app.staticTexts["planLessonDay-\(stageID).lesson01"]
            reveal(firstDay)
            XCTAssertEqual(firstDay.label, "第 1 天")
            let lastDay = app.staticTexts["planLessonDay-\(stageID).lesson03"]
            XCTAssertEqual(lastDay.label, "第 3 天")
            capture("v57-plan-stage-\(ordinal)")
            if ordinal < 3 {
                let stage = app.buttons["planStage-\(stageID)"]
                // The header is just above the first lesson; reveal it with a
                // small downward drag if it has moved above the viewport.
                if !stage.isHittable {
                    app.swipeDown()
                }
                stage.tap()
                XCTAssertEqual(stage.value as? String, "已收起")
            }
        }
        let row = app.buttons["planDrillRow-drill_c001"].firstMatch
        reveal(row)
        row.tap()
        XCTAssertTrue(app.buttons["addToTrainingButton"].waitForExistence(timeout: 15))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(app.buttons["planDetail.primaryCTA"].waitForExistence(timeout: 10))
        for ordinal in 1...2 {
            let id = String(format: "planStage-plan_beginner.stage%02d", ordinal)
            XCTAssertEqual(app.buttons[id].value as? String, "已收起")
        }
        capture("v57-plan-stages-return")
    }

    func testLockedDrillReturnsToPlanWithoutUnlocking() {
        launch("plan_accuracy3", premium: false)
        let row = app.buttons["planDrillRow-drill_c076"].firstMatch
        reveal(row)
        row.tap()
        XCTAssertTrue(app.buttons["unlockProButton"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["addToTrainingButton"].exists)
        capture("v57-plan-locked-detail")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        capture("v57-plan-locked-return")
    }

    func testUnavailableDrillShowsMessageAndReturnsToPlan() {
        launch("plan_beginner", extra: ["-v57.missingPlanDrill"])
        let row = app.buttons["planDrillRow-v57-missing-drill"].firstMatch
        reveal(row)
        XCTAssertTrue(row.label.contains("动作暂不可用"))
        row.tap()
        XCTAssertTrue(app.staticTexts["动作暂不可用"].waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["addToTrainingButton"].exists)
        capture("v57-plan-unavailable-detail")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        capture("v57-plan-unavailable-return")
    }

    private var planAction: XCUIElement {
        let standard = app.buttons["planDetail.primaryCTA"]
        return standard.exists ? standard : app.buttons["解锁此计划"]
    }

    private func reveal(_ element: XCUIElement) {
        let window = app.windows.firstMatch
        for _ in 0..<24 {
            let bar = app.navigationBars.firstMatch
            let top = bar.exists ? bar.frame.maxY : window.frame.minY
            let bottom = planAction.frame.minY
            if element.exists && element.isHittable
                && element.frame.minY >= top && element.frame.maxY <= bottom { return }
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                .press(forDuration: 0.1, thenDragTo:
                    window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)))
        }
        XCTFail("无法露出目标：\(element.identifier)，\(element.frame)")
    }

    private func launch(_ plan: String, premium: Bool = true, extra: [String] = []) {
        let dark = (ProcessInfo.processInfo.environment["V54_APPEARANCE"]
            ?? ProcessInfo.processInfo.environment["TEST_RUNNER_V54_APPEARANCE"]) == "dark"
        app = XCUIApplication.launchClean(extraArgs: [
            premium ? "-forcePremium" : "-forceNonPremium", "-v50.inMemoryStore", dark ? "-v54.forceDark" : "-v54.forceLight",
            "-deeplink.planDetail=\(plan)",
        ] + extra)
        XCTAssertTrue(app.staticTexts["planLessonDay-\(plan).stage01.lesson01"].waitForExistence(timeout: 15))
        XCTAssertTrue(planAction.exists)
    }

    private func capture(_ name: String) {
        let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        item.name = name
        item.lifetime = .keepAlways
        add(item)
    }
}

final class V57PracticeLibraryUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        super.setUp()
        continueAfterFailure = false
    }

    func testSavedEntriesRefreshLibraryWithoutChangingDrillIDSet() {
        launch()
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 15))
        search.tap()
        search.typeText("厚球分离角控制")
        let card = app.buttons["drillCard_drill_c026"]
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        assertCount(0, card: card)
        capture("v57-count-zero")
        app.buttons["v57.saveEntry"].tap()
        assertCount(1, card: card)
        capture("v57-count-one")
        app.buttons["v57.saveEntry"].tap()
        assertCount(2, card: card)
        capture("v57-count-two")
        app.buttons["v57.deleteEntry"].tap()
        assertCount(1, card: card)
        app.buttons["v57.deleteEntry"].tap()
        assertCount(0, card: card)
        XCTAssertFalse(app.staticTexts["v57.fixtureError"].exists)
        capture("v57-count-deleted")
    }

    func testFilterMenuHasNoCompletedOption() {
        launch()
        let menu = app.buttons["badgeFilterMenu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 15))
        menu.tap()
        XCTAssertTrue(app.staticTexts["动作类型"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["已完成"].exists)
        capture("v57-count-filter-menu")
    }

    func testThousandSavedEntriesExposeTheFullCount() {
        launch(extra: ["-v57.practiceCount=1000"])
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 15))
        search.tap()
        search.typeText("厚球分离角控制")
        let card = app.buttons["drillCard_drill_c026"]
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        assertCount(1000, card: card)
        XCTAssertFalse(app.staticTexts["v57.fixtureError"].exists)
        capture("v57-count-thousand")
    }

    func testPrimaryAddActionUsesTodaySheetAndDoesNotCountAsPractice() {
        launch()
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 15))
        search.tap()
        search.typeText("厚球分离角控制")
        let card = app.buttons["drillCard_drill_c026"]
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        let add = app.buttons["addToTrainingButton"]
        XCTAssertTrue(add.waitForExistence(timeout: 15))
        capture("v57-count-primary-add")
        add.tap()
        let today = app.buttons["addToTodayTrainingRow"]
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        capture("v57-count-add-sheet")
        today.tap()
        XCTAssertTrue(app.staticTexts["已加入今日安排"].waitForExistence(timeout: 5))
        // A second service call must see the previously persisted queue item.
        add.tap()
        XCTAssertTrue(today.waitForExistence(timeout: 5))
        today.tap()
        XCTAssertTrue(app.staticTexts["已在今日安排"].waitForExistence(timeout: 5))
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 10))
        assertCount(0, card: card)
        capture("v57-count-queued-not-practiced")
    }

    private func assertCount(_ count: Int, card: XCUIElement) {
        let label = "已练 \(count) 次"
        let labels = [label, "已练 \(count.formatted(.number)) 次"]
        let predicate = NSPredicate { _, _ in
            if count == 0 {
                return !card.label.contains("已练")
                    && !card.descendants(matching: .any)
                        .matching(identifier: "drillCardPracticedBadge").firstMatch.exists
            }
            return labels.contains(where: { card.label.contains($0) })
                || card.descendants(matching: .any)
                    .matching(NSPredicate(format: "label IN %@", labels)).firstMatch.exists
        }
        XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: predicate, object: nil)],
                                     timeout: 5), .completed, "动作卡应展示完整次数 \(count)")
    }

    private func launch(extra: [String] = []) {
        let env = ProcessInfo.processInfo.environment
        let dark = (env["V54_APPEARANCE"] ?? env["TEST_RUNNER_V54_APPEARANCE"]) == "dark"
        app = XCUIApplication.launchClean(extraArgs: [
            "-forcePremium", "-v50.inMemoryStore", "-v57.practiceCountFixture",
            dark ? "-v54.forceDark" : "-v54.forceLight",
        ] + extra)
    }

    private func capture(_ name: String) {
        let item = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        item.name = name
        item.lifetime = .keepAlways
        add(item)
    }
}

/// Shared Pro badges must agree with the entitlement used by feature gates.
final class ProBadgeEntitlementUITests: XCTestCase {
    private var app: XCUIApplication!
    private var stateName = ""

    override func setUpWithError() throws { continueAfterFailure = false }

    func testFreeBadgesAndPlanGate() throws { try verifyScreens(premium: false) }
    func testPurchasedBadgesAndPlanAccess() throws { try verifyScreens(premium: true) }

    func testLogoutClosesProBadgeWithoutRelaunch() {
        app = XCUIApplication.launchClean(extraArgs: [
            "-forcePremium", "-v53.authenticatedProfileFixture",
            "-v50.inMemoryStore", "-v54.forceLight", "-v54.todayState=empty"
        ])
        app.switchTab(.history)
        app.buttons["统计"].tap()
        let badge = app.descendants(matching: .any)["proBadge"].firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 15))
        XCTAssertEqual(badge.value as? String, "已解锁")
        stateName = "before-logout"
        capture("statistics")

        app.switchTab(.profile)
        let logout = app.buttons["退出登录"]
        reveal(logout)
        logout.tap()
        XCTAssertTrue(logout.waitForNonExistence(timeout: 15))
        app.switchTab(.history)
        app.buttons["统计"].tap()
        XCTAssertTrue(badge.waitForExistence(timeout: 15))
        XCTAssertEqual(badge.value as? String, "未解锁")
        stateName = "after-logout"
        capture("statistics")
    }

    private func verifyScreens(premium: Bool) throws {
        stateName = premium ? "purchased" : "free"
        let args = [premium ? "-forcePremium" : "-forceNonPremium",
                    "-v50.inMemoryStore", "-v54.forceLight", "-v54.todayState=empty"]
        app = XCUIApplication.launchClean(extraArgs: args)
        let homeCard = app.buttons["planPoster-plan_force"]
        reveal(homeCard)
        capture("home-plans")

        app = XCUIApplication.launchClean(extraArgs: args)
        let allPlans = app.buttons["好友"]
        XCTAssertTrue(allPlans.waitForExistence(timeout: 15))
        allPlans.tap()
        let listCard = app.buttons["planListPoster-plan_force"]
        reveal(listCard)
        capture("plan-list")
        listCard.tap()
        let badge = app.descendants(matching: .any)["proBadge"].firstMatch
        XCTAssertTrue(badge.waitForExistence(timeout: 15))
        XCTAssertEqual(badge.value as? String, premium ? "已解锁" : "未解锁")
        let navigation = app.navigationBars.firstMatch
        XCTAssertTrue(navigation.exists)
        XCTAssertGreaterThan(badge.frame.midX, app.windows.firstMatch.frame.width * 0.65)
        XCTAssertLessThanOrEqual(badge.frame.maxY, navigation.frame.maxY + 1)
        if premium {
            XCTAssertTrue(app.buttons["planDetail.primaryCTA"].exists)
        } else {
            XCTAssertTrue(app.buttons["解锁此计划"].exists)
        }
        capture("plan-detail")
        app.navigationBars.buttons.firstMatch.tap()
        app.navigationBars.buttons.firstMatch.tap()

        app.switchTab(.drillLibrary)
        let search = app.textFields["librarySearchField"]
        XCTAssertTrue(search.waitForExistence(timeout: 15))
        search.tap()
        search.typeText("全力度走位综合\n")
        let drill = app.buttons["drillCard_drill_c051"]
        XCTAssertTrue(drill.waitForExistence(timeout: 15))
        capture("drill-library")

        app.switchTab(.angle)
        let practice = app.buttons["分离角图谱"]
        reveal(practice)
        capture("practice")

        app.switchTab(.history)
        app.buttons["统计"].tap()
        let statsBadge = app.descendants(matching: .any)["proBadge"].firstMatch
        XCTAssertTrue(statsBadge.waitForExistence(timeout: 10))
        XCTAssertEqual(statsBadge.value as? String, premium ? "已解锁" : "未解锁")
        capture("statistics")
    }

    private func reveal(_ element: XCUIElement) {
        for _ in 0..<12 {
            if element.exists && element.isHittable
                && element.frame.maxY < app.windows.firstMatch.frame.maxY - 110 { return }
            app.swipeUp()
        }
        XCTFail("Cannot reveal \(element.identifier)")
    }

    private func capture(_ page: String) {
        let screenshot = XCUIScreen.main.screenshot()
        let item = XCTAttachment(screenshot: screenshot)
        item.name = "pro-\(stateName)-\(page)"
        item.lifetime = .keepAlways
        add(item)
        let directory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .deletingLastPathComponent().appendingPathComponent("output/pro-lock-unification/screenshots")
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try screenshot.pngRepresentation.write(to: directory.appendingPathComponent("pro-\(stateName)-\(page).png"))
        } catch { XCTFail("Screenshot write failed: \(error)") }
    }
}


extension XCUIApplication {
    /// A native disclosure can expose either a single named button or a cell
    /// with a tappable label and a non-hittable system status indicator.
    func openScheduleQuestion(_ title: String, file: StaticString = #filePath, line: UInt = #line) {
        let button = buttons[title].firstMatch
        if button.exists && button.isHittable {
            button.tap()
            return
        }
        let row = cells.containing(.staticText, identifier: title).firstMatch
        let label = row.staticTexts[title].firstMatch
        guard label.waitForExistence(timeout: 5), row.frame.intersects(label.frame) else {
            return XCTFail("Missing schedule question: " + title, file: file, line: line)
        }
        let snapshot = XCTAttachment(string: row.debugDescription)
        snapshot.name = "schedule-question-row"
        snapshot.lifetime = .keepAlways
        XCTContext.runActivity(named: "Schedule question") { $0.add(snapshot) }
        if label.isHittable {
            label.tap()
        } else if row.isHittable {
            row.tap()
        } else {
            XCTFail("Schedule question cannot be tapped: " + title, file: file, line: line)
        }
    }
}

extension V54ScheduleUITests {
    @MainActor
    func testRatesTutorialReturnsToScoredPausedSet() {
        XCUIDevice.shared.orientation = .portrait
        let session = XCUIApplication.launchClean(extraArgs: [
            "-app.language.v1", "zh-Hans", "-v54.forceLight", "-v50.inMemoryStore",
            "-forcePremium", "-v54.todayState=single", "-languagePilot.lesson", "-profile.fixtureOffline"
        ], environment: ["CUEPHYS_ACCOUNT_FIXTURE_ID": "rates-" + UUID().uuidString])
        app = session
        defer { session.terminate() }

        func record(_ name: String) {
            let image = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
            let tree = XCTAttachment(string: session.debugDescription)
            image.name = name
            tree.name = name + "-tree"
            for item in [image, tree] {
                item.lifetime = .keepAlways
                add(item)
            }
        }
        let lesson = "trainingHome.scheduleItem.plan_beginner.stage03.lesson01"
        XCTAssertTrue(session.buttons["trainingHome.startTraining"].firstMatch.waitForExistence(timeout: 15))
        for id in [lesson, lesson + ".start"] {
            let control = session.buttons[id].firstMatch
            XCTAssertTrue(control.waitForExistence(timeout: 10))
            revealTodayRow(control)
            control.tap()
        }
        let drill = session.buttons.matching(NSPredicate(format: "label CONTAINS %@", "0/105")).firstMatch
        XCTAssertTrue(drill.waitForExistence(timeout: 10))
        XCTAssertTrue(drill.label.contains("定杆停点"))
        drill.tap()
        let progress = session.staticTexts["activeTrainingSetProgress"].firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 10))
        let timer = session.buttons["activeTraining.timerToggle"].firstMatch
        XCTAssertEqual(timer.label, "暂停计时")
        timer.tap()
        let made = session.textFields["杆1进球"].firstMatch
        XCTAssertTrue(made.waitForExistence(timeout: 8))
        made.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        let digit = session.buttons["setNumberKeyboard.2"].firstMatch
        XCTAssertTrue(digit.waitForExistence(timeout: 5))
        digit.tap()
        // Move focus instead of confirming the set and advancing to the next one.
        let note = session.textViews["drillNote.editor"].firstMatch
        XCTAssertTrue(note.waitForExistence(timeout: 5))
        note.tap()
        let dismiss = session.buttons["drillNote.dismissKeyboard"].firstMatch
        XCTAssertTrue(dismiss.waitForExistence(timeout: 5))
        dismiss.tap()
        XCTAssertTrue(digit.waitForNonExistence(timeout: 5))

        let guide = session.buttons["training.tutorial.open"].firstMatch
        func verifyDraft() {
            XCTAssertTrue(guide.waitForExistence(timeout: 8))
            XCTAssertTrue(guide.isHittable)
            XCTAssertEqual(guide.label, "定杆停点, 0/7 组, 2/105 球")
            XCTAssertEqual(progress.label, "第 1/7 杆")
            XCTAssertEqual(timer.label, "继续计时")
            XCTAssertEqual(made.value as? String, "2")
            XCTAssertEqual(session.textFields["杆1总球"].firstMatch.value as? String, "15")
        }
        verifyDraft()
        record("rates-guide-before")
        guide.tap()
        let close = session.buttons["training.tutorial.close"].firstMatch
        XCTAssertTrue(close.waitForExistence(timeout: 10))
        XCTAssertTrue(session.navigationBars["定杆停点"].firstMatch.waitForExistence(timeout: 5))
        let paragraphs = session.staticTexts.matching(identifier: "tutorialSection_技术原理")
        XCTAssertTrue(paragraphs.firstMatch.waitForExistence(timeout: 5))
        XCTAssertGreaterThan(paragraphs.count, 1)
        record("rates-guide-article")
        close.tap()
        XCTAssertTrue(close.waitForNonExistence(timeout: 8))
        verifyDraft()
        record("rates-guide-return")
    }
}
