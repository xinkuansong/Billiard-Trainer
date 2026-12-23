# 第十一轮 · 历史索引、精讲缺图和袋口试读

2026-12-14 · [完整方案](../PLAN-v1.md) · [上轮原始失败与恢复](WAVE10.md) · [验收规范](../UI-ACCEPTANCE.md) · [术语证据与指认方法](P2-WAVE11.md)

**首课试点估约 89%，全案估约 18%。** [计量与待验项](#进度与边界) · [缺图](../../../output/i18n-20261213/wave11/review-b/index.html) · [常规包](../../../output/i18n-20261213/wave11/review-c/index.html) · [微信不可用](../../../output/i18n-20261213/wave11/review-e/index.html) · [精讲展开](../../../output/i18n-20261213/wave11/review-f/index.html)

## 11A 并行核查

- [H1 诊断](../../../output/i18n-20261213/wave11/index/findings.md)按[原始日志与摘要](../../../output/i18n-20261213/wave11/index/read-log.json)区分后台读取准备与会话恢复。第十轮 B 的两类错误各两次，复验 D 仍有两次读取失败。第五轮 A 在另一组训练事务用例也有 11 次读取失败。均为 iOS 17.0。日志的时间段只能定位关联用例，不能证明是哪一个容器发出。
- [P2 外部资料](P2-WAVE11.md)与[50 杆核对](../../../output/i18n-20261213/wave11/terms/confirm.log)分开。c012 原文为「左侧中袋」，排查时先前脚本预期「左中袋」报错，后按原始字段修正检查，未改稿。两组合计只读核查，未对实际账号发起请求。
- 现在请按[人工验收清单](HUMAN-ACCEPTANCE.md#后续专项试读)发放。以下保留当时使用的[繁中旧稿](../../../output/i18n-20261213/wave11/reader/pockets-zh-Hant.html)和[英语旧稿](../../../output/i18n-20261213/wave11/reader/pockets-en.html)。固定先看名称，再读逐杆说明，台湾与香港使用同一份候选并按地区记录。两张未改动的开局图来自原始母版。工具绑定源、稿件、图片与模板摘要。答卷回看保留文字和点位，不代替真人判断。[四种宽度的交互自测](../../../output/i18n-20261213/wave11/reader-test.log)用自动填入的样例，未当作试读反馈。[模拟答卷回看](../../../output/i18n-20261213/wave11/reader-replay.log)逐份核对四段原话和三个点位。[36 项本地测试](../../../output/i18n-20261213/wave11/unit3.log)覆盖内容和工具，含过期答案、顺序错配、异常坐标、缺图副本隔离和防覆盖。

## 11B 实施与证据范围

基点 b92019aaa 加本轮工作区。[逐文件复核](../../../output/i18n-20261213/wave11/check.log)覆盖正常快照 4,979 个文件。沿用前轮 Xcode 26.2 兼容做法，仅在构建副本拆开 FreePlayView 长表达式。各份快照均走 Mac mini 串行队列，独立临时模拟器。未改磁盘模型版本、迁移、后端、线上配置或发布范围。

### A · H1 首课历史与训练事务

[正常快照 ab886b11](../../../output/i18n-20261213/wave11/manifest-a.json)。验证假设为内存测试库与宿主磁盘库共用模型实例时，可能触发后台读取异常。保持账号切换与后台任务，观察原事务用例的错误日志。两条首课恢复用例还分别通过历史页的读取服务检查恢复后的日期、记录 ID、课程、单位和 2/105 或 4/105，再切到另一隔离身份检查空页，切回原身份复查。未修改历史原文和原有恢复断言。

[25 项断言通过](../../../output/i18n-20261213/wave11/review-a/summary.json)。[原始日志](../../../output/i18n-20261213/wave11/remote-a/evidence/tests.log)中后台准备仍报错 14 次，分别出现在 V36 的 2 个时段和 V54 的 12 个时段。单独新建内存库的 Schema 没解决问题，已撤回 ModelContainerFactory 的试改。

### B · D1、D3 缺图专项

[缺图快照 946c0f8d](../../../output/i18n-20261213/wave11/manifest-b.json)通过[独立副本生成器](stage_missing_guide.py)仅排除 drill_c010_initial.heic，把[缺图与阅读用例](MissingGuideTests.swift)追加到副本的 CueLanguageUITests.swift。原工程和正常包仍需通过全部 704 图检查。故障包不能作为交付包。复现时在仓库根目录执行下列命令生成新目录，按项目受管测试流程在副本选取 testMissingGuideEnglish、testMissingGuideTraditional、testMissingGuideSimplified。

```sh
python3 -B tasks/i18n-20261213/current/stage_missing_guide.py output/i18n-20261213/missing-guide-source
```

沿用[第三轮适用性](WAVE3.md#球桌页面适用性)与[第八轮阅读状态](WAVE8.md)。TP01、02、08、29、32 继承入口、原图与逐杆事实。TP03、04、07、09 按只读长文复核提示与图注。TP10、11、17、22 核对后续图片和全屏读数，不改打点与手势。TP19–21、24、26、27、30、31 继承语言、弹层、页面状态和缓存，复核关闭后仍在原组且保持暂停。TP35、36 按状态记录截图、控件树与未验项。其余沿用只读页判定，没有引入击球、轨迹、求解或编辑能力。

[iPhone SE 3，iOS 17.0，3/3](../../../output/i18n-20261213/wave11/review-b/summary.json) · [实包清单](../../../output/i18n-20261213/wave11/bundle-b.json) · [原始截图与树](../../../output/i18n-20261213/wave11/review-b/index.html) · [回执](../../../output/i18n-20261213/wave11/remote-b/fetch-verification.json)。三语分别以启动偏好进入训练，点暂停再进精讲。繁中和英语的回退提示分别一行和两行，简中无额外提示。三语使用同一简中标题、正文、图注和打点参数。缺图位用界面语言标明，点按无效，全屏从第一杆开始。每一杆核对稳定 ID、页码及读数，7 图无空页。关闭后各自仍为第一杆和暂停状态。

共 22 对原图与树，含三语各 7 个状态和一张共用名称的训练入口。入口同名附件仅索引一份，全部保留在原始结果包。半高弹层初始位置的技术原理部分与浮动箭头重叠，不能判为首屏完整可读。实际滚到开局卡和首杆正文后，各语文字与两箭头交叠为零。[测量](../../../output/i18n-20261213/wave11/layout-b.log)按控件矩形计算，不能推算遮住的字数。

## 11C 正常包与历史读取

[正常快照 f4f6132e](../../../output/i18n-20261213/wave11/manifest-c.json)和[工作区比对](../../../output/i18n-20261213/wave11/check-c.log)。Debug 模拟器中的[测试身份](../../../CuePhys/Data/Models/OwnerIdentity.swift)只在指定单测开始到结束之间替换。切换临时账号不再改动 App 已订阅的身份对象。上下文必须成对设置、恢复，重叠夹具直接报错。Release 和真机保留原单例。未屏蔽读取服务或过滤错误日志。

- [恢复与索引读取](../../../CuePhysTests/V36W3RestoreSyncTests.swift)验证原分及改分后重放、原账号记录、异账号空列表、切回后仍为同一行。额外验证测试期间宿主身份不变，测试结束恢复原对象。
- [事务夹具](../../../CuePhysTests/V54TrainingTransactionTests.swift)沿用原来账号键及保存断言，覆盖同组磁盘子类。首课和事务测试都继续运行真实的读写逻辑。
- [历轮界面索引](../../../output/i18n-20261213/evidence.html)由[脚本](evidence_index.py)按归档回执、任务与快照、日志摘要、设备和逐条用例生成。按用例、机型和系统版本分组，不合并不同版本的通过结论。早期失败保留。可在本地执行 `python3 -B tasks/i18n-20261213/current/evidence_index.py output/i18n-20261213` 更新。

[iPhone SE 3，iOS 17.0，67/67](../../../output/i18n-20261213/wave11/review-c/summary.json) · [逐项日志核查](../../../output/i18n-20261213/wave11/native-audit.json) · [回执](../../../output/i18n-20261213/wave11/remote-c/fetch-verification.json)。本次 66 个单测含身份隔离 1、V36 恢复 15、V54 事务 15、V78 历史读取 8、分页恢复 12、训练落盘 15。覆盖 A 的全部 25 个用例。[原始日志](../../../output/i18n-20261213/wave11/remote-c/evidence/tests.log)中 134020 和后台准备失败均为零。该结果支持测试夹具影响宿主的解释，无法据此推断线上发生过数据损坏或已验证所有真机组合。

另 1 条为正常包英语精讲。[704 张单份配图](../../../output/i18n-20261213/wave11/bundle-c.json)包括开局图。与 B 同机型同系统，独立安装。[原图](../../../output/i18n-20261213/wave11/review-c/index.html)里第四杆标题分两行，正文及读数完整，第四、五杆全屏分别 5/8、6/8。低打点 48% 到 63%，杆速均为 2.2 m/s。通过训练入口时使用关闭按钮。动作库推入页面的返回键另见[第八轮原生导航](WAVE8.md)。

## 11D 小屏展开与 E0 核查

[专项快照 2610c1a5](../../../output/i18n-20261213/wave11/manifest-d.json)相对正常 C 只排除同一张开局图和追加测试。按 DR-382 保留用户确认的右下竖排箭头和末段留白。分别启动 testMissingGuideReadingEnglish、testMissingGuideReadingTraditional、testMissingGuideReadingSimplified。点按上下箭头、段落整框和语言横幅分别验收，沿用 B 的球桌判定。[复核脚本](check_guide_clearance.py)先校验截图和树摘要，再逐项核对窗口与按钮边界。

[D 批 3/3](../../../output/i18n-20261213/wave11/review-d/summary.json)的**功能断言通过，取图失败**。[原图与控件树](../../../output/i18n-20261213/wave11/review-d/index.html)采集早于段落位置断言，仍在滚动。首份简中底部控件树的末段超出窗口，独立[几何检查失败](../../../output/i18n-20261213/wave11/layout-d.log)。[原测试代码](../../../output/i18n-20261213/wave11/MissingGuideTests-d.swift)保留。未修改用户确认的浮动按钮或滚动动画。

### E0 改动前的两份独立核查

- [服务端清单](../../../output/i18n-20261213/wave11/e0api/README.md)与[120 行分类](../../../output/i18n-20261213/wave11/e0api/messages.csv)核对 33 份 JS。原 27 行含两条成功响应、13 条直接错误和 12 条异常。扩扫增加 48 行可能的异常来源，另有 29 处注释、15 条诊断与 1 个训练单位默认值。不能把源代码行数当作用户可见提示数量。
- [客户端核查](../../../output/i18n-20261213/wave11/e0client/E0-CLIENT.md)与[49 行清单](../../../output/i18n-20261213/wave11/e0client/client.csv)按实查基点 b92019aaa 记录。原 50 处已有 1 处移出。两份报告描述修改前的实际快照，主控分别[复核后台引用](../../../output/i18n-20261213/wave11/before-api.log)与[复核本地响应](../../../output/i18n-20261213/wave11/before-client.log)。不连接在线服务。
- 账号的资料及头像失败提示仍需按操作核查。注销完成的后续提醒借用了同步失败标题，需分流。授权时的 401、普通请求的凭据刷新、已明确失效三者不能混用。403 仅凭状态不能认定年龄原因，AGE_CONFIRMATION_REQUIRED 仍需在相应业务入口单列。上述未改。

## 11E 登录和绑定提示

[快照 be02e140](../../../output/i18n-20261213/wave11/manifest-e.json) · [与工作区比对](../../../output/i18n-20261213/wave11/check-e.log) · [Debug 和 Release 语言与提示类型检查](../../../output/i18n-20261213/wave11/check-e0.log)。本批保留 C 的身份隔离，恢复完整资源和常规测试文件。

[APIClient](../../../CuePhys/Data/Services/APIClient.swift)允许错误响应缺少 message。对两个已知识别码和一种未知码分别组合缺字段、null、空串、正常文本，以实际 validatedData 解析合成响应。[改动前](../../../output/i18n-20261213/wave11/decoder-before.log)四组丢码，[改动后](../../../output/i18n-20261213/wave11/decoder-after.log)十二组符合预期。409 的已知分支保留。未关联时仍由登录页让用户自行选择。未知码或空正文不会自动建号。未改请求、授权回调、重试、同步、持久化或后台。

[登录](../../../CuePhys/Features/Profile/Views/LoginView.swift)和[绑定](../../../CuePhys/Features/Profile/Views/SettingsView.swift)保存[提示状态](../../../CuePhys/Data/Services/AuthService.swift)，按显示时语言选文案。微信组件公开[现有失败类型](../../../Packages/CuePhysWeChat/Sources/CuePhysWeChat/WeChatAuthorization.swift)，保留原回调和分享映射。服务端原文留在网络层，不交给这两个页面展示。用户取消静默，未安装、授权超时、已有绑定、已明确过期各有处理。普通网络请求若上游已归并错误，仅显示连接失败。尚未细分的本机授权诊断在简中保留原句，繁中和英语按操作显示概括提示。


[13 条本地提示](../../../output/i18n-20261213/wave11/messages/DEBUG.log)用应用内语言表、错误类型和提示选择代码抽取执行。分别选登录、绑定，核对用户取消、未知服务端提示、连接失败、超时、离线和微信五种错误，逐语读取。同一段取词代码按[非 Debug 编译条件](../../../output/i18n-20261213/wave11/messages/RELEASE.log)执行仍用简中。此项未编译发布包。

[iPhone SE 3，iOS 17.0，61/61](../../../output/i18n-20261213/wave11/review-e/summary.json)含 API 客户端 34、语言 19、微信回调路由 5 和界面 3。[回执](../../../output/i18n-20261213/wave11/remote-e/fetch-verification.json)与[实包](../../../output/i18n-20261213/wave11/bundle-e.json)核对一致。主包和扩展使用同份 539 键/目标语的界面表，主包精讲图仍是 704 张。真实模拟器内以测试参数显示一个已失效的微信入口。模拟器未安装微信，实际点击并确认年龄后走不可用路径。

[三语原图与控件树](../../../output/i18n-20261213/wave11/review-e/index.html)和[位置复算](../../../output/i18n-20261213/wave11/login-geometry.log)显示，每语提示、Apple、微信、游客操作完整入窗，相邻间距均 12 pt，三按钮各高 52、52、44 pt。英语提示宽 318 pt。实际点游客后均回到未登录状态。另两条原用例核对[简中登录入口](../../../output/i18n-20261213/wave11/review-e/wechat-login-entry.png)、[恢复](../../../output/i18n-20261213/wave11/review-e/wechat-not-installed-recovery.png)及[模拟已登录账号的绑定入口](../../../output/i18n-20261213/wave11/review-e/wechat-account-binding-entry.png)。未实测微信或 Apple 授权、网络回跳、真实绑定和合并同步。登录回跳的外部环境仍见[E1 核对表](E1-LOGIN.md)。

另在[语言单测运行期间](../../../output/i18n-20261213/wave11/remote-e/evidence/tests.log#L133)发现一次后台读取 134020。出现时正在执行切换访客并保存一条简中快照的旧语言用例，不在 C 的 67 项中。单独跟进 G。

## 11F 精讲稳定位置取图

[专项快照 860bb955](../../../output/i18n-20261213/wave11/manifest-f.json)相对 E 只排除开局图、追加 UI 测试和更新两份项目规则。保存原始失败后，改为逐段读取边界。要求标题及整段位于关闭按钮下方和箭头上方，连续两次位置相同且文字可点才取图，之后再核对各边界未动。只复验 D 的三个阅读位置用例。


[F 批 3/3](../../../output/i18n-20261213/wave11/review-f/summary.json) · [配图与控件树](../../../output/i18n-20261213/wave11/review-f/index.html) · [位置核对](../../../output/i18n-20261213/wave11/layout-f.log) · [取回校验](../../../output/i18n-20261213/wave11/remote-f/fetch-verification.json)。三语的「技术原理」在展开后回顶时均完整位于箭头上方，简中间隔 76.5 pt，繁中 57 pt，英语 38 pt。点到末尾后，三份最后一段分别距箭头 27.8 pt。所有目标文字与控件交叠为零。限上述阅读位置。半高初始状态仍有部分正文被挡，滚动途中下一段也可能经过箭头，未改变既有布局。

## 11G 首课快照测试的身份隔离

[常规快照 437ba6cc](../../../output/i18n-20261213/wave11/manifest-g.json)与 E 的[差异](../../../output/i18n-20261213/wave11/snapshot-audit.log)为项目规则两份及 [CueLanguageTests](../../../CuePhysTests/CueLanguageTests.swift)。该旧用例在共享对象上切换到测试访客，结束再切回。改为沿用 C 的模拟器身份隔离，检查释放后宿主身份、对象均未改变。保留临时成绩、笔记和唯一简中快照的原有检查。仅复验 E 发生读取错误时正在运行的用例。

[定向复验 1/1](../../../output/i18n-20261213/wave11/review-g/summary.json) · [日志](../../../output/i18n-20261213/wave11/remote-g/evidence/tests.log) · [回执](../../../output/i18n-20261213/wave11/remote-g/fetch-verification.json)。本次未再出现 134020 或后台准备失败。[实包资源摘要](../../../output/i18n-20261213/wave11/bundle-g.json)与 E 一致。只说明该用例单独执行时未复现，没有将 G 当作 E 的全套复验。七批均取回并核对结果后释放构建副本。[分批结果](../../../output/i18n-20261213/wave11/native-audit.log)保留 A 的 14 次和 E 的 1 次报错。

## 进度与边界

- 按[第八轮粗估权重](WAVE8.md)与[第十轮对照](WAVE10.md)，五条首课路径分别为语言偏好 90%、在练切换 85%、精讲 90%、保存与恢复 90%、旧数据和异常回退 90%。后两项各上调 5 个百分点。新增的证据是重放后历史可查、换号不可见、切回不重复，以及开局图缺失时可读七杆。M1 估约 89%，乘以暂定 20% 权重，全案约 17.8%（约 15% 到 20%）。M2–M4 未计入。仅是工作量估计。
- [工作区试点](../../../output/i18n-20261213/wave11/pilot.json)含每目标语 539 个界面键，教学字段 96/3,988。[离线候选](../../../output/i18n-20261213/wave11/drafts.json)含试点 249/3,988。未新增随包图或扩大开放语种。
- [界面证据索引](../../../output/i18n-20261213/evidence.html)汇集 174 次执行，保留历史 23 次失败。按机型、系统版本和用例分为 92 组。91 组最近一次断言通过。第四轮 C 仍保留旧基线失败，各组并非同一构建。D 的断言通过不代表取图通过。页面在[四种宽度](../../../output/i18n-20261213/wave11/index-test.log)检查 149 个去重链接、搜索和筛选。另有 [36 项本地检查](../../../output/i18n-20261213/wave11/unit5.log)。
- 未保存的进行中成绩与心得仍不能跨进程恢复。新记录仍按原文保存，旧记录不重译。教练和地区读者复述、真机 VoiceOver、锁屏及灵动岛、真实账号授权与往返仍待验。下一步保留首课的语言切换和兼容边界，继续 E0 资料、头像和注销后提示分流，以及 P2 分地区复核。商店工作保持暂停。
