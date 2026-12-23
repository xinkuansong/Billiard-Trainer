# 球桌提示的显示与播报

2026-12-16 · FL-385 · [三语界面验收](../UI-ACCEPTANCE.md) · [待实听项目](HUMAN-ACCEPTANCE.md) · [页面复核](../../table-page-adaptation/REVIEWS.md)

## 触发条件

系统语言保持简中，App 选英文或繁中。部分操作失败、裁决和答题结果向 [BTRuleNoticeCenter](../../../CuePhys/Core/Components/BTToast.swift) 传入简中原文。页面再次读取时会翻译，旧队列在此之前就把原文发给 VoiceOver。只看页面和控件树会漏掉这条路径。

在 macOS 运行新旧队列的实际 Swift 代码，用测试接收器记录通知参数。两次连续触发同一条提示，再插入一条低优先级消息。以下对照采用当前文字资源，均只收到一条。实机语音和焦点顺序另验。

| App 语言 | 改动前收到 | 改动后收到 |
|---|---|---|
| 繁中 | [视角未能保存，请重试。](../../../output/i18n-20261213/wave64/294D/old-zh-Hant.log) | [尚未儲存選擇的視角，請再試一次。](../../../output/i18n-20261213/wave64/294D/new-zh-Hant.log) |
| 英语 | [视角未能保存，请重试。](../../../output/i18n-20261213/wave64/294D/old-en.log) | [Your view choice hasn’t been saved. Try again.](../../../output/i18n-20261213/wave64/294D/new-en.log) |

## 处理范围

保留原提示文本、优先级、连续去重和计时。只在新提示获准投递时生成播报内容。原来已经按当前语言生成的出题、成绩和恢复默认提示直接沿用。已显示的消息不因刷新而重复发声，未知文本逐字保留。

| 入口 | 语言处理 | 验收边界 |
|---|---|---|
| [自由击球与每日清台](../../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift) | 直接操作取页面语言。长期回调逐次读取当前偏好，多球走多球提示，其他模式走规则提示 | [回调单元测试](../../../CuePhysTests/PositionPlayFreeAimTests.swift)在接线后改变语言提供器，覆盖选择、重复、低优先级、清除及未知文本 |
| 两球、三球、K 球、翻袋、解球 | 走位提示统一用 positionMessage | 画面和投递映射在[入口检查](test_notice_languages.py)逐页配对 |
| 准度、分离角、防守 | 前两项用 shotPracticeMessage，防守用 defenseMessage | 防守先核裁决，再走共享走位提示 |
| [空间题](../../../CuePhys/Features/SpatialQuiz/SpatialQuizView.swift)与[瞄准点](../../../CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift) | 分别用空间题映射和当前成绩的分语种结果 | 原事件仍用简中身份。两项有入口检查，未逐页真机实听 |

TP07、08 继承原有消息槽位、图标和外观。TP09、24 按业务调整，读屏应表达同一原因、后果与分数。TP26 继承计时与数据语义。TP35、36 分列原生画面、投递、实听和维护记录。本次未改布局、击球、求解、计分、账号或存储。其余球桌条目沿各页原判定。

## 复现与核验

- [练习提示映射](check_practice_notices.py)从本次快照对应源码取实际方法，按三语资源逐字节比较。[414 条断言](../../../output/i18n-20261213/wave64/294D/practice.log)包括走位 26、准度与分离角 37、防守 34、空间题 29 种映射，四类各加 3 个未知输入。共享回退按具体调用路径重复覆盖。
- [球桌队列检查](check_table_notices.py)验证自由球、落袋、1 至 15 号球、两名球员、异常编号和未知原因。关掉模拟的读屏状态后不得发送，连续重复和低优先级不得重复或覆盖。[主树](../../../output/i18n-20261213/wave64/294D/table.log)与[远端送测副本](../../../output/i18n-20261213/wave64/294D/table-frozen.log)各通过同一组 174 个样本。
- [离线回归](../../../output/i18n-20261213/wave64/294D/tests.log)通过 236 项。[静态复查](../../../output/i18n-20261213/wave64/294D/surface/summary.json)覆盖 554 份文件，193 处既有界面候选均有分类依据，107 个稳定原值无增删。静态分类不代表所有界面已验收。
- [繁中简体字索引](../../../output/i18n-20261213/traditional-labels.html)保留原图与控件树，按文件名、设备、系统及试点资源分组选最新一对。跨语言文件名不纳入。Foundation 逐字转换只作检索依据。系统控件、测试探针、旧记录和用户原文不能据此改写。例见[历史来源](../../../CuePhys/Features/History/Views/TrainingDetailView.swift)，来源类别按当前语言呈现，标题和副标题继续读保存时的快照。图中文字和同形异义需另查。

## 构建差异与保留证据

[Release 构建](../../../output/local-test-runs/fa4c07d0f45746a2984de9b2c2af7218/evidence/build.log)成功。[包内核验](../../../output/local-test-runs/fa4c07d0f45746a2984de9b2c2af7218/evidence/language.json)为简中、0 个试点文件、704 张图。首次[构建后校验](../../../output/i18n-20261213/wave64/294D/release.log)直接比较远端与本地的 FreePlayView 整文件摘要，失败记录保留。

本地编译目录内 12 份相关 App 源码与工作区原件和构建前摘要均相符。远端沿用[编译兼容脚本](../../../output/i18n-20261213/wave2/compat.py)在送测副本中拆出三个只读视图片段。[四处差异](../../../output/i18n-20261213/wave64/294D/freeplay.diff)没有改动规则、展示或播报语句。在独立临时副本重放后逐字节复核远端 12 份 App 源码和 1 份测试源码，见[摘要对照](../../../output/i18n-20261213/wave64/294D/release-proof.json)。Release 与远端候选分列。

## 原生页面复查

第一版 [17 Pro](../../../output/i18n-20261213/wave14/review-zddj/summary.json)与 [SE 3](../../../output/i18n-20261213/wave14/review-zddk/summary.json)的播报测试把简中「视角未能保存」误写成「视图选择尚未保存」。改正预期并核对三语，保留产品原词。另一个 SE 失败见[横屏提示](WAVE298.md)。

每日清台画面上只有一个犯规提示，但[原来五份控件树](../../../output/i18n-20261213/wave64/294D/check-initial.log)都另外暴露一个简中「错误」图标名。BTNoticeContent 现在把整条消息作为一个文本元素。常规屏三语[逐项读回](../../../output/i18n-20261213/wave64/294D/verify-zddo.log)和[小屏英繁](../../../output/i18n-20261213/wave64/294D/verify-zddp.log)均仅有完整原因、换手和摆位。英文[原图](../../../output/i18n-20261213/wave14/review-zddo/language-daily-scratch-en-returned.png)中白色轨迹穿过 Visit 一带。记录为阅读干扰，仍须独立核对可读性，不能从单个控件推断轨迹对比度或实际发音。

送测副本的[213 项队列检查](../../../output/i18n-20261213/wave64/294D/terms-o.log)和[414 项练习映射](../../../output/i18n-20261213/wave64/294D/practice-o.log)通过。另附[九球读者材料及来源](P2-WAVE296.md)。
