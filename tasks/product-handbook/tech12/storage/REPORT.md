# 2026-12-21 本地持久化与重放验收

**旧版漏折算已复现，候选已通过本地 V1、V2 到 V7 的中断恢复。** 下面首段描述旧版。 同库 V2 → V3 正常升级后再开，四个动作的轮数保持 6、3、1、4。对照库在改列后跳过首次折算，即使下一进程重新判断，仍保留原组数 6、6、2、12。两库中计划、训练、动作、组、待办、认知父记录和角度子记录的七个 UUID 均保持。此结果说明改列与折算之间存在恢复缺口，未证明任何实际用户已经受影响。

## 复现与边界

在仓库根运行 `python3 -IB tasks/product-handbook/tech12/storage/run.py`。使用 macOS SwiftData、Node 25.4.0 内置 SQLite 和已安装的 backend 依赖。每次使用新临时目录并输出路径，保留试验库。全程离线、合成身份，无真实服务、App 容器、系统时钟修改或设备操作。脚本按行抽取当前源码，改版时需要复核行号。首次编译遇到宏沙箱限制、多余括号，随后修正主线程隔离与缺失常量。最终编译和八个 Swift、两个 Node 子进程均退出 0。退出成功包括**复现故障**，不能用作产品验收通过。生成 Swift SHA256 为 `310cc8b6304ac5db0d55051e13611c7ab2e80f278f521e17165bf0dd97cc7733`。

## sync.coverage

- `migration.swift:1-59` 分进程建库、升级、重开。原件 `CuePhys/Data/Models/QiuJiSchemaV2.swift:11-64`、`QiuJiSchemaV3.swift:7-191,200-205,221-272`，折算函数原版已冻结至 `legacy.swift:1-52`。两代完整九模型，单段轻量迁移。对照 `ModelContainerFactory.swift:55-62,122-130` 开库前查列，开库后折算。脚本将 CustomPlanDrill 绑定到历史 V3 模型，用 ModelContext.save 代替带读模型维护的 saveTrainingChanges。故障注入只省略对照库首次归一化调用，正常退出后重开，未强杀 App。旧列消失使生产判断返回 false。建议另案在移列前记录可恢复的原始剂量与对应 ID，并以原值重算，测试中断后重试与正常编辑后再开。不可对全部新库再次除以球形数。这一实验只验证单段，V7 另见下节，现网旧库和读模型重建未验。
- `probe.swift:79-143`、`relay.cjs` 和 `run.py:16-66` 使用 A、B 两个独立 SwiftData 存储。A 持久化训练、认知会话、角度与三条待办。第一个 Node 进程写入三行及一份自定义球形，不把结果交给 A。A 重开从数据库重新编码，第二个 Node 进程重放，三条状态从 201 变为 200，逐行比对服务记录 ID 与数量。球形以同一操作 ID 回放，版本仍为 1，回执仅一份，异内容返回 409，辅助线端点不存在返回 422。B 解码恢复，重开比对两端 UUID、认知父子、组序、单位相关数值、球形标识和时长。球形模板经 Swift 编解码核对球位、球键、名称、日期、顶点和连线，未写入 B 的球形资料库。
- 原件 `CuePhys/Data/Services/BackendSyncService.swift:6-221`、`APIClient.swift:62-88`、`SyncRestoreWorker.swift:205-284`，直接调用 DTO、日期解码及插入函数。球形存储字段取 `CustomFormationLibrary.swift:4-11`、`CustomFormationSession.swift:342-356`、`PositionPlayModels.swift:52-58`。后端执行 `backend/src/services/syncRecord.js:22-32` 和 `customFormation.js:10-76` 的校验、写入分支与回执处理，真实 Mongoose 模型校验，SQLite 适配器替代 MongoDB 查询、持久化及事务，账号判断用夹具。未执行 HTTP、实际队列清理、第二端分页去重、云端部署与索引、真机、删除和冲突副本。A 保留三条待办是本试验设计。不能据此声称生产丢回执已闭环。

## inventory.testcase.t03 与 inventory.testcase.t13

