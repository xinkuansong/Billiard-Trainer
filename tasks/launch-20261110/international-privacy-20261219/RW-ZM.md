# 卢旺达与赞比亚 · 沿用上海服务的申请准备

2026-12-19 · 内部核对稿 · [10 条数据流及架构图](DATA-FLOWS.md) · [发行决定表](markets.tsv)

**两地继续建议暂缓。** 卢旺达有明确的境外存储申请程序，优先核能否保留上海机房。赞比亚先核普通数据能否落入获准类别，再决定是否走申请。两地还要解决未成年人问题。未查询任何私人登记账户、代签、提交申请或联系机构。下文列的材料均需对照本公司实际订单和最新表格。

## 卢旺达 RW

1. 对当地个人数据处理先核[适用范围](https://dpo.gov.rw/dpp-law/general-provisions)。适用时，境外主体按[监管机关代表指南](https://dpo.gov.rw/fileadmin/DPO/ComplianceTools/Representative-Designation-Guide.pdf#page=3)书面指定当地代表。另核数据保护官安排，二者职责分开。
2. 用[官方登记材料](https://dpo.gov.rw/compliance-tools/registration-and-authorization)分别核控制者登记、境外存储及向境外第三方传输。按[第 48–50 条](https://dpo.gov.rw/dpp-law/sharing-transferstorage-and-retention-of-personal-data)，上海持久化需有效登记证书明确授权。对第三方另核传输依据、书面合同与表格所列申请要求，分清本人提交、委托云商、第三方访问。不能仅凭用户同意替代存储授权。
3. [儿童数据指引第 8 页](https://dpo.gov.rw/fileadmin/DPO/Guidance/DataSubjects/Guidelines-On-Children-Personal-Data-Protection.pdf#page=8)涉及已知未满 16 岁时的监护人同意和例外。14–17 岁选项无法识别 14–15 岁，生日又可选填。若用户生日已表明未满 16 岁，不可忽视该信息。需核适用依据、合理年龄判断、家长授权及撤回，普通训练不预设适用紧急救助例外。覆盖游客联网、账号、统计和客服。

| 官方材料 | 本地可复用内容 | 未能确认的材料 |
|---|---|---|
| [控制者登记表](https://dpo.gov.rw/fileadmin/DPO/ComplianceTools/Data-Controller-Registration-Form.pdf)第 1–6 节 | 下列英文事实段、数据流 01–10、处理目的及风险表 | 登记号码、正式地址、签字人、当地代表、保护官、主体全部业务范围、各目的适法依据、敏感分类与已签合同 |
| [境外存储申请](https://dpo.gov.rw/fileadmin/DPO/ComplianceTools/Application%20Form%20for%20Outside%20Data%20STORE%20V4F.pdf)第 4–5 节及附件 | 上海主库、独立账本及大陆异机备份，见架构图。云端与公司自管分列 | 致 NCSA 首席执行官的正式函、托管协议、确认后的存储架构、境外托管影响评估、主备与快照地址、分包及目的地法律分析 |
| [境外传输申请](https://dpo.gov.rw/fileadmin/DPO/ComplianceTools/Application%20Form%20for%20Outside%20Data%20Transfer%20V4F.pdf)第 4–5 节及附件 | 按触发区分持续、定时和用户主动发起，按接收方拆分路径 | 正式函、每个适用接收方的传输合同、传输影响评估、定稿数据流图、对方实体及所在国、权限期间和再委托情况 |

## 赞比亚 ZM

- [监管机关 FAQ](https://www.dataprotection.gov.zm/faq/)涵盖处理赞比亚居民个人数据的境外主体。[登记指南第 11.4 节](https://www.dataprotection.gov.zm/wp-content/uploads/2025/03/Guide_Registration-of-Data-Controllers-and-Processors.pdf#page=22)把境外云存储和境外灾备均纳入核查，并要求单独申请境外存储授权。按拟议方案，“计划在境外存储”填是。对“已在境外存储”须先核现实范围，不能从店区状态猜测。
- [第 70、71 条](https://www.mlgrd.gov.zm/wp-content/uploads/2024/07/Act-No.-3-The-Data-Protection-Act-2021_0.pdf#page=35)分开处理存储和传输。需取得部长指定可境外存储数据类别的有效依据及适用授权。第 70 条第 3 款对敏感数据另有境内处理和存储要求。申请入口存在不保证能覆盖本产品。不可仅靠合同、勾选同意或密文备份解决。
- [第 17 条](https://www.dataprotection.gov.zm/wp-content/uploads/2024/06/Act-No.-3-The-Data-Protection-Act-2021_0-2.pdf#page=17)涉及儿童和弱势人士同意及验证。儿童定义对照[2025 年宪法修订第 266 条](https://www.parliament.gov.zm/sites/default/files/documents/acts/ACT%20NO.%2013%20OF%202025%2C%20THE%20%20CONSTITUTION%20OF%20ZAMBIA%20%28AMENDMENT%29.pdf#page=7)，按未满 18 岁复核。现有 14–17 岁可登录，不足以证明监护人同意。须核儿童及弱势人士处理范围、事前验证、记录、撤回与代理权利。
- 优先书面核对第 70 条第 2 款类别是否覆盖登录标识、普通运动成绩、日志和灾备。若适用本地要求且不能覆盖，维持暂缓，单独核后续传输条件。不得将存储许可误当作跨境传输和儿童合规均完成。

## 英文业务说明草稿

Internal review only. This scope covers the CuePhys iOS service operated by 无锡有球科技有限公司. Contact for user requests is contact@youbilliards.com. Corporate registration details, local representation and authorised signatories require confirmation.

Users can practise on their devices as guests. Online requests may produce operational logs even without sign-in. Users who sign in may use Apple or WeChat. We process account identifiers, authentication records and profile information for account access. An optional age range can be used for aggregate reporting. The sign-in age declaration is separate from the survey. Neither establishes parental consent.

Account services use Tencent Cloud infrastructure in Shanghai, mainland China. Users choose whether to sync training records, including scores, notes, test results and layouts. Signing in and saving profile information or an avatar can involve transmission to Shanghai even when training sync is off. Signed-in devices may retrieve account information across borders. StoreKit receives an account-specific identifier for purchase attribution. Support correspondence is processed separately through WeCom Mail.

Scheduled encrypted backups are transferred to a company-managed device in mainland China. A separate deletion ledger helps reapply deletions before restored data is served. The list of contracted processors, other recipient locations, support access, exceptional retention and cloud snapshots requires verification. No production security attestation is made in this draft.

## 影响评估工作底稿

| 风险及受影响人 | 可验证的控制 | 尚缺的关键证据 |
|---|---|---|
| 游客与账号使用者的网络元数据留存超期 | 入口最少字段模板、未知路径固定响应已本地测 | 现服反代、安全代理、错误日志、备份副本及轮转验收 |
| 账号跨区访问或旧数据复活 | 账号过滤、注销账本、合成双账号补删测试 | 真正密文恢复、跨设备、受托方删除和法定保留边界 |
| 未成年使用者被误作有权同意 | 当前只有年龄声明、可选问卷及本机训练分支 | 两地分别确认监护人同意与验证安排和未登录前处理。不得默认收集身份证件 |
| 训练笔记、头像、球形或邮件含第三人或敏感资料 | 控制用户输入、提示避免提交无关信息、按账号限制读取 | 逐类核敏感性、必要性、历史版本清理及访问审批。不得预填“无敏感数据” |
| 处理者跨境访问或再次转交 | 已定位服务类别和主要存储路径 | 合同相对方、子处理者、地点和期限、事件通知、目的地法律及实际执行证据 |

本表仅供形成正式评估时复用。残余风险、接收方承诺、权利保障、必要性与替代方案、审批日期均须由相应负责人确认。
