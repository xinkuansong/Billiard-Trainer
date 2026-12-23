# 走位耗时报告里的零毫秒和并行区段怎么读

```json
{
  "schema": 2,
  "id": "trace.profiler",
  "volume": "V11",
  "title": "走位耗时报告里的零毫秒和并行区段怎么读",
  "summary": "报告里可以有主动写入的零毫秒样本。没有对应起点或构建关闭采样时，end 也会返回零，但不会因此新增一条样本。读性能报告前应先核对编译条件和计时位置。",
  "aliases": [
    "PerformanceProfiler",
    "solverCandidateEval",
    "真机性能",
    "CUE_SCRATCH_QUIET",
    "零毫秒"
  ],
  "state": "已核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Core/Physics/PerformanceProfiler.swift#L63-L88",
    "CuePhys/Core/Physics/PerformanceProfiler.swift#L128-L139",
    "CuePhys/Core/Physics/PerformanceProfiler.swift#L196-L216",
    "CuePhys/Core/Physics/PerformanceProfiler.swift#L117-L139",
    "CuePhys/Core/Physics/PerformanceProfiler.swift#L218-L226",
    "CuePhys/Core/Physics/PerformanceProfiler.swift#L38-L46",
    "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L635-L655",
    "CuePhys/Data/Services/DrillContentService.swift#L651-L665",
    "CuePhys/Core/Physics/PerformanceProfiler.swift#L117-L125"
  ],
  "claims": [
    {
      "key": "profiler.switch",
      "kind": "实现",
      "value": "非 DEBUG 或静默构建中 end 返回零、报告为空，measureSample 仍执行闭包",
      "conditions": "PerformanceProfiler",
      "exceptions": [
        "启用采样但没有统计时报告也可为空"
      ],
      "sources": [
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L63-L88",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L128-L139",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L196-L216"
      ]
    },
    {
      "key": "profiler.labels",
      "kind": "实现",
      "value": "起点按标签单值保存，闭包局部计时则独立记录",
      "conditions": "启用调试采样",
      "exceptions": [
        "重叠同名 begin 会覆盖较早起点"
      ],
      "sources": [
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L63-L88",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L117-L139",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L218-L226",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L38-L46",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L63-L88"
      ]
    },
    {
      "key": "profiler.scan",
      "kind": "实现",
      "value": "候选计时覆盖整个并行循环，动作读取探针明确传零",
      "conditions": "分别观察求解扫描与资源读取",
      "exceptions": [
        "命中缓存的迭代可跳过新候选计算"
      ],
      "sources": [
        "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L635-L655",
        "CuePhys/Data/Services/DrillContentService.swift#L651-L665",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L38-L46",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L63-L88",
        "CuePhys/Core/Physics/PerformanceProfiler.swift#L117-L125"
      ]
    }
  ],
  "related": [
    "guide.V11"
  ],
  "relations": [
    {
      "type": "see_also",
      "to": "guide.V11",
      "evidence": "CuePhys/Core/Physics/PerformanceProfiler.swift#L63-L88"
    }
  ]
}
```

报告里可以有主动写入的零毫秒样本。没有对应起点或构建关闭采样时，end 也会返回零，但不会因此新增一条样本。读性能报告前应先核对编译条件和计时位置。

## 用两个重叠调用看计数丢在哪里

PerformanceProfiler.swift 第 66 行按 label 保存唯一开始时间。假设 A 先开始、B 再用同名开始，随后 A 结束，A 取走的是 B 的起点。B 再结束时返回零且没有追加样本。锁保护字典访问，仍允许发生这种顺序。measureSample 的起点保存在闭包调用本地，完成后通过 recordSample 累加。reset 也会清除未结束的起点。

另看 DrillContentService.swift 第 655 和 659 行。在 DEBUG 且未定义 CUE_SCRATCH_QUIET 的构建中，提供探针命名空间时，读取和解码之前各写一个零毫秒样本。读取抛错时只有读取计数，解码失败时两次计数都已发生。可据此查操作次数，无法据此估算磁盘速度。

## 如何比较两轮真实设备记录

PositionPlaySolver.swift 第 635 行在 concurrentPerform 外开始计时，第 652 行结束。一个区段包括命中缓存直接返回的格点，也包括需要 makeScanCell 的格点。在同名计时没有重叠、期间未清零时，它测得的是这批循环及外层缓冲区访问经历的时间。不要将报告次数当作球形数量，也不要把并行线程耗时之和与这个值直接比较。

建议固定设备、构建开关、输入序列和缓存初态，分别保存两轮报告的次数、总计、均值与极值，并核对最终走位解。若报告整段空白，先查 DEBUG、CUE_SCRATCH_QUIET 与清零时点。若要判断拖动顺滑或省电，还要对照相同操作下的实际呈现帧和整机能耗。本篇未采集设备数值。
