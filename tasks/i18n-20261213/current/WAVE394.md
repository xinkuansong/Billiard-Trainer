# 两球练习重试与角度预测、球理正文补验

2026-12-17 · [完整方案](../PLAN-v1.md) · [人工验收](HUMAN-ACCEPTANCE.md) · [此前证据](WAVE358.md)

## 运行范围

- 第一批[两球练习测试](../../../CuePhysUITests/TwoBallPracticeUITests.swift)补测简中首页进入、下一题和总结，另在固定题上分别以三语做首次提交、明细、重试和再次提交。沿用 2D 自由走位，关闭击球动画。对照 ZB 和 ZO 的五份页面源码，变化集中于 TwoBallPracticeView.swift。保留 ZB 的旧失败和 ZO 的旧版结果。
- 第二批[角度预测](../../../CuePhysUITests/CueLanguageUITests.swift)从剩一题开始，检查提交后保留答案、额度归零、重进满额。[球理](../../../CuePhysUITests/V30W0TheoryIndexUITests.swift)从练习首页进入 T08，经文字链接前往 T10，读出带目标页名的说明后返回 T08，再逐层退出。另跑两球首答 100 分、重试 50 分的[异分单测](../../../CuePhysTests/TwoBallPracticeTests.swift#L650)。三语同一杆的分数相同，不能据此区分重试计分和首答计分。
- [快照对照](../../../output/i18n-20261213/wave64/396D/freeze.log)与[按文件比对](../../../output/i18n-20261213/wave64/396D/source.tsv)分别记录 ZB、ZO、本次两批和工作区。两批各 4,983 项，差异只有角度预测与球理的 UI 测试文件。两批均请求 iPhone SE 第三代、iOS 17.0。只用测试资料与模拟权益，未操作商店。
- 设备为 iPhone SE 第三代、iOS 17.0 模拟器，默认字号。两批均在 Mac mini 受管队列运行。原件按文件摘要复核，另用副本导出附件。每张图与控件树按测试方法匹配。[原包一](../../../output/i18n-20261213/wave14/remote-zdfo/evidence/tests.xcresult) · [原包二](../../../output/i18n-20261213/wave14/remote-zdfp/evidence/tests.xcresult)

## 实际结果

| 批次 | 测试与证据 | 独立复核 |
|---|---|---|
| 394D | [2/2，191 个文件](../../../output/i18n-20261213/wave64/394D/collect.log) · [23 张原图](../../../output/i18n-20261213/wave14/review-zdfo/index.html) | 三语各六态，另有简中完整入口五态。首答、上杆与再答均为 86.1。题目与会话在各语言内保持不变，首答次数为 0 → 1 → 1 → 1。发现分数压球。 |
| 396D | [7/7，195 个文件](../../../output/i18n-20261213/wave64/396D/zdfp-review.log) · [27 张原图](../../../output/i18n-20261213/wave14/review-zdfp/index.html) | 三语各三态额度、六态正文互链和返回。另用不同分数验证首答 100、重试 50、本题均分 75。发现重进时的无效提示和练习卡标题省略。 |

[三语逐杆状态](../../../output/i18n-20261213/wave14/review-zdfo/scores.tsv)中原始分为 86.07523642952751。英文左侧可见 Retry，辅助名称 Try again。左侧入口能打开明细，逐段核对角度、球距、出杆空间和总分。台面分数另验。角度预测给定 47.6°、输入 45°，结果取整为 48° 和误差 3°，平均值显示 2.6°。末题免费额度从 1 到 0，当前答案保留，重进显示每日 20 题。球理从风险页进入安全球，再用带页名的说明回到新一层风险页，依次返回安全球、原风险页、练习。仅覆盖两条定向链接。截图中简中部分返回键带系统「返回」，未将控件树的页面名当成可见文字。

## 原生画面暴露的缺口

- [英文分数](../../../output/i18n-20261213/wave14/review-zdfo/language-twoBall-free-en-result.png)与 4 号球相交。9 个状态按图和控件树交叉核对，在原图 x 784–795、y 258–271 像素的小区域内，[每张都有 60–76 个紫色像素落在分数标签框内](../../../output/i18n-20261213/wave64/398D/before-pixels.log)。旧图未采球心，按相机默认值计算的净距仅为估算。
- [重进角度预测](../../../output/i18n-20261213/wave14/review-zdfp/language-quiz-limit-en-reopened.png)已无答题按钮，下方仍引导答题。三语皆有。回到练习时，[简中](../../../output/i18n-20261213/wave14/review-zdfp/language-theory-nav-zh-Hans-back-practice.png)和[繁中](../../../output/i18n-20261213/wave14/review-zdfp/language-theory-nav-zh-Hant-back-practice.png)的风险页标题共八字，控件树返回全文，屏幕只给了一行 20.5 pt。英文返回画面中该标题在屏幕下方，需滚入再核。
- [修复与复测](WAVE400.md)按实际快照另记。原来的自动化结果和图像问题均保留。

## 球桌局部项目

沿用[两球页面检查表](../../table-page-adaptation/TWO-BALL-PRACTICE-CHECKLIST-20261025.md)的完整判定。本轮 TP07、09、24 继承原布局与状态，分开核对简短可见标签、辅助名称、命中范围及计分信息。TP13、16、25、26 按业务调整，核对无动画下的显式提交、正式 2D 模式、原题重试与首答计数。TP35、36 继承分项留证，真机朗读、3D 视角、不同球形和用户体验另验。未调整击球物理、额限、界面文案或共用球桌约定。
