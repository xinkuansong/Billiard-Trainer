# v47 生产路由与页面覆盖

机器可读真源为 `route-coverage.csv`。截至 2026-12-23 共登记 101 个页面。每行记录 View、页面族、批次、状态、截图、测试、可达范围和源码锚点。`verify_v47_ui_baseline.py` 会验证必需页面、源码声明与路由表层签名。

## 2026-12-23 提交前路由复核

与 `7087780f4` 逐项比对，30 份已有签名变化，其中 23 份只改变了采样上下文。另有 3 个组件开始直接打开弹窗，2 个宿主把弹窗交给了组件。独立页面仍为 101 个。CSV 的 `20261223-source-audit` 标记本次源码复核，测试列列出回归入口，历史截图沿用原采集时间。本次未运行 UI 巡游。

- 记录页的 `StatisticsView` 保留权限检查。进入 `StatisticsDashboard` 后可展开认知统计，`AngleHistorySection` 再打开分组选择。两个弹窗归在统计页下。
- 登录后返回会员、个人页开通和会员状态页升级共用 `MembershipPresentation`。这三个入口在 iPad 全屏呈现，在手机使用弹窗。购买和状态页共用 `ProOffer` 展示计划、动作与工具详情。原 `SubscriptionStatusView` 仍从个人页进入。
- 训练帮助通过训练导航栈进入计划列表，恢复帮助直达数据设置。心得日详情按记录 ID 打开独立导航栈，退出时若当天已无记录则关闭日详情。手工记录仍用原账户和原记录进入编辑。
- 几何题结果的两个链接共用 `resultLink`，目的地仍为瞄准原理和角度训练。首次引导改为六段影片。训练首页的标题数据和调试环境的跨日、语言启动参数不增加生产入口。

## 可达性入口

- `RootView`：首次引导 / 已完成引导主界面；其余 `-deeplink.*`、`-w29.*` 仅为 UITest 取证宿主，不算生产路由。
- `MainTabView`：训练、动作库、练习、记录、我的五个生产根页；`AngleRoute` 的学 / 理 / 练 / 打 / 解目的地在同文件 switch 注册。
- 页面内导航：扫描 `NavigationLink`、`navigationDestination`、`sheet`、`fullScreenCover` 的所有生产文件。
- Batch 三层：`BatchDrillStudioView` → `BatchBallExtractionView` → `BatchAuthoringView`，明确标为 `simulator-only`，归 W14a；不得与普通用户生产入口混淆。

## v47.2 补漏确认

| 页面 | 真实入口 | 批次 | 证据 |
|---|---|---|---|
| `RootView` | App 启动 | W10a | 首次引导、已完成引导恢复测试 |
| `AngleSessionDetailView` | 历史日历认知训练行 Sheet | W9 | 新增认知详情聚焦测试 |
| `TheoryIndexView` | 练习 Tab「理」入口 | W12a | `V30W0TheoryIndexUITests` |
| `BatchDrillStudioView` | 模拟器专用「批量出片台」 | W14a | 新增 Batch 三层页面测试 |
| `BatchBallExtractionView` | Batch Studio 内导航 | W14a | 新增 Batch 三层页面测试 |
| `BatchAuthoringView` | Batch Extraction 内导航 | W14a | 新增 Batch 三层页面测试 |

## 门禁机制

`route-surface-signatures.sha256` 不对整个 Swift 文件做哈希，而只对路由操作、路由 enum case、UITest 深链及其后续上下文做规范化签名。因此普通视觉实现不会无意义触发；新增/删除/改写路由会失败并要求：

1. 先判断生产可达、模拟器专用或纯 UITest；
2. 更新 `route-coverage.csv` 的批次、状态、截图与测试；
3. 人工复核后刷新路由表层签名；
4. 重跑 `make -f scripts/Makefile verify-gate`。

文件名差集只作线索；私有子 View 不按独立页面凑数。CSV 中标为 `planned:*` 或 `new-v47-*` 的证据必须在对应批次落地，W15a 不得保留计划占位符。

## v54 路由与状态补充

