# 第十轮 · 总结页保存、历史快照与三语回退

2026-12-14 · [完整方案](../PLAN-v1.md) · [九课备稿](WAVE9.md) · [估算方法](WAVE8.md) · [页面验收规范](../UI-ACCEPTANCE.md)

[三台模拟器三语对照页](../../../output/i18n-20261213/wave10/index.html) · [代码与冻结快照核对](../../../output/i18n-20261213/wave10/check-d.log)

**进度粗估约 17%（约 15% 至 20%），M1 约 87%，仍在内部试点。** 沿用第八轮算法。五条路径依次为语言偏好 90%、在练切换 85%、精讲 90%、保存与恢复 85%、旧数据和异常回退 85%。后两条从各 80% 上调，依据是总结页失败重试、历史编辑和异常资源检查。M1 权重 20%，折算全案从 17% 到 17.4%。其余阶段暂不另计工作量，估算不代表发布通过率。

[正式工程内测表](../../../output/i18n-20261213/wave10/pilot.json)每个目标语 96/3,988 项教学字段，另有 526 个界面键。含试点的[离线候选](../../../output/i18n-20261213/wave10/drafts.json)每语 249/3,988 项（6.24%），余 3,739 项。本轮未增加教学译稿。[内容、语言表和配图检查 28/28](../../../output/i18n-20261213/wave10/prerelease.log)。静态界面表预检新增疑似语言错置的逐键复核清单，英文含汉字及繁中仅含拉丁文且与英文不同会提示人工复核。本轮清单为空。此检查不处理用户输入，不判定翻译正确性。

## 10A 并行核查

三路分别查[动作与精讲图](../../../output/i18n-20261213/wave10/drill/findings.md)、[训练与历史](../../../output/i18n-20261213/wave10/history/findings.md)、[语言和扩展](../../../output/i18n-20261213/wave10/locale/findings.md)。核查基于本轮修改前工作区，故障注入结果只说明输入损坏时的行为。主控按文件核对并收口。原有未提交工作保留。

## 10B 动作、计划和界面资源

- 简中源与映射一起冻结。c001、c010 和基本功计划修改源后，即使同步改译表自报的 SHA 也须重新审核。两个动作还核精讲图清单的版本，按节核对原图或去文字底图及参数类别。c076 沿用双球形结构样本，按顺序核 30 张图，未启用该动作译文。源动作、剂量、规则和图片均未修改。
- 从原始 JSON 单独检查重复字段，包括转义同名键，避免依赖解码后只剩一份的字典。动作、计划整单元拒绝，界面只隔离重复键或重复的语言表。拒绝不可见的空值、控制字符和不匹配的占位符。诊断保留资源名与失败位置。整表错置只在三个设置标签同时明确匹配另一语种时拒绝。单句的语言质量仍由审校把关。
- [离线探针改前](../../../output/i18n-20261213/wave10/drill/probe.log) 与 [改后](../../../output/i18n-20261213/wave10/drill-last.log) 各 78 例。改后放行 6 个完好输入及 2 个与首课清单无关的 c076 样本，另外 70 例全部回退。与改前对照，42 个原本误放行的异常输入被拦下，见[逐项检查](../../../output/i18n-20261213/wave10/check-b.log)。脚本使用实际读取器、模型和注入的读文件闭包。[故障诊断](../../../output/i18n-20261213/wave10/drill-last.err)不能替代缺图后整页的视觉复核。

## 10C 从总结页进入历史

