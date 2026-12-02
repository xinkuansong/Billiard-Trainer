# W6 只读预核（尚未开工）

2026-11-30。W3等待复验期间定位后续验收入口，不表示W6实施或通过。34条范围、同一最终源码和设备矩阵仍按v79.2 §6–7执行。

- E01/E02/E03已有正式首页检索进入的`PaletteCameraModesUITests.testCueObservationAngleDynamic/SeparationAtlas/CushionAtlas`：临时2D撤最后目标、母球观察、重进与冷启动分别断言；图谱默认盘和记忆盘不能混为一谈。对应宿主在`CameraSurfaceTests`的五个`testCueOnly…Observation`及图谱参数保持方法。须在最终源码重跑，不引用旧任务结果充数。
- E04/E05已有`testAuthoredTeachingPagesUseP01WithTheirOwnObservationReferences`和`testP01AngleQuizObservesVisibleBallsWithoutUsingTheAnswer`宿主断言；前者明确容错角用目标球位置/袋口观察、母球隐藏且第一人称不可用。仍需分别正式UI，不能用该混合方法代替逐页入口。
- E05/E06真实答题入口可复用`SceneTrainingRulesUITests.testAngle2D/3D`与`testAimPoint2D/3D`；最终选择须重读实际helper，确认题面/答案和视图断言。
- E07发现锚点需要进一步核对：当前生产`DrillSceneView`只有两处直接消费，`DrillDetailView.ballTable`与`DrillRecordView.ballTableSection`。历史`TrainingDetailView.drillCard`显示缩略图/组次/成绩，`navigateToSource`可跳动作库原动作；没有第三个内嵌Scene调用。原方案所称“历史内嵌演示”不能按文字凭空造测试或新增功能；W6仍保留历史入口核验，实查其原内容/跳转，记录实际链路差异。
- E07现有`DrillSceneThreeBeatUITests.testActiveTrainingBallTableUsesSameHUD`含条件进入且未强制实际播放，不足以证明训练内嵌演示完整流程。详情可复用真实搜索和播放/暂停入口；训练应补确定性展开球台及播放/停止断言；历史按上条先核真实入口，不用详情结果代替。
- E08照片确认后的A07已有W2证据，确认前校准仍独立保留。E09模板编辑须保持`isTemplateEditor`身份；E10 Batch固定2D及E11阅读/离线/E12退役导航以实际消费者核验，不增加无关击球能力。

小屏最低系统、iPad横竖/窗口变化、三事件连续录像与真机体验尚未执行。模拟器通过、原图目视和真机/用户认可分列；截图不能证明过渡连续性。

W5等待期间进一步只读核查：PocketToleranceUITests.testProductionEntrySelectionDragAndBothViews走既有深链，不能直接充作首页入口；须补正式入口到对象观察的操作。DrillSceneThreeBeatUITests.testActiveTrainingBallTableUsesSameHUD所有添加/选动作/展开均有if，尚无必达播放断言，W6应新增严格方法，保留旧方法。现有成功UI附件不自动含视频，W3/r9无mp4、W4/r3仅失败Silu的自动录像；因此仍需三事件主动连续录屏，不能把截图或失败视频冒充完成。负向候选还有PocketLeatherFlowUITests.testSavePhotoFormationStaysOnConfirmPage、DailyStandardQuizEditorUITests.testBatchAimRulerAndSelectRerecordWithoutSaving、CustomFormationUITests.testCopyBuiltInFormationOpensEditablePersonalTemplate；使用前再核该方法真正覆盖的场景。

连续录像备选执行：最终固定源为三类事件各运行真实UI击球；Mac mini只录本任务受管UDID的simctl视频，若需跨自动收尾保留，按protect→终态停止录像→回传逐文件哈希→unprotect/retire/cleanup闭环。视频单独证据路径，不在manifest生成后改写已封存原件。记录实际时钟与原图时间对照，不能用相机按钮操作冒充普通杆事件。

补充只读核实：E11球感阅读`BallFeelView.perspectiveCanvas`只显示`BallFeelPerspectiveRenderer.snapshot()`缓存UIImage，离屏SCNRenderer使用plainLegacy及独立相机；不是交互击球消费者。`DrillStaticPreview.Options.thumbnail`为离线缩略图固定俯视，detail另保留动态视角，不能混称离线也接普通杆。E12具体退役路由为`AngleTrainingRoute.freePlay`→ContentUnavailableView；`shotSimulation`仍映射PositionPlayComposer，不可误判同为退役。E07现有历史测试`V54ScheduleUITests.testHistoryKeepsFrozenSourceWhenLiveSourceDisappears`覆盖计划来源可用/删除，不覆盖libraryDrill来源跳转，仍需按该真实sourceKind补测。

