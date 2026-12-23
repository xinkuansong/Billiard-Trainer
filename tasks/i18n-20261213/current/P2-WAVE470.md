# 球理十课的三语试读

2026-12-17 · [术语核对方法](../TERMINOLOGY.md#5-如何验收一批译文) · [40 处原文对读](../../../output/i18n-20261213/wave64/470D/review.tsv) · [源文与界面资源核对](../../../output/i18n-20261213/wave64/470D/reading.log)

## 结论

本轮由 AI 自审。先读英文与繁中，再对照简中和项目已收集的技术资料。十篇球理共 573 个键，三语逐键核对了源表和 App 资源。下表每课选 4 处需要判断打法或边界的文字，共 40 处。这两个数字分别表示文件一致性和本轮语义抽查量。

繁中安全球课原来的「兩顆都得準時」可以读成要求准时。句中的「準」指控制停点。现改为「先決定哪顆球的停點要抓得準，另一顆多留點餘地。如果兩顆球都得停得很準，再想想自己有沒有把握。」[三语原文](theory-10.tsv)与[内部资源](../../../CuePhys/Core/Localization/CueLanguagePilot.json)同步。未变动简中、英文、规则、图解、计分和正式版资源。其余抽查项的操作与适用条件相符。

## 从目标语能读出什么

| 页面和依据 | English | 繁體中文 | 对照与反例 |
|---|---|---|---|
| T01 [30°](P2-WAVE290.md) | Estimate the turn once the cue ball rolls again. Check the early path too. | 先估母球恢復滾動後的偏轉，再看剛碰完球會不會撞到障礙。 | 约 14°–49° 是切角参考范围。过了边界，方向仍连续。口诀不能直接给出停点。 |
| T02 [90°](P2-WAVE32.md) | On a stun cut, compare the two outgoing paths. | 母球碰球時幾乎沒有前後旋，看兩顆球離開的方向。 | 正面定杆后母球几乎停住，无法从两条路径量分离角。30° 的起算线另取母球来向。 |
| T03 [切线](theory-spin.tsv) | Draw a perpendicular to the line of centers at impact. Check spin at contact. | 找碰撞時的連心線，沿垂直方向看母球會往哪邊走。再看碰球時還有沒有前後旋。 | 带后旋也能滑动。仅看台呢上的滑动无法判定 stun。 |
| T04 [速度](WAVE414.md) | Read cue tip speed. Allow for distance and spin before contact. | 先看桿頭速度，再把球距、厚薄、旋轉和碰庫算進去。 | 九档是相对轻重。五个参考点中的 2.4、4.4 m/s 在精讲显示为 Medium、Firm。 |
| T05 [倒推](P2-WAVE390.md) | Work back to the ball that leaves an angle on the key ball. Recheck after each shot. | 從收尾往回找，先看哪顆球能替關鍵球留出角度。每桿再核對。 | 想三杆是练习起点。接不上时可换合法路线。 |
| T06 [关键球](P2-WAVE390.md) | Choose a repeatable transition with room to recover. | 選能穩定接上收尾、走位偏一點也還有球打的路線。 | 只剩一颗本组球和决胜球，仍可选袋口和母球路线。 |
| T07 [球团](P2-WAVE390.md) | Open the cluster and keep a playable insurance ball. | 盤算從哪一側撞開球堆，給自己留一顆打得到的保險球。 | 袋口附近的球也可能被挡。没有备用球时先比较防守和暂缓。 |
| T08 [风险](WAVE442.md) | Weigh the make, position and cost of a miss. Check for a hook. | 看進球把握、下一桿的走位和失手的代價。另看會不會被擋住。 | 最后一颗仍要防母球落袋。遮挡影响取舍，不能擅自增加第四项计分。 |
| T09 [用塞](WAVE434.md) | Watch the cue ball for squirt and swerve, then the object ball for throw. | 依序看母球出發時的偏移、行進中的彎曲，以及碰球時目標球的偏轉。 | 四级表示试法顺序。不能当成四个固定打点，或承诺手腕动作消除挤偏。 |
| T10 [安全球](P2-WAVE262.md) | Check legal targets and open kick routes. Decide which ball needs an exact leave. | 查清楚能合法先碰的球和可用的碰庫路線，再選擇哪顆球的停點要控制得準。 | 八球挡住一颗仍可能留下其他合法目标。完全遮挡也可能容易解到。落点精度与用时无关。 |

## 地区用词

英文按美式落袋语境区分 stun、draw 与普通滑动，区分以母球借库的 kick 和不限定路线的 escape。繁中沿用「關鍵球」「球堆」「保險球」「安全球」，遇到旋转和路线用完整动作解释。台湾及香港出处、用词差异分别见[收尾与球团](P2-WAVE390.md)、[库边与解球](P2-WAVE262.md)及[球桌部件](P2-WAVE11.md)。香港当地短名资料有限，保留共用繁中说明。这里没有声称地区用词统一，也没有代填真人反馈。

[18 项针对性回归](../../../output/i18n-20261213/wave64/470D/targeted.log)核对资源读取、界面调用、互链和清台步骤。真机朗读顺序和手势焦点另列在[本人操作](HUMAN-ACCEPTANCE.md#真机与本人操作)。

## 全库入口

[三语对照与原图](../../../output/i18n-20261213/wave64/470D/catalog/index.html) · [逐份源稿与译稿摘要](../../../output/i18n-20261213/wave64/470D/catalog/coverage.csv) · [历史改稿对照](../../../output/i18n-20261213/wave64/470D/catalog/changes.html)

英文、繁中各 49 包、86 份译稿、3,988 个显示字段。清单将 AI 自审方式和产品决定分栏。12 套计划的估时展示、全能精选的简介、四项动作的剂量或切换球形处理见[产品问题](HUMAN-ACCEPTANCE.md#需要产品决定的事项)。其余行不再默认要求外部签字。旧清单仍保留当时的条件。[对照页四种宽度](../../../output/i18n-20261213/wave64/470D/catalog-ui.log)及[修改记录跳转](../../../output/i18n-20261213/wave64/470D/changes-ui.log)通过，[工具回归](../../../output/i18n-20261213/wave64/470D/review-tests.log)11 项通过。

## 走位、加塞、翻袋和解球

另一次独立模型审读先读目标语，再比对动作和程序条件。将样本扩成[46 杆三语对照](../../../output/i18n-20261213/wave64/470D/shots.csv)。[复核程序](../../../output/i18n-20261213/wave64/470D/shot-readback.py)先核 15 份资源与候选快照的摘要，逐杆按插图编号关联，核对英文目标球和袋口，同时核对两个加塞动作的英繁高低与左右。[结果](../../../output/i18n-20261213/wave64/470D/shot-readback.log)只证明标明的字段。图中线路与实击效果不由字符串匹配证明。

| 样本 | 从译文应能复述的内容 | 容易误解的地方 |
|---|---|---|
| [c035](../../../CuePhys/Resources/Drills/positioning/drill_c035.json) 第 2、7 杆 | 打进 1 号，母球借一库给下一颗 8 号留位。第 2 杆进左下角袋，第 7 杆改进左侧中袋。 | 8 号是走位参照，两张图是不同摆位。 |
| [c020](../../../CuePhys/Resources/Drills/cueAction/drill_c020.json) 16 杆和 [c021](../../../CuePhys/Resources/Drills/cueAction/drill_c021.json) 12 杆 | 两个动作前两杆分别为 high left → high right、low left → low right。繁中用「高桿／低桿」与「左塞／右塞」说明。 | 以[打点盘](../../../CuePhys/Core/Components/BTSpinPad.swift#L730)正 X 为左、正 Y 为高，不能以母球碰库后的移动方向判断塞向。 |
| [c054](../../../CuePhys/Resources/Drills/specialShots/drill_c054.json) 和 [c055](../../../CuePhys/Resources/Drills/specialShots/drill_c055.json) | 8 号球先碰库再进指定袋。c055 第 3 杆左塞，其余四杆中心。 | bank shot 认目标球的路线。母球也碰库不改变动作类别。 |
| 颗星解球的单库、双库与多库题 | 按指定顺序让母球碰库再碰目标球。多库题允许省去碰球前最后一库，单库题必须先碰库。 | [判定逻辑](../../../CuePhys/Features/KickPractice/KickQuestionPreparer.swift#L98)还要求碰球后有球碰库。kickPairTask、kickManyTask 的可省略条件不免除这条要求。核对 kickInstructions 和 kickNoRail。 |

以上样本中，未发现会让用户打错目标、用反塞或把碰球前后的碰库要求互换的差异。地区俚语的普遍性没有实地调查，沿用[术语表](../TERMINOLOGY.md)所列适用范围。
