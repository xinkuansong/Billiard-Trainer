# W3 执行记录（实施／验证中）

2026-11-30。真源为问题集合_v79.md 79.2。W2已闭合，本批尚未通过。

## r1 原生基线

固定源码803ab1181582db123253693272b932e6b948a7b6，snapshot c861e9f5e8a9c8abd8905c0eaed18d92977aefeb29562dba3a4d1cccb0318067；FIFO696，8个UI方法沿真实首页入口。生产代码为W2终态，新增新合同断言和前后原图采集；测试前检查并修正翻袋／解球／K球的专用菜单导航。尚在执行，不能预写失败原因或通过数。

输入4,845项已独立恢复核验，归档output/shot-camera-v79/source-through-w3-r1.bundle；本地上传／源码／恢复副本已按收尾脚本清理，保留manifest、归档和远端活动任务。

## r2 修复候选

六类固定题由完整prediction提取计划，与pendingShot共同经过保存边界；准度保留保存重试计划并改用逐球action完成；普通回放／示范不传计划。三球接用户决定状态，计划袋属于下一球但取景仍用当前杆；晚到杆末的请求通过settlement合并新阶段。

七类宿主测试使用真正SCNView播放与只读已应用时间快照，未手工注入didApply；覆盖普通杆、重复练习及适用即时提交／2D。三球另核临时2D编辑、未编辑和真实阶段0→1。选定31项含8UI及原有保存、视图、示范和首答回归，待固定源新鲜构建后验收。

仍须实际核各事件分支、目标映射、防守模式、逐页原图及全部DoD；W3未闭合，W4–W6未开工。

修复候选r2已入FIFO697：commit 7c93dffa19b7e003dda49c87071daed2470f29c7；31精确selectors。归档source-through-w3-r2.bundle独立恢复4,845项一致（SHA011455f85b73ed1b98fcf663ee13d43b940922bfb4b269b40abf87602b9b18ec），本地临时副本已收尾。r2固定后追加准度保存重试、解球母球先库、翻袋多库进袋宿主补证，尚未进入r2，后续必须另冻结验证。

## r1终态与三球导航修正

FIFO696执行8项，0通过/8失败；六页达到真实普通杆后仍firstPerson，三球两项在旧dailyClearance.observeTable按钮等待处失败，未执行目标动作，不能算三球行为基线。源码已无该ID，正式相机由shotCamera.firstPerson/thirdPerson/temporaryTopDown提供。仅本轮cameraAudit分支不再调用陈旧观察辅助，选袋基线显式从第一人称开始。

r2/FIFO697尚未执行时取消，0测试；已fetch核验并complete，远端未产生build/source、snapshot已清理。取消不记通过。

r3/FIFO698为补充基线：从r1源码单独分支，仅变更ThreeBallPracticeUITests.swift，完整manifest确认其余4,844输入与r1一致；两UI验证三球普通杆及计划袋退出。r4/FIFO699为全部35项修复候选，包含准度保存失败重试、解球母球先库、翻袋多库进袋和防守自由三球真实身份。两个版本的源码归档统一为source-through-w3-r4.bundle，分别独立恢复核验；尚未验收。

2026-11-30 19:12：r1原始fetch校验通过，8精确selectors无缺项；六页12张原图逐张核验，见r1/visual-review.md。三球旧导航失败保持原件。r1专属失败设备12572466-B6CE-493A-A725-A16CA93E38C9经现时库存核定无占用后退役删除，queue complete已回收其build/source/snapshot；日志和xcresult及源码归档保留。r3补充基线新鲜build成功、UI执行中，r4尚未给出结果。

## r3补充基线终态

2/2实际执行、0通过/2失败/0跳过；两项均到达真实动作后firstPerson不变，分别为普通杆与计划袋临时2D退出。原件哈希与selectors核验完成，6张原图逐张检查，见r3/visual-review.md。r3专属设备05F231FD-4308-4FBB-AB8A-D62DDABB2A92在证据导出后精确退役，complete回收其build/source/snapshot；原件及源码bundle保留。r4/FIFO699正在新鲜构建。

