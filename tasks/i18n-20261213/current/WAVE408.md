# 角度输入、末题与取消

2026-12-17 · [方案](../PLAN-v1.md) · [上批验收](WAVE400.md) · [界面标准](../UI-ACCEPTANCE.md)

## 键盘范围和读数

[产品约定](../../ANGLE-AIM-TRAINING-RULES-20261015.md)及[角度键盘](../../../CuePhys/Features/AngleTraining/Views/NumericKeypadHUD.swift)限定 0° 到 90°。界面只有整数字键。原先有输入就能提交，两个模型会拒绝 91°，不会记成绩。角度预测先收起键盘，再打开会清空，场景估角则留在输入阶段。原先的[英文控件树](../../../output/i18n-20261213/wave14/review-zddb/language-quiz-entry-en-tree.txt)将数字与度号拆开。「取消」的框简繁中为 25 × 14.5 pt，英文 39 × 14.5 pt。[场景键盘](../../../output/i18n-20261213/wave14/review-zbg/language-angleTraining-en-input-tree.txt)原有 44 × 44 pt。[六份原树复算](../../../output/i18n-20261213/wave64/408D/before.log)只说明布局尺寸，未追认旧版边缘点按。

本次两处键盘保留三位草稿、退格和取消。范围外不能提交，仍能改回有效值。[预测题](../../../CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift)收到有效结果再收键盘。场景键盘在题号下方补范围，保留目标袋与读数。数字与度号合成一个辅助读数，占位零不当成已输入 0°。两页「取消」统一至少 44 × 44 pt。未改模型范围、题目计算、计分、预留、扣次与持久化。

[从送测版本抽取的判定](../../../output/i18n-20261213/wave64/408D/domain.swift)遍历整数字符串 0 至 999，接受 91 个、拒绝 909 个。另核对已有小数、空输入、非有限值及异常字符。[小数点对照](../../../output/i18n-20261213/wave64/408D/domain.log)只对比格式化样例，未切换系统地区。现有已存小数沿用原值，未为键盘新增小数键。

## 额度与总结

- [场景设置](../../../CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift)在开始前检查上限。非会员满额时先打开会员页。正常进入[估角](../../../CuePhys/Features/AngleTraining/Views/SceneAimingView.swift)和[瞄准点](../../../CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift)已有当前题。最后一题保留答案，点总结才结束。此时仍保留原题。上一批 5 题卡要求无当前题且未结束，普通末题流程不经过它。预测题 20 题为另一项额度。
- [估角模型](../../../CuePhys/Features/AngleTraining/ViewModels/AimingQuizViewModel.swift)先前在判断能否出新题前就推进题号，第一题即满额时可能显示 2，满轮可能显示 16/15。本次只在成功安装新题时推进题号，已结束不再前进。此项由代码推导，未取得修改前 16/15 的原图。
- [完整轮单测](../../../CuePhysTests/SceneTrainingRulesTests.swift)核对 15 个题号、末题 ID 与首答数。[场景界面测试](../../../CuePhysUITests/SceneTrainingRulesUITests.swift)用独立测试数据模拟已用 4 题，实际提交最后 1 题，核对原题、次数、总结、点重新开始和关闭会员页后的状态。[预测题测试](../../../CuePhysUITests/CueLanguageUITests.swift)保留原先末题成绩和重进断言，补查空输入、0°、91°、退格改成 90°、边缘取消和重新输入 45°。没有真实身份或支付操作。

## 球桌局部检查

沿用 [P09a](../../table-page-adaptation/P09a-ANGLE-TRAINING-2D.md)、[P09b](../../table-page-adaptation/P09b-ANGLE-TRAINING-3D.md) 和 [P10](../../table-page-adaptation/P10-AIM-POINT.md)。TP07、09 继承紧凑仪表、键盘净距与辅助读数，TP13 按答题业务调整为越界不可交，TP20 继承已有设置与范围。TP24、26、33 继承答案保留、首答次数、项目限额和显式总结。TP35、36 逐项记录。没有调整球台、运动、视角或全局布局规则。3D、其他设备、跨进程恢复、真机实听及连续实际打满 5 题另验。

## 送测

