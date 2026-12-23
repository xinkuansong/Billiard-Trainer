# R49 / W105 接入约定

2026-12-15 19:51 · 接口先行，待 ready.json 后再冻包。仅 W104 B2 首杆独立进程。R49 在交接前用受管 Mac 做小构建与离屏画质，期间不启动设备构建。W105 若已有排期请写 HOST.md。ready 后停止本组编译，设备线独占。一个 Swift 文件，无新增包资源。

将本目录 Ball49.swift 全文附在 DEBUG 隔离入口的文件级。给 Extreme48 加主线程实例 `private let x49 = Ball49()`。仅允许 `-mode104=B2` 加唯一 `-r49=A|D0|C0|S0|D|C|S|J`，参数由宿主解析。保留原 B2 掩码、灯、球、反射、槽、取景、落袋克隆及末态核验。R47 台呢完全不变。

1. 在调用 setup(s,mat) **之前**（已确认 scene 与反射就绪，尚未生成 meshes 快照）调用 `guard x49.install(s.allBallNodes, arm: tag) else { return bad("r49 install") }`。球根类型 [String:SCNNode]。应用内原材质原位改 surface，A 完全不改。只装一次，按原对象保存，动态克隆共享同一材质。准备在预热前单列，拒绝安装时不测。
2. 在 inspect(s,label:undo:) 入口加入 `guard x49.verify(s.allBallNodes, label: label) else { return bad("r49 verify") }`。包括 B2 的 restore 检查，此时 49 仍在。B2 的 inventory.source 和 result 都应为**本臂**摘要，见 surfaces.json，A 原 dff66135。S0 只删镜面求值，保留参数声明和绑定。用原有 B2 核 16/16 filteredBalls 与 32 对灯。
3. 在 Extreme48.restore() 所有出口之后且只在最终撤销时执行 `let ok49 = x49.restore()`，与原结果并列核验。可把原 restore 改名 restore104 再包一层，两个 Bool 分开求值，失败也撤。setup 失败时也要撤。最后 report 字典追加 `"r49": x49.report`，类型 [String:Any]，含 arm、valid、installed、restored、error、source、result、slots、checks、setupMs、tables。valid 仅在安装、核验、还原均成功时为真。若有自定义需求见 HOST.md 协商。
4. 每臂从原版独立生成。J 为 D+C+S。设备统一测量，先核 A 与 B2 身份。优先共用同包和一次场景资格，不叠加别的改动。原件见 [A.surface](A.surface)。渲染线独立做多机位画质；设备侧真实覆盖图只在非计时进程取。

19:52 三项诊断及 A 原文已在同名 .surface 和 surfaces.json（简单 arm → SHA 字典）。D0、C0 分别只将一次指定函数调用改为 float3(0.0)，C0 保留白色环境项 0.26 和全部下游。S0 只将 // v2SplitSum 到 float F 前的镜面改为零，不动漫反射 Fresnel、原函数和所有参数声明。诊断保留原输入和绑定，编译器仍可消掉不再被消费的依赖，不作相加。验图多次切换时**每臂新建一个 Ball49**，上一个 restore 后再装；A 也同样校验。每次 verify 在主线程对原 16 根做一致性检查，不放每帧。安装/恢复不改变 W104 球节点、灯、台呢或手势。

19:54 S/J 采用固定双灯轮廓合并 + 真实已有 reflectionResponse 的 128×1 半精度标量曲线。S/J 仅在程序声明中借用原 reflectionResponse 纹理位置，改用 ballSpec49 新键，原 KVC 绑定保持且核对原 MTLTexture 身份。D/J 使用 ballDirect49，C/J 使用 ballBounce49。对应 tables 每项为 {key,width,height,format:"r16Float",bytes,allocated,gpuMs,setupMs}，顶层 checks 数组每项 {label,result,slots}，每个 install / restore 内部另有 bind49、beforeRestore49。待 ready 之前均为草稿。

**20:00 已交付，允许 W105 冻包。** Mac 构建已结束并归还，后续仅离线处理 PNG。Ball49.swift SHA256 e78cf182bceb399361ed69838bb7c86f62e1c09c8dd94b56013aa05e3497db1e。核对 `shasum -a 256 Ball49.swift *.surface` 与 ready.json。 [八臂检查](../../../output/local-test-runs/1b55d35a255d4267894ea995f584212e/evidence/audit.json) · [完整场景记录](../../../output/local-test-runs/1b2956c282e34f14b0b5ef2599bf58d6/evidence/attachments/B33A359C-2166-405B-852D-92CB9008A4BA.json)。13 组姿态装配、还原及真实纹理绑定通过，图像统计另见 README，真机端仍以自身资格为准。
