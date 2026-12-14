# X02 独立交叉质疑审查

2026-12-09；审查者 `audit_x02_challenge`。冻结源码 `c9a35029451b7648a63532272dfed29173fceeea`，在 d01 隔离树定向亲读调用链。只新增本报告及 `X02-EVIDENCE.json`；未修改生产代码、测试或其他分域报告，未构建、执行测试、操作设备或重新导出 trace。

**结果：8 组重点结论中，7 组接受其已有静态边界，1 组需纠正测试可达性论据。没有把任何候选升级为真机已证实根因。** 需要纠正的是“旧测试启动参数当前会选择旧 snapshot 分支”；当前 P01 双视图事实仍成立。其余报告已写明的限制大体充分，不为凑问题新增缺陷。

本审查依据已交付 D01/D02/D03/D04A/D04B/D06；不替代主控验收，也不覆盖尚未交付的 D04C/D05。下文短路径均相对 `CuePhys/`；完整路径、亲读区间和 SHA-256 在 [X02-EVIDENCE.json](X02-EVIDENCE.json)。定向阅读不是整文件/全仓重审，测试阅读不代表本轮运行。

## 逐项裁定

### X02-01｜接受：台呢优化链确有能力与契约先决条件

对应 PERF-D02-001。亲读 `Core/Scene/StaticClothIrradiance.swift:41–64`、`MobileReferenceLighting.swift:413–474`、`ClothSpecularLTC.swift:82–87`、`DailyClothSupportExperiment.swift:125–148`。float filtering、emitter/资源 SHA、profile/sampling/capacity 等 guard 和 static-field → local-ball → LTC 源码依赖成立；失败保留 reference 路径，不是每帧重新装载。

接受的是“设备/配置可能没有实际启用整条优化链”。没有当前设备 capability 值、最终 material SHA 和阶段安装结果，不能断言 A16 必然 fallback，更不能预测 FPS 损失。报告现有边界正确；本轮不新增硬件能力判断。采样先记录实际阶段，`safeClothSupportEffective` 一个字段不够。

### X02-02｜接受：96 候选细化不能套到每日普通手动调方向

对应 PERF-D03-002、D04B 每日入口说明。`Features/PositionPlay/Views/FreePlayView.swift:3524–3535` 为此入口启用 automatic fallback；`PositionPlayViewModel.swift:1973–2000` 手动 nudge 把 pocket 转成 temporary free，`:2772–2794` 构造 freeAim；`Core/PositionPlay/PositionPlayShotSolver.swift:74–88` 随即走 simulateFree 并返回，不到 `:111` 的 pocket 求解。

`Core/Physics/ShotPredictor.swift:1927–1962` 的 48×2 是近库、初解未满足真实直进袋条件时的候选角度上限；planar 模式先解析裁剪，非 96 次必然完整模拟。`:1866–1867` 同时把 includePresentation 与 searchEarlyStop 关联，也不能直接关掉呈现构建就声称行为等价。初次选球/选袋、仍处 pocket 时调整力度/打点，应作为另一测试动作。这里不声称每日初始 aimMode 必然是 free。

### X02-03｜需纠正论据：P01 双视图成立，旧 UI 测试开关当前被提前返回遮蔽

对应 PERF-D02-003 和 D01 测试表。接受 `Core/Scene/AngleSceneView.swift:469–526` 的 merged 第二 SCNView，以及 `AngleTrainingScene.swift:1597–1710` 的隔离 geometry 与增量同步；第二 view 的 isPlaying/rendersContinuously 都为 false。`CameraRig.swift:894–953` 暂停 P01 motion、冻结 frame，不支持“两台相机永远持续运转”的推断。nonmerged snapshot 的缓存 guard `AngleSceneView.swift:737–743` 和同步 snapshot `:756–781` 也真实存在。

**驳回该条中的一项支持性说法：不能由 helper 带 `-dailyClearance.twoViewCamera` 推出当前测试实际走旧分支。** 亲读链为：

1. `App/MainTabView.swift:185–186` → 普通 `FreePlayView(entryMode: .dailyClearance)`；`FreePlayView.swift:227–228` 默认 policy 为 `.p01Replayable`，`:612–613` 明确传入 VM。
2. `PositionPlayViewModel.swift:221–223` 将此 policy 传给 CameraRig；`CameraRig.swift:245–250` 先设置 policy，P01 时设 merged=true 并 **return**。
3. 历史 launch flags 解析在 `CameraRig.swift:259–270`，晚于上述 return。`TwoViewCameraUITests.swift:909–938` 虽加入旧 flag，但未提供覆盖 policy 的入口；全 App 对该旧 flag 的读取只在上述 CameraRig 分支。
4. 测试 `:649–715` 的 heldCapture=1、residentRenderer=false 等属于 snapshot 语义。`AngleSceneView.swift:1069` 的 residentRenderer 字段只检查弱 `temporaryTopDownRenderer`，并不检查 `mergedOverlay`，即使拿到 false 也不是第二 SCNView 不存在的证明。

