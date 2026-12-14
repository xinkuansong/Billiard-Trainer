# PAIR1 定向诊断 r2：工程接线修订与实际续验

2026-12-10。诊断用途仅为解释 Daily 的实际输入差异与 Arrangement 的事务 epoch 差异；插桩计时不计为 G4 性能收益。原正式 PAIR1 严格拒收、r1 缺诊断的失败均保留，不能据此声称第一批验收完成。

## 当前执行

原版 `perf-wave1-pair1-diagnostic-before-20261210-r2` 已经 canonical Release 队列实际入队，sequence 920；实际构建exit0，两方法2通过/0失败/0跳过，原件已完整回传；候选seq921也已实际2/0/0，完整单侧consumer通过；严格跨侧两方法仍拒收。只选 Daily/Arrangement 原两个方法，仍要求 35 回执、54 状态、4 次启动、19 个窗口及原业务/画面后置断言。

## 本次修订

双侧各 4921 文件，仅实际使用的 `CuePhys.xcodeproj/project.pbxproj` 增加六行：App helper 四处引用及 App/UI Release 诊断宏两处。所有 Swift、资源及两侧原 12 个生产差异保持。主控 canonical verify、完整 PBX 差分与对象引用链复核通过；独审核全部文件和六次实际展开设置，App/UI 为 `G4_NATIVE_UI G4_PAIR1_DIAGNOSTIC`，扩展仍仅原 `G4_NATIVE_UI`，全 Release/-O/无 DEBUG，helper 只属 App。

原版 snapshot `5056ea4079eff150cae1c69d1fbdcc94dec342b943ab63f0558dcc1e74fb3cc9`，manifest `dc1ff7648c4c943de550a42b79c615a545e9d7f9c0079d394a07e2f22cb124e2`；候选 snapshot `0a568a40a4a49fe42bb680d3f9843ced00ba197c93a5b80ddaf413e62cc4dde6`，manifest `c6d88aa20b8e811b7d95dc1f0dc300162f25b471600db567879d04cc64a91525`。工程 SHA `f09cad0a10712242f0ba6228dea7e090ec65700d64f56e196d21c573c8d03458`。

Reader 仅新 source/snapshot/manifest、固定路径与 job 身份重绑；主控核 434 件封存文件及全部 runtime，其他提取、诊断、业务算法逐字保持，常量替回可全字节还原。作者四个完整源合成 CLI 正例与两个错源拒例符合预期，不能代替 App 实测。源码部分独审已准入构建；reader最终独审也已通过，主控完整审读报告并核30件独审封存文件。独审实际重跑Daily/Arrangement双完整源合成CLI通过，错侧/旧源均精确拒收。实际成功仍须核真实 swiftc 条件、原始诊断事件、UI 和严格业务结果。

[准备说明](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-preparation/README.md) · [最终独审](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-independent-review/REVIEW.md) · [主控运行记录](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-run/ROOT-SOURCE-REVIEW.json)

## 边界与过程记录

本轮只改隔离任务源和报告；主生产542 Swift仍等于 integrated-r11。无新画质、物理或保存行为变动，未发布或安装真机。

主控首次读取 DELIVERY 的校验脚本把数值 files 当成列表，执行即 TypeError、未校验也未写包；已按真实 entries 字段更正，434 项逐件核验及精确文件集合通过，记录在 ROOT-CONSUMER-REVIEW.json。不将本地检查器失败当作 App 失败或首次通过。

首次IPv6上传停滞在272,348,160字节，同通道查询超时，实际尚无job。已核IPv4目标主机身份、严格host key，停止本任务旧SCP/SSH通道；确认唯一partial无writer后精确删除。通过新IPv4通道同源同job重提exit0，seq920；旧提交exit1保留，不计App执行失败或两次测试。

## 原版seq920实际结果

实际build-for-testing成功，Arrangement 127.155秒、Daily 140.859秒；这是UI方法执行时长，插桩数据不纳入性能收益。严格consumer退出0：35回执、54状态、4launch、19window齐全，两个完整业务重放退出0；9条实际swiftc分别确认App/UI含诊断宏、扩展不含且全Release/-O/无DEBUG。35原始回执均有诊断、nonce与runID一致、无overflow/dropped；4终态PNG存在并绑定对应runID，本轮尚未作新的逐图视觉验收。

原件1355项canonical回执：job SHA `d0fe9afc6e92fc018e4ced1c6ce6810e58a396e13a50082aac38e3ba7ee37564`，evidence SHA `14d93bceffa61d1a7b2e4c0d015065fb7d944e7455383c7100cf1a55cfce66bf`。consumer独立克隆导出前后原packet文件内容与模式相同，主控另核canonical回执和35个原附件SHA；两个实际reader均给单侧诊断有效，非正式配对通过。

[实际结果](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-run/before-review/RESULT.json) · [主控原件验证](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-run/ROOT-BEFORE-VALIDATION.json)

事务与输入事件分析进行中。旧A1/B1差异和r1拒收继续保留；没有由本次单侧通过提前推出同输入效果相同、性能收益或原生三轮通过。

seq920已标准complete/preview/apply收尾：唯一临时设备`28EB3B0C-E8A1-48F7-8595-BA9201826312`已deleted且simctl不存在、无租约；所属build/source与无引用snapshot已回收，旧seq914/913两个源锚及三台受保护Booted设备保持。清理后可用16,817,594,368字节。原fetch metadata已先另存，原evidence/job不改。候选只用已冻结0a568a…源、同两个selector经canonical提交exit0，实际入队seq921，结果待验。

