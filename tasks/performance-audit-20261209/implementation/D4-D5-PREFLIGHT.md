# D4 / D5 首轮实施预飞

2026-12-09；角色：Data Engineer；沿用当前会话模型。**仅预飞完成，B00 仍进行中，D4/D5 未实施、未构建、未运行测试。** 本文件是本次预飞唯一写入。未操作真实或合成数据库、App、设备、模拟器、网络服务；未更改生产或测试代码。

真源：[PLAN-v1.0](../planning/PLAN-v1.0.md)、[P3-DATA-UI](../planning/P3-DATA-UI.md)、[不变合同](../planning/INVARIANTS-AND-VALIDATION.md)、[实施 CURRENT](CURRENT.md)。已按项目 adapter 读取 data-engineer 角色、30 规则及 swiftdata-cloudkit 技能；后者名称保留历史兼容，当前数据架构仍为 Bundle + 自建 REST API，没有引入 CloudKit。首轮授权收窄优先于 P3 旧卡中的第二阶段候选：**D5 仅 ID Set 复用，不做 no-op 减写。**

## 1. 交接结论与最小改动面

| 批次 | 最小生产改动集合（建议） | 测试改动集合（拟新增） | 只读回归面 |
|---|---|---|---|
| D4 | `DrillContentService.swift`、`PlanContentService.swift`、`DrillTrainingPlanService.swift`、`TodayTrainingScheduleService.swift`、`TrainingDetailView.swift` | 一个专用 `CuePhysTests/BundleContentReuseTests.swift`，覆盖真实 service + 来源解析；原测试断言保持 | 既有内容/计划模型、V54ScheduleDomain、ProContentBoundary、来源 presentation 与 2 个真实 UI selector |
| D5 | **仅** `CuePhys/Data/Services/CustomFormationStore.swift` 的 `validate` | `CuePhysTests/CustomFormationSyncTests.swift` 补规模和校验矩阵 | 该类已有 17 个 stub/本地仓储方法，外加少量 CustomFormationTests 的保存/损坏/owner 用例 |

D4 的两个内容 service 仅用于复用原资源定位/解码实现、提供可验证的资源身份与真实计数边界；不把其同步公共入口改成全局缓存。事务上下文可作为同文件 internal 类型放在 DrillContentService 附近，历史的一条结果缓存放在其 View 文件；**不需要新框架、数据库 schema、project.yml 或工程文件改动**。若实施者选择独立 helper 文件，先核项目源文件纳入方式并回报增加的文件，不预先执行工程生成。

不纳入：D2 日程全档查询、D3 恢复/owner 迁移、D6 checkpoint、D7 同步意图、CR4 MultiBallBank/TrainingBankStore 冷题库、DrillTryoutBoardStore 的球形缓存、OTA 实现、全局 LRU、后台化和 actor 改造。D4 不优化 carryForward/markStarted 的授权次数；D5 不改 CustomFormationSyncService。

## 2. D4 具体设计

### 2.1 已核实入口

- `ProContentAccess.live` 21–23 直接为 `drillRequirement` 解码 Bundle；`requireDrills` 35–40 先逐条取得 premium 标志，再调用一次实时 `decision`。显式注入的 `ProContentAccess` 可接收 Bundle 没有的合成 ID，V54 测试正在依赖此行为。
- `TodayTrainingScheduleService.addOfficialLessons` 230–300：先验证 plan/lesson、授权 plan 与全部请求 drill，之后 `requiredToday`，最后按 ordinal 构造冻结 payload 并保存。`addTemplate` 303–336、`addLibraryDrill` 339–367 也分别先授权，再经同一个 `snapshot` 解码。
- `snapshots` 532–543 / `snapshot` 546–577 从同份 DrillContent 取得所有文本、动画、等级、类别、criteria、premium，并继续交给原 TrainingDoseResolver。剂量/球形展开不是本批缓存对象。
- `TrainingDetailView` 109–113 的 task 先 loadSession，随后另加载完整 fallback 目录生成 categoryMapping；233–265 的 breadcrumb 每次 body 调用 279–297 的 sourceStillExists，点击 300 再复核。**categoryMapping 的目录加载仍保留，不可把它混进来源 decode 减量声明。**

### 2.2 事务内解析与权限分离

