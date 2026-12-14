# Phone r6 P36 完整值诊断复核

状态：**原版已复核；候选待归档，尚未成对放行。** 日期：2026-12-09。角色：UI Reviewer／数据证据复核。只读取已归档原生证据；未改生产或测试、未操作设备。

原版自身已复现第一人称放大镜向左下移动：第 1、2 轮同一位置，第 3 轮改变，且第 3 轮 sample0–3 原图持续如此。当前采样的输入、相机模型变换和球屏幕投影未发现对应变化；这些字段不足以证明首次选位时的完整输入或呈现状态相同。此结果纠正“仅候选出现”的可能判断，**不关闭 P36，也不证明优化前后等价**。

## 证据身份与原件保护

- 原版生产基线：`c9a35029451b7648a63532272dfed29173fceeea`；本次冻结快照 `8ee60e62a4d093ec781693e8887273aeda4f5ff295c3dba80ea41f7a90039058`。
- `V52DailyClearanceUITests/testCloseupPlacementFixture0RepeatedPhoneDiagnostics()`：**1 Passed / 0 Failed / 0 Skipped**，235.0252890586853 秒。该时长是整条诊断耗时，不是 App 操作性能。
- 实际设备：**iPhone 17 Pro 模拟器，iOS 26.2 (23C54)，arm64**；设备 ID `9D2A9953-8EB8-4B29-A4BB-884435DD90A1`。不代表用户 iPhone 16 Pro 或真实 iPad。
- 已核 fetch-verification 与 cleanup-receipt。原 `tests.xcresult` 先克隆到 review/readable.xcresult，所有 xcresulttool 命令只读克隆；逐文件 SHA 证明原件未变，见 [original-preservation.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-review/original-preservation.json)。
- 导出 [summary](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-review/summary.json)、[test-details](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-review/test-details.json)、[activities](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-review/activities.json)、[附件 manifest](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-attachments/manifest.json)。
- **45 张原 PNG 全部逐张打开审阅**，未用缩略图或 hash 代审。逐张路径、SHA、尺寸、截图 HUD 可见性与观察在 [image-index.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-review/image-index.json)。9 份 JSON、45 条 scene 完整解码及全部字段比较在 [analysis.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-review/analysis.json)；[analyze.py](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-review/analyze.py) 可本地复算。

## 诊断有效性与时序边界

这是 `phone-p36-12s-element-value` 新诊断协议：每轮重新启动，`closeup0`，按 **2D → 第三人称 → 第一人称** 顺序；方向尺按 0.15 秒后向上拖 1 点，继续按住 12 秒。五个请求偏移为 0.8/2.1/3.5/6/8.5 秒。方向尺框每阶段均为 `[71.66666666666666,117,44.000000000000014,144]`。不等同旧测试 3.5 秒截图时点。

复算条件保持原测试：整条记录从手势请求后 ≥0.5 秒开始且 ≤11.5 秒完成，同时早于手势 API 返回；唯一非零 HUD 框、可解析 scene、唯一有效 space/controls。**每阶段至少两条，合计 24 条；其余 21 条明确不计入。** 9 个阶段采集全部完成。全部 45 条 scene 原值长 9848–10033 字符并可完整解析，消除了 r5 的 512 字符截断；没有放宽有效性条件。

| 原版阶段 | 有效 sample | 有效整条记录起止（请求后秒，显示三位小数） | HUD `[x,y,w,h]`，点 |
|---|---|---|---|
| r1 2D | 1,2 | 3.264–6.372；6.372–9.455 | 399.0833,78.75,128.5,128.5 |
| r1 第三人称 | 0,1,2 | 0.839–3.897；3.897–7.039；7.039–10.094 | 326.4167,102.0833,128.5,128.5 |
| r1 第一人称 | 0,1,2 | 0.840–3.889；3.889–7.029；7.029–10.059 | 372.75,102.0833,128.5,128.5 |
| r2 2D | 1,2 | 3.254–6.309；6.309–9.376 | 399.0833,78.75,128.5,128.5 |
| r2 第三人称 | 0,1,2 | 0.838–3.871；3.871–6.945；6.945–9.992 | 326.4167,102.0833,128.5,128.5 |
| r2 第一人称 | 0,1,2 | 0.833–3.877；3.877–6.900；6.900–9.946 | 372.75,102.0833,128.5,128.5 |
| r3 2D | 1,2 | 3.272–6.343；6.343–9.443 | 399.0833,78.75,128.5,128.5 |
| r3 第三人称 | 0,1,2 | 0.840–3.905；3.906–6.960；6.960–10.009 | 326.4167,102.0833,128.5,128.5 |
| r3 第一人称 | 0,1,2 | 0.831–3.892；3.892–7.060；7.061–10.116 | **326.4167,125.4167,128.5,128.5** |

