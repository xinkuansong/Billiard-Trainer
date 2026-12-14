# R1b / D1 实施预飞

2026-12-09；状态：只读预飞完成，尚未实施。生产源码 HEAD 为 `c9a35029451b7648a63532272dfed29173fceeea`。本子任务未构建、未运行测试或 App、未操作设备及用户数据库；仅新增本文，未写生产/测试。首次核查生产/测试 tracked diff 为空，末次复核出现并发任务的 `CuePhysTests/TrajectoryRendererTests.swift` 差异，本子任务未触碰，不能据此宣称整个共享工作区零差异。

用户已授权首轮 B00 → A1a → R1b → D1 → D4 → D5；本子任务仍只获预飞授权。**B00 通过和主控具体实施派发是后续写入前置**。事实入口为主树 `planning/PLAN-v1.0.md`、`P1-RENDER.md`、`P3-DATA-UI.md`、`INVARIANTS-AND-VALIDATION.md`。已按项目 adapter、SwiftUI Developer 角色/20 规则、设计系统技能及球桌规范相关项核读；不新增模型选择或工作树流程。

## 写入排程建议

| 子批 | 最小生产文件 | 后续测试写入候选 | 边界 |
|---|---|---|---|
| R1b | `CuePhys/Core/Scene/MobileReferenceLighting.swift` | 扩充 `CuePhysTests/ClothAppearanceTests.swift`；如需 UI 验收，修正 `CuePhysUITests/ClothColorUITests.swift` 的旧导航 | 两个 uniform writer 共用材质自持有标记；不改场景更新、shader、画质或球树遍历 |
| D1 | `CuePhys/Features/Training/Views/PlanListView.swift`；`CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift`；`CuePhys/Features/Profile/Views/TrainingGoalView.swift` | 扩充现有聚合/心得/目标测试，必要时新增一个 D1 聚合测试文件；计划列表 UI 用例需更新入口 | 只做同次内容求值的局部快照；不改 Query、持久化、保存事务、历史口径或跨求值缓存 |

两个子批没有结果正确性依赖；上述顺序用于独立验收与减少同时写入。测试文件最终名单应在 B00 证据和实施差异确定后冻结，不为本预飞先创建测试。

## R1b：两个实际 writer 与材质生命周期

已核源码：`MobileReferenceLighting.applyBall` 283–298 在安装球 shader 后于 291 写绿色；`applyClothBounce` 300–308 在 303 检查 shader 包含 `selectedClothAlbedo`，于 304 写当前颜色。生产全仓检索的该 uniform 写入口只有这两处。

具体改法：

1. 在同一文件加入私有的材质标记和统一写入 helper。标记随 `SCNMaterial` 生命周期持有，保存最后**实际提交**的 Float 三分量及安装身份；不建全局强引用字典。可用关联对象，标记带 weak owner，命中必须 `owner === material` 且值完全相同，防止拷贝后错误继承命中资格。不得量化色值。
2. `applyClothBounce` 保留原 shader 检查与遍历；确认标记有效且相等后，在构造 `NSValue` 之前返回。第一次遇到、新材质、未知/失效标记必须写入并记录。可将当前颜色的线性转换移到本次遍历之外，但不顺便引入全局颜色缓存。
3. `applyBall` 重新安装 shader 时必须实际写入绿色，再更新/重置标记。非绿台呢重新安装后仍由 `applyClothBounce` 恢复非绿；不能仅凭安装前颜色相等跳过绿色重装。
4. 保持现有线程与 SceneKit 事务边界。不将整个类强行改成 MainActor，不把 live material 图搬到 worker；标记不能通过 Published/UI 状态实现。实施时核清同一 live material 的调用串行性，不能依赖全局计数器“顺便加锁”改变图更新。

材质消费者与反例：

| 已核锚点 | 实际行为 / 必须保留的结果 |
|---|---|
| `AngleSceneView.swift:161–180,259–280` | make/update 均调用 `scene.applyClothColor`，update 的重复工作是真实入口；不增加 scene 级同色提前返回 |
| `AngleTrainingScene.swift:186–195` | 同色仍遍历 `allBallNodes` 并执行现有反射刷新。R1b 仅减 uniform 写入，不承诺消除遍历/反射/contains |
| `AngleTrainingScene.swift:701–736` | `configureBallInstances` clone 后复制 geometry 和其材料（715–716）。新 material 必须能首写，不能被原球标记误命中 |
| `AngleTrainingScene.swift:1599–1693` | P01 默认共享材料；仅 `isolatesTemporaryTopDownMaterials == true` 时复制 materials（1619）。SpatialPractice / SpatialQuiz 设置该标记，需覆盖共享与隔离两分支，不将所有 P01 都当新材料 |
| `BallStickerAppearance.swift:36–55,70–102` | 首次 UV 几何替换保留原 `geometry.materials`，后续主要换贴图；不能假设换贴纸必然产生新材料，也不能借此跳过验证 |
| `AngleTrainingScene.swift:911–933`；`ClothAppearance.swift:71–82` | 重装 reference、贴纸更新及同色 `apply` 返回 true 都保留；新球/重建/重装后值必须正确 |

