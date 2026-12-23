# T15 独立桌面走查

## 初读留档

仅看两语候选正文，按以下顺序理解。

1. 跳过介绍和四题 → 游客 → 练习 → 角度练习 → 默认开始 → 重复填角度、提交 → 结果 → 返回。不知道提交后是否自动换题。
2. 我的顶部游客行 → 读协议 → Apple → 如实回答年龄 → 系统授权 → 未关联则建号再授权。读完协议要不要勾选？若只能本机训练，后面应停止。
3. 自愿开启同步 → 合并，或到数据管理立即同步。跳过同步时找哪个按钮？
4. 我的 → 永久会员 → 核价 → 沙盒解锁 → 等待确认 → 练习 → 多球走位 → 持续练习 → 开始。没说如何确认成功，已开通时是否跳过购买。
5. 退出 → 同身份重登、购买 Apple 账号保持不变 → Pro 权益或永久会员 → 恢复 → 重查持续练习。有疑问去反馈。退出时是否要处理本机记录？原本就有权益，怎样区分恢复成功？
6. 最后用可永久删除的账号到账号安全注销。可能被读成临时换账号，如何核对当前账号？本机数据、购买和剩余授权分别怎样处理不清楚。

两语主线一致。英文括号像中英按钮对照，初读默认英文设备能看到相应英文按钮。

## 对照结论

初读对象为 [REVIEW.md](../../resolution/access/REVIEW.md) 两段正文，SHA-256 为 `57f1e98bf2b17eb6b6541c92861a55697a266cb19c03938ebee3d21d6179b611`（全文件）。先保存初读判断，再看上半部、索引、源码与历史材料。QA 子任务已知核对主题。对应资料代 09dccc3900253e5f3888 的 inventory.testcase.t15 和 [T15](../../../test-plans/TP-P8-CuePhys-1.0.md)。本轮实际走过的 App 步骤为 **0/6**。没有启动、登录、支付、恢复、同步、注销、联络或操作商店。仅供候选实测准备，未通过 T15，R08 访问安排仍待核。

**首要修订是语言。** CuePhys/Core/Localization/CueLanguage.swift 9–15 非 DEBUG 只启用简体中文。下表英文来自同目录 CueLanguagePilot.json 的 en 词表，用于辅助理解，目标签名包语言未现场核验。不能要求英文系统下寻找英文 App 按钮。系统授权及购买面板语言另计。

|步骤|可对照的中文 / 英文|证据及缺口|
|---|---|---|
|1 首次进入|跳过 / Skip tour，再跳过 / Skip 四次，暂不登录，先体验 / Continue as Guest。练习 / Practice → 角度练习 / Angle practice → 开始训练 / Start → 答题 / Answer → 输入并提交 → 下一题 / Next → 总结 / Summary|App/RootView.swift 184–201，Profile/Views/OnboardingView.swift 109、FirstRunProfileView.swift 34。AngleTraining/Views/AngleHomeView.swift 328、SceneTrainingSettings.swift 177、SceneAimingView.swift 436–443、538–542、607–613。OnboardingProUITests.swift 175–187 有四次跳过。缺空安装全组完成和本机成绩。|
|2 授权|我的 / Profile → 游客模式 · 点击登录 / Guest mode · Tap to sign in → 通过 Apple 登录 / Sign in with Apple → 如出现年龄问题，如实选择 → 若未关联且首次使用，创建新账号 / Create a new account|ProfileView.swift 129–135、220–251，LoginView.swift 37–55、152–180、276–301。登录即同意，无额外勾选。未满 14 岁或暂不回答时留在本机。P8_ProfileSettingsUITests.swift 178、1672 起为模拟路径，缺真实系统授权和再次授权结果。|
|3 同步|仅保存在本机 / Keep local，或开启云同步 / Turn on sync → 合并并同步 / Merge and sync。数据管理 / Data Management → 训练数据云同步 / Sync practice data → 立即同步 / Sync now|LoginView.swift 483 起，P8_ProfileSettingsUITests.swift 1015、1065、1672 起。未证实本次游客成绩实际归并、上传或第二设备可见。|
|4 购买|永久会员 / Lifetime membership → 解锁 Pro · {price} / 一次性（Unlock Pro · {price} once）。Pro 权益 / Pro benefits，永久有效 / Lifetime access。练习 → 多球走位 / Multi-ball position play → 训练量 / Practice volume → 持续练习 / Continuous practice → 开始练习 / Start|ProfileView.swift 360–396、SubscriptionView.swift 437–448。AngleHomeView.swift 350、MultiBallPractice/MultiBallPracticeView.swift 86–89、134–151 允许免费有限局数，进桌本身无法证明 Pro。需核持续练习保持选中。未见本轮真实沙盒交易。|
|5 重登恢复|退出登录 / Sign out → 原方式重登 → Pro 权益或永久会员 → 恢复购买 / Restore Purchases。另有订阅管理 / Manage subscription 分支。关于与反馈 / About and feedback → 意见反馈 / Send feedback|ProfileView.swift 360–396、445–449，SubscriptionStatusView.swift 154–171、197–200，SubscriptionView.swift 261–274、568–571，Data/Services/SubscriptionManager.swift 696–740。取消或忙时可无提示。OnboardingProUITests.swift 546–587 用 StoreKit 测试会话、模拟账号，恢复从预览直达，无法覆盖同号退出重登或重装。缺真实恢复结果。|
|6 删除|账号安全 / Account Security → 注销账号 / Delete account → 确认注销 / Delete account。英文词表两次同名|SettingsView.swift 128、734–764，CueLanguage.swift 1888–1893、2034–2035。P8_ProfileSettingsUITests.swift 1319–1329 打开确认再取消。云端删除返回后尝试保留本机记录，Apple 撤权可能需手动处理。缺可删除身份的真实云端、设备和撤权分项结果。|

