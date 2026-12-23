# 同场计量在历史和分享中的显示

2026-12-17 · H1、X3 · [原始记录合同](CONTRACT.md) · [旧记录与计分用语](P2-WAVE4.md) · [同课保存重试](WAVE302.md)

简中旧词把防守次数和单人练习的局数也称为进球。当前依照[计分合同 §5](../../../.kiro/steering/content-data-contract.md)使用原始的成功数和总数。只在明确包含「次」或「局」时选用成功数。繁中和英文现有词条已使用成功數和 Successes，不增加词条。保持纯球、空单位和不认识的旧单位原有简中表述。

| 入口 | 文案依据 |
|---|---|
| [历史详情](../../../CuePhys/Features/History/Views/TrainingDetailView.swift) | 整场根据所有已存组决定。逐项合计仅检查各自的组，保留纯球项目原文。 |
| [编辑](../../../CuePhys/Features/History/Views/TrainingDataEditorView.swift) | 表头看本项，朗读标签和超出总数、无效输入的报错看当前行。不同计量可以出现在同一条旧动作中。 |
| [训练分享](../../../CuePhys/Features/Training/Views/ActiveTrainingView.swift) | 取有实际组的训练项，不按成功率排序后的显示位置拼接。 |
| [历史分享与卡片](../../../CuePhys/Core/Components/BTShareCard.swift) | 根据原记录汇总，在本地预览和渲染时传递同一显示标记。未改变成功率、分享条目顺序或任何持久化模型。 |

[旧库迁移](../../../CuePhysTests/CuePlanTextTests.swift)同时保留同一动作的局、球、次三种旧标签。[历史编辑](../../../CuePhysTests/V29W2bTrainingDataEditTests.swift)保留拒绝非法写入、原数据库不变的检查并增加空单位及未知单位。界面测试沿用受保护的内存历史样例，第二个动作已从当前库退役，按原始「次」计量。正式包不注入该记录。

## 构建与兼容

本地首轮构建报告共享语言文件引用了仅在主程序编入的历史格式化方法。[编译记录](../../../output/local-test-runs/3d5484be83f14a5c9f06943fc4e592cb/evidence/build.log)保留。文案辅助结构已移到主程序计分组件，实时活动扩展不再依赖历史视图。最终版包含大字修订。

[无签名模拟器 Release](../../../output/local-test-runs/3508e3e56371486b81622ddda6184bcd/evidence/language.json)主包、实时活动扩展均沿用简中，0 份试点文件，704 张共用精讲图、74 张缩略图。[主程序检查](../../../output/local-test-runs/3508e3e56371486b81622ddda6184bcd/evidence/command.log)确认无混合计量测试参数。[与远端 Debug 逐文件比对](../../../output/i18n-20261213/wave64/302D/final-builds.json)覆盖清单内 1,006 个 Swift 文件，本轮涉及的 16 个文件与送测快照相同。唯一不同为既有的 FreePlayView 表达式分段，供远端 Xcode 26.2 使用。两种包分别验收，未经商店或真实支付。

[247 项离线测试](../../../output/i18n-20261213/wave64/302D/offline.log)通过。[界面残项扫描](../../../output/i18n-20261213/wave64/302D/surface-final.log)沿用既有范围。它不替代人工读图、真机实听、教练复核与地区读者试读。

## 小屏实测

[三语详情和编辑原图](../../../output/i18n-20261213/wave64/302D/history.html) · [本批 10 项实跑清单](../../../output/i18n-20261213/wave64/302D/verify-zdea.log) · [读数与辅助标签](../../../output/i18n-20261213/wave64/302D/check-fit.tsv) · [工作目录归还](../../../output/i18n-20261213/wave14/complete-zdea.log)。

SE 3 模拟器、iOS 17.0、375 pt 竖屏深色、默认字号，Debug 83bfa322db9f。实际操作「记录 → 历史项目 → 编辑成绩 → 保存 → 回到详情」。每种语言保留详情和编辑两张原图。旧动作 A 和 B 均为 3/10，合计 6，成功率 30%。简中 A 仍显示「累计进球 3」，B 显示「累计成功数 3」，整场显示「成功数」。两行输入框分别为「第1组进球数」和「第1组成功数」。繁中、英文按各自词条核对。界面保存未改数值，实际输入改变、失败回滚和旧库重读见自动测试。没有把已退役动作名称换成现行课程名。

[分享卡本地渲染](../../../output/i18n-20261213/wave14/review-zdea/lesson-share-mixed-zh-Hans.png)单独使用测试卡片检查成功数文案，合计 84。这张图与上面合计 6 的历史记录来自不同样例。没有发给联系人，也没有验证系统相册权限或真实送达。
