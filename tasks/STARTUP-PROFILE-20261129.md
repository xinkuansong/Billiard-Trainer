# 真机启动慢：只读测量结果（2026-11-29）

## 结论

已在现有安装包与真实账号数据上复现 Logo 长驻。两轮 App Launch 调用栈均显示：登录恢复后的云端记录同步，在主线程调用 `SyncRestoreService.restoreSessions → saveTrainingChanges → TrainingReadCommit.save → refresh`，同步保存路径持续约 8.79–9.03 秒，其中摘要更新约 8.46–8.71 秒；随后才观察到 `MainTabView.body` 构建。

这解释了用户看到的 Logo/空白等待：初始画面已经绘制，但主线程忙于同步保存与逐条摘要刷新，首页切换无法及时执行。此处“同步保存”指同步执行的本地数据操作；不能把这 9 秒说成网络请求耗时。

本轮未修改 App 代码、未构建或覆盖安装、未修改设置或清理数据。正常启动自身仍会执行既有同步逻辑。最终 App 留在训练首页。

## 条件与身份

- iPhone 16 Pro，iOS 27.2.1 (24B156)，USB 调试；截图显示正在充电。温度未重新确认，不作温升结论。
- 进程冷启动：退出 App 后重启，未重启手机、未清空 OS 文件缓存或 App 数据，不属于首次安装启动。
- 两轮采样的实际 Mach-O UUID 一致：`5A5B2EA6-25C6-3858-9DFB-304AC3949CC2`，安装目录 `830A8C44-3BB3-407E-A0FE-6633EE56A5CB`。不是之前 v77 安装产物的 UUID；本结论以本轮实际进程调用栈为准，未证明当前工作树与安装包逐字一致。
- 两轮各录制约 15 秒，Instruments App Launch 模板，均 exit 0，生命周期与调用栈 XML 导出成功。未使用断点、注入探针或调试修改。

## 实测时间线

下表的函数时间为同一路径首末主线程采样点的跨度，约 5 ms 采样精度；不是精确函数入口/返回计时，也不是 CPU 权重简单累加。行间有包含关系，不能相加。

| 阶段 | 第一轮，20:45，PID 3303 | 第二轮，20:49，PID 3363 |
|---|---:|---:|
| 系统接口初始化 | 19.30 ms | 17.36 ms |
| 静态运行时初始化 | 6.48 ms | 6.96 ms |
| 首帧绘制（Logo，非首页） | 73.08 ms | 64.77 ms |
| 同步保存路径 TrainingReadCommit.save | 9.030 s | 8.785 s |
| 其中 refresh 摘要更新 | 8.705 s | 8.455 s |
| 首次采到 MainTabView.body，距 trace 起点 | 9.950 s | 9.493 s |

第一轮同步保存采样窗口为 trace 的 0.880–9.910 s；第二轮为 0.698–9.483 s。摘要刷新分别有 1,742 / 1,692 个主线程栈样本。热点内可见 Foundation Predicate/KeyPath 求值、TrainingSession/TrainingReadRecord 属性读取、SwiftData/Core Data fetch、SQLite 查询。两轮数据库容器初始化和音效准备没有呈现秒级连续占用；不能据此保证其在所有设备/数据条件下都快。

## 不挂性能采样器的画面对照

设备不支持 devicectl 屏幕录像能力，因此保留该失败，改用带单调时间上下界的连续截图；不是逐帧视频或精确点击到首帧测量。

- `video01`：启动命令发出后 1.357–1.693 s 截到 Logo，8.229–8.495 s 仍是 Logo；8.750–9.738 s 的截图已是首页。仅由这两张 Logo 截图就能确认 Logo 至少持续约 6.54 s。本轮带 stdout 控制台，结束时主动 SIGTERM；日志中的 CancellationError 不作为 App 崩溃或启动根因。
- `visual02`：不挂采样器、不接 stdout 控制台；1.005–1.282 s 是 Logo，8.005–8.301 s 仍是 Logo，9.005–9.938 s 已是首页，10/12 s 保持首页。本轮测完保持 App 运行。按采集上下界，Logo 至少持续约 6.72 s，首页出现落在命令发出后约 8.0–9.94 s 范围。
- 截图本身也有少量开销，因此不将上述数字当作无工具、手指点图标的精确启动耗时。但两轮独立画面结果说明长等待不只是 Instruments 附加造成。

## 源码对应与后续方向（未实施）

当前工作树的对应路径：`CuePhysApp.swift` 在登录完成事件中调用 `handleCompletedLogin`；该方法请求 `.full` 同步。恢复服务使用 `modelContainer.mainContext`，保存经 `saveTrainingChanges` 进入摘要维护。`TrainingReadCommit.save` 遍历受影响记录，`refresh` 对每个键执行摘要及源记录查询；运行时热点与这一查询路径相符。

`RootView` 另有 1.2 秒欢迎页等待。它无法解释本轮约 9 秒主线程热点，且与同步处理重叠，不能把 1.2 秒与上表耗时机械相加。仅删 Logo 等待也不能消除这些数据处理导致的主线程占用。

修复重点应是同步恢复及摘要更新：批量查询/索引复用、避免无变化数据触发重复摘要维护、将大批数据处理放到隔离的数据执行上下文，并确保首屏不被该批处理占住。数据一致性、同账号幂等、失败重试与统计正确性必须保留。当前样本尚未测出每批实际 affected 数量，也未证明渐进复杂度或具体哪条 setter 使记录变脏；不能直接宣称所有记录每次都重算，或已有确定的 N² 证明。

## 证据与失败边界

根目录：`output/local-test-runs/734b099a84204f44ae9f4d43243893b4/evidence/startup-readonly-20261129/`。

- `launch02`、`launch03`：原始 `launch.trace`、命令、record/result 日志、toc、生命周期表、time-profile、analysis.json；两轮同二进制身份。
- `video01/capture-timings.json`、`frame00`–`frame15.png`、`contact-fixed.jpg`；首次 contact.jpg 因颜色格式变化导致 tile 重置，不作为证据，修正版已目视核对。
- `visual02/timings.json`、`at*.png`、`contact.jpg`；已目视核对 1/4/6/7/8 秒 Logo、9/10/12 秒首页。
- `source-observed/` 保存用于解释的当前源码副本；`source-unchanged.json` 确认开始前后已冻结的 App/Root/容器三个文件 SHA 不变。本轮所有生产源码均未编辑。
- 上轮 `launch01` 因 Mac 空间不足未形成有效 trace，不能用于性能结论；原失败保留。此次重测开始有约 36 GiB 空间，8 GiB 停止阈值未触发。
- 无线 tunnel 失败保留，USB 成功后才采样。
- 两轮工具均提示请求 1 ms 与配置 5 ms 采样周期不一致；因此未按 CPU-only 表的 1 ms 权重换算 CPU 秒数，本文以生命周期事件和实际样本时间戳跨度为依据。

状态：定位完成，修复未开始；遵循用户“先不要改代码”。
