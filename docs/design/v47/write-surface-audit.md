# v47 W0 测试写盘盘点

## R01 测试附件与视频临时文件

- 保留 `CuePhysTests/BTShotHUDBarRenderTests.swift`。PNG 已从 `build/hud-bar-render` 改为 XCTest 附件。DEBUG 视频测试调用 `SequenceVideoExporter.exportVideo`，在测试进程的 `FileManager.default.temporaryDirectory` 写入带 UUID 短后缀的 mp4。导出返回后读取并附加视频，defer 尝试删除该文件。导出异常、进程中断或删除失败可能残留文件，短后缀也不能保证绝无重名。仅核对并回收本轮所属临时文件，不按目录批删。
- 移出直接写盘清单的仅为 `CuePhysTests/V29W6HistoryStatisticsKindTests.swift`。各语言有数据和空态改为 `statistics-card-状态-语言` PNG 附件。独立的 `CuePhysUITests/V29W6HistoryKindUITests.swift` 仍写 `build/w6-screenshots`，同名重跑可能覆盖且写失败可能静默，保留登记及历史证据。
- 两个单测使用 keepAlways 附件，占用本轮 xcresult 空间。由执行方隔离结果包，核实附件后按任务生命周期归档与清理。不得以附件替代原目录成功写入证明，不改设计截图、应用资源或用户存档。

2026-11-17 提交检查补登 `ModelAssetTrialTests.swift`。测试在沙盒 temporaryDirectory 下创建 UUID.bundle，写 Info.plist 和一字节模型占位以验证缺失生产模型行为；defer 删除本轮目录，删除失败令测试失败。异常退出可能留下该临时目录，不写生产资源和用户数据。

2026-11-11 游客训练同步隔离测试（`TrainingSyncPrivacyIntegrationTests.swift`）使用每次生成的 UUID 命名临时球形目录和独立 UserDefaults 域，SwiftData 使用内存容器。用例退出时清除该域并尝试移除该目录；进程异常退出或移除失败时，临时文件可能残留在测试沙盒。测试读取显式指定的 fixture，仅向本机回环测试服务发送请求。

2026-10-14 特写手势回归：登记 `ATeachingStandardsUITests.swift`，新增 `FileHandle.standardOutput.write` 只向测试进程标准输出发送 `CLOSEUP_HOLD` 时序标记，不直接写文件或素材。XCTest截图仍为附件；B10/run-review.py消费日志标记，在独立设备真实持触期间用simctl截图至本轮B10叶子，叶子mkdir拒绝复用；截图/日志/xcresult均保留，无自动删除，不写正式资源或存档。清理由本任务负责。

2026-10-06 每日面板补充：`DailyAdaptivePanelUITests.swift`只消费调用方显式注入的本批 `DAILY_ADAPTIVITY_DIR`/`TEST_RUNNER_DAILY_ADAPTIVITY_DIR`，缺省失败。方法独立目录，入口截图加入launch序号/fixture避免同方法多次启动覆盖；原PNG、完整AX、状态/目标测量JSON、manifest及xcresult附件为测试证据。调用器新叶子exist_ok=false，失败不覆盖；字号由专用模拟器实际设定并读回，结束恢复large。测试只对该专用设备resetState/fixture与本地偏好做操作，不写内容资源/设计golden/用户真机；不自动删除证据。历史失效采集按原目录保留，不能将旧入口同名覆盖计为多个独立画面。


### 2026-10-06 每日清台适配取证

登记 `DailyAdaptivityAuditUITests.swift`、`DailyLayoutLifecycleUITests.swift`：必须显式注入 `DAILY_ADAPTIVITY_DIR`（或 `TEST_RUNNER_DAILY_ADAPTIVITY_DIR`），缺失时测试失败，不再回落到旧报告目录。写本轮 PNG、AX、JSON 和 xcresult 附件；生命周期类按方法分子目录。调用脚本按批次/设备/状态创建新叶子，拒绝复用叶子并保留失败。仅专用模拟器使用 resetState/fixture；不写 Bundle、训练内容或设计基线，不自动删除证据。相同目录重复执行仍可能覆盖同名图，因此由调用方负责隔离及后续清理。

### 2026-10-01 袋口延后确认取证

登记 `PocketMarkerHighlightTests.swift`：实际SCNRenderer时序测试默认向当前源码所在仓库 `output/pocket-selection-20261001/rendered` 写16张PNG，文件名按普通/移动、2D/3D、时序阶段分开；复跑覆盖同任务图片，本轮iOS26结果先保存为rendered-26，最终iOS17结果保存在rendered。写盘失败抛出，不主动清理，不写Bundle、用户存档、内容或设计截图基线。清理由任务方负责。已登记 `PocketLeatherFlowUITests.swift` 仅显式 `POCKET_UI_EVIDENCE` / `TEST_RUNNER_POCKET_UI_EVIDENCE` 时写本轮PNG及AX文本，否则仅XCTest附件；不同设备/轮次使用独立目录，固定名称会覆盖同目录证据。原生测试使用专用模拟器resetState/夹具，不对用户真机执行。

2026-10-01 金属音色替换：同一已登记的 `ShotAudioTests.swift` 现验证 Bundle 中两种单次金属齿声，试听解码证据改写至 `build/control-metal-20261001/ui_aim_metal.caf` 和 `ui_power_metal.caf`；旧试听及截图保留，不写产品资产。正式WAV由授权试听提取，位于现有Audio资源目录，来源/哈希登记CREDITS.md及build中的assets.json。

2026-10-01 两尺刻度声：登记 `ShotAudioTests.swift`，音频样本结构测试写 `build/control-audio-20261001/control-tick.caf`，只作本地试听证据。`AdaptiveShotControlsUITests.swift` 已登记，新增方法写同目录 `ui/` 中启用/静音的2D/3D截图；不写产品资源或历史截图基线、不主动清理旧证据，同名复跑会覆盖当前轮文件，失败抛出。

2026-10-01 直接路线优先：沿用已登记的 `PositionPlayFreeAimTests.swift`，只有显式 `DIRECT_REVIEW_OUTPUT`／`TEST_RUNNER_DIRECT_REVIEW_OUTPUT` 时才写 `routes.json`；本轮为 `build/daily-direct-recommendation-20261001`，输出截图近似球形的原候选和新推荐实际轨迹。默认回归不写此文件；不删除旧证据、不修改存档或资源，写入失败抛出。同任务复跑会覆盖JSON，任务方负责留存历史。

