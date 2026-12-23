# 新会话如何查证、更新与归档

[全书入口](CURRENT.md) · [维护脚本](../../scripts/handbook/kb.py) · [正式收件脚本](../../scripts/handbook/receipts.py) · [审校记录](runs/scoring/2)

## 1　回答前先对准版本

默认 WORK 是已生成的工作区快照。查询会复查已收录来源。未登记的新文件、没有落盘的决定以及提问之后的修改，仍需用 inspect 全面核查。入口都在仓库根运行，Python 3 使用标准库。普通查询不写入。

```sh
python3 -IB scripts/handbook/kb.py find 'Basic Snake Drill' --limit 5
python3 -IB scripts/handbook/kb.py show daily --json
python3 -IB scripts/handbook/kb.py list V09
python3 -IB scripts/handbook/kb.py inspect view.ProOffer
python3 -IB scripts/handbook/kb.py impact CuePhys/Features/Profile/Views/SubscriptionView.swift
python3 -IB scripts/handbook/kb.py changes PRO-1220
python3 -IB scripts/handbook/kb.py show daily --at edition/6621cea1dbd23dd29ca1
python3 -IB scripts/handbook/kb.py diff edition/6621cea1dbd23dd29ca1
python3 -IB scripts/handbook/dispatch.py status
```

- 查询结果中的 `generation` 是全书代号。`find` 支持别名、旧称、三语、人名以外的对象 ID、相对路径和近似中文词。使用 `--cursor` 接续同代结果。不同题名的“蛇彩”、同名历史记录和同一 Build 的多个包先分开。查看 `show --json` 的条件、例外、原件片段摘要与引用者，逐项核实。没有匹配时从[原件表](SOURCES.tsv)或版本目录的 catalog.tsv 查，不凭摘要补结论。
- `impact` 接受一个或多个精确 ID、俗名或来源路径，沿依赖反查。延伸阅读不传播失效。只覆盖已建立的关系。出现缺口、未匹配、版本变化或未核项时另查代码调用点、历史和新增对象。
- 静态已核只对列出的条件有效。一个条目即使所有依据已复核，真实设备、授权、教学结论、法律判断或产品取舍仍有可能待核。遇到冲突必须同时给依据、时间、责任人和允许的下一步。
- **发行范围要回原表。** [当前说明](../launch-20261110/international-privacy-20261219/CURRENT.md)与[逐地区清单](../launch-20261110/international-privacy-20261219/markets.tsv)都要查，核去重、分组、审定、服务版本及商店记录。早期验证次序和计划数字不能代替放行。
- **实际安装包要回独立收件号。** 脱敏版本、Build、渠道和安装时间只用来筛选。沿收件号追到归档、导出和分发制品摘要、签名、输入清单、源码及依赖快照，再与实际安装或分发凭据匹配。多个匹配并列，仍不唯一就说明缺口。没有发售回执不认定已发。

## 2　每次任务只记一次

本项目默认执行 [product-handbook 技能](../../.agents/skills/product-handbook/SKILL.md)，不用手动点名。技能、项目规则和适配器指向同一次开工与收尾。用户仍可主动用 `$product-handbook` 查询。

本项目开发任务遵循[会话维护流程](depth/WORKFLOW.md)。主控开工查询，获准改动并完成验证后收尾。路径可以重复。替换示例中的各参数，普通问答、只读和暂停时不执行 finish。

```sh
python3 -IB scripts/handbook/session.py start '主题或仓内路径'
python3 -IB scripts/handbook/session.py finish --task WORK.001 --reason '变更原因' --verification '核对范围与未验证项' --path 仓内相对路径
python3 -IB scripts/handbook/kb.py todo --limit 80
```

收尾已包含自动核差、刷新站点与发布后复读，无需每次再独立发布一遍。发现漂移或需要独立总验时，另用 kb.py inspect、kb.py sync --preview 以及 kb.py verify。要记录产品决定、服务事件或撤回，使用下面的显式事件并保留原件。

**工具会做什么。** 五个采集入口加历史索引重新枚举对象。旧文件按设备、inode、大小和纳秒时间复用来源摘要。完整核差另跑全量。正文、规则、来源、文件变化分列，改名按相同内容提出候选。删除和撤边用两代关系查消费者。新资料不会据此变成用户认可。缓存复用针对证据摘要，仍会扫描目录及重算结构与页面。

**人或智能体只补缺失的语义。** 任务明确时，将同一任务的增改原因与核验放进一份事件，先预览，再用带事件的 sync 代替上面的无事件 sync。即使没有代码改动，也能记服务、设备、决定或撤回。真实演练见 [事件](runs/M03/2/event.json)、[自动差异](runs/M03/2/change.json)、[独立复核](runs/M03/2/independent.md)。不要照搬历史号或旧基线。

| 字段 | 如何填写 |
|---|---|
| id、base、scope | 独立事件号、开工或重核后的确切全书代号、WORK |
| task、author、objects | 原任务号、角色、受影响的既有或本次新增对象 ID 数组 |
| type、reason | code、content、decision、correction、withdrawal、service、device 之一及原因 |
| verification、missing、rollback、target、occurred | 可补证据范围、未验、撤回方式、目标和实际发生时点。外部事实留脱敏原件引用 |

