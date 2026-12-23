# 五张页面卡的静态证据复核

基线 ae24019eecf6b5304a76。五卡各有一条「索引」和一条「原件」。逐项核对正文、构造位置、条件、原表行、历史线索及直接依赖。共八条关系，保留 unclassified，不推定为直接调用。五卡和所列依赖原件及补证共 31 个文件的 SHA-256 与基线一致，行号均有效。以下文件名指向原代 sources 与 assessments 所列路径。结论限静态登记，未运行候选包或核验旧截图内容。

## view.ShotSimulationView　保留已核

- route-coverage.csv 第 60 行前缀 production 后明确写退役独立入口。MainTabView.swift 第 318–321 行的两条路由均构造 PositionPlayComposerView，采用 p01Replayable。旧声明仍在，RootView.swift 第 261–266 行为 DEBUG 夹具，ShotSimulationView.swift 第 19–20 行为两处预览。三处均无独立生产入口证据。11 个状态、测试名与 baseline-screenshots.sha256 第 45 行只作历史定位。
- 依赖 view.PositionPlayComposerView 补证级别为登记事实。覆盖表第 61 行仍标真机待验。BallExtractionView.swift 第 78–80 行传入确认球形，DrillDetailView.swift 第 206–209 行经权限门传动作与试打球形。两个来源不改变旧路由退役结论。

## view.HistoryCalendarView　保留已核

- AppRouter.swift 第 15–32 行第四项为 history，CueLanguage.swift 第 5820 行简中为「记录」。MainTabView.swift 第 60–70、385–391 行核实 historyPath 与 detail 注册。第二处构造虽无编译条件，实际在 HistoryCalendarView.swift 第 467–492 行的 HistoryCalendarPreview 中，使用内存容器。两处构造只对应一个生产根入口。
- 依赖 view.TrainingDetailView 补证为登记事实。日历第 137–149 行传会话 ID 与 ownerKey，训练首页第 340 行和 TrainingNotesView.swift 第 279 行同样传入两者。view.HistoryCognitiveDetailView 延用已核静态入口，日历第 154–157 行为独立的认知弹层。覆盖表第 18、20 行、旧图清单第 55 行和 B01-P.md 第 17 行支持历史定位。不能据此推出所有摘要行可点。

## view.CueStyleSettingsView　保留已核

- SettingsView.swift 第 54–63、238–258、263–266 行核实通用装备区的 settings.cueStyle.open 经 NavigationLink 构造该页。另有两处预览在 CueStyleSettingsView.swift 第 64–65 行。第 33 行点击写入偏好。覆盖表无独立同名行，B01-P.md 第 37 行有旧 P35-02。正文明确将候选选择及返回效果留待实测。
- 依赖 asset.cues 补证为静态实现。CueStyleModel.swift 第 25–28 行按 CueUV 身份失效几何缓存，第 139–140 行从 CueStyles 读取 PNG。静态资源加载规则不能证明每款在安装包中正常显示。

## view.RoomStyleSelectionView　保留冲突

- route-coverage.csv 第 81 行写 debug-only。SettingsView.swift 第 54–63 行把 equipmentSection 放在模拟器调试条件之外，第 242–243、263–266 行直接经 settings.roomStyle 生成导航入口。RoomStyleSelectionView.swift 第 20、31–32 行为灯光和房间偏好，第 66–67 行另有两处预览。原表五态和 B01-P.md 第 33 行旧编号不解决冲突。
- 依赖 asset.room 补证为静态实现。BakedTrainingRoom.swift 第 141–148 行区分显示 shell 与反射 perimeter，TrainingRoom/README.md 第 3–15 行区分灯光贴图与原始反射资源。资源证据不能裁定生产入口范围。仍由 R01、R03 复核正式候选后维护覆盖表。

## view.SettingsView　保留已核，关联球房冲突单列

- ProfileView.swift 第 112–119 行及 TrainingHelpView.swift 第 42 行合计四处普通构造。SettingsView.swift 第 22、53–70 行区分默认通用、数据和账号，账号区还检查登录。另有 RootView.swift 第 317 行夹具、设置第 776、787、801 行预览。覆盖表第 30 行有 21 个状态，旧图清单第 61 行、B01-P.md 第 32、55–57 行为历史定位。
- 依赖 asset.renderFPS 保留已核静态规则。SettingsView.swift 第 210–219 行列出全部档位并传禁用集合，UserPreferences.swift 第 81–87、209–217 行让旧 120 读取为 60 并拒绝写入禁用值，BTTogglePillGroup.swift 第 50、72 行落实禁用。未推断实际帧率。
- 第 238–257 行五个装备链接包含 view.CueStyleSettingsView 与 view.RoomStyleSelectionView。前者可核静态入口，后者与覆盖表冲突。设置卡仅陈述源码链接，不能据此把球房页改为已核。
