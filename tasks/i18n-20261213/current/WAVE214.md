# 214D · 训练心得、训练提醒和编辑补记

[原生页与控件树](../../../output/i18n-20261213/wave14/review-zdaw/index.html) · [原有英文记录](WAVE212.md) · [人工验收](HUMAN-ACCEPTANCE.md)

## 原因与修改

从训练首页的更多菜单推入训练心得、训练提醒，首页隐藏了导航标题。记录详情使用居中自定义标题，继续推入编辑补记时也没有 UIKit 可采用的上级标题。英文内部模式下，系统可能沿用启动时的简中返回名称。先前的[心得列表](../../../output/i18n-20261213/wave14/review-zce/language-manual-en-journal-tree.txt)、[空页](../../../output/i18n-20261213/wave14/review-zce/language-manual-en-empty-tree.txt)和[编辑补记](../../../output/i18n-20261213/wave14/review-zce/language-manual-en-edit-tree.txt)均有这种记录。最后一张树中第一条导航栏来自底下的心得详情，编辑页的按钮在第 63 行。核对时按目标导航栏标题定位。

[训练导航](../../../CuePhys/App/MainTabView.swift)只在首页直接推入时复用系统返回按钮的本地化处理。帮助页里的同名链接沿用原有父标题。[记录详情](../../../CuePhys/Features/History/Views/TrainingDetailView.swift)仅在打开编辑补记时处理返回名称。简中和正式模式沿用原行为。未调整搜索框的系统清除键和取消键，未改保存、计分、提醒排程或用户数据。

## 实测

[测试代码](../../../CuePhysUITests/TrainingUtilitiesUITests.swift)用独立内存库，三语都实际打开首页更多菜单，分别进入心得和提醒，再点系统返回，检查首页更多菜单可用。未保存提醒或申请通知权限。另一条路径新建一条手动训练，校验无效输入和原页保留，改为 45 分钟，核对 9 号球项目及用户输入「定杆 Test 09」「走位 Test 45」。从心得进入当天详情和编辑页，不改字段直接返回，再打开同一条补记，确认时长和心得原文后保存。最后只删除这条测试记录，确认空列表。未测试编辑后有改动时放弃更改的处理。

iPhone 17 Pro、iOS 26.2 的 [ZDAW 两项测试](../../../output/i18n-20261213/wave14/review-zdaw/tests.json)通过，零跳过。[36 张原图缩览](../../../output/i18n-20261213/wave64/214D/zdaw-pages.png)已核。三语[编辑补记](../../../output/i18n-20261213/wave14/review-zdaw/language-manual-en-edit.png)及[训练提醒](../../../output/i18n-20261213/wave14/review-zdaw/language-training-menu-reminder-en.png)左侧均为系统箭头，右侧保存与中间标题分离。英文心得列表、空态、训练提醒和编辑补记返回辅助名称均为 Back。未修改原记录再保存时，详情图相同符合预期。中文两次进入同一天的心得页也有相同截图，未计为不同界面。[图像复核](../../../output/i18n-20261213/wave64/214D/pixels-zdaw.log) · [设备回执](../../../output/i18n-20261213/wave14/remote-zdaw/cleanup-receipt.json)。

[本批 Release 构建通过](../../../output/i18n-20261213/wave64/214D/release.log)，[主包和扩展](../../../output/local-test-runs/8923402aaf6248ac898a87d7e4f21c70/evidence/language.json)保留简中配置、704 张共用精讲图、74 张缩略图，不含试点文件。照片摆球的改动另按下一份快照验证。

## 小屏失败与复验范围

同一快照 749960003f 的 [ZDAX](../../../output/i18n-20261213/wave14/review-zdax/tests.json) 在 iPhone SE 第三代、iOS 17.0 上两项均失败。上午 08:51，简中已新建当天记录并打开详情，点编辑后无法读取时长框。随后另一条测试在设置设备方向时超时，未进入心得和提醒，不能认定该入口也有缺陷。[停住前的六张图](../../../output/i18n-20261213/wave64/214D/zdax-pages.png)没有编辑成功的画面。[主线程采样](../../../output/i18n-20261213/wave64/214D/stall-17.txt)出现布局提交与 UIDatePicker 设置最大日期。队列中断后核对了[取回校验](../../../output/i18n-20261213/wave14/remote-zdax/fetch-verification.json)和[回执](../../../output/i18n-20261213/wave14/remote-zdax/cleanup-receipt.json)，保留原始失败记录。

[记录存储](../../../CuePhys/Data/Services/TrainingUtilityStore.swift)按天校验，记录和回读使用当地中午。上午编辑当日记录时，该值超过了旧选择器的当前时刻上限。此处存在可确定的范围冲突，采样无法单独证明系统内部卡住的机制。[218D](WAVE218.md)仅调整日期仍复现，原批统计仍为[两次通过、两次失败](../../../output/i18n-20261213/wave64/214D/events.tsv)。[导航对照](../../../output/i18n-20261213/wave14/review-214.html)只放完整跑通的常规机。
