# 编排弹层按实际宽度选择标题

2026-12-17 · T2、G5 · FL-396 · [第一次验收](WAVE342.md) · [第二次验收](WAVE346.md) · [人工验收](HUMAN-ACCEPTANCE.md)

[计划详情](../../../CuePhys/Features/Training/Views/PlanDetailView.swift)的英文编排弹层在辅助字号下用 ViewThatFits 依次尝试单行全称和[训练首页](../../../CuePhys/Features/Training/Views/TrainingHomeView.swift)已有的短标题 Add to today。系统按实际宽度选择。辅助功能名称保留 Add to today’s schedule。常规字号和简中、繁中文案不变。保留选择、取消和加入今日安排的原有行为。

在两台模拟器上，原按钮高度从 52 pt 增至 141.5 pt 时仍截断。系统估高也未检出，因而改用[同机同字号的单行按钮作对照](../../../CuePhysUITests/CueLanguageUITests.swift)。[图像检查](../../../output/i18n-20261213/wave64/348D/check-lines.cjs)验这两个窗口宽度下的可见行数。实际文案与省略号另看原图。

[两台设备输入](../../../output/i18n-20261213/wave64/348D/paired.log)均为同一份 4,983 项的源码快照，关联[本地模拟器 Release](../../../output/local-test-runs/78b8997de7b3476ab58dca6764d9a6a7/evidence/language.json)的 1,006 个 Swift 文件中，远端仅保留 FreePlayView 的既有编译适配。未签名 Release 构建通过，主包与锁屏扩展保持简中，试点文件 0，精讲底图 704，缩略图 74。

[小屏反例](../../../output/i18n-20261213/wave64/348D/before-phone.log)与[平板反例](../../../output/i18n-20261213/wave64/348D/before-ipad.log)使用第二次复验的截图。两张均实际触发单行检查失败。

## 小屏手机

iPhone SE 第三代，iOS 17.0，375 × 667 pt。三语深色最大辅助字号[操作 3/3](../../../output/i18n-20261213/wave14/review-zdes/tests.json)，零跳过。[原始结果](../../../output/i18n-20261213/wave14/remote-zdes/evidence/tests.xcresult) · [15 张原图](../../../output/i18n-20261213/wave14/review-zdes/index.html) · [位置与末行](../../../output/i18n-20261213/wave64/348D/zdes-geometry.log) · [15 处读数](../../../output/i18n-20261213/wave64/348D/zdes-readings.log)

[英文弹层](../../../output/i18n-20261213/wave14/review-zdes/lesson-planAX-en-arrange.png)实际显示 Add to today，无省略号。[控件树](../../../output/i18n-20261213/wave14/review-zdes/lesson-planAX-en-arrange-tree.txt)仍为全称。[单行检查](../../../output/i18n-20261213/wave64/348D/after-phone.log)通过。按钮 79.5 pt，高度减少 62 pt，两侧字形各留 22 pt。简中、繁中均显示「加入今日安排」。三语末课 8 × 12 距详情主按钮 56 pt，未被遮盖。

## 平板与合并结果

iPad A16，26.2，820 × 1180 pt，详情在横竖屏之间往返，复原竖屏后核对末课并打开编排。最大辅助字号深色三语[操作 3/3](../../../output/i18n-20261213/wave14/review-zdet/tests.json)，零跳过。[原始结果](../../../output/i18n-20261213/wave14/remote-zdet/evidence/tests.xcresult) · [24 张原图](../../../output/i18n-20261213/wave14/review-zdet/index.html) · [位置与末行](../../../output/i18n-20261213/wave64/348D/zdet-geometry.log) · [30 处读数](../../../output/i18n-20261213/wave64/348D/zdet-readings.log)

[英文编排](../../../output/i18n-20261213/wave14/review-zdet/lesson-planAX-en-arrange.png)的按钮宽 548 pt，显示 Add to today，辅助功能名称为全称。[单行检查](../../../output/i18n-20261213/wave64/348D/after-ipad.log)通过，按钮高 79.5 pt。三语末行都与固定操作相隔 56 pt。简中和繁中竖屏各有一次封面与课卡时间在同一滚动位置，二十四次采集有二十二幅不同画面。

[两种设备的三语对照](../../../output/i18n-20261213/wave64/348D/compare.html) · [对照页四档宽度](../../../output/i18n-20261213/wave64/348D/page.log) · [审图记录](../../ui-reviews/UR-20261217-i18n-plan-readings.md)

同版 6 项操作、39 次截图与控件树配对，标题、系列和三处课时信息共 45 处完整文本的对比度取样均达到 4.5∶1。正常字号分别引用 334D 手机与 342D 平板。默认字号与大字证据不可合并为同一构建。两台均使用内存库和模拟会员。阅读阶段是第一阶段第一课，试点教学术语另在第三阶段第一课验收。此次仅取消编排，没有新增今日安排。未接入的「中袋直线出杆」「五分点」仍有简中回退。真机、VoiceOver、其他业务状态的辅助字号与未试读内容仍待核对。

[56 批跟踪](../../../output/i18n-20261213/wave64/348D/current/matrix.tsv)中 53 批有局部界面结果，2 批静态核查，1 批局部单元测试。[跨版本界面结果](../../../output/i18n-20261213/evidence.html)按方法、机型和系统取最近一次，共 375/376 组通过。保留 [4C 早期基线失败](../../../output/i18n-20261213/wave4/review-c/summary.json)。这些组不等同于同包验收或专业审校。[人工清单](HUMAN-ACCEPTANCE.md)仍独立维护。
