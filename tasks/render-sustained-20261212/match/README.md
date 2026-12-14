# 拖瞄结束时的轨迹对照

2026-12-12 · [总方案](../PLAN.md) · [事前范围](PLAN.md) · [前一批独立场景](../idle/README.md)

**长期约束**　拖动过程中照常连续计算，保持现有输入、更新节奏、交互和视觉反馈。松手时保留原有补算、计算态、提交和控件解锁。只研究新结果提交后能否减少重复绘制工作。

## 结论与优先级

**结束用上一份解替代松手补算的研究。** 两次快速松手时，旧的已提交解均未预测到 2 号球落袋，新解均有 2 号球进入 pocket_3 的事件。这是有明确行为影响的反例。停留后再松手也只有一例所观察的物理字段全部一致。四次中没有一例满足连障碍球传入顺序也严格相同的条件。未采用任何降频、跳算或缓存。

**降低松手节点复用的优先级。** 这四段拖动期间共进入轨迹绘制 191 次，松手后各 1 次。唯一观察字段相同的一次，松手轨迹重建本身耗时 0.3662 ms。保留节点还要比较真实线段和显示参数。没有证据证明值得为此改动生产逻辑或增加比较开销。耗时仅为方法起止间隔，不包含对未来帧数或耗电的估算。

## 四次手势

| 机位和手势 | 最后输入距松手 | 已提交 / 松手时 / 新代次 | 拖动输入 / 求解完成 | 新轨迹首次完整绘制 | 观察结果 |
|---|---:|---|---|---:|---|
| 第一人称停留 | 83.36 ms | 203 / 203 / 204 | 200 / 72 | 36.41 ms | 意图相同，结果存在微小差异 |
| 第一人称直接 | 0.47 ms | 274 / 275 / 276 | 71 / 24 | 49.25 ms | 仍有待处理输入，2 号球落袋预测变化 |
| 第三人称停留 | 83.29 ms | 485 / 485 / 486 | 209 / 71 | 35.84 ms | 观察字段相同，障碍球顺序不同 |
| 第三人称直接 | 0.28 ms | 548 / 556 / 557 | 70 / 24 | 35.84 ms | 已提交解与现场节点也不一致，2 号球落袋预测变化 |

均为横屏每日清台 selection 五球、完整轨迹、60 帧偏好。各机位先以 110 拖动、停留 80 ms，再以 320 反向拖动、直接松手，采用 XCUITest 的速度参数。手势方向和速度有差异，不能单独归因于停留时间。表中求解完成数为开始拖动至松手之间的 solved 事件数，沿用原来的调度规则。绘制列以手势结束为零点，记录新代次代表节点的 did 观察时间。两次直接松手均仍在计算且有排队任务。旧解是上次已提交的业务结果，不能据此认定用户当时看到了错误画面，也没有实际出杆。

四份[实测样本](fixtures/)对应 [203](fixtures/d24-match-203.json)、[275](fixtures/d24-match-275.json)、[485](fixtures/d24-match-485.json)、[556](fixtures/d24-match-556.json)。[样本复核](review.py)对两次落袋差异做硬断言，并保留另外两组结果的不同。见[逐项差异](witness.json)和[完整分析](results.json)。

