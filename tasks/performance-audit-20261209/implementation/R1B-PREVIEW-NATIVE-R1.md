# R1b 设置预览补验 r1

2026-12-10。原版seq916构建通过，原生方法0通过/1失败/0跳过；失败于重启后的“颗星参考点隐藏”原断言。**P19单侧已有自然帧及蓝色实图证据，P23观察未到达，配对未关闭。** 主生产仍是integrated-r11的12文件范围。

## 问题与范围

root本轮逐张打开旧P19/P23四张原PNG，与[原报告](UI-IPAD17-R5-R6-PAIRED.md)一致：P19两侧赛事蓝选中且搭配文字为蓝，画面仍绿；P23原版预览为空，候选已有完整炭灰桌、蓝呢和球房。这些原时点保留，不能将加载阶段不同直接归为稳定回归。

正常`AppearanceCombinationPreview.updateUIView`先装桌/台呢/球房、写AX，随后请求显示；旧测试只核AX就截图，没有核该安装代次的正常绘制完成。新任务副本仅增加被动观察，原调用顺序、机位、AA、按需渲染和原十张截图均保持。正常will/didRender回调配对只证明场景绘制经过该代次，不证明物理屏幕呈现；最后仍须看实际屏幕PNG。

唯一方法为`CuePhysUITests/TableStyleUITests/testAppearanceCombinationAcrossSettingsPages`，沿原Pad mini6/iOS17横屏路径，两侧都使用相同测试。目标为选赛事蓝后的台呢页、终止/重启后的组合恢复。每个目标保留原截图，再附before-ready、after-ready-check和成功ready有限时点；原始value、AX及事件前缀一并留存。最多10秒等正常帧，没有额外刷新、重复点击或任意延时。失败先留证，不能以只通过一侧关闭配对。

## 局部合同

| 条款 | 判定与检查 |
|---|---|
| TP01/03 | 继承既有设置入口；横屏须以实际window确认，沿用旧Pad场景，不外推Phone及其它方向 |
| TP19/20/27 | 继承原外观选项、选择标记和持久恢复；原页面选择/排序/重启断言保持 |
| TP29/30 | 继承原资源、材质、机位及按需渲染；只观察自然回调，不用持续绘制或离屏snapshot掩盖更新问题 |
| TP35/36 | 原时点、原失败和限定证据边界保留；构建/原生状态/实际画面/真机表现分别报告 |

本次是既有R1b消费者的局部补验，其他条款沿[首轮消费者合同](CONSUMER-VALIDATION.md)及原页面规范，不新增交互能力或改产品设计。

## 已完成验证

[准备包](../../../output/performance-wave1-20261209/r1b-preview-observer-r1-preparation/README.md)的两个overlay经逐字逆向还原，主控复核59件清单、2份主原件及完整patch。作者与主控各23项纯Foundation事件/消费者测试通过；作者本机SDK类型检查通过，边界stub和首次配置失败均留存。这不替代全App构建及iOS17正常回调验证。[主控结果](../../../output/performance-wave1-20261209/r1b-preview-observer-r1-root-review/RESULT.json)。

完整源以原Pad实际正常宿主为共同基底，候选精确接入r11十二生产文件；不复用硬替换bootstrap的G4 native宿主。只在主控完整身份复核后交标准Mac mini队列。提交前已只读确认Xcode26.2、iOS17可用、无queued/running任务；既有三台受保护设备保持。实际结果如下。

成功时预计每侧24附件（16 PNG、8文本），以实际到达数量为准；有限截图序列不证明帧间无闪烁。该观察器增加的账本和AX成本使本轮只用于功能/视觉诊断，不加入正式G4计时三轮。

## 完整源码与执行

主控独立核[双侧源准备](../../../output/performance-wave1-20261209/r1b-preview-sources-r1-preparation/README.md)19件清单，并执行只读全包校验：两侧各4916文件、3003资源一致，全树仅12项批准生产差异；4个观察补丁实例精确逆向恢复，候选其余全部生产匹配r11。原测试宿主、工程、Debug fixture及旧辅助测试范围已逐项列明。

原版snapshot `570094fa…1cae7`，候选`872081a2…513de`；精确身份和唯一selector在[执行计划](../../../output/performance-wave1-20261209/r1b-preview-sources-r1-preparation/EXECUTION-PLAN.json)。标准86ff引擎的原版job `perf-wave1-r1b-preview-before-20261210-r1` 已入队seq916，submit exit0并进入build-for-testing。候选未提交，待原版实际结果检查后继续。[主控准入](../../../output/performance-wave1-20261209/r1b-preview-native-r1/ADMISSION.json)。

## seq916实际失败与有限结论

标准回传exit0，1395件远端原始证据及worker/job身份互证归档；只对独立clone运行xcresulttool，summary、tests、attachments三个导出命令均exit0。[原始包](../../../output/performance-wave1-20261209/r1b-preview-native-r1/before-packet/job.json)，[实际摘要](../../../output/performance-wave1-20261209/r1b-preview-native-r1/before-review/summary.stdout)。实际iPad mini6/iOS17.0/21A328，唯一方法失败，无runtimeWarnings。用户附件实际15件=11 PNG+4文本，另有框架UI快照、输入事件及失败录屏；不能填成成功预期24件。

P19的两次raw值完全一致：PID63710、同previewID/nonce、generation2、连续10事件无溢出，install-end之后will/did同timeBits匹配。主控逐张查看原时点、before-ready、after-ready-check、ready四张PNG，均为完整标准炭灰桌、赛事蓝台呢、极简赛事球房，蓝色选中，颗星仍显示。[解码和图像身份](../../../output/performance-wave1-20261209/r1b-preview-native-r1/before-review/P19-ROOT-REVIEW.json)。这说明本次原版在这些有限时点显示正确；不证明旧绿图原因、连续无闪烁或候选等价。

之后t46.21实际发出`Tap settings.tableSights Switch`，t46.55立即terminate；旧流程没有tap后value=0断言或截图。重启后原组合的球房/球桌/台呢断言已过，“颗星参考点隐藏”失败，因continueAfterFailure=false，P23原截图和新增观察均未执行。不能把它记作P23渲染超时，也不能直接定为持久化bug。源码开关直绑UserPreferences、didSet写showsTableSights.v1、初始化读Bool；本次launch参数未发现重置此键的路径。需结合原输入快照/失败录屏核实际点击，并在任务测试中明确开关前后状态，保留当前失败和所有原断言。候选r1暂不提交。

主控只读检查本任务已Shutdown模拟器的App偏好：通过container metadata精确匹配bundle，`showsTableSights.v1`缺键，另三个外观键保持tournamentBlue/charcoal/tournament；[记录](../../../output/performance-wave1-20261209/r1b-preview-native-r1/before-review/shutdown-preferences.stdout)。首次simctl取container返回149，未因此启动设备；随后仅从已知本任务dataPath读取四个键。终态缺键不能单独证明点击未生效或持久化失败的唯一原因。后续r2只修任务测试的输入前置和失败证据，不改产品开关。

seq916原件完成标准互证归档后，该任务临时设备已按lifecycle明确retire/精确cleanup删除；job经complete与精确cleanup释放build/source及无引用快照，原evidence/job/worker保留。[收尾记录](../../../output/performance-wave1-20261209/r1b-preview-native-r1/before-close/readback.stdout)。A1、seq913源锚与其他受保护设备不受影响。
