# D5保存慢样本：已有记录的阶段分析

12-11后续：已按本页建议完成一次两侧[保存分段诊断](D5-SAVE-STAGES-20261211.md)，实际保存函数耗时较短，旧候选慢样本未复现，等待来源仍未定位。下文12份旧样本与分析边界保持，不混入新诊断原值。

2026-12-10。接用户“继续吧”，只分析已归档的A1/B1、A2/B2、A3/B3保存记录及对应冻结源码。本次没有启动App、追加第四轮、重放业务验收或修改生产代码；原[三轮结论](ROUND-CLOSEOUT-20261210.md)和全部失败保持。

**差异已缩小到点击事件之后的区间，尚未定位到某个App函数或磁盘操作。** 第一次保存的三个候选窗口都偏慢，B3第二次保存也偏慢；相应的额外间隔主要落在XCTest开始等待App空闲之后、读取采样回执之前。这个区间还包含点击返回、stop命令处理及回执确认，不能全部算成XCTest空闲等待，也不能全部算成保存逻辑。不能扣除这段时间后另报“校正提速”。

## 原件与提取边界

复用六次Release作业seq914/915、929/928、932/933的导出件，每次两次保存，共12个样本。环境仍是Mac mini上的iPhone17Pro/iOS26.2模拟器。

- [提取脚本](../../../output/performance-wave1-20261209/native-save-existing-evidence-r1/extract.py)仅读取既有activities、metrics、12份原始回执及冻结源码，不调用构建、测试或设备命令。
- [12行完整结果及来源SHA](../../../output/performance-wave1-20261209/native-save-existing-evidence-r1/EXTRACTED.json)保留原始wall/CPU、活动起点间隔、runID、附件路径/哈希、夹具规模及方向/QoS标记。每次点击按紧随其后的具名附件绑定对应保存回执；12份回执SHA和action原值与已有metrics匹配。
- XCTest导出只有`startTime`，没有活动结束时间。因此下文是**两个记录起点之间的间隔**，不是某个活动的独占耗时。App的wall来自单调时钟，XCTest活动使用时间戳；这里只比较各自的时长，不做绝对时钟对齐。
- 不依赖可变cleanup元数据，不重新验收旧证据包。取数使用冻结before/after源码，不把当前工作区其它任务的改动纳入结论。

## 12个保存窗口

单位毫秒。A为原版、B为候选，数字为轮次；“前段”是Tap起点→事件合成后`Wait for App to idle`起点；“后段”是该idle起点→`g4.native.receipt`查找起点。后段不是单独的磁盘写入或等待时长。CPU列为窗口内整个目标进程／主线程的累计时间。

| 轮次 | 第几次保存 | App action wall | 前段 | 后段 | 进程CPU／主线程CPU |
|---|---:|---:|---:|---:|---:|
| A1 | 1 | 1853.899 | 451 | 1409 | 539.120／434.805 |
| B1 | 1 | 2079.646 | 451 | 1635 | 527.281／423.753 |
| A2 | 1 | 1834.045 | 457 | 1382 | 555.747／447.711 |
| B2 | 1 | 2019.775 | 446 | 1580 | 508.274／411.231 |
| A3 | 1 | 1834.600 | 455 | 1383 | 562.277／452.684 |
| B3 | 1 | 2055.832 | 453 | 1606 | 520.946／423.884 |
| A1 | 2 | 923.918 | 459 | 465 | 448.293／369.188 |
| B1 | 2 | 909.839 | 456 | 454 | 406.401／341.078 |
| A2 | 2 | 914.531 | 453 | 462 | 440.015／367.064 |
| B2 | 2 | 908.081 | 451 | 458 | 426.703／355.730 |
| A3 | 2 | 903.193 | 451 | 453 | 403.845／335.629 |
| B3 | 2 | 1817.032 | 446 | 1375 | 516.881／414.868 |

第一次保存，候选wall相对同轮原版分别增加225.747、185.730、221.232ms；前段差值为0、−11、−2ms，后段增加226、198、223ms。B3第二次保存wall比A3增加913.839ms，前段少5ms，后段增加922ms。这支持把后续定位重点放在事件发送后的响应和同步过程；两套时钟、采样边界不同，不能要求两组差值精确相等。

前段在12份记录中均为446–459ms，未出现与慢样本相应的增长。第一次保存候选的CPU原值均低于同轮原版，但wall更高；B3第二次保存CPU也升高。现有CPU累计值不能说明最长主线程阻塞，也不足以单独证明I/O、锁或调度是原因。

