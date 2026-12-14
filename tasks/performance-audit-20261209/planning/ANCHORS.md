# 源码与规范锚点总索引

2026-12-09；仅静态重读与身份核验，不代表运行验证。完整符号/行段/SHA及审阅者信息见 [P0](P0-ANCHORS.json)、[P1](P1-ANCHORS.json)、[P2](P2-ANCHORS.json)、[P3](P3-ANCHORS.json)。同一文件可有多个不同路径锚点，不去重成虚假的整文件逐行复审。

下表合并显示同文件的已读片段；行号按冻结当前源码。实施前复核漂移。方案附件锚点用于审阅溯源，不计生产源码数量。

| 文件 | 已读行段（域） | SHA-256前缀 |
|---|---|---|
| [.cursor/skills/issue-collection-restructure/SKILL.md](</Users/song/projects/13.billiard_trainer/.cursor/skills/issue-collection-restructure/SKILL.md:1>) | 1–58 (P1) | `722bc6b1e73f` |
| [CuePhys.xcodeproj/xcshareddata/xcschemes/CuePhys.xcscheme](</Users/song/projects/13.billiard_trainer/CuePhys.xcodeproj/xcshareddata/xcschemes/CuePhys.xcscheme:58>) | 58–90 (P0) | `df9eecdc3c3b` |
| [CuePhys/App/MainTabView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/App/MainTabView.swift:78>) | 78–86 (P1) | `dc2b44d6e9a6` |
| [CuePhys/Core/Audio/ShotAudioScheduler.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotAudioScheduler.swift:16>) | 16–61 (P2)；64–113 (P2)；129–213 (P2)；240–254 (P2) | `42242f4a02f3` |
| [CuePhys/Core/Audio/ShotSound.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSound.swift:14>) | 14–66 (P2)；27–36 (P3)；55–63 (P3) | `5f39fcb747bf` |
| [CuePhys/Core/Audio/ShotSoundBank.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Audio/ShotSoundBank.swift:45>) | 45–69 (P3)；94–127 (P3)；193–242 (P3)；292–315 (P3)；329–373 (P3) | `ae378ab5832d` |
| [CuePhys/Core/Components/BTAimCloseupHUD.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTAimCloseupHUD.swift:296>) | 296–305 (P1) | `6d28ef696a51` |
| [CuePhys/Core/Components/BTFloatingIndicator.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTFloatingIndicator.swift:230>) | 230–300 (P1)；97–106 (P1) | `87ed8b4299af` |
| [CuePhys/Core/Components/BTHoldRepeatButton.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTHoldRepeatButton.swift:39>) | 39–68 (P0)；31–70 (P1) | `9594dc0ba138` |
| [CuePhys/Core/Components/BTSetInputGrid.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSetInputGrid.swift:120>) | 120–122 (P3)；188–205 (P3)；382–386 (P3)；516–551 (P3)；819–873 (P3)；878–935 (P3) | `2b8e1e73b752` |
| [CuePhys/Core/Components/BTShareCard.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTShareCard.swift:6>) | 6–38 (P3) | `58537d9918a3` |
| [CuePhys/Core/Components/BTSpinPad.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTSpinPad.swift:526>) | 526–553 (P1)；64–94 (P1)；132–140 (P1)；829–841 (P1) | `dbd7a3443845` |
| [CuePhys/Core/Components/BTTeachingTablePage.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/BTTeachingTablePage.swift:1074>) | 1074–1097 (P1)；952–970 (P1) | `60e77fb7b06c` |
| [CuePhys/Core/Components/ShareCardImageRenderer.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Components/ShareCardImageRenderer.swift:12>) | 12–56 (P3) | `6f6f16010c78` |
| [CuePhys/Core/Media/SequenceVideoExporter.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Media/SequenceVideoExporter.swift:289>) | 289–306 (P0) | `ec1e1be0b17b` |
| [CuePhys/Core/Media/VideoWriter.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Media/VideoWriter.swift:62>) | 62–104 (P0) | `eef94b403e7b` |
| [CuePhys/Core/Physics/EventDrivenEngine.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Physics/EventDrivenEngine.swift:24>) | 24–68 (P2) | `f1ee4ab0ef3d` |
| [CuePhys/Core/Physics/PerformanceProfiler.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Physics/PerformanceProfiler.swift:55>) | 55–118 (P0) | `f116b264eece` |
| [CuePhys/Core/Physics/ShotPredictor.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Physics/ShotPredictor.swift:90>) | 90–157 (P0)；211–252 (P2)；418–539 (P2)；1850–1962 (P2) | `26cf951ac696` |
| [CuePhys/Core/Physics/TrajectoryPlayback.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Physics/TrajectoryPlayback.swift:368>) | 368–386 (P0)；34–50 (P2)；368–386 (P2) | `e59625d0cfd6` |
| [CuePhys/Core/Physics/TrajectoryRecorder.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Physics/TrajectoryRecorder.swift:305>) | 305–328 (P0)；1239–1306 (P2) | `511525e2805f` |
| [CuePhys/Core/PositionPlay/DirectPotBankFallback.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/PositionPlay/DirectPotBankFallback.swift:26>) | 26–44 (P2)；121–147 (P2) | `13d15844faea` |
| [CuePhys/Core/PositionPlay/PositionPlayModels.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/PositionPlay/PositionPlayModels.swift:52>) | 52–58 (P1)；90–130 (P1) | `7e3149d93d0c` |
| [CuePhys/Core/PositionPlay/PositionPlayShotSolver.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/PositionPlay/PositionPlayShotSolver.swift:65>) | 65–115 (P2) | `888ee2db7cbc` |
| [CuePhys/Core/PositionPlay/PositionPlaySolver.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/PositionPlay/PositionPlaySolver.swift:118>) | 118–194 (P2)；414–475 (P2)；595–660 (P2) | `0e45bf89c879` |
| [CuePhys/Core/PositionPlay/PositionPlaySolverModels.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/PositionPlay/PositionPlaySolverModels.swift:88>) | 88–118 (P1) | `83e34542a37c` |
| [CuePhys/Core/Rack/BreakFlowRunner.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Rack/BreakFlowRunner.swift:429>) | 429–440 (P2)；650–662 (P2) | `e886af930cfb` |
| [CuePhys/Core/Rack/BreakSimulator.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Rack/BreakSimulator.swift:53>) | 53–80 (P2) | `8f7c136f22dc` |
| [CuePhys/Core/Scene/AngleSceneView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/AngleSceneView.swift:274>) | 274–283 (P1)；469–526 (P1) | `878e1bab35b8` |
| [CuePhys/Core/Scene/AngleTrainingScene.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/AngleTrainingScene.swift:185>) | 185–196 (P1)；912–933 (P1)；269–282 (P1)；1597–1630 (P1)；1631–1710 (P1)；1147–1158 (P1)；1403–1427 (P1) | `a179ae1acc3e` |
| [CuePhys/Core/Scene/CameraRig.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/CameraRig.swift:55>) | 55–92 (P1)；138–164 (P1)；2892–2908 (P1) | `6a58239bc1eb` |
| [CuePhys/Core/Scene/ClothAppearance.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/ClothAppearance.swift:70>) | 70–84 (P1) | `864c7bb78d8c` |
| [CuePhys/Core/Scene/ClothSpecularLTC.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/ClothSpecularLTC.swift:82>) | 82–92 (P1)；123–138 (P1) | `012e4f12ae80` |
| [CuePhys/Core/Scene/CueStick.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/CueStick.swift:666>) | 666–674 (P1)；816–839 (P1) | `eea453654784` |
| [CuePhys/Core/Scene/DrillSceneView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/DrillSceneView.swift:296>) | 296–302 (P1)；1041–1048 (P1)；111–119 (P1)；929–946 (P1) | `d3510b3b4a1e` |
| [CuePhys/Core/Scene/MobileReferenceLighting.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/MobileReferenceLighting.swift:283>) | 283–307 (P1)；428–440 (P1)；458–495 (P1) | `1eabe842ab0a` |
| [CuePhys/Core/Scene/P01CameraMotion.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/P01CameraMotion.swift:347>) | 347–374 (P1)；398–425 (P1)；796–817 (P1)；488–529 (P1)；1058–1067 (P1) | `6745cbfaea93` |
| [CuePhys/Core/Scene/PocketRailInventory.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/PocketRailInventory.swift:375>) | 375–402 (P1)；431–451 (P1) | `18b6ccbdacaf` |
| [CuePhys/Core/Scene/RoomReflectionProbe.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/RoomReflectionProbe.swift:291>) | 291–344 (P1)；358–397 (P1) | `a5ecd4e133da` |
| [CuePhys/Core/Scene/StaticClothIrradiance.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/StaticClothIrradiance.swift:43>) | 43–64 (P1) | `d5da3e35434c` |
| [CuePhys/Core/Scene/TableFigureRenderer.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/TableFigureRenderer.swift:62>) | 62–74 (P1)；85–113 (P1)；140–161 (P1) | `61c9e46564b1` |
| [CuePhys/Core/Scene/TableModelLoader.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/TableModelLoader.swift:609>) | 609–646 (P1)；663–696 (P3) | `3a2f04403d95` |
| [CuePhys/Core/Scene/TrajectoryRenderer.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Scene/TrajectoryRenderer.swift:18>) | 18–77 (P0)；190–222 (P0) | `4258dc35ee3e` |
| [CuePhys/Core/Training/TrainingBankStore.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingBankStore.swift:6>) | 6–35 (P3) | `206ea1be7e38` |
| [CuePhys/Core/Training/TrainingCheckpointStore.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingCheckpointStore.swift:7>) | 7–68 (P0)；6–32 (P3)；34–74 (P3)；116–174 (P3) | `64fa1deced83` |
| [CuePhys/Core/Training/TrainingQuestionBank.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingQuestionBank.swift:296>) | 296–356 (P2) | `5331de36de5c` |
| [CuePhys/Core/Training/TrainingQuotaLedger.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Core/Training/TrainingQuotaLedger.swift:3>) | 3–20 (P3)；59–107 (P3) | `89d9075163b7` |
| [CuePhys/Data/Models/SyncPendingItem.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Models/SyncPendingItem.swift:4>) | 4–35 (P3) | `8453ac29da82` |
| [CuePhys/Data/Repositories/Local/LocalAngleTestRepository.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Repositories/Local/LocalAngleTestRepository.swift:74>) | 74–80 (P3) | `29050b6df606` |
| [CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Repositories/Local/LocalBankPracticeRepository.swift:4>) | 4–12 (P3)；113–131 (P3) | `f2f9e901aa2f` |
| [CuePhys/Data/Services/APIClient.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/APIClient.swift:114>) | 114–119 (P3)；240–248 (P3) | `359753976660` |
| [CuePhys/Data/Services/AvatarStore.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/AvatarStore.swift:34>) | 34–56 (P3)；63–86 (P3)；275–305 (P3) | `33be6be98a5a` |
| [CuePhys/Data/Services/BackendSyncService.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/BackendSyncService.swift:357>) | 357–368 (P3)；110–151 (P3)；181–205 (P3)；332–352 (P3) | `6bfa8b6b911b` |
| [CuePhys/Data/Services/CustomFormationStore.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/CustomFormationStore.swift:110>) | 110–140 (P3)；151–200 (P3)；233–297 (P3) | `020b70c88473` |
| [CuePhys/Data/Services/CustomFormationSyncService.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/CustomFormationSyncService.swift:39>) | 39–84 (P3) | `79398b1a621e` |
| [CuePhys/Data/Services/DrillContentService.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/DrillContentService.swift:538>) | 538–560 (P3) | `4b77ded4a3f4` |
| [CuePhys/Data/Services/DrillTrainingPlanService.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/DrillTrainingPlanService.swift:21>) | 21–40 (P3) | `eaadba341871` |
| [CuePhys/Data/Services/OwnerTransferService.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/OwnerTransferService.swift:60>) | 60–105 (P3)；137–174 (P3)；240–293 (P3) | `4deedd82c618` |
| [CuePhys/Data/Services/PlanContentService.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/PlanContentService.swift:328>) | 328–345 (P3) | `cb06e7380c05` |
| [CuePhys/Data/Services/SyncQueueManager.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncQueueManager.swift:108>) | 108–179 (P3)；191–255 (P3)；261–285 (P3) | `2afacbe81eec` |
| [CuePhys/Data/Services/SyncRestoreService.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreService.swift:159>) | 159–178 (P3)；6–26 (P3)；190–211 (P3) | `3a90642a17f1` |
| [CuePhys/Data/Services/SyncRestoreWorker.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/SyncRestoreWorker.swift:10>) | 10–13 (P3)；191–199 (P3) | `e97ab4bd0ad4` |
| [CuePhys/Data/Services/TodayTrainingScheduleService.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TodayTrainingScheduleService.swift:202>) | 202–227 (P3)；411–414 (P3)；436–490 (P3)；493–501 (P3)；240–280 (P3)；532–558 (P3) | `a44855e009a9` |
| [CuePhys/Data/Services/TrainingHistoryRead.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingHistoryRead.swift:66>) | 66–89 (P3)；110–132 (P3) | `50959fbb894e` |
| [CuePhys/Data/Services/TrainingReadCache.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingReadCache.swift:17>) | 17–23 (P3)；102–143 (P3)；161–175 (P3) | `9f0298b534c8` |
| [CuePhys/Data/Services/TrainingReadContract.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Data/Services/TrainingReadContract.swift:114>) | 114–134 (P3) | `c34fd9f693e4` |
| [CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift:685>) | 685–707 (P2)；685–707 (P3)；778–800 (P3) | `7537b19c052f` |
| [CuePhys/Features/AngleTraining/AtlasSpinTrackSelection.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/AtlasSpinTrackSelection.swift:59>) | 59–120 (P2) | `c61fd69993da` |
| [CuePhys/Features/AngleTraining/BankKickDifficulty.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/BankKickDifficulty.swift:557>) | 557–602 (P2)；655–677 (P2)；883–901 (P2) | `87792e1188a0` |
| [CuePhys/Features/AngleTraining/ViewModels/BankShotViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/ViewModels/BankShotViewModel.swift:926>) | 926–944 (P0)；1445–1457 (P2) | `7dd933ec849d` |
| [CuePhys/Features/AngleTraining/ViewModels/CushionEnglishAtlasViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/ViewModels/CushionEnglishAtlasViewModel.swift:377>) | 377–385 (P2)；440–488 (P2) | `9daee042f451` |
| [CuePhys/Features/AngleTraining/ViewModels/DiamondSystemViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/ViewModels/DiamondSystemViewModel.swift:843>) | 843–865 (P0)；1330–1342 (P2) | `3806a0b201b7` |
| [CuePhys/Features/AngleTraining/ViewModels/SeparationAngleAtlasViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/ViewModels/SeparationAngleAtlasViewModel.swift:363>) | 363–371 (P2)；419–468 (P2) | `41567b67f2fd` |
| [CuePhys/Features/AngleTraining/ViewModels/TeachingTableHost.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/ViewModels/TeachingTableHost.swift:143>) | 143–162 (P0) | `48487fcb4f9c` |
| [CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/Views/AimPointSceneTrainingView.swift:456>) | 456–518 (P0)；604–607 (P0)；143–151 (P1)；1067–1083 (P1) | `8215854c93f8` |
| [CuePhys/Features/AngleTraining/Views/AimPointTrainingView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/Views/AimPointTrainingView.swift:176>) | 176–183 (P3) | `13308605e538` |
| [CuePhys/Features/AngleTraining/Views/SceneAimingView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/AngleTraining/Views/SceneAimingView.swift:156>) | 156–168 (P1)；409–426 (P1) | `b6f6e9f91bfa` |
| [CuePhys/Features/BallExtraction/Views/BallExtractionView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/BallExtraction/Views/BallExtractionView.swift:763>) | 763–789 (P3) | `0849650ad400` |
| [CuePhys/Features/BankPractice/BankPracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/BankPractice/BankPracticeViewModel.swift:555>) | 555–571 (P2)；222–262 (P3) | `b3b0acffc546` |
| [CuePhys/Features/BatchDrillStudio/BatchAuthoringView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/BatchDrillStudio/BatchAuthoringView.swift:552>) | 552–574 (P1)；925–940 (P1) | `a86b2106607e` |
| [CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/CustomFormationPractice/CustomFormationPracticeView.swift:407>) | 407–450 (P0) | `463dc12c8db1` |
| [CuePhys/Features/CustomFormationPractice/CustomFormationSession.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/CustomFormationPractice/CustomFormationSession.swift:717>) | 717–805 (P0)；484–501 (P0)；585–603 (P0) | `2f4268394d03` |
| [CuePhys/Features/DefensePractice/DefenseAttackAssessment.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/DefensePractice/DefenseAttackAssessment.swift:73>) | 73–145 (P2)；300–314 (P2) | `ffc21f6bdfc3` |
| [CuePhys/Features/DefensePractice/DefensePracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/DefensePractice/DefensePracticeViewModel.swift:568>) | 568–584 (P2) | `1afbe6719680` |
| [CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/DrillLibrary/Views/DrillTutorialView.swift:7>) | 7–18 (P3)；34–69 (P3)；95–138 (P3)；313–327 (P3)；482–498 (P3)；841–855 (P3) | `6272cd91104c` |
| [CuePhys/Features/History/Views/TrainingDataEditorView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDataEditorView.swift:55>) | 55–87 (P3)；115–126 (P3)；181–235 (P3) | `8bf3a99115c8` |
| [CuePhys/Features/History/Views/TrainingDetailView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/History/Views/TrainingDetailView.swift:279>) | 279–301 (P3)；124–135 (P3)；480–504 (P3)；525–537 (P3) | `684497f47663` |
| [CuePhys/Features/KBallPractice/KBallPracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/KBallPractice/KBallPracticeViewModel.swift:529>) | 529–545 (P2) | `b8f517758be1` |
| [CuePhys/Features/KickPractice/KickPracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/KickPractice/KickPracticeViewModel.swift:529>) | 529–545 (P2) | `e5f60f25ccf0` |
| [CuePhys/Features/MultiBallPractice/MultiBallBank.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/MultiBallPractice/MultiBallBank.swift:92>) | 92–130 (P3) | `a7f54625ec7c` |
| [CuePhys/Features/PositionPlay/ViewModels/PlanThreeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/PositionPlay/ViewModels/PlanThreeViewModel.swift:1645>) | 1645–1687 (P1)；330–353 (P1)；1112–1124 (P1)；1176–1218 (P2) | `98bfe9d7bcc3` |
| [CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift:725>) | 725–774 (P0)；916–922 (P0)；1973–2109 (P0)；2396–2503 (P0)；2657–2745 (P0)；636–645 (P1)；3930–3979 (P2)；4173–4207 (P2)；4247–4278 (P2) | `eb2aebd5446d` |
| [CuePhys/Features/PositionPlay/ViewModels/SiluTrainerViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/PositionPlay/ViewModels/SiluTrainerViewModel.swift:843>) | 843–883 (P1)；88–110 (P1)；404–412 (P1)；750–780 (P2) | `498358a92370` |
| [CuePhys/Features/PositionPlay/Views/FreePlayView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/PositionPlay/Views/FreePlayView.swift:623>) | 623–637 (P0)；1044–1053 (P0)；593–614 (P1)；930–949 (P1)；2030–2056 (P1) | `5d8dabdd7d10` |
| [CuePhys/Features/PositionPlay/Views/PlanThreeView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/PositionPlay/Views/PlanThreeView.swift:79>) | 79–95 (P1)；126–130 (P1) | `e7882a3327cf` |
| [CuePhys/Features/PositionPlay/Views/PositionPlayComposerView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/PositionPlay/Views/PositionPlayComposerView.swift:25>) | 25–90 (P0) | `88384082583f` |
| [CuePhys/Features/PositionPlay/Views/SiluTrainerView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/PositionPlay/Views/SiluTrainerView.swift:93>) | 93–109 (P1)；138–144 (P1) | `05c6f613d912` |
| [CuePhys/Features/Profile/Views/AvatarCropView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/AvatarCropView.swift:9>) | 9–42 (P3) | `d96ffd2e6169` |
| [CuePhys/Features/Profile/Views/PersonalInfoView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/PersonalInfoView.swift:402>) | 402–411 (P3) | `0de8a4815e31` |
| [CuePhys/Features/Profile/Views/TrainingGoalView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Profile/Views/TrainingGoalView.swift:21>) | 21–33 (P3)；88–108 (P3)；237–258 (P3) | `c88a0c8df455` |
| [CuePhys/Features/SeparationPractice/SeparationPracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/SeparationPractice/SeparationPracticeViewModel.swift:596>) | 596–612 (P2)；487–529 (P2)；530–551 (P2) | `4a1f53ca4374` |
| [CuePhys/Features/SeparationPractice/SeparationQuestionGenerator.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/SeparationPractice/SeparationQuestionGenerator.swift:98>) | 98–125 (P2)；234–297 (P2) | `c76c0268ce59` |
| [CuePhys/Features/SeparationPractice/SeparationTrajectoryScore.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/SeparationPractice/SeparationTrajectoryScore.swift:75>) | 75–139 (P2)；189–208 (P2) | `2e69519bc7b6` |
| [CuePhys/Features/SpatialPractice/SpatialPracticeArchive.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/SpatialPractice/SpatialPracticeArchive.swift:79>) | 79–112 (P3) | `8eaab548bb80` |
| [CuePhys/Features/SpatialPractice/SpatialPracticeRecord.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/SpatialPractice/SpatialPracticeRecord.swift:196>) | 196–260 (P2) | `aef68462e490` |
| [CuePhys/Features/SpatialPractice/SpatialPracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/SpatialPractice/SpatialPracticeViewModel.swift:390>) | 390–455 (P2) | `5054c2c7bd9a` |
| [CuePhys/Features/ThreeBallPractice/ThreeBallPracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/ThreeBallPractice/ThreeBallPracticeViewModel.swift:595>) | 595–611 (P2) | `36824fecdf37` |
| [CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift:615>) | 615–641 (P3)；817–828 (P3)；955–979 (P3)；1137–1148 (P3) | `24649c00023e` |
| [CuePhys/Features/Training/ViewModels/TrainingHomeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/ViewModels/TrainingHomeViewModel.swift:568>) | 568–582 (P3) | `ddf959471f08` |
| [CuePhys/Features/Training/Views/ActiveTrainingView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/ActiveTrainingView.swift:67>) | 67–71 (P1)；543–568 (P3) | `1cfddfa7eb44` |
| [CuePhys/Features/Training/Views/DailyClearanceAnimatedLabel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/DailyClearanceAnimatedLabel.swift:91>) | 91–126 (P0) | `905873c4b078` |
| [CuePhys/Features/Training/Views/DailyClearanceButtonMotion.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/DailyClearanceButtonMotion.swift:67>) | 67–126 (P0) | `ba506df6f9f0` |
| [CuePhys/Features/Training/Views/PlanListView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/PlanListView.swift:31>) | 31–43 (P3)；231–242 (P3) | `d74f11e1e383` |
| [CuePhys/Features/Training/Views/TrainingHomeView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/TrainingHomeView.swift:164>) | 164–169 (P1) | `60474ea5a554` |
| [CuePhys/Features/Training/Views/TrainingShareView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/TrainingShareView.swift:228>) | 228–277 (P3) | `a7f219d20bb5` |
| [CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/Training/Views/Utilities/TrainingNotesView.swift:5>) | 5–28 (P3)；41–100 (P3)；139–158 (P3)；193–220 (P3)；235–270 (P3) | `6515adc31667` |
| [CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift:623>) | 623–639 (P2)；513–542 (P2)；557–578 (P2) | `21c73db5125b` |
| [CuePhys/Features/TwoBallPractice/TwoBallQuestionPreparer.swift](</Users/song/projects/13.billiard_trainer/CuePhys/Features/TwoBallPractice/TwoBallQuestionPreparer.swift:55>) | 55–99 (P2)；208–242 (P2) | `ebf33aba1167` |
| [CuePhysTests/CustomFormationSyncTests.swift](</Users/song/projects/13.billiard_trainer/CuePhysTests/CustomFormationSyncTests.swift:33>) | 33–59 (P3)；88–100 (P3) | `a68a876cab0a` |
| [CuePhysTests/PositionPlayFreeAimTests.swift](</Users/song/projects/13.billiard_trainer/CuePhysTests/PositionPlayFreeAimTests.swift:3298>) | 3298–3338 (P0) | `f395c33e010f` |
| [CuePhysTests/SeparationAngleAtlasTests.swift](</Users/song/projects/13.billiard_trainer/CuePhysTests/SeparationAngleAtlasTests.swift:1230>) | 1230–1269 (P2) | `80732eb99890` |
| [CuePhysTests/ShareCardImageRendererTests.swift](</Users/song/projects/13.billiard_trainer/CuePhysTests/ShareCardImageRendererTests.swift:129>) | 129–161 (P3) | `668ab58f6b7b` |
| [CuePhysTests/TrajectoryRendererTests.swift](</Users/song/projects/13.billiard_trainer/CuePhysTests/TrajectoryRendererTests.swift:163>) | 163–211 (P0) | `048d9ba53591` |
| [Packages/CuePhysWeChat/Sources/CuePhysWeChat/WeChatSharing.swift](</Users/song/projects/13.billiard_trainer/Packages/CuePhysWeChat/Sources/CuePhysWeChat/WeChatSharing.swift:25>) | 25–68 (P3)；74–135 (P3) | `a54f44ea18b8` |
| [backend/src/models/AngleTest.js](</Users/song/projects/13.billiard_trainer/backend/src/models/AngleTest.js:3>) | 3–24 (P3) | `23195af04b0b` |
| [backend/src/models/TrainingSession.js](</Users/song/projects/13.billiard_trainer/backend/src/models/TrainingSession.js:63>) | 63–75 (P3) | `3291f3f3b228` |
| [backend/src/routes/angleTest.js](</Users/song/projects/13.billiard_trainer/backend/src/routes/angleTest.js:12>) | 12–36 (P3) | `647bf125f88b` |
| [backend/src/routes/trainingSession.js](</Users/song/projects/13.billiard_trainer/backend/src/routes/trainingSession.js:12>) | 12–36 (P3) | `0477d8934061` |
| [backend/src/services/syncPage.js](</Users/song/projects/13.billiard_trainer/backend/src/services/syncPage.js:3>) | 3–41 (P3) | `ca6178478462` |
| [backend/src/services/syncRecord.js](</Users/song/projects/13.billiard_trainer/backend/src/services/syncRecord.js:22>) | 22–32 (P3) | `43deffdba4a8` |
| [docs/06-技术架构.md](</Users/song/projects/13.billiard_trainer/docs/06-技术架构.md:185>) | 185–198 (P0) | `95f67c1db884` |
| [docs/design/table-pages/球桌页面统一规范.md](</Users/song/projects/13.billiard_trainer/docs/design/table-pages/球桌页面统一规范.md:243>) | 243–265 (P0)；521–529 (P0)；551–578 (P0)；621–635 (P0)；243–273 (P1)；243–251 (P2) | `ace06996aa62` |
| [tasks/performance-audit-20261209/planning/RR5-NODE-SUPPLEMENT.md](</Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/planning/RR5-NODE-SUPPLEMENT.md:1>) | 1–25 (P1) | `bf6d35e8860c` |

共290个已读片段，涉及133个不同文件。数量含生产/测试/规范/方案证据文件，不能与582项主源码覆盖相加。
