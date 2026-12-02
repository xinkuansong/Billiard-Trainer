# W2 完成标准对应证据（已验收）

2026-11-30。最终r7固定源51/51通过、0跳过，全部清单身份命中；包含r6母球落袋及r7自由力度预览补验。结果见RESULTS与r7/selector-audit.json。

|完成标准|实际检查入口|
|---|---|
|A02–A07每页第一人称普通杆|LegalBallMovementUITests 六个 testV79…OrdinaryShot；每日/自定义/多球/蛇彩/动作自由试打/照片编排分别操作，不借用其他页结果。|
|A01编辑提交|testV79SharedEditedTargetAndBackgroundCancellation UI；testV79SharedBoardTopDownTargetEditReturnsThirdPerson 宿主；有效编辑、取消后台分别核。|
|推荐开/关与杆末合并|testV79RealNoContactSettlementMergesRecommendationOnlyWhenEnabled 真实播放；testDailyAutomaticNextBallRestoresPresetAfterZoomAndPan；testV79SettlementMergesKnownNextTargetAndRetainsFallback。|
|指定目标/规划|Daily完整1/2/3球计划，MultiBallCompletePlanningDecision及PlanningRotation；最后选第二袋仍对当前杆。|
|无剩余目标|testV79P01TargetCaptureAndUndo 的球桌只有母球和_1，真实进袋、_1离桌后第三人称，再重打恢复第一人称；SnakeCompletionUndo覆盖业务清台复开。|
|母球落袋|r6新增testV79ScratchWithoutRemainingTargetsStandsOnceAndAutomaticRespotIsNotADecision，以实际引擎及播放分别核袋内保留和每日回台接口；旧GuidedTryout scratch retry保留参数与球形恢复，Snake最后球+scratch不误算清台。|
|按住跨停稳/滚动接管|testRollingShotViewsAndHeldPanAtSettlement真实手势/renderer；testV79P01RollingManualTakeoverAndFormal2D。|
|开球负向|testLiveBoardStandardBreakWithRecommendationOffAndOn两种推荐状态；共享序列另走专用链。|
|保存恢复/球序/计杆|CustomPracticeProgressRestores；Guided连续四杆与手动回放；Multi N-1、Snake同一记录/重复回调；首答计次不因相机动作改变。|
|选择与微调边界|同球重复、台面调向、手选无袋、旧侧看预测、慢求解、无解、迟到交付、辅助线开关。|
|视觉与时序|七UI各自前后原图须审；早期r3 14图已审，最终r7 14图逐张已审。连续录像/最低系统小屏/iPad归W6，不用静态图证明无闪回。|

r4b历史49项47过/2失败/0跳过，测试前提修复说明见RESULTS；原件和身份审计保留。r5为48/49，r6为1/1，最终r7为51/51；W2闭合，W3依赖就绪。
