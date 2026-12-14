# E03 数据、UI与资源效率深化

状态：静态交付完成，待主控验收。2026-12-09。基线 `c9a35029451b7648a63532272dfed29173fceeea`。

本报告把既有性能审查中的数据和界面热点转成 14 条可复算工作量模型，既说明重复工作，也保留已经有效的后台读取、缓存、分页和生命周期控制。它不是新的缺陷清单；没有运行 App、操作设备、读取用户数据库或改生产/测试代码。

公式、全部输入输出、条件和完整源码 SHA 见 [E03-COUNTS.json](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/efficiency/E03-COUNTS.json)。正文锚点对应同一冻结源码，完整 SHA 清单在文末。原发现的优先级和证据仍以 D04A/B/C、D05、D06 正式报告为准。

## 结论与计算口径

优先研究能够保持结果不变的重复计算：计划卡共用历史计数、心得同轮过滤结果、网格共用 activeIndex、同内容版本的 Bundle 解析及训练菜单聚合。它们有明确重复调用链；真实收益仍取决于用户数据量与 SwiftUI 实际求值次数。持续输入 checkpoint 需要先区分等值/中间态与必须立即耐久的边界，再决定是否合并；同步和整档存储同样不能牺牲恢复、删除顺序与成绩准确性。

图片、网络页和历史冷分页更适合先约束单次工作规模。把200行页改小并不自动减少总下载量；缓存有64MiB计价上限也不等于页面总内存有界。新历史摘要已把数据库读取/缓存工作放到后台，残余扫描是总计算与响应等待，不应重新写成主线程完整历史解码。

- 下表所有数字均为**假设规模算术**，没有读取用户真实规模，不是运行耗时、FPS、温度或RSS。不同场景的输出不叠加成一次操作负载。
- 次数以源码中明确调用或谓词为单位；query返回行不等于物理磁盘读取，逻辑atomic写请求不等于闪存实际写字节。
- main actor同步计算/IO可能阻塞UI；await网络、后台actor工作及串行队列等待必须分别计量，不能统一归为主线程时间。
- Swift值类型CoW赋值、共享UIImage引用不直接算深拷贝；UIImage初始化不证明所有像素当时完成解码；压缩文件/base64/像素计价均不等于RSS。
- 可避免量分为确定重复与条件候选。候选必须保留原事实、owner/revision、恢复顺序和统计口径；没有为性能删除成绩或缩减统计分母。

## 数量总览

| 模型 | 假设输入下的结果 | 原发现 |
|---|---|---|
| E03-01 | 10,000 历史 × 8 张实际求值卡 × 5 次更新：400,000 次会话检查；一次/更新为 50,000，可少 350,000。 | PERF-D04B-003 |
| E03-02 | 同样 10,000 历史：10 次心得列表求值 200,000 次过滤；5 条单日记录的一次核心详情求值 80,000，可分别少 100,000 / 70,000。 | PERF-D04B-004 |
| E03-03 | 600 次合格保存 × 64 KiB envelope：600 次编码/atomic写请求、37.5 MiB 逻辑编码量；20 次必要边界仅为待证明候选。 | PERF-D04A-001 |
| E03-04 | 1,000 条同类恢复历史 × 32 KiB：1,000 次解码、31.25 MiB 存储payload访问；如索引只需 1 个兼容active，可少 999 次非候选解码。 | PERF-D05-001 |
| E03-05 | 200 个稳定update意图对应 10 个实体，每载荷128 KiB：200→10 请求、25→1.25 MiB 原始payload；必须先排除create/delete/inflight变化。 | PERF-D05-002 |
| E03-06 | T=100 / M=150 / D=20 / P=1：46 load、42 write、88 validate、884,400 次ID成员比较；若每档2 MiB，逻辑读92 MiB/写84 MiB。 | PERF-D05-003 |
| E03-07 | 3,650 个日程：today取回3,650行；延续且有官方计划分支取回4次、合计14,600行，不等于物理磁盘读行。 | PERF-D05-006 |
| E03-08 | 60 次新课程drill引用、12 个不同ID：明确的授权/快照两遍120→12 decode；独立历史场景10次body+1点击为11→1。 | PERF-D05-007 |
| E03-09 | 完成前缀100+未完成100行：firstIndex检查10,100→101；若100行实际创建字段，则200键盘/2,400按钮/1,000 stacks。 | PERF-D06-003 |
| E03-10 | 60轮实际求值 × 10 drill × 6 token × 30组：108,000次重复filter谓词；稳定内容一次聚合300次planned扫描及字典操作。 | PERF-D04B-005 |
| E03-11 | 单日640条、64条/页、10个冷cursor：6,400次候选访问、3,520次小数组sort；保留≤65，瞬时sort≤66项。 | PERF-D05-001、PERF-D04B-004 |
| E03-12 | 200条 × 每条1MiB Data：仅base64字段约266.667 MiB JSON；16条候选页约21.333 MiB，但同200条需13请求，总载荷不因此减少。 | PERF-D05-005 |
| E03-13 | 2,000×1,500 point、renderer scale假设2：归一化12MP；512point输出1,048,576像素；JPEG可能最多7次尝试，1MB条件不是硬字节上限。 | PERF-D04C-008 |
| E03-14 | 访问8球形×5图×每图4MiB计价：cache最多16图/64MiB；若40图消费者仍持有，名义surface为160MiB，绝非实测RSS。 | PERF-D04C-009 |

## 模型明细

### E03-01 计划列表每张卡重算整用户历史

**关联**：PERF-D04B-003。**类型**：明确重复工作与条件规模。

**入口与频率**：一次列表更新实际计算 V 张模板卡；K 次这样的更新。

**变量**：`S` owner历史会话条数；`V` 本次实际求值卡数，不等于所有模板数；`K` 完整更新次数。

**成立条件**：S>=0,V>=1,K>=1；同一次更新中S固定。 所有V卡都执行customPlanCard；每次更新内历史不变。K是完整更新次数，不假定K个不同revision，也不按显示FPS猜。

**假设输入**：`S=10000`, `V=8`, `K=5`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `current_session_visits` | `K*V*S` | 400,000 |
| `avoidable_session_visits` | `K*(V-1)*S` | 350,000 |
| `once_per_update_visits` | `K*S` | 50,000 |

**复杂度**：显式会话检查 O(KVS)；同次快照 O(KS+KV)。entries筛选与集合/字符串成本另计。

