# v76 · 读取语义核对

2026-11-27源码检查笔记，供W2冻结摘要合同；不代表W2实现或验收通过。依据为当前HistoryViewModel、StatisticsViewModel、TrainingGoalMetrics、DrillPracticeCounts及相关Record解码器。

|数据|历史页进入条件与日期|目标/统计|月概览|
|---|---|---|---|
|drill|按reportingDate分日/排序；补记的有效v1年月日载荷转本地公历中午，无法解读则回退date|计训练量；DrillEntry/Set按当前动作分类映射聚合，名称/单位保持保存时快照|计入；时间为reportingDate、时长为原字段|
|cognitive|按sessionId归属，不按时间推测合并；按startDate分日，却按endDate排序；无归属成绩不显示|计训练量，成绩与真实球台分开；首答分母、缺失测量值、评分版本/辅助状态分别保留|计入，即使没有可归属成绩也不自行过滤整个会话|
|tool|日期/时长/名称快照；无成绩，无详情箭头|不计训练量/目标/准确率，独立工具展示|计入|
|simulatedAccuracy|JSON解码、版本/ID/owner匹配且attempts非空；日期取record.startedAt|不计目标或真实准确率|验证活动后按session.reportingDate计入|
|separationPractice / twoBallPractice / kBallPractice / kickPractice / bankPractice / defensePractice|各自解码器、版本/ID/owner匹配且attempts非空；日期取record.startedAt|不计目标或真实准确率|同上|
|threeBallPractice|除解码/身份外，还执行isCompatible结构检查；attempts非空|不计目标或真实准确率|同上|
|massePractice / jumpPractice|统一SpatialQuiz解码器校验，ID/owner/mode.kind一致，firstAnswers非空|不计目标或真实准确率|同上|
|未知kind|目前不形成任何已知历史行|不计目标或真实准确率|现有hasRecordedActivity默认分支为true；重构不得悄悄收紧或删除数据|

## 不能混成一个标量的边界

- 源会话日期、历史分日日期、历史排序日期和月概览日期存在真实差异；摘要需要分别表达，不能统一取session.date。
- “摘要尚未构建”“合法无答题草稿”“有效活动”“不可读原载荷”需区分。不可读计数按种类保留，原记录不能因摘要构建失败被删改。
- 模拟练习的显示与首答/重练由各Record现有historyDetail及成绩访问器决定。读取有效性不能直接替换成更严格的写入检查，以免旧版合法记录消失。
- 动作库次数按owner过滤后，对DrillEntry.id去重累计；当前方法没有按Session.kind过滤，不按训练会话数或DrillSet数累计。
- 今日安排按scheduleItemId/最终trainingSessionId关联；完成课程的最终记录与早期部分记录分开，关联记录可能不在今日日期内。只做“date等于今天”的查询会漏关联。
- 内容映射改变会影响分类，却不改变已保存名称/单位。缓存需要内容映射版本，不能以数据条数作为失效键。
- 统计页的周/月/年是从当前日向前6天/1个月/1年起算，和个人页“当前自然月”不是一个范围；月柱状图又是最近四个7天段、年柱状图按自然月分桶。优化不顺带统一这些既有算法。
- 统计页内嵌的`AngleHistorySection`有自己的`AngleHistoryViewModel`、题型/成绩口径/时间范围选择，不能只替换StatisticsViewModel便宣布整页统计接入完成。首答、评分版本及辅助状态的分组需要保留。
- 工具BoardMemory是每账号/页面一个当前工作球形（覆盖写），不是一年累积的训练成绩；其工具活跃历史已在tool组覆盖。该目录不作为新增TrainingSession类型或训练量来源。

## 平台API核对与待实证项

