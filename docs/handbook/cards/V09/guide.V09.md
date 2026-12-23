# 已买终身 Pro，为什么还看到购买页

```json
{
  "schema": 2,
  "id": "guide.V09",
  "volume": "V09",
  "title": "已买终身 Pro，为什么还看到购买页",
  "summary": "先确认当前登录的球迹账号，再看页面显示的是已开通、等待确认，还是未找到购买记录。遇到等待确认时，先让系统核对已有交易，避免再次发起付款。",
  "aliases": [
    "会员",
    "會員",
    "球迹",
    "終身會員",
    "Lifetime Pro",
    "Restore Purchases",
    "退款",
    "恢复购买",
    "买过还要再买吗",
    "StoreKitTest",
    "权益面板对照",
    "23 个动作",
    "30 个动作",
    "普通统计锁定",
    "会员动作清单",
    "关闭购买页",
    "多球换局",
    "继续当前局",
    "多球切镜扣次",
    "同项目额度",
    "两种视角共用次数"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Features/Profile/Views/ProOffer.swift#L19-L29",
    "CuePhys/Features/Profile/Views/SubscriptionView.swift#L179-L191",
    "CuePhys/Features/Profile/Views/SubscriptionStatusView.swift#L52-L61",
    "CuePhys/Features/AngleTraining/AngleUsageLimiter.swift#L142-L165",
    "CuePhys/Data/Services/SubscriptionManager.swift#L661-L734",
    "CuePhys/Data/Services/SubscriptionManager.swift#L756-L842",
    "CuePhys/Data/Services/StoreKitService.swift#L172-L176",
    "CuePhys/Data/Services/SubscriptionManager.swift#L128-L133",
    "CuePhys/Data/Services/SubscriptionManager.swift#L846-L868",
    "CuePhys/Data/Services/SubscriptionManager.swift#L623-L633",
    "tasks/PRO-1220.md#L18-L21",
    "tasks/PRO-1220.md#L138-L140",
    "tasks/PRO-1220.md#L143-L146",
    "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L29",
    "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L36",
    "CuePhys/Core/Components/BTPremiumLock.swift#L52",
    "CuePhys/Core/Components/BTPremiumLock.swift#L188",
    "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L30-L32",
    "tasks/test-plans/CuePhys-1.0-rack-20261222.md#L5-L7",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L23"
  ],
  "related": [],
  "relations": [],
  "claims": [
    {
      "key": "offer",
      "kind": "实现",
      "value": "两页共享权益组件",
      "conditions": "会员展示",
      "exceptions": [
        "不决定练习扣次"
      ],
      "sources": [
        "CuePhys/Features/Profile/Views/ProOffer.swift#L19-L29",
        "CuePhys/Features/Profile/Views/SubscriptionView.swift#L179-L191",
        "CuePhys/Features/Profile/Views/SubscriptionStatusView.swift#L52-L61"
      ]
    },
    {
      "key": "quota",
      "kind": "实现",
      "value": "按尝试标识排除重复和跨日补记",
      "conditions": "本地计数",
      "exceptions": [
        "配额服务另走核销"
      ],
      "sources": [
        "CuePhys/Features/AngleTraining/AngleUsageLimiter.swift#L142-L165"
      ]
    },
    {
      "key": "buy",
      "kind": "实现",
      "value": "付款前后复查归属与权益。购买报错后自动复查一次，同账号的有效交易可解锁。",
      "conditions": "登录购买",
      "exceptions": [
        "切号中止结果交付"
      ],
      "sources": [
        "CuePhys/Data/Services/SubscriptionManager.swift#L661-L734"
      ]
    },
    {
      "key": "restore",
      "kind": "实现",
      "value": "手动同步后复核当前权益和归属。只有本机旧提示且在线同步后连续复查及历史均为空时，才解除该提示的购买限制。",
      "conditions": "允许恢复的会话",
      "exceptions": [
        "待确认时不能报成功"
      ],
      "sources": [
        "CuePhys/Data/Services/SubscriptionManager.swift#L756-L842",
        "CuePhys/Data/Services/StoreKitService.swift#L172-L176",
        "CuePhys/Data/Services/SubscriptionManager.swift#L128-L133"
      ]
    },
    {
      "key": "refund",
      "kind": "实现",
      "value": "已验证撤销触发重新核验",
      "conditions": "交易更新",
      "exceptions": [
        "单次空读不等于撤销"
      ],
      "sources": [
        "CuePhys/Data/Services/SubscriptionManager.swift#L846-L868",
        "CuePhys/Data/Services/SubscriptionManager.swift#L623-L633"
      ]
    },
    {
      "key": "test",
      "kind": "原件",
      "value": "独立宿主覆盖交易年龄与模拟撤销",
      "conditions": "测试身份",
      "exceptions": [
        "真实退款待核"
      ],
      "sources": [
        "tasks/PRO-1220.md#L18-L21"
      ]
    },
    {
      "key": "sandbox",
      "kind": "实测",
      "value": "原机普通入口沙盒购买后冷启动识别终身权益。原账号重登后用户确认显示 Pro，再次冷启动核到同归属沙盒权益。",
      "conditions": "12 月 21 日原机开发包，Apple 沙盒",
      "sources": [
        "tasks/PRO-1220.md#L138-L140",
        "tasks/PRO-1220.md#L143-L146"
      ],
      "exceptions": [
        "登录中段无连续追踪。未验有效交易手动恢复、换机和生产交易。"
      ]
    },
    {
      "key": "V09.plus",
      "kind": "实测",
      "value": "模拟身份下两端可见的 9 个计划、8 个工具和 23 个动作顺序一致。",
      "conditions": "1411 两端权益面板，商品固定为空",
      "exceptions": [
        "1411 只覆盖前 23 项，另 7 项和统计取消见 1413。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L29",
        "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L36",
        "CuePhys/Core/Components/BTPremiumLock.swift#L52",
        "CuePhys/Core/Components/BTPremiumLock.swift#L188"
      ]
    },
    {
      "key": "V09.focus",
      "kind": "实测",
      "value": "两端 30 个进阶动作名称和顺序一致。普通身份从统计进入购买页，关闭后仍锁定，返回历史仍只有原来一条直线练习。",
      "conditions": "1413 普通与模拟已开通，两个面板各连续五屏，商品查询为空",
      "exceptions": [
        "仅核对目录和返回。未逐动作验证准入，也未操作商品、付款或取消真实订阅。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L30-L32"
      ]
    },
    {
      "key": "V09.rack",
      "kind": "实测",
      "conditions": "1414 隔离普通身份、同一额度域，固定球形，空商品",
      "value": "多球从 2D 切换到 3D 后，换一局受限，继续当前局仍为第 1 局、已用 1 局。重启后剩余 0 局，再次开始打开购买页，关闭后仍余 0 局。",
      "exceptions": [
        "未验证重启后球位还原、跨账号、跨日或真实交易。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rack-20261222.md#L5-L7"
      ]
    },
    {
      "key": "V09.rates",
      "kind": "实现",
      "value": "13 个练习项目分别记账。同项目两个视图字段指向同一额度实例，切换视角不会产生另一份免费额度。",
      "conditions": "按当前项目枚举和额度路由核对。",
      "exceptions": [
        "扎杆和跳球各自两列同名。没有据此推断两个独立入口、真实账号的跨机用量或每一轮实扣。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L23"
      ]
    }
  ]
}
```

