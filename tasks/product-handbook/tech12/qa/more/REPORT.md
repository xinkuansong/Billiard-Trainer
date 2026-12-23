# 七项缺图复查

基于 [原清单](../placeholders.tsv) 和 docs/design/v47/route-coverage.csv。仓内历史材料补到 **4 项、24 张**，详见 [原件索引](originals.tsv)。每张核过 PNG 签名、分块 CRC、尺寸和 SHA-256，companion 是可回查的旁证。只核文件与来源，未逐图验收、未运行测试、未改基线或签收。搜索覆盖仓内图名、测试命名、留档报告、已导出的 xcresult 附件索引与结果目录名，未逐个解包历史测试包。以下路径均相对仓库根目录。

## 有原图

- **SpatialPracticeView** 9 张。同名方法由索引所列 attachments/manifest.json 的 testIdentifier 与 exportedFileName 精确配对，上级 tests.json 该方法 Passed。保留 ready、调节、镜头、飞行、停稳和重试等附件，排除入口与旧翻袋设置。重复标签以文件名区分。未据此判定当前恢复和全部异常态。
- **OnboardingStyleLab** 6 张。CuePhysUITests/OnboardingProUITests.swift 7–45、69–81 按相同规则写 portrait 六种样式和帧坐标。output/onboarding-native-styles-20261017/phone-test-r4.log 664 同名方法成功，374 大字方法失败，ipad-test.log 风格切换也曾失败。多轮可能复用输出目录，无法把每张照片唯一归到 r4。缺原版和完成弹层配图。
- **AvatarCropView** 5 张。独立诊断方法，见 tasks/quality-diagnosis/AvatarBoundaryDiagnosticUITests.swift 91–100 及 AVATAR-004-RESULT.md。与原 screenshot-manifest.json 校验哈希一致，同名第 7 张 AX 文本含「裁切头像」「取消」「使用」「头像裁切预览」。7、11 为合成图裁切，8、12、13 为取消、离线失败和恢复旁证。缺拖动、缩放及真实上传。
- **BatchAuthoringView** 4 张。另一方法，见 CuePhysUITests/DailyStandardQuizEditorUITests.swift 226–297 和 output/batch-authoring-edit-20261014/compact-r3.log 869。第三杆瞄准图同名 AX 有 batch.aimState，定位到 BatchAuthoringView.swift。只能补选杆重录，原旋转方法、空态和导出失败未配对。

## 仍无可配对原图

- **TrainingDataEditorView**。CuePhysUITests/V29W2bTrainingDataEditUITests.swift 140–205 有 12-editor-opened、13-editor-values-typed、20-editor-inline-error 等命名。build/w2b-screenshots 目录缺失，未找到对应附件。
- **BatchBallExtractionView**。补到专用路径。CuePhysUITests/S2_ShotPagesLayoutUITests.swift 1658–1673 的 testBatchAuthoringRotateWithoutSaving 在点 drill_c065 后找「+ 新增球形」，此时抓 batch-picker。BatchDrillStudioCore.swift 524–525 和 BatchBallExtractionView.swift 62–66、248 确认这个入口，选空台后才进编排。tasks/ui-reviews/UR-20261009-daily-standard-P14a.md 50 起有历史引用，但 output/table-page-adaptation/P12/r01/final-r8 已不在工作树。普通 ball-extraction 不代替批量页。
- **V57PracticeCountFixtureHost**。CuePhysUITests/V54ScheduleUITests.swift 1358 起和 1446 有 v57-count-zero、v57-count-two 与专门启动参数。build/quality-diagnosis/formal-004-data-goal-companion-001/screenshots 中 practice-count-2 来自普通动作库（tasks/quality-diagnosis/DataRefreshDiagnosticUITests.swift），未用该参数，排除。
