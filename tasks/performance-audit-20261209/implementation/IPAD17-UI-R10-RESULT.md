# iPad17 原版 r10：实际 UI 与触摸路径

2026-12-09；D05 同模型。**两方法实际 1 通过 / 1 失败 / 0 跳过：D1 全流程通过；V79 在当前 iOS17 横屏滚动状态下，可见播放图形中心的触摸进入了台面 clear 回调，仍未开始播放。** 这是 c9a 原版场景已有的问题证据，不能归为本轮性能候选回归；内部 SwiftUI 命中机制尚未确定，不泛化其他设备/姿态。

## 原件、来源与收尾

Job `perf-wave1-pad17-ui-diagnostic-before-20261209-r10`，seq898；snapshot `1eb8830adfde11b6b2a4b9e53059a1f7968afb6af9e3dff035db83a5f80772ec`，manifest `ccb75d6f55a850bec838cbb88f291d125a7813a65fd1e3fbcbe76595f24904d4`；iPad mini6/iOS17.0(21A328)，横屏实际窗口1133×744。实际 build通过后执行了原两selector；不是零执行或设备容量错误。D1 43.056855秒，V79 35.023040秒；诊断同步IO会扰动耗时，不能用这些数字作性能指标。

[evidence](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-ui-diagnostic-before-r10-evidence) fetch verified=true、1,398条原evidence SHA全部重算通过。先归档后按主控授权complete；标准清理先因所属诊断设备保留。主控随后依法回收唯一UDID `539ED9D9-E2A5-4F8B-8A9A-97C009212DF2` 并标准清理该job build/source及无引用远端snapshot，见[主控清理回执](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-ui-r10-remote-cleanup.json)。本子任务未自行操作设备；本地冻结来源/原件仍在。

原 tests.xcresult CoW克隆后只chmod副本，串行导出summary/tests/details/activities/全部attachments。原件1,404文件SHA/mode/size前后相同；独立副本新生成database.sqlite3，未写原件。[保全证明](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-ui-diagnostic-before-r10-review/preservation-proof.json)。全9张原PNG已逐张完整打开；[逐图索引](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-ui-diagnostic-before-r10-review/image-review.json)与[机器诊断](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-ui-diagnostic-before-r10-review/diagnosis.json)保留真实原名/UUID/SHA/nonce及原字段。

## D1：原入口夹具问题在本轮消除

实际iOS17帮助页仍为精确唯一Cell内StaticText，row/title同框 `(16,117.5,1101,44)`、enabled/hittable=true；小collapsed箭头是另一元素。r10等标题和窗口几何稳定后只native tap一次，成功展开并进入“浏览训练计划”。原后置断言全部执行通过：真实模板标签4动作顺序/已练3次、返回帮助/首页、同owner每周4天、目标页1/4、月达成率。两张末态原图分别显示模板卡“测试名字”、4动作/已练3次/已在今日安排，以及目标1/4、25%、4天勾选。

这仅是原版D1新测试入口与完整消费者通过；候选同fixture仍需实际对照。r8/r9失败保留，不把标题可点改写为小箭头本来可点。

## V79：输入、窗口、回调闭环

旧8秒启动断言仍在line903失败，90秒完成/最终“回放”断言因continueAfterFailure=false尚未执行，保持待验。单次native tap前后AX play均 `(20,176.5,44,44)`、enabled/hittable=true；viewport `(8,-403,1117,635.5)`，固定底栏top660，按钮完整露出且远离底栏。step的AX value始终“等待回放”，其frame在屏外；不能用原图声称看到屏外step文本。

同nonce `846c310a-5633-4cc2-b31a-8cda3a377f6a`、controller `0f5620c4-7945-4ac5-bd63-7d3156c0bf42`，JSONL **9事件/2,944bytes**、SHA `2d400a94c4ba2ebad603f15b1471be97251e32951e12107370bb82fd82d32255`，未达128上限：

