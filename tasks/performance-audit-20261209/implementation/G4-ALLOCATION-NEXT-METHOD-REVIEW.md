# G4 下一种分配对照方法：只读可行性复核

2026-12-10。角色：QA / 性能测量方法审查。已读 G4 原合同、`G4-ALLOCATION-COUNT-CLOSURE-REVIEW.md`、现有完整 Statistics/TOC、五组共享 runner 与 coordinator r2；只查询本机公开工具帮助、recording options 和手册，并核 Apple 一手说明。**没有录制、构建、操作设备/远端/队列，没有改生产、task source、reader 或任何封存证据。唯一新增文件是本报告。**

## 结论

**可以准备“独立单侧进程、完整生命周期、全部 Heap Statistics”的对照，作为 G4 分配资源代价的新测量口径；当前证据还不能放行。** 它不需要把分配事件切进纳秒业务窗口，避开已被实证否定的边界分类。但当前 runner 每个进程同时跑 A/B，不能直接拿它的总数比较原/候选。必须先有 task-only 的单侧、单 profile 入口与完整语义回执，明确把启动、夹具、预热、支撑代码和退出全计入，再完成采集能力与样本门槛。

原 G4 要求同配置 Release 对照、分配/峰值/常驻内存、离散至少 30 对有效样本、冷热分列、连续至少 3 轮。它没有要求分配必须由纳秒窗口积分得到。因此，**经主控预先确认测量对象后，30 对完整进程样本可以提供该工作包的累计分配证据**；不是把 1 个进程内 30 次调用当 30 个分配样本，也不能用整组混合总数证明每个 profile 都无回归。它不能反推原 1,200 个业务 phase 的精确分配、单次热调用成本或相同时间窗内峰值。CPU/主线程、存量/峰值、真实连续 UI、G1 和未决视觉仍各走原合同。

推荐优先小规模检验该整段方法；公开 `malloc_history -allEvents` 作为第二候选，仅在需要逐事件解释时再做能力验证。没有证据支持继续猜私有 trace 格式，或重新包装已失败的 range 方法。

## 1. 实际可用证据与测量对象

