# v79 · 相关页面源码审计与验收清单

日期：2026-11-30（北京时间）。需求：[v79.2](../../问题集合_v79.md)。本表保留22项普通击球场景盘点；新增选择完成／临时2D编辑退出及无杆页适用性见[补充审计](DECISION-CAMERA-AUDIT.md)。本表的排除只针对普通杆起身。“已核”仅表示直接读取源码／调用链。W0已开始原生失败基线，逐轮结果见[W0记录](W0/RESULTS.md)；下表“未验”指修复后的验收尚未完成，不否定已经取得的失败证据。不把内部函数名里的demo/play等同用户操作语义。

## 1. 共享击球桌：7项正式场景

以下普通击球均进入 `PositionPlayViewModel.play → launchBalls → finishStrike`。现有进袋／整杆停稳分支缺第一库和目标独立停稳；已有下一杆推荐不得掩盖本杆时机错误。

|ID|正式入口与变体|已核源码锚点（行号为本次快照）|目标身份与保留项|判定／批次／原生状态|
|---|---|---|---|---|
|A01|分离角与走位；旧shotSimulation路由同归编排页|`CuePhys/App/MainTabView.swift:289`；`Features/PositionPlay/Views/PositionPlayComposerView.swift:67`；`FreePlayView.swift:599`|指定进袋目标／自由真实首碰；推荐开关、摆球、原杆恢复|继承；W1试点；未验|
|A02|每日清台普通杆，自动／评分规划|`CuePhys/App/MainTabView.swift:185`；`FreePlayView.swift:3505`|冻结本杆合法目标；保留规则裁决、规划角色、开球独立流程|按业务调整；W2；未验|
|A03|自定义球形的练习桌|`Features/CustomFormationPractice/CustomFormationPracticeView.swift:163`|练习P01，模板编辑legacy分开；来源、练习进度不变|继承普通练习；W2；未验|
|A04|多球走位；自主／规划及两个维度入口|`Features/MultiBallPractice/MultiBallPracticeView.swift:15`；`FreePlayView.swift:206`|当前击打球，不是第二／第三角色；规划续接不被旧镜头覆盖|按业务调整；W2；未验|
|A05|蛇彩练习|`Features/SnakePractice/SnakePracticeView.swift:10`；`FreePlayView.swift:214`|按指定球序确认本杆对象；失败、犯规、首杆摆母球保留|按业务调整；W2；未验|
|A06|动作库详情→自由试打|`Features/DrillLibrary/Views/DrillDetailView.swift:168`；`PositionPlayComposerView.swift:104`|只纳入非连续序列的实际试打；动作身份与原题重试保留|按业务调整；W2；未验|
|A07|拍照建球形→确认后编排|`Features/BallExtraction/Views/BallExtractionView.swift:73`|导入盘面实际杆；校准阶段不适用；导入后求解另计C03|继承；W2；未验|

本节省略的 `Features/…` 路径均以仓库 `CuePhys/` 为根。共享函数完整路径见§4。

## 2. 教学宿主与空间页：15项

