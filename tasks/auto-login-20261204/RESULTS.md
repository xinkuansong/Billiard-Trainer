# 自动登录与重连修复

日期：2026-12-04（北京时间）。用户授权修复并验证，非必要不停下。

## 需求与根因

已登录用户重新打开 App 应自动恢复；短暂断网保留账号及本机数据，网络恢复后无需手动点击。主动退出、服务端明确拒绝刷新凭证时停止恢复，重新授权由本人完成。

FL-326：`bootstrap` 不论成功失败都将 `hasBootstrapped` 置真。唯一恢复入口 `retryBootstrap` 只由页面按钮调用；现有网络监控仅触发云同步，离线身份又被同步准入拒绝。因此首次请求失败后会一直停留离线。截图无法确定每次首个请求的具体失败类型，未把它武断归因为手机断网。

## 修复范围

- AuthState 独立监听网络恢复，并接受 App 前后台事件；账号恢复不依赖云同步同意。
- 前台失败后按 2、4、8、16、32、60 秒间隔重试，60 秒封顶；已知断网和进入后台停止定时重试，恢复网络或返回前台立即尝试。
- 单次在途请求合并，可信本机身份在初次请求及重试期间保持；只有服务端验证成功才允许认证后的私有请求。
- 主动退出立即撤销恢复代次，延迟返回不得恢复已退出或已切换的账号；确定凭证失效停止重试。
- 诊断仅记录请求错误类别和传输错误码，不输出令牌、URL、响应正文或账号标识。
- 不改云同步用户选择、不清除用户数据、不改变第三方授权边界。

## 验证结果

- r1 冻结源码：`3b3511624b997fe768cd5370d0b8262e9a40e887`，快照 `db24f65e6da55f0c7b22602f13d318637f17e4533bd05060c926a01ae6abf4df`；冻结时 runtime/test/config 与工作区无差异。
- Mac mini 作业 `auto-login-20261204-r1`：AuthState、APIClientProfile、V53AccountDataCoordinator、WeChatCallbackRouting 四套原生测试 **80/80 通过，0 失败、0 跳过**（iPhone 17 Pro / iOS 26.2 / Xcode 26.2）。包含新增 8 条自动恢复与退出边界测试、2 条刷新失败回归；测试网络与凭证均隔离，无生产账号写入。
- 本机签名 Release 构建 `8de39bcdb09a40cf81139de20e8eb225` **BUILD SUCCEEDED**；身份配置门禁通过、profile 包含当前连接设备，构建后源码与冻结版本无差异。
- 当前连接的本人 iPhone 16 Pro：正式 App 已停止，Application Support、Preferences、Documents 已重新备份。首次空 Documents 复制因本地目标不存在失败，显式建立目标后第二次成功；未把首次失败记为完整备份。
- 覆盖安装前再次备份（before-install），安装后启动前导出（after-install）。SQLite quick_check 通过，18 表逐行指纹、76 条训练记录及 4 个其他业务/偏好文件全部一致。首次正常启动与第二次冷启动均返回 success，并确认新安装目录下进程运行。
- **用户本轮明确回复“已经自动连接”**，本人 iPhone 上无需点击重连的恢复结果已确认。
- 吴荣荣的 iPhone 当前 unavailable，本轮未安装本次修复。

## 真机验收范围

已完成正式签名/配置检查、备份逐表基线、安装后启动前数据核对、两次正常启动，用户确认账号已自动连接。物理 Wi-Fi/蜂窝断网切换未在用户手机上执行；其失败/恢复与前后台状态由原生隔离测试覆盖。第三方真实微信授权仍沿用原接入任务待验状态，不把本轮自动恢复确认为新的 OAuth 验收。

## 证据与资源

证据根：`output/auto-login-20261204/`。手机业务备份位于 private（目录0700、文件0600），不可提交或作为缓存清理。远端 fetch 校验通过，complete 已回收本任务 build/source 和无其他引用的快照；临时模拟器已由生命周期回收。原始 xcresult、日志、截图及清理回执保留于 tests-r1；启动首页截图已查看，仅作为正常启动证据。本机在安装结束后通过 lifecycle complete 回收 work，构建日志/xcresult 与必要报告长期保留。

关键索引：
- `output/auto-login-20261204/tests-r1/evidence/test-summary.json` 与 `test-details.json`：真实测试数量及方法。
- `output/auto-login-20261204/candidate.json`、`release-identity.json`：产物及配置；appPath 是构建历史路径，work 回收后不可直接安装。
- `output/auto-login-20261204/data-check.json`、`installation-result.json`：安装与业务数据结果。
- `output/auto-login-20261204/private/`：本轮前后备份、冷启动回执；不提交。

用户复验结论仅适用于当前连接的本人 iPhone；其余设备、真实网络切换和微信首次授权边界如上，不扩大完成范围。
