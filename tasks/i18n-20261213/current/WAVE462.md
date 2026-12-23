# 直线推白球 · 计分依据

[动作标准](../../../CuePhys/Resources/Drills/fundamentals/drill_c022.json)要求母球沿原线返回，球形 A 五组，球形 B 两组，每组 15 次。两次练习里，沿原路经过起点的一次合格，偏离后停在附近的一次不合格。即使没有进球也应记一次成功。详见[术语和判定依据](P2-WAVE312.md)。

[修改前原图](../../../output/i18n-20261213/wave14/review-zddz/lesson-position-drill_c022-before.png)的 Made 和[读屏标签](../../../output/i18n-20261213/wave14/review-zddz/lesson-position-drill_c022-before-tree.txt)中的 shots made 容易引导按进袋计数。现在只在 c022 的训练总览和单项练习中按成功计数。表头使用「成功」或 Success，累计值与录入标签使用同一含义。每次击球仍计为一球，成绩、历史快照、表格总数及其它动作的计量保持原样。未改变历史编辑器的旧记录用语。

## 输入错误与普通动作对照

[原始计分代码的 Swift 检查](../../../output/i18n-20261213/wave64/462D/grid.log)逐语核对。2/1 在简中直线往返课提示「成功数不能大于总数（1）」，普通进球和未知历史单位仍提示「进球数不能大于总数（1）」。繁中和英文提示原本已经使用成功次数。该提示补丁晚于 ZDGW 的冻结点，[差异](../../../output/i18n-20261213/wave64/464D/freeze.log)只涉及计分网格及其单元测试。该项单独记录，不能把较早的 UI 验收当作新错误提示的原生验收。

[ZDGW 原图](../../../output/i18n-20261213/wave14/review-zdgw/index.html)与单元结果共 4/4 通过。三语计分栏均已改为成功次数，保留目标 105 球和原始动作名快照。英文 Success 的最后一个 s 折行。控件树中 Success 与 Success rate 高度均为 28.7 pt，Total 为 14.3 pt。登记为视觉不通过，另查表头宽度。
