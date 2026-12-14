# E01 输入、相机与渲染的计算量模型

2026-12-11后续实测修订：E01-09模型需要入口确实进入可见子树。当前App Probe从UIWindow根调用，keyWindow与scene host在window=nil处旧新均返回0；子树657→39次getter不等于真实入口收益，R4候选已撤回。原模型保留为条件性计算量，实际结果见[第五批记录](../implementation/DAILY-3D-WAVE5-20261211.md)。

2026-12-09；iOS Architect；冻结 `c9a35029451b7648a63532272dfed29173fceeea`；沿用当前会话模型。仅写本报告与 E01-COUNTS.json，未改生产/测试代码、未构建或操作设备/数据库。

11模型深化既有PERF，不增加缺陷数。样例是带条件的算术，不是ms、FPS、热量、优化收益；输入I、预测J、host U、Path D、渲染F、周期T分开。源资产字节、逻辑texture payload、allocatedSize、解码图及进程heap分开。

## 过程与优先判断

- 已核PLAN、架构角色/技术约束、D01/D02/D06入口及实际源码。
- 优先隔离计数：03灰区/B×S、04等色uniform、05当前P01协调、06/07冷依赖、08shader/像素。02仅首人称/边界时升级，不解释全部3D拖动。
- 排除放大：full/fallback不同时取成功上限；48列与固定812格点缓存分开；swatch子probe不重复算收益；AA样本不等fragment倍数。
- E00 prediction派生链已独立反馈：无碰撞/短路径早退，正常recorder通常两次event排序，缺状态fallback可多一次；不重复建模。
- 算术初验1360000.0000000002为IEEE舍入，以明确1e-12相对容差比较目标1360000，未改变源码或数学期望。

## E01-01 长按到边界仍重复回调，预测链有独立去重

关联：PERF-D01-001, PERF-D04B-001。

入口/频率：按住BTHoldRepeatButton未onEnded/onDisappear；nudge算moved后仍commit。单位每按住周期onStep，理想Timer不是实际到达。

工作/线程：主线程回调O(1)，constrained见03。step(false)只invalidate当前timer，不清isPressing，外层随后继续scheduleNext。间隔下限50ms。

变量：duration_ms=按住ms；prefix_ms=前14次重复理想时刻ms；另t0初始step。

可复算例：

- 理想10秒无调度延迟（duration_ms=10000, prefix_ms=[400, 515, 625, 730, 830, 925, 1015, 1100, 1180, 1255, 1325, 1390, 1450, 1505]）：`1+sum(t<=duration_ms for t in prefix_ms)+max(0,(duration_ms-1505)//50)` = **184** onStep calls；ideal_timer_schedule。

反证/已有保护：onEnded/onDisappear停止。daily VM双轴相等guard阻止重复预测；LatestPredictionScheduler已有single-flight/latest pending/15Hz最小启动间隔，不能推无限并发。

避免方向/正确性：边界hold停止或等值commit前短路；保留反向立即恢复、首次按下、haptic及无障碍。与D04B-001同链不重复计数。

