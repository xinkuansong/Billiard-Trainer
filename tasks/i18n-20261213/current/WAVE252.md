# 252D · 切换语言后修正第一杆

2026-12-16 · G2、T1 · [原始错误](WAVE250.md) · [录入校验](WAVE244.md) · [总览定位](WAVE246.md) · [原生页面测试](../../../CuePhysUITests/CueLanguageUITests.swift)

从训练首页的初级计划第三阶段第一课进入，暂停，第一杆记 2/15。与旧版一样在总球数右侧定位，删到 1。先检查实际值，再按键盘的完成。去总览尝试结束，回到出错动作后最小化，在通用设置切为繁中，从悬浮入口返回。再切英语，补成 12，确认并结束休息。

## 常规屏

ZDCE · 7e1f9495bf · iPhone 17 Pro 模拟器，iOS 26.2。[1 项通过](../../../output/i18n-20261213/wave14/review-zdce/summary.json) · [10 张原图和控件树](../../../output/i18n-20261213/wave14/review-zdce/index.html) · [按语言测量](../../../output/i18n-20261213/wave64/250D/score-zdce.tsv)

- [简中](../../../output/i18n-20261213/wave14/review-zdce/lesson-totalConfirm-zh-Hans.png)、[繁中](../../../output/i18n-20261213/wave14/review-zdce/lesson-totalConfirm-zh-Hant.png)、[英语](../../../output/i18n-20261213/wave14/review-zdce/lesson-totalConfirm-en.png)均保留第一杆 2/1，动作合计保持 2/105。暂停时间 00:00:07。两格均为 44 × 44 pt，提示位于输入框下方 2 pt，不与输入框交叠。
- [总览的结束提示](../../../output/i18n-20261213/wave14/review-zdce/lesson-totalBlocked-zh-Hans.png)仅可继续训练，点击后[返回出错动作](../../../output/i18n-20261213/wave14/review-zdce/lesson-totalReturn-zh-Hans.png)。该提示只在简中实点，另两语核的是行内提示。
- [英文补成 12](../../../output/i18n-20261213/wave14/review-zdce/lesson-totalCorrected-en.png)时提示消失，动作合计才变为 2/102。按完成，结束组间休息，[第二杆激活](../../../output/i18n-20261213/wave14/review-zdce/lesson-totalAdvanced-en.png)，第一杆选中，记录 2/12。暂停计时未变。

## 小屏

ZDCF · 同一快照 · iPhone SE 第三代模拟器，iOS 17.0。[1 项流程通过](../../../output/i18n-20261213/wave14/review-zdcf/summary.json) · [10 张原图](../../../output/i18n-20261213/wave14/review-zdcf/index.html) · [字段、合计和暂停时间](../../../output/i18n-20261213/wave64/250D/score-zdcf.tsv)。三语在键盘收起后都能读到提示，与常规屏一样可返回纠正。暂停 00:00:06，第一杆完成后 2/12，动作合计 2/102。

**键盘打开时小屏不通过。** [删除末位时的截图](../../../output/i18n-20261213/wave14/review-zdcf/lesson-totalDraft-zh-Hans.png)能看到总数 1，提示被键盘挡住。控件树报告提示在 y=409–423.5，数字键盘从 y=407 开始，第一排键帽内缩 8 pt。同期常规屏提示下沿与键盘相距 58 pt。见[尺寸对照](../../../output/i18n-20261213/wave64/258D/keyboard-zdcf.tsv)。本轮断言只在键盘收起后检查提示，不能证明编辑时可读。

[旧版和两种屏幕共 21 张原图](../../../output/i18n-20261213/wave14/review-252.html)，来自三次运行的 24 张截图，略去重复入口。[离线检查](../../../output/i18n-20261213/wave64/252D/gallery-check.log)核对原图可读、链接与四种浏览宽度。
