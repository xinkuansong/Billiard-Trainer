# G4 正式 Release 页面连续三轮：最小实施清单

2026-12-09；同模型 Test Engineer。只读设计；未写 UI/生产/任务源、未构建或启动 App。r3 热点分析合同已绑定真实冻结 `b18dac32c0f542e500085e3f7cf8f5844c8377f02919dd093860bea87cf940ad`，harness `854a6a03f584a7384e6d6c702faff3a76a4ab1ca930585b11f864d37fe89c030`，weak 断言259/315，15项合成解析器测试重跑全过；这些不是 UI 或性能样本。

建议保留完整 `CuePhysApp → RootView → MainTabView` 与真实页面，只在任务隔离副本的启动依赖上注入同一合成身份/权益/数据。不要复制现有 DEBUG 大开关。三轮不是把既有 UI 方法连跑三次就完成：Release 夹具、实际消费、区间计量、交错顺序和原始结果都要单独证明。

## 一、哪些已能直接使用，哪些确实缺

| 亲读锚点 | 实际条件/风险 | 最小处理 |
|---|---|---|
| `CuePhys/App/CuePhysApp.swift`:23–25 | `-v50.inMemoryStore` **未受 DEBUG 限制** | 原样传入；真实 `ModelContainer` 身份贯穿 View/TrainingReadService，不另造页面库 |
| `CuePhys/Features/Training/Views/TrainingHomeView.swift`:179,384–451 | `installV54ScheduleFixtureIfNeeded` **未受 DEBUG 限制**；templateCard 是1模板、4动作、同日3会话，不是4模板 | 原样复用 Release seed；在身份稳定后才挂载首页。性能负载若需8模板须另冻结数据，不把现有fixture谎报8卡 |
| `CuePhys/Data/Services/AuthState.swift`:259–277,344–352,408–450 | Release 支持 backend/credentials/defaults/owner/profileImportBackend 注入；DEBUG 的 syncRepair/identity fixture 不可用。bootstrap 会发真实身份通知且 owner 先后变化 | 用任务 fake backend 返回固定 UserDTO，内存 credentials，不使用 Keychain；走原 bootstrap，不扩展 DEBUG、不直接写 phase。先完成身份/owner，再放行 Root 首页，避免之前 guest→account 的 seed 竞态 |
| `CuePhys/Data/Services/SubscriptionManager.swift`:8,74–98,103–121,300–344 | `-forcePremium` 在 Release 不起作用；仅给 View 一个自建 manager 不够，`ProContentAccess.live` 仍读 `.shared` | 任务副本仅将 `.shared` 工厂接到带合成 entitlementLoader 的真实 manager；listenForUpdates=false/useDebugOverrides=false，正常 bind/bootstrap/checkEntitlements。合成 snapshot 的 appAccountToken 按同一 fake user ID 的正式 `StoreKitService.accountToken` 生成；不修改 accessDecision/授权顺序/发布字段 |
| `CuePhys/Data/Services/DrillTrainingPlanService.swift`:29–30 | `.live` 动态取 `SubscriptionManager.shared.accessDecision` | 上述同一实例须同时供 environmentObject 和 `.live` 消费；先验允许Pro/未解析/拒绝的实例一致性，再做稳定Pro测量 |
| `CuePhys/Data/Models/OwnerIdentity.swift`:20–35,41–70 | `.shared` 及部分服务直接消费当前 owner | 沿 `.shared`，在任务专用 App 容器里固定guest ID/fake account ID；不把独立owner实例仅挂到View后让服务仍读另一个shared |
| `CuePhys/Data/Services/FirstRunProfileFlow.swift`:12–23,27–49 | `prepareForLaunch` 正常路径会查 Keychain；产品首次欢迎/主导航另在 Root 控制 | task App 用现成 init(defaults:hasExistingData:hasCredentials:) 与合成 completed 状态，避免真实凭据读取；保留 Root 正常挂载/欢迎转场。准备成本不计冷页面指标，不声称验证完整产品登录启动 |
| `CuePhys/Data/Services/AccountDataCoordinator.swift`:32–45,65–69,183–194 | 可注入 owner/defaults/formationDirectory、关闭网络路径监控；云同步 guard 检查 cloudSyncEnabled | fake账户云同步明确关闭；保持本地configure、发布订阅与页面保存。注入任务 coordinator（monitorNetwork=false）；不通过删掉整个coordinator伪造本地更新 |
| `CuePhys/Data/Services/APIClient.swift`:30–38,79,94–105,129–136 | Release 没有 identity fixture 的 no-network 分支；默认 tokenStore/Session 仍是正式实现 | task copy 的 `.shared` 工厂用空内存 tokenStore、失败闭合 URLSession；意外请求记录到任务证据并使预飞失败，不向真实API发 synthetic身份。不能只依赖无网或生产401。正式源码不改 |
| `CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift`:601–608,668–688,773–776 | closeup0输入/偏好仅DEBUG；fixtureSettled还依赖测试开球路径 | 不开放整函数。task bootstrap 按已核closeup0字段，用正式 `DailyClearanceStore.makeDraft/saveDraft`:80–105 生成 `.playing` 当日草稿；设置正式 TablePreferencesStore 的closeup/trajectory。真实首页正常恢复该盘，不跳过正常导航、不调用 applySettledBoardForTesting、不用假解 |
| `CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift`:137–143,398–423 | 心得 seed 仅DEBUG，而且“全库会话数为0”才播种 | 任务bootstrap复制这段**数据定义**到单独 scenario，通过正式 ModelContext/saveTrainingChanges 写入；不改 View body/Query，不开启DEBUG计数。计划与心得分开启动数据场景，避免模板3会话让心得seed静默跳过 |
| `CuePhys/Data/Services/ControlLayoutStore.swift`:8–17 | `-freeLayout.ephemeral` 仅DEBUG | 不扩开关；使用任务新包/受管测试设备的独立数据容器与默认布局。测量前恢复固定偏好，保留正式文件布局路径；没有用户布局可被覆盖 |
| `CuePhys/Data/Services/CustomFormationStore.swift`:155–160；`RootView.swift`:255 | 正式仓储按owner文件隔离；`-customFormation.owner=` 是测试deeplink，不是从练习页进入时的可靠owner注入 | 使用稳定合成 account owner，经真实“练习→走位→自定义球形”进入。用任务容器的正式仓储路径，固定新/已有模板数据；不要依赖deeplink owner或把内存库误当所有JSON都内存化 |