**执行位置与成本边界**：MainActor/UI；只计显式会话检查，不假定每次都是SQL/关系fault。

**可避免工作**：同一次列表更新复用一份计数快照，去掉 V-1 份相同全史遍历；K*S是保守的一次/更新计数。如果K次更新仍是同一数据revision，还可跨更新复用，但本例未算该额外收益。

**已有有效保护**：LazyVStack限制本次创建数量；首页已有后台overview。

**数据与行为约束**：必须保留owner、kind、非空drillEntries、旧sourceKind=nil、会话ID去重与模板关联口径。

**尚未知的系数**：真实SwiftUI求值次数、关系fault、每session entries数。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Features/Training/Views/PlanListView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/PlanListView.swift:31):31–43, 231–242；SHA `d74f11e1e383…`。
- [CuePhys/Features/Training/ViewModels/TrainingHomeViewModel.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/TrainingHomeViewModel.swift:568):568–582；SHA `ddf959471f08…`。

### E03-02 心得列表及单日详情的重复全史过滤

**关联**：PERF-D04B-004。**类型**：明确重复工作与条件规模。

**入口与频率**：搜索更新列表；单日详情状态变化后重算。

**变量**：`S` owner drill会话条数；`K` 列表完整表达式求值次数；`R` 详情该日可见记录数；`G` 详情完整内容求值次数。

**成立条件**：S>=0,K>=1,R>=0,G>=1；detail求值次数包括每行records.first。 详情核心内容含count+ForEach+逐R行records.first+isEmpty，共R+3；不含toolbar的额外records.isEmpty、onAppear和beginEditing。K不是键数必然值，SwiftUI合并待计数。

**假设输入**：`S=10000`, `K=10`, `R=5`, `G=1`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `list_filter_visits` | `2*K*S` | 200,000 |
| `list_once_visits` | `K*S` | 100,000 |
| `list_avoidable_visits` | `K*S` | 100,000 |
| `detail_content_filter_visits` | `G*(R+3)*S` | 80,000 |
| `detail_once_visits` | `G*S` | 10,000 |
| `detail_content_avoidable_visits` | `G*(R+2)*S` | 70,000 |

**复杂度**：列表显式过滤 O(KS)但每次两遍；详情核心内容 O(G(R+3)S)，另有结果排序/文本处理。

**执行位置与成本边界**：MainActor/UI；每次过滤还可能做字符串拆行/regex/关系检查与排序，其系数随文本长度和entries数量变化。

**可避免工作**：列表visible.isEmpty与days(visible)合为一次快照；详情records复用同次快照，再收敛数据范围。

**已有有效保护**：搜索结果有LazyVStack；免费日期过滤、短路逻辑；编辑只是draft，显式保存才写库。

**数据与行为约束**：reportingDate含手动补记/时区，保留权限、空编号去除、原文不变与显示排序。

**尚未知的系数**：SwiftUI失效次数、字符串长度/regex、结果排序。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift:5):5–28, 41–53, 65–100, 139–158, 193–215, 237–260；SHA `6515adc31667…`。

### E03-03 连续草稿输入整档序列化与atomic写请求

**关联**：PERF-D04A-001。**类型**：条件规模风险。

**入口与频率**：有效aim/nudge、userInput didSet、观察开始；必须通过saveDraft guards且未进入finished可退休分支。

**变量**：`E` 成功经过guard的保存调用次数；`A` 本例每次完整envelope编码字节；`C` 假设可保留的必要持久边界数。

**成立条件**：0<=C<=E；A示例固定，真实用sum(A_i)。C只是条件方案输入。 A固定是便于算术，真实字节是sum(A_i)，答案增长时A_i增加；输入0替换可能清空再append产生两次didSet。

**假设输入**：`E=600`, `A=65536`, `C=20`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `encode_calls` | `E` | 600 |
| `atomic_write_calls` | `E` | 600 |
| `logical_encoded_bytes` | `E*A` | 39,321,600 |
| `conditional_coalesced_bytes` | `C*A` | 1,310,720 |
| `conditional_avoided_bytes` | `(E-C)*A` | 38,010,880 |

**复杂度**：编码总工作 O(sum(A_i))、E次文件调用；A是编码输出规模代理，不是逐字节CPU系数。

**执行位置与成本边界**：MainActor同步encode/createDirectory/write；逻辑写字节非物理闪存刷盘量；等待OS IO和CPU编码须分开。

**可避免工作**：去掉等值观察/多次赋值中间态可减少确定冗余；跨输入合并到C仅为候选，需要先证明恢复耐久语义，非已允许删除580次提交。

**已有有效保护**：restoring/checkpointRetry/run/owner守卫；每日清台保存是离散边界，不能套用600次；普通题数/额度可能有界。

**数据与行为约束**：提交前落档、receipt、pending确认、owner隔离、异常退出恢复不可丢；Swift数组/字典CoW赋值不等于每次深拷贝，JSON编码才明确遍历持久内容。

**尚未知的系数**：每事件是否触发、envelope增长、编码/OS IO时间。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Core/Training/TrainingCheckpointStore.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingCheckpointStore.swift:29):29–32, 131–174；SHA `64fa1deced83…`。
- [CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift:226):226–242, 403–407；SHA `8215854c93f8…`。
- [CuePhys/Features/AngleTraining/ViewModels/AimingQuizViewModel.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/ViewModels/AimingQuizViewModel.swift:21):21, 400–414；SHA `d408bb975ee7…`。
- [CuePhys/Features/AngleTraining/Views/NumericKeypadHUD.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/Views/NumericKeypadHUD.swift:163):163–171；SHA `8eb069e8d909…`。

### E03-04 练习恢复按同类全历史解码

**关联**：PERF-D05-001。**类型**：条件规模风险。

**入口与频率**：attach首次恢复或读失败重试；非每帧。

**变量**：`N` owner+kind且sourceID匹配的记录数；`B` 本例每条存储payload字节；`A` 有效active候选数。

**成立条件**：0<=A<=N；N为匹配后且含payload的候选。 N条均匹配sourceID且有payload；解压后的字节另记R_i，不能用B推出真实内存。

**假设输入**：`N=1000`, `B=32768`, `A=1`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `payload_decode_calls` | `N` | 1,000 |
| `stored_payload_bytes_visited` | `N*B` | 32,768,000 |
| `conditional_indexed_candidate_decodes` | `A` | 1 |
| `conditional_non_candidate_decodes_avoided` | `N-A` | 999 |