- `probe.swift:27-78` 使用 `CuePhys/Core/Components/BTSetInputGrid.swift:6-26,46-86` 和 `TrainingUtilityStore.swift:25-41`。已进 4 球，空值、零、3、负数、溢出、字母六种总数草稿均无效且原分不变，全角 １５ 纠正成功。使用 `TrainingCompletionDraft.swift:120-144,159-161` 的图写入段，在保存前显式回滚再用同一草稿重建，重开后按业务序号核对热身 5 组 0/50、专项 7 组 4/105、合计 4/155，首组 120 秒。真实摘要入口为 `TrainingReadSnapshot.swift:5-32`。未跑完整保存失败处理、今日编排、后台切回、键盘、页面历史与统计。
- `ActiveTrainingViewModel.swift:322-347` 的组计时对象传入上海年末 23:59 和次年 00:01，中途最小化并在第 85 秒再次出现，得到 120 秒。样例按这一组时长构造两分钟草稿并指定提交日期，另加开始时刻的一分钟认知记录。未跑整课 Date() 计时循环（同文件 778-820），未真实等待跨年。使用 `TrainingQuotaLedger.swift:54-118`，额度先预留，重开后从角度记录 ID 与日期构造并重复接收，原日 1 次。进程 TZ 上海、洛杉矶、上海，按 Calendar.current 验证实际时区和同批记录当地日期，天数 2、1、2，A 当前日额度 0、1、0。B 未建立独立额度账，输出的 quota 始终为 A 的账。未验证设备换区、真实模拟练习或完整周月年统计页。

## 末次输出节选

```text
PASS six invalid targets, correction, 120s interval, staged rollback and save
write A Asia/Shanghai PASS days 2 quota 0 score 4/155 pending 3
PASS SQLite service adapter 201 x3, template rev1, no response delivered
retry A Asia/Shanghai PASS days 2 quota 0 score 4/155 pending 3
PASS SQLite service adapter 200 x3, template receipt replay, 409/422
restore A Asia/Shanghai PASS days 2 quota 0 score 4/155 pending 3
restore B Asia/Shanghai PASS days 2 quota 0 score 4/155 pending 0
west A America/Los_Angeles PASS days 1 quota 1 score 4/155 pending 3
west B America/Los_Angeles PASS days 1 quota 1 score 4/155 pending 0
east A Asia/Shanghai PASS days 2 quota 0 score 4/155 pending 3
east B Asia/Shanghai PASS days 2 quota 0 score 4/155 pending 0
upgrade normal needsNormalization true rounds [6, 3, 1, 4] 7 IDs preserved
upgrade interrupted needsNormalization true rounds [6, 6, 2, 12] 7 IDs preserved
reopen normal needsNormalization false rounds [6, 3, 1, 4] 7 IDs preserved
reopen interrupted needsNormalization false rounds [6, 6, 2, 12] 7 IDs preserved
```

## 追加验证 · V1 和 V2 分别升级到 V7

旧版原件取 `CuePhys/App/CuePhysApp.swift:23-25` 生产磁盘入口、修改前 `ModelContainerFactory.swift:53-72,121-144`、`QiuJiSchemaV3.swift:241-271`。URL 入口和剂量函数保存在 `legacy-factory.swift`、`legacy.swift`。改列成功后才建新上下文写折算值，前一步不受后一步保存结果保护。V1 也引用 V2 的旧计划实体，见 `QiuJiSchemaV1.swift:20-24`。本次在容器构造返回后、折算前调用 `_exit(75)`，重新启动独立进程。SQLite quick_check 正常，但旧版重开均未补算。未强杀产品进程。

末版候选取 `QiuJiSchemaV3.swift:240-357`、`ModelContainerFactory.swift:55-61,120-127`。开库前记录库和行标识及旧剂量，重试以同库原值计算目标。实际在 macOS 同一物理文件上执行完整 Schema 迁移链，V1 至 V7 六段或 V2 至 V7 五段。实测两条路径的 Z_METADATA.Z_UUID 和四行 ZID（16 字节）及 ZDRILLID 均稳定。另核计划、训练关系、角度与待办 UUID，V1 共 10 个，V2 含认知父记录共 11 个。验证结果如下。

| 两种起始版本均覆盖 | 旧版 | 候选 |
|---|---|---|
| 正常重开 | 6、3、1、4 | 6、3、1、4 |
| 改列后退出 75，再开 | 6、6、2、12，漏折算 | 6、3、1、4 |
| 将保存前备份的同库标记放回已折算库，模拟保存后未清标 | 无标记机制 | 6、3、1、4，标记清除 |
| 正常迁移后第二项改为 5 再开 | 6、5、1、4 | 6、5、1、4 |
| 中断路径恢复后第二项改为 5 再开 | 6、5、2、12 | 6、5、1、4 |

**历史用户保护边界。** 另外以 V1、V2 各五个场景检查候选。旧版中断已改列、无标记时不猜测历史数据，仍是 6、6、2、12。放入同动作但异库标记也不处理。截断 JSON、同库标记缺行、用户编辑为 5 后重新放入原标记三种情形，末版均继续开库，原轮数不变，待处理标记移至一份 unresolved 文件，字节与原件完全相同。逐例重新启动后没有再次隔离。旧版已漏折算且没有原始凭据的库无法与用户合法编辑可靠区分。未故障注入实际磁盘不可读、隔离文件移动失败或锁超时。生产入口 `ModelContainerFactory.swift:69-70` 仍会在未处理的开库错误时 fatalError。

