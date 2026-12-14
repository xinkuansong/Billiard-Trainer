# G4 Allocations 显示切换实验：明细集合与下一能力验证

2026-12-09，QA Reviewer。承接 [smoke r2 审查](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/G4-ALLOCATION-SMOKE-R2.md)，不改旧报告。本轮仅写本报告和 `output/performance-wave1-20261209/alloc-smoke-r2-gui/analysis/`；没有 GUI、远端、录制、App、构建、内部 archive 写入或正式代码变更。GUI 操作由主控完成；本报告独立读取保存后的 trace 和实际 XML，在**另一个完整副本**上离线导出 TOC / Statistics / signposts。

**显示过滤假设已获部分实证：切 All Allocations 后，旧 trace 实际导出了5,260条已消失对象明细；它们原先并非全部未记录。但当前5,523行仍不是统计中的25,075个对象，不能据此宣布全部阶段分配已取得。** 原始 capture 文件未变，当前还缺捕获起点和时间语义验证、196条统计瞬态对象的明细以及 free-time。建议下一步优先验证录制版已有 `--launch` 能力，保留实际已知序列的捕获完整性检查，不靠增加 sleep 猜就绪。

## 1. 实际实验和文件身份

主控报告的真实操作：本机 Instruments27.1 打开全新原 trace 副本；popup由 Created & Persistent 切至 All Allocations；Detail从 Statistics 切至 Allocations List；未拖选区，Cmd-S保存，Cmd-W关闭。随后 exact同XPath导出 `all-allocations.xml`，exit0。本审查没有重做这些操作。

独立核验：原证据112文件仍等于远端封存SHA；GUI保存副本仍为112文件，相比原件只有4文件变化：`form.template`、`UI_state_metadata.bin`、`Trace1.run/RunIssues.storedata`、`corespace/MANIFEST.plist`。特别是实际分配存储 `Trace1.run/event_data_45100.oa` 的3,674,112 bytes/SHA完全不变。由新副本取TOC/Statistics/signposts的3次CLI导出都exit0；审查前后GUI trace112文件逐个SHA不变。

只读存档元数据与操作一致：当前视图对象的 `LivingObjectsOnlyKey` 从1变0、`detailIdentifier`从Statistics变Allocations List；另一个instrument配置对象仍为1。`UI_state_metadata`中实际窗口属性为selectedTimeRangeStart=0、selectedTimeRangeEnd=-1、trackTimeOffset=0。只登记这些literal值，不把私有枚举或-1语义当公共契约；没有改动它们。RunIssues仍只有原来的 `Data stream: Time Mapping`，未发现新记录，也不从其type=2推断错误原因。

原始输入/导出argv/exit与SHA见 [inputs-sha256.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/alloc-smoke-r2-gui/analysis/inputs-sha256.json)；完整文件差异、数量复算见 [display-experiment-summary.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/alloc-smoke-r2-gui/analysis/display-experiment-summary.json)。以下数量来自完整XML逐行解码和集合比较，并非把工作请求数写作仪器输出。

## 2. 三个集合不能混为一谈

新的 All Allocations XML有5,523行，identifier各自唯一，**5260行live=false、263行live=true**；size合计3,518,672 bytes。字段仍为address/category/live/responsible-caller/size/identifier/responsible-library/timestamp/thread-id/index，带27.1导出的backtrace；仍没有free/deallocation-time或事件操作类型。

| 集合 | 数量 | size/bytes合计 | 与其他集合的实证关系 |
|---|---:|---:|---|
| 原Created & Persistent列表 | 19,619 | 5,274,736 | 恰等于原Statistics的persistent统计 |
| 其中timestamp=0的存活条目 | 19,356 | 5,256,480 | 新All列表全部不含这些identifier |
| 其中timestamp非零的存活条目 | 263 | 18,256 | 与新All的全部live=true行逐identifier、逐字段相等，仅index重排 |
| 新All列表的live=false | 5,260 | 3,500,416 | 恢复了原live列表隐藏的瞬态明细 |
| 新All列表总计 | 5,523 | 3,518,672 | 非零时间集合；并非19,619加上所有瞬态 |
| Statistics瞬态统计 | 5,456 | 5,610,880 | 比新false集合多196条、2,110,464 bytes |
| Statistics总计 | 25,075 | 10,885,616 | 精确等于零时间存活 + 新All集合 + 上述未对上差额 |

GUI保存后再导出的Statistics **134类别的全部字段与原本机27.1导出逐项完全相同**，包含All Heap & Anonymous VM的25,075总数/30,531 count-events。没有因切显示而把真实统计变成5,523；也不能把count-events改称allocation次数。录制版本26.0额外6类别的差异沿用旧报告，不混合两版全集。

