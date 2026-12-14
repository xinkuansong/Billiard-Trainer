# iPadOS 17 原版 r8 两项失败：只读诊断

日期：2026-12-09；审阅者：D05（当前会话模型）。范围只含现有本地证据、源码与最小后续建议；没有修改生产、测试、快照，没有构建、设备操作或远程操作。

**结论：两个原版失败均保留。D1 在发送展开点击之前失败；V79 的按钮确已露出，但现有证据尚不能区分动作未收到、播放守卫返回和同步求解未结束。不能把二者直接归因本轮性能改动，也不能按测试夹具问题直接放行。**

## 证据身份及实际覆盖

- 原件：`output/performance-wave1-20261209/ipad17-before-r8-evidence/evidence/tests.xcresult`；只从 `ipad17-before-r8-review/readable.xcresult` 读取详细结果/activities。
- 终态：iPad mini 6、iOS Simulator 17.0 / 21A328、arm64；2 执行、0 通过、2 失败、0 跳过。D1 17.452 秒；V79 32.181 秒。不是性能采样结果。
- 实读附件：`ipad17-before-r8-attachments/manifest.json`；两段录屏完整时间范围以 2 fps 分镜查看，并对关键状态、两张原 PNG、两段**实际末帧**逐图打开；读取触摸事件归档、完整点击前 AX 和全部等待阶段的 step AX。原视频各 799 / 913 帧；没有声称逐张检查全部视频帧。
- 抽帧只写 `/tmp/ipad17-before-r8-diagnosis`，未改变附件。复核 `original-preservation-before.json` 的原 xcresult 1,375 项 SHA：0 不符。
- 当前所读的 V54 测试、TrainingHelpView、DrillDetailView、DrillSceneView、launchClean helper 均与 r8 `snapshot-manifest.json` 的文件 SHA 一致（见末表）。

## D1：展开控件存在，但测试在点击前停止

方法：`V54ScheduleUITests.testD1PlanListAndTrainingGoalThroughCurrentNavigation()`，失败行 59。

1. activities 显示「更多」与「使用帮助」已点击；帮助导航栏、包含精确问题标题的 Cell、该 Cell 内的 `collapsed` Button 均存在。随后 `XCTAssertTrue(disclosure.isHittable)` 失败，**未发送展开点击**，更没有执行「浏览训练计划」或后面的计划/目标断言。
2. 录屏 `5ACF29C6-4871-4280-9449-297F9770DBF1.mp4` 的实际末帧 n=798、PTS=13.976667 秒，帮助页面已经归位，首行文字与右侧箭头完整可见。2 fps 最后采样帧 PTS≈13.5 秒仍在右移转场中，**不能以该粗抽帧冒充视频末帧，不能判导航一直卡住**。
3. 导出清单没有失败时的完整 D1 AX/PNG，故不知道当时 `collapsed` 的 frame、activation point 或可点性失败的具体原因。视频显示可见，不等于 AX 子元素可点。测试只等待存在，然后立即断言可点；此处缺少有界可交互等待与失败几何。
4. `TrainingHelpView.swift:6–13,51–62` 是原生 List / DisclosureGroup，标题由 HStack + Text 构成，没有业务禁用、异步加载或定制手势。该层不能证明「点击文字一定展开」，也不能凭源码证明 iOS 17 的 `collapsed` AX 可点性正确。

**最小测试修订建议（尚未实施）：**保留精确标题限定 Cell，增加唯一性断言；对该 Cell 的实际展开控件做有界 `exists && enabled && hittable` 等待，并采集 Cell / Text / collapsed 各自 frame、窗口 frame 和完整 AX/PNG。可点后只点击一次，仍必须等到「浏览训练计划」出现并可点，再保留所有原计划卡、统计和目标断言。若 collapsed 始终不可点，应先以新 AX 的真实 Cell/标题几何确定同一 DisclosureGroup 的可见点击位置及语义，再做一次受控点击；不直接删掉可点性断言、不对任意同名行取 firstMatch、不猜屏幕坐标。若新证据证明原生展开本身不响应，则保留原版产品问题。

## V79：遮挡已排除，播放入口尚缺动作级证据

方法：`V54ScheduleUITests.testV79HistorySourceOpensActualLibraryPlayback()`，失败行 876。

| 已证实事项 | 原始证据 |
|---|---|
| 历史来源成功进入「半台直线球」动作详情；原历史 sheet 已退出 | source PNG `3964294B-AE24-44E0-A26B-B3F7AE5D1DCE.png`、录屏 `EBCE2801-C80D-41F8-95A2-3AF16D532478.mp4`、activities |
| 一次 slow swipe 后按钮完整显示，未被底栏遮挡 | 原 PNG `9DC09F00-6A61-4258-B084-D14AB927AE7D.png`；AX `D9B45BD8-1808-430E-8651-B4F9C380BAF1.txt`：window=(0,0,1133,744)，play=(20,171,44,44)，footer top=660 |
| 按钮 enabled=true，label=回放；几何守卫通过 | 点击前 snapshot `D6CBA081-6BBC-4E70-BFC2-F7B72B5F8B01`，元素 ID 340；未从未公开数字属性推断 activation point |
| 已合成一次 0.05 秒触摸；不能据此确认 Button action 收到 | event `FE7DE1FA-047D-43B0-A34F-2570F7BF6CC7`：物理轴 (193,1091)，与横屏逻辑中心 (42,193) 的映射 (y,1133−x) 一致。不是看到坐标交换就能判错 |
| 点击后未出现「加入训练」，8 秒等待中 step 一直为第1/5杆、等待回放 | activities、8 份后续 step txt；最后 `17BFE7D4-9B33-4774-8374-12C8EAF2897B.txt` 与 snapshot `86DA8170-56F7-4D31-A75D-30BF7C42D013` |