2026-10-01 选袋诊断：补登记 `PositionPlayFreeAimTests.swift`。此前用户要求球形对照的 `test_exportPocketSelectionReview` 写入 `output/pocket-selection-review-20261001` 的JSON，仅为诊断证据；同目录复跑会覆盖JSON，不写产品资源、存档或设计基线，不主动删除旧图。本轮近库回归默认仅做断言；显式 `TEST_RUNNER_RAIL_REVIEW_OUTPUT`（兼容去前缀的 `RAIL_REVIEW_OUTPUT`）才写四角真实轨迹 `physical-paths.json`，本轮目录 `build/daily-rail-rejection-20261001`。写入失败抛出；调用方负责指定独立证据目录并保留旧日志。图由独立绘图脚本生成，不替换截图基线。

2026-09-27 真机采集预检：`Daily3DDeviceProfilingUITests` 仅在显式 `TEST_RUNNER_DAILY3D_DEVICE_PROFILE=1` 且为真机时执行；向标准输出写协调标记，截图交给 `XCTAttachment` 保存到本轮 xcresult，不接受任意输出路径，不主动清理旧证据。沿用正式每日清台数据容器，不使用resetState、fixture、重开或击球；正常入口可能恢复/创建今日草稿并自动开球，离页/失活按产品逻辑保存用时和工具记录。只接受正常开球完成确认，其他业务决策截图后停止；仅瞄准与相机变更，前后上手数/剩余球数/犯规数须相同。日志仅用于协调，不能代替trace时间戳或性能验收。

2026-09-27 每日清台3D：`Daily3DClothPerformanceTests` 仅在诊断目录存在 `run` 哨兵时写PNG与逐通道比较JSON；模拟器为 `build/daily-3d-20260927/cloth-visuals`，手机为测试沙盒 caches 下 `daily-3d-cloth-visuals`。无哨兵跳过，不创建或改写用户存档、Bundle、内容真源或设计基线。写失败抛出。同目录复跑会覆盖本任务图片；复跑前由本任务保留旧证据。相机等价测试不写盘。

2026-09-13 球贴纸：`BallStickerTests` / `BallStickerUITests` 只写 `output/ball-stickers-20260913/app-renders` 与 `ui`，所有写盘错误抛出。UV 相机校验帧为测试 Bundle 中的 `BallStickerUVFrames.json`，不依赖旧 output。SettingsView → BallStickerSettingsView 为正常生产导航，六款选择与本地重启保留由 BallStickerUITests 覆盖；深链取证外观使用已有显式 Light 参数，不将默认强制 Dark 的图冒充 Light。

机器清单见 `write-surface-files.txt`，由 `verify_v47_ui_baseline.py` 对 `CuePhysTests/` 与 `CuePhysUITests/` 中的 `.write(`、`FileManager.default.createDirectory`、`pngRepresentation` 和 `SequenceVideoExporter.exportVideo(` 调用形态（允许间隔空白及换行）扫描生成并做差集门禁。2026-10-16实扫登记181个文件；新增写盘测试未登记时 `verify-gate` 失败。

### 2026-10-16 当前文案审核与迁移测试写盘面复核

`V49W1CopyEvidenceUITests.testCurrentCopyReviewManifest` 读取 `output/drill-copy-full-20261016/native` 内显式清单，只将PNG、逐球形原子更新的visited.json及显式AX诊断输出写到该目录的独立运行子目录。输入名/输出子目录来自COPY_REVIEW_INPUT、COPY_REVIEW_DEVICE（或TEST_RUNNER前缀）；任务调用者逐轮使用新名称，保留失败轮及原始日志。测试通过内存账号/训练夹具只读访问详情和精讲，不保存训练、写图片真源或序列。历史W1用例仍输出build/v49-screenshots，当前入口不执行它们；setUp仅确保其目录存在。写盘错误抛出令测试失败。模拟器安装前的旧App与数据已另行备份并逐文件核验，不能用新截图代替旧现场保留。

`SceneTrainingRulesTests.swift` 内 `SceneTrainingPersistenceTests.testV5DiskStoreMigratesWithoutInventingLegacyAssistance` 在系统temporaryDirectory/UUID内创建migration.store及SwiftData伴生文件，验证V5到当前迁移；不会打开用户正式数据库或内容资源。defer尝试删除该临时目录，但当前实现使用try?，因此失败时可能残留，不能宣称清理一定成功；残留由系统临时目录策略处理。另两生命周期测试使用独立UUID命名的UserDefaults suite并在defer移除。此处仅登记已读代码的真实边界，不修改测试逻辑，也不把写盘登记当作测试通过。路由签名检查独立验收，不由此放宽。

2026-09-14 补登记已有 `RoomReflectionProbeTests`：仅显式 `V62_SHOT_DIR` 指定且非 `device` 时写 PNG；默认不写盘，写入失败抛出；任务方须给独立 `output/` 或 `build/` 证据目录，留存由该任务负责，不得指向 Bundle/content/docs 基线。此次仅补清单和审计，未改反射测试。

## 分类与处置

| 类型 | 默认执行集 | 允许目录 | 清理 / 污染要求 |
|---|---|---|---|
| 普通单元测试临时文件 | `QiuJi` scheme 的 `CuePhysTests` | `FileManager.default.temporaryDirectory`、测试专属临时目录 | 测试自行删除或由系统回收；不得写仓库真源 |
| 诊断 / evidence renderer | 多数在 `CuePhysTests` 默认执行集 | `build/<task>-*` | 允许覆盖同任务 build 产物；不得写 `CuePhys/Resources` 或 docs 基线 |
| bake / export runner | scheme 内但应由内部 gate 或 `-only-testing` 控制 | 明确的 `build/`；显式发布命令才可写 `CuePhys/Resources` / `content` | 默认全量测试必须证明 runner gate 未开启时不写真源 |
| UI 截图 | `CuePhysUITests`；普通 `QiuJi` scheme 会包含 | `build/<task>-screenshots`、`tmp/` | PNG 写入失败必须让测试失败；不得默认写 `docs/ui-polish` |
| 旧 worktree 绝对路径 | 仍存在于历史测试 | 对应旧 worktree `build/` | 属已知技术债；若路径不存在应写当前仓 `build/` 或显式失败，禁止回退到 docs/Resources |
| 内容录制特例 | `B1_ManualFormationUITests` 等 | `content/position_play/sequences` | 只允许显式 `-only-testing` 的录制流程；不得进入普通 smoke / W15a 默认巡游 |

## 已确认的默认执行关系

