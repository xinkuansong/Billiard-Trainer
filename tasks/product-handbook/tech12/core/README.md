# 旧库与发布记录独立复核

2026-12-21 · qa.techcore.1221 · WORK · 09dccc3900253e5f3888 → a9ae16590b9e255e3dc5

53 项共 134 条，14 条仍有效，review.json 覆盖其余 120 条。findings.json 列出签名已变化的 42 项，沿用 15 项 checked、27 项 pending。event_data 读回相同，在内存中逐项核 eligible。未应用复核、签收或同步。

## 等价核查

重算原件行段与文件摘要、生成器、裁定和补证，均与工作代相符。工程采集器仅将 store.customdose 的说明和行锚在内存恢复旧值，摘要与旧代一致。逐项核对原代断言复核状态、已有裁定签名、来源、关系和正文。48 项 comparable 相同。另 5 项中四项改断言文字，提醒页只改引用。逐项核对补证，除下列六项裁定外其余原文相同。整文件重新计入签名和关联变化不增加已验范围。

## 原件与边界

- engineering.store.schema 与 guide.V08。QiuJiSchemaV6、V7 见原 11 模型及新增 TrainingReadRecord。QiuJiSchemaV3 第 193–225、236–238、244–287、323–355 行及 ModelContainerFactory 第 53–73 行支持六次轻量迁移、开库前保留原组数、开库后按历史球形数整除且至少一轮。改列后需凭据和同库标识，逐条核动作、原值或已换算值及完整集合，未通过不折算。guide.V07 的独立服务依赖另见 backend/package.json 第 1–22 行。sync.coverage 保留旧库实测缺口。
- view.TrainingGoalView 与 view.TrainingReminderView。目标页第 112–164 行按身份取记录，第 270 行与 MainTabView 第 192 行、TrainingHelpView 第 34 行为三处构造。提醒页第 3–55 行按开启状态和选中星期显示。目标页第 47–62 行周一起算，月统计仍用原日历。ActiveTrainingViewModel 第 367–370 行仍检查身份与权限会话，第 489–492、799–807、1185 行区分整课连续时钟与休息截止时间。未由此认定跨时区、后台或通知送达已验。
- inventory.releasecheck.r01。核总表第 58 行、R01 原件第 3–11 行、扫描器第 154–163 行和写盘说明第 3–7 行。独立重跑写盘单测 1 项通过，扫描与清单逐字相同 221 行。复跑 r01/check.py 核 66 图，导航 53 → 54，30 变、2 入、1 出，verify_routes 仍返回 1。ProfileView 第 110 行仍构造会员状态页。完整门禁查原 gate.log，未重跑。
- inventory.releasecheck.r17。总表第 74–76 行为暂缓及未授权。证据表第 26 行是模拟工单，网站候选第 10 行及服务部署记录第 28 行只支持回退条件。guide.V12 对照 TP-P8 第 31、40 行仍为演练要求。release 保留缺同包分发与发售凭据。其余发布逐行条目维持原有来源和状态。

本次仅核资料与上述脚本。未构建应用、运行迁移、触达外部服务或批准发布。
