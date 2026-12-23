# 一份候选包能证明哪些发布条件

```json
{
  "schema": 2,
  "id": "trace.identity",
  "volume": "V12",
  "title": "一份候选包能证明哪些发布条件",
  "summary": "先记录检查的是应用目录还是导出的 IPA，以及是否开启分发检查。普通身份校验与分发校验覆盖范围不同，脚本也没有提供商店审核结论。",
  "aliases": [
    "verify_release_identity",
    "IPA",
    "分发签名",
    "LiveActivity",
    "描述文件"
  ],
  "state": "已核",
  "scope": "WORK",
  "sources": [
    "scripts/verify_release_identity.py#L111-L143",
    "scripts/verify_release_identity.py#L84-L94",
    "scripts/verify_release_identity.py#L20-L45",
    "scripts/verify_release_identity.py#L48-L72",
    "scripts/verify_release_identity.py#L84-L108",
    "scripts/verify_release_identity.py#L75-L82",
    "scripts/verify_release_identity.py#L93-L104",
    "scripts/verify_release_identity.py#L129-L143",
    "scripts/test_verify_release_identity.py#L60-L85"
  ],
  "claims": [
    {
      "key": "identity.input",
      "kind": "实现",
      "value": "两个输入参数互斥，IPA 成员名按 POSIX 路径检查，拒绝绝对路径和上级目录分量，Payload 直属的 *.app 必须恰有一个",
      "conditions": "命令行选择输入",
      "exceptions": [
        "应用目录直接进入 inspect"
      ],
      "sources": [
        "scripts/verify_release_identity.py#L111-L143",
        "scripts/verify_release_identity.py#L84-L94"
      ]
    },
    {
      "key": "identity.binary",
      "kind": "实现",
      "value": "主应用与唯一扩展分别核签、读取权限及描述文件，检查团队与到期日",
      "conditions": "包内身份校验",
      "exceptions": [
        "描述文件允许匹配前缀的末尾通配符，实际签名须精确"
      ],
      "sources": [
        "scripts/verify_release_identity.py#L20-L45",
        "scripts/verify_release_identity.py#L48-L72",
        "scripts/verify_release_identity.py#L84-L108"
      ]
    },
    {
      "key": "identity.distribution",
      "kind": "实现",
      "value": "额外分发检查要求签名及描述文件均明确关闭调试权限",
      "conditions": "启用 --require-distribution",
      "exceptions": [
        "含设备列表或标为全设备分发也会失败"
      ],
      "sources": [
        "scripts/verify_release_identity.py#L75-L82",
        "scripts/verify_release_identity.py#L93-L104",
        "scripts/verify_release_identity.py#L129-L143",
        "scripts/test_verify_release_identity.py#L60-L85"
      ]
    }
  ],
  "related": [
    "guide.V12"
  ],
  "relations": [
    {
      "type": "see_also",
      "to": "guide.V12",
      "evidence": "scripts/verify_release_identity.py#L111-L143"
    }
  ]
}
```

先记录检查的是应用目录还是导出的 IPA，以及是否开启分发检查。普通身份校验与分发校验覆盖范围不同，脚本也没有提供商店审核结论。

## 先确认证据指向哪个包

建议为每份候选保存文件摘要、版本和构建号、检查参数及原始输出，归档目录与重新签名后的导出包分开登记。verify_release_identity.py 第 111 行先拒绝绝对路径或含上级目录的成员，再解压并按归档记录恢复非零的低九位权限。Payload 下发现两个应用时会在核签前停止。命令行捕获部分结构异常后只报无法检查候选包，排查时先看归档层级。

## 从错误定位到具体二进制

第 87 行要求 PlugIns 直属的 *.appex 恰有一个。配置检查覆盖主应用版本字段是否非空、微信回调配置和扩展标识等。随后分别严格核验主应用和扩展的签名，读取签名权限与内嵌描述文件。团队、应用标识、有效期逐个核对。主应用还查 Apple 登录和关联域权限。签名及描述文件错误会带二进制名称前缀。配置错误没有统一的二进制前缀。

## 为什么普通检查通过仍需看分发选项

第 101 行只在显式要求时追加分发检查。签名或描述文件任一侧缺少 get-task-allow 都不能代替明确的 false。test_verify_release_identity.py 第 60 行覆盖缺字段与限定设备等反例。第 70 行的 IPA 用例在单应用样例中替换了内部 inspect，适合查归档结构与参数传递，无法证明真实签名通过。

复核时把 ok、errors、退出码和包摘要一起保留。仅有版本号不能证明包字节相同。此处只核对脚本逻辑，未检查任何实际候选包或商店状态。
