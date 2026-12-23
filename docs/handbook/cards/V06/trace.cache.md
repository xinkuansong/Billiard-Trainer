# 退出球桌三十秒后，为什么还留着一张桌

```json
{
  "schema": 2,
  "id": "trace.cache",
  "volume": "V06",
  "title": "退出球桌三十秒后，为什么还留着一张桌",
  "summary": "排查球桌残留时，把活动场景数、空闲球桌数和缓存代次放在同一时间线上。共享缓存允许前台保留一张已分离的桌，单看内存没有立刻回落，无法判定页面仍在渲染。",
  "aliases": [
    "TableResourceCache",
    "球桌复用",
    "内存警告",
    "tableHit",
    "warmIdle"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Core/Scene/AngleTrainingScene.swift#L565-L576",
    "CuePhys/Core/Scene/AngleTrainingScene.swift#L664-L676",
    "CuePhys/Core/Scene/TableModelLoader.swift#L704-L727",
    "CuePhys/Core/Scene/TableModelLoader.swift#L681-L689",
    "CuePhys/Core/Scene/TableModelLoader.swift#L805-L820",
    "CuePhys/App/CuePhysApp.swift#L444-L458",
    "CuePhys/App/CuePhysApp.swift#L473-L502",
    "CuePhys/Core/Scene/TableModelLoader.swift#L513-L526",
    "CuePhys/Core/Scene/TableModelLoader.swift#L694-L703",
    "CuePhys/Core/Scene/TableModelLoader.swift#L728-L749",
    "CuePhys/Core/Scene/TableModelLoader.swift#L796-L849",
    "CuePhys/Core/Scene/TableModelLoader.swift#L896-L904",
    "CuePhys/Core/Scene/TableModelLoader.swift#L667-L677",
    "CuePhys/Core/Scene/TableModelLoader.swift#L710-L727",
    "CuePhys/Core/Scene/TableModelLoader.swift#L566-L650",
    "CuePhys/Core/Scene/TableModelLoader.swift#L460-L507",
    "CuePhys/Core/Scene/AngleTrainingScene.swift#L2273-L2292",
    "CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L61-L72",
    "tasks/pad-entry/ENTRY-NEXT.md#L63-L73",
    "tasks/pad-entry/entry-next.csv#L57-L60",
    "CuePhys/Features/ThreeBallPractice/ThreeBallBank.swift#L50-L98",
    "CuePhys/Features/ThreeBallPractice/ThreeBallBank.swift#L111-L166",
    "CuePhys/Features/ThreeBallPractice/ThreeBallBank.swift#L188-L227",
    "CuePhys/Features/ThreeBallPractice/ThreeBallPracticeView.swift#L29-L41",
    "CuePhys/App/CuePhysApp.swift#L186-L207",
    "tasks/pad-entry/THREE-BALL.md#L3-L9",
    "tasks/pad-entry/three-entry.csv#L1-L35",
    "tasks/pad-entry/three-entry-ipad.csv#L1-L27",
    "tasks/pad-entry/OTHER-PAGES.md#L3-L9",
    "tasks/pad-entry/other-pages.csv#L1-L161",
    "tasks/pad-entry/MEMORY-CYCLE.md#L3-L11",
    "tasks/pad-entry/memory-long.csv#L506-L519",
    "tasks/pad-entry/RENDERER.md#L88-L94",
    "tasks/pad-entry/renderer.csv#L126-L129",
    "CuePhys/App/RootView.swift#L152-L164",
    "CuePhys/Features/Profile/Views/IntroPresentation.swift#L50-L55",
    "CuePhys/Features/Profile/Views/BrandPresentation.swift#L97-L111",
    "CuePhys/Resources/BrandFilms/strike.mp4",
    "docs/05-信息架构与交互设计.md#L876",
    "CuePhys/App/RootView.swift#L120-L137",
    "CuePhys/App/RootView.swift#L815-L823",
    "CuePhys/Core/Scene/TableModelLoader.swift#L915-L920",
    "CuePhys/Core/Scene/TableModelLoader.swift#L533-L548",
    "CuePhys/Core/Scene/AngleSceneView.swift#L168-L191",
    "CuePhys/Core/Scene/AngleTrainingScene.swift#L2696-L2717",
    "CuePhys/Core/Scene/TableModelLoader.swift#L753-L772",
    "CuePhys/Core/Scene/AngleTrainingScene.swift#L534-L563",
    "CuePhys/Core/Scene/AngleTrainingScene.swift#L596-L620",
    "CuePhys/Core/Scene/TableFigureRenderer.swift#L132-L159",
    "CuePhys/App/MainTabView.swift#L95",
    "CuePhys/App/MainTabView.swift#L133",
    "CuePhys/Core/Scene/TableModelLoader.swift#L531-L562",
    "CuePhys/Core/Scene/TableModelLoader.swift#L783-L793",
    "CuePhys/Core/Scene/TableModelLoader.swift#L796-L806",
    "CuePhys/Core/Components/BTAimCloseupHUD.swift#L302-L307",
    "CuePhys/Core/Scene/AngleTrainingScene.swift#L1569-L1591"
  ],
  "claims": [
    {
      "key": "cache.opening",
      "kind": "实现",
      "value": "启动开球影片播放三秒，与入口准备及预热并行。正常进入同时要求影片结束和目标入口就绪，不等球桌渲染器",
      "conditions": "冷启动且正常播放开球片",
      "exceptions": [
        "挂载后 3.35 秒超时只解除影片等待",
        "减少动态效果时使用静态欢迎页和原来的 2 秒或 2.25 秒下限",
        "三秒取自现行片源，仅核启动计时。换片前的播放验收不能沿用。"
      ],
      "sources": [
        "CuePhys/App/RootView.swift#L120-L137",
        "CuePhys/App/RootView.swift#L152-L164",
        "CuePhys/App/RootView.swift#L815-L823",
        "CuePhys/Features/Profile/Views/IntroPresentation.swift#L50-L55",
        "CuePhys/Features/Profile/Views/BrandPresentation.swift#L97-L111",
        "CuePhys/Resources/BrandFilms/strike.mp4",
        "docs/05-信息架构与交互设计.md#L876"
      ]
    },
    {
      "key": "cache.three",
      "kind": "实现",
      "value": "三球在设置页异步准备筛选索引，抽题时才解压选中分片，进入后台或收到内存警告后清除三球索引并更新代次",
      "conditions": "正常打开三球设置且允许预热，开始时仍校验加载结果",
      "exceptions": [
        "低电量、热状态达到 serious 或恢复异常时跳过主动预热",
        "已持有题库的操作可继续，三球清理不单独重置共享训练网格"
      ],
      "sources": [
        "CuePhys/Features/ThreeBallPractice/ThreeBallBank.swift#L50-L98",
        "CuePhys/Features/ThreeBallPractice/ThreeBallBank.swift#L111-L166",
        "CuePhys/Features/ThreeBallPractice/ThreeBallBank.swift#L188-L227",
        "CuePhys/Features/ThreeBallPractice/ThreeBallPracticeView.swift#L29-L41",
        "CuePhys/App/CuePhysApp.swift#L186-L207",
        "tasks/pad-entry/THREE-BALL.md#L3-L9",
        "tasks/pad-entry/three-entry.csv#L1-L35",
        "tasks/pad-entry/three-entry-ipad.csv#L1-L27"
      ]
    },
    {
      "key": "cache.lease",
      "kind": "实现",
      "value": "场景析构异步归还球桌，只有前台同代次才放入空闲槽",
      "conditions": "持有 resourceGeneration",
      "exceptions": [
        "非主线程或不满足渲染条件时不会在该处取桌"
      ],
      "sources": [
        "CuePhys/Core/Scene/AngleTrainingScene.swift#L565-L576",
        "CuePhys/Core/Scene/AngleTrainingScene.swift#L664-L676",
        "CuePhys/Core/Scene/TableModelLoader.swift#L704-L727",
        "CuePhys/Core/Scene/TableModelLoader.swift#L681-L689",
        "CuePhys/Core/Scene/TableModelLoader.swift#L805-L820",
        "CuePhys/App/CuePhysApp.swift#L444-L458",
        "CuePhys/App/CuePhysApp.swift#L473-L502"
      ]
    },
    {
      "key": "cache.expiry",
      "kind": "实现",
      "value": "共享实例前台空闲三十秒后可清派生图并保留桌",
      "conditions": "无活动场景且代次未变",
      "exceptions": [
        "重新获取时同代次的 didAcquire 会取消待执行的过期任务"
      ],
      "sources": [
        "CuePhys/Core/Scene/TableModelLoader.swift#L513-L526",
        "CuePhys/Core/Scene/TableModelLoader.swift#L694-L703",
        "CuePhys/Core/Scene/TableModelLoader.swift#L728-L749",
        "CuePhys/Core/Scene/TableModelLoader.swift#L681-L689",
        "CuePhys/Core/Scene/TableModelLoader.swift#L704-L727"
      ]
    },
    {
      "key": "cache.purge",
      "kind": "实现",
      "value": "后台或内存警告使旧代次失效并清空空闲槽",
      "conditions": "缓存收到相应通知",
      "exceptions": [
        "仅失活先停止预热，未在该回调执行完整清理"
      ],
      "sources": [
        "CuePhys/Core/Scene/TableModelLoader.swift#L796-L849",
        "CuePhys/Core/Scene/TableModelLoader.swift#L896-L904",
        "CuePhys/Core/Scene/TableModelLoader.swift#L667-L677",
        "CuePhys/Core/Scene/TableModelLoader.swift#L710-L727"
      ]
    },
    {
      "key": "cache.entry",
      "kind": "实现",
      "value": "首次进桌前或手机退出指定页面后可暂存一份未开局的场景，符合条件的页面取走后在配置时登记活动场景",
      "conditions": "前台冷预热且无活动桌和空闲桌，或手机每日清台、分离角与走位释放最后一个场景并交回同代次的桌。认领时核对资源和外观偏好",
      "exceptions": [
        "预建尚未完成或资源不匹配时走常规配置，不等待预建完成",
        "手机冷预建在前台、热状态正常且未开启低电量模式时可借用一个短时渲染视图，五秒未认领就撤下渲染器。失活取消预建并清空待取场景与渲染器",
        "瞄准特写在活跃且启用时单独请求。台呢采样与预建共享串行队列，反射是否异步另有条件。"
      ],
      "sources": [
        "CuePhys/Core/Scene/TableModelLoader.swift#L566-L650",
        "CuePhys/Core/Scene/TableModelLoader.swift#L460-L507",
        "CuePhys/Core/Scene/AngleTrainingScene.swift#L2273-L2292",
        "CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L61-L72",
        "tasks/pad-entry/ENTRY-NEXT.md#L63-L73",
        "tasks/pad-entry/entry-next.csv#L57-L60",
        "tasks/pad-entry/OTHER-PAGES.md#L3-L9",
        "tasks/pad-entry/other-pages.csv#L1-L161",
        "tasks/pad-entry/MEMORY-CYCLE.md#L3-L11",
        "tasks/pad-entry/memory-long.csv#L506-L519",
        "tasks/pad-entry/RENDERER.md#L88-L94",
        "tasks/pad-entry/renderer.csv#L126-L129",
        "CuePhys/App/RootView.swift#L120-L137",
        "CuePhys/App/RootView.swift#L815-L823",
        "CuePhys/Core/Scene/TableModelLoader.swift#L915-L920",
        "CuePhys/Core/Scene/TableModelLoader.swift#L533-L548",
        "CuePhys/Core/Scene/AngleSceneView.swift#L168-L191",
        "CuePhys/Core/Scene/AngleTrainingScene.swift#L2696-L2717",
        "CuePhys/Core/Scene/TableModelLoader.swift#L710-L727",
        "CuePhys/Core/Scene/AngleTrainingScene.swift#L565-L576",
        "CuePhys/Core/Scene/TableModelLoader.swift#L753-L772",
        "CuePhys/Core/Scene/AngleTrainingScene.swift#L534-L563",
        "CuePhys/Core/Scene/AngleTrainingScene.swift#L596-L620",
        "CuePhys/Core/Scene/TableFigureRenderer.swift#L132-L159",
        "CuePhys/App/MainTabView.swift#L95",
        "CuePhys/App/MainTabView.swift#L133",
        "CuePhys/Core/Scene/TableModelLoader.swift#L531-L562",
        "CuePhys/Core/Scene/TableModelLoader.swift#L783-L793",
        "CuePhys/Core/Scene/TableModelLoader.swift#L796-L806",
        "CuePhys/Core/Components/BTAimCloseupHUD.swift#L302-L307",
        "CuePhys/Core/Scene/AngleTrainingScene.swift#L1569-L1591"
      ]
    }
  ],
  "related": [
    "guide.V06"
  ],
  "relations": [
    {
      "type": "see_also",
      "to": "guide.V06",
      "evidence": "CuePhys/Core/Scene/AngleTrainingScene.swift#L565-L576"
    }
  ]
}
```

