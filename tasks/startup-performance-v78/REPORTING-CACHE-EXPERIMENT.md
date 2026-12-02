# 统计读取缓存隔离实验（2026-11-30）

受管run `77b00ae1444846c4bb93d23e9fc911a7`。只改data测试宿主，不改正式TrainingReadStore；输入为已审计三年库32,850条训练。每版本独立进程内10个fresh reader，按月概览→周→月→年读取，再用另一fresh reader单读全年。OS缓存未控，不能称十次进程冷启动/真机结果；同进程单次方法，p95采用nearest-rank，十次即最大值。

| API | 原版中位数/p95(ms) | 组合缓存候选中位数/p95(ms) |
|---|---:|---:|
| 月概览 |167.05/429.88|175.05/196.29|
| 周统计 |209.35/225.14|136.28/143.32|
| 月统计 |223.07/229.10|116.41/120.44|
| 年统计 |386.22/399.12|329.14/343.44|
| 独立fresh-reader年统计 |383.66/412.23|446.86/457.73|

原始报告：`w4-report-cache-baseline01/report.json`、`w4-report-cache-candidate01/report.json`。两次benchmark各1/1通过，仅有训练天数/组数基础断言和无写入检查，不替代统计全字段对拍。候选以owner+generation复用manual源的惰性ID/date/kind投影以及statisticsAvailability；候选cold-year回退，年统计目标仍未达到，暂不采用。冻结库manual源1,643条，接下来分开验证两类缓存，不把重复窗口收益当首次读取收益。

原版新增分页/账号/清理回填修订与删除边界21/21通过。组合候选扩展合同106通过/1失败（107执行），另2条既有bulk restore QoS警告。失败为`V78DiskReadAvailabilityTests.testRemoteAppendRetainsVerifiedValueLocalEditInvalidatesBeforeNotificationAndFailureDoesNot`首次结果nil；原始断言和等待未改。在隔离原版宿主重复同一流程，记录取消/旧修订/具体错误，区分缓存差异与后台整理时序问题；尚无根因结论。

原版重复诊断在40次原流程中记录10次`TrainingReadStoreSession.Failure.staleContext`、均为首次结果nil，约1.3秒内完成方法。其后xcodebuild收尾停滞；执行者误在最终进程退出前开始下一次构建，源冻结校验拒绝该诊断轮，已保留finalization-note并结束所属进程。该轮只作错误定位观察，不计正式通过/可靠性能样本；初次106/107失败证据独立有效。候选仍保留四次读取上限，在重建context前异步退让5/10/20ms，避免同一未结束事务内耗尽重试，原generation/lease检查不变；待冻结复验。

读竞争修订：`w4-read-contention-backoff02`1/1，内部40次原流程全部通过，零运行时警告。Service又补持续竞争的100ms单一重调度，绑定活跃lease；将普通冲突转为既有staleRevision，业务generation保持，不向用户报损坏或失败。原逻辑四个消费者统一处理。`w4-read-contention-final-current01`/`floor01`各112/112，包括内存/SQLite强制占用后恢复、40次原流程和删除最新边界；当前2条既有bulk restore QoS告警，iOS17零运行时告警。缓存仍未采用。

空间预检：增量构建时可用9.7GiB低于原默认10GiB，未执行编译。隔离数据harness新增显式`--minimum-free-gib 8`（默认仍10，拒绝低于8），本轮只有既有缓存的增量编译/小型测试，不下载runtime、不全量复制大库；3GiB运行时中止线不变，每轮space-budget.json记录实值。未删除历史数据或失败证据。

空间随后下降至6.5GiB，availability-only benchmark预检拒绝，零执行。按受管设备租约回收5个已完成原生合成profile和6个已通过写入基准临时库，逐文件SHA-256与完整结果另存`w4-reclaimed-completed-profiles01`、`w4-reclaimed-write-temporaries01`；失败profile、最新foreground02、冻结输入与真实App数据保留。APFS共享块导致实际仅回收约181MiB，复测可用7.7GiB，已请求用户释放空间，未继续降低8GiB门槛。

补充回收本任务NativeDerivedData的可重建SDK模块缓存，实际约181MiB；原build产品不动。将已终止probe的partial simctl diagnostics无损压缩至52,037,342B，444文件逐一SHA-256校验一致后移除未压缩副本；归档和清单仍在原失败证据目录。短暂恢复至8.03GiB后运行`w4-availability-cache-benchmark03`，1/1、零运行时警告，其他两次空间预检零执行保持。

