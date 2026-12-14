# 第五轮 · 旧库兼容、语言偏好与双球形精讲

2026-12-14 · [完整计划](../PLAN-v1.md) · [验收规范](../UI-ACCEPTANCE.md) · [上轮正式训练链路](WAVE4.md)

**[小屏旧库与精讲复验 24/24](../../../output/i18n-20261213/wave5/review-c/index.html)** · [小屏三语与初测失败](../../../output/i18n-20261213/wave5/review-a/index.html) · [iPad 旋转和保存 3/3](../../../output/i18n-20261213/wave5/review-b/index.html)。M1 首课试点继续，暂未开放发布。

## 5A 并行任务

| 范围 | 处理 | 本机证据与边界 |
|---|---|---|
| H1 / P0 旧自建计划 | V54 从旧库创建的日程快照使用 `templateId`、`drillId`、`drillNameZh`。训练入口使用当前拼法 `templateID`、`drillID`、`drillName`，读旧快照会在第一项报缺键。[读取器](../../../CuePhys/Data/Services/TodayTrainingScheduleService.swift)优先读当前字段，仅当字段缺失才接受旧字段。当前字段类型错误仍报错。新编码、数据库结构、旧快照字节和同步协议都保持原样。 | [修复前后同一输入](../../../output/i18n-20261213/wave5/legacy/host/host.log)验证旧拼法、回编码键及坏值。主机只运行数据对象。另见 [iOS 迁移与重开断言](../../../CuePhysTests/CuePlanTextTests.swift)。历史严格按记录时的名称、单位与达标线展示。自建日程开训时未冻结的动作仍沿用原有解析顺序，能读到当前内容时，其显示名可能与安排时的旧名不同。 |
| L1 UI 语言表 | [语言解析](../../../CuePhys/Core/Localization/CueLanguage.swift)按语种逐键核验。缺失、空白、非字符串、占位符计数不对时记录资源名、语种与键，回退可读简中。倒计时按钮动作与时长一起回退。无效偏好不写回，不输出未知偏好原文。 | [Debug 7 与 Release 4 项主机测试](../../../output/i18n-20261213/wave5/lang/host/xctest.log)及 [8 个资源探针](../../../output/i18n-20261213/wave5/lang/host/probe.log)。只覆盖可脱离 UIKit 运行的部分。 |
| D1 两套球形 | [精讲读取](../../../CuePhys/Data/Services/CueDrillText.swift)按 c076 的原始版本、球形 ID 和节标识核验。两个球形各 18 节、15 张图，英文及繁中结构测试使用标记字符串。缺图、缺节或顺序不符整课回退。 | [Debug 10 项](../../../output/i18n-20261213/wave5/drill/host/debug-test.log)与 [Release 3 项](../../../output/i18n-20261213/wave5/drill/host/release-test.log)。未提供 c076 正式译文。无词表时不加载整组配图。此处检查资源存在和非空，不判定像素内容。 |

## 5B 正式消费者

[精讲页](../../../CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift)用展示层的球形数组渲染，返回原文时保留原数组。来源标题按原球形 ID 与该形节序号查找，序号图标、识别标记、各形滚动位置和媒体路径独立。保留[第三轮 TP 判定](WAVE3.md)。本轮 TP01、02、08、29、32 继承入口、配图与球形事实，TP03、04、07、09 复核长标题与可达性，TP19–21、24、26、27、30、31 继承原状态、手势和缓存，TP35、36 按设备保存证据。无新增出杆、布局、求解及播放交互，其他条目沿用原页范围。

[UI 用例](../../../CuePhysUITests/CueLanguageUITests.swift)使用隔离数据库。系统偏好通过启动参数设置 AppleLanguages，地区保持 zh_CN。首课矩阵固定三语逐一启动，手动切换中的训练数据证据沿用[第四轮 F](WAVE4.md)。远端沿用 [FreePlayView 编译兼容处理](../../../output/i18n-20261213/wave2/compat.py)，仅在测试副本拆分表达式。本机工程不套用这个拆分。

