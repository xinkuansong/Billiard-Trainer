# 微信登录执行记录

日期：2026-12-03，北京时间。真源：[接入与验收方案](../launch-20261110/微信登录接入与真机验收方案_v1.md)。

## W1 配置核对

配置和凭据交付已核实，测试身份安排仍由 W4 按实际可用性落实。

- 用户本轮开发配置截图确认：AppID 为 `wx661c44520e8c8063`；iPhone/iPad Bundle 均为 `com.youbilliards.cuephys`，Universal Links 均为 `https://youbilliards.com/cuephys/wechat/`。测试 Bundle、备用链接未填写；使用正式身份候选验证，不另加测试应用。
- 16:04 公网检查：API 健康、源站 AASA、Apple CDN AASA、回调、隐私与协议页六项均 200。两份 AASA 均匹配 `KWH2GRNSKG.com.youbilliards.cuephys` 与 `/cuephys/wechat/*`。证据：`output/wechat-login-20261203/w1-public-endpoints.json`。
- SSH 核到实际后端目录 `/opt/qiuji-backend`，由 PM2 启动；`.env` 微信关闭且缺 AppID/Secret，Apple Bundle/所需配置存在。`server.js`、微信换码、auth 路由、生产预检和 User 模型五文件 SHA256 与本地一致。数据库 Apple/微信两个身份唯一稀疏索引实际存在。
- `/proc` 仅显示启动环境，不能证明 dotenv 加载后的运行时变量；结合入口代码及后续真实请求复验，不把 `/proc` 缺值判成服务未配置 Apple。
- 浏览器连接两次超时；原生 Edge 可读后遇当前 URL 禁止访问，已停止浏览器操作。后续后台字段由用户截图核对，没有绕过该限制。
- 用户已通过本任务 `save-secret.py` 在本机受控位置保存 Secret；只检查权限 0600、当前用户所有及 32 位十六进制格式，全部满足。未显示或写入报告。已于 W3 安全交付服务器；Secret 从未进入客户端。
- 用户本轮明确选择：先验当前连接 iPhone 与原 Apple 账号，其他项保留待验。原账号走先绑定微信路线；实体 iPad、新身份及真实冲突不扩展执行。

## W2 客户端与隔离验证

状态：本次定向验证通过；完整仓库 UI 路由基线既有漂移另列，不宣称所有仓库门禁通过。

- 配置选择调整：获批 AppID 为公开配置，放入 `Config/WeChatLinks.xcconfig`，由 Debug/Release 共同读取，并覆盖旧私密值。冻结队列明确排除 `Secrets*`，因此共用公开文件比单依赖本机 Secrets 更能保证构建一致性。无 AppSecret 进入客户端。
- 后端 `npm test`：52/52 通过，0 失败、0 跳过。微信换码子集 8/8，覆盖关闭、成功、非法 code、缺凭据、过期/重用、异常响应、脱敏与超时；无需修改换码生产代码。日志：`output/wechat-login-20261203/backend-tests.log`。
- 真实 HTTP 路由和临时 Mongo 集成脚本退出 0：双向绑定保持用户 ID/训练/球形、两个已有账号冲突保留、竞争唯一身份、一次性 code 拒绝重放、换码期间退出、隔离测试注销均通过。第三方应答为模拟；没有连接生产数据库。日志：`output/wechat-login-20261203/account-linking-r1.log`。临时库/密钥目录由脚本 finally 回收。
- 首轮原生测试输入为本地主分支 HEAD 加本任务五文件形成的测试分支 `codex/wechat-login-w2-20261203`，commit `1e55f014ba84c93e769f51f7ba431459a76af538`。未提交/覆盖 main 的其他任务改动、未推送。快照 `a2d13afe879e481eae8cfb099f04c9f3caf714ebea6b4cd7d089e7f4d5345345`，4846 文件。
- 手机 r1：67 项实际执行，66 通过、1 失败，0 跳过。微信入口、未安装提示恢复和 Apple 账号内微信绑定入口均通过，已打开附件核验。失败为拒绝游客合并后的账号恢复只调用一次而非两次；未降低断言或重跑冒充通过。
- 根因路径：全局登录/迁移通知由测试宿主同时接收，`AccountDataCoordinator` 在核对身份与待迁移状态前调用 `beginOperation()`，取消共享恢复。该顺序也使过期身份通知可能打断当前账号同步。修复为先判身份/状态再取消，增加确定性延迟恢复期间注入旧身份和无待办迁移事件的回归用例。
- Release 首次构建发现三个预览调用未随 DEBUG 夹具隔离（FL-323）；仅补编译条件，r2 签名构建及身份检查通过。同步修复后 r3 签名构建、身份验证及正式 AppID/URL Scheme/API/Universal Link 精确匹配均通过；全包扫描确认不包含 Secret。
- 最终候选分支 commit `c39088f6cef24af57950afd46431602029ef2930`（前版 r2 `3b914c2d`）；独立快照 r3 已封存。手机 r3 已实际执行 68/68 通过，0 失败、0 跳过（xcresult 已核）；iPad 同版本 16/16 通过，0 失败、0 跳过，含同步 14 项及 UI 2 项。两台 xcresult 均回传并核验，微信入口/未安装恢复/绑定截图已实际打开审查。

