# 标准交互球桌现状与逐页引导设计

2026-12-03 · v2.0。范围按用户最新要求收紧：标准球桌＋实际操作。下列 34 行是业务操作场景，不能相加解释为 34 个独立 SwiftUI 页面；共用宿主的模式分别盘点。当前流程来自源码；首次文案与显隐以 [FIRST-ENTRY](FIRST-ENTRY.md) 为准，末列只是按需帮助的操作路径，不要求用户首次逐步做完。所有页面本轮均未进行原生运行验证。

## 1 覆盖口径

从 [练习入口](../../CuePhys/Features/AngleTraining/Views/AngleHomeView.swift)、[正式路由](../../CuePhys/App/MainTabView.swift)、[页面身份](../../CuePhys/Data/Models/TablePreferencePage.swift)出发，反查 `FreePlayView`、`BTTeachingTablePage`、独立角度／瞄准点宿主和照片校正 `AngleSceneView` 调用链。

当前练习入口源码声明 34 项直接卡片和 12 项已发布理论卡片，共 46 项；旧注释中的“43 public cards”不是当前计数依据。筛选标准交互球桌后保留 26 项：基础 1、准度 4、控球 2、走位 10、进阶 9。另纳入训练首页每日清台及动作详情上手试打。2D／3D旧路由不重复算新页面，模式切换和阶段差异仍要验证。

|范围|处理|
|---|---|
|标准击球、规划、答题、教学球桌|本轮完整纳入；正常入口、恢复、结果与子模式都要考虑|
|自定义球形|模板编辑、试打分支和正式练习分开；模板列表只记录前置导航|
|拍照建球形|只纳入第4步标准球桌校正；选照片、四角标定、照片标球保持原流程|
|角度预测、假想球练习|属于图解测验，不是本轮标准球桌，排除|
|六篇基础阅读／交互图解和十二篇理论|不纳入本轮；其中 T01–T03 虽有可变球形图，仍是阅读内图解|
|动作详情与训练中的内嵌演示、精讲媒体查看器|本轮排除独立引导开发；它们有播放／看图操作，但不是本轮标准操作球桌|
|内部批量提取与编排|仅模拟器／内部生产流程，列附录，不随普通用户引导实施|
|封面、缩略图、分享卡、外观搭配、离线输出|无本轮标准球桌操作任务，不新增引导|
|退役入口、开发直达、Preview|不作为普通用户覆盖证据；保留共用代码回归边界|

现有机制标记：**首次**＝确有已见／已操作记忆；**帮助**＝用户可打开说明；**规则**＝题意／设置说明；**状态**＝当前操作、异常或结果反馈。规则、状态和无障碍提示都不能自动算“完整新手引导”。

## 2 自主击球与编辑

