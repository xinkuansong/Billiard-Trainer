# P3 数据、UI与资源实施卡（来源草稿 v1.2）

本文件是[总方案 v1.0](PLAN-v1.0.md)的分域实施卡；总排期与共同验收以总方案为准。2026-12-09；状态：主控已审阅收录，仅方案、未实施。冻结源码 `c9a35029451b7648a63532272dfed29173fceeea`。本轮只编写方案，未改生产或测试代码、未构建、未运行App/设备/数据库/网络服务。生产实施尚未授权。

依据：完整读取 `.cursor/skills/issue-collection-restructure/SKILL.md`；以主目录最新 D04A/B/C、D05、D06 和 E03 报告为事实入口，再读本稿锚点。没有加载执行技能，没有另建工作树或重新选择模型。以下“完成标准”都是后续实施的验收要求，当前未运行。

## 需求回显与不变合同

1. 系统全面优化已有共享机制和实际消费者，不只围绕每日清台；先计算量/效率和必要的隔离验证，真机后置。
2. **全部现有功能与效果保持**：成绩、统计分母、冻结来源/剂量/文字/单位、旧记录、未保存字段、权限与同步同意、恢复、账号隔离、图片/音效质量、摄像机及输入效果均不变。
3. 不删成绩、墓碑、receipt、pending、旧载荷或迁移备份换性能；不把统计范围变小当作优化。
4. 不降低照片/配图/分享的像素、色彩、alpha、scale或当前JPEG质量策略；不通过停计时、降低更新节奏、删音效/关功能达到目标。
5. 同一模型继续并行分析、边分析边记录。本稿仅拆可交接批次；没有授权在本轮直接做这些改动。
6. 已存在的ModelActor、后台分批、缓存、owner/generation、取消、失败回退与当前图片/内容预算必须保留。缓存命中不能覆盖未保存字段，跨await不能拿旧整档覆盖新编辑。

## 批次与依赖

按源码与验收边界拆为 **11个D域小批，另有S1音效独立小批**：D域9个带门槛的实施候选、2个仅条件研究，S1为同Actor无损PCM复用候选。D7若元数据/故障等价门槛未成立，也只能保留研究状态。没有强行把恢复索引、checkpoint和云同步三个持久协议塞进一个会话。D3/D6的交付是等价证明与明确的后续设计结论，不计生产优化已实施；证明不成立就保留现状。D10/D11的第二层改法同样有严格前置，不以“做完一部分”替代全部效果验收。

| 批次 | 范围/真实页面 | 量级（主要生产面，非全部回归文件） | 依赖与性质 |
|---|---|---|---|
| D1 | 计划列表、心得列表/单日详情、训练目标的同轮派生 | 3个View+1个共用计数helper；纯读 | 实施候选，优先 |
| D2 | 今日安排精确查询；普通历史有界选择的无效排序短路 | 2个service+日期/分页fixture | 实施候选；不等D3，不引入恢复索引 |
| D3 | 练习恢复、旧假想球历史均值、显式owner转换的等价证明 | 一套数据/代次/故障矩阵；无生产替换 | **仅研究**；为将来的read projection/writer方案立门槛 |
| D4 | Bundle内容事务内复用、历史来源存在性复用 | 2个内容service+授权/排课/历史消费者 | 实施候选；被D9菜单内容身份复用 |
| D5 | 自定义球形ID集合验证及确定无变化事务 | 1个repository+1个sync调用者 | 实施候选；保留旧格式/原耐久边界 |
| D6 | checkpoint/额度整档的耐久性证明 | checkpoint+quota协议和故障模型 | **仅研究**；通过后另立实现卡，不混入D5 |
| D7 | 同步队列可证明合并的update区段 | queue manager+stub用例；不改队列Schema为前提 | 条件实施候选；先完成状态/确认矩阵 |
| D8 | 服务端响应字节预算+客户端现有分页兼容 | syncPage+restore/API合同fixture | 条件实施候选；与D7逻辑独立 |
| D9 | 大录入表单、菜单聚合、时钟无关派生、历史编辑冷准备 | 录入grid+VM+历史editor；不改计时语义 | 实施候选；内容缓存键依赖D4或显式本地版本 |
| D10 | 头像/拍照入口生命周期、分享无损结果复用 | Avatar/照片消费者+分享renderer/wrapper | 无损复用候选；后台移交需独立证明线程和像素等价 |
| D11 | 精讲已访问球形的重量资源所有权与cache计价 | TutorialView+共享image cache | 计价减工候选；内容卸载须滚动/布局证明 |
| S1 | 同一次音效准备按URL/格式复用PCM与peak | ShotSoundBank+原kind映射；小批 | 同Actor实施候选，独立于D10；后台PCM另需证明 |

```mermaid
flowchart LR
  D1["D1 页面同轮派生"]
  S1["S1 同Actor PCM复用"]
  D2["D2 日程/历史选择"]
  D3["D3 恢复/owner证明"] --> R["证明成立后另立实现卡"]
  D4["D4 内容复用"] --> D9["D9 表单/菜单"]
  D5["D5 整档验证"]
  D6["D6 checkpoint证明"] --> C["证明成立后另立实现卡"]
  D7["D7 queue状态矩阵"]
  D8["D8 字节分页合同"]
  D10["D10 无损媒体准备"] -. "复用身份/释放规则" .-> D11["D11 精讲资源"]
```

D2和D4都会碰TodayTrainingScheduleService，D4与D9涉及内容缓存身份，D11的TableAssetImageCache与渲染域共用文件；这些实际交叉面需串行核对。相互独立的页面、纯验证和分页合同可以换序。D9若历史编辑准备/原生焦点验收超出一个会话，先按同卡边界拆“grid/菜单”和“历史editor”两张执行卡，不扩大生产范围；不能把未验收的第二段标完成。

## 共同验收与缓存纪律

- 旧实现作为结果oracle；隔离fixture同时比新旧输出的顺序、ID、字段、错误状态和副作用。统计不能只比总数，必须含同context未保存字段、关系换父、失败撤销后仍dirty、owner切换和删除后下一次保存。
- 后续构建与测试必须针对实际改动；涉及后台SwiftData时须有当前Runtime及iOS17磁盘库、真实线程断言、ModelContainer生命周期及取消验证。纯内存库、成功编译不能代替这些要求。
- UI变更后后续验收iPhone/iPad、小窗口、动态字体、键盘/VoiceOver、Light/Dark及现有导航/返回状态；球桌相关状态按现行TP影响项复核，保留画面与即时输入，不在本轮跑设备。
- 不以“跑测试后整个工作区零diff”为完成标准。若后续拟采用此gate，先按技能要求盘点全部写盘测试和实际scheme/testplan默认集；截图/附件/临时库都有独立允许范围。本稿不要求删除或弱化任何既有断言。
- 每个长生命周期缓存必须有完整键、失效/取消和容量；估算编码字节只算缓存计价，不冒充Swift堆或RSS硬上限。超预算走原计算路径，不丢记录、不降精度。
- 每批记录操作数量、主线程最长同步区段、等待、峰值及回落分别的指标。数量目标是算法合同，毫秒/FPS/温升目标需后续同构建同数据测量，本稿不编造提升百分比。

## D1 同一页面求值只生成一份历史派生快照

**入口/关联**：PlanListView.templatePracticeCounts/customPlanCard、TrainingNotesView.visible/body、TrainingNoteCollectionDetail.records/beginEditing/save、TrainingGoalView周/月指标。关联E03-01/02、PERF-D04B-003/004、PERF-D04C-010。

**具体改法**：保留当前Query与上下文，把一次内容构造中的counts/visible/day records/firstID与目标周月集合计算一次后传入子视图；卡片不再各调用TemplatePracticeCounts.make。心得detail从同一records快照取count/ForEach/first/isEmpty，beginEditing在动作发生时重新取当前快照，不能复用过期body快照。搜索先固定当前trim结果再过滤，原匹配与排序不变。目标页在同一求值中复用周数/月数，继续调用原kind/reportingDate口径；不顺便增加未来排除等新业务规则。

**身份/空间**：首批只做求值局部值，没有跨body缓存，因此不存在拿旧commit revision盖掉当前dirty模型的窗口。隐含输入是owner、当前Query对象图、搜索、权限、Calendar/时区/日期、retainedIDs；任一变化按原观察重新求值。额外空间为一个O(S)引用/结果数组及计数/天集合，不复制全部模型载荷；body结束释放，不增加全局历史缓存。

