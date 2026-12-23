# 开发会话如何维护产品全书

[总入口](../CURRENT.md) · [独立复核和版本收件](../OPERATIONS.md) · [截至本轮的补证任务](OPEN.md)

## 每次任务由主控执行

主控完整读取 [product-handbook 技能](../../../.agents/skills/product-handbook/SKILL.md)，无需用户点名。每个开发任务首次写入前在本仓库根目录执行开工查询。只读、评估、暂停和限定范围以当次要求为准。结果包含当前代、缺口、过期数量和相关条目。briefs 给出与条目对应的摘要、适用范围、原件和关联对象，过期时隐藏旧结论。同一题库的多个规格合并展示，完整列表继续使用 find 分页。

```sh
python3 -IB scripts/handbook/session.py start '多球走位'
python3 -IB scripts/handbook/kb.py find '多球走位每天能免费练几次'
python3 -IB scripts/handbook/kb.py show engineering.access.quota
python3 -IB scripts/handbook/kb.py impact engineering.access.quota
```

跨会话追溯时，先用关键词或别名找条目，再用条目 ID、仓内路径、任务号或事件号精确查询 `changes`。不知道任务号时，从文件路径倒查，例如 `python3 -IB scripts/handbook/kb.py changes scripts/handbook/test_session.py --limit 4`。读回 reason、verification 和 session.paths，区分当次任务与工作区同时发生的变化。自然语言在 `changes` 里没有命中，仍要通过条目和路径核对。

在获准修改并完成验证后，主控合并子任务结果，交付前执行一次。按实际内容替换任务代号、修改原因、验证范围和仓内相对路径。路径参数可以重复。普通问答、只读核查与尚未获准的操作不执行此步。

```sh
python3 -IB scripts/handbook/session.py finish --task BOOK21.free-mode \
  --reason '区分常规轮长和自由练习' --verification '查过控制器，未运行购买流程' \
  --path docs/handbook/assessments/substance.json
```

- 看到 updated 表示更新了内部资料代，unchanged 表示复用现有代。registration 为 added 表示已记入该任务，recorded 表示相同记录已存在，none 表示没有对应的任务登记，fallback 表示补丁触发核差。用 kb.py changes 任务号核对原因和验证。自动观测到同一工作树的变化不代表全部属于该任务。重复收尾发现他人的新变化时，该差异单独入账。
- 查看 changes、affected、stale、pending、missing 和 late。needs_review 列出声明路径所涉及的过期项。unmapped 表示盘点发现变动但尚未关联条目。untracked_paths 表示本次声明而未被采集的路径，含刻意排除的进度文件和流程资料。逐项判断补主卡、补采集规则或记录排除理由。不要把敏感配置加入证据。已登记的构建配置只比较文件元数据。技能入口和工具文件记录变化，不当成产品事实。
- 更新包含本机工作树的已保存变化。自动发现新增、修改、删除和潜在改名，重采集条目、刷新正文和反向关系，保留历史，输出网页、目录和每代 pending.tsv。任务说明限定在传入路径。并行作业共用写锁，自动观测的差异可能包含其他任务。已由其他主控先收录的文件变更仍可补记自己的任务说明。纯决定、服务事件、已经消失的中间修订走[显式事件](../OPERATIONS.md)，勿把口头决定留在聊天里。
- tasks/product-handbook、生成站点、派生印刷稿和 PROGRESS 不作为产品原件反复触发。专题主卡、变更卡、核实结论与采集器另走专门检查。对同代完全相同的输入重复执行不再生成副本。
- 若发现新旧输入混杂、原件正在被改写、元数据异常，保留最近可读代，停止签收。retry 表示本次生成后又发现变化，待输入稳定后重新收尾。出现缺口时用 kb.py inspect 和 kb.py verify 复查。旧代保留已知事实，不能代表实时工作树。
- 本会话触发的是知识维护。用户没有授权时，禁止自动写发布回执、改商店、改应用、运行设备测试或批准产品决定。记录只收任务代号、相对路径、理由和必要的脱敏验证摘要。不要传设备标识、账号、聊天内容、凭据、原始交易或链接参数。

