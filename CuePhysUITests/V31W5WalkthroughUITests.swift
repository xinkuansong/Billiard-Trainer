import XCTest

/// 问题集合 v31 W5 收尾走查：模拟器实跑取证。
///
/// 覆盖五类界面（截图落 `build/v31-w5-screenshots/`）：
/// 1. 动作库列表：按主分类分组 + 副分类筛选命中（契约 §3.3）；
/// 2. drill 详情：主徽章 + 副分类次徽章 + 规格行剂量文案；
/// 3. 多球形训练展开：录入界面逐组球形（`drill_c042` 逐球形球数异构 10/5）；
/// 4. 官方计划「今日安排」：W3a 与 W3b 各一份（取免费计划——付费计划未订阅时
///    详情页只给前几周预览、无法激活，见 `PlanDetailView` 的 `isPremiumLocked` 分支）；
/// 5. 自定义计划构建器：轮数 stepper + 只读派生球数。
///
/// 方法名带序号以固定执行顺序：自由训练需要「无激活计划」，故必须排在计划激活之前。
final class V31W5WalkthroughUITests: XCTestCase {

    private var outDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()   // CuePhysUITests/
        .deletingLastPathComponent()   // <repo root>
        .appendingPathComponent("build/v31-w5-screenshots", isDirectory: true)

