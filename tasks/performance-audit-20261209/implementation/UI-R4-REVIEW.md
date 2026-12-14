# r4 新增消费者原图复核

2026-12-09；当前会话模型；只读已导出证据，未启动 App、设备或模拟器，未改生产/测试代码。已实际打开 **19 对 / 38 张原 PNG**，按完整 selector＋状态名配对。**19 对在已查看状态内未见新增可见回归**：14 对来自两侧均通过的完整试打、D1 计划/目标及接触点测试；5 对来自仍失败的菜单测试中间状态。这不是整轮验收通过，r2 的 **P36 特写位置差异仍未决**。

完整原图绝对路径、SHA、逐对观察和测试状态见 [UI-R4-PAIRS.json](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-R4-PAIRS.json)。SHA 只识别文件，没有代替视觉审阅。本报告独立追加，不改 [r2 的 44 对报告](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-AFTER-R2-REVIEW.md)及其清单。

## 证据身份与执行结果

- 原版：[附件 manifest](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r4-attachments/manifest.json)、[summary](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r4-review/summary.json)、[测试日志](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r4-evidence/evidence/tests.log)。总计 6＝4 通过 / 2 失败 / 0 跳过。
- 候选：[附件 manifest](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/integrated-r4-attachments/manifest.json)、[summary](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/integrated-r4-review/summary.json)、[测试日志](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/integrated-r4-evidence/evidence/tests.log)。总计 9＝6 通过 / 3 失败 / 0 跳过。
- 两侧共同 4 项 UI 均为 3 通过 / 1 失败。候选其余 2 项失败为 ContinuousTrajectoryPreviewTests 的真实 closeup 消费者为空；原版另有旧 Pro 到期夹具失败。它们不由本图像报告放行，也不能因总样本不同比较通过率。
- 同型号 **iPhone 17 Pro / iOS Simulator 26.2 (23C54) / arm64**，不同临时实例。原版 UDID `380E804A-9DB7-43C8-8544-E18105A8908F`；候选 `E8D94446-A69F-4AAF-B925-2EF6A043BDB7`。
- 冻结快照：原版 `aa6c19e1acadb9160ee07834c30e05ff52b1aa0a22dcfd562b813cc1555bb984`，候选 `145d48766d7c4b35c2387411e40933a5800fff879b9be362b020e9337dc32ecf`。两者 origin commit 均为本轮 c9a3502；候选工作树内容由各自 manifest 标识，不能只靠 commit 区分。
- 实际重算两侧冻结测试 SHA 相同：`DailyStandardFreePlayUITests.swift` 为 `ce56b54561232ddf8d87c61a001b097db41897e9e0b4dff0dc33fc9034686faf`；`V54ScheduleUITests.swift` 为 `8c5b5a0a4eaf3620e5785c3f50d146fd1f4419c9070f9625786fccfc7b6c5046`。本次读取冻结源，不用后来 r5 的修订替代 r4 事实。

## 已实际比较的状态

| 配对 | 原生消费者及状态 | 观察 |
|---|---|---|
| R4-01–10 | 定杆分离试打：就绪、序列设置、自由设置、瞄准选项、自由击球结果、重打、2D 暂停、3D 暂停、完成、切模式回首杆 | 1/6、3/6 与完成文案、球位及球数、上下杆灰态、开始/继续/重打/重新开始、杆速 2.00、低杆点、调色板、球桌六袋及场景材质、可见相机构图同态。菜单位置、选中自由/进袋、轨迹及假想球的对应状态一致。 |
| R4-11 | 每日清台轨迹子菜单 | 全部轨迹勾选，瞄准线/两球轨迹未选；白/黄预测路径及菜单仍打开同态。 |
| R4-12–13 | 每日清台网格菜单切换前后 | 前未选无网格，后勾选并出现 4×8 网格；菜单、球位、路径一致。 |
| R4-14–15 | 每日清台瞄准特写菜单切换前后 | 两侧 before 都是未选白字；名为 after-toggle 的两图仍未选且灰字，菜单位置相同。**不能根据文件名将静态图记作成功勾选。** |
| R4-16–17 | 每日清台目标球接触点菜单 | 前未选、后勾选，菜单保持、球位及路径同态；原图不单独证明任意接触点绘制或 3D 手势。 |
| R4-18 | 训练目标 | 四分之一绿色圆环、中心 1 / 4 天、本周 1/4、本月 25%、每周 4 天勾选、训练提醒未开启；字体、间距和布局同态。 |
| R4-19 | 训练计划列表与我的模版 | 官方卡片顺序、图示与 PRO 标记相同；我的模版数量 1，测试名字中“半台直线球、直线推白球、底袋直线出杆、中袋直线出杆”四动作顺序相同，均显示“已在今日安排”“已练 3 次”。顶部滚动内容被导航模糊层覆盖的现象两侧相同。 |

