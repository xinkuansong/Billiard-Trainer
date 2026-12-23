# 今日训练有动作名，为什么动作库里可能少一项

```json
{
  "schema": 2,
  "id": "trace.drills",
  "volume": "V04",
  "title": "今日训练有动作名，为什么动作库里可能少一项",
  "summary": "排查同一个动作，先取动作编号 drillID。内置动作列表通过索引逐个加载，今日训练生成快照时可以沿用调用方提供的名称。两处都出现名字，也不能证明读到了同一份内容。",
  "aliases": [
    "动作缺失",
    "DrillContentService",
    "ScheduledDrillSnapshot",
    "计划引用",
    "资源解码"
  ],
  "state": "已核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Data/Services/DrillContentService.swift#L594-L623",
    "CuePhys/Data/Services/DrillContentService.swift#L383-L395",
    "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L153-L166",
    "CuePhys/Data/Services/DrillContentService.swift#L620-L637",
    "CuePhys/Data/Services/DrillContentService.swift#L477-L506",
    "CuePhys/Data/Services/DrillContentService.swift#L548-L573",
    "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L685-L713",
    "CuePhys/Data/Services/DrillContentService.swift#L639-L665",
    "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L370-L378",
    "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L406-L414",
    "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L669-L682"
  ],
  "claims": [
    {
      "key": "drills.index",
      "kind": "实现",
      "value": "索引失败返回空列表，单项失败由 compactMap 略过",
      "conditions": "loadFallbackDrills 读取主包",
      "exceptions": [
        "直接按 ID 查询无需通过索引"
      ],
      "sources": [
        "CuePhys/Data/Services/DrillContentService.swift#L594-L623",
        "CuePhys/Data/Services/DrillContentService.swift#L383-L395",
        "CuePhys/Features/DrillLibrary/ViewModels/DrillListViewModel.swift#L153-L166"
      ]
    },
    {
      "key": "drills.decode",
      "kind": "实现",
      "value": "按类别查找，找到的首个文件读取或解码失败即报告并返回 nil",
      "conditions": "decodeDrillFromBundle",
      "exceptions": [
        "当前类别无文件时才继续查下一类"
      ],
      "sources": [
        "CuePhys/Data/Services/DrillContentService.swift#L620-L637",
        "CuePhys/Data/Services/DrillContentService.swift#L477-L506"
      ]
    },
    {
      "key": "drills.snapshot",
      "kind": "实现",
      "value": "读取上下文缓存成功值，快照可保留备用名称和原 ID",
      "conditions": "构造 ScheduledDrillSnapshot",
      "exceptions": [
        "缺失内容时会员要求可为 nil"
      ],
      "sources": [
        "CuePhys/Data/Services/DrillContentService.swift#L548-L573",
        "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L685-L713",
        "CuePhys/Data/Services/DrillContentService.swift#L639-L665",
        "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L370-L378",
        "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L406-L414",
        "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L669-L682"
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
      "evidence": "CuePhys/Data/Services/DrillContentService.swift#L594-L623"
    }
  ]
}
```

排查同一个动作，先取动作编号 drillID。内置动作列表通过索引逐个加载，今日训练生成快照时可以沿用调用方提供的名称。两处都出现名字，也不能证明读到了同一份内容。

## 先定位缺了哪一级

从 DrillContentService.swift 第 594 行看，Drills/index.json 读不到和索引无法解码都能导致整批为空。动作库已有非空列表时，loadDrills 会提前返回。先排除旧列表和界面筛选。若重新加载后只少一项，先把索引的 allDrillIds 和实际成功解码的 ID 逐项对照。单看文件总数容易漏掉未登记的资源。

第 620 行按 DrillCategory.allCases 的顺序找文件。假设两个目录都有同名 JSON，前一个文件损坏，后一个完好，第一次读取或解码失败就会终止这次查找。先从诊断中取包内相对路径，遇到解码错误再结合 codingPath 查具体字段。缺文件时日志里类别位置是通配符，此时优先核对安装包中的目录与大小写。

## 沿同一 ID 查今日训练

TodayTrainingScheduleService.swift 第 692 行用 readContext.drill 取内容。若内容缺失，名称取 fallbackName。官方课程传入动作编号，模板传入动作名，单个动作传入标题。缺失时，说明为空、教练提示为空数组、动画为空。组数依然交由 TrainingDoseResolver 结合剂量和球形选项解析。不要从组数正常推定动画已经加载，也别将 requiresPremium 的空值解释成免费。

## 怎样验证修复

建议用隔离样例分别构造索引漏项、文件缺失和单项字段损坏。对每例同时记录列表 ID、诊断路径、快照说明与动画，并用新的读取上下文复查。DrillContentService.swift 第 561 行默认复用已成功解码的资源，沿用旧上下文可能看不到文件变化。这里描述的是内置内容读取，线上内容是否一致需另取证。
