# R01 与 T15 · 现有证据增量

2026-12-22。查询工作版 8101d6cfaabb051ba39b 时两项均显示来源过期，随后直接核对本地原件。只读取文件，未发起测试、登录、购买、注销或审核操作。两项都不能凭历史材料签收。

## R01 的新变化

[12 月 21 日门禁](../../r01/post-fixes.txt)停在 53 → 54。当次 30 变、2 入、1 出现在已过时。本次使用 [原扫描器](../../../../../scripts/verify_v47_ui_baseline.py#L99) 的 current_route_signatures 函数分别与登记表和上次独立候审表对照，[57 份来源](routes.tsv)含在册与退出项。**登记 53 → 当前 55，30 项签名变化、4 入、2 出**。另取 current_write_surface_files 对写盘登记，221 项逐行同序。未运行整套门禁。57 个文件都存在且 SHA-256 与 rates 冻结清单一致，覆盖表、批准与签名未动。

- 上次以来新纳入 [LoginView](../../../../../CuePhys/Features/Profile/Views/LoginView.swift#L44) 的年龄弹层。三个入口分别在 RootView.swift 第 192 行、ProfileView.swift 第 129 行和 SubscriptionView.swift 第 213 行。须分开记录取消返回、满足年龄后继续授权、受限时帮助与退出，以及登录后回到购买页原选择。旧登录图片不再证明当前提示。
- [StatisticsView](../../../../../CuePhys/Features/History/Views/StatisticsView.swift#L56)仍负责 Pro 准入，统计弹层移入 [StatisticsDashboard](../../../../../CuePhys/Features/History/Views/StatisticsDashboard.swift#L173)，点击「全部认知练习记录」打开 AngleHistorySection，工具栏「完成」关闭。[mini5 现场](../../../../../output/stats-insights-20261221/mini5/evidence/tests.log#L303)第 303 行点入、312–314 行核按钮存在、495 行该方法通过，没有点「完成」返回的断言。三个生产文件与当前一致，测试文件已变化。分组取消及关闭返回仍缺。
- 原来新增的 AngleHistorySection 和 ProOffer 仍在扫描内。SubscriptionStatusView 仍由 ProfileView.swift 第 109 行路由，和 StatisticsView 一样，离开扫描范围并不代表入口下线。其余 13 个宿主原状参见[上次清单](../../focus/navigation/REPORT.md)，实际测试按 1413、1414 和本轮独立结果增补。

## 两组可复用的历史证据

[逐行证据](views.tsv)从旧导出记录重新核对 45 对图树的摘要，列出 72 处匹配。source 指向树，原图将 -tree.txt 换为 .png。[输入对照](status.tsv)分别取相应 manifest 和当前文件哈希。以下 UI 生产文件与测试文件均有变化。只能引用对应旧版结果，不代替当前候选、分屏或人工验收。

1. [ZDBD 常规屏](../../../../i18n-20261213/current/WAVE218.md#L21)与 [ZDBI 小屏](../../../../i18n-20261213/current/WAVE224.md#L21)三语各六态。两份 tests.log 第 1575、1576 行分别通过 testMixedNotesAndDurationInAllLanguages。心得日页进补记详情、编辑读回 45 分钟、返回再进、原值重存、日期相同、关闭回当日、再开删除最后一条，三语均回心得空态。UI 没有改值后保存。独立[同身份单测](../../../../../CuePhysTests/TrainingUtilitiesTests.swift#L376)把 30 分钟改成 60 分钟，只有原 ID 一条，ZDBI 日志第 41 行通过。两段不能合称已完成带改值的 UI 往返。
2. [ZDDA](../../../../i18n-20261213/current/WAVE282.md#L37)的 SE 三代 iOS 17 三语最大辅助字号测试，tests.log 第 1090、1674、2258 行通过。九对图树分别核到初始滚轮 60 秒、滚轮 120 秒和确定按钮、关闭后页面 120 秒。另见[五档操作](../../../../../CuePhysUITests/CueLanguageUITests.swift#L230)。不能据此认定后续训练中精讲往返或提醒授权通过。

## T15 候选备注还应纠正什么

对照[原中英文备注](../../../resolution/access/REVIEW.md#L13)与[前次桌面走查](../../access/PILOT.md)，本轮有四处容易认错的入口。英文试点译词仅作对照，建议保留括号内简中定位词。

1. **退出游客模式与退出登录**。1397 的「游客模式 · 点击登录」已换成[昵称或游客模式下的「退出游客模式」](../../../../../CuePhys/Features/Profile/Views/ProfileView.swift#L220)（Exit guest mode）。点该行进入登录。已登录后的「退出登录」在个人页下方。首次引导仍用「暂不登录，先体验」。[年龄面板](../../../../../CuePhys/Features/Profile/Views/LoginView.swift#L332)点取消可退出选择，受限时只有「年龄信息有误」和「继续使用」，不得把纠错联系方式当授权。旧第 2 步不能要求每次都见年龄面板。
2. **有存档的多球入口**。练习 → 走位 → 多球走位。无存档时在「训练量」选「持续练习」再点「开始练习」。[有存档](../../../../../CuePhys/Features/MultiBallPractice/MultiBallPracticeView.swift#L37)会直接回球桌，从[更多 → 训练设置](../../../../../output/product-handbook/tech12/focus/rack/review-rack/all/41D1B79B-E394-4980-83D1-5C24168BCC64.txt#L118)核按钮和选中态。此时[设置页](../../../../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L695)右上角为「重新开始」，只看权益时用「取消」保留本局。普通额度也能进桌，旧稿只核进桌会误判。[持续练习选项](../../../../../CuePhys/Core/Components/BTDailyLimitGate.swift#L170)与普通用户解锁按钮有明确区别。
3. **购买和恢复**。[个人页](../../../../../CuePhys/Features/Profile/Views/ProfileView.swift#L360)按状态显示「永久会员」「Pro 权益」或「订阅管理」。已购或仍在确认时勿重新付款。原号重登后先记录自动识别，再单独记录「恢复购买」结果。原机自动恢复的[沙盒记录](../../../../PRO-1220.md#L138)没有验证该按钮或换机。
4. **删除账号**。[账号安全](../../../../../CuePhys/Features/Profile/Views/ProfileView.swift#L418)只在已登录时展示。先确认测试身份允许永久删除。不要把「数据管理」的清理或退出登录当作注销。英文试点两次均为 Delete account，第二次才是不可逆确认。服务删除与本地记录保留处理分开，见[实现](../../../../../CuePhys/Features/Profile/Views/SettingsView.swift#L737)。

这些内容只供备注修订。游客角度与有条件合并见[离线核查](../offline/REPORT.md)。[T15 验收记录](../../../../test-plans/TP-P8-CuePhys-1.0.md#L44)仍缺独立人员仅凭备注从空安装完成同一签名包全流程。R08 还需可用的审核访问安排与联系人。R17 暂停。
