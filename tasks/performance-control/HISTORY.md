# 两条性能工作的历史索引

[返回总账](README.md) · [性能实施](../performance-audit-20261209/implementation/CURRENT.md) · [渲染方案](../render-sustained-20261212/PLAN.md) · [收官原版](closeout/S01.md) · [回读](closeout/S02.md) · [A16 台呢与拖瞄](closeout/S03.md) · [低机位和俯视续测](closeout/S03-bed.md) · [播放复核](closeout/S05.md)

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
|[W77](../performance-audit-20261209/implementation/DAILY-3D-WAVE77-20261214.md)|原生相机、实际轨迹及末笔与显示回执关联|同包四段未改善，停止视线换序。R27 八姿态原件已交渲染组，设备已归还|
|[W78](../performance-audit-20261209/implementation/DAILY-3D-WAVE78-20261214.md)|仅复用 W77、W74 定位重复取景与遗漏方向|重复方向也可能首次显示轨迹。保留分离取表面与读取场景的候选，不增加等待|
|[W79](../performance-audit-20261209/implementation/DAILY-3D-WAVE79-20261214.md)|分离绘制下关联实际轨迹、相机和呈现回执|A16 持续段对应轨迹约 109→67 ms，起手更晚，松手有两次慢间隔，严格等价未过。保持隔离|
|[W80](../performance-audit-20261209/implementation/DAILY-3D-WAVE80-20261214.md)|A16 同包 R21 对完整 R29 原生满桌与动作首步|两对慢间隔均 17→2 次，首步 101.48→51.01 mm，严格等价未过，低位重装控制失配，留存 118 份记录|
|[W81](../performance-audit-20261209/implementation/DAILY-3D-WAVE81-20261214.md)|W79 加入已有球号高光缓存，验证起手与松手|15 处缓存启用，首尾慢间隔未改善，最终轨迹更晚，停止该组合|
|[W82](../performance-audit-20261209/implementation/DAILY-3D-WAVE82-20261214.md)|串行绘制队列的独立显示事务|球心呈现高度和影槽不符，五对同时间回执无法证实不同方向都显示，停止该交付方式|
|[W83](../performance-audit-20261209/implementation/DAILY-3D-WAVE83-20261214.md)|自然每日清台场景 W30 对 R29，进出、低位、击球与临时俯视|R29 实际命中。俯视后回 W30，退页重进恢复 R29。起始电量及严格等价未过|
|[W84](../performance-audit-20261209/implementation/DAILY-3D-WAVE84-20261214.md)|俯视关窗后出杆、停球后重新俯视，对照实际求解输入|主桌持续 R29，俯视独立 W30，按当时球位更新，18 次求解有 17 种障碍球顺序|
|[W85](../performance-audit-20261209/implementation/DAILY-3D-WAVE85-20261214.md)|原生 W30 和 R29 配合 R32，连续多杆与功耗采集|两段各 60 秒，击球三段慢间隔 81→1。方向等待未改善，起点电量和实际求解不匹配，能源读数只供诊断|
|[W86](../performance-audit-20261209/implementation/DAILY-3D-WAVE86-20261214.md)|重建 W85 帧关联、复核固定完整输入|方向延迟中位修正为 82.74 / 91.48 ms，A16 五份固定输入完整解和三杆结算一致，持续交付未判等|
|[W87](../performance-audit-20261209/implementation/DAILY-3D-WAVE87-20261214.md)|同包逆序自然连续训练，保留实际球序与热态|各 30 杆，击球 56.40 / 59.78 FPS。能量读数同向，起始电量与后续局面不同，配对失败|
|[W88](../performance-audit-20261209/implementation/DAILY-3D-WAVE88-20261214.md)|原生主层同时在用的表面从 3 减至 2|取图阻塞增长，方向、同笔完整轨迹和整杆都恶化，关闭|
|[W89](../performance-audit-20261209/implementation/DAILY-3D-WAVE89-20261214.md)|原生 64 笔视线与相机提交，追到实际方向和轨迹|19 笔跨至少两次取图。61 笔确认同笔同屏，仅 1 笔首个对应方向已带同解|
|[W90](../performance-audit-20261209/implementation/DAILY-3D-WAVE90-20261214.md)|隔离省读无目标动画时的展示杆姿|64 笔时长缩短，典型方向与轨迹显示无明确改善，停止单项接入|
|[W91](../performance-audit-20261209/implementation/DAILY-3D-WAVE91-20261214.md)|取图与场景更新独立就绪再取景，复用 W89 对照|启动时 20% 电量拦截。补电后实际 64 笔，方向提前，同笔同屏 61 → 10，拖瞄 51.32 帧，不接入|
|[W91 手机手测](../performance-audit-20261209/implementation/w69/phone/manual/latest/README.md)|iPhone 16 Pro 的独立「球迹满桌91」保留 B3 光照与手打记录|启动确认 16 球、W91 有效。首局切后台回到原生。重开后 8 杆全程 W91，转镜 9/498 次超 20 ms|
|[W92](../performance-audit-20261209/implementation/DAILY-3D-WAVE92-20261215.md)|仅按 W89 相对时间投递给 W91，实际时间误差超限|64 笔完整轨迹都显示，45 笔在下一笔或松手前出现。严格同屏 34，拖瞄慢间隔 16/292，停止当前直绘方案接入|
|[W93](../performance-audit-20261209/implementation/DAILY-3D-WAVE93-20261215.md)|原生 W30 对 R29/R32，五球进 2 号后四球继续，俯视返回|球影 1,991 次均符合状态，物理结果一致，慢间隔 6 → 1。输入顺序、画质、方向与轨迹严格匹配未过|
|[W94](../performance-audit-20261209/implementation/DAILY-3D-WAVE94-20261215.md)|分开保存 30 杆训练输入与事后比对结果，Mac 离线检查|原版 30/30 映射，300 个反例均拒绝。旧候选第 3 杆起已经不同，480 笔仅 439 笔两边都有同代交付，未追加长局|
|[W95](../performance-audit-20261209/implementation/DAILY-3D-WAVE95-20261215.md)|两杆同一时刻表驱动，核对预览、真实采用和自然停球|末盘和触球结果一致。两边各算 35 次，预览各 31/32，合并的笔不同，未采电热|
|[W96](../performance-audit-20261209/implementation/DAILY-3D-WAVE96-20261215.md)|只限制迟到后的脚本追发间隔，不以求解完成控制投递|每段 36 笔实算一致。两对整机用电少 18.53% 和 19.42%，运动慢间隔 106/1280 对 3/1385，热状态均正常。独立十分钟各 540 次，运动 56.42/59.81 帧。两笔预览名单排列不同，严格同负载未过。系统热态均正常，不能比较机身温升。候选第 12、15、22 杆占 37/76 个拖瞄慢间隔，[松手后仍慢](ipad.md#w96-18)|
|[W97](../performance-audit-20261209/implementation/DAILY-3D-WAVE97-20261215.md)|隔离接入 R41 原生视线，仅候选增加参数|签名包还原并安装，少写 498.6 MiB。充电、前台变化分别退出。候选 64 笔均回退，样式检查先拦截，未得手感对照|
|[W98](../performance-audit-20261209/implementation/DAILY-3D-WAVE98-20261215.md)|R44 独立系统拖动，关联触点、求解交付和实际显示|首两次未发出动作。修正测试方向后真实系统横拖一次，37 次调瞄。原松手校验失败。离线追到 30 笔新机位，回调至呈现中位 70.14 ms，首次画面可见轨迹均较早|
|[W99](../performance-audit-20261209/implementation/DAILY-3D-WAVE99-20261215.md)|A16 默认 W30 对同路径单次高光 R46|整帧 GPU 均值省 4.99%，运杆和初滚反向。两对运动慢间隔均 53 → 29，首对整机估算低 5.51%，反序电量超差。设备已归还|
|[W100](../performance-audit-20261209/implementation/DAILY-3D-WAVE100-20261215.md)|同一第二杆的俯视返回对照|同版首杆均慢 4 次，次杆无俯视 0 次、返回后 26 次。主机空闲严判失败。实际球影还受物理解以外的初态差异影响|
|[W101](../performance-audit-20261209/implementation/DAILY-3D-WAVE101-20261215.md)|同一 A16，R46 与 R47 单变量对照|两版均不切临时俯视。出杆至停球 GPU 均值降 8.81% / 2.59%，慢间隔 4 → 1、1 → 0。次杆后段反升 2.04%，未比较电热|
|[W102](../performance-audit-20261209/implementation/DAILY-3D-WAVE102-20261215.md)|A16 R47 与四种极端绘制，充电时各两杆[实显](../render-sustained-20261212/JOINT-BASELINE.md#w102-双杆实显)，电池供电各一杆 [GPU](../render-sustained-20261212/JOINT-BASELINE.md#w102-首杆-gpu)|运动 GPU 均值相对 A，台呢低 5.06%，桌体低 3.33%，球、杆和交互低 46.43%，全简低 63.02%。B 拖瞄仍见长回调。分组输入有迟到，未做电热或第二杆 GPU|
|[W103](../performance-audit-20261209/implementation/DAILY-3D-WAVE103-20261215.md)|A16 原生 B0 空场，复用 W102 B，单杆电池供电|[同帧复核](../render-sustained-20261212/JOINT-BASELINE.md#b0-空场真机基线)。运动 365 帧均交换，GPU 均值 1.53 ms，原 B 8.51 ms。一次显示间隔 33.33 ms。保留保存期空间保护失败，原件离线核验|
|[W104](../performance-audit-20261209/implementation/DAILY-3D-WAVE104-20261215.md)|A16 B1 简化球与杆材质、B2 仅原材质球，各一杆|[同帧复算](../render-sustained-20261212/JOINT-BASELINE.md#b1-与-b2-交叉对照)。GPU 1.928 / 7.452 ms。B1 缺一条系统交换，B2 全部对应。保留预检失败，与旧组亮度不同。|
|[W105](../performance-audit-20261209/implementation/DAILY-3D-WAVE105-20261215.md)|A16 仅球体，八组各一杆，三项去除、三项保真、原版与实际合用|[主控复算](../render-sustained-20261212/JOINT-BASELINE.md#原球三项成本与预计算)。A / C / J 为 7.527 / 4.734 / 2.903 ms，合用首帧较晚。系统交换 2,922 / 2,929，剔除缺项仍省 61.39%。仅速度与画质。|
|[W106](../performance-audit-20261209/implementation/DAILY-3D-WAVE106-20261216.md)|完整桌 A、B、CD、J，正序与反序整机用电和独立帧耗|[主控对照](../render-sustained-20261212/JOINT-BASELINE.md#完整球桌台呢与球面联合验证)。8 段用电与 4 组 GPU 完成。优先 R47 + CD，运动 GPU 均值少 26.21%，整机等时估算少 24.62%，保留准备成本、迟到和电量差异|
|[W107](../performance-audit-20261209/implementation/DAILY-3D-WAVE107-20261216.md)|实际中档运动窗的全桌原球 B、三项球 J、去球外观 N 与计数器核实|[主控复算](../render-sustained-20261212/JOINT-BASELINE.md#完整桌与仅球体的-gpu-边际成本)。两杆主片元各省约 1.6 ms。跨帧去重后 J 比 B 每次提交少 1.225 / 1.338 ms。首杆 125 次异常提示及逐帧长尾单列。仅诊断，未改默认|
|[W108](../performance-audit-20261209/implementation/DAILY-3D-WAVE108-20261216.md)|iPhone 16 Pro 原生全桌，原球与三项球各请求 60 / 120 帧|[主控复算](../render-sustained-20261212/JOINT-BASELINE.md#手机原生全桌-60-与-120-帧)。四组八杆实际均约 60 帧，120 档球位大小步交替，长取表面等待与下一次取景间隔同步。J 另有 4.11 秒按内屏交换确认的 119.98 帧，未测功耗|
|[W109](../performance-audit-20261209/implementation/DAILY-3D-WAVE109-20261216.md)|手机原球，单独验证活动期持续刷新与双缓冲|[主控复核](../render-sustained-20261212/JOINT-BASELINE.md#手机高刷时的取景与球位推进)。持续刷新约 60 帧，双缓冲约 40 帧，均不接入。场景取景时间与实显时间错位，已归还|
|[W110](../performance-audit-20261209/implementation/DAILY-3D-WAVE110-20261216.md)|仅验证播放取样时刻，保留原生显示、物理与画质|[两杆实测](../render-sustained-20261212/JOINT-BASELINE.md#手机播放取样时钟)。仅事件保护版实测，步长误差降至 0.45 / 1.02 ms，平均落后约 5.7 ms，仍约 60 帧。已归还，暂不接入。[后续姿态与时钟](README.md#姿态预计算与播放节奏离线复核)离线复核显示变速晚判 9 个间隔。[球迹滚球 1101](../performance-audit-20261209/implementation/w110/guard/pose/preview/README.md)另装留给用户手打，未测性能|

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
|R27 画质复核|保序替代未达零差，动态遮挡检查点与同一组设备原图共用|[71](../render-sustained-20261212/compare27/README.md)|
|R28 运动与副视图|已有四杆检出首步偏大，独立绑定原型通过隔离检查，真实同步待证|[72](../render-sustained-20261212/travel28/README.md)|
|R27 连续画质复核|同一批真机原图排除单球标记误判，最长连续差异修正为 2 帧，严格零差仍失败|[73](../render-sustained-20261212/compare27/review/README.md)|
|R29 同列光照计算|M5 Pro 六布局相对 R21 与 R23 有增量，严格零差未过。另核对每杆取景次数，安排 A16 新原生对照|[74](../render-sustained-20261212/packet29/README.md)|
|R30 原版对照及恢复|12 张初滚与整杆原图有一级差点，低位重装漂移 14 点均先命中球杆，原因未定|[75](../render-sustained-20261212/packet29/quality30/RESULT.md)|
|R30 单姿态复核、R31 真实接入|固定低位重装稳定，旧失败仍在。真实绑定和显式恢复通过隔离夹具验证，需核自然页面|[76](../render-sustained-20261212/packet29/pilot31/README.md)|
|R32 主桌和临时俯视隔离|47 项本机检查和 A16 原生两次俯视、击球与恢复通过，保留原失败及整局未验项|[77](../render-sustained-20261212/packet29/overlay32/README.md)|
|R33 原生显示回执|纠正 W85 方向与显示表面关联，准备只改原生主层在用表面上限的对照|[78](../render-sustained-20261212/direction33/README.md)|
|R34 长局与原生交互|两张表面方案关闭。剩余跟手问题分布在多杆，重点判断单次操作内的场景读写与取图|[79](../render-sustained-20261212/long34/README.md)|
|R35 低位与原生整窗|原生切换独有 18 点峰差 3 级。另有 14 点低位同版变化在球杆两条相邻网格边上，原因未证|[80](../render-sustained-20261212/packet29/equivalence35/README.md)|
|R36 连续转镜与球影|首杆 16 笔按动作定位，两个版本同一笔可错开约 133 ms。工具可用，缺连续原片|[81](../render-sustained-20261212/packet29/motion36/README.md)|
|R37 失活与转镜|手机后台仍取图 12 次，另一前台会话有 6 个跨越转镜起点的慢间隔。独立补丁仅离线验证|[82](../render-sustained-20261212/lifecycle37/README.md)|
|R38 直绘显示节奏与积压|38 次慢间隔均在名义下一周期前完成 GPU 工作。限队列未证明能消除慢帧或保持转镜唤醒，保留原生|[83](../render-sustained-20261212/cadence38/README.md)|
|R39 五球开局母球朝向|独立诊断局给原采样器相同随机输入。Mac 两进程初始矩阵一致，后续运动不强制对齐|[84](../render-sustained-20261212/pose39/README.md)|
|R40 原生跟手边界|原生与 W92 共同严格同屏 33 笔，平均差 47.84 ms 中取景后占 30.68 ms。只换入队后速度仅 1/61 笔有更早机会|[85](../render-sustained-20261212/native40/README.md)|
|R41 原生视线分离|Mac 受控桌模后 63 笔相机和矩阵一致，失效反例需预先撤销。推演仅 5/61 笔共同有机会，实机另见下行|[86](../render-sustained-20261212/sight41/README.md)|
|R41 真机复核|W97 候选在样式检查时回退。即使假定视线求高免费，保留提交耗时后两组推演的同屏提前量中位数仍为零，停止单独分离|[87](../render-sustained-20261212/sight41/style97/README.md)|
|R42 原生预取|三组仅能提前发起约 0.61 ms，取图约 16 ms。与 W92 共同严格同屏样本中，取得后仍多等 12.41 ms，不送包|[88](../render-sustained-20261212/prefetch42/README.md)|
|R43 回传杆向|四份实机记录的二次视线均对上方向末位变化。仅按杆模型相同合并会改变实显相机位置，保留原行为|[89](../render-sustained-20261212/gesture43/README.md)|
|R44 系统拖动记录|同一触点至当代轨迹和末笔的隔离记录。旧帧加合成触点重认 61 笔，拒绝 13 项反例，未上机|[90](../render-sustained-20261212/system44/README.md)|
|R44 竖屏实测复核|30 张首次方向画面的轨迹落后 1–4 次更新，取景至实显中位 66.49 ms。末解已显示，机位严格匹配未过|[91](../render-sustained-20261212/system44/portrait98/README.md)|
|R45 取景到显示的等待|第 46 帧后帧率恢复，取景到显示仍多等约一帧。固定排队和取景时刻，只有 3/30 张首次方向画面具备提前同代的时间条件|[92](../render-sustained-20261212/phase45/README.md)|
|R46 台呢单次高光|用户认可 Mac 四组静帧。A16 专用转换保留 W30 的动态遮挡与材质绑定，真机分杆结果见 W99 和 W100|[93](../render-sustained-20261212/glint46/README.md)|
|R47 只看当帧排除无遮挡区采样|10 个滚球姿态，提前知道运动球未新增纯静球区域。只送不依赖预测的轻量分支，保留数值与画面差异|[94](../render-sustained-20261212/clear47/README.md)|
|R48 极端材质定位|首版 T 未采到真实纤维细节，修正通过后才计时。五组定位与 B0、B1、B2 结果分别见 W102 至 W104|[95](../render-sustained-20261212/extreme48/README.md)|
|R49 球面直射、反弹与镜面|保留当前预滤，分别消去、预计算并实际合用。Mac 13 组中组合版在球面标记区最大单通道差一级，标记区外零差。设备测量见 W105|[96](../render-sustained-20261212/ball49/README.md)|
|R50 球面连续画质|固定机位滚动、绕球转镜各 120 个时刻，四版共 960 帧。相对原版同帧最多差一级，新增双项版与合用版有零散正负一级交替。只看画质|[97](../render-sustained-20261212/ball50/README.md)|
|R51 完整桌联合对照|用户认可连续样例。核对台呢与球程序，A 原版、B 仅台呢、CD 和 J 再加两项与三项球面优化，实测见 W106|[98](../render-sustained-20261212/full51/README.md)|
|R52 完整桌排除球外观|仅主镜头排除实体球和落袋分身，保留原球影、接触暗化和物理。露出的台呢计入净成本|[99](../render-sustained-20261212/marginal52/README.md)|
|R53 手机原生台呢与球材质|保留手机当次台呢，原球和三项球各请求 60 / 120，核球材质、设置与呈现关联内容|[100](../render-sustained-20261212/phone53/README.md)|
|R54 手机原生取景时序|判断活动时持续刷新和独立双缓冲是否改善实际呈现、球位步长与输入响应|[101](../render-sustained-20261212/pace54/README.md)|
|R55 播放取样与球姿|逐帧核独立动作原始时刻和实际球位，保留旋转、碰撞和落袋边界|[102](../render-sustained-20261212/clock55/README.md)|

## 主控 · 完整预测成本

|对象|判断|记录|
|---|---|---|
|直库|1016 未执行，1018 满桌 6.01%，独立边界测试通过，已接入|[从微测到整杆](research/rail.md)|
|袋角|1019 满桌配对 CPU 中位降 21.17%，已接入|[横向距离界](research/arc.md)|
|球对|1021 独立对照|[四次多项式下界](research/positive.md)|
