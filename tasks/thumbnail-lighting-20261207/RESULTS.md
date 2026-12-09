# 动作库／计划缩略图光影样张

> 后续：用户已于2026-12-07认可样图并授权全量实施；本文件保留样图阶段记录，当前进度见[全量实施](IMPLEMENTATION.md)。

2026-12-07，北京时间。用户要求先按精讲图片标准做几个样张；本轮不替换正式图片。

范围：中台角度球（c032）、极薄角度球（c052）、中袋角度球（c053）。从现行生产生成器保留横向2:1、原缩略图球径、排布和线路；私有副本仅将配方参数接入`SequenceVideoExporter.Options.tutorialStills().resolvedRenderRecipe`（liveReference）。当前Bundle图片为用户可见before；另生成同一当前模型plainLegacy控制图，区分模型版本与光影。卡片沿用原生BTDrillGridCard及底部渐变；计划小图使用正式BTBakedDrillTable的64×32pt调用。对照板是原生组件样张拼板，不是整页截图。

## 影响项

- TP29：按业务调整，仅预览副本选择精讲同源配方；生产默认、球形、物理与内容保持。
- TP16/17/22：继承既有缩略图构图与线路，不更改坐标／相机算法。
- TP35：本轮目标是3个样本的原生组件预览；iPad／真机／完整页面／用户认可未验。
- TP36：候选与正式接入分开登记；确认后才推广全量。
- 本轮无页面合同变化，属于离线资源样图；不增加交互能力或整页适配范围。

## 复现

源码脚本与证据：`output/thumbnail-lighting-20261207/`。
`prepare.py`通过APFS CoW创建独立副本，复制前后完整文件/内容/执行位相同才继续，不宣称共享工作区其他写入者暂停。只在私有副本增加预览参数、图片注入及单次截图runner；正式Swift文件未改。

远端队列：`thumbnail-lighting-20261207-r1`；冻结SHA `6247478e8064ff53dd9c1e6b77497aca181788f22e2f48baceab858d12de7797`；Xcode26.2／iPhone17Pro／iOS26.2。

状态：样图已生成并完成原图／组件拼板检查，等待用户选择。正式资源未替换。

## 结果

- 完整iOS模拟器build-for-testing通过；`testThumbnailLightingPreview` 实际1/1通过、0失败、0跳过，含3个动作的9张原始图片及1张原生组件对照板。设备iPhone17Pro／iOS26.2。
- 已逐图查看3张候选原图与完整卡片／64×32pt计划行拼板；台呢和球面更亮，球／线可见，底部渐变仍沿用现行值。小图本身无法清楚辨读所有球号，不以放大图替代小尺寸判断。
- c053旧发布PNG与当前源码再渲染的线路不同；当前模型plainLegacy控制图与liveReference候选的线路一致。因此该差异来自既有源码／资产版本漂移，不是本轮改物理或球形。本轮不声称旧PNG与新PNG只存在亮度差异；当前Logo／台呢字标同样来自既有模型更新。
- 样图对照：`output/thumbnail-lighting-20261207/thumbnail-lighting-comparison.png`。真实精讲参照：`tutorial-reference-c052.png`；三个`*-control-current-model-legacy.png`为同模型旧光影控制。
- `production-unchanged.json`核对正式3个相关Swift文件和全部生产缩略图未改。预览代码仅位于冻结副本。
- 导出工具读取xcresult时修改其database.sqlite3，使第一次complete拒绝哈希漂移；原失败日志保留。随后独立回传未经本地导出工具修改的`raw-r1`并执行fetch --complete；原始证据与派生导出分别保存，未放宽校验。

仅为样张。尚未全量重新烘焙、接入App、安装真机或获得用户认可。下一步：用户看样图后决定是否按此光影统一动作库／计划缩略图，再独立实施全量更新与验收。

资源收尾实证：`raw-r1/cleanup-response.json`及`cleanup-receipt.json`已回传；远端本任务build/source目录已回收，临时模拟器状态deleted且lease为空。必要PNG、原始xcresult及冻结预览副本保留本地。
