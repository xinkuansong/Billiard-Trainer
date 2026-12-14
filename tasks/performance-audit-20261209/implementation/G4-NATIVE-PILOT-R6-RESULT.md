# G4 原生四流程 pilot r6 实测结果

2026-12-09；D05 / 当前会话模型。正式生产、测试及冻结 r6 源/解析器未改。此轮是候选单轮通路检查，不是前后性能验收。

## 终态与身份

`perf-wave1-native-pilot-after-20261209-r6`，seq900：**4 方法 = 1 Passed / 3 Failed / 0 Skipped**；Release build exit 0，test 命令 exit 2，队列 failed。iPhone 17 Pro / iOS 26.2 (23C54)，UDID `2D22A45D-98E2-4430-A6F7-11E8606B729B`。实际 SwiftDriver 为 `-O -whole-module-optimization -DG4_NATIVE_UI`，无全局 DEBUG（build.log:2313；review/actual-build-flags.json）。

冻结 source `6b52cb70865663a0e8d5a4c131ad86f4cc57227047c445a04744bd1ecc1f415c`，manifest `34aa2c212123d5da61c5a76f30f47febe1f09d246116f6cd40b172bd0365ca2c`；严格 reader 对本地 4,920 文件复核。实际 build/test command、xcresult、receipts 与 source identity 分别留证，索引本身不替代执行证明。

| 方法（均属 G4NativeContinuousUITests） | XCTest | 完整 receipt / 合同数 | frozen native_business.py |
|---|---|---:|---|
| testArrangementAndHistorySourceReleaseRound | Failed，72.272 s | 0 / 15 | exit 2：缺阶段拒收 |
| testDailyInputAndClothReleaseRound | Failed，127.837 s | 12 / 19 | exit 2：缺阶段拒收 |
| testFormationSaveReopenReleaseRound | Passed，83.069 s | 13 / 13 | **exit 0，单侧完整业务回放通过** |
| testTrainingAggregatesReleaseRound | Failed，67.730 s | 0 / 10 | exit 2：缺阶段拒收 |

四个真实 index 各自运行同一冻结 CLI；未补造 receipt、未拼另一轮结果。Daily 的 12 条单条结构检查通过仅证明已导出条目的结构，不能替代缺失的完整流程。索引导入首版误保留 xcresult 导出的 `_0_UUID` 文件名修饰，被严格 reader 拒绝；已保留 `index-import-attempt1/`，随后按 activities/manifest 的实际导出命名可逆还原 attachment label（含 `.aimWheel` 等原后缀），原文 SHA、时序、runID 均未改。不是放宽 reader。

## 两次首次启动失败

两方法均在 `launch` 首次等待 `trainingHome.moreMenu` 时失败，尚未 ping、没有 bootstrap receipt，更未进入官方课/动作库/模板加入、历史来源、计划列表或心得消费者。

本次 xcresult 的 diagnostics 中有两个真实 App crash：

- `CuePhys-2026-12-09-221448.ips`，PID 67931，capture `22:14:26.9151 +0800`，incident `89509A6D-82F2-463F-ABF4-C2D5F929F7D7`。
- `CuePhys-2026-12-09-221908.ips`，PID 68712，capture `22:19:05.8341 +0800`，incident `F92C56DB-8EAF-4226-BAA0-BD9E5D778383`。

两者均绑定本 UDID、任务 bundle `com.youbilliards.cuephys.g4native`、同 slice UUID；主线程 `EXC_BREAKPOINT / SIGTRAP`，`Swift runtime failure: precondition failure`，`CuePhysApp.swift:107` 的任务 bootstrap catch。详情、SHA、帧栈见 `review/crash-binding.json`。实际 App stdout/stderr 与限定这两个 PID 的 system.logarchive 导出没有保留具体 thrown Error 字符串；**不能断言已知是 dirtySeedContext / nonemptySeedStore / foreignOwnerRows 中哪一个**。

源码确定存在违反夹具顺序的接线：`RootView.normalContent:60` 先取 `uiTestDeepLink`，其 `:290–295` 对 `-v54.todayState=` 直接建立 `MainTabView`，绕过下面 `startupServicesReady` 门槛；Home `.task:179` 可安装 v54 数据，而任务 `Seeds.install:25–29` 要求空库/干净 context。两失败恰分别带 suggestion、templateCard 参数；不带此参数的 daily、formation 启动成功。**代码证明门控缺口，实测证明 bootstrap trap；具体 guard 与调度先后尚无直接标量记录**。不能把这两次崩溃算为性能候选的生产行为回归。

