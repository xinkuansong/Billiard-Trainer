# 一份官方计划怎样从目录进入训练推进

```json
{
  "schema": 2,
  "id": "trace.schedule",
  "volume": "V04",
  "title": "一份官方计划怎样从目录进入训练推进",
  "summary": "目录少一份计划和练完没有推进，可能都与同一份计划文件有关。关键在于区分索引、计划结构和当前激活关系。",
  "aliases": [
    "PlanProgressService",
    "scheduleUnavailable",
    "官方计划",
    "阶段",
    "顺序",
    "legacyWeeks"
  ],
  "state": "已核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Data/Services/PlanContentService.swift#L49-L75",
    "CuePhys/Data/Services/PlanContentService.swift#L89-L131",
    "CuePhys/Data/Services/PlanContentService.swift#L308-L345",
    "CuePhys/Data/Services/PlanProgressService.swift#L298-L311",
    "CuePhys/Features/Training/Views/PlanListView.swift#L395-L402",
    "CuePhys/Data/Services/PlanProgressService.swift#L321-L334",
    "CuePhys/Data/Services/PlanProgressService.swift#L332-L337"
  ],
  "claims": [
    {
      "key": "schedule.format",
      "kind": "实现",
      "value": "新阶段与旧周结构二选一，旧周转换后也要校验",
      "conditions": "OfficialPlan 解码",
      "exceptions": [
        "两者都解码为数组或都为 nil 时抛错，JSON 的 null 视作缺失"
      ],
      "sources": [
        "CuePhys/Data/Services/PlanContentService.swift#L49-L75"
      ]
    },
    {
      "key": "schedule.identity",
      "kind": "实现",
      "value": "课程 ID 跨阶段唯一，课程顺序仅在阶段内检查",
      "conditions": "计划结构校验",
      "exceptions": [
        "正且唯一不要求连续"
      ],
      "sources": [
        "CuePhys/Data/Services/PlanContentService.swift#L89-L131"
      ]
    },
    {
      "key": "schedule.load",
      "kind": "实现",
      "value": "目录按索引过滤解码失败项，官方排程可按 ID 直接取包内文件",
      "conditions": "内置计划",
      "exceptions": [
        "自定义排程用所属用户和 UUID 查询"
      ],
      "sources": [
        "CuePhys/Data/Services/PlanContentService.swift#L308-L345",
        "CuePhys/Data/Services/PlanProgressService.swift#L298-L311",
        "CuePhys/Features/Training/Views/PlanListView.swift#L395-L402"
      ]
    },
    {
      "key": "schedule.advance",
      "kind": "实现",
      "value": "记录匹配激活计划但取不到排程时抛出 scheduleUnavailable",
      "conditions": "advanceAfterPlanSession",
      "exceptions": [
        "记录未关联计划或与激活计划不匹配时返回 nil"
      ],
      "sources": [
        "CuePhys/Data/Services/PlanProgressService.swift#L321-L334",
        "CuePhys/Data/Services/PlanProgressService.swift#L298-L311",
        "CuePhys/Data/Services/PlanProgressService.swift#L332-L337"
      ]
    }
  ],
  "related": [
    "guide.V04"
  ],
  "relations": [
    {
      "type": "see_also",
      "to": "guide.V04",
      "evidence": "CuePhys/Data/Services/PlanContentService.swift#L49-L75"
    }
  ]
}
```

目录少一份计划和练完没有推进，可能都与同一份计划文件有关。关键在于区分索引、计划结构和当前激活关系。

## 先用一个反例检查课程编号

把两个阶段的第一课都设成 order 为 1，每个阶段内的所有课程顺序都是互不重复的正整数，这通过课程顺序这一项检查。若还把两课 id 都写成同一个值，第二次插入全计划共用的 lessonIDs 就会失败。PlanContentService.swift 第 110 至 129 行还要求课程有标题和非空 phases。排查迁移数据时，文件只提供旧 weeks 而省略 stages 时也能解码，程序按计划 ID 把各周转成阶段再校验。stages 与 weeks 同时提供数组会被拒绝。

## 目录缺项和推进失败如何分开查

计划列表已有数据时，PlanListView.swift 第 396 行会跳过加载。首次加载时，PlanContentService.swift 第 321 行的 loadAllPlans 从索引取条目，再对每份计划单独解码。索引漏掉一个 ID 时，直接按 ID 读 Plans 下的文件仍有可能成功。反过来，条目已登记也可能因课程校验失败被过滤。

PlanProgressService.swift 第 325 行先从训练记录取 planId，按记录的 ownerKey 查激活计划，再要求计划 ID 一致。通过后才会解析排程。此处抛出 scheduleUnavailable 时，官方计划应查包内资源和解码日志，自定义计划应核对 UUID 和所属用户。只有 next 返回 .advanced 时，这段逻辑才调用 apply。

## 留下能区分原因的证据

建议用同一份有效计划分别模拟索引漏项、跨阶段课程 ID 重复和记录关联其他计划。每次记录目录命中、直接解码、推进返回值或错误三个结果。对 ID 重复样例保留结构错误原文。是否最终持久保存，要再核对外层事务和重新读取结果。
