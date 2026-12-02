# W1C 开工前源码复核

2026-11-30。W1 r4运行期间只读准备，W1尚未闭合，本文件不表示W1C已开工或实现。需求仍以v79.2和DECISION-CAMERA-AUDIT为准。

## 当前锚点与约束

- `TeachingCameraHost`现有临时2D参考仅含母球、目标、袋口、aim和可见数，并且要求`topDownSelectionChanged`；P05后续角色/袋和Bank障碍位置仍未纳入。新机制应按宿主显式加入，默认其他页面保持现行实现，后续批次再推广。
- `TeachingCameraHost.configureTeachingCamera`已设置手动/过渡回调，不得覆盖而丢掉busy收尾。W1新增rig的`manualCameraControlEpoch`可检查有效手势；**非滚动人称/全桌按钮不增加这个epoch**，必须另外覆盖显式选择。
- 现有`rig.p01ViewSelections`只在成功`selectP01`时发布；`commitP01Target`会增加总revision但不发这个流。因此不能复用总revision作为所有权代次，候选可订阅显式view流并抑制自己提交时的同步回调。需原生验证用户等待中点同一人称也能取消。
- `endTemporaryTopDown()`只关闭独立俯视overlay，主相机没有额外恢复动画；变更判断和新参考应在同一退出调用内交付，避免制造两段回镜。纯查看/完整拖回原输入保持旧pose。
- `AngleTrainingScene`本身非MainActor，若新增MainActor意图状态，不在scene的非隔离默认initializer中创建；可由宿主配置时初始化可选状态。不要新增持久化字段。

## 两个消费者

P05：`assignBall/selectPocket/advanceAndArm`提交角色；`missingSelection`按在桌1/2/3球判定，`currentConstraint()`有默认推荐区域或pot-only。当前目标始终`ball1Key`。临时2D中`solve()`直接拒绝，退出必须续接。`invalidateSolutions()`既用于编辑也用于恢复/重算，不能在该函数每次调用时无条件新建取景意图。`showP01SelectedSolution(preservingObservation:true)`用于后台交付，显式`selectSolution`需分流。拖动开始/结束、增减球、画约束完成/清除、清计划/重开/暂停分别核输入与失效。

Bank：`selectPocket/selectTarget/selectCushions/selectSolution`分别是业务选择；拖动/障碍增减须纳入完整输入，不能只改布尔标记。`invalidateSolve`同样由recompute调用，不能当用户提交。`applySolutions`包括缓存、无解、过滤和后台结果，后台本身不创建意图。`observationAim`在solve未可击时为nil；pending/无解应使用公开母球→当前目标参考，不借旧解/假想翻袋杆向。`stopForDismissal`在结束临时2D前先撤销意图，避免离页触发回镜。

## 待落码时采用的设计边界

- 输入快照包含可编辑在桌球坐标/稳定球key、角色顺序、袋口、约束与模式；排除求解派生杆向、力度/打点/线路显示档位。P05手画draft可用规范化的内存值/编码比较，不能用推荐区域缓存版本或节点地址代替业务输入。
- 提交先比较有效输入；缺项取消旧请求，完整提交可先沿公开参考第三人称；异步可靠解仅补齐同一代请求，手动接管和后续编辑取消旧代。
- 临时2D仅在最终退出时比较完整输入。中间拖动/选项不能关闭overlay，拖回原位/取消/纯查看不新增请求；关闭后才开始该代求解的页面必须续接。
- 成功选人称、全桌、开始普通杆、回放/开球、离页/后台、清计划/重开、正式维度变化均需核取消边界；不能只靠结果回调检查manual布尔值。

本轮其他任务正在修改杆向/线路/启动：r4已冻结保留`cueStrikeDirection`、预测假想球和最新closeup逻辑。真正开工前重新读取这些共享文件，不覆盖以上已存在改动。

## 第二次锚点复核（W1 r5构建期间，仍只读）

- P05当前完整性入口`missingSelection`（895附近）对0个目标返回nil，因此取景完整性额外要求`objectBallCount > 0`。`assignBall`、`advanceAndArm`在失效解后提交；`clearRole`须清旧意图。`showP01SelectedSolution`（1227附近）的preservingObservation用于后台，显式选解另建用户意图。
- Bank `selectCushions`可能同步调用`applySolutions`，登记用户意图必须早于同步解展示；异步与缓存不能走不同所有权。`selectPocket`虽重复点击仍会重算，但重复语义输入不得重复复位。
- `updateP01TargetCue(returnToThirdPerson:true)`内部调用`selectP01`并广播显式选择流，自动意图执行时需要同步抑制自己的取消回调。resolve后常规更新会保留overview；仅此参数不构成完整提交语义。
- P05与Bank的`stopForDismissal`均先设activitySuspended后调用`endTemporaryTopDown`。共享提交可用性必须检查该状态，并在结束临时俯视前失效，防离页提交。
- W0 Bank真实拖动UI在`W4_BallPaletteUITests.swift`，相机读取helper也在该文件；P01宿主基线都在`CameraSurfaceTests.swift`。后续UI若用`-pro.route`需考虑W1 r4已复现的独立启动欢迎层遮挡，优先真实首页导航。

## 状态存放简化候选

可由`TeachingCameraHost`增加默认nil的可选状态合同，两页MainActor VM各自持有内存状态；比把MainActor状态挂入非隔离`AngleTrainingScene`更直接，也减少同期共享scene文件冲突。宿主configure连接现有manual回调和p01ViewSelections，保留busy收尾；页面公开完整输入快照。基线应在实际初始摆球完成后记录，而不是configure时空球桌。尚未落码，最终以实现和原生检查为准。
