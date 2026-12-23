# I03 第二代 · sol-physics · 独立盘点交付

依据 PLAN-v2 / AUTOMATION-v2 的 I03 范围，已提交 `scripts/handbook/systems.py`。本批产生 15 张专题对象（V05 12、V11 3），46 条结论，涉及 23 个直接证据文件。所有卡状态待核，提交主控接收。输入文件摘要见 INPUT.tsv，逐结论证据与条件见 DETAIL.tsv，新增对象见 CHANGES.tsv。

## 覆盖分母

按委派明确的七条计算链为分母，七条均有专题入口。详细覆盖采用下列 15 个已分配对象作为本批分母，15/15 均生成结构化专题；这不是仓库内所有算法、页面消费者和测试用例的全集。

| 链 | 已生成对象 | 仍待补齐/复核 |
|---|---|---|
| 物理（ENGINE） | physics.model、physics.constants、physics.strike、physics.input、physics.playback（5/5） | CollisionDetector、CollisionResolver、AnalyticalMotion、Han2005、空间袋口混合步进与全部分支系数、轨迹插值和静止尾段尚需按符号分片。未逐调用点核定表面材料。 |
| 采样判分（BANK） | training.sampling、training.spatial、training.bank.judgement、training.separation.score（4/4） | 场景题实际入口全量、准度/瞄准等各题型阈值、准入数据总数与保存链未逐项串联。 |
| 走位（SOLVER） | position.search（1/1） | 实际页面各自覆盖 SearchParams、先验剪枝、代表解扰动、排序及保存字段须进一步串联。 |
| 颗星与翻袋 | navigation.bankkick（1/1） | 颗星各代公式、适用球形、不同反射搜索极限及 kickSolution 的实测判定尚需逐符号精查。 |
| 推荐（REC） | daily.recommendation（1/1） | 当前所有入口、合法目标、组合替代与规则状态及盘面保存链仍有缺口。 |
| 帧率（FPS） | render.fps（1/1） | 设置显示、松手保护、采样时钟以及各页面实例应再核。 |
| 验证 | verification.algorithms、verification.fps（2/2） | 测试源码入口已定位；未重跑 XCTest、未读取真机采集原始数据、未验证实机功耗或全部实际运行报告。 |

覆盖分母在本次计算链盘点范围内，不宣称代码全集、运行时可达路径或测试全集完整。需由主控将上述缺口传给 S03、V05、V11；其中 V05 需进一步注明模型假设、历史推导、真实球形和不采用方案，V11 须分别取历史运行证据和当前安装验证证据。没有依据动画反推力学真值。

## 自测

执行 Python 标准库方式直接导入采集器，调用真实 kb.validate、contract.normalize、contract.check 与 kb.stamp。逐条检查结论键全局唯一、来源可定位、行范围存在、关联无悬挂，并输出本批清单。原始 stdout 见 selftest.txt（15 卡、46 条、23 直接证据文件，PASS）。

自测证明数据结构、路径位置与摘要可以由现有消费者接受，本批未执行产品代码、构建、真机或模拟器运行。历史帧率数据仅据报告中的限定版本与条件，不把报告重新表述成当前测量。

## 文件约束

只交付 I03/2 与 systems.py。总控统一接收、更新队列和进度；本批不接管其他批次。
