# 三语分组、清空取消与历史复测

2026-12-21 · [首轮 ZDIT](WAVE572.md)在 iPhone 16 模拟器、iOS 26.2（23C54）跑了 26 项，23 项通过，3 项停在清空确认。修后沿用相同机型与系统，保留每轮结果。使用受管临时设备，不是同一台设备实例。

ZDIV 对[冻结清单](../../../output/product-handbook/resolution/w572/manifest-zdiv.json)的 5,192 份文件执行[指定的 12 项](../../../output/product-handbook/resolution/w572/selectors-zdiv)。[实际 12 通过、0 失败、0 跳过](../../../output/product-handbook/resolution/w572/verified-zdiv.json)，实际方法与指定清单一致，含上次失败的三项。App 和扩展的 2,940 个文件前后指纹一致。回传中断后续传成功，[1,944 项逐文件校验](../../product-handbook/resolution/retest-review/methods.txt)通过。ZDIV 的 12 项属于定向复测，不能把旧结果拼成一个同版全量结果。

三语清空框都能从系统外侧关闭，取消后在桌球数不变、可继续击球，均走到[扎杆与跳球历史](../../../output/product-handbook/resolution/w572/hists.jpg)。三语首启共 18 屏，按钮的辅助功能标签已去掉装饰箭头。另核今日安排、同名模板、分享预览返回和切语后保存重试。未做真机读屏或对外分享。详见[132 张 PNG 附件](../../../output/product-handbook/resolution/w572/index.html)。

[统计分组展开态](../../../output/product-handbook/resolution/w572/group.jpg)简中、繁中、英语均完整，英文两行显示至 Assistance unknown。收起后选中值、重开勾选及恢复最新分组断言通过。但首批选中行从 761 到 805 pt，底栏从 769 pt 开始，重叠 36 pt，只露 8 pt。当时的图不能证明选中标题完整显示。[复测前检查](../../product-handbook/resolution/retest-review/viewport.py)比较原图摘要与控件边界。

[补拍清单](../../../output/product-handbook/resolution/w572/zdiw/freeze.log)只改 CueLanguageUITests.swift，截图前将选中行滚入正文可视区，再核对选中值。其余 5,191 个输入一致。测试文件已通过[本机 iOS SDK 类型检查](../../product-handbook/resolution/retest-review/typecheck.log)。ZDIW 在同型号和系统上复跑[三个统计用例](../../../output/product-handbook/resolution/w572/zdiw/verified-zdiw.json)，3 项通过，0 失败，0 跳过。已核[三语选中态](../../../output/product-handbook/resolution/w572/zdiw/groups.png)与[原图](../../../output/product-handbook/resolution/w572/zdiw/index.html)。三张选中行从 636 到 680 pt，底栏从 769 pt 开始，[重叠降至 0](../../product-handbook/resolution/retest-review/overlap.txt)。简中、繁中各一行，英语两行，均完整。滚动只改变截图位置，未改 App。

补拍包内 App 和扩展共 2,940 个文件在本轮前后指纹一致。已[独立核对](../../product-handbook/resolution/retest-review/retake.txt)本轮回传 140 项内容和方法。两轮构建各自留档，不推定二进制相同。见[执行、归还与复核记录](../../product-handbook/resolution/w572/REPORT.md)。本次不覆盖正式候选、实际升级、其他设备或真机辅助功能。
