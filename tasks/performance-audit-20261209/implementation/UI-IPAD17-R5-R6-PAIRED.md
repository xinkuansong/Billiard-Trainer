# iPad mini 6 / iOS 17 — before-r5 与 after-r6 原生画面复核

审查者：/root/audit_d05_data_services，沿用当前会话模型。日期：2026-12-09。只读原件；未改生产、测试、资源，未构建或操作设备。此前 before-only 报告及索引保持原样。

**结论：本轮视觉验收尚未完成。** 46 对、92 张原始 PNG 均已逐张完整打开；42 对在实际可见状态上未发现新增差异，P19 保留旧预览不同步，P23/P38 采样状态不可比，P40 保留明确可见位置差异。四者不是同类“回归”。不能用 UI 方法通过或逻辑测试通过消除这些未决。

原版 11 UI = 9 通过 / 2 失败；候选 19 = 17 通过 / 2 失败 / 0 跳过，其中 8 个逻辑测试通过，11 个 UI 仍为 9 / 2。两次失败方法相同。此处只记录已归档结果，不把测试耗时、偏好“60 帧”或截图 FPS 标签当作性能测量。

| 冻结项 | 原版 | 候选 |
|---|---|---|
| snapshot_id | 5086ade478d56c3e6aa739ff3537b10080873850b2ab3e8dd276daddeb083a80 | 0d1a60e131c6369bcae365729dd37e54751bc5c56f215d32c6732e5bb272ea3f |
| 产品来源 | c9a35029451b7648a63532272dfed29173fceeea 基线快照 | 同 commit 上本轮候选工作区快照 |
| 设备 | iPad mini (6th generation), iOS 17.0 / 21A328, arm64 Simulator | 同型号、Runtime、架构；独立设备实例 |
| V52 UI 文件 SHA | a2d68a47725b2700675f60419d4a61921349c3bfe3050205656c431b8f1d2a9c | 与原版逐值相同 |
| V54 UI 文件 SHA | 8c5b5a0a4eaf3620e5785c3f50d146fd1f4419c9070f9625786fccfc7b6c5046 | 与原版逐值相同 |

归档入口：[原版 summary](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-review/summary.json)、[候选 summary](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-review/summary.json)；原附件 [before manifest](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/manifest.json) / [after manifest](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/manifest.json)。完整路径、SHA、时间戳、逐对判定、6 JSON 原件及递归差异见 [机器索引](/Users/song/projects/13.billiard_trainer/tasks/performance-audit-20261209/implementation/UI-IPAD17-R5-R6-PAIRED.json)。配对使用 selector + 附件名前缀，实际画面优先于文件名。

## 四处仍需补证

| 对 | 原图事实 | 当前判断 | 最小后续证据 |
|---|---|---|---|
| P19 | 两侧“赛事蓝”均选中、组合文字均为蓝，但预览仍是绿呢。 | 旧不同步现象相同；此消费者最终蓝呢质量尚未验收。 | 同台呢页，在实际预览应用目标材质后记录选中值/应用资源身份与就绪画面；保留有限时间序列，不能在 R1b 顺带改预览时序。 |
| P23 | 原版重启后的球桌风格预览为空，候选已出现标准炭灰桌及蓝台呢。 | 加载阶段不可比；不能判质量回归，也不能直接判等价。 | 原/候选同一恢复入口、同样场景就绪条件后截图，核完整桌/台呢/球房组合。 |
| P38 | fixture0 2D 原版图无圆形 HUD，仍有“暂用自由模式”提示；候选有完整 HUD。 | HUD 的采样状态不可比，不能由 held 文件名或 Passed 推定原版已出现。 | 相同按住协议与球形，记录按住窗口内 HUD 存在/frame/截图时间序列，保留按住及松手断言。 |
| P40 | fixture0 第一人称两侧 HUD 均完整，候选相对背景可见向左、向下平移；母球红点纹理朝向也不同。 | 明确可见差异，归因未决；阻断 A1a 对应视觉验收。 | 优先同步真实输入方向/微拖事件及时间，HUD.frame、placement focus/safeRect/previous/result、完整 camera/projection/viewport，并采最初 placement 与后续帧。 |

