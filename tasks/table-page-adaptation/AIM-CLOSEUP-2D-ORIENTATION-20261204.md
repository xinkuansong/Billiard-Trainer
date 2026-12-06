# 2D 瞄准特写随主桌方向（DR-489 r2）

2026-12-04，北京时间。用户提供每日清台现场与红色标注，确认2D特写应旋转至主桌方向；3D当前正常。随后授权修复并要求相关页面共同符合。此要求修订12月2日DR-489对2D的约定，3D沿杆观察规则保留。

## 行为与实现

2D特写是主桌局部的等比例放大：球心灰线、瞄准白线、假想球、接触点、答案线和轨迹共同保留屏幕方向。调整杆向只改变当前瞄准几何，不让固定球位的灰线旋转。灰线仍连接实际两球中心，不强行改成杆向，切球时两线仍可有夹角。

`AimCloseupSnapshot.projected`按实际相机区分：正交俯视使用相机presentation的台面screen-up轴；透视3D继续使用实际出杆方向。两种模式共用正交旋转，保留圆形、距离、2R相切和左右关系。主桌投影继续负责位置、可见性与避让。无有效杆向仍隐藏，答案/灰线/弯曲路线不替代本杆方向。

## 入口核对

|入口|共同接线|验收层级|
|---|---|---|
|每日清台、自由击球及FreePlay派生练习|FreePlayView两处覆层→projected|源码核对；原生每日两球形×三视角通过|
|准度、翻袋、防守、空间答题、教学/规划等既有特写|BTTeachingTablePage→同一覆层|源码核对；准度2D/3D原生通过|
|瞄准点当前输入与提交后对照|AimPointSceneTrainingView→同一覆层|源码核对；所有答案图层纳入坐标测试|
|编排编辑|BatchAuthoringView→同一覆层|源码核对|
|原本无特写的页面/状态|不增加能力|不适用；保持原门控|

五处生产覆层调用均传入scene，无独立遗漏的生产绘制链。无scene的独立图解回退仍沿杆，不影响上述页面。源码覆盖不等同于逐页原生验收。

## TP 局部复核

|条款|判定及依据|
|---|---|
|TP23|按业务调整2D朝向，继承3D、材质、尺寸、显隐、避让|
|TP17/16|继承横竖桌、缩放平移及临时俯视门控；测试真实相机基向量|
|TP22|继承灰线球位语义与题型答案保护；共同变换不新增内容|
|TP27|继承菜单选择、持触、松手及后台规则|
|TP35|继承分层验收；几何、编译、原生、真机分别记录|

## 验证与证据

- 改前原生现场：`output/aim-closeup-live-20261204/2D-瞄准特写现场.png`。安装版本并非当前工作区的已核验构建，身份见同目录capture.json；只用于复现问题。
- 独立源码副本在复制前后核对4846个输入的内容哈希，随后封存；未暂停或覆盖共享工作区其他会话。
- 本轮快照：`output/aim-closeup-2d-fix-20261204/snapshot-r1`，ID `6cf22de187ef583fa69af16756bf3de96a0ed9c2e2a44019e6039a7bbbc9de67`。采集记录：同目录父级source-capture.json。
- 3个改动Swift文件语法解析与定向diff空白检查通过。新增2项宿主回归：72杆向×两种桌向×两种缩放/平移，全部图层与真实SceneKit投影逐点比较；固定球位改杆向不转灰线，2D/3D往返及无效方向。保留既有3D防翻转、左右和相切回归。
- Mac mini受管队列`aim-closeup-2d-r1`已提交：构建、宿主与每日/准度原生用例，完整结果见下文。每日截图延后至持触3.5秒，避开既有自由模式提示。
- 真机、逐页原生覆盖、用户最终观感均未验，不以几何或源码覆盖代替。

静态门禁：定向`git diff --check`及`verify-doc-size`通过。`verify-gate`前序内容、同步、术语检查通过，末项路由签名检查失败；独立列出漂移为`CuePhys/App/RootView.swift`与`CuePhys/Features/PositionPlay/Views/FreePlayView.swift`，均非本轮改动文件。保留`output/aim-closeup-2d-fix-20261204/gates.log`和`gate-route-drift.json`，不更新无关签名掩盖失败。

## 手机已完成结果

队列`aim-closeup-2d-r1`完整构建成功，32/32通过（30宿主＋2原生、零跳过）。新增投影测试实际完成288组杆向/桌向/缩放平移组合；3D原有方向与左右回归通过。8张外部持触原图及每日六张XCTest原图/准度附件已回传，两个2D球形与3D第一/第三人称逐张检查通过，见[原生审查](../ui-reviews/UR-20261204-aim-closeup-2d-orientation.md)。

