# 封面重设计逐图清单 v1

核实日期：2026-12-07。配套需求真源为 [PLAN-v1.md](PLAN-v1.md)。本表构图均为制作提案；不是70张已生成或已通过验收。

**范围：70张独立资源 = 12张官方计划 + 46张 practice 命名资源 + 12张模板。** 练习首页46个公开入口的引用含一张计划图、一张模板图；另外两张3D路由图也纳入。旧文件路径、尺寸、SHA-256及完整共用路由见 [inventory-v1.json](inventory-v1.json)。

模板池按UUID映射，模板构图保持通用；模板11另承担进球容错角主题。8张球房海报共用图必须同步复验。

## B01（6张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPlanBeginner`<br>基本功 | 直线出杆近景；母球、目标球和杆轴关系清楚，沿用首轮基本功底图复核。 | 1448×1086 | plan_beginner |
| `coverPlanAccuracy`<br>准度Ⅰ·近中台 | 近中台两球与可见目标袋；突出易读的进球关系，与远台构图拉开距离。 | 1448×1086 | plan_accuracy |
| `coverPlanIntermediate`<br>准度Ⅱ·远台切角 | 保留远台纵深及目标袋关系；复用远台样张方向，先解决缩略图目标球过小。 | 1448×1086 | plan_intermediate |
| `coverPlanForce`<br>力度 | 一颗母球与较长的可用台面，斜向延伸至远库；借空间表达距离，不画虚构速度线。 | 1448×1086 | plan_force |
| `coverPlanCueball`<br>杆法Ⅰ·高低杆 | 用户认可的低杆击点侧近景；保留原生皮头、浅色先角、红点和杆球间隙。 | 1448×1086 | plan_cueball |
| `coverPlanEnglish`<br>杆法Ⅱ·加塞挤偏 | 母球与偏心打点的斜近景；杆轴、击点从原生模型确认，不由AI移动球杆表现偏心。 | 1448×1086 | plan_english |

## B02（6张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPlanAccuracy3`<br>准度Ⅲ·带塞 | 母球偏心击点与中远目标球同框；先核对当前课程可用球形，区别于杆法特写。 | 1448×1086 | plan_accuracy3 |
| `coverPlanSeparation`<br>分离角 | 沿用已扩展的双球斜俯近景；保证双球大小、接触关系与球号朝向。 | 1448×1086 | plan_separation |
| `coverPlanPositioning`<br>走位Ⅰ·短距到一库／两球走位共用 | 母球加两颗目标球，第一球与下一球的衔接可辨；取景包含一段库边，兼容两处含义。 | 1448×1086 | plan_positioning、twoBallPractice2D、twoBallPractice3D |
| `coverPlanPositioning2`<br>走位Ⅱ·多库与蛇彩 | 取课程真实蛇彩或多库摆法的局部全景；可见连续球序及足够库边，不新增虚构路线。 | 1448×1086 | plan_positioning2 |
| `coverPlanAdvanced`<br>特殊球 | 目标球靠库、另一球提供障碍的角袋局部；从本计划真实课程挑代表球形。 | 1448×1086 | plan_advanced |
| `coverPlanFullskill`<br>全能精选 | 来自真实连打/清台球形的多球纵深；大母球为前景、球群向后展开，避免无意义排队。 | 1448×1086 | plan_fullskill；球房海报 |

## B03（7张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPracticeAimingPrinciple`<br>瞄准原理 | 两球与目标袋的斜俯近景，清楚表达入射与目标方向的空间关系。 | 1448×1086 | aimingPrinciple |
| `coverPracticeAimingMethods`<br>瞄准方法 | 沿杆视角观察母球、目标球及袋口；与原理的斜俯视区别。 | 1448×1086 | aimingMethods；球房海报 |
| `coverPracticeSpinAndEnglish`<br>旋转与加塞 | 红点母球近景，杆尖可见；用原生球面标记和偏心关系表现主题。 | 1448×1086 | spinAndEnglish；球房海报 |
| `coverPracticeAimingCorrection`<br>瞄准修正 | 侧后方中景，保留母球击点、杆轴及较远目标球；不伪造修正量。 | 1448×1086 | aimingCorrection |
| `coverPracticeContactPoint`<br>瞄准点对照表 | 两球接近的斜俯特写，侧面接触位置和球面轮廓清晰。 | 1600×1200 | contactPointTable |
| `coverPracticeBallFeel`<br>浅谈凭感觉瞄准 | 舒展的第一人称沿杆观察，母球较小并保留看向目标袋的空间。 | 1448×1086 | ballFeel；球房海报 |
| `coverTemplate11`<br>进球容错角／自定义模板11 | 目标球与真实袋口、袋角同框；侧斜机位突出袋口有效空间，不能改袋口大小。 | 1448×1086 | pocketTolerance；自定义计划模板池 |