1. 每次 `addOfficialLessons`、`addTemplate`、`addLibraryDrill` 创建一个同步、MainActor 所有的解析上下文；只保存本次成功解码的 DrillContent。该上下文只活到该方法返回/抛错，不保存在 service、singleton 或数据库中，不跨 await。
2. 提取原 Bundle 资源定位和解码为同一实现，保留 DrillCategory 的原搜索顺序、命中后坏 JSON 立即返回 nil、原诊断文本、Plan 旧 weeks/stages 解码规则。原 `decode…FromBundle(id:)` 仍提供相同行为和签名；缓存的冷路径调用这套真实实现，不能另写一个略过验证的快速 decoder。
3. 给 `ProContentAccess.live` 增加可指定“内容需求读取器”的构造入口，旧 `.live` 默认仍使用原 decoder。Today service 内保留是否显式注入 access 的信息：默认 live 路径把同一解析上下文用于 `drillRequirement` 和 snapshot；显式注入 access 时**继续调用原注入的 decision/drillRequirement**，仅 snapshot 使用解析上下文。不得把 domainAccess 的合成 ID 强制改为 Bundle 查询，也不得根据注入的 premium 布尔值伪造完整内容。
4. 原 `access.require(plan.isPremium)`、`requireDrills` 的调用位置与判定次数不变。失败仍发生在 `requiredToday` 前；不先创建空日程再授权。只复用不可变的 premium 内容事实，**每次 decision 仍读取当前权益状态**。
5. snapshot 显式接收本次内容读取器/已解析值；保持原 drill 顺序、重复引用、phase、剂量、fallback 名称和所有 payload 字段。已有 unfinished item 的 dedup、完成后再次加入、保存次数和通知保持。不同引用即使使用同一内容，仍分别计算原剂量与形成各自的 ScheduledDrillSnapshot，不能将不同 dose 的完整 snapshot 按 drillID 合并。

身份为 Bundle 标准化根 URL + bundle identifier + build/content generation + 原资源定位策略/decoder schema 版本 + 资源类型/ID + 实际标准化资源 URL。当前 Bundle 进程内不可变，事务上下文固定这一命名空间；首次定位后的同 ID 复用不能跨 provider/generation。未来 OTA 若没有独立 generation，禁止接入此上下文；不以文件 mtime 或仅 drillID 冒充内容版本。失败不缓存为“免费/存在”，在后续调用/事务可重新尝试。

空间上界按本次输入计：最多 U 个成功的唯一内容值，U≤R（本次请求引用数），结束全部释放；不是跨操作无界字典。值传递不宣称必然深拷贝，也不把 JSON 大小当 RSS。既有 public decoder 的其它调用者不会自动获得新缓存或新增常驻对象。

### 2.3 历史来源单条复用

将 Bundle 来源解析放到一个不发布 UI 变化的单条 memo 内；loadSession 取得记录后同步预解析，首次正文即使用正确的存在性。body 和点击都构造当前来源身份并核对 key，命中仅取布尔值；同一 key 的内部 memo 不发 objectWillChange，也不在 body 写可观察的 SwiftUI 状态。若来源字段实际改变，必须同步按新 key 解析，不能等下一帧显示旧可导航按钮。

完整 key 包含 owner、sessionId、sourceKind、sourceParentId、sourceId、lessonId 和上述 Bundle 内容命名空间/资源身份。只有成功读出的 Bundle 内容可形成可复用结论；成功解码计划但找不到该 lesson 的 false 与 IO/解码失败区分。后者不形成永久 negative cache。只保留**当前来源一项**，源记录/owner/内容 generation 更换则替换，离页释放；不保留整份 plan/drill 对象。

`template` 分支继续按当前 owner + UUID 执行原 `fetchCount`，body/点击均复核；内存中删除或新建模板、切账号不能被 Bundle memo 覆盖。冻结的 title/subtitle 不从当前内容回填。点击仍按原顺序 `sourceStillExists → dismiss → router`，不新增 dismiss 前的异步等待，也不增加原本不存在的权限绕过或额外权限门槛。历史 ProAccessGate 与目标页门控均保留；当前 sourceStillExists 只负责存在性，不能以本批名义改其业务职责。

### 2.4 可验收数量

