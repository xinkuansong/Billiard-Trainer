# 统计、历史和外部链接

2026-12-16 · [验收条件](../PLAN-v1.md#7-验收与停止条件) · [人工验收](HUMAN-ACCEPTANCE.md) · [上一批](WAVE196.md) · [批次追踪](../../../output/i18n-20261213/wave64/206D/current/matrix.tsv)

[三语原生对照 · 18 张图和控件树](../../../output/i18n-20261213/wave14/review-206.html) · [15 项实际执行记录](../../../output/i18n-20261213/wave64/206D/events.tsv)

## H2 统计与历史

[基本功计划](../../../CuePhys/Resources/Plans/plan_beginner.json)与[术语表](../TERMS.md)都使用“基本功”。简中动态分类名曾误写为“基础功训练”，原生详情断言也重复了错字。现统一为“基本功训练”。[记录详情](../../../CuePhys/Features/History/Views/TrainingDetailView.swift)的页标题取分类，动作名和球形名仍读原快照。保留账号隔离、原笔记、原计量与计分，不迁移旧记录。

[新增用例](../../../CuePhysTests/TrainingAnalyticsReadTests.swift)通过内存 SwiftData 库和原统计读取路径验证滚动一个月的边界。上海时区 2024 年 3 月 31 日查看，起点是 2 月 29 日零点，前一秒在上期。4 月 1 日零点不计入。补记按 3 月 10 日计，写入时间设在区间外。预期三次动作练习 33 分钟，补记 9 分钟，认知 7 分钟，共 49 分钟、4 天。工具 42 分钟只单列。周柱为 18、9、0、0、22 分钟。分类成功率相同时仍按原分类先后排列，英文按分母区分 rack、balls、attempts。免费记录可见期另用相同基准日，检查 2 月 1 日零点及前一秒，会员两边均可查看。

[ZDAG 原生结果](../../../output/i18n-20261213/wave14/review-zdag/tests.json) · [24 对截图和控件树](../../../output/i18n-20261213/wave14/review-zdag/index.html) · [逐项读数](../../../output/i18n-20261213/wave64/206D/stats.txt)

iPhone 17 Pro 模拟器、iOS 26.2、快照 d6a56cb6，3 个单元用例与 4 个界面用例全过，零跳过。跨闰月和 60 天边界使用上述固定日期的单测。界面使用同一套测试数据分别启动三语，周、月、年是滚动区间。三语均显示 1、2、3 天，10、21、34 分钟，1、2、3 组。工具使用 2,164 分钟单列。周分类成功率 6/10，独立的已保存模板详情为 8/10，原副标题“1 个动作”、原名称“赛前热身”及“半台直线球”均未替换。界面用例使用模拟会员，未验证真实会员账号。

[英文月统计](../../../output/i18n-20261213/wave14/review-zdag/language-stats-month-en.png)的时长变化显示“+0.3 hr (+0%)”。三语沿用[原统计规则](../../../CuePhys/Features/History/ViewModels/StatisticsViewModel.swift)，前一期为零时，变化百分比字段返回零。该值不能表示实际增长率。尚需决定此时是否仅显示时长差，未改公式。

12 月 16 日补核。[三语原图和控件树](../../../output/i18n-20261213/wave64/226D/zero.html) · [9 对原件摘要](../../../output/i18n-20261213/wave64/226D/zero.tsv)。沿用 ZDAG，未重复启动模拟器。时长卡片分别显示增加 0.2、0.3、0.6 小时和 +0%。[统计口径](../../../CuePhys/Data/Services/TrainingStatisticsProjection.swift)按左闭右开统计前期，[视图](../../../CuePhys/Features/History/Views/StatisticsView.swift)直接输出返回的百分比。建议按上期分母是否为零决定是否显示百分比，避免误隐藏两期相等时的真实 0%。该项列入[产品决定](HUMAN-ACCEPTANCE.md#需要产品决定的事项)，未更改统计规则。

## E3 同一文档的入口与实际语言

在登录、会员、关于页对照同一份协议，统一用“用户协议”“使用者條款”和“User Agreement”，中文登录链接沿用书名号。隐私链接沿用各语言原名。没有改地址、登录同意逻辑或购买流程。

| 公开页面 | 简中请求 | 繁中请求 | 英文请求 |
|---|---|---|---|
| [CuePhys 用户协议](https://youbilliards.com/legal/cuephys-terms/) | 简中 | 简中 | 简中 |
| [CuePhys 隐私政策](https://youbilliards.com/legal/cuephys-privacy/) | 简中 | 简中 | 简中 |
| [官网联系与支持](https://youbilliards.com/support/) | 简中 | 简中 | 简中 |

[逐次返回与正文摘要](../../../output/i18n-20261213/wave64/206D/public-links.tsv)记录 9 次 HTTP 200。分别用 zh-Hans、zh-Hant 和 en 请求，再用浏览器加载，核对地址、页面标题、正文和联系邮箱。每个地址下三份 HTML 逐字节相同，页面语言声明均为 zh-CN，浏览器渲染后正文也一致。只代表本次网络与版本。外部繁中、英文内容待补，网页和生产配置均未修改。

关于页反馈直接请求邮件客户端，官网支持页仅用来核实邮箱。[本地邮件核对](../../../output/i18n-20261213/wave64/206D/mail.log)提取原函数，使用样本系统与版本信息，以返回 URL 替代打开操作。三语收件人均为 contact@youbilliards.com，解码后的主题、设备、版本、换行符合预期。未发信。真机浏览器跳转和返回、没有邮件客户端时的反馈以及实际客服响应语言另验。

[ZDAH 原生结果](../../../output/i18n-20261213/wave14/review-zdah/tests.json) · [小屏原图](../../../output/i18n-20261213/wave14/review-zdah/index.html) · [链接尺寸与间距](../../../output/i18n-20261213/wave64/206D/geometry.log)

iPhone SE 第三代模拟器、iOS 17.0、快照 4e08e80a，2 个单元用例与 6 个界面用例全过，零跳过。三处入口分别核对名称。登录页的 5 组同名附件按同一测试内的时间戳配对，核对登录选项和链接，保留原始附件名。简中登录用辅助大字号，英语和繁中各测模拟微信有无两态。会员页简中和繁中常规字号下两条链接各高 44 pt，距底部按钮分别 100 和 94 pt。英文辅助大字号下改为上下两行，各高 53 pt，底部间隔 39 pt。价格取本地 StoreKit 测试，按钮显示解锁操作和价格，一次性购买信息另见方案卡与完整辅助标签。未向商店发起实际购买或使用真实身份。

## P1 英文页面中文线索

[检索截图和控件树](../../../output/i18n-20261213/english-labels.html)可按控件名、机型和具体文字检索，展开查看截图及控件树行号。[生成工具](english_labels.py)读取已核验的批次回执，校验登记的图和树摘要。只取文件名以 `-en.png` 结尾的已登记截图，按同名画面、机型和系统版本取时间最近的一份。命中说明坐标与文字，不能单凭坐标判断可见、遮挡或实际朗读。无文字节点的图片仍需人工复核。旧证据保留在[历次测试](../../../output/i18n-20261213/evidence.html)。

| 样例 | 处理 |
|---|---|
| `trainingDetail.sourceBreadcrumb` | 查看已保存记录时来源课名、动作名保留原快照。周围的操作说明按当前语言。 |
| `trainingSummary.itemNote` | 测试输入包含“慢 slow”，保留原文，检查提示和输入值是否分开。 |
| `drillPicker.row.drill_c009` | 非首课内容仍会显示简中和回退提示，留在待译审项。 |
| `lesson-missingShot4` | 只用于核对缺包回退，同一动作正常版本须单独比对。 |
| `proBadge` | 早期截图含简中提示，现有组件取语言表。旧画面不证明当前版本的真机朗读。 |

## 证据范围

[输入摘要核对](../../../output/i18n-20261213/wave64/206D/versions.log)区分两个 Debug 快照与本机工作区。第一批在 ZDAD 基础上更新 4 个文件，第二批再更新 5 个文件，合计涉及 8 个不同文件。两批实包均有 704 张共用精讲图，主包与扩展每个目标语各 4,164 个界面键。见 [ZDAG](../../../output/i18n-20261213/wave14/bundle-zdag.json) 和 [ZDAH](../../../output/i18n-20261213/wave14/bundle-zdah.json)。未将不同快照合报为同一版全量验收。

[工作区 Release 模拟器构建](../../../output/i18n-20261213/wave64/206D/release.log)未签名，主程序和扩展保持简中，未带入试点文件，含 704 张共用底图与 74 张缩略图。[两条 URL](../../../output/local-test-runs/7d49055ecf854878a13c8c24afcb51f1/evidence/links.json)与公开网页核对一致。[离线检查](../../../output/i18n-20261213/wave64/206D/offline-final.log)共 145 项通过。两个远端任务已核对结果包并归还构建目录，见 [ZDAG 回执](../../../output/i18n-20261213/wave14/remote-zdag/cleanup-receipt.json)、[ZDAH 回执](../../../output/i18n-20261213/wave14/remote-zdah/cleanup-receipt.json)。[对照页检查](../../../output/i18n-20261213/wave64/206D/review-test.log)及[英文线索检查](../../../output/i18n-20261213/wave64/206D/label-final.log)仅验证离线索引。
