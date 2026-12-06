# 内容与训练数据 — 真源契约与数据流（Steering）

> **版本**：2.19（2026-09-14：v63 裁定与呈现数据边界）
> **最后更新**：2026-09-14
> **地位**：本文件是「内容资产真源归属、标识符命名、数据流向、用户训练数据口径」的**唯一契约来源**。
> 其余文档（`CuePhys/Resources/Drills/schema.md`、`content/position_play/README.md`、
> `docs/06-技术架构.md`）在与本文件冲突时**以本文件为准**，并应改为引用本文件而非重复定义。
>
> **本文件不是现状快照。** 描述性事实集中在 §8 现存偏差登记，会随收敛而清空；
> §1–§7 是约束，变更需走 ADR。

---

## 〇 为什么需要这份文件

同一个概念在本项目中曾出现多个真源并各自演化，已造成可验证的偏差：

> **§〇 的历史陈述已部分被 §7.1 / v26 消化取代**：下面第 1–2 条曾描述的 profile 孤儿与
> C4 长期 FAIL，已于 v26（W0 profile 退役、W2–W12 精讲迁移、W13 C4 转阻塞）销账；
> 其余不变量已由 `pre-push` 钩子阻塞。本节保留为立档动因。

- 「球形」同时存在于 `content/drill_profiles/*.profile.json`、drill JSON 的
  `tutorial.formations`、`content/position_play/sequences/*.json` 三处，
  立档时 **11/11 个 profile drill 的三者不一致**（已消化，见 ~~§8.1~~）。
- `make verify-tutorials` 的 C4 检查曾长期 FAIL 且非阻塞门禁（已消化：v26 W13 转阻塞，见 ~~§8.2~~）。
- `docs/06-技术架构.md` 描述的 `AngleTestSession / AngleQuestion` 结构在代码中
  **从未存在**（实际只有扁平的 `AngleTestResult`）——文档独立漂移的既成案例。

因此本文件的价值排序是：**裁定真源 > 定义可执行不变量 > 描述现状**。

---

## 一 真源裁定

| 数据 | 唯一真源 | 派生物（禁止手改） | 生成方式 |
|---|---|---|---|
| 球形几何（摆球 + 逐杆意图） | `content/position_play/sequences/*.json` | `CuePhys/Resources/DrillBoards/`、出片产物、缩略图 | 走位编排台**人工录制** |
| 出片产物（视频/静帧/预览帧/封面） | `build/position_play_export/` | `Resources/{Videos,DrillTutorials,Previews}` | `make position-export` → `import-engine-export-to-app.py` |
| 精讲配图**发布图**（进包的那一份） | `Resources/DrillTutorials/*.png`（母版） | `Resources/TutorialFigures/*.heic` + `content/tutorial-figures-manifest.json` | `make tutorial-figures`（`publish_tutorial_figures.py`，回填后自动跑）|
| 列表缩略图 | 序列文件（经渲染） | `Resources/DrillThumbnails/*.png` | `DrillThumbnailRenderer` 离线烘焙 |
| Drill 元信息与精讲文本 | `CuePhys/Resources/Drills/*/*.json` | — | 人工撰写 |
| 训练计划 | `CuePhys/Resources/Plans/*.json` | — | 人工撰写 |
| 球桌几何常量 | `.kiro/steering/table-geometry.md` | — | — |
| 用户训练数据 | 设备 SwiftData | 后端 MongoDB 副本 | App 写入 + `BackendSyncService` 推送 |

精讲静帧更新（2026-10-15）：用户要求与 App 灯光一致，`Options.tutorialStills()` 明确使用实时球桌同源的 `.liveReference`（替代 10-12 的 `.teachingPlain`）；新版球桌、墨龙球杆、真实球径与原始球位保留，逐杆预测按保存的 `recordedDirection` 运行当前引擎。`import-engine-export-to-app.py --stills-only` 仅回填图片并发布 HEIC，不要求或修改视频。C2 同时识别有 `initial.png` 的纯静帧目录，明确 token 保留、manual01 及真源单球形写默认别名。当前证据见 `tasks/TUTORIAL-FIGURES-REFRESH-20261015.md`，10-12 为历史配方。

### 1.1 球形几何真源 = 出片台录制序列（2026-08-06 用户裁定）

**用户拍板**：以批量出片台产出的序列为准；精讲内容等出片台内容定稿后统一重写。

这条裁定与既有红线一致，并追认了 `8293ef4`（`content: retire legacy initial-only
sequences in favour of manual recordings`）的既成事实——该提交全库退役了脚本推导的
0 杆 / 1 杆序列，换成人工录制的真实序列。

**推论（必须遵守）**：

1. `content/drill_profiles/*.profile.json` **降级为设计期参考档案**，不再是球形真源。
   它记录变量矩阵设计意图，可用于设计新球形时参考；**不得据此断言 App 内球形现状**。
2. drill JSON 的 `tutorial.formations` **必须对齐序列文件**（数量、顺序、token）。
   当两者不一致时，**改精讲，不改序列**。
3. `sets.defaultSets` / `defaultBallsPerSet` 不得与球形结构冲突（见 §5 待裁定）。
4. drill 元数据（`nameZh` / `description` / `coachingPoints` / `standardCriteria`）与序列实测
   内容冲突时，**改元数据，不改序列**；`drillId` **永久不变**（v26 W0 / D-v26-1～2）。

### 1.2 红线（沿用既有拍板，不得绕过）

1. ⛔ **AI 不生成球形坐标**（2026-07-20 拍板）。球形由用户在出片台人工设计。
2. ⛔ **禁止从 `shotIntent` 反推生成示范序列**（2026-06-13 拍板）。示范击打人工录制。
3. ⛔ 几何/坐标推导必读 `geometry-spatial-reasoning` 技能，数值以脚本验算留档，
   口径对齐 `scripts/b5_audit_drills.py`，禁止脑算。
4. ⛔ 声称"通过 / 完成"必须附真实 build / test / 脚本输出。

---

### 1.3 序列保存出杆方向，按当前引擎回放（2026-10-15，ADR-P11-20）

- 序列保存 `before`、击球参数、`recordedDirection`、引擎计算的 `after`、进袋结果与备注；不保存或消费实验性 `trajectory`。新录制在击球完成后保存当次实际出杆方向及引擎结果，不另跑一次模拟。
- 存量 JSON 的未知 `trajectory` 字段解码时忽略，重新保存不再写出。编排源与 Bundle 中的嵌入轨迹、初级蛇彩 2 独立重建轨迹及其生成工具已撤除；历史证据仅供查阅。
- 生产回放与视频由 `before`（连续接续时为实际已停稳球位）、保存方向和力度／打点进入当前引擎，不再运行进袋辅助求瞄。`recordedDirection = {x,z}` 是传给 CueBallStrike 的 SceneKit XZ Float 分量，保留原值，不二次归一化；不等于受塞偏影响后的球速方向。缺失／非法方向只阻断该杆，不能静默回退求瞄或依赖全库注册表，也不能以存档 `after` 伪造落点。
- 编排台继续保留袋口／自由瞄准及选杆重录。`shot` 内原意图字段供编辑恢复、球名映射和结果标识，不能覆盖生产出杆方向；修改参数后须完成实际录制才提交新方向。编辑器打开旧草稿续接时可显式求瞄重建，生产入口无此兼容。
- `TrajectoryRecorder`、`TrajectoryPlayback` 及界面轨迹线是运行时引擎/呈现设施，继续保留；它们不代表持久化轨迹录制。
- 相邻球形仍按作者快照区分连续接续与主动重摆。清理实验字段不等于重算旧 `after`，也不保证历史连续序列通过当前引擎；重算或重录另行执行。
- 变更与验证见 `tasks/TRAJECTORY-REMOVAL-20261015.md`、`tasks/DIRECTION-ONLY-REPLAY-20261015.md`。

### 1.4 逐杆只读教学分析（2026-10-15，ADR-P11-21）

`SequenceStep.analysis` 是可选的派生物理摘要，语义和单位见 `tasks/SHOT-ANALYSIS-20261015.md`。同时区分击球前进球线／几何假想球瞄准角与实际碰撞切球角；保存碰前球态、碰库事件序列和母球行程。新录制从当次模拟提取，几何瞄准角复用当前引擎的进球瞄点与假想球函数，不再求解出杆方向；无对应事件／几何时不编造数值。只读采集不改变物理状态、方程、碰撞调度与瞄准。

生产回放禁止消费 analysis 控制击球、摆球或接续；缺失或损坏 analysis 不得阻断合法的原始击球数据。analysis 不是 trajectory，不包含逐帧轨迹。本轮仅存数据，精讲内容与页面不读取或替换其角度。

C1 对有 `render-input.json` 的静帧使用证据比对：源 JSON 仅剔除每杆 analysis 后必须与出片输入完全一致，全部预期静帧 SHA256 必须匹配；任一物理／方向／球位等字段变化或图像变化均判过期。无证据沿用 mtime 检查，坏证据直接失败，不回退。新增分析不要求重画同一图，也不通过回写时间戳伪造出片新鲜度。旧图的证据只允许从已验证的出片原始输入和帧哈希建立。

## 二 数据流向

### 2.1 内容生产（离线，仓库内）

```
走位编排台（BatchDrillStudio / PositionPlayComposer，仅模拟器构建可见）
   │  人工摆球 + 录制击打
   ▼
content/position_play/sequences/drill_cNNN__<token>-<名称>-<N>杆.json   ← 真源
   │
   ├─ make position-export ─→ build/position_play_export/seq_*/
   │        │  cover.png / preview/frame_NN.png / initial.png / final.png
   │        │  sNN_still.png / full.mp4 / full.gif / full_3d.mp4
   │        ▼  import-engine-export-to-app.py
   │     CuePhys/Resources/Videos/<drillId>/
   │     CuePhys/Resources/DrillTutorials/<drillId>[_<token>]_sNN.png
   │     CuePhys/Resources/Previews/<assetKey>/
   │     （并重写 drill JSON 的 videos[]）
   │
   ├─ make tryout-sync（rsync --delete，仅 drill_c*.json）
   │        ▼
   │     CuePhys/Resources/DrillBoards/                      ← App 试打/场景/静态预览
   │
   └─ DrillThumbnailRenderer（离线烘焙，见 §8.3）
            ▼
         CuePhys/Resources/DrillThumbnails/<drillId>.png     ← App 列表缩略图

校验：make verify-tutorials（C1 出片新鲜度 / C2 回填一致性 / C3 引用指向 / C4 结构对齐
      + I5 精讲 token / I7 profile / I8 Bundle 子集 / I9 序列覆盖）
门禁：make verify-gate（pre-push 钩子入口，见 §7.1）
质检：python3 scripts/verify_manual_formations.py --gold <drillId>（切角/距离/覆盖矩阵）
```

**不在自动化链路上的手工内容**：`Resources/Drills/*/*.json`、`Resources/Plans/*.json`。
这两者与几何层漂移的机制原因即在于此——没有任何工具保证它们跟随序列更新。

### 2.2 App 内容读取（运行时，全部 Bundle 直读）

| 消费方 | 来源 | 入口 |
|---|---|---|
| Drill 元信息/精讲 | `Drills/index.json` + 各 drill JSON | `DrillContentService` |
| 球形几何/试打/场景 | `DrillBoards/*.json` | `DrillTryoutBoardStore.formations(for:)` |
| 列表缩略图 | `DrillThumbnails/*.png` | `BTBakedDrillTable` |
| 训练计划 | `Plans/*.json` | `PlanContentService` |

**内容 OTA 目前不存在。** `DrillContentService` 仅有 Bundle 路径，
`GET /drills` 是代码注释中的未来式（ADR-002 规划态）。
**因此内容版本 ≡ App 版本**，内容变更需发版。文档与排期不得按 OTA 已就绪假设推进。

### 2.3 用户数据写入

| Tab | 写什么 | 存储 |
|---|---|---|
| 训练 | `TrainingSession` / `DrillEntry` / `DrillSet` | SwiftData |
| 练习 | `AngleTestResult`（仅 4 个入口写） | SwiftData |
| 练习 | 自适应出题画像（角度分区滚动误差 ×10） | UserDefaults `AdaptiveQuestionEngine_v1` |
| 练习 | Freemium 每日额度 | UserDefaults（`AngleUsageLimiter`） |
| 动作库 | `DrillFavorite` | SwiftData |
| 我的 | 周目标天数等偏好 | `UserPreferences` |

`AngleTestResult` 的四个写入点：`GeometricAngleViewModel`、`AimingQuizViewModel`、
`AimPointTrainingView`、`AimPointSceneTrainingView`。练习 Tab 其余二十余个页面
（球感/翻袋/钻石系统/击球模拟/自由击球/思路训练器/斯诺克战术/取球/各图谱与原理页）
**不记录任何成绩**。

### 2.4 用户数据读取（记录 Tab）

- **历史子页**：合并 `TrainingSession` 与 `AngleTrainingSession`。
  后者是**内存投影**——把扁平的 `AngleTestResult` 按「同 `quizType` 且间隔 < 30 分钟」
  推断成一场，id 为 `"<quizType>_<firstResultId>"`，无对应 SwiftData 实体。
- **统计子页**：**仅读 `TrainingSession`**；无 drill 会话时才嵌入 `AngleHistorySection`。
- **详情页**：`TrainingDetailView`（drill）/ `AngleSessionDetailView`（角度）。

### 2.5 同步

2026-11-25（ADR-P2-20261125）：训练与角度恢复须用`page=1`分页信封，稳定游标为服务端时间上界内的`updatedAt + _id`，限定账号/记录类型。全部页成功后才推进增量水位；任何页失败/游标循环不得报告同步完成。普通列表的条数上限不代表全量完成。

2026-09-06（ADR-P2-20260906）：训练数据云同步须由用户明确开启，按本机账号保存选择，未知/关闭状态不上传或下载；认证和 Pro 资格不依赖同步开关。游客记录归入账号另行确认。关闭保留本地/云端已有副本与本地队列；已发出的服务端写请求不可撤回。

2026-09-09（ADR-P2-20260909）：设置可主动全量重试并重新询问游客合并；运行中的恢复不被前台增量触发作废。上传拒绝/失败须保留队列并反馈，下载/保存失败不得报告成功。恢复落盘后按 owner 通知页面重读数据。

`SyncQueueManager.enqueue` → `SyncPendingItem` → `BackendSyncService`。
**仅同步两类**：`syncSession`（训练会话）、`syncAngleTest`（角度成绩）。
计划激活状态、自定义计划、收藏、自适应画像、周目标**均不同步**，换机即丢。

---

## 三 标识符与命名契约

| 标识符 | 稳定性 | 说明 |
|---|---|---|
| `drillId`（`drill_cNNN`） | **永久稳定** | 用户历史数据外键；重构 drill 内容时沿用 id，不新建 |
| 球形 `token` | **事实上已固化** | 见 §3.1 |
| 序列 `PositionPlaySequence.id`（UUID） | 不作为资产键 | 录制时生成，未参与文件名 |
| 序列文件名 | **协议**，见 §3.2 | 下游 `tryout-sync` / `DrillTryoutBoardStore` / 出片 runner 依赖 |
| `quizType` 字符串 | **永久稳定** | 历史 `AngleTestResult` 解引用依据 |
| `PracticeStorageKey` 原值 | **冻结** | 改名即抹除用户数据（文件头已声明） |

