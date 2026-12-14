# G4 Release r3：部分采样与材质释放失败

2026-12-09。作业`perf-wave1-release-20261209-r3`，快照`b18dac32c0f542e500085e3f7cf8f5844c8377f02919dd093860bea87cf940ad`，Release engine f41ce481…；Phone17Pro/iOS26.2（23C54），Xcode26.2。**构建通过，5方法=4通过/1失败/0跳过；整轮不验收。**

主控核对实际build.log中App和CuePhysTests的6条Swift编译命令：全部`-O`、无DEBUG、arm64、enable-testing、无coverage；完整字段与原日志SHA见`output/performance-wave1-20261209/release-r3-review/compiler-verification.json`。不是仅靠工程配置或附件自报Release。

通过：A1a、D1、D4、D5。R1b在benchmark:315的`XCTAssertNil(released)`失败，源码先完成三组循环再到该行，但**没有R1b原始样本附件**：实际export manifest只有其它四组，独立读取R1b activities的attachmentCount=0。入口`continueAfterFailure=false`，不能按默认XCTest推断继续finish，defer也不能替实际附件证明。故不把“到达末尾”记为已留存90对或补出floor。

## 生命周期诊断边界

此次已是16个显式独立SCNMaterial，不能套用早期隐式默认材质解释。旧任务末段只有candidate自然owner scope退出后的第一个材质weak检查，没有original同构对照或显式commit/flush。生产metadata仅weak owner，静态未见该直接循环，但不足以证明完整graph无保留。

只准在新r4任务副本补原/候选自然scope、显式事务与固定最多3秒有界观察，逐一检查root/16个child/geometry/material；**不detach、不清shader/uniform/metadata、不放宽最终nil**。正文90对/等价与采样保持；生命周期断言前显式附原始checkpoint和全部阶段，避免再次因中止失去证据。生产12文件不变，旧r3失败保留。

## 归档与后续

两次普通rsync传输断开，partial和日志均保留。任务专用队列副本仅为本地fetch增加2MiB/s限速及45秒无进展超时，其它SHA/receipt/complete门禁逐字不变；第三次成功，全原件校验完成。工具身份见`queue-fetch-bounded-identity.json`。完整证据在`release-r3-evidence`，只对`release-r3-review`复制件提取xcresult；本任务失败临时设备6CE0867A…已受管退役，build/source/远端快照清理完成。

四个通过方法的原始成对样本将单独按严格payload校验给partial统计；旧5/0/0验收合同不修改，R1b缺失不填零，任何组都不因此获得整体G4通过。分配/峰值、正式原生三轮和P36画面差异继续各自验证；真机G5后置。

## 已核四组热点统计：480对，整体仍未验收

独立partial分析器将真实selector、附件manifest、源码/编译命令绑定后复用冻结payload校验；4组共960行=480对，其中360业务对、120仪表floor对。主控审读脚本并独立跑10项合成拒收测试通过；这些是分析器测试，不算App测试。原5/0/0合同和分析器SHA未改，partial工具成功生成报告仍返回exit3、accepted=false。

单位为**整个profile工作循环毫秒**，不是一帧或单次调用；下列原→候选为wall p50，原始p95/CPU/mainCPU/全部逐对及AB/BA分层见[完整统计](../../../output/performance-wave1-20261209/g4-release/analysis/release-r3-partial-analysis/REPORT.md)与[口径说明](../../../output/performance-wave1-20261209/g4-release/analysis/release-r3-partial-analysis/READOUT.md)。

| 场景 | 原→候选wall p50（ms） | 当前结论 |
|---|---:|---|
| A1a同完成预测重复读240次 | 0.369959→0.007292 | 该重复派生热点明显减少；不外推FPS |
| A1a新完成预测首次读 | 0.001624→0.001750 | 首用没有同样下降；主线程两侧p50均0.002ms，需考虑微秒读数分辨率 |
| D1八卡聚合重复10轮 | 53.7077→6.71967 | 该重复聚合样本较低；不是SwiftUI整页用时 |
| D4未缓存解码12次、含identity | 1.222208→1.657917 | 新增开销需处理，不能只报缓存命中收益 |
| D4新排课事务R60/U12 | 15.506499→9.941791 | 该事务样本较低；不是OS缓存冷或页面首开 |
| D5纯校验10次T100/M150 | 7.618917→5.680792 | 与保存IO分开；没有合并或减少save |

D1首次心得场景顺序敏感：paired wall中位差AB=-17.898626ms、BA=+14.504000ms，ALL不能说明稳定收益；现有pair共享同一SwiftData对象，正在核查懒读取/冷暖条件，只作为机制线索不冒称已测根因。拟新任务协议使用业务字段/ID完全相同的独立两份夹具，保护dirty999及关联/顺序，再明确首用与预热。D4公共raw解码入口新增完整资源identity的成本另只读核查，尚未改生产。

resident/footprint仍只是端点，分配/峰值和正式三轮原生未齐；缓存/画面/数据合同仍不因此放行。

后续状态：以上保留r3报告时点。D4两个公开raw入口现已恢复基线实现；D1/R1b任务测量协议已修订，r5冻结并排队885（r4未运行），详CURRENT.md及D4-RAW-DECODE-RESTORE-INTEGRATION.json。不能将新源码修订视为r3失败或未决项已通过。
