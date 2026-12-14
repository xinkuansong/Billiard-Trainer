# R1b 整段录制试采 r4

2026-12-10。`perf-wave1-r1b-whole-trace-20261210-r4`，seq923已实际构建、安装及双侧录制退出0，原件已完整取回；主控与独立复核确认此次采集/业务/自然退出/Statistics合同成立。仅一次原版/候选双PID、双trace能力试采，0 XCTest；不计正式30对、三轮或G4通过。旧[r3失败](G4-R1B-WHOLE-TRACE-R3.md)保持。

## 修订与不变范围

采用已由独立审查确认的`Target app exited`分支：同nonce主机started通知→go→完整工作和49槽自然释放→finished→同launched目标正常exit(0)；必须另有实际recorder退出0、同设备/PID/argv的TOC、30秒上限、稳定封存与完整Statistics。采集准入不再要求目标先被ps查为不存在且recorder仍活；不以进程存活推断有效采集中，也不补造r3缺失的Q或recorder退出码。

主体首错在finally前保存阶段/traceback；清理查询、信号、wait和写记录的错误分别保留。PermissionError/未知状态不能记为已退出；必须失败、留下blocked并停止后续。所有原身份、自然释放、Heap/VM统计、空间上限保持。只改两个任务Python文件并加一个纯停止验证模块；Swift业务、生产代码、engine均不变。

统计范围是该trace中目标进程的完整导出范围，包含录到的启动、协调和证据开销，不声称覆盖进程诞生后每条分配。源码已核业务材质夹具、预热及120次提交均在go之后才执行，完整工作/释放覆盖与启动早期事件完整性分别表述；旧List残差仍保留。

主控全文审读[准备说明和完整差分](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r4-preparation/README.md)，核20件封存文件，独立复跑逆向/22输入pin及10项针对测试，全部通过。测试临时目录被重定向到新root-review目录，冻结输入前后未变。首次root清单检查误将mode按权限位比较，实际清单是full st_mode；该次在任何verifier/test前即停止，修正口径后精确核过，失败记录保留。这是准备验证，不是App或性能通过。

## 实际源与运行

主控以4931件r3源作独立CoW复制，覆盖两旧脚本、新增`r1b_autoexit_stop.py`；4932件完整源经canonical verify及封存，旧源未变。

- snapshot：`96b89836dac3e41f0b0b17d8cd45edf5295431b1ebd39165dbc6b1671d2a4010`
- manifest：`afe15d923fb1fd785e9db6cb9d32c20c8ffb3d304831a2323456a6578b9cc9e8`
- engine：`f994b4cd80526a2a25ddee5143e5eb064259f2d3423dc8d54f1c18ff16ce8242`

固定original→candidate各一个同色120次profile；16材质、1次预热、完整uniform位与返回owner、49自然弱槽不变。每侧录制上限30秒；空间下限12GiB、trace上限1GiB、总证据8GiB；首次失败停后侧、无自动重试。提交前无活动/阻塞队列作业，可用18,419,785,728字节；额外核有原构建/启动开销余量，未降低采集中下限。

[主控准入](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r4-root-review/ROOT-ADMISSION.json) · [完整源身份](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r4-run/ROOT-SOURCE-FREEZE.json) · [运行合同](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r4-run/RUN-CONTRACT.json)

## 实际结果及范围

Release构建退出0（395.57秒）；双侧实际同一可执行文件SHA为`b8bb1a17959e870288017f7fbd3f8487192023f99da584f722c34d40da2167fc`。两组独立PID及nonce，均在started通知后收到go，完成原业务与自然释放后正常exit(0)，对应recorder退出0，无强制结束、未知清理状态或写证据错误。TOC均为`Target app exited`、配置30秒上限，实际录制7.690405／1.970347秒，不能写作录满30秒。

| 整段录制的工具统计 | 原版 | 候选 |
|---|---:|---:|
| Heap分配次数（count-total） | 172,323 | 124,179 |
| Heap累计分配字节 | 18,973,968 | 15,164,960 |
| 单独Anonymous VM次数／累计字节 | 14／9,453,568 | 14／9,453,568 |
| 原trace文件数／字节 | 177／25,140,330 | 177／21,124,508 |

两侧均为16材质、1预热＋120工作提交、49弱槽自然释放；全部uniform位与owner结果严格一致。数字是这一次完整**录到的范围**，包含启动、夹具和协调，且录制时长不同；不相减推导纯业务分配、不除120推导每次分配，不用其证明FPS、峰值或稳定性能收益。`count-events`未当分配次数，Heap与VM的七字段守恒均核过。

主控直接核marker和go原始字节/身份、重解析TOC、ready/finished/业务附件、Statistics及两份177文件trace清单，结果与采集器一致。canonical回执包含520项evidence，job SHA `cf2986dba581f92fe98ec62bcf3d60b49df36ffb0586ad6f09e591cface746e1`、evidence SHA `9f9b0ba22f7abbb8557298dbb4eb30a492f9d1f6589933635257189314f60158`。[主控原件复核](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r4-run/root-actual-review/ROOT-ACTUAL-VERIFICATION.json)。历史export clone已在成功后由原流程删除；保有原trace导出前后SHA，不能声称另有历史clone的完整独立hash清单。

已canonical complete，修改前两份cleanup元数据留存`run/close/fetch-*`；自有临时设备`6AAFBBBD-C798-423E-8512-3F579BC239A1`已deleted、无租约，3台受保护Booted设备保持。标准回收预览仍发现DTServiceHub PID93036的cwd引用该job/source，build/source按规则保留，未强杀/强删。旧r3的PID87608引用随后已自然消失，另作标准预览再apply回收旧r3自有build/source及未引用snapshot；原evidence和救回的完整trace均保留，之后可用18,251,145,216字节。

[独审报告](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r4-actual-review/REVIEW.md)已由主控全文审读，371件产物及38项关键输入SHA/大小/full mode核验通过。独审另逐行重算原1223/候选1224条Statistics守恒，完整业务逐叶仅variant和4个真实生命周期耗时不同，31/22个自有子进程均明确关闭且未强制。首次本地审阅脚本将单组状态拼写误用于outer aggregate而停止，修正后复核通过，错误记录保留；不是采集失败。当前review clone与归档原trace相同，未冒充已删除的历史export clone。不得把一个录制pilot当整批验收。
