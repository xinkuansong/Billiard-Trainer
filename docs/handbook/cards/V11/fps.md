# 球桌帧率与高刷取舍

```json
{
  "schema": 2,
  "id": "fps",
  "volume": "V11",
  "title": "球桌帧率与高刷取舍",
  "summary": "DR-507 暂停首发 120 帧选项，默认 60，可选 30。旧值 120 读作 60，读取不改存档。旧机固定两杆的 119.98 Hz 不能证明长局稳定或整机节电。",
  "aliases": [
    "FPS",
    "帧率",
    "120 Hz",
    "120 帧",
    "120Hz",
    "高刷",
    "DR-507",
    "热态",
    "偏好",
    "整机能耗",
    "连续运行",
    "RenderFrameRate",
    "30 帧",
    "60 帧",
    "120帧",
    "119.98 Hz",
    "109.02 Hz",
    "59.99 Hz",
    "低电量模式",
    "温控",
    "实显",
    "requestedFPS",
    "preferredFramesPerSecond",
    "settings.frameRate",
    "renderFrameRate",
    "整机功耗",
    "iPhone 16 Pro",
    "A16 iPad"
  ],
  "sources": [
    "tasks/IMPLEMENTATION-LOG.md#L39-L42",
    "tasks/performance-control/LAUNCH-60-20261219.md#L3-L8",
    "CuePhys/Data/Services/UserPreferences.swift#L80-L87",
    "CuePhys/Features/Profile/Views/SettingsView.swift#L210-L218",
    "CuePhys/Core/Components/BTTogglePillGroup.swift#L48-L74",
    "CuePhys/Data/Services/UserPreferences.swift#L328",
    "CuePhys/Data/Services/UserPreferences.swift#L213-L220",
    "CuePhysTests/RenderQualityV62Tests.swift#L5836-L5856",
    "CuePhys/Core/Scene/AngleSceneView.swift#L163-L166",
    "CuePhys/Core/Scene/AngleSceneView.swift#L1429-L1453",
    "tasks/performance-control/RENDER-BASELINE-20261218.md#L14-L21",
    "tasks/performance-control/RENDER-BASELINE-20261218.md#L24",
    "tasks/performance-control/RENDER-BASELINE-20261218.md#L14-L14",
    "tasks/performance-control/RENDER-BASELINE-20261218.md#L22-L24",
    "tasks/performance-control/RENDER-BASELINE-20261218.md#L14-L20",
    "tasks/performance-control/LAUNCH-60-20261219.md#L11-L15",
    "tasks/performance-control/LAUNCH-60-20261219.md#L9",
    "tasks/performance-control/LAUNCH-60-20261219.md#L25-L32"
  ],
  "related": [],
  "state": "待核",
  "scope": "WORK",
  "checked_at": "2026-12-21",
  "owner": "V11",
  "visibility": "internal",
  "claims": [
    {
      "key": "launch",
      "kind": "决定",
      "value": "DR-507 保留默认 60 和可选 30，暂时禁用 120。",
      "conditions": "2026-12-19 普通版首发决定",
      "exceptions": [
        "旧诊断包的 120 实验不能代表首发可选档。"
      ],
      "sources": [
        "tasks/IMPLEMENTATION-LOG.md#L39-L42",
        "tasks/performance-control/LAUNCH-60-20261219.md#L3-L8"
      ]
    },
    {
      "key": "options",
      "kind": "实现",
      "value": "设置列出全部三档，120 灰显且按钮禁用。",
      "conditions": "通用设置帧率分组按 isSelectable 生成禁用集合",
      "exceptions": [
        "保留枚举和按钮不表示可以选中。"
      ],
      "sources": [
        "CuePhys/Data/Services/UserPreferences.swift#L80-L87",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L210-L218",
        "CuePhys/Core/Components/BTTogglePillGroup.swift#L48-L74"
      ]
    },
    {
      "key": "read",
      "kind": "实现",
      "value": "旧值 120 保留，读取有效值为 60。缺省或未知值也按 60 初始化。",
      "conditions": "UserPreferences 从 renderFrameRate 整数初始化后读取",
      "exceptions": [
        "有效值同为 60，不能反推存档原值。"
      ],
      "sources": [
        "CuePhys/Data/Services/UserPreferences.swift#L328",
        "CuePhys/Data/Services/UserPreferences.swift#L80-L87",
        "CuePhys/Data/Services/UserPreferences.swift#L213-L220",
        "CuePhysTests/RenderQualityV62Tests.swift#L5836-L5856"
      ]
    },
    {
      "key": "write",
      "kind": "实现",
      "value": "给 renderFrameRate 赋 30 或 60 会更新内存和 UserDefaults，赋 120 直接返回。",
      "conditions": "通过偏好属性赋值，设置按钮会将选项写入绑定",
      "exceptions": [
        "没有新旧值比较，也不检查是否来自手势。即使有效值已为 60，显式赋 60 也会写回。"
      ],
      "sources": [
        "CuePhys/Data/Services/UserPreferences.swift#L213-L220",
        "CuePhys/Data/Services/UserPreferences.swift#L80-L87",
        "CuePhys/Features/Profile/Views/SettingsView.swift#L210-L218",
        "CuePhys/Core/Components/BTTogglePillGroup.swift#L48-L74"
      ]
    },
    {
      "key": "request",
      "kind": "实现",
      "value": "活动时取有效档位、屏幕上限和策略上限的最小值，最低 1。低电量或 serious 上限 60，critical 优先限 30。",
      "conditions": "AngleSceneView.requestedFPS，非活动时以 30 代替有效档位",
      "exceptions": [
        "直接传 120 仍按 60。低电量本身不会把 60 强制降到 30，也不会把 30 提高到 60。"
      ],
      "sources": [
        "CuePhys/Core/Scene/AngleSceneView.swift#L163-L166",
        "CuePhys/Data/Services/UserPreferences.swift#L80-L87"
      ]
    },
    {
      "key": "schedule",
      "kind": "实现",
      "value": "serious 或 critical 刷新时间戳，距最近记录不足 30 秒时再限至多 60。结果用于 SCNView 和显示链接。",
      "conditions": "共享球桌更新请求时读取屏幕、偏好、热状态和低电量模式",
      "exceptions": [
        "按需静止时显示链接可暂停，非活动请求 30 不保证持续绘制。"
      ],
      "sources": [
        "CuePhys/Core/Scene/AngleSceneView.swift#L1429-L1453"
      ]
    },
    {
      "key": "short",
      "kind": "实测",
      "value": "iPhone 16 Pro 满桌固定两杆，120 档原版 118.01 Hz，候选 119.98 Hz。",
      "conditions": "2026-12-18 每日清台同一诊断包，按普通杆内主表面相邻正呈现时间统计，不跨杆",
      "exceptions": [
        "固定两杆输入、预测与停位一致，不能外推十分钟持续表现。"
      ],
      "sources": [
        "tasks/performance-control/RENDER-BASELINE-20261218.md#L14-L21",
        "tasks/performance-control/RENDER-BASELINE-20261218.md#L24"
      ]
    },
    {
      "key": "long",
      "kind": "实测",
      "value": "iPhone 16 Pro 前 21 杆均请求 120，原版 106.80 Hz，候选 109.02 Hz。两版第 22 杆后读到 serious 停测。",
      "conditions": "2026-12-18 每日清台同一诊断包连续操作，普通杆内主表面实显",
      "exceptions": [
        "原版末杆已请求 60，不计入前 21 杆。长局盘面不同，不能归因单项收益。"
      ],
      "sources": [
        "tasks/performance-control/RENDER-BASELINE-20261218.md#L14-L14",
        "tasks/performance-control/RENDER-BASELINE-20261218.md#L22-L24"
      ]
    },
    {
      "key": "sixty",
      "kind": "实测",
      "value": "60 档十分钟，A16 iPad 原版和候选分别为 50.45、59.99 Hz，iPhone 16 Pro 两版均为 59.99 Hz。",
      "conditions": "2026-12-18 每日清台诊断包，普通杆内主表面实显，不跨杆",
      "exceptions": [
        "数据不涵盖全部交互，也不能证明独立俯视图层的首显。"
      ],
      "sources": [
        "tasks/performance-control/RENDER-BASELINE-20261218.md#L14-L20",
        "tasks/performance-control/RENDER-BASELINE-20261218.md#L24"
      ]
    },
    {
      "key": "sim",
      "kind": "原件",
      "value": "定向测试记录为 9 项通过、0 失败、0 跳过，含偏好、切档、禁用、重启、静止唤醒和播放。",
      "conditions": "2026-12-19 iPhone 17 Pro 模拟器，iOS 26.2",
      "exceptions": [
        "未验证该版真机表现、其他语言实图或全页回归。"
      ],
      "sources": [
        "tasks/performance-control/LAUNCH-60-20261219.md#L11-L15"
      ]
    },
    {
      "key": "energy",
      "kind": "待核",
      "value": "首发调整的整机节电量仍待实测。",
      "conditions": "取消重复暂停写入、跳过无接收者的节奏配置和采样",
      "exceptions": [
        "主画面请求数无法换算耗电量，旧诊断包实显也不能证明整机节电。"
      ],
      "sources": [
        "tasks/performance-control/LAUNCH-60-20261219.md#L9",
        "tasks/performance-control/LAUNCH-60-20261219.md#L25-L32",
        "tasks/performance-control/RENDER-BASELINE-20261218.md#L24"
      ]
    }
  ],
  "relations": []
}
```

