# 小屏三语复验 · 台面得分与练习入口

2026-12-17 · [问题原图](WAVE394.md) · [UI 验收规范](../UI-ACCEPTANCE.md) · [人工项](HUMAN-ACCEPTANCE.md)

## 两球得分

[398D 第一版](../../../output/i18n-20261213/wave64/398D/submit.log)让两球 2D 静止信息层接入已有的球位投影和避让。静止时按台面尺寸、缩放和平移计算母球和目标球的位置。保留原有拖动、播放、视角过渡和打点盘处理。其他页面默认不启用新增选项。原界面测试加测三个时刻，按真实窗口坐标计算文字矩形到球心的最近距离，再扣半径。每颗球都至少留 3 pt，保留原有 4 pt 设计余量与原显示时长。

首版只用 18 pt 的文字高度作布局样本。旧控件树另有 44 pt 高的按钮内容，三种宽度为 139.5、154.5、177.5 pt。[计算对照](../../../output/i18n-20261213/wave64/400D/geometry3.log)发现简繁可向右移 139 和 146 pt，原先预测的向下移不成立。英文在原行没有可行空间。改为比较同一行与上方剩余内边距，保留上沿至少 4 pt，选择移动较短且不压球的位置。保留按钮原有高度，补齐矩形点击范围。抽取[同一段生产布局函数](../../../CuePhys/Core/Components/BTTeachingTablePage.swift)和[布局单测](../../../CuePhysTests/DailyLayoutMetricsTests.swift)在 macOS XCTest 复算，[三种宽度均通过](../../../output/i18n-20261213/wave64/400D/geometry4.log)。横向预计分别左移 20、28、39 pt，纵向上移 8 pt，以原生复验为准。

[398D 未签名 Release](../../../output/i18n-20261213/wave64/398D/paired.log)核对 4,983 项输入、1,013 份 Swift，主包及扩展只启用简中，704 张共用图，74 张缩略图，试点文件为零。首次暂存沿用了只读目录权限，配置复制失败，尚未编译。改为逐文件核对并拷贝，保留[失败登记](../../../output/local-test-runs/b65bf27b458c437aacc375cfd664fccb/run.json)。复测期间下一批已在工作区编辑，分开记录快照。[302 项离线测试](../../../output/i18n-20261213/wave64/398D/all.log)通过。

## 练习页与额度

- [练习卡](../../../CuePhys/Features/AngleTraining/Views/AngleHomeView.swift)按当前列宽保留实际需要的高度，沿用动作库卡片的布局方式。检查返回后的标题本身和相邻卡片。筛选和空态共用去首尾空白的查询，输入原文保留。验证走位分类选防守后，纯空格仍给主题提示，追加关键词再清除，保持分类。
- [角度预测](../../../CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift)额度归零且没有本轮答题记录时，隐藏引导答题的空态。交卷后的记录保留，重进时仍显示每日 20 题。
- [场景额度卡](../../../CuePhys/Core/Components/BTDailyLimitGate.swift)之前默认显示角度预测的 20 题。场景估角和瞄点的上限分别为 5 题。完整卡出现在满额且无当前问题时，现由两个调用方显式传入各自上限。没有更改扣额、会员或支付逻辑。完整卡是否在正常设置入口后可见须单列，单元测试只验证取值及三语文案。

## 原生结果

400D 收紧额度参数后，首次 Release 编译发现 [RootView 的独立展示入口也依赖原默认值](../../../output/local-test-runs/66a552333cc247b38227f660df159398/evidence/build.log)。仅[撤销尚未启动的同版远端任务](../../../output/i18n-20261213/wave64/400D/cancel.log)，保留失败。入口改为显式传入普通场景上限，并将该入口作为单独的组件检查加入 [402D 选择器](../../../output/i18n-20261213/wave14/selectors-zdfs)。没有启动购买。

[402D 未签名 Release 构建和校验](../../../output/i18n-20261213/wave64/402D/paired.log)通过。送测源 d2abae9eedf0 与本地构建均核 4,983 项输入，1,013 份 Swift 在构建结束时与工作区一致。[主包和扩展](../../../output/local-test-runs/61fd2e54b6a2496991d871b85f6f05ed/evidence/language.json)均只启用简中。共用图 704 张，缩略图 74 张，试点文件 0。[离线测试](../../../output/i18n-20261213/wave64/402D/all.log)通过 302 项。

### 398D 复测失败

[4/6，两个界面用例均失败](../../../output/i18n-20261213/wave14/review-zdfq/summary.json)。前四项是布局单测。英文首次得分与 4 号球的[实测净距为 −5.393 pt](../../../output/i18n-20261213/wave14/review-zdfq/language-twoBall-free-en-result-clearance.txt)。这是本次实际投影，[旧图](WAVE394.md)上的默认比例估算另列。[失败图](../../../output/i18n-20261213/wave14/review-zdfq/language-twoBall-free-en-result-overlap.png)与[控件树](../../../output/i18n-20261213/wave14/review-zdfq/language-twoBall-free-en-result-overlap-tree.txt)。

