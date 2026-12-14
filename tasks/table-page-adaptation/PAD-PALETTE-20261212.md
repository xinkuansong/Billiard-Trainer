# iPad 横屏 3D 球库位置 · 2026-12-12

用户确认 DR-499。改前 iPad Pro 13 英寸 M4、iOS 26.3.1、1376×1032 pt 全屏，每日清台 cueAccessRoom 固定局面第三人称，球库压住远端短库和角袋。原先布局把未缩放 2D 桌框的上沿同时用作全屏透视的球库下沿。改前现场见[横屏第三人称](../../output/pad-palette-20261212/before-images/7D224F17-0239-445C-8BFC-FFFDCCF0AEAC.png)。

## 局部检查表

|条款|判定|处理|
|---|---|---|
|TP02、03|继承|使用安全区内页面局部 pt，左上为原点，向右、向下为正。按当前窗口宽高重算，不改 Foundation、取景、球位或仪表。|
|TP04、05|按业务调整|显示透视的 iPad 宽窗优先对齐 44pt 导航行中心。按最大容量和原球径检查命中区，放不下则检查导航下独立行，两处均冲突才保留原可用位置。状态、标题预算、库序及黑八附翼取同一排位置。|
|TP06、18|继承|拖入、取回按原权限，使用球库实际 frame。切临时俯视后按新位置投放。|
|TP16|继承|正式与临时俯视同位，退出恢复透视位置。第一、第三人称同位，镜头转动不追随。|
|TP28|继承|保护框与编辑工具条分别读取本次球库中心和下沿，不重写自定义布局。|
|TP35|继承|自动化、视觉与真机分列。|

## 共享路径

- FreePlayView（每日清台、分离角与走位等）复用一次求出的球库计划。BTTeachingTablePage（走位求解、打一走二想三等）仅在显示球库时启用。SceneAimingView 和 AimPointSceneTrainingView 分别接入角度、瞄准点练习。
- BatchAuthoringView 固定俯视，沿用默认参数。无球库页不新增球库。没有修改相机、球径、摆球规则、触摸权限和保存键。
- 工作区基线 c9a35029 含已有改动，局部文件指纹见 [before](../../output/pad-palette-20261212/before.sha256) 和 [after](../../output/pad-palette-20261212/after.sha256)。改前测试记录 3941e0a6f54f47b09d6266b622efdd00。

## 实测与边界

- iPad 改前 1 项通过，保留 4 张每日清台原图。改后同机同局面 [43 项通过](../../output/pad-palette-20261212/pad-summary.json)，40 项 DailyLayoutMetricsTests 含满排与少球、横竖屏、正方形、窄窗换行和保护框，另 3 项 LegalBallMovementUITests 覆盖每日清台、分离角与走位、走位求解。命令与日志见 [pad.log](../../output/pad-palette-20261212/pad.log)。
- [改后横屏第三人称](../../output/pad-palette-20261212/pad-images/7C9980C1-0AEF-42EC-B620-9F645E016543.png) 的远端库边与两个角袋均露出。按图像方向读回 1 号球黄色区域，在 1pt 采样下横屏中心从约 204pt 到 54pt，竖屏前后均为约 98pt。[读回数值](../../output/pad-palette-20261212/measurements.txt)。不是所有机型固定移动 150pt。
- 分离角与走位、走位求解按实际第 7 槽比对正式 2D、3D、临时俯视与返回的 frame。3D 横滑改变相机，拖母球后从球库拖入 7 号，切临时俯视移球并拖回，再退出。断言包含 3D 对齐更多按钮、临时俯视回到正式 2D 坐标、桌上目标球增减和恢复后的可拖权限。22 张 iPad 改后截图已核。
- 原生未逐页覆盖角度、瞄准点及全部教学变体，未手动缩窗、编辑工具条或验收真机。窄窗由布局测试覆盖，固定位置也不保证所有自定义近景机位都能看到全桌。
- 期间并发的其他构建 fefdb466 先编译了旧 App 模块，随后读入本次新增断言，报缺少 padPerspective/centerY/bottomY。未改该任务的构建目录或结论。此处 43 项来自独立完整模块和测试构建。构建后工程文件仅增加无关的 V028AimingTests 注册，移除这四行做只读校验，SHA 与本轮构建前相同。本次 9 个 Swift 文件指纹不变，未写工程配置。
- iPhone 16 Pro Max / iOS 26.3.1 模拟器复用上述构建，[3 项通过、0 失败/跳过](../../output/pad-palette-20261212/phone3-summary.json)。第一次借用设备忙，第二次启动 Runner 被系统以 Busy 拒绝，未执行。第三次等待 bootstatus 后运行，测试结束后附加 simctl diagnose 卡住，结果包未封存时首次读取失败。留存进程采样，仅中断该附加诊断，诊断日志可能不全。xcodebuild 和受管命令最终均正常退出，xcresulttool 读到完整 3 项与 20 张原图。两设备均有测试内部 QoS 等待警告，本轮不作性能结论。
- 受管设备已释放并关机，构建目录已 reclaimed。日志、xcresult、原图保留。详见[视觉复核](../ui-reviews/UR-20261212-pad-palette.md)。
