# 角度训练统计的时间筛选

**后续实测**　[同机对照与统计筛选](WAVE510.md)已补齐，下方的排队状态保留原记录。

2026-12-18 · H2 · [引导图和图注](WAVE506.md) · [三语验收](../UI-ACCEPTANCE.md) · [另列的本人操作及产品事项](HUMAN-ACCEPTANCE.md)

## 球员会看到什么

在「记录 → 统计 → 角度训练」里，过滤条件从这次读取时间向前推算。比如 3 月 1 日看近一周，2 月底的答题也会纳入。旧简中写「本周」「本月」，容易让人以为从周一或当月 1 日起算。

| 时段 | 简体中文 | 繁體中文 | English |
|---|---|---|---|
| 向前 7 天 | 近一周 | 近一週 | 1 week |
| 向前 1 个日历月 | 近一个月 | 近一個月 | 1 month |
| 不限起点 | 全部 | 全部期間 | All time |

只改[简中显示](../../../CuePhys/Core/Localization/CueLanguage.swift#L2576)和[繁中显示](../../../CuePhys/Core/Localization/CueLanguagePilot.json#L1268)。[切换控件](../../../CuePhys/Features/AngleTraining/Views/AngleHistorySection.swift#L59)已单独绑定显示名称。[原始枚举值](../../../CuePhys/Features/AngleTraining/ViewModels/AngleHistoryViewModel.swift#L4)、账户、训练日、计分和训练首页的自然周口径均保持原样。

## 依据与验证

- [统计读取](../../../CuePhys/Features/AngleTraining/ViewModels/AngleHistoryViewModel.swift#L42)和[旧内存筛选](../../../CuePhys/Features/AngleTraining/ViewModels/AngleHistoryViewModel.swift#L131)都按日历减 7 天或 1 个月。[记录过滤](../../../CuePhys/Data/Services/TrainingAnalyticsRead.swift#L81)包含起点。按月不能换算成固定 30 天。
- [简中旧图](../../../output/i18n-20261213/wave14/review-zb/language-angles-zh-Hans.png)、[繁中旧图](../../../output/i18n-20261213/wave14/review-zb/language-angles-zh-Hant.png)和[英文旧图](../../../output/i18n-20261213/wave14/review-zb/language-angles-en.png)来自 iPhone SE 第三代、iOS 17.0 模拟器。[六幅原图与控件记录](../../../output/i18n-20261213/wave64/508D/old.log)都可核验，两个时段按钮当时报告高度 19.5 pt。当前[通用组件](../../../CuePhys/Core/Components/BTSegmentedTab.swift#L56)已有最小 44 pt 和矩形点击区，尚待本页实测。旧版用例没有点按这两个按钮。
- [原标签反例](../../../output/i18n-20261213/wave64/508D/before.log)被拒绝。本轮[343 项离线测试通过](../../../output/i18n-20261213/wave64/508D/without-export.log)，含按钮选中、尺寸和重叠的[检查器反例](test_angle_periods.py)，不含需编译的精讲导出组。新增 Swift 用例已[解析语法](../../../output/i18n-20261213/wave64/508D/parse.log)，未计作编译或实测通过。
- [新增日期用例](../../../CuePhysTests/TrainingAnalyticsReadTests.swift#L21)以北京时间 2024 年 3 月 31 日 17 时 25 分为终点，周、月的预期起点分别为 3 月 24 日、2 月 29 日的同一时刻。[三个原生用例](../../../CuePhysUITests/CueLanguageUITests.swift#L3547)分别核对每个语言的时段文字，实际点按、检查选中态并取得截图。在[复核脚本](check_angle_periods.py)中进一步核对原图摘要、可见范围和点击区。

## 复验进度

在提交修订版前，将时段检查和引导页复验[合入同一份候选](../../../output/i18n-20261213/wave64/508D/join.log)。691114781566 与上版 8709c52f7e40 之间的[差异](../../../output/i18n-20261213/wave64/508D/period.diff)仅含两个简中和两个繁中时段值及两份测试文件。[引导页 30 项输入](../../../output/i18n-20261213/wave64/508D/inputs.log)与当前工作区一致。旧版的引导截图不能代替本次复验。

截至 05 时 25 分，对照版 1350 仍在队列中。修订版的[150 次提交前容量检查](../../../output/i18n-20261213/wave64/506D/free.log)已经结束，最高 12,113,868 KiB，低于队列启动所需的 12,582,912 KiB。修订版尚未入队。暂不更新 484/486 组的跨批结果。原机型两项帮助回归、真机与本人操作、最近简中 Release 仍单列。
