# 球迹全球首发与海外本机存储的取舍

> **历史方案**　现已确定沿用现有流程，参见[全球首发结论](CURRENT.md)。以下保留当时的备选建议。

2026 年 12 月 19 日 · 方案分析，未变更产品规格、账号、交易、商店或生产服务。

## 建议

以 [175 个 App Store 市场](global-review.tsv)为目标，保留同一款 App、同一套训练和会员价值。优先比较两条路径。若要保持现有会员归属，先按现有上海方案评估，别把登录等同于训练同步。若要最大化可付费覆盖，优先验证「无需球迹账号也能购买本机训练权益，账号只为可选服务使用」。两条路的主要分歧是**购买究竟属于谁**。不建议仅依据用户在国内或国外，长期维护两套永久会员规则。

没有查到足以将某一整个商店地区永久排除出球迹所有发行形态的依据。这个判断不能推出 175 地区都能立即发行。当前[逐地资料](markets.tsv)仍有 21 地依据不足，其他地区也有未完成的事项。以下评估基于代码与官方资料，不代替当地法律意见、最终签名包测试或 Apple 实际可售状态。

## 本地化存储具体能解决什么

| 使用环节 | 现状 | 如果要求用户资料不进入球迹服务器 |
|---|---|---|
| 新用户开始练习 | [训练库](../../../CuePhys/Data/Models/ModelContainerFactory.swift)已在本机，游客可以训练。[头像](../../../CuePhys/Data/Services/AvatarStore.swift)有游客独立存储 | 复用现有能力，不需要先建海外机房。验证游客身份跨版本稳定、离线启动、内容完整度和崩溃恢复 |
| 登录、头像与资料 | [启动恢复](../../../CuePhys/Data/Services/AuthState.swift)有凭据时可请求资料。关闭训练同步仍可能有账号、年龄信息、头像和会话 | 纯本机路径不发起球迹登录、资料导入和后台重试。已登录账号要有安全的过渡路径，不能突然退号或丢记录 |
| 训练云端备份 | [同步协调](../../../CuePhys/Data/Services/AccountDataCoordinator.swift)检查账号及同步选择，游客合并另作确认 | 以后开放云端时，重新征得选择，不能自动补传过去的记录。用户自己导出文件也是可选的迁移方式 |
| 购买、使用、恢复 | [商业规则](../../../docs/08-商业化与合规.md)及[会员代码](../../../CuePhys/Data/Services/SubscriptionManager.swift)同时核 Apple 交易与球迹用户。无归属交易不会自动解锁 | 需决定是否允许新的本机权益按 Apple 实际有效交易认定。不能仅删除登录按钮，也不能把原来无归属或属于其他账号的交易自动算给当前用户 |
| 网络与备份 | 法律页、反馈、微信分享、在线内容及诊断可能产生联网记录。[iCloud 云备份](https://support.apple.com/zh-cn/108770)也可能包含 App 数据 | 明确承诺的范围是「球迹不接收这些训练数据」还是「任何副本都不能离开设备」。后者还要处理系统备份、用户主动导出等情形，会影响恢复能力 |

Apple 的[隐私标签说明](https://developer.apple.com/app-store/app-privacy-details/)对纯设备端处理和发送到设备外区分填报。该口径不决定各地隐私法适用性。即便无训练上传，仍需核第三方 SDK、访问日志、客服和交易处理。按 [Apple 的商店地区说明](https://developer.apple.com/documentation/storekit/storefront)，商店会变，不能把它当作用户常住地或账号永久属性。语言也不能作为地区依据。

## 四条路线

| 路线 | 可付费覆盖 | 换机与多设备 | 代价与主要风险 |
|---|---|---|---|
| 延续上海账号，训练同步可选 | 现有购买链路可复用。受账号数据传输条件及线路约束 | 已同步数据可恢复，未同步部分仍在本机 | 改动最小。账号数据、云商合同、出境回传、当地许可仍需处理 |
| 海外一律本机，沿用现有会员逻辑 | 如果完全断开球迹账号，新购和恢复会被拦截，已有付费训练也可能无法进入 | 依赖设备备份或另做迁移，不能承诺实时同步 | 能减少上传，但牺牲海外付费及跨设备体验。只关训练同步则仍有账号传输 |
| 本机训练和购买独立，云端自选 | 有机会在无法开上海账号的市场保留付费。仍须满足内购、年龄和经营条件 | Apple 的购买恢复与训练记录迁移分别处理。可先做手动导出和导入，云服务通过后再给用户选择 | 优先研究。须解决新旧会员归属、恢复、退款、共享设备、账号切换和未成年购买。是否改业务规则需另定 |
| 增加海外或当地服务区 | 适合云服务需求明确且能证明该部署可解决问题的市场 | 可提供云端多设备体验 | 需处理备份、日志、远程运维、跨区迁移及数据隔离。新加坡节点不能替代每一地的境内存储或批准 |

苹果的 [currentEntitlements](https://developer.apple.com/documentation/storekit/transaction/currententitlements) 可返回当前有效的非消耗型购买，[appAccountToken](https://developer.apple.com/documentation/storekit/transaction/appaccounttoken) 用于关联开发者账号。Apple 能确认交易，无法替球迹决定业务账号归属。Apple 登录与 App Store 购买身份也不能假定相同。不能承诺本机版恢复 Pro 时同步恢复历史训练。

## 哪些市场有实际障碍

下面只列对架构决策影响最大的情形，逐区待办见[175 地区表](global-review.tsv)。当地规则须先核适用主体、用户范围、字段和法定例外。未拿到依据前，表中限制针对对应的处理活动。

| 地区 | 当前上海方案的具体问题 | 采用本机模式后的差异 |
|---|---|---|
| 俄罗斯 | [第 1 条](https://www.consultant.ru/document/cons_doc_LAW_61801/d44bdb356e6a691d0c72fef05ed16f68af0af9eb/)涉及特定境外经营者，[第 18 条第 5 款](https://www.consultant.ru/document/cons_doc_LAW_61801/cbf4e15b7c330f9372e876cdf2bc928bad7950ef/)限制收集俄公民数据时使用境外数据库。上海单库无法证明符合 | 可减少采集。另有[Apple 支付限制](https://support.apple.com/en-gb/126891)，现有余额足够者仍可能购买，不能据此断定免费下载被禁 |
| 哈萨克斯坦、土库曼斯坦 | [哈国第 12 条](https://old.adilet.zan.kz/eng/docs/Z1300000094)与[土库曼斯坦法律](https://uk.tmembassy.gov.tm/en/news/3838)涉及境内数据库，需核域外适用 | 若开发者不再收集相应资料，可减少对境外数据库依赖。仍需单独核日志和支持服务 |
| 塔吉克斯坦、赞比亚 | [塔国第 14 条](https://mmk.tj/system/files/Legislation/1537_TJ.doc.pdf#page=7)涉及境内存储及主管机关同意的例外。[赞比亚第 70 条](https://www.mlgrd.gov.zm/wp-content/uploads/2024/07/Act-No.-3-The-Data-Protection-Act-2021_0.pdf#page=35)涉及境内处理存储、例外及敏感信息 | 不把设备留存直接视为已满足法定存储条件，需核哪些数据仍由开发者控制和处理 |
| 卢旺达 | [适用范围](https://dpo.gov.rw/dpp-law/general-provisions)含处理当地数据主体资料的境外主体。[境外存储](https://dpo.gov.rw/news-and-updates/news/article/cloud-storage-under-rwandas-data-protection-law-what-you-need-to-know)有授权路径，未见本项目已有授权依据 | 可减少境外存储，剩余登记和传输另核 |
| 乌兹别克斯坦 | [2026 年官方说明](https://advice.adliya.uz/en/news/3872)列出生物识别、遗传及特定电信用户数据。普通训练记录不能一概划入 | 仅展示头像与做人脸识别应区分。普通字段另核境外保障，无依据整体排除 |
| 美国、印度尼西亚、台湾地区 | [得州年龄与监护人要求](https://developer.apple.com/news/?id=sg176nne)、[印尼境外电子系统登记标准](https://pse.komdigi.go.id/panduan/kriteria-pendaftaran-pse-lingkup-privat)、[台湾地区经营资格](https://law.moj.gov.tw/LawClass/LawAll.aspx?PCode=Q0010001)分别核查 | 服务地点改变不能单独解决这些问题。得州要核适用账号和系统能力，印尼要核具体联网和销售活动，台湾地区须确认纯跨境 App 销售的定性 |

欧洲经济区需按 [EDPB 案例 1、2](https://www.edpb.europa.eu/system/files/documents/2023-02/edpb_guidelines_05-2021_interplay_between_the_application_of_art3-chapter_v_of_the_gdpr_v2_en_0.pdf#page=18)分别判断用户直接提供与后续向独立云商处理主体传输。上海回传数据时也要区分纯境外来源、境内创建和混合记录，见[中国跨境规定第四条](https://www.cac.gov.cn/2024-03/22/c_1712776611775634.htm)。不能用存储地一个变量决定全球合规。

## 最有决策价值的验证

1. 同一台设备，用全新安装、旧账号升级、换商店和离线重连四种状态验证。分开记录向球迹、Apple、微信和网页的请求。证明本机模式下不会意外恢复会话、上传旧记录或启动重试。
2. 同一个购买账号换设备、切换球迹账号、恢复、退款撤销，另测未成年人、旧交易没有归属标记及新旧版本往返。若无法防止串号、重复购买或老用户丢权益，保留现有归属规则。
3. 两台设备实测训练迁移，核对记录条数、心得、球形和头像。模拟中断、重复导入和恢复会员但没有训练备份；不能覆盖已有记录或用账号的购买凭据认领其他人的本机数据。
4. 只在三语正式构建、隐私说明、经营与年龄条件及实际线路通过后逐地确认相应能力。当前[非调试构建](../../../CuePhys/Core/Localization/CueLanguage.swift)仍仅启用简中。上述是待验证场景，本轮没有运行签名包、真实交易或网络抓包。
