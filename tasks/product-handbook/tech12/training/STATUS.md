隔离包仅拷 HandbookSnakeAccessUITests.swift 到 CuePhysUITests 并重新生成工程，或将全文追加至已有 UI 测试源文件。依赖现有 Helpers/XCUIApplication+Extensions.swift。Debug 模拟器，v53 离线身份，内存库，未提交计划激活或交易。只完成语法检查，设备执行待验。附件约 18 张截图。六项独立 selector 在 selectors.txt。

## 训练与权益技术核对 · 2026-12-21

对应工作代 c51c3f5f0e5d0f20945c 的 guide.V04、inventory.testcase.t02、inventory.testcase.t08。范围见 [原测试表第19、25行](../../../test-plans/TP-P8-CuePhys-1.0.md)、[准入决定第3–9行](../../../../docs/handbook-decisions/snake-access.md)、[读者卡第153–169行](../../../../docs/handbook/cards/V04/guide.V04.md)。本次补证限定资源、纯函数和离线平面引擎。没有运行设备、访问账号、操作商店或改动 App。上方六项 UI 已交并行包，以该包实际执行回执为准。另附 HandbookSnakeChainTests.swift 是通过语法检查的备选测试，未进入该包，不能计入通过数。

### 初级蛇彩接打

在仓库根运行 `python3 -IB tasks/product-handbook/tech12/training/chain.py`。Apple Swift 6.4 arm64 macOS 解释执行退出 0。[verify.log](verify.log) 第 1–25 行是输入与源码身份，第 26 行是正直球、正确中袋、错误袋拒绝，第 27–56 行是球形二，第 57–81 行是球形一。41 次调用含两个对照、球形二三组各 5 杆及球形一 8×3 杆。

球形一八条路线各自从该杆 before 以录制方向、杆速和打点起杆。首杆停稳后全桌经过归一化再转回 XZ，与对应 after 还原到同一空间的在台球键及位置完全相等，未用 after 覆盖引擎输出。以第二杆真实结果转换后接第三杆。8/8 各找到一例 1→2→3 依次进指定袋。每杆只允许一次母球与指定球碰撞，首碰前不碰库，目标不碰库，母球只允许首碰后碰主库，拒绝袋角、串球、母球落袋、额外进球或未停稳。第七、第八杆虽同起点，分别实得母球三次、两次碰主库。下表按引擎袋号记录，默认打点为中心，单位 m/s。

|首杆样例|2号袋/速度|3号袋/速度|
|---|---|---|
|1|4 / 1.7|2 / 1.7|
|2|0 / 1.7|0 / 1.7|
|3|2 / 1.7|0 / 1.7|
|4|2 / 2.1|0 / 1.7|
|5|2 / 2.1|2 / 1.7|
|6|2 / 1.7|4 / 1.7|
|7|0 / 2.5，spinY = −0.2|0 / 1.7|
|8|4 / 1.7|5 / 1.7|

[inputs.json](inputs.json) 逐行依次存第二、第三杆的袋号、速度、spinX、spinY、方向 X、方向 Z。方向是离线搜索后固定的输入。未验证 UI 可逐位设置、杆身及架杆空间、真实球桌误差、容错宽度或适合作为教练建议。只证明在当前平面模型下各有实例。

球形二独立按五个 before 重放 5/5。另从第一次 before 连续打，实停点按页面坐标转换再传递，全程 5/5，五次转换后的母球停点与保存值在同一世界坐标比较距离均为零。对照组直接传未转换的世界坐标，第 4 杆偏差累积至 7.168084 mm，第 5 杆未满足严格验收。该对照未执行真实页面，不能据此报 App 缺陷。历史报告 [10 月 14 日第22、36行](../../../ui-reviews/UR-20261014-drill-sequence-camera.md) 的第 4 杆失败保留，次日 [生产控制器第34行](../../../SHOT-ANALYSIS-20261015.md) 记载含两种球形的全量播放完成。播放器完成与按预定袋进球分别举证。

[初搜](physics.log) 允许母球碰袋角，第 5、7 路出现 44、52 号库段。加严后 [中心球搜索](strict.log) 第 48–62 行保留第 7 路有限网格未命中及世界坐标直传失败，`chain.py --strict-search` 为预期非零退出的诊断复现。随后 [扩展纵向打点与坐标对照](handoff.log) 第 25–59 行补到第 7 路的两种起点，`chain.py --handoff` 退出 0。最终默认命令使用固定方向重验，无须重搜。早期输出去掉本机用户名和绝对项目根。

