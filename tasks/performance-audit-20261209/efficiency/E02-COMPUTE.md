# E02 计算量与效率深化

2026-12-09；冻结基线 `c9a35029451b7648a63532272dfed29173fceeea`。角色 iOS Architect，沿用当前会话模型。只读源码、只写本报告和 `E02-COUNTS.json`；无生产修改、构建、设备、数据库或计时实验。所有数量是源码结构与明确假设规模的算术，不是实测耗时/FPS/温度。

## 分析过程（持续落盘）

- 已读取 E 阶段 PLAN、适用 adapter/architect 规则，并以 D03/D04A/B/C 的正式发现为入口重新核源码。
- 已复核当前 `SimulationModel.appDefault = .planarReference`；空间练习显式 `.spatialPractice`。不按过时注释把全 App 当空间物理。
- 已复核普通 `predict` 的 49+13+13 次短物理评分，与 `predictForPositionSolve` 的解析黄金分割分支不同；96 个近库候选先剪枝，再由幸存者进完整引擎。
- 已复核反解请求内 aim/cell cache、零横塞切片及后台并行；Bank/Kick 解析粗扫、两池各8次歧义引擎预算、最多3个谷底和最终呈现一次，不能把粗扫候选全算成完整仿真。
- 已复核图谱8轨任务与9种路径预制；继续核对推荐窗口、出题、评分和240Hz后处理。

## 结论与口径

本轮形成 **12 个成本模型、39 个源码文件锚点**，均已与冻结 Git blob 核对 SHA；完整变量、公式、输入/输出和逐锚点 SHA 在 [E02-COUNTS.json](E02-COUNTS.json)。这些是原 PERF 台账的计算量深化，**新增问题数为 0，运行验证数为 0**。未执行 App、测试或性能计时。代码注释中历史毫秒、百分比、平均迭代次数均不作为本轮证据。

最值得进一步隔离验证的，是落选/已失效结果仍做的工作、主 Actor 的同步后处理，以及随路径长度/候选范围增长的循环。后台执行和并行可以减少等待，但不会自动减少总 CPU 工作；不能把总 CPU 工作、墙钟延迟和主线程暂停混为一谈。

| 模型 | 已核数量或公式 | 发生阶段 | 原 PERF 关联 |
|---|---|---|---|
| M01 平面事件枚举 | 16 球每轮 120 对；假设仅一球平移、无接触重叠，后续有资格求根的球对最多 15 对 | 实际引擎事件轮 | D03-001/002 |
| M02 空间误差控制 | 通常每试步整步＋两半步，即 3 次 integrate；静止快捷可为 1 次 | 显式空间求解 | D03-003 |
| M03 瞄准入口 | 普通 predict 名义 49＋13＋13 次短评分；fast 为约 23 次解析评分；free 为一次正向模拟 | 合并后的预测请求 | D03-002 |
| M04 走位矩阵 | standard 285 格/57 个 memo aim；passThrough 333 格/111 个 memo aim | 用户画落区/过点反解 | D03-001 |
| M05 Bank/Kick | 28 库序×3 横塞档：84 bank 子管线；kick 双目标最多 168 子管线；不是仿真次数 | 后台求解 cache miss | D03-002/001 |
| M06 推荐窗口 | 每正窗 `max(2,ceil(宽度°/0.01))+1` 次几何候选探测 | 杆末/盘面变化，MainActor | D04B-007 |
| M07 出题 | 分离最低速度扫描最多 401、局部细扫最多 5；答案最多 48；条件清洁邻域最多 34，不能盲乘 | 准备/续题/击球 | D03-002，D04C-002/003/004 |
| M08 当前 RMS 评分 | `ceil(目标弧长cm)×ceil(实际弧长cm)` 个 DP cell | 合法击球后的评分 | D04C-004 |
| M09 图谱 | 每批 8 轨、各 1～2 次模拟，最多 9 路径版本；每事件分段重新 filter 全样本 | 图谱参数变化 | D04A-003/004 |
| M10 终姿态 | 每新杆 `Σ max(1,ceil(240×该球终止秒))` 次积分 | 七练习播放前，MainActor | D04C-001 |
| M11 空间冻结 | `B×U` 次采样尝试，U 包含 240 Hz 网格及全球事件/区间端点 | 空间预测结果后处理 | D04C-006 |
| M12 预览音频 | 接触排序＋条件球群邻接/窗口帧扫描；未击球预览也准备 | freeze 后跨 MainActor | D04C-006 |

