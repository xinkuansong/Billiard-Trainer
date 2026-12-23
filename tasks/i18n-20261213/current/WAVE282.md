# 282 · 休息滚轮连续选择

2026-12-16 · [训练页和开关](WAVE280.md) · [首次五档核对](WAVE276.md)

## 把控件枚举失败和实际跳值分开

1. 旧版连续用 XCTest 指定目标标签，会出现空读值或无法枚举选项。分次确认时小屏复验通过。常规机随后仍出现能读到 60 seconds 却无法列举下一档的错误。保留 [ZDCU 日志](../../../output/i18n-20261213/wave14/remote-zdcu/evidence/tests.log)。
2. [ZDCX](../../../output/i18n-20261213/wave14/review-zdcx/summary.json)改为实点相邻行。英语从 60 秒依次提交 45、30、60、90、120，每次重开核对上一档，并核对从 30 到 60 途中经过 45。英语通过。同包简中在同一次弹层中从 60 点到 90，再向下点一行，实际跳到 30，未进入后续语言切换。[操作日志](../../../output/i18n-20261213/wave14/remote-zdcx/evidence/tests.log)显示两次点按相对坐标均为 (0.50, 0.64)。
3. 在[原始屏幕录制](../../../output/i18n-20261213/wave64/280D/movies-x/D1C2C4B7-3AF2-4379-A64A-EA481E793534.mp4)约 24–31 秒检查滚轮，[抽帧](../../../output/i18n-20261213/wave64/280D/movies-x/inspect.png)显示第一次停在 90，第二次回到 30。[系统树](../../../output/i18n-20261213/wave14/review-zdcx/all/757DE014-6D0C-4D68-A5A0-957124DBF597.txt)也报 30。不能把这次跳值记成仅读值异常。原始证据无法单独证明由哪一帧定时刷新或系统内部行为触发。

## 本次实现和验收

[训练记录页](../../../CuePhys/Features/Training/Views/DrillRecordView.swift)通过 UIViewRepresentable 管理系统 UIPickerView，让滚轮在训练时间持续变化时沿用同一组选项。首次打开按本场秒数定位。选中行时沿用原有即时回写。只在语言变化时重载选项，并且只在语言变化或收到与上次读值不同的外部秒数时设置选中行。每档和训练页使用同一秒数格式。未改动总计时、每组计时、休息通知及用户默认偏好。

[界面用例](../../../CuePhysUITests/CueLanguageUITests.swift)保持原点按位置和每次动作后的精确值断言。依次验证同一次弹层里的 60 → 90 → 120、两次切语返回和重开。另测逐档提交、最长值、辅助字号及两张时间列的状态。前后采用相同测试文件，保持真实的训练计时。原生滚轮行的字号、VoiceOver 读音及旋钮手势另列。

## 小屏旧版的另一次失败

ZDCY · SE 第三代，iOS 17.0，375 pt。[1/2 通过](../../../output/i18n-20261213/wave14/review-zdcy/summary.json)。[最大辅助字号英语](../../../output/i18n-20261213/wave14/review-zdcy/lesson-restLongest-large-en.png)五档通过。繁中第二次打开时，页面已经显示 45 秒，弹层也正确选中 45 秒。[操作日志](../../../output/i18n-20261213/wave14/remote-zdcy/evidence/tests.log)表明，在发出下一次点按前，wheel.isHittable 为假。[末四秒录屏抽帧](../../../output/i18n-20261213/wave64/280D/record-y/inspect.png)和[原片](../../../output/i18n-20261213/wave64/280D/record-y/2F08508C-633D-4BEE-B125-290914AFF0B8.mp4)显示选中项保持 45 秒。该检查未通过，尚不能据此判断用户实际触摸的结果。

## 构建和检查范围

[快照与构建摘要](../../../output/i18n-20261213/wave64/280D/wheel-builds.json)按路径核对 4,983 个文件。ZDCX 与 ZDCY 同为 dd4ccb24eb，ZDCZ 与 ZDDA 同为 b7be2bfc84。前后只有 DrillRecordView.swift 变化。测试源码相同，保留原始命中、点按方向与中间值断言。

两次无签名 Release 模拟器构建均通过。对照[改滚轮前](../../../output/local-test-runs/b3b97e4b28f9423fb0d748168172f202/evidence/verified-files.json)和[修订后](../../../output/local-test-runs/60071e258654474a9a3512c1a9251ce1/evidence/verified-files.json)的六个应用文件，各自与对应的测试快照一致。[实包核验](../../../output/local-test-runs/60071e258654474a9a3512c1a9251ce1/evidence/language.json)显示主程序和实时活动扩展保持简中，试点文件 0 个，精讲原图 704 张，共 152,411,432 字节。未签名安装到真机，未发布。

