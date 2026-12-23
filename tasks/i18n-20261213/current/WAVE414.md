# 杆头速度与精讲里的力度名称

2026-12-17 · G1、D3、Y4 · [术语方法](../TERMINOLOGY.md#2-每个专业词怎么查) · [完整方案](../PLAN-v1.md) · [待人工验收](HUMAN-ACCEPTANCE.md)

## 学员会碰到的两个问题

对照[原英文页](../../../output/i18n-20261213/wave14/review-zdba/language-theory-t04-en-table-note.png)，读者看得见五个参考值，但看不出同样的杆速为什么在精讲里换了名称。理论页给出五个方便练习的点，精讲按连续值所属的区间显示档名。[新说明](theory-speeds.tsv)保留九档记法、五个参考值、用途和原有打点，解释两处名称差异。

| 杆头速度 | 理论页简／繁／英 | 精讲简／繁／英 | 全库有多少杆显示这一数字 |
|---|---|---|---|
| 1.6 m/s | 轻／輕／Soft | 轻／輕／Soft | 6 |
| 2.4 m/s | 中轻／中輕／Medium-soft | 中／中／Medium | 16 |
| 3.3 m/s | 中／中／Medium | 中／中／Medium | 7 |
| 4.4 m/s | 中重／中重／Medium-hard | 中大／中大／Firm | 0，按参考值调用阅读器 |
| 5.8 m/s | 大力／大力／Hard | 大力／大力／Hard | 0，按参考值调用阅读器 |

第二个问题是舍入。以 c010 第四杆为例，实际 2.2 m/s，对应「中」。c071 第二个球形第十四杆约 2.167 m/s，对应「轻」。两者保留一位小数后都显示 2.2。查到 37 杆显示 2.2，其中 32 杆「中」、5 杆「轻」。22 杆显示 1.2，其中 21 杆「轻」、1 杆「轻推」。没有改写任一原始值，也不从一位小数反推杆头速度。

## 依据及适用范围

外部材料查阅日为 2026-12-17。下列资料帮助判断所指对象和英语说法。表内数字及对应关系全部按工程核对。

- Phil Capelle 在 [Spectrum Of Speeds](https://www.azbilliards.com/spectrum-of-speeds/) 用逐步排除的例子说明 medium-soft、medium、medium hard 及其间的细分。他的数字是相对刻度。不能把文中的 4、5、6 直接解作 m/s，也不能据此把 CuePhys 的 2.4 和 4.4 宣称为赛事标准。
- David G. Alciatore 的 [TP A.30 第 1 页](https://drdavepoolinfo.com/technical_proofs/new/TP_A-30.pdf#page=1)分别标出触球前的杆速、触球后的杆速和母球速度。台湾国立中山大学[《撞球基本桿法之理論分析與實驗驗證》中文摘要](https://ethesys.lis.nsysu.edu.tw/ETD-db/ETD-search-c/view_etd?URN=etd-0821115-170321)也分开处理球杆击球、球在桌上运动、球与球碰撞。两者均不能证明台港读者对力度短名的偏好。
- [理论课](../../../CuePhys/Features/AngleTraining/Theory/TheoryT04View.swift)的图、行名、辅助朗读引用 [SpeedLevel](../../../CuePhys/Core/Physics/BTPhysicsConstants.swift#L176)。[ShotIntent](../../../CuePhys/Core/Physics/ShotIntent.swift#L35)允许连续杆速。[精讲正文和全屏](../../../CuePhys/Features/DrillLibrary/Views/TutorialReadout.swift#L67)由原值查[力度区间](../../../CuePhys/Core/Components/BTSpinPad.swift#L775)，边界是 1.2、2.2、3.6、4.8 m/s。达到边界进入较高一档。三语[力度名称](../../../CuePhys/Core/Components/BTShotHUDBar.swift#L10)与一位小数分别生成。

## 逐杆复验

[冻结版本](../../../output/i18n-20261213/wave64/414D/snapshot.log)的 [Swift 读取核对](check_guide_speeds.py)编译生产 DTO、打点、力度、精讲读数、T04 名称和语言表。在 macOS 上按录制源、随包球形与课内参数核对后读回。另按固定的方向、偏移比例、力度区间、单位和分语种名称校验。输入为相对母球半径的偏移，横向正值指击球者左方，纵向正值指高打点。每一轴相对 0.5 倍半径计算百分比。这里只核打点读数，未旋转球桌或推演球路。

- [五档 × 三语](../../../output/i18n-20261213/wave64/414D/final/anchor.tsv)及 [612 杆 × 三语](../../../output/i18n-20261213/wave64/414D/final/guide.tsv)逐项核对。最后一列标明舍入会不会跨力度边界。[6 个实例](../../../output/i18n-20261213/wave64/414D/final.log)保留完整原值。
- [前后对照及错误样本](../../../output/i18n-20261213/wave64/414D/regression.log)显示旧说明缺对应关系。前后 1,851 条读数一致。每语分别对调两处对应说明、先舍入再分档、将右塞改成左塞，九处均被拒绝。
- 这些是读数函数的离线核对，未把 612 杆列为已翻译上线。三课以外的课程仍受原文回退限制。原有图集和课程文件保持不变。

## 构建与页面复验

[本机未签名模拟器 Release](../../../output/local-test-runs/a4c2eda8c54c4639b57ece022b1c6930/evidence/language.json)构建通过。主包、锁屏扩展仅启用简中。试点数据文件 0。精讲 HEIC 704 张共 152,411,432 字节，另有 74 张缩略图，使用原有发布图。[输入核对](../../../output/i18n-20261213/wave64/414D/paired.log)共 4,998 项输入，1,013 份 Swift 文件逐一比对，构建结束时没有发现源文件差异。[受管工作区已归还](../../../output/i18n-20261213/wave64/414D/release.log)。未签名、安装真机或提交商店。

### 首轮实图退回 · FL-406

414D 在 iPhone SE 第二代模拟器、iOS 17.0、竖屏默认字号下[通过 4 项测试](../../../output/i18n-20261213/wave14/review-zdfy/summary.json)。三个单元用例覆盖课内参数、带塞样例和杆速对应，一个界面用例从练习入口逐语进课。[21 组原图及控件树](../../../output/i18n-20261213/wave14/review-zdfy/index.html)仍暴露两处问题。

- [简中原图](../../../output/i18n-20261213/wave14/review-zdfy/language-theory-t04-zh-Hans-table-note.png)中 4.4 m/s 的 s 单独到了下一行。控件树读到完整单位，无法判定实际断行。
- [英文原图](../../../output/i18n-20261213/wave14/review-zdfy/language-theory-t04-en-table-note.png)能看到说明，表格只剩末两行。读者仅看这张图无法找齐中间档两侧的参考值。旧版两图试读稿未发放。

416D 将说明中的数值和单位用不换行空格连接，并阻止斜线后断行。辅助功能标签仍用原文。取证时把五档图完整滚入可视范围，单独保存，另存表后说明。两张图均来自同一次进课。

### 修订版复核

[第二次冻结](../../../output/i18n-20261213/wave64/416D/snapshot.log)共 4,998 项。与首轮的[差异](../../../output/i18n-20261213/wave64/416D/changes.txt)包含理论页、界面测试及并行工作中的 9 份球房资源。球房资源未纳入此次效果判断。[参考值](../../../output/i18n-20261213/wave64/416D/final/anchor.tsv)和[逐杆读数](../../../output/i18n-20261213/wave64/416D/final/guide.tsv)两表与首轮逐字节一致。[离线测试](../../../output/i18n-20261213/wave64/416D/offline.log)通过 311 项。

[修订版 Release](../../../output/local-test-runs/9560a0d5b3f6407d85ebcb4445ecc801/evidence/language.json)仍只启用简中，图集数量、字节数与首轮一致。[核对记录](../../../output/i18n-20261213/wave64/416D/paired.log)中 1,013 份 Swift 文件均匹配冻结版本。[本地临时构建目录已归还](../../../output/i18n-20261213/wave64/416D/release.log)。

[416D 逐项结果](../../../output/i18n-20261213/wave14/review-zdfz/summary.json)同机型同系统 4/4，无跳过。[留存核验](../../../output/i18n-20261213/wave64/416D/zdfz-review.log)共 165 个文件，含[原始结果](../../../output/i18n-20261213/wave14/remote-zdfz/evidence/tests.xcresult)及[24 对原图与控件树](../../../output/i18n-20261213/wave14/review-zdfz/index.html)。[Debug 验包](../../../output/i18n-20261213/wave14/bundle-zdfz.json)主包和扩展每语 4,171 个界面键。保留原图集，三课试点的 4 张初始图和 40 张带底条图仍来自这一份资源。仅核获准试点的展示和元数据，未在包内物理删除原图底条。[受管临时副本已归还](../../../output/i18n-20261213/wave64/416D/returned.log)。

[五档图](../../../output/i18n-20261213/wave14/review-zdfz/language-theory-t04-en-spectrum.png)能看到五个数值和对应名称。三语单位均完整，但[简中说明](../../../output/i18n-20261213/wave14/review-zdfz/language-theory-t04-zh-Hans-table-note.png)把「中大」拆成行末的「中」和下一行的「大」。这会让同一段里出现两个看似相同的「中」。416D 的[英文和繁中试读页下载验证](../../../output/i18n-20261213/wave64/416D/reader-probe.log)仅作过程记录。

### 连同档名复验

418D 只对说明中中文引号里的档名添加连接符。源文、读屏标签、计量与精讲参数不变。与 416D 的[冻结输入差异](../../../output/i18n-20261213/wave64/418D/changes.txt)为理论页与测试规则。两个版本的[逐杆结果](../../../output/i18n-20261213/wave64/418D/final/guide.tsv)及[五档结果](../../../output/i18n-20261213/wave64/418D/final/anchor.tsv)逐字节相同。[311 项离线测试](../../../output/i18n-20261213/wave64/418D/offline.log)通过。

[macOS 排版对照](../../../output/i18n-20261213/wave64/418D/linebreak.py)读取三份冻结源码中的真实显示处理，去掉排版连接符、还原普通空格后逐字核对原文。用 Core Text 系统字体按 248 至 376 pt 每隔 1 pt，分别以 12、16、20、24 pt 排版。若两条精讲读数中任一条的档名、数值或单位被拆开，该组合计一次。每版 1,548 个组合，[断行数](../../../output/i18n-20261213/wave64/418D/linebreak.log)依次为 847、322、0。此项用于查找断行风险，iOS 页面另看模拟器实图。

[418D 未签名模拟器 Release](../../../output/local-test-runs/ef0ad55ecae14797814daf8f314818c4/evidence/language.json)仍为简中。主包和锁屏扩展的试点数据文件合计为零，精讲原图 704 张、缩略图 74 张。[构建输入核对](../../../output/i18n-20261213/wave64/418D/paired.log)比对 1,013 份 Swift 文件，未见差异。[临时工作区已归还](../../../output/i18n-20261213/wave64/418D/release.log)。

[418D 小屏复验](../../../output/i18n-20261213/wave14/review-zdga/summary.json)通过 4/4，零跳过。[回传核对](../../../output/i18n-20261213/wave64/418D/zdga-review.log)确认 165 个文件，保留[原始结果](../../../output/i18n-20261213/wave14/remote-zdga/evidence/tests.xcresult)及[24 张原图和控件树](../../../output/i18n-20261213/wave14/review-zdga/index.html)。[Debug 包](../../../output/i18n-20261213/wave14/bundle-zdga.json)仍为每语 4,171 个界面键。三种语言均能看到完整的五档图，说明中的两条精讲读数各自保持在同一行。见[三版对照](../../../output/i18n-20261213/wave64/418D/compare.html)和[实图复验](../../ui-reviews/UR-20261217-i18n-speeds.md)。[远端归还](../../../output/i18n-20261213/wave14/complete-zdga.log)与[本机临时副本核对](../../../output/i18n-20261213/wave64/418D/returned.log)完成，保留本机冻结源码。

[跨批索引](../../../output/i18n-20261213/evidence.html)收录 [979 条相关结果](../../../output/i18n-20261213/wave64/418D/after-index.log)，另有 [2 条范围外记录](../../../output/i18n-20261213/wave64/418D/raw.log)。按方法、机型与系统分为 439 组，[436 组最近一次通过](../../../output/i18n-20261213/wave64/418D/after.log)。4C 旧基线和 SE 第三代的两项两球失败仍保留，未以 SE 第二代结果替代。

## 人工判断

[杆速三问](HUMAN-ACCEPTANCE.md#后续专项试读)分别嵌入既有精讲第四杆、418D 五档图、418D 表后说明。[本地离线验证](../../../output/i18n-20261213/wave64/418D/reader-probe.log)覆盖英文、繁中，网页宽度 375 和 1024，各验草稿与完整下载，均为模拟输入。连同原有题面共 [18 份已核对](../../../output/i18n-20261213/wave64/418D/distribution.log)。未联系读者。

首课八问完成后再安排。英语、台湾、香港分别保留原话。先让读者说明 2.2 m/s 和 48% 分别读什么，再请对照五档图中「中」左右相邻的两档，找出在精讲中会看到的数值和名称。若把杆速当成母球撞到目标球时的速度、把 48% 当成力度，或用九档编号直接推算 m/s，记录误读来自哪一处。地区短名是否自然与技术理解分开记录，未收到真人答卷。
