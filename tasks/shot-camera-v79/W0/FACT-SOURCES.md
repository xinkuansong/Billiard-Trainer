# W0 相机事件事实来源复核

2026-11-30，按r2快照源码核实。此项是源码证据，不代替真实物理夹具执行。

|事项|现有真实来源|消费约束与尚待验证|
|---|---|---|
|完整性|`ShotPrediction.hasFinalTableState`仅`termination == .settled`|搜索`interestResolved`不能据此判最终不进袋。|
|进袋|`ShotPrediction.events`和`TrajectoryRecorder.confirmedCaptures`|按本杆目标物理ID取事件；视觉收球尾段不是进袋判定时间。|
|平面首库|`ShotEvent.ballCushion`的球ID、time和cushionIndex|先确认本杆目标已被击中，排除母球先库；最终进袋分支优先。|
|最终停稳|`EventDrivenEngine.recordSnapshot`逐球记录`BallFrame.state`；同刻可有多个提交|需要同刻最后提交状态与最后有效运动后的终态。`stateAt`取首个time>=查询的帧，同刻取首帧，不能直接用于最终停稳判断。初始stationary和中途暂静不合格。仍待真实目标先停／再次受撞夹具证明可测。|
|空间静态接触|`TrajectoryRecorder.localStaticContacts`、`localInterval(...incoming:true)`、表面资产角色|复用`SpatialQuizPhysics.facts`的材料、有效来向和来源去重口径；不能只把近似ballCushion事件一律当有效库。|
|空间材料|资产cushion→胶边；clothBed→台呢；leather→liner；外部面→exterior|台呢着地、袋内衬、室外接触不触发目标首库。空间free须提取按真实球ID的内存事实，不套答题固定三角色映射。|
|空间平面回交|facts对未被localStaticContacts消费的平面事件核真实冲量来源|现有contactSounds条目在此充当引擎已施加冲量的附加事实，并非听到声音才切镜；相机不使用音效播放回调。|
|空间冻结|worker在Record.freeze之前有完整prediction与recorder|随本次shot身份传内存摘要；不改历史schema，不绕过保存成功门禁。|

源码锚点：`CuePhys/Core/Physics/ShotPredictor.swift`（ShotPrediction）、`TrajectoryRecorder.swift`（recordFrame/stateAt/localInterval/confirmedCaptures）、`EventDrivenEngine.swift`（recordSnapshot）、`CuePhys/Core/Training/SpatialQuizPhysics.swift`（facts）。行号以符号重新定位；r2源码清单见`r2-source-manifest.json`。

W0未关闭项：五类真实物理夹具、目标同刻首碰集合、目标停后再动、空间胶边/内衬/台呢对照，以及普通杆实际触发时间和连续画面。本文不把候选提取方法写成已实现API。
