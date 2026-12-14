# 原生三轮正式对照：实际状态

最新解释性工作见[PAIR1诊断r2](G4-PAIR1-DIAGNOSTIC-R2.md)：两侧实际诊断和完整全叶分析已通过独审，首拖实际输入不同、排课差异只定位到共享事务入口；原严格拒收保持。[定向补证](PAIR1-TARGETED-FOLLOWUP.md)正在新任务副本准备，不属于下表正式三轮。

2026-12-10。协议与冻结身份见 [正式计划](G4-NATIVE-FORMAL-R10-PLAN.md)；本页只更新实际执行状态，不改冻结 PLAN。主生产仍是 integrated-r11 的12文件范围。

| 顺序 | 侧/轮 | 实际作业 | UI / 完整业务 | 状态 |
|---|---|---|---|---|
| 1 | 原版 A1 | seq914 | 5/0/0；五方法业务全部通过 | 单侧准入；本地完整源/原件保留，远端源锚已回收 |
| 2 | 候选 B1 | seq915 | 5/0/0；五方法单侧业务全部通过 | 首对严格比较拒收，暂停后续准入 |
| 3 | 候选 B2 | 未提交 | 未执行 | 等第一对完整比较 |
| 4 | 原版 A2 | 未提交 | 未执行 | 等B2单侧准入 |
| 5 | 原版 A3 | 未提交 | 未执行 | 等第二对完整比较 |
| 6 | 候选 B3 | 未提交 | 未执行 | 等A3单侧准入 |

## A1 已取得的证据

12-10后续收尾：原正式首对拒收后，当前补证改用新冻结源；seq913/914远端复用源锚已结束保留。主控重核两侧本地各4920文件源及原始canonical回执，按release→complete→preview→apply只回收这两个自有build/source及无引用snapshot，远端evidence与本地原件均保持。需要旧r10源时仍可从相同本地bundle重传；不将源锚回收改写为正式三轮完成。决定/回读见[收尾记录](../../../output/performance-wave1-20261209/native-formal-r10/anchor-release-20261210/DECISION.json)。

Release实际5 Passed /0 Failed /0 Skipped。五方法分别为Bootstrap、每日操作、训练聚合、排课/来源、自定义球形保存重入；合计8次夹具启动、61回执、88状态、27计时窗口、8份终态内存。动作与settling的wall/进程CPU/主线程CPU、resident/footprint、PID绝对生命周期高水位都保留；不是区间分配量或真机FPS。

首次任务导出器因带点号标签的后缀映射错误中止，旧 `A1-review` 原拒收永久保留。新tools-r2仅恢复旧r9已有的标签规则，从同一原始xcresult独立复制/13次导出，再执行未修改v3的五个完整业务CLI，全部exit0。该动作是重新分析原证据，没有重跑App。20项离线检查和3个实际metadata变异反例通过；后者均在原名称守卫拒收。

作者与x02独立导出的五个index、五份完整业务JSON及metrics逐对象全等；root复核16件工具、1589件作者review、207件验证和1802件独审清单的SHA/size/权限，独立重跑20项并按canonical make_receipt核原packet。报告、原件和只读复核入口：

- [导出修订与完整实际重放](../../../output/performance-wave1-20261209/native-formal-r10/tools-r2-validation/RESULT.md)
- [独立审查](../../../output/performance-wave1-20261209/native-formal-r10/tools-r2-independent-review/REVIEW.md)
- [root准入](../../../output/performance-wave1-20261209/native-formal-r10/tools-r2-root-review/A1-ADMISSION.json)
- [原packet](../../../output/performance-wave1-20261209/native-formal-r10/A1-packet)

原summary有5条runtime warning：3条QoS等待低优先级线程，2条_UIReparentingView加入UIHostingController的层级警告，未过滤。警告尚未归因于本批优化，须保留候选同协议观察。

root直接看过5张本轮原PNG：每日结束返回训练首页、球形重入后已保存模板、心得详情，以及QuickPath处理前/Return后。最后两张显示引导关闭、搜索词保留及底部Tab恢复；这是限定截图观察，不证明全流程视觉或候选等价。[逐图记录](../../../output/performance-wave1-20261209/native-formal-r10/A1-ROOT-VISUAL-SAMPLES.json)。其余原图均留存。

seq914临时设备已在registry标deleted且simctl确认不存在。源/build按协议hold作原版锚，seq913保持候选源锚；未宣称这两份远端源已回收。B1提交前队列无queued/running任务且可用空间约16.48GiB，直接复用已冻结候选源，未重传。下一份作业须待B1终态、完整归档、单侧业务及第一对严格比较后才准入。

## B1完成与首对拒收

seq915实际Release 5/0/0，完整单侧业务亦为61回执、88状态、27计时窗、8终态内存及8次启动，全部通过。root核1593件新review清单、canonical原packet回执；候选runtime warning仍为同样3条QoS、2条UIHostingController层级告警。临时设备DDBC169D…已deleted且simctl不存在，当前队列无queued/running；B1源/build仍hold供诊断，不计已回收。

