# P36 lifecycle-r2：实际双侧事件与原算法重放

2026-12-09；Test Engineer，同会话模型。**本轮首次选位差异已定位到实际硬障碍圆几何输入；全部 102 次实际 placement 均与原 Swift 算法精确相等。不能将该结论追溯为 r6 原图根因，也不关闭完整视觉、Pad P40 或 G4。** 本次只读归档、初始化/导出完整副本并写新分析目录；没有运行 App/远端，没有修改生产、探针、冻结源、历史分析器或旧结论。

## 实际身份与完整性

| 项目 | 原版 before | 候选 after |
|---|---|---|
| job | `perf-wave1-p36-lifecycle-before-20261209-r2` | `perf-wave1-p36-lifecycle-after-20261209-r2` |
| snapshot | `28c8c2718fd3113777a9f474b0fe1fc97c636da3db8476c30fbfa43e3a2e69a7` | `455571d5e40d0d58b34f11f90d818ddaae028fcb3e4ed60a0cbf8a870b579a9a` |
| 实际 XCTest | 1 Passed / 0 Failed / 0 Skipped | 1 Passed / 0 Failed / 0 Skipped |
| 原 xcresult 文件 | 68，SHA/完整 mode/执行位前后不变 | 68，SHA/完整 mode/执行位前后不变 |
| 目标附件 | 18，三启动×三机位×结构/raw 两份 | 18，同协议 |
| placement 实际重放 | **51/51 精确匹配** | **51/51 精确匹配** |

唯一方法：`V52DailyClearanceUITests/testCloseupFixture0LifecycleNonvisualDiagnostics()`。设备为 iPhone 17 Pro 模拟器 / iOS 26.2 (23C54)，不是 iPad/真机。三次独立启动各走 2D→第三→第一人称、每段持触 12 秒；一方法含九阶段，不能写成九项测试。完整执行/归档身份、附件 UUID/payloadID/时间/SHA 在 [before-index.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-lifecycle-r2-actual-analysis/before-index.json) 与 [after-index.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-lifecycle-r2-actual-analysis/after-index.json)。两侧实际方法时长约 212/215 秒仅为整条诊断耗时，不作性能比较。

after 原 xcresult **完整复制**到新的 `p36-lifecycle-after-r2-review/readable.xcresult`，复制后先核字节和 mode，再仅为副本增加 owner 读写/目录执行权限；串行导出 summary→tests→方法详情→activities→全部 attachments，无只导出失败附件或筛选参数。before 归档中名为 `test-details.json` 的文件实际是整棵 tests 树，因此从既有 review 副本导出真正方法详情和 activities；没有猜补结构或放宽解析器。命令/退出值见 [export-commands.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-lifecycle-r2-actual-analysis/export-commands.json)，原件核验见 [original-preservation-final.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-lifecycle-r2-actual-analysis/original-preservation-final.json)。

主控已独立审过的冻结分析器**无修改**，两侧真实 schema 均接受，无拒收后特例。每启动实际 129 条 emitted records（完整 seq 1–129），共 **774 条**全部保留；placement.seen=retained=17，无 placement 省略。display 的同结果省略、projection.refresh 的同输入省略仍按原计数保留，不能扩称逐渲染帧全记录。原文算法的 macOS Foundation/CoreGraphics 重放不加像素/数值容差；JSON 重建 binary64 值的精确相等不冒充 producer 原位 bitPattern 采集。

## 首次 previous、隐藏与 child 接纳的实际顺序

六次启动均出现同一序列结构：每个机位首条 placement 分别为 seq **35 / 56 / 95**，`previous=nil`。因为本轮全部 17 次 placement 实际保留，可以将它们限定称为本次 trace 内各阶段首次实际求解；不改变通用分析器仅能选择“首条保留记录”的合同。

第三→第一人称的六组实际事件均为：