|ID|页面与必须区分的分支|直接核实的普通播放锚点（均在CuePhys/Features下）|当前接法／目标映射与本轮要求|判定／批次／原生状态|
|---|---|---|---|---|
|B01|准度练习，练习／正式答题|`AccuracyPractice/AccuracyPracticeViewModel.swift:474`、`:497`|无事件起身；实际prediction＋目标球；不改变方向／力度作答和计数|继承；W3；未验|
|B02|分离角练习|`SeparationPractice/SeparationPracticeViewModel.swift:606`|无事件起身；固定目标／方向；路线预显等待不属于球运动时钟|继承；W3；未验|
|B03|两球走位：轨迹／自由|`TwoBallPractice/TwoBallPracticeViewModel.swift:549`、`:591`、`:633`|提交保留人称，触球仅登记rolling；本杆target，`_8`是第二球，不能替代|继承；W1试点；W0 r2真实UI确认普通自由杆结果仍firstPerson；修复未验|
|B04|三球走位：第一／第二杆|`ThreeBallPractice/ThreeBallPracticeViewModel.swift:593`|无事件起身；每阶段重新冻结本杆目标；阶段自动推进不执行两次相机请求|按业务调整；W3；未验|
|B05|K球练习|`KBallPractice/KBallPracticeViewModel.swift:539`|无事件起身；进攻目标与被K球分开，不能用第二球碰库作首库|继承；W3；未验|
|B06|翻袋练习|`BankPractice/BankPracticeViewModel.swift:566`|无事件起身；最终进球时忽略更早的目标碰库|继承；W3；未验|
|B07|解球练习|`KickPractice/KickPracticeViewModel.swift:540`|无事件起身；母球的首库不算目标的首库；目标错碰分支独立|继承；W3；未验|
|B08|防守练习，各题型|`DefensePractice/DefensePracticeViewModel.swift:579`|无事件起身；`physicalNodes`多球映射必须与提交杆一致|按业务调整；W3；未验|
|C01|翻袋工具：自由／求解击打|`AngleTraining/ViewModels/BankShotViewModel.swift:575`、`:1146`|普通杆显式触球切镜；求解的runSolveDemo默认replaying=false也是普通试打；回放true排除|继承普通试打；W4；未验|
|C02|颗星解球工具：自由／求解击打|`AngleTraining/ViewModels/DiamondSystemViewModel.swift:525`、`:1054`|两普通分支触球切镜；母球多库过程与目标后续事件分开|继承普通试打；W4；未验|
|C03|走位求解；含照片进入求解|`PositionPlay/ViewModels/SiluTrainerViewModel.swift:1101`、`:1320`、`:1390`|P01下不启用触球切镜，停稳可能按下一选择回镜；回放`:1253`另处理|按业务调整；W4；未验|
|C04|打一走二想三|`PositionPlay/ViewModels/PlanThreeViewModel.swift:1593`、`:1894`、`:1928`|普通杆触球切镜；后两球的角色／预选袋与当前球分离；回放`:1826`保留|按业务调整；W4；未验|
|D01|扎杆与跳球自由桌普通杆|`SpatialPractice/SpatialPracticeViewModel.swift:349`、`:432`、`:450`|普通杆无事件起身；自有paths时钟；在解算结果freeze前提取真实相机事实；开球另判|按空间事实适配；W5；未验|
|D02|扎杆练习|`SpatialQuiz/SpatialQuizViewModel.swift:367`、`:439`、`:472`|普通提交无事件起身；facts有角色／接触事件，paths独立播放；示范先第三人称就位保留|按空间事实适配；W5；未验|
|D03|跳球练习|同上，`CuePhys/App/MainTabView.swift:264`|与D02共用VM但mode独立验；飞出台面不算进袋，落台不算吃库|按空间事实适配；W5；未验|

八类平面练习均显式配置 `.p01Replayable`；`beginTeachingRollingCamera`只记录母球／杆向，`updateTeachingStrokeCamera(false)`调用的settle保持当前姿态，不能代替本轮事件切镜。空间两答题即便同一VM也必须分别覆盖。

## 3. 已分析的保留／不适用分支

