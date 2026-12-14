# iPhone 16 Pro · 每日清台 3D 满桌短测

2026-12-14 · [事前条件](PLAN.md) · [W69 原版与 R21](../../../../performance-control/research/native.md) · [手机构建](build.py) · [最终设备入口](landscape-device.py) · [呈现统计](measure.py)

## 环境和版本

[手机连接](../../../../../output/performance-w69-phone-20261214/details.txt) · [原安装清单](../../../../../output/performance-w69-phone-20261214/preinstall.txt) · [受管作业](../../../../../output/local-test-runs/4d1d40a86764491cab4cecf64f8e8b20/run.json) · [独立签名包](../../../../../output/local-test-runs/4d1d40a86764491cab4cecf64f8e8b20/evidence/app.json) · [手机诊断差异](../../../../../output/local-test-runs/4d1d40a86764491cab4cecf64f8e8b20/evidence/phone.patch)

iPhone 16 Pro，iOS 27.2.1，已配对局域网。W69 当时的应用源码、资源与工程。W71 的 4979 件基线只差未参与应用编译的 CueLanguageUITests，构建日志已核对。复用[存档 W69 补丁](../../../../../output/local-test-runs/e1774848183d4b3a94920534678d6ca4/evidence/probe.patch)并逐一核对四份 Swift 输出，随后仅在受管副本增加手机检查和图标入口。未带入后来的物理优化、直绘、R23、iPad 的来源观测或其他试验。二进制 1da54ba2，独立标识 com.youbilliards.w69native。构建期间可用容量最低 8.44 GiB。

自动段沿用 W69 的固定摆法、轨迹、目标 _1、速度 2、第三人称和正常 play 调用。手机机位以同机两次实际模型为准，不使用 iPad 画布或强设 iPad 相机变换。检查画布尺寸与视图乘实际比例相符。上限与游戏所选帧率分列。保留原生空闲降帧。只把不同且为正的 CAMetalDrawable.presentedTime 当作显示回执。每秒显示次数以阶段长度为分母，连续间隔两端均须在该段内。运杆和滚动时的位置变化取可对应的相邻正回执及 will 读到的可见杆身或球心，不能证明每个位置均有可见像素变化。

图标冷启动无需电脑参数。只在本独立包中沿用本地测试账户、内存数据、独立设置及满桌夹具。入场后等待相机和目标就绪，记录一次状态后退出脚本，不调用 play。原台呢严格匹配 8c41d791 才允许切换 029ad2fb。没有增加主应用入口。

## 首次安装及手机检查修正

[安装](../../../../../output/performance-w69-phone-20261214/device/install.log) · [首进程](../../../../../output/performance-w69-phone-20261214/device/A1/state.json) · [图标入口首次记录](../../../../../output/performance-w69-phone-20261214/device/manual/state.json) · [增量作业](../../../../../output/local-test-runs/15def2abdd8c42d79e70bcacd78ae8b5/run.json) · [增量差异](../../../../../output/local-test-runs/15def2abdd8c42d79e70bcacd78ae8b5/evidence/landscape.patch)

首次自动进程 63235 在开始条件返回 invalid start，没有击球和回执，未记下具体失败项。无参数进程 63244 的观察点显示窗口已挂接、应用非活跃、未充电、系统热状态正常、电量 85%，不能代替前一进程的证据。满桌加载到目标 _1，台呢 8f4324d0，与 W69 A16 的 8c41d791 不同。

