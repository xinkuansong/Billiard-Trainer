# 角度与瞄准：仅选中球显示线名

状态：已实现并完成小屏原生验证；尚未覆盖安装真机。

2026-12-08用户指出多球画面重复的“瞄准线／进球线”文字太多，确认只显示选中目标对应线名。所有可行目标继续显示角度、角弧、两种线、假想球和管道，遵循原开关；选球即切换线名，单球模式保持原合同，无新设置。

## 实现与局部规范

TP22按本页业务调整线名范围；TP14/18继承选中目标与袋口归属，TP16继承正式/临时俯视同源图解，TP35验证实际切换和原图。原AD01完整清单与其未验项保留。

`AngleDynamicViewModel.refreshMultiTargetVisuals`对额外目标传入既有`showLineLabels: false`，主场景仍按原显示开关呈现选中目标。复用`diagramVisibleLabelIndices`过滤文字，不改线几何、避让算法、物理、数据或此前节点生命周期修复。

技术before、增量diff和文件哈希见`output/angle-selected-line-labels-20261208/`；用户原图保留为`user-before.jpg`。使用当前完整工作树冻结快照构建，不修改已运行快照。

## 验证

扩展既有多目标辅助开关测试，检查选球前后主目标拥有角度及两种线名、其他目标保留角度及真实线，退出多球后单球线名保持。复用既有原生流程，追加切到1号球后的截图，覆盖2D、3D、临时俯视、管道、重启及退出多球。局部文字筛选只选最紧凑手机，未扩为全设备矩阵；本轮尚未安装真机。

### r1测试空跑（不计通过）

受管run `0567f30b22774334a7042f74b2fcd594`、snapshot `16c14cca3cdd72578167e8fc8887fbeb05c65b24b5afb4550e83d61ed4083c5f`构建成功；两个selector误合成一个参数，xcodebuild返回0但xcresult实际0项、result unknown。已明确拒绝通过。旧run/manifest保存在证据根r1目录，完整结果仍在local-test-runs；work已被原脚本按退出码回收，此缺陷也已纠正。

r2使用独立TEST_SELECTOR参数，make -n真实argv核对两项，通过条件增加6逻辑＋1原生=7项实际通过且0失败/跳过，空跑不再成功收尾。App代码未改，r2有效结果见下。

## r2实际结果与独立收尾

受管run `320b0b3059bc4edd95e08304fdfdaa8c`，与r1同一snapshot `16c14cca3cdd72578167e8fc8887fbeb05c65b24b5afb4550e83d61ed4083c5f`。SE3/iOS26.3.1，build/test命令均退出0；6项AngleMultiTargetTests与1项原生完整多球流程实际全部通过，0失败/跳过。不是由进程退出码推断：`final-audit.json`按源文件实际方法清单匹配xcresult每个nodeIdentifier及Passed，并核修改的3文件与冻结源码哈希一致。

启动时收尾脚本误写8项预期，运行中发现实际类为6方法后虽已修正磁盘脚本，已启动Python仍执行旧8项断言，故收尾进程退出1。保留原始command.log及`r2-runner-launched.py`；独立逐名称检查确认应为7项并全部通过，不改写原始失败、不降低App断言。已据完整证据通过生命周期complete收尾。

11张原生PNG已导出，逐张查看关键5态：选8、选1、3D、临时俯视、关闭多球。两颗可行球的角度/线/假想球/管道保留；只选中球有两处线名，切球跟随，退出多球恢复原单球图解。运行警告有1条优先级倒置，未据此宣称零警告或性能改善。

本轮仅改本页额外图解的文字参数，不改共享默认/几何/避让/节点归属。未跑新版iPad、15球长时或真机安装/手感验收；此前真机拖动正常的反馈属于上轮崩溃修复，不作为本轮新文字显示已验依据。

证据：`output/angle-selected-line-labels-20261208/`保存技术before/diff、完整snapshot manifest、实际方法审计与便览图；原始构建/xcresult/22附件在对应`output/local-test-runs/<run>/evidence/`。共享小屏租约归还，工作目录回收，用户手机与数据未改。
