# B00 改前基线结果

2026-12-09（北京时间）。状态：**本批通过，允许进入首轮五项减工实施**。本批只有测试与报告变化，生产源码仍为 `c9a35029451b7648a63532272dfed29173fceeea`。

## 身份及实际执行

- 冻结快照：`a89980f8bede793b181c07de7370161b0091daae79b691edc35394758da4bb30`；新测试文件SHA：`fbf2a7041a185adf657aa40baa2449fe039b8dd3a6ca0fb7392a6b94bd34f067`。原文件5399行完整保留，仅追加243行独立类。
- Mac mini受管作业：`perf-wave1-b00-20261209-r1`。Xcode 26.2（17C52），arm64 iPhone 17 Pro模拟器，iOS 26.2（23C54）；Debug TestAction，项目Debug配置使用`-O`。这不是Release或真机性能测量。
- App/测试目标build-for-testing退出0；test-without-building退出0。逐项核原始测试日志及xcresult的6个方法：**6 passed / 0 failed / 0 skipped**。临时模拟器租约已释放且设备删除；其他设备未操作。
- [原始证据目录](../../../output/performance-wave1-20261209/b00-r1-archive/evidence/)、[测试摘要](../../../output/performance-wave1-20261209/b00-r1-archive/evidence/test-summary.json)、[方法明细](../../../output/performance-wave1-20261209/b00-r1-archive/evidence/test-details.json)、[导出附件](../../../output/performance-wave1-20261209/b00-r1-attachments/manifest.json)。路径从本报告目录出发，源包、日志和校验回执均保留。

## 实际断言与边界

| 方法 | 验证事实 |
|---|---|
| PredictionDerivedBaselineTests/testOriginalDerivedFactsRepeatExactlyForFixedFixtures | 16组兼容夹具，原始派生属性在1/2/240次重复读取后位模式、optional及路径顺序相同。201点夹具确实进入分段；同recorder追加frame后原始属性仍能改变。附件保存全部结果。 |
| PredictionDerivedBaselineTests/testDerivedComparatorRejectsControlledDifferences | 首碰身份/时刻/坐标、缺失值、分界、路径顺序/缺点/段互换以及NaN payload和signed zero的受控差异均被拒绝。 |
| PredictionDerivedBaselineTests/testConcurrentSampleAccountingHasExactCountsAndDetectsExtraWork | 实际profiler并发计数各256，未工作label为0，额外一次可辨为257；不共享begin/end起点。合成毫秒不作为耗时收益。 |
| V80AimBaselineTests/testStrikeAndFirstContactEvidence | 7个真实物理输入的原始事件/首碰/路径证据，包含三档横塞、弱杆、无球、先库后球及首碰其他球。 |
| V80PredictionDisplayTests/testActualFirstBallAndCushionBoundaryAreIndependent | 真物理首库分界与首球接触分别成立，旧strikeDirection缺失兼容。 |
| BankKickSolverOptimizationTests/test_recorderLookupPreservesInsertionOrderBoundariesAndSnapshots | 空、单帧、重复/无序/非有限旧frame查询及快照兼容。 |

重复性来自每份固定夹具的多次实际读取，不将一个测试运行伪装为多个独立包。比较器当前仅覆盖本批派生结果；排名、保存/恢复等业务反证由各后续批次补齐。

## 分层判定与接续

- G0身份、B00原实现重复及受控差异拒绝、现有计量基础、选定测试执行均通过。
- 此时还没有生产优化，因此没有热点减工或FPS收益。A1a/R1b/D1/D4/D5分别补真实入口计数；B00的256并发计数不能替代它们。
- 原生before基线另以相同快照排入`perf-wave1-before-native-20261209-r1`，覆盖材质、心得编辑、历史来源、FreePlay显示偏好与试打；该作业尚未验收，不预填成功。
- 五项生产候选各在独立域工作树实现；主控分别审读与集成。可共用一次冻结构建，但每个批次必须独立核对自己的方法、原/候选结果及工作计数，不能以一次构建绿灯替代逐批验收。G4/G5继续单列。

归档说明：本地xcresulttool导出附件会更新已有SQLite索引；原校验拒绝关闭这份已被索引工具改变的审阅副本。未放宽校验，另从远端重取未改动证据到`b00-r1-archive`并以该份回执收尾，审阅副本和附件继续保留。
