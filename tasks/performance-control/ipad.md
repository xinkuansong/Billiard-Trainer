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

## W77-01

2026-12-14 · [原生跟手的两个时间限制](../performance-audit-20261209/implementation/DAILY-3D-WAVE77-20261214.md) · [W71 每帧与交付](../performance-audit-20261209/implementation/w77/review/debt.json) · [同笔解](../performance-audit-20261209/implementation/w77/review/limits.json) · [独立包](../../output/local-test-runs/82c10faaff384b8a8ec3522ed4501275/evidence/app.json) · [新检查](../../output/local-test-runs/a46f69de06cd4ce0b4b9274df9cb02d9/evidence/checks.json)。

- 复用四段 16 球第一人称。139 次持续新取景中 86 次未单独求解，53 次有解的可算时间中位 6.51 ms，实际算 18.97 ms。按原时刻，变快 20% 仍只有 1 次能在 will 前结束，未证明上屏。98 次重复取景中 83 次模型已领先，37 次同方向解已算完未回主线程。两类可重叠。
- W77 原生同包两臂保留 W30，B 只交换四点视线的前两项。加入实际轨迹几何和解对象关联、可见性、末笔与出杆读数。7,203 个合成求高结果与分支相同，其中 2,199 个样例会多查，不作通用获益。生产未动。已签包保留，[设备前检](../../output/performance-daily-wave77-20261214/host-1797227380344803000.json)横屏且前台未知，已在原会话请求空闲竖屏。未安装、未切前台，A16 未占用。先用已签包，再回收并按资源条件串行安排 [R27-01](render.md#r27-01) 唯一 r21 窗口，载荷 d9ed7a59 已核，不重测 W76。

## W77-02

2026-12-14 · [W77 真机结论](../performance-audit-20261209/implementation/DAILY-3D-WAVE77-20261214.md#四19-时窗口的结论) · [原件](../../output/performance-daily-wave77-20261214/device/) · [取景时序](../performance-audit-20261209/implementation/w77/review/pending.json) · [逐解延迟](../performance-audit-20261209/implementation/w77/review/stages.json) · [结果差异](../performance-audit-20261209/implementation/w77/review/pairs.json)。

- 停止仅交换两点的候选。原生 W30，同签包 A1、B1、B2、A2，四段各一次。A1 与 W66 旧亮度 75% 不符，原资格仍失败。先卸载后按原签名包补剩余三段，四段均 100%，只看同包。每段少查 606/4,476，持续新取景 35→31、35→35，末笔一慢一快。严格事件、末盘和整窗仍有差异；与同版漂移并列，不通过等价。未改生产。
- 259 次持续正回执，255 个段内间隔均 ≤20 ms，却仅 136 个新取景、13 个当前轨迹帧。98 个实际送达解均有真实几何和正回执关联，末笔和资格正确。每次 will 时前面均有 3 张已取得尚未呈现的画面，will 到显示中位 64.95 ms。77 次持续段新轨迹从主线程收到输入至显示中位 109.77 ms，几何标号后仍有 76.01 ms。120 次重复取景的前一帧全部取表面超过 5 ms。优先查原生取景与显示之间的等待，不靠跳算、主动丢帧或调低频率。原生旧指标及长局功耗未验收。[卸载](../../output/performance-daily-wave77-20261214/remaining/close.json)与[回收](../../output/performance-daily-wave77-20261214/release.json)完成后才开 R27。

## W77-03

2026-12-14 · [R27-01](render.md#r27-01) 唯一 r21 已完成。交渲染会话的 **[evidence](../../output/local-test-runs/54e65b9520e947b5a6d6422c829cd08a/evidence/)**，可直接传给 compare27/dynamic.py。[原图](../../output/local-test-runs/54e65b9520e947b5a6d6422c829cd08a/evidence/Lamps/) · [逐姿态结果](../../output/local-test-runs/54e65b9520e947b5a6d6422c829cd08a/evidence/sequence.json) · [设备完成](../../output/local-test-runs/54e65b9520e947b5a6d6422c829cd08a/evidence/Lamps/done.json) · [释放](../../output/local-test-runs/54e65b9520e947b5a6d6422c829cd08a/run.json)。

- PID 1522，A16，W66 第 57–64 姿态，W30 8c41d791 对 R21 029ad2fb。差点 21、19、11、14、14、13、13、17，共 122 个位置帧，峰值 1，最长连续 1，无相邻反号。初筛符合，严格零差失败。回退标记处 7 个差点。**markerCoverage 八帧都失败**，每帧均出现 3 个被标成 single 的位置，R21 不应含该分支，不能以此推断真实程序执行过单球路径。未重跑，待渲染组用原件复核。非真实动态上屏或功耗结论。
- 一次安装一次运行，热态首尾正常。取回原件后仅移除此轮独立包，前后应用清单相同，受管作业已回收，[最低可用 15.19 GiB](../../output/performance-r27-device-20261214/resource.json)。A16 与构建窗口全部归还。未动正式及手测安装，未恢复 W76。

## W78-01

2026-12-14 · [输入交接判定](../performance-audit-20261209/implementation/DAILY-3D-WAVE78-20261214.md) · [原生与直绘逐帧](../performance-audit-20261209/implementation/w78/timeline.json) · [反例及第 24 笔](../performance-audit-20261209/implementation/w78/decision.json) · [复算](../performance-audit-20261209/implementation/w78/README.md)。

- 只读 W77/W74，满桌第一人称。原生 120 次重复里 86 次视线已结束且模型领先一笔，79 次在当次运行未匹配到那笔方向。去重 49 个输入号在历史直绘均有回执。另 18 次重复首次显示新轨迹，不能按镜头删帧。保留渲染队列在场景读取前取得表面、再由当前相机更新结束唤醒的候选。直绘持续 59 帧仅 3 次可再等已算完的交付，三次均落后两笔，不加求解等待。
- 直绘 31 份交付均有无交叉的可读时段，实际几何版本未知。两次松手长间隔的球桌 GPU 都在估计的中间一拍前完成，交换原因未决。最小缺口是同源同材质下分离路径真实轨迹与正回执、末笔和资格关联。两组物理、亮度、台呢不同，旧失败保留。未动正式 W47/W30，未用设备或构建，无耗电温升结论，A16 仍归还。

## W79-01

2026-12-14 · [分离绘制交付](../performance-audit-20261209/implementation/DAILY-3D-WAVE79-20261214.md) · [一次性受管命令](../performance-audit-20261209/implementation/w79/README.md#仅供下一次确认主屏空闲时执行) · [签名包与来源](../../output/local-test-runs/04e531071c42450d862671dfc8c76cdd/evidence/) · [33 项边界](../performance-audit-20261209/implementation/w79/checks.json) · [安装模拟](../performance-audit-20261209/implementation/w79/guard-checks.json)。

- 4,979 个 W77 构建输入匹配。W30 原视线顺序，保留 E1、F1 和 W74 分离绘制，新增同帧真实轨迹组、正回执、末笔与资格关联。只需一段 79 笔，原生 A1、A2 直接复用。通用 iOS 构建、签名与归档复核通过，构建工作区已回收，未改正式版。
- **主控待协调的现场条件**。19:38 [连接与锁屏](../../output/performance-daily-wave79-20261214/passive-1797248288850539000.json)为解锁亮屏、倒竖屏。[项目进程](../../output/performance-daily-wave79-20261214/passive-apps-1797248302481972000.json)同前，系统仅给路径和 PID，不能确定仍在主屏且空闲。未确认当前亮度、供电和热态。未安装、未切前台，未请求用户再次授权，设备未占用。仅在主控获知当前主屏空闲及既定条件后使用该现成包。无 W79 实机结论。

## W79-02

2026-12-14 · [A16 一次分离绘制实测](../performance-audit-20261209/implementation/DAILY-3D-WAVE79-20261214.md#w79-02-实机结论) · [原件](../../output/local-test-runs/3a5054bdf67a41f0a42842566f150e8c/evidence/) · [正回执及失败](../../output/local-test-runs/3a5054bdf67a41f0a42842566f150e8c/evidence/review79.json) · [逐代时序](../performance-audit-20261209/implementation/w79/handoff.json) · [同长窗口](../performance-audit-20261209/implementation/w79/cost.json) · [严格差异](../performance-audit-20261209/implementation/w79/edges.json)。

- **保留候选，不切正式。** 同源 W30 原视线、满桌第一人称脚本拖瞄。复用 W77 A1 / A2，持续新方向 35/66、35/65 → 59/59，方向延迟中位 76.41 / 75.97 → 33.21 ms，对应输入到完整轨迹 108.69 / 108.57 → 66.53 ms。31 份完整交付均有几何正回执，末笔采用及可击球资格通过，未出杆。
- 持续首次显示的 23 组轨迹全比对应方向晚两帧，第 n+1 帧编码时 16 份仍在算，7 份已算完但主线程未接收。59 帧无同笔完整解，未将参考当当前。首个确认方向 +133.20 ms 更晚，松手后 2/14 间隔 >20 ms，严格物理、整窗和呈现杆姿未过。优先分清跨进程差异和起步时序，保留交付条件。950 ms 内主线程移动区间缩短、求解区间增加，未证节电低热。
- W79-01 现场条件已解除。两次启动前拦截留档，唯一实际启动 PID 1546。[清单恢复](../../output/local-test-runs/3a5054bdf67a41f0a42842566f150e8c/evidence/close.json)及[回收](../../output/local-test-runs/3a5054bdf67a41f0a42842566f150e8c/run.json)完成。A16 当前空闲，持续授权不变。未动正式与手测安装，无 W76 或重复基准。

## W80-01

2026-12-14 · [R29-01](render.md#r29-01) · [满桌原生四杆](../performance-audit-20261209/implementation/DAILY-3D-WAVE80-20261214.md) · [实机原件](../../output/local-test-runs/2cb5231d028840f3ac1972b0d90872a3/evidence/) · [配对及严格差异](../performance-audit-20261209/implementation/w80/summary.json) · [实际动作](../performance-audit-20261209/implementation/w80/phase.json) · [慢间隔](../performance-audit-20261209/implementation/w80/gaps.json)。

- **保留 R29，达到继续核画面的门槛。** A16 同包 A1 B1 B2 A2，R21 → 完整 R29。两对每杆 >20 ms 均 17→2，运杆 8→1，按后帧计初滚 9→1，后段均零。平均 56.02 / 56.15 → 58.72 / 58.75 FPS。运杆、初滚位置变化率均上升。两个跨触球慢间隔的球心未动，取景在触球前。R28 首步用原动作写入确认，A 两杆首次非零写入直接是 33.33 ms，B 两杆均为 16.67 ms。首次显示位置和写入相同，101.48→51.01 mm。
- 该杆 A1/B1 解相同，A2/B2 存在事件与末盘差异，B 同版亦有。两对下一杆 8/13 顺序均不同，严格等价保留失败。取景 385→402、385→403。未测等口径 GPU、长局热耗、严格画质。未改正式 W47/W30。仅本轮新包，已[回收](../../output/local-test-runs/2cb5231d028840f3ac1972b0d90872a3/run.json)，A16 可用。
- **给渲染组**　请沿 R29-01 准备 W30 对 458e1b5f 连续画面与反射回退的最小隔离入口，保留固定输入与严格差分。可用本批 B1/B2 的有效早滚与现有低位姿态。此处继续负责真机排期，避免双方独立生成或重复运行同样机位。

## W80-02

2026-12-14 · [R30-02](render.md#r30-02) · [设备记录](../performance-audit-20261209/implementation/DAILY-3D-WAVE80-20261214.md#w80-02-画面取证) · [原件根目录](../../output/local-test-runs/0cf5942074354b4e937c74fb880ec09e/evidence/) · [Lamps 全幅及姿态](../../output/local-test-runs/0cf5942074354b4e937c74fb880ec09e/evidence/Lamps/) · [低位记录](../../output/local-test-runs/0cf5942074354b4e937c74fb880ec09e/evidence/Lamps/2-images.json) · [失败](../../output/local-test-runs/0cf5942074354b4e937c74fb880ec09e/evidence/Lamps/done.json) · [完整性](../performance-audit-20261209/implementation/w80/receipt30.json)。

- **R30 资格失败，请渲染线只读现有原件复核。** A16 PID 1575，W30/R21/R23/R29，载荷 bf6a8f0a。roll 56、shot 28 有还原记录，low 34，停在 control drift repeat-28。同一 R29 的 candidate-28 bdf03ae0 与 repeat-28 d7bedbb1，记录字段仅 hash、stage、time 不同。118/126 份中 47 张唯一全图均已取回并通过字节数和解压 SHA。无低位恢复、无 sequence.json，不改判、不补拍。拔线、亮度 100%、全程采样热态正常。仅本次独立包已卸，前后安装清单一致，[工作区回收](../../output/local-test-runs/0cf5942074354b4e937c74fb880ec09e/run.json)，A16 已释放。未碰正式和手测版。
- [物理历史](../performance-audit-20261209/implementation/w80/history.json)及[单杆反例](../performance-audit-20261209/implementation/w80/prior76.json)表明本轮四杆均有旧版同一份记录可同时匹配前后球盘及全部已记录当杆解、下一解。B2 对应旧 W76-A1，整组无效保持。严格配对仍有差异。[剩余间隔与负载](../performance-audit-20261209/implementation/w80/pacing.json)显示两杆 B 的四个慢间隔对应每次取表面仅约 0.1 ms，额外延迟在其后，未分开 GPU 与交换。运杆取景 49→57，单次平均需少 14.04% 才抵消增量。节电、发热未定，正式不变。

## W80-03

2026-12-14 · [R30-04](render.md#r30-04) · [单姿态记录](../performance-audit-20261209/implementation/DAILY-3D-WAVE80-20261214.md#w80-03-低位单姿态) · [原件和两个全图](../../output/local-test-runs/08500f3b72104800b35635eff1dead95/evidence/Lamps/) · [10 次明细](../../output/local-test-runs/08500f3b72104800b35635eff1dead95/evidence/Lamps/2-still.json) · [实际绑定](../../output/local-test-runs/08500f3b72104800b35635eff1dead95/evidence/Lamps/2-full-binding.json) · [读回差分](../../output/local-test-runs/08500f3b72104800b35635eff1dead95/evidence/still.json) · [同源](../../output/local-test-runs/08500f3b72104800b35635eff1dead95/evidence/same-host.json)。

- **请渲染线复核原件。** 08500f3b72104800b35635eff1dead95，A16 PID 1590，still28，47b8ccb2 / bf6a8f0a。10 次双读一致，W30 及其克隆与恢复均 8c8e3a0f，R29 连画及重绑均 d7bedbb1，与旧 repeat 相同。两组差 3 点各一级，未复现旧 14 点。资格仍为 false，W80-02 不补签。设备热态 0，独立包和工作区已回收，正式未动。

## W81-01

2026-12-14 · [首尾合成报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE81-20261214.md) · [相对 W79 首尾和严格差分](../performance-audit-20261209/implementation/w81/comparison.json) · [成本](../performance-audit-20261209/implementation/w81/cost.json) · [原件](../../output/local-test-runs/ac69afe5c1a44fa8924562a5cec43462/evidence/) · [逐帧](../../output/local-test-runs/ac69afe5c1a44fa8924562a5cec43462/evidence/ledger79.json)。

- A16 第一人称 W79 加 W58 球号高光缓存，15 处真实命中，顶部 300 行相对 W79 无差。首个可确认方向仍是第 7 笔，133.20→133.18 ms。持续新方向 59/59→59/60，延迟中位 33.21→33.19 ms，23 组新轨迹 66.53→66.51 ms。31 份交付均有关联几何与正回执，持续段仍无同笔完整解同时显示。松手后同样有两个长间隔，末解 +83.81→116.48 ms。不能改善首尾，停止叠加高光缓存。
- 79 笔方向、相机及球杆输入一致。起止全图、共同代次中的 16/20 和原生严格门槛仍有差异，未测功耗和温升。独立包与工作区已回收，正式不变。W82 回到原 W79 界面只换交付方式。

## W82-01

2026-12-14 · [显示事务报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE82-20261214.md) · [严格失败](../../output/performance-daily-wave82-20261214/failed.json) · [A16 原件](../../output/local-test-runs/af134bb07b884d5f837430ffd306a6c4/evidence/) · [高度核对](../performance-audit-20261209/implementation/w82/height.json) · [未合格观察](../performance-audit-20261209/implementation/w82/unqualified.json) · [提交耗时](../performance-audit-20261209/implementation/w82/schedule.json)。

- **停止在绘制队列用独立事务提交。** W79 原界面，仅改交付。1 号球模型位置相同，输入前到 110 次取景的呈现高度高 0.006735 mm，接触槽值如实跟随，原资格拒绝。105 个正回执中 5 对同时间，含第 61 和 62 笔不同方向，不能证明两笔均显示。第 6 代无单独正回执。末解采用与出杆门控记录正常。首个单独正回执 +149.82 ms。提交返回至事务结束非主线程中位 5.17 ms。不得配对报收益。
- 保留 W79，正式 W47/W30 不动。设备与两个工作区已回收，失败退出码、全图和逐帧数据保留。不扫提交参数，不重测原位置。后续真机需先查球的呈现高度和槽位，再进入实际拖动，避免把模型相同当成实际场景相同。

## W83-01

2026-12-14 · [R31-01](render.md#r31-01) · [原生报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE83-20261214.md) · [构建](../../output/local-test-runs/d4fa997e8fa84ae6b745a885c5b8e421/evidence/) · [W30 全窗与记录](../../output/local-test-runs/bc5af17beb5b45ff9384ff1f2cc9f3e7/evidence/W30/) · [R29 全窗与记录](../../output/local-test-runs/bc5af17beb5b45ff9384ff1f2cc9f3e7/evidence/R29/) · [退出和重入](../../output/local-test-runs/bc5af17beb5b45ff9384ff1f2cc9f3e7/evidence/R29/receipt.json) · [帧与整窗](../performance-audit-20261209/implementation/w83/outcome.json) · [解和差点](../performance-audit-20261209/implementation/w83/gates.json) · [失败](../../output/performance-daily-wave83-20261214/failed.json)。

- **给渲染线复核。** A16 W30 PID 1604、R29 PID 1608 同包各一次。R29 从进场、低位 16 笔到击球停球均实际 458e1b5f，反射副本回 W30 清零。临时俯视建壳前原材质退回 W30，之后回主桌仍 W30。重进复用桌和材质、更换球影委托，再命中 R29。第二次离场也恢复 W30，无未闭合。两边 16 个方向均有正回执，末解交给出杆，各一杆。初滚有正回执 94 / 120 个，逐帧球心与球影位置核对无错配。重入已静止，未录独立新帧。
- **整组资格失败。** 两组起始电量 70% 和 65% 超过预定 3 点。全窗、碰撞原序和末位差异保留，同进程停球与俯视返回的两组整窗变化相减后余 18 点，最高 3 级。请复核恢复后的覆盖损失、画面与既有差异。未验收长局、节电、温升或连续低位画质，未用带记录器的包比较性能。A16 和两个受管工作区已释放，正式与手测保留。未补跑。

## W84-01

2026-12-14 · [R32-01](render.md#r32-01) · [专项报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE84-20261214.md) · [签名与装配](../../output/local-test-runs/c36b959c6bbe4b3fbdaebd94bcbe7903/evidence/) · [给渲染线的 R29 原件](../../output/local-test-runs/f2fdc3c497854693b0896fe2c35be89a/evidence/R29/) · [核验](../../output/performance-daily-wave84-20261214/r32.json) · [实际球序和解](../performance-audit-20261209/implementation/w84/solve.json)。

- **新增覆盖通过，正式未接。** R32 八文件全匹配，独立包另在 PositionPlayShotSolver 完成处只读留存真实传参。A16 PID 1617 单进程，第一次俯视关闭再出杆，停球后再次打开与返回，重入。主桌持续 458e1b5f，两个独立 W30 副本的槽位分别匹配当前球位，未偷用上一杆。初滚 120 个正回执，返回后 29 个，另 3 个未能归属。两次装配和退出闭合。停球和返回整窗差 17,444 点，峰值 195，保留原件给渲染线核对。无人工操作或重打。安装清单恢复，A16 和作业已释放。
- **输入影响。** 18 份自由解有 17 种障碍球顺序。第 16 份唯一匹配瞄准末解与出杆前，第 17 份匹配停球、俯视和返回。旧进程未记录全序，不能把球位和手势相同判成全部求解输入相同。W83 旧失败保留。未跑 W30、性能或能耗对照。

## W84-02

2026-12-14 · [求解与对照结论](../performance-audit-20261209/implementation/DAILY-3D-WAVE84-20261214.md) · [真实记录](../../output/local-test-runs/f2fdc3c497854693b0896fe2c35be89a/evidence/R29/order84.jsonl) · [同进程对照](../performance-audit-20261209/implementation/w84/witness.json) · [Mac 建表边界](../../output/local-test-runs/4ef4317efeee4b71966727ae804d681c/evidence/proof.json)。

- 同一 PID，松手前后相同方向、板面、打点、选择意图和速度，自由解第 15、16 条实际球序不同，11 项可比输出分别复现 W83 W30、R29 末解。差异发生在首次俯视前，保留原失败。第 16 条与出杆时解、实际 16 个停球中心相符。
- Mac 同板面跨进程默认球序相同 0/18，固定测试散列条件后 18/18，反向插入仍 0/18。仅诊断边界可用，不改变生产或能耗测试的启动环境。下阶段分列真实球序、事件、末盘与有效训练量，正式方案未变。

## W85-01

2026-12-14 · [多杆证据与口径](../performance-audit-20261209/implementation/DAILY-3D-WAVE85-20261214.md) · [六杆原件](../../output/local-test-runs/52aa4204d9f941ba8c9cc708300610dc/evidence/) · [实际帧和逐笔](../performance-audit-20261209/implementation/w85/outcome.json) · [跟手](../performance-audit-20261209/implementation/w85/responses.json) · [资格](../performance-audit-20261209/implementation/w85/qualify.json) · [功耗原件](../../output/performance-daily-wave85-20261214/power/) · [配对失败](../../output/performance-daily-wave85-20261214/failed.json)。

- A16 原生 W30 PID 1627、R29 + R32 PID 1632，同包同 48 笔转向、三杆 60 秒各一次，第二杆开关俯视。运杆 50.17 → 60.01、初滚 53.62 → 59.84、后段 58.66 → 60.01 帧/秒，三段合计超 20 ms 81 → 1。首杆完整解和落点相同，单看首杆仍有改善。低位方向延迟中位 69.33 → 77.01 ms，46/48 各命中，单节点检查无可见轨迹正证据。全段 53 → 54 个完整返回与装配。末笔均有效，第二杆第 3 事件 12/6 反向，13 号终点最大差 0.001871 mm。第三杆板面已不同。保留严格失败。
- 两边 Power Profiler 均覆盖全部动作窗口。整机能量 0.50373% → 0.42387% 满电容量，App GPU 影响 15.6221 → 9.2999，CPU 0.4240 → 0.4404。系统热态正常。亮度相同，电量 60% 对 55% 超 3 点，失败退出码 1，未进入十分钟。不能判节电、温升、稳定 60 或产品验收。独立包已卸、原清单一致、两作业释放。建议主控分别处理自然长局的有序输入可比性与严格同输入正确性；无需再为功耗通道做短局。正式未改。

## W85-02

2026-12-14 · [原生方向更正](../performance-audit-20261209/implementation/DAILY-3D-WAVE86-20261214.md#显示回执更正) · [原 ID、新 ID 和各笔时间](../performance-audit-20261209/implementation/w86/alignment.json) · [W85 原件](../../output/local-test-runs/52aa4204d9f941ba8c9cc708300610dc/evidence/)。

- 独立归并 W85 原生时序，与 R33-01 相符。两侧 48/48。W30 33 笔、R29 30 笔原来早配了一个表面，R29 另 1 笔晚配。首方向中位 82.74 → 91.48 ms，P95 110.06 → 114.93 ms，95 次装配均晚于对应方向首次 did。原回执间隔、功耗原件、资格失败不变，未重采。更正旧跟手引文，无生产影响。

## W87-01

2026-12-14 · [十分钟自然对局](../performance-audit-20261209/implementation/DAILY-3D-WAVE87-20261214.md) · [W30 与候选原件、清理](../../output/local-test-runs/bed197f776d04f89b5c1b383a4739485/evidence/) · [系统能量](../../output/performance-daily-wave87-20261214/power/) · [分叉和同版参照](../performance-audit-20261209/implementation/w87/first-diff.json)。

- 复用 W85 同包，反向先候选后 W30，各连续 30 杆、480 笔、10 次俯视。主层申请运杆到停球 W30 → R29+R32 为 56.40 → 59.78 Hz，慢间隔 763 → 45，≤20 ms 占 93.61% → 99.63%。候选后半程 99.55%，仍有三杆运杆不达 95%。方向中位 89.75 → 84.43 ms，P95 114.59 → 115.46 ms，未证明持续跟手改善。
- 两侧热态全程正常，整机积分估计 5.17227 → 4.39422 个百分点。两个顺序的首分钟同向，但起始 45% 和 50% 超过原门槛，未通过配对。第 2 杆落点微差，两个同版参照也复现，第 8 杆起控制参数不同，终局 13 / 10 球。不能称节电或降温。两次 trace 已封存，受管作业与安装已释放。无生产修改。另以 W86 同输入验证和 R33 独立诊断判定可否继续。

## W86-01

2026-12-14 · [固定输入与边界](../performance-audit-20261209/implementation/DAILY-3D-WAVE86-20261214.md#w86-01--a16-同一份有序输入) · [真机全量](../../output/local-test-runs/7271c2130318427da4c71b8ca4a1a4bd/evidence/) · [逐项复算](../performance-audit-20261209/implementation/w86/result.json) · [交付差异](../performance-audit-20261209/implementation/w86/live.json)。

- 远端模拟器两次编译入口失败已留证回收。改用 A16，W30 与 R29+R32 同包各自命中。原 W84 两种次序仍能复现两个不同结果。固定每个有序输入后两侧 5/5 全预测一致，含 33 项、录制器 18 项及旧十一项。三次出杆采用、停球、下一目标和训练状态一致。无生产改动，临时包及作业已释放。
- 拖动反馈保持未过。48 笔同意图 W30 48、候选 42 次同代装配，最后均为 3/3，差异与既有 1/24 调度及真实投递节奏相容。W87 自然段则为 455/480、461/480，末笔各 30/30。不把原生实际显示当作解已经可见。R33 独立短测另报。

## W88-01

2026-12-14 · [R33 结论](../performance-audit-20261209/implementation/DAILY-3D-WAVE88-20261214.md) · [原生 3](../../output/local-test-runs/ee993ea256a64c65ad4a6847a9889d84/evidence/3/state.json) · [原生 2](../../output/local-test-runs/ee993ea256a64c65ad4a6847a9889d84/evidence/2/state.json) · [逐笔对照](../performance-audit-20261209/implementation/w88/raw-summary.json)。

- **停止 2 张表面。** W85 同源 R29 + R32，e377878e，3 → 2 均真实命中。方向中位 85.79 → 197.34 ms，同笔完整轨迹联合 16 → 1，松手到正确末笔 90.98 → 296.85 ms。整杆取图耗时中位 14.75 → 47.98 ms，实际显示 60.01 → 20.27 Hz，连续慢间隔 0 → 124。末笔、解、进袋和末盘相同，实际球序不同保留。未改生产，A16 已归还，临时程序和受管作业均已释放。无需补跑。

## W89-01

2026-12-14 · [原生输入与真实轨迹](../performance-audit-20261209/implementation/DAILY-3D-WAVE89-20261214.md) · [A16 原件](../../output/local-test-runs/7f734fc3de7e4ac28233630103c48c00/evidence/3/state.json) · [调用归因](../performance-audit-20261209/implementation/w89/attribution.json) · [交付与时限](../performance-audit-20261209/implementation/w89/bounds.json)。

- R34 唯一时间缺口已补。原生 R29 + R32、三张表面，第一人称 64 笔，19 笔分别跨至少两次取图，13 笔视线再提交，6 笔均为视线。两处占同步调用 97.9%，依赖真实求高，停止整笔合写。46 个慢查询按 W31 同帧窗口只有 1 个有时间机会。方向 64/64，联合 61/64，首个正确方向已具备同解 1/64。另有 57/63 个脚本下一笔最早唤醒时点在处理上一解。重用该原件作 W90 对照。未改生产，设备及作业已释放。

## W90-01

2026-12-14 · [杆姿读取候选](../performance-audit-20261209/implementation/DAILY-3D-WAVE90-20261214.md) · [唯一增量](../../output/local-test-runs/f2a18fd40c924502aa5819b9afb6a002/evidence/omit90.patch) · [新原件](../../output/local-test-runs/91652a029f0e4da1950fcdf276f53f82/evidence/3/state.json) · [分段与失败项](../performance-audit-20261209/implementation/w90/comparison.json) · [配对](../performance-audit-20261209/implementation/w90/paired.json)。

- **保留局部发现，停止单独接入。** 同源同输入，连续自由瞄准无目标动画时省读展示杆姿 64 次，无意外消费者。提交后至杆身更新前中位 16.47 → 0.031 ms，整段交付累计少 656 ms，后续视线多约 281 ms。脚本总长 5.208 → 4.556 秒，实际进入至方向 92.54 → 92.85 ms，同笔联合 61 → 62，首方向帧已有同笔解 1 → 0。含理论排队的方向和联合配对中位仅快 0.205、0.119 ms。拖瞄最长连续慢间隔 1 → 2。末笔解、碰撞和末盘相同，输入球序和电量 35% 对 30% 未过，不验收跟手、画质、能耗或温升。
- 原生三张表面不变。下一步只值得考虑能让取图等待与实时场景访问分离、保住主层当帧可见性与初末反馈的方案，不沿单个读取继续试参数。正式及手测应用保留，独立包已移除、受管作业已回收，A16 已归还，无新测安排。

## W91-01

2026-12-14 · [分离取图与场景访问](../performance-audit-20261209/implementation/DAILY-3D-WAVE91-20261214.md) · [逐笔证据](../performance-audit-20261209/implementation/w91/room.json) · [隔离包](../../output/local-test-runs/de70c853bd784c56ba9bd2190783941c/evidence/package.json) · [启动原件](../../output/local-test-runs/fc8543ec383542d4b41a852a8b48e992/evidence/3/state.json) · [清理](../../output/local-test-runs/fc8543ec383542d4b41a852a8b48e992/evidence/close.json)。

- W89 首次正确方向对应的取图结束时 49/64 笔已标记轨迹，48 笔仍在提交中，中位再过 0.186 ms 返回，首方向帧仅 1 笔确见同代完整轨迹。W90 相应为 53、53、0。现存更早的取图时刻没有落在该笔调用已返回、尚未进入下一笔的区间。应同时解除场景写回等待。
- 同 W89 R29 + R32、三张表面。隔离包改为先取图，与正在发生的页面、输入、解回写交接后推进一次再画。[Swift 队列检查](../../output/local-test-runs/dfaf32fd819b4d978e2f0679c793dcc9/evidence/command.log)通过。A16 两次均 20%，启动保护拦截，0 帧 0 杆，真机收益、首尾和等价均未证。原件保留，临时包及三个工作目录已回收，A16 释放，正式版和手测版未动。已请用户仅处理供电，恢复后可用[原签名包入口](../performance-audit-20261209/implementation/w91/resume91.py)补一次缺失段，不重复 W89 或挑样。

## W91-02

2026-12-15 · [iPhone 16 Pro 手打交付](../performance-audit-20261209/implementation/w69/phone/manual/latest/README.md) · [独立安装](../../output/performance-phone-w91-20261215/added.json) · [开桌](../../output/performance-phone-w91-20261215/state.json) · [回退](../../output/performance-phone-w91-20261215/ready/actions.json) · [回到前台的手打记录](../../output/performance-phone-w91-20261215/check-block.json)。

- 图标「球迹满桌91」，新标识 com.youbilliards.hand91，版本 91。原正式版、旧「球迹满桌」及数据容器保留。仅手机，iPad 未动。无参数 PID 66097，0 杆 16 球，第三人称 60 档，2622 × 1206、4×、HDR、双灯 16 槽，真实 B3 8f4324d0，不套 W30 专用 R29/R32。开桌确实命中 W91，首个失活前有 139 个正且互异的显示回执。
- **连续直绘未通过。** 开桌后 2.652 秒进后台，约 200 ms 后触发原生回退。记录跨过后台，首次整段判定 direct、logging 为 false，保留失败。回前台后序号 39 已手打，原生、记录有效。未重启或打断，已告知用户此局作原生参考，需要 W91 可划掉新版再从图标开桌并留在前台。严禁混算，需按启动会话和回退事件分开。未自动拖动、击球或测耗电。

## W91-03

2026-12-15 · [重开后的手打](../performance-audit-20261209/implementation/w69/phone/manual/latest/README.md) · [实际开桌](../../output/performance-phone-w91-20261215/reopen1797268943922790000/state.json) · [两个手打前缀](../../output/performance-phone-w91-20261215/reopen1797268943922790000/comparison.json)。

- iPhone 16 Pro PID 66142，开始记录时已打一杆，之后完整 8 杆。146 次状态均 W91 直绘，零回退，B3。此前原生对照 5 杆仅 4 杆完整。运杆 56.66 → 58.63，滚动 59.93 → 60.00，转镜 57.97 → 57.49 FPS，转镜超过 20 ms 从 1/520 → 9/498。前次第一人称、本次第三人称，静止出杆 3/5 对 2/8，无同类拖瞄，不作因果归功。系统热态正常，电量 65% → 60% 单次跳档不判能耗。只读新手测包，无手机占用，未改变生产或安装。

## W91-04

2026-12-15 · [A16 结论](../performance-audit-20261209/implementation/DAILY-3D-WAVE91-20261214.md) · [原件](../../output/local-test-runs/c3cb4180329d44c4ada559ee25483bb1/evidence/3/state.json) · [交付和呈现](../performance-audit-20261209/implementation/w91/comparison.json) · [逐笔原因](../performance-audit-20261209/implementation/w91/cause.json)。

- **不接入。** 输入到方向 92.54 → 44.31 ms，末笔 92.29 → 86.16。相同 64 笔脚本实际间隔中位 81.81 → 40.80 ms，完整交付 64 → 60，方向联合 61 → 10，七次反向联合 7 → 0，拖瞄真实 59.23 → 51.32 Hz。松手积压 24 请求，四笔无独立解，50 笔分离中 42 笔交付先于下一次输入。保留球序、帧、热电条件及端点未过，末盘一致。原包已移除，工作区回收。单独检查相同到达时间的必要性，保留本轮失败，不重复 W89。

## W92-01

2026-12-15 · [A16 原时刻投递](../performance-audit-20261209/implementation/DAILY-3D-WAVE92-20261215.md) · [原件](../../output/local-test-runs/7e2026fecfb140f4b1ad08f1335ba3d1/evidence/3/state.json) · [逐笔](../performance-audit-20261209/implementation/w92/comparison.json) · [同代相机位置](../performance-audit-20261209/implementation/w92/position.json)。

- **停止当前 W91 宿主接入。** 唯一新增为 W89 原时刻投递给 W91。实际误差 P95 5.66、最大 8.17 ms，超出 4/8 ms 条件，不能严配。64 笔均完成并真实显示轨迹，首次轨迹回执早于下笔或松手 0 → 45，方向严格命中 64 → 63，联合 61 → 34。相同 33 笔再次提交相机事务，原生 31 笔在事务前读到轨迹，W92 全在交付后才读。30 笔仅差 1–2 个浮点刻度，未改判。W91 快速输入 4 笔未独立求解、33 笔跨至下一机位仍成立。
- 拖动 59.23 → 56.89 Hz，慢间隔 2 → 16，松手后 280 ms 仍有 18 个请求排队。末笔、击球解和末盘一致，球序、显示回执和画质未全过。无能耗结论。原生、手机和正式安装不变，[已回收并释放](../../output/local-test-runs/7e2026fecfb140f4b1ad08f1335ba3d1/evidence/close.json)。本轮止于此。

## W93-01

2026-12-15 · [少球两杆](../performance-audit-20261209/implementation/DAILY-3D-WAVE93-20261215.md) · [两侧真机原件与十幅整窗](../../output/local-test-runs/74bbd642bfac428e83443b87d39636d5/evidence/) · [逐杆等价](../performance-audit-20261209/implementation/w93/pair.json) · [W30](../performance-audit-20261209/implementation/w93/W30.json) · [R29/R32](../performance-audit-20261209/implementation/w93/R29.json) · [整窗差异](../performance-audit-20261209/implementation/w93/pixels.json)。

- **原生 R29/R32 保留隔离，正式 W30 不动。** A16 五球 selection 首杆打进 2 号，实际四球再打，俯视返回前后两版各自整窗零差。五处均命中各自主桌，994 / 997 次 16 槽运动球影读数逐字节相符，无隐藏正权重。两侧各 32 输入、实际求解、末笔、事件、结算球心相符，35/36 次输入球序有异。跨版本整窗仍有球朝向等差异，不能判同画质。
- 运动慢间隔 6/814 → 1/816，首杆 0 → 1，第二杆 6 → 0。拖瞄 59.20 → 59.10 Hz，方向与同代轨迹同帧 30 → 28/32，首杆候选首笔跨至下一机位，另 3 笔差一个浮点刻度。保留起步零回执及不同实际投递节奏，无耗电结论。不补跑。已回收本次独立包和两项作业，A16 释放。手机和其他安装未动。

## W94-01

2026-12-15 · [持续训练负载](../performance-audit-20261209/implementation/DAILY-3D-WAVE94-20261215.md) · [30 杆输入](../performance-audit-20261209/implementation/w94/inputs.json) · [事后比对](../performance-audit-20261209/implementation/w94/expected.json) · [逐杆差异和来源](../performance-audit-20261209/implementation/w94/audit.json) · [Mac 原件](../../output/local-test-runs/04fc2c6fcb844351a1dd6fef6a0f3d28/evidence/report.json)。

- **先不追加十分钟耗电对照。** 复用 W86 和 W87。仅 Mac 检查实际球心、完整控件及同一批活球按给定顺序入参。W30 30/30 可映射，300 个错误样例全部拒绝。R29/R32 旧记录仅前两杆可映射，第 2 杆第 4 个事件双方对调，13 号停位差 0.002037 mm，第 3 杆起拒绝。第 8 杆控件分叉，第 11 杆首碰对象不同，第 14 杆入袋不同。未重置局面或重放预测。
- W86 实际连续三杆解、出杆采用和结算一致，预览仍为 48 / 42。W87 480 笔同增量，只有 439 笔两边均有同代交付，18 杆交付笔号不同。候选既有同步处理耗时有 14/450 处超过原版对应的输入间距。下一步须分别验证真实松手代次与入序、各笔实时计算、触球采用及自然接续，仍需同版波动和热电条件。原节电、降温均未证。无整包、设备或生产变更，Mac 作业已回收。

## W95-01

2026-12-15 · [两杆负载报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE95-20261215.md) · [W30 和 R29 + R32 真机原件](../../output/local-test-runs/7f852bdb209c481da90d7b96502fb1f9/evidence/) · [逐笔角色核对](../performance-audit-20261209/implementation/w95/roles.json)。

- A16 同包各两杆，入袋、实际触球采用、事件和连续盘面一致。各启动完成 35 次，0 取消。共同 34 次输入、球序、工作量与全量预测摘要一致。原版第 2 杆第 4 笔、候选第 1 杆第 2 笔分别缺独立启动，两次与下笔只隔约 0.019 ms。配对失败，不能按总数相等判过。两侧各 32 次方向命中，单节点轨迹见证未确认。运动慢间隔 54/642 → 2/691，非能源结论。
- 两侧首尾 30%，未充电、热态正常，未测功耗及温升。独立包已移除、受管作业与设备已归还。正式和手测未动。等补电时只改测试驱动的追发方式，不再单测已通过的触球及连续桌面。

## W96-01

2026-12-15 · [原生负载对照](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md) · [时序估算](../performance-audit-20261209/implementation/w96/offline.json) · [签名包](../../output/local-test-runs/1d7b87eb1c704a73b8dafa10718dfe56/evidence/package.json)。

- 仅限制迟到的测试动作追发，仍是原来 16 笔、同一理想到期时刻。相邻实际开始至少相隔 66.67 ms，不查询解的进度。代入旧耗时，原来两次 0.019 ms 的间隙可分别增至 43.89 / 42.72 ms。未证明真机负载相等。
- 已签名归档并回收构建。充电期间未动设备或生产应用。恢复后同包实测两侧 36 次完整求解对齐才转功耗。R41 仅走独立窗口。

## W96-02

2026-12-15 03:20 · [供电报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md) · [两次读数](../../output/local-test-runs/f4325779a3124df0ab670ba0d98e11f2/evidence/W30/state.json) · [收尾](../../output/local-test-runs/f4325779a3124df0ab670ba0d98e11f2/evidence/close.json)。

- A16 已解锁，**50% 仍在充电**，系统热态正常，亮度 10%，未调整。沿用 W96-01 签名包，启动保护正常退出。0 输入、0 求解、0 回执、0 杆，未进入有效 W30 / R29 对照，不作电热结论。退出码 1 已保留，临时包移除，清单相同，受管作业回收，设备已释放。
- 需拔线并恢复常温后再进入首次配对。无须编译，不再轮询。Mac 已备[按杆核实运动量与呈现](../performance-audit-20261209/implementation/w96/dose.py)。R41 独立，不在能源包。

## W97-01

2026-12-15 · [原生 R41 独立对照](../performance-audit-20261209/implementation/DAILY-3D-WAVE97-20261215.md) · [装配结果](../../output/local-test-runs/ed56133ab4ad4d4891d85f90e4dc2916/evidence/target97.json) · [边界结果](../../output/local-test-runs/5f9d2f8a5fd44f53a11d9df040d4b1d7/evidence/logic.json)。

- 已在隔离副本还原 W89 的 11 份源码，四份变化匹配 R41 散列。仅 B 追加视线参数。复用原件核实 65 个返回角色，能检出取消、相机一位偏差、单侧缺代和 5 项守卫反例。工具导入与嵌套路径错误已留档并修复，未重跑旧试验。
- 无真机命中或跟手改善结论。剩余约 8.6 GiB，优先保留 W96 运行空间，未构建 R41 整包，不占设备。主线结束且资源允许时再单独验证。回退原生，不改正式。

## W96-03

2026-12-15 · [结果与时钟](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md) · [两侧原件](../../output/local-test-runs/09a8c98286b149bb81c70a664d0cab06/evidence/) · [逐笔资格](../performance-audit-20261209/implementation/w96/pair.json) · [实际运动](../performance-audit-20261209/implementation/w96/motion-pair.json)。

- **36 对 36 逐笔工作、完整预测、装配和采用全部相同，零取消。** 两杆运动共 11.744 / 11.742 秒，慢间隔 53/640 → 1/693，55.42 → 59.92 Hz。32 个方向正呈现均有，未证整条同代轨迹。均 50% 未充电、亮度 10%、系统热态正常，安装已复原，作业已回收。
- **W96 原时钟未过。** 原版第 2 杆 11 笔、候选第 1 杆 1 笔超出 83.33 ms。第 2 杆拖瞄 1612.94 / 1338.80 ms，活动时间差 274.14 ms，原协议不能进入电热对照。保留失败和原件，未采功耗。不重做独立计算正确性或同版原轮。继续评估让两侧外部时间线可比的最小方案，R41 独立。

## W96-04

2026-12-15 · [独立整机观察预案](../performance-audit-20261209/implementation/w96/usage.md) · [入口](../performance-audit-20261209/implementation/w96/use96.py) · [计算](../performance-audit-20261209/implementation/w96/evaluate96.py)。

- 原时钟失败保留，独立观察同操作、同实际计算和结果、同 40 秒的整机能源，交叉同版、实际动作各段和迟到分别报告。采前条件已冻结。已签名归档不重编。
- **主机共享空间冲突**。03:32 Debug 构建回收后约 7.82 GiB，紧接着受管模拟器 Release 810638221645454cb940e91c4d443c62 启动后约 6.5 GiB。实体对照尚未安装，等待构建自然释放。独立解压实测 682 MiB，运行中保 6 GiB，主机总底线 5 GiB。希望协调一个不再连续启动大型构建的空档，若能恢复至 9 GiB 以上可覆盖后续 R41。设备保持空闲。未删除任何资料。

## W96-05

2026-12-15 03:40 · [A1 原件](../../output/local-test-runs/beddd8cebd10405e91e4d6d95d02b4a0/evidence/A1/state.json) · [工作量核对](../../output/local-test-runs/beddd8cebd10405e91e4d6d95d02b4a0/evidence/A1/qualification.json) · [功耗原件](../../output/performance-daily-wave96-20261215/usage/power/A1/power.trace) · [两秒一次全盘空间](../../output/performance-daily-wave96-20261215/free-usage-1797277009862978000.log) · [清理](../../output/local-test-runs/beddd8cebd10405e91e4d6d95d02b4a0/evidence/close.json)。

- **需要协调磁盘。** 空闲 8.22 GiB 开始，解压后约 7.54 GiB。开始后有新的并发模拟器构建 18a9baa49c114415bd98623b65ebdb16。A1 结束、系统保存期间全盘可用空间从约 6.6 GiB 迅速降至 **1.37 GiB**，成品 trace 仅 2.3 MiB，无法确认另外的瞬时占用来源。保存成功后、B1 前暂停，原件完整。03:40 回收后仍只剩约 4.14 GiB，不能开始新工作。请主控协调磁盘会话排查，冻结大型并发写盘，保留所有已用证据。未动其他文件。
- A1 40 秒，PID 777，50% 未充电、10% 亮度、系统热状态正常。原版 36 次、四次采用、工作指纹均匹配 W96-03，时钟两杆都超限，运动 55.50 Hz、52/640 慢。A16 已释放，受管入口 130 保留，应用清单恢复。无跨版能耗结论。先保留 A1，盘恢复后只考虑未执行的 B1/B2/A2，绝不重测 A1，长间歇影响分列。

## W96-06

2026-12-15 · [A1 离线报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md) · [读数](../performance-audit-20261209/implementation/w96/a1-readout.json) · [五张表与摘要](../../output/local-test-runs/33bf3c561b7e431ea8775f0d52907572/evidence/power/A1/) · [读取器边界](../../output/local-test-runs/707443b7ab3346d486b1fe10bfc7ea6a/evidence/boundaries.json)。

- **A1 能读全，原配对资格失败，现不启动 B1。** 临时副本导出，121 个原文件摘要未变，受管作业已回收。PID 777 一致，40 秒整机/CPU/GPU 全覆盖，热态正常。电量显示 50%，43 次 App 采样均未充电，系统充电表无行。整机积分约 0.19526 电量百分点，仅描述 A1。
- App 43 次和 5 个业务快照均 10%，系统亮度表全段和功耗表 40 条均 9%。两侧稳定，跨通道相差约 1 个百分点，原阈值小于 0.1，原因未证。未修正或放宽。原时钟也超限 18 笔。后续同读数不能救回原资格。[断点读取器](../performance-audit-20261209/implementation/w96/remaining96.py)拒绝该 A1，17 个离线合成边界通过。起始电量须四段极差不超过 3 点，长中断需另列。独立反序一对至多描述一对，无同版波动和长局资格。未占机、未构建、生产未变。

## W96-07

2026-12-15 · [同机七份原始记录、观察范围与主机资源](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md#w96-07--同一台设备的亮度记录与低存储取证) · [W63](../../output/performance-daily-wave63-20261214/device/measure/) · [W96 两张系统表](../../output/local-test-runs/33bf3c561b7e431ea8775f0d52907572/evidence/power/A1/)。

- 旧 W63 两次 App 75、系统两表 77。W85/W87 四次均 100。A1 App 10、系统两表 9。各自全程恒定，偏差变号，固定差值或直接四舍五入不成立，不能校准实亮度。保留 A1 失败。若另立描述性观察，预先要求每段 App 读数精确等于 A1、系统两个表全窗均为 9，各自无跳变，其他门槛不动，列实际间歇。不得据此通过原资格。
- 已验证的精简模板成品仅 2.2–2.9 MiB，五表导出可另时处理，无需重编。未证明可再压缩临时峰值且保持精度。实际保存期间全卷下降约 5.2 GiB，不能断言来源，仍须分离构建和其他大写盘。只查旧记录，不动设备、脚本和生产。

## W97-02

2026-12-15 · [R41 主机空档及续接](../performance-audit-20261209/implementation/DAILY-3D-WAVE97-20261215.md#主机空档结果) · [多语言作业回收后](../../output/performance-daily-wave97-20261215/host97.json) · [R31 回收后](../../output/performance-daily-wave97-20261215/after31.json) · [资源差量归档](../performance-audit-20261209/implementation/w97/lean97.py)。

- **未能上机。** 04:09:24 三次无竞争，末次 7.605 GiB。完整预算仍缺 610 MiB。用 W89 静态资源及无损差量、保留新签名和全量还原验签，可按至少少写 0.48 GiB 设限，仍缺 118 MiB。该方式已查旧包字节分布，未在新签名包上跑过。安装前只多 4.88 MiB，历史主程序单独压缩已有 22 MiB，单减编译临时文件不能解决。
- 需实际空闲稳定达 7.72 GiB 才能继续，建议额外腾出约 0.25 GiB 应对波动。等待入口已停，未构建或安装，A16 空闲。未重开 W96，未清理任何资料，未改生产。R41 候选保持未判定。

## W97-03

2026-12-15 · [签名、差量还原和供电](../performance-audit-20261209/implementation/DAILY-3D-WAVE97-20261215.md#w97-03--空间恢复后启用同包验证) · [签名归档](../../output/local-test-runs/08ee273c8dff494d9117686c8a26283a/evidence/package.json) · [实际两次状态](../../output/local-test-runs/30395db4277e46f5a5b9a08778891c20/evidence/A/state.json) · [清理](../../output/local-test-runs/30395db4277e46f5a5b9a08778891c20/evidence/close.json)。

- **需要协调拔线。** 07:35 充电中，电量 40%，亮度 25%，系统热态正常。保护在第一笔输入前退出，0 笔、0 杆，无 B，不能判定 R41。建议充到 55%–70% 拔线、恢复常温，屏幕亮度不动。W96 旧 A1 为 50% 与 10%，若开测时仍有变化则按[事先分组](../performance-audit-20261209/implementation/w96/observation.md)另成新对照，保留旧失败。
- 4,979 文件原 SHA 均恢复，差量实际节省 498.6 MiB，2,691 文件逐项及验签通过。前置文件失配和充电保护均保留，工作区均已回收，独立包已移除，A16 归还。复用签名包无需重编。未开启功耗录制、未改生产。

## W96-08

2026-12-15 · [采前规则及空间实测](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md#主机空间分段核验) · [实际顺序](../../output/local-test-runs/bc0ab728b1d445d5912e6cc55a06ca81/evidence/take-source.txt) · [Mac 受管读数](../../output/local-test-runs/bc0ab728b1d445d5912e6cc55a06ca81/evidence/result.json)。

- **现场约 12.5 GiB 可以按新入口启动。** 原版在解压后重复预留 681.76 MiB。现核实独立安装后先释放本次临时副本，再核验每段实际空间，保留 6 GiB 运行底线、5.22 GiB 波动、0.62 GiB 余量和 5 GiB 项目底线。解压验签后 11.803、删除临时副本后 12.471 GiB，超过非重叠录制要求 11.84 GiB。未改 App、操作或能耗判据。
- 仅 Mac 验证，工作区已回收，未占 iPad。待拔线和机身恢复后先按 B1 的实测起始电量、App 亮度判断能否续用 A1。任一变化走独立 BAAB，旧 A1 的时钟和跨来源不合格保留。尚无新能耗或温升结论。

## W97-04

2026-12-15 08:10 · [A 原件](../../output/local-test-runs/98c565dacfb343009b8c35ed82aaadb1/evidence/A/state.json) · [B 前台和亮度中断](../../output/local-test-runs/98c565dacfb343009b8c35ed82aaadb1/evidence/B/state.json) · [回收](../../output/local-test-runs/98c565dacfb343009b8c35ed82aaadb1/run.json)。

- **需要协调资源。** A 的 64 笔和一杆已完成，70% 断电、亮度 10%、热态正常。B 在输入前失去前台、亮度从 10% 到 55%，0 笔，保留失败。用户未授权改亮度，未动。准备只补缺失的 B，若亮度保持改变则须同一新亮度配对，原 A 不混用。无触摸、归还成功。
- W97 受管 work 已不存在，安装前后应用清单相同。本次实际回收差值仅 413696 字节，主卷 12.48 → 11.79 GiB，W96 还差 52 MiB。Mac 单独解压回收已证正常，可能还涉及系统安装缓存。请主控协调磁盘线处理额外余量，宜再留至少 1.5 GiB 以覆盖真机安装期间的实际差别。未改门槛。

## W97-05

2026-12-15 · [同包完整结果与失效位置](../performance-audit-20261209/implementation/DAILY-3D-WAVE97-20261215.md#w97-05--b-被样式守卫撤销停止当前方案) · [逐笔](../performance-audit-20261209/implementation/w97/comparison.json) · [原始 B](../../output/local-test-runs/13dd76dcbf474050aca1e4aaea3c623d/evidence/B/state.json) · [归还](../../output/local-test-runs/13dd76dcbf474050aca1e4aaea3c623d/evidence/close.json)。

- **R41 零命中，停止。** B 的首次撤销原因为 style，位于样式入口、早于实际变化判定。不能推断真实换过样式。亮度已变，按预定顺序自动完成 B→A，均 55%、70% 断电、热态正常。两臂各 64 笔方向，66 返回、装配且零取消，轨迹同屏 63/62，约 110 ms。两臂都用原路径，65 个检查点球序有差异。B 时段有 Mac 容量查询可能干扰，不比较性能。没有后续重测。
- A16 已归还。08:14 主卷 11.09 GiB，距离 W96 录制要求仍缺 772 MiB。若安装后整卷仍未返还约 682 MiB，需至少再留 1,458 MiB。正式和手测保留，未开功耗。请磁盘线按真机事实留足余量。

## W96-09

2026-12-15 08:22 · [整段状态](../../output/local-test-runs/8c66b97a07fc4964bb39a25cd5a1311c/evidence/B1/state.json) · [离线业务结果](../performance-audit-20261209/implementation/w96/interrupted09.json) · [磁盘监测](../../output/local-test-runs/8c66b97a07fc4964bb39a25cd5a1311c/evidence/B1/capacity.log) · [归还](../../output/local-test-runs/8c66b97a07fc4964bb39a25cd5a1311c/evidence/close.json)。

- A16 已释放。原包 B1 PID 904，70% 未接电、亮度 55%、两杆 36/36 指纹相同、4 次出杆及触球采用、零取消或人手，42 次 App 热态均正常，首杆 5 笔时钟超限。695 个运杆至停球的呈现间隔中 1 个超过 20 ms。未混 R41。
- 仅在保存时由主动保护停止，B1 不合格，未启动 A1/A2/B2。静态资源 1,035 份只读克隆经逐文件 SHA 和包验签，回收正常。录制前 11.82 GiB，结束业务时 12.71 GiB，保存时降到 7.73 GiB，监测未见编译。只剩 40 KiB 问题日志。现发现同窗系统残留的 2.66 MiB Apple Trace，先在 Mac 托管副本尝试还原，原失败保留。可继续磁盘工作。请保护 instrumentsCB2l8J.ktrace，暂不重录。

## W96-10

2026-12-15 08:31 · [恢复结论](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md#w96-10--事件流恢复了系统热记录未恢复用电) · [表行数](../../output/local-test-runs/5ac6b8b627054d8093df3e472e3b7b6d/evidence/result.json) · [原始热记录](../../output/local-test-runs/5ac6b8b627054d8093df3e472e3b7b6d/evidence/device-thermal-state-intervals.xml) · [独立交叉预案](../performance-audit-20261209/implementation/w96/balanced11.md)。

- 同一事件流离线导入成功，业务落在第 16.399–56.399 秒，系统 58.747 秒全为正常。整机能量和进程功耗均为 0 行，不作电热配对。两个受管作业均回收，未占设备，旧窗口不补臂。
- 已准备原包 B1、A1、A2、B2 的完整独立窗口，保留每臂工作和同版判据。使用同一模板、同时间限制，录制返回后才下载。待主控确认磁盘和独占窗口，不另做运动、R41 或温度单测。

## W96-11

2026-12-15 · [第一对及停止原因](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md#第一对读数及停止原因) · [读数](../../output/local-test-runs/7d41930909704f13884d057ebe78d0d1/evidence/observation.json) · [一致性](../../output/local-test-runs/3a582227cb9a47d093a63b4aebad8117/evidence/A1/pair-summary.json) · [拒绝记录](../../output/local-test-runs/3a582227cb9a47d093a63b4aebad8117/evidence/A2-host.json)。

- 仅 B1 → A1。两杆 36/36，初始 70% 未充电，App 55%、系统两表 53%，均正常热态。同来源等时整机 0.194602 对 0.238857 个电量百分点，候选少 18.53%。运动 59.83 对 55.42 Hz，慢间隔 2/693 对 53/641，拖瞄帧率没有同向收益。原版 10 笔迟到，原严格时钟和跨来源亮度条件仍失败。
- 首次进 A2 之前检出未确认 Swift 进程。原连续四段失败，前两段封存，A2 与 B2 未启动。主机及独立包已回收。按新安排另开 [仅反序的窗口](../performance-audit-20261209/implementation/w96/reverse12.md)，不补判原协议。

## W96-12

2026-12-15 08:47 · [反序预案](../performance-audit-20261209/implementation/w96/reverse12.md) · [A2、B2 双杆对齐](../../output/local-test-runs/8b4228966c9a4fb7aff99dfd6c6077da/evidence/B2/pair-summary.json) · [时钟与第二对](../../output/local-test-runs/9f88a2f1a02148ea8b8816cd8bae4631/evidence/observation.json) · [有中断的两对](../../output/local-test-runs/9f88a2f1a02148ea8b8816cd8bae4631/evidence/interrupted.json) · [归还](../../output/local-test-runs/8b4228966c9a4fb7aff99dfd6c6077da/evidence/close.json)。

- **同机每段 40 秒整机能量，两种顺序下候选分别少 18.53%、19.42%。** A2 为 0.238799、B2 为 0.192421 个电量百分点，A1 为 0.238857、B1 为 0.194602。计入时钟边界，较小改善 0.044255 大于最大同版差 0.002181。四段均 70% 起步，断电、App 55%、系统两表 53%，各自恒定，热态全程正常。每段 36/36、0 取消、4 采用，输入、运动量、事件和连续盘面一致。
- A2/B2 运动为 55.41 / 59.92 Hz，慢间隔 53/639 对 1/692。两对共 106/1280 对 3/1385。拖瞄 8/327 对 9/302，B1 仅 31/32 方向有匹配，无跟手等价结论。两段原版时钟超限 10、9 笔，候选各 0。等时观察包括动作迟到与静置时长差。跨来源亮度仍不等，原严格判据失败。A1 窗口结束到 A2 开始间隔 276.708 秒，原连续交叉中止保留。不能归为单个材质的节电或长局温升。未自行开十分钟档。
- 08:46:49 左右临时程序与受管工作区均释放。A16 可用，手感如有请单列。四段系统表齐备，主卷最低 32.58 GiB，未动正式与手测。

## W96-13

2026-12-15 08:56 · [独立持续观察规则](../performance-audit-20261209/implementation/w96/endurance13.md) · [签名包长局入口](../performance-audit-20261209/implementation/w96/endurance13.py) · [分钟读数](../performance-audit-20261209/implementation/w96/series13.py)。

- 真正的签名可执行文件内校验出唯一匹配的 30 杆输入，480 次拖瞄，29 次上下杆盘面和选球参考衔接。原包可核 540 个完整结果回执和 60 次采用。第 30 杆终盘另核。W87 只有 515 次实际交付，不能直接替代。短段连续失败和旧长局门控不变。
- 08:56 主卷约 30 GiB，PID 90883、92381 编译仍在进行。准备完毕，待自然结束和稳定检查后直接开始候选，无需再确认空闲。未占设备。实际开始时另附体感时刻。

## W96-14

2026-12-15 09:02:21 · [原包核验](../../output/local-test-runs/28da3bfbcb2e45c1b8b7899866e6585c/evidence/long-source.json) · [启动时刻及参数](../../output/local-test-runs/28da3bfbcb2e45c1b8b7899866e6585c/evidence/B/record.json)。

- A16 候选 B 30 杆，系统录制 09:02:21 启动。按先前准备时间预计 **09:12:40 左右** 完成实际负载，届时请主控协调背面温感，不用触碰屏幕，若提前退出按现场说明。系统仍会录制至约 09:13:40，再保存、下载和归还。当前不拉数据，不保证已通过 App 内部准入。第二侧等主控通知恢复常温。

## W96-15

2026-12-15 09:14 · [候选端完整分钟、热电和实算](../../output/local-test-runs/0c2900e3a42d4fdfa509769ded2f8108/evidence/long.json) · [采样原件](../../output/local-test-runs/28da3bfbcb2e45c1b8b7899866e6585c/evidence/B/state.json) · [系统原件](../../output/performance-daily-wave96-20261215/endurance13B/power/B/power.trace) · [设备归还](../../output/local-test-runs/28da3bfbcb2e45c1b8b7899866e6585c/evidence/close.json)。

- 候选实测至 09:12:42，B 30 杆，首两杆吻合，540/540、取消 0、60 采用、61 快照和终盘正确。运动 59.81 Hz，慢间隔 41/12552。前后五分钟 59.71 → 59.90，第四分钟 59.32 为低点，未出现持续恶化。拖瞄 58.06，72 笔时钟超限，474/480 有方向匹配，未证明联合显示。
- PID 941，65% → 60% 显示电量，未充电，亮度 App 55% 与系统 53%，系统全程正常，600 秒整机积分 3.11254 个电量百分点。请主控协调体感与第二侧常温起点。若原版从 60% 开始，5 个百分点超过约定，不能作严格整局节电归因。A16 与受管作业已释放，待主控转达恢复后再开原版。

## W96-16

2026-12-15 09:25:10 · [原版参数和系统录制起点](../../output/local-test-runs/ce802134420c45b68cf07a6bbecc4292/evidence/A/record.json) · [原包核验](../../output/local-test-runs/ce802134420c45b68cf07a6bbecc4292/evidence/long-source.json)。

- 主控已转达候选测后温感未知，原版测前已拔线、约 65%、机身常温。A 录制 09:25:10 启动，按 B 准备时长预计 **09:35:30 左右** 到第 30 杆结束，请主控协调背面温感，无需触屏。内部准入和实际业务起止待保存后回读。约 09:36:25 开始保存导出，期间没有设备查询。R44 另窗。

## W96-17

2026-12-15 09:39 · [十分钟完整判读](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md#w96-1617--原版与候选各十分钟) · [A 原始](../../output/local-test-runs/ce802134420c45b68cf07a6bbecc4292/evidence/A/state.json) · [A 读数](../../output/local-test-runs/44f5912294d444cd89bd849a8b775c46/evidence/long.json) · [严格未过](../performance-audit-20261209/implementation/w96/pair13.json) · [原序差异和事件时间](../performance-audit-20261209/implementation/w96/pockets13.json) · [归还](../../output/local-test-runs/ce802134420c45b68cf07a6bbecc4292/evidence/close.json)。

- A16 两侧各 540 次完整返回装配、0 取消、60 采用、1,080,846 记录器帧与 4,454 事件。第 16 杆第 14 笔、30 杆第 10 笔的 pockets 仅次序反转。字段来自 [按字典收集](../../CuePhys/Core/Physics/ShotPredictor.swift#L700)，两笔实际事件位时、袋口、顺序相同，实际采用 292、544，未用 289、537。全部局面及终盘一致。通用状态文字可能受排序影响，未验同屏。原 equalWork、comparable 仍为 false，未放宽。
- 原版运动 56.42 Hz、753/11848 慢，候选 59.81 Hz、41/12552 慢。原版第 4、5 分钟约 51 Hz，末分钟回到 59.27 Hz。两侧均 65% 起、亮度 55/53、系统正常 600 秒，A 3.80791、B 3.11254 满电百分点。只报告读数。B 体感未知，A 可能结束近一分钟后才摸，当时接近常温，均未知结束瞬间。A 09:35:29.727 结束，临时标识及工作区已归还。R44 单独办理。

## W98-01

2026-12-15 09:52 · [单次原件](../../output/local-test-runs/5bc1240d44944cc0ace35f5903a0a7ce/evidence/system44.json) · [命中一次](../../output/local-test-runs/5bc1240d44944cc0ace35f5903a0a7ce/evidence/device.log#L97) · [原判读失败](../../output/local-test-runs/5bc1240d44944cc0ace35f5903a0a7ce/evidence/command.log) · [隔离包](../../output/local-test-runs/7c9b694dc8ab4e97b53f1188fde79255/evidence/package.json) · [归还](../../output/local-test-runs/5bc1240d44944cc0ace35f5903a0a7ce/evidence/close.json)。

- W89 必须竖屏，修正原横屏 XCTest 驱动后唯一按压横拖成功。R44 原补丁未变。47 次事件、38 次 pan、37 次调瞄、16 次结果、末代 42，done44 和 restored 均成立。A16 两个新标识已移除，原有安装一致。仅 Mac 离线判读，不再上机。
- 请渲染线直接复用原件。judge.py:18 的严格相等失败，Hooks.swift.in:47 和 49 先后读了两次 now，实差 0.416665 微秒，均在末事件分发内。严格触点时钟区间交集也相差约 3.64 皮秒。保持原失败。独立读取无触点时钟依赖的实际呈现，随后交接。

## W98-02

2026-12-15 · [采集侧结账](../performance-audit-20261209/implementation/DAILY-3D-WAVE98-20261215.md#单次真机回执及边界) · [只读复算](../performance-audit-20261209/implementation/w98/dispatched98.py) · [逐笔数据](../performance-audit-20261209/implementation/w98/dispatched98.json) · [原件](../../output/local-test-runs/5bc1240d44944cc0ace35f5903a0a7ce/evidence/system44.json) · [恢复竖屏](../../output/performance-daily-wave98-20261215/portrait/closed/display.txt)。

- 只看回调到正呈现。37 笔中 30 笔有不同机位到目标的严格回执。回调至对应呈现中位 70.14 ms，will 至呈现 66.49 ms，取图 0.80 ms，取图后至显示 65.00 ms。24/30 在 will 时有 3 张早先表面稍后才显示，其余 6 笔有 2 张。没有 GPU 完成或人手触控延迟证据。
- 15 个调瞄代次和单独终代 42 完整回传，有窗内同笔同屏证据的增量为 0。松手后 23.87 ms 回传、24.48 ms 安装、101.55 ms 第 83 帧首次见 42 代轨迹，机位编号 59 与最终输入 37 不同，严格末态同屏不成立。原判读失败保留，触点重合与第二次视线等待未知。只拖一次。两个临时 ID、受管作业均释放，进程清单与进场前一致。未改生产或 R44。

## W96-18

12 月 15 日 · [同杆松手前后](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md#w96-18--剩余慢帧集中在哪种画面) · [机位与绘制间隔图](../performance-audit-20261209/implementation/w96/scene18.svg) · [60 份逐杆读数](../performance-audit-20261209/implementation/w96/scene18.json) · [可复算入口](../performance-audit-20261209/implementation/w96/scene18.py)。

- **剩余慢帧优先查高机位持续渲染。** 两版相机最高三杆 12、15、22 恰为各自拖瞄最慢三杆，0 投递超限。B 三杆 37/191 慢，其余 39/2137。松手后无新解且机位固定，仍为 8/53 对 2/532。相邻 will 中位 A 25.07、26.27、22.89 ms → B 19.42、20.48、18.05 ms。第 15 杆此时取图仅 0.12 ms，显示 48 Hz。第 9 杆贴长库但机位较低，求解相近、拖瞄取图 16.08 ms，仍 59.25 Hz。
- 以 12、15、22 代表问题画面，9、28 作反例，不能按高度改镜头。没有帧级 GPU 完成记录，不能锁定台呢、GPU 或线程等待。3、23 的低位零星慢帧和 10 的第三人称运杆另列。仅读 W96 两份原件，无设备、生产或原判变化。

## W99-01

12 月 15 日 · [R46 原生 A16 单项报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE99-20261215.md) · [同帧 GPU 活动](../performance-audit-20261209/implementation/w99/frames99.json) · [呈现与电热](../../output/local-test-runs/a551cfb4ba3249489dd56ea9b2b7ae41/evidence/observation.json) · [设备四段](../../output/local-test-runs/1012528be26447a8987016ff40fcdf68/evidence/) · [GPU 和画面](../../output/local-test-runs/d2d9b348dc404cdfa617fcb5f52d0bb8/evidence/) · [导出](../../output/local-test-runs/1ff26b80519f417c9b2344f8ef5ff892/evidence/)。

- W96 同负载单包 W30 8c41d791 对 R46 4fc34188，未混 R29/R32。四段各 36 次实算、装配、4 次采用和连续盘面匹配。运动 55.42 → 57.49 / 57.50 Hz，两对慢间隔均 53 → 29，拖瞄无一致收益。另采第一杆整帧 GPU 活动均值，拖瞄 −5.47%，两次转镜起始约 −11%，滚球 −5.66%，运杆 +6.60%，运动 P95 22.05 → 28.37 ms，顶点时段和跨帧重叠增加。第二杆实际图保留异帧差异。
- 同起点首对 40 秒整机用电 0.242139 → 0.228791 百分点，低 5.51%。首对脚本迟到与跨工具亮度严判未过。反序 45% 对 40%，原作业因电量差拒绝，保留失败，反序只列观察。全程系统热态正常，不能声称降温。构建、原件和读取路径见报告，设备与所有本轮工作目录已归还。未改正式，保留为独立候选。

## W100-01

12 月 15 日 · [逐杆与俯视隔离](../performance-audit-20261209/implementation/DAILY-3D-WAVE100-20261215.md) · [两组逐帧索引](../performance-audit-20261209/implementation/w100/comparison.json) · [球影差异](../performance-audit-20261209/implementation/w100/slots.json) · [原件 S/T](../../output/local-test-runs/c8989b47ae7f4998a59f0d6fd67a9fde/evidence/)。W99 两对收益都来自第一杆，俯视返回后第二杆运杆片元约 19.39 → 19.39 ms。W100 只用 R46，首杆均慢 4 次，第二杆停留第三人称 60.00 Hz、慢 0 次，俯视返回 55.31 Hz、慢 26 次。36 次完整摘要和逐杆呈现机位相同。T 有一次主机 Swift 进程，严格空闲失败，输入迟到保留，定位到切换流程，未分离重挂与预览内部状态。原件采用第 21、39 代，第二杆静止 3 号槽确实变化，不能仅用物理运动名单。独立包和工作区已归还。未改正式，下一项只在 S 看 R47 增量。

## W101-01

12 月 15 日 · [A16 原生 R46 对 R47](../performance-audit-20261209/implementation/DAILY-3D-WAVE101-20261215.md) · [逐阶段汇总](../performance-audit-20261209/implementation/w101/tables.json) · [显示和完整负载](../performance-audit-20261209/implementation/w101/display.json) · [GPU](../performance-audit-20261209/implementation/w101/gpu.json) · [设备](../../output/local-test-runs/0be7f633e32d4c3fa2c0548a709b9d8e/evidence/)及[导出](../../output/local-test-runs/40e2561f4c1b42a6aec3ae3afa55f6ee/evidence/)。

- 同包 S 无临时俯视，实际 4fc34188 → 391895f3，36 次完整解与 W99 B3 匹配，真实采用、终局、呈现机位及槽一致。第一杆整帧 GPU 17.23 → 15.71 ms，慢 4 → 1 次，第二杆 15.91 → 15.50 ms，慢 1 → 0 次。运杆与初滚两杆同向，首杆拖瞄 +0.99%、次杆后段滚球 +2.04% 反例保留。两边各 24 笔脚本超时，非真实手指对照。系统热态正常，未测节电降温，动态像素未验。建议保留 R47，先查 W100 暴露的预览切换路径。仅隔离，正式和手测不动，A16 和工作区已归还。

## W102-01

12 月 15 日 · [A16 原生五组速度诊断](../performance-audit-20261209/implementation/DAILY-3D-WAVE102-20261215.md) · [逐杆实显](../performance-audit-20261209/implementation/w102/direct-table.md) · [原始数据和归还](../../output/local-test-runs/c564bde677214c23bb9d9913fb64bf55/evidence/)

- R47 研究参照 A 两杆运动慢 1 / 0 次，拖瞄 2 / 1 次。T、D、B 各自仍有慢帧。只有全场简化 F 两杆两阶段均为 0。五组 180 次完整结果与参考相同，B 第二杆 9 笔迟到，保留节奏失败。保持充电，亮度约 55%，热态正常。破坏性诊断仅定位，未改生产或测电热。
- [首轮 GPU 保存失败及分组核验](../performance-audit-20261209/implementation/w102/coverage.md)保留。独立包已移除。后续只补[首杆 GPU 短窗](../performance-audit-20261209/implementation/w102/short-window.md)，不拿 60 Hz 实显估算 GPU 时间。

## W102-02

12 月 15 日 · [首杆 GPU 取证留存](../performance-audit-20261209/implementation/DAILY-3D-WAVE102-20261215.md#单杆-gpu-取证留存) · [已签包](../../output/local-test-runs/63476a509ee44b929bccc7c50015379d/evidence/package.json) · [读取检查](../../output/local-test-runs/e1b4bb5f63a8481da7952e297ee5d028/evidence/checks.json) · [恢复方式](../performance-audit-20261209/implementation/w102/first-gpu.md)

- 只在隔离副本首杆 rest 和原 overrun 检查后正常结束。单杆形状和六项异常拦截通过，未上机、未得 GPU 时间。两份受管工作目录已回收，iPad 继续归还，正式和手测未改。
- 主卷现约 11.1 GiB。待主控确认安装前可用 ≥15.75 GiB、单段跟踪前 ≥14.25 GiB，建议留 18–20 GiB 和约 12 分钟。只先验 A，合格并有余量再按 T、F、D、B。五组覆盖和双杆实显已结账，保留原失败。

## W102-03

12 月 15 日 · [A16 首杆 GPU 结论](../performance-audit-20261209/implementation/DAILY-3D-WAVE102-20261215.md#首杆-gpu-结果) · [八阶段统计](../performance-audit-20261209/implementation/w102/first-results.md) · [A、T、F、D 原件](../../output/local-test-runs/6956523543084bfc8f119e2f77da5e0e/evidence/) · [B 原件](../../output/local-test-runs/848f70dece5f4d598d8da0696a4a5846/evidence/)

- 同一签名包，87 个样本均电池供电、亮度约 55%、热态正常，90 次完整解与首杆原件匹配，每组 13 时标，3063 帧均可归属，1809 运动正回执机位和槽一致。A/T/F/D/B 出杆至停球整帧均值为 15.89/15.08/5.88/15.36/8.51 ms，P95 为 16.49/16.90/6.08/16.23/11.74 ms。F 拖瞄均值少 61.62%，B 拖瞄仍 12.86 ms、P95 17.22 ms。优先看低位保留的球、杆与辅助绘制，无法用组间相减归因。
- A/F 无超限，T/D/B 各 10/14/3 笔超限。B 在主机冲突后独立补采，距 D 录制关闭 900.883 秒。原失败与充电双杆实显分别保留。只看首杆 GPU，不外推功耗、温升、真实跟手或产品收益。两次清单相同，独立包、受管工作区均回收，17:47 已归还 A16，正式代码及手测版未变。
- [B 时序反例](../performance-audit-20261209/implementation/DAILY-3D-WAVE102-20261215.md#b-首杆拖瞄的一次长间隔)单列。显示 39→40 间隔 66.66 ms，线程 9219 回调跨度 67.37 ms，主控核得本进程 GPU 工作空档 59.78 ms，Metal 帧 129 的 Active 并集 9.17 ms。g5 在长回调后才开始求解，具体阻塞位置未定。

## W103-01

12 月 15 日 · [A16 空场 B0 报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE103-20261215.md) · [实机](../../output/local-test-runs/4e3a6ed74cd64bb2b6f7fffdca8ef4bb/evidence/) · [恢复原表](../../output/local-test-runs/573bf59022f64e4c980804d00287ec12/evidence/tables/B/) · [逐帧](../../output/performance-daily-wave103-20261215/linked103.json)

- 唯一一次构建和首杆，空场相机全排除，PID 1324 全黑覆盖，1327 测量。录制按时结束，保存期触发保护，原作业退出 1 不改判。只读克隆取回 13 个时标、619 个可归属提交。365 次运动提交都有 1640×2360 原生写入、唯一呈现请求、正回执和独立交换，两次在停球后才显示。三编码器顺序同 B，末 Render 写主表面。363 个交换落入时标窄窗，另两条保留约 22–25 微秒偏差。
- 请求到停球整帧均值 / P95 为 1.533 / 1.547 ms，旧 B 为 8.511 / 11.737 ms。实际回执约 59.84 Hz，247→248 仍有 33.331 ms，后一帧 GPU 先于前帧交换 13.114 ms 完成。18 次结果、g21、终盘、365 对姿态与 16 槽匹配。拖瞄迟到 11/16 对旧 B 的 3/16，不能推产品收益或归因单一材质。保留运动窗外回执与交换差异。
- 正式、手测与研究原件均保留，临时程序卸载，清单恢复，四个工作区已回收。A16 已归还。未测电热。建议将触球后的呈现队列间隔与场景 GPU 成本分别看待。

## W104-01

12 月 15 日 · [B1 / B2 受管隔离记录](../performance-audit-20261209/implementation/DAILY-3D-WAVE104-20261215.md) · [同包](../../output/local-test-runs/9cf1fba5cc5445c9abad1f9aa954b436/evidence/) · [B1 图](../../output/local-test-runs/9bf51d37f04c44418831851e6fa83970/evidence/B1/coverB/sample.png) · [B2 图](../../output/local-test-runs/9bf51d37f04c44418831851e6fa83970/evidence/B2/coverB/sample.png)

- B1 仅简化 20 个球杆与球材质槽，九个球面内区和 F 相同。B2 原版球 16 槽保留，双灯和 32 个灯球关系未变，八个目标球内区和 B 一致，母球有 36 个像素不同。动态落袋克隆和运动阶段检查已备，尚未实测。
- [首作业](../../output/local-test-runs/9bf51d37f04c44418831851e6fa83970/evidence/)空间门槛未过。恢复后 [PID 1353 零输入](../../output/local-test-runs/d5a0d98e3b314766a3d4148d0d1f4380/evidence/status/state1.json)实读电池 85%、未接电、亮度 80%、热态正常，原亮度要求 55% 未通过。两份退出 1 原样保留，均未发起 Metal 或运动，设备已归还，三个工作区已回收，原程序与手测清单保持。未改生产。
- 19:01 主卷约 10.83 GiB。两次安装后实降约 0.66 / 0.73 GiB，建议恢复至 11.75 GiB 再开始，正式段仍须各自稳定 ≥11 GiB，8.5 动态保护不变。[重入路径](../performance-audit-20261209/implementation/w104/README.md)复用签名包及已通过的验图，按主控转达的实际亮度选择，严格 55% 与仅比较两侧同现值分支分列。未得到新通知前不取设备。

## W104-02

12 月 15 日 · [首杆速度、缺口及复算](../performance-audit-20261209/implementation/DAILY-3D-WAVE104-20261215.md) · [原测量](../../output/local-test-runs/57dcd6aa511e477d8d91e27cdf9b7ad8/evidence/) · [B1 逐帧](../../output/performance-daily-wave104-20261215/B1-links.json) · [B2 逐帧](../../output/performance-daily-wave104-20261215/B2-links.json)

- A16 独立同包，用户选择保留当前亮度 80%。电池 85%、未接电、低电关、热态正常。B1 / B2 运动整帧 GPU 均值及 P95 分别为 1.928 / 2.032 和 7.452 / 8.210 ms，运杆 2.034 / 2.221 与 7.924 / 8.340 ms。原 B、B0 亮度为 55%，保留此前准入失败，不作组件比例或产品节电结论。建议优先核球面着色的同画质计算。
- [两侧各 18 次实算、g21 采用、终盘、姿态与 16 槽](../performance-audit-20261209/implementation/w104/paired104.json)同源匹配，脚本迟到 11/16 与 0/16。各 58 个运杆提交，球心、透明度、镜头及槽位组内不变。落袋 4 号球分身及灯球关系、还原均已核实。
- 运动正回执分别为 367/367、366/366，均有 3 帧停球后才显示。B1 [原严格失败](../performance-audit-20261209/implementation/w104/B1-failure.json)保留，draw 493 无 160609 交换，运动只可核 366 次，另 draw 446 超时钟窄窗。B2 运动 366 次全核，转低位 draw 18 缺 160971 交换。未桥接。两组运动均约 59.84 Hz，各一次 33.33 ms，后帧 GPU 均在前帧交换前完成。B1 拖瞄 41→42 约 50 ms，will→did 为 65.39 ms，GPU 2.09 ms。见[慢帧与系统交换缺口](../performance-audit-20261209/implementation/w104/gaps104.json)。
- 新采集和两个导出均正常结束，[独立包已移除、清单恢复](../../output/local-test-runs/57dcd6aa511e477d8d91e27cdf9b7ad8/evidence/close.json)，工作区已回收，19:19 已归还 iPad。无生产或默认变更，不再补采。

## W105-01

- [专项报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE105-20261215.md) · [分阶段及八份 XML 原件入口](../performance-audit-20261209/implementation/w105/phases.md) · [真机原图交互对照](../../output/performance-daily-wave105-20261215/compare.html) · [设备记录](../../output/local-test-runs/4a804450e7e14af8b571cc7ef5ec5598/evidence/)。同包、原生 B2、80% 亮度电池供电，八进程各一杆，18 次完整解与 g21 采用、终盘逐组相同。固定球姿态与朝向一致，滚球取样时刻及拖瞄到达不同。
- 出杆至停球，原版 A 整帧 GPU 均值 7.527 ms。单独移除直射 D0、反弹固定受光 C0、镜面 S0 分别少 2.757 / 2.901 / 0.470 ms，不能相加。预计算 D / C / S / J 分别少 27.9% / 37.1% / 1.5% / 61.4%。优先 C，实配 1,152 字节。J 实配约 5.35 MiB，三处画面最大通道差均 1 级。若继续，优先完整球桌 C 对 C+D，单独核首次反馈。
- [正回执与交换覆盖](../performance-audit-20261209/implementation/w105/coverage.json)为运动 2,929 和 2,922。A 和 J 运动交换全，J 拖瞄缺 1。保留 C0/S0/D/S 运动交换缺项、脚本迟到及 [J 449、S0 365 缺写入 Fragment 等问题](../performance-audit-20261209/implementation/w105/fragment.json)。严格可链接子集 J 降 61.39%。A/J 59.84/60.00 Hz，[首次正呈现](../performance-audit-20261209/implementation/w105/first.json) 74.42/100.94 ms。GPU 收益未证整局跟手和电热。20:15:34 [设备归还](../../output/local-test-runs/4a804450e7e14af8b571cc7ef5ec5598/evidence/close.json)，十项受管工作区已回收，未改生产或手测。

## W106-01

- [完整球桌结果与核验](../performance-audit-20261209/implementation/DAILY-3D-WAVE106-20261216.md) · [五段原件与分杆](../performance-audit-20261209/implementation/w106/power-5.md) · [恢复入口](../performance-audit-20261209/implementation/w106/HOST.md)。
- A16 电池 65%，热态正常，应用亮度 50%、系统两表 52 各自稳定，跨来源差异保留。五次各 36 个完整结果及 g21/g39 与 W101 相同。A1 / B1 / CD1 / J1 / J2 出杆到停球 >20ms 间隔 27/25、1/1、1/1、0/1、0/1。40 秒全机估算 0.237247 / 0.186783 / 0.176006 / 0.171624 / 0.171396 个百分点。J1 相对 CD1 首杆低 4.98%、次杆高 0.60%，脚本迟到有差别，缺反序，不据 2.49% 下选型结论。
- [CD2 未发起](../../output/local-test-runs/ae3cf2b4e55e4960af334c943442bc89/evidence/preCD2-rejected.json)，[独立安装已归还](../../output/local-test-runs/ae3cf2b4e55e4960af334c943442bc89/evidence/close.json)。02:15 所有作业均已回收，未改生产。主卷余量未满足时不再安装。下一窗口仅 CD2/B2/A2、独立 GPU 四组，沿用同签名包，主控正协调空间。

## W106-02

- [最终报告](../performance-audit-20261209/implementation/DAILY-3D-WAVE106-20261216.md) · [8 次用电与显示](../performance-audit-20261209/implementation/w106/power.md) · [GPU / 逐帧表 / XML](../performance-audit-20261209/implementation/w106/phases.md) · [交换与峰值](../performance-audit-20261209/implementation/w106/causal.md)。同包补 CD2/B2/A2 和四个独立 GPU 进程，原件全部保留。24 杆共 432 次结果与操作、采用相同。
- 建议优先 CD，R47 台呢加双项球面，保留原镜面。出杆至停球 GPU 整帧均值首 / 次杆，A 22.463 / 19.406、B 15.791 / 15.516、CD 15.533 / 15.462、J 15.567 / 15.561 ms。CD 整机估算相对原版正反序低 25.81% / 23.37%，相对仅台呢低 5.77% / 6.00%。J 比 CD 读数再低 2.49% / 1.00%，反序电量起点 65% 对 60% 不符，且未超过 CD 自身波动。计时外 CD 首次准备约 200 ms，不能按长局、温升或严格纯着色因果解释。
- 运动内 2745 个提交，2736 个正回执，2737 个唯一交换，2728 个同时有正回执，2722 个在时标内。2049 个 GPU 先结束再入队，688 个先入队，已关联的系统交换均晚于 GPU。保留严格失败、缺口、投递迟到和对照中断，不补跑。[设备作业 dd14e026](../../output/local-test-runs/dd14e026366a40e283a8ecc2431a5bfa/evidence/close.json) 已归还，02:40 恢复原应用清单，导出均已回收。生产和手测版未改。

## W107-01

- [采前和零输入记录](../performance-audit-20261209/implementation/DAILY-3D-WAVE107-20261216.md) · [续接条件](../performance-audit-20261209/implementation/w107/HOST.md)。A16 原生全桌 R47 原球 B、三项球 J、仅排除实体球外观 N。已验签 [ea3fef6f](../../output/local-test-runs/ea3fef6fa6454e8195c4f2c721ed5c2d/evidence/package.json)，已保存并重开 A16 Medium 和 Performance Limiters 专用模板，未认定实际固定或取得有效计数。
- [第一杆 B](../../output/performance-daily-wave107-20261216/106B-states.json) 与 [J](../../output/performance-daily-wave107-20261216/106J-states.json) 旧自动档在运动 Active 上分别 38.70% / 13.20% 处于最高档。第二杆最低档占比 0.92% / 30.78%。旧表直接复算，未重录。
- [07:52 原记录](../../output/local-test-runs/af70ad338966443e86561713d3ce7417/evidence/status/state1.json)为电池 10%、亮度 50%、低电关、热正常。保护退出，0 笔无采样。[已还机](../../output/local-test-runs/af70ad338966443e86561713d3ce7417/evidence/close.json)，受管工作区已回收。请主控协调接电，须超过 20% 才能开始实际负载。同包接电分支和离线取证已备。生产和手测不变。

## W107-02

- [设备现场与证据](../performance-audit-20261209/implementation/DAILY-3D-WAVE107-20261216.md) · [N 验图](../performance-audit-20261209/implementation/w107/coverage.json) · [设备原件](../../output/local-test-runs/010ba733ebbc49cb9dcced9f62852e87/evidence/)。接电后 20%、20%、25% 等到达标，三段同包 B / J / N 独立 PID、接电 30% / 35% / 35%、50% 亮度、低电关、热态正常。108 份完整解与两次采用代次均同源，第一杆分别 8 / 0 / 3 笔脚本迟到，第二杆均 0。N 仅去球体及 4 号分身，保留 16 槽、双灯和其它显示并恢复。已于 08:32 [归还 iPad](../../output/local-test-runs/010ba733ebbc49cb9dcced9f62852e87/evidence/close.json)，正式、手测和用户数据不变。
- [短探针](../../output/local-test-runs/3a5772d879474b49a34f73ab2f8e1252/evidence/)有真实 2/2 和 1/2 区间，设备级 GB/s 等 28 个计数器，info 仍为 1/0/0。无同频、独占流量或指令量结论。[B 子集](../performance-audit-20261209/implementation/w107/B-subset.json)两杆运动 675 帧全在中档，链路保留缺口。其余原件离线复核中，无需再用设备。

## W107-03

- [结论与归还](../performance-audit-20261209/implementation/DAILY-3D-WAVE107-20261216.md) · [原件和分杆](../performance-audit-20261209/implementation/w107/phases.md) · [中档](../performance-audit-20261209/implementation/w107/subsets.md)。接电 A16、50% 亮度、原生全桌 60 Hz，2,057 个运动主提交全部 Active 在实际 / 期望 2/2，info 为 1/0/0，不能称锁频。B 原球 → J 三项球第一杆 55.39 → 58.52 Hz，慢间隔 28 → 9，同帧均值 19.903 → 20.295 ms，P95 22.151 → 29.951 ms，去跨帧重叠每提交 18.084 → 16.859 ms。第二杆 59.82 → 60.01 Hz，同帧 16.696 → 15.070 ms。N 隐藏实体球仍有 10 / 1 次慢间隔。2,050 正回执、2,049 唯一交换、2,039 两者齐且在时标内。保留原失败。
- [计数和原 XML](../performance-audit-20261209/implementation/w107/counters.md) · [标签、片元和交换](../performance-audit-20261209/implementation/w107/events.md)。J 首杆 125 帧提示与 ID 27 非零区间逐一重合，亦都与早两个提交的片元工作重合。9 个长间隔两端均有提示，另 106 个两端有提示却正常。B、N 运动内均无该提示或非零样本。设备各段计数仅覆盖约 39.3%，无进程指令、周期和能耗推断。建议保留 W106 的 CD 研究优先级，聚焦首杆运杆和初滚的跨帧重叠。无新增实测请求。主机和 iPad 均归还，正式与手测不变。

## W108-01

- 12 月 16 日 · [iPhone 16 Pro 原生完整桌 60 / 120](../performance-audit-20261209/implementation/DAILY-3D-WAVE108-20261216.md) · [四组按阶段实显](../performance-audit-20261209/implementation/w108/stages.md) · [主测原件](../../output/local-test-runs/1366f2d849a245f7bf6c09519e774c41/evidence/)。手机 B3 台呢，原球 A / 三项预计算 J。144 次完整求解与 8 次采用核对通过。两档四组运动正回执均 59.99 Hz。共同 30 笔机位从接收到实显中位 A60 / A120 为 67.31 / 86.14 ms，J60 / J120 为 43.85 / 90.33 ms。脚本迟到保留，不能作手指或同笔轨迹延迟。
- [J120 系统原件](../../output/local-test-runs/24419878bb15431ba0400375a98f4ef3/evidence/J120/) · [XML](../../output/local-test-runs/a453ca5b470a46bc9043180906b78a30/evidence/tables/B/) · [逐帧交换](../performance-audit-20261209/implementation/w108/J120-sync.json)。第一 / 第二杆 GPU 7.652 / 6.384 ms，368 / 643 次提交均命中内屏交换。第二杆正回执 640，826–828 零时间另列。947–1440 连续 493 个间隔为 119.98 Hz 且球心有变，1441 的 GPU 在前次交换前已完成，随后 26 个间隔系统期望、同步与交换一起回到 60。未证明调档原因，建议优先查播放推进与取景时序。
- A120 系统组余量不足未开，保留整窗、初次解析、队列先后及回执缺口。未测功耗或温升，未改正式或默认。[09:32:49 已归还手机](../../output/local-test-runs/24419878bb15431ba0400375a98f4ef3/evidence/close.json)，原包保留，受管工作区已回收。

## W109-01

- [iPhone 16 Pro 原生完整桌两项独立观察](../performance-audit-20261209/implementation/DAILY-3D-WAVE109-20261216.md) · [对照表](../performance-audit-20261209/implementation/w109/phases.md) · [计时](../performance-audit-20261209/implementation/w109/cadence.json) · [同包 S / D](../../output/local-test-runs/53d4e4e4166b44f19f8272f38996c57b/evidence/)。同为 120 请求，持续绘制出杆至停球 59.95 / 59.99 Hz，双缓冲 39.88 / 39.93 Hz。共同 30 笔机位接收到正呈现中位 92.54 / 97.88 ms。原版 A120 为 86.14 ms。运行批次、亮度和电量差异保留，全部不接入。
- S 球滚动 586 个间隔均约 16.67 ms，577 对有动作证据，全部吻合 atTime、仅 55 对吻合呈现时差。两臂 72 次完整求解与 4 次采用核对、空闲停绘。超限和零回执保留，未证轨迹逐笔可见。只在冻结副本，未测电热。[10:02:01 已释放](../../output/local-test-runs/53d4e4e4166b44f19f8272f38996c57b/evidence/close.json)，正式和手测不动。W110 另做独立播放取样。

## W110-01

12 月 16 日 · [手机播放取样](../performance-audit-20261209/implementation/DAILY-3D-WAVE110-20261216.md) · [执行入口](../performance-audit-20261209/implementation/w110/HOST.md) · [13fbc9aa 事件包](../../output/local-test-runs/13fbc9aacd90419887e83b129784243d/evidence/)。原试验因 8 个事件延迟止步，未上机。仅事件保护版 c52fbfd1 / d569c1a6 已构建验签，保留原三表面、按需和完整 B3 原球，受管工作区已回收。手机[正式版占用](../../output/local-test-runs/9e38c799050f4ead84714567fb212372/evidence/pre-process.log)使预检止步，原 App 未动，无安装、无重测。等主控传达可用窗口，再按同包单次两杆确认取样落后、同拍与实际效果。未确认实时电量，前次结束为 25%。

## W110-02

- [iPhone 16 Pro 事件保护版](../performance-audit-20261209/implementation/DAILY-3D-WAVE110-20261216.md) · [分杆](../performance-audit-20261209/implementation/w110/stages.md) · [球位图](../performance-audit-20261209/implementation/w110/steps.html) · [逐帧时钟](../performance-audit-20261209/implementation/w110/clock.json) · [唯一 T120 原件](../../output/local-test-runs/11a2e19612e34f9e82b06197848a1f7e/evidence/T120/state.json)。13fbc9aa，三表面按需、B3 原球，接电仅测速。574 对滚球间隔中，原时钟步长与实显间隔平均绝对差 7.885 ms，实际应用后 0.716 ms。取样平均落后 5.69 ms，最多 16.67 ms。两杆首七步未变，实显仍 59.99 Hz，未证跟手收益。
- 36 次实算与两次采用对上 A120，9,068 个回调逐帧同拍，14 事件和球架两界保持。终盘球心一致，13 号朝向与 A120 差 14.19°。首杆拖瞄 41.67 ms 长间隔、脚本迟到、零回执、首尾差和计分空值保留。轨迹与分身逐帧可见性未证，暂不接入。[前置退出](../performance-audit-20261209/implementation/w110/HOST.md)保留，未重复双杆。[10:36:14 已归还](../../output/local-test-runs/11a2e19612e34f9e82b06197848a1f7e/evidence/close.json)，原安装不动，受管工作区已回收。