[408D](../../../output/i18n-20261213/wave64/408D/submit.log)快照 798d5b26ca1b，4,998 项输入中 7 项变化。[14 个选择器](../../../output/i18n-20261213/wave14/selectors-zdfv)。

[同源未签名 Release](../../../output/i18n-20261213/wave64/408D/paired.log)构建通过，4,998 项输入、1,013 份 Swift 一致，结束时未发现 Swift 漂移。[主包和扩展](../../../output/local-test-runs/431382fa880b4e1bb6ce8f71111ec3d4/evidence/language.json)仅简中，试点文件零，704 张配图和 74 张缩略图。[原有离线测试](../../../output/i18n-20261213/wave64/408D/all.log)303 项通过。

## 历史回归和新测试分开计数

补核新用例的分类时发现，之前的检查只能发现已分工的用例没有进索引。未分工且未进索引的用例会同时漏掉。[从原始测试反查](../../../output/i18n-20261213/wave64/408D/raw-before.log)在本轮 UI 实测前共 963 次。补入[9 次配套回归](../../../output/i18n-20261213/wave64/408D/restored.tsv)，其中 14ZA 多选弹层失败和 14ZF 复测通过均保留。另补两个时期登录后的同步选择、今日安排与历史入口等。按原用例实际语言归档，不能把单语回归计为三语通过。

