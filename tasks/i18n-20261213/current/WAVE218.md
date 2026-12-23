# 218D · 当天补记的上午编辑

[214D 失败现场](WAVE214.md) · [日期选择器](../../../CuePhys/Features/Training/Views/Utilities/ManualTrainingView.swift) · [单元用例](../../../CuePhysTests/TrainingUtilitiesTests.swift) · [三语路径](../../../CuePhysUITests/TrainingUtilitiesUITests.swift)

## 保持原记录口径

记录回读取当地中午，旧选择器上限在每次绘制时取当前时刻。上午编辑时，记录比选择器允许的上限晚。改用当地日历求下一天的起点，取前一秒作为日期控件的稳定上限。在页面出现或收到系统重大时间变化通知时重算。未改原始日期快照、用户内容、时长、归属、计分、同步和按天拒绝未来记录的存储逻辑。修复范围是仅选择日期的补记页，不用于精确到时分的提醒。

## 验证边界

[日期计算检查](../../../output/i18n-20261213/wave64/218D/daychecks.swift)覆盖上海、香港、台北、洛杉矶、柏林及豪勋爵岛，2026 年每天取当地 0、8、12、19、23 时。[10,950 个时点](../../../output/i18n-20261213/wave64/218D/daychecks.log)均包含当日中午，上限后一秒进入明天，覆盖 23、23.5、24、24.5 和 25 小时的日期。此项只核日历计算，未修改设备时钟，未在真机跨午夜或切时区。

## iOS 17 仍复现，日期修正不足以消除卡住

ZDBC 快照 f7a7195970。[四项单测通过、两项界面测试失败](../../../output/i18n-20261213/wave14/review-zdbc/tests.json)。日期边界、单次建档、编辑后记录身份及错误输入和归属拦截都通过。后者检查时长、空标题和异账号，不直接提交明日记录。09:38 简中新建当天补记成功，详情能看到原始 45 分钟、球种、标题和笔记。[进入编辑前的六张图](../../../output/i18n-20261213/wave64/218D/zdbc-pages.png)已核。点编辑后主线程持续处理布局，等不到时长框，下一项在设置竖屏时超时。[09:42 原机的屏幕](../../../output/i18n-20261213/wave64/218D/lock.png)仍为记录详情。[采样](../../../output/i18n-20261213/wave64/218D/stall-17.txt)可见详情和编辑表单参与更新，无法从中单独确认触发源。原结果已[校验](../../../output/i18n-20261213/wave14/remote-zdbc/fetch-verification.json)并保留，[回执](../../../output/i18n-20261213/wave14/remote-zdbc/cleanup-receipt.json)。

下一组使用同样的两项界面测试和四项单测，仅改变记录详情的导航实现，不改变日期、表单保存和测试等待时间。

## 常规机对照与汇总

同快照在 iPhone 17 Pro、iOS 26.2 上 [ZDBD 六项通过](../../../output/i18n-20261213/wave14/review-zdbd/tests.json)，无跳过。[36 张原图和控件树](../../../output/i18n-20261213/wave14/review-zdbd/index.html)与[全屏缩览](../../../output/i18n-20261213/wave64/218D/zdbd-pages.png)已核对。上午三语均能进入编辑、返回、重开和保存。日期、45 分钟及原始混合文字回读一致。[编辑页上方](../../../output/i18n-20261213/wave64/218D/nav-3.png)只显示系统箭头，标题、保存没有重叠。英文记录详情与未修改再保存的详情、当日心得与关闭详情后的当日心得分别同屏。[像素记录](../../../output/i18n-20261213/wave64/218D/pixels-zdbd.log) · [设备回执](../../../output/i18n-20261213/wave14/remote-zdbd/cleanup-receipt.json)。

两系统共 [10 次通过、2 次失败](../../../output/i18n-20261213/wave64/218D/events.tsv)。[导航对照](../../../output/i18n-20261213/wave14/review-218.html)只列已完整跑通的常规机。[Release 核验](../../../output/i18n-20261213/wave64/218D/versions.log)基于本批独立版本。两批开始出现差异的文件是下一轮的 TrainingDetailView，需分别记录。
