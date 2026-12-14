# G4 剩余指标预飞：主线程、分配/峰值、原生连续操作

2026-12-09；Test Engineer，同会话模型。**只读能力评估；未构建、启动 App、录制或提交队列。** 只新增本报告。主控最新回报 Release r2 构建失败、0 执行，正在修任务宿主保留尾段；本报告没有把排队、编译或既有功能通过算为性能数据。失败详情由主控原始证据归档，本次未重查整个 build log。

结论：r3 可低成本一次补入主线程累计 CPU；分配总量与区间存活堆峰值应独立跑 Allocations；真实页面连续三轮需要另一个保留正式页面/导航的 Release 测试宿主。三个缺口都不能由现有 600 对微基准、P36 截图/AX 诊断或 XCTest 流程总时长代替。模拟器可补 G4 的同机相对结果；真实 iPad/iPhone 的呈现、GPU、热与手感仍属 G5。

## 1. 合同与当前证据边界

- [验证合同](../planning/INVARIANTS-AND-VALIDATION.md):33–36 要求同配置 Release 原/候选交错采样，CPU、主线程时间、分配/峰值/常驻内存，离散至少 30 对、冷热分开，原生固定连续动作至少 3 轮，保留原始值和 p50/p95。没有降低门槛。
- [现有 G4 预飞](G4-PREFLIGHT.md):27–31 已正确把 process CPU、采样点内存和真实消费者分开。其“Time Profiler”可补调用栈归属，不能单凭采样权重补出精确线程累计 CPU。
- 任务 `g4-release/source/CuePhysTests/G4ReleaseBenchmarks.swift`:11–68：`@MainActor` 同步 work；现有 `measured` 仅 wall、`getrusage(RUSAGE_SELF)`、前后 resident/footprint。15 个业务 profile × 30 对=450 对，5 个 floor profile × 30 对=150 对，共 600 对，**还没有运行结果**。
- 该任务 `CuePhys/App/CuePhysApp.swift`:3 的 `Color.clear` 最小根只适合热点微基准，不是正式页面。r3 应保留原 App 文件中被依赖的支持类型，具体修复归 d04c/主控；不得改冻结 r2。
- `CuePhysUITests/V52DailyClearanceUITests.swift`:3195 起的 `testCloseupPlacementFixture0RepeatedPhoneDiagnostics` 的确循环 3 次，但 3245 起在手势内抓图、读取多个 AX 节点，且使用 DEBUG 诊断/夹具。可用于状态、布局与触摸窗口证据，不能直接声明“Release 三轮性能已测”。

## 2. 已核工具与权限；没有做能力烟测

| 只读核查 | 本机 | Mac mini |
|---|---|---|
| `xcrun xctrace version` | 27.1 (27A9275) | 26.0 (17C52) |
| SDK | iPhoneSimulator27.1.sdk | iPhoneSimulator26.2.sdk；Xcode 26.2 (17C52) |
| `xctrace list templates` | Allocations、Time Profiler、Activity Monitor、System Trace、Animation Hitches 等存在 | 同样存在上述模板 |
| `xctrace help record` | 支持 attach/device/time-limit/started notification；另有 `--show-recording-options`，帮助明确该模式不录制 | 支持 attach/device/time-limit/started notification；**不支持**前述新版 options 查询 |
| `xctrace help export` | 本方案不依赖本机导出 | 支持 `--toc` 与 `--xpath`，二者分开调用 |
| `/usr/sbin/DevToolsSecurity -status` | disabled | disabled |

远端通过主控现有 SSH socket `/tmp/cuephys-perf-wave1.sock` 查询；未取得新设备租约、没有修改权限。远端非交互 PATH 无 `rg`，SDK 核查改用系统 grep/sed，查询成功。模板存在和 DevToolsSecurity 状态都不能证明特定 CoreSimulator PID 可附加：实际 TCC、目标可调试属性、attach、数据表导出仍须受管烟测；disabled 也不能直接断言必定失败。不得自行 sudo 开权限或用 `--no-prompt` 逃过权限问题。

未来首次烟测只在主控串行分配的任务租约内，用该任务合成 App；先 3–5 秒 Allocations，再核 recorder exit、trace 稳定、TOC 的进程/时间/事件表。需要真实权限操作则保留原始拒绝并交主控处理。不能附加当前 G1/G3/G4 正在运行的 App，也不能把尚未测试的 XPath/schema 写成已支持。

