# 最少加塞原则的两个问题分别去哪里

2026-12-17 · Y0、Y7、A3 · [改前三语原图](../../../output/i18n-20261213/wave14/review-zdgh/index.html) · [上一轮理论目录和互链核对](WAVE386.md)

## 复现和处理

在练习的控球分组打开「最少加塞原则」，滚到页末。第二代 iPhone SE 模拟器 iOS 17.0 上，简中、繁中、英文的前两个入口都打开了旋转页。第二个问题问的是如何针对母球初始偏移、弧线和目标球偏转修正瞄准。旧版[英文入口](../../../output/i18n-20261213/wave14/review-zdgh/language-spin-route-en-adjust-link.png)显示 Cue ball spin，[打开后的第一段](../../../output/i18n-20261213/wave14/review-zdgh/language-spin-route-en-adjust-open.png)又把读者指向 Aiming adjustments。

[页末入口](../../../CuePhys/Features/AngleTraining/Theory/TheoryT09View.swift)保留第一行的原有练习。第二行沿用三语问题，复用练习首页的目的页标题，直接打开[瞄准修正](../../../CuePhys/Features/AngleTraining/Views/AimingCorrectionView.swift)。两个入口都可免费访问。未改专业表述、图解或访问规则。

| 语言 | 第一行到达 | 第二行到达 |
|---|---|---|
| 简体中文 | 旋转与加塞 | 瞄准修正 |
| 繁體中文 | 旋轉與加塞 | 瞄準修正 |
| English | Cue ball spin | Aiming adjustments |

## 核对方法

- [路由检查](check_theory_routes.py)从实际 Swift 调用读取目的页、标题和说明，执行语言表取值及路由权限。覆盖 38 处固定正文互链、13 处练习入口。每语 5 处要求会员。速查动态生成的十一条和目录另见上轮。旧版[命中错链](../../../output/i18n-20261213/wave64/434D/red.log)，对照[修订前](../../../output/i18n-20261213/wave64/434D/routes.tsv)和[修订后](../../../output/i18n-20261213/wave64/434D/after.tsv)，[仅 3 条变化](../../../output/i18n-20261213/wave64/434D/delta.log)。其余 150 条对照一致。未声称全部入口都实点过。
- [反例](test_theory_routes.py)覆盖落到另一篇有效文章、说明错配、目的视图调换、标题错误、同页两个入口分流及未识别的链接写法。[离线测试](../../../output/i18n-20261213/wave64/434D/offline.log)332 项通过。
- [原生回归用例](../../../CuePhysUITests/V30W1TheoryPageUITests.swift)分别检查两个入口的可点性、名称、目标导航栏和首段标题，第二行另查完整问句。每次用系统返回键回到原文页末。旧版 ZDGH 专用于复现，保留 [18 张原图及控件树摘要](../../../output/i18n-20261213/wave14/review-zdgh/frames.json)，不计入修订版通过数。

## 正式配置边界

[本机模拟器 Release 构建](../../../output/local-test-runs/1c023bf4cba44301924a127b1a27b164/evidence/build.log)及[包内检查](../../../output/local-test-runs/1c023bf4cba44301924a127b1a27b164/evidence/language.json)通过。[与 Debug 输入核对](../../../output/i18n-20261213/wave64/434D/paired.log)采用快照 e2801210e36d，4,998 个输入、1,013 个 Swift 文件一致。生成对照时工作区另有五步流程测试变动。主程序和实时活动扩展仍为简中，试点文件 0，教学图 704 张、缩略图 74 张。未操作商店、签名分发或变更发布语种。

## 小屏原生实测

[ZDGI 原图与控件树](../../../output/i18n-20261213/wave14/review-zdgi/index.html)对应第二代 iPhone SE、iOS 17.0，375 × 667 pt，默认字号、浅色、竖屏。三语各执行两次进入和返回。入口、目的页和返回各留一帧，共 18 对。旋转问题保持原页，瞄准问题依次打开瞄准修正、瞄準修正、Aiming adjustments。三语第二行高度为 50.5、65、65 pt。控件坐标与点按前一致。

[本批 6 项结果](../../../output/i18n-20261213/wave14/review-zdgi/tests.json)均通过，包含上述 1 项三语 UI 回归和 [432D](WAVE432.md) 的 5 项检索与读取单测。检索单测含只扩展一语、只登记插图、独立计划引用、失效资源和用户改名。本批未接入新的教学内容。

## 常规屏与两机对照

[iPhone 17 Pro，iOS 26.2](../../../output/i18n-20261213/wave14/review-zdgj/index.html)使用相同快照，402 × 874 pt。1 项 UI 回归通过，另留 18 对原图和控件树。两种尺寸共 12 次进入和返回，[实测边界](../../../output/i18n-20261213/wave64/434D/position.log)均在窗口内，返回后仍停在点入位置。[前后及两尺寸原图](../../../output/i18n-20261213/wave64/434D/comparison.html)按语言和点按阶段分列。

[局部界面审查](../../ui-reviews/UR-20261217-i18n-sidespin-links.md) · [两机结果和旧失败](../../../output/i18n-20261213/wave64/434D/refresh.log) · [56 批跟踪](../../../output/i18n-20261213/wave64/434D/current/matrix.tsv)。跨批 991 条 UI 结果，447 个用例与机型系统组合中 445 组最近通过。保留第三代 SE 两球练习两项待复测。本批没有真机 VoiceOver、深色或大字号实测，地区试读及技术审校继续单列。
