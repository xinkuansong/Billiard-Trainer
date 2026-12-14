2026-12-12 RR1后续切片拒收：[W17](../implementation/DAILY-3D-WAVE17-20261212.md)库边guard外提actual主体−2.35%未达门；生产不变，无追加App验证。

2026-12-12 RR1切片已保留：[第十六批固定几何准备](../implementation/DAILY-3D-WAVE16-20261212.md)同次姿态搜索的profile上界复用，本机−6.21%／−8.10%，seq955两新测试2/0/0且原件已核，资源收尾。真机／整段纠正收益未测；W13/W15拒收保持。

2026-12-12 RR1后续切片收尾：[第十五批初查去重](../implementation/DAILY-3D-WAVE15-20261212.md)拒收；结果位一致，但完整纠正仅−0.67%／−0.33%未达门。生产未改、原夹具失败保留、资源收尾；后续聚焦不同姿态共同的几何准备，当前无新候选收益结论。

2026-12-11 RR1独立切片收尾：[第十三批同次避障投影准备](../implementation/DAILY-3D-WAVE13-20261211.md)两版均拒收；等价通过，主体分别−14.53%/−7.93%，但控制p95未过固定5%门。生产/测试已恢复、资源收尾，不再r3，不作为保留收益。

12-11持续输入执行结果：[第十一批](../implementation/DAILY-3D-WAVE11-20261211.md)，RR5原序组bounds排除保留（局部CPU−55.03%，严格等价/像素通过）；RR1同参距离复用未达门槛拒收。seq949两新方法一次2/0/0，资源已收尾；真机收益未测。

# P1 渲染与交互实施卡（来源草稿 v1.4）

2026-12-11 RR2实施结果：[第十批](../implementation/DAILY-3D-WAVE10-20261211.md)保留单次equirect行/列三角量复用；Mac局部−41.13%，当前App新增两项2/0/0，真实整图/SH/纹理逐位一致。资源收尾，旧证据不重跑；仅冷CPU切片，不代表RR2或iPad整体验收。

2026-12-11实施修订：[第四至六批结果](../implementation/DAILY-3D-WAVES4-6-RESULT-20261211.md)。R3首次协调、RR5裁剪缓冲及RR3球影CPU记账切片保留，9方法分轮通过。R4在真实App窗口根于window=nil处早退，未进入拟优化子树；E01-09的V×祖先高度成本仅为子树可达时的条件模型，不能认定当前生产入口实际发生。候选已撤回，原窗口测量行为留独立功能问题，不修改下文历史规划或改判收益。

本文件是[总方案 v1.0](PLAN-v1.0.md)的分域实施卡；总排期与共同验收以总方案为准。日期：2026-12-09。状态：主控已审阅收录，仅方案、未实施；不构成生产改造授权。排期前置：主控统一跨域边界及验收基线；继续沿用当前模型。本轮只读源码及最新审计报告，只新增本文件和 P1-ANCHORS.json，未改生产／测试代码，未构建、运行 App、操作设备或真实数据。

依据：现行 issue-collection-restructure 技能全文、efficiency/REPORT.md、FINDINGS.md、E01 11 模型。冻结源码 c9a35029451b7648a63532272dfed29173fceeea；本轮关键生产锚点重新阅读，并逐字节对照冻结 git blob 与当前主树。行号、函数及完整 SHA-256 见 P1-ANCHORS.json；下列锚点编号均指该文件，未读叶文件不冒充已核。

## 需求回显与不变项

1. 先形成按机制拆分、可单会话完成并验收的方案；生产代码、测试代码和设备本轮都不动。计算量／效率先行，真实效果后验。
2. 现有功能与效果全部保持。不能通过降低帧率、分辨率、MSAA、物理／射线／打点采样精度、光照品质、题目／评分能力来换取“优化”。
3. 保持全部人称、机位、镜头轨迹、构图、速度、拖动和触边触感。保持球杆可摆空间、假想球真实首碰、临时俯视透明外围、球房、辅助图形及权限。
4. TP15 现行 243–253：同上下文最近完整参考固定正常亮度；v81.2 瞄准线档只取当前输入方向，晚到物理结果不覆盖方向；参考整组替换禁用隐式动画。当前执行仍严格匹配完整意图，无解／失败／换上下文按合同清理。不得沿用旧注释中的“计算时变淡”。
5. TP16 257–265：临时俯视抠桌透明外围透原3D房间；正式2D／3D共用状态但临时俯视不是正式模式。TP17 271 起保留标准母球构图、观察与恢复语义。不通过黑色矩形或改变取景掩盖渲染差异。
6. 现有 single-flight/latest pending、相等保护、缓存预算、离屏 gate、热状态策略原样保留。性能计数目标不是 App 提升倍率；截图／运行结果本轮一律待验。

