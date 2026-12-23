# 15D · 首课五条验收路径增量盘点

2026-12-15，复核基点 b92019aaa 加当前工作区。只读核查，无新构建、模拟器或真机测试。范围按 `tasks/i18n-20261213/PLAN-v1.md` 第 7 节。以下路径相对仓库根。批次 7F 对应 `output/i18n-20261213/wave7/review-f/`，其余同理。核过各批 `summary.json`、`tests.json` 的具体方法和相关控件树。旧测试输出只证明当时的构建和设备，未以最新源码重新执行。

第八至十三轮各自覆盖不同输入。8 的九批共 47/53，9 为离线备稿及 26 项本地检查，10 的五批共 117/119，11 的七批共 163/163，12 的五批共 89/89，13 的六批共 58/61。历史失败保留，不能把多份源码测试数合并为通过率。4C 的旧基线 `testBaselineRecord` 仍为 0/1，失败时应用未运行，不能用后来的异名方法冲掉该记录。按 WAVE11–13 沿用五项 90、85、90、90、90 的开发量粗估，平均 89%。本次审计不调比例。

## 1. 语言选择、重启与系统回退

**已有证据**　5A 的 `CuePhysUITests/CueLanguageUITests/testLanguageSwitchPersistsAndReturnsToSystem` 在 SE 3、iOS 17 单项通过，整批 50/61。选择简中、繁中、英语，英语重启仍能进入 Profile，切回跟随后启动 zh-TW、zh-HK、en、fr → zh-TW → en，命中繁、繁、英、繁。地区固定 zh_CN，系统语言列表由启动参数指定。`language-en-tree.txt` 含四选项及英语已选。6G、6H 有系统返回标题复验。11E 中 `CueLanguageTests/testPreferenceOrderAndDisabledLanguages`、`testSystemOrderAndPreferenceRecovery` 验证禁用、未知旧值、第二偏好、恢复可用时重新解析和匿名化诊断。12C 的菜单只查退出入口，13E/F 的登录承接未验证手选持久性。

**优先实施 1**　把真实 UI 手选与 owner 重建放在同一个测试里。在全新受管模拟器上先查「跟随系统」勾选、四项各一、生效语言与菜单一致。切英语后不带 `-app.language.v1`，在模拟登录前后、退出回游客、再次进入和冷启动时核对 `settings.language.en` 勾选与通用设置行。以 `-syncRepair.loginSheet` 和 `-v50.inMemoryStore` 走本地替身。参考 `CuePhysUITests/P8_ProfileSettingsUITests.swift` 的 `P8_ProfileSettingsUITests/testDeclineLogoutReloginThenEnableRestoresTraining` 与 `LoginFlowUITests/testProfileLoginReceivesGlobalSyncChoice`。前者原测试再次打开同步，本批只需验证语言。另以 `-v53.authenticatedProfileFixture` 配合 `CUEPHYS_ACCOUNT_FIXTURE_ID` 区分 A/B 两个模拟账号，使用不同绑定列表佐证身份，重启换账号与同进程切换分列。该参数只模拟登录态，不能自行推断后端调用被替换。不要在真实账户上执行退出。取回原设置，测试不往账号同步写语言。

入口在 `CuePhys/App/CueLanguageEnvironment.swift:15–33`、`CuePhys/App/RootView.swift` 的 `.id(ownerContext.ownerKey)`、`SettingsView.swift` 中 `CueLanguageSettingsView`、`AuthState.swift` 中 `bootstrap/login/logout`。真实设备地区和系统语言改变另验，不要求修改用户系统设置。

## 2. 专项计时、暂停、混合心得与提醒

**已有证据**　4F 的 51/51 与 7F 的 5/5 都含 `CueLanguageUITests/testLessonSaveAfterSwitch`。该长链通过 `openLessonSummary` 在同一隔离文件库录入 2/15 和「1. 慢 slow」，计时简→繁、暂停繁→英，切到后台再回前台，核时钟、杆次、第四杆和两处心得。7D/7E、12D 的 `testDraftScoreAndNoteAfterSwitch` 是另一条暂停态短测，用英文心得，不能当作全链。11G 的 `CueLanguageTests/testRealLessonRetainsUnsubmittedScoreAndSavesOneChineseSnapshot` 验证原 VM 身份、组数、输入和保存。6B 的 `testRestSessionFollowsLanguage`、6C 的 `testRestActivityFollowsLanguage`、6G 的 `testRestNotificationUsesNewLanguage` 分别覆盖休息、活动和通知。6B 另有 `ActiveTrainingViewModelTests/testRestNotificationLanguageReplacesOnlyCompletionAtOriginalDeadline` 等模型验证。

**优先实施 2**　复用现有首课单测核对阶段。原始 `CuePhys/Resources/Plans/plan_beginner.json:327–371` 为热身 20、专项 50、复盘 5 分钟，复盘无动作。`PlanContentService.swift` 的 `countsTowardSessionMinutes` 将复盘计入合计，`PlanDetailView.swift` 的 `lessonSection` 仅绘制有动作的阶段。8F `lesson-dose-en-tree.txt` 可读 5 × 10 与 7 × 15，不能由此断言存在独立复盘倒计时。核对课表阶段、组目标和合计口径，保留原行为。若补训练中已完成组不被重置，可在原 VM 用例另加一组已完成的热身，检查切换前后组号、得分、完成标志，保留原 2/15 未提交用例。无需重跑已经覆盖的整条录入链。真机读屏、锁屏声振和实际灵动岛另验。

## 3. 精讲第四杆、全屏与双球形

