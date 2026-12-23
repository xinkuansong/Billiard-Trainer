# 训练录入中的组序和计量

2026-12-17 · G2、T1 · [混合计量写入与读取](WAVE302.md) · [三语 UI 验收](../UI-ACCEPTANCE.md) · [原始计量合同](CONTRACT.md)

## 复现

iPhone 17 Pro 模拟器 iOS 26.2 竖屏，原生训练页的单动作测试入口。由包内 c065、c060 计算推荐训练量。两者当前都是 8 组、每组目标 15。每个动作分别启动，测试点按总览底部的切换按钮，再读取单项页。常规字号三语，最大辅助字号分别测 c065 英文和 c060 繁中。这个入口跳过首页和选课，不代表从首页进入的导航已经复验。

[ZDDW 八张原图与控件树](../../../output/i18n-20261213/wave14/review-zddw/index.html) · [逐行记录](../../../output/i18n-20261213/wave64/302D/labels-zddw.tsv)。旧包的两项用例成功取得画面，在 64 行里查到 64 次计量错配。c065 顶部把没有杆位的组显示成 Shot 1 of 8，行标签却以 Set 1 开头。c060 防守需要保留杆位，单次防守成功并不要求进球。旧表头、行标签、动作卡及合计均套用进球文案。

## 修改范围

- [训练模型](../../../CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift)继续用原有分类得出计量。仅当按局或按次且没有杆位或走位链时，顶部跟随行号显示组序。删除导致组号不连续时保留原组号，省略可能误读的分母。重复型保留杆位，走位链保留遍序和杆序。
- [总览](../../../CuePhys/Features/Training/Views/ActiveTrainingView.swift)与[单项](../../../CuePhys/Features/Training/Views/DrillRecordView.swift)向[动作卡](../../../CuePhys/Core/Components/BTExerciseRow.swift)和[计分表](../../../CuePhys/Core/Components/BTSetInputGrid.swift)传递同一计量。简繁中合计和读屏分别标局、次，英文使用 rack、attempt 并随分母变复数。无计划 ID 的通用标题沿用计划训练词条。未用译名匹配动作或改写历史原文。测试入口显示的动作原名仍是中文快照。
- [计量用语 M03–M07](P2-WAVE4.md)与[c065 既有裁定](P2-WAVE38.md)区分成功次数和胜局。当前包内 74 个动作中，c065 按局，c037、039、060、064、068、070、079、081 按次。保留原有训练量、达标条件与用户自评。c065 默认 8 × 15 按目前程序展开，是否适合作为实际建议训练量需另行确认，不以本次语言修正改变。
- [原生 UI 测试](../../../CuePhysUITests/CueLanguageUITests.swift)核单动作入口与首页首课入口。[输入表回归](../../../CuePhysTests/CueGridTests.swift)核单复数、全角草稿、删除后组号和原有按球文案。设备运行的实际组合见下方证据。

## 球桌页面局部复核

沿用[训练记录页](WAVE276.md)和[同场切语](WAVE280.md)。TP01 按业务调整，单动作直达与首页路径分别记。TP04、09 继承，核组三语进度、标题、窄屏、默认与辅助字号、输入框及朗读语义。TP24 按业务调整，仅把按局和按次的非法成功数提示改为中性文案。TP26 继承，录入草稿与已保存成绩分离。TP32 保留嵌入式示意，TP02、29 的比例和球位未改，未重新测量。TP35、36 继承，原生原图、辅助功能树、人工实听分开登记。本轮未重新验收球桌操作、真机手感和全部窗口。

## 两个屏幕的实测

- 修订快照 a8c85773ced8，[常规屏 9/9](../../../output/i18n-20261213/wave64/302D/verify-zddx.log)和[小屏 8/8](../../../output/i18n-20261213/wave64/302D/verify-zddy.log)通过。小屏为 375 pt 的 iPhone SE 3 模拟器、iOS 17.0，常规屏为 402 pt。两机都点按了单项切换，最大辅助字号检查了首对输入框可命中。常规屏另从首页展开当天安排，打开首课，实际录入 c010。小屏另核通知语言替换的原到期时刻、替换失败保留原内容、已拒绝不重弹、已过期不重播。通知使用测试替身。
- [常规屏 8 个状态](../../../output/i18n-20261213/wave64/302D/labels-zddx.tsv)与[小屏 8 个状态](../../../output/i18n-20261213/wave64/302D/labels-zddy.tsv)合计 128 行和 256 个输入标签。包括未滚到的行，逐一比对进度、量词和原组号。常规屏列间最小净距 12 pt，小屏 6.5 pt。最短边均为 44 pt。另将末行、合计和进度分别改错，[每机 24 项反例](../../../output/i18n-20261213/wave64/302D/units.log)均被识别。
- [截图逐帧检查](../../../output/i18n-20261213/wave64/302D/screens.tsv)发现[常规屏简中 c065](../../../output/i18n-20261213/wave14/review-zddx/lesson-unit-drill_c065-zh-Hans.png)及[小屏繁中 c060](../../../output/i18n-20261213/wave14/review-zddy/lesson-unit-drill_c060-zh-Hant.png)只拍到状态栏。保留原始文件，画面不计通过。另有[小屏英文大字](../../../output/i18n-20261213/wave14/review-zddy/lesson-unit-drill_c065-en-large.png)在 Success 的最后一个字母前换行，输入框相差 51 pt。详见[复核和补采](WAVE306.md)。
- [源码比对](../../../output/i18n-20261213/wave64/302D/paired-builds.json)核对 1,006 份 Swift 文件，远端 Xcode 26.2 沿用自由练习页表达式分段兼容，常规与小屏同一快照。[本地 Release](../../../output/local-test-runs/fda902d6b7964a488f5760de693583f5/evidence/language.json)保留简中，试点文件 0，精讲图 704，缩略图 74。无签名模拟器包。原始结果留存，[常规](../../../output/i18n-20261213/wave14/complete-zddx.log)和[小屏](../../../output/i18n-20261213/wave14/complete-zddy.log)的受管构建临时副本已归还。
