# D04C 其余功能页面性能静态审查

基线：c9a35029451b7648a63532272dfed29173fceeea。工作树：d04c。范围：18 个 Features 目录，112 文件，36437 行。

状态：过程快照，最终结论见 D04C.md。runtime_validated = 0。仅写报告，不修改生产或测试代码、不运行构建/设备/模拟器。

## 方法与边界

逐项核对真实消费者、线程、触发频率、增长因素、缓存与取消、离屏后台，以及已有保护。代码事实与运行时耗时分开；历史跨设备结果不能代替当前同场景比较。技能：cursor-project-adapter、ios-architecture；角色：iOS Architect。

## 过程记录

- 已核对 PLAN、CURRENT、报告模板和主仓 PENDING-HANDOFF。D04B-007 的推荐扫描为盘面变化路径；DrillSceneController 默认 2D；History 新旧读服务须按消费者区分。

## 文件审查记录

- `CuePhys/Features/DefensePractice/DefenseAttackAssessment.swift`：pipeAttack 六袋 0.01° 窗内扫描；命中预计算仍走 reachability/comfort；window miss 0.05/0.025 及差异细扫；search 8192 节点/depth40和逐节点取消。沿用 D04B-007；旧 physical tolerance route 仅历史 DTO。
- `CuePhys/Features/DefensePractice/DefenseBankModels.swift`：纯Codable DTO；历史pocketIndex字符串兼容有界映射；无任务或定时器。
- `CuePhys/Features/DefensePractice/DefenseEffect.swift`：评分先合法性/全遮挡早退，再预计算管道；无路线且tablehit重试精确，最终估算有标签。evaluate 是 DefenseShot 后台构造消费者。
- `CuePhys/Features/DefensePractice/DefensePracticeRecord.swift`：首答与latestShot分离，连续10题/512KB换段但seen IDs继承；编码LZFSE与历史回放保留策略；统计按段attempts。
- `CuePhys/Features/DefensePractice/DefensePracticeSettings.swift`：首题Task.detached且cancellation handler；scenePhase/onDisappear取消；本地配置小JSON恢复。
- `CuePhys/Features/DefensePractice/DefensePracticeView.swift`：BTTeachingTablePage 生命周期宿主；busy门控；DEBUG probe为条件快照；事件式提示；参考线路仅结果解锁后枚举。
- `CuePhys/Features/DefensePractice/DefensePracticeViewModel.swift`：MainActor；瞄准几何重建+300ms延迟草稿；strike detached；play同步各球240Hz终态姿态积分；单槽utility预取、owner/generation与teachingActive守卫；suspend取消任务/动作并保存。
- `CuePhys/Features/DefensePractice/DefenseQuestionPreparer.swift`：静态不可变题库cache；轨迹档案索引+按题解压、自由库整体解压；32候选上限及取消；参考解重模拟/评分在设置和单槽预取后台。
- `CuePhys/Features/SpatialPractice/SpatialPracticeArchive.swift`：小草稿同步，轨迹一次后台编码，writer/代际/settled handoff保护；begin主线程读取解码并验证上杆完整样本；cleanup后台枚举验证，unlink主线程。
- `CuePhys/Features/SpatialPractice/SpatialPracticeGeometry.swift`：双锁不可变几何/solver cache；首次独占模型提取外表面；有限域48次边界求精；接触分组按约束平方级，属D03空间求解依赖。
- `CuePhys/Features/SpatialPractice/SpatialPracticeRecord.swift`：freeze后台构造共享240Hz+事件时间Set，按球二分采样，64样本取消，常值压缩；validShot扫描全部样本；visibleRoute/reducedRoute为显示消费者。
- `CuePhys/Features/SpatialPractice/SpatialPracticeRecovery.swift`：离桌恢复在杆末，先合法早退；边界/圆交点候选与所有障碍合法性检验，球数<=16，非逐帧路径。
- `CuePhys/Features/SpatialPractice/SpatialPracticeView.swift`：固定3D BTTeachingTablePage、busy/input gates；所有TimelineView在DEBUG+开关中，动画probe按busy暂停；非生产常驻刷新。
- `CuePhys/Features/SpatialPractice/SpatialPracticeViewModel.swift`：55ms+单worker/pending最新请求；显式spatialPractice，token/generation/owner/board；冻轨迹后台但声音timeline MainActor；recommendTarget主线程沿D04B-007。输入300ms草稿，逐帧二分样本不重算物理；suspend取消+paused。
- `CuePhys/Features/SpatialQuiz/SpatialQuizBank.swift`：load无静态cache，但VM持有bank；detached读取SHA/gzip<=32MB+全题校验，inflate取消；draw整表筛选shuffle在session MainActor。
- `CuePhys/Features/SpatialQuiz/SpatialQuizRecord.swift`：冻结复用SpatialPracticeRecord后台；valid/archiveValid线性全样本；编码LZFSE1.45MB压缩限/解压32MB，首答事实与lastShot分离。
- `CuePhys/Features/SpatialQuiz/SpatialQuizSession.swift`：MainActor事务/配额；draft也commit整record；开始/next draw全候选；连续10题或512KB分段，seen延续；计算与提交状态分离。
- `CuePhys/Features/SpatialQuiz/SpatialQuizSettings.swift`：设置只更新draft、按manifest有限筛选，start调用session；无timer或物理计算。
- `CuePhys/Features/SpatialQuiz/SpatialQuizView.swift`：固定3D宿主busy门控与事件提示；Timing Timeline仅DEBUG开关；onAppear attach和ownerChanged，生产无poll。
- `CuePhys/Features/SpatialQuiz/SpatialQuizViewModel.swift`：题库detached加载/实际杆和示范detached空间求解；输入180ms保存，无瞄准物理预测；addSounds主线程；播放二分sample；owner/token/writes保护和suspendpaused。

