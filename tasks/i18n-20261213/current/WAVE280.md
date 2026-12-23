# 首课设置在切换语言后的恢复与大字号

2026-12-16 · T1、G2、L2 · [前一版记录页](WAVE276.md) · [设置页](WAVE274.md)

## 同一场训练

[原始动作页](../../../output/i18n-20261213/wave64/276D/before/DrillRecordView.swift)在视图内部存放每组计时、成功率、球台示意和计时起点。最小化会关闭整张训练页，返回时复用本次训练的模型。仅在各语种分别验证默认值、或只验证已经运行中的倒计时，不能证明关闭的选项被保留。

[同场实测步骤](../../../CuePhysUITests/CueLanguageUITests.swift)从日程首课进入专项的第一杆，把 60 秒改为 120 秒，关闭每组计时、成功率，收起球台示意。最小化，进入「我的」切换繁中和英语，每次恢复同一场训练，分别检查杆号、时长、滚轮回读、两个开关的读值、两列是否仍隐藏、示意是否仍收起。最后再打开示意检查回放可用。测试启动参数未指定 App 语言。

[本次训练的模型](../../../CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift)按本次动作实例的 UUID 持有这三项和每组起点，同课重复出现同一动作时彼此独立。[训练页](../../../CuePhys/Features/Training/Views/ActiveTrainingView.swift)按同一模型是否最小化决定保留起点。普通离页仍清除起点，重新计时。完成和撤销沿用原有日期差值和组时长写入规则。没有新增持久化、实时秒表、计分条件或提醒。120 秒仍是本场训练共用值。系统终止后草稿恢复另列产品决定。

[模型测试](../../../CuePhysTests/ActiveTrainingViewModelTests.swift)使用固定时刻检查第 17 秒恢复、第 20 秒完成得到 20 秒，下一次间隔 4 秒，真正离页再进后单算 6 秒。另查重复动作、下标移动、移除后重建、新训练互不影响、关闭和重启计时。模型时间与原生页面分开记录。

## 最大辅助字号

[休息弹层](../../../CuePhys/Features/Training/Views/DrillRecordView.swift)标题、确认文字在辅助字号使用系统标题字阶。确认按钮使用项目现有可增高的主按钮样式。滚轮沿用系统控件。对照普通字号的 20.5 pt 标题与 52 pt 按钮，分别核对文字与高度、上中下三个区域无重叠、选中项和实际返回。重拍前将标题、时长与编辑按钮共同滚入可视区，检查时长和编辑键分离。完整辅助名称、触摸和真实语音分栏判断。

## 既有实测中的计时差异

从[原始操作日志](../../../output/i18n-20261213/wave14/remote-zdcq/evidence/tests.log)提取简中取消结束、返回训练后的树与英语改为 2/12 后的树，两次截图之间仅覆盖第 1 杆的一部分。此时暂停的是训练总计时，每组计时仍然开启。计算见[提取程序](../../../output/i18n-20261213/wave64/280D/elapsed.py)。

| 旧版证据 | 两次树的时间戳 | 相差 | 完成行显示 |
|---|---|---|---|
| [SE 第三代](../../../output/i18n-20261213/wave64/280D/zdcp-time.json) | 48.14 → 76.24 秒 | 28.10 秒 | [0:09](../../../output/i18n-20261213/wave14/review-zdcp/lesson-totalAdvanced-en.png) |
| [17 Pro](../../../output/i18n-20261213/wave64/280D/zdcq-time.json) | 43.61 → 74.63 秒 | 31.02 秒 | [0:09](../../../output/i18n-20261213/wave14/review-zdcq/lesson-totalAdvanced-en.png) |

两次均在进入语言设置前开始计量、提交本组前结束。修订测试使用单调时钟记录这一段的秒数下界，随后从完成行读取分钟与秒数。总计时暂停的断言独立保留。该核对只证明本次间隔没有被截成最后一次恢复后的几秒，不替代设备改时、系统终止或后台长期计时测试。

## 构建与检查范围

[Release 构建通过](../../../output/local-test-runs/b3b97e4b28f9423fb0d748168172f202/evidence/build.log)。[六项文件核对](../../../output/local-test-runs/b3b97e4b28f9423fb0d748168172f202/evidence/verified-files.json)与 ZDCT 一致，[包内检查](../../../output/local-test-runs/b3b97e4b28f9423fb0d748168172f202/evidence/language.json)确认主包和实时活动扩展保留简中，不含试点稿，704 张图总计 152,411,432 字节。未签名、未发布。ZDCT 至 ZDCU 仅改动界面测试里的用时验证。

[界面直接文案](../../../output/i18n-20261213/wave64/280D/ui/summary.json)与[展示调用检查](../../../output/i18n-20261213/wave64/280D/display/summary.json)复查 554 个 Swift 文件，193 条中文候选及 58 处专项调用已有逐条归属。107 个枚举原值未增减。扫描覆盖的调用没有新增待归属项。

## 非默认设置的旧版复现

ZDCS · a16028ac76 · 17 Pro，iOS 26.2。与 ZDCQ 对照，涉及的三个训练产品源文件未变。新加的[同场切语测试失败](../../../output/i18n-20261213/wave14/review-zdcs/summary.json)。[简中最小化前](../../../output/i18n-20261213/wave14/review-zdcs/lesson-restFolded-zh-Hans.png)已收起示意。[切至繁中返回](../../../output/i18n-20261213/wave14/review-zdcs/lesson-restResumed-zh-Hant.png)保留第 1 杆和 120 秒，重开滚轮也为 120 秒。但两个按钮都从关变成「已選取」，时间、成功率两列又出现。[球台也已展开](../../../output/i18n-20261213/wave14/review-zdcs/lesson-restFolded-zh-Hant.png)。用例在首次核对开关时停止，旧版未进入英语。文件名 Folded 指待检步骤，实际状态以画面和树为准。

