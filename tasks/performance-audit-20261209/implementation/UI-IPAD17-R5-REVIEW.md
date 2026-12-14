# iPad mini / iOS 17：before-r5 原生视觉基线

状态：**before-only，候选 r6 尚未配对；不作本轮优化的视觉等价或性能通过结论。**

审查者：audit_d05_data_services，沿用当前会话模型。2026-12-09。只读证据；未改生产或测试，未构建、运行设备或读取真实用户数据。此次为已有页面局部性能改动的原生回归，沿用本轮已读 adapter、57-ui-reviewer、UI 角色、设计系统与球桌页面规范，补核检查表影响项。

## 证据与覆盖

- 原生测试：iPad mini (6th generation) / iOS 17.0 (21A328)，arm64 Simulator；设备 E2A6222F-560F-4A35-9077-3BFE7C582697。**不是用户真机，也不是真机温升、帧率结论。**
- job：perf-wave1-ipad17-before-20261209-r5；snapshot：`5086ade478d56c3e6aa739ff3537b10080873850b2ab3e8dd276daddeb083a80`，origin c9a35029451b7648a63532272dfed29173fceeea / quiescent-working-tree。
- [summary](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-review/summary.json)、[tests](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-review/tests.json)、[原附件 manifest](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-attachments/manifest.json)、[原执行日志](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/ipad17-before-r5-evidence/evidence/tests.log)。
- **46/46 原附件 PNG 已逐张打开原图**，另打开 1 张 launch 原图及主控从两段原 MP4 导出的 5 张帧；不声称连续观看完整视频。原附件 PNG 的 UUID、名称、时间、SHA、尺寸、真实可见状态逐项在 [机器图像索引](UI-IPAD17-R5-IMAGES.json)。散列只绑定文件，不代替目视。
- 原附件只有临时俯视的 3 份完整状态 JSON。六张 closeup 截图没有对应同步 scene/controls JSON，不能借临时俯视的状态替代六姿态输入。
- XCTest：11 方法，9 passed / 2 failed / 0 skipped。方法耗时是自动化流程总耗时，包含导航、等待和断言，不能当业务响应延迟或优化收益。

| 方法（类名省去 UITests 后缀） | 原版结果 | 原图范围与有效事实 |
|---|---|---|
| CustomFormation.testDeleteConfirmationIsCenteredAndCancelPreservesTemplate | Pass | P01–02，删除确认居中；取消/删除流程由测试，图像显示确认与删除后的空自建列表 |
| DailyStandardFreePlay.testTryoutModeAndManualSequenceControls | Pass | P03–12，序列/自由菜单、瞄准选项、击球/重打、2D/3D暂停与完成 |
| TablePreferences.testLocalTrajectoryHiddenMemoryAndGlobalSameDetailUnhides | Pass | P13–14，局部隐藏无预测线，全轨迹选择后出现白/黄线 |
| TableStyle.testAppearanceCombinationAcrossSettingsPages | Pass | P15–24；**P19/P23视觉未证明完整目标状态**，见下 |
| TrainingUtilities.testJournalPagesDark | Pass | P25–29，深色列表、详情、键盘编辑、无键盘编辑、同日两条 |
| TrainingUtilities.testJournalPagesLight | Pass | P30–34，同上浅色外观 |
| V52DailyClearance.testCompletedShotTemporaryTopDownReturnsWithoutChangingAimOrLayout | Pass | P35–37 与 3 JSON，实际临时俯视进入/退出且记录字段恢复 |
| V52DailyClearance.testShotAlignedCloseupAcrossCameraModes | Pass | P38–43；5 图有圆盘，**P38 没有拍到圆盘** |
| V54Schedule.testD1PlanListAndTrainingGoalThroughCurrentNavigation | **Fail** | 无该方法原附件 PNG，2 个录屏抽帧仅首页/菜单；AX 停在帮助页，未完成计划列表/目标页 |
| V54Schedule.testHistoryKeepsFrozenSourceWhenLiveSourceDisappears | Pass | P44–45，官方来源有箭头，已删模板灰化无箭头；历史成绩保留 |
| V54Schedule.testV79HistorySourceOpensActualLibraryPlayback | **Fail** | P46 只覆盖历史详情；录屏帧/AX 后续为加入训练弹层，回放未验证 |

## 需要保留的原版可见现象

