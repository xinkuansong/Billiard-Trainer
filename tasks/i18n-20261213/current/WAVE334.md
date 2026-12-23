# 计划详情的图文分区

2026-12-17 · T2、T3 · [状态栏首次复验](WAVE324.md) · [第二版标题压图](WAVE332.md)

[计划详情](../../../CuePhys/Features/Training/Views/PlanDetailView.swift)沿用辅助字号原有的上下布局。常规字号也把系列、标题、课数和预计时长放在封面下方，独立排在卡片底色上。图片使用既有 [BTPlanCover](../../../CuePhys/Core/Components/BTPlanCover.swift) 和[横版取景规则](../../../CuePhys/Core/DesignSystem/AtmosphereCatalog.swift)，高度 128 pt。照片不再承担文字背景。保留系统返回、标题换行、逐课安排、计时和原始封面文件。列表卡片未改。

[未签名模拟器 Release](../../../output/local-test-runs/4fe43a0af5134441a6083bf64717f1a9/evidence/language.json)的主包与扩展保持简中，试点文件为 0。保留 704 张精讲底图与 74 张缩略图。[冻结快照](../../../output/i18n-20261213/wave64/334D/paired.log)两台模拟器使用相同的 4,983 项输入，与前一版相比仅计划详情 Swift 和两份规则有变化。远端调试包保留既有 FreePlayView 编译适配。

## 实测方法

[系统栏](../../../output/i18n-20261213/wave64/334D/status.cjs)在基本功与准度Ⅰ各检查进入、滚出、回顶和退出，再检查三种语言的浅色及深色首课。每台 14 幅图，各取时间和右侧图标两个区域。用像素亮度分位数对比估值并核对原图。小屏右侧主要是电量。其余 6 幅核对英文从筛选到第三阶段第一课加入今日安排。

[控件位置](../../../output/i18n-20261213/wave64/334D/geometry.py)要求系列、标题、课时、周目标均在照片下方，文字行彼此分离。首课的状态、总时长和专项分钟应完整出现在操作条上方。[文字取样](../../../output/i18n-20261213/wave64/334D/readings.cjs)仅覆盖三语首张课卡至第二个动作前的完整文字和上方信息。检查页面原始 PNG 与控件树摘要后，用字框最常见颜色和对比度第 99 百分位估计。屏幕尺寸不同，可完整采到的文字数量不同。

[常规屏 20 张原图](../../../output/i18n-20261213/wave14/review-zdek/index.html) · iPhone 17 Pro，iOS 26.2，402 × 874 pt。[操作 4/4](../../../output/i18n-20261213/wave64/334D/zdek-review.log)，无跳过。三语浅深色的[116 处完整文字](../../../output/i18n-20261213/wave64/334D/zdek-readings.log)取样均达到 4.5∶1。标题、系列和时长在照片下方，英文阶段标题分两行。[专项分钟与底部操作的最小间隔](../../../output/i18n-20261213/wave64/334D/zdek-geometry.log)为 143 pt。浅深色位置一致。

[小屏 20 张原图](../../../output/i18n-20261213/wave14/review-zdel/index.html) · iPhone SE 第三代，iOS 17.0，375 × 667 pt。[操作 4/4](../../../output/i18n-20261213/wave64/334D/zdel-review.log)，无跳过。三语浅深色的[108 处完整文字](../../../output/i18n-20261213/wave64/334D/zdel-readings.log)取样均达到 4.5∶1。[专项分钟与底部操作间距](../../../output/i18n-20261213/wave64/334D/zdel-geometry.log)英文 20.5 pt，简中与繁中 81.5 pt。状态和总时长之间最少留有 8 pt。浅深色位置一致。

## FL-393 复验结论

[三语原图对照](../../../output/i18n-20261213/wave64/334D/compare.html) · [对照页四种宽度检查](../../../output/i18n-20261213/wave64/334D/page.log) · [系统栏前后读数](../../../output/i18n-20261213/wave64/334D/contrast.log)

浅色封面区的系统栏读数最低值从常规屏 1.04∶1、小屏 1.08∶1 提升到两台均为 18.82∶1。最终 28 张图的 56 处系统栏取样均通过。另在 12 张首课图中核对 224 个完整文字框。上述值是截图取样估算，只覆盖指定区域。照片、标题、系统栏现已分开。底部仍需滚动查看后续动作。英文未译动作和原文提示按回退规则保留。[页头与课卡估时差异](WAVE320.md)另列，未改计算。两台均为默认字号，当前版未覆盖 iPad、辅助大字、真机读屏或真实购买。

[常规结果包](../../../output/i18n-20261213/wave14/remote-zdek/evidence/tests.xcresult) · [小屏结果包](../../../output/i18n-20261213/wave14/remote-zdel/evidence/tests.xcresult) · [常规归还](../../../output/i18n-20261213/wave14/complete-zdek.log) · [小屏归还](../../../output/i18n-20261213/wave14/complete-zdel.log) · [临时副本核验](../../../output/i18n-20261213/wave64/334D/returned.log) · [56 批跟踪](../../../output/i18n-20261213/wave64/334D/current/matrix.tsv) · [人工验收](HUMAN-ACCEPTANCE.md)
