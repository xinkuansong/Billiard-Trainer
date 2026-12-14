# App-host r1 实测：已知工作完成，完整历史采集失败

2026-12-10。仅一次受管 iOS17 run，fleet receipt exit2 / failed。实际 UIKit 主事件循环 ready、99 C 操作和 hold-ready 均成立；`/usr/bin/malloc_history` 唯一查询 exit255，stdout 恰 67,108,864 B（64 MiB文件上限）。**没有取得可验收的完整分配历史，不计算全进程/工作窗累计总量，不计 G4 通过。** 本次审查只读已归档原件，没有运行目标、重试、变更预算或解码私有 stack index。

原件：[实际目录](../../../output/performance-wave1-20261209/allocation-full-history-app-capability-r1-evidence-20261210)；独立复核：[actual-review](../../../output/performance-wave1-20261209/allocation-full-history-app-capability-r1-actual-review)。脚本 `review_actual.py` 核75件原件、72,136,136 B，前后 SHA、size、完整 st_mode 不变；34条命令及全部原始stdout/stderr均保留。

## 实际到达的边界

- 设备：SE3 / iOS17.0，role `compact-phone-floor`，UDID `16365EE2-0C42-4EE1-B707-09AC55A0ABA7`。固定唯一 App ID `com.youbilliards.cuephys.alloc99cap.r1.c9a4bf1287e046a69091a563f05cb6ae`。
- nonce `4b2417d0-ceda-474e-9109-cdec6db7b08d`；实际PID15557、parent15293、UID501，console PID15547。目标身份、实际binary路径、G前/query前ps均吻合；不假设它是desktop controller直接子进程。
- ledger共104行：identity→ready(tick6、mainThread/rootAppeared/sceneActive=true)→G accepted→99 operation→work-done(3 joined/6 markers)→hold-ready(tick19、mainThread=true)。证明此次已进入 UIKit 事件循环，并在已知工作后返回；未发X，未有exit-release。
- 原99操作逐项与冻结C循环/标量口径核对，线程sequence分别61/18/18/2；50 malloc、1 calloc、3 realloc、45显式free。成功分配API53次，失败1次；requested合计1,061,121 B，usable合计1,061,216 B。shrink/grow均按实际old/new地址核，失败SIZE_MAX/ENOMEM保留旧分配。以上仅**已知C API账本**，不是公共allocator总量。
- 六marker同一次分配、各线程生存期与源码同步边核对成立，marker request共528 B。历史旧free地址复用于新marker并不当作释放新marker；没有将按thread输出的ledger顺序当跨线程全序。phase3 333B迟到工作仍保留，不能把C窗边界外的工作删去。

完整逐项事实在 `KNOWN-LEDGER-REVIEW.json`；该文件明确没有全史事件验证。

## 查询实际失败及输出形态

原stderr两行：

```text
Invalid connection: com.apple.coresymbolicationd
Child `malloc_history` process died with signal 25 Filesize limit exceeded
```

查询argv为 `/usr/bin/malloc_history 15557 -allEvents`，耗时约2.121秒只是工具诊断时长。stdout首部识别 `probe [15557]` / ARM64 / iOS Simulator，Analysis Tool列出 iOS17 RuntimeRoot 内的 `usr/bin/malloc_history`。与standalone r1/r2的空stdout不同，本次首尾已有公开VM_ALLOC/VM_DEALLOC/ALLOC/FREE及长栈；这只能证明工具产生了部分报告，不证明完整历史或兼容问题已解决。

本次只做每端4 KiB片段及流式物理行数检查：35,219个换行，1个 `----`，0个 `Binary Images:` 尾部；最后一个字节虽为换行，**exit255＋signal25＋精确文件限额＋缺尾部仍必须按截断拒收**。没有对64MiB截断文件套完整parser或计算事件/字节总数。报告中的27.2M footprint/peak不作为累计分配。`RAW-BOUNDED-REVIEW.json`保留原文SHA、精确片段与拒收理由。

目标自己的NoCompact stack index已完整归档4,576,928 B；它不是已公开解析的完整文本，不读取其私有格式。是否加大预算能完成、coreSymbolication错误的影响、最终header/事件语法能否通过现reader都未证；本任务未更改或再次尝试。

## 退出、预算和资源闭环

唯一G文件、21,678 B ledger和stack index归档总4,598,782 B，全部与controller所记SHA/size/mode相同。finalCapacity在最后一次RESULT落盘前记72,135,886 B，最终原件总72,136,136 B，差250 B是最终元数据落盘后的口径；保守加一次归档副本为76,734,918 B，低于128 MiB目录预算。触发的是单个stdout 64 MiB文件上限，不是已证磁盘满；末次freeBytes为81,097,355,264。

没有controller `terminate-own`、force-target或force-console分支证据。清理ps返回1且stdout/stderr空，确认PID已消失；console exit0不等于目标独立waitpid exit0。由于没有X/exit-release，本轮**不是正常成功释放协议**；目标自身无X超时/失败退出与现象相容，但缺目标退出码，不断言具体exit129/124或排除其他系统退出原因。

自有归档核验后只卸载唯一任务ID；安装元数据集合46→47→46，已有46项完整元数据前后逐项相同。所有get_app_container/卸载命令只针对该ID；没有读取其他App的数据容器。本结论是安装元数据与操作范围，不是对其他数据库做了内容hash验证。原Shutdown→Booted→Shutdown，实际restore命令exit0，结束前activity为空。

canonical receipt `5407ab9a-70f8-45bd-9815-61e663c37ba4.json` 为failed/exit2；本次只读registry选择项无lease，仍legacy/protected，保留原设备。详见 `LIFECYCLE-AND-BUDGET.json`，没有新增清理操作。

## 封存检查过程边界

源码20件/依赖22件以及BUILD25件在启动前已分别核过，本轮再次只读验证身份一致。x02独审清单4件的mode字段使用**完整st_mode=33188**；root首次用permission-only S_IMODE=420比较，得到exit1，但两个顺序调用没有以首个exit为门控，run仍启动。之后root按full st_mode复核4件全部相符；本轮亦独立确认。该修正不应写成“初次检查通过”或“全部门控先通过才启动”。原错误和说明保留于 `allocation-full-history-app-capability-r1-root-review-seal-check.json`，原件未修改。

准备/编译/已知工作/资源收尾与完整历史能力分开：前四类已有本次证据，完整历史仍失败；旧G4 known30/5248差额继续未闭合。
