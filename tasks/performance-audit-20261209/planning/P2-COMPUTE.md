2026-12-12 W19已保留：[结果](../implementation/DAILY-3D-WAVE19-20261212.md)。球对查询16球状态读取240→135；优化Debug固定完整搜索cold−10.64%/warm−10.72%，四控制p95过门；seq957两新测试与三Daily完整对照通过，精确集成、资源收尾。非整次求解或真机收益。

2026-12-12 W18已拒收：[结果](../implementation/DAILY-3D-WAVE18-20261212.md)。主体实际K=2，cold−0.49%/warm+1.74%未达门；seq956两新测试与三Daily完整对照通过，主树未改、资源收尾。

# P2 计算域实施卡（来源草稿 v1.1）

本文件是[总方案 v1.0](PLAN-v1.0.md)的分域实施卡；总排期与共同验收以总方案为准。2026-12-09；状态：主控已审阅收录，仅方案、未实施。它把既有发现重组为实施候选，不授权本轮修改生产代码。现行事实入口为主树 `tasks/performance-audit-20261209/CURRENT.md`、`efficiency/REPORT.md`、`efficiency/E02-COMPUTE.md` 和 `efficiency/FINDING-MAP.csv`；冻结生产基线 `c9a35029451b7648a63532272dfed29173fceeea`。本轮只编写本文件与 `P2-ANCHORS.json`，没有构建、运行测试、启动 App、操作设备或数据库。

已全文读取 `.cursor/skills/issue-collection-restructure/SKILL.md`，按真实依赖和一次会话可完成并验收的粒度拆分；未调用执行技能，未新建工作树，未选择新模型。所有新 helper/类型名在下文均为**拟新增**，不冒充已存在组件。

## 需求回显与不可改变的效果

1. 继续沿用当前会话模型并行规划，计算量/效率优先，真机采样后置。
2. 现有功能与效果全部保持：物理参数、误差阈值、事件/模拟时长预算、候选范围与访问顺序、路线排名、题目准入、评分算法/精度、播放、音效、恢复、成绩与额度事务不变。
3. 立即可用效果不得通过新增等待/空白/分批闪现换取效率。不能先显示少量结果、再补齐 catalog 而冒称等价；不能把原完整回放/声音延到第一次点击才准备。
4. TP15 当前合同是固定亮度、同上下文最近完整参考、整组同步替换、执行严格匹配最新完整意图；自由“瞄准线”档位继续显示当前输入方向。取消仅针对离页、账号/会话/球形/模式/目标等失效上下文或已明确撤销的完整反解；**不因每个有效输入取消正在生成的同上下文参考，避免饥饿**。保留单飞＋最新 pending、图谱15Hz和各页既有门控。
5. 每日连续手动方向通常走 `freeAim→simulateFree`；近库96候选属于 pocket 分支，杆末推荐属于盘面边界。三者分别测试，不混称“每日每次拖动”。
6. 未证明等价的方向列为 CR 条件研究，不因现有代码昂贵就直接改精度、搜索密度、顺序、静音策略或后台并发。

## 共用准入与对照规则

每批实施时先从冻结基线导出该批的原实现/输入夹具作为隔离对照，仅进入测试/证据目标；不得复用2026-11-02旧 Frozen* 文件作为当前唯一 oracle。当前规划不新增这些文件。完整记录提交、源码 SHA、构建配置、输入值/顺序、随机种子、球名映射、模型与几何版本、owner/session、请求 epoch、取消点以及结果身份。

对照分两层：①同一已完成 recorder/事件快照进入原与候选后处理，比较数组长度、顺序、Float/Double 位模式或既有明确语义；②相同冻结输入的原/候选完整求解，核事件类型/次序、停机原因、球位、进袋/犯规、路线序、选择结果及回放。不能用两次独立物理噪声掩盖后处理不等价。基线自身重复结果不稳定时记录并阻塞对应准入，不删断言、删难例或放宽容差求通过。

结构和离散结果必须严格一致；直接搬移相同算术的纯值结果优先逐位一致。已有几何/物理测试的容差只能原样沿用，禁止本方案自行增加容差。姿态 q/-q 的表示问题、SceneKit setter 归一化行为单独验证，不仅凭肉眼看起来相同。取消结果只允许“取消/不提交”，不能变成“无解”、零分、技术失败、扣额度或写入部分缓存。

