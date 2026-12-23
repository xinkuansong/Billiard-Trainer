# 每日清台 · 按住看进球线

[需求和推广顺序](../../问题集合_v84.md) · [每日交接](../daily-adaptive/CURRENT.md) · [本地证据](../../output/camera-v84/)

2026-12-17，v84.1 完成首次体验，用户反馈目标球明显放大。v84.2 通过 A 批自测和 B 手机试用。用户授权按库边版推广，见 [v84.3 页面清单与验证](ROLLOUT.md)。工作树基于 b92019aaa7ee15f9814d7d030779b01e11ad9b96，保留原有三语和其他未提交改动。手机和平板使用同一个工作区冻结快照。此项独立于渲染性能版。

## v84.2 · 反向库边站位

用户同意以目标球为观察点，沿进球线向袋口反方向移动至库边。本次试点范围为每日清台，复用 v84.1 持触、资格、恢复和布局规则。下方旧版数据仅作对照。

- TP16、17、29、30 按本次反馈调整。采用 CameraRig 提供的球桌外框，在 XZ 平面上沿袋口经目标球的方向与 RailTrack 相交。默认取台呢定点所用 0.8 米间距，按最近外沿测量，角位沿圆弧过渡。水平距离由球形决定，保持眼高和纵向视场角。目标球在屏幕内时围绕它转动，屏外时从当前观察点逐步带入。短弧过渡同时考虑眼位进退与升降。
- 近库远袋构图仍受屏幕可读范围约束。首轮[贴袋回归](../../output/camera-v84/rail-logic.log)发现对面库边视线被目标球挡住，袋口中心投影落到目标球心下方。补入球轮廓至袋口视线检查，在天花板限制内抬高临时眼位，保留原断言并增加球体上沿检查。[复测 7/7](../../output/camera-v84/rail-logic2.log)。
- [数值抽样](../../output/camera-v84/railSweep.swift)按 25×13 个位置、6 个名义袋口、3 个高度输入、2 个视口组合。[11,700 组](../../output/camera-v84/railSweep.log)全部完成，站位没有进入 0.8 米间距以内或超出房间，目标球和袋口中心均水平居中、位于上下可读范围内且松手恢复原姿态。1,032 组抬高临时眼位，320 组增加退距。该项隔离使用相机模型和测试几何，未模拟其他球遮挡、真实桌模碰撞或判定进球可行性。
- [R4 冻结快照](../../output/camera-v84/r4-freeze.log)用于原生测试和独立开发签名包。测试目标含四边与四角站位、不同起点、绕目标球的中间帧、贴库远袋、贴袋近球、快速松手复按及原有台呢与人称切换回归。
- B 复验重点为目标球是否仍有被拉到面前的感觉、贴袋时的眼高、直球进退速度与松手后原视角。用户已确认库边版手感并授权 C1、C2。

|设备|结论|默认机位|台呢定点|禁用|
|---|---|---|---|---|
|iPhone 17 Pro 模拟器 · iOS 26.2|[12/12 通过](../../output/camera-v84/cam84-r4-phone-summary.json) · [状态对照](../../output/camera-v84/r4-phone-frames/comparison.json)|[按前](../../output/camera-v84/r4-phone-frames/normal-before.png) · [按住](../../output/camera-v84/r4-phone-frames/normal-held.png) · [松手](../../output/camera-v84/r4-phone-frames/normal-restored.png)|[按住](../../output/camera-v84/r4-phone-frames/cloth-held.png) · [松手](../../output/camera-v84/r4-phone-frames/cloth-restored.png)|[第一人称](../../output/camera-v84/r4-phone-frames/first-disabled.png)|
|iPad Pro 11 英寸 M4 模拟器 · iPadOS 26.2|[12/12 通过](../../output/camera-v84/cam84-r4-pad-summary.json) · [状态对照](../../output/camera-v84/r4-pad-frames/comparison.json)|[按前](../../output/camera-v84/r4-pad-frames/normal-before.png) · [按住](../../output/camera-v84/r4-pad-frames/normal-held.png) · [松手](../../output/camera-v84/r4-pad-frames/normal-restored.png)|[按住](../../output/camera-v84/r4-pad-frames/cloth-held.png) · [松手](../../output/camera-v84/r4-pad-frames/cloth-restored.png)|[第一人称](../../output/camera-v84/r4-pad-frames/first-disabled.png)|