原版[实际独审](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-before-independent-review/REVIEW.md)也已完成：1356个evidence＋job文件独立核SHA/bytes/fullmode且前后不变（canonical的1355为evidence计数，两者口径不同），两方法公共CLI实际重放exit0、完整报告对象与主控一致；4组series、9条实际swiftc、35/54/4/19及四图绑定均复核。主控已全文审读并核12件独审文件。仍仅为单侧诊断有效。

## 原版实际输入与事务：已核事实

[单侧详细分析](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-analysis/BEFORE-ACTUAL-REVIEW.md)已封存；主控全文审读并核26件产物，另从最终原附件独立重算108个aimSample的Float公式位值全部相同，104个非零样本与104个同线程nudge输入的多重集一致。作者另按真实页面的cancelPowerRelease→nudge调用链做有序关联，104条全匹配；首版过严“必须紧邻”的分析与修订v2均保留，严格consumer未改。

原版自身Blue/Green重入两次名义拖动都是23样本、末translation=-12pt、相同lockedGain，但第5样本实际translation/time已经不同，后续delta和最终方向也不同。该事实证明两次收到的输入序列不相同，不能据此归因材质或优化；候选对照仍待。Daily最终2330/4096个事件，未溢出。力度135样本中134次实际赋值；首个零增量虽有一ULP换算差，原guard阻止其赋值，未被分析器掩盖。

Arrangement三启动终epoch为30/28/24；分别记录了10次withContext加5/4/2次save的直接事务。仅定位直接入口与实际版本变化，不宣称上层触发原因或实际落盘次数，不用固定offset对齐候选。所有插桩计时继续排除性能收益。

## 候选seq921与当前严格配对结果

候选实际build exit0，Arrangement 128.551秒、Daily 135.829秒，2/0/0。fetch和consumer均exit0；35回执/54状态/4launch/19window齐全，9实际swiftc符合条件，35诊断均无overflow/dropped，原件前后不变。主控另核canonical回执及原附件，单侧有效。evidence计1351件，job SHA `59128b623a9ce966096c0efd1c29d93e3cf279dd3fdbeb163d0002c26670fc47`，evidence SHA `b272634464ca964598eb93880821622fe40cf4d6f3dcba230f7b80745bedee5b`。

主控随后原样运行两个公共跨侧CLI，**均exit2，继续拒收**。Daily首拒为`comparison.daily[4].state.vm.duration`的binary64差异；Arrangement首拒为`comparison.arrangement[0].state.writeEpoch`（候选22，对照24）。完整结果与命令留在[paired目录的Daily结果](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-run/paired/testDailyInputAndClothReleaseRound.json)及[Arrangement结果](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-run/paired/testArrangementAndHistorySourceReleaseRound.json)。单侧完整重放通过并不抵消跨侧差异，也不预断其是否功能回归；输入/事务全差分析及独审继续。

候选[实际独审](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-after-independent-review/REVIEW.md)已完成：1352个evidence＋job文件、96,785,283字节前后稳定，两项单侧CLI退出0、两项严格跨侧CLI退出2，完整报告对象与主控一致。主控全文审读并核24件独审文件的SHA、字节和fullStMode；没有新增视觉或因果结论。

seq921已canonical complete/preview/apply收尾，自有临时设备`12A4608B-BC36-4698-BCA0-675947E772FD`已deleted、simctl不存在、无租约；所属build/source及无引用snapshot已回收。旧seq914/913源锚和三台受保护Booted设备保持，清理后可用16,643,923,968字节。fetch时的cleanup元数据已另存，原evidence/job未变。

## 成对全量差异与有限结论

[成对分析](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-analysis/PAIRED-ACTUAL-REVIEW.md)已封存，主控全文审读并核43件产物、12,436,797字节；独立审查进行中。按原reader的完整关系投影共核10,752个叶字段：Daily的199处差异均属于方向、力度、轨迹时长/球位及其保存结果；Arrangement suggestion的8处差异均为writeEpoch，templateOnly及source业务投影无叶差。完整值和原附件身份保留，未按首个拒收点猜测其余字段。

Daily首拖19/16个实际样本，开始门控及lockedGain相同；第3个样本translation、时间间隔、sample delta和实际Float nudge已不同，随后的VM方向也不同。此前四个已导出业务状态无叶差。此证据定位到实际消费输入先有差异，不能确定交付差异的原因或排除候选调度影响，更不能把物理duration当执行耗时。后续力度实际Double转Float的位值本轮也不同，不能套用旧PAIR1中Float相同的结论。

Arrangement suggestion本轮原版10次withContext、候选9次，save均5次；epoch首次24/22。只记录到直接入口，尚未记录其discover/publish/repair上层来源，generation相同也不能证明没有context.save。旧templateOnly的+2本轮未复现；source虽业务全叶相同，第9/10对事务的save和withContext顺序交换仍单独记录。严格两项拒收继续保留。

后续仅准备两个定向补证范围：以实际首拖Float输入经两侧真实VM重放，及定位三个withTransaction上层入口的最小事务标签。前者属于G1，不冒称原生手感或G4计时；不扩全App重放或全局调用栈框架。准备方案尚未执行，不改变旧比较规则。

成对[独立审查](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r2-paired-independent-review/REVIEW.md)现已完成，主控全文审读并核7件封存文件：独立实际重放全部10,752叶，199/8/0/0分类、70回执原事件及首差位链均一致。首差还可上溯到sample54之前的raw aimChanged53；119项输入前后不变。未发现需撤回的实质结论，仍未证明同输入结果等价，也不改变两项严格拒收。
