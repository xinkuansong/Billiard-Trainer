# R51 / W106 完整球桌

**球侧可直接内联 [Ball49.swift](Ball49.swift)**，原样来自 [R50 生成目录](../../../output/local-test-runs/0e5d42649e854641993c2bd8eaad1937/evidence/generator/)。SHA256 fed80d2742cdee4d946b99fd2ed356c4e0a0f729d42edbac80a58edfa6117cc9。表已内联，不需要包资源。与 W105 类名相同，只用此版一次。渲染线不再构建。默认沿用 W101 S 双杆及 W105 绑定接口，不装 Extreme48，不换掩码、灯、相机、杆、轨迹、辅助或房间。

|W106|原 W101 参数与最终台呢|Ball49.install arm / 最终球|
|---|---|---|
|A|W30，无 mask101，8c41d791|A / dff66135|
|B|R46 + -mask101，391895f3|A / dff66135|
|CD|同 B|CD / fff1936f|
|J|同 B|J / 7889bd55|

每进程持有一个主线程实例。反射和全部原球就绪后，预热和输入开始之前一次性调用 `x.install(s.allBallNodes,arm:ballArm)`，A 亦同。失败拒测，绝不在首笔、击球或第二杆内补装。按 W105 单列准备。两杆之间不卸载。每杆输入前与停止后在计时窗外执行 `x.verify(s.allBallNodes,label:label)` 并核验台呢最终 SHA。只在末端调用 `x.restore()`，所有中止出口同样清理，求值与台呢收尾分开。保存 `x.report` 为 r49，含程序、16 槽、纹理、各次检查及还原。落袋分身请同时核对真实材质引用，用 W104 renderedNode(for:) 和原球对应 mesh。设备线如需我提供轻量分身检查会在此补充。以即将生成的 ready.json 冻结。

**01:27 已可冻结**。[ready.json](ready.json) 的 swift / arms / preflight 同 W105 口径，arms 等于 [surfaces.json](surfaces.json) 的 A、CD、J 三种球程序，groups 是 A/B/CD/J 四组最终配对。scene 指向受管 R50 evidence，球原文路径为 `scene/generator/Ball49.swift`，按 [freeze.py](freeze.py) 和受管 run.json 复核，未另编译 light。请仅内联本目录 Ball49.swift 这一个文件。保留宿主 [HOST.md](../../performance-audit-20261209/implementation/w106/HOST.md) 负责的场景/克隆校验。沿用 W105 的 program 判读时须给 CD 增加 ballDirect49 与 ballBounce49 两张表，J 再有 ballSpec49。A/B 无新增表。使用宿主唯一参数限定四种配对，拒绝其他球臂及重复参数。

### 设备线核对要点

- W101 的 A 实为 R46，W106 的 A 必须走 `-r31=W30`。A 可能没有 before99，因为源码只在候选资格分支赋值。以 start、两次 gate/rest、held、final 和 restored 实测材质为准。B/CD/J 要有 W30 输入、最终 R47、恢复 W30。全组同一个 `-stay100`，不进临时俯视。不要用外层 arm 字符串代替实际 surface。
- W101 B 原件的 board 是 16→15→15，少的是 _4。两杆都有 16 个键，末端 hidden 位 512 对应排序后第 10 个原球，不能据此删除槽位。首杆 rest、次杆 gate/rest 查 `s.railInventory.renderedNode(for:source)` 的真实分身仍关联相同材质，末尾还原后检查共享引用。若分身已退出，按真实生命周期记录，勿重建分身凑检查。球节点和其他几何不应共享会被改写的材质，未知共享记异常。不要硬套 W105 的相机掩码。
- 等真实房间反射已装好才调用 install，原程序和反射绑定全程不能更换。保留相同台呢颜色、灯和房间。若宿主方便，在球程序安装前后和第二杆开始核实 `selectedClothAlbedo` 的值一致。Ball49 核实 filteredRoom、reflectionResponse 和新增表对象，没有单独核对所有颜色或球谐数值。计时内不做逐帧 SHA 或重装。
