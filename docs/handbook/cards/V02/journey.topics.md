# 练习｜只记得「第二球」，怎样找到两球走位

```json
{
  "schema": 2,
  "id": "journey.topics",
  "volume": "V02",
  "title": "练习｜只记得「第二球」，怎样找到两球走位",
  "summary": "在练习栏可以用卡片副标题找项目。搜「第二球」能匹配两球走位的说明，前提是分组和主题都允许它出现。",
  "aliases": [
    "练习",
    "两球走位",
    "第二球",
    "主题搜索"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L189-L199",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L347-L350",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L470-L475",
    "CuePhys/App/MainTabView.swift#L48-L58",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L348-L349",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L438-L468",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L492-L515",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L104-L119",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L555-L566",
    "CuePhys/Core/Localization/CueLanguage.swift#L1671",
    "CuePhys/Core/Localization/CueLanguage.swift#L2439",
    "CuePhys/Core/Localization/CueLanguage.swift#L2465",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L640-L649",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L674-L682",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L65-L79",
    "CuePhys/Data/Services/SubscriptionManager.swift#L296-L301",
    "CuePhys/Data/Services/StoreKitService.swift#L77-L83",
    "CuePhys/App/MainTabView.swift#L299-L300",
    "CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift#L58-L60",
    "CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift#L93",
    "CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift#L251-L255",
    "CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift#L324-L328",
    "CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift#L19-L38",
    "CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift#L68-L73",
    "CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift#L196-L205",
    "CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift#L348-L354",
    "CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift#L378",
    "CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift#L322-L328"
  ],
  "claims": [
    {
      "key": "topics.entry",
      "kind": "实现",
      "conditions": "记得目标，忘了项目名",
      "value": "在练习栏搜索框输入「第二球」。两球走位副标题写着「打进第一球，为第二球留下位置」。匹配同时检查标题和副标题，切到非简体界面后还会检查当地语言的显示文字，因此仍可以试这段简体关键词。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L189-L199",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L347-L350",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L470-L475",
        "CuePhys/App/MainTabView.swift#L48-L58"
      ]
    },
    {
      "key": "topics.interpret",
      "kind": "实现",
      "conditions": "搜完只剩几个分组",
      "value": "先在侧栏选「全部」，再从搜索旁的主题菜单选「全部」。程序先限定分组，再按主题过滤，最后才查文字。两球走位带有「走位」和「加塞」两个主题标识，选了其他主题时，输入完整项目名也无法绕过过滤。空分组会从结果中隐藏。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L348-L349",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L438-L468",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L492-L515",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L104-L119",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L555-L566",
        "CuePhys/Core/Localization/CueLanguage.swift#L1671",
        "CuePhys/Core/Localization/CueLanguage.swift#L2439",
        "CuePhys/Core/Localization/CueLanguage.swift#L2465"
      ]
    },
    {
      "key": "topics.edge",
      "kind": "实现",
      "conditions": "两球走位需要 Pro 吗",
      "value": "从这张卡进入的是二维两球走位（twoBallPractice2D）。入口不要求 Pro，游客也可直接进入。进入后，开始练习还会检查权限。非会员在设置页请求自由模式时就会弹出订阅页，达到限额后尝试开始也会触发订阅。排查时要分清是点卡片、切换模式，还是开始练习。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L348-L349",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L640-L649",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L674-L682",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L65-L79",
        "CuePhys/Data/Services/SubscriptionManager.swift#L296-L301",
        "CuePhys/Data/Services/StoreKitService.swift#L77-L83",
        "CuePhys/App/MainTabView.swift#L299-L300",
        "CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift#L58-L60",
        "CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift#L93",
        "CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift#L251-L255",
        "CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift#L324-L328",
        "CuePhys/Features/TwoBallPractice/TwoBallPracticeView.swift#L19-L38",
        "CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift#L68-L73",
        "CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift#L196-L205",
        "CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift#L348-L354",
        "CuePhys/Features/AngleTraining/Views/SceneTrainingSettings.swift#L378",
        "CuePhys/Features/TwoBallPractice/TwoBallPracticeViewModel.swift#L322-L328"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

在练习栏可以用卡片副标题找项目。搜「第二球」能匹配两球走位的说明，前提是分组和主题都允许它出现。

## 记得目标，忘了项目名

在练习栏搜索框输入「第二球」。两球走位副标题写着「打进第一球，为第二球留下位置」。匹配同时检查标题和副标题，切到非简体界面后还会检查当地语言的显示文字，因此仍可以试这段简体关键词。

## 搜完只剩几个分组

先在侧栏选「全部」，再从搜索旁的主题菜单选「全部」。程序先限定分组，再按主题过滤，最后才查文字。两球走位带有「走位」和「加塞」两个主题标识，选了其他主题时，输入完整项目名也无法绕过过滤。空分组会从结果中隐藏。

## 两球走位需要 Pro 吗

从这张卡进入的是二维两球走位（twoBallPractice2D）。入口不要求 Pro，游客也可直接进入。进入后，开始练习还会检查权限。非会员在设置页请求自由模式时就会弹出订阅页，达到限额后尝试开始也会触发订阅。排查时要分清是点卡片、切换模式，还是开始练习。
