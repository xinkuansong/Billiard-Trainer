# 从选课到查记录，训练中断后怎么办

```json
{
  "schema": 2,
  "id": "guide.V02",
  "volume": "V02",
  "title": "从选课到查记录，训练中断后怎么办",
  "summary": "想按计划练一组球，从「训练」开始。想找某个动作，直接翻「动作库」。要看球理或做专项题，选「练习」。练完到「记录」按日查找，个人主页在「我的」。",
  "aliases": [
    "五个Tab",
    "訓練",
    "動作庫",
    "練習",
    "記錄",
    "我的",
    "Training",
    "Practice",
    "History",
    "angle",
    "怎么恢复训练",
    "异常退出",
    "保存后没跳转",
    "最小化",
    "整课计时",
    "跨午夜",
    "暂停计时",
    "墙钟回拨",
    "计时提前结束",
    "收藏回流",
    "贴库球处理",
    "恢复后组数",
    "114 个组位",
    "四球同袋走位次数",
    "休息通知拒绝",
    "组间休息返回",
    "恢复计时后读数"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/App/MainTabView.swift#L13-L77",
    "CuePhys/App/AppRouter.swift#L15-L32",
    "CuePhys/Core/Localization/CueLanguage.swift#L5849-L5853",
    "CuePhys/App/AppRouter.swift#L58-L58",
    "CuePhys/App/MainTabView.swift#L187-L205",
    "CuePhys/App/MainTabView.swift#L227-L241",
    "CuePhys/App/MainTabView.swift#L292-L299",
    "CuePhys/App/MainTabView.swift#L475-L481",
    "CuePhys/App/AppRouter.swift#L122-L131",
    "CuePhys/App/MainTabView.swift#L87-L103",
    "CuePhys/App/MainTabView.swift#L79-L86",
    "CuePhys/App/AppRouter.swift#L133-L147",
    "CuePhys/App/AppRouter.swift#L155-L174",
    "CuePhys/Features/History/Views/HistoryCalendarView.swift#L375-L395",
    "CuePhys/Data/Services/DailyClearanceStore.swift#L106-L138",
    "CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift#L489-L492",
    "CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift#L780-L808",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L34",
    "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L17-L19",
    "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L18-L19",
    "CuePhys/Features/Training/Views/ActiveTrainingView.swift#L529-L535",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L13",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L39",
    "CuePhysTests/ActiveTrainingViewModelTests.swift#L1844-L1866",
    "CuePhysTests/V54ScheduleDomainTests.swift#L1370-L1397",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L45",
    "CuePhysUITests/V54ScheduleUITests.swift#L1605-L1680"
  ],
  "claims": [
    {
      "key": "V02.tabs",
      "kind": "实现",
      "value": "五栏依次为训练、动作库、练习、记录、我的",
      "conditions": "简体主界面",
      "exceptions": [
        "内部 angle 对应练习"
      ],
      "sources": [
        "CuePhys/App/MainTabView.swift#L13-L77",
        "CuePhys/App/AppRouter.swift#L15-L32",
        "CuePhys/Core/Localization/CueLanguage.swift#L5849-L5853",
        "CuePhys/App/AppRouter.swift#L58-L58",
        "CuePhys/App/MainTabView.swift#L187-L205",
        "CuePhys/App/MainTabView.swift#L227-L241",
        "CuePhys/App/MainTabView.swift#L292-L299",
        "CuePhys/App/MainTabView.swift#L475-L481"
      ]
    },
    {
      "key": "V02.start",
      "kind": "实现",
      "value": "先检查内容权限再创建训练",
      "conditions": "通过路由启动",
      "exceptions": [
        "检查失败提示错误"
      ],
      "sources": [
        "CuePhys/App/AppRouter.swift#L122-L131",
        "CuePhys/App/MainTabView.swift#L87-L103"
      ]
    },
    {
      "key": "V02.resume",
      "kind": "实现",
      "value": "可从浮条恢复同一训练对象",
      "conditions": "已最小化且归属有效",
      "exceptions": [
        "归属变化时拒绝恢复"
      ],
      "sources": [
        "CuePhys/App/MainTabView.swift#L79-L86",
        "CuePhys/App/AppRouter.swift#L133-L147"
      ]
    },
    {
      "key": "V02.save",
      "kind": "实现",
      "value": "保存成功且归属有效时可自动转到记录",
      "conditions": "关闭时要求查看历史",
      "exceptions": [
        "单纯关闭不会触发"
      ],
      "sources": [
        "CuePhys/App/AppRouter.swift#L155-L174",
        "CuePhys/Features/History/Views/HistoryCalendarView.swift#L375-L395"
      ]
    },
    {
      "key": "V02.draft",
      "kind": "实现",
      "value": "每日草稿只恢复当天局面",
      "conditions": "草稿可解码",
      "exceptions": [
        "清草稿不清单独登记的使用日"
      ],
      "sources": [
        "CuePhys/Data/Services/DailyClearanceStore.swift#L106-L138"
      ]
    },
    {
      "key": "V02.timer",
      "kind": "实现",
      "value": "整课用连续时钟，暂停时保留不足一秒的部分。恢复后合计再显示整秒。",
      "conditions": "同一训练对象仍在内存中",
      "exceptions": [
        "休息提醒另用截止日期。",
        "进程退出后的续计未由这项验证覆盖。"
      ],
      "sources": [
        "CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift#L489-L492",
        "CuePhys/Features/Training/ViewModels/ActiveTrainingViewModel.swift#L780-L808",
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L34"
      ]
    },
    {
      "key": "V02.plus",
      "kind": "实测",
      "value": "普通与模拟 Pro 各五课，加上贴库球处理模拟 Pro，11 条计时训练提前结束后各见一条同名历史。",
      "conditions": "1412 隔离身份与空商品",
      "exceptions": [
        "未覆盖完整剂量、滚动位置或数据库写入次数。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L17-L19"
      ]
    },
    {
      "key": "V02.focus",
      "kind": "实测",
      "value": "11 条路径中恢复、总结和详情的 114 个组位目标数均符合课件。历史的 68 个多球形标识顺序相符。四球同袋走位按 32 次计。",
      "conditions": "1412 双身份五课和贴库球处理模拟 Pro，均提前结束",
      "exceptions": [
        "按两种身份分别计，未验证滚动位置、整课完成或持久化次数。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L18-L19",
        "CuePhys/Features/Training/Views/ActiveTrainingView.swift#L529-L535"
      ]
    },
    {
      "key": "V02.rates",
      "kind": "实测",
      "value": "拒绝通知后仍能最小化组间休息。切到后台再回来，展开时还能看到加时和完成。",
      "conditions": "1411 模拟 Pro。面板前后为 0:55 和 0:49。",
      "exceptions": [
        "没有证明锁屏活动、推送或声音。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L13"
      ]
    },
    {
      "key": "V02.rated",
      "kind": "实测",
      "value": "今日三项重排后删除中间的半台直线球，重新读取仍为初级蛇彩、定杆停点。注入时钟计 59.75 秒，暂停 185 秒，再计 60.5 秒。结束显示 120 秒，另读仅一条 2 分钟记录。",
      "conditions": "1417 两个独立单元测试。",
      "exceptions": [
        "没有模拟拖拽手势和真实系统挂起。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L39",
        "CuePhysTests/ActiveTrainingViewModelTests.swift#L1844-L1866",
        "CuePhysTests/V54ScheduleDomainTests.swift#L1370-L1397"
      ]
    },
    {
      "key": "V02.pausedread",
      "kind": "实测",
      "value": "1417 暂停录入定杆 2/15 并收键盘，查看精讲再返回，仍是第 1/7 杆，0/7 组，2/105 球，计时保持暂停。",
      "conditions": "未按键盘完成，没有确认这一组。",
      "exceptions": [
        "未证明非首组位置和切到后台后继续训练的滚动距离。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L45",
        "CuePhysUITests/V54ScheduleUITests.swift#L1605-L1680"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

想按计划练一组球，从「训练」开始。想找某个动作，直接翻「动作库」。要看球理或做专项题，选「练习」。练完到「记录」按日查找，个人主页在「我的」。

## 先认清自己从哪里进来

默认打开训练。这里可以看计划列表，再进计划详情，也能进入手动训练和每日清台。动作库按课程编号打开详情。即使两条路看到同一课，返回时也要看自己从哪个栏目进入。各栏分别保存导航路径，切栏与清空当前路径是两种操作。

旧资料里提到角度页，今天可以先找第三栏。代码里的 angle 仍指向这栏，里面还包括瞄准原理、翻袋、解球等内容。排查找不到页面时，先对照栏目标题，再查具体练习路由。

## 点了开始，却没进入训练

普通训练启动时会先查内容访问资格。若弹出提示，记下是哪份计划、哪个动作和提示文字。检查失败时程序会提前返回，关闭提示也不会替你新建训练。不要把所有失败都归为会员过期，还有内容不可用的提示。

## 中途离开，先找浮条

训练收起后，如果还能看到浮条，点它展开，原来的训练对象会接回全屏。如果训练归属已经改变，程序会提示重新开始。切换账号前先处理手上的训练。

意外退到桌面再打开，如果进程已结束，不能指望内存中的浮条恢复。每日清台另有当天草稿，隔天读取会丢弃旧局。即使清掉草稿，已登记的当日挑战仍会计次。

## 两段时间怎么加

整课先把每段实际练习时间相加，再显示整秒。例如先练 29.75 秒，暂停后又练 30.75 秒，屏幕显示 60 秒。暂停的间隔不计入。手动调整系统时间也不会扣掉已经练过的时间。组间休息另看提醒的截止时刻。

## 关掉训练后去哪查

只有本次要求打开历史、保存成功且归属仍有效，关闭全屏才会带着日期切到记录。没有自动跳转时，先手动选中训练日，等当天列表读完。当天没有条目和整月没有记录会显示不同提示。修改退出逻辑时，分别核对收起再展开、换账号、未保存关闭和保存后转到记录，另测进程被终止后的行为。

## 少练几组也能留下记录吗

这次提前结束的样本里，暂停、收起、展开再继续计时，保存后都能在当天打开一条同名记录。定杆停点、中袋直线出杆、厚球分离角控制、初级蛇彩、四球同袋走位都用普通与模拟 Pro 各走过一次。贴库球处理另测，普通用户看到会员页，关闭后回到搜索，模拟 Pro 能继续练。核对练习量时还要看实际完成的组数。

## 继续计时后，如何查目标量

按下「继续计时」会从总览进入单项。先看当前动作、球形和单位，再与总结、历史详情对照。例如厚球分离角控制有三个球形，各练 5、7、5 组，每组 15 球。四球同袋走位按 8 组各 4 次计，共 32 次。组号要在同一个动作内比较。

逐组核对过的 11 条路径里，目标量都能对上。它们均提前结束，目标量与完成量要分开看。

## 拒绝通知后，休息计时还在吗

在已验的样本中，点「不允许」后仍能看到组间休息面板。把面板收起来，切到后台再回到训练，点休息倒计时可以重新展开。面板从 55 秒走到 49 秒，仍有「增加 30 秒休息时间」和「完成休息」。

## 暂停三分钟，历史里多算三分钟吗

本次先记 59.75 秒，暂停 185 秒，再记 60.5 秒。测试时钟结束时显示 2 分钟，重新读历史也是 2 分钟。暂停时间没有加进去。这个例子核对的是跨分钟计算，手机锁屏后的实际恢复要另验。

## 记了一半去看精讲，回来要重填吗

在定杆停点第一杆暂停，填入 2/15，收起键盘但不确认这组。打开精讲再回来，仍是 2/15，标题合计 2/105，已完成 0/7 组，按钮仍为「继续计时」。这个例子只核了第一杆。
