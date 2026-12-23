# 动作搜索与组合筛选

2026-12-18 · [三语方案](../PLAN-v1.md) · [界面标准](../UI-ACCEPTANCE.md) · [上批计划长标题](WAVE524.md)

## 74 个动作的四类名称

把简体中文原名、原 nameEn、繁中译名和英文译名分别作为查询。对照[原始清单](../../../output/i18n-20261213/wave64/470D/catalog/coverage.csv)校验源文件及译文摘要，按各动作完整标题独立算出全部应命中的 ID。动作库与自由训练选择器共用查询逻辑，两边互相比较时可能漏掉同一个错误。

[离线读回](../../../output/local-test-runs/b38fe1a6f7dd48c5a1892a0558a823ad/evidence/search.log)在 zh_CN、zh_TW、zh_HK、en_US、tr_TR、az_AZ 六个进程地区各查 296 项，两入口均符合完整结果集。各地一致后保存[逐项结果](../../../output/local-test-runs/b38fe1a6f7dd48c5a1892a0558a823ad/evidence/search.tsv)。保留原有包含匹配。以下 [7 项](../../../output/i18n-20261213/wave64/526D/verified.log)会找到多个动作。

| 查询 | 应返回的动作 | 复核说明 |
|---|---|---|
| 高桿跟進 / Follow Shots | c003、c015，繁中另有 c047 | 远距离练习也含该词，繁中的力道控制标题也含「高桿跟進」。 |
| 拉桿 / Draw Shots | c004、c017，繁中另有 c048 | 长距离拉杆和繁中的拉杆力道控制。 |
| 一库走位 / 一庫走位 | c005、c035、c036 | 高杆与低杆的一库走位均命中。 |
| 吃库分离角 | c083、c084 | 「不吃库分离角」包含查询串。两课含义相反，仍按各自标题和 ID 展示，不视为同义词。 |

[读回程序](SearchProjection.swift)现在同时核实全库和部分接入。去掉原有的已登记即跳过分支，让缺包、摘要不符、仅图、仅单语及源内容变化的检查继续生效。444 条源版本不符日志恰好是各地区主动替换 74 份源内容的反例。[结果校验](check_search.py)增加独立比对，[回归测试](test_check_search.py)覆盖双端同时漏项、多项及旧索引。全套[离线 360 项](../../../output/local-test-runs/b38fe1a6f7dd48c5a1892a0558a823ad/evidence/offline.log)与 UI 用例类型检查通过。

与[前次简中 Release](WAVE524.md)对照，[冻结输入](../../../output/i18n-20261213/wave64/526D/inputs.log)只改了 3 份测试文件。旧用例还按局部接入时的中文标题做断言，现在分别核对输入、原动作 ID 和所选语言的标题。未改名称、持久化字段、搜索排序或筛选规则。

## iPhone 16 · iOS 26.2 模拟器

[ZDHY 结果与 11 张原图](../../../output/i18n-20261213/wave14/review-zdhy/index.html)包含 3 项单元和 2 项界面测试，5 项通过，无跳过。快照 55da7dd368ca，[构建及结果核对](../../../output/i18n-20261213/wave64/526D/zdhy-review.log)覆盖 127 个回传文件。测试前后安装包摘要一致。[受管工作区已归还](../../../output/i18n-20261213/wave14/complete-zdhy.log)。

- [组合筛选](../../../CuePhysTests/DrillListViewModelTests.swift)按 74 个动作、四类名称和两种球种组合，共 592 次按本级检查，另有 592 次故意选错级别。固定分类和精讲类型，核对应出现或排除的 ID，返回名称仍为原中文。全量组合由模型测试覆盖。
- [动作库](../../../output/i18n-20261213/wave64/488D/pages.html#search-legacy)实际输入 3 个英文和 5 个中文查询，每次先加 77 验空态再退格两次。Straight Cue-Ball Push 与 Sending the Cue Ball Straight 都找到 c022，五分点与對角線控球都找到 c023。卡片按当前语言展示。两条较长英文在[控件树摘要](../../../output/i18n-20261213/wave64/526D/frames.log)里省略，单独核过原图和运行时完整输入值。
- [英文蛇彩](../../../output/i18n-20261213/wave64/488D/pages.html#search-both)用 tr_TR 作为地区参数。两个入口均按 Intermediate 找到 c069。自由训练中勾选后取消，搜索词仍在，未开始训练。逐帧结论见[界面复核](../../ui-reviews/UR-20261217-i18n-search.md)。
- 本批结束时[累计界面记录](../../../output/i18n-20261213/evidence.html) 1,091 条，按测试、机型和系统分组，502 组中 500 组最近通过。iPhone 17 Pro、iOS 26.2 的[两项帮助页用例](WAVE468.md)仍待同型号名额。未把模型测试计为界面实点，也未把真机输入法和读屏计为通过。