### A · iPhone SE 第三代 · iOS 17.0

[原始画面、控件树与逐项结果](../../../output/i18n-20261213/wave5/review-a/index.html) · [控件尺寸和读数](../../../output/i18n-20261213/wave5/check-a.log) · [回传校验](../../../output/i18n-20261213/wave5/remote-a/fetch-verification.json) · [资源核对](../../../output/i18n-20261213/wave5/bundle-a.json) · [与主树差异](../../../output/i18n-20261213/wave5/all-match.log)

初测 `b4c48a02`，375 × 667 pt，竖屏、默认字号。共 61 项，50 通过、11 失败、0 跳过。与当时工作区比较 4,979 个文件，只有 FreePlayView 的编译拆分有差异。39 组原始截图及控件树按文件摘要复核。训练、语言设置与精讲为深色，重启后的历史与编辑为浅色，未在同一状态配对测两种外观。

- 手选简中、繁中、英语，英文偏好重启仍在。切回跟随系统后依次用 zh-TW、zh-HK、en、fr → zh-TW → en 启动，页面为繁、繁、英、繁，系统选项保持勾选。验证应用启动的语言参数，未改宿主系统。地区词汇是否地道须另审。
- 三语各自录入、写心得、存档、重启、改分和再次重启通过。每次只有 1 条，保留原热身与专项次序和两处笔记。2/15、2/105 更新为 4/15、4/105。跳过与详情关闭各 44 × 44 pt，结束心得 120 × 52 pt，保存 335 × 52 pt，编辑 287 × 52 pt，时间完整。[英文输入框](../../../output/i18n-20261213/wave5/review-a/lesson-change-en.png)底部 y=224.5 pt，数字键盘顶部 y=451 pt。历史存量中文字段未改写。
- 7 项 SwiftData 关系构造测试触发异常退出，包括 2 项新旧库测试、4 项既有迁移测试和 1 项历史顺序测试。按 [FL-033](../../FAILURE-LOG.md#L642) 将父子先插入同个上下文再单向关联。另有 2 项在造数上下文查看另一个上下文的事务，改用新上下文读回。1 项注入保存失败后仍读到替换行，属于单独的事务风险。迁移专用上下文关闭自动保存，先插入日程子项，再建立单向关联，新增当前版本磁盘库失败关闭、重开、重试两次和再开库检查。未把自动保存认定为唯一原因。
- 剩余 1 项为 [c076 实际页面](../../../output/i18n-20261213/wave5/review-a/lesson-fallback-en.png)。系统将父级章节标识传给按钮，[控件树](../../../output/i18n-20261213/wave5/review-a/lesson-fallback-en-tree.txt)里有第一杆图。初测按子按钮标识检索失败。实拍还发现两段标题均截断。复验改按章节标识、可见标题和另一球形不可见三项核对。入口由内部深链到正式动作详情，再点查看精讲。iOS 17 的左上角会显示上一页名称，与较新系统的圆形返回按钮分开记录。保留系统导航行为。
- 首次回传中断后续传，通过队列校验才[释放并回收临时设备](../../../output/i18n-20261213/wave5/retire-a.log)。完整失败结果保存在 [xcresult](../../../output/i18n-20261213/wave5/remote-a/evidence/tests.xcresult)。

### 复验版本差异

[从 A 到 C 的文件清单](../../../output/i18n-20261213/wave5/changes-c.txt)同时含工作区其他登录、账户及测试改动。未覆盖并行工作，未将其功能算入本轮验收。UI 试译表变为每语种 311 键，已原样重跑[语言单测](../../../output/i18n-20261213/wave5/xctest-c.log)和[资源异常实测](../../../output/i18n-20261213/wave5/probe-c.log)。[内容和图片检查](../../../output/i18n-20261213/wave5/content-tests.log)通过 15 项。分段控件在空间足够时显示原文，容纳不下改为短标签和完整的当前球形标题，仍由同一选中索引控制阅读位置。

### B · iPad A16 · iPadOS 26.2

[39 组原图及控件树](../../../output/i18n-20261213/wave5/review-b/index.html) · [回传校验](../../../output/i18n-20261213/wave5/remote-b/fetch-verification.json) · [控件边界和读数](../../../output/i18n-20261213/wave5/check-b.log) · [设备释放](../../../output/i18n-20261213/wave5/remote-b/evidence/lease-after.json)

与 A 同一份 `b4c48a02`，默认字号，三语各 1 个端到端用例，3/3 通过。竖屏 820 × 1180 pt，训练总结、详情和编辑页各自切换到横屏 1180 × 820 pt 再返回。三语均核对时间段、保存、改分、两次重启、历史唯一性与两处心得。总结按原业务顺序，详情与编辑按训练顺序。总结保存按钮竖屏 780 × 52 pt、横屏 1140 × 52 pt。详情关闭 44 × 44 pt，编辑 492 × 52 pt。英文竖屏修改框底部 y=299 pt，键盘顶部 y=898 pt。训练深色，重启后的历史浅色。结果续传后通过摘要检查。未测多窗口缩放、横屏键盘、外接键盘和真机朗读。

### C · iPhone SE 第三代 · iOS 17.0 · 复验

[四组原图及控件树](../../../output/i18n-20261213/wave5/review-c/index.html) · [24 项逐项结果](../../../output/i18n-20261213/wave5/review-c/tests.json) · [初次失败项与复验匹配](../../../output/i18n-20261213/wave5/a-c-recheck.log) · [回传校验](../../../output/i18n-20261213/wave5/remote-c/fetch-verification.json) · [包内检查](../../../output/i18n-20261213/wave5/bundle-c.json) · [本机 Debug 和 Release](../../../output/i18n-20261213/wave5/products.log)

复验 `4be252b0`，375 × 667 pt、默认字号、竖屏深色。23 项单测、1 项 UI 全部通过，无跳过。初测 11 个失败测试名称全都出现在本次通过列表。两份构建分别计数。初测通过的小屏三语存档、偏好和 B 的平板路径没有在 C 重跑。

- 利用隔离文件库从 V4 升级，依次用英语、繁中、简中读取，旧自建训练能创建训练块，保留两项动作次序、2 与 3 轮、原名和日程快照。旧历史改分后重开保留计量、原球形、达标线及笔记。覆盖客户端 DTO 编解码，未连线上账户。V5 内存库及 V7 文件库保存异常注入通过。V7 关闭后直接开原库，原行仍在且无替代日程，重试两次再开只产生一份日程和一项安排。
- [修改前标题](../../../output/i18n-20261213/wave5/review-a/lesson-fallback-en.png)与[修改后标题](../../../output/i18n-20261213/wave5/review-c/lesson-fallback-en.png)直接对照。系统分段按钮的控件树尺寸各为 171 × 32 pt，短标签下方显示选中球形全名，两段辅助名称仍为全名。切换顺序为[球形 1 左侧中袋](../../../output/i18n-20261213/wave5/review-c/lesson-middle-en.png)、[球形 2 左下角袋](../../../output/i18n-20261213/wave5/review-c/lesson-corner-en.png)、[回到球形 1](../../../output/i18n-20261213/wave5/review-c/lesson-return-en.png)。两形同为第一杆，依次显示左 50%、轻 1.5 m/s 和左 50%、轻 2.0 m/s。切回后原位及读数保持。英语界面提示本课只有简中。未把简中回退计作英文译审通过。
- Debug、Release 本机构建及主包、扩展的资源检查通过。两包各 704 张 HEIC、152,411,432 字节，逐张摘要匹配。Release 仍只开简中，主包和扩展均无试译表。三批任务的结果都经队列校验，临时设备和各自的远端构建目录已回收。

## 后续

首课 M1 仍在进行。需补辅助字号、真机 VoiceOver、提醒和系统回收、宽屏球形控件及同版全链路验证。教练与地区读者仍须审读。新历史快照及未保存草稿跨进程恢复策略按 P0、P3 单独决策。未更改商店或线上配置。