以下“样例”全部是带假设规模的算术。名义网格、可达上限和实际消耗严格分开；没有推断 iPad/iPhone 的时间、FPS、温升或加速百分比。

## M01 平面事件循环：枚举不等于求根

消费者包括每日/走位自由预览以及使用普通引擎的其他训练。当前 `SimulationModel.appDefault = .planarReference`（`EventDrivenEngine:24–68`）；空间练习另外显式传 `.spatialPractice`。每次 `findNextEvent` 遍历球对，之后才做进袋、接触、双方不平移和缓存判断（`:1176–1519`）。

定义 N 为枚举球数、M 为平移球数、L/A/P 为直库/圆库/袋数量：每轮球对枚举 `N(N−1)/2`，边界枚举约 `M(L+A+P)`；无接触重叠时，球对中有平移成员的数量为 `N(N−1)/2−(N−M)(N−M−1)/2`。因此 16 球一球动时枚举 120 对，但最多 15 对通过“不平移”筛选，缓存再减少实际求根。不能把 120 对都当四次方程求解。

总量取决于实际事件轮数，而非显示 FPS 或单纯模拟时长。初始最多 50 轮解重叠、事件/时间预算、静止/首次接触/interest early stop、正负缓存和每轮取消均存在（`:960–1007`）。记录和 resolve 另有成本。此项主要是必要正确性开销与增长系数；不建议恢复曾漏检的随意距离/方向剪枝。下一步按实际事件数、求根 miss/hit、moving balls 分布计数。

## M02 空间求解：以实际接受、拒绝和接触迭代建模

空间练习 worker 显式选择空间模型（`SpatialPracticeViewModel:390–421`），普通每日默认不进入这条成本链。`LocalPocketSimulation.run` 通常为一次试步执行整步和两个半步，共 3 次 integrate；检测到静止自治平衡可只算整步便结束（`TrajectoryRecorder:1239–1306`）。假设 100 个接受试步、20 个拒步，其中 10 次使用静止快捷，integrate 调用数为 `3×(100+20−10)+10=340`。这是算术样例，不是实际求解分布。

耦合控制还有自己的整步/半步比较，但单球快捷避免不必要的双层误差比较（`:621–713`）。接触力、阻转、压力与位置投影存在独立收敛迭代及临时数组。4096、100000 是错误/预算防护，不能将这些最大值相乘作为平均负载（`:1473–1508,1528–1580`）。应记录实际 trial、拒步、contact map、rotation iteration、活动接触数和分配量。

必要误差控制与残差早退应保留。风险是取消位于混合外循环（`EventDrivenEngine:451–477`），局部求解未收 token，作废后须等内层返回。BVH、平面接管、单球/静止快捷是有效反证。此项属于 PERF-D03-003，未发现无限循环或测得尾延迟。

## M03 普通 predict、走位 fast、free 三条入口

`PositionPlayShotSolver:65–115` 明确分流：freeAim 调一次 `simulateFree`；pocket 调 `predictForPositionSolve`。每日连续预览有单飞和一个 pending，live 启动间隔为 1/24 秒（`PositionPlayViewModel:468,2654–2707`）。这不是“持续每秒完成 24 次”：单次耗时、输入、取消和 idle 请求都影响实际次数。每日手动方向拖动进入临时 free 的条件已在 D04B 复核，因此不能套上 pocket 的失败搜索倍数。

普通 `predict` 的三级网格名义为 `49+13+13=75` 次 `runShot` 评分（`ShotPredictor:964–1050`），每次启用 stopAfterContact，通常只算到母目首碰；随后才做最终完整模拟及近库条件细化（`:211–252`）。这 75 次不能写成 75 次整杆模拟。

fast 当前 `useAnalyticPositionAim=true`，完整 24° 括号、0.001° 容差按黄金分割实数模型为 `2+ceil(log(24000)/log(1/0.618034))=23` 次解析评分（`:1975–2001,2086–2109`）。Float 的最后一轮边界未运行验证；源码旧“约15次”不作为数量证据。扇区全阻挡还会直接早退。

首个完整预测失败后，非近库分支最多追加 20 次真实候选；近库为 48 个 delta×双符号，共 96 个角度，先经 AnalyticAim/rollout 剪枝，只有幸存者进完整引擎，成功即停（`:1850–1962`）。两类搜索互斥。显式冻结 aimOffset 不再扩展搜索。