**不能把一条记录当成原子帧。** 顺序为截图 → HUD → scene → space → controls；每个读取的开始/结束时间均保留。三轮 2D sample0、sample1 的原图都没有 HUD；sample1 随后读取的 AX 已有 HUD，所以它符合现有 AX 窗口规则，但不等于该条截图已经显示 HUD。三轮 2D sample2–4 原图都有 HUD，其中 sample4 截图时击球已可用，而随后 AX 的 HUD 已消失；sample3/4 均不计有效。3D 两姿态 sample0–3 图有 HUD、sample4 图已消失。原生 activities 包含 9 次松手后 `Waiting 3.0s ... aimCloseup.hud ... to not exist`，方法 Passed；不由晚到截图反推松手断言失败。

因此有效记录数证明采集具备输入/框信息，不能替代逐图可见性、首次出现延迟或严格同帧一致性。0/3/60/61 等截图右上 FPS 读数不作本轮性能结论。

## 同原版三轮逐字段比较

每个阶段内部所有有效记录的 **完整 scene、完整 controls/space、HUD 框** 均逐字段严格相等。跨轮仅在**相同姿态**比较：三个姿态各拖动一次，因此跨姿态 aim 有意改变，不能混为同一输入。

| 字段层 | 同姿态 r1/r2/r3 的已观测事实 | 证明边界 |
|---|---|---|
| 玩家输入 | 2D aim=`0.46370775,-0.88598824`；第三人称=`0.46393633,-0.88586855`；第一人称=`0.46416488,-0.88574880`。每个姿态跨轮相同；velocity=2、spin=0、shotCount=0、phase=playing 等 controls 同值，只有 sequenceID 变 | aim 按 8 位小数格式化；不是原始位模式，也不是首次 placement 输入 |
| 当前相机模型 | 每个姿态的完整 12 值 camera 数组跨轮严格相等；第一人称 FOV 均27.485248565673828，第三人称均32.070499420166016 | 源取 `pointOfView.worldTransform`；没有显式 presentation 变换或完整 projection matrix，不可称呈现相机完全等价 |
| 2D FOV | r1=30；r2/r3=32.070499420166016；其余当前 scene 字段相同（身份除外） | 保留真实差异；本证据未证明该差异是否影响当前正交投影或首次选位 |
| 球位与投影 | 六个 ball 的全部已输出字段 `key/world/screen/scale/diameter/draggable`，同姿态跨轮严格相等；addressAxis、cueVisible/cueOpacity、pockets、playfieldCorners 等同值 | `world` 实际是 node.position；`screen` 来自 visualCenter/projectPoint 或当前 overlay。没有球 rotation/orientation、纹理变换或材质身份；不能推出球号/红点朝向一致 |
| 当前视口/控件 | readableViewport 均 `[127.83401916271998,41.97200000000001,618.33196167456,342.05600000000004]`；displayedViewport：2D `[128,42,618,342]`，3D `[0,0,874,402]`；space/controls 对应页面874×382，跨轮同值 | 无当前放大镜 focus、safeRect、previous 或完整障碍集合 |
| 当前 HUD | 2D与第三人称跨轮同框；第一人称 r3 相对 r1/r2 **Δx=−46.33333333333337、Δy=+23.33333333333333、Δw/h=0** | 是 AX 与原图双重事实；不单凭它判定原因或候选回归 |
| 诊断身份/时间 | rendererID、owner、pid、各 ObjectIdentifier、sequenceID 与 time 有差异 | 单独列出；未删去其它历史值差异 |

**历史事件不能整块忽略。** `dailyLayout` 是按事件键保留的最近记录，并不是同一次 HUD 选位快照。r1 与 r2/r3 有如下真实差异：

