# StoreKit 本地交易回归

使用 `make -f scripts/Makefile test-storekit`。

入口冻结当前源码、使用独立 Bundle ID，通过统一 fleet 借用 `compact-phone-floor`（iPhone SE3 / iOS17），完成后归还设备并回收临时构建；日志、xcresult、源码清单留在输出的受管 evidence 目录。不会覆盖用户正式 App 的数据。设备被占用则拒绝，不强占或自动建新设备。

2026-12-11：iOS26.3.1 下 `SKTestSession` 保存配置即报 `SKInternalErrorDomain Code=3`，随后商品为空、交易报 `notEntitled`。这与 [Apple 已确认的 FB22237318](https://developer.apple.com/forums/thread/826971) 一致。同一份产品代码及原断言在 iOS17 的资料/会员组47/47通过，包含原来失败的全部11项。自动入口逐项核这11个方法的真实 Passed 记录，零执行或缺项返回失败。

不要通过删除断言、跳过交易、注入假商品、修改生产 entitlement 或扩大重试来掩盖该运行时缺陷。默认普通 UI 回归仍覆盖当前系统；StoreKit 交易回归单独走已实测可用的运行时。未来切换 Runtime 时重新验证真实商品加载、购买、到期、恢复、撤销及账号归属，再更新入口；当前修复不宣称解决 Apple 系统本身的缺陷。

此入口验证本地 StoreKitTest，不等于 App Store Connect 沙盒或真机真实付款。[本轮修复与部署报告](../tasks/login-flow-20261211/storekit-deploy/RESULTS.md)。