冻结后检测到其他任务对16个保存／回放文件的新改动，见r4-workspace-drift.json；保留这些改动。r4证据只对应其固定源码；最终整合复验须纳入最新输入，不用r4冒充后续工作区验证。

## r4执行中发现的宿主测试前提

宿主27项执行完，26通过/1方法失败（2个issue）；三球选袋前一动作观察保存尚在排队，立即第二次调用被单pending门禁拒绝，未到击球断言。修正为临时2D后等待!isBusy再选袋，原断言保留；FL-309已记录。其余真实宿主已分别观察targetPocket、targetCushion、targetRest与shotEnd四类，完整原件仍待本轮全部UI终态后回传。r5另增加准度/三球真实2D完成及三球第二杆UI/宿主，不计入r4。

r4全部UI终态8/8通过；与宿主26/27合计34/35，0跳过待xcresult复核。r5已入FIFO702，共38项（9UI＋29宿主），commit85d4179a3a6dee5e202b9dd266dfc319d3884765，snapshot81f2ab9a9d5276cccdc18abac6a3911922c74a4ee73b174f0f5492421cecb681。累计源码归档source-through-w3-r5.bundle SHA9d9b8d5c168bcca8640cea1ae5585f800c095e3ee6816ef0c525355e951a133a，独立恢复4,846输入一致；新增输入PracticeReplayLifecycleTests来自其他并行工作，保留。r5尚未运行，不记通过。

## r4原件验收与收尾

xcresult确认35项、34通过/1失败/0跳过，精确selector无缺项或额外项。fetch-verification为true；16张原始PNG逐张已审，见[r4视觉审查](r4/visual-review.md)，真实事件数据另存[r4/real-clock.log](r4/real-clock.log)。七页普通杆和三球临时选袋8UI全部通过；三球宿主仍按FL-309保留失败。

r4设备63635008-55AF-40ED-8AE3-BB3979FCF1EE库存确认Shutdown、归属本任务且无占用保护，原件回传后已精确retire/cleanup；queue complete回收其build/source/snapshot，原件、日志、源码归档保留。r5/FIFO702已从排队进入新鲜构建，38项结果待核，W3仍未闭合。

FL-309补充（W3 r5）：三球原等待失败已复验通过；准度正式2D新增方法218条投影断言失败归同一方法。attach会通过TablePreferencesStore.beginTraining恢复项目共用视图偏好，构造器is3D:false不是最终入口状态；测试先setupScene按恢复的3D建立P01，再将VM模式改2D，而scene原先已标2D的同模式短路没有重置投影。修正测试走switchTrainingView的持久化动作、等待写入后再setupScene，并在击球前同时断言VM/scene模式与正交投影；保留播放中每帧断言，r6待验。未修改生产相机或偏好合同。
# 2026-11-30 续验 r5–r7

r5 FIFO702终态：37/38通过，0跳过，精确选择器无缺项/额外项；29宿主28通过、9UI全通过。唯一失败为准度正式2D测试入口前提（FL-309补充），不是218个独立失败方法。三球两阶段真实宿主和新增UI均通过，第一阶段目标进袋0.47482106→实际应用0.48333335，第二阶段0.4633535→0.46666667；其他四类事件时间见 `r5/real-clock.log`。20原图逐张已审，见 `r5/visual-review.md`。原件回传哈希核验；精确所属失败设备0907A465-A444-4FF1-BE62-5F63ABBEBB44已退役删除，build/source/snapshot清理有回执。

r6 FIFO706在测试目标编译时失败，0项执行、未创建设备。`PositionPracticeRecoveryTests.swift`五处helper重复声明（twoPrepared、threePrepared、raw、TwoRepository、ThreeRepository）；当前工作区已有去重，差异保留 `r6-recovery-live-diff.patch`。原始build.log/build.xcresult和源码身份已回传并核验；build/source/snapshot完成收尾。未把编译失败记作相机行为测试失败或通过。

