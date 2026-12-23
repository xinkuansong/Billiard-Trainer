# BOOK21.fresh 独立文档验收

开工执行 `python3 -IB scripts/handbook/session.py start '多球走位'`，read-only，WORK 代 `0d327fe43c1bfee13232`，stale 0，missing []。以下用 `python3 -IB scripts/handbook/kb.py find '关键词' --limit 15`，再核原件。路径均相对仓库根。

1. **多球走位**。start 前四项仅 bank.multi.15、4、5、6 题库。find 命中 engineering.access.quota。免费额度每天 **1 局**，常规一轮 **5 局**，开一轮不会赠送五局或重置额度。多球路由共用计数。见 CuePhys/Core/Training/TrainingProject.swift:6–10、CuePhys/Features/AngleTraining/AngleUsageLimiter.swift:40–45、CuePhys/Features/MultiBallPractice/MultiBallPracticeController.swift:619（自由练习不套常规轮长）。
2. **游客**。journey.migration、engineering.access.consent 对照 CuePhys/Data/Services/AccountDataCoordinator.swift:147–225。登录不自动合并。云同步开启、允许提示和导入、有游客记录或自定义球形时询问。确认且身份等条件仍有效才迁移再同步。拒绝时保留游客记录和队列，账号匹配且同步开启仍同步账号自身数据。
3. **DR-507**。inventory.decision.framerate、systems.render.fps、fps 对照 tasks/IMPLEMENTATION-LOG.md:15–18 和 tasks/performance-control/LAUNCH-60-20261219.md:3–9。首发默认 60、可选 30、禁用 120，旧 120 按 60 生效。请求受屏幕、温控和低电量等限制。旧构建两杆 119.98 Hz，连续前 21 杆 109.02 Hz，第 22 杆后进入 serious。缺调整后同机持续实显、热态与整机耗电对照，不能声称全程高刷低功耗。
4. **175**。跳过同号历史，查 inventory.market.policy、inventory.releasecheck.r07。核 tasks/launch-20261110/international-privacy-20261219/CURRENT.md 和 markets.tsv，用 awk 按制表符去表头统计第 1、6、16 列。175 行、175 个唯一地区代码，发行决定全为未确认，正式批准 0。建议暂缓 6、现行依据不足 21、逐项待核 148，不能推定禁止或放行。
5. **恢复购买**。从 guide.V09、journey.restore 追到 pro.recheck。tasks/PRO-1220.md:14 记录原机登录成功、五次同步结束仍无可验证终身交易。支付与账号负责回原购买环境核来源、归属、重启权益及防重购，不能推断退款或建议重购。执行 `kb.py show engineering.pro.restore --json` 看 assessment 的 gap、owner、result、scope（支付测试、pending、静态实现）。沿 inventory.testcase.t10 和 inventory.releasecheck.r14 由支付测试补 TestFlight 沙盒购买、异机恢复、错账号隔离、退款撤销后重启及币种等回执。tasks/test-plans/TP-P8-CuePhys-1.0.md:27 是测试计划。

## 证据边界

本次实测仅限全书检索、原件核查和会话命令。历史设备记录与当前候选验收分开。执行 `python3 -IB scripts/handbook/receipts.py list` 返回 records []，无正式收件可绑定。未构建、操作商店、审批或信任钩子。

## 收尾实测

```sh
python3 -IB scripts/handbook/session.py finish --task BOOK21.fresh --reason '独立复核全书五题及会话流程' --verification '实查检索与原件，未运行应用或验证真实交易' --path tasks/product-handbook/depth/fresh/RESULT.md
```

未改输入连续执行两次，退出码均为 0，输出完全相同。对本次无变化输入，资料代和复核队列计数保持幂等。待核 50 项仍保留。命令回执只证明维护结果，不能证明交易、发布或钩子运行。

```json
{"status": "unchanged", "generation": "0d327fe43c1bfee13232", "changes": {}, "affected": 0, "targets": [], "unmapped": [], "stale": 0, "pending": 50, "missing": [], "late": [], "error": false}
```
