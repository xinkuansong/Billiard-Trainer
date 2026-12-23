# R40 · 原生 SCNView 能带回多少直绘响应

2026-12-15　[架构 v1.1](../ARCHITECTURE.md#6-迁移路线) · [R37](../lifecycle37/README.md) · [R38](../cadence38/README.md) · [复算](slots.py) · [逐笔结果](slots.json)

**保留原生，暂不送新宿主或事务补丁给设备线。** 在已有 A16 原生取景与显示时钟下，部分输入有机会提前一帧。没有找到同时让完整求解更早开始、正确机位与完整轨迹更早同屏、并缩短取景后等待的安全改法。W91 的方向响应不能直接搬回。这个判断针对现有接口和测量，不代表 SCNView 存在固定延迟下限。正式 W30、原生候选 R29/R32、实时求解与播放时钟均未变。

## 同笔差距在哪里

只读 [W89 原生](../../../output/local-test-runs/7f734fc3de7e4ac28233630103c48c00/evidence/3/state.json)、[W91 快速输入](../../../output/local-test-runs/c3cb4180329d44c4ada559ee25483bb1/evidence/3/state.json)、[W92 原时刻投递](../../../output/local-test-runs/7e2026fecfb140f4b1ad08f1335ba3d1/evidence/3/state.json)。核对归档摘要、64 笔序号、代次、方向、意图、增量与模型相机位置，沿用 [W89](../../performance-audit-20261209/implementation/w89/display.json)、[W91](../../performance-audit-20261209/implementation/w91/display.json)、[W92](../../performance-audit-20261209/implementation/w92/display.json) 的命中判定。用原生同线程 will、did、后续唯一取图及正回执，或直绘同序号记录，反查每个真实呈现时刻。取景点为观察器取得 presentation 引用后的 will 记录，既非渲染器开始，也不是能够改写该帧的时限。

每行仅取两个版本都命中的相同笔。时间为毫秒，前两列为各自中位，后三列为逐笔原生减直绘的**平均差**。只有后三列可按前后两段相加，舍入差保留。

|比较项|共同笔 / 64|原生中位|直绘中位|输入到取景差|取景到实显差|总差|
|---|---:|---:|---:|---:|---:|---:|
|W89 与 W91 方向|62|92.54|44.31|18.49|27.46|45.95|
|W89 与 W91 严格同屏|10|107.10|68.77|14.92|27.80|42.71|
|W89 与 W92 方向|63|92.38|36.02|19.61|34.53|54.15|
|W89 与 W92 当代完整轨迹，不限机位|64|110.47|66.51|19.17|29.67|48.84|
|W89 与 W92 严格同屏|33|107.45|66.47|17.16|30.68|47.84|

**限制**　原生、快输入、重放三组各自严格同屏 61、10、34 笔。W91 少四个独立解，W92 有一笔方向未命中，七次反向严格同屏只过两次。W92 投递偏差 P95 5.66、最大 8.17 ms，未过事前 4/8 ms 条件。参见[设备线机位复核](../../performance-audit-20261209/implementation/DAILY-3D-WAVE92-20261215.md)。上表用于分段，不能当严格等负载因果差或手指到屏幕延迟，更不能用十笔幸存样本推荐 W91。

**原生取景以后的差距更大。** 在 61 笔原生严格同屏中，59 笔取景时已取得但未显示的旧帧为 3，另两笔为 2。W92 的 34 笔都是 1。原生在 will 和 did 后才等取图，直绘在读取前已取到图。该段差值含取图位置改变、前面已经排好的显示、编码和呈现，不能归为某个 GPU 函数。原生 59/61 笔同屏读取还早于本笔整个主线程交付函数退出。用函数结束推断轨迹何时首次可见会漏判。

## 新判别 · 固定原生真实显示机会

对每笔只看 W89 已有严格命中。找一张实际更早显示的原生图，要求其取景不早于假设的就绪时刻、严格早于下一笔或松手。没有更早图则保留原来的回执，原来未命中的仍失败。每项内检查没有重复分配。**这是乐观的时间条件，不是替换画面**，不保证当时事务、杆身、相机、轨迹和渲染器都可安全消费。新旧版本的时间只比较相对各自实际输入的偏移。没有修改旧帧或输出预测画面。

|保持 W89 取景和实显时刻，分别假设|存在提前机会|原回执和可用早帧择早的中位 ms|
|---|---:|---:|
|方向，输入瞬间已就绪|60/64|72.62|
|方向，以 W92 对应笔的同步返回偏移代入|36/64|82.10|
|同屏，整套结果在输入瞬间已就绪|61/61|71.19|
|同屏，保持原生求解入队，后续耗时按零算|48/61|96.09|
|同屏，维持实际求解完成，立即可见|1/61|110.47|
|同屏，保留原生入队，仅代入 W92 入队到轨迹事务返回的用时|1/61|110.47|
|同屏，代入 W92 入队偏移，保留原生工作时长，写回最早在原生输入退出后|7/61|110.25|
|同屏，完整代入 W92 从输入到轨迹事务返回的偏移|40/61|93.09|
|同屏，完整代入 W92 从输入到整笔写回退出的偏移|31/61|100.29|

最后两行把整段速度当作已获得，**不能用作收益估计**。没有假设 W92 的失配机位也能通过严格判据。原生和 W92 的求解入队中位在输入后 23.63 / 8.19 ms，入队到工作结束 10.80 / 11.82 ms。问题在能否更早取得正确的当笔输入并完成写入。分别只移植较早入队或较快写回，均不足以明显改变同屏中位。真实[发起路径](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2617)仍要经过主线程、预览时钟、在途任务和[当前选球与控件](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2799)检查。不能提前假定输入、直接启动另一个解，或延迟相机等解。

把条件再放到物理上不可能的零工作，按两边共同命中的笔取原生输入后第一张有回执的取景。W92 的 63 笔共同方向中，62 笔的这个原生时点仍比直绘实际显示晚。33 笔严格同屏中也有 27 笔仍晚。要接近直绘必须改变原生取景或其后已排队的显示。固定时钟推演不能排除改变整个流水后的改善。

## 是否能在渲染回调里抢回这一帧

[W89 的记录点 97](../../../output/local-test-runs/f90adda3a04e4606884fc87be907291d/evidence/time.patch#L440) 位于模型相机写完、调用 commit 之前。以此刻为假想就绪点有 56/64 笔存在较早取景。逐帧查到 **56/56 都在同步输入尚未退出时已完成该帧取图**。标记至 will 的中位仅 0.0356 ms，输入退出还比取图返回晚 0.0764 ms。[will 探针](../../../output/local-test-runs/f90adda3a04e4606884fc87be907291d/evidence/r33-pool.patch#L69) 在读取相机与根节点 presentation 引用之后才打点。不能把这个差值当作回调可用时间。到本笔相机事务发起前仍未准备好的同笔完整解，也不能靠改写相机让它同帧出现。

- Apple 的[渲染循环](https://developer.apple.com/documentation/scenekit/scnscenerendererdelegate)与[更新回调](https://developer.apple.com/documentation/scenekit/scnscenerendererdelegate/renderer%28_%3Aupdateattime%3A%29)允许在更早阶段修改当前展示树。W89 缺这些回调进入时已具备完整同笔状态的证据。即使完全放宽到更晚的 will，保留实际求解完成时间也仅 1/61 有机会。
- 本机 iPhoneOS 27.1 SDK 的 SCNSceneRenderer.h 第 359–376 行对约束后和 will 回调提到直接写展示树，但 Apple 的 [willRenderScene 专页](https://developer.apple.com/documentation/scenekit/scnscenerendererdelegate/renderer%28_%3Awillrenderscene%3Aattime%3A%29) 明确对修改 SceneKit 对象的结果不作定义。不能把写提交中的相机、球杆或轨迹复制到该回调，更不能与主线程相互等待。
- [SCNView](https://developer.apple.com/documentation/scenekit/scnview) 保持框架控制的渲染循环。[nextDrawable](https://developer.apple.com/documentation/quartzcore/cametallayer/nextdrawable%28%29) 在池满时会等待。[SCNTransaction](https://developer.apple.com/documentation/scenekit/scntransaction) 的事务提交和实际显示是两个事件。未找到能在原生视图每次进入场景前保证取到本次 drawable、又让框架只消费该张的公开接口。没有把回调次序或不可见的系统合成截止当作接口保证。

## 停止条件和剩余选择

- [W33](../../performance-audit-20261209/implementation/DAILY-3D-WAVE33-20261212.md)、[W37](../../performance-audit-20261209/implementation/DAILY-3D-WAVE37-20261212.md)、[W47](../../performance-audit-20261209/implementation/DAILY-3D-WAVE47-20261213.md) 已覆盖唤醒、更新回调内提前取图和局部刷新。[W88](../../performance-audit-20261209/implementation/DAILY-3D-WAVE88-20261214.md) 减到两张时拖瞄约 20.6 Hz。保留三张及原生时钟。
- [W31](../../performance-audit-20261209/implementation/DAILY-3D-WAVE31-20261212.md)、[W77](../../performance-audit-20261209/implementation/DAILY-3D-WAVE77-20261214.md)、[W89](../../performance-audit-20261209/implementation/DAILY-3D-WAVE89-20261214.md)、[W90](../../performance-audit-20261209/implementation/DAILY-3D-WAVE90-20261214.md) 已分出视线和提交的两处等待。改隐式提交、重排视线或省一处读取未兑现整体手感。[W74 预测重叠](../../performance-audit-20261209/implementation/w74/overlap/README.md) 还有改选及交付语义问题。
- [W52](../../performance-audit-20261209/implementation/DAILY-3D-WAVE52-20261213.md)、[W74](../../performance-audit-20261209/implementation/DAILY-3D-WAVE74-RESULT-20261214.md)、[W79](../../performance-audit-20261209/implementation/DAILY-3D-WAVE79-20261214.md)、[W81](../../performance-audit-20261209/implementation/DAILY-3D-WAVE81-20261214.md) 和 [W82](../../performance-audit-20261209/implementation/DAILY-3D-WAVE82-20261214.md) 的实际呈现、起手、合成缓存和事务反例仍成立。R38 已排除单靠压队列重现原有唤醒。
- 原生若有新证据，优先证明**合法的场景读取前**已经有安全的同笔完整状态，同时保留每笔实时更新和最终提交，或证明框架有可控的取景后排队变化。只缩短局部调用、改投递节奏、跨笔覆盖、重置相机或放宽 1–2 个浮点刻度都不接受。没有满足条件的新机制，本轮不投实验包、不申请设备。功耗线继续按[实际工作量](../../performance-audit-20261209/implementation/DAILY-3D-WAVE94-20261215.md)独立对齐，未获得节电或温升结论。

在仓库根目录运行 `python3 -B tasks/render-sustained-20261212/native40/slots.py | cmp - tasks/render-sustained-20261212/native40/slots.json`。输出时间单位为毫秒，direction / anyPose / samePose 分别为方向、当代完整轨迹及严格同屏，bounds 是原时钟的必要条件，cameraEdge 为相机提交前时点检查，perArm 按各自全部有效样本统计。