    var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = true
        do {
            try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        } catch let error as CocoaError where error.code == .fileWriteNoPermission {
            // On a sandboxed runner the source directory belongs to the build host.
            // Keep the usual XCTest attachments and store auxiliary dumps locally.
            outDir = FileManager.default.temporaryDirectory
                .appendingPathComponent("v31-w5-" + UUID().uuidString, isDirectory: true)
            try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
        }
        app = XCUIApplication.launchClean()
    }

    // MARK: - 1/2. 动作库分组、副分类筛选、drill 详情

    func test01_drillLibraryGroupingFilterAndDetail() throws {
        app.switchTab(.drillLibrary)
        sleep(4)
        snap("01-library-grouped-by-primary-category")

        let positioning = app.descendants(matching: .any)["sidebar_走位"]
        guard positioning.waitForExistence(timeout: 8) else {
            snap("02x-no-sidebar")
            dumpHierarchy("02x-no-sidebar")
            XCTFail("动作库应有「走位」分类入口")
            return
        }
        positioning.tap()
        sleep(2)
        snap("02-library-positioning-filter-secondary-hit")
        dumpHierarchy("02-library-positioning-filter")

        // c046「控力走位」主分类 forceControl、副分类 positioning ⇒ 命中筛选、
        // 但仍分在「控力」分节下（统计只记主分类）。
        // 失败机理（v39 W6）：课名「圈」无原文，改为「链」。
        XCTAssertTrue(app.staticTexts["控力"].waitForExistence(timeout: 6),
                      "按走位筛选后应出现副分类命中的「控力」分节")

        // c018/c020/c021（杆法）、c030/c031（分离角）、c046（控力）都是靠副分类命中的跨类条目。
        // 按网格顺序（走位 → 控力）依次打开，避免返回后还要反向滚动。
        try openDrillDetail(drillId: "drill_c042", named: "初级蛇彩", tag: "03")
        try openDrillDetail(drillId: "drill_c046", named: "控力走位", tag: "04")
    }

    // MARK: - 3. 多球形训练展开（异构球数）

    func test02_freeTrainingMultiFormationExpansion() throws {
        app.switchTab(.training)
        sleep(4)

        guard tapLabel("开始训练", timeout: 10) || tapLabel("自由记录", timeout: 5) else {
            snap("05x-no-free-entry")
            dumpHierarchy("05x-no-free-entry")
            XCTFail("训练首页应有自由训练入口（需无激活计划）")
            return
        }
        sleep(3)

        try addDrill(named: "初级蛇彩", tag: "05a")
        sleep(2)
        if tapLabel("切换到单项视图", timeout: 6) { sleep(3) }
        snap("05-record-c042-formation-groups")
        dumpHierarchy("05-record-c042")

        // v34 后续：预设组的球形锁定为静态列（不可改选），球形并入行辅助功能标签
        // 「…, 球形：球形N」；手动加组才有「第N组球形：」菜单。两者都含「球形：」。
        let formationCells = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '球形：'"))
        XCTAssertGreaterThanOrEqual(formationCells.count, 2,
                                    "多球形 drill 每一组都应带球形")
        for index in 0..<formationCells.count {
            XCTAssertFalse(formationCells.element(boundBy: index).label.contains("未选择"),
                           "第 \(index + 1) 组未预填球形")
        }

        abandonTraining()
    }

    // MARK: - 4. 官方计划「今日安排」

    func test03_officialPlanTodaySchedule_W3a_accuracy() throws {
        try activatePlanAndSnapSchedule(planName: "准度专项", tag: "06")
    }

    func test04_officialPlanTodaySchedule_W3b_beginner() throws {
        try activatePlanAndSnapSchedule(planName: "新手入门计划", tag: "07")
    }

    // MARK: - 5. 自定义计划构建器

    func test05_customPlanBuilderRoundsStepper() throws {
        continueAfterFailure = false
        app.terminate()
        app = XCUIApplication.launchClean(extraArgs: [
            "-v50.inMemoryStore", "-app.language.v1", "zh-Hans",
            "-v54.todayState=templateCard", "-v54.templateCount=1",
        ])
        app.switchTab(.training)
        let start = app.descendants(matching: .any)["trainingHome.startTraining"].firstMatch
        XCTAssertTrue(start.waitForExistence(timeout: 15))
        openTemplateControl("trainingHome.templates", above: start)
        openTemplateControl("trainingHome.createTemplate", above: start)
        XCTAssertTrue(app.navigationBars["新建模版"].waitForExistence(timeout: 8))
        snap("08a-custom-plan-builder-empty")

        let addDrill = app.buttons["customPlan.addDrill"].firstMatch
        XCTAssertTrue(addDrill.waitForExistence(timeout: 6))
        if !addDrill.isHittable { app.swipeUp() }
        XCTAssertTrue(addDrill.label.contains("添加训练项目"), addDrill.label)
        addDrill.tap()
        chooseSnakeDrill()
        let settings = app.buttons["customPlan.settings.drill_c042"].firstMatch
        XCTAssertTrue(settings.waitForExistence(timeout: 8))
        XCTAssertEqual(settings.label, "初级蛇彩的训练设置")
        snap("08-custom-plan-builder-drill-row")
        dumpHierarchy("08-custom-plan-builder")

        settings.tap()
        let rounds = app.descendants(matching: .any)["customPlan.rounds"].firstMatch
        assertSnakeDose(rounds, passes: 1, total: 160)
        snap("09-custom-plan-rounds-stepper")
        dumpHierarchy("09-custom-plan-rounds-stepper")
        attachSettingsTree("09-custom-plan-rounds-stepper")

        // c042 has eight 15-ball positions and eight 5-ball sequences per pass.
        // Only the pass multiplier changes. Both per-layout amounts stay read-only.
        let plus = rounds.buttons.element(boundBy: 1)
        if plus.exists && plus.isHittable {
            plus.tap()
        } else {
            // Some runtimes expose only the composite stepper. Its plus is at the trailing edge.
            let point = rounds.coordinate(withNormalizedOffset: CGVector(dx: 1, dy: 0.5))
            point.withOffset(CGVector(dx: -min(24, rounds.frame.width / 4), dy: 0)).tap()
        }
        assertSnakeDose(rounds, passes: 2, total: 320)
        snap("09b-custom-plan-two-passes")
        attachSettingsTree("09b-custom-plan-two-passes")

        let done = app.buttons["customPlan.done"].firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        done.tap()
        XCTAssertTrue(app.staticTexts["2 球形 · 共 320 球"].waitForExistence(timeout: 6))
        settings.tap()
        assertSnakeDose(rounds, passes: 2, total: 320)
        done.tap()
        XCTAssertTrue(rounds.waitForNonExistence(timeout: 5))
        // The isolated editor is left unsaved. No training session or template is committed.
    }

    private func openTemplateControl(_ identifier: String, above start: XCUIElement) {
        let button = app.buttons[identifier].firstMatch
        let bounds = app.windows.firstMatch.frame
        for _ in 0..<12 {
            let area = button.exists ? button.frame : .zero
            let lower = start.frame.minY
            let upper = bounds.minY + 80
            if !area.isEmpty, area.minY >= upper, area.maxY <= lower, button.isHittable {
                button.tap()
                return
            }
            // A partially covered shelf can still report a hit under the floating start button.
            let up = area.isEmpty || area.maxY > lower
            let from = app.coordinate(withNormalizedOffset: .zero)
                .withOffset(CGVector(dx: bounds.width * 0.38, dy: (up ? lower - 36 : upper + 36) - bounds.minY))
            let delta = min(170, (lower - upper) * 0.4)
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: up ? -delta : delta)),
                       withVelocity: .slow, thenHoldForDuration: 0.25)
        }
        snap("08x-no-builder-entry")
        dumpHierarchy("08x-no-builder-entry")
        XCTFail("训练首页应可通过我的模版进入新建模版，未找到可点击的 \(identifier)")
    }

    private func chooseSnakeDrill() {
        let search = app.searchFields.firstMatch
        if !search.waitForExistence(timeout: 3) { app.swipeDown() }
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("初级蛇彩\n")
        let row = app.buttons["drillPicker.row.drill_c042"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        XCTAssertEqual(row.label, "添加初级蛇彩")
        row.tap()
        let selected = XCTNSPredicateExpectation(
            predicate: NSPredicate(format: "label == %@", "取消选择初级蛇彩"), object: row
        )
        XCTAssertEqual(XCTWaiter.wait(for: [selected], timeout: 5), .completed)
        XCTAssertTrue(row.isSelected)
        let done = app.buttons["drillPicker.done"].firstMatch
        if !done.exists || !done.isHittable {
            // Native searchable can hide the toolbar until search editing ends.
            dumpHierarchy("08-custom-plan-search-selected")
            let cancelSearch = app.buttons.matching(
                NSPredicate(format: "label IN %@", ["取消", "取消搜索", "取消搜尋", "关闭搜索", "Cancel", "Cancel Search"])
            ).firstMatch
            if cancelSearch.waitForExistence(timeout: 2), cancelSearch.isHittable {
                cancelSearch.tap()
            } else {
                // iOS 26 can put the system close button beside the bottom search field.
                // Don't tap a clear-text affordance inside the field or dismiss the picker.
                let field = search.frame
                let adjacent = app.buttons.allElementsBoundByIndex.filter {
                    $0.frame.midX > field.maxX && abs($0.frame.midY - field.midY) < field.height / 2 && $0.isHittable
                }
                guard adjacent.count == 1, let close = adjacent.first else {
                    return XCTFail("无法唯一识别搜索框右侧的退出按钮")
                }
                close.tap()
            }
        }
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertEqual(done.label, "完成(1)")
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 6))
    }

    private func assertSnakeDose(_ rounds: XCUIElement, passes: Int, total: Int) {
        XCTAssertTrue(app.navigationBars["训练设置"].waitForExistence(timeout: 6))
        XCTAssertTrue(rounds.waitForExistence(timeout: 5))
        XCTAssertEqual(rounds.label, "遍数")
        XCTAssertEqual(rounds.value as? String, String(passes))
        for (title, amount) in [("每轮球数（逐球形）", "15 / 5"), ("总球数", String(total))] {
            // doseRow combines the title and its read-only value into one AX element.
            let row = app.descendants(matching: .any)
                .matching(NSPredicate(format: "label BEGINSWITH %@ AND (label ENDSWITH %@ OR value == %@)",
                                      title, amount, amount)).firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 5), "\(title) 应为 \(amount)")
            XCTAssertNotEqual(row.elementType, .stepper)
            XCTAssertNotEqual(row.elementType, .textField)
        }
    }

    private func attachSettingsTree(_ name: String) {
        let tree = XCTAttachment(string: app.debugDescription)
        tree.name = name + "-tree"
        tree.lifetime = .keepAlways
        add(tree)
    }

    // MARK: - Steps

    /// 动作库卡片带稳定 identifier（`drillCard_<drillId>`），比按文案匹配可靠。
    private func openDrillDetail(drillId: String, named name: String, tag: String) throws {
        // LazyVGrid 只实例化视口附近的卡片 ⇒ 先滚动到它出现，再判可点。
        let card = app.buttons["drillCard_\(drillId)"]
        var attempts = 0
        while !(card.exists && card.isHittable) && attempts < 16 {
            app.windows.firstMatch.swipeUp()
            sleep(1)
            attempts += 1
        }
        guard card.exists else {
            snap("\(tag)x-no-drill-\(name)")
            dumpHierarchy("\(tag)x-no-drill-\(name)")
            XCTFail("动作库应有卡片 drillCard_\(drillId)（滚动 \(attempts) 次仍未出现）")
            return
        }
        card.tap()
        sleep(3)
        snap("\(tag)-detail-\(name)")
        dumpHierarchy("\(tag)-detail-\(name)")
        // 详情页规格行在下方，滚一屏再补一张。
        app.windows.firstMatch.swipeUp()
        sleep(2)
        snap("\(tag)b-detail-\(name)-spec-row")
        dumpHierarchy("\(tag)b-detail-\(name)-spec")
        goBack()
        sleep(2)
    }

    private func activatePlanAndSnapSchedule(planName: String, tag: String) throws {
        app.switchTab(.training)
        sleep(3)

        var opened = false
        let card = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", planName)).firstMatch
        if card.waitForExistence(timeout: 8) {
            card.tap()
            opened = true
        } else if tapLabel("查看全部", timeout: 4) || tapLabel("计划库", timeout: 4) {
            sleep(2)
            let inList = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", planName)).firstMatch
            if inList.waitForExistence(timeout: 8) {
                inList.tap()
                opened = true
            }
        }
        guard opened else {
            snap("\(tag)x-no-plan-card")
            dumpHierarchy("\(tag)x-no-plan-card")
            XCTFail("训练首页应能找到计划「\(planName)」")
            return
        }
        sleep(3)
        snap("\(tag)a-plan-detail-\(planName)")

        if tapLabel("开始此计划", timeout: 8) {
            sleep(1)
            _ = tapLabel("确定激活", timeout: 6)
            sleep(3)
        } else if tapLabel("切换到此计划", timeout: 4) {
            sleep(1)
            _ = tapLabel("确定", timeout: 6)
            sleep(3)
        } else {
            dumpHierarchy("\(tag)x-no-activate")
            XCTFail("计划详情应可激活「\(planName)」")
            return
        }

        // 计划详情页隐藏了 TabBar（`.toolbar(.hidden, for: .tabBar)`），
        // 激活后必须先退回训练首页，不能直接 switchTab。
        for _ in 0..<3 where !hasTodaySchedule {
            goBack()
            sleep(2)
        }
        sleep(3)
        snap("\(tag)-today-schedule-\(planName)")
        dumpHierarchy("\(tag)-today-schedule")

        XCTAssertTrue(hasTodaySchedule, "激活后训练首页应出现「今日安排」")
    }

    private var hasTodaySchedule: Bool {
        !app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS '今日安排'"))
            .allElementsBoundByIndex.isEmpty
    }

    private func addDrill(named name: String, tag: String) throws {
        guard tapLabel("添加训练动作", timeout: 8) else {
            snap("\(tag)x-no-add-drill")
            dumpHierarchy("\(tag)x-no-add-drill")
            XCTFail("自由训练页应有「添加训练动作」")
            return
        }
        sleep(3)
        try pickDrill(named: name, tag: tag)
        closePicker()
    }

    private func pickDrill(named name: String, tag: String) throws {
        let search = app.searchFields.firstMatch
        if search.waitForExistence(timeout: 6) {
            search.tap()
            search.typeText(name)
            sleep(2)
        }
        let addButton = app.buttons["添加\(name)"].firstMatch
        guard addButton.waitForExistence(timeout: 8) else {
            snap("\(tag)x-no-row-\(name)")
            dumpHierarchy("\(tag)x-no-row-\(name)")
            XCTFail("动作选择器应能搜到「\(name)」")
            return
        }
        addButton.tap()
        sleep(2)
    }

    private func closePicker() {
        for label in ["close", "取消", "Cancel"] {
            let cancel = app.buttons[label].firstMatch
            if cancel.exists && cancel.isHittable {
                cancel.tap()
                sleep(2)
                break
            }
        }
        dismissKeyboard()
        for _ in 0..<3 {
            guard pickerIsOpen else { break }
            let done = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '完成('")).firstMatch
            if done.waitForExistence(timeout: 4) {
                done.tap()
            } else {
                app.windows.firstMatch
                    .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12))
                    .press(forDuration: 0.1,
                           thenDragTo: app.windows.firstMatch
                            .coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.95)))
            }
            sleep(3)
        }
        sleep(1)
    }

    /// 走查不落库：结束训练后在总结页放弃，避免污染后续计划推进状态。
    private func abandonTraining() {
        let end = app.buttons["结束训练"].firstMatch
        if end.waitForExistence(timeout: 8) { end.tap() } else { _ = tapLabel("结束", timeout: 5) }
        sleep(1)
        let confirm = app.alerts.buttons["结束"]
        if confirm.waitForExistence(timeout: 5) { confirm.tap() }
        sleep(3)
        for label in ["放弃", "不保存", "取消"] where tapLabel(label, timeout: 3) {
            sleep(2)
            break
        }
    }

    // MARK: - Helpers

    private var pickerIsOpen: Bool {
        app.staticTexts["选择训练动作"].exists || app.navigationBars["选择训练动作"].exists
    }

    private func dismissKeyboard() {
        if app.keyboards.buttons["search"].exists {
            app.keyboards.buttons["search"].tap()
            sleep(1)
        }
        guard app.keyboards.firstMatch.exists else { return }
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.22))
            .press(forDuration: 0.2,
                   thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.9)),
                   withVelocity: .slow,
                   thenHoldForDuration: 0.5)
        sleep(1)
    }

    private func goBack() {
        let back = app.navigationBars.buttons.element(boundBy: 0)
        if back.exists && back.isHittable { back.tap() }
    }

    @discardableResult
    private func tapLabel(_ label: String, timeout: TimeInterval = 6) -> Bool {
        let button = app.buttons[label].firstMatch
        if button.waitForExistence(timeout: timeout) {
            button.tap()
            return true
        }
        let text = app.staticTexts[label].firstMatch
        if text.waitForExistence(timeout: 1) {
            text.tap()
            return true
        }
        return false
    }

    private func dumpHierarchy(_ name: String) {
        try? app.debugDescription.write(
            to: outDir.appendingPathComponent("\(name)-hierarchy.txt"),
            atomically: true, encoding: .utf8
        )
    }

    private func snap(_ name: String) {
        let shot = XCUIScreen.main.screenshot()
        try? shot.pngRepresentation.write(to: outDir.appendingPathComponent("\(name).png"))
        let att = XCTAttachment(screenshot: shot)
        att.name = name
        att.lifetime = .keepAlways
        add(att)
    }
}
