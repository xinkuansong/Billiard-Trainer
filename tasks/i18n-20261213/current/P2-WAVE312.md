# 直线推白球的课名、杆法与计分

**2026-12-17 自审更新**　[成功计数](WAVE462.md)沿用原始练习目标和计量。下文 Made 与「進球」只描述修改前的页面。

2026-12-17 · S07 / B22 · [术语规范](../TERMINOLOGY.md#5-如何验收一批译文) · [人工验收](HUMAN-ACCEPTANCE.md#后续专项试读)

## 只给读者对应语言的首题

用于首课八问之后的独立专项。英语、台湾繁中、香港繁中各自记录，教练也先独立作答。只交付 HTML。收回第一份下载文件并登记之后再给第二份。不要把本页、审校标准、另一语言或答案清单提前给读者。

| 语言 | 先看课名 | 收到首答后再看 | 状态 |
|---|---|---|---|
| 美式落袋台球英语 | [第一份](../../../output/i18n-20261213/wave64/326D/reader/title-en.html) | [第二份](../../../output/i18n-20261213/wave64/326D/reader/context-en.html) | 待复述 |
| 台湾繁中 | [第一份](../../../output/i18n-20261213/wave64/326D/reader/title-zh-Hant.html) | [第二份](../../../output/i18n-20261213/wave64/326D/reader/context-zh-Hant.html) | 待复述 |
| 香港繁中 | 同上，独立登记 | 同上，独立收卷 | 待复述 |

[生成器](stroke_reader.py)按源版本读取[英文动作候选](drafts/en/drill_c022.json)和[繁中动作候选](drafts/zh-Hant/drill_c022.json)，核对两语入门计划与试点资源逐字节相同、第二阶段第一课与动作同名。题面只摘出当前阶段需要的文字。每位读者使用单独私有目录。沿用首课收卷命令，加上 `--stroke`。下例在仓库根目录运行，文件均替换为私有路径，地区组可选 en、TW、HK。

```sh
python3 -B tasks/i18n-20261213/current/reader_responses.py --stroke TW R01 首答.json --record-first 登记.json
python3 -B tasks/i18n-20261213/current/reader_responses.py --stroke TW R01 首答.json 补答.json 复核.html --receipt 登记.json
```

登记只绑定匿名编号、分组、题面和文件摘要。收卷人须人工确认读者、日期、常用语言及接触材料的先后顺序。若读者先看了补题，另记为看过说明后的反馈。收卷流程不能证明阅读顺序，也不判分。

## 教练与地区审读人复核

| 分开记录 | 核对依据与返工条件 |
|---|---|
| 只见标题 | 英语 Sending the Cue Ball Straight，繁中「直線推母球」。记录自发说出的摆球、击球与结果。只看标题无法推断所有规则，宁可记录未知。若引导读者延长杆头接触、摆目标球做跟进或开完九球后宣告特殊打法，重审课名。原 nameEn 仅作检索线索。 |
| 练习标准 | [c022 原文及训练数据](../../../CuePhys/Resources/Drills/fundamentals/drill_c022.json)要求母球击中库边后沿原线回到出发点附近。第一杆通过起点后继续滚动也合格，第二杆偏离原线，即使停得近也不合格。两杆合计成功 1，均无需进袋。A 为 5 × 15 共 75 次，B 为 2 × 15 共 30 次。按默认量合计 105 次。 |
| 计分表头 | [英文内部画面](../../../output/i18n-20261213/wave14/review-zddz/lesson-position-drill_c022-before.png)与[控件树](../../../output/i18n-20261213/wave14/review-zddz/lesson-position-drill_c022-before-tree.txt)有 Made 和 shots made，标题沿用中文快照。[繁中「進球」](../../../CuePhys/Core/Components/BTSetInputGrid.swift#L197)取自实际组件分支。分开记录读者按标准判几杆、实际会填几杆。若两者不同，保留导致误解的短词和替代建议。待产品裁定，不改单位、成绩或快照。 |
| 同计划另一课 | [繁中计划](../../../CuePhys/Resources/LanguagePilot/CuePlan-zh-Hant.json#L30)第三阶段第二课的「推桿」对应[英文 follow](../../../CuePhys/Resources/LanguagePilot/CuePlan-en.json#L30)，看母球碰到目标球后是否继续前行。它与本练习的单母球碰库往返有不同的观察对象。 |
| 规则与地区说法 | 区分下列两个规则名。读者不了解某条规则时，单列为规则知识未知。只有读者把练习本身理解成另一动作，才记录为术语误导。保留台港原话，不从一地用法推断另一地偏好。 |

## 证据适用范围

- [WPA 规则 §3.8，第 15 页](https://www.wpapool.com/wp-content/uploads/2026/01/2026.01.02-WPA-Rules.pdf#page=15)界定 push shot 犯规的依据是杆头接触母球超过正常击球时长。不能从母球直线运动、回程位置或随杆长短推断犯规。
- [同版九球 §5.4，第 22 页](https://www.wpapool.com/wp-content/uploads/2026/01/2026.01.02-WPA-Rules.pdf#page=22)的 push out 是合法开球后下一杆可声明的选择。仅暂停 §3.2 和 §3.3，仍适用 §3.8。[阳明交大台南校区九球赛规则第三节](https://www.nycu.edu.tw/tainancampus/ch/app/news/doc?detailNo=1565569516572774400&module=headnews&type=s#page=1)将 push out 称为「推桿」。这是一个台湾赛事用例，无法证明台港统一用法。
- [旧金山台球学院基础课 PDF 第 6 页，印刷页码 5，Station 2 第一项](https://drdavepoolinfo.com/resource_files/SFBA_Basic_Pocket_Billiards_Clinic.pdf#page=6)以中心击球、碰库后沿标记返回检查出杆。练习用条纹球。只借鉴动作分类，训练量、球形和成功条件仍取自本项目。上述资料均于 2026-12-17 复核。

如需改名，同时查 c022、[c023 练习建议](drafts/zh-Hant/drill_c023.json#L45)、入门计划描述、第二阶段标题与摘要、动作库搜索与朗读。单独处理跟进杆法与九球术语，禁止全局替换「推」。旧快照、原英文检索词与用户文字保留。

## 验证记录

[断网浏览器脚本](../../../output/i18n-20261213/wave64/312D/consumer.cjs)使用测试答案跑通[三组两次下载、登记与复核](../../../output/i18n-20261213/wave64/312D/after.log)。320、375、820、1440 像素窗口均无横向溢出。[首课八问回归](../../../output/i18n-20261213/wave64/312D/first-lesson.log)保留每组 6 张原始截图。[专项测试](test_stroke_reader.py)拦截改版、错序、换组、未登记和错配。[离线测试 252 项通过](../../../output/i18n-20261213/wave64/312D/all.log)。尚未收到真人反馈。此批没有修改 App、课程候选或图片，不能计为 C02 接入、页面通过或地区审校完成。