我最初把画布方向检查写成了竖屏。[手机宿主](../../../../../CuePhys/Features/PositionPlay/Views/FreePlayView.swift#L578)实际进入横屏，因此即使通过首次开始条件，也会在随后遇到该限制。第二个受管作业用本任务保留的同一构建目录增量编译，只改诊断器的横屏检查和开始前状态记录，明确按实际 874 × 402 点、2622 × 1206 像素。只允许开始前短暂等待应用恢复活跃，保持原热状态、供电、场景、全量求解、正式画质和运动中退出规则。未动正式版、其他测试版或其他作业。更新独立二进制为 1c6eab5f。

## 手机实际结果

[独立更新回执](../../../../../output/performance-w69-phone-20261214/landscape/device/install.log) · [启动](../../../../../output/performance-w69-phone-20261214/landscape/device/A1/launch.json) · [就绪、程序与末态](../../../../../output/performance-w69-phone-20261214/landscape/device/A1/state.json) · [原始逐帧事件](../../../../../output/performance-w69-phone-20261214/landscape/device/A1/block.json) · [回执关联](../../../../../output/performance-w69-phone-20261214/landscape/device/A1/ledger.json) · [分段](../../../../../output/performance-w69-phone-20261214/landscape/results.json) · [位置变化时刻](../../../../../output/performance-w69-phone-20261214/landscape/motion.json)

**单次手机原生参考，未形成 R21 对照。** PID 63280。就绪和结束的台呢散列均为 8f4324d0，16 槽、双灯、guardCombo 有效，匹配检查记录 originalArmMatch 为 false。W69 的 R21 只接受原版 8c41d791。未强行改写手机实际分支，未启动 B 杆。不能据此计算 R21 提升。

屏幕最高 120 Hz，选择与运动实际档位均 60，空闲 30。横屏 2622 × 1206，HDR、4× MSAA、特写关。全部九个样本前台、已挂接、未充电、亮度 75%、电量 85%、系统热状态正常、未低电。没有测初始外壳温度。原始动作仅 strike、contact、stop、toThird。442 组 will、did、取表面和呈现回执一一对应。最初 2 个回执时间为 0，余 440 个均可关联，零缺失、重复和线程错配。两次姿态不稳定均在停球后。

| 阶段 | 秒 | 正回执 | FPS | 相邻间隔 >20 ms | P95 间隔 | 杆身或球心位移 |
|---|---:|---:|---:|---:|---:|---:|
| 出杆到停球 | 6.740 | 400 | 59.34 | 0/399 | 16.67 ms | 分段见下 |
| 运杆 | 0.989 | 55 | 55.60 | 0/54 | 16.67 ms | 杆身 44 次 |
| 触球后前两秒 | 2.000 | 120 | 60.00 | 0/119 | 16.67 ms | 球心 116 次 |
| 全部滚动 | 5.751 | 345 | 59.99 | 0/344 | 16.67 ms | 球心 341 次 |

- 首次正回执在脚本出杆后 88.72 ms，运杆平均帧率受此影响。首个正回执前的实际显示时刻未知，不能当触摸延迟。整杆 will 到正回执中位 32.59 ms。
- 按同一阶段相邻正回执比较杆身第 17 号索引或前 16 球的平移分量。杆身第一个相邻变化在 105.39 ms。705.49 至 888.86 ms 间有一次 183.36 ms 的位置变化间隔，期间呈现连续，符合[原动作的后停设计](../../../../../CuePhys/Core/Scene/CueStroke.swift#L47)。触球后 82.99 ms 记录到球心变化，后续各次位置变化之间均不超过 20 ms。
- 停球后 32.77 ms 首次读到最终球姿，七秒尾段有 40 个正回执，其中 12 个间隔超过 20 ms。末个正回执离停球 832.91 ms，球、节点和相机末态均匹配。后一至七秒无新回执，静止不算掉帧。
- 单杆短测无法判断持续发热、功耗、手指延迟或长局稳定性。未把手机横屏与 iPad 竖屏结果直接归因于硬件。

## 留机情况

[无参数启动](../../../../../output/performance-w69-phone-20261214/landscape/device/manual/launch.json) · [待击原件](../../../../../output/performance-w69-phone-20261214/landscape/device/manual/state.json) · [最终应用清单](../../../../../output/performance-w69-phone-20261214/landscape/device/after.txt) · [构建回收](../../../../../output/performance-w69-phone-20261214/release.json) · [增量回收](../../../../../output/performance-w69-phone-20261214/landscape/release.json)

独立「球迹满桌」保留在手机。PID 63287 无参数启动，核实前台、第三人称、16 球、杆数零、未击球、速度 2、目标 _1、60 档，实际台呢同 8f4324d0。可直接试打。如需还原固定摆法，彻底退出此测试版后从图标重开，局面使用临时数据。开发签名测试版需有效签名。安装清单只新增此项。两个本机受管工作区均已回收，原件保留。
