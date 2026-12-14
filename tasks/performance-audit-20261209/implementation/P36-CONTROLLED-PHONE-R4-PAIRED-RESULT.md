# P36 Phone 受控姿态 r4 配对结果

2026-12-10。原版911与候选910在 iPhone 17 Pro / iOS 26.2（23C54）arm64模拟器、同一26秒受控姿态协议下，九阶段记录的选位与45对母球姿态一致；逐张直接查看90张原PNG，所采样的球桌构图与特写位置/内容未见视觉差异。此结论不关闭全视觉、真机或G4性能验收。

|项目|原版911|候选910|
|---|---:|---:|
|真实测试|1通过/0失败/0跳过|1通过/0失败/0跳过|
|目标附件|81，缺失0|81，缺失0|
|原有序输入/原文solver精确重放|51/51|51/51|
|启动/机位阶段|3/9|3/9|
|有效/保留全部请求样本|42/45|42/45|
|直接原PNG审查|45|45|

实际selector为 `V52DailyClearanceUITests/testControlledCueHomeVisualPhoneDiagnostics()`。原版job `perf-wave1-p36-controlled-phone-before-20261210-r4`，source `58ae50ba98542533104da2c0524508847d0911a4e87a6587afaec2ed607e9f59`；候选job `perf-wave1-p36-controlled-phone-after-20261210-r4`，source `258a038c15b5aa26d29655906b70afc3ef2bbeab85aba0f83e91bf5daf5ba100`。采用已审封存Phone reader，未更改算法、断言或生产源；实际nonce/PID、scene/node、完整raw和附件由严格reader绑定。

每次启动依次2D、第三人称、第一人称，有效数均4/5/5。三个首个2D请求两侧都无特写且显示自由模式提示，全部保留为无效；每阶段至少2个有效样本及松手后消失断言在真实测试中通过。5个原请求offset保留为0.8/2.1/3.5/6/8.5秒；固定hold26秒与有效完成窗[0.5,25.5]明确属于新r4协议，不声称旧12秒协议或原3.5秒截图时刻。

9/9首次placement的previous两侧均nil。五类障碍几何multiset（含重数）一致、非障碍输入及viewport数值无差异，实际选位结果一致；9/9有序输入不同，原顺序与差异全部保留，每侧均以各自原有序输入重放，没有排序生产输入或放宽浮点比较。45/45配对的选定/当前home、bounds、position、model orientation/world与presentation world的值及Float bits无差异；运行身份明确另列，不消除其他raw scene差异。

原图观察：有效2D图的特写在母球/目标球左上侧台呢；第三人称特写在母球左上方、远库与墙面区域；第一人称特写在母球左上方墙面、与左海报边缘相叠。1号球、圆与线条完整入屏，方向/杆速/击球点等侧栏控件保留。对应三次启动/三机位的构图、母球姿态与特写内容未见可见变化。时钟与FPS文字实际不同并保留，不声称像素相同。全部45对原图路径、SHA、有效状态与观察见[逐图审查](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-phone-actual-analysis/image-review/PAIRED-VISUAL-REVIEW.md)。未生成联系图，按原metadata横屏直接查看，无裁剪、重绘或覆盖原件。

原件均先独立克隆再初始化/导出；最终重新遍历整个归档核验字节、大小和完整mode，与首次原件清单完全一致：[保全记录](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-phone-actual-analysis/phone-r4-final-preservation.json)。before/after原件分别198/190个目录及文件条目。主控独立[复跑before analyze与pair](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-phone-r4-root-review/paired-reader-check.json)、[复跑after analyze](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-phone-r4-root-review/after-reader-check.json)所得完整JSON与本交付一致，并[直接审查首轮三机位sample2前后六张原PNG](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-phone-r4-root-review/ROOT-VISUAL-REVIEW.json)；本报告补足全部90张原图。受管设备与远端清理由主控独立完成，本子任务未操作设备清理。

PNG/AX/姿态/lifecycle为顺序观察，不是同帧原子快照；静态样本不能证明采样间无闪烁、随机出现概率相同或全部页面效果等价。此为任务专用固定合法home分支，生产随机默认未改；不能拿本轮受控结果补写旧r6随机原图或将模拟器FPS文字当真机性能收益。旧897资源失败、899测试失败、901–903及905取消保持原状态；Pad907/909有独立报告，本报告不覆盖其产物。

复核入口：[配对原始记录](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-phone-actual-analysis/phone-r4-paired-report.json)、[限定摘要](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-phone-actual-analysis/PHONE-R4-PAIRED-SUMMARY.json)、[before执行命令](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-phone-actual-analysis/before-READER-COMMANDS.json)、[after执行命令](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-phone-actual-analysis/after-READER-COMMANDS.json)、[pair执行命令](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-phone-actual-analysis/pair-READER-COMMANDS.json)。
