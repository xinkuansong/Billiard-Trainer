# StoreKit 失败修复、后端部署与双设备生产验证

日期：2026-12-11。用户明确授权修复11项失败、部署后端并验证多设备登录。已完成；未推送Git或发布新版App。

## StoreKit：原因与修复

原11项失败共同发生在测试环境初始化阶段：`SKTestSession`保存配置、清除覆盖及交易均报`SKInternalErrorDomain Code=3`；随后`Product.products`返回空数组，直接购买报`notEntitled`。原始证据保留于`output/local-test-runs/4b16d1e3eccb4b3db3714b8a497e878e/evidence/test.log`，不是11个独立购买业务缺陷。

Apple记录了导致`SKTestSession`无法使用所选配置的[FB22237318](https://developer.apple.com/documentation/ios-ipados-release-notes/ios-ipados-26_5-release-notes)；[开发者论坛](https://developer.apple.com/forums/thread/826971)有DTS确认及不同Runtime的后续情况。因此没有把`notEntitled`直接解释成生产签名权限错误，也未修改支付业务、生产entitlement、商品ID或失败断言。

对照沿用相同的隔离Bundle ID、产品与测试代码，改用现有受管iPhone SE3/iOS17.0。完整V53资料/会员组**47/47通过**，原11项全部真实执行通过。覆盖商品加载、月/年订阅购买与到期、永久购买与恢复、账号归属、取消/待批准、批准/拒绝/撤销、并发购买、月会员升级永久等。

修复为可复现测试入口：`make -f scripts/Makefile test-storekit`，由`scripts/run_storekit_tests.py`冻结当前源码、隔离App、借用iOS17设备并执行原断言；额外逐项核11个方法的真实Passed记录，防止零执行被误判。结束在租约内恢复设备原关机状态。详见[使用说明](../../../scripts/STOREKIT-TESTS.md)。当前iOS26.3.1的系统缺陷仍存在；此修复不声称修复Apple Runtime本身。

| 验证 | 结果 | 受管证据编号 |
| --- | --- | --- |
| 首次Runtime对照 | 47/47，0跳过 | `1dc34fd6d6fa482885e13db2059859a3` |
| 最终make入口真实构建/测试 | 47/47，11个必需交易场景齐全 | `dac5860f3beb45c9b08f17f8c30c0831` |

上述编号位于仓库`output/local-test-runs/`，日志及`tests.xcresult`在其`evidence/`。最后新增的设备收尾分支单独检查真实启动子命令与归还关机状态，不重复扩跑已通过交易。

## 后端部署

已部署到`106.54.3.210:/opt/qiuji-backend`，重启`qiuji-api`，公网`https://api.cuephys.com/health`返回200。上线前生产预检通过，Apple、微信、数据库、JWT配置条件齐全；官网法律页沿用现状。

只发布7个文件：`src/models/User.js`、`src/routes/auth.js`、`src/routes/user.js`、`src/middleware/auth.js`、`src/services/accountDeletion.js`、`src/utils/jwt.js`、新增`src/services/authSessions.js`。六个旧线上文件均与工作区HEAD基线一致，发布后的七个文件SHA256与已验证候选一致。其他服务源码、入口、依赖清单和`.env`逐项哈希不变；没有批量迁移真实账号数据。

服务器受限备份`/root/auth-sessions-20261211/before.tar.gz`及部署清单已保留，权限目录0700。部署脚本具备健康检查失败时恢复本次文件的分支；本次未触发回滚。后续不能盲目回退到旧单refresh服务：新sid凭据不被旧版识别；不能用部署前数据库覆盖上线后数据。兼容边界见[ADR](../../../docs/ADR-auth-device-sessions.md)。

本目录`deploy-manifest.json`、`deployment.log`、`deployment-result.json`、`inventory-before.json`、`inventory-after.json`、`external-health.json`、`final-service-check.log`保存发布及核对证据，不包含密钥。

## 多设备登录验证

生产服务9组检查全部通过，见`production-smoke.log`：两个登录独立sid及refresh摘要；双端HTTPS独立刷新；并发刷新仅一个胜出；A退出仅撤销A；重登和迟到旧退出不影响新会话/B；access过期且refresh已旋转时仍可退出本机；旧凭据一次迁移且新设备继续有效；公网Apple身份验证仍拒绝无效身份；健康检查正常。两个人工合成账号已按本轮ID清理并回读确认。

进一步在**iPhone16 Pro Max与iPad Pro13，两台iOS26.3.1模拟器**用真实生产`APIClient`、各自Keychain和公网HTTPS执行四阶段，全部通过：

1. A保存本轮合成会话，使用服务端签发的过期access触发两个并发401，自动刷新成功并持久保存新refresh。
2. B在独立设备同样完成并发401→刷新→保存，A/B各持独立会话。
3. A重新启动测试宿主后仍能读取同账号资料，退出后服务端拒绝A旧凭据。
4. B重新启动测试宿主后仍可读取资料，证明A退出未使B掉线；随后B退出并清理Keychain。

证据：最终受管目录`evidence/native-1.xcresult`至`native-4.xcresult`、对应日志、`native-result.json`及`native-revision.json`。两台均通过fleet持有租约，结束卸载仅本任务隔离App并恢复原关机状态；生产合成账号清理确认见`native-server-cleanup.log`。未触碰用户正式App、账号或训练数据。

身份来源边界：测试用合成账号；只在短命、仅监听loopback的诊断进程中替代Apple身份校验，调用已部署的原登录路由生成独立会话。公网PM2服务未注入任何校验绕过，后续所有资料、刷新和退出均走公网真实服务。它证明生产会话和原生客户端多设备行为，**不是两台真机的Apple/微信授权UI验收**。

## 收尾与仍未覆盖

`final-source-check.json`核对7个线上文件与当前候选一致、11个客户端生产文件与双设备受测快照一致。构建、日志、xcresult和本次回归代码作为最终/关键失败证据保留，不登记自动退役；可再生work经生命周期回收。测试使用的合成凭据已撤销，未输出或保存到报告。

本地StoreKitTest通过不等于App Store Connect正式沙盒或真机购买验收；真实Apple/微信授权、真机支付与TestFlight/App Store发布不在本轮完成声明内。