**复杂度**：N次payload decode，总解码工作由sum(R_i)及对象结构决定；返回记录集合 O(N)。

**执行位置与成本边界**：MainActor fetch/date排序→每条解压/解码→active检查；排序复杂度取决于存储执行计划，不能断言SQLite全排序；访问总字节非RSS。

**可避免工作**：如果恢复投影可直接给候选，可避免ended载荷解码；不兼容/损坏记录诊断须另有完整策略，不能简单fetchLimit=1。

**已有有效保护**：VM attach有首次guard；新普通历史读取后台summary，不走此recovery；载荷版本/owner校验保护。

**数据与行为约束**：仍按payload.updatedAt选最新兼容active，跨2D/3D恢复、不兼容候选/错误提示、活动回放保护必须保留。

**尚未知的系数**：真实N、压缩比R_i/B_i、数据库执行计划。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift:29):29–30, 107–131；SHA `f2f9e901aa2f…`。
- [CuePhys/Features/BankPractice/BankPracticeViewModel.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/BankPractice/BankPracticeViewModel.swift:222):222–262；SHA `b3b0acffc546…`。

### E03-05 同步排队Q与唯一实体U的放大

**关联**：PERF-D05-002。**类型**：条件规模风险。

**入口与频率**：已明确同意云同步后的一轮积压处理。

**变量**：`Q` 排队意图条数；`U` 唯一可合并实体数；`B` 每次上传最新payload的原始Data字节，不含DTO/JSON/base64。

**成立条件**：1<=U<=Q；示例全部是稳定的update，不含create/delete/inflight变化。 示例所有Q条是已存在的U实体的update，均上传成功且快照保持不变。混有delete/create或在途新generation时重新分组，禁止机械Q/U加速比。

**假设输入**：`Q=200`, `U=10`, `B=131072`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `current_upload_requests` | `Q` | 200 |
| `conditional_coalesced_requests` | `U` | 10 |
| `conditional_avoidable_requests` | `Q-U` | 190 |
| `current_payload_bytes` | `Q*B` | 26,214,400 |
| `conditional_coalesced_payload_bytes` | `U*B` | 1,310,720 |
| `conditional_avoidable_payload_bytes` | `(Q-U)*B` | 24,903,680 |
| `success_ack_batches` | `ceil(Q/64)` | 4 |

**复杂度**：Q次请求/DTO准备；有效状态合并后条件性U次，队列与网络总量 O(QB)。

**执行位置与成本边界**：MainActor读取整个意图队列/按ID取最新记录/转DTO；await网络让出主线程。请求数、主线程准备、网络等待、服务端事务是不同成本。

**可避免工作**：仅同owner、同entity的可交换状态update组，且没有inflight新编辑/删除时，Q→U才成立；生成安全coalescing可减少重复快照。

**已有有效保护**：同意/owner/session代次、single-flight、5–300s失败退避；成功才删除，最终分64个确认。

**数据与行为约束**：create/update/delete顺序、上传中编辑代次、pending delete禁止恢复复活；永久失败需可恢复保留而非丢弃。中断确认前已成功项会重发，不能为去重丢意图。

**尚未知的系数**：真实Q/U分布、同实体编辑代次、网络延迟和DTO字节。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift:90):90–98；SHA `f2f9e901aa2f…`。
- [CuePhys/Data/Services/SyncQueueManager.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncQueueManager.swift:119):119–179, 211–255, 271–285；SHA `2afacbe81eec…`。
- [CuePhys/Data/Services/AccountDataCoordinator.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/AccountDataCoordinator.swift:239):239–271；SHA `a1be6c75c31d…`。

### E03-06 自定义球形整档事务次数与metadata×templates验证

**关联**：PERF-D05-003。**类型**：条件规模风险。

**入口与频率**：非full同步，D个脏操作成功、P个下载页；无旧版本迁移/冲突新增。

**变量**：`T` 存活模板数；`M` metadata数含tombstone且M>=T；`D` 本轮dirty操作数；`P` 下载页面数；`A` 示例近似固定的整档字节。

**成立条件**：M>=T>=0,D>=0,P>=1；有效version2、成功、无新增冲突，T/M固定。 version2有效档案且T/M不变。live模板contains命中位置和为T(T+1)/2；M-T个tombstone各扫T。full模式初始cursor免一次load，失败/冲突路径另算。

**假设输入**：`T=100`, `M=150`, `D=20`, `P=1`, `A=2097152`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `archive_loads` | `2*D+2*P+4` | 46 |
| `archive_writes` | `2*D+P+1` | 42 |
| `archive_validations` | `4*D+3*P+5` | 88 |
| `membership_comparisons_per_validation` | `T*(T+1)//2+(M-T)*T` | 10,050 |
| `membership_comparisons_total` | `(4*D+3*P+5)*(T*(T+1)//2+(M-T)*T)` | 884,400 |
| `logical_read_bytes` | `(2*D+2*P+4)*A` | 96,468,992 |
| `logical_write_bytes` | `(2*D+P+1)*A` | 88,080,384 |
| `candidate_index_ops` | `(4*D+3*P+5)*(T+M)` | 22,000 |

**复杂度**：整档IO O((D+P)A)；成员验证 O((D+P)MT)上界，可换为期望O((D+P)(M+T))集合操作。

**执行位置与成本边界**：MainActor每次load→validate→save再validate；网络await之外同步工作。比较数只计templates.contains的ID谓词，不含模板几何/JSON/其他校验。

**可避免工作**：每次验证建ID Set可把嵌套线性成员比较换为T次插入+M次查询（期望）；整档A可改分记录/日志粒度、跳过无变化状态写，但不能未经协议设计把42次耐久操作压成1次。

**已有有效保护**：单模板结构与256KiB传输限制；immutable operationId、generation、cursor原子性，多实例不拿过期archive覆写。

**数据与行为约束**：保留pending/ack耐久、tombstone、冲突副本、转移receipts和坏分页原子性。CoW archive局部赋值不直接算A次深拷贝。

**尚未知的系数**：真实T/M/D/P/A、JSON结构与文件IO时间。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Data/Services/CustomFormationStore.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/CustomFormationStore.swift:151):151–200, 233–297；SHA `020b70c88473…`。
- [CuePhys/Data/Services/CustomFormationSyncService.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/CustomFormationSyncService.swift:39):39–84；SHA `79398b1a621e…`。

