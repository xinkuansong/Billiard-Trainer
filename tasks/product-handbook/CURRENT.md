# CuePhys 产品全书

[打开离线全书](../../docs/handbook/index.html)　·　[十二册导读](../../output/pdf/CuePhys-Guide.pdf)　·　[会员分册](../../output/pdf/CuePhys-V09.pdf)　·　[维护手册](OPERATIONS.md)　·　[批次状态](QUEUE-v2.tsv)

**内部工作版，2026-12-22。** v2.2.5 收录 876 个条目，829 条在所列范围内已核、47 条分六类待核，两处冲突均已解决。两份 PDF 保留 12 月 21 日上午 11 时的快照，后续补证请看网页和最新回读，磁盘上的实时改动用下面的命令确认。版本方案 v2.0、全书资料代、应用版本和 Build 各有独立含义。

[20 个使用与技术专题](depth/RESULT.md)　·　[六类补证清单](depth/OPEN.md)　·　[取整与十项复核](tech12/rates/RESULT.md)　·　[前批回读](tech12/focus/RESULT.md)　·　[1411 与 1412 回读](tech12/plus/READBACK.md)　·　[此前三批交接](tech12/HANDOFF.md)　·　[12 项技术复核](tech12/RESULT.md)　·　[权益定稿和前次验证](resolution/RESULT.md)　·　[自动维护规则](OPERATIONS.md)

**本次增补**　[训练成功率](../../docs/handbook-decisions/training-success-rate.md)统一四舍五入。1417 七项全部通过，整课 4/155 为 3%，单项 4/105 为 4%。另核跨年、编排与有效时长、蛇彩完整保存和精讲返回。[七项原件](../../output/product-handbook/tech12/rates/index.html)与[旧版差异](tech12/focus/percent/REPORT.md)分开。技术待核仍有 10 项，缺口见[后续清单](depth/OPEN.md)。

**核实范围**　在条目“查证范围”下看结论与缺口。历史定位只说明编号和引用关系。市场登记以底稿日期为准。静态路径不能证明安装包的实际表现。原件变化时复核状态会失效。

## 新会话先查什么

本项目的开发会话默认使用 [product-handbook](../../.agents/skills/product-handbook/SKILL.md)。直接描述希望改变的行为即可。主控在首次写入前查询，交付前核差并更新工作版。只读任务不写入。参阅[会话流程](depth/WORKFLOW.md)和[新会话实测](skill/RESULT.md)。

在项目根目录运行。当前来源失效时以原件和最近决定为准。引用时附上条目 ID、版本范围、条件、原件位置和缺口。

```sh
python3 -IB scripts/handbook/session.py start '多球走位'
python3 -IB scripts/handbook/kb.py find '初级蛇彩'
python3 -IB scripts/handbook/kb.py todo --limit 80
python3 -IB scripts/handbook/kb.py todo --stage 待真机验证
python3 -IB scripts/handbook/kb.py show drill_c042 --json
python3 -IB scripts/handbook/kb.py impact view.ProOffer
python3 -IB scripts/handbook/kb.py changes pro.recheck
python3 -IB scripts/handbook/kb.py inspect daily
```

- 找入口、旧称、三语名称或历史编号，用 `find`。先看前三条，再读 `show` 的条件、反例和直接依据。交叉引用和影响范围用 `impact`。
- 查定稿时的实现或对比升级，指定 `--at edition/资料代`。查实际包须拿到版本、Build、收件号，核签名、渠道与安装记录。不能把工作版的结论转给旧包。
- 开发任务已接入[日常维护流程](OPERATIONS.md)，主控在交付前执行一次收尾。只读和暂停时不写。未使用全局钩子、轮询或外部索引。

## 各册从哪里读

| 册 | 从一个具体问题进入 | 条目 |
|---|---|---:|
| V01 产品总览 | [为什么首版聚焦这类训练](../../docs/handbook/cards/V01/guide.V01.md) | 192 |
| V02 功能大全 | [五个标签页怎样串起一次练习](../../docs/handbook/cards/V02/guide.V02.md) · [每日清台](../../docs/handbook/cards/V02/daily.md) | 7 |
| V03 界面交互 | [记录入口和两种详情](../../docs/handbook/cards/V03/guide.V03.md) | 105 |
| V04 训练教学 | [初级蛇彩的训练与权限](../../docs/handbook/cards/V04/guide.V04.md) | 118 |
| V05 物理算法 | [题库分档和判分如何区别](../../docs/handbook/cards/V05/guide.V05.md) | 16 |
| V06 场景资产 | [替换碰球音的影响](../../docs/handbook/cards/V06/guide.V06.md) | 23 |
| V07 技术架构 | [主程序、扩展与服务](../../docs/handbook/cards/V07/guide.V07.md) · [双端结构检查](../../docs/handbook/cards/V07/sync.coverage.md) | 6 |
| V08 账号数据 | [换机后少了一条训练如何排查](../../docs/handbook/cards/V08/guide.V08.md) | 13 |
| V09 会员商业化 | [买过又见购买页](../../docs/handbook/cards/V09/guide.V09.md) · [原机重登与权益恢复](../../docs/handbook/cards/V09/pro.recheck.md) | 9 |
| V10 国际化品牌 | [正式构建语言与官网差别](../../docs/handbook/cards/V10/guide.V10.md) | 8 |
| V11 质量测试 | [复验怎样留证](../../docs/handbook/cards/V11/guide.V11.md) · [帧率和能耗](../../docs/handbook/cards/V11/fps.md) | 174 |
| V12 发布运维 | [地区和服务边界](../../docs/handbook/cards/V12/guide.V12.md) · [确认安装版本](../../docs/handbook/cards/V12/release.md) | 203 |

每个对象只计算一次。V02 从使用流程进入，页面详卡归 V03，教学、权益、算法和数据各归对应专册。历史编号索引归 V01、V11。本轮覆盖与复核见[核验报告](depth/RESULT.md)。原版采集与排除边界见[首次成册报告](runs/Q01/2/RESULT.md)。

## 当前决策边界

1. [初级蛇彩 1.0 权益已定](../../docs/handbook-decisions/snake-access.md)。动作库单课免费，走位Ⅱ计划、练习栏蛇彩专项各需 Pro。候选版核验入口与教学表现，无须重做定价决定。
2. [球房风格](../phases/P5-angle-training.md#L145)按既有决定向正式用户开放，通用设置源码已接入。v47 的调试限定为历史标注。R01 与 R03 仍核对候选包和界面记录。
3. 工程配置 1.0.0 (1)，未取得可认领的正式候选和发售回执。F02、F03 等真实收件。商店继续暂停。冻结、用户确认、提审、放行沿用[发布总控](../launch-20261110/2027-01-01/README.md)。

[主方案](PLAN-v2.md) · [自动化合同](AUTOMATION-v2.md) · [跨会话指南](SESSIONS-v2.md) · [验收要求](ACCEPTANCE-v2.md) · [来源锚点](SOURCES.tsv) · [首代队列归档](QUEUE.tsv) · [恢复对账](runs/B01/2/RESULT.md)
