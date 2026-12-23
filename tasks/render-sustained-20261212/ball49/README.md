# R49 球体受光与反射的真实成本

只给 W105 的 W104 B2 分支。原生速度由设备组独立测量。这里检查完整场景中的画质以及着色程序能否在原绑定上装配、还原。工程、手测包和正式默认均不变。脚本不申请设备。

## Mac 实拍结果与去留

[完整原始报告](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/attachments/B33A359C-2166-405B-852D-92CB9008A4BA.json) · [原始图像](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/) · [逐图及连续残差](pixels/quality.json) · [测试日志](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/tests.log) · [冻结摘要](ready.json) · [W105 设备方案](../../performance-audit-20261209/implementation/w105/HOST.md)。

Apple M5 Pro，真实球面程序 dff66135，Mac 台呢 8f4324d0。共 94 张原始 PNG，均与导出的 XCTest 附件逐字节对齐。首轮抽取器将额外的 JSON 报告副本误命名为 r49-check.png，只按 [manifest](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/attachments/manifest.json) 找原始 JSON，以上统计未将其当作图片。原始作业原样保留，后续抽取脚本已改用原文件扩展名。

**建议八臂同包上机。** 当前没有因画质必须剔除的保真候选，也没有速度排名。以下每项都是和 A 比较的 RGB 不同像素数，D/C/S/J 的最大单通道差均为 1/255，所有标记区外差异均为 0。球号、反光及边缘有散点差异，未见大块高光断开或球体消失。13 幅中 J 共 12,852 个变化点，占 398,848 个球标记像素的 3.22%。实际有差异，不据此设新的验收容差。

|同姿态|球标记像素|D|C|S|J|原图与球面细节|
|---|---:|---:|---:|---:|---:|---|
|app-default|12981|497|113|70|512|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-app-default-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-app-default-J.png) / [裁剪](pixels/app-default-crop.png) / [差×16](pixels/app-default-diff16.png)|
|low|11426|470|104|64|467|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-low-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-low-J.png) / [裁剪](pixels/low-crop.png) / [差×16](pixels/low-diff16.png)|
|near|33094|937|205|201|1001|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-near-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-near-J.png) / [裁剪](pixels/near-crop.png) / [差×16](pixels/near-diff16.png)|
|overview|3170|97|20|8|99|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-overview-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-overview-J.png) / [裁剪](pixels/overview-crop.png) / [差×16](pixels/overview-diff16.png)|
|move0|41403|1243|226|237|1328|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move0-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move0-J.png) / [裁剪](pixels/move0-crop.png) / [差×16](pixels/move0-diff16.png)|
|move1|41533|1259|223|237|1355|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move1-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move1-J.png)|
|move2|41657|1270|219|235|1350|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move2-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move2-J.png)|
|move3|41793|1262|216|231|1349|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move3-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move3-J.png)|
|move4|41943|1208|225|236|1287|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move4-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move4-J.png) / [裁剪](pixels/move4-crop.png) / [差×16](pixels/move4-diff16.png)|
|move5|42097|1234|228|224|1322|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move5-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move5-J.png)|
|move6|42256|1244|228|226|1331|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move6-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move6-J.png)|
|move7|42427|1278|241|226|1369|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move7-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-move7-J.png) / [裁剪](pixels/move7-crop.png) / [差×16](pixels/move7-diff16.png)|
|boundary|3068|76|17|8|82|[A](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-boundary-A.png) / [J](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/originals/r49-boundary-J.png) / [裁剪](pixels/boundary-crop.png) / [差×16](pixels/boundary-diff16.png)|

连续七个相邻姿态对的同屏有符号残差变化最大为 1，双帧球标记内同位置同通道正负翻转为 0。单独看画面中央 10 号球，八幅每幅 286–368 个变化点。足以排查这条路径的大幅跳变，未实测连续转镜、球号全取向、实际落袋或完整播放中的时域变化。D 的 move3 同版重复有 4 点差，move0 切回 A 时有 5 点差，其余同版、撤销和标记恢复均为 0。两处只保存改变点数，无法确认是否与 A/J 残差同点或确定机制，保留严格重复未全过。近景破坏性 D0/C0/S0 各改变 32,271 / 28,167 / 32,142 点，最大 169 / 66 / 104 级，足以确认这些功能实际参与该图，不能推算成本。

