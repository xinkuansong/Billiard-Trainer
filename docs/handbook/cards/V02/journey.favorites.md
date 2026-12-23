# 我的｜收藏空了，怎么回动作库找原课

```json
{
  "schema": 2,
  "id": "journey.favorites",
  "volume": "V02",
  "title": "我的｜收藏空了，怎么回动作库找原课",
  "summary": "收藏页按当前身份的收藏编号查找能显示的动作。先确认使用的是哪个身份，再区分仍在加载、没有匹配和取消收藏失败。",
  "aliases": [
    "收藏",
    "找回动作",
    "爱心"
  ],
  "scope": "WORK",
  "state": "已核",
  "visibility": "internal",
  "sources": [
    "CuePhys/Features/Profile/Views/ProfileView.swift#L75-L83",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L98-L104",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L317-L325",
    "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L17-L41",
    "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L83-L92",
    "CuePhys/Core/Localization/CueLanguage.swift#L1927",
    "CuePhys/App/RootView.swift#L206",
    "CuePhys/App/MainTabView.swift#L72",
    "CuePhys/App/MainTabView.swift#L479",
    "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L14",
    "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L37-L62",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L124-L125",
    "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L73-L80",
    "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L94-L110"
  ],
  "claims": [
    {
      "key": "favorites.entry",
      "kind": "实现",
      "conditions": "从我的打开收藏",
      "value": "个人菜单的收藏入口把当前归属传给收藏页。加载时先出现占位卡，读完后才决定是否显示空态。页面用收藏编号集合过滤加载到的动作清单，所以空态只能说明当前没有可展示的匹配项，单看这里无法断定收藏记录已被删除。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/ProfileView.swift#L75-L83",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L98-L104",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L317-L325",
        "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L17-L41",
        "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L83-L92",
        "CuePhys/Core/Localization/CueLanguage.swift#L1927",
        "CuePhys/App/RootView.swift#L206",
        "CuePhys/App/MainTabView.swift#L72",
        "CuePhys/App/MainTabView.swift#L479",
        "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L14"
      ]
    },
    {
      "key": "favorites.interpret",
      "kind": "实现",
      "conditions": "想重新查找",
      "value": "在空态按下操作按钮会先关闭收藏页，再切到动作库。如果已经有条目，点卡片走动作编号导航，点爱心则是取消收藏。要看动作内容时，避开爱心。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L37-L62",
        "CuePhys/Features/Profile/Views/ProfileView.swift#L124-L125"
      ]
    },
    {
      "key": "favorites.edge",
      "kind": "实现",
      "conditions": "连点爱心或中途换了账号",
      "value": "同一动作还有写入在途时，再点不会发起第二次取消。真正写入前还会复查身份，身份变化走取消分支，其他写入错误才触发失败提示。换账号后没有弹错也不能据此认定原账号取消成功。",
      "exceptions": [],
      "sources": [
        "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L73-L80",
        "CuePhys/Features/Profile/Views/FavoriteDrillsView.swift#L94-L110"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

收藏页按当前身份的收藏编号查找能显示的动作。先确认使用的是哪个身份，再区分仍在加载、没有匹配和取消收藏失败。

## 从我的打开收藏

个人菜单的收藏入口把当前归属传给收藏页。加载时先出现占位卡，读完后才决定是否显示空态。页面用收藏编号集合过滤加载到的动作清单，所以空态只能说明当前没有可展示的匹配项，单看这里无法断定收藏记录已被删除。

## 想重新查找

在空态按下操作按钮会先关闭收藏页，再切到动作库。如果已经有条目，点卡片走动作编号导航，点爱心则是取消收藏。要看动作内容时，避开爱心。

## 连点爱心或中途换了账号

同一动作还有写入在途时，再点不会发起第二次取消。真正写入前还会复查身份，身份变化走取消分支，其他写入错误才触发失败提示。换账号后没有弹错也不能据此认定原账号取消成功。
