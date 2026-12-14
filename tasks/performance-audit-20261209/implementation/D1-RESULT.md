# D1 实施交接

> 当前状态：已集成；11个逻辑方法通过，四页面实际Hosting内容在Pad17通过，Phone原生流程已通过。Pad计划/目标入口已同协议双侧通过；G4仍待完成。下方首段保留最初交接时点，后续实际结果见文末。

状态：已实现，等待主控集中集成、冻结构建、功能及视觉验收。独立 d04c 树基于 c9a35029451b7648a63532272dfed29173fceeea。B00 通过证据已读取；本批没有自行构建、运行测试/App/设备或提交。**现在停止写全部源文件，供主控冻结。**

## 范围与具体实现

仅改三个授权 View 文件，测试只追加 TrainingUtilitiesTests / V29W6HistoryStatisticsKindTests；未动 V54ScheduleDomainTests、工程配置、生产导航/布局、Query 或保存/通知服务。R1b 的两文件已先交接并保持冻结，主控后续补的输出不在本树反向覆盖。

- PlanListView：已加载、有自定义计划的内容构造里生成一次 TemplatePracticeCounts 字典，按原计划顺序把各 practiceCount 传给 card。空/加载分支保持不计算，原计数 helper 未改。
- TrainingNotesView：一次 body 固定 trimmed search，生成一个 visible 与 days，empty/list 共用；原 raw search.isEmpty 提示保留。详情一次 body 生成 records / firstID，标题、ForEach、首行、empty、toolbar 共享。筛选/排序表达式抽到同文件 TrainingJournalText；owner/kind 仍由原 Query 限定。
- 开始编辑：点击动作时重新读取当前 records **一次**，用同一数组生成 retainedIDs 与原全文草稿。onAppear 也读取动作时当前记录，未捕获过期 body 数组。保存仍 Array(drafts.values) 即时快照，失败/取消、编辑器绑定与键盘行为未改。
- TrainingGoalView：Progress 仅为本次进度内容值，固定一次 Date/Calendar 输入，周/月各调用原 daysTrained 一次；0 目标、weeksElapsed、进度限幅、kind、reportingDate 下界口径保持。没有新增未来记录上界，没有换 monthlyOverview，没有新增 timer 或长期缓存。

## 实际入口计数与等价测试

新增 4 个测试及完整现有回归 selector 见 `D1-TESTS.json`，共核对 13 个方法声明，均尚未运行。

1. 心得旧表达式对照：对空/空白/英文大小写/中文/动作名/未命中搜索、Pro/免费、日记录/retainedIDs 比较每条会话的存储标量、条目字段、ID、分组日期与顺序；比较编辑草稿完整 note/entryNotes。registered 模型上制造 duration=999、未保存 note、source 字段与 entry 关系换父，确认聚合前后 dirty 字段/commit generation 不变，下一次保存仍保存 999。
2. 模板保持：legacy nil 回退、重复输入 ID、空 entries、错误 UUID、外 owner、tool/非模板；原每卡 helper 输出与共享字典按计划顺序逐项相等，并观察当前未保存 sourceId，而非磁盘旧值。
3. **实际生产 View 宿主**：UIHostingController 分别承载 PlanListView、TrainingNotesView、实际私有详情 body（DEBUG 工厂只为挂载，无产品导航改动）、TrainingGoalView。8 模板、12 会话（所选 owner 11 条）；注入每宿主独立 DEBUG probe，按真正内容求值 scope 断言模板/列表/详情各一次聚合，目标周/月各一次，输入数均 11。输出 JSON XCTAttachment 包含 scope ID / calls / inputs；不把多次 body 当一次，也不使用全局 reset。
4. 目标固定日期对照：上海/洛杉矶、DST 相关日期、跨年/周月边界、goal=0/1/3/7；原公式逐字段比较 days / progress / rate，显式验证未来 90 天记录仍计入，dirty 字段保持。

DEBUG 诊断默认未注入，不发布 UI 状态；每宿主最多 256 个纯计数 scope，不持有 SwiftData 模型或结果数组。Release 的 TrainingContentEvaluation 只直接执行传入工作，不保留计数状态。计数包住实际聚合调用，不是根据卡片数量打印预计结果。

这组宿主测试验证的是实际 View 内容求值与 Query 接线；它不替代原生 Tab/导航交互、键盘和视觉验证。旧实现扫描次数仍为源码模型，不是旧版本已实测。新增测试无运行通过声明，无性能毫秒或 FPS 提升声明。

## 中央队列最小验收清单

