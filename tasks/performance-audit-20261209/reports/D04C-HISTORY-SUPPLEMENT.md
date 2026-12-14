# D04C 补审：历史、统计、详情与编辑

2026-12-09；审查者 `audit_x02_challenge`；冻结源码 `c9a35029451b7648a63532272dfed29173fceeea`。按主仓 `D04-PARTITIONS.json` 的 History 精确集合，**12/12 Swift 文件完整阅读，0 项运行验证**。逐文件 SHA、事实与剩余缺口见 [D04C-HISTORY.json](../coverage/D04C-HISTORY.json)。仅新增这两份文档，未改源码、测试或现有报告，未构建、操作设备或访问真实用户数据。

结论：当前历史/统计已经走派生摘要、请求缓存、后台存储执行器及发布校验，旧 `loadSessions` 全量模型路径不能当现行首页负载。保留两项页层验证候选：详情正文同步检查来源，以及大型单条记录编辑页的冷草稿/控件成本。均未证明造成当前 iPad 每日清台低帧率。局部编号 HIST-01/02 供 D04C 主报告合并，不重复占全局编号。

## 当前实际路径与已有保护

| 场景 | 实际入口/执行位置 | 已确认边界与保护 |
|---|---|---|
| 历史首页/日期切换 | MainTabView:60 → HistoryCalendarView；`:77–82` 的 task → HistoryViewModel:698–757 → TrainingReadService.historyMonth/historyDay | 只有 history Tab、历史分段、scenePhase active 才发起；月/日请求分离，读取纯 summary；日期/owner/contentVersion/revision/memory 参与缓存和发布有效性，不把旧日期结果挂在新标题下 |
| 月标记与每日列表 | HistoryViewModel:703–708 请求月份；:738–750 请求日与 cursor，limit=64；HistoryCalendarView:309–330 显示当页 summary | 日列表每页 64 项，翻页替换数组而非无限累积；后页在写入版本变动时回到第一页。月卡 42 格，有字典 marker 查询，不是 42 次遍历全部原始历史 |
| 保活/恢复 | HistoryCalendarView:63–73 保留历史，统计首次访问后才创建；:84–93 日切/时区/恢复通知更新 clock 或 reset；:97–100 详情返回刷新 | 隐藏分段保留状态但 task 有 active 条件；Task.checkCancellation、month/day gate、范围与代次检查防旧发布。页面取消不等于所有后台准备瞬停，底层 lease/cache 取消由 D05 复核 |
| 统计周/月/年 | StatisticsView:101–113 → TrainingAnalyticsPageState.load → service.analytics；StatisticsViewModel:91–104 定义当前与上一期间 | readSummary 提供聚合值，旧 sessions 数组不是现行统计数据源；请求范围、账号、本地/内存版本和可见性校验，首次/刷新/失败分开；统计嵌套 AngleHistorySection 属 D04A |
| 训练详情 | HistoryCalendarView:102–105 打开 TrainingDetailView；同页也可由训练首页、心得和路由打开 | loadSession:472–478 按 owner+id 获取选中记录；详情展开该条记录 entries/sets，非全部历史；详情 task 取分类映射，不每帧 fetch 全库 |
| 认知详情 | HistorySummaryRow:39–44 非 scene 类型才可点击 → HistoryCognitiveDetailView → HistoryCognitiveDetailLoader | 会话查询 fetchLimit=1，答案按 owner+sessionId 查询；同步 MainActor 取该会话全部答案并排序，取消检查在同步读取后。长会话首开需量，但不能说所有 scene 历史卡都加载答案详情 |
| 编辑/心得/删除 | TrainingDetailView:507–554；TrainingDataEditorView:370–384 | 输入改本地 draft；明确保存才调用 TrainingUtilityStore/LocalTrainingSessionRepository；saving/savingAction 防重复。saveScores/saveNote 通过 TrainingForegroundWriter 的后台 ModelActor 事务，成功再发布，非逐键落库 |
| 预览/恢复夹具 | TrainingReadPreview.swift 全文件 | Preview 用 in-memory 容器；AccountDataUIFixture 虽定义在 DEBUG，实际消费者 CuePhysApp:134–150 还要求 simulator、三个显式 fixture flags。不得把其全量 ledger JSON 解码和 restoreTask 视为正常 iPad 恢复负载 |

