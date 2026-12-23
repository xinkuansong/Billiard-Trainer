# 换机后少了一条训练，沿着记录查到哪里

```json
{
  "schema": 2,
  "id": "guide.V08",
  "volume": "V08",
  "title": "换机后少了一条训练，沿着记录查到哪里",
  "summary": "换机后查不到训练，先在原设备确认这条记录属于游客还是账号，再核对是否开启云同步、是否同意导入游客数据。登录成功只能说明身份已确认。",
  "aliases": [
    "账号",
    "帳號",
    "球迹",
    "Guest migration",
    "Cloud Sync",
    "游客合并",
    "换机记录没了",
    "注销后数据",
    "SwiftData",
    "备份恢复",
    "游客跳过资料",
    "球龄不到一年",
    "球种默认值",
    "资料带入"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Features/Profile/Views/LoginView.swift#L49-L61",
    "CuePhys/Features/Profile/Views/ProfileView.swift#L442-L463",
    "CuePhys/Data/Services/AuthState.swift#L572-L621",
    "CuePhys/App/RootView.swift#L187-L193",
    "CuePhys/Features/Profile/Views/LoginView.swift#L72-L130",
    "CuePhys/Features/Profile/Views/LoginView.swift#L297-L316",
    "CuePhys/Data/Services/AccountDataCoordinator.swift#L158-L246",
    "CuePhys/Data/Services/BackendSyncService.swift#L6-L26",
    "CuePhys/Data/Services/BackendSyncService.swift#L332-L344",
    "backend/src/models/TrainingSession.js#L42-L74",
    "CuePhys/Data/Services/SyncRestoreService.swift#L97-L123",
    "CuePhys/Data/Models/QiuJiSchemaV3.swift#L195-L225",
    "CuePhys/Data/Models/ModelContainerFactory.swift#L53-L73",
    "backend/src/services/accountDeletion.js#L9-L64",
    "tasks/launch-20261110/2027-01-01/AUDIT.md#L48-L50",
    "CuePhys/Data/Models/QiuJiSchemaV3.swift#L244-L293",
    "CuePhys/Data/Models/QiuJiSchemaV3.swift#L329-L361",
    "CuePhys/Data/Services/OwnerProfileStore.swift#L134-L156",
    "CuePhys/Data/Services/OwnerProfileStore.swift#L348-L363",
    "CuePhys/Data/Services/FirstRunProfileFlow.swift#L147-L164",
    "CuePhys/Features/Profile/Views/PersonalInfoView.swift#L305-L313",
    "CuePhys/Features/Profile/Views/PersonalInfoView.swift#L344-L366",
    "CuePhys/Features/Profile/Views/PersonalInfoView.swift#L449-L466"
  ],
  "related": [],
  "relations": [],
  "claims": [
    {
      "key": "exit",
      "kind": "实现",
      "value": "底部退出后保留原游客记录和年龄状态。手选未满后可点 Apple 或微信重新核龄。确认已满且登录成功才更正手选限制，不能覆盖生日校验。",
      "conditions": "普通与受限游客",
      "exceptions": [
        "退出不触发数据迁移或云同步"
      ],
      "sources": [
        "CuePhys/Features/Profile/Views/ProfileView.swift#L442-L463",
        "CuePhys/Data/Services/AuthState.swift#L572-L621",
        "CuePhys/App/RootView.swift#L187-L193",
        "CuePhys/Features/Profile/Views/LoginView.swift#L72-L130",
        "CuePhys/Features/Profile/Views/LoginView.swift#L297-L316"
      ]
    },
    {
      "key": "age",
      "kind": "实现",
      "value": "未满 14 周岁进入受限本机训练，暂不回答则继续游客训练，不记录年龄",
      "conditions": "登录对话框",
      "exceptions": [
        "未确认不走该次授权"
      ],
      "sources": [
        "CuePhys/Features/Profile/Views/LoginView.swift#L49-L61"
      ]
    },
    {
      "key": "merge",
      "kind": "实现",
      "value": "确认后才转移游客记录与球形",
      "conditions": "同步开启且可导入",
      "exceptions": [
        "拒绝保留游客队列"
      ],
      "sources": [
        "CuePhys/Data/Services/AccountDataCoordinator.swift#L158-L246"
      ]
    },
    {
      "key": "session",
      "kind": "实现",
      "value": "会话按用户和客户端编号唯一",
      "conditions": "训练上传",
      "exceptions": [
        "日期不是唯一标识"
      ],
      "sources": [
        "CuePhys/Data/Services/BackendSyncService.swift#L6-L26",
        "CuePhys/Data/Services/BackendSyncService.swift#L332-L344",
        "backend/src/models/TrainingSession.js#L42-L74"
      ]
    },
    {
      "key": "anchor",
      "kind": "实现",
      "value": "分账号和类别推进恢复进度",
      "conditions": "存在服务时间",
      "exceptions": [
        "缺失时不推进"
      ],
      "sources": [
        "CuePhys/Data/Services/SyncRestoreService.swift#L97-L123"
      ]
    },
    {
      "key": "upgrade",
      "kind": "实现",
      "value": "先记录旧组数，换列后按历史球形数折算，中断重开从同一份旧值继续。",
      "conditions": "旧库需要折算",
      "exceptions": [
        "未知球形数按一处理",
        "已改列且无原始凭据时不重算。凭据损坏、条目不一致或同批混有折算前后两种值时保留异常文件，不覆盖轮数。"
      ],
      "sources": [
        "CuePhys/Data/Models/QiuJiSchemaV3.swift#L195-L225",
        "CuePhys/Data/Models/ModelContainerFactory.swift#L53-L73",
        "CuePhys/Data/Models/QiuJiSchemaV3.swift#L244-L293",
        "CuePhys/Data/Models/QiuJiSchemaV3.swift#L329-L361"
      ]
    },
    {
      "key": "delete",
      "kind": "实现",
      "value": "服务端清理账号与训练数据",
      "conditions": "注销流程",
      "exceptions": [
        "苹果授权撤销可能等待"
      ],
      "sources": [
        "backend/src/services/accountDeletion.js#L9-L64"
      ]
    },
    {
      "key": "backup",
      "kind": "待核",
      "value": "隔离恢复重放注销仍待核",
      "conditions": "异机补拉后",
      "exceptions": [
        "补拉不能证明无复活"
      ],
      "sources": [
        "tasks/launch-20261110/2027-01-01/AUDIT.md#L48-L50"
      ]
    },
    {
      "key": "guestAnswers",
      "kind": "实现",
      "value": "游客跳过球种或球龄时，个人信息摘要和选中状态只反映已保存的回答。",
      "conditions": "当前设备的游客资料",
      "exceptions": [
        "已有的有效旧记录保留。",
        "默认练习球种和个人资料单独判断。"
      ],
      "sources": [
        "CuePhys/Data/Services/OwnerProfileStore.swift#L134-L156",
        "CuePhys/Data/Services/OwnerProfileStore.swift#L348-L363",
        "CuePhys/Data/Services/FirstRunProfileFlow.swift#L147-L164",
        "CuePhys/Features/Profile/Views/PersonalInfoView.swift#L305-L313",
        "CuePhys/Features/Profile/Views/PersonalInfoView.swift#L344-L366",
        "CuePhys/Features/Profile/Views/PersonalInfoView.swift#L449-L466"
      ]
    }
  ]
}
```

