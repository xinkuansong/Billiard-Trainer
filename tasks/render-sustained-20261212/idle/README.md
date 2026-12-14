# 连续调度结束后的绘制来源

2026-12-12 · [总方案](../PLAN.md) · [事前条件](PLAN.md) · [交互时间轴](timeline.html) · [18 项记录](results.json) · [旧记录分段](release.json)

**优先研究松手时能否保留已经生效的那份轨迹。** 独立场景的一次节点变化足以产生一串额外绘制，禁用动作或把事务动画时长设为零仍然出现。旧业务记录的四次松手前均有已应用且绘制过的解，松手后又求解和重建了一次。尚缺两份输入完全相同的证据，继续沿用生产逻辑。

## 1. 排除单纯触摸和空闲设置

独立的 UIKit 小程序只含一个 SCNView、相机、盒子、手势和记录器。无球桌、求解器、SwiftUI、额外显示计时器或绘制后唤醒。使用和[上一轮](../tail/README.md)同一台受管 iPad Pro 13 英寸 M4 模拟器，iOS 26.3.1。每个条件一次，固定顺序。两个 UI 测试各 1 项通过，无失败或跳过。计数窗为手势结束或等效程序事件后的 850 ms，绘制按 will 开始计，必须匹配同时间标记的 did。空闲时刻取设置完成回读，并非设定的 55 ms 整数。只观察回调。

| 第一组 · 操作 | 空闲后绘制次数 | 最后 did 距松手 |
|---|---:|---:|
| 程序开始及结束播放，无手势 | 1 | 66.69 ms |
| 直接在 SCNView 拖动 | 1 | 82.95 ms |
| 同级透明视图接收拖动 | 1 | 83.23 ms |
| 直接拖动，停播放时保留 60 偏好 | 1 | 66.70 ms |
| 从头保持空闲，直接拖动 | 0 | 无绘制 |
| 直接拖动，30.60 ms 改一次位置，禁用动作 | 7 | 283.18 ms |
| 直接拖动，位置变化两次，第二次另请求重绘 | 15 | 583.15 ms |
| 无触摸，位置变化两次，第二次另请求重绘 | 15 | 583.56 ms |

第一次改变位置后，绘制前后读到的呈现层 X 均已到目标。后续多次绘制仍为同一个值。旧业务中有 8～9 次额外绘制，本组复现了相近节奏。未查明球桌每一次绘制的唯一责任方。不能从这里推断固定 250 ms 的框架契约，也无法证明某一帧无 GPU 工作。

## 2. 拆开请求重绘和实际节点变化

第二组无触摸。前八项约 30 ms 进行操作，约 55 ms 后停止播放并切至 30 偏好。盒子用容器节点承载。各项间保持同一视图，具体操作与执行顺序见[源码](Mutation.swift)。

| 第二组 · 单独操作 | 空闲后绘制次数 | 最后 did |
|---|---:|---:|
| 仅请求重绘 | 1 | 83.45 ms |
| 位置赋原值 | 1 | 66.71 ms |
| 改位置，禁用动作且事务时长读回为 0 | 7 | 283.51 ms |
| 改位置，无显式事务 | 8 | 300.25 ms |
| 移除旧子节点，换成等价副本 | 7 | 283.64 ms |
| 同一事务中隐藏再恢复 | 7 | 283.62 ms |
| 透明度赋原值 | 1 | 66.62 ms |
| 透明度改变 | 7 | 283.38 ms |
| 松手后 316.59 ms 处仅请求重绘 | 2 | 333.53 ms |
| 松手后 316.74 ms 处仅改位置 | 9 | 583.37 ms |

表中时间均从等效松手算起。最后两项在操作前均已多画 1 次，**操作后分别有 1 和 8 次**。前者没有节点变更，后者没有 App 显式重绘请求。记录器仅拦截视图的两个公开 setNeedsDisplay 入口。回调的直接触发机制仍属框架内部行为。保留迟到更新的唤醒，不建议通过阻断重绘或统一设零动画来解决。单纯去掉同值透明度赋值，当前也缺少减少整串绘制的证据。

## 3. 四次旧手势都已有较新的完整结果

[离线复核](release.py)读取上轮两份原始记录并验证 SHA-256。按同场景、代次、节点身份和渲染时间关联。四次均在最后一次调瞄输入后有新结果成为 current，绘制前后能找到同一代表轨迹节点。松手前已完成 2～3 次这样的绘制。随后没有新调瞄输入，松手又使代次加一。手势脚本在终点停留约 80 ms，快速划完即松不一定满足此条件。

| 旧手势 | 代次 | 前解应用距松手 | 松手到新解入队 | 新解求解 | 求解结束到主线程接手 | 主线程应用 |
|---|---|---:|---:|---:|---:|---:|
| 原版第一人称 | 204 → 205 | −53.87 | 13.88 | 6.55 | 9.97 | 0.88 |
| 候选第一人称 | 184 → 185 | −53.68 | 14.44 | 6.90 | 8.28 | 0.73 |
| 原版第三人称 | 415 → 416 | −59.40 | 11.74 | 4.18 | 5.38 | 0.62 |
| 候选第三人称 | 381 → 382 | −35.57 | 14.83 | 4.16 | 14.39 | 0.98 |