排查球桌残留时，把活动场景数、空闲球桌数和缓存代次放在同一时间线上。共享缓存允许前台保留一张已分离的桌，单看内存没有立刻回落，无法判定页面仍在渲染。

## 第一次进桌之前

主标签页挂载时会请求预热。满足冷启动和缓存条件后，后台队列可以组装一份未开局的场景。此时没有页面持有它，也没有持续渲染。活动计数和空闲桌计数都为零时，仍可能有这一份资源。进入适用页面时，主线程核对模型、房间、灯光、桌布、库边与球杆等偏好。匹配的场景只交给一个页面，在配置阶段登记活动场景。没赶上或不匹配就按常规路径建桌。

瞄准特写在页面活跃且特写启用时另行请求台呢。同一缓存键的请求会共用任务，实际采样和场景预建使用同一条串行队列。交互场景开启异步反射且从主线程发起请求时，回调会核对代次和输入，其他路径可以同步处理。场景可用时，反射或特写仍可能在准备。

### 手机上如何核对首次绘制

启动开球片长 3 秒。正常退场等影片结束及入口就绪，挂载 3.35 秒后不再等影片。开启减少动态效果时展示静态海报，满足预绘条件的手机首页使用 2.25 秒下限，其余使用 2 秒。计时器不等待渲染器回调，进入时仍需完成入口准备。下方预绘实验使用的是当时的启动时长。

