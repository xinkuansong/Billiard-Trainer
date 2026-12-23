# T13 跨年计时、周起点与统计

[测试卡第 30 行](../../../test-plans/TP-P8-CuePhys-1.0.md) 的 `inventory.testcase.t13` 仍有未通过项。以下仅为生产 Swift 方法在隔离数据上的实测。没有改系统时间、改 App、操作设备或读写真实训练数据。已有的 SwiftData 重开和额度重复接收结果见 [storage 记录第 18 行](../storage/REPORT.md)，此次没有重复。

在仓库根运行 `python3 -IB tasks/product-handbook/tech12/calendar/run.py`。本次退出 0 表示重现所列观察，包含三项异常的特征断言。脚本从 CuePhys 下按行抽取生产实现，仅两个计时取样点用测试 Date 替换，保留 Task 循环和秒数算法。模拟练习用测试 uptime，页面状态、同一身份单页数据、已解码模拟结果和储存端字段用测试桥接。输入文件 SHA-256 和原输出见 [result.log](result.log) 第 1–19 行及下文。重复运行前按项目磁盘规则核对临时模块缓存容量。

## 发现

- **周日起始时，同一周的两处进度不一致。** 2026-12-31 有认知、2027-01-01 有球台，1 月 3 日周日零点再加球台。1 月 2、3、4 日逐日读取截至当日的记录，周日起始时首页／训练目标分别为 2／2、3／1、0／1 天。周一起始对照为 2／2、3／3、0／0。见输出 46–52 行与 [夹具](probe.swift.in) 104–109、147–158 行。首页 `Data/Services/TrainingOverviewRead.swift:23–26,40–51` 固定从周一算，`Features/Training/Views/TrainingHomeView.swift:1881,2112` 消费该值。目标入口 `Features/Profile/Views/ProfileView.swift:107`，`TrainingGoalView.swift:22–50,114,124–126,164–165` 使用环境日历的周首日。只验证了相同输入时两个生产方法的返回值，没有通过设备确认目标地区的默认日历或界面呈现。需要统一两处周起点。
- **额外压力输入** 见输出 53–54 行。注入墙钟回拨 65 秒，整课得到 −65 秒，单块分钟分配为 −1。普通换时区没有回拨 Date。另测暂停前后 29.75 秒与 30.75 秒，合计 60.5 秒，分段取整后只计 59 秒，单块 0 分。未向存储写入异常记录。对应 `Features/Training/ViewModels/ActiveTrainingViewModel.swift:792–804,1554–1556` 和夹具 160–175 行。

## 正常跨年与换区

- **时钟** 见输出 20–21 行、夹具 35–87 行。上海 2026-12-31 23:59 开始，保留原 Task 睡眠轮询采到第 59 秒，手动刷新到新年 00:00 第 60 秒，00:01 暂停得到 120 秒、单块 2 分钟。另测 40 秒后暂停 20 秒再恢复到终点，得到 100 秒、1 分钟。取自 `ActiveTrainingViewModel.swift:381–387,474,489–490,778–820,841–852,1554–1556`。准度模拟练习使用 `Features/AccuracyPractice/AccuracyPracticeViewModel.swift:871–885`、`Data/Models/ActiveVisitClock.swift:31–39` 和 `Data/Repositories/Local/LocalAccuracyPracticeRepository.swift:69` 的换算，持续前台及中间后台 20 秒分别计 120／100 秒、2／1 分钟。无真实等待两分钟，未测休息提醒。
- **归日** 见夹具 88–103 行。球台使用结束建档时间 00:01，准度使用开始时间 23:59，按 `Data/Services/TrainingCompletionDraft.swift:121–123`、`Data/Models/TrainingSession.swift:39`、`LocalAccuracyPracticeRepository.swift:62–69` 设置，建档调用本身未执行。各 2 分钟，另加 23:59:59 认知 3 分、00:00 工具 5 分。调用 `Data/Services/TrainingSummaryBuilder.swift:61–135`，模拟结果直接传 prepared，不跑回放解码。另设模拟草稿、模拟不兼容、不同身份球台三条干扰数据。
- **全活动** 见输出 22–45 行。用 `Data/Services/TrainingReadContract.swift:419–450` 对自然月及额外指定的自然日、周、年半开区间汇总，只有月是该投影的原页面用途。上海两侧分别 5、7 分钟，同一自然周 12 分钟、2 天。洛杉矶均为当地 12 月 31 日，共 12 分钟、1 天。返回上海恢复原值。不兼容记录在所在区间单列 1 条，草稿和另一身份均未入账。
- **统计训练量** 见夹具 114–146、176–195 行，输出 27–29、35–37、43–45、55–60 行。`Features/History/ViewModels/StatisticsViewModel.swift:91–105` 的周、月、年请求是滚动窗口，`Data/Services/TrainingStatisticsProjection.swift:4–12,47–67,109–160` 生成 7、5、13 根柱。上海周和年末尾两柱为 3、2，月末柱 5。洛杉矶均为末柱 5。三窗口训练量皆为球台 2 加认知 3，工具单列 5，模拟未计，训练天数随时区为 2→1→2。独立 Swift 进程从同批内存 JSON 摘要重新解码，24 行输出一致。每窗口再放入上期起点、本期起点、结束边界及各前一秒，得到上期 3、本期 12 分钟，边界无重叠。该样本的上期／本期跨度依次 7／7、30／32、365／366 天，月年比较并非等天数。洛杉矶 2026-03-08 和 11-01 分别 23 和 25 小时，日末边界正确剔除。

未测 App 跨年持续前台、后台挂起与冷启动续计，真实模拟击球和存档、真实系统换区通知、页面刷新与当地年份文案、设备日历覆盖、真实账户或服务端额度。独立进程只复核投影重建。上述结果不代表完整 T13 通过。