### 阶段发现（待跨页收敛）

- Defense.play 在后台物理后同步240Hz终态朝向预积分，是杆前主线程峰值候选。
- SpatialPractice 存在预览输出完整freeze和声音整理；主线程声音timeline与route重建须独立测量，不能把后台物理耗时当主线程阻塞。
- SpatialPracticeArchive 的历史写入已后台化，但重入读取完整轨迹仍同步；小草稿不能等同每次写完整轨迹。
- SpatialQuiz 输入已180ms去抖，但session.updateDraft最终commit当前含latestShot的记录，序列化与校验交D05核对。


## 批次记录：复用练习与 Profile

- `BankPractice/BankPracticeViewModel.swift`：逐块比较Defense基类同构执行路径；MainActor终态240Hz姿态积分；detached求解/单槽预取/取消和owner守卫。
- `KickPractice/KickPracticeViewModel.swift`：逐块比较Bank同构执行路径与差异；240Hz终态积分，反库参考/参考线异步生成，owner/取消。
- `KBallPractice/KBallPracticeViewModel.swift`：逐块比较Kick执行路径，补读399–418；K球几何/路线状态，240Hz主线程终态姿态积分。
- `TwoBallPractice/TwoBallPracticeViewModel.swift`：逐块比较KBall全差异；三球播放/参考重建、记录提交/取消、240Hz终态姿态积分。
- `ThreeBallPractice/ThreeBallPracticeViewModel.swift`：逐块比较KBall全差异及补读40–65；四球播放/题库fingerprint/单槽预取及240Hz终态积分。
- `SeparationPractice/SeparationPracticeViewModel.swift`：逐块比较TwoBall全差异与510–535补读；接触求解后台、连续分段、主线程终态240Hz积分。
- `AccuracyPractice/AccuracyPracticeViewModel.swift`：完整读取889行；restore冷库、detached首题/击球与同步next续15题，freePractice追加questions/attempts。
- `AccuracyPractice/AccuracyTipSelector.swift`：完整92行；无加塞64粗搜18二分，有加塞128随机与最多33×33网格，调用线程由消费者决定。
- `BallExtraction/BallExtractionViewModel.swift`：完整495行；最多16球，标定小矩阵，图片强持有，完成编辑undo快照；手势更新不做图像识别。
- `DrillLibrary/DrillListViewModel.swift`：完整196行；过滤CombineLatest+300ms去抖，概览summary owner/visible/revision；旧make工具非当前列表全史入口。
- `History/StatisticsViewModel.swift`：完整469行；正式summary分支优先，旧loadSessions无调用，有限桶聚合；缓存/owner与revision。
- `History/HistoryCognitiveDetailLoader.swift`：完整16行；owner/id fetchLimit1，答题详情按单session取answers。
- `History/TrainingAnalyticsPageState.swift`：完整61行；request、owner、revision及memory缓存保护。
- `History/HistoryAccessController.swift`：完整20行；history入口权限/状态，无poll。
- `History/HistoryCognitiveDetailView.swift`：完整33行；单session详情loader，错误UI，无循环刷新。
- `History/TrainingReadPreview.swift`：完整91行；DEBUG预览合成内存数据，非生产。

