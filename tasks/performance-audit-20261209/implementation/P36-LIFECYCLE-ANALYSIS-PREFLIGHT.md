# P36 lifecycle-r2 附件分析预飞

2026-12-09；Test Engineer，同会话模型。状态：**源码与解析设计已核；尚未接收或消费 lifecycle-r2 实际附件，未运行重放器**。本轮只新增本文；未改生产、探针、冻结源、历史分析器，未构建 App、操作设备或远端。沿用 TP23 的实际投影/避让与 TP35 的代码、原生画面、交互分别验收；本预飞不关闭 P36、球面朝向或 Pad P40 未决。

## 1. 真源、输入边界与身份

已读 `P36-LIFECYCLE-DIAGNOSTIC.md`、`UI-PHONE-R6-PAIRED.md`、`P36-BALL-ORIENTATION-PREFLIGHT.md`，以及冻结两侧实际文件。r6 已证的 HUD 位移和球面朝向差异保持；它的截图/AX 采样时间不得移植到本轮。lifecycle-r2 在手势中不主动采 AX/截图，松手且原 sticky 消失后才导出；启动 helper 仍有原本的 3 秒进程状态检查，因此“无固定 1.5 秒 settle”等于没有旧阶段等待，**不等于启动零等待或无框架/探针扰动**。

冻结根目录：`output/performance-wave1-20261209/p36-lifecycle-{before,after}-r2-source/`。实际读取/计算的身份如下，五项文件两侧逐字一致，并匹配各自 manifest：

| 项目 | SHA-256 / 身份 |
|---|---|
| before snapshot | `28c8c2718fd3113777a9f474b0fe1fc97c636da3db8476c30fbfa43e3a2e69a7` |
| after snapshot | `455571d5e40d0d58b34f11f90d818ddaae028fcb3e4ed60a0cbf8a870b579a9a` |
| before manifest | `bb2b7316bf508a5cb9eca15ed0499bf2b3d5d706b9e7b01e68f9e5139756925e` |
| after manifest | `5dc512131669f7f52bb56de167c8610b8f316b27661a7dcb690268fc18ab59f2` |
| `CuePhys/Core/Components/BTAimCloseupHUD.swift` | `82c79ac6fe5f77db5be723b210558e10f43a54f0378c3efdfd23c42e656fd948` |
| `CuePhys/Core/Geometry/AimCloseupCoords.swift` | `dc63205cebcdf693a6d0465697c3ebc4f89608c76742cf2bcf779f9a60db43e3` |
| `CuePhys/Features/PositionPlay/Views/FreePlayView.swift` | `cceb2ae91425d99577d5badbc8eb48e3864553e835493da097bccc00bb32bd0c` |
| `CuePhysUITests/V52DailyClearanceUITests.swift` | `e15b92cb5ac66c7e5f6e29fed5b747d205cda083ffc180aae65a2538cb51dd50` |
| `CuePhys/Core/Geometry/AimCloseupPlacement.swift` | `000a7568208522ed9d22b9d0f9f69d0d7066b2641e69105962cabf7772779ea0` |

唯一 selector 是 `CuePhysUITests/V52DailyClearanceUITests/testCloseupFixture0LifecycleNonvisualDiagnostics`（3355–3433）；每侧一项测试内部三次启动、每次 `2d → third-person → first-person`，不是九项 XCTest。submit 日志对应队列 888/889，但只用于识别计划作业，不能代替实际执行。实际结果须从主控已校验归档的 job、fetch-verification、xcresult summary/details/activities 与导出 manifest 绑定；失败和缺附件不能由其它阶段通过覆盖。

**当前 producer 没有外部 nonce。** `P36LifecycleTrace.sessionID` 是进程内一次生成的 UUID，另有 processID；UI 没有传入或回读 challenge nonce。实际可做的 launch 绑定是 `已核作业/snapshot/selector → 附件 occurrence/name → repetition/pose → raw/report 相同 sessionID + PID`：同轮三阶段同 sessionID/PID，三次新启动 sessionID 不同；PID 只在同轮要求一致，操作系统可重用 PID。不得把自造 nonce、其它 G4 receipt 的 nonce 或附件文件名冒充此轮外部 nonce。没有这一外部字段不妨碍消费现有证据，但报告须写 `externalNonceBindingAvailable=false`，不要求重做探针。

