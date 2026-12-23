# 244D · 首课进球和总球数

2026-12-16 · G2、T1 · [三语 UI 验收](../UI-ACCEPTANCE.md) · [已有草稿测试](WAVE7.md)

本轮沿首页日程进入初级计划第三阶段第一课，在专项第一杆先记进球 2、总数 15，再删除总数末位。[原有 2/15 画面](../../../output/i18n-20261213/wave14/review-zbp/lesson-input-zh-Hans.png)与本轮诊断包的录入组件、训练模型、训练宿主和内嵌记录页四份源码摘要一致。测试数据库仅在内存中，未触碰用户训练历史。

### 数据与界面

- 编辑到 1 时，2 个进球和输入草稿都保留。汇总沿用最近的有效总数，继续输入 2 得到 12 后才更新。删空、零、进球超过总数，或单组及整课超出整数容量时都要给出当前语言的提示。原有主动增加进球时的上限保留。
- 无效成绩不触发完成、休息或训练写入。键盘收起后再最小化，切换繁中、英文，检查杆号、暂停、进球、总数和错误文字。打开键盘时底部工具栏原本隐藏，未要求键盘跨页面保持焦点。
- 提示沿用历史编辑语言表。界面读取临时草稿，计算与保存只读取有效数量。草稿不进入用户笔记、历史快照、持久化字段或同步载荷。

[独立 Swift 检查](../../../output/i18n-20261213/wave64/244D/score-probe.log)提取实际输入解析和绑定方法，替换界面及授权外壳。固定 2 次成功，遍历 0–1,024 的总数，另核混合十进制数字、整数边界与跨动作合计。[Release 记录](../../../output/local-test-runs/529c890900904a599934a86a9aad04b1/evidence/score-input.json)核对本轮四份应用源文件。后续总览返回与重算改动独立记录。

### 旧版诊断

ZDBZ 的[首次点击](../../../output/i18n-20261213/wave14/review-zdbz/lesson-totalDraft-zh-Hans-tree.txt)虽然令总球数获得焦点，删除后仍是 15。确认后[第一杆实际提交 2/15](../../../output/i18n-20261213/wave14/review-zdbz/lesson-totalConfirm-zh-Hans-tree.txt)，进度正常到第二杆，出现模拟器的通知权限弹窗。此处没有制造出 2/1。只记录操作结果，不能据此判断旧版是否接受非法值。

### 第一轮结果

ZDCA · iPhone 17 Pro、iOS 26.2。[共 11 项](../../../output/i18n-20261213/wave14/review-zdca/tests.json)中 10 项通过。8 项模型通过，包括无效成绩无法完成或保存、总数溢出、加组、休息、结束和官方首课中文快照。两项既有界面用例通过，见[三语切换后的 2/15 与笔记](../../../output/i18n-20261213/wave14/review-zdca/lesson-draft-en.png)、[英文辅助字号提交后](../../../output/i18n-20261213/wave14/review-zdca/lesson-largeResult-en.png)。

新增界面用例在[删除后的总数断言](../../../output/i18n-20261213/wave14/review-zdca/lesson-totalDraft-zh-Hans-tree.txt)失败。与 ZDBZ 一样，点按居中字段后焦点在总数，读值仍为 15，未进入预期的 1。原始包与[15 张图及控件树](../../../output/i18n-20261213/wave14/review-zdca/index.html)保留。1,514 个文件逐个验过，临时宿主已按[备份清单](../../../output/i18n-20261213/wave64/252D/audit-zdca/fleet-plan.json)和[差集核对](../../../output/i18n-20261213/wave64/252D/audit-zdca/fleet-final.log)退役。