计数应以 requestID/阶段独立样本记录：输入请求、实际启动、合并、失效、worker终止、首次完整交付、引擎/解析/呈现/查帧次数；并行不使用 `PerformanceProfiler.pendingStarts[label]` 的共享配对作为唯一计时依据（PERF-D03-004，主控工具门槛）。记录 wall、worker CPU、MainActor占用、失效至退出延迟、分配及峰值，分别给原/候选分布，不给无实测依据的固定毫秒目标或加速比例。

未来每批完成标准包含：针对实际变更的构建、限定 XCTest/隔离对照、差异报告，以及会影响页面合同时的场景状态检查。此处列出的检查都**尚未运行**。默认不跑导出/烘焙/现场写盘测试；若执行者要以“全量测试后零diff”为 gate，须先按技能盘点 testplan/scheme 默认集合及全部写盘用例，不能只排除几个熟悉的 export 方法。截图不能替代数值和取消证明；真机帧时间/温升仍是后置阶段。

## 批次总表与依赖

| ID | 一次会话范围与量级 | 主要页/消费者 | 依赖 | 完成标准摘要 |
|---|---|---|---|---|
| C1 | 完整走位反解＋传统开球请求的合作取消；约7个生产文件＋定向测试 | 思路、打一走二想三、传统开球；不改每日连续预览调度 | 共用对照门槛 | 未取消 catalog 等价；失效后无新候选/fallback/提交，已进入的原子段及时结束 |
| C2 | direct/pocket 候选只给最终选中结果准备呈现；ShotPredictor共享层＋消费者回归，约2–4文件 | 每日/走位 pocket、共用普通predict的练习；free路径作不变对照 | 独立；共享求解文件/夹具只需协调写入顺序 | 引擎与候选序相同，选中结果完整等价；落选候选呈现次数降为0 |
| C3a | 240Hz纯值准备/rail准入＋分离练习一页试点，约1 helper＋1 VM＋对照 | 分离练习试点；其他六页先提供冻结输入证明 | **先过rail/姿态纯值准入**；失败转CR7 | 原七种映射的值证明＋试点完整保存/播放验收，未通过不推进C3b |
| C3b | 同机制接其余六页，约6 VM＋页层回归 | 防守、翻袋、解球、K球、两球、三球 | **硬依赖C3a通过** | 六页各有验收记录；七页汇总才关闭D04C-001；无静默fallback |
| C4 | 图谱有序样本区间索引＋上下文失效取消；3–4文件 | 分离角图谱、加塞吃库图谱 | 独立复用现有simulateFree token；沿用TP15 | 9路径逐点等价，8轨完整交付；无每输入取消饥饿，离页不续算下一轨/补算 |
| C5 | 空间音频时间线抽纯值builder，在原worker完成；3–4文件 | 空间自由练习；普通/历史声音wrapper回归 | 独立；与C2/C3若碰共享类型只协调写入 | 同一事实得到逐项同time/kind/speed/顺序；MainActor不再算timeline，提交时声音仍完整 |

```mermaid
graph LR
 G[冻结对照与身份门槛] --> C1
 G --> C2
 G --> C3a
 G --> C4
 G --> C5
 C3a -->|纯值及试点通过| C3b
 C3a -->|证明失败| CR7
 G --> R[CR1至CR6条件研究]
```

C1→C2、C2→C4/C5仅是可采用的整合顺序，不是结果正确性的硬依赖；现有simulateFree已支持token。真实硬依赖只有C3a→C3b和各批自己的准入门槛。跨批实际同文件/测试夹具写入需协调，主控串行整合公共入口。C3拆两个可单会话交付子批，同属一个机制，不能用一页试点替代其余六页验收。这里不规定新的工作树/模型/执行代理流程。任何批次预计跨越一会话的实现＋验证容量时，在实施前拆卡；不能边改边扩大到其他算法重写。

## C1 完整反解与传统开球的失效取消

**范围和锚点。** `PositionPlaySolver.solve:118–194`、`scanMatrix:595–660`、`evaluate/predictScoring/finalizeCandidate:414–475`；`SiluTrainerViewModel:750–780`、`PlanThreeViewModel:1176–1218`；`DirectPotBankFallback.solveBankAlternatives:26–44` 与现有线程安全 `PredictionCancellation:121–147`；`BreakSimulator.breakShot:53–80`、`BreakFlowRunner:429–440,650–662`。现有 solver 请求内 aim/cell cache、零横塞优先、refine、protected contacts 和最后排名不变。

