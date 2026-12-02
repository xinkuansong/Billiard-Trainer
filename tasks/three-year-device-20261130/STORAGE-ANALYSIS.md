# 三年压力库体积分析（2026-11-30，只读）

结论：791.22MiB是高密度、混合生命周期压力样本的实际SQLite大小，不能当作正常使用三年的容量预测。此前交付时“覆盖三年”的描述不等于真实三年生命周期模拟；这项区别须明确。

## 实测构成

使用与已导入库逐字节相同的phone-initial/default.store，SQLite immutable=1只读分析；未操作手机、未改代码/源库。扫描后原SHA仍保持。

| 项目 | MiB |
|---|---:|
| TrainingSession表（主要为详情payload） | 616.53 |
| TrainingReadRecord派生摘要 | 97.73 |
| 摘要唯一键索引 | 10.37 |
| AngleTestResult原答题记录 | 41.12 |
| 空闲整页 | 3.75 |

其余为事务变更记录/索引、组、动作条目及其他小表。页内未使用空间另有约49MiB，包含在各表已分配页中，不与上述重复相加。空闲整页不足以解释800MiB，清空WAL也不能解决本store的主要占用。

## 主因：测试生成器复制了大量active回放

全量解码所有非空payload：12480条状态为active，占压缩后payload约568.93MiB；其中7712条latestShot仍有轨迹/帧。active表示记录生命周期仍进行中，不等于完全没成绩；已答题的active记录也可以出现在历史并参与既有统计。

跳球1643条payload合计212.71MiB，扎杆1642条合计196.33MiB，两类合计409.04MiB，约占整库52%。其中active部分407.33MiB。解码最大样本证实主体是latestShot.physical内的逐帧空间轨迹，不是题目ID或最终分数；载荷本身已经使用LZFSE压缩。

同库跳球ended328条合计约0.95MiB、平均约3KiB；扎杆ended328条合计约0.77MiB、平均约2.4KiB。两类active均值分别约165/152KiB。不同状态样本题型不完全相同，不能把均值比当作同一条记录精简收益。

生成器`tasks/tab-performance-v76/fixture/TabPerformanceFixture.swift`仅把部分variant显式ended，其余answered/draft模板保持active；安装扩容循环重写ID与日期后逐条插入，未逐日走生产“结束上一轮→开始下一轮”的生命周期。它适合高负载/恢复状态覆盖，但长期保留了大量历史active快照。

现行`PracticeReplayRetention.swift`与`PracticeReplayMigration.swift`对active保守保留回放，已结束空间练习清理paths/sounds/camera。故“清理后的库”只代表经过当前可安全清理规则，不代表所有历史回放都已去除。生产`SpatialQuizSession.start`对当前兼容的旧active记录会先ended并原子保存；生成器直接插入绕过了这条路径。仍不能据此证明真实遗留/不兼容active记录永不累积，须独立盘点。

## 规模与后续边界

32850会话/1095生成天≈每天30条，另有73920答题结果，为高密度压力负载。读取摘要及索引约108.10MiB，是读取提速的额外空间，后续也需检查字段冗余，但不是本轮最大头。

若下一步获授权调整，应分开保留压力库与模拟真实生命周期的三年库；后者只保留确实可继续的当前回放，历史记录保留成绩、首答、计分依据和必要题目快照。不得直接把所有active改ended、按日期盲删或将本轮统计比较期望改小。精简后须逐字段/统计对拍，再实测容量，当前不给出未经验证的目标大小。

证据：`output/three-year-storage-analysis-20261130/breakdown.json`、`scan.log`、`analyze.py`。本轮仅分析，手机上的测试数据保持。
