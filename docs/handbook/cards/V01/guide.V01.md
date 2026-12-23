# 从走位困局看懂 CuePhys 的首版取舍

```json
{
  "schema": 2,
  "id": "guide.V01",
  "volume": "V01",
  "title": "从走位困局看懂 CuePhys 的首版取舍",
  "summary": "CuePhys 主要给经常打球、却总在下一杆失去机会的人用。一个典型问题是，眼前的球能打进，母球停下后却够不到下一条好线路。练习的起点可以很小，先学会在出杆前说清楚自己想留下什么球。",
  "aliases": [
    "球迹",
    "球跡",
    "CuePhys",
    "台球训练",
    "撞球訓練",
    "Billiards training",
    "学练记",
    "适合谁",
    "什么时候上线",
    "首发延期",
    "120帧"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "docs/01-产品愿景与定位.md#L1-L5",
    "docs/01-产品愿景与定位.md#L24-L40",
    "CuePhys/App/MainTabView.swift#L13-L77",
    "CuePhys/Resources/Drills/positioning/drill_c042.json#L16-L22",
    "docs/design/CuePhys品牌视觉标准.md#L44-L50",
    "docs/00-讨论记录.md#L109-L111",
    "docs/00-讨论记录.md#L117-L119",
    "tasks/launch-20261110/2027-01-01/README.md#L14-L17",
    "docs/00-讨论记录.md#L49-L51",
    "CuePhys/Data/Services/UserPreferences.swift#L81-L87",
    "CuePhys/Data/Services/UserPreferences.swift#L213-L221",
    "docs/00-讨论记录.md#L45-L47",
    "tasks/launch-20261110/2027-01-01/README.md#L3-L6",
    "tasks/launch-20261110/2027-01-01/README.md#L10-L10",
    "tasks/launch-20261110/2027-01-01/README.md#L16-L17",
    "tasks/launch-20261110/2027-01-01/README.md#L78-L80",
    "tasks/launch-20261110/2027-01-01/README.md#L85-L86"
  ],
  "claims": [
    {
      "key": "V01.purpose",
      "kind": "原件",
      "value": "首版主要面向经常打球却卡在瓶颈的爱好者",
      "conditions": "以学、练、记组织训练",
      "exceptions": [
        "机构与硬件属于远期选项"
      ],
      "sources": [
        "docs/01-产品愿景与定位.md#L1-L5",
        "docs/01-产品愿景与定位.md#L24-L40",
        "CuePhys/App/MainTabView.swift#L13-L77",
        "CuePhys/Resources/Drills/positioning/drill_c042.json#L16-L22"
      ]
    },
    {
      "key": "V01.visual",
      "kind": "决定",
      "value": "五个栏目保留原有布局和背景",
      "conditions": "十二月二十日视觉定案",
      "exceptions": [
        "试验光影方案不接入"
      ],
      "sources": [
        "docs/design/CuePhys品牌视觉标准.md#L44-L50"
      ]
    },
    {
      "key": "V01.offer",
      "kind": "决定",
      "value": "首版付费商品选一次性永久会员，暂缓手机号登录",
      "conditions": "首版产品安排",
      "exceptions": [
        "不代表真实交易已经验收"
      ],
      "sources": [
        "docs/00-讨论记录.md#L109-L111",
        "docs/00-讨论记录.md#L117-L119",
        "tasks/launch-20261110/2027-01-01/README.md#L14-L17"
      ]
    },
    {
      "key": "V01.refresh",
      "kind": "实现",
      "value": "旧一百二十帧偏好按六十帧生效",
      "conditions": "读取首发球桌设置时",
      "exceptions": [
        "用户主动选择可用档才写新值"
      ],
      "sources": [
        "docs/00-讨论记录.md#L49-L51",
        "CuePhys/Data/Services/UserPreferences.swift#L81-L87",
        "CuePhys/Data/Services/UserPreferences.swift#L213-L221"
      ]
    },
    {
      "key": "V01.timing",
      "kind": "决定",
      "value": "元旦全球同步是目标，地区可单独暂缓",
      "conditions": "十二月十九日首发计划",
      "exceptions": [
        "共同路径阻塞时整体停止，需另行放行"
      ],
      "sources": [
        "docs/00-讨论记录.md#L45-L47",
        "tasks/launch-20261110/2027-01-01/README.md#L3-L6",
        "tasks/launch-20261110/2027-01-01/README.md#L10-L10",
        "tasks/launch-20261110/2027-01-01/README.md#L16-L17",
        "tasks/launch-20261110/2027-01-01/README.md#L78-L80",
        "tasks/launch-20261110/2027-01-01/README.md#L85-L86"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

CuePhys 主要给经常打球、却总在下一杆失去机会的人用。一个典型问题是，眼前的球能打进，母球停下后却够不到下一条好线路。练习的起点可以很小，先学会在出杆前说清楚自己想留下什么球。

## 用一组蛇彩理解学、练、记

在动作库找到初级蛇彩。先看 2 号往哪个袋打，再想打进 1 号后母球该停在哪儿。练两次，哪怕两次都打进，也比较一下哪次更方便继续叫 3 号。再把同样的判断放进五球连续练习。

想系统安排训练，可以从「训练」进入。想单独磨一项判断，可以去「练习」。结束后到「记录」找当天的训练，下一次带着上次最难的一杆回来。这也是选课的一个办法，先弄清自己在哪一步失去选择，再决定重练什么。

旧资料把产品称为训练记录工具，后来明确把教学、交互练习和记录放在一起。正式名称用 CuePhys。旧愿景还提到培训机构和硬件合作，那些方向没有首版交付承诺。

## 哪些决定已经落下

五个栏目的原有布局和深浅色背景保留。看见周卡滚动光影的设计稿，不必在正式界面里寻找开关。首版付费方案只安排一次性永久会员，游客可以继续练习，手机号登录暂缓。实际购买和恢复还要看对应版本的交易验证。

球桌默认 60 帧，可选 30 帧。以前选过 120 帧，当前读取时按 60 帧运行，原偏好仍在。高刷持续表现和新桌型探索都可后移。核查时区分保存值、当前可选项和设备实际显示帧率。

## 怎样读首发日期

十二月十九日的计划把 2027 年元旦设为公开上线目标。地区初筛和三语准备都不能直接当作最终可用清单。若只有某个市场条件未齐，可单独推迟当地应用和内购。若共同路径出现数据丢失、购买后未开通或错误教学结果，就要停下来解决。未验证的事项也不能降为小瑕疵。判断能否上线，要核对同一候选版本的证据、地区决定和最终授权。
