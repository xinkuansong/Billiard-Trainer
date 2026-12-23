# 三语小屏复验

2026-12-18 · [引导底图](WAVE506.md) · [角度统计](WAVE508.md) · [原生页面](../../../output/i18n-20261213/wave64/488D/pages.html) · [本人操作与产品决定](HUMAN-ACCEPTANCE.md)

[后续复验](WAVE514.md)已完成受限游客和统计页小屏核对。

## 同一张图上看什么

iPhone 13 mini、iOS 17.0 模拟器，保留系统状态条和上下留边。先核对首图的左上角袋、进球线和 30°，再把英繁图注滚到底，检查末行能否读完。旁白和触感仍按真机项目另验。

[对照版 ZDHP](../../../output/i18n-20261213/wave14/review-zdhp/index.html)的引导操作通过。24 张原图与 24 份[控件树](../../../output/i18n-20261213/wave64/504D/labels.log)均在。图注和返回正确仍会漏掉遮挡。用真实图片的位置换算到屏幕像素，计算袋口衬边区域的暖色占比、进球线路径两侧的台呢绿色占比，同时数出角度区域的浅色像素。[旧图检测](../../../output/i18n-20261213/wave64/504D/geometry.log)中简中两项占比分别为 70.9% 和 98.4%，英繁两项均为零。比例用于复现这张特定底图的遮挡，不代表全图的可见百分比。

## 帮助页的坐标

[首次失败](../../../output/i18n-20261213/wave64/504D/failure.log)出现在帮助页展开最后一个问题后。断言把回答底边 669.375 与应用报告的 568 比较。同台模拟器的引导控件树显示主窗口纵向范围是 70.5 至 709.5。失败时尚未附上本页截图，因此原记录只判失败，不追认为显示正确。该批 1 项通过、1 项失败。[前后包摘要](../../../output/i18n-20261213/wave64/504D/failed-run.json)一致。

[测试改动](../../../CuePhysUITests/TrainingUtilitiesUITests.swift#L471)按实际主窗口校验整段回答和整个跳转按钮。按钮仅露出一部分时先向上滑，把截图与树放到几何断言前，继续检查导航栏、正文和按钮互不遮挡。[四项专项测试](../../../output/i18n-20261213/wave64/510D/offset.log)包含刚好贴边和越界半点的反例。未更改产品的滚动或登录行为。

## 版本与覆盖

- [三次候选校验](../../../output/i18n-20261213/wave64/510D/inputs.log)逐一核对 5,161 个构建输入。ZDHP 至 ZDHQ 只差[五个文件](../../../output/i18n-20261213/wave64/510D/baseline.log)。ZDHR 相对 ZDHQ 只改变帮助页测试代码。提交时点之后的[并行开发差异](../../../output/i18n-20261213/wave64/510D/zdhq.tsv)不计入本次覆盖。
- 在补充主窗口反例之前，[离线测试 355 项通过](../../../output/local-test-runs/cbe2bf655bad4d1e948409ff9aead5b1/evidence/offline.log)，含精讲图导出组。[Swift UI 测试类型检查](../../../output/local-test-runs/cbe2bf655bad4d1e948409ff9aead5b1/evidence/command.log)通过。新增反例结果单列。
- [上一份简中 Release](../../../output/i18n-20261213/wave64/492D/paired.log)与本批[差异明细](../../../output/i18n-20261213/wave64/510D/release-delta.tsv)有 85 个 PNG、8 个 Swift 和 1 个 JSON。项目配置、实时活动扩展源码和原始精讲底图未变。此对照不替代新构建。

## 引导图和统计结果

[修订版 ZDHQ](../../../output/i18n-20261213/wave14/review-zdhq/index.html)同一构建完成五项测试，零失败、零跳过。核对[安装前后摘要](../../../output/i18n-20261213/wave64/506D/same-build.json)、[39 张截图与 39 份文字附件](../../../output/i18n-20261213/wave64/506D/zdhq-review.log)，另查视觉效果。

- [首图前后](../../../output/i18n-20261213/wave64/488D/pages.html#aim-old)中，调整后左上袋口露出，进球线和 30° 均可见。英繁的两项[测量值](../../../output/i18n-20261213/wave64/506D/geometry.log)分别回到 72.4% 和 96.8%。简中保持 70.9% 和 98.4%。[两种长图注](../../../output/i18n-20261213/wave64/488D/pages.html#aim-caption)上滑后均能读到最后一行。[引导和图注控件树](../../../output/i18n-20261213/wave64/506D/labels.log)24 份通过。
- 闰年跨月边界用例通过。三语的时段按钮均切换成功，但[截图](../../../output/i18n-20261213/wave64/488D/pages.html#period-old)中英文 Stats 单独折出最后一个字母，点选后时段按钮被顶部栏盖住。[原检查](../../../output/i18n-20261213/wave64/508D/periods.log)只核对窗口，漏掉固定栏。[改进后的检查](../../../output/i18n-20261213/wave64/514D/before.log)拒绝旧图。保留原生用例通过记录，暂缓这三项的视觉通过判定。
