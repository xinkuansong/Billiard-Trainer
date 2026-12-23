# 英文 UI 复验与 iPad 实测 · 12 月 22–23 日

[专项方案](PLAN-v1.md) · [此前 12 个文件的修复](FIX-1222.md) · [全页清单](FULL-1222.md) · [模拟器图册及控件树](../../../output/i18n-ui-review/close1222/index.html)

> **12 月 23 日后续**　[英文搜索三项真机修复](SEARCH-FIX-1223.md)和[手机回归](SEARCH-REGRESSION-1223.md)已补齐。计划翻译与 Profile 两处测试修正已进入测试源。

> **12 月 23 日上午续验**　[已覆盖安装并验收 iPad 新包](PAD-1223.md)，补齐真机键盘、缩窗及简繁对照，记录连续搜索超时。下文保留凌晨时的版本与缺口。

## iPad A16 真机

设备运行 iPadOS 27.2.1，保留原装调试版 1.0.0 (1)。临时以英文启动，未改语言首选项和账号。仅测试 iPad，未操作 iPhone。取证结束回到竖屏 Training，统计选择恢复 Week。按用户授权单独移除 PadReview-Runner，复查工具匹配 0 项，CuePhys 仍有 1 项，[27 张本地图](../../../output/i18n-ui-review/close1222/pad/screens.sha256)摘要未变。

| 实际窗口 | 动作库、练习每列宽度 | 操作核对 |
|---|---:|---|
| [竖屏 820 × 1180](../../../output/i18n-ui-review/close1222/pad/portrait.jpg) | 364.5 pt | 两页首对卡片同排、可点 |
| [横屏 1180 × 820](../../../output/i18n-ui-review/close1222/pad/B/Landscape-Practice.png) | 544.5 pt | 两页第一行不重叠 |
| [真实拖动至 375 × 762](../../../output/i18n-ui-review/close1222/pad/narrow.jpg) | 142 pt | 仍为两列，旧包搜索栏左上与系统窗口按钮重叠 |
| [恢复 1180 × 820](../../../output/i18n-ui-review/close1222/pad/B/Restore-Drills.png) | 544.5 pt | 双列保持，可继续切换 |

真机首次在已滚至中段的动作库查找首卡失败，保留[动作库搜索](../../../output/i18n-ui-review/close1222/pad/A/Portrait-Drills-query.png)与[练习搜索](../../../output/i18n-ui-review/close1222/pad/A/Portrait-Practice-query.png)及清空图。第二次先恢复列表位置，再断言同一行、互不遮挡及可点，8 个状态通过。[复测脚本](../../../output/i18n-ui-review/close1222/pad/PadReview.swift)使用实际窗口坐标。未见真机屏幕键盘，不推断软键盘遮挡情况。

**缩窗搜索栏**　[真机现装版与工作区模拟器对照](../../../output/i18n-ui-review/close1222/pad/compare.png)标注了各自来源。iPad Pro 11 M4 模拟器的 375 × 775 pt 窗口中，两页输入框相对左侧从 56.5 移到 106.5 pt。软键盘弹出后结果卡底距键盘顶分别 45、51 pt，清空后恢复双列，恢复全屏后输入框回到 56.5 pt。SE 375 pt 相应间隙 47、53 pt，清空后每列 141.5 pt。两台设备系统与外观不同，不能逐像素互作基准。

## 构建与复测口径

Mac mini、Xcode 26.2，按项目队列规则冻结含未提交改动的 5,282 项构建输入。[rmain](../../../output/i18n-ui-review/close1222/rmain/manifest.json) 摘要为 `dd1c8ca0ac78cf5b580af21c3ef06c300ad1a5daa367a048c4b91aed11e333f8`。此前 12 个文件与整合清单逐项一致。Debug 模拟器 build-for-testing 编译 App、Live Activity、单元与 UI 测试目标，无需前轮 FreePlayView 的临时表达式拆分。沿用队列对视频、精讲媒体、预览及签名材料的排除规则，未做真机签名归档和全套测试。

| 批次 | 设备与系统 | 通过 / 执行 | 观察 |
|---|---|---:|---|
| rmain | SE 三代 17.0 | 8 / 8 | 动作库搜索、收藏和滚动位置跨语言恢复，三语大字课程，英文计划编辑、成绩、训练单位与休息设置 |
| rphone | SE 三代 26.2 | 11 / 11 | 两页搜索、提交、清空与软键盘，默认浅色和最大辅助字号深色的特征、描述、截断、热区审核未过滤问题。统计拖动、展开、分享、风险表通过 |
| rregular | 17 Pro 26.2 | 42 / 48 | 37 项单测和 5 项 UI 通过，含球台外观切换、登录、休息、侧旋图集和三语补录。6 项失败详见下文 |
| rproof | 17 Pro 26.2 | 6 / 6 | 两项隔离诊断和 4 项未改测试，应用源码保持基准 |
| rpad | iPad Pro 11 M4 26.2 | 3 / 4 | 缩窗搜索与统计通过，B8 重摆后等待预测超时 |
| rcontrol | SE 三代 26.2 | 7 / 7 | 改前同场景三语 24 张，对照发现断词 |
| rfix | SE 三代 26.2 | 9 / 9 | 首版周期与图表修复，训练类型和天数仍紧挨，未采用此版 |
| rfix2 | SE 三代 26.2 | 9 / 9 | 最终英文大字排版与简繁保护，含年图拖动返回 |
| rpadfix | iPad Pro 11 M4 26.2 | 4 / 4 | 同一统计页源码，宽屏一排、图表拖动与重摆连续出杆均通过 |
| rfinal | 17 Pro 26.2 | 4 / 4 | 与当前工作区 5,282 项一致。项目原有简体、繁体、英文统计界面测试及单位顺序与计数单测通过 |

