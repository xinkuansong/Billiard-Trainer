# 训练｜连练两节课，为什么只看到第一节开始

```json
{
  "schema": 2,
  "id": "journey.schedule",
  "volume": "V02",
  "title": "训练｜连练两节课，为什么只看到第一节开始",
  "summary": "从今日安排选课时，先看有没有收起的训练。已有训练会影响这次点按是继续、提醒，还是新开一组。",
  "aliases": [
    "今日安排",
    "连练",
    "继续训练",
    "浮条"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L343-L352",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1476-L1491",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1564-L1566",
    "CuePhys/Core/Localization/CueLanguage.swift#L5827-L5828",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L241",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L353",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L492-L496",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1167-L1169",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1462-L1465",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L2628-L2634",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1568-L1579",
    "CuePhys/Core/Localization/CueLanguage.swift#L1841",
    "CuePhys/App/AppRouter.swift#L119",
    "CuePhys/App/AppRouter.swift#L133-L143",
    "CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift#L367-L370",
    "CuePhys/Data/Services/SubscriptionManager.swift#L103",
    "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1580-L1613"
  ],
  "claims": [
    {
      "key": "schedule.entry",
      "kind": "实现",
      "conditions": "从单课和选课面板进入",
      "value": "展开单课，若没有不可用原因，进行中的课显示「继续训练」，待开始的课显示「开始训练」。点首页训练主按钮时，已有收起的训练会优先尝试恢复。没有收起的训练且未完成项超过一节，才打开选课面板。面板只列待开始和进行中的课，关闭时才用选中的编号启动。空着退出不会启动训练。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L343-L352",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1476-L1491",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1564-L1566",
        "CuePhys/Core/Localization/CueLanguage.swift#L5827-L5828",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L241",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L353",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L492-L496",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1167-L1169",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1462-L1465",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L2628-L2634"
      ]
    },
    {
      "key": "schedule.interpret",
      "kind": "实现",
      "conditions": "上一组已经收起",
      "value": "假设正在连练甲、乙，收起后展开乙的详情并点训练按钮。只要所选课程都在原组里，训练仍属于当前身份且权限会话版本未变，程序就会恢复原训练，不负责跳到乙的第一项。身份或权限会话版本已变时会中止恢复。若点的是组外另一节丙，就会提示先处理当前训练，丙不会追加到这组。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1568-L1579",
        "CuePhys/Core/Localization/CueLanguage.swift#L1841",
        "CuePhys/App/AppRouter.swift#L119",
        "CuePhys/App/AppRouter.swift#L133-L143",
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L2628-L2634",
        "CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift#L367-L370",
        "CuePhys/Data/Services/SubscriptionManager.swift#L103"
      ]
    },
    {
      "key": "schedule.edge",
      "kind": "实现",
      "conditions": "第一次连练甲、乙",
      "value": "两节都要能从未完成列表取出，编号不能重复，每节都必须有动作并通过内容权限检查。随后检查第一节的状态，若它尚待开始，就只把它标成进行中，保存后按序列启动。若乙的权限检查失败，甲也不会在这一步开始。普通保存错误会撤销刚才对首项的修改并提示失败。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Training/Views/TrainingHomeView.swift#L1580-L1613"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

从今日安排选课时，先看有没有收起的训练。已有训练会影响这次点按是继续、提醒，还是新开一组。

## 从单课和选课面板进入

展开单课，若没有不可用原因，进行中的课显示「继续训练」，待开始的课显示「开始训练」。点首页训练主按钮时，已有收起的训练会优先尝试恢复。没有收起的训练且未完成项超过一节，才打开选课面板。面板只列待开始和进行中的课，关闭时才用选中的编号启动。空着退出不会启动训练。

## 上一组已经收起

假设正在连练甲、乙，收起后展开乙的详情并点训练按钮。只要所选课程都在原组里，训练仍属于当前身份且权限会话版本未变，程序就会恢复原训练，不负责跳到乙的第一项。身份或权限会话版本已变时会中止恢复。若点的是组外另一节丙，就会提示先处理当前训练，丙不会追加到这组。

## 第一次连练甲、乙

两节都要能从未完成列表取出，编号不能重复，每节都必须有动作并通过内容权限检查。随后检查第一节的状态，若它尚待开始，就只把它标成进行中，保存后按序列启动。若乙的权限检查失败，甲也不会在这一步开始。普通保存错误会撤销刚才对首项的修改并提示失败。
