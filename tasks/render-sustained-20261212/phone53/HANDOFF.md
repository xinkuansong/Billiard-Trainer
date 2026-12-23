# R53 / W108 手机完整桌

**球侧先按原件接入，无需新生成器。** 仅内联 [full51/Ball49.swift](../full51/Ball49.swift)，校验 [ready.json](../full51/ready.json) 的 swift、arms.A 和 arms.J。两档均只允许球臂 A、J。**切勿用 full51.groups.J 的台呢**。保留手机当次原生台呢、灯、反射与相机，不加 R47、R32、mask101 或 N52。W69 的 8f4324d0 仅作旧值。不要让原 W30 身份守卫误挡手机或用参数强行覆盖实际灯光。

- 复用 W106 的主线程 Ball49 实例和 inspect106 检查。所有原球及反射纹理就绪、首笔前一次调用 x.install(s.allBallNodes,arm:tag)，两档 A 都走原球校验，J 必须以同一 dff66135 输入输出 7889bd55。若实际原文不同，保留原球并交原 surface 与摘要，不记为 J。单列 setupMs 及各表耗时。
- 记录每个档位屏幕最大值、实际选择和运动中生效帧率、画布方向/尺寸、HDR 和 MSAA，记录前后台与低电状态。台呢原文及片尾、球影槽、原球和灯在每个档位核实。保持 16 原槽，真实落袋分身用 renderedNode(for:) 核对共享材质。每次检查 x.verify(s.allBallNodes,label:key)，收尾及失败都执行 x.restore()，保存 x.report 为 r49。请同时保存首笔前和末端实际原球原文 SHA。
- 呈现建议保留 W69 的 will / did / drawable 与正时间回执同帧关联，再按 W100/105 记相机、16 球位置/透明度、隐藏位和 world105。仅在真实动作窗口统计相邻新内容，球心、转动、机位分别计，拒绝按最近时间补。若只有相机和球心，保留不能判断纯自转的限制。

## W108 双杆宿主已对齐

已读 [HOST](../../performance-audit-20261209/implementation/w108/HOST.md)。[W106 冻结补丁](../../../output/local-test-runs/1dca29be075d45689e429646ea3b4548/evidence/changes106.patch) 的 install106 会把 J 强制绑定 R46 和 Stage101。两球臂都要走原台呢透传，按实际台呢 SHA 替换诊断检查里的 sha、final、restored 等 W30 固定预期，不调用台呢替换。W106 的 begin100 受 gpu99 限制，主组无 Instruments 也须保留姿态记录；masks103 只有掩码，looks 只有机位平移和路径标识，单独均无法判别滚球自转。W106 的 world105 是原 16 球节点，4 号隐藏后不能代替它的落袋分身。杆若没有像 W69 一样单独记杆身子节点，别把运杆时球心静止判为重复帧。

[手机帧率](../../../CuePhys/Core/Scene/AngleSceneView.swift#L1433) 有严重热态后 30 秒最多 60 的保护，空闲至多 30，低电模式至多 60，危急热态至多 30。保留原保护。核构建产物 Info.plist 的 CADisableMinimumFrameDurationOnPhone、实际 renderFrameRate、SCNView.preferredFramesPerSecond 与 displayLink 的 preferred。原 5/60 秒输入间隔在 120 档也保持，勿随刷新率改变测试负载。

[球通道](../../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L263) 母球与号码球均为 0.05，使用同一模板。每日 liveReference 默认 reflection。[预滤资源失败](../../../CuePhys/Core/Scene/RoomReflectionProbe.swift#L244) 可能退回原积分，所以必须读实际 16 槽。Mac 已有台呢 8f4324d0 和球 dff66135 共存的证据，W69 手机原件不含球原文摘要，手机同源结论待实测。J 要求 16 球共用原 reflectionResponse、rg16Float 128×128 shared；新增三表 r16Float 分别 2193×1161、32×16、128×1。Ball49.verify 按原引用核验，restore 检查新增绑定清空和原修改器、原纹理恢复。无需复制 Swift 或重建原表素材。

**B3 身份已定位**。[StaticClothRailReuse.outputSHA256](../../../CuePhys/Core/Scene/MobileRailAppearance.swift#L116) 与 W69 的 8f4324d0bc1fc7f93e2aea3b0ecf94b4e2488cffce7d309cb5eb115f6767a3a1 一致。若本次也是该摘要，核对 contactUniforms 256 B、temporalField0、temporalField1、bedRailVisibility 的实际存在与绑定不变。仅看台呢摘要不能证明各资源存在。不要写死 8f4324d0 去改变设备自然选择。W106 默认参数本来就有 -renderFrameRate 60，请替换原有值，避免追加产生重复。只在诊断包使用。

[独立内容判读](content53.py) 已就绪。仓库根执行 `python3 -B tasks/render-sustained-20261212/phone53/content53.py 路径/state.json`。复用 masks103、poses100、frames、marks，读文件出标准输出，无设备和构建。用 -gpu99 让记录生效即可，不要求启动 Instruments。只计连续可核对的回执，区分球心、无平移的 3×3 变化、相机、节点显隐和缺口。[适用范围](README.md)。