`HistoryAccessController` 的免费 60 天是访问权限口径；不能把它当查询仅保留 60 天的性能上限。History 这 12 个文件没有用户搜索框或逐字符搜索链；心得搜索在 D04B 的 TrainingNotesView，不能重复归入本域。

## 必须保留的反证

1. `HistoryViewModel.loadSessions:763–824` 和 `StatisticsViewModel.loadSessions:449–468` 确实包含 fetchAll，但生产目录搜索只见定义，正式两个页面调用的是 read API。测试仍直接调用旧路径；静态旧路径开销不能代替现行页面成本。`inferAngleSessions` 在 CognitiveSessionBackfill:46 仍有代码调用，但主控/D05检索未找到当前App调用CognitiveSessionBackfill.run；这仅证明辅助方法间关系，不证明现行回填入口可达，不能当正常启动负载；`hasRecordedActivity` 也被 Profile 的旧汇总 helper 引用，是否活跃由该域负责。
2. 统计 VM 多数 computed property 先读 readSummary。不能因同文件保留 filteredSessions、nested reduce，就称每次 SwiftUI body 全表聚合。当前 chart 仍多次生成少量 durationBarData、DateFormatter 和 UUID，日历也重建 42 个随机 ID 的 CalendarDay；这是小而有界的派生/身份候选，尚无证据高于数据库/大记录首开，不独立登记为瓶颈。
3. TrainingReadService:279–353 有 month/day/analytics cache；TrainingReadStore:30–60,134–158 在后台队列创建 ModelActor context，TrainingAnalyticsRead:16–33 按报告期间分页累积 summary。不能说“await 外壳里仍读取主线程全部模型”。分类映射构建/哈希、UI 格式化和详情获取仍有 MainActor 工作，后台化不是零主线程成本。
4. **每日分页只限定输出，不限定冷请求扫描工作为 64 条。** TrainingHistoryRead:66–89,110–132 每次冷 cursor 请求扫描该日日期候选（查询边界向前后各扩一天，再按 civil date 精确过滤），每次保留不超过 limit+1 并排序；不同 cursor 可重扫候选。同日记录密集时工作随候选数增长；cache 命中可复用。已反馈主控交 D05 合并，不另开重复底层发现。全局准备/availability 的剩余工作也由 D05 统一判断。

## HIST-01：详情正文构建同步读取来源存在性

- **机制确认，优先级 P2 验证候选。** `TrainingDetailView.contentView:174–175` 每次正文评估调用 `sourceBreadcrumb:233–239`，先执行 `sourceStillExists:279–295`。官方计划分支调 `PlanContentService.decodePlanFromBundle:334–340`，动作库分支调 `DrillContentService.decodeDrillFromBundle:544–550`，均直接 Data(contentsOf:) + JSONDecoder，无本函数级结果缓存；自建模板分支在主 context 做 fetchCount。
- 这不是只有点击来源时检查：点击 `navigateToSource:300–301` 还再查一次。来源元数据齐全的正式记录可达；sourceKind 不匹配/缺 ID 会早退。磁盘页缓存可能减 IO，但不能消除重复解码本身；调用次数取决于真实 body 评估频率，不能按每帧推算。文件通常有限，也未测当前计划/动作 JSON 尺寸，不能直接定为明显卡顿根因。
- **最小验证**：同一记录对照 official/template/library/无来源，首次进入、热重入、开关分享/编辑弹层、编辑保存后重建正文；计 body/sourceStillExists、文件读/解码/fetchCount 次数与主线程时间。按来源文件大小记录，不把一次 detail 首开总耗时全部归给来源检查。
- **候选方向，未实施**：在记录/来源版本变化时维护可复用存在性快照，点击时仍可重新确认；必须保留来源删除后的不可导航状态及 owner 隔离。