### 3.1 球形 token 的现状与约束

token 由文件名解析（`DrillTryoutBoardStore.token(fromFileName:drillId:)`：取 `__` 与
下一个 `-` 之间的段；旧式单序列为空串）。现存三类取值：

- `manualNN` —— 出片台人工新增球形（B1 引入），当前主流；
- `Snipaste_YYYY_MM_DD_HH_MM_SS` —— 早期截图派生，录制过程残留；
- 空串 —— 旧式单序列。

**token 已编码进 418 个 `DrillTutorials` 资产文件名、`Previews` 目录名与 `Videos` 产物名**
（`import-engine-export-to-app.py` 以 token 为产物前缀，并对 `manual01` 额外写无前缀别名）。
`DrillTryoutBoardStore.representative` 的挑选优先级仍保留 `A1` 分支（A 系列已退役，该分支现为死路）。

**约束**：

1. 变更 token 命名规范 = 重命名千级资产 + 重写 JSON 引用 + 重跑出片回填。
   **必须走 ADR**，不得在实现任务中顺手改。
2. 在规范未变更前，`manualNN` 是既定稳定键，精讲与 profile 引用一律使用它。
3. 新增球形沿用 `manualNN` 递增；token 内**禁止出现 `-`**（文件名解析分隔符）。

### 3.2 序列文件名协议

```
多球形：drill_cNNN__<token>-<名称>-<N>杆.json
旧式单序列：drill_cNNN-<名称>-<N>杆.json
```

归属判定为前缀 + 分隔符匹配（`drill_c04` 不得误匹配 `drill_c042`）。

### 3.3 分类：主分类单值 + 副分类标签（2026-08-09 用户裁定 D10）

drill 的分类是**一主多标**结构，但两层职责严格分开：

| 层 | 字段 | 取值 | 职责 |
|---|---|---|---|
| 主分类 | `category`（单值，必填） | 8 类之一 | 文件目录归属、`index.json` 归属、**统计归属**、详情页主徽章 |
| 副分类 | `secondaryCategories`（可选数组，**每条 drill ≤1 个**） | 8 类之一，且 ≠ `category` | **仅**动作库浏览与筛选命中 |

**硬约束**：

1. ⛔ **统计只记主分类**。`StatisticsViewModel` 的 category 分组（§5.4）**不得**读副分类——
   一条记录同时计入两类会使分母重复，与 §5.4 「不同单位不得同分母」的裁定冲突。
   推论：本条口径落地时统计层**零改动**。
2. 动作库分组（按类分节）仍按主分类；筛选命中主 ∪ 副。
3. 副分类**不改变文件目录**。drill JSON 仍存放在 `Resources/Drills/<category>/`，
   `index.json` 仍只在主分类下登记一次；副分类不产生第二条索引项。
4. 跨类条目总量控制在 **15 条左右**（用户口径）。清单需用户确认后定稿。

---

## 四 用户训练数据结构（现状 + 已知缺陷）

```
TrainingSession（id / date / ballType / totalDurationMinutes / note / planId）
  └─ DrillEntry（drillId / drillNameZh）
       └─ DrillSet（setNumber / targetBalls / madeBalls）

AngleTestResult（date / actualAngle / userAngle / pocketType / quizType / errorMM）  ← 无会话归属
UserActivePlan（planId / isCustom / startDate / currentWeek / currentDay）
CustomPlan → CustomPlanDrill（drillId / roundsPerFormation / order）   ← v31 W0 schema V3，见 §6.6
DrillFavorite / SyncPendingItem
```

**已知结构缺陷（详见 §8）**：

- 每组仅落 1 个用户产生的整数（`madeBalls`）；已采集的 `duration` 与 `drillNotes` 在保存时丢弃。
- 无「球形」维度：`DrillSet` 不知道自己属于哪个球形，多球形 drill 的组次无法区分。
- 无机读达标线：`standardCriteria` 是自然语言，App 不解析。
- `currentWeek` / `currentDay` 只读不写，计划无法推进。

### 4.1 目标 schema（2026-08-06 定稿；本地模型已落地，传输层/后端 2026-08-12 补齐）

一次性迁移，覆盖 §5.1/§5.3 裁定、§6.5 快照裁定与 §8.7 丢弃字段。**实现时须写 ADR + `MigrationPlan`。**

**落地状态**：

| 层 | 状态 | 依据 |
|----|------|------|
| SwiftData 本地模型 | ✅ 已实现 | `DrillSet.swift` / `DrillEntry.swift` / `TrainingSession.swift` / `AngleTestResult.swift` |
| 上行传输层 `TrainingSessionDTO` | ✅ 已实现（2026-08-12 v36 W1） | `BackendSyncService.swift`：`DrillSetDTO` 6 字段 + `DrillEntryDTO` 3 字段，编码直传、解码 `decodeIfPresent`+默认值 |
| 后端 Mongoose schema | ✅ 已登记（2026-08-12 v36 W1） | `backend/src/models/TrainingSession.js`：9 字段全部登记、给 default、不加 required（`strict: true` 不登记即静默丢弃） |
| 下行恢复（DTO → 实体重建） | ⏳ 待实现 | v36 W3 |

决策依据见 `tasks/phases/P2-data-layer.md` ADR-007（ADR-v36-01）。

```
TrainingSession
  + kind: String              // "drill" | "cognitive" | "tool"（§5.3）

DrillEntry
  + orderIndex: Int           // 训练内顺序（现依赖数组下标，脆）
  + note: String              // drillNotes 落地（§8.7）
  + criteriaText: String      // 达标说明快照，人类可读（§6.5）

DrillSet
  + formationToken: String?   // 球形归属
  + formationName: String?    // 球形显示名快照（§6.5）
  + unitLabel: String         // "球" | "局" | "次"（§5.2）
  + passMade: Int             // 达标线快照，为 D2 预留两种层级（§5.5）
  + passTotal: Int
  + durationSeconds: Int?     // 每组用时，已采集但丢弃（§8.7）

AngleTestResult
  + sessionId: UUID?          // 归属 kind="cognitive" 的 TrainingSession（§5.3）
```

**设计取舍**：

1. **无 metric 类型枚举** —— §5.1 裁定使 `made/target` 一个结构通吃。
2. **达标线放 `DrillSet` 而非 `DrillEntry`** —— 使 D2 两种裁法都不必再改 schema。
3. **快照字段写入即冻结**，展示层禁止回查当前内容（§6.5 推论 2）。
4. `kind="tool"` 的 session **不产生 `DrillEntry`**，只有日期与时长。
5. 历史无 `sessionId` 的 `AngleTestResult`，用现有「同 `quizType` 且间隔 < 30 分钟」
   推断逻辑（`AngleTrainingSession` 投影）做一次性回填。

---

## 五 训练量与计分口径

> 本节已全部定稿（2026-08-06：§5.1–§5.3 上午裁定，§5.4/§5.5 晚间裁定）。

### 5.1 录入原语 = 计数型，唯一形态（2026-08-06 用户裁定，原 D3 + D4）

**所有成绩一律表达为「N 次中成功 M 次」**，即现有的 `targetBalls` / `madeBalls`。

**裁定理由（用户原话要点）**：用户在球台边没法量距离，也不好记；最简单的就是
「练了 10 次成功 5 次」或「一组里 5 次成功」。

**推论（硬约束）**：

1. ⛔ **不做逐次三态判定**（进袋且到位 / 进袋未到位 / 未进）。会打断球台边训练节奏。
2. ⛔ **不做走位距离量化**。App 无视觉输入，无法获知母球真实落点；用户也量不了。
3. ⛔ **不引入 metric 类型枚举**。局胜负型与计数型同构——「10 局赢 3 局」= made 3 / target 10。
4. ✅ 走位目标区**可以渲染出来供用户自评**（数据来自序列 `steps[i].after` 的母球落点 + 容差圆），
   但只作视觉参考，**不参与判定、不落库**。

### 5.2 单位语义

`made / target` 的单位由 `unitLabel` 声明：`"球"` | `"局"` | `"次"`。
仅影响展示文案，不影响任何计算。

### 5.3 会话分类 `kind`（2026-08-06 用户裁定）

2026-12-04 账号数据可靠性方案实施补充：概览使用“练习总时长”并说明四类活动范围；统计训练量仅球台＋认知，模拟与工具单列，周目标和成绩规则不变。周／月／年是现有滚动区间，截止今天次日零点（右开）；图表分别按日／向后7日／自然月分桶，首尾夹到声明区间，允许部分桶，未来日期排除。均值=全部可见桶分钟之和÷桶数（含0桶），单位分钟/日、分钟/周、分钟/月。年度跨年标签保留年份。准度新有效秒数只累计前台练习活动，旧已存分钟保留为一次性兼容基线，不恢复或清洗已删除旧历史。详见 `tasks/account-data-reliability-20261204/PLAN.md`。

2026-11-25（DR-469）本月概览独立采用全部已记录活动口径：当前账号、本自然月的真实训练、认知练习、模拟练习与工具使用均计入；模拟练习复用历史页的载荷身份／版本校验和已提交尝试条件，未答草稿及不可读记录不计。练习天数按自然日去重，时长累加，本月最长连续天数不跨月；周目标及准确率仍遵循下表，不随概览扩大。

| kind | 含义 | 来源 | 计入准确率统计 | 计入周目标 |
|---|---|---|---|---|
| `drill` | **真实球台成绩** | 训练 Tab 正式训练流程 | ✅ | ✅ |
| `cognitive` | **屏幕内认知测验** | 练习 Tab「练」分区 6 页（角度/瞄准点） | ✅（与 drill 分开展示） | ✅ |
| `tool` | **工具使用活跃度** | 练习 Tab「打/解」分区、动作库试打 | ❌ | ❌ |
| `simulatedAccuracy` | **指定球形/袋口、按配置开放打点的一次性模拟准度尝试** | 2D准度／3D准度（ADR-P18-09，2026-10-20） | ❌（只在自己的模拟总结中计算） | ❌ |
| `separationPractice` | **母球碰后完整轨迹对照练习，独立相似度评分** | 打区2D／3D分离角练习（2026-10-22） | ❌ | ❌ |
| `kBallPractice` | **进A并由母球随后按要求观察库次碰B的模拟首答成功率；入/出库同属该库，不要求母球不落袋；旧版成绩不回算** | K球练习，共享2D／3D题目（2026-10-29） | ❌ | ❌ |
| `bankPractice` | **目标球按指定完整主库段序进入指定袋且无母球犯规的模拟首答成功率** | 翻袋练习，2D／3D共题（2026-11-01） | ❌ | ❌ |
| `kickPractice` | **母球按指定完整库序首次碰到目标球且不落袋的模拟首答成功率** | 解球练习，共享2D／3D题目（2026-10-31） | ❌ | ❌ |
| `massePractice` / `jumpPractice` | **合法首碰目标后进目标或母球/目标再吃库的空间首答成功率；黑八为障碍，两模式独立** | 进阶扎杆练习／跳球练习（v73.3，2026-11-26） | ❌ | ❌ |
| `twoBallPractice` | **三球题面的一杆走位；轨迹P2／指定第二袋几何难度D分开统计** | 打区2D／3D两球走位（2026-10-25） | ❌ | ❌ |

两球走位当前消费`two-ball-comfort-refine-full-20261025/final`的舒适度≥85独立消费子集（2026-10-26，见下方补充合同），`layoutID＋cellID`标识内容，`comboIndex`仅行内关联；每题B只放一颗。默认轨迹模式，推荐逐条先经真实三球复核再使用；自由模式固定第二袋，实际C停点按源几何D=第二球到锚点距离/cos(C→假想球, B→锚点)计算，越低越好，失败null，25°不限制用户结果。独立TB01压缩payload冻结版本、当前题、每路线首答/跳过、最新完整三球回放、输入和扣额凭证；重打不覆盖首答。2D独立20题/日，首次提交或跳过成功落盘按题实例扣1，已扣题全部路线仍可练；3D及自由练习数量Pro。自由续段最多10题或512KB开始续段，单记录硬上限1.45MB；源gzip分片只读、运行缓存最多2片。历史仅本段摘要；现有TrainingSession DTO传输、owner迁移注册新kind，不计真实准确率/周目标。生成脚本不改。

分离角score为可选版本化快照（DTW70/F30、厘米距离、匹配长度、样本数）；缺失是旧版未评分，不能补0。首杆均分不被重打覆盖；自由续段携带累计评分和/数量，历史仅计算本段。分离角练习使用独立版本化`sourcePayloadSnapshot`，冻结题目、真实原始物理记录和首次/最新尝试，按`ownerKey`隔离。未答草稿仅本地；首个完整试打成功落盘后沿现有会话队列同步，日历显示已练题数、时长与本段首杆均分，不生成题目明细。免费2D独立20题/天、3D与自由练习Pro；首次有效结果落盘计题，重打/回放/恢复幂等。两正式模式的记录、偏好和布局身份分开。详见`docs/ADR-separation-practice.md`，不沿用准度的固定打点或正确率口径。

准度练习复用 `TrainingSession` 的版本化 `sourcePayloadSnapshot`，保存题目、配置、题目基准打点、用户打点草稿、实际尝试打点、原始方向和力度、实际事件与结果；不创建 `DrillEntry` 或 `AngleTestResult`。输入先持久化再计算，结果先持久化再播放；重复回调、回放和恢复不得重复计分。保存与恢复校验会话 `id`、当前 `ownerKey` 和载荷版本；不认识的载荷保留并提示，禁止静默重算历史。未出杆草稿仅本地恢复，不入历史或同步；开始出杆后沿用已有会话同步传输。历史日历独立显示“模拟练习”，与真实球台、认知练习和工具活跃度分别呈现。2D有效尝试幂等计入共享每日免费额度，3D入口使用Pro权限。

2026-12-04 准度计时修正：payload v1兼容增加可选`activeSeconds`和`legacyDurationMinutes`。新轮按页面前台有效练习累计单调经过秒数，设置、布局编辑、独立回放、总结、离页和后台暂停；2D/3D共用同轮。持久化分钟为有效秒数累加后向下取整，不使用`updatedAt-startedAt`。旧字段缺失时以原TrainingSession已存分钟一次冻结兼容基线，后续只叠加新增有效时间；旧基线不宣称准确，不批量清洗或恢复已删除历史。运行起点仅进程内存在，恢复只读累计值；草稿、首答、owner与同步同意合同保持。实施与验证边界见`tasks/account-data-reliability-20261204/B1.md`，全链路/真机结果仍按该方案后续批次验收。

2026-10-23自主击球补充（ADR-P18-11、DR-428）：击球设置默认开放高低杆/左右塞，与出题同轴双向互斥；未开放轴保留题目精确坐标。可选draftTip缺失回退题目，Attempt.exactTip冻结实际输入；类别不能再要求与题目相同，须校验实际坐标合法且锁定轴不变。旧配置保留出题轴，其余轴开放；历史成绩不重算，重打只恢复上杆输入并练习，回放用冻结打点。沿用载荷v1可选字段扩展，无SwiftData schema/DTO变更。

