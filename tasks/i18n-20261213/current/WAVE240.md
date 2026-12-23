# 240D · 存量订阅与升级入口

2026-12-16 · E2 · iPhone 17 Pro 模拟器 · iOS 26.2 · [4 项原始结果](../../../output/i18n-20261213/wave14/review-zdbx/summary.json) · [18 张原图](../../../output/i18n-20261213/wave14/review-zdbx/index.html)

**功能通过，点击高度未达标。** 两项日期和权益模型测试、两项界面测试通过。独立复核在月、年两种订阅的三语状态页都量到管理按钮为 354 × 42 pt，低于[自绘操作 44 pt 要求](../UI-ACCEPTANCE.md)。[6 处尺寸失败](../../../output/i18n-20261213/wave64/240D/target-before.log)单独留档。

## 从个人页实点进入

测试为同一个模拟账号在本地 StoreKit 分别创建一笔现有月订阅或年订阅。每种订阅启动三次，按该笔交易的到期时刻、设备时区及地区独立计算日期。核对个人页会员行、状态页类型和日期，打开升级页，核对终身方案选中、显示价和底部操作，关闭后逐级返回。每次检查只剩原交易。未经授权的外部管理入口没有点击。

| 订阅 | 英文 | 简中 | 繁中 |
|---|---|---|---|
| 月订阅 | [美国 · Valid until Jan 16, 2027](../../../output/i18n-20261213/wave14/review-zdbx/language-membership-monthly-status-en.png) | [有效至 2027年1月16日](../../../output/i18n-20261213/wave14/review-zdbx/language-membership-monthly-status-zh-Hans.png) | [有效至 2027年1月16日](../../../output/i18n-20261213/wave14/review-zdbx/language-membership-monthly-status-zh-Hant.png) |
| 年订阅 | [英国 · Valid until 16 Dec 2027](../../../output/i18n-20261213/wave14/review-zdbx/language-membership-yearly-status-en.png) | [有效至 2027年12月16日](../../../output/i18n-20261213/wave14/review-zdbx/language-membership-yearly-status-zh-Hans.png) | [有效至 2027年12月16日](../../../output/i18n-20261213/wave14/review-zdbx/language-membership-yearly-status-zh-Hant.png) |

[按控件树、交易时间和地区核对](../../../output/i18n-20261213/wave64/240D/status-zdbx.tsv)。金额来自测试商品，语言偏好与测试商店币种互相独立。这里只验证当前 com.youbilliards.cuephys 标识下的存量产品。旧 com.xinkuan.qiuji 标识仍是模型映射证据。真实收据、跨设备恢复、实际升级和扣款均未操作。
