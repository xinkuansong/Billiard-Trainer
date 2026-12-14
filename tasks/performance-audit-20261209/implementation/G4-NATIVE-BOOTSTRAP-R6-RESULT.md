# G4 Native bootstrap r6 实际结果

2026-12-09；D05 同模型只读复核。**bootstrap Release 实际通过，完整严格业务解析单侧通过，可进入同冻结来源的四流程 pilot。** 这不是四流程、原/候选等价、三轮性能或真机验收。主控已据此将 pilot 排为 seq900。

## 来源与执行

- Job `perf-wave1-native-bootstrap-after-20261209-r6`，seq895，after snapshot `6b52cb70865663a0e8d5a4c131ad86f4cc57227047c445a04744bd1ecc1f415c`；manifest SHA `34aa2c212123d5da61c5a76f30f47febe1f09d246116f6cd40b172bd0365ca2c`。归档中的 snapshot manifest 与本地 frozen manifest 字节相同；严格入口核验全部 4,920 文件与参考源码。
- 原件：[native-bootstrap-after-r6-evidence](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-evidence)。`fetch-verification.json` verified=true；72 条 evidence SHA 全部重算通过。归档确认 receipt 已回读。
- 实际 `build.command.json` / `tests.command.json` 均 `TEST_CONFIGURATION=Release`、exit 0，分别 build-for-testing / test-without-building，同一个冻结 selector。`build.log:2313` 实际 App SwiftDriver 为 `-O -whole-module-optimization -DG4_NATIVE_UI`，无 `-DDEBUG`；不是仅信 receipt 中的常量字符串。[真实编译标志](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-review/actual-build-flags.json)
- 设备为 **iPhone 17 Pro / iOS Simulator 26.2 (23C54), arm64**，UDID `DD5A6331-5DEB-4065-8C8A-2C1617C9DCCC`。唯一方法 `CuePhysUITests/G4NativeContinuousUITests/testBootstrapReleaseDependenciesAndMeasurement` **1 Passed / 0 Failed / 0 Skipped**，方法 12.5629969835 秒；测试总时间窗 21.603 秒。没有其他方法结果混入。
- `tests.xcresult` 先用 CoW 复制，40 个文件 inode 均独立，仅副本 chmod/串行导出 summary、tests、test-details、activities 和全部附件。[review](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-review)。导出后原归档 78 个文件的 SHA、mode、size 逐项不变。副本的 database.sqlite3 被 xcresulttool 更新，未把副本“逐字不变”当条件，也未触碰原数据库。[保全证明](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-review/preservation-proof.json)

## 实际 receipt 与业务单侧结果

3 个原始 JSON attachment，分别 `g4-native-bootstrap-bootstrap` / `g4-native-notification-floor` / `g4-native-finish`，sequence **2/3/4**，kind **ping/stop/finish**；runID `2429cc02-47fb-4139-a44d-36f65205383b`，PID `60128` 不变。附件源名、exported ID、原字节 SHA 和顺序保存在 [index](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-review/index.json)，未重写原叶字段。

使用已封存 r6 `native_business.py` 实际 CLI 单侧运行，**exit 0 / exported_business_replayed_single_side**。[严格完整结果](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-review/strict-business.json)，[原命令/退出码](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-review/strict-business-command.json)。4 个导出状态（ping、stop.before、stop.state、finish）还另行作原结构全字段精确比较，均相同：

- bundle `com.youbilliards.cuephys.g4native`；owner `account:g4-native-isolated-account`；loggedIn/premiumAllowed=true，cloudSync=false、networkAttempts=0。源 `G4NativeBootstrap.install:59–70` 实际经过 AuthState.bootstrap、SubscriptionManager.checkEntitlements、live access 再种子/初验/measurement；`G4NativeMeasurement.snapshot:153–164` 每次按真实 auth/access/计数守卫。这证明该合成依赖装配在本次 Release 运行可用，非真实服务/真实购买验证。
- 9 张导出 SwiftData 表及相关集合全部为空、journal 0 日/0 session；source context dirty 前后均 false。generation=3、writeEpoch=22、writing=false 全阶段稳定，**没有把 revision 归零或忽略**。自定义球形文件不存在、0 template/0 pending；daily draft/completion=null；tablePreferences 原 archive 106 字节及 SHA 保持精确；vm=null。
- `globalDEBUG=false`；非每日场景 timer applicable=false、0 events、overflow=false。notification floor playbackStarts=0、closeup publications=0、settlingPolls=0、previewRequired/Ready=false。四流程真实数据、dirty=999、非空 payload、计时、球形变更尚未在本方法执行，不能从空 bootstrap 外推。

## 工具量值与画面边界

空 action 的通知/边界区间实测 wall **0.217333436 ms**、process CPU **0.0619999999998 ms**、main CPU **0.042 ms**；actionAndSettling 对应 **0.224499963 / 0.0679999999997 / 0.049 ms**，mainThreadVerified=true。这里只有一个工具区间，无前后比较/统计稳定性；不能扣成固定开销、推 FPS 或生产优化收益。

finish 点 footprint **412,471,136 bytes**、resident **974,012,416 bytes**；绝对 PID lifetime footprint highwater **428,445,560 bytes**、resident highwater **1,008,353,280 bytes**。它们是模拟器当前点/本 PID 到该读点的绝对峰值，不是动作增量、分配次数、退出峰值或 iPad 内存。

已实际打开两张原 PNG。queue `launch.png` 是启动覆盖层 100% 状态，不能作为 UITest 末态；实际 final attachment 显示训练首页、本周 0/4、每日清台及官方计划卡，**“Apple 智能已就绪”系统横幅遮挡顶部导航**。因此不声明完整无遮挡视觉通过；后续 pilot 继续保留真实 ready/交互断言，若受遮挡再按实际证据处理。[最终原 PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-review/attachments/7E24453E-EE6F-4F1A-BB24-2354036AB2C0.png)

## 收尾

先 fetch 且 complete=false/retained=true，供主控排同 snapshot 的四流程。主控明确授权并确认 seq900 已入队后，执行标准 `queue_fetch_scp.py complete`：只删除 seq895 自己的 build/source，**snapshots=[]**；未操作 seq900，来源因活动引用保留。完成只更新本地 cleanup-receipt/cleanup-response 两个生命周期元数据，72 条原 evidence、worker/job 原字节/模式均仍不变。[收尾证明](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/native-bootstrap-after-r6-review/closure-proof.json)

本轮未改生产、正式测试、任务 source 或严格解析器；未操作其他设备/队列。实际 Release bootstrap 能力已确证；正式四流、跨侧业务/画面等价、三轮指标和真机温升/帧率继续待验。