手机在启动预建时符合渲染、温度和电量条件，就在后台解析进桌相关的 SwiftUI 类型，不创建对局。启动和归还桌预建都可以在场景交出前装好袋口并读取辅助线用的台呢网格。网格只留在当前场景，预读失败仍可在画线时按原路径读取。渲染器过期与整份场景清理的影响不同，参见[手机进场复测](../../../../tasks/pad-entry/ENTRY-NEXT.md)。

冷预建完成后，只要此时手机仍满足渲染、温度和电量条件并能找到活动窗口和相机，就先安装后续页面会用到的袋口网格，再用同一个 SceneKit 视图请求一次绘制。这个裁切区域不显示在屏幕上，不接手触控、镜头控制或业务帧回调。绘制结束、页面认领或超过 0.8 秒都会撤下临时挂载。相同场景的正式视图才可以取走该渲染器，正式业务帧仍由页面配置完成后的渲染回调判定。五秒后未认领会清掉渲染器，原场景按原缓存策略保留。该时限和归还桌的三十秒空闲处理各自独立。

复核时同时检查旧视图弱引用、渲染器是否挂在窗口上、活动场景数和内存变化。单看场景数为零无法判定这段预绘是否已结束。本轮 iPhone 独立包空闲测试中，第 6 秒临时视图已释放，另一次模拟内存警告后点击进入则需重新建桌。长时占用、真实内存压力与其他机型仍待验证。两页测量过程和限制见[渲染器对照](../../../../tasks/pad-entry/RENDERER.md)。