## 2. 最小附件入口与拒收条件

先只实现隔离分析目录中的 `index.json → parse/validate → replay → classify`，不操作 xcresult 原件，不复用 r6 的按截图编号对齐。主控交来的实际导出 manifest 为附件身份来源，禁止猜导出 UUID/扩展名。

1. 每侧目标附件应为 9 份 `p36-lifecycle-r{1,2,3}-{2d,third-person,first-person}` JSON 和对应 9 份 `…-raw` 文本；按实际 XCTest attachment name/所属方法和 occurrence 一一对应，不能用 glob 第一个命中。其它系统截图/诊断附件保留但不误计。重复、错方法、错源或缺任一目标附件使完整分析失败，已有附件只能标 partial。
2. 原始字节、SHA、UTI、附件 ID 和归属活动保留。raw 严格 UTF-8/JSON 解码，拒重复键、截断、未知 schema、`encodingFailed`、非有限数及用 `"nan"/"inf"` 字符串替代数值。report.trace 必须与 raw 解出的全树相同；原文本不能被重新序列化文件替换。
3. report 顶层合同取真实 3410–3421：protocol、repetition、requestedPose、arguments、gesture、exportReadUptime、previousExportSequence、stageRecordCount、gestureIntervalRecordCount、trace、caveat。参数数组是本方法的 **extra arguments**，不是整个实际 argv；原 launch helper 另加每日路由、resetState、game、Premium、语言/Onboarding，不能要求 report 假装包含它们。
4. 固定三轮及姿态次序；holdSeconds=12、dragDY=-1、pressSeconds=0.15，wheelFrame 为有限有效矩形。核 `requested ≤ returned ≤ readStarted ≤ readEnded`，records.uptime 非降且 ≤ exportUptime ≤ readEnded；跨阶段 exportUptime 不倒退。exportUptime 来自 AX getter，`probe.value` 前后的时间不证明 getter 必定在该区间才被执行，不能未证就强制 exportUptime≥readStarted；保留两者差值，按真实 export 截止判断后置事件是否覆盖，陈旧/过早导出列为相应证据不足。returned 只是触摸结束上界，不能算实际 HUD 出现/消失时刻；不把名义 12 秒强行解释成完整稳定渲染窗口。
5. 每轮第一份 previousExportSequence=0；下一份等于上一份 lastSequence。新 trace 的 records 必须以旧 records 的**完整原值前缀**开始，不能只比较 seq/条数；计数不倒退、session 不重置。stageRows 由 `(previousExportSequence,lastSequence]` 重算，gestureRows 再按本阶段 `[requested,returned]` 重算，两个 count 与报告完全一致。每阶段保留原断言：gestureRows 内实际 nonnil `snapshot.sink` 和真实 `placement` 均存在。
6. 阶段区间含相机切换、准备及两次导出间尾部事件；`requestedPose` 不能给整个阶段所有事件贴实际机位。以该行 viewport/sink 的实际 scene/rig/camera 字段另标，切换中不因尚未到目标姿态而删行。sceneMode 的 producer 是 `currentCameraMode == .topDown2D ? "2D" : "3D"`，其 `3D` 字符串也可能包含 rotated 2D，须与实际正交属性/rig/矩阵一起解读，不能单靠它证明透视机位。只在数据确证目标姿态的记录之间作同机位配对。

## 3. 前缀完整性、容量与记录省略

HUD 563–740 是真实计数合同。要求 schemaVersion=1、enabled=true、capacity=4096、identityCapacity=64、overflow=false、dropped=0；无缺失 seq，`records.seq == 1...lastSequence`，记录数等于 lastSequence。完整性只覆盖 **producer 会 emit 的事件**，不宣称每一帧/每次 placement 都存在。

逐 kind 核 `seen=retained=对应 record 数`（未溢出的实际 emit kinds）；伪计数 kind 分开：

- `placement.evaluation.seen = placement 记录数 + omittedSamePreviousResultAndGeometry`。
- `projection.refresh.seen = projection.revision 记录数 + omittedSameInputs`。
- `display.evaluation.seen = display 记录数 + omittedSameOutcome`。

缺省未出现的计数字段仅按源码的“从未 increment”解释为 0，不为未知/error 字段补零。两套 64 上限分别约束 placement samples 和 displayStates；不能误判为“所有 observer UUID 合计最多 64”。`.gates` 是独立 display key，`snapshot.sink` 的 observerID 固定 `none`。

