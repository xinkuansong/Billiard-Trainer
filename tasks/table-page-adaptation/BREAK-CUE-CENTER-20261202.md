# 开球母球默认点后移至开球区域中央

2026-12-02（北京时间），DR-488。用户要求从开球线中点后移至开球区域中间。

## 实现与范围

SceneKit 世界系以 XZ 为水平面、Y 向上，单位米。开球区在 +X 端，开球线 X=L/4，后方短库 X=L/2；球心默认 X 取两者中点，Z=0，Y=surfaceY+R。L=2.540 米时，X 从0.635改为0.9525米，后移31.75厘米；归一化坐标为(0.875,0.25)。不扣球半径计算区域中心。

只修改 RackLayout.make 的母球位置。目标球布局、随机序列、开球线和拖动范围保持。BreakFlowRunner 的初始化、rackUp、selectGame、reRack、开球刮杆补回沿原调用读取 rack.cue；BreakSimulator 的默认输入同样随之更新。覆盖中八、九球和少球玩法，以及 PositionPlay（含每日清台/自由试打宿主）、PlanThree、Silu、SpatialPractice 的共享开球入口。已保存球形与回放不做迁移。

## 局部规范复核

沿既有页面与开球统一卡，仅复核本次影响项。

|条款|判定|证据与边界|
|---|---|---|
|TP18 摆球|继承原开球区拖动权限；默认点按用户调整|新点在原合法区内；调用链静态核对|
|TP25 开球/重开|按用户调整默认开球点；重开与刮杆补回共用|RackLayout与BreakFlowRunner源码核对；完整流程未运行|
|TP16/17 视图与相机依赖|继承球位驱动的原取景|未改相机；2D/3D原生画面未验|
|TP26 草稿与记录|继承保存/恢复原球位|未修改存储或迁移|
|TP35/36 验收与回写|继承，按小范围几何变更验证|语法、数值及几何示意通过；全App与真机未验|

## 验证

- `xcrun swiftc -frontend -parse CuePhys/Core/Rack/RackLayout.swift`：退出码0。
- 从生产文件抽取台长、headX、cueX表达式，用Swift执行：中点等距、X=0.9525、球心及球体在开球区内的数值检查通过。仅标量表达式检查，不冒称完整RackLayout或App测试。
- 日志：[verification.log](../../output/break-cue-center-20261202/verification.log)；脚本：[verify-position.swift](../../output/break-cue-center-20261202/verify-position.swift)。
- [几何示意](../../output/break-cue-center-20261202/geometry.png)已目视核对后移方向与居中；这是几何图，不是App截图。before源码保存在同目录。
- 本轮未执行完整App构建、开球物理回归、模拟器/真机视觉、安装、提交或发布；用户观感未验。下一步在后续设备构建中检查新摆架与重开的默认球位。