| 历史事件字段 | r1 | r2/r3 |
|---|---|---|
| viewport.firstValid rigViewport / viewBounds | 261.3333333333333×472 | 402×874 |
| viewport.firstValid safeArea top/bottom | 0/0 | 116/34 |
| tableCache.acquire 与 release：preparing/warm | false/true | true/false |
| tableCache.preparing activeScenes | 1 | 2 |
| tableCache.tableMiss warm | true | false |
| tableCache.warm idleTables / table | 0 / none | 1 / 对象身份 |

这组历史差异在 r2/r3 非身份字段相同，但第一人称 HUD 只有 r3 移位；因此**这些已记录历史值本身不能充分解释选位差异**。全部差异路径和原值已保留在 analysis.json `cross_repetition_same_pose`，未据此推断缓存、随机或首帧是根因。

## 原图判断与尚缺证据

逐图看见的第一人称对照：[r1 sample1 原图](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-attachments/A69B4602-3FE5-4A24-83E3-59E9BF9F8522.png)、[r2 sample1 原图](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-attachments/25352773-6284-4D8A-9F9E-96F256A268C6.png)、[r3 sample1 原图](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-attachments/B1676412-8B97-49E5-8FAD-2460CF951AFF.png)。r3 圆盘相对背景左下平移，完整可见、目标1/参考圆/白线仍可读；r1/r2位置一致。母球红点朝向也跨轮不同，另列为**球姿态未覆盖**，不把它解释成材质缓存或画质变化。Pad P40 的同类纹理朝向问题继续独立未决。

按现行 TP23 复核实际特写内容、触摸门控、完整圆盘和投影避让证据；本批无新增页面合同，不重跑无关页面/设备。原图只能证明当前可见边界与内容；缺少完整首次 placement 输入，暂不能严格判定两个位置是否均满足同一避让输入、是否由 previous 滞回锁定、或是否与更新时序有关。球桌参考/菜单/计时等未触发能力不写“通过”。

后续最小补证沿主控已安排的同 Phone 候选 r6 与生命周期诊断：

1. 候选归档后，同样逐原图/逐 JSON 比较，区分候选重复性与原版已存在变化；不能用 Passed 代视觉放行。
2. 对每次新显示的首次有效 placement 留下 input、focus、safeRect、previous/result、实际 camera model/presentation/投影及时间关系，才能解释“最终投影相同但位置不同”。本 r6 尚未包含这套数据。
3. 如需关闭红点/球号朝向差异，须核球的 model/presentation orientation、贴图变换与初始化来源。只有 position/screen 相同不够；不提前用随机性解释。

## 源码与候选续接

已实际读取且与冻结 manifest 的整文件 SHA 一致：

| 文件/入口 | 读取行 | 冻结 SHA256 |
|---|---|---|
| V52DailyClearanceUITests.testCloseupPlacementFixture0RepeatedPhoneDiagnostics | 3192–3353 | e3c577d455f28296b2da4ee0c8401fabe955aa1628b9ffacd21a7f8c11679c86 |
| AngleSceneView.dragProbeValue | 2319–2459 | 878e1bab35b8d3f12074ca70282a3b6f11e3bcd16d7199d3d557a82208214a5d |
| AngleTrainingScene.visualCenter | 937–948 | a179ae1acc3e3fc7acde119e72dccd10b5bf26301135d3ef49be0cae05dfee3d |
| FreePlayView.dailyControlsProbe | 3405–3412 | 5d8dabdd7d10d78b21a06ba606be79c94d3dac18781856068fbddefc04f3bc67 |

另读取 CuePhysApp.DailyLayoutProbe.snapshot/record（423–482），确认按事件键保留 latest；其 SHA 与完整绝对锚点也在 analysis.json。源码模型值、截图、AX 读值与历史事件四层证据分别记录。

候选状态：**待完整归档与同协议复核**。此处后续只追加成对结果，保留上述原版事实及所有未决项。

## 追加：r6 原版／候选完整配对结果

**当前状态：45 对原图与 9 对完整 JSON 已复核；P36 仍未决，不放行 A1a 视觉门。** 上述“候选待归档”为原版先行报告的历史状态，原文保留。两侧诊断均 Passed，只证明本方法的采集与松手等断言满足，不表示 HUD 位置等价。