[17 个入口的手机计时](../../../../tasks/pad-entry/OTHER-PAGES.md)中，7 次启动后第一张桌进入前均有待取场景与预绘渲染器，配置中位数仍为 497 ms。后续其他页面在进程内首次打开的 81 次有效样本为 302 ms。两组页面和顺序不同。判断预绘收益还要确认目标页面有没有领取场景和视图，并把题目准备、场景配置、首帧及控件就绪分开计时。

[三球走位的手机对照](../../../../tasks/pad-entry/THREE-BALL.md)把抽题与球桌配置分开记录。设置页提前准备索引，开始后只需解压抽中的分片。索引覆盖 111025 题，常驻内容不包含整批题目。后台或内存警告使三球索引失效。模拟警告还会触发球桌资源清理，恢复时仅场景配置就约需 2.46 秒。判断回收和重建成本要一起查索引覆盖数、球桌缓存代次和场景配置耗时。

## 从一次返回再进入看所有权

AngleTrainingScene 在配置时取得场景代次。主线程的移动渲染场景可按 reusableTableKey 取桌，调试构建还会排除布光原型。退出时先等场景真正析构，再向主队列派发归还。若马上进入下一页，归还可能尚未发生。

手机上，每日清台和分离角与走位归还最后一张桌时，若仍在前台、代次一致、使用移动渲染且没有其他预建，缓存会从空闲槽移出已分离的桌，交给后台队列组装下一份场景。旧球局和相机不会随桌转移。此时 idleTables 为零也可能有可用的预建，下一页从 takeEntry 取得它时不会产生 tableHit。若过早重进，页面沿用普通建桌路径。

