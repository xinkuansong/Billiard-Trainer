# P36 / Pad P40 受控视觉 r4 采样协议提案

2026-12-09；Test Engineer。**仅提案，未修改任务 Swift、解析器、冻结源或生产，未提交新作业。** 建议两侧、两设备统一固定持触 **26 秒**，有效完成窗口 **[0.5, 25.5] 秒**；保留原五个请求 offset、所有字段与截图、每阶段至少两组有效观察、松手消失和 3 次启动 × 3 机位。这是新诊断协议，不能冒称原 12 秒协议已通过。

## 实际依据与预算

依据 seq899 Pad-before-r1 首个 2D 阶段的完整 [原始 timeline](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-pad-before-r1-review/attachments/CB30145A-BC42-447A-BA59-ED5D4A7492B8.json)，SHA `c13d320c5ee22c3010586db02bfe63407683334a6d259cfe2c686d6bd507357b`。可复算逐字段摘录：[ACTUAL-TIMING-BASIS.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-proposal/ACTUAL-TIMING-BASIS.json)。以下秒数相对真实 gestureRequestUptime，表内显示值四舍五入，JSON 保留原精度。

| sample | 原请求 offset | 实际开始 | 实际完成 | 全组耗时 | 实际 HUD 数 | 排除已知 pose 转换错误后仍满足原窗口 |
|---|---:|---:|---:|---:|---:|---|
| 0 | 0.8 | 0.839775 | 4.871231 | 4.031456 | 0 | 否，HUD 缺失 |
| 1 | 2.1 | 4.871253 | 8.727166 | 3.855913 | 1 | 是 |
| 2 | 3.5 | 8.727180 | 12.569176 | 3.841996 | 1 | 否，超过 11.5，且晚于手势返回 |
| 3 | 6.0 | 12.569186 | 15.771087 | 3.201901 | 0 | 否 |
| 4 | 8.5 | 15.771109 | 18.986249 | 3.215140 | 0 | 否 |

真实手势返回 offset 为 12.507507083006203 秒，真实 validWindowSamples 为 **0**，所有 pose 读取均记录 `Float bits/value mismatch`。上表的“排除后”仅定位另一个协议限制，不将 sample1 追认为通过，也不能推断 sample0 为什么没有 HUD。

设实测最大全组采集耗时 `d = 4.031456416472793`，首组开始 `a = 0.8397750416770577`。在五组均按 d 消耗的预算下，结束约 `a + 5d = 20.99705712404102` 秒；再预留 **一组完整采集 d** 的总调度/字段增长余量，并保留末尾 0.5 秒安全边界：

`hold = ceil(a + 5d + d + 0.5) = ceil(25.528513540513813) = 26 秒`。

该预算来自一个实际 Pad 阶段，不是分位统计、最坏时延上界或未来通过保证。全部五次请求仍为 `[0.8, 2.1, 3.5, 6.0, 8.5]`；串行队列可能晚于请求执行，必须如实报告每次开始/完成和各 AX 读取区间。不得把后几组称为“实际在请求时点采集”。不按设备或 A/B 分别调时长，不因不足动态加采、延长或重试。若新轮不足两组，保留失败/全部样本，另行复核。

## 最小拟改范围与不变项

基准为已封存的 r3 双侧源码；两侧任务 UI 文件当前 SHA 均为 `1ecb7a0cc51d9ed9d16b4759a4c4719f15803048726a5f5e6daad712b927e628`。以下行号取 [before-r3 的实际文件](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-before-r3-source/source/CuePhysUITests/V52DailyClearanceUITests.swift:3444)，after 同一任务块逐字一致。