每个 observer 按事件回放 epoch：可从 0 开始，`overlay.appear` 且 visible、`visibility.after(new=true)` 各可增加 epoch；不假定一次可见期只加一次。每 epoch 前 8 次 evaluations 全留，之后仅 previous/result/size/frame/requestedBounds/effectiveBounds/destination 改变时保留。`evaluationInEpoch` 必须正增；前 8 次不能有无解释缺口。**focus/obstacles/diameter 的变化并不全部进入 retention stamp**，其改变而 result 不变可被省略；不能补造中间输入，不能由缺行推出“没有发生计算/输入变化”。所有 result 变化会留，但 callback 接纳与已栅格化仍是后续层。

## 4. 三条状态链分别核对

### 4.1 Published → 逻辑可见 → 子视图接纳

FreePlay 340–351 明确记录 `.onReceive(vm.$closeupSnapshot)` 的 **incoming 参数**，不能改用回读 vm 属性解释 willSet。按 vmID/sceneID 绑定 overlay/viewport；保留 `nonNil` 与 incoming null 一致性。初订阅也会发一次，所以 sink 次数不是 setter 次数；没有订阅 ID 时，不擅自把每次 nil 当成业务清空调用。

snapshotValue 610–620 只输出 focus/cue/ghost/shotDirection、target、尺度与两条路径的 **count**；未输出 band、全路径/所有图层。因此只能称“已记录 incoming 摘要同值”，不能称完整 AimCloseupSnapshot 位等价。完整 solver 输入另由 placement payload 获得。

每个 overlay 生命周期行验证 `visible == enabledPreference && snapshotNonNil`；feltReady、scenePhase、projection outcome 分开。isVisible=true 不保证有 HUD：felt 不可用、viewport/projection nil、height≤1、solver nil 都可能阻止绘制。display 只保留 outcome 变化，不能将最后 projected 摘要补到后面全部 evaluations。

`visibility.before/after` 成对保留 old/new；new=false 时原逻辑清 center/protectedPlacement（HUD 302–311），核 after 为 nil。`overlay.disappear`/`projection.disconnect` 本身**不清** protectedPlacement，不能人为加此复位。`child.appear/change.before → after` 是实际 State 写入（394–412）：before.previous 是写前值，incoming 是接纳值，after.previous 必须等于 incoming；change.old 是 child 的旧 placement，不混同“最近一次 solver 结果”。回调值需能追溯本 observer 已记录的 solver result，但 SwiftUI 可合并中间计算，不要求每次 evaluation 都有 child callback。

若同 vm/scene 的 nil→nonnull sink 之间没有 visibility=false，且旧 previous 继续参与选位，可以报告“收到发布序列但未观察到相应隐藏/复位”；没有 run-loop ID，不能写“已证同一 runloop 合并”，更不能直接推导“因为 A1a 更快”。新 observer 首次状态、epoch=0、onAppear/初始 projectionObservation 回调的实际先后均保留，不能按理想生命周期重排。

### 4.2 Projection observer

Coords 59–123：connect 可能是 no-op；willReconnect 按 requestedActive、current/requestedSceneID、protectsSight 的已知状态验证。disconnect 不清 revision；connected 记录已有 revision 和初始 inputs；每个实际 revision 的 old/new 与上一状态衔接，new=old+1。初始 connected inputs 可 nil，不擅造 viewport。

Inputs 184–220 记录现有 SCNTransaction lock 内读取的 presentation camera 四列、五个既有 projectPoint 基点、节点数组、bounds/window frame、surfaceY、idealLine、pathsRevision。refresh 不变时仅加 omittedSameInputs；连接/实际 revision 全留，但它们不是逐 renderer frame。不得用 pathsRevision 与 path count 还原缺失的完整路径。

### 4.3 Solver 输入/输出与接纳

HUD 449–475 的真实纯函数参数为 **focus、sceneSize、完整 obstacles、previous、diameter、effectivePlacementBounds**。frame/requestedBounds/destination/protectedFrames 是其上游几何证据，viewport 是附加上下文，不能错把 requestedPlacementBounds 传给重放函数。