**具体改法。** 为每次完整反解/开球建立一个请求 token，显式从VM传到算法、候选评估、终验、可选robustness及Bank fallback；并发迭代领取新槽位前和写回本次缓存前检查。底层已有 `predictForPositionSolve(cancellation:)` 和 engine `predictionCancellationRequested` 应复用。纯解析 aim 若没有内层token，先把整次短解析当有界原子段，前后检查，不顺带改算法。并发缓冲必须等所有已进入worker返回后才释放，不能token一置位便提前离开unsafe buffer作用域。取消时整次结果抛弃，缓存仅请求内存在；不要用未填的默认offset/半矩阵继续排名。

VM在已有完整solve代次/离页/owner失效边界取消对应token，并保留代次提交guard。fallback开始前检查，取消不能触发“直接解空→Bank兜底”。Break将token接入引擎，停机 `.cancelled` 不进播放/停位交付；resting-overlap清理前后检查，若该原子段尾部仍较长另量，不冒称硬实时。`cancelPlayback`的音频/动作/rail cleanup继续在MainActor发生。

**身份/线程。** 请求身份包括owner/session、盘面球位与球名集合、target/pocket、constraint、SearchParams全部值（含预算/保护球/continuation所用冻结输入）、surface/物理几何版本、显式epoch；开球再含rack seed/规则/初始方向/力/塞。引用的continuation必须继续只消费冻结值；禁止读取live SceneKit状态。等值ABA新会话不能借旧token复活。同上下文微调的LatestPredictionScheduler不纳入本批取消策略。

**对照与验收。** 用standard/passThrough、零横塞成功/侧塞fallback、保护球、无解Bank兜底和固定seed开球分别原/候选比较。未取消时候选/引擎计数应相同，原有结果序/难度/余量/进袋/终态一致。通过测试专用barrier在aim批、格子批、终验和fallback前定点撤销，断言之后不领取新工作、不提交部分解、不扣题/改棋盘；重新进入可重新求解，无旧worker覆盖新代次。记录失效后的新增候选数、退出延迟、下一请求排队与worker CPU；取消检查成本需在未取消样本中报告。回归现有 PositionPlaySolverTests、DirectPotBankFallbackTests、BreakRackPhysicsTests/BreakFlowRunnerV6Tests 的相关非导出用例；名称与测试夹具以实施时读取为准。回退单批token接线/算法轮询，保留原代次guard；不迁移数据。

## C2 direct/pocket 候选呈现晚准备

**范围和锚点。** `ShotPredictor.buildPrediction:418–539`、`predict:211–252`、`predictForPositionSolve/refineDirectPot:1850–1962`；`AccuracyShotJudgement.evaluateResolvedSearch:296–335` 是事件/结果消费证据。每日真实freeAim在 `PositionPlayShotSolver:65–115`，作为明确不变的对照入口。Bank/Kick当前 `materializeBankKick:1085–1110`已复用recorder，不进物理，不能复制后不核差异就替换direct全部字段。

**具体改法。** 在共享层明确拆开“运行完整候选并保存判定所需事实”和“从同一已完成recorder生成呈现值”。物理budget、highFidelity、searchEarlyStop必须独立冻结；外部includePresentation=false的既有搜索语义保持。页面需要完整预测时，让候选执行保持原 `searchEarlyStop=false`，只暂缓120Hz cue/object/extra path、分离角、切线/firstContact等后处理；按现行相同候选序、相同 `isDirectPot` 判据选中后，从**该候选同一recorder**构建一次完整呈现再提交。不能通过false联动早停，也不能为赢家重跑一遍物理。

现行postprocess的物理归一化（finalPositions/pocketedBalls/终态、首碰判定所需recorder）留在候选阶段；逐字段消费核对后才归类为可延后。普通20追加与近库96角度互斥，解析剪枝/成功即停/冻结offset规则原样保留。若失败返回first，first也必须完整物化；取消返回cancelled不做任何新物化。拟新增helper名称可为`materializeDirectPresentation`，实际位置仍在共享预测模块，不新造页面副本。