首轮候选对截断 JSON 抛 DecodingError，缺行和改值抛 inconsistentSnapshot，原值未变但存在阻断启动风险。该结果由试验捕获，末版已改为隔离，并重新执行四条迁移路径及十个保护场景。首轮生成源码 SHA256 为 `fbb433c1bb97565400cb2a9a4da25a9656c6dd0d5310d41af650043c74af532e` 和 `0bd973927beea53a9f90c146fbbbc887b1d43141aff078396c121f2e97c136c1`。

**复现方法。** 在本目录运行以下命令。第二条以第一条输出的 Scratch 目录为参数，LEGACY 和 CURRENT 对应前两次 v7.py 输出的临时目录，参数只应指向本次自己生成的测试文件。

```sh
python3 -IB run.py
python3 -IB interrupt.py "$BASELINE"
python3 -IB v7.py legacy
python3 -IB v7.py current
python3 -IB guards.py "$LEGACY" "$CURRENT"
python3 -IB check_tests.py "$CURRENT"
```

`interrupt.py` 对单段 V2→V3 实测退出 75，正常和中断的重开分歧与上表相同。首次复用缓存因 /var 与 /private/var 路径混用导致编译器崩溃，统一缓存路径后再测通过。V7 回归独立于上述单段，脚本 `v7.py:17-41` 使用同一套生产模型的持久化字段、Schema 和迁移计划、OwnerV4Migration、按 URL 开库入口。测试替换项为固定合成游客、V54 后处理空操作、读索引身份通知空操作、读记录初值常量、直接 context.save 代替 saveTrainingChanges，省略角度模型中未使用的非持久化计算属性。核了磁盘实体和归属，未验证完整 App、真实读索引、V54 今日编排、iOS 各运行时或断电损坏。

`v7.py:43-70` 和 `v7.swift` 为正常、中断、标记重放与改值的断言，`guards.py` 负责十个保护场景。子进程退出 75 仅限预设故障点。旧版生成器移除本轮新增的 OSLog 导入，经 SHA256 核实仍复现原始源码。后续复测可向 v7.py 提供 --cache，或向 guards.py 和 check_tests.py 追加缓存路径参数，复用本次 run.py 生成的 cache 目录。

**新增 XCTest。** `check_tests.py` 使用末版生成的模型宿主，移除退出注入，完整加入 `CuePhysTests/SwiftDataMigrationTests.swift`，同模块编译去除 @testable import CuePhys。swiftc -typecheck 与临时 bundle 编译均退出 0。xcrun xctest 只选中新增两项（原件第 330–381 行），分别核对通过行以及总数。macOS CLI 宿主结果不代表 iOS App target 的测试。摘要如下。

```text
testInterruptedDoseMigrationResumesAfterRenameAndDoesNotDivideTwice passed (0.066 seconds).
testPendingDoseMigrationRejectsUnexpectedAmountWithoutWritingOtherRows passed (0.038 seconds).
Executed 2 tests, with 0 failures (0 unexpected) in 0.104 (0.106) seconds
```

末版各脚本生成的 Swift SHA256 如下。

- 旧版 `263b6900af48ec20bdbddc0cbab6fd8ff16fa45d2d77dc66fa433179c0e320ab`
- 末版候选 `030ade85a760e7ad16ceb7e74394dee2cb6bf9a7123b517be419b00942fffe61`
- 保护场景 `501726b1649290fd9d8a9b75af0881cc2d6a2a2507febb9257e8e8c5e8fde837`
- XCTest `8df5b467e8b9ec9d370a802b90eea62ab754248df49869fa1cc77a7552cf6913`

## 同批混合值补充复验

第一次候选逐项允许旧组数或新轮数。如果原地改值并重新放回同库旧凭据，一组已经折算的条目和另一组恰好碰回旧值的条目可能同时存在。正常编辑会重建条目标识，这不是已观察到的用户数据丢失。最终实现先对照整个快照，只有全部仍为原始值才写入，已全部换算只清标，混合时隔离凭据。若库内所有值和标识都被人为恢复为旧状态，单凭旧凭据无法区分历史。

[最终实跑](replay.log)覆盖 V1、V2 正常与强退共四条路径、十个异常组合及两项 XCTest。第二项先检查非目标值，再检查逐条都可匹配但同批混合的 6、6、1，未改写且保留两份隔离文件。末版取 QiuJiSchemaV3.swift 第 244–293、329–361 行，SwiftDataMigrationTests.swift 第 337–393 行。上文候选摘要保留为历史。启动锁超时及真实旧库发生率未测。已有库若早已改列且无原值，仍无法自动回填。