[修订后的历史索引](../../../output/i18n-20261213/wave64/408D/index-preview.html)共 961 条，432 组，429 组最近通过。两次「总数小于成功数」操作只作诊断，不能由测试进程退出码判业务通过。14Y 未运行的三个选择器仍在原批注明。[14Y 与后续实测](WAVE196.md#结果汇总与未过项)。

[索引工具](evidence_index.py)在带上 `--methods` 和 `--all-ui` 时逐项比对原始用例、结果、批次和分工，漏收、漏分工及异名诊断都不能代替原用例。[32 项索引测试](../../../output/i18n-20261213/wave64/408D/index-tests.log)含新增两项，覆盖 6 个场景末题方法的分类规则、无归属的旧失败和用例类名未以 UITests 结尾的 UI 测试包。与原有离线测试有重叠。

## 408D 复核

[原始结果](../../../output/i18n-20261213/wave14/review-zdfv/summary.json)11/14。5 项单测、6 项场景界面通过，3 项预测题在空值检查处失败。保留[24 张原图与控件树](../../../output/i18n-20261213/wave14/review-zdfv/index.html)和[原包](../../../output/i18n-20261213/wave14/remote-zdfv/evidence/tests.xcresult)。网络中断后[续传并核对 1,703 项](../../../output/i18n-20261213/wave64/408D/resumed.log)。[模拟器已释放租约](../../../output/i18n-20261213/wave64/408D/lease.log)，[失败现场保留](../../../output/i18n-20261213/wave14/complete-zdfv.log)。

1. 场景估角输入 999°，三语均显示合法范围，提交禁用。[39 个键](../../../output/i18n-20261213/wave64/408D/angles.log)都至少 44 × 44 pt。退格改为 90° 后完成第 5 题，题号仍是本轮第 1 题。场景估角和瞄准点都能从答案进入总结。点重新开始再关闭会员页，[三语题数、正确率和平均误差](../../../output/i18n-20261213/wave64/408D/summary.log)前后一致。实点了关闭控件，未购买、恢复或登录。
2. [繁中估角](../../../output/i18n-20261213/wave14/review-zdfv/language-last-angleTraining-zh-Hant-summary.png)视觉退回。上一题答案纵向范围 128–146 pt，与 138 pt 起的总结标题叠了 8 pt，返回后仍在。[原树](../../../output/i18n-20261213/wave14/review-zdfv/language-last-angleTraining-zh-Hant-summary-tree.txt)中答案框与总结框交叠 1,292 平方点。球位会改变避让结果，不能归因为繁中翻译过长。
3. 预测题的[执行日志](../../../output/i18n-20261213/wave14/remote-zdfv/evidence/tests.log)三次都查询了提交键后继续查询空读数，说明提交已禁用，隐藏的辅助节点仍被检出。未断言真机会念出占位零。三次均未运行后续的越界纠正步骤。
4. [更新后的 305 项离线测试](../../../output/i18n-20261213/wave64/408D/final-offline.log)通过，包括索引反查。加入原生批后 当时的 970 条结果均已对应到具体范围。

## 410D 与 412D

410D 只在非空时建立辅助读数，空输入继续保留视觉占位零。拆开两个空值断言，保留原要求。发现估角叠字后，在[远端作业仍排队时撤回](../../../output/i18n-20261213/wave64/410D/cancel.log)，没有运行该批 UI。408D 至 410D 另含测试规则以及并行仪表、蛇彩测试文件的变化，未将它们计入本范围修改。

412D 在此基础上仅变更[估角信息层](../../../CuePhys/Features/AngleTraining/Views/SceneAimingView.swift)和[对应界面断言](../../../CuePhysUITests/SceneTrainingRulesUITests.swift)。总结期间不挂载上一题答案或目标袋文字。保留题号和原有结算数据。打开和关闭会员页后都检查。只复测[输入边界与两组用到键盘的三语用例](../../../output/i18n-20261213/wave14/selectors-zdfx)，沿用 408D 瞄准点、完整轮和额度单元结果。

### 412D 同机型复验

[原生 7/7](../../../output/i18n-20261213/wave14/review-zdfx/summary.json)。iPhone SE 第二代模拟器、iOS 17.0，6 项界面、1 项输入单测，无跳过。[177 项逐文件核验](../../../output/i18n-20261213/wave64/412D/zdfx-review.log)，[原始包](../../../output/i18n-20261213/wave14/remote-zdfx/evidence/tests.xcresult)。[24 对截图与控件树](../../../output/i18n-20261213/wave14/review-zdfx/index.html)来自这一轮，已逐组复看。[预览页](../../../output/i18n-20261213/wave64/412D/browser.log)在 375 和 1024 宽度下各核 51 个本地链接。网页宽度不增加设备覆盖。

- 预测题三语均通过空值、0°、91°、改回 90°、取消和再答。按键相对坐标 (0.12, 0.15) 处取消后仍剩 1 题。重开输入 45°，题目实际 47.6°，结果按原规则显示 48° 和误差 3°，均差 2.6°，剩 0 题。再次进入无错误作答引导。
- [两种键盘共 78 个按键](../../../output/i18n-20261213/wave64/412D/angles.log)逐一核对位置、尺寸和禁用状态。三种语言取消框均为 44 × 44 pt。场景 999° 在原处改成 90° 后才提交，题目 ID 未变，首答 0 → 1，已用 4 → 5。场景题为随机出题，各轮数值不同。没有在原题上强制复制上轮的 48.1° 结果。
- [三语 6 个总结画面](../../../output/i18n-20261213/wave64/412D/summary.log)在初次结算与关闭会员页后都没有答案、目标袋提示与标题叠字。题数、正确率和均差保留。[前后原图与分项验收](../../ui-reviews/UR-20261217-i18n-angle-entry.md)。
- [410D 本机 Release](../../../output/i18n-20261213/wave64/410D/paired.log)通过。期间改动的 2 份 Swift 代码在 [412D 同源 Release](../../../output/i18n-20261213/wave64/412D/paired.log)重新构建，快照 1bb3870bd4e1，核对 4,998 项输入和 1,013 份 Swift，结束时无源文件漂移。[主包和扩展](../../../output/local-test-runs/eb1cdcb2a3b645518c09bb6a0be46f32/evidence/language.json)只启用简中，试点文件 0。[Debug 资源](../../../output/i18n-20261213/wave14/bundle-zdfx.json)同 406D。试点引用 44 张，40 张含原图底栏。共用图片不代表图中文字都已验收。
- [跨批汇总](../../../output/i18n-20261213/evidence.html)从 978 次原始 UI 执行中分出两次诊断，剩余 976 条均分到[主批](../../../output/i18n-20261213/wave64/396D/current/matrix.tsv)，[核对结果](../../../output/i18n-20261213/wave64/408D/raw.log)。按方法、设备和系统取最近一次，438 组中 435 组通过。[三个未通过组](../../../output/i18n-20261213/wave64/408D/after.log)为旧基线 4C 和 SE 第三代两球用例，未用其他机型覆盖。历次通过和失败都保留。
- [本机暂存核对](../../../output/i18n-20261213/wave64/412D/returned.log)与[远端归还](../../../output/i18n-20261213/wave14/complete-zdfx.log)已完成，保留验收原件和源码快照。