## B04（8张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPracticeAngleDynamic`<br>角度与瞄准 | 斜俯两球加目标袋，形成易读的切角布局；不叠任意角度标签。 | 1600×1200 | angleDynamic |
| `coverPracticeGeometricQuiz`<br>角度预测 | 更高俯视的双球简洁球形，与角度与瞄准的低斜构图区分。 | 1600×1200 | geometricQuiz |
| `coverPracticeSceneAiming2D`<br>角度练习 | 基于该练习实际球形的高斜视，保留两球和目标袋；照片统一3D材质，不改变功能默认视图。 | 1448×1086 | sceneAiming2D |
| `coverPracticeSceneAiming3D`<br>角度练习3D路由资源 | 同类已核对球形的低斜视，保持物体身份，和2D资源分别归档。 | 1448×1086 | sceneAiming3D |
| `coverPracticeAimPoint`<br>假想球练习 | 目标球与母球接近的局部球形；如必须表达假想球，仅由原生层生成，绝不让AI猜位置。 | 1448×1086 | aimPointTraining |
| `coverPracticeAimPoint2D`<br>瞄准点练习 | 沿瞄准方向的较高机位，突出目标球轮廓与袋口关系。 | 1448×1086 | aimPointScene2D |
| `coverPracticeAimPoint3D`<br>瞄准点练习3D路由资源 | 同类球形的低机位球面特写；区别于假想球练习，保证目标球与袋口关系。 | 1448×1086 | aimPointScene3D |
| `coverPracticeAccuracyExercise`<br>准度练习 | 母球、目标球与角袋形成清晰进球构图；杆尖入镜，主体比长台课程更靠近。 | 1600×1200 | accuracy2D、accuracy3D |

## B05（7张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPracticeSeparationAtlas`<br>分离角图谱 | 两球碰撞关系的较高斜俯近景；保留出射一侧空台面，区别于计划分离角特写。 | 1600×1200 | separationAngleAtlas |
| `coverPracticeCushionEnglish`<br>加塞吃库图谱 | 母球靠近库边的斜视，红点与库边反射关系清楚；不让AI编造反弹轨迹。 | 1448×1086 | cushionEnglishAtlas |
| `coverPracticeT01`<br>30° 法则 | 来自满足自然滚动条件的实际示例球形，中等厚度接近碰撞的斜视；不把封面当角度证明。 | 1600×1200 | theoryPage.t01 |
| `coverPracticeT02`<br>90° 法则 | 使用斯登示例球形，较高视角呈现两球碰撞位置；与T01通过机位和景别区分。 | 1448×1086 | theoryPage.t02 |
| `coverPracticeT03`<br>切线法则 | 两球连心关系的侧斜近景，在切线方向保留空台面；如出现参考线必须原生计算生成。 | 1600×1200 | theoryPage.t03 |
| `coverPracticeT04`<br>母球速度分级 | 单母球与长台纵深，库边作距离参照；避免用多颗白球冒充运动残影。 | 1448×1086 | theoryPage.t04 |
| `coverPracticeT09`<br>最少加塞原则 | 母球与接近中杆的小偏心击点特写；偏心值来自对应示例，不自行声称最优塞量。 | 1448×1086 | theoryPage.t09 |

## B06（9张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPracticeComposer`<br>分离角与走位 | 少量目标球的开放球形，中高斜视，留出母球自由走位空间。 | 1448×1086 | positionPlayComposer |
| `coverPracticeSolver`<br>走位求解 | 母球、当前目标与下一目标形成可分析的衔接；从已有求解示例取构图。 | 1448×1086 | positionPlaySolver |
| `coverPracticePlanThree`<br>打一走二想三 | 母球加三颗目标球，从实际三球规划示例取景，层次明确。 | 1448×1086 | planThree；球房海报 |
| `coverPracticeShotSim`<br>分离角练习／击球模拟共用 | 母球与目标球临近碰撞、旁侧有足够空台面，区别于静态图谱和计划特写。 | 1448×1086 | shotSimulation、separationPractice2D、separationPractice3D |
| `coverPracticeThreeBallPosition`<br>三球走位 | 母球加三颗目标球的可连续衔接球形；较高俯视展示选袋关系。 | 1600×1200 | threeBallPractice2D、threeBallPractice3D |
| `coverPracticeFreePlay`<br>多球走位／自由练习共用 | 真实残局多球分散布局，覆盖较大台面，避免与整齐蛇彩混淆。 | 1448×1086 | freePlay、multiBallPractice、multiBallPractice3D；球房海报 |
| `coverPracticeSnake`<br>蛇彩练习 | 采用已有蛇彩球形的连续排列，取斜向纵深构图，完整保留球距与数量。 | 1600×1200 | snakePractice |
| `coverPracticeCustomFormation`<br>自定义球形 | 从已有模板挑具有编辑意味的疏密布局；无手机、手指或虚构编辑UI。 | 1600×1200 | customFormationPractice |
| `coverPracticeBallExtraction`<br>拍照建球形 | 接近俯拍的完整球形，台边和袋口提供定位参照；封面不虚构相机设备。 | 1448×1086 | ballExtraction |

