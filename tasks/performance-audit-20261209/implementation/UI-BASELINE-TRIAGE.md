# before-native-r1：四项 UI 入口失败诊断

2026-12-09，Test Engineer / QA。仅核已导出日志、AX、录屏末帧与对应源码；未运行 App。原失败保留，不能据入口失败判定成绩、偏好或性能候选回归。附件索引：[manifest.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/before-native-r1-attachments/manifest.json)；原日志：[tests.log](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/before-native-r1-evidence/evidence/tests.log)。下列 UUID 均位于该附件目录。

| 原失败 | 实际证据与判定 | 最小测试修正 |
|---|---|---|
| `DailyStandardFreePlayUITests.testTryoutModeAndManualSequenceControls:251` | AX `877AEC6F-…txt:21–22` 中，`tryout.rearrange` 属于 **Other 容器**，其 Button 子项 label 为“重摆”；不是动作不存在。录屏 `3BE77A24-…mp4` 末帧确认左栏重摆可见、当前第 1/6 杆、主动作“开始”。`FreePlayView:2474–2503` 仍接 `onRearrange`。 | 保留 identifier，查其“重摆”Button 子项并等待 hittable，再执行原完整序列断言。 |
| `TablePreferencesUITests.testLocalTrajectoryHiddenMemoryAndGlobalSameDetailUnhides:580` | AX `20A1BFD8-…txt:131` 与录屏 `16CEFE1C-…mp4` 均确认菜单已展开，选项是“全部轨迹”，不存在旧“轨迹·全”。`SettingsView:368–383` 消费 `TrajectoryDetail.label`，`PoolBallFace:293` 为当前文字。modern PopUpButton 提示不构成本次主因。 | 选择当前“全部轨迹”，有界等待 hittable；保留隐藏记忆、跨页独立及同值全局重选断言。 |
| `TrainingUtilitiesUITests.testJournalPagesLight/Dark:90` | 日志 `307/364` 两次点击更多均计算 hit point `{-1,-1}`；失败 AX 均仍是首页，未展开菜单。AX `49060C60-…txt:23` / `C9CE3F44-…txt:23` 的更多为 `{342,66,44,44}`；两段录屏末帧均可见按钮，无模态遮挡。源码 `TrainingHomeView:608–633` 保留训练心得；`BTOverflowMenu:30–49` 为展开→选项→收起后导航。证明入口未成功，尚不能区分早期转场与持续 activation-point 异常。 | 等更多 hittable 并核 frame 在窗口内，用其动态中心点；等待训练心得可点后进入。保留两日聚合、草稿取消、保存、搜索等全部断言；若 hittable 仍失败，另取本轮现场，不跳过守卫。 |

上述五个生产文件当前 SHA 与原冻结 manifest 相同。修正仅涉及 d05 的两个 UI 测试文件；细节及冻结 SHA 见 [UI-TEST-FIXES.md](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-TEST-FIXES.md)。Swift parse / diff 检查已通过；类型检查与四项原生重跑待主控。局部复核覆盖球桌动作接线、实际可点击状态与后置状态，不宣称完整 TP / 设备矩阵通过。
