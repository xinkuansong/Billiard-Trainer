# R08 / T15　首次访问独立桌面核对

2026-12-21 · 仅按仓内资料和本地源码走读，未运行 App，未访问任何服务。结论为旧备注缺步骤，以下修订稿可供候选实测。R08、T15 仍待核。

## 旧稿在哪一步会卡住

- [访问方案](../../../launch-20261110/审核访问方案-20261211.md)描述了场景，但从介绍直接跳到游客会漏掉运动、球龄、性别、年龄四页。资料页的跳过只前进一页。选未满 14 岁会直接进入本机模式，已提供符合条件的年龄回答时可能不再弹窗。详见 CuePhys 下的 App/RootView.swift 184–209、Data/Services/FirstRunProfileFlow.swift 61–75、Features/Profile/Views/FirstRunProfileView.swift 14–38、148–159 和 LoginView.swift 268–301。
- 旧内购备注（output/asc-iap-review-20261211/review-notes.txt）把英文入口写成 Permanent Membership，词表为 Lifetime membership。Pro benefits 也按词表大小写修订。中文段缺双账号条件，固定售价不宜当作审核操作依据。未开通和已开通的入口不同，年龄受限时可能只显示无法恢复的说明。核对 Core/Localization/CueLanguage.swift、CueLanguagePilot.json 及 Features/Profile/Views 下 ProfileView.swift 220–251、360–449，SubscriptionView.swift 179–198、264、437–448，SubscriptionStatusView.swift 71、161。英文稿保留中文锚点，英语词表存在不能证明目标包已启用英语。
- [询问稿](../../../launch-20261110/Apple-审核访问询问稿-20261212.md)用于询问可接受的访问方式，不能当作登录资料。旧稿未给可操作的 Pro 检验或清晰的退出、删除顺序。下文选取练习中可验证的模式差异。依据 Features/AngleTraining/Views/AngleHomeView.swift 328、350，SceneAimingView.swift 443、616–642，Features/MultiBallPractice/MultiBallPracticeView.swift 86–88、134–151，Core/Components/BTDailyLimitGate.swift 168–180。注销提示见 Features/Profile/Views/SettingsView.swift 及 Core/Localization/CueLanguage.swift 1888–1893、2034–2035。

## 中文审核备注候选

1. 首次打开可点「跳过」略过介绍，再逐页跳过四个资料问题。选「暂不登录，先体验」。进入「练习」找到「角度练习」，使用默认设置开始，输入角度并提交，逐题完成一组，查看结果后返回。游客记录保存在本机。
2. 点「我的」顶部游客头像所在行，阅读协议和隐私政策后选「通过 Apple 登录」。无需安装微信。如询问年龄，请如实回答。未满 14 周岁只能本机训练。使用符合年龄条件的测试身份完成系统授权。若提示尚未关联，首次使用选「创建新账号」，按提示再次授权。已有账号请使用原登录方式。
3. 同步可选。若同意将测试数据上传至中国大陆服务器，选「开启云同步」，如提示归并游客记录，选「合并并同步」。也可在「我的 → 数据管理」开启「训练数据云同步」并点「立即同步」。收藏、计划和训练安排仅存本机。不开启同步也可测试会员。
4. 登录后进入「我的 → 永久会员」，核对当地价格，在审核沙盒点「解锁 Pro」并确认一次性购买，无自动续费。等待权益确认，不要重复付款。开通后进入「练习 → 多球走位 → 持续练习 → 开始练习」，检查可以进入球桌。
5. 「我的 → 退出登录」，用原方式重新登录同一 CuePhys 账号，并保持原 Apple 购买账号。在「我的 → Pro 权益」点「恢复购买」。若仍显示「永久会员」，从该页恢复。核对权益和持续练习。如有问题，进入「我的 → 关于与反馈 → 意见反馈」。
6. 最后仅对允许永久删除的测试账号使用「我的 → 账号安全 → 注销账号 → 确认注销」。账号和云端数据将永久删除，新账号不能自动恢复原账号的会员。按结果提示处理后续授权事项。

## English review notes candidate

1. On first launch, tap Skip tour (跳过), then Skip (跳过) on each of the four profile questions. Choose Continue as Guest (暂不登录，先体验). Open Practice (练习) → Angle practice (角度练习). Start with the defaults, enter and submit an angle for each question, then review the results and return. Guest records stay on the device.
2. Tap the guest row at the top of Profile (我的). Read the terms and privacy policy, then choose Sign in with Apple (通过 Apple 登录). WeChat is optional. Answer any age prompt truthfully. Users under 14 can only practice locally. Authorize an eligible test identity. If it is new and unlinked, tap Create a new account (创建新账号) and authorize again if prompted. Returning users should use their original sign-in method.
3. Sync is optional. If you agree to upload test data to servers in mainland China, tap Turn on sync (开启云同步), then Merge and sync (合并并同步) if prompted. You can also enable Sync practice data (训练数据云同步) in Profile → Data Management (数据管理) and tap Sync now (立即同步). Favorites, plans and schedules stay on the device. Pro works without sync.
4. Open Profile → Lifetime membership (永久会员). Check the displayed price and select Unlock Pro (解锁 Pro) in the review sandbox. Confirm the one-time purchase. It does not renew. Wait for confirmation and avoid paying again. Open Practice → Multi-ball position play (多球走位) → Continuous practice (持续练习) → Start (开始练习) and check that the table opens.
5. Tap Profile → Sign out (退出登录). Sign back into the same CuePhys account using the original method. Keep the same Apple Account for purchases. Open Profile → Pro benefits (Pro 权益), or Lifetime membership if still locked, and tap Restore Purchases (恢复购买). Check Pro and Continuous practice again. For help, open Profile → About and feedback (关于与反馈) → Send feedback (意见反馈).
6. Only after testing, use a disposable account authorized for permanent deletion. Open Profile → Account Security (账号安全) → Delete account (注销账号) and confirm (确认注销). This permanently deletes the account and its cloud data. A new account cannot automatically restore the previous membership. Follow any remaining authorization instructions.

## 最小补证

- [T15 记录表](../../../test-plans/TP-P8-CuePhys-1.0.md)由未参与开发的人在同一签名候选上分语言从空安装独立复现。只给对应备注，记录 build、系统、语言、网络、首个卡点、真实按钮及脱敏结果。先核无微信路径。第二设备以同号开启同步，核对该组角度成绩，再分开测错号、重装恢复和撤销。注销另用可删除身份或放在全部依赖完成后，记录云删除与 Apple 撤权各自结果。登录、真实沙盒和跨设备均未在本轮执行。
- [R08 总控](../../../launch-20261110/2027-01-01/README.md)仍缺可用完整访问安排及登录字段依据、有效审核联系人。自助 Apple 登录与沙盒购买能否被接受尚未确认。维持现有身份入口，不新增密码、预授权会员或调试方式。事先咨询仅为备选，无须等待咨询才能准备实测。商店保持暂停，恢复、外联和提交各按授权执行。
