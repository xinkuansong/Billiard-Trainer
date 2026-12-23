# 三语计分表头与内部版验收

[完整方案](../PLAN-v1.md) · [首课自审](P2-WAVE454.md) · [全库范围与待验](WAVE464.md) · [真人操作与产品选择](HUMAN-ACCEPTANCE.md#真机与本人操作)

## 为什么补验

直线推白球看母球的返回路线，没有进球也能达标。上批改为按成功次数显示后，[英文原图](../../../output/i18n-20261213/wave14/review-zdgw/stroke-return-score-en.png)中的 Success 末字母单独折行。三语文字与计数断言通过，仍然属于排版缺陷。

[计分网格](../../../CuePhys/Core/Components/BTSetInputGrid.swift)紧凑表头保留 Success，单行最多缩小两成。英文成功率列用 Rate，读屏与辅助字号卡片保留 Success rate。简繁中沿用「成功率」。未修改单元格宽度、行高、键盘、组序、记录值或统计方法。计分规则见[往返球](WAVE462.md)。

[回归断言](../../../CuePhysUITests/CueLanguageUITests.swift)对照同一行 Total 的高度检查两列，并核对真实输入框、总览标签和原始截图。旧版英文控件高 28.7 pt，常规单行 14.3 pt。单行高度断言仍需配合原图观察是否裁掉字母。

[静态检查](../../../output/i18n-20261213/wave64/466D/display.log)逐条复核包含 Rate 的新分支，554 个文件、753 处显示调用，无未分派或未审核项。[离线回归](../../../output/i18n-20261213/wave64/466D/combined.log)337 项通过。

## 原生复验与版本边界

[三语原图](../../../output/i18n-20261213/wave14/review-zdgy/index.html)与[跨批 13 张对照](../../../output/i18n-20261213/wave64/466D/compare.html#score)来自模拟器，未重绘。iPhone 17 Pro、iOS 26.2、默认字号、深色外观。英文 Success 高 14.0 pt，Total 与 Rate 高 14.3 pt，三列均单行。英文辅助标签保持 Success rate。简繁表头均为「成功」。隔离测试入口仍能看到原始训练名称「直线推白球」。本批未用这些截图证明新建课或旧快照标题已翻译，原始名称保留规则另验。

[最新两项测试](../../../output/i18n-20261213/wave14/review-zdgy/tests.json)和[Release](../../../output/i18n-20261213/wave64/466D/paired.log)来自同一份 a6d6500a913b 输入。XCTest 核对直线往返、普通进球和未知历史单位的错误提示，XCUITest 检查三语实际录入框与表头。主包与实时活动扩展继续简中，内部资源为 0。5,161 项输入和 1,013 份 Swift 文件核对一致。

[跨批汇总](../../../output/i18n-20261213/wave64/466D/refresh.log)中 ZDGS、ZDGT、ZDGU、ZDGV、ZDGW、ZDGY 六批执行 22 项次，均通过。前两处视觉缺陷分别保留原图及修复后结果。[界面索引](../../../output/i18n-20261213/evidence.html)共收录 1,009 条记录、219 份输入快照。按用例和设备等条件去重，458 组中最近通过 455 组。剩余 3 组见[同机型复测](WAVE444.md)。此数不代表同一个安装包的通过率或发布进度。

[内容清单](../../../output/i18n-20261213/wave64/466D/current/content.tsv)和[模块范围](../../../output/i18n-20261213/wave64/466D/current/matrix.tsv)分别记录译稿和局部测试。当前建议英文与繁中留在内部版。下一步在同一候选包补齐受限机型和授权范围内的账号、升级、会员与真机系统体验。[本人操作与产品决定](HUMAN-ACCEPTANCE.md#真机与本人操作)独立保留。AI 术语自审已取代真人试读前置要求。
