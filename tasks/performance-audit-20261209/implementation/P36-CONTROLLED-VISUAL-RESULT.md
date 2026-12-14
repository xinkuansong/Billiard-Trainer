# P36 / Pad P40 受控姿态视觉对照 — 实际结果记录

2026-12-09；同模型 Test Engineer / UI Reviewer。**本轮未验收：Pad 原版实际执行在任务数值校验失败；其他三项被主控在排队期取消。r3唯一试跑905也在排队期取消、0执行；r4延长持触已获批准并完成任务源码/reader封存，尚未提交或原生运行，不判视觉或性能通过。** 生产、原冻结任务源码、历史解析器和旧随机样本均不改动。主控批准的 reader 保留严格条件；本轮没有完整单侧或可配对的视觉结果。

## 冻结输入、执行轮次与既有失败

任务配置仍是 closeup0、原 reseat 入口选固定合法 identity home、原 `applyPose`，3 次启动 × 2D/第三/第一人称 × 5 时点，12 秒持触。固定姿态仅用于任务夹具；不改变生产随机默认、相机、材质、保护区域、既有 previous 规则或浮点容差。来源见 [预飞](P36-CONTROLLED-VISUAL-PREFLIGHT.md)。

| 实际执行 | 队列号 | 冻结源码 | 当前验收状态 |
|---|---:|---|---|
| Phone before r1 | 897 | before `4fd2c9df…07cb3e7` | 构建通过；设备容量守卫失败；0 UI 执行，失败归档并完成资源收尾 |
| Pad before r1 | 899 | 同 before | 构建通过；实际 1 Failed / 0 Passed / 0 Skipped，首个2D阶段 Float 数值读取校验失败 |
| Phone after r1 | 901 | after `40678b2b…1113e3` | 主控 queued→cancelled，0执行，取消原件已归档+complete |
| Pad after r1 | 902 | 同 after | 主控 queued→cancelled，0执行，取消原件已归档+complete |
| Phone before r2 | 903 | 同 before，源码未变 | 897 的独立重试在 queued 状态取消，0执行，原件已归档+complete |
| Pad before r3 | 905 | before `41660996…7d7fa0` | 任务精确数值解析已修；因899暴露独立的12秒采集窗口不足，主控在queued取消，0执行，原件已归档+complete |

Phone 目标为 iPhone 17 Pro / iOS 26.2，Pad 为 iPad mini (6th generation) / iOS 17.0；实际 device/runtime 仍以各次 xcresult 为准，不将队列请求当执行证明。源的完整 manifest/SHA 见 [ROOT-FREEZE](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-ROOT-FREEZE.json)。

897 的 [原始归档](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-phone-before-r1-evidence)已通过完整回传及 SHA 校验。`build.command.json` exit0 / `TEST BUILD SUCCEEDED`；`lifecycle.command.json` exit1，真实错误为 `Managed capacity reached (8 total / 2 per type+runtime)`。冻结生命周期源码的容量分支在 `simctl create`、取得租约与子任务启动之前抛出，故无原生执行、无测试 xcresult 或截图。错误文案只说明总量或同类上限命中，不能据此推断两个计数同时达到上限。这是资源失败，不是采集器/产品 UI 断言失败；未伪造 index 或 0/0/0 通过摘要。

897 `fetch --complete` 已完成，只回收本 job 的 build/source；cleanup-response `snapshots=[]`，共享快照保留。独立核验：[RESOURCE-FAILURE.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-phone-before-r1-review/RESOURCE-FAILURE.json)。本子智能体未退役或删除任何模拟器；失败设备只交主控处理。

## 实际解析与图像审查边界

主控已独立审过 [r1 reader](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-analysis/README.md)并重跑 20 项合成测试；随后独立审过 [r2 精确重试绑定](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r2-analysis/README.md)及 3 项测试。r2 只将 Phone-before 的合法 job 绑定到 r2，另外三项仍精确 r1；源、selector、完整附件、Float 位值、前缀、原 ordered replay、至少两有效样本等条件不变。合成绿色不作为本轮原生结果。

实际处理新目录：[p36-controlled-visual-r1-actual-analysis](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-actual-analysis)。逐项流程为终态→fetch+SHA/receipt→原件完整 mode/字节清单→独立 CoW xcresult 副本串行初始化与导出→实际 activities/manifest 建 index→单侧 strict analyze→同 role pair→逐张原图审查。失败和拒收原样留存，不自动放宽 schema/条件。

## 899 的实际失败与精确转换证据

[Pad 原版完整原件](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-pad-before-r1-evidence)回传 `verified=true`，source 仍为指定 before；真实唯一方法 `testControlledCueHomeVisualPadDiagnostics()`，在第一个 2D 阶段43.482秒失败。完整测试结果从独立 CoW 副本串行导出，未使用失败过滤；[原件保全记录](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-pad-before-r1-review/original-preservation.json)确认整个归档1358个文件及目录的完整mode/内容前后不变。

实际只留下 **8 个目标附件**：5 PNG、timeline、lifecycle raw、final pose raw；校验 final pose 时抛错，包装 lifecycle JSON 未形成，更未进入其余8阶段。批准的 reader 建立了 [实际部分 index](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-actual-analysis/pad-before-r1-index.json)，明确列出缺失73项并 exit2。没有放宽81项门槛、伪造阶段或称已完成原有序重放/视觉审查。5张原图完整保留，此失败轮没有对侧可比图，不判视觉等价。

