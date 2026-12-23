# R01 独立静态复核 · 候审

原导航、写盘两道检查仍失败。这会阻断包含它们的完整门禁。未据此发现生产页面下线或用户数据损坏。本次不进行 Phase 签收、基线更新、构建、模拟器或服务验证。全书查询代 914a612884b077a23e69，view.StatisticsView 当时过期，以源码为准。

在仓库根执行 `python3 -IB tasks/product-handbook/resolution/routecheck/review.py`，对照 [checks.txt](checks.txt)。脚本退出 0 表示复核过程完成，原门禁结果看分项 exit。独立复算 d4d4bfa6a 旧 53 项、现行 54 项，30 改、2 入、1 出，逐块重建差异与 [工程原件](../engineering/route-window-diffs.txt)一致。33 份文件均能在项目 Sources 找到引用。原图 66 份哈希一致，仅证明存档完整。扫描只取标记和随后六行，不能证明全局可达性或构建包状态。

[路由规范](../../../../docs/design/v47/route-coverage.md#门禁机制)明确先分可达范围，更新覆盖表批次、状态、截图、测试，人工复核后刷新签名，再跑 `make -f scripts/Makefile verify-gate`。智能体可做归因、证据核对、补测和候选准备，不能替代这里明定的人工复核。机器查 101 行声明与必填字段，旧说明的 98 行是历史值。23 行含 planned 或 new-v47 标记，需核实是否已有实证及对应批次，不能以脚本未报空字段作结。不要为两个新增组件虚增生产页，也不要移除会员状态页。写盘脚本要求先登记输出、清理与污染风险，未见相同的人工刷新条款。

## 复核范围

[candidate.tsv](candidate.tsv) 是候选覆盖表增量，按现有宿主合并。已查 13 个宿主和对应测试类与方法声明。测试名提供复用入口，不保证断言覆盖每个条件。先对照同源版本、实际入口、图和断言，缺哪项才补哪项。批次和截图待实证再填，不提供直接覆盖签名的补丁。

1. 会员链。RootView:62–76 同意后带所选商品返回，ProfileView:109–110、137 保留状态与未购两种入口。SubscriptionStatusView:78、144 升级由 MembershipPresentation 承接，受当前权益、归属和可购买条件约束。ProOffer:4–19 只对这些宿主按 iPhone sheet、iPad 全屏处理。SubscriptionView:179 与状态页:55 共用三类详情。核关闭返回、终身不显示升级、登录后不自动购买。FreePlayView:706–708 仍直接 sheet，不外推全 App。
2. 记录 → 统计 → 认知分组。HistoryCalendarView:104、StatisticsView:64–65、163、AngleHistorySection:59、105–154、AngleHistoryViewModel:154–157。外层 ProAccessGate 允许且有认知结果才查选择，未授权先查锁，不能从内部免费分支推断可访问。三语长项、最新和取消。WAVE572 第 16–18 行记录英文截断修复，修后图待证，三语 testAngleStatistics 已列 output/i18n-20261213/wave14/selectors-zdiv，先读该批，不另排重跑。
3. 训练 → 帮助。TrainingHomeView:846、MainTabView:17、194–198、TrainingHelpView:14、42，核同 owner 的计划列表及数据设置子页返回。
4. 训练 → 心得。TrainingHomeView:836、MainTabView:188、TrainingNotesView:251、275–281。详情改弹层内独立栈，验证编辑补记返回、删除最后一条自动退出当天、多条仍保留。参照 WAVE144 第 38 行，删除只在测试内存库。
5. 几何测验。GeometricAngleQuizView:407–412 与 MainTabView:235、276，偏差 off 才出现瞄准原理，练习始终可达。现有双链接用例可复用。
6. 训练记录。DrillRecordView:104–106 的精讲参数触发 DrillTutorialView:122 的 iOS 26 手机分支，核返回及图集保持球形、缺图。另在 DrillRecordView:301–303 核休息选择器普通 360、大字 large。两者是不同弹层。
7. 个人资料。PersonalInfoView 的 activeNotice 在生日编辑时隐藏，核关闭后提示、清除及返回。
8. 训练首页。official/named 是 SourceTitle 展示值，核官方 ID、同名用户标题和旧快照回退即可，不算新增导航。启动参数、故障注入和跨日夹具单列测试环境，不计生产入口。

30 处变化中以上涉及 10 个变化文件，另有 20 个签名窗口未见新增目的地。AccuracyPractice、AimPointSceneTraining、BankPractice、DefensePractice、KBallPractice、KickPractice、SeparationPractice、SpatialQuiz、ThreeBallPractice、TwoBallPractice、BallExtraction、FreePlay 复用提示与动作回归；TheoryIndex、SpinAndEnglish、Settings、TrainingGoal、ActiveTraining、CustomPlanBuilder、PlanList 复用文字、菜单与身份核对。另核 SolverStageChrome 环境属性挤出窗口。仅限导航差异，不豁免原专项测试。

## 写盘候选登记

- CuePhysTests/V29W6HistoryStatisticsKindTests.swift:577–586 将两态各语言 PNG 作为 keepAlways 附件交给本轮 xcresult。无原固定目录写入。先登记附件名称 statistics-card-状态-语言、独立结果包和任务方按生命周期留存，再从直接探针清单退出。在 scripts、CuePhysTests、CuePhysUITests 未见旧 PNG 文件名消费者。独立的 CuePhysUITests/V29W6HistoryKindUITests.swift:26–33 仍向 build/w6-screenshots 写图，不能一并去登记或清目录。
- CuePhysTests/BTShotHUDBarRenderTests.swift:144–153、169–174 同样留存 PNG 和 DEBUG 视频附件。SequenceVideoExporter.swift:1580–1581 使用临时目录及 UUID 短后缀，成功返回后 defer 尝试移除该文件。导出抛错、进程中断或删除失败可能残留。建议保留登记，测试改为显式报告清理失败并核导出器异常路径，仅处理本轮拥有的临时文件。不得批清临时目录和 xcresult。
- 现探针 222→220。建议给 verify_v47_ui_baseline.py 的 current_write_surface_files 增加精确的 `SequenceVideoExporter.exportVideo(` 探针，当前四个调用文件已有三个登记，实算并集 221，仅退出 V29。补单独调用命中、纯附件不命中和新增未登记写入拒绝用例。该探针仍有别名和跨行局限。候审阶段保留两条原登记。此项可由获准修改工程的智能体处理。