先确认当前登录的球迹账号，再看页面显示的是已开通、等待确认，还是未找到购买记录。遇到等待确认时，先让系统核对已有交易，避免再次发起付款。

## 权益清单与练习次数

购买页和已开通页共用 ProOffer。两边都能读到权益介绍，判断能否开始一次练习还要查练习自身的限制。例如角度练习可以在接收输入前预留名额。使用本地旧计数路径时，同一尝试的结果重复返回只记一次，昨天的结果今天送达也不会消耗今天的次数。排查扣次争议要核对尝试标识、提交日期和实际启用的计数路径。

## 第一次买和买过再回来

购买需要已登录账号。点购买后，会员管理器先重查权益。已经有对应终身商品就直接返回开通结果。若旧购买仍需核实，会停在确认阶段。真正发起购买时，系统带上由账号生成的交易归属标记。即使商店报错，App 也会复查一次当前权益，无需再次付款。期间切换账号会中断本次结果的交付。

换设备后，可用原账号选择恢复购买。恢复会请求商店同步，再查当前权益。若仍需确认终身购买，程序等待一秒，条件仍成立才补读。只有会员有效且没有待恢复的终身权益，才报告恢复成功。只剩本机旧提示时，在线同步成功后连续复查及历史都为空，普通购买按钮才重新可用。恢复不会触发付款。取消、网络错误和未找到权益应分开记录。

## 退款后看什么

一次空查询不足以认定已经退款。收到已验证且带撤销日期的更新时，程序记录撤销的交易编号，清理匹配账号的恢复提示，再查剩余权益。核验时要同时看被撤销的那笔交易和当前可用商品，不能只凭页面还显示 Pro 判断撤销失败。

已有独立测试覆盖不同购买年龄和模拟撤销。12 月 21 日在开发包的普通购买入口完成了一笔 Apple 沙盒终身购买。重登原账号后 Pro 自动显示，冷启动再次确认归属。原机识别新购权益和手动找回旧交易需要分别查证。仍需在同一候选上验证换机、恢复、退款后的更新与练习限制。

## 购买页和已购页的进阶动作是否相同

两个入口的进阶动作清单共 30 项，名称与顺序逐行一致。最后七项依次是 K球不吃库、K球吃库、贴库球处理、K球综合挑战、中级蛇彩、中八全台清台挑战、高级蛇彩。前一批还逐项对过 9 个计划与 8 个工具。核对清单只说明两处介绍一致，实际能否练习还要从相应入口验证。

## 在统计页点了解锁，怎么回到原记录

普通用户点「解锁 Pro」会打开购买页。点关闭，统计页依然显示需要 Pro。切回「历史」，原来的直线练习还在，没有多出一条。这里关闭的是购买页面，没有取消订阅。

## 多球从 2D 切到 3D，还能继续这一局吗

可以。普通用户当天已用掉一局，切视图后仍在原局。切完视图，菜单保持打开，往下滚动能找到「换一局」。用完额度后点它会收到提示，选「继续当前局」就能回到原局，仍是 3D。

这次在同一隔离环境里重启应用，从 3D 入口再看，今天剩余 0 局。尝试开始会打开购买页，关闭后仍为 0 局。这里核对了剩余次数，没有核对重启后原来的球位能否恢复。

## 切换 2D 和 3D 会多一份免费次数吗

同一项目共用一份额度。比如多球走位，今天已用一局，从另一个视角进入仍算同一项目。查看持久化时要先找项目对应的账本。扎杆和跳球各自的两个视图字段填的是同一个页面，不能从字段数推断有两个入口。