### E03-07 今日安排与延续操作的全日程重复读取

**关联**：PERF-D05-006。**类型**：条件规模风险。

**入口与频率**：首页task today或显式carryForwardLatestUnfinished。

**变量**：`S` owner全部日程数；`H` 延续分支是否有activePlan与officialPlan，0/1。

**成立条件**：H∈{0,1},S>=1；carry已找到previous。 找到previous才继续；current查询1、latest查询1、最终requiredToday1；H=1的addOfficialLessons再requiredToday1，即使所选official ids为空也会进入。

**假设输入**：`S=3650`, `H=1`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `today_query_calls` | `1` | 1 |
| `today_rows_returned` | `S` | 3,650 |
| `carry_query_calls` | `3+H` | 4 |
| `carry_rows_returned` | `(3+H)*S` | 14,600 |

**复杂度**：有限调用次数×全部S日程，O(S)每次；旧日筛选/归档遍历与保存另计。

**执行位置与成本边界**：MainActor同步fetch与筛选；返回model数量/数组遍历计数不等同物理磁盘行读或关系fault数量。

**可避免工作**：查询当前日/需要归档旧日，复用一次操作的日程快照，减少重复全S；可避免量依保留的归档/未完成索引策略，未填不成立的常量目标。

**已有有效保护**：首页只在task触发，不是每body；new TrainingTodayRead摘要另有日期/ID范围。

**数据与行为约束**：localDayKey/时区、同日确定选取、latest archived unfinished、课程推进role、旧日归档不可改变，不删日程。

**尚未知的系数**：真实S、归档状态分布、modelContext对象复用。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Data/Services/TodayTrainingScheduleService.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:202):202–227, 411–414, 435–476, 498–501；SHA `a44855e009a9…`。
- [CuePhys/Features/Training/Views/TrainingHomeView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/TrainingHomeView.swift:169):169–185, 1242–1255；SHA `60474ea5a554…`。

### E03-08 Bundle内容在授权与快照、历史来源中重复解码

**关联**：PERF-D05-007。**类型**：明确重复工作与条件规模。

**入口与频率**：课程批量加入今日安排；另一个独立场景为历史详情body来源检查与点击。

**变量**：`R` 新加入课程中drill引用次数，可重复ID；`U` R次引用中的不同有效drill ID数；`C` Bundle类别数，当前8；`H` 同一历史详情来源检查实际body求值次数；`J` 来源跳转点击数。

**成立条件**：1<=U<=R,C=8；H+J>=1，课程与历史是独立场景。 课程场景R引用均有效、权限通过且所选课尚未加入。2R仅授权与snapshot的两遍，不是整个操作所有内容工作的上限。每次命中类别只探测1至C处；2RC为上界。历史场景为有效且稳定的同一official/library来源，template走fetchCount不适用。

**假设输入**：`R=60`, `U=12`, `C=8`, `H=10`, `J=1`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `course_explicit_decodes` | `2*R` | 120 |
| `course_version_cache_decodes` | `U` | 12 |
| `course_avoidable_decodes` | `2*R-U` | 108 |
| `course_category_probe_upper` | `2*R*C` | 960 |
| `history_source_decodes` | `H+J` | 11 |
| `history_version_cache_decodes` | `1` | 1 |
| `history_avoidable_decodes` | `H+J-1` | 10 |

**复杂度**：所计两遍为2R次decode，成本 O(sum(resource_bytes_at_each_call))；版本cache降低至U次冷decode。

**执行位置与成本边界**：这两个消费者在UI/MainActor同步调用nonisolated静态函数；nonisolated不自动迁出主线程。每次有效decode含Bundle查找、Data(contentsOf:)和JSONDecoder；字节/结构复杂度随资源变化。

**可避免工作**：授权与快照共享同一内容版本的已解析值；历史来源的存在性结果按内容版本/ID失效。两场景分别是120→12次、11→1次，不把它们相加成单次操作。

**已有有效保护**：DrillContentService主目录加载及DrillTryoutBoardStore已有缓存；本模型只计不经过这些缓存的明确静态decode。缺失/损坏短路，已存在日程不再制作快照。

**数据与行为约束**：不得把未知内容默认为免费；保持旧记录冻结快照、权益当下判断、OTA/版本失效、错误诊断。缓存内容不能缓存用户权益许可。

**尚未知的系数**：各内容字节/类别命中位置、调用次数/版本。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Data/Services/DrillContentService.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/DrillContentService.swift:399):399–408, 544–560；SHA `4b77ded4a3f4…`。
- [CuePhys/Data/Services/DrillTrainingPlanService.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/DrillTrainingPlanService.swift:21):21–23, 35–40；SHA `eaadba341871…`。
- [CuePhys/Data/Services/TodayTrainingScheduleService.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:240):240–280, 532–558；SHA `a44855e009a9…`。
- [CuePhys/Features/Training/Views/PlanDetailView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/PlanDetailView.swift:819):819–835；SHA `e8cb17a0e78f…`。
- [CuePhys/Features/History/Views/TrainingDetailView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDetailView.swift:233):233–242, 279–301；SHA `684497f47663…`。

### E03-09 录入网格重复firstIndex与每字段预建数字键盘

**关联**：PERF-D06-003。**类型**：明确重复工作与条件规模。

**入口与频率**：一次网格行状态求值；另计实际makeUIView创建的未完成行字段。

**变量**：`k` 已完成前缀行数；`m` 其后未完成行数；`E` 两个数字字段均实际makeUIView的未完成行数；`A` 候选按需保留的键盘数，例1个焦点字段。

**成立条件**：k>=0,m>=1,E>=1,0<=A<=2E；全完成m=0另见conditions。 firstIndex公式要求m>=1且k完成前缀后全未完成，N=k+m行都实际求rowState；全完成m=0时firstIndex调用为0。E只计本轮真实makeUIView创建数，不能直接取总历史组数。

**假设输入**：`k=100`, `m=100`, `E=100`, `A=1`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `row_local_completed_checks` | `k+m` | 200 |
| `first_index_checks` | `m*(k+1)` | 10,100 |
| `once_first_index_checks` | `k+1` | 101 |
| `avoidable_first_index_checks` | `(m-1)*(k+1)` | 9,999 |
| `created_fields` | `2*E` | 200 |
| `created_keyboards` | `2*E` | 200 |
| `created_buttons` | `24*E` | 2,400 |
| `created_stacks` | `10*E` | 1,000 |
| `conditional_deferred_buttons` | `12*(2*E-A)` | 2,388 |

