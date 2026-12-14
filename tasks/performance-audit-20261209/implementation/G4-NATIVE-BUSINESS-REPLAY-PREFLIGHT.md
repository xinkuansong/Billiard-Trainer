# G4 Native：formation / payload 完整业务等价预飞

2026-12-09，Test Engineer；只读预飞，仅新增本报告。真源是 `g4-native-{before,after}-r2-preparation/source` 与 `g4-native-analysis-r2/native_receipts.py`，不改生产、探针、UI 测试、parser、冻结源或队列，未构建/运行/连接远端。计时证据由独立 timer 模块处理，本报告不允许过滤 activeDuration 或其它训练时长。

**结论：当前 raw 材料足以设计狭窄、完整的 formation 和三类排课 payload 重放；尚没有实际 pilot 通过或跨包 G1 证明。不能把 UUID、Date、Data 整类删掉。先修明确的首存 drawing 测试前提，再实施独立纯解析模块并用实际 pilot 校准；未知分支保持拒收。**

## 1. 现有拒收与实际流程

`native_receipts.py:202–218` 对任何非 nil `payloadSnapshot/sourcePayloadSnapshot` 验完 base64 即 `unsupported_semantics`；:268–277 对存在的 formation archive/progress 直接拒收。原校验只认结构、关系和计数，没有完整的业务 A/B 比较；:394 的 LEDGER 不能替代状态转移合同。原拒收测试 :165–178 必须保留未知 payload/formation 反例，升级时只开放下列固定场景。

| scenario / 真实 UI | 实际存储与应验证的范围 |
|---|---|
| template；UI:201–226，Home:425–451 | Home `.task` 首先安装 **1 CustomPlan（固定111…UUID）/4 CustomPlanDrill/3 TrainingSession/12 DrillEntry**，并主动 `addTemplate`，故还有 **1 schedule/1 item/非空 ScheduledTemplatePayload**，sets=0。不能当“只是浏览所以无 payload”。计划/目标入口只读，四动作名顺序、已练3次、每周4天和1/4仍是UI后置条件。 |
| arrangement suggestion；UI:253–277 | Home 先建1 active plan，无 schedule/session。真实“加入今日安排”生成官方第一课 item；随后动作库 `drill_c026` 加第二项。最终1 schedule/2 pending items，order 0/1，sessions=0；不得开始训练或推进课程。 |
| arrangement templateOnly；UI:278–295 | Home 建1 active plan、1随机UUID模板“赛前热身”及1 drill，无 schedule。菜单加入生成1 pending template item；后续菜单显示“已在今日安排”，不能重复生成第二项。 |
| source；seed:88–105、UI:297–311 | 1 session/1 entry/1 set，8分钟、10目标/8进，sourceKind=libraryDrill、sourceId=drill_c001、标题“半台直线球”。**sourcePayloadSnapshot/sourcePayloadVersion 本来为 nil**。真实详情来源跳转→动作详情→播放结束不应改这些成绩或新建记录。不要为了支持此流顺便接纳历史任意非 nil payload。 |
| formation；UI:313–363 | 初始本 owner 文件/进度均无；真实复制内置L形→进入编辑器→改名保存→退出重入，重复两次。仅本地 formation archive 与编辑器页的 table preference；不点击开始练习、不击球、不创建 training/schedule/progress 数据。 |
| journal；UI:227–251 | 4条真实 seed（3可见心得、2天），改今日心得和第0动作心得，再搜“重心”。无非 nil payload。每条完整成绩/关联/日期不变，只允许两个确切 note 修改；此流也不能仅用存在目标子串证明全字段等价。 |

初始 `G4NativeScenarioSeeds.validateInitial:127–154` 在释放 Root/Home 路由**之前**，template/arrangement 当时为空；第一个导出的 ping 在 Home 可见以后，Home fixture 已可能安装。parser 应以实际已导出状态及后续稳定消费点建立合同，不能把 `validateInitial` 的空计数直接强加给所有 bootstrap ping；同时不接受半套已提交 fixture。Home 先同步 install，之后才 await 后续读取（Home:169–190）。

