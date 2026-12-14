# A1a 最终实施预飞：已完成预测的派生复用

2026-12-09 · Test Engineer / 独立复核。仅只读源码与编写本文件；没有改生产/测试、构建、运行 App 或操作设备。基线 HEAD 为 `c9a35029451b7648a63532272dfed29173fceeea`，下列行号与末表 SHA 对应。本文件补充 P0 方案，不代替 B00 / A1a 实际运行结果。

**结论：可以按“本次已完成结果”建立局部派生缓存。不能按 recorder 指针给所有 ShotPrediction 加缓存，也不能声称整个 recorder 发布后不变。** 已核当前 PositionPlay 求解链中，返回后不会再写 `framesByBallName`；Playback 仍合法修改呈现尾段、占位与声音，它们不是这三项派生事实的输入。应在主线程交付时只建立一个结果包装，让同次 preview/current 共用懒派生引用，保留 raw computed properties 的原始行为。

## 1. B00 状态与实施前门槛

主控反馈：三项新增测试已独立审读、保留原文件字节前缀并收录主树；`swiftc -frontend -parse` 通过，冻结 `b00-r1-source`，提交作业名 `perf-wave1-b00-20261209-r1`，预期 6 项。子智能体未读取该作业执行产物，不能写“测试通过”。详细设计与交付 SHA 见 [B00-TEST-REVIEW.md](B00-TEST-REVIEW.md) 第 7 节；其开头“待审读”是早期状态，以第 7 节交接状态为准。

实施依赖：主控核对 B00 的实际 selector、passed / failed / skipped、原始附件和重复结果后授权；当前不实施 A1a。新性能结论须分开写“结果等价 / 工作计数 / 效果待测”，不能用 parse 或 B00 的合成并发计量证明热点收益。

## 2. 发布后的依赖为何稳定

已对生产 `CuePhys/**/*.swift` 搜索 `recordFrame(` 与 `framesByBallName` 写入，并亲读以下链：

| 阶段 / 文件 | 已核锚点 | 结论及边界 |
|---|---|---|
| `Core/Physics/TrajectoryRecorder.swift` | `framesByBallName` 288；`recordFrame` 305–312；`stateAt` 314–327 | frames setter 私有；唯一 append 为 310，`linearQueryBallNames` 同在 recordFrame 更新。stateAt 只读两者。重复时间取首个、非单调/非有限时间保留插入序；不插值。 |
| `Core/Physics/EventDrivenEngine.swift` | `simulatePrediction` 46–73；`completePlanarSpinTail` 79 起；recorder 所有者 884；getter 1169–1170；`recordSnapshot` 1840–1850 | 引擎持有 recorder；真实 frame 写入集中在同步模拟 snapshot。未找到该文件启动 DispatchQueue / Task / async 的路径；取消闭包只读 cancellation，未把 engine 发布给 VM。 |
| `Core/Physics/ShotPredictor.swift` 自由杆 | `simulateFree` 605–648、683–704 | engine 是函数局部对象；同步模拟 625、呈现 spin-tail 完成 630 后才拿 recorder 635、建结果 643。事件/路径/firstContact 在返回前填完。返回对象含 recorder，不含 engine。 |
| 同文件袋口杆 | `runShot` 782–818；`buildPrediction` 448–480；`predictForPositionSolve` 1850–1880 | 局部 engine 同步计算、spin-tail 完成后才返回 recorder。精修会选择另一个完整 candidate；包装必须在最终返回之后建立，不能挂在中途候选上。 |
| `Core/PositionPlay/PositionPlayShotSolver.swift` | `solve` 65–115 | free 79–88 / pocket 111–115 在返回前做取消检查与 cameraPlan；无异步续写。 |
| `Core/Scene/ShotCameraTransitionPlan.swift` | 87–88、116 | 读取 frames；可准备 local interval 索引。该索引不改变 stateAt 使用的 frames / linearQueryBallNames。 |
| VM 交付 | `launchSolveIfIdle` 2676–2746；`SolvedShot` 916–920 | worker 完成 solve 后只把结果投主队列；SolvedShot 的 before/shot/prediction 均为 let。数组是 Swift 值，复制后写其他副本不会改此副本；recorder 是共享引用，稳定性来自上述真实写入边界，不能从 let 推出整个引用不可变。 |
| `Core/Physics/TrajectoryPlayback.swift` | init 368–386；FrameWrites 675–690 | init 复制/排序 frames 到自身字典；FrameWrites 管 node 呈现闭包，并非 recorder frame 写入。 |
| `Core/Scene/PocketRailInventory.swift` / `Core/Physics/PocketNetPresentation.swift` | timeline 106–151、beginShot 243–250 / attach 495–569 | attach 会改 collection tails、planarTailOccupancy、pocketContactSounds；`recordPlanarCollectionTail` 不写 frames。不能据此缓存任意 Playback 状态或全部 recorder。 |
| VM 实际播放 | 3102–3143、`launchBalls` 3148–3175 | 运杆探测和正式 rail Playback 复用 recorder；只有呈现，没有回调 engine 继续模拟。 |
| 另一个生产 frame 写入者 | `Features/SeparationPractice/SeparationPracticeRecord.swift:87–105` | 恢复时先新建 recorder 88，再追加 durable frames 89，构造结果后返回；不是续写已发布的 PositionPlay recorder。 |

