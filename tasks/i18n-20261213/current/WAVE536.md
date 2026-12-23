# 三语同版联验与正式启用建议

2026-12-18 · [完整方案](../PLAN-v1.md#7-验收与停止条件) · [三语原图](../../../output/i18n-20261213/wave64/488D/pages.html) · [本人操作与产品选择](HUMAN-ACCEPTANCE.md)

## 当前结论

内部候选可用于简中、繁中和英文体验。正式配置建议继续简中。繁中、英文暂缓对外启用。保留历史快照与输入原文，旧版升级、真机读屏和真实服务的边界仍在。模型负责[术语自审](../TERMINOLOGY.md)，无需另找真人试读。未修改商店、生产配置、真实账号或支付。

## 同一份安装包

[ZDIC](../../../output/i18n-20261213/wave14/review-zdic/index.html) 在 iPhone 17 Pro Max 模拟器、iOS 26.2 上通过 9 个单元测试、15 个界面测试，无失败或跳过。与 [480D](WAVE480.md) 的选择器相同。两版间有 [107 份输入变更](../../../output/i18n-20261213/wave64/536D/candidate-changes.tsv)，含设置、登录、引导、训练和订阅等 15 份 App Swift 文件。

本次与[小屏三语平行线图](WAVE534.md)同用 [3d27625788ff](../../../output/i18n-20261213/wave14/manifest-zdic.json) 的 5,161 项输入，两台模拟器各自构建。大屏上只编译一次，随后安装、启动并以 test-without-building 执行 24 项。[测试前后摘要](../../../output/i18n-20261213/wave64/536D/bundle-fingerprints.jsonl)包含 2,914 个文件，主程序与扩展均一致。[逐项核验](../../../output/i18n-20261213/wave64/536D/same-build.json)绑定了设备、命令、路径和测试结果。

| 检查项 | 同包结论 |
|---|---|
| [保存失败与重试](../../../output/i18n-20261213/wave64/488D/pages.html#same-build-save) | 首组录入 2/15，切换语言，点「保存并查看历史」。模拟写入失败后留在总结，关闭提示仍有两处笔记，可用原入口重试。成功后只有一条历史。 |
| [改分与重启](../../../output/i18n-20261213/wave64/488D/pages.html#same-build-history) | 独立路径修改成绩后重启，首组 4/15、专项 4/105，笔记「慢 slow」及「session note」保留。历史中的「定杆停点」使用保存时中文名称。旧版模版「我的课 Slow ②」仍有两项。 |
| [偏好、帮助与计划](../../../output/i18n-20261213/wave64/488D/pages.html#same-build-preferences) | 访客状态、切换登录与退出、重启、切回跟随系统均通过。游客和已登录用户分别到达本机限制和同步入口。浅色、深色与英文最大辅助字号的计划操作可达。 |
| 会员和恢复 | 隔离身份测试换号、恢复、取消与离线。旧账号的会员状态及提示不转给新账号。仅本地 StoreKit 测试，未发生真实支付。 |
| 教学资源 | [安装包复核](../../../output/i18n-20261213/wave14/bundle-zdic.json)含主包、扩展、174 份教学资源文件、每语 4,175 个界面键和 704 张共用图。缺包、错版和恢复另见[禁网读取](WAVE532.md)。 |

回传中途断开一次，在同一目录续传。[验收包](../../../output/i18n-20261213/wave64/536D/zdic-review.log)核过 1,921 个文件，提取 119 张原图、117 份文字附件。原图目录加入[九张代表图](../../../output/i18n-20261213/wave64/536D/selection.log)，现有 48 组、141 幅，[四档浏览宽度](../../../output/i18n-20261213/wave64/536D/pages.log)的原图和锚点可达。仅归还已核对的本批受管工作目录，[回执](../../../output/i18n-20261213/wave14/remote-zdic/cleanup-receipt.json)保留。本机另按原授权归还[三个旧中转目录](../../../output/i18n-20261213/wave64/534D/returned.log)，逐份核验各 4,983 个文件与其各自保留的[冻结版本](../../../output/i18n-20261213/wave64/534D/staging.log)相同。共享块不按文件大小折算回收量。

## 跨版本证据

[界面记录](../../../output/i18n-20261213/evidence.html)累计 1,116 条，按用例、型号、系统版本归为 511 组，最近结果通过 509 组。两组均为 [14ZDGZ 的帮助页](WAVE468.md)，本次大屏已通过，同型号 iPhone 17 Pro、iOS 26.2 的[两个名额](../../../output/i18n-20261213/wave64/536D/eligibility.log)仍被保护或被其他作业占用。保留原失败，不借用受保护设备。分组比例仅用于跨版本回归，不能折算成发布进度。

A4 复用 ZBP 的三语截图及控件树。两张图谱的[七份源码](../../../output/i18n-20261213/wave64/536D/atlas-proof.log)与 ZDIC 一致，未以此推断其他依赖也相同。以控件树定位八个打点盘，对原始像素取有色圆点中心。三语各两张图的 48 个点中，分离角图谱按纵坐标从高到低，侧旋碰库图谱按横坐标从左到右，[量测坐标](../../../output/i18n-20261213/wave64/536D/atlas.log)分别跨语言一致。[24 组原始记录](../../../output/i18n-20261213/wave64/536D/atlas.json)核过八档、末档、碰库菜单和取球状态，杆速均为 2.00，切角分别为 29° 和 30°，移除目标球后均显示横线。变速后的轨迹与实际读屏另验。

## 同源简中 Release

[Release 构建](../../../output/local-test-runs/13d7994b007746a5b65b7d68c07a7347/evidence/build.log)通过。与 ZDIB、ZDIC 比对同一份[清单与 1,013 份 Swift 文件](../../../output/i18n-20261213/wave64/534D/paired.log)。这是未签名的模拟器构建。主 App 和实时活动扩展的[默认区域](../../../output/local-test-runs/13d7994b007746a5b65b7d68c07a7347/evidence/language.json)为 zh-Hans，额外语言声明为空，内部语言包文件 0 份，共用精讲图 704 张、缩略图 74 张。[错误注入开关检查](../../../output/local-test-runs/13d7994b007746a5b65b7d68c07a7347/evidence/injection.log)通过。4,175 个键的简中取值和偏好回退见[读回结论](WAVE534.md#简中配置)。

当前工作区的[十份关键输入](../../../output/i18n-20261213/wave64/534D/drift.log)相符。另有 31 份 Swift 文件与冻结版不同。筛过 App 的新增与移除行，[三处文字相关候选](../../../output/i18n-20261213/wave64/534D/drift-lines.tsv)中两处为同一无障碍提示的条件改写，`permitsFirstPerson` 等于 `!observationOnly && firstPersonAvailable`。一处是着色器参数键。未发现新增显示文案。该筛查不证明这些并行改动的行为或性能，也不把整个工作区视作已构建。

[12:50 机型核查](../../../output/i18n-20261213/wave64/536D/eligibility-final.log)仍无可借名额。无需重复整套联验。名额可用后仅复核 `testGuestSyncRestrictionFollowsTheRecordOwner` 和 `testRestoreWithAccount`。
