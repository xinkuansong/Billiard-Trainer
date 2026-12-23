# 引用修订独立复核

2026-12-21 · qa.references.1221 · WORK · 原有效代 1d09d02896c2b180f4e6，退回代 37d9b6335766e6fc9be6，复核代 9a7db30c24eaf2e588b5。

129 项、254 条原件断言可接受，review.json 已核对目标代、ID、输入、来源和完整队列并通过 event_data 读回。findings.json 列出需签收的 6 项。未应用或同步。上一轮退回依据保留在 ../concurrent/README.md。

## 等价性

重算复核代工作区全部行片段和文件指纹、裁定、补证和采集器摘要。将 surfaces.py 两处 AngleTrainingScene 行号 1274、1908 在内存还原为 1213、1847，字节摘要与原有效代相同。其余生成器未变。额外过期的 116 项 215 条逐一核对完整条目语义、依赖、原回执、条目及补证来源和每条 input 相同。无新增产品决定。

## 原 13 项 39 条复查

- asset.camera、asset.decal 的 1274、1908 已指向 CameraRig 创建和透视 3D 贴花显示。asset.decal 补证也已重定位。view.FreePlayView、view.TrainingHomeView 的相机依赖已解除退回原因。
- daily 的入口、会员提供、重开、回放和活动时长已复核 FreePlayView 821–825、797–798、1570–1572、3150–3151、2809–2818、2833–2840、891–913。1570–1572 证明例外中的 replay 为新局，回放上一杆见 2837。trace.daily 的 3871–3882 已包含合法目标闭包。trace.bank 原翻袋片段未变。
- view.SubscriptionView 声明和补证均指向 710、712。view.PositionPlayComposerView 26–78 仍传入初始球形、来源动作、试打与机位策略，48 行选择 liveEntry。view.ShotSimulationView 兼容路径未见冲突。asset.materials 和 asset.models 的 TableModelLoader 99–103、115 仍对应纹理和桌体。
- trace.cache 四条静态声明有据。MainTabView 95、133 请求预热。TableModelLoader 501–567、658–698 及 AngleTrainingScene 534–557、589–613 支持单份预建、偏好比对、独占取走与配置时登记。AngleTrainingScene 559–569、657–669，TableModelLoader 598–654、701–754、801–809 支持异步归还、同代前台空闲槽、三十秒过期和代次失效。BTAimCloseupHUD 302–307 与 TableFigureRenderer 132–159 支持特写在活跃且启用时独立请求及同键合并。TableModelLoader 482–497、513 表明采样和预建共用串行队列。AngleTrainingScene 1553–1575 的异步反射有主线程与配置条件，回调复查代次、输入，另有同步路径。

6 项结论只续认上列可证范围。未构建、未测设备或实际交易，不能据此确认首帧就绪、内存回落或异步工作全部停止。候选表现仍按 R11 独立验收。