1. **PAD-B01 / P19**：`37112238-21A6-4818-844A-0E0D5A53DC50.png` 中“赛事蓝”已选，组合文字也为赛事蓝，实际预览台呢仍绿。后续 P20–22 房间页才可见蓝台呢；这证明后续存在蓝色画面，不能追认 P19 当时已同步。候选须匹配实际渲染状态；若加载阶段不同，先标时点不可比，不能直接判画质回归/等价，也不在本批顺带修旧预览时序。
2. **PAD-B02 / P23**：`2C25E908-5295-48C0-9E98-4781B0877BB0.png` 重启后的球桌风格页预览整块空白，组合文字“极简赛事·标准·赛事蓝”、标准选中仍可见。**该图不证明恢复后的桌面、材质或台呢已渲染**。原因与就绪后状态待证。
3. **附件名与实际状态分开**：P16“appearance-settings”实际仍为通用设置页；P24“table-standard-keeps-blue”实际选中的是**经典原木**，棕色球桌/赛事蓝台呢与组合文案对应。只按实际画面建立候选配对。
4. **PAD-B04 / P10、P12**：试打 3D 暂停图 P10 的右侧“继续”按钮与橙色 5 号球像素重叠；P12 有 3 号球与右侧速度/击球区重叠，4 号球在右缘部分出视口。记录为原版构图，截图不证明交互被阻断，也不推定本轮新增。
5. 心得两种外观文字、日期、动作分组、训练记录链接均可读；键盘展开时取消/保存仍可见，键盘是系统表面。取消后不保存及保存后的业务结果按各方法通过记录，截图本身不替代这些语义断言。
6. launch.png 是首页与品牌启动覆盖层叠加的瞬时图，不作稳态首页视觉通过证据。所有静态图中的 60 FPS、FPS·静止或设置 60 FPS 均不代表持续帧率实测。

## 每日清台与临时俯视

六姿态 P38–43 中，fixture0 / 2D（P38，`1DE8E592-F347-4204-BCF5-4619B1EDB1A5.png`）实际无独立圆形特写 HUD。fixture0 第三/第一人称与 fixture1 2D/第三/第一人称的五图均有完整圆盘、目标号码、假想球及线条；未见其圆盘遮挡目标球、球槽或侧控件。P39–43 在机器索引所记像素位置只是目视近似，**不是 AX frame 测量**。

原测试以手势调用前排定 3.5 秒截图，执行 5 秒 hold，松手后只断言 HUD 消失，没有截图时 HUD 必须存在的守卫。真实日志原首段在 t=18.94 s 调用 press、19.19 s 尚在合成事件、24.69 s 返回、25.70 s 检查 HUD 不存在；附件 added 日志在27.62 s。这些是自动化事件/附件时间，不能倒推出截图真实采样恰处于有效 hold。故该方法 Pass 不补足 P38 的视觉缺口，也不据此断言 App 从未显示过圆盘。候选若拍到圆盘而原版没有，先作状态不齐，不将其直接归为生产差异。

临时俯视 P35→P36→P37 的像素确实为 3D 站姿→整桌俯视覆盖层→原 3D 站姿。读取且解析：

- before：`0514D848-2194-4673-A6E8-9BAB3D969B06.json`
- temporary：`D520A455-19AA-4099-A518-D90DAD8650D5.json`
- return：`A12871DC-CEC5-4A32-81E9-6DD365E66691.json`

