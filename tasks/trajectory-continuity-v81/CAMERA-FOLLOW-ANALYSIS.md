# 摄像头跟随卡顿：录屏对比分析

2026-12-02。用户认可跨场景轨迹接替后补充摄像头问题。本项先分析；没有修改相机生产代码。

## 材料与可确认现象

用户原件：`/Users/song/Downloads/ScreenRecording_12-02-2026 19-49-05_1.MP4`。3.85秒，仅包含“扎杆与跳球”自由页和末尾控制中心。前3.1秒用于分析，不能凭这段视频断言其他页面也有同样问题。

- 轨迹保持显示；球桌/房间背景的运动有明显停顿和成段变化，方向尺仍能变化。
- 前3.1秒184个编码画面，帧时间间隔中位16.667ms，最大33.334ms。文件时间戳没有相应的大段空缺；此结果不等于应用按60FPS完成3D渲染。
- 背景区域与方向尺区域逐帧灰度差分：0.50–0.75秒背景平均变化0.03，方向尺2.56；1.50–1.75秒背景0.01，方向尺1.49（0–255量纲、不同区域，仅用于定位时段，不能转换为相机角速度或FPS）。说明这些时段控件画面变化、背景近乎不动。
- 0.55秒页面显示4 FPS，1.50秒显示0 FPS。这是App采样读数；不能单凭它认定整段真实渲染帧率，更不能直接归因CPU或GPU。

证据位于`output/trajectory-continuity-v81/camera-follow-20261202/`：overview、两张原生抽帧、帧时间JSON、背景/方向尺差分及analysis-values.json。抽帧只旋转/缩放查看，没有改写原录屏。

## 当前接入差异

|项目|共享自由桌/翻袋/颗星|扎杆与跳球自由桌|
|---|---|---|
|自由方向手势|PositionPlay的台面自由瞄准、SolverStageChrome.nudgeP01FreeAim使用followP01TableAim|SpatialPracticeViewModel.nudgeAim仅overviewControlSelected分支使用followP01TableAim，常规分支调用updateP01TargetCue|
|相机事件|跟随入口收集当前杆姿后提交aim；syncP01Selection只发布有变化的状态|常规分支提交target；走selectTarget/commitP01Target，可能保持手动观察姿态，并再次发布相机选择状态|
|渲染活跃|共享FreePlay显式接方向拖动；教学公共框架接aimTouchActive/powerTouchActive/spinTouchActive|已通过同一BTTeachingAimRuler环境上报拖动，不能说完全没接活跃状态；仍需核对运行时实际active和完成帧|
|物理返回|与输入跟随分离|renderRoutes只更新路线和ghost，不调用updateCuePresentation；没有发现旧物理结果直接回写相机的路径|

锚点：SpatialPracticeViewModel.nudgeAim约241行；SolverStageChrome.nudgeP01FreeAim约115行；CameraRig.followP01TableAim约1292行、updateP01TargetCue约1311行、commitP01Target约1413行、syncP01Selection约90行；BTTeachingTablePage.contentIsAnimating约940行；AngleSceneView.updateFramePacing约1260行。

与E2改前冻结Spatial VM比较，nudgeAim整个函数逐字相同。因此“常规手势走目标对齐”是既有差异，不能声称本轮改坏了这一函数。本轮增加持续物理结果接替，可能让共享主线程的绘图开销更突出；尚无真机耗时证据证明其占比。

## 判断与下一步

优先检查两项：①常规方向手势是否应统一为连续aim跟随，避免每个输入都走目标选择/姿态保留流程；②滑动期间渲染器的实际active、displayLink与完成帧是否稳定，路线重建是否挤占主线程。代码差异是可确认事实，具体因果仍需要受控对照。

最小对照应固定同一包、同一球形、视角、方向手势，分别测瞄准线档与全部轨迹档；记录输入、相机姿态提交、渲染完成时间。再只替换相机输入入口比较，保留物理精度、连续轨迹和手动观察语义。不能先靠提高物理求解频率、全局加动画或关闭节能来掩盖问题。

本轮没有执行真机CPU/GPU跟踪、没有改相机策略、没有发布。此前连续预览验收继续成立，但不覆盖用户新指出的摄像头跟随体验。
