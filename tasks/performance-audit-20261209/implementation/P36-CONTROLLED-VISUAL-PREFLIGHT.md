# P36 / Pad P40 受控母球姿态视觉 A/B 预飞

2026-12-09；Test Engineer，同模型。**任务隔离补丁已准备，尚未冻结、完整 App 构建或原生执行；生产 r11 保持。** 仅写 [p36-controlled-visual-r1-preparation](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-preparation) 及本文。现有随机样本、生命周期 r2 冻结源、历史分析器/失败均未改写。不提交队列、不访问远端。

目的沿 [实际 lifecycle-r2 结论](P36-LIFECYCLE-R2-RESULT.md)：将本次指定夹具的母球初始 home 固定为同一合法单位四元数 `(ix:0,iy:0,iz:0,r:1)`，再比较真实选位及截图。**这是受控输入下的 A/B，不是取消生产随机摆球，也不证明随机状态的出现概率。** 不修改机位、控件、材质、保护区域、求解器、手感或浮点容差。

## 真实入口与源身份

- Phone P36：已核 `testCloseupPlacementFixture0RepeatedPhoneDiagnostics` 的 closeup0 三启动、2D→第三→第一人称，及原 r6 五时点/完整 `XCUIElement.value` 协议。
- Pad P40：实际旧附件清单 `UI-IPAD17-R5-IMAGES.json` 的 P40 是 `testShotAlignedCloseupAcrossCameraModes()` / `shot-closeup-0-first-person-held`，不是 closeup1。该方法 302–340 同样用 `-dailyClearance.fixture=closeup0`，同相机顺序、同方向尺微拖；旧方法只在第 3.5 秒取图、持触 5 秒。新 Pad 方法显式使用与 Phone 对称的 **12 秒/五时点** 协议，不能伪称重现旧截图精确时点。
- 两页均走 `launch` 794–800→真实每日 deep link/reset→`DailyClearanceController.closeup0` 668–684→restore/loadBoard→`applyBoard(cuePose:.reseat)`→`showBall`→`reseatCueBallHome` 867–870。在原 reseat 入口选择 home，不在页面出现后覆盖 model/presentation 矩阵。
- 基线为已编译 lifecycle-r2 的完整两侧源：before snapshot `28c8c2718fd3113777a9f474b0fe1fc97c636da3db8476c30fbfa43e3a2e69a7`；after `455571d5e40d0d58b34f11f90d818ddaae028fcb3e4ed60a0cbf8a870b579a9a`。不是从当前生产工作区另凑一套文件。四个被覆盖源在两侧原本逐字相同，其余两侧既有性能实现差异继承原冻结来源。

坐标合同继承：SceneKit X–Z 台面、Y 上、米；home 是根节点单位四元数。位置、缩放、世界变换、overlay stage 点和窗口/AX 点分列。继承 TP23 的原显隐/避让/圆盘内容，TP29 的原外观/物理/生产姿态语义；固定姿态仅是隔离测试输入。TP35 分列工具准备、实际执行、原图验收和 G4；本轮未重做整页 TP，也未把未测项写成不适用。

## 最小补丁范围：两侧相同四文件

精确源/覆盖 SHA 与路径在 [PREPARATION.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-preparation/PREPARATION.json)。[before.patch](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-preparation/before.patch) / [after.patch](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-preparation/after.patch) 完全对称；覆盖文件在 `overlays/{before,after}/`。不新增工程成员、依赖、服务、构建配置或队列引擎。

| 文件 | 仅任务副本新增内容 | 反证/默认边界 |
|---|---|---|
| `AngleTrainingScene.swift` | DEBUG 下有界 128 条/scene 的 reseat 收据；原 reseat 开头仅新 flag 分支选 identity home，调用原 `BallSpinIntegrator.applyPose` 后记录实际 home/model Float bits 并返回；另提供只读当前母球导出 | 原随机两行原文保留。无 flag 走原随机；剥新增块逐字恢复原全文。不向 presentation 写矩阵，不 flush/额外 render。 |
| `BTAimCloseupHUD.swift` | 文件末新增只读 1×1、非命中 AX probe，弱持有 scene | 原 placement/trace 全文不改；原 lifecycle schema 不扩字段。 |
| `FreePlayView.swift` | 仅已存在的每日 lifecycle DEBUG background 内，在新 flag 下挂接 pose probe | 无新的发布、timer、动画或状态改变；不改布局控件。 |
| `V52DailyClearanceUITests.swift` | 原全文保留为前缀；末尾新增 Phone/Pad 两 selector，共享受控视觉 driver 与收据验证 | 原两诊断方法和原 3.5 秒截图方法均不动。新 driver 对 r6 的全部改动可逆，机械逆变换精确恢复 r6 原方法。 |

激活必须同时具备：`-p36.controlledCueHome=v1`、唯一规范大写 UUID 的 `-p36.controlledNonce=`、唯一 `-p36.controlledRole=phone|pad`、唯一 closeup0 fixture、唯一 `-p36.lifecycleTrace`、daily deep link/reset。新 flag 缺省不激活；激活但缺失/冲突/重复/版本错误直接失败，不退回随机后伪称受控。限定 simulator，真机不执行这个夹具。既有 `launchClean` 的真实参数添加方式已核，不假设存在未使用的 `-uiTesting` 标志。

