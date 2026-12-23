# 产品全书 v2.1 核实报告

[打开全书](../../../docs/handbook/index.html) · [逐项对照 726 条](control/coverage.tsv) · [当时的 50 项补证和 2 处冲突](OPEN-2.1.md) · [当前进展](../CURRENT.md) · [后续开发流程](WORKFLOW.md)

本次核实针对 2026-12-21 的内部工作树。原代 `ae24019eecf6b5304a76` 的 854 条全部保留，新增 20 条。交付代 [b339636a25c1d0a3bc75](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html) 有 874 个条目，822 条已核，50 条待核，2 条冲突，过期 0。没有创建正式归档或发售回执，未改应用和商店。

## 原来的 726 条核到了哪里

按原代待核 ID 做集合核对，每一条只有一个结论。原先已核的 126 条和冲突的 2 条不计入本轮分母。3,735 条断言的引用均有核对记录，产品状态仍按适用范围区分。

| 复核对象 | 已核 | 待补 | 证据到哪里为止 |
|---|---:|---:|---|
| 历史引用 | 332 | 0 | 逐行核了 2,894 处原件，包括 43 页中 64 处归档提及的指向、沿用、撤回和同号歧义。旧决定的生效区间另查 |
| 市场登记及全球汇总 | 176 | 0 | 175 行与总表吻合，6 个建议暂缓、21 个现行依据不足、148 个逐项待核，发行决定全部未确认 |
| 页面登记及资产 | 113 | 0 | 核 94 个页面与 19 组资源的登记、调用或静态使用。包括 704 个发布图名、HEIC 与 PNG 母版，未验签名包、解码或授权 |
| 工程、产品决定、导读及测试发布专题 | 55 | 50 | 依据静态实现、已记录决定和特定条件下的实测逐条判断，未把候选计划计作已验 |
| **合计** | **676** | **50** | 4,303 个不同的原件定位。核实范围、发现、证据、负责人和缺口可逐条反查 |

[初盘](register/REPORT.md) → [历史和市场再核](register-review/REPORT.md) · [页面与专题逐项复核](scope-qa/RESULT.md) · [五张关联页面](scope-qa/views.md) · [工程条目复核](engineering-qa/README.md)

首次盘点保留了 43 页历史提及。独立复核继续查到源文件和对应记录后，确认了这些引用的具体对象。两张专题报告的阶段数也有差异。复核时多球走位原文把 1 局写成 1 题，先退回待核。修正采集器、证据行和适用条件后才将这一条关闭。历史代保持原样。

## 这次增加的内容

- 一条完整的问题可以从选择入口查到实际操作、失败原因和下一步。同步部分明确区分开启云同步、合并游客和账号所有者校验。购买部分区分登录、系统同步、权益恢复与真实交易。
- 多球走位按局计次，常规每天免费 1 局，每轮 5 局。自由练习要有 Pro，进入第 5 局与耗尽额度是两个判断。新局按资格、预留、存盘、计次顺序处理。详见[控制器复核](engineering-qa/exception.md)。
- 调整模板同步分页的上界、凭据保存任一项失败的处理、每日清台草稿恢复与独立计次，以及离线账号能提供身份标识的说明。
- 专题的逐条复核记录见[操作旅程](journey-qa/README.md)和[技术实现](trace-qa/README.md)。下方链接打开本次交付代，查最新内容使用全书首页或条目 ID。

