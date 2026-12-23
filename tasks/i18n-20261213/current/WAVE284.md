# 三语界面参数与角度预测的答案

2026-12-16 · L1、A7 · [主方案](../PLAN-v1.md) · [界面验收](../UI-ACCEPTANCE.md)

## 单位间距引起的异常

现有三语原稿均能显示答案。用本机 Swift 编译[实际语言读取代码](../../../CuePhys/Core/Localization/CueLanguage.swift)和[结果卡的原函数](../../../CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift)，仅用小型结构提供用户估角 45、实际角度 47.6，逐次改测试目录里的英语资源。原文件不动。[复现脚本](../../../output/i18n-20261213/wave64/284D/probe.py) · [修订前](../../../output/i18n-20261213/wave64/284D/before.log) · [修订后](../../../output/i18n-20261213/wave64/284D/after.log)

| 样本 | 原显示 | 修订后 |
|---|---|---|
| 正常英文 | Your answer 45° · Actual 48° | 相同 |
| 实际角度在前，估角与度数间有空格 | Actual 48° / Your estimate {guess} ° | Actual 48° / Your estimate 45° |
| 两个单位都丢失 | Estimate {guess}, actual {actual} | 你答了 45°，实际是 48° |

原因在于资源只按参数名与出现次数验收，答案卡要把数值和度数一起加粗，查找时要求紧邻。在内部候选的资源读取阶段，只对 quizResult 处理度数前的排版空格。若缺少度数符号，只舍弃这条译文，保留诊断的语言和键。没有修改常规文案、分数、精度或题目数据。[新增单元用例](../../../CuePhysTests/CueLanguageTests.swift)覆盖两语的普通空格、不换行空格、窄不换行空格、语序变化、缺单位与错单位，并比较整张表。

## 参数和消费者

[SwiftSyntax 调用提取](template_calls.swift)按接收者跟踪连续替换，隔离嵌套参数内的操作。[复核工具](check_templates.py)读取真实三语表，按参数名和数量对照直接使用、复数分支、辅助函数和可变键。由源表达式确认 14 个辅助函数仍执行约定的替换。读取前后同时核对 Swift 及语言表摘要。

- [扫描结果](../../../output/i18n-20261213/wave64/284D/verified/summary.json)涵盖 554 份 Swift 文件，每语 4,166 个键。482 个带参数的键中，445 个能在直接调用中定位，另 37 个通过变量分支对照。[逐项明细](../../../output/i18n-20261213/wave64/284D/verified/templates.tsv)同一键在多个入口可重复出现。变量分支按文件、调用、入参和对应键复核，不证明每个分支都已在设备上触发。
- 分步处理的调用单列。角度卡按度数替换富文本，切角提示按条件补厚度，星期名称在遍历日历时补齐。自由击球用简中模板提取球号，题库球形不足时单独补数量。解球第一库和每日规则无复位分支共用参数，当前模板不消耗其中一项。
- 直接执行历史摘要、球形复制和删除、训练首页、计划列表中 8 处实际显示表达式。每语分别输入 3 组带花括号、百分号、换行、组合字符的名称，72 次均与一次性插入的预期一致。只核对生成的字符串，未写账户数据，不代表跨设备同步验证。
- [反例](test_templates.py)包括参数错名、连续重复替换、内部调用填到外层、漏消费者、辅助函数漂移和同名前缀。连同旧测试共[213 项通过](../../../output/i18n-20261213/wave64/284D/full-tests.log)。[直接文案](../../../output/i18n-20261213/wave64/284D/ui/summary.json)和[调用清单](../../../output/i18n-20261213/wave64/284D/display/summary.json)均无新增未分工项。

## 复验入口

在仓库根目录执行，输出使用新的目录。发现未登记的动态键时，核对选键分支和参数后再维护 DYNAMIC。真实页面测试与静态检查分开记录。

```sh
python3 -B tasks/i18n-20261213/current/check_templates.py output/i18n-20261213/review-templates
python3 -B -m unittest discover -s tasks/i18n-20261213/current
```

[源码和简中读回](../../../output/i18n-20261213/wave64/284D/native-verified.json)核对候选快照的六个直接相关文件。分别在非 Debug 模式编译改动前后语言模块，简中 4,166 个值全部一致，切换至未启用语言仍回到简中。[上次整包检查](WAVE282.md)对应修订前的应用。本轮仅改 Debug 资源校验和测试，未另建 Release 整包。

## 小屏原生复验

ZDDB · 259d1e9525 · iPhone SE 第三代，iOS 17.0，375 pt，模拟器。共[10 项通过](../../../output/i18n-20261213/wave14/review-zddb/summary.json)，[九项单元与一项三语界面](../../../output/i18n-20261213/wave14/review-zddb/tests.json)，[18 对原图与控件树](../../../output/i18n-20261213/wave14/review-zddb/index.html)。用测试参数固定 47.6°，按 4、6、删除、5 后提交。三语[答案卡](../../../output/i18n-20261213/wave64/276D/inspect-zddb-quiz-answer.png)显示估角 45°、实际 48°、误差 3°，两处角度均加粗。[最近记录](../../../output/i18n-20261213/wave64/276D/inspect-zddb-quiz-recent.png)保留 47.6° 和偏低 2.6°，重置确认选择取消后读数相同。受损资源用例在内存与独立 Swift 进程验证。原生页面用完整资源。

**卡片下方入口未通过。** [英文原图](../../../output/i18n-20261213/wave14/review-zddb/language-quiz-answer-en.png)与[繁中原图](../../../output/i18n-20261213/wave14/review-zddb/language-quiz-answer-zh-Hant.png)显示简中「角度练习」。三语的按钮区域均只有 30 pt 高。原自动断言验证了答案与返回，没有核对这个入口。另开[结果页入口修订](WAVE286.md)。
