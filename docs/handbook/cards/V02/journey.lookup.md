# 动作库｜搜得到名称，换个球种就找不到了

```json
{
  "schema": 2,
  "id": "journey.lookup",
  "volume": "V02",
  "title": "动作库｜搜得到名称，换个球种就找不到了",
  "summary": "先用一小段中英文动作名查找，再逐项加回球种、等级和角标。这样能找出是哪项筛选排除了这节课。",
  "aliases": [
    "搜索",
    "动作名",
    "九球",
    "中式八球",
    "筛选"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L81-L89",
    "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L129-L162",
    "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L18-L24",
    "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L131-L137",
    "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L179-L185",
    "CuePhys/App/MainTabView.swift#L37",
    "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L392-L406",
    "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L139-L149",
    "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L27-L49",
    "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L498-L505",
    "CuePhys/Core/Localization/CueLanguage.swift#L1671",
    "CuePhys/Core/Localization/CueLanguage.swift#L2419-L2420",
    "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L179-L204",
    "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L215-L234",
    "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L507-L519",
    "CuePhys/Core/Localization/CueLanguage.swift#L2415",
    "CuePhys/Core/Localization/CueLanguage.swift#L2422"
  ],
  "claims": [
    {
      "key": "lookup.entry",
      "kind": "实现",
      "conditions": "只记得讲解里的一句话",
      "value": "动作库上方是搜索和筛选菜单，下方有等级选项。名称索引用中文名和英文名，允许局部匹配。额外搜索别名只在 DEBUG 编译分支加入。手上只有精讲中的一句话时，先提炼出动作名，直接粘贴整句可能没有结果。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L81-L89",
        "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L129-L162",
        "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L18-L24",
        "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L131-L137",
        "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L179-L185",
        "CuePhys/App/MainTabView.swift#L37",
        "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L392-L406"
      ]
    },
    {
      "key": "lookup.interpret",
      "kind": "实现",
      "conditions": "切换球种仍看到同一动作",
      "value": "通用动作会同时通过「中式台球」和「9球」筛选。比如一项同时出现在两种结果里，先检查它是否通用。菜单提供「全部」「中式台球」「9球」三种选择，内部还有通用匹配逻辑，不能据此要求用户找到第四个选项。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L139-L149",
        "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L27-L49",
        "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L498-L505",
        "CuePhys/Core/Localization/CueLanguage.swift#L1671",
        "CuePhys/Core/Localization/CueLanguage.swift#L2419-L2420"
      ]
    },
    {
      "key": "lookup.edge",
      "kind": "实现",
      "conditions": "放宽球种仍没出现",
      "value": "把等级和侧栏分类调回「全部」，再把「动作类型」设为「全部角标」。筛选逐层缩小列表，选定分类时主分类或次分类任一命中即可。按分类找熟悉的动作时，别只凭它通常所在的那一类判断结果。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L179-L204",
        "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L215-L234",
        "CuePhys/Features/DrillLibrary/Views/DrillListView.swift#L507-L519",
        "CuePhys/Core/Localization/CueLanguage.swift#L2415",
        "CuePhys/Core/Localization/CueLanguage.swift#L2422",
        "CuePhys/Core/Localization/CueLanguage.swift#L1671"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

先用一小段中英文动作名查找，再逐项加回球种、等级和角标。这样能找出是哪项筛选排除了这节课。

## 只记得讲解里的一句话

动作库上方是搜索和筛选菜单，下方有等级选项。名称索引用中文名和英文名，允许局部匹配。额外搜索别名只在 DEBUG 编译分支加入。手上只有精讲中的一句话时，先提炼出动作名，直接粘贴整句可能没有结果。

## 切换球种仍看到同一动作

通用动作会同时通过「中式台球」和「9球」筛选。比如一项同时出现在两种结果里，先检查它是否通用。菜单提供「全部」「中式台球」「9球」三种选择，内部还有通用匹配逻辑，不能据此要求用户找到第四个选项。

## 放宽球种仍没出现

把等级和侧栏分类调回「全部」，再把「动作类型」设为「全部角标」。筛选逐层缩小列表，选定分类时主分类或次分类任一命中即可。按分类找熟悉的动作时，别只凭它通常所在的那一类判断结果。