- `TrainingHomeView`：登记无安排、只有官方建议、混合来源、部分完成、全完成和昨日未完 6 态。
- `PlanDetailView`：登记开始、切换、编排、完成后复练 4 种主 CTA，以及阶段/课程选择 sheet。
- `DrillDetailView` 和 `CustomPlanBuilderView`：登记“加入今日安排”路径，不再经由模版激活/替换官方主线。
- `TrainingDetailView`：登记来源存在可跳转与源已删除只读两态。
- 自动截图真源为 `build/ui-reviews/v54/`：iPhone / iPad × Light / Dark，共 52 张；动态字体、VoiceOver 和真实长按拖动仍由 H-27 人工验收。

## 2026-09-27 每日3D测量接入审计

本轮 FreePlayView 仅增加显式 `-daily3D.diagnostics` 的阶段标记与生命周期回调，既有导航、sheet目的地、玩法和存档入口保留。签名差异来自sheet后7行窗口中的 `updateDaily3DPlaybackDiagnostics()`，已与冻结源码逐行核对（`build/daily-3d-20260927/route-signature-review.patch`）；只刷新该文件签名。CSV补充普通及诊断开关的idle回归状态；测试校准当前横屏状态标识、窗口坐标和上手杆数语义，不改生产规则。验收见 `tasks/DAILY-CLEARANCE-3D-20260927.md`，模拟器证据不代表真机性能完成。

## 2026-09-24 每日交互与规则路由审计

FreePlay既有玩法/开球sheet保留；每日重开改成同页双操作浮层，规则裁决也是同页状态，不增加生产目的地。签名漂移来自sheet后7行采样包含的开球镜头onChange调整，已对照本轮baseline核实后仅刷新FreePlay签名。RootView新增dailyInteraction.sharedPage是DEBUG启动参数取证入口；batch额外限制targetEnvironment(simulator)，不进入真机。覆盖状态已追加CSV；本轮证据见tasks/每日清台交互规则_交付验收.md。


## 2026-10-14 三规划页信息入口审计

用户批准信息精简第1批，三页新增同一互斥sheet枚举：更多→操作说明、方案按钮长按→当前方案详情（单解亦可轻点进入）；关闭恢复原页，未新增Tab或更换练习入口。PlanThree/Silu原开球sheet继续保留，防守首次具有sheet路由。审计三份View源码及实际手机入口后，只刷新这三份路由签名，CSV补充状态/测试/原图位置。共享PlanningInformationSheet为三页内部面板，不登记成新的独立练习页面。跨尺寸及最终验证见本轮信息精简报告。

## 多球走位增量（2026-10-26）

新增练习→打→MultiBallPracticeView，设置完成进入FreePlayView的multiBallPractice模式，生产单入口含正式2D/3D。注册本页与共享入口状态，证据见UR-20261026-multi-ball-practice；仅刷新本轮MainTabView、AngleHomeView、FreePlayView路由签名。新UI测试只向显式V52_SHOT_DIR/TEST_RUNNER_V52_SHOT_DIR写截图，缺环境时仅保存XCTAttachment；每轮独立目录，清理由受管工作区负责，不覆盖v47基线。全局门禁仍有既有ControlLayoutLibrary声明失配及其他页面签名漂移，本轮未重签其他页面。

2026-10-26第二轮覆盖上文单入口约定：两个正式入口固定2D/3D；3D与2D自由训练Pro，2D三题共享每日额度。页面与菜单状态登记更新，证据见tasks/ui-reviews/UR-20261026-multi-ball-access-r2.md。

## 2026-10-27 门禁登记修复

上文保留的声明失配与路由签名漂移在本次集中核对。此次只修改登记资料，未修改App、校验脚本、必需页面集合或检查阈值。

