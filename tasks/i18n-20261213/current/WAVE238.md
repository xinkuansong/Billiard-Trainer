# 238D · 会员方案超时与重试

2026-12-16 · E2、G5 · [多语言 UI 验收规范](../UI-ACCEPTANCE.md) · [原有目录重试](WAVE208.md) · [人工验收](HUMAN-ACCEPTANCE.md)

## 原问题与复现

FL-014 原修复设置了 8 秒超时。若请求迟迟不响应取消，任务组仍要等子任务退出，用户在第 8 秒后仍只能看到加载提示。旧版在 iPhone 17 Pro 模拟器、iOS 26.2 上的[初始状态](../../../output/i18n-20261213/wave14/review-zdbt/language-membership-catalog-stall-waiting-en.png)与[超过等待窗口后](../../../output/i18n-20261213/wave14/review-zdbt/language-membership-catalog-stall-stuck-en.png)一致。底部按钮禁用，找不到重新加载入口。[原始失败](../../../output/i18n-20261213/wave14/review-zdbt/summary.json)保留，未计为通过。

[测试服务](MembershipCatalogFixture.swift)只在模拟器副本内第一次查询时制造 22 秒停顿、立即抛错或返回空列表。重试使用本地 StoreKit 商品。[界面测试](MembershipCatalogUITests.swift)走会员页原生按钮。前后两份 4,982 文件清单只有 SubscriptionManager.swift 不同，参见[源文件对照](../../../output/i18n-20261213/wave64/238D/sources-pre.log)。

## 修复范围

[SubscriptionManager](../../../CuePhys/Data/Services/SubscriptionManager.swift) 让每次查询独立接收商品结果或 8 秒超时，先到者决定本次结果。离开时取消等待，迟到响应无法写入下一次重试。原服务、商品 ID、价格来源、购买、恢复和权益判断不变。底层如果不响应取消，任务仍可能运行到它自行结束。

[原方法](../../../output/i18n-20261213/wave64/238D/before.log)和[新方法](../../../output/i18n-20261213/wave64/238D/after.log)用相同延迟服务在第 9 秒采样。旧方法仍在加载，新方法已报告超时并可重新加载，迟到结果返回后仍保留新商品。这是独立方法测试，时钟采样与模拟器按钮等待分开记录。

[Release 校验](../../../output/local-test-runs/58e9f4e380784143970c151568854f4b/evidence/catalog-proof.json)核对服务源码与五个测试标记未进入应用。[受管目录回执](../../../output/local-test-runs/58e9f4e380784143970c151568854f4b/run.json)保留构建证据。[商品配置](../../../output/i18n-20261213/wave64/238D/catalog.json)保留旧月订阅、年订阅的识别，新购仅终身。真实商店、实际扣款、系统订阅管理和跨设备恢复均未操作。

## 小屏 · iOS 17.0

iPhone SE 第三代，快照 22151d1ad4。[3 项通过](../../../output/i18n-20261213/wave14/review-zdbv/summary.json)，三语各 7 张[原图和控件树](../../../output/i18n-20261213/wave14/review-zdbv/index.html)。重试前没有选中商品。超时和空列表用简中、英文底部按钮与繁中行内按钮，立即抛错用三语行内按钮。重试后只见已选中的终身方案，本地 StoreKit 的 ¥198.00 在方案和底栏一致，交易列表为空。

| 操作 | 简中 | 繁中 | 英文 |
|---|---|---|---|
| 初次加载超时 | [重新加载](../../../output/i18n-20261213/wave14/review-zdbv/language-membership-catalog-stall-retry-zh-Hans.png) | [重新載入](../../../output/i18n-20261213/wave14/review-zdbv/language-membership-catalog-stall-retry-zh-Hant.png) | [Reload](../../../output/i18n-20261213/wave14/review-zdbv/language-membership-catalog-stall-retry-en.png) |
| 恢复后 | [终身会员](../../../output/i18n-20261213/wave14/review-zdbv/language-membership-catalog-stall-offer-zh-Hans.png) | [終身會員](../../../output/i18n-20261213/wave14/review-zdbv/language-membership-catalog-stall-offer-zh-Hant.png) | [Lifetime membership](../../../output/i18n-20261213/wave14/review-zdbv/language-membership-catalog-stall-offer-en.png) |

