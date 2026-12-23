# 绑定微信或 Apple 时，怎样分辨已绑定、不可用和授权中

```json
{
  "schema": 2,
  "id": "journey.link",
  "volume": "V07",
  "title": "绑定微信或 Apple 时，怎样分辨已绑定、不可用和授权中",
  "summary": "已登录时从「我的」进入账号安全。先看对应方式右侧的说明，再决定是要发起授权、等候，还是检查微信是否可用。",
  "aliases": [
    "微信",
    "Apple",
    "取消授权",
    "绑定灰色"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/Profile/Views/ProfileView.swift#L118-L120",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L418-L425",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L66-L70",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L612-L633",
    "CuePhys/Core/Localization/CueLanguage.swift#L1883",
    "CuePhys/Core/Localization/CueLanguage.swift#L1886-L1889",
    "CuePhys/Core/Localization/CueLanguage.swift#L1904",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L622-L632",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L675-L683",
    "CuePhys/Core/Localization/CueLanguage.swift#L1903",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L622-L651",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L685-L694",
    "CuePhys/Core/Localization/CueLanguage.swift#L1860"
  ],
  "claims": [
    {
      "key": "link.entry",
      "kind": "实现",
      "conditions": "账号安全里两行都点不了",
      "value": "标为已绑定的方式会禁用。正在绑定任一方式或正在删除账号时，两行一起禁用。若账号只关联了微信，界面还会显示 Apple 提示。是否已经关联仍以该行读取的绑定列表为准。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/ProfileView.swift#L118-L120",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L418-L425",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L66-L70",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L612-L633",
        "CuePhys/Core/Localization/CueLanguage.swift#L1883",
        "CuePhys/Core/Localization/CueLanguage.swift#L1886-L1889",
        "CuePhys/Core/Localization/CueLanguage.swift#L1904"
      ]
    },
    {
      "key": "link.interpret",
      "kind": "实现",
      "conditions": "只有微信一行不可用",
      "value": "未绑定且未在授权时，微信一行可能显示「绑定」「未安装微信」或「暂未开放」。后两种不能发起绑定，其中「暂未开放」对应未配置分支。Apple 的待绑定说明不依赖微信状态。因此排查微信按钮时，要把设备未安装与应用侧未配置分开记录。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/SettingsView.swift#L622-L632",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L675-L683",
        "CuePhys/Core/Localization/CueLanguage.swift#L1886-L1889",
        "CuePhys/Core/Localization/CueLanguage.swift#L1903"
      ]
    },
    {
      "key": "link.edge",
      "kind": "实现",
      "conditions": "授权卡住或返回错误",
      "value": "微信绑定进行中有取消授权按钮，按下会请求取消当前任务。取消异常直接返回，其他错误转成页面提示。取消后没见到错误提示，仍要看对应行有没有显示已绑定，不能把安静返回当成授权完成。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/SettingsView.swift#L622-L651",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L685-L694",
        "CuePhys/Core/Localization/CueLanguage.swift#L1860"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

已登录时从「我的」进入账号安全。先看对应方式右侧的说明，再决定是要发起授权、等候，还是检查微信是否可用。

## 账号安全里两行都点不了

标为已绑定的方式会禁用。正在绑定任一方式或正在删除账号时，两行一起禁用。若账号只关联了微信，界面还会显示 Apple 提示。是否已经关联仍以该行读取的绑定列表为准。

## 只有微信一行不可用

未绑定且未在授权时，微信一行可能显示「绑定」「未安装微信」或「暂未开放」。后两种不能发起绑定，其中「暂未开放」对应未配置分支。Apple 的待绑定说明不依赖微信状态。因此排查微信按钮时，要把设备未安装与应用侧未配置分开记录。

## 授权卡住或返回错误

微信绑定进行中有取消授权按钮，按下会请求取消当前任务。取消异常直接返回，其他错误转成页面提示。取消后没见到错误提示，仍要看对应行有没有显示已绑定，不能把安静返回当成授权完成。
