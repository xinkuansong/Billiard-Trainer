# R39 · 原生五球对照只固定开局母球随机输入

2026-12-15　[W93 原始结论](../../performance-audit-20261209/implementation/DAILY-3D-WAVE93-20261215.md) · [原件](../../../output/local-test-runs/74bbd642bfac428e83443b87d39636d5/evidence/) · [隔离增量](initial.patch) · [前后摘要](manifest.json)

**能固定开局，不能保证打完后朝向仍完全一致。** W93 五球首杆出杆前只有母球旋转分量不同。四球的后续画面已经发生自转积分，不能再套开局姿态。保留 [W93 整图原判](../../performance-audit-20261209/implementation/w93/pixels.json)及球序问题，不遮挡、不裁图、不改容差、不重跑。正式路径不动。本件只供下一次已有必要的同局对照按需并入。

## 来源

1. [每日清台入口](../../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L642)先设场景页面、建场，随后调用 dailyController.start。控制器[安装 selection 草稿](../../../CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift#L706)，写入母球与 1、2、8、9 号的五个坐标。[读取当日草稿](../../../CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift#L339)后，[恢复 playing](../../../CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift#L442)，调用同一文件的 loadDailyClearanceBoard。这个 [BoardSnapshot](../../../CuePhys/Core/PositionPlay/PositionPlayModels.swift#L52) 只带球键和坐标。
2. [loadBoard](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L1317) 正常加载新局时走 .reseat。[applyBoard](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L3987) 只给母球传该策略，其余走 .home。[showBall](../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L814) 调 [applyPosePolicy](../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L872)，目标球复位，母球重抽 home 并写回真实节点。随机源是 [BallSpinIntegrator.randomOrientation](../../../CuePhys/Core/Physics/TrajectoryPlayback.swift#L63) 内的 SystemRandomNumberGenerator，每次取三个 Float。两次进程使用同样的球心、开球种子或求解顺序都不足以锁住它。
3. [实际播放](../../../CuePhys/Core/Physics/TrajectoryPlayback.swift#L669) 按相邻模拟时刻的角速度、实际步长推进。[推进函数](../../../CuePhys/Core/Physics/TrajectoryPlayback.swift#L42) 以平均角速度产生增量四元数，左乘后归一化。运动时间分段变化即可能影响结果。第一杆后的 2 号、第二杆后的 1、8 号等差异不能全归给随机母球。2 号已入袋，节点差也不直接证明整图可见。没有逐球每次推进的完整角速度和时刻记录，不能断言历史差异准确来自哪一步。

## 隔离增量的边界

[生成器](prepare.py) 从冻结的 b92019aaa、W93 的 pilot、receipts、r32-overlay 重建场景文件并比对 target93.json。控制器用原始冻结摘要。只改这两个文件的隔离副本，避开 PositionPlayViewModel 和设备线的求解顺序。没有改测试录制器、SceneKit 球体、材质、球槽、灯、物理和播放代码。

- 仅 DEBUG、专用开关、唯一合法 W30/R29 臂、W93 会话与内存库标志、每日清台页面、selection 全量五球键和原始坐标逐项相等、playing 恢复且尚未击球时，才在这一场景的同步 loadDailyClearanceBoard 内允许一次固定输入。仅对本场景已登记的真实母球消费。未消费也由 defer 清除，没有共享随机状态。
- 仍调用原始 randomOrientation(using:) 与 applyPose。两臂使用同一局部确定性随机源，保留非单位旋转，不读取旧图或复制旧矩阵。开关缺失、另一个页面、别的局面、已有击球、正常新摆球、重打和 .unchanged 等保持各自原路径。一次额外的相同零杆草稿恢复仍会按同一规则重新取样，若观察到多次命中应先解释重复加载。
- 建议只在 W93 隔离基线使用。先核对清单的 before、spin、patch 以及所用诊断工程中 DEBUG 生效。路径或摘要不同就停止移植。把新增的控制器和变化后的场景摘要纳入受管副本清单，不改 W93 已冻结材料。以下命令在**隔离源码副本根目录**使用，R39 指向本目录的绝对路径。

```sh
patch -s -f -F 0 -p1 -i "$R39/initial.patch"
# 核实 manifest.json 的 after。两个原始参数列表各追加一项 -pose39=selection-v1
# 需要撤回时移除参数，反向应用并逐项核实 before
patch -R -s -f -F 0 -p1 -i "$R39/initial.patch"
```

在未来已有的双臂原件回收后，从仓库根目录运行下列只读检查。参数目录需包含 W30 和 R29 各自的 args.json 与 state.json。

```sh
python3 -B tasks/render-sustained-20261212/pose39/pair.py "$EVIDENCE"
```

[检查器](pair.py) 要求两臂实装程序摘要、开关、球槽、初始盘面和首杆前节点的实际位置、完整 16 组 presentation 矩阵位值、显隐及透明度一致。任一不符即拒绝初始配对。可取控制台时另核对每个进程只有一次 R39 selection-v1 且四个分量相同。旧 W93 的启动日志没有控制台输出，故不依赖打印来判定，也不拿 Mac 的位模式当作 iOS 标准。仍沿用设备组完整身份、相机和整窗检查。low 没有与截图同时的姿态回读，start 与 gate 一致也不能代替该帧。停稳、第二杆开打及结束均独立比较当下完整状态，绝不重设，失配就保留混杂。

## Mac 自检

[验证入口](verify.py) · [测试桩](check.swift.in) · [首次失败](../../../output/local-test-runs/c8e37b9dc0234c4d9ae9a2f391fefd64/evidence/command.log) · [通过日志](../../../output/local-test-runs/52b49a8e395340c2b72e8cd9471d6b0d/evidence/command.log) · [位值](../../../output/local-test-runs/52b49a8e395340c2b72e8cd9471d6b0d/evidence/witness.txt)

- 两份文件无模糊正反应用、原摘要还原、重复注入拒绝、DEBUG/非 DEBUG 语法解析通过。首轮测试桩直接相加 iOS SCNVector3 编译失败，改为显式中点，补丁未变。提取真实分支、原积分器和选择夹具，iOS SDK 片段类型检查通过。未构建完整 App。
- Mac 两个独立进程分别使用两侧原 args 加唯一开关。真实 SCNNode 上各命中一次，初始矩阵 16 个值逐位相同。场景和控制器外围用最小替身，速度分量在 Mac 桩中用 Float 对齐 iOS。验证了无开关、非 DEBUG、错误页面、非零杆、缺键、坐标变一位、重复标志、未消费退出和后续重摆。另有[合成记录检查](test_pair.py)，一组匹配、七种反例均符合预期。
- 同一初始姿态、角速度从 (24,0,0) 线性转到 (0,0,18)，一次 1/30 秒与经同一中点的两次 1/60 秒得到不同终态。两进程各自结果可复现。这是原积分器的分步反例，并非 W93 的真实角速度。没有改变播放来追求一致。未验证真机完整场景、最终像素、跟手、功耗或温升。
