# ShootersPool 与台球端游怎样处理一杆球

2026-12-14 · [球迹性能总账](../README.md) · 公开资料与球迹既有证据复核。未运行端游、抓取其 GPU 帧、修改 App 或恢复设备测试。

**判断**　ShootersPool 的公开记录把场馆与球桌光照、球体材质、训练轨迹、观察和回放分别描述。球迹最值得借鉴的是按实际变化分配计算。运杆时杆身在动，台呢上很多点的照明条件可以保持不变。转镜时球位可以不变，但高光要跟随视点。调杆时必须实时计算当前球路。三者不该共用一个性能结论。

## ShootersPool 有哪些可靠证据

|问题|公开资料能确认的事实|仍未知的部分|
|---|---|---|
|用什么引擎|[团队发布资料](https://www.indiedb.com/games/shooterspool-billiards-simulation/presskit)称 Marcos Sanz 为这款模拟器专门开发了物理和图形引擎。[官网](https://www.shooterspool.net/)列出 OpenGL 3.0 兼容显卡，[FAQ](https://www.shooterspool.net/faq-frequenly-asked-questions.php)说明面向 Windows PC 和鼠标|公开配置不说明某档画质下的帧率，也不能推导 iPad 的持续功耗|
|场馆、球桌和球怎么画|[玩家社区转载的 1.9.0 预告](https://steamcommunity.com/groups/shooterspool/announcements/detail/4245197977533569128)在图形部分提到修复多数场馆和球桌的光照贴图。最高档启用新球体着色器，加入环境遮蔽，修正球相互遮挡时边缘反射异常。高档保留旧球体材质。[另存的变更记录](https://www.scribd.com/document/803106094/changelog)有相同文字|原论坛正文未取得。两份转录按同一条历史证据计。没有披露台呢各项光照的分工、动态球影算法、反射贴图类型或每像素采样数|
|瞄准时算到哪一步|[官方训练页](https://www.shooterspool.net/training-billiards-tool.php)和[官方轨迹教程](https://www.youtube.com/watch?v=OInbrMozY_E)确认训练模式实时显示球路，受到力度、旋转、桌子、球和台呢条件影响。[2019 年更新转载](https://steamcommunity.com/groups/shooterspool/announcements/detail/1620652271438936281)把物理提速和轨迹生成提速直接关联|未披露每笔鼠标输入是否求到全桌静止、计算频率、是否另开线程，或是否同时生成声音、录像与镜头计划|
|如何边打边观察|[基础操作](https://www.youtube.com/watch?v=RKlqDBkHF_Q)与[绕桌观察教程](https://www.youtube.com/watch?v=cpBGOqHQrs4)区分调瞄和换观察点。出杆后滚球时仍可转动视角，观战和回放也有自由相机。[官方训练页](https://www.shooterspool.net/training-billiards-tool.php)展示慢动作复盘|能确认用户可以独立操纵视角，无法凭此判断内部用几个线程、是否储存每帧状态或按事件重新演算|

光照贴图能预存一部分固定光照，移动物体和视线相关的效果仍可实时处理。[通用光照文档](https://docs.unity3d.com/6000.0/Documentation/Manual/LightMode-Baked.html)用于解释原理。不能由光照贴图推断 ShootersPool 用 Unity、完全静态的台呢或任何具体软阴影方案。

## 其他端游能补充什么

- **Virtual Pool 4** 的[官方手册第 167 页](https://www.celeris.com/ftp/vp4help.pdf#page=167)明确写到训练辅助按当前方向和力度显示每颗球的路径与停点。同页的观察模式可换目标、绕桌、缩放并返回瞄准。完整球路反馈有成熟先例。这个范围不能直接套给 ShootersPool。
- **FooBillard 系列**的[公开变更记录](https://sources.debian.org/src/foobillardplus/3.43~svn170%2Bdfsg-5/ChangeLog)在 1.8 记录球体实时立方体贴图反射，在 2.7 记录球体整体剔除也用于反射绘制。[项目说明](https://github.com/drodin/billiards)另列阴影贴图。说明同一台球游戏可以为不同效果采用不同技术。这是早期 PC 实现，不能外推到其他产品。
- 作为独立的公开代码对照，**pooltool** 先[按物理事件推进](https://pooltool.readthedocs.io/en/latest/_modules/pooltool/evolution/event_based/simulate.html)，再按需[得到事件之间的连续球态](https://pooltool.readthedocs.io/en/latest/_modules/pooltool/evolution/continuous.html)。它是研究工具。球迹也有[事件引擎](../../../CuePhys/Core/Physics/EventDrivenEngine.swift)和[回放](../../../CuePhys/Core/Physics/TrajectoryPlayback.swift)，无需重新发明这一层。

## 球迹真正值得重新审视的地方

**一、先看运杆期间有没有每帧重复支付的照明成本。** [A16 固定机位的原始观察](stroke/README.md)中，触球前 43 次取景记录的相机和 16 颗球姿态相同，杆身已有 35 种姿态。[另一次同场景系统记录](../../performance-audit-20261209/implementation/DAILY-3D-WAVE67-20261214.md)中，持续运杆每帧顶点阶段平均 1.44 ms，片元阶段平均 23.67 ms。两阶段可能重叠，不能相加。后者涵盖整个画面的像素处理，不能全部算给台呢。60 帧一帧只有约 16.67 ms。

**二、已有的静态光照和当前真正执行的程序有差别。** 球迹已有[离线烘焙球房](../../../CuePhys/Core/Scene/BakedTrainingRoom.swift)、[球体环境反射](../../../CuePhys/Core/Scene/RoomReflectionProbe.swift)和[固定灯照明数据](../../../CuePhys/Core/Scene/StaticClothIrradiance.swift#L41)。这台 A16 的[实测分支](../../performance-audit-20261209/implementation/DAILY-3D-WAVE29-20261212.md)不满足固定灯纹理所需的 32 位浮点过滤条件，走带裁剪的实时计算。[台呢程序](../../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L1162)对两盏面光合计使用 8 或 64 个方向，取决于潜在遮挡。这个能力限制只涉及特定路径，不能据此认定设备不支持光照贴图。

**三、保留实时训练反馈，优先改变重复工作的范围。** [只改台呢照明计算的原生候选](native.md)已把两组满桌整杆均值从 48.03 提到 56.36 帧，运杆仍为 43.13 和 43.63 帧。原生宿主下仍有改善空间。[单张固定照明表](../../render-sustained-20261212/field/README.md)六组只一组通过初筛，[固定视角整图复用](../../render-sustained-20261212/stroke22/tap/README.md)也有预热、遮挡和存储成本。仅增加一张贴图或缓存上一帧，不能解决问题。

建议按输入是否变化决定哪些工作需要重做。固定灯与台面材质的基础关系尽量留在球桌坐标中。球移动时计算它可能影响的旧位置、新位置和软影范围，重叠处保留多球共同遮挡。视点改变时继续实时求当前高光、反射和可见性。只转观察镜头且出杆条件完全相同时，已有正确球路可以重投影。方向、力度、打点或球位变化时，持续实时求解并更新轨迹。任何依赖无法确认都回到原计算。

这是对[既有空间光照研究](../../render-sustained-20261212/products/README.md)的方向判断，尚无新增性能收益。现有资料没有给出必须更换 SceneKit 的依据。拖瞄的[真实方向与轨迹交付](fresh.md)、长局帧率、整机电耗和温升仍需分别判断。
