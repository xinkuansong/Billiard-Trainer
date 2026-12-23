# 三语训练、历史重启与球桌复测

2026-12-15 · [三语实际页面对照](../../../output/i18n-20261213/wave14/review-162.html) · [上轮与旧失败](WAVE144.md) · [按方法追溯](../../../output/i18n-20261213/wave64/152D/current/methods.tsv) · [56 批状态](../../../output/i18n-20261213/wave64/152D/current/matrix.tsv) · [提交和结果](../../../output/i18n-20261213/wave64/152D/current/queue.tsv)

**首课 M1 工时仍估约 94%，按原权重计全案约 18.8%。** [七批验收](../../../output/i18n-20261213/wave64/162D/cohorts.log)累计 17 次执行，16 次通过，1 次失败，0 跳过。重试计入执行次数。按每项方法的最近一次结果，14 项均通过，原失败留档。合计 246 对图树。[原 95 个常规机方法](../../../output/i18n-20261213/wave64/162D/manual.log)按各自最新证据均通过。56 个批次中 53 个有局部界面证据、1 个有局部单元结果、2 个为静态核查。旧回归标记已逐项复核，各行的「后续核点」仍有效。

空间恢复后通过 Mac mini 受管队列串行实测。未再归档结果包，ZO 保留。下文逐条标出模拟器证据。不同源码版本的同名用例按最近结果追踪，旧失败保留。每批的局部证据不能折算成验收通过率。

## 训练记录与同库重启

- [ZBY 结果](../../../output/i18n-20261213/wave14/review-zby/tests.json) · iPhone 17 Pro，iOS 26.2。587ee3dc，1 过 1 败。[中断补取](../../../output/i18n-20261213/wave64/158D/resume-zby.log)只取缺少的 298 个对象，核满 1,510 个并获回执后归还临时设备。共 18 对原图和控件树。原索引遗漏横屏的 language-history-disk-result，已补录并加自动化检查。
- [英文重启前](../../../output/i18n-20261213/wave14/review-zby/language-history-disk-en.png)和[重启后](../../../output/i18n-20261213/wave14/review-zby/language-history-disk-en-reopened.png)均只有一行，原名「分离角练习 · 2D」，1 题、首杆均分 33.3。三语切换保留原名，英文日历用分类图标。[繁中](../../../output/i18n-20261213/wave14/review-zby/language-history-disk-zh-Hant.png)与[简中](../../../output/i18n-20261213/wave14/review-zby/language-history-disk-zh-Hans.png)显示各自的计量单位。测试使用隔离账号与本地数据库，重启后核账号前缀和整行标签。未从 UI 读取记录 UUID，未连接生产账号或验证云端往返。分离角不能替代正式课的持久化验证。
- [简中补记详情](../../../output/i18n-20261213/wave14/review-zby/language-manual-zh-Hans-detail.png)保留原文和 45 分钟。进入编辑、再保存、返回、重开及删除当天唯一补记均到达预期状态。繁中在更早的输入步骤失败。[校验提示](../../../output/i18n-20261213/wave14/review-zby/language-manual-zh-Hant-invalid.png)中为 0，测试发出全选和输入指令后实读 450。原本要求 45，不能用 450 绕过。修订后双击右对齐的唯一数字，删除、核空，再输入并核 45。应用校验仍为 1–1440 分钟。
- [152A 总结、历史与分享](../../../output/i18n-20261213/wave64/152A/review.md)与[152B 精讲、格子与首页](../../../output/i18n-20261213/wave64/152B/review.md)独立回查。[主控复核](../../../output/i18n-20261213/wave64/152D/verify.log)确认同课冲突、改分回滚、分享 2/105 展示 1%、首杆 2/15、精讲入口和首页滚动区下方 12 pt 间距的相应用例。定杆停点首杆页[简中](../../../output/i18n-20261213/wave14/review-zbp/language-library-shot-zh-Hans.png)、[繁中](../../../output/i18n-20261213/wave14/review-zbw/language-library-shot-zh-Hant.png)、[英语](../../../output/i18n-20261213/wave14/review-zbw/language-library-shot-en.png)左上角为系统返回控件，树中均为 44 × 44 pt。

