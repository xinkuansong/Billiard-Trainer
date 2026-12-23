# 1415 年龄确认、游客入口与登录弹层

R01 可补引导末步、游客返回登录、受限状态关闭再开三条导航。T15 仅可据此修订备注步骤。受管模拟身份与真实审核访问分开，不能把这批计作 rates 同包验收。

## 原件与范围

下文 A 为 [output/age-exit-1222](../../../../../output/age-exit-1222/)，E 为 A/verified/evidence，R 为 [output/product-handbook/tech12/rates](../../../../../output/product-handbook/tech12/rates/)。所有 Swift 行号按 A/snap1/source。L 指 [E/tests.log](../../../../../output/age-exit-1222/verified/evidence/tests.log) 行号，P 指 CuePhysUITests/P8_ProfileSettingsUITests.swift。

- A/verified/job.json 第 1 行 sequence 1415、succeeded、退出 0。E/test-summary.json 第 1 行 iPhone 17 Pro 模拟器 iOS 26.2，11 过、0 败、0 跳。L28、39、41 三个单元，L140、277、440、722、887、1008、1133、1248 八个 UI。E/tests.xcresult 在本地。P9–29、1628–1663 使用隔离身份、内存存储、模拟登录和首启夹具。
- 逐个重算 E/evidence-sha256.json 的 1,416 个文件，连清单共 1,417 个和 A/verified/worker.log 按 scripts/mac_mini_queue.py 第 147–159、709–733 行重算，与 A/verified/cleanup-receipt.json 的证据及任务摘要相符。E/lease-after.json 状态 deleted。A/verified/cleanup-response.json 第 1 行当时仍标 retained，不能由此证明远端最终回收。本次未查远端。
- [A/shots/index.json](../../../../../output/age-exit-1222/shots/index.json) 2–109 行共 12 张，A/shots 同名 PNG、A/attach1 所指原图与各自摘要一致。人工对照 A/overview.png、details.png、extra.png。A/handbook-finish.json 第 1 行 AGE.EXIT.1222，78eec9f97c99bbd841b0，未映射新报告。[专项记录](../../../../ui-reviews/UR-20261222-age-exit.md)第 7–21 行及 tasks/PROGRESS.md 第 498 行，真机待验。tasks/IMPLEMENTATION-LOG.md 第 1–3 行、tasks/UI-IMPLEMENTATION-SPEC.md 第 1、3947–3949 行与 docs/00-讨论记录.md 第 2744–2746 行为决定与登记。

## 可复用的路径

|路径|实测边界|定位|
|---|---|---|
|引导末题|默认字号七档，55 岁及以上可选，确认后先体验到训练首页。未满 14 返回修改保留选择，确认后直接到训练首页，无 Apple 登录。从我的进入受限说明。未执行一轮训练。|CuePhysUITests/OnboardingProUITests.swift 130–174、P1763–1789，L1133、1234–1248。shots/last、intro、confirm、restricted、exit，后缀均为 .png|
|改正后游客返回登录|未满 14 返回，改 25–34 并确认，先体验，到我的点「退出游客模式」，模拟 Apple 后选仅本机，出现账号栏。脚本对年龄询问为条件点击。此条日志检查 2 秒未点年龄即到同步选择，不能要求每次都出现询问。|P1656–1663、1733–1760，L816、850–887，shots/guest.png|
|跳过资料后登录|四次跳过，模拟 Apple，实际点「已满 14 周岁」，开启云同步，再出现独立合并选择，点「不合并」回训练并见账号栏。仅验证有游客数据夹具时的界面选择。|P1628–1663、1685–1699，L959–1008|
|受限退出|深色，Apple 入口选未满 14。我的顶部仍写「退出游客模式」，点后无 Apple，点「年龄信息有误」出现联系方式，点继续使用，重开仍受限，再关。未点击邮箱、发信或完成纠错。|P178–208，L231–277。shots/dark、profile-dark、exit-dark、help|
|登录前询问|浅色微信入口两选项宽高误差不超过 1 点，纵向分离，取消后 Apple 可点，再先体验回游客。另一独立启动模拟 Apple 选已满后见同步提示并选仅本机。最大辅助字号 Apple 入口滑到取消，关闭后可点 Apple，截图顶部标题部分滚出。两种颜色所见选项区域均无下层按钮透出。|P210–258，L128–140、347–357、418–440，shots/light、dark、large|
|无微信客户端|夹具保留微信按钮，简中、繁中、英语确认年龄后均见安装提示，两个授权入口仍启用，先体验返回游客栏。|P88–118，L527、620、710、722|
|年龄边界|北京日期满 14 当天零点及前一秒，模拟儿童或无声明旧会话启动不请求资料、无同步、恢复失败。人为改旧保存日后临时限制解除，游客记录仍不可导入，所有者不变。|CuePhysTests/AuthStateTests.swift 482–530，L28、39、41|