简中重试的[按钮文字框](../../../output/i18n-20261213/wave14/review-zdfq/language-twoBall-free-zh-Hans-retry-tree.txt)在 x 405.5–543.5 pt，外层滚动区域仍在 x 264–403.5 pt。[投影](../../../output/i18n-20261213/wave14/review-zdfq/language-twoBall-free-zh-Hans-retry-clearance.txt)显示球和文字间已有 5.87 pt，但[画面里没有可见文字](../../../output/i18n-20261213/wave14/review-zdfq/language-twoBall-free-zh-Hans-retry.png)。简中完整路径中[点击得到无效坐标](../../../output/i18n-20261213/wave14/remote-zdfq/evidence/tests.log)，未打开评分详情。保留[两项失败](../../../output/i18n-20261213/wave64/398D/failed.log)。回传中断后只续传缺失项，核对[全部 1,815 个文件](../../../output/i18n-20261213/wave64/398D/resumed.log)。[设备失败现场](../../../output/i18n-20261213/wave64/398D/lease.log)已释放租约，按原生命周期保留。

### 404D 修订

可点提示将完整滚动区域与按钮同时移动。非交互读数沿用原位置规则。增加[控件树复算](check_rail_clearance.py)和[裁切反例](test_rail_clearance.py)，单独核对按钮、完整可见范围和三颗球的净距，保留 3 pt 阈值。[303 项离线测试通过](../../../output/i18n-20261213/wave64/404D/all.log)。[与 402D 对照](../../../output/i18n-20261213/wave64/404D/delta.log)含并行球房照明、偏好与资源变更，不能将两版当成完全相同的包。仅本次两球布局和交互断言归此项。

402D 和 404D 的 Debug 测试构建成功，主包及扩展资源已复核。[402D](../../../output/i18n-20261213/wave14/bundle-zdfs.json)每语 4,167 个界面键，[404D](../../../output/i18n-20261213/wave14/bundle-zdft.json)增加四个球房灯光键，合计 4,171。均为一份图集，未增加语言副本。两批均在创建模拟器前触发同型号同系统容量限制，分别见[402D](../../../output/i18n-20261213/wave14/remote-zdfs/evidence/lifecycle.log)与[404D](../../../output/i18n-20261213/wave14/remote-zdft/evidence/lifecycle.log)，未执行测试。两台 SE 第三代均处在受管失败保留期，无租约，未删除或借用。

[旧版七个反例](../../../output/i18n-20261213/wave64/404D/rejections.log)均被新检查拦住。简中、繁中的首次提交、重试和再次提交，六处完整显示检查失败。英文首次提交压球。旧批剩下的英语步骤尚未运行。

### 406D 同尺寸补验

[复用 404D 完整快照](../../../output/i18n-20261213/wave64/406D/submit.log)，4,998 项输入与其一致，改用 iPhone SE 第二代、iOS 17.0，合并[15 个检查项](../../../output/i18n-20261213/wave14/selectors-zdfu)。SE 第三代同机复验单列。

[原生结果](../../../output/i18n-20261213/wave14/review-zdfu/summary.json)通过 15/15，其中 5 项单元、10 项界面。未跳过。[完整结果包](../../../output/i18n-20261213/wave14/remote-zdfu/evidence/tests.xcresult)所在回传目录共核对 [407 个文件](../../../output/i18n-20261213/wave64/406D/zdfu-review.log)。[65 张原图与控件树](../../../output/i18n-20261213/wave14/review-zdfu/index.html)已逐组复看，复核页按 375 和 1024 两种宽度各检查 152 个本地链接。两种网页宽度只用于查看原图。[远端本批归还记录](../../../output/i18n-20261213/wave14/complete-zdfu.log)。

- 两球首次交卷、重试和再答，[27 处净距](../../../output/i18n-20261213/wave14/review-zdfu/clearance.tsv)最小 3.842 pt，出现于繁中 4 号球。英文首次从 −5.393 pt 变为 4.342 pt。三语按钮和可见区同框，高 44 pt。[9 张原图](../../../output/i18n-20261213/wave64/406D/pixels.log)每张检出 156 个紫球像素，按钮内均为零。详情可以实点打开。
- [小屏视觉验收](../../ui-reviews/UR-20261217-i18n-two-ball.md)覆盖练习分类、空格与关键词、跨篇跳转及逐层返回。简繁中标题 41 pt，英文 20.5 pt。角度预测交卷与重进均不再错误提示答题。场景 5 题卡用独立入口，未从自然消耗额度走到该卡，未进行购买。
- [同源未签名 Release](../../../output/i18n-20261213/wave64/404D/paired.log)核对 4,998 项输入，1,013 份 Swift。[主包与扩展](../../../output/local-test-runs/ea8b3e7a57a44dbd81f35c4d6cda8ffe/evidence/language.json)仅简中，704 张共用图、74 张缩略图、零试点文件。[Debug](../../../output/i18n-20261213/wave14/bundle-zdfu.json)与 404D 验包记录一致。快照之外另有 7 份并行变更，涉及仪表、球房、控制布局、走位和测试，未计入本次。
- [跨批索引](../../../output/i18n-20261213/evidence.html)新增 20 条至 952 条，无删除。[按方法、机型和系统分组](../../../output/i18n-20261213/wave64/396D/index-check.log)共 424 组，421 组最近一次通过。4C 旧基线和 398D 的两项 SE 第三代失败仍保留。[56 批跟踪](../../../output/i18n-20261213/wave64/396D/current/matrix.tsv)仅描述局部覆盖，不能折算为项目进度。待受管设备可用后复测第三代的两个用例，另留真机朗读和其他球位。