系统时钟变化是两轮采集时间不同；个别母球红点纹理方向有小幅差别，未见对应的球心位置、大小、路径或相机构图变化，未证明纹理初始姿态固定，故不宣称逐像素相同。菜单打开覆盖部分桌面、滚动菜单末行裁切均为两侧同态。网格 after-toggle 的瞬时 FPS 显示原版 3、候选 0；**单张调试文字既不能证明卡顿，也不能据此比较优化收益**。

## 动态流程的实际证据边界

完整试打 selector 两侧均通过（原版 134.269 s，候选 133.955 s）。这些是包含 UI 等待的测试墙钟时长，**不是性能指标**。[冻结方法](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r4-source/source/CuePhysUITests/DailyStandardFreePlayUITests.swift:240)实际经过自由/序列切换、前后杆、击球和重打、暂停继续、切 3D、到第 6 杆完成、回上一杆及切自由回第 1 杆；最终 stage frame 与初始相同断言保留。因此 r2 旧关闭定位阻断后的这一具体流程现已获得同测证据；静态图仍不证明整段动画帧率或所有相机手势。

D1 selector 两侧均通过（32.189 s / 32.892 s）。[冻结方法 12–78](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r4-source/source/CuePhysUITests/V54ScheduleUITests.swift:12)在同一隔离 guest owner，从首页帮助进入真实计划列表，再到个人页训练目标；明确 `templateCount=4` 是**一个模版中的四个动作**，不是四张卡。全字段卡片 label 断言了动作顺序和“已练 3 次”；同日三次训练计为一天的 1/4 与四天目标也通过。月 25% 是本次实际图像观察，不扩展成任意月份统计证明。r2 未到达 D1 页的历史记录保持原样。

接触点 selector 两侧均通过（17.416 s / 16.978 s），[toggleTwice](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r4-source/source/CuePhysUITests/DailyStandardFreePlayUITests.swift:55)保留开关一次、菜单仍在、AX 值反转、再切回原值与 hittable 断言。

菜单综合 selector 两侧仍失败于 `dailyClearance.aimModeMenu` 的 reveal（48.728 s / 49.898 s）。此前特写、网格及轨迹操作已越过其 AX 断言；但截图紧接 tap、早于后续 AX 值读取，特写 after-toggle 的灰字未选画面不能替代 AX 状态证明，也不能假定该截图已稳定。R4-11–15 仅记已到达画面；返回滚动位置、自由瞄准子菜单和最终关闭等后置断言仍未执行。r5 另行慢拖修订的结果尚未纳入本报告。

## 适用规范与剩余门槛

沿已读 57-ui-reviewer、设计系统及球桌规范局部复核：继承 TP02/04/05/07/08 的可见比例、标题、调色板与控件层次，TP16/17 的当前视角/相机可见状态，TP21/22 的菜单与辅助线，TP26/27 的可见统计和偏好状态；未改变页面合同。TP23 的 P36 第一人称特写位置差异继续按 r2 报告保留未决，等同型号 Phone 的三轮诊断图像、HUD frame 与 scene/layout 数据，不能由这些新增画面代替。

本轮没有 iPad、小屏、深色 D1、Dynamic Type、VoiceOver、真机渲染能力、持续触控动画、内存、温升或能耗的新证据；这些保持未验，不标为“不适用”。菜单后置流程、P36 归因及本轮逻辑失败由后续同条件验证收口。

