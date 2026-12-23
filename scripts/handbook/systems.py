"""I03: curated, source-bound calculation chains and verification boundaries."""
from pathlib import Path

PHYS = "CuePhys/Core/Physics/"
POS = "CuePhys/Core/PositionPlay/"
TRAIN = "CuePhys/Core/Training/"
ANGLE = "CuePhys/Features/AngleTraining/"
TEST = "CuePhysTests/"


def claim(key, value, source, conditions, exceptions=(), kind="实现"):
    return dict(key=key, value=value, sources=list(source), conditions=conditions,
                kind=kind, exceptions=list(exceptions))


def card(domain, title, aliases, body, claims, related=(), volume="V05"):
    return dict(id="systems." + domain, volume=volume, title=title, aliases=aliases,
                summary=claims[0]["value"], body=body,
                sources=sorted({s for c in claims for s in c["sources"]}),
                claims=claims, related=["systems." + r for r in related], state="待核")


def entries(root: Path):
    yield card("physics.model", "事件驱动物理：模型与终止", ["EventDrivenEngine", "ShotPrediction", "袋口判定", "物理引擎"],
        "从 ShotInput 的 simulationModel 进入 simulatePrediction，碰撞事件与停稳状态决定下游可用性。普通预测、搜索与判定共享平面参考模型；局部空间袋口与空间专项为明确分支。检查终止状态后才可将最终位置用于走位与记分。",
        [
            claim("physics.default", "appDefault 为 planarReference；空间袋口材料分支的台呢竖直恢复系数候选为 0.3。",
                  [PHYS+"EventDrivenEngine.swift#L25-L40", PHYS+"ShotPredictor.swift#L17-L34"], "普通预测默认输入", ["专项可明确选择 spatialPractice 或 localPockets；0.3 未据此证明真机校准。"]),
            claim("physics.termination", "预测上限默认 1000 事件、10 秒，空间局部步数上限默认 100000；取消返回 cancelled，局部异常返回 failed。",
                  [PHYS+"EventDrivenEngine.swift#L45-L74"], "simulatePrediction 默认参数", ["调用者可覆盖上限；不静默改用平面模型。"]),
            claim("physics.state", "最终盘面仅接受 settled，搜索已解析状态允许 settled 或 interestResolved。",
                  [PHYS+"ShotPredictor.swift#L90-L95"], "ShotPrediction 状态属性", ["interestResolved 不保证其余球已停止。"])
        ])
    yield card("physics.constants", "物理基础参数与坐标尺度", ["BallPhysics", "TablePhysics", "球径", "库边"],
        "参数从 BTPhysicsConstants 进入碰撞及桌面几何。查某个力学结论时应继续查具体碰撞和运动阶段消费点；常量声明不能单独证明所有分支的实际等效系数。",
        [
            claim("physics.ball", "球直径 0.05715 米，半径为直径一半，质量 0.170 千克，球间恢复系数 0.95。",
                  [PHYS+"BTPhysicsConstants.swift#L21-L36"], "BallPhysics 声明"),
            claim("physics.table", "内长 2.540 米，内宽 1.270 米，台高 0.80 米；台布摩擦 0.2、库边恢复 0.94、库边摩擦 0.2、重力 9.81。",
                  [PHYS+"BTPhysicsConstants.swift#L43-L53", PHYS+"BTPhysicsConstants.swift#L113-L134"], "TablePhysics 声明", ["实际球袋、局部材料与支撑状态有独立常量和模型。"]),
            claim("physics.pockets", "角袋直径 0.084 米，中袋直径 0.086 米，分别使用 0.105 米和 0.030 米圆角半径声明。",
                  [PHYS+"BTPhysicsConstants.swift#L60-L79"], "球桌袋口常量", ["圆角半径与捕获区域的完整几何须查看 TableGeometry。"])
        ], ["physics.model"])
    yield card("physics.input", "一杆输入、闭环预测与自由击球", ["PositionPlayShotSolver", "ShotInput", "自由瞄准", "回放"],
        "一杆首先由 BoardSnapshot 与 PlannedShot 恢复当前盘面；自由瞄准和指定袋口走不同入口。返回的预测包含轨迹与终止状态，展示相机计划随真实预测生成。",
        [
            claim("physics.freeaim", "自由模式把除母球外所有桌上球作为障碍实体传给 simulateFree，指定方向、速度、横纵塞；相机以首次接触为目标。",
                  [POS+"PositionPlayShotSolver.swift#L65-L88"], "shot.freeAim 有值", ["缺母球或取消返回 nil。"]),
            claim("physics.pocketaim", "指定袋口路径将目标球和其余障碍构造为 ShotInput；可提供有限坐标的 pocketAimOverride，调用 predictForPositionSolve 并请求展示。",
                  [POS+"PositionPlayShotSolver.swift#L91-L115"], "指定袋口模式", ["缺目标、非法袋口或非有限覆盖坐标返回 nil。"])
        ], ["physics.model"])
    yield card("position.search", "走位反解：粗扫、预算和约束", ["PositionPlaySolver", "走位求解", "落区", "经过点"],
        "SearchParams 声明横塞/竖塞均为接触点相对半径比例；力度是杆头速度（米每秒）。A 类要求停在区域内，B 类要求以足够速度经过点；查结果时必须核对实际停稳、进袋及吃库事件。",
        [
            claim("position.grid", "standard 横塞为 −0.3、0、0.3，竖塞为 −0.4、−0.2、0、0.2、0.4，速度 0.6 至 6.0，步长 0.3；passThrough 改竖塞 −0.3、0、0.3，速度步长 0.15。",
                  [POS+"PositionPlaySolver.swift#L20-L34", POS+"PositionPlaySolver.swift#L82-L102"], "两套静态默认参数", ["调用者可以提供其他参数。"]),
            claim("position.budget", "吃库或杆法预算为优先条件，预算内无解才返回超预算并标记；默认扰动分析关闭，开启时参考瞄准±0.5°、力度±8%、打点±0.05R。",
                  [POS+"PositionPlaySolver.swift#L35-L61"], "SearchParams 约定", ["允许诊断近失误由调用者配置；须核 UI 是否可展示。"]),
            claim("position.validity", "约束评估要求最终停稳盘面、可行、目标进袋且母球未进袋；落区还要求搜索状态已解出、母球末速低于 0.05 m/s 且终点有符号距离不大于零，不要求回到起点；经过点使用两项速度门槛较大者。",
                  [POS+"PositionPlaySolver.swift#L406", POS+"PositionPlaySolver.swift#L1201-L1203", POS+"PositionPlaySolver.swift#L1624-L1652"], "assess 对 restRegion 或 passThrough", ["继续走位评分可由调用者提供，有限值夹在 0 至 100。"])
        ], ["physics.model", "physics.input"])
    yield card("navigation.bankkick", "翻袋与颗星反射：种子和真实路线", ["BankKickSolvePipeline", "DiamondSystemCalculator", "BankShotCalculator", "颗星", "翻袋", "解球"],
        "种子库序用于搜索和重新求瞄准。翻袋的最终路线来自预测中的实测库序，难度消费实际库数与路线长度。反射入口与翻袋入口共用横塞网格，但分别搜索。",
        [
            claim("bankkick.grid", "翻袋最多 12 解，反射最多 16 解；默认横塞 0、−0.3、0.3，最小塞量搜索步长 0.02，纵塞为 0。",
                  [ANGLE+"BankKickDifficulty.swift#L528-L555"], "默认管线参数", ["limit 与 spinXValues 可由调用方覆盖；最小塞量是有限网格。"]),
            claim("bankkick.pipeline", "翻袋先对各横塞预测，最小塞候选复解，补全展示与难度后排序；取消返回空数组。",
                  [ANGLE+"BankKickDifficulty.swift#L558-L594"], "solveBank"),
            claim("bankkick.route", "BankRouteQuality 通过且能测得非空库序才装配翻袋解；难度使用实测库数、路径长度、切角及母目标距离，最终解分开保留 seedRails 和 measuredRoute。",
                  [ANGLE+"BankKickDifficulty.swift#L596-L619"], "bankSolution", ["可关闭容错测量。"]),
            claim("bankkick.kick", "反射以母球和目标球构造输入，逐横塞调用 predictKickAll，保留有效候选。",
                  [ANGLE+"BankKickDifficulty.swift#L620-L645", ANGLE+"DiamondSystemCalculator.swift#L20-L33"], "solveKick 默认入口", ["颗星几何种子与实际接触的对应须看测量结果。"])
        ], ["physics.model"])
    yield card("daily.recommendation", "每日进攻候选与舒适度", ["DailyShotRecommendation", "ShotComfortScore", "推荐", "舒适度"],
        "候选阶段先按袋口几何、假想球、障碍及库边过滤，再计算舒适度。几何排序后仍需物理预测，查 PositionPlayShotSolver 的每日直接推荐入口；舒适分是排序值。",
        [
            claim("daily.geometry", "每袋检查有限坐标和中袋区域，再试名义袋心、缩进袋口采样及袋角，必要时保留有效袋口瞄准回退；路径必须满足球心边界、碰撞间距与切角条件。",
                  [POS+"DailyShotRecommendation.swift#L40-L107"], "candidate 单袋", ["冻结贴库球有平行库边瞄准采样；几何估计不能保证进球。"]),
            claim("daily.rank", "只比较有限排名分，分数高者优先，平分优先旧目标袋，其后按目标键、袋号稳定排序。",
                  [POS+"DailyShotRecommendation.swift#L108-L118"], "best"),
            claim("daily.physical", "每日自动推荐先预测首选杆，只有观测到组合线路且不是自由击球才按其他目标重新检查；尽力寻找非组合路线，仍无合适路线则保留首选。",
                  [POS+"PositionPlayShotSolver.swift#L12-L61"], "solveDailyDirectRecommendation", ["距离不足、未进球、母球落袋不构成该推荐重选的拒绝条件。"]),
            claim("daily.comfort", "XZ 平面舒适度由距离、空间和切角组成，袋距取目标球到瞄准点的水平距离（米）；默认总分为三项最小值与几何均值各占一半，切角满分平台 min(15,9/袋距)，衰减尺度 min(20,20√(0.6/袋距))。",
                  [POS+"ShotComfortScore.swift#L3-L51"], "pocketDistanceAngle 默认 true", ["关闭时平台 15、衰减尺度 30，总分仅几何均值；非进球概率。"])
        ], ["physics.input", "position.search"])
    yield card("training.sampling", "几何题库：生成角、实际角与抽样", ["TrainingGridBank", "TrainingBankSampling", "题库", "角度分档"],
        "区分旧题库抽样与网格抽样入口。题目几何位置可由编码重建，实际答案需要生产瞄准模型重算。生成身份用于稳定定位和排除重复。",
        [
            claim("training.angle", "网格编码重建球位，而实际角来自 runtimeAim 与 cutAngle；generationAngle 独立保存，组合距离档取自组合表。",
                  [TRAIN+"TrainingGridBank.swift#L111-L128"], "grid-v3 board(reference:combination:)", ["资格字符串是来源分类，不能单独证明所有布局进球。"]),
            claim("training.draw", "网格从符合配置的剩余布局整数秩均匀抽样，默认 20 题；每次移除已抽秩，可选准入拒绝的上限为 256×非空候选池数。",
                  [TRAIN+"TrainingGridBank.swift#L151-L191"], "TrainingGridBank.draw", ["不足或准入超限显式抛错；不存在自动放宽选择。"]),
            claim("training.legacy", "另一路 TrainingQuestionBank.baseBatch 将 20 题平均分给已选角档，余数按顺序分配；按袋类型、切球侧、两距离档权重 8、4、1、1 选题。",
                  [TRAIN+"TrainingBankSampling.swift#L3-L33"], "旧 TrainingQuestionBank 批次方法", ["候选不足抛 coverage；不能把该分配策略套到网格抽样。"])
        ])
    yield card("training.spatial", "空间专项判分：跳球、扎杆与整杆犯规", ["SpatialQuizJudgement", "跳球", "扎杆", "判分"],
        "用结构化事件事实进行判定。先校验模拟完整性，再整杆检查犯规，再验证首次接触和具体技术证据。未确认结果保留独立状态。",
        [
            claim("spatial.version", "当前规则是 spatial-quiz-v4；题库准入版本与玩家规则一致；接触时间分组容差为 1e−6。",
                  [TRAIN+"SpatialQuizJudgement.swift#L43-L64"], "空间专项"),
            claim("spatial.facts", "未完成模拟、有 issues、非有限或非法事件、自接触、缺袋 ID 返回 unconfirmed。整杆母球入袋、母球或目标出界、障碍入袋或出界判失败。",
                  [TRAIN+"SpatialQuizJudgement.swift#L66-L100"], "evaluate"),
            claim("spatial.technique", "首次接触时间组的连通角色必须恰为母球与目标球；允许后续障碍接触。有专项 mode 时先碰库失败，跳球要求越过障碍，扎杆要求不越障且弦偏差超过容差。",
                  [TRAIN+"SpatialQuizJudgement.swift#L95-L134"], "明确 mode 的技术判定", ["旧障碍接触失败枚举仍为历史解码保留。"]),
            claim("spatial.completion", "首次接触后目标入袋、母球撞主库或目标球撞主库任一成立可完成；同时间组的完成事件需要因果证据，返回 unconfirmed。",
                  [TRAIN+"SpatialQuizJudgement.swift#L136-L153"], "已通过前置规则", ["无完成事件时判失败。"])
        ], ["physics.model"])
    yield card("render.fps", "首发帧率：偏好、请求和降级", ["RenderFrameRate", "requestedFPS", "DR-507", "120帧", "温控"],
        "偏好读取与实际请求分层，60 为默认，30 为可选。共享球桌在按需静置、热状态、低电量和显示上限的约束下请求刷新。",
        [
            claim("fps.preference", "30、60、120 原值保留，120 禁选且有效值为 60；只有合法选择才写回，旧无效持久值读取回退 60。",
                  ["CuePhys/Data/Services/UserPreferences.swift#L79-L88", "CuePhys/Data/Services/UserPreferences.swift#L213-L220", "CuePhys/Data/Services/UserPreferences.swift#L328"], "首发偏好"),
            claim("fps.request", "critical 上限 30，serious 或低电量上限 60，活动时取选档有效值，非活动时以 30 为目标，两者均受屏幕和策略上限约束，结果最低 1。",
                  ["CuePhys/Core/Scene/AngleSceneView.swift#L163-L166"], "requestedFPS"),
            claim("fps.idle", "事件驱动闲置暂停 displayLink，并通过 isPlaying 与 rendersContinuously 控制；严重温控后 30 秒内再次限至 60，120 禁选时跳过高刷节奏配置。",
                  ["CuePhys/Core/Scene/AngleSceneView.swift#L1428-L1455"], "共享球桌运行时", ["请求帧率与实际呈现率分别看待。"])
        ], volume="V11")
    yield card("verification.fps", "帧率实测记录及首发验收边界", ["首发帧率", "性能验收", "LAUNCH-60-20261219"],
        "历史原件可支持限定设备、构建及区段的数据；执行本轮 I03 只核原文与代码位置。",
        [
            claim("verify.fps.history", "旧构建手机固定两杆曾达 119.98 Hz，连续运行前 21 杆为 109.02 Hz，第 22 杆后 serious；手机与 iPad 的 60 档长局普通滚球段 59.99 Hz。",
                  ["tasks/performance-control/LAUNCH-60-20261219.md#L3-L9"], "报告记录的旧构建", ["不能推广到所有交互或新版功耗。"], "实测"),
            claim("verify.fps.release", "iPhone 17 Pro、iOS26.2 模拟器定向报告 9 通过、0 失败、0 跳过，覆盖偏好、策略、播放采样和禁选项 UI。",
                  ["tasks/performance-control/LAUNCH-60-20261219.md#L11-L15"], "2026-12-19 报告", ["此版真机、其他语言实图、全页回归未覆盖；本批未重跑。"], "原件")
        ], ["render.fps"], "V11")
    yield card("verification.algorithms", "算法验证入口：测试分域和未复验", ["PhysicsInvariantTests", "PositionPlaySolverTests", "BankKickSolverOptimizationTests", "SpatialQuizTests"],
        "查看对应 XCTest 源码中的用例、前提、断言和真实运行报告。这里记录已存在的入口，尚未运行任何 XCTest。",
        [
            claim("verify.physics", "物理不变量测试包含能量不增加、模拟期间不重叠与生产路径边界。",
                  [TEST+"PhysicsInvariantTests.swift#L31-L175"], "静态测试入口", ["没有本批运行成绩。"], "原件"),
            claim("verify.position", "走位测试覆盖落区、不可达退化、求精确定性、无横塞、预算偏好及超预算标记、经过点。",
                  [TEST+"PositionPlaySolverTests.swift#L122-L363"], "静态测试入口", ["没有本批运行成绩。"], "原件"),
            claim("verify.bankkick", "翻袋反射优化测试覆盖精确输入缓存、取消、延后展示与并行串行一致、未完成结果和母球落袋拒绝。",
                  [TEST+"BankKickSolverOptimizationTests.swift#L10-L128"], "静态测试入口", ["没有本批运行成绩。"], "原件"),
            claim("verify.spatial", "空间题测试覆盖整杆犯规、同时接触、证据缺失、跳球与扎杆参考，以及 v4 旧参考重分类。",
                  [TEST+"SpatialQuizTests.swift#L15-L86", TEST+"SpatialQuizTests.swift#L267-L317"], "静态测试入口", ["没有本批运行成绩。"], "原件")
        ], ["physics.model", "position.search", "navigation.bankkick", "training.spatial"], "V11")
    yield card("physics.strike", "击球初速与挤偏", ["CueBallStrike", "squirt", "杆头速度", "仰角"],
        "杆头输入的速度单位为米每秒，角度为弧度。打点相对球半径，横向正为左塞、纵向正为高杆。内部模型使用 z-up，输出转换至 SceneKit y-up。",
        [
            claim("strike.coordinates", "打点正交于杆轴；接触面分量旋转到世界上向，c=√max(0,1−spinX²−spinY²)。",
                  [PHYS+"CueBallStrike.swift#L23-L48"], "contactCoordinates"),
            claim("strike.squirt", "令 A=1−a²、m_r=球质量/杆头等效质量，挤偏角为 −throttle×atan2(2.5a√max(0,A),1+m_r+2.5A)；挤偏只旋转台面线速度。",
                  [PHYS+"CueBallStrike.swift#L101-L106", PHYS+"CueBallStrike.swift#L149-L169"], "模型公式"),
            claim("strike.spatial", "普通 executeStrike 不保留竖直冲量；空间击球要求有限非零水平瞄准方向、非负速度、仰角 0 至 π/2、打点平方和≤1，非零仰角保留竖直冲量。",
                  [PHYS+"CueBallStrike.swift#L111-L147"], "空间击球点冲量入口", ["单独的冲量不能预测跳球高度或有限杆头接触时间。"])
        ], ["physics.constants"])
    yield card("physics.playback", "轨迹回放：录制状态的取样", ["TrajectoryPlayback", "stateAt", "录制器", "回放"],
        "从预测的记录器查询给定球名和时刻。空间状态优先，普通轨迹按帧时刻查询；单帧、入袋及静止各有专门返回值。",
        [
            claim("playback.spatial", "空间状态可用时直接转换位置、速度及角速度，按录制器入袋状态判定状态。",
                  [PHYS+"TrajectoryPlayback.swift#L400-L407"], "stateAt"),
            claim("playback.planar", "无帧返回 nil；时间下限为 0；单帧和起点返回记录值，随后二分查找最后一个时间不晚于 t 的基础帧，入袋和静止均返回零速度。",
                  [PHYS+"TrajectoryPlayback.swift#L408-L455"], "普通帧取样", ["后续运动插值与袋口展示需继续查同文件。"])
        ], ["physics.input"])
    yield card("training.bank.judgement", "翻袋专项：目标球事件判分", ["BankJudgement", "翻袋练习", "库序判分"],
        "判定输入是实际预测、题目要求的袋口和库序。依次记录可能的失败，并提供真实接触库段和袋口供复盘。",
        [
            claim("bankquiz.valid", "必须有 settled 与 recorder，检查母球入袋；首次球球接触必须为母球与目标球，且母球此前未撞库。",
                  ["CuePhys/Features/BankPractice/BankJudgement.swift#L21-L39"], "BankJudgement.evaluate"),
            claim("bankquiz.route", "首次接触后、目标入袋前的球球再次接触判失败，目标球主库编号 0 至 5；袋角时刻不早于末次主库接触、目标球进指定袋且在该时刻回放位置距袋心严格小于 0.18 米时才可接受。",
                  ["CuePhys/Features/BankPractice/BankJudgement.swift#L40-L59"], "翻袋专项完整轨迹", ["缺少回放状态亦视为不合法袋角。"]),
            claim("bankquiz.score", "主库段数不符先报段数错误，段数相同才核顺序。指定袋另判，返回已收集的失败项和实测信息。",
                  ["CuePhys/Features/BankPractice/BankJudgement.swift#L60-L64"], "结果")
        ], ["navigation.bankkick", "physics.playback"])
    yield card("training.separation.score", "分离轨迹专项：距离度量与历史兼容", ["SeparationTrajectoryScore", "分离角练习", "RMS", "轨迹评分"],
        "轨迹使用 XZ 厘米坐标，沿原始整条折线路径采样。评分保存算法版本、距离、样本数与零分原因，旧记录保留其原指标。",
        [
            claim("separation.metric", "新算法 arc1cm-rms-p2-t20-potgate-v3，采用 1 厘米弧长取样 RMS 距离；旧版保留 0.7×DTW+0.3×Fréchet。有效分为 100×2^(−距离厘米/20)。",
                  ["CuePhys/Features/SeparationPractice/SeparationTrajectoryScore.swift#L70-L150"], "当前和历史记录", ["有效距离 20 厘米对应 50 分。"]),
            claim("separation.gate", "母球落袋或目标未进袋直接返回零分、样本数为零并保存原因；无轨迹且未触发零分条件返回 nil；其余从米转换厘米并抽取原始折线。",
                  ["CuePhys/Features/SeparationPractice/SeparationTrajectoryScore.swift#L189-L208"], "evaluate"),
            claim("separation.decode", "按算法版本读取 RMS 或旧 DTW/Fréchet 字段，拒绝非有限或负距离及负样本数。",
                  ["CuePhys/Features/SeparationPractice/SeparationTrajectoryScore.swift#L166-L186"], "历史记录解码")
        ], ["physics.playback"])
