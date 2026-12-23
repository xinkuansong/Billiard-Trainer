# 274A–D · 通用设置的外观读值与统计时段

2026-12-16 · L2、H2 · [调用扫描](WAVE272.md) · [修改前的按钮记录](../../../output/i18n-20261213/wave64/276D/baseline-before.tsv) · [原生复核](../../ui-reviews/UR-20261216-i18n-appearance.md)

## 改动

[通用设置](../../../CuePhys/Features/Profile/Views/SettingsView.swift)原先以英文 light 或 dark 表达滚动区域的当前外观。[简中树](../../../output/i18n-20261213/wave14/review-zdat/language-binding-general-zh-Hans-tree.txt)和[繁中树](../../../output/i18n-20261213/wave14/review-zdat/language-binding-general-zh-Hant-tree.txt)都能复现 light。深色旧值由源码确认。现从当前色彩环境取深浅，再读取现有语言词条。跟随系统时，选项仍为跟随系统，区域读值描述实际生效的外观。偏好枚举、语言设置键与控件标识都未变。

[选项组](../../../CuePhys/Core/Components/BTTogglePillGroup.swift)的胶囊保留原来的 36 pt 视觉基准，装饰之外给按钮标签至少 44 × 44 pt 的矩形命中区。横排放不下整组时改用纵排。现有消费者为通用设置的外观、帧率和默认视角，以及统计时间范围。按钮文字仍用现有设计字阶，选中态由真实绑定驱动。新增的纵排分支未因默认字号横排通过而计作已验。

## 小屏实测

ZDCM · iPhone SE 第三代模拟器，iOS 17.0，375 pt，默认字号，f4ab4e9c40。[7 项中 3 项通过](../../../output/i18n-20261213/wave14/review-zdcm/summary.json)。[三语统计](../../../output/i18n-20261213/wave14/review-zdcm/index.html#stats-month)分别依次选月、年、周。9 张时间范围页的 27 个按钮最小宽高均达 44 pt，选中态和当前时段一致。[逐项读数](../../../output/i18n-20261213/wave64/276D/zdcm-stats.tsv)。另有三语图表与分类成功率截图。统计演示数据来自测试库。

[首跑设置页](../../../output/i18n-20261213/wave14/review-zdcm/index.html#appearance-dark)简中上下缘实点与帧率、视角切换后，点繁中没能等到「語言」。[当时的树](../../../output/i18n-20261213/wave64/274D/hierarchy-zdcm/53E5C37C-5ADF-4724-94CC-0A67ED683D1C.txt)仍是简中。启动参数里的 app.language.v1 在这个进程中覆盖了写入的偏好。接下来两个外观用例重新启动时已经显示[一般設定](../../../output/i18n-20261213/wave64/274D/hierarchy-zdcm/27D3E674-18E9-4FAB-95B4-B79F88DC58EB.txt)，帧率用例页面也显示[60 幀](../../../output/i18n-20261213/wave64/274D/hierarchy-zdcm/ECD7865F-F33A-48DE-811A-DB99A44A711A.txt)。三项沿用简中查找，均失败。

[修订后的测试](../../../CuePhysUITests/P8_ProfileSettingsUITests.swift)只固定系统语言，显式断言启动参数不覆盖 App 语言，依次选繁中和英语，分别从设置返回，核对已选状态和浅色读值。结束时恢复初始语言选择及跟随系统外观。冷启动和按钮测试从原生通用设置按钮进入。旧失败与后续验收分别记录。

## 同尺寸复验

ZDCO · 9a33255ad7 · [4/4 通过](../../../output/i18n-20261213/wave14/review-zdco/summary.json) · [九对原图和树](../../../output/i18n-20261213/wave14/review-zdco/index.html) · [尺寸记录](../../../output/i18n-20261213/wave64/276D/zdco-settings.tsv)。ZDCM 到 ZDCN 仅训练记录页及对应测试有变化。ZDCN 到 ZDCO 仅调整 P8 测试文件。两轮设置和胶囊组件源码相同。

- 按深色按钮距上沿 4% 处、浅色按钮距下沿 4% 处，三语都能改变实际环境和选中态。简中读「深色、浅色」，繁中读「深色、淺色」，英语读 Dark 和 Light。换语返回后保留浅色。三语分别切换 30、120、60 帧和 3D、2D。42 条按钮记录最小宽度 44.5 pt，最小高度 44 pt。
- 另以简中测试显式选择另一种外观并重启，检查恢复。独立帧率测试选回 60 后冷启动验证。三语统计沿用同一选项组代码的 ZDCM 结果，不用设置复验覆盖统计原件。
- [离线检查](../../../output/i18n-20261213/wave64/276D/offline.log) 207 项通过。证据索引按用例、机型、系统保留失败和后续复验，帧率设置用例纳入，其他渲染用例不混计。
- 球杆、球贴纸与训练音乐的四处简中断言也改读「浅色」，这四个用例只编译，未在本批执行。控件树不能代替真机读屏，见[实听清单](HUMAN-ACCEPTANCE.md)。

## 常规手机

ZDCQ · iPhone 17 Pro 模拟器，iOS 26.2，402 pt。与 ZDCO、ZDCP 完全相同的工程快照。外观测试在同一进程中实点切换语言，分别核对浅色、深色、帧率、视角和返回后的选中态。[实拍](../../../output/i18n-20261213/wave14/review-zdcq/index.html#appearance-light)、[42 条记录](../../../output/i18n-20261213/wave64/276D/zdcq-settings.tsv)中宽度最小 44.3 pt，高度最小 44 pt。另有英文统计月、年、周切换通过。未据此推断真机读屏或 iPad 窄窗。该组[7 项结果](../../../output/i18n-20261213/wave14/review-zdcq/summary.json)另含 5 项训练，详见[训练核对](WAVE276.md)。

## 278 · 选项组在临界宽度的实测

[原生组件测试](../../../CuePhysTests/CueGridTests.swift)在 17 Pro 模拟器 iOS 26.2 上，用 SwiftUI 宿主载入实际外观选项组。简中、繁中、英语分别选中跟随系统、浅色、深色，先给 311 pt 内宽，再给各自天然宽度加 1 pt、减 1 pt、256 pt、恢复到 311 pt。[45 个实测值](../../../output/i18n-20261213/wave64/276D/zdcs-pills.tsv)按内宽记录。设置页卡片与外层水平留白合计 64 pt。此次组件只测默认字号。

- 简繁中三种选择均需约 207.67 pt。英语跟随系统选中时约 264.67 pt，浅色和深色选中时约 263.33 pt。
- 天然宽度加 1 pt 的高度为 44 pt，减 1 pt 改为 148 pt。256 pt 时仅英文转纵排。恢复后尺寸与初始一致。实际 iPad 分屏及放大系统字阶不据此计为通过。
- [ZDCS 原始结果](../../../output/i18n-20261213/wave14/review-zdcs/summary.json)中该单元测试通过，同批训练中切语用例失败，另见[复现记录](WAVE280.md)。

[ZDCT 小屏统计](../../../output/i18n-20261213/wave14/review-zdct/index.html#stats-month)在简繁中、英语分别点击月和周的左侧 3% 与年的右侧 97%，选中态和统计内容跟着切换。三项通过。[周、月、年共 27 个按钮](../../../output/i18n-20261213/wave64/276D/zdct-stats.tsv)最小宽高各为 44 pt。该项是真实页面操作，和上面的宿主测量分开。