`G4-REMAINING-PREFLIGHT.md` 已保留修订说明并纠正内存库/首页seed的 DEBUG 误分类。正式 `RootView.swift`:61–115 的启动可点击门禁、`MainTabView.swift`:13–77 的导航栈均保留；不使用 `uiTestDeepLink` 代替回退/重入。

## 二、建议补丁范围（仅未来任务副本）

确定建议范围，尚未实施：

1. **任务 `CuePhys/App/CuePhysApp.swift`**：保留完整正文和所有支持尾段；替换第一启动检测、AuthState/AccountDataCoordinator构造为任务工厂；在原本地依赖configure之后完成fake bootstrap/权益/seed，再发布startupServicesReady。通知、内存压力、音频预热、场景生命周期及真正Root仍保留。禁止再次用 Color.clear 整文件替换。
2. **任务 `SubscriptionManager.swift` / `APIClient.swift`**：各只改 shared 工厂入口，接到新任务依赖；算法/判权/网络协议主体不改。factory仅在任务工程编译 `G4_NATIVE_UI && targetEnvironment(simulator)`，不定义全局 DEBUG。
3. **新任务 `G4NativeBootstrap.swift`**：Sendable的内存credentials、fake profile backend、明确失败的profile import/API出口、同账号合法entitlement snapshot、各scenario seed/来源指纹、独立pref/data身份。禁止读取用户Secrets、真实Keychain或账户；不把fake token写入Keychain。先通过一项bootstrap自检，检查owner、Pro真实判定、会话/模板集合、每日盘及外发计数0。
4. **新任务 `G4NativeMeasurement.swift`**：阶段与运行ID、App进程 wall/process/mainCPU、采样点内存、只读前后状态；每方法/流程仅持有一个main-thread port，沿r3口径。阶段命令可用task-only Darwin通知，完成回执在计量外读取/附XCTAttachment；计量窗内不抓屏/AX轮询。UI driver只能量自己的请求/返回，不能代替App读数。
5. **任务 `FreePlayView.swift`:592–613 附近的生命周期挂接**：仅在新任务标记下向测量器注册/注销当前真实vm的弱引用，提供阶段结束后的只读消费检查，不注入解、不改几何/相机/输入门控。不遍历 scene/Mirror 每帧，不启用 -3dDrag.probe。`closeupSnapshot/freeAimDir/isComputing/currentSolvedShotForDisplay`读取在计量外，原/候选使用共同字段；正式源不改。
6. **新任务 `CuePhysUITests/G4NativeContinuousUITests.swift`**：4个最小独立flow方法（下表），真实手势/导航；只编此文件与经审的导航helper，不把整个旧UI/逻辑target拉进Release，避免DEBUG类型耦合。旧强断言当动作合同参考，不能悄悄删除后称原方法通过。
7. **任务 project.yml / G4NativeRelease.xcconfig /生成任务工程**：保留App全部正式依赖/资源，启用真实UI target；Release -O、无DEBUG、coverage NO、task-only旗标和明确任务bundle ID。新任务配置沿r3公开值，不读Secrets；原/候选使用相同bundle ID与资源配置，仅本轮12个生产文件基线不同。host/support、framework与extension依赖先静态核齐。