**复杂度**：行状态 O(N+m(k+1))，最坏O(N²)；实际字段创建对象数 O(E)，不是所有状态更新都O(E)重建。

**执行位置与成本边界**：UI/MainActor同步firstIndex及UIKit构造。每字段一套UIInputView、4行+1容器UIStackView、12个UIButton；布局约束/配置/闭包另计。对象数不是字节或峰值RSS。

**可避免工作**：一次求值先算activeIndex，保持行状态不变即可少9999次ID位置前的完成标志检查。键盘可探索首次聚焦再构造/安全复用；2388是例中可后移的按钮构造，不是已证明总生命周期免分配。

**已有有效保护**：已完成行使用Text；UIKit representable稳定更新走updateUIView，不是每个SwiftUI body都创建键盘；声明200行不等于已创建200套。

**数据与行为约束**：保留组顺序、第一未完成组、完成/删除/输入焦点、可访问性、最小触控区和字段绑定。共享键盘须避免旧field/coordinator与焦点生命周期错误。

**尚未知的系数**：实际makeUIView次数/存活数、布局与焦点成本。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Core/Components/BTSetInputGrid.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSetInputGrid.swift:120):120–122, 184–207, 382–386, 516–551, 819–832, 878–935；SHA `2b8e1e73b752…`。

### E03-10 1Hz计时更新携带菜单计划组重复聚合

**关联**：PERF-D04B-005。**类型**：明确重复工作与条件规模。

**入口与频率**：计时运行期间每秒发布elapsedSeconds；实际重求值的drill菜单才计入B与D。

**变量**：`B` 观察到或假设的菜单求值轮数；`D` 每轮实际调用addSetChoices的drill数；`P` 每个drill plannedSets数；`F` 每个drill不同formation token数；`O` 每个drill formation options数。

**成立条件**：B>=1,D>=1,1<=F<=P；plannedSets/内容在B轮内不变。 本例B轮期间D组plannedSets/内容版本不变，所有drill通过mode guard。B=60仅假设一分钟内60次实际重算，不等于已测。D不是Tab总数的无条件替代。

**假设输入**：`B=60`, `D=10`, `P=30`, `F=6`, `O=6`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `inner_planned_filter_visits` | `B*D*F*P` | 108,000 |
| `outer_planned_visits` | `B*D*P` | 18,000 |
| `option_search_upper_checks` | `B*D*F*O` | 21,600 |
| `once_per_content_aggregate_visits` | `D*P` | 300 |
| `conditional_filter_visits_replaced` | `B*D*F*P-D*P` | 107,700 |

**复杂度**：明确planned.filter谓词 O(BDFP)，option最坏O(BDFO)；首次token聚合可期望O(DP)。

**执行位置与成本边界**：MainActor派生：每个独立token重新filter全部P，再first匹配option；另有sequenceStepCounts与formationOptions组织。1Hz是已知发布频率，不保证每秒所有Tab子树求值；网络/物理无此乘数。

**可避免工作**：按不可变plannedSets/content revision组织一次聚合，并让计时展示与非时钟派生解耦。本例108000次filter谓词可换为300次planned扫描及字典操作；两种操作的CPU成本不同，不推加速比。

**已有有效保护**：无mode的旧自由记录在contains guard后返回；formations资源已有cache，未声称每秒重解JSON；暂停/取消结束timer。

**数据与行为约束**：新增组、球形/模式/剂量改变时必须失效；保持token首次出现顺序、自由记录行为与displayName映射。

**尚未知的系数**：实际每tick哪些子视图求值、内容revision频率。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift:329):329–331, 615–641, 817–823, 955–979；SHA `24649c00023e…`。
- [CuePhys/Features/Training/Views/ActiveTrainingView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/ActiveTrainingView.swift:4):4–9, 543–568；SHA `1cfddfa7eb44…`。

### E03-11 新历史摘要路径的冷cursor扫描与有界保留

**关联**：PERF-D05-001、PERF-D04B-004。**类型**：优化反证与条件成本。

**入口与频率**：普通历史页逐页请求未缓存cursor；这是与全载荷恢复/心得全史的对照及剩余成本，不是新增同因缺陷。

**变量**：`N` 某日符合历史精确谓词的summary数；`Nc` 每次scan取到的日期候选summary数，含邻日候选；`L` 单页返回上限，当前默认64；`C` 完整翻阅所需冷cursor数，例ceil(N/L)。

**成立条件**：1<=N<=Nc,1<=L<=128,C=ceil(N/L)；完整冷分页。 N稳定、0错误、所有C页均cache miss且完整翻阅，C=ceil(N/L)。每页cursor之前的记录仍扫描但不append。Σ(N-jL)是append/sort调用数，不是排序比较数；真实底层SQL/物理IO另测。

**假设输入**：`N=640`, `Nc=640`, `L=64`, `C=10`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `candidate_summary_visits` | `C*Nc` | 6,400 |
| `eligible_append_sort_calls` | `C*N-L*C*(C-1)//2` | 3,520 |
| `retained_after_step_upper` | `L+1` | 65 |
| `transient_sort_items_upper` | `L+2` | 66 |
| `conditional_one_scan_visits` | `Nc` | 640 |
| `conditional_repeated_candidate_visits` | `(C-1)*Nc` | 5,760 |

**复杂度**：候选扫描 O(CNc)；最多sum(N-jL)次有界排序，每次≤L+2元素，保留O(L)，排序精确比较次数未知。

**执行位置与成本边界**：summary读取与cache工作经过后台read/cache/ModelActor；残余扫描影响总CPU和响应等待，不能全记MainActor阻塞。每个eligible append后sort有界数组，count>L+1才removeLast，瞬时排序最多L+2。

**可避免工作**：如证明索引排序能保持civil/instant混合语义，可把整轮10个冷cursor的6400次候选访问降为一次扫描；或带版本缓存有序日集合。后者会增加O(N)保留，不能同时声称维持原有O(L)空间。

**已有有效保护**：16条/4MiB historyCache、revision/owner/cursor/limit键；命中不重扫。底层按128分批、有取消、summary而非完整回放；date范围±1天再按用户时区精确过滤。

**数据与行为约束**：保留混合civil/instant日期、同日排序tie-break、不可读诊断、owner lease与generation。分页输出64不等于工作量64；不删除成绩来控制N。

