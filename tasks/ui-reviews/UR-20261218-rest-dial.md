# 训练记分页 · 组间休息

## 12 月 19 日 · 最终居中版跨设备复验

iPhone 16 Pro 由用户实机确认。本次仅测试并记录，未修改 App、布局、位置、配色或真机安装。使用独立安装标识、内存数据和简体中文，在原生训练页点开休息弹窗。测试副本中的 550 份 App Swift 文件在构建前逐一比对。结束时[复核训练页](../../output/rest-dial-20261219/device-review/source-verified.json)与已确认的真机版本哈希一致。期间另有欢迎和会员相关文件变化，范围见同一记录。

| 模拟器 | 系统 | 覆盖 | 用例 | 截图 |
|---|---|---|---:|---:|
| iPhone SE 3 | iOS 17.0 | 竖屏深浅色、最后 10 秒和自然结束 | 3 | 3 |
| iPhone SE 3 | iOS 26.3.1 | 竖屏深浅色、深色最大辅助字号 | 3 | 3 |
| iPhone 13、17 Pro、16 Pro Max | iOS 26.3.1 | 竖屏深浅色 | 6 | 6 |
| iPad mini 6、iPad Pro 13 英寸 M4 | iPadOS 26.3.1 | 横竖屏深浅色、深色最大辅助字号 | 6 | 12 |
| iPad Pro 11 英寸 M4 | iPadOS 26.3.1 | 横竖屏深浅色 | 2 | 4 |

**结果**　同一模拟器构建，8 组最终运行 20 项全过，无跳过。[28 张截图](../../output/rest-dial-20261219/device-review/index.html)均经尺寸、解码、去重与目视检查，见[清单](../../output/rest-dial-20261219/device-review/verified.json)。TP03、07、09、21、26、32 继承原居中卡片。表盘圆整、数字完整，未见磨砂、意外遮挡、控件截断或移位。三项操作触控区均在窗口内，最小边至少 44 pt。每组均验证加时、最小化、重新展开和手动结束。SE 3 最大辅助字号下完成按钮底边距屏幕底部 60 pt。iOS 17 倒计时 0:09 时进度呈金色，归零后弹窗自动消失。

**视觉观察**　iPad 横屏原卡片较宽，表盘居中，两侧留白较多。原按钮在深色下对比偏弱。[截图取色](../../output/rest-dial-20261219/device-review/colors.txt)测得「完成休息」白字与绿底对比度约 3.28∶1，浅色约 6.54∶1。按用户要求保留原样。

**复验和边界**　保留 [SE 3 首次测试服务连接失败](../../output/rest-dial-20261219/device-review/B2/results.log)及 [13 英寸 iPad Pro 首次窗口停在横屏](../../output/rest-dial-20261219/device-review/A8/results.log)记录。确认空闲后重启相关模拟器，原设备、同构建、同断言复测通过。所有有效结果均来自本机。此次未覆盖分屏、多窗口、VoiceOver 或其他真机，未验证锁屏、通知、灵动岛、声震及性能。

## 12 月 19 日 · 恢复原居中弹窗，仅更换表盘

用户明确只修改计时器样式。此前新增的磨砂和底部占位均超出需求，现已撤销。以[改版前工作区](../../output/rest-dial-20261218/before.swift)为准，[逐行比对](../../output/rest-dial-20261219/center/scope.log)确认表盘外仅变动一处说明注释。原 200 pt 基准、232 pt 上限、32% 黑色遮罩、最小化、标题、按钮和列表全部保留。TP03、07、09、21、26、32 恢复原有布局与交互。下文底部版判定及测量仅保留追溯。

[同尺寸预览](../../output/rest-dial-20261219/center/comparison.png)来自独立 SwiftUI 宿主和样例背景，依次为原版、修正版和修正版最后 10 秒。[构建通过](../../output/local-test-runs/45d4f5d13ce541d293c962d7534dae7b/evidence/device-build.log)，签名已验。iPhone 16 Pro [安装](../../output/rest-dial-20261219/center/install.log)并[启动新包](../../output/rest-dial-20261219/center/running.txt)，首次启动前[核对](../../output/rest-dial-20261219/center/data-check.txt) 15 张表、162 条训练记录、5 份文件及 32 项偏好一致。构建工作目录回收时剩余空间增加 0.56 GB，设备备份与构建证据保留。未重跑界面自动化或采集真机画面，使用效果待用户复验。

## 12 月 19 日 · 休息时保留训练列表（用户否决，已撤销）

