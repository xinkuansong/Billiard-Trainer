# 母球落袋后，下一杆能在哪里摆球

2026-12-16 · P2、F1、F2 · [每日清台入口 H01–H06](P2-WAVE7.md) · [验收方法](../TERMINOLOGY.md) · [提示播报与原生画面](WAVE294.md)

## 先分清发生了什么，再读裁决

[规则引擎](../../../CuePhys/Core/Rules/DailyClearanceRulesEngine.swift)的 ruleFoul 按母球进袋、母球离台、目标球离台和首碰等事实给出原因。foulRuling 更新上手次数和摆球范围。简中历史和事件里既有“白球”也有“母球”。[显示映射](../../../CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift)识别完整事件，分别生成原因、接下来谁打、能把母球放在哪里。保留定杆等教学中主动让母球进袋的原意，见[专项反例](P2-WAVE9.md)。

| 编号与条件 | 简中事件或提示 | 繁中候选 | 美式英语候选 | 复述时应能分清 |
|---|---|---|---|---|
| H07 母球进袋并判犯规 | 白球落袋、母球落袋 | 母球落袋 | Scratch | 进袋的是母球。打空、先碰错球也可能犯规，原因要另说 |
| H08 母球飞离桌面 | 白球离台 | 母球飛出檯面 | The cue ball left the table | 离台和入袋有不同的动作事实 |
| H09 球权转换 | 本次上手结束 | 這次上手結束 | Visit over | 此次上手结束，不能据此判断整局结束或已输球 |
| H10 一般自由球 | 自由球 | 自由球 | Ball in hand | 这条九球裁决允许在全台合法位置摆母球，仍要遵守首碰要求 |
| H11 限定摆位区 | 线后自由球 | 發球線後自由球 | Ball in hand behind the head string | 起始位置有限制。先按具体玩法核实是否还有限制出球方向的条件 |
| H12 指定首碰 | 应先碰 3 号球 | 應先碰 3 號球 | The 3 ball had to be hit first | 说的是第一颗碰到的球，不能读成一定要把 3 号打进袋 |

H07 对应 [multiScratch](multi-live.tsv)，H08 至 H12 对应[每日规则表](daily-rules.tsv)。H09 是练习的短提示，H12 的数字来自当次球局。术语来源支持动作概念，表中的完整句和标点由项目编写。

## 依据与分歧

- [WPA 规则 §2.17，第 13 页](https://www.wpapool.com/wp-content/uploads/2026/01/2026.01.02-WPA-Rules.pdf#page=13)用母球进袋界定 scratch。[§3.1，第 14 页](https://www.wpapool.com/wp-content/uploads/2026/01/2026.01.02-WPA-Rules.pdf#page=14)把进袋和离台放在一个犯规条目内。两者的处罚可能相同，讲解和练习反馈仍分别表达事实。
- [WPA §5.7，第 23 页](https://www.wpapool.com/wp-content/uploads/2026/01/2026.01.02-WPA-Rules.pdf#page=23)规定九球普通犯规后的球权和摆位。[§1.6，第 7 页](https://www.wpapool.com/wp-content/uploads/2026/01/2026.01.02-WPA-Rules.pdf#page=7)还说明有些项目及开球的摆位区有限制。WPA 用 above 描述该侧，[APA 英语规则手册第 17 页](https://media.poolplayers.com/TMRB/Rules-Booklet-English.pdf#page=17)有 behind 的美国联赛用例。产品用 behind 标明相对于开球线的位置，不能按屏幕旋转改成“画面上方”。具体哪一杆受限按 App 规则和当次裁决核对。
- [阳明交通大学发布的九号球赛规第四节](https://www.nycu.edu.tw/tainancampus/ch/app/news/doc?detailNo=1565569516572774400&module=headnews&type=s#page=1)采用「母球自由球」，并把母球进袋和飞出台面并列归入洗袋。这个用例支持台湾读者的摆球词汇，但用「洗袋」同时表示两种错误会丢失原因。繁中保留 H07、H08 两种写法。
- [香港桌球总会 2025 香港美式 9 号球公开赛须知第 1 节 d 项](https://www.hkbilliardsports.org.hk/wp-content/uploads/2025/06/2025-9-ball-Notice-to-Participants.pdf#page=1)使用「母球手中球」。这是一份赛事用例，不能据此认定所有香港球友都只用此词。台港先试读同一份繁中候选，香港读者若把「自由球」理解成可任选目标球，再单独比较「母球手中球」与动作说明。暂不统一替换。

## 复查和试读

[队列测试](check_table_notices.py)加入母球离台、1 至 9 号首碰、单球与多球重摆。三语[主树](../../../output/i18n-20261213/wave64/294D/terms-local.log)与[送测副本](../../../output/i18n-20261213/wave64/294D/terms-remote.log)各通过同一组 213 个样本，包含前批 174 个。重摆组合是格式测试输入，不作为赛事规则证据。未改动球权、计分、存储或现有译文。

首课八问后再做专项。先看目标语画面复述，记录球员习惯、地区和原话。请读者指认犯规的球、是否结束整局、下一杆能在哪里摆球。换成线后提示时请在同一张桌上指出范围。最后给首碰提示，问 3 号是否必须进袋。教练按实际规则和当次球局复核，误判犯规原因、球权、摆位或首碰要求时退回对应编号。读者答完再讨论短名。真机读屏的实际顺序和发音放在[独立清单](HUMAN-ACCEPTANCE.md)。

### 给读者的单语题面

[English](../../../output/i18n-20261213/wave64/338D/reader/rules-en.html) · [繁體中文](../../../output/i18n-20261213/wave64/338D/reader/rules-zh-Hant.html)。第一题保留原生完整画面，另三题仅引用实际提示文字，最后才问球房习惯。第二种摆位限制作为换规则后的独立问题。不要把它解释为当前九球画面的裁决。两地繁中分开收卷。答案留在读者本机，与首课八问独立。

[生成工具](rule_reader.py)校验具体语种的方法、测试回执、输入文件和截图摘要，并用整条提示核对控件树。采用 [ZDDT 五项通过的常规屏复测](../../../output/i18n-20261213/wave14/review-zddt/summary.json)。英文题面版本 0510fc9d9f6b2e1b，繁中版本 780fd2e93c6254ff，均已换用虚线处加强对比度的原图。[浏览器验证](../../../output/i18n-20261213/wave64/294D/browser-rules.log)在 375 和 1024 宽离线打开两份题面，用虚构输入核对下载的版本、语言和回答。该检查不计入真人反馈。
