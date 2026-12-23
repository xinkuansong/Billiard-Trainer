# R48 / W102 接入约定

**T 修正已交接，待真机验图。** 2026-12-15 13:15。仅改 T 的纹理输入，接口、命令、A/D/B/F 行为及 R47 参照保持。设备组接入、操作与收回。未改生产。

[Extreme48.swift](Extreme48.swift) SHA-256 `16243653a9b054b61dbb80209b0545498f0039330941f272572f2d810e30b9f3`。[机器可读交接](ready.json) · [修正自检](../../../output/local-test-runs/7548b520be2248a894af4fd7ec1bc352/evidence/audit.json) · [T 原始输出](../../../output/local-test-runs/7548b520be2248a894af4fd7ec1bc352/evidence/T.log) · [W102 接收摘要](../../performance-audit-20261209/implementation/w102/approval.json)。W101 参照为 R47 `391895f3267c2189c8a8e4319f1b9ecca21d5bd5736146fa3f08c362080df153`。

## W102 首包 T 失败与单项修正

- [原 A](../../../output/local-test-runs/4c186fcdb2be49ba868804c37646b2f4/evidence/coverA/sample.png) / [原 T](../../../output/local-test-runs/4c186fcdb2be49ba868804c37646b2f4/evidence/coverT/sample.png) 均为 1640×2360。[T 绑定](../../../output/local-test-runs/4c186fcdb2be49ba868804c37646b2f4/evidence/coverT/state.json) 确认 Plane_001 第 0 槽，原 391895f3 → e056d5d9，NSURL，另 137 槽未换。独立复核 (500,1600)、(1180,1500)、(410,1110)、(670,1150) 四个 100×100 区，T 有 39,999 点同为 (11,78,6,255)。[首稿](../../../output/local-test-runs/f321f471ad0a4aafa4e76d2e4284bf72/evidence/Extreme48.swift) 41f5537d 黑白输入能区分，原图却几乎纯色，拒绝计时。首次未开杆，不能归因性能。
- [首包](../../../output/local-test-runs/51b4e75ee533419ab1008902b63f2d4e/evidence/) r31native.zip 中 CuePhys.app/ModelTrial20261010_TaiQiuZhuo.usdz 与本机 [实际资产](../../../CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz) 完整 SHA 同为 73e43df002f07637656b767fdc105033d10f0d764f6d91aa7a5276cf1c885fb6。[S201/S239](../../../CuePhys/Core/Scene/MobileTableRendering.swift) 将 1×1 底色按 sRGB 48/155/32 赋值，粗糙度按 2× 重复。[场景](../../../CuePhys/Core/Scene/AngleTrainingScene.swift) 用 [plain 乘色](../../../CuePhys/Core/Scene/MaterialFactory.swift) 0.54/0.73/0.54。T 直接复制运行时这两个属性。去掉受光后，法线也不再制造明暗。要保留的是 [R47 第 196–197 行](../clear47/B.surface) 的真实粗糙度纤维信号。
- 2048² 原图红通道 137–253，均值 204.4235。若按颜色读入，0.802 经 sRGB 解码约 0.608，低于原纤维公式的 0.675 下界。缩小时平均值更容易被钳平。这能解释观察，未直接读取 A16 GPU 的逐点内部值。T 现在只在装配时按实际 URL（支持原归档 offset/size 和独立 PNG）读取，必须 4,796,602 字节且 SHA 为 b04637785b8b197dcd88c63849a7c9c6c5d142854af90aadce50536d2cd99250。MTKTextureLoader 关闭 sRGB 生成 12 层线性 mip，仍用原通道、倍率、UV 和原限幅。只有 T 额外导入一次，按 RGBA8 名义约 21.33 MiB，准备和驻留不能当作免费。没有修色、重绘或合成纹样。失败直接拒绝。
- 修正 T 需见 `fiberInput=linear:b04637785b8b197dcd88c63849a7c9c6c5d142854af90aadce50536d2cd99250`，可见面 `7a148e3cec9ec2859e430dc391011269b437dd8b438f800b5644a40d410ab516`，安装至还原前核对真实纹理引用、UV 和强度。Mac 同图、同底色、同乘色 128² 平面正交尺度 0.03 / 0.12 / 0.24，原 URL 绿色 P01–P99 为 80–112 / 80–83 / 80–80，显式线性为 85–132 / 103–120 / 107–116。只验证信号，未证明设备上屏及每个纹素位置等价。真机必须再看同四区的连续变化，仍接近平色就停。A/D/B/F 新旧夹具收据 JSON 逐字段一致，可复用 A 零杆覆盖，D/B/F 首轮未启动，保留正常短验。五组计时仍需同包。

## 接入

 设备线只需在 W101 生成后的隔离 AngleSceneView.swift 末尾附加本目录 `Extreme48.swift`，在 Native83 内按下列位置接入。沿用 -r31=R46 -mask101 -stay100，另传唯一 `-r48=A`、`-r48=T`、`-r48=D`、`-r48=B` 或 `-r48=F`。不要改原 arm 和终态 W30 回退。均使用原始 R47 391895f3 和原始 contactUniforms 记录实际求解/槽位。T、F 的可见材质和 B 的显示范围另由 R48 收据核验，原始台呢不等于可见着色。