当 includePresentation=true，落选的实际模拟结果也能构播放对象/全球 120 Hz 折线（`:463–499,1769–1783`）。假设首候选加 7 个幸存者、每次 3 球各 5 模拟秒，名义约 `8×3×601=14,424` 次 stateAt；只是示例，不是 96 候选全跑。可研究把呈现晚物化，但不能直接置 false：该标志同时改变 searchEarlyStop，必须守住终态与判定语义。

## M04 走位反解矩阵：已有降维与失效后无取消

思路画落区/过点、打三规划后台调用 `PositionPlaySolver`。默认 standard 为 3 横塞×5 竖塞×19 速度＝285 格，memo aim 只算唯一横塞×速度＝57；passThrough 为 3×3×37＝333 格，memo aim＝111（`:20–102`）。这些是候选格，不是完整引擎次数；使用者可传不同 SearchParams。

零横塞先扫 95/111 格，成功可免侧塞；fallback 复用请求内 aim/cell cache，不应把零切片与全矩阵简单相加为全新计算（`:137–190,595–700`）。analyticOnly 未决格会在后续补算，不能一概说缓存全覆盖。每格解析 rollout 优先，覆盖不了才引擎；不进球时可重解 aim，最终代表解/受保护球接触确认再补全。局部细化、6 次可选 robustness 另计，后者默认关闭（`:291–337,414–475`）。

总 CPU 是这些实际阶段之和，concurrentPerform 只改变调度/墙钟。当前反解未读取合作取消令牌，页面代次只能挡旧提交；应优先验证作废后剩余格/终验/fallback。不能通过减少网格或精度替代取消。源码注释“数秒/微秒/<2%”都不是本轮实测。

## M05 Bank/Kick：显示上限晚于昂贵准备

正式翻袋与颗星解球 VM 在 solve cache miss 时后台求解、busy/drag/activity 门控；分别调用 pipeline 并传 **limit:nil**（`BankShotViewModel:1424–1463`；`DiamondSystemViewModel:1301–1346`）。相邻库不能相同或正对，1～3 库序数 `4+8+16=28`；外层默认横塞 `[0,-0.3,0.3]`，故初始 bank 最多 84 个子管线槽位。kick 每序分别计算 centered 与 contact 目标，最多 168 个（`ShotPredictor:1544–1619`）。几何 prepareAim 可提前拒绝，槽位不等于引擎次数。

单子管线粗扫 ±8°/0.4° 最多 41 个角度；至多 3 个谷底、每个 0.6°/0.02° 黄金分割实数模型约 10 次评分；解析可用时不进引擎，粗扫/精修各自最多 8 次歧义引擎；polished+coarse 去重后最多 6 次完整终验。单次子管线这一阶段引擎调用预算最多 `8+8+6=22`，但并非每次用满，也不包括外层最小塞/容错（`:1112–1259,1424–1537`）。单独 kick 调用还可进入 contact fallback；全枚举的 centered 分支显式关闭此自动 fallback，再独立跑 contact，不能再乘一次。

最小塞代表路线按 0.02 网格、两符号重解；请求内 `SpinTrialMemo` 按 seed/spin 合并正在运行和已失败结果，精修有最多 4 worker 限制（`BankKickDifficulty:749–882`）。分组 firstIndex/route.matches 可形成 `O(Rraw²×匹配成本)`；仍须按实际 catalog 大小计数。

reduce 后为**所有有效代表路线**构呈现、相机计划并做每解 6 次前向 robustness，最后 rank，再由页面取显示 12/16（`:528–701,883–901`）。假设 reduce 后 20 解，就有 120 次 robustness 正向验证，不能以只显示 12 解将其记为 72。容错进入 goodness 和最终排序，所以不能先按尚未测量的排序截 top12/16 再声称结果相同。可研究呈现/相机计划晚物化，或有可证明排名界限的剪枝；不能牺牲路线覆盖、最小塞与容错语义。`materializeBankKick:1085–1110` 只复用已完成 recorder，不推进物理；真正每个 robustness probe 则在 `bankKickValidation:1069–1082` 跑一轮完整 runShot。此观察归既有 D03-002 的呈现效率分析，不另增问题编号。