**等价与立即可用。** 返回给VM的仍是原来一次性完整的预测/假想球/轨迹/特写/相机输入；不改变TP15交付gate、brightness或下一帧补线。直接比较同一冻结recorder的全部呈现数组、firstContact、duration、localIntervals/pocket呈现尾段与音频所需事实；TrajectoryPlayback构造有PocketNet attach副作用，候选判据是否读取这些被改变字段也要逐字段排除；整链固定首个成功、普通失败20、近库剪枝、近库实际幸存、最后全失败、obstacle cascade、显式offset、free对照。未取消时候选角度列表、引擎调用数、selected offset、终态/判分必须相同；呈现次数从实际模拟候选数降到最多1，free仍原次数。测试必须覆盖曾由`includePresentation`控制的searchEarlyStop与其他球最终状态，不仅检查目标进球。回退恢复原物化位置，无持久数据变化。Bank/Kick完整catalog的进一步晚准备独立放CR2，不在此批截top12/16。

## C3 七练习240Hz终姿态共用准备：先证明再接线

**实际消费者。** Defense play:568–584；Bank:555–571；Kick:529–545；KBall:529–545；TwoBall:623–639；ThreeBall:595–611；Separation:596–612。七页已在strike中冻结input、captureBallPoses，并后台生成shot，随后MainActor `commitAndPlay`保存/播放；积分目前位于play。

**先决事实。** `TrajectoryPlayback.init:368–386`会调用live `railInventory.beginShot(recorder:)`，或无inventory时 `PocketNetPresentation.attach(to:)`，会改变呈现尾段/rail占位。**禁止把现有playback/live inventory直接送worker、提前beginShot、或默认nil inventory便宣称相同。** `BallSpinIntegrator.advance:34–50`即使零角速度也会normalize并写node；纯值替换必须对照SceneKit setter后的实际结果。

**本批第一步是准入证明。** 对同一已冻结shot、初姿态、球名映射，比较当前live-playback与拟worker输入在每球原积分网格上的角速度、capture终点、最终姿态；覆盖非空rail、FIFO回收、已入袋居民、首碰/入袋同刻、spin-tail、零时长、球名缺失/复用。积分域仍是捕获时间或shot.duration，不能偷换为另一duration。若证明尚不成立，**C3不算已实施；相关页/整批显式转CR7，停止接线，不以默认fallback偷偷跳过后称七页完成。**

C3a负责准入证明、共用helper与分离一页试点；C3b在其通过后只做其余六页值映射/接线与各页验收，不再扩大算法范围。准入通过后拟加值类型 `PreparedTerminalPoses`：输入为request identity、冻结初姿态、明确`[(sceneKey,physicalName)]`、原shot captures/duration及经证明等价的回放值数据；以原Float计算顺序 `max(1,ceil(end*240))`、原平均角速度和每步归一化算到同一终点，输出值字典。ThreeBall的`playbackNodes`须在MainActor先转换为名字值，worker不得捕获节点；Defense来源于当前题键集合，TwoBall/KBall额外_8映射必须保留。

沿原strike worker准备，回主Actor时核owner/session/question/shot/request epoch、sceneKey映射、初姿态revision与当前context，再把结果挂在本次pending shot的**临时准备包**，不改历史编码schema/分数。`commitAndPlay`保存失败/重试可复用同一身份的值，失效则丢弃；现有 `next.finalPoses=[:]`、接受shot、save/额度顺序不改变，原play写finalPoses时点使用准备结果。replay、trajectory-only、重启恢复沿当前语义，不新增一次积分；用户立即出杆仍须拿到原本必需的完整准备，不能先动画后补终姿态。

**验收。** 七页全部列测试矩阵，2D/3D、动画/仅轨迹、回放、保存失败重试、下一题/owner切换、后台恢复；数组/终姿态/持久编码与原方案一致，积分数与stateAt数保持，MainActor积分循环变为0，新增暂态SCNNode变为0（前提是纯值严格通过）。核cue-visible→出杆、首帧、镜头/球rail变化无多余空白/跳变。现有TrajectoryPlaybackSpinTests只能作为辅助，必须增加针对原七页网格和实际setter对照；不能只用理想omega单元测试。回退VM消费准备包，保留现有历史字段；若接线前证明失败，输出CR7证据即可，不“优化失败仍改半套”。

## C4 图谱有序区间读取与失效取消

