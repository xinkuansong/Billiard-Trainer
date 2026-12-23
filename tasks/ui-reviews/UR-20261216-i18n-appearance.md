# 通用设置、统计与首课训练的三语检查

2026-12-16 · [设置与统计](../i18n-20261213/current/WAVE274.md) · [训练](../i18n-20261213/current/WAVE276.md) · [修复前的尺寸](../../output/i18n-20261213/wave64/276D/baseline-before.tsv)

## iPhone SE 第三代 · iOS 17.0 模拟器

- [原通用设置](../../output/i18n-20261213/wave14/review-zdat/index.html#binding-general)三语均为 light。旧版胶囊视觉高度接近命中区高度，选中项 36 pt。原版[中文统计页](../../output/i18n-20261213/wave14/review-zdag/language-stats-month-zh-Hans.png)的月为 39 × 36 pt。
- [统计复核](../../output/i18n-20261213/wave14/review-zdcm/index.html#stats-month)以真实截图核对周、月、年。三语均横排，选中底色和文字没有截断或重叠。英文概览自动把分钟、组数移到天数下方，三语的日期和训练量对应。[27 个按钮尺寸](../../output/i18n-20261213/wave64/276D/zdcm-stats.tsv)均达 44 × 44 pt。上期为零时显示 +0% 沿用原行为，[口径待定](../i18n-20261213/current/HUMAN-ACCEPTANCE.md)。
- [设置首跑](../../output/i18n-20261213/wave14/review-zdcm/summary.json)保留四项失败，原因和原始树见设置记录。统计组通过不抵消设置组失败。
- [设置三语浅色](../../output/i18n-20261213/wave14/review-zdco/index.html#appearance-light)、[深色](../../output/i18n-20261213/wave14/review-zdco/index.html#appearance-dark)和[切回 2D](../../output/i18n-20261213/wave14/review-zdco/index.html#appearance-view)共九张。System default、Light、Dark 同排完整，英语帧率说明自然增高，返回按钮没有重复页面标题。简中首次进入前导显示「返回」，切换繁中、英语后显示系统箭头。滚动后首行有部分在导航栏上方，默认视角一行均完整。三语外观与帧率、2D/3D 共[42 条按钮记录](../../output/i18n-20261213/wave64/276D/zdco-settings.tsv)，最小 44.5 × 44 pt。
- [三语休息弹层](../../output/i18n-20261213/wave14/review-zdcp/index.html)标题、默认 60 秒、下方 120 秒和确认键可见。两项连续滚轮读值失败另记。[大字英语](../../output/i18n-20261213/wave14/review-zdcp/lesson-restUpdated-large-en.png)单位完整，但上方标题滚出。滚轮标题与确认键未增长，不能按辅助字号通过。

## iPhone 17 Pro · iOS 26.2 模拟器

- [浅色](../../output/i18n-20261213/wave14/review-zdcq/index.html#appearance-light)和[深色](../../output/i18n-20261213/wave14/review-zdcq/index.html#appearance-dark)外观和帧率选项均横排完整。三语返回均为系统箭头。英语说明占三行，未挤压下一节。
- [三语训练页](../../output/i18n-20261213/wave14/review-zdcq/index.html)的 120 秒均与设置按钮同排。英语 Success rate 自然换行。球台示意展开后显示预览和第一杆，回放按钮位于球台左下。英语大字号的 120 和 seconds 分行，标题与编辑键可见。
- 计时起点另见[前后计量](../i18n-20261213/current/WAVE280.md)。单看原图上合法的 0:09 无法证明计时连续。

## 小屏逐档复验

[英语和繁中](../../output/i18n-20261213/wave14/review-zdcr/index.html)五档确认后回显并在下次打开时读到上一档。英语 120 和 seconds 各一行，单词无断开，繁中单行。两语休息设置、数值与编辑操作在同一屏可见。计时与成功率按钮互不相交。

## 最小化恢复

[ZDCS 旧版](../../output/i18n-20261213/wave14/review-zdcs/index.html)在同一训练中从简中切到繁中，两个选项和球台均自行展开，120 秒仍在。该结果与[同包的组件宽度测量](../i18n-20261213/current/WAVE274.md)分别登记。

[ZDCT 小屏](../../output/i18n-20261213/wave14/review-zdct/index.html)切语两次后，收起控件仍是向下箭头，列仍隐藏。英语最大辅助字号标题在词间换行，数字和 seconds 单独成行，编辑键分离。简繁中「休息设置／休息設定」均完整。弹层标题、确认键随辅助字号增高，系统原生滚轮仍为原字号。控件名与 VoiceOver 实际发音分开判断。

[常规机同路径复验](../../output/i18n-20261213/wave14/review-zdcw/index.html)从简中切到繁中、英语，两个空方框与精简后的表头相符，示意未自行展开。与小屏分别在完成行核对 2/12 和每组时长。 [两机前后用时及边界](../i18n-20261213/current/WAVE280.md)。

## 休息滚轮连续操作

[旧版实测及复现](../i18n-20261213/current/WAVE282.md)分别记录常规机跳档与小屏未发出下一次点击。常规屏修订版[英语大字](../../output/i18n-20261213/wave14/review-zdcz/lesson-restLongest-large-en.png)标题和确认键放大，选中行单位完整。系统滚轮行未随标题等比例增长。[恢复后](../../output/i18n-20261213/wave14/review-zdcz/lesson-restResumed-en.png)休息时长和编辑键分开，两列未重新出现。VoiceOver 朗读和实际触摸仍待真机。

小屏修订版的[三语最大字号对照](../../output/i18n-20261213/wave64/276D/inspect-zdda-lesson-restLongest-large.png)显示标题、最长选项和确认键上下分离。[训练页对照](../../output/i18n-20261213/wave64/276D/inspect-zdda-lesson-restUpdated-large.png)中简繁中标题与数值各一行，英文各两行，Edit 单独排列。默认字号繁中重开 45 秒后继续操作至 120 秒，通过。[原图与树](../../output/i18n-20261213/wave14/review-zdda/index.html)。