|场景|源码／现行合同依据|本轮处理与负向验收|
|---|---|---|
|开球，含空间自由开球|`CuePhys/Core/Rack/BreakFlowRunner.swift:460`|保留onCueHidden→watchP01Break；普通杆新事件不能抢占开球后退镜；有此能力的每个宿主核分流。|
|个人上一杆回放|`ShotReplayCamera`及各VM的replay标志；PositionPlay回放调用`:3435`|保留原杆快照与回放结束现场；不得增加本轮起身。重打后新提交则适用。|
|练习参考示范|平面demonstrationInput／isReplaying；SpatialQuiz`:447`|保留输入只读、原相机恢复；空间示范已要求先第三人称就位再出杆，本轮不能改坏。|
|动作库连续逐杆演示／试打的序列模式|PositionPlay`:3715`、`:3798`；`CuePhys/Core/Scene/DrillSceneView.swift:508`、`:644`|按SequenceSceneTransition既有逐杆取景；不能因共用runCueStroke自动套普通杆规则。|
|动作详情、训练／历史内嵌演示|同DrillSceneView播放消费者、TP17/25|只读播放保持；缩略图、封面、离线视频不接普通杆状态。|
|角度练习、瞄准点练习|`AimingQuizViewModel`、`AimPointSceneTrainingView`|答题／结果展示不等于实际运杆击球；本轮不新增物理播放。原观察、答案保护和临时俯视回归。|
|角度与瞄准、进球容错角、分离角图谱、加塞吃库图谱|`AngleDynamicViewModel`、`PocketToleranceViewModel`、`SeparationAngleAtlasViewModel`、`CushionEnglishAtlasViewModel`|配置相机但无本轮普通出杆播放链；公开教学取景和参数保持。|
|拍照校准／确认|`BallExtractionView.swift:73`之前的采集／校准阶段|静态摆条件，不新增自动起身；确认后两去向分别A07/C03。|
|自定义模板编辑|`CustomFormationPracticeView.swift:168`以isTemplateEditor分策略|模板编辑保持原摆球／测量身份，不因练习桌适配切换策略。|
|Batch内部编排台|`BatchAuthoringView.swift:649`固定2D，`:1099`调用composer.play|虽有实际击球，共用VM改动不能强切3D；不新增第一人称。|
|浅谈凭感觉瞄准|`AngleTraining/Views/BallFeelView.swift:5`|阅读页与练习导流，无普通出杆播放；不适用。|
|退役自由击球入口|`CuePhys/App/MainTabView.swift:293`|显示移除提示，不复活旧入口；底层旧宿主／legacy策略只做受影响回归。|

上述“不适用”指本轮自动起身，不豁免其实际共用相机／生命周期被改动后的负向检查。只读历史不需要重新计算事件。

## 4. 共享源码与测试锚点

全部路径、符号与行号于2026-11-30直接检索／阅读核实，实施时重新定位；核心文件指纹见 `SOURCE-BASELINE.json`。

