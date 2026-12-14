# D1 / D5 原生三轮分域续验

2026-12-10最新：第三对和三轮描述性汇总、资源收尾已完成，本轮结束；D1/D5三对业务严格一致，原生耗时未呈一致改善，完整G4未关闭。简明结果见[收口报告](ROUND-CLOSEOUT-20261210.md)，完整原值/p50/p95见[指标附表](NATIVE-THREE-PAIR-METRICS.md)。下文保留执行轨迹，最新实绩在末尾。

2026-12-10，主控准入本次有限续验。第一批原方案的功能、效果和G4要求保持；[旧r10五方法整体协议](G4-NATIVE-FORMAL-R10-PLAN.md)及其首对拒收不改写。此次只为已在首对严格可比的D1训练聚合和D5球形保存补足另外两对，不能据此关闭Daily、Arrangement、完整分配、Pad旧播放问题或真机G5。

## 运行与比较边界

- 继续使用原r10两侧冻结源码、Release执行器、五个原测试方法及采集器，保留相同前序准备流程，避免删减方法后改变首次键盘状态。原/候选每侧4920文件已重新完成全量身份核验。
- 原A1/B1保留为第一对。后续B2→A2→A3→B3仍串行，一次提交一个作业；完成后回传、核验所有五方法单侧业务与资源收尾，再准入下一作业。
- 每个新作业仍要求5通过、0失败、0跳过，61回执、88状态、27计时窗、8份终态内存及8次启动。实际执行顺序以xcresult活动记录为准，不把selector参数顺序当执行保证。
- 五个方法的跨侧比较逐项执行并分别留存退出码和完整结果。D1或D5有新增拒收，或任一方法单侧失败，停止续验并诊断；不删断言、字段、失败样本或平移epoch。
- Daily/Arrangement原值及新差异照实保留，不因当前分域而忽略。未完成输入/事务等价解释的轮次不计其性能收益；新差异也不自动归因为先前原因。
- D1/D5只汇总各自三对实际窗口的CPU、主线程CPU、wall与内存原值。三样本p95仅为描述性插值，进程生存期高水位不相减为操作峰值，也不推出分配量或缓存净占用。

## 身份

沿用原 [PLAN.json](../../../output/performance-wave1-20261209/native-formal-r10/PLAN.json) 的既定job、selector及源码映射；原PLAN SHA为`c3589108d4e328c17d562e1a16b432811366a8247ed790fe8291fdfaa382430b`。它继续作为冻结执行身份，本页另行定义此次分域验收用途，不把旧全域配对状态改成通过。

原版snapshot：`e547a6a22b5bfb5a7e135945453e892a18840777ac7667aa5ca063fc60a7e23c`；候选snapshot：`440d59fc60e755d6a56db54e5f6920f174b166460b9e6322a4f5ce7e2461671f`；Release engine：`f41ce481b14d998a3892ec0192caf43582d2a6dcd8f5c569ba1ec023849a8ffe`。

## 当前状态

源码预飞已完成。B2 seq928（`perf-wave1-native-formal-after-20261210-r10-n2`）实际5通过、0失败、0跳过；原tools-r2完整单侧重放通过，61回执、88状态、8次启动、27计时窗、8份终态内存齐全。主控核对实际Release编译命令、1430份原件不变及D1目标/心得、D5保存后重开三张最终PNG。实际运行另有3条QoS及2条UIKit reparenting warning，保留在原summary，不把测试通过说成无运行警告。

B2原件见[本次结果](../../../output/performance-wave1-20261209/native-d1-d5-continuation-r1-run/B2/review/RESULT.json)。标准complete与cleanup已完成，自有临时设备已deleted且simctl无，远端build/source和未引用snapshot回收；三台受保护Booted设备不变，无活动/阻塞作业，收尾可用26,012,581,888字节。A2原版seq929也已完成并标准收尾，第二对D1/D5严格通过，详下；第三对仍待。

[B2独审](../../../output/performance-wave1-20261209/native-d1-d5-continuation-r1-run/B2-independent-review/REVIEW.md)已由主控审读并核6件清单：真实执行顺序与首对相同，五个业务CLI均通过，1595件review及37件runtime核对一致。收尾只更新了两个cleanup元数据，更新前副本与原清单匹配，其余1428件不变；独审首次全包相等断言失败及准确原因保留。5条warning与A1/B1原文和次数一致，不触发原合同拒收，也不能据此推断其开销相等。

本次使用全量上传重新建立已回收的远端快照，没有借用旧源锚。[本轮入口](NEXT-VALIDATION-R1.md)持续记录实际结果。本页不签发尚未取得的配对或收益结论。

## 第二对实际结果

A2 seq929实际5/0/0，原tools-r2单侧重放通过，1428份原件不变；主控另核9条真实Release编译命令及D1/D5三张终态原PNG。与B2同一页面内容/布局未见新增差异，观察只限这些实际终帧。