## 2. formation 的严格角色与状态合同

源：`CustomFormationLibrary.swift:4–92,100–137,173–215`；`CustomFormationStore.swift:111–241`；`CustomFormationSession.swift:87–139,330–357`；`CustomFormationPracticeView.swift:145–149,224–234`。r2候选 D5 只改变 archive membership 校验算法/DEBUG旁路，存储模型、put/notification/原子写与消费链保持；已读双侧 diff。

cloudSync=false不是只靠假设：任务bootstrap明确设置该owner关闭同步、coordinator不启动网络监测，真实 `AccountDataCoordinator.requestSync:49–52` 在关闭时直接return；因此本脚本不应产生pending mutation/revision/cursor变化。任何此类实测变化须拒收并查因，不能从“网络被挡”推定所有本地同步metadata都安全。

### 身份仅作有约束映射

复制会调用 `CustomFormationTemplate.copied()`：新模板 UUID、15颗球分别新 UUID，名字“L型球形 副本”、updatedAt=Date；坐标逐球复制，母球键固定 `cueBall`。球键语法由 `PositionPlayModels:19–40` 定义 `_n@UUID`，数字是外观/球号，后缀是稳定实例身份。当前内置15球号码1…15各一次、ballKeys数组顺序1…15。

A/B 仅允许这些**角色绑定**不同：模板角色 `copiedLShape`；每颗球角色 `target1…target15`。必须同构映射 template.id / selectedID / templateIDs / metadata字典键，以及 ballKeys / board.onTable键 / VM board与visibleBallKeys中的同一球。每轮首次绑定后永久固定；重复、缺失、额外球、串号、后续重生UUID、引用悬空均拒收。不能按UUID字典排序位置配对，也不能删除所有 `_n@…` 后缀后不验证引用。内置固定 UUID `B1115000-0000-4000-8000-000000000002` 不允许任意变化。

### 每阶段逐值合同

| 阶段 | 必须完整验证 |
|---|---|
| 初始 / copy before | 本 owner 文件不存在，archive=nil，counts 0，selectedID=nil，templateIDs/progressFiles空。其它 owner、数据表、daily 状态仍按原隔离合同。 |
| copied-disk / copy after | archive.version=2；唯一模板/唯一metadata；selectedID=模板ID；cursor=0、transfers={}、notice/syncError=nil；metadata revision=0,generation=1,acknowledged=0,deleted=false,pending=nil，所以pendingCount=1。name固定；15目标+1母球；copy board需按角色与冻结内置定义逐值一致；drawing在本态编码中缺省（nil）。 |
| editor-1 | archive不改；VM 16球全字段/bits。openEditor仅把 tablePreferences.v1 的 pages.customFormationEditor.view3D 写0；其余偏好不得变化。 |
| save-1 | 同模板/同球身份、name=“G4 原生球形 1”；generation=2，其它metadata不变；board逐球等于此前真实 editor-1 VM 的 xBits/yBits；drawing必须为精确空结构 `{vertices:[],lines:[]}`；updatedAt是本次 templateForSaving 新建结果的 Date。 |
| reopened-1 / editor-2 | 重入完整原 archive不变，selected仍同一模板；读取v2不触发迁移/回写。可要求保存后到重入的 raw SHA/字节不变（现UI只比完整解码JSON）。再次编辑时 VM 的真实盘面单独核。 |
| save-2 | 同身份；name=“G4 原生球形 2”；generation=3，其它metadata仍不变；board精确对应 editor-2 VM；drawing仍精确空结构。 |
| reopened-2 / final / finish | 完整 archive等于save-2，包括时间与metadata；所有阶段progressFiles必须为空，SwiftData业务表保持初始空。非空进度/待同步operation/transfers/远端revision/冲突副本/额外模板均超本脚本范围，拒收而非通用解码放行。 |

