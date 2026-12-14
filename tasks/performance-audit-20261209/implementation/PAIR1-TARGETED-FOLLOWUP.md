# PAIR1 定向补证

2026-12-10。主控已全文审读[最小方案](../../../output/performance-wave1-20261209/native-pair1-minimal-followup-plan/PLAN.md)，核3件封存产物及38个源码锚点，批准在隔离任务副本中实施下表补证。全部智能体沿用当前会话模型；生产仍是已实施的12文件范围。旧正式PAIR1与诊断r2两项严格拒收保留。

| 补证 | 具体做法 | 能回答的问题 | 当前状态 |
|---|---|---|---|
| Daily同输入G1 | 原627字节draft经真实Daily恢复；两条实际首拖Float位序列分别进入两侧真实VM，逐步比较方向/输入及末次current物理结果，候选实际memo与raw派生精确比较 | 相同已消费调向增量下，原实现和候选结果是否一致 | [seq924/925各实际2/0/0，主控完整配对精确一致](DAILY-FIXED-INPUT-G1-R1.md)；独立配对复核通过 |
| Arrangement事务来源 | 只标记discover/publish/repair三个withTransaction入口，绑定原事务与真实context.save进入/返回/throw，保留全部原业务字段 | 多出的一次事务来自哪个入口、是否调用保存、走哪个分支 | [seq926/927各实际1/0/0及完整单侧通过](ARRANGEMENT-ORIGIN-R3.md)；主控3522业务叶比较仅8处epoch差，定位候选多一次无保存空publish；strict仍拒收，独审已复核完成 |

Daily首拖两侧分别19/16个样本、18/15次非零VM调用，无交叠begin；原始状态为六球、目标_1/topRight、velocity2、spin0、aimFree=false。不能替换成常见的两球自由模式。以UInt32还原实际增量，不从十进制重算或汇总成一次角度，不注入历史终值/解。新测试同步喂入已消费增量，明确不模拟OS触摸分段与回调间隔，不能由此排除候选调度影响或宣称手感一致。

构建分两路：Daily使用现有unit工程，两侧各跑两个新增方法，只计Debug定向G1；Arrangement沿现有Release原生工程，两侧各跑一个完整既有方法，保留15回执/20状态/3次启动/5窗口。共4个计划作业、6次方法执行；两侧Daily均已实际2/0/0，其余以本页状态表和专项报告为准。原生工程没有unit target，不将逻辑selector直接塞入旧工程冒称已接线。

任何初态复现失败、同输入逐步/末次结果位差、current解不成立、来源不能绑定原事务或保存路径未知，都原样保留并停在对应层。新增诊断计时不进入G4收益；原严格业务比较不删writeEpoch、不做offset、不加浮点容差。已通过且未变化的G1/G2、离散CPU和画面对照不因本补证全套重跑。

分配工具的独立修订另见[R1b实际r3](G4-R1B-WHOLE-TRACE-R3.md)及其后续记录，不与上述功能等价问题合并为一次“通过”。

## 12-10实际准备与提交

Daily[准备包](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-preparation/README.md)66件已由主控完整核SHA/大小/权限，全文读两侧补丁和索引/比较入口，复核6处overlay逆向、实际增量的嵌入字节及原raw helper，16项结构/拒例独立重跑通过。两侧仅VM只读入口、既有测试文件新增两方法、App/Unit Debug宏三项改变；没有解注入或清相机门控。真实memo重复消费不称冷读，33个预测存储字段完整映射，三项未展开空间载荷非空即拒收。

canonical物化源：before snapshot `a6948eae7532211af6b00d573b1e070bd1d0c7b32fdcc46ef3c3789b0ecb7b55`、manifest `c519abf908de6a77447c7d9ac83286f0ef46485df567577defb511bfccf899de`；after snapshot `33b10fcd35c1403c0065e69623b670a7c0f8a395c31c1a9bf18c83adcfb86a1a`、manifest `35934befb3a1533fa26d5f924263f11bd444fde87b98a0ecb4f9f15fd7e2f562`。原版已入队`perf-wave1-pair1-daily-fixed-input-before-20261210-r1` seq924，engine `86ff43fe…`，仅两条准确selector；原版已实际通过并收尾，候选随后入队seq925。[主控准入与源验证](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-root-review/ROOT-ADMISSION.json) · [运行合同](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-run/RUN-CONTRACT.json)。

Arrangement[准备包](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-preparation/README.md)251件及73依赖已核；主控全文读3份Swift补丁、新envelope reader、原消费者增量和组装配方。[独审](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-independent-review/REVIEW.md)145件经主控核验，无阻断；独立22＋18 Swift检查、13新prefix/80事件、33解析正拒例与严格writeEpoch反例通过。外层publish真正转发的默认save也已观察，不把空callback当保存；两个诊断prefix同锁复制不等于业务全状态原子快照。

两侧完整4921源各只改3份观察文件，原12项跨侧生产差异保持；before snapshot `cd2a127f3bb093d215be9347916caef5e97974354d78b2557cb0cc9bc5e90043`、after `9325dd2164e6e972dbf6dda06ccbe297f434f0a5b2f251b50aba2e2f0183a8b3`。物化后两侧及成对public CLI均exit0，输入是明确的完整合成15/20/3/5图，仅验证真实源门禁和工具接线，**不是App通过**。[主控准入](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-root-review/ROOT-ADMISSION.json) · [完整源CLI结果](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-root-review/FULL-SOURCE-CLI-CHECK.json)。

## 后续原生方法边界

主控全文审读[只读方法审查](../../../output/performance-wave1-20261209/native-pair1-after-targeted-method-review/REVIEW.md)并核10个源码锚点：现有打点短点/回中/相机/台呢/击球是可复用的离散消费者，但原就绪观察强制freeAim、初始草稿却为pocket，不能直接删初拖就宣称沿原方法可比。尚未准入新场景、输入重放框架或额外重跑。即使Daily同输入G1通过，也只关闭其算法一致性问题；若来源证实额外纯读事务，也不自动删除或offset绝对writeEpoch。等两项实际补证齐全后一次裁定剩余范围。