## 已有证据复核

- [152C 间接提示](../../../output/i18n-20261213/wave64/152C/review.md)核对模型到展示层，新增[提示与词表一致性检查](test_table_copy.py)。[127 项离线测试通过](../../../output/i18n-20261213/wave64/152D/tests.log)。未用静态匹配替代保存失败实测。
- [156A](../../../output/i18n-20261213/wave64/156A/review.md)回查购买归属与恢复模型、场景海报三语更新。保留本地商品异常页、链接实际落地语言、系统通知和真实支付待验。[156B](../../../output/i18n-20261213/wave64/156B/review.md)回查清除搜索的点击框、切角适用范围、误区和五档杆头速度表尾。
- [156C 独立复算](../../../output/i18n-20261213/wave64/156C/check.log)以提示框到球心的距离减去半径，按原始投影复算 120 组，逐一核对实测间距。ZBP 常规机解球与防守分别最小 4.556 和 4.763 pt。ZBQ、ZBU 小屏 K 球最小 4.067 pt，ZBG 小屏扎杆和跳球最小 4.569 pt。均达到 3 pt。三语菜单返回和关闭至少 44 pt，首答与本杆两个分数按钮分隔 3.5 pt。核验了蛇彩和多球的边缘命中、排序和撤销。球库按钮尺寸例外沿用原页面合同。
- TP01、09、24、26、33、35 继承已有交互、阅读、命中和重试约束。TP02、32 按静态教学图调整，仅核滑杆、示意图与正文。三球仅检查分数按钮和结果文字与辅助线对比。当前相机、物理、题库、轨迹与得分规则均保持。未以某一题替代所有球位。

完整方案仍按 M1 门槛推进。内部登记 216 字段/语，离线候选 3,988 字段/语。保留旧数据原文，历史展示策略和未提交草稿跨进程恢复仍需产品决定。未取得台港及英语读者独立复述、教练审读和真机 VoiceOver 的结论。商店和语言发布范围保持暂停。

## 小屏精讲

[ZBZ](../../../output/i18n-20261213/wave14/review-zbz/index.html) 在 iPhone SE 3、iOS 17.0 模拟器通过 1 项，无跳过。使用与 ZBY 相同的源码。繁中、大字号的两张详情[背景取样](../../../output/i18n-20261213/wave64/152D/light-zbz.log)均为 RGB 242、242、247。[首帧](../../../output/i18n-20261213/wave14/review-zbz/language-sidespin-before-guide-zh-Hant.png)中球桌区域尚空，只作外观证据。[滚动后的入口](../../../output/i18n-20261213/wave14/review-zbz/language-sidespin-guide-zh-Hant.png)可见球桌和「查看詳解」。[球形一](../../../output/i18n-20261213/wave14/review-zbz/lesson-gallery-1-large-zh-Hant.png)和[球形二](../../../output/i18n-20261213/wave14/review-zbz/lesson-gallery-2-large-zh-Hant.png)均是 1/15，球位和繁中图注对应不同球形。全屏图集保留黑色背景。

## 训练总结的三条保存路径

[ZCA](../../../output/i18n-20261213/wave14/review-zca/index.html) 在 iPhone 17 Pro 模拟器上 3/3 通过，0 跳过。5a970b8d 比 587ee3dc 只修改 CueLanguageUITests.swift。新增英语首次成功、简中和繁中首次失败后重试。回传中断后[补齐 200 个对象并核验 1,462 个](../../../output/i18n-20261213/wave64/158D/resume-zca.log)。