- 默认 live、成功、全部新加入时，原 drill decode 为 R 次授权 + R 次 snapshot = 2R，候选为 U 次；示例 R=60、U=12：120→12。若其中已有 unfinished 项，原为 R+S（S 是实际新建 snapshot 数），不是固定 2R。
- 显式 access fixture 的授权读取可能根本不解码 Bundle；这一路应分别记原 S、候选 U_new，不能把假的 2R 当对照。
- 同一有效 Bundle 来源 10 次 body + 1 次点击：原来源解析 11 次，候选预解析 1 次；模板 fetchCount 不承诺下降，冷加载 categoryMapping 也不承诺下降。
- 冷事务仍有 U 次同步 IO/解码，缓存没有把它搬到后台；改善总重复量与主 actor 被占用的实测时间分列。未测毫秒/FPS/百分比。

## 3. D5 具体设计

`CustomFormationRepository.validate` 166–188 中，在原逐个 `t.validated()` **之后**，把现有 `Set(archive.templates.map(\.id))` 绑定为局部 `templateIDs`。重复 ID guard 使用其 count；metadata guard 中只将 `!archive.templates.contains(where: { $0.id == id })` 替换为 `!templateIDs.contains(id)`。

所有 guard 的顺序、错误类型/文案、metadata 字符串 key 的 UUID 解析、canonical key 存在性检查、revision/generation/acknowledged、deleted 一致性、pending clientId/baseRevision/generation 与 pending.template.validateForSync 都保持。Set 的 UUID 相等语义与旧 UUID 比较一致；不拿字符串 key 自己作大小写归一化，不顺便补旧数据。

Set 只对应当前 archive，沿用已经付出的 O(T) 建立工作与空间，并延长其寿命到本次 validate 结束。`load` 151–164、`save` 189–193、`transaction` 195–200、版本 1 备份/转换、atomic 写、通知全部不改；不缓存整档，不跨 await，不改 URL/owner/schema/updatedAt/cursor/receipt/墓碑。**本批 load、save、通知次数目标为完全相同，绝不是 42→1。**

例 T=100，M=150，其中 100 个 metadata 分别对应现有模板、50 个是合法墓碑：原每次成员测试为 Σ(1…100)+50×100=10050 次 UUID 比较；88 次验证共 884400。候选每次 M=150 次 Set contains，88 次为 13200；原本就有的 Set 建立仍为 8800 个 ID 输入。操作种类不同，不能据此声称 67 倍提速。E03 的 46 load / 42 write / 88 validate 仅在其固定同步调用序列下成立；后续测试须记录实际序列，不能把这些数字写死到所有 repository 行为上。

## 4. 真实 selector、拟新增回归与副作用

均为源码核对，**未运行**。scheme `CuePhys` 的 Debug TestAction 包含 `CuePhysTests`/`CuePhysUITests`，均未 skip、不可并行，没有引用 testplan；由主控 Mac mini 受管队列按实际 selector 串行执行，核 xcresult 方法、数量和意外 skip，不能直接全选 scheme。