源码路径从 CuePhys 起，功能目录从 Features 起，Profile 文件从 Features/Profile/Views 起，测试从 CuePhysUITests 起。仅查测试源码，未把断言算作运行结果。实际目视复查两张历史原图，均不代表当前目标包。

- `output/login-appearance-phone-r4/screenshots/LoginAppearanceUITests-testLoginLayoutAndAnonymousExit---login-after-light-7.png` 有 Apple、微信和登录即同意提示。游客文案仍为「暂不登录，匿名使用」，已与当前 loginGuest 不同，不能证明无微信环境。
- `output/pro-benefits-20261205/small-live.png` 显示「Pro 权益」「PRO · 已解锁」，画面未覆盖恢复按钮或交易结果。

## 可直接并入候选的补句

沿用原文的年龄、服务器地区、同步范围、双账号、一次性购买、反馈和不可逆警告。英文段首建议加 “Use the Chinese labels in parentheses to find controls in CuePhys. Apple system prompts may appear in your device language.”

1. 默认设置点右上角「开始训练」。每题先点「答题」，输入并提交角度，再点「下一题」，最后点「总结」。\
   Tap Start (开始训练) at the top right. For each question tap Answer (答题), enter and submit an angle, then tap Next (下一题) or Summary (总结) on the last question.
2. 在「我的」顶部找「游客模式 · 点击登录」。登录即表示同意页面所列协议。未满 14 周岁或暂不回答时，仅进行本机练习。\
   Tap the guest row (游客模式 · 点击登录) in Profile (我的). Signing in means accepting the agreements shown. If under 14 or declining to answer, continue with local practice only.
3. 如出现同步询问且不上传，选「仅保存在本机」。\
   To skip uploads, choose Keep local (仅保存在本机) if prompted.
4. 已有永久权益可跳过购买。仅在审核沙盒核对「解锁 Pro · 当地价格 / 一次性」后确认。出现「请核对购买账号」或等待确认时不要重复购买。进入多球走位，在「训练量」选中「持续练习」后点右上角「开始练习」。\
   Skip purchase if lifetime access is already active. In the review sandbox, check the one-time price on Unlock Pro (解锁 Pro) before confirming. Do not repurchase if asked to check your account or wait for Apple. Under Practice volume (训练量), select Continuous practice (持续练习) and tap Start (开始练习) at the top right.
5. 重登后先记下权益状态，再点「恢复购买」。核对「已恢复购买，Pro 功能已解锁」提示和持续练习。\
   Note the Pro status after signing back in, then tap Restore Purchases (恢复购买). Check for “已恢复购买，Pro 功能已解锁” (Purchases restored. Pro is unlocked.) and recheck Continuous practice.
6. 确认当前登录的就是获准永久删除的测试账号，否则停在确认前。仅尝试保留本机训练记录。若提示需手动停止 Apple 授权，请按提示处理。\
   Before confirming, verify that the signed-in account is disposable and authorized for deletion. Otherwise, stop. Local training records may not be retained. Follow any prompt to revoke Sign in with Apple manually.

下一步需另一位未读对照表的测试者，仅拿单语备注，在同一签名候选分别空安装，记录语言、首个卡点和各步脱敏结果。两语备注与两语界面分列。重登已自动恢复时另记，不能用已解锁画面证明购买恢复动作。保留原计划的错号、重装和跨设备检查，账号删除放最后并隔离身份。无访问安排、联系人或审核方确认材料，不能推定自助登录已被接受。
