# 瞄准修正投掷图的取景时序

2026-12-18 · [原始三批与更正](WAVE544.md) · [页面](../../../CuePhys/Features/AngleTraining/Views/AimingCorrectionView.swift) · [原生测试](../../../CuePhysUITests/S3_AimPointUITests.swift)

## 复现与修正

[三批 45 幅图复算](../../../output/i18n-20261213/wave64/546D/prior.log)中，常规屏繁中的接触点偏离图心约 0.05 pt，其余八张投掷图偏离 26.5 至 29.9 pt，约为一个球半径。第一批英文的「Object ball」压住了虚线球。后两批的文字已移开，但六张中有五张仍以 1 号球为中心。

[共用图层](../../../CuePhys/Core/Components/BTTableFigure.swift)在首帧和尺寸变化时更新取景。此前若教学计算稍晚返回，首帧会按目标球取景。接触点数据到达时画面尺寸不变，旧取景便会留下。现在这张图在数据就绪前显示台呢色占位和进度指示，有接触点后才建立图层。没有修改共用组件和击球计算。TP02、08、09、29、32 复核投影和图内标注，TP10、15 沿用原打点和滑杆，TP35、36 沿用[前批范围](WAVE544.md)。

原测试直接假定画面居中，在 1 号球恰好位于图心时会检查同一个位置两次。新断言根据假想球标签与虚线圆的固定垂直间距求球心，再检查两球中心距离为一个直径、中点位于图心、两球和文字互不相交。根据控件树实测图高换算标签内边距。离线另从接触点标签反推球心，交叉检查两种定位方式。

## 复验范围

[快照差异](../../../output/i18n-20261213/wave64/546D/stage.log)为页面和测试两份 Swift 文件，已通过语法解析。[两次构建输入](../../../output/i18n-20261213/wave64/548D/stage.log)的 5,161 份文件一致。快照为 `bd20391fd2632c79a9005c447c15e141143e81a61496c5fb28465679f31d4d92`。两次为独立的模拟器 Debug 构建。各自安装前后核对 2,914 个文件、主程序及扩展，两次指纹分别一致。

| 模拟器 | 原生用例 | 五幅图 × 三语 | 投掷图标签距球边 | 接触点距图心 |
|---|---|---|---|---|
| [iPhone 13 mini · iOS 17.0](../../../output/i18n-20261213/wave14/review-zdih/index.html) | [3/3](../../../output/i18n-20261213/wave64/546D/verified-return.json) | 15 幅，距图边至少 2.27 pt，标签间至少 12.02 pt | 约 7.3 pt 以上 | 不超过 0.06 pt |
| [iPhone 16 · iOS 26.2](../../../output/i18n-20261213/wave14/review-zdii/index.html) | [3/3](../../../output/i18n-20261213/wave64/548D/verified-return.json) | 15 幅，距图边至少 8.6 pt，标签间至少 10.7 pt | 约 6.5 pt 以上 | 不超过 0.18 pt |

[接触点位置复算](../../../output/i18n-20261213/wave64/546D/all.log)与[小屏](../../../output/i18n-20261213/wave64/546D/remote-review.json)、[常规屏](../../../output/i18n-20261213/wave64/548D/remote-review.json)的独立假想球标签定位，分别在控件树舍入误差内通过。表中采用两种量法较保守的结果。未改打点、力度、旋转、出射方向及物理参数。不同滑杆宽度下实调左塞读数不同，比较同机三语，不要求跨机读数相同。

[旧版英文压球](../../../output/i18n-20261213/wave64/540D/correction-throw-en.png) · [修订后英文](../../../output/i18n-20261213/wave64/546D/correction-throw-en.png) · [修订后繁中标题](../../../output/i18n-20261213/wave64/546D/correction-english-zh-Hant.png) · [两机对照](../../../output/i18n-20261213/wave64/488D/pages.html#correction-crop)

## 验收范围与剩余项

五批原始结果均已回传，逐份核对原始清单与校验回执。每批 19 幅原图和 19 份控件树，含英文返回导航。原图与结果包中的 PNG 摘要相同，评审目录用 APFS 独立克隆共享数据块。临时设备和已用完的远端构建目录均已归还。主程序和扩展实读每语种 4,175 键，174 份内容文件、704 张共用图，见[小屏安装包](../../../output/i18n-20261213/wave14/bundle-zdih.json)和[常规屏安装包](../../../output/i18n-20261213/wave14/bundle-zdii.json)。

[原图目录](../../../output/i18n-20261213/wave64/488D/pages.html)共有 64 组 189 幅，320、375、820、1440 四个浏览宽度复核通过。[跨版本验收索引](../../../output/i18n-20261213/evidence.html)累计 1,134 条，按测试方法、设备与系统版本分组，最近通过 518/520。iPhone 17 Pro、iOS 26.2 的游客同步与登录恢复两项旧失败继续保留。[可借设备核查](../../../output/i18n-20261213/wave64/548D/eligibility.log)未发现空闲名额。其他机型通过记录不冲销该两项。

[工作区核查](../../../output/i18n-20261213/wave64/546D/drift.log)中三语资源、动作、计划、11 个关键文件与冻结版一致。另有 31 份 Swift 文件变化及新增 LiveTableLighting.swift。文字筛查未发现新增可见文案，未将并行渲染变更计作本次构建通过。此前[容量不足](../../../output/i18n-20261213/wave64/546D/release-storage.json)的记录已保留。空间恢复后执行了同源 Release。

## 同源 Release

[未签名的模拟器构建通过](../../../output/local-test-runs/de7c1b1f6cd040febbd6af8ea18ac041/evidence/build.log)。[源码对照](../../../output/i18n-20261213/wave64/546D/paired.log)核对 5,161 份输入和其中 1,013 份 Swift 源文件。主应用与实时活动扩展均以简中为默认区域，无额外语种声明。[安装包读取](../../../output/local-test-runs/de7c1b1f6cd040febbd6af8ea18ac041/evidence/language.json)得到内部译稿 0 份、704 张共用精讲图和 74 张缩略图。[保存权限文案](../../../output/local-test-runs/de7c1b1f6cd040febbd6af8ea18ac041/evidence/purpose.txt)为「将训练分享卡保存到相册」，[测试专用的写入故障标记](../../../output/local-test-runs/de7c1b1f6cd040febbd6af8ea18ac041/evidence/injection.log)未进入主程序。已归还受管构建目录并保留输入清单与验收结果。未签名、未发布。[本人操作](HUMAN-ACCEPTANCE.md)单列，无需真人试读。
