# 首轮四项 UI 测试入口修订

2026-12-09。主控授权在既有 d05 worktree 修正四项入口；生产、D4/D5 源及单测均保持冻结。不新增测试、不 skip、不更改启动夹具、不移除或放宽原有后置断言。依据见 [UI-BASELINE-TRIAGE.md](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-BASELINE-TRIAGE.md)。

## 变更及证据

1. `DailyStandardFreePlayUITests.testTryoutModeAndManualSequenceControls`：`element("tryout.rearrange").buttons["重摆"]`，使用既有跨类型 identifier helper，等待 `exists && hittable && enabled` 后点击。AX 完整父子结构为 `877AEC6F-F867-4475-9CBF-C62F85BA785A.txt:21–22`，原按钮查询仅因限定 Button 而漏掉标在 Other 的 ID。原第 1/6 杆、开始/击球/暂停/继续、上下一杆、结果保持、切模式和场地范围断言逐字保留。
2. `TablePreferencesUITests.testLocalTrajectoryHiddenMemoryAndGlobalSameDetailUnhides`：仅其局部 `generalFull` 改当前“全部轨迹”，滚动后断言原设置控件可点击，有界等待选项可点击。AX `20A1BFD8-57F2-484F-88C5-54E755C29599.txt:131`、录屏 `16CEFE1C-5677-45AD-B07F-2FEFA04784F2.mp4` 与当前 `TrajectoryDetail.label` 一致。原隐藏记忆、shared:shot 独立值、重复选择相同全局值后取消局部隐藏均保留；同文件其他测试未修改。
3. `TrainingUtilitiesUITests.testJournalPagesLight` / `testJournalPagesDark`：仅共同 `journalPages` 增加有界 hittable/enable 等待及窗内非空 frame 检查，再点该元素的归一化中心；不是硬编码屏幕坐标或无条件重试。原运行两次 semantic `tap()` 的 hit point 均为 `{-1,-1}`，而完整 AX 与末帧显示更多按钮位于首页右上。随后等待“训练心得”可点击，再继续原两日聚合、空记录排除、未保存取消、键盘、逐记录备注保存与搜索断言。实际展开/导航尚待重跑证明；若 hittable 守卫仍失败，不以坐标点击强行跳过。

## 冻结文件

根目录 `/Users/song/.codex/worktrees/cuephys-performance-audit-20261209/d05`。两个文件修订前的 Git HEAD 字节均与 `before-native-r1` 的 `snapshot-manifest.json` 相同。

| 文件 | 修订后 SHA-256 |
|---|---|
| `CuePhysUITests/DailyStandardFreePlayUITests.swift` | `019fa7c87b75da7f2034293006d73d42cff3ca8f0482fc7452d477175e8c6513` |
| `CuePhysUITests/TrainingUtilitiesUITests.swift` | `e1fd05faf60c85cd99d33f272d1d5b4f517095fbc529c142d09e6d6642c347e2` |

原 SHA 分别为 `de191931d4b41bffe771a4cf525c195646f8fce0c829aae786c4e2c5e5274bff`、`cc5f7cc25d62f0a1fb29b4c082e6c54098c903f8d254131ba1b813082bd58332`。D4-TESTS / D5-TESTS 所列 8 文件已逐项重算 SHA，全部仍匹配交付冻结值。

## 已做验证与待办

- `xcrun swiftc -frontend -parse CuePhysUITests/DailyStandardFreePlayUITests.swift CuePhysUITests/TrainingUtilitiesUITests.swift`：exit 0；仅语法解析，不等同类型检查或测试通过。
- `git diff --check`：exit 0；逐段确认只改上述入口，原后续测试体未动。
- 本轮执行数 **0**。主控把同样两文件同步到 before/candidate 冻结快照，再分别跑以下 **4 项**；按实际结果和附件逐项验收，原失败不可覆盖：

```text
CuePhysUITests/DailyStandardFreePlayUITests/testTryoutModeAndManualSequenceControls
CuePhysUITests/TablePreferencesUITests/testLocalTrajectoryHiddenMemoryAndGlobalSameDetailUnhides
CuePhysUITests/TrainingUtilitiesUITests/testJournalPagesLight
CuePhysUITests/TrainingUtilitiesUITests/testJournalPagesDark
```

`TablePreferencesUITests` 实际声明在 `DailyStandardFreePlayUITests.swift` 内。邻近未选用的 `testGeneralSettingsReachabilityAndTrajectoryReapply` 仍含旧文案，仅记录静态风险，不扩大本次修改范围。若四项之后才暴露后续失效，应保留新失败现场单独定位，不提前删断言或归因性能实现。

## r2 后续失败与 r3 修订冻结

