# 切角题怎样生成，答案如何计算

```json
{
  "schema": 2,
  "id": "guide.V05",
  "volume": "V05",
  "title": "切角题怎样生成，答案如何计算",
  "summary": "选了一个角度范围，答案却与摆球时的角度有出入，先看题目在问什么。生成角用于摆球和分档。场景估角题比较的是当前球位算出的实际角。准度练习还要看球最后怎么进袋。",
  "aliases": [
    "切角",
    "切球角度",
    "場景角度",
    "Cut angle",
    "Ghost ball",
    "假想球",
    "generationAngle",
    "actualAngle",
    "为什么答案不在分档内",
    "准度判分",
    "角度预测",
    "几何估角",
    "误差 0°",
    "0.4°",
    "设置返回",
    "预测剩余次数",
    "角度预测返回"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Core/Training/TrainingGridBank.swift#L100-L128",
    "CuePhys/Core/Training/TrainingQuestionBank.swift#L60-L61",
    "CuePhys/Core/Training/TrainingQuestionBank.swift#L83-L94",
    "CuePhys/Core/Scene/AngleSceneCalculator.swift#L10-L22",
    "CuePhys/Core/Scene/AngleSceneCalculator.swift#L32-L51",
    "CuePhys/Core/Scene/AngleSceneCalculator.swift#L756-L780",
    "CuePhys/Features/AngleTraining/ViewModels/AimingQuizViewModel.swift#L219-L238",
    "CuePhys/Core/Training/TrainingQuestionBank.swift#L295-L338",
    "CuePhysTests/SeparationAngleAtlasTests.swift#L193-L205",
    "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L37",
    "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L41",
    "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L101-L113",
    "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L325",
    "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L373-L376",
    "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L455-L462",
    "CuePhys/Features/AngleTraining/ViewModels/GeometricAngleViewModel.swift#L62-L65",
    "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L36-L38",
    "CuePhys/Features/AngleTraining/AngleUsageLimiter.swift#L4-L12",
    "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L101-L110",
    "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L193-L195"
  ],
  "claims": [
    {
      "key": "V05.grid",
      "kind": "实现",
      "value": "生成角参与摆位，实际角用有效瞄准点重算",
      "conditions": "网格题解码",
      "exceptions": [
        "旧题筛选缺少生成角时回退实际角"
      ],
      "sources": [
        "CuePhys/Core/Training/TrainingGridBank.swift#L100-L128",
        "CuePhys/Core/Training/TrainingQuestionBank.swift#L60-L61",
        "CuePhys/Core/Training/TrainingQuestionBank.swift#L83-L94"
      ]
    },
    {
      "key": "V05.formula",
      "kind": "实现",
      "value": "取进球方向与母球到假想球方向夹角，单位为度",
      "conditions": "桌面水平投影",
      "exceptions": [
        "向量过短返回零，结果封顶九十度"
      ],
      "sources": [
        "CuePhys/Core/Scene/AngleSceneCalculator.swift#L10-L22",
        "CuePhys/Core/Scene/AngleSceneCalculator.swift#L32-L51",
        "CuePhys/Core/Scene/AngleSceneCalculator.swift#L756-L780"
      ]
    },
    {
      "key": "V05.error",
      "kind": "实现",
      "value": "绝对误差与有符号误差分别记录",
      "conditions": "场景角度题获准提交",
      "exceptions": [
        "重复提交或超出范围不进入记录"
      ],
      "sources": [
        "CuePhys/Features/AngleTraining/ViewModels/AimingQuizViewModel.swift#L219-L238"
      ]
    },
    {
      "key": "V05.pot",
      "kind": "实现",
      "value": "准度直进判定检查终局和碰撞事件",
      "conditions": "固定击点正式判定",
      "exceptions": [
        "搜索停止状态不能代替终局"
      ],
      "sources": [
        "CuePhys/Core/Training/TrainingQuestionBank.swift#L295-L338"
      ]
    },
    {
      "key": "V05.sample",
      "kind": "原件",
      "value": "十五度基准球形检查切角与球心距离",
      "conditions": "分离角图集测试设置",
      "exceptions": [
        "未执行本次测试"
      ],
      "sources": [
        "CuePhysTests/SeparationAngleAtlasTests.swift#L193-L205"
      ]
    },
    {
      "key": "V05.plus",
      "kind": "实测",
      "value": "几何角度预测输入 48°、实际 47.6°，同屏结果卡误差 0°，作答行及平均误差 0.4°。",
      "conditions": "1412 英文模拟器，固定角度",
      "exceptions": [
        "设置返回后结果链接消失，保留作答行。未判定产品预期。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L37",
        "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L41",
        "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L101-L113",
        "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L325",
        "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L373-L376",
        "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L455-L462",
        "CuePhys/Features/AngleTraining/ViewModels/GeometricAngleViewModel.swift#L62-L65"
      ]
    },
    {
      "key": "V05.focus",
      "kind": "实测",
      "value": "预测剩余从 20 到 19，练习设置另显示每天 5 题。返回时结果卡清空，最近作答仍有 1 条、平均误差 0.4°。再次打开输入为空，取消后仍余 19。",
      "conditions": "1413 英文固定题，普通身份，进入角度练习设置后直接返回",
      "exceptions": [
        "固定题不能证明随机题值发生变化。1412 要求旧链接仍在的断言未通过。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L36-L38",
        "CuePhys/Features/AngleTraining/AngleUsageLimiter.swift#L4-L12",
        "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L101-L110",
        "CuePhys/Features/AngleTraining/Views/GeometricAngleQuizView.swift#L193-L195"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

选了一个角度范围，答案却与摆球时的角度有出入，先看题目在问什么。生成角用于摆球和分档。场景估角题比较的是当前球位算出的实际角。准度练习还要看球最后怎么进袋。

## 从一道题还原球位

网格记录给出目标球、方向索引 mi 和距离样本。程序以生成时的假想球为中心，把目标球指向假想球的方向转过 mi 减 85 度，按抽到的距离放下母球。分档用这个转角的绝对值。普通题板匹配时先将生成角四舍五入，旧记录没有这个字段才用实际角。

接下来，程序按目标球和袋号重新取有效瞄准点。直接拿档位标签或画面中的袋口中心当答案，会跳过这一步。

## 用球心算切角

取桌面 X、Z 平面，长度用米。记母球中心为 C，目标球中心为 T，有效瞄准点为 P。沿 T 到 P 的单位向量 u，向后退一个球直径，得到假想球中心 G = T − 2Ru，半径 R 为 0.028575 米。

把 G − C 化成单位向量 v。将点积 u·v 限在负一到一之间，再算 arccos(u·v) × 180/π，上限为 90°。若 T 到 P 或 C 到 G 的距离不超过 0.0001 米，函数返回零。这个零也可能来自退化输入，不能直接认作直球。

## 两种练习怎样判

场景题允许输入 0 至 90 度。假设实际角 15°，填 12°，绝对误差是 3°，有符号误差是 −3°，表示估小了。已有测试取 5 号索引袋、球心距 0.60 米、切角 15°，修改瞄准点后可先核对这组断言，再查分档与旧记录回退。

准度题即使方向选对，母球落袋仍判自落。先碰库再撞目标球不算直进。目标球起初贴库时要分清初始挤压和离库后返回。正式判定缺少完整终局会报技术失败，搜索阶段提前找到路线不能代替这一杆的成绩。

## 显示误差 0° 就是完全猜对了吗

在几何角度预测里，结果卡按整度显示。实际是 47.6° 时填 48°，卡片会把实际角写成 48°，误差写成 0°。看最近作答就能看到相差 0.4°。结果卡按整度、最近作答按一位小数，这是已有的显示约定。要判断偏高还是偏低，查最近作答。

## 从角度练习返回，刚才的回答还在吗

预测页会重新出题。上题的结果卡和入口消失，回答记录保留在本轮列表里。重新打开键盘时输入为空，要先填数字才能提交。

本次普通身份答过一题，预测页剩余由 20 变为 19。点「角度练习」看到的是该项练习当天 5 题的设置。直接返回并取消输入，预测页仍余 19，已答 1 题，平均误差 0.4°。这两个页面显示不同项目的余量。
