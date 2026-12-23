# iPad 三语横屏点选与恢复竖屏

[上次实测](WAVE438.md)在 iPad A16 模拟器上完成竖屏三语手选和英文转向。此次使用同机型和系统，在横屏分别点选简中、繁中和英文，转回竖屏核对。每次测量真实窗口，检查原生标题、四行文案、唯一选中、命中能力及至少 44 pt 高度，继续执行重启、恢复跟随系统和地区偏好列表。

[冻结范围](../../../output/i18n-20261213/wave64/444D/prepare-zdgp.log)与 ZDGO 相比仅语言界面测试和测试规则不同。只运行一项受影响的方法。无效旧偏好的独立方法沿用 ZDGL。

## 同机型复测条件

[本机设备清单](../../../output/i18n-20261213/wave64/444D/local-inventory.log)显示 iOS 17.0 的第三代 SE 正在人工评审，没有可用的第二代 SE。[远端在留现场](../../../output/i18n-20261213/wave64/444D/retained-se.log)中两款各有两个失败设备。按台账最早到期时间，第三代为 12 月 23 日 12:04，第二代为 12 月 24 日 14:26。到期仍须重新查实际占用与保护状态。没有借用、重置或解除保护。待测方法如下。

- 第三代 SE 的 [TwoBallPracticeUITests](WAVE400.md) 中 test2DFreeFlow 与 testFixedPositionInAllLanguages。
- 第二代 SE 的 [TheoryRoutineLanguageUITests](WAVE442.md) 中 testTraditionalFlowStepsAndRiskTable。

## 实测结果

[ZDGP 逐项结果](../../../output/i18n-20261213/wave14/review-zdgp/tests.json)为 iPad A16、iPadOS 26.2 模拟器，1/1 通过，未跳过。实际横屏 1180 × 820 pt，恢复竖屏 820 × 1180 pt。三次横屏选择后都保持原选择转回竖屏。四项行高均为 74 pt，未超出窗口。左上角只显示箭头，返回按钮名称按上级页面读取。

| 横屏选择 | 恢复竖屏 | 标题 | 返回名称 |
|---|---|---|---|
| [简体中文](../../../output/i18n-20261213/wave14/review-zdgp/language-zh-Hans-wide.png) | [简体中文](../../../output/i18n-20261213/wave14/review-zdgp/language-zh-Hans-device-restored.png) | 语言 | 通用设置 |
| [繁體中文](../../../output/i18n-20261213/wave14/review-zdgp/language-zh-Hant-wide.png) | [繁體中文](../../../output/i18n-20261213/wave14/review-zdgp/language-zh-Hant-device-restored.png) | 語言 | 一般設定 |
| [English](../../../output/i18n-20261213/wave14/review-zdgp/language-en-wide.png) | [English](../../../output/i18n-20261213/wave14/review-zdgp/language-en-device-restored.png) | Language | General |

重启后保留英文。切回跟随系统后，启动语言列表依次设置为台湾繁中、香港繁中、英语、法语优先后接台湾繁中和英语，分别显示繁中、繁中、英语、繁中。地区未变更。未在真机系统设置中切换地区。此项不覆盖分屏、辅助大字号及真人朗读。

- [本次 16 帧原图与控件树](../../../output/i18n-20261213/wave14/review-zdgp/index.html) · [逐帧行位置](../../../output/i18n-20261213/wave64/444D/zdgp-screens.tsv) · [三种尺寸原图](../../../output/i18n-20261213/wave64/444D/screens.html) · [局部审查](../../ui-reviews/UR-20261217-i18n-settings-pad.md)。三种尺寸采用不同批次，逐帧来源和版本见[22 对原件](../../../output/i18n-20261213/wave64/444D/screens.tsv)。[四种浏览宽度](../../../output/i18n-20261213/wave64/444D/gallery.log)覆盖语言页和清台对照图。
- [56 批追踪](../../../output/i18n-20261213/wave64/444D/current/matrix.tsv) · [跨批验收](../../../output/i18n-20261213/wave64/444D/refresh.log) · [检索复核](../../../output/i18n-20261213/wave64/444D/filter.log)。259 批 213 个源码快照，1,002 条 UI 结果中保留 177 条历史失败。按方法、机型和系统分组，453 组中 450 组最近通过。三项同机型复测条件见上。
- [原始包](../../../output/i18n-20261213/wave14/remote-zdgp/fetch-verification.json)含 119 份已核文件。[复核两份源码](../../../output/i18n-20261213/wave64/444D/returned-zdgp.log)各 4,998 项后归还临时工作目录，冻结源码、报告和原始包保留。
