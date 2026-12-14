# PAIR1 输入与事务定向诊断 r1

2026-12-10。主生产保持首轮12文件。本轮仅在独立任务源码增加被动记录，解释正式PAIR1的Daily输入差异和Arrangement事务epoch差异。原正式拒收保留；诊断增加的CPU/锁/时序成本不计入G4收益。

## 执行范围与实际状态

只选择原Daily及Arrangement两个方法，原业务动作、强断言与逐字段比较保持。完整运行预期为2通过/0失败/0跳过，35回执、54状态、19计时窗、4次启动及4份finish图；键盘/来源几何证据仍必需。数字是合同，未运行不能算实际结果。

| 侧 | 实际冻结源 | 当前状态 |
|---|---|---|
| 原版 | `a8c6f5c669a018eb2d0b2d98ac0728c9f9446634058e031e66ebcb1d238d62da` | seq919构建exit0、UITest实际2/0/0；诊断宏未进入实际编译，明细缺失，诊断拒收 |
| 候选 | `d09f4989e104debb1c789db43ed0fafe628c1392231d17bb6ff5f673cc38ffef` | 未提交，先审原版原件及诊断完整性 |

两侧各4921文件，沿原r10完整源，仅8个既有文件变化及新增1个helper；跨侧仍恰原批准12生产文件。准备合同要求App/UI Release追加诊断宏、extension保持原条件；实际构建证明前者未生效，不能由准备文件和parse通过推定诊断已开启。

## 实际执行与拒收

原版seq919的Release构建exit0；iPhone 17 Pro／iOS26.2实际执行Arrangement与Daily，两方法分别127.909秒、134.891秒，2通过/0失败/0跳过。这是流程执行时间，不计性能收益。原件1349件的canonical回执已复核；导出保留35份原始回执和4个runID/PID身份、4张终态图。终态图本轮未另作视觉验收。

冻结诊断consumer实际exit2，两份业务报告都因缺少`pair1Diagnostic`拒收；编译配置守卫也拒于`diagnostic target scope mismatch`。主控逐份核35回执均无该字段，9条App/UI/extension实际swiftc记录均只有`G4_NATIVE_UI`。因此没有本轮实际输入/事务明细，不能解释原PAIR1的差异，更不能记为正式三轮样本。

已定位生成链断点：两处`project.yml` Release条件存在诊断宏，但冻结`project.pbxproj`没有；真实`make test`直接使用现有工程，未执行独立的`xcodegen`目标。[独立复核](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-before-independent-review/REVIEW.md)另确认新增helper的FileReference/BuildFile/group/Sources均未接入，PBX与旧r10逐字相同。主控全文审读并核8件独审产物。旧源码、原件和reader拒收保持；候选r1未提交。后续须在新任务源封存前同步生成工程及源绑定，再核真实编译条件和完整回执；不能删除诊断字段要求或把宏补写进旧日志。本次未准备新修订。

[主控拒收证据](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r1-run/ROOT-REJECTION.json)、[实际consumer结果](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r1-run/before-review/RESULT.json)。导出前后原件SHA、字节、完整权限和成员保持一致。独审停读后已通过标准complete/预览/精确清理收尾；原fetch回执先行留存，seq919远端build/source及自有snapshot已回收，原件保留。回读确认自有设备已deleted、无租约且simctl不存在；seq914/913源锚与另外3台受保护Booted设备保持，远端可用16997163008字节。见[收尾回读](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r1-run/before-close/readback.stdout)。

## 已完成的准备及纠错

主控完整读准备、reader增量和编排，核r1的146件交付。原业务归约/比较保持，诊断字段不删除后交旧reader；独立版本要求该字段并按实际side/selector/runID/PID与原完整LEDGER检查累计前缀。作者215离线项及15 Swift parse、独立14组检查各自记录，不冒称原生执行。

首版把物化输出放在封存包内，移到工作副本后运行合同却仍指原包路径。独审拦截；[r2仅改路径](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-integration-r2-preparation/README.md)，输出与合同固定到独立任务目录。主控核97件r2、191件r1独审及5件r2独审；路径增量作者14项、独立7组通过。原失败和r1封包保持。

主控实际执行r2应用脚本，两侧复制/完整verify/seal/回核均exit0；源文件使用独立inode，准备包原SHA/bytes/完整权限仍相同。新源真实CLI补验为单侧bootstrap exit0、训练跨侧比较exit0、错侧完整源exit2；4921文件绑定、原6种身份双射/歧义/7状态边界断言保持。以上输入是合成回执，只证明真实完整源与reader接通，不是App业务实采。

## 证据入口与边界

- [执行合同](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-integration-r2-preparation/RUN-CONTRACT.json)、[运行与提交记录](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-r1-run/ADMISSION.json)。
- [主控实际物化配对](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-integration-root-review/MATERIALIZED-PAIR.json)、[完整源CLI结果](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-integration-root-review/full-source-cli/RESULT.json)。
- [r1独审](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-integration-independent-review/REVIEW.md)、[r2路径独审](../../../output/performance-wave1-20261209/native-pair1-input-epoch-diagnostic-integration-r2-independent-review/REVIEW.md)。

没有输入重放、epsilon、epoch减偏移或业务字段过滤。控件尚无实例ID，事务只有直接caller，日志与业务snapshot不是联合原子；得到记录后仅判断证据所支持的第一个不同边界。单侧日志自洽不等于同输入、不等于原PAIR1通过，更不等于正式三轮或真机温升验收。
