# W76 新窗口 · 原生同包来源检查与材质配对

2026-12-14 · [冻结预案](PLAN.md) · [脚本清单](identity.json) · [W76-01 原组失败](../../DAILY-3D-WAVE76-20261214.md) · [来源处理](../origin/README.md)

本轮只使用 A16 iPad，同一原生 SCNView、W47/W30、双灯、满桌 16 球、第三人称、速度 2、目标 _1。R21 为 A，R23 为 B，均额外启用同一来源观察器。B0 只检查来源，检查通过才按 A1、B1、B2、A2 各启动一个新进程。既有正式版、W64 手测版、生产源码保持原状。

## 构建

[受管作业](../../../../../output/local-test-runs/9154bac95aba4cd7b5ad49a17c0874d5/run.json) · [工作区差异](../../../../../output/local-test-runs/9154bac95aba4cd7b5ad49a17c0874d5/evidence/drift.json) · [恢复原件](../../../../../output/local-test-runs/9154bac95aba4cd7b5ad49a17c0874d5/evidence/exactSources.json) · [包内差异](../../../../../output/local-test-runs/9154bac95aba4cd7b5ad49a17c0874d5/evidence/delta.json) · [安装标识与二进制](../../../../../output/local-test-runs/9154bac95aba4cd7b5ad49a17c0874d5/evidence/app.json) · [磁盘](../../../../../output/performance-daily-wave76-observed-20261214/build-resource.json)

[恢复工具](restore.py)只向作业副本写入。原 12 件加语言测试一件来自此前留存，BTDrillCard、CollisionDetector、PhysicsEngineTests 三件来自 c9a35029。共 16 件，恢复后全部 4979 项字节与权限对齐 W76，球对和库边检测器整件为 3cc684c2。原六件补丁 c4758ab8 逐件命中，再加已准备的三文件增量 81255ed4，逐项符合离线清单。独立 com.youbilliards.r23native 二进制为 c016be1b。构建前 10.79 GiB，最低 9.40 GiB。受管全局状态读取曾提示历史工作区身份变化，未处理其他作业。当前任务清单与实际工作目录单独核验。

## W76-03 来源检查通过

[B0 原件](../../../../../output/performance-daily-wave76-observed-20261214/device/B0/) · [判读](../../../../../output/performance-daily-wave76-observed-20261214/device/check.json) · [设备记录](../../../../../output/performance-daily-wave76-observed-20261214/window.log)

PID 1349，真实 R23 程序 896f7ba6。16 槽、原球位、双灯、亮度 0.75、未充电、50%、热正常。安排、脚本调用、进入和业务接受各一次，原始 strike 在调用与接受之间。依次 strike、contact、stop、toThird，观察器结束距停球 7.196 秒，七次尾段快照保持第三人称、下一目标 _13、杆数 1、30 档。未记当前窗口触摸、按钮、丢弃或悬挂触点。窗口方法恢复。没有第二杆。覆盖范围仅为已挂接窗口，不能追溯解释旧 B1，也未通过注入真实触摸测试转发。新四杆沿用相同观测，排除 B0。