## 3. r3 最小补充：主线程累计 CPU

**推荐直接补现有 task-only `G4ReleaseBenchmarks.swift`，不动生产和队列引擎。** 位置是 `Sample`:15–20、`MeasurementError`:24、`measured`:53–63，以及 JSON 汇总/边界字段；保留所有原样本字段与 30 对/AB-BA/逐对等价检查。

1. 在同步 `@MainActor` 测量入口检查 `Thread.isMainThread`，每个测试方法取得一次 `mach_thread_self()` 所有权端口，结束用 `mach_port_deallocate(mach_task_self_, port)` 释放。保存 main thread identity；不逐段枚举全部线程，不在 work 内增加 actor hop/await。
2. 用 `thread_info(port, THREAD_BASIC_INFO, …)` 读取 `user_time` 与 `system_time`。`time_value_t` 的 seconds/microseconds 换算为整数微秒，再取前后差，导出 `mainThreadCPUMS`。核返回码和返回结构长度；失败/负增量为无效轮，不能填 0。很短工作得到 0 是计量分辨率问题，保留，不算“零成本”。
3. 与 wall、process CPU 各自成列。线程值是**该同步区间主线程已执行的 CPU 时间**，不含等待/被抢占；wall 是该同步主线程调用段经过时间，不能反称纯 CPU。页面异步求解仍需 process CPU，不能因 main CPU 小就说工作消失。
4. 原有空 work floor 同样采 thread CPU；双方相同读数顺序，额外探针成本保留且不自动相减。30 对分别输出 ALL/AB/BA 的 p50/p95 与逐对差值，保持热状态/数据规模/重复次数不变。
5. r3 新 schema 必须同步任务分析器的完整性检查。旧 r2 冻结源/合同和失败证据不覆盖；未来如已有旧附件，也不能补算不存在的 thread 字段。

已亲读两端 SDK `usr/include/mach/thread_info.h`:89–105，声明 `THREAD_BASIC_INFO`、user/system time；本机 `task_info.h`:333–365 也核 resident/footprint 字段。无需特殊跨进程权限即可采用“自进程读取”的设计，但**本次未编译或运行此 helper**，实际返回仍需测试验证。

替代 API 已核两端 `XCTest.framework/Headers/XCTMetric.h`:314–337：`XCTCPUMetric(limitingToCurrentThread: true)` 可量执行 measure block 的线程。若改用 XCTest measure，须确认实际执行在 App 主线程；不能在 XCUITest runner 中这样量 App 主线程。现有自定义 AB/BA 保持更小改动，故 Mach helper 优先。`XCTCPUMetric(application: app)` 只绑定 App **进程**，没有已核的同时限定 App 主线程构造器。

## 4. 分配与峰值：两层最小补法

### 4.1 可以随 r3 低成本加，但只能作为补充

- 在现有 before/held/released 点附 `TASK_VM_INFO.resident_size_peak` 和在返回 count 足够时的 `ledger_phys_footprint_peak`。字段是累计高水位；此前更高峰不会因新段开始而重置。**两个高水位之差不等于该段峰值，0 增量不等于无临时分配。** 不明支持范围不能读未返回字段。
- `malloc_zone_statistics(nil, …)`（本机 malloc.h:534–539,614–615）可汇总 all zones 的 blocks/size in use、max touched、reserved。它不是累计 allocation/free 事件数量；各 zone 的高水位和也未必是同一时刻的全进程峰值；未覆盖全部 VM/GPU。只可标为 malloc 快照，不能闭合分配总量门槛。为保持 r3 最小，**不建议为这些非完整指标增加当前编译风险**。
- 原 weak 生命周期断言继续保留；RSS/footprint 不立即下降不能单独判泄漏，也不能由 weak=nil 推断全部内存已归还。

### 4.2 能补足真实分配工作的候选：独立 Allocations 轮

使用新任务副本、同一 Release 优化配置，保持既有原算法适配器来源/完整校验/输出消费不变。新增任务专用 phase signpost：`group/profile/pair/order/variant/iterations`；在 work 前后包围区间，计量外构造/输出 JSON 不算热点分配。signpost 与内存仪器自身开销在两支相同，且另保留 floor。**时间验收仍用无 Allocations 的轮；不能混合两轮数值。**