## 批次表与依赖图

四个确定机制批次已经能控制在单会话实现及定向验收范围；“确定”指减少哪项工作已定位，不代表已经证明效果或获得实施授权。冷渲染、GPU、跨输入相机缓存等必须先做条件研究，不强行塞进实施批。

| 批次 | 机制与范围 | 量级与单会话边界 | 依赖 | 完成标准 |
|---|---|---|---|---|
| R1 | R1a同意图微调；R1b同材质uniform（各自验收/回退） | R1a中：2个VM及身份对照；R1b小：2个材质写入口；可顺序完成，不捆绑通过 | R1a依赖TP15；R1b独立 | R1a恢复/失败重试正确且重复submit为0；R1b新材质正确且重复setValue为0 |
| R2 | 自动杆高灰区按完整几何key缓存 | 中；BTSpinPad、CueStrikeAccess键、scene发布键；不动碰撞算法 | 独立；和R1若改BTSpinPad应串行合并 | 相同key只算一组48列；任一依赖改变立即重算且首帧无旧mask |
| R3 | 当前P01首个临时俯视去一次重复协调 | 小；AngleSceneView + AngleTrainingScene；不新增dirty-tree系统 | 独立；与R1材质生命周期验收交叉 | K次有效更新/A次新激活由K+A次协调变K，首帧全部节点／属性相同 |
| R4 | 浮窗同次测量单遍传播祖先可见性 | 小；BTFloatingIndicator及纯UIKit层级对照 | 独立 | 同样report时刻／回调值，祖先检查由N×H缩至N+root祖先链；不减displayLink频率 |

依赖图：

共同现行合同与后续测试基线 → R1、R2、R3、R4
R1材质复制/重装对照 ↔ R3克隆材质对照（验收依赖，无算法先后）
R1/R2同文件写入如发生 → 主控串行整合
RR1–RR5研究结论 → 单独修订方案版本 → 才能进入后续实施批

每批后续均须：构建相关App／测试target；执行本批意义明确的纯计算或组件一致性用例；再按页面矩阵作同设备同场景截图／录屏与工作计数对照；最后真机帧时间／CPU／GPU／内存／温升。现在不运行这些步骤。不要为了“零diff”盲跑全量写盘测试；未以“测试后零diff”作为本方案通过条件。既有断言不删改；若将来需修改，须另附原断言和失败机理。

## 已核消费者矩阵

“直接”指本轮读到了该调用；“条件”指该页面进入了特定状态才产生本项工作，不代表所有页面每帧发生。

| 实际页面／宿主 | 直接入口锚点 | 条件及本方案影响 |
|---|---|---|
| 每日清台及FreePlay共享宿主 | U01–U03 | daily首入显式async反射；其他FreePlay是reference配置。AngleSceneView直接消费材质；showSpinPad且非只读/有access才算灰区；临时俯视active才R3 |
| 走位求解（SiluTrainerView） | I07/I08 + U04/S07 | 非breakRunner才走adjustCurrentSolution；break runner保持原路。共享教学台有自己的打点编辑许可 |
| 打一走二想三（PlanThreeView） | I09/I10 + U04/S07 | 同上；当前约束还可能来自recommendedRegion/potOnly，去重key不能只看spin |
| 批量编排台 BatchAuthoringView | U11/U12 | showSpinPad才编辑；closeup在sequenceBusy／computing／showSpinPad门控后消费；material来自AngleSceneView。此处未证明临时俯视入口，R3不据宿主引用就声称可达 |
| 独立角度 SceneAimingView | U05/U06 | reference setup+直接AngleSceneView；相机／临时俯视仍按页面现有权限，R1材质受益，RR2冷miss才成本 |
| 独立瞄准点 AimPointSceneTrainingView | U07/U08 | setup明确P01，输入受canAim/阶段等门控；R3只在已有临时俯视active |
| DrillSceneView训练演示宿主 | U09/U10、D06/D07 | liveReference/P01，isPlaying输入帧调度；离页pause不等于驻球timer停止，retained条件须RR4验证 |
| 训练首页 CTA | F04/F02 | reader由!isTrainingMinimized挂载；即使CTA内容因loading/资格为空，仍不能仅看Pill视觉推断reader不存在；includesTabBar=true |
| MainTab最小化训练浮窗 | F03/F02 | isTrainingMinimized才挂载，includesTabBar=true；跨Tab由同一共享测量受益 |
| ActiveTraining休息浮窗 | F05/F02 | 休息chip显示且无键盘/编辑等条件；默认includesTabBar=false，没有30Hz link但layout报告仍用相同测量 |