建议主控将 D01 测试表和 D02-003 相应论据改为：**旧 snapshot 断言与当前默认 P01 入口存在陈旧/可达性不匹配风险；本轮未运行，不能认定当前覆盖旧分支，更不能认定当前测试通过。** 这不是本轮测试失败结果，也不要求现在改测试代码。当前 P01 仍应分别测进入、保持、改盘面、退出时两个 renderer 的活动。

### X02-04｜接受：特定瞄准训练输入同步落档并重建辅助节点

对应 PERF-D04A-001/002。`Features/AngleTraining/Views/AimPointSceneTrainingView.swift:7–8,226–242,403–407` 为 MainActor VM，aimToward/nudgeAim 每次有效输入触发 redrawLines/saveDraft；`Core/Training/TrainingCheckpointStore.swift:131–173` 同步调用 `:29–32` 的整 envelope 编码与 atomic write。`AimPointSceneTrainingView.swift:456–471,604–606` 先清理节点再创建虚线，实际 host 回调在 `:1074–1075`。

报告正确保留了 phase/owner/恢复 guard、有界辅助线与旧节点移除；不是泄漏或每显示帧自动写盘，也不能将 atomic 等同每次物理刷盘。它属于场景瞄准训练，不能直接解释每日清台拖方向。两个条目可保留不同机制，但应同一场景分段采样，避免把一次输入整体耗时算两次收益。

### X02-05｜接受并合并触发链：触边重复回调在思路/打三仍可到预测调度

对应 PERF-D01-001 + PERF-D04B-001。`Core/Components/BTHoldRepeatButton.swift:35–36,46–62` 在 onStep=false 后仍重排下一次；`:66–70` 松手/消失能停止。`BTSpinPad.swift:540–553` moved=false 仍 commit。正式 `SiluTrainerView.swift:140–142` / `PlanThreeView.swift:126–128` 回调到两个 VM 的 adjustCurrentSolution（`:843–869` / `:1645–1672`），未按同值短路。

反证也成立：每日 VM `updateSpin:636–642` 有双轴等值 guard；`LatestPredictionScheduler`（PositionPlayViewModel:4728–4772）只有一个在途和一个最新 pending，最短启动间隔 1/15 秒，不是每个 timer 回调必跑一次完整物理。此问题是“持按边界期间的冗余”，不是已证明离页泄漏/无界堆积。主控总表宜合为一条上下游链，保留两个域的定位，不重复算两个独立优化收益。

### X02-06｜接受：同步反射/特写成本是冷准备项，不能替代稳态归因

对应 PERF-D02-002/005。`FreePlayView.swift:598–601` daily 显式 async=true；`AngleTrainingScene.swift:1401–1425` 其他配置可走同步 probe，且有 installed/pending 输入去重。`RoomReflectionProbe.swift:291–338` 的 key 不含球位/相机，命中直接返回；冷 bake `:498–546` 多次 snapshot，`:198–203` 明确等待 mipmap command 完成。

`Core/Components/BTAimCloseupHUD.swift:300–305` 的 task 直接调用 MainActor `TableFigureRenderer.closeupFelt:69–74`；后者 miss 新建 liveReference scene 并 4×MSAA snapshot（`:107–146`）。但是 `:92–102` 有完整外观/尺寸 key 命中，`:62–63,153–158` 有 8 项/24 MiB 图像成本预算。接受冷首开/换主题测试；拒绝将其叙述为每次瞄准重烘焙或常驻第二个实时球桌。两条可在一个冷流程中嵌套，不能相加重复估收益。

### X02-07｜接受：代次保护不等于停止计算，同时必须保留已有并发上界

对应 PERF-D03-001、PERF-D04A-003。抽查反解：`Core/PositionPlay/PositionPlaySolver.swift:118–140` 无取消参数；Silu VM `:750–780` 和 PlanThree VM `:1176–1210` 先计算再在提交处检查 generation。Silu `:290–311,743–799` 有串行 solveQueue、WorkItem.cancel 和代次保护；不能据“已经进入算法的工作缺少协作取消”擅自推出无界任务并行。

独立核查一条八轨图谱：`CushionEnglishAtlasViewModel.swift:377–385` 清 schedule/rerun 并失效代次，**不清 predictInFlight**；`:404–437,465–474` 在途时只保留 rerun、完成才清占用，`:448–456` 八路计算不接取消输入。报告“离页后可能保留一个在途批次”准确；不是每次离页多挂一个批次。本条未独立重审另一图谱及传统开球，不以抽查替代其原域证据。只建议测失效→worker 完成尾延迟和实际 CPU，不外推每日静止页热量。

### X02-08｜接受条件性生命周期疑点，不接受已发生泄漏/后台持续运行的升级表述