以下为同日主控新增授权；上表 SHA 是已进入 r2 的首版测试，保持其历史身份。先依据主控抄回的[进行中日志](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r2-live-tests.log)形成草稿，随后重读终态导出的完整 AX 并核实际画面。终态原件为 `output/performance-wave1-20261209/native-before-r2-evidence`，附件为 [native-before-r2-attachments/manifest.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-before-r2-attachments/manifest.json)。原 r2 失败保留，r3 尚未执行。

- r2 的 tryout 已越过重摆并完成“第 1/6 杆 / 开始”等原前置断言，后在 `closeMenu` 失败（日志 365–381）：全局“关闭菜单”同时命中背景 Button 和子菜单 `dailyClearance.menuClose`。`FreePlayView:2184–2187` 是背景动作；`DailyHUDPanel:191–202` 只在有标题子菜单渲染 header/X。新的局部 helper 先核菜单存在；有 header close 时只接受 panel 内严格唯一、hittable/enabled 的 close；无 header close 时仅接受单 root panel 加严格唯一、hittable/enabled 的既有背景关闭按钮。两条路径点击后都等待所有 menuPanel/menuScroll 消失。找不到目标不能算关闭成功，不使用任意坐标。
- r2 的 `TableMenuRetentionUITests.testDailySettingsStayOpenAcrossSelections` 在选轨迹子菜单后进入 `reveal`，读取 `menuScroll.frame` 失败（日志 574–591）：两个同 ID panel 各有同 ID scroll。`FreePlayView:2210–2218` 保留不可交互的 root 来维持返回滚动位置，同时展示子菜单；当前 ID 并不承诺全局唯一。新的 `reveal` 先将 scroll 限定为实际包含目标按钮 ID 的范围，等待该范围严格只有 1 个且可点击、目标 Button 严格只有 1 个，再取 `.element`。原滚动显露、选中值、菜单保留、返回 Y 坐标和关闭断言都保持；不靠 firstMatch 吞掉歧义。

终态附件复核：完整读取 `3F8D5D2C-2A5F-4A4A-B718-A1AAB01B70F3.txt`（tryout，99 行）与 `9DC8A075-9F38-4200-BDEA-49A5B02C33DB.txt`（retention，85 行）；后一份与诊断时 AX `326926E4-837A-4591-A542-655456F98202.txt` 去除临时对象地址后逐字一致。前者背景 close 在 panel 外，子菜单内唯一 ID close；后者根 scroll 无选项 Button 子节点，目标 `dailyClearance.trajectory.2` 仅在第二个子菜单 scroll 内，支持按目标作用域定位。已打开 `546E142E-5E26-4F17-A423-AC1B4BFE245F.png` 及 retention 录屏 `49EB8BBD-3015-4A2A-9206-A4B41CF134E6.mp4` 最末帧：各只有一个实际可见子菜单，关闭 X / 目标项可见。只证明本次可见状态，不证明新 helper 点击结果或 before/after 画质等价。

仅改 d05 `CuePhysUITests/DailyStandardFreePlayUITests.swift`，冻结 SHA 为 `ce56b54561232ddf8d87c61a001b097db41897e9e0b4dff0dc33fc9034686faf`；已核 r2 冻结源仍为上表 `019fa7c8…`，未写入 r2 快照。`DailyHUDPanel.swift` 依据 SHA 为 `14de2c906d5f53a5da926e77d97f66753b6536fcf126dbc8facbfcdcbe795464`，`FreePlayView.swift` 为 `5d8dabdd7d10d78b21a06ba606be79c94d3dac18781856068fbddefc04f3bc67`。

此冻结修订 `swiftc -frontend -parse` / `git diff --check` 均 exit 0；**0 项执行**，待主控新 r3 原/候选同测试。共享 `reveal` 影响 `TableMenuRetentionUITests` 的 7 项现有测试；已核 r2 清单实际选择 `testDailySettingsStayOpenAcrossSelections` / `testDailyTargetContactPointMenu` 2 项，后续至少与 tryout 一同复验，未选 5 项不宣称通过。不凭已通过前置推出剩余流程或视觉通过。TrainingUtilities 及 D4/D5 全部 8 个文件 SHA 与上一轮冻结值一致，停止写源。

## Phone r5 实际补测

原版两个菜单方法分别41.930s/16.878s通过，慢拖定位已跨过先前aimModeMenu目标；这些是含等待的测试时长，不是性能收益。P36诊断145.255s失败，全部27份table.scene snapshot.value长度512，未通过完整JSON校验；3D前两组常在2.39s/3.94s完成且HUD存在，2D前两次HUD为空，仅最后约5.12s有frame。仍保留每阶段两份完整按住窗口样本的要求；查既有完整value API后修订，冻结r5与失败附件不覆盖。
