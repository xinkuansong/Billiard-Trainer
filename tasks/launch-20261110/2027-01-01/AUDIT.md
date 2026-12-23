# CuePhys 1.0 上线前审查记录

2026-12-19 北京时间，首轮。回到[上线总控](README.md) · [市场分组](MARKETS.md) · [候选包测试表](../../test-plans/TP-P8-CuePhys-1.0.md)

**结论为暂不提审。** 核查覆盖本机工作区、项目门禁、公开服务、现行专项报告及旧台账冲突。未进行逐行全库审计、签名构建、真机交易、生产内部复查或逐国法律审定。本轮没有读写商店后台。下列实测以本轮取样时的文件为准，后续变更要重新绑定到候选版本。

> 10:17 增补。下文保留早间盘点时间点。[市场后续](MARKETS.md)已补齐首轮初筛，175 区仍未批准。四页资料背景已获用户认可，原会话继续做 App 与商店素材三语适配。见[三语复核](FIRST-RUN-I18N.md)和[官网专项](WEBSITE.md)。

## 1　本轮实测

| 对象 | 结果 | 对发布的影响 |
|---|---|---|
| Git | main，HEAD `7087780f4fd396ed6fbf933cbb62e55e5f3a9647`。限定下表所列目录取样。源码和资源尚未完整收进同一提交 | 单独签出 HEAD 会遗漏当前工作。先按任务认领差异，严禁一次全库添加或清空别人改动 |
| 项目门禁 | `make -f scripts/Makefile verify-gate` 退出 **2**。精讲同步、发布链路均 FAIL 0，双端数据结构 FAIL 0 / WARN 0，最后在 v47 导航签名失败 | R01。独立调用写盘检查又发现第二处漂移，见下文。当前不能宣称总门禁通过 |
| 本地后端 | 在 backend 执行 `npm test`，Node 测试 54/54，失败 0，跳过 0 | 覆盖本地实现，不能证明现服版本、授权或海外可达 |
| 身份校验脚本 | `python3 -B scripts/test_verify_release_identity.py` 5 项 OK | 用例验证脚本，待对实际 Archive 和分发包查验 |
| 工具链 | Xcode 27.1（27A9275），iPhoneOS SDK 27.1。钥匙串识别 Apple Development、Apple Distribution 各 1 份有效身份 | 本机有签名身份。Team、主 App 和扩展 profile、分发签名及上传处理仍待验。核对 [Apple 工具链要求](https://developer.apple.com/support/upcoming-requirements/) |
| 工程 | [配置源](../../../project.yml) 与 [工程](../../../CuePhys.xcodeproj/project.pbxproj) 均见 1.0.0 (1)，目标 iOS 17，iPhone / iPad。商店快照为 iOS 1.0 | 恢复后核实际版本串、已用 build 和关联结果，提前统一，不能据此断言已发生拒收。每个新二进制使用新的 build |
| 源文件 | 对下列目录运行 `git diff --check` 退出 0。74 份 drill JSON 中 isPremium 为 false 44、true 30 | 仅查已跟踪差异的空白问题和资源字段，不推断最终包里可见课程数、权益或教学准确度 |
| 隐私清单 | [主 App](../../../CuePhys/PrivacyInfo.xcprivacy) 声明不追踪、9 类数据、UserDefaults 和 SystemBootTime。[微信封装](../../../Packages/CuePhysWeChat/Sources/CuePhysWeChat/PrivacyInfo.xcprivacy) 声明 UserDefaults 访问 | 逐个并入最终归档的 SDK、扩展、网络行为、云日志与 [Apple 隐私披露](https://developer.apple.com/app-store/app-privacy-details/) 交叉核对，不能按源码项数填报 |
| 对外服务 | 匿名 HTTPS GET，en-US 请求头。[支持](https://youbilliards.com/support/)、[隐私](https://youbilliards.com/legal/cuephys-privacy/)、[条款](https://youbilliards.com/legal/cuephys-terms/)、[AASA](https://youbilliards.com/.well-known/apple-app-site-association)、[健康](https://api.cuephys.com/health) 全部 200，AASA 含正式 Bundle ID。三网页标题为中文，含 zh-CN | 仅本机公网路径。三语稿仍是预览，海外连通、Apple CDN、授权回跳、真实客服收件另验 |
| 发行范围 | 在 [地区工作包](../international-privacy-20261219/README.md) 执行 `python3 -B review.py --release` 退出 1。175 条均未确认，39 初筛待核、2 建议暂缓、134 未评估 | 范围未定，不能由商店旧配置推定全部可发。详见[分组](MARKETS.md) |

### 代码与资源的具体差异

在项目根运行 `git status --porcelain=v1 -uall -- CuePhys CuePhys.xcodeproj project.yml Config backend CuePhysTests CuePhysUITests CuePhysLiveActivity Packages`，未跟踪按文件计。共享目录会继续变化。

| 范围 | 修改 | 删除 | 未跟踪 |
|---|---:|---:|---:|
| CuePhys | 337 | 2 | 207 |
| 工程与 project.yml | 2 | 0 | 0 |
| CuePhysTests / CuePhysUITests | 102 | 0 | 0 |
| Packages | 1 | 0 | 1 |
| backend | 2 | 0 | 1 |

- 207 份含 168 JSON、16 PNG、10 JPG、7 MP4、3 USDZ、2 Swift、1 xcstrings。两份 Swift 为 BrandPresentation 和 ProOffer。检查品牌视频、三语数据、房间模型是否被有意纳入、排除或仅作预览。Packages 内 .swiftpm 本机元数据单独判定。用干净候选重建，防止靠本机额外文件才能运行。
- [检查器](../../../scripts/verify_v47_ui_baseline.py)取导航标记及后续行计算签名。登记和现状各 53 个文件，共有文件中 30 个签名变动，SubscriptionStatusView 退出标记集合，ProOffer 新增。两个入口 [购买](../../../CuePhys/Features/Profile/Views/SubscriptionView.swift) 和 [已购](../../../CuePhys/Features/Profile/Views/SubscriptionStatusView.swift) 都调用 [ProOffer](../../../CuePhys/Features/Profile/Views/ProOffer.swift)，弹窗逻辑转移。旧文件仍在。逐个审查生产入口、测试路由、退出动作及未登录回流，再维护 [覆盖表](../../../docs/design/v47/route-coverage.csv) 和签名。30 个差异不代表 30 个功能故障。
- 两个测试文件 BTShotHUDBarRenderTests、V29W6HistoryStatisticsKindTests 都存在，直接创建目录、写 PNG 改成了 XCTAttachment。审查附件保存和退役策略、其它写入入口后再更新 [清单](../../../docs/design/v47/write-surface-files.txt)。不能只重算基线。
- [Makefile](../../../scripts/Makefile) 的 archive 调用身份校验，export 依赖当前缺失的 scripts/ExportOptions.plist，upload 只打印说明。选择受控导出或 Organizer 分发，按同一份已验归档执行，避免 export 依赖再次归档覆盖原件。以 Apple 处理回执和可选 build 为准。

## 2　历史证据与现行差距

| 专项 | 可以沿用 | 仍需取得 |
|---|---|---|
| 语言与新视觉 | [三语内部收官](../../i18n-20261213/current/WAVE552.md)记录 529/529 组。[逐语建议](../../i18n-20261213/current/WAVE550.md)明确外部启用待验。引导会话中资料四页只换背景的版本为独立预览 | [语言集合](../../../CuePhys/Core/Localization/CueLanguage.swift)、[环境注入](../../../CuePhys/App/CueLanguageEnvironment.swift)受 DEBUG 限制，Release 还排除词库、计划、动作、索引、教学图和权限文案。须逐处迁移、验证真实包，不打开全局 DEBUG。重新核对三语改版页、微信不可用状态、升级和系统弹窗 |
| 身份和历史 | [原手机](../../wechat-login-20261203/IPHONE-ACCEPTANCE-20261204.md)有真实重登证据。[会话部署](../../login-flow-20261211/storekit-deploy/RESULTS.md)生产 9 组和双模拟器通过，身份为合成。[B6](../../account-data-reliability-20261204/B6.md)有覆盖安装与旧记录核对 | 新身份、取消、中断、双设备、同步关闭、迁移拒绝、真实新练习、重装恢复、跨年统计、授权撤销与重新注册。旧历史不恢复。不得用个人主号做注销试验 |
| 会员 | [StoreKitService](../../../CuePhys/Data/Services/StoreKitService.swift)只请求新永久商品，购买带归属标识。[本地验证](../永久会员本地验证.md)已核登录归属 | 当前 Pro 新页与 [SubscriptionManager](../../../CuePhys/Data/Services/SubscriptionManager.swift) 需 TestFlight 沙盒证明。尤其是注销再注册后旧交易归属、无标识交易人工处理、换号避免二次付款 |
| 健康和隐私 | [生产核查](../生产端隐私核查-20261211.md)记录 P01–08。[整改交接](../international-privacy-20261219/OPERATIONS.md)显示 P01、04 有本地修复，P06 有更新部署证据 | 当时发现非 HTTPS 入口可达、日志保留完整请求、轮转异常、错误输出风险。现况未知。获准后优先核入口、来源和日志最小化、轮转、诊断、云代理、受托方、留存与删除，不能按旧报告认定已修或仍然暴露 |
| 备份 | [异机补拉](../备份恢复修复-20261218.md)已核业务和注销回执、摘要与短时心跳 | 核下一自然周期，受限隔离恢复并重放注销，核无复活和告警送达。补拉没有补齐中断期每一天 |
| 桌面体验 | [帧率决定](../../performance-control/LAUNCH-60-20261219.md)保留 30、默认 60，120 灰显。桌面页历史分场景验证可按源码复用 | 同包手机和 iPad 长局、拖瞄、切页、温升、前后台、失焦与声震。仅对变更和相关消费者按[现行规范](../../../docs/design/table-pages/球桌页面统一规范.md)补证 |
| 商务与备案 | [12 月 11 日商店快照及 13 日补记](../ASC-商店与内购配置-20261211.md)记录付费协议、银行、税表、DSA、App 备案 **苏ICP备2026091631号-2A**、永久商品和候选素材 | 不再按旧表重办。网站 -1 和 App -2A 分开核公示、查询链接和主体。备案不代替经营许可适用性判断。后台恢复后核新提示、年龄与内容声明、地区与隐私标签、首个 IAP 关联 |
| 品牌与交付 | 旧快照有 iPhone 5、iPad 4 和 IAP 1 张，音效按既有决定沿用 | 正式版逐图比对，重点检查新引导、权益和语言。海报认可与真实界面截屏分开。核影片、图像、球房、字体、模型、教程、商标及第三方许可，保留来源。音效自制沿用原工作假设，未独立确权 |

## 3　冲突处理

1. [旧 P8](../../phases/P8-polish-release.md)、[旧 Pro 表](../../test-plans/TP-PRO-20261017.md)包含月付、年付及换号恢复旧规则。以[现行商业规则](../../../docs/08-商业化与合规.md)、11 月确认的归属及[12 月免费量](../../FREE-QUOTA-5-RESULTS-20261203.md)为准。月年商品不首发，独立账号 B 不能领取 A 的购买。
2. [P18 B7](../../phases/P18-release-convergence.md)曾要求 c042 改收费。[现有初级蛇彩](../../../CuePhys/Resources/Drills/positioning/drill_c042.json)标免费。与专项蛇彩练习分别核实。12 月 21 日[产品定稿](../../../docs/handbook-decisions/snake-access.md)保留单课免费，走位Ⅱ计划和蛇彩专项仍需 Pro，旧改价要求已废止。
3. [人工项](../../HUMAN-REQUIRED.md)里的短信、清库、旧资质状态不作为新操作指令。H04/05/09/10/12/13/17/19/24/26–28 映射到新验收表。H20、23 排查影响核心的缺陷，避免将全部历史技术积压变成首发前置。
4. [TP-P7](../../test-plans/TP-P7.md) 与 [TP-P8](../../test-plans/TP-P8.md)各含 68、109 个未勾选标记，[合规表](../../compliance-checklist.md)有 36 个。旧表含过时命名和准备步骤。按适用、被替代、未验逐项建立映射，不能将标记数当故障数，不能提前记 Phase 通过。
5. 已读近期引导、三语、国际数据、帧率四个专项会话的结束记录，未派重复任务。发布结论优先使用同一候选的实测、用户决定和最新外部回执。历史汇总只用于定位。
