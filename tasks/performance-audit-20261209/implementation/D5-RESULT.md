# D5 复用模板 ID 集合实施交接

> 当前状态：已集成；24个逻辑方法通过，旧档/pending/backup/IO及保存删除UI在Pad17通过。仍仅ID集合校验，G4待完成。下方首段保留最初交接时点，后续实际结果见文末。

2026-12-09；状态：**实现与回归源码已完成，尚未构建/运行，等待主控集中验收**。沿用当前会话模型，在既有 d05 独立工作树修改 1 个生产文件 + 1 个既有测试文件；没有改主树生产、工程配置、同步服务、数据库或网络服务。D4 的 6 个文件保持上一交付 SHA，未再修改。

## 生产范围

CustomFormationRepository.validate 把原用于重复 ID 检查的 Set 绑定为 templateIDs，再用于 metadata 的成员关系判断。逐模板 validated、重复/游标 guard、metadata canonical key、UUID/revision/generation/ack/deleted、pending 各 guard 及其错误顺序/文案均不变；Set 属于当前 archive，没有全局整档缓存。

其它变动只用于验证：repository 实例可设置 DEBUG namespace，实际 load/read/save/atomic-write/v1-backup/validate/ID-input/成员比较/通知边界记录次数；DEBUG 可选原线性 contains 比较分支，仍走同一真实 validator 和 IO。Release 使用 Set，probe 方法为空；不新增通用计数框架、不 reset Profiler。

**不做 no-op 减写**：包括空 transaction 在内，原 load/save/atomic 写与 formationStoreChanged 仍执行。ack、pending、receipt、墓碑、cursor、owner 文件、旧格式迁移/备份和通知消费者未改。save 把原 encode.write 拆为局部 bytes 后同样 atomic write，仅为准确标出写边界；没有延后写入或更改耐久协议。

## 新增测试与可回查计数

在 CustomFormationSyncTests.swift 的原类 extension 追加 3 个方法，继续使用原 setUp/tearDown 的唯一临时目录：

- `testMembershipWorkCountsAndPersistenceAreEquivalentAtScale`：T/M=0/0、0/5、1/1、100/150；从真实 save→load→无变化 transaction 进入，两种成员实现逐字段比较完整 archive（含 pending/receipt/cursor/错误/选择），确认原 IO/通知相同；比较器用错误 cursor 负控制。
- `testValidatorErrorsMatchLinearReferenceAndPreserveOriginalBytes`：14 类重复 ID、优先模板错误、cursor、metadata/墓碑/UUID、ack/revision、pending 错误；同一 fixture 给两种实现，错误类型/文案一致、原文件字节不变、failed-save 的写与通知计数为 0。无效成员/pending 若被跳过，这些断言会失败。
- `testLegacyBackupAndPendingArchiveRemainEquivalentWithObservedIOCounts`：真实 v1 文件经 load 备份/升级，再保存 pending/重读；原 v1-backup 字节、operationId、dirty 与所有 archive 字段相同，备份只写一次。

每方法输出 `public.json` XCTAttachment，分别为 `D5-membership-scale-observed-counts`、`D5-validator-errors-observed-counts`、`D5-legacy-observed-counts`。规模附件分 save/load/no-change transaction，记录实际 delta+cumulative；错误附件记录每个失败保存边界；旧档附件记录迁移与 pending 后累计。字段单位是实际调用/UUID 比较/Set 查询次数，不是毫秒。read/write 是 Data/atomic-write 尝试边界，不声称覆盖所有文件系统元数据操作或底层系统调用。

T=100/M=150 的本次固定三阶段候选断言：4 validate、2 load/read、2 save/write、1 notify、0 backupWrite、400 个已有 Set 的 ID 输入；原线性 UUID 比较 40200，候选 Set 查询 600。**这些是等待实际执行的断言，不是测得结果**；原 E03 的 88 validate 示例是另一条调用序列，没有冒充本次 fixture。

完整 selector 与源码 SHA 见 [D5-TESTS.json](D5-TESTS.json)：3 新增 + 原同类 17 + 4 个保存/损坏/owner 回归，共 24 个逻辑方法。全部 executed=0。排除真实/本地后端 integration 类；没有运行 App、数据库或设备。实际测试会操作自己的临时文件并发原通知，隔离宿主仍遵循 B00 合同。

## 当前验证与限制

本地 `git diff --check` 通过，静态核对 24 selector 的实际声明；没有自行构建。原线性参考是同一当前 validator 的 DEBUG 旧成员算法，不是旧二进制性能证据。计数时逐比较 probe 会有锁开销，时间/内存必须另用关闭探针的 Release 原/候选采样；不能以 40200/600 推提速倍率。既有 Set 寿命延长到 validate 结束，额外峰值/耗时尚未测。

任何旧档/pending/墓碑/owner/错误或必要保存通知差异均拒收；按本批机制回退，不清数据。源码本轮停止写入，交主控审读、冻结与定向测试；没有宣布 G1/G2/G3/G4/G5 通过。

| path | sha256 |
|---|---|
| `CuePhys/Data/Services/CustomFormationStore.swift` | `32ee574833f8085abcdf7e48cd90e0e6791c9a8f42683d9fee00b95397aecc5e` |
| `CuePhysTests/CustomFormationSyncTests.swift` | `f873401d9fd1bf92be79bff07681b4394d8c2d77ba6746a846bf2051f65dfa34` |

## 集成r2实测更新

24逻辑方法全部通过。100模板/150metadata实际40,200线性比较→600 Set查询，save/write/read/load/notify次数保持。14类错误与原字节、迁移备份及pending/ack/重试通过；这不等于Release耗时或真机性能已过。 见[本轮完整结果](INTEGRATED-R2-RESULT.md)，原执行0/待执行描述为子智能体交接时点。生产文件在修订夹具期间未变化。
