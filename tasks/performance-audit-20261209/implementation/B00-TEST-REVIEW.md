# B00 测试准备与 A1a 独立验证设计

2026-12-09 · Test Engineer · 准备审查及获准的B00测试交付。已授权首轮为 B00→A1a→R1b→D1→D4→D5；初始阶段只写本报告，随后主控授权仅在d01隔离树追加独立B00测试类。生产源码未改；未运行编译、测试、App、模拟器或真机。

已重读主树 PLAN-v1.0、P0-BASELINE-PREDICTION、INVARIANTS-AND-VALIDATION，以及 cursor-project-adapter、test-engineer 角色、55 规则中测试/选择器/计数/缓存生命周期/宿主隔离/FL-338等适用条款。计划文件中的“尚未授权实施”是编制时状态；本轮授权以主控下发任务为准，不因此停工。下述B00三项已写在d01、待主控审读集成；A1a新增测试与hook仍属设计，未实施。

## 1. 可立即安排的最小 B00 清单

既有 `CuePhys` scheme 的 TestAction 是 Debug，同时含 `CuePhysTests` 与 `CuePhysUITests`，没有只选下列方法的默认配置。必须显式指定方法，不执行整个文件或整个测试类。

| 实际 selector（不带括号） | 真正定义位置 | 已读内容与边界 |
|---|---|---|
| `CuePhysTests/V80AimBaselineTests/testStrikeAndFirstContactEvidence` | `CuePhysTests/TrajectoryRendererTests.swift:5–59` | 真实 `simulateFree`：横塞 -0.85/0/0.85、弱杆、无球、先库后球、首碰其他球；已有原始 JSON XCTAttachment。不是用户历史盘面，也不证明固定输入多次完全一致。 |
| `CuePhysTests/V80PredictionDisplayTests/testActualFirstBallAndCushionBoundaryAreIndependent` | 同文件 `:197–210`，类声明 `:67` | 真物理证明首库分界和首球接触是两个事实；兼容旧 strikeDirection=nil。 |
| `CuePhysTests/BankKickSolverOptimizationTests/test_recorderLookupPreservesInsertionOrderBoundariesAndSnapshots` | `CuePhysTests/BankKickSolverOptimizationTests.swift:397–420`；类 `:6` | 空、单帧、重复时刻、无序、NaN/±Infinity，按原 first(time>=query) 或 last 对照；追加后已取出的字典值快照不变。没有跑 Bank/Kick 搜索。 |

建议本轮 B00 **3 个既有方法＋以下 3 个独立新方法＝预期 6 个**；原实现至少重复执行两次，逐 selector 保留结果。重复运行的实际数应按每个 result bundle 独立核对，不能用总计抵消漏项。不需要为 B00 跑全物理/全 UI/全渲染套件。

### B00新增类与方法（已写d01，尚未编译/执行）

已在d01既有 `CuePhysTests/TrajectoryRendererTests.swift` 文件末新增独立 `PredictionDerivedBaselineTests: XCTestCase`，只用 `ShotPrediction` / `TrajectoryRecorder` 值和真实 computed properties，不创建 scene/VM，不继承该文件其他类的测试；原文件内容完整保留为字节前缀。没有把方法放进 `TrajectoryRendererTests` 或 `PocketGeometryInjectionV63Tests` 的 extension。

1. `CuePhysTests/PredictionDerivedBaselineTests/testOriginalDerivedFactsRepeatExactlyForFixedFixtures`
   - 建立下节的确定性合成夹具；每份分别读取 `firstCueImpact`、`cueRouteBoundary`、`cueRouteSections`，将每个字段转为不可变比较值。
   - 首次作为原实现基线；N=1/2/240 次消费后逐字段精确一致；每次用相同输入结构，避免随机 UUID/时间戳混入比较。
   - 碰撞夹具必须先断言确实存在母球球碰/库碰、P>1、boundary 非 nil、路线实/虚段符合预期；空路径/无碰撞夹具另列，不能以早退冒充压力覆盖。
   - 保存 `Float.bitPattern`（CGPoint转换为对应CGFloat/Double位表示）及 optional 是否存在、ball name、数组长度和原顺序；包含 -0 与 NaN 时不能只用普通浮点 `==` 或 JSONNumber。B00 原实现重复必须同编译器/配置，不能跨架构用未定义宽容阈值。
