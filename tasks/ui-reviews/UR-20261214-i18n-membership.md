# UI 审查报告 — 购买与已开通权益

2026-12-14 · [第十三轮](../i18n-20261213/current/WAVE13.md) · [判定规则](../i18n-20261213/UI-ACCEPTANCE.md) · [原始截图对照](../../output/i18n-20261213/wave13/comparison.html)

iPhone SE 第三代，375 pt，iOS 17.0。iPhone 17 Pro，402 pt，iOS 26.2。两台均竖屏，系统简中，购买和已开通页按产品原有规则显示深色。每种语言独立启动，默认字号测三语，最大辅助字号测英语。截图取自 App 内实际 SwiftUI 页面。商品、登录、同步使用本地 StoreKit 和模拟身份。价格一致性只针对同一测试店面。

## U-01 固定底栏拆开货币符号和数字

[SE 3 修改前](../../output/i18n-20261213/wave13/review-a/language-membership-large-en.png)和[修改后](../../output/i18n-20261213/wave13/review-c/language-membership-large-en.png)。首屏顶部的恢复入口保留两行。辅助字号下底栏去掉装饰皇冠，操作和原价分行，按钮高度从 249.5 降至 130 pt。商品区可用高度从 272.5 增至 392 pt。没有缩小或截断正文。默认字号继续保留原有品牌按钮和一次性说明。

[滚到商品卡](../../output/i18n-20261213/wave13/review-c/language-membership-price-large-en.png)时卡片位于 177–510 pt，按钮从 525 pt 开始。读屏树仍含一次性购买条件。卡片上方被截的字属于滚动中的上一段标题。[继续滚到法律链接](../../output/i18n-20261213/wave13/review-c/language-membership-legal-large-en.png)，两入口上下排列，分别验可操作性。未打开外部网站。

[17 Pro 同版实拍](../../output/i18n-20261213/wave13/review-d/language-membership-price-large-en.png)商品卡下缘为 679.4 pt，按钮从 698 pt 开始，高 130 pt。英语下金额和货币符号在同一行。

## U-02 关闭图标和系统导航

旧版默认字号关闭按钮在控件树中只有 14 × 14 pt，最大辅助字号为 43 × 43 pt。调整按钮标签内部命中形状后，[小屏控件边界](../../output/i18n-20261213/wave13/review-c/geometry.json)中均为 44 × 44 pt。边界、可点击性和真机 VoiceOver 实听分列。

[SE 3 英语已开通页](../../output/i18n-20261213/wave13/review-c/language-membership-active-en.png)左上是系统简中“返回”。[17 Pro 英语已开通页](../../output/i18n-20261213/wave13/review-b/language-membership-active-en.png)显示原生返回箭头。保留系统差异，不把系统按钮当成重复页名或翻译缺失。

## U-03 登录后同步选择

[17 Pro 早期承接](../../output/i18n-20261213/wave13/review-b/language-membership-login-return-en.png)有原商品和价格。SE 3 首次测试只回到已登录菜单。[失败时的控件树](../../output/i18n-20261213/wave13/review-c/all/6A315E46-F432-4AF3-9E10-FB51F02FD0D6.txt)显示个人信息和会员入口，没有同步选择。不能把已完成登录记作已回到会员页。

[SE 3 修复后同步选择](../../output/i18n-20261213/wave13/review-e/language-membership-login-consent-en.png)可操作，选择仅本机保存后[返回原方案](../../output/i18n-20261213/wave13/review-e/language-membership-login-return-en.png)，仍选中永久会员，原价不变。

[17 Pro 同版同步选择](../../output/i18n-20261213/wave13/review-f/language-membership-login-consent-en.png)和[返回商品](../../output/i18n-20261213/wave13/review-f/language-membership-login-return-en.png)复验通过。弹窗正文和两个选项完整。原商品在卡片和底部按钮上均显示 ¥198.00。顶部模拟账号昵称保留原文。两台模拟器均复验了购买前登录、恢复前登录和个人页登录。

## 证据范围

[三语无记录](../../output/i18n-20261213/wave13/review-c/index.html#membership-empty)和[已开通恢复成功](../../output/i18n-20261213/wave13/review-c/index.html#membership-restored)分别查看。截图只覆盖滚动到的权益，13 项完整性由目录测试单列。最大辅助字号下登录页的游客入口在首屏底边，仅证明打开了登录页。iPad、横屏、设备实际读屏、真实账号、外区商店和系统支付弹窗另验。
