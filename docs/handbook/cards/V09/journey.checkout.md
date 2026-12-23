# 点了 Pro 主按钮，怎样判断购买走到了哪一步

```json
{
  "schema": 2,
  "id": "journey.checkout",
  "volume": "V09",
  "title": "点了 Pro 主按钮，怎样判断购买走到了哪一步",
  "summary": "先看按钮当前提供的动作。重新加载方案、登录和恢复购买都可能出现在购买路径上，点过一次按钮不足以判断交易结果。",
  "aliases": [
    "待批准",
    "购买确认中",
    "无法付款",
    "商品加载"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/Profile/Views/ProfileView.swift#L360-L385",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L361-L390",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L137",
    "CuePhys/Features/Profile/Views/ProOffer.swift#L4-L19",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L191",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L213-L222",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L242-L244",
    "CuePhys/Features/Profile/Views/LoginView.swift#L23-L30",
    "CuePhys/Core/Localization/CueLanguage.swift#L1877",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L555-L566",
    "CuePhys/Core/Localization/CueLanguage.swift#L2136-L2138",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L233-L237",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L361-L381"
  ],
  "claims": [
    {
      "key": "checkout.entry",
      "kind": "实现",
      "conditions": "购买页还没弹出支付流程",
      "value": "从「我的」非会员入口打开购买页。需要恢复终身权益时，主按钮直接走恢复。已有本地账号但权益未查清时先显示检查进度，加载中或所选商品不可购买时可能看到禁用按钮。走到普通按钮分支后，没选中商品会先重新加载，有商品但没有本地账号则先进入登录页。只允许本机训练的游客在这里看到限制说明，不能发起登录。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/ProfileView.swift#L360-L385",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L361-L390",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L137",
        "CuePhys/Features/Profile/Views/ProOffer.swift#L4-L19",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L191",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L213-L222",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L242-L244",
        "CuePhys/Features/Profile/Views/LoginView.swift#L23-L30",
        "CuePhys/Core/Localization/CueLanguage.swift#L1877"
      ]
    },
    {
      "key": "checkout.interpret",
      "kind": "实现",
      "conditions": "分别处理待批准和确认中",
      "value": "待批准时页面提示等批准后刷新权益，确认中则提示购买已经完成、权益还在确认，可稍后刷新或恢复。两种提示都明确无需重复购买。若提示账号已切换，先核对当前账号，再按提示刷新权益或恢复购买。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L555-L566",
        "CuePhys/Core/Localization/CueLanguage.swift#L2136-L2138",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L233-L237"
      ]
    },
    {
      "key": "checkout.edge",
      "kind": "实现",
      "conditions": "取消后没看到失败框",
      "value": "购买处理函数在解锁时关闭页面，取消或交易繁忙则直接返回，失败才使用具体错误或通用失败提示。没有弹窗这一个现象无法区分这些结果。可回「我的」核对是否已经出现会员状态入口。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L555-L566",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L361-L381"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

先看按钮当前提供的动作。重新加载方案、登录和恢复购买都可能出现在购买路径上，点过一次按钮不足以判断交易结果。

## 购买页还没弹出支付流程

从「我的」非会员入口打开购买页。需要恢复终身权益时，主按钮直接走恢复。已有本地账号但权益未查清时先显示检查进度，加载中或所选商品不可购买时可能看到禁用按钮。走到普通按钮分支后，没选中商品会先重新加载，有商品但没有本地账号则先进入登录页。只允许本机训练的游客在这里看到限制说明，不能发起登录。

## 分别处理待批准和确认中

待批准时页面提示等批准后刷新权益，确认中则提示购买已经完成、权益还在确认，可稍后刷新或恢复。两种提示都明确无需重复购买。若提示账号已切换，先核对当前账号，再按提示刷新权益或恢复购买。

## 取消后没看到失败框

购买处理函数在解锁时关闭页面，取消或交易繁忙则直接返回，失败才使用具体错误或通用失败提示。没有弹窗这一个现象无法区分这些结果。可回「我的」核对是否已经出现会员状态入口。