验收先计实际 writer：独立 fixture 的 K 个兼容材料连续 U=120 次同色调用，冷标记写入至多 K，后续 119 次为 0；已有有效标记则第一轮也可 0。K=16 时原路径 1920 对 `NSValue/setValue` 是算术参照，K 须按真实材料数计，不按球数冒充。安装写入、换色写入、新材质写入分开计；不同颜色实际写值、shader、亮度、贴图、球姿态和截图仍与原路径相等。

必要新增断言：同色重复；root/child/shared material；无兼容 shader；copy 首写且原对象不受影响；非绿 → `applyBall` 绿色重装 → 非绿恢复；新球、默认共享 P01 与隔离 P01；弱引用释放。**关联对象是否由系统复制、SceneKit copy 后实际标记状态，尚未运行验证**，不得用未验证的 copy 假设跳过首次写入。

## D1：只在同次求值复用，不覆盖当前 dirty 字段

| 文件/函数（已核行） | 具体实现 |
|---|---|
| `PlanListView.swift:46–104,180–196,231–242` | 在已加载且有自定义模板的内容分支生成一次 `TemplatePracticeCounts.make`，把对应 `practiceCount` 传给每个 card；空/加载分支继续不算。保留 ForEach 身份、排序、滚动、菜单与官方计划分支 |
| `TrainingNotesView.swift:45–52,65–116` | 每次 body 固定本次 trimmed search，过滤得到一个 visible 数组，再生成 day groups；`isEmpty` 与列表共用。原空提示依据 raw `search.isEmpty`，不能因 trim 改掉空白搜索的提示语义 |
| 同文件 `TrainingNoteCollectionDetail:144–228` | body 内 records / firstID 各取一次，count、ForEach、首行样式、empty、toolbar 都从同一快照读取。仍保留原 reportingDate 日期判定、权限、retainedIDs 与排序 |
| 同文件 `beginEditing:248–254` / `save:256–271` | **动作发生时重新读取当前 records 一次**，同时生成 retainedIDs 和 drafts；不捕获过期 body 数组。`onAppear` 同理取当前值。body 不重填 drafts；保存仍对现有 drafts 做即时数组快照，失败保留草稿，取消行为保持 |
| `TrainingGoalView.swift:124–175,237–258` / `TrainingGoalMetrics.daysTrained:27–33` | 同次进度内容固定 now、Calendar、goal，周/月各调用原 `daysTrained` 一次并复用计数、进度、文本。首批可保留两个不同 since 的原 helper 调用，避免顺便重写聚合算法；不承诺只扫一个 S。周目标 ≤0、月 weeksElapsed 与限幅公式不变 |

`TemplatePracticeCounts.make` 位于 `TrainingHomeViewModel.swift:569–583`：owner、drill kind、非空 entries、template/nil sourceKind、sourceId/planId 回退、有效 UUID 和符合条件后才去重 sessionID，均保持。无需改该 helper。

目标页使用 `daysTrained`，不是 `monthlyOverview`。原 `reportingDate >= since` **没有上界**；不能补排除未来数据、换更宽泛活动口径或增加新 timer。日期/时区、权限、owner、Query 对象字段或关系变动按现有观察触发新求值，不保留上一轮结果。

额外空间为本次求值的引用数组/计数/集合，不复制完整模型载荷，不新增 State 缓存、跨 body memo、后台摘要或 context refresh/save/rollback。`TrainingUtilityStore.saveJournal:160–208` 仍按注册模型及 before 值发布回执；D1 不碰该服务，也不能用聚合结果回灌模型。脏字段反例包含 duration=999、note、日期、sourceKind/sourceId、entry 关系换父；求值前后字段、dirty 状态及待保存内容不得变化。

数量验收按**实际一次内容求值**计，不把 SwiftUI 多次 body 求值假定为一次：8 卡、S=10000、5 次求值时模板检查 400000 → 50000；心得列表原两个 visible 使用点 → 一个过滤快照。详情静态调用点在非编辑态为 n+4 个 `records` 读取（count、ForEach、n 次 first、empty、toolbar），编辑态少 toolbar 一次；onAppear 另计事件。这比旧规划“5 条核心内容 8 次”的口径更完整，实施计数应明确覆盖区域，不能混作实测。目标周/月分别最多一次求值，不用降低业务更新频率取得次数下降。

## 已有可用验证入口与需修正项

