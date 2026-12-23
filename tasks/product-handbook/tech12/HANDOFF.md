# 三批实测交接与全书回读

> 以下保留当批快照。最新计时训练、三处补图、显示差异与待核项见 [1411 和 1412 回读](plus/READBACK.md)。

2026-12-21 下午 · [全书入口](../CURRENT.md) · [技术复核原报告](RESULT.md) · [分项补证清单](../depth/OPEN.md)

**技术待核仍有 10 项。** 原来 12 项中的记录日历 guide.V03 和跨日、换区 T13 已按 [限定范围](RESULT.md) 结案。本次补进统计、切镜和购买实证，没有新关技术项。R01 写盘按批准的方案通过，导航仍有缺口。R17 暂缓。商店继续暂停。

## 如何解释 9 和 10

接收时报告的 `005a257a17d4b5b66b49` 和开工时读到的 `be8f5b55f3faa9cb73e6` 已落后于并行开发。后者 636 项来源或依赖失效。这两代的技术待核中，R01 与 guide.V04 因过期暂时移出，新增历史页 archive.dr.511.01 临时列入。所以有 8 项原技术问题加 1 项历史定位，合计 9 项。对比 [11 时资料代](../../../docs/handbook/editions/8bb0df02ac41da7750b6/index.html#status) 与 [补核后资料代](../../../docs/handbook/editions/630a1886ecc446482f65/index.html#status)，47 个待核编号逐一相同，R01、guide.V04 均在待技术核实内。

全书增加两页历史定位，分别为 DR-510、DR-511。876 项中 829 项在所列范围已核、47 项待核，冲突 0。3,771 条断言已复核，不代表所有产品功能或发行条件都已验证。

## 三个独立快照

| 任务 | 输入摘要前八位 | 通过 | 原图 / 界面树 | 本次采用的证据 |
|---|---|---:|---:|---|
| [1395](history/REPORT.md) | c548bf7b | 36/36 | 93 / 62 | [记录日历](../../../output/product-handbook/tech12/history/index.html)有 21 组业务画面。第 59 天可看、第 60 天普通身份受限，模拟 Pro 可看。只读行另计。 |
| [1396](after/REPORT.md) | 19d4bbf7 | 7/7 | 10 / 7 | [修后回归](../../../output/product-handbook/tech12/after/index.html)覆盖迁移、周起点和计时。旧游客断言只查导航，跳过后仍有虚假摘要。 |
| [1397](guest/REPORT.md) | 7e1c82d5 | 10/10 | 10 / 10 | [前后对照](../../../output/product-handbook/tech12/guest/profile.html)及[控件树比对](../../../output/product-handbook/tech12/guest/compare.log)确认跳过无勾选，只选球种不填球龄，选完再返回才显示两项。 |

三个快照共 53 次执行、52 个方法名，0 失败、0 跳过。重复的游客方法在第三批加强了断言。113 张图、79 份界面树。复用各批已签收原件，不把不同包相加作为候选版通过率。三次临时设备与工作目录已归还。交接方核对的 2,014 个摘要不含三份摘要清单本身。

每批结果目录含 `cases.json`、`index.html`、`bundle-fingerprints.jsonl`、`cleanup.log`。原始包、日志及签收单按批次保留。

| 任务 | 逐项 | 原始包 | 日志 | 收据 |
|---|---|---|---|
| 1395 | [方法](../../../output/product-handbook/tech12/history/cases.json) | [原件](../../../output/product-handbook/tech12/history/remote-v03/evidence/tests.xcresult) | [执行记录](../../../output/product-handbook/tech12/history/remote-v03/evidence/tests.log) | [签收](../../../output/product-handbook/tech12/history/remote-v03/cleanup-receipt.json) |
| 1396 | [方法](../../../output/product-handbook/tech12/after/cases.json) | [原件](../../../output/product-handbook/tech12/after/remote-after/evidence/tests.xcresult) | [执行记录](../../../output/product-handbook/tech12/after/remote-after/evidence/tests.log) | [签收](../../../output/product-handbook/tech12/after/remote-after/cleanup-receipt.json) |
| 1397 | [方法](../../../output/product-handbook/tech12/guest/cases.json) | [原件](../../../output/product-handbook/tech12/guest/remote-guest/evidence/tests.xcresult) | [执行记录](../../../output/product-handbook/tech12/guest/remote-guest/evidence/tests.log) | [签收](../../../output/product-handbook/tech12/guest/remote-guest/cleanup-receipt.json) |

## 后续已有实证

- **T03**　[统计专项](../../test-plans/TP-StatisticsInsights.md#L29-L37)和[65 项结果](../../../output/stats-insights-20261221/mini5/summary.json)为独立快照。点选末月为球台 7 分钟加认知 3 分钟，全年 34 分钟。十种模拟的回填样本另计。仍缺同次编排、后台切回、保存和统计对账。
- **T04**　[共享切镜](../../camera-stance/ROLLOUT.md)采用俯身 1.025 秒、起身 0.95 秒的基准。查过 [76 项内核测试](../../../output/local-test-runs/5d305f1269ec4e309ab1c0f62a584b3e/evidence/tests.log)及[187,680 对姿态](../../../output/camera-stance/rollout/equality2.log)。推广后各页实际持触、回放、末笔输入与帧表现待验。额外退台仍暂缓。
- **T08、T09、T10、R14**　早期五次手动同步未找到终身交易。后续[普通入口购买及原账号重登](../../PRO-1220.md#L138-L146)已核原机开发包 Sandbox。重登当时由用户确认，冷启动有同归属有效交易，无重复购买和交付。新购后的自动识别不解释原来的失败。仍需有效交易下的手动恢复、异机、退款撤销及同一候选的权益对照。

## 其余技术项的下一步

- R01、R10、T01 至 T04 复用同版候选。R01 的 221 项写盘清单不重复审批。三处导航独立原图仍缺，按[八组宿主](qa/hosts.tsv)核覆盖后再决定更新签名。游客补飞行模式空安装和三档数据。课程补双身份五课完整训练与只保存一次。
- guide.V04 复用[蛇彩模型和课件证据](training/STATUS.md)，教练补实桌架杆、容错。T08 和课程共用身份及计划入口证据。
- sync.coverage 复用[离线对账](service/REPORT.md)，仍需目标环境索引与异机补拉。T15 复用[双语桌面走读](access/PILOT.md)，留独立测试者在获准的环境实走。以上均未在这轮启动。

## 复核和归档

[历史](refresh/archive/README.md)、[页面及资源](refresh/views/README.md)、[其余专题](refresh/topics/README.md)分别检查。逐条比对来源、断言输入和补证后合并，3,728 条得到本次复核，43 条沿用有效结果。724 项补证经核对，只有 423 项签名需要更新，见[对应复核人](refresh/renewed.json)。其余未重复签收。[同步结果](refresh/synced.json)仅限工作版。

17 时 17 分登记后读回 [e8ace64ba4d5c83fafe9](../../../docs/handbook/editions/e8ace64ba4d5c83fafe9/index.html#status)，与 630a1886ecc446482f65 的条目和输入一致。[收尾记录](refresh/finish.json)中 BOOK22.handoff 仅登记一次。流程文件不作为产品事实，SOURCES.tsv 的锚点由采集器消费。[全量核对](refresh/verify.json)覆盖 8,305 个原件及片段引用，增量与完整采集一致，过期、未复核、缺失、未分派均为零。复用了已有的测试记录，未运行产品测试、构建、外部服务或设备操作。

从仓库根运行 `python3 -IB scripts/handbook/kb.py changes BOOK22.handoff` 追踪本次登记。用 `python3 -IB scripts/handbook/kb.py todo --stage 待技术核实 --limit 80` 和 `python3 -IB scripts/handbook/kb.py show inventory.testcase.t08 --json` 回查当前资料。若有后续开发，先核对来源有效性。工作版与早先生成的 PDF 各有时间戳。
