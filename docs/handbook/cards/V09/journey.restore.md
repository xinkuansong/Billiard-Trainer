# 恢复购买后仍未解锁，该核对哪个账号

```json
{
  "schema": 2,
  "id": "journey.restore",
  "volume": "V09",
  "title": "恢复购买后仍未解锁，该核对哪个账号",
  "summary": "恢复后先看提示。同步失败、没有购买记录、仍待确认和购买归属其他账号，处理方式各有不同。",
  "aliases": [
    "恢复购买",
    "永久会员",
    "终身会员",
    "Apple账户"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L259-L274",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L568-L572",
    "CuePhys/Data/Services/SubscriptionManager.swift#L739-L765",
    "CuePhys/Data/Services/SubscriptionManager.swift#L801-L803",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L213-L232",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L242-L244",
    "CuePhys/Features/Profile/Views/LoginView.swift#L23-L30",
    "CuePhys/Core/Localization/CueLanguage.swift#L1877",
    "CuePhys/Data/Services/SubscriptionManager.swift#L776-L800",
    "CuePhys/Data/Services/SubscriptionManager.swift#L828-L842",
    "CuePhys/Data/Services/StoreKitService.swift#L211-L239",
    "CuePhys/Core/Localization/CueLanguage.swift#L2143-L2144",
    "CuePhys/Core/Localization/CueLanguage.swift#L2154-L2155",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L224-L232",
    "CuePhys/Data/Services/SubscriptionManager.swift#L799-L826",
    "CuePhys/Core/Localization/CueLanguage.swift#L2149",
    "CuePhys/Data/Services/SubscriptionManager.swift#L548-L558"
  ],
  "claims": [
    {
      "key": "restore.entry",
      "kind": "实现",
      "conditions": "在购买页点恢复",
      "value": "加载中顶部恢复按钮不可点。没有本地账号时，点它先进入登录页。只允许本机训练的游客会看到限制说明，页面不提供登录按钮。进入恢复流程还要检查会话能否承接权益。交易繁忙或用户取消时不会弹出恢复结果提示，单凭没弹框无法判断有没有购买记录。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L259-L274",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L568-L572",
        "CuePhys/Data/Services/SubscriptionManager.swift#L739-L765",
        "CuePhys/Data/Services/SubscriptionManager.swift#L801-L803",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L213-L232",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L242-L244",
        "CuePhys/Features/Profile/Views/LoginView.swift#L23-L30",
        "CuePhys/Core/Localization/CueLanguage.swift#L1877"
      ]
    },
    {
      "key": "restore.interpret",
      "kind": "实现",
      "conditions": "购买记录已同步，会员还是待确认",
      "value": "同步后仍需确认时，App 等一秒再查询。若只剩本机旧提示，在线手动同步成功、两轮查询及交易历史均无相关交易后，页面会恢复普通购买按钮。恢复操作本身不会发起付款。若已购买，请核对原购买账户，勿重复购买。若有未验证或待交付交易，继续等待确认。只有验证到当前账号的有效权益且终身权益不再待确认，才会提示恢复成功。",
      "exceptions": [],
      "sources": [
        "CuePhys/Data/Services/SubscriptionManager.swift#L776-L800",
        "CuePhys/Data/Services/SubscriptionManager.swift#L828-L842",
        "CuePhys/Data/Services/StoreKitService.swift#L211-L239",
        "CuePhys/Core/Localization/CueLanguage.swift#L2143-L2144",
        "CuePhys/Core/Localization/CueLanguage.swift#L2154-L2155",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L224-L232"
      ]
    },
    {
      "key": "restore.edge",
      "kind": "实现",
      "conditions": "提示换账号，还是提示联网",
      "value": "归属其他账号的提示要求登录购买时使用的 CuePhys 账号，原账号已注销时走「关于与反馈」。若提示 App Store 未能同步购买记录，提示指向购买时的 Apple 账户。程序识别到网络错误时还会区分离线、超时和其他连接问题，建议保留原提示再排查。",
      "exceptions": [],
      "sources": [
        "CuePhys/Data/Services/SubscriptionManager.swift#L799-L826",
        "CuePhys/Core/Localization/CueLanguage.swift#L2149",
        "CuePhys/Core/Localization/CueLanguage.swift#L2154-L2155",
        "CuePhys/Data/Services/SubscriptionManager.swift#L548-L558"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

恢复后先看提示。同步失败、没有购买记录、仍待确认和购买归属其他账号，处理方式各有不同。

## 在购买页点恢复

加载中顶部恢复按钮不可点。没有本地账号时，点它先进入登录页。只允许本机训练的游客会看到限制说明，页面不提供登录按钮。进入恢复流程还要检查会话能否承接权益。交易繁忙或用户取消时不会弹出恢复结果提示，单凭没弹框无法判断有没有购买记录。

## 购买记录已同步，会员还是待确认

同步后仍需确认时，App 等一秒再查询。若只剩本机旧提示，在线手动同步成功、两轮查询及交易历史均无相关交易后，页面会恢复普通购买按钮。恢复操作本身不会发起付款。若已购买，请核对原购买账户，勿重复购买。若有未验证或待交付交易，继续等待确认。只有验证到当前账号的有效权益且终身权益不再待确认，才会提示恢复成功。

## 提示换账号，还是提示联网

归属其他账号的提示要求登录购买时使用的 CuePhys 账号，原账号已注销时走「关于与反馈」。若提示 App Store 未能同步购买记录，提示指向购买时的 Apple 账户。程序识别到网络错误时还会区分离线、超时和其他连接问题，建议保留原提示再排查。