Apple文档说明`propertiesToFetch`可指定属性，关系预取可减少逐个访问关系产生的存储读取；实际是否避免载荷物化仍须在本项目真实store测量，不能仅凭描述认定成本已解决。[属性选择](https://developer.apple.com/documentation/swiftdata/fetchdescriptor/propertiestofetch) · [关系预取](https://developer.apple.com/documentation/swiftdata/fetchdescriptor/relationshipkeypathsforprefetching)

`ModelContext.didSave`提供已插入/更新/删除模型的持久标识，`autosaveEnabled`控制框架自动提交。仅收到通知并不证明摘要与原记录在一个事务提交；不能把willSave回调当作可抛错的事务包装器。iOS17实际通知行为、提交失败、独立context和关系变更仍须验证。[提交通知](https://developer.apple.com/documentation/swiftdata/modelcontext/didsave) · [自动提交](https://developer.apple.com/documentation/swiftdata/modelcontext/autosaveenabled)

## 提交边界的补充核对

- `LocalSpatialQuizRepository.saveAtomically`及同类仓储保留各自的字段级undo；失败不能随意用整个context.rollback替代，否则会回退其他训练草稿。已有Record在写入者手中，后续摘要接入应复用其已判定值。
- `TrainingUtilityStore.saveManual/saveJournal`创建专用writer并关闭其autosave；成功后才同步调用方已持有对象。只监听App主context会漏掉实际提交者。可注入save闭包的故障测试须继续覆盖真正的提交边界。
- `CognitiveSessionRecorder.resolveSession`只准备会话，不提交；结果及会话由`LocalAngleTestRepository`一起保存。不能在resolveSession阶段提前发布修订。
- 收藏的三个UI入口（DrillListView.toggleFavorite、DrillDetailView.toggleFavorite、FavoriteDrillsView.removeFavorite）直接insert/delete，依赖自动保存；全局关闭autosave会改变现有功能，不能为摘要事务方便直接关掉。正式方案若决定改为显式提交，须补齐这些入口及错误处理并实际验证。
- 同步队列入队和处理也会context.save；同一context里可能带有其他待提交模型。只按“调用函数名是不是训练仓储”决定失效并不充分，需核对实际变更集合。

以上是源码事实与设计约束，尚未确定W2持久化方案，也未修改这些写入行为。

## 启动读取边界补查

- `ModelContainerFactory`每次打开都会执行`OwnerV4Migration.normalizeUnassigned`。当前实现对TrainingSession、AngleTestResult及其他四种模型先fetch全量，再在Swift内筛空owner/sentinel；即使迁移早已完成也发生全量读取。W4需验证按空owner/sentinel限定查询后仍可修复中断迁移，不能仅靠一次性版本标记跳过正确性检查。此处还没有修改。
- `V54DataMigration`首先读取UserActivePlan检查migrationVersion；未发现待迁移行便返回，后续关系读取只在实际迁移时执行。
- `CognitiveSessionBackfill.run`为nil sessionId历史成绩按owner/题型/时间补真会话，现有注释记录可选UUID nil谓词兼容问题，因此不能机械改谓词。启动runOnce标记是避免扫描的优化，不是数据正确性真源；任何后台化或摘要衔接都须保留幂等和现有不自动上传补建历史会话的规则。

### W2–W4实现前仍须实证的并发边界（仅候选分析）

- 若采用独立派生实体，保持现有11个V6模型源码不变，再用已冻结实体哈希与真实store证明升级；不能凭新类存在宣称迁移安全。
- 原始提交应给受影响逐记录摘要写入持久化修订/待重建标记，重解析放在提交之外；后台结果须校验同一owner/修订，删除后不可重建旧结果。
- 仅在后台计算结束时先查修订、随后save仍有检查与提交之间的竞争窗口。需要可证明的写入串行化/事务策略，不能假定SwiftData自动合并会正确拒绝旧摘要。
- 如果用统一save封装，覆盖面包括关系子项、认知成绩按sessionId关联、同步与账号迁移、SyncQueue意外提交已有挂起模型的路径；若改autosave，须先覆盖收藏等当前依赖自动保存的入口。若用willSave通知，也须证明通知中的修改、失败和所有context覆盖，而不能凭SDK API可用就定案。
- 测试中有自建精简Schema的容器；新增实体接线与兼容策略须明确，不能让缺实体异常掩盖生产容器漏接。缓存/结果修订与持久化逐记录修订是不同职责。

以上为待验证风险，不是已选定ADR，不代表W2已实施。