没有用像素目测当作 AX.frame；本报告只保留 P40 平移方向，未给精确位移量。背景和球杆投影看起来近似，不能证明完整相机或当前输入相同；连续微拖的截图时刻可能对应不同输入，但这也仍是待证假设。未固定初始化/动画状态前，不将母球红点朝向变化归因于材质缓存。

P19：[原始 before PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/37112238-21A6-4818-844A-0E0D5A53DC50.png) / [原始 after PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/C5878920-F360-4265-B67F-EC43F25A8CD0.png)。

P23：[原始 before PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/2C25E908-5295-48C0-9E98-4781B0877BB0.png) / [原始 after PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/B1A51878-BCA0-4943-BA89-FA6193596AFF.png)。

P38：[原始 before PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/1DE8E592-F347-4204-BCF5-4619B1EDB1A5.png) / [原始 after PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/E31E0784-DCD6-4502-8357-E61B44E1F0F9.png)。

P40：[原始 before PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/C562A992-276B-41E3-B2B9-EF6C384EF8C8.png) / [原始 after PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/ACB7550E-A84D-4169-B6B9-562BFA38753E.png)。

两侧成功方法的附件没有 MP4：现存视频仅来自 D1 和 V79 两项失败，不能用它们补足材质页或六姿态时序。Phone P36 生命周期证据由主控另行排队；可以关联机制，但不能替代本 iPad 的同步状态。主控既定原生 Release daily cloth 往返可补真实 Blue 消费者；仍须区分每日球桌与本次设置预览消费者。

## 临时俯视往返：图像与状态均可比

P35 → P36 → P37 的 3D → 临时 2D → 原 3D 画面两侧未见新增差异。这里的 P36 是本索引临时俯视图，与 Phone 未决 P36 不是同一张图/同一问题。

实际解析每侧 3 份完整 JSON，并先逐侧再跨侧递归比较：

- 每侧 3 阶段的 intent 完全相同：aimX 0.46347913、aimZ -0.88610786，velocity 2.0，spinX/Y 0.0，phase playing，dailyShotCount 0，cuePlacement none，game chineseEightBall。
- 6 个球的 key/world 三阶段逐值相同；主 scene.camera 12 数值三阶段一致。临时显示投影/球屏幕坐标按俯视变化，没有把它们错误要求成主相机投影。
- 两侧各自 return.scene == before.scene，为整个原始 scene 对象精确相等。击球可用性均为 true → false → true；diagramSurface 均为 main → temporaryTopDown → main。
- 原版与候选的对应阶段，完整递归差异仅有 51 条身份/进程/时钟诊断路径；temporary/return 再有 twoView2DHeldSamples 的 13 → 20 采集计数差异。所有差异逐项保存在 JSON，没有整块忽略 dailyLayout。这是采集计数，不是业务变化，不能称性能收益或几何变化。
- 临时阶段相对进入前，仅 scene 顶层 balls、pockets、diagramSurface、displayedCloth、displayedTable、temporaryTopDownActive 改变；世界球位不变。返回后的根 camera 诊断累计计数/参考轴与 stage 名仍反映一次临时俯视操作，未混入 scene 相等结论。