**等价案例**：sourceKind=nil旧模板、重复会话ID、空drillEntries、无效UUID；心得空编号/大小写/中文搜索、删除最后一条心得、retainedIDs、未保存文字/关系字段、取消/保存失败重试；周跨月/时区/午夜与Pro变化；owner切换不得显示上一账号结果。保留日志原文，不把空编号展示过滤回写成删除。

**数量目标**：E03假设8卡×10000会话×5更新，40万→5万次检查；心得列表20万→10万，5条详情核心内容8万→1万。这里只保证一次更新内复用，不能宣称全生命周期只扫一次。全历史Query仍存在，后续范围化需D3条件另证。

**完成/拒绝**：旧/新helper逐字段相等，实际消费者计数符合上述表达式；界面截图/搜索结果/编辑失败草稿一致。出现少一次历史更新、跨账号旧计数、草稿被刷新或菜单/排序改变，退回原计算入口。没有必要为这一批引入持久化Schema或全局缓存。

## D2 限定今日查询范围，跳过历史页必被丢弃的排序

**入口/关联**：TodayTrainingScheduleService.today/currentSchedule/carryForwardLatestUnfinished；TrainingHistoryRead.scan/day。关联E03-07/11、PERF-D05-006；E03-11是已有后台摘要的成本对照，不新增缺陷。

**具体改法**：today拆为“当前owner且未归档的当前日候选”和“当前owner未归档且早于当前dayKey的待归档候选”，沿用同一次now、原createdAt/UUID排序和saveTrainingChanges边界。carry内部只在同一同步操作中传递已经选定的schedule，避免同参数重复requiredToday；绝不跨await保存整个旧数组。latestArchivedWithUnfinished的完整未完成判断和相同dayKey选取先保留，未证明同序前不擅自加fetchLimit或新tie-break。

普通历史保持scan、±一天候选、64输出、owner/revision/cache/取消不变；当kept已有L+1项、且已有末项严格排在新candidate之前时，candidate必被旧算法removeLast，可直接丢弃而免append/sort。相等排序键仍走旧sort路径；不把此优化冒充避免重新扫描当天。全排序替换为heap/binary selection另需排序等价证明，不是首批必要改动。

**身份/空间**：日程读取不跨事务缓存；key含owner/localDayKey/calendar/timeZone和一次now，pending插入/删除/字段变更必须合并。若SwiftData谓词对pending支持未得到磁盘例验证，回退旧schedules过滤，不能用includePendingChanges=false覆盖dirty。历史沿原historyCache(scope、range、cursor、limit、revision)及16条/4MiB计价边界；kept仍至多L+1，排序瞬时至多L+2，不增加O(N)全天缓存。

**等价案例**：重复同日schedule、createdAt同值、跨时区/午夜、过往未归档、已完成/放弃项目、官方lesson角色/冻结snapshot、空selected lesson、权限失效；history混合civil/instant日期、相同sortDate、相等cursor键、损坏摘要、commit中切页/owner变化。所有归档日期和现有副作用保留。

**数量目标**：today返回范围由S收敛到A+T（待归档A+今日候选T），正常A=0/T=1时3650→1条相关model，查询调用数可能从1变2；不谎报SQL物理读量。carry目标是减少确定同操作重复读取，不能未证明就写4→1。历史候选访问仍C×Nc；sort调用由Σeligible变为H≤Σeligible，只有实际落后尾项才能省，最坏可能没有减少。

**完成/拒绝**：现有日程/历史fixture扩展至3650日/单日640条，比较全部输出ID/顺序/归档updatedAt及原持久副作用；pending字段、时区/同日重复不一致立即使用原查询。新分支拒绝时仍能完整读取，不能空白/永久加载。后续测fetch返回量、fault、sort调用、后台等待，不按输出64假设只读64。

## D3 恢复、旧历史均值、owner迁移的条件研究

**性质**：仅证明/协议设计，不列可直接实施的持久字段或actor迁移。关联E03-04、PERF-D05-001/004、PERF-D04A-005。消费者包括翻袋等练习attach/retryRecovery、旧假想球答题后historicalMeanAbsMM，以及用户明确确认的游客合并/保留数据。

**必须先证明**：LocalBankPracticeRepository.recovery按owner+kind取回、解码每条后按payload.active/updatedAt/兼容条件选结果；TrainingRecordSummary目前没有足以替代任意compatible闭包的active/版本/全部恢复字段。不能直接把普通history summary当恢复索引，不能fetchLimit=1，也不能用session.date代替payload.updatedAt。先给出只读恢复投影所需完整身份：owner、entity/kind/sourceID、recordID、sourceRevision、payload格式/状态/updatedAt、兼容配置/内容fingerprint、可读性与拒绝原因；未知/回填未完成仍走旧全解码。active、损坏、旧版本和拒绝candidate都必须有等价诊断。

**独立空间练习恢复子项（PERF-D04C-007）**：SpatialPracticeArchive.begin是另一套草稿+historyURL协议，不是LocalBank通用recovery。已读79–112：小Draft不含lastShot，关联historyID后同步读PropertyList、校验shot.id/Record.validShot，再设置committedID/readyID；settled handoff还走prepare。其研究必须保留writer token/owner、latest durable上杆、损坏原件备份、仅缺上杆时“当前球形仍可练”的降级，以及完成后cleanup时机。只研究后台read/decode/完整validate后按当前token原子安装；不得只验证采样子集、只留最后几帧或跳过旋转/时间校验。不能把这一成本套到每帧或300ms小草稿写入。

**均值**：旧AimPoint.refreshHistoricalStats真实每次fetchAll再按quizType筛选。研究owner+quizType的sum(abs(errorMM))/count只读投影；保持原全历史分母、浮点聚合顺序/容差合同和空结果当前处理，处理同context未保存答案/重试而不是只看磁盘count。无法证明时先复用当前一次加载的结果，不据缓存数量等于总数。

**owner**：先评估独占后台writer保留原单事务、原payload owner重写、重复ID去重、队列策略、日程合并及观察图发布。当前明确拒绝覆盖观察context中已改变的payload；该保护必须保留。禁止按N条save暴露半迁移；新writer必须持有container、在真实后台执行准备和提交、按字段成功发布，失败不全局rollback用户编辑。

**身份/上界**：研究投影只存标量+错误分类，按owner/sourceRevision+format/content兼容版本失效；owner注销/转移、删除、坏资料修复和failed-save pending overlay均触发。缓存上限必须独立给出，建议首先只保留当前恢复请求的候选，不设无界record字典。若未来缓存parsed payload，单条超计价预算旁路且只允许一个读取worker；不能声称encoded bytes约束整个堆。迁移原子工作集仍O(N+关系+payload)，后台化不等于总量下降。

**证明交付与拒绝**：临时库的有效/损坏/不兼容active、结束记录、2D/3D、同updatedAt、unknown fields、pending修改、账号切换、存储失败/重启/重入矩阵；恢复候选/拒绝原因与原实现完全一致，owner双边字段/统计/队列全相等。只有完整且新鲜投影才可提出N→A decode目标（E03例1000→1）；否则首轮decode保持N。未通过时输出未满足的字段/原子性约束和后续卡，不实施“先快再补数据”的替代。

## D4 按内容身份复用Bundle解码，权益仍实时判断

**入口/关联**：ProContentAccess.live/requireDrills→TodayTrainingScheduleService.addOfficialLessons/snapshot；DrillContentService/PlanContentService同步入口；TrainingDetailView.sourceStillExists/navigateToSource。关联E03-08、PERF-D05-007。

**具体改法**：优先在一次排课操作内建立内容解析上下文，同一drill只decode一次，授权只读该不可变内容的isPremium，构造冻结snapshot使用同份内容；每次accessDecision仍实时执行，不缓存“允许访问”。历史来源在loadSession取得来源身份时解析一次，body读已解析的存在性；点击复核内容身份/当前权限，template分支仍按owner+ID检查实际模板，不能复用Bundle存在性替代数据库存在性。

**完整键/失效**：`Bundle身份+构建/内容版本+规范化资源URL+资源ID+解码schema版本`；当前Bundle进程内不可变，未来OTA必须提供不同generation，不能只用ID。源record改变、owner改变、内容替换、缺失/解码失败修复时失效；失败不永久缓存成“免费/存在”。事务级字典生命周期仅一次排课，历史来源仅当前record一个结果。跨操作共用LRU不是首批必要条件；若后续添加，必须同时设条目数/估算成本预算和超额旁路，不能把编码字节称为RSS。

