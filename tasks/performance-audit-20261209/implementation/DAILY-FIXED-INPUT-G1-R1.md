# Daily 同输入 G1 实际续验

2026-12-10。原版seq924与候选seq925各实际2通过/0失败/0跳过，主控完整跨侧严格比较已通过，独立配对复核通过。**两组相同已消费增量下完整G1载荷精确一致；不关闭原生PAIR1或G4/G5。** 需求与隔离范围见[定向补证](PAIR1-TARGETED-FOLLOWUP.md)。

## 输入与验证范围

使用同一原627字节每日草稿，两条真实首拖序列分别有19/16样本、18/15非零VM调用；两份源码都运行这两组输入。经真实Daily恢复、原相机门控和VM调用链，用UInt32精确还原增量，不注入历史终值或物理解。比较逐步方向、完整输入/盘面、generation/epoch、初末完整预测和真实candidate memo派生。

33个预测存储字段、PlannedShot八字段及SelectionContext六字段全部映射，recorder帧/事件/声音/终态等保留原位值。三个未展开的空间专用载荷必须实为空；不声称验证它们。相机按原unit路径推进值时钟，调用间无OS触摸间隔；这是同已消费增量的Debug G1，不是原生渲染、手感、声音、FPS或性能计时。

## 实际作业

| 源角色 | 作业 | 构建／方法结果 | 严格实际索引 |
|---|---|---|---|
| 原版 | seq924 `perf-wave1-pair1-daily-fixed-input-before-20261210-r1` | Debug完整构建exit0，369.45秒；2通过/0失败/0跳过 | 两方法各initial/steps/complete三附件，完整字段与累计前缀通过；root与独审完整输出逐字相同 |
| 候选 | seq925 `perf-wave1-pair1-daily-fixed-input-after-20261210-r1` | Debug完整构建exit0，415.62秒；2通过/0失败/0跳过 | 两方法各三附件通过；按相同input与原版完整比较均通过，独审通过 |

同iPhone 17 Pro/iOS26.2，engine `86ff43fe…`，两侧各4916件独立源，仅VM只读入口、既有测试文件新增方法和App/Unit Debug条件三处任务变化。两条选择器始终是`PredictionDerivedBaselineTests/testPair1BeforeFirstDragThroughDailyVM`和`testPair1AfterFirstDragThroughDailyVM`。[源与运行合同](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-run/RUN-CONTRACT.json)。

原版两组最终generation/epoch分别22/4和19/4，初/末feasible、末态settled且真实current存在；两组是不同输入，**不互相当等价对照**。候选已按相同input逐组比较，不能把不同输入造成的结果差异合并掉。

原版canonical包含77项evidence：job SHA `40d8de523f5039e39b052e1fa916776c24d930002a405d5ea2c339e0c5780a01`、evidence SHA `a8ae896b03d6877ac93fb0cfef36f45282ef861b9788fb96c3b77df53f01a4f5`。两侧源身份见定向补证；本轮真实App/Tests的DEBUG与PAIR1_FIXED_INPUT_G1及其它target作用域已从实际swiftc日志核验。原件只读，xcresult导出使用独立inode副本，导出前后完整SHA/大小/full mode不变。

[原版主控实际结论](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-run/before/ACTUAL-RESULT.json) · [原件](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-run/before/packet/job.json)。

## 两项工具纠正及证据边界

1. **附件名称数字不是跨附件全局序号。** 旧r1 reader准备中的递增门槛已由既有真实metadata反证，本轮index执行前发现。新reader-r2只改为有限数值timestamp严格递增，时间并列拒绝歧义；继续绑定原UUID/name、六真实附件、严格三阶段和完整累计前缀。本次六附件也确实全为`_0_…`。旧r1 index未在seq924实际运行，不能写成App失败或本轮实际reader拒收。
2. **root首次导出编排误将源码manifest原字节等同源码身份。** 本地manifest为879,196字节pretty JSON，远端队列为746,385字节canonical JSON；首次在导出前拒收并保留原脚本/RESULT。独立复算完整树、4916文件、队列规范化字节及snapshot完全相同后，另目录完成导出；两份原始SHA均保留，未修改源或原件。原版snapshot仍是`a6948eae…`。

[源链独审](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-independent-review/REVIEW.md)8件和20源码锚点经主控核验；[reader-r2及实际单侧独审](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-reader-r2-independent-review/REVIEW.md)65件经主控核验。r2交付131件、七runtime仅index改动，精确逆向恢复r1；13针对例符合预期。root/独审实际index均为SHA `ad17090ddcab2bdf22d39638a95242721a053835ecec2ca4758dd94d900c1669`。

## 收尾

原版已canonical complete→标准preview/apply回收自有build/source及未引用远端snapshot；本地全源/原件保留，修改前cleanup根元数据另存。自有设备`F2C85DAA-BC2C-4077-BA23-49A3D6BA75CC`已deleted、无lease、simctl不存在。候选提交前无活动/阻塞作业，18,232,926,208字节可用，三台受保护Booted设备不变。生产542份Swift再核与integrated-r11逐字/执行位相同。

## 12-10候选与完整配对

候选77项canonical evidence：job SHA `551cc66b7747df4cc7710a81b765887fbae869090912997ade1affc55f99cfa0`、evidence SHA `1f84a1ef03f8b23a56de13823dfd48fcfb7c0847fc09e6d5bc430a026140be03`。实际两侧各12条swiftc作用域记录通过；候选完整4916源、原件前后SHA/大小/full mode、独立xcresult副本、六真实附件/完整三阶段前缀均通过。

[候选实际门禁](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-run/after/review/RESULT.json) · [完整配对结果](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-run/PAIRED-RESULT.json)。候选index SHA `e83570416baedf866066f5b36c2c4535f38d42d843d830000be50cf5922ee5ec`，配对结果 SHA `9f57e24995c62cfc0c681b7057977d26f780df76733a2bb5538d697239d5108e`。两个same-input结果均为`exact_task_payloads_equal`；原始字段完整比较，candidate-only memo及其重复读取与raw严格一致，未改epsilon或删字段。

候选也已canonical complete及标准preview/apply回收自有远端build/source与未引用snapshot；本地全源和原件保留，根cleanup元数据修改前留存。自有设备deleted、无lease且simctl不存在；下一项Arrangement提交前无活动/阻塞作业、18,138,587,136字节可用，三台受保护Booted设备不变。

独立配对已完成：[独审报告](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-paired-independent-review/REVIEW.md)的16件封存文件、47项输入pin由主控逐项SHA/大小/权限核验；候选完整index全对象与主控一致，两个配对业务全对象一致。[主控配对验收](../../../output/performance-wave1-20261209/native-pair1-daily-fixed-input-r1-run/ROOT-PAIRED-ACCEPTANCE.json)仅接受本轮两组Debug同消费输入G1，完整原生三轮、连续手感和G4/G5仍未关闭。每组末态实际6球各118帧、4项prediction events，未映射的空间载荷要求为空。
