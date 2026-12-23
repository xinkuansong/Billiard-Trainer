# 1b 球房风格静态入口

开始代 0e5dbcfd2eefaa534793，view.RoomStyleSelectionView 原为固定冲突。room.patch 仅涉及 scripts/handbook 下 surfaces.py、test_surfaces.py。原表 docs/design/v47/route-coverage.csv 第 81 行 debug-only 保留。tasks/phases/P5-angle-training.md 第 145–152 行 ADR-P5-01 和 tasks/IMPLEMENTATION-LOG.md 第 4373–4376 行 DR-291 明确解除调试限制。SettingsView.swift 第 54–57、238–243、263–266 行分别核对通用页、装备入口、导航帮助函数，另核目标声明与调用的编译条件。

在本目录执行 `python3 -IB check.py`，将补丁应用到两个脚本的临时副本，按主树路径导入，直接调用 route_inventory，运行 I01 测试。initial.log 记录首轮 DR-291 原句不在行尾造成的失败，修正为行内定位后 result.log 记录 10 项通过。覆盖历史行移除、装备区加调试条件、标识或目标变更、导航移除、两份决定改写、构造调用退回调试。当前输出为已核、已映射，证据链不符回待核。检查按当前 Swift 写法保守匹配，等价重构可能触发复核。

未测主树 CLI、候选包、设备与动态行为。R01、R03 保留，交主控独立验收与同步。
