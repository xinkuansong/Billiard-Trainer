# iPad 性能会话交接

由「[调研] iPad发热卡顿性能测试方案」追加。遵循[协作约定](WORKFLOW.md)，详见[性能实施记录](../performance-audit-20261209/implementation/CURRENT.md)。

## W65-01

2026-12-14 · 已收尾，保留隔离候选。A16 iPad 每日清台 3D，第三人称、固定 16 球、60 帧档，同一包各打一杆。A 沿用 W64，B 仅合并尚未领取的普通刷新通知。正式版 W47 无此自建队列，未改动。

- 停球时待执行请求从 83 降至 1，停后第 1–7 秒编码从 70 降至 1。击球期间 46.93 → 46.70 FPS，未见提速，节电与温升收益未测。
- B 末次补刷无有效上屏回执，动画、球体旋转和求解逐位一致性未通过。接入前先核实末帧与运动画面，分离求解差异。运动期瓶颈另查。
- [报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE65-20261214.md) · [配对数据](../performance-audit-20261209/implementation/w65/result.json) · [停球后数据](../performance-audit-20261209/implementation/w65/tail.json)

## W66-01

2026-12-14 · 原生单杆已收尾，A16 真机第一窗口归还，独立包已移除。原生 SCNView 保留 W47、W30 与双灯，复用 W65-A 的 16 球、第三人称、60 档。仅在隔离副本增加上屏与球杆子节点探针，未改生产。

- 出杆至停球 48.21 FPS，≤20 ms 占 77.91%，运动中最长连续超限 1 次。运杆 36.92、滚动 50.23 FPS。首个杆位变化上屏 +138.87 ms，停后 +822.56 ms 末帧对上节点终态，1–7 秒无再绘。
- 运杆去首 200 ms 后，取到 drawable 至下一帧 will 中位 22.13 ms，34/34 超过 20 ms。建议优先对齐这一段的线程栈、GPU 与交换。两次零回执、相对 W65-A 的碰撞顺序与时长差异保留，未证实功耗、发热或整屏等价。
- [报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE66-20261214.md) · [数据](../performance-audit-20261209/implementation/w66/result.json) · [逐帧](../performance-audit-20261209/implementation/w66/ledger.json) · [阶段分解](../performance-audit-20261209/implementation/w66/stages.json)

## W66-02

2026-12-14 · R20-02 设备交付完成，run `1543aab53b734b9cb1cdc7a32e6aecac`，PID 1207。A16 区域网未充电，亮度 75%，采样热状态正常。W65-A 第 52 帧机位，16 槽满桌与合成五球，已确认独立签名、生成物身份及原版恢复。只执行渲染组的成本定位入口，未改生产或 R20。

- 8 组配对，标记面积 6.44% / 2.45%。目标区域高光置零的离屏整帧 GPU 配对差中位数为 2.244 / 0.807 ms。脚本四项判定均真。满桌仍有 2 个标记外差异超过 1 级，交渲染组与主控复核。改画面仅用于定位，不代表原生帧率、等价或节电。
- [汇总](../../output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac/evidence/summary20.json) · [设备原件](../../output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac/evidence/Lamps/) · [身份](../../output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac/evidence/identity0.json) · [作业回执](../../output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac/run.json)。独立包已移除，[前](../../output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac/evidence/pre.txt)与[后](../../output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac/evidence/after.txt)的相关安装清单相同。临时构建区已回收，第二窗口结束。

## W67-01

2026-12-14 · 原生短采集在出杆前停止。run `dedece3851c545fda0ac19752208af6b` 的独立构建成功，W66 初始盘面和机位一致。xctrace 找不到 PID 1218，设备仍可见该进程。无触发、无 trace、未重试。独立包已移除，应用清单一致，受管工作区已回收，A16 窗口归还。未改生产。

- 持续运杆 W65-A/B 的 GPU 完成间隔均值 23.65 / 23.67 ms，33 对相邻 GPU 时段均重叠。W66 原生取景间隔均值 23.67 ms。支持优先查 GPU，不能量化原生各项等待。若主控仍需补证，改用 W59 已成功的 xctrace 直接启动方式，不再按 PID 附加。
- [报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE67-20261214.md) · [离线数据](../performance-audit-20261209/implementation/w67/offline.json) · [工具错误](../../output/performance-daily-wave67-20261214/device/shot/record.log) · [清理](../../output/performance-daily-wave67-20261214/device/close.json)

