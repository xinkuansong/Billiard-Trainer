# 训练帮助、心得与会员重试

2026-12-16 · [验收条件](../PLAN-v1.md#7-验收与停止条件) · [人工验收](HUMAN-ACCEPTANCE.md) · [上一批](WAVE206.md)

## T4、E1 换手机时的记录恢复

[训练帮助](../../../CuePhys/Features/Training/Views/Utilities/TrainingHelpView.swift)原先提示到“我的 → 数据管理”重试，链接却调用无参数的 SettingsView，实际落到通用设置。现在链接与[个人页](../../../CuePhys/Features/Profile/Views/ProfileView.swift)使用同一个数据管理页面。按[现有账号状态](../../../CuePhys/Data/Services/AuthState.swift)及[合并条件](../../../CuePhys/Data/Services/AccountDataCoordinator.swift)判断提示，保持账号权限、合并选择和传输范围不变。

| 状态 | 应看到的内容 |
|---|---|
| 普通游客 | 说明旧机登录、开启同步、按提示合并及新机使用同一账号。收藏、计划与训练安排仍保存在本机。数据管理页没有同步开关。 |
| 当前只能在本机训练 | 沿用登录页的年龄限制提示，不引导登录和上传。 |
| 已可登录，但这份游客记录只能保留在本机 | 明示以后登录也不会合并这些记录。与当前能否登录分开判断。 |
| 离线账号 | 数据管理页提示联网重试，保留原账号身份。 |
| 已登录账号 | 原有云同步开关，开启后才显示立即同步。测试不触发真实同步。 |

## T4 同日记录

[三语界面用例](../../../CuePhysUITests/TrainingUtilitiesUITests.swift)使用隔离的内存库。先查无匹配结果，再查“重心”，进入当日详情核对 16:30 与 10:30 两条笔记的顺序和原文。列表按查询匹配，详情按整日读取。[补记保存与回读](WAVE152.md)及[多种数字输入](WAVE190.md)保留原证据。

首轮小屏测试中，分隔符单测在进入第一个标题断言时退出。[崩溃栈](../../../output/i18n-20261213/wave64/208D/journal-crash.txt)指向未托管的训练记录读取动作关系，复现 [FL-033](../../FAILURE-LOG.md#fl-033)。[修订用例](../../../CuePhysTests/TrainingUtilitiesTests.swift)把父记录及两个动作分别插入同一内存库，再关联、保存并在新上下文读回。保留英文逗号、中文顿号、两种查询和原始快照断言，额外核对相关动作 ID 与名称。没有更改生产模型或旧记录。

## E2 本地商品重试

[两个重试入口](../../../CuePhys/Features/Profile/Views/SubscriptionView.swift)共用原商品加载逻辑。[测试](../../../CuePhysUITests/OnboardingProUITests.swift)通过本地 SKTestSession 仅对商品加载注入错误。在没有可购买商品时核对错误提示、方案区重试、底部重试。撤去错误后分别点击重试，检查终身商品 ID、方案和底部显示的同一价格、一次性说明及交易数。未调用真实支付或商店后台。[本地商品目录核对](../../../output/i18n-20261213/wave64/208D/member-catalog.json)。

## 当前验证范围

[内部文案](../../../output/i18n-20261213/wave64/208D/keys-debug.log)与[正式模式](../../../output/i18n-20261213/wave64/208D/keys-release.log)逐键读取各 4,166 项。[离线检查](../../../output/i18n-20261213/wave64/208D/offline-all.log)151 项通过。首份 [Release 构建](../../../output/i18n-20261213/wave64/208D/release.log)尚未包含仅本机记录的补充说明。[第二份](../../../output/i18n-20261213/wave64/208D/release2.log)加入该说明。[第三份](../../../output/i18n-20261213/wave64/208D/release3.log)包含下述模拟器提示修订。三次均在本机按模拟器 Release 配置构建。最终版 4 个相关 App Swift 源文件与当前摘要一致，[主包及扩展](../../../output/local-test-runs/6d882eab4ef944fd968b57c189367c1c/evidence/language.json)只启用简中，试点文件 0 份，704 张共用精讲图、74 张缩略图。未签发上架包。

### ZDAI · 首轮小屏

[iPhone SE 第三代、iOS 17.0、e36d7de4](../../../output/i18n-20261213/wave14/review-zdai/tests.json)运行 10 项，9 项通过，1 项崩溃，零跳过。6 项界面用例全部通过。3 项单测通过，失败的是上文分隔符单测。该批不计整批通过。

[47 对原图和控件树](../../../output/i18n-20261213/wave14/review-zdai/index.html)覆盖三语问答、从五条帮助链接进入对应页面、返回后原条目保持展开、关于与反馈往返、搜索和同日两条笔记。三语模拟已登录账号可见开关，未更改开关。离线另验英文。[英文当天详情](../../../output/i18n-20261213/wave14/review-zdai/language-journal-pair-en.png)显示两条中文原文，日期、时长单位与操作为英文。识别器对这两段中文未识别出来，已直接查看原图，未用 OCR 代替笔记回读断言。

[逐屏核对](../../../output/i18n-20261213/wave64/208D/reading-zdai.tsv)发现，切到[英文第五问](../../../output/i18n-20261213/wave14/review-zdai/language-help-4-en.png)时正文只有开头露出。控件树中正文纵向范围为 603 到 808 pt，窗口高 667 pt。测试滑至链接后才判断是否要补图，先前画面没有证明全文可读。改为在滚到链接后检查正文在导航栏下方、窗口底部以内且与链接不重叠，检查通过后再截图。未改变页面字号和间距。[旧任务 ZDAK](../../../output/i18n-20261213/wave64/208D/cancelled-k/job.json)尚未开跑即由同一份选择器的修订任务替换，不计作测试或通过。

[首轮回执](../../../output/i18n-20261213/wave14/remote-zdai/cleanup-receipt.json)保留原始失败，1,838 份证据逐文件核验。[受管临时设备](../../../output/i18n-20261213/wave14/retire-zdai.log)仅在确认属于该任务、已关机且无租约后归还。

[按各自窗口逐张复核](../../../output/i18n-20261213/wave64/208D/visibility-zdai.tsv)，19 张答案图中有 8 张只露出局部。包括三语的心得、记录恢复，以及英文已登录、离线两种情形。表中负数表示控件边缘超出窗口，链接未入树单独标明。展开后可以继续滚动，首轮截图不足以证明完整呈现。

### ZDAJ · 首轮模拟商品加载

[iPhone 17 Pro、iOS 26.2、a4cdfca4](../../../output/i18n-20261213/wave14/review-zdaj/tests.json)共 8 项，6 项单元通过，两个界面用例均在简中提示核对时失败，均未点重试。[原图和控件树](../../../output/i18n-20261213/wave14/review-zdaj/index.html)与[原始断言对照](../../../output/i18n-20261213/wave64/208D/reading-zdaj.tsv)可复核。已核验 [1,376 份文件](../../../output/i18n-20261213/wave14/remote-zdaj/evidence/evidence-sha256.json)，保留失败包和[归还回执](../../../output/i18n-20261213/wave14/remote-zdaj/cleanup-receipt.json)。

本地商品目录已传给 SKTestSession。两次注入均命中[空商品列表的模拟器分支](../../../CuePhys/Data/Services/SubscriptionManager.swift)，原先预期的是抛出异常的分支。两者提示不同。原模拟器提示断言商店未配置，空列表无法证明这一点。三语现改为陈述模拟器未返回商品，建议检查 StoreKit 配置。修订用例逐语断言完整提示、按钮和价格，并在核对前留图。实际网络异常、超时和正式环境返回空列表的界面仍待分别实测。

### 英文页面里的中文

[检索页](../../../output/i18n-20261213/english-labels.html)新增控件类型和位置筛选。每个窗口按自身边界判断，保留零尺寸、窗口未知和未通过批次，搜索截图时只展开与条件相符的条目。例见[搜索心得](../../../output/i18n-20261213/wave14/review-zdai/language-journal-match-en-tree.txt)。搜索框标题和占位为英文，中文“重心”是输入值，保留原文。仅凭字段里有中文无法判定漏译。另核对原图是否可读，读屏留待实听。

### ZDAL · 同系统小屏复验

[iPhone SE 第三代、iOS 17.0、2137f847](../../../output/i18n-20261213/wave14/review-zdal/tests.json)11/11 通过，4 项单元、7 项界面，零跳过。包含上述崩溃用例、年龄与记录归属、主包读取，以及三语帮助导航和仅本机记录在帮助、数据管理、我的三处的提示。当前年龄受限及离线另以英文实测。账号使用隔离样本，未连接真实账号。收齐 [50 对截图和控件树](../../../output/i18n-20261213/wave14/review-zdal/index.html)，[340 份文件已核验并归还临时构建](../../../output/i18n-20261213/wave14/remote-zdal/cleanup-receipt.json)。

[23 张展开答案的位置检查](../../../output/i18n-20261213/wave64/208D/visibility-zdal.tsv)逐一匹配本批原文与操作名，并按主窗口边界核对。全部正文、链接完整落在导航栏下方且相互无重叠。[英文第五问](../../../output/i18n-20261213/wave14/review-zdal/language-help-4-en.png)正文底缘距窗口底部 108 pt，链接底缘距窗口底部 64 pt。[繁中仅本机记录](../../../output/i18n-20261213/wave14/review-zdal/language-help-local-zh-Hant.png)与[英文年龄限制](../../../output/i18n-20261213/wave14/review-zdal/language-sync-age-en.png)分开留证。另有[35 张提示文字核对](../../../output/i18n-20261213/wave64/208D/reading-zdal.tsv)，控件树全文均命中。OCR 仅帮助定位，未作为通过条件。


[复核工具](check_help_clearance.py)要求 23 张原图和对应控件树逐对匹配摘要，按同一版资源核对全文及链接，拒绝跨窗口拼接、截断和重叠。输出依次为正文距导航栏下沿、正文距窗口底部、链接距窗口底部，单位为 pt。仅适用于这一组可以同屏展示的答案。运行示例在项目根目录执行。

```sh
python3 -B tasks/i18n-20261213/current/check_help_clearance.py \
  output/i18n-20261213/wave14/review-zdal output/i18n-20261213/wave14/work/src-zdal
```

### ZDAM · 重试按钮尺寸

[iPhone 17 Pro、iOS 26.2、113e70cf](../../../output/i18n-20261213/wave14/review-zdam/tests.json)资源单测通过。两个界面用例均确认简中提示修订生效，随后在重试按钮高度断言处失败，未点击。[控件树](../../../output/i18n-20261213/wave14/review-zdam/language-membership-failed-inline-zh-Hans-tree.txt)显示 59.7 × 44.0 pt，[测得高度](../../../output/i18n-20261213/wave14/review-zdam/summary.json)是 43.99999999999994 pt。检查调整为只允许最大边缘坐标处一个浮点间隔的误差，同时核对宽度。未改按钮布局或 44 pt 下限。[边界对照](../../../output/i18n-20261213/wave64/208D/dimensions.log)显示 43.999999999 pt 和 43.99 pt 仍会失败。两次失败记录、两张原图与对应树保留。

### ZDAN · 方案区与底部入口分开记录

[iPhone 17 Pro、iOS 26.2、20080445](../../../output/i18n-20261213/wave14/review-zdan/tests.json)两项中方案区入口通过。三语均先确认商品为空、两处可重试，再恢复本地目录并从方案区重新加载。[方案区六张图的逐项核对](../../../output/i18n-20261213/wave64/208D/offer-zdan.tsv)显示，重试按钮最小宽 47 pt，高 44 pt。重载后终身方案选中，方案与底栏均取同一商品价格 ¥198.00，交易数为 0。该数值仅来自测试目录。

底部入口的简中和繁中两步已跑完。到[英文辅助最大字号](../../../output/i18n-20261213/wave14/review-zdan/language-membership-failed-footer-en.png)时，测试把重试按钮滚到屏幕中间，导致提示开头滚出正文区域。可用高度约 528 pt，提示与重试按钮合高约 431 pt，提示起点 57.3 pt，滚动区起点 174.7 pt。虽然控件树有全文，整项仍计失败。[保留原始失败记录](../../../output/i18n-20261213/wave14/review-zdan/summary.json)。修改测试滚动定位，取提示与按钮的共同范围，保留全文、位置、价格、交易和实际点击断言。界面布局未改。

### ZDAO · 底部入口复验

[iPhone 17 Pro、iOS 26.2、fdab48ba](../../../output/i18n-20261213/wave14/review-zdao/tests.json)仅复验底部入口，1/1 通过。三语均从空商品列表点底部重试，恢复终身商品、一次性说明和原显示价格，交易数为零。[英文辅助最大字号](../../../output/i18n-20261213/wave14/review-zdao/language-membership-failed-footer-en.png)的提示从 233 pt 开始，距滚动区域上沿 58.3 pt。两处重试按钮间距 38.3 pt。[恢复后的画面](../../../output/i18n-20261213/wave14/review-zdao/language-membership-reloaded-footer-en.png)中方案全部可见，按钮显示相同价格。[六张画面尺寸和价格](../../../output/i18n-20261213/wave64/208D/offer-zdao.tsv)。测试仅使用本地商品，不涉及真实支付或商店配置。

## 批次合计与后续

[三语原生画面对照](../../../output/i18n-20261213/wave14/review-208.html)按 17 种情景展示 51 张原图及对应控件树。帮助和账号取 ZDAL，搜索与详情取 ZDAI，方案区取 ZDAN，底部取 ZDAO。检索页与对照页分别在 320、390、820、1440 px 复核布局和链接，见[检索记录](../../../output/i18n-20261213/wave64/208D/labels-final.log)及[对照页检查](../../../output/i18n-20261213/wave64/208D/review-test.log)。

[6 批实际执行明细](../../../output/i18n-20261213/wave64/208D/events.tsv)共 35 次，29 次通过、6 次失败、零跳过。按同一方法和同一系统版本取最近结果，[23/23 组通过](../../../output/i18n-20261213/wave64/208D/cohorts.log)。六次原始失败均保留。共核验 118 对原图和控件树。[分版核对](../../../output/i18n-20261213/wave64/208D/versions.log)确认 ZDAL 到 ZDAM 仅调整模拟器空商品提示与测试，ZDAN、ZDAO 只改测试。六批远端构建和临时设备均已归还。[历次原生界面测试](../../../output/i18n-20261213/evidence.html)按方法、机型、系统版本取最近结果，298/299 组通过，历史失败见 [4C](WAVE196.md#结果汇总与未过项)。各次快照不同，尚待同一候选包联验。

[56 批追踪](../../../output/i18n-20261213/wave64/208D/current/matrix.tsv)中 53 批有局部界面实测，1 批有局部单元测试，2 批仅静态核查。M1 仍待目标语试读及教练核对。另见[人工验收](HUMAN-ACCEPTANCE.md)。云同步、授权和真实设备读屏保持待验。