[第二对五域完整比较](../../../output/performance-wave1-20261209/native-d1-d5-continuation-r1-run/PAIR2-domains/RESULT.json)实际执行完毕：Bootstrap、D1训练聚合、D5球形均exit0；Daily在`comparison.daily[4].state.vm.duration`拒于binary64差异，Arrangement在`comparison.arrangement[0].state.writeEpoch`拒于expected24。两项拒收原值和限制完整保留，不自动套用首对的原因。D1/D5分域为`D1_D5_pair_equivalent`；第三对仍待，未产生三轮性能汇总。第二对独审已完成，详下。

A2已标准complete和preview/apply，临时设备已deleted且simctl无，远端自有build/source及未引用snapshot回收；受保护三设备不变、无活动/阻塞，收尾可用25,814,024,192字节。第三对前先串行完成已准入的缓存生命周期测试。

[第二对独审](../../../output/performance-wave1-20261209/native-d1-d5-continuation-r1-run/PAIR2-independent-review/REVIEW.md)已全文复核并核8件清单，可按原范围继续A3→B3。Daily逐标量归约6696叶中199差，全部在实际输入、duration和后续母球盘面/draft相关字段；这次力度Float32也不同（`400811a6`/`40081281`），不能复用首对“Float相同”结论。Arrangement共3291标量叶，仅首个suggestion的8个epoch差；template/source无差。本轮未开输入/事务ledger，不能断言某次OS事件或旧空publish就是原因。此计数含义与旧报告不同口径分列，不混加；两方法仍拒收。

## 第三对执行

缓存r2实际3/0/0、完整原件和28附件经主控核验并标准收尾后，A3原版按原PLAN order5入队seq932（perf-wave1-native-formal-before-20261210-r10-n3）；B3尚未提交。缓存独立实际复核在本地并行，不占用采样机。原源码/五方法/Release身份保持，实际结果待验。

A3现已实际5/0/0，完整单侧重放通过，仍为61回执、88状态、8启动、27窗及8终态。主控核9条实际Release编译命令并直接查看D1心得/目标和D5重入后的3张终态原PNG，所见内容及布局与前轮一致；3条QoS、2条UIKit警告继续保留。原件归档后已标准complete及cleanup，自有设备已deleted且simctl不存在，远端build/source及未引用snapshot回收；受保护三设备保持、无活动/阻塞，收尾可用25,369,763,840字节。B3按原PLAN order6启动上传，实际入队编号待回执；A3独立本地复核同步进行。

B3现已入队seq933（perf-wave1-native-formal-after-20261210-r10-n3），沿用原候选源码及五个selector。[A3独审](../../../output/performance-wave1-20261209/native-d1-d5-continuation-r1-run/A3-independent-review/REVIEW.md)经主控全文审读和6件清单验证：1593件review、1428件packet及原runtime身份通过；packet仅两件complete元数据更新，原副本已核，1426件执行原件保持。第三对和三轮汇总仍待B3实际结果。

## 第三对及三轮实际收口

B3 seq933实际5/0/0，原tools-r2完整单侧通过，61回执/88状态/8启动/27计时窗/8终态齐全。主控核9条实际Release命令及D1目标/心得、D5重入3张原PNG，与A3所见内容布局一致；仅限这些采样帧。3条QoS及2条UIKit warning保留。

[PAIR3](../../../output/performance-wave1-20261209/native-d1-d5-continuation-r1-run/PAIR3-domains/RESULT.json)五方法退出0/2/0/2/0，D1/D5严格等价；Daily在daily[4].state.vm.duration binary64差异拒收，Arrangement在arrangement[0].state.writeEpoch expected24拒收。未改字段或追加诊断。

[唯一一次三轮aggregate](../../../output/performance-wave1-20261209/native-d1-d5-continuation-r1-run/D1-D5-three-pair-summary/RESULT.json)exit0、D1_D5_three_pairs_described，六作业按ABBAAB，三对、7操作组和3终态完整；原值及p50/p95见附表。D5第一次保存wall中位数1834.600→2055.832ms，三轮候选均较高；第二次保存候选第三轮1817.032ms明显偏高。D5 CPU中位数下降不能抵消这些窗口时长，D1也没有一致收益；不签原生提速或整批G4。

B3标准complete/preview/apply完成，自有设备deleted且simctl无，自有build/source/未引用snapshot回收；三受保护设备不变，无活动/阻塞，可用25,189,031,936字节。A3已同样收尾。按用户最新指令，本轮到此结束，不追加第四轮、新pilot、分配采集或生产代码；旧拒收及剩余项交回待办。

[最终增量独审](../../../output/performance-wave1-20261209/native-d1-d5-continuation-r1-run/PAIR3-SUMMARY-independent-review/REVIEW.md)已完成并由主控审读：B3真实结果、PAIR3绑定及六作业/三对的60条指标来源行与388组统计相符；3件新产物身份已核。未重扫旧原件或重放CLI，正常两份cleanup元数据变化与执行原件分开核对。此项只接受分域业务与描述性统计，不签全域/G4/G5。
