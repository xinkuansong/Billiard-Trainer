# W3 完成标准与证据索引

2026-11-30已闭合；r9同源新鲜构建，29宿主＋9UI＝38/38，0跳过。精确方法全集见[r9选择器审计](r9/selector-audit.json)，源身份和原失败见[RESULTS](RESULTS.md)。

|完成标准|本轮实证|状态|
|---|---|---|
|七页正式首页→第一人称普通杆|七个对应UITests方法；三球额外双阶段与临时选袋，共9UI|通过|
|真实逐球状态应用后才起身|五页testV79OrdinaryCameraUsesAppliedBallClockAndRetry、准度专用和三球专用SCNView真实播放；[18条时钟](r9/real-clock.log)|通过|
|多库最终进球仍等进袋|Bank testV79MultiRailPocketWaitsForTargetPocket：1.3188764→1.3333334，先前至少两库未触发|通过|
|目标首库、目标先停、空杆|Bank/Defense/Kick首库；Bank/K/Separation/Accuracy目标终态；Kick空杆所有球3.7188368后兜底|通过|
|真实身份|Defense自由三球_1/固定_8；Kick testV79CueFirstRailDoesNotTriggerTargetCamera先母球库仍等目标；三球每阶段object不是next|通过|
|三球计划袋提交及临时2D|testV79PlanCommitCurrentShaftAndRealStagePlayback与TemporaryPlanPocket UI；完整输入/纯查看保持/当前杆对准|通过|
|三球阶段0→1及首答保护|上述宿主＋testV79BothStagesReturnThirdPersonWithoutChangingFirstAnswer UI，两阶段真实出杆；首杆分数不改|通过|
|正式2D、即时结果及重打|五页新宿主2D即时分支；准度/三球真实SCNView正式2D全过程，三球推进下一阶段；两球W1四模式UI及本轮保存重试整合|通过|
|保存失败/重试、回放/示范恢复、换题/视图/账号|本轮各页原有回归＋AccuracySaveRetryRetainsOrdinaryCameraPlan、V78AccuracyWriteTests；失败不出杆，成功仅交付一次|通过|
|原生视觉和源身份|[20原图逐张审查](r9/visual-review.md)；r8固定归档4846输入独立恢复；r9原件hash核验|通过|
|规范/页面/进度|TP-CHECK、COVERAGE、CURRENT、PROGRESS与TP17状态同步|已回填|

所有页面保持题面/成绩/额度/摆球权限，未改物理和Schema。连续录像、最终源34条全范围回归、最低系统/小屏/iPad和真机仍归W6，不能用本批通过替代。r1/r3真实产品基线、r4/r5测试前置失败、r6/r7编译失败、r8容量阻断均保留。
