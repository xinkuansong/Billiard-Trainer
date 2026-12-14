# 首轮 G3 剩余最小矩阵（静态准入）

2026-12-09。读取真源：`planning/INVARIANTS-AND-VALIDATION.md`、`implementation/CONSUMER-VALIDATION.md`，并重读下列实际 selector、启动/导航/截图 helper 与有关生产消费者。本矩阵先静态复核；随后按主控明确授权仅在 d04c 独立树新增 U11 测试方法，不改生产、不构建、不运行设备或网络。**静态可排不等于已通过。** 当前 iPhone 17 Pro / 26.2 的 before-r2 15 项为 12 passed / 3 failed / 0 skipped；该证据不能记成 iPad 或最低 17 通过。

按主控最新收口，建议最小执行量：**同型号 iPad mini 6 / iOS 17.0，原版 11 个原生方法，候选同 11 个原生方法加 7 个关键逻辑/集成方法。** 共 29 次方法执行，非 29 个新测试。U11 已交单方法补丁，须主控审入两侧后才能按 11 项冻结。一次补实际 iPad 与最低 Runtime；不另复制 iPad 26 全套。合同没有要求 iPad×各系统全交叉，本批也未改变尺寸/OS 分支布局；现有 iPhone 26.2 证据与本次 iPad 17 证据分别保留，不能因此宣称 iPad 26 已通过。下列明确缺口仍不能算已验收，无需重跑全部 88 项或扩大到本轮未实施的 A1b 等域。

## 1. 固定设备、身份与证据

- 原/候选均用 **iPad mini 6**：`com.apple.CoreSimulator.SimDeviceType.iPad-mini-6th-generation`，Runtime `com.apple.CoreSimulator.SimRuntime.iOS-17-0`。主控本次已核远端 catalog：mini 6 最低 15.0，17.0 与 26.2 均 available；本最小组只用 17.0。此处使用主控最新实查，不把本地 fleet 的 26.3 设备记录当远端库存。相同型号/Runtime 避免把尺寸或系统变化混入原/候选比较；仍不是用户实际 iPad 的 G5 证据。
- 项目 `project.pbxproj` 的 App/测试配置目标为 iOS 17.0，设备族 `1,2`。最低部署声明、在 26 上构建和在 17 真正执行是三件不同的事。
- 原/候选冻结相同资源、测试修订、方法清单与初始偏好。生产维持本批 r2 的原/候选差异；测试使用主树最新 r3 修订（菜单目标作用域、D1 独立 guest、R1b 生命周期同构对照），不能复制早期 `D1-TESTS.json` 里的 authenticatedProfileFixture/旧 SHA。每条 lane 另记源码快照、App/测试二进制、Runtime build 与 xcresult 身份。
- 走 `mac_mini_queue.py` 的单队列、生命周期租约；先确认 runtime/device 不静默降级，保持测试串行。不得因等待临时容量清理其它任务设备。原生 PNG 按 **完整 selector + 状态名 + 设备/Runtime + 窗口/方向 + 外观** 配对，不能仅按同名图片配对。
- 保持默认字体、全屏窗口和软件键盘可用；记录实际窗口/方向。已有方法自己切横竖屏的依其动作；未显式设方向的方法不得继承一个不明的窗口状态后自称“竖屏”。本表不覆盖 Stage Manager/Split View/最大字体/VoiceOver 全矩阵。
- `V54_SHOT_DIR`、`V52_SHOT_DIR` 可不注入，当前所选方法有 XCTAttachment/临时目录路径；若注入使用本 job 独立叶目录。`FORMATION_DARK` 与 `V54_APPEARANCE` 支持 `TEST_RUNNER_` 别名，保持成对一致。设置 preview 测试的 `-v51.followSystemAppearance` 跟随模拟器实际外观，必须在 job 证据中明确，不以环境变量名称当外观已生效。

## 2. iPad mini 6 / iOS 17.0 原/候选各 11 个实际原生 selector

U1–U10 为当前主树已有方法，U11 为本轮单方法补充，按方法选择，不整类扩排。U9、U10 是本轮尚未在手机队列覆盖的补充消费者，不假称旧证据已覆盖。