**等价/目标**：旧stages/weeks计划解码、缺失/损坏、重复drill、权限从检查中到有效/过期、source snapshot冻结、剂量和排序完全相等。R=60/U=12时两遍120→12 decode；历史同来源10次body+1点击的11次decode收敛为1次同版本冷解析，版本变化重新解析。类型中可变引用/actor边界若不满足只读传递先保留同步事务本地缓存，不以锁住IO或unchecked Sendable压过去。

**冷题库交界（PERF-D04C-003→D4/主控CR4）**：MultiBallBank.draw冷分类Data/JSON/全boards校验，cache只保留当前分类；TrainingBankStore.load是另一套manifest+SHA+schema/count验证且已有单缓存。它们不是Drill/Plan Bundle服务，不能直接接入本批事务内容字典。已重读其代码，单列给CR4研究后台single-flight准备、保留完整校验/随机抽题顺序/不重题及有界类别策略；不改SHA、不把5类全常驻、不假定注释10000是本轮实测数量。恢复fingerprint的调用与普通抽题分别验，资源版本换代即时拒绝旧题。该研究不扩大D4直接生产改动。

**完成/拒绝**：文件读/解码计数与上述数量相符，所有排课字段和授权结果与原实现相等，history旧来源跳转/来源已删保持一致。出现越权、旧版本内容、冻结字段被替换或错误被吞掉，退回该路径原解析。UI不增加长期loading/延迟禁用来源按钮。

## D5 整档ID验证减工，保留每次必要耐久写入

**入口/关联**：CustomFormationRepository.validate/transaction/nextOperation/acknowledge/apply；CustomFormationSyncService.sync。关联E03-06、PERF-D05-003。

**具体改法**：validate中已有Set用于重复ID检查，将同一ID集合复用为metadata成员查询，保留每个template.validated、metadata字段、pending.template.validateForSync以及错误分支。第二步仅对有明确“不改任何字段”证据的路径避免save：已有同一pending返回、dirty=false、ack operationId不匹配、syncError原值相同。保留load/validate及需要的observer通知/重试唤醒；先查观察者是否把无变化通知当事件，不能自动一并删。泛型transaction不能靠JSON再编码比较决定no-op，也不跨await复用旧archive。

**身份/空间**：ID Set只属于当前已load且validated的archive，O(T)，每次transaction重新建立；没有新全局archive缓存。原owner文件URL、version、generation、acknowledged、immutable operationId、cursor与transfer receipts原样保留。若要后台actor或分记录存储，需单独设计共享writer及跨文件转移协议，本批不做。

**等价/目标**：100模板/150metadata、88次验证时，原884400次线性ID比较换为13200次Set查询+复用原8800次ID建集合工作；操作种类不同，不转换加速倍数。全为真实变更的E03例仍可能46 load/42 write，不承诺42→1；only no-op路径才少写。两library实例、上传期间编辑、unknown create receipt后删除、冲突副本、坏分页、v1备份、超限旧模板、同意撤销/owner切换全部不变。

**完成/拒绝**：复用现有CustomFormationSyncTests中双实例/新编辑/未知receipt删除/坏页/失败保存等断言，并加入规模与no-op计数；schema/文件字节可按原编码重新序列化，但读回语义/所有ID与错误必须一致。出现少持久一个pending/ack/cursor、旧档覆盖新编辑、少一次必要UI刷新、墓碑丢失，取消no-op分支或回退整个事务改动；不得清metadata求快。

## D6 checkpoint与额度：只做耐久协议证明

**入口/关联**：SceneTrainingPersistence.save/acknowledge/persist、TrainingCheckpointStore.save/latest/remove、TrainingQuotaLedger.read/write/reserve/accept相关协议。关联E03-03、PERF-D04A-001及原审查共享quota观察。

**为什么不能直接合并**：Envelope.updatedAt参与多个会话文件的latest选择；value相等不证明整次save可去掉。接受答案先checkpoint、pending落成绩再ack、替换会话先新档耐久再删旧档的顺序是现有恢复合同。将600次save防抖成20次、只在离页flush、Task丢弃旧输入或仅写latest pending均可能改变崩溃时能恢复的输入/答案。不能把每日清台离散边界当同样600次高频。

**研究候选，不是实施指令**：列出每个调用的业务状态与持久确认点。若探索delta journal，必须一开始保留旧v1档，记录完整身份/版本/每次updatedAt与所有变更，每个原save仍在确认前完成一个可恢复提交；checkpoint合并仅是安全compaction，写入/rename任一点中断都能选出最后已确认状态。也可以研究后台FIFO writer，但要证明顺序、返回前耐久、持续输入不禁用、队列内存有界四者同时成立；无法成立不采用。不能用延迟落盘换UI响应再称效果相同。

**空间/数量**：当前E次×A字节。journal仅在证明后可提出A0+Σdelta_i+安全compact字节的目标，**必要提交数仍E**；不能把E03的600→20候选当需求。每会话独立id/owner/project，跨会话latest排序不能丢。queue需明确硬边界与背压合同；如果只靠无界待写数组则拒绝。quota的seen/receipt是重复计费防线，不按天或大小清理；保留namespace、process/day reservation和跨进程恢复。

**累计记录增长子项（PERF-D04C-002）**：Accuracy.next在批末把prepared.questions追加进原record，再推进/额度reserve/save整个next；现有scheduleDraftSave已300ms取消合并。延长自由练习的questions/attempts/receipt增长只列格式/增量统计研究，出题计算交计算域；不能删除早期题目、首答、旧成绩、缩短统计分母或把其它练习的10题分段套过来。若研究分段存储，逻辑会话/题序/回放/统计仍完整且一一对应，旧记录和任意中断恢复证明不成立则维持原record。

**证明交付**：用临时目录列每个保存/确认/替换/退后台/切账号切点的故障注入表；所有用户已确认状态、pending答案/额度、原错误重试与选择的最新会话相等；旧档损坏、只部分新格式、模拟尾截断（不额外宣称现有atomic write具备fsync级断电保证）、两个同时打开训练分别恢复。形成有界协议和ADR候选后再另立实现卡。证明不成立就保留当前save路径，不能借性能方案削弱耐久要求。

## D7 同步队列只合并有状态证明的update区段

**入口/关联**：SyncQueueManager.processQueue/process/uploadTrainingSession/uploadAngleTest/dequeue；SyncPendingItem。关联E03-05、PERF-D05-002。

**具体改法**：首批仅同owner+entityType+entityID且连续的update区段，保持create/delete/未知操作和其他实体的原顺序。capture本次区段的不可变intent IDs，在原readStamp前后guard内准备一份DTO；成功后在写准入中只确认该capture的IDs，绝不按entityID删除所有意图。上传期间新产生的ID必留下一轮；owner/sessionGeneration/syncChoiceRevision任何变化撤销确认。await返回后重新核准备readStamp与该实体后继意图；发生新编辑/新delete或revision竞争时，放弃区段级确认/DTO复用，只保留已证成功的单项处理结果，其余恢复原逐项路径，不能在旧快照上把全组ack掉。首个合并请求失败时走原逐意图失败/继续行为，不把一个临时失败扩散成永久丢弃整组；永久失败仍保留并用现行修复后重试规则，不偷偷增加不可见死信库。

**不能跳过的证明**：队列当前没有实体generation字段，不能假设它已经能做任意Q→U去重。需证明“源修改与其intent提交”边界、新编辑/删除在capture前后发生时都有后继意图；否则该组不合并。不是相邻区段的跨实体交换，先不做。减少请求可能改变服务器自动时间及响应次数，**不得假设updatedAt或响应日志字节不变**。服务端saveSyncRecord走record.set/save且模型启用timestamps，当前代码不足以证明所有重复save一定改时间或一定不改；必须用隔离后端确认实际行为。不能为了目标请求数改写活动时长。

**D7准入中的字段分层**：整个TrainingSessionDTO/AngleTestDTO业务值必须严格一致，不设字段遗漏白名单：clientId/owner边界、date、kind/quizType、角度/误差、关联session/plan/schedule/lesson/source IDs、progressRole/effect、用时、所有组成绩/单位/formation/冻结名称/criteria/心得，以及sourcePayloadVersion、sourcePayloadSnapshot和trainingMetadataJSON；opaque payload字节（包括其内部updatedAt、active状态、receipt）不得变化，数组语义顺序必须相同。仅外层Mongoose updatedAt的具体时点和重复同结果HTTP响应/内部请求计数可列为**待证明的传输元数据差异候选**，不是已经许可的差异。_id/createdAt/删除顺序、用户可见失败状态与备份完成判断均不作放宽。