**锚点。** `AtlasCushionTrack.predict/init:59–120`；SeparationAngleAtlasVM suspend:363–371、worker:419–468；CushionEnglishAtlasVM suspend:377–385、worker:440–488。每批8轨、最多9种切片、完整组交付和库数即时切换保持。

**具体改法。** 将每段 `samples.filter(time>=from && time<=to)`改为对同一已排序samples的 lowerBound/upperBound 闭区间切片；缓存同一(from,to)索引，继续原simplifyDisplay与`dropFirst`拼接顺序。不要全局按坐标去重，不省事件端点，不把回头路径压成空间线。原Set时刻、Float值、sorted顺序、样本点和9个版本保持，所以全部库数仍立即可切。先确认进入索引路径的samples时间均有限、按原比较规则单调，验证一次后才使用二分；当前生产构造从有界时间Set排序而来，但不可把这一假设外推到所有未来/旧记录入口。若NaN/无序/其他不满足前提的输入在入口可达，保留原filter路径与原simplify行为，不排序修复、丢弃或过滤旧数据；另行定位入口事实。位置坐标非有限也不能被本次优化新增筛掉。先同一输入对照索引结果与filter结果逐项一致，再量predicate扫描/边界查找数和分配。

为一次八轨批次传同一token到simulateFree、必要的2000events/60秒补算及采样/段循环。在suspend/context epoch失效时取消；同上下文连续速度/打点变化继续允许已完成整组交付，仍一个inFlight＋一个rerun，不每输入撤销。在parallel所有已进入任务真正结束前不得清inFlight或释放结果buffer；取消的nil不是“最新部分轨迹失败”提示。保留activity/epoch/context/generation发布guard。

身份包含球位/目标/袋、几何aim、velocity、各轨spin、surface、模型、显示切片定义、owner/session/epoch；显示启用集合不改物理8轨数量。纯几何极限导致8个同输入0横塞的去重属于可选后续证据项，不和本批区间索引混做，先核正式输入可达及8色含义。

验收用0/1/4库、袋捕获/无库停止、事件同刻、重复位置回头、多球插入其他事件、补算成功/失败和取消点，并加NaN时间、无序/旧记录或被原入口拒绝的反例，分别断言入口拒绝不变或原filter语义fallback不变。9数组/每条点序严格相同，simulateFree次数与原相同（未取消）；完整组交付不饿死，使用现有`testEightTrackSnapshotsContinueWhileTuningAndRejectRevokedWork`补计算退出断言，原测试仅证明不发布不够。记录每批N/E、predicate次数、worker CPU/分配、取消尾延迟和首次完整结果，不减少预制版本换速度。回退索引读取与token接线，不改展示合同。

## C5 空间音频事实构建离开MainActor

**锚点。** SpatialPracticeVM drain:390–455 当前freeze后 `await MainActor.run timeline`；`ShotAudioScheduler.timeline:64–113`、rack抑制:129–213、normalSpeed/preEventVelocity:240–254；`ShotSoundKind:14–66`为当前纯枚举映射/常量。真正音频引擎、声道池、UserPreferences和排程仍属MainActor，不迁走。

**具体改法。** 拟提取纯值 `ShotAudioTimelineInput/Builder`，输入只含完成recorder的帧值数组、接触事实、按球pocket声事实、cueStrikeSpeed及legacy events等实际字段；原枚举/同刻顺序必须冻结，特别是initial velocity的max、contact拼接与tie处理，不以重建Dictionary后任意遍历替代。不要给可变 `TrajectoryRecorder` 加unchecked Sendable掩盖所有权；由原worker在物理/尾段/索引全部完成且未发布时读取所需不可变值，builder不触碰live scene、音频单例或偏好。原static timeline保留wrapper用相同builder服务其他消费者，普通play的cancel/prepare/elapsed/schedule逻辑不改。

空间worker在原freeze之后直接build，再按原方式生成spatialSounds与合并排序，之后才交付原完整shot。保持每个预览仍完整sounds、提交可立即播放、静音时也保留原记录事实；不将音频延到点击，不删被认为“不需要”的静音事实。声效种类、法向速度、liner strongest tie、20ms球群抑制、同刻稳定序与最终原sort比较器不变；本批不顺手修等时排序规则。加入只针对失效上下文的检查；一旦取消不发布部分sounds，不改变TP15同上下文完整展示。

