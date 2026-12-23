# 首课五条路径与切语回归

2026-12-16 · [验收条件 §7](../PLAN-v1.md#7-验收与停止条件) · [人工验收](HUMAN-ACCEPTANCE.md) · [56 批进度](../../../output/i18n-20261213/wave64/192D/current/matrix.tsv) · [训练输入与教学视频](WAVE190.md)

## 结果汇总与未过项

[ZDAF 常规机 1/1](../../../output/i18n-20261213/wave14/review-zdaf/tests.json)与小屏 ZDAD、ZDAE 使用同一份源码快照 c7a5f88eec。iPhone 17 Pro / iOS 26.2 重跑卡片用例，核对训练页七种动作数量和[计划列表八项](../../../output/i18n-20261213/wave14/review-zdaf/template-planList-8.png)，与 iPhone SE 3 / iOS 17.0 对照。

- [本轮执行明细](../../../output/i18n-20261213/wave64/198D/events.tsv)覆盖 ZCL 至 ZDAF 的 20 批测试。共执行 90 次，70 次通过，20 次失败，零跳过。按测试方法和系统版本分别取最近一次，59 组均通过。ZCU 仅编译，未计入执行数。
- [历次界面测试](../../../output/i18n-20261213/evidence.html)按方法、机型和系统分组后，最近一次通过 279/280 组。唯一未过项为文末的 4C 原基线。各组来自不同快照，不能视为同一版本的一次全量回归。
- [56 批计划](../../../output/i18n-20261213/wave64/192D/current/matrix.tsv)中有 53 批取得部分界面实测、2 批仅静态核查、1 批取得部分单元测试结果。真人试读与教练审校仍待完成。

[两尺寸原图](../../../output/i18n-20261213/wave14/review-202.html) · [三语视频](../../../output/i18n-20261213/wave14/review-zcx/movies/index.html) · [快照与回执](../../../output/i18n-20261213/wave64/202D/closeout.log) · [离线复核](../../../output/i18n-20261213/wave64/202D/final.log)

## 首课证据

[按用例查 XCTest 原件](../../../output/i18n-20261213/wave64/198D/m1.tsv)可核对选择器、设备、系统和文件摘要。[索引脚本](../../../output/i18n-20261213/wave64/198D/m1.py)逐项要求恰有一条对应结果。同一组的其他失败单列。以下来自不同内部构建，M3 仍需同包联验。

| 方案 | 已有证据 | 证据边界 |
|---|---|---|
| 1 语言设置 | [ZAI](../../../output/i18n-20261213/wave14/review-zai/tests.json)手选、重启、回到跟随系统、不支持的首选和第二偏好 | 真机系统地区及实际设置另验 |
| 2 同课切换 | [7F](../../../output/i18n-20261213/wave7/review-f/tests.json)从专项录入 2/15 和混合笔记，经最小化、设置切语、暂停和后台返回后保存 | 既有界面测试直接进入专项，已完成热身与未交专项并存另测。真实锁屏提醒与声振单列 |
| 3 精讲 | [V](../../../output/i18n-20261213/wave14/review-v/tests.json)从设置返回再进，[ZBW](../../../output/i18n-20261213/wave14/review-zbw/tests.json)展示中切语，[ZD](../../../output/i18n-20261213/wave14/review-zd/tests.json)保留第二球形，另见[两种球形图片](WAVE152.md) | 展示中切语用内部探针。实际导航与探针分列，教练复核方向、图注和读数 |
| 4 保存与重启 | [ZCH](WAVE164.md)模拟账号同库两次重启，[ZCM](WAVE174.md)旧回包字段和失败修复，[7F](../../../output/i18n-20261213/wave7/review-f/tests.json)另有未保存主动终止 | 主动终止后未提交输入可能丢失。是否新增持久化待产品决定。真实系统回收另验 |
| 5 升级与回退 | [ZAI](../../../output/i18n-20261213/wave14/review-zai/tests.json)旧模板，[Y](../../../output/i18n-20261213/wave14/review-y/tests.json)偏好重建，[ZBC](WAVE126.md)小屏缺图后可继续读第四杆并返回训练 | ZBC 是简中单项故障包。更多缺包、版本错配和旧数据库分项见[原始盘点](M1-AUDIT.md) |

[本机合并版 Debug](../../../output/local-test-runs/0eba2fdc598c4cd686a7bb351ad996d0/evidence/build.log)编译通过，[主程序与扩展读回](../../../output/local-test-runs/0eba2fdc598c4cd686a7bb351ad996d0/evidence/pilot.json)每语 4,164 个界面键，摘要一致。[设备占用记录](../../../output/local-test-runs/0eba2fdc598c4cd686a7bb351ad996d0/evidence/session.log)显示本机未启动本次测试。没有接管已在运行的共用设备。

## 动作库

[ZCT](../../../output/i18n-20261213/wave14/review-zct/tests.json)通过 13/14，唯一失败是切语后中段动作离屏。[英文单列原图](../../../output/i18n-20261213/wave14/review-zct/lesson-libraryScroll-en.png)与[控件树](../../../output/i18n-20261213/wave14/review-zct/lesson-libraryScroll-en-tree.txt)中 c001 顶部为 264 pt。返回[简中双列](../../../output/i18n-20261213/wave14/review-zct/lesson-libraryScroll-zh-Hans.png)时[同一动作](../../../output/i18n-20261213/wave14/review-zct/lesson-libraryScroll-zh-Hans-tree.txt)顶部为 −275 pt。搜索、筛选和收藏部分此前已通过。屏幕与右侧网格中线分别为 437 和 528 pt，取样会落在相邻卡片，跨列数复验同时关注实际可见性与可点击性。

## 旧布局

[两台模拟器的 12 张原图和控件树](../../../output/i18n-20261213/wave14/review-196.html)覆盖操作前、草稿、另存、重开及取消。小屏 [ZCS](../../../output/i18n-20261213/wave64/188D/zcs-geometry.txt) 和常规机 [ZCT](../../../output/i18n-20261213/wave64/188D/zct-geometry.txt) 各核 24 个位置与尺寸。常规机退出编辑后，击球按钮的可访问范围已从 60 × 319.7 pt 收回到 60 × 60 pt。打点和力度独立保留，旧模板的两处 −3 pt 位移仍在。沿用[页面适用项](WAVE178.md)，真机读屏和击球未验。

## 试读收卷

[收卷端](reader_responses.py)会拒绝只含空白、格式控制或孤立组合符的答题或地区字段，也会拦截无法写成 UTF-8 的孤立代理码。对有效回答不改字，首答摘要仍取原文件。[复核脚本的测试](test_reader_responses.py)包含组合音标、连接符和「不清楚」。用现有英文、台湾和香港两阶段题面做[内存样本检查](../../../output/i18n-20261213/wave64/198D/check-forms.log)，三组各保留八答、拒绝 30 个无效字段。原问卷和截图未换版。[离线测试](../../../output/i18n-20261213/wave64/198D/tests.log)不计入真人答卷数。

## 小屏对照与键盘

[ZCV](../../../output/i18n-20261213/wave14/review-zcv/tests.json)使用 iPhone SE 第三代、iOS 17.0 模拟器。详情返回原位通过。未带定位修复的版本连续滑动三次后，[英文](../../../output/i18n-20261213/wave14/review-zcv/lesson-libraryScroll-en.png)网格中线 403.5 pt 落在 c033（214–415 pt），切回[双列](../../../output/i18n-20261213/wave14/review-zcv/lesson-libraryScroll-zh-Hans.png)时已跳到杆法，c033 不可点。此处屏幕和网格中线落在同一个动作上，排除了首行卡片受列数影响才重现的情况。

另一项在点击系统键盘的 Continue 时失败。XCTest 把上层保存警告当作干扰，自动点了「取消」，[诊断控件树](../../../output/i18n-20261213/wave14/review-zcv/all/D8368562-EBD1-46A8-BD21-EA2830A66297.txt)记录了 cancelled。此轮没走到提交。后续改在无弹窗的搜索框处理首次键盘引导，再回到原页输入新模板名。诊断字段只在 ZCV 隔离包内。

## 首课并存状态

[ZCW](../../../output/i18n-20261213/wave14/review-zcw/tests.json)三项中通过两项。首课使用真实课表、训练模型和路由，提醒用记录器替代。热身第一组完成 6/10，专项第一组未提交 2/15，保留「慢 slow」和「第一课 · session」。计时开始后先等到秒数非零，最小化后依次切到繁中、英语、简中。返回时逐项核对对象、组号、完成标志、暂停秒数、提醒截止及音效调用。提醒仅启动一次。实际操作设置入口的证据仍取 7F。详情返回原位也通过。

另一项在[英文页](../../../output/i18n-20261213/wave14/review-zcw/lesson-libraryScroll-en.png)的 c033 顶部为 390.3 pt，底部为 604.6 pt。切回[中文](../../../output/i18n-20261213/wave14/review-zcw/lesson-libraryScroll-zh-Hans.png)后到了分离角组。第一版依赖滚动视图隐式坐标和同步定位，未能恢复。本机 196D 的 Debug 构建早于该网格修订，具体以各批次输入摘要为准。

## Release 隔离检查

[200D 构建](../../../output/i18n-20261213/wave64/200D/release.log)与[包内读回](../../../output/local-test-runs/fa6e2429e08c4feab3cf6b2b5df97ae3/evidence/language.json)通过。模拟器 Release 主程序和实时活动扩展保持简中，试点资源 0 份。704 张教学图和 74 张缩略图共用。未发现日程故障、模拟相册、测试历史与旧布局注入开关。未安装在用户设备，未提交商店。

[范围与版本](../../../output/i18n-20261213/wave64/200D/check.log)以 ZCK 为基准列各次差异。ZCU 与 ZCX 同一快照，ZCV 的诊断字段未并入。ZCY 相对 ZCW 只改球桌外观和键盘测试，ZCZ 相对 ZCY 只改动作库。200D 与 ZCZ 所查 26 个文件中，24 个 Swift 文件摘要完全相同，含测试源码。FreePlayView 的受管快照在较早位置保留编译拆分，受影响的 HUD 与可访问性部分逐字一致。语言 JSON 核对源码摘要，Release 另验包内排除。Release 没有运行测试目标。

## 小屏保存和可访问性查询

[ZCY](../../../output/i18n-20261213/wave14/review-zcy/tests.json)四项通过两项。动作库中段 [c033 英文](../../../output/i18n-20261213/wave14/review-zcy/lesson-libraryScroll-en.png)切回[简中](../../../output/i18n-20261213/wave14/review-zcy/lesson-libraryScroll-zh-Hans.png)后仍可点，顶部由 214 变为 309 pt。详情返回原位通过。此批为旧的滚动实现，只适用于 iOS 17.0 当次操作。

[新建名称](../../../output/i18n-20261213/wave14/review-zcy/language-layout-save-zh-Hans.png)与[原名](../../../output/i18n-20261213/wave14/review-zcy/language-layout-legacy-save-en.png)依然是白底上看不清文字。系统键盘引导已不在画面，控件值有 54A 和旧版 A。点击保存后新建仍在编辑，旧版另存后再次读取时进程退出。[调用栈节选](../../../output/i18n-20261213/wave64/200D/zcy-stack.txt)显示 XCTest 读取 identifiers 和 value 时日志量过高，随后在日志回调异常退出。撤回未生效的页面配色调整，在 iOS 17 命名时改用系统原生输入警告，复用同一套标题、名称校验、保存和取消操作。布局专项按明确的 identifier 查询，保留场景与参数回读。

## 常规机复验

[ZCZ](../../../output/i18n-20261213/wave14/review-zcz/tests.json)在 iPhone 17 Pro 模拟器、iOS 26.2 运行四项全部通过，未跳过。

- [英文单列](../../../output/i18n-20261213/wave14/review-zcz/lesson-libraryScroll-en.png)的 c033 顶部为 358.3 pt，回到[简中双列](../../../output/i18n-20261213/wave14/review-zcz/lesson-libraryScroll-zh-Hans.png)后为 413.7 pt，仍可点击。按网格中心经过的动作 ID 记录，返回时校验语言、筛选和动作是否还在当前结果中。原本在顶部或重复选择分组仍按原有回顶逻辑处理。筛选、搜索、收藏和进详情再返回通过。该卡片英文标题仍回退到中文原文，内容审读另列。
- [新建](../../../output/i18n-20261213/wave14/review-zcz/language-layout-save-zh-Hans.png)、[英文](../../../output/i18n-20261213/wave14/review-zcz/language-layout-selected-en.png)、[繁中](../../../output/i18n-20261213/wave14/review-zcz/language-layout-selected-zh-Hant.png)均保留同一模板与拖动后的实际位置。旧模板[24 处几何复核](../../../output/i18n-20261213/wave64/200D/zcz-geometry.txt)全部在 1 pt 内。此批早于 iOS 17 专用弹窗，不能用来验小屏。

## iOS 17 输入框和旧模板

[ZDAA](../../../output/i18n-20261213/wave14/review-zdaa/tests.json)共四项，一项通过。新建的 [54A](../../../output/i18n-20261213/wave14/review-zdaa/language-layout-save-zh-Hans.png) 和预填的[旧版 A](../../../output/i18n-20261213/wave14/review-zdaa/language-layout-legacy-save-en.png)在真实截图中都能读到。旧版另存与恢复测试通过，[24 处复核](../../../output/i18n-20261213/wave64/202D/zdaa-geometry.txt)均在 1 pt 以内。

新建后[简中应用](../../../output/i18n-20261213/wave14/review-zdaa/language-layout-applied-zh-Hans.png)、[英文应用](../../../output/i18n-20261213/wave14/review-zdaa/language-layout-applied-en.png)有图。英文页[控件树](../../../output/i18n-20261213/wave14/review-zdaa/language-layout-applied-en-tree.txt)中 Back 按钮为 44 × 44 pt。XCTest 继续遍历场景子节点时[再次在日志回调退出](../../../output/i18n-20261213/wave64/202D/zdaa-stack.txt)，未走完返回与恢复原语言。之后两项在英文首页寻找「动作库」失败，未进入网格。本批失败保留。后续只把同屏测量改成单次快照读取并略过每日清台以外的练习页探针。保留球形、杆速、旋转、位置、每个按钮的文字和实际操作断言。

[202D Release](../../../output/i18n-20261213/wave64/202D/release.log)覆盖 iOS 17 弹窗改动，[主程序与扩展](../../../output/local-test-runs/3cd589ac045542bc9955ce4fbd926ff6/evidence/language.json)仍仅简中、零试点包。[版本核实](../../../output/i18n-20261213/wave64/202D/versions.log)中，ZDAA 之后在输入框创建闭包显式弱引用 presenter，避免编译器对内外层捕获差异发出警告。布局测试读取调整未进入 Release。

## 两种尺寸的滚动定位

[ZDAB](../../../output/i18n-20261213/wave14/review-zdab/tests.json)在 iPhone SE 第三代、iOS 17.0 通过动作库两项，布局两项失败。动作库与 ZCZ 的页面代码相同，搜索「Stop Shots」并在三个设置中核对关键词、难度、收藏和 c010。清除搜索后向上滑三次，c033 在[英文](../../../output/i18n-20261213/wave14/review-zdab/lesson-libraryScroll-en.png)为 214 pt，在[简中](../../../output/i18n-20261213/wave14/review-zdab/lesson-libraryScroll-zh-Hans.png)为 309 pt。两种尺寸均验证回切后原卡可点、首卡未回到屏幕、从详情返回保留原位。

布局测试使用单次快照后，在菜单消失过程中点击，简中与英文都还显示未选中。保留[诊断界面](../../../output/i18n-20261213/wave14/review-zdab/all/5BF77297-4F2F-43A0-BC82-8B97A53AA9CF.png)。后续在点按前检查菜单不可见、按钮可点及连续两次取到相同的非空位置，仍要求一次点击选中预期控件。

## 新旧模板最终复核

[两种尺寸对照](../../../output/i18n-20261213/wave14/review-202.html)按同一动作、输入、新建与旧模板重开排列，逐图有原生控件树。[320、390、820、1440 四档查阅检查](../../../output/i18n-20261213/wave64/202D/review-test.log)仅核对目录没有横向溢出且原件可打开，App 结果见下表。

| 模拟器 | 保存、切语及旧模板 | 动作库跨列与详情返回 |
|---|---|---|
| iPhone SE 3 · iOS 17.0 | [ZDAD 两项通过](../../../output/i18n-20261213/wave14/review-zdad/tests.json) · [24 处位置和尺寸](../../../output/i18n-20261213/wave64/202D/zdad-geometry.txt) | [ZDAB 两项通过](../../../output/i18n-20261213/wave14/review-zdab/tests.json) |
| iPhone 17 Pro · iOS 26.2 | [ZDAC 两项通过](../../../output/i18n-20261213/wave14/review-zdac/tests.json) · [24 处位置和尺寸](../../../output/i18n-20261213/wave64/202D/zdac-geometry.txt) | [ZCZ 两项通过](../../../output/i18n-20261213/wave14/review-zcz/tests.json) |

ZDAB 与 ZDAC 的快照相同。ZDAD 仅改变布局测试中的等待条件，原断言和操作保留。两台均完成三语新建后重开，模板标识、105% 缩放和位置保持。小屏[输入框](../../../output/i18n-20261213/wave14/review-zdad/language-layout-save-zh-Hans.png)、[繁中选中上一步](../../../output/i18n-20261213/wave14/review-zdad/language-layout-selected-zh-Hant.png)和[英文返回球桌](../../../output/i18n-20261213/wave14/review-zdad/language-layout-applied-en.png)均可查验。按键编辑、另存不改局面。真机读屏、击球和外部交接都未计入。

## 进度估计

沿用[此前计量](WAVE64.md)。五条路径中，训练过程新增真实课表上已完成热身、未交专项、计时、笔记和提醒并存验证，工时估计由 90% 调整为 95%。其余四条仍为 95%，按 M1 占全案 20% 计算，M1 约 95%，全案约 19%。百分比只表示投入进度。每种目标语 3,988 项候选和 216 个内部教学字段不代表通过译审。跨版本的 UI 结果与 56 个主批局部验证也不代表所有页面已通过。大规模接入等待[真实读者与技术审校](HUMAN-ACCEPTANCE.md)，发布包仍为简中。

## 模版历史失败复核

此前汇总会用同一方法在另一尺寸的结果替代小屏状态，或以较短的返回路径替代完整方法。现把计划模版两项也按系统分开，撤下旧的例外条件，保留所有历史记录。

[ZDAE 小屏 2/2](../../../output/i18n-20261213/wave14/review-zdae/tests.json)覆盖 14U 英文编辑未打开保存菜单与 14L 中文模版卡片返回路径。原生英文界面从[编辑两轮](../../../output/i18n-20261213/wave14/review-zdae/language-builder-rounds-en.png)到[保存菜单](../../../output/i18n-20261213/wave14/review-zdae/language-builder-save-en.png)，再到[重开](../../../output/i18n-20261213/wave14/review-zdae/language-builder-reopened-en.png)，保留测试名称、两轮、每组 15 球和合计 150 球。中文卡片核训练页 1、2、3、4、6、7、9 个动作与计划列表 8 个动作，含[九项](../../../output/i18n-20261213/wave14/review-zdae/template-trainingHome-9.png)、[列表八项](../../../output/i18n-20261213/wave14/review-zdae/template-planList-8.png)。验证列数、显示次数、标题与封面关系，以及编辑后返回原列表。

[4C 原基线](../../../output/i18n-20261213/wave4/review-c/summary.json)在应用未运行时失败，当前测试源码没有 testBaselineRecord。保留原失败，不用异名用例抵消。另见 [Y 选择器与执行差异](WAVE64.md)。原先三条错配方法在 [ZD](../../../output/i18n-20261213/wave14/review-zd/tests.json)按 SceneTrainingLifecycleTests 的实际名称通过，Y 的缺项仍保留。
