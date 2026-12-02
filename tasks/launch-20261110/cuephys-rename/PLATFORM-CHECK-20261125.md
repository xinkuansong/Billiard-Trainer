# 外部平台接续核对

## 2026-12-03 用户截图核对（最新状态）

本轮依据用户提供的四张截图读取可见状态，未通过浏览器实时读取后台。日期为核对日，不推定为审批日。

| 核对项 | 已确认结果 | 下一步与证据边界 |
|---|---|---|
| Apple 商务 | 公司主体可见，旧个人主体已弃用；免费 App 协议有效，付费 App 协议为“新”；页面要求签署前更新法律实体信息；数字服务法、中国法律均为有效 | 查看“编辑法律实体”的字段及提示，确认具体待补信息；不推定为等待同步即可解决。税务、银行、永久会员商品未在截图中展示 |
| 微信应用 | CuePhys“已通过”；AppID `wx661c44520e8c8063` | 审核已通过；开发配置中的 Bundle ID 与 iPhone/iPad Universal Links 尚待本轮截图核对 |
| 微信能力 | 微信登录、发送给朋友、分享到朋友圈、一次性订阅消息、App 跳转小程序、App 跳转微信客服均为“已获得”；微信支付、微信卡券为“未获得” | 已获得登录权限；权限状态不等于客户端及服务端接入完成。首发永久会员沿用 Apple IAP 方案 |
| 微信凭据与验证 | 页面显示 AppSecret“生成”入口，未展示 Secret | 不据此断言服务端已配置；正式 AppID 的 Debug/Release 解析值、URL Scheme、服务端受控凭据与真机授权回跳仍需闭环 |
| App 备案 | 本轮未提供新截图 | 不改变既有备案状态，不据网站备案或平台应用通过推定 App 备案已完成 |

下一步：获取 Apple“编辑法律实体”字段/提示、微信“开发配置”中的 iOS 配置。仅记录所需字段和状态，Secret 进入服务端受控环境。当前浏览器 URL 访问受限，本轮未接受协议、生成 Secret、修改后台或提交审核。

截图来源（用户提供，原图未复制进仓库）：`codex-clipboard-7caf18b6-bc22-43c1-89a6-f9c7e24ef063.png`、`codex-clipboard-aea1ff91-0718-44f8-a8f4-263421a64cdf.png`、`codex-clipboard-a58d945e-9ed4-4bce-9349-45d890e559ff.png`、`codex-clipboard-2c5fb61e-f032-4b9c-be3f-ef7a7b5bd863.png`。

## 以下为 2026-11-25 历史核对

2026-11-25 19:22（北京时间）。用户授权继续核对付费协议／商品、微信审核与配置、App备案当前状态。

## 已完成的本轮检查

- 当前提交含本月概览修复 `2194d76c`；主App `com.youbilliards.cuephys`、扩展 `com.youbilliards.cuephys.liveactivity`、Team `KWH2GRNSKG` 的工程声明一致。
- Release 私密配置存在，API值与 `https://api.cuephys.com` 一致；仅核对布尔结果，未打印密钥。私密配置中没有真实微信AppID；Debug仍为占位值。
- 首发代码仍只请求并购买 `com.youbilliards.cuephys.premium.lifetime`，类型限定非消耗型；这不能证明正式后台已创建商品。
- 实时HTTPS检查：API健康、两份法律页、官网AASA、Apple CDN AASA均HTTP 200。两份AASA均为 `KWH2GRNSKG.com.youbilliards.cuephys` 和 `/cuephys/wechat/*`，与 `Config/WeChatLinks.xcconfig` 一致。证据：`output/platform-check-20261125/public-endpoints.json`。
- 已纠正主方案和商品核对表的当前状态入口：Apple生产凭据／同账号重登及冷启动已在当日真机验收；不再据旧文重复创建密钥。Store Server Notifications 不新增为本次首发必做项，沿用整改 I22 的范围决定。

## 当前明确阻塞

CUA首次调用因闲置重置，重新初始化后返回 `Browsers: Error: Local browser access is unavailable for this chat`，浏览器列表为空。只读取到了应用清单，没有读取任何控制台正文。未通过其他通道绕过访问限制，已请用户恢复本会话浏览器访问。

因此以下均为**待实时核实**，不是本轮确认的最新平台状态：

| 平台 | 恢复后读取内容 | 达标依据 |
|---|---|---|
| ASC商务 | 法律实体待办、付费协议是否出现接受入口、协议／税务／银行状态 | 当前页面正文；不把历史“新”状态推定为今天仍未变 |
| ASC内购 | App 6761309682下永久商品ID、类型、状态、价格、销售范围及缺失字段 | 实际商品详情；不以本地StoreKit代替 |
| 微信开放平台 | 企业认证结果、CuePhys移动应用是否已提交／获批、AppID和登录权限、Universal Link | 当前应用详情和审核回执；Secret不展示或写入Git |
| 腾讯云备案 | CuePhys App订单是否已提交、受理／退回／补件情况、App备案号 | 当前订单／回执；网站备案号不代替App备案号 |

恢复后先完成上述只读核对，再安排具备条件的真实OAuth和沙盒支付。首次新身份／绑定／注销用专用测试账号；不注销用户当前账号。本轮没有接受协议、创建商品、购买、上传build、提交备案或提审，也没有继续操作真机。

## 新会话接续诊断（2026-11-25，北京时间）

- 已读取原会话最近进展与当前验收记录，接续目标仍是上表四个平台的只读核对，不重复已经完成的球桌资源修复和真机验证。
- 当前会话显式打开 Edge、读取 CUA 状态均在 30 秒后超时；执行 `js_reset` 后再次显式打开 Edge 仍超时。三次均未取得控制台正文。
- 桌面客户端日志中，当前会话的 IAB 初始化多次报 `IAB browser belongs to another task.`；也有个别 getInfo 成功记录。因此确认存在会话归属错误，但尚不能证明它是 Edge 超时的唯一根因。早前 Chrome 扩展探测的 EPERM 不据此归因为本轮 Edge 故障。
- 脱敏日志摘要：`output/platform-check-20261125/browser-handoff-diagnostic.txt`。未改浏览器配置、跨会话归属、权限或客户端内部状态；未终止其他任务。
- 下一步：由用户尝试关闭客户端浏览器面板并重新进入本聊天；若仍失败，保存其他工作后重启桌面客户端，再从 ASC 商务页恢复核对。这是连接恢复尝试，尚未验证有效。Apple、微信和腾讯云后台状态继续标为待实时核实。
