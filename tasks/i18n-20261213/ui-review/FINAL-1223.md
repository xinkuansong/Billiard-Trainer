# 英文界面专项收尾 · 2026-12-23

[原方案 v1.4](PLAN-v1.md) · [前后图册与场景检索](../../../output/i18n-ui-review/final1223/index.html) · [两台真机](DEVICES-1223.md) · [真机差异复核](DIAGNOSIS-1223.md)

**英文双列、能独立处理的英文显示问题和分批验收已完成。** 本次新增修正集中在统计页大字、认知明细和瞄准点对照表。简体和繁体分别按各自原版核验。拍照标球的删除热区仍有可复现的共用问题，按约定只登记。下文区分执行完毕、测试结果、人工读图、真机证据和未覆盖的范围。

## 原图与结果

- **双列**　[同设备改前改后](../../../output/i18n-ui-review/grid1222/index.html)和[真机画面](../../../output/i18n-ui-review/final1223/index.html#layout)。402 pt 三语各核 74 个动作、46 个练习。兼容窄屏英文另核 120 个，合计 [480 条逐卡记录](../../../output/i18n-ui-review/final1223/checks/coverage.tsv)。常规字号保留双列，辅助字号保留原先的阅读布局。单项搜索和奇数尾卡不计为单列退化。
- **本轮英文统计**　[402 pt 最大辅助字号](../../../output/i18n-ui-review/final1223/index.html#legibility)下，分类名原被断成三段，百分号另起一行。新版先读类别、组数与命中，再读上期。升降方向与长名分行。极窄处的视觉断词保留原始朗读名称。认知题量、均误差和辅助状态也分别排布。
- **本轮英文瞄准表**　[三语原图切换](../../../output/i18n-ui-review/final1223/reference.html)。原表最小宽 344 pt，SE 三代模拟器内宽 311 pt。读到 Very thin 时 90° 已滑出视野。英文先试原表，再按内容收紧，极窄时只让单词换行，仍保留横滑兜底。375 pt 下末列右缘 368 → 335 pt，表格可见范围 x 32–343 pt。保留原字号、20 行数值和 126 个辅助标签。未改交互图、球径、角度、距离滑杆与正弦图。
- **证据范围**　冻结输入来自[双真机阶段](../../../output/i18n-ui-review/close1222/phone1223/inputs.json)，共 5,282 项，清单 SHA-256 为 0e1e4bb1825b18593bdd29db2b052309e0d9b63cdcc67af27034ca93ddf1834f。按文件摘要重建，保留未提交版本。其他会话后来的封面、品牌等变动不纳入前后差分。[范围核查](../../../output/i18n-ui-review/final1223/checks/source-boundary.json)和[每次构建差异](../../../output/i18n-ui-review/final1223/checks/scope-candidateB.json)列出隔离测试夹具。窄宽、加载、读取失败、球形参数只在测试副本提供，没有写入正式源码。

## 批次核对

33 批均有处理结论。只复用能证明原目标的证据。本轮没有重跑已通过的方法来增加覆盖数。新增候选的前后保护对照独立计数。标注共用问题、限制或旧版复用的条目，保留下列具体边界。

| 批次 | 结论 | 可查证的范围与限制 |
|---|---|---|
| A0 | 已核 | [入口、弹层和路由](../../../output/i18n-ui-review/full1222/a0/surface/README.md)。34 个直接练习、12 个已发布球理页。兼容分发、模拟器内部卡另计 |
| A1 | 已核 | [104 个锚点及调用方](../../../output/i18n-ui-review/full1222/a0/surface/anchors.tsv)和[布局候选](../../../output/i18n-ui-review/full1222/a0/surface/layout.tsv)。排除加塞同名枚举及隐藏测量字 |
| A2 | 已核 | [旧批次与依赖](../../../output/i18n-ui-review/full1222/a0/history/selected.tsv)。保留曾失败、撤回及版本不符的记录 |
| A3 | 已核 | [改前实拍](../../../output/i18n-ui-review/grid1222/index.html)。英文两页原有单列，中文对应首行两列 |
| S | 已核 | [页面外层与共用卡片](PLAN-v1.md)。英文原先触发不同列宽条件，两页共用卡片外壳。默认值、设计令牌、简繁路径保留 |
| G1 | 通过 | [74 卡及窄屏](../../../output/i18n-ui-review/final1223/index.html#case-FinalRange360)。加载、等级、清空、详情、收藏、9 至 109 次等样本，另有 [iPad 英文清空与空结果](SEARCH-FIX-1223.md) |
| G2 | 通过 | [46 卡](../../../output/i18n-ui-review/final1223/checks/coverage.tsv)。六分类、长说明、无匹配、输入法分隔符、会员拦截与返回。单项结果不强行配对 |
| G3 | 已核 | [训练首页、计划与收藏](FULL-1222.md)及[英文浮钮](FIX-1222.md)。固定字级等共用问题保留 |
| R | 通过 | [360、374、375 pt](../../../output/i18n-ui-review/final1223/index.html#width)。374 顶栏、375 侧栏都保留两列。浅深色、大字、切语、跨页恢复及 iPad 窗口见[续验](CLOSE-1222.md)和[搜索复核](SEARCH-REGRESSION-1223.md) |
| P1 | 已核 | [计划与训练入口](../../../output/i18n-ui-review/full1222/actual/start.md)及[完成态、目标与最小化](../../../output/i18n-ui-review/full1222/actual/state.md)。保留首页素材和既定动画 |
| P2 | 通过 | [收藏触点](../../../output/i18n-ui-review/final1223/index.html#case-StopShotsFavoriteEdges)和[七杆精讲](../../../output/i18n-ui-review/final1223/index.html#case-StopShotsPagesZoomAndRestore)。连续翻页、捏合与回到原杆，复用搜索、收藏两入口 |
| P3 | 已核 | 六页引导、登录入口及[游客长昵称校验和放弃](../../../output/i18n-ui-review/final1223/index.html#case-GuestInvalidNicknameBackDiscardsDraft)。未操作真实身份 |
| P4 | 通过 | [模板末行保存到今天](../../../output/i18n-ui-review/final1223/index.html#case-NewTemplateAtPickerTailAndSaveToToday)及[补记](../../../output/i18n-ui-review/final1223/index.html#case-ManualDateCancelSaveAndReturn)。昨天保存、今天编辑放弃、27 分钟回读。未申请通知权限 |
| P5 | 已核 | [录入和休息](../../../output/i18n-ui-review/full1222/journeys.html#X2)包含 2/15、个人笔记、切语、最小化与恢复。另核三种单位及两机锁屏。未发休息通知 |
| P6 | 已核 | [帮助末问、版权和元素顺序](../../../output/i18n-ui-review/final1223/index.html#case-HelpFooterAccessibilityOrder)。复用语言选择、系统回退、设置重启和数据说明，未清除真实数据 |
| P7 | 通过 | [失败重试与已保存](../../../output/i18n-ui-review/full1222/actual/state.md)、[选色稳定帧](../../../output/i18n-ui-review/final1223/theme.html)、[1125 像素宽本地海报](../../../output/i18n-ui-review/final1223/rendered-views/Poster-en.png)。4/155 显示 3%，4/105 显示 4%，二维码可解码，模板及混合笔记保持原文。未外发 |
| P8 | 通过 | [67 条、跨月、三种来源及第二页末行](../../../output/i18n-ui-review/final1223/index.html#case-MonthBoundaryAndPagedSources)。[改分](../../../output/i18n-ui-review/full1222/actual/score.md)和重开回读沿用 X2 |
| P9 | 本地通过 | [周期、到期与续费](../../../output/i18n-ui-review/final1223/index.html#case-EnglishEndDateAndRenewalScreen)及[空交易提示](../../../output/i18n-ui-review/final1223/index.html#case-EnglishFullScreenEmptyRestoreEdges)。含游客、价格、加载失败和重试。未登录或交易 |
| P10 | 修复并复验 | [空态](../../../output/i18n-ui-review/final1223/index.html#case-EmptyStatsStartsTraining)、[失败再读](../../../output/i18n-ui-review/final1223/index.html#case-EnglishFinalReadRetry)、[高量级](../../../output/i18n-ui-review/final1223/index.html#case-AnnualLayoutEnAfter)和[认知明细](../../../output/i18n-ui-review/final1223/index.html#case-LargeCognitiveEnAfter)。本期 326 天、首类目标 52,160 球、16,300 道首答。周月年、选柱、手拖、展开、旧记录与恢复分批核实 |
| P11 | 已核 | [外观跨语言](../../../output/i18n-ui-review/close1222/rregular-views/states.json)、[器材重启](../../../output/i18n-ui-review/close1222/rproof-views/states.json)、[球贴及两种球杆末款](../../../output/i18n-ui-review/final1223/index.html#case-EnglishEquipmentLastOptions)。按现有直接选择流程，没有虚构会员锁或确认步骤 |
| P12 | 已核 | [T01–04](../../../output/i18n-ui-review/full1222/actual/lessons.md)和[T09 侧旋档位](../../../output/i18n-ui-review/final1223/index.html#case-MinimumSidespinTable)。图解穿线的共用情况保留 |
| P13 | 已核 | [窄屏风险表和 T10](FIX-1222.md)、[T06](../../../output/i18n-ui-review/final1223/index.html#case-KeyBallNextShot)、[T07](../../../output/i18n-ui-review/final1223/index.html#case-ClusterPlanningCard)、[速查最后五步](../../../output/i18n-ui-review/final1223/index.html#case-QuickReferenceRows)。目录、流程和返回见 X |
| B1 | 修复并复验 | [瞄准教学六入口](../../../output/i18n-ui-review/full1222/actual/teaching.md)、[球感返回](../../../output/i18n-ui-review/final1223/index.html#case-FeelPracticeReturn)与[六列对照](../../../output/i18n-ui-review/final1223/reference.html)。保留非表格区域和原交互 |
| B2 | 已核 | [预测、结果、重打及准度](../../../output/i18n-ui-review/full1222/actual/targets.md)和[31° 即时提示](../../../output/i18n-ui-review/final1223/index.html#case-AccuracyImmediateNotice)。既有保存失败横幅单列 |
| B3 | 已核 | [共享宿主](../../../output/i18n-ui-review/full1222/actual/host.md)、[暂停与继续](../../../output/i18n-ui-review/final1223/index.html#case-TryoutPauseAndResume)、[菜单末项](../../../output/i18n-ui-review/final1223/index.html#case-TryoutMenuLastAction)。第 2/7 杆暂停，只读打点不变，继续至下一杆 |
| B4 | 通过 | [三杆重算](../../../output/i18n-ui-review/final1223/index.html#case-EnglishThreeBallRecompute)、[翻袋多解](../../../output/i18n-ui-review/final1223/index.html#case-EnglishBankPocketSolutions)、[颗星回放](../../../output/i18n-ui-review/final1223/index.html#case-EnglishKickPlayback)。分别核参数、无解、说明末段、解切换和实际击球 |
| B5 | 共用问题留存 | [多球失败明细及恢复](../../../output/i18n-ui-review/final1223/index.html#case-EnglishMultiFailureDetailsAndExit)、[蛇彩失败记录](../../../output/i18n-ui-review/final1223/index.html#case-EnglishSnakeFailureRecordAndExit)、[内置球形边缘](../../../output/i18n-ui-review/final1223/index.html#case-BuiltInSelectionEdges)通过。拍照标球、取消、删除分验。[删除误触](../../../output/i18n-ui-review/final1223/mark.html)未通过 |
| B6 | 通过 | 两球、三球、分离角、K 球和轨迹五组[下一题或换路线](../../../output/i18n-ui-review/final1223/index.html#case-NewPathSkipAndNext3D)。按各页能力核俯视、3D、计数及筛选 |
| B7 | 已核 | [防守、翻袋与解球练习](../../../output/i18n-ui-review/full1222/actual/quiz.md)。区分目标球和母球的库序、首答、评分与重试。共用画面交叉保留 |
| B8 | 已核 | [抬杆、清空重摆与两次出杆](CLOSE-1222.md)，另测[扎杆](../../../output/i18n-ui-review/final1223/index.html#case-EnglishMasseMissHistory)和[跳球](../../../output/i18n-ui-review/final1223/index.html#case-EnglishJumpMissHistory)三次未中、示范与记录。保留早期预测等待超时 |
| B9 | 已核 | [容错角换袋拖球](../../../output/i18n-ui-review/final1223/index.html#case-EnglishPocketChangeAndDrag)、[分离角](../../../output/i18n-ui-review/final1223/index.html#case-EnglishSeparationRails)和[加塞图谱](../../../output/i18n-ui-review/final1223/index.html#case-EnglishSidespinRails)库数与还原。零库的既有入口文案沿用原约定 |
| X | 沿用已验路径 | [三条连续路径](../../../output/i18n-ui-review/full1222/journeys.html)分别保留 19、25、38 对图树。依照用户不重复通过项的要求，本轮只验证变更处和未通过场景。三条整链没有在最后一次构建重跑 |
| Z | 收尾 | [执行清单](../../../output/i18n-ui-review/final1223/checks/runs.tsv)、[原图摘要](../../../output/i18n-ui-review/final1223/checks/attachments.sha256)及下文判定。保留历史失败，发布另验 |

## 本轮改动和保护检查

| 问题 | 原因与范围 | 改动和实测 |
|---|---|---|
| P10-01 | 英文大字下，变化方向和长名共用横排。[原图](../../../output/i18n-ui-review/final1223/screen-views/Access-en-move.png) | [StatisticsDashboard](../../../CuePhys/Features/History/Views/StatisticsDashboard.swift#L127)仅在英文辅助字号下分层。[新版](../../../output/i18n-ui-review/final1223/confirm-views/Access-en-move.png)保留升降、名称与百分比，行可展开 |
| P10-02 | [分类名和百分号](../../../output/i18n-ui-review/final1223/screen-views/Access-en-open.png)断开，[认知题量和误差](../../../output/i18n-ui-review/final1223/accessBase-views/QuizAX-en-open.png)争用横向空间 | [StatisticsDetails](../../../CuePhys/Features/History/Views/StatisticsDetails.swift#L31)的大字英语分支保留展开状态及标签。[分类](../../../output/i18n-ui-review/final1223/confirm-views/Access-en-open.png)显示 96/120 和 80%，[旧摘要](../../../output/i18n-ui-review/final1223/quizAfter-views/QuizAX-en-open.png)保留 13 题、辅助状态未知及均误差 1.0° |
| B1-01 | [左端](../../../output/i18n-ui-review/final1223/chart-views/reading-tail-en-chart-left.png)与[右端](../../../output/i18n-ui-review/final1223/chart-views/reading-tail-en-chart-right.png)分别能读，横滑断言通过，但同一行读不全 | [ContactPointTableView](../../../CuePhys/Features/AngleTraining/Views/ContactPointTableView.swift#L314)从英文独立进入紧凑表。SE 模拟器[表头和两处典型角度](../../../output/i18n-ui-review/final1223/cutRetry-views/Read-en-header.png)、[末行](../../../output/i18n-ui-review/final1223/cutRetry-views/Read-en-row.png)通过。核 320、360、375、402、407、408、430、820 pt |

1. **来源与恢复**　[统计增量](../../../output/i18n-ui-review/final1223/checks/change-candidateB.patch)和[瞄准表增量](../../../output/i18n-ui-review/final1223/checks/aim.patch)都以本轮含未提交状态的输入为起点。三份原件在[冻结文件位置表](../../../output/i18n-ui-review/final1223/input/locations.json)中可按仓内路径定位。只回退本轮增量前应先核当前摘要。更早的三语工作及其他会话变更保留。
2. **统计与认知**　[大字保护对照](../../../output/i18n-ui-review/final1223/protection.html)。49 组内容帧含简体 21、繁体 25、英文对照 3。首次 45 组 RGB 完全一致，4 组差在控力图标边缘，每幅至多 10 个像素，单通道最大差 1。仅对这些差异复核，同版反复渲染也可出现，各组都有完全一致的原帧。[真实导航的 18 组简繁对照](../../../output/i18n-ui-review/final1223/checks/route-resolution.json)中，16 组只差系统时钟，1 组滚动偏移 70 像素，校准后共同内容一致，1 组底栏系统材质有变化。原图和差异保留，不把整组写成全图相同。
3. **瞄准表**　[整页对照](../../../output/i18n-ui-review/final1223/checks/chart-pairs.json)中简、繁各 8 组及 408 pt 起的 3 组英文画面全图 RGB 相同。另有 SE 三代 iOS 17.0 两种中文各 1 组真实导航截图，全图 RGB、126 个标签与位置各自完全相同。[英中逐行核对](../../../output/i18n-ui-review/final1223/checks/chart-geometry.json)确认英文列间最小净距 3.3 pt。英文 320 pt 仅文字换行，360 pt 起的实测档可单行读完整列。更窄宽度保留横滑。
4. **共用项**　[分享选色](../../../output/i18n-ui-review/final1223/theme.html)核对 iPhone 繁体及 iPad 简繁各自稳定后的原图，按下后的过渡色单列。复用已通过的[简中和繁中往返英文、系统回退及输入状态](SEARCH-REGRESSION-1223.md)与 [Release 原结果](FULL-1222.md#z-验收及交付)。当前改动没有改变语言入口、中文参数、卡片默认值、权益、计分公式或求解器。发布配置仍限简中，未重新构建发行包。
5. **球桌依赖**　[35 入口的 TP01–36 判定](../../../output/i18n-ui-review/full1222/a0/surface/tp.tsv)共 1,260 行，属于适用性清单。B1 的入口、标题与可读性按业务检查 TP01、04、07、09、32，继承 TP02、03、08、29 的球桌、方向、图签和数据来源，TP35、36 留原件及恢复依据。静态表没有击球、移球、回放或考核，不适用 TP11、12、18、25、33、34。其余沿用原判定，本轮没有改相机、物理、轨迹、实时计算或公共规范。

## 计数与失败归因

[本轮 32 批运行](../../../output/i18n-ui-review/final1223/checks/new-runs.json)含 1 次测试工具启动故障，6 个方法都没有进入。其后按原选择执行。实际 103 次方法执行中 86 次通过、16 次失败、1 次跳过。83 个方法按设备拆分选色后共 84 项，最终 83 项的对应断言通过，其中 12 项经历失败后补证。唯一仍未通过的是下方 B5-01。此分母包括改前取证与中文保护对照，不等于 84 个已修复问题。共核对 962 份附件，含 562 张图，302 张有可配对的控件树或顺序附件，其他含原生视图离屏绘制、加载连续帧与图示。图像只用于其能证明的内容。

| 分类 | 原有失败或跳过 | 复核 |
|---|---|---|
| P10 的 7 次失败 | 大字下目标在滚动可见区外，首版定位偏移 | 按真实可见区滚动，分别提供三语原版和新版。另保留图标渲染差异 |
| P4、B3、B5 各 1 次 | 原生日期选择器未收起、菜单末项与旧断言不符、练习标签页还未就绪 | 按当前控件及实际选择结果校验，补记、菜单和多球均有后续通过记录 |
| P9 的 2 次失败 | 26.3.1 本地 StoreKit 记录 Code 3，等待恢复结果弹窗失败，留有 [Processing 画面](../../../output/i18n-ui-review/final1223/timed-views/Pro-full-dialog.png) | 26.2 空交易测试环境核到完整弹窗、48 pt 确认按钮及关闭。未将本地场景推及线上恢复 |
| B4 的 2 次失败及 1 次跳过 | 读取横屏目标时混用竖屏全局坐标。纠正后三杆通过。1.4 m/s 时另外五个袋无有效解，保留跳过 | 用原求解器选到 3.6 m/s 可行样例，仅测试副本提供初速度。实点[一库](../../../output/i18n-ui-review/final1223/bank-views/language-bankshot-power-first-en.png)、[两库](../../../output/i18n-ui-review/final1223/bank-views/language-bankshot-second-route-en.png)再[切回](../../../output/i18n-ui-review/final1223/bank-views/language-bankshot-power-wrap-en.png) |
| B1 的 1 次失败 | 上方估角图和下表都包含 d/R、30° 和 Half-ball hit。[失败画面](../../../output/i18n-ui-review/final1223/cutPost-views/reading-tail-en-data-unreachable.png)停在两者之间 | 候选 App 字节保持不变。改以表内独有数值定位，按行高匹配六列并核可见范围 |
| B5 的 1 次失败 | 照片中删除误触 | 见下方场景、技术边界及原始数据 |

[运行警告](../../../output/i18n-ui-review/final1223/checks/runtime-warnings.json)保留 46 条线程优先级提示、1 条视图挂接提示，以及两处图谱和补记各 1 条瞬时布局尺寸警告。带警告批次中可解析的 38,408 个控件框未见负值或非有限尺寸。截图不能排除瞬时问题，未把这些警告算成已消除。

## 共用问题、真机和未测范围

- **B5-01 仍有误触。** [模拟器逐点图](../../../output/i18n-ui-review/final1223/mark.html)和[原始坐标](../../../output/i18n-ui-review/final1223/checks/marker.json)。英文拍照标球时，删除图标框 12 × 12 pt。由中心向右、向上各偏 20 和 21 pt，4 次都落在背景上，3 号球移动且球数保持 2。向左、向下各偏 20 和 21 pt，4 次均删除，剩 1 球。涉及[共用删除入口](../../../CuePhys/Features/BallExtraction/Views/BallExtractionView.swift#L280)和[选择、放球与移除](../../../CuePhys/Features/BallExtraction/ViewModels/BallExtractionViewModel.swift#L130)，不做仅英文的命中规则。简繁没有重复这 8 次点击。没有改动三个语言版本的交互。
- **另记既有问题。** [原复验](FULL-1222.md)和[共用边界](FIX-1222.md#球桌规范及边界)保留繁中 c065 尾词省略、部分图签被线路穿过、键盘按钮兼有提交动作、不足一分钟的统计显示等记录。无本轮新增中文问题的证据。没有为消除记录改中文、改物理或调共享热区。
- **真机与用户反馈。** [iPhone 16 Pro 与 iPad A16](DEVICES-1223.md)已核英文双列、键盘、触点、返回、锁屏恢复和 VoiceOver。iPad 实际并排后应用窗口宽 375 pt。用户在 iPhone 亲手返回累计 6/6，单点与顺序轻扫均听到完整卡名。保留[合成手势直接松手 11/12 和语音采样仅取到短提示](DIAGNOSIS-1223.md)的差异。两台真机均沿用此前验收结果，本次没有新装包、改语言或重跑。新增统计大字与瞄准表验证来自模拟器和原生视图，未在最新代码的真机包复验。
- **不纳入本轮通过数。** 真实 OAuth、账号绑定、购买及生产恢复、清除真实资料、发通知、保存个人照片、外发分享和正式发布均未执行。没有穷举所有字号、机型和系统组合。验收图供用户看效果，尚未取得对本轮新排版的用户确认。

## 工程与归档

- **主工程构建通过。** 在当前工作区以 Xcode 27.1 运行项目的 Debug 构建，目标为 generic/platform=iOS。[构建记录](../../../output/i18n-ui-review/final1223/build-main/1e3f0039e654461398676ac326ec1e5b/evidence/command.log)、[完整日志](../../../output/i18n-ui-review/final1223/build-main/1e3f0039e654461398676ac326ec1e5b/evidence/build.log)、[输入对照](../../../output/i18n-ui-review/final1223/build-main/1e3f0039e654461398676ac326ec1e5b/evidence/result.json)、[签名核验](../../../output/i18n-ui-review/final1223/build-main/1e3f0039e654461398676ac326ec1e5b/evidence/signature.txt)、[二进制摘要](../../../output/i18n-ui-review/final1223/build-main/1e3f0039e654461398676ac326ec1e5b/evidence/compiled.sha256)。5,282 项编译前后无变化。本轮三个文件逐一匹配候选，另有 50 项此前或同时期的工作区变化未计入本次改动。主应用及实时活动扩展随包构建，签名通过严格校验。编译日志仍有其他文件的并发隔离等警告，三个改动文件没有编译警告。未安装或上传。
- **可复核性。** [总核对](../../../output/i18n-ui-review/final1223/checks/completion.json)校验 33 个批次、每次实际执行、962 份附件、六份远端回执、临时工作区和主工程清单。两份增量均通过反向应用预检，没有执行回退。[图册检查](../../../output/i18n-ui-review/final1223/checks/web-initial.json)用 320、390、768、1260 像素宽度检查五页布局，另有[原图直达](../../../output/i18n-ui-review/final1223/checks/web-jump.json)和[本地链接核查](../../../output/i18n-ui-review/final1223/checks/local-links.json)。
- **现场归还。** 两轮临时测试工作目录与主工程临时构建目录由项目生命周期归还，保存结果包和失败原件。三处[隔离工作树](../../../output/i18n-ui-review/final1223/checks/worktree-preserved.json)核对归档后归还，未提交或推送。原有三台在用模拟器保留。本轮本机没有剩余租约。Mac mini 六批完成归档，五批正常归还。scoring 的多球入口曾失败，后在本机补证通过。远端该批[仍保留诊断现场](../../../output/i18n-ui-review/final1223/remote-scoring/cleanup-response.json)，对应模拟器关机且无租约，按原保留期处理。
