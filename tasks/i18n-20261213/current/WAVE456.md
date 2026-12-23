# 简繁同形的计划动作名

[全库接入](WAVE454.md)后，直接比较显示名和原名会把有效的繁中译名当成缺稿。按正式计划的实际引用检查，[逐计划日志](../../../output/i18n-20261213/wave64/456D/plans.log)中有 9 个「计划、动作」组合，涉及 7 套计划和 7 个动作。

| 动作 | 计划 ID，省略 plan_ |
|---|---|
| 底袋小角度 | accuracy、accuracy3 |
| 防守 | advanced |
| 控力走位 | force |
| 中袋角度球、底袋中大角度 | intermediate |
| 四球走位 | positioning、positioning2 |
| 四球同袋走位 | positioning |

[CueDrillText](../../../CuePhys/Data/Services/CueDrillText.swift) 与 [CuePlanText](../../../CuePhys/Data/Services/CuePlanText.swift) 返回可选的当前译名。身份、原名、语言与内容版本都匹配时，即使字形相同也算可用。计划页按读取结果给出「簡中原文」标记。旧名称、错包、错语言不冒领译名，训练首页沿用相同规则。

[Swift 复验](../../../output/i18n-20261213/wave64/456D/plans.log)两种语言各核 12 套计划、129 节课、368 个字段和 365 处动作引用。非原名均拒绝。24 个改包反例均触发版本回退。[离线测试](../../../output/i18n-20261213/wave64/456D/offline.log)335 项通过。

## 原生结果

- [冻结输入与 Release](../../../output/i18n-20261213/wave64/456D/paired.log)匹配 5e608b03e163。主包和实时活动扩展仍为简中，未包含内部资源，704 张原图和 74 张缩略图。日志单列构建后继续修改的工作区文件。
- [iPhone 17 Pro、iOS 26.2 模拟器](../../../output/i18n-20261213/wave14/review-zdgt/index.html)4/4 通过。实际经训练首页打开准度 I 并展开第二阶段。[原图](../../../output/i18n-20261213/wave14/review-zdgt/plan-accuracy-same-title.png)可见「底袋小角度」和「2 種球形」，没有错误的简中标记。
- [跨批索引](../../../output/i18n-20261213/evidence.html)累计 1,006 条、457 组，最近通过 454 组。保留 177 条历史失败。[同机型复测条件](WAVE444.md)未满足的 3 组仍保留，不能据此计算全案完成率。
