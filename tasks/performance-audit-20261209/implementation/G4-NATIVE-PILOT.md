# G4 原生 Release 流程准备

> 当前更新：r6 bootstrap实际1/0/0及严格单侧业务通过；四流程seq900实际终态failed，实时方法1通过/3失败，已归档1340证据SHA，最终xcresult/严格业务核验中。首次启动与每日undo前提分开诊断，尚未开展三轮。旧失败与所有断言保留。


2026-12-09；已完成任务副本与封存，**尚未提交、App构建或执行**。先用单项bootstrap证明真实Root、合成身份与跨进程测量可用，通过后再执行四个页面流程；不让同一bootstrap失败重复四次。

两侧保留完整Root/MainTab/原生页面及资源，只有4个既有任务入口（App、SubscriptionManager.shared、APIClient.shared、FreePlay弱VM登记）和4个新增任务Swift。正式工程/生产入口不改。任务Release为-O及G4_NATIVE_UI，不开DEBUG；固定合成bundle与内存训练库，现成AuthState注入fake backend、真实同账号权益判定，关闭合成账号云同步；专用HTTP transport失败闭合并记录尝试数。初次队列无参数启动也不会打开正式训练库。数据种子先save再独立context逐字段初验，后续读取不刷新/保存可能dirty的原context。

bootstrap实际通过后，四流程拟执行：每日正式恢复→3D调向/力度/打点/镜头/临时俯视/出杆与台呢往返；计划/目标与心得编辑搜索；官方课/模板/动作库加入安排及历史来源真实回放；自定义球形真实复制/两次保存/退出重入。保留原输入、成绩、payload、元数据与文件关系断言。每个方法当前均0执行。

## 身份与审查

- 原版 `c837afa2d8edf9ef350b2ba43876c40f2ac61b71b07c771544e08971937e017e`，候选 `f568b9fdf23fc9ff25277750ec8d5b15865d72ac2df548dab42b606255b060a9`。
- 两侧各4920文件，12个生产源分别为c9a原文/当前r2以来候选，其余4908逐字及执行位相同；共同来源为e430bc7f…冻结快照。主控全文读四个新Swift、生成器、四入口差异及边界，独立queue.verify通过。
- 两侧工程生成与相关Swift parse通过；单个UITest以本机SDK27.1类型检查通过，不替代Mac mini Xcode26.2的完整App/测试构建。
- 持久recipe与完整文档：`output/performance-wave1-20261209/g4-native-r1-recipe/`；源差异和身份：`g4-native-r1-FREEZE.json`。recipe manifest SHA `2772e7dfe9687866d09a96e24ae315e606d2488b31bcdb28d6a297cc0fdf7441`。

## 计量限制

App内分别取wall、进程CPU、主线程CPU与resident/footprint前后值。start不发布UI更新；停止读时钟/CPU之后才读取完整业务状态与编码receipt。手势内没有测试主动截图/AX轮询；XCTest手势自身的系统定位/idle仍存在。只有stopPreview等待当前完整可行解/同盘面并单列20ms轮询开销；其它entry/cloth/camera tap阶段不能称完整异步页面就绪耗时。空通知floor保留不扣除。

UUID与Date等动态原始值全保留。跨包按明确业务角色映射身份并核关系/顺序/成绩/球位/元数据；不能遇到JSON不同就全部忽略。单launch的保存/重入全字段比较与G1固定输入exact证据分别保留。正式对照器及三轮交错尚未完成；本包没有Allocations、真实peak、GPU、FPS或温升结论。

## 当前队列状态

候选单bootstrap已成功入队：`perf-wave1-native-bootstrap-after-20261209-r1`，序号883，源仍f568b9fd…，engine f41ce481…，Phone17Pro/26.2。仅一个selector，尚未执行。冻结manifest中的not_submitted是封存时事实，不覆盖本条后续状态。只读产物复用预飞确认现有队列缺安全依赖保留与独立复制入口，本轮继续默认构建，不另开发复用执行器。

## r3 当前冻结身份（尚无运行）

主控完整审读峰值与计时任务补丁，并独立验证三文件去新增块逐字恢复r2。r3原版 `c82ddbcdf7d380b90246f82ace2ce19629bea801318faec14af833bfc9bdecb1`，候选 `a73660072c8b8e82e87ee706fdc515cb4a6f5d84b6f909a15062d0d62af5a2de`；完整记录为 `output/performance-wave1-20261209/g4-native-r3-FREEZE.json`。每侧4920文件、跨侧12生产差异，4908逐字/执行位相同。候选包含已恢复原实现的两个D4raw入口。

同一helper加入返回数量门控的TASK_VM_INFO绝对进程生存期峰值，不把端点差称动作峰值；finish另读真实内存。每日有界事件仅复制真实Date端点和标量，动作后读取同次真实raw并绑定；业务now调用/guard/赋值/保存与相机行为保持。计时字段只按真实公式回放，不按“动态时间戳”整体排除。完整计时重放与formation/payload严格业务解析仍未完成，本包不是G1/G4通过证书。

下一步仍先单bootstrap实际编译与执行，通过后四流程pilot，再按冻结合同三轮原候选。当前App构建和方法执行均0；r1取消任务不能算曾通过bootstrap。

