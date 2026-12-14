# D04C Profile 主控补充分域审查

2026-12-09；基线与主清单相同。主控代审 Profile 的27个Swift文件，逐文件事实及SHA见 `coverage/D04C-PROFILE.json`。仅静态性能执行路径审查；简单页面完整阅读，较大页面采用结构、全部副作用入口/消费者检索和关键方法精读，不声称逐行正确性审计。未操作登录、订阅、清缓存、账号删除或真实用户照片。

## 发现及归属

### PROFILE-P01：训练目标仍全历史取数并在界面求值时重复聚合（P2，静态确认）

- 真实入口：`ProfileView:98–99` → `TrainingGoalView`。后者 `:81,88–91` 的 `@Query` 只有owner过滤，无时间/kind限制。`:237–258` 的周/月指标调用 `TrainingGoalMetrics.daysTrained:27–33`，对全部会话做kind过滤、日期过滤、map、Set。`:132,136,139,150,161` 多处引用计算属性，不能假定SwiftUI自动将这些调用合成一次。
- 影响随该owner的历史会话数量增长；改目标天数、相关观察状态或数据刷新可使聚合重算。不是每秒/每帧自主执行，也不能从源码推导当前耗时或认定所有关联payload都已物化。
- **反证**：`ProfileView:16–28,146–156` 的月概览已使用active-tab/path/scene/account gate、TrainingAnalyticsPageState及TrainingReadService，不能把训练目标旧路径外推为个人首页全历史扫表。`TrainingGoalMetrics.monthlyOverview` 的存在不证明当前个人首页调用它。
- 与D04B计划卡片/笔记和D05读模型归入“历史数据规模与重复聚合”同一优化方向；实际方法仍独立验证，建议用100/1000/10000条合成会话测首次进入、改目标、数据通知与滚动，记录query/聚合/主线程间隙。替换时需保持kind及自然日统计口径。

### 共用渲染风险的新增消费者，不重复计数

`ClothColorSelectionView:9`、`RoomStyleSelectionView:9`、`TableStyleSelectionView:9` 使用 `AppearanceCombinationPreview`。其 `makeUIView:13–45` 同步建立liveReference场景及房间；`updateUIView:48–62` 应用table/cloth/room后setNeedsDisplay，受D02冷资源/反射与等值材质更新机制影响。实际视图是4×MSAA、isPlaying=false、rendersContinuously=false；`:70–75`拆除时清scene/delegate。`AngleTrainingScene:1375–1407` 有同房间及probe输入等值保护，不是每次偏好通知重烘焙。纳入D02-002/004验证矩阵，不新增“常驻持续渲染”结论。

### 头像入口交D05合并，不把压缩文件大小当峰值内存

`PersonalInfoView:402–410` 取完整照片Data后UIImage，裁切确认 `AvatarCropView:42` 同步调用 `AvatarImageProcessor.cropped`。后者 `AvatarStore:275–305` 对非up方向图像先按原image.size normalize，再裁切；jpegData后续再缩为512×512并按编码字节降质量。最终输出限制不等于输入/normalize峰值有同样上界。具体保存队列、缓存及头像服务结论由D05统一，未读取用户真实照片。

## 已核查保护与适用范围

- FavoriteDrillsView：owner限定收藏Query；loadFallbackDrills后Set过滤；LazyVStack；单IDpending写保护。不是逐帧加载，也不能把调用loadFallbackDrills解释为每次重解全内容（服务缓存由D05核查）。
- LoginView：activeMethod单操作，保存Task，onDisappear取消。Settings绑定同样有bindingMethod单操作及离页取消。订阅页调用SubscriptionManager的load/coalesced entitlement/恢复购买，按钮有loading/busy状态；无页面自建轮询。服务内部归D05。
- Settings：仅数据管理页.task计算URLCache＋头像磁盘占用；清缓存和注销只有用户动作入口。本轮未执行。透明度有编辑草稿，通用偏好写入服务归D05。
- FirstRunProfileView、PersonalInfoView、TrainingGoalView：有限选项，保存由显式选择/完成触发。AvatarCrop滑块仅预览缩放，点击确认才裁切。
- OnboardingView/IntroPresentation正式介绍为6页静态图，IntroPager是有限HStack保存页面状态，不是6个SceneKit渲染器；欢迎logo1.7秒一次淡入，有Reduce Motion。冷启动产品等待另见D06。
- 5个IntroLab*Composition以及OnboardingStyleLab均DEBUG；RootView:210–244以显式`-intro.styles`接入。Lab保留一个SCNView按需绘制；其MainActor同步预测是设计实验入口，不归为正式每日清台开销。
- PhoneLoginView的60秒递归Task没有页面退出取消，但RootView:267–272只保留launch参数预览，正式登录未接入。保留低优先级测试工具线索，不计为在线用户发热原因。
- 球贴纸与球杆设置使用TableAssetImageCache/preview缓存：BallStickerAppearance:10,25–33和CueStyleModel:124–126。未将按钮body中的调用直接当作每次磁盘解码。About、ProfileAvatar、品牌构图均无独立计时器。

## 边界

本补充只提供代码机制与真实入口；0条新运行证据。未测图片解码内存、SwiftUI body次数、query耗时或GPU耗时。最终问题编号/去重由D04C主报告统一。