BTTeachingTablePage的其他练习页面已有调用索引，但本次未逐个重读所有叶页状态。因此共享核心会覆盖它们，叶页“实际状态已验收”保持待验，不编造每页P01/SpinPad可达性。后续执行仅复核本批影响的TP条款与页面权限，不重跑不相关全表。

## R1 同值工作去重（R1a/R1b独立子批）

覆盖 E01-01、E01-04；PERF-D01-001 / D04B-001 同链，PERF-D02-004。关键源码 I01–I16、M01–M05。

R1a与R1b各自可在一个会话实施并验收；R1a需读取两VM的提交、恢复、失效及现有scheduler，R1b只涉及材质两个写入口及复制/重装消费者。两者无算法依赖，主控可连续安排，但必须独立验收、独立回退，不因另一子批通过而放行。R1a不得顺带更改完整反解；R1b不得扩为全场景dirty系统。

R1a（输入）具体改法：

- 在Silu/PlanThree当前解微调入口建立一个“最后已提交的完整调整意图”记录，在状态写入及scheduler.submit前比较。只消除相同上下文、已有进行中或成功完整结果的重复意图。不要只比较公开spinX/spinY/velocity，更不要拦截所有无参adjustCurrentSolution：resumeTeachingActivity会无参重算被中断的微调。
- key必须包括VM会话/solveGeneration、currentIndex及catalog.id、surfaceY、完整BoardSnapshot在桌球键/归一化位置、完整PlannedShot（targetKey/pocket/velocity/spinX/spinY/freeAim/pocketAim及selectionContext全部字段）、完整currentConstraint与评分参数输入、catalog的beyondCushionBudget/beyondSpinBudget/isBankFallback。浮点不量化；key仅比较，不改变实际求解输入/遍历顺序。无法廉价完整比较时先仅在同一次明确的UI重复样本内去重，不用不完整key冒险。
- 在generation变化、换解/重置/换板、暂停、恢复、失败/无完整预测、作废草稿时清记录；失败相同参数仍允许重试。过期结果不得更新“最后成功”身份；last-submitted状态与last-valid状态分开，最多各1条轻量key，不缓存新预测副本。已有single-flight/latest pending/15Hz保持；正向微调与完整反解不合并。
- 保持BTHoldRepeatButton全部定时、首次step、轻/rigid触感和松手/离页停止语义。直接停止触边timer会改变现有效果，排除出本批。新guard在重工作之前，但不吞掉反向移动、有效参数变化、失败重试或恢复。
R1b（材质）具体改法：

- 材质采用每个SCNMaterial附带最后实际提交的selectedClothAlbedo值/写入版本，统一由applyBall初始绿色写入和applyClothBounce写入入口维护。相等不构造NSValue、不setValue。新material或copy无有效标记则写；applyBall重新安装shader并写绿色后更新/重置标记。保留当前shader兼容性检查与球树遍历，先不承诺零遍历。不得用scene级“颜色未变”直接return，后来新球/替换材质仍需正确反弹光。

缓存及空间：每VM最多2个当前意图key，O(当前球形+约束输入)；无历史LRU、无预测/recorder新增强持有。每live material最多1个色值及小版本标记，生命周期随material；不建立全局强引用字典。key失效不能依赖仅UI颜色或仅currentIndex。