|场景与源码|当前操作流程|现有引导与缺口|按需帮助路径与业务边界|
|---|---|---|---|
|A01 每日清台 · [FreePlayView](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift) `entryMode.dailyClearance`|训练页进入／恢复→玩法与开球→按当前规则选球袋或计划→调参击球→裁定／续打／结算；自由球、评分模式、重开另有条件|**规则／状态**：开球、玩法、球权、犯规、自由球、结束与额度信息；有结果操作。未见基础操作逐步带练|按玩法完成一杆，再查自由球、重开和局结算；不要求清完整局。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|A02 分离角与走位 · [Composer](../../CuePhys/Features/PositionPlay/Views/PositionPlayComposerView.swift) → FreePlay|练习→走位→进入默认或恢复球形→按可用模式摆球／选择／调参→击球→重打、回放或继续；可开球|**状态**：仅母球时添球提示、不可行反馈；普通入口没有试打说明卡。旧 `.shotSimulation` 与 `.positionPlayComposer` 正式路由均转本宿主|按需查方向、杆速、打点、摆球、重打；集中基础示例只从操作说明进入。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|A03 动作上手试打 · [Composer](../../CuePhys/Features/PositionPlay/Views/PositionPlayComposerView.swift) `sourceDrill`|动作详情选择球形→说明卡→序列模式或自由试打→播放／击球→重摆／恢复；具体模式由内容步骤决定|**首次／帮助**：`DrillTryoutBriefCard`、首次脚注、菜单“试打说明”；首交互／关闭卡就记已见。内容说明不等于控件学习|区分序列演示与自由试打，按实际主动作播放/击球，再重摆；原内容意图不变。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|A04 自定义球形编辑 · [CustomFormationPracticeView](../../CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift) `isTemplateEditor`|模板列表新建／编辑→添球、移球、工具操作→试打→返回摆球或采用试打后球形→命名保存／另存；未存退出确认|**状态**：保存错误、未保存确认、模板问题、空桌添球；“返回摆球”“采用当前球形继续编辑”菜单。未见完整编辑引导|添球/移球→可选试打→返回摆球或采用终局→命名保存；主动教学不替用户保存。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|A05 自定义球形练习 · [同宿主](../../CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift) 非编辑分支|选合法模板→开始练习／续练→摆球与击球→重打／回放→重新开始；可将当前球形另存模板|**状态**：无效模板需修正、保存进度失败、重开确认；与编辑共壳但动作不同|正式练习出杆→重打/回放；重新开始恢复模板初态，另存不覆盖原模板。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|A06 蛇彩练习 · [SnakePracticeView](../../CuePhys/Features/SnakePractice/SnakePracticeView.swift) → FreePlay|训练设置选择数量／顺序→首杆合法摆母球→按序连续进球→失误重打或新开→完成记录|**规则／状态**：设置项、母球自由球提示、失误原因与重开确认；未见调参带练|按球序→合法首杆摆母球→击球→看失误或剩余目标；不是任意拖球。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|A07 多球走位 自由 · [MultiBallPracticeView](../../CuePhys/Features/MultiBallPractice/MultiBallPracticeView.swift) → FreePlay|选择中八／追分、自由走位、球数→母球自由球上手→按玩法连续击球→局结果／下一局|**规则／状态**：设置 `practiceInstructions`、球权与进度、犯规；无三球规划要求|看中八/追分当前合法球→自由球摆位→击球续打；无额外三球计划。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|A08 多球走位 规划 · [同宿主](../../CuePhys/Features/MultiBallPractice/MultiBallPracticeView.swift)|设置规划模式→按玩法设置滚动三球意图与袋口→调打点／杆速并击球→承接计划与本杆得分→下一杆／局结算；追分球序自动安排|**规则／状态**：设置说明、球库角色、常亮袋口、缺项提示、得分详情；角色选择与实际计分并非独立教程|按可编辑角色选球袋→出杆→计划承接与评分；可主动跟做，正式局正常计次。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|A09 扎杆与跳球 自由探索 · [SpatialPracticeView](../../CuePhys/Features/SpatialPractice/SpatialPracticeView.swift)|3D进入／恢复→合法摆球／选观察目标→方向、打点、杆速、抬杆→击球→重打、回放、慢放与上一杆详情；可开球|**状态**：缺母球主动作变“放回母球”、错误／存档提示、球库添球；未见抬杆与相机区别带练|按需查方向、打点、杆速、抬杆与观察区别，再回放/慢放；不教固定技术答案。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|

## 3 规划与求解

