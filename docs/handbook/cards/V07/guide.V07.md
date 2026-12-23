# 从组间倒计时看主应用、扩展与服务的分工

```json
{
  "schema": 2,
  "id": "guide.V07",
  "volume": "V07",
  "title": "从组间倒计时看主应用、扩展与服务的分工",
  "summary": "训练页能看到组间倒计时，锁屏上却没有进度时，先分开检查应用内计时和系统实时活动。两处由不同目标负责，扩展是否装入、系统是否允许显示，都会影响排查顺序。",
  "aliases": [
    "技术栈",
    "技術架構",
    "球迹",
    "Rest Timer",
    "Live Activity",
    "灵动岛怎么不显示",
    "WidgetKit",
    "SceneKit",
    "微信 SDK"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Core/LiveActivity/RestTimerLiveActivityManager.swift#L23-L65",
    "project.yml#L246-L268",
    "CuePhysLiveActivity/CuePhysLiveActivityBundle.swift#L8-L15",
    "CuePhys/Core/Scene/AngleSceneView.swift#L1-L20",
    "project.yml#L339-L341",
    "Packages/CuePhysWeChat/Package.swift#L1-L17",
    "backend/package.json#L1-L22",
    "CuePhys/Data/Models/ModelContainerFactory.swift#L53-L73",
    "project.yml#L13-L34",
    "project.yml#L45-L71",
    "project.yml#L332-L337"
  ],
  "related": [],
  "relations": [],
  "claims": [
    {
      "key": "activity",
      "kind": "实现",
      "value": "系统开关控制活动请求，更新依序写入",
      "conditions": "主应用发起休息",
      "exceptions": [
        "活动编号变化放弃旧更新"
      ],
      "sources": [
        "CuePhys/Core/LiveActivity/RestTimerLiveActivityManager.swift#L23-L65"
      ]
    },
    {
      "key": "extension",
      "kind": "实现",
      "value": "主目标依赖实时活动扩展",
      "conditions": "工程声明",
      "exceptions": [
        "不代表已安装"
      ],
      "sources": [
        "project.yml#L246-L268",
        "CuePhysLiveActivity/CuePhysLiveActivityBundle.swift#L8-L15"
      ]
    },
    {
      "key": "scene",
      "kind": "实现",
      "value": "投影采用场景视图本地坐标",
      "conditions": "球桌交互",
      "exceptions": [
        "外部坐标需转换"
      ],
      "sources": [
        "CuePhys/Core/Scene/AngleSceneView.swift#L1-L20"
      ]
    },
    {
      "key": "sdk",
      "kind": "实现",
      "value": "本地包封装微信二进制及隐私清单",
      "conditions": "主应用依赖",
      "exceptions": [
        "不能证明授权成功"
      ],
      "sources": [
        "project.yml#L339-L341",
        "Packages/CuePhysWeChat/Package.swift#L1-L17"
      ]
    },
    {
      "key": "service",
      "kind": "实现",
      "value": "认证同步服务有独立运行依赖",
      "conditions": "服务清单",
      "exceptions": [
        "本机容器独立迁移"
      ],
      "sources": [
        "backend/package.json#L1-L22",
        "CuePhys/Data/Models/ModelContainerFactory.swift#L53-L73"
      ]
    },
    {
      "key": "build",
      "kind": "实现",
      "value": "归档使用发布配置并有构建脚本",
      "conditions": "工程定义",
      "exceptions": [
        "未核实际产物"
      ],
      "sources": [
        "project.yml#L13-L34",
        "project.yml#L45-L71",
        "project.yml#L332-L337"
      ]
    }
  ]
}
```

训练页能看到组间倒计时，锁屏上却没有进度时，先分开检查应用内计时和系统实时活动。两处由不同目标负责，扩展是否装入、系统是否允许显示，都会影响排查顺序。

## 一次休息怎样显示在系统界面

主应用的 RestTimerLiveActivityManager 先读系统开关。允许活动时，先结束遗留活动，再以动作名建立属性，把倒计时状态和结束时间交给 ActivityKit。请求没有指定远程推送类型。这条显示路径可以从本机请求查起。

修改时长后若紧接着切换语言，更新会排队等待上一次写入。写入前还要核对活动编号，避免旧活动更新覆盖新一轮休息。扩展通过 WidgetKit 注册 RestTimerLiveActivity。修改共享显示内容后，建议连续改时长、切语言、结束再新开一轮，核对锁屏和灵动岛是否仍停留在上一轮。

## 换一个故障，换一条检查路径

- 球桌拖动位置异常时，从 SwiftUI 与 SceneKit 之间的 TableProjector 查起。屏幕点取场景视图的本地坐标，跨视图传入前先核对原点。
- 微信登录组件缺失时，核对主应用依赖的本地 Swift 包、包里的二进制 SDK 和隐私清单。收到登录请求后的认证和训练同步另查 Node 服务，服务依赖 Express 与 Mongoose。
- 旧训练库无法打开时，先看 SwiftData 容器选择的迁移计划。服务能响应请求不能证明本机迁移成功。

## 如何确认改动进了目标包

工程配置指定 iOS 17 和 Swift 5.9，归档走 Release。构建前生成接口配置并检查训练题库，构建后检查模型资源。交接时分别核对工程声明、生成目标、归档中主应用和扩展的实际内容。仅凭工程文件还无法确认签名、安装或系统实际呈现。
