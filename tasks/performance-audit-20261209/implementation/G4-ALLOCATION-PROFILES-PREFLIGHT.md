# G4 五域分配与内存：最小实施预飞

2026-12-09。状态：仅源码审查和设计，未改正式生产、冻结源或工具，未连接远端、构建、录制、提交作业。主控最新状态为 Allocations smoke seq879 queued；本报告没有收到其实际 trace，因此不宣称 attach、事件字段或峰值能力已通过。

交付前主控补充：Release r3 构建成功、5 方法 4 过 / 1 R1b 失败，失败在 benchmark:315 的 weak material 非 nil；R1b 的 90 对正文已执行。该生命周期结论仍未通过，须先核同构 control/SceneKit 清理边界；不能把正文样本完成说成 R1b 全项通过。本次未据此改任何旧样本或冻结源。

**后续实际证据勘误（保留上段历史口径）**：r3 的 activities 没有任何 R1b 样本附件；`continueAfterFailure=false` 在释放断言失败时中止，不能依靠 `defer preservePartial` 声称数据已留存。实际仅能证明执行到 `benchmark:315` 的释放断言；不能报告 R1b 90 对原始数据已可用、已完成逐对验收或通过。新任务副本已准备在生命周期断言前显式输出 `G4-R1b-PRE-LIFETIME-SAMPLES` 和生命周期 JSON，但尚未运行，这不补造或改写 r3 的缺失证据。

## 1. 最小路线与验收边界

沿用 [INVARIANTS-AND-VALIDATION.md](../planning/INVARIANTS-AND-VALIDATION.md):33–36：离散至少 30 对，连续交互至少 3 轮；冷热分别报告，保留原始样本与 p50/p95。分配仪器轮和无仪器时间轮分开。G2 工作量证明不能代替 G4，模拟器 G4 也不替代真机 G5。

建议分三小步，不新建通用框架：

1. seq879 真实结束后审核 PID、started 屏障、xcresult、TOC、实际导出字段与清理；随后用 **R1b 一个真实 profile、一对样本**验证 phase 与分配事件可关联。此 pilot 不计入正式 30 对。
2. 在新的 task-only Release 副本复用既有 **5 selectors、15 profiles、450 对业务样本和 150 对 floor**，按五域分短 trace；正式样本保持每 profile 30 对 AB/BA。增加缓存持有、清除、owner 释放的独立阶段；没有必要重新实现五套 workload。
3. 在已计划原/候选原生三轮中，为已有 App 进程内存读数补充可用的**绝对进程高水位**。结合分配 trace 的存活堆指标、候选缓存容量与释放证据验收资源代价。必要时仅对有疑点的原生消费者追加独立 Allocations 轮，保留 3 轮要求；不默认再复制一套所有页面的 trace。

**120 次新进程套件是可选扩展，不是本轮新增硬要求；900 次逐热点启动也不是默认计划。** 只有已有绝对高水位被启动噪声遮蔽、发生可疑增长且必须定位到某一热点时，再选择受影响范围加测。未经证明的指标仍标待证，不用扩大任务或更换名称掩盖。

## 2. 可直接复用的实际 profile

源码：`output/performance-wave1-20261209/g4-release-r3-source/source/CuePhysTests/G4ReleaseBenchmarks.swift`。这是同一任务二进制中的冻结原算法适配器 A 与实际候选 B，**不是两个真实 App 的页面性能**。所有 full equality、C sink、fixture 隔离和未保存字段检查继续保留。

