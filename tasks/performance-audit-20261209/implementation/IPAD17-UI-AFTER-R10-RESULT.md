# iPad 最低系统候选 r10 实际结果

2026-12-10 归档复核，实际运行于12月9日。**2项：D1通过、V79失败，0跳过。** 原版同协议也是1通过/1失败。D1计划卡与训练目标的最低系统入口补验已完成；V79播放不能记通过，整批仍未验收。

## 身份与原件

- 作业 `perf-wave1-pad17-ui-diagnostic-after-20261209-r10`，seq904；完整构建成功，执行设备 iPad mini 6 / iOS17.0（21A328），arm64，横屏1133×744pt。
- 候选snapshot `bfe1ad10364826e45c6a59ab927e47db6d90d5b8dbba1c630aecda035d12a609`；对照 `1eb8830adfde11b6b2a4b9e53059a1f7968afb6af9e3dff035db83a5f80772ec`。每侧4916文件，恰12个已批准生产差异，其余4904及执行位相同；两方法、8秒启动/90秒最终断言和诊断工具相同。
- [原件](../../../output/performance-wave1-20261209/pad17-ui-diagnostic-after-r10-evidence)的1438项证据SHA全部核验；在独立inode克隆上导出xcresult。导出前后原件1444个文件的名称/SHA/尺寸/mode均不变；克隆新增数据库不回写原件。见[保全证明](../../../output/performance-wave1-20261209/pad17-ui-diagnostic-after-r10-review/preservation-proof.json)。
- 已verified＋complete；仅本作业失败临时设备 `62BDC5C3-6331-479F-A72C-FA1B831B4ABF` 在无租约、Shutdown及证据归档后精确退役删除。远端本job build/source和无引用snapshot已按队列清理，原始证据保留。

## 实际方法与画面

| V54ScheduleUITests 方法 | 结果 | 实际方法总时长 |
|---|---|---:|
| testD1PlanListAndTrainingGoalThroughCurrentNavigation | Passed | 42.914626秒 |
| testV79HistorySourceOpensActualLibraryPlayback | Failed | 34.946345秒 |

时长含导航、等待与诊断，不是页面响应性能。完整执行窗口95.554秒，xcresult runtimeWarnings为空；不据此推断所有运行日志均无警告。

主控已打开候选全部9张原PNG：3张帮助入口、计划卡、目标页、历史来源及3张点击前后回放页。另打开原版计划/目标两张配对图核对：模板仍为“测试名字”，四动作顺序、已在今日安排、已练3次相同；目标1/4天、25%、每周4天选中及布局相同。系统时钟不同，未声称逐像素一致。截图与完整方法通过共同支持所测D1入口、计数和呈现保持；不代替全部页面/所有数据组合或G4。

## V79失败与对照边界

历史详情成功进入“半台直线球”来源页。滚动后实际AX播放按钮frame为 `(20,171,44,44)`，测试点击其中心 `(42,193)`；原版相应中心为 `(42,198.5)`，不能称坐标逐值相同。候选诊断nonce `feab6955-1b34-4a70-997c-d26707e87035`，9条有序事件的文件SHA为 `57588bf347a4757c458bca4c60ef40723e579b7c0e433fcd1d748746b7edd89c`。

该点击真实进入 `_UIShapeHitTestingView`，随后记录 `controls.clearTap`；采到的前缀没有播放action/toggle/solve事件。8秒后仍为等待回放，原8秒断言失败，未执行90秒最终检查。点击前后原图仍显示播放三角与相同等待画面。原版同协议已实证同一回调及失败，见[原版记录](IPAD17-UI-R10-RESULT.md)。

这证明所测原/候选均存在可见播放中心未触发播放的现象；内部命中机制尚未确定，不能仅由这9条前缀推断完整因果或宣称优化导致/解决。相关DrillSceneView和按钮样式不是本轮12项生产改动。本性能批次保留失败、不改点击坐标猜位置、不延长启动断言或修改产品行为喂绿；该最低系统播放入口另列未解决事项。

## 结论范围

D1最低系统计划/目标消费者通过。D4逻辑/公开读取22项的既有通过不受此报告改写，但历史来源页完整播放仍未通过。P36受控画面、Release原生三轮、分配/峰值和后置真机验收继续独立推进。
