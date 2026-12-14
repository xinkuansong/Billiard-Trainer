# 两条性能工作的历史索引

[返回总账](README.md) · [性能实施](../performance-audit-20261209/implementation/CURRENT.md) · [渲染方案](../render-sustained-20261212/PLAN.md)

2026-12-14 建账。按原报告登记两条会话的既有工作，保留负结果与被替代方案。W 是 iPad 性能会话的批号，渲染会话用自己的研究批号 R。下方“决策”是渲染方案第 1 节的条目号。三种编号不能相加算进度。原记录的“下一步”反映当时判断，当前安排看总账。

## 早期审计与首轮实施

- [全 App 审计](../performance-audit-20261209/REPORT.md) · [范围与发现](../performance-audit-20261209/FINDINGS.md) · [效率估算](../performance-audit-20261209/efficiency/REPORT.md) · [实施计划](../performance-audit-20261209/planning/PLAN-v1.0.md) · [发现与批次映射](../performance-audit-20261209/planning/FINDING-BATCH-MAP.csv)。审计、成本模型和任务规划单列。
- [首轮验收](../performance-audit-20261209/implementation/ROUND-CLOSEOUT-20261210.md)涵盖 A1a 预测派生复用、R1b 同材质同色重复写入、D1 同轮聚合、D4 排课内容与历史查询、D5 保存 ID 校验。[B00 基线](../performance-audit-20261209/implementation/B00-RESULT.md)和[剩余验收](../performance-audit-20261209/implementation/REMAINING-ACCEPTANCE-MAP.md)保留资源、原生指标和受控数据的范围与缺口。[D4 未执行](../performance-audit-20261209/implementation/D4-CONTROLLED-INTERLEAVING-20261211.md)与 [D5 分段](../performance-audit-20261209/implementation/D5-SAVE-STAGES-20261211.md)按后续记录。未安排重跑。
- 批次简称从 W2 开始。W29 与 W30 同一报告，W63 与 W64 同一报告，另有[第四至六批汇总](../performance-audit-20261209/implementation/DAILY-3D-WAVES4-6-RESULT-20261211.md)。下列“保留”按当批记录。当前工作区核验范围见[主控流水](DECISIONS.md)。

## 每日清台 3D