- `QiuJi.xcscheme` 的 TestAction 同时包含 `CuePhysTests` 与 `CuePhysUITests`，没有 `.xctestplan`。
- `CuePhysUITour.xcscheme` 只包含 `CuePhysUITests`，用于长巡游；必须配合 `-only-testing`，否则会运行整个 UI target。
- `make test` 当前末尾带 `|| true`，不能作为诚实的全量测试结论；v47 基线和收官一律用直接 `xcodebuild` 并检查退出码。
- `ScreenshotTourUITests` 已改为默认写 `build/v47-screenshots/{light|dark}`，建目录和 PNG 写入不再使用 `try?`；完整设计师巡游按 66 张预期 manifest 做缺图断言。
- v49 的 21 个文案取证测试统一写入仓库忽略目录 `build/v49-screenshots/`；写入失败会触发 `XCTFail`，不会回写 Drill、精讲图或设计基线真源。
- v52 的首页/设置与每日页截图测试通过 `TEST_RUNNER_V52_SHOT_DIR` / `V52_SHOT_DIR` 注入每次运行的 `build/v52-qa/<runtime>/<device>/<appearance>/<size>/` 隔离目录；未提供环境变量时仍只写忽略的 `build/v52-*`，写入失败会让测试失败。
- v53 的 `V53ProfilePreferencesTests` 只在 `FileManager.default.temporaryDirectory` 下创建 UUID 隔离的头像 JPEG 缓存目录，并由每条测试的 `defer` 删除；不写仓库资源、用户真实头像或长期证据目录。
- v54 的迁移测试只在 `FileManager.default.temporaryDirectory` 下创建 UUID 隔离 store 并清理；`V54ScheduleUITests` 只写调用方注入的 `build/ui-reviews/v54/<device>-<appearance>/`，不覆盖设计基线或 Bundle 资源，写入失败直接使测试失败。

## W15a 复核

1. 重跑机器差集，确认写盘文件数与本清单一致。
2. 对所有默认执行的 runner 检查 gate，实际测试前后用 `git status --short` 确认未改 `CuePhys/Resources`、`content/`、`docs/ui-polish/`。
3. 所有 v47 截图只出现在 `build/v47-*` 或 `tmp/`；Stitch 选中截图只进入 `docs/design/v47/stitch/selected/`，且不冒充 App 截图。

## v57 持久恢复测试追加审计（2026-09-05）

`V54ScheduleDomainTests.test_v57_projectionReopensDiskStoreAfterTemplateDeletion` 仅写 `FileManager.default.temporaryDirectory/v57-projection-<UUID>/test.store` 及同目录 SQLite 伴随文件。独立目录通过 defer 删除，删除失败 XCTFail；不接用户真实 store，不写 Bundle 或内容真源。该写盘用于关闭容器后重新打开、证明已删模版的冻结课块恢复，W1 已运行通过。

## v57 W4 计次与渲染测试审计（2026-09-05）

DrillListViewModelTests.swift 新增 V57PracticeCountTests，仅在 temporaryDirectory/v57-count-UUID/test.store 创建隔离磁盘库，关闭重开用于恢复验证；defer清理目录，失败XCTFail。渲染测试用XCTAttachment，不写Bundle或内容资产。DEBUG V57PracticeCountFixtureHost 仅显式-v57.practiceCountFixture可达，持有State内存容器并真实保存/删除条目，不接用户磁盘库。既有V24渲染输出仍位于build/v24-w1-evidence，未扩大真源写入。

## 2026-09-07 提交前增量审计

引导从启动登录流程改为“我的 → 认识球迹”可选 sheet；订阅页新增游客登录 sheet 并保留套餐选择。训练新增整场心得草稿 sheet，今日安排与计划动作通过 TrainingRoute.drillDetail 在同栈打开详情；收藏页仅布局修饰变化。RootView 的预览与测试分支均在 DEBUG 内。已同步 route-coverage.csv 与路由签名，未替换历史截图哈希或声称重跑截图矩阵。

写盘文件集合与现有清单一致；OnboardingProUITests 使用 XCTest 附件保存截图及本地 StoreKitTest 会话，未增加直接写仓库文件路径。本次门禁与构建日志位于被忽略的 build/commit-push-20260907/。

- 2026-09-09：TrainingAtmosphereUITests 仅向 DAYPART_SHOTS 显式注入的 output/daypart-implementation-20260909/<device>-<appearance>/ 写截图；无参数只附 xcresult，不写资源或设计基线；使用内存训练数据，写失败使测试失败。

## 2026-09-10 训练首页辅助功能可达性审计

TrainingHome 更多菜单可达 TrainingNotesView、ManualTrainingView sheet、TrainingReminderView、TrainingHelpView；TrainingGoalView 复用提醒页。心得详情/编辑从当前 owner 的会话选择进入，帮助中的计划/补记/心得/提醒/设置/关于为实际 NavigationLink。ManualTrainingView 从记录详情可编辑补记。通知 delegate 只切训练 Tab/path，保留训练 VM。新增路由已登记，不修改历史截图哈希。

TrainingUtilitiesTests 使用临时内存 ModelContainer；TrainingUtilitiesUITests 使用 -v50.inMemoryStore 与 XCTest 附件，不写训练资源或设计截图基线。后端测试仅构造 Mongoose 对象，不连接服务器。验证结果见 tasks/training-utilities/README.md。


## 2026-09-10 六袋皮革测试写盘审计

PocketLeatherIntegrationTests 默认仅写仓库output/pocket-leather/W1/render与W4/neutral下PNG，可用POCKET_EVIDENCE指定临时渲染目录；序列只读content中的现有c060/c042 JSON。PocketLeatherUITests默认写output/pocket-leather/ui的PNG/AX；PocketLeatherFlowUITests默认写output/pocket-leather/W4/standard，可用POCKET_UI_EVIDENCE指定矩阵目录。截图另附xcresult，前景/table.scene断言失败不能认作页面通过。使用内存账号/训练fixture；批量制作只进入空球形编排，禁止点保存/导出。证据有意保留，不自动删除，按批次归档，写失败使测试失败。无Bundle、历史媒体或正式球形写入。

此次门禁同时检出已有AimPointTheoryScanTests（其他任务未登记）：已检查全部写入调用，仅写output/aim-point-theory/W0中的扫描/探针JSON和comparison PNG，无正式数据改写；本轮只登记真实写盘面，不执行其物理扫描，不宣称验收其结果。

## 2026-09-10 心得日记页可达性审计

TrainingNotesView 由首页更多进入，按日期 navigationDestination 打开 TrainingNoteCollectionDetail；编辑在同页切换草稿态，不再叠第二层 sheet。每次训练记录 NavigationLink 保留。当天批量保存使用独立 ModelContext 事务，并按变化会话加入同步队列。新增 fixture 仅 DEBUG 模拟器且同时显式 -journal.fixture / -v50.inMemoryStore 时写内存库，零磁盘用户记录写入；截图只存 xcresult 附件。只更新本页面已审计路由签名，旧图基线不变。

本次复核发现其他并行任务的 PocketRefactorDiagTests 新增写盘，已只读审计并登记：两个诊断均要求对应 output 子目录存在 RUN 哨兵；写入 output/middle-pocket-alignment-20260910/compare/comparison.json 与 output/middle-pocket-visual-20260910 的 PNG/frames.json，不删除文件、不写 Bundle 或历史基线。本轮未执行其物理诊断，不把它计为日记功能验收。

