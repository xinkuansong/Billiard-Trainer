# 周期性保存的检查点峰值（首次定位更正）

2026-11-30，W4未通过项。原始证据位于受管run `77b00ae1444846c4bb93d23e9fc911a7` 的 `evidence/w4-delete-benchmark01` 与 `w4-first-save-sample02`。

## 已证实

- 同一三年冻结库，每种40次仓储操作。新增/修改主线程同步体p95分别1.702/1.840ms，但修改最大316.176ms；该次底层save为315.953ms。该峰值实际在第54次操作，不是首次关系保存；首个update为6.535ms。
- 独立采样轮的主线程调用栈是 `LocalTrainingSessionRepository.update → TrainingReadCommit.persist → CoreData save/commitTransaction → WAL hook → sqlite3_wal_checkpoint_v2 → pwrite`。更新分支268个样本中212落检查点；采样计数不是精确耗时占比。
- 这是独立数据宿主的诊断；原生prepared01同类最大59.505ms，不能把316ms直接称为用户真机实测。
- 冻结源与首次打开库的WAL长度为0。后续文件尺寸诊断确认峰值发生于本轮写入使WAL跨过约4MB时，不是已经证实的旧日志残留。

SQLite官方说明，自动检查点可以在触发阈值的提交线程上执行，因而少数提交可能比其他提交慢。此说明解释栈的机制，不代替对CoreData配置及本次实际写入量的测量。[SQLite WAL](https://www.sqlite.org/wal.html#performance_considerations)

## 处理边界

删除已转独占后台context，双系统数据回归通过；新增和修改仍涉及主context中的活模型及未保存关系。不能把这些对象或context直接送到后台，也不能用全量rollback抹掉其他草稿。

不直接改CoreData私有SQLite连接、不关闭检查点或降低同步持久性。前台保存的后台化若继续实施，必须先建立值快照与独占事务的明确所有权，保留失败后的可重试草稿、同事务派生/同步意图、提交后模型一致性及账号/取消语义；不能用“异步调用”冒充SQL已经离开主线程。

下一步先补诊断：每次操作计时前后只读取文件尺寸，记录打开库时的尺寸。文件长度不等于WAL有效帧数，这项测量不单独证明检查点工作量。不得用观测文件尺寸的轮次替代原无该探针的基准。原生后台删除候选的两轮连续测试独立进行，宿主和二进制保持冻结。

## 追加实测：修正首次保存归因

`w4-checkpoint-size01` 1/1通过、0跳过/Runtime警告。首次打开WAL为0，第一笔create后86,552B、第一笔update后160,712B；首个update的save为7.656ms。峰值在第54次操作（update），save258.223ms，前后WAL长度4,054,112→4,140,632B，与此前捕获的检查点栈相符。回查`w4-delete-benchmark01`和`w4-first-save-sample02`，最大save也均在第54次操作，首个update分别6.535/8.676ms。此前多处“首次关系save”表述错误，应读作“周期性检查点峰值”，原始报告未改变。

诊断调用的是生产LocalTrainingSessionRepository API，仓储增改不是正式训练结束页的完整保存路径。`ActiveTrainingViewModel.saveTraining`和`TrainingUtilityStore.saveScores/saveNote`仍有各自事务边界；不能只迁移此诊断仓储的增改方法便宣称所有用户保存都已后台化。正式训练结束还涉及安排/计划推进及已注册UI模型发布，需要按原子性合同处理。
