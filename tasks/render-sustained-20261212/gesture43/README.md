# R43 · 低位调瞄时，已返回的轨迹为什么还要再摆一次杆

2026-12-15 · **定位到可重复触发的等待，拒绝把两次杆向直接合并。** 原生满桌连续 64 笔中，输入和求解回传分别从两个数值路径得到杆向。离线按现有浮点步骤还原，39 笔末位有变化。W89、W90、W97 A 的 38 次和 W97 B 的 39 次二次视线检测，都落在这些笔号上。其余笔没有同类命中。严格保持输入时和回传时方向的共同条件下，候选可安全消掉的二次查询为 0。现有原生相机、求解、画面、交互及发布路径均不变。

[主线程分析](review.py) · [逐笔结果](review.json) · [单一杆向离线原型和反例](shaft.py) · [方向位型和画面证据](shaft.json) · [显示边界](../prefetch42/README.md)

## 从用户看到的新方向开始

[W51 原生](../../../output/performance-daily-wave51-20261213/gesture/native.json)和[同次直绘](../../../output/performance-daily-wave51-20261213/gesture/direct.json)各是一段 XCUITest 系统手势。[打点](../../performance-audit-20261209/implementation/w51/gesture.patch#L7)从识别器动作到自由瞄准处理完成时记下的时间，早于读取机位和其余收尾。每次动作都有一个方向更新，结束回调单列。用原有[机位回执关联](../../performance-audit-20261209/implementation/w51/events.py)复核，不能推断完整轨迹。

|旧系统手势|更新 / 松手前确认新方向|进入 pan 到更新完成中位|更新完成到下次 pan 中位|进入 pan 到方向实显中位|
|---|---:|---:|---:|---:|
|原生|27 / 25|33.04 ms|17.25 ms|115.37 ms|
|直绘|79 / 71|0.64 ms|16.01 ms|53.85 ms|

原生 1,536.85 ms 手势中，942.80 ms 花在 pan 到更新完成，855.10 ms 与取图重叠。直绘这段工作合计 56.59 ms，仍有 47.89 ms 与取图重叠。重叠占比不能证明阻塞。两次输入不同，W51 的机位、求解与当前包没有做跨版本等同。原生新方向间隔中位 50 ms，普通帧仍可以接近 60 Hz。系统识别器开始和触摸采样是不同起点。

当前真实入口从[手势与反向末笔](../../../CuePhys/Core/Scene/AngleSceneView.swift#L2192)经[页面闭包](../../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L1206)到[当前方向](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2103)。固定测试的 [move47](../../performance-audit-20261209/implementation/w47/Replay.swift#L19)从换算后开始。两者都走当下的摆杆、物理预览和相机。手势额外处理触点、轴锁、反向与结束，不能把固定测试当真手指时间。

## 哪一段能拖住下一笔

[W89](../../../output/local-test-runs/7f734fc3de7e4ac28233630103c48c00/evidence/3/state.json)、[W90](../../../output/local-test-runs/91652a029f0e4da1950fcdf276f53f82/evidence/3/state.json)、[W97 A](../../../output/local-test-runs/13dd76dcbf474050aca1e4aaea3c623d/evidence/A/state.json)、[W97 B](../../../output/local-test-runs/13dd76dcbf474050aca1e4aaea3c623d/evidence/B/state.json)只读原件。四段各有 64 笔同序角度、方向、意图和机位。W90 省了无选球动画时的展示杆姿读，W97 B 已在样式入口回退。原有启动差异、球序、同屏失败和供电门槛按各批保留，不作版本间收益对照。

只检查有下一笔的 63 段。按[原驱动](../../performance-audit-20261209/implementation/w85/Run.swift.in#L186)从记录结束加 32 ms 到下一笔实际进入，统计该区间内上一解仍占主线程的交集。下表后 5 列均为累计毫秒，轨迹提交返回后的区间含右侧两项。杆姿前段还包括上下文、打点和动作处理。二次查询只计 87→88，未把相机提交时间也算进去。

|记录|新方向实显间隔中位|脚本到点到进入|其中与上一解交付重叠|其中轨迹提交返回后|其中至杆姿更新入口|其中二次视线|
|---|---:|---:|---:|---:|---:|---:|
|W89|83.33|1529.00|1184.40|1146.48|451.28|636.22|
|W90|66.66|1137.99|723.75|702.71|0.22|636.01|
|W97 A|83.33|1626.51|1344.94|1322.85|457.39|805.12|
|W97 B|83.33|1892.98|1582.53|1541.55|507.06|925.39|

W90 的 38 笔重查组贡献 704.49 ms 交集，其余 25 笔合计 19.25 ms。可见去掉一次无消费者读取后，剩余时间仍集中在重查组。固定输入自带 32 ms 休眠，晚进入还受任务唤醒、其他工作和本轮测量影响。上表不能折算为可省毫秒，也不能用新方向实显间隔替代单笔延迟。[W90 原验收](../../performance-audit-20261209/implementation/DAILY-3D-WAVE90-20261214.md)未通过，保留起步、慢间隔及末笔。

## 单一杆向原型为什么拒绝接入

尝试在不改变物理输入的情况下，让当前预览和求解回传只摆一次杆。离线原型先检查两端方向能否完全相同。若不同，选任一端都改变另一端，直接拒绝。若相同，只表示这一个必要条件成立，仍须保留其他姿态和状态校验。

1. [旋转后方向](../../../CuePhys/Core/Scene/AngleSceneCalculator.swift#L1017)直接给[即时杆姿](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2783)和 [P01 手瞄](../../../CuePhys/Core/Scene/CameraRig.swift#L1373)，同时保留手势原始方向供下一笔累积。
2. 真实解先调用 [canvasDirection 和 sceneDirection](../../../CuePhys/Core/PositionPlay/PositionPlayShotSolver.swift#L156)，先用 Float 再用 Double 求单位向量，回到 Float。[simulateFree](../../../CuePhys/Core/Physics/ShotPredictor.swift#L626)再次归一并[保存杆向](../../../CuePhys/Core/Physics/ShotPredictor.swift#L688)。[cueStrikeDirection](../../../CuePhys/Core/Scene/TrajectoryRenderer.swift#L6)以 hypotf 归一。[结果交付](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L3025)先装轨迹，再按这个结果更新杆姿。不可修改物理输入或拿旧解复用。
3. [updateCuePose](../../../CuePhys/Core/Scene/CameraRig.swift#L1527)已有 shot 相等时的短路。方向不同会进入 [updateShot](../../../CuePhys/Core/Scene/P01CameraMotion.swift#L601)，可能重置低位抬升、执行[可见高度求解](../../../CuePhys/Core/Scene/P01CameraMotion.swift#L403)，并在变换不同时再次提交。即使杆模型的[归一化](../../../CuePhys/Core/Scene/CueStick.swift#L495)相同，原始方向仍传入相机。

|原件|推算方向发生变化|真实重新查视线 / 线数|二次相机提交|同笔先后有不同机位的正回执|
|---|---:|---:|---:|---:|
|W89|39|38 / 2026|33|8|
|W90|39|38 / 2026|33|10|
|W97 A|39|38 / 2026|33|9|
|W97 B|39|39 / 2084|33|8|

前三段的第 1 笔交付时已进入下一笔，保留[旧代只装参考的分支](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2854)。W97 B 第 1 笔确有重查。四段 256 笔输入的原始场景方向能全部还原已录的 Double 意图。末端方向按源码舍入步骤推算，未从真机直接读取中间位型。39 笔差异中 36 笔连模型归一方向也不同。用 W51 原生 27 个实际手势方向代入当前算式，7 个预计不同，其中 6 个模型方向也不同。该项只检验输入分布，不能假定旧包实际完成了这些回传。

末列要求先在交付开始前读到原机位，再在交付结束后且下一笔进入前读到不同机位和当代完整可见轨迹，will/did 一致且两张有序实显。沿用 [R33 完整组判据](../direction33/inspect33.py#L4)。读取时段没有覆盖所有笔，未观察到差异不能当作等价。见证中的位置分量最大相差 1–2 个 Float 刻度。没有放宽原严格同屏判定，也没有证明肉眼可辨、画面跳动或错误解。

**反例**　W97 A 第 51 笔的即时方向位型为 [3209928693, 3205500228]，回传重建为 [3209928694, 3205500229]。仅看杆模型的归一化结果会判相同。真机却重查了 58 条视线，第 287 张相机位置 [1074764297, 1064723244, 1064728105]，第 288 张已读到本代完整轨迹，位置变为 [1074764298, 1064723244, 1064728106]。两张都实际显示。原严格同屏仍记失败。这个反例也阻止了只按杆模型相同跳过相机。

## 取舍和唯一缺口

停止把两次方向合并，不改量化、不改物理归一、不跳过第二次实际遮挡。用户可见的方向变化和实时反馈都保留。当前没有证据让这条优化在原口径下安全接入。

若后续已有正常低位系统拖动验收，唯一值得补的是**同一条真实输入上的触摸采样、回传和显示时序**。保留实际触点采样时间、事件到达与 pan 开始、换算后有效增量、投递代次、回传方向位型、87→88 与提交、R33 的完整轨迹和首次方向回执。含一次明确反向和真实末笔，不注入 32 ms 间隔，不用上一解替代。只有当下一有效触点已采样却要等上一解的二次摆杆结束才能进入，并且这一段跨过其可用显示周期时，才有证据把真实拖动反馈的下一项落在交付阻塞。W51 缺同代回传，W89/90/97 缺逐触点时钟。无需再跑同一 64 笔或为本项单开机时，不混入电热包。

本目录运行以下只读复算。脚本也校验原件摘要、意图漂移、零向量和非平面向量反例。未编译、未上设备，未修改产品和其他组的目录。

```sh
python3 -B review.py | cmp - review.json
python3 -B shaft.py | cmp - shaft.json
```