2. `CuePhysTests/PredictionDerivedBaselineTests/testDerivedComparatorRejectsControlledDifferences`
   - 同一基线先自比较 true，再各自仅修改：首碰 ball name、time/center/targetCenter 一个分量、nil↔非nil、boundary 一个分量、solid/dashed 顺序或删一个点；每个都断言比较器返回 false。
   - 这是一组成功的负控制断言，不故意令 XCTest 套件失败，不删除旧断言，也不更新 reference 来掩盖差异。
   - B00 本批比较器只声明覆盖派生事实/数组；不能因此宣称已覆盖全部排名/恢复协议。D1/D4/D5在自身批次补业务比较器。
3. `CuePhysTests/PredictionDerivedBaselineTests/testConcurrentSampleAccountingHasExactCountsAndDetectsExtraWork`
   - 用真实`PerformanceProfiler.recordSample/measureSample/callCount`，独立UUID命名空间，`DispatchQueue.concurrentPerform(iterations:256)`同label并发累计，两个已工作label各256、未工作label为0；再追加一次recordSample，应能区分256与257。
   - 不调用共享起点begin/end，不reset全局profiler；sample毫秒值是明确标记的合成输入，不当性能时长。真实measureSample只检查本地计数和非负末次样本。
   - 要求生产DEBUG且非CUE_SCRATCH_QUIET；配置不符直接断言失败，不以skip通过。该项只证明现有计量基础可用，不证明A1a热点实际次数。

## 2. 最小但有反证能力的夹具

真实输入证据与合成兼容夹具分开记录。合成夹具测纯派生语义，不冒称合法球形或真实物理生成。

| 夹具 | 建立方式与必须拒绝的误实现 |
|---|---|
| 空、单点、无事件曲线及闭合曲线 | `cuePath` 空/单点/3点/返回起点；无母球碰撞时 solid=原路径、dashed=[]，曲率或重访位置不能制造碰撞。 |
| 201点实际分段 | 确定性直线路径201点，中间母球库碰，recorder为cue在事件时刻提供边界；另放后续球碰并给目标帧。先证明路径进入200段循环；201点×240消费只作为计数夹具规模，不是测得48000次。 |
| 首库与首球独立 | 事件第一项非cue事件，再cue库碰，再cue撞 `_5`；记录实际 boundary与firstCueImpact；不能拿第一球碰代替首库分界，不能用选中 `_9`替代真实 `_5`。另保留现有真物理 selector。 |
| 时间顺序/同时间 | 输入事件故意乱序、两球碰同时间但数组顺序不同；完整 oracle沿当前 `events.sorted { time<time }`，不能自行加name排序。非finite旧事件和frame单独比较原实现，不额外清洗。 |
| recorder缺失/缺cue/缺目标 | 无recorder且firstContact有/无、recorder只缺target、cue记录缺失；分别证明fallback firstContact、targetCenter=nil、route末点等现行结果。首个cue球碰无center时当前代码直接返回nil，不能跳过改找下一次碰撞。 |
| 重复点/等距段/分界在末端 | 重复零长段、离boundary距离相同的两段、分界与末点距离小于原1e-7；保留 `<` 的首个最小段取舍、边界插入与末端清空虚线。 |
| recorder持续可变 | 同一 `TrajectoryRecorder` 先只放事件之前的frame，读取facts，再追加事件时刻/之后的frame重新读；第二次可改变center。另用同一recorder但不同cuePath/events/firstContact的两个prediction，证明指针本身不足为身份。 |

