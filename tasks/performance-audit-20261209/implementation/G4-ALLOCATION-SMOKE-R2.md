# G4 Allocations smoke r2：实际录制与离线导出复核

2026-12-09，QA Reviewer。只审任务合成 App 的能力烟测；没有正式业务模块，没有新增采集、构建、App 启动、远端操作或 UI 操作。只写本报告与 `output/performance-wave1-20261209/alloc-smoke-r2-analysis/`。主控另执行了录制机同版本离线导出，本报告已独立消费其回传原件。

**结论：真实 attach/录制、实际分配统计和存活明细导出均已证明，包括录制机的 xctrace 26.0。job 887 失败来自 coordinator 漏识别 TOC 的 track/detail 表，不是权限失败，也不是 xctrace 不支持 Allocations 导出。仍未证明工作阶段完整 allocation/free 事件和区间峰值，因此不能宣告 G4 分配验收通过。** 原 job 的失败回执保留，不用此次离线恢复改写历史。

## 1. 身份和证据边界

| 项目 | 本轮实证 |
|---|---|
| 原作业 | `perf-wave1-alloc-smoke-20261209-r2`，sequence 887，state failed / exit 1 |
| source snapshot | `d8633b0b84d50433507eaf29b0e4f6d61d5e8fdc030caf65dbb5329eaba26668` |
| engine | `7935a59a723e7600703a5435dcc4a5697440764871e3b3e5803d8113112479fe` |
| 目标 | synthetic CuePhys PID 45100，iPhone 17 Pro Simulator / iOS 26.2，UDID `A370C34E-F40F-4E91-BFC2-B7DA1F82C5D3` |
| 原录制 | Instruments 26.0 (17C52)，Allocations / Deferred；请求 5s，TOC 实际 5.598359s，Time limit reached |
| 真实 XCTest | `G4AllocationsSmokeTests/testAttachAndExport`，1 passed / 0 failed，12.427s，tests command exit 0 |
| recorder / TOC | 都 exit 0；started 通知、nonce、PID、work-done/stop/finished 回执均存在 |
| 原 trace | 112 文件 / 9,924,071 bytes；含 `Trace1.run/event_data_45100.oa` 3,674,112 bytes。未尝试从私有二进制长度推断事件数 |
| 本地离线探查 | xctrace 27.1 (27A9275)，完整 clone；Statistics / Allocations List / os-signpost 全部 exit 0 |
| 主控同版本复验 | xctrace 26.0 (17C52)，另一完整 clone；version/help/TOC/三 XPath 共 6 命令 exit 0，21 输出文件 SHA/size 独立核验 |

原 trace 与远端封存 SHA、离线探查前后 SHA、同版本导出原件前后 SHA 全部相等；两份工作 clone 112 文件也未出现字节差异。未改 `DevToolsSecurity`：原记录为 disabled，仍成功录制；不存在本轮为使工具可用而开启权限的动作。

原件：`output/performance-wave1-20261209/alloc-smoke-r2-evidence/evidence/`。同版本导出原件：`output/performance-wave1-20261209/alloc-smoke-r2-export26-evidence/`。本报告的机器可复核结果以 [review26-summary.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/alloc-smoke-r2-analysis/review26-summary.json) 为主；`review-summary.json` 保留本机 27.1 初探口径。原/导出 SHA 证明见 `original-integrity.json`、`export26-integrity.json`、`review-inputs.json`；`source-anchors.json` 证明本次已读的 coordinator/Swift 测试副本与实际 r2 冻结源逐字相同。

## 2. 为什么原 coordinator 误判

实际 TOC 的 `run/data/table` 共 15 项，确实没有名字含 alloc/malloc/heap 的 schema；但 `run/tracks` 已列出：

- `Allocations → Statistics`，kind=table；
- `Allocations → Allocations List`，kind=table；
- `VM Tracker → Regions Map`，kind=table。

