# 游客登录、记录归属与小屏会员页

2026-12-18 · [三语内部版范围](WAVE496.md) · [碰库术语与实证](P2-WAVE502.md) · [需本人参与及产品选择](HUMAN-ACCEPTANCE.md)

## 两种游客状态

| 触发条件 | 用户能做什么 | 界面与行为 |
|---|---|---|
| 当前年龄限制生效 | 继续本机练习，查看受限原因 | 「游客模式」「查看功能限制」。会员入口说明权益，恢复和购买入口解释原因，说明页没有第三方授权按钮。 |
| 只有旧记录标为本机保留 | 仍能登录 | 「游客模式 · 点击登录」。说明旧记录不会合并。点开可见登录选项，不发起授权。 |

[状态判断](../../../CuePhys/Features/Profile/Views/SettingsView.swift#L5)和[原有账号逻辑](../../../CuePhys/Data/Services/AuthState.swift#L208)分别核对当前资格和记录归属。两种情况下都可能没有同步开关。[个人页](../../../CuePhys/Features/Profile/Views/ProfileView.swift#L222)保留用户昵称，默认名才显示通用标题。[说明页](../../../CuePhys/Features/Profile/Views/LoginView.swift)保留协议入口及原有登录条款，受限游客点「继续」返回。[会员页](../../../CuePhys/Features/Profile/Views/SubscriptionView.swift#L304)在标题下说明适用年龄。未改购买、恢复、定价、账号、合并、同步或保存逻辑。

## 为什么用例通过后还要看原图

1. 早期[英文游客页](../../../output/i18n-20261213/wave14/review-zdal/language-profile-age-en.png)同时出现不能登录的提示和邀请登录的按钮。[旧版对照](../../../output/i18n-20261213/wave64/498D/old-flow.log)能重现矛盾。
2. [ZDHN](../../../output/i18n-20261213/wave14/review-zdhn/index.html)在 iPhone SE 第三代模拟器、iOS 17.0 上通过 1 项状态测试和 4 项界面测试，零跳过。三语覆盖当前限制、旧记录、已登录恢复及旧月度会员。核对 [281 个文件](../../../output/i18n-20261213/wave64/498D/zdhn-review.log)、[同一安装包](../../../output/i18n-20261213/wave64/498D/same-build.json)与[帮助和入口文字](../../../output/i18n-20261213/wave64/498D/flow.log)。英文会员页仍有「under 14」在首屏被遮挡。
3. [原控件位置](../../../output/i18n-20261213/wave64/500D/old-flow.log)中，提示占 544.5–596.5 pt，按钮从 599 pt 开始，底栏背景已经盖住末行。只对比按钮边缘会漏检。弹窗后面的个人页还提供相同文字。[测试](../../../CuePhysUITests/TrainingUtilitiesUITests.swift#L550)和[独立检查](check_help_clearance.py)都要限定到当前滚动区，要求整段说明位于价格卡之前，并核对截图。

## 同机型复验

[ZDHO](../../../output/i18n-20261213/wave14/review-zdho/index.html) 在同机型和系统重跑上述受限游客路径，三语分别进入帮助、数据管理、我的、限制说明、会员和恢复说明。[1 项 UI 测试通过，零跳过](../../../output/i18n-20261213/wave64/500D/zdho-review.log)，18 张原图、21 份文字附件。已核对[安装包](../../../output/i18n-20261213/wave64/500D/same-build.json)、[三个说明框位置](../../../output/i18n-20261213/wave64/500D/flow.log)和[修订前后原图](../../../output/i18n-20261213/wave64/488D/pages.html#age)。

| 375 pt 宽，默认字号 | 说明占用纵向范围 | 价格卡上缘 | 底部按钮上缘 |
|---|---|---|---|
| 简中 | 298–336 pt | 410 pt | 599 pt |
| 繁中 | 298–336 pt | 410 pt | 599 pt |
| 英文 | 298–356 pt | 430 pt | 599 pt |

两次快照比对 5,161 个文件，[差异限于会员页和 UI 测试](../../../output/i18n-20261213/wave64/500D/changes.txt)。[五个有关的 App 源文件及资源](../../../output/i18n-20261213/wave64/500D/profile-source.log)和复验版相同。复验排队后又[缩小了两处 XCTest 的查找范围](../../../output/i18n-20261213/wave64/500D/scope.diff)，该测试源码已[类型检查](../../../output/i18n-20261213/wave64/500D/typecheck-result.log)，未用它重建。以上数字取自已回传的前台弹窗，独立核对时排除了背景页同名文字。说明页与恢复说明实际打开，购买入口只核标签，未发起交易。

## 当前证据与未验项

- [351 项离线检查通过](../../../output/i18n-20261213/wave64/502D/offline.log)。[555 份文件中的 754 处调用](../../../output/i18n-20261213/wave64/500D/display.log)与登记一致。增加 4 个界面键，英繁各 4,175 个。语言读取器的 [Debug 和 Release 检查](../../../output/i18n-20261213/wave64/498D/light.log)通过。本轮未重建完整 Release，[本机容量](../../../output/i18n-20261213/wave64/500D/release-space2.log)不够保留 3.3 GB 的构建预算。上一次[完整 Release 检查](WAVE492.md)仅覆盖当时输入。
- [跨批索引](../../../output/i18n-20261213/evidence.html)共 1,059 条、486 组，484 组最近通过。按用例、机型和系统分组。[待核两项](../../../output/i18n-20261213/wave64/468D/status.log)是 iPhone 17 Pro / 26.2 的游客旧记录和账号恢复帮助。两个设备名额均有保留用途。其余机型的成功记录独立展示。[62 张原图和 21 组锚点](../../../output/i18n-20261213/wave64/488D/pages.log)已检查四种浏览宽度。
- 已核验 [ZDFQ](../../../output/i18n-20261213/wave64/500D/zdfq-verified.log) 和 [ZDGM](../../../output/i18n-20261213/wave64/500D/zdgm-verified.log) 对应失败在同机型通过复测，保留本地输入、两端原始测试包、远端失败设备现场七天。队列按既有授权归还受管构建、执行用源码和无人引用的远端快照副本。[回收后验收清单一致](../../../output/i18n-20261213/wave64/500D/receipt-check.log)。
- [本人操作与产品决定](HUMAN-ACCEPTANCE.md)单列。术语由模型自审，无外部试读安排。旧版升级、实际授权、系统实听、服务与商店相关操作未计入通过项。
