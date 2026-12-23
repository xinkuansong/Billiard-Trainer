# 250D · 第一杆接受了 2/1

2026-12-16 · G2、T1 · iPhone 17 Pro 模拟器 · iOS 26.2 · ZDCD · 5585c61f95

在[第一次未命中末位](WAVE244.md)的同一份旧版应用上，只改界面测试触点和现场采集。进入初级第三阶段第一课，暂停并录入第一杆。在总球输入框右侧先取得焦点，再将光标置于末尾，删除一位。下表来自[原生截图和控件树](../../../output/i18n-20261213/wave14/review-zdcd/index.html)。

| 操作 | 应用状态 |
|---|---|
| [进球数输入 2](../../../output/i18n-20261213/wave14/review-zdcd/lesson-totalStart-zh-Hans.png) | 第一杆 2/15 |
| [总球数删除末位](../../../output/i18n-20261213/wave14/review-zdcd/lesson-totalDraft-zh-Hans.png) | 第一杆 2/1，键盘焦点在总球数，动作合计从 2/105 变成 2/91 |
| [按完成](../../../output/i18n-20261213/wave14/review-zdcd/lesson-totalConfirm-zh-Hans.png) | [第一杆已选中，成绩 2/1，进度第 2/7 杆](../../../output/i18n-20261213/wave14/review-zdcd/lesson-totalConfirm-zh-Hans-tree.txt)，弹出组间休息 |

**缺陷复现。** [采集用例](../../../output/i18n-20261213/wave14/review-zdcd/summary.json)完成，只证明到达了出错状态。[独立核验](../../../output/i18n-20261213/wave64/250D/verify-zdcd.log)检查图片、对应控件树的摘要以及三个状态。未尝试写入个人历史。两轮旧版采集均排除在验收通过数之外。修复采用[临时草稿](WAVE244.md)和[总览错误定位](WAVE246.md)。