按 group 分短 trace，仍每 profile 30 对 AB/BA；不要合成一个长时间全系统 Metal trace。从实际 trace TOC 决定可导出表，再按目标 PID、phase 区间核 malloc/Swift/ObjC allocation events、分配字节、释放事件、区间最大 live heap bytes 和结束 retained bytes。地址必须按分配生命周期识别重用，不能只按地址去重。分配次数是“仪器记录的分配事件”，不是生产逻辑对象数。

若只有抽样统计、事件丢失、attach 前对象存活起点未知，或 TOC 没有所需事件/大小/释放表，则只能报告已提供字段；**不能自行重建完整 allocation count/peak**。从 attach 后创建的已知临时对象只能证明“该阶段新分配对象”的峰值；App 全 live heap 峰值必须有启动以来的初始集合或仪器可信的区间统计。

建议未来命令形态（本次未执行）：

```sh
xcrun xctrace record --template 'Allocations' --device "$TASK_SIM_UDID" \
  --attach "$TASK_APP_PID" --time-limit 20s \
  --notify-tracing-started "$TASK_STARTED_NOTIFICATION" --output "$TASK_TRACE"
xcrun xctrace export --input "$TASK_TRACE" --toc --output "$TASK_TOC"
# 只在实际 TOC 核对后追加精确 --xpath；不硬编码另一 Xcode 的 schema。
```

时间 20s 是首段上界示意，正式时长由烟测中实际 workload 决定；丢掉前/后 phase 使样本不足时该轮不通过。App 等待 started 屏障后再做 work。数据采完、recorder 正常退出、trace 封存、导出/SHA 验证、受管任务 complete 是不同状态；仍有写入者不能冻结。

### 4.3 常驻/物理峰值仍要明确口径

Allocations 的 live heap 峰值不能替代全进程 resident/physical footprint 峰值，也不能覆盖 SceneKit 的 GPU 资源。若峰值合同要求全进程峰值，最低成本可信方案是**每个变体单独新进程**，相同初始化、相同 workload，读进程生命周期高水位，报告“启动至本套动作结束的绝对峰值”。不得把启动前峰值减去后值伪造热点峰值。

为避免 15 profiles × 60 次启动=900 次，可按事先冻结的“冷对象套件”和“重复消费套件”各做 30 对新进程 A/B（共 120 次启动），同一 suite 内固定五域数据规模/动作顺序，报告 suite 级峰值；各 profile 分配仍由上一节独立 30 对提供。这样覆盖的是套件峰值，**不能声称每个热点单独的 resident peak**。若需要逐热点峰值，则保留对应额外 900 次启动成本，不靠改名降低需求。重启也不等于 OS 文件缓存冷。

若本 Runtime 高水位无效或只提供轮询 memory 曲线，必须保留“区间精确峰值未证实”；轮询最大值仅是观测下界。当前能力查询不能预先保证这一层通过。

## 5. 原生固定连续操作：独立 Release 页面任务

现有 App 测试部分依赖 DEBUG：正式 `CuePhysApp.swift`:31–44 的替代身份 backend、79 的诊断及123–153的部分身份/数据 fixture 有条件编译；**23–25 的 `-v50.inMemoryStore` 本身未受 DEBUG 限制，`TrainingHomeView.swift`:384 的排课 fixture 函数也未受 DEBUG 限制，必须优先复用这些真实 Release 可用入口**。`CustomFormationUITests.swift`:10–18 用 forcePremium/ephemeral/owner 参数，其中各参数的消费端需分别核，不能按测试文件整体判断；P36 还依赖诊断 JSON。因此不能只把 TEST_CONFIGURATION 改成 Release，便宣称全部 UI selector 已同义运行。

修订说明（r3 冻结后精读）：原报告把内存库与排课 seed 归入 DEBUG 范围不准确，已按实际条件编译位置纠正；这不改变原/候选同配置、隔离身份或禁止全局 DEBUG 的合同。后续逐文件 bootstrap 预飞继续收窄改动范围。

最小可行准备是两个任务隔离副本：冻结原 12 个生产文件与当前候选，其余代码/资源/任务夹具/工具配置一致。恢复正式 MainTab/真实导航与实际页面；仅以**任务专用编译条件**接入原合成 owner/内存库/测试输入的最小 bootstrap，不启用全局 DEBUG，不扩大真实权限，不启动网络或使用真实账号。seed 按源字段核验后保存 SHA；原/候选两边完全相同。若正式生产入口无法被此最小夹具可达，就先补夹具预飞，不能改产品分支求绿。宿主隔离掉的登录/同步启动不属于本轮整 App 启动性能结论。

