# 翻袋和解球练习的横屏提示

2026-12-16 · FL-386 · B1、B2 · [完整方案](../PLAN-v1.md) · [三语验收](../UI-ACCEPTANCE.md) · [播报与裁决](WAVE294.md)

## 原生页面发现的问题

- **翻袋**。[17 Pro 英文题目](../../../output/i18n-20261213/wave14/review-zddj/language-bank-en-rails.png)与[同次控件树](../../../output/i18n-20261213/wave14/review-zddj/language-bank-en-rails-tree.txt)显示，题目换成两行后仍从 y=87 pt 开始。黄球下缘约 91 pt。按[窗口与像素换算](../../../output/i18n-20261213/wave64/294D/coordinates.md)，三语题目和三语结果的文字框内都能找到黄球像素，[六帧](../../../output/i18n-20261213/wave64/294D/pixels-initial.log)各有 238–280 个。矩形和球体相交不等于每个相交像素都覆盖笔画。旧测试核了库序和重打，未查这段文字。
- **解球**。SE 3 繁中的[投影记录](../../../output/i18n-20261213/wave14/review-zddk/language-kick-zh-Hant-rails-clearance-tree.txt)中，1 号球心坐标为 (202.34, 103.72) pt，落在题目框内，净距为 −5.393 pt。此时在转屏，[失败原图](../../../output/i18n-20261213/wave14/review-zddk/language-kick-zh-Hant-rails-overlap.png)只用于定位。另一条[简中投影](../../../output/i18n-20261213/wave14/review-zddk/language-kick-zh-Hans-rails-clearance-tree.txt)宽 234 pt、高 423 pt，[随后的树](../../../output/i18n-20261213/wave14/review-zddk/language-kick-zh-Hans-rails-tree.txt)已为 537 × 297 pt，原先的正净距不能作为横屏验收。

## 修改与检查方法

