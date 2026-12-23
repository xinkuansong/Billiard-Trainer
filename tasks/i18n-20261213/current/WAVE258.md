# 258D · 数字键盘打开时的成绩提示

2026-12-16 · G2、T1 · [初测](WAVE252.md) · [键盘与提示坐标](../../../output/i18n-20261213/wave64/258D/keyboard-zdcf.tsv)

iPhone SE 第三代模拟器在键盘打开时只保证总球输入框露出。2/1 的提示排在下一行，虽在控件树中完整存在，实际被键盘遮住。原有收起键盘后的断言遗漏了这个状态。

[录入组件](../../../CuePhys/Core/Components/BTSetInputGrid.swift)沿用每组 ID，记录当前输入焦点。只有正在编辑的组出现错误或带错误重新唤起键盘时，[训练记录页](../../../CuePhys/Features/Training/Views/DrillRecordView.swift)才请求滚动到这组。使用原有滚动容器的最小滚动距离。未增加语言专用行高、键盘高度常量或定时延迟。错误条件、计时和保存沿用前一版。

[原生测试](../../../CuePhysUITests/CueLanguageUITests.swift)补两处断言。在简中首次删到 1 和英文重新点击总数时，检查字段及提示可命中，控件互不遮挡，提示下沿不超过数字键盘顶边。键盘顶边由第一排按键和组件约束中的 8 pt 内边距求出。

[Release 构建](../../../output/local-test-runs/27fa1f4988af4893bfc9ca63b1f832e3/evidence/build.log)核过[六个应用文件](../../../output/local-test-runs/27fa1f4988af4893bfc9ca63b1f832e3/evidence/score-input.json)、[语言声明](../../../output/local-test-runs/27fa1f4988af4893bfc9ca63b1f832e3/evidence/language.json)和[商品故障参数隔离](../../../output/local-test-runs/27fa1f4988af4893bfc9ca63b1f832e3/evidence/catalog-proof.json)。仅构建模拟器包，保持中文发布设置。

## 小屏复验

ZDCI · f745c237a1 · iPhone SE 第三代模拟器，iOS 17.0。[原生流程通过](../../../output/i18n-20261213/wave14/review-zdci/summary.json)，[11 张原图](../../../output/i18n-20261213/wave14/review-zdci/index.html)。

[改前](../../../output/i18n-20261213/wave14/review-zdcf/lesson-totalDraft-zh-Hans.png)提示在键盘内 16.5 pt。[简中首次编辑](../../../output/i18n-20261213/wave14/review-zdci/lesson-totalDraft-zh-Hans.png)和[英文重新编辑](../../../output/i18n-20261213/wave14/review-zdci/lesson-totalRefocus-en.png)时输入框下沿 382.5、提示下沿 399、键盘上沿 407 pt。两次均留 8 pt 空隙。见[四个场景的测量](../../../output/i18n-20261213/wave64/258D/keyboard-zdci.tsv)。

[三语字段及合计](../../../output/i18n-20261213/wave64/250D/score-zdci.tsv)保留暂停 6 秒、第一杆 2/1 和动作合计 2/105。纠正为 2/12 后才更新为 2/102，结束休息后进入第二杆。繁中这次核对收起键盘的状态，未单独重新唤起键盘。

## 常规屏与辅助大字号

ZDCJ · 同一份 f745c237a1 · iPhone 17 Pro 模拟器，iOS 26.2。[两项通过](../../../output/i18n-20261213/wave14/review-zdcj/summary.json) · [19 张原图](../../../output/i18n-20261213/wave14/review-zdcj/index.html)。[简中首次编辑](../../../output/i18n-20261213/wave14/review-zdcj/lesson-totalDraft-zh-Hans.png)和[英文重新聚焦](../../../output/i18n-20261213/wave14/review-zdcj/lesson-totalRefocus-en.png)的提示距键盘均为 58 pt。常规屏未额外上移。[三语核对](../../../output/i18n-20261213/wave64/250D/score-zdcj.tsv)的暂停时间均为 7 秒。另测英文辅助大字号的[首杆输入](../../../output/i18n-20261213/wave14/review-zdcj/lesson-largeInput-en.png)和[第二杆](../../../output/i18n-20261213/wave14/review-zdcj/lesson-largeResult-en.png)，这项按正常 2/15 完成，未覆盖大字号的错误提示。

[两种屏幕前后 16 张原图](../../../output/i18n-20261213/wave14/review-258.html) · [六个场景的坐标](../../../output/i18n-20261213/wave64/258D/keyboard-zdcj.tsv) · [图页链接与宽度检查](../../../output/i18n-20261213/wave64/258D/gallery-check.log)。繁中重开键盘、真机输入法、VoiceOver、iPad 浮动键盘和大字错误状态未据此记通过。

## 238D 至 258D 汇总

- [16 批实际执行](../../../output/i18n-20261213/wave64/254D/events.tsv)共 64 次，原始结果 59 次通过、5 次失败，无跳过。59 次中另有 2 次用于留存旧版现场，均剔除。按相同测试方法与系统只取最近一次，[45 组通过](../../../output/i18n-20261213/wave64/254D/cohorts.log)。旧版超时失败、两次未移到末位及两次按钮坐标舍入失败均保留。另有一批 ZDBU 因设备占用未执行，以同源同方法的 ZDBY 补测。
- 共核对 216 组原图与控件树。[源文件和快照](../../../output/i18n-20261213/wave64/254D/sources.log)分列每次变动。按本轮材料复核后，仅退役 [ZDBT](WAVE238.md)、[ZDCA](WAVE244.md)、[ZDCB](WAVE246.md)、[ZDCC](WAVE248.md) 四台失败诊断临时模拟器，均已核过证据并在 Mac mini 单独保留应用数据备份。未清除验收原件及受保护现场。
- [56 批对应表](../../../output/i18n-20261213/wave64/254D/current/matrix.tsv)有 53 批局部页面证据、1 批局部单元、2 批静态。各批仍有未验项。跨历史版本的[界面索引](../../../output/i18n-20261213/evidence.html)按方法、机型、系统与隔离场景保留最近结果，325/326 组通过。[4C 旧基线](WAVE196.md)的原方法已不在当前源码，旧失败保留。此比例仅描述已收集用例，不能推算项目完成度。
- [165 项离线检查](../../../output/i18n-20261213/wave64/258D/offline-tests.log)、[索引](../../../output/i18n-20261213/wave64/254D/index-test.log)和[英文标签](../../../output/i18n-20261213/wave64/254D/labels-final.log)各自独立。M1 仍需[真人复述和教练校准](HUMAN-ACCEPTANCE.md)。保留三课内部试点，未扩大正式语种。