## iPhone SE 第三代，iOS 17.0

ZDCT · 6b3600460d · [10/10 通过](../../../output/i18n-20261213/wave14/review-zdct/summary.json) · [38 对原图与树](../../../output/i18n-20261213/wave14/review-zdct/index.html)。两项模型测试、一次同场切语、英文默认和三语最大辅助字号休息设置、三语统计边缘操作。各次启动和同一场训练的证据分开。

- [同场原图](../../../output/i18n-20261213/wave14/review-zdct/lesson-restResumed-en.png)从简中切繁中再切英语，两次恢复均保留 120 秒与第一杆。两个按钮仍关闭，网格不再显示时间和成功率，示意保持收起。最后用英语重新展开，回放出现。[操作前后核验](../../../output/i18n-20261213/wave64/280D/zdct-resume.json)与[旧版常规机](../../../output/i18n-20261213/wave64/280D/zdcs-resume.json)来自不同尺寸，仅在常规机复验后对同尺寸下结论。
- [最大辅助字号弹层](../../../output/i18n-20261213/wave14/review-zdct/lesson-restLongest-large-en.png)的自绘标题高度由 20.5 增到 63.5 pt，确认键由 52 增到 79.5 pt。三语原生滚轮选中 120 秒均完整，滚轮自身仍为系统字号，未计为随标题同步放大。
- [英语整行](../../../output/i18n-20261213/wave14/review-zdct/lesson-restUpdated-large-en.png)标题分成 Rest 和 interval，秒数和单位各占一行。最上方文字到安全滚动区顶端留 11.5 pt，编辑键与时长分开。简中、繁中标题单行，时长也为单行。见[旧版几何](../../../output/i18n-20261213/wave64/280D/zdcp-layout.json)、[新三语几何](../../../output/i18n-20261213/wave64/280D/zdct-layout.json)。整行是在测试中滚动至可见后拍摄，本次没有增加自动跳转。

## 常规机首次复验

ZDCU · 6202de0655 · 17 Pro，iOS 26.2。[5 项中 3 项通过](../../../output/i18n-20261213/wave14/review-zdcu/summary.json)，[21 对原图和树](../../../output/i18n-20261213/wave14/review-zdcu/index.html)。

- [改分后第一杆](../../../output/i18n-20261213/wave14/review-zdcu/lesson-totalAdvanced-en.png)为 2/12，用时 0:35。实测最小化前至提交前的下界为 31 秒。[附件间隔](../../../output/i18n-20261213/wave64/280D/zdcu-time.json) 31.36 秒。两次切语过程中训练总计时仍暂停。
- 英语最大辅助字号及默认繁中五档通过。[英语标题与按钮](../../../output/i18n-20261213/wave14/review-zdcu/lesson-restLongest-large-en.png)高度为 63.3 和 79.3 pt。[整行](../../../output/i18n-20261213/wave14/review-zdcu/lesson-restUpdated-large-en.png)离下方固定栏上沿至少 91.3 pt，详见[控件测量](../../../output/i18n-20261213/wave64/280D/zdcu-layout.json)。
- [失败日志](../../../output/i18n-20261213/wave14/remote-zdcu/evidence/tests.log)显示，改分测试退出时仍为英语，下一用例期望「60秒」时界面实际是 60 seconds，尚未走到非默认设置的切换。两个测试都改为从真实语言菜单读取并恢复原选项，区分跟随系统和显式简中。复验沿用原顺序。
- 默认字号英文确认前三档后，从 60 改为 90 时，XCTest 仍无法获取可选值。即使分次打开也可能出现。后续改用相邻行实点与逐次读回，跨两档需读到中间值，再检查提交结果和下次重开值。保留原滚轮与全部五档。此项只能证明手势选择和读值，没有修复或验证系统自动枚举。

## 小屏完成组的实测时长

ZDCV · 与 ZDCU 相同的 6202de0655，SE 第三代，iOS 17.0。[用时断言通过](../../../output/i18n-20261213/wave14/review-zdcv/summary.json)。[第一杆 2/12 原图](../../../output/i18n-20261213/wave14/review-zdcv/lesson-totalAdvanced-en.png)中整场计时暂停在 00:00:06，每组列是 0:31，下一杆仍为 15 球。原有的两个计时口径不同。该轮[两张控件树间隔](../../../output/i18n-20261213/wave64/280D/zdcv-time.json)为 27.29 秒，独立单调时钟记录至少 27 秒。

## 同设备同顺序复验

ZDCW · a09d243dfe · 17 Pro，iOS 26.2。[2/2 通过](../../../output/i18n-20261213/wave14/review-zdcw/summary.json) · [16 对原图与树](../../../output/i18n-20261213/wave14/review-zdcw/index.html)。先走改分、再走关闭开关，顺序与 ZDCU 相同。两项均检查原先选中的语言项，完成后从设置菜单恢复。此次[改分用时](../../../output/i18n-20261213/wave64/280D/zdcw-time.json)下界为 31 秒，显示 36 秒。

对照 ZDCS 旧版的[繁中开关](../../../output/i18n-20261213/wave14/review-zdcs/lesson-restResumed-zh-Hant.png)，修订后[繁中](../../../output/i18n-20261213/wave14/review-zdcw/lesson-restResumed-zh-Hant.png)与[英语](../../../output/i18n-20261213/wave14/review-zdcw/lesson-restResumed-en.png)均显示未选，表头不再有时间和成功率，球台仍收起，点击后能重新显示回放。[逐语读回](../../../output/i18n-20261213/wave64/280D/zdcw-resume.json)。该项不测系统终止重开或新登录账号。