拟新增 `G4NativeContinuousUITests`（目前不存在，以下是建议方法，不是已执行选择器）：

| 拟新增方法 | 真消费者与固定动作；每支至少 3 个独立 round |
|---|---|
| `testDailyAimAndMaterialContinuousRounds` | 从训练首页进入每日固定合法盘，正式 3D 输入方向、力度、打点；第一/第三人称、临时俯视与返回；按现有换肤/桌面外观入口覆盖 R1b 新材质首次与同色持续提交。每轮末核当前输入、正式物理解、特写与实际可见场景，最后显式击球/回放。A1a 与 R1b 的 phase 分开；材质 helper 循环不能替代真实场景更新。 |
| `testTrainingContentContinuousRounds` | 正式更多→使用帮助→训练计划；实际卡片/计数与滚动。训练心得搜索→日详情→编辑→取消/保存→返回；个人页训练目标重入，核同 owner 的天数/目标值。沿用 `V54ScheduleUITests/testD1PlanListAndTrainingGoalThroughCurrentNavigation` 和 `TrainingUtilitiesUITests/testJournalPagesLight` 的已核导航，不直接把 DEBUG 方法移成 Release。 |
| `testArrangementSourceAndFormationContinuousRounds` | 实际官方/模板/动作排课和历史来源跳转覆盖 D4；自定义球形正式入口创建/编辑/保存→回列表→重开覆盖 D5。每轮新合成操作身份，既有/新增存储路径分 phase，核保存字段、顺序、通知后页面和重读；不得用连续 no-op 事务代替用户保存。 |

既有 UI 锚点：`V52DailyClearanceUITests`:3016,3061,3152 的持续方向/力度/打点方法；`V54ScheduleUITests`:796 来源跳转；`CustomFormationUITests`:169 恢复、602–603 复制/正式编辑；`TrainingUtilitiesUITests`:80–81 心得。它们是动作合同/可达入口参考，不是新 G4 的 Release 通过证据。D1 原始 1 模板 fixture 不能谎称 8 卡负载；Release seed 规模需明确冻结。

采集组织：

1. 在每个 phase 之前解析 AX、确认 hittable、取控件动态坐标、核业务就绪；计量区内执行冻结手势轨迹与次数，不轮询 AX/抓截图，不关闭生产求解/渲染/声音来消除噪声。计量后再读回状态及原图。
2. 页面原本就有的异步工作要保留；正确结果就绪以真实 receipt/完成状态结束 phase，不用延长固定 sleep 掩盖未消费。任务只读 bridge 记录 input events、主线程 CPU/进程 CPU、开始/结束单调时钟和少量状态摘要；相同插桩放原/候选，JSON落盘在计量外。UI runner 单独记录动作请求/返回，不能称硬件触摸时间。
3. 最低 3 对 round 可按 AB/BA/AB，报告顺序不均；建议 **4 对** AB/BA/AB/BA，仍保留全部原始轮次，不因噪声择优三轮。每 round 上述固定动作完整走一遍。冷首入单独 phase，热连续操作单独 phase；不能把进程重启与稳态混成同一分位数。三/四轮的 p95 接近最大值、统计能力很低，如实标趋势/不确定，不保证必然通过。
4. 默认 timing 轮只有任务自进程计量；另一个相同脚本的 Allocations 轮观测分配与释放。Time Profiler 仅在需要 CPU 归属时加独立轮，采主线程栈与区间样本，保留采样周期/缺口，不取样本权重冒充精确 CPU 或输入延迟。
5. 可复用 `XCTCPUMetric(application: app)`、`XCTMemoryMetric(application: app)`，已核两端 XCTest UIAutomation header:14–40；它们绑定 App，而非 runner。现有 `ScreenshotTourUITests`:1554–1584 用过这些 API，但那是一次迭代的旧页面流程，不是当前原/候选验收。header 只保证 physical-memory utilization，**没有在本次读到区间精确 peak 的保证**；按 xcresult 实际 metric identifier/单位报告，不能预命名为 exact peak。
6. XCTest `XCTMeasureOptions.h`:42–49 说明 `iterationCount + 1` 次执行、首轮丢弃。若使用 measure，额外首轮须单列预热且数据复位，不能把首轮当冷样本；带保存副作用的块不能任由这次隐式执行改变正式样本输入。当前自定义显式 round 更便于固定 AB/BA。