- 先执行 JSON 的 4 个新 selector 与现有事务/心得/目标/模板回归；核 JSON 附件真实 scope/calls/inputs 与非零执行数。若 SwiftUI 宿主没有产生预期 Query 内容，测试应失败，不 skip。
- 原生计划列表：训练首页 `trainingHome.moreMenu` → 使用帮助 → 展开“怎样安排今天的训练？” → 浏览训练计划。核 8 卡计数、顺序、编辑/菜单和返回位。旧 V54 UI planList 分支点“好友”不可直接采用，本批没改其入口。
- 原生心得：同菜单 → 训练心得 → `trainingNotes.day` → `trainingNotes.edit`；复用 testJournalPagesLight/Dark 的隔离 fixture。采列表、详情和键盘编辑状态，实际验证搜索、取消、保存、失败重试和最后一条清空保留；额外检查进入 body 后、点击编辑前记录变化及输入后重新求值不重填草稿。
- 原生目标：个人页“训练目标”（ProfileView:99,346）→ 固定 owner/目标/日期数据对比天数、进度与达成率，保留未来口径；不操作通知权限或修改真实账号记录。
- iPhone/iPad、相关窗口、Light/Dark 的同状态原图与交互由主控队列完成；动态字体/VoiceOver/键盘项按本批受影响内容判定。此次无生产布局改动，未预支视觉通过。

`git diff --check` 通过；本树 tracked source diff 限 R1b 已交两文件 + D1 本批五文件。未写其他源文件。若数据更新丢失、owner 泄漏、草稿被覆盖或业务顺序改变，退回该页面局部快照；不得改保存合同掩盖。D1 可以独立于 R1b 回退。

## 冻结文件身份

- `CuePhys/Features/Training/Views/PlanListView.swift`：`f0d6c5e277dd467155c17c68ac7a3b34babf7b32f60f59c043affc6a19d306a3`
- `CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift`：`0fd369f23c15a4ce819074f89bb26af2e6defbd1d82d0ab73f2cdef6c8a3e228`
- `CuePhys/Features/Profile/Views/TrainingGoalView.swift`：`14a7bb6e3a8fa55369f9299fc0aa26cbaa7fb3a43d08d57dbede5b44dda3c29b`
- `CuePhysTests/TrainingUtilitiesTests.swift`：`02f7aff7bdc696c91cfcc6a5dbffbb69a94468f0eaed626202c1e7a18bcddc63`
- `CuePhysTests/V29W6HistoryStatisticsKindTests.swift`：`61a7fe492c877d67319edfc92f1e3996d13c4b96b583e539bb78f16c75959a59`

## D1 第二组原生消费者测试补充（已冻结，未运行）

仅在 d04c `CuePhysUITests/V54ScheduleUITests.swift` 追加一个方法，未改既有方法/Helper、生产代码或 TrainingUtilitiesUITests。selector：`CuePhysUITests/V54ScheduleUITests/testD1PlanListAndTrainingGoalThroughCurrentNavigation`；文件 SHA：`5cfabc0d5f5d179f1e9a83e8bf0860d47eed38d86428388994a7d482a79024b5`。

夹具事实：TrainingHomeView:425–451 的 templateCard 只创建固定 UUID 的 **1 个模板**；templateCount=4 是四个动作，顺序固定，并写入今天的 3 次整次训练。AuthState:374–390 的 authenticatedProfileFixture 给 weeklyGoalDays=4；ProfileView:154→OwnerProfileStore.load:97–106 读取该值，测试等到“每周 4 天”出现后才进目标页。launch helper 使用一次性内存库、既有离线身份夹具和 Light/Dark 参数，不新增生产入口。

真实链：训练首页更多 → 使用帮助 → 展开“怎样安排今天的训练？” → 浏览训练计划，断言卡片完整 AX label（含四动作顺序、已练3次）；逐层返回首页，再经“我的”→训练目标，断言“1 / 4”“/ 4 天”和本月达成率标签。capture 产生两张 keepAlways XCTAttachment；如中央队列设置 V54_SHOT_DIR，仍走既有目录隔离。无8卡断言、无日期相关月百分比猜测、无设备固定坐标或横竖屏假设。

`swiftc -frontend -parse` Debug/非Debug均 exit0，git diff --check通过。尚未类型检查/构建/设备执行；由主控将同一方法加到改前/候选并在手机/平板运行。期间若跨自然日，应按夹具实际创建日期诊断，不降低目标天数断言。

首次更多入口已按主控观察到的 native hitPoint {-1,-1} 修订：先断言 hittable、非空 frame 且完整位于 app window，再按元素动态中心点点击；没有固定屏幕坐标。其余入口和业务断言保持。

完整新增 diff：