[翻袋](../../../CuePhys/Features/BankPractice/BankPracticeView.swift)接入球位避让，两页均采用[当前俯视桌面投影](../../../CuePhys/Core/Components/BTTeachingTablePage.swift#L588)。[解球](../../../CuePhys/Features/KickPractice/KickPracticeView.swift)不再依赖转屏时可能滞后的渲染尺寸。沿用宿主的缩放、平移、文字高度与下方保留区。移动相机、拖动、播放和出杆中的原有分支不变。

[固定题 UI 测试](../../../CuePhysUITests/CueLanguageUITests.swift#L3218)从设置选择三库、显示颜色、关闭击球动画。读取横屏题目、投影和库序，再击球、读本杆结果，重打核对题号、库序及首答统计。翻袋观察目标球，解球观察母球，后者的末库允许省略。[布局测试](../../../CuePhysTests/DailyLayoutMetricsTests.swift)复用 SE 失败几何，测 18 和 38 pt 两种文字高度。

[离线检查](check_rail_clearance.py)把文字和球心统一到窗口坐标。横纵距离各取球心落在框外的部分，取欧氏距离后减半径，两颗球都要求至少 3 pt。逐张比图与树的摘要、控件标识及位置。树坐标按 0.1 pt 输出，容差只用于核对打印舍入，净距门槛不打折。[反例](test_rail_clearance.py)覆盖负值、转屏、空值、重复、边角与跨帧错配。

## 分批证据

[中间批](../../../output/i18n-20261213/wave14/remote-zddm/evidence/lifecycle.log)因设备名额不足没有执行测试。[17 Pro 首次复测](../../../output/i18n-20261213/wave14/review-zddo/summary.json)9/11 通过，6 项单元和每日清台三语通过。两项练习在常驻控件的连续等待之后找不到短提示。[日志](../../../output/i18n-20261213/wave14/remote-zddo/evidence/tests.log)中翻袋切至横屏后，又等了约 2 秒才查题目。未记录提示出现的精确时刻，不能据此断言实际显示时长。[小屏复测](../../../output/i18n-20261213/wave14/review-zddp/summary.json)4/6 通过，两个相同的测试未抓到题目。调整为横屏和题目同时出现就先取证，库序及重打仍须验证。保留 3 秒时长。[快照差异](../../../output/i18n-20261213/wave64/294D/timing-delta.json)只有测试文件。

[本地 Release](../../../output/local-test-runs/62580f03eac440578dc05a42cf8af260/evidence/build.log)构建成功，[语言与图片检查](../../../output/local-test-runs/62580f03eac440578dc05a42cf8af260/evidence/language.json)为 zh-Hans、0 份试点文件、704 张精讲图。[源码校验](../../../output/i18n-20261213/wave64/294D/placement-proof.json)逐份比了 12 份 App 文件，远端共 15 份输入，包括 3 份测试。远端只读视图片段的兼容处理见[差异](WAVE294.md)。

## 球桌规范的局部复核

| 范围 | 本次判定与原因 |
|---|---|
| TP01–03、07、09 | 继承两页原入口、方向约束、共用宿主、双尺与字号。横屏重新核对位置。 |
| TP24 | 按业务调整题目、结果和球位关系。保留图标和时间，不把题目改为常驻。 |
| TP15、17、22、26、29、30 | 继承两页原有判定及其业务例外。只读球位，不改变瞄准、碰撞、规则、回放、首答、存储或后台处理。此次不扩大到所有球形和相机。 |
| TP35、36 | 继承证据分级，回填[翻袋练习卡](../../table-page-adaptation/BANK-PRACTICE-PLAN-20261101.md)、[解球练习卡](../../table-page-adaptation/KICK-PRACTICE-20261031.md)。P07 求解工具不属于此次练习入口。 |

## 控件树与原图的时间差

[17 Pro 交互与几何](../../../output/i18n-20261213/wave14/review-zddq/summary.json) 2/2 和 [SE 3 含每日清台](../../../output/i18n-20261213/wave14/review-zddr/summary.json) 4/4 通过。二者的转屏截图仍需重采。[常规屏原件](../../../output/i18n-20261213/wave14/review-zddq/language-bank-en-rails.png)和[小屏原件](../../../output/i18n-20261213/wave14/review-zddr/language-kick-zh-Hant-rails.png)都能看到倾斜的桌面，控件树却已经回报横屏。两批均保留为反例。

增加[原图核验](check_rail_pixels.py)，按 PNG 方向解码、以窗口宽高核对倍率，用已知固定题的 1 号黄球校时。只取投影半径 70% 以内的像素中心，检查其中至少 60% 符合[黄色采样条件](rail_pixels.swift)。此处只检查固定球形的画面是否已经跟上控件位置，不以色彩估算净距，也不用于其他配色的球。两机首次各 6 张题目图的对应区域均无黄球，6 张结果图均有。见[常规屏](../../../output/i18n-20261213/wave64/294D/pixels-q-negative.log)及[小屏](../../../output/i18n-20261213/wave64/294D/pixels-r.log)。测试在横屏出现后再留 0.75 秒给系统转场，并重新确认提示存在。仍逐张核对实图，不能凭等候时间判定完成。

## 稳定画面的最终核对

[同一快照 759612c3 的原生复核](../../ui-reviews/UR-20261216-i18n-rail.md)通过。常规屏 5/5，小屏 2/2。两页三语各 2 个阶段、2 台设备，共 24 张图和 48 组球位。投影与原图的黄球核心区逐一对应，最小净距 4.3985 pt。见[完整测量](../../../output/i18n-20261213/wave64/294D/rail.tsv)与[原图对照](../../../output/i18n-20261213/wave14/review-294.html)。每日清台小屏英繁在前一批复核，见[独立记录](WAVE300.md)。

[离线回归](../../../output/i18n-20261213/wave64/294D/unit-300.log) 247 项通过。累计[原生索引](../../../output/i18n-20261213/evidence.html)按方法、型号和系统分组，352 组中 351 组最近一次通过，跨批保留 155 次失败。余下是 4C 的 iPhone 17、iOS 26.2 临时方法 testBaselineRecord，现行测试树已无该方法，未将其他方法的结果替补。这个统计跨版本，不能换算成整包发布完成率。
