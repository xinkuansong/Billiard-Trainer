# P36 特写生命周期诊断

2026-12-09；当前仅任务隔离副本已准备、未运行。目标是解释现有未决位置差异，不能把诊断本身当成修复或验收通过。

Phone r5两侧9阶段中8组HUD窗口frame相同；候选第二轮第一人称三次均左移46.333333pt、下移23.333333pt。原完整scene/controls取值被snapshot API截到512字符，未得到首个placement与完整camera输入。Phone r6改完整element.value后仍在队列；原失败证据保留。

## 要区分的事实

- `isVisible`只表示偏好与snapshot，实际HUD还依赖felt、可用viewport、投影与placement；AX没有frame不能反推逻辑visible为false。
- 现有placement若previous仍合法会直接保留，不重新按当前focus排名；首次投影可能在completed-render更新前产生。
- A1a只减少同一MainActor回调的同步派生，不新增yield，不能仅因“更快”就认定nil→nonNil合并为原因。

## 任务副本与记录

只在隔离副本的HUD、projection observer、每日FreePlay接线增加有界只读诊断；V52追加一个测试。原placement、VM、门控、相机、输入与资源不改。原12个候选生产文件仍是r2冻结身份；改前对应c9a原文。

记录实际incoming Published值、原visibility变化、原previous写入前后、已有solver返回值及全量障碍物、stage/window/viewport、相机model/presentation与既有projectPoint输入；每个原observer一个非published稳定ID。无新增projection或placement调用、无业务状态重置、无每帧文件打印。

上限4096条、64身份，overflow直接证据失败；保留每可见epoch前8次placement、所有previous/result/场地几何变化、全部sink/visibility/lifecycle/actual-revision事件。明确统计有意省略的同结果placement；不声称保留全帧focus变化。矩阵顺序与逐项读取时刻有标注，不假称原子屏幕帧。

新方法每侧3次全新启动，各依次2D→第三→第一人称，12秒真实微拖按住；动作中无测试主动AX/截图，松手且原sticky消失后读取专用完整值。该协议没有旧1.5秒固定settle等待，与r5/r6采样时点不等同。诊断自身记录和框架AX仍有扰动，不能作为无探针CPU/FPS证据。

## 封存身份

- before `bf63fed0ffd282c31053b7b3a44f0f1089afc72e3d52847bc0846e25e65fc4fc`，来自原快照8ee60e62…；after `7f2d5e3a7dabbba0b86052444b41b69e00d6390872b79e230e02c277a6551439`，来自e430bc7f…。
- 公共补丁SHA `02b55d243f443050a380a1f529ca8b5ddbc5fdc85c22526d6219e00672497567`；各4916文件，仅四覆盖文件变化。反向补丁无fuzz/offset、逐字恢复来源。
- 唯一selector：`CuePhysUITests/V52DailyClearanceUITests/testCloseupFixture0LifecycleNonvisualDiagnostics`。一方法含九阶段，不写成九项XCTest通过。
- 默认队列engine仍为86ff43fe…；完整身份与反向证明在 `output/performance-wave1-20261209/p36-lifecycle-r1-preparation.json`。

主控已全文审补丁、schema与新测试，独立运行结构/源身份校验；Swift parse已过，未以此声称typecheck或原生执行通过。最终是否执行以及实际结果另追加，当前没有因果结论或相机/placement生产修复。

随后原版已以 `perf-wave1-p36-lifecycle-before-20261209-r1` 入队，序号881，仍为上述bf63fed0…快照和唯一selector，未执行。候选副本已封存，待当前任务归档释放容量后提交，不降低空间守卫。

候选现已成功入队，`perf-wave1-p36-lifecycle-after-20261209-r1`，序号882；仍为上述7f2d5e3a…快照和唯一selector。两侧均待执行。

## r1实际编译失败与r2任务修订

原/候选r1均在App类型检查失败，0测试执行；AimCloseupCoords:128/129局部vec函数被判为nonisolated，却调用了任务追踪器的MainActor数值转换helper。原件已分别归档p36-lifecycle-before/after-r1-evidence并SHA/receipt校验完成，未将此诊断工具问题记作生产回归。

新r2只将不访问任何共享状态的P36LifecycleTrace.number标为nonisolated，不增加跳转、不改投影/选位/手势或断言；候选同步当前D4两个raw恢复版本，其余生产保持。真正helper与相同局部SIMD调用经iOS17 Simulator目标独立typecheck通过（本机SDK，非完整App构建），证据p36-lifecycle-r2-typecheck。新双侧身份见output内p36-lifecycle-r2-FREEZE.json；需新轮完整构建和实际执行，原失败不覆盖。