2026-10-21题库现行合同（ADR-P18-10）：六场景入口仅加载`training-grid-bank.json`与manifest，不回退旧proof库。资源只保存生成几何、掩码和逐球形组合ID，不保存解/轨迹；角袋为几何候选，中袋为中杆固定生成方向五次力度直进筛选。抽题权重独立于库存量，先校准组合概率再在组合内无放回抽20球。`generationAngle`/组合ID是生成分类，`angle`/题目答案为按正式有效入袋点重算的真实切角，生成P不可进入评分/辅助线。固定打点在抽球后按正式方向的可行域分配，开启轴向内随机；默认中杆不可行时允许向上避让，无可行点先同组合换题；有界搜索仍未命中时本轮暂排该组合，在所选条件内重校准并明确提示。题目与尝试可选exactTip保存精确x/y和避让标志，显示／冻结／击球／回放不得降回九类固定值，旧记录缺此字段时仍读旧值；不将其ID称为物理证明；旧训练快照保持可读，内容SHA变化要求重新开始，不重算历史成绩。


**`tool` 类只记日期与时长，不产生 `DrillEntry`，不记任何成败。**

2026-10-15蛇彩专页例外（用户明确授权）：最近10次模拟练习结果仅存本机 `snakePractice.history.v1`，另有1条活动局检查点；它不创建 `TrainingSession` / `DrillEntry`，不属于上述三类会话，不计准确率/周目标或云同步。重打可继续同局并正常计分，重开/退出结束旧局，但从未出杆的局不写记录或中断检查点；已出杆零进球仍记录（2026-10-16修订）。边界详见 `tasks/table-page-adaptation/SNAKE-PRACTICE-PLAN-20261015.md` v1.3。

**裁定理由**：「打/解」四处（自由走位进袋模式、自由击球、打一走二想三、动作库试打）
确实有 `objectPocketed` 进袋判定，但那是**物理引擎在手机上算出来的**——用户可反复试、
调力度重来、不满意就撤销，进袋率天然虚高，与真实球台成绩不可比。混入统计会污染水平评估，
且可能诱导"刷模拟器涨数字"而非去球台练。记录时长的目的是**运维与产品优化**（用户 2026-08-06）
以及避免日历活跃度盲区。

⚠️ **合规连带**：`tool` 时长经 `BackendSyncService` 上传（✅ D9 已裁定 2026-08-06：上传），
属"使用数据/产品交互"类个人信息，**须在 H-09 隐私政策与 H-12 App Store 隐私问卷中如实声明**
（已转记入 `tasks/HUMAN-REQUIRED.md` 对应条目）。

分离角自由练习传输分段（2026-10-22）：每10题或SP01载荷达到512 KB，在下一题边界原子保存已完成段和新草稿段。`completedQuestionOffset`仅用于连续题号/总结，不作为该段历史题数；各段独立TrainingSession/首答集合/时长。未答续段仍不上传，兼容旧载荷缺省offset=0。

### 5.4 跨 drill 聚合口径 — ✅ 已裁定（D1，2026-08-06 用户拍板）

**删除全局单一准确率，改按 category 分组展示。** 不同类别的计量单位（球/局/次）
加在同一分母无物理意义（Ghost Game 的局 vs 直线球的球）。统计页不得再出现
跨全部 session 的单一比率；实现落 v29 W6（`StatisticsViewModel.overallSuccessRate` 为改点）。

2026-11-30（v78.2用户裁定）：会话主要分类仍按动作条目数量最多者选取；最高数量并列时按现有 `DrillCategory.allCases` 顺序（基础、准度、杆法、分离角、走位、控力、特殊球路、综合球形）确定。分类天数Top3天数并列也按此顺序；未知分类在已知分类后按原始标识排序。历史标记、详情与两套统计读取一致。只消除原字典遍历的随机性，不改变训练天数去重、计分、分子分母、单位、时长或原记录。

### 5.5 达标线定义与层级 — ✅ 已裁定（D2，2026-08-06 用户拍板）

**机读化；挂球形级，drill 级兜底。** `DrillSet.passMade/passTotal` 快照字段两种层级均可表达
（挂 drill 级即同一 drill 各组同值，挂球形级即逐组不同），schema 不需再改。
**内容侧 72 条 drill 暂不补机读达标线**：录入时 `passMade/passTotal = 0` 表示「未设定」，
内容补齐另立批次；补齐前展示层不得把 0 渲染成「达标线 0」。

### 5.6 训练剂量口径（2026-08-09 用户裁定 D11–D13）

> 立此节前，`sets.defaultSets/defaultBallsPerSet` 与球形结构的关系是 §1.1 推论 3 留的空白
> （「不得冲突」但没定义什么叫冲突）。本节把它补成可机检的口径，**I6 就此定稿**（见 §7）。

#### 5.6.1 剂量下沉到球形级（D11）

**训练剂量的语义单位是「球形」，不是「drill」。** drill JSON 的 `sets` 块结构：

```
sets: {
  defaultSets:        Int      // 汇总兜底 = Σ perFormation[].defaultRounds
  defaultBallsPerSet: Int      // 汇总兜底 = 主球形的 ballsPerRound
  perFormation: [              // 可选；有序列的 drill 必须写（I6a）
    { token, mode, ballsPerRound, defaultRounds }
  ]
}
```

- `token` 与序列文件名 token（§3.1）同一取值，**不是新标识符**；
- 两个汇总兜底字段**保留不删**：未展开球形的场景（列表卡、详情规格行、旧调用方）仍读它们。
  它们是**派生值**，与 `perFormation` 冲突时以 `perFormation` 为准。

#### 5.6.2 两种训练模式（D12）

| `mode` | 一轮 = 什么 | `ballsPerRound` 取值 | `defaultRounds` 取值 | 门禁 |
|---|---|---|---|---|
| `sequence` | 按序打完该球形序列的全部杆（整链一遍） | **锁死 = 序列实测杆数** | 整链重复遍数（人工定，表中多为 8） | I6b 几何锁死，阻塞 |
| `repetition` | **一个位置**：重复该位置同一击球 `ballsPerRound` 次 | **∈ [8,15]，默认 15**；非 15 须 `doseNote` | **= 序列实测杆数（轮 = 位置，位置全覆盖）**；例外须 `doseNote` | I6b 形状约束，阻塞（v34 R13/D18） |

判定依据（v31 R7，人工逐条；v34 填写表逐行人工复核）：走位链形态 → `sequence`；
独立阶梯 / 变式目录 / 多形单杆 → `repetition`。

⛔ **`sequence` 型的 `ballsPerRound` 必须取序列实测杆数，禁止手抄或估算**
（取值走脚本，口径同 §1.2 红线 3）。写 4 杆序列却标 10 球，正是本节要消灭的偏差。

**剂量数值真源（2026-08-11 用户裁定 D16，v34）**：`tasks/训练量填写表.md`
（2026-08-11 03:03 定稿版，用户逐球形手填，已入库封存）。重复型 = 每位置 15 颗 ×
轮数 = 杆数；走位链 = 每轮球数 = 杆数 × N 轮（N 以表为准）。表定稿后不再改，
数值变更走 `问题集合_v34.md` 版本记录。

**`doseNote` 例外机制（2026-08-11 用户裁定，v34 R3）**：有意偏离默认形状的球形，
必须在 `perFormation` 该条目写可选字段 `doseNote: String` 说明理由；门禁 I6b 凭
note 豁免「非 15」与「轮数 ≠ 杆数」两项（带外 `ballsPerRound ∉ [8,15]` 不可豁免）。
已知例外：`drill_c002`（8×9，每位置 8 颗）、`drill_c022` 球形 1（15×5，1 杆序列打 75 颗）。

**~~阶梯型 `repetition` 的上界放宽（D15）~~ —— 已被 D16 取代（2026-08-11，v34）**：
阶梯的每一档就是一个位置，按「轮 = 位置」口径 `c020`/`c078` 由 16×3 改为 15×16，
不再需要上界放宽；`relaxed_upper()` 已从门禁脚本删除。

#### 5.6.3 ~~总量护栏（D13）~~ —— 已作废（2026-08-11 用户裁定 D18，v34）

~~单条 drill 单次训练总量 = `Σ (ballsPerRound × defaultRounds)`，目标区间 40–60 球。~~

D13 作废，替换为**形状约束**（v34 R13，阻塞级，实现于 I6b）：

- 重复型：`ballsPerRound ∈ [8,15]`（默认 15，非 15 须 `doseNote`）且
  `defaultRounds == 序列实测杆数`（例外须 `doseNote`；无序列/空序列 drill 豁免，§5.6.4）；
- 走位链：维持 I6b 几何锁死（`ballsPerRound == 杆数`），轮数人工定；
- **不再有 drill 级总量区间**：总量由填写表真源逐球形决定（全库 9493 球，
  中位 75/球形），门禁不看总量、只看形状。

#### 5.6.4 无序列 drill 的豁免

§8.5 登记的无序列 drill（及 0 杆序列）**人工定量**：`perFormation` 可省略，只写两个汇总值；
豁免 I6a/I6b，钉到 drillId 走棘轮基线。豁免不等于随意——量值仍需逐条附理由。

### 5.7 执行负荷（六轴，2026-08-13 用户裁定 D-v37-1=A，v37 W0）

> 六轴是「这条动作在哪些方面费力」的**负荷量表**，不是动作分类。
> 分类仍看 `category`（§3.3）。**不合成总分、不做跨类唯一排序。**
> 本轮 v1 由人工按本节锚点打分；从几何 / `shotIntent` 自动计算是远期，不在本契约实现范围。

#### 5.7.1 六轴定义

| 轴 | JSON 键 | 含义 |
|---|---|---|
| 进球 | `aim` | 瞄准窗口：切角 × 距离 × 袋口 |
| 杆法 | `cue` | 纵向旋转与穿透（高/中/低杆，跟/定/缩） |
| 加塞 | `spin` | 侧旋及瞄准补偿 |
| 走位 | `position` | 母球任务：落点松紧 × 吃库数 × 链长 |
| 约束 | `constraint` | 打法标准度之外的额外限制 |
| 力度 | `speed` | 速度控制的精度和跨度，**非「打得重」** |

各轴独立取 **0–4 整数**。允许「进球 4、加塞 0」。0 = 该轴基本不参与；4 = 该轴上全库接近上限。

#### 5.7.2 锚点表

**进球（`aim`）**

| 分 | 锚点 |
|---|---|
| 0 | 几乎不考进袋（纯姿势、纯停球、纯防守布置） |
| 1 | 近/半台直线或很小切角，角袋 |
| 2 | 中台，或中等切角（约半球厚）；中袋直线也算 2 |
| 3 | 远台，或明显薄球（约 45°+），或远台中袋 |
| 4 | 极薄、远台薄切、远台中袋极限 |

**杆法（`cue`）**

| 分 | 锚点 |
|---|---|
| 0 | 中杆，无跟无缩要求 |
| 1 | 轻高杆/轻定杆，近台能做出效果 |
| 2 | 稳定定杆或中等跟/缩，距离中等 |
| 3 | 远台跟球、明确低杆缩回 |
| 4 | 远台大力低杆、穿透 + 长回缩 |

**加塞（`spin`）**

| 分 | 锚点 |
|---|---|
| 0 | 无侧旋 |
| 1 | 轻塞，无补偿要求 |
| 2 | 明确塞量，短距，补偿可感知 |
| 3 | 中长距带塞进球（需系统补偿挤偏/让点） |
| 4 | 大塞量 + 远台 + 精确补偿（加塞挤偏极限、塞走位综合） |

**走位（`position`）**

| 分 | 锚点 |
|---|---|
| 0 | 母球无任务（独立重复复位型） |
| 1 | 粗略方向要求（停在半张台内） |
| 2 | 明确落点区（一颗球范围级），不吃库或一库 |
| 3 | 精确落点 + 多库，或 3–5 杆连续走位链 |
| 4 | 三库以上走位、长链（蛇彩/清台级）、窄容差落点 |

**约束（`constraint`）**

| 分 | 锚点 |
|---|---|
| 0 | 无额外约束 |
| 1 | 轻约束（近库、稍别扭手架） |
| 2 | 贴库击球、明显障碍绕行、指定顺序 |
| 3 | 翻袋/借力/组合球等非标进球方式 |
| 4 | 跳球、多重障碍、极限贴库 + 非标方式叠加 |

**力度（`speed`）**

| 分 | 锚点 |
|---|---|
| 0 | 力度不是训练目标，中小力打进即可 |
| 1 | 只要别太冲/太软，无停点标尺 |
| 2 | 明确分档（轻/中/重），或短距停点要重复打出 |
| 3 | 五档级标尺，或软打控位、强力高/低杆作为主题 |
| 4 | 全力度走位综合，或极软与极冲在同一动作里都要准 |

**邻轴边界备忘**（打分时盯住，禁止为「看起来合理」挑一个轴记账）：

- **大力低杆** = 杆法与力度都可高（缩得出 ≠ 力打得透）。
- **短距走位 vs 轻推** = 走位管「必须停在哪」、力度管「标尺是不是主题」。
- **贴库薄切** = 进球与约束都记，不挑一个。
- **三库走位 4 不自动力度 4**（除非课就是练标尺）。

锚点表微调必须升本节契约版本并在校准集文首列 delta；禁止只改分数不改锚点。

#### 5.7.3 打分对象口径（D-v37-1 = A，球形级真源）

**真源单位是球形，不是 drill。** 全库 105 球形逐一打分。

- **禁止**把六轴从不同球形拼成一条合成雷达（例如进球取球形 A、加塞取球形 B）。
- **drill 雷达** = **代表球形的实分**（见 §5.7.5）为数据源；**上屏展示分 = 存储分 + 1**（1–5，D-v37-6），半径比例 = 展示分 / 5。存储分、门禁、排课比较仍用 0–4。禁止把展示分写回 JSON。
- **组课约束** = 该课实际引用的各球形在**每一轴上独立取 max**（六次 max，仍不合成总分）。
  用于排课门禁（热身 ≤ 主课，I13 ②）的包络，不是展示用雷达。六轴 scalar 不再卡周。

**走位链取分**（`mode == sequence`）：

- 进球 / 杆法 / 加塞 / 力度 = 链上**最难一杆**；
- 走位轴看**整链**（库数、链长、落点松紧）。

**独立重复复位型**（`mode == repetition`，每杆重摆）：

- 若母球**无走位任务**（进袋/杆法/姿势检验后摆回）：走位轴**必须低**（0，或至多 1 若原文写了粗略停区）。
- 若母球**有走位任务**（如独立三库停位阶梯）：走位轴按该任务的库数/落点打，**不因「每杆重摆」自动归零**。
- 进球 / 杆法 / 加塞 / 力度取该球形阶梯上**最难一档**（与走位链「最难一杆」同构）。

打分必须能追溯到本节锚点行，并引用 `description` / `coachingPoints` / `standardCriteria` / 序列 `mode` / 精讲要点中的已读原文。禁止只凭 `nameZh` 打分。无序列则在理由里写「无序列，依据元数据」。

#### 5.7.4 `load` 字段 schema（W0 定名；W1 才写入生产 JSON / Swift / MODEL_SPEC）

六轴挂在**球形级**，落在 `FormationDose` **之内**（与 `token` / `mode` / `doseNote` 并列）：

```
load: { aim, cue, spin, position, constraint, speed }   // 六个 Int，值域 0–4
```

有 `perFormation` 的 drill：

```
sets: {
  defaultSets: Int,
  defaultBallsPerSet: Int,
  representativeToken: String?,   // 可选；缺省 = perFormation[0].token
  perFormation: [
    { token, mode, ballsPerRound, defaultRounds, doseNote?, load }
  ]
}
load: { aim, cue, spin, position, constraint, speed }   // drill 级代表分（派生，必须等于代表球形实分）
```