[DR-501](../../../docs/09-UI设计交付文档.md#L310) 由用户确认。未保存时三语分别显示「保存并查看历史」「儲存並查看紀錄」和 “Save and view history”。与保存和生成分享图共用写入。用户点下后先锁住操作，失败保留原页和两处输入，成功再离开。分享图预览返回已保存的总结页，直接查看。保留原有保存成功提示和回到训练首页的路径。

交互和界面测试分别在独立工作树完成。主控核原路径与[状态自测](../../../output/i18n-20261213/wave10/summary/evidence.md)、[原测试断言对照](../../../output/i18n-20261213/wave10/test/regression-check.log)，再集成原生测试。注入磁盘写入失败仅限 Debug 模拟器，要求隔离内存库、试点首课和单次失败三个参数，并核实实际容器。故障从原事务的持久化回调抛出，走原有回滚路径。

## 10D 周进度、休息活动和历史编辑

- 周进度按当前目标天数、连续天数选用单复数，只要这次用到的标题、单位或朗读模板缺失，整组使用简中。加载中另用加载提示。App 与扩展共用相同的休息状态判断，标题、结束和剩余进度一并回退，空白动作名返回原名。未改计时终点或编码字段。离线对照见[缺键前](../../../output/i18n-20261213/wave10/locale/debug-missing.log)、[缺键后](../../../output/i18n-20261213/wave10/locale-after/debug-missing.log)、[正常输入](../../../output/i18n-20261213/wave10/locale-after/debug-baseline.log)、[非 DEBUG](../../../output/i18n-20261213/wave10/locale-after/release-baseline.log)。探针移除了 ActivityKit 导入和协议。类型错误的活动字段仍按 Codable 拒绝，旧版缺可选字段另验。
- 按[历史快照契约](../../../.kiro/steering/content-data-contract.md#L670)，详情显示每组当时的球形名。编辑时原球形沿用本组保存的名字，同 token 改名不能覆盖原值。当前可选项用于用户主动纠正球形。来源消失仍显示快照。仅改成绩不动来源。先按组检查输入，再检查全课总数累加能否用 Int 表示，超出范围原页提示并拒绝保存。不增加业务上限，不改计量或持久化模型。
- 另用正式首课写入、改分、编码和恢复，注入编辑写入失败。用新上下文查旧分、重试后成绩和待同步操作，再向空的隔离库恢复两遍，检查 12 组、目标 50/105、单位、混合心得和来源载荷。服务端使用本地替身。

## 构建范围

基点 c9a350294 加当时未提交的工作区。测试包使用 Mac mini 的 Xcode 26.2。按此前做法只在构建副本拆分无关的 FreePlayView 长表达式以便旧编译器处理，主树未套用。各批冻结时逐文件对照，差异见 [A](../../../output/i18n-20261213/wave10/compare-a.log) 与 [B](../../../output/i18n-20261213/wave10/compare-b.log)。测试使用真实页面与隔离内存库，保存退出重启流程另用隔离文件库。测试启动首选语言简中，App 语言从启动参数注入。分享只开预览。未发送消息，未接入真实账号、商店或线上服务。

### A · iPhone 17 Pro · iOS 26.2

[65/65 通过](../../../output/i18n-20261213/wave10/review-a/summary.json)，[47 张原图和控件树](../../../output/i18n-20261213/wave10/review-a/index.html)。[快照 bc63d564](../../../output/i18n-20261213/wave10/manifest-a.json) 含 10B 和 10C。[App 与扩展](../../../output/i18n-20261213/wave10/bundle-a.json)各含同一份 525 键/语的表。主包 704 张精讲图只存一套，试点 2 张初始图和 12 张含底栏源图。两次 SSH 回传中断，复用已传文件，以原队列任务的 [SHA 校验结果](../../../output/i18n-20261213/wave10/remote-a/fetch-verification.json) 为准。

1. 60 项单元测试覆盖语言、动作、计划、训练事务。另 5 项界面测试从训练首页进入真实首课，专项首杆 2/15，保留动作心得和整课心得。
2. [简中](../../../output/i18n-20261213/wave10/review-a/lesson-summary-direct-zh-Hans.png)、[繁中](../../../output/i18n-20261213/wave10/review-a/lesson-summary-direct-zh-Hant.png)、[英语](../../../output/i18n-20261213/wave10/review-a/lesson-summary-direct-en.png)的保存、生成分享图和历史三项都在屏内，标题完整。[历史按钮](../../../output/i18n-20261213/wave10/validate-a.log)简繁宽 90.3 pt，英文宽 140.3 pt，高均为 44 pt。英文[失败提示](../../../output/i18n-20261213/wave10/review-a/lesson-summaryFailure-en.png)关闭后[保留原页与两处心得](../../../output/i18n-20261213/wave10/review-a/lesson-summaryRetry-en.png)，重试进入[仅一条历史](../../../output/i18n-20261213/wave10/review-a/lesson-historyArrival-direct-en.png)，[成绩与心得](../../../output/i18n-20261213/wave10/review-a/lesson-results-direct-en.png)保留。失败时的 2/15 由控件树核对，画面在滚动末端。
3. 简中[分享预览](../../../output/i18n-20261213/wave10/review-a/lesson-summaryPreview-zh-Hans.png)返回后[显示完成与查看历史记录](../../../output/i18n-20261213/wave10/review-a/lesson-summarySaved-zh-Hans.png)。另走保存按钮、重启、改分、再次重启，[成绩变为 4/15 和 4/105](../../../output/i18n-20261213/wave10/review-a/lesson-reopened-en.png)，两处心得保留。历史动作和来源保留原简中快照。

### B · iPhone SE 第三代 · iOS 17.0

[初测 38/40](../../../output/i18n-20261213/wave10/review-b/summary.json)，保留两项失败。[快照 a78b3c71](../../../output/i18n-20261213/wave10/manifest-b.json)含 10D 的历史编辑与组合回退。[App 与扩展各语 526 键](../../../output/i18n-20261213/wave10/bundle-b.json)，[62 组原图与控件树](../../../output/i18n-20261213/wave10/review-b/index.html)。

- 19 项语言和 12 项历史编辑测试通过，含改名、来源删除、明确改选、超大合计拒绝和未改原值。7 项界面测试均通过。英语的[失败提醒](../../../output/i18n-20261213/wave10/review-b/lesson-summaryFailure-en.png)没有截断。[三语历史按钮](../../../output/i18n-20261213/wave10/validate-b.log)在 375 pt 小屏上均完整，英文 140.5 × 44 pt，简繁 93 × 44 pt。
- [历史首屏](../../../output/i18n-20261213/wave10/review-b/lesson-historyArrival-direct-en.png)第一行部分位于底部栏下，[上滑后](../../../output/i18n-20261213/wave10/review-b/lesson-history-direct-en.png)整行可见可点。详情滚到末端时，首杆成绩在上方，2/15、4/15 和分项合计由控件树及测试确认。末帧只作心得、总成功数和底栏的可见证据。
- 历史球形夹具为内存库，第一项 c026 的同名 token 已改名，第二项动作已无源文件。对照[详情](../../../output/i18n-20261213/wave10/review-b/lesson-originalLayouts-en.png)、[简中编辑](../../../output/i18n-20261213/wave10/review-b/lesson-editLayouts-zh-Hans.png)、[繁中编辑](../../../output/i18n-20261213/wave10/review-b/lesson-editLayouts-zh-Hant.png)、[英语编辑](../../../output/i18n-20261213/wave10/review-b/lesson-editLayouts-en.png)和[保存后](../../../output/i18n-20261213/wave10/review-b/lesson-savedLayouts-en.png)，「旧球形 A」与「舊球形 B」逐字保留。第一项可更正，第二项只读。标题分类与缩略图仍沿用原逻辑。样本时间段沿用原系统的日期加时长，结束时间可能晚于当前时刻，属既有 QD024，未变更存储口径。

### C · iPad A16 · iPadOS 26.2

C 与 B 共用快照 a78b3c71。本机传包中断后核实任务尚未入队，按同一份已核验清单在队列主机组包，仍由原队列校验所有文件并执行。[4/4 通过](../../../output/i18n-20261213/wave10/review-c/summary.json)，[42 组原图](../../../output/i18n-20261213/wave10/review-c/index.html)。[主包、扩展和精讲图摘要](../../../output/i18n-20261213/wave10/bundle-c.json)与 B 一致。

- 三语分别在 820 pt 竖屏进入总结，转到 1180 pt 横屏再回到竖屏。[横屏英文](../../../output/i18n-20261213/wave10/review-c/lesson-summaryWide-direct-en.png)三项操作文字完整，三语[按钮边界](../../../output/i18n-20261213/wave10/validate-c.log)均在屏内、不重叠。实点历史在恢复竖屏后完成。[失败](../../../output/i18n-20261213/wave10/review-c/lesson-summaryFailure-en.png)后原页重试，[首课详情](../../../output/i18n-20261213/wave10/review-c/lesson-results-direct-en.png)保留两处心得。另测三语旧球形编辑，未做分屏与真机读屏。
- [三台设备对照页](../../../output/i18n-20261213/wave10/index.html)从 151 组截图及控件树选 24 张原图，不修改系统栏或重画页面。以窗口实际横竖方向预留横屏图片位置。[浏览器检查](../../../output/i18n-20261213/wave10/report-test.log)覆盖 375、820 和 1440 px。A、C 中断的回传均重新按原任务取回并核对摘要。

## 10E 恢复测试返工

B 的[原始运行日志](../../../output/i18n-20261213/wave10/remote-b/evidence/tests.log)显示两项恢复用例均报 134020，DrillSet、TrainingSession、DrillEntry 的请求来自不同 Core Data 模型。初测在同一进程内同时创建源、目标两个内存容器。按 FL-033 的隔离做法，源数据经正式首课、课程保存、DTO 和服务端信封序列化后，清理本次测试创建的成绩记录和待同步操作，再从新上下文证明训练记录、动作、组与队列均已清空。在同一容器恢复两次。保留未改分及先失败再把 2/15 改到 4/15 两种用例。这里的空库指训练数据和待同步队列，日程和计划仍在。另跑现有磁盘库的分页、失败和重放测试。

[复验快照 543febf6](../../../output/i18n-20261213/wave10/manifest-d.json)与 B、C 比，构建输入只变更 V36W3RestoreSyncTests 和 DR-501 规则说明，生产文件一致。未改 SwiftData 模型、同步实现或服务端。

### D · iPhone SE 第三代 · iOS 17.0

[5/5 通过](../../../output/i18n-20261213/wave10/review-d/summary.json) · [取回校验](../../../output/i18n-20261213/wave10/remote-d/fetch-verification.json)。两条首课均验证恢复一次后只存一条课、两个动作和 12 组，第二次不重复写入。两种首组成绩分别为 2/15、4/15，原名、三语路径标签和两个心得保留。另三项 SQLite 测试覆盖 601 行同时间戳、失败后分页重放、整批落盘失败及大载荷。

[初测 B](../../../output/i18n-20261213/wave10/remote-b/evidence/tests.log#L107)有两处恢复会话失败和两处后台索引准备失败。[复验 D](../../../output/i18n-20261213/wave10/remote-d/evidence/tests.log#L37)未再报恢复会话错误，仍有两处 TrainingReadRecord 的 134020。错误日志明确保留源数据。第五轮同系统的[旧日志](../../../output/i18n-20261213/wave5/remote-a/evidence/tests.log#L313)也有同类警告。见[逐行分类](../../../output/i18n-20261213/wave10/restore-audit.json)，用例名只表示日志落在该用例的执行时段。

[测试](../../../CuePhysTests/V36W3RestoreSyncTests.swift#L48)创建隔离容器并切换共享账号域。[App 测试宿主](../../../CuePhys/App/CuePhysApp.swift#L29)也有自己的读取服务，在前台会响应[账号域变更](../../../CuePhys/Data/Services/TrainingReadService.swift#L64)。现有日志无法区分发出警告的容器。后续用例需分开追踪宿主与测试库，核对当前账号的索引是否就绪、历史是否可查。不能由恢复断言通过推断索引正常，也不能由该日志推断真机出现数据损坏。

### E · iPhone 17 Pro · iOS 26.2

[5/5 通过](../../../output/i18n-20261213/wave10/review-e/summary.json)。与 D 同一份快照、同五项用例，[测试日志](../../../output/i18n-20261213/wave10/remote-e/evidence/tests.log)未报 134020。[主包与扩展资源摘要](../../../output/i18n-20261213/wave10/bundle-e.json)与 D 相同。回传中断后续传原任务，[校验通过](../../../output/i18n-20261213/wave10/remote-e/fetch-verification.json)。

## 本轮结论和未验项

- A、B、C 共 16 项界面流程通过。A 单元测试 60/60，B 初测单元测试 31/33，两项失败的复验另列 D、E，不把重复运行相加。三个系统环境均为模拟器。失败提示及重试只验英文，已保存后从分享预览返回只验简中。
- 总结页、历史和编辑页没有可操作球桌。只读精讲沿用[第三轮检查](WAVE3.md)与[第四轮依赖](WAVE4.md)。TP19–21、24、26、27 继承偏好、弹层、草稿和计时行为，TP35、36 按语种、设备分别记录。未改变球桌、几何、相机、回放和交互。资源失效的诊断已测，缺图时整页视觉待验。
- 下一步分别跟进 iOS 17 读取索引、教学术语的教练和地区读者审校，以及故障回退实页。历史仍保留当时原文，未保存的输入无法跨进程恢复。真机 VoiceOver、锁屏与灵动岛、真实账号往返尚未据此验收。发布语种和商店保持原状。
