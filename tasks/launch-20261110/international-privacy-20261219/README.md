# CuePhys 1.0 国际用户数据与发行复核

2026-12-19 · 供无锡有球科技有限公司内部决策。**建议保留上海主服务，暂停把全球配置当作可直接发行的范围。** 先按市场完成核对，再由负责人确认开放清单。全球覆盖的产品目标保留，不根据语言、IP、Apple 商店地区或设备时区自动迁移账户。当地法律适用与实际服务对象、数据来源、接收主体及处理方式有关。本文件是工程初筛，不是各国法律意见或上架批准。

[现有流程全球首发结论](CURRENT.md) · [历史保守方案](LAUNCH.md) · [地区检索](launch.html) · [发行地区表](markets.tsv) · [实施与复验](OPERATIONS.md) · [商店暂停清单](../ASC-商店与内购配置-20261211.md) · [生产审计](../生产端隐私核查-20261211.md) · [跨区真机任务](../../i18n-20261213/current/E1-LOGIN.md)

## 发行决定

12 月 11 日台账为 App 全部 175 地区、含未来新增，永久会员 175 地区。未重新读取后台。按 [Apple 服务地区表](https://support.apple.com/en-us/118205) 取含 App Store 的 175 个公开条目，按名称校对，地区代码仅用于内部对照。全球按默认开放会自动纳入尚未评估的市场。根据 [Apple 发行范围说明](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store)，商店取决于 Apple 账号地区，旅居、换区和旧账号同步仍可能发生。

- 已按名称核对全部 175 个地区。前次 41 个，加本次逐项补评 134 个，覆盖 175 个。其中 21 个缺少足够的当前适用依据，标记为已筛待补证。欧洲经济区按共同规则及各地儿童同意问题初筛。**没有地区凭此初筛自动获准。**
- 当前保留账号、会员、上海服务和自选同步，以全部 175 区为目标。按[最新核查](CURRENT.md)，6 地存在存储或授权障碍，21 地资料不足，148 地继续逐项复核。表中简中、三语旧建议列仅作历史对照，以「当前流程评估」查看本次判断。
- 商店恢复后先读回 App、永久会员及未来新增选项，与表中拟开放集合比对。如仍希望逐区开放，建议使用指定地区并关闭自动新增，调整前由用户确认。发行选择不替代服务侧合规，也不应切断存量用户的查阅、导出或注销。不要仅靠隐藏云同步开关处理受限市场，登录本身已涉及个人信息。
- 表中两套首发建议与公开资料供筛查使用。“发行决定”“证据链接”“复核人及日期”留给正式复核，独立于既有商店选择。每行填开放或暂缓。开放须将进度更新为已复核，并附依据和复核人日期。使用本目录的 python3 review.py --release 检查清单完整性。当前预期拒绝。脚本仅在本地运行，未接管构建或商店。新增市场、服务商、处理目的或数据类别发生变化时更新基线。

## 实际数据与告知

| 操作 | 处理内容及位置 | 选择、保留与缺口 |
|---|---|---|
| 游客练习、首次引导 | 练习、心得、照片建球形的原图及游客头像存在本机。年龄段可跳过。打开法律页、在线内容或反馈可能产生访问记录 | 不承诺游客零联网。核对首次打开、未答年龄和未满 14 岁场景中第三方 SDK 初始化、网络元数据及保留 |
| 登录、恢复、绑定 | Apple 授权及可选姓名、邮箱，或微信授权码、应用标识与 OpenID，经上海 API 建立账号与会话。满 14 岁确认随授权提交。符合条件且已填年龄段可在登录后上传统计 | 云同步关闭仍可发生。核实未注册身份检查、第三方 SDK 传输、年龄段统计依据和撤回。见 [认证](../../../backend/src/routes/auth.js)、[年龄](../../../backend/src/services/accountAge.js) |
| 账号资料与头像 | 昵称、选填性别和生日、训练偏好、头像等进入上海服务，头像与数据库分开保存 | 上传不受训练同步开关控制。核实头像替换、删除及备份清除。[资料路由](../../../backend/src/routes/user.js) |
| 主动开启训练同步 | 账号训练记录、训练条目和心得、成绩、计划标识、工具日期与时长、球形模板等，设备与上海双向传输。同步训练中的计划引用，不同步完整计划安排 | 不合并游客记录仍可同步账号数据。关闭停止传输且保留旧副本，重开可能上传积压记录。检查跨设备恢复、账号切换、退出、删除和断线重试。见 [上传字段](../../../CuePhys/Data/Services/BackendSyncService.swift)、[授权检查](../../../CuePhys/Data/Services/AccountDataCoordinator.swift) |
| 购买、恢复 | App 向 Apple 提交账号专用标识，在设备端结合已验证的 StoreKit 交易核对权益归属 | 本次未发现上海业务库保存完整交易的证据，不能把会员状态一概写成上海存储。核最终收据、交易通知和服务端配置。[StoreKit](../../../CuePhys/Data/Services/StoreKitService.swift) |
| 日志、备份与支持 | 网络日志可能含 IP、路径、参数、来源与客户端信息。数据库和应用可能有诊断记录。上海服务及境内加密备份，企业微信邮箱处理来信 | 按政策，定期备份 30 天、中转 2 天、旧证明包 7 天，最近有效副本、手工历史包和注销台账例外。普通邮件结案 180 天后下次月查清理。实际执行、日志期限、代理及快照仍需核验。注销主库不等于全部备份即时清除 |

## 市场初筛与适用条件

| 范围 | 重点与放行前证据 |
|---|---|
| 中国大陆 | [个保法第 3、17、21、38–39、55–56 条](https://www.cac.gov.cn/2021-08/20/c_1631050028355286.htm)适用于境内处理。按委托、对外提供、跨境等实际路径评估影响，留存评估记录。境外上传上海与上海回传分开。按[跨境规定第 4、5、10 条](https://www.cac.gov.cn/2024-03/22/c_1712776611775634.htm)，境外来源再出境未引入境内个人信息或重要数据可豁免三项特定手续。核境内创建的账号标识、会话、既有境内训练数据及混合记录，不能直接套用。评估本人取回、合同必要性、告知、单独同意及影响评估的适用性。 |
| 香港、台湾 | [香港私隐专员公署](https://www.pcpd.org.hk/sc_chi/news_events/media_enquiry/enquiry_20191226.html)强调目的、必要性、接收方、查阅与改正。先核适用联系与收集声明。[台湾个资法第 8、21、51 条](https://law.pdpc.gov.tw/LawContent.aspx?id=FL010627)涉及境外处理、利用期间地区对象方式及主管机关限制。核生效版本、行业限制、拒绝后果与繁中权利渠道。 |
| 欧盟及欧洲经济区 | [GDPR 第 3、6、8、12–22、27–28、35、44 条起](https://eur-lex.europa.eu/eli/reg/2016/679/oj/eng/)及[欧委会适用说明](https://commission.europa.eu/law/law-topic/data-protection/information-business-and-organisations/application-gdpr_en)。结合销售、推广和行为监测判断，免费也可能适用。区分个人直接提交与后续交给不同主体的处理，见 [EDPB 案例 1、2](https://www.edpb.europa.eu/system/files/documents/2023-02/edpb_guidelines_05-2021_interplay_between_the_application_of_art3-chapter_v_of_the_gdpr_v2_en_0.pdf#page=18)。中国大陆不在[充分性名单](https://commission.europa.eu/law/law-topic/data-protection/international-dimension-data-protection/adequacy-decisions_en)。如适用，核第 28 条合同、传输工具适用范围、当地法和补充措施、代表及豁免、按目的的法律依据和投诉渠道。儿童同意规则依当地及处理依据核定。各地示例和资料见[逐地区表](launch.html)。 |
| 英国 | 按 [ICO 适用说明](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/personal-information-what-is-it/who-does-the-uk-gdpr-apply-to/)独立判断英国定向服务、儿童可访问性、代表和受限传输，单独核适用工具及风险评估。 |
| 俄罗斯、哈萨克斯坦 | [俄罗斯第 152-FZ 号法律第 18 条第 5 款](https://www.consultant.ru/document/cons_doc_LAW_61801/cbf4e15b7c330f9372e876cdf2bc928bad7950ef/)涉及收集俄公民信息时使用境外数据库的限制与例外。[哈萨克斯坦第 12 条](https://old.adilet.zan.kz/rus/docs/Z1300000094)涉及境内存储。先核主体及域外适用、例外、当地数据库和后续跨境条件。当前上海单区方案未证明满足，建议暂缓，不推断所有境外个人均被禁止使用。 |
| 美国 | [FTC 儿童规则](https://www.ftc.gov/business-guidance/resources/childrens-online-privacy-protection-rule-six-step-compliance-plan-your-business)核 13 岁以下受众、实际知情、持久标识及例外，不能仅凭登录年龄。按州复核门槛、敏感信息和权利，如[加州](https://www.oag.ca.gov/privacy/ccpa)。对有美国主体参与的交易，核 [DOJ 数据安全计划](https://www.justice.gov/opa/media/1396351/dl)交易类型、数据类别和规模，不能仅凭上海存储认定触发或豁免。 |
| 加拿大、澳大利亚、新加坡 | 分别核[加拿大联邦委托责任及省级规则](https://www.priv.gc.ca/en/privacy-topics/employers-and-employees/outsourcing/02_05_d_57_os_01/)、[澳大利亚适用门槛和 APP 8 境外披露](https://www.oaic.gov.au/privacy/australian-privacy-principles/australian-privacy-principles-guidelines/chapter-8-app-8-cross-border-disclosure-of-personal-information)、[新加坡境外接收方保护水平](https://www.pdpc.gov.sg/-/media/files/pdpc/pdf-files/advisory-guidelines/the-transfer-limitation-obligation---ch-19-%28270717%29.pdf)。先确认适用范围和实际提供方，分别核签约与披露。 |
| 日本、巴西 | 日本按[个人信息保护委员会 Q11-4](https://www.ppc.go.jp/files/pdf/2312_APPI_QA.pdf#page=122)核第 171 条域外适用、委托与境外接收方。巴西按[ANPD 第 19 号决议第 6 条](https://www.gov.br/anpd/pt-br/acesso-a-informacao/institucional/atos-normativos/regulamentacoes_anpd/resolucao-cd-anpd-no-19-de-23-de-agosto-de-2024)区分境外直接收集、后续传输及 LGPD 独立适用。 |

## 尚需取得的材料

1. 腾讯云实际订单、签约主体、轻量服务器与安全代理条款、数据处理附件、支持和再委托清单、地域、事件通知、删除及审计约定。已查[腾讯云通用服务协议第六条](https://cloud.tencent.com/document/product/301/1967)，其中区分业务数据与云服务衍生数据，也涉及备份与授权排障。不能替代本账号签署文本或证明已具备外国法要求的合同。
2. 按每项数据写明目的、必需与可选、接收方、依据、保留时间、用户拒绝影响和权利入口。尤其核工具时长用于产品改进、年龄段统计是否需要独立选择，以及训练笔记、头像和未成年人风险。登录同意和同步开关不代替需要单独取得的同意。
3. 由熟悉拟发行市场的法律人员核对主体及适用范围、传输方案和条文译稿，确认儿童规则、境外代表及投诉渠道、争议条款、有效日期、对应语种和更新通知方式。国内版不沿用无法证明的绝对境外提供承诺。保留审阅版本、负责人、依据及未通过项。
