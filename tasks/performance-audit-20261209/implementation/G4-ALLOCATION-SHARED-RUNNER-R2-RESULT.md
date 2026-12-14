# G4 allocation shared runner r2：实际 XCTest 结果

2026-12-10，Test Engineer。仅查询 seq906、canonical fetch/complete 与本地只读审阅；未修改生产、任务源、coordinator 或 CURRENT，未启动新作业/录制/设备操作。

**实际通过：Release 完整构建 exit 0；5 个薄 XCTest wrapper 全部 Passed，0 Failed / 0 Skipped；7 个实际 JSON 附件齐全；600 对 / 1200 行与 1200 条 helper phase binding 完整；R1b 两支合计 98 个弱槽自然释放。** 这证明共享 runner 在真实 XCTest 宿主中可编译并通过原业务断言。它不证明 pure-launch/coordinator 已运行，也未采集 allocationCount/bytes、Instruments signpost 表或 native 绝对峰值；G4 尚未全验收。

## 1. 原始身份与实际构建

- 作业：`perf-wave1-allocation-shared-runner-20261209-r2`，seq906，队列 succeeded / exit0。实际测试日志为 2026-12-09 22:51:04–22:51:24；本报告是次日取证，不重写执行日期。
- source snapshot：`c889317ba284887914baf0b109b0b42093e2df87903eb4edfc869c20fffc3885`；engine：`f41ce481b14d998a3892ec0192caf43582d2a6dcd8f5c569ba1ec023849a8ffe`。回传 `snapshot-manifest.json` 与本地 r2 的完整 queue manifest 结构相等。
- 设备：iPhone 17 Pro **模拟器**，iOS 26.2 / 23C54、arm64；UDID `B993FDD6-D14A-4CEF-947E-1B30FCC43BF6`。不是用户 iPad/iPhone 真机，也不代表 iOS17 实际运行。
- `build.command.json` 为 Release / build-for-testing，实际 exit0，396.142 s。原日志中12条 SwiftDriver/Compilation/Requirements 的 swiftc 记录均为 `-O`、`arm64-apple-ios17.0-simulator`、SDK iPhoneSimulator26.2，无 DEBUG/coverage 参数；这12条是4模块的驱动记录，不是12个独立源文件编译。
- C sink 仅出现一次实际 `CompileC`，属 CuePhys App target；shared runner 与 wrapper 的实际编译、App/extension 校验与测试链接随本轮完整 build 成功。源/生成工程中的 extension prefix 问题已在新 r2 修正，原 r1 原件保留。
- 再核12生产文件、baseline adapter、runner/checks/phases/launch、wrapper、C sink/header SHA 与实际 snapshot 一致；12生产文件与 adapter 仍等于冻结 r5，未借任务抽取修改产品。

构建日志有9条 warning；其中新增 runner:566 的 warning 是 `try G4Fail(...); return` 中不可达的尾部 return：G4Fail 在 checks:50 明确 `throws -> Never`，缺失 entry 仍会抛错，未吞断言。其余包括现有并发隔离/Sendable 和 AppIntents metadata 提示。本轮不为消 warning 改冻结源。tests.log 无 `warning:` / `error:` 行；这不等同全 App 运行时无问题。

## 2. 五个真实方法及附件

原生 test-summary、test-details、tests.log 与本地 xcresult **副本**重新导出的结果相符。

| 方法 | 时长（秒） | 结果 |
|---|---:|---|
| `testA1aRawMemoReleasePairs()` | 0.048092 | Passed |
| `testD1BodyLocalAggregatesReleasePairs()` | 12.863404 | Passed |
| `testD4BundleAndArrangementReleasePairs()` | 3.288671 | Passed |
| `testD5ValidationAndIOReleasePairs()` | 1.772775 | Passed |
| `testR1bMaterialWriterReleasePairs()` | 1.326505 | Passed |

五方法合计约19.299 s。导出 manifest 精确关联五方法/同UDID，7附件均非failure附件：五组正文、R1b 180行 pre-lifetime checkpoint、R1b natural-lifetimes。按实际 `exportedFileName` 读取，全部文件路径、SHA、bytes 保存在分析 `RESULT.json`。

| 组 | 业务 profile | 含 floor 的对数 | 原始行 / helper phase binding |
|---|---:|---:|---:|
| A1a | 2 | 90 | 180 / 180 |
| R1b | 3 | 120 | 240 / 240 |
| D1 | 4 | 150 | 300 / 300 |
| D4 | 3 | 120 | 240 / 240 |
| D5 | 3 | 120 | 240 / 240 |
| 合计 | 15 | 600 | 1200 / 1200 |

逐行与已审冻结 r5 work identities 核对 profile/variant/order/pair/iterations，保留原实际执行顺序；每个 profile 恰30对，AB15/BA15，A/B各30行。业务450对、仪表150对；floor未扣除，也没删除异常或首次值。所有行 mainThreadVerified=true，原始计时有限且非负、内存字段类型与原合同一致。