1. seq84：actual Published `snapshot.sink incoming=nil`。
2. seq86/87：`visibility false` 前还有第三人称 previous，回调后 previous 已为 nil；seq90 child.disappear 时 previous 仍 nil。
3. seq91–93：actual incoming 已非 nil；seq95 求解 first-person，previous=nil，得本轮首个位置。
4. seq96/97 才执行 visible=true 回调；seq100 接入新 projection；seq101/102 child.appear 将 **seq95 真实 incoming placement** 写入 previous；seq103 原规则返回该有效 previous。
5. seq104 才出现本次 nudge 后的新方向；首次 seq91 的方向与上一段末方向相同。后续输入/投影变化仍经过原 valid(previous) 规则。

因此 **本轮首次位置分叉不是直接携带上一机位 previous，也没有出现“nil→nonnull 被合并后隐藏回调缺失”的该条假设事件链**。seq90 的 child.disappear 载荷 `visible=true` 是该回调自身捕获值，不能当成重新显示的全局状态；真实 visibility.after=false 和 previous=nil 记录同时保留。seq95 仍属于旧 epoch=2/evaluation=7，随后 true 回调才开启 epoch3；不能只筛 epoch3，把已经发生的首次求解丢掉。

每启动余下 14 次 placement（共 **84 次**）都验证原 `valid(previous)=true` 且 result 精确等于 previous；没有 child.change 事件。这是本次**同机位首显后的既有位置保留规则**，与跨机位首次 previous=nil 分开。原 r5/r6 的未采时序仍未被追认。

## 首次选位的直接输入原因

下表中心均为 **overlay stage 局部 CGPoint**，直径均为 128；不是旧 r6 的窗口/AX frame。L=`(262.9323295154165,147.68609484193564)`，R=`(309.1659808372801,124.34418968387129)`。

| 实际启动 | 第一人称首次 result | 唯一变化硬圆的中心 | 半径 |
|---|---|---|---:|
| before 1 | L | (309.45168640368627,239.87373364257815) | 32.558389323321705 |
| before 2 | R | (308.746303102905,239.38298046875002) | 37.75637121304443 |
| before 3 | R | (309.3914599632566,239.73063671875002) | 40.12424016659247 |
| after 1 | R | (309.3102832054441,239.68914807128908) | 40.86120597311102 |
| after 2 | R | (309.39928772204564,239.4428635864258) | 41.76209437276268 |
| after 3 | L | (309.33170654528783,239.90928662109377) | 36.99682530462091 |

六次 seq95 的 focus、sceneSize、diameter、previous=nil、effective bounds、segments、rectangles、polygons 完全相同。三个 hard discs 中两个完整值恒定，另一个中心/半径变化，数组位置也不同；四个 otherBalls 值的集合相同但排列不同。**全部原有序输入均保留**，未排序后冒充原始相等。

新目录使用冻结原文 Swift 求解器，另存 [counterfactual-requests.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-lifecycle-r2-actual-analysis/counterfactual-requests.json) 与 [counterfactual-results.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-lifecycle-r2-actual-analysis/counterfactual-results.json)。这是 **6 条实际输入重复重放 + 72 条明确标记的离线反事实**，不是新增 App 采样：

- 30 个有向跨启动组合，只把 host 唯一变化的 hard disc 完整几何替换成 donor 值，其余输入及顺序不变：**30/30 得 donor 的实际首次 result**。
- 同样 30 个组合，只替换 donor 的实际 otherBalls 有序数组：**30/30 保留 host 的实际 result**。
- 各启动分别仅反转 hard discs / otherBalls 顺序：12/12 保留原实际 result。
- 6 原输入重放精确；合计 **78/78**。这不是所有可能排列/输入的算法证明，也没有建立某个通用半径阈值。

这已闭合本轮**该硬障碍圆几何差异足以改变原求解器首次选位**的直接原因；没有“同一完整输入被新算法算成不同输出”的实际反例。原版与候选都出现 L，仅是这六个实际样本的分布，不证明出现概率相等。

## 母球姿态与投影的上游证据及剩余边界

坐标合同：SceneKit X–Z 台面、Y 上、米；node.position 是所属根的局部值，world matrix 第四列才是实际世界平移。按冻结 closeup0 `(0.87−0.035,0.12+0.05)` 与 `normalizedToScene` **逐操作 Float** 运算，母球根应为 `[0.8508999347686768,0.8285750150680542,-0.20319998264312744]`。六启动×十份 connected/revision 记录中，每份都只有一个可见节点匹配该值，且其 **presentation 世界平移也精确同值**；同时核五颗目标球映射及源码 root 挂载。没有按数组固定序号或跨进程 ObjectIdentifier 认球。