候选取自完整 `phone-after-r6-evidence`，未用 partial：快照 `e430bc7ff9985e0a3ec4e6278af6483d8bc9d0d75c2eee1b9ecdb7404267c19f`，同 selector **1 Passed / 0 Failed / 0 Skipped，235.2401419878006 秒**。实际仍为 iPhone 17 Pro 模拟器 / iOS 26.2 (23C54) / arm64，候选设备 ID `91B424B8-4C52-4324-AF0A-CE2962914C3A`，与原版不同 UUID，非同一真机。五个源码锚点逐文件 SHA 均与候选冻结 manifest 一致。

候选 xcresult 使用独立克隆导出；复核结束时再次校验两侧原 xcresult 全部文件 SHA 未变。证据在候选 [original-preservation.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-after-r6-review/original-preservation.json) 和 [paired-diff.json 的 preservation](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-after-r6-review/paired-diff.json)。原件、旧 r5 失败和本报告原版部分均保留；本任务未改生产／测试、未运行设备或远程命令。

### 候选有效窗与逐图覆盖

候选保持同一 12 秒协议、fixture、参数和 `2D→第三人称→第一人称` 顺序，九阶段各至少两条有效记录，**24 条有效／21 条不计入，与原版相同**。45 条 scene 原值 9845–10034 字符，全部完整解析，39 个顶层键；九阶段 captureWaitCompleted 均 true。手势 API 返回偏移 12.4856–12.5198 秒仅作松手时间上界。每阶段内部有效样本的完整 scene、controls、space 与 HUD 框严格一致。

| 候选阶段 | 有效 sample | 有效整条采集起止（秒，三位小数） | 与原版同阶段 HUD |
|---|---|---|---|
| r1 2D | 1,2 | 3.269–6.340；6.340–9.402 | 同框 |
| r1 第三人称 | 0,1,2 | 0.836–3.877；3.877–6.940；6.940–9.995 | 同框 |
| r1 第一人称 | 0,1,2 | 0.837–3.871；3.871–6.935；6.935–10.016 | 同框 |
| r2 2D | 1,2 | 3.244–6.337；6.337–9.398 | 同框 |
| r2 第三人称 | 0,1,2 | 0.835–3.903；3.903–6.969；6.969–10.028 | 同框 |
| r2 第一人称 | 0,1,2 | 0.833–3.998；3.999–7.023；7.023–10.173 | 同框 |
| r3 2D | 1,2 | 3.261–6.325；6.325–9.374 | 同框 |
| r3 第三人称 | 0,1,2 | 0.828–3.889；3.889–7.060；7.060–10.101 | 同框 |
| r3 第一人称 | 0,1,2 | 0.836–3.889；3.889–6.932；6.932–9.978 | **不同，见下** |

**45 对、90 张原 PNG 都实际逐张打开**，按轮次／姿态／sample 配对；没有用缩略拼图或 hash 代替视觉审阅。逐张路径、SHA、观察在 [paired-image-index.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-after-r6-review/paired-image-index.json)。配对编号从 1 开始：

| 配对编号 | 原图组 | 实际视觉观察 |
|---|---|---|
| 1–5、16–20、31–35 | 三轮 2D | 两侧 sample0/1 均无 HUD 且有调方向提示；sample2/3 均有同位 HUD；sample4 均仍见 HUD、击球已启用。后续 AX 读值不与截图混为同时状态 |
| 6–10、21–25、36–40 | 三轮第三人称 | 两侧 sample0–3 均有同位 HUD，sample4 均无 HUD，视角／击球控件恢复 |
| 11–15、26–30 | 前两轮第一人称 | 两侧 sample0–3 均为同位右上 HUD，sample4 均无 HUD |
| **41–44** | **第三轮第一人称 sample0–3** | **原版左下，候选右上；位移连续四图存在**，两圆盘完整可见、内容／直径表观一致 |
| 45 | 第三轮第一人称 sample4 | 两侧 HUD 均已消失，控件恢复 |

41 对未发现 HUD 可见状态／位置差异；4 对明确位置不同。**这个 41／4 只描述 HUD，不能称 41 对整图无差异**：45 对均可见母球红点朝向不同，另有时钟和部分 FPS 标签差别。其余房间、球桌、球杆、参考线及控件布局目视对应；未将“背景接近”转换为完整呈现相机等价结论。截图 FPS 不作性能测量。

