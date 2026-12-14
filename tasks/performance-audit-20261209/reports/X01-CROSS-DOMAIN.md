# X01 跨域复核（持续更新）

2026-12-09；主控。全域静态交付已收敛，主要链路已复核并归并至PRIORITIES。没有新增真机测试。

## 每日清台的主要负载链

```mermaid
flowchart TD
  Input[瞄准 / 力度 / 打点输入] --> UI[FreePlayView 与 ViewModel 状态]
  UI --> Immediate[即时几何 / 球杆 / 辅助线]
  UI --> Scheduler[预测去抖 / 单飞 / 连续预览调度]
  Scheduler --> Worker[后台当前杆求解]
  Worker --> Delivery[主线程代际与盘面校验]
  Delivery --> Nodes[轨迹与场景节点更新]
  UI --> HUD[SwiftUI / 打点盘 / 特写布局]
  CameraInput[转镜头 / 缩放 / 人称切换] --> Rig[CameraRig / P01CameraMotion]
  Rig --> SceneView[AngleSceneView 帧调度]
  Immediate --> SceneView
  Nodes --> SceneView
  SceneView --> GPU[SceneKit 材质 / 几何 / GPU提交]
  HUD --> Present[最终屏幕呈现]
  GPU --> Present
```

依据：FreePlayView.sceneContainer:930 起；PositionPlayViewModel.recompute:2396、launchSolveIfIdle:2654 起；AngleSceneView.updateFramePacing:1265 起。该图描述当前源码路径，箭头不是测得的时间占比。

### 需要拆开的五种情况

1. **普通第三人称持续瞄准**：优先核 UI 状态提交、当前杆预测次数、辅助线与材质重复更新、GPU关键路径。不能拿第一人称近库避挡或首次资源加载解释整个稳定操作段。
2. **打开打点盘再拖动**：额外进入 BTSpinPad 可用区路径的同步几何搜索；面板关闭的对照不承担该工作。触边长按重复回调仍存在，但 updateSpin 等值保护拦住部分重复求解，不能写成固定20Hz全量求解。
3. **第一人称近库 pinch**：P01 避挡与 SceneKit 射线是独立候选；普通第三人称不走相同分支。
4. **临时俯视或特写**：区分第二按需视图/克隆树、带revision的截图缓存、特写背景冷生成。不能一概当作只改一个相机矩阵，也不能一概当作每帧双完整场景。
5. **首次进入/重入/离页**：检查模型/反射/首杆同步计算和任务取消；与稳定拖动、长时温升分别测量。

## 主控已亲读的证据与反证

| 项目 | 复核位置 | 结论边界 |
|---|---|---|
| 长按触边重排 | BTHoldRepeatButton.step / scheduleNext | 确认仍排下次Timer，松手/消失可停止；未量化耗时 |
| 同色材质重复写 | ClothAppearance.apply；AngleTrainingScene.applyClothColor；MobileReferenceLighting.applyClothBounce | 确认外层遍历和setValue；不证明每次发生GPU重编译或反射重烘焙 |
| 低能力设备优化回退链 | StaticClothIrradiance.acquire；MobileReferenceLighting.refreshClothLighting | guard/资源/source失败会保留参考路径；A16实际运行分支未核实 |
| 相机与idle保护 | AngleSceneView.updateFramePacing；所有当前AngleSceneView宿主 | 当前宿主显式传contentIsAnimating；离屏停止、idle暂停与热状态策略存在，不能泛称无暂停 |
| 当前杆预测调度 | PositionPlayViewModel.recompute / launchSolveIfIdle | 有去抖、单飞、取消和代际；本入口不枚举全部推荐/翻袋 |
| 同步首杆支路 | DrillSceneView.preparePreviewBoard / prepareOpeningShotView / solvePreviewShot | prediction为空时同步求解，并另有后台求解路径；页层触发由D04B/C继续核 |
| 同步额度/恢复IO | TrainingQuotaLedger.read/used/write；TrainingCheckpointStore.latest；SceneTrainingPersistence | 确认整档读写/逐文件解码；UI触发频率与存量规模由D04/D05继续核 |
| 预热生命周期 | TableResourceCache.warmForEntry / resignActive / purge | 合并、取消与generation保护存在；MainActor同步等待worker阶段的时延需D06核 |

## 合并原则

同一共用机制只列一个主发现，其他域引用；冷启动、持续交互、后台残留不能混成一项。优先级由用户场景相关性、调用频率、影响面及证据决定；单凭代码行数、循环上界或资源磁盘大小不排名。

最终问题排序、51条索引与覆盖缺口已汇入总报告、FINDINGS和PRIORITIES。

### 页面审查中间复核

主控已亲读AimPointSceneTrainingView.aimToward/nudgeAim:226–242→redrawLines/saveDraft:403及AimingQuizViewModel.userInput.didSet/markObservation/saveDraft：确认部分角度/瞄准训练输入同步保存checkpoint；D04A负责最终归并。D04B已核DailyClearanceController保存集中在离散边界，不能把上述结论直接外推每日持续瞄准。

新增PERIODIC-WORK-INVENTORY.csv列出当前主App源码中的周期调度语句，含DEBUG与未接线项，仅作跨域漏项检查，不是同时活动任务数。各域必须核可达性、暂停与持有者，不能把TimelineView/Timer的存在直接认定为高负载。

### 长按边界的页面差异（主控与D04B交叉复核）

BTSpinPad.nudge:540–554在moved=false时仍调用commitSpin；后者526–529会调用onSpinChange。SiluTrainerView:140–142、PlanThreeView:126–128非practice分支把此回调交给adjustCurrentSolution；D04B已核两VM没有输入等值早退。故PERF-D01-001在每日普通VM会被等值保护挡住重复求解，但思路/三球调整页可能继续重复提交预测请求。LatestPredictionScheduler仍有单飞、1/15s和一个pending，不能写成每次Timer必执行一遍完整预测或无界任务堆积。纳入D04B最终发现后归并编号。

### 单杆候选搜索的实际适用性收窄

D04B已沿FreePlayView配置→nudgeFreeAim→currentShotIntent→PositionPlayShotSolver核实：每日手动调方向时会进入freeAim并走simulateFree，通常不进入PERF-D03-002的predictForPositionSolve/近库96候选。进袋模式的力度/打点、选球袋/规划等路径才需该候选验证。优先级应基于这个活动路径划分，不能用最坏近库搜索解释所有普通瞄准。

### X02反证修订已落实

主控亲读FreePlayView:227–228,613、CameraRig:245–270、TwoViewCameraUITests:909–938：默认P01提前返回使旧flags未被解析。D01测试表与D02-003现标为陈旧/可达性不匹配风险，而非当前测试已覆盖旧snapshot。X02另指出residentRenderer字段仅检查弱snapshot renderer，不检查mergedOverlay；因此不能用其false证明没有第二SCNView。当前运行结果仍未知。见[独立复核](X02-REVIEW.md)。

### 全域收尾

D04C/D05已完成，主控补核终态姿态、准度续题、评分DP、空间freeze与恢复、编辑/媒体、全史恢复、同步/档案/迁移/分页字节及Bundle重复读取。后台summary/缓存/取消保护与局部旧路径并存是跨域结论，不以存在某服务推断所有消费者已接入。当前所有582项仅为静态审查；具体热点、当前包身份及量化贡献均待验证。