每组 phase ID 从1连续到本组行数，完整身份相等、全部state=2；`runner.run()` 完成后真实执行 verifyComplete，无deferred failure。**这些是实际 helper 的完成记录，不是导出的 Instruments Begin/End 时间线**，不能据它们声称 recorder/分配事件已对齐。

R1b checkpoint 的180行与正文前180业务行逐字段、逐顺序相等；它是保全副本，不重复计为额外90对。D1首次独立图、对称预热、全部关系/字段/顺序和dirty999/unsaved断言保留并在此方法通过；源码514先建立未保存值，551–552及577–578仍强校验。D4普通raw恢复后的冻结版本、D5文件/校验语义仍通过原同runner判据。

## 3. R1b 自然释放

原/候选每支1 root +16 child node +16 geometry +16独立显式 material，共49槽，两支98槽。所有32材质初始uniform为nil，真实各调用writer一次；读取的16组三分量Float位值每支均为 `[1023583592,1049124803,1055692122]`。

| 阶段 | 自生命周期观察起累计 ms | 候选 root/node/geometry/material | 原 control root/node/geometry/material |
|---|---:|---|---|
| candidate-inside-owner-scope | 0.398 | 1/16/16/16 | 0/0/0/0，尚未创建 |
| after-candidate-committed-scope | 46.655 | 0/0/0/0 | 0/0/0/0，尚未创建 |
| original-inside-owner-scope | 47.228 | 0/0/0/0 | 1/16/16/16 |
| after-both-committed-scopes | 54.213 | 0/0/0/0 | 0/0/0/0 |
| after-flush | 54.263 | 0/0/0/0 | 0/0/0/0 |
| after-bounded-drain | 54.272 | 0/0/0/0 | 0/0/0/0 |

`polls=0`，没有执行等待轮；3s/20ms只是原有上限与请求周期。没有detach、移除child或清metadata。附件在最终强nil断言之前写出，status仍是observed-before-assertions，联合确切R1b方法Passed才能确认最终强断言通过。以上累计阶段时间不是准确析构耗时，不拿来比较两支释放效率。

## 4. 原件、工具校验与收尾

canonical `queue_fetch_scp.py fetch --complete --defer-cleanup` 已完成：acknowledged=true/complete=true；远端cleanup交主控，本轮未直接回收远端目录。原件目录90文件，其中远端evidence SHA清单84项全部匹配。tests.xcresult原有52文件，以既有queue.copy_file建立独立inode副本，全部xcresulttool操作仅指向副本。导出后原90文件的SHA、size、mode完整相等；`ORIGINAL-BEFORE.json` / `ORIGINAL-AFTER.json`可复核。

本地导出summary比远端多一个空数组 `runtimeWarnings: []`，其余字段与全部details完全相等。初次离线严格比较因此失败，记录保留；修订仅显式允许这一个缺失→空数组差异，有warning或其他差异仍拒绝。另一个初次离线检查误期待swift-frontend文本，实际日志是swiftc driver包装；修正为实际三种前缀并保持所有编译条件断言。两个工具检查失败及理由在 `FIRST-REVIEW-FAILURE.txt`，不算App测试失败，也未更改源/原件。

归档 `lease-after.json` 显示该唯一临时UDID已被原生命周期流程标为deleted，lifecycle命令exit0；此处只引用本轮证据，未额外操作或查询模拟器。当前远端源/build清理是否完成由主控记录。独立xcresult副本暂留供主控审阅，属于可由已核原件重建的本地工作物；原件、附件、冻结源身份和本报告长期保留。

## 5. 已关闭与仍未证明

已关闭的是：真实完整Release构建、C sink进入App、五薄wrapper调用同一个共享runner，以及保留原业务结果/关系/dirty值/自然释放/600对工作量的新协议通过。

仍未证明：pure-launch ready/started/go/finished/PID、五组coordinator进程/trace收尾、实际signpost导出、每phase真实allocationCount/bytes、native绝对高水位/缓存边界、App实际页面/真机FPS与温升。seq896已知513地址匹配与一般List缺30条/5248B的限制仍保持，不能用这次XCTest绿灯覆盖。当前带signpost的新协议timings不与旧r5混样，也不据方法时长推断正式App加速。

复核入口：

- 原件：`output/performance-wave1-20261209/allocation-shared-runner-r2-evidence/`。
- 七附件：`output/performance-wave1-20261209/allocation-shared-runner-r2-attachments/manifest.json`。
- 可重复离线检查：`output/performance-wave1-20261209/allocation-shared-runner-r2-analysis/review_actual.py`，实际exit0；`RESULT.json`记录全部数量、原始阶段与文件身份，`ACTUAL-COMPILE.json`记录真实构建行号。
- 后续coordinator仍仅候选准备，不在906源码包内；本报告不授权集成或录制。
