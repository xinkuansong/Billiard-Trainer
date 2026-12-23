# 训练总结、查看历史与帮助

2026-12-18 · iPhone 17 Pro Max 模拟器，iOS 26.2 · [原生截图与控件树](../../../output/i18n-20261213/wave14/review-zdhv/index.html) · [11 项实测](../../../output/i18n-20261213/wave14/review-zdhv/tests.json)

## 三语核对

同一安装包完成 3 项事务测试和 8 项界面测试，全部通过，零跳过。以下每条路径都从正式首课录入 2/15、动作笔记「慢 slow」和整课心得「session note」。[六组结果对照](../../../output/i18n-20261213/wave64/520D/routes2.log)都只出现一条训练记录，详情可读 2/15、专项合计 2/105 和两处原始输入。

| 语言 | 未保存或写入失败后 | 分享预览返回，已经保存 |
|---|---|---|
| 简中 | [保存并查看历史](../../../output/i18n-20261213/wave14/review-zdhv/index.html#m3) | [查看历史记录](../../../output/i18n-20261213/wave14/review-zdhv/index.html#m6) |
| 繁中 | [儲存並查看紀錄](../../../output/i18n-20261213/wave14/review-zdhv/index.html#m4) | [查看歷史紀錄](../../../output/i18n-20261213/wave14/review-zdhv/index.html#m7) |
| 英文 | [Save and view history](../../../output/i18n-20261213/wave14/review-zdhv/index.html#m5) | [View history](../../../output/i18n-20261213/wave14/review-zdhv/index.html#m8) |

- 第一次写入注入错误。关闭提醒后仍在总结页，成绩和笔记保留，可以重试。重新提交成功后才进入历史。另测事务回滚、竞争写入时保留未保存总结，跨午夜仍定位到提交日期。
- 分享前完成保存。改用圆角字体和深紫配色，再点返回。总结页显示「完成」和查看历史入口，按钮均在主窗口内，整组操作有序排列，最小点击尺寸 44 pt。六张对应的深色原图中，历史操作均完整显示。没有保存到相册或外发。
- [动作名称读取逻辑](../../../CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift#L448)在保存前使用当前语言。失败重试时英文仍为 Half-Table Straight Shots。保存成功后总结页和历史按中文快照显示「半台直线球」。未改写原名。[P0](HUMAN-ACCEPTANCE.md#需要产品决定的事项)仍需决定新记录是否另存多语快照。
- [游客记录](../../../output/i18n-20261213/wave14/review-zdhv/index.html#m9)与[模拟登录恢复](../../../output/i18n-20261213/wave14/review-zdhv/index.html#m10)均按三语进入数据管理。前者仅保存在本机，不显示云同步开关。后者有同步入口。没有使用真实身份或同步资料。

## 版本与证据

[输入核对](../../../output/i18n-20261213/wave64/520D/checked.log)中，ZDHV 与[简中 Release](../../../output/i18n-20261213/wave64/514D/paired.log)的 5,161 个文件仅两份 UI 测试源码不同，编译配置不同。英繁各 4,175 个界面键、3,988 个教学字段，174 份资源和 704 张原图的摘要相符。[教学资源检查](../../../output/i18n-20261213/wave64/520D/catalog.log)涵盖 74 个动作、12 个计划、92 张初始图和 612 张逐杆图。三语共用原图。

首次回传连接中断，沿原任务续传。已核验 [1,755 个文件、84 张截图与 84 份控件树](../../../output/i18n-20261213/wave64/520D/zdhv-review.log)及[测试前后应用摘要](../../../output/i18n-20261213/wave64/520D/same-build.json)。[原件保留，临时构建已归还](../../../output/i18n-20261213/wave14/complete-zdhv.log)。本批未包含后续训练首页留白调整。iPhone 17 Pro、iOS 26.2 两条[原始失败](WAVE468.md#两项失败如何处理)仍按原机型单列。[同机型名额已满](../../../output/i18n-20261213/wave64/520D/eligibility.log)，未占用受保护设备或失败现场。