|原始批次与报告|完成了什么|处置及未决问题|
|---|---|---|
|[W2](../performance-audit-20261209/implementation/DAILY-3D-WAVE2-20261211.md) [W3](../performance-audit-20261209/implementation/DAILY-3D-WAVE3-20261211.md) [W4](../performance-audit-20261209/implementation/DAILY-3D-WAVE4-20261211.md)|同次摄像机计算、胜出候选折线、打点盘、静止球、可达性、裁剪缓冲、俯视同步、接触球影|保留局部优化。相机、求解和渲染分别验证，整局收益未由这些结果确立|
|[W5](../performance-audit-20261209/implementation/DAILY-3D-WAVE5-20261211.md) [W6](../performance-audit-20261209/implementation/DAILY-3D-WAVE6-20261211.md)|浮窗测量、加速度复用|撤回。真实入口无收益或计时未改善|
|[W7](../performance-audit-20261209/implementation/DAILY-3D-WAVE7-20261211.md) [W8](../performance-audit-20261209/implementation/DAILY-3D-WAVE8-20261211.md)|球杆径向排除、轨迹位置采样、回退着色器直接读取球位|前述保留。跨带状几何的裁剪候选有像素差异且变慢，已撤|
|[W9](../performance-audit-20261209/implementation/DAILY-3D-WAVE9-20261211.md) [W10](../performance-audit-20261209/implementation/DAILY-3D-WAVE10-20261211.md) [W11](../performance-audit-20261209/implementation/DAILY-3D-WAVE11-20261211.md)|轨迹简化、冷反射方向、裁剪扫描|W9 撤回。W10 保留冷准备复用。W11 保留原序分组排除，球杆候选未过|
|[W12](../performance-audit-20261209/implementation/DAILY-3D-WAVE12-20261211.md) [W13](../performance-audit-20261209/implementation/DAILY-3D-WAVE13-20261211.md) [W14](../performance-audit-20261209/implementation/DAILY-3D-WAVE14-20261211.md) [W15](../performance-audit-20261209/implementation/DAILY-3D-WAVE15-20261212.md) [W16](../performance-audit-20261209/implementation/DAILY-3D-WAVE16-20261212.md) [W17](../performance-audit-20261209/implementation/DAILY-3D-WAVE17-20261212.md) [W18](../performance-audit-20261209/implementation/DAILY-3D-WAVE18-20261212.md) [W19](../performance-audit-20261209/implementation/DAILY-3D-WAVE19-20261212.md)|孔袋准备、避障投影、求根、打点纠正、固定几何、库边、候选选择和球对状态|保留 W14、W16、W19，其余未达门槛。耗时证据限当批工作负载|
|[W20](../performance-audit-20261209/implementation/DAILY-3D-WAVE20-20261212.md) [W21](../performance-audit-20261209/implementation/DAILY-3D-WAVE21-20261212.md) [W22](../performance-audit-20261209/implementation/DAILY-3D-WAVE22-20261212.md) [W23](../performance-audit-20261209/implementation/DAILY-3D-WAVE23-20261212.md) [W24](../performance-audit-20261209/implementation/DAILY-3D-WAVE24-20261212.md) [W25](../performance-audit-20261209/implementation/DAILY-3D-WAVE25-20261212.md)|拖瞄分段、提交等待、反射绑定、缓存与台呢刷新|保留 W21 反射绑定去重、W25 同色更新优化。W23 拒收。其余用于定位|
|[W26](../performance-audit-20261209/implementation/DAILY-3D-WAVE26-20261212.md) [W27](../performance-audit-20261209/implementation/DAILY-3D-WAVE27-20261212.md) [W28](../performance-audit-20261209/implementation/DAILY-3D-WAVE28-20261212.md) [W29–30](../performance-audit-20261209/implementation/DAILY-3D-WAVE29-20261212.md)|第一人称视线、A16 绘制、能力与保序裁剪|W30 按条件接入，保留能力不足或身份不符的回退。视线等待另查|
|[W31](../performance-audit-20261209/implementation/DAILY-3D-WAVE31-20261212.md) [W32](../performance-audit-20261209/implementation/DAILY-3D-WAVE32-20261212.md) [W33](../performance-audit-20261209/implementation/DAILY-3D-WAVE33-20261212.md) [W34](../performance-audit-20261209/implementation/DAILY-3D-WAVE34-20261212.md) [W35](../performance-audit-20261209/implementation/DAILY-3D-WAVE35-20261212.md)|场景锁、原生唤醒、绘制分离、盘面校验、物理事件缓存|保留 W34、W35。分离原型不接入，全静止场景退步保留在 W35|
|[W36](../performance-audit-20261209/implementation/DAILY-3D-WAVE36-20261212.md) [W37](../performance-audit-20261209/implementation/DAILY-3D-WAVE37-20261212.md) [W38](../performance-audit-20261209/implementation/DAILY-3D-WAVE38-20261213.md) [W39](../performance-audit-20261209/implementation/DAILY-3D-WAVE39-20261213.md) [W40](../performance-audit-20261209/implementation/DAILY-3D-WAVE40-20261213.md) [W41](../performance-audit-20261209/implementation/DAILY-3D-WAVE41-20261213.md) [W42](../performance-audit-20261209/implementation/DAILY-3D-WAVE42-20261213.md)|直绘、单视图、资源准备、首笔显示与第二笔等待|隔离研究。E1、F1 留作后续对照，未更换正式渲染器|
|[W43](../performance-audit-20261209/implementation/DAILY-3D-WAVE43-20261213.md) [W44](../performance-audit-20261209/implementation/DAILY-3D-WAVE44-20261213.md) [W45](../performance-audit-20261209/implementation/DAILY-3D-WAVE45-20261213.md) [W46](../performance-audit-20261209/implementation/DAILY-3D-WAVE46-20261213.md) [W47](../performance-audit-20261209/implementation/DAILY-3D-WAVE47-20261213.md)|球库、杆速刻度、特写、页面刷新与固定输入|W47 只接入特定第一人称自由调瞄的页面观察优化，保留原生 SCNView|
|[W48](../performance-audit-20261209/implementation/DAILY-3D-WAVE48-20261213.md) [W49](../performance-audit-20261209/implementation/DAILY-3D-WAVE49-20261213.md) [W50](../performance-audit-20261209/implementation/DAILY-3D-WAVE50-20261213.md) [W51](../performance-audit-20261209/implementation/DAILY-3D-WAVE51-20261213.md) [W52](../performance-audit-20261209/implementation/DAILY-3D-WAVE52-20261213.md) [W53](../performance-audit-20261209/implementation/DAILY-3D-WAVE53-20261213.md) [W54](../performance-audit-20261209/implementation/DAILY-3D-WAVE54-20261213.md) [W55](../performance-audit-20261209/implementation/DAILY-3D-WAVE55-20261213.md)|休眠、监听、切换、输入到显示、合成和等待|测试宿主和配对诊断。更快排队、相同帧数均不足以证明跟手。切换、像素和结果差异保留|
|[W56](../performance-audit-20261209/implementation/DAILY-3D-WAVE56-20261214.md) [W57](../performance-audit-20261209/implementation/DAILY-3D-WAVE57-20261214.md) [W58](../performance-audit-20261209/implementation/DAILY-3D-WAVE58-20261214.md) [W59](../performance-audit-20261209/implementation/DAILY-3D-WAVE59-20261214.md) [W60](../performance-audit-20261209/implementation/DAILY-3D-WAVE60-20261214.md) [W61](../performance-audit-20261209/implementation/DAILY-3D-WAVE61-20261214.md)|首次按下刷新、球号高光、首帧建库与组合直绘|候选留在隔离目录。首帧、同一方向上屏、图像或回退缺口未消除|
|[W62](../performance-audit-20261209/implementation/DAILY-3D-WAVE62-20261214.md) [W63–64](../performance-audit-20261209/implementation/DAILY-3D-WAVE63-20261214.md) [W65](../performance-audit-20261209/implementation/DAILY-3D-WAVE65-20261214.md)|联合基线、连续拖瞄、实打 13 杆与单杆调度对照|W62-A 用于研究。W63 中断与崩溃保留。W64 有排队。W65 停后编码下降，运动速度和等价性未过|
|[W66](../performance-audit-20261209/implementation/DAILY-3D-WAVE66-20261214.md)|同球位原生 SCNView、运杆子节点与上屏回执|A16 单杆也会慢，停球后未见直绘器的持续补画。实际瓶颈待分解|
|[W67](../performance-audit-20261209/implementation/DAILY-3D-WAVE67-20261214.md)|对齐原生系统时间线、GPU 与呈现|按 PID 附加失败，改用直接启动成功。持续运杆和滚动的片元时段平均 23.67 / 19.84 ms，渲染线程等待旧帧完成|
|[W68 滚动](ipad.md#w68-01) · [转镜](ipad.md#w68-02)|R21 两个设备窗口|已复核离屏，配对节约 15.18% / 20.07%，末段异常和一级差异保留|
|[W69](../performance-audit-20261209/implementation/DAILY-3D-WAVE69-20261214.md)|原生相同包两种顺序，逐进程核验实际台呢程序与上屏|[整杆 48.03 → 56.36 帧](research/native.md)，保留运杆、首显和末盘疑点|
|[W69 手机](../performance-audit-20261209/implementation/w69/phone/README.md)|iPhone 16 Pro 保留独立包，原生 B3 满桌单杆与手动入口|整杆 59.34，滚球 59.99，未触发 W30 对应的 R21 替换|
|[W69 手机手测记录](../performance-audit-20261209/implementation/w69/phone/manual/README.md)|独立版增加实打阶段记录，沿用原有机位、真实主桌呈现|区分自动自检与本人操作。无法追溯上一版未采集的手测帧|
|[W70](ipad.md#w70-01)|A16 运杆条带，43 姿态和 5 项回退|离屏画面通过，首次建立与首次使用[合计约 1.21 秒](research/startup.json)，暂缓同步接入|
|[W71](../performance-audit-20261209/implementation/DAILY-3D-WAVE71-20261214.md)|原生第一人称调瞄、实际分支、预览和显示|[真机](../performance-audit-20261209/implementation/DAILY-3D-WAVE71-RESULT-20261214.md) · [方向和像素复算](research/aim.md)，未证跟手改善|
|[W72](../performance-audit-20261209/implementation/DAILY-3D-WAVE72-20261214.md)|[逐笔取景时序](../performance-audit-20261209/implementation/w72/timeline.html)，与已有锁等待对照|持续 98 次重复中 97 次的前一帧取纹理超 5 ms。原生调度仍待改善|
|[W73](../performance-audit-20261209/implementation/DAILY-3D-WAVE73-20261214.md)|同局不改球位、母球朝向、光照及机位，原生整窗对照|[实测](../performance-audit-20261209/implementation/DAILY-3D-WAVE73-RESULT-20261214.md)同版及恢复 0 差，新程序 9、12、12 点有一级差异，严格零差未过|
|[W74](../performance-audit-20261209/implementation/DAILY-3D-WAVE74-20261214.md)|低位持续拖瞄改用先取得可显示纹理，沿用 W71-B 机位和程序|[独立执行记录](../performance-audit-20261209/implementation/DAILY-3D-WAVE74-RESULT-20261214.md)，[持续段 59/59](research/fresh.md) 为新方向，起步、松手、轨迹及逐位等价仍有缺项|
|[W75](../performance-audit-20261209/implementation/DAILY-3D-WAVE75-20261214.md)|R21 作为基线，单球有遮光区域合并计算，与 R23-01 同一实验|离屏中位减 6.55%，[两组持续变慢](research/sustained.svg)保留，未验收上屏|
|[W76](../performance-audit-20261209/implementation/DAILY-3D-WAVE76-20261214.md)|R21 对 R23 满桌原生同包 ABBA|B1 额外转镜并再次出杆，[首杆局部数据](research/pair76.json)不作通过证据，未继续 B2、A2|

## 渲染研究

[原决策摘要](../render-sustained-20261212/PLAN.md)保留逐项结果、例外、失败和程序身份。下表按实际工作分类，每项链接到首份依据，其余配套材料见原决策。渲染研究 R1 从原文“第一批隔离实验”起，架构复审单列。

|阶段|工作与结论|决策与原始依据|
|---|---|---|
|起点|保留原生路径。W30 的接入与性能线是同一改动，只记一次|[1](../render-sustained-20261212/PLAN.md#L52) · [2](../render-sustained-20261212/w27/README.md) · [3](../render-sustained-20261212/PLAN.md#L54) · [4](../render-sustained-20261212/PLAN.md#L55)|
|动态光照与显示|核对松手、旧解、空闲、五次幂和绘制分离，保留实时计算|[5](../render-sustained-20261212/dynamic/README.md) · [6](../render-sustained-20261212/tail/README.md) · [7](../render-sustained-20261212/idle/README.md) · [8](../render-sustained-20261212/match/README.md) · [9](../render-sustained-20261212/fifth/README.md) · [10](../render-sustained-20261212/display/README.md)|
|架构与筛查|盘点持续负载，三个未过候选关闭，包含[求根](../render-sustained-20261212/roots/README.md)|[11](../render-sustained-20261212/four/README.md) · [12](../render-sustained-20261212/load/README.md) · [13](../render-sustained-20261212/prefilter/README.md)|
|共享场景|第 18 项清理旧灯已接入。第 19 项第三人称拖瞄变慢，保留为风险|[14](../render-sustained-20261212/lamps/README.md) · [15](../render-sustained-20261212/lamps/README.md) · [16](../render-sustained-20261212/lamps/motion/README.md) · [17](../render-sustained-20261212/lamps/device/README.md) · [18](../render-sustained-20261212/lamps/clean/README.md) · [19](../render-sustained-20261212/lamps/live/README.md)|
|算法与架构|固定光照、跨帧复用、整场管线及四方向对照，局部结果按各自条件保留|[20](../render-sustained-20261212/integral/README.md) · [21](../render-sustained-20261212/architecture/README.md) · [22](../render-sustained-20261212/response/README.md) · [23](../render-sustained-20261212/response/live/README.md) · [24](../render-sustained-20261212/fold/README.md) · [25](../render-sustained-20261212/products/README.md)|
|球影与高光|逐灯裁剪、外轮廓、网格和 A16 双灯对照，未据此切换正式算法|[26](../render-sustained-20261212/axis/README.md) · [27](../render-sustained-20261212/contour/README.md) · [28](../render-sustained-20261212/grid/README.md) · [29](../render-sustained-20261212/grid/README.md) · [30](../render-sustained-20261212/grid/A16.md) · [31](../render-sustained-20261212/share/README.md)|
|R1–R4|隔离研究与专用 Metal 分区，供排序|[32](../render-sustained-20261212/deep/README.md) · [33](../render-sustained-20261212/independent/README.md) · [34](../render-sustained-20261212/third/README.md) · [35](../render-sustained-20261212/cost/README.md)|
|R5–R9|积分、低维分解、响应、动态球影、低位裁剪|[36](../render-sustained-20261212/quadrature/README.md) · [37](../render-sustained-20261212/moments/README.md) · [38](../render-sustained-20261212/reduced/README.md) · [39](../render-sustained-20261212/visibility/README.md) · [40](../render-sustained-20261212/factor/README.md)|
|R10–R13|遮挡、采样、低机位与区域成本，跨设备结果不能直接搬用|[41](../render-sustained-20261212/angular/README.md) · [42](../render-sustained-20261212/adaptive/README.md) · [43](../render-sustained-20261212/workload/README.md) · [44](../render-sustained-20261212/region/README.md)|
|独立复审|实际交换与新方向分开核对|[45](../render-sustained-20261212/review/README.md)|
|R14–R16|整体光照、材质合并、近区与直接扣光，保留原算法|[46](../render-sustained-20261212/shading/README.md) · [47](../render-sustained-20261212/radiance/README.md) · [48](../render-sustained-20261212/deficit/README.md)|
|R17–R19|固定机位表、转镜、材质分组。低位未验。改变画面的分组限定位|[49](../render-sustained-20261212/cloth/README.md) · [50](../render-sustained-20261212/partition/README.md) · [51](../render-sustained-20261212/material19/README.md)|
|R20|满桌和五球，诊断去一项高光省 2.244 / 0.807 ms。改变画面，不接入|[52](../render-sustained-20261212/rack20/README.md) · [53](../render-sustained-20261212/rack20/README.md#r20-03--a16-实测复核)|
|R21|同帧计算原型，保留原采样。滚动和转镜离屏初筛通过，原生待验|[54](../render-sustained-20261212/clear21/README.md)|
|R22|运杆固定台面，资源与失效单独验收|[55](../render-sustained-20261212/stroke22/README.md)|
|R21 复核|真机整帧分组、像素差与原生试接守卫|[56](../render-sustained-20261212/clear21/README.md#r21-02--a16-滚动与转镜独立复核)|
|R22 第二版|建表后仅保留台面中段，全屏驻留版停止调度|[57](../render-sustained-20261212/stroke22/strip/README.md)|
|R21 工程原型|Swift 生成与回退，配对核实实际来源|[58](../render-sustained-20261212/clear21/integration/README.md)|
|R22 复核|条带真机画面、程序组合和首次准备风险|[59](../render-sustained-20261212/stroke22/strip/W70.md)|
|R21 接入审查|查明房间反射复用和真实灯具条件，保留原生画质疑点|[60](../render-sustained-20261212/clear21/integration/entry04/README.md)|
|R21 同局核对|比较原版、同版、候选和恢复，完整保留母球朝向|[61](../render-sustained-20261212/clear21/integration/same05/README.md)|
|R23 单球遮光|复用两灯 64 向可见度，单个可能挡球的漫反射和高光合并计算|[62](../render-sustained-20261212/sun23/README.md)|
|R24 球杆高光|重建拖瞄和运杆共 6 帧，背光零贡献方向很少，停止这个分支|[63](../render-sustained-20261212/cue24/README.md)|
|R21 原生差点定位|32 个差点在可能使用新公式的区域，另一个点按几何应回退。保留分支与动态验证|[64](../render-sustained-20261212/clear21/integration/locate06/README.md)|
|R23 真机离屏复核|分阶段获益、标记与残差核实，全部保留末段共同变慢|[65](../render-sustained-20261212/sun23/W75.md)|
|R23 原生入口|同杆两臂使用 W75 两份完全相同的程序，切换点留作动态画质复核|[66](../render-sustained-20261212/sun23/integration/README.md)|
|R23 动态画面对照工具|八姿态分开检验同版、实际画面、标记及恢复|[67](../render-sustained-20261212/sun23/sequence/README.md)|
|R22 单次写与合并程序|直接写重复且有冲突，合并程序预热后可读，仍须另建表|[68](../render-sustained-20261212/stroke22/tap/README.md)|
|R25 运杆中段|去掉起步后的持续间隔仍超预算，先查同帧归因是否可行|[69](../render-sustained-20261212/steady25/README.md)|
|R25 工具|旧机取样无法证明当前源码权重，取消单独抓帧|[70](../render-sustained-20261212/steady25/TOOLS.md)|

## 主控 · 完整预测成本

|对象|判断|记录|
|---|---|---|
|直库|1016 未执行，1018 满桌 6.01%，独立边界测试通过，已接入|[从微测到整杆](research/rail.md)|
|袋角|1019 满桌配对 CPU 中位降 21.17%，已接入|[横向距离界](research/arc.md)|
|球对|1021 独立对照|[四次多项式下界](research/positive.md)|
