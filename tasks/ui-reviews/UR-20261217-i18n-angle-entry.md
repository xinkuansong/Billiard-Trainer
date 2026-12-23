# 角度输入与场景总结 · 小屏三语验收

2026-12-17 · [分批记录](../i18n-20261213/current/WAVE408.md) · [首轮 24 张](../../output/i18n-20261213/wave14/review-zdfv/index.html) · [复验 24 张](../../output/i18n-20261213/wave14/review-zdfx/index.html)

iPhone SE 第二代模拟器，iOS 17.0。默认字号，预测题竖屏 375 pt，场景题横屏 667 pt，系统简中，应用简中、繁中、英文。原生 UI 测试使用内存数据和非会员测试额度。不同语言的场景题独立出题。

| 检查项 | 原图与操作 | 判定 |
|---|---|---|
| 角度预测 | [英文 91°](../../output/i18n-20261213/wave14/review-zdfx/language-quiz-limit-en-invalid.png)保留输入和退格，取消键左上区域实点；重新答 [45°](../../output/i18n-20261213/wave14/review-zdfx/language-quiz-limit-en-result.png)，[重进](../../output/i18n-20261213/wave14/review-zdfx/language-quiz-limit-en-reopened.png) | 首轮三语在空值检查失败，修订后都能区分未输入与 0°。输入越界时没有消耗额度，取消后仍能作答。换题和参考按钮未被键盘覆盖。 |
| 场景估角 | [繁中 999°](../../output/i18n-20261213/wave14/review-zdfx/language-last-angleTraining-zh-Hant-invalid.png)退格改成 90° 后[交卷](../../output/i18n-20261213/wave14/review-zdfx/language-last-angleTraining-zh-Hant-result.png) | 三语范围和读数不重叠，角度作为一个辅助读数。实听待验。 |
| 总结顶部 | [首轮繁中](../../output/i18n-20261213/wave14/review-zdfv/language-last-angleTraining-zh-Hant-summary.png)答案与标题交叠 8 pt，[复验](../../output/i18n-20261213/wave14/review-zdfx/language-last-angleTraining-zh-Hant-summary.png)与[关闭会员页返回](../../output/i18n-20261213/wave14/review-zdfx/language-last-angleTraining-zh-Hant-returned.png) | 首轮流程通过，视觉退回。修订后总结移除背景答案和目标袋提示，保留原题号。三语返回后题数、正确率与均差均保持。 |
| 瞄准点末题 | [英文答案](../../output/i18n-20261213/wave14/review-zdfv/language-last-aimPointTraining-en-result.png)、[总结](../../output/i18n-20261213/wave14/review-zdfv/language-last-aimPointTraining-en-summary.png)、[返回](../../output/i18n-20261213/wave14/review-zdfv/language-last-aimPointTraining-en-returned.png) | 首轮三语均保留成绩及毫米单位。后续只改键盘和估角层，未重复运行瞄准点。 |

[人工项](../i18n-20261213/current/HUMAN-ACCEPTANCE.md)保留真机触控与 VoiceOver。3D、其他字号、跨进程恢复和真实会员不在本轮结论内。没有执行购买、恢复交易和真实登录。

## 2026-12-18 首次写入失败与恢复

[小屏原图和尺寸](../i18n-20261213/current/WAVE528.md)中半透明背景透出题面，白字按钮对比度不足。[常规机三语](../../output/i18n-20261213/wave64/488D/pages.html#angle-retry)与[最大辅助字号](../../output/i18n-20261213/wave64/488D/pages.html#angle-retry-large)复验时提示和按钮都完整。最大字号覆盖图解与部分辅助操作，恢复后重新显示，答案和计次未变。[分项结果](../i18n-20261213/current/WAVE530.md)。实际设备语音、焦点和其他题型逐页实点另验。