## 真实收据与最小检查

新 `p36.controlledPose.export` schema1 保存 nonce、角色/实际 `UIDevice` idiom、PID、sceneID、fixture、selected/current home、全部 reseat 序列/容量/overflow，以及实际母球 key/nodeID/parentID、model orientation、model/presentation 世界矩阵、局部位置、bounds、隐藏/透明度。Float 原值与八位十六进制 bitPattern 同存；非有限值不能补零，编码失败明示。每次 reseat 收据明确是原 applyPose 之后、showBall 最终位置赋值之前，不冒充已提交呈现帧。

UI 验证 nonce、actual role、完整字段、有限值与 bits/value 一致、identity home/model（允许数学上等价的 q/−q，原符号位保留）、实际可见母球及 parent、非空连续 reseat、当前 cue 曾由该入口初始化。当前 presentation 矩阵**完整留证而不以预填值替代**，跨侧及首次输入的精确比较待实际附件。

每张图沿 r6 次序读完整 scene/layout/HUD，再增加一次 pose AX 原值及读取区间；这有新增观测开销，协议另命名，不计性能样本。每阶段松手后再导出未经改写的完整 lifecycle/raw，以及最终 pose/raw，绑定 nonce→PID/scene→真实投影 cue nodeID；保留实际 incoming、首次 previous/result、全部有序障碍输入。原 lifecycle 的累计前缀/容量/省略规则仍需由后续新身份分析入口核验。不是将旧分析器改 pin 后直接宣称通过。

原有五时点全部保留：0.8/2.1/3.5/6/8.5 秒，按 0.15 秒后拖 -1 点并持触 12 秒。原 `settleDailyCamera` 等击球按钮可用后 1.5 秒停留保持；不是 lifecycle-r2 的无 sleep 协议。原松手后 3 秒内 HUD 消失、采样全部完成、unique/nonzero HUD、完整 scene/layout、意图窗口 0.5…11.5 秒且早于手势返回、每阶段至少两份完整有效样本断言保留，并新增有效 pose 条件；迟到/缺失原样留存，不能删掉后凑数。

每个 selector 单侧单设备预期三启动×三机位＝9 阶段、**45 PNG + 9 timeline + 9 lifecycle JSON + 9 lifecycle raw + 9 pose-final raw**。这 81 个目标附件只是计划数量；不得提前写成已执行或有效，附件按实际 manifest/activities 构造索引。

## 不排序生产输入的 A/B 判定

保留每次实际数组顺序。先证明实际 fixture、母球/目标球世界姿态与位置、相机/视口、focus/尺寸/bounds 等对应；明确剔除的只可为已绑定 PID/scene/node 等跨进程身份。

障碍数组若只是 Dictionary 跨进程排列差异，另列**精确几何 multiset（含重复计数）**相等证明，不能将排序结果写回原输入、设置固定 Hash 环境或放宽 Float。然后用原 Swift solver **分别消费两侧实际有序输入及各自 previous**，验证各自实际 result 精确重放，并比较实际输出。不能把 multiset 相同概括成整输入逐字相同；若有序软惩罚累计真的影响选位，保留该差异再分析。实际 presentation/home 与原始选位输入足够支持这轮受控视觉对照边界，不把未采八角 projectPoint 另立为新强制门槛。

原生方法通过也只是采集合同通过。逐张原图的 HUD/球面/机位/外观仍须独立审查；样本的姿态/相机/几何输入不能闭合时不判视觉等价。旧 P36/P40 与随机样本不删除、不重新解释成已通过，也不增加频率实验。

## 已执行本地验证与未执行项

[LOCAL-VERIFICATION.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r1-preparation/LOCAL-VERIFICATION.json) 保存实际 argv/exit/SHA：

- 两侧 4 覆盖文件完全相同；源 SHA pin、剥新增块恢复原字节及 r6 driver 逆变换全部通过。
- 四个完整覆盖 Swift 文件 `-frontend -parse -D DEBUG` exit0。
- 新 support/probe 和新 UI 方法，针对真实 iOS SDK / arm64 iOS17 simulator 的 **独立类型检查** exit0；现有宿主字段/launch/settle 只用最小壳声明，不是完整 App-target 集成检查。无可执行 App、模拟器或设备启动。
- macOS 真实 SCNNode、实际新配置片段及逐字提取原 applyPose：**22 项实际检查 / 22 通过 / 0 失败**，含 14 组非法/冲突参数拒收、合法角色/default、identity 与原 applyPose 不改位置/比例。

首轮本地测试壳把 throws 放入 precondition 的非 throws autoclosure，编译失败；仅改为先求值，保留 `config-build.stderr.log.FIRST` 与原壳。独立 UI 类型检查首轮少了 XCTest Swift overlay 的 `-I .../Developer/usr/lib`，保留 `sdk-ui-typecheck.stderr.log.FIRST`；加真实 SDK module 路径后通过，未改 App/测试断言。这些是工具准备失败，不能混入原生执行结果。

**尚未执行**：完整 App+UITest 两侧构建、Phone 与 Pad 的两侧原生 selector、实际附件/首显输入比较、逐张视觉验收。正式排队/源封存/远端生命周期由主控审后安排；本地准备停止写入。生产默认/旧随机证据与 G4 未决状态不变。
