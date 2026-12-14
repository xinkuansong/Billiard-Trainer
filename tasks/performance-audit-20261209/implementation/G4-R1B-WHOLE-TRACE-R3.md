# R1b 整段录制试采 r3

2026-12-10。seq922已实际执行并失败：Release构建/安装成功，原版业务完成，录制随目标正常退出结束；本版的限时结束合同不接受该分支，收尾另出现PermissionError且未保存分组摘要。候选没有运行。原件及原trace已归档，不是正式30对、三轮或G4通过。

## 方法与本次修正

旧r1只检查recorder进程仍存活，无法排除采集已停止但工具还在保存文件；该反例和旧拒收保留。普通Python monotonic又不包含系统休眠时间，不能直接作为30秒界。

现在在创建recorder前读取公开mach_continuous_time；在精确PID不存在的查询完成且返回内容核验后再读取它。严格按整数tick及timebase核第二次读数减第一次小于30秒，同时要求实际TOC为固定工具/模板、Time limit reached、30 seconds、有限duration≥30，并保留目标身份、正常退出、无强制停止及稳定封存条件。等号、休眠跨界、提前/未知停止或短时长均拒收。

依据公开限时录制合同，录制计时不早于recorder创建，以上早取起点/晚取退出见证构成保守界；不要求额外证明Apple内部timer实现。最终实际工具是否给出允许的结束分支仍须本次运行确认。

## 业务与计量范围

保持16个独立材质、一次预热和120次同色提交、全uniform Float位值及owner身份、同owner的49个弱引用自然释放。两个PID分别执行原版和候选，App两Swift、engine、原helper/finally保持之前已审版本。

仅导出整段Statistics，分别报告Heap和VM，不将combined再加一次；count-events不当allocation数。统计含启动、准备、等待、证据记录、释放和退出，不扣基线或除以120声称单调用成本。旧513个已知分配块控制与30条/5248B差额仍保留，本方法不伪称修好了旧窗口导出。

## 已验证与实际身份

主控完整读修订、新helper及独审，核24件准备文件和11件独审产物；逆向恢复及原业务/engine/finally不变检查通过。独审实际12个针对方法通过，包含真实控制流的flush反例、sleep模型、边界及结束分支拒例；没有App运行。

完整源共4931文件，由既有4929文件以canonical独立CoW复制后叠加：相对基底3文件改变、2个Python模块新增，notify文件不变。snapshot `f8d82267158797bd11d4a7f183831e9e1175b9ac5d96a1cbf40bb23725d5c8fc`，manifest `19e8f10ea40bfca0471ad6ea4c1dead12e3f44dcb97ee90f5f4dccaf1deb89aa`。固定engine `f994b4cd80526a2a25ddee5143e5eb064259f2d3423dc8d54f1c18ff16ce8242`，两个scope为G4R1bWholeTrace/original、candidate。

[准备说明](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r3-preparation/README.md) · [独审](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r3-independent-review/REVIEW.md) · [完整源封存](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r3-run/ROOT-SOURCE-FREEZE.json)

本轮生产代码没有变化。原生诊断seq920/921均归档并收尾后，作业`perf-wave1-r1b-whole-trace-20261210-r3`提交exit0，实际入队seq922。固定两个scope和4931文件源，原30秒与空间预算不扩大、不自动重试。

## 实际失败与原件

build约394.61秒退出0；安装成功，采集协调器约21.53秒后退出1，overall为`PermissionError(1, 'Operation not permitted')`。原版ready/go/finished和3653字节业务artifact存在；候选目录不存在。因为finally未完成，原per-group结果、原始异常栈及cleanup结果未保存，不能将PermissionError精确归于某次killpg，也不能从overall反推首个异常。

实际第一条退出查询仍返回目标87626，同UID/启动时间但comm已由完整路径变为`(CuePhys)`；原helper会拒绝该身份文本变化。实际recorder日志明确`Target app exited`并已保存trace。主控另用远端同版本26.0对独立clone导出TOC：唯一run1、同PID/nonce/original argv、正常exit(0)，end-reason为`Target app exited`，duration为6.872067秒、time-limit仍30 seconds。该分支与r3的`Time limit reached`要求不符；P存在而Q未保存，不能用TOC时长补造P-Q界。

canonical回执84项，job SHA `fee186d18181a0de9fe405653ebeb490d1f3b51292dfaec6ebc790c428d9c310`、evidence SHA `b3b2cc4a397082611844c6c45422ed2fc0626b895fa3fe235d57cb767ac3799e`已由主控复算。首次包没有包含留在build中的trace；主控确认精确目标/recorder进程均不存在、lsof无打开者后，另存178文件/24,847,031字节，并核远端前后与本地逐SHA/bytes/mode相同。独立clone的TOC/Statistics及命令共8文件也已核身份，原始执行证据不改；canonical complete更新的两项收尾元数据另存前后值。

[原件验证](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r3-run/ROOT-FETCH-VERIFICATION.json) · [补充trace归档](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r3-run/trace-supplement/RESULT.json) · [实际TOC](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r3-run/trace-supplement/remote-export-files/toc.xml)

当前只评估最小新版本：绑定started→go→工作/自然释放→finished→同一目标正常退出，以及工具自动退出分支和完整封存；修复finally错误隔离，保留首错与清理错误，未知writer仍阻止后续。这不回写r3通过，也不扩大生产或采样预算。远端收尾与独审尚待记录。

[实际独审](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-pilot-r3-actual-review/RESULT.md)现已由主控全文审读并核24件文件。原版业务及49槽通过、旧限时分支拒收，原始Heap Statistics为169,664次/18,809,264字节；这是失败原版trace的工具整段统计，没有候选，不能报告差额或性能收益。[新auto-exit方法复核](../../../output/performance-wave1-20261209/allocation-r1b-whole-trace-autoexit-method-review/REVIEW.md)也已核4件并准入最小隔离实现，r4准备中。

seq922的唯一临时设备已按生命周期管理器retire→preview→apply删除，canonical complete已记录。目录回收预览因DTServiceHub 87608的cwd引用自有source而保留build/source；没有将无trace writer误作无目录占用，也没有强杀共享服务。全部原件已本地保全，该剩余占用不等于仍在采集。

12-10后续收尾：r4完成后再次只读核占用，87608的旧r3目录引用已自然消失。标准`remote-cleanup`预览仅列本job的build/source，随后apply退出0并回收未引用snapshot `f8d82267…`。旧r3远端evidence、本地原件、救回trace及全部失败结论保留；没有因r4成功改判r3。

为恢复后续录制余量，主控重新核验seq913/914的完整本地源码（各4920文件）及原始回执后，明确结束旧r10源复用保留：原正式配对拒收，当前补证采用新冻结源，不再依赖其远端build。仅这两个自有源锚经canonical release→complete→preview→apply回收；远端原evidence和本地所有证据/源码保持。回读可用18,429,558,784字节，三台受保护Booted设备不变。此操作不改变旧正式结果，也不降低12GiB录制下限。详[回收决定与回读](../../../output/performance-wave1-20261209/native-formal-r10/anchor-release-20261210/DECISION.json)。
