# StoreKit 本地交易回归

使用 `make -f scripts/Makefile test-storekit`。

2026-12-20 增加[终身会员恢复](../tasks/PRO-1220.md)的 9 项必跑用例，连同原有 11 项共核对 20 个方法的成功记录。另执行 AuthStateTests，逐项核实 9 个账号用例（含三项冷启动会话模拟）。包含模拟空读和真实本地 StoreKitTest 交易。第二轮新增重登查空、原账号补交付、开通后只完成一次、全新偏好仅有历史记录等用例。新建会员管理器用于检查重新读取，手机重启与跨日沙盒另验。

跨期回归分三层。先在 macOS 的隔离宿主中使用 StoreKitTest 的 [.purchaseDate](https://developer.apple.com/documentation/storekit/product/purchaseoption/purchasedate%28_%3Arenewalbehavior%3A%29) 设置 1、31、365 天前的终身交易，严格核对返回日期、交易 ID、无到期日和购买数量。使用正式会员服务，模拟登录身份。仅跑这一层可用 `python3 scripts/local_test_lifecycle.py run --task pro-age-host -- python3 scripts/storekit-age/run.py '{work}/age' '{evidence}'`。整组入口会先执行这一层。

iOS 17.0 本轮将指定的过去购买日期都返回为当天。iOS 侧使用本地交易，分别重建登录与会员对象，验证成功续期、临时离线及失效后原账号重登。HTTP 状态由 URLProtocol 提供。独立运行 `cd backend && NODE_ENV=test node --test test/sessionAge.test.js` 验证相应状态和 30 天临界点。没有修改系统时钟，真实长期观察另验。

临时工程仅在 CuePhys 的测试方案中运行宿主单测，保留 UI 测试目标本身，不改原工程。入口冻结当前源码、使用独立 Bundle ID，通过统一 fleet 借用 `compact-phone-floor`（iPhone SE3 / iOS17），完成后归还设备并回收临时构建；日志、xcresult、源码清单留在输出的受管 evidence 目录。不会覆盖用户正式 App 的数据。设备被占用则拒绝，不强占或自动建新设备。

2026-12-11：iOS26.3.1 下 `SKTestSession` 保存配置即报 `SKInternalErrorDomain Code=3`，随后商品为空、交易报 `notEntitled`。这与 [Apple 已确认的 FB22237318](https://developer.apple.com/forums/thread/826971) 一致。同一份产品代码及原断言在 iOS17 的资料/会员组47/47通过，包含原来失败的全部11项。当时的自动入口逐项核这11个方法的真实 Passed 记录，零执行或缺项返回失败。

不要通过删除断言、跳过交易、注入假商品、修改生产 entitlement 或扩大重试来掩盖该运行时缺陷。默认普通 UI 回归仍覆盖当前系统；StoreKit 交易回归单独走已实测可用的运行时。未来切换 Runtime 时重新验证真实商品加载、购买、到期、恢复、撤销及账号归属，再更新入口；当前修复不宣称解决 Apple 系统本身的缺陷。

此入口验证本地 StoreKitTest，不等于 App Store Connect 沙盒或真机真实付款。[本轮修复与部署报告](../tasks/login-flow-20261211/storekit-deploy/RESULTS.md)。
