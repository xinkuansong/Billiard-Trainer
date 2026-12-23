# 256D · 改分落库与总结页查看历史

2026-12-16 · T1、T3、H1 · ZDCH · 8784141bd9 · iPhone 17 Pro 模拟器，iOS 26.2 · [8 项通过](../../../output/i18n-20261213/wave14/review-zdch/tests.json) · [29 张原图及控件树](../../../output/i18n-20261213/wave14/review-zdch/index.html)

## 首课数据

[两条首课模型测试](../../../CuePhysTests/CueLanguageTests.swift)从真实课程生成隔离日程。两次最小化分别覆盖计时中与暂停。普通输入和修改总数的测试分别运行。

| 第一次输入 | 查看历史前 | 历史编辑后重新读出 |
|---|---|---|
| 2/15 | 动作合计 2/105，整课 2/155 | 第一杆 4/15，动作 4/105，整课 4/155 |
| 从 2/15 删到 2/1 | 校验失败，数据库记录数为 0。用全角 １２ 补齐后第一杆 2/12，动作 2/102，整课 2/152 | 第一杆 4/12，动作 4/102，整课 4/152 |

两次保存后新上下文各读出一条记录。尝试将进球数改为总数加一，编辑被拒，原成绩保留。再改为 4 并重开，编码并解码同步对象，核对 12 组、中文「球」、原动作名「定杆停点」、原心得「慢 slow」、顺序及计划快照。该检查使用内存数据库与本地编码，没有请求生产同步。另有三项[事务测试](../../../CuePhysTests/V54TrainingTransactionTests.swift)，覆盖失败回滚后重试、午夜后查看正确日期和两个提交相互冲突。

## 总结页实点

本组界面使用原有 2/15 和混合笔记，2/12 的训练页实操见[前一组证据](WAVE252.md)。每种语言选择一条不同路径。

| 语言 | 操作 | 历史详情 |
|---|---|---|
| 简中 | [保存并查看历史](../../../output/i18n-20261213/wave14/review-zdch/lesson-summary-direct-zh-Hans.png) | [一条记录](../../../output/i18n-20261213/wave14/review-zdch/lesson-detail-direct-zh-Hans.png) |
| 英语 | [第一次保存失败](../../../output/i18n-20261213/wave14/review-zdch/lesson-summaryFailure-en.png)，关闭提示[留在总结页](../../../output/i18n-20261213/wave14/review-zdch/lesson-summaryRetry-en.png)，再次点击成功 | [一条记录](../../../output/i18n-20261213/wave14/review-zdch/lesson-detail-retry-en.png) |
| 繁中 | [分享预览](../../../output/i18n-20261213/wave14/review-zdch/lesson-summaryPreview-zh-Hant.png)保存后返回，原按钮变为[查看歷史紀錄](../../../output/i18n-20261213/wave14/review-zdch/lesson-summarySaved-zh-Hant.png)，直接打开历史 | [一条记录](../../../output/i18n-20261213/wave14/review-zdch/lesson-detail-preview-zh-Hant.png) |

[三次到达与详情独立核对](../../../output/i18n-20261213/wave64/256D/history.log)。预览未实际分享、未保存到个人相册，英文失败由测试环境注入。未混用真实账号和用户历史。