同一未改v3对照器在Bootstrap配对通过后，于Daily `comparison.daily[4].state.vm.duration` 精确拒收。原版4.76998233795166，候选4.76910400390625；**这是轨迹总时长字段，不是执行耗时收益。** 首次进入和首次aimWheel动作前的整个VM相等，第一次真实拖动后已完成求解输入的freeAim分别为 `[0.4662206172943115,-0.8846685290336609]` 与 `[0.4662212133407593,-0.884668231010437]`；后续VM的Double力度及击球停点也不同，但两份力度转换为求解器实际Float后同为`0x40081281`，不能另称物理力度不同。root原样列出151个VM叶差异，没有浮点容差或字段剔除。输入差异已证，成因仍需沿实际手势/消费链分析，不能据此自动归为代码回归，也不能宣布物理结果等价。

[原严格拒收](../../../output/performance-wave1-20261209/native-formal-r10/PAIR1-review/RESULT.json)、[首轮原VM差异](../../../output/performance-wave1-20261209/native-formal-r10/PAIR1-ROOT-INITIAL-DIFF.json)、[B1原件](../../../output/performance-wave1-20261209/native-formal-r10/B1-packet)均保留。原PAIR1停在第二方法，其余独立诊断另记，不能补写成同一轮完整通过。按冻结协议，B2/A2/A3/B3均未提交；先诊断，不靠继续采样稀释失败。

## 独立诊断续核

[独立审查](../../../output/performance-wave1-20261209/native-formal-r10/PAIR1-independent-review/REVIEW.md)在新目录用原v3完整CLI继续核剩余三项：TrainingAggregates、Formation各exit0，Arrangement在`writeEpoch`处exit2。因此五域为3项分别通过、2项拒收；原PAIR1仍停在Daily，未重写为完整通过。root全文复核报告、实际命令结果及65件封存清单。

排课第一、第三次启动的规范化业务字段完全相同；模板第二次启动恰5处事务epoch相差2：原版`[22,22,26,26,26]`、候选`[24,24,28,28,28]`。generation均为3，writing均为false。transaction进入和退出各加1，publish才改变generation；额外一次事务不等于多保存一条业务记录。偏移在首次bootstrap观察前已存在，现有回执没有直接调用者，原因未决，不能预先减2或去掉该字段。

Daily的6条XCTest名义拖动请求相同，但未记录每个SwiftUI事件的translation/time。实际控件逐样本计算自适应增益，VM逐样本做Float旋转/归一化；名义手势一致不能证明实际输入序列逐位相同。相关输入函数、求解器、页面与测量代码双侧相同，这只排除直接公式修改，不排除时序影响。完整已导出业务共199叶差异，含151个VM字段和48个母球持久化坐标/boardBits，均保留。

默认关闭的任务诊断已形成独立准备包：被动记录实际输入样本及原事务caller/epoch。主控核56文件/17依赖、双侧14 overlay逐字逆向恢复；作者在新目录重编译运行22项离线检查通过，明确这是作者自复核。另一个同模型角色完成[独立源码审查](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-independent-review/REVIEW.md)：未发现新增业务求解或反向锁获取，但现Python消费器漏验snapshotContainer类型/绑定及同步事务的address/thread，4个纯反例被接受，不能把其exit0称完整身份验收。主控核37件自复核、4件独审产物，正在新版本仅加强消费校验，不改封存包或旧v3。当前尚未构建或执行该诊断App，也未批准以重放输入替换原手势计时协议。两侧单侧通过、第一对严格比较未通过；三轮、完整分配和首轮G4均未通过。真机按用户决定后置。

消费器r2已完成55项离线及5个真实CLI正反例，主控核28件产物，补入了上述检查并将合法未见token明确标为unbound。随后[独审12项](../../../output/performance-wave1-20261209/native-pair1-input-epoch-validator-r2-independent-review/REVIEW.md)发现同址生命周期A→B→旧A复活仍会接受；这是假设输入揭示的工具漏验，不是实际App错误。主控核4件独审产物；r2保留，新的r3将补地址所有者退役及相邻回执累计事件前缀检查。当前不能把单份检查通过外推完整会话，也未因此继续原生正式三轮。

续记：r3已实际补地址owner/retired守卫和`validate_series`，原55项与新增24项均达预期；独立13项挑战通过，包括同址旧token复活拒收、合法异址复用、累计前缀不截断/改写及身份/容量/stride不漂移。主控全文读增量与说明，核34件新包、4件独审。[r3独审](../../../output/performance-wave1-20261209/native-pair1-input-epoch-validator-r3-independent-review/REVIEW.md)仅通过诊断工具准备：snapshot绑定仍是历史关联，系列检查只针对提供的回执，不替代外层回执完整性、原生执行或跨侧同输入证明。尚未新建或运行诊断App。

资源续记：B1远端复验依赖已结束，canonical complete重新互证全部回传原件后，精确回收该job的build/source；原job、worker日志、evidence及本地原始包保留，失败配对状态不变。实查B1目录已无build/source，A1与seq913两源锚仍在；[收尾回执](../../../output/performance-wave1-20261209/native-formal-r10/B1-close/readback.stdout)。原fetch收尾元数据在更新前另存，不修改测试原件。
