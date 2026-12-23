# 技术补证与并行改动独立复核

2026-12-21 · qa.techevidence.1221 · WORK · fbecb0e322113067f8d4 → a43b40d67c0792af8c13 → c2392bde3bbd26ce65bf

共 163 项，包含并行更新的 77 项。327 条中 10 条仍有效，review.json 317 条可接受。findings.json 列全部 64 个签名变化项，52 项 checked、12 项 pending。仅 guide.V03 和 inventory.testcase.t13 改变结果。event_data 读回相同，内存检验 eligible。未应用、签收、同步或新跑设备测试。

## 核差

重算原件行段、整文件、采集器、裁定和补证。登记锚点 stable 44、moved 3、changed 0。逐项比较干净代断言状态、原签名、关系和正文，152 项 comparable 相同。仅 surfaces.py 指纹有变，在内存撤回每日入口补证和相机、贴花行号后摘要与干净代一致。

[上次退回](../parallel/README.md)涉及 AppRouter 五段及 AngleTrainingScene 两处，均按旧片段摘要逐字比对，过时引用已移除。每日路由补到 68–77，练习分支看 79–86。trace.cache 补证与新卡来源逐项一致，手机特定页面末桌归还后可再预建，早于预建完成时沿用常规路径。未推定渲染就绪或所有设备表现。

## 两项限定通过

- [技术记录 7、9–10](../../../test-plans/CuePhys-1.0-technical-20261221.md#L7)与 [历史页](../history/REPORT.md)。核 36 个方法均 Passed、155 份原始附件摘要，查看四张图集并逐项核对 21 份业务界面树，另 5 对结束回调附件不作业务样本。12 月 21 日及 10 月 23 日两类详情、10 月 22 日普通两行进会员和模拟 Pro 两类详情有据。只认该批 iPhone 16 模拟器、简中竖屏浅色与注入身份。6/10、7 分钟同改分历史样本分记，未验购买与实机。
- [T13 合同第 30 行](../../../test-plans/TP-P8-CuePhys-1.0.md#L30)与技术记录 34–35。对照 [计时](../calendar/result.log)、[同库](../clockstore/result.log)，以及整课 489–492、780–808 和目标页 44–58、对应两处单测。跨年两种计时 120/100 秒、墙钟回拨、分段 60 秒、周一起算和周月年边界有据。三次重启日期分组 3/2/3，训练 9 分钟，全活动 11 分钟，结束日额度 0/3/0。仅隔离验证，不含设备换区通知和正式服务。

## 其余十项仍待核

- T01、T02、T03、T04、T08、T15 对照技术记录 12–18、24、39 与 cases.json、存储和桌面走查。保留正式包空安装、多课连续操作、后台与保存全程、跨模式球桌、真实身份与交易、独立外部测试者实走等缺口。
- guide.V04 对照 training 下 dose.log、order2.log 和 verify.log。61 份资源、三次 160/126/105 球、八路及另一形五杆样例仅支持资源、编排和模型内可行性，教练及正式用户路径仍缺。
- sync.coverage 对照技术记录 29–30、storage/replay.log、service/REPORT.md 及 SwiftDataMigrationTests 337–393。混合值隔离与离线重放有据，未覆盖实际部署、索引和异机端到端。
- R01、R10 对照技术记录 7、20 和 r01/post-fixes.txt。写盘已批准，导航仍失败。36 项样本早于最新修复，不能合成同版整包验收。另有原待核 R03 和 engineering.pro.restore 保持原结论。
