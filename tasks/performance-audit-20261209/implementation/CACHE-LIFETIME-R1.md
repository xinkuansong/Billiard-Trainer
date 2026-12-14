# A1a / D4 缓存生命周期定向验证

2026-12-10。用于补齐第一批缓存的实际持有、清空、重建与释放证据，保持原功能效果合同；不替代G4堆分配、常驻内存、进程峰值或真机G5。

当前结论：r2实际3/0/0及主控、独立复核均通过，三个定向生命周期/结果护栏缺口已闭合；r1原失败保留。以下准备、执行和返工段落按当时进度留存，以末尾实际验收为准。

## 准备与范围

[测试准备包](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r1-preparation/README.md)和[独立审查](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r1-independent-review/REVIEW.md)已由主控全文复核。只在隔离副本的两个测试文件末尾追加三个方法，原文件前缀可逐字还原；App、工程、宏和当前工作区测试均未改变。Swift parse及有限接口typecheck通过，后者不是实际App构建。

| 定向方法 | 要核对的行为 | 明确边界 |
|---|---|---|
| `ContinuousTrajectoryPreviewTests/testCompletedMemoMultipleOwnersWarningRebuildAndNaturalRelease` | 三份真实VM完成预测；内存警告清当前可达memo；重建前后完整预测、事件、意图、球桌及派生位值一致；分别清空旧持有并逐级移除owner后弱引用释放 | 测试额外的数组和回调持有者不是所有生产持有者的枚举；不证明所有VM销毁路径或堆净占用 |
| `BundleContentReuseTests/testContentContextSuccessFailureAndLastAccessOwnerRelease` | 坏JSON两次失败不缓存；修复后同context成功复用；最后访问闭包持有/释放；新context仍读取真实坏文件并正常释放 | 使用独立UUID测试资源；不是系统内存压力或全局缓存容量测试 |
| `BundleContentReuseTests/testArrangementContextsReleaseAfterSuccessAndThrowWithoutOverwritingDraft` | 普通/复用两组各六次真实服务操作；成功、权限拒绝、缺失内容及重试后context释放；完整排课结果等价并保留未保存的名称/轮数/顺序 | 正常服务保存可提交dirty字段；只核值未丢失，不声称保存后仍是dirty状态 |

D4三类实际解码计数预期为官方课6→2、模板4→1、动作库2→1；这是本次固定调用序列的断言目标，运行前不记成已测结果。预计三个方法分别输出8、7、13份累积阶段附件，须以实际xcresult核对。

## 冻结身份与执行

[运行合同](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r1-run/RUN-CONTRACT.json)：Debug、iPhone 17 Pro / iOS 26.2，精确三个selector，要求3通过、0失败、0跳过。独立源4916文件，snapshot `9d5c597a027e6182c9e240d4e5acdc542393baec56ecefb5381bba1be356b0ed`。执行器SHA `86ff43fe60db0ae0f3772e1cdfe5157d131b3868f88f43a1931e2b1f576e0e43`；真实编译须有DEBUG且无CUE_SCRATCH_QUIET。

主控已完成源码及清单验证；原生第二对D1/D5已严格通过并收尾，r1作业seq930（perf-wave1-cache-lifetime-targeted-20261210-r1）已执行并拒收，实际结果和夹具返工详下；r2作业seq931正在重测。测试使用受管新模拟器，不接触真实用户数据；正常App-host启动与“仅测试内存模型”仍分别看待。

## r1 实际结果：拒收并修订夹具

seq930实际构建通过；xcresult为3方法、2通过、1失败、0跳过，排课方法4条断言失败，runtimeWarnings为空。[原结果](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r1-run/after/review/RESULT.json)按原3/0/0要求exit2拒收，1266份原件保持不变。主控核12条真实Debug编译记录、28份具名JSON及各自完整累计前缀，所有原附件保留。

- A1a方法实际Passed：三份真实预测P=15/17/17；警告只清当前可达memo，重建后原精确断言通过；清VM后测试额外owner仍持有，移除最后callback后3弱引用均为空。完整prediction/派生位值是方法内断言通过，不声称从附件重算了完整物理结果。
- D4内容方法实际Passed：失败两次不缓存，修复后一次成功解码复用，最后访问闭包移除后释放；新context再次坏JSON失败并释放，解码累计1/2/3/3/3/3/4。缺失computed/null与对象不可达分别记录，不换算堆占用。
- D4排课实际失败：两个分支在save后取`template.drills[0]`，没有固定同一个fixture成员。bypass组payload剩余`saved-A/1/order0`，memo组剩余`saved-B/3/order1`；被编辑字段两侧before/after均保持`unsaved-row-name/7/order2`。固定期望要求编辑saved-A，三个payload断言及最终全状态比较因输入不一致失败，不能把这次比较当缓存回归或等价通过。
- 原12次操作返回/抛错后的context均已不可达，实际解码为原6/4/2、memo2/1/1，权限失败/资源缺失/有效去重重试各1/0/1；这些原观察保留，仍不把整项失败改成通过。