## M06 杆末推荐：窗命中仍做 0.01° 几何扫描

daily 自动推荐在盘面变化/杆末/编辑完成进入 MainActor 的 `dailyCandidates(forSelection:true)`，每合法目标调用 `pipeAttack`（`PositionPlayViewModel:2149–2192,2228–2246`）。它不是持续拖方向时的物理枚举。每袋正宽窗口采 `max(2,ceil(width/0.01))+1` 个角度，逐个 reachability/comfort，成本随障碍数增长（`DefenseAttackAssessment:73–145`）。假设 7 目标×6 袋、每个一条 1° 窗，得到 4,242 次几何 route probe；实际窗数/宽度未读取用户盘面，不能当典型值。

预计算只缓存窗，评分仍进行；全盘不变的 VM 候选缓存才可避免再扫。窗 miss 会分别用 .05/.025° 网格，宽差>.001 时追加 .005/.0025°（`:300–314`）。假设各档同为 20° 搜索域，仅网格样本为 1,202 或条件追加后 13,204；另有端点扩展、24 轮边界精修、孤立方向和展示点（`AngleSceneCalculator:1298–1348`），没有把几何探测称为完整物理。

automaticRecommendation/free/locked/manual gates 有效；confirmingBlocks=false 省末尾补充证明，但正窗无采样可达见证时仍可能进入最多 8,192 节点/深 40 的保守封闭搜索。每节点可取消，0.01° 内循环没有取消。优化应考虑盘面版本准备/缓存，保留窄窗及合法集，不能粗采样掩盖成本。

## M07 出题：候选、solve、完整仿真分别计数

分离题生成的最低速度范围是当前 `.5...4.5 m/s`，.01 粗扫最多 401 次 solve，首个可用速度前一格再 .0025 精扫最多 5 次（`SeparationQuestionGenerator:24–29,234–264`；`BTPhysicsConstants:216`）。未找到最低速度不会进入答案生成。答案最多尝试 48 个输入；随机拒绝采样的 4,096 上限只是正态随机数/范围判断，不是物理次数（`:76–96,267–297`）。

只有首个合格答案在 jaw/window 条件满足时进入一次 cleanAnswer，邻域最多速度 14＋高低 10＋左右 10＝34 个输入，进一步按合法区间/成功即停（`:184–225`）。**不是 401×5×48×34，也不是 48×34**。每实际 solve 再调用 M03 的普通 predict，75 次短评分与最终/近库候选另分；Task.checkCancellation 在 solve 前后，未传 token 到这次 predict，故不能视为内部实时取消。

TwoBall prepare 上界槽位是 128 layout×16 question×每题最多 5 reference＝10,240，但有 seen/axes/lookup 过滤、首可用题返回、逐层取消和 30 秒**实际墙钟预算检查**；当前已进入的模拟不能被 30 秒检查即时截断（`TwoBallQuestionPreparer:55–99`；`TwoBallBankStore:243–257`）。已保存方向的 reference materialize 直接一次 simulateFree；玩家未给方向时才先 Separation.solve 获取方向，再带第二球 simulateFree（`:120–246`）。materialize 的压缩为事件约束 RDP，不调用 ArcRMS；RDP 最坏二次点距离扫描，取消在压缩完成后的边界。

Accuracy 自由练习续 15 题在 MainActor 同步 prepare（`AccuracyPracticeViewModel:685–707`）。打点选择每 board 最多 128 随机尝试后查 33×33 方格槽位，圆盘外剔除；不开放两轴时为中心尝试＋最多 64 扫点＋18 二分＋reserve check（`AccuracyTipSelector:44–91`）。这些是杆形避让几何，非物理求解。仅假设正好 15 board 各走满方格时，槽位 `15×(128+1089)=18,255`；draw 接受器可能换更多 board，所以它**不是整轮上限**。这条 MainActor 边界归 D04C-002，冷题库归 D04C-003。

## M08 当前评分是弧长网格，不受旧 512 DTW 限制

`SeparationTrajectoryScore.evaluate:189–208` 使用当前 `arc1cm-rms...v3`，先将米换为厘米，再对完整轨迹按 1cm 弧长建 cell；旧 DTW 512 点逻辑不是此入口。令目标/实际长度为 Lt/La cm，P=ceil(Lt)、Q=ceil(La)：DP 是 P×Q 格，每格算三个平方距离；行初始化/起点另有 P+Q 次，合计 `3PQ+P+Q`（`:69–139`）。