对应原实现：`TrajectoryRenderer.swift:18–77`；`TrajectoryRecorder.swift:305–330`。后者是lower-bound，不是时间插值；重复时刻取第一个，非单调或非finite frames回到插入顺序linear查询。直接复用已有 recorder lookup 测试，无需重新“优化”查询。

## 3. A1a 接入后必须新增的验证

### 3.1 缓存身份与生命周期

拟新增测试建议仍单独类/文件，不让旧输出镜像测试充当接入证明：

- 同一已发布完成结果重复消费，facts/CGPoint值一致且只派生一次；当前方向、特写开关、ghost风格和辅助可见性在消费时仍立即生效。
- 同值输入产生**新发布结果**、相同recorder指针对应不同events/path/firstContact、事件后继续append三类反例。仅在明确的不可变发布所有权下允许缓存；对可变/旧裸prediction接口保留正确fallback。若候选不能证明发布后不再修改，阻止复用，不把弱引用地址或输入方向当结果revision。
- A在途→B→A、旧结果晚到、无解、清桌后同坐标重建、换目标/袋/模式、离页/后台、resume、换板：结果、缓存和节点同时失效/重建，不能只断言节点隐藏。
- 无新结果但当前瞄准改变：minimal保持当前方向；core/full继续旧完整物理参考固定亮度，旧结果不能授权出杆。`currentSolvedShotForDisplay`与`matchesPreviewContext`不能合并成一个宽松判断。
- 原始 `ShotPrediction` 结构体复制仍共享recorder；若缓存存于新发布包装，必须测试包装与原始结果分离的所有权事实，并验证未接入消费者仍用兼容computed properties。
- 宿主仅持有当前可显示结果及必要在途结果；连续发布100/1000份后无历史字典增长。不要只检存活key数而漏看闭包、livePreviewShot和solvedShot对长数组的额外持有。框架延迟释放与App持有分别记录。

### 3.2 真正工作计数，不以外层调用数替代

B00冻结原输出、negative control并验证现有并发采样计数；**原项目当前没有本链分段/排序命中计数，尚不能宣称实测减少**。A1a新增作用域清晰的测试诊断时至少记录：发布身份、derived build次数、event sort次数、hasCollision访问次数、实际segment loop次数、CGPoint转换点数、cache hit/miss/失效、宿主调用入口。计数需局部/请求归属；不要复用并发同名begin/end计时。

- 单独纯派生夹具：有碰撞、P=201、N=240，原 loop预期 `(P−1)×N=48000`，候选预期 `200`。这必须由真实loop hook观测，不是把公式直接填结果。
- 原代码的 `cueRouteSections`与`firstCueImpact`各自可能排序；常见可查cue frame路径两次排序，缺recorder时boundary调用firstCueImpact可多一次。计数按实跑分支登记，不能固定写“每次只sort两遍”。
- 无碰撞时segment计数原/候选都应0；“ghost被关/closeup不存在/minimal”等场景不得误认为都进入分段。未命中与失效首次成本仍存在。
- 实际宿主：`PositionPlayViewModel.refreshFreeAimOverlay:2031–2065`几何key命中后仍进入`refreshFreeAimPrediction:2069–2115`；有snapshot且非minimal才会分段转CGPoint，而首碰事实在其后独立读取。选已完成真物理、近区/拖动条件，断言`closeupSnapshot != nil`与可见辅助，再连续输入。不得注入预设可击打结果证明正式UI可达。
- `refreshShotAssistVisibility:694–722`可复现同一结果的真实重绘消费者，但会清重画并重新计算几何，不能将它的全部成本或其调用数当普通持续输入成本。可以作为第二个真实消费入口验证缓存，不用它取代拖动路径。
- 同一次生产路径读取可能包括draw/closeup/ghost多处；必须记录调用分布，不能将helper N次微基准计数直接当整页N次。`solveRequests/livePreviewDeliveries`已有DEBUG计数只证明求解/交付，不证明派生次数，更不是FPS。
- 负控制：测试诊断故意绕过缓存或让派生多执行一次，计数断言必须能识别；恢复候选后再测。不改变正式开关、24Hz启动策略或画质参数。