| 已存在的 target/class | 最小真实方法名（需与左列拼成 selector） |
|---|---|
| `CuePhysTests/DrillContentServiceTests` | `test_loadDrillFromBundle_validId`；`test_loadDrillFromBundle_invalidId_returnsNil`；`test_drillContent_hasRequiredFields` |
| `CuePhysTests/V54PlanContentModelTests` | `testBundledStagePlanKeepsStableStagesAndLessons`；`testLegacyWeekPayloadStillDecodesIntoStableStagesAndLessons`；`testPlanRejectsAmbiguousNewAndLegacyStructures` |
| `CuePhysTests/V54ScheduleDomainTests` | `test_service_freezesRoles_deduplicatesUnfinished_andAllowsRepeatAfterCompletion`；`test_crossDayArchivesWithoutAutoCarry_thenCopiesFreshItems` |
| `CuePhysTests/ProContentBoundaryTests` | `testDeniedLibraryInsertionLeavesNoEmptySchedule`；`testMixedTemplateDenialDoesNotPartiallyWrite`；`testExpiryKeepsStartedCourseButRejectsNextAndRelaunch`；`testAccountSwitchInvalidatesRunningSession` |
| `CuePhysTests/V54PresentationStateTests` | `test_sourceBreadcrumb_usesFrozenCopyAndDeletionOnlyChangesNavigation`；`test_sourceBreadcrumb_supportsTemplateAndLibrary` |
| `CuePhysUITests/V54ScheduleUITests` | `testHistoryKeepsFrozenSourceWhenLiveSourceDisappears`；`testV79HistorySourceOpensActualLibraryPlayback` |
| `CuePhysTests/CustomFormationSyncTests` | `testV1MigrationBacksUpAndPreservesIdentityAndDrawing`；`testTwoLibraryInstancesDoNotOverwriteEachOther`；`testNewEditDuringUploadKeepsPendingGenerationAndImmutableRetry`；`testDeleteDuringUnknownCreateReceiptSurvivesRestart`；`testInvalidPageDoesNotAdvanceCursorOrPartiallyApply`；`testMissingSyncMetadataCannotSilentlyLoseAnUpload`；`testWriteFailurePreservesOriginalArchive`；`testConsentOrOwnerChangeDuringResponseDoesNotAcknowledge`；`testNetworkFailureRetainsOperationAndRetryAcknowledgesIt`；`testLegacyOversizeDoesNotBlockOtherTemplatesUpload` |
| `CuePhysTests/CustomFormationTests` | `testOwnerIsolationAndInvalidSavePreserveExistingTemplate`；`testCorruptArchiveIsNotOverwritten`；`testRejectsDuplicateIdentityMissingCueAndInvalidCoordinates`；`testLegacyOversizeTemplateIsPreservedButCannotBeSavedAsNew` |

D4 逻辑 14 项、UI 2 项；D5 表列 14 项。CustomFormationSyncTests 全部 17 方法已实读，可由主控扩选冲突、迁移、禁用同步等同类回归；不全选 CustomFormationTests，未选方法含 SceneKit/求解/练习状态。

**副作用已核**：Schedule/ProBoundary 是 in-memory SwiftData；Schedule setup/teardown 暂换并恢复 CurrentOwnerContext，账号用例 defer 恢复。makeInMemoryContainer 仍执行初始化，DeviceGuestIdentity 可写测试宿主的 `UserDefaults.auth.deviceGuestID`，saveTrainingChanges 会发提交通知。FormationSyncTests 用 UUID 临时目录及显式 FormationBackendStub，tearDown 只移除该临时目录；库操作会发 formationStoreChanged/formationNeedsSync，后者全局 App 观察者可能请求同步。必须沿 B00 隔离宿主/账号/网络合同，不能仅凭 in-memory 或 stub 宣称全宿主无副作用。

两个 UI 方法会启动/终止 App，使用 forcePremium、inMemoryStore、外观/引导/偏好参数；写 xcresult attachment，并在设置 V54_SHOT_DIR 时写 PNG，只指向本轮 output。当前“来源消失”用例是两次 launch fixture，不能代替同一已打开页删除反例；动作库用例真实播放到结束，后续按相关球桌/模拟器规则执行。**排除 `CustomFormationSyncIntegrationTests` 整类**：生产方法真实访问服务器，本地方法也需要 REST server 且默认写 Application Support；不能为补数量而启用 fixture。

**拟新增（尚不存在）**：D4 在真实 addOfficialLessons/addTemplate/addLibraryDrill 入口比较所有冻结字段/顺序/不同 dose，计重复引用；验证自定义 access 合成 ID、实时权益变化、缺失/坏 JSON/失败后成功、namespace 换代；来源 key 每字段变化、同页模板删除/新建、首帧与冻结文案。D5 经真实 save/load/transaction 比较空档/重复 ID/坏模板优先错误、cursor/UUID key/metadata/deleted/pending 全 guard，合法大档+墓碑、旧格式、失败原字节与原 load/save/通知数。实施阶段继续核具体反例，不在本预飞虚构新增 selector。

## 5. 计数接入、拒收与派发

不新建全局计数框架，也不把该框架设为 B00 硬前提。已实读 `PerformanceProfiler`：`recordSample`/`callCount` 在 DEBUG 且非 CUE_SCRATCH_QUIET 下有效；可在原/候选相同的实际路径记录计数专用 label，`ms: 0` 只使用 callCount，报告单位为“次”，不将其 reportText 的毫秒列当耗时。也可用批内局部测试 hook 累加，避免逐次加锁扰动耗时。计数采样与关闭探针后的时间/内存采样分开；无需改 Profiler 本身。