实现定位为 CuePhys/Features/Profile/Views 下 FirstRunProfileView.swift 第 85–105 行、ProfileView.swift 第 220–250 行、LoginView.swift 第 23–51、264–294、330–370 行及 CuePhys/Data/Services/AuthState.swift 第 208–234 行。授权由弹层关闭回调承接，取消无年龄决定。允许复用年龄回答还受是否可导入与本机限制影响。此为静态核对，未另验证手势下滑、真实授权回调时序或真实跨日。

[T15 第 32 行](../../../../test-plans/TP-P8-CuePhys-1.0.md#L32)仍缺独立人员从空安装只凭双语备注完成游客练习、真实账号、会员、恢复和删除。审核访问材料另核。未证实真实登录、同步落库、接受合并、购买、人工纠错、iPad 或其他系统布局。未重跑、同步或签收。

## 与 rates 对照

E/snapshot-manifest.json 与 A/snap1/manifest.json 同摘要，1415 快照为 `ae10805c954642c335d2beb23715bc32f99afeeead4eca2a1a3e7eadc6db26df`。R/freeze.log 及 R/snapshot/manifest.json 为同一基础快照。按 R/submit.json 第 1 行，1417 使用 R/manifest-rates.json 的 `30919d57ee5e3b5fff4661d70d4d29e728ae71883201b7b64d1c17b1341dbaa2`。两清单 5,282 路径一致，5,278 文件记录相同。其余四项已逐个对照 A/snap1/source 和 R/delta 的实际文件，分别为 CuePhys/Core/Components/BTShareCard.swift、CuePhys/Features/Training/Views 下的 TrainingShareView.swift、TrainingSummaryView.swift 和 CuePhysUITests/V54ScheduleUITests.swift。

以下 SHA-256 已逐个重算，1415 原文件、rates 基础文件、两份送测清单及核实时工作区同值。

|文件|SHA-256|
|---|---|
|CuePhys/Data/Services/AuthState.swift|492d8d039def2083097488ce89477f70f13e166ee1b987745e85941c3f1bd257|
|CuePhys/Features/Profile/Views/FirstRunProfileView.swift|1e088a853cf9ad84e81e709505e3b02c7207782583f9fb1d2cd43f44b99e6d81|
|CuePhys/Features/Profile/Views/LoginView.swift|0abc9b48eb0740279a64162f293250d0840096f0ceb2acb17cadc5f2c4aa52ee|
|CuePhys/Features/Profile/Views/ProfileView.swift|4cfaf97ac8adec052c9c3c2a2cb1906236e3d52f92ea9daf9d113989b687e427|
|CuePhysTests/AuthStateTests.swift|ba51b77f6ee19e3de568fd794d07c92e7a8baeb9904f37940d0d7a7ca0bdcfa1|
|CuePhysUITests/OnboardingProUITests.swift|b7b2dfbfddf70bf299038e6af47e53ed0d94d370b8256c31391e570a5f5fb516|
|CuePhysUITests/P8_ProfileSettingsUITests.swift|e617dca074b1ae847a061d21489e912d27e8022205843a5f776ad6cb9dfb8fa6|
