# 训练安排事务来源补证 r3

2026-12-10。原版seq926与候选seq927各实际1通过/0失败/0跳过，完整单侧来源与业务门禁通过。主控按原语义逐项比较3522个已导出业务叶字段，8处差异全为建议页writeEpoch；原strict仍exit2拒收。来源分析与候选独审均已复核完成。生产保持第一批已批准的12文件，任务观察均在隔离副本。

## 要回答的问题

原正式PAIR1的安排页严格比较失败于事务epoch；诊断r2进一步观察到建议页原版10次withContext、候选9次，save均5次，初始epoch24/22、末30/28，generation相同。模板旧差异在r2未重现，历史来源页又有真实事务顺序差。已有记录只有直接caller，不足以解释上层来源，也不能仅因save总数相同就认为全部业务一致。

本轮绑定`discover`、`publish`、`repairLegacyCognitiveBatch`三个真实入口、分支、当前事务/容器/线程/上下文和真正`context.save()`的进入、返回或抛错；外层publish默认persist显式转发也在观察范围。业务状态先独立采样，原始事件前缀和新增origin前缀随后同锁复制，snapshotContainer再另查；不能声称整个回执是原子快照。无数据遍历/新保存/业务调度，诊断本身有锁和编码成本，全部计时排除G4收益。

## 冻结执行范围

每侧只跑原完整`testArrangementAndHistorySourceReleaseRound`，保留真实页面操作与原后置断言；预期各1方法、15回执、20状态、3次独立启动、5个窗口及3个finish。原Release引擎`f41ce481…`，iPhone 17 Pro/iOS26.2，源各4921文件、仅3个任务观察文件变更。

| 源角色 | snapshot | 实际状态 |
|---|---|---|
| 原版 | `cd2a127f3bb093d215be9347916caef5e97974354d78b2557cb0cc9bc5e90043` | seq926实际1/0/0，完整单侧门禁通过 |
| 候选 | `9325dd2164e6e972dbf6dda06ccbe297f434f0a5b2f251b50aba2e2f0183a8b3` | seq927实际1/0/0，完整单侧通过；跨侧strict拒收保留 |

[运行合同](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-run/RUN-CONTRACT.json) · [准备与观察边界](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-preparation/README.md) · [独立审查](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-independent-review/REVIEW.md) · [主控准入](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-root-review/ROOT-ADMISSION.json)。准备报告的“未物化”是交付时状态，后续主控已物化两侧并核完整源CLI；合成图接线成功不计App通过。

## 判定边界

严格保留全部业务值、关系、日期、dirty/committed状态、绝对writeEpoch和generation，不能减offset或删不同字段。来源ledger必须完整绑定原事务，未知/容量溢出/截断/前缀改写全部拒收；空persist回调正常返回不算实际save。若观察到多出纯读事务，只能解释该次真实执行差，不自动关闭旧PAIR1，也不能借此追认旧模板差异或证明无额外锁/缓存成本。

原件通过canonical完整归档；xcresult仅在独立副本导出，每侧完整严格业务重放和跨侧比较后再作结论。自有作业通过标准收尾，保护其他设备和旧证据。下一步只执行已准入的一对来源补证，不自动安排新离散场景或重复旧不确定拖动。

## 原版实际结果

Release构建exit0，398.33秒；真实完整方法1/0/0，15回执/20状态/3launch/5窗口及3个finish完整。9条实际swiftc记录确认App/UI诊断宏与Release -O、extension作用域正确。1301项canonical evidence：job SHA `7c607e2eeb1a162f1009bbf10f82d6f654074d80b92b0f05915cce62b6155115`、evidence SHA `d165360b04b2c6bc93855bb547ce25149df860264437639ec1795fbd51cacdd0`。原件导出前后完整SHA/大小/full mode不变，xcresult在独立副本导出。

[主控实际单侧结果](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-run/before/review/RESULT.json)通过，完整严格consumer exit0；8个建议页状态、5个模板状态、7个来源状态保留。三次独立launch的完整origin前缀分别44/47/47条，未溢出、未丢失、未绑定失败。每个launch在所选三入口范围内实际观察到3次context.save正常返回；这不是全App总保存次数，scope外原base save记录仍保留。来源分析按累计prefix去重，不累加重复快照；跨侧解释待候选。

原版canonical complete后标准preview/apply回收自有远端build/source与未引用snapshot，根cleanup原副本先保存，本地全源/原件留存。候选以同一完整方法和原业务strict合同执行，不调整epoch或其它断言。

原版[实际独审](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-before-independent-review/REVIEW.md)已由主控全文审读，29件产物及86个输入pin逐SHA/大小/权限复核；独立完整business JSON与主控全对象一致。[主控复核](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-run/before/ROOT-INDEPENDENT-REVIEW.json)。29个origin均完成，15份边界无open scope；每launch前三次discover推进stage并实际保存，第四次complete早退；publish分别3/4/4次全为空，repair每launch两次全为0行。非空publish/repair保存分支本轮没有实际覆盖，不以离线检查冒充。原xcresult另有一条User-interactive等待Default QoS的runtime warning，原文保留，未据此归因性能改动或量化影响。