已实际打开 arrangement 录像 PTS 1/5/9 s，依次 SpringBoard、白屏、SpringBoard；training PTS 0.5/2/5 s 为启动白屏、SpringBoard、SpringBoard。只作有界画面确认，不把媒体 PTS 等同业务单调时钟或完整生命周期诊断。

## Daily：等待了评分关闭时不构建的 undo

实际 strike receipt：`attachments/5CA3DD6B-A46A-4C0E-9B07-7BD161400CCE.txt`，sequence 13，run `3df17848-7bef-45cb-9f04-05bd63fd6980`，PID 68247。

- `playbackStartsDuringWindow = 1`，`state.vm.playing = true`，`duration = 4.6041035652160645`，timer.current.awaitingShot = true，证明这一采样窗口出杆播放已开始；**不是完播证据**。
- stored activeDraft 的完整 JSON 无 `scoring` 字段；任务 seed 使用 makeDraft 默认 nil、未设置评分。`DailyClearanceController.scoringEnabled:140` 要求 `draft.scoring.enabled == true`；`FreePlayView:2566` 评分关闭就不创建 `dailyClearance.undo`，保留不可访问 Color.clear 空位。
- 原测试 `:182` 完播等待使用 undo，而后直接返回，没有执行 undo。实际 67.57–126.53 s 逐秒等待该不存在控件，60 秒后失败；未进入 Blue/green 布色往返与 finish。不是“等待 60 秒所以播放卡了 60 秒”的证据。
- 录像实际打开 PTS 65/68/75/120 s：击球前球形、击球中母球移位且控件暗、随后新球形/下一目标/“静止”状态与回放按钮可见；75 和120画面维持下一杆状态。画面支持已回到静止界面，但缺少完播后的完整 receipt，不能倒填 `awaitingShot=false` 或具体成绩。

下一版任务测试保持评分模式、输入/相机操作、一次明确出杆、`playbackStartsDuringWindow > 0`；将等待替换为真实受 playing 门控的现有控件，然后单次 `daily-strike-completed` snapshot 严格断言 `vm.playing=false`、timer.awaitingShot=false，并继续原 cloth/返回/finish 全流程。新增 receipt 需要同时更新 ledger 与严格业务回放，不允许只删除原等待。

## Formation：完整真实通过，范围明确

runID `59b13677-8b4a-485c-908f-92d2bc0b9ff1`，PID 68544。13 receipts（sequence 2–14）对应16个实际 before/state。原生流程完成内置 L 型复制、两次编辑/保存、每次真实离开再进入与磁盘重读。严格 reader 验证全部 archive/metadata/pending、15球身份/坐标位、初次 drawing=nil 与编辑后精确空对象、generation 1→2→3、updatedAt 角色绑定、其它 SwiftData/defaults/owner/dirty 全叶字段。

该轮没有触发 Foundation Double 桥接位断言；不能据此证明其它取值无桥接风险。最终原 PNG `B19522CF-12D1-4CFA-80E3-7CB79721F295.png` 已实际打开，显示“G4 原生球形 2 / 15颗目标球 / 已保存到本机”且已选中；无另一侧图，不能当完整视觉等价。两条 runtime warning 的 Complete Issue Description 附件保留，summary 另有 QoS / _UIReparentingView warnings；未据警告推导本批根因。

## 证据保存与关闭

所有路径均在 `output/performance-wave1-20261209/` 下：

- 原件：`native-pilot-after-r6-evidence/`，fetch-verification verified=true；独立复算 **1,340 个 evidence SHA** 全通过。
- 本地工作副本与导出：`native-pilot-after-r6-review/`，含 summary/tests、四方法 activities/test-details、完整47附件（25真实receipt、1原PNG、3录像、16触摸附件、2runtime描述）、diagnostics、四个 index/CLI stdout/stderr/report、raw field/source/image索引。
- 原件 **1,346 文件 SHA / mode / size 全部不变**（original-before/final、final-preservation）；1,311个原 xcresult 文件与clone inode独立，工具仅向clone添加 database.sqlite3。所有导出都来自clone。
- 按主控后续授权已 standard complete。随后主控独立 exact-owned retire 删除本任务设备；唯一只读回读记录状态 retired/deleted、无simctl该UID。未操作其它设备，后续全本地。

本轮未形成完整四流程 G4、三轮统计、before/after业务等价、性能收益或真实 iPad 温升/FPS 结论。失败原件保留，下一版只准备隔离任务修订；不得把 r6 失败重命名为通过。
