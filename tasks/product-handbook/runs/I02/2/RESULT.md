# I02 第二代 · 采集器与初级蛇彩试点

2026-12-21，WORK，main，提交 7087780f4fd396ed6fbf933cbb62e55e5f3a9647 和在途输入。依赖 [B01 第二代](../../B01/2/RESULT.md)，按 [PLAN-v2](../../../PLAN-v2.md#L80) 交采集器、自动采集测试证据及试点事实。Sol 的全量独立复核由总控另收，当前材料没有替该复核或分册签收。

## 接手与验证

- [content.py](../../../../../scripts/handbook/content.py) 提供只读 `entries(root)`，保留原 9 字段。课程、计划、初级蛇彩及汇总卡另给 `claims`。调用 `audit(root)` 得卡片、统计明细、缺口三份列表。缺口为对象、位置和原因。缺量时 `content.coverage` 转待核，查询端不得断言反查完整。
- [INPUT.tsv](INPUT.tsv) 列 2,787 个证据输入与工具文件的 SHA-256，采集后连续两遍读取一致。仅查存在的母版未作内容摘要。变更见 [CHANGES.tsv](CHANGES.tsv)。试点卡见 [c042.json](c042.json)。
- 从项目根运行 `python3 -IB scripts/handbook/test_content.py -v`。使用 `kb.trial(['content'])` 与 `kb.seek`，故障只把指定读取重定向到单文件临时副本。两次均 6/6，最后一次 12.412 秒，见 [最终日志](test-02.log) 和 [前一次](test-01.log)。[中间检查](trial-initial.log) 尚未接入题库，[题库接入后](trial-banks.log) 发现无独立结论的旧卡被降级，补汇总结论后[复查](trial-claims.log)无缺口。前次开发探查还发现过缺分隔符及把目录页误算进理论正文路由，均在最终试验前更正。
- [机械采集日志](evidence.log) 记录本次 `content.audit` 用时 2.448 秒，115 张卡。其中 113 个在架或在用对象，另有 1 张排除清单和 1 张覆盖说明。[测试明细](test-inventory.tsv) 按最多 8 门课程或 1 类分片，113 项映射、10 门下架及 5 份试录排除，合计 128 项。课程和计划行的 occurrences 为计划引用次数，正反向各 365。理论行是卡内关联数，题库行为球形或题目数，退役和试录分别为录制数和步数，不能跨类相加。

## 初级蛇彩的四条边界

1. [课程第 15 行](../../../../../CuePhys/Resources/Drills/positioning/drill_c042.json#L15) 的 isPremium 为 false。[详情](../../../../../CuePhys/Features/DrillLibrary/Views/DrillDetailView.swift#L76) 只在要求会员且用户没有会员时锁定，试打另经第 207 行入口。
2. [走位Ⅱ](../../../../../CuePhys/Resources/Plans/plan_positioning2.json#L7) 本身为 Pro。第 711、767、842 行位于第四阶段第 1 课专项、第 2 课热身和第 3 课热身，共用一个课程 ID。今日编排在 [第 292–300 行](../../../../../CuePhys/Data/Services/TodayTrainingScheduleService.swift#L292) 分开检查计划与课程。两份录制与试打文件字节一致，8 步和 5 步分别对应 9 张和 6 张精讲图。
3. [练习中的 snakePractice](../../../../../CuePhys/Features/AngleTraining/Views/AngleHomeView.swift#L65) 独立要求会员，由 [MainTabView](../../../../../CuePhys/App/MainTabView.swift#L219) 路由。旧任务 T-P18-29 要求课程收费，发布审核建议保留免费，[R03](../../../../launch-20261110/2027-01-01/README.md#L60) 仍待裁定。T02 课程过程和 T08 权益验收待原专项执行。X02 的隔离字段翻转改变了课程结论，未改变专项、详情条件、计划引用与计划准入依据。另一次在其他计划注入第 4 个引用，工具报告新增位置与偏差，保留原来的三处。
4. [CuePlanText](../../../../../CuePhys/Data/Services/CuePlanText.swift#L74) 中试点 plan_beginner 用 CuePlan-en.json 与 CuePlan-zh-Hant.json，普通计划用 CuePlan-计划ID-语言.json。核对源文件、包摘要与注册表。X14 译本子项损坏试点繁中副本后，该计划仍可读英文，课程原件输入未变，实际查询标出 content.coverage 和 complete=false。另验普通计划译本只改空白时摘要失败。X14 的移除索引与恢复演练另由 B03/M02 核验。

## 机械清点及未验范围

- 74 门课程、12 份计划、172 份译本、92 份在架录制、704 张精讲 HEIC，图片核对应清单摘要。10 门下架课中有 6 份录制仍有同名试打文件，未计在架。试录另列。PNG 母版仅检查被引用文件是否存在。未重做母版、视频或预览图审查。
- 12 篇理论按目录、练习入口、路由和视图正文核对，速查关联其余 11 篇。旧契约标签只作快照。题库 15 组分列网格、两球、三球、K 球、多球五档、跳球、扎杆、翻袋、解球、防守两种模式。按各类加载方式核摘要、计数、ID 及主要引用，未执行 Swift 解码、生成、判分、物理或教学复验。
- 静态检查不能证明候选包、设备、真实用户权益及发布状态。采集器以当前目录和文件约定为前提，格式或注册方式变化需重新核对。高风险判断及页面实测由对应专项负责。未改 App、资源、队列或全局进度，未提交。
