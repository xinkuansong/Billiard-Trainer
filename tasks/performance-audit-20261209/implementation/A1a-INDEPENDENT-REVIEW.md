# A1a 独立只读复核

日期：2026-12-09。复核角色：独立实现审查，沿用当前会话模型。主树 HEAD：`c9a35029451b7648a63532272dfed29173fceeea`；实际对象是该 HEAD 上的当前未提交候选文件，以下 SHA 为本次读取身份。

**结论：未发现本批新增的静态阻断，可以继续中央冻结验证；本报告不替代测试执行、原生画面对照或真机性能验收。** 已完整读取两处生产 diff、8 项新增测试及其关键 helper，沿实际调用链补读求解交付、帧写入、回放重排、序列/重打/回放恢复和真实 FreePlay 消费者。未修改生产或测试，未构建、运行设备、模拟器或网络；仅新增本报告。主控已修复的测试 4785 行位模式比较不再作为待办。

## 1. 文件身份

| 文件（仓库相对路径） | SHA-256 |
|---|---|
| `CuePhys/Core/Scene/TrajectoryRenderer.swift` | `d5fb1270784c3e74001d7b9652960800eacc6e38ca4ffeffddcafdd58491e04c` |
| `CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift` | `45f10ef4834e4221ba19fec49deb5cf7e73419611d53ca4d8601dee6000cb1d1` |
| `CuePhysTests/TrajectoryRendererTests.swift` | `63c89bf10a0aa8ff627f248812a9a932d60cf8dae861110924e4b7703f0b0e96` |
| `CuePhysTests/PositionPlayFreeAimTests.swift` | `81b976e6dad6623fd345ee7f4ed47f6fa8146fc19f86ce099c1e1c1728f8a48a` |

前三项与 A1a 原交接一致；最后一项包含主控已修复的位模式断言，应使用本表当前身份，不能沿用原交接 JSON 的旧测试 SHA。

## 2. 完成态 frame/event 所有权

- `ShotPrediction` 是值类型；`events`、`cuePath` 等为数组值，而 `recorder` 是引用（`ShotPredictor.swift:90–155`）。`SolvedShot` 的预测和 presentation 均为 `let`；初始化创建一个 `CompletedPredictionPresentation`，两者持有同一结果的值副本与同一 recorder（VM:929–939）。没有按 recorder 地址或参数散列跨结果复用的全局字典。
- 普通真实入口 `launchSolveIfIdle` 在串行 worker 执行 `PositionPlayShotSolver.solve`，返回后才在 main queue 创建 `SolvedShot`（VM:2684–2729）。自由模式 `simulateFree` 先完成 engine simulation 与必要的 spin tail，再获取 recorder、构造轨迹和 events；袋口模式同样先结束 `runShot`（`ShotPredictor.swift:604–695, 803–818`；`PositionPlayShotSolver.swift:65–124`）。engine 未通过结果向 VM 逃逸。
- 本次对生产 `recordFrame` 写者的搜索及源码核读：`TrajectoryRecorder.swift:288–326` 只公开追加方法，frame 字典为 `private(set)`；引擎写入在 `EventDrivenEngine.recordSnapshot:1839–1851`。另一个生产调用是 `SeparationPracticeRecord.swift:89` 的记录恢复，不是本批 PositionPlay 完成态入口。未发现该 VM 发布后继续推进同一个 engine 的路径。
- `firstCueImpact`/`cueRouteBoundary`/`cueRouteSections` 实际依赖 `events`、`cuePath`、`firstContact` 和 `recorder.stateAt` 的 **frames**（renderer:18–103），不依赖 collection tails、声音或现场 rail inventory。逐项比对并做只读文本核对：去掉新增 DEBUG 探针及空白后，原 `ShotPrediction` 扩展与 HEAD 相同，未替换排序、相等时间处理、分段或回退算法。
- 回放确会修改 recorder，因此不能称整个 recorder 不可变。`TrajectoryPlayback.init:368–385` 调 `beginShot/attach`，`PocketNetPresentation.attach:495–569` 改 `collectionTailsByBallName`、`planarTailOccupancy`、`pocketContactSounds`；`recordPlanarCollectionTail:195–200` 不写 frames。`stateAt` 使用原始 frames，不使用 tail。缓存的四项事实不受这些已核对的修改影响。
- 序列的 `SequenceReplayResolver.solve:6–50` 为同步完整结果；静态序列缓存为 `ShotPrediction`（VM:4200–4208），每次呈现构造新的 `SolvedShot`（4281/4425）。guided 路径 3999 行把同一完成态传到相机等待后，等待仍由 `scheduleGuidedSequence:3900–3912` 的 generation/revision/isSequencePlaying 门控。银行备选、重打和回放恢复分别在 2787、3524、3570–3579、3716–3731，未绕开原有效性判断。

