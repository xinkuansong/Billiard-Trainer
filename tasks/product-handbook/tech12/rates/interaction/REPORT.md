# 训练交互与导航 · 本地补证

以 [上轮未验条件](../../focus/RESULT.md) 为界。只核本机存量资料。另在 V54ScheduleUITests.swift 文件末尾追加一条隔离 UI 测试，运行结果由主控另记。以下历史结果均未重跑。

## 证据怎样读

[方法表](methods.tsv) 收录 14 份 tests.log 的 56 条通过行，逐份重算 SHA-256，和各自同目录 evidence-sha256.json 一致。每一行给出真实方法、日志及行号。不是 56 个新测试，也不代表整包通过。[输入对照](snapshots.tsv) 用各次 snapshot-manifest.json 对照这次工作区已有的 243 个相关 Swift 文件记录。same 限单个文件，changed 时现行方法只解释当前实现。另有 [tests.log 检索](index.tsv) 和 [其他日志检索](other.tsv) 辅助定位中断、撤销、重试与失败反例，含同一运行的重复日志，未计入 56 行。下文简称均可从方法表回到项目相对路径。

## R01 · 从训练打开精讲

[导航旧表](../../focus/navigation/REPORT.md) 未覆盖训练入口。新查到 output/i18n-20261213/wave3/remote-c/evidence/tests.log 第 541、811、1098 行的 testGuideEnglish、testGuideSimplified、testGuideTraditional。简中第 590 行点计时，第 600 行点 training.tutorial.open，第 800 行点 training.tutorial.close，第 806–809 行再次查询训练计时按钮。英文 530–541、繁中 1087–1098 行也有关闭和返回。属于旧快照，不能由旧脚本运行推断新脚本已过。

同级 wave3/review-c 下 lesson-{guide,full,next}-{en,zh-Hans,zh-Hant} 的 9 张 PNG 均与 screens.json 的 sha256 一致。9 棵同名 -tree.txt 仍在，均有训练专属关闭入口。简中 guide 第 355–358、411–417 行显示定杆停点和第四杆 8 号球左下角袋，full、next 第 481 行分别为图集 5 / 8 与 6 / 8，英、繁控件树也分别为这两页。第四杆与图集序号不可等同。证据足以补训练入口及该两页切换，未证明八页逐图内容、完整训练或当前同包。

新增 CuePhysUITests/V54ScheduleUITests/testRatesTutorialReturnsToScoredPausedSet，使用内存、固定课、模拟权益和离线身份。训练页先暂停，在定杆停点第 1/7 杆填 2/15，关数字键盘，核 2/105。点训练精讲核对标题与技术原理正文，关闭后核当前组、计时按钮、首组两项数和动作合计，留 rates-guide-before、article、return 三对图树。百分比显示单独验证。DrillRecordView.swift 104–123、144–161 行是实际工作区接线。这条未覆盖笔记删除、同名计划、逐组完成或持久化。

## T04 · 五类不同的交互

