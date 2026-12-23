# P0 · 内部候选的语言接口

2026-12-13，基于 c9a350294 与当日工作区的 AppRouter、SettingsView、TrainingCompletionDraft、BackendSyncService、SyncRestoreWorker 和首课原始资源。语言选择先用于内部 Debug 构建。Release 只启用简中，不写回降级后的偏好，不声明候选语言。

| 责任 | 输入、输出和边界 |
|---|---|
| L1 | 本机 UserDefaults 键 app.language.v1，system、zh-Hans、zh-Hant、en。先取可用手选，否则按系统首选列表逐个匹配。明确脚本优先，中文无脚本时 TW、HK、MO 归繁中。无匹配优先启用的英文，然后简中、繁中。不可用的已存值仍保留。 |
| L1、L2 | 应用和扩展共用类型化语义键。显示文本按域查找，以完整句选择单复数，数值、日期、时区由调用侧按实际地区和业务时间提供。显示偏好只刷新读者，不写 AppleLanguages、不重建根视图。扩展不假定与主包共享默认值，活动语言传递交 X2。 |
| D0、D1 | 原始内容只读。按版本、源 SHA、稳定 ID、球形 token、语义节键和字段取值。无节键先冻结对应映射，过期或缺失回退完整简中单元并报告。严禁根据翻译字符串反查动作。 |
| G1、T1 | 朝向按 PocketDisplay 的显示映射；物理袋号和旋转不变。球、局、次是原始计量，不直接翻译 DrillUnitLabel.label 的返回值。只在展示处接收计量原值和数量。 |
| H1 | 保留 sourceTitleSnapshot、sourceSubtitleSnapshot、sourcePayloadSnapshot、drillNameZh、unitLabel、用户笔记及自定义标题。TrainingCompletionDraft 写入、BackendSyncService 编码、SyncRestoreWorker 恢复都不注入新字段。旧记录按原值展示。 |

## 三语样例

| 输入 | 简中 | 繁中 | 英文 |
|---|---|---|---|
| settings.language | 语言 | 語言 | Language |
| sets(1)、sets(2) | 1 组、2 组 | 1 組、2 組 | 1 set、2 sets |
| trainingDay(2026-12-13，上海，当地日期字符串示例) | 训练日为 2026年12月13日 | 訓練日為 2026年12月13日 | Training day is Dec 13, 2026 |
| c010 同一袋号 0，竖屏／横屏 | 左下角袋／左上角袋 | 左下角袋／左上角袋 | bottom left corner pocket / top left corner pocket |
| unitLabel=球，2 | 2 球 | 2 球 | 2 shots |
| 已存 drillNameZh=定杆停点，note=慢 slow | 定杆停点，慢 slow | 定杆停点，慢 slow | 定杆停点，慢 slow |

旧自建日程读取兼容 V54 迁移写入的 templateId、drillId 和 drillNameZh。新编码仍使用 templateID、drillID 和 drillName，当前字段存在且损坏时拒绝读取。见[第五轮兼容验证](WAVE5.md)。

新记录暂沿用原中文快照以兼容旧客户端。若以后追加不可变多语言展示快照，需另审数据库变更、旧客户端覆盖写、同步往返和恢复。不能以当前内容覆盖历史，也不把中文快照记为英文历史通过。

## P2 · 首批两种译文审读

| 包、原名或旧称 | 繁中建议（短标签） | 英文建议（短标签） | 不可误用 |
|---|---|---|---|
| C44 基本功，专项训练 | 基本功、專項訓練（專項） | Fundamentals、Main drill（Drill） | 不用翻译标题当课程 ID |
| C00 半台直线球 | 半檯直線球（半檯） | Half-Table Straight Shots（Half-table） | 仅指距离，不能省略长标题中的直线要求 |
| C00 定杆停点，Stop-Shot Hold (Fundamentals) | 定桿停點（定桿） | Stop Shots（Stop） | 不将低击球点译为 draw；原英文名作为搜索别名 |
| C09 小角度带塞，manual01、manual02 | 小角度加塞（加塞） | Small Cut Angles with Sidespin（Sidespin） | 按球形身份区分，不能用同杆序号串接，左塞和右塞不跟随袋口转换 |
| 击球点、旋转 | 擊球點（打點）、旋轉 | Tip position（Tip）、Spin | 前者是杆头接触位置，后者是球的状态 |
| 颗星参考点、库边反弹面 | 球檯刻度點、庫邊 | Diamonds / sights、Cushion | 见 [T01–T03](../TERMINOLOGY.md)。顆星可能指碰库对象，须按场景选择 |
| 角袋、中袋 | 角袋、中袋 | Corner pocket、Side pocket | 不从 left/right 推断球桌旋转 |
| 球、局、次 | 球、局、次 | Shot、Rack、Attempt | 只适用于训练计量。题库、球号及赛制另定 |

本表是首轮内部用词评审。专业词的分义与来源以 [P2 调研记录](../TERMINOLOGY.md) 为准。地区审校、教学全文定稿与语言上线均未确认。

## 2026-12-15 · 历史摘要增量

按[历史摘要决定](../../../docs/ADR-i18n-history-summary.md)，Debug 对可重建的本地模拟练习摘要尝试附加数值。原始详情、标题、计量、同步与用户输入保持不变。校验或词条不全就保留原文。简中和 Release 仍显示原记录。既有记录不补写。
