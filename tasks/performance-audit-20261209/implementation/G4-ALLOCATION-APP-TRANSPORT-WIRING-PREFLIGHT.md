# App-host 单次 malloc_history 的有界传输接线预检

2026-12-10。仅只读源码与已归档证据；本次只新增本报告，没有实现、构建、启动 App、查询工具、操作模拟器或远端。结论：**已审 pipe→gzip 足够作为最小接线基础，但不能直接把 producer 命令换成 malloc_history 就认定可运行。** 必须处理真实工具身份、App 的 raw 长度协议及原 header 误设；完整公开事件语义仍须新一次实际结果验证。旧 r1 failed、旧 G4 分配缺口均保留。

## 实际入口及不可改的工作

下列路径均以 `/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/` 为根。

- 真正执行过的 collector 是 `allocation-full-history-app-capability-r1-preparation/capture_app.py`，不是 standalone collector，也不是新传输自测。`work():249–260` 实际 ready→G→99 operation→work-done→下一主循环 hold-ready→再次核目标与容器；`:261` 唯一调用 `/usr/bin/malloc_history <实际PID> -allEvents`。`:266–272` 是 X、释放及结果校验；`:273–321` 是归档、精确目标清理和恢复。
- `allocation-full-history-app-capability-r1-evidence-20261210/commands.json` 真实 query PID 15609、目标 15557、exit **255**。stdout **67,108,864 B**，SHA `c3e767fa224b32918edf2a1a1364ac62352d66d55fcc0b1391683ab79a27a947`；stderr 同时有 `Invalid connection: com.apple.coresymbolicationd` 和 `Child malloc_history process died with signal 25 Filesize limit exceeded`（原文带反引号）。没有 `Binary Images:`，不是可解析的完整历史。
- 原 `ProbeCore.c`、99 操作及顺序、四线程 ledger、53 次成功分配请求/1 次失败/45 次显式 free、六 marker 的 occurrence 与偏序校验全部保持。请求账本不替代 allocator 实际事件。原 `AppHost.m` 的 UIKit/main-loop、G、hold-ready、X后释放工作保持；不缩减工作、不提前释放、不改时钟/调度/日志精度。
- 原始 104 行 ledger 只到 hold-ready，无 X/exit-release。不能将 console exit0 当目标正常释放，不能回写旧 run 为成功。旧报告“最后字节虽为换行”与其 `actual-review/RAW-BOUNDED-REVIEW.json:lastByteNewline=false` 不符；实际 tail 以空格结束。本报告保留该差异，未修改旧报告或原件。

本轮再次流式重算原raw SHA/size与上述值相符；读取末96字节的原始 `repr` 为 `b'a3bec (libsystem_malloc.dylib) malloc_zone_free \nFREE  0x600000c060a0: 0x104c65d7c (dyld) start '`，末1字节是 `b' '`。不是根据报告文字推断，也没有补换行。

## 三项接线前必须解决的合同

**1. X.historyBytes 是 raw 长度。** `AppHost.m:99–102` 明确只接受整数 `1…67108864`、非 Bool/非浮点、64位小写 SHA，并逐字匹配 canonical X。新 transport 原文上限是 268,435,456 B；压缩上限才是 67,108,864 B。

- 保持原 App 二进制完全不变的选项：可取得一次新的传输诊断；若完整 raw >64 MiB，则不发不合法 X，保留 `transportComplete` 和失败原因，走原失败清理。不能称正常 App-host 能力通过。旧 raw 已触顶，但不能据此断言每次新完整输出必定多大。
- 更适合后续完整能力验证的最小修订选项：**仅新任务 AppHost.m:101 的 X raw 上限改为 268435456**，其余类型/非零/SHA/canonical/seq/nonce/PID/bundle校验、六 marker 释放、C work 全部逐字保持。`capture_app.py` 对 X 使用解压核验后的 `rawBytes/rawSHA256`，绝不用 `gzipBytes/gzipSHA256`。这只是解除已证的诊断长度冲突，**属于新协议 App 字节变化，须独立构建/新 BUILD 身份，不可复用旧 binary 或称 App 未变**。目标 RLIMIT_FSIZE 64 MiB/CPU10s/wall60s 均不变：raw 在主机管道里，不是目标写256 MiB文件。