JSON 示例（示意，**不得写入** `QiuJi/Resources/Drills/**/*.json`，待 W1 与 I10 `MODEL_SPEC` 同步后才写生产内容，FL-029）：

```json
{
  "id": "drill_c075",
  "sets": {
    "defaultSets": 17,
    "defaultBallsPerSet": 15,
    "representativeToken": "manual01",
    "perFormation": [
      {
        "token": "manual01",
        "mode": "repetition",
        "ballsPerRound": 15,
        "defaultRounds": 7,
        "load": { "aim": 2, "cue": 0, "spin": 3, "position": 0, "constraint": 0, "speed": 1 }
      }
    ]
  },
  "load": { "aim": 2, "cue": 0, "spin": 3, "position": 0, "constraint": 0, "speed": 1 }
}
```

无 `perFormation` 的无序列 drill（§5.6.4 / §8.5）：**只写 drill 级 `load`**，不写 `sets.representativeToken`，也不另建平行数组。

```json
{
  "id": "drill_c059",
  "sets": { "defaultSets": 6, "defaultBallsPerSet": 15 },
  "load": { "aim": 0, "cue": 0, "spin": 0, "position": 0, "constraint": 4, "speed": 1 }
}
```

⛔ W0 / 任何未同步 `MODEL_SPEC` 的批次，禁止把 `load` / `representativeToken` 写入生产 drill JSON（检查器忽略未知键，spec 外的键是盲区，FL-029）。

#### 5.7.5 代表分选择规则（确定性，W1 门禁 I12 可检查）

**规则（写死，禁止「感觉上最能代表」）**：

1. 若 `sets.representativeToken` 有值：代表球形 = 该 token，且必须存在于 `perFormation`。
2. 若缺省：代表球形 = `perFormation[0]`（数组字面量第一项，稳定、与 JSON 书写顺序一致）。
3. **drill 级 `load` = 该代表球形的 `load` 六元组原样拷贝**（I12：drill 代表分 = 某球形实分）。
4. 无 `perFormation`：drill 级 `load` 本身即唯一真源，不派生。

推荐：代表球形选「该动作教学主线」的那一形（通常是 `perFormation[0]` 或显式写出）；不得为了雷达好看改选更高分球形，除非 `representativeToken` 显式改写。

门禁 I12 落 **v37 W1**（字段齐全、值域 0–4、代表分等于某球形实分、组课 max 可派生；构造性违反实证 exit 1，FL-031）。

#### 5.7.6 雷达展示映射（D-v37-6）

存储分 `s ∈ [0, 4]`。动作页雷达**只改展示**：展示分 = `s + 1` ∈ `[1, 5]`，半径 = 展示分 / 5。因此存储 0 仍占最内环，不塌成点。JSON / I12 / 排课比较**一律用存储分**。禁止把展示分写回 JSON。上屏节标题为 **「难度画像」**（副题「这项动作难在哪」）；契约层仍称执行负荷。

---

## 六 内容变更规则

1. **序列变更后必跑**：`make tryout-sync` → `make verify-tutorials` → 修复 C4 不一致 →
   `verify_manual_formations.py` 复核覆盖矩阵。
2. **球形增删属破坏性变更**：会使已有用户记录的球形归属失效。
   在 §5 口径裁定（含历史记录解引用策略）落地前，**避免对已发布 drill 做球形重划分**。
   **v31 W0 起范围扩大**：token 已成为**计划外键**（§6.6），删球形还会打断按球形引用的计划条目。
   删除或重命名任何球形 token 前，必须先扫 `Resources/Plans/plan_*.json` 的
   `dose.formations[].token` 引用（门禁 I11 计划校验，见 §7），有引用则先改计划再删球形。
3. **drill 内容重构沿用原 `drillId`**，不新建 id（既有惯例，见 c053 profile `_note`）。
4. **产物目录禁止手改**：`DrillBoards/`、`DrillTutorials/`、`Previews/`、`Videos/`、
   `DrillThumbnails/`、`TutorialFigures/` 一律由脚本生成；手改会在下次同步/回填时被覆盖。
5. **配图母版与发布图分家（v25 D-v25-14）**：`DrillTutorials/` 是 PNG 母版（含孤儿帧，
   约 4.9 GB，不进包不进 git）；**进包的是** `TutorialFigures/`（仅被精讲引用者，HEIC q70，
   约 112 MB，进 git）。folder reference 整目录打包、无法挑文件，两者必须分目录，否则
   633 张孤儿帧必然进包（包体曾因此达 5.43 GB，超 App Store 未压缩上限）。
   ⛔ 新增/替换精讲引用后必须跑 `make tutorial-figures`，否则 App 里是旧图或缺图；
   `make verify-gate` 会以「未发布 / 过期 / 多余产物」拦截。

### 6.5 历史记录解引用 = 存快照（2026-08-06 用户裁定，原 D6）

用户训练记录**在写入时冻结其依赖的内容定义**，不在展示时回查当前内容。

**必须快照的字段**（内容改版后历史记录仍能自洽解释）：

- drill 身份：`drillId` + 记录时的 `drillNameZh`（`DrillEntry` 已有，保持）；
- 球形身份：球形 `token` + 记录时的球形显示名；
- 计分依据：记录时生效的达标线与计量口径（具体字段随 §5 口径定稿后确定）。

**推论**：

1. 内容改版**不回溯改写**任何已有记录；球形被删除后，历史记录仍按快照正常显示。
2. 展示层**禁止**用 `drillId`/`token` 去当前内容里查名称或达标线来渲染历史记录——
   那是活引用，与本裁定冲突。当前内容仅可用于「跳转到该 drill」这类导航意图。
3. 快照带来的存储冗余是可接受成本（已知取舍）。
4. 本裁定须在**首批真实用户数据产生前**落地；之后再改需写数据迁移。

### 6.6 动作库与计划的绑定模型（2026-08-09 用户裁定 D14）

**drill JSON 是训练剂量的唯一真源。计划（官方 + 自定义）不得再存裸球数。**

> **v31 W5 已切净**：`PlanDrillRef` 不再有 `sets`/`ballsPerSet` 字段，`TrainingDoseResolver`
> 不再有旧格式兼容路径。JSON 里再写这两个键既不生效、也会被门禁 I11 直接 FAIL。
> ⚠️ 注意区分：drill 侧的 `sets.defaultSets` / `sets.defaultBallsPerSet` 是 §5.6 规定的
> **汇总兜底保留字段**，不在删除范围内。

| 层 | 存什么 | 不存什么 |
|---|---|---|
| drill JSON `sets.perFormation` | 每球形 mode / 每轮球数 / 轮数（+ 可选 `doseNote`） | — |
| 官方计划 `PlanDrillRef.dose` | `formations: [{token, rounds, ballsPerRound?}]`（选球形；`ballsPerRound` 仅 repetition 衰减）；结构上仍允许 `roundsPerFormation`，但**官方计划一律不写**（v34 R9，完整剂量即默认 1 倍） | ⛔ `sets` / `ballsPerSet` |
| 自定义计划 `CustomPlanDrill` | `roundsPerFormation: Int`（倍数，默认 1） | ⛔ `sets` / `ballsPerSet` |
| 训练记录 `DrillSet` | 展开后的 `targetBalls` + 球形快照 | — |

**`roundsPerFormation` 语义重定义（2026-08-11 用户裁定 D17，v34 R9，B 方案）**：

- 字段**保留**（不做 Schema V4 迁移），默认 1；
- 语义由「每球形轮数（覆盖 `defaultRounds`，会砍位置）」改为「**整个动作重复几遍（倍数）**」：
  展开 = 内容侧完整剂量 × 倍数，**位置永远全覆盖**，任何取值都不会砍掉某个位置；
- `dose.formations` 按 token 选球形的能力保留，但逐球形 `rounds` **不得低于**该球形
  内容侧 `defaultRounds`（低于 = 砍位置 = I11 FAIL，阻塞级）；
- 消费方（`TrainingDoseResolver` 等）改造落 v34 W4。

**复习课次减量例外（2026-08-13 用户裁定 D-v37-2=B，v37 W0 锁语义，实现落 W4）**：

v34 R9「位置永远全覆盖 / `formations[].rounds ≥ defaultRounds`」对**首次引入课次**仍然成立。
为表达「同一动作后续课次衰减复现」（课次级、可跨周），增加**显式标记**例外：

- **标记字段**：`PlanDrillDose.decay: Bool`（可选；缺省或 `false` = 非衰减）。
  挂在 `PlanDrillDose` 上，不挂 `PlanDrillRef`，也不复用 `SessionPhase.type == "review"`
  （后者是「复盘记录」相位，与衰减复现不是同一语义，禁止撞名）。
- **`decay: true` 的可调维按 mode 分叉（v38 R7 / D-v38-4=A）**：
  - **`repetition`**：`formations[].rounds` **必须 ≥** 内容 `defaultRounds`（位置全覆盖，decay 也不砍杆）。
    减量写可选 `formations[].ballsPerRound`（每位置颗数，须 ≥1 且 ≤ 内容 `ballsPerRound`）。
  - **`sequence`**：允许 `formations[].rounds <` 内容 `defaultRounds`（降整链遍数，≥1）。
    **禁止**写出与内容不等的 `ballsPerRound`（杆数 = 链长，I6b 锁死）。
- **首次引入不得借例外减量**：同一 `drillId` 在一份官方计划中**第一次出现**的课次
  必须完整剂量（不得标 `decay: true`，且 repetition 的 `rounds ≥ defaultRounds`、
  不得写低于内容的 `ballsPerRound`）。
- 本例外不改变 `roundsPerFormation` 的倍数语义，也不允许用它表达减量（官方计划仍一律不写该键）。
- 代码 / `MODEL_SPEC` / `_dose_errors` / `TrainingDoseResolver` 已于 **v38 W1** 按上表分叉。
  I13 展开球数计入计划侧 `ballsPerRound` 覆盖。

示意（repetition 衰减：8 位置 × 15 颗 → 8 × 10）：

```json
{
  "drillId": "drill_c001",
  "dose": {
    "decay": true,
    "formations": [{ "token": "manual01", "rounds": 5, "ballsPerRound": 10 }]
  }
}
```

**为什么这不违反 §6.5 快照裁定**：计划 → 训练是**激活时解析的活引用**，
解析结果在落 `DrillSet` 时才快照冻结。§6.5 约束的是「已落库的历史记录不得回查当前内容」，
计划本身不是历史记录。

**推论**：

1. 计划里改不动实际球数——要改量就改轮数，或去改 drill 内容。这正是本裁定的目的：
   消灭「c020 单球形 16 杆却写 4×10」这类计划与内容各说各话的偏差。
2. 按球形引用（`dose.formations`）使**球形成为难度阶梯**：计划可以第 1 周只练 `manual01`，
   第 3 周加 `manual02`。代价是 token 升级为计划外键（§6 规则 2 的删除连带）。
3. 未在 `dose.formations` 中列出的球形，本次训练**不展开**。
4. 持久化影响：`CustomPlanDrill` 的字段变更走 SwiftData V2→V3 迁移（ADR-v31-01，
   折算 `rounds = max(1, sets / 球形数)`，无球形声明按 1 球形算）。

---

### 6.7 v63 进袋裁定与呈现记录

依据 `tasks/phases/P10-physics-content-pipeline.md` ADR-P10-14/15（2026-09-14）：

- 默认求解采用平面判据；进袋时刻、球标识、袋标识及规则结果同源于平面记录 `pocketEntries`。显式 `spatialPockets` 保留独立回归，不得把其捕获断言套在默认模型上。
- 网兜下落、支架落位及先进先出属于派生呈现，只能追加运动区间，不能反向改变 `objectPocketed`、进袋事件、评分或规则结果。支架克隆节点不是新增业务球。
- 对有完整可行求解的序列，实时与导出杆末采用预测终位；实时连续接续使用实际已停稳球位，作者明确换球形及逐杆导出使用该杆保存的 `before`。保存的 `after` 与当前求解不一致时，不能回写内容或强制判进来消除差异。录制方向缺失或非法时实时提示该杆失败，视频拒绝导出，不用旧 `after` 冒充定向模拟。
- 实时与导出须使用相同的裁定与派生呈现语义；跨杆支架库存的导出接入仍属 W17 未完成项，不能因单杆尾迹一致而宣布全部同源验收。

## 七 不变量清单（应接为门禁）

