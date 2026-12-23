# 212D · 切换语言后，连续返回两级

[完整方案](../PLAN-v1.md#7-验收与停止条件) · [人工项](HUMAN-ACCEPTANCE.md) · [旧返回记录](WAVE210.md)

这一批核对「我的」下的原生页面。相对 210D 最后一份冻结源码，仅调整[账号相关测试](../../../CuePhysUITests/P8_ProfileSettingsUITests.swift)和[本地会员测试](../../../CuePhysUITests/OnboardingProUITests.swift)。应用代码保持该版。界面由真实导航进入，账号为内存库中的微信登录样本，会员商品由本地 StoreKitTest 提供。未向真实用户发起登录或扣费，未在商店操作。

## 先区分哪个按钮

- 进入个人信息、账号安全、通用设置、关于与反馈和 Pro 权益时，「我的」没有可用作返回名称的父标题。英文系统返回键的辅助名称应为 Back。点按后检查个人页原入口或原账号仍在。
- 在「语言」页从简中切至繁中、英文，再切回简中。每次核对当前选项和返回按钮，实点返回「一般設定」「General」「通用设置」，再返回「我的」。重进资料与账号安全，核对原用户名、微信仍已绑定，Apple 仍未绑定。没有点绑定或注销。
- 本地模拟永久会员进入权益页，恢复购买，核对提示及交易仍为一笔。关闭提示后再操作返回按钮，核对个人页显示相同权益。恢复提示显示期间，底层导航栏可在控件树中找到，不作此时可点击的证据。

## 常规机

iPhone 17 Pro、iOS 26.2 的 [ZDAS 三项测试](../../../output/i18n-20261213/wave14/review-zdas/tests.json)通过，零跳过。[29 对原图和控件树](../../../output/i18n-20261213/wave14/review-zdas/index.html)与[全屏缩览](../../../output/i18n-20261213/wave64/212D/zdas-pages.png)已核。左上为系统箭头，标题居中。选取的 24 处返回区域均为 44 × 44 pt。关于页的版本、反馈和协议入口可同屏，逐语首尾截图相同，不重复计作两个布局。英文切语后的[语言页](../../../output/i18n-20261213/wave14/review-zdas/language-binding-picker-en.png)和[上一级](../../../output/i18n-20261213/wave14/review-zdas/language-binding-general-en.png)分别读到 General、Back 两个辅助名称，通用设置的右侧更多菜单取到 Apply settings across screens。未实听朗读。[本地恢复提示](../../../output/i18n-20261213/wave14/review-zdas/language-membership-restored-en.png) · [返回后的会员行](../../../output/i18n-20261213/wave14/review-zdas/language-membership-return-en.png) · [构建归还](../../../output/i18n-20261213/wave14/remote-zdas/cleanup-receipt.json)。

## 旧图检索遗漏

[英文页面中文线索](../../../output/i18n-20261213/english-labels.html)按原图和控件树摘要、机型、系统与文件名复核。原先只接受文件名结尾的语言标记，现也识别场景名前单独的 en，排除同时带 zh 的文件。新增导航栏范围和栏标题检索。按控件树缩进归属，离开上级或切到同级后结束，不要求按钮有 BackButton 标识。标题来自树中的系统标识，能否看见仍以原图为准。

按 210D 时点的存档，原筛选覆盖 1,258 对图和树，改后为 1,584 对，按文件名、机型和系统各取最近一张，分别为 667、825 对。原有 33 条带 BackButton 的记录外，导航栏内还有 24 条未带该标识的返回记录、1 条应用设置菜单、4 条系统搜索按钮。扩充文件名匹配后多出 15 条返回记录，分布在母球速度分级 7 张、拍照建球形 5 张、训练心得 2 张、编辑补记 1 张。均为旧记录，不据此断言当前界面出错。

[原范围 62 条](../../../output/i18n-20261213/wave64/212D/before.tsv) · [扩充后 77 条](../../../output/i18n-20261213/wave64/212D/expanded.tsv) · [检索与归档工具的 33 项测试](../../../output/i18n-20261213/wave64/212D/unit.log) · [四种宽度下的导航栏筛选、检索和原件链接](../../../output/i18n-20261213/wave64/212D/browser-extra.log)。同一路径的接续验证不覆盖旧截图中的横屏、辅助字号、不同账号和最小化叠层。

## 小屏和版本差异

iPhone SE 第三代、iOS 17.0 的 [ZDAT 三项测试](../../../output/i18n-20261213/wave14/review-zdat/tests.json)通过，零跳过。[29 对原图和控件树](../../../output/i18n-20261213/wave14/review-zdat/index.html)与[全屏缩览](../../../output/i18n-20261213/wave64/212D/zdat-pages.png)已核。[英文语言页](../../../output/i18n-20261213/wave14/review-zdat/language-binding-picker-en.png)左上可见 General，中间为 Language，按钮范围 90 × 44 pt。简中和繁中显示本地化上级标题，均为 100 × 44 pt。再返回一级，[英文通用设置](../../../output/i18n-20261213/wave14/review-zdat/language-binding-general-en.png)只显示箭头，辅助名称 Back。五个一级页的英文导航栏未见中文返回词，最宽的 About and feedback 仍完整。关于页同样首尾同屏。会员恢复提示为系统浅色弹窗，英文按钮为 OK。关闭后点返回，原会员状态仍在。[设备回执](../../../output/i18n-20261213/wave14/remote-zdat/cleanup-receipt.json)。

两套系统使用[同一份冻结源码](../../../output/i18n-20261213/wave64/212D/versions.log) a0a4e89f37，[6 次执行](../../../output/i18n-20261213/wave64/212D/events.tsv)均通过。[48 张导航栏对照](../../../output/i18n-20261213/wave14/review-212.html)含全部三语，原图和树可逐一打开。[按钮范围](../../../output/i18n-20261213/wave64/212D/nav.tsv) · [浏览检查](../../../output/i18n-20261213/wave64/212D/review-test.log) · [主批追踪](../../../output/i18n-20261213/wave64/212D/current/matrix.tsv)。

[77 条旧记录对照](../../../output/i18n-20261213/wave64/212D/resolution.tsv)中 48 条有本轮同入口实测，10 条可比对已有瞄准点表和双球形证据，4 条是搜索栏的系统取消和清除控件，15 条进入训练与拍照等后续核查。按截图名去重时仅 10 条由同名新证据替代，[余下 67 条](../../../output/i18n-20261213/wave64/212D/after.tsv)仍可回查。没有将异名新图覆盖旧失败，也没有将同入口等同于每种旧状态均已复验。
