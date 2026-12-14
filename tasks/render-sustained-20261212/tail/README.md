# 拖瞄松手后的绘制与休眠

2026-12-12 · [总方案](../PLAN.md) · [后续独立场景与延迟分段](../idle/README.md) · [事前范围](PLAN.md) · [时间轴](timeline.html) · [原版](frames.json) · [候选](trial.json) · [独立对照](comparison.json)

**结论为保留研究，暂不接入。** 两次松手后原版只因期限继续保持活动。等待轨迹绘完再撤销本次续期可提前退出连续调度，之后仍有绘制。两次候选均通过调度检查，严格配对失败，第三人称最终轨迹还晚了一次绘制。详见[逐事件时间轴](timeline.html)。

## 哪些状态延长了渲染

[W24 旧记录](../dynamic/README.md)只证明重复姿态。此次以同一份 4,920 项构建输入分别测试原版和研究候选，快照 0be0051f…，包含 W30 台呢及当时的 W31 相机试接。另一会话随后[撤回 W31](../../performance-audit-20261209/implementation/DAILY-3D-WAVE31-20261212.md)。[核对六个源文件](source.json)，AngleTrainingScene 和 TableFrameReceipt 有变化，AngleSceneView、CameraRig、StaticClothIrradiance 和 PositionPlayViewModel 当时一致。本轮仅用于研究，不能验收撤回后的生产版本。隔离副本使用不同包名。iPad Pro 13 英寸 M4 模拟器、iOS 26.3.1、每日清台 selection、横屏 3D、完整轨迹、60 帧偏好。以真实 UIKit 单指横拖调整瞄准，第一人称向右、第三人称向左。每个版本每个机位各一次。只核主场景手势结束后 850 ms，不把测试前后等待算进窗口。