`g4-alloc-smoke-r2-preparation/payload/scripts/alloc_smoke.py:22–37` 的 `toc_inventory` 只枚举 `./data/table`。`:219–223` 用 schema 名筛选后因空列表抛错，尚未进行任何明细导出，因此原结果 `exports=[]`。其后 `:232` 只找 `col` 的 mnemonic 属性也不适配本次 legacy detail 行属性；新 schema 表自身用 `<col><mnemonic>…</mnemonic></col>`，同样不能依靠该属性读取。

从原 TOC 逐字取得、并在 26.0 / 27.1 均实际成功的 XPath：

```text
/trace-toc/run[@number="1"]/tracks/track[@name="Allocations"]/details/detail[@name="Statistics"]
/trace-toc/run[@number="1"]/tracks/track[@name="Allocations"]/details/detail[@name="Allocations List"]
/trace-toc/run[@number="1"]/data/table[@schema="os-signpost"]
```

Apple 自 Xcode 13 已明确支持用 `xctrace export` 导出 Allocations、Leaks、VM Tracker 的表，并要求依据 TOC 查可导出实体；本轮实际成功与官方能力一致，不能把缺少新式 schema 推成 legacy track 不可导出。[Apple Xcode 13 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-13-release-notes)

[REMOTE-EXPORT-COMMANDS.md](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/alloc-smoke-r2-analysis/REMOTE-EXPORT-COMMANDS.md) 保留先前给主控的精确提案。主控执行脚本 `output/performance-wave1-20261209/export_alloc_smoke_r2_on_recorder.py` 已只读审阅：先完整复制与核 SHA，再对 clone 导出，最终核原件不变；无 record、App、simulator 或设置命令。该同版本复验现已完成，不再是待验证项。

## 3. 实际导出的数量与定义

以下以 **录制版本 26.0 的导出**为准。Statistics 为 140 类别行 / 25,315 bytes，列属性为 `category`、`persistent-bytes`、`count-persistent`、`total-bytes`、`transient-bytes`、`count-events`、`count-transient`、`count-total`。单位 bytes、count；这是该 trace 的类别汇总，不能直接当热点区间的 malloc 结果。

| 原始类别 | persistent count / bytes | transient count / bytes | total count / bytes | count-events |
|---|---:|---:|---:|---:|
| All Heap & Anonymous VM | 19,619 / 5,274,736 | 5,456 / 5,610,880 | 25,075 / 10,885,616 | 30,531 |
| All Heap Allocations | 19,619 / 5,274,736 | 5,447 / 4,758,912 | 25,066 / 10,033,648 | 30,513 |
| All Anonymous VM | 0 / 0 | 9 / 851,968 | 9 / 851,968 | 18 |
| All VM Regions | 1 / 65,536 | 9 / 851,968 | 10 / 917,504 | 19 |
| Malloc 2.00 MiB | 1 / 2,097,152 | 0 / 0 | 1 / 2,097,152 | 1 |
| Malloc 16.00 KiB | 23 / 376,832 | 256 / 4,194,304 | 279 / 4,571,136 | 535 |

对全部 140 行独立复算：`persistent + transient = total`，`persistent + 2×transient = events`，两类 bytes 相加为 total。`count-events` 包含存活与已消失分配的不同贡献，不能把 30,531 称为 malloc 次数；`count-total` 也包含附加时存量/零时间条目的未区分集合，不能称为工作阶段新分配数。三类总计与其子类别不得重复相加。

Allocations List 为 **19,619 行 / 4,697,307 bytes，全部 `live=true`**，每行字段恰为：

```text
address category live responsible-caller size identifier
responsible-library timestamp thread-id index
```

19,619 个 identifier 唯一，sum(size)=5,274,736 bytes，逐项吻合 Statistics 的 persistent count/bytes。它不是全部 25,075 个 allocation 的生命周期表；**没有 free/deallocation timestamp、操作类型序列或区间 peak 字段**。26.0 无 backtrace 子节点。`timestamp` 是 `mm:ss.mmm.uuu` 格式字符串，而非纳秒整数字段；其中 19,356 行为 `00:00.000.000`，其余 263 行非零。不能把时间零解释成在 signpost 前真实创建的完整时间证据。

