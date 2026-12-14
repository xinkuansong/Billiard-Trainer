# D4 Bundle 内容复用实施交接

> 当前状态：已集成；两个公开raw函数恢复原实现后，最终r11的22个逻辑/公开读取方法在iPad mini6/iOS17实际全部通过。Pad历史来源实际播放、完整原生G4与分配仍待完成。下方首段保留最初交接时点，后续实际结果见文末。

2026-12-09；状态：**生产/回归源码已实现，尚未构建或运行测试，等待主控集中验证**。沿用当前会话模型。工作树 `/Users/song/.codex/worktrees/cuephys-performance-audit-20261209/d05`；未改主树生产/测试、工程配置、资源、数据库或网络服务。

前置 B00 已核主树 `output/performance-wave1-20261209/b00-r1-evidence/evidence/build.command.json` exit_code=0、test-summary.json 6 passed / 0 failed / 0 skipped。这只证明 B00；不替代 D4。

## 实际改动

1. 5 个既有生产文件。保留 raw decode 公共入口，把资源定位/实际解码分开；资源身份包括标准化 Bundle/资源 URL、bundle identifier/build version、内容版本、decoder version、资源类型和 ID。每次排课只缓存本操作成功的 DrillContent，结束释放；最多本次 U 个唯一内容。失败不缓存，没有全局内容缓存、actor/异步、schema 或 OTA 改造。
2. 官方课、模板、动作库入口仍先按原次数/顺序判权限，之后才 requiredToday 与写入；同一内容用于要求判断和 snapshot，剂量/球形解析仍逐引用执行。ProContentAccess.live 的 decision 继续实时调用；显式 custom drillRequirement 保留，连从 .live 复制后修改 requirement 也会撤销 Bundle 接线标记。markStarted/carryForward 的原授权保持。
3. 历史页 loadSession 同步预解析 Bundle 来源，body/点击使用同一当前来源 bool；key 包含 owner/session/sourceKind/parent/source/lesson 和资源身份。模板每次仍走原 owner+ID fetchCount，冻结文案与导航顺序不动；只保留一条成功解码形成的事实，不保留整份内容。坏读不 negative-cache。没有新增 loading/权限门槛。
4. 真实 read/decode 边界有 DEBUG-only 计数：每个测试自己的 namespace，不重置全局 Profiler；ms:0 只读取 callCount，单位是次数。Release 不记录。局部 DEBUG bypass 只作同入口无 memo 对照，不是产品开关。

## 回归与证据边界

在既有 `V54ScheduleDomainTests.swift` 追加独立 BundleContentReuseTests，6 个方法；没有新增工程文件。覆盖实际官方排课 R=60/U=12、下一事务重新冷读、模板不同 dose/排序、动作库、全部冻结 payload 和持久业务字段、dirty/失败不写、实时 .live.decision、改写 .live.drillRequirement、坏 JSON→修复后重试、完整来源身份/版本、当前 owner 模板查询。全字段比较器另注入错误角色与嵌套 premium 值，必须识别不等；已有权益/旧计划格式/UI selector 继续使用。

测试及预期数量见 [D4-TESTS.json](D4-TESTS.json)：20 个逻辑方法（6 新增+14 既有），另 2 个 UI 方法；当前 executed=0。目标 120→12 等数字是待执行断言，不是实测。对照关闭 memo 仍走当前 service、同一真实 decoder 与探针；**不是原二进制对照**，原/候选运行效果仍待主控冻结比较。

计数只覆盖本批授权/snapshot/来源的 drill/plan JSON，不包含 formationOptions/DrillTryoutBoardStore 与历史 categoryMapping。新的资源身份构造（URL/Info 字典）及每次 Bundle 定位有额外工作，raw decoder 其它消费者也会建立该身份；没有把新增开销从收益中删掉。G4 要测这些开销、同步冷读、峰值/常驻内存，不能从 decode 次数推毫秒或 FPS。

本地只做源码复核与 `git diff --check`（通过）；未自行 build、设备、模拟器、数据库/网络验证。测试会使用 in-memory 容器及自建临时 Bundle，后者 defer 删除；宿主的身份偏好/通知/App 启动服务仍需沿 B00 隔离合同。真机/温升后置。

## 冻结文件 SHA-256

| path | sha256 |
|---|---|
| `CuePhys/Data/Services/DrillContentService.swift` | `b960dc224df57afa943ad390921a26caa4b4369bc4d2bc98d5e8bf4de3d3ffd4` |
| `CuePhys/Data/Services/PlanContentService.swift` | `7d9797e5a3da49a0bbc2d943fa9f78d4c35ef55f0a7743effedc3da13de3974c` |
| `CuePhys/Data/Services/DrillTrainingPlanService.swift` | `f86a246c56495327b4d4b53acbcd8c88fa2e715cfb682ce23a4ac571bcabb330` |
| `CuePhys/Data/Services/TodayTrainingScheduleService.swift` | `ed3a33fcf295811e4b845bda9455c045e40a3ac580e948af56c4d24bfbf4d084` |
| `CuePhys/Features/History/Views/TrainingDetailView.swift` | `314de6889d5f7720fb9750f78fcfb97a5910a85be0a1ef5719fdbab141e0d65c` |
| `CuePhysTests/V54ScheduleDomainTests.swift` | `f9811a21653cfe8e7e2be0761de757183c4692be1e3cee2f4f736b07c0b97ac8` |

