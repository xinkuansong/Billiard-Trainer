# G4 分配能力 r1：目录定位失败，未开始录制

2026-12-09。任务 `perf-wave1-alloc-smoke-20261209-r1`（seq879）；snapshot `282f838156897b3cfee1072784052eea8247cfca21d1493d9cd52ebc60784a8d`；独立合成宿主，不含生产模块。实际Release构建exit0（5.921秒），XCTest日志有1个方法started；协调器75秒超时后结束测试进程，**没有完成通过结果、没有分配trace/导出或性能样本**。复制件xcresulttool summary exit64，Info.plist缺失，不能补造Passed/Failed/Skipped数量。

## 已证原因与边界

协调器在test-without-building之前通过simctl保存容器 `1505FBD5-3231-4406-BA20-0250AE1A6683`，之后始终等该路径下的ready。运行中主控只读查询同一受管设备/精确bundle，实际当前容器为 `C8DA4E94-ABC7-41F9-91E2-B5DA11389CA4`；其Documents包含同nonce `620041B1-943A-4F88-922D-374A06F24374`的ready，实际PID29293、synthetic-hosted-XCTest、productionModules=0、uptime4512154.8062199168。该观察来自本会话实际命令输出；未在关机前另存ready原文件SHA，因此不声称拥有该文件的独立原字节校验。

完整失败结果明确超时等待旧路径；子进程列表尚未启动`xctrace-record`。Developer mode disabled只是实际状态读取，**此次不是已经证实的Instruments权限拒绝**。原始记录在 `output/performance-wave1-20261209/alloc-smoke-r1-evidence/evidence/allocations-smoke-result.json`。

稍后的 `alloc-smoke-r1-container-diagnostic.json` 查询时设备已Shutdown，simctl exit149、没有当前路径/ready；它不能用空stdout再次证明换容器。修订将有界重查当前bundle容器，只接受当前容器同nonce的ready，并再次确认容器身份；保留PID/executable、started通知、工作4秒上限、录制5秒、513次请求设计、导出和收尾门槛。旧冻结源与生产不改。

## 收尾与归档

原finally中全部已登记子进程组退出，但由于未读到ready，目标PID未知且simctl terminate返回3，工具正确保留cleanup_failure及blocked，不擅自视为完成。首次fetch已校验文件SHA，但ack拒绝“Only unblocked terminal jobs can be acknowledged”；该原failed/blocked归档保留。

主控随后独立检查11个已知PID（含运行中观察的29293）全不存在，无活动build/lifecycle/recording，own临时设备Shutdown且无租约；检查原件为 `alloc-smoke-r1-recovery-inspection.json`。通过原队列recover记录原因，终态interrupted/blocked=false；仅退役并删除本任务设备 `218B0568-0157-427B-9F97-70913D424490`。新 `alloc-smoke-r1-recovered-evidence` 再次完整SHA/receipt校验成功并清理本任务build/source/快照；旧失败内容不改，其他设备保留。恢复和回收不将r1改判通过。

## 下一步

新task-only r2协调器修订、独立审读后重新排队能力检查。真实attach/export通过并核实际TOC字段后，才进入一个R1b profile的分配关联pilot，继而五域正式样本。Native峰值及三轮交互仍独立待验，不能以此合成小宿主替代App验收。
