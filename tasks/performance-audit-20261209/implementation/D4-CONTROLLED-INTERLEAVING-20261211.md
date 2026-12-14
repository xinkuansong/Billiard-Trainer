# D4 排课读取竞争：确定性机制验证

2026-12-11，用户在保存分段诊断交付后要求继续。**本轮结果：seq936 构建通过，但两个测试均未执行，按零执行拒收。** 原因是主控选择的冻结 UI 工程没有 CuePhysTests target 及 scheme 接线。没有新的机制、业务等价或性能结论，生产源码未改；本轮不重跑。实际结果与收尾见下文，原计划断言保留。

## 问题与边界

已有[来源 r3](ARRANGEMENT-ORIGIN-R3.md)观察到候选多一次不保存的空 publish，对应建议页八处 epoch 差，严格比较仍拒收。[控制流分析](../../../output/performance-wave1-20261209/arrangement-empty-publish-controlflow-r1/REPORT.md)提出：discover 的游标已落盘后，外部保存即使不改变 generation，也可能让 readStamp 前后 epoch 不同，使整个 step 重试、跳过一次空 publish。旧运行未记录读取时刻和 stale 分支，不能凭顺序相容认定原因。

本轮只验证这个机制及现有空 publish 的事务边界。TrainingReadStore、TrainingReadCommit、TrainingWriteAdmission 三份完整文件在冻结原版、候选和本轮工作区逐字相同；因此只执行一份隔离候选，省去重复运行同一控制流。没有原生跨侧等价或耗时收益结论，也不能关闭旧 strict 拒收。

## 冻结范围与断言（计划，未执行）

- 使用 `V78DiskReadStoreTests` 的真实 SQLite 容器，隔离源基于既有 r10 候选。只改副本中的 Store 和原测试文件；测试同步点、128 条有界事件记录都限定本轮 container，未启用的其它容器不受控制。
- `testDiscoveryCursorSurvivesEpochOnlySaveBeforeEmptyPublish`：在一个方法内创建两个独立库，分别把一次真实 favorite 保存固定到首次 pending 读取的 readStamp 之前／两个 readStamp 之间。writer 在独立 utility 队列创建并使用自己的 ModelContext，最多等待 2 秒；完成/异常及收尾分别检查。
- 断言真实 cursor 三次保存及 stage 0→1→2→3、writer 新 context 读到已保存 stage1、generation 不变而 epoch +2、重叠时真实 stale 分支及新 session、最终 readiness、源数据及其它 owner、未保存 999／磁盘 7。预期两种交错空 publish 为 3／2，最终 epoch 为 14／12，保持原值不作平移。
- `testEmptyPublishPreservesAdmissionAndEpochWithoutPersist`：真实 public publish([]) 返回 0、persist 回调不执行、epoch +2、generation 不变；取消 lease 后必须拒绝且不增加 epoch，原记录和未保存草稿不变。
- 保留原 guard、重试次数、退让时间、保存表达式与事务顺序。测试主动制造交错，所有计时排除性能收益。新测试不能代替每日手势、Pad 来源播放、完整分配/峰值或真机体验。

## 证据与停止条件

[准备清单](../../../output/performance-wave1-20261209/d4-controlled-interleaving-20261211/PREPARATION.json)记录两处副本差分、三个共用文件 SHA、快照和真实 Swift parse 结果；parse 不代表编译或执行通过。使用既有 Release 队列引擎、iPhone 17 Pro/iOS26.2，两个明确方法选择器。远端预检：Xcode26.2，无活动作业，24,848,011,264 字节可用；三台原 Booted 设备保留，新作业通过管理器取临时设备。

任一控制点未触发/多触发、writer 超时未结束、原 guard 未执行、附件溢出、断言或构建失败均如实保留，不延长窗口、删字段、换预期或随机重跑。本轮完成一次实际读取和必要检查后收尾，不追加独审重放或分配采集。

## 实际结果与失败归属

[实际结果](../../../output/performance-wave1-20261209/d4-controlled-interleaving-20261211/review/RESULT.json)绑定快照 `1037b3c0…eacfdb`、原 Release 引擎 `f41ce481…` 及 seq936。

| 项目 | 实际结果 |
|---|---|
| build-for-testing | exit0，398.504秒；这是所选 UI 工程构建成功，不是新增单元测试编译成功 |
| test-without-building | xcodebuild exit70；提示 CuePhysTests 不属于当前 test plan/scheme；Makefile exit2，作业 failed |
| xcresult | total/passed/failed/skipped 均为0，result=unknown；0方法、0诊断附件，不记“0失败通过” |
| 工程回读 | PBXNativeTarget 仅 App、LiveActivityExtension、UITests；scheme TestableReference 只有 UITests。不是单纯 selector 拼写错误 |
| 新测试与控制点 | Swift parse 已过；测试 target 的类型检查、两个方法及其期望值均未实证。相关机制仍只是源码假设 |

主控误把“存在 Swift 源文件、选择器可提交、App 构建成功”当成了测试 target 已接入的充分条件。失败是本次测试准备错误，**不是生产回归证据**。已复用原始 tests.log、build.command.json 与同一 xcresult 的实际 summary/export 判定，没有启动第二作业。

结果读取脚本首次还假定 `test-details.json` 必然存在；本次 runner 早期拒绝并未生成它，因而 FileNotFoundError 另存 `read.log`。随后直接读取已导出的真实 summary 和空附件 manifest，并回读冻结工程生成上表；没有伪造缺失详情、改写原件或反复重放。自动启动原图已查看，只证明队列安装后的首页画面，不能证明单元测试或页面验收。

三个共用源文件逐字相同的静态事实仍成立，但不替代运行。即使未来两方法通过，其路径也没有执行 D4 的排课解析复用本体，不能算 D4 新的优化收益或跨侧原生等价证明。

## 收尾与最小后续

证据已回传并通过队列原件校验。本轮自有设备 `7AADB4E1-29AF-4DE6-A475-706C0AEF833E` 在失败后 Shutdown、无租约；通过生命周期入口显式退役及限定该 UDID 的预览/回收，实际 deleted。标准 complete exit0，已回收本作业远端 build/source 及无引用快照；[最终状态](../../../output/performance-wave1-20261209/d4-controlled-interleaving-20261211/CLOSEOUT.json)核无活动/阻塞作业、自有设备不再存在、三台原受保护 Booted 设备不变，远端可用24,749,109,248字节。SSH控制连接已关闭，原测试状态始终为 failed。正常cleanup元数据与原测试证据分别记账，没有因此重放旧证据。

报告关联文件存在性及本轮文档空白检查通过，`verify-doc-size`通过；这些只验证报告维护，不改变零测试执行的结论。

后续若继续本项，唯一必要修正是另版接入真实 CuePhysTests target、测试类及其继承依赖，并核生成工程 sources、scheme TestAction 与两个选择器相互匹配，再执行原两方法。不要只在 scheme 添加一个不存在的 target 引用；也不能宣称本轮未编译的测试已可运行。读取器应先处理启动前拒绝/零执行，缺可选详情不再遮盖原始失败。两项修正本轮仅记录，未重建、未重跑。

原排课严格拒收、每日真实手势不可比、Pad旧来源播放、完整分配/峰值和后置真机均保持待办。已有计算、固定输入、画面对照、生命周期及三轮 D1/D5 等价证据直接引用，本次不触发其重验。第一批仍未整体验收；没有新增生产优化、没有安装到真机。