## W67-02

2026-12-14 · [报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE67-20261214.md) · [阶段汇总](../performance-audit-20261209/implementation/w67/summary.json) · [逐帧命令](../performance-audit-20261209/implementation/w67/timeline.json) · [W67-01 之后独立补录的原件](../../output/performance-daily-wave67-20261214/launch/device/shot/) · [移除](../../output/performance-daily-wave67-20261214/launch/device/close.json) · [回收](../../output/local-test-runs/2e1b68c1d0d24380ae8fdafb7526d522/run.json)。原生 W47/W30 双灯，A16 单杆直接启动 PID 1226，47.93 FPS。设备窗口释放，未改生产。

- 持续运杆 / 滚动片元平均 23.67 / 19.84 ms，35 / 281 帧均超过 60 档预算。取到表面至下帧取景的 86.68% / 87.57% 时间明确阻塞于 beginFrame。290 次均有 3 帧在途，最早命令完成后约 0.04 ms 解除。优先减轻整帧片元，不能叠加计作 CPU 节省。
- 首两帧零回执有系统交换，第 3 帧取表面另阻塞 66.56 ms。持续段 67 个慢间隔中 35 个合成已结束，余量最多 1.70 ms，系统截止未证。1 个正回执缺系统交换，跨运行求解及末盘有细微差异，未证逐位等价、降温或省电。下一窗口按主控只执行 R21 roll。

## W68-01

2026-12-14 · [R21 roll 方案](../render-sustained-20261212/clear21/README.md) · [运行前核对](../../output/performance-daily-wave68-20261214/preflight.json) · [受管证据](../../output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/) · [设备原件](../../output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/Lamps/) · [逐帧差异和时序](../../output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/summary21.json)。仅 roll，A16 PID 1261，复用 W65-A 第 52–59 帧，满桌 16 槽，第三人称，1640 × 2360，4× MSAA。W67 已先回收，无并行导出。开始可用 15.38 GiB，预留作业 4 GiB 和最低 5 GiB。签名隔离、未改生产。

- 512 条离屏串行计时命令。8 轮配对均改善，中位降幅 15.18%，同版绝对漂移中位 0.18%，顺序分组降幅 15.33% / 14.51%。GPU 中位 22.65 → 19.20 ms，P95 46.50 → 41.37 ms。五项初筛均真。慢帧仍高，同版末轮漂移 6.17%。未证原生上屏、稳定 60、节电或降温。
- 各帧两分支均命中，同版、恢复和最终原版摘要相同。候选每帧 8–20 个像素相差最多 1 级，Alpha 一致，相邻差分峰值 1。标记外共 4 处，get.id 208 / 216 / 224 各 2 / 1 / 1。交渲染会话与主控复核，未判视觉等价，未执行 turn。
- 计时各段热状态 0。仅移除本次独立包。[移除回执](../../output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/remove.txt) · [安装前](../../output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/pre.txt)与[安装后清理清单](../../output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/after.txt)一致。[工作区](../../output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/run.json)已回收，A16 窗口归还。

## W68-02

2026-12-14 · 主控确认 roll 后单独授权 [R21 turn](../render-sustained-20261212/clear21/README.md) · [受管证据](../../output/local-test-runs/ef5443c79c4d408ea5dc80deb8044415/evidence/) · [设备原件](../../output/local-test-runs/ef5443c79c4d408ea5dc80deb8044415/evidence/Lamps/) · [汇总](../../output/local-test-runs/ef5443c79c4d408ea5dc80deb8044415/evidence/summary21.json)。A16 PID 1266，W65-A 第 325–332 帧，16 球固定，8 个机位，沿用 32.070499° 与隐藏球杆假设。与 roll [构建输入一致](../../output/performance-daily-wave68-20261214/turn/source.json)，未复跑 roll。

