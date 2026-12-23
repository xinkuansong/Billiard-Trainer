# 248D · 订阅管理入口的点击范围

2026-12-16 · E2、G5 · [调整前 6 处 42 pt](WAVE240.md)

[订阅状态页](../../../CuePhys/Features/Profile/Views/SubscriptionStatusView.swift)为原有管理按钮补上 44 pt 最小高度和整行矩形点击区域。文字可按内容纵向增长。增加稳定标识 subscription.manage。在原有月订阅、年订阅用例中核对显示语言、实际可点击属性、宽高和上下操作互不遮挡。外部订阅网址和处理逻辑未变，测试不点击该外跳按钮。

[Release 核对](../../../output/local-test-runs/c6224cf49f81461bba1586a36ae3e386/evidence/score-input.json)记录 5 个应用文件与 ZDCC 对应摘要。[隔离核查](../../../output/local-test-runs/c6224cf49f81461bba1586a36ae3e386/evidence/catalog-proof.json)核对未带入商品故障参数。

### 直接比较坐标的失败

ZDCC · iOS 26.2 · iPhone 17 Pro。2 项模型通过，2 项页面失败。月、年订阅的英文页均在首次比较高度时中止。[控件树](../../../output/i18n-20261213/wave14/review-zdcc/language-membership-monthly-status-en-tree.txt)记录 354 × 44 pt，[XCTest 结果](../../../output/i18n-20261213/wave14/review-zdcc/summary.json)中的坐标相减得到 43.99999999999994。仅这两张状态页与两张个人页可查，繁中和简中没有执行。本轮测试设备的应用数据与原始包均另存，见[清单](../../../output/i18n-20261213/wave64/252D/audit-zdcc/fleet-plan.json)和[退役前后](../../../output/i18n-20261213/wave64/252D/audit-zdcc/fleet-final.log)。

沿用商品重试的控件断言，在宽高比较时允许相应两条边中较大坐标的一个最小浮点间隔。保留 44 pt 下限，[低一物理像素和原来的 42 pt 都不能通过](../../../output/i18n-20261213/wave64/254D/measure.log)。候选和复验包的应用源码完全相同。