## B07（5张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPracticeBankShot`<br>翻袋 | 目标球、目标库和目标袋同时可见；从当前求解器有效一库示例取景。 | 1448×1086 | bankShot；球房海报 |
| `coverPracticeDiamond`<br>颗星解球 | 母球绕库空间与库边颗星清晰，保留障碍球和目标球；真实库边标记不得重绘错位。 | 1448×1086 | diamondSystem；球房海报 |
| `coverPracticeBankExercise`<br>翻袋练习 | 选与翻袋工具不同的已验证球形，较高机位表现目标球先吃库再进袋的任务空间。 | 1600×1200 | bankPractice2D |
| `coverPracticeKickExercise`<br>解球练习 | 障碍球挡住直达路线，库边与目标球同时可见；确认母球先吃库的真实路线。 | 1600×1200 | kickPractice2D |
| `coverPracticeDefenseExercise`<br>防守练习 | 真实防守示例中的距离、障碍或贴库关系；不用随机拥挤球堆冒充防守。 | 1600×1200 | defensePractice2D |

## B08（4张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPracticeMasseJump`<br>扎杆与跳球 | 原生陡杆姿态与母球、障碍、目标的全局关系；综合探索入口不拼贴两个虚构动作。 | 1600×1200 | masseJump |
| `coverPracticeMasseExercise`<br>扎杆练习 | 实际扎杆示例的陡杆与绕球空间；使用击球前静帧或经验证的真实回放时刻。 | 1600×1200 | massePractice |
| `coverPracticeJumpExercise`<br>跳球练习 | 实际跳球示例母球越障的侧视时刻；腾空高度与阴影来自原生回放，不能AI抬球。 | 1600×1200 | jumpPractice |
| `coverPracticeKBallExercise`<br>K球练习 | 母球、进袋目标与被K球形成清楚关系；来自满足进球兼碰球条件的真实题目。 | 1600×1200 | kBallPractice2D |

## B09（7张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverPracticeT05`<br>反向规划 | 由收尾球向前展开的三球残局，收尾球靠近画面焦点；取对应教学示例。 | 1448×1086 | theoryPage.t05 |
| `coverPracticeT06`<br>关键球原理 | 突出关键球与最后一球的衔接，其余球退为次要层次；核对实际示例身份。 | 1448×1086 | theoryPage.t06 |
| `coverPracticeT07`<br>球团管理 | 小球团与可用保险球同框，球之间不穿插；取教学中有明确处理意图的球形。 | 1600×1200 | theoryPage.t07 |
| `coverPracticeT08`<br>风险报酬决策矩阵 | 具有进攻与防守选择的残局中景；只表达情境，不用图像断言胜率。 | 1448×1086 | theoryPage.t08 |
| `coverPracticeT10`<br>安全球三维度模型 | 远距离母球、贴库目标与障碍球的真实防守示例；中高机位保证三类因素可读。 | 1448×1086 | theoryPage.t10 |
| `coverPracticeFlow`<br>清台5步决策流程 | 少量剩余球与明确收尾球的完整残局，表达全局观察；不画流程文字。 | 1448×1086 | theoryPage.flow |
| `coverPracticeQuickRef`<br>清台速查手册 | 极简双色目标球与母球、库边局部，以干净留白区别复杂残局。 | 1448×1086 | theoryPage.quickRef |

## B10（11张）

| 资源 / 主题 | 拟用原生场景与构图 | 当前资源尺寸 | 共用关系 |
|---|---|---|---|
| `coverTemplate01`<br>自定义模板01 | 母球与单目标球的正向中景，保持正方形缩略图核心完整。 | 1600×1200 | 自定义计划模板池 |
| `coverTemplate02`<br>自定义模板02 | 两球沿对角分布，角袋局部作为背景。 | 1448×1086 | 自定义计划模板池 |
| `coverTemplate03`<br>自定义模板03 | 母球红点近景，目标球退后，低斜机位。 | 1448×1086 | 自定义计划模板池 |
| `coverTemplate04`<br>自定义模板04 | 三颗目标球的三角形疏松布局，高斜机位。 | 1600×1200 | 自定义计划模板池 |
| `coverTemplate05`<br>自定义模板05 | 侧袋与一颗目标球的局部，保留真实袋角轮廓。 | 1600×1200 | 自定义计划模板池 |
| `coverTemplate06`<br>自定义模板06 | 球杆、母球、远目标构成纵深，主体居中兼容方裁。 | 1600×1200 | 自定义计划模板池 |
| `coverTemplate07`<br>自定义模板07 | 一颗深色球与母球的并列近景，依靠机位区别计划分离角。 | 1448×1086 | 自定义计划模板池 |
| `coverTemplate08`<br>自定义模板08 | 短库边附近的两球组合，库边形成稳定横向构图。 | 1600×1200 | 自定义计划模板池 |
| `coverTemplate09`<br>自定义模板09 | 三球递进的浅对角构图，不暗示未经验证的连续进球。 | 1448×1086 | 自定义计划模板池 |
| `coverTemplate10`<br>自定义模板10 | 中距离分散残局，少量球、清晰疏密。 | 1448×1086 | 自定义计划模板池 |
| `coverTemplate12`<br>自定义模板12 | 较宽台面上的母球与彩球组合，保留空台面和统一暗背景。 | 1448×1086 | 自定义计划模板池 |
