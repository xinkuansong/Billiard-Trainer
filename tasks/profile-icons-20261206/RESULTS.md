# 我的页菜单图标（2026-12-06）

用户确认：彩色图标配同色浅底，统一图标样式。只修改八个菜单入口；顶部冠球、布局/路由、全App其他图标不变。

## 实施

- 收藏玫红、个人信息与数据蓝、目标品牌绿、会员金、设置石墨灰、安全青绿、关于蓝灰。
- 同色浅10%／深18%圆底，32pt圆、16pt图形、medium字重；普通入口线性SF Symbols，爱心保留实心。关于使用info避免双重圆圈；列表皇冠改crown，顶部冠球原素材不变。
- BTIconBadge可选backgroundColor默认nil，保持其他消费者原行为。
- 改前基线：用户本轮真机截图，保存output/profile-icons-20261206/before/user-profile.png；与现行菜单代码对应。用户截图显示男性蓝角标，补充上轮男性视觉证据；不以此解释上轮游客资料断言失败。

## 验证

- Swift parse、目标diff空白检查通过。
- 六组资产前景与合成圆底的浅深对比度4.04–7.32:1，见output/profile-icons-20261206/contrast.json；此计算不含动态systemPink，玫红已在原生浅深截图核对。非全App无障碍审计。
- Mac mini iPhone17 Pro/iOS26.2，冻结快照0d0c4b47041d29edc736b0d72478a59a950ab99946dadcb6cc2b790c33a20a34。
- Job profile-icons-phone-20261206-r1：完整App与测试构建通过；PersonalInfoBindingUITests/testBothBindingsFromWeChatLogin、testBothBindingsDarkAppearance **2通过、0失败、0跳过**。结果见[原始摘要](../../output/profile-icons-20261206/archive/evidence/test-summary.json)。个人信息往返、绑定状态及账号安全导航保持。
- [浅色稳定菜单](../../output/profile-icons-20261206/screenshots/profile-light.png)与[深色稳定菜单](../../output/profile-icons-20261206/screenshots/profile-dark.png)均已打开原图审查：同一测试夹具，各八入口全可见；颜色/底色/图形符合确认方案，未见文字截断与行对齐回归。菜单皇冠为平面金色符号，心形保留玫红实心。
- menu-bottom两张附加截图处于返回导航转场，未作为稳定页面证据；menu-top稳定截图已覆盖全部八入口，无需扩大采集。共导出10张原生附件，视觉结论仅以上两张稳定菜单。
- 改前为用户真机截图、改后为模拟器夹具，账号/数据/会员状态不同，不能作整页逐像素对照；本轮免费账号，Pro分支同一图标样式已核源码但未独立原生覆盖。顶部冠球素材/逻辑与Tab不变；原有底栏下退出文字透出不属本轮新增。
- 目标7个源码/资产/测试文件与冻结快照逐字一致，哈希见output/profile-icons-20261206/source-hashes.json。保留其他任务已有工作区修改。
- 真机安装、iPad和小屏本轮未执行。

## 资源收尾

成功临时设备BAA78292-4F57-449E-A94D-5A4C0C82A68C由生命周期自动回收；本轮原始证据在output/profile-icons-20261206/archive，独立review副本仅用于xcresult读取，不改变回传收据。远端源码/构建及无引用快照已回收，complete回执见[cleanup-response.json](../../output/profile-icons-20261206/archive/cleanup-response.json)；最终源码快照保留在tmp/profile-icons-20261206-bundle。
