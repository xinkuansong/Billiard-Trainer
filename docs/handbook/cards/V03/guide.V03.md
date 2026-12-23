# 记录能不能点开，先看日期和记录类型

```json
{
  "schema": 2,
  "id": "guide.V03",
  "volume": "V03",
  "title": "记录能不能点开，先看日期和记录类型",
  "summary": "在「记录」里先选训练日期，再看当天列表。同一天的两条记录，一条能打开，另一条只能看摘要，可能是记录类型不同。只有带详情动作的行，才需要再判断日期权限。",
  "aliases": [
    "紀錄",
    "記錄詳情",
    "History",
    "Training Detail",
    "历史日历",
    "HistorySummaryRow",
    "为什么点不开",
    "六十天",
    "场景瞄准",
    "历史截图",
    "哪些记录不能点",
    "第59天",
    "第60天",
    "周日",
    "周一",
    "换区",
    "跨年",
    "命中率不同",
    "进球率",
    "4/155",
    "4/105",
    "百分比取整",
    "动作顺序",
    "组序",
    "不足一分钟",
    "统计取整",
    "暂停四秒",
    "训练成功率",
    "成功率四舍五入",
    "成功率统一成四舍五入",
    "训练成功率四舍五入",
    "分享卡百分比",
    "57.5%",
    "4/15",
    "23/40"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L368-L370",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L375-L412",
    "CuePhys/Features/History/Views/HistoryAccessController.swift#L3-L19",
    "CuePhys/Features/History/Views/HistorySummaryRow.swift#L164-L184",
    "CuePhys/Features/History/Views/HistorySummaryRow.swift#L186-L201",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L388-L394",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L137-L163",
    "CuePhys/App/MainTabView.swift#L60-L70",
    "CuePhys/App/MainTabView.swift#L385-L392",
    "docs/design/v47/route-coverage.csv#L18-L20",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L7",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L9-L10",
    "CuePhys/Features/Profile/Views/TrainingGoalView.swift#L44-L58",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L34-L35",
    "tasks/test-plans/TP-StatisticsInsights.md#L29-L37",
    "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L23-L24",
    "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L23-L26",
    "docs/handbook-decisions/training-success-rate.md#L3-L9",
    "CuePhys/Data/Services/StatisticsInsights.swift#L247-L259",
    "CuePhys/Data/Services/StatisticsInsights.swift#L26",
    "CuePhys/Features/Training/Views/TrainingSummaryView.swift#L162-L180",
    "CuePhys/Features/Training/Views/TrainingSummaryView.swift#L269",
    "CuePhys/Features/History/Views/TrainingDetailView.swift#L298-L302",
    "CuePhys/Features/History/Views/TrainingDetailView.swift#L442",
    "CuePhys/Features/History/Views/TrainingDetailView.swift#L700-L705",
    "CuePhys/Features/History/Views/StatisticsDetails.swift#L74",
    "CuePhys/Features/History/Views/StatisticsDetails.swift#L193",
    "CuePhys/Features/History/ViewModels/StatisticsViewModel.swift#L360-L364",
    "CuePhys/Core/Components/BTSetInputGrid.swift#L1087",
    "CuePhys/Features/Training/Views/DrillRecordView.swift#L189",
    "CuePhys/Core/Components/BTShareCard.swift#L295",
    "CuePhys/Core/Components/BTShareCard.swift#L382",
    "CuePhys/Core/Components/BTShareCard.swift#L495",
    "CuePhys/Core/Components/BTShareCard.swift#L644-L647",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L7-L9",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L41",
    "CuePhysTests/HistoryViewModelTests.swift#L394-L415",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L43",
    "CuePhysUITests/CueLanguageUITests.swift#L5078-L5166"
  ],
  "claims": [
    {
      "key": "V03.day",
      "kind": "实现",
      "value": "选中日的列表按页显示，月空与日空分别处理",
      "conditions": "日期数据可用时",
      "exceptions": [
        "读取中限制翻页"
      ],
      "sources": [
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L368-L370",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L375-L412"
      ]
    },
    {
      "key": "V03.cutoff",
      "kind": "实现",
      "value": "普通用户的历史日期下限为今天往前五十九天的当地零点",
      "conditions": "当前日历下的可打开摘要",
      "exceptions": [
        "会员跳过日期限制"
      ],
      "sources": [
        "CuePhys/Features/History/Views/HistoryAccessController.swift#L3-L19",
        "CuePhys/Features/History/Views/HistorySummaryRow.swift#L164-L184"
      ]
    },
    {
      "key": "V03.rows",
      "kind": "实现",
      "value": "正式训练和普通认知记录分别打开详情",
      "conditions": "行可点且未锁定",
      "exceptions": [
        "四种场景认知行、工具与模拟行没有这两个按钮"
      ],
      "sources": [
        "CuePhys/Features/History/Views/HistorySummaryRow.swift#L186-L201",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L388-L394",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L137-L163"
      ]
    },
    {
      "key": "V03.navigation",
      "kind": "实现",
      "value": "日历行使用弹层，主导航另注册训练详情",
      "conditions": "从日历摘要点入",
      "exceptions": [
        "注册路由不能代表实际点击路径"
      ],
      "sources": [
        "CuePhys/App/MainTabView.swift#L60-L70",
        "CuePhys/App/MainTabView.swift#L385-L392",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L137-L163"
      ]
    },
    {
      "key": "V03.image",
      "kind": "实测",
      "value": "日历中普通用户能打开往前第 59 天的两种详情。第 60 天两行均打开会员页，模拟 Pro 均能查看详情。",
      "conditions": "简中浅色竖屏，iPhone 16 模拟器，iOS 26.2，隔离数据",
      "exceptions": [
        "场景认知、工具与准度测试行没有打开这两个详情。",
        "只核页面权限。未发生真实交易。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L7",
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L9-L10"
      ]
    },
    {
      "key": "V03.week",
      "kind": "实测",
      "value": "训练目标与首页都在周一重新计数。换区会改变日期分组，完整样本的训练总时长保持不变。",
      "conditions": "跨年、周界和换区隔离样本",
      "exceptions": [
        "过去一月与当前自然月的起止时间不同。"
      ],
      "sources": [
        "CuePhys/Features/Profile/Views/TrainingGoalView.swift#L44-L58",
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L34-L35"
      ]
    },
    {
      "key": "V03.statistics",
      "kind": "实测",
      "value": "另一批模拟器样本全年 34 分钟，选中末月显示 10 分钟，其中球台 7、认知 3。十种模拟练习旧摘要重建后模拟为 120 分钟，训练仍为零。",
      "conditions": "12 月 21 日统计专项，iPhone 17 Pro 模拟器，两个独立样本",
      "sources": [
        "tasks/test-plans/TP-StatisticsInsights.md#L29-L37"
      ],
      "exceptions": [
        "没有用这次统计试验验证同一次训练保存全程。真机滑动和大字号待验。"
      ]
    },
    {
      "key": "V03.plus",
      "kind": "实测",
      "value": "旧版 1412 改分前后可追到同一条记录。改分后 4/155 在历史为 2%，统计为 3%。4/105 分别为 3% 和 4%。",
      "conditions": "1412 基本功第 1 课，编辑后的同一次记录",
      "exceptions": [
        "保留修复前的显示差异。现行显示按训练成功率决定。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L23-L24"
      ]
    },
    {
      "key": "V03.focus",
      "kind": "实测",
      "value": "三次暂停采样均为 4 秒，总结显示不足 1 分钟，历史与统计显示 0 分钟。总结按命中率排列动作，详情按训练顺序。12 组只改了定杆首组的进球数。",
      "conditions": "1412 基本功第 1 课的同条记录，暂停时跨后台",
      "exceptions": [
        "零分组的底层身份、跨分钟计时与准确有效秒数未核。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L23-L26"
      ]
    },
    {
      "key": "V03.rates",
      "kind": "决定",
      "value": "训练成功率统一四舍五入到整数。先合计成功数和目标数，再取整一次，半点向上。4/15 为 27%，4/105 为 4%，4/155 为 3%，23/40 为 58%。",
      "conditions": "2026-12-22，目标数为正的训练记分、总结、历史、统计和分享卡。",
      "exceptions": [
        "角度误差和认知题正确率沿用各自口径。保存的分数、排序、颜色阈值及进度仍按原数据。"
      ],
      "sources": [
        "docs/handbook-decisions/training-success-rate.md#L3-L9"
      ]
    },
    {
      "key": "V03.calculation",
      "kind": "实现",
      "value": "取整数商，余数达到除数的一半就进一。目标数 1 至 1000 的 501,500 种有效比分均与独立计算一致。",
      "conditions": "冻结版 Swift 方法，含 1,300 个半点。各页按自己所示的范围汇总。",
      "exceptions": [
        "无目标时方法返回空，分享卡显示横线。没有逐个渲染所有比分。"
      ],
      "sources": [
        "CuePhys/Data/Services/StatisticsInsights.swift#L247-L259",
        "CuePhys/Data/Services/StatisticsInsights.swift#L26",
        "CuePhys/Features/Training/Views/TrainingSummaryView.swift#L162-L180",
        "CuePhys/Features/Training/Views/TrainingSummaryView.swift#L269",
        "CuePhys/Features/History/Views/TrainingDetailView.swift#L298-L302",
        "CuePhys/Features/History/Views/TrainingDetailView.swift#L442",
        "CuePhys/Features/History/Views/TrainingDetailView.swift#L700-L705",
        "CuePhys/Features/History/Views/StatisticsDetails.swift#L74",
        "CuePhys/Features/History/Views/StatisticsDetails.swift#L193",
        "CuePhys/Features/History/ViewModels/StatisticsViewModel.swift#L360-L364",
        "CuePhys/Core/Components/BTSetInputGrid.swift#L1087",
        "CuePhys/Features/Training/Views/DrillRecordView.swift#L189",
        "CuePhys/Core/Components/BTShareCard.swift#L295",
        "CuePhys/Core/Components/BTShareCard.swift#L382",
        "CuePhys/Core/Components/BTShareCard.swift#L495",
        "CuePhys/Core/Components/BTShareCard.swift#L644-L647",
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L7-L9"
      ]
    },
    {
      "key": "V03.newYear",
      "kind": "实测",
      "value": "跨年切到新一月，元旦零点及后一秒倒序显示。上年同月同日未混入，月历只选中一格。",
      "conditions": "1417 固定上海时区和注入日期。",
      "exceptions": [
        "未让系统实际过年。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L41",
        "CuePhysTests/HistoryViewModelTests.swift#L394-L415"
      ]
    },
    {
      "key": "V03.rated",
      "kind": "实测",
      "value": "1417 同一场训练中，整课 4/155 在总结、历史和统计基础分类均为 3%，定杆 4/105 三处均为 4%。当日仅一条训练。",
      "conditions": "iPhone 16 模拟器，iOS 26.2，模拟 Pro 基本功第 1 课，暂停输入 4/15 后结束。",
      "exceptions": [
        "本次没有重跑 1412 的改分和保存故障，也未核分享图片像素。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L43",
        "CuePhysUITests/CueLanguageUITests.swift#L5078-L5166"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

在「记录」里先选训练日期，再看当天列表。同一天的两条记录，一条能打开，另一条只能看摘要，可能是记录类型不同。只有带详情动作的行，才需要再判断日期权限。

## 找不到刚才那条

日历中不属于当前月的日格不可点。选择本月日期后，先等当天数据载入。整月无记录且没有不可读项时会显示空状态。其他日期有记录而当天没有时，显示当天提示。当天条目较多可翻页，载入中翻页键会暂时停用。遇到读取失败，先保留错误提示，别把空白当成记录已删除。

## 点一行会发生什么

- 正式训练按记录编号和当前归属打开训练详情。补记也可能属于这类，标题可以来自补记来源。
- 普通认知记录打开另一张详情页，右上角可完成并关闭。场景的 scene2D、scene3D、aimPoint2D、aimPoint3D 四种题型只展示这一行。
- 工具与模拟摘要没有接到上述两个详情按钮。换成会员也不会因此增加这两个入口。

如果点开出现订阅页，核对训练日。普通用户按当地日历计入今天和前五十九天，最早那天零点也在范围内。昨天与今天跨过夏令时切换时仍按日历往前数。

## 改导航时别漏了弹层

主导航注册了训练详情，但日历点行由选中编号驱动弹层。关闭训练详情会请求刷新。复验时先翻到第二页，原样返回检查日期和滚动位置，再另测删除后的列表。只测试导航栈的返回按钮会漏掉实际入口。

## 怎样核对日期和锁

拿 12 月 21 日举例。10 月 23 日恰好是可查看的第一天，零点的训练也算。再向前一天，普通用户点训练或认知记录，都会看到会员页。Pro 用户能打开这两条详情。两种状态都有 PRO 字样，注意锁扣的开合。这个例子在 iPhone 16 模拟器上用测试身份逐行点过。

## 为什么换个地区，训练天数变了

上海 1 月 1 日凌晨提交的一场球，换到洛杉矶会显示在上一年的 12 月 31 日。查记录时先看当地日期和年份。同一份练习记录换区后，九分钟训练可以从三天合并成两天。加上两分钟准度模拟，全活动共十一分钟。

首页和训练目标都从周一开始算这一周。看统计柱时还要分清过去一段时间和自然月。拿本月的活动分钟去核过去一月的训练分钟，日期范围和计入的项目都可能不同。

## 点一根柱，为什么下方明细没变

周、月、年决定整页范围。点一根柱只看这一段的时长、来源和题数，再点一次回到全期。下方分类和认知明细仍按整个周期计算。比如全年练了 34 分钟，点选末月只看到 10 分钟，其中球台 7 分钟、认知 3 分钟。其余月份的记录仍在。

模拟练习的时间单列。旧摘要重建样本里，十类模拟合计 120 分钟，训练时间仍为零。这里的数值与前面日历详情的样本分别取得。

## 同一次训练，为什么能看到 27%、4% 和 3%

先看成功率旁边的目标数。定杆停点第一组进了 4 球，目标 15 球，这一组是 **27%**。把七组放在一起，定杆停点是 4/105，显示 **4%**。加上半台直线球热身 0/50，整课和本例的基础分类都是 4/155，显示 **3%**。

训练记分、总结、历史、统计和分享卡都先把范围内的成功数和目标数分别相加，再算百分比，只四舍五入一次。恰好到半点就进一，例如 23/40 是 57.5%，显示 58%。已经保存的成绩保持原值。

1417 在模拟器里核对了同一次训练。总结和历史的整体、统计的基础分类都显示 3%，三个页面的定杆停点都显示 4%。当天只出现一条训练。

旧版 1412 的历史详情会舍去小数，所以同样的两项曾显示为 3% 和 2%。遇到旧截图，先核日期、组数和热身是否计入，再核对版本。判断是否记错成绩要看原始分数。

## 总结里排第一的动作，为什么到了详情排第二

这次课表先排半台直线球五组，再排定杆停点七组。实测只录入定杆第 1 组。总结按命中率把定杆排在前面，历史详情沿用课表顺序。逐组核对时先找动作名，再找第几组。把定杆第 1 组从 2/15 改到 4/15，其余 11 组的数字和组号都没变。

## 练过几秒，为什么历史是零分钟

暂停时收起、切到后台再回来，三个画面都显示 4 秒。总结写「不足 1 分钟」，历史和统计按整分钟显示 0。只看这个 0 无法还原有效秒数。

## 跨年时，零点这一条算哪天

按上海时区另测跨年。12 月 31 日最后一秒属于旧年。切到 1 月，零点后一秒排在零点之前，上一年的 1 月 1 日不会混入。月历只选中一格。