Profile 27 文件由主控独立审查，逐项 SHA 已与本树匹配并合入 coverage；补充报告为主仓 `reports/D04C-PROFILE-SUPPLEMENT.md`。训练目标全历史聚合与头像源图处理收敛进正式发现；其余正式页面与 DEBUG 预览分开。

## 批次记录：其余控制器、题库及评分

- `BallExtractionViewModel.swift`：已完整读取495行；图片强持有、手动4点标定，<=16球，完成编辑才undo快照。
- `DrillListViewModel.swift`：已完整读取196行；300ms过滤去抖，TrainingReadService summary可见/owner/revision保护。
- `SnakePracticeController.swift`：完整336行；PositionPlay宿主，杆末事件评分，history最多10条小JSON；完成提示3秒Task可取消。
- `PocketToleranceViewModel.swift`：完整291行；拖动单串行worker+latest pending+generation，后台evaluate，主线程线节点重建；suspend清pending但在途计算未中断。
- `MultiBallPracticeController.swift`：完整827行；PositionPlay宿主，动作式有限球规划/评分，250ms checkpoint、busy/owner guards，连续局presentation与receipt保留增长。
- `MultiBallBank.swift`：完整131行；@MainActor冷类别整JSON解码/全验证，单分类cache，抽题常数随机及171候选母球位置。
- `CustomFormationSession.swift`：完整822行；转发宿主objectWillChange+300ms保存，编辑拖动全线重建/角弧48段，undo全快照；编辑禁止攻击推荐，练习复用PositionPlay。
- `CustomFormationLibrary.swift`：完整217行；同步repository事务与模板排序计算属性、有限球验证，无drawing数量上限；库读写归D05。
- `ThreeBallBank.swift`：完整83行；锁缓存全shard读取SHA+校验后台prepare；currentFingerprint只manifest；draw整表filter。
- `KBallBankStore.swift`：完整225行；每次load重建index+校验，实例内两shard LRU，gzip8MB限和取消。
- `BankQuestionPreparer.swift`：完整167行；不可变静态bank缓存；筛选抽题，solve有1500事件/60s；首题/预取后台。
- `KickQuestionPreparer.swift`：完整171行；不可变bank缓存；抽题还需一次物理重建库段，后台准备；判定事件扫描。
- `KBallQuestionPreparer.swift`：完整189行；随机逐layout读shard筛选，无全库一次预枚举解；保存仅一route，物理复用TwoBall。
- `ThreeBallQuestionPreparer.swift`：完整82行；后台bank抽题；solve先分离瞄准再多球模拟，1500事件60s+取消，有限几何评分。
- `ThreeBallQuestion.swift`：完整102行；有限身份DTO，物理SeparationShot封装，实际末局面comfort/direction有限计算。
- `TwoBallBankStore.swift`：完整318行；全局缓存index/board map，两shard LRU且可释放；32MB解压限、取消；格式校验和有限评分。
- `TwoBallQuestionPreparer.swift`：完整443行；128layout×16候选×最多5路线、30s软预算，后台prepare/预热，逐候选物理/RDP/评分；锁缓存profile；参考materialize重评分。
- `AccuracyPracticeRecord.swift`：完整204行；freePractice questions/attempts数组持续追加，无分段字段，currentAttempt线性检索/validAttempts多次filter。
- `SeparationQuestionGenerator.swift`：完整482行；后台准备；中杆0.01速度扫+0.0025细化、48候选、邻近输入校验；提取120Hz物理路径+事件；示范detached+取消。
- `SeparationTrajectoryScore.swift`：完整209行；实际arc1cm-rms按厘米采样双循环DP，外层取消、两行内存；犯规早退；旧512DTW非当前评分。

## 批次记录：记录、页面与媒体

