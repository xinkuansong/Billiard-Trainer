# 收官范围表 · 全部球桌消费者

2026-12-16 · [v1.3 执行方案](BASELINE-v1.3.md)的范围附表。当前只查源码，所有行均待实施核验。旧[页面清单](../table-page-adaptation/PAGE-INVENTORY.md)用于查漏，以当前路由和实际装配为准。批次进度只在主方案维护。

**单位为入口 × 模式 × 能力。** 逐行分别判定台呢、球面、球姿、播放取样。凡有同类能力且选型通过，都要用相应新版。只看 2D/3D 名称、页面偏好枚举、共享类名或历史截图，都不足以证明实际路径。没有该能力的格子写依据，不给静态图片增加实时渲染，也不把普通杆的时间修正直接用于独立时钟。

## 1. 分组与现场核验

|推广批|入口和锚点|须单独验证的行为|
|---|---|---|
|G1 首个场景与第二消费者|[每日清台](../../CuePhys/App/MainTabView.swift#L195)、[分离角与走位和编排入口](../../CuePhys/App/MainTabView.swift#L318)、[编排宿主](../../CuePhys/Features/PositionPlay/Views/PositionPlayComposerView.swift#L68)、[多球](../../CuePhys/Features/MultiBallPractice/MultiBallPracticeView.swift#L16)、[蛇彩](../../CuePhys/Features/SnakePractice/SnakePracticeView.swift#L10)、[自定义球形](../../CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift#L167)|同一 [FreePlayView](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L76) 分出试打、模板编辑、练习和每日等身份。[首次装配](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L741)不同。用一个非每日真实入口证明去掉每日专属依赖，再核各分支。保留规则、球数、相机、重打、保存和编辑权限|
|G2 教学、图谱与求解|[教学共用宿主](../../CuePhys/Core/Components/BTTeachingTablePage.swift#L436)、[场景挂载](../../CuePhys/Core/Components/BTTeachingTablePage.swift#L1073)、[翻袋和颗星求解壳](../../CuePhys/Features/AngleTraining/Views/SolverStageChrome.swift#L236)、[思路训练](../../CuePhys/Features/PositionPlay/Views/SiluTrainerView.swift#L36)、[打一走二想三](../../CuePhys/Features/PositionPlay/Views/PlanThreeView.swift#L22)、[图谱、袋口容错及动态角度](../../CuePhys/App/MainTabView.swift#L243)|分离角图谱、加塞吃库图谱、自由与求解态分开。检查标注、目标区域、方案切换、杆法、实击与演示。只读模式没有实击时保留其展示语义|
|G3 训练、答题及空间运动|[训练导航](../../CuePhys/App/MainTabView.swift#L276)、[角度](../../CuePhys/Features/AngleTraining/Views/SceneAimingView.swift#L166)、[瞄准点](../../CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift#L146)、[准度](../../CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift#L414)、[两球](../../CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift#L354)、[空间练习](../../CuePhys/Features/SpatialPractice/SpatialPracticeViewModel.swift#L497)、[空间答题](../../CuePhys/Features/SpatialQuiz/SpatialQuizViewModel.swift#L475)|包括分离角、两球、三球、K 球、颗星、防守、翻袋、扎杆与跳球。逐模式核实作答前后、答案保护、演示、成绩、空中高度与着地、取消重放。角度和瞄准点的 2D 也会创建共享场景|
|G4 嵌入、预览及工具|[动作详情](../../CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L221)、[训练记录](../../CuePhys/Features/Training/Views/DrillRecordView.swift#L405)、[共同示范场景](../../CuePhys/Core/Scene/DrillSceneView.swift#L135)、[外观组合](../../CuePhys/Features/Profile/Views/AppearanceCombinationPreview.swift#L18)、[引导外观](../../CuePhys/Features/Profile/Views/OnboardingStyleLab.swift#L222)、[球形提取](../../CuePhys/Features/BallExtraction/ViewModels/BallExtractionViewModel.swift#L298)、[批量编排](../../CuePhys/Features/BatchDrillStudio/BatchAuthoringView.swift#L369)、[批量提取](../../CuePhys/Features/BatchDrillStudio/BatchBallExtractionView.swift#L617)|核单杆／多杆、示范和重播、不同尺寸、主题换色、滚动离屏和重进。编辑与只读分别确认。模拟器专属工具单列，不能写成发布包已验证|
|G5 跨页路径与输出|[开球](../../CuePhys/Core/Rack/BreakFlowRunner.swift#L495)、[临时俯视](../../CuePhys/Core/Scene/AngleTrainingScene.swift#L1685)、[图解](../../CuePhys/Core/Scene/TableFigureRenderer.swift#L110)、[动作缩略图生成](../../CuePhys/Core/Scene/DrillThumbnailRenderer.swift#L24)、[导出](../../CuePhys/Core/Media/SequenceVideoExporter.swift#L1073)、[球感静帧](../../CuePhys/Features/AngleTraining/Views/BallFeelView.swift#L266)、[几何参考工具](../../CuePhys/Core/Components/BTGeometricReferenceTool.swift#L250)|横跨前四组，含回放、慢放、分身、反射及特写。对实时部分逐项接入，对离屏生成核共享材质与指定配方，对独立导出核固定时间轴。球感所查静帧明确使用 plainLegacy，禁止仅因同一场景类而覆盖。静态 PNG 展示无取样时钟，不要求批量重制历史图片|

**入口去重。** [主导航](../../CuePhys/App/MainTabView.swift#L318)中 shotSimulation 和 positionPlayComposer 都进入 PositionPlayComposerView，仍检查各入口的参数与退出。旧 freePlay 路由显示停用提示，不能用调试入口代替。其他真实入口若仍构造相应页面就保留。批量工作台[受模拟器编译条件限制](../../CuePhys/App/MainTabView.swift#L336)。以实际构建区分生产、内部和历史路径。

## 2. 偏好身份对账

[TablePreferencePage](../../CuePhys/Data/Models/TablePreferencePage.swift#L4)是查漏清单，不能替代对不带偏好身份的场景和独立播放器的搜索。每个名称在本表只登记一次。开球和临时视图等横切路径另外核对。

|推广批|需要逐一追到实际入口或说明去向的身份|
|---|---|
|G1|dailyClearance、freePlay、shotSimulation、snakePractice、multiBallPractice、multiBallPractice3D、composer、drillTryout、customFormationPractice、customFormationEditor|
|G2|bankShot、diamondSystem、silu、planThree、pocketTolerance、angleDynamic、separationAngleAtlas、cushionEnglishAtlas|
|G3|masseJump、massePractice、jumpPractice、sceneAiming2D、sceneAiming3D、aimPointScene2D、aimPointScene3D、accuracy2D、accuracy3D、separationPractice2D、separationPractice3D、kickPractice2D、kickPractice3D、defensePractice2D、defensePractice3D、bankPractice2D、bankPractice3D、kBallPractice2D、kBallPractice3D、twoBallPractice2D、twoBallPractice3D、threeBallPractice2D、threeBallPractice3D|
|G4|drillDetailPreview、drillRecordPreview|

## 3. 实施与验收记录

S01 对当前构建复查导航、宿主和以下调用，包括间接工厂、无偏好身份及模式切换。重复入口可以共享性能样本，仍须有各自的真实接线和业务结果。新增与失效入口记差异，不把搜索命中次数当成页面数。

```sh
rg -n 'TablePreferencePage|FreePlayView\(|BTTeachingTablePage\(|SolverStageChrome\(|AngleSceneView\(|DrillSceneView\(' CuePhys
rg -n 'AngleTrainingScene\(|configureReferenceTableRendering|configureDailyClearanceRendering|setupScene\(recipe:|refreshClothLighting|applyBall\(' CuePhys
rg -n 'TrajectoryPlayback\(|\.action\(for:|\.stateAt\(|BallSpinIntegrator|\.customAction\(' CuePhys
```

S01 按下表展开到具体入口和运行状态，S07 回填实现，S08 回填普通启动证据，S09 核对无遗漏。沿用[页面检查表](../../docs/design/table-pages/球桌页面检查表模板.md)的适用性分类。每格分开写适用性、实际实现、验证状态，按业务调整要说明保留的语义。每行可链接已有页面卡和批次证据，免抄原始记录。

|入口／模式／设备能力|台呢|球面|旋转|播放取样|实际程序与命中证据|画面、操作后状态及性能样本|安全回退及剩余问题|
|---|---|---|---|---|---|---|---|
|[S01 的 43 个身份、额外入口和调用点](closeout/routes.md)|逐机核对|逐机核对|按播放路径|按时钟分开|[源码及原版](closeout/S01.md)|其余页面尚未实测|维持现状|
|[S07 共享入口及逐组核对](closeout/S07.md)|参考配方依能力识别 W30、同源程序或 B3|原球|原旋转|21 处普通播放按条件选取，独立时钟保留|[身份与调用清单](../../output/render-closeout-20261216/s07/audit.json)|[12 项定向验证与静帧对照](closeout/S07.md)，普通导航及逐页实显待验|未知程序回退，默认仍旧版|
|[S08 逐页与组合](closeout/S08.md)|核实际程序与绑定|原球|原旋转|核实际档位及取样|模拟器合计 41/41 个实际身份有材质回执|导航 28/28，回放核对 7/7，iPad 对照见 S08，[手机两档](closeout/S08-phone.md)均有实显，120 长局热停|原版风险保留|
|[S09 生产默认](closeout/S09.md)|参考桌按程序与资源校验启用，俯视独立|原球|原旋转|仅符合条件的 3D 普通杆，60 沿用原取样|默认与回退 Release 构建通过|独立无采集版 iPhone 两项通过，其他未变路径沿用 S08|编译条件可回退，长期热表现待核|

[独立版试打](BASELINE-v1.3.md#L128)后用户已授权接入所有适用页面。确认后的共享推广顺序为 G1 → G2 → G3 → G4，各组同步核 G5。任何组有未命中、失败或漏接，先保住原行为，再修复并复验。确因设备或业务不兼容的分支记录复现条件和适用实现。未完成适配不能写成不适用。交付时列出各项适用、实际启用、有证据不适用及未通过数量，所有适用项都通过才可声明全覆盖。
