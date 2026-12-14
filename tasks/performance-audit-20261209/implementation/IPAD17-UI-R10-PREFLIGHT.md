# iPad17 UI r10 隔离诊断预飞

2026-12-09。状态：**准备与单原版 CoW 来源封存完成，等待主控复核、提交和中央原生执行。生产/正式测试/旧冻结未改；没有 App 构建、设备或远程操作。** r9 原版两失败继续保留，Pad 消费者尚未验收。

交付目录：`output/performance-wave1-20261209/pad17-ui-r10-preparation/`。完整设计、diff、复现命令、类型检查和自测边界见其 `README.md`、`validation/`；本文件不代替真实执行结果。

来源严格绑定实际 r9 snapshot `37ce3ca9bbcd83c0e68b04d61b9a1981520e7aea240c80fe91f4441aebab0d06` 的两目标文件SHA。仅新增两 Swift overlay：

|文件|SHA-256|
|---|---|
|`overlays/CuePhys/Core/Scene/DrillSceneView.swift`|`d4d60d9616d3661a2dfa98011b349e037dd29cb02446804547df2053239ffe1d`|
|`overlays/CuePhysUITests/V54ScheduleUITests.swift`|`e0e6ea15922727905d4ee7b5ab46de0c0fc8a058510e3fba714aed45be828d79`|

D1 只将 iOS17 精确 Cell 内不可点的小箭头改为**唯一同文标题 native tap**，保留 enabled/hittable/稳定入窗等待和失败前 AX/PNG；“浏览训练计划”起全部原业务断言逐字保留。V79 整方法正文逐字等于 r9：单次 tap、8秒结果附件及原断言、90秒结束及最终 label 全部不变，没有补点/长按/坐标试错。

App 诊断由页面实例的非交互 UIViewRepresentable 取得实际所属 UIWindow；合法双参数/nonce、已知 scene/orientation/有效 bounds 才安装。一个无 target/action 的公开 recognizer 只在 `shouldReceive` 复制实际 touch.location、touch.view、最多6层祖先、window/scene身份及几何；cancel/delay三项均false，**所有路径 return false**。原 Color.clear 回调只多一个 `controls.clearTap` 记录；原业务语句、guard、时间读取及调用顺序不变。页面 onDisappear 同步移除，换窗/脱窗/dismantle也拆除并清delegate，旧host迟到拆除不误拆新host。没有全局window查找、swizzle、业务gesture、异步Task/actor hop或真实用户默认安装。

沿用原 bounded nonce logger（128事件/≤2048 bytes/≤8字段）及固定 Documents/Pad17UIR9Diagnostic 目录。目录旧名只为沿用回收合同，实际新运行必须绑定 r10 snapshot/nonce。隔离 engine 副本逐字同 r9 SHA `9eeace11f1db8243f6e8f438c6b0d2f9458cf01e78f4e1bda5c88548ecdb96c8`；错误优先级、失败不转成功、租约内采集和清理门槛全部保持，不替换正式引擎。同步日志会扰动时序，绝非性能证据。

本地验证已完成：两完整overlay parse；完整 UI+原helper 的真实iOS17目标typecheck；完整新增observer/host、logger和原样提取SwiftUI接线的真实SDK类型检查（controller仅替身接口，非完整App）；observer原样逻辑替身检查10+31+31项；原logger7例；两patch正反向、两代诊断strip逐字回到c9a原生产；V79全文与D1后置原文一致。旧r9包44项SHA仍一致。保留初次局部编译/夹具修订日志，最终无warning且全部exit0。

**不得提前放行：**局部替身检查不能证明 UIKit 真正命中或不干扰识别，未运行完整App/两UI。下一次需核 attach窗口、真实touch目标、clear callback、button action、guard/solver链，并保留全部原后置断言。缺日志先核采集/覆盖，不得直接推断触摸丢失或求解慢。授权写入仅本准备目录与本报告，已停写供主控复核。

已封存原版：`output/performance-wave1-20261209/pad17-ui-diagnostic-before-r10-source`。snapshot `1eb8830adfde11b6b2a4b9e53059a1f7968afb6af9e3dff035db83a5f80772ec`，manifest SHA `ccb75d6f55a850bec838cbb88f291d125a7813a65fd1e3fbcbe76595f24904d4`。q.verify原r9→CoW clone→仅两overlay→全部4916文件/执行位检查→seal→verify通过；4914其余文件不变、全部文件独立inode，原r9 manifest/内容及文件/目录mode不变。证明：准备包 `validation/freeze-before-proof.json`。没有after来源、没有提交和运行。