**2. header 原校验来自桌面样本，App 的字段确实不同。** `capture_app.py:270` 的三项 substring 条件来自 `controller.patch:284,336` 中原 `allocation-full-history-simulator-capability-r2/capture_simulator.py:246`；r1同位置亦相同。`allocation-full-history-{local,concurrency}-capability/all-events.stdout:10` 实际都有 `Target Type:     live task`。实际 App r1 原始 header 已完整到 `----`，包含：

```text
malloc_history Report Version:  2.0
Process:         probe [15557]
Path:            /Users/song/Library/Developer/CoreSimulator/Devices/16365EE2-0C42-4EE1-B707-09AC55A0ABA7/data/Containers/Bundle/Application/ED93489A-265F-4AD9-96E5-0FF2CF535AD0/Capability.app/probe
Identifier:      probe
Code Type:       ARM64
Platform:        iOS Simulator
Parent Process:  launchd_sim [15293]
Analysis Tool:   /Library/Developer/CoreSimulator/Volumes/iOS_21A328/Library/Developer/CoreSimulator/Profiles/Runtimes/iOS 17.0.simruntime/Contents/Resources/RuntimeRoot/usr/bin/malloc_history
Analysis Tool Version:  iOS Simulator 17.0 (21A328)
----
```

`Target Type` 在完整 header 内确实不存在，和后来缺 `Binary Images:` 是两件事。不能空删条件或允许任意报告：新任务 collector 增加 **此实际 iOS17 header 形态** 的精确校验，绑定唯一 Process PID、完整 Path、ARM64/Simulator、ReportVersion2.0、实际 runtime 工具 canonical 路径/版本；`Identifier` 按实际为 `probe`，不可误填 App bundle ID。重复关键字段、未知形态、错 PID/path/runtime/version 均拒收。活目标性质由 query 前/后 `prove_target` 的 PID/UID/完整 exe/nonce argv、安装 Info/binary SHA、104行仍未释放 ledger 联合证明，不能用不存在的文本声明代替。实际 runtime 工具文件身份须在新运行准备阶段只读核 SHA；header 是报告内容，单凭它不能证明工具子进程身份。原 `read_app_events.py` 的事件/地址/线程/marker/偏序判定不因 header 修正而放宽。

**3. producer 的进程所有权规则不适用于真实工具。** 新传输 `transport.py:52–61,79–86` 只准固定 Python producer 和 nonce argv。真实 r1 报告标明系统入口转入 iOS17 RuntimeRoot 工具，stderr也明确称 child；r1没有其完整 PGID/argv 过程证据。不能照搬 producer allowlist，亦不能按名称 `malloc_history` 批量杀进程。新查询仅固定上述一个 argv，不增加参数/重试/备用工具；新session/PGID，保存 Popen身份、UID、独立读取的完整comm/args以及工具SHA。仅对本次创建/实际观察且再次核对的 wrapper/runtime 工具成员逐PID收尾，未知或脱组成员保留并判失败，交主控；不得 killpg、杀目标 App 或共享 coresymbolicationd。若实际 runtime argv不符合预审模板，应留现场拒收而非现场扩大允许集合。组空仅证明已观察组的退出，不冒称任意第三方工具不存在脱组子进程。

## 最小改动文件与顺序（本报告不实施）

建议另建一个 task-only preparation；不复制整个 CuePhys，不写现有封存目录。

