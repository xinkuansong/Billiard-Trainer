# v76 模拟器造数准备记录

> 本页保留首次准备时的历史状态。用户随后已授权连续执行；当前进度见[W8](W8.md)与[结果报告](RESULTS.md)，以下“暂停/未造数”不代表现状。

2026-11-27（北京时间）· **按用户要求暂停执行，先完善方案。无已生成并验收的数据集，无UI或性能测试结果。**

现行需求以[主方案v76.1](../../问题集合_v76.md)和[全训练数据集合同](DATASET-SPEC.md)为准。本文仅记录首次准备经过，不再作为旧版造数配比或测试轮数的执行依据。

## 已做与未做

- 已写`fixture/TabPerformanceFixture.swift`、`fixture/TabPerformanceBaselineUITests.swift`、`fixture/run.py`三个诊断草稿。仅复制到独立构建副本，原App业务源码未修改。
- 已尝试使用独立Bundle ID `com.youbilliards.cuephys.v76baseline`、离线身份和隔离存储构建测试包；未执行安装阶段。
- 源码解析通过，首次Xcode构建在后置资源检查处失败：快照漏带`.gitattributes`，xcodebuild退出65；外层工作流退出1。没有到达数据生成和XCUITest。
- 用户随后要求先完善方案，停止继续修脚本／复跑。草稿不足已明确列入数据集合同§7，恢复时先按新合同补齐并验收。
- 未造数、未触及用户真机数据、未替换原模拟器App。性能热点与48.06%仍仅来自此前真机诊断，不是本次模拟器结果。

## 原始证据

受管作业：`5cb73885e2da404dbe6841665b31e8f6`。

- [原始构建日志](../../output/local-test-runs/5cb73885e2da404dbe6841665b31e8f6/evidence/build.log)
- [工作流状态](../../output/local-test-runs/5cb73885e2da404dbe6841665b31e8f6/run.json)
- [输入源码哈希](../../output/local-test-runs/5cb73885e2da404dbe6841665b31e8f6/evidence/source-sha256.json)
- 诊断副本涉及的源码保存在同证据目录`instrumented-sources/`。

模拟器通过fleet借用小屏角色（iPhone SE3 / iOS26.3.1），因为标准手机已有评审现场。失败工作流已退出，未启动测试进程。已通过`local_test_lifecycle complete`关闭本轮作业，状态为`reclaimed`，回收本轮构建目录约1.39GB；原始失败日志与诊断源码证据保留，不操作其他设备或用户数据。

## 下一步

只在恢复执行后按W0a → W0b → W0c推进：先核全入口与存储，再生成并验证数据，最后做正式模拟器基线。不得直接运行旧草稿后宣称满足v76.1，也不得把两轮仅检查tab选中的旧用例当三轮页面就绪／性能验收。