|场景与源码|当前操作流程|现有引导与缺口|按需帮助路径与业务边界|
|---|---|---|---|
|P01 走位求解 · [SiluTrainerView](../../CuePhys/Features/PositionPlay/Views/SiluTrainerView.swift)|摆球→选目标球／袋→落区、落点或过点→条件完整自动求解→换解／打点杆速微调→击球；可开球|**首次／帮助／状态**：`PlanningInformationOverlay`、动态缺项、菜单操作说明含摆球、约束、方案；普通提示三秒后可写 learned|目标球/袋→落区或落点/过点→自动求解→有效演示；可主动跟做，不额外造求解按钮。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|P02 打一走二想三 · [PlanThreeView](../../CuePhys/Features/PositionPlay/Views/PlanThreeView.swift)|球库选当前球→当前袋→下一球→下一袋→后续球→自动推荐／求解→击球→承接；上一步逐项撤销后续意图，之后可重打|**帮助／状态**：菜单操作说明、缺项点击反馈、方案／异常；信息层空介绍且 setupComplete 固定 true，不能算已有首轮带练|当前球袋→下一球袋→后续球→自动求解→击球承接；仅主动教学连续指引。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|P03 翻袋 求解 · [BankShotView](../../CuePhys/Features/AngleTraining/Views/BankShotView.swift)／[SolverStageChrome](../../CuePhys/Features/AngleTraining/Views/SolverStageChrome.swift)|摆母球／目标球／障碍→选目标袋及自动／指定库数→松手自动求解→换解／微调→击球演示并复位|**帮助／状态**：原理说明含操作长文、障碍与真实物理说明；解数量、可行性反馈|选择目标球袋与库数→观察目标球翻库→演示并复位；无解说明调整条件。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|P04 翻袋 自由 · [同入口与共享壳](../../CuePhys/Features/AngleTraining/Views/SolverStageChrome.swift)|从求解切自由→手动瞄准／打点／杆速→击球保留终局→重打、回放、恢复求解球形→切回求解|**帮助**：原理说明的自由模式段；没有模式切换后逐步提示|自由瞄准/打点/杆速→击球保留终局→重打/回放/恢复求解球形；后果分别说明。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|P05 颗星解球 求解 · [DiamondSystemView](../../CuePhys/Features/AngleTraining/Views/DiamondSystemView.swift)／共享壳|摆母球、目标球、障碍→选自动／库数→松手自动求解→查看母球绕库线路→换解／微调→演示复位|**帮助／状态**：原理说明含碰库、障碍、自由模式；解状态与无解；没有操作带练|摆目标/障碍、选库数→观察母球绕库→演示并复位；不选目标袋。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|P06 颗星解球 自由 · [同共享壳](../../CuePhys/Features/AngleTraining/Views/SolverStageChrome.swift)|切自由→手调方向／打点／杆速→实际击球→重打／回放／恢复球形→切回求解|**帮助**：自由模式文字；缺少相机、方向与当前模式的就地解释|自由调杆击球→重打/回放/返回求解；无袋口步骤。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|

## 4 题目练习

以下页面固定题目球位，不开放教学拖球。2D／3D按同一项目去重，视角能力另外记；扎杆／跳球使用固定空间场景。正式题提示不自动选择、调参或揭示答案；v2不逐题建设体验副本。

