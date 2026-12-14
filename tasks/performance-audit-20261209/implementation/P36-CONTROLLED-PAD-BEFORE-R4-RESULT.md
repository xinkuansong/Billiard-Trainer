# Pad P40 受控姿态 r4：原版基线实际结果

2026-12-10。同模型 Test Engineer / UI Reviewer。**原版单侧采样、记录层严格校验及45张原PNG审查完成；尚无候选实测结果，视觉A/B、性能与G4不关闭。** 生产、双侧封存源码、历史reader/旧失败原件均未修改。

实际 job `perf-wave1-p36-controlled-pad-before-20261209-r4`（队列907）succeeded、exit0；build/lifecycle exit0。xcresult唯一方法 `V52DailyClearanceUITests/testControlledCueHomeVisualPadDiagnostics()` 为 **1 Passed / 0 Failed / 0 Skipped**。实际设备 iPad mini (6th generation)、iOS17.0 (21A328)、arm64，UID `F93CD8AA-91A7-4A46-AA36-0C7B57862A50`。源码snapshot `58ae50ba98542533104da2c0524508847d0911a4e87a6587afaec2ed607e9f59`；26秒持触、schema4、完成窗口[0.5,25.5]与5个原早期请求offset，明确不是旧12秒协议。

[原始归档](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-pad-before-r4-evidence) fetch `verified=true/evidence_available=true`；189项receipt完整SHA核验。`fetch --complete --defer-cleanup`已完成确认；设备及远端回收由主控管理，本子智能体未操作设备。原归档仅从独立CoW xcresult副本串行初始化/导出，未过滤附件；导出和逐图审查后复核，全部200个文件/目录的字节及完整mode与初始一致，见[保全记录](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-actual-analysis/pad-before-r4-final-preservation.json)。

批准的r4 reader实际index/analyze均exit0，**81目标附件齐全、3启动/9阶段、51/51保留的原有序placement输入按原Swift solver精确重放**；完整已发出事件前缀及容量/省略计数保留，未重建被省略的评估。完整结果见[实际report](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-actual-analysis/pad-before-r4-report.json)及[精简摘要](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-actual-analysis/PAD-BEFORE-R4-SUMMARY.json)。

|启动|2D有效/全部|第三人称有效/全部|第一人称有效/全部|
|---:|---:|---:|---:|
|1|4/5|5/5|5/5|
|2|4/5|5/5|5/5|
|3|4/5|5/5|5/5|

每次2D sample0确实无HUD，全部保留为无效样本；42/45有效，每阶段≥2，九次松手后消失原断言通过。九个阶段final收据的currentHome/modelOrientation均为原reseat处选定的identity；原始model/presentation及节点/scene/nonce/PID、读取区间均保留，不将跨父节点局部位置或采样间状态误称同一帧。九阶段首个保留gesture placement均previous=nil；它不等于截图采集时刻的placement，不据此改写截图坐标。

**45张原PNG逐张直接打开完成**，未以联系图替代。按原metadata横屏显示2266×1488（raw IHDR1488×2266），未旋转重写原件。三次启动对应机位的构图、球/球杆和特写可见内容未见肉眼变化；有效2D特写在右侧台呢、第三人称在母球右侧台呢、第一人称在母球上方墙面，圆完整入屏，未遮挡侧栏方向/杆速/击球点控件。2D首图无特写及自由模式提示单列，不当作完整HUD样本。逐图原路径、SHA、有效性、观察在[逐图清单](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-actual-analysis/image-review/VISUAL-REVIEW.md)和[机器清单](/Users/song/projects/13.billiard_trainer/output/performance-wave1-20261209/p36-controlled-visual-r4-actual-analysis/image-review/VISUAL-REVIEW.json)。这是静态采样观察，不证明采样间无闪烁或像素逐字相等；状态栏/FPS文本不作性能指标。

候选将使用同r4协议、封存after snapshot `258a038c15b5aa26d29655906b70afc3ef2bbeab85aba0f83e91bf5daf5ba100`，精确job `perf-wave1-p36-controlled-pad-after-20261210-r4`。主控已排队909；新reader只追加该身份绑定，不修改旧reader或计算/有效性断言。待终态独立归档和解析后，再按相同role/启动/机位比较原ordered输入、几何multiset和实际PNG。Phone仍未完成本轮受控r4采集。旧897资源失败、899测量转换失败、901/902/903/905零执行取消继续原样留存，不被907结果追认。
