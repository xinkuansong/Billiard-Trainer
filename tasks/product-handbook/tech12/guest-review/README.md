# 游客资料与第二批测试独立复核

2026-12-21 · qa.techguest.1221 · WORK · 333467f7cd4314ead902 → 0fa78be5300d4d0a994e

25 项共 76 条，13 条仍有效，review.json 63 条可接受。findings.json 列需重签的 9 项，原结果 5 checked、4 pending 未改变。event_data 读回一致，内存核对 eligible。未应用、签收或同步，未操作设备。

## 原件

- [定向复验](../../../test-plans/CuePhys-1.0-recovery-20261221.md#L3)与 [1396 报告](../after/REPORT.md)对照 cases.json，4 单测、3 界面均 Passed。重算 10 张图与 7 份界面树摘要，读回两张图集、[游客原图](../../../../output/product-handbook/tech12/after/review-after/all/902D4B87-117D-4DC1-AEFC-50F138DC7E72.png)及其界面树，个人信息行均见「中八 · 球龄 不到 1 年」。五入口和重启通过未覆盖此异常。另见目标页 1/4 与七档，百小时、暂停及跳过状态。旧库限合成 V2，周界与连续计时限所测样本。
- OwnerProfileStore 134–156、246–285、309–374 区分账号与设备游客。游客读取可解析的保存值，周目标变更不补写球种或球龄。FirstRunProfileFlow 147–164 仅提议导入有效且账号空缺的字段。ProfileView 335 消费摘要。PersonalInfoView 305–313、344–366、449–466 依据可选值展示旧球种、球龄和球种选中状态。旧版已写入的有效默认值无法追溯真实意愿，仍保留。V53ProfilePreferencesTests 1020–1062 为新增断言，含三语及主动选择默认项，不计入 1396 结果。
- engineering.store.profile 仅核静态实现。T01 保留修后实测、正式包飞行模式空安装与冷启、少量及正常数据矩阵。guide.V08、R10、sync.coverage 保留原缺口。未引用 1397 结果。

## 等价核对

重算原件行段、文件、采集器、裁定与补证，stable 44、moved 3、changed 0。每项核干净代复核状态和已有签名。除 engineering.store.profile、guide.V08 外 23 项 comparable 相同。内存撤回新增 profile.guest 及两处资料存储行号后工程采集器与上一代逐字摘要一致。
