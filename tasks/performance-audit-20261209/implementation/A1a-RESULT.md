# A1a 实施交付：同完成预测的派生复用

> 当前状态：已集成；26个逻辑方法已有分轮通过证据（r2＋Pad17 r6）。G3特写位置与G4仍待验，G5后置。下方首段保留最初交接时点，后续实际结果见文末。

2026-12-09 · **已实现，尚未构建或运行；不声明验收通过。** 本次仅修改既有 d01 worktree 的四个获准文件。主树仅新增本报告与 `A1a-TESTS.json`。当前停止写源，交主控独立审读、收录、冻结与 Mac mini 串行验证。

## 前置与身份

B00 证据位于 `output/performance-wave1-20261209/b00-r1-evidence/evidence/`。本子智能体回读 `test-summary.json`：Passed、6 passed / 0 failed / 0 skipped / total 6；build exit 0 与六个 selector 的 details 审核来自主控已给的反馈。A1a 不沿用 B00 的通过状态。

工作树：`/Users/song/.codex/worktrees/cuephys-performance-audit-20261209/d01`。基线 HEAD：`c9a35029451b7648a63532272dfed29173fceeea`。真实文件 SHA 和逐方法行号在 [A1a-TESTS.json](A1a-TESTS.json)。本轮读取/遵循现行 P0 与不变项合同，TP15 固定亮度及当前输入方向规则；无坐标、物理、画质、帧率、调度间隔和门控改动。

## 改动

| 文件 | 实施内容 |
|---|---|
| `CuePhys/Core/Scene/TrajectoryRenderer.swift` | `CompletedPredictionPresentation` 仅在完成结果上持有 MainActor 懒 memo，首碰、boundary、route、CGPoint 分别惰性；nil 是完成状态。原 raw 入口保留；新 completed draw 贯通画线、实际首碰球选择及 ghost/contact。每结果无历史字典。 |
| `CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift` | SolvedShot 持有共享 memo；同次后台完成的 preview/current 共用一份，sequence 的同步赋值/镜头完成回调也捕获同一包装。四处 draw 传完整 SolvedShot，free aim 两处用同份首碰/二维 route。一个 VM 级弱引用 Combine 内存告警订阅仅丢弃可重建派生值。 |
| `CuePhysTests/TrajectoryRendererTests.swift` | 完整保留原文件和 B00 追加，再新增 6 个 A1a 方法：16 夹具位等价/二维映射、真实工作计数、换结果/清空/释放、raw/completed 几何与 ghost 对照、renderer 懒计算、入袋 Playback 重排后的 frames 不变。 |
| `CuePhysTests/PositionPlayFreeAimTests.swift` | 完整保留旧测试，再追加 2 个方法：真实 VM 重绘+连续输入+新交付共享身份；实际内存告警+重建+清桌晚到拒绝及释放。复用既有合成盘面和有界状态等待。 |

完整 diff：`git -C /Users/song/.codex/worktrees/cuephys-performance-audit-20261209/d01 diff -- CuePhys/Core/Scene/TrajectoryRenderer.swift CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift CuePhysTests/TrajectoryRendererTests.swift CuePhysTests/PositionPlayFreeAimTests.swift`。测试文件 diff 含此前已收录的 B00 243 行；主控集成不能重复追加。

## 有意保持的边界