| # | 不变量 | 现有检查 | 状态 |
|---|---|---|---|
| I1 | 精讲球形数/杆数 == 序列实际值 | `verify_tutorial_sync.py` C4 | ✅ 有，✅ **已接门禁**（v26 W13 转正） |
| I2 | 出片输入与帧证据匹配（仅排除analysis）；无证据则产物不早于源序列 | C1 | ✅ 有，✅ **已接门禁** |
| I3 | 回填图与产物图字节一致 | C2 | ✅ 有，✅ **已接门禁** |
| I4 | 精讲 `image` 指向最新图 | C3（含失效引用棘轮） | ✅ 有，✅ **已接门禁** |
| I5 | 精讲 formation token ⊆ 序列 token 集合 | I5（v29 W9 新增） | ✅ 有，✅ 已接门禁（legacy 豁免已于 v26 清空） |
| I6a | 有序列 drill 的 `sets.perFormation` token 集合 == 该 drill 的序列 token 集合（无序列 drill 不得写 `perFormation`） | I6a（v31 W4 新增） | ✅ 有，✅ **已接门禁**（棘轮豁免 `i6a_token_mismatch_exempt` 为空） |
| I6b | `mode == sequence` 的球形 `ballsPerRound` == 该球形序列实测杆数（`len(steps)`）；`mode` 取值 ∈ {sequence, repetition}；**`repetition` 型形状约束（v34 R13/D18，阻塞）**：`ballsPerRound ∈ [8,15]` 且（非 15 或 `defaultRounds ≠ 杆数` 时须 `doseNote`） | I6b（v31 W4 新增；v34 W0 加形状约束） | ✅ 有，✅ **已接门禁**。空序列球形与无序列 drill 按 §5.6.2/§5.6.4 **规则性豁免**（不入基线）；`repetition` 型豁免的只有几何锁死（门禁输出「规则豁免 N」），形状约束照常阻塞；棘轮豁免 `i6b_shots_exempt` 为空 |
| I7 | profile formation 集合 == 序列 token 集合，或 profile 标记为已退役 | I7（v29 W9 新增） | ✅ 有，✅ 已接门禁（孤儿 profile 已退役，豁免已清空） |
| I8 | `Bundle/DrillBoards` == `content/.../sequences` 的 `drill_c*.json` 子集 | I8（v29 W9 新增） | ✅ 有，✅ 已接门禁 |
| I9 | 每个 `index.json` 登记的 drill 至少有 1 个序列，或在豁免名单内 | I9（v29 W9 新增） | ✅ 有，✅ 已接门禁（豁免见 §8.5） |
| I10 | 全部 bundled drill / plan JSON（含各自 `index.json`）能被 App 的 `Codable` 模型解码——必填字段齐全、类型正确 | I10（v30 X-1 新增；v31 W4 扩到 `sets.perFormation` / `secondaryCategories` 与计划侧模型） | ✅ 有，✅ 已接门禁（无豁免） |
| I11 | 官方计划可解析：每条目 `drillId` 存在于 `index.json`、`dose` 结构可解析（`roundsPerFormation` 与 `formations` 恰好二选一、轮数 ≥1）、按球形引用的 token 存在于该 drill 的 `perFormation` token 集合 ∩ 序列 token 集合。**可调维按 mode（v38 R7）**：`repetition` 的 `rounds` 不得低于内容 `defaultRounds`（decay 也不砍位置）；`sequence` 仅在 `decay == true` 时允许 rounds < defaultRounds；`repetition` 可用可选 `ballsPerRound` 降每位置颗数（须 decay 且 ≤ 内容）；`sequence` 禁止改 `ballsPerRound`。**v44 ritual 白名单（只此一条）**：当且仅当 `dose.ritual == true` 且 `drillId == drill_c023` 且 `reviewFrom == plan_beginner` 且 `rounds ∈ {4,6}` 且 `ballsPerRound` ≤ 内容，允许 rounds < defaultRounds，且该计划内首次允许 decay。禁止推广到任意 repetition | I11（v31 W4；v34 下限；v37 decay 例外；**v38 W1 按 mode 分叉**；**v44 ritual 白名单**） | ✅ 有，✅ **已接门禁**。构造性：`i11_repetition_decay_cut_positions` / `i11_sequence_override_balls` exit 1；`i11_repetition_decay_balls_ok` 与 sequence 降遍数放行；`i11_ritual_ok` 放行；`i11_ritual_wrong_drill` / `i11_ritual_no_review_from` / `i11_ritual_rounds_3` exit 1 |
| I12 | 六轴 `load` 齐全、六键值域 0–4 整数；有 `perFormation` 时每球形必有 `load`，drill 级 `load` = 代表球形实分（`sets.representativeToken` 或缺省 `perFormation[0]`）；`representativeToken` 若出现必须 ∈ `perFormation` token 集；无 `perFormation` 时只允许 drill 级 `load`；组课 max 可由被引用球形派生 | I12（v37 W1） | ✅ 有，✅ **已接门禁**（无豁免；构造性违反：缺字段 / 值域越界 / 代表分 ≠ 球形实分 各实证 exit 1） |
| I13 | 官方计划排课规则（v37 R4–R6 + v38 W7 内容层 + **v39 W2** + **v44**）：①**建议周下界**——每份计划内 **focused 首次引入** 不得早于 `docs/research/20260818-v39-语义课表.md` §5 该 `(plan, id)` 的建议周（warmup / `reviewFrom` 咬合不计入新引入；缺表或条数 ≠ 现网 `Drills/index.json` 登记数 ⇒ FAIL）。**六轴 scalar 不再卡周**（只作 ② 热身包络）。②热身≤主课——同 session **非咬合**热身 scalar max ≤ focused scalar max（带 `reviewFrom` 的热身豁免，因 R6 上一档末段可难于下一档开课）；③衰减——同 drill 按课次展开球数单调不增（展开计入计划侧 `ballsPerRound` 覆盖），低于完整剂量必须 `decay: true`，计划内首次不得 `decay`；④`reviewFrom` ∈ `Plans/index.json` 且来源计划实际包含该 drill。⑤**引入序（v38 W7）**：focused 首次引入短 id 序 = `docs/research/20260814-v38-先决与主课名单.md` §3 该计划主课表序。**只比序，不比「建议周」**。⑥**周满（v44）**：每个 `week` 的 `sessions.count == plan.sessionsPerWeek`，且 `{dayNumber} == {1..sessionsPerWeek}`。⑦**日合计（v44）**：同 session 计入时长的 `phase.durationMinutes` 之和 ≥ 75；`countsTowardMinutes == false`（或缺省 `type==ritual`）不计入。⑧**主题禁幽灵（v44）**：`week.theme` 与计划根 `description` 不得含子串 `开球`/`九球`/`跳球`/`解球`/`远台中袋`/`握杆`/`站位`/`手架`（大小写不敏感）。 | I13（v37 W5；v38 W7 落地引入序；**v39 W2 改 ①**；**v44 加 ⑥⑦⑧**） | ✅ 有，✅ **已接门禁**（八条）。构造性：`i13_week_order_drop` 把 c032 首次提前到早于建议周 ⇒ exit 1；对调准度Ⅰ W1/W2 首次 focused ⇒ exit 1；`i13_week_missing_day` / `i13_session_under_75` / `i13_ghost_theme` 各 exit 1 |

> **编号说明**：`问题集合_v31.md` W4 把计划校验称作「I10」，但 I10 已被 v30 X-1 的
> 模型可解码性占用。本契约按既有编号顺延为 **I11**；W4 实施时以本表为准。

**I10 说明（FL-029）**：`DrillContentService.loadDrillFromBundle` 曾用 `try?` 吞掉
`DecodingError`，34/77 条 drill 因缺 `TutorialSection.content` / `TutorialFormation.id`
而**静默不进 App**（动作库只有 43 条），且失败信息仅为「返回 nil」，无法定位字段。
I10 的必填字段表（`verify_tutorial_sync.py` 的 `MODEL_SPEC`）是 Swift 模型的 Python 镜像，
**改 Swift 模型必须同步改它**——检查器忽略未知键，spec 里没有的字段就是盲区。
v31 W4 补齐了 W0 新增的 `DrillContent.secondaryCategories`、`DrillSetsConfig.perFormation`
（含 `FormationDose` 四个字段与 `mode` 的枚举域），并把**计划侧模型**
（`OfficialPlan` → `PlanWeek` → `PlanSession` → `SessionPhase` → `PlanDrillRef` → `PlanDrillDose`
与 `PlanIndex`）一并纳入——计划解码失败会经 `loadAllPlans` 的 `compactMap`
让整份计划从列表里消失，与 FL-029 的「静默不进 App」是同一形态。
Swift 侧同位检查为
`DrillContentValidationTests.test_allIndexedDrills_loadSuccessfully`（失败时打印 codingPath）。

### 7.1 门禁（2026-08-07 v29 W9 落地）

**入口**：`make verify-gate`（= `verify_tutorial_sync.py --gate`），由 git `pre-push` 钩子调用。
本仓库无 CI，钩子是唯一自动阻塞点。

```bash
make -f scripts/Makefile install-hooks   # 每个克隆装一次（git 不跟踪 .git/hooks）
make -f scripts/Makefile verify-gate     # 本地自查，与钩子同一入口
make -f scripts/Makefile invariant-selftest  # 构造性用例：证明每个检查项真会报错
```

- **阻塞项**：C1 / C2 / C3 / C4 / I5 / **I6a** / **I6b** / I7 / I8 / I9 / I10 / **I11** / **I12** / **I13**
  （v31 W4：I6a/I6b/I11 接入；v37 W1：I12 接入；v37 W5：I13 接入）。
- **已知豁免（不阻塞）**：无（v26 W13：`GATE_EXEMPT_CHECKS` 已清空；I9 的 8 条无序列豁免仍在基线文件，属 §8.5 永久登记）。
- **绕过**：只有 `git push --no-verify`（git 内置，钩子无法禁）。用了必须在提交说明或 PR 里写明理由。
- **棘轮**：基线与豁免名单的唯一真源是 `scripts/content_invariant_baselines.json`。
  清单只许缩短、计数只许下调；**新增豁免必须先在 §8 登记并写明解除条件**再改该文件。
  豁免钉到具体 token / formation id，故同一 drill 出现清单之外的**新**偏差仍然 FAIL。
- 任何"已修复"声明仍必须附 `make verify-tutorials` / `make verify-gate` 实际输出。

---

## 八 现存偏差登记

> 本节记录已发现、尚未收敛的偏差。收敛一条删一条，并在 `tasks/PROGRESS.md` 留痕。

### ~~8.1 profile 与精讲双双成为孤儿（11 个 drill）~~ ✅ 已消化（2026-08-07 v26 W0）

~~立档时 11 个 profile drill 与序列全部错位。~~
v26 W0：11 个孤儿 profile 标 `"retired": true`，清空 `i7_stale_profile_exempt`；
精讲按序列重写落 W1–W12。

### ~~8.2 C4 长期 FAIL —— 门禁已知豁免~~ ✅ 已消化（2026-08-07 v26 W13）

~~立档/v29 W9 时 C4 23 条不一致登记为门禁已知豁免。~~
v26 W2–W12 精讲全量迁移后 C4 不一致归零；W13 从 `GATE_EXEMPT_CHECKS` 移除 `C4`，
C4 转为阻塞项。构造性用例证据：`build/v26-w13-logs/verify-gate-c4-probe-FAIL.txt` /
`verify-gate-c4-probe-RESTORE.txt`。

### 8.3 缩略图产物由测试用例生成

`Resources/DrillThumbnails/*.png` 由 `DrillThumbnailRenderer` 烘焙，触发方式是运行
`DrillThumbnailBakeRunnerTests` / `PositionPlaySequenceExportRunnerTests.test_exportAllSequences`。
`tasks/IMPLEMENTATION-LOG.md` 已记录该副作用（跑全量测试会把 PNG 写回仓库）。

**补充（2026-08-06 v29 审核实证）**：写盘测试不止上述两处——
`V21W2BakeTests` / `V21W3BakeTests` / `V21W4BakeTests` 同样无任何 gate，
除写 `DrillThumbnails` 外，其 `patchAnimation` 还会**改写 git 跟踪的
`Resources/Drills/accuracy|cueAction/*.json`**；scheme 无 testplan、无 skipped 列表，
全量测试必跑。另 `DrillBakeRunnerTests` 与 `test_scanFeasibility` 只读不写盘，但跑全量物理。

**问题**：测试带写副作用，无法接 CI（一跑即产生 diff）。
**处置**：拆为显式 make 目标，测试侧改为只读校验；gate 范围须覆盖上述**全部**写盘测试
（已写入 `问题集合_v29.md` W1 范围，v29.1）。

### 8.4 H-21 已过时

`tasks/HUMAN-REQUIRED.md` 的 H-21 要求录制 c053 的 A1–A8 八球形示范击打，
但 A1–A8 序列已于 `8293ef4` 退役，c053 现为 manual01/manual02 两球形人工录制版。
**处置**：关闭或重写 H-21。

### 8.5 现网 3 个 drill 无任何序列，且本质上录不出

现网登记：`c065`（Ghost Game）、`c068`（五球连打走位）、`c070`（全台清台挑战）。
原因：盘面随机/对抗性（Ghost、清台类）。

2026-08-26 暂时下架后不再出现在 `index.json` 的原豁免：`c008`/`c043`（手架）、`c059`（跳球）、`c061`（解球）、`c067`（九球）。备份见 `content/retired-drills/`。

> **v33 W0 棘轮收紧**：`c060` 已录 8 杆合并序列（安全球，全 freeAim）；`c066` 已录 0 杆空序列（仅摆球无击打，仍无可出片内容，见 v33 §七 遗留 L1）。二者已从 `i9_no_sequence_exempt` 移除。

**处置**：需要独立于序列管线的第二通道，不应挂在出片台等待。

### 8.6 「第 N 杆」标题承载两种互斥语义（8 个 drill）

`tutorial.sections` 中 `第N杆` 标题有时指一轮内的第 N 杆（真序列），有时指第 N 个变式。
`drill_c042` criteria 明写"8 种母球起点"却用 8 个「第N杆」节；`drill_c031` 有 13 个同名节。
数据结构上无法区分。

**处置**：随精讲重写时逐个人工判定并统一编码。

### 8.7 采集但丢弃的用户数据

- `DrillSetData.duration`：`DrillRecordView` 实测每组用时，`DrillSet` 模型无该字段，保存即丢。
- `ActiveTrainingViewModel.drillNotes`：声明并维护数组长度，无 UI 绑定、`saveTraining` 不写库。

### 8.8 官方计划无法推进

`UserActivePlan.currentWeek` / `currentDay` 仅在 `init` 赋值为 1；
`TrainingHomeViewModel`、`PlanDetailView` 只读不写；全仓库无推进逻辑，单测断言其为 1。
后果：激活 `plan_fullskill`（12 周 × 5 次 = 60 个 session）后，用户永远停在第 1 周第 1 天。

### 8.9 角度成绩保存吞错误

`GeometricAngleViewModel` 与 `AimingQuizViewModel` 均为 `try? await repository?.save(result)`，
保存失败静默丢题。违反 `00-orchestrator.mdc` 工程底线第 3 条。

### 8.10 自适应画像是孤岛

`AdaptiveQuestionEngine_v1`（各角度区间最近 10 次误差）是 App 内唯一的弱项画像，
诊断价值高于 `AngleTestResult` 流水，但不展示、不同步、不备份，卸载即失。

### 8.11 文档与代码不符

`docs/06-技术架构.md` 描述的 `AngleTestSession / AngleQuestion` 结构在代码中不存在。
**处置**：改为如实描述扁平 `AngleTestResult` + 内存投影 `AngleTrainingSession`。

### ~~8.12 Bundle 同步陈旧~~ ✅ 已消化（2026-08-07 v29 W8）

~~`drill_c073` 球形 1 上游为 7 杆、Bundle 内为 6 杆。重跑 `make tryout-sync` 即可。~~
W8 全量重出片后 `make tryout-sync` 已把 Bundle 球形 1 更新为上游 7 杆（DrillBoards 90 个序列）。

### 8.13 角度成绩同步 DTO 缺字段（2026-08-06 v29 审核发现）

`AngleTestDTO`（`BackendSyncService.swift` L46–59）未包含 `quizType` / `errorMM`，
与 `AngleTestResult` 模型已有字段脱节——后端侧的角度成绩无法按题型区分、无误差值。
**处置** ✅ 已消化（`AngleTestDTO` 于 v29 W5 补齐 `quizType`/`errorMM`/`sessionId`，后端
`AngleTest.js` 同步登记，双端已对齐）。
**「改 DTO 须同步后端 schema」的闭环**（2026-08-12 v36 W1）：同类脱节在 `TrainingSessionDTO`
上又发生了一次——SwiftData V2 起新增的 9 个成绩字段（§4.1）从未进 DTO 与 `TrainingSession.js`，
`unitLabel` 丢失会让恢复数据语义错误。W1 已双端补齐并加编解码回归测试（见 §4.1 落地状态表、
ADR-007）。**根因是没有机器护栏**：DTO `CodingKeys` ↔ mongoose `paths` 无任何比对，两次都靠
人肉走查发现。对齐门禁脚本进 `make verify-gate` 为 v36 W4 待办，未完成前本条不算彻底关闭。

### 8.14 出片回填脚本默认行为与 v25 决策冲突（2026-08-06 v29 审核发现）

`import-engine-export-to-app.py` 的 `--skip-json` **并非默认开启**（`store_true`；
帮助文案写「v25 视频 UI 已下线，默认应开」但代码未开）。漏传该开关会重写 drill JSON 的
`videos[]`，把 v25 W1 已清空的视频引用全部写回。
**处置** ✅ 已消化（2026-08-07 v29 W8）：脚本改为 `argparse.BooleanOptionalAction` +
`default=True`，默认 skip；要写回须显式 `--no-skip-json`。实测不带参数时 66 个 drill 全部
`json=skipped`，带 `--no-skip-json` 则 66 个全部 `json=updated`（风险确实存在）。

### ~~8.15 精讲 image 仍用 legacy 球形命名~~ ✅ 已消化（2026-08-07 v26 W2–W10）

