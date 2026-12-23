# 计划详情的课时和未开始状态

2026-12-17 · T2、T3 · FL-391 · [逐课估时对照](../../../output/i18n-20261213/wave64/322D/duration.html) · [计算口径](WAVE320.md)

## 原因和改动

[英](../../../output/i18n-20261213/wave14/review-zbp/lesson-plan-en.png)、[繁](../../../output/i18n-20261213/wave14/review-zbp/lesson-plan-zh-Hant.png)两张 ZBP 深色原图中，未开始状态、课卡的 95 分钟和专项的 90 分钟均使用三级文字色。背景取各自文本框内最常见的颜色，RGB 均为 44、44、46。[六处笔画对比度](../../../output/i18n-20261213/wave64/322D/before.log)都是 2.44∶1。两图来自 iPhone 17 Pro 模拟器 iOS 26.2，旧批次另有失败，未按整批通过计算。

对照[源码差异](../../../output/i18n-20261213/wave64/322D/diff.log)，修改前两份文件与 ZBP 快照相同。[计划详情](../../../CuePhys/Features/Training/Views/PlanDetailView.swift)的未开始状态、缺计划时的回退和课卡估时，以及[阶段时间线](../../../CuePhys/Core/Components/BTPhaseTimeline.swift)的分钟改用已有的 btTextAnnotation。保留其他状态颜色、箭头、字号、间距、计量和排课。该时间线在正式代码中只有计划详情一个调用处。

[测量程序](../../../output/i18n-20261213/wave64/322D/contrast.cjs)先验原图和对应控件树摘要，取第一阶段第一课的三个文本框，以实际像素的 sRGB 相对亮度比第 99 百分位估计笔画对比度，同时记录最大值。沿用[历史工具](WAVE178.md)的 4.5∶1 检查值。此法用于局部筛查，未涵盖其他状态和整页无障碍。

## 估时复核工具

[逐课对照](../../../output/i18n-20261213/wave64/322D/duration.html)直接读取上一批 [129 行课表](../../../output/i18n-20261213/wave64/320D/lessons.tsv)及[三语 387 条读数](../../../output/i18n-20261213/wave64/320D/native.json)。可筛选有无固定开场、独立热身和页头差异。点击「核对全能精选」后选「没有独立热身」，可见前七课。[离线浏览器回归](../../../output/i18n-20261213/wave64/322D/verify-duration.log)核对筛选数量、展开 129 课后的宽度，320、402、1100 像素下均无水平溢出。此页用来审核数据，App 的界面只看原始截图。

## 原生结果

Mac mini 使用 iPhone 17 Pro 模拟器，iOS 26.2，402 × 874 pt，默认字号。快照 `572be24961cafdf3c4837fa0eaf05a2afadc894152e269544f3763fcd26e8834`。[五项 UI 测试](../../../output/i18n-20261213/wave14/review-zdee/summary.json)通过，零失败、零跳过。[逐项结果与设备归还](../../../output/i18n-20261213/wave64/322D/verify.log) · [原始结果包](../../../output/i18n-20261213/wave14/remote-zdee/evidence/tests.xcresult)。

- 从正式训练首页选择入门计划并打开基本功。浅色与深色各测三语，核对第一阶段第一课未开始、约 95 分钟和专项 90 分钟。[六张原图与控件树](../../../output/i18n-20261213/wave64/322D/review/index.html) · [逐框结果](../../../output/i18n-20261213/wave64/322D/after.log) · [几何复核](../../../output/i18n-20261213/wave64/322D/geometry.log)。
- [另三项操作](../../../output/i18n-20261213/wave14/review-zdee/index.html)用三语分别收起前两阶段，核对第三阶段第一课「定杆停点」、热身 5 × 10、专项 7 × 15。取消选课后操作禁用，重选可加入。回首页后只出现一个对应日程项，保留入门筛选。使用隔离内存库和模拟权益，未触及用户记录。原图与控件树共 18 对。
- [测试代码](../../../CuePhysUITests/CueLanguageUITests.swift#L1210)两条路径共用入门计划入口。不同于上述第三阶段的试点课，第一阶段的两项动作尚未接入目标语。英文和繁中原图中保留了简中动作名和来源提示。

| 验收对象 | 简中 | 繁中 | 英语 |
|---|---|---|---|
| 深色，三处读数各自对比度 | 8.00∶1 | 8.00∶1 | 8.00∶1 |
| 浅色，三处读数各自对比度 | 8.25∶1 | 8.25∶1 | 8.25∶1 |
| 未开始与课卡时长之间 | 8.0 pt | 8.0 pt | 8.1 pt |

同语浅深色下这三处读数、页头估时、底部按钮的控件框一致。繁中、英语与同机型旧图的上述坐标一致。英语阶段标题自然换行，三个读数没有省略或互相遮挡。六张图的外观复核和限制见[审图记录](../../ui-reviews/UR-20261217-i18n-plan-readings.md)。

## 构建、失败和保留

1. [最初编译](../../../output/local-test-runs/804df6d1543e4872892f3dc2cfb9ff5f/evidence/build.log)中，测试辅助方法遗漏返回两个首页控件引用。修复后，[本机 Debug 成包](../../../output/local-test-runs/4a0673739ed447098ff578d36934c7e8/evidence/bundle.json)成功，现有临时机保留给用户评审，[设备名额限制](../../../output/i18n-20261213/wave64/322D/run.log)使本机测试没有启动，未计为通过。未触碰已保留设备。
2. [本机无签名模拟器 Release](../../../output/local-test-runs/5848a420c632462e9ada9b43334e4c96/evidence/language.json)仍以简中为开发语言，主包和扩展无额外语言声明，试点文件为 0，704 张精讲图和 74 张缩略图校验通过。[两包比对](../../../output/i18n-20261213/wave64/322D/paired.json)显示本机 Debug 与 Release 共 1,006 个 Swift 文件摘要全部相同。远端 Debug 仅 FreePlayView 编译拆分不同，所测页面未进入该文件。[远端实包](../../../output/i18n-20261213/wave14/bundle-zdee.json)主包和扩展界面表摘要一致。
3. 导出附件时，Xcode 更新本机结果包内的 SQLite 索引，首次归档校验拦截。保留该衍生索引，从远端取回原始索引，对照清单后还原，重新核验 [167 个证据文件](../../../output/i18n-20261213/wave64/322D/index-restore.log)。导出脚本改为读取审查副本。按[队列回执](../../../output/i18n-20261213/wave14/complete-zdee.log)和[临时副本记录](../../../output/i18n-20261213/wave64/322D/returned.log)归还构建工作区，保留冻结源码和原始验收。

[历次原生界面索引](../../../output/i18n-20261213/evidence.html)同一方法、机型和系统分组后，最近结果 363/364 通过。保留 [4C 已撤下的原基线失败](WAVE196.md#模版历史失败复核)。这些结果跨多个版本。[56 批追踪](../../../output/i18n-20261213/wave64/322D/current/matrix.tsv)中 53 批有局部界面证据、1 批有局部单元证据、2 批为静态核对。首课仍待真实读者与教练审校，未开放大规模接入。