### 3.3 精确已有 A1a 回归选择器

在上述B00三个既有方法外，建议加入下列12个方法；合计**15个既有selector**，另计实际新增方法数。下列均已核类作用域及方法正文，不按文件名猜测。

`CuePhysTests/V80PredictionDisplayTests/`（`TrajectoryRendererTests.swift:68–194`）：

1. `testPositionPlayUsesRecordedDirectionAndStyleNeverResolvesAgain`
2. `testPhysicalContactAndDirectionRemainDistinctAcrossSpinAndDetails`
3. `testNoHitStillDrawsCueAndNeverPlacesGeometricGhost`
4. `testLoupeRingChoiceDoesNotRemoveTargetReferenceOrContactMarker`

`CuePhysTests/ContinuousTrajectoryPreviewTests/`（`PositionPlayFreeAimTests.swift`，类声明3095）：

5. `testSlowPhysicsRetainsVisiblePreviewAndDeliversDuringInput`（3298）
6. `testSlowPreviewCancellationRejectsLateDelivery`（3325）
7. `testMinimalAimLineKeepsLatestInputAcrossLatePhysicsDelivery`（3341）
8. `testFullTrajectoryDoesNotAlternateWithInputDirectionLine`（3372）
9. `testContinuousPreviewReplacesHitWithNoHitAndKeepsFinalRoute`（3386）
10. `testSlowPreviewModeChangeRejectsEarlierFreeShot`（3401）
11. `testContinuousDirectionDeliversAndClearRejectsLateResults`（3435）
12. `testSelectionAndLeavingInvalidatePreview`（3460）

补充意义：连续类的makeVM:3102–3113经真实setup/摆球/freeAim/solve，不注入fake prediction；ready为15秒有界predicate。slow测试目前用delay+sleep构造交错，仍要从实际启动/交付计数证明晚到分支发生，不能把sleep结束视为worker已进入。新计数测试使用已存在ready风格的状态屏障，不放宽超时/丢断言。

这些是VM/SceneKit宿主验证，**不代表每日和FreePlay真实页面已验收**。A1a还须按实际接入页验证每日、编排FreePlay/动作试打，覆盖三档、2D/3D/临时俯视、特写开收、ghost及输入持续阶段；这属于后续原生G3，B00不为了凑覆盖启动UI矩阵。已查到UI候选 `DailyAdaptivePanelUITests.testP01DisplayMemoryAndCloseupDismissal`、`TablePreferencesUITests.testLocalTrajectoryHiddenMemoryAndGlobalSameDetailUnhides`（后者定义在DailyStandardFreePlayUITests.swift，不按文件名推类）。主控补核前者要求DAILY_ADAPTIVITY_DIR外部证据目录，不能裸选。本轮未逐条读其setup/导航/写入，不列已准入selector，不可直接声称覆盖A1a。

## 4. 副作用审查与执行边界

