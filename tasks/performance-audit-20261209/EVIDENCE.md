# 证据索引

证据等级与时效分别记录：当前源码事实不等于运行成本；历史实测不等于当前版本通过；报告摘要不替代原始记录。

| 编号 | 来源 | 时间/条件 | 可支持与不可支持 |
|---|---|---|---|
| E00 | INVENTORY.json、COVERAGE.csv | 2026-12-09当前工作区，逐源码SHA | 支持盘点身份；不证明代码已审查或设备运行该版本 |
| E01 | output/ipad-performance-20261208/wired-diagnostic/RESULTS.json；同目录三组trace/XML/metrics | 2026-12-08，A16 iPad27.2.1，有线+投屏+采样 | 支持活动CPU/GPU观察与短段Nominal；不支持正式显示FPS、未充电长时温升或设备倍率 |
| E02 | tasks/DAILY-CLEARANCE-DEVICE-PERFORMANCE-20260921.md、tasks/DAILY-CLEARANCE-FINAL-DEVICE-20260921.md；build/daily-final-device-20260921/read-recovery/ | 2026-09-21，iPhone16Pro，旧构建，供电/操作条件见原文 | 支持历史发热和恢复读取后的CPU/GPU分析；不支持当前包根因和收益 |
| E03 | tasks/DAILY-CLEARANCE-RENDER-FOLLOWUP-20260921.md | 2026-09-21，无线未充电固定合成运动，ABBA | 支持固定渲染场景约60FPS与提交实验；不代表完整游戏长局 |
| E04 | tasks/table-page-adaptation/SHOT-120FPS-IPHONE16PRO-20261115.md；output/shot-120fps-iphone16pro-20261115/followup/combined-summary.txt、analyze-combined.py | 2026-11-15，iPhone16Pro27.2，USB，分离角与走位 | 支持120请求与显示节奏区分、同窗提交/GPU/呈现关联方法；不支持持续120或与本轮GPU最大值直接作比 |
| E05 | tasks/render-static-cloth-20261126/PHONE.md；output/static-cloth-20261126/phone-comparison.json | 2026-11-26，iPhone16Pro，无线未充电，同包临时材质对照 | 支持运行兼容与探索读数；不同手动轨迹未冻结，未证明GPU净收益 |

所有路径相对仓库根。本次创建前已核对 E02 的read-recovery/verification.json、render-submission-summary.json，E04的combined-summary.txt，E05的phone-comparison.json仍存在并读回；其他原始文件需使用前按身份重新核验，不把索引登记视为全部重新分析。

新实验单独建目录，记录开始/结束、设备/包/源码、实际操作、冷热/供电、采样与导出状态及原件。原始失败不可覆盖，分析脚本与汇总同时保留；设备身份/个人数据不复制进公开报告。

E06 外部规范补核：2026-12-09主控读取[Apple Metal Feature Set Tables](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)（2026-10-23，第15页脚注6）及[supports32BitFloatFiltering](https://developer.apple.com/documentation/metal/mtldevice/supports32bitfloatfiltering)文档。支持“某些家族在iPadOS上有额外能力、须按运行查询”这一边界，不证明本机A16实际能力或当前App安装了哪条shader。

## 本轮静态证据

- E07：[逐文件覆盖](COVERAGE.csv)、coverage/D01–D06及页面子批JSON；文件完整SHA、审查方法和具体事实。与源码基线绑定，不代表当前安装二进制。
- E08：[跨域调用链](reports/X01-CROSS-DOMAIN.md)、[独立反证审查](reports/X02-REVIEW.md)及X02-EVIDENCE.json；8组定向检查，修正旧相机测试可达性论据，未运行测试。
- E09：[资源范围](reports/D00-SCOPE.md)、PACKAGING-REFERENCES.json、RESOURCE-INVENTORY.csv、MODEL-RESOURCE-METADATA.json；工程引用与文件元数据，非实际构建/加载内存。
- E10：[Profile补审](reports/D04C-PROFILE-SUPPLEMENT.md)、[History补审](reports/D04C-HISTORY-SUPPLEMENT.md)、D05-source-evidence及逐域证据表；同一文件跨域复核不重复增加主清单数量。
- E11：收尾时的VERIFICATION.json记录集合、SHA、tracked变更范围、报告链接/编号及覆盖一致性；这属于文档和身份检查，不是App测试结果。

本轮没有新增trace、xcresult或测试通过数；任何历史表中的耗时均保持其原设备、构建及时间窗限制。

## E12：计算量与效率深化（2026-12-09）

37个分域成本模型、每日输入调用链、51项发现映射和其余15项参数化成本。三子域沿用当前模型并行，主控串行收录，172项说明性算术复算；当前源码SHA身份与文档链接核验见[efficiency/VERIFICATION.json](efficiency/VERIFICATION.json)。[总评](efficiency/REPORT.md)、[计划](efficiency/PLAN.md)、[数量模型索引](efficiency/MODEL-INDEX.json)。无生产/测试改动、无新运行验证，不把逻辑次数/字节转换为FPS或RSS。

## P阶段方案证据（2026-12-09）

[分批总方案](planning/PLAN-v1.0.md)、[来源与版本](planning/INTEGRATION-SOURCES.json)、[290个关键片段索引](planning/ANCHORS.md)、[审阅记录](planning/REVIEW.md)与[规划核验](planning/VERIFICATION.json)。支持具体改法、边界与验证设计，不能证明优化已经实施或提升了FPS/温升。51发现/37模型去向完整；新增App运行、构建、设备采样均为0。