拒收条件：越权/旧允许状态、缺失当免费、旧内容跨身份命中、冻结字段或顺序差异、模板删除不刷新、任何保存/导航行为变化。按 D4 机制回退，不清数据。D4 源码本轮停止写入，交主控审读；D5 将另写其单文件和独立报告。

## 中央r2夹具失败与修订

中央运行新testHistoryMemoIncludesFullSourceIdentityAndContentVersion在切到drill_c002时失败：当前Bundle没有该资源，正确返回false且不做decode，导致5/6与7/8计数差异。主控实际rg核查只存在c001/c003/c004/c005/c009；仅把此‘不同但存在’的资源改为c003并增加资源存在性前置断言，计数6/8与全部身份失效断言保持。生产Resolver未改。原r2失败留存；新测试需单独冻结重跑，不能把修订当通过。

## 集成r2实测更新

20逻辑方法中18通过，新增历史夹具c002不存在、既有Pro未提交夹具各失败。真实decoder首次120→12、下一操作60→12。历史来源2项UI改前改后均通过；修订及原生产Pro对照待r4。 见[本轮完整结果](INTEGRATED-R2-RESULT.md)，原执行0/待执行描述为子智能体交接时点。生产文件在修订夹具期间未变化。

## 既有Pro失败的原生产对照

`perf-wave1-before-native-20261209-r4` 原生产快照 aa6c19e1acadb9160ee07834c30e05ff52b1aa0a22dcfd562b813cc1555bb984 的实时日志已实测：原方法失败（保存false且0记录）；同包 `...WithCommittedFixture` 通过（0.321s）。诊断只在手工插入another后db.save，并以新context验证paid/next可读；所有原权益/保存1条/nextpending/relaunch断言逐字保留。故原失败是未提交合成夹具，与候选无关。主树现有方法采用同一夹具提交与新context守卫，生产ActiveTrainingViewModel/ForegroundWriter/Draft未改；候选r4仍待运行，最终xcresult随该job结束归档。

## r4归档更新

r4两项复验（历史全身份和Pro过期保存）通过。原生产Pro原方法同失败/提交变体通过的对照已归档6=4pass2fail，其中另一失败为无关菜单滚动夹具。结合r2其余18，本批20逻辑均已有通过证据。

## Release实测后的限定修订

r3的30对未缓存12次解码：wall p50原1.222208ms、候选1.657917ms；30对均候选较慢，AB/BA均同向。新排课R60/U12与已有排课两组则均30对较少耗时；两类结果分别保留，不以缓存收益掩盖普通读取退化。数据见[G4-r3](G4-R3-RESULT.md)及output内partial analysis，均不是整页或真机结论。

`decodeDrillFromBundle`、`decodePlanFromBundle`逐字恢复c9a基线。它们原有URL定位、读取、decoder设置及错误行为保持，避免普通内容消费者多构造缓存身份；`bundledResource`、`decode`、排课context与历史resolver仍使用原有完整身份。未改变权限、JSON资源、保存次数或页面行为。新SHA与逐函数恢复证明见[D4集成记录](D4-RAW-DECODE-RESTORE-INTEGRATION.json)，不再使用上表的初始两个SHA代表当前版本。

影响消费者包括动作库/详情/收藏、历史分类、训练选择/记录/精讲、计划列表/详情、首页官方内容、模板编辑、正在训练及课表结算/迁移等raw调用点；这些调用点并非全在主线程。新修订将重跑原20个D4逻辑方法、全部indexed drills及fallback公开读取既有检查，同时原生Pad补验历史真实播放，Release r5重采普通读取与排课成本。复测完成前不声明新增开销已实测消除。

## Release r5当前结果（逻辑/UI另验）

主控及独立审阅确认新r5五方法全通过，含当前两raw恢复源：普通12次解码wall p50原1.21162ms/候选1.24246ms，AB配对中位差−0.06108ms、BA+0.08596ms；函数逐字相同，本轮方向不稳定，不称稳定提速或回归。新/已有排课R60/U12分别15.6198→9.94292ms、6.16279→4.02233ms，30/30配对较低、AB/BA同向。完整样本/主线程CPU/资源边界见[G4-r5](G4-R5-RESULT.md)。恢复后的22个逻辑/公开读取检查及Pad历史实际播放仍未完成，原版Pad r8两UI失败、新诊断r9入队；该Release通过不替代这些实际消费者。

## 最终r11逻辑与公开读取复验

`perf-wave1-d4-final-logic-20261209-r11`（seq892）在iPad mini6/iOS17.0实际 **22 passed / 0 failed / 0 skipped**。snapshot `56476c2033e417df4056c1aca53b4534ec132a6f6cc295b10ee95c7d75ce43ad`，与当前12个生产改动一致。主控逐方法比对job的完整22选择器与xcresult Test Case URL集合，既无漏跑也无额外方法；108项归档证据SHA复核通过。包括6个真实内容复用/权限/失败重试/历史身份方法、原20逻辑范围和新增全部indexed drills/fallback公开入口检查。

证据：`output/performance-wave1-20261209/d4-final-logic-r11-evidence/`；逐方法审阅：`d4-final-logic-r11-root-review.json`。受管临时设备正常回收，已验证归档后队列完成build/source及无引用snapshot回收。Pad两项UI从该轮独立处理并继续保留，没有从总范围删除；本条不把22逻辑通过写成回放或全G4通过。