196条瞬态差额逐类可复算，主要是Malloc16KiB的128条/2,097,152bytes，另68条/13,312bytes分布于32、48、64、96、128、256、16、272 Bytes、autoreleasepool和1.5KiB。完整差额表在 `category-differences.json`。

这支持“显示All模式区分零时间存量与录制期间创建对象”的**候选解释**，但没有196条对象自身的创建/释放明细，不能把它们直接补造为时间零事件或已确定的某一轮操作。统计有瞬态信息不等于当前CLI可导出完整时序；表名All也不保证所有初始存量纳入列表。

## 3. 已取得的时间证据和限制

原signpost两行解引用后全字段不变：PID45100、ID2、G4AllocationsSmoke，Begin661,094,166ns，End1,270,934,833ns，间隔609,840,667ns。

新明细格式时间范围为 **0.988914–6.796017秒**，没有零时间行。TOC仍记duration5.598359s，原start/end日期未变。有**1,066条/181,328bytes**的格式时间数值超过TOC duration，旧persistent列表也已有这些尾部存活条目。这不是GUI新增录制的证据；底层分配文件未改。当前未确认它代表停止缓冲、legacy时间起点差异或其他导出语义，不能自行减固定offset或裁掉尾部使结果“吻合”。

若机械地把格式时间解析为纳秒并套signpost闭区间，会选出613行/2,516,128bytes（604false、9true）。**这只是可复算的数值筛选，不是已验收的phase allocationCount/bytes**：最早明细晚于begin327,819,834ns，初始集合不全；时间基准/尾部异常仍未闭合。最近一条明细距end7,167ns，微秒显示舍入本身不足以解释大范围缺失，也没有凭舍入扩容差。

16KiB的真实明细现在有**128条、2,097,152bytes，全live=false**，时间1.117397–1.118155s；128条backtrace都实际包含 `G4AllocationsSmokeTests.swift:60` 的malloc调用。它们落在signpost数值区间内，证明这128次任务调用确实被记录并可定位；当前没有每轮ID，不能断定属于第几轮。

仍独立保留三种口径：源码请求512个16KiB块；Statistics瞬态256；新明细128。不能以这三者任一个替换另外两个。2MiB块在新All列表中为0行；旧列表唯一2MiB条目时间零、无有效调用栈，仍未证明就是任务那一块。新显示过滤并未关闭这两个缺口。

因此当前可用的是“实际导出的分配条目及其格式创建时间、末端live状态和部分调用栈”；不可用的是完整工作阶段出生集合、精确free时间、phase末端cohort存活、峰值新生cohort/live heap。live=false只说明导出状态下不存活，不能定位何时释放。

## 4. ‘started早于完整malloc观测’怎样验证

这仍是**待验证假设**，不是已定根因。符合该假设的证据包括：signpost先出现、2MiB进入零时间集合、统计256与新明细128的分层、首条新明细晚于begin。但显示/初始化/legacy时基同样可能影响表示，不能凭这些现象认定OS或Allocations已丢失恰好前两轮。

最小验证应改变录制入口并核已知事件，而不是修改产品或加固定等待：

1. 核`--launch`是否能使Allocations在任务App执行前配置；与当前“XCTest已经运行到ready后再attach”对比。
2. 同一个任务载体、同一已知块序列、同一C sink和Release配置，在可行时各做一次launch和attach能力对照。只跑launch若证实完整，仅能证明launch可用，不能单独证明attach缺口的全部原因。
3. 每轮边界实际signpost，固定容量记录每个返回地址、round/index、请求size和释放序号；结束后一次导出。用这些收据做**预期序列匹配**，不是把收据中的请求数当仪器实测数。地址复用必须连同轮次和时间/事件身份匹配，不按地址全程去重。
4. 全部4×128+1返回块必须在实际instrument输出中找到唯一对应，size和顺序合理，最早操作不能再只有时间零库存；每轮signpost成对，开始/结束窗口无缺失。若某指标取不到就失败/未证，不补计划值。
5. 若要证明释放，所有待验块须在trace停止前实际free，并有释放结束的phase和完成回执。现smoke的retained块在recorder退出后才free，其历史证据不能补救。即使任务收据证明free执行，没有instrument free-time仍不能报告精确free时刻/峰值。

前述128条真实调用栈使“编译器完全删除了全部malloc”不成立；未观察到的384条是否进入仪器，仍须事件匹配。现C sink位于独立C文件，读首/末字节并写volatile变量，项目LLVM_LTO=NO；继续保留该边界和memset，不换成只计算请求字节数的替代工作。