仅另版r2固定明确对象身份并补编辑前字段检查；原payload、完整状态、失败状态保护和释放断言全部保持。生产代码不变。返工写入FL-339及55-test-engineer v1.47；独审与新轮实际运行另记，旧r1永不改判。

[r1实际失败独审](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r1-failure-independent-review/REVIEW.md)已由主控全文审读并核11件封存文件。4条原失败完整保留；全状态原文差异除名称/轮数/order外，还含剂量解析带来的10个训练set，不简化成文字差异。独审明确旧静态预审遗漏了夹具选行身份，旧预审不回写。28附件以实际activity及累计前缀绑定，不以同毫秒timestamp的排序推断执行顺序。

r1已标准complete；失败临时设备确认归属、Shutdown、无租约/保护且原件齐全后，仅对该UDID执行retire和preview/apply，已deleted且simctl无。随后只回收自有build/source和未引用snapshot；三台受保护Booted设备不变、无活动/阻塞，收尾可用25,653,227,520字节。

## r2 准备

[最小修订](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r2-preparation/README.md)只有V54测试文件两段替换，新增13项夹具身份/原值前置断言；从原编辑开始到文件末尾逐字不变。主控核17件产物、20输入pins、精确正逆还原及完整补丁。新独立源4916文件，snapshot `f07c87c38c8d262bc4c68e880f2760cb4ccd5c1a46a0497ec661b846faa27bf6`，相对r1只有该测试文件变化；旧源和生产不变。独审准入已完成，实际三方法重跑中，不从准备通过推断运行通过。

[r2独审](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r2-independent-review/REVIEW.md)已由主控审读并核9件产物：原断言0删除，另4915源文件身份相同，原3方法和28附件范围不变。准入一次真实重测，已入队seq931（perf-wave1-cache-lifetime-targeted-20261210-r2）；编译与执行结果仍待。r1拒收和已通过的两个方法分别保留。

seq931远端实际3通过/0失败/0跳过，原件回传中；完整编译身份、28附件和全部结果断言的本地核验仍待，不提前关闭返工。

## r2 实际结果：三个定向方法通过

[实际结果](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r2-run/after/review/RESULT.json)已完成本地导出：3通过/0失败/0跳过、无runtimeWarnings；12条真实Debug编译记录及4916源身份吻合，126份原件前后不变。主控核28份附件逐值累计前缀及三方法结果，完整旧断言均实际通过。

两组模板输入现均编辑saved-A，保留saved-B；payload两侧都是`[saved-B,unsaved-row-name]`、轮数`[3,7]`、order`[1,2]`，修改字段before/after相等。原最终全状态、错误后状态不变及stale-title反例断言通过，未放宽参考或删除字段。12次操作context在返回/抛错后均释放；实际官方/模板/动作解码6→2、4→1、2→1，权限拒绝/资源缺失/有效去重各1/0/1。

A1a三份P=15/17/17的预测保持原警告清当前、重建、额外owner负控制及最后释放结果；D4内容失败不缓存、成功复用和最后访问闭包释放也通过。本次关闭的是这三个指定生命周期/结果护栏缺口；不证明所有生产owner、系统真实内存压力、堆净占用或完整G4。完整物理/DTO/业务全树是XCTest原精确断言通过，不伪称外部reader重放了未导出的字段。独立实际复核及标准收尾另记，旧r1仍失败。

[r2实际独审](../../../output/performance-wave1-20261209/cache-lifetime-targeted-r2-actual-independent-review/REVIEW.md)已由主控全文审读并核16件封存产物（含manifest）。实际3/0/0、28附件与activity绑定、同一A行的两组前置/后置及60输入身份均通过；126份原件保持。主控接受此次三个定向生命周期和功能护栏验证，FL-339本次夹具返工闭合，原r1失败不改写。

r2标准complete/preview/apply完成，自有临时设备已deleted且simctl无，远端build/source与未引用snapshot已回收；三台保护设备不变，无活动/阻塞，收尾可用25,575,452,672字节。随后A3已作为下一项独立原生作业入队，不混用两类数据。