|场景与源码|当前操作流程|现有引导与缺口|按需帮助路径与业务边界|
|---|---|---|---|
|Q01 角度练习 · [SceneAimingView](../../CuePhys/Features/AngleTraining/Views/SceneAimingView.swift)|设置／恢复→观察固定球袋→答题键盘输入切角→提交→答案与误差→下一题／总结；可用辅助与视角观察|**规则／状态**：设置练习说明、目标袋、键盘、辅助、答案读数；无统一控件教学|点答题→输入切角→提交→误差与下一题；不教正确角度，无同题重打。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q02 瞄准点练习 · [AimPointSceneTrainingView](../../CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift)|设置／恢复→方向尺选瞄准→独立或辅助提交→评级／薄厚误差→重打或下一题／总结|**规则／状态**：设置练习说明与误差分级、辅助和结果图例；无首次方向尺教学|调方向→独立/辅助作答→提交→看薄厚误差；辅助标记和首答复练分别说明。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q03 准度练习 · [AccuracyPracticeView](../../CuePhys/Features/AccuracyPractice/AccuracyPracticeView.swift)|设置球形与打点轴→指定球袋入题→调方向、杆速及允许的打点轴→击球→进球结果→重打／回放／下一题|**规则／状态**：设置说明、题号／打点／袋口短提示、结果及受限反馈；普通主菜单仅设置／结束等|认题意与指定打点→手动方向/杆速→击球→结果；只读轴不教修改，无独立体验题。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q04 分离角练习 · [SeparationPracticeView](../../CuePhys/Features/SeparationPractice/SeparationPracticeView.swift)|看目标轨迹与首答前中杆参考→调打点／杆速→提交／击球→轨迹评分→重打、示范或下一题|**规则／状态**：设置说明、目标／实际图例、切角／得分、首次参考和结果；无参数与目标线路对应带练|目标轨迹→打点/杆速→击球→轨迹分；首答参考与示范资格保持。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q05 两球走位 轨迹 · [TwoBallPracticeView](../../CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift)|固定第一球与指定袋→选目标路线→调打点／杆速→击球比较轨迹→重打／换路线／下一题|**规则／状态**：模式化设置说明、路线序号、参考／实际图例、结果；未见跨模式引导状态|目标路线→打点/杆速→一杆轨迹比较；换路线不恢复首答参考。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q06 两球走位 自由 · [同宿主](../../CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift)|观察第二球与指定袋→第一杆打点／杆速→打进第一球并留下第二球机会→本杆得分／明细→重打或下一题|**规则／状态**：设置说明、结果／本杆评分明细、原首答参考；自由模式不是无限免费练习|为第二球留下机会→打第一杆→看本杆得分；无需实际打第二杆。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q07 三球走位 · [ThreeBallPracticeView](../../CuePhys/Features/ThreeBallPractice/ThreeBallPracticeView.swift)|首杆为第二球选袋→打点杆速击球→停稳进入第二杆→为黑八选袋→再击球→两杆评分与均分|**规则／状态**：设置说明、球袋角色、1/2杆、缺袋点击提示、结果明细；没有五项完整计划教程|选下一球袋→第一杆→再选下一袋→第二杆与均分；缺袋不提交，不套五项计划。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q08 翻袋练习 · [BankPracticeView](../../CuePhys/Features/BankPractice/BankPracticeView.swift)／[设置](../../CuePhys/Features/BankPractice/BankPracticeSettings.swift)|看目标球指定库序与目标袋→调方向／打点／杆速→击球→成功／失败原因→重打、测量／示范或下一题|**规则／状态**：设置明确全部指定库必经、首答统计；库序颜色、题意详情、失败结果。测量与示范按阶段切换|目标球按指定库序进袋→看实际结果；测量/示范按现行阶段。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q09 解球练习 · [KickPracticeView](../../CuePhys/Features/KickPractice/KickPracticeView.swift)／[设置](../../CuePhys/Features/KickPractice/KickPracticeSettings.swift)|母球按指定库序先碰库再碰目标→碰后完成规则要求→结果→重打、测量／示范／下一题|**规则／状态**：设置说明、彩色库序、直接先碰球时的受限提示、结果；无首轮测量引导|母球先按库序碰库再碰目标→看原因；守卫拒绝不当有效提交。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q10 K球练习 · [KBallPracticeView](../../CuePhys/Features/KBallPractice/KBallPracticeView.swift)／[设置](../../CuePhys/Features/KBallPractice/KBallPracticeSettings.swift)|第一目标进指定袋，母球先碰第一球再K第二球→调打点杆速→出杆→结果／重打／示范／下一题|**规则／状态**：设置说明、观察库次与可选库提示、几何参考、结果；缺任务关系的短解释|第一球进袋且母球K到第二球→看结果；可选库不当必经，初始参考保持。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q11 防守练习 轨迹 · [DefensePracticeView](../../CuePhys/Features/DefensePractice/DefensePracticeView.swift)／[设置](../../CuePhys/Features/DefensePractice/DefensePracticeSettings.swift)|认母球／目标球目标路线→自主方向打点杆速→击球→轨迹分与防守效果→重打、其他线路、示范／下一题|**规则／状态**：设置两条目标线颜色说明、结果两种分数、其他线路与示范入口；无路线图例带练|比较母球/目标球路线→击球→轨迹分及防守效果；不选进球袋。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q12 防守练习 自由 · [同宿主](../../CuePhys/Features/DefensePractice/DefensePracticeView.swift)|无参考轨迹，自定防守→调参击球→按终局对手进攻机会评分→重打／下一题|**规则／状态**：设置明确无参考轨迹，台面结果与原有回看能力；与轨迹模式共宿主|自行防守→击球→看对手进攻机会评分；无目标轨迹，不教拟合。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q13 扎杆练习 · [SpatialQuizView](../../CuePhys/Features/SpatialQuiz/SpatialQuizView.swift) `.masse`／[设置](../../CuePhys/Features/SpatialQuiz/SpatialQuizSettings.swift)|固定三球→方向／打点／杆速／抬杆→形成扎杆弧线绕障→碰目标并完成进球或吃库→结果、重打／示范／下一题|**规则／状态**：设置长说明、失败主因、成功或三杆解锁示范；未见空间控件带练|任务要求→抬杆/打点/方向/杆速→出杆→失败原因或合法示范；不提供答案参数。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|Q14 跳球练习 · [同宿主](../../CuePhys/Features/SpatialQuiz/SpatialQuizView.swift) `.jump`|固定三球→四项输入→越过黑八先碰目标→满足后续完成条件→结果／重打／示范／下一题|**规则／状态**：设置跳球说明、失败原因、示范资格；与扎杆共壳但技术目标不同|越障任务→四项输入→出杆→现有成功判定；抬杆能力可跨页复用。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|

