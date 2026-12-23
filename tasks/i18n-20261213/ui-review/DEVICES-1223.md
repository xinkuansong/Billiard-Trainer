# 英文界面真机续验 · 12 月 23 日

[iPhone 16 Pro 原图](../../../output/i18n-ui-review/close1222/phone1223/phone/index.html) · [iPad A16 原图](../../../output/i18n-ui-review/close1222/phone1223/pad/index.html) · [上轮 iPad 搜索修复](SEARCH-FIX-1223.md) · [模拟器回归](SEARCH-REGRESSION-1223.md)

## 安装与简繁保护

按用户最新顺序，先验 iPad 已装包，再获准覆盖安装 iPhone。两台均为 Debug 1.0.0 (1)。[5,282 项输入清单核对](../../../output/i18n-ui-review/close1222/phone1223/source.txt)显示 iPhone 重建所用工作区与 iPad 上轮候选仅相差 4 个测试文件，App 源码、资源和配置相同。两次独立签名构建，未声称二进制相同。没有改产品代码、资源、中文 UI、账号或系统语言，英文和最大辅助字号仅用于临时启动。简繁界面对照复用上轮 iPad 同尺寸两页各自像素零差的实测结果，未在 iPhone 上新做三语像素对照。

## iPhone 16 Pro · iOS 27.3

- **双列和大字**　[首轮通过原始测量](../../../output/i18n-ui-review/close1222/phone1223/phone/reconnect/readings.txt)与[最大辅助字号](../../../output/i18n-ui-review/close1222/phone1223/phone/search/readings.txt)。402 × 874 pt 竖屏，动作库和练习常规字号首排两张卡的左边均为 79.75、242.75 pt，每列宽 155.5 pt。首行同高起排，左右互不交叠，点击首卡进入对应详情。请求最大辅助字号后两页均为 282.5 pt 单列。
- **键盘与焦点**　[实点记录](../../../output/i18n-ui-review/close1222/phone1223/phone/keys/readings.txt)。搜索 77777 时两种字号的提示均分两行，按钮高 52 pt。点 Browse all drills 后卡片恢复，键盘依然展开。常规字号脚本最初发送换行后等待键盘消失超时，改用真实回车触点收起，未复现持续阻塞。没有修改键盘、搜索或筛选逻辑。
- **输入法**　两种字号分别回放 iPad 的 a、i、U+2006、m，确认前可见 How aiming works。实际九宫格按 ABC、GHI、MNO，输入框依次给出 a、ai、ai + U+2006 + n，匹配含 training 的说明，未出现空结果。第一次回车确认 ain，第二次回车收键盘。两种输入证据分列，系统没有把这组三键直接解析为 aim。
- **锁屏**　[设备状态](../../../output/i18n-ui-review/close1222/phone1223/phone/timer/lock-state.txt)与[前后台记录](../../../output/i18n-ui-review/close1222/phone1223/phone/timer/readings.txt)。用户在手机锁屏并解锁，App 离开前台 10.96 秒。间隔 26.91 秒，读数 00:00:03 → 00:00:30，恢复正常。末张截图比控件读取晚约一秒。使用临时内存训练，不保存结果。
- **手势**　首次两页从 x=2、y=384.6 pt 右滑均返回，首卡位置和宽高一致。重拍动作详情时在 y=371 pt 有一次未返回。后续[四次自动滑动](../../../output/i18n-ui-review/close1222/phone1223/phone/edge/readings.txt)成功三次，未成功的是 y=384.6 pt，两个起点都有成功和失败。用户从球桌下沿附近手动各滑一次，两次都成功，[两轮控件记录](../../../output/i18n-ui-review/close1222/phone1223/phone/manual/readings.txt)显示搜索框与首卡可点，首卡同位。首次手动返回附件仍为详情页，和控件读数不一致，图册只采用第二次手动返回截图。等待用户操作的时长不作交互耗时。现有证据不能判断偶发未返回的原因或证明只影响自动化。
- **VoiceOver**　用户现场反馈两个英文卡名均听到。[首次焦点记录](../../../output/i18n-ui-review/close1222/phone1223/phone/edge/readings.txt)动作库有完整卡名。练习页控件名为 How aiming works，焦点移到图片时得到简述 01. n Read。[正向复核](../../../output/i18n-ui-review/close1222/phone1223/phone/manual/readings.txt)和[反向复核](../../../output/i18n-ui-review/close1222/phone1223/phone/reverse/readings.txt)仍未从该输出取到完整卡名。保留自动读取失败，不推定用户漏听，也不推定全部读法正确。未改辅助设置、共享组件或中文分支。
- **原始结果**　[iPhone 11 批次](../../../output/i18n-ui-review/close1222/phone1223/phone/results.json)按 xcresult 共 7 通过、9 失败、无跳过。最初 2 次无线和 1 次有线连接在执行用例前报 code 74。重启 Mac 端空闲的 CoreDeviceService 后重连成功，未重启设备。其余 6 次为换行模拟 1 次、自动边缘手势 2 次和练习页播报 3 次。未以最终手动结果改写历史失败。已按[原语言重新启动](../../../output/i18n-ui-review/close1222/phone1223/phone/restore/readings.txt)，VoiceOver 恢复关闭，[安装回执与运行状态复查](../../../output/i18n-ui-review/close1222/phone1223/phone/finish.txt)确认仅移除本轮临时测试工具。没有卸载原 App 或其他测试工具。