## 2026-09-11 v62 渲染实验写盘审计

RenderQualityV62Tests 与 RenderQualityV62UITests 仅输出渲染 PNG/诊断 JSON 和 xcresult 附件。模拟器默认 output/render-quality-v62，可通过 runner 的 V62_SHOT_DIR 隔离每次运行；手机默认测试沙盒临时目录，截图附 xcresult。标准、iOS17及后续复跑使用独立叶子，不删除失败证据；写失败令测试失败。显式 -v62.fixture 固定题目/球号/球姿，仅 DEBUG 或专用 RENDER_QUALITY_VALIDATION 构建生效；UI 测试使用既有内存账号夹具。不写 Bundle、训练数据、USDZ、已有截图基线。新 HDR 是独立原创参数化资产，非截图烘焙。

## v63 W03 辅助线几何与性能证据

- `CuePhysTests/TrajectoryRendererTests.swift` 中 `TableAssistSurfaceV63Tests.testLoadedClothFootprintAndRenderEvidence` 写入当前仓库 `output/3d-v63/W03/footprint-r1/{measurement.json,before.png,projected.png}`，为固定几何夹具复跑覆盖目录。构建结果、其他附件和失败日志存入每轮独立的xcresult；不默认删除证据。
- 同文件的CPU成本报告采用XCTAttachment JSON，随每轮xcresult隔离；训练截图附件同样由结果包保留。源码路径用`#filePath`计算，写盘失败向外抛错使测试失败。
- 不写训练内容、资源、物理真源或截图设计基线。默认CuePhysTests执行集可能运行该类；本批使用显式only-testing，重跑前应先保存需要对比的footprint固定目录。

## 2026-09-13 球桌风格收尾时的并行球杆测试登记

只读核对 CueStyleTests / CueStyleUITests：分别写 output/cue-stickers/app-renders 与 output/cue-stickers/ui 的固定名称 PNG；UI另附xcresult。复跑可能覆盖固定PNG，需事前保留对比证据；无自动删除，写失败抛错。不写Bundle、正式训练数据或设计基线。UI使用内存账号夹具并保存本地外观偏好，应使用独立模拟器。本次只登记真实写盘面，球杆功能验收由对应任务负责。球桌测试自身仅使用xcresult附件。


## v63 真机测试路径适配（2026-09-15）

S1_FreePlayLayoutUITests、S2_ShotPagesLayoutUITests、DrillSceneThreeBeatUITests 的手机 PNG 改写测试沙盒临时目录，模拟器原路径保留，xcresult keepAlways 附件用于取证。TrajectoryRendererTests 两条 W17 用例改读 Bundle formation；导出影片仅手机临时目录与 MPEG4 附件，近景截图手机只写附件，模拟器原路径保留。均未写训练内容或截图设计基线；写盘错误仍令测试失败。

## 2026-09-15 角度教学视频导出

`X1_CameraAndAngleArcTests.swift` 内的 `AngleAimingVideoCaptureTests` 仅在显式 `TEST_RUNNER_ANGLE_CAPTURE_DIR` / `ANGLE_CAPTURE_DIR` 下运行，无变量时 XCTSkip 且不写盘。专用模拟器内生成4K PNG、MP4及几何/投影JSON，允许目录为任务独立 `output/angle-aiming-video-20260915/`（或显式指定的同类build目录），不写Resources、内容或设计基线；文件写入失败抛出。重复运行只覆盖本任务同名产物；证据保留供用户查看，由任务方按需清理。

## 2026-09-16 八球分离角片头

`SeparationAngleAtlasTests.swift` 新增显式开启的 `SeparationEightBallVideoCaptureTests`。无 `EIGHT_BALL_VIDEO_DIR` / `TEST_RUNNER_EIGHT_BALL_VIDEO_DIR` 时 XCTSkip；脚本只指定独立 `output/separation-eightball-20260916/r3`（r1/r2历史目录保留），写 PNG、MP4、JSON。相同输出目录重跑会覆盖本任务产物，历史版留在父目录；不写 Bundle、训练内容、用户存储或截图基线，不删除目录。写盘错误抛出，由本任务保留证据并负责后续清理。独立模拟器与构建目录防止干扰正文采集。


## 2026-09-20 六球两杆搜索写盘审计

`SixPocketTwoShotTests` 的搜索方法仅在 TWO_SHOT_DIR 显式启用时写 JSON；无变量时 XCTSkip。runner 要求独立输出目录且拒绝已有 build.log，保留源码/hash、每起点覆盖结果、实际见证解和第二杆状态库。默认位于本任务 output/two-shot-six-20260920 下，不写 Bundle、球形资源、用户存储或设计基线；失败与成功证据均保留，由任务方按需清理。输入 JSON 只读，写失败向外抛出。状态交接单测不写盘；采用独立模拟器。

## 2026-09-21 提交检查补齐视频与六袋研究登记

- `AdvancedSnakeVideoCaptureTests`：`SNAKE_CAPTURE_DIR`，写预检/标定/序列/机位/时间线 JSON、PNG 与导出视频。
- `SixPocketSearchTests`：`SIX_SEARCH_DIR`，写搜索进度、候选、诊断 JSON、PNG 与预览视频。
- `SixPocketV4ProbeTests`、`SixPocketV4RefineTests`、`SixPocketV4Round2ProbeTests`：`SIX_V4_DIR`，写探针、精修、统计 JSON/TXT；按实验子目录组织。
- `SixPocketV5VideoTests`：`SIX_V5_VIDEO_DIR`，写生产回放校验、帧 PNG、视频与清单 JSON。

六者均兼容 `TEST_RUNNER_` 环境变量前缀，写盘入口无显式目录即 XCTSkip。调用方必须使用独立 `output/` 或 `build/` 实验目录；代码接收任意显式路径，未强制限制根目录，因此不得指向 Resources、用户数据或设计基线。固定文件名复跑可能覆盖旧证据，运行前选择新目录或保留旧版本；不自动清理实验目录，由任务方按需清理。写入错误向外抛出，输入解与资源只读；使用独立模拟器运行，避免视频导出和其他测试抢占。此次只补真实写盘审计与清单，不代表重跑或重新验收这些研究。

## 2026-09-24 v64 球桌材质诊断写盘审计

`TableMaterialAuditTests` 仅在 `V64_MATERIAL_AUDIT=1` 或 `TEST_RUNNER_V64_MATERIAL_AUDIT=1` 时执行；默认 XCTSkip，不建目录、不写盘。输出在当前仓库 `output/table-materials-v64/<stage>/<leaf>/`，stage/leaf 支持 XCTest 去除 TEST_RUNNER_ 前缀后的环境变量，leaf 默认 UUID，目录已存在就失败。固定机位的完整 SceneKit 场景不等于页面截图；W0 模式读归档贴图做通道消融，W1–W4 baseline-only 模式捕获主题、角色与移动机位，恢复逐通道差不超过1/255（量化边缘），旧W0消融仍要求相同PNG。导出分支测试只向xcresult附图。资源只读，不写Bundle、USDZ、训练内容或历史设计基线；不能代替真机性能验收。