board不能机械要求“首次copy直到两次save所有位值不变”：`PositionPlayViewModel.currentSnapshot:1401–1408` 从SceneKit Float节点经 `AngleSceneCalculator.sceneToNormalized:26–29` 再转Double；首入 `loadBoard:1192–1231` 是实际几何恢复。因此当前UI正确的强条件是 **保存board等于该次真实编辑器VM读数位值**，A/B同阶段再按球角色逐位比较。不得引入坐标 epsilon，也不能把同一错误的A/B盘面当有效：初始copy仍需冻结内置源独立核；编辑器转换还需其真实输入/输出链（现VM快照与源身份提供部分证据，完整几何等价仍依既有G1）。

### 已确认的 UI 前提冲突与最小修订建议（仅片段，未改源）

`BuiltInCustomFormations.make:131–136` 不传 drawing；copy保留nil。`CustomFormationSession.setup:112–115` 将 `original?.drawing ?? .init()` 赋给编辑状态；`templateForSaving:330–337` 对editor总是写该drawing。因此首次保存**原版就会 nil→空图**。UI:347 当前 `saved.drawing == copied.drawing` 的前提不成立；不应为取得已知失败先运行旧4flow。

建议仅在现方法首次copied后明确冻结原输入，再把循环内drawing期望改成精确空图。其余name/ballKeys/board/metadata/generation/重入全字段断言全部保留：

```swift
let copied = try archive(snapshot("formation-copied-disk"), id: id, generation: 1).template
XCTAssertNil(copied["drawing"], "Frozen built-in L-shape copy encodes no drawing")
let expectedEditorDrawing: [String: Any] = [
    "vertices": [Any](), "lines": [Any]()
]
for iteration in 1...2 {
    // Existing navigation, edit, save and all other assertions remain unchanged.
    // Replace only the old copied["drawing"] comparison:
    XCTAssertEqual(
        try canonical(saved.template["drawing"] ?? NSNull()),
        try canonical(expectedEditorDrawing),
        "The editor materializes only an empty drawing; any vertex/line is unexpected"
    )
}
```

这不是允许所有nil/空图等价：只有该内置源→首次editor保存的声明转换；copy要求确实nil，两个保存都要求完整空对象，重入仍要求保存字节/所有字段原样保持。若实际源改成有drawing，此fixture必须拒绝并重新审核。

另一个**静态可达、未实测** parser缺口：`vm_state:153–173` 只允许topDown2D/perspective3D，但FreePlayView:2266–2269会依真实尺寸设topDown2DRotated，首入stop早于后续shotReady；iPad允许旋转。稳定Phone横屏editor可严格期待topDown2D；不能把首入过渡态或Pad合法态无条件判非法。bootstrap无VM，不受这两点影响。本次没有发现另一个已证的bootstrap共同前提冲突；此表不等同bootstrap实际通过。

## 3. 三类冻结 payload：完整解析，不删动画/剂量字段

来源 `TodayTrainingScheduleService:91–162,232–367,532–573`；消费 `ActiveTrainingViewModel:158–218`。候选改为同次 `BundleContentReadContext` 复用，encode模型/剂量规则和调用顺序保持。三个payload都**没有运行时Date**；唯一动态来源标识是模板UUID，须与外部row/CustomPlan关联。base64 Data字节顺序可能受JSON对象编码顺序影响，跨包应严格解码后逐字段/数组顺序比较；同一row冻结后在同run中payload原bytes必须不变。

