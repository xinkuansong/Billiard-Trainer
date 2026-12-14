# G4 Release 微基准预飞与准备合同

2026-12-09；先设计，随后按主控授权准备任务隔离 harness。**当前没有 G4 运行结果。** 真源为 INVARIANTS-AND-VALIDATION G4；五项 RESULT 和当前正式 API 已重核。本轮优先热点微基准，不将其称为旧 App 二进制、整页或三轮连续交互验收。

## 最小执行形态

一个候选 Release 包，同进程 AB/BA 交错 30 对，使用任务文件内的冻结原实现适配器。A1a 用现有 raw/memo；R1b 用冻结旧 writer 原文；D4 用冻结旧 service/access/decoder，旧所有 decoder 必须保留原 Bundle 定位路径，不能路由到当前 raw decoder而漏掉新增身份成本；D5 用冻结完整 load/validate/save/transaction，候选 private validate 仅在任务快照同文件追加只读桥接。D1 用原聚合表达式与现有 helper。每段记录冻结路径/SHA/原文范围/唯一重命名或桥接，禁止按结果另写简化算法。

任务输出位于 `output/performance-wave1-20261209/g4-release/`：从已冻结 `integrated-logic-r1-source/source` 克隆独立 source；只在该副本精简测试 target、增加 harness/原文适配器/桥接及最小测试宿主，不改正式生产、project.yml 或 scripts。最小宿主不启动 Auth/Sync/App bootstrap；合成 SwiftData 使用 `ModelContainerFactory.makeInMemoryContainer`（Release 可用），资源仍由真实 Bundle 读取。用 task-owned bundle ID/无共享 Keychain entitlement，不能依赖 DEBUG-only `-v50.inMemoryStore` 当 Release 隔离。

任务版 queue engine 仅在 `make_args` 加 `TEST_CONFIGURATION=Release` 与 `ENABLE_TESTABILITY=YES`，并将固定 App 产品路径改为 `Release-iphonesimulator`；存独立 SHA。沿标准队列/独占租约/串行关闭克隆/导出/complete，不自行 submit。不改正在跑的 G1/G2 快照。`scripts/Makefile:14,184–196` 已支持配置；`project.yml:263–329` 的正式测试目标含全部旧测试且默认 Debug，必须在任务工程只编 G4 文件。harness 在 `#if DEBUG` 下失败，构建日志须核 `-O`、无 DEBUG、coverage/诊断关闭及相同 SDK/CPU 架构。

## 五项最小测量卡

| 项 | Release 入口 / 范围 | 冷与稳态、每对校验 |
|---|---|---|
| A1a | Renderer raw 三属性、`CompletedPredictionPresentation` 与 `project`；VM 原/新消费者已由 G1/G2 核接线 | 201 点有效首库/首球夹具：新完成包装首次请求（冷）；同结果预热后 240 次消费（稳态）。空/无碰撞另列，不混入主样本。每对比较完整首碰/实虚段/二维点位模式；记录持有 memo、purge、owner释放后的内存。 |
| R1b | `MobileReferenceLighting.applyClothBounce:303–311`，原 writer 冻结同名函数；`submitClothAlbedo:331–348` 的正式关联对象路径 | 新兼容材质首次颜色提交（冷），稳定同色120次（稳态）；变化颜色序列另列。保持节点/共享材料数、shader、颜色转换与遍历。每对读真实 uniform 值、shader及材质释放，不能用 DEBUG writeCount 做 Release 计时。 |
| D1 | `TemplatePracticeCounts.make`；`TrainingJournalText.visibleSessions/dayRecords:31–53`；`TrainingGoalMetrics.progress:44–65` | 合成相同 owner/kind/dirty 字段；8 模板与300会话，原每卡/重复计算对比本次共享结果。新数组/首次内容求值（冷）与相同输入重复求值（稳态，**没有跨 body 缓存**）。核 ID/顺序/日期/目标率与未保存字段。实际 SwiftUI body/Query/键盘不由本微基准替代。 |
| D4 | 原/候选 `TodayTrainingScheduleService.addOfficialLessons/addTemplate/addLibraryDrill`；旧 raw decode vs 当前 `decodeDrillFromBundle:620` | R60/U12 本次操作新 context，另测下一次调用/已存在条目仍重新授权；直接 raw 单读比较须覆盖当前 `bundledResource` 新 URL/Info/版本构造。每对比较完整冻结 payload/业务标量与权限调用序。OS文件页缓存状态不伪称磁盘冷读；新context和新事务明确命名。 |
| D5 | `CustomFormationRepository.validate:182–221` 完整校验桥接，与原同函数；另真实 `load/save/transaction:160–179,223–237` | T100/M150（含墓碑/pending）纯校验30对与独立临时目录 IO30对分开；空/小档另列。原线性成员与Set均无DEBUG锁。核完整 archive、必要原通知、v1备份和atomic保存；不以私有纯校验结果冒充磁盘路径收益。 |

