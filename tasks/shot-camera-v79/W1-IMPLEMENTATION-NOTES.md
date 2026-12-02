# W1 实施前源码复核（2026-11-30）

这是W0排队期间的源码设计记录，不是W1开工或验收完成；W0实际结果仍是前置。

## 事件与实际时钟

- `ShotPrediction.hasFinalTableState`仅settled。新计划按接受的完整prediction提取目标集合、触发原因与模拟时刻；不重新求解。
- 指定目标用真实物理ID；自由杆从cue真实首碰集合取对象。同刻容差复用`SpatialQuizJudgement.contactTimeGroup`（1e-6），并检查Float事件量化的ULP；不取任意界面高亮。
- 最终进袋优先于首库；无袋无库则逐球最终stationary。相同时刻取最后提交状态，找到最后一次非stationary后的终态；完整结果且无有效目标则杆末。
- `TrajectoryPlayback.action`有普通、collection与railResidency三条路径。事件通知须在对应球的位置／捕获状态写完后，携带真实模拟时间；不能只在普通分支接线。多目标必须等相关节点都应用到阈值，不能凭母球回调推断目标已进袋。
- 当前取消写入锁`FrameWrites`要保留；回调不能在渲染锁内同步等待主线程。主线程消费前再次核本杆身份与是否已取消。

## 两个试点消费者

- 分离角与走位：`PositionPlayViewModel.play → launchBalls → finishStrike`。现有daily路径把相机动作挂到cue的wait，并以全局revision或manual阻止；free分支错误地取任意首个object capture。新机制替代这条普通杆路径，下一杆推荐和连续序列仍是独立业务。`strokeGeneration`变更使旧请求失效；杆末先消费，再结算和下一杆。
- 两球：`commitAndPlay → play → completedPlayback`；保存成功前不能出杆／切镜。target是`ShotInput.targetBallName`，第二球`TwoBallQuestionPreparer.secondBallName`不得冒充。trajectoryOnly没有真实滚动，走结果交付边界；replaying／demonstration保留旧合同。`generation`、phase、invalidate和suspend均要核旧回调隔离。

## 相机所有权

- `beginP01RollingShot`已有本杆冻结cue／aim，可沿用；`selectP01RollingView`是当前滚动期按钮路径。自动起身需独立入口，不以当前已滚走cue做匹配。
- `p01Manual`与`twoViewRequestRevision`不能直接作为接管代次：前者含出杆前捏合，后者会被内部选球／布局改变。需要真实用户输入代次；有效拖动／捏合、显式人称／全桌／临时观察增加代次，自动取景和纯重绘不增加。
- 进入本杆时保留用户构图，冻结接管代次。只有此后的有效用户接管使待切镜失效。旧事件、暂停、离页、重打不能补发。
- 自动起身沿用当前P01转场与默认第三人称，不新增FOV、眼高或固定延迟。完成时需避免与合法下一杆推荐双重切镜。

## 待原生证据决定的事项

r4已确认真实停稳、多库进袋及空间材料输出；工具采样确实在目标首次碰撞之前（目标位移0，首碰计划0.17549743s），相机已提前thirdPerson。P05俯视内选齐路径通过，不作为已复现缺陷。r5真实慢求解／无解结果仍待交付。测试前置失败须修夹具，不能当作产品缺陷复现。

## 计算与冻结边界复核

- 两球`strike`已有`Task.detached`，可与`TwoBallShot`一起返回内存中的相机计划，按同一generation交付；保存重试保留同一计划，成功后才启动消费，invalidate清空。普通`play`不应在主线程重新扫描整份逐帧记录。
- 共享桌正常预测在`predictQueue`完成，计划应随同一`SolvedShot`交付；live preview、撤销恢复、其他来源的解须核其身份，不允许nil计划悄悄把所有普通R03降级为杆末。纯值规则测试与正式宿主试点分开验收。
- 空间`SpatialPracticeRecord.freeze`采样包含真实事件／解析段端点，但显示samples没有速度或运动状态；相机事实必须在freeze前取自recorder。`EventDrivenEngine`在真实局部静止判定后提交stationary并recordSnapshot，局部运动的可靠终止应结合解析段／handoff；不能从freeze在整杆末补写的显示stationary反推目标早停。
- `TrajectoryRecorder.recordFrame`保留同刻多个提交。纯值提取必须同刻last-wins，且最后有效运动后全部终态才是最终静止；再次被撞动的反例纳入W1规则测试。

## 试点接线候选（尚未落码）

- 用可选显式计划扩展`beginP01RollingShot`／`beginTeachingRollingCamera`，默认nil保持未接入页面、回放与开球的现行行为；正式P01试点替换旧每日wait切镜，legacy既有分支先独立保留。
- 每杆播放gate保存唯一身份、起始人称、冻结参考、接管代次与一次消费状态。渲染回调只更新对应球已应用的模拟时刻；全部相关目标越过阈值才异步交主线程，主线程再次核身份／接管／人称。`endP01RollingShot`销毁gate，杆末补消费先于销毁。
- `TrajectoryPlayback.action`增加可选时间回调，普通、collection、railResidency三条路径在位置或捕获状态应用后通知。legacy淡出首次捕获不能因early return漏通知；取消后排队回调不能重激活旧杆。
- 现有P01拖动／捏合分支无条件置manual，包括零值／非法输入。新接管代次必须只记录有效输入；显式滚动期人称／全桌选择也记录，自动起身走独立入口。不要直接把全局revision当接管代次。
- 共享桌UI试点可复用`CameraV67PilotUITests.launchFormal`，它实际经走位Tab进入“分离角与走位”，并核横屏稳定后切3D。其`capture`默认断言球不动，击球测试必须另用已存在的只读`v79CameraState`和业务探针，不能复用错误前提。
- 两球原生`testV79FirstPersonOrdinaryShotReturnsThirdPerson`已是正式入口失败基线；新增同事件前后与接管宿主断言，轨迹-only结果交付、保存重试和回放负向另外验证。

后台计划传递的最小候选：`ShotPrediction`增加只在内存中的可选相机计划；共享桌的`PositionPlayShotSolver.solve`两个完整结果出口在其现有worker上生成，自由杆用真实首碰、袋口杆用object，撤销／回放上下文仍携带同一prediction。两球worker以`(shot, plan)`返回，VM保存同代pending计划直到成功提交。不要在`ShotPredictor`每个搜索候选或每次播放帧里扫描记录。还须核非正常预测来源（bank alternative／archive／sequence）的普通播放可达性，不能用无计划兜底掩盖真正普通入口。
