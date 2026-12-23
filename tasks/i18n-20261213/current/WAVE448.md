# 同一节课内切语，再保存并查看历史

[首课验收 2、3、4](../PLAN-v1.md#M1-可直接执行的用例) · [原有普通保存与改分](WAVE228.md) · [固定语言下的三种历史入口](WAVE152.md) · [测试代码](../../../CuePhysUITests/CueLanguageUITests.swift)

## 本次补验

过去的跨语言路径点普通保存，固定语言另测「保存并查看历史」。本次让同一课在计时和暂停时各切一次语言，再点英文 Save and view history。覆盖 L2、D3、T1、H1。本次只改测试，产品保存行为、计时、中文存储与语言开关不变。

- [模拟器构建输入](../../../output/i18n-20261213/wave64/448D/prepare-zdgq.log)为 74f2b84c97a0。对照 ZDGP，差异只有一份 UI 测试和一份测试规范。使用隔离课表、模拟会员及正式设置界面。进入基本功第三阶段第一课，直接选专项，热身全程完成的另外证据见[休息中保留两类成绩](WAVE196.md)。
- 文件库使用 UUID 隔离。按计划核对保存当日只有一条记录，改分后终止，再以原库启动，移除排课参数，保留实际手选值。核对首杆、专项合计、课程快照及两处笔记。
- 内存库另验一次[模拟写入失败](../../../CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift)后关闭提示、原页重试和唯一记录。模拟器中的失败由保存事务注入。没有物理写满、未在文件库启用失败注入。

## 首课实测

iPhone 17 Pro 模拟器，iOS 26.2，402 × 874 pt，默认字号。两个 UI 用例均通过，耗时分别为 172.402 秒和 155.193 秒，零跳过。[37 对原图与控件树](../../../output/i18n-20261213/wave14/review-zdgq/index.html)按两次执行分开。核对了[实际操作顺序](../../../output/i18n-20261213/wave64/448D/zdgq-events.tsv)和[关键读数](../../../output/i18n-20261213/wave64/448D/flow.log)。两次均点 trainingSummary.history，未点普通保存或分享。

- 简中记 2/15 和「慢 slow」。缩小训练，从设置切繁中，恢复后计时继续。暂停，第二次从设置切英语，恢复并切后台再回来。两次英文画面分别停在 34 秒、31 秒，当前仍是第一杆。精讲中由第四杆翻至第五杆，图序 5/8 → 6/8，低杆 48% → 63%，中力 2.2 m/s。总结增加「session note」。
- [文件库](../../../output/i18n-20261213/wave14/review-zdgq/index.html#direct)第一次进入历史仅有一条，当前组 2/15、专项 2/105。改为 4 后终止进程。以同一库移除排课和语言注入后重启，仍为英文，只有一条，读到 4/15、4/105 和两处原笔记。历史标题保留中文「半台直线球」，这是首课的原始快照。
- [内存库](../../../output/i18n-20261213/wave14/review-zdgq/index.html#retry)第一次出现 Couldn’t save。关闭后总结仍有 2/15、两处原笔记和 Save and view history。再次点击进入历史，仅一条，专项 2/105。未在这里验证跨进程保留未提交草稿。

## 为何同一节课有两种时长

[总结](../../../CuePhys/Features/Training/Views/TrainingSummaryView.swift)持有秒数，两次均显示「< 1 min」。[训练完成](../../../CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift)先取整分钟再分配，[提交](../../../CuePhys/Data/Services/TrainingCompletionDraft.swift)把分钟数写入记录。[历史](../../../CuePhys/Features/History/Views/HistorySummaryRow.swift)用记录日期加已存分钟数显示时间范围，两次均为「0 min」，分别为 21:05–21:05、21:08–21:08。改分重启后起止时间不变。不能从 0 分钟可靠推回秒数，[旧数据](WAVE116.md)还可能缺时长。已列入[人工决定](HUMAN-ACCEPTANCE.md)，保留现有计时与显示规则。逐组秒数另见[恢复实验](WAVE450.md)。

[界面审查](../../ui-reviews/UR-20261217-i18n-switch-history.md) · [原包核验](../../../output/i18n-20261213/wave14/remote-zdgq/fetch-verification.json) · [附件核对](../../../output/i18n-20261213/wave64/448D/zdgq-review.log) · [阅读页核对](../../../output/i18n-20261213/wave64/448D/gallery.log)。1,551 个文件已核验。浏览器四种宽度仅验证证据页可读，原生界面使用上述单一模拟器。