evaluationStarted 在原 obstacles 投影前；evaluationEnded 作为参数在 trace 函数内读取 viewport 之前取得。camera model/presentation/projection 矩阵是 **solver 已返回后的顺序读取**，不能当 solver 时刻的原子相机帧。该时间段还包含投影、障碍物构建等，不能标成纯 solver CPU 或用户帧耗时。

## 5. 原算法重放：最小可执行设计

优先新建独立 `output/performance-wave1-20261209/p36-analysis-r2-preparation/`，待主控确认后实施；本次未创建代码。只需一个严格 JSON 入口/校验器、一个小型 Swift 命令行重放器和拒收测试，不需要 App、SceneKit、模拟器或新探针。

**可复用原文**：从冻结 `AimCloseupPlacement.swift:488` 的 `struct AimCloseupObstacles` 至 EOF 584，完整 5,175 字节，SHA `5b8ff9432d23ba93305d89432849948690dd42ec1eff3dbf2105e497dfa0b694`。原文已经包括 clearance 与 protectedPlacement 的全部实现。外面仅加 `import Foundation; import CoreGraphics; enum AimCloseupPlacement {}` 和解析/调用包装，不复制 SwiftUI 的 Alignment 或自行翻译算法。通过整文件 SHA、唯一提取锚点、尾段 SHA/逐字比较冻结来源，两侧原文相同所以只需一份算法。

重放每条保留的 placement，以真正的数组原顺序构造 discs/otherBalls/segments/rectangles/polygons，所有 margin/radius 不用默认值补缺。`otherBalls.reduce` 是有序浮点累加，生产障碍物来自实际 dictionary 迭代；不可排序后宣称输入相同。返回 nil 或完整 center/diameter 与记录值按原 Swift Equatable/CGFloat 数值精确比较，不用 0.5 pt/epsilon/四舍五入放行；保留 reconstructed Double bitPattern 差异作为诊断。producer 没有独立 bitPattern，因此不能声称已验证原进程有符号零的原始位模式。若本机 CoreGraphics/libm/Swift 编译配置使结果不一致，保留差异和宿主身份，先列为“重放未闭合”，不加宽容差，也不把跨平台数值差直接判作生产回归。

坐标合同：纯选位参数全部是 stage-local **点**，原点左上、x 向右、y 向下；obstacles 与 focus 同系。节点/相机矩阵是 SceneKit X–Z 台面、Y 上、**米**，不能塞入 screen solver。上游 normalized 球位沿 X/Z 同向，匹配节点时使用实际 `AngleSceneCalculator.normalizedToScene` 的 Float 转换，不将 Canvas y 当 0…1 或反转 Z。

重放器只输出原调用结果和比较结果。若要判定原 `valid(previous)` 分支，可在独立诊断副本把**同一原 valid 闭包原文**暴露为只读返回值并逐字核验（不改真正重放方法）；否则只能写 result==previous，不能把数值巧合认作已证早退。可另以 `previous=nil` 运行标明“离线反事实”的同一函数，判断当前几何自由选位与沿用旧位是否不同；它不是 App 实际额外 evaluation，也不计入性能工作量。

## 6. 用实际数据分类，而非预判根因

优先逐 launch 全链，再同一 requestedPose 下跨轮、最后跨侧比较；跨姿态拖动本就改变方向，不称相同输入。保留每个字段路径的左右原值，不整块排除历史/时间/UUID。

| 实际证据组合 | 允许的结论 | 不能写的结论 |
|---|---|---|
| 两个首次相关 evaluation 的完整 solver 输入不同，逐条重放均匹配各自结果 | 定位最早**已记录**不同字段及 seq；不同输入先于不同结果 | 已证所有更早输入相同；某个单字段已是充分原因 |
| 完整当前几何/有序 obstacles 相同，previous 不同；原 valid 均成立且各自重放返回旧值 | 当前差异由既有保留规则延续；继续向各自首次写入追溯 | 只因最终画面相近就认为初始输入相同；因此优化绝无影响 |
| previous 相同但任一 geometry/ordered obstacle/focus/diameter 不同 | 输入差异，细分字段；反事实只能辅助解释 | 将 previous 之外的差异归一化掉后宣布“同输入” |
| 完整 solver 输入含 previous 完全相同，实际 result 不同 | 严格复现性疑点；先核 source/解析/精度/时序绑定；保留未决 | 以近似相等放行，或自动归咎速度 |
| solver result 相同而 child 接纳序列不同 | 生命周期/接纳层差异，按实际 before/after 追踪 | 纯函数选位回归；已证栅格化位置不同 |
| solver result 与 child 接纳都一致，但本轮没有同步画面 | 仅关闭此数值层的差异假设 | 填补旧 r6 原图，或放行完整视觉 G1 |