一致性案例：同上下文连续相同184次输入；第185次反向；只改velocity、spin两轴单独/同时；同索引换catalog；同数值换板／约束；A在途→B→A；失败后重试；离页再恢复；选解后草稿清除；breakRunner不走此入口。材质测同色120次、新球、材质copy、贴纸替换、reference重装绿色后恢复非绿台呢、主题切换及P01复制。

手势边界：去重不得让TP15要求的整段手势/最后计算动作门控提前解除；若已完成key复用改变现有busy/击球资格，先只去重仍在途/待发的相同意图，将跨完成复用降为条件研究，不顺带重写手势合同。

计数目标：在上述门控等价成立、已有相同完整意图时重复样本新增submit=0；首次唯一意图最多1次submit，原scheduler启动数另计。触感/Timer次数不要求下降。U=120/K=16且无材质重建时，球uniform从1920对写入到首次至多16、后119次0；contains/遍历暂不承诺下降。

验收与拒绝：状态/轨迹/首碰/草稿/执行资格与原实现一致，TP15亮度不变。若无法覆盖所有key依赖，或恢复/失败重试被误吞，保留原路径并缩小去重范围；不以“数量少”通过。后续指标为submit次数、同色setValue/分配、UI主线程活动区间及帧时间；本轮无阈值百分比承诺。

## R2 自动杆高灰区缓存

覆盖 E01-03 / PERF-D01-004；关键S01–S07、U03/U11、I08/I10。

具体改法：将非fixed分支48列的世界/打点域minimum数组提为可复用结果。每次Path请求用当前完整key同步取结果，miss立即计算原48列及原constrained，hit只按当前pad尺寸投影画同样矩形。cache holder只存一个当前key及48个minimum，不在body发布新Observable状态或引起自激刷新。不要单靠onChange异步更新后继续画旧mask一帧；首帧/换key必须同步得到对应结果。固定角度已有812圆内查询缓存保留，不把它重新算进每次Path。

完整key：cue xyz、原始aim xyz、surfaceY、按当前语义有序的全部obstacle xyz、fixedElevation的nil/值、每个profile(start/end/radius)，miscue/crown/tip/elevation/rail/ball-clearance/table几何算法常量版本、columns=48及计算算法版本。非finite值旁路缓存走原判定。不得按小数位压缩输入。现有geometryKey仅fixed时包含profile；如果自动分支新增缓存，要同时确保scene.refreshCueAccess能发布profile变更，不能只在View里补key却继续读旧snapshot。

主控独立复核补充：上述profile发布是准入检查，不授权顺带修正旧可观察行为。先保存当前正常profile更新的值/原图，再用只改profile的反例核是否已有旧mask；若确认现有发布漏更新，单列行为问题并修订方案后处理，不把灰区边界修正计为性能收益。纯缓存先限于已证明输入/发布完整的状态；不能一边改善旧边界、一边仅用候选自己的截图宣称与原版等价。

失效与空间：每个pad只留当前一条；任一完整key字段变化替换；离页释放；不跨scene共享可变node。O(B+S+48) key/数值，profile允许不可变CoW但不复制mesh/node；fixedBlockedCells仍≤812。pad视觉尺寸/scale仅重新投影，不导致物理边界重算，因为缓存的是打点域数据。

结果/计数：同一key连续100次Path，自动constrained由4800列调用降为48列调用；真正换key仍48列，不删22二分、不删17角度探测、不减profile精度。fixed分支保持812次/失效。逐列minimum及最终Path矩形坐标与原值一致；无障碍、近库、球阻挡、极限打点、fixed/auto来回、换球杆profile、增删球、aim改变、缩放pad、只读、defersStrikeAccessUntilSubmission均对照。nudge/reset/automaticPoint本批保持原逻辑。

拒绝：缓存命中旧profile、灰区首帧滞后、触感或边界值变化即回退到原constrained。后续指标分别计Path次数、miss、availability/clears、B×S访问、主线程峰段及存活key数；不把静止命中收益推广到方向持续变化场景。几何实施前必须读geometry-spatial-reasoning并用数值对照，不脑算缩减边界。

