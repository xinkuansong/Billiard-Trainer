# 球迹 1.0 全球首发风险与暂缓建议

2026-12-19 · 保持当前流程 · 上海单区 · 发行前工作底稿

[按市场查理由及依据](launch.html) · [175 地区原表](markets.tsv) · [工程验收](OPERATIONS.md) · [总控工作表](../2027-01-01/MARKETS.md)

## 结论

**目前没有查实整款球迹在某个商店地区一律禁止发行。按现有架构，建议先暂缓 6 个市场，另有 21 个市场缺少足够的现行适用依据，其他 148 个仍要逐项确认。** 目前没有已完成正式批准的市场。6、21、148 互斥，不代表全部待办仅限这 6 地，也不可将其余 169 地批量放行。

保持游客本机训练、Apple 或微信登录、登录后购买和恢复永久会员、用户另行选择训练云同步。账号服务仍在上海。禁用训练同步并不能消除账号与头像等资料处理。本轮未按市场关闭功能，未改变会员归属，未另设海外本机版。满足条件即可同批发布，前期 4、9、39 的数字不再用作首发名单。

**12 月 19 日晚复核。** 已按实际实现补齐[10 条数据流与架构图](DATA-FLOWS.md)。[卢旺达、赞比亚申请材料核对](RW-ZM.md)确认两地还有独立的未成年人保护问题。仅补存储许可仍不足以开放。已修复本地注销重试期间的年龄资料残留及未知接口回显路径，见[复验](OPERATIONS.md)。发行决定未变。

## 现有上海单区方案建议暂缓的 6 地

下表是工程风险建议。法律是否针对本企业，取决于实际服务对象、数据来源、主体和例外。不能按语言、Apple 账号地区或设备位置直接认定法律适用。某国商店暂停新售也不会处理旅行、换区及已有账号的跨境访问。