对应 PERF-D06-001/006。`Core/Components/BTFloatingIndicator.swift:245–275` 在 window 非空且 includesTabBar 时注册 15–30/preferred30 displayLink，每 tick 异步到 main；`:277–291` 对可见窗口树递归，节点还向祖先判断可见。weak target、离 window/deinit invalidate 已存在。静态代码只证明挂载条件下有周期成本，未证明每日页面上该 Probe 的实际数量、隐藏 Tab 保留状态、队列堆积或后台频率。

`Core/Scene/PocketRailInventory.swift:375–402` 在 watchesBoard 且有 resident 时启动 10 Hz Timer，empty/deinit 会停。`DrillSceneView.swift:296–300,1042–1047` 的离页 suspend 仅在 isPlaying 时暂停 SceneKit/播放，没有直接停这只 Timer。可保留“页面及 resident 仍被保留时的继续工作候选”；正常释放不成立，场景 pause 也不是 Timer 的取消证据。实测应记录对象身份、window、resident 和 timer fires；对象存在不等于内存泄漏。

## 证据口径复查

- **诊断配对：接受 PERF-D03-004。** 亲读 `Core/Physics/PerformanceProfiler.swift:56–84`，同 label 共享单个起点；两次重叠 begin 可覆盖，第一次 end 删除，另一次 end 返回 0。NSLock 只保护字典访问，不建立调用配对。`:128–138` 本地计时 measureSample 不同；均有 DEBUG/QUIET 条件，不能用此缺陷解释 Release 低帧率。亲读引擎 `EventDrivenEngine.swift:965–966,993–995,1053–1063` 的实际 begin/end 调用及 solver `:638` 的并行入口；未量化旧计时偏差。
- **历史采样：没有“无历史数据”依据，也没有设备倍率依据。** 本轮回读 E01 原 RESULTS.json 的设备、条件、动作、metrics、limits：安装源码/构建配置 unknown；有线+投屏+采样；motion-r2 为 45.782192 秒，5 次方向拖动与一次临时俯视进出，未击球；“43 FPS”是内部渲染计数观察。depth0 Fragment p95 23.273417/max 49.506584 ms 是 GPU 区间跨度，不能倒数当显示 FPS。Nominal 短段不证明不发热，CPU inclusive 样本不能相加或当百分比。
- **跨次比较：** 回读 E02 两份 2026-09-21 原报告相关段落，既有 Serious/烫手记录，也有优化 Debug -O 包约 6 杆/40 秒、GPU 只覆盖末段 10.535954 秒的记录；回读 E04 combined-summary 的 497 presents/460 exact joins 以及 GPU active union/first-to-last 不同字段。它们与 E01 日期、包、动作、窗口和指标都不一致，不支持“iPhone 快 N 倍”。没有重新导出或全量重算历史 trace。
- **资源：** 重新按 RESOURCE-INVENTORY.csv 求和得到 6158 项/8,551,601,401 源字节，其中当前 pbxproj 引用标签 3000 项/722,017,583，未引用标签 3158 项/7,829,583,818；与 SCOPE-SUPPLEMENT 一致。亲读 project.yml 的旧模型/母版/Previews 排除和 TutorialFigures 独立 folder 引用。此处是清单算术及配置复核，未重做打包引用枚举或构建；不能换称 IPA、安装占用、解码堆或 GPU 分配。MODEL-RESOURCE-METADATA 只声明 ZIP 目录/PNG header，不能从源 USDZ 的 119,558,458 字节推出运行内存；24 MiB swatch 预算也仅按图像 bytesPerRow×height 记账。
- **定位精度：** D02-001 的 profile/sampling/capacity guard 实际在 DailyClothSupportExperiment:133–137，:138–147 是其他冲突/SHA 校验；D04B-001 指每日等值 guard 应用 PositionPlayViewModel:637 而非 :640。机制不受影响，汇总时可修正导航行号。

## 最先测什么与去重要求

建议以下顺序是验证顺序，不是已测收益排名：

1. 同包两设备先验证实际渲染链/像素/帧率目标，再做每日 3D 静止与手动调方向；分 input、worker、apply、真实 present，避免先测错 pocket 分支。
2. P01 临时俯视进入/保持/变化/退出；以当前 merged renderer 数与实际呈现事件建基线，不以旧 snapshot UI 断言代替。
3. 场景瞄准同一段输入同时分段观察 saveDraft 与节点创建；短草稿和长草稿对照。
4. 冷首入/重入、特写关闭→开启/缓存命中、换主题分别记录；反射和特写父子时间避免重复相加。
5. 思路/打三触边持按与立即松手对照，记录回调、submit、实际 solve 次数；D01-001/D04B-001 合并一条触发链。
6. 图谱/反解实际开算后离页，测 worker 尾延迟；同时复核单飞/串行保护是否如静态逻辑执行。
7. 有/无 rail resident 及 Probe 的页面保留/释放对照；记录实际挂载，之后才决定生命周期优化优先级。

其余发现本轮未独立验真，不因 X02 未反对就视为全部接受。报告不产生任何新的测试通过、耗时收益或热归因；上述一处测试论据修正已反馈主控，由主控独立核验和回填。
