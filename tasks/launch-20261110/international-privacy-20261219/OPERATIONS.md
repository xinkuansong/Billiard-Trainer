# 本地交付与上线复验

2026-12-19 · [市场和法律依据](README.md)。本次只更改本地 App、后端和独立官网工作区，没有登录商店、修改现服、取用真实用户资料或提交外部工单。现网依据来自此前生产记录和本轮公开页面读回。

## 12 月 19 日晚 · 注销重试和数据恢复

- [修前实测](../../../output/international-privacy-20261219/delete-before.log)发现 Apple 撤销重试期仍保留年龄段和登录统计标志，统计查询已排除该账号。[现改为](../../../backend/src/services/accountDeletion.js)冻结账号时同时清除两字段，身份唯一性和授权撤销机制保留。没有改动生产数据。
- [测试源](../../../backend/test/support/deletionPrivacyIntegration.cjs)通过本机 HTTP、MongoDB 7.0.24 临时副本集、独立注销账本和临时头像目录执行。两个合成账号使用同一记录编号。模拟 Apple 撤销失败，检查 202、资料清除和旧会话失效。将测试租约置为到期后重试，确认主库移除、账本完成。重新写入旧账号、训练、测验、模板、变更及头像后连续两次执行补删，未对旧快照再发撤销，另一账号仍可登录访问、记录和头像均在。[修后通过](../../../output/international-privacy-20261219/delete-final.log)。实际 Apple 调用、完整定时器等待、解密真实归档及线上重启仍未验。
- [旧 404](../../../output/international-privacy-20261219/404-before.log)把合成路径写回 HTML。现在未知路由返回固定 JSON 和 no-store。直接在本机测试 GET、POST，未改变既有业务专码。[后端常规测试 58/58](../../../output/international-privacy-20261219/backend-deletion-final.log)，包含[注销字段检查](../../../backend/test/accountDeletion.test.js)，新增账号字段若未清除或列为重试所需则失败。上述独立数据库集成测试另计。代理自行生成的响应和错误日志须另测。
- 复验入口在根目录执行 `node --test backend/test/support/deletionPrivacyIntegration.cjs`，复用已有隔离运行时 output/custom-formation-sync-20261019/runtime 和本地 arm64 mongod。缺依赖直接失败，禁止连接真实数据库。常规测试在 backend 下运行 `npm test`。
- [数据流核对](DATA-FLOWS.md)与[两地申请底稿](RW-ZM.md)仅供内部复核。[Apple 账号删除指引](https://developer.apple.com/help/app-review/guideline-reference/5-1-1-account-deletion)的账户关联数据、撤销、等待时间和完成告知仍需核对实际正式流程。

## 12 月 19 日全球首发复核增量

- 保留原流程，最新地区建议见[当前结论](CURRENT.md)。下方初版测试为历史基线。商店、生产与网站未在本次增量中变更。
- 私有 HTTP 缓存。[修前](../../../output/international-privacy-20261219/privacy-cache-before.txt)实测未授权资料响应缺少缓存约束，头像响应允许一年私有缓存。不同账号同一版本可使用相同 URL，未据此推断已发生泄露。现由[私有路由中间件](../../../backend/src/app.js)覆盖认证、用户和训练接口，[头像路由](../../../backend/src/routes/user.js)不再覆盖该头。[客户端](../../../CuePhys/Data/Services/APIClient.swift)首次与重试均跳过旧缓存，仍保留账号隔离的头像文件。新规则不清除设备历史缓存。
- [后端测试](../../../backend/test/requestPrivacy.test.js)采用现有 Node 测试入口、临时头像目录、合成身份、模拟数据库和本机 HTTP。[56 项通过](../../../output/international-privacy-20261219/privacy-cache-after.txt)，含相同头像版本的两个账号。真实 APIClient 编入[本机测试程序](../../../output/international-privacy-20261219/CheckCache.swift)，用隔离凭据和 URLProtocol 检查头像、资料、登录、刷新与公开内容，[5 项通过](../../../output/international-privacy-20261219/cache-results.txt)。[App 测试源](../../../CuePhysTests/APIClientProfileTests.swift)新增读取与刷新重试断言，已语法检查，未运行完整 XCTest。
- 删除账号与购买恢复提示。沿用现有设置确认框、会员错误和「关于与反馈」。仍按原账号校验。以真实读取器检查六处文案，[调试 18 条](../../../output/international-privacy-20261219/notices-debug.txt)、[非调试 6 条](../../../output/international-privacy-20261219/notices-release.txt)通过。改后未验证画面布局或真实交易。
- P-02 访问日志。本机 Nginx 1.31.11，独立进程仅监听回环。运行 [test_access_log.py](../../../backend/ops/nginx/test_access_log.py) 并指定 nginx 可执行路径，[语法与 9 类请求通过](../../../output/international-privacy-20261219/nginx-check.txt)。只记录时间、限定方法、固定类别、状态与耗时。未知路径和方法只产生固定标记。样例使用本机 204 处理器，测试不代表实际反代或错误日志通过。
- 现服接入前，在隔离环境将 [http 片段](../../../backend/ops/nginx/api-privacy-http.conf)置于 http 块，将 [server 片段](../../../backend/ops/nginx/api-privacy-server.conf)用于 API 虚拟主机。先核生产版本、日志路径与权限、全部 location 覆盖项、旧版和并行日志、留存与安全审计要求，不能只追加第二份日志。若实际 API 带额外前缀，先适配固定分类。保全旧配置和轮转证据，核语法、回环、错误响应、脱敏、轮转和重新打开文件。按授权窗口切换，失败还原原配置。此方案不改 error_log、监控代理和数据库日志。
- P-07 以 [12 月 18 日备份修复](../备份恢复修复-20261218.md)为准，已有业务包和注销回执恢复证据，长期重连、解密还原及补删仍待检验。

## 已验证的内容

| 范围 | 证据 | 验证边界 |
|---|---|---|
| App 提示 | [简中](../../../CuePhys/Core/Localization/CueLanguage.swift)、[繁中及英文](../../../CuePhys/Core/Localization/CueLanguagePilot.json)、[登录断言](../../../CuePhysUITests/P2_DataLayerUITests.swift)。[主机读取测试](CheckNotices.swift)编译真实读取器，调试 12 条、非调试 4 条通过。见[调试输出](../../../output/international-privacy-20261219/debug.txt)与[非调试输出](../../../output/international-privacy-20261219/release.txt) | 登录按钮上方、同步选择、合并游客、设置开关说明。未改认证、年龄门槛、同步默认值、存储路由或语言开放范围。UI 测试源语法通过，未构建整包或安装。当前非调试仅简中 |
| 后端 P-01、P-04 | [监听入口](../../../backend/server.js)、[错误处理](../../../backend/src/app.js)、[本地回归](../../../backend/test/requestPrivacy.test.js)。[改前](../../../output/international-privacy-20261219/backend-before.txt)缺少监听辅助函数，畸形 JSON 返回解析器信息。改后在 backend 下执行 npm test，[54 项通过，0 跳过](../../../output/international-privacy-20261219/backend-final.txt) | 新入口除显式 development 外只绑定 127.0.0.1。未连接线上数据库。验证实际 loopback 地址及健康响应、畸形及超长正文、模拟数据库失败、错误日志仅事件名和状态、年龄专码。通用错误响应按状态给固定提示，不透出内部原因。已有路由直接返回的专码和授权逻辑未改。未启动真实 PM2 或改防火墙 |
| 三语法律页 | [隐私政策](/Users/song/projects/23.website/company-site/review/privacy-1219.depzMv/privacy.html) · [用户协议](/Users/song/projects/23.website/company-site/review/privacy-1219.depzMv/terms.html) · [源文案](/Users/song/projects/23.website/company-site/content/legal-preview.json)。同一预览地址通过页内语言链接阅读。官网基线 8dd6647，隔离构建预览 9 页 690 处引用、正式 9 页 626 处引用，无错误，npm test 通过。正式构建目录与基线递归比较无差异 | 仅预览编入草稿，无生效日期。公开链接本次 en-US、zh-TW、zh-CN 仍同一份简中政策。预览构建不用于部署。未将官网后台模板当作 App 实际链接 |
| 页面复验 | 320、390、768、1440 px，两页三语共 24 次跳转。[首次记录](/Users/song/projects/23.website/company-site/review/privacy-1219.depzMv/evidence-before/metrics.json)中长距离平滑滚动导致 350 ms 时仍未到目标。预览法律页改为即时定位，[复验](/Users/song/projects/23.website/company-site/review/privacy-1219.depzMv/evidence/metrics.json)全部定位误差小于 2 px，无横向溢出和重复 ID。抽看 [英文手机](/Users/song/projects/23.website/company-site/review/privacy-1219.depzMv/evidence/privacy-390-en.png)、[繁中手机](/Users/song/projects/23.website/company-site/review/privacy-1219.depzMv/evidence/terms-390-zh-Hant.png)、[简中桌面](/Users/song/projects/23.website/company-site/review/privacy-1219.depzMv/evidence/privacy-1440-zh-CN.png) | 本地 Edge 网页，未代表原生 App、读屏、海外线路或专业翻译审定 |
| 地区表 | [175 行](markets.tsv)，检查地区和名称唯一。运行 review.py --release 对未确认表返回 1。无外部写入 | 脚本检查记录完整性，无权改变商店地区或阻拦实际发布 |

## 生产整改顺序

| 顺序 | 责任与验收 | 失败处理 |
|---|---|---|
| 1. 运维取证 | 按[生产核查](../生产端隐私核查-20261211.md)逐项刷新 P-01 至 P-08。核当前反代目标、容器网络、监听地址、入口白名单、旧 worker 日志、备份接收与恢复证据。P-06 按[后续会话部署](../../login-flow-20261211/storekit-deploy/RESULTS.md)复核。真实日志不复制进仓库 | 有进程仍持有已删除日志时，先在受限位置保全、记录权限和完整性，再做重载。确认异机 full/proof 回执、摘要、恢复时补删可用。未核实前保留现服与证据 |
| 2. 入口及应用 | 现有 Nginx 若仍同机反代 127.0.0.1，且没有依赖直连的服务，才按批准窗口部署两份后端改动。先限制非本机 3000 入站。精确比对现服版本并保留旧文件、配置和会话兼容性。运行生产预检、受控重载，检查回环健康、外部仅 HTTPS、认证刷新、同步与退出 | 容器、远端代理或 IPv6 依赖先重新设计监听。异常时保持公网限制，恢复该批代码和反代配置，不回滚用户库或撤销历史 |
| 3. 日志与备份 | 运维核网关、PM2、MongoDB、云监控和快照。API 运维日志优先仅时间、方法、固定路由类别、状态和耗时。依法必须留存的安全字段分开授权保护。移除原始查询、标识路径、正文和授权头，按具体法定要求与必要性批准各类期限、轮转、告警、异常保留。验证轮转后新文件持续接收和到期处置 | 日志留存方案、备份期限和异常保留未验，政策不得承诺全部数据固定天数删除。对历史外泄疑点由安全负责人评估范围及通知义务 |
| 4. 政策与供应商 | 核订单、处理协议及分包商清单，按市场完成影响评估、法律复核、译文签核、更新提示和生效日期。审定后将简中变更合并进正式正文，繁中及英文进入受审核正式构建，保留站点验证文件、AASA 和既有网址 | 发布前留存旧版本，验证三个语言入口和条款回链。生产构建当前不包含三语草稿，不得直接上传预览包。只在另获授权后切换官网 |
| 5. 发布负责人 | 核最终签名包、SDK、网络记录、页面和隐私标签。依 [Apple 说明](https://developer.apple.com/app-store/app-privacy-details/)按是否超出实时请求所需时间留存、具体用途、是否关联账号及第三方处理情况核 IP、设备及诊断字段。不预设诊断类别，不将旧九项草稿当定稿。App 与会员地区逐个对齐 | 1.0 稳定且用户明确恢复商店操作后，再比对后台，不自动发布隐私标签、不提审 |

## 真实设备与权利请求

- 以授权的隔离身份和虚构记录测试，按首发市场分别记录实际物理网络、App 语言、Apple 账号地区、系统、候选版本和时间。Wi-Fi 与当地蜂窝网络分别记录成功率、失败原因、首入和同步时间。仅切换语言或商店地区不能代替该测试。
- 首启、未满 14 岁、跳过年龄和普通游客分别查 SDK 与在线请求。登录前可见处理地区及可阅读的政策。仅登录时不上传训练记录。资料带入与年龄统计单测，保存头像后旧版本删除。拒绝合并后账号仍同步且游客记录保持本机。另一台设备恢复并核条数、内容与归属。验证离线恢复、重试去重、关闭后的在途请求与重新打开、退出切号、跨区登录和沙盒购买恢复。
- 专设境内创建账号在境外取回、境外创建账号混入境内训练、境外新号纯境外记录三组。分别核每个接收方、字段来源、法律依据与授权，不采集额外精确位置来判断地区。
- 用合成账号走一次查阅、复制、纠错、拒绝统计、撤回、限制及删除申请。支持入口 contact@youbilliards.com。记录辖区、请求类型、受理时间、适用期限及责任人。通过已有账号最少验证身份，不索取密码、验证码或全量支付凭据。核主库、头像、会话、受托方、备份恢复补删和法定保留例外。以安全渠道答复并说明未能处理部分、理由和救济途径，留存最少完成凭证。遇疑似泄露先限制访问、保全证据并启动当地通知时限评估。

## 给腾讯云的核对稿（未发送）

我们使用上海地域轻量应用服务器运行自建 iOS 应用 API 和数据库，拟服务中国大陆以外的用户。请提供本订单有效的数据处理协议、适用于轻量服务器的附加条款、可用的跨境合同文件及签订方式。请区分客户业务数据、云平台衍生数据、安全监控与支持日志，分别确认处理主体、地点、境外远程访问、再委托方、备份和快照地点、保留与删除、事件通知时限、数据主体权利协助和可提供的审计材料。请说明哪些选项需要我们额外配置。

## 本地复查

从项目根目录运行以下命令。主机编译前依磁盘技能做容量预检。官网预览本次位于独立审查目录，重新构建后需重新采集对应视口。

```sh
D=tasks/launch-20261110/international-privacy-20261219
O=output/international-privacy-20261219
mkdir -p "$O"
xcrun swiftc CuePhys/Core/Localization/CueLanguage.swift "$D/CheckNotices.swift" -o "$O/check-release" && "$O/check-release"
xcrun swiftc -D DEBUG CuePhys/Core/Localization/CueLanguage.swift "$D/CheckNotices.swift" -o "$O/check-debug" && "$O/check-debug"
(cd backend && npm test)
python3 "$D/review.py" /Users/song/projects/23.website/company-site/review/privacy-1219.depzMv
python3 "$D/review.py" --release
```