`ShotPrediction` 本身仍是可变 struct（ShotPredictor:90 起），任意测试/未来业务仍可在同一 recorder 追加帧。B00 已写这种反例，因此原始 `prediction.firstCueImpact / cueRouteBoundary / cueRouteSections` 必须继续实时读取，不能偷偷变成全局缓存。`materializeBankKick` 1085–1114 也会在发布前补充路径/firstContact；仅将其最终 result 包装，不能按之前 recorder 身份复用旧事实。

## 3. 最小改法与传递路径

建议只动 `TrajectoryRenderer.swift` 的共享派生/渲染接线、`PositionPlayViewModel.swift` 的结果包装/消费，以及获准的针对性测试。不要改物理算法、帧写入、候选搜索、回放算法或格式。新增类型可放在现有文件中，避免工程配置变更。

1. 增加内部 **完成结果呈现包装**（示意名 `CompletedPredictionPresentation`）：持有 `let prediction`，在 MainActor 使用一个引用 memo。构造只捕获完成结果，不做排序/扫描；分别懒算首碰、route sections、二维 route 数组。两个 SolvedShot 值副本必须共用这个引用。不要把整个最终 UI snapshot 缓存下来。
2. 维持现有 raw computed properties 为原实现与未接入方 fallback；memo 首次可直接调用它们，不复制算法。首碰状态用 `uncomputed / computed(CueImpact?)` 等显式两级状态，`computed(nil)` 必须命中。禁止 `memo?.impact ?? prediction.firstCueImpact`。route 首次内部可能调用 boundary，boundary 的 recorder 缺失分支又调用 firstCueImpact；首次仍可能有这种原有重复，不声称“总共只排一次序”。
3. `SolvedShot` 916–920 新增共享包装；通过显式 MainActor initializer 在最终预测已完成后创建。保留原调用形状可减少广泛改动；检查 Swift actor 编译约束，不为省事用 `@unchecked Sendable` 或让 memo 跨 worker 可变共享。
4. `launchSolveIfIdle` 2708–2746：在主队列由 `resolvedPred` 建立**同一个**完成包装/SolvedShot，preview 2712 与 current 2745 用同一份。保持 rerun 调度 2703–2706、preview epoch/context/board/cancellation、gen 严格出杆判定、`matchesPreviewContext` 失败 return 的顺序与行为。不得为了复用让过期结果进入 current。构造惰性，因此不让被丢弃结果增加派生工作。
5. 私有 `drawTrajectory` 2952–2980 改接完整 SolvedShot，而不是 prediction 与单独 cache 两个可能配错的参数；`applySolvedShot` 2812–2815 → 私有 apply 2818 也显式携带该包装。实际四个调用：sequence repaint **703**、ordinary repaint **712**、过期但允许显示的 preview **2722**、正式 apply **2879**，逐个接线。不能让 draw 从全局 `solvedShot` 找缓存，否则 preview 会读另一个结果。
6. `refreshFreeAimPrediction` 2069–2115 用 `displayedPreviewShot` 自带 memo：**2088** route 与 **2090–2091** CGPoint map 复用；**2095** 首碰复用。无 closeupSnapshot / minimal 仍不计算 route；ghost 独立时只算首碰。minimal 当前输入方向与 scene clipping 必须继续每次动态算。
7. `TrajectoryRenderer.draw` 139–184 增加完成包装入口，内部依次把 memo 传给 `drawPostContactPair` 188–210、`drawCueRoute` 215–220、`placeGhost` 261–302。原 raw draw 接口仍能正确运行，并为未接入消费者走原逻辑；禁止全局替换所有 ShotPrediction 消费者，A1b 独立验收。若用 optional cache 内部实现，必须显式区分 cache 不存在和缓存结果 nil，并仅由持有同份 prediction 的入口调用。