- 原三个 computed properties 的算法不变，只插入 DEBUG opt-in 工作探针；未接入页面仍走 raw fallback。raw 可变 recorder 追加后继续反映新帧，不能按指针缓存。完成结果稳定性的实际写入链见 [A1a-PREFLIGHT.md](A1a-PREFLIGHT.md)。
- memo 本身 MainActor 隔离，raw 计算属性仍可在原 worker 使用；未给 ShotPrediction/Recorder 增加 actor、Sendable 或全局 revision。已核 SolvedShot 构造者及 drawPostContactPair 的直接调用者都位于 MainActor；最终以编译器验证为准。
- 三维 route 与二维投影共用分段结果，X/Z→CGPoint 原公式未改。minimal 仍取当前方向；显示开关、特写门控、当前场景 target fallback 和目标可见性仍每次处理；不缓存最终 UI snapshot。
- boundary memo 暂无生产独立消费者，只作为完成事实的兼容/测试读取入口保留。生产 route 首次仍调用原 `cueRouteBoundary`，缺帧 fallback 仍可能调用原首碰；不声称冷首次所有排序合并为一次。
- `DailyCloseupTrajectory.protectedCuePath` 保持原调用与 nearest-time/输入顺序语义；这部分扫描仍在，不与 route boundary 合并。
- 预测 epoch/context/board/cancellation、严格 current gate、single-flight/latest pending、24 Hz 启动策略均未改。旧完成参考可显示，不因此可出杆。
- 每个不同的存活完成包装最多缓存 O(P) route / CGPoint；碰撞实虚段合计不超过 P+2 点。current/live、回放返回及短期闭包可能共同持有，不能写固定两份或宣称立即释放所有旧引用。内存告警清三处当前槽内 memo，短期闭包仍随业务生命周期释放；无全局 cache、无每结果 observer。

## 可复核测试与计量

新增 **8** 方法，建议复跑既有 **18** 方法，共 **26** 个明确 selector，详见 JSON。每项当前 `not_run`；不要整文件运行，其中有其它媒体/写盘用例。主控应按实际 xcresult 核对 Passed/Failed/Skipped 和方法身份，0 执行不算通过。

计量使用现有 `PerformanceProfiler.recordSample/callCount`，每次测试使用 UUID 前缀且同步 TLS scope。每个 raw 计算属性或二维投影入口只查一次 TLS；循环内只判可选 prefix，启用时才记录。无共享 begin/end、全局 reset、未同步 enabled flag。samples 的 ms=0 只承载实际工作计数，**不是耗时**；Release 没有这些 DEBUG 探针。

`testCompletedDerivedWorkCountsActualLoopsAndCachesNil` 将输出 `A1a-actual-derived-work-counts` JSON XCTAttachment，包含真实触发的 segment、sort 调用、event 检查、CGPoint 转换次数。对照是 raw computed route/impact + 与原 VM 同公式的生产投影函数；候选是同结果 memo。原/候选消费各 240 次，不把数组长度算式作为测量值。

| 固定 201 点、有效首库/首球夹具 | raw 预期 | memo 预期 | 当前证据 |
|---|---:|---:|---|
| 实际 segment distance 循环 | 48,000 | 200 | 已写断言，未运行 |
| 实际 CGPoint 元素转换 | 48,720 | 203 | 已写断言，未运行 |
| 首碰 sort 调用 | 240 | 1 | 已写断言，未运行 |
| route boundary sort 调用 | 240 | 1 | 已写断言，未运行 |

另测 240 次 nil 首碰只有一次 raw 派生；未请求分量工作为 0；丢弃 memo 后再执行一次合法派生。renderer 测试调用真实 raw/completed draw，比较节点几何 sources/elements/布局、变换、颜色/深度状态、ghost/contact；候选前故意扰动 ghost 可见性/位置，防止无操作候选继承 raw 结果而蒙混通过。此为 SceneKit 节点数据等价测试，**不等于 GPU 像素或真机画面验证**。

真实 VM 测试同时经过 repaint、free aim 特写与 12 次持续方向输入，断言辅助图确实存在、同次缓存身份、旧参考不能出杆、新结果替换、内存告警重建及晚到拒绝；没有仅数 helper hit 自证。Playback 测试用真实入袋预测及非空 rail occupancy，要求重排分支实际到达，再比较全部 frame 位值/运动状态与派生事实。

## 已验证与未验证

本轮已执行静态检查：

- `git diff --check` 通过；tracked diff 限定四文件。
- 去掉新增 DEBUG 块后，原 ShotPrediction 三个 computed properties 与 frozen HEAD **逐字一致**。
- 当前主树 B00 测试文件是 d01 候选的完整字节前缀；既有 VM 测试是候选的完整字节前缀。
- JSON 中 26 个方法在对应文件各有唯一声明，新增 8 / 回归 18，未把建议名冒称运行证据。

