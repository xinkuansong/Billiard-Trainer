# 英文搜索回归 · 12 月 23 日

[后续双真机实测](DEVICES-1223.md) · [手机原图及控件树](../../../output/i18n-ui-review/close1222/search-regression/index.html) · [iPad A16 真机修改前后](SEARCH-FIX-1223.md) · [连续搜索排查](SEARCH-IDLE-1223.md) · [测试差异](../../../output/i18n-ui-review/close1222/search-regression/tests.patch)

本轮沿用 iPad 候选的 App 代码，只修改测试。两台手机均为模拟器，使用 Debug 和隔离数据。未在真机安装，也未变更 App 文案、语言设置、共享组件、简繁布局或 Release 开关。

## 手机搜索与布局

每台设备各测常规字号浅色、最大辅助字号深色。四次都实际显示软件键盘。动作库输入 77777 无结果时，提示完整分两行，图标和底部按钮均有可访问名称。键盘展开时点击 Browse all drills，搜索词清空并恢复卡片。下表位置取自 XCTest，单位为 pt。

| 设备 | 键盘顶边 | 按钮底边 | 常规字号前两张卡的顶边 | 最大辅助字号前两张卡的顶边 |
|---|---:|---:|---|---|
| iPhone SE 三代 · iOS 17.0 | 451 | 365 | 224、224 | 238.25、452.25 |
| iPhone 17 Pro · iOS 26.3.1 | 583 | 484 | 266、266 | 265.75、492.75 |

练习页回放 iPad 拼音组词的四个字符 U+0061、U+0069、U+2006、U+006D。核对输入框保留原值、确认前出现 How aiming works、没有误报无匹配，收起键盘后可点击结果并清空。两页截图均为常规双列、辅助单列。模拟器回放覆盖匹配逻辑，真实输入法的组词过程见上轮 iPad 逐键验证。

[12 张原图和 12 份控件树校验表](../../../output/i18n-ui-review/close1222/search-regression/review.sha256)覆盖以上四种组合。没有穷举字号与深浅外观的交叉组合，也没有在 iPhone 真机上测试。

## 测试调整

- DrillListViewModelTests 在已有初级筛选时构造无结果查询，清空后不等待主循环、不手动重算，立即核对完整卡片 ID 和筛选值。其他四项核对搜索清空、无结果、别名与键盘、计划翻译和回退。
- LibraryLanguageUITests 保留前两轮失败。iOS 17 紧凑布局下按父容器标识找不到两个入口，录像中两者都可见。改用英文按钮名称、相对位置和可点性检查。第二轮发现清空后的输入值为空字符串，分开核对本地化占位文案、空值、清空按钮消失和卡片恢复。
- CueLanguageTests 按实际随包译文检查计划课程标题和描述，另行模拟文件不存在，检查简体源文和编辑后原文。此前将已有翻译当作缺失翻译。
- AccountLanguageUITests 在重启后等到英文 Profile 控件可点击且位于窗口内，再点击中心。保留账号、器材、声音和语言的原断言。原先的六次失败保留在[上轮记录](CLOSE-1222.md#首轮失败与复验)。

## 同一构建的复验结果

| 模拟器及测试 | 执行通过 | 原始结果 |
|---|---:|---|
| SE 三代 · 搜索、计划回退和两种字号 | 7/7 | [结果](../../../output/i18n-ui-review/close1222/search-regression/runs/0872530db7ba4612a3201ad29afd92a1/evidence/se3/report.json) |
| 17 Pro · 两种字号 | 2/2 | [结果](../../../output/i18n-ui-review/close1222/search-regression/runs/0872530db7ba4612a3201ad29afd92a1/evidence/pro1/report.json) |
| 17 Pro · 切换语言和清空搜索 | 2/2 | [结果](../../../output/i18n-ui-review/close1222/search-regression/runs/0872530db7ba4612a3201ad29afd92a1/evidence/switch1/report.json) |
| 17 Pro · 重启及其后四项 | 5/5 | [结果](../../../output/i18n-ui-review/close1222/search-regression/runs/0872530db7ba4612a3201ad29afd92a1/evidence/relaunch1/report.json) |

最终 14 个不同用例、16 次执行，无跳过。前两次 SE 试跑各 5 通过、2 失败，单列[定位原件](../../../output/i18n-ui-review/close1222/search-regression/runs/0872530db7ba4612a3201ad29afd92a1/evidence/se/report.json)与[空值原件](../../../output/i18n-ui-review/close1222/search-regression/runs/0872530db7ba4612a3201ad29afd92a1/evidence/se2/report.json)。第一轮测试结束后仅停止了停滞的额外系统诊断采集，测试结果与失败录像保留。后续关闭额外系统诊断，继续保存测试日志、附件和结果包。

- [三语对照](../../../output/i18n-ui-review/close1222/search-regression/index.html#switch)及[18 张图和控件树校验表](../../../output/i18n-ui-review/close1222/search-regression/switch.sha256)记录简体、繁体、英文的入门与全部两种筛选。清空仅移除搜索词。切换语言后 Stop Shots、入门与收藏保留，向下滚动再切回中文后仍可见原卡片。核对的是阅读位置，没有要求偏移像素相同。
- 重启后两次都从窗口内进入 Profile。紧接着验证语言页返回标题、阅读中换语言、第二个球形保留、最小化和换语言后记录选项保留。账号采用离线测试数据，未操作真实账号。
- [输入核对](../../../output/i18n-ui-review/close1222/search-regression/integrated.txt) · [结果复核](../../../output/i18n-ui-review/close1222/search-regression/verified.txt)。本次未重跑全量发布矩阵，简繁像素比对沿用同一应用源码的 iPad 记录。