- Native83 内添加 `private let x48 = Extreme48()`。所有调用在主线程。位置在 run 的初始 evidence 与 start 原始绑定成功之后、ready 和预热等待之前，插入 `guard x48.install(vm.scene, original: mat) else { return await finish("install48") }`。仅在原机位、反射和加载已就绪后做一次。
- 原 `private func cloth(_ vm:PositionPlayViewModel)->SCNMaterial?` 首行加 `if let m = x48.original { return m }`。未装、还原后仍用原查找。保持 proof99、owner.matches31、begin100 一律核原台呢与球影槽。
- proof99 开头在取得 vm 后加入 `guard x48.verify(vm.scene, label: label) else { return false }`（安装前与还原后此方法允许原校验）。第一、二杆的 observe、gate、rest 必须覆盖。额外在 `frames.begin100(n,mat,` 前加 `guard x48.verify(vm.scene, label: "request" + String(n)) else { return await finish("request48") }`。不在每帧遍历。不要无声重挂或替换失配原件。
- 在 end99 的 `let correct=proof99("final",sha)` 后、withdraw 之前独立调用 `let ok48=x48.restore()`，原 restored99 条件最后并入 `&& ok48`。另在 end99 的 if started 块之后无条件执行 `_ = x48.restore()` 兜底，保证 ready 后异常也能恢复。主机异常退出不得认作恢复。
- 全量导出时 `row["extreme48"]=x48.report`，类型 [String:Any]，至少有 arm 字符串、installed / restored / valid 三个布尔、error 字符串、checks 数组与 inventory 数组。应验收 arm 一致、三项真、error 为空、检查点完整。不要把初始台呢哈希当成 T/F 的可见命中。设备侧签名和已有场景资格由原宿主把关。
- 禁止移动或隐藏逻辑父节点、删除场景对象、暂停灯光/解算、停传球影、重烘反射、改变相机/出杆/轨迹及命中测试。不接俯视。只在本次独立进程内修改可见绘制。T 保留原有基础色与静态 UV 纹理，D 只改非台呢桌体，B 仅保留球与交互，F 覆盖可控 3D，必要透明与动态内容另列。A 只核验，不改显示。

### 收据字段（接口冻结）

`extreme48` 另有 `counts` 字典，按节点上的材质槽计数，不是 draw 数。inventory 每槽一行，含 node、index（从 0）、name、group（cloth/table/room/ball/cue）、action（original/texture/flat/exclude/exception）、source、result（surface 的 SHA256）、geometry（原 geometry modifier 的 SHA256）、exception（无则空串）。checks 每行含 label、ok、visibleCloth、excluded、changed、other（五域之外的几何节点数）、balls（实际未隐藏球根数）。install、restore 也各有一条。verify 不强制标签顺序。A 全 original，T 仅 cloth 用 texture，D 仅 table 用 flat，B 仅 cloth/table/room 用 exclude，F 五域都用 flat，必要保留项显式 exception。请按 inventory 汇总对照，勿硬编码 103 槽，旧记录未包含房间。visibleCloth 为实际显示面 surface 摘要，B 用 excluded，无 surface 用空串。changed 是 flat 与 texture 槽位总数，excluded 为除去的几何节点数。restored 后按 A 核验。非五域的动态交互（含轨迹、准星等动态生成节点）均保留。

## 这轮实际改变的内容

参照为 [W101 的 B](../../performance-audit-20261209/implementation/DAILY-3D-WAVE101-20261215.md)，保持第三人称的 S 流程、原生 SCNView、原机位、原始输入和实时求解。只读旧资料。所有臂均从同一已绑定的原场景出发，保持同一份 16 槽数据更新。T/F 的原始材质继续接收 contactUniforms，但可见网格不再读取它；B 的原材质仍存在，但桌面不在相机可见类中。旧程序哈希独自不能证明实际绘制命中。镜头的变换、投影不改，B 仅改渲染类别。

