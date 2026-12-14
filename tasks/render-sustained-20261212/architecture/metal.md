# C · 整场使用专用 Metal 的投入与验证

2026-12-12 · iOS 架构 · [现行方案](../PLAN.md) · 只读研究，未实现候选，未运行 App、模拟器或设备。

**建议保留 SceneKit 为默认，专用 Metal 先做一次能淘汰方案的独立离屏对照。** 它最值得验证的能力是让球桌场景直接消费同一时刻的值，独立安排颜色、深度、合成和显示，消除输入线程与可变呈现树的竞争。现有资料能证明台呢昂贵、显示等待与输入变慢有重叠，尚无法证明 SceneKit 独有成本足以抵消自建管线。若只把台呢原式搬到 Metal，两个面光、8/64 样本、逐球遮挡和高光仍要逐像素执行。

## 已有成果与缺口

| 证据 | 可直接沿用 | 不能据此判断 |
|---|---|---|
| [9 月选型](../../render-quality-v62/RENDERING-RESEARCH-20260912.md#L81)、[10 月交叉审查](../../../docs/research/20261002-render-engine/engines.md#L161) | 原生界面、自有物理、iOS 17、双投影、回放和视频边界。完整接管才拥有全部内部通道与提交次序 | 未找到独立 Metal 实现完整训练页且同画质胜出的记录 |
| [台呢](../../../scripts/research/native_cloth_cost.swift#L12)、[球面反射](../../../scripts/research/native_reflection_cost.swift#L44)、[局部球影](../../../scripts/research/native_local_shadow_cost.swift#L37)、[H17](../../render-highlight-20261114/H17-DELIVERY.md#L8) | 独立着色器包装、真实输入与局部计时方法。H17 由 Metal 生产中间量，SceneKit 消费 | 旧三角形着色样例和近景计算未覆盖桌模、透明、球房、拾取及整页输出。无需再做空场球、纯色面或单核排名 |
| [移动相机探针](../../../CuePhysTests/RenderQualityV62Tests.swift#L8925)、[开球回放](../../../CuePhysTests/BreakFlowRunnerV6Tests.swift#L1005)、[W32](../display/README.md) | 前两者使用 MTKView 和 SCNRenderer，已有显示及同轨迹对照方法。W32 排队版刷新至显示多 13.30 ms | 另开显示队列不保证更跟手。关闭整屏复制、旧队列拆分复测，排除用上一帧冒充当前帧 |
| [W27 原命令](../w27/map.json)、[解析](../w27/README.md#L9) | 旧 W8 在 2360×1640、4×MSAA 下主画面 83 次索引绘制、315,293 个三角形，约 95% 在片元阶段，平均过绘约 1.046。台呢 58,830 个索引，Shader Cost 79.37% | 比例不能直接乘整帧毫秒。不能先押注合批、减面或深度预绘。旧投影深度通道已随[清灯](../lamps/clean/README.md)处理，不再计入可省成本 |
| [W30](../../performance-audit-20261209/implementation/DAILY-3D-WAVE29-20261212.md#L5)、[B3](../../render-static-cloth-20261126/B3.md#L3)、[双灯积分](../integral/README.md) | [W30](../../../CuePhys/Core/Scene/StaticClothIrradiance.swift#L245)按页面、过滤能力与实际程序选，保序裁剪。[B3](../../../CuePhys/Core/Scene/MobileRailAppearance.swift#L112)沿用合格场域的光场与解析回退。两路对照各自现行原版 | 不把同色积分、预筛、跨帧高光、已撤回的桌腿顶点处理重新计入。等相机首帧呈现才复用，历史第三人称可用 0/330 |

## 成本量级

以[清灯后 W30 原版原件](../integral/device.json)为准，A16 第三人称静止页面另行离屏提交，原版中位 19.42 ms、P95 为 20.81 ms。若只用 60 Hz 的 16.67 ms 作量级参照，中位至少要省 **2.75 ms（14.18%）**，P95 要省 **4.14 ms（19.91%）**。若连共享目标 P95 12 ms 也要达到，差 8.81 ms。以上仅对这组离屏时间做算术，无法当真屏帧预算或当前设备的理论下限。同版波动中位 13.30%，不能靠一对数据决定迁移。B3 缺同口径移动设备成本。

[清灯后上屏](../lamps/live/README.md)两组第三人称 72 笔调瞄总时长反增 65.89% 和 41.53%，即使更新更接近 60 Hz。每笔结束后才安排下一笔，故同时核输入间隔、反馈到屏与总时长，不能按等长窗口中完成的更少输入计算节能。

按 W27 的像素数 3,870,400 作资源核算。单份 RGBA16Float 4× 颜色为 118.12 MiB，若配 32 位 4× 深度再加 59.06 MiB。单采样 HDR 为 29.53 MiB，BGRA8 为 14.76 MiB。数字为逻辑样本字节，实际驻留和外存读写必须另测。按[共享增量上限](../PLAN.md)新增 16 MiB GPU 驻留计，一张额外全屏 HDR 就超预算，一张额外 BGRA8 仅余约 1.24 MiB。比较替换前后净新增，原系统已有目标不能重复收费。

专用路径唯一值得先验的资源假设是同一通道完成 4× 颜色与深度的使用，瞬态附件仅在块内保留，直接输出原顺序所需的解析目标。参考 Apple 的 [memoryless 附件](https://developer.apple.com/documentation/metal/mtlstoragemode/memoryless)和 [MSAA 块内解析](https://developer.apple.com/documentation/metal/improving-edge-rendering-quality-with-multisample-antialiasing-msaa)。后续仍需读的深度或 HDR 必须保留。先查基线是否已经这样做，不能将 177.17 MiB 宣称为可回收空间。不得以调换色调映射与平均的次序换带宽，边缘高光会随之改变。

## 要自行承担的工作

1. **资产与外观。** 从现有模型按位置、法线、UV、切线和材质组构造稳定索引，保留台呢抬高、镜像、透明袋网、球贴和刻度。依据[资产审计](../../../docs/research/20261002-render-engine/assets.md#L144)和[当前材质清单](../lamps/materials.json)，台呢与另八种材质共节点，不能按节点整体替换。重建[球面及桌体](../../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L284)、[双灯与环境](../../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L388)、[台呢分流](../../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L471)、[房间反射与 SH](../../../CuePhys/Core/Scene/RoomReflectionProbe.swift#L90)、透明混合、曝光及显示转换。现行程序依赖 SceneKit 提供的光照与表面数据，搬自定义公式只能覆盖一部分工作。
2. **运动与时间。** 保留原求解、候选、事件、声音和结束后的唯一业务提交。渲染侧要从[逐时状态](../../../CuePhys/Core/Physics/TrajectoryPlayback.swift#L392)、[逐球动作](../../../CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L3210)、[收球架](../../../CuePhys/Core/Scene/PocketRailInventory.swift#L231)复现转动、下落、淡出、取消与重打。球影按[动画应用后的位置](../../../CuePhys/Core/Scene/MobileTableRendering.swift#L257)同帧取值。物理终点不能取代当前可见姿态。
3. **页面与出口。** 实现[投影和反投影](../../../CuePhys/Core/Scene/AngleSceneView.swift#L242)、[临时俯视](../../../CuePhys/Core/Scene/AngleSceneView.swift#L469)、[拾取遮挡](../../../CuePhys/Core/Scene/AngleSceneView.swift#L1677)、休眠唤醒、重新入场、设备旋转和离页取消。核对[指定时间导出](../../../CuePhys/Core/Media/SequenceVideoExporter.swift#L706)和预览缩略图。[旧副本射线失败](../../performance-audit-20261209/implementation/DAILY-3D-WAVE29-20261212.md)说明独立拾取也须处理隐藏祖先和透明度变化。仅迁每日页会长期维护两套资产绑定与显示出口。

## 一次最小对照与停止条件

- **先取同一份输入。** 用真实每日第三人称五球场景的一段转镜拖瞄、直接松手补出落袋的样本和一次碰库入袋回放。若历史记录只有相机或计数，缺少同刻轨迹和球姿，先从同一原版运行导出一次完备值序列，不能把不同记录拼成同一帧。每帧附输入序号、当前求解代次、已提交预览代次、模拟时间、两套相机矩阵、球姿与可见度、球杆、轨迹网格及材质绑定身份。离屏重放只检验绘制，不取代在线连续计算。
- **只做首个完整视野。** A 用现有 SCNRenderer，B 用独立 Metal 编码，不读活 SCNNode、不合成 SceneKit 底图。只支持该夹具实际需要的桌、球房、球、杆、辅助线、阴影、反射和透明对象。保持同网格、分辨率、曝光、4×MSAA、采样、着色与输出。先用相同公式比较，再决定是否值得更换通道组织。两路都能采用的公式优化另立同算法对照。W30 与 B3 按能力和绑定分别判定，单路结果不推广。
- **淘汰便宜，迁移昂贵。** 先核三处关键帧和连续差分，检查球号、袋沿、球脚、轨迹遮挡和滚动高光。微小色差记录位置、幅度和时间稳定性，明显闪烁、错层、姿态或物理差异立即停止。图像和计时分开。预热后同机同包交错 AB/BA 各三对及 AA 三对，计入整场准备、上传、全部命令与等待，分列 CPU、GPU、P95、驻留。建议进入原生页面试验的门槛为整段 GPU 节省中位超过 14.18% 且超过本轮 AA 绝对漂移中位两倍，正反顺序同向，尾部及 CPU 不回退。14.18% 源于本次离屏差额，仅作投入取舍。未过则停止，不重复旧夹具找显著性。
- **上屏才检验交互。** 只在前门通过后，与原 SCNView 同设备、同手势、同训练任务对照。每次输入保持原连续求解、交付和最终解锁，逐代核验轨迹、落袋、可击球状态、取消与恢复。核对输入至方向、完整轨迹分别首次显示的时间、72 笔总时长与真实呈现，不能以等待减少交换输入损失。若只改善离屏、交互变慢、必须保留同步的第二棵场景树或资源超限，停止整场迁移。再通过双投影、最低系统、离屏出口和同负载长局能耗验收，才具备改默认的依据。