availability-only候选（沿用原manual流，仅owner+generation缓存一个Bool）结果中位数/p95(ms)：月概览170.21/462.46，周210.08/225.36，月186.43/194.42，年350.25/369.54，fresh-reader年387.52/410.72。与原版相比消除重复availability检查有小幅收益，cold-year未见组合缓存的明显回退；年度仍超300ms目标，月概览首次异常值保留，不作十进程或真机结论。源保存于`harness/TrainingReadStore.availability-cache.swift.txt`，含已验证的backoff；data宿主已编译该候选，正式源码未采用。独立合同复验待空间恢复。测试后可用7.4GiB，停止下一轮性能测试；未清理原始历史库。

空间回升后`w4-availability-cache-contract-current01`及`floor01`各112/112、零跳过；当前系统2条既有bulk restore QoS警告，iOS17零运行时警告。采用availability-only到正式TrainingReadStore，精确差异为一个owner/generation/Bool缓存与命中检查；旧lease、事务读戳、pending及schemaVersion检查不变。后台自身回填导致generation变化和跨owner均有用例覆盖。组合manual缓存仍不采用，性能目标未放宽。原生宿主同样按小差异合并并保留探针，build03成功后冻结进行live03。

native harness补显式增量空间预算，与data一致：默认10GiB、显式最低8GiB、运行时低于3GiB停止；每轮记录实值。本轮SDK模块约338MiB逻辑缓存与现有增量产物重建在余量内，合成库用APFS克隆，未下载SDK/Runtime或全量复制真实数据。

另准备内层统计Drill字段精简候选，仅data宿主；年度旧采样中JSON解码与动作摘要字段访问存在可见成本。TrainingStatisticsAccumulator实际只消费drillID/sets/made/target/units/hasPositiveTarget；新候选不解码id/title/orderIndex/uniformTarget/firstUnit，完整源/摘要编码及详情decoder保持。原字段一致性测试替换为全部消费字段逐项比对，并追加完整摘要往返相等断言（不以候选输出作预期）。当前未构建/未测，不先采用。

`w4-compact-statistics-v782-build01`编译失败：旧隔离页长基准的Row.drills仍声明完整摘要类型。修改该诊断类型以接收新的统计消费值，原字段相等断言保留；未执行测试、未采用compact正式实现。候选同时含用户新授权的78.2并列规则，性能报告须注明不再是仅一个字段变更。

`w4-compact-statistics-v782-build02`仍未执行测试：新增历史入口用例试图直接设置private categoryMapping。改为调用公开loadReadCategories并从正式内容取基础/准度两个真实动作，保留预期“基础”，不改生产可见性。build03另轮执行。

`w4-compact-statistics-v782-build03`成功；current01最终123/123、0跳过，2条既有bulk restore QoS警告。所有方法结束后Xcode启动可选simctl diagnose附加采集并持续83秒；仅SIGTERM核准父子关系及本轮输出路径的诊断子进程，保留其部分文件，xcodebuild随后正常完成exit0/PASSED且冻结源校验通过。未终止测试进程/删断言；动作回执在diagnostic-finalization-note.json。

compact+78.2候选当前与iOS17各123/123（含3项明确并列预期与完整详情JSON往返）；当前2条既有QoS警告、iOS17零警告。`w4-compact-statistics-v782-benchmark01`1/1零警告；同进程10fresh reader中位数/p95(ms)：月概览165.42/439.80、周205.96/224.00、月182.91/201.58、年336.91/352.44、独立fresh-reader年370.05/374.47。相对availability-only年中位数降约3.8%、fresh-reader年约4.5%；首次月概览异常值保留，年度300ms目标仍未通过。采用精简消费解码，完整历史格式与摘要版本不变；所有必要统计字段逐值校验，未删详情字段。

已提交查询候选（仅隔离data宿主）iOS17 123/123，但`w4-committed-read-benchmark01`年中位341.17/p95 360.42ms、fresh-reader年376.14/404.41ms；未优于compact基线336.91/352.44及370.05/374.47。其余月概览173.78/440.08、周210.89/227.95、月186.75/205.81。当前无证据支持收益，**不采用**；data源恢复，成功构建回执需重建后再测试。保留候选源码、原值及123项验证；未改root/native。

