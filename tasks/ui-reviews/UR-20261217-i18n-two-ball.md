# 三语小屏复验 · 两球得分、练习入口与额度

2026-12-17 · [修复过程与构建](../i18n-20261213/current/WAVE400.md) · [65 张 XCUITest 原图及控件树](../../output/i18n-20261213/wave14/review-zdfu/index.html)

iOS 17.0 模拟器，浅色、默认字号。首次与中途失败在 SE 第三代。复验在同尺寸 SE 第二代，快照 76c1ba05f720。横屏两球，竖屏练习和球理。仅判定此次数据和路径。

| 入口 | 对照与操作 | 观察和结论 |
|---|---|---|
| 两球练习 | [初版得分压球](../../output/i18n-20261213/wave14/review-zdfo/language-twoBall-free-en-result.png)、[中途简中重试按钮消失](../../output/i18n-20261213/wave14/review-zdfq/language-twoBall-free-zh-Hans-retry.png)、[修订后英文得分](../../output/i18n-20261213/wave14/review-zdfu/language-twoBall-free-en-result.png)、[简中重试](../../output/i18n-20261213/wave14/review-zdfu/language-twoBall-free-zh-Hans-retry.png)、[英文实点详情](../../output/i18n-20261213/wave14/review-zdfu/language-twoBall-free-en-details.png) | 三语提交、重试、再答后按钮全部可见。44 pt 点击区与滚动区域同步移动。[三颗球最小净距](../../output/i18n-20261213/wave14/review-zdfu/clearance.tsv) 3.84 pt，门槛 3 pt。 |
| 练习与球理 | 从风险决策进入安全球，再进风险决策，逐层返回[练习首页](../../output/i18n-20261213/wave14/review-zdfu/language-theory-nav-zh-Hant-back-practice.png) | 三语标题无省略，简繁两行，英文一行。相邻卡片纵向居中，中文短卡封面上沿略低，无重叠。未另改对齐方式。 |
| 练习筛选 | 选防守后输入[空格](../../output/i18n-20261213/wave14/review-zdfu/language-practice-home-en-blank.png)，追加[关键词](../../output/i18n-20261213/wave14/review-zdfu/language-practice-home-en-keyword.png)，再清除 | 三语仅在有实际关键词时提示改搜索，清除后仍选防守。 |
| 角度预测 | 末题提交并[再次打开](../../output/i18n-20261213/wave14/review-zdfu/language-quiz-limit-en-reopened.png) | 每日 20 题，提交时保留成绩。重进无题可答时没有引导答题。 |
| 场景卡 | [独立组件入口](../../output/i18n-20261213/wave14/review-zdfu/language-scene-allowance-en.png) | 三语 5 题。普通入口实际耗尽额度后的跳转另验。没有付款。 |

[原始结果](../../output/i18n-20261213/wave14/review-zdfu/summary.json)15/15 通过。第三代两项失败保留，其他球位、真机触控和 VoiceOver 另验。未评定地区读者或教练对术语的认可度。