### V014 感觉瞄准视频专用导出（2026-09-24）

`FeelAimingVideoCaptureTests.swift` 仅在显式设置 `FEEL_AIM_DIR`（兼容 `TEST_RUNNER_` 前缀）时创建指定目录，输出 PNG、几何/投影 JSON 与 MP4；普通测试在创建场景前跳过。不回写 Bundle、Drill 或既有视频，使用独立模拟器和独立构建目录。

### 每日清台完整物理球局（2026-09-24）

DailyClearanceRulesTests.swift中的DailyClearancePhysicalGameTests默认只计算并断言，不写盘。显式DAILY_PHYSICAL_GAME_DIR（兼容TEST_RUNNER_前缀）时输出两个玩法的steps.json；推荐build/daily-clearance-interaction-v2/physical-games独立目录，不写Bundle、用户存档或设计基线。固定文件名可能覆盖同目录旧证据，调用方须选择新子目录，产物按需人工清理；写入失败抛出测试失败。

### 2D/3D 角度训练试适配（2026-09-26）

`S5_TrainingPagesLayoutUITests` 的角度试适配用例默认仅附 XCTest 截图；显式 `ANGLE_SHOTS`（兼容 `TEST_RUNNER_`）时写 `2D/3D-状态.png`。调用方使用独立 `output/angle-training-trial-20260926/<轮次设备>/`，不指向 Bundle、用户数据或历史设计基线。固定名称会覆盖同目录旧证据，复跑须换目录；写盘失败抛出，由任务方按需清理。内存数据容器、确定性题目与专用模拟器隔离训练记录。

### 2026-09-27 球杆淡出回归补充

`CueStyleTests.swift` 中的 `CueFadeRenderingTests` 写 `build/cue-fade-20260927/final-<systemVersion>/` 的前后 PNG 和 comparison.json；固定文件名复跑覆盖，失败证据须先保存，无自动清理，不写 Bundle 或内容资源。本轮失败对照保存在同证据根 first-visual-failure/。新增 2D 页面用例沿用 V52_SHOT_DIR / TEST_RUNNER_V52_SHOT_DIR 输出目录与 xcresult 附件约定。

### V019 球杆打点预览导出（2026-09-28）

`CueSpinPreviewCaptureTests.swift` 仅在显式设置 `CUE_SPIN_DIR` / `TEST_RUNNER_CUE_SPIN_DIR` 时创建调用方指定目录，无变量时 XCTSkip。调用方须使用本任务独立的 output 或 build 子目录；输出 PNG、JSON、版本文本，开启 CUE_SPIN_VIDEO 时另写 MP4。固定名称复跑会覆盖同目录产物，需保留的证据先另存或使用新目录；无自动清理，由任务方按需清理。脚本要求显式设备与输出目录，构建默认隔离在输出目录下。不写 Bundle、训练数据或设计基线，写盘失败抛出。

2026-09-28 DR-336：`AdaptiveShotControlsUITests` 使用每日清台模拟器夹具，写 `build/adaptive-controls-20260928/after` PNG 和 xcresult 截图附件；按维度/滑速/屏宽分文件。不会写 Bundle、内容真源或设计基线；同名复跑覆盖本任务图片，旧证据由任务方先保存，不主动清理目录。写盘错误抛出。launchClean/resetState会重置测试模拟器的每日状态，不用于用户真机验收。


2026-09-28 全局相机预览：Daily3DCameraPerformanceTests.swift内GlobalCameraPreviewTests仅在显式GLOBAL_CAMERA_DIR/TEST_RUNNER_GLOBAL_CAMERA_DIR存在时写本次PNG和parameters.json，写入错误抛出，普通测试跳过出图。选定C档回归本身不写盘。V52相机图标UI用例沿用既有V52_SHOT_DIR目录与隔离selection夹具，截图由既有snap写入；不操作真实用户存档。

DR-336 r2（2026-09-28）：AdaptiveShotControlsUITests截图目录改为`build/adaptive-controls-r2-20260928/after`，按维度/速度/屏宽分文件；原轮证据保留。新增瞄准慢滑/快滑精度状态与力度不被瞄准修改断言，仍仅重置测试模拟器夹具。

2026-09-29 三视角隔离：`HumanCameraIsolationTests.testCaptureHumanBaselineMatrix` 写入 `build/camera-isolation-20260929/w3/frames` 的12张PNG及参数JSON，仅使用内存场景；写入失败抛出，不清理目录，不接触Bundle、存档或设计基线。同名重跑覆盖本任务产物，最终以通过运行的日志与清单为准；历史失败日志独立保留。

2026-09-29 同文件离线隔离测试额外写 `build/camera-isolation-20260929/export-isolation` 的9张PNG（前/无操作重复/交互后），只读固定drill_c001第一杆；DEBUG诊断读取实际导出矩阵/FOV/隔离开关，不写相机；不修改旧视频或内容资产。

2026-09-29 相机回退：HumanCameraIsolationTests 随隔离方案撤出测试 target，源文件和产物留档于 build/camera-rollback-20260929/；从当前写盘清单移除该入口。GlobalCameraPreviewTests 保留 C 档基线，V52 原生交互回归使用已有 V52_SHOT_DIR 契约。

## 2026-09-30 音效本地试听取证

`ShotAudioPreviewUITests` 仅在仓库本地试听 manifest 存在时运行，向忽略目录 `output/shot-audio-preview-20260930/` 写两张 PNG；写失败抛出，复跑覆盖同任务截图，清理由本任务负责，不回写真源。测试使用模拟器的每日清台 fixture/resetState，会改其测试数据；不对用户真机执行这一 UI 测试。声音触发以同次运行系统日志另证，截图不代表主观听感。

### 每日清台 v4 连续适配（2026-10-07）

FreePlayView 生产入口维持训练首页每日清台/自由击球；每日页将原系统菜单、玩法 sheet 和 confirmationDialog 收敛为单一 DailyHUDPresentation，新增分层开球处置，未新设深链或额外导航入口。普通自由击球保留原系统 Menu。源码路由表面变化逐项核对，本轮只更新 FreePlayView 签名；UI 测试写盘为显式 fresh 输出目录，测试未默认运行整个写盘套件。

2026-10-07 B8：FreePlayView每日标题新增系统窗口控件安全区读回，仅调整标题带leading/trailing，导航目的地与非每日入口不变；核对后更新对应surface签名。

## 2026-10-09 每日标准推广修复