| 域 / selector 后缀 | 实际 profile；每对规模 | 窗外准备、验证与边界 |
|---|---|---|
| A1a `testA1aRawMemoReleasePairs`，231–261 | `new-completion-first-use`：1 次；`same-completion-240-reads`：240 次 | 合成 201 点 prediction、3 events、5 recorder frames；warm memo 预热在窗外。比较 impact、3D/2D route 全值/位模式。新 memo 冷，不是进程/solver 冷。 |
| R1b `testR1bMaterialWriterReleasePairs`，293–317 | `new-material-first-write`：1；`same-color-120-writes`：120；`alternating-color-120-writes`：120 | 16 个显式独立材质，synthetic compatible shader；节点与 warm 首写在窗外，所有 uniform 相等。实际 writer，但无 renderer、GPU、真实画面。120×16 是逻辑访问规模，不是实际 allocation 次数。 |
| D1 `testD1BodyLocalAggregatesReleasePairs`，346–394 | `first-evaluation-new-fixture-template-8-cards` / `…-journal-empty-and-days`：各 1；`repeated-same-input-template-8-cards` / `…-journal-empty-and-days`：各 10 | 300 sessions+entries、8 template IDs，固定 owner/clock；fixture 创建在窗外。保留脏 duration=999、note 和 hasChanges。覆盖聚合计算，不是 SwiftUI body/详情编辑器或 TrainingGoal。 |
| D4 `testD4BundleAndArrangementReleasePairs`，425–477 | `uncached-raw-decode-12-including-identity`：12；`new-operation-new-item-R60-U12` / `next-operation-existing-item-R60-U12`：各 1 | 实际 Bundle 的固定 12 IDs，60 references、12 unique；原/候选独立 ModelContainer，结果全字段/顺序和权限检查数相等。资源/OS 已预热；新 operation 不等于磁盘冷。 |
| D5 `testD5ValidationAndIOReleasePairs`，491–531 | `pure-validation-T100-M150`：10；`new-file-save-load-transaction` / `existing-file-save-load-transaction`：各 1 | 100 templates、150 metadata（含 50 tombstones），真实任务临时文件。save/load/no-op transaction 中对称 JSON 编码原已在 work 内，继续保留；全 JSON 相等检查在窗外。不含用户文件、v1 迁移或 UI。 |

15×30=450 对业务样本；5×30=150 对 floor；合计 600 对、**1,200 个 variant work 区间**，另有生命周期区间。不能只报“五项采样”。首用/重复、同色/变色、new/existing 等分别汇总，不拼成一个收益百分比。

现有 `measured`:91–107 的 memory/CPU 读数、Sample 字典和 `finish`:140–184 的 JSON/附件都不是热点分配。`pair`:109–122 会同时持有两侧返回值直至等价校验，故当前进程高水位只能是**混合 A/B 套件包络**，不能分摊成某一侧的峰值；Sample 容器增长也不能误报为业务缓存泄漏。

## 3. smoke 通过后怎样精确划窗

最小 task-only 改动：现有 benchmark 增加 allocation mode；复用 smoke coordinator 的 lease、PID、started、stop/export/seal/cleanup 状态机；增加小的 phase 映射与基于实际 schema 的导出解析器。冻结 r3 不回写；也不改主队列 FIFO、空间守卫或正式 App。

- 每域测试进入时写唯一 run nonce、实际 App PID/可执行文件、group ready，等待 host **真实** `--notify-tracing-started`，再开始 workload。注册通知在 recorder 启动前。不得凭延时猜 recording 已启动。
- 在计量前预生成 numeric phase IDs 和静态映射：`run/group/profile/pair/order/variant/iterations/coldDefinition`。同一 OSLog/static signpost name，begin/end 用唯一 ID。只包围原 `work()`；fixture/prewarm、full equality、JSON、附件和等待均在区间外。失败也闭合区间并标 invalid，不能算有效样本。
- allocation mode 可在 `measured` 走简短分支：signpost begin → 原 work → end → 返回原值；按预分配的 ID/完成位记录阶段。原 CPU mode 不变。不得为复用 `finish` 伪填零 CPU 样本；allocation 分支独立检查 30 对、全部 phases、等价和 floor 完整后输出附件。
- 每域有限 trace，work 完毕后继续观察明确的 purge/owner-release/autoreleasepool-drained 阶段，**释放发生在 recorder 停止前**。随后 host 正常停录、确认 recorder exit、稳定封存、TOC/表导出；再放行测试完成和下一域。smoke 的最终 2MiB 块在停录后才释放，其 trace 不能证明那次 free。
- 最小调度可以一次 build-for-testing、同一个 lease 内普通测试运行五个已有 selectors，coordinator 仅增加五次有限的 group handshake。每组重新确认 PID，适应测试 host 重新启动；不能复用已失效 PID。若该小改动不能通过 pilot，退回五个普通队列 job，不为省构建重构 runner 或共享可写 DerivedData。
- trace 时长、空间预算根据真实 pilot 的持续时间与存储增速确定；smoke 5s 不能直接套给正式五域。超过预算/少区间即该组失败，不删样本凑完成。每组独立证据名，失败停止后续，保留 partial 与 cleanup 结果。
- 不把 smoke 中每 50ms 文件/JSON 轮询或 150ms sleep 搬入正式 work。仪器和 signpost 的扰动两侧对称，floor 原样报告，不盲目扣除 floor。分配轮所得 CPU/墙钟不混入无仪器收益结果。

