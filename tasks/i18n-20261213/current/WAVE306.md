# 训练进度的原始杆位与大字核对

2026-12-17 · G2、T1 · [首轮计量](WAVE304.md) · [历史与分享](WAVE308.md)

## 分清杆位、重复组次与球形

[训练模型](../../../CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift)原先用分节中的行位置表示杆位。录入表在新增、删除后会保留真实杆位。两处读数因此可能指向不同的一杆。

- c060 防守原有八个杆位。删除第一组后，第一行仍是杆 2。顶部应为 Shot 2。若仅余杆 8 或手动追加杆 3，分别显示对应杆号，省去已失去意义的分母。
- [c022 直线推白球](../../../CuePhys/Resources/Drills/fundamentals/drill_c022.json)有两个球形。第一种同一杆练五组，第二种同一杆练两组。在第一个球形第二组应读 Layout 1 of 2 · Shot 1 · Set 2 of 5。仍按同球形、同位置的练习组计数。已删除的组不再计入分母。此处只修进度，是否把原本按球记录但无需进袋的练习统一改用中性词，见[人工清单](HUMAN-ACCEPTANCE.md)。
- c056 删除整个球形 1 后，沿用剩余球形的序号，不把球形 2 改称球形 1。已登记选项按 token 匹配。未从历史原文解析球形编号。走位链按遍序和链内杆位显示。
- c042 等手动改到不同模式的球形另列。未变更计分、目标、已记成绩或跨模式切换策略。

## 最大辅助字号

[首轮 SE 原图](../../../output/i18n-20261213/wave14/review-zddy/lesson-unit-drill_c065-en-large.png)中，两列各 153.5 pt。Success 被拆成两行，高 102.5 pt，Total 高 51.5 pt。读屏文字仍正确，输入框也都可以点。新增逐行检查输入框顶边、两列标题高度和文字边界。[计分表](../../../CuePhys/Core/Components/BTSetInputGrid.swift)优先给两个完整标题各自需要的宽度，空间不足时改成上下排。没有缩小字号。

[界面测试](../../../CuePhysUITests/CueLanguageUITests.swift)保留系统截图原件。新增针对该组画面的内容检查，去掉上下各六分之一后检查页面主体亮度，避免仅有状态栏的截图被误收。仅用于发现空帧，仍需检查实际文字。

## 原生进度证据

[常规屏删除前后六张原图](../../../output/i18n-20261213/wave64/302D/positions.html) · [逐项读数](../../../output/i18n-20261213/wave64/302D/positions.tsv) · [8 项测试与 7 组截图校验](../../../output/i18n-20261213/wave64/302D/verify-zddz.log) · [工作目录归还](../../../output/i18n-20261213/wave14/complete-zddz.log)。

iPhone 17 Pro 模拟器，iOS 26.2，402 pt 竖屏深色，Debug fff2b090e4df。由既有测试入口加载正式训练页，点按切换、首行更多菜单和删除。三项英文的实际顶栏变化如下。首行删除后使用新的待练行，保留未删行的杆位与球形。

| 动作 | 操作前 | 操作后 |
|---|---|---|
| 防守 | Shot 1 of 8 | Shot 2 |
| 直线推白球 | Layout 1 of 2 · Shot 1 · Set 1 of 5 | Layout 1 of 2 · Shot 1 · Set 1 of 4 |
| K 球不吃库 | Layout 1 of 3 · Shot 1 of 1 | Layout 2 · Shot 1 of 1 |

第七组为[简中单人练习补采](../../../output/i18n-20261213/wave14/review-zddz/lesson-unit-drill_c065-zh-Hans.png)。[主体像素检查](../../../output/i18n-20261213/wave64/302D/screens-zddz.tsv)与人工看图分开。模型另核三语、追加杆 3、删到只剩球形 3、重复型多球形和走位链。未在简繁中实际点按这三项删除操作，未动真实记录。

## 小屏宽度复验

[同机改前](../../../output/i18n-20261213/wave14/review-zddy/lesson-unit-drill_c065-en-large.png) · [改后](../../../output/i18n-20261213/wave14/review-zdea/lesson-unit-drill_c065-en-large.png) · [繁中大字](../../../output/i18n-20261213/wave14/review-zdea/lesson-unit-drill_c060-zh-Hant-large.png) · [逐行几何](../../../output/i18n-20261213/wave64/302D/check-fit.tsv)。SE 3、iOS 17.0、375 pt 竖屏深色、最大辅助字号，Debug 83bfa322db9f。

| 字段 | 原宽度 | 当前宽度 | 标题高度 | 两输入框顶边差 |
|---|---|---|---|---|
| Success 与 Total | 153.5 / 153.5 pt | 156 / 151 pt | 51.5 / 51.5 pt | 51 → 0 pt |
| 成功與總數 | 153.5 / 153.5 pt | 153.5 / 153.5 pt | 51.5 / 51.5 pt | 0 → 0 pt |

每个状态 8 行，列间隔均为 12 pt。首对输入框可命中。第二行以下的读数取自完整控件树。两列都能放下，未触发上下排的备用布局。没有将未拍到的窗口和设备计为通过。

## 补采记录

常规屏简中已由 ZDDZ 补齐。小屏繁中防守从[ZDDY 空帧](../../../output/i18n-20261213/wave14/review-zddy/lesson-unit-drill_c060-zh-Hant.png)到[ZDEA 淡入](../../../output/i18n-20261213/wave14/review-zdea/lesson-unit-drill_c060-zh-Hant.png)，都未作为最终视觉证据。针对这个状态等待主体连续两帧平均亮度相近后再取系统截图。[ZDEB 最终原图](../../../output/i18n-20261213/wave14/review-zdeb/lesson-unit-drill_c060-zh-Hant.png)与[测试结果和控件树摘要](../../../output/i18n-20261213/wave64/302D/verify-zdeb.log)核对通过。[两版 4,983 个文件比对](../../../output/i18n-20261213/wave64/302D/settled-delta.json)仅变更截图测试和测试角色规则，App 文件相同。[工作目录归还](../../../output/i18n-20261213/wave14/complete-zdeb.log)。

[计量三语对照](../../../output/i18n-20261213/wave64/302D/comparison.html)共 8 种状态，各列标设备、系统及批次。只读页面直接链接原始截图、控件树和测试摘要，保留错行和空帧的入口。不是同版候选的全量回归。