候选r3首次提交在scp传输约251458560字节后SSH超时，远端尚无该job、0执行。断开的r8通道已以新r9连接恢复；仅核验并删除该唯一未完成incoming传输副本，完整本地冻结源/失败日志/partial SHA记录保留。下一次用任务传输包装限制scp为32768Kbit/s，执行器仍为原f41ce481…；不会在Release CPU采样中并发大文件传输。已发现的formation首存drawing前提会在后续四流程新快照修订，不影响bootstrap唯一selector。

- r3限速传输重试成功，正式作业`perf-wave1-native-bootstrap-after-20261209-r3`入队sequence890，snapshot仍a73660072c8b8e82e87ee706fdc515cb4a6f5d84b6f909a15062d0d62af5a2de、Release engine仍f41ce481…，单bootstrap selector。此为提交/身份记录，不是构建或运行通过。

- r4两侧封存，仅修任务UI的formation drawing断言：原内置副本省略nil；编辑器原setup初始化空drawing，原templateForSaving把精确空vertices/lines写盘。因此copy须nil、两次save须精确空对象，不能泛化nil=空。其它保存/球位位值/重入/metadata断言保留。原/candidate snapshot fe099670… / 8afcc28f…，每侧比r3仅UI文件变化，跨侧仍12生产差异；未构建/执行。完整身份及patch见output/g4-native-r4-FREEZE.json和g4-native-r4-drawing.patch。r3单bootstrap不受该四流程断言影响，保持原已排队身份。

## r3实际编译失败与r5修订

seq890的原始`evidence/build.log:2509`明确报`G4NativeMeasurement.swift:180:51`对`TrajectoryRecorder?`直接取`duration`，App/测试未完成构建、测试执行0。归档目录为`output/performance-wave1-20261209/native-bootstrap-after-r3-evidence/`，fetch校验成功；cleanup-response确认只回收该job的build/source及无引用snapshot，未操作其他设备。此前parse/局部类型验证不能替代本次完整App编译。

r5只将任务helper的`solved.prediction.recorder.duration`改为`solved.prediction.duration`。生产`ShotPrediction.duration`原本就是非可空Float模拟总时长，实际predict由recorder.duration赋值；不对nil临时补0、不改变预测/物理/原生业务。JSON的duration数值字段与精确比较合同保留。两侧各4920文件，较各自r4恰一个helper变化，跨侧仍恰12个已授权生产差异。

- 原版snapshot：`1e6764eb8a607cdc242b3b6e9ad8fb91d79452674e4288c157c84d765a6ce7a2`。
- 候选snapshot：`84cd39ef0a5829ef02b3489f750d11698214d256d091c61c8cb3cfbfc67188e4`。
- 两侧helper SHA：`6079e9c110cccdbba4609f0098bfea13d4d4202a3a794fc3a3b5983b0209becd`。
- 封存与逐文件差异：`output/performance-wave1-20261209/g4-native-r5-FREEZE.json`。r3/r4源与失败证据完整保留；r5尚未执行。


## r5 打包检查失败与 r6 等价工程配置

seq893 实际 build failed，测试 0 执行。`native-bootstrap-after-r5-evidence/evidence/build.log` 的检查结果仅报 `Resources/TaiQiuZhuo.usdz`、`Resources/LegacyModels/**` 两个 exclusion 缺失。核冻结 project.yml，两项实际存在；任务 recipe 用 JSON（合法 YAML 子集）序列化，而原验证脚本按 `- "..."` YAML 行识别，因此是隔离配置表达问题。未改生产打包脚本、未删除验证阶段或资源检查。

r6 将完整配置对象转回 YAML，并严格确认反解析全树相等、实际 XcodeGen 重新生成工程逐字不变；两侧原脚本检查均 exit 0。每侧 4920 文件仅 project.yml 与自己 r5 不同，跨侧仍 12 个授权生产差异。首次和第二次本地准备因只读副本目录权限导致 XcodeGen 失败，原日志/未封存副本保留；仅新副本恢复可写后第三次完成，不更改旧冻结。

- before snapshot `8c90c14384b32aa1bfc13c612856dddf75693e036358a62bf8b0be6bc754a90e`；after `6b52cb70865663a0e8d5a4c131ad86f4cc57227047c445a04744bd1ecc1f415c`。
- 身份：`output/performance-wave1-20261209/g4-native-r6-FREEZE.json`；可复核 recipe `prepare_native_r6.py`。
- 运行：`perf-wave1-native-bootstrap-after-20261209-r6`，同 Release engine f41ce481…；目前提交中，不预报原生通过。
- r5 归档 fetch verified，原失败保留；该 job build/source 和无引用 snapshot 已由标准队列回收。无模拟器启动，不产生设备清理动作。

seq895 r6 已实际完成完整Release build（exit0）及test execute（result succeeded）；原件正在回传，仍须核唯一方法、3份receipt及严格单侧业务结果后才能进入完整四流程。当前不以外层succeeded代替G1/G4验收。

四流程作业 `perf-wave1-native-pilot-after-20261209-r6` seq900，snapshot与bootstrap相同。只复用已校验的不可变source快照，仍由原Release执行器独立构建、受管模拟器执行；不复用可写DerivedData。895已标准complete，只回收本job build/source，snapshot因900活动引用保留。
