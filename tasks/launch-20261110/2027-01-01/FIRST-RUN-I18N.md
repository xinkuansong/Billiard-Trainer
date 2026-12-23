# R02 / R03 / R15　首次使用、Pro 与商店三语复核

2026-12-19 10:15，北京时间取样。[回到总控](README.md) · [候选包验收](../../test-plans/TP-P8-CuePhys-1.0.md) · [官网依赖](WEBSITE.md)

**判定为内部候选正在改进，正式三语尚未通过。** 已读「App 引导页视觉优化」当前任务，用户接受四页资料新背景，要求保持其余设计，并明确三语适配包括商店海报与视频。保留已认可的构图和交互。原会话继续处理素材和原生候选，以下为总控独立复核意见，未改其代码或发起重复构建。

## 已经核实的部分

- [六页引导](../../../CuePhys/Features/Profile/Views/OnboardingView.swift)有三套标题和正文，第六页按语种选电影及封面，当前资源目录有 06、06-en、06-zh-Hant 三对 MP4 / JPG。已看[小屏英文第六页](../../../output/profile-backdrop-native-1219/se-languages/7347BB26-646D-4F5F-A10D-63299766876C.png)、[繁中第六页](../../../output/profile-backdrop-native-1219/se-languages/CA68233A-E8B7-422D-AA9C-A0C2727E3250.png)和课程/记录抽帧，画面有相应语言。未逐帧核完全部商店视频。
- 小屏隔离模拟器 [se-languages.log](../../../output/local-test-runs/aafc154e22ef4627bd8bd82f45027d81/evidence/se-languages.log)有 testPackagedStrings、testOfferLanguages、testProfileBackdrop、testTourLanguages 四项通过。见[用例](../../../output/cuephys-localized-1219/screens.swift)、[四页资料用例](../../../output/profile-backdrop-native-1219/review.swift)和[原图索引](../../../output/profile-backdrop-native-1219/se-languages/manifest.json)。这些测试注入语言和隔离身份，购买使用本地会话。通过证明相应控件和选定动作可达，不能证明商店包首次跟随系统、全部文案等价或交易成功。
- 已抽看[英文 Pro](../../../output/profile-backdrop-native-1219/se-languages/3F90445F-61BE-4072-AB0C-922F22DF4296.png)、[繁中 Pro](../../../output/profile-backdrop-native-1219/se-languages/0B9B9603-E11B-45FD-94B1-84812D753CCE.png)和[英文工具明细](../../../output/profile-backdrop-native-1219/se-languages/9C9F586A-C0EF-4E22-89DB-98FD83008587.png)。三组数字、对比表和购买区已有对应版本。顶部“运营商”是模拟器状态栏，不能据此断言 App 漏译。¥198 是当前测试配置，价格应按 StoreKit 店区显示，不能按语言硬编码币种。

## 应当带回原专项的问题

| 优先次序 | 本轮发现 | 收口条件 |
|---|---|---|
| 1 正式包 | [RootView](../../../CuePhys/App/RootView.swift)只在 DEBUG 注入语言环境。[语言集合和读取器](../../../CuePhys/Core/Localization/CueLanguage.swift)、[设置入口](../../../CuePhys/Features/Profile/Views/SettingsView.swift)及[资源排除](../../../project.yml)都有独立限制。[ProBenefits.groups](../../../CuePhys/Features/Profile/Views/SubscriptionView.swift)的非调试分支还直接指定简中 | 发布专项逐处核对。即使开放语言列表，详情也可能回到简中。不得用开启 DEBUG 解决。正式包无预览声明、无测试入口，三种系统默认及 App 手选状态均实测 |
| 2 购买承诺 | 小屏原图为“5 per category/day”，10:16 重读候选词库已缩成“{count} each/day”，未在新实包复验。“each”仍可能指三个大类；详细权益写“per drill”。[训练项](../../../CuePhys/Core/Training/TrainingProject.swift)与[独立额度](../../../CuePhys/Features/AngleTraining/AngleUsageLimiter.swift)说明各专项独立。用户可能误以为整个大类共用 5 题 | 建议短表用“5 per drill/day”，必要时分两行，详情说明每个专项 5 题、2D/3D 共享，多球按局单列。三语核同一数字、单位与范围，购买页和已购页都查。小屏核短文案不贴列边 |
| 3 品牌一致 | [词库](../../../CuePhys/Core/Localization/CueLanguagePilot.json)的 introSlogan / homeSlogan 简中相同，繁中分别为“每一桿，都更有把握。”和“讓每一桿，都更有把握。”，英文分别为“Play every shot with confidence.”和“Build confidence with every shot.” | 沿用此前同句决定，每语种只保留一个对外表达。按启动页与首页实际画面核对后检查引导录像及海报里嵌入的首页，受影响的素材才重做 |
| 4 登录到官网 | [英文登录](../../../output/profile-backdrop-native-1219/se-languages/570E5993-5AE7-4746-AB8A-E77FFD3EFC2F.png)、[繁中登录](../../../output/profile-backdrop-native-1219/se-languages/B22BEC84-C7E9-4CAD-B9ED-E5681487F6B4.png)已有本地化入口和中国大陆存储提示。官网公开的条款、隐私和支持仍只见简中 | 官网与客户端约定语言路径，含手选语言与系统语言不同的场景。登录、购买、设置和商店各点开一次，核正文、返回、联系方式及读屏 |
| 5 动作与用语 | [每日清台英文](../../../output/profile-backdrop-native-1219/se-languages/BF65C91D-46F7-4374-97B7-712053E76A71.png)按钮为 Top / Follow，台球语境易与高杆混淆。[资料末页](../../../output/profile-backdrop-native-1219/se-languages/F759632F-CD88-420B-B7F4-E200CE1CCB9B.png)为 Start training，[流程](../../../CuePhys/Data/Services/FirstRunProfileFlow.swift)通常先进入可跳过的登录页 | 建议复核 Overhead / Follow cam 及读屏完整标签。资料只改背景的约束继续生效，末页文字作为产品观察项，未经确认不改交互或文案。未满 14、跳过和成人分别验证 |
| 6 商店与媒体 | 第六页已有对应语言，海报和预览片仍在制作。原生测试不会验证每一张对外素材。测试记录中的本地金额、状态栏、系统日期和示例账号要单独审查 | iPhone、iPad 分开列简中、繁中、英语清单。按成片抽检每个镜头首中尾、运动中的按钮/球房字样、课程/成绩和海报内嵌 UI。确认支持语言与实包相同，旧英文“仅简中”按定稿修改 |

## 放行前复验

1. 用最终签名版或同一 TestFlight build 正常新装，不带启动参数。简中、繁中、英文分别从启动到 6 页引导、4 页资料、登录、游客、训练、会员、恢复、已购页和支持。使用真实系统地区和不同店区组合，禁止把应用语言、系统日期与商店币种混为一项。
2. 从第六页切到资料再返回，核第六页的封面、视频、暂停、重播、减少动态效果、从后台回来。检查默认语言、手选、切回自动、非支持语言回退、强杀重启、旧偏好升级。资料与训练记录不重置。
3. 小屏手机、标准机、iPad 竖横和窄窗，三语逐个验主按钮、长计划名、分栏、弹窗、返回、最大字号、VoiceOver。对比表看清每项含义，不能只测有按钮。商店无商品、待批准、取消、恢复空、已购、撤销及不同购买账号走对应路径。
4. 归档本轮实际包身份、每一项截图/视频及失败复验。原会话新增结果以最新证据更新，不能把 12/18 的内部 529 组回归沿用为此次改版的通过证明。
