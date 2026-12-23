# 动作检索与训练记录复测

2026-12-17 · [方案](../PLAN-v1.md) · [人工验收](HUMAN-ACCEPTANCE.md)

## 420D · 用同一英文名检索同一动作

输入 Intermediate 时，动作库和自由训练选择器原先可能给出不同结果。两处索引都用不指定地区的小写标题。动作库对查询也这样处理，选择器却只按当前地区匹配。土耳其语和阿塞拜疆语里，英文大写 I 和小写 i 的转换不符合这份英文索引。[最小复现](../../../output/i18n-20261213/wave64/420D/locale.log)也表明只保留索引规则会漏掉本地输入 İ。

- [共用查询](../../../CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L7)每次查询只生成一次小写形式，先查索引，再允许本地大小写匹配。[动作库](../../../CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L183)与[自由训练](../../../CuePhys/Features/Training/Views/ActiveTrainingView.swift#L1161)使用相同条件。[自建计划](../../../CuePhys/Features/Training/Views/CustomPlanBuilderView.swift#L64)共用该选择器，本次只核对调用关系。未改筛选顺序、ID、收藏、存储或课程内容。
- [修订前后差异](../../../output/i18n-20261213/wave64/420D/delta.tsv)共 14 行。两个地区各恢复现有索引中的 Draw Increases Separation Angle 和 Intermediate Snake (Ten Ball)。隔离候选索引各包含这两条，另恢复 Short, Nearly Straight-In Shots、Straight-In Runout 和 Intermediate Snake Drill。各入口原有命中均保留。默认地区前后报告相同。
- [离线核验](check_search.py)编译生产查询实现，分别启动 zh_CN、zh_TW、zh_HK、en_US、tr_TR 和 az_AZ 进程并核对实际地区。每个地区都用 74 个动作的简中原名、原 nameEn、繁中稿和英文稿共 296 条查询，对照两个入口和两种索引。六个地区结果一致。[逐条结果](../../../output/i18n-20261213/wave64/420D/after.tsv)及[汇总](../../../output/i18n-20261213/wave64/420D/after-search.log)显示现有原名和原 nameEn 分别命中 74/74，繁中稿 14/74、英文稿 8/74。命中可来自同名或部分匹配，不能作为译稿接入数。隔离候选分别命中 74/74，七条有多项结果。
- [大小写与局部输入](../../../output/i18n-20261213/wave64/420D/keyboard.log)共 7,748 组标题和输入组合，逐条核对旧两种规则的并集。土耳其语和阿塞拜疆语各有 110 组仅靠地区规则命中，165 组仅靠索引规则命中。这些均为 Swift 检查。[离线回归](../../../output/i18n-20261213/wave64/420D/offline.log)312 项通过。

### 原生操作和包内资源

[8 项结果](../../../output/i18n-20261213/wave14/review-zdgb/summary.json)含七项单元测试与一项界面操作，全部通过，零跳过。[实图审查](../../ui-reviews/UR-20261217-i18n-search.md)核对英文搜索词、中文回退、选中与移除操作。[三张原图及控件树](../../../output/i18n-20261213/wave14/review-zdgb/index.html) · [原始结果](../../../output/i18n-20261213/wave14/remote-zdgb/evidence/tests.xcresult) · [本地浏览检查](../../../output/i18n-20261213/wave64/420D/browser.log)。

[Debug](../../../output/i18n-20261213/wave14/bundle-zdgb.json)每语 4,171 个界面键。[未签名模拟器 Release](../../../output/local-test-runs/e3cde5fb2add4b5988fe8e6921c4fcce/evidence/language.json)主包和扩展仍只启用简中，704 张共用图、74 张缩略图，试点文件为零。[构建对照](../../../output/i18n-20261213/wave64/420D/paired.log)核对 25f2916ccaab 的 4,998 项输入和工作区 1,013 份 Swift。[受管目录归还](../../../output/i18n-20261213/wave64/420D/returned.log)前保留冻结源、验收包和原图。

## 跨批记录的查找

按[原生用例与负责范围](../../../output/i18n-20261213/wave64/396D/current/methods.tsv)回查后，将 29 个方法的 100 条记录重新分类。12 条归入动作库与收藏，26 条归入保存与历史，62 条归入练习与读数。含 19 条历史失败。[分类前后对照](../../../output/i18n-20261213/wave64/422D/routes.tsv)逐项列出原因对应的批次。[全量对照](../../../output/i18n-20261213/wave64/422D/route-check.log)确认 980 条原始记录所有字段未变，五条首课路径的归属不变。新增分类测试后[离线检查](../../../output/i18n-20261213/wave64/422D/offline.log)共 313 项通过。

## 422D · 课后心得收键盘与重启

[4C 旧版的实际结果](../../../output/i18n-20261213/wave4/review-c/summary.json)仍为失败。当时在「课后心得」收起键盘时卡住，未到达保存。见[旧版取样和焦点修复](WAVE4.md#发现和返工)。旧画面只能证明走到输入处，不能据此断言记录写入或丢失。

从[原测试代码](../../../output/i18n-20261213/wave4/baseline-c.swift)恢复同名方法，用[还原脚本](../../../output/i18n-20261213/wave64/422D/restore.py)核对归档测试文件摘要、课程、用例选择器、设备型号和系统版本。[本次用例](../../../output/i18n-20261213/wave64/422D/restored.swift)沿用原输入，按当前控件定位成绩格与结束入口，加入独立文件库、原文、界面文字、重启和记录条数断言。[完整差异](../../../output/i18n-20261213/wave64/422D/baseline.diff)保留。测试只加在本次送测副本。相对 420D 的 [4,998 项输入](../../../output/i18n-20261213/wave64/422D/snapshot.log)仅 [UI 测试文件](../../../output/i18n-20261213/wave64/422D/changes.txt)有变化。两次测试间隔了应用修复，旧构建与本次分开判定。

### 原生复测结果

iPhone 17 模拟器，iOS 26.2，默认字号、竖屏、简中。独立文件库和模拟会员。[单项通过，无跳过](../../../output/i18n-20261213/wave14/review-zdgc/summary.json)。从「基本功」第一课进入「定杆停点」，录入 2/15 和 steady stroke，结束后填入 session note，收起键盘，点击「完成」和「保存训练」。终止应用，去掉课表与课例启动参数后重启。核对只有一条训练记录，首组 2/15、专项 2/105，两段原文均保留，打开「编辑数据」。此次未改分。用的是普通保存入口。另一个「保存并查看历史」入口的失败重试沿用[保存与重试](WAVE10.md)和[三语实点](WAVE256.md)。

- [十张原图与控件树](../../../output/i18n-20261213/wave14/review-zdgc/index.html)从深色训练页到重启后的浅色历史页。详情滚动后与读数验证帧展示相同位置，两帧分别留存。历史上 12 个没有数据依据的绿勾另列 424D。这里的通过只描述上述操作与字段。
- [原始结果](../../../output/i18n-20261213/wave14/remote-zdgc/evidence/tests.xcresult) · [包内资源](../../../output/i18n-20261213/wave14/bundle-zdgc.json) · [附件核对](../../../output/i18n-20261213/wave64/422D/zdgc-review.log) · [本地浏览核对](../../../output/i18n-20261213/wave64/422D/browser.log)。传输中断后复用 1,083 个已收文件的硬链接，补齐结果，逐文件校验后只解除中断暂存目录的链接，[1,389 份验收文件复核一致](../../../output/i18n-20261213/wave64/422D/resume.log)。
- [阶段汇总](../../../output/i18n-20261213/wave64/422D/status.log)为 981 条范围内结果，440 个方法、机型与系统组合，最近一次通过 438 组。[历史对照](../../../output/i18n-20261213/wave64/422D/after.log)保留 175 条失败，另有两条旧诊断排除在验收之外。[四种浏览宽度](../../../output/i18n-20261213/wave64/422D/filters.log)核对 740 个链接、首课路径、页面和失败筛选。[56 批跟踪](../../../output/i18n-20261213/wave64/422D/current/matrix.tsv)对全部界面用例按方法、机型和系统分开处理。两项 SE 第三代 iOS 17.0 的两球回归仍留在 B7，第二代通过不能代替第三代。

[本轮受管临时目录已归还](../../../output/i18n-20261213/wave64/422D/returned.log)，保留原包、截图与送测源。
