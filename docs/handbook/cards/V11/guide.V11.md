# 怎样证明一次修复真的解决了问题

```json
{
  "schema": 2,
  "id": "guide.V11",
  "volume": "V11",
  "title": "怎样证明一次修复真的解决了问题",
  "summary": "报问题时，写下设备、系统、应用构建、语言、进入路径和最后一次操作。保留当时看到的画面与预期结果。复验时用同一条件重走，才能区分问题已解决、换了环境和根本没走到出错步骤。",
  "aliases": [
    "质量验收",
    "品質驗收",
    "球迹",
    "VoiceOver",
    "Regression",
    "新装和升级",
    "为什么测试通过还截字",
    "原机复验",
    "性能"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "tasks/i18n-20261213/current/WAVE572.md#L5-L11",
    "tasks/i18n-20261213/current/WAVE572.md#L13-L22",
    "tasks/i18n-20261213/current/STATUS.md#L1-L5",
    "tasks/test-plans/TP-P8-CuePhys-1.0.md#L18-L23",
    "tasks/test-plans/TP-P8-CuePhys-1.0.md#L36-L48",
    "tasks/performance-control/LAUNCH-60-20261219.md#L3-L9",
    "tasks/i18n-20261213/current/WAVE572-RETEST.md#L3-L11"
  ],
  "related": [],
  "relations": [],
  "claims": [
    {
      "key": "fail",
      "kind": "实测",
      "value": "三项在清空确认框中断",
      "conditions": "指定模拟器首轮",
      "exceptions": [
        "后续历史未执行"
      ],
      "sources": [
        "tasks/i18n-20261213/current/WAVE572.md#L5-L11"
      ]
    },
    {
      "key": "retest",
      "kind": "实测",
      "value": "12 项定向复测全部通过，三语均已通过清空取消并走到扎杆与跳球历史。",
      "conditions": "ZDIV · iPhone 16 模拟器 · iOS 26.2",
      "exceptions": [
        "限定本批 12 项。不能与首轮相加或推为全量同包通过。"
      ],
      "sources": [
        "tasks/i18n-20261213/current/WAVE572-RETEST.md#L3-L11"
      ]
    },
    {
      "key": "visual",
      "kind": "实测",
      "value": "三语统计选择页已复拍，英文长项在选择页和选中后均可读。",
      "conditions": "ZDIV 展开、ZDIW 选中 · iPhone 16 模拟器 · iOS 26.2",
      "exceptions": [
        "控件树不能证明读屏效果"
      ],
      "sources": [
        "tasks/i18n-20261213/current/WAVE572.md#L13-L22",
        "tasks/i18n-20261213/current/STATUS.md#L1-L5",
        "tasks/i18n-20261213/current/WAVE572-RETEST.md#L3-L11"
      ]
    },
    {
      "key": "upgrade",
      "kind": "原件",
      "value": "候选计划要求分别记录新装和覆盖升级。",
      "conditions": "验收方法，未取得本次候选实测",
      "exceptions": [
        "首启引导通过不能代替升级验证。实际记录另看 T01 与 R13。"
      ],
      "sources": [
        "tasks/test-plans/TP-P8-CuePhys-1.0.md#L18-L23",
        "tasks/test-plans/TP-P8-CuePhys-1.0.md#L36-L48"
      ]
    },
    {
      "key": "fps",
      "kind": "实测",
      "value": "旧版普通滚球段接近六十帧",
      "conditions": "六十帧档长局",
      "exceptions": [
        "不代表其他交互"
      ],
      "sources": [
        "tasks/performance-control/LAUNCH-60-20261219.md#L3-L9"
      ]
    }
  ]
}
```

报问题时，写下设备、系统、应用构建、语言、进入路径和最后一次操作。保留当时看到的画面与预期结果。复验时用同一条件重走，才能区分问题已解决、换了环境和根本没走到出错步骤。

## 看一次真实的中断

12 月 20 日的 iPhone 16 模拟器三语回归执行了 26 项，23 项通过。三项停在清空确认框。这个窗口允许点外侧关闭，用例却一直等待独立取消行。后面的扎杆和跳球历史没有走到，不能推断历史功能失效，也不能勾选通过。

复测要检查取消后弹窗消失、球数不变、仍能击球，再走到历史。另一个问题更容易漏掉，英文统计分组在控件树里标签完整，画面里末词却被截断。改成可换行列表后，必须查看展开和选中两种状态的画面。

12 月 21 日在相同机型和系统的受管模拟器上，修复版 ZDIV 的 12 项定向复测全部通过。三语均进入扎杆和跳球历史。分组展开后文字完整，但选中截图里有 36 点被底栏遮住。ZDIW 只改测试取景，三个统计用例复跑通过，补拍原图里三语选中标题均可读。首轮 23/26 保留在旧版记录中。本次没有把首轮和复测拼成一次完整通过。真机读屏仍需另听发音并核对焦点顺序。

## 新装和覆盖升级分别留证

新装从飞行模式开始，跳过介绍和资料，以游客身份进入训练，切遍各页后冷启动。另走完整引导。覆盖升级先备份并取得安装许可，升级后逐项比对记录、语言、头像、旧购买和登录连续性。用断网编辑、恢复网络、重复同步与换号检查记录是否丢失、重复或串入其他账号。

## 长局表现怎样比较

手机和平板分别用三十、六十帧档连续训练二十分钟，记录热态、掉帧、功耗与内存回落。旧构建普通滚球段接近六十帧的结果只适用于该片段。拖瞄、回放和首次进桌另测，保留画质与逐笔求解。

验收表按设备和构建追加结果，附上旧失败、修复内容、原机复验和本人确认。候选计划中的空栏保持未测，不能拿另一台设备的成功覆盖。
