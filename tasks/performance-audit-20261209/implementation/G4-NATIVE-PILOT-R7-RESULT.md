# G4 native pilot r7 — 实际 4 Passed / 1 Failed，业务完整性尚未通过

2026-12-10。仅对应 `perf-wave1-native-pilot-after-20261209-r7`（seq908）。Release build exit 0；实际执行 5 selectors，4 Passed / 1 Failed / 0 skipped。失败是排课后测试遗漏详情返回；Daily UI 已通过，但冻结 r7 严格 reader 错把 `.full` 预期为 2，仍原样拒收。本轮仅候选侧功能与回执 pilot，**不构成 G4 正式三轮、跨侧业务等价、性能收益或完整画质验收**。生产、测试、冻结 r7 source/reader 未改，未提交重跑。

## 身份、实际运行与归档

- snapshot：`ceba295a7a54fce99d3400d050a9f857e8f5d996e2f5b1bd24591dcc7ac4c613`；manifest `3ee39e5c9daba38bdd1fb0b10d64fbafb012c9986275e31ff57a78a481b113d3`。本地 source 在分析前后 q.verify 均通过 4920 文件。
- 实际 engine SHA：`f41ce481b14d998a3892ec0192caf43582d2a6dcd8f5c569ba1ec023849a8ffe`。归档 build command 含 `TEST_CONFIGURATION=Release`、`ENABLE_TESTABILITY=YES`，build exit 0。全部 50 份实际 receipt 均为 configuration=Release、globalDEBUG=false；不能把 ENABLE_TESTABILITY 等同 DEBUG。
- 实际 xcresult：iPhone 17 Pro / iOS Simulator 26.2 / build 23C54 / arm64；UDID `1FC0307D-3FDA-4A4E-B8A5-7D604BE2090F`。test command exit 2，device 原错误 `tests exited 2`，外层 `lifecycle exited 1`。
- 全部 74 个导出状态均为隔离 bundle `com.youbilliards.cuephys.g4native`、owner `account:g4-native-isolated-account`、loggedIn/premiumAllowed=true、cloudSync=false、networkAttempts=0、writing=false。这是 producer 实际暴露字段的检查，不是全部系统网络/持久化行为的证明。
- 归档目录：`output/performance-wave1-20261209/native-pilot-after-r7-evidence/`。canonical fetch `--complete --defer-cleanup` exit 0，fetch verified=true；独立重算 **1386 个 evidence SHA 全通过**。cleanup receipt acknowledged/complete=true、当时 retained=true，完整 evidence 清单 1387 项 digest `f141532ca2a010bc78b897c7d4741d9499985736b08d26cc308e00c573d1e794`。
- `native-pilot-after-r7-review/` 内仅操作独立 inode 的 xcresult 克隆；13 项导出（summary/tests/全部附件/5×details+activities）均 exit 0。克隆原有 1357 文件，xcresulttool 新增的 database.sqlite3 仅在克隆；原 packet **1392 文件 SHA/size/mode 分析前后完全相同**。248 项封存 reader SHA/size/mode 不变，manifest SHA `6df94961e5d3ec76c623c19a1f9a84b9622b401e0ddaf6091123ad8253e4575e`。
- 主控负责后续远端清理，已通知 owned 设备精确退役删除、remote-cleanup apply=true、build/source/ceba 快照回收；本报告分析阶段未再操作远端或设备。原件保护证明见 review 的 `final-preservation-proof.json`，不依赖清理状态冒充运行结果。

**计时边界**：主控通知 seq908 UI 阶段与限速 P36 after source 上传有 I/O 重叠（`p36-controlled-pad-after-r4-submit.log`）。下表时长仅定位实际运行，不纳入无干扰正式三轮对照，不计算收益。计时 receipt 保留 action 与 actionAndSettling、当前内存端点与 PID lifetime highwater 的原区别；没有将 highwater 差值当动作内峰值。

## 五方法与完整回执

selector 前缀均为 `CuePhysUITests/G4NativeContinuousUITests/`。精确 duration 与命令保存在 details 和 `actual-analysis/actual-summary.json`。