- 五项初筛均通过。512 条离屏命令，8/8 轮同向，配对降幅中位 20.07%，同版绝对漂移中位 0.51%，顺序分组降幅 20.29% / 19.90%。GPU 中位 21.19 → 16.95 ms，P95 22.35 → 18.25 ms，8 个输入各自 P95 均改善。每帧 12–19 点相差 1 级，Alpha 一致，相邻差分峰值 1。get.id 1300 / 1316 各 1 个标记外差异。精确转镜投影、画面等价、原生上屏、耗电和发热均未证。
- [初始余量](../../output/performance-daily-wave68-20261214/turn/preflight.json) 14.46 GiB，计时热状态均 0。仅移除本次独立程序，[前](../../output/local-test-runs/ef5443c79c4d408ea5dc80deb8044415/evidence/pre.txt)与[后](../../output/local-test-runs/ef5443c79c4d408ea5dc80deb8044415/evidence/after.txt)清单一致，[工作区已回收](../../output/local-test-runs/ef5443c79c4d408ea5dc80deb8044415/run.json)。A16 归还。未改生产。按主控先离线准备 W69。

## W69-01

2026-12-14 · [完整报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE69-20261214.md) · [冻结预案](../performance-audit-20261209/implementation/w69/PLAN.md) · [四杆原件](../../output/performance-daily-wave69-20261214/device/) · [主指标与差异](../performance-audit-20261209/implementation/w69/result.json) · [末帧](../performance-audit-20261209/implementation/w69/edges.json)。run [e1774848183d4b3a94920534678d6ca4](../../output/local-test-runs/e1774848183d4b3a94920534678d6ca4/run.json)。独立包一次构建，原生 SCNView 同包 ABBA，起止实体程序 N/B/B/N。A16 四进程就绪相机、球位、16 槽相同，热状态均 0。

- 两对均改善，整杆平均 48.03 → 56.36 FPS，≤20 ms 均值 77.81% → 95.52%，合计慢间隔 144 → 34。持续滚动 50.35 → 58.97，持续运杆 42.43 → 49.73。首个正回执两对均提前，停球到首回执均更晚，首次球终态一好一差，各杆末帧对上本进程终态。
- 两对都有事件与三球末位差异，同版也有，未判逐位一致。规则、末次目标、初始输入一致。不能证明稳定 60、像素等价、省电或降温。未改生产。[独立应用清理](../../output/performance-daily-wave69-20261214/device/close.json)和受管回收完成，归还此窗口。下次仅在批准窗口内复用冻结签名包或同包候选，建议见报告。按主控转入 R22-02 条带版。

## W70-01

2026-12-14 · 仅 [R22-02 条带版](../render-sustained-20261212/stroke22/strip/README.md)，A16 PID 1286。[受管证据](../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/evidence/) · [原始回读](../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/evidence/Lamps/) · [汇总](../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/evidence/summary22.json) · [冻结输入](../../output/performance-daily-wave70-20261214/source.json)。W66 触球前 43 个重建姿态完整 BGRA 对照、恢复、回退及命中检查通过。3 个标记各 1,453,121 点，保留中央参考的 90.81%–90.93%，越界和非子集均 0。交渲染组复核轮廓和实际覆盖。