当前工作区4个涉及文件（含HUD注释）与冻结版本的非注释行完全一致；收尾只补正2D/3D注释，未修改运行逻辑。SHA及逐行比较见`final-source-check.json`。原始xcresult导出截图会更新本地database.sqlite3缓存；已保留导出后副本并从远端重新取回原始数据库，完成全量哈希核验后收尾，不改原测试结论。

同一冻结快照的iPad Pro 11-inch (M4) / iOS26.2任务`aim-closeup-2d-ipad-r1`完整构建成功，4/4通过（3投影宿主＋1准度2D/3D原生、零跳过）。2D竖桌及3D持触原图已打开检查：对应线同向，3D保持沿杆。证据`output/aim-closeup-2d-fix-20261204/ipad-r1/`。

## 收尾

两轮均成功并完成fetch/complete；证据逐文件哈希验证，临时模拟器由生命周期管理器释放回收，远端构建/执行源码和无引用快照已清理。本地保留最终冻结快照、原始证据及独立截图；仅删除本任务4846个输入已被冻结快照完全覆盖且无打开文件的临时私有副本。回执见两轮cleanup-response.json及private-retirement-check.json。未提交或推送，未安装真机；其他会话改动保留。

## 用户追问后的逐页展开核对（2026-12-04）

用户提醒还有更多页面。此前“五处”是覆层挂载位置，不是五个产品页面；不能把接入BTTeachingTablePage等同于该页确实有特写。重新从全部挂载点反向追到实际页面，并核对快照是否真的传入、assessment门控和显式禁用。

|实际页面/入口|源码链|本轮方向修复|
|---|---|---|
|每日清台、自由击球|FreePlayView两布局|已覆盖|
|分离角与走位（模拟入口）|ShotSimulationView→FreePlayView|已覆盖|
|自由摆球/编排入口（现标题同为分离角与走位）|PositionPlayComposerView→FreePlayView|已覆盖|
|动作库详情试打|DrillDetailView→PositionPlayComposerView(sourceDrill:)→FreePlayView|已覆盖|
|蛇彩练习|SnakePracticeView→FreePlayView(snakeConfiguration:)|已覆盖|
|多球练习2D/3D|MultiBallPracticeView→FreePlayView(multiBallConfiguration:)|已覆盖|
|自定义球形练习、自定义球形编辑|CustomFormationTableView→FreePlayView(editorModel:)|已覆盖|
|球形提取后的走位/编排入口|BallExtractionView→PositionPlayComposerView或SiluTrainerView|进入上述对应页后已覆盖；提取图片的角点放大镜不是瞄准特写|
|走位求解|SiluTrainerView.controls.closeupSnapshot→BTTeachingTablePage|已覆盖现有特写门控内的状态|
|翻袋工具/自由模式|BankShotView→SolverStageChrome→BTTeachingTablePage，传入vm.closeupSnapshot|已覆盖|
|翻袋练习2D/3D|BankPracticeView，allowsAssessmentAimCloseup=true且传入快照→BTTeachingTablePage|已覆盖|
|防守练习2D/3D|DefensePracticeView，同上|已覆盖|
|准度练习2D/3D|AccuracyPracticeView，同上|已覆盖，已做手机/iPad原生验证|
|瞄准点练习2D/3D，含提交后对照|AimPointSceneTrainingView→共享覆层|已覆盖|
|扎杆练习、跳球练习|SpatialQuizView传入当前瞄准快照并允许assessment特写→BTTeachingTablePage|已覆盖其现有3D模式，继续沿杆|
|批量动作/序列编排编辑|BatchAuthoringView→共享覆层|已覆盖|

以下页面已核查，但当前没有这类实时瞄准特写，不能算成“本轮已改好特写”的页面：

- 两球练习（自由/轨迹）、三球练习、分离角练习、K球练习、解球练习：各自controls是assessmentMode，未开启allowsAssessmentAimCloseup，未传closeupSnapshot。
- 打一走二想三、扎杆与跳球自由工具：明确showsAimCloseupSetting=false，未传特写快照。
- 颗星解球：SolverStageChrome明确不传快照且隐藏开关，ViewModel亦重置特写门控。
- 角度与瞄准、分离角图谱、加塞吃库图谱、进球容错角等教学图解没有传入这类实时快照；角度答题页没有独立的BTAimCloseupOverlay/HUD消费。
- 瞄准点对照表的内嵌BTTableFigure几何图、图片提取角点放大镜、详情图片缩放不是此次主桌圆形瞄准特写，不强行套用其观看规则。

全仓搜索`BTAimCloseupOverlay`/`BTAimCloseupHUD`及closeup/loupe/特写后，未发现遗漏的独立实时瞄准特写绘制链。以上是当前源码逐页接线核对；仍只有执行记录列明的每日/准度做了本轮原生界面实测，不扩大验收口径。本次补充未再修改生产代码。