主控核对四处路由签名变化：几何测验只变导航标签颜色/底色；SceneAiming 只变相邻菜单顺序；Silu/PlanThree 只变 sheet 后相邻属性名。导航目的地、sheet 绑定及生产入口均保留。逐行差异在 `output/table-page-adaptation/fixes-20261009/final-matrix/route-surface-audit.diff`。更新四行签名及覆盖登记，不改变验证脚本、历史截图基线。

新增 `DailyStandardFreePlayUITests.swift`、`DailyStandardQuizEditorUITests.swift`：仅向调用方明确注入的 V52_SHOT_DIR / TEST_RUNNER_V52_SHOT_DIR 写 PNG、AX、测量 JSON，并附 xcresult；缺少路径不回落历史截图目录。使用独立模拟器及内存夹具，不点正式保存/导出、不写 Bundle、训练资源或用户真机。调用器创建新轮次叶子，失败证据保留；固定名称在同目录可能覆盖，因此禁止复用目录，由任务方保留/按需清理。当前证据根为 `output/table-page-adaptation/fixes-20261009/`。登记真实写盘面，未降低门禁。

## 2026-10-11 当前版本提交：模型性能试用写盘登记

`ModelAssetPerformanceTests.testLiveScenePerformance` 只在显式设置 `MODEL_PERF_OUTPUT` 时执行。模拟器使用该路径；真机写应用 Caches/model-asset-performance/<输出末级目录>，输出 start.json、settled.png、metrics.json。固定文件名会覆盖同目录，因此调用方必须为每轮使用新目录，失败证据保留，按任务清理；不写 Bundle/内容真源。测试会临时调整亮度、禁止自动锁屏、方向及帧率，并以 defer 恢复；仅登记真实写盘面，本次提交未执行该性能负载。不得把任意路径指向内容资产或历史基线。

## 2026-10-14 球桌生命周期回归取证

`RenderQualityV62Tests.testTableReuseRestoresRenderedAppearanceAfterThemeChanges` 向忽略目录 `output/table-runtime-20261013/visual/` 写 fresh/reused PNG。固定名称由本任务覆盖复验，原先失败日志及 xcresult 独立保留；不写 Bundle、内容或历史截图基线。原生进退证据使用专用模拟器和独立 before/after/mixed 目录，物理内存采样与 LLDB 对象检查按时段分开。

本轮门禁同时发现工作区已有的 `AdjustmentDraftLayerTests.testBatchArchiveRoundTripRestoresEditingIntentInIsolatedDirectory` 新增写盘面：已核实仅向 `temporaryDirectory/UUID` 写编排序列，defer 删除并将清理失败报为 XCTest 失败；内容真源只读，不写正式归档目录。这里只登记已存在实现的真实写盘行为，不修改该测试，也不据此认定其功能测试通过。

## 2026-10-14 球桌资源优化与合并验收写盘

`RenderQualityV62Tests` 新增57图矩阵仅在显式 `TABLE_RESOURCE_VISUAL_DIR` 下输出固定命名 PNG；本任务各批使用独立 output/table-optimization-20261014/visual-* 目录。资源/GIF测试只写任务临时目录，退出/异常清理；未写Bundle、训练存档或设计基线。复跑先换目录或保留证据。

合并验收发现同期 `DrillTryoutUITests` 新增截图写盘，补登记现状：仅写 output/snake2-replay-fix-20261014/tryout，名称为drill id＋阶段；同名复跑覆盖、写失败抛出、不主动清理、不写资源真源或用户数据。该测试由序列任务维护，本次未改其测试逻辑，也未运行其固定目录截图步骤；清理由该任务负责。

同期 `CueClearanceTests` 新增出杆/导出渲染断言，按 `#filePath` 的源码副本根目录写 output/cue-stroke-20261014 下分组PNG；固定帧名复跑覆盖、无主动清理，失败抛出。仅为该测试输出目录登记，原生产出杆和测试逻辑由同期任务维护；本任务用独立源码副本执行时不会覆盖对方output。

## 2026-10-15 蛇彩练习

`SnakePracticeUITests` 仅在显式 V52_SHOT_DIR / TEST_RUNNER_V52_SHOT_DIR 下写原生 PNG，并添加 XCTest 附件；本轮目录 output/snake-practice-20261015/r1/{phone,phone-final,se}。同目录复跑会覆盖同名图，各轮 xcresult 保留完整原件；写失败直接抛出，不写资源、用户存档或设计基线，不主动清理。正式入口已由 testRealEntryPlacementStrokeReplayUndoAndRestart 覆盖；RootView 的直达仅为 DEBUG 测试便利。

蛇彩r2（2026-10-15）：同一SnakePracticeUITests写盘入口，独立输出output/snake-practice-20261015/r2/{phone,se}，不覆盖r1；逐个选择3～15球新增table-N-2d原图，清理与失败抛出策略不变。

蛇彩r3（2026-10-15）：SnakePracticeController.swift新增SnakePracticeHistory，UserDefaults键snakePractice.history.v1仅含近10次已结束记录＋1活动检查点，按ID更新/去重；字段为UUID、时间、球数、玩法、合法数量、结束原因。仅此页消费，无SwiftData/成绩同步。设置count/mode从开始时保存扩展为选中即保存。DEBUG -snakePractice.resetHistory只在定向UI测试清理该键；原生截图输出独立r3/{phone,se}，历史证据保留。

蛇彩r4（2026-10-16）：history.v1字段不变；活动检查点写入推迟到首次实际出杆，零出杆退出/重开/换配置不保存。已出杆重打首杆仍保留记录资格，不根据0/N删除既有记录。

### 2026-10-17 Pro 回归期间发现的既有引导预览写盘面

审查 OnboardingProUITests.introLabCapture：仅当调用方显式注入 V50_SHOT_DIR / TEST_RUNNER_V50_SHOT_DIR 时写 PNG 和 frames JSON，缺省只保存 XCTest 附件。固定名称可能覆盖同目录，因此调用方使用独立轮次目录；无删除、Bundle 或正式训练库写入。本轮 Pro 用例不设置上述变量，只写 xcresult 附件。登记同期引导预览新增的实际写盘行为，不代表其视觉验收通过。


2026-10-18 操作布局 B02：登记 `ControlLayoutPlacementUITests.swift`。必须显式注入 LAYOUT_BASELINE_DIR，向当前轮设备/方向叶子写 PNG、AX、JSON、manifest 和 XCTest 附件；缺少目录参数直接失败。调用方 run_device.py 以 exist_ok=False 拒绝复用叶子，保留失败原件，测试不删除证据、不写 Bundle 或正式训练内容。原生数据使用隔离 bundle ID、内存 SwiftData 和已有深链/夹具；截图含实际主动作与杆速数值断言，非有限的非目标 AX 框在 JSON 明示 nonfinite。清理由本任务按生命周期管理器处理，无自动删除源素材或用户 App。


## 2026-10-19 自定义球形同步

