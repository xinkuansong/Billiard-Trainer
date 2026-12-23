# 并行进桌改动复核

fbecb0e322113067f8d4 → a43b40d67c0792af8c13。77 个过期对象中仅 trace.cache 的卡片正文或原件列表有变化，多处旧引用没有同步。暂不接受旧代。已对 [修订补丁](anchors.patch) 做 git apply --check、Python 语法与 JSON 解析校验，未应用。

- AppRouter 插入手机进桌路径后，训练控制相关 5 段逐字重定位到 119、122–131、133–143、133–147、155–174。原 96 等行已指向调试入口。改 guide.V02、journey.schedule 及 substance.json。
- AngleTrainingScene 旧 1274、1908 逐字重定位到 1281、1915，分别是 CameraRig 构造与 TableBranding 显隐。改 surfaces.py 和 surfaces.json。
- trace.cache 已覆盖手机前台、同代、最后一桌、指定页面和移动渲染条件。TableModelLoader 501–568、627–644、670–689 与 AngleTrainingScene 534–576 可证预建、独占认领与析构异步归还。substance.json 仍使用改动前补证，按当前主卡更新 18 处。无需提高实机验收状态。
- TrainingHomeView 1825 改调 openDailyClearance。补 AppRouter 68–77 至 daily 和两处页面采集，连到 MainTabView 195–196。AngleHomeView 674–682 仍先判权限，再调 openPractice。AppRouter 79–86 保留入栈，手机仅对两种编排台路由跳过推入动画。现有训练和练习页断言不需改文案。

主控应用后需按新代重新检查原件及补证。此处未签收、未同步、未执行 App 测试。