本子智能体没有 parse、typecheck、build、测试、App、模拟器、真机或 Release 采样输出；这些均待主控。本批不声称节省毫秒、提升 FPS、降温或通过 G1/G2/G3。已建议的局部 UI 对照、三档轨迹、临时俯视/返回、ghost/辅助开关、当前方向、出杆/回放/重打及最低支持 Runtime 仍须验证；实际原图/连续操作不能由本次节点测试替代。CPU/峰值/常驻内存及真机效果按 G4/G5 后置。

拒收时按这四文件中的 A1a 变更单独回退，保留 B00、既有断言和原失败证据。不得为获得绿色结果改变帧、物理精度、可见性、门控或测试容差。

## 集成r2实测更新

纯派生计数/逐点等价已通过；26方法中24通过，2个新VM特写夹具失败。已修订真实手势门控，待r4实测。 见[本轮完整结果](INTEGRATED-R2-RESULT.md)，原执行0/待执行描述为子智能体交接时点。生产文件在修订夹具期间未变化。

## r4复验仍失败，继续诊断

r4当前日志：两项VM新测试仍失败，初始closeup=nil、planar=0，首次nudge出现17点（预期0）；先前“仅sticky窗口过期”的解释不足，不能以一次测试修订当解决。已重读发现离散recompute会先更新gate，再由showGeometryPreviewOnly清VM快照，gate自身published/pending去重可与host分叉；相同几何刷新不重发，非零调向才更改snapshot。此链在本轮生产未改；拟在测试附件记录真实门控状态，并用真实非零调向+新完成解建立有效消费者后再执行原精确计数/等价断言。尚无新运行结果，不预支修复结论。

## Pad17 r6：两项真实VM复验通过

`perf-wave1-ipad17-after-20261209-r6`，快照0d1a60e1…，iPad mini6/iOS17.0：两项方法分别1.617秒、0.651秒，均Passed；全作业19=17/2/0，不是整轮全绿。生产两个文件及其余10候选生产文件始终同r2，修订仅建立有效非零输入、新完成预测与真实非nil特写的测试前置。

主控读取continuous-input与memory-lifecycle完整附件：有效准备后gate pending/published一致、activeDragCount=1、host实/虚路径5/12点；40次测量重绘共routeSegment=14、planarPoint=17、两种sort各1；12次输入内这些派生均0且旧完成参考不能出杆。内存告警后两次重绘只重建一次；清桌与晚到窗口后gate/host/solved均清空，原弱引用及交付数断言通过。memory夹具最初确实出现gate已发布而host=nil，非零调向使host恢复，附件保留全过程，不能将前置等待误记成生产缺陷修复。

与r2的24个Passed逐selector合并后，26方法均有通过证据，索引见[A1a-PASS-EVIDENCE-R2-PAD17.json](A1a-PASS-EVIDENCE-R2-PAD17.json)。两个新VM方法实际Runtime为17；没有补写为Phone26通过。G1/G2逻辑证据齐备，P36特写位置G3仍未决，G4/G5尚未通过，不能整体验收A1a。

## 12-10受控特写补验

[Pad mini6/iOS17](P36-CONTROLLED-PAD-R4-PAIRED-RESULT.md)与[Phone17Pro/iOS26.2](P36-CONTROLLED-PHONE-R4-PAIRED-RESULT.md)原/候选均已真实执行并完成严格重放和原图审查。每种设备各3次启动×3视角，45对姿态值/位及9对首次选位结果一致；两种设备合计180原图已逐张查看，所采样构图与特写未见变化。主控独立复跑完整数据分析、核验原件并抽图复核。受控合法home分支仅在测试副本，生产随机默认不变。

这补足本轮P36/P40固定姿态对照，不把旧随机画面差异改写为通过，也不证明采样间连续呈现或所有机型。G4完整原生/资源代价和后置G5仍未闭合，A1a尚不标整体验收。
