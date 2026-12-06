# 性别与收藏配色（2026-12-06，北京时间）

## 最终修改

用户要求头像男蓝、女偏红，并追加“我的”页收藏以及其他相关爱心同款玫红。采用 iOS 动态 systemBlue / systemPink；参考 Apple [Color](https://developer.apple.com/design/human-interface-guidelines/color)。性别映射为本次产品选择，并非Apple性别规范。

- Color.btGenderMale / btGenderFemale 包装两种动态系统色；ProfileAvatarView按性别选色，原白色符号、圆描边、20/24pt和未设置隐藏保持。
- 独立语义色btFavorite使用systemPink，覆盖ProfileView收藏入口、BTDrillCard行卡、BTDrillGridCard封面、DrillDetailView已收藏态及FavoriteDrillsView空态。未收藏仍为灰/白空心；逻辑和数据层不改。
- BTEmptyState新增iconColor默认btPrimary，收藏页显式传btFavorite，其他空态保留默认。
- 共七个生产文件，保留工作区已有修改。没有新增测试，按实际范围复用现有UI检查。

## 验证结论

- Swift语法、定向diff和文档体积门禁通过；r3完整App及测试构建通过。
- r3冻结快照：tmp/gender-favorites-20261206-r3-bundle；SHA `3a290a2f19b0733dcdc6fc5410be1c69f4e307056a940f718958694cc5c77a41`。七个生产文件与此快照一致。
- 主任务 `gender-favorites-phone-20261206-r3`，Mac mini / iPhone17 Pro / iOS26.2。原两条检查0通过、2失败，不能写成通过：
  - `testProfileDetailsHeaderAndSettingsMenu`已经附加header-light截图，随后写只读源码目录output失败（Code513）。
  - `testGuestProfileBirthdaySaveCancelClearAndPersistence`第247行选择“男”后即时状态断言失败；录屏末帧仍为未设置，不能仅归因于等待或据此认定产品根因。男性配色和保存/重启流程未获原生验证。数据层和菜单行为未在本轮更改，未独立做旧版对照。
- 队列空闲后保护原构建，使用同一未改产物，通过生命周期新临时设备补跑既有PersonalInfoBindingUITests的浅色/深色两条：**2通过、0失败、0跳过**。直接XCTAttachment取证，不写源码树；[补查结果](../../output/gender-colors-20261206/r3/evidence/recheck/test-summary.json)。不覆盖原失败。
- 原生已打开审阅：我的页浅色女性角标+收藏爱心；个人信息女性浅/深色。白符号清楚、同款玫红、我的入口灰圆底保持。深色截图有系统Apple智能通知遮住导航，未遮住性别角标，不能据此验导航布局。
- 原始截图来源不同于用户真机基线，仅比较目标配色，不作跨设备像素一致结论。
- 未验：男性角标原生呈现、男性深色、游客性别保存/重启、其他收藏入口逐页截图、iPad及真机。其他收藏绘制入口已全量源码核对并包含在通过构建中。

[我的页效果](../../output/gender-colors-20261206/screenshots/profile-light.png) · [个人信息浅色](../../output/gender-colors-20261206/screenshots/personal-info-light.png) · [个人信息深色](../../output/gender-colors-20261206/screenshots/personal-info-dark.png)

## 失败与资源记录

- 原仅性别job在queued阶段因用户扩展范围取消，无测试结果。
- r2编译失败FL-334：遗漏ShapeStyle.btFavorite入口；r3补齐并构建通过。r2日志保留。
- 原两次旧快照已逐文件比对后移除：仅本轮已知源差异已归档，最终r3快照保留。所有旧失败日志与原始xcresult保留。
- r3原失败临时设备已按任务归属/导出证据精确退役并回收；补查临时设备成功后由生命周期回收。远端源码/构建及快照已回收，最终complete回执见[cleanup-response.json](../../output/gender-colors-20261206/r3-final/cleanup-response.json)。
- 下一步：新版安装时核对男性与全部收藏入口；游客性别状态失败需要独立定位，不把本轮配色实施当作资料保存验收。