r7 FIFO708已提交全部38项，尚未验收。commit `d0bae152d9a7b8235187bd6c4b830bcc5ac7c0c3`，snapshot `d9c037502e80085049428938a444eb62a42b6094e44c6f31f4b89734130da493`。包含工作区当前保存/回放变化（与r6四文件差异见r7-vs-r6-input-diff.json），W3本身生产代码与r4一致；准度测试前提修正在r6已冻结但尚未运行。本轮bundle `output/shot-camera-v79/source-through-w3-r7.bundle`，SHA256 `afd8d1fb5a4f8cb75f1cac83173f167a46136cd12c44f7ffaf753e7dad4caf77`，4846输入独立恢复核验。不得提前关闭W3或开工W4实施。


## r7编译终态与r8重新冻结

r7 FIFO708编译失败、0项测试、未创建设备。冻结的TrainingReadCommit.swift:208引用不在作用域中的container；当前工作区已修正为context.container，精确一行差异见[r7-save-service-live-diff.patch](r7-save-service-live-diff.patch)。本任务未修改该保存服务。原始build.log/build.xcresult及元数据已fetch逐文件核验；complete已回收build/source/snapshot，回执见r7-complete.log。不能用构建失败推断相机测试结果。

r8完整38项重新冻结：commit d2b0395b9474e0ee98958b798c4d493554bf60e8，snapshot 92c85d26da4808336d091665385411dcccd5e8d930adc032a6e4e0577a2f9bed，4846输入。与r7差异为6个其他任务保存/空间恢复文件及契约，见r8-vs-r7-input-diff.json；保留这些当前改动，W3生产代码及准度2D测试前提未再改变。已提交FIFO711完整38项，尚未验收。源码归档source-through-w3-r8.bundle SHA256 95f3bd603fdd0b2ae8baaa5cb2d1106a773db097eaab7e9786d7f2036a8855f6，4846输入独立恢复核对一致；本轮变动的Swift输入语法解析通过。

## r8构建成功、容量前置失败；r9同源换设备复验

r8 FIFO711完成新鲜build-for-testing，`TEST BUILD SUCCEEDED`。生命周期创建测试设备前拒绝：同型号/Runtime受管上限2台（不是App失败），0项执行、未创建设备。当前库存4台，其中iPhone17Pro的受管pool及另一任务失败临时机占满同型号槽位；保留其他任务/未知设备。证据见r8/evidence/build.log、lifecycle.log及r8-capacity-inventory.json，fetch哈希核验通过。

r9经现有队列enqueue/worker入口对同一远端已验证快照重新入队，设备改为可用iPhone16Pro/iOS26.2，仍38项；没有修改旧job或绕过独占队列。源码仍为r8 commit d2b0395b9474e0ee98958b798c4d493554bf60e8 / snapshot92c85d26da4808336d091665385411dcccd5e8d930adc032a6e4e0577a2f9bed，归档仍用r8 bundle。r9尚未验收，W3仍未闭合。

## r9 最终验收闭合（2026-11-30）

FIFO712新鲜构建及38/38原生测试通过（29宿主＋9UI），0跳过/预期失败。实际selector与提交清单逐项一致，无缺项、额外项或重复；见[r9审计](r9/selector-audit.json)、[摘要](r9/test-summary.json)及[真实播放时钟](r9/real-clock.log)。20张原图已逐张打开审查，见[视觉报告](r9/visual-review.md)。准度正式2D修正后的入口前提及逐帧正交断言通过，三球计划袋写入等待及两阶段通过，FL-309闭合。

r9与r8使用相同完整冻结源：commit `d2b0395b9474e0ee98958b798c4d493554bf60e8`；snapshot `92c85d26da4808336d091665385411dcccd5e8d930adc032a6e4e0577a2f9bed`；归档 `output/shot-camera-v79/source-through-w3-r8.bundle`，SHA256 `95f3bd603fdd0b2ae8baaa5cb2d1106a773db097eaab7e9786d7f2036a8855f6`。4846输入哈希/可执行位独立恢复核验见r8-source-bundle-verification.json；r9 job.origin/spec与回传fetch-verification确认同一源。设备改为iPhone16Pro/iOS26.2；r8容量失败没有执行测试，不能计入通过。

本批七独立平面练习及两球整合按[DOD-EVIDENCE](DOD-EVIDENCE.md)关闭，继续W4。W6跨设备/连续录像、真机体验和用户认可分别保留未验。历史产品失败、测试前置失败、编译失败及容量失败原件全部保留。