## 6. 执行成本与受管路径

| 步骤 | 最小新增工作 | 调度与拒绝条件 |
|---|---|---|
| r3 thread CPU | 同一任务 harness 补字段/读取及分析器；沿原 5 selector/600 对 | 可并入主控正在修的下一次冻结，避免为线程字段再建一次。当前只评估、未改源。 |
| Allocations 预飞 | 1 个 3–5s smoke、TOC/进程/事件归属与存储增速核查 | 必须先通过实际 attach/export；模板列表不能替代。 |
| 热点分配 | 5 个 group 的有界 trace，包含现有全部 30 对/冷暖子组 | 实际 capture/window 时间由 smoke 定，录制/封存/导出分开计；不能无预算同时采 Metal。 |
| 原生 Release | 2 个可审查任务源码包/两次串行构建，3 个拟新增 flow，各支至少 3 轮（建议4） | 复用已核资源/真实导航；不复用最小 Color.clear 宿主或 Debug binary。优先同一已验证模拟器/runtime，同机配对。 |
| 全进程绝对峰值 | 若选两套件方案：2 × 30 对 × 2 进程=120 次启动；复用同一已构建任务产物 | 启动成本真实存在；只能报套件级峰值，不能变成逐热点结果。 |

不能把当前 WMO 编译速度当成未来完成时间。本次只给工作数量，不虚构分钟；主控以当前构建实耗、烟测 trace 缓存写入速率决定窗口。正式运行前核输出卷/实际 TMPDIR/封存双份峰值及可用空间。使用现有任务版 Release engine 的标准队列/租约；需要采样协调器时只在任务隔离工作目录追加，在同一租约内部启动/停止，且先向主控审阅。不能改正式 engine、开第二个同时运行的构建或绕过租约。所有采集进程退出后再 fetch 验 SHA、complete。

## 7. 哪些必须留到 G5

| G4 模拟器可做，但范围仅同机 | 需要目标真机才能完成 |
|---|---|
| CPU/main thread 累计时间、原算法/候选分配事件与所声明峰值/采样点内存；真实页面连续动作是否真正消费 | 用户 iPad 与 iPhone 16 Pro 各自 A/B，再同包跨机；不能由桌面 Apple Silicon 外推倍数 |
| Native UI 流程/正确结果/交互顺序与同窗口状态 | 实际显示呈现间隔 p50/p95/p99、所选帧预算 miss、输入到正确画面、击球启动延迟 |
| SceneKit 真实消费者运行与 CPU/内存变化 | 设备 GPU/驱动/带宽/在途资源、真实热约束、触感/音画节奏体验 |
| 合成数据与任务对象生命周期/weak 释放 | 每场景 10–15 分钟持续训练，至少三轮可比记录；每轮拔线、亮度、电量、起始热状态/温感；系统 thermalState 不能当表面温度 |

G4 任一缺口不能通过“后置 G5”文字自动豁免。若主控决定目前只做 r3 thread CPU 和既有热点轮，状态仍应为“G4 部分证据/剩余待测”，不是整体性能验收。

## 核查身份

本报告写入前亲读文件 SHA-256；后续源码变化须重新核锚点：

| 文件 | SHA-256 |
|---|---|
| planning/INVARIANTS-AND-VALIDATION.md | `33afb145170ca292ba88884b7a100256c018c7edd1342206efff082ea1a1b96a` |
| implementation/G4-PREFLIGHT.md | `8c46f2a60bae8ba40112f43c4a36832ec9fc198f4cbe30e560478b66bebf49bd` |
| output/.../g4-release/source/CuePhysTests/G4ReleaseBenchmarks.swift | `a77f5a754457f077277e05317208e34fb4bfb3aed97a422f18597cdaddb2faef` |
| CuePhysUITests/V52DailyClearanceUITests.swift | `a2d68a47725b2700675f60419d4a61921349c3bfe3050205656c431b8f1d2a9c` |
| CuePhysUITests/ScreenshotTourUITests.swift | `91500982c0cfc0125ba47f3713630566057379950663147dd679587ac6de3af9` |
| CuePhys/App/CuePhysApp.swift | `1065076fcc412b7c88677ec06cf030e27e9606a96806764b32ebe3a9c7863e54` |

SDK 锚点来自已列两端 Xcode 安装目录的本地头文件；本轮没有网络检索、设备采样、权限变更、生产/测试/冻结源改动。进度入口由主控更新。
