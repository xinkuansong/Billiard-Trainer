# P36 / Pad P40 r4 准备交付

2026-12-09；同模型 Test Engineer。主控已批准26秒固定持触提案；任务副本及独立reader已封存，**未提交、未构建App、未执行原生采集**。生产与历史证据保持。实际视觉、性能G4/真机验收仍开放。

任务UI完整diff：[before.patch](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-preparation/before.patch)、[after.patch](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-preparation/after.patch)。只改 `runControlledCueHomeVisual` 的三行：hold12→26、schema4/新protocol、明确新窗口的caveat。原五请求offset、全部图/AX/raw字段、时间区间、至少两有效样本、3秒松手消失、3launch9stage、81目标附件、r3精确数值分支全部保持。窗口公式本身不改，结束边界随同一hold变为25.5；仍必须早于真实手势返回。

| 项 | SHA256 |
|---|---|
| before snapshot | `58ae50ba98542533104da2c0524508847d0911a4e87a6587afaec2ed607e9f59` |
| before manifest | `553842bc3e567c7886f9a4c48ae95cce2a4402717d6b6e65078bf1a95c157e8c` |
| after snapshot | `258a038c15b5aa26d29655906b70afc3ef2bbeab85aba0f83e91bf5daf5ba100` |
| after manifest | `561f67c1112c942903c22e743f19134c945d01f874007631c73e819fcfd007c9` |
| 两侧任务UI | `d2bb3eec22bef3a8dd9bfd91699f94c1f6fbb785f08c3f4164a0d831d1b5ee8a` |
| 源封存回执 FREEZE.json | `0c3f71d2a686c007bc5ce86ef248c3ba112fa8b42e2b7f270f21a8cd1a5db91b` |
| 准备目录 FILES.json | `5715fd4c6ff7aaa16152f043f1f0e9920a558a37b6b6e42602b6f0f75648a479` |
| 独立reader FILES.json | `1c1b973a73ccb377a6ed3a66c340a7b6a90cb9b650cab44a9d59babb3b8039b0` |

封存入口：[准备README](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-preparation/README.md)、[FREEZE.json](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-preparation/FREEZE.json)。canonical engine SHA核对后本地执行 verify→独立inode CoW copy→唯一overlay→全文件/执行位比较→seal→verify；每侧4916文件中4915不变，各自旧r3所有文件内容与完整mode前后不变。既有19项跨侧差异（12生产+7旧测试）逐项保持。新源分别在 `output/performance-wave1-20261209/p36-controlled-visual-{before,after}-r4-source/`，只读封存。未接触远端。

独立reader：[README](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-analysis/README.md)、[core.patch](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-analysis/core.patch)、[含测试完整diff](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-analysis/full.patch)。`read.py` 与r3逐字一致；receipt只更新新协议常量和明确结束窗；原ordered算法与raw/schema/身份/前缀/overflow拒收不变。来源绑定实际新snapshot/UI SHA，仅预留 `perf-wave1-p36-controlled-pad-before-20261209-r4` + 原Pad selector。其他三job尚未授权绑定，不借用旧取消结果。

实际已运行的验证：

- 完整UI overlay Swift语法parse exit0；不是App类型检查或原生运行。
- 原r3真实Foundation数值执行器重跑：同61组原文候选61精确，旧转换6失败；原21个正反例全部符合预期。已核新源中的helper与该执行器提取源逐字相同，保留二进制/source/input SHA和全输出。[STATIC-CHECKS](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-preparation/STATIC-CHECKS.json)。
- reader **13方法通过**：[SELFTEST.log](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-analysis/SELFTEST.log)。覆盖完整合成81附件/9stage/3launch与原Swift重放、旧job/旧reader/混合协议拒绝、25.5相邻binary64边界、真实返回排他边界、2与1有效组、字段缺失/顺序/raw绑定/非有限/Bool/前缀/overflow。合成时间明确调整为26秒夹具，不改任何实际记录。
- r1/r2/r3旧reader的固定FILES SHA及全部声明文件内容/执行位核对一致：[旧工具验证](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-preparation/HISTORICAL-READER-VERIFICATION.json)。

旧897/899失败、901–903/905取消不改写；905没有任何原生执行。26秒来自实际采集开销预算，不能保证后续通过，也不代表原12秒协议、原时点画面或性能收益。主控独立审后只先发Pad-before pilot；完整原件/原图到达前不计视觉验收。准备已停写。