**尚未知的系数**：真实Nc/N分布、cache命中、每次sort比较、后台排队。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Data/Services/TrainingHistoryRead.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingHistoryRead.swift:66):66–89, 110–132；SHA `50959fbb894e…`。
- [CuePhys/Data/Services/TrainingReadService.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingReadService.swift:46):46–51, 304–325；SHA `938281f2f3bf…`。
- [CuePhys/Data/Services/TrainingReadCache.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingReadCache.swift:8):8, 102–114, 161–175；SHA `9f0298b534c8…`。

### E03-12 同步网络页的行数上限与响应字节规模

**关联**：PERF-D05-005。**类型**：条件规模风险。

**入口与频率**：恢复用户训练数据的一个200条网络页；worker分批发生在整页Data与DTO解码以后。

**变量**：`n` 当前例网络页记录数，<=200；`b` 每记录sourcePayloadSnapshot原始Data字节；`p` 候选网络页行上限。

**成立条件**：1<=n<=200,b>=0,p>=1；b为Data字节。 每行1MiB raw Data符合客户端<1450000字节门槛；是否已有这种真实页未知。公式仅base64字段字符字节，不含JSONmetadata/DTO其余字段，非实际在线传输量。p16是比较输入，不是已批准配置。

**假设输入**：`n=200`, `b=1048576`, `p=16`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `base64_payload_bytes_per_row` | `4*ceil(b/3)` | 1,398,104 |
| `current_json_payload_bytes_lower` | `n*4*ceil(b/3)` | 279,620,800 |
| `decoded_payload_data_bytes` | `n*b` | 209,715,200 |
| `candidate_page_payload_bytes_lower` | `min(n,p)*4*ceil(b/3)` | 22,369,664 |
| `candidate_requests_for_same_rows` | `ceil(n/p)` | 13 |
| `same_records_raw_payload_bytes` | `n*b` | 209,715,200 |

**复杂度**：单页JSON和DTO工作随sum(payload_bytes)增长 O(nb)，200行界只控制n；分小页不消除全量恢复总字节。

**执行位置与成本边界**：session.data(for:)收完整响应Data，JSONDecoder随后产整页DTO；APIClient未标MainActor，不把await网络等待及全部decode武断算成UI阻塞。restore worker明确off-main，32条/2MiB是worker批目标；页响应仍可大。

**可避免工作**：服务端同时限制响应字节/分页并客户端流式或更细页可约束单次工作集。本例200→16条使单页base64载荷部分从266.667MiB到21.333MiB，但同样200条需13请求且总载荷约不变，不能称总量节省。

**已有有效保护**：新restore已逐页，不使用旧fetchAllPages；server复合cursor、through/owner绑定，worker32条/2MiB/8ms自适应及generation授权。8ms不是硬实时保证；单大合法记录可单独运行。

**数据与行为约束**：不截断opaque成绩载荷；同时间戳不漏行、完整页验证、失败不前移watermark、pending delete保护。base64字节与DTO原始Data不能直接相加成RSS；gzip/HTTP传输压缩另算。

**尚未知的系数**：真实每行字节、传输压缩、decoder分配/对象生命周期。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [backend/src/services/syncPage.js](/Users/song/projects/13.billiard_trainer/backend/src/services/syncPage.js:3):3, 28–41；SHA `ca6178478462…`。
- [backend/src/models/TrainingSession.js](/Users/song/projects/13.billiard_trainer/backend/src/models/TrainingSession.js:58):58–59；SHA `3291f3f3b228…`。
- [CuePhys/Data/Services/BackendSyncService.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/BackendSyncService.swift:6):6–25, 357–368；SHA `6bfa8b6b911b…`。
- [CuePhys/Data/Services/APIClient.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/APIClient.swift:78):78–96, 114–119, 240–248；SHA `359753976660…`。
- [CuePhys/Data/Services/SyncRestoreService.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreService.swift:159):159–178；SHA `3a90642a17f1…`。
- [CuePhys/Data/Services/SyncRestoreWorker.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreWorker.swift:10):10–13, 191–199；SHA `e97ab4bd0ad4…`。
- [CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift:60):60–67；SHA `f2f9e901aa2f…`。

### E03-13 头像完整源图处理与输出像素/编码尝试

**关联**：PERF-D04C-008。**类型**：条件规模风险。

**入口与频率**：选照片→裁剪→保存头像；球形提取也load完整Data但不套用头像JPEG循环。

**变量**：`W` 归一化image.size宽，单位point；`H` 归一化image.size高，单位point；`s` 假设renderer实际scale；`T` 目标renderer边长point，当前512；`q0` 初始JPEG quality，0.88；`qstop` 循环条件quality阈值，0.35；`dq` 每轮quality减量，0.1。

**成立条件**：W,H,s,T>0,q0>qstop,dq>0；最多编码次数假定每轮仍超限且非nil。 示例只在非up归一化、实际scale=2且按4B/pixel模型时为12MP/48MB名义surface；输出1,048,576像素/4MiB。每次JPEG仍>1000000bytes且非nil才到7次；quality最终约0.28仍可能>1MB，所以不是硬输出字节上限。

**假设输入**：`W=2000`, `H=1500`, `s=2`, `T=512`, `q0=0.88`, `qstop=0.35`, `dq=0.1`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `normalization_pixels` | `W*H*s*s` | 12,000,000 |
| `nominal_four_byte_normalization_surface` | `4*W*H*s*s` | 48,000,000 |
| `output_pixels` | `T*T*s*s` | 1,048,576 |
| `nominal_four_byte_output_surface` | `4*T*T*s*s` | 4,194,304 |
| `maximum_encoding_attempts` | `1+ceil((q0-qstop)/dq)` | 7 |

**复杂度**：归一化名义像素 O(WHs²)，输出 O(T²s²)，JPEG最多7次同尺寸编码；图片压缩字节与像素数不是同一量。

**执行位置与成本边界**：AvatarStore为MainActor，save内jpegData在首次网络await前同步执行。异步loadTransferable不等于随后图像工作后台化；UIImage(data:)创建不证明像素解码当时全部完成。normalize只有orientation非up才画完整尺寸。

**可避免工作**：先按用途downsample到足够裁剪/输出精度可减少进入完整raster的像素面积，仍需保留裁剪可用精度。512是renderer point，未显式scale=1，不能说固定512×512px或1MiB。可用具体编码预算避免最多7次重试，但需保留画质/服务端约束。