## 5. 录制版已有launch接口与最小task-only提案

已完整读取**实际录制机26.0帮助原件** `alloc-smoke-r2-evidence/evidence/xctrace-record-help.log`：

```text
--attach <pid|name>                 Attach and record process with the given name or pid
--launch -- command [arguments]    Launch process with the given name or path
--notify-tracing-started           Send Darwin notification ... when a recording has started
```

该Apple工具自己的例子直接包括：

```sh
xctrace record --template 'Allocations' --env KEY=VALUE --launch -- MyApp.app
```

故launch是现有支持入口，值得优先小范围验证；help并没有保证每个instrument初始化完成时间或XCTest启动兼容性。Apple官方资料也以由Instruments启动录制来观察分配/释放历史；这只是方案依据，不替代本环境的实际验证。[Apple Analyze heap memory](https://developer.apple.com/videos/play/wwdc2024/10173/)

当前task App的`CuePhysApp.swift`只是Color.clear，实际work在 `CuePhysTests/G4AllocationsSmokeTests.swift`。**直接launch现App不会执行该XCTest。** 不用修改xctestrun环境、注入私有变量或伪称App启动等于测试执行。若确认已有XCTest托管无法被该入口直接启动，最小替代是纯task合成App：把同一已知块工作和C sink接到明确的task启动参数/nonce，保持独立bundle ID，没有任何正式业务模块。

仅提案，不编写采集器/补丁：

- 只改新task工程的App工作载体、C/桥接归属、coordinator入口和结果合同；继续普通队列FIFO、独立冻结源、独占租约、空间守卫和既有清理。无新通用runner，无共享DerivedData，无malloc interpose/hooks，无私有archive字段修改。
- coordinator先armed started通知，再 `xcrun xctrace record --template Allocations --device <该任务租约UDID> --time-limit 5s --notify-tracing-started <唯一nonce通知> --output <新trace> --launch -- <已核安装的任务App路径>`。这是**待执行命令形式**；26.0在该模拟器接受的目标路径、实际PID、可执行文件与ready回执必须实查匹配，不预判成功，也不静默退回attach。
- App首先输出PID/nonce/bundle/work版本ready并等待已有mailbox；host须同时看到真实started通知和当前PID ready，才发go。双屏障防错目标/错生命周期，仍不视为malloc初始化充分证明，完整性由上述已知序列实际捕获检验。
- 原4轮各128个16KiB+保留2MiB、memset、C sink保持；已有150ms间隔只属于已知寿命工作，不能被解释为等待仪器就绪。新增地址/ordinal收据使用工作前固定容量的非Observable存储，每轮静态signpost；work中不加JSON/文件IO/动态大数组/调度等待。只在阶段后写一次真实完成收据。
- 刻意保留块在新的明确release阶段结束前free，release回执在停录前；coordinator等待原有正常退出/封存/TOC/导出，并检查所有任务进程。5s仅是上限，若工作未完整结束则失败，不为成功任意加sleep/改计数。捕获后仍通过已验证的正式显示模式取得实际行，不修改内部键。
- 产物明确叫**环境能力验证**，不是XCTest通过，更不是CuePhys五项实现通过；原XCTest1pass历史保持。原/候选正式至少30对离散/3轮连续要求不减。

## 6. 最低G4指标与停止条件

下一步须至少证明**真实allocationCount/allocatedBytes**可按实际phase可靠取值，配合原生App真实的PID生命周期绝对resident/physical-footprint高水位。后者不能相减成局部峰值；它与堆分配是不同指标。计数/字节读取窗口、初始存量处理、请求/实际allocator大小、地址复用和同进程其他线程开销均须有明确口径。

若launch已知序列仍缺失/零时间、相对时间无法绑定，或显示恢复后依旧不能保证完整条目，就停在“能导出部分实际分配”，不进入正式五域allocation pilot。已有600对Release时间样本、容量/释放证据不能消除这个门槛。

free-time缺失意味着精确freeEventCount/区间heap peak仍应为不可用并说明原因；不能把synthetic自己报告的free调用数冒充仪器结果，也不能把末端live集合当峰值。native绝对高水位是已定最小峰值路径，不将缺少逐free事件变为额外900次启动或新采集框架要求，更不降低allocationCount/bytes和native真实峰值要求。

复算：`python3 output/performance-wave1-20261209/alloc-smoke-r2-gui/analysis/review_display.py`，实际exit0。完整读并验证5523行、所有196差额类别、263共同存活行、19356零时间排除行、128条真实调用栈；原/GUI trace各112文件未被本审查改变。当前仍为诊断与提案，没有新增collector、任务运行或全G4通过声明。