[原有逻辑](../../../CuePhys/Core/Scene/AngleSceneView.swift#L1258)每次请求把期限设为当前时刻加 0.5 秒。正常松手先经[手势结束](../../../CuePhys/Core/Scene/AngleSceneView.swift#L1811)，再经[退出观察](../../../CuePhys/Core/Scene/AngleSceneView.swift#L878)。实测两次请求均在结束事件的最初 1 ms 内，后一次覆盖前一次，时间不会累加。wakeOnly 控制是否立即重算调度，它仍然重设期限。

为核对[保持活动的条件](../../../CuePhys/Core/Scene/AngleSceneView.swift#L1289)，原版在保留实际判断的同时读出同一组条件。位 0–9 依次为进场回调、横屏接续、内容活动、手势、模式切换、临时俯视、相机过渡、阻尼、期限、上一帧场景动画。独立观察和原决定没有冲突；动画取自绘制线程发布的快照。结论限于所记录的条件，不涵盖所有系统合成、HUD 或异步任务。

| 松手之后的原版观察 | 第一人称 | 第三人称 |
|---|---:|---:|
| 活动判断中仅期限有效（掩码 256） | 32 / 32 | 31 / 31 |
| 主场景开始绘制回调 | 31 | 31 |
| 相机矩阵种数 / 扫到动画的帧数 | 1 / 0 | 1 / 0 |
| 最终解应用结束 | 31.28 ms | 21.93 ms |
| 此后首个能同时核对完整绘制前后代表节点的 did | 34.52 ms | 34.12 ms |
| 最后观察到的视图、几何或轨迹更新结束 | 43.50 ms | 304.12 ms |
| 该更新后的第一个完整绘制结束 | 50.60 ms | 316.73 ms |
| 再往后只剩期限且无动画的候选回调 | 27 | 11 |
| 首次退出活动状态 | 516.49 ms | 516.42 ms |

每次都能关联最后一次求解的请求、返回、应用、3 个轨迹节点的挂接及一个代表节点在 will 和 did 中的对象身份、祖先可见性和所属场景。原版的两次最终解代次分别为 205 和 416。第一帧绘制时最终轨迹尚未到达，不能在手指抬起时无条件停绘。这里的 27 和 11 是保守筛选的观察数，未扣除或推测已隐藏的 GPU 工作。不能将每个回调都视为完全相同的画面。

## 隔离原型

[构建及注入](run.py) · [轨迹观察](Instrument.swift) · [改写范围](candidate.py) · [休眠条件](Gate.swift) · [与原版差异](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/candidate.patch)

只为每日清台正常结束的 P01 水平调瞄建立一次机会。保留其他来源的截止时间，新手势清除本次记录。等待松手后排队、实际应用的结果，按同一场景、渲染视图、求解代次、代表节点、渲染时间和视图修订号核对完整绘制。视图更新令当前回执失效。仅在原调度判断只剩本次期限且没有独立活动时消费它，后续更新在原窗口内请求单次重绘。沿用原始场景动画和休眠唤醒逻辑。未改全局超时、光照、分辨率、轨迹算法、相机或物理。研究版使用单进程观察器与现有诊断点，不可直接作为多场景生产实现。

## 候选结果与未通过项

| 松手后 850 ms 内，原版 → 候选 | 第一人称 | 第三人称 |
|---|---:|---:|
| 调瞄输入次数（松手前后同一次手势） | 201 → 181 | 210 → 196 |
| 最终解应用结束 | 31.28 → 30.37 ms | 21.93 → 34.37 ms |
| 最终节点首次完整绘制回调结束 | 34.52 → 34.54 ms | 34.12 → 50.72 ms |
| 首次退出连续调度的判断时刻 | 516.49 → 51.49 ms | 516.42 → 66.39 ms |
| 总绘制次数（按 will 开始计） | 31 → 11 | 31 → 12 |
| 退出调度判断后才开始的绘制次数 | 1 → 8 | 1 → 9 |
| 最后一次 did | 516.89 → 316.73 ms | 516.68 → 316.75 ms |

- **调度检查通过。** 两次候选均只消费一次本次期限。第一人称在 34.54 ms 已有回执，后续更新使其失效，50.78 ms 重新绘完，51.49 ms 才退出。第三人称 302.19 ms 的视图更新请求单次重绘，316.75 ms 观察到后续完整绘制。恰好与已有节奏吻合，尚不能将这次绘制归因于该请求。两机位间的切换重新激活并回到静止，后续手势正常进入。
- **第三人称晚一轮。** 候选在 33.39 ms 收到求解结果，33.59 ms 开始的那次绘制在 34.01 ms 已结束，34.37 ms 才挂接最终节点，下一次在 50.72 ms 绘完。晚于原版 16.60 ms。此时尚未撤销期限，无法归因于提前停止。单次样本也不能排除观察器或候选开销。后续必须同时约束松手到最终轨迹的延迟。
- **严格配对失败。** 第一人称手势识别起点 X 为 501 和 499.5 pt，终点同为 887.5 pt。第三人称起终点相同。两组累计方向变化分别约 +30.86237°、−30.86237°，各次松手后相机均稳定，但跨版本两组最终矩阵逐位比较均不相同。保留首次坐标断言失败，改为单列调度与严格配对结果，总判定仍为失败。不可用回调次数之差宣称同一画面下的净收益。
- **仍有绘制。** 候选退出后没有观察到主 display link 回调或再次激活，两组在 70–850 ms 各有 8 次绘制，相邻开始时间约隔 33.3 ms。与[空闲帧率上限](../../../CuePhys/Core/Scene/AngleSceneView.swift#L156)相符。第一人称此时没有视图更新，第三人称只有一次。[绘制结束](../../../CuePhys/Core/Scene/AngleSceneView.swift#L2803)会异步触发[空闲检查](../../../CuePhys/Core/Scene/AngleSceneView.swift#L1452)，记录中绘制之后也有检查，但无法反推是检查引发下一次绘制。没有证据支持继续压低全局帧率或关闭空闲唤醒。

## 后续判定

已排查三条随绘制触发的路径。[球影更新](../../../CuePhys/Core/Scene/MobileTableRendering.swift#L255)会比较球的位置与可见性，数据未变时跳过写入。[相机布局](../../../CuePhys/Core/Scene/CameraRig.swift#L533)会比较尺寸和边距。[近景通知](../../../CuePhys/Core/Geometry/AimCloseupCoords.swift#L29)在无观察者或已排队时退出。历史记录只包围调用或记录姿态，没有这些写入与失效的明细，不能把调用次数当成更新次数。

下一步只补退出调度之后的实际变更记录，关联触发来源、主视图请求重绘、绘制前后场景修订和最后轨迹。优先核对第一人称无视图更新时仍出现的 8 次绘制，再用第三人称那次迟到更新检查有无漏绘。若三条路径均没有写入，再查 SceneKit 内部调度。若仍需对照，应固定输入序列和相机终态，保证最终轨迹及时，补快速二次拖动、取消、无轨迹、过期解、独立动画及多场景隔离。缺少可靠回执时保留原期限。只有通过这些条件才交由实机会话验证真实呈现与能耗。本轮未改生产代码，未安装到真机，未跑旧光照、长局或整页矩阵。

TP15、16、17、22、29、30 继承事前范围内的预览、机位、手势、辅助、物理和休眠约束。仅隔离改变正常拖瞄结束的调度。TP35 限于两个机位本次路径，未覆盖的情形保留待验。

## 证据与复核

- 原版 · [测试摘要](../../../output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence/summary.json) · [原始事件](../../../output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence/d24-2.json) · [注入差异](../../../output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence/changes.patch) · [卸载](../../../output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence/task-install-cleanup.json) · [第一人称拖前](../../../output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence/attachments/86A9E321-40B8-4316-8818-87CDE8302F72.png) / [松手后](../../../output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence/attachments/78F48DCA-1463-4170-B6F7-86B88463BF31.png) / [第三人称拖前](../../../output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence/attachments/25AD3882-11CF-4FE8-B233-3D8172C2529B.png) / [松手后](../../../output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence/attachments/6EC36559-F770-43AB-9120-525C69DC3940.png)
- 候选 · [测试摘要](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/summary.json) · [原始事件](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/d24-2.json) · [注入差异](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/changes.patch) · [卸载](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/task-install-cleanup.json) · [第一人称拖前](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/attachments/DDE64113-9FA6-4967-B158-9AB6083BF2B4.png) / [松手后](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/attachments/E079C0ED-2247-4BD4-A877-C70A778B1B83.png) / [第三人称拖前](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/attachments/02DE1ADA-D37E-4856-912E-EB61AE4674C1.png) / [松手后](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/attachments/3EFB99F0-679F-4D1A-83FD-9541BF209201.png)

两个测试各 1 个用例通过，无跳过或事件溢出。[基础清单差异](../../../output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence/delta.json)为空。按最后一次手势结束后 1.25 秒导出的累计事件截取 850 ms，末尾无回调不代表文件提前关闭。8 张原生图按方向检查，两个机位均见球桌、球杆和变化后的轨迹。静态图不能证明过渡中没有闪烁。两套独立包和 runner 已卸载，测试工作区回收，模拟器已关机。

[首次编译](../../../output/local-test-runs/c53a48e956004a7d96ffac2d6f183300/evidence/build.log)因模拟器 SDK 不提供 drawableID 和 addPresentedHandler 失败，未执行手势。后续两版移除了该探针，无法确认真实上屏时间。[首次读图](../../../output/local-test-runs/194fd274464349ebb9d5ede188cb8fe6/evidence/command.log)误以为 PNG 原始宽度应大于高度。改查 2064 × 2752 栅格、测试中舞台横屏断言及显示方向，仅重读附件。

[离线分析](analyze.py)以同场景、渲染时间、求解代次和节点标识配对。调度判断的记录时间取自检查开始，实际记录写在消费之后。[对照](compare.py)用原始写入顺序和同一次 pacingBegin、consumed、decision、pacingEnd 关联首次退出，另验时间落在该区间内，不用时间容差。仓库根目录可只读复核，无需再启动模拟器。

```sh
set -eo pipefail
d=tasks/render-sustained-20261212/tail
python3 "$d/analyze.py" output/local-test-runs/55ab21d898b14c34b35922597cbe4f64/evidence | cmp - "$d/frames.json"
python3 "$d/analyze.py" output/local-test-runs/32a077765f6343e0b86ddc986277aeac/evidence | cmp - "$d/trial.json"
python3 "$d/compare.py" | cmp - "$d/comparison.json"
```