## HIST-02：单条大记录编辑首开同步生成全部草稿并构建全部输入行

- **机制确认，优先级 P2 验证候选。** `TrainingDetailView:132–135` 创建编辑页；`TrainingDataEditorView.init:192–195` 同步 `TrainingDataDraft(session:)`。`:60–84` 排序全部 entries/sets，每 entry 调 formationProvider；默认 `:47–51` 取 DrillTryoutBoardStore.formations。后者 `:75–96` 在 lock 内检查缓存；冷 miss 枚举 Bundle 球形目录并读取/解码对应序列。`cacheCapacity=16 / cacheByteBudget=4 MiB` 是既有反证，不能说每次都冷解码，也不能把编码字节预算当实际 heap。
- UI `:200–205,238–264` 是普通 VStack/ForEach，未分页或使用 Lazy 容器；每组 `:300–319` 创建进球、目标、秒数三个原生 TextField，规模随本条记录组数增长。详情自身 `TrainingDetailView:179–185,328–365` 也一次展开全部组并重做若干 reduce/sort。它不是 D06-003 的每字段自建全套键盘，不能套用那条分配数量。
- **反证**：只加载选中记录，没有全用户 history 草稿；draft 是本地值，输入没有 IO 保存。formation 集在草稿构造时获得，非每个按键重新加载；每组校验是小常数，整 draft 验证在保存时进行。保存单飞、不可滑动关闭期间和后台 writer 已有保护。SwiftUI 可能重新调用 init，但其频率与实际控件实例数需实测，不把 State(initialValue:) 等同每键重建全部 draft。
- **最小验证**：选中记录 1/10/30 个动作、每动作 1/10/50 组；分别冷/热开编辑、聚焦与连续输入、保存/失败重试/取消。记录草稿形成、cache miss/lock 等待、UITextField 数/分配、首可交互时刻和输入长帧；同时确保取消不修改记录、保存统计值和快照不变。用离线隔离夹具，未对真实数据执行。
- **候选方向，未实施**：在证实成本后拆分冷准备与界面呈现、按需创建行和可选球形数据；保持组顺序、历史文本/单位快照与保存事务边界。

## 未独立列为缺陷的运行缺口

- 认知详情按单会话读取所有答案，CognitiveSessionItem.make 会排序并提取 trainingMetadata；单会话答案数、首开时间、退出途中发布和 SwiftData fault 量未测。新 scene 卡本身不提供此详情按钮，因此需选实际可点击类型。
- 快速连续换月份/日期/统计范围后，旧读取的 CPU 尾部与 cache 同 key 合并、任务取消传播要与 D05 一起验证；本页的发布 guard 不能独自证明底层已停止。
- 恢复账号数据/写入 revision、跨日/DST/时区变更后，cursor 重置与统计期间结果需运行校验。本轮仅确认通知与版本路径，不执行恢复或数据编辑。
- 没有本轮 FPS、CPU ms、内存/温升数据；未运行已存在 HistoryViewModelTests、TrainingHistoryReadTests、TrainingReadProjectionTests 等。测试索引显示旧路径与新路径都有测试，不能由其存在宣称当前通过或性能达标。

## 定向跨域支持阅读

以下只用于闭环调用者/执行器，不替代对应域的整文件覆盖：MainTabView 的历史/详情路由及 TrainingHomeView、TrainingNotesView 的详情调用搜索；CuePhysApp:123–150 的 fixture 条件；TrainingReadService:279–353；TrainingHistoryRead:1–134；TrainingAnalyticsRead:9–33；TrainingReadStore:30–62,134–165；TrainingForegroundWriter:1–41；TrainingUtilityStore:85–144；PlanContentService:323–350；DrillContentService:532–572；DrillTryoutBoardStore:42–110；CognitiveSessionBackfill 的 inferAngleSessions 调用、TrainingGoalView:36–55 的旧 helper。主清单 SHA 与冻结源码校验后随覆盖交付；不把这些辅助片段算作 History 12 项之外的新整文件审查数。