候选提交前已确认原自有设备deleted、无lease、simctl不存在；远端17,950,924,800字节可用，无活动/阻塞作业，三台受保护Booted设备不变。候选seq927使用同一engine、完整selector与after snapshot，实际结果待验。

[原版逐事务分析](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-analysis/BEFORE-REPORT.md)六件产物及25输入由主控核验。三个bootstrap epoch分别22/24/24，generation为3/3/4；每个origin精确绑定原txn和begin/end epoch，来源外11个直接save事务仍保留。报告已按实际emit/snapshot调用顺序明确非原子采样边界；不将保存数或首个回执前的调用扩展为因果结论。

## 候选实际与严格配对

候选Release构建exit0，398.49秒；完整UI方法1/0/0，15/20/3/5及3finish通过，9条实际swiftc守卫通过。1295项canonical evidence：job SHA `b4d03fcdc4a91f4b2c38530b761fd294b4c795dd8c11ad8606e0405f194dd211`、evidence SHA `5cc3f9612527686339e0e2a780e816abff39888322594701e748e2e7771e4428`。原件前后清单不变，单侧严格consumer exit0。[候选主控结果](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-run/after/review/RESULT.json)。

原[严格成对CLI](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-run/PAIRED-RESULT.json)实际exit2：`business_mismatch / comparison.arrangement[0].state.writeEpoch`，首状态原版22、候选24，generation均3。`expected 24`只是原比较函数报错语序，不能用它替代两边原值。

主控另由同一冻结consumer完整验证两侧，再独立递归比较所有normalized业务值，使用原身份/日期语义映射，不改数组顺序或epoch：

| launch | 完整业务叶字段 | 实际差异 |
|---|---:|---|
| 建议排课 | 1815 | 8个状态writeEpoch分别22/24、26/28、28/30，全部候选+2 |
| 模板排课 | 699 | 0 |
| 历史来源 | 1008 | 0 |

[主控完整差异](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-run/ROOT-ALL-BUSINESS-DIFFERENCES.json)保留全部8项原值；总3522个已导出业务叶字段。此处“其余相同”受已有导出范围及严格关系映射约束，不是全App所有未观测状态均相同。

本轮建议页候选多一次`publishInput(count=0)`，正常返回，无persistCallback/contextSave；原版该类调用3次、候选4次。两侧该launch实际标注的discover保存均3次，来源外直接save事务均5次。第一个来源/直接caller差在本进程txn4：原版是直接save，候选是空publish；还存在后续真实交错顺序差。可以把本轮+2对应到多的一次无持久化保存事务，不能解释为什么这次被调度、证明没有锁/失效成本，或追认旧template差。原业务/数据没有因删掉epoch而“通过”，原strict拒收保持。

候选也已canonical complete及标准preview/apply回收自有远端build/source和未引用snapshot，原件/全源留在本地。最终远端无活动/阻塞作业，自有设备deleted/无lease/simctl不存在，三台受保护Booted不变；实读可用26,246,840,320字节。较早R1b r4仍按进程引用保护，不在本次回收声明中。主生产542份Swift的SHA/执行位与integrated-r11再次全等。

## 最终复核与后续边界

[候选/成对独审](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-paired-independent-review/REVIEW.md)43件及106输入经主控核SHA/大小/权限，候选完整business与root全对象相同，strict拒收JSON逐字相同。独审的采样先后措辞以单独[勘误](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-paired-independent-review/SAMPLING-ORDER-ERRATA.md)为准：state先、双ring随后、snapshotContainer另查，旧43件不改、非原子结论不变。

[完整成对来源分析](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-analysis/PAIRED-REPORT.md)28件及80输入经主控核验；3522叶/8差的全部路径、类型和两侧原值与主控独立递归完全一致。[主控分析复核](../../../output/performance-wave1-20261209/native-pair1-arrangement-origin-r3-run/ROOT-PAIRED-ANALYSIS-REVIEW.json)。两个本地分析辅助失败（内存int键与JSON字符串键误比、脚本准备未生成）按原记录保留；最终使用既有CLI同一JSON序列化边界，未改冻结reader或App，也未重跑App。

本轮定向来源补证已执行并记录完成，**原strict配对仍拒收**。新增证据只解释本轮额外事务的类别。`step`从discover到publish之间还有pending/sourceIdentifiers/capture/build、取消/错误及lease/admission边界，当前没有它们的逐step身份/终止记录，不能给“为什么少/多一次publish”下根因结论，也不立即把空guard移出事务来求通过。

后续先据实际证据明确原生可比协议及必要的最小观察，保持原拒收、原产品行为和既有30对/3轮要求；不继续重复名义相同拖动或自动扩充插桩矩阵。资源代价按[范围裁定与账本](G4-RESOURCE-NEXT-DECISION.md)逐项补，Pad旧来源播放问题及后置真机另保留；本轮补证完成不等于首批整体验收。