### 实际 trace 必须先核什么

smoke `alloc_smoke.py`:22–39、165–192 只从真实 TOC 枚举含 alloc/malloc/heap 的表、证明非空，明确 `event_count_bytes_free_peak_validated=false`。它**没有**现成导出 phase/signpost 表；后续需从此次 TOC 选实际 Points of Interest/signpost schema，保存原 XPath/完整 XML，不能预写一个想象的表名。

| 待实证能力 | 使用条件 / 不满足时 |
|---|---|
| PID、process lifetime、时间轴单位与 origin | 除 PID 还保留启动身份；区间与事件必须在同一已验证 clock 上。不能直接把 CACurrentMediaTime 数值当 xctrace 相对时间。 |
| phase begin/end / ID / payload | 校验映射唯一、闭合且 work 全覆盖；采样遗漏与合法无分配须区分。没有 signpost 导出不自动认定区间可精确关联。 |
| 事件是全量还是抽样、是否丢失/截断 | 聚合行/样本权重不叫 malloc 次数；未知完整性明确 unknown，不把缺失当 0。 |
| malloc/calloc/realloc/free 的实际操作、size 单位、地址和顺序 | 使用实际 allocation lifecycle/sequence 标识处理地址复用；同地址重新分配不可合并。realloc 移动/原址扩缩按仪器语义解析，未核就不补算。 |
| Swift/ObjC/VM 事件分类、调用栈和初始存活集合 | 不把分类统计相加双重计数；无栈只能归属目标进程/时间窗，不能独断为候选代码。attach 前集合未知时不重建全堆峰值。 |

正式提取的最低指标为实际记录的 `allocationEventCount`、`allocatedBytes`，配合可证明的 `freeEventCount`、`endRetainedBytes`、`peakNewCohortLiveBytes`。每个值附统计定义、单位、完整性与来源表；不可用为 null+原因，不能填 0。**请求 513 次、循环 120 次、缓存命中次数都不能冒充仪器 allocation 次数。**

`peakNewCohortLiveBytes` 只统计本区间出生的分配在时间 t 尚未释放的字节和的最大值；不是整个 live heap/RSS/physical footprint 峰值。只有实际表提供可信初始存活集合和完整生命周期，或仪器已提供定义明确的区间 live-heap peak，才另报 `peakLiveHeapBytes`。跨区间释放继续关联原分配，不漏掉异步释放；native work 期间同进程其他线程的分配也在结果中，不能称纯主线程算法分配。

`endRetainedBytes` 默认同样只指该区间出生且在 end 尚存活的 cohort，可能包含刻意返回、等待 full equality 的结果；另列 owner-release 后的 cohort 存活，不把 work end 的正常返回值计为泄漏。

## 4. 五域缓存上限与释放验证

这些是内存增长机制和追加测点，不是虚构的已测字节数。保留原/候选相同 workload；候选特有持有/释放另报生命周期证据，不能拿不等量保留的对象直接算百分比收益。