三态 intent 全字段严格相同：aimX 0.46347913 / aimZ -0.88610786，velocity 2.0，spinX/Y 0.0，playing / chineseEightBall，cuePlacement none，dailyShotCount 0。6 球 key/world 与主 scene.camera 12 数矩阵三态逐值相同。strikeEnabled 为 true→false→true，temporaryTopDownActive 为 false→true→false，diagramSurface 为 main→temporaryTopDown→main。**before/return 的 scene 对象全字段相同**；camera 文本诊断中的 overlayBuilds、2DActivation/HeldSamples、2D参考方向保留变化，不声称全部 JSON 字节相同。temporary 的投影/袋屏幕位置是俯视层数据，不能与主相机 screen 坐标混用。三态 clothSupport 都 requested/effective=true、profile R/reference，设备支持能力仅限本实例。diagnostic camera 的 “SCNVector3(x:” 等已被文本分词截短，精确矩阵比较使用完整 scene.camera，不使用这些截短字符串。

**这组 iPad 基线不能消除 Phone r5 第2轮第一人称 HUD 偏移（原 P36）阻断。**

## 两项失败的证据边界

**PAD-F01 / D1 帮助定位**：原日志 tests.log:3844 报冻结 V54ScheduleUITests.swift:34 的 XCTAssertTrue；查询是名为“怎样安排今天的训练？”的 Button。失败整树 `1F04A1C4-6D3B-4642-9E34-2782E47C705D.txt` 中：

- NavigationBar 为“使用帮助”；
- 目标在 Cell {{16,117.5},{1101,44}} 内作为同框 StaticText；
- 同 Cell 的 disclosure Button identifier 为 collapsed，frame {{1090.5,133},{10.5,13.5}}。

这是原测试角色假设与真实 iOS 17 AX 暴露不一致的直接证据；不是目标文案不存在，也不是计划列表/目标页渲染失败。后续应按实际 Cell/唯一 disclosure 与命中区域执行并保留后置断言。主控正在统一修订两侧，本报告不改测试、不把尚未走到的消费者标已验证。

**PAD-F02 / V79 来源回放**：P46 确认历史详情中真实来源“动作库›半台直线球”；日志 t=13.24 s 点来源，t=14.70 s play 判存在且 hittable，t=14.93 s 记录 Tap drillPlayButton。原 MP4 `F0FBEDE4-3260-4C96-A7ED-49F07E6F4B23.mp4` 的主控抽帧14秒是详情加载、16秒为**加入训练 sheet**，25秒仍为此 sheet，背后3D已渲染且第1/5杆。90份等待期间 AX 全部同时包含“加入训练”和 drillScene.step 的“等待回放”（首1796806086.335、末1796806175.261）；最后在冻结测试行813等“播放结束”超时，107.275秒方法结束。

由此可确认：存在/hittable 的播放查询后，实际前景进入加入训练，等待期间未确认播放开始。**不能把90秒超时称为引擎耗时，更不能单凭这些证据断言唯一原因**（点位遮挡、布局/命中时序等仍须具体几何复验）。最小复验保留横屏，确认真实播放控件完全在固定底栏上方，点后证明未开加入训练且实际播放开始，再保留播放结束/返回原后置断言。主控已承担修订。

冻结的 V52 文件 SHA 为 `a2d68a47725b2700675f60419d4a61921349c3bfe3050205656c431b8f1d2a9c`，V54 为 `8c5b5a0a4eaf3620e5785c3f50d146fd1f4419c9070f9625786fccfc7b6c5046`。当前主树已经有后续测试修改，本报告用本轮原日志/AX定位失败，不把当前源码新行号冒充执行行号。

## 规范影响项与下一步

| 规范项 | 适用处理 | 此轮证据/边界 |
|---|---|---|
| TP01/25/26，来源、试打步骤、历史保留 | 继承既有业务 | P01–14/P44–46；V79播放与D1后续导航仍未验 |
| TP02/03/05/08/09，桌面/安全区/球槽/控件/文字 | 继承 | 对原图实际尺寸核可见布局；含上述旧构图现象；无缩窗回程、最大字号/VoiceOver覆盖 |
| TP10/13/15/16/17/23，方向输入、禁用、预测、机位/临时俯视/特写 | 继承 | 三态JSON与五张可见HUD有效；P38缺口、完整手势连续性、Phone偏移不放行 |
| TP19/20/21/27，菜单/设置/浮层/偏好 | 继承 | P01/P04–06/P13–24；P19预览未同步、P23空白须保留 |
| TP29/30，资源/生命周期 | 继承 | 原图材质与三态支持字段；静态图不能验证完整资源释放、背景/休眠 |
| TP35/36，证据与恢复 | 继承 | 逐图索引绑定原图，保留失败，候选待审；本次无产品规范变更需回填 |

其余不是本轮局部回归的已验项目，也不因为未测而标不适用。候选归档后按“真实页面/状态/主题/姿态/fixture”配对：先排除 P16/P24 文件名误导；P19/P23/P38 状态不齐则维持未决并补就绪/同步证据；D1/V79 新旧测试协议差异单列。当前只建立原版基线，**不签发任何全批视觉通过、画质等价或性能收益结论**。