## 5 标准教学球桌与照片校正

|场景与源码|当前操作流程|现有引导与缺口|按需帮助路径与业务边界|
|---|---|---|---|
|T01 角度与瞄准 · [AngleDynamicView](../../CuePhys/Features/AngleTraining/Views/AngleDynamicView.swift)|拖球／选目标袋→实时观察切角、厚度、d/R、横移、偏移→按需开关辅助、切视角|**首次／状态**：2D 首拖提示持续到第一次拖动、选袋／不可行说明；没有击球任务|拖球/选袋→观察切角和其他指标；依当前视角许可，不新增击球。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|T02 分离角图谱 · [SeparationAngleAtlasView](../../CuePhys/Features/AngleTraining/Views/SeparationAngleAtlasView.swift)|摆球／选袋→八档高低杆轨迹对比→切换可见档→调杆速→选择显示库数→观察|**状态／可访问性提示**：可行性、至少保留一档、每档显示／隐藏；无统一首用提示|切换可见档→杆速/库数→对照高低杆；打点只读，至少留一档。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|T03 加塞吃库图谱 · [CushionEnglishAtlasView](../../CuePhys/Features/AngleTraining/Views/CushionEnglishAtlasView.swift)|摆球／选袋→八档左右塞轨迹对比→切可见档→调高低杆和杆速→库数范围观察|**状态／可访问性提示**：与图谱同类，但高低杆可调；左右塞由八档比较|切可见档→调整高低杆/杆速→观察吃库；左右塞由档位表示，不教任意侧塞输入。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|T04 进球容错角 · [PocketToleranceView](../../CuePhys/Features/PocketTolerance/PocketToleranceView.swift)|添加／选择目标球→选袋→移动目标球→看可进方向范围和容错角→切观察视角|**状态**：从球库添加目标球、点击袋口、当前球位无法评估；无多步引导|添加/选择目标球袋→移球→看容错范围；无法评估不代表绝对不能进。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|
|E01 拍照建球形 第4步校正 · [BallExtractionView](../../CuePhys/Features/BallExtraction/Views/BallExtractionView.swift) `confirmStep`|前三步完成→标准2D台面微调→点球改号、增删、撤销／重做→“使用球形”保存模板或跳入分离角与走位／走位求解／打一走二想三|**规则／状态**：常驻步骤头、选中球与改号说明、空桌提示；基础流程已有，无需重做整套|用真实识别结果微调/改号→使用球形选择去向；保存或传递成功才完成。 首次提示见 [逐页合同](FIRST-ENTRY.md)。|