**已有证据**　3G iPad 与 3H 17 的 `testGuideSimplified/Traditional/English` 从正常训练进入精讲。8E 常规屏与 8G 小屏的 `testReaderChangesLanguageWhilePresented` 复核第四杆低 48%、2.2 m/s，翻至第五杆全屏第 6/8 页时低 63%，切换后仍为原杆。`DrillTutorialView.swift` 中 `readerLanguageTestTrigger` 只在内部探针触发，用户场景仍用返回再进。8E、8F 的 `testReaderPreservesSecondFormationDuringLanguageChanges` 核对 c076 第二球形与回退提示位置。11F 3/3 的 `testMissingGuideReadingSimplified/Traditional/English` 由 `current/stage_missing_guide.py` 仅注入独立故障副本，不能用普通工程直接跑。c076 为原文回退和结构样本，未证明 C09 全包翻译。

**优先实施 3**　缺口限于实际滚动中的浮动箭头与半高弹层可读性。复用 `CueLanguageUITests.swift` 的 `checkOpenGuide` 和 `current/MissingGuideTests.swift`，截取过渡中与稳定后，分别标记能否滚到完整段落。11F 证明稳定展开后的首尾可读，不能外推到所有滚动位置。C00 及 C44 首课请英语与台湾、香港读者按 `current/P2-WAVE8.md` 复述，再由教练核对球序、术语及方向。9 的备稿、11 的模拟答卷均不能代替真实试读。

## 4. 保存、重启、改分、恢复

**已有证据**　7F 的长链在同一个 `CUEPHYS_LANGUAGE_TEST_STORE` 中保存、撤去日程注入、重启，再改 2/15 为 4/15，重启后仅一条，合计 4/105，保留两处笔记。10A/B/C 的 `testSummaryHistoryEnglishRetry` 和简繁对应方法验证失败可重试及查看历史，10A/B 另有 `testSummaryHistoryAfterSharePreview`。10B 两项恢复失败，10D/E 和 11C 的 `V36W3RestoreSyncTests/test_firstLesson_historyLanguagesPreserveRawSyncRoundTripAndIdempotency`、`test_firstLesson_historyEditRollbackRetryAndRestoreTwice` 复验通过。11C 67/67，未见先前的后台准备错误，使用客户端 DTO 与本地替身。

**记录事实与决策**　7J 的 `testLessonUnsavedRelaunch` 允许完整恢复或完整清空，拒绝半恢复。实测 `lesson-reentry-zh-Hans-tree.txt` 中首杆回到 0/15，心得为空。主动终止进程、切后台、真实系统内存回收要分别记。未提交草稿是否跨进程持久化以及是否增加新历史展示快照，分别属 P3、P0 决策。当前沿用原始历史字段、计量与同步协议，不引入新持久化。真实账户、海外网络及系统内存回收结果仍待外部条件。

## 5. 旧自建、旧偏好和故障回退

**已有证据**　5C、10A 的 `CuePlanTextTests/test_migrateV4_customPlan_opensOriginalTemplateAcrossLanguages` 和 `test_migrateV4_history_keepsOriginalUnitsAndNotesAfterLocalizedEdit` 使用 V4 文件库升级。前者保留自建名、两项排序、2 与 3 轮、原始 payload 及同一日程 ID，后者保留原计量与心得。`test_decodeTemplate_legacyKeys_preservesCurrentWireFormatAndRejectsCorruption` 检查旧字段兼容。8I 的 `testTemplateDeletionFailurePreservesUserTitle` 是另造的当前模板，故障回滚已验，不能替代迁移后 UI。10A 另验 `CueDrillTextTests/test_load_invalidHeader_rejectsTable`、`test_load_reorderedSectionsWithRehashedPacket_requiresReview`，11E 另验 `CueLanguageTests/testMissingOrWrongLocaleLeavesOtherTableIntact` 和 `testGroupedLanguageRequiresEveryUsedKey`。缺图原生证据见第 3 条。

**优先实施 1，可与语言切换并行**　勾连真实显示入口与已验迁移样本。优先以现有 V4 文件库测试构建 `ScheduledTrainingBlock` 后进入 `ActiveTrainingViewModel.loadDrills()`，按顺序、组目标、来源、原始模板名和快照字节核对，不修改旧库。`TodayTrainingScheduleService.swift:142–181` 接受旧键，`ActiveTrainingViewModel.swift:198–205,229–243` 在缺少 frozen drills 时优先读 Bundle 当前动作名。故不能把 payload 里的「旧版直线 / A」直接当作正式训练行必须显示的名称。若发现差异，先判定是用户自建名、安排时动作名还是开训时当前动作名，禁止以译名覆写源字段。

如补界面证据，可由 `ModelContainerFactory.swift` 的 Debug 模拟器独立 UUID 文件库入口承接一次性 V4 样本，沿 `TrainingHomeView.swift` 的 `trainingHome.scheduleItem.<sourceId>` 与 `.start` 正式导航进入。重启撤去注入，核对原名、无重复、次序、剂量和归属。禁止借用实际用户库。旧偏好优先补无语言键、未知值及已保存的非默认音效与球杆，核对退登、切换和重启后原值。现有 `TrainingMusicTests/testUpgradingPreservesEitherSavedShotPreference`、`CueStyleTests/testFivePerKindAndPersistence` 可作为分项入口，不把固定启动参数当持久化证据。设备断网及真实 OTA 另验。

以上优先级为工程增量，1 最高。未发现必须先新增跨进程草稿、改数据库结构或改服务端才能完成的 M1 编码前置。真实读者、真实账户和设备项保持待验，不计为本次通过。
