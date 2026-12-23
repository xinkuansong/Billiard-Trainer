# 同步显示没有新增，为什么另一台设备仍少了收藏

```json
{
  "schema": 2,
  "id": "journey.sync",
  "volume": "V08",
  "title": "同步显示没有新增，为什么另一台设备仍少了收藏",
  "summary": "在「我的」打开「数据管理」，先读同步范围。按页面说明，训练记录、角度与瞄准成绩和自定义球形在同步范围内，收藏、计划与训练安排留在本机。",
  "aliases": [
    "同步未完成",
    "立即同步",
    "换设备",
    "没有新增"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/Profile/Views/ProfileView.swift#L113-L115",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L410-L414",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L536-L586",
    "CuePhys/Core/Localization/CueLanguage.swift#L2055-L2063",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L64-L65",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L5-L9",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L283-L304",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L551-L567",
    "CuePhys/Data/Services/SyncQueueManager.swift#L142-L151",
    "CuePhys/Data/Services/SyncQueueManager.swift#L225-L256",
    "CuePhys/Core/Localization/CueLanguage.swift#L2049",
    "CuePhys/Core/Localization/CueLanguage.swift#L2067",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L305-L321",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L261-L272",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L93-L101",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L294-L318",
    "CuePhys/Core/Localization/CueLanguage.swift#L2060",
    "CuePhys/Core/Localization/CueLanguage.swift#L2068-L2073"
  ],
  "claims": [
    {
      "key": "sync.entry",
      "kind": "实现",
      "conditions": "找不到立即同步按钮",
      "value": "已登录时先看「训练数据云同步」开关，打开后才有「立即同步」。当前身份正在同步时按钮会禁用，状态文字也只展示给对应身份。游客或离线账号应先看这里给出的登录、离线或本机限制说明。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/ProfileView.swift#L113-L115",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L410-L414",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L536-L586",
        "CuePhys/Core/Localization/CueLanguage.swift#L2055-L2063",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L64-L65",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L5-L9"
      ]
    },
    {
      "key": "sync.interpret",
      "kind": "实现",
      "conditions": "分清未完成与还在继续",
      "value": "只有点「立即同步」后，该轮失败才会弹窗。登录、开启同步、回到前台和自动重试失败时，可在数据管理页查看状态。上传、恢复、球形同步失败或无法读取待上传数量时，系统会安排重试。准备上传时若本机数据库正忙，记录会保留在队列里。其余步骤成功且仍有待办时，系统会继续同步。",
      "exceptions": [],
      "sources": [
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L283-L304",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L551-L567",
        "CuePhys/Data/Services/SyncQueueManager.swift#L142-L151",
        "CuePhys/Data/Services/SyncQueueManager.swift#L225-L256",
        "CuePhys/Core/Localization/CueLanguage.swift#L2049",
        "CuePhys/Core/Localization/CueLanguage.swift#L2067",
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L305-L321",
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L261-L272",
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L93-L101"
      ]
    },
    {
      "key": "sync.edge",
      "kind": "实现",
      "conditions": "读懂新增数字",
      "value": "本轮各项未报告失败且队列没有待办时，这里的新增只数恢复时插入的训练记录和成绩。两项都是零就走无新增提示，即便这轮处理了自定义球形。核对换机结果时应分别查记录和球形，别用这两个数字推算收藏、计划或上传总数。",
      "exceptions": [],
      "sources": [
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L294-L318",
        "CuePhys/Core/Localization/CueLanguage.swift#L2060",
        "CuePhys/Core/Localization/CueLanguage.swift#L2068-L2073"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

在「我的」打开「数据管理」，先读同步范围。按页面说明，训练记录、角度与瞄准成绩和自定义球形在同步范围内，收藏、计划与训练安排留在本机。

## 找不到立即同步按钮

已登录时先看「训练数据云同步」开关，打开后才有「立即同步」。当前身份正在同步时按钮会禁用，状态文字也只展示给对应身份。游客或离线账号应先看这里给出的登录、离线或本机限制说明。

## 分清未完成与还在继续

只有点「立即同步」后，该轮失败才会弹窗。登录、开启同步、回到前台和自动重试失败时，可在数据管理页查看状态。上传、恢复、球形同步失败或无法读取待上传数量时，系统会安排重试。准备上传时若本机数据库正忙，记录会保留在队列里。其余步骤成功且仍有待办时，系统会继续同步。

## 读懂新增数字

本轮各项未报告失败且队列没有待办时，这里的新增只数恢复时插入的训练记录和成绩。两项都是零就走无新增提示，即便这轮处理了自定义球形。核对换机结果时应分别查记录和球形，别用这两个数字推算收藏、计划或上传总数。
