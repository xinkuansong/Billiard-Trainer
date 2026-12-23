# 技术待核专项 QA 复核

范围为 T01、T04、T15、R10 与 R01 导航。本轮仅检查工作区源码、已保存的证据账本和测试选择器。未启动设备、编译、联网、访问账号或服务。主控统一签收与资料全书维护。

## 可复现结果

运行 `python3 -IB tasks/product-handbook/tech12/qa/check.py`。本轮退出 0，原始输出见 [current.json](current.json)。逐一定位 13 个宿主的生产文件、源码锚点、项目 Sources 引用、整文件哈希、现行导航窗口签名及原候审签名，另检查九个选择器在对应 XCTest 类或扩展有真实声明。原基线 53 项，上一轮候审和当前均 54 项，导航窗口签名与上一轮候审逐项一致。该签名只覆盖导航匹配行及邻接行，不能推定整文件与旧安装包字节相同。机器检查成功只说明盘点成功。

[hosts.tsv](hosts.tsv) 列出八组 13 宿主的对应范围和缺口；[旧候审](../../resolution/routecheck/README.md)仍需人工审核覆盖表及签名。没有修改基线。W572 三语统计分组和同名模板已经有冻结输入的实跑证据，按其范围继续沿用定位，本批不重复执行。上一轮未测的取消、非授权门控、旧快照标题回退仍不可关闭。

## 定向回归选择

[selectors.txt](selectors.txt) 是建议单台受管 iPhone 16 顺序执行的九项，手机旋转、首启夹具与本地 StoreKit 状态应由测试方法负责。均无固定外部输出路径，截图及相关诊断使用 xcresult 附件，局部测试仍依赖 DEBUG 功能。第二项与第五项使用 `-syncRepair.loginSheet`，实际生产签入之前 AuthService 在 DEBUG simulator 返回虚构身份，同一参数使 CuePhysApp 注入 SyncRepairUITestBackend 与无网络监听的协调器；第五项使用 Products.storekit 初始化本地 SKTestSession，并在退出时清除其测试交易。不触发真实 Apple 授权、购买或外部订阅管理。若受管队列不能提供本地 StoreKit，单独省略第五项，不尝试真实购买。

| 用例 | 实际断言 | 局限 |
|---|---|---|
| FirstRunSkipResumeAndLargeText | 最大字、资料跳过、重启仍在未完成页、四步跳过后游客进入训练 | 通过夹具进程复启，非真实空安装、非飞行模式 |
| FirstRunLoginChoiceResumesAndSkipIsRemembered | 首启四步跳过、无微信、重启仍在登录选择、游客进入后再次重启仍到训练 | 假后端；未证明真实 OAuth |
| DailyPocketPreviewHoldAndRestore | 3D 按钮顺序、普通及极早松手、布面/三人称/第一人称、俯视不可用、2D隐藏 | 内存盘面及当前宿主，需核实际附件；非完整 T04 |
| V79DailyOrdinaryShot | 正式每日宿主实打，当前相机状态与实际球事件交叉核对 | 单杆，未覆盖其它页面和长周期承载 |
| MembershipReturnsFromLoginWithoutAutomaticPurchase | 购买入口触发模拟登录、保持本机、恢复同一商品及价格、没有本地 StoreKit 交易 | 未真实登录或交易，不证明真实恢复 |
| HelpEnglish | 五个帮助目的页实进实返、内容与链接可见，游客无云同步开关 | 英语单手机，未观察实际账号跨设备 |
| AnglePredictionBothLinksEnglish | 偏差题两链接不重叠且有效命中，进入练习设置 | 未证明普通答题的单链接 |
| AnglePredictionBothLinksLargeEnglish | 同一链接可见性与大字下进入原理 | 仍需普通偏差及其他语种 |
| referencedTutorialImages_allResolveFromBundle | 非空精讲引用集，每张引用用实际图像加载器解码 | 不证明资源全集一致、计划数据、教学语义或正式签名包 |

补充可选项：OnboardingProUITests/testButtonAndSwipePagingThenGuestTraining 验证前后分页、越界防护、完整资料选择及未成年人游客训练。TrainingHelpLanguageUITests/testJournalSearchRetainsTheOtherSessionOnTheSameDay 三语夹具搜索同日两记录并核顺序，不验证删除。CueLanguageUITests/testLibraryDetailAndTutorialNavigation 从动作库进入精讲并返回原详情，未进入 DrillRecordView 训练图集。TrainingUtilitiesUITests/testManualNotesReminderAndHelp 涉及系统提醒设置，排除本批。DailyLayoutLifecycleUITests/testDailyCoreActionsAndCameraRemainReachableAfterRealShot 和 testDailyAimChangesWithoutFiringAndControlsStayInsideWindow 需要注入独占 DAILY_ADAPTIVITY_DIR，故本清单选附件型方案。TwoViewCameraUITests 旧诊断入口可写入 App Documents，不加入本清单。

## 行为验收的剩余范围

- T01 旧新装及根页证据来自 9 月 snapshot004，现有首启、游客、冷启夹具能补局部。正式候选真正空安装下的飞行模式、完整引导、五主入口、空少正常真实数据状态及定稿媒体仍须独立验。
- T04 12 月 W6 的 259 项和 v84 看线/相机推广测试可定位页面行为及历史通过结果。两条补测只覆盖当前每日宿主部分交互。现行候选角度多球贴库、走位、分离角、翻袋、解球、防守、撤销或重试、离开再入、跨页状态隔离和真实帧节奏仍缺整体验收。
- T15 双语审核备注按旧 access/REVIEW.md 是可执行候选稿。模拟登录、商品选择与游客训练只能补技术路径，未经外部人员在同一签名候选盲走，真实账号、购买/恢复、删除及审核访问材料仍缺证。
- R10 旧 W6 矩阵及 9 月内容打包实测不覆盖当前候选开发树。当前图像宿主单测只证明该次构建的引用可解码；同源矩阵、资源完整性、正式候选总门禁和其他 P0/P1 证据仍须补齐。
- R01 导航签名与候审完全一致，已确认静态差异无需重复归因。八组中的统计分组及模板子范围已有历史冻结证据，剩余分项见 hosts.tsv。正式签名刷新须人工审核和同源候选证据；写盘主树已由主控按授权验收 221/221，本表仅管理导航。

因此五项均无足够证据自动正式关闭。可以将当前静态盘点、新选择器检查和 W572 原范围的历史证据交主控使用，待本批实际结果后逐项更新实测覆盖。

## R01 覆盖表占位清理候选

正式覆盖表中含 planned 或 new-v47 的 23 行已逐项关联到 [placeholders.tsv](placeholders.tsv)。只读校验 `python3 -IB tasks/product-handbook/tech12/qa/check_placeholders.py` 退出 0，[原始结果](placeholders-checked.json)确认 22 项真实测试声明及 16 项实际可读取 PNG 文件（含旧基线 5 个），记录源码行、图 SHA-256 和尺寸；有 frames.json 的同目录图进一步验证原清单摘要一致。七行未定位实际原图，其中 BatchBallExtractionView 亦没有确认专用选择器。AvatarCropView 的关联测试只验证头像存储层，裁剪交互尚未有对应验证。已核实文件存在、来源命名和可追溯索引；本轮未逐张观看原图或全部验证截图对应记录的测试执行身份。候选列中的测试符号和图片可能来自不同范围或版本，不能合并成同一次通过证明。各行 gap 明确剩余条件。没有改写正式 CSV、签名或历史证据。