## 看得到 120，为什么选不了

首发决定 DR-507 保留了 120 的位置。RenderFrameRate.isSelectable 决定按钮能否点选，effective 决定实际读取哪一档。SettingsView 将 120 交给胶囊按钮组灰显并禁用。

升级前保存了 120，打开设置会看到 60，存档仍是 120。在设置里主动点选 30 或 60 才写回。代码直接给偏好属性赋 60 也会写入，即使界面已经显示 60。反过来，先选 30 再尝试赋 120，结果仍是 30。

## 低电量会降到 30 吗

在支持 120 的屏幕上，活动中选 60、仅开启低电量模式，请求仍为 60。热状态达到 critical 才会把该请求压到 30。serious 和低电量模式都只限到 60。另一个容易混淆的情况是球桌不活动时请求按 30 计算，静止按需模式还会暂停显示链接。

## 119.98 Hz 能说明什么

12 月 18 日的每日清台对照采用同一诊断包，统计每杆内主表面的实际呈现，不跨杆。下表按原版和候选分别列出，单位为 Hz。

|设备与采样窗口|原版|候选|
|---|---:|---:|
|iPhone 16 Pro，120 档满桌固定两杆|118.01|119.98|
|iPhone 16 Pro，连续前 21 杆请求 120|106.80|109.02|
|iPhone 16 Pro，60 档十分钟|59.99|59.99|
|A16 iPad，60 档十分钟|50.45|59.99|

固定两杆的输入、预测和停位一致。长局盘面不同，两版都在第 22 杆后读到 serious 并停测，原版末杆已请求 60。短时接近 120 的结果不能证明十分钟持续高刷。两台设备的候选在 60 档都测到 59.99，也只覆盖普通杆内的主画面。

## 如何重新评估

12 月 19 日的首发调整记录中，iPhone 17 Pro 模拟器 9 项定向测试通过。真机温升和整机节电量仍需另测。重新评估高刷时，先核用户可选和实际请求两处条件，再逐端固定球形、画质与输入，对照 30、60 及实验档。原版与候选分别记录实显、温升、GPU 和整机用电，注明设备、样本、是否充电与停测条件。保持逐笔求解、末笔采用和画质一致。