## W3 / W4

W3 已于 2026-12-03 16:53（北京时间）受控启用；W4 当前 iPhone 已覆盖安装并正常启动；等待本人微信绑定授权。

- W3 候选检查已通过：仅计划修改微信 AppID/Secret/开关三项；线上五文件哈希与预期一致，PM2 无微信覆盖值，其余环境项保持。备份/原子替换/失败回滚由 `configure-server.py` 处理；启用后也可用 `rollback-server.py` 先检查、再带 `--apply` 恢复（核对前后配置哈希，拒绝覆盖后续其他修改），16:53 已执行 `--apply`：仅三项变更，PM2 服务重启后健康通过；备份 `.env.wechat-backup-2026-12-03T08-53-15-097Z`，后续只读回滚检查 `ready=true`。
- W4 安装前保护：已按 Bundle 精确定位实体 iPhone 16 Pro 的正式 App，正常终止该 App 后导出 Library/Documents 到本任务私密目录（0700，文件 0600），逐文件 SHA256 留存。数据库只读 `quick_check=ok`，训练记录 74 条；个人资料/身份值不进入报告。没有卸载、清空、注销或操作其他 Bundle。
- 完整仓库 `verify-gate`：内容/配图/DTO schema/文案检查通过，最终 UI 基线门禁失败于 `FreePlayView.swift` 路由签名。该文件与任务开始的 `61736793` 逐字相同，本任务没有改动；登记为既有路由台账缺口，未替换签名掩盖。`verify-doc-size` 通过。

- 16:53:43 公网复核：`/health` 200；模拟无效 code 经真实微信换码返回 401「微信授权已失效，请重新授权」。只证明开关、路由和上游错误处理已工作，不等于本人微信授权已成功。

## 证据与资源

后端日志、公开配置核对及最终原生结果作为本任务必要证据保留，不登记为普通中间文件。手机 r1/r3 与 iPad r3 已回传校验并 complete；本任务临时设备均已按生命周期收口，失败状态及证据保留。已替代 r1/r2 的本地源码副本经逐文件比较、保存独有差异和完整 manifest 后回收，最终 r3 快照保留。签名 Release 工作目录继续 hold，等待当前 iPhone 授权验收，不删除其他任务目录。


## W4 待本人授权的验收表

