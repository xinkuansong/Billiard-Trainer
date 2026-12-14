# 首批剩余验收映射

**12-10后续状态（主控更新）**：下文独审正文是A1时点的保留快照，最新结论以[概览](OVERVIEW.md)为准。R1b设置预览已按[补验r2](R1B-PREVIEW-NATIVE-R2.md)关闭所选画面项；[R1b整段分配r4](G4-R1B-WHOLE-TRACE-R4.md)只完成一对方法试采；[Daily同输入G1](DAILY-FIXED-INPUT-G1-R1.md)已在两侧各2项实际执行后由主控完整配对通过，独审通过；[安排事务来源r3](ARRANGEMENT-ORIGIN-R3.md)两侧实际及独审完成，新增证据定位一次空publish；3522业务叶仅8处epoch差，strict仍拒收。[缓存生命周期r2](CACHE-LIFETIME-R1.md)实际3/0/0及主控/独立复核通过，关闭三个指定持有、清空、重建和释放护栏；不替代堆字节。[D1/D5分域续验](G4-D1-D5-NATIVE-CONTINUATION-R1.md)三对均严格一致，六作业各5/0/0，描述性指标汇总及收尾完成；原生耗时未呈一致改善。正式分配/内存、其余域原生可比性、Pad来源播放及真机仍未闭合，不能把本轮补证当整批验收。

2026-12-10；独立只读复核。范围仅批准的 A1a/R1b/D1/D4/D5，共12个生产文件（2/1/3/5/1）。本图采用已封存报告及 A1 seq914；**未读取在途 B1 或 PAIR1，不运行测试、不改源/CURRENT，不签发整批验收。** 按[不变项与 G0–G5 合同](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/planning/INVARIANTS-AND-VALIDATION.md)判断，工具能力实验与代码实施完成均不能代替功能/效果验收。旧交接报告中的“未运行”按其后真实更新分层读取，不把各轮合成一轮全绿。

## 各批已有证据及尚未覆盖的效果

| 批次 | G1/G2 已证范围 | G3 已有真实消费者 | 仍需保留的缺口 |
|---|---|---|---|
| **A1a** | 26逻辑方法分轮通过；同一201点结果重复240次，实际分段48,000→200、投影48,720→203；真实VM连续输入、旧结果禁击、内存告警清派生/重建、晚到拒绝和Playback帧位值保持。 | Phone26及Pad17每日/试打序列/轨迹偏好/已完成杆临时俯视往返；受控Phone与Pad分别45对姿态、9对首次选位及90张原图。 | 这些是指定状态等价，不证明采样间无闪烁、所有页面或真机手感。原生三轮及缓存资源代价仍待G4；不扩成未实施A1b的教学/BankKick全页验收。证据：[A1a](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/A1a-RESULT.md)、[Pad受控](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/P36-CONTROLLED-PAD-R4-PAIRED-RESULT.md)、[Phone受控](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/P36-CONTROLLED-PHONE-R4-PAIRED-RESULT.md)。 |
| **R1b** | 8逻辑方法分轮通过；稳定120次提交时每材质候选只写1次，后119次为0；新球/copy/重装、六色及不兼容shader保留。原120×K仍是源码推算，不能冒称旧侧实测计数。Release两侧98弱槽自然scope释放通过。 | 每日/临时俯视、设置preview方法、Pad17真实材质与能力fallback均执行；共享机制第二消费者已进入。 | **设置preview的P19/P23目标画面尚未补足，不能关闭该G3视觉项**，详下。模拟器能力fallback不代替真机支持32位过滤分支；G4原生同色/换色及资源、G5 GPU/画面仍待。证据：[R1b](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/R1b-RESULT.md)、[Pad成对原图](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-IPAD17-R5-R6-PAIRED.md)。 |
| **D1** | 11逻辑方法通过；四个实际Hosting内容每scope聚合一次，owner/旧口径/顺序/未来记录/dirty999及失败重试保持。原逐卡重复次数是源码模型，不能全说两侧实测。 | Phone及Pad17心得Light/Dark编辑搜索；计划四动作顺序/已练3次、目标1/4天在同协议原/候选r10通过并配图。 | 未保存字段及保存失败/重试有逻辑证据；不能把native source页dirty=false称为真实脏草稿测试。正式连续业务跨侧结果/三轮、内存代价尚待G4；没有由V79产生的D1专属阻塞。证据：[D1](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/D1-RESULT.md)、[Pad候选r10](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/IPAD17-UI-AFTER-R10-RESULT.md)。 |
| **D4** | 最终两public raw恢复后的22逻辑/公开读取方法在Pad17全通过；同事务R60/U12首次decode120→12、下一操作60→12；权限实时、错误不缓存、全部冻结字段/来源身份反例保留。 | Phone原/候选历史来源存在/删除与实际播放；Pad模板/动作排课、来源消失后的冻结文案/禁用通过；当前原生Phone合成流已到官方/动作/模板/历史播放消费者。 | **Pad17 V79历史来源完整播放仍失败，直接阻塞D4该G3项**。不能拿22逻辑、Phone或“来源页已打开”代替。G4完整业务跨侧/三轮、事务缓存资源仍待。证据：[D4](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/D4-RESULT.md)、[原Pad](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/IPAD17-UI-R10-RESULT.md)。 |
| **D5** | 24逻辑方法通过；40,200线性比较→600 Set查询，原load/read/save/write/notify数不变；14类错误、原字节、旧档backup、pending/ack/重试保持。 | Pad17保存/删除取消/确认；候选native pilot复制、两次保存、重入完整单侧业务重放通过，A1原版也已完整执行。 | 仅优化ID成员校验，没有实施no-op减写/同步架构改造。真实跨侧三轮/全档暂存内存仍待G4；不把合成同步边界测试称为实际联网同步、拍照导入全UI验收。证据：[D5](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/D5-RESULT.md)、[r9实际](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/G4-NATIVE-PILOT-R9-RESULT.md)。 |