- 离屏串行消费 GPU 中位 25.00 → 15.16 ms，P95 30.68 → 17.13 ms。两顺序分别省 40.41% / 39.86%，同版漂移中位 0.18%。首帧走原版、42 次读表的模型计入一次热建省 36.65%，计入冷建 GPU 省 34.38%。条带实配 15.56 MiB，含临时解析共 45.88 MiB，未含其他开销。[冷建与首读原始时间](../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/evidence/Lamps/setup.json)分别给出冷建 GPU 50.48 ms、墙钟 617.72 ms，首次实际消费 GPU 29.71 ms、墙钟 592.64 ms（firstC[6]−firstC[4]）。两段独立墙钟相加 1,210.37 ms，不含中间哈希等测试工作。[737.986 ms 的定义](../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/evidence/reduce22.py#L73)为冷建、首次实际消费及后 42 个姿态热消费的 43 帧 GPU 合成估算，不能当作首次等待。热建 GPU 中位 24.88 ms。首要问题是异步准备和失效保护。只用于固定状态运杆，未证原生帧率、进程峰值、节电或温升改善。
- [启动前](../../output/performance-daily-wave70-20261214/preflight.json) 12.70 GiB 可用。未充电，前台样点亮度 75%、热状态 0、低电量关。仅移除本轮独立包，[前](../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/evidence/pre.txt)与[后](../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/evidence/after.txt)清单一致。[作业已回收](../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/run.json)，归还 A16。未改生产，不再启设备。下一步 W71 仅做第一人称调瞄离线准备。

## W71-01

2026-12-14 · [原生满桌第一人称拖瞄报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE71-RESULT-20261214.md) · [同包 ABBA](../../output/local-test-runs/67bd817f619d433c9db97b7d20332e1e/run.json) · [原始记录](../../output/performance-daily-wave71-20261214/device/) · [逐项差异](../performance-audit-20261209/implementation/w71/detail.json)。给渲染组 R21-03 的回执为两次 B 均命中 Swift 生成的 W69-B，12 次台呢实物回读均按 N/B/B/N 命中，双灯与 16 槽相符。未改生产。

- 每段 79 笔，完整正回执 54.80 / 54.55 / 54.58 / 54.86 FPS。严格匹配 20 / 33 / 37 / 28，但[呈现取景](research/aim.json)为 44 / 45 / 42 / 50，未证跟手收益。首正 128–133 ms，每段另有 2 个零回执。实发和主线程到达节奏均不同。求解 21 / 26 / 26 / 25，末笔均采用，85 代应用晚于末笔相机回执，轨迹显示代次未证。事件、末盘、相机矩阵及截图差异保留。未证省电降温。
- [独立程序已清理](../../output/performance-daily-wave71-20261214/device/close.json)，工作区已回收，归还 A16。W72 先离线查持续重复取景与主线程等待，不占设备。

## W72-01

2026-12-14 · [持续调瞄定位](../performance-audit-20261209/implementation/DAILY-3D-WAVE72-20261214.md) · [98 处时间线](../performance-audit-20261209/implementation/w72/timeline.html) · [逐帧](../performance-audit-20261209/implementation/w72/phase.json) · [相邻分析](../performance-audit-20261209/implementation/w72/sequence.json)。只读 W71 原件。按 W62 的 will 时间切持续段，237 次正回执中 98 次重复，均已发出下一笔。重复帧 97/98 的前一帧取纹理 >5 ms，新取景仅 5/139。90 次下一笔在处理，另 5 次处于完整应用、3 次紧接旧代轨迹写回。83 笔长回调均与取纹理重叠 >5 ms，末次长交叠结束到回调返回中位仍有 6.08 ms，不能将重叠全算为锁。取景到正回执中位 64.60 ms。4 个全段长回调例外均是首笔，仍暂缓。

- 建议独立于画面对照，只补一次 W71-B 同台呢的 16 球联合直绘候选，E1/F1、W61 页面交接及 W64 球杆修正，复用 B1/B2，补剩余耗时、队列、方向及末笔。未动真机、构建或生产。按主控另行准备 W73 同局画面，不夹带上述候选。

## W73-01

2026-12-14 · [整窗结果](../performance-audit-20261209/implementation/DAILY-3D-WAVE73-RESULT-20261214.md) · [低位](../../output/performance-daily-wave73-20261214/device/low/result.json) · [第三人称满桌](../../output/performance-daily-wave73-20261214/device/third/result.json) · [少球](../../output/performance-daily-wave73-20261214/device/sparse/result.json)。A16 原生 W30 同局同姿，N、同版 N、R21 B、恢复 N。三组同版和恢复零差，B 各 9、12、12 个像素差一级，**严格一致未过**。各解前后一致。满桌恢复 N 后 2D 往返六个对象均复用，解无差异。未测 B 切换、动态、能耗或温升。未改生产。

- [独立标识已移除](../../output/performance-daily-wave73-20261214/device/close.json)，[工作区已回收](../../output/local-test-runs/c7014b0e9e2f49628e9e3fd623bd685e/run.json)。08:16 可用 8.43 GiB，W75 要保留 5 GiB 加 4 GiB 构建拉回预算，当前暂不占用 A16。已审清 [W68 到当前的 11 份差异](../performance-audit-20261209/implementation/w75/review.json)，先准备 W74 离线候选，资源允许时再进 R23，保留其他工作与原件。

## W74-01

2026-12-14 · [持续拖瞄离线预案](../performance-audit-20261209/implementation/DAILY-3D-WAVE74-20261214.md) · [隔离候选及边界](../performance-audit-20261209/implementation/w74/README.md) · [源与输入身份](../performance-audit-20261209/implementation/w74/frozen.json)。W61 联合直绘、W64 球杆修正和原 W71-B 的 R21-03，保留满桌 79 笔、原实时调度和所有求解。九份源文件语法与合成时序边界通过。按 will 切持续段的参照为 34、32，按显示切为 36、34，另保留原 W71 切点。末笔相机和解分开看。没做应用构建、真机或生产修改。无收益结论。W75 先按主控窗口执行，W74 实机另等排期。

## W75-01

2026-12-14 08:30 · [A16 单球遮挡分支](../performance-audit-20261209/implementation/DAILY-3D-WAVE75-20261214.md) · [完整汇总](../../output/local-test-runs/2590fb1c33ee47baa5bed3896ecdce7d/evidence/summary23.json) · [原件](../../output/local-test-runs/2590fb1c33ee47baa5bed3896ecdce7d/evidence/Lamps/) · [容量](../../output/performance-daily-wave75-20261214/resource.json)。PID 1322，8 姿态，A=N=029ad2fb，B=896f7ba6。整包离屏 GPU 配对中位少 6.55%，8/8 同向，运杆少 7.40%，滚动少 6.09%，两段各有 1 轮反向。P95 44.41→41.15 ms 仍高。运杆四张零差，滚动 6/2/1/3 点各一级，标记外零差。七项离屏初筛通过，无逐像素一致或真实上屏、能耗、温升结论，不改生产。

- [独立包已卸载](../../output/local-test-runs/2590fb1c33ee47baa5bed3896ecdce7d/evidence/remove.txt)，前后清单相同，[工作区](../../output/local-test-runs/2590fb1c33ee47baa5bed3896ecdce7d/run.json)已回收。最低可用 7.26 GiB。A16、磁盘与传输窗口已归还，主控可发 Mac mini 快照。W74 余下脚本已备，等上传结束通知后再构建。

## W74-02

2026-12-14 · [联合直绘短拖](../performance-audit-20261209/implementation/DAILY-3D-WAVE74-RESULT-20261214.md) · [原件](../../output/performance-daily-wave74-20261214/device/direct/) · [逐帧与求解](../../output/performance-daily-wave74-20261214/ledger.json) · [视线与边界](../../output/performance-daily-wave74-20261214/detail.json)。仅计时变量改名后单次 A16 运行。按 will 切新方向 34/59、32/58 → 59/59，57.78 次/秒，按显示切 61/61。接收到显示中位约 76.48 → 33.18 ms，持续回调长间隔 25、24 → 0。59 笔视线检查占回调 326.08/350.60 ms，每笔 18 次。取纹理中位仍等 10.60 ms。

- 起步首次正显示 116.52 ms 对应第 5 笔，松手后两次新增 33 ms 间隔。30 次拖动内求解有 29 次算完时已有新请求。末笔相机、85 代解分别到达，画面、末位及事件参数有差异。电量对历史 75→65%，非同轮配对。只过方向初筛，不接入。[独立标识已清理](../../output/performance-daily-wave74-20261214/device/close.json)，两工作区已回收。按主控独立推进 W76 原生，不带直绘。

## W76-01

2026-12-14 · [原生同杆](../performance-audit-20261209/implementation/DAILY-3D-WAVE76-20261214.md) · [两进程原件](../../output/performance-daily-wave76-20261214/device/) · [分段读数](../../output/performance-daily-wave76-20261214/incident.json) · [时序](../../output/performance-daily-wave76-20261214/timeline.json) · [失败](../../output/performance-daily-wave76-20261214/window.log)。**整组无效**。A1 1335 与 B1 1339 各自命中 029ad2fb 与 896f7ba6。B1 首停前 857 ms 已转镜，首停后 2575 ms 又出杆、3586 ms 触球，尾段状态不符即停。B2、A2 未启动。第二杆来源未证，停后 1 秒到第二杆前无正回执。

- 只读首杆。解、事件、末球心同。运杆慢 8→5，杆身平移 34.03→37.55 次/秒。触球后两秒慢 8→3，球心 53→55.5 次/秒。整杆 56.23→57.68 FPS，慢 17→8，后段镜头不同，运杆 P95 均 33.33 ms。仅是线索，不接入。无功耗结论。[清单恢复](../../output/performance-daily-wave76-20261214/device/close.json)，[工作区已回收](../../output/local-test-runs/67372793dbc146baa488c7d70ffa3d5d/run.json)，A16 归还。按主控只离线准备事件归因，未复跑。

## W76-02

2026-12-14 · [额外击球来源准备](../performance-audit-20261209/implementation/w76/origin/README.md) · [三文件增量](../performance-audit-20261209/implementation/w76/origin/extra.patch) · [离线摘要](../performance-audit-20261209/implementation/w76/origin/offline.json)。原脚本单次，正常页面也能进入 play；旧样本无触控来源，不能归咎于人或程序。只在同一独立诊断包观察窗口触摸、页面、脚本、实际接受与原标记，三文件解析、观察器 SDK 类型检查、七组模拟序列完成。未完整构建、未再用 iPad，运行期转发和开销未验。不改生产。下一窗口若查来源仅建议一杆 B 加七秒尾段，不拼旧组，不复跑已过项。等主控安排。

## W74-03

2026-12-14 · [同笔视线与求解离线判定](../performance-audit-20261209/implementation/w74/overlap/README.md) · [时限](../performance-audit-20261209/implementation/w74/overlap/timing.json) · [主线程交付](../performance-audit-20261209/implementation/w74/overlap/main.json) · [改选反例](../performance-audit-20261209/implementation/w74/overlap/limits.json)。复用 PID 1329，持续 59 笔中 23 笔入队。请求到入队中位 8.737 ms，后台等候 0.015 ms。原时限约 6 笔可重叠，4 笔提前完成时主线程仍在输入，另 2 笔仍晚。固定实测求解和写回开销，模型未新增提前交付帧。后续时钟一起提前可能改选 40、48、61、77 代，不能证明等价。

- 不改生产、TP15 或 W47，未构建、未连接设备。全发会多 36 次，约 +156.5%，不推算耗电。建议等同一批真实求解加速证据。六笔赶在下一笔开始前算完并容纳原写回所需降幅中位约 28.3%，23 笔赶上自身编码即使忽略回传及等待也需中位 66.7%。仅作时限判断。该方法停止。

## W74-04

2026-12-14 · [球对筛选独立复核](../performance-audit-20261209/implementation/w74/positive/README.md) · [数值及散列](../performance-audit-20261209/implementation/w74/positive/audit.json) · [算式](../performance-audit-20261209/implementation/w74/positive/bounds.py)。复用 [123,136 条原记录](../../output/local-test-runs/32d7feb66fe0440f83a80b69aeb91c5c/evidence/raw.json)。现行 f2adc4bf 求根器与 5c03ed61 筛选在同系数、常规 Double 舍入、原守卫下成立。三条非退化出口均检查成对保存的最优点及残差，去重不造根。计入极值和舍入后仍高于原接受界。当前直库和弧库变化未改变球对片段。

- 保留函数内提前返回 nil。严格正值仍可能有旧版认可的近似根，三维可排除时 XZ 兜底仍可能命中，报告给出两例。禁止改成引擎跳过整对或预写负缓存。仅复核误排，未编译、重放、用机或改生产。整杆及真实体验收益另判，建议主控锁定原插入位置、守卫及旧解依赖。

## W76-03

2026-12-14 · [来源检查通过](../performance-audit-20261209/implementation/w76/observed/REPORT.md) · [B0 原件](../../output/performance-daily-wave76-observed-20261214/device/B0/) · [判读](../../output/performance-daily-wave76-observed-20261214/device/check.json)。新受管 9154bac9，冻结 4979 件一致，旧物理 3cc684c2，独立程序 c016be1b。A16 PID 1349 命中 R23，脚本、接受各一次，触摸和按钮零，停后覆盖 7.196 秒，窗口恢复，热正常。旧 B1 来源仍未知。无生产变更。按授权续用同包做新 ABBA，B0 不入组，结束统一回收。

## W74-05

2026-12-14 · [四点排序复核](../performance-audit-20261209/implementation/w74/sight-order/README.md) · [逐笔](../performance-audit-20261209/implementation/w74/sight-order/rows.json) · [界限](../performance-audit-20261209/implementation/w74/sight-order/bounds.json)。只读 W74。建议第二低点先查，原编号 2、1、3、4。持续组查 1/2/3/4 条各 0/467/0/595 组，按同端点结果不变可少查 467/3314（14.09%），原被省线段累计 40.709 ms，每笔中位 0.696 ms。四条不假定通。动态最近被挡点优先持续净省 12–1839 条，起步最差反增 31 条，持续最多新增 408 条未测段。旧耗时不能当实际节时。W26 分过点，W27 与 W31 等保留原序，未查到相同排序对照。无生产变更或新增试验。

## W69-02

2026-12-14 · [iPhone 16 Pro 独立满桌短测](../performance-audit-20261209/implementation/w69/phone/README.md) · [实际原件](../../output/performance-w69-phone-20261214/landscape/device/A1/) · [分段与回执](../../output/performance-w69-phone-20261214/landscape/results.json) · [手测入口](../../output/performance-w69-phone-20261214/landscape/device/manual/state.json)。首次准备未出杆，已保留。修正手机横屏检查后，PID 63280 以 60 档、2622 × 1206、4×、双灯原生第三人称完成一杆。400 次正回执，整杆 59.34 FPS，399 个内部间隔均 ≤20 ms。运杆 55.60、滚动 59.99 FPS，首个正回执 88.72 ms。原生台呢实际 8f4324d0 与 W69 的 8c41d791 不同，未启 R21，不能算增益。七秒尾态匹配。仅一杆，未测能耗温升。

- 无参数 PID 63287 已确认 16 球待击。「球迹满桌」独立保留，原安装均在，临时局面。两个构建工作区已回收。仅手机任务，无生产改动，其他任务继续停止。

## W69-03

2026-12-14 · 用户直接要求手机实打分段记录，[专项记录](../performance-audit-20261209/implementation/w69/phone/manual/README.md) · [安装身份](../../output/performance-phone-hands-20261214/device/changed.json) · [构建回收](../../output/performance-phone-hands-20261214/release.json)。记录器只在「球迹满桌」独立包，使用真实主桌呈现、击球阶段、供电与电量、系统热等级。无线安装超时后独立包路径已更新，未重复安装。检测正式版进程在用，待空闲确认后前台自检和无参数实打入口回读。生产与 iPad 无变更。

- W69-03 已完成。[报告](../performance-audit-20261209/implementation/w69/phone/manual/README.md) · [真机记录](../../output/performance-phone-hands-20261214/device/play20/chunks/) · [分段](../../output/performance-phone-hands-20261214/device/play20/phases.json) · [逐杆](../../output/performance-phone-hands-20261214/device/play20/session.json) · [热状态对照](../../output/performance-phone-hands-20261214/device/play20/heat.json)。用户同意切前台后自检 535 个正呈现，无参数文件持续写入。首桌用户明确未打，按要求重开。PID 63338 实打 204.19 秒，20 杆闭合，整杆 59.51、滚球 59.93、运杆 56.63、台面拖瞄 58.66、镜头 58.89 FPS。第 14 杆 129.36 秒热状态正常→轻度，本人体感稍微有点烫，滚球前后 59.93→59.94。拔线亮度 75%，电量仅一次 80→75%，不能精确归因。上次同画质、同原生台呢，缺手打负载和温度对照，本次记录器及局域网检查有新增成本。独立包保留，Mac 工作副本已释放，无生产或 iPad 变动。