| 域 | 当前真实容量机制 | 最小测点与必须保留的反证 |
|---|---|---|
| A1a | `TrajectoryRenderer.swift`:120–177：每个保留的 SolvedShot 一个 presentation，4 类 lazy 派生。VM 直接的 solved/livePreview/replayReturn slots 可别名；没有按所有历史结果索引的字典。不是全 App 固定 3 个对象上限。内存随 distinct live completions 的路径点数增长，**没有固定字节 cap**。 | 复用现有 before→持有 256 memos（共享同一 prediction）→discardDerivedStorage→释放 owner/池结束，trace 覆盖全部 free；记录实际派生数组点数及 payload 估计，估计不等于堆测量。256 是压力规模，不是生产容量。清派生后 prediction 仍保留属预期。补真实 VM memory-warning 路径及重建输出相等（VM:27–45），不能只调用 purge 就声称通知消费者验收。离页仍保留 VM 时与销毁分开。 |
| R1b | `MobileReferenceLighting.swift`:314–346：每个实际材质至多一个 associated submission，weak owner，无全局强字典；随材质 K 为 O(K)，而非按写入次数累计。copy 首次使用须建立自己的 owner。 | 复用 16 个 explicit materials 的 before/held/release；同构原 writer/control 也检查 weak material/node/geometry 释放，保留候选确实首写和 uniform 相等。trace 记录同色 120 次后 metadata/临时 NSValue 的实际存活；copy/reinstall 后回到稳定同色再查增长。不能靠默认 sphere 材质寿命、skip 或任意延时解释存活。真实 renderer 资源另由 daily native 进程峰值覆盖。 |
| D1 | 本次内容求值局部聚合，无跨 body 的新增缓存；集合大小受输入 records/日期/模板 IDs 限定，owner Query 的存活另论。 | 同一 300 records 下 1/10 次计算的 transient/retained；等价比较后释放结果再观察。保持 dirty draft/context 不变。原生计划、目标、心得实际消费者收尾读数；不能因 SwiftData/allocator 保留容量使 RSS 未回基线就判业务泄漏，也不能因此免除可疑线性增长。 |
| D4 | `DrillContentService.swift`:532–587：每次同步 arrangement 一个 context，只缓存成功 decode 的 drills，最多 U 个实际不同完整资源身份（U≤R），按内容大小增长，无固定字节 cap；错误不缓存。`TrainingSourceExistenceResolver` 仅一个 identity/resource/bool fact，不持有整个 decoded plan。 | R60/U12 记录 context 存活、缓存实际 U、payload/trace live bytes；operation 返回后通过现有 factory 注入 task-only weak observer 证明 context 释放，下一 operation 重新创建，不把前次缓存当热全局。历史 source 同身份重复/换身份/模板实时查询，验证旧 fact 不累计；保留访问权限和内容身份。fixture 的两个 ModelContainer 本来同时保留，另列其内存。 |
| D5 | `CustomFormationStore.swift`:182–213：validate 建立 transient Set 和局部校验数据，无新增跨 transaction cache；当前 T100/M150 的上限是夹具规模，生产随实际 archive 增长。 | 复用纯校验与实际 new/existing IO；valid/invalid 早退释放局部数据，原 JSON 和错误语义不变。完成 transaction、释放 archive/编码结果后看存活；区分业务对象、文件/JSON buffer、OS file cache。无用户数据或正式数据库操作。 |

缓存必须同时给出 **容量机制（entry/point/material 数）、实际持有内存、释放/重建后结果和 repeated-cycle 增长趋势**。A1a、D4 只能给参数化容量，不将其包装为固定 MB 上限。路径数组的 `(Ns+Nd)×(SCNVector3.stride+CGPoint.stride)`（Ns/Nd 分别为 solid/dashed 实际点数）仅是元素 payload 估计，另有 capacity、对象/字典头、allocator 和共享存储；最终堆代价以真实 trace 为准。弱对象已释放也不等于 resident 必须立即下降。

## 5. 最小的峰值/常驻内存路径：复用原生三轮

已只读核 `g4-native-before-r1-source/source/CuePhys/App/G4NativeMeasurement.swift`:61–110、209–234 与 `CuePhysUITests/G4NativeContinuousUITests.swift`:11–30、95–110、148–末尾：当前只读 resident/footprint **采样点**，没有峰值；`launch` 会 terminate 前一 App 后新启动。同一四流程已有 daily、template、journal、arrangement 两种、source、formation 共 **7 次 App 启动/轮**。因此六个原/候选交错完整轮已有 42 次 App 启动，不必为了最低峰值证据再安排 120 次。

实施只在新的对称 task helper 中，为 `memory()` 添加 `TASK_VM_INFO.resident_size_peak` 及返回 count 足够时的 `ledger_phys_footprint_peak`，校验 kern_return/count/字段单位；旧 API 返回不足不读取未返回字段。先在 bootstrap 验证。值标为 **该 PID 从启动至当前采样点的绝对高水位**，不是当前 action 峰值，不能相减构造区间峰值。未知支持或无效读数显式失败/待证，不能把 0 当无分配。若仅一个高水位字段可用，只报告对应 resident 或 footprint 定义，不互相代替。

