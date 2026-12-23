# 第十二轮术语查证 · 主打球种

2026-12-14 · 适用首次资料引导、个人信息编辑和「我的」摘要 · 核查当前工作树，基点 `b92019aaa`。本轮只核查项目语义与外部出处，未作技术教练或地区读者签核。

**保留「追分」的名称独立性。** 当前选择表达平常爱打的项目。它没有指定球数、计分办法、人数或每日清台的玩法。英语可先试读 **Zhuifen**，它是拼音候选。没有查到英文主管机构或香港美式桌球教材为这个项目规定统一名称。

## 个人资料中的候选

| 数据值 | 简中参照 | 台湾繁中试稿 | 美式英语试稿 | 含义、限制及反例 |
|---|---|---|---|---|
| `chinese8` | 中八 | 中式八號球 | Chinese 8-Ball | 与首页 H04 保持一致。Heyball 可作识别别名，简写成 8-Ball 会丢失变体。香港赛事常见的「中式桌球」可另作试读对照。 |
| `zhuifen` | 追分 | 追分 | Zhuifen | 计分玩法的当地名称，球数和计分随约定变化。若英语读者不识拼音，试读说明 “A points-based pool game with local rules.” 繁中可试「按約定方式計分的撞球玩法」。这两句只作解释，不能单独区分所有球种。 |
| `both` | 两者 | 兩者都打 | Both | 新选择指当前排在前面的中八和追分。简短标签「兩者」可保留对照试读。独立摘要若指代不清，试「兩種都打」或 “Both games”。旧档没有记录当时的选项版本，不应直接展开成两个具体名称。 |
| `other` | 其他 | 其他 | Other | 指所列两种之外的偏好。没有明确填写时不要据此新增记录。 |
| `nineBall` | 9 球 | 九號球 | 9-Ball | 兼容旧值，沿用 H05。与新追分值分开保存。不能断言所有旧用户选择时看到的都是九球。 |

英文提问可对照现有 “Which game do you play most?” 试读 “What do you usually play?”，减少要求选出唯一最常打项目的暗示。香港读者另测「追分」会不会只理解为落后时追赶比分。英文不建议硬译作 Catch Up、Points Chase、9-Ball、10-Ball 或某个有固定分值的赛事名。

## 资料和训练的边界