## R3 临时俯视第一次只协调一次

覆盖 E01-05 / PERF-D02-003；O01–O03、U02/U04/U06/U08/U10。

当前新激活makeTemporaryTopDownRenderScene内部已同步；updateMergedOverlay随后再次同步。建议把“建立空壳metadata”和“填充/协调”分离为内部API，让merged host建壳/相机后只在现有统一位置做一次完整协调，再attach overlay。保留现有makeTemporaryTopDownRenderScene默认“立即填充”语义给旧snapshot与其它消费者/测试；不能直接让所有调用拿空场景。

不引入跨帧dirty cache，不跳过后续presentation镜像；camera stage更新、透明背景、插入层次、labels、geometry identity隔离、共享/隔离材料合同、源key强保留防地址复用全部保留。首个frame的所有镜像属性来自同一次最新presentation同步，不能显示半棵树。

缓存/空间：沿用当前copies与resident scene；新增至多一个构建状态，不新缓存N份节点。activation变化按原逻辑重建；remove overlay按原生命周期释放。K更新/A激活原K+A协调→K；仅首次多余A次减少，不承诺持续每帧少遍历。

对照：首次激活、重复按住、窗口方向/尺寸变化、同步节点新增/移除、球动画presentation、父级hidden/opacity、灯光、换geometry、material隔离开关、diagramTableArc、编辑返回与纯观察返回。逐属性/投影/alpha一致，加真实首帧截图和录屏待验。既有SpatialPractice/Cloth相关clone用例可复用但须核当前P01入口；旧TwoView flag测试的snapshot断言不能替代当前分支。

拒绝：首帧空桌/漏节点、相机位置/透明外围改变、共享geometry引入并发风险即退回原构造。后续分别计协调次数/节点访问、first-overlay CPU区段、额外pass像素与GPU；不强制删除第二SCNView，不改AA/FPS。

## R4 浮窗测量单遍传播祖先状态

覆盖 E01-09 / PERF-D06-001；F01–F05。

只改visibleNavigationBottom的同次递归：入口确认root及其祖先可见；沿subviews递归传递已知ancestorVisible，每node检查本身window/isHidden/alpha，再计算同样的navBar bounds/maxY。用累积max替换每层map临时数组。对独立trackedTab的isVisible保留原祖先检查；findTab缓存和onMeasure字段相等保护不动。

不降低15–30/preferred30、不改变main.async/布局/safeArea报告时机，不把“只在SwiftUI变化时才测”列确定优化。树在同一main同步遍历期间用同样语义；不可缓存到下次tick。空间仅O(depth)递归栈与标量，额外跨tick缓存=0，无新的window强持有。

同树同report，旧navBar/safe/tab/keyboard值逐项一致；覆盖root/祖先hidden、alpha=0.01边界、无window、多导航栏、tab变更/延迟恢复、键盘、push/pop交互、旋转和移窗。假设600 report、N200、平均祖先8：旧约960000祖先条件；新nav递归约120000本地条件加600次root祖先检查。Tab自己的检查另计，不混成总AppCPU。

验收：现有report次数与输出顺序不变、定位无一帧偏移；如层级并非同root或可见语义无法证明则调用原函数。后续计visibility检查、数组分配、idle主线程，不借机清除observer或增加刷新线程。

## 条件研究卡（不按确定实现排期）

### RR1 P01避挡/构图精确复用

路由 E01-02 / PERF-D01-002。锚点C01–C06。先计同一输入内重复evaluate／射线；候选是单次pinch同步作用域内复用完全相同(state,shot,layout,clear-world-version)结果，或overview同layout/height/scale精确镜头结果。保留18/16轮、4/2采样点、360方向/8角、96/48过渡采样；full成功与fallback互斥，不乘每帧。

跨输入cache目前没有已证明完整的SceneKit可见性revision：必须覆盖table identity/geometry/material opacity/hidden/层级/变换及模型/房间/相机layout等影响。若无法冻结同次clear读取世界，连局部memo也不采用。只有纯值key不含实时mesh可见性不能缓存。研究阶段最多1个事件局部map，最多该事件实际evaluate数量，事件结束即释放；overview最多1条，不累计历史机位。