- 上述B00三个方法不直接写仓库、网络或数据库；V80Aim输出XCTAttachment到xcresult。另两个内存对象测试没有显式产物写入。**宿主App仍有启动副作用**，不能据方法纯就称整进程无IO。
- `CuePhys/App/CuePhysApp.swift:9–46`默认初始化FirstRunProfile、CurrentOwner、auth/同步/通知及磁盘ModelContainer；`-v50.inMemoryStore`只替换数据库，不能独立证明身份/网络已隔离。只用受管隔离测试容器，不在用户已登录真机跑。本子任务没有创建/占用任何设备。
- `ContinuousTrajectoryPreviewTests.makeVM`没有setUp/tearDown隔离全局偏好；`AngleTrainingScene.effectiveTrajectoryDetail:51`在无tablePreferences时读`UserPreferences.shared`。新增fixtures应显式page-local trajectory/ghost偏好，避免依赖前一测试留下的状态。不要为了测稳定改变用户全局偏好。
- VM setup会加载实际scene、资源缓存并启动求解；清理应按既有`suspendAuthoringActivity()`后`clearTable()`，不能边测边省略真实摄像机/辅助。V80 styles测试还调用play，会碰ShotAudioScheduler singleton与SceneKit动作；单进程串行避免和其他音频/输入套件混跑。
- 已核`BoardMemory.swift:20/57–87/107–120`：默认active=false，`begin`才观察/写入，save有active/writer guard；上述makeVM未调用beginBoardMemory。因此不能说这些VM方法必然写球形档，也不能外推真实FreePlay宿主不写。若后续接入memory测试，已有`BOARD_MEMORY_TEST_DOMAIN` DEBUG临时目录入口；不改真实保存时序。
- **禁止整文件运行作为这批最小验证**：`TrajectoryRendererTests.swift:630–647`的TableAssistSurface测试从#filePath写`output/3d-v63/W03/footprint-r1`；`:1526–1564`等PocketGeometry类写绝对output视频目录，且有大量真实空间物理/导出。`PositionPlayFreeAimTests.swift:2211/2601/2644–2701`含JSON证据写入，后部批量重录还读写序列文件。这里是选中方法所需的风险说明，不是全仓写盘清单，更不立全量零diff门禁。
- `CuePhys` TestAction默认Debug；若需Release G4另冻结配置与二进制，不能用Debug耗时宣称Release收益。当前只准备选择器和对照。
- 已核Makefile:15/27的ONLY_TESTING是单项；多项用独立`-only-testing:target/class/method` argv（TEST_SELECTOR入口），实施时先静态核argv。结束读取xcresult逐项Passed/Failed/Skipped/实际数，0或意外skip拒绝；不只看xcodebuild退出码。设备、构建和空间调度统一由主控安排，本子任务不另开构建树。

## 5. macOS harness 与现有 XCTest 路径

**首选现有iOS XCTest路径**：已有生产类型、真实simulateFree、宿主/依赖齐全，按上面6项跑B00，再加入A1a的实际路径诊断。项目`project.pbxproj:5399–5650`使用iphoneos SDK，CuePhysTests有`TEST_HOST=...CuePhys.app/CuePhys`；不能假设直接`-destination platform=macOS`就支持这些宿主用例。

**可准备纯macOS派生harness，但当前没有本链现成可直接运行的脚本**：本轮实际读到`scripts/camera-v74/run-pure.py`是可复用的macOS XCTest编译/执行计数范式，明确只抽pure camera类，并依赖其专用`output/camera-speed-diagnosis-20261126/constants.swift`。它不是A1a harness，也不能原样用于本批。

若主控希望先无模拟器获得派生对照，可新增独立外部临时harness：

1. 从冻结SHA的`TrajectoryRenderer.swift:1–78`精确提取原ShotPrediction extension，记录输入段hash；只为纯数据定义最小ShotPrediction/event/frame接口。recorder查询使用原`recordFrame/stateAt`精确语义，或以已生成查帧结果函数输入。不得手抄一个“等价新算法”充当旧oracle。
2. 用Foundation/SceneKit/simd及macOS XCTest编译，不依赖UIKit、完整AngleTrainingScene、App Bundle或真实存储。A1a实现若拆出可编译纯值helper，harness必须调用实际candidate源文件；不能测试一份第二实现替代生产。
3. 输出每fixture位表示、negative-control结果与实际执行数；编译日志、退出状态、输入/抽取源码SHA全保存到显式任务证据目录。原文件保持只读；不使用#filePath推导产物位置。
4. 这可证纯派生算法G1，**不能证生产类型所有权、VM接线、真实计数G2、App构建/页面G3或性能G4/G5**。最小定义/抽取会弱化类型集成，故仍需现有XCTest。当前未编译，不能称该harness已可运行/通过。

因此最小落地方案是不再扩研究脚本：在既有文件追加上述三项独立B00测试，与三个已核selector串行执行；A1a生产落地后补真实hook及上列15项既有回归。

