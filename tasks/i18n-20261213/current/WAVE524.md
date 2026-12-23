# 训练首页和计划列表的长标题

2026-12-18 · iPhone 16 模拟器，iOS 26.2，默认字号 · [原生页面前后对照](../../../output/i18n-20261213/wave64/488D/pages.html#plan-wrap) · [三语保存与查看历史](WAVE520.md)

## 实际问题和修改

[训练首页留白修订](../../ui-reviews/UR-20261217-home-scroll.md)已有简中浅色的空日程结果。本次补测了英文深色、繁中浅色，另用三语从今日安排展开「赛前热身」并进入旧记录详情。原始名称和记录保留。[ZDHW 三项测试通过](../../../output/i18n-20261213/wave14/review-zdhw/index.html)，末张计划能滚到悬浮按钮上方。但[英文原图](../../../output/i18n-20261213/wave14/review-zdhw/index.html#m0)中第 7、9、10 张计划标题出现了省略号，控件树仍显示全名。原测试没有覆盖这三张卡。

[共用卡片](../../../CuePhys/Core/Components/BTContentGridCard.swift)允许标题按内容换行，未传参数的调用仍限两行。[训练首页](../../../CuePhys/Features/Training/Views/TrainingHomeView.swift)和[从帮助进入的计划列表](../../../CuePhys/Features/Training/Views/PlanListView.swift)仅对英文官方计划取消行数上限，同行封面顶部对齐。简繁原行数、练习页预留高度、悬浮按钮和数据均未调整。未缩小字体或删词。

## 复验

[ZDHX 三项通过，零跳过](../../../output/i18n-20261213/wave14/review-zdhx/index.html)。[测试](../../../CuePhysUITests/CueLanguageUITests.swift#L1870)滚动到指定计划后，先截取原图，再按字号和可用宽度检查标题所需高度。以下高度来自[原生控件树](../../../output/i18n-20261213/wave64/524D/geometry.log)，单位 pt。只在首页采集了修订前的截图。

| 核对的英文全名 | 原首页卡高 | 现首页卡高 | 现计划列表卡高 |
|---|---:|---:|---:|
| Accuracy III · Shots with Sidespin | 206.5 | 226.8 | 226.3 |
| Position Play I · Short and One-Rail Routes | 206.2 | 226.5 | 226.0 |
| Position Play II · Multi-Rail Routes and Snake Drills | 206.2 | 226.5 | 226.0 |

两个入口下，图中均能读到 Sidespin、Routes 和 Snake Drills。实测[末张卡与悬浮按钮](../../../output/i18n-20261213/wave64/488D/pages.html#plan-end)间隔英文 44.1 pt、繁中 42.0 pt，均能点入动作选择器。途中卡片仍可经过悬浮按钮和标签栏下方。新断言未在所有机型、分屏和辅助字号逐一复跑。

## 版本和范围

- [离线 357 项与 UI 测试类型检查](../../../output/local-test-runs/30448cf988a94ba89afd07856d3babe0/evidence/command.log)通过。[简中 Release 模拟器构建](../../../output/i18n-20261213/wave64/524D/paired.log)与[ZDHX 内部测试](../../../output/i18n-20261213/wave64/524D/same-build.json)使用同一份 2e3d4f17183a 源码快照，5,161 项输入和 1,013 份 Swift 源文件。主包及实时活动仅声明简中，704 张原图、74 张缩略图，内部语言文件为零。两种配置分别构建，其他并行改动不在这份结论内。
- [ZDHW](../../../output/i18n-20261213/wave64/522D/zdhw-review.log)和[ZDHX](../../../output/i18n-20261213/wave64/524D/zdhx-review.log)共 27 对原图与控件树。保留原始验收包、截图、测试与构建摘要，用于追溯截断和复验。[ZDHW](../../../output/i18n-20261213/wave14/complete-zdhw.log)和[ZDHX](../../../output/i18n-20261213/wave14/complete-zdhx.log)受管工作区已归还。[选图页](../../../output/i18n-20261213/wave64/488D/pages.html)共 36 组 105 张原图，已核[四种浏览宽度](../../../output/i18n-20261213/wave64/488D/pages.log)。
- [跨版本原生 UI 记录](../../../output/i18n-20261213/evidence.html)累计 1,089 条，按方法、机型和系统分为 500 组，[最近一次通过 498 组](../../../output/i18n-20261213/wave64/468D/status.log)。仅反映已有用例。两组均为 iPhone 17 Pro、iOS 26.2 的[游客旧记录与登录恢复帮助](WAVE468.md#两项失败如何处理)。[两个受管名额](../../../output/i18n-20261213/wave64/524D/eligibility.log)分别为受保护设备及其他任务失败现场。同系统的 iPhone 17 和 17 Pro Max 已通过，原机型未复测。
- [逐语建议](WAVE496.md)不变。英繁保留内部开关，简中沿用正式配置。无需真人试读。设备实听、真实授权、跨设备恢复和[九项产品选择](HUMAN-ACCEPTANCE.md)单列，未改生产、商店或支付。