**已有有效保护**：orientation为up时直接返回输入；头像只有当前loadedKey/单image缓存和owner generation，不是无限image集合；输出512point、质量循环已存在。

**数据与行为约束**：正确旋转、裁剪、owner切换与旧头像失败恢复不能改变。crop的CGImage可能共享backing，不能按每次crop算全深拷贝。四字节像素只是名义模型，实际bitmap格式/解码器/颜色空间/RSS待测。

**尚未知的系数**：图片orientation/scale/像素格式、lazy decode触发、JPEG质量大小曲线。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Features/Profile/Views/PersonalInfoView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/PersonalInfoView.swift:402):402–411；SHA `0de8a4815e31…`。
- [CuePhys/Data/Services/AvatarStore.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/AvatarStore.swift:12):12–45, 63–74, 275–305；SHA `33be6be98a5a…`。
- [CuePhys/Features/BallExtraction/Views/BallExtractionView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/BallExtraction/Views/BallExtractionView.swift:763):763–789；SHA `0849650ad400…`。

### E03-14 精讲已访问内容保留与图片缓存所有权

**关联**：PERF-D04C-009。**类型**：条件规模风险。

**入口与频率**：同一次精讲会话先后访问Z个球形；另在当前图集一次收集该球形海报。

**变量**：`Z` 已访问球形数；`I` 每球形不同图片数，例彼此不重复；`B` 每图bytesPerRow*height计价字节，例4MiB；`L` 图片cache计价上限，当前64MiB。

**成立条件**：Z>=1,I>=1,0<B<=L；相同图片计价、一图单实例是算术假设。 示例40个不同图片、每图只有一个实际实例且消费者继续持有才是160MiB名义surface；并非已证明160MiB RSS或全局硬上限。重复构造/解码触发、层纹理和释放时刻需要后续测量。首次访问lookup40也不含后续body/图集复查。

**假设输入**：`Z=8`, `I=5`, `B=4194304`, `L=67108864`。以下输出全部由同一 JSON 复算。

| 输出指标 | 公式 | 输出 |
|---|---|---:|
| `first_visit_image_lookups` | `Z*I` | 40 |
| `current_formation_images` | `I` | 5 |
| `equal_cost_cache_capacity` | `L//B` | 16 |
| `equal_cost_cache_owned_bytes_upper` | `min(Z*I,L//B)*B` | 67,108,864 |
| `conditional_all_consumer_surface_cost` | `Z*I*B` | 167,772,160 |
| `conditional_visible_only_surface_cost` | `I*B` | 20,971,520 |
| `conditional_offscreen_surface_cost` | `(Z-1)*I*B` | 146,800,640 |

**复杂度**：保留的内容规模随已访问Z×I增长；cache hit O(K)，insert/淘汰逐次O(K)，其中K按非零图片计价受L约束。

**执行位置与成本边界**：UI同步遍历sections并查cache；cache的NSLock内做load闭包，hit也recent.removeAll线性走LRU。每次插入/淘汰的costs.values.reduce遍历当前K项。UIImage文件初始化不保证全部像素已解码。

**可避免工作**：可让不活跃球形仅保留轻量阅读状态，按需重建重量图片/子树；需先验证不回顶与深滚动锚点。O(K) LRU维护可替换结构，但64MiB使K受图片尺寸约束，优先级不能仅看大O。

**已有有效保护**：未访问球形不建；全局cache按cgImage字节计价严格限64MiB，zero-cost/超额图不缓存；视频仅isActive播放，非活动和dismantle会pause。缓存淘汰不影响借用图像。

**数据与行为约束**：图片可以被SwiftUI Image和图集poster继续引用，cache上限不是页面/全App RSS上限；共享UIImage引用不等于复制像素，cache与消费者不能简单相加。独立滚动状态与非lazy深滚动稳定是现有明确设计要求。

**尚未知的系数**：UIImage实例身份/借用寿命、CGImage计价、实际解码/纹理/RSS。后续隔离计数/采样应补这些量，而不是用本表推算毫秒。

**源码锚点**：
- [CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift:7):7–18, 28–32, 99–138, 313–327, 482–498, 539–551, 841–855；SHA `6272cd91104c…`。
- [CuePhys/Core/Scene/TableModelLoader.swift](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/TableModelLoader.swift:663):663–696；SHA `3a2f04403d95…`。

## 收敛顺序与后续验证

1. **确定性计数先行**：用受控数据核对 E03-01/02/08/09/10 的求值和构造次数，并以相同输出对照一次快照/索引候选。先验证是否真的发生了每轮重复，尤其不要用根body失效代替实际 UIKit 构造或所有Tab重算。
2. **耐久语义单独建模**：E03-03/05/06/07 在后续获准优化前，明确正常、后台切换、异常退出、owner切换、删除与在途修改边界。先减少等值计算/整档验证，不能为减少次数跳过pending确认或更改历史事实。
3. **规模约束与峰值分开验证**：E03-04/11 按历史/单日规模阶梯核候选和decode数；E03-12 按响应字节核页与worker两层边界；E03-13/14 按像素、orientation、访问球形数核分配与释放。网络分小页增加请求数、缓存全集增加内存等取舍需记录。
4. **真实设备后置**：在这些工作量与语义模型得到确认以后，才对相同冻结构建、数据和操作采样UI阻塞/帧节奏/分配/温升。当前数字不能解释升级后那台iPad的具体帧率，也不能宣称与iPhone16 Pro的性能倍数。

本次没有把全部51项原发现扩展为精确数字。owner转换/迁移、启动读模型回填、共享资源预热及摄像机/物理等仍沿用对应域报告或E01/E02模型；不能因E03未单列而视为已无成本。源码中已有缓存并不保证零成本，也不能反向忽略这些优化而回到全量无界的描述。

## 交付核验

14 条模型，82 个公式输出均用 JSON 内输入独立复算通过；39 处源码引用、36 个不同源码文件的 SHA 同时匹配独立工作树、主树与覆盖清单，所有行号存在。完整582条源码 SHA 再核全部一致，tracked git diff 为空。0构建、0测试执行、0运行验证、0设备/模拟器动作、0用户数据库或网络服务访问。仅写本报告与 E03-COUNTS.json；旧审查产物不改。

这些核验证明公式、出处和分析边界一致；不证明代码已优化、性能目标已达到或运行假设已成立。主控需要串行复核后收录。

## 完整源码SHA