G3最低系统选择是同型号Pad mini6/iOS17与既有Phone26证据组合，不要求机械增加Pad26全套；但Phone不能替代已经选择的Pad消费者。未改布局的最大字体/分屏/全部方向等不是本轮新增必跑矩阵，也不能写成已测。范围依据[批准首轮方案](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/planning/PLAN-v1.0.md)、[实际消费者合同](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/CONSUMER-VALIDATION.md)与[原最小G3矩阵](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/G3-REMAINING-MATRIX.md)。

## 所有五批共同尚未关闭的G4/G5

1. **离散成本已有实际证据，但只关闭这一部分。** [Release r5](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/G4-R5-RESULT.md)精确5/0/0、7附件、600对/1200行（450业务对+150仪表对），15业务profile各30对，CPU/mainCPU/wall及冷首次/复用区别已保留。A1a首次约+0.125µs、D4普通raw AB/BA方向不稳，不能被其它收益覆盖。D1 r5独立图协议不与r3混样；R1b98槽释放不是分配字节或全App无泄漏证明。
2. **原生完整跨侧三轮尚未形成。** [A1实际封存](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-formal-r10/A1-review-r2/RESULT.json)5/0/0、61回执/88状态/27timed/8finish/8launch通过；点号标签工具回归及原拒收保留。此单侧结果和旧pilot不能代替[正式A/B/B/A/A/B](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/G4-NATIVE-FORMAL-R10-PLAN.md)三对、每对五方法完整业务比较。action与累计settling分别保留；n=3的Type7 p50/p95仅描述性，不能声称稳定尾延迟。
3. **分配/内存仍为硬缺口。** 513已知Malloc地址/尺寸全部匹配、共享runner5方法/1200行通过，均不是正式业务全部allocation count/bytes。[实际范围导出](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/G4-ALLOCATION-COUNT-CLOSURE-REVIEW.md)仍有30条/5,248B差额及跨窗纳入反例；[App-host公共完整历史](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/G4-ALLOCATION-APP-CAPABILITY-R1-RESULT.md)64MiB截断也不提供完整总量。原生resident/footprint及PID生命周期绝对highwater可补全进程资源对照，却不能相减冒称操作峰值、缓存净字节或替代分配数。仍需分别交代A1a每存活完成结果O(P)、R1b每材质一个标记、D1本次求值O(S)、D4本次U项/历史单事实、D5本次T集合的有界寿命和实际资源代价；不能靠继续造工具宣布闭合。
4. **G5全部后置且未验。** 用户iPad与iPhone16Pro各自原/候选、同包跨设备、真实呈现帧间隔/输入到正确画面/击球启动、10–15分钟持续操作及热状态，按原合同完成；重新核拔线与常温等条件。模拟器、renderer回调、截图FPS文字均不替代真机。声音/触感、真实GPU支持分支和持续手感仍按G5留待验，不保证任何提速倍数/帧率/降温。

## Pad V79对各批的阻塞关系

[独立原件复核](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-v79-independent-followup-review/REVIEW.md)确认原seq898、候选seq904在iPad mini6/iOS17横屏指定滚动态，各一次可见play中心原生触摸进入`controls.clearTap`，8秒启动断言失败，90秒完成断言未执行。原/候选同协议失败，不证明性能改动新增回归，也**不等于原场景通过**；底层命中原因尚未知。相关DrillSceneView/按钮样式不在12改动文件。

