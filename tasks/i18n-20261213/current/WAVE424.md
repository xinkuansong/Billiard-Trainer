# 历史详情中的成绩与确认状态

2026-12-17 · H1、X3 · [首课重启过程](WAVE420.md) · [人工验收](HUMAN-ACCEPTANCE.md)

## 从原图查到的问题

422D 录入「定杆停点」首组 2/15 后写入两段心得并保存，未逐组点确认。[训练中](../../../output/i18n-20261213/wave14/review-zdgc/lesson-before-score.png)第一组右侧是空圈。[重启后的历史](../../../output/i18n-20261213/wave14/review-zdgc/lesson-before-detail.png)和[向上滚动后](../../../output/i18n-20261213/wave14/review-zdgc/lesson-before-verified.png)每一组都有绿色的勾。[同一页控件树](../../../output/i18n-20261213/wave14/review-zdgc/lesson-before-detail-tree.txt)共 12 个勾，系统为这些图片提供了「已选择」标签。另核旧版中两项同分的记录，三语各两组均带勾。[原始计数](../../../output/i18n-20261213/wave64/424D/before.log)按页面分别列出，滚动前后不重复计组。

## 哪些状态有依据

- [当场总结](../../../CuePhys/Features/Training/Views/TrainingSummaryView.swift#L337)能读取每组的 isCompleted。零分也可以完成，有进球也可能尚未确认，沿用[总结验收](WAVE376.md)。
- [保存草稿的每组数据](../../../CuePhys/Data/Services/TrainingCompletionDraft.swift#L28)、[写入路径](../../../CuePhys/Data/Services/TrainingCompletionDraft.swift#L138)和[历史模型](../../../CuePhys/Data/Models/DrillSet.swift)均没有逐组确认标志。整课进度、时长和是否达标也不能代替逐组确认。
- [历史详情](../../../CuePhys/Features/History/Views/TrainingDetailView.swift#L496)去掉无条件显示的勾。组号、成绩、计量、球形、心得、来源、时间和编辑入口照旧。三语[同分测试](../../../CuePhysUITests/CueLanguageUITests.swift#L3480)在详情和编辑返回后检查没有此标记。无需改写旧记录或新增存储、迁移和同步字段。

## 验证版本

[4,998 项输入核对](../../../output/i18n-20261213/wave64/424D/scope.log)和[Swift 差异](../../../output/i18n-20261213/wave64/424D/scope.diff)显示，与 422D 相比，只变更历史详情、一处测试断言和测试角色说明。恢复的 4C 操作代码逐字节相同。前后均基于模拟会员，重启路径使用独立文件库，同分对照使用独立内存库。

[本机未签名 Release](../../../output/local-test-runs/40963554c4424cd59d6930625b31b105/evidence/language.json)主包与扩展只启用简中，精讲共用 704 张图，另有 74 张缩略图，无试点文件。[构建配对](../../../output/i18n-20261213/wave64/424D/paired.log)核对 1,013 份 Swift 与送测源。与工作区相比，唯一不同的 Swift 文件是测试副本附加的 4C 方法。[构建后再核对](../../../output/i18n-20261213/wave64/424D/post-release.log)确认工作区的应用源码与送测版本相符。

## 424D 复核

[首课重启与三语同分样例](../../../output/i18n-20261213/wave14/review-zdgd/index.html)均在 iPhone 17 模拟器、iOS 26.2、402 × 874 pt、竖屏默认字号实测。[两项通过，无跳过](../../../output/i18n-20261213/wave14/review-zdgd/summary.json)。22 张截图各有同次控件树。[原始结果](../../../output/i18n-20261213/wave14/remote-zdgd/evidence/tests.xcresult) · [附件校验](../../../output/i18n-20261213/wave64/424D/zdgd-review.log) · [续传校验](../../../output/i18n-20261213/wave64/424D/resume.log) · [Debug 内部包](../../../output/i18n-20261213/wave14/bundle-zdgd.json)。

- [五组原图对照](../../../output/i18n-20261213/wave64/424D/comparison.html)逐项核对图像与控件树摘要，再取整页的组号、成绩、累计、原笔记与勾数。[逐项核对记录](../../../output/i18n-20261213/wave64/424D/diff.log) · [浏览宽度与链接](../../../output/i18n-20261213/wave64/424D/comparison.log)。
- 简中首课保存后冷启，历史仍只有一条。12 个错误勾降至零。热身 5 组、专项 7 组，14 处成绩含两项小计，顺序与原值相同。专项首组 2/15，合计 2/105。两段笔记仍为原文，编辑器可打开。
- 两项同分旧记录分别按球和按次，三语详情各从两个勾降至零。核对旧动作名和球形名均保留中文，编辑保存后仍能区分单位。对照旧机为同尺寸 iPhone 17 Pro，系统版本相同。未实听 VoiceOver。
- 查看分享预览时发现，英文概览和明细都先列 B，再列 A，详情与编辑器为 A、B。两个分数均在，原断言未检查顺序。该问题转入 426D 复验。此次只看本地预览，没有对外发送。

[阶段索引](../../../output/i18n-20261213/wave64/424D/status.log)共 983 条，441 组中最近通过 439 组。仍待 SE 第三代原机型两项复测。[56 批各自范围](../../../output/i18n-20261213/wave64/424D/current/matrix.tsv)与[四种窗口核查](../../../output/i18n-20261213/wave64/424D/filters.log)单列。

## 426D · 让历史分享与详情使用同一顺序

[修订前的三语控件树读数](../../../output/i18n-20261213/wave64/426D/before.log)显示三语详情与编辑器都是 A、B。这一次只有英文预览恰好是 B、A。历史分享直接遍历关系数组，读取顺序不保证等于训练次序。语言本身不决定排序。

[从历史生成分享内容](../../../CuePhys/Features/History/Views/TrainingDetailView.swift#L617)改用详情和编辑器共用的[训练次序](../../../CuePhys/Features/History/Views/TrainingDataEditorView.swift#L7)。按 orderIndex 升序，旧数据同序号保留读到的相对顺序。无序号依据时不按动作名、语言或分数另排。未动即时总结的成功率排序、存储和同步。新增[预览断言](../../../CuePhysUITests/CueLanguageUITests.swift#L3531)，按画面纵坐标检查概览与明细中的全部四个名称。

[与 424D 的源码对照](../../../output/i18n-20261213/wave64/426D/scope.diff)单列实际应用和测试差异。原有 4C 临时方法只用于前两次取证，本次使用工作区测试。与前批相比，另外更新了测试角色说明。未改动作数据、预览模板或数据库。[前批工作目录归还](../../../output/i18n-20261213/wave64/424D/returned.log)时保留了完整原始资料。

[本机模拟器 Release](../../../output/local-test-runs/f19cb768f2574546a1b133f6cc698d87/evidence/language.json)只启用简中。与 [75e7033ab61e 的 4,998 项输入](../../../output/i18n-20261213/wave64/426D/paired.log)配对，1,013 份 Swift 均与工作区一致。主包与扩展无内部试点文件，704 张共用图和 74 张缩略图不变。

### 426D 原生结果

[三项通过，无跳过](../../../output/i18n-20261213/wave14/review-zdge/summary.json)。包括关系数组乱序与旧索引相同、三语长名称导出、三语历史详情经编辑返回后进入本地分享预览。[原始结果包](../../../output/i18n-20261213/wave14/remote-zdge/evidence/tests.xcresult) · [逐项结果](../../../output/i18n-20261213/wave14/review-zdge/tests.json) · [Debug 资源](../../../output/i18n-20261213/wave14/bundle-zdge.json) · [归还记录](../../../output/i18n-20261213/wave64/426D/returned.log)。

[十二组原图对照](../../../output/i18n-20261213/wave64/426D/comparison.html)与[逐帧记录](../../../output/i18n-20261213/wave64/426D/order.log)分别核对两版的详情、编辑、分享概览和滚动后明细。原先英文概览和明细的 B、A 都恢复到 A、B。简繁顺序未变化。两张明细卡里的 3/10 分别对应球、次，英文为 shots、attempts。三语均保留旧动作名。[浏览核查](../../../output/i18n-20261213/wave64/426D/comparison.log)覆盖 320、375、1024 三种网页宽度，不计为额外的模拟器机型。此次未分享给他人、写入相册或测试真实身份。

[跨批界面索引](../../../output/i18n-20261213/evidence.html)共 984 条，809 条通过、175 条历史失败。两条旧诊断单独列出。[按方法、机型、系统分组](../../../output/i18n-20261213/wave64/426D/status.log)的最近结果为 439/441。保留 iPhone SE 第三代 iOS 17.0 的两项两球回归待核。[56 批跟踪](../../../output/i18n-20261213/wave64/426D/current/matrix.tsv)与[四种宽度、746 个本地链接](../../../output/i18n-20261213/wave64/426D/filters.log)已核查。跨版本汇总不能作为同一候选包放行依据。