~~立档时 6 个 drill 精讲 `image` 仍用 legacy `fN` token（I5 豁免 + C3 基线 34）。~~
v26 内容批逐条消化：`c012`（W2）/`c014`（W4）/`c005`（W6）/`c030`（W8）/
`c010`/`c022`（W10）；`i5_legacy_token_exempt` 已空，`c3_dead_refs_baseline` = 0。

### 8.16 6 个 drill 的 `animation.pocket` 为空串（v30 X-1 实测）

`drill_c045` / `c049` / `c054` / `c059` / `c060` / `c061` 的 `animation.pocket` 是 `""`，
`DrillContentValidationTests.test_allDrills_pocketValueIsValid` 因此 FAIL。

**时间线**：c054/c059/c060/c061 在 X-1 前就已 FAIL（基线实测，见
`build/x-v30-1-logs/baseline-prefix-7classes.txt`）；c045/c049 是 X-1 修好解码后
**新暴露**的同类存量缺陷——它们的 JSON 一直是空串，只是此前整条 drill 加载失败、
断言压根没跑到。**不是 X-1 引入的新问题。**

**处置**：属内容侧取值缺失，需人工判定各自的正确袋口，另立批次。
`""` 通不过 I10（类型合法，仅取值为空），故 I10 不覆盖此项。

---

## 九 待裁定事项

> 以下需用户拍板；未裁定前 §5 保持占位，相关实现不得开工。

| # | 事项 | 备注 |
|---|---|---|
| ~~D1~~ | ~~跨 drill 聚合口径~~ | ✅ **已裁定 2026-08-06：删全局单一准确率，按 category 分组**，见 §5.4 |
| ~~D2~~ | ~~达标线是否机读化，挂 drill 级还是球形级~~ | ✅ **已裁定 2026-08-06：机读、挂球形级、drill 级兜底；内容侧暂不补**，见 §5.5 |
| ~~D3~~ | ~~录入原语~~ | ✅ **已裁定 2026-08-06：仅计数型**，见 §5.1 |
| ~~D4~~ | ~~走位判据是否量化~~ | ✅ **已裁定 2026-08-06：不量化**，目标区仅供自评，见 §5.1 |
| ~~D5~~ | ~~角度训练是否并入 `TrainingSession`~~ | ✅ **已裁定 2026-08-06：并入**，加 `kind` + `sessionId`，见 §5.3 |
| ~~**D9**~~ | ~~`tool` 类时长是否经 `BackendSyncService` 上传后端~~ | ✅ **已裁定 2026-08-06：上传**（用户拍板，见 §5.3）；合规声明义务转 H-09 / H-12 |
| ~~D6~~ | ~~内容变更时历史记录解引用~~ | ✅ **已裁定 2026-08-06：存快照**，见 §6.5 |
| ~~D7~~ | ~~计划推进规则~~ | ✅ **已裁定 2026-08-06：按完成推进，不按自然日；允许手动跳过/回退**（§8.8 解锁，实现落 v29 W7） |
| ~~D8~~ | ~~球形 token 规范是否重做~~ | ✅ **已裁定 2026-08-06：不做**（成本见 §3.1；`manualNN` 维持既定稳定键） |
| ~~D10~~ | ~~多分类如何承载~~ | ✅ **已裁定 2026-08-07：主分类单值 + 副分类标签（每条 ≤1），统计只记主分类**，见 §3.3（v31 R1） |
| ~~D11~~ | ~~剂量挂 drill 级还是球形级~~ | ✅ **已裁定 2026-08-07：下沉到球形级**，`sets.perFormation`；两个汇总值降级为派生兜底，见 §5.6.1（v31 R3） |
| ~~D12~~ | ~~一轮的语义~~ | ✅ **已裁定 2026-08-07：sequence / repetition 二分**；sequence 型每轮球数锁死 = 序列实测杆数，见 §5.6.2（v31 R3/R7） |
| ~~D13~~ | ~~单动作训练量基准~~ | ✅ **已裁定 2026-08-07：中等上调 + 总量护栏 40–60 球、轮数向下取、下限 1 轮**，见 §5.6.3（v31 R2） |
| ~~D15~~ | ~~`repetition` 型 10–15 带与超长阶梯（16 档）冲突~~ | ✅ **已裁定 2026-08-09：阶梯型上界放宽到档数**（`max(15, 档数)`，「一轮 = 走完一趟阶梯」），见 §5.6.2（v31 W4）；落地仅 c020/c078 两处 |
| ~~D14~~ | ~~动作库与计划如何绑定~~ | ✅ **已裁定 2026-08-07：计划只存强度系数，激活时由内容解析、落库快照**；token 升级为计划外键，见 §6.6（v31 R4/R6） |
| ~~D16~~ | ~~剂量数值口径（旧 40–60 球护栏与实际训练强度不符）~~ | ✅ **已裁定 2026-08-11：全库重定——重复型每位置 15 颗 × 轮数 = 杆数；走位链每轮 = 杆数 × N 轮**；数值真源 = `tasks/训练量填写表.md`（03:03 定稿版），见 §5.6.2（v34 R1/R2；例外 c002/c022 走 `doseNote`，R3） |
| ~~D17~~ | ~~`roundsPerFormation` 在「位置全覆盖」口径下的语义~~ | ✅ **已裁定 2026-08-11：B 方案——字段保留、默认 1，语义改为「整个动作重复几遍（倍数）」，位置永远全覆盖**；官方计划一律不写；`formations[].rounds` 不得低于内容 `defaultRounds`（I11 下限），见 §6.6（v34 R9） |
| ~~D18~~ | ~~总量护栏 D13 与逐球形真源剂量冲突~~ | ✅ **已裁定 2026-08-11：D13 作废，改形状约束**（重复型 bpr ∈ [8,15] 默认 15 + 轮数 = 杆数，阻塞级入 I6b；D15 阶梯放宽同批被取代），见 §5.6.3（v34 R13） |
| ~~D-v37-1~~ | ~~六轴打分对象层级~~ | ✅ **已裁定 2026-08-13：A = 球形级真源**（105 球形逐一打分；drill 雷达取代表球形实分；组课约束取各轴 max），见 §5.7（v37 W0） |
| ~~D-v37-2~~ | ~~衰减复现的剂量机制~~ | ✅ **已裁定 2026-08-13：B = 放宽 §6.6**（`PlanDrillDose.decay == true` 的复习条目允许 rounds < defaultRounds；首次引入仍须完整剂量），见 §6.6（v37 W0 锁语义，W4 改门禁/Resolver） |

---

## 9.1 每日清台数据边界（v52）

- 每日清台产生的使用会话仍写为 `TrainingSessionKind.tool`，显示名称为「每日清台」；`goalCounting == false`、`countsTowardAccuracy == false`，不得点亮周训练圆点、增加今日安排完成数或进入准确率分母。
- `DailyClearanceDraft` 与 `DailyClearanceCompletion` 是本机 `UserDefaults` 中的轻量状态，不属于训练内容、Drill、历史训练样本或后端 DTO；首版本不跨设备同步。
- 草稿冻结玩法、seed、盘面、规则、杆数、犯规数与有效用时。偏好设置只在创建下一个无草稿新局时读取，不得改写进行中的草稿。
- 系统自动开球与用户重新开球都属于题面生成，不是用户训练杆，因而不进入杆数、犯规或准确率统计。

## 9.2 官方主线与今日编排数据边界（v54）

1. `OfficialPlan` 的新内容真源是有稳定 ID 和顺序的 `stages[].lessons[]`；内置 12 个计划共 43 stage / 129 lesson。旧 `weeks[].sessions[]` 只允许兼容解码或历史迁移读取，新增 Bundle 内容不得再写旧结构。
2. `weeklyGoalDays` 是 owner 的自然周训练日目标，也是动态预计参数，不是内容排期。预计周数为 `ceil(剩余主线课程 / max(weeklyGoalDays, 1))`，同日完成多课可以提前，但统计仍只增加一个训练日。
3. `TodayTrainingSchedule` 以 owner + 创建地本地日历键持久化；item 的 `sourceKind / sourceId / sourceParentId / title snapshots / payloadVersion / payloadSnapshot / progressRole` 在入队时冻结。源内容后续编辑、删除或 OTA 更新不得改写队列和历史事实。
4. 官方课程角色只由保存编排时的主线游标与完整有序课程序列决定：历史课 `review`；从当前课开始的连续前缀 `advanceEligible`；跨缺口未来课 `preview`；模版/动作 `neutral`。拖动顺序不得重分类。
5. 只有 completed item 的 `advanceEligible` 连续前缀可推进 `UserActivePlan.currentLessonId`；加入、开始、退出、复练、预习、模版、动作和 `kind="tool"` 都不得推进。结算必须对 `scheduleItemId + lessonId` 幂等。
6. 一次 `TrainingSession(kind="drill")` 对应一个 schedule item，并复制冻结来源与实际 progress effect；可同步 provenance 字段均为 optional，旧客户端和旧后端缺字段仍须可读。 多课连续训练是会话层组合，落盘仍每课一条记录，同事务提交；未练课程不产生记录、未完成课程不推进主线，时长分摊后总和等于整场分钟数（2026-09-09）。
7. 昨日 pending 不自动顺延；用户显式复制到今天时使用原 payload，并按今天的当前主线游标重新分类。旧 schedule 保持归档事实。

## 十 版本记录