| 类型与外部row | 精确 schema / 关联 |
|---|---|
| officialLesson | `ScheduledLessonPayload`: version=1,planID,planTitle,stageID,stageTitle,lesson,drills,requiresPremium。row sourceId=lesson.id、sourceParentId/planId=planID、lessonId=lesson.id，sourceTitle=lesson.title，subtitle按stage/title/order生成；第一课角色advanceEligible，order=0。不能省略lesson/phases/剂量或resolved drills。 |
| template | `ScheduledTemplatePayload`: version=1,templateID,title,drills,resolvedDrills。templateID必须等于CustomPlan.id和row.sourceId；sourceTitle=title、subtitle为真实动作数，progressRole=neutral，planId/lessonId/sourceParentId=nil。templateCard UUID固定111…，不能映射掉；templateOnly是新随机UUID，可严格角色映射。 |
| libraryDrill | `ScheduledLibraryDrillPayload`: version=1,drillID,title,roundsPerFormation,resolvedDrill。本轮drill_c026、rounds=1、neutral、order=1、plan/lesson/parent nil，row.sourceId/title须一致。 |

共同resolvedDrill逐字段：drillID/name/description/coachingPoints（顺序）/sets（顺序）/phaseType/phaseTitle/animation/level/category/subcategory/standardCriteria/requiresPremium。set逐字段formationToken/formationName/targetBalls/mode；animation完整cueBall/targetBall的start/path、pocket、cueDirection、source/generator，path内x/y/cp1/cp2；所有坐标finite并按Double位值比较，不把动画当不可见blob。PlanLesson含id/order/title/summary/phases；phase含type/durationMinutes/countsTowardMinutes/drills；引用drillId/dose及dose的roundsPerFormation/formations[token,rounds,ballsPerRound]/decay/reviewFrom/ritual全部保留。可选键只按该模型声明接受，未知键/非法版本/错误类型/Bool冒充数字/重复JSON键拒收。

当前源静态可复算规模（非运行结果）：

- `plan_beginner.stage01.lesson01` 为“中底袋直线出杆”，focused90分钟：c012/manual01 8轮、c009/manual01 7轮，每轮15；review5分钟无drill。resolved数组**2项，sets=8+7=15，目标225**。review阶段仍完整留在lesson.phases，不因resolved没有drill而删除。
- c026三球形manual01/02/03，各5/7/5轮×15，resolved **17组、255目标**，token/冻结名字及组序必须保持。
- c001单球形5轮×15。templateOnly一动作→5组；templateCard的四条不同显示名都指同c001，每条resolved5组→合计20组。**payload.drills[].drillName 保留各模板名，resolvedDrills[].name 来自内容“半台直线球”**，不能误要求两层名字相同。

已读取冻结plan第一课、c001/c009/c012/c026相关字段与六个DrillBoards头部元数据；c001/c009/c012各1条、c026三条有steps序列。`formationOptions:217–225` 仅多球形提供token/name，`resolve:230–310` 按内容顺序展开并保留dose规则。上述数量不是完整payload的替代：实施时还须pin四drill全部相关字段、plan/六board资源身份，逐字段与原实现/实际pilot对照，不能只核总球数。

## 4. 跨run合法变化必须有角色、作用域与不变关系

