# CuePhys 1.0 扩大发行方案

> **历史方案**　现已确定沿用现有流程，参见[全球首发结论](CURRENT.md)。以下保留当时的备选建议。

2026-12-19 · 上海单区 · 保留账号、可选训练同步、购买与恢复 · 内部决策参考

**建议面向全部 175 个市场准备发行，达到条件的地区尽量同批首发，不预设数量上限。** 9 个市场用于先验证全功能流程，其余 166 个也参与同批评估。此前按整套功能一起交付拟定的 4、9、39 均为规划数字。当前无已确认发行地区，未改商店、账号或收费规则。

[全球发行逐项复核表](global-review.tsv)收录全部 175 个市场。表中「本机发行优先核查项」是优先查证的方向，另有下列共用条件。各项结论和[原清单](markets.tsv)的正式决定都需人工复核。本表只辅助评估，不驱动发行脚本。

## 全球首发如何取舍

| 能力 | 何时建议开放 | 仍需解决的问题 |
|---|---|---|
| App 和本机训练 | 经营准入、制裁及出口、分级、消费者、语言与隐私检查通过，基础训练能独立使用且内容描述准确 | 核查首启、未成年游客、联网恢复、SDK、隐私链接、支持邮件、分享和本机备份。即使没有账号也要核适用规则 |
| 上海账号 | 所在市场允许实际登录、资料处理、云商访问和后续传输，且具备查改、导出及注销支持 | 即便关闭训练同步，登录、年龄、个人资料和头像仍可能传到上海 |
| 永久会员新购 | 当前须先通过 App 与账号检查，再核内购供应、已承诺权益、购买、退款、跨设备恢复和账号隔离 | 仅训练同步待核时，先确认它是否属于承诺的付费权益。不得把现有商品作为无账号商品出售 |
| 可选训练云同步 | 核完账号及成绩、心得等字段传输、用户选择、保留和删除 | 登录与同步分开提示。没有证明允许前，不能上传积压数据 |