设备 UUID、实例引用、pid、单调时钟与附件时间戳在机器索引中分列。根 camera 文本中的 SCNVector3(x: 被原诊断分词截断，不作为完整向量依据；相机比较使用完整 scene.camera 数组。此结果只覆盖临时俯视往返，不能替 P38–P43 六姿态补全同步输入。

## 两项失败原件复核

**D1 计划列表/训练目标导航**：两侧完整 AX 都已进入“使用帮助”，目标“怎样安排今天的训练？”是 Cell 内 StaticText，frame {{16,117.5},{1101,44}}；同 Cell 有独立 collapsed Button，frame {{1090.5,133},{10.5,13.5}}。按带该标题的 Button 查找会失败；这些 iPad 运行尚未抵达计划列表/训练目标页。最小补证是测试使用已观察的所属 Cell/唯一可点击 disclosure 几何入口，保留后续页面断言，再两侧同测；主控处理测试，不在本审查改产品。

AX：[原版完整树](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/1F04A1C4-6D3B-4642-9E34-2782E47C705D.txt:37) / [候选完整树](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/4136F042-0968-494F-B028-A71CE5807C46.txt:37)。另实际打开两侧 MP4 的 9 秒帧，均是有 4 张模板行的训练首页；该有限片段不呈现失败时的帮助页，不能把 MP4 时间直接对齐 XCTest 操作时间，帮助页判断以失败 AX 原件为依据。

**V79 历史来源进入动作回放**：P46 两侧仅证明历史详情 sheet 中来源和成绩可见，不能当作播放画面。每侧 90 份等待查询 TXT 均同时包含 drillScene.step=第1/5杆/等待回放 与“加入训练”。两侧本地原 MP4 的 16 秒、25 秒帧都实际显示“加入训练”sheet：16 秒时原版底层场景尚空、候选已渲染，25 秒两侧均有已渲染背景且 FPS·静止。因此运行等待期间出现加入训练面板是实证，但不能断言唯一成因，也不能称回放引擎耗时 90 秒。

候选首/末查询：[首](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/67ED2D44-FCA9-41B7-A392-12314886E3B9.txt) / [末](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/8B71463B-D6A7-46CA-A4CA-D0D66B99F0CD.txt)；原版首/末及所有视频文件 SHA、所看帧时间见 JSON。最小复验应先核真实播放控件作用域、hittable frame 与布局就绪，确认动作进入回放而非加入训练，再保留原逐杆进展断言。

## 逐对可见状态记录

下表“可比”只表示原图可见部分没有新增差异，不等于所有交互/完整数据/画质维度验收。状态栏时间、由 Date.now 夹具生成的训练时段分列；原有遮挡也保留。42 对可比、1 对同旧现象、2 对状态不可比、1 对差异未决的分类详见 JSON。

| 对 | 实际消费者 / 判定 | 原图 |
|---|---|---|
| P01 | 居中删除确认文案、取消/删除及背景选中模板一致；仅状态栏时刻不同。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/8BE6355D-1185-4BC8-8B53-D75BC4E92121.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/F6926E74-A390-4337-97DB-A71AC46E7254.png) |
| P02 | 用户球形删除后为空，4443和L余项、禁用开始和新建入口一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/937B9026-320B-42EE-ACCC-64AAF447DF21.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/EB7C32DE-87A5-4F9F-BD1A-35644D3EA8F4.png) |
| P03 | 第1/6杆8号低杆小力度、六袋球桌、球位和轨迹/球杆与全部控件同态；状态栏时刻独立。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/1FFEE88E-DE52-4D37-A11C-FB34642ECEE7.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/CA3944FF-BFD1-43C1-A2B4-CB50BDCBF860.png) |
| P04 | 序列菜单选中与灰化瞄准模式、完整菜单分组和位置一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/6235EE6D-9235-4D5D-89C8-5389BE852D21.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/8362298B-A544-4CFE-9AA1-53FA8EF5AE1E.png) |
| P05 | 自由选中/进袋启用、序列到自由提示变更与菜单布局一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/AF3E2354-54FC-43B0-B938-498E0CDEC8C1.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/622F5613-8401-407D-BA0A-BE9941902DF7.png) |
| P06 | 瞄准模式子菜单进袋选中、自由未选和击球按钮一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/11F61217-F376-49F7-8C69-80D28614738E.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/DDB3BAB9-5F10-4AEF-BC6D-C86BDC71D102.png) |
| P07 | 自由击球结束母球及8号球位置、无轨迹/球杆和重打状态与原图相符。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/FB63A46F-E3EA-4D92-BD4C-BDB340C87C03.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/EA7FB984-03C4-4881-9563-BF257CB38A55.png) |
| P08 | 重打后母球/8号复位、黑色多库预测和白色方向线恢复，击球状态一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/0746A86A-8CA9-43ED-BDAC-AC6764690913.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/A053037A-3603-4934-9060-3A870CD8F51B.png) |
| P09 | 2D序列第1杆暂停、母球最终位置、继续及上/下一杆启用状态一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/A037416E-66C2-405B-A1C5-46B9C32BB4D6.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/60DF1C0E-ACFD-4B54-A0A4-9F802F62E427.png) |
| P10 | 3D第3/6杆暂停、球/袋/材质与控件一致；两侧继续按钮均覆盖5号球，保留既有布局问题而非认定无瑕疵。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/49EC8139-42D6-47C7-9AE6-557A912F6FD9.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/1C9CC6EC-DC20-48B0-9D54-1692D5DCFE6F.png) |
| P11 | 序列完成文案、重新开始和禁用下一杆一致；近景球桌视锥内无球，不能由截图推全场景球丢失。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/FD77777D-33C5-4255-9FF7-36C3140DFBD2.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/B4DCE40C-0657-485F-A554-92011BABAF38.png) |
| P12 | 模式复位第1/6杆自由、母球8号与方向线恢复一致；3号与右侧击球/速度区域重叠、4号在右边缘部分出画均原版已有。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/00A51539-9BBB-4B90-B7CB-FADA9D6FDAC3.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/8A9B2B57-B5B0-4608-B745-9BDBE5AB2348.png) |
| P13 | 关闭轨迹线选中；无方向/预测线但假想球圈保留；相机、球位及背景一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/BEF495E9-9E91-4EC4-B150-AE4070E98635.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/2332B083-8E6E-4D75-819F-E5404934FC2B.png) |
| P14 | 全轨迹选中、白线和黄色目标球轨迹恢复；球位/材质/控件一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/380532CB-EAA3-4E4E-AE46-87089B8E70F3.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/694EDBBA-AF3B-433B-9CF4-F6428DF8525E.png) |
| P15 | 通用设置布局/跟随系统/60帧选中/声音关闭/球房装备值一致；60是偏好不是实测帧率。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/1F802DE5-CB9C-4DC1-B997-0C8C8F4F6F51.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/4171A358-AA0D-4C2C-9D07-DB7E4A434DE9.png) |
| P16 | 原名appearance-settings，两侧实际仍通用设置，不能当独立外观详情覆盖。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/872B8FFC-86F9-4CD6-BF5F-DCA316530FC8.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/E29F1039-9452-45A8-90B5-4B470B89A3E9.png) |
| P17 | 标准炭灰木纹选中，完整绿台呢桌体/六袋/桌腿、阴影和文案同态。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/8972C463-5A84-4C76-89E9-780ACDB73800.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/09A2F873-BD28-48BE-9D14-3A5A894AC2F6.png) |
| P18 | 台呢页经典绿选中、组合文字与绿台呢标准桌预览同态。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/BADD3B8A-E3B6-4B37-B3E0-4DED3A789406.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/98988B19-5700-46E4-BE40-3E6E5D600558.png) |
| P19 | 两侧均赛事蓝选中且组合文字蓝，实际预览台呢绿；可见旧未同步现象相同，不能据此验收最终蓝色预览。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/37112238-21A6-4818-844A-0E0D5A53DC50.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/C5878920-F360-4265-B67F-EC43F25A8CD0.png) |
| P20 | 温润木质球房、壁灯/球杆架/沙发/地毯与蓝台呢标准桌可见一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/152C8AAC-6DB2-4BE3-9CAB-E458256E2A39.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/369F6EEE-531B-4A63-ABA3-DEC4AD922557.png) |
| P21 | 当代东方格栅/顶棚/地毯、蓝台呢标准桌与文字/选中状态一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/943B96CA-C0CC-4C7D-BFB8-4FAFFD08D3CC.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/282274AB-3B6B-4D19-9595-09157AC4F384.png) |
| P22 | 极简赛事灰墙/炭灰地毯及蓝台呢标准桌同态，六袋和桌体未见新缺失。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/79D06D7D-6F8E-4641-AF7B-74B064D90B43.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/4192E114-19F0-44FB-AA4F-64B5C9A9449A.png) |
| P23 | 候选已渲染标准炭灰球桌/赛事蓝，原版对应帧为空白。组合文字/标准选中一致；不是同渲染状态，不直接判画质回归或等价。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/2C25E908-5295-48C0-9E98-4781B0877BB0.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/B1A51878-BCA0-4943-BA89-FA6193596AFF.png) |
| P24 | 截图名含standard，实际两侧经典原木选中，棕木桌边/桌腿与蓝台呢一致；不误算标准桌消费者。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/40BCDB7E-EB1B-41AF-A4E6-E66F1819C6D3.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/380A5C5F-6B2B-4F45-AF91-046608113C93.png) |
| P25 | 深色心得列表两日1/2次、标题/心得文本、搜索与60天PRO提示一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/0F2EF392-8619-4717-B11E-1221C9FA94CD.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/438AC4A2-345C-4D47-9AF9-A6BD74CB6D71.png) |
| P26 | 深色心得详情日期、整次/两动作心得、记录链接及编辑入口完整一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/A2BC6585-D57C-4E1D-B655-E3A9494EF357.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/8523D071-3ACB-4994-8EC3-AAA68EE64EA4.png) |
| P27 | 深色编辑未保存文本/插入点、键盘与收起键、取消保存位置一致；动作正文被键盘覆盖的状态也一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/C8ACBD34-F887-4C37-9659-AC720A637976.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/2CCDB4E3-A7BC-4736-B3B3-2348DCAF963B.png) |
| P28 | 深色无键盘编辑三字段，新增下次保持停顿/注意送杆文本和日期一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/09F1F42D-7790-460F-8B2E-501FD2BE8819.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/B7BADC7B-315B-48D1-B892-3E2D2B7755B4.png) |
| P29 | 深色12/6两次训练16:30/10:30顺序、心得及记录链接/日期完整一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/66BFEE16-20AB-4626-AA6E-CFC0B942852E.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/CD5A93A3-96F2-4982-A5BC-9DE76C1BAA9B.png) |
| P30 | 浅色列表两日/3记录、白卡黑字、搜索/60天PRO提示一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/BA745AB3-1F9A-4EA9-9D5D-C09FC61D2C51.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/108D369C-95AC-4A08-9A89-99AB707BDD3F.png) |
| P31 | 浅色详情文字、层级/间距、整次和动作心得/日期/链接一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/E5770FC4-9460-4F0A-B59A-4BE070CC36D3.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/20CD04C9-8BB4-464C-8F09-2C53986ED5DA.png) |
| P32 | 浅色未保存文本和输入光标、键盘/收起键与保存取消位置一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/19D00290-58FF-4012-8D55-EE4D49D62D11.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/BF05EAEA-A110-4AA9-AEC0-8505F90B74C9.png) |
| P33 | 浅色编辑三字段全文、修改字串、日期和操作按钮位置一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/2622D72D-9F52-48FE-BD6F-D735E64305B8.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/56CC92AE-2211-45BD-89A2-793E5356BE9E.png) |
| P34 | 浅色12/6双记录16:30/10:30、心得/记录链接及2次训练数量一致。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/9C168A7E-0EE7-4C8C-B4B0-378E8EFB3E10.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/C5D7DD2B-9A4A-43E8-9480-AA4424337086.png) |
| P35 | 临时俯视前蓝台呢原木3D构图、球/轨迹和站姿选中一致；无HUD。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/3E6A87D6-0E48-408F-8213-987D10BAA672.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/806F0F5B-AF2A-419B-9457-C3E5FF0E136F.png) |
| P36 | 临时俯视完整六袋/6球、球杆/预测线、3D保留背景与控件灰化一致，眼睛高亮；本P36为iPad临时俯视，不等于Phone未决P36。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/A1E9A05C-5863-4D13-9031-8BB5E654E667.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/61BB11D5-2677-4865-8BDF-5692134C677D.png) |
| P37 | 返回后与P35相同3D视图/球/轨迹与可用控件，跨侧未见可见变化。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/CDACE830-D019-487F-B279-B8DC46BEEF08.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/3D805FDA-ABE0-4337-8FAF-6CFD74705B74.png) |
| P38 | 候选fixture0 2D完整圆盘出现在目标右下；原版该截图无圆盘且有暂用自由模式提示。球桌/原球位置及侧控件一致，但不能比较HUD或把缺口归因生产。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/1DE8E592-F347-4204-BCF5-4619B1EDB1A5.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/E31E0784-DCD6-4502-8357-E61B44E1F0F9.png) |
| P39 | fixture0第三人称HUD在目标右下，完整边界/内圆/1号/假想球/线条、位置大小与原图一致；FPS即时值不计画质。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/ACB2AA0B-7C41-4663-8561-22AA24D9C0EC.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/04E36A28-6E0E-4B9C-ABED-DB845B0C6ACD.png) |
| P40 | fixture0 第一人称 HUD 两侧均完整，候选相对背景可见左/下平移；母球红点纹理朝向也不同。该组没有同步 scene/输入/placement JSON，不能确认同一相机与微拖输入，不能归因 A1a/R1b。保留未决；不把目测像素估计当 AX.frame。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/C562A992-276B-41E3-B2B9-EF6C384EF8C8.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/ACB7550E-A84D-4169-B6B9-562BFA38753E.png) |
| P41 | fixture1 2D完整HUD位于2号右上，球位/杆/轨迹与UI同态；不以图像等价冒称完整camera数据等价。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/0B4257A7-4BB5-44D4-ACD3-56A9AA7D6425.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/1FA4A145-96B5-4B01-802D-89368345310E.png) |
| P42 | fixture1第三人称HUD位于2号左上，完整内外圆与竖直瞄准/目标线、背景球形及控件同态。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/AEF6531B-349C-4464-AE11-2D61394EACF8.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/29B3DAA2-0C05-4B59-82BC-B8270B39876F.png) |
| P43 | fixture1第一人称HUD目标左上完整可见，球/球杆投影与边袋和背景同态；没有P40式可见位置变化。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/10EFAB2C-0FA0-4482-84B2-4530467FFB26.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/12799501-BEDC-4A65-9997-B3CA9EAC9491.png) |
| P44 | 官方来源箭头/冻结动作标题、7/10、70%、38分钟及编辑数据一致；训练时段按两轮Date.now不同，诊断时钟单列。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/38905828-2130-4C22-939F-91EF7B98BBC0.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/A8F72303-CF4C-4C1B-94B1-888EF70C1F66.png) |
| P45 | 删除来源模板变灰/无箭头，7/10/70%/38分钟及编辑入口保留一致；时段按启动时间不同。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/7DE9CD9C-AA49-410F-B6CC-71267534BEB8.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/D5E11023-F784-4180-A7B9-AC8794C8D4C0.png) |
| P46 | 历史详情sheet动作库半台直线球来源、8/10/80%/8分钟及背景记录一致；时段随启动不同。这不是动作回放画面。 | [before](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/FE4B87ED-DFDC-4093-92BE-B476F38B53E9.png) / [after](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-after-r6-attachments/208F3906-9E02-4C1D-A75E-8B7FBE97A1C4.png) |

## 适用规范与边界

沿用已读取的 UI Reviewer（57）、设计系统与球桌统一规范。本次局部对照复核 TP01/02/03/05/08/09/10/13/15/16/17/19/20/21/23/25/26/27/29/30/35/36 的相关可见状态及临时俯视输入保护；不称整套 TP01–TP36 已完整实测。P10/P12 既有控件/球重叠如实保留，未用本次性能范围掩盖旧布局问题。

目前可收录 42 对可见等价证据及临时俯视往返状态证据；A1a 的 P40/Phone P36、R1b 的 P19/P23 目标预览状态，以及本机 D1/V79 未完成的消费者流程均仍需对应证据。未扩大设备矩阵，未替主控宣告整批放行。