**保留风险 R-A1a-1（非现行阻断）：** 完成态是调用契约，尚未由不可变 recorder 类型强制。`CompletedPredictionPresentation.init` 接受任何 `ShotPrediction`；未来若发布后继续 `recordFrame`，旧 memo 会失效。新增“raw mutation”测试有意证明 raw 仍可变，并只消费新 wrapper，不能把它描述成旧 wrapper 自动失效测试。本次已核入口没有此种写者；扩展入口时必须重新验证这个边界。

## 3. 当前解、连续参考和失效

| 实际边界 | 核对结论与锚点 |
|---|---|
| 当前可执行解 | `currentSolvedShotForDisplay` 要求盘面、目标/袋口、力度、打点、自由方向完全匹配（VM:738–746）；`play:3117–3127` 仍要求非计算/非拖动、当前解、feasible、final state 和 recorder，不消费 `livePreviewShot`。 |
| 连续物理参考 | `matchesPreviewContext:751–761` 保持盘面和选择上下文一致，允许旧力度/方向仅作参考；`displayedPreviewShot:764–768` 优先当前解再取 live preview。新 memo 只保存该次已完成的事实，没有扩大接受范围。 |
| 有效连续输入 | `requestLiveTrajectoryPreview:2482–2507` 保持单飞/pending，不因每个有效输入取消在途工作；改动参数时 `isFeasible=false`，路线、ghost、contact 的 opacity 仍为 1（771–777）。固定亮度口径没有退回“变淡”。 |
| worker 交付 | 同一个 `completed` 被 preview/current 分支共享（2729–2766）。preview 仍检查 epoch、取消、非播放、同盘面、上下文和完整结果；current 仍检查 generation/非播放。创建 wrapper 不提前求任何派生数据，过期结果不因缓存获得发布资格。 |
| 清台/离页/上下文切换 | `invalidatePendingPredict:2390–2405` 作废 generation、取消调度/任务并结束 preview；`endLiveTrajectoryPreview:2525–2533` 清除槽位并推进 epoch；`cancelInteractiveTrajectoryPreview:2583–2589` 和 `clearTable:3826–3853` 清显示。A1a 未删除这些门控。 |
| 最小线 | `usesCurrentFreeAimLine/displayedDirection:780–787`、`refreshFreeAimDirectionLine:2645–2659` 仍由最新输入控制，不改成缓存里的旧方向；已完成物理轨迹用于其他 detail 模式。 |

VM 2409 附近原注释仍含“变淡”旧措辞，但本批不靠注释判定行为；实际固定亮度与当前规范一致。这是既有注释维护项，不是本批代码回归。

## 4. 实际绘制与特写接线

- 四个真实 `drawTrajectory` 入口均改为传入整份同一 `SolvedShot`：序列重绘 716、普通设置重绘 725、连续旧参数参考交付 2742、完成解 `apply` 2897。`drawTrajectory:2973–3002` 使用该对象的 shot 决定 target/pocket，再向 `.draw(completed:)` 传同一 presentation。没有以当前 selected target 给旧结果重新命名。
- `TrajectoryRenderer.draw(completed:):250–257` 从 wrapper 自身取 prediction，内部 core/full/ghost 共享 memo（264–301、308–350、392–438）。showLines、showGhost、detail、可见目标和颜色等仍是每次 draw 的现时 context，未被存进 memo。原 `.draw(prediction:)` 入口仍走 nil presentation，其他页面不会被自动迁移到完成态缓存。
- `refreshFreeAimPrediction:2089–2138` 的非 minimal 2D 路线取 `cueRoutePoints`，首碰/ghost 取同一个 `firstCueImpact`；near/input gate 和 showShotAssists 未变。`FreePlayView:234–243,624–630` 的真实 core host（含每日清台）启用连续参考，`FreePlayView:873–879` 实际将 `vm.closeupSnapshot` 交给 `BTAimCloseupOverlay`，不是只有测试 helper 调用。
- 每日真实 free aim 输入仍走 `currentShotIntent.freeAim → PositionPlayShotSolver.solve → simulateFree`（VM:2792 后；solver:75–91）。本批没有给拖动瞄准接入全目标推荐/BankKick 枚举。
- `scene.closeupCuePath` 在 minimal 下仍按当前方向生成；其他模式仍调用 `DailyCloseupTrajectory.protectedCuePath`（VM:2998–3002），**此受保护路径处理未被本批缓存**。场景节点创建、线段 tessellation 与 redraw 也未删除，不能将派生扫描次数减少表述为整个绘制调用零工作。

