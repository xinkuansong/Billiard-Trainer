# 训练总结、编辑与分享中的计分单位

2026-12-17 · G2、T1、H1、X3 · [计分卡](WAVE360.md) · [历史详情](WAVE362.md) · [待人工核对](HUMAN-ACCEPTANCE.md)

## 成绩跟哪一个单位

[旧版编辑页](../../../output/i18n-20261213/wave14/review-zdfb/lesson-mixed-editor-en.png)的两个动作都显示 3 和 10。仅凭两列数字无法区分按球或按次。训练过程和历史存储有每组单位，但原来的总结与分享只传组号、成功数和目标数。动作还会按成功率排序，按屏幕顺序补单位会串到别的动作。

- [训练总结](../../../CuePhys/Features/Training/Views/TrainingSummaryView.swift)使用每组记录生成时自带的单位。含局或次时，整场只报成功数，具体动作和每组分开标注。按球的普通训练沿用原显示。
- [编辑成绩](../../../CuePhys/Features/History/Views/TrainingDataEditorView.swift)把单位放在动作标题下，保留旧名称、球形和输入值。同一动作有多种单位时按已知组标注。修改目标数时不把输入草稿当作新的计量。
- [总结分享](../../../CuePhys/Features/Training/Views/ActiveTrainingView.swift)和[历史分享](../../../CuePhys/Features/History/Views/TrainingDetailView.swift)分别取当前组、已保存组的单位。[卡片](../../../CuePhys/Core/Components/BTShareCard.swift)按同一规则展示最佳组、动作合计与单组。混合计量时英文每行三格，简繁每行四格，保留纯按球每行六格、原折叠范围和隐藏成功率选择。
- [共同判断](../../../CuePhys/Core/Components/BTSetInputGrid.swift#L159)只接受球、局、次。同一动作有混用、空值或未知单位时合计仅列分数。英文单复数取目标数。没有更改存储结构、组数、目标、百分比算法、保存与退出时机、授权或外发。c065 的 120 局与 c022 的表头仍待产品和教练决定。

## 验收范围

[同一场三项训练](../../../CuePhysUITests/CueLanguageUITests.swift#L353)从首页自由训练进入，按顺序录入 2、1、3，结束休息，回总览，结束训练并跳过心得。从总结生成预览，再返回查看已保存的历史。[旧记录](../../../CuePhysUITests/CueLanguageUITests.swift#L3308)从记录页打开两个 3/10，打开编辑页，原样保存后从详情生成预览。独立事务用例另查更正数字、失败回滚及重试。界面使用隔离数据与模拟会员。

[独立导出](../../../CuePhysTests/ShareCardImageRendererTests.swift#L301)用 A、B、C 三个同分动作和 D 的五个组，D 从左至右为球、次、局、旧单位和空值，合计应为 15/50。区分离屏渲染图、原生预览截图与控件树。检查成功率显示开关、宽 375 pt、高不超过 3,000 pt 及页尾二维码可解码。未写入相册或调用外部分享。

TP01 按业务调整，检查两处分享入口及编辑返回。TP04、09 继承，核对标题、单位、数字和比例可读。TP24、26 继承，检查状态、计分及持久化。TP32 按业务调整，沿用缩略图与旧名。TP02、29 继承，未改球桌几何或手势。TP35、36 分别登记设备证据和待验项。真机读屏、真实账号、外部送达及地区审读另验。

## 离线核对

[285 项测试](../../../output/i18n-20261213/wave64/364D/all.log)通过。对 554 个 Swift 文件重扫，[193 处界面候选](../../../output/i18n-20261213/wave64/364D/remaining_ui/summary.json)及[另查的 58 处展示调用](../../../output/i18n-20261213/wave64/364D/check_display_calls/summary.json)均与现有分类吻合，不能由此认定各语言已经全部可用。

## 构建与首轮退回

[模拟器 Release 包](../../../output/local-test-runs/72ed1846ce8545d1b91c36070f7dd9df/evidence/language.json)未签名。主包和锁屏扩展均只启用简中，试点资源 0 份，704 张精讲图和 74 张缩略图。已归还本机受管构建目录。

[首轮 ZDFC](../../../output/i18n-20261213/wave64/364D/failure.log)与 [Release 的 1,006 个 Swift 输入](../../../output/i18n-20261213/wave64/364D/paired.log)一致。界面测试中返回总览的文字和返回总结的按钮同名，导致测试目标编译失败，12 个选择器均未执行。保留[原始构建结果](../../../output/i18n-20261213/wave14/remote-zdfc/evidence/build.xcresult)，经校验归还临时目录。ZDFD 是未送测的中间快照。

将按钮变量改为 previewBack，补长图用例。ZDFE 与原排队的 ZDFF 使用[同一快照](../../../output/i18n-20261213/wave64/364D/paired-current.log)，相对 Release 仅改界面测试与分享渲染测试文件。UI 测试目标在本机单独做[类型检查](../../../output/i18n-20261213/wave64/368D/typecheck.sh)，保留[未使用返回值等警告](../../../output/i18n-20261213/wave64/368D/typecheck.log)。

## 同版核对

初次 Release 的摘要覆盖主程序与测试，未逐项列出扩展的 3 个 Swift 文件和本地包的 4 个 Swift 文件。[增加构建输入核对](check_release_inputs.py)后，在复制本地配置前，先核验冻结包，再逐文件比较独立构建目录的内容、路径和可执行标记。扩展、依赖、元数据变动和快照损坏均有[反例](test_release_inputs.py)。[11 项相关检查](../../../output/i18n-20261213/wave64/368D/input-tests.log)通过。

[最终 Release](../../../output/local-test-runs/5be93a39403a48b6bf20e165441ecef9/evidence/language.json)和常规机 ZDFE、未开跑的 ZDFF 使用相同的[4,983 项构建输入](../../../output/local-test-runs/5be93a39403a48b6bf20e165441ecef9/evidence/inputs.json)，快照 93fea649b85d。另查[1,013 个 Swift 文件](../../../output/i18n-20261213/wave64/368D/paired.log)，含主程序 547、扩展 3、本地包 4、单元测试 306 和界面测试 153。构建时的配置、签名与启用语言独立核对，不据此认定两份二进制相同。模拟器 Release 仍为简中，沿用共用图片。已归还受管工作目录。

## 常规机首次执行与退回

[ZDFE 原生截图、控件树和独立导出](../../../output/i18n-20261213/wave14/review-zdfe/index.html) · [逐项结果](../../../output/i18n-20261213/wave14/review-zdfe/tests.json) · [逐图摘要](../../../output/i18n-20261213/wave64/368D/scores.log)

iPhone 17 Pro 模拟器，iOS 26.2，402 × 874 pt，竖屏深色默认字号。9/12 通过，0 跳过。7 项单元测试通过。三语旧记录和英文纯按球首课的失败留页、重试通过。另三项为简中、繁中和英文混合训练，均已完成录入和确认结束训练。心得页自动聚焦，输入时底栏收起。测试直接找「跳过」，未到总结，保留三次失败。ZDFF 在排队中取消，未创建模拟器或执行用例。只改界面测试，先点收起键盘再跳过，从分享返回时等预览关闭。[后两批源码差异](../../../output/i18n-20261213/wave64/372D/pair.log)仅此一份测试文件。没有改产品流程。

- [三语编辑](../../../output/i18n-20261213/wave64/368D/zdfe-mixed-editor.png)中旧名 A、B 保留，标题下分列球和次，英文为 shots、attempts。两组输入均为 3 与 10。正常保存返回后由「更多选项」生成分享。[向下滚动](../../../output/i18n-20261213/wave64/368D/zdfe-mixed-card.png)可看到两组带单位的 3/10。英语滚到底第一项标题靠近半透明导航栏，不将此位置记作所有内容同时可见。
- 三语[显示成功率](../../../output/i18n-20261213/wave64/368D/zdfe-units-export-rates.png)各 1125 × 3300 px，[隐藏成功率](../../../output/i18n-20261213/wave64/368D/zdfe-units-export-private.png)各 1125 × 2677 px。逐张核图，A、B、C 均为 3/10，单位分别为球、局、次，最后两组旧值保持裸分。D 为 15/50。隐藏时百分比、评估区和表示成功率的深浅色消失，成绩与单位仍可见。六张均通过页尾解码。
- 结果包首次传输中断，复核已到的 1,681 个文件后[续传其余 215 个](../../../output/i18n-20261213/wave64/368D/resume.log)。含清单共核 1,897 个文件。[原始结果](../../../output/i18n-20261213/wave14/remote-zdfe/evidence/tests.xcresult)和失败现场留存，已核验隔离模拟器备份并经受管入口归还临时设备和构建目录。47 对截图与控件树，另计 6 张独立导出。

## 常规机混合训练复验

[ZDFG 三语实测](../../../output/i18n-20261213/wave14/review-zdfg/index.html) · [三项结果](../../../output/i18n-20261213/wave14/review-zdfg/tests.json) · [各页读数](../../../output/i18n-20261213/wave64/372D/scores.log)

iPhone 17 Pro、iOS 26.2、402 × 874 pt、竖屏深色默认字号，3/3 通过，36 对截图与控件树。按成功率排序后为防守 3/120 次、定杆停点 2/105 球、单人练习 1/120 局。三语总结各有 3 项合计和 23 行分数，首组分别为 3/15、2/15、1/15。分享中第一项仍为防守，分享后按钮变为「查看历史记录」，再进入仅一条历史。英文和繁中尚未接入的动作名仍用原文。

[复核首屏](../../../output/i18n-20261213/wave64/372D/zdfg-three-summary.png)发现四个统计标签和动作合计偏暗。[滚动后](../../../output/i18n-20261213/wave64/372D/zdfg-three-breakdown.png)可见未确认的组也出现勾。单位验证通过，两个显示问题另验。设备、临时构建目录已归还。实际保存和校验另见[独立事务测试](../../../output/i18n-20261213/wave14/review-zdfe/tests.json)。[离线全套 289 项通过](../../../output/i18n-20261213/wave64/368D/all.log)。

## 小屏复核与长图失败

[ZDFH 24 对界面原图与三张导出附件](../../../output/i18n-20261213/wave14/review-zdfh/index.html) · [逐项结果](../../../output/i18n-20261213/wave14/review-zdfh/tests.json) · [原始结果包](../../../output/i18n-20261213/wave14/remote-zdfh/evidence/tests.xcresult)

同 ZDFG 快照，iPhone SE 3 模拟器、iOS 17.0、375 × 667 pt，竖屏深色默认字号。2/3 通过，0 跳过。三语[编辑](../../../output/i18n-20261213/wave64/374D/zdfh-mixed-editor.png)保留旧动作名、球形与两项 3/10，英文分别显示 shots、attempts。历史分享滚到底可读第二项及页尾。英文混合训练能录入、保存、分享、返回历史。滚动截屏只代表当前位置。

另用 9 项各 20 组、长笔记、圆体、浅色分享卡，按 3 倍输出。英语 9,097 px，超过 9,000 px 上限。简繁中各 8,297 px，虽未超高，同样不能解出页尾。三份 XCTest 附件的[全部像素均黑](../../../output/i18n-20261213/wave64/374D/channels.log)。测试在压缩前的原位图也无法读取二维码，另在本机[复核附件](../../../output/i18n-20261213/wave64/374D/original.log)并对照[已通过的六张短图](../../../output/i18n-20261213/wave64/374D/control.log)。仅凭这组结果不能认定所有设备有相同的图像上限。

[续传核验](../../../output/i18n-20261213/wave64/374D/resume.log)后保留全部原件，含清单共 1,725 份。另保留临时模拟器中隔离应用的数据和活动归档，校验后归还受管设备与构建目录。[修订与复测](WAVE376.md)独立登记。