两端各 12 项完整通过，无失败与跳过。按住 3.5 秒、提前松开 0.15 秒、台呢定点后再按三组，归位后相机矩阵、视场角、定点、杆向和五颗球坐标逐项一致。对照[上版同球形](../../output/camera-v84/r3-phone-frames/normal-held.png)，本版按住时母球仍在画面内，2 号球和角袋在中线。贴袋、贴库极端机位以几何测试核验，截图来自选球样局。

两台模拟器的 [iPhone 日志](../../output/camera-v84/rail-phone-events.json) 和 [iPad 日志](../../output/camera-v84/rail-pad-events.json) 在模拟临时俯视按钮触摸时仍各有一条线程优先级警告。测试包已续传、按原始清单校验，远端任务完成且临时设备已回收。排队期间工作区新增的球房主灯及对应文案未纳入本次快照。

2026-12-17 13:09，独立开发签名包「球迹库边看线」已在 iPhone 16 Pro [安装](../../output/camera-v84/rail-phone-install.json)并以每日清台 3D 选球样局参数[启动](../../output/camera-v84/rail-phone-launch.json)。[进程核对](../../output/camera-v84/rail-phone-pid.txt)及[三版共存](../../output/camera-v84/rail-phone-packages.txt)已确认。iPad 本次仅模拟器测试。独立包进入选球样局的参数仅本次生效，用户随后在手机试用并确认此版。

## v84.1 局部检查表

|条款|判定|范围与检验|
|---|---|---|
|TP07、08、09|按业务调整|每日正式 3D 的四格依次为临时俯视、按住查看进球线、第三人称、第一人称。44pt 触点，新增简繁英文名称，禁用降亮度，持触高亮。复核真机可读性与辅助操作。|
|TP13、14、15、18|继承|以真实可见目标和有效袋号为准。读取选中进袋候选或有效进球点，自由态仅看袋口。遮挡不构成进球承诺。持触由控件独占，球形、杆向、力度、打点和规则不改。|
|TP16、17|按业务调整|正式 2D 省略，临时俯视与第一人称禁用。原 P01 保留，取景副本走 selection120 短弧，返程从可见画面接管。短按、复按、侧看、定点、原始杆姿和返程验证见下。|
|TP25、26、27|继承|开球、出杆、回放与滚动不开放。临时机位不进入存档、重打、回放或偏好。原正式维度和球局不变。|
|TP28|按业务调整|camera.pocketPreview 仅加入每日 3D 允许项。旧三键布局重叠时按第三人称槽重排，保留无关按键。编辑时不能触发取景。|
|TP29、30|继承|SceneKit XZ 平面，Y 向上，单位米。按显示眼位与参考点水平距离、真实眼高、纵向视场角取景。保留房间限制，必要时调整俯仰、退距或抬高眼位。系统取消、退后台、离页、换球或换袋清理。|
|TP35、36|按业务调整|真机安装和用户验收分列。仅每日试点，其他页面按既有规则，待 B 确认后才启动 C。|

## v84.1 执行轨迹

- 本地首轮单独编译相机算法，定点用例把虚拟球心当作台呢点击，触发 observeCloth 的台面高度校验。改用 layout.surfaceY 输入，球心仍作为距离参考。原始失败见 [logic.log](../../output/camera-v84/logic.log)。首轮排队任务取消，未当作通过。
- [本地补测](../../output/camera-v84/logic3.log)覆盖侧看、缩放、定点、提前松开、重复按住、无效输入、遮挡与高位远袋。4 项通过。该隔离测试只代入球杆常量，完整宿主另验。
- 真机构建使用冻结副本独立包 com.youbilliards.cuephys.pocket84，名称「球迹看进球线」。仅修改副本签名、包标识、应用名与 URL 注册，使用开发签名，不接管正式版链接。无商店变动。

## v84.1 原生自测 A

首轮 [iPhone 17 Pro 模拟器](../../output/camera-v84/cam84-r2-phone-summary.json) 7 项通过。补入高位远袋构图和 CameraRig 集成断言后，以 [R3 同一快照](../../output/camera-v84/r3-freeze.log) 为验收依据，快照摘要为 `8015613f2f7bf6875d8a87e152203dae60604a0c72e61a977daab6542f096a47`。每端 7 项逻辑与集成、2 项界面，含原有台呢定点回归。两轮结果不累加。