以下 selector 的测试声明及相关方法体已读；**均未运行**。scheme `CuePhys` 的 TestAction 包含 `CuePhysTests`、`CuePhysUITests`，两者 `parallelizable=NO`。后续由主控按 B00 和模拟器租约确定 destination，不在预飞执行命令。

| 真实 selector | 用途 / 限制 |
|---|---|
| `CuePhysTests/ClothAppearanceTests/testRailAppearanceSurvivesMaterialLifecycles` | 颜色、新实例、overlay、重建等原生命周期回归 |
| `CuePhysTests/ClothAppearanceTests/testApprovedBrightnessSurvivesAppearanceAndSceneRebuilds` | 亮度与贴纸/重建保持 |
| `CuePhysTests/ClothAppearanceTests/testIsolationRestorationAndShadowBindingsAcrossPipelines` | pipeline、材料身份、姿态/阴影保持 |
| `CuePhysTests/ClothAppearanceTests/testRenderPaletteAndGreenRestoration`；`testReferenceLightingPaletteAndBounce` | 实际 SCNRenderer 快照、球 uniform、恢复绿色；尚无重复写入/copy 标记计数断言 |
| `CuePhysTests/V54ScheduleDomainTests/testTemplateSessionCountsRemainSeparateFromDrillCounts` | 模板计数、旧记录、重复 ID、外 owner、空 entries 等；需补无效 UUID 与实际 card 复用计数 |
| `CuePhysTests/TrainingUtilitiesTests/testJournalGroupingAndPlaceholderNotes` | 心得编号空白与日期分组 |
| 同类 `testJournalBatchFailureAndRetryPreserveWholeDay`；`testJournalValidationPreventsPartialWrites`；`testNoteFailureRestoresTextAndRetryQueuesUpdate`；`testScoreFailureAndDeleteFailurePreserveUnrelatedDraftAndFrozenMetadata` | 原失败/重试/dirty 不覆盖；不能单独替代页面草稿生命周期证明 |
| `CuePhysTests/V29W6HistoryStatisticsKindTests/test_weeklyGoal_excludesToolSessions` | 目标 kind 口径；需补固定 now 周月边界、未来记录、0 目标与同次复用 |
| `CuePhysUITests/TrainingUtilitiesUITests/testJournalPagesLight`；`testJournalPagesDark` | 已用隔离 in-memory journal fixture；覆盖搜索、详情编辑、取消/保存与 entry note；实际 AX 有 `trainingHome.moreMenu`、`trainingNotes.day/edit/editor/entry.0/save/record` |

需修正导航后才能作为消费者验收的已有测试：

- `CuePhysUITests/V54ScheduleUITests/testTemplateCardColumnsAndCount` 与 `testV57TemplateBodyEditsAndMenuAddsOnce` 的 planList 分支仍点击“好友”。当前心得测试已断言该入口移除。正式可达链为首页 `trainingHome.moreMenu` → “使用帮助” → 展开“怎样安排今天的训练？” → “浏览训练计划”（`TrainingHelpView.swift:5–14`）。只调整测试进入路径，保留原卡片/编辑/菜单业务断言，不改生产导航。
- `CuePhysUITests/ClothColorUITests/testPalettePersistenceAndTraining` 的台呢选择/持久化段可复用；训练页部分仍走旧的 `angleHomeTab_走位` 及 cameraMode button 查找，需按当前真实 UI 树核对。源码现有 `settings.clothColor`、`settings.clothColor.<rawValue>`、`clothColor.preview`；每日清台 2D/3D 切换当前含 `freeplay.cameraMode` 菜单项，不能仅凭相同标识推定旧 button 查询有效。

新增验证必须保留原候选对照：原聚合实现作为隔离 fixture oracle，比 ID、顺序、每个计数/文本和草稿字段，不能只比总数。至少覆盖同 context 未保存字段/关系、owner/Pro 切换、空/仅编号/中文/大小写/空格搜索、最后一条清空后 retainedIDs、body 到开始编辑之间发生变更、编辑期间重新求值不覆盖输入、取消和保存失败重试。目标边界用固定时间和 Calendar，不能让 old/new 各自读 Date 造成伪差异。

## 实施放行与剩余风险

1. 等 B00 给出真实构建/测试与写盘边界，再逐批派发。R1b 先通过双 writer、copy/重装与数量测试；D1 再通过旧/新结果、实际消费者计数和草稿回归。不能用单个 helper 测试替代实际页面计数。
2. 数量门槛与主线程活动时长分别记录。当前无耗时/FPS/温升改善证明；不承诺百分比。计数探针仅统计实际操作，避免新增 Published 状态引发更多 body/update。
3. 球桌局部适用 TP16/TP27/TP29/TP30/TP35：保留样式、即时可用、渲染生命周期与清理；不重跑无关完整页面迁移。后续画面/交互验收仍需 iPhone/iPad、相关窗口与 Light/Dark；D1 加搜索、键盘、动态字体/VoiceOver 相关项。所有运行项现为待验。
4. copy 元数据、同材料访问串行性、旧 UI selector 的当前原生树是明确待核项。若标记身份无法保证，保持未知材质首写；若 D1 出现 dirty 字段回退、错序、过期草稿或缺更新，撤回该局部复用，不改原保存/查询合同来适应优化。
5. 回退按 R1b 的单文件机制、D1 的三页面局部快照独立进行，保留已通过的另一批及原业务断言；不以默认 fallback 隐去未覆盖消费者。

