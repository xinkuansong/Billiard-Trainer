# G4 Allocations launch r2：实际结果

2026-12-09，Test Engineer。只跟进seq896，读取/回传其原件并在独立trace副本导出；未改冻结源、生产或coordinator，未重跑、未操作其他队列任务。GUI显示切换由主控完成，本子任务没有使用GUI。

**结论：原job仍为failed，原因是停录后缺少`finished.json`；真实launch、工作收据、12个signpost和全部513个已知Malloc块的原始分配观测已经得到证据。513条实际Malloc明细合计10,485,760B，全部位于完整Work窗、最终live=false。一般任意工作窗的完整分配次数/字节仍未闭合：两版导出都比已记录Heap Statistics少30个瞬态对象、5,248B，没有这些对象的时间。不能据此宣称G4通过。**

可复算入口：`output/performance-wave1-20261209/alloc-launch-capability-r2-analysis/review_actual.py`，实际exit0；结果 `RESULT.json`，513条逐项证据 `known-allocation-matches.json`。本报告中的已知块计数来自真实导出行，不是把收据请求数当成采样结果。

## 1. 任务身份、原件与实际执行

| 项 | 实际值 |
|---|---|
| queue | seq896 / `perf-wave1-alloc-launch-capability-20261209-r2`，最终failed |
| snapshot | `f457372946243176441ddaad4f742777ec3c890585f5f7d5d775b2a7c88b3aac`，14文件纯任务App |
| engine | `8291a33c625791a92b6145b530b8b3ab7e6295c031949f6652d2099c0b311de5` |
| 环境 | Mac mini、Xcode26.2/17C52、xctrace26.0；iPhone17Pro Simulator / iOS26.2 (23C54) |
| 目标 | PID60742；nonce `CBC4BF1C-32D7-4F35-867F-F9DB7D7B51D7`；独立bundle `com.youbilliards.cuephys.g4alloclaunch` |
| 设备 | `30367C92-3EB3-4AFD-9013-FAEF72627216` / `QiuJi-Managed-Temp-11050fa0` |
| 原生XCTest / 正式模块 | 明确0 / 0，不能写5个正式方法通过 |
| 回传 | `alloc-launch-capability-r2-evidence/`；244条evidence清单SHA独立重核，另包含清单自身，共245文件的回传收据已核 |
| trace原件 | 172文件 / 20,302,982B，全部匹配`trace-failed-partial-sha256.json` |

真实build exit0（约5.03秒）、install exit0，r1的coverage CLI错误未再发生。`xctrace-record.command.json`明确使用`--launch -- <真实已安装CuePhys.app> --g4-alloc-launch-nonce <本次nonce>`，无attach回退。

实际顺序由原始命令、mailbox及coordinator记录支持：notify helper先armed；App ready的bundle/executable/PID/nonce与当前容器和ps路径一致；真实started通知被观察；随后go；513条分配/释放收据验证成功，且work-done在recorder退出前到达；recorder正常exit0、保存trace；coordinator才写stop，之后10秒未见finished而失败。

`app-work-done.json`包含513个实际返回地址、各round/index、requestedBytes与releaseOrdinal；checksum为0，513次free在work-done前完成。它证明App调用和释放，但本身不证明仪器捕获。`app-finished.json`和`app-error.json`都不存在，不补写。

## 2. 失败归属与停止语义

原主失败为 `TimeoutError('Barrier not observed: …/finished.json')`。最终清理检查目标已不存活；`simctl terminate` exit3的实际文本为“found nothing to terminate”，精确executable扫描无残留PID，trace无打开写者。xctrace日志写明达到5秒时限并正常保存。

独立TOC导出记录：`type=launched`、PID60742/实际nonce、`return-exit-status=0`、`termination-reason=exit(0)`、`end-reason=Time limit reached`，trace duration5.564193秒。**这些事实没有明确指出是谁导致目标退出。** “launch录制结束自动结束目标”是与现象相容的假设；实际help未承诺此生命周期行为，现有日志没有终止发起者，不当成已证根因。App源码自身只有写finished后才正常exit0，错误路径写error后exit1；当前缺失两种终态回执须保留。

原job不改为成功。可以独立判定trace里已经存在的观测证据；以后若改结束合同，应按实际工具停止语义设计、另立任务修订并经主控审核，而不是删除这次失败或添加等待/回退取得绿色结果。