|臂|变化和不能推断的内容|
|---|---|
|A|仅取收据，不替换网格、材质、类别或反射探针。仍有与其他臂相同的核验开销。|
|T|对真实 TaiNi 槽复制原材质，保留几何修正、底色、multiply、静态粗糙度图的映射通道、变换、过滤及包裹。常量模型不自动读取粗糙度，改借 emission 采样原纹理红通道，沿用 clothFiber 计算后清零 emission。不做直接光、球影、接触暗化、绒毛及原片尾。按数据纹理线性采样，亮度不与有光照的 A 对齐。|
|D|同一网格上 TaiNi 槽仍指向原对象。其余桌体槽按恒色处理，覆盖非台呢库边、袋口、木饰面、桌腿和标志。属于 TaiNi 的库边仍跟台呢，不按屏幕区域切分。|
|B|静态桌体和房间几何改用类别位 25，主摄像机排除该位。原父子关系、几何、材质、隐藏状态、碰撞、灯和反射均不动。交互反馈用的位 24 不受影响。正常遮挡查询使用 [球桌几何射线](../../../CuePhys/Core/Scene/AngleTrainingScene.swift)，没有按相机掩码筛点。视觉上桌面不再挡球和杆，可能多画原来被挡部分，不能当作纯球体成本。|
|F|台呢、桌体、球、杆、房间各槽使用无受光的常量模型，RGB 固定，保留必要几何、透明通道、混合、深度、单双面、剔除和显隐动画。带自定义程序、透明处理、丢弃或无法复制的桌体或房间材质保持原貌，逐槽记 exception；台呢、球、杆不得静默豁免。未停绘几何、未拆场景，不能当作零片元成本。|

所有组保留五域以外的动态轨迹、准星、反馈与 UI，包括桌体子树下的 leather_selectionPulse。checks.interactions 在检查点按节点名列出未处理几何的数量，不能替代逐帧 draw 证据。球杆的 [cueFadeOpacity](../../../CuePhys/Core/Scene/CueStick.swift) 通过材质引用更新，F 复制后和还原后都重新调用原 prepareOpacityAnimation 绑定。屏幕材质与原对象分开，原始几何不直接改写。丢失原始探针、桌或房间根、球节点身份改变、网格或材质槽被替换、可见程序漂移均拒绝。遇到外来几何，不覆盖它，恢复失败则该臂无效。A、T、D、B、F 各进程独立。对相同动作量分别和 A 比较，不能把两组差值解释成单个材质的时间。

## 本机轻量覆盖

[测试入口](preflight.py) · [原生 SceneKit 小夹具](Coverage.swift.in) · [宿主占位](Stub.swift.in)。iOS SDK arm64 类型检查及 Mac Metal 校验通过。真实 USDZ 摘要 73e43df0，使用 9 槽共网格，额外加入一个带 discard 的槽测试保留。16 个替身球、房间、球杆和交互用于核对改动范围，未构建完整应用。只在两个小平面上验证纹理和排除，未重跑性能。

|臂|夹具中 28 个材质槽的处理|检查|
|---|---|---|
|A|原 28|全程无替换|
|T|纹理 1、原 27|原资产线性读取，三个尺度的绿色分别有 56、32、18 个取值|
|D|简化 8、例外 1、原 19|混合几何上原台呢身份保留|
|B|排除 11、原 17|同一平面的绘制样本 255/255 → 0/0，三角网格用原查询选项在两种类别下均可命中|
|F|简化 27、例外 1|杆身淡出值 0.375 写入可见材质，恢复后原引用有效|

五臂均按两杆检查点序列更改一个球的隐藏状态，检查实物引用、原件无污染、结束与重复恢复；另验证中途替换网格或 table 根会拒绝。这个测试不含真实换杆物理和原生实际呈现。覆盖短验必须看真实 T 纹理、D 剩余部件、B 有无桌房残留、F 例外，测量时继续核两杆工作量及还原。只凭材质对象无法证明每帧 GPU 执行。极端组会改变画面，不接产品路径。

早期两次射线自检在 [临时平面](../../../output/local-test-runs/434f55c5953a47c0be8821725449b57d/evidence/T.log) 和 [未提交三角形](../../../output/local-test-runs/1718961b96b842e89228f0e8b4fe5137/evidence/T.log) 未命中。仅在小夹具提交三角网格后核验，设备脚本不加 flush。[初稿静态纹理](../../../output/local-test-runs/db2ecfdf8dea4908905d485f2ce2695f/evidence/T.log) 实际两点为 27/27，已拒绝。[改用有效纹理通道](../../../output/local-test-runs/ff82da2dce304da183f33e7581887f46/evidence/T.log)后才获得明确差异，首稿黑白验证未发现真实图缩小问题，已由上面的真实资产检查替代。

## 旧证据边界

[R19](../material19/README.md) 的 T 是平色，B 是廉价球体，W 是若干木饰面，O 混有球体，F 未覆盖整个房间。旧 103 槽清单不能充当本次五域清单。[W70 的 onlyBalls](../stroke22/probe22.swift.in) 只改变球心和槽位以检验回退，仍画完整场景。[H13](../../render-highlight-20261114/H13-COST-AUDIT.md)、[W27](../w27/README.md)、[C0 历史四机位](../glint46/README.md)、[W52](../../performance-audit-20261209/implementation/DAILY-3D-WAVE52-20261213.md)、[W62](../../performance-audit-20261209/implementation/DAILY-3D-WAVE62-20261214.md) 和 [W65](../../performance-audit-20261209/implementation/DAILY-3D-WAVE65-20261214.md) 的材质、逐帧证据与历史口径沿用；[W99–W100 的球影和采用](../clear47/README.md) 仅作对齐依据。没有发现能替代本次 R47 原生两杆独立四臂的同口径结果。
