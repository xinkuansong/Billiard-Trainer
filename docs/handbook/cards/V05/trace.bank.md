# 打三的翻袋备选怎样从搜索库序变成实际路线

```json
{
  "schema": 2,
  "id": "trace.bank",
  "volume": "V05",
  "title": "打三的翻袋备选怎样从搜索库序变成实际路线",
  "summary": "翻袋路线要过两次判断。先决定该不该搜，再看预测事件和贴库起步记录能否形成有效路线。即使目标球进袋，转换后的翻袋备选也不承诺原走位任务达标。",
  "aliases": [
    "打三",
    "翻袋备选",
    "BankKickSolvePipeline",
    "seedRails",
    "实测库序"
  ],
  "state": "已核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Features/PositionPlay/ViewModels/PlanThreeViewModel.swift#L1201-L1228",
    "CuePhys/Core/PositionPlay/DirectPotBankFallback.swift#L17-L55",
    "CuePhys/Core/Scene/AngleSceneCalculator.swift#L809-L814",
    "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L528-L562",
    "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L567-L593",
    "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L596-L617",
    "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L465-L505",
    "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L883-L892",
    "CuePhys/Features/AngleTraining/BankShotCalculator.swift#L232-L241",
    "CuePhys/Features/AngleTraining/BankShotCalculator.swift#L270-L288",
    "CuePhys/Core/PositionPlay/DirectPotBankFallback.swift#L57-L86",
    "CuePhys/Features/PositionPlay/ViewModels/PlanThreeViewModel.swift#L1224-L1237"
  ],
  "claims": [
    {
      "key": "bank.entry",
      "kind": "实现",
      "value": "打三在走位结果为空且直击几何不可行时尝试翻袋",
      "conditions": "有母球、目标及可解析袋号",
      "exceptions": [
        "仅走位无解不足以触发"
      ],
      "sources": [
        "CuePhys/Features/PositionPlay/ViewModels/PlanThreeViewModel.swift#L1201-L1228",
        "CuePhys/Core/PositionPlay/DirectPotBankFallback.swift#L17-L55",
        "CuePhys/Core/Scene/AngleSceneCalculator.swift#L809-L814"
      ]
    },
    {
      "key": "bank.route",
      "kind": "实现",
      "value": "初搜后减塞再装配，翻袋难度使用重建后的库数和预测路径长度",
      "conditions": "solveBank 默认搜索",
      "exceptions": [
        "质量不合格、无法量取或重建后库序为空时拒绝"
      ],
      "sources": [
        "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L528-L562",
        "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L567-L593",
        "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L596-L617",
        "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L465-L505",
        "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L883-L892",
        "CuePhys/Features/AngleTraining/BankShotCalculator.swift#L232-L241",
        "CuePhys/Features/AngleTraining/BankShotCalculator.swift#L270-L288"
      ]
    },
    {
      "key": "bank.delivery",
      "kind": "实现",
      "value": "适配保留预测进袋值，标记翻袋备选且不满足走位约束",
      "conditions": "转换为 PositionPlaySolution",
      "exceptions": [
        "主线程检查求解代次和播放状态后才发布"
      ],
      "sources": [
        "CuePhys/Core/PositionPlay/DirectPotBankFallback.swift#L57-L86",
        "CuePhys/Features/PositionPlay/ViewModels/PlanThreeViewModel.swift#L1224-L1237",
        "CuePhys/Features/AngleTraining/BankKickDifficulty.swift#L596-L617"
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
      "evidence": "CuePhys/Features/PositionPlay/ViewModels/PlanThreeViewModel.swift#L1201-L1228"
    }
  ]
}
```

翻袋路线要过两次判断。先决定该不该搜，再看预测事件和贴库起步记录能否形成有效路线。即使目标球进袋，转换后的翻袋备选也不承诺原走位任务达标。

## 查为什么没有备选

PlanThreeViewModel.swift 第 1209 行要求走位结果为空。DirectPotBankFallback.swift 第 21 行再取有效袋口瞄准点检查直击可行性。这一步只检查切角上限和母球挡线。即使其他球挡住路线，只要这两项判定直击可行，也不会启动翻袋搜索。进入搜索后，打三传入力度 3.0，快照中除母球和目标外的在桌球作为障碍。

## 分清搜索输入和结果

BankKickDifficulty.swift 第 558 行默认按 0、−0.3、0.3 三档横塞初搜。减塞阶段沿 seedRails 重算预测。第 599 行校验路线质量。第 465 至 504 行从目标球入袋前的碰库事件识别主库，跳过连续重复的同一库。若目标球贴库起步，BankShotCalculator.swift 第 270 至 288 行还可能根据出发方向在开头补一库。输出同时保存 seedRails 与 rails，翻袋难度计算使用后者的库数、预测路径长度、切角和母球到目标球的距离。复查某一杆时应把两列分开，再核对预测事件和贴库起步。默认翻袋结果上限为 12，带取消参数的调用还可能因取消返回空列表。

## 哪些数字不能互换

翻袋路线的 cushions 来自实测路线。转为走位解时，DirectPotBankFallback.swift 第 75 行的 cushionCount 却取母球碰库数。走位解的难度也会用 DifficultyModel 重新计算。进袋取 simObjectPotted，satisfiesConstraint 固定为假，isBankFallback 固定为真。

若后台有结果但列表未变，对照 PlanThreeViewModel.swift 第 1234 行记录求解代次和是否正在播放。先确认结果获准写回，再排查排序。这里的实测库序包含引擎预测事件及贴库起步重建，未涉及实体球桌实验。