| 路径 | SHA-256 |
|---|---|
| `CuePhys/Core/Components/BTSetInputGrid.swift` | `2b8e1e73b752a03a51f89b44132e5d3b03d60d0dc2a4740c22ce01de12ccc1c3` |
| `CuePhys/Core/Scene/TableModelLoader.swift` | `3a2f04403d9540dd825c3c5b909ef0f905db4a6d18609d5475eabbddc4451739` |
| `CuePhys/Core/Training/TrainingCheckpointStore.swift` | `64fa1deced83b4dc76e24e400b5c0c674a01b372178035d6102bf55955cbb30e` |
| `CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift` | `f2f9e901aa2f2bd922beaa43dcd1ce0c8587ab3ec0030bffd3c632b8ca18a972` |
| `CuePhys/Data/Services/APIClient.swift` | `359753976660b3ee28994e17fec799a315a58e650e5835e1877c2c5968af4c31` |
| `CuePhys/Data/Services/AccountDataCoordinator.swift` | `a1be6c75c31d15dcfbbb3772f6d3767b67d4a11d305348143bbaf864552fb399` |
| `CuePhys/Data/Services/AvatarStore.swift` | `33be6be98a5a5141d8852c3f7cc1f07a4ca3a7889e67f93e02c026ae9e21c1ae` |
| `CuePhys/Data/Services/BackendSyncService.swift` | `6bfa8b6b911bb53678ef7b5d1a45be924d599fdc2cd1602c24d9c02582e56d5d` |
| `CuePhys/Data/Services/CustomFormationStore.swift` | `020b70c884737682fd42e935a33f058bc8cbde4849f147f81a321e849437d968` |
| `CuePhys/Data/Services/CustomFormationSyncService.swift` | `79398b1a621e21ab74e700032ad363f11c6bec674694d5e7a301a63aadc95a43` |
| `CuePhys/Data/Services/DrillContentService.swift` | `4b77ded4a3f445d4fa0468d2d104cb1cdbfec135e8c79fcf1da11192613e50de` |
| `CuePhys/Data/Services/DrillTrainingPlanService.swift` | `eaadba341871622d24c9852d184f7977b1ffa19b6c3351d5d859ee22d9e702ae` |
| `CuePhys/Data/Services/SyncQueueManager.swift` | `2afacbe81eecd5e09a53c6987643486dff36e6c4eb23602ed5cb34cf9f241e82` |
| `CuePhys/Data/Services/SyncRestoreService.swift` | `3a90642a17f1c38a32d5902a6e0cccb0429e0636a3c5eb563d0fc3467e8ae315` |
| `CuePhys/Data/Services/SyncRestoreWorker.swift` | `e97ab4bd0ad46965e7685d794d2a56db0936e9e3b8da246a28972b469cb74274` |
| `CuePhys/Data/Services/TodayTrainingScheduleService.swift` | `a44855e009a93acac0738e0188a301acf198263a670a284c391f748e8e1ad16b` |
| `CuePhys/Data/Services/TrainingHistoryRead.swift` | `50959fbb894e47364b3d4b3bb3dde76e3a977259276b338726193006063eac89` |
| `CuePhys/Data/Services/TrainingReadCache.swift` | `9f0298b534c8ee05494badb2f151f610209e8e8bbc203c3fe2aee3527d9c40e2` |
| `CuePhys/Data/Services/TrainingReadService.swift` | `938281f2f3bf46d7e145bbe99102722b227d878499bba884048c360a8bb71f47` |
| `CuePhys/Features/AngleTraining/ViewModels/AimingQuizViewModel.swift` | `d408bb975ee7c1ea6ba94997bf9318747a13042c29759a597d19bcbbb24a50fd` |
| `CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift` | `8215854c93f84b3e5b0e25778cdb070d1ec460437930ffe8746c2719089ab2d2` |
| `CuePhys/Features/AngleTraining/Views/NumericKeypadHUD.swift` | `8eb069e8d909af76d253973a9a5a7296545b91b673e31227f7a7c35979f57983` |
| `CuePhys/Features/BallExtraction/Views/BallExtractionView.swift` | `0849650ad400c9bfd8fc4764750316fcbf33d9f5258c603bca1a9d57970a50f0` |
| `CuePhys/Features/BankPractice/BankPracticeViewModel.swift` | `b3b0acffc546348bcf4c1051bdcf81ea4e71e2d6196df57e8e7dd882c512a887` |
| `CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift` | `6272cd91104cbf14fa799df73b31e4cbd25c75b9203723a87f24c283598a8bd1` |
| `CuePhys/Features/History/Views/TrainingDetailView.swift` | `684497f4766301193bc93e0fdd478088d40c8da09fb54c602b914e4679ebc1f7` |
| `CuePhys/Features/Profile/Views/PersonalInfoView.swift` | `0de8a4815e3154da774c3a754299247788d4f55d867b533ea1d95233652ec83b` |
| `CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift` | `24649c00023e5a75bce024deb914e6fc21719ac1ed85f67fe81c236819b24f1c` |
| `CuePhys/Features/Training/ViewModels/TrainingHomeViewModel.swift` | `ddf959471f0883c4661fb596244365be60b7fca259904a77afc03bdf1a331ab9` |
| `CuePhys/Features/Training/Views/ActiveTrainingView.swift` | `1cfddfa7eb44d3a6f74aacf77ade6400b61272e0ee4beb408eddc35143563be5` |
| `CuePhys/Features/Training/Views/PlanDetailView.swift` | `e8cb17a0e78f05869ed4370f05c811b074932468d0792f919fb644bb25aa7bd0` |
| `CuePhys/Features/Training/Views/PlanListView.swift` | `d74f11e1e3835e819b32c981a3f49e1a8b48e46e2e177d9a8db19ce9f7b23ca2` |
| `CuePhys/Features/Training/Views/TrainingHomeView.swift` | `60474ea5a5545c39c8eca4ff7cfa30499146a31ce09945dc42318ce0952b8c1c` |
| `CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift` | `6515adc31667668b22fc9d6af6a37b014cc6064daf208b10a1be1c464e1aaacc` |
| `backend/src/models/TrainingSession.js` | `3291f3f3b22858dc0e4aac66d7d40914f54836411f215b124cf0a7972e9359c9` |
| `backend/src/services/syncPage.js` | `ca61784784626b83f51b76012ef422d6bdb4bf12981563c49b4409eb1db280fa` |
