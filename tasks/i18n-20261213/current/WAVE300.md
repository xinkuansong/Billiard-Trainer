# 每日清台的犯规提示与白色虚线

2026-12-16 · F2 · [三语提示队列](WAVE294.md) · [既有三球提示处理](WAVE152.md)

[常规屏英语原图](../../../output/i18n-20261213/wave14/review-zddo/language-daily-scratch-en-returned.png)里，浅色的预测虚线经过 Visit over。仅核对读屏树和文字框，无法判断两者叠在一起能否看清。已用[每日清台入口](../../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift)显式开启[短提示的字形阴影](../../../CuePhys/Core/Components/BTToast.swift)，参数沿用三球结果。不开启时仍用原样式。保留图标、字号、位置、透明背景、队列时间和轨迹。未改物理、投影或训练规则。

[与上次送测的差异](../../../output/i18n-20261213/wave64/294D/contrast-delta.json)为两个 App 文件和测试规则文档。[213 项事件检查](../../../output/i18n-20261213/wave64/294D/terms-s.log)通过。对照方法为同型号、同语言、同一母球落袋场景，核对桌面、文字、击球和回放按钮的坐标和名称。视觉上要能区分字形与虚线。模拟器时钟和实时帧率按拍摄时刻保留，不能用整图哈希相同作为条件。

TP02、07、09 继承桌面与提示槽的尺寸、字号及操作，TP24 按业务调整文字边缘对比度，TP26 继承事件与存储语义，TP35、36 分列原图、测试、实听与人工复核。只检查本次静态裁决，其他视角和球形仍按场景复核。

[最新 Release](../../../output/local-test-runs/20c66e14864f42ec9d64fea0ace77a40/evidence/build.log)成功。[包内核验](../../../output/local-test-runs/20c66e14864f42ec9d64fea0ace77a40/evidence/language.json)检查主包和扩展，简中、0 份试点文件、704 张图，另有 74 张缩略图。12 份相关 App 源码与本地编译输入匹配，远端含 3 份测试源码，见[源码对照](../../../output/i18n-20261213/wave64/294D/contrast-proof.json)。[本机回执](../../../output/i18n-20261213/wave64/294D/release-contrast.log)显示本次临时构建目录已归还。

## 两种屏幕的原生结果

[SE 3 英语与繁中](../../../output/i18n-20261213/wave14/review-zddr/index.html)、[17 Pro 三语](../../../output/i18n-20261213/wave14/review-zddt/index.html)分别通过。两批中间仅[UI 测试文件](../../../output/i18n-20261213/wave64/294D/settled-delta.json)有变化，调整的是翻袋、解球拍摄时机。每日清台操作和 App 代码相同。固定局覆盖弱开球处理、母球落袋、最后一球和再开局。五组[文字和位置核对](../../../output/i18n-20261213/wave64/294D/contrast.log)相同，装饰图标没有单列为第二条消息。

放大对照取自原生截图，左侧为原显示，右侧为增强后。虚线仍经过提示区。英文 Visit、繁中「這次上手」和简中「本次上手」近旁的字形边缘更清楚，不改变行数。真机在室外光线下的主观易读程度、VoiceOver 实听及其他球形未由这些画面覆盖。

- [SE 3 两语局部对照](../../../output/i18n-20261213/wave64/294D/compare-zddr.png)
- [17 Pro 三语局部对照](../../../output/i18n-20261213/wave64/294D/compare-zddt.png)
