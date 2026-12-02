# 源码锚点索引

v2.0 · 2026-12-03（北京时间）。本轮实际读取现有源码核对；行号随工作区变化，实施前按函数/片段复定位。表中是现有消费端/状态入口，**不是已实现的新引导API**。所有新提示、能力事件、安装识别及协调层均未实施。

34场景与[首次合同](FIRST-ENTRY.md)一一对应。源码哈希与读取片段保存在[本轮身份](REVISION-AUDIT.json)；v1证据保持原样。

|场景|当前文件与行号|实际依据/下一追踪点|
|---|---|---|
|A01|[FreePlayView.swift:2689](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L2689)|主动作按序列、开球、正常击球分流，正常击球分支调用vm.play；按钮点击不等于有效杆|
|A02|[PositionPlayComposerView.swift:69](../../CuePhys/Features/PositionPlay/Views/PositionPlayComposerView.swift#L69)|普通/动作试打共用FreePlay，回调交给各身份；方向/杆速完成须追宿主业务事件|
|A03|[PositionPlayComposerView.swift:137](../../CuePhys/Features/PositionPlay/Views/PositionPlayComposerView.swift#L137)|首交互关闭说明；151–153说明卡及脚注；160–161试打说明入口|
|A04|[CustomFormationPracticeView.swift:247](../../CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift#L247)|编辑菜单分试打/摆球；250–251返回与采用；224–233真实保存结果|
|A05|[CustomFormationPracticeView.swift:238](../../CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift#L238)|正式练习菜单另存；278原编辑/练习信息分流|
|A06|[SnakePracticeView.swift:10](../../CuePhys/Features/SnakePractice/SnakePracticeView.swift#L10)|设置完成后进入FreePlay，原摆位/球序仍由业务控制|
|A07|[MultiBallPracticeView.swift:15](../../CuePhys/Features/MultiBallPractice/MultiBallPracticeView.swift#L15)|设置/恢复后进入FreePlay；configuration决定模式，72练习说明|
|A08|[FreePlayView.swift:2345](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L2345)|多球规划使用独立反馈分支；完整计划选择与接受事件实施前继续追控制器|
|A09|[SpatialPracticeView.swift:120](../../CuePhys/Features/SpatialPractice/SpatialPracticeView.swift#L120)|BTSpatialElevationWheel以enabled守卫，onNudge接vm.nudgeElevation|
|P01|[SiluTrainerView.swift:268](../../CuePhys/Features/PositionPlay/Views/SiluTrainerView.swift#L268)|信息层含setupComplete；273起compactPrompt按母球/目标/袋/工具逐项返回|
|P02|[PlanThreeView.swift:191](../../CuePhys/Features/PositionPlay/Views/PlanThreeView.swift#L191)|信息层prompt:nil、setupComplete:true；197起现有说明含计划与缺项点击行为|
|P03|[BankShotView.swift:18](../../CuePhys/Features/AngleTraining/Views/BankShotView.swift#L18)|翻袋接袋口选择；SolverStageChrome负责求解/自由实际动作|
|P04|[SolverStageChrome.swift:259](../../CuePhys/Features/AngleTraining/Views/SolverStageChrome.swift#L259)|free状态改变主动作和权限，261分别freeStrike/requestPrimaryAction|
|P05|[DiamondSystemView.swift:19](../../CuePhys/Features/AngleTraining/Views/DiamondSystemView.swift#L19)|颗星onPocketTapped:nil，不存在教学选袋步骤|
|P06|[SolverStageChrome.swift:271](../../CuePhys/Features/AngleTraining/Views/SolverStageChrome.swift#L271)|自由态方向输入与3D分开，277起打点求解微调/自由分流|
|Q01|[SceneAimingView.swift:482](../../CuePhys/Features/AngleTraining/Views/SceneAimingView.swift#L482)|答题打开输入；397提交键盘答案；418题目拥有袋口，禁止选择|
|Q02|[AimPointSceneTrainingView.swift:962](../../CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift#L962)|提交独立动作；1080方向输入按canAim及2D判断，3D另有路径|
|Q03|[AccuracyPracticeView.swift:130](../../CuePhys/Features/AccuracyPractice/AccuracyPracticeView.swift#L130)|固定袋口；132主动作分恢复/播放/击球，146方向、153打点|
|Q04|[SeparationPracticeView.swift:123](../../CuePhys/Features/SeparationPractice/SeparationPracticeView.swift#L123)|固定球/袋、阶段守卫；139打点；无此处手动方向接线|
|Q05|[TwoBallPracticeView.swift:146](../../CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift#L146)|固定球袋与当前模式状态；162打点及两球角色，65/69题目与路线变化|
|Q06|[TwoBallPracticeView.swift:162](../../CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift#L162)|与轨迹共宿主，场景模式按record/configuration区分，不能因共壳共用任务完成|
|Q07|[ThreeBallPracticeView.swift:115](../../CuePhys/Features/ThreeBallPractice/ThreeBallPracticeView.swift#L115)|袋口由canSelectPocket控制；58请求提示，130打点与131角色|
|Q08|[BankPracticeView.swift:114](../../CuePhys/Features/BankPractice/BankPracticeView.swift#L114)|固定球袋，129方向/135打点/137库序呈现条件|
|Q09|[KickPracticeView.swift:115](../../CuePhys/Features/KickPractice/KickPracticeView.swift#L115)|固定球袋，130方向/135打点；有效出杆守卫须进一步追VM|
|Q10|[KBallPracticeView.swift:130](../../CuePhys/Features/KBallPractice/KBallPracticeView.swift#L130)|两球角色、打点；132 lastRailOptional:true，不得把可选库教为必经|
|Q11|[DefensePracticeView.swift:131](../../CuePhys/Features/DefensePractice/DefensePracticeView.swift#L131)|方向输入、canAdjust门控；137打点/139角色；模式不同保留现有说明|
|Q12|[DefensePracticeView.swift:115](../../CuePhys/Features/DefensePractice/DefensePracticeView.swift#L115)|无选袋；与轨迹共宿主，按配置取任务说明，不能新增目标轨迹|
|Q13|[SpatialQuizView.swift:135](../../CuePhys/Features/SpatialQuiz/SpatialQuizView.swift#L135)|抬杆由canAdjust守卫；128示范canDemonstrate，81主动作vm.primary|
|Q14|[SpatialQuizView.swift:135](../../CuePhys/Features/SpatialQuiz/SpatialQuizView.swift#L135)|跳球复用抬杆接线；模式任务不同，控制动作能力才共享|
|T01|[AngleDynamicView.swift:76](../../CuePhys/Features/AngleTraining/Views/AngleDynamicView.swift#L76)|2D首次拖球文字；29首拖回调写已拖；77缺袋/78不可行也有信息|
|T02|[SeparationAngleAtlasView.swift:23](../../CuePhys/Features/AngleTraining/Views/SeparationAngleAtlasView.swift#L23)|八档图例onToggle接vm.toggleTrack；10打点只读，29杆速变化|
|T03|[CushionEnglishAtlasView.swift:10](../../CuePhys/Features/AngleTraining/Views/CushionEnglishAtlasView.swift#L10)|spinHeight绑定vm.spinY；23可见档切换，30高低杆更新|
|T04|[PocketToleranceView.swift:12](../../CuePhys/Features/PocketTolerance/PocketToleranceView.swift#L12)|objectObservationOnly、paletteTapped；原information用vm.message|
|E01|[BallExtractionView.swift:389](../../CuePhys/Features/BallExtraction/Views/BallExtractionView.swift#L389)|第4步步骤头；406–413拖球/选择；435底部说明随selectedKey分支|
|共有宿主|[BTTeachingTablePage.swift:259](../../CuePhys/Core/Components/BTTeachingTablePage.swift#L259)|现有页面参数允许按能力接入，尚无本轮新协调层|
|空桌提示|[BTBallPaletteBar.swift:4](../../CuePhys/Core/Components/BTBallPaletteBar.swift#L4)|现有BTBallPaletteHint；普通计时为3秒，不能作为能力完成|
|规划生命周期|[SolverStageChrome.swift:475](../../CuePhys/Features/AngleTraining/Views/SolverStageChrome.swift#L475)|旧informationLearned及message、三秒任务；只迁移已见|
|添球门控|[FreePlayView.swift:2336](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L2336)|2D、可编辑、不忙碌/转场/打点盘等才允许原添球提示|
|角度入口|[AngleHomeView.swift:274](../../CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L274)|练习入口集合；结合原SOURCE-AUDIT路由映射|
|正式导航|[MainTabView.swift:50](../../CuePhys/App/MainTabView.swift#L50)|AngleRoute进入实际宿主；退役入口不复活|

## 实施前必须继续闭合的事件

1. 调尺/移球：区分用户手势结束、合法接受、程序恢复和自动推荐，不仅观察Binding改变。
2. 出杆/提交/保存：沿当前页闭包追到拒绝、接受、完成/失败和异步身份；只点击onPrimary不能计成功。
3. 页面就绪：分别接恢复完成、首题有效、计算结束、相机转场、当前窗口锚点稳定；没有统一已核实API时标待定位，不猜名字。
4. 安装识别与TipKit部署：B1核工程部署目标和已有首用记录，无法证明新安装时不自动展示。
5. 本轮首次提示只需旁路消费业务状态；不要求改物理、成功标准、额度、存储Schema或题库。