- **D4直接阻塞**：历史来源→真实库详情→播放是已批准的差异消费者。旧缺陷可另立产品调查，但在原失败态未解决/验收前不得关闭该G3项或签发首批整体验收。
- **A1a/R1b不直接连坐**：其每日、FreePlay试打、临时俯视和材质生命周期各有独立证据；此失败不能否定那些通过，也不能用那些通过替代V79。
- **D1/D5不直接阻塞**：它没有触及对应计划/心得/目标聚合与整档成员校验入口；D1同轮完整通过必须单独保留。其它批各自G4/G5仍未闭合。
- 不用改点位、切3D/竖屏、直接调用controller、延长/删断言来置换已失败场景；新滚动态即使成功也不能追认旧态通过。本图不授权产品修复或新运行。

## R1b设置预览：事实及最小补验建议（未实施）

实际方法为`CuePhysUITests/TableStyleUITests/testAppearanceCombinationAcrossSettingsPages`，原Pad r5与候选r6均Passed；[全46对审查](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-IPAD17-R5-R6-PAIRED.md)仍明确保留以下两项：

| 状态 | 原件 | 当前能证明什么 |
|---|---|---|
| P19 `cloth-blue-charcoal` | [原PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/37112238-21A6-4818-844A-0E0D5A53DC50.png) / [候选PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/C5878920-F360-4265-B67F-EC43F25A8CD0.png) | **两侧当帧均已选赛事蓝/文字蓝，真实图仍绿。** 已证当时未同步，未证最终一直绿，也未证候选新增差异；不能笼统宣布“只是截图太早，功能没问题”。 |
| P23 `combination-restored-after-launch` | [原PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/2C25E908-5295-48C0-9E98-4781B0877BB0.png) / [候选PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/B1A51878-BCA0-4943-BA89-FA6193596AFF.png) | **原图为空白，候选已渲染。** 采样状态不同，不能判最终画质等价或稳定画质回归；原版最终就绪画面缺失。 |

**AX证据边界及源码：** 两侧该方法附件manifest各恰10个PNG，**没有独立AX dump或成功流程视频**，不伪造AX树。Passed和[原helper:120–126](/Users/song/projects/13.billiard_trainer/CuePhysUITests/TableStyleUITests.swift:120)只证明查询到image且其value含预期搭配，随后直接截图。现行[AppearanceCombinationPreview:48–62](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/AppearanceCombinationPreview.swift:48)先apply三种外观、以`installed*`写AX value，再`setNeedsDisplay()`；:37–38为按需绘制。因此该AX是CPU端已安装字段，**不是相应帧已绘制/呈现的信号**。[ClothColorSelectionView:19](/Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/ClothColorSelectionView.swift:19)写偏好；[AngleTrainingScene:186–194](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/AngleTrainingScene.swift:186)应用台呢并调用球材质bounce；[ClothAppearance:71–82](/Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/ClothAppearance.swift:71)事务写材质后更新color。这些链条能解释“现有等待不充分”，不能独自证明本次空白/旧色的根因。

已将上述preview/test及ClothColorSelectionView、TableStyleSelectionView、AngleTrainingScene、ClothAppearance共6文件当前SHA与两侧**实际snapshot-manifest**逐项比对，全相同。关键preview SHA `ccb7cc2cecd7b65a3054a918e41af9df7a5951d4428e00e46d50b3f39c1b3f4c`；test SHA `6fbd5e30e36925cd3b40e70efe8b97078da4530a911f5e8844b8f98a9de3fce5`。本次复核引用既有逐张原图审查，没有重跑/重新宣称图像亲验。

**最小补验方案：** 保持同Pad mini6/iOS17、窗口/外观/资源、同一真实设置入口和完整原方法。先标准桌→台呢页原生选择赛事蓝，留初始/点击后原图与AX；再按原流程三球房、隐藏颗星、terminate/launch→球桌页，核极简赛事/标准/蓝色/颗星隐藏。两个目标各同时满足：(a)选择值及已安装组合一致；(b)preview实际在可见窗口、尺寸有效；(c)本次安装代次后该SCNView完成正常绘制；(d)截图确见完整目标桌/台呢/房间。现有AX不提供(c)，不能只增加sleep或把image.exists当ready。

如root批准补探针，只在两侧同样的**任务副本**追加每preview稳定ID、原update完成代次/已安装值，以及`SCNSceneRendererDelegate`正常will/didRender回调的被动有界记录；需先核已有delegate并保留/转发其行为，不能覆盖生产回调。只接受开始/结束期间安装代次未变的完成帧；无新增强制snapshot/render/setNeedsDisplay、timer、重建场景、延迟业务或每帧IO。任务AX在动作后导出有限记录，包含溢出拒收。回调完成仍不等于物理屏幕呈现，最终完整原图/短连续录屏必须另核。若有界等待内未就绪，保留完整超时和原图，不继续点击喂绿。两侧真实完成后按相同代次/目标状态配图；P19原绿帧和P23原空帧永久保留。**每日换色回流不能替代本设置preview消费者。** 此为待审建议，未启动设备、未写探针或生产修复。