## 3. 原件不变、正式显示切换与两版导出

默认副本先在本机xctrace27.1导出TOC、Statistics、List、signposts，均exit0。默认List为17,468行、83,546,672B，全部live=true；这与所有已知块已经释放的业务相冲突，不能据此认定未捕获。

主控在另一份**新原件克隆** `analysis/gui-all-allocations.trace`，确认真实窗口后将Created & Persistent改为All Allocations、Statistics改为Allocations List，保存并关闭；没有录制、选择时间区间或修改Heap范围。此后CLI导出All List并复导Statistics/signposts，全部exit0。

GUI副本仅4个元数据文件内容变化：`form.template`、`UI_state_metadata.bin`、`Trace1.run/RunIssues.storedata`、`corespace/MANIFEST.plist`。唯一 `.oa` 数据文件 `event_data_60742.oa` 为14,684,160B，与原件SHA相同。原件172文件的SHA从首次回传至最后检查完全相同；本次All CLI导出前后的mode/size也相同。没有编辑私有archive键。

另在远端本任务独立scratch中，以同一GUI副本做xctrace26.0离线导出：version、TOC及3表，共5命令全exit0，14输出SHA/size回传核实，输入172文件前后完全相同。没有record、App启动或设备/队列操作。初次分析脚本因远端Python不支持`tarfile.extractall(filter=…)`在解包阶段失败，保留原日志；随后仅按已检查的regular成员逐项解包，未执行采集回退。

| 输出范围 | 本机27.1 | 录制机26.0 |
|---|---:|---:|
| All List全部行 / bytes | 120,236 / 110,872,464 | 120,198 / 35,915,664 |
| Heap明细行 / bytes | 120,173 / 25,315,216 | **逐identifier和字段相同** |
| Heap Statistics count-total / total-bytes | 120,876 / 25,376,864 | **完全相同** |

27.1多出的38条均为VM/live=true，共74,956,800B，主要为MALLOC_TINY/SMALL/metadata/LARGE及Memory Tag255。共有120,198条的非index字段完全相同。Heap+VM总量不能跨版本混用，也不能把VM backing与相同地址的Malloc加总成用户malloc次数。后续已知块与缺口判断基于两版一致的Heap明细。

## 4. 12个阶段与513个真实Malloc块

两版signpost都完整导出12事件/6闭合阶段，PID/namespace/ID/顺序与实际工作一致，没有shift或人为时间容差。

| phase | begin / end，ns |
|---|---|
| Work | 2,182,758,500 / 2,793,868,208 |
| round0 | 2,182,959,500 / 2,334,213,750 |
| round1 | 2,334,214,666 / 2,486,973,083 |
| round2 | 2,486,975,583 / 2,641,285,250 |
| round3 | 2,641,286,125 / 2,793,867,583 |
| Release | 2,793,868,291 / 2,793,934,500 |

按真实收据地址、尺寸、原执行轮序和阶段显示时间，逐项匹配到**513个不同instrument identifier**：1个2MiB、四轮各128个16KiB，实际明细size总和10,485,760B。全部是Malloc行、live=false；全部原始时间均严格位于完整Work窗内部。不是通过唯一指针数量推导——本次513个收据地址恰好各不相同，但另有后续框架分配复用了部分地址，已按时间/size/类别区分。

27.1还显示2MiB同地址的`VM: MALLOC_LARGE`行，live=true；这是独立VM观测，排除出513个Malloc统计。不能因它仍存在推断那次malloc未free，也不能将它再次加到10MiB。

27.1实际backtrace对所有513行均指向 `specialized static G4AllocationLaunch.runOnce()`；optimized async映射为129行source113、384行source120。首次离线脚本假定每个16KiB都映射120行而失败，原日志保留；据实际frame修正为记录两种映射，**不宣称source line精确识别每个调用点**。核心身份仍是实际地址/尺寸/时序/identifier，而非期望行号。