“最早”均限定在保留合同内。前 8 次覆盖有利于首次选位，但不保证每次 requestedPose 切换都开启新 visible epoch；若旧可见期未断开，不能凭请求阶段开始就宣称已采到该阶段每次 focus/obstacles 变化。所有分支都保留无复现/不足以判定结果，不从三轮频数估计回归概率。

## 7. 球节点与相机矩阵的可用范围

Coords 158–167 的节点字段为 id、hidden、presentation opacity、presentationWorldTransformColumns、**model local position**、bounds。212–218 顺序是 pocket 列表 → 按 ball key 排序的全部球 → 可选 cueStick → 可选 ghost；没有 ballKey、pocket 数量、model/home orientation、子几何/纹理绑定。不能把第 N 项固定标为母球，也不能跨进程比较 ObjectIdentifier。

先在同一 session 内按 ID 追踪。身份映射只接受可唯一证明的实际 model 位置/可见性/边界与有序组关系：例如 incoming.cue 或 targetBallNumber/focusWorldXZ 与真实模型坐标源形成唯一对应，再以连续记录和矩阵平移互证；位置不是世界坐标时核父变换来源。多个候选、字段缺失或只能近似猜测时标 `unresolvedNodeIdentity`，不能随意设 tolerance 选最近者。可先比较“匿名节点同 session 的姿态变化”，不强求每个节点都有球号。

四列按 producer 明示的 SIMD 列保存；HUD camera 的 SCNMatrix4 m11…m44 分组保持源码排列，转换时显式验证对应，不能盲转置。相机 model/presentation/projectionTransform、五个实际 projectPoint 基点与球根 presentation matrix 分层比较。球有旋转/尺度/平移，但没有完整 model orientation；若需要旋转分解，先检验非退化、正尺度、无剪切，保留原矩阵与残差，q 与 -q 等价；分解失败不擦除原始差异。

若本轮唯一对应母球的 presentation 姿态确实不同，可写“本轮姿态输入不同，与已知 reseat 入口相容”；不能替旧 r6 红点原图确定原因。target 球不能用母球 randomOrientation 解释。无有效 nodes/revision 时只报告这条证据缺失；XCTest Passed 没有断言至少一次有效球矩阵，不自动当球朝向已验。

## 8. 后续最小实现与验收清单

批准实现后，只在新分析目录落盘：源合同/index、strict parser、原文 Swift replay、classification JSON/可读报告及 selftest 日志。无需改 producer；未知数据按明确字段单独复核，不以“方便解析”过滤掉。先做以下构造性拒收/正例，再接实际附件：

- 错 snapshot/selector、重复 stage、错 session、跨轮拼接、raw/report 字段不同、前缀删改、seq 缺口/倒序、overflow、伪计数不平、时间窗外冒充 gesture、unknown kind/字段、非有限几何。
- 合法 epoch=0、onAppear/visibility 两次增 epoch、same-result 省略、原 display outcome 省略；禁止把省略误判丢事件，也禁止省略计数冒充完整输入。
- Published incoming nil/nonnull 与 adjacent VM 状态不同的合法例；可见但 felt/projection/placement 不可用；child 接纳和 visibility 清零的正反例。
- 原 solver nil、合法 previous 早退、previous 失效后重选、缩径、狭窄 bounds、各障碍类型、全数组原顺序；至少一个实际记录结果单字段变异拒收，以及不能用排序掩盖输入差异的案例。
- 匿名/歧义节点不产生球号归因；同 session id 可关联、跨 session id 不等价；没有同步画面不得产生视觉通过结论。

真实附件到达后，每侧仍分别写 XCTest 实际执行/失败状态、18 目标附件覆盖、3 launch/9 stage 与总 retained/omitted 数、重放匹配/失败逐项数、生命周期链缺口、首次已记录差异和未决边界。失败方法中可解析数据只作为 partial，不覆盖原失败。本轮当前没有这些运行数量，也没有因果结论。**交付物现在是可实施设计，不是已运行分析器或 P36 验收通过。**
