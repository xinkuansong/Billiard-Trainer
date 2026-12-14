# G4 Allocations launch 能力：最小任务准备

2026-12-09，Test Engineer。状态：**仅任务目录准备已完成；未提交、未构建App、未运行模拟器/GUI/远端/录制。** 18项本地Python合同测试通过，Swift本机macOS SDK类型检查通过，xcodegen生成和queue verify/seal通过。这些不证明iOS17/26构建或`--launch`模拟器目标路径兼容性。

产物：[alloc-launch-capability-r1-preparation](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/alloc-launch-capability-r1-preparation)。沿用受管smoke r2引擎，不改正式生产、既有冻结源、远端队列或旧报告。

## 1. 新快照与模式

| 项 | 身份 |
|---|---|
| 可审提交bundle | `output/performance-wave1-20261209/alloc-launch-capability-r1-preparation/bundle/` |
| snapshot_id | `5a1766736c78e4616234df2bf114ee0e2cfb0a47b06c63a71c6bba18abd8365a` |
| 源文件 | 14，含新独立App、C sink、coordinator、生成project及当前生命周期依赖；无正式模块、无XCTest target |
| task engine SHA | `8291a33c625791a92b6145b530b8b3ab7e6295c031949f6652d2099c0b311de5` |
| recipe SHA | `6473faa46587844290f612b05fd5b038e3b9b0be66f9a7bba8a19c388191d614` |
| 独立bundle ID | `com.youbilliards.cuephys.g4alloclaunch` |
| workVersion | `g4-alloc-launch-v1` |
| queue路由标记 | `Capability/AllocationsLaunch`，既有spec.tests字段承载的能力标记，**不是伪造的XCTest selector** |
| 原生XCTest执行数 | 明确0；不生成或报告XCTest pass，不调用旧test_summary |

本轮确实执行了本地`prepare_bundle.py`：仅复制任务源码和当前生命周期文件、xcodegen、tree_files/canonical SHA、verify、seal。没有xcodebuild；`MAKE-DRYRUN.log`只是`make -n`，实际命令为Release/arm64/no coverage的**build**，不是build-for-testing/test-without-building。

引擎相对smoke r2只有51行unified diff：enqueue只允许上述能力标记；device_run只允许独立bundle并调用coordinator、核能力回执；execute以build构建无测试App。FIFO、磁盘守卫、冻结源校验、租约、独立DerivedData、归档和清理逻辑保持；不是新通用runner。旧XCTest summary函数未改且本模式不调用。详见 `mac_mini_queue_alloc_smoke.py.patch`。

## 2. 实际26.0接口与启动屏障

已读取并基于录制机实际`xctrace-record-help.log`：`--launch -- command [arguments]`、`--device`、`--time-limit`、`--notify-tracing-started`均存在，官方工具示例直接有Allocations模板launch App。runtime guard绑定`26.0 (17C52)`并检查当前help；不套27.1新增参数。

coordinator实际准备的顺序：

1. 校验同UDID的环境lease token、registry任务、engine SHA、能力标记和独立bundle；查已安装App及data container，写本次唯一nonce/version配置。
2. 在record前启动原notify helper并确认armed，然后由xctrace自身 `--launch -- <simctl实际返回的CuePhys.app路径> --g4-alloc-launch-nonce <nonce>` 启动。没有simctl launch、没有先XCTest再attach、没有attach回退。
3. App核显式启动参数/配置/独立bundle，在主actor准备固定容量收据与OSLog，写PID/nonce/version/executable ready。coordinator沿r2“当前容器二次确认”读取ready，核PID的实际ps路径等于已安装App。
4. **同一PID ready和真实started通知都已得到**且recorder仍运行后，才给该nonce/PID mailbox发送go。App再次核targetPID/version。双屏障防错目标和错生命周期，不被当成malloc初始化充分证明。
5. 4秒内取得work-done，先归档再检查全部513次调用/释放收据；必须在recorder仍运行时收到。等待5秒上限的recorder正常exit0，才发送stop。App写finished并正常退出。

目标路径被26.0+iOS模拟器实际接受、ready/start时序、5秒内是否足够、TOC是否包含全部新phase，**均留给主控串行实跑**。失败不会改参数兜底或把requested计数当捕获成功。

## 3. 合成工作与测量外记录

源见 `payload/CuePhys/G4AllocationLaunch.swift`。仍为1个2MiB保留块，4轮各128个16KiB块，原memset数据和C sink，轮内同时持有128块、每轮150ms寿命间隔，逐轮释放；513次请求、10MiB请求量、已知块最大同时持有4MiB。150ms是原测试寿命，不是等待仪器就绪。

原`G4SmokeSink.c/.h`逐字搬入App target，仍读首/末字节并写volatile sink，LLVM_LTO=NO。Swift/C边界不被替换成请求量算术。原XCTest `XCTUnwrap`与动态pointers数组不再存在；App用malloc非nil守卫及固定收据中的地址执行释放。**这是能力载体变更，有自己的框架开销，不能与旧XCTest当相同进程成本样本混算。**