方法依据均位于 CuePhys/Core。Physics/EventDrivenEngine.swift 第 35–56、960–1102、1654–1673 行提供默认平面模型、事件推进和停稳校验，Physics/CueBallStrike.swift 第 120–129 行施杆，Physics/ShotPredictor.swift 第 987–994 行定义主库段。Scene/AngleSceneCalculator.swift 第 9–51 行规定 XZ 水平、Y 向上、米制，归一化 x、y 同向映射 X、Z。Scene/DrillSceneView.swift 第 438–456、478–486 行读取在台节点，Features 目录下 PositionPlay/ViewModels/PositionPlayViewModel.swift 第 1562–1572、4155–4164 行按实盘传递。PositionPlay/SequenceReplayResolver.swift 第 6–48 行规定用录制方向。隔离脚本提取生产几何、碰撞与平面推进主体，去掉 SCNNode 包装及空间分支，替换为 Float 向量存储。引擎预算 500 事件和 15 秒，highFidelityBounds 开启，未借用自旋续算、提前终止或旧位置补齐。独立驱动不包含 SceneKit 节点采样、真实设备或生产页面全链。

### T02 资源与编排

运行 `python3 -IB tasks/product-handbook/tech12/training/order.py` 退出 0。[order2.log](order2.log) 第 1–9 行可反查 c010、c012、c042、c081、c058、c069 的课件 SHA、球形标识和数量，第 10–71 行为 61 张 HEIC 的 ImageIO 立即解码。按内容剂量顺序核九形 52 杆及九张开局图，检查每张文件键、每个球形的首杆目标数。c058 的 f1、f2 对应两个不同 Snipaste 文件标识。初版将档案 initial 一律当作真实开局，在 c081 触发 AssertionError（[原部分输出](order.log)）。核 CuePhys/Core/PositionPlay/DrillTryoutBoardStore.swift 第 18–20、100–108 行后，明确断言 c081 的 initial 仅母球、首杆 before 有母球及 1–4 号。其余八形仍要求 initial 与 before 相同。未审图片语义或界面顺序。

运行 `python3 -IB tasks/product-handbook/tech12/training/dose.py` 退出 0。[dose.log](dose.log) 第 8–12 行实跑单课 16 组 160 球，走位Ⅱ第四阶段后三课依次 16 组 160、14 组 126、13 组 105。只将末课 decay 改为 false 的内存反例恢复 16 组 160。逐项核了顺序、球形 token、模式和每轮球数。原始计划 CuePhys/Resources/Plans/plan_positioning2.json 第 711、767、842 行，运行逻辑 CuePhys/Data/Services/TrainingDoseResolver.swift 第 74–97、230–322 行。使用原计划解码器和原训练量算法，单课只取 ID、收费与训练配置，未加载 UI 球形名、写入今日安排或保存历史。

### T08 准入与同项目额度

[dose.log](dose.log) 第 13–19 行实跑生产策略，输入为游客、已登录待判定、已判普通、Pro 四组布尔参数。四门免费课均可进入。两门收费课 c058、c069、走位Ⅱ和练习栏蛇彩专项依次为需登录、待判定、需 Pro、允许。依据 CuePhys/Data/Services/StoreKitService.swift 第 67–82 行、Features/AngleTraining/Views/AngleHomeView.swift 第 65–79、351 行。只把真实资源或路由的收费值送入策略，计划详情展示另按 Features/Training/Views/PlanDetailView.swift 第 333–355、404–425 行，锁态可预览第一阶段。单课试打另见 Features/DrillLibrary/Views/DrillDetailView.swift 第 207、249–258、286–299 行。

[历史切换报告](../../../ui-reviews/UR-20261028-training-view-merge.md) 第 9–25 行记录七项切换与准度末题跨视图，原多球轮长已过时，不能复用为当前轮长。当前 CuePhysUITests/TrainingViewMergeUITests.swift 第 94–145 行对同一准度题切换两次比较 used、attempts 等，不证明 13 项都走完跨页扣减。原 [13 项隔离检查](../../resolution/localqa/README.md) 保留。

### 仍未验收

[历史场景检查](../../../quality-diagnosis/FINAL-SC01-19-004.md) 第 30、36、38 行分别涉及计时、c012 收藏及试打。旧 [c042 游客试打](../../../quality-diagnosis/C042-TRYOUT-004-RESULT.md) 第 3–21 行有两形选择、自由出杆、重打重摆和返回保搜索的模拟器证据。[图集手势修复](../../../table-page-adaptation/TUTORIAL-GALLERY-20261116.md) 第 50–61 行另有手机和平板证据，均不能拼接成现行五课双身份连续旅程。仍缺具体身份的多课收藏回流、精讲图序、暂停与恢复位置、完成后历史只生成一次的同链对账。真实游客到登录、跨页面额度消费、购买与已开通页逐项权益、计划激活后的安排和实际轮长均未在这里核销。教练判断与真机实操另列。
