# 每日清台为什么换了目标球，还会临时转自由模式

```json
{
  "schema": 2,
  "id": "trace.daily",
  "volume": "V05",
  "title": "每日清台为什么换了目标球，还会临时转自由模式",
  "summary": "推荐以合法目标为起点。先确认允许打哪些球、当前偏好是哪种瞄准模式，再比较各球和袋口组合的分数。本次自动选择前的球与袋口组合只在同分时占优。",
  "aliases": [
    "每日清台",
    "推荐进袋",
    "DailyShotRecommendation",
    "攻击分",
    "临时自由"
  ],
  "state": "已核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L3889-L3900",
    "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2331-L2362",
    "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2313-L2330",
    "CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift#L438-L440",
    "CuePhys/Core/Rules/DailyClearanceRulesEngine.swift#L193-L209",
    "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2377-L2406",
    "CuePhys/Core/PositionPlay/DailyShotRecommendation.swift#L20-L38",
    "CuePhys/Core/PositionPlay/DailyShotRecommendation.swift#L5-L17",
    "CuePhys/Core/PositionPlay/DailyShotRecommendation.swift#L108-L118",
    "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2354-L2362",
    "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2432-L2451",
    "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L1156-L1160",
    "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2313-L2318",
    "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L671-L685"
  ],
  "claims": [
    {
      "key": "daily.entry",
      "kind": "实现",
      "value": "普通每日入口启用进攻推荐并接入合法目标回调",
      "conditions": "非编辑、非试打的每日清台",
      "exceptions": [
        "练习锁定组合与自由偏好有提前返回分支"
      ],
      "sources": [
        "CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L3889-L3900",
        "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2331-L2362",
        "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2313-L2330",
        "CuePhys/Features/PositionPlay/ViewModels/DailyClearanceController.swift#L438-L440",
        "CuePhys/Core/Rules/DailyClearanceRulesEngine.swift#L193-L209"
      ]
    },
    {
      "key": "daily.attack",
      "kind": "实现",
      "value": "选袋时按目标缓存进攻路线，桌面或舒适度排序开关变化时清空两组缓存",
      "conditions": "启用进攻推荐且偏好袋口模式",
      "exceptions": [
        "抛错时该球返回空数组，未写入本次结果"
      ],
      "sources": [
        "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2377-L2406",
        "CuePhys/Core/PositionPlay/DailyShotRecommendation.swift#L20-L38"
      ]
    },
    {
      "key": "daily.best",
      "kind": "实现",
      "value": "优先使用进攻分，排除非有限排序值，同分先看本次选择前的组合",
      "conditions": "best 收到候选和偏好",
      "exceptions": [
        "没有可排名结果时可退到最近球并临时自由瞄准"
      ],
      "sources": [
        "CuePhys/Core/PositionPlay/DailyShotRecommendation.swift#L5-L17",
        "CuePhys/Core/PositionPlay/DailyShotRecommendation.swift#L108-L118",
        "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2354-L2362",
        "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2432-L2451",
        "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L1156-L1160",
        "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L2313-L2318",
        "CuePhys/Features/PositionPlay/ViewModels/PositionPlayViewModel.swift#L671-L685"
      ]
    }
  ],
  "related": [
    "guide.V05"
  ],
  "relations": [
    {
      "type": "see_also",
      "to": "guide.V05",
      "evidence": "CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L3889-L3900"
    }
  ]
}
```

推荐以合法目标为起点。先确认允许打哪些球、当前偏好是哪种瞄准模式，再比较各球和袋口组合的分数。本次自动选择前的球与袋口组合只在同分时占优。

## 假设一颗近球输给远球

FreePlayView.swift 第 3875 行把在桌目标键交给每日控制器，取得合法目标集合。比如九球规则处于进行状态时，只返回当前最小球号对应的目标键，找不到球号就返回空集。PositionPlayViewModel.swift 第 2313 行先排除需要显式瞄准或未开启自动推荐的情况，母球可见时才在第 2337 至 2338 行把合法集合与在桌目标取交集。如果练习已锁定合法球及袋口，直接评估该组合。如果偏好自由瞄准，走最近球分支。只有进入推荐分支，远近才需要和进攻路线一起分析。

## 逐个核对球与袋口

PositionPlayViewModel.swift 第 2397 行将其余可见目标当作障碍传入。DailyShotRecommendation.swift 第 26 行调用 pipeAttack，排除缺切角、切角达到上限或中袋区域判定为 outside 的路线。进攻分取 100 减 route.score。rankingScore 只在进攻分缺失时取舒适分。非有限的进攻分会让候选退出排名，即使有舒适分也不会补用。

例如两条合法路线原始分分别为 20、16，换算后为 80、84。即使前者是上一组合，也由后者胜出。若两条都为 84，先保留匹配的原球与原袋，否则按目标键再按袋号升序选择。

## 如何复查临时切换

记下偏好模式、实际模式、推荐前后的球键和袋号。无可排名结果时，程序仍尝试选最近合法球，袋号传入 −1。自动回退开启、偏好进袋且找到目标节点时，才进入临时自由模式。有可用推荐时可恢复进袋。

复现时区分成功求得空路线与抛错。前者能写入缓存，后者不会。再移动一颗障碍球看桌面字典是否变化。单凭一次自由模式提示，无法证明所有直进路线在完整物理模拟下都失败。
