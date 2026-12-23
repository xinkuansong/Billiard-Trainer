# 初级蛇彩怎么练，为什么同名入口有锁

```json
{
  "schema": 2,
  "id": "guide.V04",
  "volume": "V04",
  "title": "初级蛇彩怎么练，为什么同名入口有锁",
  "summary": "第一次练蛇彩，先在动作库找「初级蛇彩」。想试一杆就选试打，想安排训练量就选加入训练。动作库「初级蛇彩」单课免费，走位Ⅱ整份计划和练习栏的蛇彩专项均需 Pro。",
  "aliases": [
    "初級蛇彩",
    "Basic Snake Drill",
    "drill_c042",
    "蛇彩专项",
    "走位Ⅱ",
    "manual01",
    "manual02",
    "怎么选球形",
    "为什么蛇彩收费",
    "精讲",
    "试打",
    "接打",
    "第七路",
    "160球",
    "126球",
    "105球",
    "走位Ⅱ激活",
    "蛇彩保存",
    "初级蛇彩组序",
    "16 组 160 球",
    "蛇彩精讲图序",
    "为什么十五张图有十六组"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Resources/Drills/positioning/drill_c042.json#L2-L45",
    "CuePhys/Resources/Drills/positioning/drill_c042.json#L111-L125",
    "CuePhys/Resources/Drills/positioning/drill_c042.json#L211-L215",
    "CuePhys/Resources/Drills/positioning/drill_c042.json#L237-L247",
    "CuePhys/Resources/Drills/positioning/drill_c042.json#L300-L304",
    "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L76-L78",
    "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L122-L130",
    "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L207-L213",
    "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L248-L270",
    "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L455-L464",
    "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L659-L687",
    "CuePhys/Resources/Plans/plan_positioning2.json#L2-L8",
    "CuePhys/Resources/Plans/plan_positioning2.json#L711-L720",
    "CuePhys/Resources/Plans/plan_positioning2.json#L767-L780",
    "CuePhys/Resources/Plans/plan_positioning2.json#L842-L855",
    "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L292-L300",
    "docs/handbook-decisions/snake-access.md#L3-L5",
    "tasks/phases/P18-release-convergence.md#L267",
    "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L65-L70",
    "CuePhys/Resources/Drills/positioning/drill_c042.json#L15-L15",
    "tasks/test-plans/TP-P8-CuePhys-1.0.md#L19",
    "tasks/test-plans/TP-P8-CuePhys-1.0.md#L25",
    "docs/handbook-decisions/snake-access.md#L9",
    "tasks/test-plans/CuePhys-1.0-evidence-20261221.md#L7-L8",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L25",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L7",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L12",
    "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L24",
    "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L17-L19",
    "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L29",
    "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L18-L19",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L15",
    "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L37",
    "CuePhysTests/ActiveTrainingViewModelTests.swift#L1868-L1923"
  ],
  "claims": [
    {
      "key": "V04.lesson",
      "kind": "原件",
      "value": "初级蛇彩当前免费，先重复首杆再连打五球",
      "conditions": "课程默认用量",
      "exceptions": [
        "计划可改每轮球数"
      ],
      "sources": [
        "CuePhys/Resources/Drills/positioning/drill_c042.json#L2-L45",
        "CuePhys/Resources/Drills/positioning/drill_c042.json#L111-L125",
        "CuePhys/Resources/Drills/positioning/drill_c042.json#L211-L215",
        "CuePhys/Resources/Drills/positioning/drill_c042.json#L237-L247",
        "CuePhys/Resources/Drills/positioning/drill_c042.json#L300-L304"
      ]
    },
    {
      "key": "V04.sequence",
      "kind": "原件",
      "value": "球形一八种首杆用七个起点，第七和第八杆起点相同。球形二五杆间四次台面衔接一致。",
      "conditions": "当前两组图和序列存档",
      "exceptions": [
        "图序只说明示范内容。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-evidence-20261221.md#L7-L8"
      ]
    },
    {
      "key": "V04.entry",
      "kind": "实现",
      "value": "详情提供精讲、加入训练及试打入口",
      "conditions": "有精讲且已获准",
      "exceptions": [
        "多个试打球形先选一个"
      ],
      "sources": [
        "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L76-L78",
        "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L122-L130",
        "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L207-L213",
        "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L248-L270",
        "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L455-L464",
        "CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L659-L687"
      ]
    },
    {
      "key": "V04.plan",
      "kind": "实现",
      "value": "走位Ⅱ三处引用同一课，编排先查计划再查动作",
      "conditions": "加入今日计划时",
      "exceptions": [
        "单课免费不解锁计划"
      ],
      "sources": [
        "CuePhys/Resources/Plans/plan_positioning2.json#L2-L8",
        "CuePhys/Resources/Plans/plan_positioning2.json#L711-L720",
        "CuePhys/Resources/Plans/plan_positioning2.json#L767-L780",
        "CuePhys/Resources/Plans/plan_positioning2.json#L842-L855",
        "CuePhys/Data/Services/TodayTrainingScheduleService.swift#L292-L300"
      ]
    },
    {
      "key": "V04.access",
      "kind": "决定",
      "value": "动作库「初级蛇彩」单课免费，走位Ⅱ整份计划和练习栏的蛇彩专项均需 Pro。",
      "conditions": "1.0 权限定稿",
      "exceptions": [
        "旧任务 T-P18-29 要求单课改收费的指令已废止。"
      ],
      "sources": [
        "docs/handbook-decisions/snake-access.md#L3-L5",
        "tasks/phases/P18-release-convergence.md#L267",
        "CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L65-L70",
        "CuePhys/Resources/Drills/positioning/drill_c042.json#L15-L15",
        "CuePhys/Resources/Plans/plan_positioning2.json#L2-L8"
      ]
    },
    {
      "key": "V04.review",
      "kind": "待核",
      "value": "正式身份核计划准入与完整训练，请教练在实桌核对接打条件。",
      "conditions": "候选包与教学复核",
      "exceptions": [
        "模拟身份不证明实际订阅。"
      ],
      "sources": [
        "tasks/test-plans/TP-P8-CuePhys-1.0.md#L19",
        "tasks/test-plans/TP-P8-CuePhys-1.0.md#L25",
        "docs/handbook-decisions/snake-access.md#L9"
      ]
    },
    {
      "key": "V04.chain",
      "kind": "实测",
      "value": "八种首杆各有一条从 1 号接到 3 号的可行样例，另一球形可以连续完成五杆。",
      "conditions": "当前平面引擎，按应用坐标转换后衔接下一杆",
      "exceptions": [
        "未证明实桌架杆、成功率或最佳路线。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L25"
      ]
    },
    {
      "key": "V04.sample",
      "kind": "实测",
      "value": "普通与模拟 Pro 均可从收藏进单课试打。走位Ⅱ三次编排依次为 160、126、105 球。",
      "conditions": "界面测试与独立训练量计算分开验证",
      "exceptions": [
        "早期该组在确认框取消，另批模拟激活见后文。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L7",
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L12",
        "tasks/test-plans/CuePhys-1.0-technical-20261221.md#L24"
      ]
    },
    {
      "key": "V04.plus",
      "kind": "实测",
      "value": "普通与模拟 Pro 均能把初级蛇彩计时训练存到历史。另一组模拟 Pro 已确认激活走位Ⅱ。",
      "conditions": "1412 单课与 1411 计划，分批取证",
      "exceptions": [
        "没有练完整份计划，也未核真实会员身份。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L17-L19",
        "tasks/test-plans/CuePhys-1.0-plus-20261221.md#L29"
      ]
    },
    {
      "key": "V04.focus",
      "kind": "实测",
      "value": "两种身份的初级蛇彩单课从恢复到总结和历史详情均为前八组各 15 球、后八组各 5 球，共 16 组 160 球。",
      "conditions": "1412 初级蛇彩单课，分别用普通身份与模拟 Pro 提前结束",
      "exceptions": [
        "单课的目标量不能证明完整计划、整课完成或教练实桌结论。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-focus-20261222.md#L18-L19"
      ]
    },
    {
      "key": "V04.rates",
      "kind": "实测",
      "value": "初级蛇彩两形合计 15 个正文配图按钮，包括两个开局和 13 杆。打开图集再关闭，原按钮位置不变。",
      "conditions": "1412 正文控件树和冻结课件。两形分别实看开局与第一杆。",
      "exceptions": [
        "未实翻其余 11 个全屏页。正文次序不证明实际击球可行。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L15"
      ]
    },
    {
      "key": "V04.rated",
      "kind": "实测",
      "value": "1417 内存库逐组填完蛇彩 16 组，保存两次，成功写入回调一次。新上下文读到一条训练和一条待办，组序、成绩、目标和球形标识与日程关联均一致。",
      "conditions": "放行的隔离策略，测试中完成并填写每组数据。",
      "exceptions": [
        "未核正式身份的全程界面、实桌击球或线上同步。"
      ],
      "sources": [
        "tasks/test-plans/CuePhys-1.0-rates-20261222.md#L37",
        "CuePhysTests/ActiveTrainingViewModelTests.swift#L1868-L1923"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

第一次练蛇彩，先在动作库找「初级蛇彩」。想试一杆就选试打，想安排训练量就选加入训练。动作库「初级蛇彩」单课免费，走位Ⅱ整份计划和练习栏的蛇彩专项均需 Pro。

## 先看第二颗球

打开精讲，先看球形一的初始图，找出 2 号准备打的袋，再看打进 1 号后母球停在哪里。八张后续图给出不同首杆的示范。每次重新摆首杆，目标都是让 1 号进左侧中袋。第 7 张和第 8 张出杆图用同一起点，分别走三库、两库。对照停位，想一想下一杆怎么架杆、打哪一袋。图里只演示了第一杆。用应用的平面模型从实际停位继续打，八个示范都找到了打进 2 号、再接 3 号的例子。第七路有一个例子用到纵向打点。换个球速或停位，路线也可能变，仍需在桌上核对架杆空间。

球形二才把五杆串起来。对照初始图和五张逐杆图，前四杆每次都检查能否直接接下一颗。特别留意第 4 杆结束时，5 号还有没有顺畅打向左下角袋的角度。只数进球会漏掉这一步。

## 在桌上试，再排练习量

点试打时会再查资格。读到多个球形才会出现选择页，选中后进入摆球试打页面。若只读到一个，直接进桌。排训练时注意两个球形的单位。默认各八轮，第一种每轮重复十五球，第二种每轮连打五球。图的张数不能当作一轮要打的球数。

## 同一课为何出现三次

「走位Ⅱ·多库与蛇彩」三处引用的都是 drill_c042。三次编排中，球形一都是八轮，每轮依次打十五球、十二球、十球。球形二每轮都打五球，轮数依次是八轮、六轮、五轮。把两种球形加起来，三次分别是 16 组 160 球、14 组 126 球、13 组 105 球。发现数量变化时，先核对当次计划。

在模拟器里，普通和 Pro 两组身份从收藏回来，都能看到两个试打选项。普通用户点「解锁此计划」会到会员页。Pro 点「开始此计划」先出现激活确认。旧任务 T-P18-29 要求单课改收费的指令已废止。

## 练过单课，计划就开始了吗

普通与模拟 Pro 都从收藏进入初级蛇彩，暂停再恢复，提前结束后各能打开一条同名记录。另一次用模拟 Pro 点了计划确认，见到「编排今天」，列表显示进行中。分辨计划有没有开始，要看计划状态。

## 练到第九组，为什么每组从 15 球变成 5 球

默认第九组切到第二种球形。前八组共 120 球，后八组共 40 球。普通用户和模拟 Pro 的单课记录都能从恢复、总结一路核到历史详情，合计 16 组 160 球。这是排定的目标量。

## 为什么有十五张配图，却要练十六组

两种球形各有一张开局图，逐杆图一共十三张。看图时按球形和杆号找示范，训练时按八组加八组记成绩。图集关闭后正文仍在原位置。打开训练中的精讲再返回、收起训练再继续，是另外两种操作。

## 同一课连续点保存，会多一条记录吗

在独立的内存库中，把 16 组逐组填完，连续调用两次保存，只写入一次。重新读取后仍是一条训练，前八组和后八组对应的两个球形、每组成绩、组号和日程都能对上。这个测试没有操作真实账号。

## 仍待复核

补两形剩余 11 页全屏图，按正式身份核计划、连续训练及同版实际完成。实桌由教练看架杆空间、接打和容错。