- `BankPracticeRecord.swift`：以Defense已读记录为基线比较全部归一同构块与逐项差异，证据D04C-Bank-record-comparison.txt；首答/latest、分段与presentation继承、LZFSE记录验证；非每帧物理。
- `KickPracticeRecord.swift`：以Defense已读记录为基线比较全部归一同构块与逐项差异，证据D04C-Kick-record-comparison.txt；首答/latest、分段与presentation继承、LZFSE记录验证；非每帧物理。
- `KBallPracticeRecord.swift`：以Defense已读记录为基线比较全部归一同构块与逐项差异，证据D04C-KBall-record-comparison.txt；首答/latest、分段与presentation继承、LZFSE记录验证；非每帧物理。
- `TwoBallPracticeRecord.swift`：以Defense已读记录为基线比较全部归一同构块与逐项差异，证据D04C-TwoBall-record-comparison.txt；首答/latest、分段与presentation继承、LZFSE记录验证；非每帧物理。
- `ThreeBallPracticeRecord.swift`：以Defense已读记录为基线比较全部归一同构块与逐项差异，证据D04C-ThreeBall-record-comparison.txt；首答/latest、分段与presentation继承、LZFSE记录验证；非每帧物理。
- `SeparationPracticeRecord.swift`：以Defense已读记录为基线比较全部归一同构块与逐项差异，证据D04C-Separation-record-comparison.txt；首答/latest、分段与presentation继承、LZFSE记录验证；非每帧物理。
- `AccuracyPracticeView.swift`：以Bank已读页为基线比较全部归一同构块及差异，D04C-Accuracy-view-comparison.txt；BTTeachingTablePage生命周期/busy门控，动态侧栏计算，DEBUG探针；TwoBall预热/内存警告释放。
- `KickPracticeView.swift`：以Bank已读页为基线比较全部归一同构块及差异，D04C-Kick-view-comparison.txt；BTTeachingTablePage生命周期/busy门控，动态侧栏计算，DEBUG探针；TwoBall预热/内存警告释放。
- `KBallPracticeView.swift`：以Bank已读页为基线比较全部归一同构块及差异，D04C-KBall-view-comparison.txt；BTTeachingTablePage生命周期/busy门控，动态侧栏计算，DEBUG探针；TwoBall预热/内存警告释放。
- `TwoBallPracticeView.swift`：以Bank已读页为基线比较全部归一同构块及差异，D04C-TwoBall-view-comparison.txt；BTTeachingTablePage生命周期/busy门控，动态侧栏计算，DEBUG探针；TwoBall预热/内存警告释放。
- `ThreeBallPracticeView.swift`：以Bank已读页为基线比较全部归一同构块及差异，D04C-ThreeBall-view-comparison.txt；BTTeachingTablePage生命周期/busy门控，动态侧栏计算，DEBUG探针；TwoBall预热/内存警告释放。
- `SeparationPracticeView.swift`：以Bank已读页为基线比较全部归一同构块及差异，D04C-Separation-view-comparison.txt；BTTeachingTablePage生命周期/busy门控，动态侧栏计算，DEBUG探针；TwoBall预热/内存警告释放。
- `BankJudgement.swift`：完整65行；已解物理事件线性分类，袋角由录制playback查询，无重新求解。
- `BankPracticeView.swift`：完整194行；table宿主生命周期，busy锁定，通知事件式，DEBUG快照；没有自建周期刷新。
- `BankPracticeSettings.swift`：完整143行；后台首题+取消handler，onDisappear/非active取消，静态小设置JSON。
- `KickPracticeSettings.swift`：完整120行；后台首题+取消handler，离页/非active取消，有限表单。
- `KBallPracticeSettings.swift`：完整126行；后台首题+取消handler，离页/非active取消，有限表单。
- `SnakePracticeView.swift`：完整110行；FreePlay宿主，历史最多10项，设置静态、无轮询。
- `MultiBallPracticeView.swift`：完整162行；onAppear同步checkpoint latest探测后进入FreePlay，设置只显式start，无周期刷新。
- `PocketToleranceView.swift`：完整40行；BTTeachingTablePage宿主，有限指标/DEBUG状态快照。
- `CustomFormationPracticeView.swift`：完整450行；列表init+onAppear reload，FreePlay宿主离页finish/save；正式测量overlay非nil时30Hz投影，角弧反复49点生成；不是DEBUG。
- `BallExtractionView.swift`：补齐全执行路径、手势/图片/标定与后续导航；加载按钮disabled防重复，但unstructured Task无取消句柄，full UIImage；有限16球与小四点几何。
- `DrillListView.swift`：完整页面执行路径与全部布局，LazyVGrid、列表过滤去抖由VM，收藏线性contains；summary可见门控。
- `DrillDetailView.swift`：完整事件/布局/键盘路径；DrillSceneView默认2D，共用3D首杆fallback受3D且nil限制；加入计划显式事务，侧栏剂量resolver消费者。
- `DrillTutorialView.swift`：正式895行执行路径已审，末尾Preview仅fixture；64MiB cache、已访formation opacity隐藏且非lazy全section、同步image加载，Viewer一次全当前图集；视频isActive暂停与dismantle清理。
