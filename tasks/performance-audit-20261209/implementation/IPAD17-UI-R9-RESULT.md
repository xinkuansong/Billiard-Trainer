# iPad17 原版 r9：两个 UI 失败的实际证据

2026-12-09。只读本地归档诊断；没有修改生产、测试、旧快照，没有构建、远程或设备操作。**实际 2 Failed / 0 Passed / 0 Skipped；两个 Pad 消费者仍未验收。**

## 归档、身份与原件保护

- 作业：`perf-wave1-pad17-ui-diagnostic-before-20261209-r9`；snapshot `37ce3ca9bbcd83c0e68b04d61b9a1981520e7aea240c80fe91f4441aebab0d06`。原生产 c9a 基线加本任务诊断，非性能候选。
- 设备：iPad mini (6th generation)，iOS Simulator 17.0 / 21A328，arm64，实际窗口 `(0,0,1133,744)` 横屏。
- 首先确认 `fetch-verification.json verified=true`，逐项复算 `evidence-sha256.json` 的 **1,422** 个文件，全部匹配。完整复制 `tests.xcresult` 至新 `review/readable.xcresult` 后，仅 chmod 副本；从副本串行导出 summary、tests、两方法 details/activities、全部 50 个附件。
- 导出前后复算原证据包 **1,428** 个文件：文件集合、SHA、mode、executable 位均未变。证据分别在新 review 的 `original-before.json` / `original-after-verification.json`。未原地转换 xcresult。
- 下文目录前缀均为 `output/performance-wave1-20261209/`：原件 `pad17-ui-diagnostic-before-r9-evidence/`，副本/分析 `pad17-ui-diagnostic-before-r9-review/`，导出 `pad17-ui-diagnostic-before-r9-attachments/`。`source-anchors.json` 保存实际读取源码行、SHA，并逐项与运行 snapshot manifest 匹配；不是以当前文件名冒充冻结源码。

## D1：测试在激活前，误把小箭头作为必需可点目标

`V54ScheduleUITests/testD1PlanListAndTrainingGoalThroughCurrentNavigation()`：24.033718 秒，失败于冻结测试 **74 行**，`The exact disclosure must be hittable with settled geometry`。没有执行问题行点击，也没有进入计划列表或训练目标；后续次数、顺序、1/4 等断言全部保留，但本次未到达。

原 AX 的同题唯一 Cell、标题、箭头：

|元素|frame（pt）|enabled / hittable|实际证据|
|---|---|---|---|
|唯一题目 Cell|`(16,117.5,1101,44)`|true / true|3 次附件一致|
|同 Cell 的 `怎样安排今天的训练？` StaticText|`(16,117.5,1101,44)`|true / true|失败前显式附件|
|同 Cell 的唯一 `collapsed` Button|`(1090.5,133,10.5,13.5)`|true / **false**|候选与超时附件一致|

3 张原始 PNG 已逐张打开：`ABE507F5…`（row）、`4A735DE0…`（disclosure）、`290E5B66…`（ready 超时）。帮助页完整可见，问题标题与箭头均未被遮挡。row 的三个记录 uptime 为 4521661.837689、4521663.312209459、4521668.903273125；frame 相同。这里能证明采样位置稳定，**不能说现有 stable helper 已通过**：它先检查箭头 hittable，因而超时。

冻结 `TrainingHelpView.swift:6–13,51–62` 是原生 List/DisclosureGroup，label 为 HStack/Text，无业务禁用或自定义展开手势。因此最小测试候选是：仍限定精确唯一题目 Cell，限定其中唯一同文 StaticText，对该标题保留 enabled、hittable、完整入窗、稳定 frame 等待，**仅一次标题 native `tap()`**；再用原来的“浏览训练计划”出现且可点断言确认实际展开，保留全部列表/目标/返回断言。无需强行让 10.5×13.5 的小箭头 AX 子元素成为操作前提，也不直接降低 hittable 门槛或猜坐标。**标题点击能否实际展开尚未运行，不能预报通过。**

## V79：输入生成正确，但尚无按钮 action/业务拒绝/求解的证据

`V54ScheduleUITests/testV79HistorySourceOpensActualLibraryPlayback()`：36.093019 秒，失败于冻结测试 **903 行**。真实历史入口已到 `drill_c001`“半台直线球”详情；history sheet 已消失。完成一次慢滚动、无遮挡/稳定几何守卫后，执行 **一次 native `play.tap()`**；8 秒后仍 `第 1/5 杆 / 等待回放`。90 秒结束等待和最终“回放”label 原断言保留，但本次没有到达。

|证据|实际值与含义|
|---|---|
|tap 前 AX `4AA2DE11…`|play `(20,171,44,44)`，enabled/hittable 均 true；viewport `(8,-408.5,1117,635.5)`；两个固定底栏按钮 top=660|
|tap 前原 PNG `C88B286A…`、`C78CFC65…`|图标位于可见左下袋附近，完整可见，底栏远在下方；不是旧的“加入训练”遮挡情形|
|系统合成附件 `BF6A065C…`|目标 PID 53390，tap down/up 为 `(193,1091)`，间隔 0.05s；归档 window size 1133×744。对应横屏逻辑 `(1133−1091,193)=(42,193)`，恰为实际按钮 frame 中心，与图像图标中心一致|
|activities/tests.log|t=26.81s `Tap drillPlayButton`，26.83s 检查中断元素，26.85s 合成，27.14s 返回 idle；未出现“加入训练”页。不能把系统完成合成当作 Button action 已执行|
|8 秒结果 AX `9510E9CD…` / PNG `AFB24CB5…`|play frame/label/hittable 不变；step 值为等待回放；无 playbackMessage。截图同一详情状态，未见弹层或错误提示|

