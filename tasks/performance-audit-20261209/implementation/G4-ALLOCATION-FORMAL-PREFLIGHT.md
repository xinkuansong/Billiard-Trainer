# G4 正式分配采样接入：只读预飞

2026-12-09，Test Engineer。仅重读冻结源码与现有报告，未修改 harness、生产、分析器或队列，未运行采样。主控随后确认 launch 能力作业 seq894 在 build 参数阶段失败：0 App 执行、0 trace。因此本预飞到以下设计判断封存，**不能据此启动正式分配轮**。

## 当前可复用与不可直接复用的边界

事实基线为 `g4-release-r5-source`，snapshot `22e4b0f1cfc726a7d60e348b1f5fa247288cbff8b6134839c783e31ace57aa23`。实际 r5 为5项 XCTest通过、7附件、600对/1200行；其中15业务profile共450对/900行，5组仪表floor共150对/300行。每profile30对，AB15/BA15。详见 [G4-R5-RESULT.md](G4-R5-RESULT.md)。这批结果仍是有效的无Allocations仪器计时证据，不能将新载体或仪器轮混样。

此次重读 `source/CuePhysTests/G4ReleaseBenchmarks.swift` 全764行：全部 work、夹具、完整结果比较和释放检查位于 `@MainActor XCTestCase`；`source/CuePhys/App/CuePhysApp.swift`:1–5只是 `Color.clear` 宿主。`project.yml`:263–280将 benchmark/C sink编入单元测试bundle，通过 TEST_HOST加载。**仅由xctrace launch现有App不会执行这5个测试。** 当前纯launch能力微App只有已知malloc序列，完全不包含这些业务。

已读录制机26.0实际help，支持 `--launch -- command [arguments]`、`--attach`、`--all-processes`。它没有承诺launch后注入XCTest或自动接管另一个由xcodebuild启动的宿主。不能launch xcodebuild并把其分配算成App，也不能假定“先launch App、再test”仍为同一PID。`--all-processes`对该Allocations模板、Simulator未来测试进程的覆盖未验证，不能作为现成低成本方案。当前attach烟测虽恢复部分瞬态，但完整性/时基缺口仍在；固定sleep不构成修复。

## 若能力闭合，最小有条件路线

建议只在新的任务快照中，将这**一份**764行驱动的业务、夹具和比较抽成一个具体的MainActor runner；新XCTest五个wrapper和独立launch入口调用同一份runner。不是重写五套算法或新通用测量框架。原r5快照、附件、分析器和正式生产全部保持。

必须单独审查以下载体变化，未通过就停留在设计：

- XCTest断言、unwrap、附件改为明确可抛错的任务检查/输出边界，所有原判断、字段、顺序、nil拒绝和失败退出保留；不能手工调用XCTest方法而没有runner却声称5项通过，也不能以预设成功或不抛错logger代替断言。新wrapper若实际运行，单独记录其xcresult；launch轮明确 **0 XCTest**。
- 业务闭包、常量、循环数、autoreleasepool、返回值持有至两侧比较、C sink字节与LTO设置保留。逐函数逆向diff证明只变载体/检查适配，不变算法。把驱动放进App module可能改变跨模块优化/内联：这是**新协议**，必须重新验证完整结果，不能承诺分配与旧XCTest载体逐条相等或沿用旧时间值。
- App仍不启动账号/同步/通知等正式bootstrap；保留原App.swift其余真实support定义与Release守卫，避免再次删除同文件依赖。冻结r5生产/adapter/资源；D4不能倒退到旧生成recipe中的raw函数版本。C sink可移动target但只能链接一次。
- 新驱动先用全部原比较验证，失败显式保全已有原始记录后退出；R1b checkpoint与lifecycle先于强nil断言。任何检查迁移错误都拒收，不为launch删掉冷态、关系或释放检查。

最低写入面预计：一个共享任务runner、薄XCTest wrappers、任务App启动分支、窄phase/输出helper、task project/C sink target配置，以及现有coordinator/recipe的固定5组支持；adapter与12个候选生产文件不改。最终改动行数与边界应在实际小补丁审阅后确定，不能提前称“已可直接运行”。

## 15个profile必须继承的原语义

下表行号均为上述冻结benchmark，不是主树漂移版本。

| 域 / 锚点 | 计量内容与冷热 | 不得省略的窗外验证 |
|---|---|---|
| A1a 194–261 | 201点预测；新memo首次1次、同memo预热后240次读取；每profile30对 | route/impact/CGPoint完整位值、empty输入；256 memo持有→派生purge→owner释放。256是压力规模，原weak仅首个对象，不能说验证全部256释放。 |
| R1b 264–447 | 16显式独立材质；首写1次、同色120次、交替色120次；后两态各先同样写1次 | 所有材质uniform位值相等；180业务行checkpoint；两侧98弱槽、自然owner退出、commit/flush、有界drain、强nil，zero detach。构造节点不在writer窗口，无GPU绘制。 |
| D1 450–627 | 8模板/300sessions/300entries；首次模板/心得各独立A/B图，不预读关系；重复态两侧相同canonical预热后各10次 | 结果顺序与期望计数 `[38,38,38,38,37,37,37,37]`；全部字段、关系、owner、UUID、dirty999/unsaved；模板不能预热心得。首次两profile共120独立图，warm另4图，不能为减trace体积共用。 |
| D4 630–710 | raw解码12动作；R60/U12新操作/新item及下次操作/已有item；共同Bundle/sequence对称预热 | 全解码JSON、所有现有schedule/item字段、payload及权限flags/count=2；独立容器、固定now、完整资源相同。不是OS冷启动。 |
| D5 713–763 | T100/M150校验10次；新/已有文件save+load+no-op transaction各1次 | 墓碑/pending/transfers/cursor等完整归档、磁盘JSON与原输入不变；对称结果编码仍在IO工作窗内；只删除所属plain JSON目录，不删除开放SQLite。 |

