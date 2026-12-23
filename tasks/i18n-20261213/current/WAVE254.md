# 254D · 管理订阅与商品重试复验

2026-12-16 · E2、G5 · iPhone 17 Pro 模拟器，iOS 26.2 · ZDCG · 1ac17cb5ab · [4 项通过](../../../output/i18n-20261213/wave14/review-zdcg/summary.json) · [30 组原图及控件树](../../../output/i18n-20261213/wave14/review-zdcg/index.html)

[6 组前后对照，68 张原图](../../../output/i18n-20261213/wave14/review-240.html)涵盖超时、空列表、重试、本地恢复、存量订阅和升级入口。浏览页在 [320、375、820 和 1200 像素宽](../../../output/i18n-20261213/wave64/240D/gallery-check.log)核过原图、链接与锚点。网页只陈列 XCTest 原图，手机布局以模拟器实测为准。

| 管理按钮 | 简中 | 繁中 | 英语 |
|---|---|---|---|
| 月订阅 | [354 × 44](../../../output/i18n-20261213/wave14/review-zdcg/language-membership-monthly-status-zh-Hans.png) | [354 × 44](../../../output/i18n-20261213/wave14/review-zdcg/language-membership-monthly-status-zh-Hant.png) | [354 × 44](../../../output/i18n-20261213/wave14/review-zdcg/language-membership-monthly-status-en.png) |
| 年订阅 | [354 × 44](../../../output/i18n-20261213/wave14/review-zdcg/language-membership-yearly-status-zh-Hans.png) | [354 × 44](../../../output/i18n-20261213/wave14/review-zdcg/language-membership-yearly-status-zh-Hant.png) | [354 × 44](../../../output/i18n-20261213/wave14/review-zdcg/language-membership-yearly-status-en.png) |

- [修复前](../../../output/i18n-20261213/wave64/254D/target-before.log)和[修复后](../../../output/i18n-20261213/wave64/254D/target-after.log)从原控件树读出十进制坐标，逐项核实 42 pt 到 44 pt。二进制浮点再次相减曾引起误判，离线复核直接使用十进制运算。运行中保留[坐标精度对照](WAVE248.md)。按钮启用且可命中，未压住升级操作。
- [个人页、订阅页与升级页](../../../output/i18n-20261213/wave64/254D/status-zdcg.tsv)共 18 张。每种订阅的三个语言使用同一笔模拟交易。美国地区的英文月订阅与英国地区的英文年订阅采用相应日期顺序，简中、繁中保持年月日顺序。核对升级方案选中、价格和底部按钮，关闭后返回原账户。没有发起真实升级。
- [底部与行内重试](../../../output/i18n-20261213/wave64/254D/offer-zdcg.tsv)共 12 张。恢复时商品、价格和按钮一致，最小间距 38.3 pt。仅本地 StoreKit 测试，测试金额不能作为实际在售价格。真实收据、跨设备恢复、外部管理页仍在[人工清单](HUMAN-ACCEPTANCE.md)。
