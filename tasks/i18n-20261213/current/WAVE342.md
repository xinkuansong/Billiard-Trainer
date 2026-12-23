# 计划和编排的底部按钮

2026-12-17 · T2、G5 · FL-396 · [原始测量](WAVE336.md) · [界面验收](../UI-ACCEPTANCE.md) · [人工验收](HUMAN-ACCEPTANCE.md)

## 修改范围

[计划详情](../../../CuePhys/Features/Training/Views/PlanDetailView.swift)在辅助字号下用系统标题字体，省略装饰图标，复用[可换行主按钮](../../../CuePhys/Core/Components/BTButton.swift)。列表与按钮上下排列，末课无需依靠固定占位避让底部按钮。编排弹层复用同一套标签和样式。普通字号保留原图标、52 pt 高度与渐变。原生返回、课时、训练量、选择、订阅与保存逻辑均保留。

[原生用例](../../../CuePhysUITests/CueLanguageUITests.swift)从训练首页筛选入门，打开基本功。使用内存数据和模拟会员。先查第一阶段第一课，再滚至第三阶段第三课。第二课和第三课都有 c023，按所属课次和 8 × 12 核对最后一行。点击底部按钮宽度的 93% 处，打开编排，核对加入今日安排的文字、高度与可点状态，取消并返回原筛选。未提交新安排。平板在查看课时后先回竖屏，再执行末课和弹层检查。

## 构建核对

[本地未签名模拟器 Release](../../../output/local-test-runs/59b98143b1214ffd8cbbdca8f2e90c49/evidence/language.json)构建通过。主包和锁屏扩展仍只启用简中，试点文件为零，704 张精讲底图、74 张缩略图。受管工作目录已归还，原始结果保留。

[输入对照](../../../output/i18n-20261213/wave64/342D/paired.log)核对 1,006 个 Swift 文件，远端保留 FreePlayView 的编译适配。两台模拟器的 4,983 项输入完全相同，和 336D 相比只有计划详情、界面测试及测试规则三个文件变化。

## 复核方法

- [结果包与原图](../../../output/i18n-20261213/wave64/342D/review.py)按选择器和控件树核对。横屏以实际窗口宽高判断方向，不能只看原始附件的像素尺寸。
- [位置](../../../output/i18n-20261213/wave64/342D/measure.py)按设备逻辑点测量。首课的标题、状态、总分钟和专项分钟分别在对应视口取样。[可读性](../../../output/i18n-20261213/wave64/342D/readings.cjs)只覆盖上述文本。
- [按钮白色像素高度](../../../output/i18n-20261213/wave64/342D/buttons.cjs)取原图按钮框内 RGB 三通道均不低于 220 的像素，左右各略去 13 pt 圆角边缘，按垂直跨度折算。默认样式的图标也在此范围内。结果用于检查可见内容是否随字号变化，不能换算为字体大小，也不代表对比度验收。

## 首次修复的结果

[原生画面对照](../../../output/i18n-20261213/wave64/342D/compare.html) · [离线浏览](../../../output/i18n-20261213/wave64/342D/page.log) · [批次追踪](../../../output/i18n-20261213/wave64/342D/current/matrix.tsv)

| 模拟器 | 单项结果 | 截图和读数 |
|---|---|---|
| iPhone SE 第三代，17.0 | [3 项通过](../../../output/i18n-20261213/wave14/review-zdep/tests.json)，[原始结果](../../../output/i18n-20261213/wave14/remote-zdep/evidence/tests.xcresult) | [15 张原图](../../../output/i18n-20261213/wave14/review-zdep/index.html) · [位置](../../../output/i18n-20261213/wave64/342D/zdep-geometry.log) · [15 处读数](../../../output/i18n-20261213/wave64/342D/zdep-readings.log) · [按钮像素](../../../output/i18n-20261213/wave64/342D/zdep-ink.log) |
| iPad A16，26.2 | [5 项通过](../../../output/i18n-20261213/wave14/review-zdeo/tests.json)，[原始结果](../../../output/i18n-20261213/wave14/remote-zdeo/evidence/tests.xcresult) | [36 张原图](../../../output/i18n-20261213/wave14/review-zdeo/index.html)，繁中竖屏一组同位置 · [位置](../../../output/i18n-20261213/wave64/342D/zdeo-geometry.log) · [90 处读数](../../../output/i18n-20261213/wave64/342D/zdeo-readings.log) · [按钮像素](../../../output/i18n-20261213/wave64/342D/zdeo-ink.log) |

三语末课的 8 × 12 均在详情主按钮上方 56 pt，按钮本身高 79.5 pt，两个设备均能从按钮右端打开编排并取消返回。上述 105 处读数达到 4.5∶1。未接入的动作名可见简中回退。

**英文编排按钮视觉验收失败。** 两台设备的控件树都有完整英文，实际只显示到 sch…。截断与读数对比度属于不同检查项，操作用例虽均通过，英文弹层不能据此通过验收。[第二次修复](WAVE346.md)单列。