在现有 start、actionEnd、settledEnd、finish/退出前记录绝对峰值与当前 resident/footprint；保持 reading 在 JSON、snapshot、AX 回读前的当前顺序。`stopPreview` 的 action 与等待真实最新预测完成分别保留，不能改成同一截止点。过去阶段 JSON/SwiftData/启动分配会影响后续累计峰值，报告时写明，不伪装为 pure cache peak。退页/owner 销毁后增加有限 memory-only 读数，先读再编码；不要用为了查对象而构造的全量状态快照作为“无开销基线”。

原生四个真实 selectors：

- `testDailyInputAndClothReleaseRound`：A1a 当前 freeAim 真实预测/特写消费者 + R1b 真实材质/渲染；trace 不是 solver 或 GPU 准确用量的替身。
- `testTrainingAggregatesReleaseRound`：D1 计划列表、训练目标、心得；native fixture 是 1 个模板/4 动作/3 sessions 等，不是微基准的 8 卡/300 条。
- `testArrangementAndHistorySourceReleaseRound`：D4 实际安排、模板/历史来源链；保留现有 fixture、结果顺序和可达入口断言。
- `testFormationSaveReopenReleaseRound`：D5 实际保存/重开；保留 JSON/待同步身份与可观察结果检查。

正式原/候选顺序可沿主控三对交错 A/B、B/A、A/B，四流程每侧各 3 次；bootstrap 和 pilot 不混入正式样本。只有 bootstrap/四流程 pilot 真正通过后才沿此方案排正式三轮，本报告不声明已经通过。

若需要 native allocation 归因，在上述相同动作另启独立仪器轮。沿现有 start/stop/stopPreview hook 增加静态 phase ID；UI driver 在动作后关联 label/ordinal，动作中不抓 AX/截图、不写 JSON。start→actionEnd 与 start→settledEnd 区间分别导出，settling polling 的任务开销注明；started 握手放在计量前。只对仍待证的流程复跑 3 轮，不无理由复制所有 42 次启动。

这个最小组合可证明：热点分配差异、候选缓存实际持有/释放/参数上限，以及同配置真实页面进程的绝对峰值/常驻水平。它**不能**证明每个热点独立的进程峰值，也不保证 resident 包含全部 GPU 资源。若启动峰值掩盖新增缓存，仍以 cohort live heap、持有/清除/重建验证新增代价；若这些也无法分辨，那个内存结论继续待证，才考虑定点独立进程扩展。

## 6. 精确区间不可得时的诚实退路

1. **只有 aggregate 表、无完整事件/free。** 原样报告实际表的名称、定义、单位、统计范围；不能从 row 数生成 alloc count，从 unique pointers 生成对象数，或从 sampled bytes 重建全量 peak。保留 trace，检查是否存在实际可导出的原始事件表；若只能 Instruments 原生 UI 查看选择区间，另核其真实能力后人工导出，保留操作区间与证据，不能预先承诺。
2. **有分配事件而没有可关联的 phase 时间轴。** 先做一个 profile/variant 一个短 trace，fixture/prewarm 在 started 前、work 后释放仍在录制中，交错 30 对。报告“整个受管 capture transaction”的实际分配，包含 start/stop 协调与等待开销；floor 同采，不能称精确 work-only count。优先用一项证明路径，不立即铺开 15×60 trace。
3. **只有采样 resident max。** 标为 sampled lower bound，不能替代高水位。优先核自进程 kernel 绝对高水位；`XCTMemoryMetric` 只按 xcresult 实际 identifier/单位报告，没有实证的 peak 语义不能自行命名。仍无法取得时该峰值项保持缺口并交主控，不豁免 G4。

不使用 malloc interpose、全局 hooks 或新“测量框架”扩大风险；不通过修改物理精度、fixture 规模、样本数或已有语义断言让结果好看。无法精确归因可以得出“进程事务级分配已测，热点级尚不确定”，不能写整体 G4 完成。

## 7. 最小交付与复核