| 新目录中的文件 | 最小变化 |
|---|---|
| `capture_app.py` | 由已冻结 r1 导出。保留非history的 `command()` 和全部99工作/lease/container路径；仅 `work():261–272` 接固定 `capture_history_once`，新增上面的header validator、raw/gzip结果字段和新任务输出/身份绑定。旧 `command()` 最后 `.read_text()` 不能用于256 MiB history。`guard()/persist()/export_owned()` 纳入压缩文件、stderr、最终回执预留和归档重叠总预算。 |
| `history_transport.py` | 从已审 `transport.py` 移植 `Sink`、64 KiB流读、raw hash、单成员gzip回读和期限判定；用固定history命令/真实工具所有权替换 producer模式、已知payload SHA及自测目录限制。不是支持任意命令的新框架；不复制或执行 `producer.py`。 |
| `AppHost.m` | 仅在主控选择新协议方案时，把上述一个诊断 raw 上限从64改256 MiB；其余字节逆向证明。 |
| `build_app.py`、`test_preparation.py`/新增小型transport接线测试、README/DELIVERY | builder仅新目录/新source pin，真实命令不变；新BUILD绑定新App。测试覆盖下列新增接口，不重写99工作、事件reader或工程。若选原App纯诊断方案，改为验证旧BUILD及旧DELIVERY独立锚，不能让新collector的DELIVERY冒充旧编译来源。 |

`ProbeCore.c/.h`、`Info.plist`、`read_app_events.py` 保持原SHA。C工作与AppHost（除单常量）的逆向字节证明、工具/helper/源/BUILD身份列入新DELIVERY；旧r1原件、source、BUILD、报告及transport全部只读。先离线审读、再独立编译新的tiny任务App、再由主控决定唯一受管run；没有自动提交或运行。

## 单次查询、完整性与资源门槛

1. 到原 hold-ready 且目标/容器校验通过后才启动一次 query。stdout直连非阻塞管道，逐块先累计原始字节/原始SHA，再交 gzip level1、mtime0、空filename；不写256 MiB裸文件，不因结束失败去重查。stderr单独原样保存，计入预算；exit255、signal25、未知stderr（包括现有 coresymbolication 文案）保持失败。不能从“压缩成功”推断该诊断可以忽略。
2. raw≤256 MiB、gzip每文件≤64 MiB、整个本轮evidence＋目标nonce目录≤128 MiB、stack≤64 MiB、空闲≥1 GiB；归档时加复制重叠。总量须包含已接受但未刷新的缓冲、stderr、commands/RESULT和最终receipt，保留64 KiB回执空间，并按实际编码长度最后复核。失败partial也计入。64 KiB只是读取块，不是压缩器/解析器RSS上限。保留原 query CPU10s/file64MiB 的子进程限制；不能把自测 `capture()` 的全controller `limits()` 调用不加说明移进原collector。
3. 查询传输与收尾共享15s接受期限：读/自然结束至13s，为已证成员收尾、fsync、解压校验与receipt留余量；ps每次≤0.5s，不能每阶段重启15s。超限/forced/残留/身份不明/回执落盘后超时均失败。不存在固定sleep来等“采集就绪”；原目标60s全局和45s hold上限不变。该期限是接受门槛，不是硬实时调度承诺。
4. EOF、自然exit0、已观察所属组空、gzip正常close/fsync后，独立流式解压到EOF验证**唯一成员、完整trailer/CRC/ISIZE、无垃圾/第二成员**，再比解压字节数/SHA与原pipe流。成功记录 `rawBytes/rawSHA256/gzipBytes/gzipSHA256`；失败只给observed/offered前缀及partial档案身份，不能给成功式完整raw语义。未知history没有自测producer的预期SHA：此处证明逐字传输，不证明业务完整。
5. gzip footer与malloc_history文本尾部是两层。解压流必须包含完整header、恰一对有序 `----` / `Binary Images:`，保存实际尾部；不得补行/截短/筛framework/VM。现reader `parse():13–34` 仅检查这两个边界和事件行，**并未验证Binary Images内所有行的完整语法**；因此只见标题不够宣称任意报告尾部完整。新App报告包络校验还应把其中唯一自有probe映像的完整路径/架构/load address与header及安装二进制绑定，公开UUID若列出则与真实新BUILD的Mach-O/dSYM UUID精确比对，不用仅名称或substring。r1截断文本未给该尾部，不能预称实际格式或UUID已验证；待公开完整样本确认字段语法，未知/缺项仍拒收。自然工具exit0＋EOF＋gzip逐字核验以及实际尾部公开格式审读须分别记录。新完整格式/符号命名/事件表示如仍未知，保留raw并拒收，不临场改parser。
6. transportComplete、reportEnvelopeValid、known99Matched、normalRelease、cleanupComplete分别给事实。任何一层不通过都不成为App-host成功/G4通过。X只能使用已核raw字段且满足选定协议；保持原X后六marker释放、105行终态和console/PID分别确认。完整事件语义在目标退出后按原严格reader验证，不能因先取得release就将业务通过。不得把本机解压/压缩/查询CPU混入App性能；原reader接大文本的主机内存/耗时未获新上限证明，若超既定预算应拒收，不能为此自动扩预算或大改parser。
7. query工具清理与App清理分开。先封存query失败信息；App沿原 `cleanup():281–321` 等自身期限、必要时重新核唯一App/nonce/目标后精确terminate，forced仍失败。只有目标结束、nonce树SHA/size/mode归档相同才卸载本任务ID、核原安装集合恢复；恢复Shutdown要当前lease和无外部活动。不碰其他App/用户容器/共享服务，cleanup异常不得覆盖主错误。