准入证据必须从这些元数据的真实消费者闭环：SyncedRecord.updatedAt→restore observeDates/advanceAnchor、server keyset/through分页，与正在同步的第二客户端交错；确认每条实际新业务事实仍能恢复、已存在ID不被覆盖、payload恢复最新性不受影响、同时间戳边界不漏、新意图不会因少了重复写而失去上传机会。错误可见性以受影响原intent ID集合/用户状态而非“请求更少所以错误更少”评估；合并失败须回到原路径且保留全部未确认项。只证明最终payload相同、没有证明水位/恢复/错误可见性，不准入实现；D7整体保留条件研究。

**身份/空间**：只保留一个工作组的IDs/DTO，拟沿原64确认粒度对组设64上限；现有初次pending数组仍O(Q)，本批不能称整体队列内存已封顶。所有inflight token包含owner、auth/session/choice代次、captured IDs和准备readStamp；旧response不能确认新ID。关闭同步/切账号/离线不清队列。

**目标/等价**：20次连续update×10实体、稳定成功情况下200→10请求；若相互交错或被create/delete隔开，目标为Q→可合并区段数G，G可大于U，极端不减少。DTO内容与旧实现最终远端结果相等。成功确认尽快按组落盘可降低中断重发范围，但失败/取消仍可重发，不能宣称exactly-once。stub覆盖create→update→delete、删除后重建、upload中编辑、stamp变化、关闭同意、旧账号回调、网络失败/429/4xx、ack写失败/重启。

**完成/拒绝**：捕获ID集合、请求顺序、最终payload/删除状态/失败提示/留存pending逐项对照；新意图少一个、delete后复活、永久失败消失、旧回调清新队列均立即退回逐项处理。后续指标为请求/DTO字节、MainActor准备区段、ack进度与最大未确认成功数，不据网络await推main阻塞。

## D8 网络页同时约束行数与实际响应字节

**入口/关联**：backend.readSyncPage、BackendSyncService.fetchPage、APIClient.request/perform、SyncRestoreService/Worker。关联E03-12、PERF-D05-005。

**具体改法**：保持{items,nextCursor}和owner/type/after/through/updatedAt+_id keyset合同，200条仍是行数上限；在选择实际返回items时增加明确B_page字节预算，按将要发送的JSON计价（含base64/字段/包装和cursor），以最后真正返回项生成cursor。预算值先由隔离响应fixture确定，不直接拿worker的2MiB当网络硬限。至少一条合法超预算record必须能单独返回，不能截断/跳过、不能空items却nextCursor不停前进。

首批可以保留原limit201候选读取，因此只声明限制HTTP响应/客户端整页工作集，不虚称后端候选查询内存同步有界。若还需限制server读取，另证流式/小批查询与cursor正确性；避免先查ID再跨时点查payload导致同水位漏行。JSON不反复全页编码来找边界，使用一次可复用的逐项计价/完整输出，验证与原JSON表示可解码等价。实际索引/EXPLAIN仅隔离后续核验，不能现在断言生产全表扫描。

**身份/空间**：无跨账号页缓存；URLSession完整Data和DTO仍一页一处理，旧页释放后再请求下一页；worker原records/bytes/time软批、owner lease、generation、pending delete、本地已有ID保护不变。B_page计价对象是**完整UTF-8 JSON响应体**（items、base64、包装、nextCursor全部包含），目标完整JSON≤B_page；单合法大record例外明确记录；Data、DTO、解码临时分配仍需分别量测，不把B_page等于RSS。

**等价/目标**：200×1MiB例原base64字段约266.667MiB；候选16条示例约21.333MiB，但200条共13请求，总payload基本不变。以实际字节预算验收，不把16写为固定产品策略。覆盖同updatedAt多页、through期间有新写入/删除、空页/坏cursor/循环cursor、单大row、错误页不推进anchor、取消/切账号、local-wins、缺失payload保留诊断。

**完成/拒绝**：遍历后的完整ID/payload集合与旧API一致，页边界不影响restore统计和最终anchor；单条合法数据不能因新增预算变不可恢复。发生漏/重失控/水位提前即退回旧分页，后端上线另按发布授权，不包含在本轮。

## D9 表单构造、菜单聚合与1Hz更新解耦

**入口/关联**：BTSetInputGrid.activeIndex/rowState/SetNumberField/SetNumberKeyboard、ActiveTrainingViewModel.addSetChoices及elapsedSeconds、TrainingDataDraft与TrainingDataEditorView。关联E03-09/10、PERF-D06-003、PERF-D04B-005、PERF-D04C-011。

**具体改法**：一次grid构造只求一次activeIndex并传行；每字段的自建键盘改为首次聚焦前同步准备，不改键盘样式/按钮/确认和文本校验。先做“每个实际用过字段最多一套”懒准备，不贸然共享一套键盘让旧field闭包串写。菜单先一遍plannedSets统计token数量并保留首次出现顺序，代替每token filter整数组；formation选项继续用已有drillFormations缓存。后续若cache整份choices，绑完整plannedSets内容版本、drill身份、formation内容版本，设置/增删drill/剂量/球形/owner/run切换全部失效；计时tick不失效。

1Hz timer及pause/recalculateElapsed、休息提醒/前后台行为原样保留；先让非时钟派生不重复，不直接停timer或把显示改成低频。历史editor仍创建一份完整成绩draft以支持取消/失败重试；对同drill的formationProvider事务内去重，减少冷资源复查。改Lazy行/拆draft异步属于额外门槛：只有原未保存文本、组ID/顺序、键盘焦点和滚动都一致才可采用，不能因不是可见行就丢输入。

**身份/空间**：activeIndex/统计字典局部O(N/P)；choices缓存至多当前run的D个drill，退页/run/owner切换清空，字节计价若超额退回一遍聚合。键盘数量为已聚焦字段数F_used≤2E，首次进入未聚焦为0，并不承诺用户逐个聚焦后仍只有1套；字段销毁释放。历史draft仍O(该条记录组数)，非全史缓存。

**等价/数量**：k=100/m=100时firstIndex检查10100→101；100行实际创建时原200键盘/2400按钮，首次未聚焦目标0，首次聚焦1套/12按钮。planned聚合即使每tick调用也从BDFP改BDP，例108000→18000次planned访问；只有完整稳定键的choices缓存才进一步到300，不混用两个阶段目标。保存/取消/失败重试、完成组切Text、下一组焦点、输入0/删除、分节重排、外接键盘、VoiceOver、动态字、最小化训练/返回、计时与提醒节奏全部相同。

**完成/拒绝**：纯计数及原生焦点/滚动回归分列；旧字段被写错、第一聚焦出现系统数字键盘闪切、确认不生效、编辑取消污染成绩或clock状态改变立即回退懒键盘/缓存部分。绝不以SwiftUI描述行数代替makeUIView存活计数。若editor段超会话负载，独立交接且本卡该段保持未验。

## D10 完整质量的照片与分享准备

**入口/关联**：PersonalInfo.preparePhoto→AvatarCropView→AvatarStore/AvatarImageProcessor；BallExtraction.loadPhoto；TrainingShareView.beginExport、ShareCardImageRenderer和WeChatShareImage/Session。关联E03-13、PERF-D04C-008、PERF-D06-007。

**首批可证等价改法**：原输入像素/方向/色彩/alpha/renderer scale与质量阶梯完全保留。复用已经生成的不可变输出：头像同一选图+同一crop/zoom/处理参数的失败重试复用原JPEG字节；同一次分享sheet、同一完整summary与theme/font/hideRate/scale的好友/朋友圈重试复用原render image与encoded payload。只有完整输入身份相同才复用，不按日期/planName或DrillResult随机UUID当内容revision。过时任务结果在发布前校验owner/选择代次，并在离页撤销、释放不再被任何当前消费者使用的源/临时结果；不提前释放返回标定/裁剪仍需的原图。

**执行时机条件**：SwiftUI ImageRenderer保留MainActor。纯编码或完整尺寸归一化若要迁后台，必须先证明API/线程可用、Sendable边界、像素/颜色与错误结果等价；不得用unchecked Sendable穿过可变UIKit状态。Task.yield只是先显示进度，不算后台化。无等价证据时保持原处理线程，先获得无损重复复用收益。early downsample仅为条件研究；不能证明最大zoom、标定精度与最终完整输出一样就不采用。

**键/空间**：头像为owner+源Data/不可变像素身份+crop参数+实际scale/orientation/color space+processor版本；选择变化、缩放、owner/avatar revision、失败后换图即失效。分享为当前sheet内容语义revision+全部外观参数+输出scale+编码policy版本+owner/会话代次，并覆盖实际renderer环境（colorScheme/contrast、dynamicType、locale/calendar/timeZone、色域、字体/图标/二维码资源版本）；主题/字体/隐藏成功率/源记录/这些环境变化清空。每种当前导出只保留一份result，不做跨账号全局照片cache；微信data≤25MiB/thumb≤64KiB是既有编码上限，不是内存总上限。原图无像素上限，因此只承诺并发准备1项、当前源/结果有限份，实际上界仍随W×H×scale²，不降低画质强造固定RSS预算。