[三语九条路径复核](../../../output/i18n-20261213/wave64/158D/history.log)按下表分版读取每个方法的结果与原始控件树。每条均读到唯一一行、首组 2/15、动作合计 2/105、原文「慢 slow」和「session note」。已保存路径由进入分享预览触发保存，返回后直接查看。失败由隔离测试注入一次，关闭提示后无已保存标记，仍在总结页，未进入历史。没有模拟设备物理写满。

| 路径 | 简体中文 | 繁體中文 | English |
|---|---|---|---|
| 首次直接保存 | ZAI | ZAI | [ZCA](../../../output/i18n-20261213/wave14/review-zca/lesson-results-direct-en.png) |
| 失败后重试 | [ZCA](../../../output/i18n-20261213/wave14/review-zca/lesson-summaryFailure-zh-Hans.png) | [ZCA](../../../output/i18n-20261213/wave14/review-zca/lesson-summaryFailure-zh-Hant.png) | [ZAI](../../../output/i18n-20261213/wave14/review-zai/lesson-summaryFailure-en.png) |
| 已保存直接查看 | ZBW | ZBW | ZBW |

上述九条使用内存库。此前[首课保存、重启和改分](WAVE4.md)与[本地恢复及重放](WAVE10.md)分列，不能把旧版通过当成本次重跑。

## 小屏与常规机操作

[ZCB 常规机 2/2](../../../output/i18n-20261213/wave14/review-zcb/index.html) 和 [ZCC 小屏 5/5](../../../output/i18n-20261213/wave14/review-zcc/index.html) 共用 db038817。相对 ZCA 的[四处变化](../../../output/i18n-20261213/wave64/158D/overlay-zcb.json)均在 UI 测试。两个结果包分别按清单取回 1,528 和 430 个对象，逐个核散列，51 和 87 对截图及控件树另验。没有启动实际提醒。

- 三语均完成 0 分钟错误提示、清空、填写 45、保存、打开详情、编辑后再保存、关闭、重开、删除该日唯一记录和空列表。混合中英文标题与备注保持不变。按 ZBP 原始 95 个方法最近一次结果，78 → 94 → 94 → 95 通过。ZBY 的失败保留。另发现英文详情仍显示中文日期，见下文。
- 两台设备都核对了周目标的 1 天和 2 天、星期一和星期二的相邻边缘，向内 2 pt 互点，核对七项中实际选中集合和提醒草稿的可保存状态。周目标最后恢复为原 4 天，放弃提醒草稿，回到关闭状态。见[常规机](../../../output/i18n-20261213/wave14/review-zcb/language-reminders-edge-en.png)与[小屏](../../../output/i18n-20261213/wave14/review-zcc/language-reminders-edge-en.png)。模拟器使用随机本地测试身份、隔离偏好和离线资料。
- ZCC 三语切角提示在滑杆与整图分开取景。补齐 9 对图树，直接检查文字框在可用视口内，并确认滚动后角度未变。见[30° 法则](../../../output/i18n-20261213/wave14/review-zcc/language-theory-cut-en-theoryT01-thin-notice.png)、[90° 法则](../../../output/i18n-20261213/wave14/review-zcc/language-theory-cut-en-theoryT02-thin-notice.png)和[英文图注](../../../output/i18n-20261213/wave14/review-zcc/language-theory-cut-en-theoryT02-thin-legend.png)。图注完整可见与整图完整可见用不同滚动位置验证。
- [准度练习](../../../output/i18n-20261213/wave14/review-zcc/language-accuracy-en-result-tree.txt)三语在瞄准、结果、重试都核对球库辅助名「球库区域」「球列區域」「Ball tray」，保留原题、首答、重试和辅助线检查。真人读屏待验。

## 三球结果文字

[小屏三语复验 ZCD](../../../output/i18n-20261213/wave14/review-zcd/index.html) 3/3 通过。82ca3ee6 以 db038817 为底，仅修改 [BTTeachingTablePage](../../../CuePhys/Core/Components/BTTeachingTablePage.swift)。沿用已存在的 overlaysLightTrajectory 标志，只给三球结果文字和信息符号增加贴近字形的局部阴影。原提示位置、背景、字号、得分、按钮和轨迹保持。TP09、24、26 和 33 继承。此次检查的状态为同一类第二杆结果，不涵盖所有球位和字号。

