# 封面重设计 · 当前状态

真源PLAN-v15。用户选A贴台低机位并授权连续推进。B00–B12（含横图伴随批）已完成本轮内部制作、接入与验证。最终70主图+12横图全部原生；早期生成式候选仅历史保留。

[结果与证据](../../output/cover-redesign-20261207/integration/REVIEW.md)。全套和376组实页前后对照已整理。用户逐图反馈未收到，真机未验；后续按反馈修订，无待执行制作批次。受管run收尾见integration/lifecycle-complete.json。

2026-12-07 后续反馈：用户认为台呢太亮、偏黄绿，要求逐张海报调整并看三档；明确否决对App截图调色。已完成前六期A/B/C共18张2000×1500原生试色，正式82图SHA均保持。A现版配方、B稍深绿、C更深绿，等待用户选择后推进全量；每张仅改TaiNi材质，机位/球位/号码姿态/灯光保持。原生采集测试1/1通过、18份几何与UV等检查通过；对照页output/cover-redesign-20261207/cloth-color-options/native-index.html，细节见同目录README.md。

最新反馈覆盖上一段待选状态：用户否决上一组三档，明确要求“亮深绿”。上一轮降低饱和度、混灰的方向错误，停止沿用。cloth-bright-green-r2已完成：原生TaiNi不混灰、不降饱和度，去黄并保留鲜亮受光，前六期每期三档共18张；正式资源保持。采用上一轮私有源码基线，只替换原生采集配方，避免共享工作区的新变化混入对照。原生测试1/1、18份几何/UV等检查通过，两张总览及基本功B原尺寸已审；等待用户选色。对照见output/cover-redesign-20261207/cloth-bright-green-r2/native-index.html。

2026-12-07 用户已选择cloth-bright-green-r2的B“浓郁深绿”，授权制作一版。C01–C03连续推进：82张逐张原生重渲染→资源接入→必要App检查和前后对比。输出green-b-all，旧灰绿B不采用。

2026-12-07 C01–C03✅：已按亮深绿B完成82张原生重渲染与正式替换；82份结构与SHA核对、282逐球局部、24手机实页及组件/模板/球房海报复核完成。原生采集1/1、当前App验证16/16（0失败/跳过）；宽屏仅原生组件，未重新执行iPad全部导航或真机。远端两个作业已校验回传并收尾。最新[82张对比](../../output/cover-redesign-20261207/green-b-all/index.html) · [App效果](../../output/cover-redesign-20261207/green-b-all/app.html) · [报告及观察项](../../output/cover-redesign-20261207/green-b-all/RESULTS.md)。用户逐图反馈仍待，不预记认可。

2026-12-07 用户授权补齐本周训练trainingWeekly，同步检查共用登录页。新增W01/W02执行中，前82张B版保持。最新方案PLAN-v13.md，输出weekly-b。

- 最新内容反馈：用户认为现版内容太单薄；W01单球方案撤下，转多球纵深训练构图；色彩仍沿用已选B。原生单球作业r1取消，不作为交付。

- 用户已选多球纵深方向，并要求A/B/C比较；W01出候选，W02正式替换等待内容选择。当前生产trainingWeekly保持原图。

- 本轮已交付A/B/C内容候选与原版、手机/iPad两页24张实际截图（r5功能3/3通过）。推荐A的纵深内容；未作用户选定。iPad竖屏母球与“六”标签重叠列入W02，正式替换前独立取景；生产trainingWeekly SHA保持。结果：`output/cover-redesign-20261207/weekly-b/RESULTS.md`，对比：同目录`index.html`。

2026-12-07 最新内容方向：用户要求白球、黑八、9号球并制作多个候选；W01-r2三版原生构图制作中，正式资源保持。见PLAN-v14.md与output/cover-redesign-20261207/weekly-8-9/。

W01-r2已交付白球/黑八/9号A/B/C原生构图：最终r2原生+手机2/2通过，9号经换机位露出，球姿/UV不变；最终两页8张手机对比。推荐B，待用户选择，未替换生产。r1 iPad1/1及16张仅为初版，最终r2 iPad与深色/时段待W02。三作业已回传并收尾。见weekly-8-9/RESULTS.md。

2026-12-07 用户已选择最终r2 A。W02正式trainingWeekly已替换为candidate-A，进入当前源码手机/iPad横竖、浅深/时段/字号验证。最新PLAN-v15；output/cover-redesign-20261207/weekly-final-a/。此前推荐B不再作为待选决定。

W02复验中：手机UI通过；独立actool确认正式包为选中A（PNG严格像素等价断言失败已诊断，保留记录）。iPad首轮UI通过，但照片延展有镜像袋口；已修正宽卡取样，r2横竖复验进行中。

2026-12-07 W02✅：选定A已正式用于本周训练和登录；iPad宽卡半袋口镜像已通过空白内段取样修正。手机UI1/1、最终iPad横竖UI1/1，30张适用实页照片区审查完成。源图SHA与独立actool编译核对通过；首次严格像素相等断言失败保留并已诊断，不称全绿。82张B保持；真机未安装。见[最终图册](../../output/cover-redesign-20261207/weekly-final-a/index.html)、[报告](../../output/cover-redesign-20261207/weekly-final-a/RESULTS.md)。本批无待执行修改，后续按用户反馈。

2026-12-17 [新球房和蓝皮头复拍](../ROOM-LIGHTS-20261217.md)已接入。沿用深绿 B 与本周训练 A 的原生制作流程，更新 80 张系列封面、1 张共用图、4 张引导图。详情横图按现行 128 点高度居中取景。见[实页与新旧对比](../../output/room-final-1217/index.html)。