| 版本 | 日期 | 变更 |
|---|---|---|
| 2.19 | 2026-09-14 | **v63 W17-C**：依 ADR-P10-14/15 补 §6.7，明确默认平面裁定、派生袋内呈现、序列杆末/下一杆来源及跨杆导出尚未验收的边界。 |
| 2.18 | 2026-09-03 | **v54 官方主线与今日编排**：新增 §9.2，确立 stage/lesson 真源、动态预计、今日 schedule/item 快照、review/advanceEligible/preview/neutral 冻结分类、显式连续推进、单块 session provenance 和跨日复制边界；I10/I11/I13 已改为课程语义。 |
| 2.17 | 2026-09-03 | **v52 每日清台**：新增 §9.1，锁定本地草稿/completion、`kind=tool`、不计周目标/准确率、当前不同步，以及默认玩法不覆盖进行中草稿的边界。 |
| 1.0 | 2026-08-06 | 初版。真源裁定（球形几何 = 出片台录制序列，用户拍板）；数据流三链路；标识符契约；不变量清单 I1–I9；现存偏差登记 8.1–8.12；待裁定 D1–D8。§5 训练量与计分口径留占位。 |
| 1.1 | 2026-08-06 | v29 主控审核回写：§8.3 补全写盘测试清单（V21W2/3/4BakeTests 无 gate 且改写 drill JSON）；新增 §8.13（AngleTestDTO 缺 quizType/errorMM）、§8.14（回填脚本 --skip-json 非默认，与 v25 W1 冲突）。 |
| 1.2 | 2026-08-06 | D9 裁定：`tool` 时长上传后端（用户拍板）；§5.3 合规连带改为义务并转记 HUMAN-REQUIRED H-09/H-12。 |
| 1.4 | 2026-08-07 | v29 W8 执行回写：§8.12（c073 Bundle 陈旧）与 §8.14（`--skip-json` 非默认）标记已消化；C1/C2 归零，C3 剩 34 处失效引用（全为 `_fN_` legacy 多球形命名，随 v26 精讲迁移消化）。 |
| 1.5 | 2026-08-07 | v29 W9 执行回写：**§7.1 门禁落地**（`make verify-gate` + git `pre-push` 钩子；阻塞 C1/C2/C3/I5/I7/I8/I9，C4 已知豁免）；I5/I7/I8/I9 四个不变量实现进 `verify_tutorial_sync.py`，基线与豁免真源 `scripts/content_invariant_baselines.json`（棘轮，钉到 token/formation id）；C3 失效引用基线锁 34（只许减）；新增 **§8.15**（6 个 legacy 精讲 token 豁免，含 I5 新发现的 c022；v26 待办清单）；§8.1 补 I7 豁免与解除条件；§8.2 改写为「C4 门禁已知豁免 + 解除条件」。构造性用例 9/9：`make invariant-selftest`。 |
| 1.6 | 2026-08-07 | v26 W0：§1.1 推论追加第 4 条——drill 元数据与序列冲突时改元数据、不改序列，`drillId` 永久不变；11 个孤儿 profile 标 `retired: true` 后清空 `i7_stale_profile_exempt`（棘轮收紧）。 |
| 1.7 | 2026-08-07 | **v26 W13 收尾**：§8.1/§8.2/§8.15 标记已消化并销账；C4 从 `GATE_EXEMPT_CHECKS` 移除并转为阻塞（§7.1）；I1 状态改为已接门禁；基线复核 `i5`/`i7` 豁免为空、`c3_dead_refs_baseline=0`。 |
| 1.8 | 2026-08-07 | **v30 X-1（FL-029）**：新增不变量 **I10 模型可解码性**（`verify_tutorial_sync.py` 的 `MODEL_SPEC` 为 Swift `Codable` 模型的 Python 镜像），直接列入 §7.1 阻塞项，无豁免；构造性用例 3 条（缺必填 / 类型不符 / 可选缺省应放行）。`TutorialSection.content` 放宽为可选（45 处纯 items 节），`TutorialFormation.id` 按序列 token 补齐 7 处（c073/c074/c075）。新增 §8.16（6 个 drill `animation.pocket` 为空串，其中 2 个为解码修复后新暴露的存量缺陷）。 |
| 1.9 | 2026-08-09 | **v33 W0**：§8.5 I9 豁免 10→8；移除已录序列的 `c060`（8 杆合并）与 `c066`（0 杆空序列，见 v33 遗留 L1）。 |
| 2.0 | 2026-08-09 | **v31 W0 横切基建**。新增 §3.3 多分类口径（主分类单值 + 副分类 ≤1、统计只记主分类、不改目录）、§5.6 剂量口径（球形级 `perFormation`、sequence/repetition 二分、sequence 型每轮球数锁死 = 序列实测杆数、总量护栏 40–60 球轮数向下取、无序列 drill 人工定量豁免）、§6.6 动作库-计划绑定模型（计划只存强度系数、激活时解析、落 `DrillSet` 快照）。§6 规则 2 破坏性变更范围扩大（token 成为计划外键，删球形前须扫计划引用）。§7：**I6 口径定稿**并拆为 I6a/I6b（实现落 W4）、新增 **I11 官方计划可解析**（待实现；说明 v31 文档称其为「I10」的编号冲突）。§9 记录裁定 **D10–D14**。代码侧同批落地：`DrillContent.secondaryCategories`、`DrillSetsConfig.perFormation`、`PlanDrillRef.dose`、SwiftData **V3**（`CustomPlanDrill.roundsPerFormation`，ADR-v31-01）。⚠️ 版本号说明：`问题集合_v31.md` 写「升 v1.8」，但 1.8 已被 v30 X-1 占用、最新为 1.9，故本次进位 2.0。 |
| 2.1 | 2026-08-09 | **v31 W4 门禁与校验**。§7 表：**I6 拆为 I6a/I6b 并双双接门禁**（`i6a_token_mismatch_exempt` / `i6b_shots_exempt` 两条棘轮豁免均为空；`repetition` 型与无序列 drill 走**规则性**豁免，不入基线，门禁输出显示「规则豁免 N」），**I11 官方计划校验接门禁**（drillId 存在 / dose 恰好二选一且轮数 ≥1 / 球形 token ∈ perFormation ∩ 序列 token；残留旧格式为 WARN）；**I10 补齐 W0 新字段并扩到计划侧模型**（`secondaryCategories`、`sets.perFormation`+`FormationDose`、`OfficialPlan` 全链 + `PlanIndex`），FL-029 第 3 条销账。§7.1 阻塞项 9→12 项，构造性用例 11→23 条。§5.6.2 新增**阶梯型 `repetition` 上界放宽（D15）**：上界 = `max(15, 档数)`，全库仅 c020/c078 触发（`ballsPerRound` 15→16，总量 45→48 仍在护栏内）；总量护栏与 repetition 取值带在门禁里均为 WARN。§9 记 D15。 |
| 2.2 | 2026-08-09 | **v31 W5 收尾**。§6.6 的「计划不得存裸球数」在代码侧切净：`PlanDrillRef` 删 `sets`/`ballsPerSet` 两个可选字段与 init 参数，`TrainingDoseResolver.resolve` 删 `legacySets`/`legacyBallsPerSet` 旧格式兼容路径（解析只剩「`perFormation` 逐球形展开」与「汇总兜底」两条）。连带销账：§7 表 I11 的「残留旧格式为 WARN」**转 FAIL**（字段已不存在，再写只是被解码器忽略的哑数据），`MODEL_SPEC.PlanDrillRef` 同步删除这两个键以保持 Swift 镜像（FL-029 第 3 条）；构造性用例 23→24（新增 `i11_legacy_volume_keys`）。测试侧：`PlanDrillRef.sets/ballsPerSet` 的 `XCTAssertNil` 断言无法再编译，改为**原始 JSON 键扫描**（`assertPlanJSONHasNoLegacyVolumeKeys`），覆盖面由「focused 段的可映射字段」扩大到「全计划全部条目的 JSON 键」，⛔ 未删除任何断言语义。 |
| 1.3 | 2026-08-06 | D1/D2/D7/D8 全部裁定（用户逐项拍板，均按推荐）：§5.4 按 category 分组、§5.5 机读挂球形级（内容暂不补）、D7 按完成推进、D8 token 规范不做。§9 待裁定清零；§5 全节定稿。 |
| 2.3 | 2026-08-11 | **v34 W0 契约与门禁**。§5.6.2 剂量口径重定（D16）：数值真源 = `tasks/训练量填写表.md`（03:03 定稿版，83 drill / 105 球形 / 9493 球）；重复型「一轮 = 一个位置」每位置 15 颗、轮数 = 杆数（位置全覆盖）；走位链每轮 = 杆数 × N 轮；新增 `doseNote` 例外机制（R3，例外 c002/c022；`MODEL_SPEC.FormationDose` 与 Swift `FormationDose` 同步加可选字段，FL-029 第 3 条）；**D15 阶梯放宽被取代**（c020/c078 → 15×16，`relaxed_upper()` 删除）。§5.6.3 **D13 总量护栏作废（D18）**，替换为阻塞级形状约束（bpr ∈ [8,15] 默认 15 + 轮数 = 杆数，入 I6b；I6a 的总量 WARN 一并删除）。§6.6 **`roundsPerFormation` 语义重定义（D17，R9 B 方案）**：倍数、默认 1、位置全覆盖、官方计划一律不写；`formations[].rounds` 下限 = 内容 `defaultRounds`（I11 阻塞）。§7 表 I6b/I11 行更新。§9 记 D16–D18。构造性用例 24→28（i6b 形状约束 ×4 + i11 下限 ×1，删 `i6b_repetition_tolerated`——其「bpr=99 应放行」语义已被 R13 反转）。⚠️ 过渡窗口：形状约束转阻塞后，存量剂量（v31 口径）在 W2 写回前会触发 I6b FAIL，属预期；W2 后复核归零。 |
| 2.4 | 2026-08-13 | **v37 W0 执行负荷与复习减量（D-v37-1 / D-v37-2）**。新增 **§5.7**：六轴（进球/杆法/加塞/走位/约束/力度）0–4 整数、不合成总分；锚点表与邻轴边界备忘；球形级打分口径（105 球形逐一打分，drill 雷达 = 代表球形实分，组课约束 = 各轴 max）；走位链取分与复位型走位轴规则；`load` schema（挂 `FormationDose` 内，无 `perFormation` 则只写 drill 级 `load`）；代表分规则写死为 `sets.representativeToken`，缺省 `perFormation[0]`。§6.6 增「复习课次减量」例外：标记字段 **`PlanDrillDose.decay: Bool`**，首次引入仍须完整剂量。§7 表 I11 行补例外一句（实现落 W4）；新增 I12 行（待 W1 接门禁）。§9 记 D-v37-1/2。本批不改生产 JSON / Swift / `MODEL_SPEC`（FL-029）。 |
| 2.9 | 2026-08-14 | **v37 W5**：新增 **I13 排课门禁**并接入 `verify-gate` / pre-push。操作定义：周序只看 focused 首次引入 + scalar max；热身用 scalar（逐轴会假红 61 课）且 `reviewFrom` 咬合热身豁免；衰减查展开球数单调不增；`reviewFrom` 外键有效。构造性四例实证 exit 1。 |
| 2.16 | 2026-08-26 | **v44 W6**：`SessionPhase.countsTowardMinutes` / `PlanDrillDose.ritual`；I11 五分点开场白名单；I13 ③ ritual 首次允许 decay。 |
| 2.15 | 2026-08-26 | **v44 W4**：I13 加 ⑥周满 / ⑦日合计≥75（排除 `countsTowardMinutes==false`）/ ⑧主题禁幽灵词。构造性 `i13_week_missing_day` / `i13_session_under_75` / `i13_ghost_theme`。 |
| 2.14 | 2026-08-26 | 中袋 `c012` / 半台 `c001` 主分类改 `fundamentals`，主课迁入 `plan_beginner`（引入序 c012→c009→c022→c001→c010→c023）。准度Ⅰ主课改为 c011→c013→c032。I13 对照表（v38 §3 / v39 §5）同步。 |
| 2.13 | 2026-08-26 | 暂时下架 10 课（c006/c007/c008/c043/c002/c062/c059/c061/c066/c067）：备份 `content/retired-drills/`，不进 Bundle。I13 主课表/建议周条数改为对齐 `Drills/index.json`（不再钉 84）。§8.5 I9 现网豁免 8→3。c055 留下。 |
| 2.12 | 2026-08-18 | **v39 W2**：I13 第 ① 条从「六轴 scalar 周序不降」改为「focused 首次引入不得早于语义课表 §5 建议周」。scalar 只给 ② 热身包络。构造性 `i13_week_order_drop` 按新口径改写。现网课表在填课（W3–W6）前会因早于建议周红，属预期。 |
| 2.11 | 2026-08-14 | **v38 W7**：I13 落地内容层第 ⑤ 条——focused 首次引入序对照 W0 §3 主课表（只比序，不比建议周）。构造性 `i13_intro_order_vs_w0`。货架 12 份。 |
| 2.10 | 2026-08-14 | **v38 W1**：§6.6 衰减可调维按 mode 分叉（repetition 降 `ballsPerRound`、sequence 降 `rounds`）。`PlanFormationRounds.ballsPerRound` 可选。I11 / Resolver / I13 展开球数同步。I13 内容层草案（引入序对照 W0 表）记入本表，落地 W7。 |
| 2.8 | 2026-08-14 | **v37 W4**：§6.6 复习减量例外落地。`PlanDrillDose.decay` / `reviewFrom` 写入 Swift + `MODEL_SPEC`；I11 `_dose_errors` 仅 `decay==true` 允许 rounds < defaultRounds；Resolver 同步；构造性 `i11_decay_rounds_below_default`。§7 I11 行状态改为已接门禁。 |
| 2.6 | 2026-08-13 | **v37 W2 / D-v37-6**：§5.7.3 上屏改为展示分；新增 **§5.7.6** 雷达映射（存储 0–4 → 展示 1–5，半径 = 展示/5）。JSON / I12 / 排课仍用存储分。 |
| 2.5 | 2026-08-13 | **v37 W1**：`LoadAxes` 写入 Swift `DrillContent` / `FormationDose` 与 `MODEL_SPEC`（FL-029）；生产 drill JSON 写回球形级 `load` + 顶层代表分；**I12 接门禁**（齐全、值域 0–4、代表分 = 球形实分；三类构造性违反实证）。契约「105 球形」= 97 个 `perFormation` load + 8 条无序列 drill 级 load（§8.5）。 |


## 训练补记来源扩展（2026-09-10）

`kind=drill + sourceKind=manualTraining` 表示日期型真实球台补记；内容取 `sourceTitleSnapshot`，Gregorian 日期取 version=1 的 `sourcePayloadSnapshot` year/month/day。无动作组、无计划推进；进入天数和时长，排除成绩与动作分类。沿用 V5 与原有 DTO/后端来源字段；细则见 `docs/ADR-training-utilities.md`。

## 场景认知训练规则v2（2026-10-15）

四入口稳定quizType不变。`AngleTestResult.trainingMetadataJSON`与同名同步字段承载规则/评分版本、单位、轮次/球形身份、最终球位与有效瞄点、配置、辅助使用、首答/复练、方向及异常。nil是旧版未知，不补独立身份。认知会话按新runID分轮；首答计题和免费额度，复练不重复计题。毫米异常没有有效数值，不把兼容列的0当达标；新旧评分及独立/辅助成绩分组，禁止混绘趋势。SwiftData V6、V5冻结及迁移参见[ADR](../../docs/ADR-scene-training-rules-v2.md)。服务端字段部署与客户端发布须配套。


2026-10-25 DR-433：用户批准两球左栏参照分离角分组留白，2D/3D统一；自由走位改真实停点的球距v2/空间v3/角度v2等权几何平均百分制，均分统计首答，本题均分含重打，ⓘ点击显示三分项，旧难度字段保留且与新成绩独立。轨迹评分、生成端及原题库不改；当前验证状态以 `tasks/ui-reviews/UR-20261025-two-ball-comfort.md` 为准。

### 2026-10-26 两球消费库与首杆顺序

用户批准只将未取整舒适度totalScore≥85的推荐用于训练：166443道B题、677488推荐引用、13358首杆布局。低分路线及679道全部低分的题保留研究档案。原完整消费包为two-ball-consumer-v2／two-ball-comfort85-execution-v1。2026-10-26用户批准正式改为参数包，现行合同见下节；独立SHA/fingerprint绑定源审计和筛选排序政策，不沿用旧25°库指纹。

首杆execution-effort-v1：s=abs(spinX)、h=max(spinY,0)、d=max(-spinY,0)、u=v/4.5、N=碰A后主库次数、L=碰A后2mm关键点折线米长；E=2.5s+0.8h+1.2d+0.8u²+0.12N+0.06L+0.6su+0.15Ns，D=100E/(E+1)。同题按未取整E升序、同值保持源final顺序；这是执行负担估计，不是成功率或跨题几何难度。App准入只移除不可用项，保留相对顺序；“新轨迹”逐条前进。第二球舒适度及用户成绩独立。

旧记录维持解码/历史；trainingBankPolicyVersion缺失或不匹配者不继续旧训练，归档后重新开题。导出只读研究源、不改生成端。验证与变更范围见tasks/TWO-BALL-CONSUMER85-EXECUTION-20261026.md。

### 2026-10-26 两球参数消费包（正式接入）

用户批准参数包接入App：索引`two-ball-consumer-parameters-v1`、policy`comfort85-parameters-v1`，物理`planarReference`，生成/压缩`event-order-rdp2mm-v1`，舒适度`comfort-d2-s3-a2-v1`、首杆难度`execution-effort-v1`。13,358布局、166,443题、677,488推荐、552,055行内共享参数路线、1,357分片；总31,452,528字节（31.45MB，含索引）。完整旧包仅保留App包外研究/回退备份。

行只包含board及routes(id/v/sx/sy/dir/rails)、questions(id/p/refs)。refs是已批准的首杆E升序，保留原同值顺序；坐标和参数不量化。首杆布局分类取共享网格，精确C/A/aim仍取参数包。全量源与目标SHA、参数和引用顺序独立审计后切换，入口为`scripts/two-ball-consumer/pack_parameters.py`与`audit_parameters.py`。

设置页后台预热索引及只读球杆截面，准备题目沿保存的方向/参数进行真实三球模拟，不重新搜索。入题须首球入指定袋、母球安全、未碰B、无母球袋角接触、首碰A后的主库数量及编号顺序一致、无库无侧塞、舒适度≥85。事件顺序用于界定首碰后吃库，不能用同时间戳替代。沿原2mm事件锚点RDP得到当前题目标线，实时计算三分项及E；只移除失败路线，保留原顺序，顺序失配不交付该题。

当前题及其路线仍冻结在TB01记录中，完整实际击球记录负责三球动画回放。参数生成的`replayRMSCM=nil`，明确不再声称逐题对比不存在的离线轨迹；研发冻结样本独立回归。下一题预加载及两片缓存沿既有流程，内存警告清分片。旧record仍可解码/历史查看，旧policy不可续练新库，结束旧段并提示重新开始，不清除历史。未更改物理、舒适度、P2或首杆难度公式。验证及局限以`tasks/TWO-BALL-PARAMETER-CONSUMER-20261026.md`为准。

### 2026-10-27 三球自由走位记录与静态题库

独立`kind=threeBallPractice`承载2D／3D三球两阶段练习，复用TrainingSession来源快照及既有owner/sync事务，不纳入drill准确率/周目标。`3B01`压缩payload版本1冻结球形、预选袋、两阶段首答、所用第一杆分数、当前真实物理帧与终局、镜头/输入。每题首次保存实际提交后扣一次额度；重打、第二杆、回放不重复扣。两次走位分都调用两球自由评分，额外判断剩余第三球直线遮挡；历史分数冻结，不随算法重算。

消费资源`ThreeBallBank/manifest.json`及gzip分片保留静态源坐标和contentID，无标准轨迹、无2→3可行性保证。当前正式消费39842输入生成完成的111025个球形、23个gzip分片，manifest标明`audited-full-39842`，已替换开发365球形包。打包仅接收completion通过且合并SHA一致的最终产物；资源与实际App包逐行核对ID和坐标。manifest指纹变化结束旧活跃段并保留历史，要求重新开题。页面细则见三球任务卡。

2026-10-27 用户追加球身份规则：第三球固定黑八；前两球从1/9、2/10、3/11、4/12、5/13、6/14、7/15七个同色全色/花色组合随机抽取，首球全色或花色随机。题内冻结身份，第二杆、重打、回放和恢复不换号；提示显示实际球号。只替换消费端外观身份，不重生成静态坐标，不改物理/评分；早期开发记录保留解码，新的身份政策指纹结束旧活跃段。

2026-10-27 DR-443：payload v1增加可选`firstStageCheckpoint`，旧记录可解码。首杆成功保存终局后自动推进第二杆；第二杆尚未提交时，重试可恢复首杆球形、输入、镜头、选袋及姿态，回放临时恢复首杆而不持久化临时状态。重试允许改下一袋，首答Attempt仍每题每阶段仅一条；当前两杆均分使用当前尝试，历史首答均分不重算。

### 2026-10-31 解球练习