Apple 说明 Allocations 记录 heap/anonymous VM 的数量与大小，可由 Statistics 查看累计类别；WWDC 的完整分配历史包括已释放对象。这与 footprint/净存活不同。[Apple：Gathering information about memory use](https://developer.apple.com/documentation/xcode/gathering-information-about-memory-use)、[Apple：Analyze heap memory](https://developer.apple.com/videos/play/wwdc2024/10173/)

本轮亲读既有 `alloc-launch-capability-r2-analysis/all-statistics.xml` 的真实行：

| 全记录字段 | All Heap Allocations | 意义与禁止替代 |
|---|---:|---|
| count-total | 120,876 | 此记录 Statistics 所报告的累计 heap allocation 数；不是 count-events |
| total-bytes | 25,376,864 B | 此记录累计 heap allocation bytes；不是 RSS、存活峰值或业务源码请求字节的当然总和 |
| count-persistent / count-transient | 17,433 / 103,443 | 两者相加等于 count-total；仅 persistent 不含已释放的 churn |
| persistent-bytes / transient-bytes | 2,151,040 / 23,225,824 B | 两者相加等于 total-bytes |
| count-events | 221,500 | 是另一字段，不能冒充分配次数 |

采用候选公式：对每个合法进程记录 `N = Heap.count-total`、`B = Heap.total-bytes`；一对报告 `N_after − N_before`、`B_after − B_before`，保留原值和分布。**不减 startup/floor，不除迭代数伪造单次净成本，不把相邻两次存活内存相减。** `All Anonymous VM` 单列；不将总类、Heap 子类及同地址 VM backing 重复相加。Allocations 还不覆盖 private Metal 资源，不能据此宣称全部 GPU 内存无回归。[Apple：Analyzing the memory usage of your Metal app](https://developer.apple.com/documentation/xcode/analyzing-the-memory-usage-of-your-metal-app)

这一定义是“指定工具/配置对指定 PID 的完整记录累计 Heap 统计”，不是未经证明的所有分配器 API 调用宇宙。保留 realloc/allocator rounding 等工具语义，不把它重命名成 C `malloc()` 调用次数或逐个 Swift 对象数量。

**30 条 / 5,248 B 旧差额没有被解决。** 整段方案可以直接使用公开 Statistics 总量，不必先给缺失 List 行猜时间；这只是不依赖有缺口的 List 作为总量计算器，并不证明 Statistics 自身捕获完整或消除旧缺口。逐类别/List 核对继续作为诊断；不能假称其逐事件账已平，不能把未知丢失固定补 30。若后续任务仍要求“事件级完整账本可独立重算总量”，这条 Statistics 路径尚不满足该加强条件。

## 2. 为什么当前产物不能直接重用为整进程 A/B

- `G4AllocationBusinessRunner.swift:150–163` 的 `pair` 在同 PID 执行 old 与 new，按 AB/BA 交错，并在窗口外比较结果。`g4-allocation-identities.json` 是 **15 个业务 profile + 5 个 floor profile、每 profile 60 行，总 1,200 行**。当前一个组的进程总量包含双方、验证和整个组的其他工作，不能从中解出某一侧。
- `Runner:274–308` 的 A1a 还包含 256 memo 的独立持有/清理检查。不能把这个整组成本误标为“same-completion-240-reads”成本。D4:695–746 有资源预热、两套内存容器、双侧 access flags 与完整比较；单侧提取时必须保留业务前提，不能只裁计时闭包。
- 当前 task launch:63–80 的 ready/go 是 50 ms 轮询、deadline 45 秒。它在原业务计时外，但**在整进程测量内**，轮询次数随录制启动延迟变化。JSON 编码、hash、receipt 写盘、验证及 task UI/framework 初始化也在整段内；不能假定两侧自动抵消。
- 当前 task launch:83–91 已在 runner 返回后写 finished、`exit(EXIT_SUCCESS)`；coordinator r2 已有 launch/PID/executable/nonce、finished、exit(0)、writer/group 退出和封存检查，可作为未来接线基础，不能把本地合同测试当真实录制成功。
- 旧 capability TOC 同时写 target `exit(0)` 和 recording `end-reason=Time limit reached`，且尾部导出时域超过 TOC duration。它**不是“记录完整覆盖正常进程退出”已经成立的证明**。新合同需要独立核目标退出发生于 recorder 有效采集中、目标正常结束触发收尾、最后数据已封存；不能只检查 exit 字段、延长 time-limit 或按 TOC duration 截尾。

现有 ready/go/finished 能证明业务先后，不能单独证明 pre-main 的每一条分配都可枚举。公开 launch 捕获、无截断记录、目标/退出身份与校准控制共同构成采集准入；如果仍发生 time-limit/丢事件/提前结束，就拒收该样本。

## 3. 最小具体方案（仅建议，未实施）

### A. 先取一个工作包的一对能力样本

优先选择 A1a `same-completion-240-reads`：当前共享 runner 已有确定 201-point prediction、完整 route/impact/CGPoint 比较及明确 240 次消费。首先只准备 **original 1 进程 + candidate 1 进程**，不足 30 对，明确只作能力与成本探针。

1. 新 task-only 入口冻结 `{source/binary, side, profile, pair, fixture, precondition, iterations, nonce}`，每 PID 仅执行一个已选侧。保留现有真实 work/consume/返回结果；源提取须逐语句逆向审查。保留完整结果并在进程外作既有 G1 精确比较，不能为形成单侧样本在被测 PID 再调用另一侧。新协议不能继续声称旧 1,200 行合同逐字未变。
2. 按 profile 保留已定义的对象冷热。例如 repeated profile 的 memo 建立及首消费预热在该侧进程中完成，成本也计入；original 不凭空创建 candidate memo。双方同样的业务输入、重复数、资源/owner/数据前提保持。`new memo` 不叫 OS 冷启动；新 PID 也不保证系统文件缓存冷。不能为了看见更大差值私自增加循环倍数。
3. 从 `xctrace --launch` 启动对应实际安装 executable，以单 PID 完整轨迹采集到正常退出，不使用 inspection/time-start/time-end/window 参数。不附着已运行进程，不在 finished 后人为继续空跑，不用 time-limit 终止作为正常完成。time-limit 只保留失败上限。finish 回执必须写在正常退出之前，scope/autoreleasepool 的既有释放顺序保持，进程退出不冒充所有对象正常 deinit。
4. recorder 真实退出、owned writer/group 全结束、两次稳定检查与原件封存后，只在独立副本完整导出 TOC/Statistics。优先读取唯一 `All Heap Allocations` 行的整数总量，验证字段存在、非负、persistent+transient 守恒、唯一 run/PID/side/fixture 和 source/binary 身份；任何日志丢失/截断/超预算/超时/未知 writer 均拒收。保留 List 差额诊断但不用其时间切片构造 N/B。
5. 输出能力样本全量 raw 与耗时/trace/临时缓存大小、实际 ready 轮询次数、回执字节数。轮询/支撑占比若不稳定，先解决 task-side 协议（例如真正有界阻塞通知，需另审和实测），或如实接受其为整段成本、标结果不确定；不能事后减掉估算的轮询分配。

完整采集控制应覆盖：短寿命分配后释放、重复地址再分配、realloc、已知块大小和数量、正常退出；负控制至少有提前 recorder 停止、超时/非零退出、错误 PID/身份、损坏/缺失统计。它们验证工具协议，不将 known malloc 请求数当业务总量，不能用控制通过补出未知事件。本轮没有执行这些控制。

### B. 能力成立后再决定样本规模

每个正式离散工作包至少 **30 对独立进程**，按 AB/BA 交错，保留所有有效原值及被拒原因，分别给 N/B 的 p50/p95 和逐对差。一次进程中重复 30 次、只得到一个总量，仍只是 **1 个 aggregate 样本**；不能拆成 30 个。floor 可另报同协议 whole-process floor，绝不相减伪造净分配。

成本算术：15 业务 profiles × 30 对 × 2 侧 = **900 个进程/trace**；若 5 个 floor profiles 也各作 30 对，则再 300，共 **1,200**。这是候选全覆盖上界安排，不是建议立即提交。5 组 × 30 对 × 2 = 300 个“整组进程”虽更少，却只能给混合组总成本，不能替代 15 profile 的分别结论。若改为每组只录一次，只有一对，不能称原 G4 已满足。

现 coordinator 的单 trace 1 GiB、job evidence 8 GiB、free 12 GiB 是拒收阈值，不是容量估算；不能把 900 trace 一次放进旧 job。先两 trace 实测录制/封存/临时占用峰值与留存体积，再由主控串行分批、设置预算。UI/真实启动消费者另按原连续场景至少 3 轮，不能把合成 runner 的 3 次运行称为原生连续交互通过。Allocation recording 的插桩成本也不能混进无插桩正式 CPU/延迟收益；Apple 明确指出完整 malloc/free 回溯采集会增加测量成本。[Apple：Analyze heap memory](https://developer.apple.com/videos/play/wwdc2024/10173/)

## 4. 公开事件工具：有入口，尚未有本轮可封装证据

本机 `xctrace 27.1 (27A9275)` 的 `record --show-recording-options` 明确只打印配置、不启动录制。实际默认显示 `discardEventsForFreedMemory=false`、`onlyTrackVMAllocations=false`、record all types、`discardUnrecordedDataUponStop=true`。最后一个选项不能凭名称解释为“全事件一定保留”；未来要在录制端固定实际配置并用控制验证。当前 recorder 固定 26.0，不能把本机 27.1 的参数支持移植过去。

本机 Apple 提供的 `malloc_history(1)` 手册有公开 **`-allEvents`**：列出所有地址的 allocation/free 历史，接受 PID、进程名或 memory graph。`-allByCount`/`-allBySize` 则是当前存活（或 highWaterMark 时存活），不是累计分配替代。`-highWaterMark` 还会改变观察集合。Apple 也说明这些命令可分析 macOS/Simulator 进程。[Apple：Analyze heap memory](https://developer.apple.com/videos/play/wwdc2024/10173/)

`MallocStackLoggingNoCompact` 用于保留立即 alloc/free 的短寿命记录；本机手册明确同时设置 `MallocStackLogging` 时后者优先，不能盲目两个都开。旧文档证明此模式目的，但实际模式以目标版本手册及原生控制为准。[Apple：Enabling the Malloc Debugging Features](https://developer.apple.com/library/archive/documentation/Performance/Conceptual/ManagingMemory/Articles/MallocDebug.html)

公开 `leaks -outputGraph ... -fullStackHistory <pid>` 可保留 available 的已释放历史，供离线 `malloc_history <file.memgraph> -allEvents`。这是值得检查的 **pre-exit snapshot 全历史候选**：从启动打开 logging，在任务末尾有界保持活进程后保存 memgraph，再让它正常退出；不必猜 .trace 私有二进制。但它的终点是 snapshot，**不是正常退出后的完整进程寿命**，也未证明真实 iOS Simulator 工具权限、所有事件文本字段和跨工具一致性。本轮无现成已核 full-history memgraph/导出，因此不能给出已验证 parser 或 event identity。

此外 `leaks -atExit` 虽是公开选项，却默认设 `MallocStackLogging=lite`；本轮未验证它如何通过现有 simulator launch 链观察实际 App，而不是 simctl/宿主 helper。不能直接把 Mac 命令样例当 simulator 成功方案。若继续此路线，先只验证完整历史保留、重复地址的不同生存期、realloc 和结束截点；事件 identity 应来自实际记录/序列与 alloc/free 状态机，绝不只以地址去重，也不能借它恢复未知纳秒 phase 边界。

既有 trace TOC 只公开 Allocations `Statistics`/`Allocations List` legacy detail；没有已观察到的原始 allocation-event schema。已有 identifier 可区分已导出的对象，却缺 30 条明细，且显示时间不足以精确分类。没有支持去解包私有 store、猜 ID 连号、通过字符串搜索二进制格式或自建 malloc swizzle 来填空的依据。`malloc_statistics_t` 仍只提供存量/高水位/保留空间，不是累计计数。

## 5. 本次建议与遗留门槛

建议主控只考虑批准 **单 profile、双单侧进程的 task-only 方法准备与两 trace 能力试验**，再决定是否值得扩大；不能直接排 900/1,200 trace。若小样本 startup/支撑噪声吞没差异，就保留不确定，不把既有 CPU/G2 工作量减少套成分配收益。

仍未闭合：旧 30/5,248 B 明细缺口；完整进程采集能力及退出覆盖；单侧提取的 G1 结果等价与缓存前提；足量交错样本；正式 UI 分配成本、缓存容量/峰值/常驻及视觉硬门槛。Whole-process 方法可以新增严谨的资源成本证据，不能回写旧失败或宣称已证明原精确 phase allocation。

## 只读锚点与身份

| 实际读取路径（相对仓库） | 行/对象 | SHA-256 |
|---|---|---|
| tasks/performance-audit-20261209/planning/INVARIANTS-AND-VALIDATION.md | G4 原合同 | 33afb145170ca292ba88884b7a100256c018c7edd1342206efff082ea1a1b96a |
| tasks/performance-audit-20261209/implementation/G4-ALLOCATION-COUNT-CLOSURE-REVIEW.md | 旧范围反例与缺口 | cd13cb02cec275c3038eae95e6894b4986743e08a95dd38cc31b3d735d988269 |
| output/performance-wave1-20261209/alloc-launch-capability-r2-analysis/all-statistics.xml | 全程 Heap 原始行 | 080b91457b9b46d44ad8becd34ef062bc794fa04e3c0c93e894dc4afb3be2547 |
| output/performance-wave1-20261209/alloc-launch-capability-r2-analysis/toc.xml | launch/exit、Time limit、导出 schema | 58d1e1f2af2a0b8a635138ebad5e5958b506d028db01551998dd2038eaf1d9e1 |
| output/performance-wave1-20261209/g4-allocation-business-r2-source/source/CuePhys/G4AllocationBusinessRunner.swift | 150–163 pair；274–308 A1a；695–746 D4 | da9c0abe64d7e232f8615380a080e4f892a47a072ca2e46ffab48b8f608816e2 |
| output/performance-wave1-20261209/g4-allocation-business-r2-source/source/CuePhys/G4AllocationBusinessLaunch.swift | 63–91 readiness/finished/exit | a23f497da24cd932972cee056966226162a30f2e69d6e0206acbe67d9e914198 |
| output/performance-wave1-20261209/g4-allocation-launch-coordinator-r2-preparation/payload/scripts/g4_allocation_business.py | 128–147 退出/finished；368–399 封存/导出 | 4585933181198e67be73c182636c3ff70eeee33a0e264b625eaaf621b7afa787 |
| output/performance-wave1-20261209/g4-allocation-launch-coordinator-r2-preparation/payload/scripts/g4-allocation-identities.json | 15 业务 + 5 floor / 1200 行 | 25b4f5fe53ebeff2e297e80cc5e0b185cce0da1baebbcbf24f657ca26eac1028 |

本机只读命令：`xcrun xctrace version`、`xcrun xctrace help export`、`xcrun xctrace help record`、`xcrun xctrace record --template Allocations --show-recording-options`、`man malloc_history`、`man leaks`，以及 SDK malloc.h:535–538。本机 xctrace executable SHA `1820e9bafac5a8710535a63c43716094d28fbbc7eb39839277bf2ddd53b12e29`；malloc_history executable SHA `4d61e15f132b396044c43a5b86d3151619acd13759b379e487d43a8fa6499edf`。命令仅查询公开接口，未对任何进程运行 malloc_history/leaks，也未创建/修改 trace。