|事件|实际单调uptime|事实|
|---|---:|---|
|init/appear/camera/setup.enter/setup.accepted|4524682.665–4524682.734|同controller、c001、topDown2D，setup获准|
|window.attach|4524685.77790525|实际host窗口1133×744，orientation4，window`0x11db0ff70`/scene`0x11fe1bf30`|
|window.touch #7|4524686.240524667|(566.5,472)，LayoutAwareSceneView；对应此前滚动输入序列|
|tap前AX|4524692.357149709|按钮中心(42,198.5)，框/状态已稳定|
|window.touch #8|4524693.160481042|**(42,198.5)**，实际`SwiftUI._UIShapeHitTestingView`，同window/scene；祖先HostingScrollView链因140bytes有界截断，不假称完整view树|
|controls.clearTap #9|4524693.2311298335|触摸后0.070648792秒，进入既有透明台面回调|
|8秒结果AX|4524701.7354844585|触摸后8.575003417秒，仍等待回放、无playbackMessage|

XCTest activities明确只有一次 `Tap drillPlayButton`（wall1796824697.027）；系统Synthesized Event targetPID64166、down/up间隔0.05秒、raw点(198.5,1091)，其orientation1原坐标映射到实际横屏 `(1133-1091,198.5)=(42,198.5)`，与App的公开UITouch.location独立一致。[原事件解码](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-ui-diagnostic-before-r10-review/v79-play-synthesized-event.json)。记录不是另一窗口或底部加入训练按钮；没有button.action/toggle/play守卫/runStep/solve事件。日志合同仍是captured prefix，不能把未导出的后续生命周期当绝对不存在。

**三张tap前/8秒后原PNG均亲看**，并确认可见28pt圆钮和白色play图形中心就是该输入点；三图原SHA还相同。PNG存储1488×2266且EXIF=6，实际显示2266×1488；按真实2×与旋转映射，显示像素(84,397)→raw(397,2181)，中心及邻点RGB(242,241,240)，是已目视确认的白图形内部。[正确方向像素辅助证据](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-ui-diagnostic-before-r10-review/v79-centre-pixels.json)。初次未套EXIF的数值探针已标rejected保留，未用来下结论。像素不能代替命中图；本轮结论来自实际touch+clear回调+原图/AX。

唯一失败录屏903帧/23.081667秒，已检查实际解码末帧，末帧同一静止详情布局。录像时间短于35.023秒方法且无PTS到XCTest wall的完整对时，**不声称录像覆盖完整8秒失败窗**；该窗口以显式前后AX/PNG与事件单调时钟为据。

## 静态机制与最小下一步

[冻结源码锚点](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/pad17-ui-diagnostic-before-r10-review/source-anchors.json)：DrillSceneView ZStack先放AngleSceneView，再放2D启用的Color.clear.contentShape(Rectangle).onTapGesture；play Button在其后、zIndex1，label为28×28圆形Image、外框44×44/contentShape Rectangle/BTPressableStyle.capsule。style本身只缩放label；clear回调只reveal控件，idle时不调用toggle/play。公开探针每条shouldReceive路径return false，不新增target/action或取消/延迟touch；原业务句严格strip可恢复c9a。

当前main的DrillSceneView SHA `d3510b3b4a1e5dfb997bb491d6632befdb56588f40c93f8acab7118178bab2d8`、BTPressableStyle SHA `c3681f47f14f454648c3f37b68d131fa1033f592c9e8c8a326dee53834eba79b` 均逐字等于c9a，且不在12性能变更文件内。r8中心坐标、r9native tap在observer加入前已同样失败；r10进一步获得正确窗口clear实际消费证据。可独立登记 **OLD-PAD17-V79-01：OS17指定滚动态可见播放中心激活落到台面回调**，关联旧失败；内部SwiftUI命中/组合层原因仍待研究，不能扩成所有iPad/全页面缺陷。

实际中心已处于可见图形内部，**没有证据支持再换一个“图形内部”坐标**，不建议旁点/长按/补点试错，也不降低hittable/删8秒或90秒断言。下一步保持两selector与全部断言、同一task诊断，候选只替换冻结12个性能文件，验证D1候选真实消费者以及V79是否同样失败；产品hit-test改动单独立项，不能混入本次性能优化或用候选失败相同冒充V79业务通过。

本轮未改生产/正式测试/旧冻结件。完整原始失败、未达到的90秒断言、Pad候选待验均保留。