运行缺口：实际Timer/haptic/各页消费者与access分支；184不是184次solve。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Components/BTHoldRepeatButton.swift:31–70`；SHA `9594dc0ba138`。
- `CuePhys/Core/Components/BTSpinPad.swift:64–94, 132–140, 526–553, 633–640`；SHA `dbd7a3443845`。
- `CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift:636–645, 4728–4775`；SHA `eb2aebd5446d`。

## E01-02 P01首人称遮挡、dolly和构图分支

关联：PERF-D01-002。

入口/频率：FreePlay默认p01Replayable。首人称evaluate且clear非nil才查mesh；pinch边界才18轮dolly；全景选择/layout拟合及新transition独立触发，非每帧。

工作/线程：UI同步。full成功最多18clear×4点；full失败最多2clear后fallback18×2。dolly当前非法1evaluate返回、target合法2返回、边界2+18，改变后reproject/accept最多再2。overview360×8投影；general96pose样本。

变量：fits=完整fixedAxis overview拟合数；transitions=新generalTiming完整transition数。

可复算例：

- full成功结构射线上界（固定常量）：`(2+16)*4` = **72** segment hitTest calls；conditional_structural_upper_bound。
- full失败后fallback结构上界（固定常量）：`2*4+(2+16)*2` = **44** segment hitTest calls；conditional_structural_upper_bound。
- 边界且改变的pinch evaluate上界（固定常量）：`2+18+2` = **22** evaluate calls；conditional_structural_upper_bound。
- 3次完整overview拟合（fits=3）：`fits*360*8` = **8640** corner projections；conditional_exact_loop_count。
- 2次新general transition（transitions=2）：`transitions*96` = **192** pose samples；conditional_exact_loop_count。

反证/已有保护：allSatisfy遮挡早退；full成功不fallback，不能相加两套16轮成功搜索。fixedAxis默认true，只1次lens拟合，旧非fixed最多41高度非当前默认。overview pan固定lens。相同destination/pose早退；turnPace绕过96/48分支，两者互斥。anchored首人称advance clear=nil复用lift，无transition返回。

避免方向/正确性：可复用相同输入pose/visibility，保留球杆姿态、球冠可见性、房间安全、构图与速度；不能将22×72称常态或推全部每日3D拖动走首人称。

运行缺口：实际evaluate/射线分布、mesh加速结构代价、layout/transition频率。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Scene/P01CameraMotion.swift:313–317, 347–425, 486–529, 740–817, 883–933, 998–1055, 1058–1082`；SHA `6745cbfaea93`。
- `CuePhys/Core/Scene/CameraRig.swift:55–92, 94–111, 138–163, 245–271, 1477–1488, 1933–1938, 1999–2006, 2892–2908`；SHA `6a58239bc1eb`。
- `CuePhys/Core/Scene/AngleTrainingScene.swift:120–159, 185–196, 269–282, 1147–1158, 1403–1427, 1597–1710`；SHA `a179ae1acc3e`。
- `CuePhys/Features/PositionPlay/Views/FreePlayView.swift:227–229, 593–613, 2040–2048`；SHA `5d8dabdd7d10`。

## E01-03 SpinPad灰区的可达性和B×S配对

关联：PERF-D01-004。

入口/频率：可编辑且有access；自动杆高Path每执行48列；固定角度geometryKey变更缓存32²blockedCells。单位Path执行/缓存失效，非帧。

工作/线程：主线程Path/交互。每clears前向forwardSurfaceGap必访问B*S配对guard；随后最多S*(4+B) rail/ball访问，collision早退/height剔除，每rail distance最多4次非固定4。总O(C*S*(B+4))。

变量：C=实际clears总数；B=障碍球数；S=实际mesh轮廓段数；fallback292。

可复算例：

- 32²固定网格圆内点（固定常量）：`sum((-1+(x+0.5)/16)**2+(-1+(y+0.5)/16)**2<=1 for x in range(32) for y in range(32))` = **812** isAvailable calls per grid invalidation；exact_source_geometry_count。
- 假设48列底点第一角度均可达；B8及fallback292非当前实况（C=48, B=8, S=292）：`C*B*S` = **112128** forward ball-section guard visits；hypothetical_scale。
- 同例后半循环结构上界（C=48, B=8, S=292）：`C*S*(4+B)` = **168192** rail/ball visits；conditional_structural_upper_bound。

反证/已有保护：每列先底点1次；失败后column重复底点/顶点/22二分，共最多25isAvailable；每次最多min/max+15=17clears，无效圆域/crown可0。未把48*25*17说成实际。固定网格仅812点且缓存。automaticPoint/resolvedPose搜索不是mask路径。geometryKey等值发布，mesh profile lazy；实际S不默认292。

避免方向/正确性：自动灰区按完整几何/profile/规则缓存、消除重复底点、前向宽相筛选；须保留真实球杆包络、球库cloth边界，不随意削S/二分精度。

