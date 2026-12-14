# R1b 设置预览补验 r2

2026-12-10。原版seq917与候选seq918各实际1通过/0失败/0跳过；原件、开关行为与自然绘制完成后的实图均已审核，**P19/P23限定消费者配对通过**。不代表整批、G4或真机性能通过。

## 为什么修订测试

[seq916原失败](R1B-PREVIEW-NATIVE-R1.md)永久保留：旧测试实际请求点击颗星开关，却没有确认off就terminate，重启后隐藏断言失败。原录屏的有限时点和终态缺键不能独自归因。r2仅明确原测试已有的“先关闭、再重启仍关闭”前置，不修改App偏好、渲染或生产代码。

任务UITest现在检查开关唯一/启用/完整位于实际滚动视口内，保留最多4次准备滚动；点前记录实际值、AX、PNG，仍只有一次原生tap。最多5秒等实际off，失败先保存三证据再assert，成功才按原流程重启。重启后再次记录并要求off，然后继续原P23断言与帧观察。无sleep、重复tap、直接UserDefaults赋值、强制render或容差调整。新取样时序含这段前置，不能与r1原时点混称同协议，也不用于性能收益测量。

P19/P23、其他选择/排序/持久化断言、原十截图和原被动帧观察均逐字保持。三组开关证据新增9附件，全程成功才预期33=19 PNG+14文本；失败按实际前缀记录。

## 源码、复核和执行

主控完整读[准备报告](../../../output/performance-wave1-20261209/r1b-preview-toggle-r2-preparation/README.md)、替换段及diff，核29件封存清单（`da26b059…b31ac`），精确逆向恢复原r1 UI文件。作者parse及SDK类型检查exit0；首个XCTest搜索路径错误仍留存，不冒称完整App构建。

主控使用独立CoW inode复制各自r1完整源，每侧4916文件，仅替换`CuePhysUITests/TableStyleUITests.swift`。全部其他路径字节和执行位等于对应父源，两个新包全树仍仅差原批准的12个生产文件；原App观察器和正常宿主不变。完整身份与执行命令在[本轮目录](../../../output/performance-wave1-20261209/r1b-preview-native-r2/SOURCES.json)。

| 侧 | snapshot | 状态 |
|---|---|---|
| 原版 | `49a9c3ddd96e28a98a4861ff04c19b04554e8062f5ef0981056980b473e68cf3` | `perf-wave1-r1b-preview-before-20261210-r2`，seq917原生1/0/0，原件及限定画面通过 |
| 候选 | `c34df0a28ca09341152a0973ac3f1dee4aaf8ef1a5b12426eb7871099c314690` | `perf-wave1-r1b-preview-after-20261210-r2`，seq918原生1/0/0，限定配对通过 |

沿原标准86ff队列引擎、iPad mini6/iOS17横屏、同一个TableStyle方法。原版实际终态、原始包、输入off/重启off和目标自然帧及实图均需逐项审核，再决定候选。先前seq916已精确收尾，其他受保护设备及两份G4源锚保留。局部球桌合同沿r1 TP01/03/19/20/27/29/30/35/36判定，不增加产品功能或页面例外。

## 原版seq917实际复核

标准fetch互证117件原始证据及worker/job，clone后summary/tests/attachments导出均exit0。实际33附件=19PNG+14文本，无runtimeWarnings；设备租约无残留、临时设备登记deleted。

- 颗星实际value为1→0→0，开关及容器均唯一，实际完整frame在window/nav以下视口内。主控亲看三张开关PNG：点前开启，点后关闭，重启仍关闭。
- P19原截图和before-ready截图同SHA、仍绿；当时raw为generation2、9事件，已will-render但没有completed。after-ready有第10条matched did-render，ready/after-ready同SHA且已蓝。状态安装和该次绘制完成确实分阶段；有限时点不证明旧run的唯一成因或帧间行为。
- P23两次raw均generation1完整、12事件，同nonce、新PID；四张目标PNG同SHA，标准炭灰桌/赛事蓝/极简赛事保持且颗星已隐藏。主控亲看每个唯一图像组的代表，总计6份不同PNG，经SHA覆盖这11张目标/开关PNG，不冒称逐张打开全部33附件。

[帧和开关原值复核](../../../output/performance-wave1-20261209/r1b-preview-native-r2/before-review/OBSERVATION-CHECK.json)，[逐图和单侧结论](../../../output/performance-wave1-20261209/r1b-preview-native-r2/before-review/VISUAL-AND-SIDE-REVIEW.json)。主控临时检查曾误要求before-ready已有completed、误把PNG存储宽高当原生窗口方向，两次检查失败分别保留；修订为既有观察合同及实际AX窗口几何，没有改变测试断言、原件或App。单侧通过不关闭配对/G4/G5。

seq917已通过canonical complete及精确cleanup收尾。回读确认其build/source消失，A1与seq913两份G4源锚仍在；候选提交前队列无queued/running，远端可用17,293,594,624字节。[清理回执](../../../output/performance-wave1-20261209/r1b-preview-native-r2/before-close/apply.stdout)与[回读](../../../output/performance-wave1-20261209/r1b-preview-native-r2/after-pre-submit.stdout)保留。


## 候选seq918与配对结论

候选build/test均exit0，同一方法实际1/0/0，无runtimeWarnings。canonical fetch互证113件原始证据及worker/job；独立副本导出33附件（19PNG/14文本），原件前后SHA/bytes保持。117/113是两侧实际归档文件数，均完整，不为凑数增删；方法附件数均为33。

- 两侧颗星三阶段全部原始字段相同：1→0→0，唯一/启用/可点击、实际frame/viewport相同；候选三张实图亦分别显示开、关、重启后关。
- 候选P19两份raw均generation2、16事件，已匹配自然will/did-render；四张目标PNG同SHA且蓝。P23均generation1、6事件，新PID保持同nonce；四图同SHA，蓝色台呢/标准炭灰桌/极简赛事及隐藏颗星正确。
- 主控直接查看候选5份唯一PNG（按SHA覆盖11张目标/开关图），并重新打开原版P19/P23完成帧并排观察，构图、配色、颗星状态未见变化。状态栏时间不同，不声称跨侧逐像素相同。第一次工具输出省略了候选P23，已单独重新打开并实际审阅，未把省略图计作已看。
- 早期P19原版仍绿、候选已蓝，原版当时未有current completed，候选已有；原始早期图与事件均保留。自然绘制完成后的目标画面相符，不能由这一次先后差异推出响应延迟/FPS收益，也不证明取样间无闪烁。

[候选原值核验](../../../output/performance-wave1-20261209/r1b-preview-native-r2/after-review/OBSERVATION-CHECK.json)、[候选逐图记录](../../../output/performance-wave1-20261209/r1b-preview-native-r2/after-review/VISUAL-AND-SIDE-REVIEW.json)、[限定配对结果](../../../output/performance-wave1-20261209/r1b-preview-native-r2/PAIRED-REVIEW.json)。此次关闭设置预览P19/P23所选消费者缺口，保留seq916原失败；R1b分配/资源及全批其它未决项不由此关闭。

候选原件核验后也已canonical complete及精确cleanup。实际回读确认seq918的build/source已回收，临时设备已删除且simctl中不存在；A1/seq913两个源锚及三台既有Booted设备保留。必要证据/job/worker与本地原包不删。[候选收尾回读](../../../output/performance-wave1-20261209/r1b-preview-native-r2/after-close/readback.stdout)。