**验收。** 相同冻结fact输入下builder与旧timeline逐项time/kind/speed/顺序相同；facts与legacy两条、无cue首碰、2球组合、15球架、离开后再碰、同刻tie、liner/jaw/pocketBall、无效数值、空间局部接触都覆盖。现有ShotAudioTests的timeline/抑制用例为辅助，排程/音量/样本和静音恢复保持原测试；避免把音频设备输出测试当纯函数前置。测MainActor timeline span从实际扫描变为0，音频事件数和总排序工作相同，worker成本/拷贝payload必须报告；不承诺总CPU下降。最终真机声画时序后置验收，未实测不称音效通过。回退空间调用到原wrapper，所有持久sounds格式不变。

## 条件研究卡（不自动实施）

| ID | 具体候选与真实入口 | 尚不能直接实施的原因 | 身份/对照/转实施条件 |
|---|---|---|---|
| CR1 | 显式空间引擎内层合作取消；空间freeze按排序时刻/每球区间游标复用查找与暂态存储 | `TrajectoryRecorder.run:1239–1306`的整步/半步、接触收敛存在物理不变量；freeze `:196–260`先全局240Hz时轴再全球积分，不能删别球事件点/降Hz/改constant压缩 | 冻结初态/接触/容差/模型、recorder唯一所有权与request epoch；取消在安全迭代边界只返回cancelled，未取消accepted/rejected step和事件一致。freeze用同一recorder比U集合、每球sample/rotation/hidden/landing/after逐项；仅减少查找/分配，保留B×U访问语义。失败或不能证明时不动，先量实际内层迭代/取消尾部/分配。 |
| CR2 | Bank/Kick catalog晚物化、route分组索引 | 正式VM传limit:nil，reduce后每解6probe参与goodness/rank；仅显示12/16不等于其他解不可立即选。先截top改变排名；延迟未选路线会改变即时切库/选解 | 保留全部候选、最小塞、robustness与最终rank。只能研究不参与排名/route.matches的纯显示字段分离；若仍要求全catalog即时可用，不承诺减少其准备总量。冻结seed/rails/spin/input/obstacles/version/epoch，全catalog顺序+每解呈现/切换时点对照。没有可证明ranking bound不提前剪枝。 |
| CR3 | 每日杆末/Defense推荐：静态window/reachability常量值复用，盘面版本预备完整候选 | .01°窗口采样与miss细扫是精度合同；直接异步提交会让新盘面先出现无/旧目标，改变摄像机与立即可击球 | key含全盘球名/球位、合法目标集、规则、prefer策略、窗口/geometry版本与owner/session。先测同盘cache再看纯常量重复；若研究后台预备，仅能在原同步消费点前已完成，未就绪维持原完整路径，不把fallback当必定收益。所有袋/零宽/孤立方向/confirmingBlocks/同分偏好与目标镜头结果一致；冻结盘面A→B→A检查epoch，不量普通方向拖动。 |
| CR4 | Separation候选内相同solve复用、TwoBall准备、Accuracy自由续15题预备 | 401粗扫/5细扫/48答案/条件34邻域不可改范围或乱乘；random消费序、排除集、每题quota/owner和TwoBall30秒墙钟截断会影响可见结果。简单提前生成/改并发可能改变题目、顺序和即时就绪 | 固定seed、bank fingerprint、完整配置/禁用轴、excluded IDs、杆形profile/geometry/physics版本；只缓存完整成功或同条件确定失败，不能缓存取消；cache不消费quota、不提前存record。比较逐候选输入/接受序、最终题/路线/答案/评分、RNG推进；30秒边界需单独证明同已处理前缀与合法性，不能忽略更快导致遍历不同候选。Accuracy保留advance→reserve→save/release语义与按钮立即可用；新异步等待不准入。Accuracy累计记录交P3 D6；冷题库作为CR4独立研究子项接收P3 D4的完整合同，不并入Drill内容缓存。 |
| CR5 | ArcRMS同一目标Path复用、scratch缓冲复用；保持当前1cm完整DP | 主成本PQ通常不能靠target预采样消除；不同target/算法/单位/owner复用会错分，提前验证会改变犯规早退/错误时点。SIMD/并行归约、带状DP/512截短均可能改数值 | 缓存只限当前question/target内容bitPattern与algorithm版本的只读值，首个实际需要评分时建立；同request cleanAnswer目标可复用。继续犯规0sample/空nil、同1cm长度、同三项min顺序与score编码。冻结长回头/短末cell/0长/不标记角点/legacy输入对照targetSampleCount/actualSampleCount/rms/score/zeroReason。测target sample次数与分配，DP格数必须原样，不宣传整个评分N倍提升。 |
| CR6 | 序列静态cold预测与引导杆间求解拆值计算/场景应用 | `PositionPlayVM.prediction(forStep):4177–4186`冷同步，`solveGuidedSequenceStep:3957`必须用live真实停位；原注释有并发历史风险。直接全部预热或把下一杆改用authored before会改变结果/时序 | 冻结sequence ID/revision、step、authored与live before区别、shot intent、surface/model、owner/session/sequencePlaybackGeneration；先证明串行求解线程安全，保持每步立即完整可用，未准备不能新增空白/等待后宣称等价。原cache热同一步/冷首步、引导当前盘面偏差、暂停/离页/ABA逐项对照。若无法在既有转场间完成安全预备，则保留同步路径并明确仍未解决，不开无界并行。 |
| CR7 | C3的rail/SceneKit setter纯值等价不成立的具体页/分支 | live rail beginShot/FIFO与PocketNet尾段、setter规范化可能参与原stateAt/终姿态；跨线程搬现有对象不安全 | 列明失败输入与逐采样差异，核pre-capture是否确实不依赖rail、能否独立提供相同只读运动数据。未获证明不移动该页积分；回主控重新拆批或保留现状，不将默认fallback计为完成。 |

