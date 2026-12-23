# 产品全书 v2.2.4 · 操作补证与回读

2026-12-22 · [工作版](../../../../docs/handbook/index.html) · [原图、数字与录像](../../../../output/product-handbook/tech12/focus/evidence.html) · [全部待核](../../depth/OPEN.md) · [本次登记](../../../test-plans/CuePhys-1.0-focus-20261222.md) · [多球单项登记](../../../test-plans/CuePhys-1.0-rack-20261222.md)

**[内部资料代 63cf250653b559bb000d](../../../../docs/handbook/editions/63cf250653b559bb000d/index.html)**　876 项中，829 项在所列范围内已核、47 项待核，冲突、缺件与来源过期均为 0。待核分为技术 10、产品决定 2、真机 14、外部材料 9、发布阶段 8、正式发行回执 4。

**四个停点都有后续证据。** 从前五批排除 85 个已过方法。1413 有 5 项通过、1 项失败，1414 只复验失败的多球用例，1 项通过，两批均无跳过。六个方法合计执行七次。使用受管 iPhone 16 模拟器、iOS 26.2、隔离身份与空商品。未修改应用、仓内原测试、权益规则或成绩算法。旧失败记录保留。

## 上次停在哪里，现在知道了什么

| 项目 | 后续操作与结果 | 仍须区分 |
|---|---|---|
| V57 已练次数 | [七个状态](../../../../output/product-handbook/tech12/focus/evidence.html#count)显示厚球分离角控制从未显示次数到 1 次、2 次，进详情返回仍 2 次，删除回 1 次和无徽标。 | 只在隔离调试宿主统一存储和身份。主树旧宿主未修。真实训练、跨账号与持久化另验。 |
| 普通统计 | [点解锁再关闭](../../../../output/product-handbook/tech12/focus/evidence.html#stats)后仍锁定，历史仍是原来一条。界面提供的按钮标识是 pro.locked。 | 关闭购买页。没有发起购买或取消订阅。 |
| 角度返回 | [英文原图](../../../../output/product-handbook/tech12/focus/evidence.html#angle)显示返回后清空本题输入与结果卡，最近作答和平均误差保留。预测页 20 → 19，练习设置另列每天 5 题。返回取消后仍余 19。 | 1412 等待旧链接未通过。1413 记录当前行为，未改需求。整度误差 0° 和十分之一度 0.4° 符合[既有精度约定](../../../i18n-20261213/current/WAVE74.md#L33)。 |
| 多球换局 | [切镜后菜单仍开](../../../../output/product-handbook/tech12/focus/evidence.html#rack)。1413 等它自动关闭失败。[1414](../../../../output/product-handbook/tech12/focus/evidence.html#again)在原菜单内滚动可见「换一局」，触发限制，继续当前局保持原题与 3D，始终第 1 局、已用 1 局。重启余 0 局，试开进入购买页，关闭后仍余 0。 | 不用重开菜单。只改了测试步骤。重启没有核对球位，未覆盖完整 Pro 轮次、跨日和真实登录。 |

**会员目录**　[逐行对照](catalog.tsv)按重叠屏核对 30 个动作与内容编号。两端最后七项的名称与顺序均相同。9 个计划、8 个工具沿用 1411 的独立记录。逐项列出与逐项允许进入分别核验。[历史额度证据](quota/REPORT.md)保留临界与完整消耗、控制器与旧版界面的区别。

## 旧证据还回答了哪些问题

- [逐组核对](dosage.tsv)复用 1412 的 55 对图与树，11 条路径、114 个组位和 68 个历史球形标识均符合课件。初级蛇彩的 16 组共 160 球，四球同袋走位的 8 组合计 32 次。均提前结束。
- [暂停、组序和时长](duration/REPORT.md)显示暂停跨后台仍为 4 秒。总结显示不足 1 分钟，历史和统计显示 0 分钟。课表有 12 组，只录了定杆第 1 组。总结按命中率排动作，历史按课表顺序，组号能对上。
- [成绩原图](../../../../output/product-handbook/tech12/focus/evidence.html#rate)显示 4/155 的历史为 2%、统计为 3%，4/105 分别为 3%、4%。[源码与边界](percent/REPORT.md)记录截断、取最近整数和计算先后的差异。建议用同一方法按进球数与总数取最近整数，恰半向上，另列无目标量的展示规则。23/40 是算式推导。产品没有定过统一口径，本次只记录。
- [导航 13 宿主](navigation/REPORT.md)梳理至 1412，后续补证见上表。[输入差异](source-delta.tsv)按核查时的主树与冻结清单对照，不能认作当前候选。另列并行专项的 [73 份未直接关联素材](media.tsv)，包含计划、练习、模板、周训练、引导与启动静态画面。只核文件与使用入口。已关联的[现启动片](review/film/README.md)长 3 秒，旧片播放验收不移用。新换景三语资料保持候选，商店仍暂停。复核时品牌视觉标准第 19 行引用的换景预览总页尚未生成，页面锚点留给该专项补验。

## 下次从哪里继续

原 12 项中日历详情和跨日换区已在注明范围核过。另 10 项都还有验收条件，本轮补的是其中的操作与材料。未新增产品裁定、正式发布回执或人工签名。

| 待核 | 后续只补缺少的环节 |
|---|---|
| R01、R10 | 写盘 221 项已核。合并其他专项后的同一候选再补导航缺态、分屏、弱网、空态、跨年和必要的缺陷回归。签名要有真实覆盖记录。 |
| T01、T02、T03 | 空安装及飞行模式、完整课与图文顺序、滚动位置和单次落库、编排排序与跨分钟有效时长。百分比规则统一后只验边界。 |
| T04、T08 | 球桌持触、末笔与当前解、回放撤销及跨页隔离。补游客转登录、同身份跨项目扣次、完整轮次及恢复。 |
| V04、T15、sync.coverage | 需要实桌教练评估、独立者从零走审核路径或实际部署与异机验证。进入对应环节再协调。R17 按要求暂缓。 |

## 交接凭据

| 批次 | 结果 | 原始结果与环境 |
|---|---|---|
| 1413 | [5 过 1 败](../../../../output/product-handbook/tech12/focus/cases.json)，[1,478 份摘要和 34 对图树](audit.log) | [结果包](../../../../output/product-handbook/tech12/focus/remote-focus/evidence/tests.xcresult) · [控件树表](pairs.tsv) · [失败现场保留](../../../../output/product-handbook/tech12/focus/cleanup.log) |
| 1414 | [1 过](../../../../output/product-handbook/tech12/focus/rack/cases.json)，[1,318 份摘要和 8 对图树](rack.log) | [结果包](../../../../output/product-handbook/tech12/focus/rack/remote-rack/evidence/tests.xcresult) · [脚本差异](../../../../output/product-handbook/tech12/focus/rack/menu.diff) · [受管回收记录](../../../../output/product-handbook/tech12/focus/rack/cleanup.log) |

两批仅在中断后续传缺失的原件，核完完整指纹与方法列表才登记。远端和本地临时预算均归还。1411、1412 已归档，保留原设备且登记时各延长至至少七日。1413 失败设备和诊断目录保留，1414 临时设备已由受管流程回收。没有清理其他会话的工作。

[此前各批回读](../plus/READBACK.md) · [历史索引复核](review/archive/README.md) · [界面来源复核](review/views/README.md) · [训练](review/training/README.md) · [返回与计时](review/return/README.md) · [权益](review/access/README.md) · [多球与发布资料](review/rack/README.md) · [视觉定位](review/brand/README.md) · [历史复核](review/prior/README.md)

## 新上下文回读

主控执行 [BOOK22.focus 收尾](review/finish.json)，[全量重算](review/verify.json)与工作版等价。核对 8,386 份来源及片段，监测清单含 20,430 个路径。未签收的断言为 0，保留待核不代表已满足验收条件。过程文件不作产品原件，维护日志可查[批次记录](review/change.json)。

独立新上下文以「多球换局」和「初级蛇彩组序」查询，首条分别为 [V09](review/lookup.json) 和 [V04](review/lookup2.json)，再查原件，分别读回同局不加扣及 16 组 160 球的目标量和限制。另查[普通统计锁定](review/lookup3.json)命中 V09。[技术 10 项](review/tech.json)与[完整 47 项](review/todo.json)和六类清单的编号一致。网页沿用工作版，PDF 仍为此前快照。