假设两条均 5m，250,000 个 DP cell、751,000 次平方距离；两行 Double 有效载荷 `2×501×8=8,016 B`。两条均 10m则 1,000,000 cell，行载荷 16,016 B；**这只是行缓冲，不能称总内存**。路径数组、原折线和对象另计。双方长度翻倍，DP 四倍；空间为行 O(Q) 加路径 O(P+Q)，不是存满矩阵。

实际消费者是 SeparationShot/TwoBall复用评分及清洁答案筛选。犯规/未进指定袋先返回零分，不做采样；空轨迹 nil；采样逐 cell、DP 每外行取消。内部一行无取消，因此长 Q 放大一次响应粒度。后台运行有效，但不会消除 CPU 总量。分数是现行数值契约，不能擅自把路线截成 512 点或判定某模式评分必然无用。

## M09 图谱：8 轨×事件分段×重复全样本过滤

两图谱正式 VM 每批都对 8 个杆法并行计算，未完整显示切片时该轨才用 2,000 events/60 模拟秒重跑；故一批实际模拟数为 `8+retryTracks`，范围 8～16（`AtlasSpinTrackSelection:59–68`；两 VM worker）。60 是模拟观察窗，不是工作线程运行秒数。

每轨先生成 120 Hz 时刻并加入事件和 contactTime、排序采样；之后预制 beforeFirstCushion、4 个 contactPaths、4 个 cushionPaths。每条路径按全事件分段，每段重新 `samples.filter` 全部 U 样本，故过滤谓词次数是 `U×Σ非空路径分段数`，保守阶为 `O(9(E+1)U)`（`:71–120`）。样例 10 模拟秒、20 事件、额外 contactTime 1 个，则 U≤1,222；八轨保守遍历上界 `8×9×21×1222=1,847,664`，**不代表所有路径都能覆盖所有事件**，只是保守规模展示。

stop<=start 早退、时间 Set 去重、绘图简化和单飞合并已有；预制让库数切换无需重算，是产品取舍。可研究时间有序区间索引、共享分段/前缀，保留回头路径与事件边界。suspend 阻止旧提交和下一批，但一个在途八轨批次无合作取消，会继续到完成；不声称每次离屏叠加批次。

另有明确的条件同输入重复：`CushionEnglishAtlasGeometry:45–54` 在横塞可用弦半长<1e-6 时返回 8 个相同的 0，VM worker 仍逐轨调用同输入预测。正式控件/避让后能否保留恰好极限、以及实际出现频率尚未验证；可先验证同输入结果共享，保持8轨颜色/显隐合同，不增原问题总数。

## M10 新杆终姿态预积分：MainActor 的每杆成本

Defense、Bank、Kick、KBall、TwoBall、ThreeBall、Separation 七 VM 的 play 在新杆时，对 physicalKeys 每球创建一个暂态 SCNNode，并在开始 CueStroke 前以 240 Hz 积分到该球 capture 时间或整杆 duration，保存 finalPoses（例如 `DefensePracticeViewModel:551–590`，其他逐文件锚点见 JSON）。总积分数 `Σmax(1,ceil(240×end_i))`，stateAt 数再加每球初始一次。

假设 3 球都到 5 模拟秒：3,600 次积分、3,603 次 stateAt、3 个暂态 node。平面 stateAt 使用帧二分（`TrajectoryPlayback:390–425`），不是每次重新模拟物理。捕获球有更短终点；replay 跳过预积分，trajectory-only 不走该播放支。零角速度使 delta 返回单位四元数，省部分角轴计算；只要 dt>0，advance 仍做四元数归一化并写 node.simdOrientation，查帧/姿态写入没有跳过（`TrajectoryPlayback:34–50`）。

这是新杆播放前同步 CPU，不是每渲染帧，也不是已证明的泄漏。最终朝向用于持久/重放一致性，有必要语义；可验证合并到后台已有录制或纯值积分，但不能丢最终姿态或随意降积分精度。此项与 E01 每帧播放更新分开计数。

## M11 空间冻结：全球共享时轴造成乘法