[逐图测量](../../../output/i18n-20261213/wave64/238D/geometry-zdbv.tsv)显示，提示和重试按钮间距 8 pt，方案或重试按钮距底栏按钮至少 86.5 pt。底部按钮在加载及重试状态禁用与可用的区别由原生属性确认。空列表只在该测试副本选择设备文案分支，尚未实测真实商店的网络响应。

## 证据与临时设备

常规屏首轮修复包 [ZDBU](../../../output/i18n-20261213/wave14/remote-zdbu/evidence/lifecycle.log)编译通过，但受管设备达到单机型上限，执行 0 项。已核验旧版失败现场的 1,386 项外置证据，并为唯一的旧版临时设备备份持久数据。备份在 Mac mini 的 `~/simulator-work/audit/cue-lang-wave14-1215zdbt/app-data/`，仅含应用持久文件及容器元数据，不含系统和可执行包。[清单](../../../output/i18n-20261213/wave64/238D/fleet-plan.json) · [精确退役回执](../../../output/i18n-20261213/wave64/238D/fleet-retire.log) · [前后核对](../../../output/i18n-20261213/wave64/238D/fleet-final.log)。当时 5 台减至 4 台，3 台受保护设备和另一个小屏诊断现场保留。同快照和同选择器另排 ZDBY。

## 常规屏 · iOS 26.2 本地商品

ZDBW 的 [8 项结果](../../../output/i18n-20261213/wave14/review-zdbw/summary.json)均通过。使用模拟器本地商品和 StoreKitTest 的错误注入，App 代码没有前述测试服务。5 项模型验证覆盖超时、取消、仅终身新购、恢复重试与切号。3 项界面验证覆盖三语行内重试、底部重试和默认商品页的恢复空记录。

[21 张原图及控件树](../../../output/i18n-20261213/wave14/review-zdbw/index.html)中，[12 张错误与重试](../../../output/i18n-20261213/wave64/238D/offer-zdbw.tsv)核对提示、商品、价格和按钮位置，另外 9 张核对初始选项、每日清台权益与空恢复提示。英文最大辅助字号下，[底部重试前](../../../output/i18n-20261213/wave14/review-zdbw/language-membership-failed-footer-en.png)两个入口相隔 38.3 pt。[恢复后](../../../output/i18n-20261213/wave14/review-zdbw/language-membership-reloaded-footer-en.png)屏幕上按钮分两行显示操作和价格，购买频次在商品卡中可见。控件树中的完整按钮标签另含 once。截图是滚动后的商品位置，未核真机朗读。

## 同一设备型号复验

ZDBY 与 ZDBU 的快照、用例和设备规格相同。原版 ZDBT 到修复版 ZDBY 仅更换商品加载管理器。iPhone 17 Pro、iOS 26.2，[两项测试均通过](../../../output/i18n-20261213/wave14/review-zdby/summary.json)。三语分别核对超时和抛错，[15 张原图](../../../output/i18n-20261213/wave14/review-zdby/index.html)均有对应控件树。[重试或方案距底部按钮至少 218 pt](../../../output/i18n-20261213/wave64/238D/geometry-zdby.tsv)。以英文为例，[超时后显示重试](../../../output/i18n-20261213/wave14/review-zdby/language-membership-catalog-stall-retry-en.png)，[重试后可选终身方案](../../../output/i18n-20261213/wave14/review-zdby/language-membership-catalog-stall-offer-en.png)。未发起购买。

[按选择器与系统核对](../../../output/i18n-20261213/wave64/238D/events.tsv)累计 14 次执行，13 次通过、1 次旧版失败。按相同系统和方法保留最新一次，13 组均通过。ZDBU 未启动测试，独立留档。另见[取消重试](WAVE242.md)。
