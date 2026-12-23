# 走位解为什么超过了设定库数

```json
{
  "schema": 2,
  "id": "trace.budgets",
  "volume": "V05",
  "title": "走位解为什么超过了设定库数",
  "summary": "看见超库数的解时，先看它是否满足走位约束，再查同库数去重和难度筛选。最终的库数筛选作用于已经筛过的候选，不能从最后一条结果倒推搜索阶段只试过这条路线。",
  "aliases": [
    "走位反解",
    "beyondCushionBudget",
    "beyondSpinBudget",
    "落区",
    "PositionPlaySolver"
  ],
  "state": "已核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L1050-L1074",
    "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L202-L213",
    "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L542-L569",
    "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L163-L201",
    "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L350-L384"
  ],
  "claims": [
    {
      "key": "budgets.stop",
      "kind": "实现",
      "value": "引擎路径按碰后库数与停点计算评分，落区内或边界才请求续球评分",
      "conditions": "scoreRegionCell 的快速与引擎分支",
      "exceptions": [
        "快速分支直接取碰后库数"
      ],
      "sources": [
        "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L1050-L1074"
      ]
    },
    {
      "key": "budgets.order",
      "kind": "实现",
      "value": "排序后落区约束按库数只保留首条，再依次处理旋转难度和库数",
      "conditions": "solve 最终列表",
      "exceptions": [
        "其他约束不执行这段落区去重"
      ],
      "sources": [
        "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L202-L213",
        "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L542-L569",
        "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L163-L201"
      ]
    },
    {
      "key": "budgets.caps",
      "kind": "实现",
      "value": "难度优先保留限内达标解，库数筛选在余下候选上回退并标记",
      "conditions": "设置两种上限",
      "exceptions": [
        "无达标解时难度分支不主动补超限标记"
      ],
      "sources": [
        "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L350-L384",
        "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L202-L213"
      ]
    }
  ],
  "related": [
    "guide.V05"
  ],
  "relations": [
    {
      "type": "see_also",
      "to": "guide.V05",
      "evidence": "CuePhys/Core/PositionPlay/PositionPlaySolver.swift#L1050-L1074"
    }
  ]
}
```

看见超库数的解时，先看它是否满足走位约束，再查同库数去重和难度筛选。最终的库数筛选作用于已经筛过的候选，不能从最后一条结果倒推搜索阶段只试过这条路线。

## 先对齐库数的含义

PositionPlaySolver.swift 第 1067 行用母球总库数减去接触前库数，最小取零。快速路径直接使用 cueCushionsAfterContact。核对落区时保留停点与 signed 值。零在允许续球评分的一侧，正值仍可形成带距离信息的评分点。

## 为什么少了一条同库路线

第 542 行先比较是否满足约束、是否进球、是否碰保护球。达标解随后比较续球分档，档位相同再偏好较小的横塞绝对值。95 和 100 同属第 19 档，缺失或非有限分数对应的档位为 −1。第 203 行对落区结果按库数去重，排序更靠后的同库路线此时就已退出。

## 用两条候选复核先后次序

第 180 至 190 行在决定是否从零横塞试搜扩展到完整搜索时也会看库数和难度上限。为单独观察最终筛选，固定去重后的输入，假设 A、B 都达标。A 难度限内、两库，B 难度超限、一库，库数上限为一。难度筛选先留下 A。库数筛选找不到限内解，便返回 A 并设置 beyondCushionBudget。若保持这两条输入不变，只解除难度上限，B 可以在库数筛选中留下。此例只演示列表处理。

复核时分别保存去重前、去重后、难度筛选后和最终结果。若所有解都未达标，难度筛选会先找限内解，找不到则原样返回，不能仅凭 beyondSpinBudget 为假断定难度合规。
