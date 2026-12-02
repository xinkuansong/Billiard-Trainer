# Q淡入节奏（DR-485 r6，2026-11-30）

用户确认：Q从0.35秒easeOut改为1.2秒easeInOut，只透明度；完整停留约0.8秒后沿用Root现有最短2秒及0.35秒首页过渡。真实加载较慢时Q保持完整静止，不循环、不旋转。减少动态效果依旧直接显示。仅改IntroPresentation.swift一行，不接管另一会话正在验证的RootView转场。

完成：完整App构建成功，SE3/iOS26.3.1原生录屏已逐帧审查；正常启动/后台返回与慢加载共2/2 UI通过、0失败/0跳过。复用小屏代表设备检查时序，布局未改变，其他设备的旧位置证据不能视为本轮动画通过。


视频中Q于约1.8–2.7秒逐渐变亮，2.8–3.6秒保持相同亮度，随后过渡首页；采样10fps只能提供约0.1秒粒度，动画参数以正式源1.2秒easeInOut为准。最初系统启动阶段含浅色画面，不把它计入Q淡入；完整原片保留，preview.mp4仅截取欢迎及首页衔接片段。慢加载仍显示真实50%/75%，未提前100%，完成后进入首页；普通后台返回未重播。

本轮仅改IntroPresentation.swift的动画参数；RootView与StartupProgress为现行快照，未由本轮修改。减少动态效果代码路径保留，本轮未切系统开关验证；未装真机，也未重跑其他设备，既有静态布局证据独立保留。

冻结源snapshot：8442fae3b0b250a2d1ddd227f434a30134916b5c4665e28f94339988b57c4c5a。
source run：f3c3887a46e74a0192978638638e5738；build run：47d6a14ed433474e8c878f1e54c2cdef；native run：34ba0851a81e4438a3f79382070552df。原始日志/xcresult在各run/evidence；视频、逐帧图、摘要和源/二进制指纹在output/startup-progress-20261130/logo-fade/。

收尾：设备shutdown并归还租约；native工作区自动回收，source/build在证据导出后通过生命周期complete回收。未擦除模拟器，未操作其他会话远端构建。


## DR-485 r7 · 用户反馈后改为1.7秒匀速淡入

用户反馈r6节奏仍快、效果不明显。根因假设：easeInOut中段亮度变化集中，前段透明度低、不易感知。改为1.7秒linear透明度0→1，完整停留约0.3秒后接原2秒/0.35秒首页过渡。加载更慢仍保持静态Q，不增加旋转/缩放/循环，也不延长最低停留。仅改动画参数一行。

本轮验证策略：完整App构建＋实际启动录屏逐帧检查；不重复未改的启动回执/后台逻辑测试，不把r6的2/2计作r7重跑。完成：完整App build退出0；SE3/iOS26.3.1原生启动录屏已审。10fps抽帧显示Q绿通道均值从视频1.8秒36.32到3.3秒159.37持续递增，中间每0.1秒约7–10级；3.4秒保持完整，之后沿既有转场进入首页。相比r6同一视频时刻，变亮过程明显拉长且中段变化更均匀。抽帧时刻包含系统启动时间，非精确动画计时；两录屏对比使用相同视频时刻，启动出现时刻接近而非仪器同步。

证据：output/startup-progress-20261130/logo-linear/，original.mp4为完整原片，preview.mp4仅裁去系统启动段，comparison.png为同一时间序列的原图裁切对比，无重绘/调色。verified-inputs.json记录正式源与冻结副本匹配、二进制SHA256。未修改数据/RootView、未重跑XCTest，未验证真机/其他设备/减少动态效果开关。

snapshot=4096ad77b84fd8e2be9c0324b6cc5bc544c1b2206cdec412b547c25ec678c539；source run 83fb31f1fe6a4a2680f6c4fe1cbc1ce8；build ac6444c50b2649218b1f42026d72f9ae；native cdb1b20dd1874016a5f16c351fc45224。原始构建日志/结果、录制日志保留各run/evidence。native工作区自动回收，source/build审查后complete回收；模拟器shutdown并归还租约，未擦除设备。
