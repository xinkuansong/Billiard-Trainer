# 首轮集成 r2 实际结果

2026-12-09，iPhone 17 Pro / iOS Simulator 26.2（23C54），Debug -O。快照 `f6e4a590c1ff284641cf0acdd105c07d2b497c5a9e515916b70f09ef430db8a0`，App/测试构建通过。

99方法：91通过、8失败、0跳过。逻辑89：84通过、5失败；原生UI10：7通过、3失败。绝不把此轮写成通过。

原件 `output/performance-wave1-20261209/integrated-r2-evidence/` 已回传SHA校验并完成远端收尾；解析使用 `integrated-r2-review` 副本。截图/JSON附件在 `integrated-r2-attachments`，名称映射见 manifest；整理计数见 `integrated-r2-counts.json`。本任务临时模拟器 C22EC2E2-14D7-4FDF-B1C4-DFB58649B5B6 已经生命周期管理器精确退役，无用户数据。

## 失败与处理

- `ClothAppearanceTests/testClothBounceSubmissionDoesNotRetainMaterial()`：XCTAssertNil failed: "<SCNMaterial: 0x107cd8410>"
- `ContinuousTrajectoryPreviewTests/testCompletedMemoIsSharedByDeliveryRepaintAndContinuousInput()`：XCTAssertNotNil failed - The actual free-aim closeup consumer must participate
- `ContinuousTrajectoryPreviewTests/testCompletedMemoMemoryWarningClearAndLateDeliveryLifetimes()`：XCTAssertEqual failed: ("0") is not equal to ("17")
- `ProContentBoundaryTests/testExpiryKeepsStartedCourseButRejectsNextAndRelaunch()`：XCTAssertTrue failed - 今日安排已变更，请返回后重新进入
- `BundleContentReuseTests/testHistoryMemoIncludesFullSourceIdentityAndContentVersion()`：XCTAssertTrue failed
- `V54ScheduleUITests/testD1PlanListAndTrainingGoalThroughCurrentNavigation()`：XCTAssertTrue failed - The actual plan-list template must be visible
- `TableMenuRetentionUITests/testDailySettingsStayOpenAcrossSelections()`：Failed to get matching snapshot: Find single matching element. Multiple matching elements found for <XCUIElementQuery: 0x600002161450>.
- `DailyStandardFreePlayUITests/testTryoutModeAndManualSequenceControls()`：Failed to tap "关闭菜单" Button: Find single matching element. Multiple matching elements found for <XCUIElementQuery: 0x6000021590e0>.

前两项A1a夹具先保持真实aim手势门控再检查特写；R1b改显式独立材质并加入原写法对照、同样拆场与有界释放检查；D4历史引用改存在的c003并检查资源存在。原强断言保留。Pro原用例手动插入下一课未save，修订仅提交合成夹具及验证新context可读；原生产同时执行旧用例与新诊断变体，待实证。UI三项在原生产r2同样失败，修订唯一可见菜单目标及稳定guest owner，不改生产。

## 已观测减工

| 机制与夹具 | 原读取/路径 | 候选 | 结论边界 |
|---|---:|---:|---|
| A1a，同一201点预测240次，真实分段循环 | 48,000 | 200 | 纯派生计数；VM新夹具待复跑 |
| A1a，同输入CGPoint转换 | 48,720 | 203 | 真实循环，逐点位相等 |
| A1a，impact/boundary排序，各项 | 240 | 1 | 未改算法或排序顺序 |
| R1b，16个稳定材质120次同色提交 | 原路径每次写 | 每材质首次1次；后续0 | 新增3、copy19各首次1次；仍遍历 |
| D1，实际View求值 | 多个消费者重复调用 | 每scope每种聚合1次 | 8计划/11当前owner记录，完整断言通过 |
| D4，60引用/12ID首次排课解码 | 120 | 12 | 真实decoder；关闭memo对照，非原二进制计时 |
| D4，同场次第二次排课解码 | 60 | 12 | 新事务重新读取，未跨操作陈旧复用 |
| D5，100模板/150metadata四轮验证 | 40,200线性比较 | 600 Set查询 | 不能写67倍提速；集合输入两支均400 |

D5两支均load/read 2、save/write 2、notify 1、backup 0；错误14类及迁移/pending对照通过。D1全部11逻辑、D5全部24逻辑通过。真实UI已通过：心得Light/Dark搜索与取消保存、历史来源存在/删除与实际播放、每日三机位特写按住/松手、轨迹偏好和目标接触点菜单。Release与最低系统/iPad仍单列。
