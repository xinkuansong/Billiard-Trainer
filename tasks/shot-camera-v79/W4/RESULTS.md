# W4 执行记录

2026-11-30，本批已闭合；以下原失败与各轮身份均保留。依赖W3 r9 38/38已闭合。范围四工具、六种普通击球分支、提交取景、恢复与回放。

## 修复前补充基线 r1

FIFO715，8个真实宿主方法。commit `1e8e3d0af6200c1a442c253c7fdfa9cbc38b6aa5`，snapshot `152632f77cf94504f5b77132a2ed0b6ff88625aaead48874df076fcadba75ec1`。归档 `output/shot-camera-v79/source-through-w4-r1.bundle`，SHA256 `83406b0738ff71abf9e3021fba16220dffae602f2a5b634a7e1b81ce1d1635e0`。4,846输入独立恢复核验一致。原生构建通过，8/8按预期失败、0跳过。六普通杆未安装事件计划；Diamond有效编辑后仍第一人称；Silu约束提交仍停全桌观察。xcresult结构身份8项无缺失/重复。失败脚本回显整段日志两次，审计已按xcresult实际身份计数，原日志保留。无UI截图的基线不冒充视觉证据。测试设备AADF6FD6已按登记精确退役，证据回传核验后complete清理该任务源码与构建。

## 修改候选 r2

- Bank/Kick最终展示、可击打草稿及自由预测在worker内冻结本杆事件计划；PositionPlaySolver最终solution同样携带。搜索候选不扫描相机计划。
- 四页普通杆不在触球立即切镜；实际节点应用后消费时钟，并由全部球action完成收尾；求解复原/自由终态与原停顿保留，取消不当作正常结算。
- Silu/PlanThree在真实结算包住推荐/角色顺延的镜头交接，过期frame写入取消；个人回放沿独立路径。
- Diamond/Silu接共享完整输入决定。无解/慢解可按公开目标取景，纯查看/取消恢复原人称，手动接管取消晚到结果；约束绘制结束才提交。
- 正式首页导航UI覆盖四页六击球分支、Diamond有效编辑/纯查看、Silu真实画约束；Silu DEBUG仅准备球位与袋，提交仍用真实手势与按钮。

r2原生构建通过；40项中33通过、7失败、0跳过。六普通分支及六正式2D宿主通过；7项失败为1个回放测试前提和6个UI按钮定位，详见FL-310/311及后文。测试清单见r2-selectors.json，失败不跳过。

## r2冻结后补查（待后续候选验证）

恢复保存的求解输入仍调用selectSolution，会被误记为新的用户选择；Silu/PlanThree已改为回显保存解，新增两项真实求解恢复回归。Silu.restore同时补代次取消，与PlanThree保持一致。r2不含这些后续修改，不能据r2结果宣称其通过。下一候选同时补Diamond求解/自由个人回放两项既有回归。

## r2固定源身份

FIFO716，commit `654e76fc5c6badc70de6f040fb7dc6eaa6d271c8`，snapshot `73cf23186697a2417f8d5b8f907592214ff131337555e874cdfe3e4f6e348ffb`。归档 `output/shot-camera-v79/source-through-w4-r2.bundle`，SHA256 `ba7ac3b10db0019f66bea38119d22b0da6ea7bf4b9f999570e964251f5bc2094`；4,846输入独立恢复核验一致，31宿主+9UI已结束，33/40、0跳过。后续补查改动不属于此固定源。原件回传哈希与xcresult身份审计通过，14张原图已导出，未完成全部目视，不作本批视觉验收。失败设备0DAFDE8F按归属登记退役，complete已清理本任务源码与构建。

## r2在跑时发现的回放测试前提

BankSolveReplayLifecycle在原4342行的`XCTAssertEqual(rig.overviewControlSelected, returnOverview, stage)`失败：期望true，实际false。prepareStoppedReplay先selectCushions(99)，R10/R12规定该用户决定即使无解也回公开目标第三人称；旧helper却继续使用选择前的overview快照。姿态/球形断言未删：将恢复基准移到筛选决定转场完成后的真实状态，并新增Bank/Diamond筛选后第三人称断言。原测试和失败保留在r2固定源与xcresult；修改待r3复验。

## r2 UI定位失败（待r3复验）

新toolShot使用`shot.strike`，实际BTTeachingTablePage第584行AX是`identifier + ".strike"`；`primaryControlID`只用于布局编辑标识。已改为`page + ".strike"`，不改产品、不删除真实点击断言。r2相应UI未执行击球，不能称通过；保留失败与截图，r3完整重跑。

## r3固定源

FIFO717，commit `300f37d562af920f99e75dd0f4634fab3b07e594`，snapshot `79b208ff26088930423c180a63f15e6989b83ab3d2a738442be08582132187ce`，36宿主+9UI共45项。归档`output/shot-camera-v79/source-through-w4-r3.bundle`，SHA256 `f76c41013008c4d10635c7e3ebeb30c957f8d898146d9b2b3f5d7308db0735dc`；4,846输入独立恢复核验一致。包括r2后保存解恢复、Diamond重置取消、Silu自动选择提交、双库进袋和Diamond回放补查，以及FL-310/311测试前提修正。

## r3新增双库夹具前提失败（FL-312）