| 项目 | 当前结论 | 证据/下一步 |
|---|---|---|
| 原 Apple 账号及数据基线 | 已核对 | 服务器 Apple 已绑定、微信未绑定；训练 74 条，数据指纹与本机受控备份已保存 |
| 安装正式候选并保持本机数据 | 通过 | CoreDevice 安装/启动成功；启动前数据库 18 表指纹与全部偏好均一致，74 条训练记录保留 |
| 原 Apple 账号绑定微信 | 服务端已确认（12-04 13:06） | 原账号只读核验 Apple/微信均已绑定；具体授权操作时间未记录 |
| 微信退出重登及冷启动 | 待绑定后执行 | 保持同一用户 ID，核资料/训练及同步选择 |
| Apple 回归与双渠道状态 | 待真实验证 | Apple 重登仍归原账号；不以隔离测试代替 |
| 取消/拒绝/超时/中断恢复 | 部分待验 | 未安装提示已模拟器覆盖；真实微信授权边界尚未执行 |
| 实体 iPad 授权回跳 | 待验 | 本轮仅连接实体 iPhone，iPad 模拟器不代表真实回跳 |
| 新微信→Apple/新身份返回/真实冲突 | 待专用身份 | 隔离 HTTP/Mongo 已通过；不占用或注销本人原账号做冲突实验 |
| 原数据与设置保持 | 安装前基线完成 | 绑定后复核数据库/云端指纹及同步偏好 |

所有真实授权结论以本轮实际操作和服务器结果为准；按钮可用、健康检查通过和无效 code 被拒绝均不等于真实微信登录成功。


### 当前断点（2026-12-03，北京时间）

- 16:53 生产启用成功；16:53:43 公网健康/无效码通过；原账号云端资料和数据在启用前后指纹相同。
- 正式 Release 候选已安装到当前 iPhone 16 Pro，CoreDevice 安装与启动返回 success；没有注入测试身份、内存库或导航夹具。
- 本机备份及安装后副本位于 `output/wechat-login-20261203/private/`；不要提交、打印或作为普通中间文件删除。安装后 18 表与偏好逐项一致，证据 `device-install-data-check.json`。
- 下一步由本人在原 Apple 账号内绑定微信。回复后运行 `verify-account.py --stage after`，核同一账号新增微信绑定、Apple 仍在、原数据指纹保持；再进行微信重登/冷启动与 Apple 回归。
- 真实授权尚未完成，不能把 W3 通过或安装成功写成微信登录验收通过。


## 17:22 真机反馈与返工（FL-325）

用户确认：绑定与独立微信登录均能打开微信并授权，返回 CuePhys 后超时。截图归本任务私密证据；用户再次明确名称使用 CuePhys。此前 W2 定向通过与 W3 启用事实保留，真实 OAuth 不通过。

根因由源码与 Apple 文档核实：SwiftUI 通过 onOpenURL 传入 HTTPS Universal Link，旧 URL 处理器只接受 wx scheme，HTTPS 没进入 SDK。修复后两个生命周期入口共用严格回调路由，HTTPS 适配为 SDK 要求的 NSUserActivity，原地址/一次性 code/state 原样保留；未改服务器、Secret、pending/state 核验或 120 秒超时。

r4 测试分支 `098f497dd8e2c303b0675d27a4e5778807e835f0` 已封存；Mac mini 作业 `wechat-login-callback-20261203-r4` 覆盖回调路由 4 项、APIClientProfileTests、AuthStateTests 和未安装恢复 UI，本机签名 Release 同步构建。测试通过后覆盖安装当前 iPhone，再由本人复验真实绑定/登录。此次纯 SDK 分发修复不重跑未变更的 iPad 布局；实体 iPad/新身份/真实冲突继续按用户决定待验。

只读服务端核验：原账号 Apple 仍已绑定、微信尚未绑定，原账号及数据指纹不变，见 `account-after-timeout.json`。


### r4 构建进展

签名 Release 构建及 `verify_release_identity.py` 已通过，正式 Bundle/AppID/API/Universal Link 精确匹配，完整包扫描不含 AppSecret。Mac mini 原生定向回归仍在运行；当前 iPhone 正式 App 已正常停止并开始本轮新备份，避免用前轮旧偏好作本轮安装基线。用户无需重置 Secret 或更换后台配置。


### r4 负面用例与 r5

r4 实际 57 项执行，56 通过、1 失败、0 跳过。HTTPS 回调、旧 scheme 和 UIKit activity 路径通过；拒绝未知协议用例触发系统异常：NSUserActivity.webpageURL 不允许 `other` scheme。已将 HTTPS 守卫前移至 activity 构造前，保留全部原断言；r4 未安装真机，原失败 xcresult/日志已回传，所属临时设备/构建按生命周期回收。