**nonce 已与原件绑定**：测试附件 `12BE045E…` 为 `6edac631-b74b-44e6-8b61-c210d3b064b9`；收取 receipt 对应同名 JSONL，SHA `0253f6e345749319659e2fdf7891d924fd8ea69bc1518d0de78c954df6fb99f5`，1,119 bytes，5 条、未达到 128 条上限。全部来自 controller `d8e822f5-6813-448a-854f-8b25180ac96b`：

|sequence|event|uptime|
|---|---|---|
|1|controller.init|4521685.500793084|
|2|view.appear（didAppear=false）|4521685.554556792|
|3|camera.request（topDown2D→topDown2D）|4521685.556147292|
|4|setup.enter（drill_c001，didSetup=false）|4521685.5561827915|
|5|setup.accepted|4521685.556199125|

这里 `setup.accepted` 位于 setup 守卫之后，不是 setup 完成计时。捕获前缀**没有** `button.action`（本探针真实事件名）、`toggle.enter`、`play.guard`、`runStep.enter`、`solve.begin/end`，也没有第二 controller/init 或 disappear。因此本轮不支持“播放被业务 guard 拒绝”“求解阻塞了 8 秒”“controller 重建导致重置”。日志是有界捕获前缀，不能把缺事件夸大成从系统触摸到所有内部层的完整追踪；但这组证据明确要求下一步先查输入交付，不应继续增加 solver 等待或更换点击坐标。

冻结代码：`DrillSceneView.swift:1014–1027` 存在 2D `Color.clear` 控制面 tap→`revealPlaybackControls`；其上 Button `1029–1060` 位于 zIndex(1)，label 28pt、外框44pt，先记录 action 再 toggle。`BTPressableStyle` 只有 label 的按压缩放/动画。`AngleSceneView` 仍有 UIKit tap recognizer；2D 当前 interactionMode=.none，`handleTap(at:)` 在回调前可能返回，故只补 `onTableTapped` 业务 closure 日志也不能覆盖其所有命中。**这些层是待定位边界，并非已经证明透明控制面截走输入。**未发现可据此删除原断言或直接修生产的依据。

## 最小下一步（仅方案，尚未实施）

- **D1**：上面的精确同题标题一次 native tap。保留现有 helper 的可点/稳定条件，失败前 AX/PNG、浏览计划和全部后置业务断言；不以存在性替代可点性。
- **V79**：保持当前一次 native tap、原 8 秒结果附件、90 秒和最终 label，不改坐标、不长按、不补点、不循环试错。仅在下一隔离任务副本加被动触摸记录：在**实际所属 UIWindow** 安装一个公开 `UIGestureRecognizer`，其 delegate `shouldReceive touch` 同步复制有界标量后 **return false**，不参与识别，并显式设 `cancelsTouchesInView=false`、`delaysTouchesBegan=false`、`delaysTouchesEnded=false`，不 swizzle、不安装全局钩子。记录 `touch.location(in: window)`、`touch.view` 类型及有限层祖先类型、window bounds、windowScene.interfaceOrientation、window/controller 身份与现有 nonce/单调时钟；不扫描整棵视图、不记录每帧。仅两个任务启动参数和合法 nonce 都匹配才安装；离开该窗口即拆除，无参数绝不安装。允许检查父链的长度/单字段字节上限，不能放任突破现有 128 事件/2,048 bytes 限制。
- 同时只给**既有** `Color.clear.onTapGesture` 调用 `revealPlaybackControls` 前加有界事件，不新增 gesture 或改变原回调顺序。维持现有 action/toggle/guard/solve 事件。这样可区分：window 是否收到中心触摸、实际 touch.view/祖先是否在该按钮宿主、透明台面 callback 是否执行、按钮 action 是否进入。输入到了正确窗口而未到 action、或仅台面回调执行，仍需根据实际日志定位，不能预判拦截者。被动诊断应由主控再次审查原业务语句 reverse、安装/拆除边界和未知窗口不安装条件。
- 同步文件写入本身会扰动时序；下一轮仍是功能输入诊断，**不是性能采样或最终画质验收**。若被动记录未收到事件，先报告窗口/安装身份覆盖不足，不据缺日志直接断言系统丢失了触摸。

## 原图、录屏与范围

全部 **7 张**原 PNG 已逐张实际打开；索引 `review/original-image-review.json` 保存附件名、selector、SHA。D1 3 张帮助页，V79 1 张历史来源、2 张 tap 前、1 张 8 秒结果。未用文件名或 AX 代替图像判断。

两段原录屏已做有界抽帧浏览和原尺寸末帧核查：D1 800 帧，末帧 PTS13.983333；V79 907 帧，末帧 PTS24.005000。D1 最后画面为稳定帮助页；V79 最后画面为滚动后的同一详情与可见播放图标。编码长度分别13.99/24.058333秒，短于测试方法24.033718/36.093019秒；**不能假定视频 PTS 等于 XCTest wall time，也不能以最后图像外推 8 秒连续画面或证明触摸高亮/按钮 press 已发生**。最终等待状态由显式失败前 PNG/AX 和 activities 证明。派生帧仅旋转至横屏，原片未改；metadata/索引在 review 中。

本轮适用入口、窗口/可见/命中分离、内嵌播放与宿主手势、TP35 真实交互证据要求；未开展球桌外观修改或全面 TP 验收。D1 标题操作待测；V79 action 交付未决；原版和候选 Pad 完整强断言仍待后续冻结验证。G4 native 的同类帮助/播放 helper 只能据本报告审查风险，不在此自动改写。
