# P36/P40 Pad 受控姿态 r4 配对结果

2026-12-10。限定结论：原版907与候选909，在iPad mini 6 / iOS 17.0(21A328) arm64模拟器、同一26秒协议下，九阶段记录的选位和45对母球姿态一致；逐张查看90张原PNG，所采样的构图与特写位置/内容未见视觉差异。此结论不关闭全视觉、真机或G4性能验收。

|项目|原版907|候选909|
|---|---:|---:|
|真实测试|1通过/0失败/0跳过|1通过/0失败/0跳过|
|目标附件|81，缺失0|81，缺失0|
|原有序输入/原文solver精确重放|51/51|50/50|
|启动/机位阶段|3/9|3/9|
|有效/保留全部请求样本|42/45|42/45|
|直接原PNG审查|45|45|

实际selector为 `V52DailyClearanceUITests/testControlledCueHomeVisualPadDiagnostics()`。原版source `58ae50ba98542533104da2c0524508847d0911a4e87a6587afaec2ed607e9f59`；候选source `258a038c15b5aa26d29655906b70afc3ef2bbeab85aba0f83e91bf5daf5ba100`。nonce/PID、scene/node及完整raw字段按已封存reader绑定；原件仅独立克隆后初始化与导出，无改写原归档。最终逐字及完整mode复核见[保全记录](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-paired-actual-analysis/pad-r4-final-preservation.json)。

每次启动依次2D、第三人称、第一人称；有效数均为4/5/5。三个首个2D请求两侧均无HUD，全部保留为无效，不用于HUD内容结论。每阶段至少2个有效样本与松手消失断言在真实测试中通过。原始5个请求offset和所有字段/图片断言保持；26秒协议及[0.5,25.5]有效窗口不冒称旧12秒协议。

9/9首次placement的previous均nil；五类障碍几何multiset（含重数）一致，非障碍输入和viewport数值无差异，实际结果完全相同。有序输入9/9不同，差异完整保留；实际重放使用各自原顺序，没有排序生产输入或放宽浮点比较。45/45配对的选定/当前home、bounds、position、model orientation/world和presentation world的值及Float bits无差异；运行身份另列。51与50是实际事件数量，不裁剪为相同样本数。

原图观察：有效2D图特写在右侧台呢；第三人称在母球右侧台呢；第一人称在母球上方墙面。1号球、圆和线条可见，圆完整入屏，侧栏方向/杆速/击球点控件保留。三个启动中对应构图与HUD未见视觉差异。所有45对原图路径/SHA、有效状态与逐图观察列于[原图审查](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-paired-actual-analysis/image-review/PAIRED-VISUAL-REVIEW.md)；未生成联系图，按原metadata横屏查看，未裁剪或重绘原件。

PNG/AX/姿态/lifecycle是顺序观察，不能声称同帧原子；静态样本不证明采样间无闪烁或出现概率相同。不把FPS文字、请求/采集耗时当帧率或操作延迟提升；不泛化消除raw scene业务差异。Phone需独立实际作业；旧897资源失败、899测试失败及901–903/905取消保持原状态，不用r4补写历史通过。生产代码、旧reader和历史原件未改。

复核入口：[配对数据](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-paired-actual-analysis/pad-r4-paired-report.json)、[摘要](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-paired-actual-analysis/PAD-R4-PAIRED-SUMMARY.json)、[执行命令](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-paired-actual-analysis/READER-COMMANDS.json)。主控已独立复算完整analyze/pair相等并直接检查九张候选sample2；本报告补足45张候选全部原图审查。