r5 commit `fdb5bbb27384afc2b589bfee86d313e178ab836e`；新快照与独立作业 `wechat-login-callback-20261203-r5` 重跑同一 57 项定向范围，签名 Release 同步重建。


### r5 验证与当前断点

- **原生回归**：57/57 通过，0 失败、0 跳过；四项 WeChatCallbackRoutingTests 全部通过，原 r4 非法 scheme 负面用例保持原断言并通过。xcresult：`output/wechat-login-20261203/callback-r5/evidence/tests.xcresult`。远端任务已 fetch/校验/complete，所属临时设备已按管理器收口。
- **签名候选**：r5 Release 构建与签名身份校验通过，AppID/Scheme/Universal Link/API 精确匹配，包内无 Secret；源码与冻结 commit 一致。结果：`release-identity-r5.json`、`release-config-r5.json`、`callback-r5-candidate.json`。
- **覆盖安装**：CoreDevice 返回 success，r4 未安装；当前 iPhone 已是 r5 修复候选。
- **数据复核**：补取 before-r5 全 Library 时连接中断，随后恢复。以此前已完整取得的 `iphone-before-r4` 为基线，安装前进程核对确认正式 App 自备份后未再运行。安装后全 Library 传输遇 OS 管理的 SplashBoard 快照拒读，未绕过权限；改为独立导出 Application Support 与 Preferences。完整业务核验：18 表内容指纹、全部偏好、自定义球形、头像均一致，训练记录 74 条。报告 `device-install-data-check-r5.json`；失败的两个全 Library 副本已标 INCOMPLETE，不能用于完整恢复。
- **启动/本人授权**：远程启动因实体 iPhone 锁屏被系统拒绝（Locked），未伪报启动成功。已请用户解锁并打开 CuePhys，保持原 Apple 账号后重试微信绑定；若在登录页先恢复 Apple 原账号。真实绑定、微信重登及冷启动尚待本轮复验，不能据 57 项自动化通过宣布真实 OAuth 已通。
- **继续方式**：用户回复绑定成功后，运行 `verify-account.py --stage after`，核同一账号新增微信身份、Apple 仍在、数据保持，再组织微信重登/冷启动与 Apple 回归。签名构建仍 hold 供当前真机复验；最终 r5 快照保留，r3/r4 旧源码副本已保留 manifest/独有差异后退役。


### 2026-12-03 18:45 解锁后续验（北京时间）

用户确认手机已解锁；r5 正式 App 远程启动成功。只读核验原账号 Apple 仍已绑定、微信尚未绑定，账号与原数据指纹保持。当前等待本人在 CuePhys 原 Apple 账号内完成微信绑定授权；锁屏阻塞已解除，真实 OAuth 仍待结果。证据：`private/device-launch-r5-unlocked.json`、`account-after.json`。

### 2026-12-03 接续会话：第二台 iPhone 安装阻塞已解除（北京时间）

