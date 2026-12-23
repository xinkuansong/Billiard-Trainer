# 计划详情的辅助字号和 iPad 方向

2026-12-17 · T2 · [界面规范](../UI-ACCEPTANCE.md) · [默认字号两种手机](WAVE334.md) · [本次测试代码](../../../CuePhysUITests/CueLanguageUITests.swift)

## 范围

从原生训练首页筛选入门，打开基本功第一阶段第一课。测试使用内存库、模拟会员、语言试点和指定外观。首课试读的计分与技术审校仍按[人工清单](HUMAN-ACCEPTANCE.md)执行。本次不改时长计算、开场与复盘规则，也不改变正式语言开关。

[快照差异](../../../output/i18n-20261213/wave64/336D/scope.log)对照 334D。应用、计划资源和工程配置一致，变更为测试代码和一条复核规范。Mac mini 上继续沿用 FreePlayView 的编译适配。iPad A16 和 iPhone SE 第三代的[平板清单](../../../output/i18n-20261213/wave14/selectors-zdem)与[手机清单](../../../output/i18n-20261213/wave14/selectors-zden)均按方法执行，分别归档。当前验证聚焦计划详情，未操作球桌。

## 复核方法

- 默认字号在 iPad 竖屏进入，转为横屏，回到竖屏，分别采浅深色。每种语言核对首课状态、总时长和专项时长。手机默认字号使用 334D 的原始画面。
- 最大辅助字号通过启动参数请求 Accessibility XXXL，三语均用深色。真实界面应将状态和总时长纵向排列，专项时长独立显示。分别保留封面、总时长和专项时长画面。需要时向下滚动。若读数已完整显示则留在同一位置。平板在同一详情页旋转及复原，按原生返回按钮后核对原筛选仍处于选中状态。
- [原始结果核查](../../../output/i18n-20261213/wave64/336D/review.py)核对任务、快照、选择器、截图及控件树配对。[窗口测量](../../../output/i18n-20261213/wave64/336D/measure.py)按实际主窗口的逻辑点数核对方向、可见位置、读数与底部操作间距。[像素取样](../../../output/i18n-20261213/wave64/336D/readings.cjs)对控件文字区域使用最常见底色与对比度第 99 百分位估算，配合实际图像复核。该方法不能代替真机读屏和手势体验。

## 实测与发现

[修复前的原图对照](../../../output/i18n-20261213/wave64/336D/compare.html) · [四种浏览宽度](../../../output/i18n-20261213/wave64/336D/page.log) · [批次追踪](../../../output/i18n-20261213/wave64/336D/current/matrix.tsv)

| 模拟器 | 原件与测试 | 读数和画面 |
|---|---|---|
| iPad A16，26.2，820 × 1180 pt，双向 | [5 项通过](../../../output/i18n-20261213/wave14/review-zdem/tests.json)，[结果包](../../../output/i18n-20261213/wave14/remote-zdem/evidence/tests.xcresult) | [30 张图](../../../output/i18n-20261213/wave14/review-zdem/index.html)中繁中竖屏封面和总时长同一滚动位置，29 张不同。[课时与标题等 90 处](../../../output/i18n-20261213/wave64/336D/zdem-readings.log)达到 4.5∶1。最大辅助字号横屏[专项分钟与按钮最小间距](../../../output/i18n-20261213/wave64/336D/zdem-geometry.log)为 14.5 pt。 |
| iPhone SE 第三代，17.0，375 × 667 pt | [3 项通过](../../../output/i18n-20261213/wave14/review-zden/tests.json)，[结果包](../../../output/i18n-20261213/wave14/remote-zden/evidence/tests.xcresult) | [9 张原图](../../../output/i18n-20261213/wave14/review-zden/index.html)。[15 处](../../../output/i18n-20261213/wave64/336D/zden-readings.log)达到 4.5∶1。[专项分钟与按钮间距](../../../output/i18n-20261213/wave64/336D/zden-geometry.log)最小为繁中 13.5 pt。 |

两台均未跳过。基准图中的课时文字框在最大辅助字号达到 51.5 pt，但编排按钮仍高 52 pt，文字、图标合计可见高度只有约 17–18 pt。可对照[英文手机](../../../output/i18n-20261213/wave14/review-zden/lesson-planAX-en-tall-phase.png)和[英文平板](../../../output/i18n-20261213/wave14/review-zdem/lesson-planAX-en-wide-phase.png)。英文页首阶段还有未接入试点的动作名沿用简中，仅核对课时。这一阶段没有验收底部按钮的字号和末行。按 FL-396 另行[修复和复验](WAVE342.md)。