**保留风险 R-A1a-2（非现行阻断）：** `drawPostContactPair` 同时接受 raw prediction 和可选 presentation（renderer:308–311），类型允许传错配。当前生产唯一调用来自 private draw，匹配同一对象；没有发现外部错配调用。今后新增直接调用应维持配对，不能任意混用。

## 5. 内存告警与业务

`PositionPlayViewModel.init:31–36` 每 VM 订阅一次系统通知，主 RunLoop 回调，闭包弱持有 self；`discardCompletedPredictionStorage:39–45` 仅清 solved/livePreview/replayReturn 三个当前持有槽位的 memo。`CompletedPredictionPresentation.discardDerivedStorage:172–175` 只重置四个派生枚举，不清 prediction、盘面、参数、事件、录制结果、播放、可执行性或显示节点，也不启动求解。槽位共享同一 wrapper 时重复清空是幂等操作；下次读取从同一完成结果重建。

**保留风险 R-A1a-3（容量边界）：** 不能声称告警会立即回收所有结果内存。当前业务持有的 prediction、场景线、closeup 路线及闭包可能仍持有数组/结果；只清三槽位也不是全局对象枚举。该限制不改变业务，也没有引入全局强引用，但实际内存收益仍需测量；不要宣传“固定最多两个缓存”或“告警清空全部轨迹”。

## 6. 8 项新增测试的独立判断

下表名称前缀统一为 `CuePhysTests/`。这是测试源码审阅；本子任务没有执行这些 selector，不将断言预期写成实测通过。

| selector（类/方法） | 有效验证范围 | 保留边界 |
|---|---|---|
| `PredictionDerivedBaselineTests/testCompletedDerivedFactsMatchRawBitPatternsAndPlanarPoints`（5656） | 16 个固定 fixture，各 240 次；原始影响点/边界/路径逐位比较，并比较平面投影。含 nil、空/单点、无碰撞、同时间不同事件序、重复点、旧无序/非有限数据。 | 原算法作为 oracle；它证明保持原行为，不证明原算法本身正确。 |
| `PredictionDerivedBaselineTests/testCompletedDerivedWorkCountsActualLoopsAndCachesNil`（5675） | UUID+thread-local 作用域记录实际循环/排序/投影入口，raw 与 memo 对照、nil 缓存、清空后重算；JSON 附件保留实际读数。 | 48,000→200 段、48,720→203 点、240→1 排序是此固定 201 点 fixture 的断言预期，必须等中央 xcresult 附件后才能称测得；不是毫秒/FPS。 |
| `PredictionDerivedBaselineTests/testCompletedResultIdentityPurgeAndReleaseKeepRawMutationLive`（5720） | 新结果换身份、无全局缓存强持有、purge 重建；raw 数据继续可变的反例明确。 | 不消费被非法修改 recorder 的旧 wrapper；不能声称自动侦测这种变化。 |
| `CompletedPredictionRendererTests/testRawAndCompletedRendererProduceIdenticalGeometryAndGhosts`（5794） | 真预测命中/未命中 × 各 detail × lines/ghost 开关，比较实际几何 sources/elements、材质数值、节点属性和 ghost/contact；候选前扰乱 ghost，避免空操作蒙混。 | 覆盖 `.positionPlay` free shot；不是 GPU 像素对照，也不是所有 pocket/target/选项穷举。 |
| `CompletedPredictionRendererTests/testRendererLazinessAndRepeatedDrawHaveNoDerivedWork`（5840） | 隐藏状态不求派生数据、minimal 不求路线；12 次 full 重绘复用路线/影响点。 | 方法名的 “NoDerivedWork” 只指首次之后被计数的派生项；场景重建仍执行。 |
| `PredictionDerivedBaselineTests/testPlaybackRelayoutDoesNotMutateCompletedFrameDependencies`（5883） | 真实落袋→无 inventory playback→已有 1 球 occupancy 的 relayout，显式断言分支到达，比较全部帧时间/位置/速度/角速度位模式和状态，并比较 raw/memo 事实。 | 不是未来所有 recorder writer 的证明，需结合上面的现行写者审查。 |
| `ContinuousTrajectoryPreviewTests/testCompletedMemoIsSharedByDeliveryRepaintAndContinuousInput`（4713） | 真实 VM 完成结果、40 次实际设置重绘/特写；12 次方向输入复用旧 memo、不能击球、固定亮度；新完成结果 current/livePreview 同一对象，最终方向跟随。 | 使用真实 VM/Scene 而非原生手势 UI；最终数值只单独断言方向 x，完整意图门控另由源码与既有回归覆盖。 |
| `ContinuousTrajectoryPreviewTests/testCompletedMemoMemoryWarningClearAndLateDeliveryLifetimes`（4766） | 实际通知投递、同对象 purge/重算、盘面位模式不变；clear 后拒绝旧交付，弱 memo 释放，closeup 消失。 | 清台后 350ms 是测试等待，不是取消尾延迟测量；单例 VM 情景不等于所有生命周期容量验证。 |