| 方法 | 原生 UI / 秒 | 实际/预期 receipt | 实际状态 | 冻结 r7 full business |
|---|---:|---:|---:|---|
| testBootstrapReleaseDependenciesAndMeasurement | Passed / 9.068257 | 3/3 | 4 | exit 0，单侧通过 |
| testDailyInputAndClothReleaseRound | Passed / 135.538297 | 20/20 | 34 | exit 2，trajectory expected 2 |
| testTrainingAggregatesReleaseRound | Passed / 76.088702 | 10/10 | 14 | exit 0，template/journal 两次 launch 单侧通过 |
| testArrangementAndHistorySourceReleaseRound | Failed / 46.502248 | 4/15 | 6 | exit 2，拒绝不完整回执 |
| testFormationSaveReopenReleaseRound | Passed / 82.747784 | 13/13 | 16 | exit 0，单侧通过 |

共 **50/61 receipts、74/88 states**，50 份单条结构有效，full business 仅 3 方法 / 34 状态通过。没有拼接不同 run、补 synthetic receipt、过滤 dirty 值或将 UI Passed 当完整业务通过。Training 的 template cohort 歧义仍由既有 role/bijection 合同处理，未笼统删除 UUID/时间；Formation 的 archive/metadata/选择与两次编辑保存、重入字段由原严格模块检查。Arrangement 后续 template-only/history source/dirty 999 保护消费者尚未执行，不能借本轮其他方法放行。

可复算入口（每个实际 index 一次；封存读者未修改）：

```text
python3 -B output/performance-wave1-20261209/g4-native-analysis-r7-preparation/native_business.py \
  output/performance-wave1-20261209/native-pilot-after-r7-review/<method>.index.json \
  --source-bundle output/performance-wave1-20261209/g4-native-after-r7-source \
  --output <新的输出路径>
```

本轮真实 argv、exit、原 stderr/stdout 与 full JSON 在 `actual-analysis/strict-business-results.json` 和五组 `*.strict-business.json`；receipt 的 UUID/name/原始 SHA/sequence/runID/PID 在 `actual-analysis/receipt-index.json`。78 个附件全部导出，5 个原 PNG + 1 个失败视频；其余为回执/AX/系统诊断。原附件未改。

## Arrangement：添加已成功，详情页没有先返回

实际 details 指向 `G4NativeContinuousUITests.tab(_:)` line 41，由方法 line 278 调用。最后真实 `g4-native-drill-arrangement-add` receipt 在 1796861479.831，紧接着等训练 Tab 10 秒，1796861490.021 失败。query 文本确为 `identifier == "训练" OR label == "训练"`，不是之前的动作库导航或添加按钮。

- 最后 receipt：`attachments/32B4FE5B-D814-42E4-A9D3-EDCA86A799EA.txt`，SHA `3c6e81c58252a60a1aac36604aec8ae4247289dc4bdea792ce0744947c436337`。committed read 已有 1 schedule / 2 items：order 0 officialLesson `plan_beginner.stage01.lesson01`、order 1 libraryDrill `drill_c026`（厚球分离角控制），均 pending、同 schedule，完整 payloadSnapshot 存在。全字段保留于原件与 `arrangement-failure-facts.json`。
- 最终完整 AX：`attachments/CA6E33E9-AE78-4DC5-8B32-62C7698CC5DA.txt`，SHA `8bcf571bda44f426cc5c70a937fd412aaf6451e3049f96fabd16558adc55cbd3`。仍为“厚球分离角控制”详情，NavigationBar 内唯一 `BackButton`（返回），frame=(16,62,44,44)，无 TabBar/训练按钮，无加入训练 sheet。
- query：`attachments/8A13B1BD-24EC-4BFB-970C-C904F83C171E.txt`，SHA `8db24468aeb9e9417a94b87fa5aa4ced4866a18d3ed9d14ac9b0a02273601535`。
- 冻结源码 `DrillDetailView.swift:138` 明确隐藏 tabBar；`addDrillToToday:652–655` 成功调用排课后仅令 `showAddToTraining=false`，不返回导航。测试 277 的 timed add 后 278 直接 tab，没有 native back。代码、活动、committed receipt 与实际画面共同支持**测试导航遗漏**；不是本轮启动 crash，也不是添加失败。

最小后续测试修订建议：只在 timed add 结束后，点当前详情 NavigationBar 内已观察到的唯一 BackButton，等待真实动作库 root/search/训练 Tab 恢复，再原样切 Tab。保留 timed 边界、排课全字段与其余 receipt/后置断言，不更改产品导航。主控已转交独立 r8 准备；本报告不实施或宣称 r8 通过。

## Daily：旧 reader 枚举错误，原拒收不覆盖

