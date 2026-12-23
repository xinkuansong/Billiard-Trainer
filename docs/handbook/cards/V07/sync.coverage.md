# 数据升级前，双端结构检查能证明什么

```json
{
  "id": "sync.coverage",
  "volume": "V07",
  "schema": 2,
  "title": "数据升级前，双端结构检查能证明什么",
  "state": "待核",
  "scope": "WORK",
  "aliases": [
    "双端对齐",
    "模型检查",
    "双端结构检查",
    "字段迁移",
    "数据迁移",
    "生产环境",
    "同步到生产",
    "Mongoose",
    "DTO",
    "schema alignment",
    "丢回执",
    "异机重放",
    "同库升级",
    "嵌套球形",
    "混合轮数"
  ],
  "summary": "静态脚本只对照训练会话与角度成绩两组传输模型。即使通过，仍须分开验证旧库迁移、真实同步和生产部署。",
  "sources": [
    "scripts/verify_sync_schema_alignment.py#L76-L83",
    "scripts/verify_sync_schema_alignment.py#L312-L317",
    "scripts/verify_sync_schema_alignment.py#L300-L309",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L29",
    "CuePhysTests/SwiftDataMigrationTests.swift#L337-L393",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L30"
  ],
  "related": [
    "engineering.sync.transport",
    "engineering.store.schema"
  ],
  "relations": [
    {
      "to": "engineering.sync.transport",
      "type": "see_also",
      "evidence": "scripts/verify_sync_schema_alignment.py#L76-L83"
    },
    {
      "to": "engineering.store.schema",
      "type": "see_also",
      "evidence": "scripts/verify_sync_schema_alignment.py#L76-L83"
    }
  ],
  "claims": [
    {
      "key": "pair",
      "kind": "原件",
      "value": "对齐工具登记 TrainingSessionDTO ↔ TrainingSession 和 AngleTestDTO ↔ AngleTest 两组。",
      "conditions": "当前静态列表 PAIRS",
      "exceptions": [
        "未列入的模型和服务不在结果内。"
      ],
      "sources": [
        "scripts/verify_sync_schema_alignment.py#L76-L83"
      ]
    },
    {
      "key": "gate",
      "kind": "实现",
      "value": "D0 解析失败、D1 客户端字段未在后端登记会阻断。D2 和 D3 是警告。",
      "conditions": "同一版本双端结构检查",
      "exceptions": [
        "退出成功仍需查看警告。"
      ],
      "sources": [
        "scripts/verify_sync_schema_alignment.py#L312-L317",
        "scripts/verify_sync_schema_alignment.py#L300-L309"
      ]
    },
    {
      "key": "journal",
      "kind": "实测",
      "value": "V1 和 V2 旧库在改列后强退，再次打开时使用原组数恢复。已换算的完整批次不会再除一次。",
      "conditions": "隔离测试库升级到 V7",
      "exceptions": [
        "既往已改列且无原值时不追算。",
        "同批混有新旧轮数时保留凭据，不写入。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L29",
        "CuePhysTests/SwiftDataMigrationTests.swift#L337-L393"
      ]
    },
    {
      "key": "retry",
      "kind": "实测",
      "value": "训练和角度样本在丢回执后重发仍指向原记录。自定义球形另验了嵌套数据、冲突副本、删除和跨账号隔离。",
      "conditions": "离线双端，服务层使用测试存储",
      "exceptions": [
        "不能推定目标服务已经部署或真实索引生效。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L30"
      ]
    }
  ]
}
```

## 一条训练记录从旧手机到新手机

先查传输模型。如果客户端新增一列，确认后端结构有对应字段并核对类型和缺值处理。检查器只读取工作树中的接口定义，它没有观察用户数据库或实际网络请求。

再按三个环节查证。旧库升级后，比对同一批训练记录、动作明细和读模型。同步时核账号、同意状态、上传结果、下行游标及重试后的去重。最后对照运行服务的部署版本，确认目标环境包含所核代码。

## 同一个数字，可能是组数，也可能是轮数

一项练习有两个球形，旧版共六组，换算成每个球形三轮。只看到数据库里的六，没法判断用户填的是旧版六组还是新版六轮。现在开旧库时先留原值，换列后再按当时的球形数折算。已经改过列却没留原值的旧库，不自动追算。

## 写入成功，回执却丢了

在离线双端样本里，三条记录的第一次请求写入成功。发起端没收到回执，重启后再次发送，拿回同一组编号。另一个球形样本里，第二端已经改到新版，首端才收到旧回执。重新拉取后核对球位、连线和版本，再检查冲突副本与删除结果。要判断线上是否一致，还得核部署、索引和异机实际读回。

## 怎么记下这次改动

保存有变化的字段、兼容旧记录的策略与验证样本。如果只有结构检查结果，就只记录两组模型的结果和警告。生产恢复及其他类型的数据继续列为待验。