上述为4个现有Swift文件的task copy入口（App、SubscriptionManager、APIClient、FreePlayView）+3个新Swift任务文件+任务工程配置；**不需改 AuthState、RootView、MainTabView、DailyClearanceController、TrainingNotesView、CustomFormationStore 的生产算法**。若bootstrap烟测证明还需改变以上范围，先报告差异；不默认扩展到整个DEBUG系统。

## 三、4 个实际消费者 flow 与可复用方法

以下拟新增方法尚不存在，尚未运行：

| 新方法/批次 | 已亲读可复用入口 | 每round固定行为与后置条件 |
|---|---|---|
| `testDailyInputAndClothReleaseRound`（A1a/R1b） | V52DailyClearanceUITests:3016连续方向/力度、3061打点，P36:3195仅参考closeup0/人称顺序；SettingsView:198与ClothColorSelectionView:17–37正式换色；ClothColorUITests现有设置入口 | 首页每日恢复closeup0合法盘，进入3D；方向→力度→打点各同一冻结手势、松手确认正确预览，再第一/第三人称、临时俯视返回、明确击球/回放。换色经“我的→设置→台呢颜色” `settings.clothColor.tournamentBlue/green` 后真实返回/重入每日。每个动作前就绪、后有正确可见内容；不复用composer深链冒充每日。 |
| `testTrainingAggregatesReleaseRound`（D1） | V54ScheduleUITests:12–78 当前已修owner的计划/目标方法；TrainingUtilitiesUITests:80–145 心得实际编辑/搜索 | 两个独立fixture子phase：计划1模板/4动作/3次计数，真实帮助导航/返回/目标；心得列表2日→详情编辑→键盘→保存→返回搜索。固定实际规模；目标完整页当前日期输入需同轮跨午夜检查，不能沿旧不变百分比猜值。 |
| `testArrangementAndHistorySourceReleaseRound`（D4） | V54ScheduleUITests:861–909 实际课程选择/加入；796–816 历史来源→动作库真实播放 | 官方课实际“编排今天”以及模板/动作加入，保存后核正式队列ID/顺序/来源；来源场景另用已存在Bundle c001，实际历史详情→来源→动作库播放结束再返回。seed里已做的排课不算本轮计量；不能只跑libraryCompleted就称排课消费者已覆盖。 |
| `testFormationSaveReopenReleaseRound`（D5） | CustomFormationUITests:10–25正式入口，169恢复、602–626正式复制/编辑 | 正式练习页进入，复制内置L型到个人模板→编辑→保存→退出→重入同模板→再修改保存；核字段/球集合/实际owner和磁盘重读。首次新文件与已有文件单独phase，所有数据仅当前任务容器。原JSON/通知/atomic写照常执行，不能拿no-op事务替UI保存。 |

