# 登录后提示是否合并游客记录，两个选择分别影响什么

```json
{
  "schema": 2,
  "id": "journey.migration",
  "volume": "V08",
  "title": "登录后提示是否合并游客记录，两个选择分别影响什么",
  "summary": "看到等待选择的提示时，先确认当前登录的是要接收记录的账号。合并会改变本机数据的归属，拒绝合并仍可走账号同步。",
  "aliases": [
    "游客合并",
    "拒绝迁移",
    "游客球形"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L158-L190",
    "CuePhys/Core/Localization/CueLanguage.swift#L2063",
    "CuePhys/Features/Profile/Views/LoginView.swift#L589-L594",
    "CuePhys/Core/Localization/CueLanguage.swift#L2041-L2044",
    "CuePhys/App/CuePhysApp.swift#L229-L235",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L197-L223",
    "CuePhys/Data/Services/AuthState.swift#L696-L701",
    "CuePhys/App/CuePhysApp.swift#L236-L242",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L226-L232",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L171-L181",
    "CuePhys/Core/Localization/CueLanguage.swift#L2056-L2057",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L579-L586",
    "CuePhys/Data/Services/AuthState.swift#L703-L708",
    "CuePhys/Data/Services/AuthState.swift#L247",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L5-L9",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L253-L258"
  ],
  "claims": [
    {
      "key": "migration.entry",
      "kind": "实现",
      "conditions": "为何刚登录就停在等待合并",
      "value": "云同步开启、允许导入并且本次允许询问时，只要发现游客数据或自定义球形模板就可能提出合并。到这里程序只发出询问，还没有在这个分支搬移或上传游客数据。若检查出错，可在数据管理页查看原因。只有从「立即同步」发起的检查失败时才弹窗。",
      "exceptions": [],
      "sources": [
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L158-L190",
        "CuePhys/Core/Localization/CueLanguage.swift#L2063",
        "CuePhys/Features/Profile/Views/LoginView.swift#L589-L594",
        "CuePhys/Core/Localization/CueLanguage.swift#L2041-L2044"
      ]
    },
    {
      "key": "migration.interpret",
      "kind": "实现",
      "conditions": "决定把游客练习带入这个账号",
      "value": "点「合并并同步」后会核对受邀账号、当前身份、导入资格和云同步开关。获得写入机会后先处理游客数据，再转移自定义球形。发生错误时，数据管理页显示迁移失败。只有从「立即同步」发起的这轮操作才会弹出失败提示。两步都走完且身份仍有效，才通知页面更新并进入全量同步，所以页面刷新和云端完成要分开看。",
      "exceptions": [],
      "sources": [
        "CuePhys/App/CuePhysApp.swift#L229-L235",
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L197-L223",
        "CuePhys/Features/Profile/Views/LoginView.swift#L589-L594",
        "CuePhys/Data/Services/AuthState.swift#L696-L701",
        "CuePhys/Core/Localization/CueLanguage.swift#L2041-L2044"
      ]
    },
    {
      "key": "migration.edge",
      "kind": "实现",
      "conditions": "只想取回原账号的内容",
      "value": "点「不合并」后，在账号仍匹配且云同步开启时继续全量同步，保留游客数据和游客队列。若看到的是游客记录仅保存在本机、以后也不合并的限制提示，这属于另一种情况，不能向用户承诺登录后一定有合并选项。",
      "exceptions": [],
      "sources": [
        "CuePhys/App/CuePhysApp.swift#L236-L242",
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L226-L232",
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L171-L181",
        "CuePhys/Core/Localization/CueLanguage.swift#L2056-L2057",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L579-L586",
        "CuePhys/Features/Profile/Views/LoginView.swift#L589-L594",
        "CuePhys/Data/Services/AuthState.swift#L703-L708",
        "CuePhys/Data/Services/AuthState.swift#L247",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L5-L9",
        "CuePhys/Core/Localization/CueLanguage.swift#L2041-L2044",
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L253-L258"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

看到等待选择的提示时，先确认当前登录的是要接收记录的账号。合并会改变本机数据的归属，拒绝合并仍可走账号同步。

## 为何刚登录就停在等待合并

云同步开启、允许导入并且本次允许询问时，只要发现游客数据或自定义球形模板就可能提出合并。到这里程序只发出询问，还没有在这个分支搬移或上传游客数据。若检查出错，可在数据管理页查看原因。只有从「立即同步」发起的检查失败时才弹窗。

## 决定把游客练习带入这个账号

点「合并并同步」后会核对受邀账号、当前身份、导入资格和云同步开关。获得写入机会后先处理游客数据，再转移自定义球形。发生错误时，数据管理页显示迁移失败。只有从「立即同步」发起的这轮操作才会弹出失败提示。两步都走完且身份仍有效，才通知页面更新并进入全量同步，所以页面刷新和云端完成要分开看。

## 只想取回原账号的内容

点「不合并」后，在账号仍匹配且云同步开启时继续全量同步，保留游客数据和游客队列。若看到的是游客记录仅保存在本机、以后也不合并的限制提示，这属于另一种情况，不能向用户承诺登录后一定有合并选项。
