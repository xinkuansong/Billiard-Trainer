# W5空间三页执行记录

2026-11-30，进行中，未验收；前置W4闭合。

r1冻结原实现＋四条新宿主断言：空间自由普通杆/临时编辑退出、扎杆与跳球普通杆实际时钟。FIFO722原生构建测试中；commit d5a04725ed6e8560a087ec1f79f8853fc3f829d6、snapshot acdb4ef950b1e32fca43639ecca71a32a756fe95c1fccb609d54ea567809ca5e，归档source-through-w5-r1.bundle SHA256 b78ff17428cef21d5cf9944698158dac4827d1e862533fd491d7f9e86e3426dd；4,846输入独立恢复核验。初次归档命令相对路径错误，未提交错误归档；修正后新标签/全部输入验证成功才入队。主工作区未提交。

候选r2：空间自由worker同预测提取firstContact计划、与preview ID配对；答题worker按实际目标_N提取计划并跨保存失败保留，以physical shot ID配对。两类独立paths在真实节点应用后通知，完整action屏障结算，空间自由跨下一杆推荐仲裁；取消不兑现兜底。复用TrajectoryPlayback.FrameWrites锁作为空间自定义action的取消屏障，仅扩大内部可见性，不改变平面行为。自由完整球形提交及临时退出接共享决定；无目标仍有合法杆向走本页母球参考，纯查看/恢复原输入/取消保持。开球、示范、个人回放不安装普通计划；历史Schema与判题保持。

候选28项含三页正式UI普通杆、自由真实临时编辑、保存失败重试、空杆静止球屏障、真实空间库材质、暂停/手动接管/离页、开球负向及原示范/回放/异步归档回归。材料扰动仅为adapter测试，不能替代真实三消费者时序；静止球不挂额外action、不伪造应用时钟。仍待原生结果。

## r1原生失败基线

FIFO722新鲜构建成功，实际4项/4预期失败、0跳过；无身份缺项/重复。三页真实普通杆均在“从未安装事件计划”断言失败，自由临时2D纯查看保持FP通过、有效编辑退出仍FP而非TP。真实输入/出杆/结束前提通过；原件fetch哈希及xcresult树身份已核，无截图的宿主基线不当作视觉证据。隔离设备B2F704C3已核Shutdown/temporary/failed且归属本任务，按证据精确退役；原失败保留。

r2 FIFO723修复候选28项（21宿主、7UI）；commit `4310a69911f4051461ddd30b8f0b8439a902c5f2`、snapshot `3cbc5d4adce0c9219ac5595761613ee0bc3b88328f75f90545dd5b642228c325`，归档source-through-w5-r2.bundle SHA256 `026666927554ad3463e14cc0e3b983bf307898728995f8a3e3612689eb0b737e`，4,846输入独立恢复核验；构建测试中。相对原实现产品差异见r2-product.diff。

r2冻结后补充待测两条空间边界：真实斜碰目标先停（来自W0同几何但必须在空间求解中重新实证）、真实母球飞出且目标静止。两项新增在工作区，尚未纳入r2，不能引用r2为其通过。追加候选须固定新源。

## r2运行中发现选择器所属类错误

r2清单把三个testSettled…方法误列为SpatialPracticeRecoveryTests，实际在同文件第257行起的SpatialPracticeArchiveTests；原r2清单保留，实际执行数必须由xcresult核对，不称28项全部运行。r3补入正确三项类/方法身份，与新增两条空间边界共5项。原有FL-065纪律进一步明确为实际声明作用域核验；记FL-314，不删除所需回归。

## r3补充验证已入队

FIFO724，5项（空间目标先停/飞出两项＋正确Archive类归档三项）。commit `6900ec7390d152eb5162b562de00067159deb47e`，snapshot `729141446cd69b1ca6f18c2ae9dd526a1aa5529365432106fe6eb84d5949fded`；source-through-w5-r3.bundle SHA256 `8131d75823c6b540beaf453ba1ef61b58eb9abdecb640bdf53aac21aa700e5be`，4,846输入独立恢复通过。r2/r3生产代码相同，r3增加两个宿主方法；结果仍待回传。r3本地源码/校验副本已按归档证据收尾，保留上传包和归档。

## r2实际结果与r3补充

r2新鲜构建成功，xcresult实际25项：24通过、1失败、0跳过。三页正式普通杆及自由临时2D真实编辑均通过；原自由完整流程与双题示范/回放通过。侧看/方向条旧UI在扎杆第二页失败：方向输入后实际眼位X从-2.6335444变为-1.8047855，原容差0.001；录像可见回正，根因待定位。保留失败断言和原录像，不能宣布W5通过。原请求28项中的三项Archive类错配由r3补回，不修改r2原清单。

r3新鲜构建成功，5/5通过、0跳过，回传哈希、xcresult方法身份全部核对，无缺项/额外项/重复。空间目标先停实际targetRest=3.2676153s，应用帧3.2833333s；真实飞出为shotEnd=0.355s，不当成进袋。三个Archive方法均实际运行通过。其生产代码与r2相同。

r4 FIFO725仅增加诊断与连续方向输入回归，生产代码保持r2/r3；32个真实题库盘面连续8次调向、原三页手势UI共2方法。commit dcb960c4f9b5cddc9529e78d4a10cd0e9bdc4afc，snapshot 92473ff785c93112acc6bf63ded5c55ad83debf518db97308287832fc41571c4；4,846输入独立恢复已核。仍在执行。

## r4定位与r5/r6候选