## 6. 当前核实身份与交付状态

本轮读取时HEAD=`c9a35029451b7648a63532272dfed29173fceeea`。以下为当次文件SHA-256（实施者动文件后须按新身份复核）：

| 文件 | SHA-256 |
|---|---|
| CuePhys/Core/Scene/TrajectoryRenderer.swift | `4258dc35ee3ead9b71b33bea286ad9a03c55b693624a41014be54e308dc9921b` |
| CuePhys/Core/Physics/ShotPredictor.swift | `26cf951ac696cb9e4a521c16902cfdd137851c7cd1b815ae502163024bd76836` |
| CuePhys/Core/Physics/TrajectoryRecorder.swift | `511525e2805f60f09c1fe0fd34ae5946cad39ff62b30f5676d5197b63bde3a9a` |
| CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift | `eb2aebd5446d5dd7f6ff3a0415f34bd857b4603374bec92f82e96cb0f47417bc` |
| CuePhysTests/TrajectoryRendererTests.swift | `048d9ba535919973058616a10516b152061b53c9226f89ca0ebe7a373db50f01` |
| CuePhysTests/PositionPlayFreeAimTests.swift | `f395c33e010fdcdc1814a2a8f11e0a3772d33833ebc30c87c1dc404e42824523` |
| CuePhys.xcodeproj/xcshareddata/xcschemes/CuePhys.xcscheme | `df9eecdc3c3be340f5a80d9583cf093150f6efcefc27c361061282255dc90500` |
| scripts/camera-v74/run-pure.py | `4f6a392d4b3329ca8b483c78a0a325644fde420b2dc1275a8412092cb27a2dd4` |

## 7. 新增测试预飞及正式交接

主控追加授权后，仅修改 `/Users/song/.codex/worktrees/cuephys-performance-audit-20261209/d01/CuePhysTests/TrajectoryRendererTests.swift`，末尾追加独立 `PredictionDerivedBaselineTests`（243行、3方法）。未修改生产、工程配置或其他测试；主树测试文件未由本子智能体改动。

- 完整diff读取：`git -C /Users/song/.codex/worktrees/cuephys-performance-audit-20261209/d01 diff -- CuePhysTests/TrajectoryRendererTests.swift`。遵守限定写入，未另建patch文件。
- 原冻结文件全部字节为候选前缀：静态核验true；原测试未删改。`git diff --check -- CuePhysTests/TrajectoryRendererTests.swift`通过。
- 只此一个tracked路径改动；候选文件SHA-256：`fbf2a7041a185adf657aa40baa2449fe039b8dd3a6ca0fb7392a6b94bd34f067`。
- 新类包含16组合成兼容夹具、N=1/2/240重复读取；显式assert真实派生分界/首球/201点的非空实虚路线，输出Float位模式XCTAttachment；读取真实computed properties，没有复制派生算法。另有同recorder追加frame后raw facts改变的所有权反例。
- 位比较器覆盖首碰身份/时刻/坐标/optional、分界、路径次序/缺点/段互换，以及NaN payload和signed zero；变异反例都是正常成功断言，不故意留红套件。
- 第三项真实调用现有profiler的并发采样接口；没有把此计量基础验证当作循环成本或App性能结果。
- 无Swift parse/typecheck/build/运行输出；静态检查不是编译通过。主控独立审读后单文件集成，统一冻结提交到受管Mac mini队列；不多树重复构建。

主控交接反馈：三项已独立审读并收录主树，`swiftc -frontend -parse`通过，已冻结`b00-r1-source`并准备提交Mac mini作业`perf-wave1-b00-20261209-r1`，预期6项。以上parse/作业信息来自主控反馈，本子智能体未执行或读取其运行产物；类型检查、运行及结果验收仍待主控报告。

交付状态：测试设计、源码追加与静态预飞完成；新增测试=3，本子智能体实际执行=0，运行结果未确认，覆盖率未测，生产改动=0。主控负责串行运行与独立验收；本报告不替代测试产物。