**等价/目标**：头像UIGraphics 512是point，不改scale=1；JPEG当前最多7次0.88→约0.28尝试，不降低或截断循环，最终可能仍>1MB。分享优先PNG保alpha、原0.94/0.88/0.80/0.72阶梯、原256point缩略图/64KiB、完整长图与二维码均保留。稳定输入重复导出次数K时同版本render/编码目标K→1，第一次准备工作量不虚称减少。保持PhotoKit授权时机、取消无错误、微信120s/单在途、返回不等于送达；不在测试中真实发送。

**完成/拒绝**：原图/方向/色域/透明角、1/3倍zoom、标定UV、各主题字体隐藏成功率、2×/3×长卡，逐尺寸及像素/颜色策略对照；现有ShareCardImageRendererTests的完整页尾二维码断言不可弱化。相册拒绝、保存失败后恢复旧头像、owner切换、旧回调、取消与再次导出均覆盖。任何质量/尺寸/编码策略改变、旧图显示、新图被旧结果覆盖、返回状态误报发送成功，回退相应cache/异步路径。

## D11 精讲保留阅读状态，分离不活跃的重量图像引用

**入口/关联**：DrillTutorialView.visitedFormations/multiFormationBody/formationScroll/sectionCard/mediaItems、TableAssetImageCache。关联E03-14、PERF-D04C-009。

**可直接候选**：image cache保留原64MiB计价和借用语义，以维护running cost替代每次costs.values.reduce；更新/移除/reset严格同增减，不改命中图像或淘汰顺序。只要缓存路径未跨actor，并发加载仍须保持single-flight与锁/取消合同；不能为缩短锁把同一图解码多份。此文件是渲染共享面，主控需与该域核对后再实施。

**有条件的留存改法**：保留每球形ScrollView身份、非lazy section结构和精确布局，不改回LazyVStack。对于opacity0的非活动球形，只撤掉重量UIImage/视频准备引用，保留每张图的原宽高比/布局占位和已建立的阅读位置；切回前准备同尺寸同质量图片再一次提交，不能闪空页、回顶、修正锚点或改变手势。若此替代不能证明滚动位置完全不变，就保留既有重资源引用，不宣称完成了O(Z)→O(1)留存。图集继续保留当前球形的原有效poster集合/顺序，不能为懒读把缺图也当新图页。

**键/空间**：资源键含Bundle/内容generation、URL、图像处理版本；布局状态再含drill/formation/section身份、当前宽度/动态字环境；owner/授权变更取消页面工作。current可见球形+正在转换目标最多2组临时借用，完成后仅当前组；图集最多其原I项，不因访问过Z个球形继续累计借用。cache-owned成本≤64MiB，仍按cgImage.bytesPerRow×height计价；消费者/纹理/源压缩Data不重复相加，也不能说全App RSS≤64MiB。

**等价/目标**：8球形×5图×4MiB假设中，40图访问历史的160MiB名义surface可研究回到当前5图20MiB及有限过渡引用；这不是实际RSS目标，重新解码成本可能增加，需记录切回延迟。视频只current播放、离屏/拆除pause保持；top/bottom锚、长段落、旋转/缩窗、动态字后位置、切图集再回页、权限过期、缺图占位均逐一对照。

**完成/拒绝**：先仅计价等价计数通过，再做有条件资源释放的原生滚动对照；页面退出后的引用回落与cache命中分开测。任何一帧空白、缩图、回顶、阅读位置偏移、所有视频重启/常播、缺图集合变更，撤回留存改法，保留running cost减工。不能为预算牺牲图文质量或阅读体验。

## 附录A / S1 同Actor复用音效PCM与峰值

**稳定批次ID为S1**，主批次表单独列项；这是独立的共享资源小候选，交主控纳入资源准备排期，不扩大D10照片/分享实施面。已重读ShotSoundBank.prepareEngine/loadBuffers/loadCanonicalBuffer与ShotSoundKind映射：ballHit/pocketBall同URL、rail/railStop同URL；gain施加在player，不改PCM，当前依kind重复读/转换/扫描峰值。

优先候选为**一次prepare中的Bundle URL+内容身份+canonicalFormat复用PCM和peak**，各kind的pool顺序/选择、gain、声部12个、0.1s过期声门控和播放事件全部保留。假设8kind各单底样且均存在，独立文件解码/峰值扫描由8→6；控制音另计；不是每次击球省两次读取。单次字典仅存不同文件的buffer引用，银行本就持有它们，额外存储按Σunique frames×channels×bytes/sample计价，格式仍44.1kHz/双声道float32，不降采样。DEBUG preview可变文件不能只用URL跨prepare复用，版本未证则旁路。

后台PCM准备是条件研究：保留默认音效OFF、只在ON且active的原门控、prepare single-flight、引擎/媒体服务reset/中断和失败重试。AVAudioSession已在背景串行队列，不重复迁移。不要因rail gain=0就删除资源或改变事件准备。完成需原PCM逐样本/峰值、调音/选择/时序相等及冷ON/OFF+重复warmUp计数；并行player对同一PCM的只读借用/时序等价仍需覆盖；未证明时S1保持候选，不能以同Actor作为音频回调可共享/可修改buffer的充分证据。后台移交未证则不做后台化。实际首声/主线程时间与内存留待后续采样。

## 所有E03模型与原发现去向

| 来源 | 去向 | 合同/尚不能承诺 |
|---|---|---|
| E03-01 / D04B-003 | D1 | 一次更新一份计数；未保存字段保留 |
| E03-02 / D04B-004 | D1 | 同轮visible/records复用；不删文字、不改权限日期 |
| E03-03 / D04A-001 | D6条件研究 | 不承诺600→20，不削弱原save确认点 |
| E03-04 / D05-001 | D3条件研究 | active/版本/错误投影完整前不跳decode |
| E03-05 / D05-002 | D7 | 相邻稳定update区段；create/delete/inflight不机械合并 |
| E03-06 / D05-003 | D5 | ID集合+明确no-op；不合并必要pending/ack耐久写 |
| E03-07 / D05-006 | D2 | 当前日/待归档范围与事务内复用；旧未完成选择不改 |
| E03-08 / D05-007 / HIST-01 | D4 | 内容复用不缓存授权；来源记录冻结 |
| E03-09 / D06-003 | D9 | firstIndex一次/键盘懒准备；焦点绑定不变 |
| E03-10 / D04B-005 | D9 | 菜单一次聚合/完整键缓存；计时1Hz与提醒不变 |
| E03-11（普通历史优化对照） | D2；全天索引交D3研究 | 输出64非只读64，残余扫描明确保留 |
| E03-12 / D05-005 | D8 | 响应字节页，不截断载荷，不漏水位 |
| E03-13 / D04C-008 | D10 | 不降像素/色彩/scale/质量；downsample仅条件研究 |
| E03-14 / D04C-009 | D11 | 布局/阅读状态严格等价，不能直接改lazy |
| D05-004 | D3条件研究 | owner原子事务、dirty保护及成功发布 |
| D04A-005 | D3条件研究 | 旧假想球全史均值保留分母及pending答案 |
| D04C-002 | D6累计记录条件研究；出题计算交计算域 | 不截断旧成绩/题序/首答，不缩统计分母 |
| D04C-003 | D4 / 主控CR4冷题库交界 | 独立MultiBall/TrainingBankStore服务，保留SHA/完整校验和有界缓存 |
| D04C-007 | D3独立空间恢复子项 | 草稿+上杆文件协议，完整validShot/owner/token/durable边界 |
| D04C-010 | D1 | 目标周/月重复聚合；不混入工具活动 |
| D04C-011 / HIST-02 | D9 | 单条大记录编辑；保留完整draft和失败重试 |
| D06-007 | D10 | 完整长图/二维码/微信回调，不真实发送 |
| D06-002 | S1（附录A独立小批） | URL/format复用PCM，音质/时序不变 |
| quota共享观察 | D6条件研究 | seen/receipt/process/day不能清理 |

## 排期前置与拒绝升级规则

D1/D4/D5的纯重复减工适合先验证；D2/D9随后按实际页面对照；D7/D8先有完整故障/cursor合同；D10/D11先无损复用/计价，再证明后台化与引用释放。D3/D6不因性能压力自动升级成生产任务；后续若引入Schema、同步策略、journal或writer边界变化，先形成ADR/迁移与回滚设计，主控批准具体实现卡后再动代码。