|路径|锚点|用途／限制|
|---|---|---|
|`CuePhys/Core/Scene/CueStroke.swift`|207 runCueStroke；311 transitionPlayerCameraForShot|出杆默认false；切镜要求3D、firstPerson、非manual、杆引用匹配。|
|`CuePhys/Core/Scene/CameraRig.swift`|68 selectP01；248 beginP01RollingShot；358 owner；362 context；1244 settleP01Cue；1538 isPlayerViewFor；2122 pinch|自动与手动入口、冻结参考和手动状态；不得仅清空所有相机状态粗暴修复。|
|`CuePhys/Features/AngleTraining/ViewModels/TeachingTableHost.swift`|122 updateTeachingStrokeCamera；130 beginTeachingRollingCamera；231 settleTeachingCamera|共用教学宿主的起／止和保持姿态；接本轮消费状态的候选位置。|
|`CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift`|813 strokeGeneration；2954出杆；2964 launchBalls；3046 finishStrike；3130 recommendTargetAfterShot|当前进袋／杆末分支、代际和下一杆推荐。|
|`CuePhys/Core/Physics/ShotPredictor.swift`|76 ShotEvent；89 ShotPrediction|ballBall／ballCushion／pocket、完整终态标志。|
|`CuePhys/Core/Physics/TrajectoryRecorder.swift`|10 BallFrame；280 localStaticContacts；287 framesByBallName；314 stateAt|逐球状态及空间真实接触；不能把初始stationary当最终停稳。|
|`CuePhys/Core/Physics/TrajectoryPlayback.swift`|390 stateAt；536 action|平面及解析播放的真实时钟／运动；相机事件不要另开墙钟。|
|`CuePhys/Features/SeparationPractice/SeparationPracticeRecord.swift`|85 prediction；108 events重建|平面冻结事实可供相机使用，不必修改旧成绩。|
|`CuePhys/Core/Training/TrainingQuestionBank.swift`|101 TrainingProofEvent|平面持久事件含球名、类型、时间、库ID。|
|`CuePhys/Features/SpatialPractice/SpatialPracticeRecord.swift`|44 Sample；63 Shot；190采样／freeze；258 firstCueContact|采样无速度／事件全集；不能用声音反推球ID；新普通杆优先内存摘要。|
|`CuePhys/Core/Training/SpatialQuizPhysics.swift`|71 facts|真实胶边、袋角与其他接触表面的归类及来源证据。|
|`CuePhys/Features/SpatialQuiz/SpatialQuizRecord.swift`|27 SpatialQuizShot|physical与facts分离；当前结果可用，不代表自由空间有同样字段。|
|`CuePhysTests/PositionPlayFreeAimTests.swift`|1374 DailyPocketCameraTimingTests；1533 miss测试|旧每日进袋／杆末测试；新增必须覆盖生产P01。|
|`CuePhysTests/CameraSurfaceTests.swift`|1021 P01CameraIntegrationTests；2255 held pan；2330 manual view|生产P01、滚动观察与下一杆衔接的既有保护。|
|`CuePhysTests/PositionPlayUndoSnapshotTests.swift`|20测试类；176／218求解撤销|保留原解／机位和业务快照。|
|`CuePhysTests/SpatialPracticeTests.swift`、`SpatialQuizTests.swift`、`SpatialQuizIntegrationTests.swift`|现有物理／连续性／会话测试类|补适配时机，既有物理／判题回归不改期望求通过。|
|`CuePhysUITests/TwoBallPracticeUITests.swift`|615相机巡游后回第三再击球|不等于从第一人称击球后自动起身的证据，须补真正用例。|
|`CuePhysUITests/V52DailyClearanceUITests.swift`|1557第一人称击球测试|可用既有正式入口，补实际事件前后断言。|
|`CuePhysUITests/S2_ShotPagesLayoutUITests.swift`及各Practice／Spatial／DrillTryout／MultiBall／Snake测试文件|既有页面导航与数据隔离入口|复用helper，逐页新增定向时序用例；方法名称以实施时实际新增为准。|

## 5. 局部统一规范判定

本轮是已接入页面的局部相机时序修订，继承[v68页面能力表](../../问题集合_v68.md)及原有页面检查表，不宣称本轮重验全部布局。按页面A/B/C/D行结合以下判定留证：

|条款|本轮判定与具体检查|当前状态|
|---|---|---|
|TP01|继承：真实路由／模式／阶段，旧双维度入口不重复算项目|源码已核，原生未验|
|TP03/16|继承：旋转／视口重建／2D与临时俯视不兑现旧请求|未验|
|TP10/11/13/15|继承：调参不等于出杆，成功提交后才冻结，旧预测无效|未验|
|TP14|按业务调整：本杆起身与下一目标推荐分开；关闭推荐仍按R01–R04|规则确认，未实现|
|TP17/18|继承新规则：事件时机、默认第三人称、有效手动接管和跨停稳松手|规则确认，未实现|
|TP22/23/24|继承：题面答案与路线揭示、特写、结果提示不因相机先后泄露或抢状态|未验|
|TP25|按阶段调整：普通杆纳入，开球／个人回放／参考示范／序列保持|源码分支已核，未验|
|TP26/27/29/30/31|继承：数据／偏好隔离、真实物理事实、取消／后台与减少动态效果|未验|
|TP32/33/34|按业务调整：纯教学排除普通杆；固定题继承起身；规划／空间身份和流程保留|源码已核，未验|
|TP35/36|继承：逐页证据、共享双消费者、规范／页面差异／结果分别回写|方案已建，功能验收未开始|
|其余TP02/04–09/12/19–21/28|沿用原页面合同；本轮不改布局、设置、仪表、操作布局；共享变更若波及则补入当批影响项|本轮未重验|

实施接手时若某个入口找不到原完整TP01–TP36清单，W0补齐其适用性；缺旧清单不能被本表“局部修订”掩盖。验证规模仍按本轮时序风险选择。