**共 10 批，110 次执行，103 次通过，7 次失败。** 含复测与诊断，不按唯一用例计。真机两次执行另列。350 张模拟器截图中 347 张配有控件树，按归档清单核对 12,368 项文件摘要。两批失败保留结果，临时设备已按项目规则退役，其他 8 批成功收回设备，远端预算已归还。先前版本的检查不重复计数。

[最终清单](../../../output/i18n-ui-review/close1222/rfinal/manifest.json)摘要为 `d054a25e3825889de3a891a529075601cb882032acb98a5f1f4420b07d34a013`。相对 rmain 只有 StatisticsDashboard.swift 变化。隔离用例及诊断脚本未进入 App 或项目测试目标。[最终构建与测试](../../../output/i18n-ui-review/close1222/index.html#rfinal)

## P10 英文辅助字号

[改前改后图](../../../output/i18n-ui-review/close1222/stats-ax.jpg) · [原始差异](../../../output/i18n-ui-review/close1222/integrated.patch) · [逐帧对照](../../../output/i18n-ui-review/close1222/compare2.tsv) · [统计页源码](../../../CuePhys/Features/History/Views/StatisticsDashboard.swift)

- 以 375 pt 和深色最大辅助字号复现 Week、Month、Year 断词，日期半截换行，峰值 11 min 丢失单位，月图刻度相压。仅在英文且为辅助字号时根据可用宽度换行。SE 三个按钮各高 58.5 pt，上下排列，日期按起止区间拆行。iPad 834 pt 三个按钮保持一行。
- 保持柱图本体、拖动取值和数据口径。峰值与刻度使用实际文字宽度避让，训练类型与天数按词换行。首尾拖动、回到概览、展开及收起已测。未穷尽高量级、所有字号和手动朗读。
- 简体和繁体各核周、月、年，默认浅色与最大辅助字号深色，共 12 组。英文默认与最大常规字号另 6 组。18 组控件内容、位置和尺寸相同，整幅 RGB 差异只在系统时钟矩形内。未修改中文资源、共用组件、路由、数据或发布语言开关。该结论仅限实测场景。
## 首轮失败与复验

- **计划本地化**　原单测对已登记的 plan_fullskill 仍要求简体原文，繁体与英文的标题、说明共 4 条断言失败。rproof 只在隔离测试中分别与包内译文核对、注入资源缺失核回退、核用户编辑保留，均通过。未改生产译文及资源。
- **账号切换后的页面**　原测试重启后点 Profile 报坐标 (-1, -1)，中止在英文偏好。后续 4 个界面测试遇到非预期语言。rproof 等候 Profile 可点击且位于窗口内，实测框 (300, 795, 77, 54)，点击中心。器材、音效、语言、账号恢复及其后 4 个未修改用例均通过。见[隔离诊断脚本](../../../output/i18n-ui-review/close1222/diagnose.py)。未将两项测试调整写进项目测试源，原套件的 6 次失败保留。
- **B8 抬杆、清空与重摆**　iPad 模拟器拖动抬杆尺与确认清空成功。重摆后 16 球、breakMode 为真、phase 为 ready，等待预测缓存 ready 超时。该字段表示预测键匹配，和出杆按钮可用性分别判断。[首次原件](../../../output/i18n-ui-review/close1222/index.html#rpad)保留。
- **B8 补证**　[补测](../../../output/i18n-ui-review/close1222/index.html#rpadfix)先查整架、阶段与击球入口，再记录预测。两次实点前均为 prediction 1、enabled true，重摆后各产生不同的击球记录，均恢复 ready。未复现首次超时，具体原因待核。沿用[球桌适用性](../../../output/i18n-ui-review/full1222/a0/surface/TP.md)，TP06、11、21、24、25 继承整架、手调仰角、清台浮层、确认及重开。未扩测自动避障、所有浮层穿透及全套球桌状态，未改物理或球桌代码。

## 验收范围

375 pt 分享面板实际走紧凑间距 4 pt，402 pt 常规布局的 8 pt 断言不套用。共用组件的历史问题仍按[上一轮边界](FIX-1222.md#球桌规范及边界)登记。Release 语言开关沿用[上一轮验证](FULL-1222.md#z-验收及交付)，未开放英文或繁体。真机现装版统计 Month 宽 46 pt，不能代替新版本验收。新包真机覆盖、真机软键盘、VoiceOver、双应用并排、锁屏、真实交易和完整发布验收仍未覆盖。

12 月 23 日收尾时主机可用约 12 GB，磁盘管家未批准新增 2.5 GB 的真机包预算。按 15 GB 保留空间需约 17.5 GB。获得容量和覆盖授权后，优先在 A16 复测新版 375 pt 缩窗、还原、键盘及英文统计大字。iPhone 仍待用户安排。

## 离线复核

在仓库根目录运行[检查脚本](verify_close.py)，依赖 Pillow 和保留的原始结果。第二条命令按原件返回非零，避免把复测覆盖为首轮通过。[全部结果](../../../output/i18n-ui-review/close1222/checks-all.log) · [选定批次](../../../output/i18n-ui-review/close1222/checks-selected.log)

```sh
root=output/i18n-ui-review/close1222
check=tasks/i18n-20261213/ui-review/verify_close.py
/usr/bin/python3 -B "$check" "$root" rmain rphone rproof rcontrol rfix2 rpadfix rfinal
/usr/bin/python3 -B "$check" "$root" rmain rphone rregular rproof rpad rcontrol rfix rfix2 rpadfix rfinal
```
