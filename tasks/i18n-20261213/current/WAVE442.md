# 清台第三步的三问和遮挡检查

[改前实测](WAVE436.md) · [原始课程约定](../../../CuePhys/Resources/Theory/contracts/run-out-flow.json) · [风险报酬决策矩阵](../../../CuePhys/Features/AngleTraining/Theory/TheoryT08View.swift)

## 为什么保留三问

课程的 step_3_check 中，3.1 要比较能不能进、能不能走到位、失误代价是否能接受。3.2 单列进球后是否会被挡住。进入下一步时要同时考虑两项。风险报酬决策矩阵也把三问编号，另列遮挡。旧版[三语控件树核对](../../../output/i18n-20261213/wave64/442D/proof-before.log)中，遮挡都带有第 4 个编号。

[五步流程第三步](../../../CuePhys/Features/AngleTraining/Theory/TheoryFlowView.swift)把遮挡问题和已有说明放在三问后、对照表前的独立提示框。保留各语种原文、原有判断条件与防守分支。课程资源、球形、技术术语和练习数据均未修改。

[回归测试](../../../CuePhysUITests/V30W4TheoryPageUITests.swift)在第三步标题和对照表之间按真实控件位置读取编号，核对它们恰好是 1、2、3 且逐项对应进球、走位和失误代价。单独检查遮挡问题在末问与表头之间。保留原有五个步骤、横滑及返回断言。

## 第二代 iPhone SE 首轮

[三语用例与 25 帧](../../../output/i18n-20261213/wave14/review-zdgm/index.html)在 iOS 17.0 模拟器执行。简中、英文通过，繁中失败。两种通过的语言都能按顺序读到三问和独立提示，再横向滑动表体 121 pt，回看行名。每语 19 个单元都能完整显示，见[控件文字与位置](../../../output/i18n-20261213/wave64/442D/zdgm-risk.tsv)。

繁中滚到第三步时，测试框架读取标题坐标失败。只有速查入口及第一步、第二步画面。由[测试错误](../../../output/i18n-20261213/wave14/review-zdgm/summary.json)中的进程号 49162 对到同一 App 的[崩溃摘要](../../../output/i18n-20261213/wave64/442D/crash.log)。主线程 EXC_BAD_ACCESS，栈顶为字符串比较和 XCTest 自动化的日志回调，调用链中有高日志量隔离和辅助功能多属性读取。不能仅凭该栈判断 SwiftUI 布局崩溃或断定真实用户无风险。首轮失败、原始结果和受管设备均保留，按原机型复测。

另有两次结果回传中断。恢复连接后从本机已有文件接续，重新核对回执和[原始包校验](../../../output/i18n-20261213/wave14/remote-zdgm/fetch-verification.json)。逐文件比对完整目录后[只移除中断传输的相同副本](../../../output/i18n-20261213/wave64/442D/partial-verification.log)，未删除原始验收或远端失败现场。

## 包内检查

[Release 同源对照](../../../output/i18n-20261213/wave64/442D/paired.log)快照 44795d368f0f，4,998 项输入和 1,013 个 Swift 文件。主程序及实时活动扩展均为简中，704 张教学图、74 张缩略图，试点文件 0。[333 项离线测试](../../../output/i18n-20261213/wave64/442D/offline.log)及[18 份试读题面校验](../../../output/i18n-20261213/wave64/442D/distribution.log)均通过。现有译稿与[三语路由对照](../../../output/i18n-20261213/wave64/442D/after.tsv)不变。

## 繁中补测和失败定位

[第一次补测 ZDGN](../../../output/i18n-20261213/wave14/review-zdgn/index.html)沿用 44795d368f0f。iPhone 13 mini 模拟器运行 iOS 17.0，实际窗口为 360 × 639 pt，顶部起点 70.5 pt，画面带系统红条。三问已正确分列。横滑后，测试用移出左边界的「壓力較大」和仍在屏内的「一時的信心」比较行高位置，读取的纵坐标分别为 459.3 和 587.2，断言失败。

[第二次补测 ZDGO](../../../output/i18n-20261213/wave14/review-zdgo/index.html)为 05159823c701。对照两批冻结输入，只有测试代码和测试规则不同。测试改为先保留可见行名位置，滑到右端即保存原图，比较同屏的两格及滑动前的行名位置，滑回再读行名。原有 2 pt 容差保持。繁中 1/1 通过，11 组截图与控件树覆盖五步、风险表往返和回到速查手册。

- [滑动前](../../../output/i18n-20261213/wave14/review-zdgo/routine-zh-Hant-risk-first-tree.txt)与[滑回后](../../../output/i18n-20261213/wave14/review-zdgo/routine-zh-Hant-risk-back-tree.txt)行名均在 587.2 pt。[末列](../../../output/i18n-20261213/wave14/review-zdgo/routine-zh-Hant-risk-last-tree.txt)的「實際把握」与「一時的信心」也都在 587.2 pt。离屏行名的 459.3 按本次窗口缩放和起点换算为 459.3 × 1.125 + 70.5 ≈ 587.2。换算仅用于对读本次控件树，未写入产品或测试断言。
- [繁中逐格核对](../../../output/i18n-20261213/wave64/442D/zdgo-risk.tsv)中，表体 486 pt，视口 288 pt，滑动 198 pt。[三语原图对照](../../../output/i18n-20261213/wave64/442D/comparison.html)和[前后核对](../../../output/i18n-20261213/wave64/442D/proof-final.log)确认三问编号、遮挡提示，以及三语合计 57 个表格单元的文字与相对位置。每格均有完整进入视口的记录。仅验收兼容窗口内内容与操作，保留第二代 SE 的繁中失败。
- [56 批清单](../../../output/i18n-20261213/wave64/442D/current/matrix.tsv)与[索引复核](../../../output/i18n-20261213/wave64/442D/refresh.log)保留 1,001 条结果，包括 177 条历史失败。按用例、机型和系统分为 453 组，最近通过 450 组。第二代 SE 繁中清台对应 Y1、Y2 同一项，第三代 SE 两球对应 B7 两项。[最终离线测试](../../../output/i18n-20261213/wave64/442D/final-offline.log)333 项通过。
- [局部 UI 审查](../../ui-reviews/UR-20261217-i18n-runout-risk.md) · [人工清单](HUMAN-ACCEPTANCE.md)。两份失败原件保留。成功批次已核验[原始结果](../../../output/i18n-20261213/wave14/remote-zdgo/fetch-verification.json)及[两份源码](../../../output/i18n-20261213/wave64/442D/returned-zdgo.log)，归还本批临时工作区，保留冻结源码和验收证据。
