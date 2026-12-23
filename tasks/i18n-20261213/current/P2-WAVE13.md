# E2 · 两页共用权益目录用词与核对

2026-12-14。范围为购买和已开通页面共用的 7 组、13 项及组内说明。参照 `tasks/i18n-20261213/TERMS.md`、`TERMINOLOGY.md`、`current/E2-PREFLIGHT.md`。本轮为内部试读候选，尚待台湾、香港及英语教练审校。没有改变被引用的工具页面或全局术语。

| 用词 | 依据及验读 |
|---|---|
| Training / Drills / History | 直接复用 Tab 对应语言键。Daily Runout、Guide、Separation angles、Position play、Training notes 对照现有首页、首课、引导与记录页。走位分组与同名 ID 的「走位规划工具」分别取键。 |
| 每日清台、题、局、天 | 每日清台独立，`DailyClearanceController.swift:87–88` 判断是否已用当日挑战，`FreePlayView.swift:2436–2437` 明示免费 1 局。常规专项、多球走位取 `TrainingProject.swift:7–8`，当前为 5 题和 1 局。历史范围取 `HistoryAccessController.swift:4`，当前为 60 天。problem 指一道给定练习题，rack 指一局，不能改成一次击球或一组。复述时确认免费版在支持两种视角的专项都能体验 2D、3D，按项目计算额度。 |
| 翻袋、颗星解球 | 依据项目 R01、R02、T01、T03 和 [APA 词汇表](https://media.poolplayers.com/TMRB/Team-Manual-English.pdf#page=84)。bank shot 的目标球碰库入袋。此处 kick shot 的母球先碰库，随后碰目标球。繁中分别描述两种球，刻度用「球檯刻度點」。核对 `AngleHomeView.swift:292–296` 的具体入口；不向其他解球场景外推。 |
| 分离角与加塞吃库 | 依 S06 与 `AngleHomeView.swift:255–256`，tip position 表示击球点，sidespin 表示侧旋。分别描述碰目标球后的分离角和吃库后的反弹路线，避免把左右塞当作设备画面左右。 |
| 扎杆、跳球、防守 | 术语取 massé shots、jump shots、safeties，核对 [Dr. Dave 图示](https://billiards.colostate.edu/resource_files/masse.pdf#page=1) 与 [WPA Rules of Play §§2.9、2.16](https://wpapool.com/wp-content/uploads/2025/09/2025.09.15-WPA-Rules.pdf#page=12)。本页为练习分类，不附加比赛报球或犯规条件。繁中「扎桿」需对照地区叫法试读。 |
| K 球、蛇彩 | `AngleHomeView.swift:299` 要求进球同时让母球接触第二球。英语按动作描述，未断言必须打散球堆。蛇彩依第 271 行使用 Snake drill 作为产品候选名，配合指定球序和逐杆衔接说明，未认定为统一行业术语。 |
| 四个工具名 | `ControlLayoutLibrary.swift:17–20` 继续提供简中运行时页面名。对照 `AngleHomeView.swift:265–266,292–293`。Position Solver、Three-Ball Planning、Bank Shots、Diamond System Kicks 为目录候选，具体入口仍待对应页面实施时对齐；「打一走二想三」需能复述本杆进球、下两球走位规划，不混同三球走位专项。 |

## 对照提问

- 让读者在同一张球形图上标出两条碰库路线。对照 APA 英文手册的 [Bank (Shot)](https://media.poolplayers.com/TMRB/Team-Manual-English.pdf#page=84) 与 [Kick Shot](https://media.poolplayers.com/TMRB/Team-Manual-English.pdf#page=86)，分别指出哪颗球先碰库，目标球是否必须进袋由练习任务决定。对照手册同一处的 Massé，用弧线绕过障碍球，和越过障碍球的 Jump Shot 分开。WPA 的 Safety Shot 规则仅作术语参考，不套用到所有训练模式。
- 给读者两个登录方式和两个 CuePhys 账号，问哪一个能恢复。判定依据是实际交易记录与对应账号 ID。使用原账号的另一种已绑定方式仍可恢复。不能把 Apple 付款账号、用 Apple 登录和 App 内账号当成同一件事。见[本地恢复用例](../../../CuePhysTests/V53ProfilePreferencesTests.swift)。
- 给出一份按月、一份按年和一份一次性商品，分别找出哪一份可以新购、哪里可查看到期日，是否需要再次付款。练习用例要能区分等待批准、权益确认中和永久有效。

## 提取验证边界

以下日志在[本地核对目录](../../../output/i18n-20261213/wave13/benefit/)中。完整集成结果另见[第十三轮](WAVE13.md)。

- 仅改 `SubscriptionView.swift` 原 `enum ProBenefits` 开始至 `struct ProBrandHero: View` 之前。提取脚本比对该区间外内容及全文件辅助标识未变。原文件中 ProBrandHero 从第 116 行起，修改后从第 152 行起。
- `run.log` 包含 Swift 主机编译和目标 iOS 17 模拟器的 SwiftUI、XCTest 片段 Debug / Release 类型检查。以原有语言表副本加入 43 个键，提取真实模型常量、页面名、环境值与字体。XCTest 方法仅类型检查。
- `debug.log` 和 `release.log` 记录 7 组、13 项、34 个显示字段。逐项与原始简中相等。内部三语切回及发布版简中回退通过。`damaged.log` 配合 `run.log` 核对缺英语工具名、繁中额度占位符损坏时目录整体回退。`variation.log` 仅对提取副本改成 1 题、2 局、1 天，检查动态单复数与每日清台独立额度。
- `run-1.log`、`run-2.log` 保留首轮简中「1局」与原「1 局」空格不一致，已改用独立单位键。`run-3.log` 保留独立 typecheck 缺 XCTest 路径的记录，补入 SDK Framework 搜索路径后通过。完整 App、真实页面图、辅助字号、VoiceOver 和购买流程不在片段验证覆盖范围。
