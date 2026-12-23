# R52 / W107 N 完整桌仅排除实体球外观

**已可冻结。** [ready.json](ready.json) 已核 W106 封存基线、R51 原球和静态接口。未编译、未上机。

N52.swift SHA-256 `4056abef7501b8957d6963cd7f32c1a39be867052582931837f98759e64bd032`。

提供单个文件级 DEBUG **N52.swift**，沿用 R51 原球 A 和 R47，W106 set106=B 保持不变，建议另加唯一 `-omit107`。不套 W104 宿主。仅 N 创建主线程 `private let n52 = N52()`，其他组保持 W106 原检查。设备线负责选择参数和采集。

1. 在 x106.install 成功后、第一次 inspect106 前仅 N 调用 `n52.install(s)`，失败走原中止清理。不要在画面稳定前检验 presentation。
2. inspect106 中原 `camera.categoryBitMask == -1` 改为 N 时 `camera.categoryBitMask == N52.mask`，其他仍 −1。N52.mask 为 ~(1<<25) 即 −33554433。**全部原灯和 32 对关系不变**。每次 inspect106 在 return true 前仅 N 再 guard `n52.verify(s,label:key)`。保留 masks103 的 model / presentation 读回，N 活跃窗口全为 N52.mask，B/J 全 −1。
3. end99 中先求 `let ok52=n52.restore()`（只 N），再单独求 x106.restore()，失败也撤。最终 row 仅 N 增加 `row["n52"]=n52.report`，字典含 valid、installed、restored、error、checks。所有中止出口亦撤销。每个新进程只安装一次。
4. 仅改实体球 mesh.categoryBitMask 从 1 到 1<<25，主镜头从 −1 到 N52.mask。原球和复制的分身使用相同材质，按实际所有权识别，不改 hidden、透明度、父节点、灯、辅助、杆或物理。原 16 球池内新加入画面的球已覆盖。校验额外分身，未知换池拒绝。N 与 B 同姿态快照确认球消失、原位置露出且仍有真实球影，差分是净替换成本。

已读 W107 HOST，开关统一为 `-set106=B -omit107`，不使用其它别名。仅宿主解析开关。N52.install/verify/restore 全部返回 Bool，report 为 [String:Any]。宿主在 N 分支直接使用 `private let n52=N52()`，类内不引用 Native83。N 不修改 W106 的 "set106" 和 "r49"。B/J 的原门槛和 Ball49 不变。

N 报告的 checks 是按 inspect106 同名 label 顺序，末尾另加 "restore"。每项含 label、mask（主相机）、balls（原槽 16）、clones（与 checks106 同格式键数组）、excluded（原槽+分身，恢复为 0）、other（其它几何数）。相机原值 −1，源 mesh 为 1，分身随源复制类别。响应用 SCNTransaction.disableActions，先安装再等既有宿主稳定。end99 先撤 n52 再撤 x106 即可，台呢恢复顺序不依赖 n52。只读主镜头、mesh、灯与反射，材质 SHA 交原 Ball49。建议本次 N 验图进程用相同 B 的 camera/world、台呢槽和球姿，full 取 3D、screen 保留辅助，验图验覆盖，不在采速窗口抓图。

每次 checks 另有 presentationMismatch，为球网格呈现类别与预期不同的数量。install 刚完成允许记录旧值，photo / observe / rest 必须为 0。restore 查模型值，呈现切回不在该字段证明范围。N 的 verify 属于检查点，不在每帧内扫描。
