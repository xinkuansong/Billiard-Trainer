# G4 Simulator C capability r1：实际失败，历史导出未准入

2026-12-10。主控只执行了一次受管 fleet run；本次独立复核只读取终态原件，没有重试、提权、启动设备或改动探针/生产。**C 目标已成功进入 main、完成 G 握手和 99 次操作；公共 malloc_history 返回 255，stdout 为 0 字节。** 因而没有可用于累计分配/三窗口计数的公共事件流，G4 分配缺口仍未关闭。

实际目录：`output/performance-wave1-20261209/allocation-full-history-simulator-capability-r1-evidence-20261210/`。独立复核：`output/performance-wave1-20261209/allocation-full-history-simulator-capability-r1-actual-review/`。40 份原件、18 条完整命令及退出码均已核；清单在 `ACTUAL-MANIFEST.json`，可复算脚本 `review_actual.py` 不执行任何 subprocess。全部读取前后 SHA/字节数/模式相同。原 r1 34 件封存物料与回执绑定的 13 件源/工具/二进制/dSYM 身份均保持一致。

## 实际发生的事

| 环节 | 已核事实 | 原始依据 |
|---|---|---|
| 平台与身份 | 本机 Xcode27.1 工具；iOS17.0 SE3 核心角色；目标 PID7538、PPID7288、UID501；host simctl PID7529。实际 binary SHA 为 `edb86a094422659244720618a87bf276ae24435d3daa1563fa46586a34b02866`。 | `RESULT.json`、ledger第1行、两组 target-before-{go,query}-{uid,comm,args} 原件 |
| 限额与环境 | 目标回读 CPU soft/hard=10秒，单文件 soft/hard=64MiB，60秒 alarm 已设置；Simulator/arm64、NoCompact=1、旧 StackLogging 未设置、目录/nonce/UDID匹配。 | ledger identity；源 `probe.c` 的前置逻辑 |
| 输入协议 | `ready` 与 `go-accepted` 的 PID/nonce一致，实际 G 确认。**X未发送**，没有 exit-release；不能宣称完整正常退出握手通过。 | ledger第2–3行；RESULT.handshakes只有G |
| 已知工作 | 99次记录、4线程各自序号连续；50 malloc、1 calloc、3 realloc、45 free；53次成功分配API请求、1次失败请求；六个独特marker未被显式free，3个worker已join。 | ledger第4–102行；第103行work-done |
| 查询 | `/Applications/Xcode.app/Contents/Developer/usr/bin/malloc_history 7538 -allEvents`，exit255，stdout空。 | `commands.json`、`all-events.stdout/stderr` |
| 失败收尾 | 未补发X；host simctl exit70，与约45.5秒后原hold超时的return70吻合。没有target自身正常退出回执，未记录强杀。cleanup对7538的ps exit1且stdout/stderr均空。 | RESULT；cleanup-target-uid；原probe末尾return70 |
| 设备与租约 | 原Shutdown→Booted→恢复Shutdown；restore-shutdown exit0。canonical run receipt status failed/exitCode2；独立registry回读该UID仍legacy/protected且lease=None。 | device-before/booted/before-restore/after；`LIFECYCLE-READBACK.json` |

目标账本中成功请求总量为 **1,061,121 requested bytes**，对应 malloc_size 汇总 **1,061,216 usable bytes**。这只是已知 API 请求/返回账本，**不能替代公共 allocator 事件数或进程累计总分配**。本轮 shrink realloc 和 grow realloc 都迁移了地址；桌面样本 shrink 曾原址返回，不能跨Runtime预设相同地址或usable大小。失败的SIZE_MAX realloc返回NULL/ENOMEM12并保留原地址，仍不计成功分配。完整原值均在 `REVIEW.json`，没有为了对齐桌面结果删除差异。

## fatal 文案不等于目标未执行

原 stderr：

> Process exists but has not fully started -- dyld has initialized but libSystem has not

这条文案是**工具拒收的原文**，不是本次已证的程序初始化事实。此前已有同一PID的 main、malloc/calloc/realloc/free、pthread创建/join、真实G/99操作回执；不能把它写成“C尚未开始”或“等它初始化就行”。本次没有第二次查询，不能证明多等若干秒会改善。

对hold分支的判断依据是原源唯一return70和实际时间/host退出值一致，目标并非controller的直接子进程，未用waitpid取得独立target退出码；不将其算作正常X释放通过。

NoCompact环境送达已证；其内部记录器是否正常工作、该host工具能否识别此独立Simulator进程的状态、工具/Runtime兼容性及其他具体原因仍未定位。`probe.stderr`与任务stack-logs目录为空，只是观察值，既不证明内部没有记录，也不证明已采齐。没有权限提示的本次fatal也不足以推定提权是解法。本轮不使用sudo、私有状态探针、修改注册表或新的等待重试。

## 工具支持范围：不能泛化为 Simulator 全不支持

Apple的Xcode16发布说明明确把live Simulator列入malloc_history等内存工具处理的目标，并记录过相关版本缺陷；它不说明本轮27.1/17.0组合或当前错误的原因。[Apple Xcode16 Memory Tools](https://developer.apple.com/documentation/xcode-release-notes/xcode-16-release-notes.md)

Apple DTS另有具体成功案例：Xcode26.1、macOS15.7.1、iOS26.1 Simulator App，NoCompact=1后以malloc_history查询地址取得alloc/free调用栈。这是反对“一概不支持Simulator”的一手证据；它**不是**独立C/当前版本/allEvents完整计数的通过证明。[Apple DTS实测说明](https://developer.apple.com/forums/thread/806594)

当前结论限定为：**这一次工具＋Runtime＋独立C启动路径没有导出历史，未获得可执行的已证下一方法。** 不因公开App成功例就准备新App采样或改协议。下一方法仍须先确定支持边界与完整历史入口，再由主控另审；若考虑memory graph，必须证明保存完整alloc/free历史，普通live snapshot、净存活或峰值不能替代累计分配。Apple也明确区分完整分配释放历史与仅存活模式。[Apple WWDC22](https://developer.apple.com/videos/play/wwdc2022/10106/)

## 资源与证据边界

控制器最终容量观察为83,036B、stack目录0B、free约81.46GB，均在既定限额内；这是采样时点的文件量，既不是日志峰值，也不是目标RSS。随后写入最终RESULT会改变目录总字节，独立清单以实际文件逐项计价。没有App安装/launch、erase/delete或容器读写指令；正常OS启动自身写盘不等于用户App数据逐字节不变，未做此声明。核心设备已恢复，既有BD400…任务未被本probe使用。

独立核实的canonical receipt为 `666945a0-e31f-4ff5-9a66-66f77e0cf8e8.json`，最终exit2；没有把退出失败变成功。没有获得公共allocation事件，既未调用事件reader强行补数，也未把桌面53/47公共事件当本轮Simulator记录。旧G4的30条/5,248B差额仍未闭合。

审阅写盘时发现 `-independent-review` 已由x02封存。我的6个新文件短暂落入该目录，未覆盖旧文件；已精确移入新的 `-actual-review`。原6项清单文件SHA/bytes/mode及包含FILES.json的完整7项文件集合均核实恢复；目录元数据因增删曾变化，不伪造时间戳。过程与迁移清单见 `DIRECTORY-COLLISION-RESTORATION.json`。本文与actual-review独立封存，未修改x02报告、CURRENT或任何旧原件。