R1b 可达性补证：`AngleSceneView.updateUIView`:277每次调用scene.applyClothColor；`AngleTrainingScene.swift`:186–195 对成功结果遍历球节点调用applyClothBounce；`ClothAppearance.swift`:73同色返回true。因此每日真实 UIView 更新可到同色writer，不是只有换色才到。正式采样前先用独立只读计数/状态预检确认实际场景/球材质与非空画面，计时轮关闭DEBUG计数；不能用本静态链直接宣称已发生N次提交。

G3“已测方法”的历史通过只复用动作/断言与夹具教训。本次Release新target的已执行数为0。P36手势内的截图/AX采样不搬入计量窗，旧两项VM fixture失败/门控诊断也不能由准备阶段nudge后假称自然首帧；计量开始时真实输入/解/特写必须各自满足前置状态。

## 四、每轮如何计量及防止样本变空

- 每次launch先核task bundle/source/config、scenario种子SHA、account owner、entitlement resolved与实际判权、云同步false、外发0；等待正式Root/页面可点击，不能只有exists。
- 计量前AX定位取动态坐标、冻结动作路径/持续时长/次数；App内phase start取得自身CPU与wall。阶段开始/结束通知开销双方一致并单列floor；不从XCUITest总时长推出App CPU。
- 计量窗内只执行已冻结实际UI动作，UI测试不轮询AX/抓图，业务正常继续。结束时按真实完成状态收口；如worker晚到，保留“动作段”与“正确结果就绪段”两种边界，不用固定sleep篡改完成时间。若现有共用状态不能判明当前解已匹配输入，必须先完善只读receipt再采样，不能以不崩溃判消费。
- stop后才抓截图/读取完整状态并导出；计划/心得/目标核显示值与owner；每日核真实场景和输入/解；D4核来源实际播放；D5核重入与磁盘字段。无内容、禁用动作、错owner或未命中消费者整round拒收，保留原件。
- 每支至少3个有效round，逐对交错AB/BA/AB；建议4对使顺序平衡。每round包含冷页面首入与预热后固定连续段，分列，不把同一进程第二次重入称OS冷。n=3/4的p95近最大值，仅有限趋势；噪声大仍不能验收。
- timing与Allocations独立轮，保留同脚本。主线程CPU/进程CPU/内存快照属于G4；分配/全进程peak仍依G4-REMAINING-PREFLIGHT另采，画面呈现FPS/GPU/温升属于G5。

## 五、真实执行成本：现有队列不支持“两个build自动交错六次”

已读任务Release engine：`execute`:585每job都build-for-testing，`device_run`:563随后test-without-building；submit参数无已构建产物复用入口。故不能承诺“只两次构建即可完成全A/B交错”。

- **零新编排功能路径**：沿当前engine顺序提交A、B、B、A、A、B，共6个独立job、6次Release build、每job4个flow各1round=24项实际UI执行，得到每支3round。保留6份源/构建/测试身份；每次数据seed相同，设备/Runtime一致。构建成本高但流程改动最少。
- **较低构建成本的候选路径（需主控另审任务适配器）**：只构建两套immutable产物，然后在标准queue/lease内逐轮安装、test-without-building，以原xctestrun/源码SHA/binary UUID证明属于对应包。共2build+6轮×4方法，不能直接复用Debug/G4 Color.clear产物；需新增任务专用预构建复用/配对runner并核零执行/收尾。这是额外实现范围，当前未写、未证明可运行，不改正式engine，不绕过租约。
- 4对平衡版本分别为8job/32方法，或2build+8轮/32方法。动作时长、trace增速/封存容量先pilot，不能据源码推几分钟完成。不会在当前r3排队期间启动任何额外构建/采样。

最低进入正式轮的前提：同一Release task target bootstrap 1项可达烟测通过，确认上表4个flow具备实际页面、无真实身份/外发/用户数据副作用；随后冻结原/候选完整包。任一未满足就留待测，不降合同、不称三轮完成。