`kickPractice`为独立屏幕练习，不计真实球台准确率或周目标。`kick-practice-bank.json`保存XZ米制两球坐标、1–4库的物理墙序及原始可行参数，SHA校验后只读消费；本次按用户另行授权扩为53928题（一库15165、两库17974、三库13326、四库7463），扫描72格×72方向×4杆速×5侧塞，89949候选完整重放后几何去重；不做少库排他搜索或扰动评分。准备题时用参考重放冻结六段主库顺序，用户自由调方向/打点/力度，按首次碰目标前的真实母球主库事件判完整库序；提前碰球/袋角/缺库/多库/顺序错失败，碰目标后母球或目标球至少再碰库一次（含袋角），母球全程不得落袋。不比较参考输入或折线距离。碰后碰库仅用于实际作答，不能据此删题；参考参数的该项诊断单列。来源、SHA与验证见`tasks/KICK-BANK-FULL-20261031.md`。

`KP01`压缩payload v1与judgementVersion=2冻结题目、owner、方向/打点/力度、首答、本杆原始物理帧/事件、球姿与镜头。2D/3D同题同记录同额度；每题首次完整结果成功落盘扣一次，重打不改首答。普通15题，免费每日15题；连续练习Pro按10题或512KB续段，单载荷不超过1.45MB。题库耗尽明确提示，不能复制题目掩盖覆盖。历史显示本段已练题数及首答成功率。沿现有TrainingSession DTO及同步同意门禁；游客转账号同时改压缩payload owner，失败整体回滚。题库与判题更新不得回算旧成绩。

全库资源按Bundle只读缓存一次，保持SHA校验；bankFingerprint不同的旧会话可读取历史但不续练，不回算旧首答或混入新版题目。


2026-11-01 全桌固定变换：在上述53928原题上，每题离线固定四选一（不变／翻X／翻Z／同时翻XZ），各13482题，不增删题；每个库数组在四个象限均覆盖72格。两球、方向、物理墙及6库段顺序同步映射；单轴镜像翻转侧塞spinX，双轴不变，spinY/杆速不变。ID保留为源身份，不得从ID内原角度/侧塞文字反推当前参数。App JSON仍为version1，最新指纹`945d70489fb80b80efc807d91999830f0cfb4bf5b5d471bf048b270c56ab020d`；变换表及源SHA留在离线bank-index/audit。全量代数检查+463题分层生产重放，不重复整库搜索；本轮结果见`tasks/KICK-BANK-SYMMETRY-20261101.md`。


### 2026-11-01 翻袋练习

`bank-practice-bank.json`由已审`bank-variants-20261101`的21569题转换，替换r2的48条初步样本，不重生成。用户确认只用新库，设置综合／1–3库；旧四库设置在新草稿归一为综合，旧成绩保留。`scripts/import_bank_practice.py --verify`验证来源SHA、全量事件／数量、输出与消费端指纹一致。稳定内容ID为`bank-v1-`＋源ID，revision为`variants-20261101`；XZ米制球位、六段主库序、指定袋及参考物理输入固定。离线保留基础题／扰动／镜像追溯，不将研究轨迹打包。参考输入仅用于数据审计，作答判定读取用户杆的实际事件；允许不同有效参数。目标球首碰后到首次进袋前的主库事件必须完整相等；母球直接首碰、全杆不落袋且入袋前不二碰。指定袋入口末端0.18m范围内、最后主库之后的袋角沿研究合同允许，其他袋角失败；未完成预测不收题数。

`BankPracticeRecord`版本1／判题1，BP01压缩载荷，与原始逐帧轨迹和首次答题台账分离保留最近一杆，历史不回算。存入TrainingSession的`bankPractice`种类，owner转移重写压缩载荷且失败回滚；不计真实球台准确率或周目标。自由练习按10题／载荷预算分段持久化，逻辑轮次与累计统计延续。扩库更新指纹后旧记录可读但不续入新库；来源和验证见翻袋页面卡。

2026-11-01翻袋抽样调整（用户明确）：在满足袋型／库数筛选及近期内容ID排除后的全部候选中等概率抽题，按候选题量自然分配库数／袋型比例，不再按类别均衡抽组。题库、参考输入、判题、历史与首答保持；本次独立Swift抽样验证见BANK-APP-IMPORT-20261101末节。


### 2026-11-04 防守参数包开发交接（尚未接入App）

用户授权将20题中18个有解球形的44个参考导出为`defense-parameters-v1`，给另一会话开发页面。真源包`content/defense-bank/pilot-v1`，合同`content/defense-bank/FORMAT.md`，Swift DTO在`scripts/defense-bank/DefenseBankModels.swift`。XZ米制、球号/球权明确，压缩分片只存参数及校验锚，当前题按参数重放；完整直击遮挡score=100，非遮挡score=null，双指标保留。参数探针不当成功率。八进程全量范围5698，成功后同schema输出独立包，不覆盖样例；自由59000库不要求全部预求解。冻结版本、SHA、身份、当前题/首答/实际回放边界见交接；App入口/生产资源接入仍由页面任务负责。本轮状态及证据见tasks/DEFENSE-PARAMETER-BANK-FULL-20261104.md。

### 2026-11-04 防守正式题库替换（回撞参考修订）

用户授权全量重搜1375道受影响题后，将合格结果替换入正式轨迹库并移除106道仍无合格参考题。来源为`output/defense-no-recontact-1375-20261104/r1/bank/`，4234题10191参考；通过`build_practice_bundle.py`派生`QiuJi/Resources/defense-practice-bank.json.gz`，加载器同时锁定资源SHA及sourceFingerprint。四类1001/1040/1050/1143，自由59000资源字节保持。参考准入新增“己方目标球首次受击→碰主库0–5→同球与母球再碰”排除，按事件数组顺序；不把内容筛选升级为用户击球犯规。历史记录保留旧指纹，新训练采用新指纹。旧原件及pending只作审计，不进入正式轨迹库；证据与验证见`tasks/DEFENSE-NO-RECONTACT-522-20261104.md`。


### 防守题库固定镜像与网格去重（2026-11-05，替代上一轮数量及来源）

用户要求提前随机镜像，不在出题时镜像。四种XZ反射由固定种子按题确定；镜像后以实际方向、按球号/球权比较母球及所有球的20×20格，分四类去重。精确坐标不吸附格点，保留整题自己的参考解；同一轨迹/自由题方向一致。当前自由58470（895/9918/9941/37716），轨迹3982题9836参考（752/1038/1050/1142）。正式源`output/defense-grid-mirror-20261105/bank/`，资源仍为两份defense gzip；加载SHA、sourceFingerprint和训练指纹同步更新，旧历史保留。9846候选参考原生重放，9791直接匹配，45个重建实际校验锚后复核合格，10个失格参考删除、2题移出轨迹库。禁止二次撞击等原内容约束不变；镜像前后映射账本与资格证据见同轮output，详`tasks/DEFENSE-GRID-MIRROR-20261105.md`。


### 防守参考剔除袋角接触（2026-11-05，替代上一轮轨迹数量及来源）

用户要求剔除母球/目标球借袋角走位的参考。任意球cushion事件只能是生产主库0–5；袋口jaw/圆角/喉壁以及未知索引均拒绝。剔除717参考、移出205道无剩余参考题，轨迹现为3777题9119解（709/980/986/1102），自由58470资源不变；球位和固定镜像不改。正式源`output/defense-no-pocket-20261105/bank/`，App加载SHA/sourceFingerprint/训练指纹同步；入库及真实参考回放均守卫该限制。仅为参考内容准入，不改变用户击球犯规或评分；详`tasks/DEFENSE-NO-POCKET-20261105.md`。


### 防守参考剔除目标球之间碰撞（2026-11-05，最新轨迹数量及来源）

用户反馈目标球再撞需要防守的球制造遮挡太难；参考解任意ballBall事件不含0号母球即拒绝，保留借静止球遮挡。此前袋角、二次撞击等筛选继续有效；不影响用户击球规则或评分。轨迹现3511题7928参考（709/866/898/1038），从上一轮删除1191参考、移出266道无剩余参考题；自由58470及既有精确球位/镜像方向不变。正式源`output/defense-no-object-contact-20261105/bank/`；预筛、真实回放、正式入库审核加限制，SHA/训练指纹同步。证据及边界见`tasks/DEFENSE-NO-OBJECT-CONTACT-20261105.md`。


### 防守评分v9与原始球形重筛（2026-11-06）

用户确认λ5：`S=100√[(1−C/100)/(1+5×θ/1°×cos²α)]`；θ为目标球进球管道宽度，α/C为同一可达路线的切角和舒适分，窗口内及六袋间取最低防守分。正式版本`defense-target-pipe-cut-lambda5-v9`；遮挡100、犯规0、合法完整击球估算兜底保持。旧成绩及缺少切角字段的旧路线保留旧公式，不回算；无路线估分取α=0的对手进攻有利上界。22+16项专项及52例对照已过，测试边界见任务卡。

用户选择从TwoBallBank全部166,443问题和ThreeBallBank全部111,025问题重新做球形过滤，角色展开1,331,922条；先按50×25合法母球网格（母目标至少30cm）统计固定对手目标＋静止遮挡球的区域最高分与70/75/80/85/90/95分档。动态我方球遮挡另属后续搜索，低基础区域潜力不得冒称无任何防守可能。目标球位不扰动；源坐标不改，重复计算按生产Float输入复用。当前仅做区域潜力，未开始新轨迹搜索，未替换上述正式题库。新淘汰门槛未定，不混用旧评分断点。见`tasks/DEFENSE-LAMBDA5-REGENERATION-20261106.md`。

### 2026-11-06 示范目标袋角参考杆微调

翻袋、K 球沿用原有题目身份、球位、目标袋及判题。用末段的干净入袋角度窗口筛选，整杆物理复演确认可行后保留调整。翻袋与 K 球的参考参数修订分别保存在 `content/practice-jaw-audit/bank.json.gz` 和 `kball.json.gz`。纯参考杆修订允许上一版同规则场次继续取题，已保存的球形和作答保留原快照。

两球参数包的 `refs` 保存原始排序及参数，自由走位使用这一组。轨迹模式优先使用 `trajectoryRefsByAxes` 对应打点设置的引用与排序（高低杆 1，侧塞 2，可叠加）。没有对应设置时使用 `trajectoryRefs`，再回落到 `refs`。每条新引用须在允许的打点下实算通过原库序、原下一球目标袋、舒适分 ≥85 和原母球线 RMS ≤0.5 厘米。分离角由生成器保留原母球目标线，再校验调整后的整杆。四类题的分母、已写入正式包的数量及 App 复验进展见 `tasks/PRACTICE-DEMO-BANK-AUDIT-20261106.md`。

### 2026-11-26 扎杆／跳球答题（v73.3）

`massePractice`与`jumpPractice`使用同一`SpatialQuizRecord`/`LocalSpatialQuizRepository`，分别冻结模式、owner、题库/规则/几何指纹、三球角色、输入、首答事实/判定/扣额凭证及本题示范进度。SQ01＋LZFSE载荷版本1；仅保留最新完整空间回放，首答永久保留原始输入/事件与结果。不限题每10题或512KB续段，本段历史不重复累计前段，单载荷小于1450000B。

历史按已保存的有效首答显示本段题数、成功数/成功率与时长，纳入本月活动；不计周目标和真实准确率。旧规则/题库记录可读且不重算成绩；活动续练必须匹配当前规则、几何和题库。损坏/未知版本保留原字节并报告，不能阻断其他合法活动记录。游客迁移同时重写内外owner，事务失败整体回滚。上传、恢复、失败重试和待删防复活沿现有TrainingSession协议与同步同意门禁；不引入schema或冲突策略变更。隔离HTTP/Mongo与实际队列验证见`tasks/spatial-v73/IMPLEMENTATION.md`，不等同生产云端验收。

2026-11-26 v73.4：玩家判题升spatial-quiz-v2，合法首碰目标后再碰黑八不以碰撞判负；旧首答不回算，v1活动记录不继续作答。正式题包的referenceAdmissionVersion仍为spatial-quiz-v1，代表原更严格全杆避障入库审核，资源SHA不变，不伪改为v2全量审核。当前规则与旧记录兼容测试见tasks/spatial-v73/feedback-r1/PLAN.md。

### 2026-11-30 v78.1 回放生命周期（已授权，实施与验证见v78工作卡）

训练事实永久保留；密集播放数据仅在当前交互/恢复有效期内保留。十种模拟练习继续沿原TrainingSession载荷版本及已冻结计分合同读取。完成/结束的持久化副本允许移除最新杆的帧、轨迹采样、展示音效/相机；保留首答、复练结果/输入/时间、规则版本、必要判定事件及最终球位。显式replayDiscarded仅表示已归档播放数据释放，不表示无击球/失败/缺分，active恢复校验不得接受被清理的当前回放。结算页继续使用本轮内存回放，不由持久化精简触发重新模拟。分离角仅当前首答对比需要完整轨迹，旧题首答保留冻结分数和事实；三球active第一杆检查点仍用于阶段重打。

历史清理为用户明确授权的白名单迁移，不能删除有效历史条目；未知/不兼容/损坏载荷原样保留。数据与统计逐值一致后才可在备份后的真实手机执行；记录载荷大小与SQLite/WAL占用分别报告。云同步仍受同意门禁，清理不生成训练删除指令。完整规则、R1/R2依赖和当前未验项以问题集合_v78.md 78.1及tasks/startup-performance-v78/CURRENT.md为准。

### 2026-11-30 回放/临时数据统一治理补充（用户授权；验收见工作卡）

旧 active 不能仅凭年龄或体积清理。V2维护只比较同 owner、实际恢复入口、题库及规则/几何/模式/可恢复性组；存在严格更新且仍有效的替代记录时，允许把被替代的旧 active 转为 ended 并释放上述播放白名单字段。时间并列、未知或损坏格式、不同版本分组、待删除的替代记录及本进程已打开的练习保持。提交再次核原载荷、替代载荷、owner、源代次、删除队列与页面保护；清理前后业务摘要须完全相等，历史源事实不变。原始旧数据插入/下行恢复与游标失效同事务保存；已接入精简的正常Repository新训练不重置游标，避免每次重新开始都扫描多年历史。后台分批维护不触发无变化统计的重算。

认知答题 checkpoint 在 finished 且 pending 答案全部确认后删除；同控制器明确重开时先持久化新场次，再回收无 pending 的旧快照。多球重开同样先存后删本控制器旧 run；不遍历删除其他在用场次。自定义球形模板与练习进度分离，完成或原始球形改变只使旧进度失效，用户模板及其他账号不受影响。自由空间页仅保留当前有消费者的杆，清空、替换与迟到写入需处理孤儿文件；v2球形及当前杆持久化成功后才可移除可解码的旧v1冗余副本。当前首答对比、三球阶段回退、未保存答案、当前球形与用户模板继续保留。完整矩阵及实际验证状态见 `tasks/replay-lifecycle-20261130/PLAN.md`。

自由空间页正常退出时，已结算并save的当前杆可继续完成已有异步落盘；单owner/namespace暂存一份handoff供立即返回，落盘或接管后移除。新页面/新请求接管后旧任务不得发布指针，特别是同实例恢复再清空也要用独立请求身份守卫。直接撤销所有权、仅预写未结算的杆仍取消；不得为保留回放把大轨迹编码搬回主线程。该工作状态不进入历史成绩或统计。