## iPad A16 · iPadOS 27.2.1

[原图](../../../output/i18n-ui-review/close1222/phone1223/pad/index.html) · [执行记录](../../../output/i18n-ui-review/close1222/phone1223/pad/results.json) · [原包来源](SEARCH-FIX-1223.md)

- **真实并排**　[窗口测量](../../../output/i18n-ui-review/close1222/phone1223/pad/both/readings.txt)同时核对两款 App 前台状态。1180 × 820 pt 横屏，CuePhys 在 (0, 32)，375 × 762 pt。计算器在 (537, 72)，623 × 646.5 pt。两窗不重叠，只保留 CuePhys 窗口图。搜索输入起点相对窗口 106.5 pt，两个页面首行卡片各宽 142 pt，左右卡及搜索框可点。测试采用自由窗口并排，未将两个窗口吸附成绑定窗口组。
- **恢复和返回**　[横屏全屏及竖屏边缘返回](../../../output/i18n-ui-review/close1222/phone1223/pad/back/readings.txt)。横屏搜索起点恢复 56.5 pt，列宽恢复 544.5 pt。竖屏 820 × 1180 pt，分别点进首卡，左边缘右滑返回，无需退回按钮。两页首卡位置和宽高各自保持。计算器已经恢复原来的横屏全屏尺寸。
- **锁屏**　[设备锁状态](../../../output/i18n-ui-review/close1222/phone1223/pad/timer/lock-state.txt)与[临时训练计时](../../../output/i18n-ui-review/close1222/phone1223/pad/timer/readings.txt)。用户在设备上锁屏及解锁，记录到要求密码约 11 秒、离开前台 11.61 秒，前后采样总时长 104.73 秒，训练 00:00:03 → 00:01:48，未重置。使用内存库，没有保存这次训练。没有启动休息倒计时、授予通知权限或截取系统锁屏。
- **VoiceOver**　[练习](../../../output/i18n-ui-review/close1222/phone1223/pad/vo/readings.txt)首项读出 How aiming works、星级、难度和说明。动作库第一次命中了分组说明的同名词组，第二次按误写的 Shots 检查，且多张卡返回“台球 LO”等短读法，保留该次失败。异常退出后单独关闭并读回 VoiceOver。最终复核[实际控件名称、焦点进入和停留输出](../../../output/i18n-ui-review/close1222/phone1223/pad/focus/readings.txt)，首卡读出 Straight Strokes to a Side Pocket、难度、练习次数和收藏状态。用户现场确认听到了完整英文卡名。停留后 currentSpeech 仍可能返回简短图像描述，未确认具体原因，未断言全目录逐卡读法。
- **结果与收尾**　14 次自动化执行，9 次通过，5 次失败。除上述 1 次播报定位外，4 次并排准备或布局检查未通过，依次为未摆好、窗口超出屏幕、两次切页后计算器报告窗口位置变化。依次激活两个应用后两页都在截图前后读回相同的非重叠坐标。原始失败已保留。[默认启动](../../../output/i18n-ui-review/close1222/phone1223/pad/restore/readings.txt)恢复简体、竖屏全屏，VoiceOver 关闭。[清理记录](../../../output/i18n-ui-review/close1222/phone1223/pad/finish.txt)仅移除本次 PadReview-Runner，未覆盖安装 iPad 主应用。

## 验收边界

已补测两台真机的英文双列、实际键盘、触点、返回与焦点、锁屏恢复和 iPad 双应用并排，主要视觉目标通过。自动化边缘手势和 VoiceOver 焦点文字保留差异。[后续专项复核](DIAGNOSIS-1223.md)中，手动返回累计 6/6 成功，两张练习卡实听均有完整英文标题。不因这两项差异改动共享 UI 或输入法。未覆盖所有卡片、字号组合、休息倒计时通知、真实交易或正式发行包，不作为发布验收结论。