每组保留 source snapshot、12 production 身份、harness/engine SHA、实际 build products/toolchain/SDK/runtime、仪器配置、PID+启动时间、trace/TOC/export SHA、实际 schema/XPath/clock、完整 phase 映射、cleanup/xcresult 与失效样本原因。每条样本保留 pair/order/variant/iterations/cold 定义及原始指标；汇总按 profile 分别给 raw p50/p95、paired delta 与 AB/BA 分层，30 对离散/3 轮原生不能用模板列表或 selector 数替代。

导出前必须 recorder 正常结束、trace 无写入者且稳定；导出后再 hash/seal。队列 lease 覆盖 App、XCTest、host notification helper、xctrace 和导出；只清理本任务 PID/process groups/bundle。超时、权限拒绝、部分 trace、未知写入者要保留证据，cleanup 不成功阻塞队列，禁止自动开 DevToolsSecurity 或削弱空间守卫。

主控可据 smoke 结果批准的下一小批是：**真实 TOC schema 核定 → 一个 R1b phase pilot → 五域 30 对 allocation 模式 + 缓存生命周期 → 现有 native helper 高水位补项**。前两步任一失败先定位，不提交后面的整套任务。本轮仅完成本设计文件。

### 本次核读身份

以下均是本地源码身份，非执行证据。相对路径前缀 `output/performance-wave1-20261209/`。

| 文件/快照 | SHA-256 / snapshot ID |
|---|---|
| `g4-release-r3-source` snapshot | `b18dac32c0f542e500085e3f7cf8f5844c8377f02919dd093860bea87cf940ad` |
| 其 `manifest.json` | `fd6f0d356479850261f9c78e91913d4f8bf4eadc36ee43e9e26163060412d587` |
| 其 `source/CuePhysTests/G4ReleaseBenchmarks.swift` | `854a6a03f584a7384e6d6c702faff3a76a4ab1ca930585b11f864d37fe89c030` |
| `g4-allocations-smoke/MANIFEST.json`（工具目录准备清单，非队列 snapshot manifest） | `0dfee6f630c7c003473521e690f8a6a88542e1188c58420f0713645f0563b7f5` |
| `g4-allocations-smoke/payload/scripts/alloc_smoke.py` | `2b9a8348dd59206df7cc9825abde77c03a88df8f65e828a6750c9f782a6067d9` |
| `g4-native-before-r1-source` snapshot（仅核结构，不代替之后修订的身份） | `c837afa2d8edf9ef350b2ba43876c40f2ac61b71b07c771544e08971937e017e` |
| 其 `source/CuePhys/App/G4NativeMeasurement.swift` | `88caa2c8e67a80c70f17fd1701455b20b1b3f36fd939a580f890ffbbb46ad0e2` |
| 其 `source/CuePhysUITests/G4NativeContinuousUITests.swift` | `3021205e090174dce32ba85b222c3a51cf1b9483a528084cf89109dba9dcce03` |

正式实施必须从主控届时选定的新冻结原/候选对生成对称工具层，不直接改上述旧 snapshot；逐文件证明正式生产仍保持授权的五批实现身份。


## 附录 A · R1b 单 profile pilot 的同 trace phase 保留（2026-12-09）

本附录仅使用已归档主机 CLI 原文和冻结源码作只读预飞；未远程查询、录制或编写 pilot。状态更新来自主控：r1 为容器 ready 屏障失败，旧失败证据保留；r2 当前容器重查补丁已独立审阅、22 项本地测试通过，冻结 snapshot `d8633b0b84d50433507eaf29b0e4f6d61d5e8fdc030caf65dbb5329eaba26668`、队列 seq887。**本附录未取得 r2 TOC/trace，不声明 signpost、分配导出或 cleanup 已通过。**正文的 r3/seq879 是历史预飞口径；后续 pilot 以主控选定最新冻结源另立任务，不沿用旧 profile 身份或改写旧结果。

### A1. 已支持与仍未证明

