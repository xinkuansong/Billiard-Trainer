# G4 Native r9 候选 pilot 实际结果

2026-12-10；Test Engineer。**候选 pilot 未完整通过：5 方法实际 4 Passed / 1 Failed / 0 Skipped；4 个完整方法严格业务重放通过，Arrangement 缺 11 份回执而拒收。** 这是流程与观测合同验证，不是正式性能三轮；六作业计划的前置门槛未满足，本轮没有准备/提交新正式作业、修改源码或放宽 reader。

## 身份与原件

- job `perf-wave1-native-pilot-after-20261210-r9`，seq912；iPhone 17 Pro / iOS26.2 / arm64 模拟器，UID `F47454D5-0DA3-47B0-9047-DEB7DBC546B2`。
- 候选 snapshot `1d07e95ec850664010392ade75a1ccaf21b04510feb414a218a2db5a1c1f5fba`；固定 Release engine `f41ce481b14d998a3892ec0192caf43582d2a6dcd8f5c569ba1ec023849a8ffe`。实际 snapshot-manifest 与本地封存源逐字段相同，4 producerSHA（measurement/seeds/ui/toolUsage）精确匹配。
- 实际 build exit0，401.572秒；test command exit2，390.792秒；终态 failed / lifecycle exit1。源码配置为 Release、arm64、coverage NO；全部 50 份实际回执也声明 Release 且 globalDEBUG=false。命令与回执不能代替整个编译设置审查，原始 build.log 保留给主控核验。
- canonical `queue_fetch_scp.py fetch --complete --defer-cleanup` exit0，verified/acknowledged/complete=true。1390 项 evidence SHA 全匹配；回传原件目录1396文件。所有 xcresulttool 命令只对独立 inode clone 执行，13 次导出均 exit0；导出/分析后原1396文件 SHA/size/mode 完全不变。
- 新 review：`output/performance-wave1-20261209/native-pilot-after-r9-review/`；原件：同级 `native-pilot-after-r9-evidence/`。reader 以37文件独立清洁副本、`-B`、独立空缓存执行；原 reader、清洁副本与缓存终核不变。

## 实际方法与覆盖

| 方法 | 原生结果/秒 | 回执实际/应有 | 状态 | 原样严格 reader |
|---|---:|---:|---:|---|
| BootstrapReleaseDependenciesAndMeasurement | Passed / 9.124 | 3/3 | 4 | exit0 |
| DailyInputAndClothReleaseRound | Passed / 135.670 | 20/20 | 34 | exit0 |
| TrainingAggregatesReleaseRound | Passed / 76.619 | 10/10 | 14 | exit0 |
| ArrangementAndHistorySourceReleaseRound | Failed / 58.891 | 4/15 | 6 | exit2：`index.receipts`，expected exactly 15 exported receipts |
| FormationSaveReopenReleaseRound | Passed / 82.120 | 13/13 | 16 | exit0 |
| 总计 | 4/1/0 | 50/61 | 74/88 | 4 完整方法通过；不拼补为完整轮 |

50 份单独回执的结构/字段检查均通过。完成方法的68个状态通过完整单侧业务合同重放；Arrangement的6状态只能作为已发生前缀证据，后续 template/source 流程未执行。没有把原生 XCTest Passed 和业务重放混作一层，也没有用较早版本补缺失状态。

每日清台此次补齐独立 ToolUsage 原始输入：3次访问、6条typed事件、3个session与各1个create pending；对应时长 `62.92871904373169`、`9.460415005683899`、`9.526732921600342` 秒，均按真实输入的原 Swift 公式算得1分钟。原始bits、日期、owner和完整持久关系绑定全部通过，未由已保存分钟数倒推 expected；旧 DailyClearanceController timer 另以33事件/3控制器通过，二者没有互代。详细原值在 `actual-analysis/daily-tool-raw-binding.json` 与该方法 strict-business 报告。r7 的有限旧证据和旧拒收保持原样。

## 失败定位与下一步边界

失败原文：`XCTAssertEqual failed: ("XCTWaiterResult(rawValue: 2)") is not equal to ("XCTWaiterResult(rawValue: 1)")`。

终态 test-details 的实际调用栈为公共 `ready(_:timeout:)` 第36行、Arrangement 第284行：`ready(app.buttons["训练"].firstMatch)`。完整活动与本job live80行一致：BackButton可见条件检查通过，34.99秒真实中心点击；37.30–37.45秒动作库 `librarySearchField` 的存在/可点/启用/frame/window检查通过；38.50–57.53秒等待“训练”Button firstMatch，最终超时。因此新增返回已实际发生，失败落在第三个等待，不能将公共helper行36直接称为返回失败。

