# 动作库分类说明

2026-12-08，北京时间。用户确认上一轮八句建议，并要求样式与练习页一致。

## 实施与页面合同

- `DrillCategory.caption` 保存已确认的八句说明；`DrillListView.sectionHeader` 传入现有 `BTLibrarySectionHeader.caption`。
- 与练习页复用同一组件：标题 `btTitle2`、说明 `btCaption` / `btTextSecondary`、组内 `Spacing.sm`，原背景、内距、吸顶与辅助功能组合语义不变。
- 按用户最新“一致”要求沿用组件现有单行尾部省略行为，不修改共享组件为另一套换行布局。范围仅分类标题，不涉及卡片内容、球桌或训练数据。
- 用户提供的改前图与练习页参考分别保存于 `output/library-captions-20261208/before-library-user.png`、`reference-practice-user.png`；其机型/系统没有实测，不作为同机前后像素对照。

## 验证

- 两个修改文件的 `swiftc -frontend -parse` 与 `git diff --check` 通过；语法检查不替代完整构建。
- 复制前后核对 4,890 个输入一致，生成独立只读快照，避免在验证期间依赖共享工作区的后续修改。冻结 SHA：`6aca4efc124350f5e70dfb052d97a0ddf563bb7e833bc3c9e846bb9db36ba076`。
- Mac mini / Xcode 26.2 / iOS 26.2 / iPhone SE 第三代：`library-captions-compact-20261208-r1`。使用既有分类重复切换和动作库巡游检查；完整构建通过；最终结果与原图审查见下。
- 真机未安装，iPad、大字号与深色未验证。

## 最终结果

- 完整 Debug `build-for-testing`：`TEST BUILD SUCCEEDED`。
- 原生检查实际执行 2 项：1 通过、1 失败、0 跳过。`GroupFilterLayoutUITests/testLibraryRepeatedGroups` 通过，五个筛选入口各重复三轮，所测首排与标题间距均为20pt。
- `ScreenshotTourUITests/testDrillLibraryOnly` 因3次命名截图写盘权限失败而失败：既有脚本回写只读快照下的 `build/v50/manual/light`。并非编译或页面崩溃；该测试仍明确记为失败，没有删除断言或改写结论。原始日志与测试包完整保留。
- 截图先作为 `XCTAttachment` 保存，后才发生命名文件写盘失败；已从原始结果的独立CoW副本导出15张分类检查图与3张巡游截图。原始结果不被导出工具修改。
- 实际目视6张动作库原图（首轮五个分类筛选与“全部”入口）：所见基础、准度、杆法、分离角、控力说明完整，灰色层级和标题间距正常，未出现逐字竖排或首排遮挡。筛选包含副分类，因此“走位”入口的首个分组可为杆法，未将筛选名冒称为截图中的分类标题。
- 代表图：`output/library-captions-20261208/after-library-SE.png`、`after-accuracy-SE.png`。原图750×1334，设备逻辑宽375pt；本轮为浅色。没有把用户提供的另一尺寸截图当作同机像素对照。
- 已核本次两个修改文件及共享标题组件与测试快照逐字节一致；依据 `final-source-audit.json`。
- 原始证据：`compact-r1-verified/evidence/`，fetch校验通过；摘要 `test-summary.json`。第一次回传因SSH连接停滞未完成，重连后重新完整回传校验，原失败测试状态保持。
- 本地语法、diff空白及文档体积门禁通过。新增进度文字一度使文件超限70字节，压缩本次条目后通过，未调整阈值或删除历史。

## 验证边界

八类文案均已接入同一组件；本轮原图未覆盖走位、特殊球路、综合球形三个标题，也未扩展标准手机、iPad、大字号、深色或真机。共享组件的原单行省略策略保持；本轮可见标题没有省略。未提交Git、未发布、未覆盖安装本人设备。

## 资源收尾

临时设备 `08E7AC54-3609-4C49-BDA3-9A3FBEA7EDC5` 已按生命周期精确退役并删除；队列complete已回收本任务build/source及无人引用的远端快照。保留已校验原始证据和本地最终源码快照；本地独立编辑副本、xcresult导出副本和首次未完成回传副本已删除。
