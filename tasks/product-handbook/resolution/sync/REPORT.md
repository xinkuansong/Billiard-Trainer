# sync.coverage 补证 · 2026-12-21

查阅资料代 `e4e46bb7448252193384`。从仓库根执行 `python3 -IB tasks/product-handbook/resolution/sync/check.py`，本次 10 项核对通过。前 5 项检查当前源码的特定声明，后 5 项读取本机历史日志，日志缺失会报错。未运行 App、服务或数据库，未复跑历史用例。以下路径均相对仓库根。

## 同步覆盖边界

- `scripts/verify_sync_schema_alignment.py:76-83,276-343` 登记训练与角度两个传输模型。模拟练习和工具可复用训练通道，见 `CuePhys/Data/Repositories/Local/LocalAccuracyPracticeRepository.swift:76`、`CuePhys/Data/Services/ToolUsageTracker.swift:83`。认知答题可同时产生角度成绩及父训练待办，见 `LocalAngleTestRepository.swift:60-64`。因此不能用训练行数等同于所有成绩数。
- `CuePhys/Data/Services/AccountDataCoordinator.swift:264-280` 在上传队列和恢复后还同步自定义球形。此独立通道未登记于上述检查器。本次比对 `CustomFormationStore.swift:70-85`、`backend/src/models/CustomFormation.js:2-11`（去除服务端 userId）与 `backend/src/services/customFormation.js:45-47` 的 recordOf，clientId、revision、deleted、schemaVersion、template、modifiedAt 六个顶层字段名一致。template 是 Mixed，字段名比对不证明嵌套内容、类型、日期、可选值及请求体兼容。资料和头像另走 `BackendSyncService.swift:415-443`，公开动作另有 `backend/src/routes/drills.js`，均不能计入这两个模型的验证。
- 游客合并需同步已开启并确认，`AccountDataCoordinator.swift:179-207` 分别调用 OwnerTransferService 和球形仓库，再执行完整推拉。拒绝仍可同步账号自身。收藏、激活计划、自建计划和今日安排出现在 `OwnerTransferService.swift:343-384` 的本地归属查询中，不能据此认定上传。仅在 `BackendSyncService.swift:394` 找到 migrateLocalSessions 的定义，不能据此声称当前合并已走批量接口。

## 重试和去重

1. `SyncQueueManager.swift:134-159,193-210,275-294` 先后核查身份及同步选择，只收集成功待办的 UUID。拒绝与临时失败均保留，单条角度删除无处理能力，训练可按 clientId 删除。协调器失败重试延迟初值 5 秒，翻倍至最多 300 秒，另有 1 秒调度路径，见 `AccountDataCoordinator.swift:79-91,244-299`。
2. 两个 POST 路由共用 `backend/src/services/syncRecord.js:22-32`，按 userId 与 clientId 找旧行并保存，新增返回 201，已有返回 200。两模型均声明复合唯一索引。相同标识的新内容仍可更新，不能推断重复请求完全无副作用。下行按本账号已有 ID 保护本机，训练还过滤待删除项，见 `SyncRestoreWorker.swift:55-74,147-189`。远端硬删没有删除广播。
3. 球形走 PUT、DELETE 与按游标 GET，见 `CustomFormationSyncService.swift:22-30,43-79`。客户端复用 pending，按 operationId 确认，冲突时可另存本地副本，见 `CustomFormationStore.swift:271-310`。服务端事务内按账号与 operationId 查回执，同内容返回旧记录，异内容拒绝 409，版本冲突另行返回。计数器在查回执前递增，序号可有间隔，不能用游标差推算新增行数，见 `backend/src/services/customFormation.js:50-84`。

## 实际回查的历史证据

- `tasks/account-data-reliability-20261204/B2.md:27-29` 对应原日志 142 项零失败，抽核超时保留重试意图、上传被拒保留和停用队列。B3.md 所列 iOS 26.3.1 与 17.0 两份日志各 146 项零失败，均核到重开 SQLite、训练和角度各 601 条重放、后页失败保留已提交行且不推进锚点再重放不重复。脚本列出三份日志的 run 和方法。历史快照与当前实现未做二进制等价认定。
- `output/account-data-reliability-20261204/b3-http-pagination.log` 两个接口各 1201 条同时间戳、7 页，均有账号隔离、范围、稳定上界、增量与非法游标通过记录。此项与上面的客户端测试分开。另据 `tasks/launch-20261110/游客与云同步验证.md:3-15`，早期 App 至本地 Mongo 逐条对照限训练，角度与球形读取请求不能证明逐行一致。

## 升级范围与剩余证据

`CuePhys/Data/Models/QiuJiSchemaV3.swift:193-218` 声明 V1 到 V7 六段轻量迁移。`ModelContainerFactory.swift:55-62,122-130` 还在开库前判断、开库后按需折算旧计划剂量。SQLite 同版重开不能覆盖这一过程。B6.md:36-42 仅证明当次同包覆盖后旧 83 条训练和 87 条读记录保持，额外新增未归因。`tasks/launch-20261110/CuePhys改名完整整改方案_v1.md:190` 已取消改名跨容器历史导入工程，不能把它列作首发阻塞。

仍需针对拟升级的同容器版本拿升级前后同一批样本，核对训练关系、答题父子、旧剂量折算只执行一次、读模型与待办。另需对目标部署版本及实际索引取证，在授权隔离环境模拟服务端成功后丢回执、重试和第二端恢复，逐条核对两类记录及球形嵌套模板、冲突副本和删除标记。现有分段证据未覆盖这条完整链路。