## 6 菜单与模式能力差异

共享能力采用条件接入，具体提示出现前必须核查本页本态。下表与逐页行共同构成能力表，不能用共用类名代替接线。

|页面集合|摆球／球库|方向、杆速、打点|袋口／目标|帮助与主流程差异|
|---|---|---|---|---|
|A01、A06–A08|母球按开球／自由球许可；普通局不任意增删|实际可写控件按模式；播放／结算受限|按玩法、角色与顺序|新帮助进更多；规则、结果和重开确认优先|
|A02、A03自由、A05、A09|可编辑阶段开放；序列、回放、开球范围另判|共用仪表；空间另有抬杆；试打模式有差异|仅有选袋能力时教；A09不选袋|A03保留试打说明；A05另存模板；A09慢放／上一杆|
|A04|模板编辑、工具与试打状态分开|试打态按现有许可，编辑态不强教击球|按当前编辑／试打能力|保存模板、另存、返回摆球与采用当前球形分开|
|P01、P02|摆球／规划可编辑；击球与恢复状态守卫|求解生成方向，打点杆速可微调；不新造方向尺|P01单目标袋＋约束，P02多角色两袋|操作说明已存在，接入同入口；无解／缺项优先|
|P03–P06|目标／障碍编辑；播放禁用|求解与自由不同；只在自由教手动方向|翻袋选袋，颗星不选袋|原理说明保留；新增统一操作入口不重复内容|
|Q01|固定题，禁止摆球|数字键盘作答，无击球杆速打点流程|观察固定目标袋|辅助／提交／结果；无同题重打|
|Q02、Q03|固定题，禁止摆球|Q02方向提交；Q03方向杆速＋允许的打点轴|固定目标袋|独立／辅助、首答／复练、真实击球分别解释|
|Q04–Q07、Q10|固定题|打点杆速，按原自动瞄准；不要求用户手调方向|Q07为下一球选袋，其余按题设|参考、测量／示范及评分按本页合同|
|Q08、Q09、Q11–Q14|固定题|方向杆速打点；空间加抬杆|翻袋固定袋，其他不强造进球袋|库序、无参考模式、示范资格分别处理|
|T01–T04|按教学页权限编辑；3D手势另判|T01／T04无击球仪表；T02杆速＋只读盘，T03可调高低杆|教学目标与袋口按现有能力|菜单操作说明；不把教学读数当成绩|
|E01|2D校正可移球、改号、增删|无击球仪表|无进球袋任务|局部说明与使用球形菜单，不套双侧击球教程|

所有带回放页面区分“玩家上一杆”“内容示范”“题目参考示范”；同名播放符号不代表相同数据。能力去重只能复用相同操作含义，不能越过阶段权限。

### 示范解锁的现行差异

依据 [PracticeDemonstrationProgress](../../CuePhys/Features/SeparationPractice/SeparationQuestionGenerator.swift) 及各题目记录／ViewModel，学习引导只解释以下业务状态，不自行累计或解锁：

|场景|解锁依据|额外前置|
|---|---|---|
|Q04分离角、Q05两球轨迹、Q11防守轨迹|本题一次轨迹分达到75，或完成三次不同的有效玩家击打|结果态、有可回放记录和有效参考；两球自由／防守自由不套用轨迹示范|
|Q08翻袋、Q09解球、Q10 K球|本题成功一次，或完成三次不同的有效玩家击打|结果态与实际可回放守卫均成立|
|Q13扎杆、Q14跳球|本题成功一次，或完成三次不同的有效玩家击打|结果态、当前记录归属、非忙碌及非临时俯视等原有守卫|
|Q01–Q03、Q06、Q07|不从上述规则推导新增示范权限|保持各页现有辅助、重打和回放能力|