该方法的附件没有AX debug TXT或独立失败PNG；只有4份回执、合成事件附件和自动录屏。控件实际type、同名数量、首个是否隐藏、frame和isHittable精确值不能从“Find Button”字样补造。录屏及独立视觉审查可进一步证明当时可见状态，但像素也不能直接给出AX类型。末次回执显示正确的1schedule/2items（official order0、drill_c026 order1）、sessions0，未证明未执行后续流程。

后续已读 x02 的[独立导航审查](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/r9-navigation-independent-review/REVIEW.md)与[原视频解码命令/帧SHA](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/r9-navigation-independent-review/VIDEO-FRAMES.json)，并亲自打开40秒未裁剪帧：返回动作库后搜索框仍有输入光标，底部被 QuickPath “Speed up your typing…” / Continue 系统引导覆盖，训练Tab不可见。独立审查的37/40/55秒帧均观察到该状态。视频相对时间不是AX原子同帧；没有实际AX树，仍不能确定训练控件类型或同名匹配。此前仅按 `.buttons` 与 `.any` 静态差异提出的条件候选不再作为本次修订方向。

主控已授权并审读独立r10 **UI-only准备修订**：保留原训练Button ready、tab与全部业务后置，在原timed结束后、返回并通过ready(search)之后，保存前后AX/原截图；只原生激活实际exists+hittable的Continue/继续，再对原单行search执行一次 `typeText("\n")`，严格要求提示/键盘消失、搜索全文不变后才继续原等待。无坐标兜底、强制resign、清查询或删断言。新增诊断使用独立 `g4-ui-library-input-` 前缀，不能混入15份measurement回执。准备产物与边界见[r10报告](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/g4-native-r10-preparation/REPORT.md)。这尚未原生运行，Return是否收键盘仍待实测；r9源码、原始失败与reader拒收均不改。

## 计量字段完整性与仍缺的门槛

实际 **24/27 timed windows**，24份action与24份actionAndSettling（48向量），**5/8 finishMemory**。逐方法窗口数为1、14、4、2、3；Arrangement缺 template-add、history-source-open、source-play-request 三窗口及该方法三次finishMemory。已有全部向量的wall/process/main CPU、before/after resident/footprint及PID生命周期绝对高水位等字段均由原样结构层严格校验，原始值保存在 `actual-analysis/metric-completeness.json`，未造补缺值。

绝对高水位不是动作区间峰值，内存端点不是分配次数/字节。此候选单轮不做跨侧收益、p95改善或三轮验收结论。正式仍需修复并验证完整原生流程，再用同冻结配置按主控要求的 A/B/B/A/A/B 六作业交错得到每侧3轮（pilot不占轮次）；冷首入与热操作分开、完整业务重放后才能比较，采样期间不得并行上传/cleanup。实际 allocation count/bytes 仍有独立未闭合门槛；G5 真机帧率/GPU/温升也不能由此替代。本次失败，因此未新建正式执行准备文档或提交作业。

运行原件记录3条QoS等待警告与2条_UIReparentingView警告；保留原文，不以警告直接推断性能根因。5张方法终态PNG已逐个实际打开，首页、训练目标1/4/25%、心得旧日详情、球形2已保存等可见状态记录于image-index；它们不是跨侧视觉验收，也不是球桌帧率证据。

## 资源与复核入口

原始收据/哈希：`native-pilot-after-r9-evidence/{fetch-verification,cleanup-response}.json`。独立导出：review下 `evidence-sha-check.json`、`export-operations.json`、`preservation-proof.json`。业务：`actual-analysis/actual-summary.json`、各方法index与strict-business、`arrangement-failure-facts.json`。最终保真：`final-preservation-proof.json`。

主控已独立重算[完整receipt身份](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-pilot-after-r9-root-receipt.json)，并对本job唯一UID在原件已归档、无lease且Shutdown的条件下执行[精确retire→preview→apply](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-pilot-after-r9-device-cleanup.json)，三命令均exit0，实际结果deleted。随后[canonical remote-cleanup](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-pilot-after-r9-remote-cleanup.json)回收本job build/source与无引用snapshot；[后置核查](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-pilot-after-r9-cleanup-observation.json)三路径均不存在，本地原始证据保留。本智能体只读取这些已完成收尾证据，没有操作设备、其他作业或生产服务。

本报告与全部本地review文件的最终封存见[REVIEW-MANIFEST.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-pilot-after-r9-review/REVIEW-MANIFEST.json)。r10 `FINAL-IDENTITY.json` 保留其准备时读取的本报告早期SHA，作为读取历史；此次最终报告SHA由该r9最终manifest单独绑定，不回写已封存r10输入记录。