完整场景首组 D 创建表墙钟 126.65 ms，GPU 0.61 ms，含整个安装校验 146.92 ms。C 和 S 构表墙钟约 0.16 和 0.65 ms。J 已经过三个单项，表共实配 5,866,880 字节，该次安装 24.87 ms。之后 12 个姿态各臂安装墙钟中位 D/C/S/J 为 21.12 / 17.45 / 16.66 / 24.20 ms，包含诊断程序校验和装配，非每帧开销。D 是主要资源风险。若 C 或 S 单项已足以降低成本而 D 对实际设备无清晰增量，优先选择更轻版本。真机以同包同工作量相对 A 的各阶段 Active 并集、P95、呈现及独立画面为准，不把装配、旧预滤或其他任务的时长混入节省值。

## 程序与对照

[接法](HANDOFF.md) · [生成器](generate.py) · [Swift 模板](Ball49.swift.in) · [自包含产物](Ball49.swift) · [最终程序 SHA](surfaces.json)。唯一基线 [A](A.surface) 与 [W104 原件](../../../output/local-test-runs/d67c21ff6ad148d298847f4c86e8d11b/evidence/B/state.json) 16 份实际 surface 一致。装配前比对完整文本摘要，保留原号码、几何、法线、姿态、灯、球影与光照环境。每个进程只用一个实际计时版本。检查原环境、反射响应与新增纹理对象引用，在复原时只撤销本次绑定，外来失配不得计入成功。动态克隆由 [W104 既有检查](../../performance-audit-20261209/implementation/w104/Rail104.swift.in) 把关。

|相对 A 单独改变|实际问题|
|---|---|
|[D0](D0.surface)|只把球面直射末项改为零。保留台呢亮度、贴图、SH、Fresnel 和镜面。|
|[C0](C0.surface)|只去掉向上台呢点的固定面光积分。保留白色环境 0.26、染色、接触遮挡、落袋过渡和反射消费者。|
|[S0](S0.surface)|只将 split-sum 镜面贡献改为零。原 Fresnel 对漫反射的衰减还在。|
|[D](D.surface)|以桌面位置与球面法线预计算直射。|
|[C](C.surface)|取实际台呢位置的半精度系数，按原灯色还原受光。|
|[S](S.surface)|预合成反射的固定材质响应，并合并相邻等亮灯板轮廓。|
|[J](J.surface)|D、C、S 三项同时装配，单独核对真实组合后的结果。|

前三项仅定位。编译器可一起消去不可达的中间结果，尤其 S0 会失去镜面专用纹理访问。边际时间不能相加，也不是完整球桌可以节省的时间。A 已有 filteredRoom、SH 和 split-sum。未重跑旧 64 次 GGX 或预滤。R19 和 W102–104 的破坏性简化不能分出这三项。[台呢双板合并](../contour/README.md)只提供相邻边消去的几何依据。

## 缓存内容与边界