单位均为 ms。四次后台排队约 0.01 ms。第三人称候选中，主线程在 33.39 ms 接手，34.37 ms 应用完成，跨过 33.59 ms 开始的绘制，下一次完整回调到 50.72 ms。主线程接手间隔多约 9.01 ms，是本对样本中差异最大的环节，不能据此确定主线程当时在等什么。之前两版最终相机未严格配对，冻结版本包含后来撤回的 W31 试接。这里不重新比较净收益。

## 4. 回到当前代码的取舍

本轮核对 AngleSceneView、PositionPlayViewModel、PositionPlayModels 与上轮基础清单的哈希一致。现有[手势结束](../../../CuePhys/Core/Scene/AngleSceneView.swift#L880)会进入[桌面拖动结束](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L1932)。实时预览开启时会再发起一次计算，以便追上最后输入。[预览请求](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2482)增加代次并暂时关闭可击球状态。[结果应用](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2832)会更新状态、相机和球杆。[绘制轨迹](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2973)已禁用动画，仍会先清除旧节点、隐藏辅助元素，再绘制和恢复辅助。这些操作在小场景内可以独立引起额外绘制。

**历史设想。** 后续[对照方案](../match/PLAN.md)已收紧范围。保留拖动连续计算、松手补算和状态提交。以下只作为观察条件，不作为复用物理解的许可。

1. 在同一次拖动的最后输入和松手处记录同一份可比较快照。核对整桌键和坐标、目标和袋口、自由方向、袋口瞄点、力度、旋转、选球上下文、预览代次、求解配置、场景与辅助显示版本。现有[匹配显示与预览的方法](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L738)各有用途，单独使用任一方法均不足以允许跳过最后求解。
2. 只复用已成为当前解且可行、有完整终局、没有更新的排队或在途请求、仍对应当前轨迹节点的结果。上一帧预览不可升级为可击球解。保留收起特写、口袋反馈、相机与球杆结束语义。有待处理选择或独立活动则回退。上轮原型只接受松手后新排入的代次，不能直接和复用叠加，需独立核验已有结果在松手后的绘制。
3. 若能命中，再用固定输入对照停留松手与快速松手，检查最终轨迹、可击球状态、最后输入到正确轨迹延迟及绘制次数。只对命中路径做隔离原型，未通过等价性不接入。不动全局超时、机型分支和画质。

本批没有改动或运行正式 App。TP15、16、17、22、29、30 沿用上轮现行约束，TP35 只新增独立机制证据，未做页面复验、真机呈现、热量或耗电验收。

## 证据和复核

- 第一组有[测试摘要](../../../output/local-test-runs/7af397e5ed614aed8ace27ccdce96f3b/evidence/summary.json)、[事件](../../../output/local-test-runs/7af397e5ed614aed8ace27ccdce96f3b/evidence/events.json)、[实际源码](../../../output/local-test-runs/7af397e5ed614aed8ace27ccdce96f3b/evidence/Probe.swift)和[首次卸载](../../../output/local-test-runs/7af397e5ed614aed8ace27ccdce96f3b/evidence/cleanup.json)。
- 第二组有[测试摘要](../../../output/local-test-runs/23647ad32e9141bea659c2ccad987c6a/evidence/summary.json)、[事件](../../../output/local-test-runs/23647ad32e9141bea659c2ccad987c6a/evidence/events.json)、[实际合成源码](../../../output/local-test-runs/23647ad32e9141bea659c2ccad987c6a/evidence/Probe.swift)和[卸载](../../../output/local-test-runs/23647ad32e9141bea659c2ccad987c6a/evidence/cleanup.json)。
- [首次清单读取](../../../output/local-test-runs/3fba32feeea54817b47410566dc45050/evidence/command.log)因格式失败，改用 plutil。[第二组首次预检](../../../output/local-test-runs/fe8444f78c70432c93995050f2374079/evidence/command.log)检测到重启后旧包名仍在，[保留当时读数](../../../output/local-test-runs/23647ad32e9141bea659c2ccad987c6a/evidence/prior.json)，另用独立包名。两次均未开始编译和执行手势。两个失败工作区均已按登记完成回收。两次成功测试各自回收工作区。最后又在独占租约下重启并[核对两套安装](../../../output/local-test-runs/63be2d5f31a64afd89146d2765e1305f/evidence/verification.json)，列表和容器查询均未发现四个实验包，已归还并关机。

在仓库根目录只读复核，无需重新测试。

```sh
set -eo pipefail
d=tasks/render-sustained-20261212/idle
python3 "$d/analyze.py" output/local-test-runs/7af397e5ed614aed8ace27ccdce96f3b/evidence output/local-test-runs/23647ad32e9141bea659c2ccad987c6a/evidence | cmp - "$d/results.json"
python3 "$d/release.py" | cmp - "$d/release.json"
```