iPhone 16 Pro 深色 0:43 用户反馈「后面的内容都给遮挡住了」。第二版在整个训练窗口叠加了黑色蒙层与磨砂。[本次调整](../../output/rest-dial-20261219/layout.patch)让休息卡和滚动区各自占位。记分和总览都保留顶栏与底栏，点击向下箭头可收为本场小浮窗。

**局部检查**　TP01、03、04、08、26、27、30、31 继承训练入口、安全区、顶栏、按压、计时与偏好、生命周期和提醒。TP02、07、09、21、24、32 按业务调整，球形图留在原滚动区，休息卡与列表分开，操作纵排，列表至少留 88 pt，卡片超高可独立滚动。TP19、20、29 继承原设置与图解加载。TP05–06、10–18、22–23、25、28、33–34 不适用于休息计时控件，该控件不持有球库、出杆、相机、重打、自由布局、考核或编辑能力。TP35–36 见下列证据及 DR-506。球形图自身、成绩及声震路径未改。

**验证范围**　使用单独 macOS SwiftUI 宿主加载本轮卡片，采用样例上下栏与 14 行占位数据，模拟常规及大号文字。[五组滚动到末项](../../output/rest-dial-20261219/scroll-full.log)，[402 点](../../output/rest-dial-20261219/scroll-402-false.png)、[375 点大字](../../output/rest-dial-20261219/scroll-375-true.png)、[320 点大字卡片滚到底](../../output/rest-dial-20261219/scroll-action.png)可见末项和操作。这些为独立布局检查。未重跑 iOS 界面自动化，未验证真实球形图展开、键盘、VoiceOver、iPad 或新增布局的真机视觉。此前模拟器通过记录仅属前两版。

**真机**　[构建成功](../../output/local-test-runs/68aca9c8df8e45e6a1e6e2987506ae57/evidence/device-build.log)，已核对开发签名、设备许可及表盘颜色资源。iPhone 16 Pro [原位安装](../../output/rest-dial-20261219/install.log)，首次启动前[比对](../../output/rest-dial-20261219/data-check.txt) 15 张表、161 条训练记录、5 个文件和 32 项偏好均一致。[启动后进程](../../output/rest-dial-20261219/running.txt)匹配新包。构建目录已回收，即时可用空间增加 0.56 GB。保留私有备份、构建及布局证据。待用户实机体验。

2026-12-18 · DR-506 · [训练页](../../CuePhys/Features/Training/Views/ActiveTrainingView.swift) · [本轮差异](../../output/rest-dial-20261218/changes.patch)

[原版浅色](../../output/rest-dial-20261218/before-light.png)和[原版深色](../../output/i18n-20261213/wave14/review-zdcd/lesson-totalConfirm-zh-Hans.png)均有两圈相同进度和两处状态文字。浅色取自本次 iPhone 15 Pro 测试录像，深色取自 12 月 16 日训练记录验收，两者的课次和计时值不同。

新版将 32 pt 数字改为基准 64 pt，按动态字号和可用宽度调整。白球从 12 点方向沿弧线回到起点。剩余比例以加时后的总时长计算，刻度不代表固定秒数。减少动态效果时关掉表盘旋转和数字转场。浮层保留当前窗口的安全区，卡片最宽 400 pt，内容超高允许滚动。仅在辅助字号下省略细刻度、标题图标和收起文字，按钮保留辅助名称并纵向排列。

## 第二版 · 细齿金属表圈

按用户对层次感和轻微机械感的要求，采用[三版预览](../../output/rest-dial-20261218/mechanical/trio.png)的中间方案。表圈有 120 道浅细槽，进度用连续弧。白球与弧端同步，亮面朝左上。盘心增加放射纹、品牌和三枚菱形，字号超过 XL 时后两者隐藏。[320 点宽预览](../../output/rest-dial-20261218/mechanical/narrow.png)覆盖四位数字、变色和归零。上述预览来自独立 macOS SwiftUI 宿主，使用固定读数。

在 iPhone SE 第三代 iOS 26.2 模拟器运行[第二版改动](../../output/rest-dial-20261218/mechanical/changes.patch)，[三项通过](../../output/rest-dial-20261218/mechanical/mech/evidence/result.json)，0 失败，0 跳过。[同款机型 0:39 前后对照](../../output/rest-dial-20261218/mechanical/compare.png) · [状态浏览](../../output/rest-dial-20261218/mechanical/index.html) · [15 张截图索引](../../output/rest-dial-20261218/mechanical/mech-frames.json)。

