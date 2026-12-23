# 角度预测与精讲的系统返回

2026-12-16 · [验收规范](../UI-ACCEPTANCE.md) · [上一批](WAVE208.md) · [人工操作](HUMAN-ACCEPTANCE.md)

## 先核对用户能看到什么

简中「定杆停点」从动作库进入精讲。[iOS 17.0 小屏原图](../../../output/i18n-20261213/wave14/review-h/language-library-guide-zh-Hans.png)中，左上角只画箭头，课名在导航栏中间。对应[控件树](../../../output/i18n-20261213/wave14/review-h/language-library-guide-zh-Hans-tree.txt)里按钮辅助名称是「返回」，宽 100 pt，不能按宽度推断文字。[iOS 26.2 原图](../../../output/i18n-20261213/wave14/review-zai/language-library-guide-zh-Hans.png)与[三语原有核对](WAVE120.md)来自独立批次。本次未重新绘制、修改或重跑精讲页面。用户此前框出的重复课名无法用这些原图证明。

[208D 结束时的英文控件树](../../../output/i18n-20261213/wave64/210D/before.tsv)按截图名、设备和系统分别取最近一份。在标识为 BackButton 的行中找到 38 处中文辅助名称，分布在 8 类导航标题上，均属 iOS 26.2。iOS 17 的系统按钮可能没有这个标识，另按导航栏内的位置核对。计数不等于可见的错字数，也不能替代 VoiceOver 实听。

| 界面 | 行数 | 处理 |
|---|---:|---|
| 角度预测 | 5 | 同一导航入口的答题前、输入、结果、最近记录与重置确认。原[英文辅助名称](../../../output/i18n-20261213/wave14/review-zbw/language-quiz-ready-en-tree.txt)是「返回」。本次直接核对该入口与章节入口。 |
| 语言设置 | 9 | 来自旧批次 4F、6C，辅助名称为「通用设置」。保留切语与叠层的原证据，不能据旧图判定当前缺陷。 |
| 小角度带塞 | 6 | 旧批次 7B、8E 的原文回退，窗口标题与按钮名称分开核对。 |
| 个人信息、账号安全、通用、关于与反馈、已开通权益 | 18 | 个人信息 7、账号安全 4、通用 3、关于与反馈 2、已开通权益 2。保留较早的各版截图，按各自入口与构建另核。 |

## 同一题目的两个入口

练习首页隐藏了自己的导航栏，直接从「准度」进入角度预测时，没有上级页名可供返回键使用。[路由](../../../CuePhys/App/MainTabView.swift)仅在练习导航栈深度为 1 时启用[现有的返回名称处理](../../../CuePhys/App/CueLanguageEnvironment.swift)。简中及 Release 沿用原行为。UIKit 负责按钮、返回动作、侧滑和历史菜单。经「基础 → 瞄准原理」底部入口进入同一道题时，上级页有标题。第一版沿用原生返回项，旧系统英文修订见下文。未修改题目、图解、输入、判分或数据库。

- [练习首页路径](../../../CuePhysUITests/CueLanguageUITests.swift)保留三语输入、更正、提交、核对误差、最近记录和取消重置，核对英文返回名称，点击返回后确认「准度」分类与角度预测卡片仍在。
- [章节路径](../../../CuePhysUITests/S3_AimPointUITests.swift)从瞄准原理滚到练习入口，实际打开角度预测，再点系统返回。核对章节导航标题、原入口可见且仍能点击。手势、历史菜单与真实朗读另验。

## 实测与证据范围

[常规手机 ZDAP](../../../output/i18n-20261213/wave14/review-zdap/tests.json)在 iPhone 17 Pro、iOS 26.2 上通过 2 项。三语分别实点两条路径。[完整图和控件树](../../../output/i18n-20261213/wave14/review-zdap/index.html)共 31 对。首页直达时，英文返回名称在答题前、输入、答题结果、最近记录及重置确认层下的导航栏里均为 Back。确认层显示时仅核对其下方的树，关闭确认层后才点返回。经章节进入时，辅助名称分别是「瞄准原理」「瞄準原理」「How aiming works」，原图上仍是箭头，范围均为 44 × 44 pt。点击返回后原章节的练习入口仍可点。[设备结果回执](../../../output/i18n-20261213/wave14/remote-zdap/cleanup-receipt.json)。

