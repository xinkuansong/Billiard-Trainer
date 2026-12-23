# R54 / W109 原生高刷

**优先只测一个开关。** W108 原球 A120、三张表面、原生 SCNView 不变，仅活动且实际有效请求 120 时启用主视图 rendersContinuously。只在独立诊断参数下开启。先不做两张表面。已核 [冻结主文件](../../../output/performance-daily-wave108-20261216/preview108.swift#L1331) SHA f0ea11756795a51758ffbd8b0feeda9ae4549dfe520ac93b529bffd2e4f4896e 与 61a8f6fc 的 target106 一致。

1. 原实现首次创建先赋 preferredFramesPerSecond 再 isPlaying=true。运行时 isPlaying 跟 active，重唤醒时先启动再写帧率；**每次 updateFramePacing 还会把 rendersContinuously 强制清零**。只在创建处开一次无效。不要重测 [W33 换序](../../performance-audit-20261209/implementation/DAILY-3D-WAVE33-20261212.md) 或 [W88 两张表面](../../performance-audit-20261209/implementation/DAILY-3D-WAVE88-20261214.md)，后者原生实测增加等待并拖慢末笔。[W91](../../performance-audit-20261209/implementation/DAILY-3D-WAVE91-20261214.md) 是直绘，不能套其宿主。
2. 保留原 isPlaying 与 fps 计算和设置顺序。仅移除主视图原强制清零行，在完成两处帧率设置后、Native83.shared.rate 记录前插入下段。enabled54 是宿主只读进程开关。不要改 overlay 或其它辅助 view。

```swift
let want54 = enabled54 && active && fps == 120
if scnView.rendersContinuously != want54 { scnView.rendersContinuously = want54 }
```

3. 在 window 为 nil、dismantleUIView 和诊断结束路径先清候选主视图的 rendersContinuously，活动结束按上式即关。不得改变 interactiveUntil、动画、全量求解、播放时间、低电/温控或 60 档。只切一次每个状态，不每次重置。保留 maximumDrawableCount=3、材料和实际工作量，不加入 setNeedsDisplay 或额外 tick。
4. 单独保存状态变化时间、active、fps、isPlaying、rendersContinuously、实际 SCNView 和原 link 的 preferred，记录每杆停止后回到 false 及末端是否仍有 draw。保持 W108 的 draw/shown、masks103、poses100、marks、looks、aims、calls95 和原工作检查。建议若可廉价加入，仅存原 CADisplayLink 回调实际到达时刻及 timestamp/targetTimestamp，按序写内存，不在回调写盘。禁止以 requested/回调数作为 120。
5. 假设只针对原生主视图是否因按需刷新而不能连续消费高刷。W108 有仪表 J120 曾出现短时真实 120，仅说明并非硬锁。若开启未实际命中、仍持续 16.67 ms 且无新内容、大小步与取表面等待未改善、拖瞄及末笔恶化或空闲不停绘，拒绝。即使达到 8.33 ms 也要复核相邻位移、同笔响应与影槽。无新证据不扩到组合或改默认。

## 已读 W109 HOST，优先多保留一个现成时戳

**比页面 CADisplayLink 更有判别力的是 SCNSceneRendererDelegate 的 atTime。** [W108 原文件](../../../output/performance-daily-wave108-20261216/preview108.swift#L2821) 的 will/did 各有现成 time，但 observe 没传入。建议只把 time 透传给 Frames66.observe，另在同次 masks103.append 旁、同一把锁下保存独立的 atTime 数组（与 masks103 同序，别扩原五列），一起写回收尾 JSON。不改播放，不在回调读额外场景属性。可以不加页面 link 时戳。实际滚球取 [SCNAction 的 elapsed](../../../CuePhys/Core/Physics/TrajectoryPlayback.swift#L633) 进入 stateAt，页面 link 的 dt 不是球时钟。atTime 也是取景时间参考，不等于直接记录的 elapsed。用 R53 的位置反推交叉判断是 25/8.33 的时钟推进，还是只在回调到达时成簇。

与 HOST 对齐，若 S120 选择先设帧率再唤醒并持续绘制，视为一个组合，只判断该模式，勿把差值归于顺序。D120 只应在独立进程进行，不能与 S 叠加。W88 两张的取表面中位 47.92 ms（原 16.48），末笔 296.85 ms（原 90.98）。手机虽不能直接套用，风险明确。若仅三张变两张可能扩大等待，保留这个反例，不因 S 失败就推定 D 有收益。原 W108 evidence 的 layer.maximumDrawableCount==3 和宿主 depth95 验收在 D 单列 2，S 继续 3。两种开关关闭均恢复原路径，不为 60 重跑旧对照。

### 已有独立反例

沿 W33 计数，在每次取表面开始时，数之前已取到、正回执还在未来的表面。W108 跟踪 J120 第 947→1440 号连续 493 个高刷间隔中，489 次有三张，取表面中位 6.56 ms，下一次 will 间隔 8.34 ms。无跟踪 A120 首杆滚动，相同三张时取表面中位 30.19 ms、下一次 will 间隔 31.65 ms，另 150 次为两张且取表面仅 0.12 ms、下一次 will 间隔 1.72 ms。三张与高刷能共存，不能由“三张”推出必须减池。D 若执行只回答手机独有问题，优先审查等待是否反而增加。保持所有失败记录。

**09:43 宿主修订已核。** [W109](../../performance-audit-20261209/implementation/w109/HOST.md) 采用单独 S，不换顺序。D 若需为全新进程，独立于 S。已读 build109.py，tSim、atTime、页面 link 以各自实际语义使用。restored109 只证明末端持续绘制已关，不证明 D 退出前层上限回到 3，D 以进程销毁为隔离边界。以这次修订为准。