```diff
diff --git a/CuePhysUITests/V54ScheduleUITests.swift b/CuePhysUITests/V54ScheduleUITests.swift
index 0a64ce2a1..c5b42e9d7 100644
--- a/CuePhysUITests/V54ScheduleUITests.swift
+++ b/CuePhysUITests/V54ScheduleUITests.swift
@@ -9,6 +9,64 @@ final class V54ScheduleUITests: XCTestCase {
         continueAfterFailure = false
     }
 
+    func testD1PlanListAndTrainingGoalThroughCurrentNavigation() throws {
+        // templateCount is the number of actions in ONE template, not card count.
+        // The fixture records that template three times today; the account fixture
+        // supplies a four-day weekly goal without contacting the production API.
+        launch(["-v54.todayState=templateCard", "-v54.templateCount=4", "-v53.authenticatedProfileFixture"])
+        let more = app.buttons["trainingHome.moreMenu"].firstMatch
+        XCTAssertTrue(more.waitForExistence(timeout: 15))
+        XCTAssertTrue(more.isHittable)
+        let moreFrame = more.frame
+        XCTAssertFalse(moreFrame.isEmpty)
+        XCTAssertTrue(app.windows.firstMatch.frame.contains(moreFrame), "The visible more button must be inside the app window")
+        // This native button can report hitPoint {-1,-1} despite a visible frame.
+        more.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
+        let help = app.buttons["使用帮助"].firstMatch
+        XCTAssertTrue(help.waitForExistence(timeout: 5))
+        help.tap()
+        XCTAssertTrue(app.navigationBars["使用帮助"].waitForExistence(timeout: 8))
+        let question = app.buttons["怎样安排今天的训练？"].firstMatch
+        XCTAssertTrue(question.waitForExistence(timeout: 5))
+        question.tap()
+        let browse = app.buttons["浏览训练计划"].firstMatch
+        XCTAssertTrue(browse.waitForExistence(timeout: 5))
+        XCTAssertTrue(browse.isHittable)
+        browse.tap()
+        XCTAssertTrue(app.navigationBars["训练计划"].waitForExistence(timeout: 15))
+
+        let card = app.buttons["planList.template.edit.11111111-2222-3333-4444-555555555555"]
+        for _ in 0..<14 {
+            if card.exists && card.isHittable && card.frame.maxY < app.windows.firstMatch.frame.maxY - 40 { break }
+            app.swipeUp()
+        }
+        XCTAssertTrue(card.isHittable, "The actual plan-list template must be visible")
+        XCTAssertEqual(card.label, "编辑模版，测试名字，半台直线球、直线推白球、底袋直线出杆、中袋直线出杆，已练 3 次",
+                       "Preserve the fixture's action order and whole-session count")
+        try capture("d1-plan-list-count-and-order")
+
+        app.navigationBars["训练计划"].buttons.firstMatch.tap()
+        XCTAssertTrue(app.navigationBars["使用帮助"].waitForExistence(timeout: 8))
+        app.navigationBars["使用帮助"].buttons.firstMatch.tap()
+        XCTAssertTrue(more.waitForExistence(timeout: 8))
+        app.switchTab(.profile)
+        let goal = app.staticTexts["训练目标"].firstMatch
+        for _ in 0..<6 {
+            if goal.exists && goal.isHittable { break }
+            app.swipeUp()
+        }
+        XCTAssertTrue(goal.isHittable)
+        XCTAssertTrue(app.staticTexts["每周 4 天"].firstMatch.waitForExistence(timeout: 8),
+                      "Wait for the existing account fixture to populate the profile")
+        goal.tap()
+        XCTAssertTrue(app.navigationBars["训练目标"].waitForExistence(timeout: 8))
+        XCTAssertTrue(app.staticTexts["1 / 4"].firstMatch.waitForExistence(timeout: 8),
+                      "Three sessions on the fixture's same day must count as one training day")
+        XCTAssertTrue(app.staticTexts["/ 4 天"].firstMatch.exists)
+        XCTAssertTrue(app.staticTexts["本月达成率"].firstMatch.exists)
+        try capture("d1-training-goal-one-day-of-four")
+    }
+
     func testV57SwitchPausedPlanUpdatesPrimaryAction() throws {
         launch(["-v54.todayState=planStatuses"])
         let paused = app.buttons["planPoster-plan_accuracy"]
```

## 集成r2实测更新

本批11逻辑方法全部通过；实际View各scope每聚合1次，dirty/cancel/save失败与重试断言通过。原生心得Light/Dark改前改后通过；新计划/目标夹具稳定owner修订待r4。 见[本轮完整结果](INTEGRATED-R2-RESULT.md)，原执行0/待执行描述为子智能体交接时点。生产文件在修订夹具期间未变化。

## r4归档更新

r4原/候选新计划/目标UI均通过（32.189s/32.892s是XCUITest流程时长，不能拿来作性能对照）。原生图已交独立复核；11逻辑和Phone三个实际页面的功能路径均有通过证据，Pad仍待测。

## 12-10最低系统入口闭环

候选r10实际D1方法通过（42.914626秒）；与原版同方法通过及计划/目标原图配对：四动作顺序、已练3次、1/4天及当日25%显示一致。仅所测入口和夹具通过，不把方法总时长作为页面性能；原生Release三轮及资源指标仍待。见[Pad实际结果](IPAD17-UI-AFTER-R10-RESULT.md)。
