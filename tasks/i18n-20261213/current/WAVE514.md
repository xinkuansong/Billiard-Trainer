# 小屏统计页与简中构建

2026-12-18 · [原始失败](WAVE510.md) · [三语页面](../../../output/i18n-20261213/wave64/488D/pages.html) · [本人操作和产品选择](HUMAN-ACCEPTANCE.md)

## 统计页

英文字号不变。此前 Stats 在图标和 Pro 标记之间被挤到两行，最后一行只有一个 s。[原生对照](../../../output/i18n-20261213/wave64/488D/pages.html#period-old)中还有一类容易漏掉的问题。切换时间筛选后，按钮顶部位于 115.9 pt，底部 165.4 pt。滚动区从 160.5 或 163.1 pt 开始。用户此时只看到 4.9 或 2.3 pt。

[分段组件](../../../CuePhys/Core/Components/BTSegmentedTab.swift)仅为带会员标记的分段缩短段间距。首选同时显示文字和图标，二者放不下时优先保留完整文字。会员标记、读屏名称和选中状态保留。当前只有[记录页](../../../CuePhys/Features/History/Views/HistoryCalendarView.swift#L83)提供此标记。

[三语用例](../../../CuePhysUITests/CueLanguageUITests.swift#L3547)根据内容位置向上或向下滚动，待整行可见再点按、截图。[检查器](check_angle_periods.py)取主窗口、实际滚动区和上下栏之间的交集，在默认字号下比较两个页签的上下边缘。[旧版六张截图的对应控件树](../../../output/i18n-20261213/wave64/514D/negative.log)全部被拒绝。[针对性反例](../../../output/i18n-20261213/wave64/514D/picker-check.log)包含旧时段名称、错误选中态、上下遮挡和页签折行。

## 同源构建

[候选 ZDHS](../../../output/i18n-20261213/wave64/514D/inputs.log)从 ZDHQ 的 5,161 个文件中只替换分段组件和统计页测试。帮助页的测试定位改动独立使用 ZDHR，两组生产代码差异只在分段组件。工作区有并行修改，以下结果只适用于各自的冻结输入。

- [简中 Release 模拟器构建](../../../output/i18n-20261213/wave64/514D/release.log)成功。[同源核对](../../../output/i18n-20261213/wave64/514D/paired.log)逐项比对 1,013 份 Swift 源文件。[包内检查](../../../output/local-test-runs/54d6dd06a8dc4424b53cd72e7997ebe5/evidence/language.json)确认主应用和实时活动扩展的开发语言均为简中，没有新增外语声明，内部试用资源为零，704 幅精讲图、74 幅缩略图保留。未归档或提交商店。
- [离线 356 项及 UI 测试类型检查](../../../output/local-test-runs/e4774aafcdcf4fa88973726e6d0bd13f/evidence/command.log)通过。页签高度反例在全量测试启动后补充，另按上方专项测试计。两次本地受管运行都已归还临时工作目录。

## 受限游客

[ZDHR](../../../output/i18n-20261213/wave14/review-zdhr/index.html)在 iPhone 13 mini、iOS 17.0 模拟器上从首页进入帮助，展开换机问题，跳到数据管理，返回后检查个人页、限制说明、会员与恢复说明。隔离游客状态加本地商品目录，未触发真实授权或支付。[一项三语用例](../../../output/i18n-20261213/wave64/512D/zdhr-review.log)通过，零跳过，18 张截图、21 份文字附件。

[对应位置](../../../output/i18n-20261213/wave64/512D/flow.log)显示三语回答底部距窗口底边均有 121.5 pt，按钮底部还有 72 pt。[原图](../../../output/i18n-20261213/wave64/488D/pages.html#mini-help)中可见完整答案与按钮，英文权益页说明结束于 471 pt，价格区域从 554.2 pt 开始。账号入口显示查看限制，说明页只需继续，无 Apple、微信登录按钮。

[同机型失败与通过记录](../../../output/i18n-20261213/wave64/512D/retest.log)同时保留。ZDHP 失败现场经登记保留七天。两端原始验收包保留，已归还 [ZDHP](../../../output/i18n-20261213/wave14/complete-zdhp.log)、[ZDHQ](../../../output/i18n-20261213/wave14/complete-zdhq.log)、[ZDHR](../../../output/i18n-20261213/wave14/complete-zdhr.log) 的队列临时构建目录。

## 统计页最终复验

1. [ZDHS](../../../output/i18n-20261213/wave14/review-zdhs/index.html)三条原生用例通过。[六张时段截图](../../../output/i18n-20261213/wave64/514D/positive.log)的按钮范围均为 598.1 至 647.6 pt，底部标签栏从 654.4 pt 开始。选中态下划线可见，Stats 保持单行。空状态标题可见，辅助文案末行仍需滚动。[原始反例](../../../output/i18n-20261213/wave64/516D/empty-before.log)保留。
2. [ZDHT](../../../output/i18n-20261213/wave14/review-zdht/index.html)将截图位置移至完整文案。随后三项返回筛选都失败。此时[全部按钮的位置](../../../output/i18n-20261213/wave64/516D/closure.log)是 73.9 至 123.4 pt，位于可见滚动区上方。旧测试只向上滑动，按钮越滑越远。保留三项真实失败、回传的原始包和七天现场。
3. [ZDHU](../../../output/i18n-20261213/wave14/review-zdhu/index.html)改为按按钮所在位置决定滚动方向。三语都从最新分组选择练习类型，读完空状态说明，滚回“全部”，再切换周与月。[三项通过，零跳过](../../../output/i18n-20261213/wave64/518D/zdhu-review.log)，有 15 张原图和 15 份控件树。三语说明底边均为 553.8 pt，距底栏 100.6 pt。[三语位置](../../../output/i18n-20261213/wave64/518D/periods.log)与[修订前后截图](../../../output/i18n-20261213/wave64/488D/pages.html#period-old)可对读。
4. [最终离线测试 357 项和 UI 测试类型检查通过](../../../output/local-test-runs/ee30747c2d284d59947a7627ba96eec0/evidence/command.log)，其中空状态越界反例已纳入。最后一次改动只调整 UI 测试寻找“全部”的方向，已由 ZDHU 实编实跑。[对比简中 Release](../../../output/i18n-20261213/wave64/518D/inputs.log)，5,161 份输入只有这份 UI 测试文件不同。队列已归还 [ZDHS](../../../output/i18n-20261213/wave14/complete-zdhs.log)、[ZDHT](../../../output/i18n-20261213/wave14/complete-zdht.log)、[ZDHU](../../../output/i18n-20261213/wave14/complete-zdhu.log) 的受管工作区。

## 未验与发布边界

[原生记录](../../../output/i18n-20261213/evidence.html)共 1,075 条。按方法、机型和系统分为 490 组，[最近一次通过 488 组](../../../output/i18n-20261213/wave64/468D/status.log)，其中包含不同源码版本。这一比例只描述已有测试。[选图页](../../../output/i18n-20261213/wave64/488D/pages.html)共 30 组，87 张原图已[按四种浏览宽度核对](../../../output/i18n-20261213/wave64/488D/pages.log)。

[剩余两组](WAVE468.md#两项失败如何处理)是 iPhone 17 Pro、iOS 26.2 的游客旧记录与账号恢复帮助。两个[同机型名额](../../../output/i18n-20261213/wave64/518D/eligibility.log)分别为既有保护设备和其他项目保留的失败现场。本机没有该系统版本。iPhone 17 和 Pro Max 已通过的结果单独保留，有空位后只重测这两条。按[逐语建议](WAVE496.md)继续保留英繁内部开关，正式简中。[真人操作与产品决定](HUMAN-ACCEPTANCE.md)不含试读或审稿。