冻结 `G4NativeScenarioSeeds.swift:61` 用 `TrajectoryDetail.full.rawValue`，145 验证 `.full`；生产 `PoolBallFace.swift:286–289` 定义 **full=0 / core=1 / minimal=2**。实际 20 receipts 的 34 before/state 均为归档及 effective trajectory=0，无运行时模式变化。封存 `outer_business.py:237,257` 却硬编码 2，因此从初始 ping 即拒收：`business_mismatch at preferences.fullArchive.pages.dailyClearance.trajectory: expected 2`。源码 SHA/行号在 `actual-analysis/source-anchors.json`，逐边界原值/receipt SHA 在 `daily-preference-and-completion-facts.json`。

单独运行**原封不动的 narrow 入口** `native_receipts.py <Daily实际index> --output .../daily-narrow-structure-timer.json`，exit 0 / structurally_valid_only；33 timer events、3 controllers 的实际 Date 输入规则精确回放，closedAtFinish=true。它明确未执行完整业务比较、未证明时钟稳定或每次 before snapshot 的精确事件索引，**不能覆盖上面的 full business 拒收**。

新完成状态确实取得：`attachments/621CBDCC-3252-4808-AEDC-B8278797C471.txt`（daily-strike-completed），vm.playing=false、timer.current.awaitingShot=false、draft.shotCount 从初始 0 至 1；UI 的播放开始与后置强断言通过，未改评分模式或借不存在 undo 作为完成条件。完整状态/原 SHA 留在机器记录，不把计时草稿的 phase=playing 误认为 VM 仍在回放。另版正确 oracle 重分析应有独立版本和输出，r7 原拒收继续保留。

## 实际原图与边界

逐张打开 5 个导出原 PNG、原 packet 的 launch.png，并打开失败视频派生的 PTS 34/44 两帧；不用 contact sheet/hash 替代视觉。逐项路径、SHA、原附件时点和观察在 `actual-analysis/image-index.json`。

| 图 | 实际可见状态 |
|---|---|
| Bootstrap `5CDB7D2F…png` | Light 训练首页，每日清台、本周 0/4 天、连续 0 天，官方计划与五 Tab。 |
| Daily `6EF41134…png` | Light 训练首页，按钮变“继续清台”；没有桌面本体，不能据此验 Blue/Green 画质。 |
| Training `1C27C138…png` | Dark 训练目标，1/4 天、本周 1/4、本月 25%，4 天勾选，提醒未开启。 |
| Journal `9CF8371A…png` | Light 心得详情，2026-12-07 星期一、2 次训练，两条 45 分钟记录和原心得。图本身是前日详情，新保存事实由 receipt 校验。 |
| Formation `2FCF3496…png` | Light 选择球形，4443/L 型，勾选“G4 原生球形 2”，15 颗目标球、已保存到本机。未展示实际球形台面朝向。 |
| evidence/launch.png | 普通启动首页，仅证明任务启动可见状态，不作任何 scenario 完成图。 |
| 失败视频 PTS 34 派生帧 | 厚球分离角控制详情、左上返回、2D 第 1/5 杆、底部加入训练/上手试打，无 TabBar；与失败 AX 一致。 |
| 失败视频 PTS 44 派生帧 | SpringBoard；activities 另记 teardown terminate。此帧本身不能推出启动 crash。 |

视频原件 `attachments/D6B580EF-73D6-4B45-9715-EFF07A240718.mp4`，SHA `90ca5737d537bd0ad4b814a41906ae3b6123de465e7688aebb691b8dc50a645f`。仅有界抽帧，未声称整段逐帧审阅；抽帧参数/PTS 与 ffprobe 在 `failure-video-frames/`，未强行把 PTS 与 activity wall clock 作精确映射。现有 P36/Pad 的未解画面差异不因本轮成功方法关闭。

还保留 4 条 runtime warning：Daily/Formation 各 1 条优先级反转，Formation 2 条 `_UIReparentingView`。未将其推断为失败或性能变化根因。监控初期本地误读 evidence 日志路径，后核冻结 Makefile 改读 build/test-results.log；更正记录保留，终态结论来自原件 xcresult/details，不靠 live log 预报。

本轮收口：事实归档与失败诊断完成；完整五流程、正确 oracle 对全部 Daily 字段的校验、Arrangement 剩余消费者、原/候选三轮性能和既存视觉未决仍待后续。没有本轮生产变更。