任何一批只要结果/状态/图像/声音等价失败，优先保留当前效果并回退该候选；不删断言、不放宽质量/统计口径、不延长测试超时掩盖竞争，也不为了数量目标挪走现有守卫。既有同步重试和成功UI状态必须继续可达，不能以“没有错误日志”充当性能或正确性通过。

## 版本记录

| 版本 | 日期 | 变更 |
|---|---|---|
| v1.0 | 2026-12-09 | 从E03 14模型和跨域发现拆11个单会话边界；D3/D6仅条件研究；补图片/分享全质量合同及音效URL复用去向 |
| v1.1 | 2026-12-09 | 按主控审阅补D7业务字段严格一致/传输元数据差异的准入证据，D8统一完整JSON字节门槛；音效独立编号S1；补分享环境失效键及await后revision复核。v1.1覆盖v1.0 |
| v1.2 | 2026-12-09 | 补实读MultiBall/TrainingBank冷题库交界、SpatialPracticeArchive独立恢复、Accuracy累计记录研究的去向；v1.2覆盖v1.1 |

## 锚点索引（2026-12-09实际读取）

以下为真实文件/函数/行号；完整SHA与分批对应保存在P3-ANCHORS.json。这里只读静态源码，不代表测试执行或效果验收。拟新增的缓存/投影/journal接口仅为候选，不冒充已经存在的组件。

