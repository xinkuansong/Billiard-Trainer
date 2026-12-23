# 4A · 首课完成与历史计量的术语审查

2026-12-14 整理。沿用 [P2 方法与词义编号](../TERMINOLOGY.md)、[P0 快照边界](CONTRACT.md) 和[内容数据口径 §5](../../../.kiro/steering/content-data-contract.md)。范围为美式落袋台球英语、台湾繁中，简中为参照。以下均为**候选**。已查专业原文和源码，未进行教练审读、地区读者复述、VoiceOver 或界面实测。香港用语待另核。无新增搜索别名。

## 从一次保存反推文案

- [首课 plan_beginner.stage03.lesson01](../../../CuePhys/Resources/Plans/plan_beginner.json#L327) 有两个项目。热身 [c001](../../../CuePhys/Resources/Drills/fundamentals/drill_c001.json) manual01 按计划覆盖为 5 组 × 10，专项 [c010](../../../CuePhys/Resources/Drills/fundamentals/drill_c010.json) manual01 保留 7 组 × 15，复盘没有计量行。[计划展开](../../../CuePhys/Data/Services/TrainingDoseResolver.swift#L270)后，未编辑时共 12 组，目标合计 155。不能据此断言实际出杆 155 次。
- [首课项目数](../../../CuePhys/Features/Training/Views/ActiveTrainingView.swift#L41)及[完成页汇总与保存](../../../CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift#L1197)会计入未勾选行。整体成功率为各行成功数之和除以各行目标数之和。单课保存与连课的进度条件不同。只有保存回执成功后才能显示「已儲存 / Saved」。计入记录、课程进度和达到技术标准是三个判断。
- c010 各距离分别要求连续 3 次将 8 号打进指定角袋，且母球停在 8 号原位附近。同一袋口在[竖桌精讲](../../../output/i18n-20261213/wave14/review-zai/language-library-shot-en.png)显示为左下，在[横桌详情](../../../output/i18n-20261213/wave14/review-zai/language-library-criteria-en.png)显示为左上。「成功、失败、成功、失败、成功」和「连续成功三次后失败两次」其余均失败时都可记成 3/15。[落库字段](../../../CuePhys/Data/Services/TrainingCompletionDraft.swift#L119)未记逐次顺序，不能反推出连续成功或整课达标。保留历史项目名、要求、球形名和用户心得原文。沿用[原始单位分组](../../../CuePhys/Data/Services/TrainingTodayRead.swift#L63)，在呈现层选择词形。

## 分义记录

每个编号分列 zh-Hant（台湾）和 en（美国）两条候选。短标签旁给出必要的完整读法。W、B、T、Y、G 是下节的证据，P 表示由本项目数据决定的文案。专业文献只能说明动作和赛制，无法替项目定义计量方式。

| 编号与字段 | zh-Hant | en | 依据与误读检查 |
|---|---|---|---|
| M01 完成项目、总组数 | 訓練項目、總組數 | Drills、Sets | P。按项目、计量行分别计数。勿用 Drills completed 承诺所有组已完成。比赛中的 set 可包含多局，不能拿来解释训练组（W）。 |
| M02 第 N 组 | 第 2 組 | Set 2 | P。历史使用已存组号。没有模式和杆序的快照不能用当前资源反推 Shot 2。 |
| M03 杆序、计量单位「球」 | 第 2 桿、擊球 15 次 | Shot 2、15 shots | W、B、T、P。重复练习中第 2 杆标识本球形的指定球位，15 指该行目标量。单次出杆、轮到一方上场、球号三者分开。避免 Inning 2、Ball 2。 |
| M04 遍序、计量单位「次」 | 第 2 遍、嘗試 1 次 | Run 2、1 attempt | B、P。遍按整条练习序列编号，允许中途失败。不可译为 2 run-outs。Run 需读者确认，若读成已清台，试读 Sequence 2。 |
| M05 计量单位「局」 | 1 局、2 局 | 1 rack、2 racks | W、T、P。仅用于按一盘球计量的训练。避免用 match 表示一局，亦无胜负凭据支持 Racks won（G）。 |
| M06 进球、总进球、进球数 | 成功數、累計成功數 | Successes、Total successes | B、P。记录针对本练习目标填入的成功数。单杆练习可用 Successful shots。只有唯一目标确为进袋时才用進球、Shots made。 |
| M07 总球、平均成功率 | 總數、整體成功率 | Total、Overall success rate | P。列内用成功率 / Success rate。勿用 Average、Win rate 或 Pass rate。答题正确率另计。 |
| M08 击球、出杆、击球点 | 擊球、出桿、母球擊球點 | shot、stroke、tip position | W、T、Y。击球看整次过程，出杆看球杆动作，打点看杆头接触母球的位置。低打点不保证回拉，沿用 S01–S04。 |
| M09 母球、目标球 | 母球、目標球。指定時用 8 號球 | cue ball、object ball。the 8 ball | W、B、T。杆头击打母球，母球再碰其他球。object ball 可泛指其他球，不能自动加上合法首碰的规则判断。子球是地区用例，沿用目標球以明确本杆对象。 |

读屏样例采用完整关系。针对 c010 重复练习可读「第 2 桿，目標 15 次，成功 2 次」或 “Shot 2. Target 15 shots. 2 successful shots.”。历史缺少模式时读「第 2 組，成功 2，總數 15」或 “Set 2. 2 successes out of 15.”。若分母为 1，英语用单数。无分母时不读百分之零来暗示练过但全失。

## 证据及边界

- **W** [WPA Rules of Play，第 11–13 页](https://www.wpapool.com/wp-content/uploads/2026/01/2026.01.02-WPA-Rules.pdf#page=11)，生效日 2025-09-15，§§2.4、2.8、2.10、2.12、2.14、2.18、2.19。查 cue-ball、inning、match、object-ball、rack、set、shot。比赛层级与动作边界可借用，训练统计仍依 P。
- **B** [Billiard University，Exam I Fundamentals，F1–2、F6–8](https://billiarduniversity.org/documents/BU_Exam-I_Fundamentals.pdf#page=2)。教学文体使用 cue ball、object ball。F2 同看进袋和母球停位，其他题区分指定击球和反复尝试。其停位判分范围不移入 c010。
- **T** [臺北科技大學撞球課程，第 4–10 周](https://aps.ntut.edu.tw/course/tw/ShowSyllabus.jsp?code=12685&snum=373717)有出桿、擊球、母球、進袋、定桿、目標球。[陽明交通大學臺南校區九號球撞球比賽規則，第 1–2 页](https://www.nycu.edu.tw/tainancampus/ch/app/news/doc?detailNo=1565569516572774400&module=headnews&type=s)使用母球、子球、目標球及局。校内九号球资料只支持地区用法，不用于裁定中式八球。
- **Y** [雲林科技大學課程大綱，第 4、9–10 周](https://webapp.yuntech.edu.tw/CourPlan/981/9810343.html)有母球撞點、直線球和運桿。打点有不同叫法，先沿用项目的擊球點。
- **G** [Dr. Dave，Playing the Ghost，开头两段](https://drdavepoolinfo.com/faq/rating/playing-the-ghost/)区分与假想对手对抗时的胜率和按球计分。与 B 有共同作者，不视作两份独立背书。以上网页查阅于 2026-12-13 至 14 日。

## 交叉检查与复测例

1. **从录入到历史编辑。** [录入表](../../../CuePhys/Core/Components/BTSetInputGrid.swift#L115)原列名为「进球 / 進球 / Made」，朗读分母固定球或 shots。[记录页](../../../CuePhys/Features/Training/Views/DrillRecordView.swift)还使用 Shots made。[完成页](../../../CuePhys/Features/Training/Views/TrainingSummaryView.swift)、[历史详情](../../../CuePhys/Features/History/Views/TrainingDetailView.swift)和编辑错误提示按 M06–07 对照。本批历史简中按现有版本保留「进球」等，术语统一仍待处理。旧快照与持久化键不得批量替换。
2. **算式测试。** 首课维持 12 组，只有 c010 第一组成功 2 次并勾选，其余成功数为 0。行、专项、整课分别为 2/15、2/105、2/155，整数截断为 13%、1%、1%。编辑为 4，分别为 26%、3%、2%。[录入表未勾选或目标为零时显示横线](../../../CuePhys/Core/Components/BTSetInputGrid.swift#L773)，汇总分母为零按现有实现回退 0，两处须分别核验。以上为手算预期。
3. **反例。** [c022](../../../CuePhys/Resources/Drills/fundamentals/drill_c022.json)练母球直线往返，无进袋也能成功。[c060](../../../CuePhys/Resources/Drills/specialShots/drill_c060.json)防守按次，[c065](../../../CuePhys/Resources/Drills/combined/drill_c065.json)一人分饰双方按局。[c064](../../../CuePhys/Resources/Drills/combined/drill_c064.json)默认 8 遍每遍 3，要求另写 10 组过 5 组，不能把 24 当清台数。[c076](../../../CuePhys/Resources/Drills/accuracy/drill_c076.json)两个球形都可有同号杆，复测时核对所属球形。
4. **待审问题。** 请两地读者分别说明第 2 杆与 2/15 的含义、连续三次和累计三次能否互相推出、Run 2 是否保证清台、成功数是否必然等于进袋数。待技术审读人与地区审读人各自记录结论和日期，再附界面与读屏证据。

源码基线为 c9a350294 加当时主树未提交内容。SHA-256 前 12 位依次为计划 aa0987f1b2ad、c010 d2072fa113f0、汇总模型 6882ac59e8f0、保存 4af2f950d6d6、录入表 c0156c44e0f4、完成页 4a52c8ac88b5、历史详情 314de6889d5f。后续界面修改需另记实测版本。