## 客户端如何接入

[AGENTS](../../../AGENTS.md)、[Codex 项目适配器](../../../.agents/skills/cursor-project-adapter/SKILL.md)、[Cursor 常驻调度规则](../../../.cursor/rules/00-orchestrator.mdc)和 [Kiro 会话协议](../../../.kiro/steering/agent-system.md) 指向同一份技能。主控开工查证，交付前收尾。运行同一次即可，不依赖提交，不向其他工程写入。在本机当前工作树内生效，其他副本需要同步规则、工具与相应资料。

Codex 还有一个[项目级补丁钩子](../../../.codex/hooks.json)。按 [Codex 钩子信任说明](https://developers.openai.com/codex/hooks/#review-and-trust-hooks)，非托管钩子需按定义由用户审阅并信任。未信任、客户端不支持或使用其他编辑方式时，仍执行上述主控流程。未改全局配置、信任设置或 Git hooks。

钩子收到仓内 apply_patch 的文件头后，仅为该会话该轮记录待检查的仓内路径，常规收尾成功时移除对应标记。若遗漏收尾，则 Stop 对同轮标记尝试本地核差。跳过规划模式、没有同轮标记、无关补丁、全书生成目录和暂停状态。钩子不保存提示词、工具原文、回答、原始会话号。没有轮次或没有可识别的文件头则不推测发生了修改。仅靠 shell、外部编辑或中断后的遗漏，由显式收尾或下一次开发核差捕获仍存在的差异。

要统一暂停写入，可创建空文件 tasks/product-handbook/PAUSED。恢复前核实暂停原因和权限。用户要求暂停后不得自行解除。

## 补证分工

每次开工和收尾都检查 `stage_counts` 和 `unassigned`。用 `python3 -IB scripts/handbook/kb.py todo --stage 待技术核实 --limit 80` 查看一组。六类含义见[维护手册](../OPERATIONS.md#待核条目如何分工)。新编号未分配时暂入待技术核实，同时列在 unassigned，不能当成已安排。核对下一项缺失证据后，在 [followup.py](../../../scripts/handbook/followup.py) 的 GROUPS 中按稳定编号登记或转组，重新同步并确认总数与完整队列一致。过期、冲突、已核不在六组内。旧版无标签时按旧版原文读。

## 如何把待核项关闭

1. 用 `python3 -IB scripts/handbook/kb.py todo --limit 80` 查看实时队列。可用关键词缩小到角色、主题、待核、过期或冲突。过期先核修订后的原件，冲突保留并列依据。确认一个结论不等于获准发布。
2. 新回执注明日期、版本、设备或环境、适用范围和例外，先写到所属专项。若旧结论内容改变，应修订主卡或采集器。更新 docs/handbook/assessments 下对应条目。checked 仅限可证范围，pending 要列缺什么、谁补、已核到哪一步。证据使用允许的原件相对路径和行号。旧代与旧回执不改写。
3. 收尾同步后查 show 的每个 claim。对原件变化和依赖导致的过期，由独立复核人检查断言并按[维护手册](../OPERATIONS.md)提交 review。检查补充证据、上游、反例和边界，取得最新资料代。若别的会话先写入，重新核对。
4. 仅对确实已独立复核的条目，执行下方签收命令。替换当前代、复核人代号和要签收的 ID。它只记录复核决定，随后同步才能刷新读者站。输入变动、来源缺失或断言未核时拒绝。常规开发收尾和钩子均不会签收。

```sh
python3 -IB scripts/handbook/assess.py --base 当前资料代 --reviewer reviewer.id 条目ID
python3 -IB scripts/handbook/kb.py sync --site
python3 -IB scripts/handbook/kb.py verify
python3 -IB scripts/handbook/kb.py changes 条目ID
```

旧输入字段和原件按资料代追溯，批准只对当时代次有效。离线网页和 PDF 都显示生成时点，实时查询优先用命令行。归档、采购、恢复、真机与地区批准仍按相应真实材料验收。
