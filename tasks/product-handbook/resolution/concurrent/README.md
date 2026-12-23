# 并发更新独立资料复核

2026-12-21 · qa.concurrent.1221 · WORK · 1d09d02896c2b180f4e6 → 37d9b6335766e6fc9be6

核对不可变两代的原输入、独立回执、裁定及全量现行指纹。13 项过期，39 条断言中 27 条资料受支持、8 条引用失效、4 条受上游影响暂缓。review.json 为本代 27 accept 与 8 reject 的草稿，已核格式。4 条暂缓未列入。findings.json 仅列 3 个可续签的既有静态结论。修订后需按新代重核。

## 退回的引用

| 断言 | 当前问题与复核位置 |
|---|---|
| asset.camera/source | AngleTrainingScene 1213 为球杆可达性，创建 CameraRig 在 1274。 |
| asset.decal/source | 同文件 1847 是右花括号，视角控制贴花在 1908，另见 242。采集器和补证均需改。 |
| daily/entry.route | FreePlayView 815–819 是调试摆球，启动控制器在 821–825。 |
| daily/entry.limit | 793–794 是轨迹预览，会员资格提供在 797–798。 |
| daily/entry.rerack | 3146–3147 没有实际动作，结果页再开在 3150–3151，另一入口 1570–1572。 |
| daily/play.playback | 2809–2818 包含 previousStep，2833–2840 才含 replayLastShot。1566–1568 只是完成栏开头，重开和回放分开。 |
| daily/result.clock | 887–909 含恢复，遗漏 912 的 flushActivity，建议 891–913。 |
| trace.daily/daily.entry | 3867–3878 缺合法目标闭包，改查 3871–3882。 |

view.FreePlayView 和 view.TrainingHomeView 的构造与入口未发现实质冲突，依赖 asset.camera，暂缓。view.SubscriptionView 采集器已改到 FreePlayView 710、712，补证仍为 706、708 的方向配置与闭括号，不能续签。asset.decal 补证同样退回。asset.materials 与 asset.models 的 TableModelLoader 99–103、115 仍分别预取贴图和查找模型。view.PositionPlayComposerView 26–78 仍保留初始球形、试打及机位选择，48 行改用 liveEntry。view.ShotSimulationView 的静态兼容路径未变。trace.bank 的 PlanThreeViewModel 原翻袋片段未变。其他每日及推荐断言核对未变片段及原回执，不延伸到本次实测。

## 缓存与异步边界

trace.cache 四条声明均有静态依据。原卡从已核改为待核，无补证裁定，不能由本次资料复核直接升级。TableModelLoader 464–477、598–654 支持按代次归还、单张空闲桌及 30 秒派生图清理。584–594、701–754、801–809 区分失活、后台及内存警告。AngleTrainingScene 559–569 是析构后异步归还，657–669 只在相应条件下取空闲桌。

MainTabView 95 触发预热，TableModelLoader 501–567、658–677 预建并核对偏好，AngleTrainingScene 534–557、589–613 在适用配置时登记活动占用。TableFigureRenderer 133–160 按键合并台呢任务，TableModelLoader 482–497 与 513 表明台呢采样和预建共用串行队列。AngleTrainingScene 1553–1575 在指定主线程路径异步准备反射，回调复查请求代次和输入，其他路径可同步。不能据此推断首帧就绪、绝无争锁、失活后所有异步任务即时停止或运行时性能。未构建或操作设备，未执行签收或同步。
