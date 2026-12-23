# 官网已更新，哪些地区能下载和获得支持

```json
{
  "schema": 2,
  "id": "guide.V12",
  "volume": "V12",
  "title": "官网已更新，哪些地区能下载和获得支持",
  "summary": "看到三语官网，只能确认网站提供了相关介绍。判断某地是否可以买到应用，要分别查网站发布记录、服务部署、商店放行与当地下载结果。",
  "aliases": [
    "官网",
    "官網",
    "球迹",
    "Support",
    "App Store",
    "R5",
    "哪里下载",
    "发布了吗",
    "客服",
    "回滚",
    "地区暂缓"
  ],
  "state": "待核",
  "scope": "WORK",
  "sources": [
    "website/docs/R5-CANDIDATE.md#L3-L10",
    "website/docs/R5-CANDIDATE.md#L12-L14",
    "tasks/launch-20261110/2027-01-01/AUDIT.md#L15-L18",
    "tasks/launch-20261110/2027-01-01/README.md#L61-L64",
    "tasks/launch-20261110/ASC-商店与内购配置-20261211.md#L3-L12",
    "tasks/launch-20261110/international-privacy-20261219/CURRENT.md#L3-L13",
    "tasks/test-plans/TP-P8-CuePhys-1.0.md#L31-L32",
    "tasks/test-plans/TP-P8-CuePhys-1.0.md#L39-L40",
    "tasks/launch-20261110/2027-01-01/README.md#L74-L76"
  ],
  "related": [],
  "relations": [],
  "claims": [
    {
      "key": "web",
      "kind": "原件",
      "value": "官网已切换 R5，默认构建仍为 R4",
      "conditions": "十二月二十日发布回执",
      "exceptions": [
        "真机浏览器为上线前同版"
      ],
      "sources": [
        "website/docs/R5-CANDIDATE.md#L3-L10",
        "website/docs/R5-CANDIDATE.md#L12-L14"
      ]
    },
    {
      "key": "service",
      "kind": "原件",
      "value": "后端本地测试与部署分别核对",
      "conditions": "本地审计",
      "exceptions": [
        "现服版本待核"
      ],
      "sources": [
        "tasks/launch-20261110/2027-01-01/AUDIT.md#L15-L18",
        "tasks/launch-20261110/2027-01-01/README.md#L61-L64"
      ]
    },
    {
      "key": "store",
      "kind": "决定",
      "value": "后台恢复需要稳定和用户明确要求",
      "conditions": "商店暂停期间",
      "exceptions": [
        "历史快照不能当现状"
      ],
      "sources": [
        "tasks/launch-20261110/ASC-商店与内购配置-20261211.md#L3-L12"
      ]
    },
    {
      "key": "market",
      "kind": "原件",
      "value": "六地建议暂缓，二十一地依据不足，其余仍待确认",
      "conditions": "十二月十九日底稿",
      "exceptions": [
        "未形成批准名单"
      ],
      "sources": [
        "tasks/launch-20261110/international-privacy-20261219/CURRENT.md#L3-L13"
      ]
    },
    {
      "key": "support",
      "kind": "待核",
      "value": "海外链路和匿名支持需分别演练",
      "conditions": "候选运维计划",
      "exceptions": [
        "未证明当地下载成功"
      ],
      "sources": [
        "tasks/test-plans/TP-P8-CuePhys-1.0.md#L31-L32",
        "tasks/test-plans/TP-P8-CuePhys-1.0.md#L39-L40",
        "tasks/launch-20261110/2027-01-01/README.md#L74-L76"
      ]
    }
  ]
}
```

看到三语官网，只能确认网站提供了相关介绍。判断某地是否可以买到应用，要分别查网站发布记录、服务部署、商店放行与当地下载结果。

## 先分清三个版本

12 月 20 日的官网回执记录已切换 R5，文末保留的未部署说明属于上线前快照。默认构建仍生成 R4，维护时要选 R5 的发布及检查命令。此次检查覆盖公网地址和视频分段请求，真机 Safari 证据来自上线前同版。网站切换没有重启应用服务。

后端本地测试通过，仍须核生产版本、配置、登录与同步回执。客户端工程的版本号也不能证明商店接收了哪个包。商店后台已暂停，待用户确认首发范围稳定并明确要求恢复后，再核候选构建和已保存资料。这里没有正式放行或付款成功结论。

## 看地区名单时先看日期

十二月十九日的工作底稿把一百七十五个市场分成三组。六个建议暂缓，二十一个依据不足，其余一百四十八个仍需逐项确认。该版没有正式批准名单，也未查实整款应用在某地一律禁发。关闭训练云同步后仍可能处理账号与头像，不能因此跳过当地数据流核对。

## 下载失败或买后未开通

先记录店区、设备语言、网络环境、时间和报错。区分进不了商店、无法登录、付款后权益未出现。支持人员可先从未登录状态打开支持和隐私入口，用合成请求演练纠错、删除与交易争议，工单只留必要的脱敏信息。海外可用性要在当地网络核实。

遇到站点故障，先核当前版本、旧版完整性与回退预检，再按授权切换并复查公网、视频和登录回跳。若问题来自服务或账号数据，另查部署和备份恢复证据，不能靠回退网页解决。
