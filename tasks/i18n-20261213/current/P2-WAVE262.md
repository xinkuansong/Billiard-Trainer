# 262D · 防守后能怎么解球

2026-12-16 · P2、Y7 · [术语规范](../TERMINOLOGY.md) · [灌球与撞开球堆](P2-WAVE38.md) · [首课收卷顺序](HUMAN-ACCEPTANCE.md)

## 先问这句话有没有规定走哪条路线

[APA 联赛手册](https://media.poolplayers.com/TMRB/Team-Manual-English.pdf#page=86)的 Kick Shot 词条要求母球先碰库，再碰目标球。[Dr. Dave 的术语表](https://drdavepoolinfo.com/glossary/)把 escape 放在如何应对防守或被挡住的局面中。前者说明打法，后者说明结果。只知道对方很会解球，还不能断言对方擅长某一条库线。核对碰库的是哪颗球和碰库时机，最后再选名词。

| 实际入口 | 本轮用词与判断 | 如果这样理解，应退回 |
|---|---|---|
| 翻袋工具、c054 和 c055 | bank shot。目标球经库入袋是本训练的要求，另见 [APA 的 Bank (Shot) 词条](https://media.poolplayers.com/TMRB/Team-Manual-English.pdf#page=84) | 要先让母球碰库才能打到 8 号 |
| 颗星解球工具 | kick shot。目标球前有指定的母球碰库顺序 | 只要最后打进袋都算成功 |
| 防守课的检查清单、对手能力 | escape，描述对手还能怎么解。未限定库数或路线 | 对手只能靠先碰库脱困 |
| 防守课的靠库段 | 前半段讲剩余的进攻与解球选择，后半段举 one-rail kick 为例 | 所有解球都只碰一库，或一库解球必然简单 |
| 球桌外观开关 | table sights。指台边标记。[WPA 器材建议第 6 节](https://www.wpapool.com/wp-content/uploads/2024/01/RECOMMENDED-EQUIPMENT-SPECIFICATIONS.pdf#page=2)允许圆形或菱形 | 开关会改变反弹面或替球手计算路线 |

## 繁中地区证据

- **台湾**　陈冠名《[台灣花式撞球史](https://ir.ntus.edu.tw/server/api/core/bitstreams/57251a51-abf4-4b11-a2a4-b7d015acace6/content#page=56)》的顆星一节与注 37 区分反弹面、瞄准标记和目标球借库入袋。[雲林科技大學撞球课第十二周](https://webapp.yuntech.edu.tw/CourPlan/981/9810343.html)并列「顆星」与「灌球」。沿用现有短名「灌球」，首次说明交代目標球碰庫後入袋。讲反弹面与刻度点时分别核对。
- **用字分歧**　[《撞球與科學》第六单元](https://www.ptivs.tn.edu.tw/ischool/wr/file/21/3070/11165628d2ca101988fce1b398773a29.pdf#page=88)把借库解球与另一项反弹角练习分别列出，后者写作「貫球」。该项没有完整动作定义，留作检索线索，不据此替换正文。
- **香港**　[香港桌球總會中式公开赛须知第 1 页 e 项](https://www.hkbilliardsports.org.hk/wp-content/uploads/2025/09/2025-Heyball-Open-Notice-to-Participants.pdf#page=1)使用「咕臣」描述开球后目标球碰到的部件。它能证明该赛事的反弹面称呼，无法确认香港美式教学对 bank、kick 或台边刻度的首选短名。[总会球例索引](https://www.hkbilliardsports.org.hk/hk/about-hkbscc/rules/)按项目分列，本次未能从其美式附件取得中文短名依据。保留当地独立复述，未新增地区语言包。

## 本次修改和验证

仅调整内部 [英文表](../../../CuePhys/Core/Localization/CueLanguagePilot.json)及[校对稿](theory-10.tsv)的五项。对照[旧文](../../../output/i18n-20261213/wave64/262D/previous.json)，`RailBody` 同时保留概括和一库例子，`PriorityBody`、`MissA` 核对容易脱困的机会，`Opponent` 和 `RightHide` 分别核对对手能力与可选路线。另两段明说库线的例子保留 kick。未改简中、繁中、练习规则、库数、历史或图片。

[检查程序](route_terms.py)从简中实现和双语资源读取 4,166 个键，匹配 [58 个待分辨语境](../../../output/i18n-20261213/wave64/262D/routes.tsv)。含难度「三顆星」与视线 losing sight 等反例。另逐条比对防守课 81 项和[练习链接](theory-links.tsv)1 项。匹配只覆盖列出的词形，分组用于提示复查，不能代替逐句专业审校。[单测](test_route_terms.py)涵盖将一般解球缩为 kick、删除一库例子、把标记误作库边、增加陌生用法与引导语过期。

[后续复核](WAVE266.md)发现对手能力段的末句与八球规则术语重名，已另行改为描述球位分布。

## 地区复核顺序

本项属于后续专项，首课八问保持原样。先让英语、台湾和香港读者独立说出对方还有哪些选择，再展示指定库数的练习并请其描述哪颗球先碰库。最后请其指出外观开关会隐藏什么。收完原话后才给出地区短名与对照解释。教练另核球种、合法首碰和入袋要求，结果分别留存。