[英文原图](../../../output/i18n-20261213/wave14/review-zbg/language-three-result-en.png)与[本次实际画面](../../../output/i18n-20261213/wave14/review-zcd/language-three-result-en.png)中白色虚线仍经过文字区域，调整后「Can’t」与「Try again」附近的白色字形和虚线可分辨。三语结果、当杆及首杆的[文本和几何框逐一相同](../../../output/i18n-20261213/wave64/162D/contrast.log)。本轮核对了[简中](../../../output/i18n-20261213/wave14/review-zcd/language-three-result-zh-Hans.png)与[繁中](../../../output/i18n-20261213/wave14/review-zcd/language-three-result-zh-Hant.png)。两轮具体球号、颜色不同，未据此声明整帧等价。

## 补记日期及合并验证

[英文心得](../../../output/i18n-20261213/wave14/review-zcb/language-manual-en-day.png)为 Dec 15, 2026，[原补记详情](../../../output/i18n-20261213/wave14/review-zcb/language-manual-en-detail.png)为 2026年12月15日。训练详情原来把格式交给 SwiftUI 的 Text。改为先按 App 语言和所在地区格式化同一个 reportingDate，再显示结果。训练日、时区、记录值和用户输入不变。给日页和详情分别增加稳定标识，防止测到弹层下面的日期。

[ZCE 原图和用例](../../../output/i18n-20261213/wave14/review-zce/index.html)在 iPhone 17 Pro 模拟器复测 1/1 通过，0 跳过。[三语逐项读取](../../../output/i18n-20261213/wave64/162D/manual.log)中简繁均为 2026年12月15日，英语在[首次打开](../../../output/i18n-20261213/wave14/review-zce/language-manual-en-detail.png)及[再次保存](../../../output/i18n-20261213/wave14/review-zce/language-manual-en-resaved.png)均为 Dec 15, 2026。45 分钟、混排标题和心得保持。

- [合并构建读回](../../../output/i18n-20261213/wave64/162D/readback.json)核对 1,006 份 Swift 文件。Debug 与 Release 内容相同，8 份本轮目标 Swift 文件均与日期复测 77580ec3 叠加三球局部修改 82ca3ee6 一致。远端两处业务修改分别复测。合并构建与远端另外有 CueStyleModel、FreePlayView、CueStyleTests、ShotAudioTests 差异，不能视为同一整包实测。
- [Debug](../../../output/local-test-runs/6f25b0ac19894e5bac7afcc33200db52/evidence/pilot.json)应用和扩展共用 4,162 个界面键。[Release](../../../output/local-test-runs/2a4905c2ec734d5b9e66909fc5811c25/evidence/language.json)两目标无新增语种、无试点文件。两份构建均保留原 704 图。模拟器配置验证不涉及签名发布。
- [127 项离线检查](../../../output/i18n-20261213/wave64/162D/tests.log)通过。[三语对照页](../../../output/i18n-20261213/wave14/review-162.html)直接引用原生截图。每种语言 14 个位置，来自多批次，原图可点开。[320、375、820、1440 四宽度检查](../../../output/i18n-20261213/wave64/162D/test-compare.log)验证切换、图片解码、链接和横向溢出。[完整索引](../../../output/i18n-20261213/evidence.html)保留历史失败，勿将历次结果累计成通过率。

## 下一道验收

按 [M1 五项](../PLAN-v1.md#m1-可直接执行的用例)和[试读说明](WAVE144.md)保留原工作量口径。真人试读按[当前清单](HUMAN-ACCEPTANCE.md#现在可以安排的首课试读)分发五问，登记首答后再发附图补题。地区与教练验收分开记录。未收到真人答案前不将题面和模拟输入算作审校通过，不扩大全量接线。