通过条件：当前P01回放输入逐pose/eye/yaw/pitch/FOV/lift/transition时间一致、近库和球杆抬高/天花板/观察态/反向动作一致；射线重复计数下降但首次唯一query仍执行。否则保留原路径。后续镜头响应延迟/帧时间；不换解析代理、减二分、改机位或减少记录采样。需另起单会话等价试验方案后转实施。

### RR2 冷反射与特写准备

路由E01-06/07、D02-002/005，关联D06-004不重复算父子成本。锚点P01–P08、U01/U03/U05/U07/U09/U11。

先分别验证同步非daily冷probe、daily已有async、closeupFelt整scene的cache miss及实际首帧依赖；温热hit不计冷成本。候选顺序：同完整key的重复prepareBake合并 → 不改变首帧的提前准备 → 证明线程安全后才研究后台纯CPU/不可变副本步骤。不能直接把所有页切async并短暂显示neutral/reflection错色；不能删除warmQueue.sync drain让旧worker复活或进入后台Metal。

完整probe key沿用Inputs全部字段，另把模型/灯光/资产算法版本和实际device身份纳入新增共享准备契约；ball/camera仍不应无故加入静态probe key。swatch key保持orientation/aspect量化/closeup中心半高/heightPoints/scale/recipe/cloth/room，并在资源或shader版本变化失效。现有probe容量RoomStyle.allCases.count、prefilter每probe一次/device LUT一次、swatch8项24MiB保留；单飞候选必须先规定最大并行1和有界待办/弱订阅回收，不能先写无界key任务表。具体待办上限与溢出保持现有行为的策略属研究产物，未确定前不实施。

等价：不同room/cloth/table/profile、换主题快速返回、cold/warm、cancel/后台/内存警告、旧结果迟到，正确最终texel/SH/shader资源及首可见画面相同。384²/4X特写及512×256 probe、预滤/LUT采样全部不变。若合并完全相同key，目标同批冷miss只1份prepare/bake；首次真实冷key仍有11184896/4194304候选工作，不能承诺消失。后续分段main阻塞、first correct frame/controls ready、cache/峰值和取消尾时延。超预算、闪错色、后台工作、取消后旧填充均拒绝。

### RR3 GPU能力/阶段解耦

路由E01-08 / D02-001，锚点G01–G05。先输出每material真实profile、capacity、capability、C1/H9/LTC状态/源SHA及fallback原因；safeSupport一个字段不够。候选仅为不改变既有算式与纹理数值的阶段独立安装或精确兼容路径。现在不能批准float16替代、少灯、少cell、少AA、降低分辨率或FPS；它们会改变数值/视觉。

C1 key=device.registryID/emitterSHA/radiance/assetSHA/算法身份，H9/LTC继续精确源契约。任何新解耦阶段须证明完全相同资源/ABI、contact容量、lamp mask顺序与fallback，不能删SHA guard。缓存沿用弱索引/scene持有，新增pipeline cache若需要须先列device+source+functionConstants key及有界数量，不先无限全排列。

通过：静态源变换/资源数值一致，视角边界、near/far影区、移动球、不同球容量/自定义球、所有room/cloth同画面；新路径不适用时保留旧reference。工作目标针对实际命中分支（例如少一次重复准备或球mask访问），不以P×AA×64×16估算收益。后续才收GPU pass并集、fragment/overdraw/带宽、真实present帧间隔。任一阴影/高光/稳定性变化拒绝，不以“肉眼差不多”默认通过。

### RR4 周期任务与诊断容器

路由E01-10/11 / D06-006 / D01-003，并收容D01-001触边排程的“不改”决定。锚点D01–D07/I01。

驻球watcher：先证明对象离屏仍retained及timer实际工作。只有确认后研究visible && active双门，暂停时不clear库存，恢复前立即reconcile；保留FIFO/clone/撤销/回放快照与淡出。key是scene/page身份+生命周期epoch，无历史缓存；最多原1timer。目标确实隐藏保留区间0tick、恢复一次即时对账，前台原0.1s不改；若覆盖页本来要求继续演示则不能用一刀切visibility停机。

