# 碰库用词自审与回归

2026-12-18 · [术语主表](../TERMINOLOGY.md) · [此前地区资料](P2-WAVE262.md) · [实际练习题与回放](WAVE298.md)

## 先复述，再对照

本次由模型审校。先从英繁文本还原球员要做的动作，再核简中题目、计分条件与来源。地区教学用例只说明该用法存在。

| 看到的词 | 玩家应能复述 | 容易误解的边界 |
|---|---|---|
| 灌球練習 / Bank shot practice | 先打目标球，让目标球按题目指定的顺序碰库，进入标记袋口。 | [APA 手册 Bank (Shot)，PDF 84 页](https://media.poolplayers.com/TMRB/Team-Manual-English.pdf#page=84)明确了碰库的球。指定库序、袋口与计分取自[本练习](rail-practice.tsv)。[云科大第十二周课纲](https://webapp.yuntech.edu.tw/CourPlan/981/9810343.html)有「灌球」用例，课纲本身没有定义完整路线。 |
| 母球碰庫解球 / Kick shot | 母球先按题目要求碰库，再碰目标球。 | [APA 手册 Kick Shot，PDF 86 页](https://media.poolplayers.com/TMRB/Team-Manual-English.pdf#page=86)限定先后关系。先打到目标球与碰球后两球都未再碰库，分别对应[两种不同的犯规](../../../CuePhys/Features/KickPractice/KickPracticeView.swift#L218)。后者是这道练习的判题条件。 |
| 解球路線 / escapes | 判断对手如何解围。若正文指定母球先借一库，再用 one-rail kick。 | [防守课](P2-WAVE262.md)中，强行指定走库会减少原题允许的路线。 |
| 顯示球檯刻度點 / Show table sights | 切换台边瞄准标记的可见性。 | [WPA 器材建议第 6 节](https://www.wpapool.com/wp-content/uploads/2024/01/RECOMMENDED-EQUIPMENT-SPECIFICATIONS.pdf#page=2)区分台边、反弹面和标记，标记可以是圆形或菱形。[设置](../../../CuePhys/Features/Profile/Views/SettingsView.swift#L448)只切换标记。 |
| 定桿停點 / stop shot，碰球時沒有前後旋 / stun | 对正直球时核母球能否停住。有切角时仍要看两球的出射方向。 | 对照 Dr. Dave 的 [stop](https://drdavepoolinfo.com/faq/stun/stop/) 和 [stun](https://drdavepoolinfo.com/faq/stun/shot/)。看碰球瞬间的前后旋。杆头打在中心下方不能单独证明回拉，途中滑动也不足以证明碰球时无前后旋。[球理复述及反例](P2-WAVE470.md) |

**末库的例外**　英文设置说明提醒留意题目中的可选标记。简繁的设置说明只概述顺序。[出题状态](../../../CuePhys/Features/KickPractice/KickPracticeRecord.swift#L23)按库数区分，单库必须命中指定库，多库按序完成前面的库后允许略过末库。三语均在[实际题目](../../../CuePhys/Features/KickPractice/KickPracticeView.swift#L206)区分单库、两库与多库。翻袋练习仍须依次经过全部指定库。保留原规则和历史值。

## 如何防止回退

[原检查的四个反例](../../../output/i18n-20261213/wave64/502D/prior.log)中，替换后仍能搜到关键词，漏过了练习名写反、碰库的球写反和犯规原因互换。[检查程序](route_terms.py)将短标签和 12 条已审文案分开比对，并把不含解球关键词的七个题目及提示纳入。更新判据时需先对照本页的球、顺序和达标条件。

[三语对照](../../../output/i18n-20261213/wave64/502D/routes.tsv)从 4,175 个键列出 65 个语境，包含与球路无关的难度星级和视线。另核 11 处开放球局和防守课 82 项。[7 项自动化测试](../../../output/i18n-20261213/wave64/502D/tests.log)通过。这一轮修改验收和术语表，沿用已核实的页面文案与判题逻辑。
