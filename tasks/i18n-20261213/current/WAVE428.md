# 译稿变动后需要复审哪些内容

2026-12-17 · D0、P2、G1 · [修订对照](../../../output/i18n-20261213/wave64/428D/catalog/changes.html) · [三语全文](../../../output/i18n-20261213/wave64/428D/catalog/index.html) · [逐份版本与影响](../../../output/i18n-20261213/wave64/428D/catalog/changes.json)

## 两次比较分开读

| 起点 | 可比较范围 | 需要回看的内容 |
|---|---|---|
| [260D 对读](../../../output/i18n-20261213/wave64/260D/text.log) | 英文、繁中各 86 份，简中源版本相同 | 只有 c039、c080 英文达标标准有改动。两条明确要求连续完成且中间不能打丢，涉及 5 和 2 个课次。其余 170 份文件摘要相同。见[原训练要求与前后版本](WAVE270.md)。 |
| Git b92019aaa7ee15f9814d7d030779b01e11ad9b96 | 每语有 7 份旧稿，另 79 份无可比旧稿 | 每语 c001、c010、c023 的图注分别改动 5、7、8 处。两语共用 20 张图，课程引用去重为 125 个课次，其中 122 个含 c023。见[切角依据](P2-WAVE104.md)。 |

终点均为[358D 对读](../../../output/i18n-20261213/wave64/358D/verified.log)与本次实际文件。两行时间跨度不同，不能相加计算审校进度。课次按计划中引用的动作与球形列出，含热身。引用只标明可回看的上下文，不表示该课文字有修改。点「查看当前字段」可直达图注和标题，「共用原图」打开同一份 HEIC。对照页供校对人使用，首课独立试读请直接发[单语题面](HUMAN-ACCEPTANCE.md)，避免透露答案。

## 核对规则

- [生成脚本](review_changes.py)和[本次命令](../../../output/i18n-20261213/wave64/428D/run.sh)按 ID、目标语言、完整路径比对。完整对读要求两批清单齐全，更改前的文件须匹配旧摘要、简中源版本和完整字段。缺旧文件、错语种、重复或摘要不符均停止。Git 比较只接受完整提交号，未收录的稿件单列。字节变化而显示值一致时单列为序列化变化。
- 计划字段按阶段和课次定位。动作改名另查课名和原文可定位的引用，图注按球形与节找对应图片。横桌只展示当前经过方向复核的读法。历史横桌转换代码变化、图片字节变化或简中源改版本身不由这张表判定，须分别走[方向检查](landscape_review.py)与[源变更复核](source_changes.py)。
- [旧版复现](../../../output/i18n-20261213/wave64/428D/before.log)中把一条动作的节数及一条计划的课次数从 9 改为 0，目录仍能生成。原 Swift 对读会校验这列，后续目录漏读。[修订后](review_catalog.py)逐语核对结构、清单与读回，校验引用复核所用的稿件摘要。[两种错误](../../../output/i18n-20261213/wave64/428D/rejected.log)都在写出前被拒绝。原始验收未改写。
- [7 项针对性用例](../../../output/i18n-20261213/wave64/428D/target.log)和[整套 320 项离线回归](../../../output/i18n-20261213/wave64/428D/offline.log)均通过。[目录](../../../output/i18n-20261213/wave64/428D/catalog-ui.log)核对 790 个本地链接及 15 种筛选组合。同页切换课次首次[停在原字段](../../../output/i18n-20261213/wave64/428D/hash-change.before.log)，修正后[修订页](../../../output/i18n-20261213/wave64/428D/changes-ui.log)在 320、375、820、1440 px 离线浏览核对，含课次、第四杆图注、20 张原图链接与语言筛选。[窄屏](../../../output/i18n-20261213/wave64/428D/mobile.png) · [宽屏](../../../output/i18n-20261213/wave64/428D/comparison.png)。这些是校对工具画面，未新增 App 截图或真人结论。

## 仍待同机型回归

[本机](../../../output/i18n-20261213/wave64/428D/local-inventory.log)核心第三代 SE 在人工评审。Mac mini [远端登记](../../../output/i18n-20261213/wave64/428D/remote-se.log)两台同系统第三代 SE 仍为未过保留期的失败临时设备，[名额已满](../../../output/i18n-20261213/wave14/remote-zdft/evidence/lifecycle.log)。未借用、未重置、未提前退役。两球练习在第二代 SE 的结果与第三代 SE 的失败继续[分别记录](WAVE400.md)。

## 索引丢字段时定位到具体计划

从正式工程抽取 [PlanIndex](../../../CuePhys/Data/Services/PlanContentService.swift#L289) 和 [DrillIndex](../../../CuePhys/Data/Services/DrillContentService.swift#L383) 两个 Codable 定义，在本机用 [Swift 读取探针](../../../output/i18n-20261213/wave64/428D/check-index-reader.py)核对。当前 12 计划和 74 动作可解码。在内存副本中逐一删除两个索引各自的必填字段，8 次均得到[缺键错误](../../../output/i18n-20261213/wave64/428D/index-reader.log)。例如删掉第一项计划的 nameZh 会阻止整个计划索引解码。

[原检查](../../../output/i18n-20261213/wave64/428D/missing-name-before.json)会拦下有变动的索引，但只比较仍存在的字段，问题列表为空。[补充必填项检查后](../../../output/i18n-20261213/wave64/428D/missing-name-after.json)指向 plan_beginner 的 nameZh。另测布尔值被数字替代和动作 ID 列表类型错误。[真实资源与冻结版本比对](../../../output/i18n-20261213/wave64/428D/verified-source.json)无变化。[最终离线回归](../../../output/i18n-20261213/wave64/428D/verified.log)322 项通过。未改正式数据、语言开关或线上服务。