|设备|结论|默认机位|台呢定点|禁用|
|---|---|---|---|---|
|iPhone 17 Pro 模拟器 · iOS 26.2|[9/9 通过](../../output/camera-v84/cam84-r3-phone-summary.json) · [状态对照](../../output/camera-v84/r3-phone-frames/comparison.json)|[按前](../../output/camera-v84/r3-phone-frames/normal-before.png) · [按住](../../output/camera-v84/r3-phone-frames/normal-held.png) · [松手](../../output/camera-v84/r3-phone-frames/normal-restored.png)|[按住](../../output/camera-v84/r3-phone-frames/cloth-held.png) · [松手](../../output/camera-v84/r3-phone-frames/cloth-restored.png)|[第一人称](../../output/camera-v84/r3-phone-frames/first-disabled.png)|
|iPad Pro 11 英寸 M4 模拟器 · iPadOS 26.2|[9/9 通过](../../output/camera-v84/cam84-r3-pad-summary.json) · [状态对照](../../output/camera-v84/r3-pad-frames/comparison.json)|[按前](../../output/camera-v84/r3-pad-frames/normal-before.png) · [按住](../../output/camera-v84/r3-pad-frames/normal-held.png) · [松手](../../output/camera-v84/r3-pad-frames/normal-restored.png)|[按住](../../output/camera-v84/r3-pad-frames/cloth-held.png) · [松手](../../output/camera-v84/r3-pad-frames/cloth-restored.png)|[第一人称](../../output/camera-v84/r3-pad-frames/first-disabled.png)|

界面测试在每日清台选球局面按住 3.5 秒、按 0.15 秒提前松开、点台呢后再按住 3.5 秒。检查持触期间有实际离开原位的预览帧。松手稳定后逐项对比相机矩阵、纵向视场角、台呢定点、杆向、球杆状态和五颗球的世界坐标。另核对四键顺序、临时俯视与第一人称禁用、正式 2D 隐藏。测试帧数不作性能指标。

[iPhone](../../output/camera-v84/phone-events.json) 和 [iPad](../../output/camera-v84/pad-events.json) 的 XCTest 活动记录在合成临时俯视按钮的触摸事件时各记有一条线程优先级等待警告。该项通过，日志无法据此判断真机流畅度。传输中断后续传并按证据清单复核，导出附件时使用副本保留原始校验值。

两端均为 9 项通过、0 失败、0 跳过。两端三组对照均无差异，持触截图中 2 号球和角袋同时可见，进球线居中。临时模拟器均已由任务释放，远端已确认归档并回收构建目录。本地保留原始结果包、相机证据、最终快照和签名包。

## v84.1 真机交付

2026-12-17 11:03，开发签名构建与深度签名检查通过。以下仅验证独立安装、原版共存、启动参数和启动后进程。通过一次性启动参数请求进入每日清台选球样局、默认 3D，跳过引导并开启本次调试权益。退出重开后可从训练页自行进入。真机画面、流畅度和按压手感待 B 亲测。

|真机|安装与原版共存|启动|进程核对|
|---|---|---|---|
|iPhone 16 Pro|[应用清单](../../output/camera-v84/phone-packages.txt)|[启动结果](../../output/camera-v84/phone-launch.json)|[存活](../../output/camera-v84/phone-pid.txt)|
|iPad A16|[应用清单](../../output/camera-v84/pad-packages.txt)|[启动结果](../../output/camera-v84/pad-launch.json)|[存活](../../output/camera-v84/pad-pid.txt)|

## 用户验收 B

- 进入每日清台，选择 3D，等开球结束并有明确目标球和袋口。先按住小眼睛下方的准星，观察是否自然对齐目标球和袋口。
- 横滑侧看，改变高度与缩放后再按，途中松开、连续按两次，检查是否回到原来的位置。
- 点空白台呢进入定点，按住再松开后横滑，仍应绕同一定点。切第一人称或临时俯视，确认准星不能使用。
- 待用户明确确认后，按 C1、C2 逐入口核对权限再推广。
