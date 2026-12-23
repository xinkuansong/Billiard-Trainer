# T02 与 T03 · 新增离线断言

本次仅追加方法，尚未据此判定通过。运行及结果归主控。候选选择器如下。

|选择器|新增可判定事实|
|---|---|
|CuePhysTests/ActiveTrainingViewModelTests/testHandbookPausedCoursePersistsOnlyActiveMinutes|注入连续时钟，59.75 秒后暂停 185 秒，再计 60.5 秒，结束。暂停显示 59 秒，结束 120 秒，新上下文读到且仅读到一条 2 分钟记录。|
|CuePhysTests/ActiveTrainingViewModelTests/testHandbookSnakeAllSetsCommitOnce|从动作库排入初级蛇彩并启动，关闭组间休息，按不同成绩完成全部 16 组。总结比较逐组得分、前八组 15 球与后八组 5 球。两次调用保存，期望仅成功提交一次。新上下文核唯一会话、明细、16 个组号及两种球形标识、编排完成关联及唯一同步队列项。|
|CuePhysTests/V54ScheduleDomainTests/testHandbookReorderedScheduleSurvivesRemovalAndReopen|同日加入半台、定杆、蛇彩。重排为蛇彩、半台、定杆并独立读回，删除中间项，再以新上下文查当天，核余项身份、顺序、原快照和库中数量。|

旧方法分别检查过整秒累计、二次保存的会话数量、单组时间及两项排序。本次补跨分钟到落库、完整蛇彩组位与实际提交调用、三项排序后删中项再读。未重跑旧方法。1412 的早结束 UI 记录仍只说明目标量，详见[原表](../../focus/dosage.tsv)。

使用内存 SwiftData，蛇彩使用允许访问的测试策略，时钟为注入值。上述方法不验证真实权益、实桌打球、拖拽手势、实际后台或跨进程恢复。提交计数仅指训练保存回调中的成功 save，不计排课和开始的写入，也不等同磁盘事务或云端回执。

静态核对通过 git diff --check。追加前 ActiveTrainingViewModelTests.swift 的 1841 行、V54ScheduleDomainTests.swift 的 1367 行均与追加后相应前缀 SHA-256 相同。