CustomFormationSyncTests 仅写每测 UUID 临时目录，tearDown 删除；V53AccountDataCoordinatorTests 注入同样隔离的模板目录。显式 CustomFormationSyncIntegrationTests 从本机隔离后端 fixture 读取测试凭证，仅访问 127.0.0.1；按测试账号 UUID 在各模拟器 Application Support 的 integration owner 存储，跨阶段保留以验证重启恢复，绝不读取正式账号文件。fixture 输出目录为 output/custom-formation-sync-20261019、权限0600，不提交凭证。未提供 fixture 的普通全套执行明确跳过这一个外部集成选择器；本轮显式五阶段均须实际执行，无跳过。UI 图只写显式 V52_SHOT_DIR，失败原件保留，复跑用新轮次目录。

ProfileView 路由签名仅因同步/游客合并说明加入自定义球形而变化，登录/设置/订阅导航目的地保持；已逐项审计。模板同步状态复用现有列表与设置入口，无新增生产路由。

## 2026-10-27 既有测试写盘入口补登记

本轮补齐机器清单遗漏的15个文件，合计203个。只审阅源码，未运行这些测试、消耗请求文件、调用同步服务或生成新截图。下表路径以测试源码副本根目录为基准；已有证据由所属任务保留。

| 文件（省略.swift） | 实际写入与触发条件 | 覆盖与清理 |
|---|---|---|
| AccuracyFeasibleTipTests | `output/accuracy-feasible-tip-20261021/samples.json`；选中导出用例时写 | 固定名覆盖；无自动清理 |
| AccuracyPracticeIntegrationTests | `output/accuracy-runtime-twenty-20261021/native-twenty.json`需request.json；`output/accuracy-weight-integration-20261021/native-sampling.json`为采样用例写入 | 固定名覆盖；无自动清理 |
| TrainingLayoutDiversityTests | `output/accuracy-dedup-review-20261021/review.json`；选中评阅用例时写 | 固定名覆盖；无自动清理 |
| TrainingQuestionBankTests、TrainingQuestionBankRefinementTests、TrainingBankProductionTests | `output/accuracy-practice-20261020/`的候选库、checkpoint及统计JSON；对应generator/refinement/production/frozen-probe请求存在才执行 | 读取后删除请求；同名候选覆盖，不自动发布资源 |
| TrainingBankExpansionTests | `output/accuracy-bank-expansion-20261020/`的checkpoint、bank、coverage JSON；显式request.json | 消耗请求，检查点/同名结果覆盖 |
| TrainingBankCartesianTests | `output/accuracy-bank-cartesian-20261021/`的shards、candidate-bank、revalidation-history | 显式请求，读取后删除；更新分片前按旧内容hash存重验备份；候选不自动发布 |
| TrainingGridInventoryTests | `output/accuracy-grid-anchor-v2-20261021/`的inventory、validation-pilot JSON | 显式request/validation-request；读取后删除，结果同名覆盖 |
| TrainingSpeedScreeningTests | `output/accuracy-{center-five,middle-v3,middle-direct-v4,middle-benchmark,speed-screening}-20261021/`的结果、progress、benchmark及review轨迹 | 对应显式请求；删除或重命名为consumed-request；批次结果及进度可覆盖，无通用自动清理 |
| SeparationPracticeTests、TwoBallPracticeTests | 系统temporaryDirectory下`separation-disk-UUID` / `two-ball-disk-UUID`独立存储 | defer尝试删除；现有实现用try?清理，不能据此声称删除成功。本轮不修改测试 |
| SeparationPracticeUITests、SixTrainingUnifiedUITests | 显式`V52_SHOT_DIR` / `TEST_RUNNER_V52_SHOT_DIR`下PNG；未设置不写外部图片 | 截图错误XCTFail；同名覆盖、无自动删除，调用方使用独立轮次目录 |
| CustomFormationSyncIntegrationTests | 除既有本地fixture分支外，生产探针需`FORMATION_PRODUCTION_FIXTURE`及`FORMATION_PRODUCTION_AUTHORIZATION=authorized`，校验限定地址/测试账号；仅配置`FORMATION_PRODUCTION_REPORT`时另写报告（支持TEST_RUNNER前缀） | 报告同名原子覆盖。探针还会修改测试账号的云端模板和隔离owner本地存档；cleanup删除对应本地文件。凭证不入Git，本轮未授权或执行生产探针 |

固定输出目录的生成/评阅用例可能覆盖旧研究证据；调用方应在运行前保留旧结果或使用独立源码工作区。上述生成器写候选与报告，不写Bundle/正式训练资源/设计截图基线；生产同步探针的云端副作用单独列明，不能归为纯本地测试。登记不等于本轮运行通过。

### 2026-10-28 练习视图合并

`TrainingQuotaLedgerTests` 在系统 temporaryDirectory/UUID 下创建额度 JSON，模拟原子恢复和损坏；defer 仅移除自己创建的目录。`TrainingViewMergeStateTests` 经生产 checkpoint API 在独立临时 owner/project 目录写入并清理，多球测试使用独立 UserDefaults suite 和随机 checkpoint 目录；不写 Bundle、内容资产、用户真实存档或设计基线。新 UI 测试的截图只写 XCTAttachment/本轮 xcresult，启动使用内存 SwiftData 和进程隔离额度/checkpoint。生产新写盘面为 Application Support/CuePhys/TrainingQuota 及 TrainingCheckpoints，按项目和 owner 隔离；额度是设备项目桶，不按账号重置。

## 2026-11-15 H17 Compute研究附件登记

`ClothSupportPerformanceResearchTests.swift`新增内嵌Metal程序的`texture.write(...)`，命中写盘扫描的字面量规则；这些调用写GPU纹理，不是文件系统写入。该文件实验报告、生成的Metal源码和画面仍仅通过`XCTAttachment`写入本轮xcresult；未新增直接文件写入API，不修改Bundle/训练数据/设计截图基线。原生启动器`scene_cost_20261114/run.py`将冻结源码、构建/测试日志、xcresult及导出附件写入`output/local-test-runs/<ID>/evidence`，`work`由生命周期管理器成功回收，失败诊断后显式complete。独立H17脚本也仅写其受管work/evidence；各轮原件保留，不覆盖旧轮次。此登记不把采集通过当性能或画质通过，结果见`tasks/render-highlight-20261114/H17-DELIVERY.md`。

## 2026-11-16 七页球形记忆测试登记

`DailyComfortRecommendationTests.swift` 的球形记忆用例在系统 temporaryDirectory 下创建独立 UUID 目录，写入版本、损坏、原子提交和 owner/page 隔离 fixture；defer 仅尝试移除本用例目录，清理失败不代表成功。原生恢复测试使用 DEBUG 专用 `BOARD_MEMORY_TEST_DOMAIN` 临时存储域跨启动读取，截图写入 XCTAttachment/本轮 xcresult。生产存储为 Application Support/CuePhys/BoardMemory，按 owner 和页面隔离；这些测试不写用户真实存档、Bundle、内容资产或设计基线。受管构建与证据目录由 local-test / simulator 生命周期工具收尾。

