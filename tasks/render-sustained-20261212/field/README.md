# 固定双灯共用一张光照表，暂不推广

2026-12-12 · [持续渲染方案](../PLAN.md) · [W27 抓帧与 W29 对照](../w27/README.md) · [W30 实际接入记录](../../performance-audit-20261209/implementation/DAILY-3D-WAVE29-20261212.md)

**结论**　共用计算可以跨两条材质路径复用，收益却集中在解析光照的台呢近景。六组完整材质对照仅一组超过筛选线，且有像素变化。保留现有 W30 和 B3。此次未修改 App、画质设置或设备分流，不安排手机轮次，也不根据镜头远近切换材质。

## 解决的具体问题

- [当前装配](../../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L539)由页面、运行能力和材质身份决定。[W30](../../../CuePhys/Core/Scene/StaticClothIrradiance.swift#L242)对每日清台、明确不支持 32 位浮点过滤且命中 W8 的 16 槽源码使用 W29 保序裁剪，输出 SHA 为 8c41d791…，无机型名判断。它仍逐片元算矩形积分。
- [C1](../../../CuePhys/Core/Scene/StaticClothIrradiance.swift#L43)在能过滤 RGBA32Float 时可以预存双灯积分。B3 完整源还包含 LTC 高光与库边处理。新方案只去掉固定漫反射对 32 位过滤的依赖。[Apple Metal 能力表第 14 页](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)列出 RGBA16Unorm 的过滤能力。实测设备为 Apple M5 Pro，未在不支持 32 位过滤的设备验证新表绑定，不能推定所有 GPU 的性能。LTC 和[库边资源条件](../../../CuePhys/Core/Scene/MobileRailAppearance.swift#L25)照旧。
- 读取当前 StaticClothIrradiance-v1.bin 的 32,768 对积分向量，保留 64×32×16 的 X/Z/Y 顺序、世界坐标、法线、半格采样、灯组和增益。两灯等强且都完全位于切平面上方时，先存两向量均值，各分量按全域最小值和跨度量化到 16 位，着色时一次三线性采样后解码，再与当前法线点乘。越界及跨切平面的点仍调用该条路径自己的积分函数。球位、球影、8/64 采样、高光、库边及抗锯齿都保留。
- **合并的条件**　原公式是两次点积各取绝对值再平均，需要验证同号。在世界坐标中，Y 向上，X 沿桌长，Z 沿桌宽，单位米。以每个体素顶点的向量为方向，从其相邻单元的极端位置投向 Y=3 的灯面，交点均在两灯组成的大矩形内。两张原表在 X/Z 方向的最小内边距分别大于 1.499/0.548 米，解码后大于 1.523/0.965 米。固定方向时交点随起点仿射变化，固定起点时向量正组合落在同一凸锥内，所以理想插值满足同号条件。该推导仅适用于本灯组和有效域，浮点运算另做对照。
- 原来两张表的有效数据为 1 MiB，新表 256 KiB。Metal 实际分配由 1,056 KiB 降至 272 KiB。**解析路径原本没有这两张表，改用候选反而新增 272 KiB**。此处只统计漫反射纹理，不能推算整机功耗。试验同时持有两套资源，没有测 App 峰值内存或冷启动。

## 先分开看数值误差

复用 [11 月五组真实像素和独立边界输入](../../render-activity-20261113/C1-R7-COMPACT.md)，逐份核 SHA。每组输入只冻结一次，分别跑 Metal safe、fast 两种数学模式。516,599 个实际样本中 503,856 个命中，32,768 个边界样本中 3,023 个命中。各变体命中一致，两种模式下所有回退点 RGB 逐位一致，无非有限值。该测试使用 W8 原积分作为解析参考，与 B3 对应部分相同。W29 用自己的积分回退做后面的完整材质对照。

| 实际输入对照 | 最大绝对照度差 | 最大相对差 |
|---|---:|---:|
| 解析与原 C1 | 0.00127459 | 0.026038% |
| 原 C1 与合并后单张浮点表 | 0.00000143 | 0.000031% |
| 单张浮点表与量化后解码回浮点的表 | 0.00002003 | 0.000701% |
| 解码回浮点的表与直接过滤 16 位表 | 0.00002813 | 0.000991% |
| 原 C1 与最终候选 | 0.00004292 | 0.001569% |
| 解析与最终候选 | 0.00129032 | 0.026266% |

仅当左侧照度绝对值大于 0.001 时计算相对值。每行取各输入各通道最大值，不能相加。边界组解析与候选最大相对差 0.029130%。主要误差来自空间插值，量化和解码又带来少量变化。不能归为浮点无损。

## 完整材质对照

复用原生 macOS SceneKit 桌模与台呢、HDR、4×MSAA、1400×800、BGRA8 sRGB，固定相机和曝光。低机位与近景用两个球的遮挡输入，散台用 16 个，保留球影但不绘制球体。每组检查第 0、3、5 三个球位状态。用着色标记确认新纹理进入程序，用球位变化确认接收面在更新。全部 18 对画面 A/A 零差，A/B 每通道最多差 1 级。只检查该夹具的离散帧，不能据此判断连续闪烁或真实页面体验。

| 当前路径与镜头 | 原版 / 候选 GPU ms | 配对节省 | 筛选线 | 每帧变化像素范围 | 第 0 帧对照 |
|---|---:|---:|---:|---:|---|
| W30 解析 · 低机位 | 0.4438 / 0.4315 | 2.67% | 23.15% | 1026–1039 | [原版](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/W29-single-low-a.png) · [候选](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/W29-single-low-b.png) |
| W30 解析 · 近景 | 0.9327 / 0.8244 | 11.83% | 5.00% | 12362–12519 | [原版](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/W29-single-near-a.png) · [候选](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/W29-single-near-b.png) |
| W30 解析 · 散台 | 0.4905 / 0.4892 | 0.70% | 8.49% | 1585–1745 | [原版](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/W29-scatter-overview-a.png) · [候选](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/W29-scatter-overview-b.png) |
| B3 光场 · 低机位 | 0.4795 / 0.4799 | -0.07% | 5.11% | 13–18 | [原版](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/B3-single-low-a.png) · [候选](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/B3-single-low-b.png) |
| B3 光场 · 近景 | 0.6968 / 0.6852 | 1.66% | 5.00% | 138–164 | [原版](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/B3-single-near-a.png) · [候选](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/B3-single-near-b.png) |
| B3 光场 · 散台 | 0.5199 / 0.5124 | 0.50% | 5.00% | 23–27 | [原版](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/B3-scatter-overview-a.png) · [候选](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/B3-scatter-overview-b.png) |

每次切换预热 3 帧，测 6 个球位状态并取 GPU 命令时间中位数。每组 6 对 AB/BA 交替，首尾各插入一对 A/A。按每对节省率取中位数，与两列独立中位数直接相除不同。借用[总方案 §6.1](../PLAN.md)的筛选线，取 5% 与两倍 A/A 绝对漂移中位数的较大值，正反顺序都要改善。W30 低机位首对 A/A 漂移达 22.57%，保留在结果中。W30 近景两种顺序分别改善 12.28% / 11.31%，最大变化像素占全帧 1.12%。以上来自单次 Mac 离屏作业，未测独立多轮、真实显示、功耗或温升。

**后续优先级**　沿用性能会话对 W30 的现有验收，不重做 W27–W30。只有新证据表明真实慢帧常处于台呢大面积近景，且主要成本仍是固定漫反射时，才重开该候选。默认第三人称若仍超预算，先拆分动态高光与球影的剩余成本。第一人称查询等待单独处理。没有支持跨场景受益的证据，不把本轮节省比例叠加到真机数字。

## 证据与复核

[生成和身份校验](run.py) · [数值核](check.metal) · [Metal 执行](probe.swift) · [误差分析](summarize.py) · [场景装配](scene.py) · [完整材质测量](scene.swift) · [汇总校验](audit.py) · [配对结果](result.json)

[输入及变体 SHA](../../../output/local-test-runs/6afd9da8d4d94a03ab24c542c8b11de0/evidence/manifest.json) · [逐组误差](../../../output/local-test-runs/6afd9da8d4d94a03ab24c542c8b11de0/evidence/report.json) · [场景及资源 SHA](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/input.json) · [图像差异和逐帧时间](../../../output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence/scene.json)

原型限定 W8、W29、B3 已归档的完整源，验证文本修改可逆，重复应用、32 槽或源码变化会拒绝。未接入 App 资源分配、失效、切换和恢复流程。以下命令仅复核已有结果，保留原始作业路径，不触发 GPU。

```sh
python3 tasks/render-sustained-20261212/field/audit.py \
  output/local-test-runs/6afd9da8d4d94a03ab24c542c8b11de0/evidence \
  output/local-test-runs/5a1729d219f345d6a9df65778f8752df/evidence
```