### 完整字段比较及 P36 的精确边界

完整原始 JSON 的每个字段均比较并保留差异，包括读值时间、原始 scene 字符串、字符／字节数及解析后内容；未删除 dailyLayout 历史块。机器结果：[paired-diff.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-after-r6-review/paired-diff.json)，复算脚本：[compare-paired.py](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-after-r6-review/compare-paired.py)。候选单侧完整结果和跨轮比较：[analysis.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-after-r6-review/analysis.json)。

| 比较层 | 45 条同名样本的配对事实 | 不可外推之处 |
|---|---|---|
| 协议／输入 | 顶层协议、fixture、arguments、计划手势、请求偏移及轮次姿态全部相同；只有绝对请求／返回时钟不同。controls 仅 sequenceID 不同，其余字段严格一致 | aim 仍只有 8 位小数；没有首次 placement 输入 |
| 当前 scene | 去逐项标记的 rendererID 身份与 dailyLayout 历史身份／clock 外，所有已输出值严格一致：相机 12 值、FOV、六球完整已输出字段、球桌／袋口投影、addressAxis、视口、clothSupport、rendererActive 等 | 相机源为 worldTransform，无显式 presentation 变换／完整投影矩阵；没有球姿态或贴图变换 |
| 历史 dailyLayout | 同名阶段所有非身份／非 clock 值严格一致；table 只在两侧不同对象身份之间变化，没有 none↔对象的跨侧变化 | latest-per-key 不是完整事件序列，不能证明第一次 HUD focus／safeRect／previous／result 相同 |
| space／AX 控件框 | space 全字段相同，scene／space／controls 的 AX 框相同 | AX 截取与图像、scene 并非原子采样 |
| HUD | 8 阶段同框；r3 第一人称 sample0–3 均不同，sample4 两侧均缺失。有效 sample0–2 内也均复现 | 当前 HUD 不同已证，原因未证 |
| 采集元数据 | 所有实际读取时间保留；rawValue 长度差异来自完整原文差异，未删改归一化 | 这些诊断耗时不能作为用户帧率／响应速度结果 |

r3 第一人称：原版 HUD `[326.41666666666663,125.41666666666666,128.5,128.5]`，候选 `[372.75,102.08333333333333,128.5,128.5]`；**候选减原版 Δ=`[+46.33333333333337,−23.33333333333333,0,0]` 点**。原图直接比较：[原版 sample1](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-before-r6-attachments/B1676412-8B97-49E5-8FAD-2460CF951AFF.png)／[候选 sample1](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/phone-after-r6-attachments/BFC50803-CFBC-4859-A17A-DF5FDBF4D897.png)。不是仅 AX 数字漂移。

候选自己三轮第一人称均为右上框，原版自己第三轮为左下框；2D FOV 的 r1=30、r2/r3=32.070499420166016 模式则两侧均存在。原版内部已有位置变化，只能排除“原版绝不出现该位置”的绝对描述；**不能证明 A1a 对首次显示时序或选位无影响，也不能用三轮频数估计回归概率**。旧 r2/P36、r5 候选第二轮左下位移以及 Pad P38/P40 未决记录继续有效，未被本方法 Passed 覆盖。

### 尚未关闭的两项与最小补证

1. **HUD 选位差异**：保留 P36 阻断。沿主控已安排的生命周期诊断，核首次显示时的 focus、safeRect、障碍集合、previous/result、相机 model／presentation 与实际投影、输入及事件时间关系。r6 证明稳定采样阶段已输出值相同，但没有上述首次选位数据；不在本任务增加生产探针或自行扩设备矩阵。
2. **母球红点／球号朝向**：本轮两侧都未输出 rotation/orientation、纹理变换或材质身份，不能由球位／screen 相同归因为随机初始化、缓存或材质画质。需要已授权任务证据中的球 model／presentation 姿态及初始化来源来解释；Pad P40 同类观察仍单列。

本次仅完成同一 Phone r6 协议下的证据复核，未把诊断窗口扩展成真机性能、全部相机动画或所有球桌页面验收。