513个typed收据槽在ready/go前一次分配并初始化，记录allocationOrdinal、UInt指针值、round/index、size和releaseOrdinal；不在work中创建地址字符串、JSON或写文件。每轮同持有地址必须不同，保留块地址不得与任何瞬态重叠；允许合法的跨轮地址复用。

phase为静态name + 固定ID：Work=1；Rounds=100–103；Release=2。每轮从分配开始到该轮free完成都有begin/end，主Work覆盖保留块分配和四轮；Work结束后单独Release阶段消费并free保留块。全部释放发生在work-done/停录之前，修正旧smoke停录后才free保留块的能力缺口，但不改旧证据。

实际收据在全部阶段结束后一次编码、写出，带513条真实返回地址、完整释放顺序、checksumAfterReleaseConsume。传给instrument测量字段仍是null；调用收据只供后续与真实trace匹配。记录本身的固定存储、额外标记和最终JSON有成本，本任务不报告正式热点性能。

失败会throw至明确error回执和非零退出；已分配未释放块在错误退出do作用域时释放，不把缺失phase当合法零工作。coordinator尽量保存所有现有mailbox原件，单个回执复制错误也不会绕过后续清理。

## 4. 导出与结果合同

TOC须只有一个run1且实际target PID吻合；基于实际TOC取得Statistics、Allocations List、os-signpost三个XPath。legacy行属性与schema子元素字段分别记录；不再只按schema名找alloc。三表均须有真实行。

signpost parser解引用id/ref，核本任务subsystem/PID与6个phase、12事件的准确顺序和正的递增时间。未知/重复/缺失/错PID拒收。**phase标记闭合只证明执行标记，不证明allocation时间基准或513次完整捕获。**

即使上述步骤全过，成功状态也仅为：

```json
{
  "state": "launch-capture-and-export-succeeded-review-required",
  "xctest_count": 0,
  "capture_export_proven": true,
  "full_known_allocation_sequence_validated": false,
  "instrumented_allocation_count": null,
  "instrumented_allocated_bytes": null,
  "full_G4_metrics_validated": false
}
```

队列summary同样带environment-capability-only、0 XCTest、review_required，不称完整G4通过。默认live列表可能仍隐藏瞬态；保留完整trace，后续只在副本通过已证正式显示模式取All明细，再将实际行按PID/phase/序号/地址/size匹配。不存在“513请求所以513实测”的放行路径。

停止前保留块free和所有512个瞬态free有App收据；没有instrument free-time时仍不报精确释放时间或区间heap peak。最低后续要求保持：**实际allocationCount/allocatedBytes可绑定真实阶段，以及native真实PID生命周期绝对resident/physical-footprint高水位**。不增加精确free-time的新硬门槛，不增加900次启动；正式30对离散/3轮连续不变。

## 5. 资源与失败边界

沿用原子进程组跟踪、正常退出、lsof零写者、稳定性检查、SHA封存及failed partial保存。App清理只针对租约设备上的独立bundle；额外按本次精确安装executable路径检查是否遗留另一App副本，未知/存活会产生blocked，不杀共享DTServiceHub或其他任务进程。启动不兼容且ready未知时可能保留现场等待主控核对，不能把terminate exit3自动当无进程。

远端实际capture的clock/末尾时间超TOC duration、旧零时间库存和256/512差额仍属旧轮未决。此launch新样本只有全部真实匹配后才可关闭新的完整性门槛；仅launch成功不能反向证明旧attach根因。

## 6. 本地验证与交接

- `SELFTEST.log`：18个Python unittest方法通过，含合成正反例与原26.0实际TOC；验证身份/容器入口、513条顺序与跨轮复用、错误释放/重叠/伪造instrument值拒收、实际legacy表选择、signpost引用/顺序、0 XCTest接线。没有模拟执行后声称App已运行。
- `TYPECHECK.log/command.json`：本机macOS SDK `swiftc -typecheck -swift-version 5` exit0，无链接/运行。初次把OSSignpostID写成rawValue标签不符本机SDK，保留`TYPECHECK-first.log`，改成已实际typecheck的无标签初始化；不掩盖失败。
- `PREPARE.log`：xcodegen+14文件verify/seal成功，快照如上。`MAKE-DRYRUN.log`核build argv，不执行xcodebuild。
- `payload.patch`、engine/recipe patch、`CHANGES.json`供主控逐项审读；`MANIFEST.json`封存本轮交付身份。

下一步由主控审阅后按同一FIFO队列提交这个独立能力作业，检查真实Release build、实际launch目标、调用收据与trace，然后独立判定捕获完整性。**本子任务到准备交接为止，已停止写源；未提交任何作业。**