| ID | 完整 selector | 本轮覆盖与可比状态 | 静态准入/边界 |
|---|---|---|---|
| U1 | `CuePhysUITests/V52DailyClearanceUITests/testShotAlignedCloseupAcrossCameraModes` | A1a 每日真实页：2 个球形 × 2D/第三人称/第一人称，原生方向尺按住截图、松手特写消失；兼 R1b 的真实训练画面。 | `V52DailyClearanceUITests.swift:199–237,677–699,2535–2541`。固定 landscapeRight，按实际 wheel frame 拖动，无手机尺寸硬编码。fixture 是 closeup 已停稳球形；不是 continuous FPS/温升测试，也没有临时俯视动作。 |
| U2 | `CuePhysUITests/DailyStandardFreePlayUITests/testTryoutModeAndManualSequenceControls` | A1a 第二消费者：动作详情→试打，序列/自由切换、真实击球、重打、暂停/继续、3D 暂停、完成/返回。 | `DailyStandardFreePlayUITests.swift:240–345`。必须使用 r3 按 menuPanel/关闭控件作用域的修订，保留所有原后置断言；r2 在旧重复 close 处失败，不能沿用失败录像作完成证明。`stage` 只比较同设备切换前后，不硬套手机宽高。 |
| U3 | `CuePhysUITests/TablePreferencesUITests/testLocalTrajectoryHiddenMemoryAndGlobalSameDetailUnhides` | A1a/R1b 局部轨迹隐藏、跨重入保持、全局同值重选恢复；FreePlay 与 shared shot 的差异页面。 | 定义在 `DailyStandardFreePlayUITests.swift:610`，不是按文件名推类。helper:517–535 动态 menu 元素，settings 竖屏、球桌横屏；仅进入一级轨迹子菜单，已通过的 phone 路径没有 r2 双 scroll 冲突。仍需 iPad 实测。 |
| U4 | `CuePhysUITests/TrainingUtilitiesUITests/testJournalPagesLight` | D1 心得列表/日详情/键盘/编辑/搜索；取消脏草稿、保存动作心得，单日多记录合并。5 张截图。 | `TrainingUtilitiesUITests.swift:80–160`。使用本轮 more 可见 frame 中心点修订；输入点来自原生 TextView。需 software keyboard，不能因 iPad 外接键盘无 onscreen keyboard 而删断言。 |
| U5 | `CuePhysUITests/TrainingUtilitiesUITests/testJournalPagesDark` | 同 U4 的 Dark 实际消费者对照。 | 同 helper；不把 Light 通过算 Dark。当前方法不依赖认证夹具，使用 journal.fixture/inMemoryStore。 |
| U6 | `CuePhysUITests/V54ScheduleUITests/testD1PlanListAndTrainingGoalThroughCurrentNavigation` | D1 另外两页：Home→Help→PlanList 完整四动作顺序/已练 3 次，Profile→Goal 同日三次只算 `1 / 4`。 | `V54ScheduleUITests.swift:12` 当前 r3 独立 guest + owner 目标种子；不可回用 r2 authProfile 混用夹具。无固定屏幕 tap；当前卡 label 和全部统计断言保留。未固定横竖屏，记录实际窗口；大窗口 card 仍按可见 frame 判断。 |
| U7 | `CuePhysUITests/V54ScheduleUITests/testHistoryKeepsFrozenSourceWhenLiveSourceDisappears` | D4 官方来源存在与模板来源删除两个不同分支；冻结来源文案、可点/禁用不变，2 张图。 | `V54ScheduleUITests.swift:818`。专门 in-memory source host，不依赖列表深滚动；两个独立 launch；不是来源实际播放的替代。 |
| U8 | `CuePhysUITests/V54ScheduleUITests/testV79HistorySourceOpensActualLibraryPlayback` | D4 历史列表→detail sheet→动作来源，sheet 退出后真正动作播放到结束，2 张图。 | `V54ScheduleUITests.swift:796`。实际等待 drillPlayButton 可点击，确认原 breadcrumb 已消失；iPad sheet/导航的区别正是本项需要补测的原因。`launch` 没有混用 authProfile 与 today fixture。 |
| U9 | `CuePhysUITests/TableStyleUITests/testAppearanceCombinationAcrossSettingsPages` | R1b 第二消费者：真实设置页球桌→台呢→球房 preview，选赛事蓝、3 球房、冷重启再进、标准球桌更换时保留蓝色。 | `TableStyleUITests.swift:103–158`。当前 `SettingsView:188–205` 各 equipmentLink 标识均存在；preview 为原生 image，包含材质组合值。helper 针对 SE/17 使用窗口比例短滚动，没有旧 shotSimulation.cameraMode。只验设置 preview，不声称已覆盖六色全部训练页/新增球。 |
| U10 | `CuePhysUITests/CustomFormationUITests/testDeleteConfirmationIsCenteredAndCancelPreservesTemplate` | D5 实际编辑器：建 2 球→命名保存→取消删除仍在→确认删除消失；证明应用页真实调用保存/删除链。 | `CustomFormationUITests.swift:149–167`；helper:10–30,50–74。每次 `customFormation.owner=ui-UUID` 隔离磁盘档案；不是 in-memory 档案，必须受管临时模拟器。newTemplate 只在 phone 强制横屏，iPad 保持其原生竖屏；对话框相对 app 中心断言，未套 phone 固定坐标。本方法不覆盖冷重启/同步，交逻辑回归补足。 |
| U11 | `CuePhysUITests/V52DailyClearanceUITests/testCompletedShotTemporaryTopDownReturnsWithoutChangingAimOrLayout` | A1a 完成普通杆第三人称→临时俯视→返回；R1b 实际临时场景消费者。真实完成求解且可击球后，进入临时态须禁击，返回须恢复；三个阶段逐球 key/world 与瞄准/力度/打点/每日状态严格一致，各附原生截图和 JSON。 | 新增单方法 +103 行，只在 d04c 树；沿 U1 的 closeup0+fixtureSettled 及当前更多→3D 菜单，使用现有只读 probes。当前按钮是点击开/关，未复用旧 TwoView hold/隐藏入口。DEBUG/非 DEBUG parse、diff check 均通过，尚未构建/运行。补丁 `/tmp/G3-completed-top-down-ui.patch`；文件 SHA `0cdaff29e4cb8dc70f5fc89cbae9e33d428267a8fd6077ed85d11f53ad7c4d9a`。 |

