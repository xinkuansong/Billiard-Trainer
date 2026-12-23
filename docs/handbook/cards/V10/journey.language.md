# 通用设置里找不到语言，怎样判断版本和回退结果

```json
{
  "schema": 2,
  "id": "journey.language",
  "volume": "V10",
  "title": "通用设置里找不到语言，怎样判断版本和回退结果",
  "summary": "排查语言先分清构建。当前源码把应用内语言入口放在 DEBUG 条件下，非 DEBUG 的可用语言集合只含简体中文。",
  "aliases": [
    "切换语言",
    "English",
    "繁體中文",
    "自动",
    "跟随系统"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/Profile/Views/ProfileView.swift#L112-L114",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L401-L407",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L53-L59",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L174-L196",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L868-L904",
    "CuePhys/Core/Localization/CueLanguage.swift#L4-L23",
    "CuePhys/Core/Localization/CueLanguage.swift#L5854",
    "CuePhys/Core/Localization/CueLanguage.swift#L5855-L5857",
    "CuePhys/Core/Localization/CueLanguage.swift#L24-L57",
    "CuePhys/App/RootView.swift#L67-L69",
    "CuePhys/App/CueLanguageEnvironment.swift#L32-L42",
    "CuePhys/Core/Localization/CueLanguage.swift#L3-L15",
    "CuePhys/Core/Localization/CueLanguage.swift#L25-L57",
    "CuePhys/App/CueLanguageEnvironment.swift#L3-L11"
  ],
  "claims": [
    {
      "key": "language.entry",
      "kind": "实现",
      "conditions": "在调试版找入口",
      "value": "从「我的」进「通用设置」，在显示区找地球图标和当前语言名称。语言页列出「跟随系统」和构建允许的语言，点选会写入偏好并以勾号标出。调试版能选简体中文、繁體中文和 English，不能据此推断其他构建也开放了同一菜单。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/ProfileView.swift#L112-L114",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L401-L407",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L53-L59",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L174-L196",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L868-L904",
        "CuePhys/Core/Localization/CueLanguage.swift#L4-L23",
        "CuePhys/Core/Localization/CueLanguage.swift#L5854",
        "CuePhys/Core/Localization/CueLanguage.swift#L5855-L5857"
      ]
    },
    {
      "key": "language.interpret",
      "kind": "实现",
      "conditions": "选「跟随系统」后，系统首选语言不受支持",
      "value": "程序按系统偏好顺序寻找已开放的语言。中文标签优先看 Hans 或 Hant，没有这些标记时再看台港澳地区。比如调试版首选法语、其次是香港中文，会跳过法语并选繁体。没有任何匹配时优先用可用的英文，其次是简体。",
      "exceptions": [],
      "sources": [
        "CuePhys/Core/Localization/CueLanguage.swift#L24-L57",
        "CuePhys/App/RootView.swift#L67-L69",
        "CuePhys/App/CueLanguageEnvironment.swift#L32-L42"
      ]
    },
    {
      "key": "language.edge",
      "kind": "实现",
      "conditions": "曾选过英文，换构建后显示简体",
      "value": "保存的选择只有仍在可用集合中才直接生效。非 DEBUG 构建不挂载读取语言偏好的调试组件，界面语言环境默认用简体。即使把保留的英文偏好传给解析函数，默认可用集合也只有简体，结果仍是简体。排查时分别记录构建条件、保存值和实际显示语言，不能从界面语言推断训练单位或时区也发生了变化。",
      "exceptions": [],
      "sources": [
        "CuePhys/Core/Localization/CueLanguage.swift#L3-L15",
        "CuePhys/Core/Localization/CueLanguage.swift#L25-L57",
        "CuePhys/App/RootView.swift#L67-L69",
        "CuePhys/App/CueLanguageEnvironment.swift#L3-L11",
        "CuePhys/App/CueLanguageEnvironment.swift#L32-L42"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

排查语言先分清构建。当前源码把应用内语言入口放在 DEBUG 条件下，非 DEBUG 的可用语言集合只含简体中文。

## 在调试版找入口

从「我的」进「通用设置」，在显示区找地球图标和当前语言名称。语言页列出「跟随系统」和构建允许的语言，点选会写入偏好并以勾号标出。调试版能选简体中文、繁體中文和 English，不能据此推断其他构建也开放了同一菜单。

## 选「跟随系统」后，系统首选语言不受支持

程序按系统偏好顺序寻找已开放的语言。中文标签优先看 Hans 或 Hant，没有这些标记时再看台港澳地区。比如调试版首选法语、其次是香港中文，会跳过法语并选繁体。没有任何匹配时优先用可用的英文，其次是简体。

## 曾选过英文，换构建后显示简体

保存的选择只有仍在可用集合中才直接生效。非 DEBUG 构建不挂载读取语言偏好的调试组件，界面语言环境默认用简体。即使把保留的英文偏好传给解析函数，默认可用集合也只有简体，结果仍是简体。排查时分别记录构建条件、保存值和实际显示语言，不能从界面语言推断训练单位或时区也发生了变化。