所有12个后段内都有`Interface orientation changed to Portrait`标记。第一次保存的六个后段内都有同一类高QoS线程等待低QoS线程的警告，第二次保存均无该标记。这是两侧共有线索，不能因为有警告就认定候选引入优先级反转，也不能因两侧都有便认定成本相同；这里没有线程栈或对应阻塞持续时间。方向变化标记也不等于保存完成或画面就绪。

## 这个窗口究竟包含什么

对应冻结源：[原生测试](../../../output/performance-wave1-20261209/g4-native-after-r10-source/source/CuePhysUITests/G4NativeContinuousUITests.swift)、[采样器](../../../output/performance-wave1-20261209/g4-native-after-r10-source/source/CuePhys/App/G4NativeMeasurement.swift)。

1. 测试先准备保存弹窗、输入名称并确认按钮可用，然后`start → savePoint.tap() → stop → receipt`（测试97–110、354–407行）。名称输入及窗口外就绪检查不是此次保存action的一部分。
2. App收到stop后先读action结束值，再取状态、发布回执并确认命令（采样器65–113行）。D5用普通stop，不运行stopPreview的20ms轮询。点击后的XCTest同步及stop送达前的过程会落在action中；结束读数之后的状态快照、发布与ack不在action内，但包含在“后段”起点间隔中。现有导出不能再把这些阶段精确拆开。
3. 回执UI查找→附件记录还花了1080–1119ms，发生在stop确认之后，**不在action wall中**。不能用这约1.1秒解释表中的保存wall增长。

保存按钮也不是只做文件写入。[球形页面](../../../output/performance-wave1-20261209/g4-native-after-r10-source/source/CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift)224–235行在`library.save`成功后调用编辑器的`onDismiss`，顶层将active清空并回到选择页；选择页有`onAppear`/变更通知加载（17–25、107–108行）。[Library](../../../output/performance-wave1-20261209/g4-native-after-r10-source/source/CuePhys/Features/CustomFormationPractice/CustomFormationLibrary.swift)164–188行将保存交给repository并发布同步通知；[Store](../../../output/performance-wave1-20261209/g4-native-after-r10-source/source/CuePhys/Data/Services/CustomFormationStore.swift)163–261行包含读档、解码、校验、编码、原子写入及变更通知。

因此此操作还涉及退出编辑球桌、返回列表及相关生命周期。源代码只能说明这些路径可参与，不能用它推算本轮各路径的执行次数或占时。[Session](../../../output/performance-wave1-20261209/g4-native-after-r10-source/source/CuePhys/Features/CustomFormationPractice/CustomFormationSession.swift)128–145行对编辑器跳过练习进度保存；12个回执的前后`progressFiles`均为空，不应将此次慢窗口泛化为练习进度持久化问题。[FreePlay退出处理](../../../output/performance-wave1-20261209/g4-native-after-r10-source/source/CuePhys/Features/PositionPlay/Views/FreePlayView.swift)705–736行还包含交互/预览取消等生命周期工作，当前没有这些工作的分段耗时。

## D5计算量收益和这组原生样本的关系

12个窗口前后均为**1个模板、1条元数据、1条pending**。这与[固定工作量测试](G4-R5-RESULT.md)的100模板/150元数据不同：原生场景覆盖复制、两次保存、重入和数据保持，但没有形成大量成员查询的工作量。

D5实际改动是复用校验中已创建的ID集合，把元数据的模板成员判断从线性扫描换成Set查询，继续保留读写、校验和通知。T=M=1时，原路径每次成员判断最多只检查一个模板，减少扫描的规模收益很小；不能把大样本计算收益套到此处，也不能据此解释约200ms或900ms差异。测试安装的是本批组合候选，亦不是D5单因素的整App归因实验。

## 当前结论与最小后续

本次完成了已有慢样本的阶段定位，**没有证明整页提速，也没有证明候选保存算法回归或慢样本只是测试噪声**。D5三对严格业务等价的既有通过继续有效；原生性能效果待验、慢样本和其它G4/G5缺口保持。

若后续选择继续定位这个问题，最小有区分力的动作是在受控诊断副本中区分“保存处理入口→repository返回→退出编辑／列表就绪”，并记录对应的主线程等待来源；仅再跑相同黑盒第四轮不能回答当前问题。先确定需要的阶段证据，再做一次针对性采集，不重跑已通过的计算、固定输入等价和画面对照。本段是后续建议，本次没有实施诊断改动或启动采集。