2026-11-19 · SpatialPracticeRecoveryTests.swift 在临时目录下创建 UUID 隔离的归档和写入障碍，写损坏样本来验证恢复，使用独立 defaults suite。测试结束清理专用目录及偏好域；输出不进入资源包。

2026-11-20 · 动作库试打截图改由 XCTest 附件随结果包保存，已移除固定输出目录的直接文件写入。

## 2026-11-25 真实服务真机验收

`P8_ProfileSettingsUITests.swift`新增RealServiceDeviceUITests，必须显式设置`TEST_RUNNER_CUEPHYS_REAL_SERVICE_VALIDATION=1`并逐方法选择；不得整类批跑。Apple本人授权前向XCTest Runner沙盒Documents写`apple-authorization.png`，同名复跑会覆盖，原轮证据须先复制到本机独立private目录；其他截图及AX进入本轮xcresult。截图含个人材料，本机目录0700，不提交Git或公开上传，保留失败轮，不自动删除证据。

此类测试正常启动真实App，无内存/重置夹具，会改变当前账号登录态、云同步选项、系统通知权限和提醒时间；只有本人完成Apple/年龄授权。标记训练记录仅创建/删除`CuePhys验收-20261125-REAL01`，执行前核不存在；同步会正常上传已有队列并下载真实账号记录，游客拒绝合并。通过后恢复云同步关闭、提醒19:00/关闭及原通知权限；保留原数据，不回写备份覆盖正常同步。原Library备份、原内容摘要及最终ID集合对照见REAL-SERVICES-20261125。宿主API测试另隔离通知中心，防止模拟401影响真实凭据。真实账号注销和正式付款不在此类自动化中执行。


2026-11-26 v73.3：SpatialQuizBankTests和SpatialQuizSessionTests仅在temporaryDirectory/UUID写损坏题包、未审核manifest与隔离records.json；defer清理各自目录。Bundle只读，正式数据/研究源/截图基线不写。全库及DTO/运行事实通过XCTAttachment进入受管xcresult；本地导出位于tasks/spatial-v73/evidence。与受管测试work分开保留，清理失败不冒称完成。

## 2026-11-26 v73.4 空间答题特写取证

SpatialQuizUITests仅以FileHandle.standardOutput.write输出真实方向手势保持阶段标记，文件扫描因此登记；PNG与诊断仍由XCTAttachment保存在本轮xcresult。外部feedback-r1/run.py在持有目标设备租约时按标记截取simctl原图到output/local-test-runs/f5bfed55156343e0b43b776e8c04f50a/evidence/<批次>-holds，批次目录禁止覆盖，逐图记录返回码。无生产内容/设计基线写入；App训练库与额度使用测试隔离会话，页内显示偏好属于租用模拟器。只清理本轮受管work，原始失败和截图保留。


## 2026-11-30 v77/v78测试临时写盘补登记

本次verify-gate明确列出以下6个extra；逐文件核对后增量登记，扫描器/失败条件及路由签名不改。

|测试文件|输出与清理|污染边界|
|---|---|---|
|AngleResultSaveFailureTests.swift|temporaryDirectory/checkpoint-recovery-UUID；写检查点、损坏字节和目录位置障碍文件，临时移到同根.held；teardown删除各自路径，异常退出可能残留|注入checkpointRoot和stub仓储，不接触用户检查点/真实账号|
|TrainingViewMergeStateTests.swift|temporaryDirectory/UUID下按owner/project写检查点和损坏JSON；defer尝试清理本根，失败/异常退出可能残留|内存模型和注入root；不写Bundle或用户恢复文件|
|PracticeReplayRetentionTests.swift|temporaryDirectory/v78-replay-repository-UUID/store及WAL/SHM；独立defaults suite结束清除；打印V78_DISK_STORE|合成十kind记录；SQLite不在句柄可能仍存活时unlink，保留至测试进程结束后由受管生命周期收尾|
|PracticeReplayMigrationTests.swift|temporaryDirectory/v78-maintenance-UUID/store及WAL/SHM，包含重开和故障验证；打印路径并保留|仅合成迁移库，不改真实历史；与上项同样避免提前unlink|
|TrainingDeletionWorkerTests.swift|磁盘子类temporaryDirectory/v78-delete-UUID/training.store及WAL/SHM；打印路径并保留|内存/磁盘专用容器，模拟身份与取消，不删用户记录|
|V78DiskTransactionTests.swift|temporaryDirectory/v78-disk-UUID/training.store及WAL/SHM；各用例独占，打印路径并保留|相同事务/读取/恢复断言的真实SQLite夹具，非生产库|

本轮实际执行均通过受管隔离诊断App；构建、日志、xcresult和冻结数据库保留在startup-v78的run/evidence目录。不会因为文件在tmp下就按日期或名称批量删除，后续只在进程退出、归属明确且证据已导出后回收。本登记不声称本轮重跑了AngleResultSaveFailureTests或TrainingViewMergeStateTests的全部方法。

## 2026-12-14 测试写盘清单复核

按现有检查器的直接文件写入、创建目录和 PNG 表达式核对差集。以下测试不接收正式资源输出目录，不依赖额外写盘环境变量。临时文件使用测试沙盒。投产代码及测试实现未因本次登记而更改。

|文件|路径、写入及清理边界|
|---|---|
|AngleGridInteractionTests.swift|临时 UUID 目录内覆写 angle.json 模拟损坏和重试，随后恢复有效数据。写入失败抛错，退出尝试删除本轮目录|
|CueDrillTextTests.swift|临时 UUID.json 原子写入不同内容版本，Bundle 原件只读。失败抛错，退出尝试删文件|
|CuePlanTextTests.swift|临时独立目录下的 legacy.store 验证历史数据恢复，创建失败抛错，退出尝试删除目录|
|MultiBallPracticeTests.swift|临时 multiBall-tests-加测试标识的检查点 JSON 原子覆写，验证旧局完成与续打。读取或写入失败抛错。tearDown 清理偏好域，不能推断每条用例均删除临时目录|
|V78AccuracyWriteTests.swift|临时 accuracy-time-disk-加 UUID 下创建 training.store 并重开，创建与保存失败抛错。该项未见显式目录删除，可能留下测试沙盒文件|

StatisticsViewModelTests.swift 与 W1_ShareSavePhotosUITests.swift 仍保留测试，当前已无清单扫描的直接写入表达式。前者仍有上下文保存，后者仍可写 XCTest 附件并涉及系统相册权限。从清单移出仅表示不再命中上述表达式。
