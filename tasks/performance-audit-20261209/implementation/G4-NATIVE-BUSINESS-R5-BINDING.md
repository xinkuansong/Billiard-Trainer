# G4 Native 业务解析 r5 独立绑定

**新版本准备与本地自测完成，待主控审阅；本交付未运行 App。** 只新增 `output/performance-wave1-20261209/g4-native-analysis-r5-preparation/` 与本文。r4 封存目录、任务源码、主树生产/测试均未修改，无远程/设备/模拟器操作。

独立核实 root 的 `prepare_native_r5.py`、freeze、两侧 manifest 与原文：每侧 4,920 文件，与各自 r4 相比仅 `CuePhys/App/G4NativeMeasurement.swift:180` 一行由 `solved.prediction.recorder.duration` 改为 `solved.prediction.duration`，逆向替换完全还原 r4。跨侧仍为原 12 个生产差异，未增加生产改动。

生产依据：`ShotPredictor.swift:139` 的 recorder 是 `TrajectoryRecorder?`；`:141` 的 duration 是原有 `Float = 0`。普通 `buildPrediction:459–462` 和自由击球 `simulateFree:641–649` 将同一实际 recorder.duration 赋给 result.duration；`TrajectoryRecorder:291,311` 的 duration 为 Float，按记录帧时间更新。未模拟、错误或取消分支可以保留模型原默认 0；新 helper 没有捏造 0，也没有以该值证明模拟成功。现有 feasible / previewReady 守卫和数值精确比较均未放宽。

绑定仅接受：

| 项目 | 精确身份 |
|---|---|
| before snapshot | `1e6764eb8a607cdc242b3b6e9ad8fb91d79452674e4288c157c84d765a6ce7a2` |
| before manifest SHA | `cb89e97e6d2d77485273cc3d23726c444324da08237ba78b91da7318b79e8f20` |
| after snapshot | `84cd39ef0a5829ef02b3489f750d11698214d256d091c61c8cb3cfbfc67188e4` |
| after manifest SHA | `a3e5f608e851b38df05a86200343907bd0faf86be78a295810a3845a0ead6373` |
| helper SHA（两侧一致） | `6079e9c110cccdbba4609f0098bfea13d4d4202a3a794fc3a3b5983b0209becd` |

`native_business.py` 仍须显式 source-bundle；旧结构/计时入口仍只给窄范围结论。`outer_business.py`、共同严格校验、payload / formation / timer 模块与 r4 **逐字相同**。只改四个 Python 文件中的版本/pin、测试/CLI source 路径，以及旧源拒绝测试补上 r4；没有增加新业务分支。详见 `R4-LINEAGE.json` 和完整 `r4-to-r5-tool-binding.patch`。

验证已重新执行：**151 本地测试通过**；五个完整 public CLI 合成成对流程通过，共每侧 60 receipt、87 个 before/state；缺冻结 source 和重新计算附件 SHA 后的 committed 999 两负例仍 exit 2。每次全入口保留源文件 SHA、完整字段、内存与 timer、阶段和关系图门禁。两个源包各 4,920 文件与 r1 的引用实际核验。r4 manifest 及全部 213 封存成员再次比对无变化。

所有 r4 边界沿用，尤其 journal stop 若先于后台提交会拒绝该采样，不自动判生产回归；未导出的 UserDefaults、光标、未保存字段、旋转/贴图姿态、原关系顺序和画面不冒称覆盖。源码绑定不替代实际构建/xcresult/安装执行身份。r3 的编译 0 执行记录保留；r4/r5 都不从这轮本地解析自测取得原生通过或性能结论。

交接产物：`README.md`、`BINDING.json`、`DURATION-SOURCE-REVIEW.json`、两侧 helper 小补丁、工具接线补丁、完整 selftest/CLI 合成原件与负例、SHA 清单。交付后停止写入，后续实际 native 附件另按冻结身份复核。