可提前拒绝的实现：每次 refresh 新建 memo；每次 preview/current 各新建一个；缓存只加在新 helper 但旧画线/首碰调用仍执行；只缓存 routes 却每输入重新 map CGPoint；给帧写入追加全局 revision；用输入方向作为缓存 key；给每个结果单独注册通知或维护无界结果字典。

## 4. 身份、释放与不能混用的语义

- **身份**是完整完成结果包装；字段包括结果的 events、cuePath、firstContact 与该发布边界下稳定的 recorder frames。新预测/新恢复结果建新包装。没有跨结果按值命中，所以不需要昂贵数组哈希；同 recorder 的新包装也必须重新计算，raw 路径始终看到后续帧变化。
- **细节/开关不是物理 route key**：它们决定要不要读某项，不能改物理事实。首碰缺失不回退成几何 ghost；targetCenter 缺失仍在消费时用当前 scene node。`showLines/showGhost/showsShotAssists`、ghost 目标可见性、contactDot、当前 freeAim、特写门控、固定亮度 1 都实时处理，保持现行 TP15 v81.1/v81.2。
- **容量**：每个仍被业务持有的完成结果至多一组 route 与一组 CGPoint route，无跨结果表。P 点有碰撞路径的 solid+dash 元素总数不超过 P+2；普通无碰撞保持原 cuePath 值共享，不新增物理帧副本。可复算新增 payload 上界为 `(P+2) × (MemoryLayout<SCNVector3>.stride + MemoryLayout<CGPoint>.stride) + O(1)`，数组容量、对象头和原预测 CoW 引用另测，不能拿 payload 当实际堆字节。
- **结果数不能写死为 2**：current/live 可不同，`replayReturnSolvedShot` 3542/3604 保留回放返回结果，runCueStroke 完成闭包 3141–3143、sequence camera 回调也会短暂持有。按实际存活的不同包装 R 计 `sum O(P_i)`；不改回放/撤销保存语义来压内存。现有 `lastPlaybackContext` 保存原 prediction，重打 3502 会新包装；这不等于可以跨恢复共享旧 memo。
- **失效/内存压测**：提供仅清理可重建派生值的 `discardDerivedStorage()`，保留原结果、当前 UI 与业务状态；测试清空后再次消费精确一致。如接内存告警，在 VM init 31 / deinit 1073 建一个 owner 级弱引用 observer，并清理 current/live/replayReturn 三个已持有槽，避免每结果 observer 与全局表；短期闭包中未在槽内的结果随原闭包释放，不能宣称一次告警立即释放所有引用。若实测这些短期持有形成额外保留，再回到设计审查，不能通过删除回放上下文解决。
- **sequence 范围**：3977 与 3984 的同一 pred 被两次包装，若保留现状仍正确但会失去复用；可局部改为 callback 捕获同一个本次局部 SolvedShot，不能读取届时可能已替换的 `self.solvedShot`。该路径不算每日连续输入收益；所有 sequence 新包装默认惰性，避免整段历史预计算。
- **DailyCloseupTrajectory 不等同 route sections**：AimCloseupBuilder 239–260 取输入顺序的首个 cue cushion、按时间距离最近的 recorder frame，再取最近 display 点的下一点；route boundary 使用已排序事件和 `stateAt` 下界，并含球碰。首批保持 VM 2979 原调用，不用已缓存 boundary 替换。它的扫描仍存在，应列为残余成本；若要另缓存，必须保持原函数、按该函数实际 detail 语义独立验收。

## 5. 最小新增验证与真实工作计数

以下为**建议新增测试名**，不是现有 selector，也不是已运行证据；实施后以实际 XCTest discovery 为准。原 B00 比较器/附件可复用，生产算法不能在测试中重写一遍作对照。

