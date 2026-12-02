# 回放数据的长期存储核查

2026-11-30，用户在 v78 执行中澄清：详细轨迹和相关回放属于临时数据，状态变化、用途失效后可以释放；长期保留成绩事实。这是新的生命周期要求，不把先前的全 payload 原字节不变要求解释为必须永久保存失效回放。

本卡保留最初只读发现。现行实施与验证见[R1](R1.md)、[R2](R2.md)及[执行入口](CURRENT.md)：新写入生命周期与历史载荷白名单清理已接入，三年模拟库已执行并审计；尚未清理真实设备。

## 已确认

- `SpatialQuizRecord.latestShot.physical.paths` 保存时间、位置、旋转、显隐；`SpatialPracticeRecord.freeze` 使用事件时刻及最高240Hz的展示采样，静止重复段已有压缩。
- 空间练习首答独立保存 input/facts/outcome/receipt，完整回放仅在 latestShot；正常换题会清空 latestShot，但结束、完成或分段归档仍可能把它写进历史。
- `LocalSpatialQuizRepository.saveAtomically` 将整份压缩记录写入 TrainingSession.sourcePayloadSnapshot，并沿现有同步队列上传。
- Bank 等练习的首答账本与 latestShot 已分开；分离角的 attempts 仍包含完整 SeparationShot。抽查的一条首答/末杆相同样本，在 attempts 与 latestShot 同时出现 frames/trajectory。
- 部分结束页支持 reviewLastQuestion。成绩已提交不等于当前回放用途已结束；只修改 status 后清空回放会破坏这段交互。
- 现行部分记录解码/有效性校验与物理载荷绑定，需先明确长期账本与临时回放的读取合同，不能直接移除必填JSON字段。

## 实测体量

只读 L3 合成压力库：32850会话、73920答题。原训练payload总计765628752B；跳球260339355B、扎杆237459135B，合计约474.74MiB，占payload约65.02%。这两类并非全部都是轨迹，抽样解压确认主要体积在 latestShot.physical.paths；不是普通用户三年用量预测。

统计摘要原JSON约51MiB（TrainingSession 22756203B、AngleTestResult 30723601B），与原训练payload分开。不能将数据库文件空闲页/WAL/诊断报告统称轨迹占用。

原始证据：run 77b00ae1444846c4bb93d23e9fc911a7 的 evidence/storage-analysis-20261130。payload-breakdown.json 的字段bytes为Foundation重新序列化口径，浮点表达可能变长，不能直接除以原rawBytes；storedBytes是实际原载荷字节。

## 用户确认的方向与待细化边界

1. 长期账本保存业务ID/owner、日期/时长、题目与规则版本、首答/复练与成绩、必要判定事实；不以轨迹是否存在决定成绩是否有效。
2. 完整物理回放、帧数组、展示音效和相机快照由当前交互状态持有。换题、有效结果被替代、结束回看流程、重置等节点释放对应已失效副本。
3. 仍支持回看上一题/重打/当前题比较时保留相关引用；仅切Tab、进后台不能自动视为练习结束。可恢复的进行中练习需要最小恢复状态及仍有效的回放。
4. 新状态保存成功后再释放旧临时数据；失败保留可重试现场。账号隔离、旧异步回调不能写回已失效回放、云端恢复不能把已清理载荷重新带回，均需覆盖。
5. 逐练习列出永久字段/临时字段/实际消费者/释放事件，补旧格式兼容、统计逐值对拍和事务失败测试后实施。现有历史批量迁移与新写入释放分开设计；本轮未据此直接删除旧库字段。

以上边界已纳入v78.1：三年压力样本精简3,507条旧载荷、去掉137,889,476字节（约131.5MiB），11张业务表的非白名单字段和已有摘要保持。旧统计分类并列不稳定导致严格重算对拍未全过，详见[独立观察](LEGACY-STATISTICS-OBSERVATION.md)；不将原字段审计通过写成全部统计验收通过。真实设备与整体性能验收仍待W4/W5完成。