U1/U2/U3 是共用完成结果的不同真实业务消费，不能用其一代替另外两项。U9 与每日画面结合，覆盖设置 preview 和训练场景两个 R1b 消费者；六色、重装、copy/新增材质仍由已选 SceneKit 真实集成测试承担。U7/U8 分别保留冻结来源和实际跳转的不同合同。

## 3. 同一 iPad / iOS 17.0 候选另加 7 个关键集成 selector

上表 11 个原生方法全部在 17 原/候选成对执行，包含 SceneKit+方向手势/特写、SwiftUI+SwiftData+键盘编辑、计划与目标查询/导航、设置材质 preview、历史跳转与自定义保存。它们必须真正在 17 xcresult 中执行，不能由 iPhone 26 的结果推定。

另在 17 候选执行以下 7 个已有 selector。新增 API/探针方法不能直接塞进无该 API 的原生产测试目标；各方法里的 raw/reference 对照仍保留。它们检验真实框架/持久化与生命周期，避免仅用启动 smoke 代替兼容。

| ID | 完整 selector | 17 运行关切 |
|---|---|---|
| L1 | `CuePhysTests/ContinuousTrajectoryPreviewTests/testCompletedMemoMemoryWarningClearAndLateDeliveryLifetimes` | 真 VM、主 RunLoop 内存通知、清台拒绝旧交付与弱引用生命周期；A1a。 |
| L2 | `CuePhysTests/ClothAppearanceTests/testClothBounceSceneEntrySkipsRepeatedWritesAndHandlesNewMaterials` | SceneKit 材质 copy/新增实例/透明俯视共享与隔离的真实行为；R1b。 |
| L3 | `CuePhysTests/ClothAppearanceTests/testClothBounceSubmissionDoesNotRetainMaterial` | 最新显式独立材质的 original/candidate 同构 teardown；两者 node/geometry/material 均须 nil，candidate 实际 writeCount=1，附生命周期 JSON。不得用隐式默认材质的早期版本。 |
| L4 | `CuePhysTests/ClothAppearanceTests/testRailAppearanceSurvivesMaterialLifecycles` | 先严格 model/emitter/bin 身份再按实际 MTLDevice 能力判 rail 安装或完整 fallback；17 不预设能力，不 skip。此项为保持效果回归，不是 R1b 的新生产 rail 改动。 |
| L5 | `CuePhysTests/TrainingUtilitiesTests/testActualPageContentEvaluationsAggregateOncePerScope` | 真实 UIHostingController / @Query / 四个生产 View 内容路径，17 SwiftData 发布与局部聚合，不用 helper-only 替代；D1。 |
| L6 | `CuePhysTests/BundleContentReuseTests/testTemplateAndLibraryKeepDifferentDoseOrderAndExplicitAccess` | 模板/动作两条真实排课服务、全部冻结字段与顺序、显式权益分支；D4。注意实际类是 **BundleContentReuseTests**（定义在 V54ScheduleDomainTests.swift:789），不可按文件名派成 V54ScheduleDomainTests。 |
| L7 | `CuePhysTests/CustomFormationSyncTests/testLegacyBackupAndPendingArchiveRemainEquivalentWithObservedIOCounts` | 临时目录真实 v1 迁移备份、pending operation 身份、保存/重开、原/新完整档案一致及实际 IO 数；D5。非网络 integration 测试。 |

为减少重复构建，可将 L1–L7 合入 17 候选 U 组，明确预期 **18 方法**；17 原版为 **11 方法**，合计 29。不追加 iPad 26 队列。任何方法未命中、跳过或测试 host 退出均不能按预期数记通过。运行失败先区分冻结原始行为/夹具与候选新增回归，不删断言完成计数。

