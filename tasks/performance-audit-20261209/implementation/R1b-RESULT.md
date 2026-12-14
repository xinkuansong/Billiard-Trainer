# R1b 实施交接

> 当前状态：已集成；8个逻辑方法已有分轮通过证据，关键材质与释放路径在Pad17复验通过。画面复核及G4仍待完成，G5后置。下方首段保留最初交接时点，后续实际结果见文末。

状态：已实现，等待主控集成、构建、运行与视觉验收。B00 前置证据已读取：主树 `output/performance-wave1-20261209/b00-r1-evidence/evidence/test-summary.json` 为 6 passed / 0 failed / 0 skipped，result.json 为 succeeded；这不是本批验证结果。

仅写独立 d04c 树 `MobileReferenceLighting.swift`、`ClothAppearanceTests.swift`，未改工程/生产导航/布局。未自行构建、运行 App/设备/测试、提交。源码基线 c9a35029451b7648a63532272dfed29173fceeea。主控可单独集成这两文件，D1 文件与报告另交。

## 实现与不变量

- 两个 writer 均进入 `submitClothAlbedo`。材质持有 weak-owner 标记与实际提交值；owner 不匹配（含潜在 copy 元数据）视为未初始化。不建全局材料字典。
- `applyClothBounce` 在 NSValue 创建之前比较三分量，同值跳过；保留 shader contains 检查和节点遍历。线性颜色每次调用转换一次。
- `applyBall` 每次 shader 安装仍强制写绿色并更新标记；随后非绿台呢恢复会真实写入。未改 shader 文本、反射更新、主题/贴纸/阴影、动作或帧率。
- DEBUG writeCount 跟随每个材质，不依赖共享 reset、回调或 Published 状态。只统计实际 uniform 写入；安装和颜色变化可用前后快照分开计。原图对象的访问/事务线程边界不变。

## 新增测试与对照

完整 selectors、SHA 与待验项目见 `R1b-TESTS.json`。新增 3 个 Debug 测试：

1. `testClothBounceSceneEntrySkipsRepeatedWritesAndHandlesNewMaterials`：真实 scene applyClothColor 连续 120 次，每个真实兼容材质只增加 1 次写入；姿态/shader 不变。再走 configureBallInstances 新材质、P01 默认共享和显式隔离复制，证明首次提交与后续去重。
2. `testClothBounceMatchesOriginalWritesAcrossCopyAndShaderReinstallation`：所有颜色和原 direct-setValue 独立材料 oracle 比较三分量与 shader；共享子节点不重复写；材质 copy 独立首写；两次真实 shader 安装仍写绿色，恢复非绿再写一次；不兼容 shader 不写。
3. `testClothBounceSubmissionDoesNotRetainMaterial`：autoreleasepool 后 weak material 释放。

保留既有材质生命周期、亮度、跨管线隔离、实际 SCNRenderer 图像与绿色恢复测试。未删除断言、未增加跳过条件。新增测试受 DEBUG 编译边界约束，中央 Debug scheme 应实际执行并核 selectors 数量。

## 本地静态结果与待验

`git diff --check` 通过；仅两个授权源文件 changed。**尚未编译/执行**，copy/关联对象、释放、SceneKit 资源加载及所有数量断言必须由主控队列确认。实际 UI 消费者仍需每日清台 3D、设置换色与重入、新球/P01、iPhone/iPad Light/Dark 的原生截图和交互。

现有 ClothColorUITests 训练页部分有旧入口，不直接宣称它可用；预飞已给出相关 AX 和待核导航。本批未修改任何 UI 测试。若修改入口，先由主控冻结具体文件，保留业务断言。

回退单位为上述两文件中的 R1b 差异，独立于 D1。无帧率/耗时/温升改善承诺。

## 文件身份

- `CuePhys/Core/Scene/MobileReferenceLighting.swift`：`49fe3110f9909741249e743e611819033dd05b4ab855286b4c902b26a3e11499`
- `CuePhysTests/ClothAppearanceTests.swift`：`6871e722c85b8a381514c15019e3e96562967457b5355bfba19958b4bc0d2b21`

## 主控集成记录

已独立审读完整差异及新球/P01调用链，按原源码SHA核对后集成。仅测试新增实际材料数量与各阶段writeCount的JSON附件，生产与子树相同。Swift parse通过；8项定向测试已提交`perf-wave1-r1b-20261209-r1`，尚未宣称执行成功。身份见[R1b-INTEGRATION.json](R1b-INTEGRATION.json)。原120×K仅源码推算，候选计数待真实运行；不将二者都称实测。

## rail 夹具后续修订

旧测试在不支持 32 位浮点过滤的设备上无条件期待安装，已按主控授权仅修订该测试和 CryptoKit import；具体严格身份/能力分支、语法检查与最新 SHA 见 `R1b-BASELINE-TRIAGE.md`、`R1b-TESTS.json`。生产仍冻结，未运行验证；主控须在改前/候选使用同一修订夹具。

## 集成r2实测更新

8方法中7通过；实际材质写入与六颜色/重装/反射/临时俯视通过；默认材质释放夹具失败。改独立材质原/候选控制后待r4。 见[本轮完整结果](INTEGRATED-R2-RESULT.md)，原执行0/待执行描述为子智能体交接时点。生产文件在修订夹具期间未变化。

## r4归档更新

r4显式独立材质原/候选对照通过：120提交、候选metadata写1次；两支node/geometry/material在committed scope后均为nil，polls=0。生命周期附件为 integrated-r4-attachments/1E86AC39-207A-49F8-BC00-F4F3B6C29BBF.json。结合r2其余7方法，本批8逻辑均已有通过证据；旧隐式默认材质释放原因不据此单因归因。
