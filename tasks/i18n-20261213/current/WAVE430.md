# 动作库搜索无结果时，按钮会清除什么

2026-12-17 · D2、G5 · [改前页面](../../../output/i18n-20261213/wave14/review-zdgf/index.html) · [审核范围](../UI-ACCEPTANCE.md) · [同一入口的地区搜索](WAVE420.md)

## 从正式入口复现

从训练首页经底部动作库进入，选择入门，搜索 77777，收起键盘。三语的空态按钮均提示浏览全部动作。点下方文字按钮后，关键词消失，入门仍选中。左侧「全部」只代表分类，不代表全部等级。改前在第二代 iPhone SE 模拟器 iOS 17.0，375 × 667 pt 竖屏，浅色、默认字号、独立内存库和模拟非会员。[原始测试](../../../output/i18n-20261213/wave14/review-zdgf/summary.json)成功执行一个三语流程，证明筛选状态保留。按钮用词错误由[截图与控件树](../../../output/i18n-20261213/wave64/430D/before-frames.log)确认。没有真实登录或写入用户数据。

| 页面状态 | 按钮 | 操作后预期 |
|---|---|---|
| 搜索无结果，仍有限定等级、分类、球种或课型 | 清除搜索 / 清除搜尋 / Clear search | 清空关键词，原筛选保持 |
| 搜索无结果，无其他限定 | 浏览全部动作 / 瀏覽全部動作 / Browse all drills | 清空关键词，恢复全库 |
| 没有关键词，筛选无结果 | 清除筛选 / 清除篩選 / Clear filters | 清除四类条件 |

[动作库](../../../CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L418)复用菜单的球种及课型计数，另看等级和分类。只改变用户看到和辅助技术读到的动作名。按钮、图标、搜索栏、清空操作、筛选监听和分类侧栏不变。保留两类恢复操作，避免丢掉已经选好的条件。练习首页的同类入口会同时清空主题及搜索，沿用原来浏览全部的文案。

## 验收安排

- [两次冻结版本差异](../../../output/i18n-20261213/wave64/430D/pair.log)共 4,998 项输入，变更动作库、原生单测、界面测试和 FL-410 测试说明。未动动作内容、训练量及三语字典。普通列表页仅有卡片缩略图，无球桌投影或交互变化。
- [组合筛选测试](../../../CuePhysTests/DrillListViewModelTests.swift#L249)从「总数不小于零」改成核对具体 ID。搜索「直线」限中式八球 6 个，换九球 3 个，叠加基础、入门、应用课只剩 c009。输入无匹配项为空，再清空只恢复 c009、c010。
- [界面用例](../../../CuePhysUITests/P3_DrillLibraryUITests.swift#L255)核对有无等级限制的搜索。限定空态按钮所在区域，分别读图标和文字按钮，点文字按钮并检查原筛选与搜索框。最大辅助字号另跑三语筛选清空，记录菜单末项、恢复与练习主题切换。

## 结果与限制

[修改前后原图](../../../output/i18n-20261213/wave64/430D/comparison.html) · [修改后 39 组截图及树](../../../output/i18n-20261213/wave14/review-zdgg/index.html) · [UI 审查](../../ui-reviews/UR-20261217-i18n-library-search.md)

- ZDGF c8621ace0f02 的 1 项原测试核对筛选保留，未验证文字准确性。ZDGG eb2b3d2defb5 [9/9 通过，0 跳过](../../../output/i18n-20261213/wave14/review-zdgg/summary.json)，5 项单测、三语搜索恢复 1 项、三语最大辅助字号菜单 3 项。无匹配且有限定时图标和按钮均改为清除搜索。点击后搜索框恢复占位、等级仍选中。[18 组前后数据](../../../output/i18n-20261213/wave64/430D/comparison.json)逐组核对。未接入课程仍显示原名。
- [Release 实包](../../../output/local-test-runs/b1ca229723294ecc9da78f77ac1439ba/evidence/language.json)主 App 与扩展仅简中，704 张精讲图，74 张缩略图，0 份试点文件。[同版核对](../../../output/i18n-20261213/wave64/430D/paired.log)4,998 项输入、1,013 份 Swift 与远端快照一致。[Debug](../../../output/i18n-20261213/wave14/bundle-zdgg.json)仍保持试点范围。
- [56 批记录](../../../output/i18n-20261213/wave64/430D/current/matrix.tsv)及[跨批索引](../../../output/i18n-20261213/evidence.html)收录 989 条界面结果，其中 175 条历史失败保留。[两条旧诊断单列](../../../output/i18n-20261213/wave64/430D/off-index.tsv)。[445 组最近 443 组通过](../../../output/i18n-20261213/wave64/430D/status.log)。四种浏览器宽度核对 [752 个链接及筛选](../../../output/i18n-20261213/wave64/430D/browser.log)。第三代 SE 的两球练习仍需同型号复测。
- 已核验[前 89 文件](../../../output/i18n-20261213/wave64/430D/zdgf-review.log)和[后 241 文件](../../../output/i18n-20261213/wave64/430D/zdgg-review.log)。两台临时设备均由受管流程释放。已归还[前](../../../output/i18n-20261213/wave14/complete-zdgf.log)、[后](../../../output/i18n-20261213/wave14/complete-zdgg.log)远端工作目录及两份本地中转副本，保留冻结源码、xcresult 和截图。本地 Release 构建目录[已自动回收](../../../output/i18n-20261213/wave64/430D/release.log)。其余现场未动。