**子轮边界限制：**512行原始timestamp点值位于其源phase ns窗；round3首块identifier207818的导出时间为`00:02.641.286`，即显示值2,641,286,000ns，而begin为2,641,286,125ns，差125ns。signpost有ns原值；legacy allocation列表只导出到微秒。其显示刻度与begin一致，收据round3/index0及真实源“begin后才malloc”的顺序支持它属于该轮；不能增加125ns容差或改写时间，让任意事件的ns窗分类自动通过。signpost的fmt实测按微秒截断，但legacy属性本身没有更高精度值，舍入实现不另行假定。此边界不影响该块处于完整Work窗。

没有instrument free-time字段；live=false是最终状态，不能据此重建每次free时刻或堆区间峰值。已知块的free调用顺序有App收据/源与Release标记支持，但不是新的instrument free-time指标。

## 5. 703差项、最小可用范围和仍未闭合的部分

27.1 Statistics的120,939对象/110,934,112B，比All List多703对象/61,648B，现已拆为：

1. 默认List中673条timestamp=0的初始存活对象，合计56,400B，All List完全不导出。其余默认与All共有16,795个identifier，除排序index外全部字段相同。
2. 默认∪All后，**仍缺30个瞬态Heap对象/5,248B**；Heap持有总数/字节已对齐Statistics，瞬态缺口仍在。两版Heap结果相同，因此不能归为27.1独有导出差异。缺项类别：19×32B、2×64B、各1×512/1024/1536/16/144/336/496B、2×224B。无这些对象的地址或timestamp，不能断言全在Work窗外。

完整Work窗按实际导出时间筛选得到Heap **610行/10,499,472B**，包含513个已知块及其它框架/支撑分配。Work begin/end所在显示微秒桶没有分配行；没有使用子轮125ns修正。这个值是“导出明细所见”，**不是已证明完整的真实次数**。

相对于已记录Heap Statistics集合，若同PID/同集合定义成立且不存在额外未记录丢失，可给条件保守界：count `[610,640]`、bytes `[10,499,472,10,504,720]`，将30个缺明细对象全部计入上界。这不代表完整malloc事件宇宙的上界，不能把Statistics自身未证明的捕获完整性补出来；每个未来trace都须独立核缺口，不能复用此轮30/5,248常数。

对一般短窗口，microsecond边界上的事件还须另列不确定集合；只有冻结明确的量化/边界解释后，才可按“确定在内＋可能在内”报告条件区间。若以后A/B条件区间仍不重叠，可以讨论相应的**已记录集合**差异；不能先把这种比较替换当前精确count/bytes门槛或提前宣称G4验收。

All列表还存在25条/2,512B的timestamp大于TOC duration，范围末尾为6.847475秒，而TOC为5.564193秒；本次Known Work对应0偏移的实际时间轴，仍不能据此将整个列表按TOC截断或解释所有末尾事件。无固定offset/补零/删除异常行。

因此本轮实际关闭的是：模拟器launch路径、started/ready/PID屏障、真实已知513块的完整Malloc明细与完整Work归属。未关闭的是：结束回执合同、一般任意工作窗的全量count/bytes、未观测事件与时基边界；native绝对resident/footprint高水位及正式30对/3轮仍各自待证。不新增精确free-time硬要求，也不以请求malloc数、VM总量、采样RSS或大量新进程绕过现有门槛。

## 6. 收尾与下一步边界

已用现有`queue_fetch_scp.py`完成回传和`complete`；回传收据绑定245文件及job/worker身份。最初清理因源/build有进程引用保留：只读精确lsof记录为PID60718 DTServiceHub的cwd位于本job/source；未kill该服务或访问其它job。设备当时Shutdown、temporary/failed、no lease，原因精确属于896；主控随后已按registry retire→preview→apply删除唯一UID，证据为 `alloc-launch-r2-device-retire.json`、`alloc-launch-r2-device-cleanup.json`。source/build仍依工具保护，不能写已全部回收。

同版26.0独立scratch已在输出SHA核验、lsof无引用后删除，cleanup回执在`analysis/export26/cleanup.json`；只删该任务scratch，没有动远端原trace或队列资源。原件172文件终检SHA保持。

后续仅按主控批准，在新的任务目录准备r5共享业务runner与5个薄XCTest wrapper，先交抽取边界和最小diff。该准备不依赖宣称分配门槛已过，且**不提交/录制，不改r5原件或正式生产，不删除任何原结果、关系、98弱槽释放、dirty999等强断言**。当前r2失败和上述计量缺口全部保留。