失败并非原始姿态值与 Float bits 不一致：[final pose 原文](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-pad-before-r1-review/attachments/71F068A6-76FF-4FA7-B15F-5A42F53F9072.txt) SHA `e15fb011fb997d49431ba6fef38888d5e920f3ff9c10c552b0c860b9feec9e81` 的61组，在 Python 正确 binary64 解析下全部相等。用**同一原文和原 XCTest 转换**在本机 Foundation 重现6处失败，分别是 model/presentation 矩阵的三个对角；首个原校验顺序为 `cue.modelWorld[0][0]`。原JSON值 `0.0010945576941594481`、Float bits `3a8f7743` 对应 Double bits `4562690579313459200`，而 JSONSerialization 返回 NSDecimalNumber，再经 `as? Double / doubleValue` 得 `4562690579313459198`，偏低2 ULP。完整逐字段记录在 [Foundation 原转换回放](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-actual-analysis/pad-before-r1-macos-foundation-replay.json)。本机回放不冒称又执行了一次 iOS17。

这是**任务测量消费者的转换缺陷**。两侧/两设备共用同一消费者，故主控取消尚queued的901/902/903，避免继续明知有同类风险的执行；不能写这三项也已实测失败。各取消原件 `verified=true / evidence_available=false / started_at absent`，无执行/截图/index；[三项 fetch 回执](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-actual-analysis/cancellation-fetches.json)保留实际命令/退出值。完成最后引用任务后，队列按既有引用守卫回收远端两旧共享快照；本地封存原件仍保留。

899 完成归档后的首次 complete 因诊断模拟器保留而未删除 build/source。只读检查的真实 UID 为 `7FD1CCBC-F350-4A49-A53D-EDC027C78B04`，registry temporary/failed、无lease、实际Shutdown、唯一job引用899；见 [检查原件](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-actual-analysis/pad-before-r1-device-inspection.json)。主控随后报告已精确retire/deleted并remote-cleanup；本子智能体没有修改任何设备或其他job。

## r3 修正与尚未关闭的验收

主控批准的最小修正仅在任务 XCTest 读取 scalar 时：NSDecimalNumber 保留的精确十进制文本→Swift Double，普通二进制 NSNumber 保持 doubleValue，Bool显式拒绝。原 `Double(Float(bitPattern: word)) == number` 数值条件、返回Float原bits和其他全部姿态/图像/阶段断言保持；不以Float反向舍入、不加epsilon、不丢value。原+0/−0数值相等合同保持，符号仍来自原Float bits。

同实际61组原文：原消费者6失败，候选 **61/61原位值一致**；真实桥接的 `is NSDecimalNumber` 为6组，其余55组走二进制分支。21个实跑正反例为5接受/16拒绝，包括相邻 Float 位、相邻 Double 值±1 ULP、原错误−2 ULP、Bool、非有限、坏文本/位串和负零合同。第一版全数使用stringValue会把普通NSNumber显示串截短而新增9处不等，原失败候选/日志仍保留，没有冻结或提交。详 [r3 准备与回放](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r3-preparation/README.md)。

双侧新r3仅1任务测试文件变化，其他4915文件/执行位保持；19项既有跨侧差异未变。生产pose不改，原r1/r2工具/源不改。完整overlay parse和本机真实SDK对iOS17部署目标的helper typecheck通过；不是完整App构建或原生运行。主控已独立复跑实际61组+21正反例并审定封存；唯一Pad试跑905在queued阶段取消，**无原生执行**。

899的完整timeline还证实采集窗口不足：五次完整采集在相对请求约4.87、8.73、12.57、15.77、18.99秒结束；真实手势返回12.507507秒。排除已知pose转换错误后也只有sample1符合原窗口与其余完整条件；真实valid仍为0。主控据此取消905，避免重复已知协议限制。[905取消归档](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-pad-before-r3-evidence)已verified+complete，无截图/xcresult/index。新的[26秒固定持触提案](P36-CONTROLLED-VISUAL-R4-PROPOSAL.md)按原最大全组采集耗时预算，保持五个早期请求offset、全字段和每阶段≥2有效组。主控批准后已完成[r4准备交付](P36-CONTROLLED-VISUAL-R4-PREPARATION.md)：双侧仅任务测试三行变化、各4915其他文件不变，reader13项合成边界测试及原61+21数值回归通过；**尚未提交或原生执行，不追认旧12秒协议通过**。

待验仍为新的四次原生采集、每次完整81目标附件/9阶段/3启动、原有序 placement 精确重放、实际模型/呈现姿态与 first-placement 输入、Phone/Pad逐张原图对照。PNG/AX/投影是顺序观察；原Dictionary顺序不改，multiset另列，不把本轮新数据倒填旧r6或推断出现概率。

**当前：视觉等价未验收，性能/G4 未关闭。** 本轮失败、取消和局部修正各自独立记录，不将测量工具修正通过当作App视觉通过。

## 2026-12-10 r4实际更新（不覆盖旧失败）

Pad-before r4 队列907已实际1 Passed / 0 Failed / 0 Skipped，完整81附件、51/51原有序重放、42/45有效采样（九阶段4/5/5×3）、45张原PNG直接审查完成。原件字节/完整mode保全。详 [原版r4实际报告](P36-CONTROLLED-PAD-BEFORE-R4-RESULT.md)。候选Pad-after r4队列909已由主控提交，尚无实际结果；Phone本协议未采集。当前仍不判A/B视觉或性能/G4通过。此前正文“尚未提交/无完整单侧”为各轮当时状态，保留历史，不用于当前907状态。
