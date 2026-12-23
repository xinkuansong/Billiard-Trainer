# 最大辅助字号下的筛选菜单

2026-12-17 · D2 动作库、A1 练习首页 · [验收要求](../UI-ACCEPTANCE.md) · [真机实听](HUMAN-ACCEPTANCE.md)

## 操作通过仍有文字被裁掉

[ZDFK 首轮三语 15 对原图与树](../../../output/i18n-20261213/wave14/review-zdfk/index.html) · [逐项结果](../../../output/i18n-20261213/wave14/review-zdfk/tests.json)。快照 9712c61aef6f，仅比[分享卡复验](WAVE376.md)多一份动作库测试文件。SE 3 模拟器、iOS 17.0，375 × 667 pt，浅色竖屏，系统最大辅助字号。内存资料和隔离游客。

三语先选入门、9 球，再选规则流程，按钮计数为 2（仅球种和类型）。[空列表](../../../output/i18n-20261213/wave64/380D/zdfk-empty.png)里点文字按钮清除筛选，回到全部等级，首张卡重新出现。3/3 操作通过，0 跳过。视觉复核退回。

[首次展开](../../../output/i18n-20261213/wave64/380D/zdfk-game.png)英文 Game 标题在 y = −81.8 pt，All 在 −24 pt。[已选球种后](../../../output/i18n-20261213/wave64/380D/zdfk-type.png)英文菜单下边界 657 pt，Rules and play 到 763 pt，Clear filters 从 763 pt 才开始。简繁中清除项也都被截去一段。[18 个框有 7 个越界](../../../output/i18n-20261213/wave64/384D/zdfk-frames.tsv)。有一部分可以点到，未必能看完。搜索图标也被固定高的输入框裁掉。

## 修订范围

[共用菜单](../../../CuePhys/Core/Components/BTOverflowMenu.swift)原本按内容测量理想高度，系统分配的弹窗较短时，内部纵向堆叠仍按原高度居中，顶底都不可滚入。仅[动作库](../../../CuePhys/Features/DrillLibrary/Views/DrillListView.swift)和[练习首页](../../../CuePhys/Features/AngleTraining/Views/AngleHomeView.swift)启用辅助字号下的垂直滚动，内容高度上限 420 pt，文本保留系统字号。选项标识、筛选逻辑、计数、收起后执行动作的时机不变。搜索与选择图标用现有正文图标尺寸适配 44 pt 搜索栏与 22 pt 标记列。

[界面测试](../../../CuePhysUITests/P3_DrillLibraryUITests.swift)增加顶部、底部和练习主题检查。滚动后目标须可点且完整落在窗口和弹窗内。另用[原图配套控件树](../../../output/i18n-20261213/wave64/384D/filter-frames.py)核滚动视口，顶部和底部按不同截图验，不要求所有选项同时可见。

TP01 继承两页正式入口、动作 ID 和选项标识。TP09、20、21 按菜单调整文字、视口和选择，保留原锚点。TP02、29 继承缩略图与球形，未改球桌几何。TP35、36 分列设备证据、未验与回退。无球桌共用交互决定变更。固定字号文字不计为已支持所有动态字体。未上线的动作名继续保留简中。

## 三语复验

[ZDFM 27 对原图和控件树](../../../output/i18n-20261213/wave14/review-zdfm/index.html) · [3/3 通过](../../../output/i18n-20261213/wave14/review-zdfm/tests.json) · [逐框测量](../../../output/i18n-20261213/wave64/384D/zdfm-frames.tsv)。同型号、系统、浅色竖屏、最大辅助字号。0 跳过。

- [初次打开](../../../output/i18n-20261213/wave64/384D/zdfm-game.png)可见球种标题及三项选择，放大镜完整。重开后每种语言末两项都在首屏下方，已保留这 6 条屏外记录。[滚到底](../../../output/i18n-20261213/wave64/384D/zdfm-bottom.png)能读完整的规则流程与清除项。点选规则流程后，空结果页的文字按钮恢复全部等级和列表。这里核对了菜单内清除项的可见性，没有把空结果页的清除操作记作菜单内点击。
- 练习页先看[顶部](../../../output/i18n-20261213/wave64/384D/zdfm-topic.png)，再滚动到[防守](../../../output/i18n-20261213/wave64/384D/zdfm-safety.png)。实点最后一项，[返回列表](../../../output/i18n-20261213/wave64/384D/zdfm-filtered.png)并读取已选主题。每语 8 处目标在各自验收位置全部落在可见范围。掌握测试范围时需区分原生控件树与真机 VoiceOver 朗读。
- [同版核对](../../../output/i18n-20261213/wave64/384D/paired.log)快照 65def8ce5c78，4,983 项输入、1,013 个 Swift 文件，[对照上一批](../../../output/i18n-20261213/wave64/384D/changes.log)变动 5 份。模拟器 [Release](../../../output/local-test-runs/5772ba30fe6041989ebf45d72a89f810/evidence/language.json)仍为简中，试点文件 0，精讲图 704，缩略图 74。离线[289 项](../../../output/i18n-20261213/wave64/384D/all.log)通过。两次临时设备均已归还，保留原始结果与首轮视觉问题。
