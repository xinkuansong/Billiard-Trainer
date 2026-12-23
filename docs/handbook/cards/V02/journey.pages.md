# 记录｜同一天练了很多次，怎样查后面的记录

```json
{
  "schema": 2,
  "id": "journey.pages",
  "volume": "V02",
  "title": "记录｜同一天练了很多次，怎样查后面的记录",
  "summary": "先核实日期和当前页。当天的记录按页读取，第一页没有目标条目时，还要看列表下方有没有下一页。",
  "aliases": [
    "日历",
    "翻页",
    "记录缺失",
    "空列表"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L115-L124",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L315-L324",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L375-L386",
    "CuePhys/App/MainTabView.swift#L60-L70",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L387-L410",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L379-L386",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L38",
    "CuePhys/Features/History/ViewModels/HistoryViewModel.swift#L693-L702",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L39",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L168-L179",
    "CuePhys/Features/Training/Views/TrainingReadStatus.swift#L11-L28",
    "CuePhys/Core/Components/UserNoticePolicy.swift#L25",
    "CuePhys/Core/Localization/CueLanguage.swift#L1964"
  ],
  "claims": [
    {
      "key": "pages.entry",
      "kind": "实现",
      "conditions": "选中训练日后",
      "value": "点日历里属于当前月份的日期，看列表标题是否对应。读取任务会随日期和页码变化。当天数据还不能用时，若没有当天读取错误或准备失败，界面会显示加载进度。这个阶段还没有作出当天为空的判断。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L115-L124",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L315-L324",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L375-L386",
        "CuePhys/App/MainTabView.swift#L60-L70"
      ]
    },
    {
      "key": "pages.interpret",
      "kind": "实现",
      "conditions": "列表有内容但缺一条",
      "value": "有下一页游标或已经翻过页时，列表下方才显示翻页区。第一页禁用上一页，没有后续游标时禁用下一页。实际翻页时会清空旧行，标记当天数据尚未就绪，这时不显示翻页区。本页仍有内容但正在加载时，两个方向都会暂时禁用。此时先等本页读完，再判断是否到底。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L387-L410",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L379-L386",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L38",
        "CuePhys/Features/History/ViewModels/HistoryViewModel.swift#L693-L702"
      ]
    },
    {
      "key": "pages.edge",
      "kind": "实现",
      "conditions": "空列表旁还有读取异常",
      "value": "当天列表可用但没有行时，只有月份明确无记录且没有不可读项，才显示整月空态。其余情况走当天提示。遇到读取失败，先用状态区的重试重新请求，再核对所选日期。单凭当天提示无法确认整月都没练。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L39",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L168-L179",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L375-L386",
        "CuePhys/Features/Training/Views/TrainingReadStatus.swift#L11-L28",
        "CuePhys/Core/Components/UserNoticePolicy.swift#L25",
        "CuePhys/Core/Localization/CueLanguage.swift#L1964"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

先核实日期和当前页。当天的记录按页读取，第一页没有目标条目时，还要看列表下方有没有下一页。

## 选中训练日后

点日历里属于当前月份的日期，看列表标题是否对应。读取任务会随日期和页码变化。当天数据还不能用时，若没有当天读取错误或准备失败，界面会显示加载进度。这个阶段还没有作出当天为空的判断。

## 列表有内容但缺一条

有下一页游标或已经翻过页时，列表下方才显示翻页区。第一页禁用上一页，没有后续游标时禁用下一页。实际翻页时会清空旧行，标记当天数据尚未就绪，这时不显示翻页区。本页仍有内容但正在加载时，两个方向都会暂时禁用。此时先等本页读完，再判断是否到底。

## 空列表旁还有读取异常

当天列表可用但没有行时，只有月份明确无记录且没有不可读项，才显示整月空态。其余情况走当天提示。遇到读取失败，先用状态区的重试重新请求，再核对所选日期。单凭当天提示无法确认整月都没练。