D4 数真实 Data(contentsOf:)/JSONDecoder 边界（原因隔离），另数命中/失效；D5 数实际 validate 线性 UUID 比较/Set 查询及 load/save/通知。不能只调用 helper 或外层 mock 一次就声称减工，也不能用上述算式替代实测。G1/G2 的错 key/权限缓存/tombstone 或 pending 检查缺失等变异应由实际回归拒绝；受控验证工件不进入生产提交。

权限陈旧、missing 当 free、旧来源可导航、冻结 payload/dose/order 改变、首帧闪烁即拒收 D4；减少必要 save/通知、owner 串档、旧格式/墓碑/pending 无法读回或错误顺序改变即拒收 D5。恢复本批前实现，不清用户数据，不动其它批次。

等待主控确认 B00 及依赖门槛后明确派发写入；当前只读预飞到此完成。后续重核 SHA 和新增探针，G1/G2/G3/G4/G5 分开记账，未测真机 FPS/温升与耗时收益。

## 6. 本次实读关键锚点与 SHA-256

路径均相对 `/Users/song/projects/13.billiard_trainer/`；行号为本次当前源码。下面 SHA 于预飞读取后现场计算，没有用旧报告 SHA 代替核对。

| path | 已读关键段/符号 | sha256 |
|---|---|---|
| `CuePhys/Data/Services/DrillContentService.swift` | 471–508 diagnostics；525–565 index/load/decode | `4b77ded4a3f445d4fa0468d2d104cb1cdbfec135e8c79fcf1da11192613e50de` |
| `CuePhys/Data/Services/PlanContentService.swift` | 328–345 load/decode | `cb06e7380c05294f033290ebb268d62c73ddf8ba72e52fefb9be9b74049821c6` |
| `CuePhys/Data/Services/DrillTrainingPlanService.swift` | 5–69 ProContentAccess | `eaadba341871622d24c9852d184f7977b1ffa19b6c3351d5d859ee22d9e702ae` |
| `CuePhys/Data/Services/TodayTrainingScheduleService.swift` | 92–140 payload；182–367 service/add；532–577 snapshot | `a44855e009a93acac0738e0188a301acf198263a670a284c391f748e8e1ad16b` |
| `CuePhys/Features/History/Views/TrainingDetailView.swift` | 1–113 state/task；233–315 来源；472–478 loadSession | `684497f4766301193bc93e0fdd478088d40c8da09fb54c602b914e4679ebc1f7` |
| `CuePhys/Data/Services/CustomFormationStore.swift` | 108–200 archive/load/validate/save/transaction | `020b70c884737682fd42e935a33f058bc8cbde4849f147f81a321e849437d968` |
| `CuePhysTests/V54ScheduleDomainTests.swift` | 1–28 setup；524–554 官方排课；613–635 跨日；690–771 权益类 | `f1c72edf253b731421ad36255ef2dac50b6474f8d62daf1d386fc8d486bf6763` |
| `CuePhysTests/CustomFormationSyncTests.swift` | 全文 1–186；17 方法与 stub | `a68a876cab0a521be40cca70a113e4af69ee82d90b2fa146eb70b53e230856c8` |
| `CuePhysTests/V54PresentationStateTests.swift` | 全文；来源 40–79 | `2c12b8b8497ceae7852dec2f34f0ea2ee5acf29f9c7a2d199c79c92c1f781178` |
| `CuePhysUITests/V54ScheduleUITests.swift` | 727–766 来源 UI；854–880 launch/capture | `fd40e7299afeca8461138f3335f45564b853b1c6f1b6d58a5fe1a0ffa9445904` |

另实读测试来源：DrillContentServiceTests 全文、V54PlanContentModelTests 全文、CustomFormationTests 1–24/338–367/592–636、CustomFormationSyncIntegrationTests 1–45/154–180、DrillTrainingPlanServiceTests setup/selector 声明；副作用跟踪读取 ModelContainerFactory 1–80、OwnerIdentity 1–70、CustomFormationLibrary 全文、TrainingReadCommit 175–220/466–470、CuePhysApp 启动/formationNeedsSync 观察、XCUIApplication+Extensions.launchClean 119–151、CuePhys.xcscheme 全文。仅实读段列为锚点，没有把 rg 搜索命中当作完整审查。
