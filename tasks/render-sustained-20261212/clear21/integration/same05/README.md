# R21-05 · W73 同局整窗画质接口

2026-12-14 · **交给 iPad 性能会话和主控。** 只用于隔离 DEBUG A 臂的独立画面检查，不与拖瞄计时同进程执行。基线保持 W71 的 N 真实安装，球位、随机旋转、相机、球杆和反射都用该局已生成的实例。未构建整包、未用设备。

## W73 如何衔接

1. [prepare.py](prepare.py) 可按 Python 模块导入，从仓库根目录传入 **已有 W71 覆盖后的** AngleSceneView.swift 与 MobileReferenceLighting.swift 两个字符串。调用 `body, lighting = module.splice(body, lighting, "com.youbilliards.w73native")`，返回两个待写入隔离副本的字符串。调用前宿主应先把 Surface69.arm 的诊断包名改为该包名，保留 A 臂资格、真实 W30、Frames66、NativeLayer66、safety71、Native66、bits51 和原 Swift 生成器。若宿主仍用 w71native，可直接参考 [W71 增量补丁](w71.patch)。两种接法选一。若已改宿主结构，`code, callbacks = module.pieces(bundle)` 分别附在上述两文件，另按 [prepare.py](prepare.py) 的 Origin21.record 插入点登记真实 W30 成功分支。切勿重写已封存的 W71 输入。
2. [Hook.swift.in](Hook.swift.in) 在 W71 的满桌限制和定时拖瞄前分流。启动时原有隔离参数和 A 臂照旧，再明确且仅加一个 `-r21quality=low`（第一人称满桌）、`-r21quality=third`（第三人称满桌）或 `-r21quality=sparse`（第三人称 2–5 球含母球）。没有该参数就保留原流程。宿主负责就绪的真实局面和合法瞄准，默认 W71 满桌不会自动变少球。少球要先由宿主正常准备少球，不能把球只在截图前藏起来。若沿用 W71，只支持其原有隔离条件，需确保相应启动检查与夹具一致。仍须有 16 实际槽与 16 个模型节点。
3. 可直接在同文件内用 `try await quality21(model, v, mode: mode)` 调用。要求真实相机已经就绪，原生视图已停稳、前台未充电、正常电量模式和热状态、无业务动作，监测器空闲。调用前使用宿主正常视角切换，方法内部不改变镜头、球与求解，不允许切换中继续计时。参数不符、模型或呈现变化、无后续正回执、同版漂移、恢复失败均停止。宿主应在命中画面参数后无条件 return，禁止继续脱离本次画面检查执行触控脚本。
4. 取回 Documents 下 `state66.json` 以及 `quality21-<mode>-<pid>/` **整个目录**。成功状态为 `quality captured`，失败见 `quality failed …` 或宿主前置原因。即使失败也保留 frozen.json、records.json 与部分 PNG。四张图依次是 N.png、same.png、B.png、restore.png。零差比较与动态判断分开。若同版失败，禁止越过失败继续跑 B，禁止覆盖本轮结果。每个进程每种场景只进入一次。W71 的原始拖瞄 reduce.py 不适用于这些文件。

## 判断界限

[实现场景核验](Quality.swift.in) · [正回执匹配](Receipt.swift.in) · [实际来源](Origin.swift.in) · [生成摘要](prepared.json)

- 真实 W30 流式生成成功、完整 N/B 的 SHA-256、16 槽 256 字节、支持状态、面板实物、材质、片尾、球杆与相机模型和呈现矩阵、球号与槽、反射实例都在同一局验证。仅替换同一个 TaiNi 材质的 surface，数据与片尾不动。姿态分别对照各自模型和呈现基线，不强制二者浮点位相同。球槽仅在辨认球心时有 5×10⁻⁶ 容差，实际槽位数据跨阶段逐位比较。
- N 与同版 N 做完整像素自对照。B 差异原样保留，必须先恢复并验证 N。异常用 defer 尝试撤销本次已知 B，缺失恢复图视为未验证。首次调用后等待新的正回执，要求同一渲染线程、同一段 will/did/get、相机与全部球姿一致。整窗截图经 UIKit 合成，不证明某个 GPU 指令实际执行，也不能证明截图与特定 drawable 逐位绑定。没有运动画质、实际手指到屏幕或功耗结论。灯或纹理对象内部的未记录写入仍需宿主保证稳定。
- 每场景四张整窗 PNG，单张 1640×2360 的原始 RGBA 约 14.76 MiB，另有编码、渲染和临时对象开销。仅建议依次执行，首个低位场景先看资格。新程序可能有首次编译耗时。不会在生产、运动或性能计时期间插入读回。
- 本地只对冻结的 W71 源补丁重建两份文件，核验五个变更文件 SHA、增量可应用与 Swift 语法，并使用 iOS SDK、真实 Frames66 与项目占位类型检查。新整包、设备的视图时序及截图能力待验。离线命令为 `python3 -B tasks/render-sustained-20261212/clear21/integration/same05/prepare.py`。实际已就绪的完整宿主优先用上述 splice，不运行原 W71 作业。
