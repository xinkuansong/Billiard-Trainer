# 性能进度历史摘录

2026-12-12：PROGRESS因并行任务增长超过100KiB，移出本性能任务的三条旧摘要，事实与未决项原样保留。现行状态以CURRENT及各批次报告为准。旧记录中的相对链接按tasks/PROGRESS.md原位置解释。

> 2026-12-12 性能W18进行中：物理事件同序选择seq956构建中，主树未改。W17收益未达门已拒收；W16保留、seq955收尾。[报告](performance-audit-20261209/implementation/CURRENT.md)。真机未验。

12-11 性能首轮：定向验证⚠️FL-339，待验。[进度](performance-audit-20261209/implementation/CURRENT.md)。

12-08 iPad性能评估🔄（仅分析/测试）：升级27.2.1后有线完成每日清台3D、同球形2D、角度与瞄准3D三组活动CPU/GPU采样；均见长GPU区间与参数缓冲标记，共享渲染为优先排查方向；3D主线程涉及SwiftUI更新。短采样热状态Nominal，正式呈现FPS与无充电持续温升仍待测；无线采样断连未解决。已恢复每日清台3D，未改生产代码/未重装主App。[实测记录](../output/ipad-performance-20261208/wired-diagnostic/RESULTS.json)。
