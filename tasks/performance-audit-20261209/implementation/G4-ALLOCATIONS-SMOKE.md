# Allocations 能力烟测

2026-12-09；仅隔离采集能力检查，尚未执行。最小独立 SwiftUI host + 唯一真实 XCTest，无生产模块/真实账号/网络，不代表本 App 性能通过。源与工具见 `output/performance-wave1-20261209/g4-allocations-smoke/`。

- 新冻结快照 `282f838156897b3cfee1072784052eea8247cfca21d1493d9cd52ebc60784a8d`，14文件；原生产/CPU r3未改。
- 任务引擎 `7935a59a723e7600703a5435dcc4a5697440764871e3b3e5803d8113112479fe`：只在原device_run同一租约中协调合成测试与xctrace，原FIFO/lease/真实非零selector/源码证据/fetch/complete保持。
- 根完整读协调器、测试、通知helper、工程/Makefile/prepare及engine diff；核13项交付SHA，已实际xcodegen/verify/seal。静态通过不等于构建/附加/采集通过。
- 预期selector `CuePhysTests/G4AllocationsSmokeTests/testAttachAndExport`，1通过/0失败/0跳过；真实host PID与nonce、started通知屏障、5秒录制、stop/TOC/非空表/封存、进程组及任务合成bundle收尾分别验证。
- 设计负载513次malloc请求共10MiB、同时最多4MiB请求块；这不是仪器观测分配总量、App峰值或五域优化收益。
- 不开启DevToolsSecurity、不绕过权限。当前Xcode26模板实际TOC/schema、附加权限和导出能力需本次实证；无有效数据就保留失败，不推算计数。

首次submit在上传前被远端不足12GiB空间守卫拒绝，0执行、未入队；原日志保留为 g4-alloc-smoke-r1-submit.log。等待核查本任务已归档产物释放后重试，不降低空间守卫。--no-start不另起并发worker。

随后完成本任务Pad17改前证据归档与临时资源回收，按原空间守卫重试成功：job `perf-wave1-alloc-smoke-20261209-r1`，FIFO序号879，仍为快照282f8381…及原引擎7935a59a…；新日志 `g4-alloc-smoke-r1-submit-retry.log`。当前已入队、未执行，不把入队当作attach能力通过。
