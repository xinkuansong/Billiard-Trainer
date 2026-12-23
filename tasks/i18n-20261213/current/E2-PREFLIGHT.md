# E2 会员与恢复购买 · 实施前核对

本页保留实施前状态。两页和交易提示已在[第十三轮](WAVE13.md)接入。后续验收以该轮的实际测试和保留项为准。

2026-12-14 · [方案](../PLAN-v1.md) · [个人菜单与权益摘要](WAVE12.md) · [跨地区原账号恢复](E1-LOGIN.md)

只读工作区与本地商品配置。没有进入 App Store Connect、发起实际购买或改变商品。以下测试名用于后续选取用例，不计为本轮执行结果。

## 两页共用的目录

[购买页](../../../CuePhys/Features/Profile/Views/SubscriptionView.swift#L19)和[已开通页](../../../CuePhys/Features/Profile/Views/SubscriptionStatusView.swift#L170)均使用 ProBenefitsSections。实际代码为 7 组、13 项。旧设计记录的 12 项不能作为本次对账分母。按页面现有顺序保留，标题、说明、分组介绍、免费额度插值和读屏文案分别审。组名和组内标题要分开取键，特别是 position 同时出现在两层。

| 组 | 项目 ID，按当前顺序 |
|---|---|
| 训练 | daily、plans |
| 动作库 | drills |
| 练习 · 准度 | aiming |
| 练习 · 控球 | atlases |
| 练习 · 走位 | position、positionPractice、snake、photo |
| 练习 · 进阶 | bank、advancedPractice |
| 记录 | history、statistics |

[只读检查](check_membership.py)核对两个页面共用目录、恢复入口、卡片和购买按钮两处 displayPrice、商品 ID 对应关系和本地配置。[结果和五个输入摘要](../../../output/i18n-20261213/wave12/membership.json)。这项检查依赖现有源码结构。结构调整后重新看实际调用，不能单凭字符串命中判定可买或验收通过。

## 必须区分的路径

| 场景 | 当前证据与待验 |
|---|---|
| 新购与旧权益 | [加载和购买](../../../CuePhys/Data/Services/StoreKitService.swift#L59)仅开放 lifetime，新购为非消耗型。monthly、yearly 以及三款旧 ID 仍需识别。选择语言不改变商品、价格、币种和归属。不能把“终身”套到旧订阅上。 |
| 本地商品 | [Products.storekit](../../../CuePhys/Resources/Products.storekit)的三款商品各只有 zh_CN 本地文案。系统购买页和 App 内语言分别验。不能据此推断线上配置。先测原配置回退，再用隔离测试配置审其他语言，不改线上。 |
| 月年到期 | 个人菜单已传入当前语言。[状态页 expiryLabel](../../../CuePhys/Features/Profile/Views/SubscriptionStatusView.swift#L184)仍用简中默认属性。两入口需一起核对时区、地区、宽限期、撤销、历史账号和待确认。 |
| 购买与取消 | [交易结果](../../../CuePhys/Data/Services/SubscriptionManager.swift#L388)分已开通、取消、等待批准、已付待确认、账号变化、失败、忙碌。避免把等待写成已开通，也不要诱导重复支付。取消和忙碌保持原行为。 |
| 错误与切换 | 购买异常仍把 error.localizedDescription 写入 errorMessage，[页面](../../../CuePhys/Features/Profile/Views/SubscriptionView.swift#L489)和[恢复入口](../../../CuePhys/Features/Profile/Views/SubscriptionStatusView.swift#L192)读取缓存文案。下一批按操作与结果在展示时生成语言，不用提示文字比较业务状态。区分账号不符、无法确认归属、未登录、没有记录、加载与网络异常。 |
| 购买前登录 | 保留商品选择、取消登录、切换账号和游客回退。分列本地 StoreKit 交易、真实授权、跨设备原账号恢复。 |

后续复用 [V53ProfilePreferencesTests](../../../CuePhysTests/V53ProfilePreferencesTests.swift) 的新购范围、本地订阅、取消、批准、撤销与换号测试，以及 [OnboardingProUITests](../../../CuePhysUITests/OnboardingProUITests.swift) 的购买、已开通权益、辅助字号和入口验证。地区审核以界面含义和实际商品类型为准。价格保留系统返回的完整字符串，避免拆开货币符号与数值。
