# 228D · iPad 首课切语、改分与两次重启

[21 张原生截图与控件树](../../../output/i18n-20261213/wave14/review-zdbm/index.html) · [操作时序](../../../output/i18n-20261213/wave64/228D/actions.log) · [测试结果](../../../output/i18n-20261213/wave14/review-zdbm/tests.json) · [人工验收](HUMAN-ACCEPTANCE.md)

## 本次补验范围

[5B](WAVE5.md)和 [7D](WAVE7.md)分别核过保存与暂停切语。这次在 224D 更改记录详情后，用同一份快照 b1d1339432 运行 [testLessonSaveAfterSwitch](../../../CuePhysUITests/CueLanguageUITests.swift)。iPad A16 模拟器、iPadOS 26.2，默认字号，隔离测试库与首课日程。使用正式页面和真实设置入口，按简中、繁中、英文的顺序串起一次训练。1/1 通过，用时 196.199 秒。每一步的语言取决于当时的选择。

1. [简中首课](../../../output/i18n-20261213/wave14/review-zdbm/lesson-expanded.png)专项第一组录入 2/15 和「慢 slow」。计时中最小化，去通用设置切繁中，恢复后仍能暂停，心得原文未变。暂停后再次最小化，切英文、恢复、退到系统桌面再回前台，仍为暂停，第 1/7 杆。测试日志记录实际点击，未单独截取每个切语瞬间。
2. 拖动实际精讲弹层到[第四杆](../../../output/i18n-20261213/wave14/review-zdbm/lesson-guide-en.png)。[全屏竖屏](../../../output/i18n-20261213/wave14/review-zdbm/lesson-full-en.png)和[横屏](../../../output/i18n-20261213/wave14/review-zdbm/lesson-fullLandscape-en.png)均为 5/8，Low 48%、Medium · 2.2 m/s。回竖屏后左滑到[第五杆](../../../output/i18n-20261213/wave14/review-zdbm/lesson-next-en.png)，6/8，Low 63%、Medium · 2.2 m/s。图集含开局图，页码比杆次多一。退出后计时读数仍和暂停时一致，录入值及混合笔记还在。
3. 输入课后心得「session note」，[总结中查看两处心得](../../../output/i18n-20261213/wave14/review-zdbm/lesson-summaryNotes-en.png)。本条点 Save training，再终止应用并撤去首课日程注入。重新启动后[历史页](../../../output/i18n-20261213/wave14/review-zdbm/lesson-history-en.png)仅一条，第一组 2/15，专项 2/105。历史名称、来源、动作说明继续呈现中文快照，界面操作为英文。另一路「保存并查看历史」及失败重试见[独立实测](WAVE100.md)。
4. [修改成绩](../../../output/i18n-20261213/wave14/review-zdbm/lesson-change-en.png)把第一组改为 4，保存后第二次终止和重启。仍只有一条历史，第一组 4/15，专项累计 4/105，两个笔记字段都在。[回读截图](../../../output/i18n-20261213/wave14/review-zdbm/lesson-reopened-en.png)可见 4/15 和两处笔记，总计 4/105 由控件树及测试断言核对。这里验证本机同库重开，未测真实账号同步。

## 实际画面与尺寸

- [尺寸表](../../../output/i18n-20261213/wave64/228D/pad-size.tsv)中 17 张竖屏、4 张横屏。按图片方向解码后，分别为 1640 × 2360 和 2360 × 1640 px，对应主窗口 820 × 1180 和 1180 × 820 pt。[验收页](record_review.py)把主窗口和 PNG 编码尺寸分列，保留图片和控件树原件及摘要。第四杆两个方向的截图已相邻展示。
- [当前层控件](../../../output/i18n-20261213/wave64/228D/metrics.log)中，总结保存按钮分别为 780 × 52 和 1140 × 52 pt，记录详情的关闭为 44 × 44 pt，编辑为 492 × 52 pt，时间段完整。成绩编辑浮层系统保存按钮的树框是 62.5 × 36 pt。横屏核对可命中，竖屏实际点按保存，未据此认定存在 44 pt 高的触控区。[全部坐标](../../../output/i18n-20261213/wave64/228D/controls.tsv)含编辑浮层下面的记录详情，区分前后层。
- [正文与上下跳转按钮](../../../output/i18n-20261213/wave64/228D/reader.tsv)按控件树中纵向相交的元素量水平间距。初开及第一次拖动最小 5.5 pt。第二次拖动和第四杆正文画面中，两个 44 × 44 pt 浮动按钮覆盖插图边缘 20.3 pt。抽样未挡住英文正文，第四杆能从插图打开全屏。未验被覆盖区域的独立触摸和所有滚动位置。
- TP01、03、04、07–09、21、26、32 继承训练、精讲、总结和记录原有入口，按图文阅读核对避让、旋转、翻页和状态。TP29、35、36 沿用现有球桌、共用图和回归流程。该路径查看的是教学图，未改场景、球路或交互。TP16、17 的实时转镜及 TP25 的示范播放不计入本轮。其余按 [P15](../../table-page-adaptation/P15-CONTENT.md) 原判定。不同于[从历史进入动作库播放](WAVE226.md)。

## 证据与边界

[结果包核验](../../../output/i18n-20261213/wave14/remote-zdbm/fetch-verification.json) · [归还回执](../../../output/i18n-20261213/wave14/remote-zdbm/cleanup-receipt.json) · [包内资源](../../../output/i18n-20261213/wave14/bundle-zdbm.json) · [156 项离线测试](../../../output/i18n-20261213/wave64/228D/offline-tests.log)。日志含 XCTest 忽略的远程元素主窗口读取警告。21 对附件均有主窗口和匹配摘要，不把自动化断言等同于真机读屏。

[历次界面测试](../../../output/i18n-20261213/evidence.html)按方法、机型、系统取最近结果为 307/308，跨快照汇总，唯一未通过的是 [4C 原基线](WAVE196.md)。[56 批跟踪](../../../output/i18n-20261213/wave64/228D/current/matrix.tsv)按覆盖的局部状态列证。沿用 M1 约 95%、全案约 19% 的工时估算。真人试读、教练技术复核和真机 VoiceOver 未代签。首课通过前暂不大规模接入内容，正式发布语种仍为简中。