## 11-30 15:02 真机闭环后的年度读取复查

回读现行reportingPage/accumulator及页长原始报告：旧128页基准query中位353.48ms、总406.67ms，256页query342.73ms、总395.93ms；这些是compact之前的旧样本，不能当当前352.44ms的分解值。现行Origin已仅消费sourceKind、Drill已精简，不重复提出已实现优化。当前未改持久化/查询/统计口径，尚无新的可采纳性能候选。

准备重测时，统一standard-phone实际Booted并持有其他make-test租约，compact-phone同时由startup-progress-local-compact-r6占用；不抢占既有设备，不把共享主机竞争下的新读数混入固定基线。现场见`reporting-followup-preflight-20261130.json`。当前没有启动新构建/测试，后续须原设备租约释放后，冻结源重建，再分解当前版本查询、解码与归约开销；旧失败和300ms目标保持。

15:03重新检查时standard-phone已Shutdown且无租约（先前占用状态已经过期），已撤销等待判断。仅data宿主准备selection/field/decode分项探针，原文件与SHA保存在w4-stage-profile-source；正式源和手机候选不变。探针轮不能替代无探针性能结论，完成后还原。

分项诊断`w4-stage-profile02` **1/1、0跳过/运行时警告**，冻结源/产物校验通过。前一profile01因构建后可用空间低于8GiB，仅预检失败，未跑测试；回收本任务已结束构建的584MiB中间文件，源码/产物/数据库/原证据保留后继续。

10个fresh reader带探针中位数(ms)：年总379.51，其中候选选择233.97、状态/summary字段10.89、JSON解码108.19；fresh-year总421.54、选择234.12、字段10.81、解码108.19。年每轮91页/11509条。周/月选择中位162.15/168.26ms。此处selection合并普通摘要与补记候选查询，**尚不能将固定成本归因补记单一路径**。旧原生调用栈另显示普通摘要fetch有大量SQLite表页pread，支持继续核实际SQL和索引计划；不能用旧栈占比作新轮毫秒比例。

探针逐行计时会增加开销；以上不替代无探针年p95 352.44ms，也不证明回退。原bench不含严格全字段oracle，本轮只作定位；此前123项及严格L3正确性证据仍单列。已把两份instrumented源和报告保存在本轮evidence，data宿主逐文件恢复到原SHA；**root与手机候选没有改动**。下次data测试必须重建成功收据，不能用探针产物冒充无探针版本。

剩余：实际查询计划/读取字节与两条候选流分项尚未测，当前没有已验证可直接采用的新优化。若需要新增索引，按v78 §3.2先补迁移/ADR并验真实旧库，不直接改用户库；不通过放宽300ms或删除补记记录关闭本项。

## 11-30 15:16 实际SQL与有界数组候选

SQLDebug仅施加到隔离v78tests进程，正常手机无参数变化。`w4-sql-profile01`1/1、零运行时警告；50次统计/月概览调用合计58,821次TrainingSession SELECT、58,770次DrillEntry SELECT、2,420次TrainingReadRecord SELECT。原ID投影SQL确实只选Z_PK/ZID，但之后逐条出现完整TrainingSession标量（包含payload）与drillEntries关系fault查询；不是仅凭propertiesToFetch声明就已限制实际读取。日志约62.5MiB，原SQL完整保留。它证明实际多余加载存在，不把开启SQL日志的总时间当性能成绩。

隔离候选把补记惰性collection改成相同predicate/order/ID投影的limit+offset数组分页（每批≤128），其余统计/校验不变。`w4-manual-bounded-build01`成功，`w4-manual-bounded-sql01`1/1零告警；TrainingSession SELECT增至59,261、关系查询仍58,770，摘要查询仍2,420。**候选拒绝，未采用到root/native/device**；无需为已否定候选扩跑完整回归。诊断及候选原源/产物/报告保留，data源码恢复至before-sha，下一轮必须重建成功收据。

下一优化须避开读源实体取得补记ID时的隐式完整加载；如涉及派生索引字段/结构，按v78 §3.2补迁移ADR和真实旧库验证，不能删除补记、使用未核时区的日期近似或直接操作SwiftData底层表来过门槛。年度300ms仍未通过；W5精确触摸/可交互仍缺运行器可用通道。