换机后查不到训练，先在原设备确认这条记录属于游客还是账号，再核对是否开启云同步、是否同意导入游客数据。登录成功只能说明身份已确认。

## 两次选择分别影响什么

在「我的」底部点「退出游客模式」就能退出，无需联系支持。训练记录仍归原游客，退出不触发删除、合并或同步。退出后直接回到登录页，重启仍停在这里。「暂不登录，先体验」可以回到原游客继续训练。普通游客可以选择 Apple 或可用的微信登录，在年龄弹窗选择暂不回答会返回游客状态，不会记为未满 14 周岁。手选未满后，当天退出游客模式再点 Apple 或微信可以重新选年龄。确认已满且登录成功才更正原手选答案。取消、暂不回答或再次选未满仍受限。已知生日未满或账号生日核验未通过时，不能靠重选解除限制。需要更正时，可从顶部「查看功能限制」进入「年龄信息有误」查看支持邮箱。年龄限制解除后，受保护的游客记录依旧保留在本机，不会合并到账户。登录账号后，如果启用了同步且允许导入，程序会检查游客记录和自定义球形。出现合并提示时还没有转移数据，切到后台再回来也不能绕过选择。

确认后，程序重新检查当前身份，把游客记录和球形转给账号，再先推送后拉取。拒绝合并仍会同步账号自己的内容，游客数据和队列留在原处。因此，新设备能看到旧账号记录却少了游客那一场，可以先查当时的选择。

## 跳过资料后，为什么还能练中八

训练可以有默认球种。游客跳过球种和球龄后，「我的」不显示这两项的推测值，个人信息页也不预先打勾。只选球种就只显示球种，调整每周目标不会替你填球龄。若主动选了「中八」和「不到 1 年」，就按这两个答案展示。

旧版已经保存的值无法区分当时怎样填入，升级后会保留。发现不准确时在个人信息里改正，再核对登录时的资料带入提示。

## 用一条记录对账

从训练日期、球种和时长找到对应会话，按 clientId 追踪。上传还携带备注、计划关联、来源标题快照、分类 kind 和动作明细 drillEntries。服务端按用户和 clientId 联合去重。两场日期相同不能据此合并。单条删除也使用客户端编号并限定账号。

恢复时，训练会话与角度测试各有进度，且按账号隔离。有记录缺少服务端时间戳时，该类进度不能向前跳。排查时分开看新增、跳过、失败和取消。

## 旧库升级与注销

旧版自定义计划从第二版升第三版时，原组数先沿用，再按当年的球形数折算每球形轮数，至少一轮。开库前先留下旧库标识、条目标识、动作编号和旧组数。即使已经改列，重开仍能按同一份原始数据计算。已经换算并落库的值不再除第二遍。

恢复时先核身份和全部条目。发现字段不一致、用户已把轮数改成另一个值或临时记录无法解码时，保留异常记录并停止这次换算。另一份库的记录不用。旧版本已经改列却没有留下原始记录的库，不能从当前轮数判断是否曾中断。

注销还涉及服务端会话、角度测试、球形、头像和资料字段。苹果授权撤销失败可能进入等待。异机备份补拉已有记录，仍需隔离恢复旧副本并重放注销记录，检查被删账号和数据是否重新出现。