TableResourceCache.takeTable 遇到键不匹配会报告 tableMiss，旧桌仍可留在槽内。匹配时先记 tableHit，再通过 defer 移走空闲引用。因此命中事件里的 idleTables 仍可能是 1。不要把该瞬间的字段当作函数返回后的状态。

## 三十秒后查哪一种清理

归还时只有应用处于活跃状态且活动场景数为零才安排三十秒后的过期任务，执行时还会复查这两个条件及代次。仅失去活跃状态会取消预热并清空待取场景与临时渲染器，尚未执行完整清理。共享实例保留热点资源，执行时清图解、缩略图、精讲图等缓存，裁减房间反射探针并记 warmIdle。切后台或收到内存警告会走 purge，更新代次、清空空闲桌、请求取消预热并等待队列排空，再清模型等缓存。迟到的旧代次归还无法重新填入这张桌。

## 区分复用与泄漏

[六页 2D 与 3D 进退复测](../../../../tasks/pad-entry/MEMORY-CYCLE.md)在 iPhone 16 Pro 独立包中连续运行约十分钟。120 次返回均未留下被跟踪的业务场景或渲染视图。每日清台与分离角与走位返回时有一份待取预建场景，另四页有一张空闲桌。第 1、5、10 轮在工具列表静置约 35 秒后，进程占用约 998、998、1000 MB。短时反复进退未见持续增长，仍待验证较小内存设备与长时间击球回放。

调试构建须带 -dailyLayout.probe 参数才会记录这些事件。同一种事件的字段与该事件上次记录相同时会跳过写入，不能直接按日志行数统计复用次数。建议分开留取立即重入、前台空闲过期后重入、进入后台再回来的事件序列。按代次串起 activeScenes、idleTables 和 table 标识。若活动数长期未降，再查场景持有者和渲染回调。若只有空闲桌存在，先按缓存策略解释，内存实际占用和帧提交仍需独立测量。
