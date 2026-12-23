# 英文真机差异复核 · 12 月 23 日

iPhone 16 Pro，iOS 27.3，竖屏 402 × 874 pt。[前次验收](DEVICES-1223.md)的同一安装包，仅用启动参数选择英文。没有修改 App、资源、简繁分支或共享组件。临时测试工具单独构建，未重装 CuePhys。

## 动作库详情页左缘返回

**仅合成手势复现回弹，暂不改 App。** 画面确实退回详情页，延长等待也无效。手滑未复现。没有证据证明特定高度存在死区，也无法据此区分 XCTest 输入合成与系统交互转场如何判定松手。

- [自动滑动原始记录](../../../output/i18n-ui-review/close1222/phone1223/diagnose/distance/readings.txt)。同一详情页，纵坐标 384.6 pt，按住 0.1 秒后右移 335.7 pt，速度参数 500，终点不停留。交错测试起点 x=2 和 12 pt，各 6 次。前者成功 6 次，后者成功 5 次。第 3 次没返回，延长等待仍在详情，用左上角按钮可以立即回到原位置。该组断言按失败记录。
- [自动滑动慢放](../../../output/i18n-ui-review/close1222/phone1223/diagnose/comparison.mp4)对齐两次起点为 12 pt 的页面移动，左边成功、右边弹回。[录像分析](../../../output/i18n-ui-review/close1222/phone1223/diagnose/motion.txt)在屏幕 y≈232 pt 处取绿色台呢左沿，估计本次和上轮失败时详情分别已向右移动约 300 和 314 pt，之后退回原位。以 402 pt 宽画面每秒 30 帧采样，测量的是页面位移。录像没有手指落点或系统取消原因。
- [对照组](../../../output/i18n-ui-review/close1222/phone1223/diagnose/hold/readings.txt)沿用 x=12 pt、相同路径和速度，终点多停 0.32 秒再松开，6/6 返回。样本不能证明停留时间是唯一原因。上轮 x=2 pt 也发生过回弹。
- [手指复测](../../../output/i18n-ui-review/close1222/phone1223/diagnose/finger/readings.txt)由用户在球桌下沿、从左缘滑至约四分之三处松手。每轮自动打开同一详情页，测试工具只等结果。[现场反馈](../../../output/i18n-ui-review/close1222/phone1223/diagnose/finger/feedback.txt)4 次均一次返回。每次都查到搜索框、首卡可点，详情控件已消失，首卡位置相同。连同[上轮两次](../../../output/i18n-ui-review/close1222/phone1223/phone/manual/readings.txt)共 6/6。

后续自动化将手势和返回按钮分开验证。手势保留直接松手用例，同时用终点短暂停留作对照。以详情消失、搜索和首卡可点、列表位置不变共同判断。若失败再点按钮，只记为恢复，不能算作手势通过。

## 练习页 VoiceOver

**实际单点能听到两张完整英文标题。单次取到的短提示不能代表整段播报。**

- [同一次真机记录](../../../output/i18n-ui-review/close1222/phone1223/diagnose/listen/readings.txt)中，两个按钮都有完整英文标题、难度和说明，附加值分别为 Read 和 Explore。卡片按钮的名称与附加值由 [AngleHomeView.swift](../../../CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L728) 提供。封面还有编号和内容类型提示。
- 自动向前移到首卡时只得到 `01. n Read`。停止自动移动后，仅采样当前输出。用户[实听反馈](../../../output/i18n-ui-review/close1222/phone1223/diagnose/listen/feedback.txt)确认右、左卡的完整标题都听到了。日志中先后出现 How aiming works 与 Aiming methods 的完整信息。右卡在第 35.7 秒采到完整文字，到第 36.4 秒已为 `02. Explore`。第二次同样从第 80.7 秒的完整文字变成第 81.4 秒的短提示。采样时刻不能当作实际发音时长，也不能用来逐次还原用户的点按顺序。
- [纯自动停留对照](../../../output/i18n-ui-review/close1222/phone1223/diagnose/still/readings.txt)用 `moveForward()` 依次进入两张卡，分别轮询 `currentSpeech()` 约 25 秒，仅采到 `01. n Read` 和 `02. Explore`。等待更久并未补齐。自动化用例通过只说明这次采集和关闭读屏成功，两项标题匹配均为 false。
- [单指右扫实听](../../../output/i18n-ui-review/close1222/phone1223/diagnose/next/feedback.txt)反馈两次都听到了完整标题。[同轮工具记录](../../../output/i18n-ui-review/close1222/phone1223/diagnose/next/readings.txt)停在 Basics 分组，未捕获随后两次焦点变化。这一项只有人工反馈，未将它计为自动读到两张卡。

后续测试分开核对控件名称、焦点变化和实听。进入卡片后若只采到短提示，应保留原始结果、对照其他采样和实听。当前证据支持读屏文字采集存在局限，无法确认系统生成短提示的内部原因。结论仅限同一手机、当前辅助功能配置及练习首行两卡。

## 原始结果与设备恢复

[七组执行结果](../../../output/i18n-ui-review/close1222/phone1223/diagnose/results.json)共 6 通过、1 失败、无跳过。失败为直接松手组的 11/12 断言。采集类用例通过不代表全部文字匹配。[无附加参数启动](../../../output/i18n-ui-review/close1222/phone1223/diagnose/default/readings.txt)确认动作库为原始简体、VoiceOver 已关闭。[复核安装回执](../../../output/i18n-ui-review/close1222/phone1223/diagnose/finish.txt)确认 CuePhys 仍在运行，仅移除本次临时 PadReview-Runner。未操作 iPad。
