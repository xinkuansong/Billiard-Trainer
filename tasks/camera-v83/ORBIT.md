# DR-510 · 定点观察横滑与标准第三人称统一

2026-12-21 · 用户反馈每日清台点空白台呢后横滑时画面有推拉感。适用于共用 P01 定点观察的入口。新决定覆盖 [v83 D12](../../问题集合_v83.md) 和其等距横滑验收项。现行约定见 [TP17](../../docs/design/table-pages/球桌页面统一规范.md#tp17--相机手势与恢复)。

## 范围

- TP17 按业务调整。横滑沿用第三人称的水平旋转增益和整圈房间净空计算。台面 XZ 米，Y 向上。以点击处虚拟母球为轴，到位后固定水平半径、眼高、俯仰和视场角。其余球仍有自然透视。点按换位保留水平朝向与眼高，沿用本次捏合后的站位设置。离库净距只选落点，若离墙过近则在到位前限半径。实际离库距离随方位变化，圆周可经过台面上方。
- TP14、16、18、25 继承。保留页面输入资格、球袋优先、调杆互斥、第一人称、按住看线、复位、击球停稳、重打与回放规则。历史相机录制的点按输入无新版标记，按原轨迹重放。旧定点快照缺半径沿用原取景。新快照保存半径。
- TP35 证据分层。下面的内核采样只检验运动和投影。尚无真机体验结论。

## 运动与回归

[相机](../../CuePhys/Core/Scene/P01CameraMotion.swift) · [逻辑用例](../../CuePhysTests/P01CameraMotionTests.swift) · [原生用例](../../CuePhysUITests/DailyAdaptivePanelUITests.swift)

- [改前](../../output/local-test-runs/600bfe16ad2f447f89d122e2f15efd12/evidence/tests.log)新增横滑断言失败。另两项历史等价测试在改前和[第一版](../../output/local-test-runs/914ea94199d447a4a12d836c1d300380/evidence/tests.log)均有相同的 2,938 条差异，逐条核对均为旧模型缺少 cloth、walk 空字段。对照侧明确期望为 nil，保留现行状态全部字段、位级比较和冻结实现。
- [最终纯 Swift XCTest](../../output/local-test-runs/82f06d39127d4f69b667925c38ebf12f/evidence/tests.log) 70 项、零失败、零跳过。覆盖正反整圈、偏心、升降、捏合、换点、转场接管、重置、布局与快照兼容。macOS 独立编译共用内核，引用三项杆头及准备距离常量，未包含 UIKit 和 SceneKit 宿主。
- 桌心基准，874 × 402 点视口，每度采样一次。按虚拟球心屏幕水平方向投影球径，起始为 100%。[改前](../../output/local-test-runs/e03d36e67762434db44f8749211a4e9d/evidence/before.log) 92.20%～135.14%，[改后](../../output/local-test-runs/e03d36e67762434db44f8749211a4e9d/evidence/current.log)峰谷差小于 0.002 个百分点。[对比图](../../output/cloth-orbit-1221/scale.png)
- [首次换点检查](../../output/local-test-runs/0c5be3bd3419491f8f33dcae04ac5a16/evidence/current.log)在从台面上方进入旧轨道和极短圆角段上有 976 步超过原 0.027 米门槛。台面上方直接平移，弯道按接近距离分配采样。最终内核 9 个位置、3 档缩放、72 个方向各换到其余 8 点，共 15,552 条路径，按 120 Hz 采样 1,290,378 帧，最大步长 0.026824 米，越界与错误终点均为零。横滑半径最大偏差小于 0.000001 米。
- [本机 iOS 测试包](../../output/local-test-runs/d8bf7587a2e8480fba7ae40f1a70145a/evidence/build.log)构建成功。构建期间补了换位速度修订，最终内核另做 [iOS 17 模拟器 SDK 类型检查](../../output/local-test-runs/5fe43766cb984223a9eebd51baf78577/run.json)，均未占用本机正在运行的模拟器。

## iPhone 17 Pro 模拟器 · iOS 26.2

- [首轮](../../output/cloth-orbit-1221/r1-summary.json) 64/65。63 项逻辑与场景测试、每日清台自由模式回调杆通过。分离角与走位用例在截图目录检查处中断。仅调整界面测试的附件目录和手势检查，生产代码一致。[复验](../../output/cloth-orbit-1221/r2-summary.json)两页 2/2 通过。
- 每日清台[点按落位](../../output/cloth-orbit-1221/r2-ui/daily-cloth-after.png)到[横滑后](../../output/cloth-orbit-1221/r2-ui/daily-cloth-rotated.png)，朝向变化 7.35°，半径 2.19950171 → 2.19950166 米，眼高坐标 1.524379 米，垂直视场角 32.0705°，虚拟母球投影保持在 (0.50, 0.67)。[复位](../../output/cloth-orbit-1221/r2-ui/daily-cloth-reset.png)回到[初始瞄准](../../output/cloth-orbit-1221/r2-ui/daily-cloth-before.png)。
- 分离角与走位[点按落位](../../output/cloth-orbit-1221/r2-ui/cloth-1-virtual.png)和[横滑后](../../output/cloth-orbit-1221/r2-ui/cloth-2-rotated.png)半径均约 2.4795 米，眼高一致，调整与复位通过。
- 模拟器快照早于并行的 DR-511 跨人称切换改动。包含该改动的工作区[内核复验](../../output/local-test-runs/b242f1a705d7489794d351e10b6db0f6/evidence/tests.log) 76/76 通过，无跳过。未在真机复验手感。