[207 项离线检查](../../../output/i18n-20261213/wave64/280D/final-tests.log)通过。[文字检查](../../../output/i18n-20261213/wave64/280D/wheel-ui/summary.json)扫描 554 个文件，有 193 个直接展示候选和 107 个中文枚举原值。[调用检查](../../../output/i18n-20261213/wave64/280D/wheel-display/summary.json)共 755 处，58 处需逐项核对，未发现漏分工或过期说明。候选数不代表已通过目标语验收。

## 常规屏修订版

ZDCZ · iPhone 17 Pro，iOS 26.2，402 pt，模拟器。[4/4 通过](../../../output/i18n-20261213/wave14/review-zdcz/summary.json)，[20 对原图与控件树](../../../output/i18n-20261213/wave14/review-zdcz/index.html)。简中同一弹层从 60 点到 90，再到 120。最小化后，分别换成[繁中](../../../output/i18n-20261213/wave14/review-zdcz/lesson-restResumed-zh-Hant.png)和[英语](../../../output/i18n-20261213/wave14/review-zdcz/lesson-restResumed-en.png)返回，重开仍是 120 秒。[三语状态](../../../output/i18n-20261213/wave64/280D/zdcz-resume.json)显示每组计时和成功率保持关闭，相应列隐藏，球台仍收起。再次展开有回放按钮。

默认字号繁中和英语、最大辅助字号英语分别完成五档提交。复核[六张控件树的名称和选中值](../../../output/i18n-20261213/wave64/280D/zdcz-wheel.json)。[最大辅助字号](../../../output/i18n-20261213/wave14/review-zdcz/lesson-restLongest-large-en.png)的标题高 63.3 pt，确认按钮高 79.3 pt。系统滚轮行字仍小于标题。[返回训练页](../../../output/i18n-20261213/wave14/review-zdcz/lesson-restUpdated-large-en.png)的 120 和 seconds 分行，编辑按钮独立可点。[区域测量](../../../output/i18n-20261213/wave64/280D/zdcz-layout.json)。结果回传重连后核对[已传的 1,449 个文件](../../../output/i18n-20261213/wave64/276D/recovered-zdcz.json)，逐个一致，未重跑。

## 小屏修订版

ZDDA · iPhone SE 第三代，iOS 17.0，375 pt，模拟器。[5/5 通过](../../../output/i18n-20261213/wave14/review-zdda/summary.json)，[23 对原图与控件树](../../../output/i18n-20261213/wave14/review-zdda/index.html)。繁中默认字号在重开 45 秒后继续点选，完成全部五档。[同场训练](../../../output/i18n-20261213/wave64/280D/zdda-resume.json)在简中连续点到 120 秒，切到繁中、英语后保留秒数、两项关闭状态和收起的球台。与常规屏同一份代码。

最大辅助字号下，[简中](../../../output/i18n-20261213/wave14/review-zdda/lesson-restLongest-large-zh-Hans.png)、[繁中](../../../output/i18n-20261213/wave14/review-zdda/lesson-restLongest-large-zh-Hant.png)、[英语](../../../output/i18n-20261213/wave14/review-zdda/lesson-restLongest-large-en.png)逐档通过。三语标题高 63.5 pt，确认按钮高 79.5 pt。[八张控件树](../../../output/i18n-20261213/wave64/280D/zdda-wheel.json)的选项名称和起止读值与语言相符。返回后[英文标题和数值](../../../output/i18n-20261213/wave14/review-zdda/lesson-restUpdated-large-en.png)各分两行。滚动定位后，[标题距可视区上边缘 11.5 pt](../../../output/i18n-20261213/wave64/280D/zdda-layout.json)，数值没有与 Edit 重叠。系统行字与实听另验。

## 本轮汇总

- 最新同一快照的两台模拟器共 9 项通过，43 对截图与控件树。未在这个快照重跑其他业务。
- [ZDCM 至 ZDDA 逐次结果](../../../output/i18n-20261213/wave64/280D/results.tsv)共 47 次通过、11 次失败，含界面和单元测试。ZDCN 没有执行测试，不计次数。按同一方法、机型和系统取末次结果，[26 组均通过](../../../output/i18n-20261213/wave64/280D/summary.log)，涉及不同版本。
- [历次界面结果](../../../output/i18n-20261213/evidence.html)按同一口径汇总，最近一次通过 343/344 组。[4C 旧基线](WAVE196.md)保留失败。界面结果索引和[英文页面中文线索](../../../output/i18n-20261213/english-labels.html)分别通过[检索与链接测试](../../../output/i18n-20261213/wave64/276D/index-test.log)及[定位与布局测试](../../../output/i18n-20261213/wave64/276D/labels-final.log)。
- [56 个主批](../../../output/i18n-20261213/wave64/276D/current/matrix.tsv)中 53 批有局部界面实测，1 批有局部单元测试，2 批只有静态核查。各批结论不能合并视作同包验收。M1 仍需[首课独立试读及教练核对](HUMAN-ACCEPTANCE.md)，先不扩大接入。
