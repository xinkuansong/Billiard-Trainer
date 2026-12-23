# 英文编排按钮的末词

2026-12-17 · T2、G5 · FL-396 · [首次修复](WAVE342.md) · [验收规范](../UI-ACCEPTANCE.md)

## 截断复现

在 iPhone SE 第三代、iOS 17.0、最大辅助字号下打开基本功的编排弹层。按钮可点，且[控件树](../../../output/i18n-20261213/wave14/review-zdep/lesson-planAX-en-arrange-tree.txt)为完整的 Add to today’s schedule。[原图](../../../output/i18n-20261213/wave14/review-zdep/lesson-planAX-en-arrange.png)第二行只显示到 sch…。按钮虽已从 52 pt 增至 141.5 pt，仍少了一行。[iPad 竖屏](../../../output/i18n-20261213/wave14/review-zdeo/lesson-planAX-en-arrange.png)的弹层宽 580 pt，按钮宽 548 pt，也在同一个词截断。旧测试只检查高度是否增加以及控件名是否完整，未能发现截断。

[计划详情的辅助字号标签](../../../CuePhys/Features/Training/Views/PlanDetailView.swift)允许任意行数，在给定宽度下使用文字所需的完整高度。保留现有英文、中文、字号、样式和按钮操作。[原生测试](../../../CuePhysUITests/CueLanguageUITests.swift)以最大辅助字号下的系统标题字体和实测按钮宽度，使用不限制行数的 UILabel 求出文字所需的高度，作为按钮高度下界。测量前先保留实际画面。

[截图检查](../../../output/i18n-20261213/wave64/346D/check-lines.cjs)针对这一尺寸、字号和文案，在主按钮区域按白色字形分行。[旧图复现](../../../output/i18n-20261213/wave64/346D/before.log)检测到两行。该方法仅辅助定位问题，文字是否完整还要核对原图。

## 第二次复验仍未通过

[iPhone SE 第三代](../../../output/i18n-20261213/wave14/review-zdeq/index.html)和[iPad A16](../../../output/i18n-20261213/wave14/review-zder/index.html)在同一[代码版本](../../../output/i18n-20261213/wave64/346D/paired.log)各通过 3 个操作用例。两批[手机](../../../output/i18n-20261213/wave14/remote-zdeq/evidence/tests.xcresult)与[平板原件](../../../output/i18n-20261213/wave14/remote-zder/evidence/tests.xcresult)保留。未签名模拟器 [Release](../../../output/local-test-runs/8741502d88cc43b5a595e311fe669bc8/evidence/language.json)构建通过，未带试点文件。

[两台设备的原图对照](../../../output/i18n-20261213/wave64/346D/compare.html)可见相同截断。限制行数和高度的调整未解决问题。实测[小屏行数](../../../output/i18n-20261213/wave64/346D/after.log)仍为两行，两个按钮都高 141.5 pt。用 UILabel 做的高度估算在两台上均未拦下截断，不能替代实际渲染。后续改用[训练首页短标题](WAVE348.md)并单独复验。