| 字段类别 | 可接受差异与禁止条件 |
|---|---|
| runID/PID、原始附件SHA | 各run不同，仍须绑定冻结source/producer/队列构建/实际xcresult。每run附件SHA/byteCount/base64/json自洽；不能用caller index自报身份替实际产物。 |
| 新建SwiftData实体UUID | 仅按已知scenario角色建立双射并遍历所有正/反向关系：schedule唯一当前日、item按sourceKind/sourceId/orderIndex、模板按固定或声明角色、drill按parent+order。source单session/entry/set角色唯一；journal用seed日期/标题角色。重复/悬空/新增实体拒收；固定ID不允许映射。 |
| templateCard三个同质session | 都有同一来源和四条固定动作名，但UUID/Date独立。不得用UUID排序把不同run数组下标当业务次序。可用完整关系图的等价多重集匹配并保持3份基数及每份4条entry；若仍有歧义不得任选映射掩盖字段差异。原entries.orderIndex均默认0，因此不要凭空要求0…3；名字和关系必须完整保留。 |
| createdAt/startDate/session.date/模板updatedAt | 仅构造器或明确保存点实际调用Date的字段允许跨run不同。每run首次绑定后，读页、搜索、来源播放、重入不得改它们；新增item/schedule时间只能在相应add阶段出现，schedule.updatedAt仅按attach变化；startDate==activePlan初始updatedAt。同日/同calendar/timezone、不倒退等检查保留。formation首次copy及每次save有新updatedAt，其余checkpoint必须一致。未知时钟跳变拒收，不用±秒或百分比容差。 |
| journal日期 | seed用当前日偏移与固定时分（今日19:30、-3日16:30/10:30、-4日10:30），同日同timezone成对应精确一致；不是可随意忽略的创建时间。今日可能是未来19:30，这是夹具明示值，不擅自过滤未来记录。 |
| 业务时长/剂量/进度 | totalDurationMinutes、DrillSet.durationSeconds、PlanPhase.durationMinutes、target/made/pass/rounds及daily A都不是通用timestamp；逐值保持（daily A仅由专门完整timer replay处理）。 |
| 外部内容ID/球形token/关系/偏好 | drill、plan、lesson、stage、formationToken、球号、owner、sourceKind、role、payloadVersion均精确不变；只有上面明示的动态UUID可角色映射。UserDefaults tablePreferences原archive完整校验，仅对应实际UI writer字段可按阶段变化，其余逐值保持。 |

现receipt只有installedDay/dayKey，没有每个构造/保存Date调用的独立墙钟端点。可以证明“字段在本run首次出现、后续冻结/按已知动作变更、同日等约束”，**不能声称已测得每次Date恰在按钮CPU窗内**；那不是把创建时间宽泛删除的理由。若验收要精确操作时点边界，需复用实际job/xcresult时间证据或另经批准增加单个动作后的墙钟记录，未知先拒收；本批不加探针。

## 5. 最小模块接口与实施顺序（建议，未实现）

不建通用存储迁移框架。现 `native_receipts` 保留外壳、raw验证、表关系、phase ledger和来源pin；新增两个纯解析模块及各自正/反例测试即可，返回严格业务树与角色约束，不能只返回“已忽略哪些字段”。独立接口可如下：

```python
# native_payload_semantics.py
parse_schedule_payload(raw_base64, *, row, recipe) -> FrozenPayload
# 三种sourceKind/version的完整树；验证外部row一致；未知历史session payload仍拒收。
check_payload_references(payload, *, persisted_graph, role_bindings) -> None
compare_payload(a, b, *, role_bindings) -> None
# 只允许templateID处已验证的角色映射；其它所有叶/数组顺序严格相等。

# native_formation_semantics.py
parse_formation(raw_formation, *, recipe) -> FormationState
# 验raw SHA/字节/全schema/metadata；本scenario progress必须空。
replay_formation_phase(previous, current, *, phase, editor_vm, bindings, recipe) -> None
# copy→editor→save→reopen；控制时间/代次/名字/drawing/盘面及引用转移。
compare_formation(a, b, *, bindings, phase) -> None
# 全业务树角色同构；时间仅经replay证实的专属字段交给明确Date规则。
```

`recipe` 是带SHA的当前冻结source+资源+真实selector声明，不是candidate输出自动生成的宽松expected；`bindings` 为单launch作用域的只增、不可重绑定角色表，遇歧义或引用不完整直接失败。外层还须验证template/journal/source/arrangement各phase完整SwiftData差分，不能让模块通过自动变成整个run通过。sourcePayloadSnapshot 当前四flow均应nil，继续拒收非nil，避免兼带支持全App历史记录。

建议最小三步：

