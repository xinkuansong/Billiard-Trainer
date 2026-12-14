# P2 · 每日清台入口与完成状态

2026-12-14 查阅，面向台湾繁中与美式落袋台球英语。[术语验收方法](../TERMINOLOGY.md) · [本轮记录](WAVE7.md)

## 先核对玩法和状态

[首页](../../../CuePhys/Features/Training/Views/TrainingHomeView.swift)根据当日草稿、完成记录和偏好选择入口状态与玩法。入口的训练目标、这一局的完成事实、是否一杆清台须分别表达。以[规则引擎](../../../CuePhys/Core/Rules/DailyClearanceRulesEngine.swift)的 judgeTrainingNine 和 judgeNineBreak 为例，未进球可以转到下一次上手。合法组合进 9、开球进 9 和稍后上手完成都可能记为完成。中八需按本模式的分组和黑八条件判定。首页显示今日已完成时，不保证台面已空，也不保证本人从开球连续进球。

| 编号与用途 | 简中 | 繁中候选 | 英语候选 | 回译时必须保留 |
|---|---|---|---|---|
| H01 入口 | 每日清台 | 每日清檯 | Daily Runout | 以清台为目标的每日练习，点按进入挑战 |
| H02 草稿 | 继续清台 | 繼續清檯 | Resume runout | 回到进行中的练习 |
| H03 当日完成 | 今日已清 | 今日已完成 | Done today | 有完成记录。不能擅自声称 Break and run 或 Table cleared |
| H04 玩法 | 中八 | 中式八號球 | Chinese 8-Ball | 说明变体。赛事名称 Heyball 另存检索词，不能暗示产品使用某比赛的整套规则 |
| H05 玩法 | 9 球 | 九號球 | 9-Ball | 完整九球架，不能借用八球分组规则 |
| H06 练习 | 4、5、6 球 | 4、5、6 顆球練習 | 4-ball drill、5-ball drill、6-ball drill | 台上目标球分别为 1–3、1–4、1–5 加 9 号球。数字指目标球总数，不能读成最终要打进 4、5、6 号或开伦四球 |

## 依据与取舍

- [科罗拉多州立大学托管的 Dr. Dave 术语表](https://billiards.colostate.edu/glossary/)分别定义 run out 与 break and run，另列 RDS 的全称 Runout Drill System。前者可以从已有局面开始，后者附带开球及连续上手的条件。连写 Runout 用于本产品练习名称。[WPA 赛事报道](https://wpapool.com/alcaide-is-dafabet-world-pool-masters-champion/)中 Alcaide 在对手防守后清台的段落可核对实际语境。两项资料均未规定这个产品名称。
- [臺北市政府教育局的柯秉中赛报](https://www.doe.gov.taipei/News_Content.aspx?n=B3DDF0458F0FFC11&s=C42FC140C4C7B59E&sms=72544237BBE4C5F6)在不同局分别描述黄金开球与防守后的一桿清檯。台湾文字取「檯」，首页入口省去对连续上手的限定。香港读者用字、台湾对中八玩法简称和「顆球練習」的自然度还需试读。
- [WPA 的 IHPA 介绍](https://wpapool.com/ihpa/)说明 Chinese 8-Ball 与 Heyball 的名称关系。内部玩法按用户能识别的描述显示，搜索别名暂未接入。简化球架用 drill 标明练习，依据是产品自身球号列表和规则分支。

## 验收方法

在未开始、草稿、当日完成三种状态下分别读按钮可见名、辅助名称、辅助提示和玩法。进入后对照原局、球号与上手次数。反例用第二次上手完成、组合进 9、开球进 9。读者若从首页推断「获得炸清」「自己打完所有球」或新开了一局，退回重写。术语调研和源代码核对已做，正式画面范围见本轮记录。独立技术审读、台湾和香港地区试读、各玩法与三种状态在实际设备上的组合仍待验。