唯一 2 MiB 行地址 `0x10d600000`，identifier=19354，timestamp=0，caller=`<Call stack limit reached>`；它与任务保留块大小相符，**没有地址收据或有效创建时间/调用栈证明它就是那一块**。不能用此匹配来证明工作中那次 malloc 的捕获时刻。

本机 27.1 的 19,619 行全部属性与 26.0 **逐行相等**，另增加了 backtrace 子节点。其 Statistics 只有 134 行：这 134 类逐字段相等；26.0 另有 All VM Regions、VM: Mapped File，以及 destroyed event、Malloc 832/848/864 Bytes 四个零值类别。不能把跨版本导出全文当相同全集。Apple 的 Xcode 27 发布说明也明确提到新导出支持 Allocations List backtrace；本轮不依赖 27.1 的新字段才能证明原版本导出能力。[Apple Xcode 27 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes)

## 4. phase 的实证与仍未闭合的部分

os-signpost 原始导出有 2 行。独立解析了 id/ref，不是根据格式字符串猜测：

| 字段 | 实值 |
|---|---|
| PID / ID | 45100 / 2 |
| subsystem / name | `com.youbilliards.g4.allocations-smoke` / `G4AllocationsSmoke` |
| category / thread | PointsOfInterest / Main Thread |
| Begin / End | 661,094,166 ns / 1,270,934,833 ns |
| interval | 609,840,667 ns，即 0.609840667 s |

26.0 与 27.1 解引用后的事件全字段相等。它证明**业务标记在这条 trace 内实际闭合**。TOC 的 `dynamic-tracing-enabled-subsystems` 仅出现 Apple subsystem 并不代表本任务静态 signpost 没录到；需读真实行。

以下限制使 phase 指标仍不能通过：

1. List 仅包含结束仍存活对象，缺少已释放对象的创建/释放时间，无法推导 interval `allocationEventCount`、`allocatedBytes`、`freeEventCount` 或 `peakNewCohortLiveBytes`。全局 persistent bytes 不是区间出生 cohort 的 endRetained，更不是 RSS/footprint 或峰值。
2. 已知工作请求为 512×16 KiB + 1×2 MiB；真实统计 Malloc16KiB transient=256，而非请求的 512。2 MiB 行还处于零时间集合。此处仅登记**捕获/表示完整性未证**：可能涉及附加初始化、显示过滤或其他语义，当前不能断言丢了哪一轮，也不能用 ×2 或补计划次数修正。
3. started 通知证明 recorder 已开始，不独立保证 Allocations 的初始化/存量快照已完成；两条 signpost 存在同样不证明完整 allocation 捕获。不得拿固定等待时长替代完整性验证。
4. `app-go.host_monotonic` 是 host Python 的时钟域；`app-work-began/done.uptime` 是 App 时钟。它们不能直接相减/平移成 trace 纳秒。已有 signpost 使用 trace 的实际时间基准，但 List 的零时间和格式精度仍限制逐事件绑定。
5. `G4AllocationsSmokeTests.swift:48–68` 的 signpost 包含 retained malloc、4 轮 malloc/free、每轮150ms等待和 `work-began` 的 JSON/文件写入；即使之后能全量划窗，它也不等同纯 malloc 工作。`work-done` 明确将 `instrumentedAllocationCount` 留 null，513/10MiB/4MiB 都是申请计划，不是仪器测量。
6. retained 块通过 `defer` 在 recorder 退出以后释放（`:51,73–79`）；本 trace 原本就不能证明这次 free。不能因末尾仍有2MiB而判泄漏。

只读查原 trace 的 RunIssues SQLite，存在一条 `Data stream: Time Mapping`，type=2、relativeTimestamp=0；私有类型意义未经公共契约确认，不能据此断言严重错误或本次数量差异根因。原 `form.template` 两处 literal `XRObjectAllocInstrumentLivingObjectsOnlyKey=1` 与 List 仅 live 的观察一致，但**不是可擅自改写的支持接口**；没有修改它或解析私有 `.oa` 记录来伪造生命周期。

## 5. 最小后续路径

