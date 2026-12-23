# R31　每日清台原生实打的隔离接入口

12 月 14 日。**可以进入同包 W30 对 R29 的原生路径验证。暂不放开产品默认，不再重做同姿态离屏。** 首个问题是用户正常进入、运杆、初滚、切临时俯视与退回之后，实际使用了哪个程序，是否还保有正确的球影和解。固定场景的同版重绑已不再是最有价值的单独实验。

## 对低位证据的判断

[复算程序](still.py) · [核对结果](still.json) · [A16 原件](../../../../output/local-test-runs/08500f3b72104800b35635eff1dead95/evidence/) · [现场记录](../../../../output/performance-r30-still-20261214/) · [前次失败](../quality30/RESULT.md)

核过两次归档的运行清单、4,979 项宿主文件和同一 bf6a8f0a 载荷。PID 1590 的第 28 姿态与旧失败记录节点、显隐、透明度、投影和实际 16 槽相同。10 次绘制各自两次读回一致。原材质、同版克隆、重绑与恢复为 8c8e3a0f，候选连续绘制、重绑为 d7bedbb1。两张完整 BGRA8 图仅 3 点绿色通道差 1 级，alpha 无差。新 R29 与旧 repeat 一致，旧 candidate 的另 14 点未复现。当前画面没有显示固定姿态下必然发生的读回或重绑问题，无法排除运动前后状态、间歇性或间接影响。原低位 29、30 重装和全段恢复缺失，严格画面和跨进程解仍未通过。

## 接入口与回退

[事前范围](PLAN.md) · [覆盖补丁](pilot.patch) · [四文件完整摘要与 33 项检查](verified.json) · [生成和验证](prepare31.py) · [会话状态](Lease.swift.in) · [绑定校验](Binding.swift.in)

