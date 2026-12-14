# before / integrated r2 原图视觉复核

2026-12-09；当前会话模型；仅查看已导出的证据，未启动 App、模拟器或真机。已逐张打开全部 **44 对 / 88 张原 PNG**，按完整测试 selector＋状态名配对：12 对离屏台呢渲染、32 对原生 UI。**43 对在本次可见范围内未见新增回归；P36 的瞄准特写位置存在明确差异，尚未归因，不能宣布整批视觉通过。** SHA 仅标识文件，不替代肉眼审阅。逐对路径、SHA、原 PNG 储存尺寸、观察和结论见 [UI-AFTER-R2-PAIRS.json](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-AFTER-R2-PAIRS.json)；横屏截图查看时按其方向元数据呈现。

## 证据与执行边界

- before：[manifest](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r2-attachments/manifest.json)、[summary](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r2-review/summary.json)、`native-before-r2-evidence/evidence/tests.log`；15 项＝12 通过 / 3 失败 / 0 跳过。
- after：[manifest](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/integrated-r2-attachments/manifest.json)、[summary](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/integrated-r2-review/summary.json)、`integrated-r2-evidence/evidence/tests.log`；99 项＝91 通过 / 8 失败 / 0 跳过。两轮共同 10 项 UI 均为 7 通过 / 3 失败；总样本数不同，不能用通过率作前后性能比较。
- 同型号 iPhone 17 Pro、iOS Simulator 26.2 (23C54)、arm64；不同临时实例：before `C513A136-702B-42BC-888D-628F2EACD9E5`，after `C22EC2E2-14D7-4FDF-B1C4-DFB58649B5B6`。不覆盖 iPad、小屏、Dynamic Type、VoiceOver、真机材质能力、温升或能耗。
- 本轮比较的是主控定义的 c9a3502 本次基线与本轮候选，不追溯更早 Timeline 版本。重算并核两份冻结 manifest：`BTAimCloseupHUD.swift`、`AimCloseupCoords.swift`、`AimCloseupPlacement.swift`、`FreePlayView.swift`、`AngleSceneView.swift`、该 V52 UI 测试在两轮 SHA 一致；它们相同不等于其上游输入必然相同。
- 本报告不消除 after 的逻辑测试失败；截图“60 FPS”、静止或瞬时 3/0 FPS 均不是有效帧率对照测量。

## 实际可见结果

| 对照 | 已查看状态 | 本次观察与限制 |
|---|---|---|
| P01–P12 | 两组各六色台呢离屏渲染 | 台呢色、桌框、六袋、两球、阴影和构图未见新增变化。只证明当前模拟器的离屏静态结果，不把能力回退差异解释成优化画质变化。 |
| P13–P22 | 心得 Light / Dark 各：列表、单次详情、同日两次、编辑、键盘 | 日期分组、同日记录顺序、正文、逐动作备注、纸张层次及编辑布局相同；键盘页的“未保存的修改”与焦点所在字段同态。实际取消/保存/搜索由两项已通过 UI 断言证明，静态图不证明任意滚动/键盘交互。 |
| P23–P26 | 历史冻结来源存在/删除、动作库来源与第 5/5 杆回放终态 | 来源文案/灰态或 chevron、成绩 7/10 与 8/10、70% / 80%、38 / 8 分钟及动作库标题、图示、按钮相同；绝对起止时刻随夹具当前时间变化，时长一致。日期统计右边仅露“12”的基线现象两轮同在，不能称该字段完整展示。回放只有终态画面，连续动画按实际 UI 操作结果另判。 |
| P27–P28 | 自由击球 3D，全部轨迹 / 关闭轨迹线 | 选中状态、菜单、相机和可见路径显示/隐藏一致；假想球圈在关闭轨迹线的两轮都存在，未把独立开关当成新增问题。 |
| P29–P32 | 试打就绪、序列设置、自由设置、瞄准模式 | 1/6 杆、低杆/小力度、杆速 2.00、开始/上下杆、自由/进袋选项、六袋球形及路径同态。测试后在旧关闭按钮定位失败，以上截图不证明完整手动序列、暂停继续或末杆行为。 |
| P33–P38 | 两套球形的 2D / 第三人称 / 第一人称持尺特写 | 5 对圆盘位置、比例、盘内方向线与球形同态；**P36 圆盘位置不同，见下节**。本轮单张持尺图不证明动态稳定性。 |
| P39–P44 | 接触点、4×8 网格、瞄准特写菜单前后 | 两轮同一状态的菜单保持、位置、勾选、网格显隐和球形一致。瞄准特写所谓 after-toggle 截图仍是未选且文字灰色，两轮同态；不能因文件名把它记作成功切换。菜单测试后续重复 scroll 定位失败，返回位置等未完成部分仍待复跑。 |

除系统时钟外，多张球桌截图的母球红点方向有小幅差异；球体位置、尺寸、路径和相机可见几何相同。本报告未证明纹理初始姿态固定，也不以此宣称逐像素一致。菜单打开本来覆盖桌面一部分，列表/滚动菜单底端内容在两轮同样被视口裁切；未将这些同态现象计作新增回归。

## P36：第一人称特写位置待归因

测试：`CuePhysUITests/V52DailyClearanceUITests/testShotAlignedCloseupAcrossCameraModes`，状态 `shot-closeup-0-first-person-held`。原图：

