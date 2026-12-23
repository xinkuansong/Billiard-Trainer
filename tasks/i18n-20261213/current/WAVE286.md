# 角度预测答题后可进入的页面

2026-12-16 · A7、A2 · [角度答案](WAVE284.md) · [原有返回路径](WAVE210.md)

## 旧版证据

[小屏英语](../../../output/i18n-20261213/wave14/review-zddb/language-quiz-answer-en.png)、[小屏繁中](../../../output/i18n-20261213/wave14/review-zddb/language-quiz-answer-zh-Hant.png)和[常规屏英语](../../../output/i18n-20261213/wave14/review-zdap/language-quiz-answer-en.png)答题卡都显示简中「角度练习」。[小屏控件树](../../../output/i18n-20261213/wave14/review-zddb/language-quiz-answer-en-tree.txt)记录按钮高 30 pt，[常规屏](../../../output/i18n-20261213/wave14/review-zdap/language-quiz-answer-en-tree.txt)高 29.7 pt。旧版测试核对了答案和退回入口，未核对这个按钮。

[13 个训练项目标题的筛查](../../../output/i18n-20261213/wave64/286D/before.json)在英文页中，筛选标签与简中项目名完全相同、与窗口相交的 Button。两个系统的答案、最近记录和重置确认各有一处。重置确认时底层按钮仍留在树里，不能据此说弹窗出现时按钮可点。上述匹配不包括说明段落、组合标签和未存图的状态。

区分三种来源。实时操作用内置标题的展示接口。历史[跳球](../../../output/i18n-20261213/wave14/review-zbg/language-spatial-jumpPractice-history-en-tree.txt)和[扎杆](../../../output/i18n-20261213/wave14/review-zbg/language-spatial-massePractice-history-en-tree.txt)按[原记录标题](../../../CuePhys/Features/History/Views/HistorySummaryRow.swift)展示。未启用的[力度计划](../../../output/i18n-20261213/wave14/review-zdal/language-help-target-0-en-tree.txt)同时标有 Simplified Chinese。后两类继续单列，不自动重译。

## 改动

[答题卡](../../../CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift)使用 [TrainingProject.angle.displayTitle](../../../CuePhys/Core/Training/TrainingProject.swift)，与实际角度练习的名称一致。答偏时额外显示「瞄准原理」。两个链接共用字阶和点击区域。宽度充足时横排，不能完整放下时转为纵排，长词允许换行。两者分别有稳定的辅助标识。没有修改 TrainingProject.title、成绩快照、误差判定、目标路由或球桌。

[新增原生断言](../../../CuePhysUITests/CueLanguageUITests.swift)分别覆盖三语单入口、英语双入口和最大辅助字号双入口。固定实际角度 47.6°，回答 45° 时只有角度练习，回答 5° 时才额外出现瞄准原理。在不同字号各点一个入口的下缘，核对目的页。[截图与控件树校验](check_quiz_links.py)检查原图摘要、三语名称、两个命中框的边界及重叠情况。[216 项离线检查](../../../output/i18n-20261213/wave64/286D/tests.log)通过，含同名简繁差异、43.9 pt、部分出屏和重复按钮等反例。[模板检查](../../../output/i18n-20261213/wave64/286D/templates/summary.json)仍为 482 个参数键、72 个原文样例。[直接文案](../../../output/i18n-20261213/wave64/286D/ui/summary.json)及[调用](../../../output/i18n-20261213/wave64/286D/display/summary.json)复核无新增未登记项。

## 页面边界

依照[球桌规范](../../../docs/design/table-pages/球桌页面统一规范.md)与[P09a 页面卡](../../table-page-adaptation/P09a-ANGLE-TRAINING-2D.md)做局部复核。预测题的独立平面示意和数字键盘保持原样。2D 角度练习只核进入首次训练设置，不启动正式训练。方向、相机、力度、旋转、球库、轨迹与计分均未改动。本轮不以设置页截图推断实桌或判题通过。

## 原生操作与第一次失败

内部候选，简中系统，浅色竖屏，按启动参数选择应用语言。前两批使用相同快照 351bda545a。完整原图与控件树均按摘要核对。两台手机都是模拟器。

