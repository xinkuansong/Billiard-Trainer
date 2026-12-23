# UI 审查报告 — 首次引导、个人信息与同步（Light / Dark）

2026-12-14 · [第十二轮](../i18n-20261213/current/WAVE12.md) · [多语言 UI 验收](../i18n-20261213/UI-ACCEPTANCE.md) · [静态图解适用性](../../output/i18n-20261213/wave12/profile/intro-tp.log)

在简中系统用 App 内语言分别进入简中、繁中、英语页面。竖屏、默认字号、模拟器、隔离数据。以下原图均由 XCTest 在目标页面截取。操作记录、原图和控件树分开检查。测试昵称「服务端球友」「同步测试球友」保持原文。系统键盘、状态栏和 iOS 17 原生返回文字跟随系统。系统语言切换与 App 内手选分开验收。

## U-01 英文菜单仍有中文，旧球种无选中项

- P1，产品与文案。[A 同步选择](../../output/i18n-20261213/wave12/review-a/index.html#sync)背后月概览、收藏和反馈等仍显示简中。[A 个人信息](../../output/i18n-20261213/wave12/review-a/index.html#profile)中旧 nineBall 没有对应选项，四项都未选。
- SwiftUI 和数据角色在 ProfileView、PersonalInfoView 处理。保持持久化原值。[B 旧九球](../../output/i18n-20261213/wave12/review-b/index.html#legacy-sport)另列当前显示名。英文选项换成两排，未把旧用户改成追分。对球种的表达按[术语查证](../i18n-20261213/current/P2-WAVE12.md)保留地区复核。

## U-02 跳过与退出登录命中区太小

- P1，HIG。[A 首步](../../output/i18n-20261213/wave12/review-a/language-first-sport-en-tree.txt)的英文 Skip 只有 28 × 17 pt。[B 介绍](../../output/i18n-20261213/wave12/review-b/language-tour-0-en-tree.txt)的 Skip tour 高 17 pt。原退出登录也只有一行文字高度。
- SwiftUI 在 IntroHeader 和 ProfileView 把最小尺寸放进实际标签。按 [FL-357](../FAILURE-LOG.md)用控件树查宽高，分别在介绍按钮上边及资料按钮下边操作。退出登录只验边界，未执行账号退出。

## U-03 首屏几乎看不到图注

- P1，布局。[B 介绍第六页](../../output/i18n-20261213/wave12/review-b/index.html#tour-5)与[滚动后](../../output/i18n-20261213/wave12/review-b/index.html#caption-5)分别可见英文首屏露字尖和滚到底后可读。SE 第 1、2、6 页繁英首屏图注均只露 4.3 pt。第六页英文的第一张卡绘制上沿与正文框估计相交 1.8 pt，以画布外伸 32 个参考单位折算。框相交不能证明实际字形已被盖住。
- SwiftUI 在 OnboardingView 预留两行图注和卡片外伸的空间。IntroArtwork 继续使用同一套图、位置关系和裁切。[FL-358](../FAILURE-LOG.md)同时检查滚动前后，另核对页码、标题、上一步、继续与末页下一步。

## U-04 头像和装饰球保留了固定中文

- P2，无障碍。英文父按钮已切换，[B 头像选择子元素](../../output/i18n-20261213/wave12/review-b/language-profile-en-tree.txt)仍出现两次简中头像说明。[A 账号装饰球](../../output/i18n-20261213/wave12/review-a/language-sync-en-tree.txt)的名称、权益值为固定简中。实际读屏会否逐项朗读待真机确认。
- SwiftUI 在 ProfileAvatarView 和 BTProfileGameBall 按 [FL-359](../FAILURE-LOG.md)调整，保留状态与性别信息，子元素复验分列。

## 七项复核范围

| 维度 | 结论与边界 |
|---|---|
| 设计系统 | 沿用原有品牌标题、说明、主色、文字色、列表与图标。图注使用 btBody，无按语种压缩字号。 |
| 布局 | [B 同步](../../output/i18n-20261213/wave12/review-b/index.html#sync)、[合并](../../output/i18n-20261213/wave12/review-b/index.html#merge)与[恢复失败](../../output/i18n-20261213/wave12/review-b/index.html#sync-failure)弹窗全文和按钮可读，英文合并按钮转纵排。昵称为单行编辑框，超长时视口只显示部分输入，错误关闭后另核对完整值。 |
| 深浅色 | 首次介绍、资料步骤沿用当前深色，个人信息浅色。注销后事项随现场系统样式。每页双外观、加深对比未全验。旧设计表的引导浅色描述与当前深色实装不同，本轮保留既有外观。 |
| 产品 | 游客、账号和本地游客合并独立。只模拟注销后的结果。头像权限、真实网络、跨设备回写、系统授权未测。 |
| HIG | 保留系统导航、Tab 和弹窗。小屏资料页的系统返回在手选英语时可显示「返回」，未人为改为动作名称。年龄选项首屏仅显示部分，未逐项选择年龄。 |
| 无障碍 | 各页图解名字有值，标题与按钮另核可见字形。未用控件树代替实际 VoiceOver、辅助大字号或对比度验收。 |
| 视觉细节 | 逐语看图文边界、分页、原图比例、菜单上下文及操作区。第 1、2、6 页原图内简中字仍存在。按 M2 记录待处理，图外说明不能替代图片内部审校。 |

## 复验与判定

- U-01 在 [C 菜单](../../output/i18n-20261213/wave12/review-c/index.html#menu-account-top)和 [D 菜单](../../output/i18n-20261213/wave12/review-d/index.html#menu-account-bottom)按测试状态通过。C 取图时“关于”已可点，版本号在屏外。D 滚动后可见底部和版本号，状态栏边缘可能出现上一张卡片的滚出部分。版本说明颜色偏浅，未测对比度。
- U-02 在常规机和小屏通过跳过边缘操作。C 首次资料三语跳过均为 44 × 44 pt。退出在 C 英文 44.3 pt、D 英文 44.5 pt，D 原图可见，未实点退出。年龄末项仅在常规机首屏看全。
- U-03 在 [D 六组对照](../../output/i18n-20261213/wave12/comparison.html)通过初始两行、滚动末段和第六页间距检查。[位置记录](../../output/i18n-20261213/wave12/tour-metrics.json)按控件树和图像外伸尺寸估算。依静态图解检查表，本次局部复核 TP01–04、TP35–36。既有顺序和裁切不变，带说明时等比适配可用高度，保留滚动，未改实时球桌。
- U-04 在 [E 三语页面](../../output/i18n-20261213/wave12/review-e/index.html)与[九个场景的辅助信息](../../output/i18n-20261213/wave12/ax-child-labels.json)中通过目标子元素检查。头像加载、上传和移除语义通过状态测试，未实测传输或实际朗读。

共 4 项，P0 为 0，P1 为 3，P2 为 1。目标状态复验通过。当前证据仅能支持所列模拟器、字号、页面与操作。三页截图中的简中原字仍待处理，不能认定新增语言达到发布条件。详见[五批明细](../i18n-20261213/current/WAVE12.md)。