| 地区 | 当前无法证明满足的条件 | 重新考虑开放的依据 |
|---|---|---|
| 俄罗斯 RU | [152-FZ 第 1 条](https://www.consultant.ru/document/cons_doc_LAW_61801/d44bdb356e6a691d0c72fef05ed16f68af0af9eb/)涵盖特定外国主体处理俄公民资料。[第 18 条第 5 款](https://www.consultant.ru/document/cons_doc_LAW_61801/cbf4e15b7c330f9372e876cdf2bc928bad7950ef/)限制采集时使用境外数据库。上海直接写入存在冲突 | 取得适用例外或不适用依据，或落实本地处理要求并另核跨境和通知。另有 [Apple 支付限制](https://support.apple.com/en-gb/126891)，有余额仍可有条件购买 |
| 哈萨克斯坦 KZ | [个人数据法第 12 条](https://old.adilet.zan.kz/rus/docs/Z1300000094)要求在境内数据库或数字对象中存储。上海单库未提供该能力 | 先确认境外主体适用范围。适用时取得本地存储及后续传输依据。第 16 条传输条件单独核查 |
| 土库曼斯坦 TM | [议会公布法律第 12、17 条](https://mejlis.gov.tm/single-law/66?lang=ru)涉及可识别个人资料境内数据库与跨境传输。账号资料可识别用户 | 证明不适用，或完成当地存储、后续传输和运维访问评估 |
| 塔吉克斯坦 TJ | [个人数据保护法第 14 条](https://mmk.tj/system/files/Legislation/1537_TJ.doc.pdf#page=7)涉及境内数据库及与主管机关协调的例外 | 取得可适用的主管机关认可依据，或解决本地存储及出境条件 |
| 赞比亚 ZM | [第 70 条](https://www.mlgrd.gov.zm/wp-content/uploads/2024/07/Act-No.-3-The-Data-Protection-Act-2021_0.pdf#page=35)涉及境内处理和存储。存在指定类别例外，敏感资料要求更严。[监管机关 FAQ](https://www.dataprotection.gov.zm/faq/)明确境外主体处理当地居民资料也涉及登记 | 核指定类别、敏感性、[境外存储单独授权](https://www.dataprotection.gov.zm/wp-content/uploads/2025/03/Guide_Registration-of-Data-Controllers-and-Processors.pdf#page=22)、转移依据及[儿童同意和验证](https://www.dataprotection.gov.zm/wp-content/uploads/2024/06/Act-No.-3-The-Data-Protection-Act-2021_0-2.pdf#page=17) |
| 卢旺达 RW | [适用范围第 2 条](https://dpo.gov.rw/dpp-law/general-provisions)包括境外主体处理当地个人资料。[境外存储和传输条款](https://dpo.gov.rw/dpp-law/sharing-transferstorage-and-retention-of-personal-data)涉及载明境外存储授权的有效登记证书 | 核当地代表、存储证书、接收方合同与传输程序。已知未满 16 岁另核监护人同意。见[监管指引](https://dpo.gov.rw/fileadmin/DPO/Guidance/DataSubjects/Guidelines-On-Children-Personal-Data-Protection.pdf#page=8) |

[乌兹别克斯坦司法部门 2026 年说明](https://advice.adliya.uz/en/news/3872)列有生物识别、遗传和特定电信用户数据。现有头像按图片使用，未查到做人脸识别的依据，未单凭头像将该国列入上表。仍须核字段分类、保护措施和现行登记条件。

## 另外 169 地如何处理

**21 地暂缺足够依据。** 安圭拉、玻利维亚、多米尼克、危地马拉、蒙特塞拉特、圣文森特和格林纳丁斯、特克斯和凯科斯群岛、委内瑞拉、几内亚比绍、纳米比亚、斐济、密克罗尼西亚、瑙鲁、帕劳、所罗门群岛、汤加、阿富汗、伊拉克、黎巴嫩、利比亚、也门。此次逐项补检并更新其中 13 地的复核线索。例如[汤加《隐私法》第 1 条](https://ago.gov.to/cms/images/LEGISLATION/PRINCIPAL/2025/2025-0052/PrivacyAct2025_1.pdf)明确由内阁宣布生效日期，需取得公告并核第 39 条。未查清前保留待证，不推断为禁止或允许。

**148 地按具体要件继续核查。** 原 4 个基础验证、10 个专项复核、29 个欧洲经济区、51 个跨境保障、27 个许可登记、26 个法规变动，加乌兹别克斯坦，共 148 个。以下是可能独立推迟发行的例子。

- 美国。当前流程满 14 岁确认不能自行替代[得州适用账号的年龄和监护人要求](https://developer.apple.com/news/?id=sg176nne)。核适用范围、年龄信号、同意撤回与重大更新，候选源码中未找到 Declared Age Range 接入。按现行条文另记[犹他州 2027-05-06](https://le.utah.gov/xcode/Title13/Chapter76/C13-76-P2_2026050620250507.pdf#page=2)和[路易斯安那州 2027-07-01](https://legis.la.gov/Legis/Law.aspx?d=1428945)节点，临近发行再查司法及修法进展。
- [印度尼西亚](https://pse.komdigi.go.id/panduan/kriteria-pendaftaran-pse-lingkup-privat)核境外电子系统经营登记。若适用且未办妥，先暂缓。马来西亚核[隐私双语通知](https://pdp.gov.my/wp-content/uploads/2024/07/UNDANG-UNDANG-MALAYSIA_AKTA_PERLINDUNGAN_DATA_PERIBADI_2010_709_MALAY_AND-ENG_V2022.pdf#page=115)和[电子交易商品披露](https://repositori.kpdn.gov.my/bitstream/123456789/5299/1/PERATURAN%20URUSNIAGA%20PERDAGANGAN%20DALAM%20ELEKTRONIK%202024.pdf#page=8)。台湾地区另核[第 40 条之一](https://law.moj.gov.tw/LawClass/LawAll.aspx?PCode=Q0010001)对纯跨境经营的适用性。
- 欧洲经济区。欧盟交易商联系方式[已有通过记录](../ASC-商店与内购配置-20261211.md)。按 [EDPB 案例 1、2](https://www.edpb.europa.eu/system/files/documents/2023-02/edpb_guidelines_05-2021_interplay_between_the_application_of_art3-chapter_v_of_the_gdpr_v2_en_0.pdf#page=18)分别审查用户直接提交、云商及其分包处理。核代表、传输工具、执行保障、儿童与权利渠道。上海回传按[跨境规定第 4、10 条](https://www.cac.gov.cn/2024-03/22/c_1712776611775634.htm)分纯境外来源、境内旧记录和混合数据评估。

## 所有市场的共用风险

1. **措施尚未部署。** 私有接口禁止 HTTP 存储，客户端绕开旧资料和头像响应缓存。API 入口及请求错误处理承接前次改动。新增 Nginx 最少字段访问日志模板。见[测试与生产复验](OPERATIONS.md)。真实日志轮转、诊断、云代理、云合同、快照和恢复补删仍需验证。
2. **权益归属不变。** 注销前已补三语提醒，恢复遇其他账号时增加联系入口，禁止自动认领旧交易。原账号注销后重注册仍不能自动转移权益。支持人员应核实交易有效性、原账号状态和实际申诉者，不索取密码、验证码或未经脱敏的完整收据，不凭截图转移会员。确需迁移时须另定身份核实、撤销和防重复归属措施。新旧设备换号、退款、重装、注销重注册和弱网恢复尚待真实沙盒验证。
3. **交付范围仍待验证。** [内部三语记录](../../i18n-20261213/current/STATUS.md)完成上一轮内部检查，正式包仍只启用简中，官网三语法律页仍是预览。新文案仅做读取检查。签名包、隐私标签、当地网络、支付及客服逐地复核。商店未恢复，未改历史全球配置，不能把此建议当作实际下架或排除结果。

发行执行仍以 [markets.tsv](markets.tsv) 的「发行决定、证据链接、复核人及日期」为准。「当前流程评估、核查更新」用于本次调查。简中和三语旧建议列仅作历史对照。检查范围完整性与实际商店供应、交易和法律审查分开。
