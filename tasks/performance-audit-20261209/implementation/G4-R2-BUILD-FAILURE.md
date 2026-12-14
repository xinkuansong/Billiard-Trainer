# G4 Release r2 构建失败记录

2026-12-09；作业 `perf-wave1-release-20261209-r2`，冻结快照 `79153f2a2a2e0b7e5c3f10a36a4690d66f50b8e90bd80f8dcc64a4acdb708ea8`。App 编译失败，测试执行 0 项，没有性能样本；原始 evidence 已 fetch / complete 校验归档。

去重编译错误 50 条，主要缺失 DailyTableOrientation 与 DailyLayoutProbe，另有随其出现的 SwiftUI type-check 错误。任务最小宿主替换了整个 CuePhysApp.swift；原文件中还有其它生产消费者使用的类型。现正核对并只修订隔离宿主，正式生产和冻结 r2 均保持不动。下一轮必须新身份重新构建，不能将本轮计为 Release 通过。

```text
CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift:768:39: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift:733:25: error: the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions
CuePhys/Features/AngleTraining/Views/AimPointTrainingView.swift:222:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Views/AimingCorrectionView.swift:30:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Views/AimingMethodsView.swift:36:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Views/AimingPrincipleView.swift:31:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Core/Scene/AngleSceneView.swift:171:9: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:357:9: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1179:16: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1180:30: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1183:38: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1184:78: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1191:17: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1216:16: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1220:30: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1223:41: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleSceneView.swift:1224:17: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleTrainingScene.swift:506:13: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Scene/AngleTrainingScene.swift:1433:9: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Core/Components/BTTeachingTablePage.swift:437:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Core/Components/BTTeachingTablePage.swift:407:25: error: the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions
CuePhys/Features/BallExtraction/Views/BallExtractionView.swift:61:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Views/BallFeelView.swift:29:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/BatchDrillStudio/BatchAuthoringView.swift:340:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/BatchDrillStudio/BatchBallExtractionView.swift:59:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Views/ContactPointTableView.swift:63:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:52:16: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:55:17: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:56:31: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:57:31: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:58:37: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:59:35: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:60:36: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:61:40: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:62:37: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/PositionPlay/Views/DailyHUDPanel.swift:70:13: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift:132:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/Training/Views/DrillRecordView.swift:87:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/PositionPlay/Views/FreePlayView.swift:543:17: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/PositionPlay/Views/FreePlayView.swift:516:9: error: the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions
CuePhys/Features/PositionPlay/Views/FreePlayView.swift:3145:17: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift:75:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/App/MainTabView.swift:203:9: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/AngleTraining/Views/SceneAimingView.swift:116:17: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Views/SceneAimingView.swift:74:25: error: the compiler is unable to type-check this expression in reasonable time; try breaking up the expression into distinct sub-expressions
CuePhys/Features/AngleTraining/Views/SpinAndEnglishView.swift:36:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Core/Scene/TableModelLoader.swift:624:9: error: cannot find 'DailyLayoutProbe' in scope
CuePhys/Features/AngleTraining/Theory/TheoryT01View.swift:62:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Theory/TheoryT02View.swift:50:23: error: cannot find 'DailyTableOrientation' in scope
CuePhys/Features/AngleTraining/Theory/TheoryT03View.swift:65:23: error: cannot find 'DailyTableOrientation' in scope
```

## 修订准备（尚未重建）

已在可变任务源保留原 c9a App 文件 233–509 行完整共享类型，逐字 SHA `ec6ac200fd54259e355fe17d4d3ec134c20aaebd6a4d288d476e5bfb5b30b476`，最小 Color.clear 启动不变；没有恢复真实账号、通知或后台 bootstrap。修订宿主 SHA `63b1cb29be78f50794c5ad0a2b3594f1d1b882049046bb05854d320635f74e53`。prepare/verify 同步要求此段完整保留并检查 Release probe 原守卫。根已运行静态验证，7 段原算法、9 项依赖、12 生产文件均符合；仍需新快照实际编译验证全部级联错误消失。补丁与完整诊断在 output/performance-wave1-20261209/g4-release/ 的 G4-*HOST* / G4-*host* 文件。