空间 worker 已 `buildPolylines:false` 省掉普通折线，随后每个冻结成功的预测都进入 `Record.freeze`（`SpatialPracticeViewModel:390–455`）。U 为 240 Hz 时刻、所有球原 frames、所有 local interval 两端、exit、event 的去重并集：`U≤ceil(240D)+1+F+2I+X+E`，D≤45 模拟秒。每个活动球遍历同一 U，故尝试数 B×U（`SpatialPracticeRecord:196–260`）。

假设 16 球、10 模拟秒且没有额外独立事件时间，基础网格就有 `16×2401=38,416` 次采样尝试；别球事件也加入该球时间轴，真实 U 可更大。生成 Sample 的 rotation 数组、字典/路径等会分配。三点恒定压缩发生在采样之后，减少存储而不减少前述循环，不能据压缩结果反推 CPU 或峰值字节。

已有单 worker、pending、非 immediate 55ms 延迟、context/owner/generation 守卫，freeze 每球/每64采样检查 token；因此不能将 raw 拖动事件数全部乘 B×U。`hidesAssists`/minimal 只在后续 renderRoutes 拦绘图（`:708–728`），没有免除冻结。可研究预览所需数据与提交后完整记录准备的时机，但 preview 可直接复用提交，必须保存事件、旋转、相机和回放一致性。

## M12 空间预览音频：未播放也可能已准备

freeze 后，只要 recorder 存在且 token 当时有效，就 `await MainActor.run { ShotAudioScheduler.timeline(...) }`，返回后再准备 spatialSounds、合并排序（`SpatialPracticeViewModel:426–450`）。真正播放时才检查 soundEffectsEnabled（`:528–537`）。所以未提交、后来被新输入替换的预览确实做了未被播放的音频工作；能够复用为实际提交的 preview 则是提早准备，不能一概叫浪费，静音记录也可能服务以后回放。

当前 contact facts 路径做过滤/排序、liner择强；不能套 legacy 每事件找帧的成本。球群抑制仅在存在母球首碰、初始静止目标等条件成立时构邻接图：N 个初始静止非母球有 N(N−1)/2 距离判断，15 球为 105；component<3 早退。实际相邻边再合并记录帧，截止首碰＋20ms，不扫描整段播放时长（`ShotAudioScheduler:64–114,129–213`）。假设真实31边且窗口之前40组对齐帧，至多该假设下1,240次匹配帧迭代；不把105对全当邻边。spatialSounds另对局部静态接触排序/查 interval（`SpatialPracticeRecord:153–166`）。

token 在 actor 跳转前后检查，但 timeline 内没有 token，排队期间作废仍可能先做完该函数。可验证是否能延迟未提交音频、将纯值计算移出 MainActor；不能据源码宣称音频已经是主线程最大热点，也不能随意改变球群抑制/接触声选择。

## 计算优先级与剩余边界

1. **先数确定可识别的无效工作**：作废后的反解/图谱工作；落选结果的呈现；被替换预览的音频。保留缓存/结果代次，避免旧任务未结束便开启更多并行。
2. **再量同步暂停**：杆末推荐、七页终姿态、Accuracy 续题、空间 timeline 主 Actor。不要只量整个后台 solve。
3. **再看增长**：当前 RMS 的弧长乘积、图谱事件分段、Bank/Kick 完整 catalog、出题实际失败阶段。记录分支分布后才能定优化收益。
4. **必要正确性成本**：完整终验、进袋判定、误差控制、碰撞检测、最终朝向/事件一致性；已有解析替代、早停、剪枝和缓存应作为优化基线。

本轮未给所有 51 条原发现补精确数量；数据/IO/资源与UI周期由 E03/E01 负责。其他物理几何数值函数仍按原 D03 覆盖，不伪造每次实际接触数、缓存命中率、典型题目尝试数或设备系数。无用户数据读取，无大资产枚举。后续隔离验证可先为固定输入记录请求/阶段/候选/引擎/样本计数；真机 CPU/GPU、主线程等待和热态仍后置。并发计时须规避 PERF-D03-004 的共享label配对问题。

## 收尾与身份

- E02 新产物仅本报告与 E02-COUNTS.json；旧 D04C 报告/coverage 保持不变。
- JSON 所列 39 个源码文件 SHA 与冻结基线全部一致；tracked diff 为空。所有源码锚点为代码/控制流证据，不是运行证明。
- 12 模型算术样例的 36 个断言已单独复算；无 App 编译/测试/设备执行，无新增运行时间数据。交主控独立复核和 51 条台账映射。
