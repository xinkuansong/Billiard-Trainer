# W0a · 入口、存储与数据规格冻结

2026-11-27（北京时间）。用户已恢复授权连续执行v76.1。此批是源码盘点和夹具规格；不把后续造数或性能结果预记为通过。

## 源码检查结果

[完整命中清单](W0a-source-inventory.json)记录当前47个源码文件的183处模型创建、保存、载荷替换、删除或独立存储引用，包含仅测试启动参数可触发的fixture路径；后续接入修订通知时要逐项分类，不能将这些命中一律改成生产发布。

|入口／写入域|存储与提交边界|消费者／验证方法|
|---|---|---|
|正式训练／课程／模板／单动作|ActiveTrainingViewModel.save相关事务：TrainingSession→DrillEntry→DrillSet；关联scheduleItem／plan／lesson|今日投影、模板／动作次数、历史明细、训练统计；由内容剂量和成功提交清单独立计算预期|
|补记／心得／明细编辑删除|TrainingUtilityStore、TrainingNotesView、TrainingDetailView、LocalTrainingSessionRepository；按保存成功发布|补记reportingDate、本月概览、日历；同条数改日期／时长／成绩与关系删除|
|认知成绩|CognitiveSessionRecorder、LocalAngleTestRepository；AngleTestResult关联cognitive Session；Backfill兼容旧无归属|History认知分组、Statistics、周目标；7种已知quizType和新元数据/旧无元数据|
|工具活跃|ToolUsageTracker，五个ToolUsageEntry，成功保存TrainingSession|历史工具项和本月；无DrillSet、无准确率|
|十种模拟kind|九个Local*Practice／SpatialQuiz仓储，saveAtomically编码→保存→同步入队；载荷ID/owner/版本一致|History各assemble路径、对应详情／恢复／回放、本月已记录活动判定；逐模板与逐记录解码核对|
|同步／账号|SyncRestoreService DTO重建与save；OwnerTransferService归属及载荷重编码；AccountDataCoordinator清理／恢复|读取修订合并、账号快照失效、删除晚到任务；本轮离线夹具，不触发真实服务|
|计划／今日安排|CustomPlanBuilderViewModel、PlanProgressService、TodayTrainingScheduleService、DrillTrainingPlanService|训练首页建议／待练／已完成、课程角色、模板计数；调用现有安排服务构造完整payload|
|认知恢复|SceneTrainingPersistence→TrainingCheckpointStore<SceneTrainingCheckpoint>，按owner/project文件|真实认知入口恢复、最新checkpoint；不混入新增成绩|
|多球走位|MultiBallPracticeController.saveCheckpoint；TrainingCheckpointStore<Checkpoint>|hasCheckpoint、入口attach／恢复；按真实Controller保存多状态，不造新的Session.kind|
|蛇彩（W0c补查）|SnakePracticeController→SnakePracticeHistory，UserDefaults的最近10条＋1条active|SnakePracticeSettingsView真实读取；进入时中断归档、容量截取；不进入TrainingSession、目标或同步。初版盘点漏项，补充验证前不得称全入口覆盖完成|
|每日清台|DailyClearanceStore的draft/completion/usedDay；工具历史另记|TrainingHome.refreshDailyClearanceState、每日入口；互斥快照轮换及跨日丢弃|
|自定义球形|CustomFormationRepository事务写模板，CustomFormationProgressStore独立进度|模板列表与CustomFormationSession.load/save；恢复匹配、改名保持、布局变化失效|
|运行中正式训练|AppRouter持有ActiveTrainingViewModel，最小化与恢复|通过UI开始、最小化、切页、恢复；不伪造其不存在的持久化形式|

模型、来源和读写符号均已直接核查，锚点详见主方案和数据合同。不存在将多球／每日当前状态强行塞成新历史kind的设计。

## 冻结的生成规格

- [精确类型分配](W0a-dataset-allocation.json)：固定2026-11-27北京时间中午基准、种子20261127、13种kind按25/15/10/十项5权重和最大余数分配。四档总数机器校验为0/1280/3650/10950。
- 每一模拟kind至少3个不同题源／球形，适用2D／3D、草稿／有效已答分别分配；当前支持的轨迹／自由、子模式、首答／重练／结束由真实Record API建立。仅改UUID不计不同内容。
- 针对每模板记录kind、来源内容ID、状态、视图、模式、有效题数、首答／最新成绩、编码前后字节与哈希；模板先往返校验再扩展实例。固定轮转按每个子集合独立计数，禁止整除巧合漏掉3D草稿。
- 正式训练使用DrillUnitLabel及TrainingDoseResolver；来源使用ScheduledTrainingBlock完整快照；认知使用SceneTrainingRun.metadata，旧格式单独标记；工具不添加成绩关系。
- 大载荷组仍为3650条且类型/日期不变，优先选择真实较大有效模板，必须用实际字节证明变大；各kind定位小组和异常边界分开。
- 每日清台、计划和恢复等当前状态采用可切换的命名快照；合成库与本App之外的defaults、Keychain及真实同步隔离。

## 验收实现分工

生成清单独立累计行数／类型／有效活动／日历日／时长／连续天数／周目标、drill和模板次数、真实成绩分子分母。数据读取方另外调用生产方法比较，不能两侧共用生产聚合。所有正常记录需成功解码，异常集逐项符合拒绝／保留合同。UI消费按矩阵每类打开一个代表性条目，额外状态走实际入口；性能轮只在这些夹具校验成功后开始。

快照预检必须包含`.gitattributes`、project.yml／生成工程、资源／题库和编译脚本。编译、生成、重开校验、UI消费、性能采集分别记状态与证据。失败立即保存，不修改断言凑通过。

**W0a完成条件：** 上述入口映射、生成方法、读取验证与独立预期均已定义；13-kind权重与四档总数脚本校验通过。W0b尚需把规格完整实现和运行，W0c尚无测试结果。

补充读取口径与易混淆日期/归属边界见[读取语义核对](READ-SEMANTICS.md)。BoardMemory是覆盖写的当前工具球形，不是累积训练成绩；工具使用记录已由tool夹具覆盖。

另以不限context变量名的方式补扫[74处提交/可注入保存锚点](W0a-commit-boundaries.json)，覆盖33个文件，含V54DataMigration及saveAction/save(writer)边界。该清单包含调试夹具和默认保存闭包，不等同74个独立生产事务；W3接入时按实际入口分类，避免只替换context.save而漏掉专用writer。