- 浅色 0:56、深色 0:39 均可清楚读数，刻度和表圈分层。0:09 的弧和球边框呈金色，末位还在数字切换中。加时、收起、重新展开、提前完成与自然结束通过。中英文最大辅助字号下按钮纵排可见，拖动吸附通过。
- [普通字号用例](../../output/rest-dial-20261218/mechanical/probe.swift)仅注入隔离测试副本，复用第一版小屏测试的 8 ULP 容差。传输中断后核对前缀并续传，整包与[回传证据](../../output/rest-dial-20261218/mechanical/mech/fetch-verification.json)均完成校验。临时设备和构建已释放。此次只改休息卡外观，未在 iPad、实体设备或 VoiceOver 下复验，未复测锁屏或声震。

### 2026-12-19 · iPhone 16 Pro

当前工作区 CuePhys 主应用开发签名[构建通过](../../output/local-test-runs/da00ae11b6564fea8861a8416f1b10d6/evidence/device-build.log)。训练页和第二版样本逐字节一致，签名、描述文件和表盘颜色资源检查通过。[原位安装](../../output/rest-dial-20261218/iphone/install.log)后首次启动前，[比对](../../output/rest-dial-20261218/iphone/data-check.txt)数据库 15 张表（含 160 条训练记录）、5 个存档及资料文件、32 项偏好，一致。普通启动 5 秒后[进程路径](../../output/rest-dial-20261218/iphone/running.txt)匹配新包。真机视觉与声震待用户体验。保留私有备份、校验记录和构建日志用于恢复与追溯，临时工作目录已回收，可用空间即时增加 0.56 GB。

## 第一版验证记录

同一份隔离输入，内存训练数据。原版和新版两份快照仅训练页不同。原版构建通过，[测试中断](../../output/rest-dial-20261218/before-verified/evidence/tests.log)时系统测得最小化高度 43.99999999999997 pt，临时测试与 44 直接比较发生误判。保留原失败记录。小屏采集对该比较允许 8 个浮点最小间隔，仍会拒绝 43.99 pt。

### iPhone 15 Pro · iOS 26.2

[构建成功](../../output/rest-dial-20261218/after/evidence/build.log)，[执行 7 项](../../output/rest-dial-20261218/after/evidence/tests.log)，6 项通过，0 跳过，1 项失败。4 项业务回归覆盖末十秒逐秒反馈、加时和重开清除旧提示、收起时保持同一计时、自然结束退出。2 项界面回归覆盖直接开始 120／180 秒并提前完成，以及英语最大辅助字号下的加时、收起、拖动吸附、展开并结束。未修改 ViewModel、通知、声震或实时活动代码。

[新版浅色](../../output/rest-dial-20261218/after-still.png)和原版录像均取 0:58。同一半台直线球页面，浮层背景虚化，原双环与下方重复标题消失，读数居中，白球落在弧端，左右按钮可见。数值更替时系统数字滚动会有短暂模糊，长时长用例的两帧正好在过渡中，不用作静止读数证据。英语最大辅助字号下，Rest break 按单词分行，按钮完整。[辅助功能树](../../output/rest-dial-20261218/after-shots/9D6A880C-DF90-4B9C-B2F4-28F88FF620A1.txt)中最小化高 44.3 pt，加时与完成高 79 和 79.7 pt。

[额外截图用例](../../output/rest-dial-20261218/probe.swift)在新旧两包报告完全相同的 43.99999999999997 pt。该断言中断了此设备的普通字号深色和末秒采集。对比页同款手机部分仅采用录像中的原始浅色帧。[小屏用例](../../output/rest-dial-20261218/probe-compact.swift)只修正浮点精度，两个新版快照 App 输入逐文件一致。

### iPhone SE 第三代 · iOS 26.2

[三项通过，0 失败，0 跳过](../../output/rest-dial-20261218/compact/evidence/result.json)。[新旧对照及显示状态](../../output/rest-dial-20261218/index.html)。[15 帧索引](../../output/rest-dial-20261218/compact-frames.json)。

- 浅色 0:56 与深色 0:39 的刻度、端点和时间可辨。0:09 表盘及白球边框转金，末位处于数字滚动中。自然结束时完成按钮消失。按下加时后剩余时间增加，收起、展开、提前完成可用。
- 最大辅助字号下，简中和英文标题及两个操作都在窗口内。两语的加时、拖动浮窗、重新展开和完成均经实际点击。未改动浮窗定位或上一层训练页布局。
- 三个远端任务均已核验回传并释放构建，临时设备已回收。常规机的原失败与小屏复验分别记录。保留两份失败诊断、最终原图、前后对比和测试源码差异。未在实体设备、iPad、VoiceOver 或系统减少动态效果设置下验证，未重新验证实际声震及锁屏交付。
