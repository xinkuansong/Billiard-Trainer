# 236D · 图片清单错误时，用户实际能看到什么

2026-12-16 · [三批原图对照](../../../output/i18n-20261213/wave14/review-236.html) · [本批 16 张截图和控件树](../../../output/i18n-20261213/wave14/review-zdbs/index.html) · [三语测试回执](../../../output/i18n-20261213/wave64/236D/events.tsv) · [人工验收](HUMAN-ACCEPTANCE.md)

## 故障限定在隔离副本

在[错版复验通过的包](WAVE232.md)基础上，仅给测试副本追加[界面用例](X1StaleGuideUITests.swift)，没有删图。与修复后的单测包逐文件核对，唯一差异是界面测试文件。实包仍有相同的 704 张图，使用旧版 44 项图片清单，和程序要求的清单摘要不同。[资源核验](../../../output/i18n-20261213/wave64/236D/stale-zdbs.json)及[拒绝记录](../../../output/i18n-20261213/wave64/236D/reject-zdbs.log)。安装包检查正确拒绝该版本。模拟器里继续用它检验防错行为，不会进入发布流程。

## iPhone SE 3、iOS 17.0、c9df4df1f7

从首页课表进入初级计划第三阶段第一课，暂停计时，打开定杆精讲。三语 3/3 均通过。简中无额外说明，繁中和英文先按界面语言提示本篇使用简体中文。标题、指导、图注及打点和速度整课回退，缺图提示与关闭按钮随界面语言变化。

| 界面 | 打开精讲 | 第一杆 | 返回后 |
|---|---|---|---|
| 简中 | [定杆停点](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleTop-zh-Hans.png) | [配图暂缺](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleFirst-zh-Hans.png) | [继续计时](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleReturn-zh-Hans.png) |
| 繁中 | [回退说明](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleTop-zh-Hant.png) | [暫無配圖](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleFirst-zh-Hant.png) | [繼續計時](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleReturn-zh-Hant.png) |
| 英文 | [回退说明](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleTop-en.png) | [Image unavailable](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleFirst-en.png) | [Resume timer](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleReturn-en.png) |

初始图、第一杆分别点击占位，未出现图集页码。第一杆低 33%、中力 2.2 m/s 可读，关闭精讲后原组号未变、计时仍暂停。此批核对弹层关闭，左上返回箭头另见[动作详情精讲](WAVE234.md)与[原有动作库入口](WAVE210.md)。

## 汇总边界

[56 批追踪](../../../output/i18n-20261213/wave64/234D/current/matrix.tsv)有 53 批局部界面证据、1 批局部单元、2 批静态。映射无遗漏。按[页面索引](../../../output/i18n-20261213/evidence.html)的用例、机型、系统与隔离场景去重，最近结果 314/315 组通过，未过的是 [4C 旧基线](WAVE196.md)。其中全库底图和错版各自分组，成功不会覆盖常规包失败。界面索引不计原生单测，[修复前后原始失败与通过](WAVE232.md)均保留。此数字不表示完成率，M1 约 95%，全案约 19%，仍按原工时估算。

[工具检查](../../../output/i18n-20261213/wave64/234D/offline-tests.log)与[索引检查](../../../output/i18n-20261213/wave64/234D/index-test.log)单列。正常与故障各批合计新增 54 对截图和控件树。此次未改动翻译登记范围、正式发布配置、训练写入和真实身份。

## 英文控件树复核

[本次三包的命中明细](../../../output/i18n-20261213/wave64/236D/english.tsv)按设备与控件分列。全库和常规包中与窗口相交的汉字命中分别有 184、130 次，包括系统提供的图标名、滚动条、表单控制柄以及下层未登记课程的中文名称。「准度Ⅰ·近中台」仍可在底层计划卡的辅助标签中查到，带有简中说明，属于尚未登记正文的计划。故障包另有 175 次，含精讲主动回退的原文。与窗口相交不代表实际露出或会读出，真机焦点与读屏另验。上述数据只针对当前截图，不能推出全应用英文覆盖率。

[对照页自检](../../../output/i18n-20261213/wave64/236D/gallery.log)覆盖 320、375、820 和 1200 像素窗口，核对 37 张原图解码、链接、锚点和横向溢出。窗口宽度是查看报告的环境，与 App 模拟器的测试尺寸分开。
