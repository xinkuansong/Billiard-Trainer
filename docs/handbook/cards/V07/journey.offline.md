# 离线时还能看见个人资料，为什么找不到账号安全

```json
{
  "schema": 2,
  "id": "journey.offline",
  "volume": "V07",
  "title": "离线时还能看见个人资料，为什么找不到账号安全",
  "summary": "先去「我的」看头像区下方有没有「重新连接账号」。离线账号保留个人入口，但账号安全只对已认证会话开放。",
  "aliases": [
    "离线账号",
    "重新连接账号",
    "账号安全断网"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/Profile/Views/ProfileView.swift#L52-L71",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L418-L425",
    "CuePhys/Data/Services/AuthState.swift#L268-L281",
    "CuePhys/Core/Localization/CueLanguage.swift#L1920",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L55-L67",
    "CuePhys/Data/Services/AuthState.swift#L338-L349",
    "CuePhys/Data/Services/AuthState.swift#L522-L530",
    "CuePhys/Data/Services/AuthState.swift#L387-L395",
    "CuePhys/App/CuePhysApp.swift#L187",
    "CuePhys/Data/Services/AuthState.swift#L338-L382",
    "CuePhys/App/CuePhysApp.swift#L112-L113",
    "CuePhys/Data/Services/AuthState.swift#L325-L336"
  ],
  "claims": [
    {
      "key": "offline.entry",
      "kind": "实现",
      "conditions": "看见个人页却少了一个入口",
      "value": "已认证和离线账号都会走个人页的账号分支，显示个人头部和月度概览。离线时这里还会出现重连按钮。账号安全入口另查认证状态，所以不能只凭看得见个人头部判断账号已连上。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/ProfileView.swift#L52-L71",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L418-L425",
        "CuePhys/Data/Services/AuthState.swift#L268-L281",
        "CuePhys/Core/Localization/CueLanguage.swift#L1920"
      ]
    },
    {
      "key": "offline.interpret",
      "kind": "实现",
      "conditions": "恢复网络后仍显示离线",
      "value": "把应用切回前台，或在离线提示下点「重新连接账号」。手动重试只处理离线账号或会话不可用两种状态，正在恢复或退出时直接返回。连续点按无法强行启动第二次恢复。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/ProfileView.swift#L55-L67",
        "CuePhys/Data/Services/AuthState.swift#L338-L349",
        "CuePhys/Data/Services/AuthState.swift#L522-L530",
        "CuePhys/Core/Localization/CueLanguage.swift#L1920",
        "CuePhys/Data/Services/AuthState.swift#L387-L395",
        "CuePhys/App/CuePhysApp.swift#L187"
      ]
    },
    {
      "key": "offline.edge",
      "kind": "实现",
      "conditions": "等多久能恢复",
      "value": "自动重试要求应用活跃、网络未被判定为不可用、持有刷新凭据且当前会话需要恢复。回到前台或网络恢复时可请求立即尝试，普通延迟重试会逐步延长，最长间隔设为 60 秒。这个数字约束重试计时，无法承诺一分钟内连上服务器。",
      "exceptions": [],
      "sources": [
        "CuePhys/Data/Services/AuthState.swift#L338-L382",
        "CuePhys/App/CuePhysApp.swift#L112-L113",
        "CuePhys/App/CuePhysApp.swift#L187",
        "CuePhys/Data/Services/AuthState.swift#L325-L336",
        "CuePhys/Data/Services/AuthState.swift#L387-L395"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

先去「我的」看头像区下方有没有「重新连接账号」。离线账号保留个人入口，但账号安全只对已认证会话开放。

## 看见个人页却少了一个入口

已认证和离线账号都会走个人页的账号分支，显示个人头部和月度概览。离线时这里还会出现重连按钮。账号安全入口另查认证状态，所以不能只凭看得见个人头部判断账号已连上。

## 恢复网络后仍显示离线

把应用切回前台，或在离线提示下点「重新连接账号」。手动重试只处理离线账号或会话不可用两种状态，正在恢复或退出时直接返回。连续点按无法强行启动第二次恢复。

## 等多久能恢复

自动重试要求应用活跃、网络未被判定为不可用、持有刷新凭据且当前会话需要恢复。回到前台或网络恢复时可请求立即尝试，普通延迟重试会逐步延长，最长间隔设为 60 秒。这个数字约束重试计时，无法承诺一分钟内连上服务器。