| ID | 批次 | 文件/函数 | 行 | SHA-256前缀 |
|---|---|---|---:|---|
| A01 | D1 | [CuePhys/Features/Training/Views/PlanListView.swift · init(ownerKey:) / trainingSessions Query](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/PlanListView.swift:31) | 31–43 | `d74f11e1e383` |
| A02 | D1 | [CuePhys/Features/Training/Views/PlanListView.swift · templatePracticeCounts / customPlanCard](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/PlanListView.swift:231) | 231–242 | `d74f11e1e383` |
| A03 | D1 | [CuePhys/Features/Training/ViewModels/TrainingHomeViewModel.swift · TemplatePracticeCounts.make](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/TrainingHomeViewModel.swift:568) | 568–582 | `ddf959471f08` |
| A04 | D1 | [CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift · TrainingJournalText](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift:5) | 5–28 | `6515adc31667` |
| A05 | D1 | [CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift · TrainingNotesView.visible/body](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift:41) | 41–100 | `6515adc31667` |
| A06 | D1 | [CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift · TrainingNoteCollectionDetail.records/body](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift:139) | 139–158 | `6515adc31667` |
| A07 | D1 | [CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift · TrainingNoteCollectionDetail body/toolbar](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift:193) | 193–220 | `6515adc31667` |
| A08 | D1 | [CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift · noteEditor/beginEditing/save](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift:235) | 235–270 | `6515adc31667` |
| A09 | D1 | [CuePhys/Features/Profile/Views/TrainingGoalView.swift · TrainingGoalMetrics.daysTrained](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/TrainingGoalView.swift:21) | 21–33 | `c88a0c8df455` |
| A10 | D1 | [CuePhys/Features/Profile/Views/TrainingGoalView.swift · TrainingGoalView.init/body](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/TrainingGoalView.swift:88) | 88–108 | `c88a0c8df455` |
| A11 | D1 | [CuePhys/Features/Profile/Views/TrainingGoalView.swift · daysTrainedThisWeek/weeklyProgress/monthlyRateText](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/TrainingGoalView.swift:237) | 237–258 | `c88a0c8df455` |
| A12 | D2 | [CuePhys/Data/Services/TodayTrainingScheduleService.swift · today(ownerKey:createIfNeeded:)](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:202) | 202–227 | `a44855e009a9` |
| A13 | D2 | [CuePhys/Data/Services/TodayTrainingScheduleService.swift · latestArchivedWithUnfinished](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:411) | 411–414 | `a44855e009a9` |
| A14 | D2 | [CuePhys/Data/Services/TodayTrainingScheduleService.swift · carryForwardLatestUnfinished/currentSchedule](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:436) | 436–490 | `a44855e009a9` |
| A15 | D2 | [CuePhys/Data/Services/TodayTrainingScheduleService.swift · requiredToday/schedules](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:493) | 493–501 | `a44855e009a9` |
| A16 | D4 | [CuePhys/Data/Services/TodayTrainingScheduleService.swift · addOfficialLessons permission/snapshots](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:240) | 240–280 | `a44855e009a9` |
| A17 | D4 | [CuePhys/Data/Services/TodayTrainingScheduleService.swift · snapshots/snapshot](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:532) | 532–558 | `a44855e009a9` |
| A18 | D2 | [CuePhys/Data/Services/TrainingHistoryRead.swift · scan](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingHistoryRead.swift:66) | 66–89 | `50959fbb894e` |
| A19 | D2 | [CuePhys/Data/Services/TrainingHistoryRead.swift · day](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingHistoryRead.swift:110) | 110–132 | `50959fbb894e` |
| A20 | D2,D3 | [CuePhys/Data/Services/TrainingReadCache.swift · Limits](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingReadCache.swift:17) | 17–23 | `9f0298b534c8` |
| A21 | D2,D3 | [CuePhys/Data/Services/TrainingReadCache.swift · value(for:revision:load:)](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingReadCache.swift:102) | 102–143 | `9f0298b534c8` |
| A22 | D2,D3 | [CuePhys/Data/Services/TrainingReadCache.swift · startAvailableWork](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingReadCache.swift:161) | 161–175 | `9f0298b534c8` |
| A23 | D3 | [CuePhys/Data/Services/TrainingReadContract.swift · TrainingRecordSummary](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingReadContract.swift:114) | 114–134 | `c34fd9f693e4` |
| A24 | D3 | [CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift · BankPracticeRepository](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift:4) | 4–12 | `f2f9e901aa2f` |
| A25 | D3 | [CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift · recovery](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift:113) | 113–131 | `f2f9e901aa2f` |
| A26 | D3 | [CuePhys/Features/BankPractice/BankPracticeViewModel.swift · attach/retryRecovery/restorePractice](/Users/song/projects/13.billiard_trainer/CuePhys/Features/BankPractice/BankPracticeViewModel.swift:222) | 222–262 | `b3b0acffc546` |
| A27 | D3 | [CuePhys/Data/Repositories/Local/LocalAngleTestRepository.swift · fetchAll](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Repositories/Local/LocalAngleTestRepository.swift:74) | 74–80 | `29050b6df606` |
| A28 | D3 | [CuePhys/Features/AngleTraining/Views/AimPointTrainingView.swift · AimPointTrainingViewModel.refreshHistoricalStats](/Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/Views/AimPointTrainingView.swift:176) | 176–183 | `13308605e538` |
| A29 | D3 | [CuePhys/Data/Services/OwnerTransferService.swift · transfer source reads/payload rewrites](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/OwnerTransferService.swift:60) | 60–105 | `4deedd82c618` |
| A30 | D3 | [CuePhys/Data/Services/OwnerTransferService.swift · transfer typed payload/owner updates](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/OwnerTransferService.swift:137) | 137–174 | `4deedd82c618` |
| A31 | D3 | [CuePhys/Data/Services/OwnerTransferService.swift · transfer queue/observed dirty fields/commit](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/OwnerTransferService.swift:240) | 240–293 | `4deedd82c618` |
| A32 | D4 | [CuePhys/Data/Services/DrillContentService.swift · loadDrillFromBundle/decodeDrillFromBundle](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/DrillContentService.swift:538) | 538–560 | `4b77ded4a3f4` |
| A33 | D4 | [CuePhys/Data/Services/PlanContentService.swift · loadPlanFromBundle/decodePlanFromBundle](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/PlanContentService.swift:328) | 328–345 | `cb06e7380c05` |
| A34 | D4 | [CuePhys/Data/Services/DrillTrainingPlanService.swift · ProContentAccess.live/requireDrills](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/DrillTrainingPlanService.swift:21) | 21–40 | `eaadba341871` |
| A35 | D4 | [CuePhys/Features/History/Views/TrainingDetailView.swift · sourceStillExists/navigateToSource](/Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDetailView.swift:279) | 279–301 | `684497f47663` |
| A36 | D9,D10 | [CuePhys/Features/History/Views/TrainingDetailView.swift · share/editor sheets](/Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDetailView.swift:124) | 124–135 | `684497f47663` |
| A37 | D10 | [CuePhys/Features/History/Views/TrainingDetailView.swift · shareSummary](/Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDetailView.swift:480) | 480–504 | `684497f47663` |
| A38 | D9 | [CuePhys/Features/History/Views/TrainingDetailView.swift · saveTrainingData](/Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDetailView.swift:525) | 525–537 | `684497f47663` |
| A39 | D5 | [CuePhys/Data/Services/CustomFormationStore.swift · CustomFormationRepository.Archive](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/CustomFormationStore.swift:110) | 110–140 | `020b70c88473` |
| A40 | D5 | [CuePhys/Data/Services/CustomFormationStore.swift · load/validate/save/transaction](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/CustomFormationStore.swift:151) | 151–200 | `020b70c88473` |
| A41 | D5 | [CuePhys/Data/Services/CustomFormationStore.swift · nextOperation/acknowledge/apply/install](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/CustomFormationStore.swift:233) | 233–297 | `020b70c88473` |
| A42 | D5 | [CuePhys/Data/Services/CustomFormationSyncService.swift · sync](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/CustomFormationSyncService.swift:39) | 39–84 | `79398b1a621e` |
| A43 | D6 | [CuePhys/Core/Training/TrainingCheckpointStore.swift · TrainingCheckpointStore.Envelope/save](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingCheckpointStore.swift:6) | 6–32 | `64fa1deced83` |
| A44 | D6 | [CuePhys/Core/Training/TrainingCheckpointStore.swift · remove/latest](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingCheckpointStore.swift:34) | 34–74 | `64fa1deced83` |
| A45 | D6 | [CuePhys/Core/Training/TrainingCheckpointStore.swift · SceneTrainingCheckpoint/SceneTrainingPersistence](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingCheckpointStore.swift:116) | 116–174 | `64fa1deced83` |
| A46 | D6 | [CuePhys/Core/Training/TrainingQuotaLedger.swift · Archive / shared lock](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingQuotaLedger.swift:3) | 3–20 | `89d9075163b7` |
| A47 | D6 | [CuePhys/Core/Training/TrainingQuotaLedger.swift · read/write/used/reserve/release](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingQuotaLedger.swift:59) | 59–107 | `89d9075163b7` |
| A48 | D7 | [CuePhys/Data/Services/SyncQueueManager.swift · processQueue pending/upload/dequeue](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncQueueManager.swift:108) | 108–179 | `2afacbe81eec` |
| A49 | D7 | [CuePhys/Data/Services/SyncQueueManager.swift · process/uploadTrainingSession/uploadAngleTest](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncQueueManager.swift:191) | 191–255 | `2afacbe81eec` |
| A50 | D7 | [CuePhys/Data/Services/SyncQueueManager.swift · deleteTrainingSession/classify](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncQueueManager.swift:261) | 261–285 | `2afacbe81eec` |
| A51 | D7 | [CuePhys/Data/Models/SyncPendingItem.swift · SyncOperation / SyncPendingItem](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Models/SyncPendingItem.swift:4) | 4–35 | `8453ac29da82` |
| A52 | D8 | [backend/src/services/syncPage.js · PAGE_SIZE/readSyncPage](/Users/song/projects/13.billiard_trainer/backend/src/services/syncPage.js:3) | 3–41 | `ca6178478462` |
| A53 | D8 | [CuePhys/Data/Services/APIClient.swift · request](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/APIClient.swift:114) | 114–119 | `359753976660` |
| A54 | D8 | [CuePhys/Data/Services/APIClient.swift · perform](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/APIClient.swift:240) | 240–248 | `359753976660` |
| A55 | D8 | [CuePhys/Data/Services/BackendSyncService.swift · fetchSessionPage/fetchPage](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/BackendSyncService.swift:357) | 357–368 | `6bfa8b6b911b` |
| A56 | D8 | [CuePhys/Data/Services/SyncRestoreService.swift · restore session page batching](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreService.swift:159) | 159–178 | `3a90642a17f1` |
| A57 | D8 | [CuePhys/Data/Services/SyncRestoreWorker.swift · Limits](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreWorker.swift:10) | 10–13 | `e97ab4bd0ad4` |
| A58 | D8 | [CuePhys/Data/Services/SyncRestoreWorker.swift · bounded](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreWorker.swift:191) | 191–199 | `e97ab4bd0ad4` |
| A59 | D9 | [CuePhys/Core/Components/BTSetInputGrid.swift · activeIndex](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSetInputGrid.swift:120) | 120–122 | `2b8e1e73b752` |
| A60 | D9 | [CuePhys/Core/Components/BTSetInputGrid.swift · body rows](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSetInputGrid.swift:188) | 188–205 | `2b8e1e73b752` |
| A61 | D9 | [CuePhys/Core/Components/BTSetInputGrid.swift · rowState](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSetInputGrid.swift:382) | 382–386 | `2b8e1e73b752` |
| A62 | D9 | [CuePhys/Core/Components/BTSetInputGrid.swift · madeBallsColumn/targetBallsColumn](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSetInputGrid.swift:516) | 516–551 | `2b8e1e73b752` |
| A63 | D9 | [CuePhys/Core/Components/BTSetInputGrid.swift · SetNumberField make/update/Coordinator](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSetInputGrid.swift:819) | 819–873 | `2b8e1e73b752` |
| A64 | D9 | [CuePhys/Core/Components/BTSetInputGrid.swift · SetNumberKeyboard.init](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSetInputGrid.swift:878) | 878–935 | `2b8e1e73b752` |
| A65 | D9 | [CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift · startTimer/pauseTimer/recalculateElapsed](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift:615) | 615–641 | `24649c00023e` |
| A66 | D9 | [CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift · sequenceStepCounts/formationOptions](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift:817) | 817–828 | `24649c00023e` |
| A67 | D9 | [CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift · addSetChoices](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift:955) | 955–979 | `24649c00023e` |
| A68 | D9 | [CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift · formationOptions(at:)/note edit](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift:1137) | 1137–1148 | `24649c00023e` |
| A69 | D9 | [CuePhys/Features/Training/Views/ActiveTrainingView.swift · drillRecordContent](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/ActiveTrainingView.swift:543) | 543–568 | `1cfddfa7eb44` |
| A70 | D9 | [CuePhys/Features/History/Views/TrainingDataEditorView.swift · TrainingDataDraft.init](/Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDataEditorView.swift:55) | 55–87 | `8bf3a99115c8` |
| A71 | D9 | [CuePhys/Features/History/Views/TrainingDataEditorView.swift · validationErrors/isValid](/Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDataEditorView.swift:115) | 115–126 | `8bf3a99115c8` |
| A72 | D9 | [CuePhys/Features/History/Views/TrainingDataEditorView.swift · TrainingDataEditorView.init/body](/Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDataEditorView.swift:181) | 181–235 | `8bf3a99115c8` |
| A73 | D10 | [CuePhys/Features/Profile/Views/PersonalInfoView.swift · preparePhoto](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/PersonalInfoView.swift:402) | 402–411 | `0de8a4815e31` |
| A74 | D10 | [CuePhys/Features/Profile/Views/AvatarCropView.swift · body/zoom/confirm](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/AvatarCropView.swift:9) | 9–42 | `d96ffd2e6169` |
| A75 | D10 | [CuePhys/Data/Services/AvatarStore.swift · load](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/AvatarStore.swift:34) | 34–56 | `33be6be98a5a` |
| A76 | D10 | [CuePhys/Data/Services/AvatarStore.swift · save](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/AvatarStore.swift:63) | 63–86 | `33be6be98a5a` |
| A77 | D10 | [CuePhys/Data/Services/AvatarStore.swift · AvatarImageProcessor](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/AvatarStore.swift:275) | 275–305 | `33be6be98a5a` |
| A78 | D10 | [CuePhys/Features/BallExtraction/Views/BallExtractionView.swift · loadPhoto](/Users/song/projects/13.billiard_trainer/CuePhys/Features/BallExtraction/Views/BallExtractionView.swift:763) | 763–789 | `0849650ad400` |
| A79 | D10 | [CuePhys/Core/Components/BTShareCard.swift · TrainingSessionSummary](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTShareCard.swift:6) | 6–38 | `58537d9918a3` |
| A80 | D10 | [CuePhys/Core/Components/ShareCardImageRenderer.swift · render](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/ShareCardImageRenderer.swift:12) | 12–56 | `6f6f16010c78` |
| A81 | D10 | [CuePhys/Features/Training/Views/TrainingShareView.swift · beginExport/saveToPhotos](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/TrainingShareView.swift:228) | 228–277 | `a7f219d20bb5` |
| A82 | D10 | [Packages/CuePhysWeChat/Sources/CuePhysWeChat/WeChatSharing.swift · WeChatShareImage.init/encode](/Users/song/projects/13.billiard_trainer/Packages/CuePhysWeChat/Sources/CuePhysWeChat/WeChatSharing.swift:25) | 25–68 | `a54f44ea18b8` |
| A83 | D10 | [Packages/CuePhysWeChat/Sources/CuePhysWeChat/WeChatSharing.swift · WeChatShareSession](/Users/song/projects/13.billiard_trainer/Packages/CuePhysWeChat/Sources/CuePhysWeChat/WeChatSharing.swift:74) | 74–135 | `a54f44ea18b8` |
| A84 | D11 | [CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift · DrillTutorialImageStore](/Users/song/projects/13.billiard_trainer/CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift:7) | 7–18 | `6272cd91104c` |
| A85 | D11 | [CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift · formations/currentSections/currentMediaItems](/Users/song/projects/13.billiard_trainer/CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift:34) | 34–69 | `6272cd91104c` |
| A86 | D11 | [CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift · multiFormationBody/formationScroll](/Users/song/projects/13.billiard_trainer/CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift:95) | 95–138 | `6272cd91104c` |
| A87 | D11 | [CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift · sectionCard image](/Users/song/projects/13.billiard_trainer/CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift:313) | 313–327 | `6272cd91104c` |
| A88 | D11 | [CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift · openViewer/mediaItems](/Users/song/projects/13.billiard_trainer/CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift:482) | 482–498 | `6272cd91104c` |
| A89 | D11 | [CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift · LoopingPlayerView](/Users/song/projects/13.billiard_trainer/CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift:841) | 841–855 | `6272cd91104c` |
| A90 | D11 | [CuePhys/Core/Scene/TableModelLoader.swift · TableAssetImageCache](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/TableModelLoader.swift:663) | 663–696 | `3a2f04403d95` |
| A91 | S1 | [CuePhys/Core/Audio/ShotSoundBank.swift · ShotSoundBank buffers/canonicalFormat](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSoundBank.swift:45) | 45–69 | `ae378ab5832d` |
| A92 | S1 | [CuePhys/Core/Audio/ShotSoundBank.swift · prepare/prepareEngine](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSoundBank.swift:94) | 94–127 | `ae378ab5832d` |
| A93 | S1 | [CuePhys/Core/Audio/ShotSoundBank.swift · play/selectSample](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSoundBank.swift:193) | 193–242 | `ae378ab5832d` |
| A94 | S1 | [CuePhys/Core/Audio/ShotSoundBank.swift · loadBuffers](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSoundBank.swift:292) | 292–315 | `ae378ab5832d` |
| A95 | S1 | [CuePhys/Core/Audio/ShotSoundBank.swift · resourceURL/loadCanonicalBuffer](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSoundBank.swift:329) | 329–373 | `ae378ab5832d` |
| A96 | S1 | [CuePhys/Core/Audio/ShotSound.swift · ShotSoundKind.assetPrefix](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSound.swift:27) | 27–36 | `5f39fcb747bf` |
| A97 | S1 | [CuePhys/Core/Audio/ShotSound.swift · outputGainScale](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSound.swift:55) | 55–63 | `5f39fcb747bf` |
| A98 | D5 | [CuePhysTests/CustomFormationSyncTests.swift · two-library/edit-during-upload/unknown-receipt tests](/Users/song/projects/13.billiard_trainer/CuePhysTests/CustomFormationSyncTests.swift:33) | 33–59 | `a68a876cab0a` |
| A99 | D5 | [CuePhysTests/CustomFormationSyncTests.swift · open-editor/invalid-page tests](/Users/song/projects/13.billiard_trainer/CuePhysTests/CustomFormationSyncTests.swift:88) | 88–100 | `a68a876cab0a` |
| A100 | D10 | [CuePhysTests/ShareCardImageRendererTests.swift · test_allThemesAndFonts_keepLongImageAndReadableQRCodeAfterWeChatEncoding](/Users/song/projects/13.billiard_trainer/CuePhysTests/ShareCardImageRendererTests.swift:129) | 129–161 | `668ab58f6b7b` |
| A101 | D7,D8 | [backend/src/services/syncRecord.js · saveSyncRecord](/Users/song/projects/13.billiard_trainer/backend/src/services/syncRecord.js:22) | 22–32 | `43deffdba4a8` |
| A102 | D7,D8 | [backend/src/routes/trainingSession.js · GET page / POST saveSyncRecord](/Users/song/projects/13.billiard_trainer/backend/src/routes/trainingSession.js:12) | 12–36 | `0477d8934061` |
| A103 | D7,D8 | [backend/src/routes/angleTest.js · GET page / POST saveSyncRecord](/Users/song/projects/13.billiard_trainer/backend/src/routes/angleTest.js:12) | 12–36 | `647bf125f88b` |
| A104 | D7,D8 | [backend/src/models/TrainingSession.js · timestamps / user+updatedAt indexes](/Users/song/projects/13.billiard_trainer/backend/src/models/TrainingSession.js:63) | 63–75 | `3291f3f3b228` |
| A105 | D7,D8 | [backend/src/models/AngleTest.js · AngleTest business fields / timestamps / indexes](/Users/song/projects/13.billiard_trainer/backend/src/models/AngleTest.js:3) | 3–24 | `23195af04b0b` |
| A106 | D7,D8 | [CuePhys/Data/Services/BackendSyncService.swift · TrainingSessionDTO.init(from:)](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/BackendSyncService.swift:110) | 110–151 | `6bfa8b6b911b` |
| A107 | D7,D8 | [CuePhys/Data/Services/BackendSyncService.swift · AngleTestDTO / init(from:)](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/BackendSyncService.swift:181) | 181–205 | `6bfa8b6b911b` |
| A108 | D7,D8 | [CuePhys/Data/Services/BackendSyncService.swift · uploadSession / restore metadata contract](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/BackendSyncService.swift:332) | 332–352 | `6bfa8b6b911b` |
| A109 | D7,D8 | [CuePhys/Data/Services/SyncRestoreService.swift · SyncedRecord transport updatedAt](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreService.swift:6) | 6–26 | `3a90642a17f1` |
| A110 | D7,D8 | [CuePhys/Data/Services/SyncRestoreService.swift · observeDates / advanceAnchor](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreService.swift:190) | 190–211 | `3a90642a17f1` |
| A111 | D4,CR4 | [CuePhys/Features/MultiBallPractice/MultiBallBank.swift · MultiBallBank.draw](/Users/song/projects/13.billiard_trainer/CuePhys/Features/MultiBallPractice/MultiBallBank.swift:92) | 92–130 | `a7f54625ec7c` |
| A112 | D4,CR4 | [CuePhys/Core/Training/TrainingBankStore.swift · TrainingBankStore.load](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingBankStore.swift:6) | 6–35 | `206ea1be7e38` |
| A113 | D3 | [CuePhys/Features/SpatialPractice/SpatialPracticeArchive.swift · SpatialPracticeArchive.begin](/Users/song/projects/13.billiard_trainer/CuePhys/Features/SpatialPractice/SpatialPracticeArchive.swift:79) | 79–112 | `8eaab548bb80` |
| A114 | D6 | [CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift · next](/Users/song/projects/13.billiard_trainer/CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift:685) | 685–707 | `7537b19c052f` |
| A115 | D6,CR4 | [CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift · scheduleDraftSave/usesCurrentBank](/Users/song/projects/13.billiard_trainer/CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift:778) | 778–800 | `7537b19c052f` |

## 本轮文档核验

已核11个D批次与S1独立小批、14个E03模型均有去向；115个实际读取锚点、55个不同文件的行号/SHA与正文索引一致。生产582文件SHA与原覆盖表一致；2个已读测试文件另与冻结Git基线匹配。旧E03两份产物SHA保持；tracked diff为空。仅本方案与P3-ANCHORS.json新增，0构建/测试执行/运行/设备/数据库/网络服务操作。主控仍需收录审核；此处“核验”只指文档身份与覆盖，不代表候选已实现或性能通过。


## 主控收录复核

2026-12-09收录草稿v1.2：D7明确业务payload严格一致，外层传输元数据差异只有经过所有恢复/游标/错误消费者证明才可接受；D8完整JSON计价；S1独立排期。冷题库/空间archive/准度累计记录已分别定位，不能误并入通用内容或历史服务。详细去向以总方案及FINDING-BATCH-MAP为准。以上是计划审阅，不是实施或运行通过。
