# T13 同库跨年、周界、历史标题和额度

2026-12-21 在 macOS 独立 SwiftData 宿主执行，退出 0。一个写进程建库，三个新进程依次以 Asia/Shanghai、America/Los_Angeles、Asia/Shanghai 读同一份库和额度文件。设备系统时钟及偏好未改。第一次和最后一次上海读回的输出除阶段名外逐字相同。见 [result.log](result.log) 第 1–36 行，保留末轮标准输出，去除临时路径。前两行是生成 Swift 与原准度载荷的 SHA256。

| 核对项 | 上海 | 洛杉矶 | 返回上海 |
|---|---|---|---|
| 12 月／1 月全活动分钟，同时也是 2026／2027 自然年分配 | 2／9 | 4／7 | 2／9 |
| 上海周日 23:59 和周一 00:01 两个时刻，各自所在当地自然周的全活动分钟 | 7／4 | 11／11，同一周 | 7／4 |
| 当地训练目标本周天数，按最后一次训练时刻 | 1 | 2 | 1 |
| 周、月、年滚动统计的训练分钟与天数 | 9 分钟，3 天 | 9 分钟，2 天 | 9 分钟，3 天 |
| 准度记录起点／跨年结束时刻的当地日已用题数 | 3／0 | 3／3 | 3／0 |

**四条会话共 11 分钟。** 准度从上海 2026 年 12 月 31 日 23:59 开始，计 120 秒，归入起始日。球台三条按上海 2027 年 1 月 1 日 00:01、1 月 3 日 23:59、1 月 4 日 00:01 分别提交 2、3、4 分钟。准度进全活动，球台进全活动和训练。洛杉矶两个周界样本落在当地同一周，不能把两个 11 相加。周月年滚动统计分别走产品请求，不能把自然月和过去一月混用。

**标题和身份。** 三次均逐一核原始会话 UUID 和排序、四条同步待办的目标 UUID 集合、真实档案题号与三条额度回执。重复接收回执没有新增用量。历史标题实际调用简体、繁体和英语的月份及选中日格式化方法。第一条球台从上海“2027年1月1日 星期五”变为洛杉矶“2026年12月31日 星期四”，英语相应为 Friday, January 1, 2027 与 Thursday, December 31, 2026。程序校验三语标题的实际年份和简体年月日，完整文案见原始输出。另将准度档截到 30 字节、换归属、换会话 UUID，各自交给生产摘要解码，均返回 unreadable，未污染原库。参见 [probe.swift](probe.swift) 第 61–115 行。

## 复现与来源

从仓库根执行 `python3 -IB tasks/product-handbook/tech12/clockstore/run.py`，可带一个本次任务已有的 Swift 模块缓存目录参数。脚本为每次运行创建独立临时目录并输出路径。重新运行前按磁盘管理规则检查预算。行号基于本次工作区。使用 [calendar](../calendar/probe.swift.in) 的查询、分桶和活动时钟桥接，沿用 [storage](../storage/run.py) 的球台图写入方法，均未重新运行旧实验。

- 准度取 `CuePhysTests/Fixtures/V78Replay/v78-replay-records.json` 的合成档并核对内置摘要。保留 15 题、3 杆未进结果与题号，调整合成归属、时间和计时起点，再由生产类型解码。执行 `CuePhys/Features/AccuracyPractice/AccuracyPracticeViewModel.swift:871-885` 的前台活动累计，`AccuracyPracticeRecord.swift:4-12,36-45,57-109` 的持久化字段和成绩，`CuePhys/Data/Repositories/Local/LocalAccuracyPracticeRepository.swift:30-106` 的保存、校验与时长换算。三次答题设在起点后 10、20、30 秒，调用 `Core/Training/TrainingProject.swift:93-129` 和 `TrainingQuotaLedger.swift:54-118`。只测已入账回执重复接收，不外推换区后首次补记。
- 球台取 `Features/Training/ViewModels/ActiveTrainingViewModel.swift:780-824,1558-1560` 实际连续时钟起停和分钟分配，`Data/Services/TrainingCompletionDraft.swift:120-144,159-161` 的会话、关系与待办插入段，提交日期由试验指定。三次独立读回从 `TrainingReadSnapshot.swift:5-32` 取实体，通过 `TrainingSummaryBuilder.swift:61-146` 解码真实准度存档，不传预生成模拟摘要。
- 日期使用 `Features/History/ViewModels/HistoryViewModel.swift:598-604`、`Views/HistoryCalendarView.swift:51-54,416-424`、`Views/HistorySummaryRow.swift:8-10`。统计用 `Features/History/ViewModels/StatisticsViewModel.swift:91-105`、`Data/Services/TrainingReadContract.swift:418-451`、`TrainingStatisticsProjection.swift` 和 `Features/Profile/Views/TrainingGoalView.swift:44-69`。以当地周一为自然周起点。
- **边界。** 样例抽取生产声明，注入单调时间，没有真实等待跨年。准度使用已有合成归档，无新击球、物理求解、相机快照或真实身份。宿主省略未用图形与物理构造、其他模拟项目和非持久化配置，注入固定身份、无操作休息回调。真实 SwiftData 落盘使用四个实体，读取时重建摘要。未跑完整训练结束事务、正式读索引维护、后台同步、系统换区通知、设备界面或长期运行。训练和模拟样本在时间上允许重叠，仅用于逐条核账。