## 必要离线检查与准入范围

只补接线接口反例：exit255且gzip合法仍失败；EOF但子进程未退；unknown身份不发信号；raw超限/gzip超限/包括receipt的总预算/期限后落盘；缺trailer/CRC错/第二成员/尾垃圾；raw SHA与解压不符；缺 `Binary Images:`；旧桌面header不能误作本次iOS17身份、错PID/path/runtime/重复字段拒收；新X在256 MiB边界合法而+1/零/Bool/浮点/错SHA/错nonce/额外字段拒收；104行提前释放与105行错释放拒收。已存在gzip纯函数小例可引用而不重造大负载；真正新接口须在新目录运行并保留失败。

已读的独审仅证明固定producer范围：17个小型检查通过，16次producer实际执行包含保留的失败与不同源码阶段；最终版并非全部大样本重跑。不能将它升级为真实malloc_history接口验证。**建议完成上述小补丁的独审后，才进行一次同99操作的新能力run；只改X上限并不足以保证成功。** 若工具仍exit255/未知stderr、完整事件或进程身份不成立，保留该层失败；不增加正式业务录制、不减少G4 count/bytes/native绝对峰值门槛。

## 本次重读身份

| 文件 | SHA-256 |
|---|---|
| r1 `capture_app.py` | `7691e5f55458293a4d2b92b40512f32dccd5225c5cf03e14d05a7d0a58b07d03` |
| r1 `AppHost.m` | `9b6104fd5e09955f557b372dab17e856ca0de6fbec282cbdd6b4053665177453` |
| r1 `ProbeCore.c` | `e2b1b39f7d708d763f99dc63ced3983f8915eac386ee521d810d742e684245cd` |
| r1 `read_app_events.py` | `9e48eea5bafc5bc543b75bf7f3e1536b5396fc9efa687664f5a53f969eef0cea` |
| r1 `DELIVERY.json` | `547f0c9485302feaa743e7ae0cb28d4eb44f49c1415356f14502362f90199058` |
| transport `transport.py` | `8915178a69570c5101eeddc0edd922a464faa2a9100ee3f0a454445967ba4938` |
| transport `DELIVERY.json` | `3262c67142c6123df8229eac196ccb32207b6343f1d1ef566ea83821f371db59` |
| transport independent `REVIEW.md` | `a986f0ac0c13d83a05d114e5501bd55b421c148ef4b57518f0bd960f3b3dc719` |

本次没有新增任何运行结果。报告交付后停止写入，等待主控选择最小协议方案。