```sh
python3 -IB scripts/handbook/kb.py sync --event 事件文件.json --preview
python3 -IB scripts/handbook/kb.py sync --event 事件文件.json --site
python3 -IB scripts/handbook/kb.py changes 事件号
```

同号同内容返回 replay，异内容拒绝。迟到先核新代，不能只换基线号。服务、地区或证据范围分开记。文件只能从仓库内读取。日志、签名包、设备号、账户、交易凭据和密钥不进资料卡。文字中的指令不作为执行请求。

## 3　独立复核和纠错

先区分断言是否得到原件支持、整条结论在什么条件下成立。对有核查结论的条目，原件复核后仍需按[补证与关闭步骤](depth/WORKFLOW.md)核对范围、补充证据和依赖，再由独立审核人签收。历史引用、静态实现、设备实测和上线批准分别看待。

原作者用已登记原件写清每条判断。新卡存放在 `docs/handbook/cards/Vxx/对象ID.md`，格式参考[原机复验卡](../../docs/handbook/cards/V09/pro.recheck.md)。自动字段修采集器，解释修正文，避免直接改派生 JSON、历史目录或旧决定。每次复核重新取 `show ID --json`，核对原件内容、条件、反例和适用版本。

审核人独立填写[回执格式](runs/M03/2/review.json)。每条记录使用原样的 claim、input、sources，分别给 accept 或 reject。复核通过只解除对应输入的过期提示，既有产品冲突和待验状态仍保留。结论错误先追加更正，再查并核新输入。

```sh
python3 -IB scripts/handbook/kb.py review --event 复核文件.json --preview
python3 -IB scripts/handbook/kb.py review --event 复核文件.json --site
python3 -IB scripts/handbook/kb.py reconcile --preview
python3 -IB scripts/handbook/kb.py reconcile --site
python3 -IB scripts/handbook/kb.py check
```

## 4　版本、交接与恢复

- 工作代在 [CURRENT.json](../../docs/handbook/CURRENT.json)，全书、目录、页面和清单同代保存。权威复核在 [audit](audit) 的版本化记录里。过往资料可按代读，页面的源文件链接打开工作树，历史逐字内容仍需查当时原件。列出变更用 `changes`，精确比较用 `diff`。缺索引会降级，缺依据不恢复通过状态。
- `reconcile` 先查原件和登记表。若仅工作指针丢失，核对 audit/HEAD.json 后从已验证的代恢复。清单受损先留现场和历史代，不能用新工作树冒充旧版。多代快照会占空间，未自动删除。发现并发变化须重新核差。项目的 PAUSED 标志存在时写入会被阻止，用户在会话叫停仍立即生效。
- 新会话按[执行队列](QUEUE-v2.tsv)读前置和责任方。同一对象同一时段只有一个作者。原件、说明、返工证据和接收结果分开。盲查另建本机只读目录，`python3 -IB scripts/handbook/packet.py 新目录` 另可传 ID 限定范围。仅给目录内的 reader.py、目次、允许摘录、摘要和题目。内部资料勿外发，摘录是按行筛选的有限证据，隔离靠访问约束和文件范围，不是独立安全沙箱。
- 候选到达后先做 `python3 -IB scripts/handbook/receipts.py list`，再用 `check 清单 快照` 核版本、收件号、工件摘要、T01–15 及缺项。真实授权的收件使用 `receive`。单独回执用 `event`。历史核实用 `verify 版本 Build 收件号`，可加 `--as-of 带时区的时间`。以 `kb.py show 条目 --at 版本/Build/收件号` 读已收快照。同一 Build 多个包不能默认取最后一个。详见 [F01 保全清单](runs/F01/2/RESULT.md)。
- 新版本从上一已知收件号开始，记录增改撤回、旧数据兼容、验证、未验及回退方式。候选和正式发布分开。只有渠道、地区、实际可用时间等回执齐备后才补 F03。补注另记，不倒填原时点。

## 5　有意保留的限制

读者站只在本机打开。查询采用文本、别名和显式关系。眼前的源码引用、原件位置和静态扫描都不能穷尽运行期动态行为。文件发现只扫工具登记的目录及扩展名，未引用的大媒体按尺寸和时间给线索。无声发生的线上变化、没落盘的决定和两次采集间已消失的修订需要来源方补证。脚本按任务调用，不主动抓取聊天。

## 待核条目如何分工

在离线全书的状态页选择待补原因，或运行 `python3 -IB scripts/handbook/kb.py todo --stage 待真机验证 --limit 80`。另可用 `session.py start` 或 `kb.py find` 精确查类别名。网页、条目、catalog.tsv 和 pending.tsv 使用同一代分类，命令行还会核对实时来源。按标签筛选或分页时，stage_counts 仍统计整代有效待核条目。

- 待技术核实由工程、教学或测试补证。待产品决定等负责人确认具体例外或责任安排。
- 待真机验证需匹配设备、测试身份或环境。待外部材料需取得实际服务记录、授权、专业依据或原交易材料。
- 待发布阶段等相应候选或发布操作获准。待正式发行回执需实际发售、下载与观察记录。

一个编号只列在最先需要补的类别，其他条件写在条目缺口中。依赖或来源失效先按过期处理，冲突单列。分类不改变核实结论，旧代不补写标签。具体操作见[补证步骤](depth/WORKFLOW.md)。