1. 主控在新任务测试快照仅修上述drawing期望，保留旧证据和完整其它断言；bootstrap可独立继续，不以已知旧前提失败浪费四flow构建。无需生产变更。
2. 先做formation狭窄schema/角色映射/replay（不实现progress/sync泛化），再三payload模型与与row/资源的关联；共用已有duplicate-key/base64/hash/有限数检查。用实际pilot原始附件做正例并人工核全字段，A/B比较保留raw原文；尚无实际附件时只称离线合同测试通过。
3. 原/候选成对真实四flow，再接既定3轮连续采样。必须通过变异反例：错templateID/sourceId、缺/增1球、错球号/UUID关系、单坐标位翻转、漏1组/换序、animation叶变化、未知字段/版本、wrongDate或跨日、updateAt在重入变动、generation未+1或额外+1、pending变非nil、进度文件新增、note误覆盖、schedule重复加入、冻结payload重写、diagram非空。未知场景仍明确unsupported；语义未证则不出性能收益结论。

此方案不改变离散30对、连续3轮、G1/G3/G4/G5边界；存储业务树相等不替代视觉、完整轨迹/姿态、实际声音或真机温升证据。

## 6. 本轮核读身份

以下路径相对于 `g4-native-before-r2-preparation/source`；标“同”表示after-r2同字节。读取范围是上述相关执行路径/定义，不声称全文件/全App审计。

| 文件 | before SHA-256 | after |
|---|---|---|
| CuePhysUITests/G4NativeContinuousUITests.swift | `3021205e090174dce32ba85b222c3a51cf1b9483a528084cf89109dba9dcce03` | 同 |
| CuePhys/App/G4NativeScenarioSeeds.swift | `674c95544e165efd341565ad7e5cfde0cd7eb51f88b6d76187c92b2d95753d64` | 同 |
| CuePhys/App/G4NativeBootstrap.swift | `704d787c7e70a26596c658dcc0a3b341c0b5d5150e9a481e3a6676bd50a89205` | 同 |
| CuePhys/Features/CustomFormationPractice/CustomFormationLibrary.swift | `a89c235e13a45b36589c6beb0bdc4b93671f9e94517a90a1ff2ee9ded8cf375d` | 同 |
| CuePhys/Features/CustomFormationPractice/CustomFormationSession.swift | `2f4268394d03c0861e102fbff582208199ca4bd8f8bdcba88df50e204f44b060` | 同 |
| CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift | `463dc12c8db10711d699ce5608f83e64e73dad66a72a565a60590608304a6934` | 同 |
| CuePhys/Data/Services/CustomFormationStore.swift | `020b70c884737682fd42e935a33f058bc8cbde4849f147f81a321e849437d968` | `32ee574833f8085abcdf7e48cd90e0e6791c9a8f42683d9fee00b95397aecc5e` |
| CuePhys/Data/Services/TodayTrainingScheduleService.swift | `a44855e009a93acac0738e0188a301acf198263a670a284c391f748e8e1ad16b` | `ed3a33fcf295811e4b845bda9455c045e40a3ac580e948af56c4d24bfbf4d084` |
| CuePhys/Data/Models/TodayTrainingSchedule.swift | `f3805ea6e93bc81c05a0d7061c577a0999e49220efb1ff648b30aaace8b7fa8a` | 同 |
| CuePhys/Features/Training/Views/TrainingHomeView.swift | `60474ea5a5545c39c8eca4ff7cfa30499146a31ce09945dc42318ce0952b8c1c` | 同 |
| CuePhys/Data/Models/CustomPlan.swift | `0d536f327401f42981eb6a6e1da69a6ddd4ec75ac7c816fc866552f8fdf6192d` | 同 |
| CuePhys/Data/Models/UserActivePlan.swift | `9bc73b1c90e22d3fe7ebb3452595b1028fecd79d37524e6047642fa1533bdb85` | 同 |
| CuePhys/Data/Services/TrainingDoseResolver.swift | `7e058bc0757ac1ac99389c0fea0a7432263a736499b0141cbd564478c2893ccc` | 同 |
| CuePhys/Core/PositionPlay/DrillTryoutBoardStore.swift | `7a879847580706797cfbcedd0bc89f68b89e7de107b840824e990286077ef333` | 同 |
| CuePhys/Features/History/Views/TrainingDetailView.swift | `684497f4766301193bc93e0fdd478088d40c8da09fb54c602b914e4679ebc1f7` | `314de6889d5f7720fb9750f78fcfb97a5910a85be0a1ef5719fdbab141e0d65c` |
| CuePhys/Core/PositionPlay/PositionPlayModels.swift | `7e3149d93d0ca9d592a2db5cef8559071d27009ae1fdec1fe3864bddd93abbad` | 同 |
| CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift | `eb2aebd5446d5dd7f6ff3a0415f34bd857b4603374bec92f82e96cb0f47417bc` | `45f10ef4834e4221ba19fec49deb5cf7e73419611d53ca4d8601dee6000cb1d1` |
| CuePhys/Core/Scene/AngleSceneCalculator.swift | `370132e96c6ceb178f08b9606c68b89eaa2a877000dca2dde558dc36fafe8c40` | 同 |