| 建议方法 | 必须真正执行的正/反控制 |
|---|---|
| `testCompletedDerivedValuesMatchRawAcrossFixturesAndNil` | B00 全部夹具 raw 对照；第一次及 N=240 后位模式/optional/顺序完全相同；首碰 nil 多次不再触发原首碰派生；空/非有限/重复时间兼容不改。 |
| `testNewCompletedResultInvalidatesWithoutCachingMutableRawPrediction` | 同 recorder 追加 frame：raw facts 改变、新包装读到新结果；不假设旧完成包装可承受续写。改变 events/firstContact/cuePath 的副本各自新包装；owner A 与 B 不串值；清空 memo 后重建同值。 |
| `testPreviewAndCurrentShareOneCompletionDerivedValues` | 真实 VM 完成交付时连续预览/current 共用同一 memo 身份；分别消费 repaint、free aim、正式 apply，只有首次有工作。过期可显示结果和严格 current 的包装不同，晚到/取消不能串用。仅造两个引用指向同一个测试对象不算验证交付接线。 |
| `testMinimalAndAbsentCloseupDoNotBuildUnusedRoutes` | 有效首碰但 minimal / 无 snapshot / showLines=false：保持现有分支实际所需工作；仅未请求 route 的情况 route 构建为 0。切到非minimal并创建 snapshot 才首次构建；切回及再切不改变当前方向/亮度。不能错误要求所有 showLines=false 都无首碰，因为 ghost 独立。 |
| `testPlaybackPresentationKeepsCompletedFrameDependencies` | 真物理入袋预测，快照全部 frames 与派生值；先 nil railInventory Playback，再真实非空 PocketRailInventory 触发尾段重排，after 精确相同；允许 tails/sounds/occupancy 合法变化。另测无入袋，不能只用 attach 早退场景。测试线程/scene inventory按现有 MainActor约定。 |
| `testDerivedMemoReleasesWithOwnerAndRebuildsAfterPurge` | 弱引用观察旧包装在相关结果/回放/闭包引用移除后释放，重复新结果不积累；业务仍合法保留的 replay result 不作泄漏。清理派生值不清理当前画面、不改变出杆/回放资格。 |

**G2 计数必须落在真实生产工作位置**：首碰 sort 调用和实际 event 检查（Renderer 18–28）、boundary sort/检查（34–44）、hasCollision 检查（50–56）、segment distance 每次实际循环（63–70）、实际 CGPoint map 元素（VM 2090–2091 / 新 memo）。可以 DEBUG probe 通过现有线程安全 profiler 计数；独立测试命名空间，计数前后取差，不用共享 begin/end。排序函数调用次数与 comparator 次数是两个口径，不用 E log E 公式冒充实测。检测漏接旧入口时，应同时观察原始算法 counters 和 memo miss，不能只数 helper hit。

计数夹具：P=201、有碰撞、非末端 boundary，raw route 连续消费 240 次的 segment 检查预期 **240×200=48,000**；同一完成包装首次 **200**，后续增加 **0**。solid+dash 本夹具为 52+151=203，因此二维转换首次 **203 个点**，其余读取 **0 个新点转换**。这些只是待执行断言预期；尚无实测。ghost-only/no-hit 必须验证合法早退，不能拿 0 工作冒充有碰撞路径性能。

两个收益口径要分开：无清理的同结果 epoch，每个请求过的分量首次 1 次；清理后新 epoch 允许重新算 1 次。首次 boundary 的 fallback 可能额外进入 raw firstCueImpact，记录真实 count 后冻结，不为获得漂亮数字调整算法或同时间事件排序。

## 6. 既有回归、局部 UI 与收口

先执行 B00 第 1 节三项既有 + 新增三项，A1a 再补针对性缓存测试与 B00 报告第 3 节的既有 15 项候选（真实类是 `V80PredictionDisplayTests` 与 `ContinuousTrajectoryPreviewTests`）。按 selector 选择，不整文件运行；该文件还有写盘/媒体测试。宿主 App 初始化、偏好/内存数据库边界与 B00 报告保持一致，不能把 `-v50.inMemoryStore` 宣称为全 App 隔离。