录制：4096输入滚动/8192pose有界，真实成本尚未测。不直接把容器放#if DEBUG或降低采样；Release可复现/恢复契约必须先明确。可先计数/测真实retained bytes，若存在深copy才研究共享不可变块，保证导出的recording字段、次序和回放pose全同。内存上界维持既有限额，不扩大。没有高成本证据就保留，无需凑改动。

触边：原184理想回调并带rigid触感，停止timer会变手感；R1只减重算。除非另有明确产品决定，不研究“减少触感次数”的性能方案。诊断新增计数应Debug/测试专用，不常驻打印、分配大数组或引入新的周期任务。后续指标退出后任务/timer/scene活数、稳态内存、后台恢复；不是仅看deinit就认全部释放。

### RR5 辅助节点与编辑测量条件去向

2026-12-11实施细化：[第十一批W11B](../implementation/DAILY-3D-WAVE11-20261211.md)仅在共享`TableAssistSurface`不可变三角形上增加连续32个原序bounds的保守分组；先拒绝全组不相交，再执行原单三角guard和裁剪。每个surface持有有界组数组、随原scene释放；非有限bounds回原扫描，不改三角顺序、裁剪算式、线型、材质或几何输入。只有实际surface/每日轨迹的严格几何、RGBA和一次计时达到本批门槛才保留；全桌polygon及首次构建代价独立报告。这不是第七批已撤回的跨ribbon缓冲共享。

关联PERF-D04A-002、PERF-D04C-005。主控已补实际定位，见[RR5-NODE-SUPPLEMENT.md](RR5-NODE-SUPPLEMENT.md)及同目录P0-ANCHORS.json。当前正式附件位于主树planning；本草案收录后与附件同目录。本作者本轮只重读附件，未再次阅读这些叶实现，因此具体生产SHA/行号沿用主控证据，不冒充本域独立复核。

RR5a单页线节点：AimPointSceneTrainingView 456–518/604–606；按进球线、辅助线、用户线、垂足、接触点语义复用；不能仅比较方向而漏球杆/近区/特写/revision。保留构建器、裁剪、虚线精度和答案权限。

RR5b自定义球形：CustomFormationSession 717–805/484–501、CustomFormationPracticeView 407–450、FreePlayView 1049。可研究FormationLine.id节点、当前测量数值/文本与世界弧缓存；测量缓存只留当前三点/工具及原48段弧，删除对象同时清缓存，节点随当前真实线条而非历史累计。已有vertex/measurement handle复用不重复计收益。

必须保持完整undo/redo次数及历史内容，有限undo会改变功能，明确排除。30Hz投影时机保持，直到完整camera presentation/viewport revision被证明；不能以SwiftUI状态未变推断镜头未变。源树内容生产与R3副树同步不同，独立条件子批，不顺带改完整编辑器。

一致性与工作计数按主控附件的0/10/100线、100/1000操作规模例及移动/纯转镜头/撤销/重做/取消/保存重入执行：未变线重建为0，变化线几何/颜色/裁剪/命中及标签位置不变；未证明复用线程安全或投影失效完整则保留原路径。以上尚无实施或运行通过结论。

## 全部模型与原发现去向

- E01-01 → PERF-D01-001 / PERF-D04B-001 → R1；触边停timer不实施，RR4保留触感约束
- E01-02 → PERF-D01-002 → RR1相机等价复用研究
- E01-03 → PERF-D01-004 → R2灰区缓存；碰撞算法宽相另待证明
- E01-04 → PERF-D02-004 → R1材质最后值去重
- E01-05 → PERF-D02-003 → R3首次协调去重；后续dirty-tree为条件项
- E01-06 → PERF-D02-002 → RR2冷反射
- E01-07 → PERF-D02-005 → RR2特写子任务，父子成本去重
- E01-08 → PERF-D02-001 / PERF-D02-003 → RR3 GPU路径；R3只改CPU协调
- E01-09 → PERF-D06-001 → R4同次测量单遍可见性
- E01-10 → PERF-D06-006 → RR4保留页timer生命周期
- E01-11 → PERF-D01-003 → RR4诊断容器
- cross-domain → PERF-D06-004 → RR2不得删除warm drain
- cross-domain → PERF-D04A-002 / PERF-D04C-005 → RR5主控补定位附件；本域未独立重读叶实现