同一杆重复回调不能凑满三杆；体验带练的完成记录也不能充当正式题玩家击打记录。将来规则调整时由业务定义驱动文案，不能把本表阈值另抄进引导控制器。

## 7 边界附录

以下已查到，但按最新范围不进入本轮实施和验收。保留它们是为了避免以后把相似球桌重复计数。

|对象|当前入口／行为依据|本轮裁定|
|---|---|---|
|动作详情／训练记录内嵌演示|[DrillDetailView](../../CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift)、[DrillRecordView](../../CuePhys/Features/Training/Views/DrillRecordView.swift) → [DrillSceneView](../../CuePhys/Core/Scene/DrillSceneView.swift)：2D／3D、播放／暂停、球形切换、轻点唤回控件|不新增本轮引导；进入“上手试打”后才转 A03|
|精讲图片／视频|[DrillTutorialView](../../CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift)：放大角标、翻页、捏合／双击、下滑关闭|媒体查看器，不是标准操作球桌|
|图解测验|[GeometricAngleQuizView](../../CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift)、[AimPointTrainingView](../../CuePhys/Features/AngleTraining/Views/AimPointTrainingView.swift)：图解估角／拖假想球、提交、结果|排除；不能与 Q01、Q02合并统计|
|基础阅读和交互图解|瞄准原理、瞄准方法、旋转与加塞、瞄准修正、瞄准点对照表、浅谈凭感觉瞄准；理论 T01–T10、流程与速查|即使可调图形参数也不套本轮标准球桌教程|
|内部批量工具|[BatchDrillStudioCore](../../CuePhys/Features/BatchDrillStudio/BatchDrillStudioCore.swift) → [BatchBallExtractionView](../../CuePhys/Features/BatchDrillStudio/BatchBallExtractionView.swift) → [BatchAuthoringView](../../CuePhys/Features/BatchDrillStudio/BatchAuthoringView.swift)：提取、摆球、求解、录杆、重录、保存|内部工具只登记；新手样例不得写入生产内容|
|退役自由击球|MainTabView `.freePlay` 返回“此练习入口已移除”；[RootView](../../CuePhys/App/RootView.swift)仍有测试直达|不新建引导入口；FreePlay公共壳变更时回归在用业务分支|
|旧 ShotSimulationView|[旧包装](../../CuePhys/Features/AngleTraining/Views/ShotSimulationView.swift)仍用于预览／测试；正式 `.shotSimulation` 已转 Composer|普通用户归 A02，不对旧包装重复设计|
|旧防守求解 SnookerTactics|历史 PAGE-INVENTORY 有记录；当前 AngleRoute／MainTabView 无对应正式路由，当前有防守练习|不按历史文件虚构在用页面；Q11／Q12保留|
|静态卡片与外观|`BTPracticeCover`、`BTDrillCard`、`BTBakedDrillTable`、`BTShareCard`、外观组合预览、图片和视频导出器|没有本轮标准操作任务，排除|

## 8 盘点后的实施注意

- 实施前刷新 [源码身份](SOURCE-AUDIT.json)。工作区有其他进行中的额度、自动保存和相机改动，不可用 HEAD 单独复原当前状态。
- 文案“左右”“顶部”“更多”必须按真实可见锚点校验，个性化操作布局可改变默认位置。翻袋／颗星的旧说明长文与当前菜单名称需在接入时逐项核对。
- 当前规范与部分历史页面卡描述存在演进，例如 P02 的上一步／承接行为；本方案以当前回调和现行条款共同核查，不以旧卡直接覆盖新实现。发现冲突先记录并定位，不擅自改业务来配合教程。
- 每场景的设计完成条件是 FIRST-ENTRY 的首次合同、本行源能力和 CHECKLIST 对应项都有明确映射；运行通过还需要真实触发、后置状态和设备证据。