| 已读材料 | 可以确认 | 不能推出 |
|---|---|---|
| 主机 `xctrace-version.log` | 实际版本 `26.0 (17C52)`。 | 本机 27.1 的模板成员/选项适用于该主机。 |
| `xctrace-record-help.log`:7–23、28–36，实际命令 exit 0 | `--template <path\|name>`、`--instrument <name>`（向录制添加 instrument）、`--run-name`、精确 `--device`/`--attach`、started 通知可用。 | `Points of Interest` 是该主机已验证的 instrument 名，或 Allocations 默认必含可导出的 signpost 表。 |
| `xctrace-templates.log`，实际命令 exit 0 | 列有 Allocations、Logging 等 **template**。 | template 名等于 instrument 名；Logging 能直接作为 `--instrument` 参数；同时给两个 template 会合并。 |
| `xctrace-export-help.log`:1–23 | 可先 `--toc` 再按实际 `--xpath` 导出 XML；两者是独立模式。 | 具体 signpost schema、begin/end/ID 字段、时间单位/基准、是否全量与丢失状态。帮助中的 `my-table-schema` 只是示例。 |
| 本机 `g4-allocations-smoke/CAPABILITIES-READONLY.json` | 27.1 本机 Allocations 曾读到 Object Alloc、VM Tracker、Points of Interest。 | 26.0 主机默认组合及实际同 trace 导出能力；该 JSON 不能替代 r2 TOC。 |

不要用 `--append-run` 为已录 trace 补采另一种仪器：主机帮助明确 append 时忽略新的 template 并复用旧 template，而且后续 run 不是同一批 work。也不加 `--window`（会只保留末尾窗口）、`--all-processes`、`--no-prompt` 或新权限操作；本轮无需 package/custom template 或全新测量框架。

### A2. 现有 r2 smoke 能先回答什么

已亲读冻结 `G4AllocationsSmokeTests.swift`:44–68：收到 go 且断言 started=true 后，用 subsystem `com.youbilliards.g4.allocations-smoke`、category `.pointsOfInterest`、同一个 `OSSignpostID` 和静态 name `G4AllocationsSmoke` 发 begin/end。该区间含 513 次合成请求、`work-began` JSON 和四次 150ms 等待；不是纯 malloc/work-only 区间。末尾保留块在 recorder 退出后才由 defer 释放，trace 不证明那次 free。

冻结协调器 `alloc_smoke.py`:188–245 仍只用 `--template Allocations`、精确 PID、5s、真实 started；TOC 原文和全部 table 属性会保留，但自动 export 筛选条件仅为 `alloc|malloc|heap`。因此 **export 文件没有 signpost 不能直接判定 trace 没有 signpost**，而非空 allocation export 也不能证明 signpost 已存在。

r2 归档并校验后，最小下一步是在任务派生副本上审完整 TOC，不限上述正则；若其中有可能承载 signpost 的表，按其真实属性构造 XPath 并导出原始字段。不得预写表名，不能凭名称相似认定语义。需要在同一个实际 run 中找到：目标 PID/进程身份、上述 subsystem/name（或导出格式中可证明的等价标识）、同 ID 的成对 begin/end/完整 interval、有限有序时间及单位，并核 allocation 时间轴的共同基准/包含关系。ready JSON 的 uptime 只作辅助归属，不直接减成 xctrace timestamp。还须查实际丢失/截断提示；若 schema 未暴露这些能力，应明确 unknown。

r2 是可证起点，不预先保证这些字段都会出现。存在表而零行、只有聚合数据、缺少 ID/时间语义、或默认组合未记录 signpost，都保持阶段关联未证；不得猜时间最近的 allocation 行属于该阶段。

### A3. 下一次最小录制配置建议（条件选择，不立即执行）

1. **r2 默认 Allocations 已导出匹配标记：** 单 profile pilot 沿用相同组合，不重复添加 instrument。保留新 trace、明确 run-name、精准 leased UDID/PID、5s 能力窗口、started/go 和原 work-done≤4s、正常退出/封存/cleanup 门槛。5s 仅是这一短 pilot 的有界候选；若装不下完整 work/标记就失败留证，不能截断或删 phase，也不能据此确定正式五域时长。
2. **r2 没有可关联标记：** 现有真实帮助支持的最小配置变化是 `--template Allocations --instrument <该主机已核 instrument 名>`，在同一次 `record` 中附加标记仪器。`Points of Interest` 只是优先待核候选名（有本机 27.1 来源），先由主控授权的只读主机 instrument inventory/help/模板配置确认实际名称，再在新的短 capability/pilot 中证明；本附录没有作该查询。若主机不支持独立 inventory/help，保留“名称未证”，由新任务的实际配置加载结果判断，失败不得静默退回默认或冒称 phase 成功。不要为了少一次失败修改已排 r2。
3. 无论哪种组合，分配和标记必须来自**同一 recorder、同一 run、同一目标进程**；不以独立 Logging/Time Profiler trace 的时间相近作精确拼接。配置增加的仪器开销两侧对称，但该轮仍是分配观察，不回填无仪器 CPU/墙钟收益。