1. **手势中断**。camera-v74/b3-merged-native-r1 第 367 行核相机从可见姿态恢复，第 982 行 testV74InterruptedReturnTiming 为界面方法。DailyAdaptivePanelUITests.swift 2580–2636 行的现行保护条件含场景避球选点、横扫、点球后拖动、连续点两次第三人称及检查中断时正在过渡、瞄准和业务状态。b0-retry-r1 第 1651 行原失败见 index.tsv，不能把不同版本拼成同一通过。旧时长不作为当前共享切镜指标。
2. **长按观察与短按**。1395 remote-v03 第 1591 行 testDailyPocketPreviewHoldAndRestore，当前 SnakePracticeUITests.swift 1022–1055 行区分正常 3.5 秒、提前松开 0.15 秒、台呢定点、第一人称、临时俯视禁用。这是每日夹具，不能证明推广后每页持触。测试文件已变。
3. **拖瞄末笔和迟到的物理解**。performance-wave1-20261209/integrated-r2-evidence 第 173–187 行共八项，分别是方向交付与清除、命中转无命中、完整轨迹不交替、极简线保留末笔、换球离开、慢求解持续交付、取消、模式改变。当前 PositionPlayFreeAimTests.swift 3388–3417、3433–3446 行以两次 0.2° 微调检查线几何、特写终点及晚到交付，另以 90° 旋转检查首碰为空和假想球隐藏。历史方法名可核，整文件有变化。另查 output/aim-assist-v80/w2-compact-r7/tests.log 2316–2328 行，取消、离开与松手不击球分开。上述为模拟输入和状态验证，未证明真机触控全过程或掉帧。
4. **回放、撤销、重试**。cloth-orbit-1221/r1 第 64 行的 CameraSurfaceTests.swift 3386–3444 与当前文件摘要相同。分别开启和关闭推荐，击球前定点 A、滚动中 B、回放前 C，回放从 A 起，结束回 C，重打回 A。CameraRig 等依赖变化，不能覆盖现版本全路径。next-shot-screens-20261115/r4 第 33 行另有第一人称回放被打断的控制器证据。palette-state-1221/r1 第 9039 行的蛇彩实际入口为失败重试。另查 output/camera-v83/w14/replay.log 967 与 entry.log 1987 行，分别覆盖合法进球回放及失败重打恢复观察。不能合成一次连续操作。
5. **跨页与切视图**。wave14/remote-za 第 129、163 行针对控件布局跨页和模式误写，4600 行分离角分别进入 3D 与临界 2D，不是同局互切。training-merge-completion-20261028/remote-ios17-r1 第 818 行准度测题目、输入、场景和额度。bank-kick-manual-20261103/r3-diagnostic 第 145–151 行覆盖翻袋和颗星自由与求解回放，不能替代解球和防守正式训练。replay-lifecycle-final-r12c 第 206、228、250、272 行另核翻袋、防守、K 球、解球的首答保存重试及下题不兼容。不同用途、不同宿主分别保留。

## T08 与 V04 · 额度、单课与计划

[路由表](routes.tsv) 从当前 TrainingProject.swift 4–9、33–83 行逐项读取页面枚举，按 TablePreferencePage.swift 对照原值，再按 AngleUsageLimiter.swift 18–56 行分支还原两页的实例和 namespace。13 项映射到 13 个不同的命名空间，同一项目两列命中同一实例。扎杆和跳球两列分别同名，不能当成 2D 与 3D 两个独立入口。普通每日 12 类各 5 题，多球 1 局，常规轮长 15 题或 5 局。共享预测 20 题另计。TrainingQuotaLedger.swift 29–51 行以命名空间构造本地账本；仅由该路径不能证明游客转登录、换号或跨机时的实际扣次。

[此前额度核查](../../focus/quota/REPORT.md) 的 12 月 3 日 r2 证据继续有效。补充 output/local-test-runs/734b099a84204f44ae9f4d43243893b4/evidence/w3-unit01/tests.log 92、121 行三球与两球旧方法。当前 ThreeBallPracticeTests.swift 388–409 验两个模式可恢复和重复提交只计一次，TwoBallPracticeTests.swift 511 起显式构造 15 题临界夹具。防守保存失败恢复见上文。不能据此补成两球、三球、防守各自从零到第五题的普通身份界面验收。

1395 的 remote-v03 日志 485、644、844、1003 行覆盖单课和收藏，725、1084 行分别是走位Ⅱ普通锁定和模拟 Pro 激活确认后取消。冻结脚本 output/product-handbook/tech12/history/delta/CuePhysUITests/V29W2aHistoryDetailUITests.swift 107–134 行明确分支。专项蛇彩另见第 2241 行。1411 的 remote-plus 第 4713 行才补计划激活返回；1412 的 remote-edge 第 3840、4252 行补 c042 两身份。初级蛇彩按 [组序表](../../focus/dosage.tsv) 的 16 组与课件理解，提前结束不能证明打完 160 球。练习栏专项回放、定杆精讲和计划激活均不能替代实桌教练对蛇彩留位与动作可行性的评估。

## 仍待补证

按工作区当前版本完整串起持触、拖瞄、切镜、回放、离开重入，核真机帧时间和偏好隔离。R01 仍缺笔记最后一条删除后退出及同名计划路由。T08 按真实身份衔接及各项目完整轮次另验。旧失败不改判，未重跑门禁、未接服务、未签收全书。