第一人称停留时，两份解的球位和击球意图相同，障碍球顺序正好相反，末次碰撞对象由 2、9 变为 9、2。母球 50 个路径点中末 6 点有差异，最大距离约 2.40 × 10⁻⁷ 米，最大停位差约 1.20 × 10⁻⁷ 米。属于极小差异，不能据此声称肉眼可见或有物理故障。[引擎记录插入顺序](../../../CuePhys/Core/Physics/EventDrivenEngine.swift#L931)并[按顺序遍历球对](../../../CuePhys/Core/Physics/EventDrivenEngine.swift#L1264)。顺序是可查线索，观察不足以证明它是全部差异的原因。本轮没有排序或改物理。

## 连续拖动首轮的长等待

[只读交叉核对](overlap.py)了本轮及[上轮两份记录](../tail/README.md)。按同场景、同一渲染时间标记配对 will 和 did。取每份记录首次拖动的第一个 will，比较同窗的相机输入、轨迹绘制、视图和辅助几何更新。下表列最大交叠，单位 ms。

| 记录 | 首轮 will 至 did | 同窗主要主线程操作 | 操作耗时 | 交叠 | 操作晚于 did 返回 |
|---|---:|---|---:|---:|---:|
| 前批原版 | 52.20 | 相机输入 | 42.16 | 41.95 | 0.21 |
| 前批提前退出原型 | 52.91 | 相机输入 | 49.70 | 49.47 | 0.23 |
| 本批只观察 | 58.58 | 轨迹重建 | 52.84 | 52.56 | 0.28 |

本轮其余 190 次拖动轨迹绘制均不足 1 ms。首次异常出现在第一人称开始拖动约 22.38 ms，早于松手。三份记录首拖均在第一人称，不能拆开机位和首次启动的影响。两轮基础版本不同，不做性能增减对照。交叠不是线程栈，也不等同于 GPU 执行或真实丢帧。不能把整段等待计为轨迹本身的 CPU 消耗。见[时序数据](overlap.json)。

[W31 真机记录](../../performance-audit-20261209/implementation/DAILY-3D-WAVE31-20261212.md)有相机查询与提交的锁等待证据，不能代替本次轨迹调用的栈。显示资源交接继续由原性能会话负责。共用的验收指标应同时包括首个绘制区间、输入间隔和同窗不同场景写入的耗时，防止只把等待转移到下一处写入。本研究继续优先考虑同一帧内保持画质的渲染计算，避免重复实机验收。

## 原始行为不能省略

[桌面拖瞄](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L1932)结束会请求最后一次预览。[现有测试](../../../CuePhysTests/PositionPlayFreeAimTests.swift#L3168)明确要求已有完成结果时，手指未松开仍保持控件忙碌，刚松手时显示计算状态，完成后再解锁。这次把用例作为行为约束读取，没有重新运行它。只比较输入或上一份结果就直接返回会违反约束。

## 观察范围

只在[独立副本](run.py)中增加[只读观察点](Observe.swift)。没有启用上轮的提前退出原型。最后一次业务层有效提交时记录代次、预览期、球台高度、轨迹节点和辅助设置。松手状态更新后、请求补算前保存当时快照，约 950 ms 后再读一次。保留现有相机、求解队列、预测器、轨迹重建和休眠流程。数值比较不设容差。观察器有额外开销，这些时间只用于事件排序。

- 输入按球名检查整桌坐标，逐字段核对 PlannedShot，包括目标、袋口、力度、旋转、自由方向、选球上下文和袋口瞄点。另比对高度、场景、预览期、辅助和轨迹详略。自由瞄准[按字典枚举顺序构造障碍球](../../../CuePhys/Core/PositionPlay/PositionPlayShotSolver.swift#L73)，[按顺序注入引擎](../../../CuePhys/Core/Physics/ShotPredictor.swift#L655)，球位键值和枚举顺序分列。读取解中保留的字典顺序，未改排序或引擎。
- 对照前后生效解的母球、目标球和额外球路径，碰撞与落袋事件、时间、接触法线和库边编号，最终位置、打点方向、进袋、耗时、终速、库数和相机计划。浮点路径与事件按位比较，意图和球位使用 Codable 数值，计划使用自身相等判定。未认定完整回放记录相等。
- 所有新结果均按本次松手后的求解代次追踪。回执只认该代次的代表节点在同一绘制前后都可见且属于同一场景。核对所有轨迹节点是否仍挂在场景上。节点身份相同与否不能证明网格等价，绘制回调也不等于屏幕呈现。

## 渲染层的限制

[轨迹绘制](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2973)先清空节点和辅助，再区分轨迹详略和提示开关。[实线与虚线的分界](../../../CuePhys/Core/Scene/TrajectoryRenderer.swift#L40)及[首碰球心](../../../CuePhys/Core/Scene/TrajectoryRenderer.swift#L17)依赖记录器的插值状态，单看折线不够。虚线还受相位、线宽、颜色、球台裁剪面与高度影响。[实线](../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L2117)和[虚线](../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L2298)的挂接父节点也可能不同。[目标球路径](../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L2367)还会更新特写数据。不能整段跳过 drawTrajectory 或沿用上一代物理解。

任何后续绘制实验都须保留新解、相机、球杆、假想球、接触点、特写和显示状态。只允许在实际绘制输入等价、同场景同父节点、附件和材质仍完整时保留对应的轨迹线。快速松手、旧解仍在计算、覆盖层切换、显示参数变化、节点失效或取证不全都回到现有路径。

## 证据与复核

受管 iPad Pro 13 英寸 M4 模拟器，iOS 26.3.1。[冻结清单](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/manifest.json)含 4,920 项，快照 47708c50…。单独包名，[改动清单](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/changes.patch)只用于测试副本。[测试摘要](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/summary.json)和[明细](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/details.json)确认 1 个用例通过，0 失败、0 跳过。[原始事件](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/d24-4.json)共 30,045 条，无溢出。[两个实验包已卸载](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/task-install-cleanup.json)，构建工作区回收，租约归还。

核对 8 张原生截图，均为对应机位横屏球桌，拖动前后方向变化可见。手势后均回到静止，杆数不变。未测实际屏幕呈现、功耗、温升或多设备覆盖。

- 第一人称停留 [拖前](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/attachments/32A6F6AF-2A27-4911-8F7D-F1386F1B13A6.png) / [松手后](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/attachments/4F6C04A3-7FA2-4AB1-AA58-03E233EFC3DE.png)
- 第一人称直接 [拖前](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/attachments/970FE3A8-BCFF-4A7F-91E9-BE35CD3D8265.png) / [松手后](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/attachments/25716741-81C0-4760-A6D0-BEBAD1D397F7.png)
- 第三人称停留 [拖前](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/attachments/CCFC2650-6CEE-4C76-9BEB-8CFB024DF773.png) / [松手后](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/attachments/3ABA207B-D550-4A4D-9CD3-7B585B74D773.png)
- 第三人称直接 [拖前](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/attachments/B730F350-FA71-48D1-AE44-62A9EC84C1F3.png) / [松手后](../../../output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence/attachments/7B535607-9E9F-49AB-9301-C00E7858E69E.png)

只读复核，不启动模拟器。第二条命令只需要工作包内的样本和结果。

```sh
set -eo pipefail
d=tasks/render-sustained-20261212/match
python3 "$d/analyze.py" output/local-test-runs/9b01e0b4f1ee49debe609abe56a8e748/evidence | cmp - "$d/results.json"
python3 "$d/review.py" | cmp - "$d/witness.json"
python3 "$d/overlap.py" | cmp - "$d/overlap.json"
```
