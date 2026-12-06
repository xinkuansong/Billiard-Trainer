# 恢复原模型皮头

2026-12-06（北京时间）。用户明确：最初皮头样式正确，只拿掉额外黑圈。此决定替代12月5日的“保留球冠并补侧面”方案。

## 当前修改

- 删除模型球杆的 `contactCrown`、新增侧面及其UV重建／缓存，恢复正式USDZ原有皮头轮廓与贴图。
- 原皮头极点直接对齐现有杆头定位，去掉额外球冠的轴向预留，避免删除后残留1.56 mm间隙。
- 保留多通道索引读取修复。没有资产时的程序化备用球杆仍需自身皮头；真实USDZ球杆不再使用它。
- 击球计算、杆法参数与正式资产不变。新增皮头保真测试以独立加载的原始PiTou网格为参照，核11样式×2运杆位置、无附加节点、极点及轮廓；原生近景按原版／inkDragon／circuit各侧、斜两图复验。

## 验证状态

iPhone SE / iOS26.3.1 构建成功，定向 XCTest 50项：49通过、1既有失败、0跳过。皮头保真4项、避让／接触42项全部通过。原版、inkDragon、circuit共6张原生近景已逐图检查：没有前端附加圆片，原皮头轮廓完整、无悬空间隙。

唯一失败仍是 `CueStyleTests.testStylesPreserveOriginalDimensionsPoseAndRestore`（20条断言），原版／UV版全杆网格不一致；此前未修改基线亦复现，证据见 `output/cue-tip-20261205/baseline-style-check/summary.json`。本轮未删除、跳过或放宽这项测试。正式USDZ的SHA256与上轮一致；本轮代码与测试SHA256记录在证据目录。

未安装或验证真机。模拟器截图使用生产场景和材质的近景取证，不能替代真机确认。

[恢复后的黑色皮头近景](../../output/cue-tip-original-20261206/native/inkDragon-oblique-original-tip.png)。XCTest完成后停止耗时的可选 `simctl diagnose` 采集；xcodebuild正常完成结果归档，结构化 `summary.json` 确认49通过／1失败／0跳过。已释放模拟器任务租约，受管测试工作区状态为 `reclaimed`，回收约1.73 GiB；截图、xcresult、源码副本与哈希保留。

证据：`output/cue-tip-original-20261206/`；受管run：`2b399641d001465ab2562dc2252d1c25`。

追加用户指定两球形复验：47/47通过，贴库高杆2.86°、后方正贴高杆16.46°，原生侧视与接触近景已核对，见 [贴库与后方贴球复验](CONTACT-RECHECK.md)。