## 冻结锚点身份

以下 SHA-256 在预飞落盘时重新从主树读取；行号以本轮主树源码为准。文件只列本预飞关键已读锚点，不宣称整仓逐行审计。

| 路径 | 关键行 | SHA-256 |
|---|---|---|
| `CuePhys/Core/Scene/MobileReferenceLighting.swift` | 283–308 | `1eabe842ab0a1a0034d7c80e50dec9fb837734ef5e461a890792058ad53ee1ab` |
| `CuePhys/Core/Scene/AngleSceneView.swift` | 161–180,259–280 | `878e1bab35b8d3f12074ca70282a3b6f11e3bcd16d7199d3d557a82208214a5d` |
| `CuePhys/Core/Scene/AngleTrainingScene.swift` | 186–195,701–736,911–933,1599–1693 | `a179ae1acc3e3fc7acde119e72dccd10b5bf26301135d3ef49be0cae05dfee3d` |
| `CuePhys/Core/Scene/BallStickerAppearance.swift` | 36–55,70–102 | `8a05db73b1e8ae3039c7d8042e6b0c7533389f3a410bcc9a3c7d0ad21a28d8a2` |
| `CuePhys/Core/Scene/ClothAppearance.swift` | 71–82 | `864c7bb78d8c337bb16a3324d50aa3f1a1dded49a80e9221e9305fd624186d59` |
| `CuePhys/Features/Training/Views/PlanListView.swift` | 46–104,180–196,231–242 | `d74f11e1e3835e819b32c981a3f49e1a8b48e46e2e177d9a8db19ce9f7b23ca2` |
| `CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift` | 45–116,144–271 | `6515adc31667668b22fc9d6af6a37b014cc6064daf208b10a1be1c464e1aaacc` |
| `CuePhys/Features/Profile/Views/TrainingGoalView.swift` | 27–33,124–175,237–258 | `c88a0c8df455b9263eeadb4191ba0538ee30dd4a8fbcebeaa13c38e894c4e884` |
| `CuePhys/Features/Training/ViewModels/TrainingHomeViewModel.swift` | 569–583 | `ddf959471f0883c4661fb596244365be60b7fca259904a77afc03bdf1a331ab9` |
| `CuePhys/Features/Training/Views/Utilities/TrainingHelpView.swift` | 5–14 | `6d037e241dc2699748cb7902e87580637c07eaf98adc8cec1a305d80ae6fbd81` |
| `CuePhys/Data/Services/TrainingUtilityStore.swift` | 146–208 | `edd193937f47a0e450ffeee07d97b5ad22ddd1b90daf4cd4f0169112bd6c3502` |
| `CuePhysTests/ClothAppearanceTests.swift` | 8–243 | `f109160d86c58da5e3b385606e8fc01cbbd1b8a34986bf5d67c7c899f849f634` |
| `CuePhysTests/V54ScheduleDomainTests.swift` | 30–58 | `f1c72edf253b731421ad36255ef2dac50b6474f8d62daf1d386fc8d486bf6763` |
| `CuePhysTests/TrainingUtilitiesTests.swift` | 15–64,147–239 | `a7b2852d6ab9ae1a8cc99b64dc7c06193f9aa50505ae6a32ea6d51839ce6220e` |
| `CuePhysTests/V29W6HistoryStatisticsKindTests.swift` | 596–620 | `2f70ca38aa1ab9cc84f36b06ef4d6e00f9e7325d82c793d6121cb57f6622ee25` |
| `CuePhysUITests/TrainingUtilitiesUITests.swift` | 80–130 | `cc5f7cc25d62f0a1fb29b4c082e6c54098c903f8d254131ba1b813082bd58332` |
| `CuePhysUITests/V54ScheduleUITests.swift` | 467–508,564–614 | `fd40e7299afeca8461138f3335f45564b853b1c6f1b6d58a5fe1a0ffa9445904` |
| `CuePhysUITests/ClothColorUITests.swift` | 1–60 | `cffe7ea8fb19bc40b2bedb03a74cba4c497e269257ede545689b969326f1d562` |
| `CuePhys.xcodeproj/xcshareddata/xcschemes/CuePhys.xcscheme` | 55–100 | `df9eecdc3c3be340f5a80d9583cf093150f6efcefc27c361061282255dc90500` |