此轮已区别于旧 AddTraining 遮挡失败。录屏实际最后 n=912 / PTS=24.705 秒仍有播放三角和静态预告线；但视频时长与测试/附件时钟不能无条件等同，末帧不能冒充完整 8 秒窗口的连续视觉证据。该窗口的持续状态来自 AX 轮询；90 秒「播放结束」断言因前一个断言失败而未执行。

源码的约束和仍有的解释空间：

- `DrillDetailView.swift:69–125,196–203`：普通 ScrollView / VStack，底栏位于外层 ZStack；本轮所见按钮上方没有已证实的弹层。
- `DrillSceneView.swift:944–983`：透明台面手势只唤出控件；播放 Button 调用 togglePlayback，zIndex=1。Button 外框 44，图标背景 28；本次点击在二者中心。静态层级不能证明运行时手势实际交付。
- `togglePlayback:271–285` 的 idle 分支进入 `play:355–374`，守卫是 `!isPlaying && cueBallNode != nil`。通过后会设置 playbackState 并进入 runStep；**不能仅凭静帧中有球，断言点击当时守卫一定通过**。
- `runStep:377–393 → solveStep:417–455` 中 `SequenceReplayResolver.solve` 在第431行同步执行，随后第445行才写 transitioning。同步执行不等于 8 秒内完成；动作可能已经收到，而主线程求解/旧 AX 值仍未交付。若求解失败，也有 stopUnavailableShot/message 分支。现有材料不足以在「未送达 / 守卫 / 求解 / 生命周期重建」间定案，不能用“同步所以一定已推进”排除慢求解。

**最小下一轮诊断建议：先单原版、同设备/同夹具做一次受控任务副本，避免直接重跑整个验收轮。**

1. 测试保留当前无遮挡、无加入训练、8 秒离开等待、90 秒结束与最终回放 label 断言；点击前记录稳定 play/viewport/footer/window 几何。可将本次唯一输入改为原生 `play.tap()` 作受控输入方式，但需保留其生成事件和自动滚动记录；这只是待验证方案，不是已证实修复，失败后不盲目补点。
2. 同一任务副本的最小有界标量事件包括：Button action；toggle 入口及 state；play 守卫的 isPlaying/cuePresent；runStep 的 index/count；solve begin/end、是否返回及可行性；controller 身份及必要的出现/消失/模式切换事件。统一单调时钟、序号，固定小容量，不采图片/遍历场景，不改正式源、控制流或资源。事件必须能在主线程忙时通过任务产物回收；仅在 MainActor 事后生成的 AX JSON 不足以捕捉同步 solve begin 后无 end 的窗口。
3. 测试先保存 8 秒等待结果，在原失败断言执行前显式附上完整 AX、play/step/message 状态和 PNG；随后原样 assert，不能为了取证把失败改成通过。按事件区分：无 Button→输入/命中；有 Button 无有效 guard→模型/生命周期；solve begin 无及时 end→同步工作；有 end/phase 而 AX/画面仍旧→状态发布或呈现。若这些证据仍不足才提出下一步，不先改产品。

## 共同边界与后续

- `/tmp/g4-native-ui-20261209/overlays/G4NativeContinuousUITests.swift:202–208` 仍用 any+首匹配帮助标题；`:298–306` 只等 play 就直接坐标点，尚无本轮无遮挡保护。它们存在同类前置风险，应在正式 Native 流程开跑前另行审阅，**本次未编辑**。
- r8 两个失败原样保留；主控通知候选 r9 已在 queued 状态取消、执行数为0，不能计候选通过或失败。D4 的22逻辑+2UI仍需新的冻结快照完整复验。
- 应用规则：57-ui-reviewer 的实际原图、55-test-engineer 的 FL-041/FL-059/FL-283（可见、可点、真实后置状态分别证明）；局部相关 TP23/TP29/TP35，不扩大设备或画质矩阵。

## 源码身份

以下当前文件 SHA 均逐项与 r8 snapshot-manifest 相等；行号以该内容为准。

| 文件 | SHA-256 |
|---|---|
| `CuePhysUITests/V54ScheduleUITests.swift` | `03723cb6bc6fe398af5a6d07b28281c04b42bc0f26412912eee71f1dd4f5a398` |
| `CuePhys/Features/Training/Views/Utilities/TrainingHelpView.swift` | `6d037e241dc2699748cb7902e87580637c07eaf98adc8cec1a305d80ae6fbd81` |
| `CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift` | `d0ea14ad4aab0e8df9ffb92746047bd8f54fd4188a4ba70e9fac2f4e21c0ce09` |
| `CuePhys/Core/Scene/DrillSceneView.swift` | `d3510b3b4a1e5dfb997bb491d6632befdb56588f40c93f8acab7118178bab2d8` |
| `CuePhysUITests/Helpers/XCUIApplication+Extensions.swift` | `a49f0a82dce3062f6dce07daca80bf1b9c8bab05654327e47ce1ab4a957c32c7` |
