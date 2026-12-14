## UI 审查报告 — 登录和账号安全（浅色、深色）

2026-12-14 · [DR-500 与跨地区验收](../i18n-20261213/current/E1-LOGIN.md) · [三语页面验收规范](../i18n-20261213/UI-ACCEPTANCE.md)

### 比对范围

iPhone 17 Pro 模拟器，iOS 26.2，竖屏 402 pt。改前 [b4c48a02](../../output/login-regions-20261214/before/evidence/test-summary.json) 采集基线 3/3。改后 [fee7894c](../../output/login-regions-20261214/after/evidence/test-summary.json) 通过 31/31，零跳过。选图均为原始全屏附件，可按[改前清单](../../output/login-regions-20261214/screenshots/before.json)与[改后清单](../../output/login-regions-20261214/screenshots/after.json)定位用例和文件摘要。

内部 Debug 通过启动参数指定界面语言，默认模拟器没有微信。标为已安装的画面只模拟按钮可用，点按后仍要通过 SDK 检查。绑定列表和登录结果使用测试身份。未切换真实国家、商店或海外网络。

| 场景 | 原图 | 观察和操作 |
|---|---|---|
| 简中未安装 | [改前](../../output/login-regions-20261214/screenshots/before-login.png) · [改后浅色](../../output/login-regions-20261214/screenshots/hans.png) · [改后深色](../../output/login-regions-20261214/screenshots/hans-dark.png) | 原来的微信按钮消失，游客紧接 Apple，实点可回到我的。封面、标题、协议保持原有顺序。 |
| 简中模拟已安装 | [浅色](../../output/login-regions-20261214/screenshots/hans-wechat.png) · [深色](../../output/login-regions-20261214/screenshots/hans-dark-wechat.png) · [年龄选择](../../output/login-regions-20261214/screenshots/age.png) · [授权前复查](../../output/login-regions-20261214/screenshots/authorization-check.png) | 两按钮等宽，高约 52 pt，间距 12 pt。微信可进入年龄选择。模拟按钮可见但客户端缺失时提示未安装，允许游客退出。 |
| 英文、繁中 | [英文无微信](../../output/login-regions-20261214/screenshots/en.png) · [英文有微信](../../output/login-regions-20261214/screenshots/en-wechat.png) · [繁中无微信](../../output/login-regions-20261214/screenshots/hant.png) · [繁中有微信](../../output/login-regions-20261214/screenshots/hant-wechat.png) | 标题和说明可折行，按钮文字完整。语言与按钮有无交叉检查，游客可退出。英文无微信时[控件树](../../output/login-regions-20261214/after-images/2D74CD8E-E317-4F32-B695-C698DF9917E2.txt)中 Apple 高 51.7 pt，游客及两个法律链接均高 44 pt。 |
| 简中辅助大字 | [首屏](../../output/login-regions-20261214/screenshots/large-top.png) · [协议区](../../output/login-regions-20261214/screenshots/large-footer.png) | 主按钮、游客、法律链接随字号增高。最下方说明在首屏可不完整，页面可纵向滚动。两链接及说明可命中，返回后实点游客。未打开外部网页。 |
| 仅微信 | [改前](../../output/login-regions-20261214/screenshots/before-security.png) · [改后](../../output/login-regions-20261214/screenshots/security-wechat-only.png) · [繁中大字](../../output/login-regions-20261214/screenshots/security-hant-large.png) · [英文大字](../../output/login-regions-20261214/screenshots/security-en-large.png) | 新提示使用 btLoginSecondary、btTextSecondary，随辅助字号自然换行。Apple 可绑定，微信保留已绑定。两种外语大字均核对按钮可达及启用状态。 |
| 仅 Apple、双绑定 | [未安装](../../output/login-regions-20261214/screenshots/security-no-wechat.png) · [可绑定](../../output/login-regions-20261214/screenshots/security-can-link.png) · [双绑定浅色](../../output/login-regions-20261214/screenshots/security-both.png) · [双绑定深色](../../output/login-regions-20261214/screenshots/security-both-dark.png) | 不显示补绑提示。微信缺失时未绑定行禁用并解释原因。双绑定两行均只读，与个人信息一致。 |
| 登录前后 | [首启](../../output/login-regions-20261214/screenshots/first-entry.png) · [同步选择](../../output/login-regions-20261214/screenshots/sync.png) · [合并选择](../../output/login-regions-20261214/screenshots/merge.png) · [返回会员页](../../output/login-regions-20261214/screenshots/membership.png) | 保留同步和合并两次独立选择。会员路径登录后回原页，未自动发起购买。此组未注入商店商品。 |

### iPhone SE 第三代复验

iOS 17.0，竖屏 375 pt，改后同一份源码 fee7894c。[5/5 通过](../../output/login-regions-20261214/compact/evidence/test-summary.json)，零跳过。参见[原图清单](../../output/login-regions-20261214/screenshots/compact.json)和[用例明细](../../output/login-regions-20261214/compact/evidence/test-details.json)。

- [英文无微信](../../output/login-regions-20261214/screenshots/se-en.png)、[英文有微信](../../output/login-regions-20261214/screenshots/se-en-wechat.png)、[繁中无微信](../../output/login-regions-20261214/screenshots/se-hant.png)、[繁中有微信](../../output/login-regions-20261214/screenshots/se-hant-wechat.png)的常规字号入口可读。英文有微信时首屏末尾只见链接，滚动后[协议说明完整](../../output/login-regions-20261214/screenshots/se-en-wechat-footer.png)。
- 辅助大字下，简中[我的登录页首屏](../../output/login-regions-20261214/screenshots/se-large-top.png)到[底部](../../output/login-regions-20261214/screenshots/se-large-footer.png)可滚动，[首次入口](../../output/login-regions-20261214/screenshots/se-first-entry.png)也可跳过。[繁中补绑说明](../../output/login-regions-20261214/screenshots/se-security-hant.png)可整段读完，[英文长提示](../../output/login-regions-20261214/screenshots/se-security-en.png)需滚至[绑定行](../../output/login-regions-20261214/screenshots/se-security-en-scrolled.png)。iOS 17 返回按钮沿用模拟器的简中系统文字，本次仅指定 App 语言。
- 本地 StoreKit [商品选择页](../../output/login-regions-20261214/screenshots/se-pro.png)进入登录后选择游客返回，永久会员仍为选中状态。未发起真实购买或商店恢复。

### U-01 账号安全的既有行文字与新增提示的字号响应不同

- **类别与等级**　无障碍，P2。位置为我的 → 账号安全 → 绑定行。
- **现状**　在英文和繁中辅助大字图中，补绑说明随系统字号放大，行标题和状态仍沿用固定的 btBody、btCaption。禁用行文字偏浅，未量测对比度。
- **预期与后续**　按三语页面验收规范，SwiftUI 开发在账号设置整体适配时复核 `SettingsView.settingsRow` 的动态字阶、长状态换行和禁用态可辨性，再由 QA 验证读屏顺序及边缘点击。此次保留原共用行样式。

### 审查总结

本轮入口显示与绑定状态的改动在上述已测场景符合预期。记录 1 项既有字号问题。iPad、横屏、真机 VoiceOver、从系统设置切换后的连续性和真实授权仍待验。完整三语交付另按 E0–E3 核对错误、同步和外部协议内容。