测试作用域使用唯一 prefix、线程局部恢复而非全局 profiler reset；实际计数探针在 DEBUG，release 无探针。中央仍应按 `A1a-TESTS.json` 执行新增 8 项与既定 18 项回归，核验附件，并按冻结身份完成每日 3D 原生消费者图像/交互对照。若中央队列已有执行结果，以其 xcresult 为准，本报告不重复报运行结果。

## 7. 支持源码身份与交接

支持文件仅按上述调用路径和有关区段补读，不声明整文件全面审计：

| 文件 | SHA-256 |
|---|---|
| `CuePhys/Core/Physics/ShotPredictor.swift` | `26cf951ac696cb9e4a521c16902cfdd137851c7cd1b815ae502163024bd76836` |
| `CuePhys/Core/Physics/TrajectoryRecorder.swift` | `511525e2805f60f09c1fe0fd34ae5946cad39ff62b30f5676d5197b63bde3a9a` |
| `CuePhys/Core/Physics/EventDrivenEngine.swift` | `f1ee4ab0ef3d09ec5ebcad1de7c68dee460035294b3e26850ad8b65db57652fe` |
| `CuePhys/Core/Physics/TrajectoryPlayback.swift` | `e59625d0cfd62b9a9be9266a8b1f47b4e74639c4259dbef78a4bd46a19421fee` |
| `CuePhys/Core/Physics/PocketNetPresentation.swift` | `c6be33391d8675ce5efaf86696281a34f95802c67bca5b3e1c9cd2375744cdcb` |
| `CuePhys/Core/Scene/PocketRailInventory.swift` | `18b6ccbdacaf636bd1f4bc9e5ea4b7d302c697a7d1c7ee8ae99d5a5e5ed0c380` |
| `CuePhys/Core/PositionPlay/PositionPlayShotSolver.swift` | `888ee2db7cbcbfd7e46ad2d16b8aeb1189259bc78b257a1c8f80079c62624b6c` |
| `CuePhys/Core/PositionPlay/SequenceReplayResolver.swift` | `adec16004e11e87eb60dcc9002392a008336f208d217423b1b7b8e5868c52ae3` |
| `CuePhys/Features/PositionPlay/Views/FreePlayView.swift` | `5d8dabdd7d10d78b21a06ba606be79c94d3dac18781856068fbddefc04f3bc67` |

本批新增代码阻断：0；保留契约/容量风险：3。无须为本次静态结论追加生产改动，继续主控中央验证队列；若实测失败，按冻结源码和具体 selector 返回诊断，不能由本报告推定通过。