`R1b.clothAlbedoWriteCount`、D1 probe/私有详情诊断工厂、D4 bypass、D5线性开关均是 DEBUG-only，不能启用 DEBUG 把结果标为 Release。A1a raw算法经前轮核对未改；其同包对照无需复制物理算法。D5无需引入 production 公共校验 API；桥接只在快照存在。

## 采样、输出与资源边界

- 每组固定30对，奇偶交替 AB/BA；每次有输入与结果身份，先做一次正确性预检。构造数据/读盘fixture准备与结果编码比较尽量在计时外；“冷”若要计算缓存初始化成本，创建 memo/首次提交必须留在计时内。明确区分对象缓存冷、进程首开、OS页缓存；不能通过重复启动声称OS冷。
- 使用 monotonic wall clock 与 `getrusage(RUSAGE_SELF)` CPU 增量。MainActor同步段的墙钟含抢占，不叫纯主线程CPU；进程CPU也不能当主线程CPU。复用 `ModelAssetPerformanceTests:88–98` 的 `task_info(TASK_VM_INFO)` resident/phys_footprint读取，错误非零记无效样本，不填0。
- 固定一次校准后冻结重复次数，所有变体保持相同；输出至少原始30对、顺序、iterations、wall/CPU、before/held/released resident/footprint、校验摘要、配置/source/engine SHA、p50/p95与逐对差值。循环输出通过独立C sink消费（无LTO）并在计时外逐对完整校验，避免优化器删除纯计算；sink成本双方相同，另记录空测量开销，不随意扣出负时间。
- `autoreleasepool` / 业务引用释放后再采内存，weak引用核owner释放；RSS不回到起点不单独判泄漏。before/after/held值只证明采样点增量与留存，**不证明精确峰值/分配总量**。短期峰值/分配及主线程归属仍需独立 Allocations/Time Profiler 采样，不能用轮询峰值补成完整G4。
- 真实消费者固定动作至少3轮：每日连续调向/力度、场景换色/重入、计划/心得/目标页操作、排课/来源跳转、模板保存/重开。由主控当前 before/after 原生验证补齐；本 harness 不将helper循环或静态节点自称三轮页面交互。真机帧率/温升仍属G5。

## 预计成本与停止条件

只准备一个小型测试 target 和一次 Release App/test 构建；冻结源现有约4,916文件/0.87GB，克隆优先APFS CoW，避免多树同时构建。至少5组×冷/稳态×30对＝300对（D4/D5明确额外IO子组），具体耗时由校准实测决定；计划给微基准5–15分钟、首次构建10–30分钟预算，这只是调度预留，不是测量结论。执行前仍需实时磁盘/租约/队列检查，不据历史余量开工。

任一结果不等价、DEBUG意外启用、旧decoder误接当前实现、零执行、测量状态失败、缺样本或强干扰时该组不通过；保留原始失败。源/采样设置变化需新样本轮次。成本下降与增加的缓存内存/冷开销分别呈现，噪声大只写不确定，不能从工作次数推时长、FPS或温升。

## 隔离 harness 准备交付（未构建/运行）

执行候选已落在 `output/performance-wave1-20261209/g4-release/source/`，说明与最小实际范围见该目录 `README.md`，5个确切选择器见 `SELECTORS.json`。以该实际范围为首轮上限：15个业务profile共450对，另150对仪表基线；前文矩阵中的D1详情/目标、D4其他来源消费者、D5 v1迁移仍属后续范围，未被helper测试替代。

7段冻结原文与9项不变依赖已核验，12个候选生产文件与主树一致；旧算法适配器放在任务App同模块，任务源码只额外改最小宿主/只读validate桥接及工程配置。Task引擎与正式脚本恰好3处差异，独立SHA `f41ce481b14d998a3892ec0192caf43582d2a6dcd8f5c569ba1ec023849a8ffe`。Swift parse / C syntax-only / Python AST / xcodegen通过，不等于类型检查或实际运行。主控复核后统一冻结/排队；本子智能体不submit、不构建、不操作设备。

## r3 主线程计量与宿主修订

r2缺共享类型构建失败、0执行，详 G4-R2-BUILD-FAILURE。r3宿主按冻结App尾段逐字恢复Orientation/Probe，Release原关闭守卫保留。新快照 `b18dac32c0f542e500085e3f7cf8f5844c8377f02919dd093860bea87cf940ad`、harness SHA `854a6a03f584a7384e6d6c702faff3a76a4ab1ca930585b11f864d37fe89c030`。每测试一次主线程端口，method结束deallocate；每个样本开始/结束验证主线程、读取内核累计user+system CPU。固定边界为内存→进程CPU→主线程CPU→墙钟→work→墙钟→主线程CPU→进程CPU→内存；探针成本保留在各自CPU区间，双方及floor相同，不自动扣除。采样失败抛错、不填0或补样；原5selector/15业务profiles/600对与强等价断言保留。准备验证7原算法/9依赖/12生产身份通过；15合成解析器测试通过，不是实测性能。

当前完整G4剩余项见 G4-REMAINING-PREFLIGHT，不因加入主线程CPU就宣称全部资源或连续UI通过。