CR研究卡有两种合格产出：可重复等价证据＋小范围实施卡，或具体不能保持效果的反例＋保留现状。不以“研究已写”混称性能问题已解决。

## 每项去向（不漏项、不重复计问题）

| 原模型/发现 | 去向与完成边界 |
|---|---|
| E02-M01 平面事件枚举 | C1取消传播/基线对照；碰撞/求根/缓存算法保留，不做减少合法事件候选 |
| E02-M02 空间局部 | CR1；无安全迭代/取消证明前保留当前空间精度和预算 |
| E02-M03 瞄准入口 | C2；freeAim明确作为不变对照，绝不借近库补搜解释普通拖动 |
| E02-M04 走位矩阵 | C1；格子、零横塞优先、cache、排名原样 |
| E02-M05 Bank/Kick | C1仅透传fallback取消；CR2研究全catalog呈现，6probe/rank保持 |
| E02-M06 推荐 | CR3；杆末/盘面边界，不延迟目标选定换取响应 |
| E02-M07 出题 | CR4；Accuracy累计存储交P3 D6研究，冷题库由CR4独立子项主责并采用P3 D4交界合同 |
| E02-M08 评分 | CR5；PQ本身必要成本，无近似/截短方案 |
| E02-M09 图谱 | C4；同输入重复分支保留为后续独立可达性证据项 |
| E02-M10 终姿态 | C3准入通过才接七页；失败显式CR7 |
| E02-M11 freeze | CR1；完整记录/立即提交仍保留 |
| E02-M12 音频 | C5；只迁值构建线程，不删除声音或延后到点击 |
| PERF-D03-001 | C1＋C4对应失效worker；空间内层不混入，归CR1 |
| PERF-D03-002 | C2为可实施候选；Bank/Kick/出题的额外准备分别CR2/CR4 |
| PERF-D03-003 | CR1 |
| PERF-D03-004 | 主控共用测量前置，非生产低FPS根因；本批使用独立request样本 |
| PERF-D04A-003/004 | C4（离页取消与区间索引），不减8轨/9版本 |
| PERF-D04B-002 | CR6序列冷/引导同步求解；3D且prediction nil的DrillScene首杆兜底留主控入口整合，不能称默认2D负载 |
| PERF-D04B-007 | CR3 |
| PERF-D04C-001 | C3/CR7 |
| PERF-D04C-002 | CR4算题准备；累积记录存储部分P3/E03 |
| PERF-D04C-003 | CR4冷题库独立研究子项主责；采用P3 D4交界中已读的MultiBallBank/TrainingBankStore合同，不纳入D4直接改动 |
| PERF-D04C-004 | CR5，CR4清洁答案评分调用亦保持 |
| PERF-D04C-006 | C5音频值计算；CR1完整freeze；不重复新增缺陷编号 |

