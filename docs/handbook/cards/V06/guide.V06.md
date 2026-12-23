# 换一声碰球音，哪些地方会跟着变

```json
{
  "schema": 2,
  "id": "guide.V06",
  "volume": "V06",
  "title": "换一声碰球音，哪些地方会跟着变",
  "summary": "台面两球相撞和袋里的球互撞，用的是同一个 sfx_ball_hit.caf。想把台面那一声调短，袋内碰撞也会跟着变。球撞到袋内衬时听见的另一声来自 sfx_pocket.caf。",
  "aliases": [
    "擊球音效",
    "碰球声",
    "ShotSoundBank",
    "Ball hit",
    "sfx_ball_hit",
    "袋内球",
    "为什么换了声音没变",
    "试听覆盖",
    "音效授权"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "CuePhys/Core/Audio/ShotSound.swift#L26-L36",
    "CuePhys/Core/Audio/ShotAudioScheduler.swift#L41-L53",
    "CuePhys/Core/Audio/ShotAudioScheduler.swift#L64-L79",
    "CuePhys/Resources/Audio/CREDITS.md#L145-L147",
    "CuePhys/Core/Audio/ShotSoundBank.swift#L292-L341",
    "CuePhys/Core/Audio/ShotSoundBank.swift#L194-L196",
    "CuePhys/Core/Audio/ShotSoundBank.swift#L165-L168",
    "project.yml#L141-L143",
    "CuePhys.xcodeproj/project.pbxproj#L221-L221",
    "CuePhys.xcodeproj/project.pbxproj#L2137",
    "CuePhys.xcodeproj/project.pbxproj#L4813",
    "CuePhys/Resources/Audio/CREDITS.md#L23-L30",
    "CuePhys/Resources/Audio/CREDITS.md#L137-L149",
    "CuePhys/Resources/Audio/CREDITS.md#L78-L91",
    "docs/00-讨论记录.md#L113-L115",
    "CuePhys/Resources/Audio/CREDITS.md#L49-L60",
    "CuePhys/Resources/Audio/CREDITS.md#L91-L91"
  ],
  "claims": [
    {
      "key": "V06.event",
      "kind": "实现",
      "value": "台面球碰球与袋内球碰撞共用声音文件",
      "conditions": "回放音效开启",
      "exceptions": [
        "袋内衬声单独处理"
      ],
      "sources": [
        "CuePhys/Core/Audio/ShotSound.swift#L26-L36",
        "CuePhys/Core/Audio/ShotAudioScheduler.swift#L41-L53",
        "CuePhys/Core/Audio/ShotAudioScheduler.swift#L64-L79",
        "CuePhys/Resources/Audio/CREDITS.md#L145-L147"
      ]
    },
    {
      "key": "V06.lookup",
      "kind": "实现",
      "value": "先找单文件，再考虑带编号样本",
      "conditions": "按事件前缀加载",
      "exceptions": [
        "调试试听目录可覆盖包内同名文件"
      ],
      "sources": [
        "CuePhys/Core/Audio/ShotSoundBank.swift#L292-L341",
        "CuePhys/Core/Audio/ShotSoundBank.swift#L194-L196",
        "CuePhys/Core/Audio/ShotSoundBank.swift#L165-L168"
      ]
    },
    {
      "key": "V06.bundle",
      "kind": "原件",
      "value": "工程把音效文件夹列为打包资源",
      "conditions": "工程生成配置与工程引用对应",
      "exceptions": [
        "未检查本次安装包"
      ],
      "sources": [
        "project.yml#L141-L143",
        "CuePhys.xcodeproj/project.pbxproj#L221-L221",
        "CuePhys.xcodeproj/project.pbxproj#L2137",
        "CuePhys.xcodeproj/project.pbxproj#L4813"
      ]
    },
    {
      "key": "V06.edit",
      "kind": "原件",
      "value": "十二月版本对碰球尾声做四十至一百二十五毫秒淡出",
      "conditions": "沿用十月来源",
      "exceptions": [
        "不能据此确定杂音成因"
      ],
      "sources": [
        "CuePhys/Resources/Audio/CREDITS.md#L23-L30",
        "CuePhys/Resources/Audio/CREDITS.md#L137-L149",
        "CuePhys/Resources/Audio/CREDITS.md#L78-L91"
      ]
    },
    {
      "key": "V06.rights",
      "kind": "决定",
      "value": "首发沿用声音，来源仍按逐项记录",
      "conditions": "当前采用素材",
      "exceptions": [
        "推荐来源不证明已用文件的许可"
      ],
      "sources": [
        "docs/00-讨论记录.md#L113-L115",
        "CuePhys/Resources/Audio/CREDITS.md#L49-L60",
        "CuePhys/Resources/Audio/CREDITS.md#L91-L91"
      ]
    }
  ],
  "related": [],
  "relations": []
}
```

台面两球相撞和袋里的球互撞，用的是同一个 sfx_ball_hit.caf。想把台面那一声调短，袋内碰撞也会跟着变。球撞到袋内衬时听见的另一声来自 sfx_pocket.caf。

## 听不到变化时按什么顺序查

先打开音效，用同一杆回放比较。回放按事件时间安排声音，旧事件中的球碰球还会取相对速度在碰撞法线上的分量。拿一杆轻碰和一杆大力撞球比较，很难判断差异来自录音还是击球。

调试版本若开启本地试听，会先找试听目录里的同名 CAF。没有该文件才查包内 Audio 和资源根目录。方向条、力度条操作声另取包内 WAV，因此听见操作声更新，不能证明碰球声也换了。

还有一个常见原因。加载器找到无编号的单样本就选它，找不到才尝试后缀 _1 至 _6。保留旧单样本、只添一批新编号，仍会听见旧声。若文件存在但解码失败，也不会自动改选整组编号。没有可用样本时该事件会静音。

## 如何验证一次替换

先保存原件和处理参数。历史说明给了 ffmpeg 切片和 afconvert 转码示例。十二月十五日登记的碰球声在 40 至 125 毫秒淡出，随后静音，保留原有时长。复查处理前后要同时听单次碰撞、连续撞球和落袋后叠加，留意尾音与下一声的衔接。

再核对工程生成配置、工程资源阶段及最终安装包中的同名文件摘要。关闭试听覆盖后用真机复听。这里只有前两项工程登记和工作区文件核对，尚不能确认安装版本或杂音成因。

## 留下可追查的来源

历史试听用了视频裁切处理的碰球素材，后续接入和淡出没有改变来源。推荐素材列表中的 CC0 不能套用在这段声音上。首发已有沿用决定，本例只解释替换影响。若以后换源，应把实际原件、许可依据、加工步骤和新摘要一起登记。