共享 `measured/pair`:86–119；每组 `finish`:143–188保留30对floor。原比较在工作窗后，不能把比较/JSON输出提前至首次求值前。已有r5D1新协议与r3旧协议不混用；D4两个public raw恢复版本必须保留。

## 采集安排与真正分配指标

条件通过后，优先**同一冻结任务工程一次build，5组各一次新的目标进程/短trace，每组内部全部30对AB/BA**，而不是900次逐热点启动。每次run仍核PID+启动nonce、started双屏障、唯一group/phase、正式退出和封存；组间process刷新是新协议的一部分，不能称与旧整suite进程全局热态相同。若现有队列不能在同一租约安全做5组有限循环，就分5个普通job，不共享可写DerivedData或重构通用runner。

先只做R1b一个profile一对的接线pilot（不计正式样本），验证同源码检查、phase与真实分配表关联，再排5组正式采样。D1无仪器原方法已约13.66秒，5秒能力trace上限不可沿用；依据实际pilot估计组时限、trace增长和封存空间，超限失败，不缩30对、不裁最早事件。正式连续原生三轮仍独立进行。

phase只包现有 `work()` 调用：计时/CPU/memory读数、样本append、完整比较、JSON/附件不进入allocation工作窗；保留现有计时顺序并另列phase边界扰动。预先分配固定容量的整数phase映射，静态signpost名；映射group/profile/pair/variant/order/iterations，结束后导出。无热路径JSON/日志/文件、无轮内新调度等待；floor同样包围、原值保留，不相减制造零开销。

**仅在实际trace证明后**，每窗口统计目标PID在 `[begin,end)` 出生的实际allocation记录数和实际size之和，命名及单位依真实表语义。不能把请求量、业务迭代数、唯一地址数、统计表 `events` 或混合分类行相加当作malloc count。地址可复用；原始row身份与时间保留。无可靠PID/时基/完整All列表/丢失状态证据即拒收，不能把空列表记0。按进程窗口观察，未有完整栈归因时不宣称全是主线程目标函数分配。

seq894/后续能力轮必须先验证已知块与地址/轮序/size、全部phase、初始zero-time集合边界及List/Statistics关系；单有开始通知或trace exit0不充分。默认persistent显示隐藏瞬态时，只允许已证工具/UI副本导出路径，不改私有archive键。精确free-time未导出时不虚构cohort存活/区间heap峰值；实际allocationCount/bytes仍为门槛，峰值/常驻继续用既有native原候选三轮的真实PID绝对resident/footprint高水位与缓存释放/容量证据，不能相减伪造区间峰值。

## 当前身份与未闭合项

| 已实际读取文件（相对r5 source） | SHA-256 |
|---|---|
| `CuePhysTests/G4ReleaseBenchmarks.swift` | `1116bf68009fa26b6d4da2b31570f14225945edca2b2aba83f879fa43ac56441` |
| `CuePhys/G4BaselineAdapters.swift` | `6956ea0fa3cae34bcc9393d9ee34d8c1aeb73b2fbc22561a98259ade86adf843` |
| `CuePhysTests/G4OutputSink.c` | `5cbcebed2631bb9baeb9d2987a0cd482ec046c1c31c20e52b3f5cbcec51f7cb9` |
| `CuePhys/App/CuePhysApp.swift` | `63b1cb29be78f50794c5ad0a2b3594f1d1b882049046bb05854d320635f74e53` |
| `project.yml` | `c892093cc79e3a04bdce5113f2b8b4748443f70c388b53fec32635083888088e` |

SHA只证明取材身份，不表示对未展开的整个App逐行审计。本轮完整读benchmark，adapter仅相关调用/定义，工程读取目标与打包边界。旧 `g4-release/SOURCE-PROVENANCE.json`仍记早期integrated源；最终候选身份以r5 manifest为准。已核r5 raw两文件SHA为 `87f5456e8863fdab8e2a42111e9fa279f8385c2dbe9dac0447519ad550c006f6` / `fb1e40642631027328881063a8d70c94ad2e858265889f6d2a2121ed933772fe`。

当前明确未闭合：launch实际兼容/完整分配观测、phase时基、共享runner载体迁移、实际5组仪器轮及native三轮。主控通知seq894仅构建参数失败后，已停止扩大本预飞；下一步先修独立能力微App的build动作参数，不准备或运行正式业务采样。