1. 从 W80 取出相同的源码片段生成、逆变换和灯具判断，去掉 W69/W80 脚本控制器、强制局面、动作逻辑和 UI 补丁。只在独立 DEBUG 包、单臂参数和隔离状态参数齐备时识别请求。W30 臂不替换程序。正式工程、手测版及本工作区源码均未修改。
2. [程序实际生成处](../../../../CuePhys/Core/Scene/MobileReferenceLighting.swift#L543)成功走原 W30 分支才登记材质、当次球影委托、真实浮点过滤能力和容量。[完整建场](../../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L593)完成台呢、房间和样式装配之后，核对最终几何、片尾、程序、实际两灯、配方、固定页面、场所有权和 [16 个实际绑定](../../../../CuePhys/Core/Scene/MobileTableRendering.swift#L172)。仅在装配处尝试非阻塞读锁，核实绑定顺序、节点身份、同一材质、最近一次实际上传的 256 字节。失败保持当前原路径，不强迫设备启用 W30。未给渲染委托增加每帧逻辑。
3. 桌面五球可见且仍绑定标准 16 个节点时，隐藏球继续由真实委托填 0 权重，保留淡出与动态轨迹。若换成五个自定义节点和占位，单凭 16 个槽的长度会误判。本次实测可拒绝顺序逆转、填充、同长度旧字节、委托或材质被替换。后续正常出杆继续使用[原触发时机和呈现层更新](../../../../CuePhys/Core/Scene/MobileTableRendering.swift#L257)。
4. 新建场前、换页、显式重配、[自定义球重绑前](../../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L707)与[临时俯视共享材质前](../../../../CuePhys/Core/Scene/AngleTrainingScene.swift#L1611)显式还原 W30，只撤销所拥有的精确程序，保留当下片尾和球影数据。**打开临时俯视后，本次建场余下部分继续用 W30**，不在关窗时重新安装。这是保守的隔离验证范围，会减少候选覆盖，尚未证明撤销时没有额外编译等待。实际混合负载必须把这部分计入。候选复用键隔离，归还缓存时再检查撤销，[反射烘焙](../../../../CuePhys/Core/Scene/RoomReflectionProbe.swift#L466)仅撤销副本。未知程序不覆盖，身份异常不得计入验收。

## 已验证范围

[受管作业](../../../../output/local-test-runs/e0eb042c60aa4fbdac31c45ec66cfacc/evidence/) · [可执行反例](main.swift.in) · [可选回执增量](receipts.patch) · [回执摘要](observer.json) · [读取实现](Observe.swift.in) · [回执验证作业](../../../../output/local-test-runs/3ccafa7d19564caf9716aad67e091ca9/evidence/) · [本机样例](records.json)

- 两层补丁在独立副本精确应用再逆向还原，局部 iOS SDK 类型检查与 Swift 解析通过。使用原球影委托、真实 SceneKit 节点和材质、原灯具安装与 W30 实测程序及片尾。Mac 的 worldPosition 为 CGFloat，[首次编译不通过](../../../../output/local-test-runs/f03a8900f1d64e71af2c2629e66fc004/evidence/command.log)，Mac 夹具改读同一节点的 simdWorldPosition，iOS 原代码保持。验证实际写入的 R29 与 W80 字节相同，恢复 W30 后 256 字节当前球影保留且继续变化。阶段回执能识别正确绑定、撤销前后同一对象、更新后数据和错序。
- 夹具用简化场景和平面、AO 属性占位、测得的原程序与几何，未启动完整 App 或调用 GPU 绘制。检查的是原委托的模型位置更新及材质转换，未验实际原生呈现层回调、动态球影、完整反射图、页面切入切出和归还时间。回执夹具注入 R29 选择值，模拟日志接收器，不等于设备已命中。上次共享材质的临时俯视风险见 [R28](../../travel28/README.md)。

## 给设备线的最小衔接

- 只在新的隔离副本，先校验 verified.json 的 inputs，用 patch -p1 -F 0 -f 应用 pilot.patch，复核 outputs。首次验证加 receipts.patch，再查 observer.json 的 outputs。按相反顺序可还原。不叠加 W80、W81 或交付调度候选，不需要另写算法。由设备线负责独立包、签名、现场保护与测试宿主。包标识 com.youbilliards.r31native，Debug，保留 -v50.inMemoryStore、-freeLayout.ephemeral、-v53.authenticatedProfileFixture。每次进程只给 -r31=W30 或 -r31=R29 一个参数。禁混 -w69Arm、-rendering.*、-r21*、直绘或备选光照。
- 首次开启 -dailyLayout.probe。记录位于 Library/Caches/daily-layout-probe.jsonl。按实际 PID 取本次新增片段，使用本目录 receipt.py 加路径、PID、W30 或 R29 三个参数复核。无参数只验证样例与五个反例。setup 需实际材质摘要、16 槽、verified=true。fallback 不计候选命中。若触发 preview，撤销前后物体 ID 相同，表面从 458e1b5f 变到 8c41d791，其余几何、片尾和当前槽位相同。检查反射 live/copy，复制品应回 W30 并清零球影。缓存命中不一定烘焙，未发生的事件保持未验。withoutExit 非空说明没有闭合撤销。内存地址限进程内使用，不能当作跨生命周期代次证明。
- 最小范围是同包两臂真实每日清台进场，经过满桌运杆和初滚、低位连续转向、临时俯视、返回和重入。用现有输入及呈现记录关联，检查起止时和撤销后实际程序、球影、画面、原序解和最后一笔。若 ID、配方、画面或解未对齐，先停止推广并保留现场。不要为单个静止姿态补拍。首次回执使用文件 I/O，不用于计时或能耗背书。若资格通过，再按主控安排进行等条件整局测量。

**最终边界**　[实际 W30 条件](../../../../CuePhys/Core/Scene/StaticClothIrradiance.swift#L242)要求每日清台且设备明确不支持 32 位浮点过滤。支持该能力的设备可走另一套静态场与库边材质，当前收益不能外推。W80 仅证明 R29 相对 R21 两对满桌运动改善。跨路径收益、首建、撤销峰值、连续低位、跟手、节电和温升仍需实测。
