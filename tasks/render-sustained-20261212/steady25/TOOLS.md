# R25-02 · 一张 A16 运杆帧能回答什么

2026-12-14　[前一轮假设](README.md) · [W27 归因](../w27/README.md) · [交接](../../performance-control/render.md#r25-02)

**决定：不为单独量出 `lit21` 占用 A16 窗口。** 若主控愿意根据“台呢是否仍是最大的片元组”决定下一步，且能在原机用 Xcode Metal 调试器分析并保存性能数据，值得在下一次合格的原生运行中附带取一帧。若只有无人值守命令行和未带性能数据的抓帧，取消。材料排名和循环归因的证据强度不同。

## W27 有两条独立证据

1. [编码器 CSV](../../../output/performance-daily-wave27-20261212/A16-counters.csv) 的 SHA-256 与 [A16 抄录](../../../output/performance-daily-wave27-20261212/a16.json) 一致。12 行中以 **Encoder Label** 找主画面 4、7，CSV 的 Index 实为 6、10，FunctionIndex 为 713、1218。GPU 时间 28.849 / 28.702 ms，Fragment Stage Time 95.14% / 95.16%，FS Invocations 各 4,120,864。容易误看的 **Fragment Shader Time 两行都是 −1.00%**，不可用。表里没有逐绘制的片元样本或源码权重，不能拿 FunctionIndex 对接命令 394。
2. [现场记录的 xcodeUI](../../../output/performance-daily-wave27-20261212/a16.json) 另有着色器 Cost 79.37%、次项 4.29%、252 寄存器、288 B 溢出。旧版可以归到台呢，靠的是命令缓冲 4、编码器 4、绑定 381、绘制 394、管线 15、`commonprofile_frag (14)`，再与[归档映射](../w27/map.json)主画面第 3 笔的 58,830 个索引、库 BA0871DC07C7EAEE、台呢源码及绑定资源交叉核实。深度阶段也出现 58,830 个索引。主画面两笔 MG_Gold 甚至共源却使用不同管线。只看名字、索引数或一个管线编号都会漏项或误分。

[当时的程序与机位](../../../output/performance-daily-wave27-20261212/third27.json)为 A16、横向 2360×1640、fps 字段 30、台呢 `8576121e…`。两组来自一次抓帧。历史材料没有当前候选的 `lit21`，也没有旧着色器逐行执行权重。不能将 Cost 乘编码器时间或片元占比换算成台呢毫秒，更不能用它计算当前可省的时间。

## 本机公开工具的边界

核对环境为 `xcodebuild -version` 显示的 Xcode 27.1 (27A9275)，`xcrun -f gpudebug` 指向 `/usr/bin/gpudebug`。下表只列帮助和手册，未打开任何 trace。

|可复查入口|能做什么|对本次决定的含义|
|---|---|---|
|`xcrun gpucapture start -h`、`man gpucapture` 的边界说明|指定进程、边界及次数。Layer 覆盖该层相邻 present 之间的工作，Device 与 Queue 可只覆盖单个命令缓冲。|默认一次不保证取得完整目标帧，帮助中没有一并生成源码样本的选项。|
|`xcrun gpudebug --help`、`man gpudebug` 的 TRACE HIERARCHY、CROSS-TREE LINKS、COMMANDS / profile|可查绘制、管线、库、源码。已有内嵌性能会话可用 `profile list`、`profile load` 查看，性能树有编码器、命令、着色器排名。|**手册明确把新采集 `profile run` 限于 M3/A17+**。不承诺 A16 新采样，也未找到导出逐源行权重的明确命令。打开 trace 默认启动本地回放，不能拿 Mac 结果代表 A16。|
|`xcrun xctrace help export`、`xcrun metalperftrace overview --help`|前者导出 Instruments 数据及可导入格式，后者按进程、图层汇总，能带逐帧时间线。|没有查到从普通 GPU Capture 还原片元逐行权重的公开保证。|
|`xcrun metal-source --help`、`xcrun metal --help`、`xcrun metal-binary-perf --help`|提取对象文件内源码、编译时嵌源与行表、测 AIR 二进制各部分加载。|有源码文本仍缺执行采样。加载耗时也不能代表稳态片元工作。|

**A16 上的图形界面另论。** Apple [GPU 性能分析](https://developer.apple.com/documentation/xcode/optimizing-gpu-performance)区分并行回放的着色器样本、隔离收集的计数器，并说明可导出内嵌性能数据。其新式 Shader Cost Graph 要求 A17 Pro 或 M3 起。[普通着色器编辑器](https://developer.apple.com/documentation/xcode/inspecting-shaders)另有调用树和逐行权重，不能据前一限制排除 A16 的普通分析能力。W27 已实际取得后者中的着色器排名，未验证逐行显示。

[SceneKit 的修改器](https://developer.apple.com/documentation/scenekit/scnshadable)作为代码片段注入框架程序。针对自编库的[嵌源选项](https://developer.apple.com/documentation/xcode/building-your-project-with-embedded-shader-sources)无法证明当前运行时拼接结果保留完整行映射。即使调试器能显示文本，[Apple 对优化后代码的说明](https://developer.apple.com/videos/play/wwdc2018/608/)也指出指令可重排、部分行可没有读数。因此不能把空白行当零，或将共享辅助函数的全部工作归给一个调用者。

## 唯一替代判别 · 同一幅未改画面的片元样本排名

这项判别只改变观察方式。保持当前解、所有材质、光照、球影、反射和渲染顺序，不去高光、不换算法，不做第二版或第二帧。它能决定下一轮还应不应该把台呢放第一位，无法单独验证某个循环可省多少。

1. **取帧前**　排除意外击球，锁定一个已选版本的完整最终程序摘要。第三人称原生竖向 1640×2360、60 档、4× MSAA、16 实球与槽位、双灯、无台面复用。以出杆 +400 ms 起首个触球前、相机与球心固定、可见杆身仍平移的正常帧为准。用现有时序和姿态记录关联该帧与实际呈现目标。不以终端发出命令的时刻代替帧身份。无法定位边界或无法在同一 A16 做带性能的回放，就不安排。
2. **仅一次**　使用已可用的目标层或完整帧范围。确认恰有一份目标主画面及其依赖，核实附件、投影、材质、灯、有效槽权重和原式回退状态。保留原始捕获，同一 A16 上按正常重叠模式分析，另存内嵌性能数据、按管线展开的片元读数及命令关联。隔离计数器仅判断主绘制是否仍受片元限制。选择错误、缺读数或回放不符就停，禁止拿多个帧或异机结果补齐。
3. **先判材质**　按相同分母收集同一主画面全部片元权重，按实际库、绑定、绘制归组，每份样本只计一次。多管线同材质合并，跨材质共用且不能分开的权重放未知组。台呢已确认份额若严格大于任一竞争组加全部未知，才支持台呢居首。若某组已确认份额大于台呢加全部未知，停止优先投入台呢。其余未定。只有混合顶点与片元的管线总数、不同分母或无法拆开的跨通道统计时不排名。
4. **同一份资料若恰有行权重**　核对实际片元入口下所有 `lit21` 调用点、优化后源码和调用树。以完整台呢片元权重为分母，按互斥叶项合并，父子不叠加。设唯一归入该循环的权重为 L，其他明确项为 O，内联重叠、共享调用和缺失归属为 U。只有三者能与总权重 T 对齐时，按 [L/T, (L+U)/T] 判断样本归属。下界超过一半才支持该帧假设，上界不超过一半才反证，含舍入不确定性跨线则未定。行权重无法核对、只有局部百分比或看不到调用链就保留未知，不能专门再抓一帧。该区间仅处理归属不明，不能估计采样波动或可节省的 GPU 毫秒。

本轮未启动 Xcode 界面、枚举或连接设备、使用模拟器、抓取或回放、编译或执行实验。没有修改生产。结论只用于安排取证，不证明上屏、跟手、能耗或温升改善。
