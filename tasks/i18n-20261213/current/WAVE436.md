# 清台五步流程与小屏风险表

[速查入口原始点按](WAVE386.md)已经核对十一处目的页。常规屏[五步流程控件树](../../../output/i18n-20261213/wave14/review-zbp/routine-en-totals-tree.txt)中风险表位于截图外，末列部分文字超出横向可视区。因此本批单独从练习的策略分组打开速查，在第二代 iPhone SE 模拟器上检查五个标题和风险表的横向滚动。

[原生测试](../../../CuePhysUITests/V30W4TheoryPageUITests.swift)沿用速查入口，逐步查标题与实际位置，点入前和返回后核入口坐标。[表格核对](../../../output/i18n-20261213/wave64/436D/risk.py)按冻结文本检查每个表头、行名及同一行的判断条件。单个截图未覆盖的内容须在真实滑动后另有完整画面。

## 先看旧版页面

[第二代 iPhone SE、iOS 17.0 三语原图](../../../output/i18n-20261213/wave14/review-zdgk/index.html)，竖屏 375 × 667 pt，默认字号。3 个方法均通过，共 30 对图和控件树。分别检查五个步骤标题、风险表两端和回到速查的原位置。可视区宽 311 pt，表体宽 432 pt，实测横向滑移 121 pt。每语 3 个表头、4 个行名和 12 个判断条件分两端可见，滑回后位置还原。[57 项文字与位置](../../../output/i18n-20261213/wave64/436D/zdgk-risk.tsv)未发现错列或错行。单端仍会裁去另一端的内容。

看图时发现原断言未覆盖的问题。[英文](../../../output/i18n-20261213/wave14/review-zdgk/routine-en-risk-first.png)和[繁中](../../../output/i18n-20261213/wave14/review-zdgk/routine-zh-Hant-risk-first.png)的正文要求三问，下面却列出四项。[简中](../../../output/i18n-20261213/wave14/review-zdgk/routine-zh-Hans-risk-first.png)也把遮挡风险排在编号 4。故在[主批进度](../../../output/i18n-20261213/wave64/436D/current/matrix.tsv)中保留 Y1 待核，[后续修正与复验](WAVE442.md)另记。
