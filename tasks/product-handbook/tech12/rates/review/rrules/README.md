# 工程、清单与资产复核候选

qa.focusrrules.1222 独立复核 WORK 4be02e5ea1f5cde2feba。用 kb.load_edition 对照已核 8101d6cfaabb051ba39b 和中间代 d447169535ab99343351。范围为 inventory、engineering、asset 全部及 daily、fps、release、trace.cache。逐条对照两代 show、断言值、条件、例外、来源和补证。185 个原件及片段共 1004 个摘要与本代一致。此次 275 项共 343 条断言均待核，可接受，见 review.json。272 项有补证，26 项需重签，25 项可接受，见 findings.json。T03 补证单列待更新。

- tasks/IMPLEMENTATION-LOG.md 第 39–42、44–52 行分别命中 DR-507、DR-506。旧 120 按 60 有效，主动改选才写回。保留中间方案表盘，撤销全屏磨砂和底部占位。上代暂扣的三项已核，持续实显、热态、整机耗电缺口仍在。
- FirstRunProfileView.swift 第 36–37、86–105、168–172 行允许跳过，选年龄段后需确认才保存该选择。修改不提交。其余身份分支复用上代核实的 LoginView、ProfileView、AuthState 和 AuthService 原文。限制按北京日历与生日判，受保护游客资料不自动转入。只核静态实现。
- docs/00-讨论记录.md 第 105–107 行与 docs/design/CuePhys品牌视觉标准.md 第 3–34、44–52 行支持名称、配色、引导展示和保留原版的决定。四页资料只换背景指当时视觉范围。BrandPresentation.swift 第 17–22、48、96 行先找 JPG 再找 PNG，另查 MP4。AppMetadata.swift 第 10–15 行读包内版本。商标、实包、交易和分发回执仍须另核。R12、R17 保持暂停。
- tasks/test-plans/TP-P8-CuePhys-1.0.md 第 20–21、44–48 行是候选流程和待执行表。T03 和 T04 仅复核计划断言。T04 补证沿用原有分批范围，讨论记录第 13–21 行摘要未变，不推定同包验收。T03 旧 1412 的显示差异保留为历史事实，补证却仍指向旧源码行，暂不列入 findings.json。当前 TrainingDetailView.swift 第 299、442 行和 TrainingSummaryView.swift 第 163、269 行使用 TrainingSuccessRate，StatisticsDetails.swift 第 89 行及 StatisticsInsights.swift 第 26 行同样已改。待主控更新补证与实际验证边界。

仅离线读取和出具候选，未签收、同步、重跑或操作设备、后台。