| 位置 | r4 拟改／保持 |
|---|---|
| `runControlledCueHomeVisual`，3464 | 唯一持触常量 12 → 26；不得全文件替换旧方法的 12 秒 |
| 3465、3467、3479 | 五个 offset、3 次独立 launch、2D→第三→第一人称顺序全部保持 |
| 3495–3557 | 原串行截图及五 ID 的完整读取、原值/字节数/独立时间窗/错误记录全部保持 |
| 3560–3566 | press 0.15、原 -1pt 拖动、slow velocity 保持；hold 消费新常量；返回后原 3 秒消失断言及 30 秒收集等待保持 |
| 3582–3585 | 原公式保持：`start >= request+0.5 && end <= request+hold-0.5 && end < gestureReturned`，故新结束窗为 25.5；HUD、scene、layout、pose 的联合条件不变 |
| 3590、3599 | timeline schema **3 → 4**，protocol 建议 `p36-controlled-cue-home-26s-element-value-v2`；caveat 明说新 26 秒、保留 r6 请求 offset/完整读取而非 r6 hold；非原子观察不变 |
| 3595–3598、3608–3612 | 实际 gesture/window 回执使用同一常量；所有 5 样本原样保留，`>=2` 与完整采集断言不变 |
| `p36ValidateControlledPose` / lifecycle wrapper | r3 精确 NSDecimalNumber 修正保留；姿态 schema1、生命周期 schema1、全部 raw 绑定及原有序算法重放均不改 |

只需新任务 UI overlay 和新 reader 合同版本；不改 App 的 reseat/applyPose、相机、材质、布局、前缀保留、探针容量、原 solver、球的默认随机姿态或 Dictionary 顺序。早期截图与晚期完整观察仍分别按真实区间解释；26 秒延长了交互持续时间与后期观察条件，不能倒填 r6 画面，不能作为帧率/温升或完整性能 G4 验收。

reader 从当前 r3 新建 r4 目录，原版本保留。`receipts.py` 当前 7/53/58/61/62/110 行分别涉及 caveat/schema/protocol/hold/window/实际样本窗，拟仅同步明确的新协议常量；`controlled_contract.py` 只能绑定审核后真实新 snapshot/manifest/UI SHA 和指定 job，不能预填猜测身份。81 附件、9 stage、3 launch、role/nonce/PID/scene/node/raw、原 ordered replay 和几何 multiset 分列等核心条件保持。

## 需随最小补丁验证的边界

1. 固定 hold26 / schema4 / 新 protocol / window[0.5,25.5] 必须成套；旧 schema3、旧 hold12、混搭 label/window 均拒绝，旧 reader 不接受新轮。
2. 样本完成恰在 `request+25.5` 且早于真实返回可按原 `<=` 合法；超过窗口的相邻值无效。恰等于真实返回仍按原 `<` 无效；开始早于0.5无效。保留有限值、全字段、顺序和精确差值断言，不新增 epsilon。
3. 保留全部五样本（包括缺 HUD、晚到和 parse error）；只有一有效组、漏样本、错误 validCount、等待未完成均不能验收。结构正例用明确合成 fixture，禁止伪造899在26秒下的“实际结果”。
4. r3 的真实61组数值与21正反例继续原条件；原 solver/producer无修改，沿用其 SHA 绑定和现有拒例。独立 proof 比较除一个任务测试文件外所有文件与执行位不变，保留既有19项跨侧差异，不对齐旧测试。
5. 延长持触可能增加 trace 事件/AX载荷，不能用旧47条记录推断新轮上界。`BTAimCloseupHUD.swift:565,627–640` 的4096总事件／64身份限制，`AngleTrainingScene.swift:3547` 的128 reseat 上限，以及 reader 完整前缀/overflow拒收全部保持；若溢出即本轮证据不足，不截掉、静默重置或扩容喂绿。

固定手势预算每方法从108秒变为234秒，差126秒；这是9次 × 14秒的**配置增量**，不是实际运行时长预测。构建、导航、AX、封存等真实耗时另报。建议仍先一个 Pad-before pilot 实跑完整3 launch/9 stage，归档并审查真实81目标附件、每阶段有效组和原图后，再由主控决定其余三项；本提案不发起队列。

## 905 与旧轮状态

seq905 `perf-wave1-p36-controlled-pad-before-20261209-r3` 已由主控在 queued 状态取消，`job.json` 无 started_at，0 build/UI执行，不能称 r3 校验或视觉失败。[原件](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-pad-before-r3-evidence) 的 fetch `verified=true / evidence_available=false`；canonical `fetch --complete` 已回执，job remove=[]，远端无引用 snapshot `41660996779cea1e71509c157e75853550ad08ce033a1db3ba5553fc617d7fa0` 已按队列接口收尾，本地封存保持。没有截图/xcresult，不造 index。897/899失败与901–903取消继续保留。

**待主控审定此协议后才实施、冻结和运行；当前视觉等价、G4 与真机性能均未关闭。**