r2 parser 本次只读 SHA：`b3556b92fbb3dde230fccef341de641ad17e616bd307e7aa831181ec2e0edab1`。

资源输入（只核本轮涉及的四drill、第一课及六board；不加载其它数据）：

- `CuePhys/Resources/Plans/plan_beginner.json`：`aa0987f1b2ad3d8441242c04db2bfe0fb94ebeaff2b1a48f71860d8d586d9da4`（双侧同）。
- `CuePhys/Resources/Drills/fundamentals/drill_c001.json`：`f590c39b1436eb93e3dc0519f298d387ef4d47f5c645a434e37f3be3d14534ee`（双侧同）。
- `CuePhys/Resources/Drills/fundamentals/drill_c009.json`：`e29e3704adbd462a53ba46991efba6828efdb40c235fd5965cfc8a686c0c9a88`（双侧同）。
- `CuePhys/Resources/Drills/fundamentals/drill_c012.json`：`784256105f5162924b4bd547d9179d8ebc296032476fe71cb65a7fbfa0c4810a`（双侧同）。
- `CuePhys/Resources/Drills/separation/drill_c026.json`：`d23806a6c01ed9e0863166d5a99d66681a37ca94be8195186384f4d898295ba4`（双侧同）。
- `CuePhys/Resources/DrillBoards/drill_c001__manual01-半台直线球 · 球形1-5杆.json`：`ad25283383ca126e76e7e9401cf3878727e3130c425e4c0235138bcd2c97779f`（双侧同）。
- `CuePhys/Resources/DrillBoards/drill_c009__manual01-直线出杆检验 · 球形1-7杆.json`：`aad4b6469d2b9ae8544be83db5d5bfd0421f57b56157c1109b85ba9a9e577af6`（双侧同）。
- `CuePhys/Resources/DrillBoards/drill_c012__manual01-中袋直线入袋 · 球形1-8杆.json`：`098db24948c4b2daeeba2baee002f0fee1befc869a6979250e5ab26ddc973920`（双侧同）。
- `CuePhys/Resources/DrillBoards/drill_c026__manual01-厚球分离角控制 · 球形1-5杆.json`：`533fe6c488ab7b378fa66f1da6a8d00d323ae5e2444bb5c29cb2eec587a56d21`（双侧同）。
- `CuePhys/Resources/DrillBoards/drill_c026__manual02-厚球分离角控制 · 球形2-7杆.json`：`9cf5f9e2fd755f95d8303c99eec11c8048470fbcdf594ca8233a31a963dac6b4`（双侧同）。
- `CuePhys/Resources/DrillBoards/drill_c026__manual03-厚球分离角控制 · 球形3-5杆.json`：`5a64710072f83d69ff6dbdd3e2ce75ba49838bbd4c02ecb2ec099df20eb58781`（双侧同）。
