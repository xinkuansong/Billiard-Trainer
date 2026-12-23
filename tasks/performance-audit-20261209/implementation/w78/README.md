# W78 · 用真实回执检查交接时刻

2026-12-14，W77 后的纯离线问题。禁止接触设备、重算旧物理、重放渲染、开启新默认。只读 [W77](../DAILY-3D-WAVE77-20261214.md) 和 [W74](../DAILY-3D-WAVE74-RESULT-20261214.md) 的原始时间，按各自时钟和原顺序处理。

1. W77 已知取景、真实轨迹组和显示时刻。在取景和取表面结束之间，下一笔方向与下一份完整解何时才有可能到位？若仅把读取推到 drawable 到手，能消除多少重复、有无拿到更新的完整解？区分完成更新、正在修改和未开始。不得把正在改动中的状态当作正确画面。
2. 保留每次输入、完整交付和末笔，既不跳过已有有效画面也不预测。以已有显示时间为固定参照，计算在主线程与获取表面的时刻都不变时，分别提前 1、2、3 个刷新周期还剩多少时间。任何负余量均为不可行反例。非负不能证明能做到，尤其没有原生 GPU 提交、执行与交换耗时。
3. 复用 W74 的真实分离时钟，核对获取表面时与实际编码时的修改覆盖和完整写回可读窗口，特别是首拖、松手和终态。检查是否需要在现有相机交接上加求解或末笔等待。未见新收益就不增加等待。W74 没有真实几何标号，不以可读性证明实际像素。两组物理版本、亮度、着色和时间不可互换，不混合生成虚构设备测量。

## 离线结果与复算

见 [W78 结论](../DAILY-3D-WAVE78-20261214.md)。在仓库根目录运行 `python3 -B tasks/performance-audit-20261209/implementation/w78/handoff.py`，仅更新此目录内 [timeline.json](timeline.json) 和 [decision.json](decision.json)。依赖原机本地保留的 output 数据，无需联网、设备、构建或渲染。

- [windows.py](windows.py) 用 [W74 台账](../../../../output/performance-daily-wave74-20261214/ledger.json) 和 [W77 逐进程来源](../w77/review/) 中的 SHA 核对各自 state、block。只读正回执，保留原帧号。由 step.begin 到 end、主线程 return.delivery 到 route/apply 打点、lift 到 released 建立半开区间。它们是程序回调范围，不能当作 SceneKit 锁区间。原生按 will 取样，直绘按 render 调用前的 encode 取样。got 是 nextDrawable 已返回。draw、will、got 内的 n 和 g 是该时点已经返回的笔号及已打完结束标记的代次。外层 n 是对应真实呈现位置的笔号，g 只在原生路径有真实几何证据。displayMs 从第 1 笔接收起算，displayFromLift 从松手起算。所有差值单位 ms，原始时钟为秒。分位取最近秩，中位取中间两值均值。
- [handoff.py](handoff.py) 只在原时间轴查找可用结果，不模拟锁调度或 GPU。summary 是四个原生进程合计。native 的 ahead 逐帧保存模型领先一笔且呈现位置重复的事实，seenElsewhere 只看同一进程。matchedInputs 按 79 笔相同增量、瞄向和模型矩阵交叉查找，不能证明两次负载相同。direct 中 firstSlots 是写回后可能读取的最早正回执对应帧号。withHold 允许把编码前后台已完工、主线程尚未写完的一次交付纳入当前机会，刻意忽略新增等待引起的显示错位。此项只给可赶上的候选上界。noCallbackThroughout 检查从 encode 到 beforePresent 无上述回调交叉，仍非可见几何证明。首拖、持续和松手分列，编号从 0 开始。
- 原件路径和索引 SHA 见各进程 timeline.source。保留 W77 的 3 帧位置未知和原有全部失败。未把历史 W74 的方向反推成轨迹版本，未重算物理。