W5侧看失败追查中的新增风险（尚未判全部页必现）：SpatialQuiz安装题目时saveDraft排队→相机锁→入场请求拒绝，r6按当前question ID等待解锁补入场。继续只读追到分离角/两球/三球/K球/翻袋/解球/防守七个VM的installQuestion也在requestPlayerView之前调用save()，save可经TrainingPracticeWriteQueue并更新p01ShotFrozen；须在W6以真实Local repository的UI首次进入与设置取消/恢复核当前P01 state.view，不能只用内存假repository或lastAimView。准度安装未在该位置同步save，仍保留入口验证；不能根据结构相似就宣称已失败。若复现，按共享入场/解锁机制修复并重跑原页面普通杆与保存归属，不新增历史写入或改变全桌调向合同。

E07进一步核实：已有更严格正式入口方法`P13_15_EmbeddedTableUITests.testTrainingRecordEmbeddedTableWithoutSaving`（S2_ShotPagesLayoutUITests.swift:1739）确实从训练首页自由训练→真实动作选择→单项视图→内嵌球桌→2D/3D，优先复用其路径补真实播放/杆边界暂停，勿沿用弱DrillSceneThreeBeat旧方法。`V54HistorySourceFixtureHost`是独立NavigationStack，不展示MainTabView，直接增加libraryDrill种类也不能证明跳回动作库的导航可见；历史验证应走真实MainTab路由（如扩展TrainingHomeView显式DEBUG内存fixture并从历史列表进入，或实际完成训练），不能仅观察router字段冒充页面到达。E11 `P11_ReadingTableUITests`已有正式基础卡导航的reading索引4，但默认跑9篇，后续可加只测球感的入口，避免额外内容回归。以上仍为只读准备，尚无W6通过声明。

当前候选方法盘点（不代表执行）：`prior-method-inventory.json`合并W1 r5/W1C r3/W2 r7/W3 r9/W4 r3及W5 r7候选，共203个不同方法（164宿主、39UI）。W1类选择器由真实日志方法展开，后续仍逐项按xcresult核实际命中；W5 r7未通过前不把候选并入已验。E01–E12补充与尺寸矩阵另列，不能用203总数代替其缺口。

补充入口纠偏（W5 r7等待期间只读核验）：
- E09 `CustomFormationUITests.testCopyBuiltInFormationOpensEditablePersonalTemplate`实际调用`launch()`，默认direct=true，是自定义球形深链并使用随机owner；此前把它称为正式首页入口不准确。W6应另加formal路径版本，保留编辑身份/15球/返回断言。
- E08 `-extract.confirmDemo`明确跳过选图/校准/标球，没有UIImage，不能靠“返回上一步”充作校准验收。可用正式首页进入选图态、真实确认页保存/取消，加校准VM的图像/角点/标球负向合同；若需要真实UI标定，则另提供仅测试图像夹具，不伪称拍摄硬件已验。
- E07真实历史列表使用`HistoryCalendarView`→`HistorySummaryRow`的`history.drill`按钮→`TrainingDetailView`，来源按钮AX为`trainingDetail.sourceBreadcrumb`，libraryDrill分支跳MainTab动作库导航。不能使用独立fixture host验证跨Tab可见页面。
- 视频进袋可复用扎杆真实UI；现有空间自由UI也是进袋盘，不能把其截图配上宿主首库时间。首库应复用宿主cue=(-0.5,surface+R,0)、target=(0.2,surface+R,0)、yaw=0、speed=0.8、zero spin/elevation；目标先停复用已通过宿主的同输入（cue=(0,surface+R,0.35)、target=(0,surface+R,-0.1)、yaw=atan2(-1,0.1)、speed=0.6、zero spin/elevation）。需以测试入口设置盘面后真实按钮出杆，并保存同一UI杆的事件/应用时钟，不能借用不同宿主盘面的时间日志。

## W6开工

W5 r7 34/34并完成原件/图核验后启动。r1 FIFO729以8类真实Local repository入场和新空间线实际网格断言建立基线（9方法），冻结commit08a7c4ddfb9cf111161b39ce888595336b0dab66。当前源码另包含用户悬空线反馈修正候选，未混入已排队r1；详CLOTH-LINES。原生待验。
