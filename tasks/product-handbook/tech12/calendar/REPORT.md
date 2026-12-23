# T13 跨年计时、周起点与统计

[测试卡第 30 行](../../../test-plans/TP-P8-CuePhys-1.0.md) 的 `inventory.testcase.t13`  已完成修前复现与修后隔离复验。**周起点、暂停精度和倒拨问题在本次生产方法复验中均已修正。** 仍有完整 App 待测项。未改系统时间、操作设备或读写真实训练数据。已有 SwiftData 重开和额度接收结果见 [storage 记录第 18 行](../storage/REPORT.md)。

## 修复前后

[修前原始结果](before/result.log) 46–54 行、[源片段](before/source.swift.txt) 和原脚本已冻结，见 [五件 SHA-256 清单](before/SHA256.txt)。before 子目录仅用于存证，原脚本使用修前文件和本层相对位置。根目录下执行 `python3 -IB tasks/product-handbook/tech12/calendar/run.py`，修后退出 0。使用轻量独立 Swift 进程、临时模块缓存、按行抽取生产方法，整课由生产 trainingNow 提供注入点，保留原 Task 循环。测试桥接仅用于时钟输入、单块分配上下文、休息提醒空实现、测试状态和数据提供。两代 [result.log](result.log) 1–19 行记录输入文件 SHA-256。再次运行前按项目磁盘规则核对容量。

- **周起点**。2026-12-31 有认知、2027-01-01 有球台，1 月 3 日周日零点再加球台。1 月 2、3、4 日逐日读取截至当日的记录。修前周日起始时首页／训练目标分别为 2／2、3／1、0／1 天。修后周日和周一起始均为 2／2、3／3、0／0 天，见输出 46–52 行、[夹具](probe.swift.in) 104–109、147–158 行。首页 `Data/Services/TrainingOverviewRead.swift:23–26,40–51` 与 `Features/Training/Views/TrainingHomeView.swift:1881,2112`，目标 `Features/Profile/Views/TrainingGoalView.swift:22–53,117,167–168`。同一环境日历、同一时区验证了生产方法返回值，未通过设备确认 UI。
- **压力输入**。原 Date 回拨 65 秒出现 −65 秒与单块 −1 分。现在使用 ContinuousClock，在训练连续时间前进 120 秒、刷新传入的墙钟较起点倒拨 65 秒时计 120 秒，重复暂停不变。另注入不正常的负连续间隔，结果为 0 秒、0 分钟。暂停前后 29.75 秒加 30.75 秒从 59 秒、0 分修正到 60 秒、1 分。两次暂停切成三段各 20.75 秒，计 62 秒、1 分。见输出 53–56 行、夹具 160–194 行。均未写入训练库。
- **注册用例类型检查**。另执行 `python3 -IB tasks/product-handbook/tech12/calendar/run.py --xctest`。见 [xctest.log](xctest.log) 20–23 行，macOS XCTest 框架下 swiftc -typecheck 退出 0，原文抽取 `CuePhysTests/ActiveTrainingViewModelTests.swift:153–171` 与 `CuePhysTests/StatisticsViewModelTests.swift:9–29`。保留 `TrainingSession.swift:5–27,29–46` 类字段、构造和 reportingDate 生产实现。忽略 SwiftData 宏，用夹具替代身份、关联类型、完整 VM 工厂及 XCTestCase 外壳。覆盖 ContinuousClock.now、实例 date 赋值和 CGFloat 断言的类型检查。没有编译完整工程或运行注册测试。

## 正常跨年与换区

- **时钟** 见输出 20–21 行、夹具 35–87 行。上海 2026-12-31 23:59 开始，保留原 Task 睡眠轮询采到第 59 秒，手动刷新到新年 00:00 第 60 秒，00:01 暂停得到 120 秒、单块 2 分钟。另测 40 秒后暂停 20 秒再恢复到终点，得到 100 秒、1 分钟。取自 `ActiveTrainingViewModel.swift:381–387,474,489–492,780–824,845–856,1558–1560`。准度模拟练习使用 `Features/AccuracyPractice/AccuracyPracticeViewModel.swift:871–885`、`Data/Models/ActiveVisitClock.swift:31–39` 和 `Data/Repositories/Local/LocalAccuracyPracticeRepository.swift:69` 的换算，持续前台及中间后台 20 秒分别计 120／100 秒、2／1 分钟。无真实等待两分钟，未测休息提醒。
- **归日** 见夹具 88–103 行。球台使用结束建档时间 00:01，准度使用开始时间 23:59，按 `Data/Services/TrainingCompletionDraft.swift:121–123`、`Data/Models/TrainingSession.swift:39`、`LocalAccuracyPracticeRepository.swift:62–69` 设置，建档调用本身未执行。各 2 分钟，另加 23:59:59 认知 3 分、00:00 工具 5 分。调用 `Data/Services/TrainingSummaryBuilder.swift:61–135`，模拟结果直接传 prepared，不跑回放解码。另设模拟草稿、模拟不兼容、不同身份球台三条干扰数据。
- **全活动** 见输出 22–45 行。用 `Data/Services/TrainingReadContract.swift:419–450` 对自然月及额外指定的自然日、周、年半开区间汇总，只有月是该投影的原页面用途。上海两侧分别 5、7 分钟，同一自然周 12 分钟、2 天。洛杉矶均为当地 12 月 31 日，共 12 分钟、1 天。返回上海恢复原值。不兼容记录在所在区间单列 1 条，草稿和另一身份均未入账。
- **统计训练量** 见夹具 114–146、194–214 行，输出 27–29、35–37、43–45、57–62 行。`Features/History/ViewModels/StatisticsViewModel.swift:91–105` 的周、月、年请求是滚动窗口，`Data/Services/TrainingStatisticsProjection.swift:4–12,47–67,109–160` 生成 7、5、13 根柱。上海周和年末尾两柱为 3、2，月末柱 5。洛杉矶均为末柱 5。三窗口训练量皆为球台 2 加认知 3，工具单列 5，模拟未计，训练天数随时区为 2→1→2。独立 Swift 进程从同批内存 JSON 摘要重新解码，24 行输出一致。每窗口再放入上期起点、本期起点、结束边界及各前一秒，得到上期 3、本期 12 分钟，边界无重叠。该样本的上期／本期跨度依次 7／7、30／32、365／366 天，月年比较并非等天数。洛杉矶 2026-03-08 和 11-01 分别 23 和 25 小时，日末边界正确剔除。

未测 App 跨年持续前台、后台挂起与冷启动续计，真实模拟击球和存档、真实系统换区通知、页面刷新与当地年份文案、设备日历覆盖、真实账户或服务端额度。独立进程只复核投影重建。上述结果不代表完整 T13 通过。