**优先完整功能。** 能核清全部项目的地区直接争取全功能首发。仅剩训练云同步问题时，评估保留账号及会员、延后同步。账号尚未具备条件时，先验证独立本机训练的可行性。若要在这些地区同时收费，可研究用 [StoreKit 有效交易](https://developer.apple.com/documentation/storekit/transaction/currententitlements)确认本机权益。须先定清新旧交易、账号切换、退款、恢复和后续绑定，保留原会员归属。缩减服务或改变付费规则均属待定产品选择，本轮没有实施。发行主体、合法性或本机使用本身未核清的地区暂缓。

**实现前须验证。** [Apple 支持按地区设置 App](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store)和[内购新售范围](https://developer.apple.com/help/app-store-connect/manage-in-app-purchases/set-availability-for-in-app-purchases)。两者无法自动关闭 App 内的账号或上传。核清[商店地区](https://developer.apple.com/documentation/storekit/storefront)与实际服务对象差异，不用语言或商店地区推断居住地，不按换区清除权益。[审核说明](https://developer.apple.com/app-store/review/guidelines/)应披露可用性差异、测试路径及恢复方式。

1. [启动](../../../CuePhys/App/CuePhysApp.swift)会触发[会话恢复](../../../CuePhys/Data/Services/AuthState.swift)。无刷新凭据时该路径可进入游客状态，有凭据会尝试读取资料。分开实测新装、覆盖安装、跨境旅行、旧会话、离线重连和重试队列。不能只改按钮或后台供应范围。
2. [会员管理](../../../CuePhys/Data/Services/SubscriptionManager.swift)在购买与恢复前核账号，再按交易归属筛选。不能直接取消登录或让任意账号认领没有归属的交易。限制新购时保留既有购买的恢复与申诉、资料导出及注销路径。
3. [中国跨境规定第四条](https://www.cac.gov.cn/2024-03/22/c_1712776611775634.htm)对符合条件的境外来源再出境提供特定程序豁免，需另核混合记录。部分地区如[卢旺达](https://dpo.gov.rw/news-and-updates/news/article/cloud-storage-under-rwandas-data-protection-law-what-you-need-to-know)有境外存储授权路径，先查适用和授权，不预先假定必须另建机房。

## 全功能优先验证的九个市场

| 准备顺序 | 地区 | 纳入原因 |
|---|---|---|
| 原有 4 个 | 中国大陆、中国香港、新加坡、新西兰 | 先验证简中、繁中、英文和上海服务。合同、政策和当地实测仍要完成 |
| 同期争取 3 个 | 澳大利亚、菲律宾、美国 | 可复用英文服务、云商合同和首次启动流量核查。三地的儿童、年龄与健康信息规则分别核实 |
| 单独补手续或语言的 2 个 | 中国澳门、马来西亚 | 澳门复用繁中，马来西亚可复用英文产品。监管程序和马来文披露分别补齐 |

原[逐地评估](launch.html)按保守方案出具。首发以实际交付语言和[共用条件及当地实测](OPERATIONS.md)为准。当前非调试构建仅启用简中，须核最终签名包中课程、会员文案、政策和支持渠道的实际语言覆盖。

## 一次核清的工作

1. **产品与工程**　对首次启动、游客、年龄未知、未满 14 岁、登录且关闭同步、打开同步和注销分别记录实际出站字段和接收方。重点核查登录前 SDK、访问日志、年龄段统计、生日、头像、自由文本和离线重试。避免把与训练无关的个人字段作为使用条件。
2. **服务与合同**　分开记录用户直传上海、云商及其分包商处理、境内旧记录被境外取回三种情况。准备一份实际合同、访问权限、日志期限、备份恢复后补删及事件响应材料。各地适用性、必备条款和手续单独判定。
3. **发行与用户服务**　按当地实际可理解的语言核对登录前告知、权利请求、购买材料及客服。在当地网络实测登录、跨设备恢复、断线重试和注销。核最终签名包与隐私标签。逐区保留依据、日期、复核人及决定，App 和永久会员同步核对。

## 五个新增候选的关键问题

| 地区 | 先做什么 | 何时保留暂缓 |
|---|---|---|
| 澳大利亚 | 按 [OAIC 的 APP 8 指引](https://www.oaic.gov.au/privacy/australian-privacy-principles/australian-privacy-principles-guidelines/chapter-8-app-8-cross-border-disclosure-of-personal-information)核在澳经营联系、实际控制、云商用途与境外披露。核产品是否提供健康服务，不能预设享有小企业豁免 | 无法证明适用范围及云商责任，或有健康推断用途尚未评估 |
| 菲律宾 | 按[第 3、13、21 条](https://privacy.gov.ph/data-privacy-act/)逐项列出生日、年龄段、满龄标记及其依据。验证拒绝可选资料仍能使用，核登记、负责人及转交保护 | 年龄相关敏感信息处理依据不清，或适用登记未完成 |
| 美国 | 按 [FTC 儿童规则](https://www.ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions)检查受众、实际知情与游客持久标识。核各州适用门槛、[健康推断](https://www.atg.wa.gov/protecting-washingtonians-personal-health-data-and-privacy)及[司法部数据安全计划](https://www.justice.gov/opa/media/1396356/dl)涉及的参与方、交易、类别和规模 | 登录前流量、已知儿童数据、州法或受规管交易仍有未解事项 |
| 中国澳门 | 按[第 8/2005 号法律](https://www.dspdp.gov.mo/file/Laws%20and%20Regulations/%E5%80%8B%E4%BA%BA%E8%B3%87%E6%96%99%E4%BF%9D%E8%AD%B7%E6%B3%95_TC.pdf#page=12)先核地域适用、直接收集和后续移转，确定一般通知、外地转移通知或许可的要求 | 不能证明无需办理，且未完成适用的手续 |
| 马来西亚 | 核[第 7 条双语通知](https://pdp.gov.my/wp-content/uploads/2024/07/UNDANG-UNDANG-MALAYSIA_AKTA_PERLINDUNGAN_DATA_PERIBADI_2010_709_MALAY_AND-ENG_V2022.pdf#page=115)、[跨境指引](https://pdp.gov.my/wp-content/uploads/2025/08/BUKU-GARIS-PANDUAN-PEMINDAHAN-DATA-PERIBADI-RENTAS-SEMPADAN-CBPDT-BI.pdf)及[电子交易规则第 4 条](https://repositori.kpdn.gov.my/bitstream/123456789/5299/1/PERATURAN%20URUSNIAGA%20PERDAGANGAN%20DALAM%20ELEKTRONIK%202024.pdf#page=8)对商店销售主体及披露的适用性 | 适用的马来文和英文通知、选择渠道、商品披露或传输依据缺失 |

## 后续最值得共用的工作

先用爱尔兰验证英文流程，梳理欧洲经济区 29 个市场的共同要求，英国另做一份判断。按 [EDPB 案例 1 和 2](https://www.edpb.europa.eu/system/files/documents/2023-02/edpb_guidelines_05-2021_interplay_between_the_application_of_art3-chapter_v_of_the_gdpr_v2_en_0.pdf#page=18)，用户主动直传与后续向境外独立处理主体提供应分别判断。核上海云商及分包商合同、传输工具及补充措施、代表、未成年人和权利流程。按[英国 ICO 指引](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/international-transfers/a-brief-guide-to-international-transfers/)另核英国受限传输。逐地核儿童同意、可理解语言及消费者要求后再决定，不按英文版一次全开。

台湾地区仍待确认[两岸条例第 40 条之一](https://law.moj.gov.tw/LawClass/LawAll.aspx?PCode=Q0010001)对纯跨境销售的适用性。加拿大另核魁北克法语与境外评估，日本和韩国补当地用户告知与支持。其余各地沿用[原逐地条件](LAUNCH.md)。

**保留会员能力。** 当前[购买与恢复提示](../../../CuePhys/Core/Localization/CueLanguage.swift)及[交易归属](../../../CuePhys/Data/Services/StoreKitService.swift)依赖 CuePhys 账号。取消登录会影响付费与恢复，单关训练同步也无法阻止账号数据抵达上海。本方案不假定已经存在独立无账号付费模式。暂不为扩大地区数量迁移服务器，待核清实际合同与逐地限制后再决定部署。