r4原生构建成功，2项实际命中：32个真实题库盘面×8次连续调向宿主通过；原UI再次在扎杆页失败，1通过/1失败，0跳过。手动owner保持manual，但初始48.987°视场、2.6m眼高随后回32.070°；方向条前后的原始诊断及录像保留。不能将其直接归为方向条丢失manual。

进一步源码核对：同维度setCameraMode已有guard，未修改共享投影函数。题目安装中的saveDraft可进入write queue，busy使p01ShotFrozen，随后入场requestPlayerView被拒；可见全桌观察的调向沿用既有“回沿杆”合同。原宿主测试在设置投影后显式再选第三人称，修复了其前置现场，遗漏真实入场链；UI只读lastAimView，也未区别当前overview。

r5 FIFO726冻结未修复生产代码，增加实际page setup顺序的宿主断言，以及v67当前状态/v74请求轨迹诊断，保留原UI眼位断言；源commit b6227817ef557df4feda5040ee216ba21c1a48b2、snapshot b12c47e111886822a162ceeff9d53fbfeca8fb2c67e46ea903285e7de954ac51。结果待回传。

r6 FIFO727候选：题目入场请求按current question ID保留，写入等待解除且页面仍活跃后补一次实际杆姿和默认第三人称，离页清除。没有改写保存门禁、方向条/overview合同或物理解。新增入口宿主等真实canAdjust后断言当前view；原UI另读P01 state.view，不再仅把lastAimView当当前人称。合并全部W5选择器并补双题设置取消，固定33项（25宿主/8UI），待验证。commit197382195469c21e78dc5e95428c7be26cfaccbd、snapshot ff9065045c9d3819753f464208b0c8c3d1d78265787bbbebf88a12e2fbd9f5b0；4,846输入已独立恢复核验。

## 完整源码归档合并

为避免每轮重复保存完整资源包，r1–r5独立bundle已合并到`output/shot-camera-v79/source-through-w5-r6.bundle`，SHA256 `3b890ca9b72a9b2ca94eabbae1c4b68ed343fa8d7a3adf43532707a01346fd0a`。删除旧容器前，从新bundle独立恢复r1–r5各4,846个输入并逐项比对内容/执行位，全部相同；原tag、commit、各轮manifest及失败证据仍保留。恢复旧版本使用v79-w5-rN标签，验证记录archive-consolidation.json；旧bundle哈希保留历史身份，不要求旧容器仍在原路径。

r5实测更新：新鲜TEST BUILD SUCCEEDED，但生命周期容量门禁拒绝创建设备（同型号/Runtime上限2，r2/r4失败现场尚占用）。**实际0项测试，不计产品通过或失败基线**。build/lifecycle原件已fetch并核哈希。查实时inventory确认两台均本任务temporary/failed/Shutdown、无其他保护与租约；保留原证据/完整源码后按精确UDID退役回收，r6继续。未提高容量阈值、未碰其他任务设备。

### r7 投影边界修订（待验）

r6原生运行已暴露正式2D回归：题目写入解锁早于正式投影时，入场请求使rig成为透视，但scene仍声明2D。r7等待scene和host均正式3D，并在投影完成后唤醒；显式2D取消待发入场。新增延迟投影与2D取消覆盖，原有2D/保存重试断言保留。预定34方法，不预记结果。

### r6实际终态与r7身份

r6新鲜构建成功，实际33项32通过/1失败，0跳过，xcresult身份无缺项/额外项/重复。唯一失败为`testV79Formal2DAndSaveRetryRetainOneAcceptedShot`；8条UI全通过，包括原三页侧看方向条和双题设置取消/示范/回放。三页P01当前state.view均thirdPerson，原眼位容差0.001不变；三张侧看原图已审，见r6/visual-review.md。失败原件完整保留，2D修复待r7。

r7 FIFO728，34项候选，commit `dee1c1cb2e067e9cafad6d8b5285d54131abe284`、snapshot `f7653c98c5f3e1584eb0fe0d0fef3cfd6e2bf43f176173848d1c8017359077f0`；归档`output/shot-camera-v79/source-through-w5-r7.bundle` SHA256 `679aabb9a7894ed45ab5b8fe271bd7af0d15507e984890cc6d42f3d3783c4a30`，4,846输入已独立恢复。当前构建中，尚未通过。

## r7 最终验收

FIFO728新鲜构建成功；26宿主+8UI共34/34通过，0跳过/预期失败，xcresult逐方法无缺项/多项/重复。原件回传哈希通过，见r7/fetch-verification.json、r7/selector-audit.json、r7-audit.log。12张原图逐张已审（r7/visual-review.md），自由页按钮高亮疑点纳入W6。

双题实际入场、两种写入/投影次序、显式2D取消、原正式2D保存重试和原三页侧看断言全部通过；FL-315本次缺陷闭合。实际事件时钟见r7/real-clock.log，未把自由UI进袋盘与宿主首库盘混用。源commit dee1c1cb2e067e9cafad6d8b5285d54131abe284，snapshot f7653c98c5f3e1584eb0fe0d0fef3cfd6e2bf43f176173848d1c8017359077f0，4,846输入独立恢复核验，source-through-w5-r7.bundle SHA256 679aabb9a7894ed45ab5b8fe271bd7af0d15507e984890cc6d42f3d3783c4a30。远端complete已清本轮源码/构建/快照，回执r7-complete.log；失败轮证据保留。

W5功能批次闭合，接续W6全范围同源、关联入口、小屏/Pad及连续录像。自由按钮同步疑点、真机与用户手感明确保留，不外推为全产品验收。