- 接续原会话最后一条用户反馈：在吴荣荣的 iPhone 上安装时，Xcode 无法创建 workspace arena / 写入 DerivedData 的 info.plist。实测本机余量约 0.109 GiB，shell 临时文件、签名配置解码、新建目录均报 `No space left on device`；报错目录及 info.plist 的所有者、写权限正常。此次报错发生在 Mac 构建准备阶段，不是新的微信 OAuth 失败。
- r5 安装包仍在，二进制 SHA256 与 `callback-r5-candidate.json` 完全一致，签名有效；内嵌 provisioning profile 包含第二台手机。复核既有结果 `callback-r5-summary.json` 为 57/57、0 失败/跳过，本轮未重复执行测试、未改产品代码。
- 应急回收仅针对本任务已结束的签名构建：经生命周期 activity 检查无占用，先移除一个可再生 `.o` 和 SDK 预编译模块缓存，解除 ENOSPC 对状态写入的阻塞；随后将签名 App、主程序与扩展 dSYM 原地迁入 `output/local-test-runs/9466daba36474476840a0d311150af09/evidence/retained-r5/`，迁移前后 2687 个文件哈希逐项相同。完整源码快照、原失败/成功 xcresult、日志和用户私密备份均保留。
- 通过 `local_test_lifecycle.py complete` 回收剩余 work，记录实际释放 344,363,008 字节；evidence 随后重新 protect，供两台手机真实授权复验。缓存清单和安装包清单分别见该 run 的 `evidence/emergency-sdk-cache-cleanup.json` 与 `evidence/retained-r5/retention-manifest.json`。旧 work 内安装包路径不再有效，后续使用 retained-r5 路径。
- Xcode 报错目录的小文件写入、fsync、读回和移除均通过。余量曾恢复约 0.629 GiB，安装期间又降到约 0.2 GiB；这只解除本次安装阻塞，未满足本地新构建的 5 GiB 最低门槛，完整磁盘治理继续由存储清理任务处理。
- 安装前包含非开发 App 的精确 Bundle 查询返回 0 个匹配；第二台 iPhone 18 Pro 的安装及正常启动命令均返回 `success`。未卸载或改写原 iPhone 的数据，未替用户授权、注册、绑定或切换账号。私密回执：`private/second-phone-before.json`、`private/second-phone-install-r5.json`、`private/second-phone-launch-r5.json`。
- **下一步**：本人在第二台手机完成真实微信授权并反馈回跳结果；若已有 CuePhys 账号，先用原方式登录再绑定，避免误建独立账号。原 iPhone 的 Apple→微信绑定、双渠道重登、冷启动及其余 W4 项仍待验，不能把第二台安装/进程启动成功记为 OAuth 验收通过。


### 2026-12-04 13:06 状态回读（北京时间）

用户询问微信任务是否完成。通过既有只读脚本查询最初的原 Apple 账号，确认 `appleBound=true`、`wechatBound=true`，无需再把微信绑定列为未接通。证据：`output/auto-login-20261204/wechat-status-check.json`；保留初始“微信未绑定”的历史基线，不能把查询时间当成实际绑定时间。

FL-326 自动恢复已完成，80/80原生回归、签名Release和数据保持通过，用户明确确认“已经自动连接”。这证明当前会话自动恢复；本轮未确认其最近一次登录渠道。微信独立退出重登、Apple回归、取消重试及其他设备/身份矩阵没有新的真实验收记录，仍不得把W4整体验收标为完成。

### 2026-12-04 原 iPhone 正常登录验收收口（北京时间）

- 用户明确确认微信登录回到原账号、Apple本人授权成功，并确认当前微信在年龄确认后自动唤起及回跳，无需停留授权页。
- 正式Release、无身份夹具/假StoreKit、UI-only真实设备测试：`baseline-r4`、`apple-r1`、`wechat-login-r1`各1/1通过、0失败/跳过。覆盖原账号ID摘要、双绑定、云同步开启保持、主动退出后冷启动仍游客、双渠道重登、登录后冷启动、微信登录后前后台恢复。
- 原始非通过记录全部保留：初始游客等待失败一次，取消用例两次因未形成可取消授权会话而失败；另有清单准备和Runner连接两次零测试启动。未把这些改写为通过，也不把工具/场景前提问题直接判为产品取消缺陷。
- 数据：本轮前后SQLite quick_check正常，18表指纹完全相同、76条训练完整；自定义球形JSON内容相同，仅序列化不同；偏好仅`SKTransactionUpdatesLastChecked`变化。服务端原账号、双绑定、资料及训练/成绩/球形指纹一致。`output/wechat-acceptance-20261204/final-data-check.json`为脱敏报告，私人备份/截图在private目录。
- 最终正常启动CuePhys；本轮未改正式App运行时代码、未清除或恢复凭证、未创建账号/解绑/注销。验收包编译和真实用例证据保留在受管run `eaf29883a7ce4007bb77f333930edad3` 的evidence目录。
- **结论边界**：原iPhone正常登录与会话保持路径通过；真实取消/拒绝、App取消、超时、授权中断仍缺少可停留授权场景，实体iPad/未安装微信/新身份/反向首次绑定/真实冲突继续待验。尚不满足方案含取消重试的完整核心链路DoD，更不代表W4全矩阵或App上线完成。详见[本轮验收卡](IPHONE-ACCEPTANCE-20261204.md)。
