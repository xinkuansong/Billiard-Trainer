# G4 Native Arrangement r10 实际结果（原 reader 拒收封存）

2026-12-10；seq913 `perf-wave1-native-arrangement-after-20261210-r10` 实际 succeeded / exit0。仅候选侧 Arrangement 一个 selector，iPhone 17 Pro / iOS Simulator 26.2 (23C54) / arm64。XCTest **1 Passed / 0 Failed / 0 Skipped**，方法用时 129.10092091560364 秒。原严格业务 reader **exit2 / rejected**，故本包 `targetNativePilotValidated=false`；不是正式六轮、不是其他四方法重跑，也不是 G4 总验收。

实际 source snapshot `440d59fc60e755d6a56db54e5f6920f174b166460b9e6322a4f5ce7e2461671f`；Release engine `f41ce481b14d998a3892ec0192caf43582d2a6dcd8f5c569ba1ec023849a8ffe`。四 producer 身份均与冻结绑定一致，15 原始回执均记 Release / globalDEBUG=false；这不替代主控的编译参数审计。

## 证据和完整性

- 原 packet：[native-arrangement-after-r10-evidence](../../../output/performance-wave1-20261209/native-arrangement-after-r10-evidence/)。canonical fetch `--complete --defer-cleanup` exit0、acknowledged=true。receipt evidence SHA `40ac5458ca8462621a71af94383c302f769d7840b3d84c7c3018d599706af64f`，receipt 1295项；其 evidence SHA map 实核1294项，整个本地 packet 1300文件。
- 原 xcresult 仅独立 clone 后导出；5次 xcresulttool 全 exit0。导出、分析前后原1300文件 SHA/size/mode 全不变，13个预审脚本与旧 reader 261个封存文件全不变；37个实际运行文件是独立干净副本，`-B`、独立缓存仍空。
- [actual-summary](../../../output/performance-wave1-20261209/native-arrangement-after-r10-review/actual-analysis/actual-summary.json)、[完整性复核](../../../output/performance-wave1-20261209/native-arrangement-after-r10-review/SEAL-CHECKS.json)、[原拒收](../../../output/performance-wave1-20261209/native-arrangement-after-r10-review/actual-analysis/testArrangementAndHistorySourceReleaseRound.strict-business.json) 均保留。
- 实际 **3 launches / 15 receipts / 20 states / 5 timed windows / 3 finishMemory** 全齐；15回执结构独立通过。五段 action 与 actionAndSettling 的 wall/processCPU/mainThreadCPU、前后内存和3段finishMemory原值全部保存于 [metric-completeness](../../../output/performance-wave1-20261209/native-arrangement-after-r10-review/actual-analysis/metric-completeness.json)。绝对PID生命周期resident/footprint高水位不作区间峰值相减，不冒充分配计数。单候选pilot不判优化收益。
- XCTest有1条实际QoS priority inversion runtime warning；保留原文，不以UI通过称无告警，也未据此判定性能根因。

## 键盘前置的实际结果

六个明确诊断附件完整，无缺失/重复/未知；3张原图亲看、3份完整AX已读，另3张各启动末态图也亲看：[visual-review](../../../output/performance-wave1-20261209/native-arrangement-after-r10-review/actual-analysis/visual-review.json)。

1. 返回动作库后，搜索“厚球分离角控制”保持且有光标，QuickPath `Speed up your typing… / Continue` 覆盖底部。AX中训练Button存在于覆盖层后，不等于当时可点。
2. 点击真实Continue后，提示消失，但普通QWERTY键盘仍在、搜索值不变。
3. 原生Return后，键盘/提示消失、搜索值不变，底部五Tab可见；实际训练Button类型为Button。原 `ready(app.buttons["训练"].firstMatch)`、原tab动作及所有排课/历史来源后置断言均通过。不能反向声称已取得r9的AX类型，更不把此前失败归因为Any/Button类型。

这些AX/PNG是先后采集，非原子快照；只证明本次手机路径，不能代替Pad或真机连续性能。

## 业务拒收根因与边界

旧 reader 拒收 `business_mismatch / source.set.unitLabel / expected '颗'`。实际最早 bootstrap-source 原件是 `attachments/00F6F4B3-77C5-409D-9B35-995CE06D56F7.txt`，SHA `e988e4e36ad79bcf4a1c40f30a1f0c30d2aeaaaea5f98e63abd654ba65c9199d`，路径 `state.fixtures.persisted.sets[0].unitLabel` 为 **“球”**。后续共5份source回执/7个state边界皆为“球”，完整persisted图逐字段保持相同。全部原字段与逐文件锚点在 [unit-label-refusal-review](../../../output/performance-wave1-20261209/native-arrangement-after-r10-review/actual-analysis/unit-label-refusal-review.json)。

冻结两侧 `G4NativeScenarioSeeds.swift:100` 调用 `DrillSet(setNumber:1,targetBalls:10,madeBalls:8)`，未传unitLabel。冻结两侧 `DrillSet.swift:16,27,35` 的属性/initializer默认值及赋值为“球”。两侧Seeds SHA均 `674c95544e165efd341565ad7e5cfde0cd7eb51f88b6d76187c92b2d95753d64`；两侧模型SHA均 `31627217c28a3eb9c7abd493fd703ab176c130ed4eb284fdfc244f1febd3441d`。这是task seed调用既有生产模型默认，值在bootstrap已存在；不是后续播放或候选优化新写出的单位。

旧 `outer_business.py:172` 却期望“颗”，同包 `test_native_receipts.py:65` 合成fixture也误写“颗”。两者同错使既有离线用例未揭示此错。主控已独立确认可另立unitlabel-v2只把这一精确期望改“球”，加相邻拒例并重新分析同一原index；**本报告/原reader/原拒收不改写**。新分析器结果在独立目录另存并经主控、x02准入后才用于正式结论。

source seed明确写已提交8分钟；本次7状态dirtyBefore/dirtyAfter均false，没有native dirty999注入。离线已有dirty999反例仍须保留，但不能把本轮未脏状态说成真实未保存草稿验证。静态两侧同源支持oracle错误判断；本轮没有原版同方法执行，不能单凭候选结果宣称原/候选原生等价。

## 收尾与未完成项

本子任务仅fetch/clone/导出/离线读取；没有新job、设备动作、生产或冻结源改动。canonical complete已登记且保留资源，设备与远端cleanup由root处理；本文封存时未取得该cleanup终态，不擅自称已回收。原snapshot按root要求暂留。

后续仍需独立新reader准入、同冻结协议原/候选三轮交错完整执行与分析；本pilot不补作其中一轮。真实allocation count/bytes闭合和G5目标真机帧率/GPU/温升仍分别待验。正式六job未启动。