[模拟器 Release 构建](../../../output/i18n-20261213/wave64/210D/release.log)已通过。[主包和扩展](../../../output/local-test-runs/83b25e123a944f80a6c6f82215e58d1c/evidence/language.json)保留简中配置和 704 张共用精讲图，内部试点资源 0 份。未改商店及真实账号。

[小屏 ZDAQ](../../../output/i18n-20261213/wave14/review-zdaq/tests.json)使用与 ZDAP 相同的 [a0880904 源码](../../../output/i18n-20261213/wave64/210D/versions-pq.log)，在 iPhone SE 第三代、iOS 17.0 上两项自动测试均通过。核看[31 对截图及控件树](../../../output/i18n-20261213/wave14/review-zdaq/index.html)后，发现一处视觉不通过。英文从准度分类进入时左上角是单箭头。经[瞄准原理进入](../../../output/i18n-20261213/wave14/review-zdaq/language-quiz-lesson-en.png)，上级英文标题较长，系统在左上角显示中文「返回」，[辅助名称](../../../output/i18n-20261213/wave14/review-zdaq/language-quiz-lesson-en-tree.txt)却是完整的 How aiming works。自动测试成功不能抵消这次人工看图发现的问题。保留[第一版设备回执](../../../output/i18n-20261213/wave14/remote-zdaq/cleanup-receipt.json)。

对这一条目前唯一的章节入口，在 iOS 26 以前的英文内部版本使用系统原生空标题返回项，保留章节全名作为辅助名称。其他语言、直接入口、iOS 26 以上及正式模式不使用该额外处理。若新增另一章节入口，应按实际父页面提供名称。复验时另断言三语父页面名称，仍需对照画面。系统地区、文字尺寸及其他旧系统版本按实测范围记录。

[小屏修订 ZDAR](../../../output/i18n-20261213/wave14/review-zdar/tests.json)使用 b76a570a，重跑受影响的章节路径，1 项通过，三语各打开章节、入题并点返回。已看过[修订前](../../../output/i18n-20261213/wave14/review-zdaq/language-quiz-lesson-en.png)和[修订后英文原图](../../../output/i18n-20261213/wave14/review-zdar/language-quiz-lesson-en.png)。英文左上角仅显示箭头，[控件树](../../../output/i18n-20261213/wave14/review-zdar/language-quiz-lesson-en-tree.txt)仍为 How aiming works。简中、繁中左上角分别可见「瞄准原理」「瞄準原理」。三语点返回后均在原章节末尾。[13 对图和树](../../../output/i18n-20261213/wave14/review-zdar/index.html) · [临时构建归还](../../../output/i18n-20261213/wave14/remote-zdar/cleanup-receipt.json) · [本机最终 Release](../../../output/i18n-20261213/wave64/210D/release2.log)。[源码核对](../../../output/i18n-20261213/wave64/210D/versions.log)显示两版差异仅在主导航与章节测试。未将第一版 iOS 26.2 的证据写成第二版复跑。

## 结果汇总

[33 张原图对照](../../../output/i18n-20261213/wave14/review-210.html)可点开全屏和各自控件树。[标题与按钮尺寸](../../../output/i18n-20261213/wave64/210D/nav.tsv)含原有精讲样例。[63 处角度预测导航栏记录](../../../output/i18n-20261213/wave64/210D/paths.tsv)包含修订前后不同状态。名称与尺寸取自系统记录，视觉结论单独核对。对照页在[四种宽度](../../../output/i18n-20261213/wave64/210D/review-test.log)检查了 11 组图片、控件树、结果和锚点。

[三批测试](../../../output/i18n-20261213/wave64/210D/events.tsv)实际执行 5 次，零跳过，自动化均通过，保留 ZDAQ 原图发现的视觉失败。按方法和系统版本分组，最近为 4/4 通过。共核验 75 对截图及控件树。[英文中文线索](../../../output/i18n-20261213/english-labels.html)中已没有上述角度预测的 5 项，窗口下仍有其余 33 条旧批次返回记录，未将其自动判定为缺陷或通过。后续按实际入口复查。

[历次界面测试](../../../output/i18n-20261213/evidence.html)按方法、机型、系统取最近结果，299/300 组通过，保留 [4C 旧基线](WAVE196.md#结果汇总与未过项)。[主批追踪](../../../output/i18n-20261213/wave64/210D/current/matrix.tsv)维持 53 批局部界面实测、1 批局部单元、2 批静态核查。试读、术语审校、真机朗读和真实授权仍按人工清单办理。