**已完成的能力门槛**：录制 PID 正确、started/结束闭合、真实 XCTest 成功、非空类别统计/存活明细可程序化导出，以及真实 phase 标记。这些能力无需改系统权限，也无需重录一次相同烟测。

优先尝试现有新 clone 的 GUI 过滤，胜于先重采：实际 Statistics 已有5,456个transient，List却恰好只有persistent集合，构成显示过滤候选的实证。先固定全范围和实际内存类别，依次记录 All Allocations / Created & Destroyed（以当前版本真实控件名为准），各自另存并导出；核对应类别的live分布、行数和size合计、释放时间是否真的出现。保留选区、过滤状态、工具版本和新文件SHA。取得瞬态行只关闭“当前List隐藏瞬态”这一缺口，不能顺带关闭捕获完整性和峰值缺口。

**下一小步仍是导出语义验证，不是直接开正式五域采集**：在独立工作副本上，通过该版本正式支持的 Instruments 视图/导出方式确认 All Allocations、Created & Destroyed 与选定时间范围实际能否取得完整事件/释放时间；保存模式、范围、实际字段和输出。当前26.0 help 没有寿命过滤参数；不编造 CLI flag，不把私有存档键改值当支持方式。Apple 说明 Instruments 本体能查看分配/释放历史和按范围分组，但这不证明现有 CLI 明细已含全部事件。[Apple Analyze heap memory](https://developer.apple.com/videos/play/wwdc2024/10173/)

本机 Instruments 27.1 已安装，Info.plist 注册 `.trace` 为 `PFTTraceDocument`；CLI 已实际打开同源 clone 并导出。**本轮未打开 GUI，未验证 GUI 切换/另存后能否通过 CLI 保留过滤语义。** 不占用用户界面，不连接远端，不修改设置。如果后续授权 GUI/正式模板语义预飞，限一个已有 clone，保留原件；取得信息后再决定是否需要新受管 smoke 验证捕获起点。新的 smoke 必须检查已知操作在非零时间区间完整出现，不能只延时后默认通过。

若现版本只能导出全 trace 类别总数和末端存活列表，诚实替代为**对称、独立、严格阶段隔离的全进程汇总**，并明确包含启动/框架/观测开销；需要先解决开始捕获完整性才能用作比较。缓存容量和弱引用释放证据、native 的 PID 生命周期绝对 RSS/footprint 高水位可分别报告，却不能改名充当精确 phase allocation/free/peak。现有至少30对离散/3轮连续合同保持；没有追加900次启动或巨大采集框架，也没有免除 G4。

coordinator 将来最小修订范围应仅为：从真实 TOC 同时枚举新式 schema 与 legacy track/details；两种 row 结构分别取字段；保留 PID/run 校验、失败证据和清理；“非空可导出”与“阶段数量/峰值已验证”继续分两个状态。**本轮未实现该修订，也未开始 R1b allocation pilot。**

## 6. 收尾、复算和剩余状态

复算入口：

```sh
python3 /Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/alloc-smoke-r2-analysis/review.py
```

实际 exit 0：112 原文件不变；26.0 的6命令全部0；21输出SHA/size相符；140行 count/bytes 恒等式；19,619行List属性跨版本逐行一致；两signpost同值。分析脚本只读原件并在本 analysis 目录输出 JSON。报告所引用的精确输入与实际运行命令均有 SHA/argv/exit 保留；没有用模板列表或请求量替代实际 trace。

原 coordinator 的 cleanup 回执中，所跟踪 children 均不存活、目标 PID 不存活、trace 无打开者，合成 App terminate exit3发生于其已退出之后。**这不等于全部资源已清空**：主控后续发现 DTServiceHub PID45137 仍以原 job/source 为 cwd，队列因此保护 build/source；`alloc-smoke-r2-remote-cleanup-retry.json` 实际记录 retained。主控另已精确退役原 simulator；另任务仍在 build，未强杀共享服务。本报告保留该资源尾项，由主控管理，不操作其他任务或清理现场。

当前分项结论：smoke 的录制和基本导出能力已实证；job887 历史仍失败；phase 完整分配/释放/峰值、正式五域分配/native/真机指标仍待；没有全 G4 通过声明。