- SE 3 / iOS 17.0 / 375 pt，[3 项通过](../../../output/i18n-20261213/wave14/review-zddc/summary.json)，[22 对原件](../../../output/i18n-20261213/wave14/review-zddc/index.html)。三语的首答和最近记录里，练习入口高度都达 44 pt。英语默认字号两个按钮纵排，相隔 8 pt。最大辅助字号时原理三行、练习两行，区域高分别为 171 和 119 pt。[测量](../../../output/i18n-20261213/wave64/286D/zddc-links.json)
- 17 Pro / iOS 26.2 / 402 pt，[2 项通过、1 项失败](../../../output/i18n-20261213/wave14/review-zddd/summary.json)，[21 对原件](../../../output/i18n-20261213/wave14/review-zddd/index.html)。[英语默认字号](../../../output/i18n-20261213/wave14/review-zddd/language-quiz-links-en.png)横排。[最大辅助字号](../../../output/i18n-20261213/wave14/review-zddd/language-quiz-links-large-en.png)竖排，第二个按钮在窗口底部只露出 3.7 pt。[控件树](../../../output/i18n-20261213/wave14/review-zddd/language-quiz-links-large-en-tree.txt)记录窗口高 874 pt，按钮从 870.3 pt 开始，高 118.7 pt。系统已判为可点，测试未触发滚动，完整可见断言在点按前失败。该次未取得目的页，不能推断跳转失败。
- 修订测试的滚动条件。可点且两框完整入窗才停止，保留原有边界、尺寸、重叠和实际去向断言。取消[尚未开跑的重复排队](../../../output/i18n-20261213/wave64/288D/zddf-cancel.json)，没有结果，不计执行。小屏从角度预测到达原理页时另发现 [Cue ball 被裁](WAVE288.md)，两图单独修复。

[首个 Release 模拟器回执](../../../output/local-test-runs/e99004741f43419d87b016618308cdc8/run.json)和[八个文件、主包和扩展读回](../../../output/i18n-20261213/wave64/286D/release-proof.json)对应入口修订，未包含后续图内标注改动。

## 常规屏修订后

[ZDDG，4d5700a19f](../../../output/i18n-20261213/wave14/review-zddg/tests.json)中三项答题用例均通过，第四项原理图边距仍按原算法重复扣减，见[读图复验](WAVE288.md)。[原图和控件树](../../../output/i18n-20261213/wave14/review-zddg/index.html)共 38 对。[默认字号](../../../output/i18n-20261213/wave14/review-zddg/language-quiz-links-en.png)两框高 44 pt、横向相隔 16.3 pt。[最大辅助字号](../../../output/i18n-20261213/wave14/review-zddg/language-quiz-links-large-en.png)滚动后两行加两行，按钮高 118.7 pt，纵向相隔约 8 pt。[实测边界](../../../output/i18n-20261213/wave64/288D/zddg-links.json)

两台手机三语各核对一题，答 45° 后[答案卡](../../../output/i18n-20261213/wave14/review-zddg/language-quiz-answer-en.png)为 45°、48°、3°，[最近记录](../../../output/i18n-20261213/wave14/review-zddg/language-quiz-recent-en.png)为 45°、47.6°、偏低 2.6°。简中「角度练习」、繁中「角度練習」、英语 Angle practice 各自一致。另两题英语答 5°，误差为 43°，最近记录偏低 42.6°。点目标框纵向 95% 处，默认字号进入[训练设置](../../../output/i18n-20261213/wave14/review-zddg/language-quiz-destination-en.png)，最大辅助字号进入[瞄准原理](../../../output/i18n-20261213/wave14/review-zddg/language-quiz-destination-large-en.png)。小屏对应[设置](../../../output/i18n-20261213/wave14/review-zddc/language-quiz-destination-en.png)与[标注修订后的原理页](../../../output/i18n-20261213/wave14/review-zdde/language-quiz-destination-large-en.png)。两种字号各点一个入口，未交叉测试全部组合。答题入口按设备和方法合计六个组合已通过，跨快照分列。

## 确认修订覆盖同一批位置

[复查记录](../../../output/i18n-20261213/wave64/288D/after.json)保留筛查的 13 个原始项目名。按最新英文画面的同一筛选条件，原来 6 个完全匹配简中项目名的按钮降为 0。另逐项读取两种尺寸、三种语言、答案 / 最近记录 / 重置确认共 18 个控件树中的练习按钮，名称与该语言一致。弹窗下方的背景控件只核对名字。没有由此推断其它英文页面、本地历史或用户输入应当没有汉字。