## 共用验收、后续效果指标与回退

- 每批先保持同输入结果、同UI效果，再核工作计数。纯计算按完整输出及原精度逐项比较；涉及SceneKit用源/候选同配置同时间点属性与图像对照，先固定帧内容，不能靠任意放宽截图容差让它通过。截图、录屏、构建、设备指标本轮均未产生。
- 源码计数：输入/submit/started jobs、Path/cache miss/clears、uniform写、mirror passes/node visits、visibility checks；不要混成“总调用数节省”。
- 运行效果后置：同包/同场景/同原生像素与当前目标帧率，分别记录冷首入、warm重入、连续调瞄准、触边、P01临时俯视、停手、长局及保留页。看帧间隔p50/p95/p99/长帧、输入到正确显示延迟、CPU/GPU区段、峰值/稳定内存、thermal state；结果出现前不承诺百分比。
- 若目标计数没有下降、内存随反复进出增长、缓存无法完整失效或功能/效果不同，本批不通过。只撤回该候选实现，保留对照证据与旧编号；不调低画质/帧率，不删断言求绿。
- 涉及几何实施前读geometry-spatial-reasoning；涉及页面实际验收按现行TP影响项与依赖记录。没有页面能力不新增能力，尚未测不写“不适用”。
- 高风险边界：R1恢复无参重算/失败重试，material复制/重装；R2自动profile缺失于旧geometryKey；R3首帧与独立geometry缓存；R4晚恢复TabBar；RR1动态mesh可见性；RR2首正确帧和后台Metal；RR3严格视觉同等；RR4库存/录制不能为性能删功能。

## 锚点索引

详见P1-ANCHORS.json（path/start/end/symbol/sha256及本批路由）。这里只列改动核心，消费者在上表：

- R1：SiluTrainerViewModel.adjustCurrentSolution 843–883；PlanThreeViewModel.adjustCurrentSolution 1645–1687；MobileReferenceLighting.applyBall/applyClothBounce 283–307；AngleTrainingScene.applyClothColor 185–196。完整意图不是spin三元组。
- R2：BTSpinPad Path 64–94、fixed cache 132–140；CueStrikeAccess.geometryKey 666–674 / constrained 816–839；AngleTrainingScene.refreshCueAccess 269–282。
- R3：AngleSceneView.updateMergedOverlay 469–526；AngleTrainingScene.makeTemporaryTopDownRenderScene 1597–1630 / synchronizeTemporaryTopDownScene 1631–1710。
- R4：BTFloatingIndicator.Probe 230–300；main Tab 78–86、TrainingHome164–169、ActiveTraining67–71。
- RR1–RR4分别记录实际镜头/资源/着色/周期入口；RR5叶锚点由主控附件/P0索引供给，本域未重复核叶；不能从旧发现标题当真锚点。
- 所有编号只指本轮已读范围，不代表整文件、全叶页面或测试已经运行。

## 版本记录

- v1，2026-12-09：从E01 11模型重组为4个确定机制批+5张条件卡；保持当前模型与全部效果；将触边直接停timer、跨输入mesh缓存、直接异步化所有冷入口、画质/帧率降档排除出确定实施。补主控要求的D04A-002/D04C-005待定位路由。按主控统一编号使用R1–R4、RR1–RR5，并明确R1a/R1b独立验收回退。未来主控整合版按更高版本覆盖本草案，本文件不自行启动执行。

- v1.1，2026-12-09：按主控统一R1–R4/RR1–RR5编号，R1a/R1b独立验收回退；补相同已完成意图复用不得提前解除手势门控，必要时缩为只合并在途重复。

- v1.2，2026-12-09：收录主控RR5叶定位附件引用，明确有限undo排除、30Hz投影保留至完整presentation revision证明；本人只读附件、不冒充叶源码独立复核。

主控收录：2026-12-09。已独立重读材质两处写入、场景消费、Silu意图与浮窗/灰区路径；RR5叶页另见补定位附件。原草稿及其SHA保留在分域来源记录中，未改生产代码。

- v1.4，2026-12-11：按用户持续拖瞄优先授权补W11A/W11B最小候选和一次准入门槛，原失败/未决项及旧证据继续保留。