- `ControlLayoutLibrary` / `ControlLayoutEditor` 已在10-19全量替换中退役；同名文件只剩标题/历史迁移元数据扩展，没有同名View或调用入口。依据 [L00–L06实施记录](../../../tasks/table-control-layout/LOCAL-ROLLOUT-20261019.md)移除两条过期独立页面记录。现行编辑器是 `ControlLayoutHost.swift` 内的 `FreeControlHost: ViewModifier`，嵌入各球桌页；不伪造独立页面。覆盖状态及 `testPageLocalFloatingLayout` 登记在共享宿主消费者FreePlayView，其他页面的历史验证范围以L00–L06记录为准。
- `SettingsView` 已移除通用布局管理入口，保留球贴/球杆等设置导航。删除旧布局库状态，将相关测试指向实际存在的 `testRetiredGlobalEntryAndEmptyMode`，登记入口不存在的预期。
- `MainTabView` 的 `.accuracy2D/.accuracy3D` 与 `.separationPractice2D/.separationPractice3D` 分别进入 `AccuracyPracticeView` / `SeparationPracticeView`；补上两页漏登记的正式入口、设置/练习/总结和订阅状态。
- 逐项审阅8份签名变化：准度和分离角新增订阅sheet；角度/瞄准点为订阅关闭后的重开处理；两球为订阅关闭回调及后续上下文；多球设置为待开始/自由训练订阅续接；FreePlay为每日/多球订阅sheet及原开球选择器；Settings为旧管理导航退役后的现行外观导航。设置页自身为阶段内容替换，不误记为新的sheet。更新相关CSV状态后刷新这8份签名，其余签名保持。
- 补齐15个已有测试写盘入口，详 [写盘审计](write-surface-audit.md#2026-10-27-既有测试写盘入口补登记)。此次仅检查源码，没有执行生成器、同步探针或截图测试。

验证日志：`output/route-gate-repair-20261027/`。UI基线核对为66张截图、89个页面、203个测试写盘文件；`make -f scripts/Makefile verify-gate`退出码0，文档体积及`git diff --check`通过；临时清单构造的错误页面名、错误签名、遗漏写盘入口均被原门禁拒绝（3/3），未修改真实源码或校验规则。历史截图/任务报告仅说明已有证据，不代表本轮重跑App、真机或视觉验收。

2026-10-31：新增KickPracticeView与KickPracticeSettings，生产路径为AngleHomeView打区→AngleRoute.kickPractice2D→MainTabView→解球设置/球桌。CSV登记94页；新增路由与AngleHome签名经源码核对后更新，验证状态以解球页面卡为准。


2026-11-01：新增BankPracticeView／BankPracticeSettings，正式入口为练习→打→翻袋练习；源身份bankPractice2D，页内切3D，旧bankShot工具保持。48题重放与三尺寸定向UI已通过，结果按用户反馈简化且SE定向复验通过，最终范围见翻袋页面卡；覆盖登记不代表原生验收。

2026-11-01后续：翻袋替换为21569题，一至三库；全量转换／包内解码、360题App重放及SE的14逻辑＋4UI通过。旧48题证据保留为历史，现行验证见BANK-APP-IMPORT-20261101。路由和公共菜单面未改变。


## 2026-11-05 退役防守求解与新增页面登记

- 按[延期任务卡](../../../tasks/DEFER-DEFENSE-BANK-LESSON-20261103.md)，旧“解→防守求解”`SnookerTacticsView`已移出生产，现行CSV与必需页面集合移除该项。原覆盖行转存[退役覆盖记录](../../../archive/deferred-features/20261103-defense-bank-lesson/route-coverage-retired.csv)，源码与历史证据仍保留于原存档；不恢复功能，也不将存档源码伪装成生产入口。
- 核对`AngleHomeView`与`MainTabView`：新“打→防守练习”对应`DefensePracticeView`，训练设置对应`DefensePracticeSettings`；“学→进球容错角”对应`PocketToleranceView`。补齐三项现行页面登记及必需页面约束，测试/截图引用各自已完成的原生验证记录；本次只改登记与校验元数据，未重跑App或改写历史验证。
- 签名差集仅四处：删除SnookerTacticsView、新增DefensePracticeView/Settings、更新AngleHomeView。后者路由枚举已删除snookerTactics并增加defensePractice2D/pocketTolerance，已审阅现有生产入口与目的地；MainTabView和RootView签名已与现状一致，无需重签。其他签名保持。
- 保留现行源码存在、View声明、必需页面、路由签名与测试写盘面检查；66张历史截图基线及204个写盘面清单不变。证据：`output/route-registration-20261105/`。

验证结果：`make -f scripts/Makefile verify-gate`退出0；v47基线` screenshots=66 routes=98 write-surfaces=204 FAIL=0`。定向CRLF感知diff检查通过。本次未运行App构建/模拟器，未改变生产代码。

2026-11-07 提交前按源码核对四页。练习首页按基础、准度、控球、走位、进阶、策略分组，卡片与目的页共用路由权益。角度测验结果页调整两个链接的标题，分别进入瞄准原理与基础角度训练。拍照页可使用球形或按当前用户保存为自定义球形。走位求解从 Pro 入口进入，默认画落区，可直接拖球。CSV 已登记这四页的状态。本轮核对源码和清单，历史截图沿用原采集日期。

K 球的袋角批量复验由 QJ_JAW_AUDIT、QJ_JAW_FAMILY 显式启用，在指定工作目录原子写入对应的 *-app-replay.json。复验脚本启动前移除同名旧报告并读回新文件，目录由该次复验管理。


2026-11-26 v73.3：新增扎杆/跳球两个正式进阶入口，经AngleRoute.massePractice/jumpPractice→MainTabView→SpatialQuizView(mode:)进入独立会话，共用SpatialQuizSettings。设置为阶段内容；订阅使用现有sheet。仅AngleHomeView枚举签名变化及SpatialQuizView新sheet纳入签名；其他路由签名未变。两模式实际导航及取消/重进见B3/B5原生证据。


## 2026-11-28 v76历史读取路由复核

签名差集仅HistoryCalendarView：正式训练详情继续按ID进入TrainingDetailView；认知详情从携带完整会话改为HistoryCognitiveDetailView按owner/sessionID加载，再呈现既有AngleSessionDetailView；订阅sheet保持。加载、失败重试及来源已删除态属于原详情入口的读取包装，不是新增训练目的地。列表点击和三处sheet源码已逐项复核，CSV补登记W6的分页、详情返回/删除及认知按ID状态。实际两系统原生详情证据见tasks/tab-performance-v76/W6.md；此次只刷新这一文件签名，原66张截图及测试写盘清单保持，未扩大旧截图的验收结论。W8最终模拟器结果见tasks/tab-performance-v76/RESULTS.md，真机仍待验。

## 2026-12-14 工作区快照的路由复核

将 513ab78d0 已登记的 13 份路由签名分别从该次源码复原，再逐项对照当前路由及周边语句。文件集合相同。RootView、ProfileView、FreePlayView 在本次提交的父版本 c9a350294 已有差异。CSV 的 20261214-source-audit 指源码复核，原截图仍指原批次，测试列是回归入口，本次未重拍或运行 UI 巡游。

- RootView 在授权、同步与迁移提示处理完后承接会员返回，SubscriptionView 在登录弹层关闭时保留产品选择。动作深链按 ID 解码。ProfileView 提供通用设置、数据管理和已登录时的账号安全，后两者分别打开 SettingsView 的 data 和 account。移除个人页可选引导重播，保留首次引导。同步同意提示由共用流程承接。
- SettingsView 的语言选择链接在 DEBUG 条件内，不能据此认定正式版出现该入口。DrillTutorialView 仍为画廊入口，内部 TutorialGallery 按原球形与序号交给 TutorialMediaViewer，使内容随当前语言更新。均沿父页登记。
- MainTabView、HistoryCalendarView、TrainingDetailView、PlanDetailView 更新显示文字或无障碍表达。DrillRecordView 的弹层适配大字号。TrainingNotesView 的直接详情辅助仅供 DEBUG。FreePlayView 使用多球项目共用额度，没新增玩法入口。
- TrainingHomeView 保留训练入口，适配本地化与版式。历史样本和故障注入位于 DEBUG 模拟器条件内，受测试参数及内存存储限制。不得作为真实用户数据路径。

复核入口见 [登录流程](../../../tasks/login-flow-20261211/RESULTS.md)、[语言合同](../../../tasks/i18n-20261213/current/CONTRACT.md)、[入口测试](../../../CuePhysUITests/CueLanguageUITests.swift)、[个人页引导回归](../../../CuePhysUITests/OnboardingProUITests.swift)。现有截图不证明新状态已经过视觉验收。
