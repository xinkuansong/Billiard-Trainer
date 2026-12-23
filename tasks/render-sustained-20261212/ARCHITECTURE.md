# 球迹通用球桌渲染架构与迁移方案

2026-12-14 · 设计评审稿 v1.1 · 对照源码 `b92019aaa` · [三方评审记录](../performance-control/DECISIONS.md#三方评审) · 配套[研究方案 v6.1](PLAN.md#研究取舍)。[已恢复研究](../performance-control/DECISIONS.md#恢复两条主线)，设计与实际接入状态分开记录。

[产品目标](../performance-control/GOAL.md) · [研究与验收方案](PLAN.md) · [五杆真机对照](JOINT-BASELINE.md) · [性能总账](../performance-control/README.md) · [现行技术架构](../../docs/06-技术架构.md) · [球桌页面合同](../../docs/design/table-pages/球桌页面统一规范.md)

**阅读顺序**　先看[已有代码](#2-现有代码已经解决了什么)和[目标结构](#3-目标结构与所有权)。实施评审直接看[迁移路线](#6-迁移路线)和[回退条件](#7-验收回退和交付)。本文引用的历史报告中，`output/` 路径与绑定私人设备的准入检查保留在本机。

## 1. 建议做的决定

保留一套物理、一份可编辑盘面、一个播放时钟和现有 SceneKit 主视图。每日清台 3D 先验证两件同等重要的事，**减少一帧内重复的计算**，以及**让输入、完整解和相应画面及时交付**。两条主线可以各自回退。每次都核对整杆和整局付出的工作量、首尾延迟与资源，最后按同机实打决定是否推广。

|这次评审改变了什么|设计取舍|
|---|---|
|原稿先试兼容光照表，再看 R21|以已有原生收益的 R21 为计算对照，先解释画质差异和剩余成本。固定光照表保留为有条件的实现|
|原稿把显示与轨迹放在材质之后|从开始就区分方向、完整解、轨迹安装与实际呈现。W74 只用于判断显示时序，保留原生宿主|
|原稿在推广阶段集中考虑能耗|筛选时计入准备、未呈现工作和后半杆成本。对入选方案再比较整机能量与温升|

这份设计只增加必要的值和职责边界。下文新名字均为拟议的 Swift 内部类型，不要求新建框架、全局管理器、第二棵场景树或另一套帧循环。三类光照可以在同一材质内完成，不预设多个绘制通道。

**体验目标**　从满桌到少球，第一和第三人称都要在原有分辨率、HDR、抗锯齿、材质、阴影、物理、声音和交互下稳定 60 帧。持续拖动时实时计算和更新，松手保留末笔。独立确认输入反馈、整机耗电和温升。12 月 16 日起在支持高刷的手机上增加[60 与 120 帧原生对照](JOINT-BASELINE.md#手机原生全桌-60-与-120-帧)，已有用户偏好和系统保护策略保持不变。

**决定优先级的三个观察**

|已经看见的现象|对架构选择的影响|
|---|---|
|[A16 同机四杆](JOINT-BASELINE.md)中，原生页面只换台呢计算，整杆均值从 48.03 到 56.36 FPS，超过 20 ms 的间隔共 144 → 34。余下 17 次在运杆，17 次在触球后前两秒|先降低这些时段的每帧成本。保持原生宿主，避免先迁移引擎。R21 仍有同局像素差，不能直接上线|
|[iPhone 16 Pro 实打 20 杆](../performance-audit-20261209/implementation/w69/phone/manual/README.md)中，滚球 59.93 FPS，约第 129 秒系统热状态转为轻度。启用记录器，和上一次无仪器实打不构成热对照|即使显示达标，频繁执行的工作仍值得减少。相同负载下比较能耗与热状态，避免只服务于起杆的高成本缓存|
|[原生拖瞄](../performance-control/research/generation.md)中 94 次中途求解有 68 次超过 16.67 ms。[隔离直绘](../performance-control/research/fresh.md)持续窗 59 帧都有新方向，绘制返回时 0 帧已有同方向完整解|独立核对方向、求解和轨迹的首次正确呈现。尚不清楚各帧实际绘制了哪一份轨迹。渲染帧数无法代替轨迹验收|

**手机实打复算**　手机第二次实打从首个操作到最后一次回位结束共 204.19 秒。取本机目录 `output/performance-phone-hands-20261214/device/play20/chunks/` 的 240 个原始分块中按编号关联且时间为正的互异呈现记录，按较早端包含、较晚端不包含分段。每杆以接受击球、触球、触球后两秒与停球中较早者、停球为界。观察和切镜不重复计数。原始记录保留在本机，仓库保留[归并方法](../performance-audit-20261209/implementation/w69/phone/manual/reduce.py)与下表。

|活动区间|实际呈现次数|占全部 11,360 次|
|---|---:|---:|
|运杆|1,148|10.1%|
|触球后前两秒|2,395|21.1%|
|两秒后到停球|5,758|50.7%|
|其他操作和间隙|2,059|18.1%|

后半杆占这次全部呈现的一半。只优化运杆即使有效，也覆盖不了这些帧。占比不代表耗电占比，两秒是分析窗口，不能写成程序中的效果切换时刻。两台设备的像素数、GPU 和实际材质不同，手机体验仅作参照，收益必须同机比较。

[端游调研](../performance-control/research/shooterspool.md)中，[ShootersPool 的训练说明](https://www.shooterspool.net/training-billiards-tool.php)证实实时球路功能，[社区转载的更新记录](https://steamcommunity.com/groups/shooterspool/announcements/detail/4245197977533569128)提及场馆及球桌光照贴图、独立球体材质。借鉴静态环境和动态效果分工，以下时序和算法均从球迹代码推导。

## 2. 现有代码已经解决了什么

从一次真实操作往返追踪。行号按本次源码，后续优先搜索符号。表中“直接复用”表示沿用行为和实现，不表示已通过全部真机验收。

|环节|实际入口与已有能力|设计处置|
|---|---|---|
|页面与模式|[FreePlayView](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L238) 的 FreePlayPageUpdates 持有页面 VM，每日配置连续预览，[挂载 AngleSceneView](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L965)|复用布局、设置、页面活动状态、每日规则和导航。禁止给全屏 SwiftUI 每帧发布整桌数据|
|球桌与资产|[AngleTrainingScene](../../CuePhys/Core/Scene/AngleTrainingScene.swift#L9) 已有 TableRenderRecipe、每日配置、[球槽扩容](../../CuePhys/Core/Scene/AngleTrainingScene.swift#L707)和姿态恢复。[TableResourceCache](../../CuePhys/Core/Scene/TableModelLoader.swift#L464)、[烘焙球房](../../CuePhys/Core/Scene/BakedTrainingRoom.swift)、[反射探针](../../CuePhys/Core/Scene/RoomReflectionProbe.swift#L380) 已存在|复用加载、只读资源、独立节点和现有变换。重建和异步探针回写补充场景身份校验。不能共享可变球节点|
|手势与相机|[AngleSceneView.Coordinator](../../CuePhys/Core/Scene/AngleSceneView.swift#L2110) 处理手势。[调瞄](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2103)会同时改变业务方向和跟随镜头。[CameraRig](../../CuePhys/Core/Scene/CameraRig.swift) 与 [P01CameraMotion](../../CuePhys/Core/Scene/P01CameraMotion.swift) 已管理观察、阻尼和回位|直接复用镜头算法。明确一次输入到底改了杆向、观察姿态还是两者，避免把跟随镜头误当纯转镜|
|击球意图|[BoardSnapshot、PlannedShot](../../CuePhys/Core/PositionPlay/PositionPlayModels.swift#L52) 是值输入。[currentSnapshot](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L1533) 仍从可见场景取盘面，[currentShotIntent](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2917) 处理选球选袋、打点和自由方向|保留现有坐标和持久化格式。先在原求解入口冻结输入，后续才考虑把读取从节点前移。禁止平行维护两个可写盘面|
|实时预测|[requestLiveTrajectoryPreview](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2592) 与 [launchSolveIfIdle](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2800) 已有代次、单在途、末笔补算、取消和后台求解|保留调度行为和反馈频率。重设输入、交付、绘制三个时点的身份关联。预览资格不能授权出杆|
|物理与运动记录|[PositionPlayShotSolver](../../CuePhys/Core/PositionPlay/PositionPlayShotSolver.swift)、[ShotPredictor](../../CuePhys/Core/Physics/ShotPredictor.swift#L90)、[EventDrivenEngine](../../CuePhys/Core/Physics/EventDrivenEngine.swift)、[TrajectoryRecorder](../../CuePhys/Core/Physics/TrajectoryRecorder.swift#L137) 已产出预测、事件与终态|直接复用算法、碰撞、精度、停止原因和事件顺序。禁止按显示帧推进另一套物理。记录器是引用类型，不因外层结构体为值就假定可并发写|
|轨迹与辅助|[SolvedShot](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L1033) 已把盘面、意图、预测和 [CompletedPredictionPresentation](../../CuePhys/Core/Scene/TrajectoryRenderer.swift#L119) 关联|复用派生数据缓存和绘制器，给整组显示对象标记所属解。不能为不同消费者复制整份 recorder|
|击球、回放与结算|[play](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L3243) 校验终态并保存回放上下文。[TrajectoryPlayback](../../CuePhys/Core/Physics/TrajectoryPlayback.swift)、[ShotAudioScheduler](../../CuePhys/Core/Audio/ShotAudioScheduler.swift)、[PocketRailInventory](../../CuePhys/Core/Scene/PocketRailInventory.swift) 处理运动、声音与回球|保留当前运杆、触球、落袋尾段、声音、键位映射和规则回调。只补齐同一杆的身份，不重写 SCNAction|
|台呢着色|[refreshClothLighting](../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L470) 将接触遮挡、双灯、预计算、球数据、高光和库边装进材质，多处依赖已有源码形态和摘要|优先重设装配边界。保留已验证函数、原安装顺序、资源和摘要守卫，让每项的生效与回退可解释|
|动态球影|[MobileContactOcclusion](../../CuePhys/Core/Scene/MobileTableRendering.swift#L255) 动画应用后取呈现节点，已有同值免上传和批量更新|直接复用。省掉 CPU 上传后，GPU 仍可能逐片元计算。先量真实成本，再决定额外缓存|
|显示和再唤醒|[updateFramePacing](../../CuePhys/Core/Scene/AngleSceneView.swift#L1293)、[renderUpdate](../../CuePhys/Core/Scene/AngleSceneView.swift#L1511)、[渲染代理](../../CuePhys/Core/Scene/AngleSceneView.swift#L2816) 和 [诊断](../../CuePhys/Core/Scene/Daily3DRenderDiagnostics.swift) 已存在|沿用 SCNView、系统保护、显示偏好和按需停绘。复用诊断，补关键关联。禁止另开轮询或常驻整帧抓取|

## 3. 目标结构与所有权

~~~mermaid
flowchart TB
    UI["页面、手势、每日规则"] --> VM["现有页面 VM，唯一可编辑意图"]
    VM -->|"已修正的击球意图与盘面"| Solve["原求解器与 PredictionRequest"]
    VM -->|"即时杆向、观察或跟随"| Rig["CameraRig 与杆姿"]
    Solve --> Result["完整 SolvedShot 与派生展示"]
    Result -->|"通过当前输入与业务检查"| Play["锁定的一杆与原播放时钟"]
    Play -->|"原记录与事件"| Facts["声音、回球、规则与历史"]
    Play -->|"动作和当前时刻"| Scene["当前场景和呈现节点"]
    Rig --> Scene
    Result -->|"按所属请求整组安装轨迹"| Scene
    Assets["桌模、房间、灯具与设备能力"] --> Plan["ClothLightingPlan 与已验证资源"]
    Plan -->|"按依赖复用固定量"| View["原生 SCNView 与当前材质"]
    Scene -->|"本帧球、杆、相机和轨迹"| View
    View --> Display["提交与实际显示"]
    Scene -.-> Trace["按视图关联 FrameIdentity"]
    Display -.-> Trace
~~~

图中实线表示数据依赖，虚线仅用于对照记录。相机无需等待整桌预测，物理也不按屏幕刷新次数推进。一次纯观察只改变投影与视角相关效果。一次调瞄同时改变杆向、跟随机位和击球意图，后到的解只能替换它有资格更新的那组显示内容。两种操作都沿用现有唤醒与停绘机制。

这里有三个生命周期，分别是场景与资源、一次预测或已接受的一杆、单个视图的一帧。

|拟议边界|放置位置与所有者|输入、输出和寿命|
|---|---|---|
|ClothLightingPlan|Core/Scene，当前 AngleTrainingScene 的材质装配逻辑持有|先记录现有选择。由场景配方、灯具、设备和资源确定程序及回退。容量变化重选程序，同容量换球只更新绑定和映射代次|
|PredictionRequest|沿用 Features/PositionPlay 的 VM 与 Core/PositionPlay 值输入|在原发起点冻结有效盘面、PlannedShot、台面高度、求解环境和请求身份。后台只接收值及已有取消句柄。回写时按用途校验，沿用 SolvedShot|
|FrameIdentity|Core/Scene 的现有渲染代理，按场景与视图分别持有|按绘制序号关联相机、球态、球槽绑定、轨迹组和杆次。输入、求解与显示时间按各自发生时刻关联。详细追踪仅用于诊断|

**职责方向**　页面决定模式、交互和可执行动作。物理只接收冻结的输入，返回物理事实。相机可以读取当前瞄向，不得在纯观察时修改选球或方向。Core/Scene 接收渲染所需值，不引用每日控制器、页面 VM 或数据仓库。共享层不在材质内读取设备型号或猜测页面业务。记录与同步继续走既有业务入口。

**盘面的过渡**　首阶段保留节点取值。只有摆球、导入、撤销、恢复、停球结算和自定义球增删都能明确通知变更，才允许增加只读盘面副本。迁移时逐次对照 [matchesCurrentBoard](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2746)，包含重复键最后写入和显隐。出现分歧立即用原取值并定位漏掉的入口。标准二维盘面不能替换播放时球体的高度、朝向、透明度与袋内状态。

## 4. 固定光照与实时材质如何协作

### 4.1 把材质选择从着色源码替换中分出来

现状是 [MobileReferenceLighting](../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L478) 先生成直接光与接触遮挡，再按条件替换漫反射、球数据和高光，最后安装库边。安装成功与某一像素真正使用加速公式是两个问题。有些替换依赖上一步的完整源码摘要，任意拼接会使另一路悄悄失效。

建议先将已有逻辑整理为“声明要画什么 → 解析本次实际组合 → 安装和验证”。第一版只记录旧逻辑的选择，不改变分支顺序或着色器文本。

|阶段|具体输入和结果|失败处理|
|---|---|---|
|准备场景|由现有 TableRenderRecipe、renderingProfile、灯组、材质、球槽容量、实际设备和可用资源产生一个候选。保留每日等已有使用范围|遗留教学、导出或未识别配方沿用原有路径。未知设备能力不能当作明确不支持|
|选择固定光照|优先保留本机原本合格的 [StaticClothIrradiance](../../CuePhys/Core/Scene/StaticClothIrradiance.swift#L43)。其两张 64×32×16 RGBA32Float 纹理要求 [32 位浮点过滤](https://developer.apple.com/documentation/metal/mtldevice/supports32bitfloatfiltering)。兼容表仅作为隔离候选|明确无该能力的既有每日 16 槽分支继续按 [StreamingClothIrradiance](../../CuePhys/Core/Scene/StaticClothIrradiance.swift#L238) 的源码资格选择 W30。其余返回各自原分支，禁止全机型硬切 W30|
|组合动态项|固定灯只提供与视角、球态无关的基础量。当前法线、粗糙度、球影、遮蔽、光泽与库边按本帧输入。保留 [LTC](../../CuePhys/Core/Scene/ClothSpecularLTC.swift#L82) 和 [库边](../../CuePhys/Core/Scene/MobileRailAppearance.swift) 各自的适用条件|任一替换不支持当前源码、贴图缺失或绑定不全时恢复已知可用组合。LTC 近景资格不能由机型或已装载资源代替|
|安装与复核|从未应用本次光照的接触程序开始。预备所有 TaiNi 材质与纹理成功后，在原场景更新边界一次发布。记录最终源码摘要、实际绑定、容量、资源版本和原因|保留刷新前与本次容量相容的完整组合。容量变化时重新生成同容量原版。移除未使用绑定，避免旧纹理、旧球槽或二次叠灯|
|资源存续|同设备、相同灯具和数据版本共享不可变表。缓存键只包含实际依赖。按场景持有可变材质和球数据。异步结果回写前检查场景和灯组版本|进入后台、切房间、换桌、取消、内存回收时旧结果失效。尚在使用的资源由已有持有者保活，不在逐帧路径读文件、算 SHA 或同步等 GPU|

**控制实现数量**　保留现有合格组合与各自回退。新算法只挂在已经核实的装配位置，不能将能力位任意排列。装配整理与算法替换分别验证。若需要将字符串替换改为共同源码片段，先证明原组合生成结果、绑定顺序和回退完全一致，禁止删除摘要守卫来扩大适用面。

### 4.2 材质怎样安全地切换和复用

**记录分三层。** 准备时保留请求的配方与能力。安装后逐项核实实际程序摘要、纹理、资源版本、球槽映射及回退原因。只有独立诊断帧能确认目标区域是否真正命中加速分支。前两层成功仍可能在具体像素上走原式。标记帧不计入性能或画质对照。

|涉及的对象|必须保持的约束|失败或失效时|
|---|---|---|
|主桌与动态球影|分列着色器容量、绑定容量、有权重的槽、可见球数和有序球键。[扩容](../../CuePhys/Core/Scene/AngleTrainingScene.swift#L733)后少球也可能保留大容量。[等容量重绑](../../CuePhys/Core/Scene/MobileTableRendering.swift#L267)可以不改程序摘要，但要使旧映射和上传值失效|程序、接触遮挡对象及渲染代理读取的绑定须与当前球序一致。容量变化则按现有入口重建。不能以剩余五球推断只遍历五槽|
|球面反射烘焙|[烘焙副本](../../CuePhys/Core/Scene/RoomReflectionProbe.swift#L465)复制台呢后还会去库边、去亮度、清球影。沿用[已研究的处理](clear21/integration/entry04/README.md)，先在副本恢复原合格材质，主桌不动|若以后改变反射烘焙本身，先验证反射画面，再把实际依赖加入[缓存键](../../CuePhys/Core/Scene/RoomReflectionProbe.swift#L301)。旧探针不得回写到新配方|
|临时俯视|[复制几何时可能共享材质](../../CuePhys/Core/Scene/AngleTrainingScene.swift#L1638)。共享对象只读。各视图独立持有投影、可见版本和显示回执|副视图要求不同程序或绑定时，沿用已有独立副本能力或保留整组原装配。禁止从副视图改写主桌。退出后核对主桌恢复|
|复用桌模及跨页切换|可变材质由当前场景拥有。若缓存包含已装配的桌模，按实际程序与使用资格隔离，或取出时先恢复原始绑定|切页、换桌、取消或后台返回时，旧场景的异步结果失效。原生页面、教学、反射与导出分别核对资格|

**选计算方式。** [R21](clear21/README.md)仅在已验证的 W30 双灯程序和几何条件内，利用两灯共边和同列不变量减少漫反射与高光的重复求值。保留本帧微法线、粗糙度、视线、原 8/64 采样、球影与遮挡分支，条件外用原式。现有[隔离实现](clear21/integration/R21Cloth.swift)仅作迁移参考。[三张同局图](clear21/integration/locate06/README.md)的 33 个一级差点里，有一处按几何重建应走原式。需查实际受光、连续动作和恢复，尚未证明逐像素等价或错误命中。

**保留兼容选择。** 已验证的 B3 和现行回退继续按原资格使用。只有固定漫反射在目标动作中仍有足够成本，才考虑[单张 RGBA16Unorm](field/README.md)替代该项积分。按双灯与坐标约定离线派生约 256 KiB 的归一化定点表，不能把 Float32 原始资源直接改格式解释。越界、光源跨切平面或资格不符均回原式。它与 R21 有重叠，不能叠加收益或绕开 LTC、库边的独立条件。

### 4.3 哪些变化允许复用

“复用”表示输入满足条件时允许复用已有正确结果。当前 SCNView 仍可绘制完整画面。下表没有承诺 GPU 会自动跳过未变区域。

|动作|物理和轨迹|台面与球影|镜头、杆和其他可见项|
|---|---|---|---|
|原地只观察|击球条件完全相同时复用完整解和世界轨迹，按新镜头重投影|复用固定灯数据。视图无关的遮挡仅在已有正确结果时复用|更新视点高光、反射、深度、裁剪和屏幕标注|
|拖瞄并跟镜|每笔有效输入进入原处理，持续求解与交付，保持最后输入|球不动可复用固定量，不能复用旧屏幕颜色|立即更新杆向和相机，完整轨迹按所属结果整组替换|
|改力度、打点或抬杆|冻结修正后参数，触发对应完整预测。不得只更新 HUD|按当前球态和相关遮挡判定|更新实际杆姿、可击球检查和相关辅助|
|摆球、撤销、换题、换球组|失效旧盘面和预测，按页面既有时机重算|旧位置和新位置均需正确，检查显隐、高度、淡出、球槽重绑|保持相机关联、目标、袋口和恢复规则|
|运杆，尚未触球|锁定已接受的完整一杆，沿用净空检查|固定量保留。杆身遮挡、露出的区域、反射仍按当帧处理|杆尾后停属于动作设计，不能按球不动停止渲染|
|滚球同时转镜|原记录按当前时刻播放，观察不改物理|实时更新球心、高度和透明度，重叠区保持多球联合遮挡|球体旋转、跟杆、镜头、入袋、音效和回球按原时序|
|停球后回位、提示结束|结算一次。允许下一杆按原规则开始预测|清理隐球残影，检查最后状态确已绘制|回位、阻尼、提示和待展示结果结束后按需停绘。新输入与异步回写能唤醒|

**局部复用只作为条件性研究。** [固定机位研究](../performance-control/research/stroke/README.md)中 43 个取景的球与相机一致，但杆身有 35 种姿态。[四姿态整图复算](PLAN.md#固定机位的局部复用)也只支持运杆时变化集中。默认继续完整绘制，禁止拿上一帧颜色或阴影掩盖变化。优先复用可证明不变的受光量，暂不依赖整屏历史缓存。

若后续证明值得做，必须在绘制前从本帧依赖保守确定影响区。包括旧位置、新位置、露出背景、遮挡交集、软影外延、滤波邻域与后处理。相机、投影、曝光、材质、球高、透明度或资源变化使证明失效时，当帧恢复完整计算。不得先画完整帧再按像素差决定省掉哪些工作。把[首次准备](stroke22/tap/README.md)、附件存取、额外显存、同步和触球时恢复计入同一杆。

## 5. 从一次输入到一次真实呈现

### 5.1 如何保持正确与跟手

现有每日预览的最小启动间隔为 1/24 秒，单次只有一个在途求解。方向可先更新，同一上下文的上一份完整结果可以继续作为展示参考。见 [TP15](../../docs/design/table-pages/球桌页面统一规范.md) 与 [现有交付分支](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2835)。本次不改变该行为。60 帧渲染不保证每秒完成 60 份整桌预测。也不能通过减少输入、降低预览频率、延迟到松手或隐藏轨迹获得性能收益。

|时点|谁负责|需要留下的依据|
|---|---|---|
|接受有效输入|VM 在原有手势、选球、参数修正结束时确认实际意图|当前会话、盘面、输入序号和已修正参数。观察手势单独记录，手势结束仍交付最后有效位移|
|发出预测|现有调度器冻结 before、shot、surfaceY、当前物理配置及页面上下文|沿用 predictGeneration、livePreviewEpoch 的用途。记录哪笔触发实际计算，哪些意图在既有单在途规则中等待。禁止用显示帧号冒充输入号|
|完成与回写|后台执行原求解，主线程核对会话、取消、盘面、选球、模式和请求代次|仅完整有效结果可成为物理轨迹组。即时方向线仍按原规则显示。迟到结果仅在允许的预览上下文内作参考，失效结果按原规则清理，不写入可执行解|
|绘制|展示层分别标记方向、完整轨迹组及镜头各自依据|理想方向、真实球路、接触点、假想球按原模式表达。记录整组安装版本与提交帧的对应关系。不能把回写时间当作该帧已画出|
|接受击球|[play](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L3243) 原有完整检查之后冻结本杆|当前正确解、完整终态、杆姿可行、手势结束、业务许可、杆次。拒绝旧参考、取消结果和半截预测。沿用原存档/评分门控|

以一次连续调瞄为例，输入 41 的预测完成时，输入已经到 43。镜头可以响应 43，仍在展示的完整参考记为 41。两者不能计为“43 已正确显示轨迹”。若末笔 44 到达，迟到的 43 不得完成击球、覆盖 44 或令按钮反复启用。若用户切题，即使新题方向相同，旧会话的 44 也必须作废。

**同一结果有三种用途，分别判断。** 这些是对既有检查的梳理和未来复用的条件。下列差异是迁移风险，目前没有据此确认实际错杆。

|问题|判断依据|
|---|---|
|能否复用物理计算|完整盘面与球的身份、修正后的方向、目标与袋口、力度、打点、台高和实际求解配置一致。袋口模式还要包括 [pocketAimOverride](../../CuePhys/Core/PositionPlay/PositionPlayShotSolver.swift#L103)。[打点自动修正](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L3148)会重新发起计算，修正前请求不能代表修正后意图|
|能否作为展示参考|沿用当前场景、预览会话、选球选袋、模式和页面上下文。[当前解比较和预览比较](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L832)覆盖的字段不同。保留原来允许的同上下文完整参考，单独标其版本，不计作已显示当前解|
|能否接受击球|按当前请求代次、最终意图、完整终态、杆姿净空与业务资格复核。对照 [shotControlsBusy](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L897) 与 [play](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L3242)，核实桌面拖瞄、瞄准轮、力度松手及其他实际触发入口。即使方向从 A 到 B 再回 A，旧回调也不得越过会话或末笔校验|

**求解时机。** 保留现有单在途、等待意图、取消和末笔补算。[W74 提前排队分析](../performance-audit-20261209/implementation/w74/overlap/README.md)未发现提前交付收益。优先检查完整求解及原生回主线程等待。只有同一原生路径的证据表明改动能让正确结果赶上更早的实际显示，且不改变有效输入、发起节奏和交付，才重新评估提前调度。

### 5.2 一帧如何保证球、影与轨迹一致

1. **主线程**处理输入、UI 与场景意图。保留同一场景现有更新者。没有新增每帧全树复制、SwiftUI 全量广播或全局可写快照。
2. **SceneKit** 继续推进动作和约束。在现有 didApplyAnimationsAtTime 边界按 presentation 读取球心、球高、透明度和有效球槽。保持现有事务，避免额外事务使球影晚一帧。若后续约束会改变姿态，必须与 willRenderScene 的最终姿态对照，不能将较早采样称为显示真值。
3. **调试关联**按场景代次、视图实例、绘制序号关联最新有效输入、实际相机与杆向、已完成解、已安装轨迹组、播放杆次与时刻、视觉球态及材质和球槽绑定版本。主视图与[临时俯视](../../CuePhys/Core/Scene/AngleSceneView.swift#L485)各自关联。可借用 [TableFrameReceipt](../../CuePhys/Core/Scene/TableFrameReceipt.swift) 排除修改前已在绘制的帧。它只确认渲染回调，不能证明实际显示。原生关联缺失时标未知，必要时用独立标记帧或同步图像核对。
4. **呈现核对**优先使用已验证的 drawable 回执或系统显示时间线。提交、绘制返回、GPU 完成、实际显示分开记录。零时间戳、首尾窗口缺口、重复方向和无匹配帧单列。诊断默认关闭，长期热测不常驻高频写盘。
5. **结束和撤销**保持 strokeGeneration、场景切换、重打与回放恢复机制。播放自然完成只提交一次终态，取消恢复原上下文。离页或后台时撤销待算工作、声音、动作、临时俯视与探针回写，返回后只恢复有效场景。GPU 在途资源不得提前释放。

绘制只能消费运动状态。声音和规则继续消费原事件时间，不能从屏幕碰撞、采样位置、显示帧数推导进球或结算。上一杆回放读取已发生的记录。序列按 [SequenceVideoExporter](../../CuePhys/Core/Media/SequenceVideoExporter.swift) 和原序列解析合同处理，不能用当前练习的重新预测替换历史。

## 6. 迁移路线

两条主线同等优先，共用下列迁移步骤。任何一条都可以独立验证、保留或撤回。不要让材质选择阻塞轨迹核对，也不要为一项材质收益引入新的显示宿主。

### 第一步　复用当前入口，先核对实际行为

|主线|已有入口|只补尚缺的证据|
|---|---|---|
|每帧计算|[MobileReferenceLighting](../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L471)、[StaticClothIrradiance](../../CuePhys/Core/Scene/StaticClothIrradiance.swift) 与已有光照诊断|原安装器继续选程序。按第 4 节在准备和重建时核对选择、绑定、重绑与回退。沿用 B3、W30、普通回退、扩容和缺资源记录|
|输入到呈现|[原求解入口](../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2799)、[渲染代理](../../CuePhys/Core/Scene/AngleSceneView.swift#L2816)与[原显示诊断](../../CuePhys/Core/Scene/Daily3DRenderDiagnostics.swift)|按第 5 节把输入、方向、完整解、可见轨迹和末笔对应起来。沿用 W71 与 W74 记录，在原生页面补缺失关联。调度、时钟与正式显示保持原样|

已有记录足够就跳过对应开发。不必先创建三个新类型。详尽逐帧观测与低干扰测量分开，正式路径不增加逐帧文件写入或全场景拷贝。

### 第二步　在每日清台内独立验证

- **每帧计算**　R21 同时接受正确性与剩余成本复核。若画面或物理不符，保持该设备原版。若剩余开销转移到别处，停止继续改同一段光照。R23、固定漫反射表和局部复用按[研究取舍](PLAN.md#研究取舍)有条件进入。
- **输入到呈现**　W74 作为交接时序对照。优先消除能改变正确轨迹显示时间的重复计算或等待。材质、宿主、预测调度分别对照。发现错版轨迹先保正确性，首拖、反向、末笔、切镜和恢复不得退化。
- **共同约束**　每个候选都要保留准备、稳态、后半杆、停球后残留工作与资源峰值。只改善一段却拖慢另一段时停在隔离环境。两项各自成立且确需组合，才在同设备验证组合版相对原版和单项的净收益，不能把历史百分比相加。

### 第三步　用长局决定推广范围

先在同一机型比较正常训练与连续击球两种负载。前者保留两杆之间的选择、观察、停绘与恢复，后者查高占空比滚球。若带记录器和不带记录器的温感不同，用相同包、相近初温与动作节奏比较详细记录开关，同时保留两版共同的低频系统热状态。不能将记录器开销直接归给生产渲染。

|消费者|先继承什么|单独保留或验证什么|
|---|---|---|
|每日清台 3D|实际装配记录、原生显示、输入身份和当前候选|第一与第三人称、满桌与少球、开球和普通出杆、手势操控、停球回位、回放和恢复|
|[普通自由击球、多球走位、编排](../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift) 共用宿主|同一装配器及适用的交付校验|不同额度和规则、盘面恢复、自定义球槽、观察模式、步序和录制。共用宿主不代表相同业务资格|
|[教学球桌](../../CuePhys/Core/Components/BTTeachingTablePage.swift)、角度训练、翻袋与颗星、图谱与答题|只继承配方一致的材质和已有场景回调|2D、透视、临时俯视、教学线语义、多解、图谱整组交付、隐藏答案。不把每日调度强加给其他场景|
|[动作库播放](../../CuePhys/Core/Scene/DrillSceneView.swift)、[缩略图](../../CuePhys/Core/Scene/DrillThumbnailRenderer.swift)、[图解](../../CuePhys/Core/Scene/TableFigureRenderer.swift)、[视频](../../CuePhys/Core/Media/SequenceVideoExporter.swift)|沿用已有模型与物理，保持原配方，首轮不迁移|离屏固定时刻、色彩、构图、线宽、不同尺寸和可重复输出。不得用实时帧率证明离线输出一致|

页面切换前按 [TP 检查表](../../docs/design/table-pages/球桌页面检查表模板.md) 补受影响条款与依赖。此次只设计共享内部职责，未变更页面合同或宣布任何页面通过。实际产生跨模块决策时按项目规则落 ADR。

### 什么时候才扩大渲染器改造范围

- 现有着色函数可直接消除昂贵计算时，继续使用现有材质。若收效有限，先区分片元算术、纹理带宽、重复绘制、几何和等待，避免强行追加纹理。
- 只有同机抓帧证明生成材质有显著且不可移除的额外成本，才单独试台呢 SCNProgram。必须还原变换、UV、法线、材质、库边、HDR 与输出。
- [W74](../performance-control/research/fresh.md) 已足以支持独立研究交接时序。若证据进一步指向原生宿主无法消除的资源或提交限制，再以相同算法比较 SCNRenderer 与受控 Metal 宿主的净开销。场景只推进一次，主副视图共享原播放时钟。首尾、轨迹、画面和整机对照均通过前，正式路径保留 SCNView。
- 进一步更换整场后端须另行评审，明确可删除的工作量及所有消费端成本。[已有四种方案对照](architecture/README.md)和[引擎迁移评审](../../docs/research/20261002-render-engine/RECOMMENDATION.md)优先复用。[Apple 对 SceneKit 维护状态的说明](https://developer.apple.com/videos/play/wwdc2025/288/)支持控制长期依赖，不证明换引擎就能提高帧率。

## 7. 验收、回退和交付

### 7.1 复用现有测试，按变化补缺口

|变更|可直接复用的测试入口|仍需覆盖的反例|
|---|---|---|
|材质与资源|[ClothAppearanceTests](../../CuePhysTests/ClothAppearanceTests.swift)、[Daily3DClothPerformanceTests](../../CuePhysTests/Daily3DClothPerformanceTests.swift)、[DailyClothSupportExperimentTests](../../CuePhysTests/DailyClothSupportExperimentTests.swift)|能力未知、纹理缺失、校验不符、过界、机位切换、同容量换序、扩容后少球、重建回原容量、俯视材质共享、颜色切换、低位贴库、重叠球影、高度、淡出、反射副本与探针晚到|
|输入与预测|[PositionPlayFreeAimTests](../../CuePhysTests/PositionPlayFreeAimTests.swift)、[TrajectoryRendererTests](../../CuePhysTests/TrajectoryRendererTests.swift)、[PositionPlayUndoSnapshotTests](../../CuePhysTests/PositionPlayUndoSnapshotTests.swift)|慢解追赶快输入、反向、末笔立即点击、打点修正、同袋换瞄点、换球换袋、拖瞄中触发出杆、旧解晚到、无解、后台取消、切题再返回同一方向|
|镜头与显示|[P01CameraMotionTests](../../CuePhysTests/P01CameraMotionTests.swift)、[Daily3DRenderDiagnosticsTests](../../CuePhysTests/Daily3DRenderDiagnosticsTests.swift)、[Daily3DCameraPerformanceTests](../../CuePhysTests/Daily3DCameraPerformanceTests.swift)|真实手势、调瞄跟随与纯观察、滚动转镜、临时俯视、停后第一帧、离页仍绘制、方向变了而轨迹未更新|
|播放与规则|[TrajectoryPlaybackSettleTests](../../CuePhysTests/TrajectoryPlaybackSettleTests.swift)、[TrajectoryPlaybackSpinTests](../../CuePhysTests/TrajectoryPlaybackSpinTests.swift)、[DailyClearanceControllerTests](../../CuePhysTests/DailyClearanceControllerTests.swift)|末球落袋尾段、声音时刻、回球状态、打断与重打、回放不重复计分、正确恢复下一杆|

这些是入口和待验证范围，不是已运行的测试清单。调试夹具依各自开关和受管流程运行，不启动会写正式资源的烘焙测试。

### 7.2 决定是否保留的条件

沿用 [PLAN 第 6 节](PLAN.md#6-怎样决定保留放弃和交付)，不另设宽松标准。

- **正确性先行**　检查完整盘面、击球参数、碰撞和落袋、轨迹、最终位置、声音、相机、回放和规则。先做原版重复以识别固有差异。原版也有浮点末位波动不构成放宽判据的授权。报告同局画面差异的位置、幅度、分支与连续帧稳定性，不能只看静帧均值。
- **每日首轮**　运动时每帧预算约 16.67 ms，至少 95% 的实际呈现间隔在 20 ms 内仅为初筛。首帧、最慢阶段、连续失约、重复帧、输入到正确画面和末笔分别报告。停绘期间不按低帧率处理。
- **节电和温升**　同设备、同显示设置和同工作量，未充电、相近初温，至少核对 10 分钟正常使用及后半程。改善需超过同版波动，系统热状态、温感及整机能量分别列出。电量刻度、GPU 时间或影响分不能直接换算成节电百分比。出现明显烫手、严重热状态或使用冲突立即结束该次负载。
- **共享替换**　遵循既有 v62 更严条件。60 Hz 到期帧至少 99.9% 按时，无连续失约，无可归因新增 ≥33.33 ms 动态帧。CPU 关键路径与 GPU 各自 P95 ≤12 ms、P99 ≤15 ms。20 分钟混合负载末 5 分钟仍达标。新增资产 ≤8 MiB、GPU 驻留 ≤16 MiB、暖进程增量同时 ≤32 MiB 和 ≤10%、可交互 P95 增量 ≤100 ms。设备结果分别保留。

### 7.3 失败时怎样返回原实现

材质选择、预测交付、显示宿主各用独立的代码提交和隔离开关，初始默认原实现。实验选择不写入用户偏好、存档或数据库。资源失败在当前装配阶段回退。交互或显示逻辑回退在安全的页面重建点完成，撤销旧会话回调，不在一杆中途切换时钟。每次验证必须能切回原版并重现原有行为。通过后只保留确实需要的能力判断与安全回退，删除仅用于对照的临时代码。

**交付记录**　沿用[总账](../performance-control/README.md)、[决策流水](../performance-control/DECISIONS.md)、[真机报告](../performance-audit-20261209/implementation/)和本目录的算法报告。每个结论附源码与资产身份、实际路径、原版和候选、首尾及异常样本、未验证项和下一项决定。原始设备备份、抓帧和大型日志留在本机。不要为每个函数另开任务，旧证据有效的部分不重跑。