共享宿主已核：FreePlayView 的 VM 30/203–221，usesCoreTemplate 恒真 243，setup 624–630 打开连续预览；页标题 249 包含每日清台、自由击球、分离角与走位、多球、蛇彩/编辑入口。本批优先每日/FreePlay实际连续输入；其它宿主受共享默认包装接线影响，要保留至少局部等价回归，不能称全页均已验证。A1b 的教学/翻袋/颗星仍 raw fallback，未接入就不宣称收益。

局部 UI 对照必须覆盖每日 3D 连续调方向/力度/打点、慢求解完成期间固定亮度、minimal 当前方向线、core/full 实虚线、首碰其他球/无首碰、临时俯视及返回、辅助线隐藏/再开、出杆/回放/重打、页面离开晚到拒绝。暂不改构图、机位、采样/帧率/画质。现有偏好 UI 方法 `testLocalTrajectoryHiddenMemoryAndGlobalSameDetailUnhides` 的类为 **TablePreferencesUITests**；DailyAdaptivePanel 需配置 **DAILY_ADAPTIVITY_DIR** 输出，不能裸选后将无证据运行算通过。本报告没有新运行任何 UI。

拒收条件：任何位模式/顺序/optional不同；缓存穿过不同完成结果；同次preview/current重复派生；minimal/未显示路径被提前求值；target fallback/门控变旧；原始可变prediction读取不再更新；内存随历史结果无界积累；取消/代次/保存上下文改变。若源码出现新的已发布 recorder 帧续写者，立即撤回本地不可变假设，先处理所有权边界，不能追加指针 key 掩盖。G1/G2通过仍只能报告等价及工作减少；CPU、分配/内存、首结果延迟与真机FPS均需后续同配置实测。

## 7. 亲读源码 SHA-256

所有路径相对仓库根；SHA 与上述冻结行号配套，不以文档 HEAD 代替文件身份。

| 文件 | SHA-256 |
|---|---|
| CuePhys/Core/Scene/TrajectoryRenderer.swift | `4258dc35ee3ead9b71b33bea286ad9a03c55b693624a41014be54e308dc9921b` |
| CuePhys/Core/Physics/ShotPredictor.swift | `26cf951ac696cb9e4a521c16902cfdd137851c7cd1b815ae502163024bd76836` |
| CuePhys/Core/Physics/TrajectoryRecorder.swift | `511525e2805f60f09c1fe0fd34ae5946cad39ff62b30f5676d5197b63bde3a9a` |
| CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift | `eb2aebd5446d5dd7f6ff3a0415f34bd857b4603374bec92f82e96cb0f47417bc` |
| CuePhys/Core/PositionPlay/PositionPlayShotSolver.swift | `888ee2db7cbcbfd7e46ad2d16b8aeb1189259bc78b257a1c8f80079c62624b6c` |
| CuePhys/Core/Physics/EventDrivenEngine.swift | `f1ee4ab0ef3d09ec5ebcad1de7c68dee460035294b3e26850ad8b65db57652fe` |
| CuePhys/Core/Physics/TrajectoryPlayback.swift | `e59625d0cfd62b9a9be9266a8b1f47b4e74639c4259dbef78a4bd46a19421fee` |
| CuePhys/Core/Scene/PocketRailInventory.swift | `18b6ccbdacaf636bd1f4bc9e5ea4b7d302c697a7d1c7ee8ae99d5a5e5ed0c380` |
| CuePhys/Core/Physics/PocketNetPresentation.swift | `c6be33391d8675ce5efaf86696281a34f95802c67bca5b3e1c9cd2375744cdcb` |
| CuePhys/Core/Geometry/AimCloseupBuilder.swift | `d6b5e951b61d78bcba126ea3d6c2f650e17332266870f5e4e65fc10dffdd3625` |
| CuePhys/Features/SeparationPractice/SeparationPracticeRecord.swift | `685402cfe7c3f84709f5b5ad1a46044d785c6b5ca3938ab53d52fc37f8ebd4c2` |
| CuePhys/Core/Scene/ShotCameraTransitionPlan.swift | `ea2b6b44539381240a484de8418f8b7747c930e27111220a78c34cc74a9bc972` |
| CuePhys/Features/PositionPlay/Views/FreePlayView.swift | `5d8dabdd7d10d78b21a06ba606be79c94d3dac18781856068fbddefc04f3bc67` |

交付状态：所有权静态论证和实施/测试设计完成；A1a生产改动 0、测试运行 0，等待主控验证 B00 后另行派发实施。
