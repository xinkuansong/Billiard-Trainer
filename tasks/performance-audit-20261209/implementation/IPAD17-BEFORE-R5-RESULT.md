# iPad 最低系统改前结果及测试修订

2026-12-09；原生产 c9a3502，快照 `5086ade478d56c3e6aa739ff3537b10080873850b2ab3e8dd276daddeb083a80`。Mac mini / Xcode 26.2 / iPad mini 6 / iOS 17.0，11 方法实际执行：**9 passed / 2 failed / 0 skipped**。这是改前结果，不是候选回归结论。

原始证据：`output/performance-wave1-20261209/ipad17-before-r5-evidence/`。完整回传并核验后，复制到 `ipad17-before-r5-review/` 才用 xcresulttool 读取，附件在 `ipad17-before-r5-attachments/`。旧 SSH 通道导致首次 rsync 中断，未完成目录另存 `ipad17-before-r5-evidence-partial-interrupted/`，重传成功；未拿部分结果作为完整归档。

## 已通过与失败

- 通过：自定义球形保存、删除确认/取消；试打及序列完整流程；轨迹偏好；换肤预览与恢复；浅/深色心得编辑搜索；普通完成杆临时俯视往返；两球形六姿态特写；来源消失后保留冻结历史。
- D1 计划/目标用例停在帮助页问题行查找。失败 AX 原文 `1F04A1C4-6D3B-4642-9E34-2782E47C705D.txt:37` 是 `StaticText`「怎样安排今天的训练？」；同一 Cell 的 `collapsed` Button 在下一行。原测试只查同名 Button，未到计划卡与目标断言。
- V79 实际来源回放用例停在 90 秒播放结束断言。逐次 step AX 均为「第 1/5 杆／等待回放」，录像点击后进入「加入训练」弹层，实际回放未启动。原合成 tap 事件 `3118F4A4-EB98-41BC-B811-79B6328CAA6C` 记录 portrait 坐标 `(719.5, 1091)`、parentWindowSize `(1133, 744)`。可观察失败是点击没有到达播放；底栏覆盖/框架命中坐标仍需新几何证据，不据单一事件认定唯一原因。

## r7 测试修订（尚未执行）

仅修改两侧相同的 `V54ScheduleUITests.swift`，SHA `d1cea1b8e0a6f5a871f70ae5707bbd7932bd810fe12af0ea7282165f36062511`：

1. 原系统提供同名 Button 时沿原路径；iOS 17 使用包含精确问题文本的同一 Cell 下的 `collapsed` 控件。保留计划卡标签/顺序/3次记录与1/4天全部原断言。
2. 播放前检查控件完整处于窗口内、在两个真实底栏按钮上方；必要时有界慢速滚动，附完整几何树及点击前图。中心点击后拒绝「加入训练」弹层，并新增必须离开「等待回放」的开始断言；原90秒结束及「回放」标签断言保留。滚动若未使控件可见仍失败，不绕过失败或改变生产页面。

Swift syntax parse 通过；不是 typecheck 或原生通过。补丁在 `output/performance-wave1-20261209/ipad17-v54-r7-test-only.patch`，SHA `25df64e486c2cd5108712d69d08dcb313baf85a0c029262b46a2adac66a994c8`。改前 r7 快照 `89b7bb3786c0bedaf650dadd8444cd7f8cd9aa27d85fdb931822158b8e18602e`；候选 integrated-r8 快照 `bb55070eb8e658868ba2f05609617cf8c123452ef8b1820cafc3ddc4a1686e6f`。12个生产文件逐项SHA仍与 integrated-r2 相同；在途 iPad 候选r6继续保留其旧测试身份，不修改冻结快照。

本任务失败临时设备 `E2A6222F-560F-4A35-9077-3BFE7C582697` 在证据回传、确认无租约后通过生命周期工具退役；queue cleanup仅回收本任务 build/source/无引用快照，其余设备未动。候选/成对视觉审阅未完成，G3最低系统门槛尚未通过。


## 提交前独立复核补强

同模型审查确认两处定位符合原AX/录像，并指出“非等待”谓词可把缺失值误认开始。提交前增加 `exists == true` 且值必须属于当前控制器七种非idle phase；最终播放结束强断言继续保留。新测试SHA `23b10396bcb1aac499e4603f732b1c720d084b64e1d2a8f9bde77f21d69bdd8d`，原/候选逐字相同。

真正拟执行的Pad r7使用：native-before-r8快照 `9d24eb7ab758f9cebe79c91401a866e209445f3fb54974053f14eced79faf488`；integrated-r9快照 `754dfd147e44f5fb3b4b5a83ce0d680ed0c6fec98e8abca3706034b16d8cea96`。上节前两个冻结快照仅提交前准备、0执行；不覆写其身份。


## 横屏条件固定（Pad r8）

原11方法suite先跑V52，V54继承iPad横屏；仅两方法单独执行若默认为竖屏，不能复现该几何。已在两个目标方法加入Pad-only `landscapeRight` 及launch后实际window宽大于高的有界等待/断言，Phone不进入分支，当前测试SHA `03723cb6bc6fe398af5a6d07b28281c04b42bc0f26412912eee71f1dd4f5a398`。

旧Pad-before-r7在queued状态取消、0执行，并完成回传收尾，未把它当运行结果。替代快照：native-before-r9 `1e72d343629d2bb9c95e28e5e41e9c869a4dd2fad802341aec4b8608a5570832`；integrated-r10 `ee05b9f6977476e4c9dc358cc780aa87368ce534d0c9572a159a1c8f27fb6b6e`。当前准备完成未提交，主控已读补丁；变更只有V54，12生产及其它文件/执行位保持，证明 `output/performance-wave1-20261209/v54-pad-landscape-r8-preparation.json`。计划job r8各2方法；不改变在途候选r6的19方法身份。