## 4. 暂不直接排队的现有夹具与仍有缺口

| 项目 | 具体原因/缺口 | 当前处理 |
|---|---|---|
| `ClothColorUITests/testPalettePersistenceAndTraining` | `ClothColorUITests.swift:29–47` 后段仍从练习卡查 `shotSimulation.cameraMode`、在菜单外直接操作相机并用 navigationBar 返回；现行 shared FreePlay 控件路径不同。 | 不因它名字最贴近台呢就自动排。U9 替代设置 preview 部分；六色训练页 UI 扩展仍需先修夹具并同测原/候选，本轮不改。 |
| `DailyAdaptivePanelUITests/testP01DisplayMemoryAndCloseupDismissal` | setup 必须注入 DAILY_ADAPTIVITY_DIR；`launchP01:1261–1281` 先设 portrait，只在 phone 改 landscape，却默认对全部设备等待 landscape。iPad 上是明确不适配风险。 | 不裸排；需要后续单独修正方向前提/数据隔离并保留断言。U2/U3 覆盖第二页与偏好，但不能宣称覆盖它的前后台/透明打点全部路径。 |
| 临时俯视的已完成普通杆 | U1 无 temporaryTopDown，U2 的 3D 暂停不是透明俯视；已选 R1b SceneKit 测试证明共享/复制身份，但不是原生操作。 | **待运行 U11**：已新增当前完成普通杆→临时俯视→返回的聚焦 selector，待主控审入原/候选并成对执行。静态 parse 不算缺口已关闭，不能拿旧 room-ceilings 或初始开球台截图冒充。 |
| `CustomFormationUITests/testFifteenUniqueBallsAndNamedPractice` | 会进入 `assertTitle` 的 width≤61、height≤35 及工具条 43–48pt 布局断言（121–146），属于完整编辑器布局合同；本次未证明每个 iPad 窗口都适用。 | 不为 D5 单一校验机制直接扩排这个大流程；U10 加 L7/既有同步回归。它不代表冷重启 UI、拍照导入/同步 UI 已验，这些保持未覆盖。 |
| 最大字体/窗口缩放/所有方向 | 所选方法只验证其实际窗口；未实际缩窗或设置最大字体。 | 本批未改布局，不机械重跑全适配矩阵；不能报告“全部 iPad 尺寸/窗口”通过。若 U4/U6 等出现布局或键盘问题，再针对失败扩展。 |
| 材质支持分支/声音/性能 | 模拟器 MTL 能力可能缺 rail；截图不能验证真机声音、触感、帧间隔、持续发热。 | 严格区分 capability 分支；真机 G5 后置，G4 与本表分开。 |

以上缺口意味着本表运行全绿仍不能把未采状态写成已验。主控若需要首轮 G3 完全关闭，先完成 U11“已完成普通杆临时俯视”的成对执行，再据现行验收范围判断其它未触及项；不自动扩到全 App 页面。

## 5. 当前 R1b 生命周期结果边界

`integrated-r2` 日志已确认旧 `testClothBounceSubmissionDoesNotRetainMaterial` 约 0.006s 后 weak material 非 nil；其它两项新增真实计数测试通过。旧夹具取 sphere 隐式默认材质且未等待事务排空，不能据此断言 production association 循环，也不能直接认定仅是延迟。关联元数据 owner 源码为 weak。

主控已集成同构对照单方法修订，当前主树 ClothAppearanceTests SHA `77877cea14cd7be7b40bdf64036f4b47dc3e0eb3e60e1d77746f73871794152b`。本表编写时尚未读取该修订的实际结果；必须回读对应 selector、原/候选节点/geometry/material 最终存活状态、candidate writeCount 和附件。未拿到这些内容前只记“待实测”，不将静态修订记成泄漏已排除。

## r6排队修订

主控r4实测确认两项A1a VM夹具还未建立真实特写消费。取消尚未运行的 `perf-wave1-ipad17-after-20261209-r5`（0执行），改为r6：同11UI＋8逻辑，共19方法；原版r5仍11UI。新增L8为 `CuePhysTests/ContinuousTrajectoryPreviewTests/testCompletedMemoIsSharedByDeliveryRepaintAndContinuousInput`，与L1同用实调向后等待新完成解、当前输入/盘面匹配且真实特写非nil的修订；保留原精确计数/结果断言，新增gate状态附件。此处不要求另一次Phone整包构建来复制这两个框架无分支的逻辑场景，明确它们后续运行Runtime为17，不能将该结果标为26实跑。候选快照 `0d1a60e131c6369bcae365729dd37e54751bc5c56f215d32c6732e5bb272ea3f`，生产12文件始终同r2。