- D 在预热前由相同裁剪积分生成一份 2193×1161 的 R16Float 表。17×9 个位置覆盖正象限、每格 129² 个八面体映射的单位法线。相对中心面的 x、z 反射对称要求位置与法线一起折叠。按实际 p.xz 取四个格、各自双线性读法线后再插值。输入是当前世界法线，绝不锁定球体朝向。常规球心 y=0.828575，采样点 y=球心高度+半径×n.y。推回的球心偏差超过 0.6 mm 或 p.xz 超出 ±1.27/±0.635 米则按原式。该取值是诊断覆盖条件，未定义产品容差。折叠边、近水平轮廓、微小中心偏差、跨界切换须看残差。桌面与灯具固定，只支持入口规定的场景。
- C 用 [原系数脚本](original-coefficients.py) 中 light 函数直接生成 [32×16 R16Float](cloth49.r16)，未重跑旧网格扫点。纹理按 z 行 x 列，坐标落到首末像素中心。存储的 k 已含 0.26，按 (k−0.26)×灯色+0.26 还原。越界回原积分。此项本来就按高度 0.8 的固定点计算，球升降仍走原反弹、染色及淡出。
- S 从当前绑定的 128×128 RG16Float 读取第 5、6 行。固定粗糙度 0.05 对应 y=5.9，先按原权重组合，再算 0.04×R+G，存 128×1 R16Float。原横坐标、线性过滤和边缘夹紧不变。只借用原响应的声明位置，原资源仍由场景持有。上下两块灯的内部 z 边 CDF 理论上相消，外缘用同面交点、当前球位、反射方向、fwidth 与粗糙度实时计算。浮点消去及 fwidth 会引入差异。房间、台面反射和实时灯边都未烘入球贴图。S 的结果同时包含曲线与合板，不能单归于其中之一。
- D/C/S 名义新增字节 5,092,146 / 1,024 / 256。按臂只生成所需资源，16 球共用，真实 allocatedSize 与加载记录见每份 tables。setupMs 包含装配前生成和同步等待，不含 SceneKit 首次真正绘制的管线编译。D 的计算管线在独立包预热前同步准备，不能直接搬到正式出杆路径。真机准备成本与 Mac 分开。表失配和源变化拒绝整组，诊断无静默替代。

## 复核方法

1. 仓库根目录用 `python3 -B tasks/render-sustained-20261212/ball49/generate.py` 生成。按实际原文匹配每项唯一锚点，生成单文件 Swift、八份程序和系数。正式交接后按 [清单](surfaces.json) 复核，勿重生成正在使用的副本。
2. [轻量核验](../../../output/local-test-runs/1b55d35a255d4267894ea995f584212e/evidence/) 通过 iOS SDK 类型检查和 Mac Metal 校验。使用 16 个替身对象及小纹理，核对实际渲染有变化、换回 A 逐字节恢复和源漂移拒绝。D 首次准备 184.06 ms，GPU 建表 4.28 ms；J 内再次准备 D 为 3.35 / 2.48 ms。两次前置条件不同，只作冷、热成本风险提示。此前 [Swift 字典生成](../../../output/local-test-runs/18cce8af1160414089da6ed3cd236497/evidence/command.log)、[测试 import](../../../output/local-test-runs/3c2ce04d3c2842f3b4b12db4214bfc9e/evidence/command.log) 两次编译失败，原始退出码保留，临时目录经受管流程收回。
3. [完整场景脚本](sample.py) 复用 R46 的原始四机位、日常场景、真实 USDZ、真实反射、拍摄目标和隔离方式。受管 Mac 原生 Designed for iPad 单测试，1400×800、四倍多采样，不接手机。台呢保留当前 Mac 原版，区别于设备 B2 只画球。保存原始 A、D、C、S、J 和近景三组破坏性定位图，另设仅球片尾黑白对照，二者有差异的像素定义为标记区，标记外差异仍然统计。每个版本重复取景，另核 A 还原和标记撤销。四个相机是历史常规、低位、近景及斜俯视。使用同一组实际号码和材质。另设 8 姿态的 10 号球测试，近景每步沿 x 移动 12 mm，绕负 z 轴按位移除球半径滚动，不进入正式求解或真实播放。边界场景分别设置高球、下沉、近库位置，仅是静态压力姿态，不能冒充连续飞球或真实入袋。
4. [判读脚本](quality.py) 读取完整未缩放的 PNG，RGB 单像素最大通道差，列原图、球标记区、标记外、轮廓及亮部。亮部按 A 的 RGB 三通道均 ≥210 作排查，不是孤立镜面项。连续帧看同屏位置上 (J−A) 的相邻变化，包含球面移动，不等于人眼闪烁或同一材质点。裁剪按球标记区选取，近景看 8 号，滚动看 10 号，左 A、中 J、右逐通道绝对差放大 16 倍裁至 255，最近邻二倍显示。统计不使用放大图，不预设容许差异。
