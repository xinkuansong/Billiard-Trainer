# 动作缩略图亮度 · 全量实施

2026-12-07，北京时间。用户看过三动作原生对照后明确“可以，继续吧”，授权按该效果推广全部动作库卡片与计划小图。

## 范围与验收

- 当前在用74个动作，资源目录也是74张；全部统一到已认可的liveReference，继续离线PNG、640×320、横向2:1。
- 保留原球形、缩略图放大／排布、机位、轨迹生成逻辑和底部渐变。重新渲染自然消费当前模型／已有线路，样图已明确说明此差异并获批准。
- 只修改生成器光影选择与74张缩略图；不改变精讲资源、交互页面布局、物理或用户训练数据。
- 验收：74/74原生导出、索引集合/尺寸/解码完整、三已认可样本像素核对、全量图册审查；最终App Bundle逐文件SHA及生产加载器解码；动作库／计划详情真实浅深页面取证。
- 本轮只到工作区接入与模拟器验证；不发布、不提交Git、不覆盖安装本人真机。

## 影响项

继承样图任务TP16/17/22的静态缩略图合同；TP29将生成器显式切至liveReference，保留旧版配方本身；TP35分开记录导出、包内校验、真实页面和真机边界；TP36同步规范及来源。本轮不改变页面合同，不启动整页迁移矩阵。

## 执行

- 生产`DrillThumbnailRenderer`已从plainLegacy改为liveReference；其他运行时图片消费者保持。
- 原74 PNG备份在`output/thumbnail-lighting-20261207/before-full/`。
- 导出任务：`thumbnail-lighting-full-20261207-r1`，冻结SHA `d2aa9413452804dbc4b3293b5a1926aad8f81d78d094b91e4749005a4fbde3bb`；Xcode26.2／iPhone17Pro／iOS26.2。
- 导出器只在隔离副本加入附件导出方法，正式测试文件不加批量默认出图入口；完整结果经XCTAttachment回传，不写冻结源码。
- 全量导出与全部有效球形排布回归2/2通过，0失败/跳过；完整build-for-testing通过。原始证据`full-r1/`已回传、校验并完成远端回收。
- 74个ID与有效索引完全一致，全部解码为640×320；4张全量图册已目视检查。c032/c052/c053与已认可样图逐像素一致（差异像素0）。证据`png-audit.json`。
- 74张PNG已原子回填，逐文件SHA与导出附件完全一致；回填前生成输入无漂移。证据`generated-sha256.json`、`import-result.json`。
- 最终包验证任务`thumbnail-lighting-verify-20261207-r1`，冻结SHA `cddf88a8dc04c8968c6e064504f6dea049e51db361300ccfb8c71b9e2c5983b3`；完整构建通过；最终7/7测试通过，0失败、0跳过。


## 最终验收（完成）

- 最终包中74张PNG逐文件SHA256与本轮导出完全相同，且生产`DrillThumbnailStore`全部解码为640×320；既有精讲资源完整性检查也通过。原始结果：`output/thumbnail-lighting-20261207/verify-r1/evidence/test-summary.json`。
- 原生UI测试进入准度动作库与`plan_intermediate`计划，分别采集Light/Dark真实页面；四图已逐一目视审查。动作库c032/c052/c053与计划第一天c023/c032/c053均显示新光影，球／线可见，卡片底部渐变保留。
- 截图：`output/thumbnail-lighting-20261207/installed-library-Light.png`、`installed-library-Dark.png`、`installed-plan-Light.png`、`installed-plan-Dark.png`。页面顶部封面来自冻结时已有工作区内容，不属于本任务改动。
- 本轮全量导出/排布2项＋最终包/页面7项，共9/9专项测试通过。设备iPhone17Pro／iOS26.2，完整构建通过。未扩展到iPad、其他Runtime或真机；未发布或提交Git。
- 最终258个相关源文件与验证冻结版本无漂移；生产测试文件没有注入离线导出或一次性截图方法。`final-source-audit.json`记录范围与结果。
- 74张PNG由7,442,269字节增至10,443,350字节，增加3,001,081字节（约3MB）。继续使用静态PNG加载，不新增列表实时SceneKit渲染。
- `verify-r1/`原始证据先经`fetch --complete`校验；附件从独立CoW副本导出，原始xcresult未改。远端本任务build/source已按回执回收，临时模拟器状态deleted；本地证据、冻结副本和旧图备份保留。

结论：用户认可的光影已应用到全部74个动作，动作库卡片、计划行及其他复用同一资源的入口同步生效。工作区实施与本轮模拟器验收完成；真机效果待后续新版安装时核对。