- [before 原图](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r2-attachments/C63F222E-DE4B-460F-92B1-B5CF7615B815.png)
- [after 原图](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/integrated-r2-attachments/0BC3C729-EC02-4A24-ABF2-309CD3D241AA.png)

按旋转后 2622×1206 画面估读，圆盘中心由约 `(1310,500)` 移到 `(1171,569)`，约左移 139 px / 下移 69 px；非精密测量，不能替代 AX frame。盘内球/方向线与圆盘尺寸、背景相机/桌面没有对应平移。主控已独立打开两图确认。**这是真实可见差异，保持未决；既不据此直接认定本轮生产回归，也不因动态布局就放行。**

静态事实：

1. `FreePlayView.swift:2032–2037` 使用 `protectsDailySight: true`，传实际 stage、placementBounds、控件保护框。`BTAimCloseupHUD.swift:367–384` 用当前相机投影的 focus、`DailyCloseupProjection.obstacles` 和 `protectedPlacement`；并非固定坐标或触点跟随。
2. `AimCloseupCoords.swift:351–451` 将真实球、杆、袋口、轨迹及假想球投影成避让区域；`AimCloseupPlacement.swift:534–583` 在 previous 仍合法时直接保留，否则枚举位置/尺寸。这使初次有效输入及后续有效性影响最终位置，是待验证机制，当前附件没有记录其输入历史。
3. `V52DailyClearanceUITests.swift:199–237` 固定 fixture0、2D→third→first，等 `strike.enabled` 加 1.5 s，轮盘中心下移 `(0,-1)`、0.15 s 按压＋5 s 保持，延迟 3.5 s 从后台抓一张截图。原方法没有持尺时的 HUD frame、相机/场景 JSON 或布局值附件。before 日志首人称点击 37.70 s、手势 40.61 s；after 37.84 s、40.75 s，顺序/动作参数一致；这仍不能证明输入投影或圆盘 previous 相同。附件日志写入延后也不能当作截图实际时刻证据。

最小补验：在**相同 iPhone 17 Pro / iOS 26.2** 两个冻结版本，以同一测试修订各跑 fixture0 三轮，每轮保留原 2D→third→first 顺序、等待、手势及释放后消失断言；追加已有只读 `-3dDrag.probe` / `-dailyLayout.probe`，记录截图、唯一 `aimCloseup.hud` 的 frame、`table.scene` 原 JSON、布局 AX 值及请求/完成的单调时钟。长按中无法及时完成的 AX 请求必须标成 late/missed，不用松手后值冒充同步数据；图片、AX 与场景值是顺序读取，也不能称原子同帧。现有 scene JSON 不含完整避让候选或 previous，最多证明可取得的输入/输出，仍不足则继续保持未决。先做诊断测试与证据，不改生产定位。其他尺寸上的通过不能替代此 Phone 差异归因。

## 适用规范与未验范围

已读取 57-ui-reviewer、UI reviewer 角色、设计系统、adaptive-layout、颜色/字号/间距、现行信息架构相关段和球桌统一规范。此次为局部等价复核，按既有页面继承 TP02/04/05/07/08 的可见布局与控件层次、TP16/17 的视角及相机可见状态、TP21/22/23 的菜单/辅助线/特写表现、TP26/27 的可见冻结记录及显示偏好状态；未改页面合同。截图可见项以上表记录，触控面积、手势冲突、连续相机动画、完整结束状态等没有原生操作证据的部分保持未测试，不标“不适用”。不需要把未变页面重做全 TP01–36 验收。

r2 的 D1 新计划卡导航未到达目标，缺计划列表/训练目标同态图；试打关闭与菜单返回被旧 AX 歧义阻断。r3 helper 修订已另交主控，但本报告未取得其终态，不能提前放行。后续交付条件：P36 有可解释的同条件结果；三个阻断流程获得原/候选同测证据；整轮逻辑失败由主控独立处理。

## P36 诊断方法交接（未执行）

独立 d05 树 `CuePhysUITests/V52DailyClearanceUITests.swift` 文件末尾新增 `testCloseupPlacementFixture0RepeatedPhoneDiagnostics`，原文件字节完整保留为前缀（含原六张截图方法）。主控应只追加新增 extension，不覆盖另一智能体的同文件方法。文件 SHA-256：`595d3b99e4a467549d662bdf0e5cbaa2ca4f342b569869b1065a30520cd77a5f`。语法 parse 与 diff --check 均 exit 0，**未构建、未执行**，类型检查与原生运行由主控集中完成。

三轮 fixture0，每轮 2D→third→first，预期 9 份 JSON 时间线＋27 张原图。每个采样单独记录截图及四个 AX 元素读取区间；`table.scene` 保留原字符串及解出的真实场景 JSON。仅收集在请求后 0.5–4.5 秒窗口内完成、HUD 唯一非空、scene/layout 值齐全的数据，记 `observed_in_intended_hold_window`；其余是 `late_missing_or_unverified`。这仍不是硬件触点时钟或原子同帧证明：scene AX 值没有生产者时间戳，无法给完整避让候选/previous。每阶段不足两条窗口内完整样本会记录不足，完成三轮后明确失败，不能把采样缺失当产品回归或等价通过。释放后 HUD 消失沿原断言；不改生产、原方法或既有断言。
