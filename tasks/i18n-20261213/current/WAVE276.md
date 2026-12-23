# 276A–D · 首课休息时长和训练选项

2026-12-16 · T1、G2 · [设置与统计](WAVE274.md) · [人工实听](HUMAN-ACCEPTANCE.md) · [P15 页面卡](../../table-page-adaptation/P15-CONTENT.md)

[初版记录页](../../../output/i18n-20261213/wave64/276D/before/DrillRecordView.swift)直接拼接 s，滚轮五档分别手写。原先[英语控件树](../../../output/i18n-20261213/wave14/review-zdbs/lesson-staleTop-en-tree.txt)的底层页面给出 60s，计时和成功率按钮高 17 pt，球台示意按钮高 18 pt。该次截图前景是精讲弹层，仅据其树定位问题。三语旧值与尺寸见[逐项清单](../../../output/i18n-20261213/wave64/276D/baseline-before.tsv)。

[训练记录页](../../../CuePhys/Features/Training/Views/DrillRecordView.swift)统一用现有秒数词条生成当前时长和全部选项。英语展示完整的 seconds，简繁中用秒。保留默认 60 和 30、45、60、90、120 五个整秒选项，仍直接绑定本次训练的 restDuration。普通字号弹层给滚轮和确认键留 360 pt，辅助字号保留大弹层。计时、成功率开关和球台示意展开按钮均保留原字号和行为，补足矩形命中范围。未改成绩、计时源、休息到期行为、播放控制或球桌资源。

## 验证范围

[测试入口](../../../CuePhysUITests/CueLanguageUITests.swift)为首页日程首课进入专项的第 1 杆。选到 120 后确认，核对返回值。默认字号下从上下缘分别关闭和恢复两组开关，要求实际列同步消失和恢复，收起、打开球台示意后复核回放按钮及杆号。英语最大辅助字号的逐行布局不使用横排表头，核对开关状态和滚轮。另验简中总数改错后切语纠正。[ZDCN](../../../output/i18n-20261213/wave14/remote-zdcn/evidence/lifecycle.log)编译通过，因远端模拟器名额已满而未执行，不列为测试通过或产品失败。

[本机 Debug 记录](../../../output/local-test-runs/829e2f3d8018468ebd8f2e01ede695cb/evidence/command.log)显示测试构建通过，[包内资源](../../../output/local-test-runs/829e2f3d8018468ebd8f2e01ede695cb/evidence/bundle.json)已核验。用户保留的 iPhone 18 Pro 占用临时设备名额，本机没有启动 UI 测试。保留现有模拟器和数据，远端使用相同五个关键文件重新排队。

[不签名 Release](../../../output/local-test-runs/f7b5704fd3134f52b55ab470d7a0c802/evidence/build.log)独立构建成功。[四个源码摘要](../../../output/local-test-runs/f7b5704fd3134f52b55ab470d7a0c802/evidence/verified-files.json)与远端 ZDCN 快照对应文件相符。[主包与扩展](../../../output/local-test-runs/f7b5704fd3134f52b55ab470d7a0c802/evidence/language.json)维持简中，未包含试点译稿，704 图合计 152,411,432 字节。没有向发布渠道上传。

## iPhone SE 第三代，iOS 17.0

[ZDCP 原图](../../../output/i18n-20261213/wave14/review-zdcp/index.html)及[原始结果](../../../output/i18n-20261213/wave14/review-zdcp/summary.json)。9a33255ad7，5 项中 3 项通过。简中默认字号、英语最大辅助字号、跨语言改分通过。三语弹层默认值为 60 秒。英语连续拨动到 45 seconds 后，XCTest 未能取得下一次操作所需的可选值。繁中在回到 60 秒时读到了空字符串。保留两次原始失败，不能凭单张滚轮图确认后续档位。

[复验步骤](../../../CuePhysUITests/CueLanguageUITests.swift)从 60 依次选择 45、30、60、90、120 秒。每次都等待选中值稳定，实点确认，在训练页核对本次提交的秒数，重开后再核上一档。仍使用原生滚轮。此操作覆盖分次确认，尚不能说明快速连续拨动能否稳定返回每一档的辅助值。

[英文大字滚轮](../../../output/i18n-20261213/wave14/review-zdcp/lesson-restLongest-large-en.png)显示完整的 120 seconds。[返回原图](../../../output/i18n-20261213/wave14/review-zdcp/lesson-restUpdated-large-en.png)数字与单位分两行，单词完整。按[控件树](../../../output/i18n-20261213/wave14/review-zdcp/lesson-restUpdated-large-en-tree.txt)计算，滚动区域从 y=150.5 pt 开始，标题底边 134.5 pt，时长顶边 142.5 pt。编辑键可点，原图未覆盖整行。弹层自绘标题高 20.5 pt，确认键高 52 pt，两者都没有随辅助字号增高，后续按[大字与切语恢复](WAVE280.md)复查。

## iPhone 17 Pro，iOS 26.2

ZDCQ · 9a33255ad7 · 402 pt。[7 项原始断言通过](../../../output/i18n-20261213/wave14/review-zdcq/summary.json)，含本批训练 5 项、设置与统计 2 项。[44 对截图和控件树](../../../output/i18n-20261213/wave14/review-zdcq/index.html)，其中 19 对反映训练选项。简繁英默认字号和英语最大辅助字号的时长从 60 调整到 120 后确认。默认字号的[9 个开关与示意按钮](../../../output/i18n-20261213/wave64/276D/zdcq-rest.tsv)宽度至少 75.7 pt，高度至少 44 pt。实际关闭和恢复对应列，展开示意后均可看到回放。大字英文的标题、数值和编辑键可同屏，弹层固定字号沿用小屏发现，另复验。

**改分通过的范围仅含分数、暂停和杆号。** 对照两机原始记录发现，切语过程用时超过完成行显示的每组时长。复验改为同时读回该组的 m:ss，见[计时和开关](WAVE280.md)。本批成功数不能用来证明计时起点得到保留。

## 小屏同路径复验

ZDCR · d5e9f973dd · SE 第三代，iOS 17.0。[英语和繁中 2/2 通过](../../../output/i18n-20261213/wave14/review-zdcr/summary.json)。本次调整测试与测试规则，未改产品代码。[10 对原图与树](../../../output/i18n-20261213/wave14/review-zdcr/index.html)覆盖选中值、提交后回显、恢复两列和球台示意。英语 120 与 seconds 上下两行，繁中「120秒」单行，均与编辑键分开。[9 个默认字号按钮](../../../output/i18n-20261213/wave64/276D/zdcr-rest.tsv)由 ZDCP 简中及 ZDCR 繁中、英语取得，宽度至少 77.5 pt，高度至少 44 pt。两次原始失败继续保留。该项未覆盖最小化后的开关状态。
