# G4 Simulator C capability r2：系统工具同样未取得历史

2026-12-10。主控执行唯一r2受管run，最终fleet exit2。本次独立复核只有本地只读数据分析，没有重试、目标查询、设备操作或切换App-host。**r2目标完成G/99操作，但系统工具exit255、公共stdout为0B，与r1的fatal相同。** 这只能说明本次两种工具构建都未取得该独立C目标的历史；不能推定Simulator全部不受支持，也不能推定App-host必然可解。G4累计分配门槛继续未通过。

## 真实终态与身份

实际原件位于 `output/performance-wave1-20261209/allocation-full-history-simulator-capability-r2-evidence-20261210/`；独立结果在新的 `.../allocation-full-history-simulator-capability-r2-actual-review/`，未接触`-r2-independent-review`。

独立核对40份原件、18条原始命令、r2包21份封存文件和13项运行绑定，SHA/大小/模式均一致。目标PID10620、实际PPID10441、UID501，host simctl PID10610；nonce为`7f5cbccf-7bb7-44e5-8435-b1d4b7688941`。两组ps UID/exe/完整argv都与同一目标回执一致，没有把host PID当target。原iOS17.0 SE3角色和二进制SHA `edb86a094422659244720618a87bf276ae24435d3daa1563fa46586a34b02866`保持。

| 检查 | r2事实 |
|---|---|
| 限额/环境 | target回读CPU10秒、单文件64MiB soft/hard、60秒alarm；NoCompact=1、StackLogging缺席、真实UDID/目录/nonce匹配 |
| 已知操作 | 103行ledger＝identity/ready/go-accepted＋99操作＋work-done；4线程局部sequence连续；6marker、3worker join |
| 请求账本 | 50 malloc、1 calloc、3 realloc、45 free；53次成功分配API请求、1次失败realloc；requested1,061,121B、usable1,061,216B |
| 完整历史查询 | `/usr/bin/malloc_history 10620 -allEvents`，exit255，stdout0B；不是C分配为0 |
| 协议/退出 | G成功，X未发送，exit-release不存在；host simctl exit70；没有强杀记录，目标后续ps exit1且stdout/stderr为空 |
| 资源收尾 | 同UID Shutdown→Booted→Shutdown，shutdown exit0；registry独立回读legacy/protected、lease=None；canonical receipt `616bc8e8-3f68-4285-a0be-e2994507decf.json`为failed/exit2 |

fatal原文仍是：

> Process exists but has not fully started -- dyld has initialized but libSystem has not

这与“目标尚未进入main/未做分配”不能画等号：同PID已完成真实malloc/calloc/realloc/free和pthread工作。没有从fatal推导初始化原因、权限原因或等待时长。host70与原hold超时返回70相符，但target不是controller直接子进程，未独立waitpid取得其退出码；不把它算作正常X释放成功。

控制器最终容量观察82,669B、stack目录0B、free81,297,362,944B，均在预算内；独立manifest记录最终写完后的实际总文件量。这些不是RSS/日志峰值。空stack目录也不证明记录器的内部状态。原核心设备保持存在并恢复Shutdown，未安装App、未读取App数据，亦未操作其他设备。

## 与r1严格区分

| 本次实际尝试 | 查询工具 | 已知C工作 | 导出结果 |
|---|---|---|---|
| r1 | Xcode路径，SamplingTools-64578.75 | PID7538完成99操作 | exit255 / stdout0B |
| r2 | `/usr/bin`，SamplingTools-64578.81.1 | PID10620完成99操作 | exit255 / stdout0B |

原C/binary/dSYM/parser逐字未变；controller只有任务名与evidence前缀两个必要身份变更。新工具实际SHA为 `a2178bd80fb42b812f06b05548af7358b3ccd57ab4ab2829e749fb5659a7f2ab`。逐条请求的thread/sequence/phase/API/role/count/requested/usable/errno/success与r1一致；各次地址、PID、nonce和原值分别保留，不要求跨进程地址一致，不据此制造全线程事件顺序。`R1-R2-BOUNDARY-COMPARISON.json`保存精确比较字段。

本轮没有公共事件流，所以**没有运行公共事件reader去补齐分配数或窗口**。53只是已知成功API请求数，不能冒充allocator的53条ALLOC；r1桌面样本的53/47公共事件也没有移植到本轮。两个iOS17账本的shrink都迁移地址，这与原parser按实际old/new地址匹配的规则兼容，但空raw依旧必须拒收。

## 审阅过程中的地址复用纠正

首次复核复制了r1审阅脚本的过严断言：“所有历史free地址不得等于marker地址”。它忽略了分配occurrence，本轮出现两个合法复用而触发AssertionError：

- main seq14释放53B/usable64的短命块，后来main seq57在同地址创建phase1 end-marker（64B）。
- main seq16释放70B/usable80的短命块，后来main seq58在同地址创建phase2 begin-marker（80B）。

首次脚本、空stdout及tool返回的错误描述分别保留在`review_actual.first-attempt.py.txt`、`FIRST-ATTEMPT.stdout/JSON`；这不是新的探针故障，也没有删除历史free或改原件。

新审阅只按**每线程已知API生命期**验证引用，main的六marker当前occurrence保持live、worker局部无剩余已知分配。跨线程涉及marker时，仅使用原源码中的phase2创建/join和phase3 end→late_go边；不将按thread分组输出的行序当作执行全序。`KNOWN-API-LIFETIMES.json`保留两次早期free及后来的marker全部字段。

离线控制包括r1/r2真实账本和一个明确synthetic“worker先free、join后main再用同址marker”的3个接受例；main误free已存活marker、phase2 worker误free预先marker、late worker误free phase3 marker的3个反例均按指定分支拒绝。只修改新r2审阅脚本；冻结source/capture/public parser、r1报告和旧产物保持原样。上述核对仅证明**已知C账本与源码偏序的一致性**，不证明allocator全历史、跨线程全序或未观测框架事件。

## 停止边界

r1、r2分别为一次有界真实尝试，两份公共工具均失败。完整累计历史、事件窗和G4的30条/5,248B缺口仍未解决。下一方法需另审；本轮不自动App-host、不更改NoCompact/等待/权限、不新增设备或采样。资源已按原入口闭环，所有失败原值及审阅纠正过程封存。
