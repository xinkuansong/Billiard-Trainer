# 1.0 发布身份与候选验收

```json
{
  "schema": 2,
  "id": "release",
  "volume": "V12",
  "title": "1.0 发布身份与候选验收",
  "summary": "当前工程配置 1.0.0 (1)。未取得最终包和发售回执，尚不能确认商店已发 Build。",
  "aliases": [
    "正式上架",
    "1.0",
    "版本号",
    "Build",
    "安装包",
    "TestFlight",
    "Git 最新提交",
    "候选",
    "正式发布",
    "旧截图"
  ],
  "sources": [
    "@BUILD",
    "@LAUNCH",
    "@CHECK",
    "@EVID"
  ],
  "related": [],
  "state": "待核",
  "scope": "WORK",
  "checked_at": "2026-12-21",
  "relations": [],
  "claims": [
    {
      "key": "project",
      "value": "工程目标 1.0.0 (1)，运行页从 Bundle 读取版本和构建号。",
      "conditions": "当前工作区",
      "sources": [
        "project.yml#L33-L34",
        "CuePhys/Core/AppMetadata.swift#L10-L15"
      ],
      "kind": "实现",
      "exceptions": [
        "未验证真实用户所持包。"
      ]
    },
    {
      "key": "metadata",
      "value": "旧版商店记录为 iOS 1.0，后台暂停。",
      "conditions": "仅 12 月 11 日本地记录",
      "sources": [
        "tasks/launch-20261110/ASC-商店与内购配置-20261211.md#L119",
        "tasks/launch-20261110/ASC-商店与内购配置-20261211.md#L5-L12"
      ],
      "kind": "原件",
      "exceptions": [
        "未验证真实用户所持包。"
      ]
    },
    {
      "key": "build",
      "value": "没有本次候选实测与发售回执，已发 Build 未知。",
      "conditions": "先核版本、构建号、渠道、签名包摘要和分发回执",
      "sources": [
        "tasks/test-plans/TP-P8-CuePhys-1.0.md#L42-L48",
        "tasks/launch-20261110/2027-01-01/README.md#L66-L76"
      ],
      "kind": "待核",
      "exceptions": [
        "未验证真实用户所持包。"
      ]
    },
    {
      "key": "evidence",
      "value": "候选截图不能代替同包、同环境和原机复验。",
      "conditions": "测试资产可定位后仍须核适用范围",
      "sources": [
        "tasks/test-plans/TP-P8-CuePhys-1.0.md#L42-L48",
        "tasks/launch-20261110/ASC-商店与内购配置-20261211.md#L24"
      ],
      "kind": "原件",
      "exceptions": [
        "未验证真实用户所持包。"
      ]
    }
  ]
}
```

## 确认用户使用的版本

先核用户提供的脱敏版本、构建编号和分发渠道，再找同次收件的归档、签名及应用内版本字段、制品摘要、源码与依赖清单、实际发布或安装记录。版本名、Git 提交相同也可能有未入库差异。多个包无法消歧时明确列候选及缺失的收据。

商店旧记录为 1.0，工程为 1.0.0 (1)。AppMetadata 读取真实包的版本与构建字段。配置差别仍待发布方复核。没有同包、同环境的实测不能代签 T01–15。已保存的旧截图需核设备、语言、状态、来源、执行结果及版本，预期表本身不算通过。

## 保全重点

R01 先认领工作区并核未入库资源。R09 确认干净恢复、打包和符号。Makefile 默认归档路径固定，export 依赖 archive，重复导出可能重打，先保护既有制品。R12、R15、R16、R18 分别关联分发、素材、提审和实际发售。后台暂停，确认范围后仍须按明确授权行动。