实际观察：

- 这 60 份母球映射均唯一；每启动十次母球 bounds、局部位置及整个 presentation 世界矩阵完全稳定。
- 跨启动母球 3×3 presentation 矩阵九个分量均有不同，bounds、平移、隐藏/透明度相同；五颗实际目标球全字段（除运行时身份）相同。
- seq95 六次 viewport 的 camera **model/presentation 世界矩阵、两套 projection、FOV、scale、near/far、bounds/frame、rig 模式等**除四个运行时 ID 外逐值完全相同；没有发现相机/视口这维的实际差异。
- seq100 connected 的全部 inputs（含实际 projectPoint basis、所有 nodes）除身份外，唯一数值差异是上述已唯一映射母球的 3×3 世界矩阵。原数组顺序保留，只在单列数值比较时剔除明确列出的进程身份字段。

源码再次核对：`AimCloseupCoords` 435–447 投影 **node.boundingBox 的八角，经 node.presentation.convertPosition** 后求屏幕 rect；472–480 以 `hypot(width,height)/2+4` 建球 hard disc，母球与 focus 球为硬障碍；其他球为软惩罚，ghost 另加 6。它依赖呈现姿态下的方盒投影，不是由球心和固定物理半径直接投影的球面圆。`AngleTrainingScene` 867–887 的母球 reseat 调 `BallSpinIntegrator.randomOrientation`，后者创建 `SystemRandomNumberGenerator`；closeup0 的 seed52 没有固定这条朝向。

因此，**本轮已实际观察到母球呈现姿态不同，且其输入机制与既有随机 reseat→包围盒投影相容**；不能再以“球位相同所以保护圆相同”为对照前提。上游仍保留最小缺口：seq95 是求解后的顺序相机读取，节点 connected/revision 不是与八角投影原子同帧，原始八角 projectPoint 输出没有采集。因此未声称逐角精确重建了当次圆、未获得原始 random/home 四元数，也不把当前矩阵移植到旧 r6 原图/红点纹理解释。实际节点与 source SHA/行号、完整差异见 [actual-input-explanation.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-lifecycle-r2-actual-analysis/actual-input-explanation.json) 和 [source-anchors.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-lifecycle-r2-actual-analysis/source-anchors.json)。

## 最小下一次视觉对照建议（仅方案，尚未实施）

可以在**新任务隔离冻结副本的指定 P36/P40 夹具分支**固定母球初始 home 四元数，先做同输入视觉 A/B。应在真实 `reseatCueBallHome` 选择本局 home 的原初始化位置，由该任务夹具选择相同合法单位四元数，然后仍执行原 `BallSpinIntegrator.applyPose`；每次真实 reseat 的夹具身份/值必须一致。**不在首显后强制 presentation 矩阵，不隐藏球纹理/障碍圆，不改生产随机默认、不改机位/画质/求解器/previous 规则。** 这测的是受控姿态下的 A/B，不宣称覆盖随机姿态分布。

沿已验证 r6 的完整 scene value/真实截图配对协议，保留每次启动、机位、持触和五个样本时点；在同一新冻结任务中保留现有 lifecycle 的首次输入/节点证据。先核母球及目标球实际世界矩阵、相机/视口、完整首次 solver 输入一致，再比 HUD/球面呈现；若仍有输入不同，留差异不能忽略后宣称视觉等价。Phone P36 与 Pad P40 分开列实测设备/方法；Pad 先核其真实 fixture 是否走同一 reseat 入口，不能套用 Phone 的方法通过。所有旧随机样本、失败、原件与旧 r6 图继续保留，不需要用大样本频率实验替代这次受控对照。

当前交付状态：实际解析/原算法重放与本轮输入原因分析完成，停止写入待主控审阅。**完整视觉等价=false，P36/r6 与 Pad P40 未决继续保留，G4/真机性能未关闭。** 没有新的生产修复或性能收益声明。