### A4. R1b 最小 pilot 的执行范围与准入

建议首个 profile 为 `same-color-120-writes`，**仅一对 A/B，单独 pilot selector/输出**，不计入正式 30 对，不替换或缩弱既有 R1b 三 profile/180 business rows/生命周期断言。已读 r5 `G4ReleaseBenchmarks.swift`:265–306（SHA 见下）：每侧独立 16 个显式材质，先各执行一次原/候选同色 write 作对称预热；profile 内每侧 120 次实际原 writer/候选 writer。保留 282–291 的每次输出消费及全 16 材质 uniform 位值等价；120×16 不是仪器分配计数。无 renderer/GPU/画面结论。

最小 task-only 接线设计：在 started 前建立两侧对象、执行对称预热、准备固定 phase 映射与 distinct signpost ID；收到 started/go 后，分别以 begin/end 只包围原 `write(...iterations:120, changing:false)` 闭包。同一静态 log/name，映射明确 nonce/PID/profile/pair/order/variant/iterations/coldDefinition/实际 signpost ID；映射、相等检查、CPU/memory 读取、JSON 与 XCTAttachment 均在 work 区间外。映射输出保留在任务证据，不靠动态格式化消息来猜 variant。phase 外仍有协议/校验分配，原样保留在 trace，不把全 trace 总量当 work-only。

该 pilot 的通过条件是配置成功、真实 XCTest/输出等价成功、两侧阶段全部可辨且闭合、分配表与它们的时间轴/PID能关联、原始证据和 cleanup 完整；若某侧合法没有事件，也须先证明覆盖完整，不能把缺表/缺标记填 0。失败阶段保留 invalid 状态，不能仅用 `defer` 假定附件已落盘。短 pilot 不承诺完整释放：r5 另有 natural-owner-scope、SCNTransaction/flush、最多 3 秒 drain 和 98 个 weak 状态，正式 allocation 生命周期必须另行确保这些阶段在停录前被完整保留；不能把现有停录后释放或微基准已测 weak 作为本 pilot 的 free 证据。

### A5. 本附录本轮实读身份

均相对于 `output/performance-wave1-20261209/`；以下 CLI 是 r1 留存的真实主机只读命令输出，不能因 r1 没启动 recorder 而当作录制成功证据。

| 文件 | SHA-256 |
|---|---|
| `alloc-smoke-r1-evidence/evidence/xctrace-version.log` | `7b2929baeb25d173c8e687de8107ff17e445dd457648f84c9cf26277c71fc125` |
| `alloc-smoke-r1-evidence/evidence/xctrace-record-help.log` | `bf49e4335bbf747b830f7a37d16e848385d3c865591833e0e77123dd29bf4525` |
| `alloc-smoke-r1-evidence/evidence/xctrace-export-help.log` | `953fc6079baaffd9d66b7d0f02aa3cfeed12c728425a9c1584120657cf4d8e9d` |
| `alloc-smoke-r1-evidence/evidence/xctrace-templates.log` | `93eeae90861c44f3682a086d06ef9644a669bc71dd6350a8aff052f907bebe0a` |
| `g4-alloc-smoke-r2-source/source/CuePhysTests/G4AllocationsSmokeTests.swift` | `6638efbf35db5059b2316d72e9922a87a37724c9c627c56f2066b771c805fe70` |
| `g4-alloc-smoke-r2-source/source/scripts/alloc_smoke.py` | `2de066951b92efba0cb242baff1be7761f10ee3d7270cc73029032abe9e8f57c` |
| `g4-release-r5-source/source/CuePhysTests/G4ReleaseBenchmarks.swift` | `1116bf68009fa26b6d4da2b31570f14225945edca2b2aba83f879fa43ac56441` |