| 分册 | 主题 | 检索 ID |
|---|---|---|
| V02 | [我的｜收藏空了，怎么回动作库找原课](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.favorites) | journey.favorites |
| V02 | [动作库｜搜得到名称，换个球种就找不到了](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.lookup) | journey.lookup |
| V02 | [记录｜同一天练了很多次，怎样查后面的记录](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.pages) | journey.pages |
| V02 | [训练｜连练两节课，为什么只看到第一节开始](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.schedule) | journey.schedule |
| V02 | [练习｜只记得「第二球」，怎样找到两球走位](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.topics) | journey.topics |
| V04 | [今日训练有动作名，为什么动作库里可能少一项](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/trace.drills) | trace.drills |
| V04 | [一份官方计划怎样从目录进入训练推进](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/trace.schedule) | trace.schedule |
| V05 | [打三的翻袋备选怎样从搜索库序变成实际路线](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/trace.bank) | trace.bank |
| V05 | [走位解为什么超过了设定库数](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/trace.budgets) | trace.budgets |
| V05 | [每日清台为什么换了目标球，还会临时转自由模式](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/trace.daily) | trace.daily |
| V06 | [退出球桌三十秒后，为什么还留着一张桌](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/trace.cache) | trace.cache |
| V07 | [绑定微信或 Apple 时，怎样分辨已绑定、不可用和授权中](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.link) | journey.link |
| V07 | [离线时还能看见个人资料，为什么找不到账号安全](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.offline) | journey.offline |
| V08 | [登录后提示是否合并游客记录，两个选择分别影响什么](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.migration) | journey.migration |
| V08 | [同步显示没有新增，为什么另一台设备仍少了收藏](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.sync) | journey.sync |
| V09 | [点了 Pro 主按钮，怎样判断购买走到了哪一步](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.checkout) | journey.checkout |
| V09 | [恢复购买后仍未解锁，该核对哪个账号](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.restore) | journey.restore |
| V10 | [通用设置里找不到语言，怎样判断版本和回退结果](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/journey.language) | journey.language |
| V11 | [走位耗时报告里的零毫秒和并行区段怎么读](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/trace.profiler) | trace.profiler |
| V12 | [一份候选包能证明哪些发布条件](../../../docs/handbook/editions/b339636a25c1d0a3bc75/index.html#item/trace.identity) | trace.identity |

## 自动维护与验收

1. [会话规则](../../../AGENTS.md)对开发任务统一要求开工查询与交付前收尾。最近一次已有工作树变化也纳入检查，不依赖 Git 提交。脱敏的任务说明与自动发现的全量差异分开登记。主控收尾时不会批准新事实。
2. [全新会话](fresh/RESULT.md)独立查了五个问题，复核三次无变化收尾，均复用同一代。新会话发现开工搜索“多球走位”被相同题库的不同规格挤占，已改为首屏分组。[改后实查](control/start.json)同时返回题库、额度与入口。该会话核对的是补充自由模式例外之前的代，最终代另行验收。
3. [真实补证](control/exception.json)增加四段控制器证据后，本条和 4 个上下游关联项进入复核。工程采集器正文接着修正，触发该组 17 张卡复查。逐条核对后 [5 条补证记录重新绑定](control/final.json)，购买恢复继续待核。原件、补证、处理器或直接依赖变化各有单独证据。
4. [74 项测试](control/tests.log)全部通过，含同轮钩子、不同会话的说明归属、审核账本损坏、原件漂移、遗漏补查及暂停。[完整核差](control/verify.json)与增量结果一致，盘点 20,257 个文件，未发现过期或缺失输入。报告内 pending 表示因输入变动而失效的条目，产品层待核与冲突另看[实时工作队列快照](control/todo.json)。
5. 本机离线浏览器按 1360 和 390 像素宽度检验搜索、分册、使用场景、证据范围和待核筛选。[窄屏核验页](control/reader/status-390.png) · [桌面专题入口](control/reader/journeys-1360.png) · [打印稿页数和文件摘要](control/print.json)。十二册导读 26 页，会员分册 17 页。打印稿绑定本代，后续资料更新需重新导出。
6. Codex 项目钩子已配置，隔离输入重放验证了补丁和 Stop 的补查。是否在客户端实际运行取决于钩子信任。[信任规则](https://developers.openai.com/codex/hooks/#review-and-trust-hooks)要求用户审阅非托管钩子。未替用户设置信任。当前工作区不依赖这一步即可按规则收尾。

本轮未执行用户真机、生产服务、商店、签名包或正式交易操作。剩余 50 条由 19 项发布检查、15 项候选测试及 16 条专题组成，跨条目可复用同一批有效证据。两处冲突分别是初级蛇彩单课首发权限和球房选择页正式入口范围。