运行缺口：Path次数、真实S/B、早退分布、页面fixedElevation。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Components/BTSpinPad.swift:64–94, 132–140, 526–553, 633–640`；SHA `dbd7a3443845`。
- `CuePhys/Core/Scene/CueStick.swift:181–220, 637–674, 700–765, 816–850`；SHA `eea453654784`。
- `CuePhys/Core/Scene/CueClearance.swift:176–209`；SHA `e7bd48107191`。
- `CuePhys/Core/Scene/CueStroke.swift:64–86`；SHA `d17fb094954e`。
- `CuePhys/Core/Scene/AngleTrainingScene.swift:120–159, 185–196, 269–282, 1147–1158, 1403–1427, 1597–1710`；SHA `a179ae1acc3e`。
- `CuePhys/Features/PositionPlay/Views/FreePlayView.swift:227–229, 593–613, 2040–2048`；SHA `5d8dabdd7d10`。

## E01-04 等色台呢仍遍历球材质写uniform

关联：PERF-D02-004。

入口/频率：updateUIView每次applyClothColor，slots非空且mobile/requested；等色ClothAppearance返回true后所有球根/后代材质contains/setValue。单位host U。

工作/线程：主线程O(U*(N+M*L))；U*N节点、U*M contains、U*K NSValue/setValue。不是每帧/GPU invocation。

变量：U=host更新数；N=球层级节点；M=材质slots；K=含目标uniform材质；L=shader字符串搜索长度。

可复算例：

- U120/K16假设（U=120, K=16）：`U*K` = **1920** NSValue/setValue pairs；hypothetical_scale。

反证/已有保护：台呢自身color已短路；probe有installedInputs不会每次烘焙；SceneKit内部可能再次去重uniform但host访问存在。

避免方向/正确性：按color+球/材质revision去重；仅color会漏新增或替换材质球的反弹光。

运行缺口：U、N/M/K、contains/setValue真实成本。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Scene/AngleSceneView.swift:156–184, 274–280, 469–526, 706–720, 1265–1327`；SHA `878e1bab35b8`。
- `CuePhys/Core/Scene/AngleTrainingScene.swift:120–159, 185–196, 269–282, 1147–1158, 1403–1427, 1597–1710`；SHA `a179ae1acc3e`。
- `CuePhys/Core/Scene/ClothAppearance.swift:70–84`；SHA `864c7bb78d8c`。
- `CuePhys/Core/Scene/MobileReferenceLighting.swift:34–44, 142–183, 300–307, 413–498, 559–645, 1090–1121`；SHA `1eabe842ab0a`。

## E01-05 当前P01临时俯视的克隆树协调

关联：PERF-D02-003。

入口/频率：temporary active+有效window/size+merged。P01 policy早return置merged；新activation建树内同步一次，同次updateMergedOverlay再同步，单位有效更新K/重建A。

工作/线程：主线程SCNTransaction；K+A次协调，O((K+A)*(N+X+C)+G复制+light祖先检查)。seen Set和Array(keys)每次分配，geometry.copy bytes未知。

变量：K=有效更新；A=重建；N=mirror节点；X=excluded子树找light扫描；C=copies keys；G=新增/identity变更geometry。

可复算例：

- K60/A1/N200/X300假设（K=60, A=1, N=200, X=300）：`(K+A)*(N+X)` = **30500** tree-node visits；hypothetical_scale。
- 同例C200键检查（K=60, A=1, C=200）：`(K+A)*C` = **12200** membership checks；hypothetical_scale。

反证/已有保护：节点常驻、transform/opacity/hidden等值短路、geometry identity才copy、materials默认共享。excluded room仅找灯不全复制。overlay isPlaying/rendersContinuously均false，非双树持续60/120FPS；main temporary冻结。旧snapshot有key缓存；旧UI flags被P01早return忽略，不能证明当前覆盖。

避免方向/正确性：以board/animation/layout revision缩小协调或首次双同步；保留presentation帧、增删节点/灯、透明cutout、独立geometry缓存，不共享mutable geometry冒险。