## 锚点索引与核实

代码锚点按实际重读的执行路径片段登记在 [P2-ANCHORS.json](P2-ANCHORS.json)，每项包含path/start/end/symbol/sha256与批次去向，核实日期2026-12-09；共61个片段、37个文件，行范围均有效，文件SHA全部与冻结基线相符。报告正文列的是关键函数入口，不意味着每个文件新做整文件逐行审计。实施前如生产SHA变化，重新核控制流/消费者后更新本草案；不凭本次行号盲改。

## 版本记录

| 版本 | 日期 | 内容 |
|---|---|---|
| v1.0 | 2026-12-09 | 从已交付E02与正式finding映射重组为C1–C5（C3拆C3a/C3b）＋CR1–CR7；明确TP15固定亮度/不饥饿、BankKick排名、C3 rail/setter准入及每项去向；仅方案，无实施。 |

主控收录：2026-12-09。已审完整草稿并复核rail初始化副作用、直接/自由预测差异与取消门控；已纳入C3a/C3b真实依赖和C4异常样本前提。原草稿身份保留，运行检查均未执行。


## CR4 冷题库独立研究子项：明确交接责任

2026-12-09主控补充：PERF-D04C-003的MultiBallBank/TrainingBankStore冷准备由CR4主责，[P3 D4](P3-DATA-UI.md)记录已读叶实现与约束，D4直接实施面不包含这两个独立服务。这里是条件研究子项，不扩大C1/C2实施，也不与出题算法/存储一次改完。

具体候选与准入：仅研究同内容版本的后台single-flight准备；保留manifest/SHA/schema/count/全部board校验、分类有界缓存、完整seed/RNG推进、排除上一题和原quota→保存/失败释放先后。准备不得提前抽题或消耗随机数/额度；键含实际资源身份、schema/几何/题库fingerprint、类别与请求代次。MultiBall原只保留当前分类，不能直接把所有类别常驻。首题、换类、恢复fingerprint校验分别比较即时可用性、错误与最终题序；不能新增空白/等待或忽略损坏资源。证明不成立即保留同步路径。后续需以这些证据另拆一个单会话实施卡，再评估冷耗时、解码次数与新增内存，当前无运行结果。源码锚点沿用P3-ANCHORS.json中MultiBallBank、TrainingBankStore及其调用者的对应path/symbol记录。

## CR8 固定袋口查询几何预备（2026-12-11细化）

执行卡：[每日第十二批](../implementation/DAILY-3D-WAVE12-20261211.md)。不改求根/物理/进袋合同，仅把Pocket固定captureLip的边、长度、法向及原序AABB从重复查询移至初始化或轮廓实际变更时准备。原初始化签名、后续赋值与数组原位变更保持，缓存仅Pocket当前值生命周期、有界于原轮廓边数，不全局累计。保留退化/非有限原语义与所有早退。

准入：冻结旧/候选纯查询精确比较、实际生产工厂6袋、变更刷新/复制反例；一次同模块30对局部收益与代表p95控制；前后两个App新方法导出的完整daily物理/呈现结果一致。阶段性通过不代替其它页面整链、分配峰值或真机帧率/温升。细节及保留/拒收以执行卡为准。

v1.1：补CR8固定几何派生切片，来源于用户继续优化授权及实际内层重复计算定位；其余计划合同不变。

2026-12-11 CR8执行结果：seq950两新方法2/0/0，但主体配对+0.60%未达预定−5%门，候选拒收、生产未接入、测试已还原，资源已收尾；不追加采样。见[第十二批](../implementation/DAILY-3D-WAVE12-20261211.md)。

## CR9 未消费的辅助求根（2026-12-11细化）

按用户持续优化授权，实施卡为[W14](../implementation/DAILY-3D-WAVE14-20261211.md)。只延后QuarticSolver双二次提前返回后才需要的原三次求根，完整保留数值算法与输出；与CR8几何缓存、距离剪枝不同。本批已保留：Mac命中分支局部配对中位−29.65%、638组根逐位一致；seq954当前App两项通过，3个每日固定预测与seq950完整一致。seq953来源指纹失败/0执行保留；仅补齐未受影响PocketPipe的兼容记录后执行原未运行测试，未弱化断言。原始证据和清理收据见实施卡。真实分支命中率、整杆耗时与iPad FPS/温升未测；未扩展物理模型。