1. [首次资料](../../../CuePhys/Features/Profile/Views/FirstRunProfileView.swift#L81)与[个人信息](../../../CuePhys/Features/Profile/Views/PersonalInfoView.swift#L305)共享[四项及次序](../../../CuePhys/Data/Services/UserPreferences.swift#L5)。[标签与摘要](../../../CuePhys/Data/Services/OwnerProfileStore.swift#L46)仍能显示第五种旧值。[后端枚举](../../../backend/src/services/userProfile.js#L15)也将两者分列。旧 nineBall 进入四项编辑界面时没有对应的选中项，应核实原值是否可读，关闭页面不能把它改成追分。
2. [早期决定](../../../docs/00-讨论记录.md#L1595)先把中式台球和 9 球的文案改为中八和追分。[当时的检查记录](../../../tasks/PROFILE-BACKEND-20261017.md#L22)明确写出当时 nineBall 显示为追分。之后[首次资料实现](../../../tasks/ONBOARDING-NATIVE-STYLES-20261017.md#L178)与[现行规格](../../../docs/05-信息架构与交互设计.md#L881)将 zhuifen 单列。这个先后关系解释了旧值的歧义，不能证明有多少用户经历过各版本，也不构成迁移依据。
3. [偏好同步](../../../CuePhys/Data/Services/UserPreferences.swift#L138)先尊重手动选择，both 保留当前默认，zhuifen 和 other 不推导。无手选、无上次推导时，才看[初始化](../../../CuePhys/Data/Services/UserPreferences.swift#L256)与[默认映射](../../../CuePhys/Core/Rules/DailyClearanceRulesEngine.swift#L51)，未推导出具体玩法时用中八。[右上角的球](../../../CuePhys/Core/Components/BTTrainingAtmosphere.swift#L128)对追分和九球共用 9 号图，不能据此认定资料值等价。
4. [应用自定的追分引擎](../../../CuePhys/Core/Rules/BilliardRulesEngine.swift#L275)按总分判胜。[每日清台](../../../docs/05-信息架构与交互设计.md#L486)的 4、5、6、9 球是单人训练。都不宜拿来定义个人资料里每个人实际玩的追分版本。

## 外部证据与反例

[13 条来源及原文定位](../../../output/i18n-20261213/wave12/sport-terms/sources.csv)。同一作者在不同帖子的写法按一个来源计。

均于 2026-12-14 核对原文。出处按能支持的判断分开，规则、地方赛事与球友用语各自保留适用范围。

- **中八。** [WPA 的 IHPA 介绍，改名段](https://wpapool.com/ihpa/)明确关联 Chinese 8-Ball 和 Heyball。[香港桌球总会中文赛事页](https://www.hkbilliardsports.org.hk/hk/competition/hong-kong-heyball-open-championship-2026/)与[同一赛事英文页](https://www.hkbilliardsports.org.hk/en/competition/hong-kong-heyball-open-championship-2026/)将中式桌球与 Heyball 对应，两个页面合计一处出处。台湾 [TSNA 2026-06-28 规则报道](https://tsna.com/article/129303)还使用「中式九球」，所以保留数字有辨别价值。「中式八號球」是产品拟名，台湾惯用程度待核。
- **多种追分。** [西安点金六球追分赛](https://www.sohu.com/a/643171984_121124676)及[西安云禾四球追分赛](https://www.sohu.com/a/689494962_121124676)的第十节比赛办法第 1 项分别列出不同球数和开球要求，均列多档计分。两份规程由同一媒体转载，只作地方赛事例证。由此不能把追分限定为九球，也不能给个人资料写死四球、六球或某个分值。
- **九球与十球。** [WPA 规则 2025-09-15，第 5、6 节](https://wpapool.com/wp-content/uploads/2025/10/2025.09.15-WPA-Rules-NP.pdf#page=24)分别规定九球和十球的目标球数量，十球另有指球定袋要求。[香港总会「关于桌球」美式 9 号和 10 号段](https://www.hkbilliardsports.org.hk/hk/about-hkbscc/about-us/)也区分两者。要求先碰最小号这一点不足以认定是哪一种玩法。
- **繁中歧义。** [台湾 E7PLAY 撞球页，球檯布介绍](https://www.e7play.com.tw/index.php/facility/relax/relax02/37-e7funlist/billiard/42-billiard)把「追分」放在球房活动语境，没有给出规则。[台湾中央社首段](https://www.cna.com.tw/news/aspt/201712140294.aspx)和[香港《大公报》赵心童对沙比一段](https://www.tkww.hk/a/202602/06/AP69853a08e4b04773b0697dfa.html)则指追赶比分。前者说明可试读，后两者只说明有歧义。未找到香港美式资料把它定为球种的可靠证据。
- **拼音限度。** 英语球友论坛同一作者 Flakeandrun 的 [2025-06-03 第 87 帖](https://forums.azbilliards.com/threads/alex-p-vs-mick-hill-in-the-finals-of-a-chinese-table-9-ball-tournament.576261/page-5)写 Zhuifen，并举不同球数。[2026-08-31 第 19 帖](https://forums.azbilliards.com/threads/golden-nineball.589711/)写 Zhui fen。两帖只能算一条弱证据，不能据此宣称已有通行英文译名。采用连写仅为与现有试点标签一致。

## 下一次实际复核

分别让台、港、美式英语读者先看四项，复述「两者」包括什么，选追分是否必然开启九球，能否看出具体人数或球数。再单独展示资料摘要，检查读者会不会把球龄误作分数，或认为必须同时打两种玩法。记录原话及是否需要解释，先不展示标准答案。旧档 nineBall、both 分别查重启、进入编辑、无修改返回、手动默认玩法和账号恢复。标签读懂、账户值保留、默认玩法不变分别记录。