运行缺口：K/N/X/C/G、overlay实际pass次数/面积及copy分配。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Scene/AngleSceneView.swift:156–184, 274–280, 469–526, 706–720, 1265–1327`；SHA `878e1bab35b8`。
- `CuePhys/Core/Scene/AngleTrainingScene.swift:120–159, 185–196, 269–282, 1147–1158, 1403–1427, 1597–1710`；SHA `a179ae1acc3e`。
- `CuePhys/Core/Scene/CameraRig.swift:55–92, 94–111, 138–163, 245–271, 1477–1488, 1933–1938, 1999–2006, 2892–2908`；SHA `6a58239bc1eb`。
- `CuePhys/Features/PositionPlay/Views/FreePlayView.swift:227–229, 593–613, 2040–2048`；SHA `5d8dabdd7d10`。

## E01-06 反射冷烘焙、重采样和预过滤分段计量

关联：PERF-D02-002。

入口/频率：probe key miss且device有效；R/RS每probe首次prefilter；每device首次LUT/pipelines。daily主scene显式async但prepareBake副本main；其它入口另核。

工作/线程：7次无MSAA snapshot/linearPixels；CPU equirect WH*6 dot；SH4×4降采样只上半球4096cells；half转换4WH。GPU mipgen wait、prefilter10层dispatch+wait、首次device编译/LUT+wait。

变量：W=512map宽；H=256高；levels=10mip；samples=256候选；face=128面边长；lut=128LUT边长。

可复算例：

- 7面输出像素（face=128）：`7*face**2` = **114688** snapshot output pixels；exact_source_count。
- equirect面选择（W=512, H=256）：`W*H*6` = **786432** dot products；exact_source_count。
- SH上半球盒源累加（W=512, H=256）：`(W//4)*(H//8)*16` = **65536** SIMD3 source additions；exact_source_count。
- SH9系数累加（W=512, H=256）：`(W//4)*(H//8)*9` = **36864** SIMD3 coefficient additions；exact_source_count。
- half编码（W=512, H=256）：`W*H*4` = **524288** half conversions；exact_source_count。
- mip逻辑texel（W=512, H=256, levels=10）：`sum(max(1,W>>i)*max(1,H>>i) for i in range(levels))` = **174763** texels；exact_source_count。
- 每probe高mip候选（W=512, H=256, levels=10, samples=256）：`(sum(max(1,W>>i)*max(1,H>>i) for i in range(levels))-W*H)*samples` = **11184896** GGX iterations；conditional_exact_loop_count。
- 首次device LUT（lut=128, samples=256）：`lut**2*samples` = **4194304** GGX iterations；conditional_exact_loop_count。
- rgba16Float完整mip逻辑payload（W=512, H=256, levels=10）：`sum(max(1,W>>i)*max(1,H>>i) for i in range(levels))*8` = **1398104** logical texture bytes；exact_source_count。

反证/已有保护：LRU完整appearance key不含ball/camera；installed/pending保护、串行queue再查cache。generation防过期发布不终止已开bake，不能称无界队列。prefilterAttempted一次、device LUT缓存。mip0直接sample，越界thread return；nl>0才fetch，11184896不是texture fetch数。SH注释under-a-frame非实测。

避免方向/正确性：减少重复key/main副本、复用warmup；预制/异步需匹配布景材质灯光代次及回退。不要把冷资源改成逐帧重建。

运行缺口：冷阶段时间/cache命中/GPUwait竞争/allocatedSize峰值；逻辑字节不是包体/堆。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Scene/RoomReflectionProbe.swift:20–22, 35–51, 90–162, 182–203, 291–397, 424–488, 498–544, 557–574`；SHA `a5ecd4e133da`。
- `CuePhys/Core/Scene/PrefilteredReflection.swift:25–51, 56–83, 108–145`；SHA `84aea4aa5284`。
- `CuePhys/Core/Scene/AngleTrainingScene.swift:120–159, 185–196, 269–282, 1147–1158, 1403–1427, 1597–1710`；SHA `a179ae1acc3e`。
- `CuePhys/Features/PositionPlay/Views/FreePlayView.swift:227–229, 593–613, 2040–2048`；SHA `5d8dabdd7d10`。

## E01-07 特写台呢：整scene准备与384²单次snapshot

关联：PERF-D02-005。

入口/频率：HUD enabled且task未取消，id随enabled/cloth/room改变；backdrop cache miss时@MainActor整scene setup/applycloth/hideballs再4X snapshot。

工作/线程：384²=147456输出像素；冷成本=scene准备+可能子probe(06)+snapshot，子probe不重复计收益；命中取缓存LRU，非每次瞄准。

变量：d=128pt默认直径；s=3pixel/pt；bpp=紧密RGBA8示例4；entries=8同尺寸图。

可复算例：

- 默认分辨率（d=128, s=3）：`(d*s)**2` = **147456** output pixels；exact_source_count。
- AA4覆盖/存储槽非fragment数（d=128, s=3）：`(d*s)**2*4` = **589824** sample slots；exact_source_count。
- 8张紧密RGBA8假设（d=128, s=3, bpp=4, entries=8）：`(d*s)**2*bpp*entries` = **4718592** hypothetical decoded bytes；hypothetical_image_layout。

反证/已有保护：key含orientation/量化aspect/closeup/尺寸/scale/recipe/cloth/room；8项及24MiB按真实bytesPerRow*height，超额不缓存。提前task、无常驻第二liveSCNView；取消仅前后检查，不能中断同步方法。

避免方向/正确性：避免fabric swatch整scene或异步化须保证物理尺度、room lighting、cloth shader与资源线程边界。

运行缺口：实际格式/bytesPerRow/setup子依赖/峰值/cache命中；AA4非fragment四倍。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Scene/TableFigureRenderer.swift:17–18, 62–74, 85–161`；SHA `61c9e46564b1`。
- `CuePhys/Core/Components/BTAimCloseupHUD.swift:50–52, 296–305`；SHA `6d28ef696a51`。
- `CuePhys/Core/Scene/RoomReflectionProbe.swift:20–22, 35–51, 90–162, 182–203, 291–397, 424–488, 498–544, 557–574`；SHA `a5ecd4e133da`。

## E01-08 GPU按像素/pass/灯光与可达shader分支

关联：PERF-D02-001, PERF-D02-003。

入口/频率：先核profile/safeSupport/C1/H9/LTC安装态；reference cloth near8×4/灯、far2×2/灯，灯2盏。preferredFPS是请求，不是输出。

工作/线程：P=wp*hp*s²*r²；sum_pass(Fc*cell/遮挡/BRDF+Fb*ballShader+其它材料)+raster/resolve/带宽。Fc不等于P；MSAA4不乘fragment次数。reference64或8cells/invocation；mask按popcount非固定16球。

变量：wp=viewport宽pt；hp=高pt；s=pixel/pt；r=额外缩放假设，host未设置动态r；Fc=独立给定cloth invocations；q=near比例；L=2灯；k=near每灯mask popcount。

可复算例：

- 假设1024×768pt@2x（wp=1024, hp=768, s=2, r=1）：`wp*hp*s**2*r**2` = **3145728** viewport pixels；hypothetical_scale。
- 同例AA4覆盖存储（wp=1024, hp=768, s=2, r=1）：`wp*hp*s**2*r**2*4` = **12582912** sample slots；hypothetical_scale。
- 独立Fc100000/q10%/L2，不由像素推Fc（Fc=100000, q=0.1, L=2）：`Fc*L*(q*32+(1-q)*4)` = **1360000** light-cell iterations；hypothetical_reference_mix。
- 同reference例每灯mask2球（Fc=100000, q=0.1, L=2, k=2）：`Fc*q*L*32*k` = **1280000** shadow-ball visits；hypothetical_reference_mix。
- C1两份rgba32Float3D field（固定常量）：`2*64*32*16*16` = **1048576** logical texture bytes；exact_source_count。

反证/已有保护：C1需32bit filter/hashes/program guard，仅替diffuse积分，shadow/specular loop仍在；eligible最多8个normal dot和2texture3d sample，越域回退。H9源SHA/per-lamp mask/constant buffer；LTC需H9源SHA及height .25–.50/down/distance/roughness等，可合灯polygon快路或保留visibility cell loop，不能64概括全程序。main link无window/idle暂停，动作手势相机content/tail gate；critical30、serious/lowpower60、严重退出30s<=60，非实测FPS。overlay非continuous。

避免方向/正确性：先确认路径/像素占比再考虑pass冗余/宽相/field；分辨率AA光照近似有清晰度/阴影稳定边界。iPad/iPhone同场景仍须各自像素预算。

运行缺口：drawable/pass/Fc/Fb/q/k/路径/overdraw/带宽；设备名不能推速度比，payload不等allocatedSize/IPA/heap。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Scene/AngleSceneView.swift:156–184, 274–280, 469–526, 706–720, 1265–1327`；SHA `878e1bab35b8`。
- `CuePhys/Core/Scene/MobileReferenceLighting.swift:34–44, 142–183, 300–307, 413–498, 559–645, 1090–1121`；SHA `1eabe842ab0a`。
- `CuePhys/Core/Scene/StaticClothIrradiance.swift:11–81, 84–119, 145–199`；SHA `d5da3e35434c`。
- `CuePhys/Core/Scene/ClothSpecularLTC.swift:82–145`；SHA `012e4f12ae80`。
- `CuePhys/Core/Scene/AngleTrainingScene.swift:120–159, 185–196, 269–282, 1147–1158, 1403–1427, 1597–1710`；SHA `a179ae1acc3e`。

## E01-09 浮动训练条层级与祖先可见性扫描

关联：PERF-D06-001。

入口/频率：isPresented才装reader；window且includesTabBar才link preferred30/min15/max30；另layout/safeArea report。main async回读window递归navigation。

工作/线程：主线程O(R*N*H)，tab首次find O(N)后weak缓存；map数组/closure；字段等值保护只截断发布，前扫描仍做。

变量：R=report次数；N=实际访问节点；H=平均祖先检查。

可复算例：

- 假设600reports/N200/平均H8，非20秒实测（R=600, N=200, H=8）：`R*N*H` = **960000** visibility conditions；hypothetical_scale。

反证/已有保护：weak target/closure、移窗先invalidate旧link、deinit清理；无window return。hidden剪枝/navBar命中停止，不用全树最大深度乘全部节点。未证background30Hz或泄漏。

避免方向/正确性：可事件驱动加保底，但保留UIKit延迟TabBar恢复、键盘/交互返回/transient布局，不能仅SwiftUI onChange。

运行缺口：R/N/H/async合并与当前pill显示；preferred30非必达。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Components/BTFloatingIndicator.swift:97–106, 230–309`；SHA `87ed8b4299af`。

## E01-10 驻球watcher稳定扫描与批量释放分别计

关联：PERF-D06-006。

入口/频率：watchesBoard且resident启动单0.1s timer；activeID有值reconcile早退。scene.pause不停止Timer，但离屏仍需对象retained且有resident。

工作/线程：main/递归锁；稳定O(T*R*H)+Array(joined)；release queue search/remove、ownedClones.filter和rollForward，批量可O(R²)，非稳态必做。

变量：T=tick数；R=resident；H=平均返台祖先检查；Q=同袋按队列顺序恢复球数。

可复算例：

- 假设600tick/10球/H3（T=600, R=10, H=3）：`T*R*H` = **18000** hidden checks；hypothetical_scale。
- 独立一次同袋10球按队列全部恢复（Q=10）：`Q*(Q-1)//2` = **45** rollForward visits；conditional_batch_order。

反证/已有保护：单timer/watchesBoard/非空保护；clear/deinit/empty tick停止，activeID早退。parent/opacity guard可零祖先。未证普通离页retained或实际background10Hz。注释costs-nothing非测量。

避免方向/正确性：若证实retained离屏可生命周期暂停/恢复reconcile；批量压缩需保留FIFO/slots/淡出/返台。

运行缺口：R/retention/T/祖先深度/释放顺序，非昨日根因证明。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Scene/PocketRailInventory.swift:375–402, 431–451, 458–505`；SHA `18b6ccbdacaf`。
- `CuePhys/Core/Scene/DrillSceneView.swift:296–302, 1041–1048`；SHA `d3510b3b4a1e`。
- `CuePhys/Core/Scene/AngleTrainingScene.swift:120–159, 185–196, 269–282, 1147–1158, 1403–1427, 1597–1710`；SHA `a179ae1acc3e`。

## E01-11 P01录制有界，不能推无限增长

关联：PERF-D01-003。

入口/频率：P01创建recording，送入P01的input（包括姿态拒绝）及成功view/target/restore追加；满4096下次滚动。camera.update此前pending且samples<8192才append pose。

工作/线程：同步append/偶尔Recording替换；Array摊销不默认每次深copy。只有JSON导出p01ReplayData仅DEBUG，容器与append并非仅DEBUG。

变量：updates=单recording pending更新；remaining=剩余sample容量；I=从空开始recorded input总数。

可复算例：

- 独立单recording10000pending更新（updates=10000, remaining=8192）：`min(updates,remaining)` = **8192** pose appends；hypothetical_scale。
- 独立10000条recorded输入（I=10000）：`(I-1)//4096 if I>0 else 0` = **2** recording rollovers；hypothetical_scale。
- 同输入例当前记录数（I=10000）：`((I-1)%4096)+1 if I>0 else 0` = **1808** current retained inputs；hypothetical_scale。

反证/已有保护：已核所有append入口prepareP01Recording；samples满停，无pending不采样。滚动清旧samples，两例不能混为同窗口永久累积。applyP01Pose transform/lens完整等值保护。

避免方向/正确性：评估Release诊断必要性，未经授权不删恢复/复现，保留滚动初始快照与输入一致性。

运行缺口：Input/Pose/Snapshot/Array真实retained bytes/CoW/epoch频率；不按字段估heap。

亲读锚点（完整SHA见文末与JSON）：

- `CuePhys/Core/Scene/CameraRig.swift:55–92, 94–111, 138–163, 245–271, 1477–1488, 1933–1938, 1999–2006, 2892–2908`；SHA `6a58239bc1eb`。
- `CuePhys/Core/Scene/P01CameraMotion.swift:313–317, 347–425, 486–529, 740–817, 883–933, 998–1055, 1058–1082`；SHA `6745cbfaea93`。

## 已有效优化，不应重复提出或误删

- host/渲染分域；window/idle/action/gesture gate及thermal上限/恢复迟滞。
- P01 destination/pose/transform保护、首人称动画复用clearanceLift、overview手势固定镜头及4096/8192界限。
- daily spin等值保护、scheduler single-flight/latest/节流；cue profile lazy/fixed灰区缓存/碰撞剔除。
- 克隆树常驻、geometry identity保护、overlay非continuous。
- shader mask/popcount与C1/H9/LTC保护及fallback；不得把任一路径默认当实机命中。
- probe key/LRU/installed-pending/queue再查cache；prefilter每probe一次/device LUT缓存；swatch8项/24MiB。
- floating弱引用/移窗清理/等值发布；rail单timer/空resident及clear/deinit停止。

## 验证

- 22个亲读文件与冻结git blob逐字节一致；完整SHA附后。
- 11模型、35算术例完成Python复算，未执行Swift/App/XCTest；设备测量0次。
- 未知系数参数化保留，没有iPad/iPhone速度比或耗时/FPS/收益百分比。后续先隔离计数再设备采样，生产改造须后续授权。

## 完整源码SHA-256

- `CuePhys/Core/Components/BTHoldRepeatButton.swift`
  - `9594dc0ba138c1b9ac497f445f95a5a8d2355e86914cd72357589aa6869c16e2`
- `CuePhys/Core/Components/BTSpinPad.swift`
  - `dbd7a344384536409c2f98757a5a847b30dbb42a73159638e519e16e114f2dfe`
- `CuePhys/Core/Scene/CueStick.swift`
  - `eea453654784613c71f94978c99a6ba74351dba2f95f8984b9f2d272de99cff7`
- `CuePhys/Core/Scene/CueClearance.swift`
  - `e7bd4810719150e6c744a6fb5039239b73f04166283acbf03cb9edd0bb60640e`
- `CuePhys/Core/Scene/CueStroke.swift`
  - `d17fb094954e21e6680a9d54f6d8f64a3f42120465f81e258ddc62cd5e1c543a`
- `CuePhys/Core/Scene/P01CameraMotion.swift`
  - `6745cbfaea93086a5382715ec7ebac7d42abd50299fca5aff81e20ebc6d50041`
- `CuePhys/Core/Scene/CameraRig.swift`
  - `6a58239bc1eb291bfbda426dad89fc3759638271ca1804e589708af1d0b7fa9d`
- `CuePhys/Core/Scene/AngleTrainingScene.swift`
  - `a179ae1acc3e3fc7acde119e72dccd10b5bf26301135d3ef49be0cae05dfee3d`
- `CuePhys/Core/Scene/AngleSceneView.swift`
  - `878e1bab35b8d3f12074ca70282a3b6f11e3bcd16d7199d3d557a82208214a5d`
- `CuePhys/Core/Scene/ClothAppearance.swift`
  - `864c7bb78d8c337bb16a3324d50aa3f1a1dded49a80e9221e9305fd624186d59`
- `CuePhys/Core/Scene/MobileReferenceLighting.swift`
  - `1eabe842ab0a1a0034d7c80e50dec9fb837734ef5e461a890792058ad53ee1ab`
- `CuePhys/Core/Scene/StaticClothIrradiance.swift`
  - `d5da3e35434c19cc25d6df544f911ccba2c852d0533ae11727c7aca5658913a3`
- `CuePhys/Core/Scene/ClothSpecularLTC.swift`
  - `012e4f12ae804a8a17850a31a39e751f68f0c1dc1181623dfc1b85a7757e1ac4`
- `CuePhys/Core/Scene/RoomReflectionProbe.swift`
  - `a5ecd4e133da185c2e2f45111d796ef304401ba7915cdc2899da5d6eddf1bcb4`
- `CuePhys/Core/Scene/PrefilteredReflection.swift`
  - `84aea4aa5284cc684cdc7aed506844552ee07e4d01fbdffac999ce634bba9cda`
- `CuePhys/Core/Scene/TableFigureRenderer.swift`
  - `61c9e46564b102fa50784fccd2ecf4651ec594087a3cae73a4fa7b4a1815f7d7`
- `CuePhys/Core/Components/BTAimCloseupHUD.swift`
  - `6d28ef696a512469d8e9b1fb20c87493cb26861d89822c4dfb3baf73583be219`
- `CuePhys/Features/PositionPlay/Views/FreePlayView.swift`
  - `5d8dabdd7d10d78b21a06ba606be79c94d3dac18781856068fbddefc04f3bc67`
- `CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift`
  - `eb2aebd5446d5dd7f6ff3a0415f34bd857b4603374bec92f82e96cb0f47417bc`
- `CuePhys/Core/Components/BTFloatingIndicator.swift`
  - `87ed8b4299afeda7234702de32dd1225df102b4e2ff053db6892c1531322f7ec`
- `CuePhys/Core/Scene/PocketRailInventory.swift`
  - `18b6ccbdacaf636bd1f4bc9e5ea4b7d302c697a7d1c7ee8ae99d5a5e5ed0c380`
- `CuePhys/Core/Scene/DrillSceneView.swift`
  - `d3510b3b4a1e5dfb997bb491d6632befdb56588f40c93f8acab7118178bab2d8`
