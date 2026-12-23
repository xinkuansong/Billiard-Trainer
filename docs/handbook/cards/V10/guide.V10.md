# 官网能选英文，应用打开后会用哪种语言

```json
{
  "schema": 2,
  "id": "guide.V10",
  "volume": "V10",
  "title": "官网能选英文，应用打开后会用哪种语言",
  "summary": "官网、商店介绍和应用各自决定显示语言。看到英文宣传页时，先确认正在看的产品版本和页面，再判断下载安装后能用哪些语言。",
  "aliases": [
    "國際化",
    "简繁英",
    "球迹",
    "CueLanguage",
    "Traditional Chinese",
    "English",
    "语言怎么切换",
    "正式版有英文吗",
    "品牌绿"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Core/Localization/CueLanguage.swift#L3-L15",
    "project.yml#L39-L44",
    "CuePhys/Core/Localization/CueLanguage.swift#L25-L61",
    "website/docs/R5-CANDIDATE.md#L3-L7",
    "tasks/launch-20261110/ASC-商店与内购配置-20261211.md#L40-L49",
    "docs/design/CuePhys品牌视觉标准.md#L7-L13"
  ],
  "related": [],
  "relations": [],
  "claims": [
    {
      "key": "switch",
      "kind": "实现",
      "value": "非调试分支仅开放简中",
      "conditions": "工作区配置",
      "exceptions": [
        "调试分支开放三语"
      ],
      "sources": [
        "CuePhys/Core/Localization/CueLanguage.swift#L3-L15",
        "project.yml#L39-L44"
      ]
    },
    {
      "key": "fallback",
      "kind": "实现",
      "value": "优先有效手选再按系统顺序匹配",
      "conditions": "显示语言",
      "exceptions": [
        "英语回退需要已启用"
      ],
      "sources": [
        "CuePhys/Core/Localization/CueLanguage.swift#L25-L61"
      ]
    },
    {
      "key": "web",
      "kind": "原件",
      "value": "官网提供三语入口",
      "conditions": "R5 发布记录",
      "exceptions": [
        "法律原文仍为简中"
      ],
      "sources": [
        "website/docs/R5-CANDIDATE.md#L3-L7"
      ]
    },
    {
      "key": "store",
      "kind": "待核",
      "value": "六组候选需按设备与语言验收",
      "conditions": "本地商店准备",
      "exceptions": [
        "实际展示待核"
      ],
      "sources": [
        "tasks/launch-20261110/ASC-商店与内购配置-20261211.md#L40-L49"
      ]
    },
    {
      "key": "brand",
      "kind": "决定",
      "value": "品牌色按展示场景区分",
      "conditions": "已确认视觉",
      "exceptions": [
        "局部换背景保持交互"
      ],
      "sources": [
        "docs/design/CuePhys品牌视觉标准.md#L7-L13"
      ]
    }
  ]
}
```

官网、商店介绍和应用各自决定显示语言。看到英文宣传页时，先确认正在看的产品版本和页面，再判断下载安装后能用哪些语言。

## 应用怎样选择文字

当前工作区的调试版允许简体中文、繁體中文和 English。非调试分支只启用简中，Release 工程配置还排除了多类试点翻译资源。现有代码能解释候选包的预期行为，最终发给用户的包仍要单独检查。

手选语言已经启用时，应用优先采用它。否则按系统偏好顺序查找支持的语言。中文标签先看明确的简繁标记，缺少标记时再看台湾、香港、澳门等地区。没有可用匹配时，英语已启用才会优先回退英语。例如系统只偏好法语，三语调试版会选英语，当前非调试分支会选简中。语言只管显示，别用它改训练单位、时区或地区。

## 官网和商店各查一遍

官网 R5 默认简中，另有繁中和英语入口。即使从英文页面进入，发布记录里的三份法律文件仍沿用简中原文。商店主要语言、各店区实际展示和宣传截图继承情况另有待办。三语各分手机和平板，本地共六组候选，不能据此宣称用户已经看得到。

## 改一张海报时

先核台球术语和真实动作，再对照画面中的系统文字、课程标题及购买权益。商店海报用品牌绿 #1A6B3C，应用深色模式用 #25A25A，Pro 可用香槟金突出标志和按钮。只换背景时保留操作和排版。

准备开放新语言前，用正式候选新装走完引导、权限提示、训练、教学和购买，再测手选后重启与恢复跟随系统。逐项记录仍显示中文的内容，确保购买前的语言说明与实际一致。