36宿主已执行，其中双库方法在可击打解前提失败，未到播放；其余宿主通过，正式UI仍执行。r4仅修改该方法的真实球形准备，生产源码与r3逐文件一致（隔离提交差异仅BankKickManualSolveTests.swift 14增2删）。对该失败执行新鲜构建定向复验，不虚称r3全绿；最终整合源码全集回归仍归W6。

## r3结果与Silu真实手势前提

45项中43通过、2失败、0跳过，xcresult结构身份无缺失/重复；原件哈希核验通过，24张原图已逐张目视，见r3/visual-review.md。35宿主与8UI通过，FL-310回放基准和FL-311按钮定位已经过实际操作；未验收W4。

另一失败是Silu实际画约束后击球按钮90秒仍未就绪。已只读导出本任务失败设备隔离域的silu.json（r3-silu-failed-board.json），保存输入没有draft，球/袋保持原值。原截图也没有完整落区。原测试按displayedTable（含木边外框）8%起拖，而clothPoint仅允许真实台呢；目前根因假设为起点在可绘制区外，正以真实台呢投影与更强的constraint=true/drawing=false前提复验，不将假设冒充通过。

r5只冻结了输入诊断增强，未提交运行；r6追加仅DEBUG探针displayedCloth（同clothPoint平面）并让该UI读取台呢范围，其他产品运行逻辑不变。新增绘制前后原图及输入状态附件，仍走真实手势、求解与击球。r4针对双库夹具，r6针对Silu正式操作；最终全范围同源回归仍归W6。

## r4/r6复验与r7当前候选

r4 FIFO718原生构建通过，双库方法0/1、0跳过，仍在canStrike前提失败；练习双库seed31的相对平行库路线被工具推荐质量筛除。原xcresult和身份审计已保留，失败设备D72FD9AE按登记精确退役，本任务源码/构建已complete。r7改用既有工具典型盘面（母球-0.5/-0.2，目标0.1/0.1，袋1，杆速3.6），历史质量测试实际含右库→顶库解；当前工具VM及真实时钟复验待完成。

r6 FIFO719原生构建通过，Silu正式UI 1/1、0跳过，无缺失/重复。真实台呢内起拖后constraint=true且drawing=false，完整矩形原图可见；关闭临时2D回第三人称，真实第一人称击球及终态通过。5张原图逐张已审，见r6/visual-review.md。commit `00f00db244cd4b5d6608899b302650acd9ba752a`、snapshot `f9a0e6ee7dc5a5547bdd2b5ccd0e3bb292e473b6e9d1f4622538fa850667f097`；归档source-through-w4-r6.bundle SHA256 `655eb3ea6e2e58477a6ef849c1a3eb678650d1ba7ccb6e7d077acea9cfc8e231`，4,846输入独立恢复核验。设备自动收尾，本任务源码/构建已complete。

r7 FIFO720，commit `e052857501d6620e051477d5af151e10699da2c9`，snapshot `e2b1a622122a4c176a889070ee2d24e4a32dc81c68c5924ce624e7c5a726c544`；归档source-through-w4-r7.bundle SHA256 `ccef4bbc2adf7b6f649595a82be1cc910f2c3c84266005d38c3d70f8bbfa6332`，4,846输入独立恢复核验。定向双库方法在跑；W4仍未关闭。

## r7结果与r8有界实测

r7原生构建通过，0/1、0跳过，仍在可击打双库前提失败，未进入相机时序。历史典型盘面不能代表当前求解结果；失败原件、xcresult身份、源身份均已留存，设备657EB304按登记退役，任务源码/构建已complete。

r8改为有界的真实消费者盘面枚举：3个既有几何布局×2档力度×6袋，逐项走真实拖球/选袋/完整自动解算，记录实际解库数、路线与完整终态，再筛双库；找到可击打解后仍执行原全部进袋/两库/真实时钟断言。若集合无双库解则明确失败，不注入结果、不修改物理规则、不跳过。相机测试只要求真实可达输入，不据历史记录预认成功。归档source-through-w4-r8.bundle SHA256 1650ed01f35494734b97aa63b63b52f73881533e8e59f2bcad223074be77b4be，4,846输入独立恢复核验；当前结果待完成。

## W4验收闭合

r8 FIFO721原生构建及定向宿主1/1通过、0跳过，无缺失/额外/重复测试。commit `53d8f6b02717494c62c6523dd9fa65141ed5c5d9`、snapshot `571713b7a7f9c8e2820bcf75932b36b1d2a994346fc70a573c0bebc8f347ccc3`。真实枚举第8组建立双库解：母球(-0.5,-0.2)、目标(0.1,0.1)、袋4、力度4.8，实测右库→顶库；完整实际解集见r8附件。目标进袋0.7038984秒，目标节点实际应用到0.71666664秒才请求第三人称，前两库未触发；自然结束保留原解可撤销。原件回传哈希、xcresult身份及4,846输入独立恢复核验通过；设备自动收尾，complete已清理本任务源码/构建。没有新增截图，不把宿主时钟代替正式UI原图。

本批45个不同方法最终均有通过证据：r3中43项＋r6修正Silu手势1项＋r8真实双库1项；不能称同一源码45/45。r3→r8产品差异仅两个DEBUG诊断位置（见r3-to-r8-product.diff），Release行为未再改；最终整合源码全集重跑归W6。r3的24张、r6的5张原图逐张已审。FL-310/311/312/313均闭合，失败原件不覆盖。逐项完成标准见DOD-EVIDENCE.md。
