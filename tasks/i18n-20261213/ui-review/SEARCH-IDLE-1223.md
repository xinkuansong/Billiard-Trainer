# 12 月 23 日 · iPad 连续搜索超时排查

> [三个英文问题的修复及 iPad 真机对照](SEARCH-FIX-1223.md)已完成。以下为修复前的诊断记录。

[真机画面与计时](../../../output/i18n-ui-review/close1222/search-idle/index.html) · [上轮验收](PAD-1223.md)

**分钟级超时主要来自 XCTest 等待动画结束。** 同机复测未见同等时长的输入或清空阻塞。另有一个肉眼能看见的短延迟，动作库清空搜索词后，旧结果会短暂停留再换回双列。

## 原记录

- [第一包](../../../output/i18n-ui-review/close1222/search-idle/original.txt)先动作库后练习，[修复包](../../../output/i18n-ui-review/close1222/search-idle/previous.txt)顺序相反。两次第二页均在回车前已有结果，随后多次出现 `App animations complete notification not received`。
- 修复包的第二页在第 70.03 秒请求回车，第 130.07 秒等动画结束超时，第 130.33 秒才发事件。第 130.56 秒再次等待，至 190.60 秒超时。清空和窗口操作同样出现约 60 秒一段的等待。第一段等待期间回车还没有送出。旧的两条失败记录保留。

## 同包对照

iPad A16、iPadOS 27.2.1、已装 Debug 1.0.0 (1)，临时英文进程。横屏缩窗宽 375 pt。按原词在练习搜 Aiming adjustments，在动作库搜 Ghost Game。两页都核对搜索结果、键盘消失、清空、首对卡片同排且可点。直接触摸通过独立测试工具向系统发送触摸，省去常规操作的前后空闲等待。只在测试工具内使用。计时从发起操作到查询确认，包含触摸和查询开销，无法精确代表显示首帧。

| 对照 | 窗高 | 第二页的回车 | 检测到键盘消失 | 确认结果可点 |
|---|---:|---|---:|---:|
| [练习 → 动作库](../../../output/i18n-ui-review/close1222/search-idle/direct.txt) | 762 pt | 直接点软键盘 | 0.31 s | 0.35 s |
| [动作库 → 练习](../../../output/i18n-ui-review/close1222/search-idle/reverse.txt) | 762 pt | 直接点软键盘 | 0.32 s | 0.36 s |
| [练习 → 动作库，原窗口尺寸](../../../output/i18n-ui-review/close1222/search-idle/control.txt) | 761.5 pt | 常规 typeText 换行，调用耗时 0.45 s | 0.59 s | 0.65 s |

常规回车对照也没有复现长等待，该轮后续清空仍用直接触摸。设备不支持 devicectl 录屏，独立截图探针因回车已返回而退出。图集使用真机测试附件，未捕获上轮超时当刻的同步手动操作。未定位是哪项动画或系统通知触发，也无法排除偶发掉帧。

## 能看见的短延迟

[动作库筛选](../../../CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L143)有 300 ms 防抖，清空也走这条路径。[练习筛选](../../../CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L469)直接依据当前文字计算。在反向对照中，以触摸清空为起点，动作库 [0.35–0.54 秒采集的画面](../../../output/i18n-ui-review/close1222/search-idle/rev/views/Window-Drills-early.png)中搜索框已空、旧卡仍在，[0.74–0.90 秒采集的画面](../../../output/i18n-ui-review/close1222/search-idle/rev/views/Window-Drills-late.png)已恢复双列。练习 [0.37–0.56 秒采集的画面](../../../output/i18n-ui-review/close1222/search-idle/rev/views/Window-Practice-early.png)已恢复双列。时间区间是截图调用起止。另两次动作库查询卡片时发生一次间隔约 1 秒的工具重试，不能将 1.53 秒的确认时间直接算作渲染耗时。

## 逐键复核

在相同的 375 × 761.5 pt 窗口，重新按练习 → 动作库搜索。第二页触摸回车后 0.32 秒检测到键盘消失，0.48 秒确认结果可点，触摸清空后 0.64 秒确认双列可点。该次后续追加的逐键检查未通过。另一次校准也失败，两次保留为失败。

- [组词校验](../../../output/i18n-ui-review/close1222/search-idle/exact.txt)把系统拼音键盘正在组合的 g、h 当作已提交字符串。实际两个字母均显示，第一次回车用于确认组词。[当时的窗口](../../../output/i18n-ui-review/close1222/search-idle/precise/views/Repeat-typing-1.png)还显示一个独立问题，英文无结果提示在窄窗下出现省略号。
- [坐标校验](../../../output/i18n-ui-review/close1222/search-idle/ime.txt)沿用另一种键盘的字母坐标，误触 p，实际输入 [ghpst](../../../output/i18n-ui-review/close1222/search-idle/check-ime-top.png)。这两次均无分钟级动画等待。校准时没有切换系统键盘或更改语言设置。

[校准后连续四轮](../../../output/i18n-ui-review/close1222/search-idle/keys.txt)在同一次英文启动、375 × 761.5 pt 下完成。动作库逐键输入 ghost、确认、提交、清空，连续三次，再切到练习输入 aim。18 次字母前缀均匹配，组词中只比较英文字母，确认后比较完整字符串。每轮第一次回车确认输入，第二次收起键盘。第二次回车后 0.49–0.54 秒内确认键盘消失且结果可点。清空后动作库 0.74–0.88 秒、练习 0.60 秒内确认首对卡片同排可点。这里还包括多次读控件位置的时间。

另一个可见现象是练习页用拼音键盘逐键输入 aim 时，[组词中](../../../output/i18n-ui-review/close1222/search-idle/finalshots/views/Repeat-typing-4.png)显示 No matching practice，确认文字后[命中预期练习](../../../output/i18n-ui-review/close1222/search-idle/finalshots/views/Repeat-result-4.png)。这一组截图只代表当前输入法和样本。

## 处理建议

后续回归把事件发送、输入法组词、结果命中和双列恢复分开校验，保留常规操作作对照。只有在观察到已发事件后页面仍长时间无响应时，才有证据把该时间段归为用户可感知的停顿。动作库清空时短暂保留旧结果、窄窗英文空态省略号另列为体验问题。本次仅诊断，没有改 App、共享组件、简繁界面或输入法设置。

本轮 6 次诊断执行，4 次通过、2 次校准失败，均保留测试结果。未重装 CuePhys。最终恢复竖屏全屏、无临时语言参数启动并核对原语言标签，只移除本次 PadReview-Runner。[核对摘要](../../../output/i18n-ui-review/close1222/search-idle/results.txt)
