---
name: swiftui-design-system
description: 实施与审查球迹 SwiftUI 设计系统、组件和跨窗口自适应布局。适用于功能页、阅读页、表单及共享视觉组件；球桌投影与实时设备评审另按专项技能协作。
metadata:
  adaptive-layout-version: "1.0"
---

## 全 App 通用自适应入口

**球桌页现行入口（2026-10-21）**：设计、开发或审查带球桌页面时，同时加载 `table-page-adaptation` 并读取[球桌页面统一规范](../../../docs/design/table-pages/球桌页面统一规范.md)及配套检查表。新页/整页迁移/首次接手完整判定TP01–TP36，局部修改复核影响项；适用则复用，不适用按能力合理省略或替代，未实现/未验不可豁免。下文DC/DR/FL与旧Canvas样例按来源追溯，不能覆盖统一规范中的现行决定或页面明确差异。

设计、实现或复核页面布局、字号适配、底栏避让与跨尺寸问题时，读取 [通用自适应准则](references/adaptive-layout.md)。它规定决策与验证方法，不给所有页面套用同一个宽度或球桌模板。

具体宽度、内容优先级和例外以当前页面方案及用户最新决定为准；下文历史 DR/FL 仅在其适用页面内使用。设计 token 的实现以 `CuePhys/Core/DesignSystem/` 为准；技能更新不代表存量页面已迁移或通过验收。

### FL-130 — 基准尺寸须解释设计用途
每日适配先区分硬约束、参考偏好、上限与弹性空间；同时审桌面实际大小、触点、剩余空间和宽高瓶颈。基准保护限定参考容器，不把固定侧栏/球径/按钮外推所有尺寸；近方形结构比较不得后置成可选美化。下文DR-349/350固定值保留为历史实现，未来调整以每日方案v3为准。测试绿只证明所测契约，不等于用户设计目标达成。Changelog：2026-10-06 / FL-130；R0复审完成，App返工待实施。

### ⛔ FL-129 — 打点面板整框入台呢，宽裕尺寸封顶
用户确认：每日小屏打点卡整体限制于未缩放2D内框；2D/3D同锚，并列位移也不能越内框。264/160是宽裕容器设计上限，不是全机型最小值；44pt操作键保持，iPad不随球桌放大。验收必须同时看完整卡边界、读数、回中和实际拖动，不能用窗口内/hittable替代。Changelog：2026-10-06 / FL-129 / 用户修订v2.2。

### ⛔ FL-128 — 多浮层容量须共同验收
设置卡增高后同时核对相邻打点键、预览和相机控件，单卡文字完整/可点不能豁免遮挡。紧凑并列应来自组件自然尺寸与可用宽度，只偏移卡片，不偏移全stage关闭层；非目标共享消费者参数默认不变。Changelog：2026-10-06 / FL-128 / 浮层组合 v1。

# SwiftUI Design System Skill

FL-128 r2（2026-10-06）：大字号面板的避让账本必须含可见击球动作，不能仅测打点与相机；以同一页面坐标实测frame限定阅读viewport，复验文字、slider及底部动作同时可见。

### ⛔ FL-127 — 弹层可见边界需真实命中验证

background材质/isModal/AXframe不证明拦截。卡片空白和边缘逐步tap/drag检查呈现及底层状态；不能用SDK扫描0issues替代。修命中后必须复验子按钮/slider两端和盘外关闭。Changelog：2026-10-06 / FL-127 / 弹层命中 v1。

### ⛔ FL-126 — 限高容器不能撑大卡片材质

卡片maxHeight不等于自然高度。正常分支保持自然内容边界，仅超容阅读分支显式设置scroll viewport；隐藏同宽不限高测量须不参与hit/AX。先对基准图核卡片外框/材质边界，不能仅凭内部文字和点击通过。Changelog：2026-10-06 / FL-126 / 面板高度检查 v1。

### DR-350 — 每日两侧自然容量（2026-10-06）

每日两侧容量采用真实stage点高与instrument自然布局高，分别计算144尺+104非尺+44/92动作、instrument+4+60；外padding仅在0…8pt内按display pixel回收。双尺144、击球60与共享默认不变；相机偏移消费同一padding。AX包络不作为自然高。Pro原档保持，SE实际258/4.5、mini257.666667/4.666667；过低容量必须留到受限态验证，不以已压缩测量冒称适配。 Changelog：DR-350 / 每日低高容量 v1。

### DR-349 — 每日顶栏容量与原生命中（2026-10-06）

每日容量须用同字体/字号 SwiftUI Text 自然宽量测；regular 保留原 fit，上层仅预算原 2pt 宽度拟合。不得以 UIFont/NSString 估宽作精确 minimumScaleFactor 下界，不得以完整 AX label 代替实际文字宽与原图。断点覆盖 exactT、T±1 显示像素、±1pt 及恢复，逐图核无省略。Menu 声明 44pt 不证明原生 AX 为 44pt；记录实际包络并验证相邻边缘动作。有描边交集明确数值与实际动作，不称零交集。Pro 27/32pt 例外仅球库，不扩展给模式；每日兼容修正不得改共享 Menu 默认。Changelog：DR-349 / FL-125，每日内容容量 v1。

### 每日清台进袋回切恢复（2026-10-01）

每日第一人称击球在本杆目标球的 pocket 事件实际播放时才回切第三人称；自由瞄准按第一颗非母球进袋，无目标进袋则整杆结束回切。不得在触球时根据预测进球标志提前站起。延后相机引用击球前母球位置和杆向，回调受本杆代际保护，取消/重开停止旧动作。全局/第三人称、手势接管、历史回放及重打快照沿用既有契约。本条仅恢复回切时机，不恢复 DR-342 已撤回的整体相机策略。验证见 tasks/DAILY-POCKET-CAMERA-20261001.md。

### DR-315 — 每日清台外部控件的渲染活动（2026-09-22）

位于SCNView之外的瞄准轮不能仅依赖场景变更唤醒，否则显式静止的requestedFPS仍限制到30。每日清台通过拖动生命周期参与contentIsAnimating，结束/取消/离页/后台清除；其它页面暂不扩展。AngleTrainingScene.renderingProfile在setup前设置，球材质重建、房间资源重绑必须保持该实例配置；普通默认A，Debug -dailyClearance.rendering只用于本页候选。模拟器帧间隔改善不等于手机热验收通过。Changelog：DR-315，2026-09-22。

## 触发场景

在以下情况读取并遵循本技能：
- 创建或修改任何 SwiftUI View 文件
- 定义 Color、Font、Spacing 常量
- 创建可复用 UI 组件

---

## 一、视觉风格定位

### 设计参照：训记

训记的核心设计哲学：**数据即主角，界面退为工具**。
- 无装饰性插图，无渐变大图背景
- 数字、进度、成功率等数据用大字重点展示
- 信息密度适中：卡片式布局，足够留白但不浪费空间
- iOS 原生质感：遵循 HIG，使用系统组件为主

### 球迹的适配调整

在训记风格基础上加入台球场景感：
- **主色调**：台球绿（深绿）代替健身类常见的橙/蓝，建立产品独特记忆
- **暗色模式优先**：球馆环境偏暗，Dark Mode 体验必须一流
- **Canvas 球台**是唯一「重视觉」的核心元素，其余界面克制

---

## 二、色彩系统

### 主色板

```swift
extension Color {
    // ── 主色：台球绿 ──────────────────────────────────
    static let btPrimary        = Color("btPrimary")
    // Light: #1A6B3C   Dark: #25A25A
    // 用于：主按钮填充、Tab选中态、进度环、重要高亮

    static let btPrimaryMuted   = Color("btPrimaryMuted")
    // Light: #1A6B3C1A (10% opacity)   Dark: #25A25A26 (15% opacity)
    // 用于：等级标签背景、选中行背景、轻触反馈

    // ── 辅色：金色 ──────────────────────────────────
    static let btAccent         = Color("btAccent")
    // Light: #D4941A   Dark: #F0AD30
    // 用于：成就徽章、「最划算」标签、特别强调；收藏心形使用 btFavorite（DR-403 r2）

    // ── 语义色 ──────────────────────────────────────
    static let btSuccess        = Color("btSuccess")
    // Light: #2E7D32   Dark: #4CAF50
    // 用于：答对提示、目标达成、DoD通过

    static let btWarning        = Color("btWarning")
    // Light: #E65100   Dark: #FF7043
    // 用于：接近但未达标、注意提示

    static let btDestructive    = Color("btDestructive")
    // Light: #C62828   Dark: #EF5350
    // 用于：删除、错误、超出限制

    // ── 背景层次（4层）──────────────────────────────
    static let btBG             = Color("btBG")
    // Light: #F2F2F7   Dark: #000000
    // 用于：页面最底层背景（系统标准）

    static let btBGSecondary    = Color("btBGSecondary")
    // Light: #FFFFFF    Dark: #1C1C1E
    // 用于：卡片、列表行背景

    static let btBGTertiary     = Color("btBGTertiary")
    // Light: #E5E5EA    Dark: #2C2C2E
    // 用于：输入框背景、次级卡片

    static let btBGQuaternary   = Color("btBGQuaternary")
    // Light: #D1D1D6    Dark: #3A3A3C
    // 用于：分隔线、禁用背景

    // ── 文字层次（3层）──────────────────────────────
    static let btText           = Color("btText")
    // Light: #000000    Dark: #FFFFFF
    // 用于：主要文字、数字

    static let btTextSecondary  = Color("btTextSecondary")
    // Light: #3C3C43 (60% opacity)   Dark: #EBEBF0 (60% opacity)
    // 用于：说明文字、副标题

    static let btTextTertiary   = Color("btTextTertiary")
    // Light: #3C3C43 (30% opacity)   Dark: #EBEBF0 (30% opacity)
    // 用于：占位符、禁用状态、时间戳

    // ── 分隔线 ──────────────────────────────────────
    static let btSeparator      = Color("btSeparator")
    // Light: rgba(60,60,67,0.18)    Dark: #38383A
    // 用于：列表分隔线

    // ── 球台专属 ─────────────────────────────────────
    static let btTableFelt      = Color("btTableFelt")
    // Light: #1B6B3A    Dark: #144D2A
    // 用于：Canvas 球台台面

    static let btTableCushion   = Color("btTableCushion")
    // Light: #7B3F00    Dark: #5C2E00
    // 用于：Canvas 球台库边

    static let btTablePocket    = Color("btTablePocket")
    // #1A1A1A（固定深色，与台面形成对比）
    // 用于：Canvas 袋口

    static let btBallCue        = Color("btBallCue")
    // #F5F5F5（母球近白）
    // 用于：Canvas 母球

    static let btBallTarget     = Color("btBallTarget")
    // #F5A623（目标球橙黄）
    // 用于：Canvas 目标球

    static let btPathCue        = Color("btPathCue")
    // #FFFFFF (60% opacity)
    // 用于：Canvas 母球路径线

    static let btPathTarget     = Color("btPathTarget")
    // #F5A623 (70% opacity)
    // 用于：Canvas 目标球路径线
}
```

> **规则**：所有颜色在 `Assets.xcassets` 中定义 Light + Dark 变体，使用 `Any Appearance` + `Dark` 双槽。**禁止在代码中硬编码 hex 值**。

---

## 三、字体系统

> **设计取向**：克制 + 数据为主角。基线参考角度训练首页（34 → 17 → 13 的紧凑层级），其它页面向其靠拢。**DR-014（2026-05-26）** 全局字号下调，详见末尾「使用原则」。

```swift
extension Font {
    // ── 展示级（单屏核心数据 / 编辑式排版）─────────────
    static let btDisplay        = Font.system(size: 44, weight: .bold, design: .rounded)
    // 用于：单屏唯一核心指标数字（训练总结成功率等）

    static let btDisplaySmall   = Font.system(size: 30, weight: .bold, design: .rounded)
    // 用于：详情页 Hero 标题、卡片中等数字徽章 — DR-013/DR-014

    static let btLargeTitle     = Font.system(size: 32, weight: .bold, design: .rounded)
    // 用于：Tab 根页面大标题（训练 / 动作库 / 角度 / 记录 / 我的）

    static let btChapterNumber  = Font.system(size: 26, weight: .bold, design: .rounded)
    // 用于：章节序号（「第 N 周」「第 N 期」），编辑式排版专用 — DR-013/DR-014

    // ── 标题级 ──────────────────────────────────────
    static let btTitle          = Font.system(size: 20, weight: .bold, design: .rounded)
    // 用于：Section 大标题

    static let btTitle2         = Font.system(size: 18, weight: .semibold)
    // 用于：次级 Section 标题、SubSection

    static let btTitleMedium    = Font.system(size: 17, weight: .semibold)
    // 用于：中文编辑式次级标题（字号同 btHeadline，按语义可与之互换）— DR-014

    static let btHeadline       = Font.system(size: 17, weight: .semibold)
    // 用于：列表行标题、卡片主标题、表单标签

    // ── 正文级 ──────────────────────────────────────
    static let btBody           = Font.system(size: 17, weight: .regular)
    // 用于：主要正文内容

    static let btBodyMedium     = Font.system(size: 17, weight: .medium)
    // 用于：强调正文（不加粗但略重）

    static let btCallout        = Font.system(size: 16, weight: .regular)
    // 用于：次要正文、描述文字、按钮文字

    // ── 数据展示级 ───────────────────────────────────
    static let btStatNumber     = Font.system(size: 24, weight: .bold, design: .rounded)
    // 用于：卡片内常用大数字（统计、训练数、计划页 8/3/60）

    // ── 辅助级 ──────────────────────────────────────
    static let btSubheadline         = Font.system(size: 15, weight: .regular)
    static let btSubheadlineMedium   = Font.system(size: 15, weight: .medium)
    static let btSubheadlineSemibold = Font.system(size: 15, weight: .semibold)
    // 用于：副标题、说明、列表行序号、轻量强调

    static let btFootnote14     = Font.system(size: 14, weight: .regular)
    // 用于：介于 footnote 与 callout 之间的辅助说明

    static let btFootnote       = Font.system(size: 13, weight: .regular)
    // 用于：时间戳、次要说明

    static let btCaption        = Font.system(size: 12, weight: .regular)
    static let btCaption2       = Font.system(size: 11, weight: .medium)
    // 用于：徽章/图表轴；极小标签角标

    static let btMicro          = Font.system(size: 10, weight: .medium)
    // 用于：Timeline 小点、徽章中的角标 — 禁止用于正文信息
}
```

**使用原则**：
- 数字永远比文字字号更大（训练成绩是主角）
- 标题使用 `.rounded` 设计，正文使用默认设计
- 默认使用系统字体；已明确批准的专用字体例外仍按对应页面决定。系统字体不自动等于 Dynamic Type：现有 `Typography.swift` 的固定 `.system(size:)` token 尚不能据此宣称随字号设置缩放。
- **避免 `btTitle2` 滥用于列表卡片标题**：默认列表行用 `btHeadline`
- **避免 `btDisplaySmall` 用于卡片内统计数字**：用 `btStatNumber` 替代
- **避免 `btTitleMedium` 用作强调正文**：用 `btBodyMedium`
- **保留 `.system(size:)`** 仅限：Canvas/SceneKit 文本、数字键盘、SF Symbol 图标精确大小、live monospaced 计时器

上条是后续字体治理方向，不能视为现有 token 已完成迁移。普通阅读与操作文字需验证真实字形增长；固定尺寸例外也要检查可读性及可操作性。共享 token 迁移须单列影响范围，不在单页修复时顺带全局替换。

---

## 四、间距系统

```swift
enum Spacing {
    static let xs:   CGFloat = 4   // 图标与文字间距、标签内边距
    static let sm:   CGFloat = 8   // 行内元素间距
    static let md:   CGFloat = 12  // 卡片内边距（紧凑）
    static let lg:   CGFloat = 16  // 卡片标准内边距、列表行高
    static let xl:   CGFloat = 20  // Section 间距
    static let xxl:  CGFloat = 24  // 页面水平边距
    static let xxxl: CGFloat = 32  // 大 Section 分隔、顶部留白
    static let xxxxl: CGFloat = 48 // 空状态中心留白
}
```

---

## 五、形状与圆角

```swift
enum BTRadius {
    static let xs:  CGFloat = 6   // 标签、徽章
    static let sm:  CGFloat = 8   // 按钮（次级）、输入框
    static let md:  CGFloat = 12  // 标准卡片
    static let lg:  CGFloat = 16  // 大卡片、底部弹窗
    static let xl:  CGFloat = 20  // 订阅页卡片
    static let full: CGFloat = 999 // 胶囊按钮、圆形元素
}
```

---

## 六、阴影策略

**原则：克制使用阴影，以层次色替代投影。**

```swift
// ✅ 推荐：用背景色区分层次，无阴影
VStack { ... }
    .background(Color.btBGSecondary)
    .clipShape(RoundedRectangle(cornerRadius: BTRadius.md))

// ✅ 仅在悬浮元素（如弹窗）上使用轻阴影
.shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 2)

// ❌ 避免：多层叠加阴影、模糊半径 > 16
.shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
```

---

## 七、按钮规范（BTButton — 8 种样式）

```swift
enum BTButtonStyle: ButtonStyle {
    // 原有 4 种
    case primary        // btPrimary 填充 + 白字，高度 52pt，圆角 BTRadius.sm
    case secondary      // btPrimary 描边 + 品牌色文字，高度 52pt
    case text           // 无背景 + 品牌色文字
    case destructive    // btDestructive 文字
    // R0 新增 3 种
    case darkPill       // #1C1C1E 填充 + 白字，BTRadius.full 胶囊，高度 44pt
    case iconCircle     // 48pt 圆形，btPrimary 填充 + 白色 SF Symbol
    case segmentedPill(isSelected: Bool)  // 选中：btPrimary 填充+白字；未选中：白底+灰边框，高度 36pt
    // DR-043
    case goldFilled     // btAccent 填充 + 白字 bold，高度 48pt 胶囊 — 仅 Pro 解锁 CTA
}

// 使用规则：
// - Primary：同一视图最多 1 个
// - darkPill：仅底栏/叠加场景（如 DrillDetail 关闭按钮）
// - iconCircle：工具栏图标（如训练页 + 添加按钮）
// - segmentedPill：分段选项组（如设置偏好）
// - goldFilled：仅 Pro 付费解锁场景（如 DrillDetail「解锁 Pro」）
```

---

## 八、列表与卡片规范

### 列表行（训记风格）

```
┌────────────────────────────────────────┐
│  [图标/等级]  标题（btHeadline）        │
│              说明（btFootnote, 次级色） │
│                              数值 >    │
└────────────────────────────────────────┘
高度：56–64pt，分隔线距左边距 16pt
```

### 数据卡片（训记核心元素）

```
┌─────────────────────────┐
│  指标名称（btCaption）   │
│  48     （btDisplay）   │
│  次/组  （btFootnote）  │
└─────────────────────────┘
圆角：BTRadius.md，背景：btBGSecondary
内边距：Spacing.lg，无阴影
```

### Drill 卡片（BTDrillCard）

```
┌────────────────────────────────────────────┐
│  [L0] 半台直线球          [难度●●○○○]     │
│  准度 · 通用                      [收藏♡] │
│  默认 3组×15球                      >     │
└────────────────────────────────────────────┘
高度：72pt，圆角：BTRadius.md
付费时右侧显示锁图标，整行文字使用 btTextTertiary
```

网格卡（`BTDrillGridCard`）台面覆层：左上等级、右上 Pro/收藏、**已练过右下 `BTPracticedBadge`（DR-077）**。课名一律 `.btText`（Pro 只靠右上角标，禁止再洗成三级灰）。禁止用灰色「已完成」元信息行表示练过。

```swift
struct BTPracticedBadge: View {}
// ✓ 已练；白字 + Dark btPrimary（#25A25A）Capsule。台面≈Light primary，浅色绿会隐进呢面。
// 语义 = 任意 TrainingSession / DrillEntry 出现过，不是「已精通」
```

---

## 九、等级标签（BTLevelBadge — 五级配色）

```swift
struct BTLevelBadge: View {
    let level: DrillLevel  // L0–L4
    var onDarkSurface: Bool = false  // DR-043：深绿台面覆层 → 白字 + 黑 45% 底；默认 false 不改列表白卡
}

// 五级配色（Light Mode / Dark Mode；onDarkSurface == false）：
//
// | 等级 | Light 文字色 | Light 底色      | Dark 文字色 | Dark 底色               |
// |------|------------|----------------|------------|------------------------|
// | L0   | 白色        | btPrimary 实心   | #25A25A    | rgba(37,162,90,0.15)   |
// | L1   | 蓝色        | 浅蓝底 15%      | #0A84FF    | rgba(0,122,255,0.15)   |
// | L2   | 琥珀色      | 浅琥珀底 15%    | #F0AD30    | rgba(240,173,48,0.15)  |
// | L3   | 橙色        | 浅橙底 15%      | #FF9F0A    | rgba(255,159,10,0.15)  |
// | L4   | 红色        | 浅红底 15%      | #EF5350    | rgba(239,83,80,0.15)   |
//
// displayName: L0「入门」L1「初级」L2「中级」L3「高级」L4「专家」
// onDarkSurface：与 BTDrillGridCard 特征胶囊同族（白字 + Color.black.opacity(0.45)）
```

## Pro角标会员状态（DR-096）

2026-09-06补充：`isPremium`是当前登录会话的有效权益，不等同设备Apple购买记录。退出/登录失效/注销后所有角标和门控均回到免费，重新登录重新校验；禁止页面单独用购买ID或模拟器持久开关绕过会话限制。

`BTProBadge(isUnlocked: Bool, prominent: Bool = false)` 是计划、动作、练习与统计的统一角标。调用方观察当前 `SubscriptionManager.isPremium` 并传入，禁止固定闭锁或用内容的 `isPremium` 代替用户权益。未解锁使用 `lock.fill`，已解锁使用 `lock.open.fill`；保持黑金胶囊及PRO文字。详情采用prominent样式并放在导航栏topBarTrailing，避免封面内部重复计算安全区。角标只表达权益，原有付费门控不变；无障碍值分别为未解锁/已解锁。

## 九-b、筛选胶囊（BTFilterChip — DR-043）

```swift
struct BTFilterChip: View {
    let title: String
    let isSelected: Bool
    var accessibilityIdentifier: String? = nil
    let action: () -> Void
}

// 基准：训练页 filterChips（SPEC §6.3 / §7）
// 字号 btFootnote14.medium；水平 Spacing.xl；选中 btChipActiveFill*；未选 1pt btSeparator
// 调用方：TrainingHomeView、DrillListView（仅等级一行；球种在筛选 Menu，v28 W3）
```

## 九-c、封面色板与缩略图相框（CoverPalette / BTThumbnailFrame — DR-044 / DR-045）

```swift
// 分区色：学绿 / 练金 / 打蓝青 / 解石墨；区内仅明度阶梯；明暗同 RGB
CoverPalette.aimingPrinciple  // Pair(top:bottom:)
// 计划色：独立六色编辑式色板（绿/蓝/青/黑金/棕金/红；DR-047）
CoverPalette.PlanStyle.forLevel("L1")
CoverPalette.Glyph.color(against:)    // DR-056：柔和深墨 0.52；L<0.15 金色；|ΔL|≥0.07
CoverPalette.Glyph.darkOpacity        // 0.52
CoverPalette.Glyph.gridAbsoluteSize   // 37（单行 ≈2/3）
CoverPalette.Glyph.goldOpacity        // 0.62
Font.btCoverWatermark                 // 56pt
Font.btCoverWatermark(size: 96)       // 训练列表海报
BTPlanCover(planId: ..., targetLevel: ..., issueNumber: ..., mode: .list) // 或 .hero
// 2026-12-07 封面方案v11：hero容器宽高比>2用独立3:1 Hero图，其余用4:3主图。
// 70主图+12Hero原生同配方；中性遮罩0.08，Dark沿用+0.02，felt母题仍0.12。
// v46 DR-080：卡面走 AtmosphereCatalog.image / CoverArtKey，showsColorWash=false
// Tab 矮顶带仍 AtmosphereKey.felt* + 色罩；自定义模版 hash templatePool（12）

view.btThumbnailFrame(
    cornerRadius: BTRadius.sm,
    topCornersOnly: false,
    showsStroke: true,
    colorScheme: colorScheme
)
```

- `typealias AngleCoverPalette = CoverPalette`（旧调用方无需改名）
- 分区阶梯用每区 `ZoneLadder`（练区防泥褐 B 地板；解区起点压暗）
- 训练计划颜色按 `targetLevel` 只供缺图回退；**禁止**再叠主题水印（DR-081）。列表保留「第 N 期」。`PlanCoverLabel` 不上屏。练习卡禁止主题两字水印 / chip，保留左上 01 + Pro；DR-387 用户批准例外：仅练习卡封面右下增加阅读/答题/击球/交互内容类型角标（24pt高、14pt图标、12pt medium、4pt间距、水平padding7pt、圆角6pt、边距8pt；统一深色80%底/白字，击球复用BTTrainingIcon三球加球杆）
- 禁止为封面色板发明 Dark 专用变体；禁止按卡硬写 RGB 绕过阶梯

## 九-d、共享表层语法与练习混合封面（DR-045 / v28）

**DR-497（2026-12-08，分类图标现行）**：动作库和练习页的侧栏及分类标题共用`BTLibraryCategoryIcon(symbol:isSelected:)`，22pt模板矢量；未选中btTextSecondary，选中/标题btPrimary，选中只变色、不填充、不含金色。同名基础/准度/走位/全部用同一symbol。12张SVG源于用户批准对照稿；新增或修改图形需按实际小尺寸核对。旧BTDrillCategoryIcon在统计页的消费保持；不将本次范围扩展为全App换图标。来源与验证见`tasks/library-icons-20261208/RESULTS.md`。

```swift
BTContentGridCard(title:subtitle:coverAspectRatio:) { cover }
BTLibrarySearchBar(placeholder:text:) { trailing }
BTLibrarySectionHeader(systemImage:title:caption:)
BTPracticeCover(visual: PracticeCoverCatalog.visual(for: route), chip: "2D")
```

- 学区封面 = `PracticeCoverVisual.geometric`；练/打/解 = `.tablePreview`；禁网格内启动 VM/求解器
- 真台复用 `BTTableFigure` + `TableFigureRenderer` 缓存
- 动作库网格：台面只留等级/Pro·收藏；完成与旧新版进标题下元信息（不再叠距离/袋口特征胶囊）
- **DR-051**：练习首页默认封面恢复 v27 渐变底 + 路由语义单字水印；保留 v28 共享卡片壳、搜索栏、栏目头。`BTPracticeCover` 不再作为首页默认封面。
- **DR-052**：练习首页单字水印改用 pre-v27 逐卡独立多彩渐变，通过 `CoverPalette.PracticeMulticolor` 消费历史色值；禁止退回学/练/打/解四分区同色阶或在 View 内硬编码 RGB。
- **DR-053**：练习首页水印尽量用两字语义词；每个分组从 01 独立编号；高级入口的 `BTProBadge` 必须与真实订阅门控成对出现，非 Pro 点击统一弹 `SubscriptionView`。
- **DR-054**：练习首页大字水印按 `CoverPalette.Glyph.gridAbsoluteSize * 0.06` 下移；类型标签固定在彩色封面右下角，Pro 徽标继续位于右上角。
- **DR-463（2026-11-06，现行）**：练习侧栏为全部、基础、准度、控球、走位、进阶、策略；标题下独立显示学习难度（三至五星）或工具／速查，再显示功能副标题。沿用双列和原卡壳字体，副标题最多两行。
- **DR-065（历史，分类由DR-463覆盖）**：练习侧栏 **学 / 理 / 练 / 打 / 解**。理区 = `TheoryCatalog` 已上线篇各一张卡直达详情（无「球理」总卡）；学区不得放定理卡。UITest：`TheoryIndexNavigation.openPage(cardTitle:)`。

- **DR-416（2026-10-21）**：`BTContentGridCard.reservesTitleSpace` 默认 `false`；练习首页显式开启，通过 `lineLimit(_:reservesSpace:)` 按实际字体预留两行标题，避免短标题卡片变矮。训练/动作库默认行为保持，不能按具体卡名添加高度特例。

---

## 十、导航与 Tab Bar

- **导航栏**：使用系统 `NavigationStack`，Large Title（首屏）+ 标准 Title（子页面）
- **Tab Bar**：系统 `TabView`，不自定义样式；选中色使用 `.tint(.btPrimary)`
- **返回按钮**：系统默认（`btPrimary` 色），不自定义文字

---

## 十一、球台 Canvas 实现规范

> 完整物理参数见 `.kiro/steering/table-geometry.md`。以下为 Canvas 渲染使用的归一化常量。

### 坐标系

- Canvas 宽度 = 1.0，高度 = 0.5（宽高比 2:1，对应 innerLength × innerWidth）
- 原点在**左上角**（对应台面上侧左端）
- X 从左到右（0 = 左库，1 = 右库），Y 从上到下（0 = 上库，0.5 = 下库）

### 渲染常量（`TableRenderConstants`）

```swift
enum TableRender {
    // 尺寸比例（相对 Canvas 宽度 1.0）
    static let cushionWidth:         CGFloat = 0.0197   // 库边宽度
    static let ballRadius:           CGFloat = 0.01125  // 球半径
    static let cornerPocketRadius:   CGFloat = 0.01654  // 角袋半径
    static let sidePocketRadius:     CGFloat = 0.01693  // 中袋半径
    static let railLineWidth:        CGFloat = 0.003    // 路径线宽

    // 袋口中心（归一化坐标，略超 Canvas 边界属正常）
    static let pockets: [(x: CGFloat, y: CGFloat, isSide: Bool)] = [
        (-0.0165, -0.0165, false),  // 左上角袋
        ( 1.0165, -0.0165, false),  // 右上角袋
        (-0.0165,  0.5165, false),  // 左下角袋
        ( 1.0165,  0.5165, false),  // 右下角袋
        ( 0.5,    -0.0268, true),   // 上中袋
        ( 0.5,     0.5268, true),   // 下中袋
    ]
}
```

### Canvas 绘制顺序

```swift
Canvas { ctx, size in
    let w = size.width
    let h = size.height   // = w * 0.5

    // 1. 台面底色（整个 Canvas）
    ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.btTableFelt))

    // 2. 四边库边（矩形条）
    let cw = TableRender.cushionWidth * w
    let cushions: [CGRect] = [
        CGRect(x: 0, y: 0, width: w, height: cw),            // 上库
        CGRect(x: 0, y: h - cw, width: w, height: cw),       // 下库
        CGRect(x: 0, y: 0, width: cw, height: h),            // 左库
        CGRect(x: w - cw, y: 0, width: cw, height: h),       // 右库
    ]
    for rect in cushions {
        ctx.fill(Path(rect), with: .color(.btTableCushion))
    }

    // 3. 袋口（黑色圆，以袋口中心为圆心，绘制在库边之上）
    for pocket in TableRender.pockets {
        let r = (pocket.isSide ? TableRender.sidePocketRadius : TableRender.cornerPocketRadius) * w
        let center = CGPoint(x: pocket.x * w, y: pocket.y * h * 2)  // h = w*0.5, 所以 y*h*2 = y*w
        ctx.fill(Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r,
                                        width: r*2, height: r*2)),
                 with: .color(.btTablePocket))
    }

    // 4. 目标球路径（btPathTarget，虚线，动画 progress 0→1）
    // 5. 母球路径（btPathCue，虚线，动画 progress 0→1，延迟）
    // 6. 目标球（btBallTarget）、母球（btBallCue）
}
.aspectRatio(2.0, contentMode: .fit)
.clipShape(RoundedRectangle(cornerRadius: BTRadius.sm))
.onAppear { withAnimation(.easeInOut(duration: 1.4)) { animProgress = 1 } }
```

> **坐标换算提示**（Drill JSON → Canvas 像素）：
> ```swift
> // JSON 坐标 (0.0–1.0) → Canvas 像素坐标
> func toCanvas(_ pt: CGPoint, size: CGSize) -> CGPoint {
>     CGPoint(x: pt.x * size.width, y: pt.y * size.width)  // y 也乘以 width（非 height）
> }
> ```
> 因为 JSON 中 y 单位也是台面**宽度**百分比，height = width × 0.5。

---

## 十二、空状态（BTEmptyState）

```swift
// 训记风格：图标 + 主标题 + 副标题 + 可选按钮，居中对齐
struct BTEmptyState: View {
    let icon: String        // SF Symbol name
    let title: String
    let subtitle: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
}

// 示例使用：
BTEmptyState(
    icon: "figure.pool.swim",
    title: "还没有训练记录",
    subtitle: "完成第一次训练后，记录将在这里显示",
    actionTitle: "开始训练",
    action: { ... }
)
```

---

## 十三、可复用组件清单（16 个）

> 详细 API 定义见 `tasks/UI-IMPLEMENTATION-SPEC.md` § 二。
> 设计参考截图见 `ui_design/tasks/E-06/screenshot-index.md`。

| 组件 | 文件路径 | 设计参考 | 状态 |
|------|---------|---------|------|
| `BTButton`（8 种样式） | `Core/Components/BTButton.swift` | `A-02/screen.png` | R0 升级；DR-043 +goldFilled |
| `BTFilterChip` | `Core/Components/BTFilterChip.swift` | — | DR-043 新增 |
| `BTEmptyState` | `Core/Components/BTEmptyState.swift` | `A-03/screen.png` | 已有，R0 校验 |
| `BTDrillCard` | `Core/Components/BTDrillCard.swift` | `P1-01/screen.png` | 已有，R0 添加缩略图 |
| `BTLevelBadge` | `Core/Components/BTLevelBadge.swift` | `A-03/screen.png` | 已有，R0 修正配色 |
| `BTBilliardTable` | `Core/Components/BTBilliardTable.swift` | `A-08/code.html` | 已有，R0 校验 |
| `BTPremiumLock` | `Core/Components/BTPremiumLock.swift` | `A-04/screen.png` | 已有，R0 双模式 |
| `BTAngleTestTable` | `Features/AngleTraining/Views/BTAngleTestTable.swift` | `P0-07/screen.png` | 已有 |
| `BTSegmentedTab` | `Core/Components/BTSegmentedTab.swift` | `A-06/code.html` | R0 新建 |
| `BTTogglePillGroup` | `Core/Components/BTTogglePillGroup.swift` | `A-06/code.html` | R0 新建 |
| `BTOverflowMenu` | `Core/Components/BTOverflowMenu.swift` | `A-06/code.html` | R0 新建 |
| `BTExerciseRow` | `Core/Components/BTExerciseRow.swift` | `A-07/code.html` | R0 新建 |
| `BTSetInputGrid` | `Core/Components/BTSetInputGrid.swift` | `A-07/code.html` | R0 新建 |
| `BTRestTimer` | `Core/Components/BTRestTimer.swift` | `A-05/screen.png` | R0 新建 |
| `BTFloatingIndicator` | `Core/Components/BTFloatingIndicator.swift` | `A-05/screen.png` | R0 新建 |
| `BTShareCard` | `Core/Components/BTShareCard.swift` | `A-08/code.html` | R0 新建 |
| `BTProgressRing` | `Core/Components/BTProgressRing.swift` | — | 已有 |
| `BTGoldRule` | `Features/Training/Views/PlanDetailView.swift` | DR-013 | 编辑式排版细金线 |
| `BTArcSeparator` | `Features/Training/Views/PlanDetailView.swift` | DR-013 | 台球母题章节分隔（金色弧 + 母球） |
| `BTPlanWeekTimeline` | `Core/Components/BTPlanWeekTimeline.swift` | DR-013 | 横向 N 点周进度条（四态 + 虚线连接 + Premium 锁） |
| `BTPhaseTimeline` | `Core/Components/BTPhaseTimeline.swift` | DR-013 | 纵向阶段时间线（虚线 + 染色圆点） |
| `BTBallPaletteBar` | `Core/Components/BTBallPaletteBar.swift` | G21 / W4 | 交互球库（拖拽幽灵 / 拖回删球回调 / pulse·place）；姊妹 `BTDecorativeBallPalette` / `BTReferenceBallPalette` |

---

## 十三·附、BTBallPaletteBar API（G21 / v7 W4）

```swift
// 两档球径（D7）：紧凑 30 / 常规 36（默认）
BTBallPaletteMetrics.compactDiameter  // 30
BTBallPaletteMetrics.regularDiameter  // 36
BTBallPaletteMetrics.ghostDiameter    // 42
BTBallPaletteMetrics.dragMinimumDistance // 10
BTBallPaletteMetrics.rowSpacing       // 3

// 交互球库（Composer / Silu / PlanThree / Snooker / ShotSim / Solver / BatchAuthoring）
BTBallPaletteBar(
    coordinateSpace: "composer",
    ballDiameter: BTBallPaletteMetrics.regularDiameter, // 默认 36
    isPlaying: vm.isPlaying,
    libraryWidth: proxy.libraryWidth,
    isOnTable: { vm.onTableKeys.contains($0) },
    allowsDrag: nil, // 默认 !isOnTable；Solver 可覆盖固定球
    sceneFrame: sceneFrame,
    unproject: { projector.unproject?($0) },
    onTap: { key in /* pulse / place */ },
    onPlace: { key, world in /* place at world or default */ },
    onDragInteraction: { /* 可选：关说明卡 */ },
    draggingKey: $draggingKey,
    dragLocation: $dragLocation,
    dragOverTable: $dragOverTable
)

// ZStack 幽灵（与球库同 coordinateSpace）
BTBallPaletteDragGhost(key: key, location: dragLocation, overTable: dragOverTable)

// Extraction 等自定义底栏：单槽 token
BTBallPaletteToken(...)

// 装饰只读（C14 SceneAiming / AimPointScene）——姊妹组件，避免交互态 dummy Binding
BTDecorativeBallPalette(
    ballDiameter: BTBallPaletteMetrics.regularDiameter,
    libraryWidth: proxy.libraryWidth,
    opacityForKey: { key in /* 目标球 1 / 其余 0.25 */ }
)

// FreePlay 参考库（不可拖，点脉冲 / 提示）
BTReferenceBallPalette(...)

// 拖回删球 hit-test
BTBallPaletteDragBack.hitPalette(localPoint:sceneFrame:paletteFrame:)
```

**豁免（留档）**：`AngleDynamicView` 保留 Button+目标描边的私有两行布局（无 drag/ghost）；Extraction / BatchExtract 保留 `paletteTwoRows` 侧栏按钮壳，token/ghost/drag 已走组件。

---

## 十四、中文编辑式排版语言（Chinese Editorial Typography）

> 来源：DR-013 / PD-005（2026-05-25）
> 适用：长文本主导的列表/详情页（训练计划、教程、Drill 详情、文章列表等）
> 触发条件：界面以中文为主、不能依赖英文 small caps tracking 但需要打破 list/form 平铺感

### 五件套铁律

1. **极致字号差**（替代英文 small caps tracking）
   - 主标题：`btDisplaySmall` (36pt rounded bold) 或 `btLargeTitle` (34pt)
   - 章节序号：`btChapterNumber` (32pt rounded bold) — 例「第 1 周」
   - 次级标题：`btTitleMedium` (19pt semibold) — 介于 `btTitle2` (20pt) 和 `btHeadline` (17pt)
   - 落差至少 17pt，否则等同于 list row

2. **数字英雄化** — 必须 `.monospacedDigit()`
   - 「奥运记分牌」式：数字大字号 + 下移一行小字单位（不是右对齐）
   ```swift
   VStack(spacing: Spacing.xs) {
       Text("\(value)").font(.btDisplaySmall).monospacedDigit()
       Text(unit).font(.btCaption).foregroundStyle(.btTextSecondary)
   }
   ```
   - 序号 monospacedDigit + `frame(width:alignment:)` 锁定宽度，避免抖动

3. **细金线分隔** — 用 `BTGoldRule` 替代 system Divider
   - 默认 1pt × 32pt × `Color.btAccent.opacity(0.6)`
   - 与基线对齐：`BTGoldRule().padding(.bottom, 6)`
   - 不要超过 40pt，否则像 Divider；不要 < 24pt，否则像装饰点

4. **首句加粗描述** — 用 `splitFirstSentence` 切分
   ```swift
   private func splitFirstSentence(_ text: String) -> (String, String) {
       let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
       let terminators: [Character] = ["。", "！", "？", ".", "!", "?"]
       if let idx = trimmed.firstIndex(where: { terminators.contains($0) }) {
           let endIdx = trimmed.index(after: idx)
           return (String(trimmed[..<endIdx]), String(trimmed[endIdx...]))
       }
       return (trimmed, "")
   }
   // 渲染
   (Text(lead).font(.btTitleMedium).foregroundStyle(.btText)
    + Text(rest).font(.btBody).foregroundStyle(.btTextSecondary))
    .lineSpacing(4)
   ```
   - 必须同时支持中英文标点

5. **Tracklist 序号化** — 替代 `Circle().fill(opacity 0.3)` 装饰点
   ```swift
   HStack(spacing: Spacing.sm) {
       Text(String(format: "%02d", index + 1))
           .font(.btFootnote).monospacedDigit()
           .foregroundStyle(.btTextTertiary)
           .frame(width: 24, alignment: .leading)
       Text(itemName).font(.btCallout)
       Spacer()
       Text("\(sets)×\(balls)").font(.btFootnote).monospacedDigit()
   }
   ```

### 编辑式 Section Header 模板

```swift
// 上眉行（系列名 · 期数）
HStack(spacing: Spacing.sm) {
    Text(seriesName).font(.btFootnote).foregroundStyle(.btTextSecondary)
    Circle().fill(Color.btAccent).frame(width: 3, height: 3)
    Text("第 \(issue) 期").font(.btFootnote).foregroundStyle(.btTextSecondary).monospacedDigit()
}

// 主标题 + 金线
HStack(alignment: .firstTextBaseline, spacing: Spacing.md) {
    Text("训练安排").font(.btTitle).foregroundStyle(.btText)
    BTGoldRule().padding(.bottom, 6)
    Spacer()
    Text("共 \(count) 周").font(.btCaption).foregroundStyle(.btTextSecondary).monospacedDigit()
}
```

### 装饰母题（Round 2 加成）

- **Hero 水印**：`BTTrainingIcon` 直径 96 + `opacity(0.08)` + `rotationEffect(-15°)`，放在 ZStack `topTrailing`
- **章节弧形分隔**：`BTArcSeparator(width: 80, height: 16)` 复用 `BTTrainingIcon` 内的 `quadCurve`
- **教练引语**：从 `DrillContent.coachingPoints[0]` 抽取，渲染为 `btCallout.italic()` + 2pt `btAccent` 左竖线

### 反例（不要这样做）

- ❌ 标题 17pt + 副标题 12pt（差 5pt 不够）
- ❌ 数字不加 `.monospacedDigit()` — 不同 frame 下宽度抖动
- ❌ 用 system Divider 当装饰线 — 默认是 0.3pt 灰，缺少品牌感
- ❌ Hero 水印用 `opacity(0.2)` — 太显眼，干扰主文案
- ❌ 章节序号 < 主标题字号 — 反客为主
- ❌ 在英文 OS 上做 `.tracking(2)` 中文 — 中文不存在字距，反而错位

---

## 十五、Preview 规范

每个 View **必须**包含 Light + Dark 两个 Preview：

```swift
#Preview("Light") {
    DrillListView()
        .modelContainer(for: DrillFavorite.self, inMemory: true)
}

#Preview("Dark") {
    DrillListView()
        .modelContainer(for: DrillFavorite.self, inMemory: true)
        .preferredColorScheme(.dark)
}
```

---

## 十六、Dark Mode 检查清单

每次完成 View 开发后：

- [ ] 所有颜色使用 Token，无硬编码 hex / `.white` / `.black`
- [ ] 图标使用 SF Symbols（自动适配 Dark Mode）
- [ ] 球台 Canvas 在 Dark Mode 下使用 `btTableFelt`（深色变体）
- [ ] 卡片背景使用 `btBGSecondary`（系统自动适配）
- [ ] 分隔线使用 `Color(.separator)`（系统色）

---

## 训练浮层胶囊（DR-094）

- 五种展示：训练、继续、自由、播放图标+累计时间、计时器图标+倒计时。带时间时隐藏可见标题，保留完整无障碍说明（2026-09-06用户后续裁定）。
- 首页入口（DR-094 r5 / FL-167，2026-10-16用户修订）：默认选中，复用 `BTAdaptiveToolActionStyle(isSelected: true, size: .regular)`；字号15pt semibold、水平内边距12pt、图标16pt、间距4pt、最小高44pt。`BTTrainingEntryIcon` 靶心/横向路径保持确认稿形状；原生玻璃 tint 使用 btPrimaryMuted，文字/图标 btPrimary，旧系统为材质降级。普通工具页保留默认compact与未选中。不得用SF近似替换确认图标；须按同尺度核图标、比例、材质，不能以测试绿替代视觉匹配。
- 最小化训练/休息继续使用 `BTTrainingPill`：高44pt，水平内边距16pt，图标/文字/时间间距8pt；普通品牌绿、休息warning；不持续漂浮。
- 定位统一 `btTrainingPillOverlay`：右侧12pt；底部距当前安全区/可见Tab/操作栏上沿12pt。
- 固定操作栏完整布局（含padding）声明 `btTrainingPillObstacle`；页面退出清除占位。不可只给某设备额外加bottom偏移，不可把含Spacer的全屏容器登记为障碍。
- 修改后验证五状态高度、真实按钮不相交及可点击、push/pop后占位恢复、长计时和不同底部安全区。
- UIKit Tab显隐可能晚于SwiftUI布局；返回后必须检查五个Tab全部无遮挡。休息胶囊用独立标识定位，不能用“展开组间休息”前缀误选顶部按钮。

## Tab 根页线稿背景（DR-114）

`BTBlueprintBackground(style:)` 是五个 Tab 的共享静态底层。`training` 保留原训练构图，`library` / `practice` 使用边缘瞄准圈、虚线和刻度（练习另有圆弧），`history` 无虚线路径，`profile` 仅瞄准圈和圆弧。统一 `btBG` + `btPrimary`（Dark 13%、Light 8%），线宽 1pt；这是低对比度线稿，不是大面积品牌色铺底。放在根页 `.background` 或 ZStack 内容下方并忽略安全区，不放进 ScrollView 内容；不改卡片底色，不向详情页自动传播。组件内部关闭命中、无障碍朗读并裁剪越界线稿。图案使用页面 point 坐标，不表达真实球桌几何或统计数据。扩展时检查手机及 iPad、Light/Dark 原图，禁止用提高透明度掩盖被卡片遮住的正常层级。

## Changelog

- 2026-10-21 / DR-416：练习首页网格统一预留两行标题，组件新增默认关闭的 `reservesTitleSpace`。

- 2026-10-21 / 球桌统一规范 v1.0：接入TP01–TP36及适用性/能力接线/状态证据检查；现行共用正文统一维护，历史DR仅用于追溯，未改App实现。

- 2026-10-12 / 通用自适应 v1.0：新增按需参考，覆盖窗口容量、分区宽度、重排、真实字号、底栏键盘与验证边界；保留页面专属决定，未迁移生产字体或底栏。

- 2026-10-04 / DR-326 r2：每日击球按钮常态中性背景，仅按下时浅绿高亮。

- 2026-10-04 / DR-322 r2：每日清台停稳直接交付，移除自动完成选择；主动开球入口及规则处置保留。

- 2026-09-06（DR-114）— 五个 Tab 共用 BTBlueprintBackground，训练原样、记录及我的降低图案密度。

- 2026-09-06（DR-096）— Pro角标必传会员权益状态；闭锁/开锁统一，计划详情使用导航栏右上角prominent样式。

- 2026-09-06（DR-094）— 训练五态共用44pt胶囊与12pt边距，页面上报底栏占位自动避让。

- 2026-08-31（DR-082）— 训练首页按时间尺度拆分统计：本周卡只放周目标、连续天数与周一至周日真实轨迹；今日完成数和预计用时只在未完成时放到「今日安排」标题右侧，完成后切庆祝标志；周数字与轨迹必须共用周一起点。
- 2026-08-30（DR-081）— 计划/练习/模版封面去主题水印与 chip；编号保留（第 N 期 / 01 / 模版序号）。卡下标题保留。
- 2026-08-29（DR-080 / v46）— 官方/练习/模版封面去彩色罩：`CoverArtKey` 60 + `showsColorWash=false` + 中性暗幕 0.12。`AtmosphereKey` 仍 6 个 `felt*` 只给 Tab。`CustomPlanAtmosphere` hash `templatePool` 12。
- 2026-08-27（DR-079）— `ShareCardTheme.paper`（浅色）为默认；卡内文色走 `primaryText` 等，禁止写死 `.white`。分享页选择器标「背景」。总结页「生成分享图」同时落库，`saveTraining` 幂等。
- 2026-08-26（DR-078）— 动作库类别短名：基础 / 准度 / 杆法 / 走位 / 控力。`PlanListView` 取消 `groupedPlans` 按档分节，官方计划按 `Plans/index.json` 序单节排列。
- 2026-08-25（DR-077）— 动作库已练过用封面右下亮绿 `BTPracticedBadge`（✓ 已练，Dark `btPrimary`）；网格课名一律主色，Pro 不再洗灰。禁止灰色「已完成」元信息行。
- 2026-08-14（DR-072 / v37 W4）— 计划货架 11 份：`PlanCoverLabel` 走位Ⅰ/Ⅱ、准度Ⅱ、特殊球、全能综合；`groupedPlans` 必须覆盖全部 `targetLevel`（未知档追加，禁止只枚举 6 档导致丢卡）；新档颜色别名到现有 6 色，不扩 `planLevelKeys`。
- 2026-08-14（DR-071 续）— `BTLoadRadarChart` 上屏标题「难度画像」；台呢底 + 发光填充 + 峰值金色顶点。
- 2026-08-13（DR-071 / D-v37-6）— 新增 `BTLoadRadarChart`：详情页最下方六轴雷达；存储 0–4，展示 1–5（+1）；删假五维「训练维度」。
- 2026-08-08（DR-065 / v32）— 练习侧栏五分类：学→理→练→打→解；理区仅「球理」索引卡；学区无球理；`TheoryIndexNavigation`。
- 2026-08-05（DR-056）— 封面深墨调浅 + 单行字号缩小：
  - `darkOpacity` 0.85→0.52；暗底改 `charcoalLuminanceCeiling` 0.15；`minLuminanceDelta` 0.07
  - 练习网格水印 56→37；计划单行 2/3 字 scale 0.40/0.32（4 字双行仍 0.40）
- 2026-08-05（DR-055）— 封面大字统一深墨：
  - 训练计划与练习页均走 `CoverPalette.Glyph.color(against:)`
  - 默认深墨；金色仅用于暗底；废除半透明白与 `PlanStyle` 按档硬编码
- 2026-08-05 — 动作库网格卡去掉台面特征胶囊（距离/袋口），覆层仅留等级与 Pro/收藏。
- 2026-08-05（DR-054）— 练习卡封面视觉重心调整：
  - 大字水印按字号 6% 下移，对齐训练计划封面
  - 类型标签移至封面右下角，Pro 徽标保留右上角
- 2026-08-04（DR-053）— 计划期号去重与练习首页 Pro 分层：
  - `BTPlanCover` 列表态只显示「第 N 期」；`plan_advanced` 使用「加塞／多库」双行水印
  - `AngleGridCard` 采用两字语义水印、分组内独立编号；Pro 徽标必须同时接实际订阅门控
- 2026-08-04（DR-052）— 练习首页恢复 pre-v27 逐卡多彩色板：
  - 保留语义单字水印、chip 与 v28 `BTContentGridCard` / 搜索栏 / 栏目头
  - 四分区同色阶替换为历史逐卡独立 RGB 渐变，统一收口到 `CoverPalette.PracticeMulticolor`
- 2026-08-04（DR-051）— 练习首页恢复 v27 单字水印图标：
  - 保留 v28 `BTContentGridCard` / 搜索栏 / 栏目头，只回退封面视觉
  - 几何微插图与真台预览恢复为渐变底 + 瞄/法/偏/旋/角/走/翻等语义单字
- 2026-08-04（DR-050）— 训练计划主题水印视觉重心下移：
  - 水印向下偏移基础字号 6%，list/hero 按各自基础字号同比缩放
  - 期号、字号、断行与卡片尺寸保持不变
- 2026-08-04（DR-049）— 训练计划主题水印缩小与四字双行：
  - 2/3 字单行缩为基础字号 60%/48%，避免抢占标题层级
  - 4 字主题固定按 2×2 双行显示，字号取 40%，保留原期号与安全区
- 2026-08-04（DR-048）— 训练计划封面改课程主题标签：
  - `BTPlanCover` 新增必填 `planId`，颜色与文字职责拆分
  - `PlanCoverLabel` 映射 11 套计划为入门/杆法/准度/控力/分离角/加塞/走位Ⅰ/走位Ⅱ/准度Ⅱ/特殊球/全能综合
  - 2–4 字分档缩放并保留水平安全区，禁止铺满或复制完整标题
- 2026-08-04（DR-047）— 训练计划封面恢复 v27 W2 前六色大字杂志卡：
  - 保留 v28 `BTContentGridCard` 与 `BTPlanCover.Mode` list/hero API
  - `CoverPalette.PlanStyle` 从 teal 单色阶恢复入门绿 / 初级蓝 / 进阶青 / 中级黑金 / 高级棕金 / 专家红
  - 文生图方案仅作比较，未纳入 App 资源
- 2026-08-04（DR-046）— 训练首页当日内容卡：
  - 白色摘要卡严格两行：首行栏目+计划+完成数，次行主题+周/天/时长；进度用不占行高的 2pt 底边线
  - 动作行复用 `BTBakedDrillTable(.fill)`，90×50 专用裁口只裁烘焙 PNG 透明留边，须完整保留六袋四库；首页小行卡不加底部暗角、不另启运行时场景
  - 删除图上序号；阶段色仅作小色点，阶段文字与组球数保持中性
- 2026-08-04（v28 · DR-045）— 三 Tab 表层语法与专业内容封面：
  - 新增 `BTContentGridCard` / `BTLibrarySearchBar` / `BTLibrarySectionHeader`
  - 新增 `PracticeCoverVisual` + `BTPracticeCover`（学几何 / 练打解真台）
  - `CoverPalette.PlanStyle` 独立计划色阶；`BTPlanCover.Mode` list/hero
  - 动作库球种进 Menu；完成/旧新版迁元信息行
- 2026-08-04（v27 W2 · DR-044）— 封面色板分区收敛：
  - `CoverPalette`（`typealias AngleCoverPalette`）：学绿 / 练金 / 打蓝青 / 解石墨 + `PlanStyle`；明暗同 RGB
  - Typography：`btCoverWatermark(size:)`；`CoverPalette.Glyph.opacity` = 0.20
  - `BTThumbnailFrame`：网格卡与 64×64 行卡同款相框（描边/暗角/圆角）
- 2026-08-04（v27 W1 · DR-043）— 浅色组件收口：
  - 新增 `BTFilterChip`；训练 / 动作库等级 / 球种三处收敛
  - `BTButtonStyle.goldFilled` 收编原 `DrillDetailView` 私有金色按钮
  - `BTLevelBadge(onDarkSurface:)` 覆层变体；`BTDrillGridCard` 左上角换用
- 2026-07-16（v7 W3 / G22 · DR-023）— 动效与设计 token 收编：
  - `BTMotion`：`springLayout` / `easeInOutFast` / `easeInOutChrome` / `easeInstant` / `easePress`（值=原字面量）；`springPanel` 消费点扫齐
  - `AngleCoverPalette`：练习首页封面渐变常量组（明暗同值）→ **v27 W2 并入 `CoverPalette`**
  - Typography：`btCoverWatermark` / `btHeroSymbol` / `btCTALabelRounded`
  - HUD：`metricSeparatorHeight=12` + `BTHudMetricSeparator`；`BTDailyLimitGate` 字号 token 化
  - 红线：新代码禁止新增字面量字号（D6）
- 2026-07-16（v7 W4 / G21）— 新增 `BTBallPaletteBar` 球库组件族：
  - `BTBallPaletteBar` / `BTBallPaletteToken` / `BTBallPaletteDragGhost` / `BTDecorativeBallPalette` / `BTReferenceBallPalette` / `BTBallPaletteDragBack`
  - D7 两档球径：紧凑 30 / 常规 36（默认）；拖拽死区统一 10；ghost 描边 success 2.5 / idle 1
  - 接入：Composer / Silu / PlanThree / Snooker / Extraction / SolverStageChrome / Batch 两页 / ShotSim / FreePlay；C14 装饰库 SceneAiming + AimPointScene
- 2026-05-26（DR-014）— 全局字体密度优化：
  - `btDisplay` 48→44、`btDisplaySmall` 36→30、`btLargeTitle` 34→32、`btChapterNumber` 32→26、`btTitle` 22→20、`btTitle2` 20→18、`btTitleMedium` 19→17、`btStatNumber` 28→24
  - 新增 `btSubheadlineSemibold`（15pt semibold）、`btFootnote14`（14pt）、`btMicro`（10pt）的文档化
  - 新增「使用原则」中四条避坑指引：避免 `btTitle2` 滥用列表卡片、避免 `btDisplaySmall` 用作卡片统计数字、避免 `btTitleMedium` 作强调正文、`.system(size:)` 保留场景定义


## 引导特例（DR-120，2026-09-08）
用户批准 A2 深色品牌引导：仅 OnboardingView 固定深色，使用 btIntroBackground / btIntroForeground / btIntroRule 色板及 btIntroTitle 内置 OFL Noto Serif SC 子集 QiuJiIntroSerif-Bold（Dynamic Type）。这不是通用页面新默认；五页图解与原生文字/按钮分离。

## DR-140 — 开球仪表透视选项（2026-09-12）

`BreakInstrumentsOverlay(runner:proxy:isPerspective:)` 的 `isPerspective` 默认 false，原2D宿主保持不变；自由击球standard入口3D时显式传true。透视仪表使用 `ShotPerspectiveLayout(sceneSize:)` 的视口坐标，不得拿2D球桌矩形定位；切视角自动关闭开球打点盘。`ShotPlayCamera` 切换只操作相机，开球方向读取runner.aimDir，忙碌与停稳不能重置瞄准视角或隐式确认交付。3D台面手势不绑定onAimNudged，瞄准交由刻度轮。

Changelog：2026-09-12，DR-140新增上述可选接口及两模式隔离契约。


## DR-142 — 观察菜单（2026-09-12）
`ShotObservationMenu(vm:identifierPrefix:)`是击球页共用观察入口，调用ShotPlayCamera的observeBall/observePocket/observeWholeTable；不可替换成业务选球或选袋。菜单标签44pt最小命中区，底部现有提示行中排列；开球使用原上沿相机区域。独立focus按钮保留原标识与直接返回瞄准行为。无有效球/袋时禁用对应项。标准/紧凑截图检查文字不换行、不挤压主要击球按钮。

Changelog：2026-09-12，DR-142新增ShotObservationMenu及其目标选择隔离契约。


## DR-143 — 台面辅助层（2026-09-12）
AngleTrainingScene.addLine/addDashedLine的placement默认spatial；仅table使用裁剪台面带状网格。可选layer默认route，TableAssistLayer依次为fill(5)、reference(10)、route(20)、aiming(30)。投影材料读取实体深度但不写深度，避免共面辅助线彼此遮挡碎裂；不可全局关闭深度测试。持久训练线替换几何时须同步材质深度策略与节点层级，保留虚线纹理/颜色。投影是显示副本，不改变物理坐标；假想球/球面点/杆轴保持空间含义。

Changelog：2026-09-12，DR-143新增台面辅助层与持久材质更新契约。

## DR-156 — 球房风格卡片（2026-09-12）
SettingsView的球房风格使用实际渲染预览图，不用概念图冒充；RoomStyle为④极简赛事/②温润木质/⑥当代东方，默认赛事，本地持久化；②沿用walnut持久值。整行Button声明contentShape，VoiceOver值为已选择/未选择。当前仅Debug消费，正式开放须同时启用实际渲染路径。切换只替换外围，不重建训练场景或重置球位/相机。

Changelog：2026-09-12，DR-156新增球房风格卡片与选择隔离约定。


## DR-194 — 球贴纸选择（2026-09-13）
设置页独立导航 BallStickerSettingsView，六款为 modern/minimal/american/badge/broadcast/vintage，默认modern，ballStickerStyle.v1本地持久化。使用实际Blender球网格预览；整卡contentShape，辅助功能声明名称与已选择/未选择。球号颜色关系与母球红点保持。AngleTrainingScene初始化选择当前款，AngleSceneView仅在风格变化时更新编号球底色，不重建场景、不重置姿态/球位/相机、不替换光照shader。测试Bundle内UV帧用于无光照贴图校验；实际页面另行验收。

Changelog：2026-09-13，DR-194，新增六款球贴纸与实时场景隔离契约。

### DR-200 — 球贴纸照片参照返工（2026-09-13）
球贴纸图稿采用文生图，生产只烘焙albedo；每个编号球两枚相同号码、中心方向相反。源背面UV不可盲用，SceneKit新UV图像V轴须显式换向并审图。只更新UV和编号球抛光外观，原位置/法线/面及母球保持。预览明确区分文生图目标、Blender渲染和App实际画面；功能通过不代表照片级验收。

## DR-209 — 外观组合选择（2026-09-13）
设置外观入口顺序为球房（Debug）/球桌/台呢/贴纸/球杆/颗星开关；三类场景选择页使用AppearanceCombinationPreview独立场景，共读当前四项偏好，只改被选择项。预览静止不持续渲染，不允许固定标准款PNG冒充当前搭配。入口整行命中，窄屏/大字号可回退两行，640pt内容上限。验证跨页继承、修改单项、重启与颗星开关，预览辅助功能值来自已安装材质。
Changelog：2026-09-13 / DR-209 / 外观分组与组合预览契约。

FL-064补充：独立物品预览加入外围环境时，必须校验正交图像平面四角均在房间内；仅相机中心在室内不足以排除近墙遮挡。保留取景比例，实际截图确认六袋与桌框可见。Changelog：2026-09-13 / FL-064。

DR-209 r2 / FL-064补充（2026-10-27）：房间尺寸或资产更新后，旧机位的边界证据必须重新核对当前BakedTrainingRoom及资产生成器，不能继续沿用旧房间范围。球桌/台呢预览按用户反馈收紧完整桌体取景；球房全景保持。采用真实SCNView的unprojectPoint校验视口四角，并检查原生六袋/桌框/桌腿；本轮参数与验证仅记在tasks/SETTINGS-APPEARANCE-20260913.md，不推广到训练相机。Changelog：DR-209 r2 / 当前房间边界复验。

DR-209取景补充：球房页showsRoomOverview=true，展示带壁灯、杆架及座椅的X侧墙；球桌/台呢用完整桌体取景。必须显式指定世界up与相机localFront以消除继承滚转。六项组按用户最终裁定下移至常规设置后、数据管理前。Changelog：2026-09-13 / 用户视角及顺序纠正。


### DR-240 — 3D打点浅横排（2026-09-13）
BTSpinPadCard与BTSpinPadOverlay新增usesCompactLayout=false；3D宿主启用后球盘与完整方向十字并排、读数及回中在下方，以缩短遮挡高度。2D默认布局保持。三消费者为开球仪表、自由击球与分离角。验收必须实看展开时母球，而不只验证按钮可点；标准/紧凑/iPad及相机姿态边界分别记录。此条为DR-240增量更新。

### DR-242 / FL-067 — 自由击球参考球库的母球例外
非每日清台自由击球的目标球球库保持只读；母球离场后，点击母球须能补回以执行自由球规则，摆位沿用VM现有防重叠与台面约束。3D隐藏球库时明确提示切2D补球。VM方法存在不代表页面可达，须实页点击验证。每日清台独立失败/继续规则不受此例外改变。
Changelog：2026-09-13 / DR-242 / 母球补回页面入口；FL-067证据边界。

### DR-243 — 自由击球顶栏警告优先（2026-09-13）
普通自由击球母球进袋警告占用瞄准数值胶囊位置，不叠加第四项挤压模式按钮与规则信息。警告解除后恢复瞄准信息。模式按钮和警告保持单行，必须在SE真实落袋/补回两状态审查；不以UI点击通过替代文本可读性。
Changelog：2026-09-13 / DR-243 / 落袋顶栏信息优先级。

### DR-246 / FL-068 — 详情静止球形不等待预测
DrillSceneController先从保存board摆球并建立homePositions，再异步计算预告。初始显示不调用会同步求解的DrillStaticPreview.apply；结果返回只在idle重绘，不能清正在播放的装饰或球杆朝向。测试除播放按钮/HUD还需在无异步挂起条件下验证球节点已显示，实页原图另验。
Changelog：2026-09-13 / DR-246 / FL-068 / 首屏与立即播放球形准备。

### DR-247 — 动作详情观察入口
DrillSceneController.setCameraMode/observeWholeTable只改变相机，stepLabel随播放杆变化；DrillSceneView独立44pt工具行提供2D/3D与全桌，不占台面手势。3D的透明回放控制面allowsHitTesting=false，场景onTableTapped唤出控制；观察不选球/袋。DrillStaticPreview.Options.adjustsTopDownCamera默认true，3D详情传false防迟到预览强切正交。真实拖动/捏合、杆末暂停往返和旧2D都需验收，不能用按钮值证明相机真正切换。
Changelog：2026-09-13 / DR-247 / 详情3D观看，实页验收中。

DR-247取景补充：CameraRig.observeWholeTable(yaw:nil)保留现有朝向；显式yaw在beginManualOrbit之后、拟合之前设置，避免首次接管覆盖。详情横幅用+π/2从长库观看并snapToTarget，以实际camera.convertVector验证屏幕右为+X；仅赋值targetYaw再调用旧入口曾被覆盖，必须看实际相机及原图。

### DR-248 — 试打页3D消费
Composer的试打变体提供2D/3D入口，复用ShotPlayCamera与观察菜单；3D台面不绑定onAimNudged/onTableTapped瞄准、不提供draggableBallNodes，摆球仍回2D。ShotPerspectiveLayout定位仪表/动作/轮和重摆；底部观察行替代球库；只读序列打点保持isReadOnly，不能因紧凑布局恢复写入。模式切换、杆末暂停/重播与切自由恢复tryoutBoard分别验证。
Changelog：2026-09-13 / DR-248 / 试打3D接入，验收中。

DR-248只读布局补充：BTSpinPadCard在usesCompactLayout且isReadOnly时使用内容本征宽度，可编辑紧凑双列与2D固定宽度保持原契约。实页须检查spinPad.card边界不覆盖动作列，截图在展开过渡后取证。Changelog：2026-09-13 / DR-248 / 只读紧凑卡宽度修复，验收中。

### DR-249 — 全桌拟合意图与实际布局
CameraRig全桌观察须跟随AngleSceneView实际viewport变化，不能把切换回调中旧2D视口当最终3D尺寸。只有全桌观察意图自动重拟合；手动手势、指定球袋观察和预设瞄准退出该意图。PerspectiveState保存恢复该意图。验证须包含底栏高度变化后的实页投影，以及手动姿态不被resize抢回。Changelog：2026-09-13 / DR-249 / 全桌视口更新，验收中。

### DR-250 — 3D序列只读参数行
试打3D序列把打点图、力度名/速度数值放入顶部模式行，使用当前杆vm参数；暂停才可展开只读打点。移除3D序列侧边不可编辑的长力度尺，以免遮挡袋口；普通击球和2D序列仪表不变。实际控件边界应处于场景上方，跨尺寸原图与暂停重播流程须复验。Changelog：2026-09-13 / DR-250 / 参数行避让，验收中。

### DR-251 — 重打的球形与视角恢复
非录制replayCurrent将本杆lastPlaybackContext里的击球前PerspectiveState与球形一起恢复。AngleTrainingScene.capturePerspectiveView在3D取当前状态，在2D取已保存3D状态；restorePerspectiveView在3D立即落实，在2D保留至下一次切换。无已有3D状态时，仅当前3D使用本杆记录aimDirection重新瞄准。验收不能只看击球按钮恢复，须检查母球及杆头回到可用视角。录制多级撤回的历史视角另验。Changelog：2026-09-13 / DR-251 / 非录制重打取景，验收中。

### DR-252 — 3D教学导出杆号（2026-09-13）
SequenceVideoExporter.Options.showSequenceProgress默认false，teachingVideo3D/Hi为true；仅showShotHUD开启时追加按宽度缩放的44px@720杆号行，放在台面外且不缩小原打点/力度条。观察帧显示杆号与观察球形，执行/收尾保留杆号，无可行解明确说明。outputSize必须包含新行，原2D/GIF/card尺寸不变。

### DR-254 — 3D瞄准点提交点击区（2026-09-13）
AimPointSceneTrainingView浮动提交使用BTTextActionButton(height:44)，保留默认56pt宽；该页不沿用共享按钮默认30pt高度。换题验收须等待提交先消失再重新出现，且查看新题球形原图；仅按钮出现不能证明自动换题与母球可见性。

### DR-255 — BTSceneObservationMenu（2026-09-13）
- API：`scene: AngleTrainingScene`、`targetNode: SCNNode?`、`pocketIndex: Int`、`identifierPrefix: String`、`onReturnToAim: () -> Void`。仅相机观察；固定题目的训练页复用，不改变选球/袋口与作答。
- 内容：全桌/母球/目标球/目标袋/回到瞄准，隐藏球或无效袋索引禁用对应项。页面按作答阶段禁用整个菜单。
- 既有页内状态栏右端承载44pt菜单标签，不新增行高；工具栏原生适配36pt、frame与HStack包装均无效，已撤回。实际尺寸、下缘点击、题内禁用和原图均须验证，不能由frame源码或下缘点击成功推定尺寸通过。r4标准机两页三题及原图通过，其他尺寸待验。
- Changelog：2026-09-13 / DR-255 / 训练观察菜单API。

### DR-256 — Composer与试打共用3D入口（2026-09-13）
- PositionPlayComposerView两变体均显示cameraToggle；cameraIdentifierPrefix=sourceDrill非nil时tryout，否则composer，用于cameraMode/观察/focus。旧试打标识保持兼容。
- 3D观察采用既有ShotPlayCamera与透视布局；球库/摆球仍2D，切换不创建新VM或序列。页面当前无录制按钮/目标区编辑入口，不把模型API误认为已暴露产品功能。
- Changelog：2026-09-13 / DR-256 / 自由走位正式启用共用3D观看，紧凑机实页往返与实际录制草稿模型不变量已验，其他范围待验。

### DR-257 — 球库拖回终点（2026-09-13）
AngleSceneView.onDragEndedAt提供手指松开时的SCNView本地pt坐标，供BTBallPaletteDragBack转换至页面命名坐标后命中。台面精细摆放的指球间距只用于onDragMoved，不能用于外部球库接收判定，否则52pt死区及抓取偏移会侵蚀有效区域。验收必须包含实际移除反馈与具体球号原图，按钮/导航成功不能证明球已移回。Changelog：2026-09-13 / DR-257 / 统一外部放下坐标，复验中。

### DR-258 — 空桌角度结果（2026-09-13）
PositionPlayViewModel.clearTable清空cutAngleDeg，结果胶囊显示—°；清空轨迹节点不能替代清空学员可见读数。实际清空→3D/2D→重来流程须核对空桌无旧角度。Changelog：2026-09-13 / DR-258 / 空桌角度清理，验收中。

### DR-259 — 思路页规划与观察（2026-09-13）
SiluTrainerView.silu.cameraMode切换复用Scene相机保存恢复，首次3D取全桌。3D禁用顶部绘制工具、移除SolveConstraintDrawingOverlay命中和球体拖动，但不能清空activeTool/约束以实现手势隔离；透视侧栏走ShotPerspectiveLayout。2D回切恢复编辑与球库。Changelog：2026-09-13 / DR-259 / 首页面候选，完整W13待验。

### DR-261 — 规划页观察菜单可用性（2026-09-13）
BTSceneObservationMenu增加canReturnToAim: Bool = true，false时禁用回到瞄准。规划页必须取当前有效解已生成的杆向，不能以母球至目标球直线替代。Silu底栏接入，播放时禁用菜单，无完整解时仍可观察全桌/可见球/有效目标袋。
Changelog：2026-09-13 / DR-261 / 观察菜单API增量v2。

### DR-263 — 无目标袋的观察菜单（2026-09-13）
BTSceneObservationMenu.pocketIndex为Int?；nil表示本页没有目标袋功能，省略该项，负数仍表示有该能力但未选择而禁用。SnookerTacticsView只选中八防守目标球，不引入目标袋或落区编辑；3D观察以当前完整解杆向返回瞄准。
Changelog：2026-09-13 / DR-263 / 观察菜单API增量v3。

- DR-262补充（2026-09-13）：W13三页3D打点面板复用FreePlay现有usesCompactLayout，宽度取stage扣两侧Spacing.lg，底距Spacing.sm；2D使用原布局。PlanThree非开球3D底栏按现有角色行48pt+观察行topRowHeight分配，恢复台面空间。Silu的3D点球/点袋入口与另两页统一禁用，2D回切保留编辑状态。构建已通过，紧凑机实页复验中；状态文案与完整W13尚未验收。

- 2026-09-13 / DR-264：规划页开球为临时场景。取消保留VM角色/目标/约束/当前解/工具并恢复球位和视角；完成才载入新球形。保留工具时须以!isBreakMode关闭绘制覆盖层。两页状态测试通过，实页验证随W13记录。

### DR-265 — 线条文字朝向（2026-09-13，行为增量v1）
AngleTrainingScene显示的inline线标签在3D使用与角度数字相同的全轴billboard，锚点保持在线段旁；2D恢复创建时平面yaw。不得将固定俯视的正反向规则直接用于任意观察相机。新建/重建标签与模式切换均应用朝向，清理重建前的标签引用。

### DR-266 — 每日清台终态（2026-09-13，行为增量v1）
FreePlayView每日清台完成/失败状态禁止继续击球与编辑，隐藏击球工具，保留观察和显式再开局入口。重新进入只有完成汇总的记录时，清除初始化示例球形；不能把示例当作用户完成后的球形。

### DR-267 — 开球交付与观察权（2026-09-13，行为增量v1）
监听可选breakRunner.seed时，nil表示交付/销毁，不是新球架，不触发focus。每日自动开球初始使用全桌观察；手动开球使用现有瞄准构图。交付后保留已有观察角度。

### DR-269 — 每日清台开球操作（2026-09-13，API增量v1）
BreakControlBar.showsCancel默认true。每日清台确认重开已放弃旧局，传false避免恢复旧桌面但控制器仍待开球；普通自由击球及规划页保持默认。页面返回仍保存草稿，下次进入恢复待开球。

- DR-269 API增量v2：onRerack可选回调默认nil，nil仍调用runner.reRack。每日清台必须经dailyController.confirmRerack同步草稿seed与球架seed，避免交付被旧seed守卫拒绝。

- DR-269修正：controller重开回调必须真正替换runner；startBreakFlow在runner非nil时拒绝启动。每日host先cancelBreakFlow再start，不能仅验证重启后的新seed，需要不重启实际交付与再次恢复。

### DR-270 — SceneKit视图销毁（2026-09-13，生命周期增量v1）
AngleSceneView.dismantleUIView须停止displayLink与isPlaying，并解除pointOfView/scene引用；仅view/controller离开作用域不保证渲染场景释放。用实际场景三次创建播放/销毁的weak引用检查验证；场景释放不等于GPU缓存峰值验收。

### DR-271 — 每日清台大字号结算（2026-09-13，布局增量v1）
辅助功能字号时结算摘要与按钮纵排，底栏通过ScaledMetric为动态按钮预留高度；标准字号保持原横排。按钮AX可点不代表文字完整，必须查看最大字号原图，不能靠限制字号掩盖截断。

### DR-272 — 瞄准尺VoiceOver（2026-09-13，交互增量v1）
BTAimWheel增减使用页面当前degreesPerPoint，回调生命周期true→nudge→false，disabled时不执行。使用处原allowsHitTesting可编辑边界须同步disabled，避免无障碍绕过触摸禁用；训练题按phase隐藏保持。构建不等于真机VoiceOver验收。

### DR-273 — 比分胶囊按可用宽度布局
FreePlayView.gamePill宽时横排比分与当前玩家，窄时用ViewThatFits纵排两行，保持完整规则文本和字号。以固定顶栏中实页截图验证不截断、不越界，不能仅验证AX标签完整；dailyStatusPill不共用本布局。
Changelog：2026-09-13 / DR-273 / 比分胶囊自适应候选。

### DR-309 — 共享 2D/3D 拖球（2026-09-15）
按用户裁定，所有可摆球页面通过 AngleSceneView 的同一套拖动入口支持 3D：起手命中可移动球则拖球，空白处拖动仍控制相机，双指缩放保持。页面只负责可编辑球集合和落点规则，不再以 is3D 清空集合。此条覆盖 DR-259/262 等历史“3D 禁止拖球”的约定；3D 绘制工具仍挂起，回切 2D 保留工具及约束。
自由击球/每日清台仅移动母球，开球仅移动开球区母球；回放、结算与试打序列只读，固定题目不开放改摆。隐藏球库不接收拖回删除。共享抓取选择最近可见球，遮挡球不可穿透抓取，拖球期间暂停相机更新，取消/失败/销毁须结束拖动且不执行外部投放。
Changelog：2026-09-15 / DR-309 / 共用拖球交互，验证记录见 tasks/ui-reviews/UR-20260915-shared-3d-drag.md。

DR-309 追加（用户触摸容错要求）：球心周围48pt为共享抓取容错区；点选/拖过的可移动球保持优先，近邻区域起手继续拖该球，直接命中另一颗球优先切换，点/拖空白处解除优先；单次抓取后直到松手均不切换对象。遮挡/隐藏/只读不因容错放开。


### DR-310 — 每日清台等画质预览复用
AngleTrainingScene.setFreeAimPreviewLine(nil)/setIdealObjectLine(nil)移除可见节点但可保留私有缓存；非nil仅在几何输入改变时重建裁剪mesh，节点/材质复用。setupTable必须使几何key失效，hideAllVisualization同时清两层。普通SwiftUI同状态发布不能无条件延长渲染窗口；实际手势、动作、播放和相机过渡照常唤醒，不改既有活动FPS。
Changelog：2026-09-21 / DR-310 / 预览节点及刷新工作量契约。

### DR-311 — 接触球影参数提交契约
MobileContactOcclusion 默认将四球矩阵合并为具名 Metal struct，以不可变 NSData 一次绑定。保持 SIMD 字节排列、同帧 presentation 更新、零变化不提交。不得用在途可变缓冲覆写或降低采样替代。旧分组模式仅为诊断参考；调用次数降幅不等于整页 CPU/GPU 降幅。六姿态跨 iOS17/26 像素等价、动态帧及计数回归见 DAILY-CLEARANCE-RENDER-FOLLOWUP-20260921.md。
Changelog：2026-09-21 / DR-311 / 等画质合并提交。


### DR-312 — 静止显示回调与失效唤醒
AngleSceneView在显式静止、无动作/过渡/阻尼时暂停CADisplayLink；手势/内容/视口和SceneKit重绘失效唤醒，FrameDelegate跨线程合并通知。不能只暂停而遗漏直接SCNAction、布局变化或销毁清理；nil活动状态旧调用方仍连续更新。静止HUD在状态切换更新，不靠轮询。活动FPS/着色/物理不变；回调归零不等于GPU或温升已改善。
Changelog：2026-09-21 / DR-312 / 事件驱动休眠与唤醒契约。


### DR-313 — 平衡采样候选契约
MobileReferenceLighting.SamplingProfile保留reference，提供reducedShadows/reducedReflections/balanced。阴影近区8×4→4×4、反射64→32同时改分布和归一化分母；默认/Release原版，Debug以-balancedRendering预览。不得因采样减半声称GPU减半，也不得把Fair→Serious漂移样本用于收益验收；新分项测试严格Nominal预飞和段间冷却，严重热状态停止。
Changelog：2026-09-21 / DR-313 / 允许画质取舍后的显式候选。

### DR-314 — 专用渲染候选与资源生命周期
Debug以-specializedRendering A/R/S/RS选择原版/预积分反射/解析条带球影/组合，普通启动与Release仍A直到真机验收。R必须完整退出64样本循环，预过滤按probe一次生成，LUT/pipeline按device共享；房间切换重绑对应资源，台呢颜色走uniform，失败恢复原shader。S分离未遮挡照度、材质高光与球影，同帧读取presentation参数，保留原接触AO。-renderProfileProbe仅用于UI验证实际材质/调度，性能段不启用；原生分辨率/MSAA4/活动60fps保持。数值/截图/模拟器不能替代真机GPU与持续温升证据。
Changelog：2026-09-21 / DR-314 / 候选接口v1与B7默认发布门槛。


### DR-316 — 每日清台设置入口（2026-09-23）

仅每日清台将瞄准模式（进袋/自由）、轨迹显示（全部/双球/瞄准线）收进右上角菜单第一层的击球设置。HUD在玩法后显示只读模式；不改变普通自由击球及其他击打页。沿用toggleAimMode保留杆向，轨迹沿用共享偏好并触发recompute；播放/开球/结算禁用。菜单标题避免重复“轨迹”导致窄屏换行。Changelog：DR-316，页面入口契约v1。

### DR-317 — 每日清台横屏2D（2026-09-23）

覆盖DR-316的2D布局：每日清台进入时通过scene-local方向控制切横屏，退出/3D回竖屏；普通页面维持原方向。顶部44pt操作行，16球直径最高24pt、间隔2pt、整组居中贴上库边；左24pt瞄准轮，右32pt力度区，中央球桌按现有横屏相机适配。2D隐藏计时/玩法/杆数HUD，轨迹/模式留菜单；开球/重打/回放/击球恢复顶部常驻。力度拖动停稳180ms求解，松手消费最新代次且只击打一杆，拖出/离页/后台/新意图取消。共享力度组件回调为opt-in，3D不接松手击球。


### DR-318 — 每日2D紧凑布局（2026-09-23）
仅调整布局，用户明确未授权改变配色。短瞄准尺与短力度区，两侧44pt触摸宽、28pt视觉宽；球库最高20pt/2pt间隔贴库边，开球顶部，重打/回放左下、击球右下，松手击球是文本提示。台呢与桌框继续跟随原用户偏好，背景保持黑色；已撤回本轮误加的场景颜色覆盖。BTAimWheel.visibleWidth、BTShotInstrumentColumn.usesCompactAppearance均为opt-in；默认消费者不改，力度原渐变、读数与指示色保持。Changelog：DR-318，紧凑布局与窄视觉宽触摸契约。


### DR-319 — 每日2D球库尺寸与操作分组（2026-09-23）
参考图仅用于布局：球库球径最高32pt，16球单行、面间4pt、纵向命中44pt；窄屏按实际可用宽度收缩，胶囊底板下缘距离上库边2pt。重打/回放等操作加轻薄圆角底板；每日紧凑力度尺显示4pt白色手柄，原渐变及读数色保留。用户明确本轮不新增拖动、不改每日清台球形和成绩逻辑；点选仍只定位桌上球。3D及其他消费者保持原样。Changelog：DR-319，布局增量。


### DR-320 — 参考图整体布局与适度球径（2026-09-23）
覆盖DR-319的大球径和中间两行顶栏试稿：每日2D恢复44pt单行顶栏，球径最高24pt、球面间4pt，球库中心与球桌中心一致并贴库。标准宽度左页名/右2D·3D切换；窄屏先省页名并收紧切换，不增加顶栏行数。左右52pt操作区；左侧微调、开球/重打/回放，右侧击球点、完整力度面板、52pt主击球按钮。BTShotInstrumentColumn仅usesCompactAppearance启用圆形打点底板、击球点标签与力度面板；其他调用保留旧外观。每日清台球形、计分、选球逻辑不变，不新增球库拖动；3D不改。


### DR-321 — 每日2D尺子样式统一（2026-09-23）
BTAimWheel新增usesCompactAppearance=false；每日启用后直接使用HUDStyle.panelBackground，不再将黑色glassTint叠在页面底板上压暗。紧凑力度尺移除宽外壳，读数在尺子上方，保留原纵向几何；两尺同为28pt可见宽、12pt圆角、同底色与hairline描边、共享长短刻度色及线宽。力度标签与微调/击球点统一btMicro/btTextSecondary。其他消费者默认不变；球桌/顶栏/球库/每日逻辑与3D不变。


### DR-322 — 两尺同外壳与开球结束选择（2026-09-23）
按用户追加要求覆盖DR-321去外壳方案：每日2D两尺均为40pt外壳/28pt内尺，同面板底色与描边。自动开球成功交付或手动开球停稳后，居中仅显示“重新开球 / 完成”两个按钮，无标题和说明：重新开球沿用dailyController.confirmRerack，完成沿用runner.confirmSettled（自动已交付时只关闭提示）。保持自动异常重试、每日计分和3D原操作；手动停稳后从3D回2D时补显示选择，移除底部重复完成入口。界面弹窗从大型pageBody拆出，避免Swift类型检查超时。


### DR-322 r2 — 每日清台开球停稳直接继续（2026-10-04）

用户取消开球后自动弹出的“重新开球 / 完成”。每日开球仍由玩家主动击球，停稳后通过既有 autoDeliverOnSettle 直接交付散局、计分与规则裁决；2D/3D 不再出现通用开球完成选择或切视图补弹。主动点击开球按钮仍显示“重新开球 / 继续击球”，开球犯规的规则处置选择独立保留。普通自由击球及编排页手动完成契约不变。

### DR-323 — 每日清台3D横屏共用布局（2026-09-23）
按用户新授权，覆盖DR-317至322的“3D不改”限制，仅每日清台3D接入同一横屏壳。2D/3D往返不旋转，退出回竖屏；顶部球库/视图切换、左右仪表及开球双选项共用，3D球库固定在顶栏不随相机投影偏移。3D旋转/缩放/母球拖动走原AngleSceneView，菜单保留观察全桌/球/袋与回到瞄准。2D仅按原规则取景；普通自由击球不改。隐藏常驻统计，但每日清台状态通过landscape的无障碍label/value提供，测试从此读取杆数并验证跨模式保留。

DR-323取景补充：首次进入每日3D与开球全桌观察用既有长库侧全桌拟合（yaw=π/2），以后切换保留保存视角。ShotObservationMenu.overviewYaw默认nil沿用旧行为，仅每日3D传π/2；回到瞄准仍复用原相机路径。

### DR-324 — 每日清台3D操作驱动取景（2026-09-23）
- 仅每日清台3D：点击在桌目标球沿母球至该球方向观察；点击母球沿现有杆向进入较低姿态（既有姿态梯度0.25），目标观察维持默认0.5。点击不调用selectTarget、不改杆向/袋口/规则。
- 移除该页更多菜单中的视角选择；旋转/缩放与普通参数变化保持手动视角，显式点球才重新取景。击球、结果或开球期间不执行点球观察。
- CameraRig.enterAiming新增默认0.5的entryZoom参数，其余调用不变；本轮先落地三个核心行为，动态击球跟镜尚未新增。

### DR-325 — 每日清台正式场景配置
覆盖DR-314仅每日页的全局默认A约定：每日正常入口在setupScene前调用configureDailyClearanceRendering，启用R/原球影/PBR台呢、曝光-0.1、较窄镜头与匹配后退。其他消费者仍默认A；S与constant台呢仍为显式Debug实验，不自动随R启用。配置变化后性能/持续温升重新验，不能沿用旧RS组合结果。
Changelog：2026-09-23 / DR-325 / 用户授权有效修改落成每日默认。

### DR-326 — 每日清台统一HUD与显式击球（2026-09-24）
用户授权执行交互与规则v2全部批次。W1：2D/3D顶栏统一40pt可见高度、玩法固定居中球库，3D场景铺满HUD背后；方向/力度读数移入框内底部，方向尺按行程节流触感，开球使用带球三角。普通击球与手动开球力度松手仅刷新预览，移除求解迟到自动出杆及力度条辅助功能击球入口；显式击球按钮保留。默认瞄准特写关闭，保留用户已存偏好。开球选择用高对比双按钮“重新开球/继续击球”；运行中重开的事务安全待W7。
验证：W1 build通过；4项DailyPowerReleaseTests通过，常规屏HUD/实际按键击球2项、小屏五玩法HUD1项；W2/standard补验实际手动开球1项及4项力度回归通过。证据build/daily-clearance-interaction-v2/W1与W2/standard。已目视常规/小屏双模式；真机触感与持续性能未验收。共享其它页面逐项接入属于W8。

### DR-327 — 规则候选与临时自由瞄准（2026-09-24）
每日清台移除3D点球inspect提前返回，2D/3D经相同合法目标校验后调用selectTarget。非法点球保留目标/袋口/力度/打点，给出全色/花色/黑8或最低号提示。VM提供legalAimTargets，空集合表示没有合法目标；自动选球只从合法集合取。usesAutomaticPocketFallback显式接入每日：默认偏好进袋，最近可直进袋优先，无解临时自由；合法换球/下一杆重评恢复，显式自由偏好保留。方向尺进入本杆临时自由；显式不可直进袋口拒绝并提示。异步仍用predictGeneration丢弃旧结果。
新增BTRuleNoticeCenter：终局/裁决/选球/模式优先级，旧计时器不会清掉新消息，VoiceOver播报。其它消费者在W8按能力迁移。W4再接正式选球后的镜头，W5至W7再接双方规则及杆末结构化提示。
验证：4项DailyAimSelectionTests与1项RuleNoticeTests通过（W2/ipad/test.log中的独立单元部分）；常规屏真实2D/3D选合法/非法球UI通过，截图可见假想球、轨迹、袋口及全色提示（W3/standard-r2）。首轮UI失败因为诊断坐标仅3D开放，改为DEBUG双模式只读投影后通过；不是生产选球失败。W3主要行为完成，完整规则矩阵随W5至W7收口。

### DR-328 — 库边玩家视角与统一打点盘（2026-09-24）

每日清台采用共享CameraRig玩家视角：沿杆反向射线落在外库后，俯身/站立眼高分别为台面上0.16m/0.84m，默认过渡0.95s；减少动态效果用0.1s。光学放大下限18度，缩小止于该预设初始FOV（第一42度、第三48度；全桌按配置初始值），不再无限拉远。手势接管取消旧过渡。打点盘方向键44pt十字分布，交互红点半径减半，只读真实比例保持；底边按内库投影，投影不可用时走安全回退。9项相机/布局单测通过；常规/小屏/iPad基础双模式打点盘通过。全部调用方按W8能力审计接入，动态机位联验未完成前不标整批通过。

### DR-329 — 共享交互仪表与镜头能力接入（2026-09-24）
交互BTAimWheel默认滑动行程触感并在外框底部显示“方向”；BTShotInstrumentColumn默认紧凑外框，底部“力度/数值”，只读演示保持原读数和尺寸。ShotPlayerCameraButtons接受CameraRig与动作，VM无关；求解器通过当前已求得的方向显式接入，不改变求解目标。CueStroke增加默认关闭的switchesPlayerCameraOnContact，普通击球显式开启；开球、回放、序列和导出保持默认关闭，防止镜头政策串到视频。BTProjectedSpinPadOverlay采用场景局部可见投影，独立全屏每日HUD采用窗口投影。真源v2 W8能力表；W8-shared 9单测+2UI通过，10页面初次双模式控件测试通过，但FL-086截图问题修复后仍需复验，不记视觉全通过。

### DR-330 — 中性反馈表面与每日提示分层（2026-09-25）

统一BTNoticeContent（深色表面、白字、语义小图标）、BTDecisionPanel与BTDecisionActionStyle；每日状态不因轻提示消失，弹窗/打点盘展开时隐藏非必要消息，结束只显示结果。常规继续击球不重复Toast，计算状态放入击球控件。文案保留首碰、组合9、换手、自由球范围及重置等必要信息，不截断规则原因。FL-090更正：独立信息行缩小球桌，违反用户最大化要求，已撤销；状态/提示必须overlay，不能改变球桌尺寸；规范真源docs/design/feedback/提示与弹窗规范.md，截图审查与功能测试分别记录。

已应用至：.cursor/skills/swiftui-design-system/SKILL.md、tasks/UI-IMPLEMENTATION-SPEC.md（DR-330）。每日清台三尺寸定向截图/录屏审查及最终规则、交互测试完成，详见tasks/ui-reviews/UR-20260925-提示与弹窗体系.md；结果操作亦复用共享按钮。不宣称全项目独立弹窗、消息生命周期或完整辅助功能已迁移/验收。


### DR-331 — 每日相机契约（2026-09-25）
每日相机通过usesShotAwareCamera显式启用；共享页面与视频保持原预设。人称眼位读取实际杆姿，镜头视野按真实SCNView宽高约束水平角。观察中心仅由明确操作改变；运杆不带头、手动观察不被重算抢占。新增相机入口必须沿用同一镜头策略，并验证抬杆实页截图、中心保持和2D/3D往返。 每日独立三键从上至下为全局、观察、第一人称；第一人称使用朝左的低头架杆实心人物剪影（后肘抬起，避免折线火柴人），全局高亮绑定实际全桌构图状态，更多菜单不重复入口。


### DR-333 — 每日打点盘按2D内框统一几何（2026-09-25）
用户二次裁定：缩小且固定大小，大屏底对齐。仅每日清台启用BTSpinPadOverlay/BTSpinPadCard.usesFixedLayout；白盘160pt、背景264×264pt，四向键44pt，读数/回中分置下方向键两侧。两模式共用ShotTableLayout.landscapePlayingRect计算2D台面内框下沿，面板水平居中、底边贴齐；iPad不拉伸。默认false保持其他页面。覆盖首稿上下填满内框及DR-328每日随当前相机投影定位的约定；球桌取景本身不变。用户追加力度条固定长度：BTShotInstrumentColumn.fixedPowerBarHeight可选值，仅每日传144pt滑动区高度，移除宿主随屏高拉伸的仪表高度；力度范围/映射/拖动逻辑保持。
Changelog：2026-09-25，DR-333，新增usesFixedLayout，每日双模式固定尺寸、2D内框底对齐。
- 验证：8布局单元通过；最终常规手机/iPad/SE三项双模式UI及SE力度拖动1项通过，三尺寸原图已审；gate/diff/doc-size通过。一次短按连发与旧状态文案测试失败已留证，详情见`tasks/ui-reviews/UR-20260925-每日打点盘.md`。未真机验收。

### DR-332 — 球库状态与场景轻量反馈（2026-09-25）
用户最新确认覆盖DR-330每日场景契约：球库按玩法分区、固定球位，合法剩余球淡绿背景，当前瞄准细圈，已进袋暗显；取消常驻球组文字。HUDStyle.accent复用btOverviewDays深色淡绿，工具按钮轻透明底且始终有细框；无框文字提示/决策/结果位于上中袋下方，不增占位行、不缩球桌。BTNoticeContent.textOnly为显式场景入口；BTSceneDecisionActionStyle紧凑44pt点击区域无外层面板。普通页面提示保留原组件。详见docs/design/feedback/提示与弹窗规范.md修订节，验证状态以本轮报告为准。

2026-09-25 用户进一步澄清：需要用户选择的决策（重新开球/完成、局中重开、犯规处理）保持屏幕正中；仅普通文字提示和结果说明位于上中袋下方。按钮透明底细框，无外层大面板。此条覆盖此前将决策一起上移的理解。

最终位置口径：所有带操作选项的信息，包括清台结果＋再来一局、失败结果＋重新开球，统一屏幕正中；仅无操作临时提示放上中袋下方。2D/3D共用同一个中心覆盖层及组件，禁止分开定位。

### DR-334 · 角度训练操作试适配（2026-09-26）

SceneAimingView两个固定维度入口均自动横屏、退出恢复竖屏。顶部44pt完整单排参考球库（母球与1–15号，目标球高亮）；左侧52pt视角列；右侧96pt题目/结果、辅助和52pt淡绿圆形主操作列。2D横向全桌，袋口方位按横向取景映射；3D称高亮角袋/中袋。NumericKeypadHUD.usesSceneStyle默认false，仅两页启用深色右侧浮层及44pt按键，stage不随输入/反馈缩放；键盘允许局部遮挡。3D复用每日全局/观察/第一人称按钮和玩家眼位/横屏视野约束，切题沿用所选模式，回到瞄准进入第一人称，输入/结果禁用切换。不迁移每日规则或共享渲染循环。验收见UR-20260926-angle-training-trial。


### DR-335 — 每日清台球库按目标球居中（2026-09-28）

每日2D/3D共用单行44pt顶栏：母球独立放在左侧，右侧保留同宽透明布局空间；目标球行以球桌区域中线居中。中八按1–7｜8｜9–15对称，8号对齐2D中袋；追分9/6/5/4球按玩法固定目标球集合居中，偶数球以中间两球的间隙为中心，不套用黑8锚点。已进袋暗显且保留原位置，合法高亮/点选/禁用逻辑不变。左右操作列共用60pt宽度，击球按钮60pt并居中于力度仪表下方的剩余区域，与2D舞台隔开；顶栏不增高；球径先按安全区宽度确定（740pt及以上30pt、窄屏25pt），再扩展球库布局容器容纳母球镜像占位，不能用占位反向压缩球径。3D球库固定在HUD中线，不跟随观察相机中的袋口投影。

球库两端合法高亮使用16pt圆角，内侧仍4pt；44pt点按区域不裁切。右上视角/更多按钮组尾部对齐，并按右侧安全区余量整体右移最多24pt；球库标准屏放大至30pt球径，窄屏25pt，顶栏翼宽随球库真实宽度调整；每日清台标题以-12pt间距利用返回按钮的空白，保留44pt点击框；标准屏左移12pt、窄屏左移2pt，均下移3pt；标题胶囊高34pt且贴合内容，不覆盖整段翼宽。FPS位于2D/3D按钮下方、打点盘左侧，每日页采用10pt低对比度纯文字读数，无胶囊底色（静止时显示“静止”）；其他场景保留原位置和样式。

每日页两侧仪表改为顶部开球/击球点对应，中部方向条/力度条均固定144pt并上下端点对齐。3D三种观察按钮移至力度条右侧的独立一列并围绕刻度区居中；右侧安全区不足48pt时左右对称内收补足空间，2D/3D仪表位置一致且舞台中线不变。小屏底部重打/回放并排以保留固定刻度高度，标准屏仍竖排。

Changelog：2026-09-28 / DR-335 / 仅每日清台布局调整，覆盖DR-332整排含母球居中的旧口径。

### DR-336 — 瞄准与力度按滑速连续微调（2026-09-28）

共享BTAimWheel与BTShotInstrumentColumn按近期竖向位移/事件时间计算速度倍率，首版0.1～1；24pt/s以下精细、220pt/s以上正常，平滑升速80ms/降速25ms，事件间隔≥180ms按精细重启。只积累新增位移，无惯性；瞄准球距基础增益仍在起手锁定，覆盖旧“单次拖动内总增益不变”约定。四个瞄准消费入口接收非零有限微量，避免旧1e-4°过滤吞掉慢滑。

力度拖动连续写回，不再按step=0.1吸附；step仅用于绘制/粗调触感，新增accessibilityStep默认0.01；可编辑读数/AX显示两位小数，只读演示保留一位。沿用原力度曲线和0.6基础阻尼。每段钳制到边界，反向立即响应；仅到达边界震一次，离边超过1%行程才重新武装。粗调触感随倍率淡入、间隔至少100ms，微调静音，不对进入微调或松手震动；触感与数值提交独立。禁用/只读/取消/离页/后台清理手势状态。

Changelog：2026-09-28 / DR-336 / 共享调节行为v1；参数为待真机调校初值，测试与视觉证据见tasks/ui-reviews/UR-20260928-adaptive-controls.md。


### DR-337 — 全局视角C档与相机图标（2026-09-28）

用户选择global-camera-compare-20260928/r4的C档：CameraRig.observeWholeTable在按当前视口/方向拟合的距离上乘1.18；既有45°俯角、镜头FOV和朝向策略保持，pivot为桌心球心高度(0,surfaceY+R,0)。水平旋转沿用围绕该pivot的轨道，距离/高度/FOV不变；不强制在每个旋转方向自动缩小适配。2D拟合margin及玩家第一/第三人称预设不调整。r4已确认预览保持冻结，出图夹具反除正式倍率以保留旧基准，避免重复乘1.18。

ShotPlayerCameraButtons的全局图标改为斜向下看的眼睛配短视线箭头，观察图标改为figure.stand，第一人称继续原俯身架杆剪影。三键顺序、44pt点击区域、选中态、无障碍标签及业务动作保持。覆盖共用三键的每日清台与角度训练；原双键分支的站立图标保持。

Changelog：2026-09-28 / DR-337 / 用户确认C档并要求图标直观化；验证见tasks/ui-reviews/UR-20260928-global-camera-icons.md。


DR-337图标二次调整（2026-09-28，用户追加）：全局改用普通SF Symbol eye（btHeadline），移除斜眼及箭头；观察figure.stand从17pt放大到24pt semibold，44pt按钮区域不变，双键和三键共用观察图标尺寸。第一人称剪影与C档摄像头参数保持。此条覆盖本节前述斜眼方案。

### DR-336 r2 — 精调触感与局部刻度（2026-09-28，用户追加）

覆盖首版“微调静音”：慢滑仍提供轻反馈，倍率0.1时强度0.22、粗调渐增至0.4；精细触感间隔为粗调十分之一，100ms限频与相对行程回差保持。刻度精度改变时重设反馈起点，禁止因缩放或停手产生触感，不按触感档位量化数值。

ShotPrecisionScale以增益<0.22持续120ms进入精细、>0.55持续120ms退出；中间区/停顿/松手保持原精度，下一手势重新计时。连续输入倍率本身仍按首版曲线变化。瞄准尺围绕当前值平滑放大10倍，分级细刻度在屏幕间隔3～7pt间淡入，默认相邻粗/细刻度对应8pt基础行程及其十分之一。力度保持全范围水位，水位附近64pt局部刻度窗口显示默认0.01细分，两端裁剪到控件/实际量程。刻度缩放动画180ms，减少动态效果时关闭。两位读数、无吸附、无惯性与松手不击球保持。

Changelog：2026-09-28 / DR-336 r2 / 细调触感恢复、瞄准标尺放大、力度局部精细刻度；验证见UR-20260928-adaptive-controls.md的r2节。


### DR-336 r3 — 两尺触感增强（2026-09-28）

用户反馈r2瞄准条和力度条震动过弱。两者反馈发生器由light改为medium，共享强度由细调0.22/粗调0.40提高到0.60/0.85；力度边界由0.65提高到1.0。保留细调轻于粗调、边界强于刻度的层次；100ms限频、触发间距、防抖、连续输入与自适应标尺均沿用r2。参数是此次用户反馈后的调校值，实际震感待手机确认，不能按数值比值宣称物理震感提升倍数。

Changelog：2026-09-28 / DR-336 r3 / 两尺震感增强。

### DR-336 r4 — 两尺刻度声（2026-10-01）

BTAimWheel与BTShotInstrumentColumn在现有有效刻度反馈时调用ShotSoundBank的独立操作声通道；两者均使用原创12ms点击样本并全局100ms限频。声音沿用soundEffectsEnabled及ambient静音契约；瞄准声音不依赖degreeHapticEnabled/travelHapticEnabled。精度切换、停手、松手不发声，力度持续顶住边界不连响。数值写回保持连续，不为声音吸附；离页/后台不排队残响。默认关闭和用户保存选择保持，未完成真机试听不能宣称音色/响度满意。

Changelog：2026-10-01 / DR-336 r4 / 瞄准与力度刻度声；验证见CONTROL-AUDIO-20261001.md。

### DR-336 r5 — 金属音色及音频/触感独立频率（2026-10-01）

用户授权瞄准用A精密金属滚轮、力度用B厚重棘轮。两种单次齿声作为现有Audio目录中的WAV打包，不受物理音效Debug导入覆盖；原100ms触感限频保持，声音以独立ShotDragDetents使用60ms限频且由有效值变化驱动。两个反馈器换精度/结束/取消时均重设起点，力度到边界后重设两者，不因限频堆积声音。禁止直接循环4.4秒试听、随滑速变调或更改参数写回。共用soundEffectsEnabled和ambient静音模式。

Changelog：2026-10-01 / DR-336 r5 / 授权金属音色、音频与震动限频分离；验证见CONTROL-AUDIO-20261001.md。


### DR-337 r2 / DR-331 r2 — 每日双侧全局与连续缩放（2026-10-01）
每日全局从可见yaw选择最近长库±π/2，等距由杆向决定，60°/秒双向最短路；中途全桌取景、手势接管和2D往返须验连续帧。默认C不改，缩小边界后退8%，与观察共用投影包围框占屏幕比例，不能用低俯角面积当唯一尺度；捏合不隐式全桌居中。光学/退远缩放必须可逆，基线随观察中心和PerspectiveState保存恢复。其余页保持旧入口。
Changelog：2026-10-01 / DR-337 r2、DR-331 r2 / 用户授权的每日相机局部修复；验证见tasks/DAILY-CAMERA-ZOOM-20261001.md。


### DR-337 r3 / DR-331 r3 — 每日观察复位与防穿墙（2026-10-01）
每日显式观察入口恢复当前母球/杆向的标准FOV、距离与俯角，不恢复放大缩小或上下滑动，不为双球取景自动退远；缩小最多标准距离×1.15，投影下限仍为次级约束。房间墙内35cm安全边界须覆盖插值、绕转、缩放、恢复的每帧；捕获状态必须对应实际眼位。2D往返和重打仍恢复快照，其他宿主不改。全局40/35/30仅DEBUG截图候选，未选定前保留生产45°。
Changelog：2026-10-01 / DR-337 r3、DR-331 r3 / 用户追加观察复位、缩小范围及墙遮挡修复；证据见tasks/DAILY-CAMERA-ZOOM-20261001.md后续r3节。


### DR-337 r4 / FL-094 r5 — 动态取景验收（2026-10-01）
Daily全局正式35°。观察用途为阅读当前一杆两球与袋嘴，固定俯角或三中心入框不能证明可用：检实体包络、两球遮挡/近库下缘、自然镜头边界和手动所有权。每日有袋观察动态选朝向/俯角/FOV，超限采用有界局部站位；entry冻结主体且重进复位，换袋/自由/开球不可读旧袋。测试按几何不变量生成跨尺寸/六袋/短球/薄球布局，实际原生截图验USDZ外观；3072投影场景不等于3072原生截图或物理进球成功。规则与证据见tasks/DAILY-CAMERA-FORMATIONS-20261001.md。

### FL-094 r6 — 相机覆盖证据分层（2026-10-01）

独立球形、重复视口投影、操作序列、真实模型渲染和原生含HUD页面分别计数。只有相机节点的投影夹具不能证明无遮挡；相机可见性应覆盖在桌其他球与库/jaw等实体。补detail↔wide、零轴输入不改另一轴、运行中resize/2D恢复、转场接管、候选分支临界微扰及全部无解分支；终点入框不能替代机位连续性或途中有效性。诊断采集成功只证明执行，发现的反例仍须逐一修复验收，不宣称一般盘面可用。

Changelog：2026-10-01 / FL-094 r6 / 场景覆盖不足返工；证据见tasks/DAILY-CAMERA-COVERAGE-AUDIT-20261001.md，生产行为未在本轮修改。

### DR-345 r2：目标袋口短暂黄色反馈（2026-10-01）

- 普通目标袋被选中时显示既有 `PocketLeatherAppearance.targetTint` 黄色皮革，持续 **0.6 秒**后恢复当前球桌主题的皮革原色；不留下轮廓、纹路或持续变色。
- 2D/3D 共用实际袋口皮革网格、纹理与透视；选袋状态及命中区域保持不变，恢复原色不等于取消目标。
- 单次反馈结束后没有持续动画；切换或清除目标立即取消旧反馈；重复同步同一个目标不重启计时。
- ①/②教学角色的绿/青双色标记沿用既有规则。



### DR-336 r6 — 用户原声顺序试听（2026-10-01）

用户提供两组时按组配对逐版试听：direction.mp3+power.mp3先激活，direction-v2.mp3+power-v2.mp3保留待反馈。当前约44ms单齿取代r5合成资源；只裁切、去DC、极短淡入淡出、统一峰值，不改滑动/震动节奏。保留原文件、历史资源与可复现manifest，安装不清空训练。验证边界见CONTROL-AUDIO-20261001.md r6。


### DR-345 r3：选袋状态与延后黄色确认（2026-10-01）

覆盖r2的即时反馈约定：选择和模式立即提交，点击后固定等待 **1秒**，再显示既有黄色 **0.6秒**，恢复当前主题原皮革。`show(_:confirmsSelection:)`应用语义状态；PositionPlay调用false，显式`confirmPocketSelection(at:)`确认事件。同袋重复点击重启反馈、不重复求解；快速点选只留最后一个。新触摸、拖动、击球、清空、换模式/视图和退页取消。

Daily/普通击球/试打的进袋辅助只推荐直接线路；几何候选不足时不伪造可行袋口，确定不可直进的手动选袋保留意图并临时切自由、保留当前方向，边界不确定继续当前杆预测。后台只交付当前杆结果，不能换球袋或搜索Bank/多库、更改杆法。显式翻袋工具与自由模拟自然碰库保留。实际模式与主动偏好分别保存；状态持续显示于既有副标题/Daily标题区域。2D/3D使用同一皮革网格；①绿/②青及双方角色保留。

实现与验收真源：[袋口选择方案](../../../tasks/POCKET-SELECTION-UX-20261001.md)。


### DR-346 — 8×6m球房试用与墙内全局取景（2026-10-02）
用户选择先试8×6m，层高3.6m；三风格正式USDZ和光照重烘，家具/桌体尺度保留。BakedTrainingRoom.roomLength/roomWidth须与实际导出网格一致，挂画、纱线UV和35cm相机边界据此推导。重复地毯花纹保持物理尺度，东方边框覆盖新地面。每日全局镜头被墙限制退距时，从实际眼位投影完整外桌和球高包络，计算所需FOV；保留35°俯角。手动操作退出自动全桌取景，不为局部观察强制全桌拟合。距离上限断言采用实际墙距；单位朝向断言不得依赖房间距原点的固定长度。
Changelog：2026-10-02 / DR-346 / 用户授权尺寸试用；46核心（1既有skip）+3UI通过，真机仅安装启动，空间舒适度待用户反馈。证据：tasks/ROOM-SIZE-STUDY-20261002.md。


### DR-347 — 每日清台仅3D关闭轨迹（2026-10-02）
每日「轨迹显示」3D顺序为关闭/瞄准线/双线/全部，2D为瞄准线/双线/全部；仅每日清台将原「双球」改称「双线」。关闭隐藏预测轨迹、瞄准/进球/分离角线、假想球、接触点、瞄准特写及开球瞄准点/线，球杆保持可用。`PositionPlayViewModel.hides3DShotAssists`默认false，显示由该值与当前cameraMode共同决定；BreakFlowRunner.showsAimAssist默认true。切换显示重绘当前结果，不重新求解或改变球袋、杆向、力度、打点。独立偏好`dailyClearance.3DTrajectoryHidden`默认false，2D始终保持原三档和方向引导；2D调整档位不清除3D关闭记忆。后台预测、交互预览、重开及视图往返不得重新暴露辅助层。
Changelog：2026-10-02 / DR-347 / 每日3D轨迹关闭v1；验证见tasks/DAILY-3D-TRAJECTORY-OFF-20261002.md。

用户追加（2026-10-02）：每日3D菜单按关闭/瞄准线/双线/全部，2D按瞄准线/双线/全部排序；仅每日清台将「双球」改称「双线」，共用三档rawValue和其它页面文案保持。

## DR-348 / FL-097–098：两视角开发候选的实际状态与观看用途（2026-10-02）

每日DEBUG双mode实现真源为`tasks/TWO-VIEW-CAMERA-IMPLEMENTATION-20261002.md`；未转正，不覆盖DR-337。记忆与2D恢复保存实际pose，不能恢复旧target后偷偷继续转场；新观看上下文必须撤销旧connector，接管中间FP必须以实际eye重基准。功能通过不免原生整页审图：本轮近库FP母球下缘被真实库体遮挡，TP远端虽入框但本杆主体过小。修入口的真实视线/任务尺度，不以扩FOV或“受限”替代常规用途通过。少量母球ROI射线、球包络入HUD矩形和房间半轴都不是全场连续安全证书。

DR-348 v0.2：工作TP近端保护冻结两球完整AABB，默认入口先看轮廓分离再比较较小球尺度；袋嘴参与entry但非所有near的保护对象。轨道构造viewport/insets与当前layout校验分离。无解不能退至已不合法far；保持实际pose、撤销request并在下一有效输入从实际中间pose接管。真实摆球位移使旧entry/模式记忆失效，零位移和同一失效任务后续delta不反复换context。长台保两球的缩放余量可很小，入框/图像改善不替代常规观看任务验收。


### ⛔ FL-099 / DR-348 v1.4 — TP桌参照轨道不能变成本杆取景
用户打回v0.2方向：TP轨道以桌/房间/viewport与HUD为依据，前进联合靠近、降眼、放平，远端总览、近端桌边透视；横滑仍绕桌，mode不自动转FP。shotAnchor/nearSubjects/entryYaw不能作为新TP轨道定义，选球袋/预测不改profile。高度/俯角是θ/s派生量，不固定世界eyeY，也不逐帧argmin跳机位。近端完整全桌/两球同框不是自动硬约束；具体裁切与端点须按新任务画面裁定。旧v0.2测试通过不证明此版正确。Changelog：2026-10-02 / v1.4理论方向修订、源码待返工；方案§3为当前真源。

DR-348 v1.5：TP轨道位置方位与视线水平朝向不能共用一个yaw；θ由eye相对桌中心反解，ψ由实际orientation读取。构图派生偏角δ使台面保持可读中央带并随绕行连续收向台心，不锁球/袋焦点；中心与远侧区域由同一pose生成，不独立滞后，不能最远角/袋argmin跳解。当前仅设计，远端术语暂按画面远侧理解。Changelog：2026-10-02 / DR-348 v1.5 / FL-099续修 / 方案§3。


### 2026-10-02 / DR-348 v1.5 实施回填（覆盖此前“未实施”状态）

用户授权后，TP已替换为桌/房间/实际HUD生成的联合r/h/pitch/gaze轨道：首次及全桌复位s=1；上滑靠近/降眼/放平，下滑后退/升眼/俯看；横滑绕桌，眼位方位与视线朝向分离。55°固定镜头，96周期C1缓存节点；创建时求构图、运行时插值，选球袋不搬TP机位，FP旧杆记忆按真实意图变化失效。layout变化下一有效输入从实际pose重接，零/无效输入不抢控制。

新版62核心通过；6原生UI分别通过（综合包5通过/1测试朝向诊断混用失败，单项修测试重跑通过，生产源码一致），46原生整屏图主控全部实看。TP短/长/斜far与六球形默认六袋完整、near低位成立；near部分球/线受库体/HUD遮挡，FP3/4/13母球下缘遮挡仍开放。仅每日DEBUG候选，完整38项/W1/W2与真机/连续mesh安全未放行；渲染R/P未实施，无GPU或能耗结论。候选未提交或再次push。事实真源：`tasks/TWO-VIEW-CAMERA-IMPLEMENTATION-20261002.md` §8、`tasks/ui-reviews/UR-20261002-table-rail-camera.md`；原图：`output/table-rail-camera-20261002/index.html`。旧v0.2证据属于被打回版本。

### 2026-10-03 / DR-348 v2 本杆默认与临时观察（覆盖v1.5交互）

每日清台DEBUG候选 `-dailyClearance.twoViewCamera` 当前按用户试用反馈改写：TP显式入口使用当前母球/杆向的标准站位（沿杆后退1.65m、眼高至少台呢+0.90m，实际抬杆/房间守卫仍有效），球杆轴居中；固定55°竖向镜头，俯角按两球轮廓和真实目标袋嘴投影适配。上下轨道联合距离/眼高/俯角，近推低平，退远按当前球形与HUD限制球/台呢缩水；全桌完整观察由临时俯视提供，不强迫TP退远容纳整桌。左右临时绕桌；FP左右固定眼位转头。两轴起手12pt、主次比1.25识别后锁定，交叉噪声不累积。持触保持，松手/取消重取当前杆默认缓返，回程再触从实际pose接管；不保存新版TP永久观察记忆。

三个44pt入口仅图标：站立人形、俯身沿杆、六袋俯视球桌。取消候选全局复位，长按250ms临时正交俯视，屏幕上沿杆向，全外框按实测HUD适配；短点无效，松开/滑出/取消/离页/后台恢复本杆3D。按住高亮俯视、阻止击球/选球及参数编辑，不改持久cameraMode/击球事实；暂隐藏房间与地面并恢复原可见性。VoiceOver保留名称/状态和结束动作。

实现已接入，构建及原生持触/松手原图验收中，结果真源为 `tasks/TWO-VIEW-CAMERA-IMPLEMENTATION-20261002.md` §9。旧v1.5 62核心/6UI/46图属于历史证据；当前数值目标与画面舒适性须重新验收，既有FP实体遮挡不得凭状态测试消单。生产旧入口与渲染R/P不因本轮候选修改放行。


### 2026-10-03 / DR-348 v2.1 恢复站位适配与独立俯视叠层

以下覆盖v2固定55°垂直镜头、杆向screen-up、主相机正交及隐藏房间的实现。TP沿杆基准复用旧每日1.65m起点与近库/两球遮叠缩距，眼高至少台呢+0.90m，lens随主体/viewport适配，保持球杆中线。系统推荐或手动换目标后，最新合法solver/杆姿提交时一次进入该杆TP；一般力度/打点重算不夺镜头，target/pocket/context与用户显式请求取消过期转镜。

长按在原3D上叠加独立正交球桌图，桌外透明，原场景房间/主相机/材质不被改写。横屏长轴水平、竖屏长轴垂直，从两个相反朝向按当前TP投影选最近，决定开球线短库方向；FP用本杆TP基准，近歧义保持同画幅上次方向。全外框按实测HUD最大fit，只在开始/layout变化离屏生成一次，释放销毁图片与临时render树。三个图标及分轴临时轨道语义沿用。实施/验收状态见 `tasks/TWO-VIEW-CAMERA-IMPLEMENTATION-20261002.md` §10，不以旧黑底图/旧测试放行新版；既有FP遮挡、R/P和能耗仍另列。

### FL-101 — 自动相机入口须承受晚到布局（2026-10-03）
- 选球自动TP不能在收到请求时就计作沿杆视角已完成。首次页面、横竖布局/HUD测量晚到时，必须检查actual到达最新默认及击球转场busy结束。
- update外取消connector须通知业务退出busy；尚未被用户接管的默认入口可按最新有效layout续接，手动观察的layout hold不得因此取消。单纯清busy或延长测试等待均不能证明修复。

### FL-102 — 临时层复制必须实走真实节点类型（2026-10-03）
- SCNNode.clone/copy会调用动态子类初始化；真实PocketLeatherMarker因此触发SIGTRAP。冻结渲染快照须用基础节点递归复制presentation/渲染属性，不能重入业务节点构造器；几何/材质共享只读。
- 验收分开：实际桌子树复制/源状态不变、未改PNG alpha、真实持触合成画面。世界矩阵复合只允许有量化上限的浮点误差，保留源状态精确不变断言，不靠截图/空节点冒充无副作用。


### 2026-10-03 / DR-348 v3.1 横屏构图与第三人称松手保持

覆盖 v2/v2.1 的 TP 临时回位契约：第三人称分轴拖动松手保持实际姿态，清空残余目标；再次拖动保留另一观察参数，同缓存轨道不重复量化反解。TP 按钮明确回本杆默认，新目标仍自动进入对应 TP；FP 转头松手回正、三个图标及透明横桌长按叠层保持。页面释放回调只对 FP 请求归正，避免覆盖底层保持（FL-104）。

横屏默认/近/远分别以可读 HUD 域中母球约 70%/78%/61% 高度作为软偏好，由球体包络和真实袋嘴可见区间约束；距离/眼高/俯角联合推进，同杆 FOV 保持，远端台面占比偏好 50% 并保原缩水护栏。横滑小角度稳定母球，大角度构图向桌心收拢；右拖前方参照向右的符号经独立正反方向投影验证。比例不是所有球形强制位置，也不构成实体遮挡或用户舒适性证明。

代码已接入每日 DEBUG 候选，实际验证/截图/手机状态以 `tasks/ui-reviews/UR-20261003-landscape-camera-v31.md` 为准；未提交、未转正式默认。渲染 R/P 与能耗不在本轮完成范围。

2026-10-04 / DR-348 v4 试用覆盖：simpleCamera 的 TP 横拖改变真实瞄准并保持球杆居中，竖拖仅控制固定联合轨道；取消按球形自动取景/抬高/行程限制，普通松手保持。三个图标和透明全桌长按沿用；新模式进入的 0.3s 转场可完成。参数及状态以 tasks/LANDSCAPE-SHOT-CAMERA-PLAN-20261003.md 最新 v4 为准，旧 v3.1 验收不能代替本版证据。


### DR-326 r2 — 每日清台击球按钮按下反馈（2026-10-04）

按用户要求，每日清台 2D/3D 共用击球按钮常态使用 `HUDStyle.controlBackground` 与 `btText`，和相邻 HUD 控件同色；仅 `ButtonStyle.Configuration.isPressed` 为 true 时使用 `HUDStyle.accent` / `onAccent`，松开或取消恢复。保留圆形尺寸、描边、禁用透明度与原击球动作。


### DR-348 v5 — 三图标合并实验（2026-10-04）

`mergedCamera` 独立开关优先路由全局/第三人称/点击俯视。全局观察意图与TP瞄准意图必须区分，不能以拖动后keepsWholeTableFramed=false判断用户退出全局。俯视只能选球/选袋/规则内摆母球；使用独立正交相机坐标，保持抓取偏移，点击不得穿透到后方3D。俯视打开时推迟自动转镜，纯查看退出保留原机位；真实内容改动按最新有效解进入TP。旧simpleCamera长按与正式完整2D保持独立。Changelog：DR-348 v5，2026-10-04；参数及状态见LANDSCAPE-SHOT-CAMERA-PLAN-20261003.md。


### ⛔ FL-108 — 精确拖放保留原始抓取点与最终触点
**场景**：独立俯视投影上的母球等精确拖放。
**强制检查点**：pan识别began不等于touch-down；需使用该次真实按下点计算抓取偏移，正常ended提交最后坐标再收尾，取消保留合法位置。原生检查应比较对象与手指位移，并独立对照实际渲染投影；不能只检查对象曾移动或正反公式自洽。Changelog：FL-108，2026-10-04。

### DR-348 S1 — 独立曲面相机实验（2026-10-04）
仅独立CameraSurfaceExperiment DEBUG包或显式surfaceCamera开关启用。全桌/沿杆为同一曲面的快捷位置，横滑只观察，不修改进袋/自由/开球真实杆向；瞄准走原方向尺。近区绕看保持距离，远区逐步服从桌中心外沿。普通杆姿更新不移动曲面，显式新杆入口取最新引用；新代次取消旧连接，临时俯视保持原编辑与恢复契约。不得以离线曲面采样替代真实HUD、杆身和手机手感验收。Changelog：DR-348 S1；试用范围与证据见LANDSCAPE-SHOT-CAMERA-PLAN-20261003.md及UR-20261004-camera-surface-s1.md。

### DR-348 S2 / FL-109 — 曲面输入响应（2026-10-05）
仅surfaceCamera实验：右滑采用视点向右的反转符号；取消S1额外8pt与1.3分轴门槛及整次锁轴，连续双轴输入保留touch-down/began/ended位移。S1几何和默认姿态不变，实际距离积分替代travel匀速；固定台面15地标软权重屏幕运动调节增益，设置速度上限、不用最低空间速度抵消投影补偿，中点小步减少事件合并影响。验收需含方向投影、默认带响应连续性、不同分包、原生斜拖与短反向，手机手感独立待验。Changelog：DR-348 S2 / FL-109。

### FL-112 — 空闲动作扫描同步（2026-10-05）
主线程为帧节奏检查SceneKit节点动作/动画时，用SCNTransaction全局锁保护复合图读取；不能把EXC_BAD_ACCESS当作UI启动超时后只重跑。保存原崩溃栈/录屏，复验SceneKit动作唤醒、正常完成和回到idle；不靠强制常驻渲染掩盖扫描问题。根因假设和复验边界如实列出。Changelog：FL-112。


### DR-348 S2 生产默认（2026-10-05）
用户试用后授权替换。每日清台Debug/Release默认启用CameraSurface与配套TwoView/Simple/Merged控制链；无实验Info键/参数前置。曲面数值保持S2；旧DEBUG参数仅用于历史回归。新增默认入口测试时必须用普通bundle、不传相机功能参数，并验证其他宿主隔离、俯视编辑/摆球和下一杆衔接。证据真源：tasks/ui-reviews/UR-20261005-camera-surface-production.md。


### FL-114 / DR-348 S3 — 曲面运动的时间连续性
几何连续不等于逐帧连续。曲面手势目标通过33ms时间缓存重采样，两轴合为一个样本，实际节点只在显示循环提交；松手消费最后真实输入后保持，不预测惯性。按钮在曲面参数空间过渡；打断、换杆和俯视恢复必须保留可见姿态并取消旧样本。验收须测固定显示帧率/不均匀事件下的位移波动、60/120Hz与末输入，不仅测终点。空间轴仍XZ/米、Y向上，表面几何与响应倍率保留S2。

DR-348 S3参数追加（2026-10-05）：用户要求灵敏度都减半；当前横/纵目标0.325pt/pt、速度上限baseline×2，捏合同步跟随纵向。33ms缓存及曲面几何不变，前述S2倍率仅作历史。


### DR-348 S4 — 等高环线（2026-10-05）
用户授权试做左右严格等高、上下改高度。高度层不依赖bearing；默认台上0.65m/退距1.65m、外圈台上1.80m。近端按母球最近库距统一预留，不在横转中抬升；距离/俯角仍可连续变化。时间重采样必须插值高度层，不能插值实际距离导致等高圈间漂移。0.325灵敏度/33ms缓存保留；验收覆盖实际节点眼高、帧间补间、外沿入框和近库中心视线，不能将代理测试写成完整球/杆无遮挡。证据tasks/ui-reviews/UR-20261005-camera-surface-s4.md。


### DR-348 S5 — 曲面手势主方向锁定（2026-10-05）
用户要求横纵隔离。每日3D曲面单指拖动在系统识别时，以touch-down到began的主要位移锁定横/纵轴；本次按住期间忽略另一轴，松手/取消/新触摸后重选。正好等分的斜向取横轴，不设额外距离或方向比例门槛；保留首段与ended末段在选中轴上的位移。横向等高、纵向保持bearing，半灵敏度0.325与33ms重采样不变，俯视摆球和捏合不套用此锁轴。覆盖S2自由双轴拖动约定。验收包含横/纵偏移、同手势转向不换轴、短反向和松手后换轴。Changelog：DR-348 S5。


### DR-348 S6 / FL-116 — 转镜、反馈与2D展示所有权（2026-10-05）
- 曲面自动/按钮转镜统一0.95秒、五次smootherstep；保留减少动态效果0.1秒、触控即时接管。不得在simple入口再次强制缩到0.3秒。
- 成功手动选目标统一触发原1.7倍球缩放反馈（0.18秒放大、0.24秒还原），不得只在球列按钮触发或双重触发。手动选袋口立即变色0.6秒，自动推荐仍延迟1秒。
- 临时俯视在本次打开期间保持SCNScene/相机/静态桌节点，逐帧镜像源presentation及局部增删；不得因选择/预测revision重建整个场景，也不得只复制球而漏掉袋口反馈。源节点键保留至同步删除，避免地址复用。
- 普通2D瞄准只更新参考数据，禁止TwoView写透视相机；显式回3D才恢复写权限。回归必须检查触摸期间回调后的投影，不能只看松手终点。
- 缺陷边界：临时2D有点球偶发闪烁；普通2D是拖动黑底3D，用户已明确普通2D没有点球偶发闪烁。
- 验收证据与交付状态：tasks/ui-reviews/UR-20261005-camera-surface-s6.md。


### DR-348 S7 / FL-117 — 按路程定速、缩放贴台（2026-10-05，覆盖S6固定时长）
- 用户纠正自动转镜应固定速度；生产曲面按实际路径的位移/角距积分计时，试用巡航1.8m/s、转速上限90°/s，FOV上限40°/s，0.16秒起停缓冲。短程降低峰值、长程延长总时长，不再统一0.95秒。减少动态效果和非曲面旧路径保留原约定；手势速度不变。
- 球放大s倍时视觉中心沿世界Y抬升R(s-1)，底部保持原支撑面；保存/恢复scale和pivot，不改变物理position。自转球须把世界up转回局部，不能沿局部Y抬升。
- SceneKit presentation.transform已含pivot；镜像该变换时副本pivot必须为单位阵，避免主场景正确、副本抬两次。断言/顶点计算也不得重复乘inverse(pivot)。
- 根因/红色用例/数值与原生验证、交付状态见tasks/ui-reviews/UR-20261005-camera-surface-s7.md。


### DR-348 S8 / FL-118 — 距离增速、点球取景与开球最远端（2026-10-05）
- 自动转镜基础位移3.6m/s、角速度180°/s、FOV80°/s；本次完整曲面路径长L（米）决定统一增益1+0.25L。起停缓冲仍0.16秒，保留原路径与手势响应，覆盖S7不随路程提速的约定。距离指转镜路径长度，不是母球到目标球的距离；0.25/m为本轮试用系数。
- 生产曲面每次有效点选目标均请求默认第三人称，包括重复选中、显式自由和无可行袋口时的自由回退；用当前几何瞄准发起，不依赖求解成功。普通参数重算不新增转镜；临时俯视内只记录请求，退出再取最新瞄准；普通2D点球不切3D。
- 开球初始/重摆/显式第三人称/2D回3D采用沿开球瞄准方向的travel=1，允许随后手动观察。普通“看全桌”仍保持当前环绕方向退到外圈。
- 强制检查：重复点球、自由/无袋口、非法目标、参数不抢镜、临时俯视延迟、真实击球后自动选杆、开球重摆/模式往返；Snapshot描述当前可见点，终点断言须先推进显示更新；requestRevision还包含context失效，不能当作自动取景次数。
- Changelog：DR-348 S8 / FL-118。验证/安装状态见tasks/ui-reviews/UR-20261005-camera-surface-s8.md。

FL-118时序护栏：TwoView显示回调写投影/机位前，Coordinator缓存mode必须匹配scene.currentCameraMode。切换已提交但SwiftUI binding未同步的帧不得重新取得旧2D所有权。超时测试在失败断言前附实际投影/pose、cameraBusy、computing、feasible；不得仅记录元素查询链。

FL-118副场景护栏（覆盖S6共享geometry）：两个独立SCNView不得共享会惰性构建C3DMesh缓存的SCNGeometry。镜像仅在源geometry身份变化时新建独立顶点源/索引元素/geometry，保留数据等价与选中材质同步；真实材质/球底/驻留节点回归必须继续通过。

FL-118原生格式护栏：USDZ顶点源可能带公开字段未表达的Metal打包格式。隔离网格缓存时保留原生SCNGeometrySource/Element，仅新建SCNGeometry；禁止把data字段相等当作像素等价。必须用原导入geometry做相同镜头的串行图像对照，并查看原生UI截图；交互用例全绿也不能放行花屏。此条覆盖上段新建顶点源/索引元素的首轮尝试。

FL-118最终API约定：原生SCNGeometry.copy()保留导入网格完整元数据，独立geometry对象＋既有materials；不能用sources/elements重建替代，后者会丢台呢，实测MAE=0.0868。最终native-copy像素MAE=0。SCNNode仍手工创建基类，绝不clone来源子类。覆盖前述两种手工重建尝试。


### FL-119 — 初始机位与自动转镜分开（2026-10-05）
首次3D的宿主目的地须在展示所有权转交之后、默认全桌兜底之前应用；有效曲面直接设置初始pose，禁止先落到固定全局方向再转到当前杆。初始化失败才兜底，已有保存视角按恢复契约。页面不得在初始化成功后重复请求。测试必须覆盖真实VM→scene调用链的第一帧、后续静止和普通/旋转2D入口；仅断言动画终点无法发现多余绕转。Changelog：DR-348 S9 / FL-119。


### DR-335 r2 — 每日清台标题去掉说明小字（2026-10-05）
按用户要求，每日清台2D/3D共用顶栏只保留返回箭头和“每日清台”单行标题，取消标题下“手动开球”或瞄准模式/球号/袋口说明。原返回点击区域、顶栏高度、球库及模式/规则逻辑保持；此条覆盖DR-345 r3中每日标题区域持续显示状态的旧约定，其他页面副标题保持。
Changelog：2026-10-05 / DR-335 r2 / 用户要求移除每日标题说明。


### DR-332 r2 — 每日双模式提示同位与2D地毯（2026-10-05）
每日清台无操作文字提示在2D/3D共用 `ShotTableLayout.landscapePlayingRect` 的未缩放台面内框上沿加 `Spacing.md`，只依赖当前舞台尺寸，不再采样或缓存3D透视投影；不新增占位行。带操作的决策/结果仍居中。2D场景背景透明，页面静态Canvas铺当前 `RoomStyle` 已有 `Carpet_<style>.png`，沿用球房花纹物理尺度和镜像重复，再叠 `HUDStyle.controlBackground` 降低对比；背景不响应触摸与无障碍。3D房间、球桌尺寸及其他击球页面保持原契约。覆盖DR-318每日2D黑底与DR-332双模式不同定位来源的旧约定。
Changelog：2026-10-05 / DR-332 r2；验证及视觉边界见 `tasks/ui-reviews/UR-20261005-daily-carpet-feedback.md`。


### DR-335 r3 — 每日清台两条标尺略加宽（2026-10-05）
用户要求力度条和方向瞄准条稍微宽一点。仅每日2D/3D将可见内尺28→32pt、外框40→44pt；144pt行程、60pt侧栏、原触摸宽度及灵敏度/力度映射不变。BTShotInstrumentColumn新增compactPowerBarWidth（默认28），每日传32；外框保留每侧6pt余量，其他调用默认外观保持。
Changelog：2026-10-05 / DR-335 r3 / 两尺宽度可选参数。


### DR-335 r4 — 每日开球/打点入口略放大与大白盘透明度对照（2026-10-05）
用户要求两个入口稍大：仅每日2D/3D圆形按钮44→48pt，开球图形26→30pt，小打点图34→38pt。两侧头部同步增高4pt，相机按钮列中心随头部真实直径调整；侧栏宽度与两尺144pt行程不变。BTShotInstrumentColumn新增compactSpinButtonDiameter默认44，每日传48。
用户明确透明度针对展开后的大打点盘，非右侧小白盘。BTSpinPad及Card/Overlay/SceneOverlay新增discOpacity默认1，仅作用于白色渐变填充，红点、线条、可选范围、方向键和面板背景保持。每日DEBUG以-dailyClearance.spinDiscOpacity=数值生成0/25/50/75/100%透明度对照；普通启动与Release仍不透明，待用户选定后再设默认。
Changelog：2026-10-05 / DR-335 r4 / 入口直径与大白盘透明度可选API。


### DR-335 r5 — 每日打点盘透明度设置（2026-10-05）
用户选定默认50%透明，并要求在右上设置以滑条调节。每日更多菜单新增“打点盘透明度 · N%”，打开紧凑浮窗，0–100%连续调节，百分比取整显示；数值越大越透明。自动展开真实大盘供即时预览，关闭浮窗后保留大盘。仅白色渐变填充使用1−透明度，右侧小圆盘/红点/线条保持。
UserPreferences.dailySpinDiscTransparency以dailyClearance.spinDiscTransparency本地保存，缺省0.5；2D/3D与重启共用。共享BTSpinPad默认opacity仍为1，其他宿主不变。覆盖r4“每日默认尚待选择”的临时状态；DEBUG五档截图参数仅作视觉取证。
Changelog：2026-10-05 / DR-335 r5；验证见tasks/ui-reviews/UR-20261005-daily-spin-setting.md。

FL-120补充：菜单动作打开透明度面板使用每日页内HUD浮层，避免Menu收起与系统popover争用；必须真实点击并验证滑条可触达，不以状态变量赋值代替呈现验收。


### DR-348 S10 — 全局按钮与自动开球意图分离（2026-10-05）
全局按钮从可见相机orientation选择四边中最小转角（0/π短库，±π/2长库），以该bearing及travel=1进入同一曲面；不取瞄准方向、排队的手势目标或在途动画终点。精确平局固定顺序；重复点击静止，后续手动外圈不吸附。自动开球/重摆仍沿杆最远，不能复用按钮意图。测试覆盖四向、接缝、转场起点连续、开球真按钮、重复及手动再接管。Changelog：DR-348 S10，覆盖S8按钮保持方向退远的规则。

DR-335 r5视觉收尾：设置卡280pt宽，使用HUDStyle.panelBackground实色深底及hairline；显式topTrailing锚点，不使用工具按钮的24%透明底，以免白色打点入口透出干扰百分比。


### DR-335 r6 — 透明度设置面板紧凑化（2026-10-05）
用户反馈设置卡过于空旷。卡宽280→252pt，水平padding12→8pt、垂直12→4pt，行距8→0；两端说明紧贴滑条下方，不再各自留大间隔；滑条仍占满卡内宽。标题字号保持，关闭按钮保留44pt触控高度。透明度默认/保存/实时预览和右上锚点不变。验收见tasks/ui-reviews/UR-20261005-daily-spin-setting-compact.md。

FL-120/r6：原生Slider拖动完成不等于SwiftUI自定义accessibilityValue已发布；UI验证对预期值作有界条件等待，保留原值域断言，不能通过增加固定sleep或放宽阈值隐藏不一致。


### DR-335 r7 — 透明度设置使用中性色（2026-10-05）
按用户要求，仅透明度面板关闭叉号与滑条填充改用白色70%不透明度；去掉绿色，紧凑布局/默认50%/保存逻辑不变。验证见tasks/ui-reviews/UR-20261005-daily-spin-neutral.md。


### 每日 HUD / 特写几何（2026-10-05）
`dailyHUDControls` 显式启用 `BTHUDPressStyle` + `BTHUDControlBackground`，按下只换背景，不叠色球面；`powerLabel` 默认“力度”、每日“杆速”；`displaySectionLast` 默认false、每日true。每日特写硬保护六袋、球体、真实显示轨迹，缩小仍无位时隐藏。内部台面等比例保证假想球相切，外部位置按实际透视投影；相机近裁面跨越必须裁线，不能丢掉可见轨迹。规格/证据：tasks/UI-IMPLEMENTATION-SPEC.md、ui-reviews/UR-20261005-daily-hud-avoidance.md。


### DR-335 r8 — 打点盘拖动借鉴拖球防遮挡（2026-10-05）
用户要求参考球的移动逻辑，重点避免手指遮住打点。共享BTSpinPad按盘面局部pt（x右/y下）记录起手红点与手指位置；沿用AngleSceneView拖球52pt一次性启动区，区内红点不动，越过时锁定偏移，之后等量跟随，反向不重新进入启动区。轻点在松手后按落点选位；离开起点的最大距离达到10pt即不作为轻点（返回起点也不误判）；取消/收起清空手势状态。
坐标到spin继续使用原符号、皮头拉心系数与0.5R边界，CueStrikeAccess不可达钳制、锁侧塞、方向键与只读行为保持；不修改实际拖球实现。验证见tasks/ui-reviews/UR-20261005-spin-finger-clearance.md。


### DR-335 r9 — 透明度设置共用按钮底色（2026-10-05）
按用户反馈覆盖r5实色深底：设置卡改用btHudGlass，和其他HUD按钮共用黑24%透明底、白22%细描边。设置打开时暂隐其下方打点入口/杆速仪表列，保留占位，关闭即恢复，避免小白盘透出覆盖百分比。保留r6紧凑尺寸、r7白灰叉号与滑条、默认50%及保存行为。验收见tasks/ui-reviews/UR-20261005-daily-spin-glass.md。

补充约束（用户同轮追加）：整根可见球杆按真实模型包围体的投影凸包+8pt间隔硬避让，跨近裁面先裁剪边。特写完整圆盘限于台呢内框：2D跟随实际缩放/平移后的球桌投影，3D固定使用默认2D球桌内框；禁止只把圆心留在范围内。所有硬约束同时求解，无可用位置时依次缩小/隐藏。


### DR-335 r10 — 返回无底框、设置白色前景（2026-10-05）
用户要求2D/3D每日清台返回区均无常驻背景框，保留返回命中区及按压反馈；透明度设置标题、百分比、端点说明、叉号和滑条填充统一纯白，不使用secondary或降低前景透明度。每日更多入口纯白，菜单强调色为白色；半透明面板底色、默认50%和保存不变。证据见tasks/ui-reviews/UR-20261005-daily-hud-white.md。


### FL-122 — 2D/3D投影切换保留渲染视图（2026-10-05）
每日清台仅一个稳定结构位置的AngleSceneView；用屏幕pt目标矩形切换中央2D/full-safe-area 3D，不在两个if分支重复创建SCNView。以窗口全局pt测量stage和全屏viewport，再减viewport原点转局部；控件最低高度可能撑大stage，不得由外层proposal推算。保持既有stage与可读区。投影切换必须用实例身份回归和原生连续帧审查，静态相机测试不能证明无黑帧。详见tasks/ui-reviews/UR-20261005-daily-renderer-stable.md。


### DR-323 r2 — 每日清台横屏准备入口（2026-10-05）
首页路由与 DEBUG 直达入口统一使用 `DailyClearanceEntryView`。入口持有方向控制器，`viewIsAppearing` 发起横屏；导航出现、系统旋转完成、窗口与承载视图均为横屏后，主线程异步一次性交付 `onReady`，再创建 `FreePlayView` / VM / SceneKit 场景。禁止先加载每日球台再在 `viewDidAppear` 请求旋转，也不使用固定延时猜测完成。等待期深色提示且可返回，方向请求失败有返回说明；离页撤销未交付回调并恢复竖屏，scene owner 防止旧控制器覆盖新入口。2D/3D共用同一入口生命周期，普通自由击球保持竖屏；不带回调的角度训练沿用原时机。
Changelog：DR-323 r2 / 横屏入口生命周期与可选 `onReady`、`onFailure` API；验证见 `tasks/ui-reviews/UR-20261005-daily-entry.md`。

FL-122补充：稳定视图resize后，每日已测可读区在layoutSubviews同步viewport并以dt=0应用相机，避免首帧沿用旧构图。回调不作用于无每日可读区的宿主。两尺寸验收见上述报告。


### DR-323 r3 — 每日清台场景预加载（2026-10-05）
`DailyClearancePreloader` 在启动/回前台、退出每日页后准备一份未使用场景；独占后台节点树组装球桌、房间、材质、袋口标记并调用静止 `SCNRenderer.prepare`。入口同时等待横屏完成与场景交付，随后注入 `FreePlayView`，跳过重复 `setupScene` 及示例球形求解；对局/计时只由页面出现时启动。缓存按外观快照失效、消费后移交所有权；后台/内存警告取消并清掉未使用场景，迟到任务不得重新填充。使用中的页面不缓存回池、不跨次共享可变场景。首次冷启动即点入仍可显示准备页；不宣称零等待或手机性能已验。
Changelog：DR-323 r3 / 预加载与页面激活分离，覆盖 r2「横屏完成后才创建场景」的资源时序，保留其横屏显示门控。验证见 `tasks/ui-reviews/UR-20261005-daily-entry.md`。


### 每日清台连续轨迹预览试用（2026-10-05）
用户授权先做可试用版本。仅每日普通击球的力度拖动与方向微调覆盖G14：持续输入期间后台单任务求解、合并最新意图、最高15次/秒发起，保留上一帧完整轨迹并在参数落后时变淡。计算仍走原物理引擎；无新输入不重复计算。旧参数结果仅用于显示，不更新规则事实、球杆/相机或可击球上下文。松手追上最终参数，击球要求盘面及全部参数一致；换球袋/盘面、清空、退出/后台使旧回调失效。轨迹显示仍遵循用户“全部/双线/瞄准线/3D关闭”设置。开球及其他页面沿用原调度。验收与试用状态见 tasks/ui-reviews/UR-20261005-live-trajectory.md。


### DR-335 r11 — 每日球桌、球库和动作间距（2026-10-05）
用户要求球桌稍上移、球库向下贴近桌框、重打/回放/击球靠近标尺。每日中央俯视舞台上移Spacing.sm（8pt），保持尺寸和实际窗口坐标测量，2D渲染与交互覆层一起移动；3D保持全屏渲染。球库按未缩放2D外框上沿定位，34pt胶囊底边留2pt，双模式位置相同，不跟随3D旋转。下方动作保留44/60pt命中尺寸，以剩余空间比例收紧上方留白。其他页面不改。验收状态见tasks/ui-reviews/UR-20261005-daily-layout-spacing.md。
Changelog：DR-335 r11，覆盖原DR-335动作在剩余区域居中的位置约定。

小屏补充：球库左端母球与开球列横向相交时，下移量受开球按钮顶部约束，不强行贴桌框；两侧控件容器按顶部对齐，避免最小高度不同造成3.5pt尺子错位。


### DR-335 r12 — 开球图标相切几何（2026-10-05）
`BreakRackGlyph` 以外接圆绘制等边三角形，60°尖角描边计入外轮廓；内侧三颗等大实心圆按同一几何推导，圆心距2r、每颗与相邻两内边相切。每日48pt圆按钮使用47pt图标，三个外顶点贴住1pt外圈描边内缘，点击区域保持48pt。其它使用该共享图标的入口沿用各自尺寸。覆盖r4每日30pt图标尺寸。构建及标准模拟器2D原图通过；3D共用代码，未单独截图，未装真机。证据：tasks/ui-reviews/UR-20261005-daily-rack-icon.md。
Changelog：DR-335 r12 / 开球图标按外接圆及相切圆构造。


### DR-335 r13 — 每日打点连续轨迹（2026-10-05）
每日普通击球的打点拖动、轻点、四向微调及回中接入既有连续预览调度：保留上一条完整轨迹，后台单任务合并最新意图、最高15Hz，过期结果仅作变淡展示；击球仍要求最终参数一致。BTSpinPad/Card/Overlay/SceneOverlay新增可选onSpinChange(x,y)，默认nil维持旧绑定行为；每日通过updateSpin成对提交，避免两轴各触发一次求解。打点可达性自动修正保留已激活的连续预览。开球维持原runner；离页/后台沿用既有失效机制，不新增常驻计时器或改变物理精度。
验证及交付状态见tasks/ui-reviews/UR-20261005-spin-live-trajectory.md。
Changelog：2026-10-05 / DR-335 r13 / 打点成对提交与连续预览。


### DR-323 r4 — 每日清台入口回退、移除预加载（2026-10-06）
用户报告横屏后仍停留“暂时无法切换横屏”，明确要求恢复先加载页面再旋转，并取消预加载。首页与DEBUG直达直接创建FreePlayView(.dailyClearance)，页面onAppear配置并setupScene，方向控制恢复viewDidAppear请求；删除DailyClearanceEntryView、ready/failure门控、DailyClearancePreloader、App前后台/内存预加载接线和VM预加载注入。保留scene owner退出恢复保护与默认关闭的布局诊断；保留当前HUD/相机/连续轨迹/稳定SCNView。进入前不主动构建球台；首次按需解析后的普通资源缓存仍保留。接受短暂竖屏内容和首次按需加载等待，不增加固定延时。覆盖DR-323 r2/r3。
Changelog：2026-10-06 / DR-323 r4 / 用户授权入口回退。验证见tasks/ui-reviews/UR-20261006-daily-entry-rollback.md。

DR-323 r4初始化边界：setupScene(loadsDefaultLayout:)默认true，只有每日传false，按需建空场景后由每日控制器摆架/恢复；不重新引入普通自由击球示例球或其初始求解。


### DR-383 — 试打标题固定预算与完整绘制（2026-10-13）
BTTablePageTitle新增fitsLongText（默认false）；试打显式true，以SwiftUI自然内容宽统一缩放两行及奇数中间列，保持60×34pt占位。测量值仅供文字缩放，不回流Foundation的leading reservation，避免球库换行缩桌。仍须原图核全文；AX label完整不能排除省略。非试打消费者默认不变。Changelog：DR-383；证据tasks/ui-reviews/UR-20261013-tryout-title.md。


### DR-384 — 试打双层模式与六球图标（2026-10-13）
上手试打设置在视图下放击球设置；击球模式复用现有分段“序列／自由”，瞄准模式保留子菜单“进袋／自由”，序列时禁用。左右三动作复用现有触点，不增加球桌侧栏宽度。状态语义以tasks/UI-IMPLEMENTATION-SPEC的DR-384为准，不外推到普通自由击球／编排。共享BreakRackGlyph改三行六球，等半径与相切约束推导，外框尺寸及实心／空心调用方式保留。Changelog：DR-384；真实原图与验证tasks/ui-reviews/UR-20261013-tryout-controls.md。


### 动作库序列第三人称（DR-392 r2 / FL-153，2026-10-14）

`DrillSceneController`仅拥有逐杆时序；机位和转镜复用`CameraRig.enterPlayerView(.thirdPerson)`及共享曲面速度时钟。必须先区分内容：保存的上一杆after与下一杆before相同时，连续走位沿用实际停点和四元数；不同则是作者重新摆球，必须先在原机位完成新球形（含恢复已进袋目标球），再求解并转到新杆第三人称。禁止将独立首杆示例误判为缺球异常。所有分支等待自然停稳／落袋尾段后才开始杆间流程；球形切换、转镜均可原位暂停续接；末杆保留现场。合同见`tasks/DRILL-SEQUENCE-CAMERA-20261014.md`。

DR-392 r3 / FL-153（2026-10-14）：动作库详情与“上手试打→序列”是两个消费者，换球形／第三人称须复用`SequenceSceneTransition`，分别跑真实入口。自动连续接杆沿用实际停点重新求解；手动上一杆／下一杆／重播才显式恢复作者球形。试打新增换球、转镜阶段后，暂停按钮应允许恢复该阶段，不能因`isPlaying`仍为真把继续禁用。后台暂停与离页取消分别验收。


### FL-166 — 浮层自身尺寸须直接测量（2026-10-16）
嵌套overlayPreferenceValue中的Preference读数可能回到默认零值；浮层自身采用onGeometryChange等直接测量，零尺寸不能参与可见定位。验收核整个胶囊frame与窗口/上下栏边界，并真实拖动、点击；不只检查中心点或AX存在。Changelog：FL-166 / 训练胶囊尺寸回传修正。

### DR-094 r2 — 两类最小化浮窗可拖动（2026-10-16）
仅休息胶囊和跨Tab训练浮窗向btTrainingPillOverlay传入会话持有的BTTrainingPillPosition；首页入口仍走固定分支。拖动跟手，松手吸附安全区域右侧12pt；44pt高度、颜色、点击展开语义保持。两类位置独立，以窗口可用高度比例记录，新会话重置，不持久化到训练数据。btTrainingPillObstacle(edge:)默认bottom，训练自定义顶栏显式top；导航/键盘/Tab与操作栏动态约束完整胶囊。仅胶囊识别拖动，取消/消失清临时手势；Reduce Motion关闭吸附动画，VoiceOver提供上下移操作。验证边界见tasks/ui-reviews/UR-20261016-floating-pill-drag.md。覆盖DR-094两类最小化浮窗固定右下位置的旧要求。


### DR-400 — 练Tab普通页顶部标题（2026-10-16）
用户以“瞄准原理”为基准：练Tab普通阅读与答题页的居中顶部页名用`btHeadline`（17pt semibold）+`btPrimary`，深色随主题变体。LearnReadingNavigation七个消费者及角度预测/瞄准点训练显式采用；原生inline导航已由QiuJiApp全局样式满足。此约定不修改首页卡片/分类名、文档分节、统计或按钮；横屏球桌与拍照建球形双行状态顶栏继续用其专属空间/对比度契约。保留阅读页稳定背景与导航语义，不在单页修复时改全局token。Changelog：DR-400 / 普通页标题v1；验证与范围见`tasks/ui-reviews/UR-20261016-practice-titles.md`。

### DR-401 — 我的页皇冠会员球（2026-10-16）

FL-168 推广入口补查（2026-10-19）：统一Pro视觉时除按钮外，还须检查游客推广卡、会员/非会员订阅行及其他账号态入口；区分品牌皇冠与评分星号、权限锁。游客推广卡使用BTProfileCrown(width:44)，保留56pt圆底。Changelog：FL-168 / Pro图形消费端补查。

DR-401 Pro按钮统一（2026-10-19）：用户接受淡金原生预览并授权全场景推广。解锁/购买/终身升级入口共用BTProUnlockButtonStyle及btProButtonBackground/Foreground；浅色#E9DEC9/#765C30，深色#3B3325/#EAD6AF，冠图沿用r11原像素。持续深色的球桌及品牌订阅面强制深色消费；普通文档随环境。保持购买禁用态、恢复购买、模拟器调试开关的原有语义，不把管理或调试动作混作Pro解锁按钮。

DR-401 皇冠r11 / FL-168（2026-10-19）：最新纯金透明原图替代r9黑金。禁止靠横纵非等比缩放修接合，保留圆球尖和原材质；底圈两端必须与原球alpha肩部轮廓实测对齐，单纯盖住球顶不等于相切感。分别核黑八/九球，真实App小图复阅；最新用户允许更高后必须恢复球46pt，取消为旧占高缩球的中间方案，不把自动测试通过称为视觉接受。

DR-401 皇冠r9（2026-10-19）：用户中途换选自带alpha的分面黑金冠，直接保留原RGB/有效alpha，仅去极低alpha杂点并预乘alpha Lanczos缩小；新画布4:3，原图母版另存。覆盖r8素材来源，继续禁止生成式重绘。

DR-401 皇冠r8 / FL-168（2026-10-19）：用户明确禁止重绘时，使用原图像素alpha抠图并保存RGB一致性证据；小图先做预乘alpha高质量缩小，不用锐化增加金属边缘，必须看真实消费尺寸。母版与分发小图分开，测试绿不代表材质已接受。Changelog：皇冠r8，覆盖r7生成式提取。

DR-401 r7（2026-10-19）：用户换选黑金皇冠，须保留三颗圆球、弧线、黑色腰带及侧面深色结构；仅背景透明化。换素材后重算alpha顶界和宽高比，复核两球数字/底圈，所有入口使用同一资产。
`BTProfileGameBall(sport:isPremium:)`消费当前owner主打球种与真实权益：明确中八/九球优先，“两者”回退现有每日玩法。两张原球PNG保持；Pro冠球组合保持原60pt外框且按原图透明边界保持可见总高度，验收须测实际像素。正立透明`BTProfileCrown(width:)`与订阅行共用；会员横条移除，状态仍在订阅行，账号卡保留Pro无障碍值。历史决定：收藏/训练目标/认识球迹用`BTIconBadge.foregroundColor = .btPrimary`仅改图形（收藏已由2026-12-06 DR-403 r2改为btFavorite）；该可选参数默认nil，不改中性圆底与其他消费者。
Changelog：DR-401 / 我的页会员球及菜单局部样式v1；验证见tasks/ui-reviews/UR-20261016-profile-crown.md。

DR-401 / FL-168补充（2026-10-16）：用户选稿后的“扶正”必须保留该皇冠的轮廓/连续金色前脸/细底边，不得重设计成矮且多层镶边皇冠。冠球需核前后遮挡：底圈实体前脸盖住球顶，无顶帽穿出；像素同高和UI测试通过不能替代与参考图的视觉核对。

DR-401 r3（2026-10-16）：按用户相切感反馈，冠球皇冠在r2的40pt图框上仅横向×1.18；球图46pt、纵高和可见上下界保持。订阅行不套此横向比例。

DR-401 r4（2026-10-16）：用户确认头球皇冠仅Pro；非Pro显示原球。共用皇冠显示饱和度0.72、亮度-0.08，保留造型和r3接合比例。菜单皇冠是订阅入口图标，未购买时仍配“升级 Pro”，不可与头球权益标识混淆。

DR-401 r5（2026-10-17）：按最新“实际App明显小于选稿”反馈，Pro冠球整体×1.28，实际球图58.9pt、可见总高约64–67pt（头像56pt）；已告知并不继续满足旧原球可见同高约束，候选待视觉复阅。非Pro原球、柔和金、60pt布局位不变，核卡片padding内无裁切。


### FL-169 — 结构草图也必须继承现行规范（2026-10-17）
在现有App内调整归属/层级/排序时，先核实际页面、组件源码、最新用户裁定与原生截图；保留未授权改变的字体、图标、账号/数据卡、导航和浮层语法。设计说明放在画布旁注，新增能力标候选。Figma字体或库不可用不能成为擅换样式的理由；使用原生字形转曲等降级须明确不可编辑文字和验证边界，不称为完整原生复刻。无缺字/无溢出不等于规范符合或用户认可。
Changelog：2026-10-17 / FL-169 / 我的与设置r1退回，结构草图基线检查。

FL-169球桌补充（2026-10-17）：用户指定蛇彩/编排台为参考时，须实际查看原生设置、球桌与相关工具状态，并核源码作用域；不能以简化桌体、自建侧栏或替代字体交付“复用现有”。内部个人iPad工作台的密集工具与保存资产路径不直接推广到手机用户功能。直线等工具应核真实参与球与确认流程，不凭名称推断作用于整桌。方案阶段不把候选交互记成已确认。

## DR-404 — 首次资料引导（2026-10-17）
新安装顺序为现有产品介绍→可跳过资料页→首页；老用户与可选重看介绍保持原行为。资料页采用常规浅深语义色，不继承 DR-120 固定深色品牌表面；滚动正文、底部安全区主操作、44pt可取消选择、窄屏和大字号纵向排列。主打球种/水平/球龄与选填昵称初始为空，保存只补缺失游客字段，头像/性别/生日后续个人信息补齐。完整行为及验证见 `tasks/FIRST-RUN-PROFILE-20261017.md`。

### FL-170 — 品牌首次体验返工（2026-10-17）
用户否定首次介绍的内容与风格时，两者同时重新评估，不将旧页数、文案或配色视为冻结约束。竞品研究区分真实流程、历史版本与宣传素材，先确定首次体验要传达的价值再排版；技术无溢出检查不代表视觉验收。新方向在讨论阶段不可自动改写既有用户资料与设置行为。

FL-170 v2（2026-10-17）：研究转方案时须分别说明内容价值、画面主体、交互与资料衔接，核对各阶段共用视觉语言；不把摄影、教学图、通用表单拼接视为统一品牌体验。多方向提案须实质区分叙事及交互，不只换配色。Changelog：FL-170 v2 / 五方向研究与跨阶段一致性。


### DR-127 r2 — 本周训练宽屏摄影（2026-10-18）
用户要求保留手机效果，修复iPad横竖屏白球裁切与比例失衡。`BTTrainingAtmosphere.keepsWeeklySubjectScale`默认false，仅训练周卡开启；regular宽卡保留球/阴影/球杆为同一照片，按源图1774×887及球宽262px将常规白球控制为约64pt，照片靠右居中；左侧无主体台呢半幅交替镜像延展，接缝对应同一源边缘。compact及窄卡保持原scaledToFill；登录等默认消费者保持。卡片尺寸、文字、按钮、时段遮罩与数据口径不改。原生横竖恢复、浅深及手机复验以`tasks/ui-reviews/UR-20261018-weekly-background.md`为准，不以编译代替视觉验收。
Changelog：2026-10-18 / DR-127 r2 / 周卡宽屏主体比例；覆盖原全尺寸居中铺满策略，仅周卡opt-in。


### DR-408 — Pro 品牌页面（2026-10-18）
购买与会员状态页沿用首次引导的原始深绿曲面和Q标记，仅这两页固定深色。完整权益目录分10项Pro与2项免费工具；翻袋解球、颗星公式解球明确无需购买，不能混入已解锁Pro。套餐在长目录前，购买操作固定安全区；动态字体、600pt正文上限及辅助字号纵向套餐。权限、价格、恢复和登录流程由既有业务决定，文案不授予权限。Changelog：DR-408 / Pro品牌页v1，原生验证见`tasks/ui-reviews/UR-20261018-pro-brand.md`。

DR-408 r4：固定品牌深色页若位于显式浅色根宿主下，需同时验证系统状态栏；子页environment/toolbar色不能代替宿主样式。Pro状态页仅显示期间临时覆盖，离开恢复用户偏好。固定底栏采用不透明背景，UI测试拖动按可见正文范围避开底栏。


### DR-408 r5 — 翻袋与颗星纳入 Pro（2026-10-19）
用户确认将翻袋解球、颗星公式解球改为Pro，覆盖r1的10＋2分区决定。AngleRoute.requiresPremium与AngleEntry.isPremium同时接入，两种导航路径沿用SubscriptionManager/ProAccessGate。两处品牌页共用12项Pro目录，数量从目录读取；末两项使用同一金色PRO／已解锁标签，删除免费分区。原Figma引导背景、动态字体、价格及购买恢复流程保持。验证见`tasks/ui-reviews/UR-20261019-pro-tools.md`。


### DR-410 — 设置选择可操作提示（2026-10-19）

DR-410 v5（2026-10-29）：按用户反馈，默认布局三点启用，仅提供“使用”，沿页/模式revision事务恢复默认，成功退出编辑，失败保留草稿并显示错误。默认名称继续进入可另存的修改草稿；打开/关闭三点不改草稿，默认与个人动作互斥且锚定对应行；个人模板保留。覆盖下文v1/v3的灰色禁用三点约定，现行TP28及`tasks/table-control-layout/DEFAULT-USE-20261029.md`为真源。

FL-231 / v5.1（2026-10-30）：布局列表子菜单需按实际来源按钮bounds锚定，经过滚动/position的控件优先传Anchor并在最终覆层解析；不可用固定offset补偏差。单行菜单实测操作中心与来源行对齐，多行菜单包含来源行中心，底边受限时按可达性夹取；同时验证原图与点击，不能因原四行菜单碰巧覆盖来源行而认为测量准确。
自定义设置/选择行复用 `BTSelectionIndicator(isSelected:selectedColor:unselectedColor:)`：灰色空心方框/绿色对勾，图标固定占位且读屏状态由父控件提供。`DailyHUDMenuItem.selected: Bool?` 的 nil 是普通动作/导航，false 是未选，禁止把所有 action 行当开关；下级选择/编辑/说明入口显式 disclosure。原生系统开关、Picker、分段胶囊与完成状态图标保留。默认模板的禁用三点与使用默认布局按钮分离，触摸禁用区不能冒泡触发默认布局。
Changelog：DR-410 / v1 / 用户确认的全局设置提示；实现及证据见 tasks/ui-reviews/UR-20261019-settings-affordance.md。

DR-410 v2（2026-10-19）：操作布局编辑浮层只使用深色，工具栏/模板列表/二级菜单继承编辑器局部 dark 环境；controlLayoutHost 不再接收 editorColorScheme，避免页面传入系统浅色。其他设置页面外观策略不变。


DR-408 r6（2026-10-19）：Pro状态页临时宿主主题由UIKit页面willAppear/willDisappear上报，在返回转场开始前恢复用户外观，交互取消后恢复品牌深色；移除子页重复preferredColorScheme，仅保留局部深色环境。不得依赖SwiftUI onDisappear在动画结束后恢复，也不能只在返回页onAppear清除而遗漏取消。验收包含按钮返回、完成侧滑、取消侧滑及系统状态栏的原生截图/录像。 Changelog：DR-408 r6 / Pro返回主题时序。

DR-410 v3（2026-10-19）：所有交互球桌的操作布局统一为固定深色浮动工具条、直接选键、页+正式模式本地模板；默认灰色禁用三点。移除旧组编辑器/底部面板/菜单选键和通用布局管理导航。瞄准点与自定义球形分别注册真实按键并隔离编辑输入；无可编辑键模式不显示入口。v1数据模型仅用于测量迁移，页内恢复另存保留原档；现行模板的使用/修改/置顶/删除校验page/mode。详见 tasks/table-control-layout/LOCAL-ROLLOUT-20261019.md。


### DR-411 — 图谱直接选档（2026-10-19）
两个图谱八档仅左列直接开关，不再在更多菜单重复。BTAtlasTrackButtonStyle(isSelected:)采用现有HUD token，圆角底框、选中勾号/未选加号及按压高亮；球面颜色/打点几何及至少一档保持，八行全显的紧凑行高沿用页面契约。共用教学菜单与自由击球不再追加偏好作用域小字；必要错误/规则原因与教学正文不因此删除。Changelog：DR-411 / v1；验证见UR-20261019-atlas-controls.md。


DR-411 r2 / FL-184（2026-10-19）：用户否定r1宽绿底与勾号。两图谱改为36pt可见中性圆角框、44pt宽命中，取消勾号/加号，常态直接使用HUDStyle.controlBackground；球面明暗及中性细框表达选择，按压用HUDStyle.selectedBackground。局部可点击样式调整先继承同页按键底色，避免叠加用户未要求的符号和大面积高亮。覆盖本节r1样式，菜单精简及业务保持。Changelog：DR-411 v2 / FL-184。

### DR-412 — 瞄准特写同源台呢（2026-10-19）
BTAimCloseupHUD.feltImage可选底图由共享Overlay预取；台呢/球房变化或重新开启时更新，60Hz定位循环不渲染底图。TableFigureRenderer.closeupFelt使用当前liveReference材质和曝光、当前台呢/球房；纯台呢取样不包含球位、置球点或库边。教学卡backdrop默认plainLegacy保持，缓存key包含recipe/clothColor/roomStyle。不得再以历史RGB/albedo直接填色宣称与当前台呢一致；分别对拍真实材质与最终HUD，并看2D/3D实页。
Changelog：DR-412 / v1 / 特写背景由旧纯色改为新版材质缓存；证据见tasks/ui-reviews/UR-20261019-aim-closeup-cloth.md。

### DR-413 — 首页每日清台一次性球堆动效（2026-10-19）
首页入口球堆22pt、原深绿、三角框70%不透明度；首次显示播放1.4秒框淡出/六球散开/归位/框恢复，之后静止。播放标记由首页持有，导航返回不重播；任务随消失/后台取消，Reduce Motion使用静态端点。共享BreakRackGlyph.animationProgress默认0、rackOpacity默认1，其他开球入口保持原样。按钮44pt高度及导航保持，按压复用BTPressableStyle.capsule。
Changelog：DR-413 / v1；用户确认的首页装饰动效，证据与边界见`tasks/ui-reviews/UR-20261019-daily-clearance-icon.md`。


### DR-410 v4 — 设置选择后保留菜单（2026-10-19）
球桌自定义设置菜单中的开关/选档应原位更新并保持展开，允许连续选择与取消；`DailyHUDMenuItem.selected`非nil或`segments`非空的选择行不得被宿主统一追加关闭。动作/导航仍按用途关闭，需在台面交互的工具和换玩法确认不当作普通偏好。返回/关闭/面板外点击保留。回归同时验证连续切换、状态即时更新、偏好重入与明确退出；旧测试应显式关闭后操作球桌，不保留自动消失假设。Changelog：DR-410 v4；证据见tasks/ui-reviews/UR-20261019-menu-retention.md。


### DR-414 — 角度与瞄准显示设置（2026-10-19）
仅角度与瞄准页按“瞄准线→进球线→角度→假想球→3D假想球”排列，管道选项续后。普通球圈与实体假想球互相独立，角度开关仅控制台面数字和角弧，左侧指标保留。showDiagramAngle/showGhostBall共享参数默认true；关闭角度不得清掉两条线的自适应标签输入，缓存须包含角度显示状态。答题页showAngleAnnotations继续原语义。沿用原菜单样式、滚动和选项原位调整，不增加球桌占位。
Changelog：DR-414 / v1；验证与边界见`tasks/ui-reviews/UR-20261019-angle-settings.md`。


### DR-413 r2 — 首页胶囊内循环六球（2026-10-19）
用户最新要求覆盖v1一次性22pt：首页每日/继续清台使用DailyClearanceAnimatedLabel，球堆28pt、原深绿、最小44pt按钮；提框→碰撞减速→停球→沿安全路径归位→落框→静置，12秒循环。文字/箭头使用真实Anchor布局矩形，完整球体与胶囊边界/信息区留1.5pt间隔，所有阶段（含回收和插值）均核避让。Core Animation局部图层播放，不刷新整页；切Tab/离页/后台/Reduce Motion停止并静态码球。共享BreakRackGlyph其余消费者不启用循环。Changelog：DR-413 r2；验证真源UR-20261019-daily-clearance-icon.md r2，未验项目不得沿用v1结论。


### DR-413 r3 — 每日清台球在文字前景（2026-10-19）
用户最新要求覆盖r2避字约束：六球可穿过文字/箭头区域，只与彼此和胶囊边界碰撞。DailyClearanceAnimatedLabel用非交互overlay将球渲染在文字前方；移除文字障碍测量，不改变标题排版/AX与按钮命中。保留28pt球堆、12秒循环和离页/后台/Reduce Motion处理。Changelog：DR-413 r3；验收需看实际穿字前景及点击回归，不能沿用旧避字录像。


### DR-413 r4 — 首页六球等速回程（2026-10-21）
用户反馈回程过快，要求按散开速度回去。散开与沿原路径回收均为5.2秒，取消回程额外smoothstep时间扭曲；提框0.65秒、停球0.65秒、落框0.6秒和静置2.9秒保持，总循环15.2秒。仅作用于首页每日/继续清台装饰按钮，不涉及正式球桌物理与其他开球图标。Changelog：DR-413 r4，覆盖r2/r3的12秒循环；验证边界见`tasks/ui-reviews/UR-20261019-daily-clearance-icon.md` r4。

### DR-417 — 准度仅放大当前瞄准（2026-10-22）
BTTablePlanningControls.allowsAssessmentAimCloseup默认false，仅准度显式开启；assessmentMode仍禁用其他答案辅助。准度由AimCloseupBuilder.currentAim构造只含原球位与方向线的快照，BTAimCloseupOverlay.includesSceneIdealLine设false，不能复用freeAim把假想球/理想出球方向带入考核。沿用近区、方向尺持触、完整避让及页面独立偏好。Changelog：DR-417 / v1，用户授权修改TP33；证据见ACCURACY-POCKET-CLOSEUP-20261022。

### DR-418 · 准度两球中心参考线

准度台面/特写允许实际母球—目标球中心的浅灰细线，独立于当前白色瞄准线与答案图层。AimCloseupSnapshot.centerReferenceLine默认nil，仅准度currentAim填写，投影/避让必须同步消费；不复用理想线路或答案辅助字段。与主瞄准状态一起清理/恢复。[页面合同](../../../tasks/table-page-adaptation/ACCURACY-POCKET-CLOSEUP-20261022.md)。

### DR-419 · 准度特写2R参考圆及i提示

准度特写的targetReferenceRadius=2×ballRadius，只是灰色空心几何基准，不在台面画圆、不填充或按碰撞变色。其他消费者默认nil。准度结果readout显式info.circle；设置说明使用同类图标，保留信息/错误/统计/进度语义。[合同](../../../tasks/table-page-adaptation/ACCURACY-POCKET-CLOSEUP-20261022.md)。

### DR-428 · 准度逐轴打点权限

2026-10-23用户确认准度击球设置默认开放两轴，与出题同名项互斥。BTTablePlanningControls.allowsVerticalSpinEditing/allowsSideSpinEditing及BTSpinPadCard/Overlay/SceneOverlay.allowsVerticalAdjustment/allowsSideAdjustment均默认true；准度另显式开启allowsAssessmentSpinEditing。共享默认不改其他页面；盘面与回中由宿主同样限制锁定轴，不能仅禁方向键。逐轴冻结、实际物理与记录合同见tasks/UI-IMPLEMENTATION-SPEC.md的DR-428及ACCURACY-SHOT-SETTINGS-20261023页面卡。


### DR-435 · 训练设置恢复默认

`BTTrainingSettingsResetSection(action:)` 位于训练Form/List末尾，采用原生Section、主题色次级动作和至少44pt整行命中。action仅恢复本页草稿；反馈由页面自己的BTRuleNoticeCenter/BTToastBanner呈现，离页清理。开始/重新开始沿既有确认路径保存，取消不写偏好；生成中禁用。首次加载与恢复共享各页默认值。自定义球形模板管理页不加，不清除记录、额度、球形模板、布局或全局显示偏好。现行真源TP20，验证范围见TRAINING-SETTINGS-RESET-20261026。
Changelog：2026-10-26 / DR-435 / 统一训练设置恢复入口v1。

### DR-436 · 练习袋口与直接出杆

2026-10-27 DR-443覆盖两球袋口时长：两球/三球改为蓝当前、绿下一均常亮，同袋分半；仅该部分覆盖下述历史DR-436，其余页面及直接出杆保持。API见`UI-IMPLEMENTATION-SPEC.md` DR-443，现行TP14/24为准。

准度/分离角/两球按新题身份触发一次3秒袋口反馈，同题重打/回放/刷新不续时；两球使用共用targetTint蓝短亮及continuationTarget绿常亮（r3用户指定第二袋绿色；其他教学secondRole青不改）；DR-436 r2按用户纠正，第一目标袋必须与其他选袋场景一致，不能因需要区分第二袋而另换首袋色，同袋3秒后回第二袋色。`setPocketRoles(..., confirmsSelection:)`将角色状态与选袋事件分开；新增色变体必须预制，禁止挂载后改共享材质。分离角/两球与准度固定直接标准出杆，不含1.5秒揭示等待或运杆。`BTTablePlanningControls`不再提供allowsAssessmentRehearsal，页内菜单不显示运杆，只在我的设置保留；rehearsal忽略旧页内覆盖，默认关闭。现行真源TP13/14/19/27；验证见PRACTICE-SHOT-FEEDBACK-20261026。
Changelog：2026-10-26 / DR-436 / 题目高亮事件与统一运杆设置。

### FL-207 — 内部评分与用户展示分离（2026-10-26）

两球2D/3D自由走位仅展示最终得分，删除侧栏与结果提示的详情入口，不展示分项或计算公式。算法研究、开发记录和诊断字段不自动成为产品说明；评分算法调整不授权新增用户展示。回归实际点击旧入口，确认无详情弹窗与错误按钮语义，最终得分及后续流程仍可用。覆盖DR-433/434原两球详情合同，现行TP24为准。

### DR-437 · 训练设置方向与少球标题

iPhone训练设置含三点菜单重开入口统一为完整竖屏设置页，复用训练前设置样式、实色背景及顶部导航，不显示半屏弹窗、拖动条或底层球桌；关闭恢复球桌横屏；方向由既有宿主控制器按设置状态切换，不重建题目或提交草稿。iPad沿现行适配。已知球数上限较少且球库之外空间足够时允许标题单行；仍保护返回/更多/状态和球库，容量不足回退既有标题适配。现行TP03/04；验证见TRAINING-SETTINGS-ORIENTATION-20261026。
Changelog：2026-10-26 / DR-437 / 训练设置方向与少球标题允许条件。


### FL-209 — 设置选项复用完整行布局（2026-10-26）
参考已有训练设置时，复用原生Form、Button行、指示符及内边距关系，不能仅复用勾选图标。44pt触点校验以最终可点击行计，不在列表内容上无条件追加44pt最小高，再叠系统留白。保留整行命中和单选/多选语义，用同尺寸原图比较实际行距；纯布局修复不改业务规则。Changelog：FL-209 v1；本次范围与证据见UR-20261026-multi-ball-spacing。

### FL-210 · 参考完整设置页不能只修方向（2026-10-26）
用户要求“这种效果”时须匹配页面承载形式、背景和导航，方向断言通过不等于视觉通过。DR-437首轮保留sheet导致竖屏球桌透在半屏设置下，用户退回。修复将设置替换桌面显示，模型及生命周期留在稳定容器；验收同时断言竖屏、顶部导航、桌面控件退出显示，并检查原生全屏截图、取消保留当前题、重新开始恢复横屏。Changelog：FL-210 / DR-437 r2。

### DR-438 — 练习 Pro 模式与动作（2026-10-26，r2）

`BTTrainingModePicker(count:isPremium:freePractice:)`提供限题/自由训练选择；「持续练习」常驻 BTProBadge，非会员闭锁，会员开锁，选择状态由分段高亮表示。整项点击由调用方处理选择或购买意图。用户修订：开始、重新开始、再来一局、重新开球保持纯文字，不加PRO胶囊；触及额度限制时点击直接进入会员页，取消保留现场。额度和授权在实际业务入口检查；只对自由训练选择保留锁标。Changelog：DR-438 r2 / 纯文字动作与自由训练锁标。


2026-10-27 DR-438 r3：首页每日／继续清台入口删除免费额度与 Pro 说明行；每日2D/3D结束动作复用 DailyConfirmationCard 的实色浅深底板和淡绿主按钮，单操作可省略标题与第二动作。既有双按钮确认布局、结果信息位置、额度及回调不变。
Changelog：DR-438 r3 / 每日入口文案与结束动作表面；验证见 tasks/ui-reviews/UR-20261027-daily-result-style.md。

### FL-211 · 既有瞄准特写优先最小扩展（2026-10-26）

用户说“现有特写加一个标注”时，复用原承载大小、位置、图层与交互，只扩展标注数据和绘制。不能只复用球图绘制就新建大弹窗、图例说明和关闭/重看流程。瞄准点提交后的标准点是P10局部差异，不推广到其他训练；当前合同见tasks/table-page-adaptation/AIM-POINT-RESULT-CLOSEUP-20261026.md。

### DR-441 / FL-212 · 少球球库的相对尺度

共享Palette按未缩放桌宽的15球参考选36/34/30/25pt基础档，再用真实球数及障碍求解。少球只缩短整条球库，不能因能放下就取最大球径；保留25pt下限、固定槽位与既有命中，尺寸不回流Foundation。UI验收同时看相对桌宽、真实缩窗/恢复和点击，容量测试不代替视觉比例。现行TP05及UR-20261026-palette-proportion为真源。

### DR-444 — 球角色颜色（2026-10-27）

真实选球角色统一消费`BallRoleStyle.current/next/upcoming`：天蓝#56BFF5、金黄#F6C65B、淡紫#C3A4F4。SwiftUI/UIColor/袋口材质同源，旧btPlanRole/firstRole别名仅作兼容；第三球虚线且无第三袋。当前编辑选择复用current色但不凭此新增目标袋；真实球体/轨迹/答案及动作库静态图不换色。普通短亮时序和持久角色仍按宿主区分。用户最后截图反馈：P05/多球不显示桌内三角色按钮和实体球角色圈；球库点已选球切换角色焦点，长按可清除P05未锁定角色。旧planning.roles不再渲染，其余自由布局保持；现行合同和验证见球桌规范TP06/14及BALL-ROLE-COLOR-AND-PLAN-THREE-20261027。

### DR-446 / FL-214 — 规划上一步与球库角标（2026-10-27）

Changelog：2026-10-27 DR-446 v1。多步规划明确记录球/袋业务游标；上一步由当前步骤计算，不用最后一次点击或最后非空字段。第三球返回第二袋，顺延后先补第二袋，返回不清草稿，承接锁不可跨越。固定题不强加可编辑球序。BTTablePlanningControls新增showsPaletteRoleNumbers（默认false），两球/三球启用；BTPaletteRoleNumber与多球共用右下overlay，固定槽位不变。所有动态球库移除持续绿色选中/组别底，角色圆圈/已完成淡化保留；球权取业务固定身份源。验证必须包含真实顺延、回退、重复换袋及锁边界。

### FL-215 — 持久角色样式与点击反馈分离（2026-10-28）
移除球库持续绿底时，保留合法手动选球的原TableBallPulse短暂放大定位。`AngleTrainingScene.confirmBallSelection(key:)`统一脉冲及选择确认；普通选球自动配袋的视觉可保留，但同一操作不重复触感。持久角色袋使用`confirmRolePocketSelection(at:)`只确认事件，不覆盖双色材质。业务守卫和保存成功后调用，重复有效手动点击可再确认，普通重绘／上一步／非法输入不确认。球库与台面入口分别验；固定题仍只读。模拟器回调计数、动态渲染与真机手感分别报告。
Changelog：2026-10-28 / FL-215 / 选择事件反馈护栏v1。


### DR-448 — 训练设置按业务裁剪与 iPad 导航

训练设置复用Form外观和草稿事务，字段、顺序及默认按各训练任务决定；持续练习沿用原自由训练Pro规则，综合档不改变抽样概率。两球轨迹/自由各自保存配置与演示偏好，自由模式出题不受隐藏杆法筛选影响。四个设置组件隐藏系统Tab栏，原生principal居中标题、topBarLeading返回、topBarTrailing开始；iPad顶部Tab栏可遮住AX仍判为居中的标题，因此须同时核原图、标题可见和Tab栏隐藏。模板管理标题选择球形。详TRAINING-SETTINGS-REVIEW-20261028及现行TP03/20；测试状态以任务卡为准。

### DR-405 v1.8 · 自定义球形真实球组（2026-10-28）

自定义球形最多15目标球、母球另计，1–15号每号一颗；编辑球库已有球点击仅选择，新增/保存/开始均守同一规则。旧重复/超限模板可读可编辑修正，不自动删球；同步兼容与新保存校验分层。仅该页业务变更，布局与其他编辑器保持。Changelog：DR-405 v1.8；现行TP34及tasks/table-page-adaptation/CUSTOM-FORMATION-UNIQUE-20261028.md。


### DR-405 v1.10 · 自定义球形指定标题断行（2026-10-28）

`BTTablePageTitle`与`BTTablePageTitleLayout`新增`preferredLineBreak: Int? = nil`，显式字符切点生成上下两行且无中列；nil/非法切点仍按旧短标题、均分及奇数中列合同。自定义球形标题「4443球形」传4，得到4443／球形；预留宽60pt、字体、完整AX名称不变，其他页面不启用。现行组件合同见UI-IMPLEMENTATION-SPEC DR-405 v1.10，源于FL-223用户反馈。


### DR-451 · 逐杆走位评分按需明细（2026-10-29）

用户最新授权覆盖FL-207禁止两球详情的局部决定。两球自由／三球／多球规划在2D/3D提供ⓘ；按角度、球距、空间、总分展示冻结结算，零分原因与旧档缺项如实说明；分离方向尚未启用。`BTScoreDetailsButton(detail:identifier:label:)`提供44pt命中与页面持有的冻结详情面板；`DailyConfirmationCard.scoreDetail`默认nil，仅多球失败显式传入。其他消费者保持。Changelog：DR-451 v1；合同与验证见POSITION-SCORE-DETAILS-20261029页面卡。


DR-451 v3（2026-10-29）：用户反馈宽度与上库内沿对齐。评分详情改用BTScoreDetailsOverlay，普通宽220pt、标签/数值两列、内容自适应高度；2D基于未缩放playfield的上内沿定位，3D沿用稳定HUD基准；原因长时内容可滚动、关闭按钮保留44pt。页面持有冻结详情，短提示过期不关闭。仅替换本次评分详情alert，不推广其他弹窗。验证见POSITION-SCORE-DETAILS-20261029页面卡。

### DR-447 r3 · 长参考路线与特写细基准（2026-10-29）

`TrajectoryStyle.TrainingAssist.routeReference`仅用于中杆参考、对应图例及测量线／拖动球；`centerReference`保留特写圆、球心线、固定垂线和准度台面细线的现有颜色。按用户认可的实际视觉层级校准，不能因共用旧token把已满意的细线一起改暗；白色实际／瞄准、橙色目标及可见性合同保持。Changelog：DR-447 r3，现行TP22与REFERENCE-GRAY-20261029为真源。

DR-451 v4（2026-10-29）：评分详情标题15pt、分项14pt、关闭15pt；关闭Button的frame/background/contentShape位于label内，实际触区全宽且至少44pt。遮罩点击关闭并消费触摸，面板内空白不触发遮罩；描边不参与命中。宽220pt与上库定位不变。用户反馈及测试见评分明细页面卡。


### 2026-10-29 · 标题容量策略接口

BTTablePlanningControls.maximumPaletteCount为可选页面容量上限；nil保留旧标题策略，明确小于15启用最多6显示单位和真实剩余宽判定。DailyLayoutMetrics.Palette.capacityCount只参与容量/障碍预算，targetCount仍为渲染名单；capacityWidth不可反馈扩大桌框或缩小球径来迁就标题。2D/3D各一单位；2026-10-29截图反馈后，瞄准点按1球容量采用单行，只有4443显式切点保持。现行真源TP04/05及`tasks/table-page-adaptation/TITLE-CAPACITY-20261029.md`。


### DR-446 r2 · 球库选中球面正常亮度

有色选中圈/有效角色圈对应的球面使用完整亮度，不能再叠加在桌状态的透明度压暗；已完成/已进袋的淡化与球体自身高光保留。现行TP06及PALETTE-SELECTION-20261029页面卡记录范围和验证。Changelog：2026-10-29 / DR-446 r2。


### DR-405 v1.11 · 自定义球形本机续练与删除确认

CustomFormationLibrary.practiceSession(for:)读取逐owner/模板进度；CustomFormationSession在稳定状态原子保存球位/球身份与trainingInput，退出截止回调。原“开始练习”自动恢复，不新增按钮；编辑不覆盖练习，改名保留、初始球形改变/复制重开。删除用presenting绑定的居中原生alert，显示模板名及取消/删除。仅本页合同，进度不加入模板云同步。Changelog：2026-10-29 / DR-405 v1.11 / FL-230；验证见CUSTOM-FORMATION-PROGRESS-20261029页面卡。


DR-451 v5（2026-10-29）：用户确认评分详情标题前加小号同色info.circle，移除底部关闭按钮及高度预留。宽220pt、标题15pt、分项14pt和上库定位保持；面板外点击关闭且不穿透，内部文字/留白保持展开，辅助功能escape保留。仅影响两球自由／三球／多球规划共用评分详情，验证见POSITION-SCORE-DETAILS-20261029页面卡。


DR-451 v6（2026-10-29）：用户截图要求分项与总分分开；仅在前三项之后、走位分之前加系统淡色细Divider，沿内容左右边缘对齐。保持标题ⓘ、220pt宽度、15/14pt字号、外点关闭/内点保持及冻结评分；分隔线不参与辅助功能朗读。 验证见POSITION-SCORE-DETAILS-20261029页面卡。


DR-451 v7（2026-10-29）：用户要求详情总分行由“走位分”改为“得分”，与侧栏“本杆得分／上杆得分”保持同一概念，避免被理解为新增指标。共用formatter的正常、直接0分和旧档缺分项三分支统一更新；分隔线、布局、关闭与评分计算保持。 仅文案，验证见评分明细页面卡。


DR-451方向系数补充（2026-10-29）：适用的三球首杆/多球滚动三球组合首杆增加“分离方向系数”两列行，位于出杆空间分之后；Divider按最终“得分”标签定位，不能假设固定第4行。220pt/15pt标题/14pt分项和外点关闭合同保持；两球残局不增加系数行。详tasks/MIDDLE-POCKET-DIRECTION-20261029.md。


DR-451 v8 / FL-204补充（2026-10-30）：`BTScoreDetailsButton.minimumHeight`默认44pt；仅三球得分侧栏按用户间距反馈显式32pt（Spacing.xxxl），宽度至少44pt，完整label/contentShape仍位于Button内。三球内容按自然高度测量；r4按实际高度给语义组边界2–8pt留白、本题均分至本杆2–4pt，其余组内2pt，不把空余高度平均摊给所有行；这是本页紧凑读数入口例外，不推广两球/多球或一般动作按钮。复验同时核首末信息在视口、相邻命中不重叠、两项详情各自可达；不靠隐藏滚动条或重叠热区制造通过。Changelog：DR-451 v8，验证见三球页面卡2026-10-30节。

DR-451 v8 r2补充：三球进度仅显示原字号1/15或自由题号，“题目”保留AX语义，移除重复可见标签以回收一行；最小屏首杆数值必须完整，不能以大屏通过覆盖小屏裁切。

### DR-442 r2 · 多球规划首杆明确选择

2026-10-30：仅多球规划启用`PositionPlayViewModel.practiceRequiresExplicitAim`（默认false），不自动选球/袋、不为手选新球配袋。Controller.CurrentSelection保存确认的①及袋：中八开局为空、追分只固定①；两者先确认首袋再继续后续规划。新选择/重开/承接/重打/检查点须保持同一确认状态；已有计划旧档保留，未规划开局不把旧推荐当确认。页面合同/验证见MULTI-BALL-OPENING-20261030。Changelog：DR-442 r2。


DR-451 v9（2026-10-30）：用户明确“就标题居中，下面的不动”。仅将共用评分详情的ⓘ与标题作为整体水平居中；分项左对齐、分值右对齐、分隔线、15/14pt字号、220pt宽度、定位及关闭行为保持。 Changelog：DR-451 v9；证据见评分明细页面卡本轮节。

FL-204三球r4补充（2026-10-30）：用户否定整列统一2pt的拥挤效果。无溢出、热区不重叠只证明可达性；原图还须核对信息分组与视觉层次，不以自动化通过代替用户体验。


### DR-442 r3 · 多球返回选择权限（2026-10-30）
多球当前球袋承接不再锁定，上一步可到第一袋/第一球（追分跳过球步骤）；首球编辑时点击旧后续角色按重新指定①处理，清除依赖。已完成评分/球位不变，旧lockedPocket字段仅解码兼容，不恢复宿主锁。P05锁定规则保持。Changelog：DR-442 r3；验证见MULTI-BALL-BACK-20261030。

### DR-454 · K球／解球顶部库序母球

Changelog：2026-11-01 v1。`BTTablePlanningControls.headerTrailing`改为可选`(CGFloat) -> AnyView`，宿主传当前`plan.diameter`；仅K球／解球使用，默认nil不变。`PracticeRailSequence.cueDiameter`与旁侧球库同径；色块下方无可见数字，完整库序AX标签保留，紧凑候选只收紧色块／间距。现行合同及验证见KICK-KBALL-FEEDBACK-20261031第三轮。

DR-454 r2（2026-11-01，覆盖v1色块合同）：`PracticeRailSequence`的方块边长与`cueDiameter`相同，BTRadius.xs圆角、btSubheadlineSemibold深色居中序号；ViewThatFits仅收紧间距及块间箭头，保留母球后的箭头，不再缩小色块。API不变。验证见集中反馈卡第四轮。

### FL-236／DR-454 r3 · 相邻等大提示的下沿
2026-11-01 Changelog：K球／解球的母球及方块与球库球面下沿对齐，DailyTemplateHeader复用球库末行位置而非顶部空白中心；原生审查同时核下沿及无重叠，角色角标不作为球径尺寸基准。仅两个显式trailingContent消费者。

### DR-456 · 可选末库（2026-11-01）
PracticeRailSequence.lastRailOptional默认false；启用时仅末块四边白虚线、不加文字，保持同径／数字及下沿，AX加可选。解球N>1、K球启用；不可将解球一库标为可选。业务判题与版本见集中反馈卡第六轮。

FL-238：固定宽度球桌侧栏的短要求不可直接拼入解释性括号，优先用已确认图形语义及AX；必须原图核对省略号，AX含完整文本不证明可见文本完整。


### DR-457 · 解球首答参考与重打实际线（2026-11-01，参考部分已被r2覆盖）
解球新题以当前杆向、中杆、默认2m/s计算完整母球灰虚线；方向变化更新，力度/打点不改变基准。首次有效保存提交后不恢复基准，重打显示最近一杆实际母球白虚线，下一题重建。2D/3D与恢复共用首答事实。K球要求文字不含“末库可选”，虚线框及AX语义保留。页面专属合同／验证见`tasks/table-page-adaptation/KICK-KBALL-FEEDBACK-20261031.md`第七轮；共享组件默认不变。
Changelog：DR-457 v1；已应用至swiftui-design-system本条、UI-IMPLEMENTATION-SPEC及解球页面卡。


### DR-458 · 翻袋练习与默认兼容的共享扩展（2026-11-01）

`PracticeRailSequence.observedBallKey/observedBallLabel`默认母球，翻袋显式目标球；保留同球库球径、色块及下沿基准。`GeometricReferenceTool.updateForBank(identity:target:firstSegment:)`以目标球为起点、第一指定主库段中点为初值，共用1–5库拖动与快照。`BTTeachingTablePage.supplementalDetail/supplementalDetailTitle`默认nil／本题要求，显式绑定时使用`BTScoreDetailsOverlay.heading`；原评分详情默认标题和行为保持。翻袋其余功能复用双尺、打点、指定袋、短提示、设置及球桌适配。业务差异、当前原生验证和未验范围见`tasks/table-page-adaptation/BANK-PRACTICE-PLAN-20261101.md`，不以API注册代表跨页验收。

### DR-452 r2 — 历史K球答案保护（2026-11-01，已被r3覆盖）
K球所有阶段关闭中杆中力参考生成与图例，不能沿用两球／解球首答前参考规则；重打仅显示上一杆实际线路。测量与末库虚线框保留。此条替代DR-452初版的自动基准展示，不影响解球DR-457。Changelog：DR-452 r2，现行合同见K-BALL-20261029。


## DR-459 · P05推荐落区、球下角色圈与底部动作（2026-11-01）

用户确认2cm采样、同侧、切角≥5°并同时要求选中球下加圈、上一步/回放下移。P05使用`PlanThreeComfortRegion`采样ShotComfortScore（85分轮廓），有效袋口瞄准点统一用于舒适度、切角、方向和遮挡；第三球同侧及5°使用半平面裁剪。此为简化几何推荐，不承诺下一杆物理可达，也不修改三球走位原评分。`SolveRegion.sampled(SampledSolveRegion)`以世界XZ米存储裁剪网格，填充/外边界/求解SDF共用；支持不连通区域，空区域不退回旧扇形，自绘约束仍优先。

`SceneStroke.roleRing(role:)`复用原多球环的几何/材质，P05与多球共用；其他页不自动开启。P05下部两动作使用`BTTeachingInstrumentLayout`和`BTHUDCompactAction`，保留原自由布局ID/动作/权限，个人布局不重置。现行范围与证据见`tasks/table-page-adaptation/P05-PLAN-THREE.md`及`tasks/ui-reviews/UR-20261101-plan-three-region.md`。

### DR-452 r3／DR-457 r2 — K球保留、解球取消中杆参考（2026-11-01）

用户纠正指代：K球恢复首次有效提交前中杆2m/s基准与图例；提交后及同题重打不恢复，换题重新生成。解球所有阶段关闭中杆预测，在异步计算入口前退出；调向、切视图、后台恢复及保存失败不得重新显示。两页重打实际线路、测量、判题保持。此条覆盖上文DR-452 r2与DR-457 v1的预测范围，不改共享组件默认。Changelog：DR-452 r3／DR-457 r2，合同及验证见KICK-KBALL-REFERENCE-CORRECTION-20261101。


### DR-458 r2 · 翻袋关闭中杆中力预测（2026-11-02）

按用户纠正，翻袋与解球关闭中杆中力预测，K球继续保留。翻袋主动测量、球心细线、瞄准特写、提交后真实轨迹和重打目标球路线保持；新题、换题、视角切换和关闭测量都不恢复预测。详见`tasks/table-page-adaptation/BANK-REFERENCE-REMOVAL-20261102.md`。


### DR-460 · 两页开球玩法与静默呈现（2026-11-02）
BTTablePlanningControls.breakGameSelection可选Binding<Int>、默认nil；显式接入才加入同款玩法子页。BreakFlowRunner.gameSettingItems只提交下一局偏好，不触发开球；actionRequiredMessage仅返回需处理错误。P05开球与解/方向尺由真实breakRunner阶段决定；正式composer与P05同左上重开/右下开球、实际停稳自动结束，其他宿主默认行为保持。Changelog：DR-460 v1，范围/验证见BREAK-UNIFICATION-20261102。

### DR-460 r2 · 走位求解开球同款接入（2026-11-03）

覆盖v1的“仅提交下一局偏好”：正式composer、P05及本次Silu的breakGameSelection setter调用宿主selectBreakGame，选择即进入／更换待开球球架，忙态禁止；Silu独立保存玩法并开启autoDeliverOnSettle，左上开球／重开，普通约束工具下移至尺区，停稳恢复，无取消／完成菜单。共享Binding与runner默认不改；内部取消保留。Changelog：DR-460 r2；现行TP19及SILU-BREAK-20261103记录范围与证据。

### DR-462 · 无母球教学的显式能力配置

Changelog：2026-11-05。BTTeachingTablePage的objectObservationOnly=false、allows3DPaletteEditing=false、onPaletteTap=nil均保留旧页默认；进球容错角显式开启前两项并提供选球闭包。ShotPlayerCameraButtons.observationOnly=false / observationTargetAvailable=true，开启只提供全局/目标观察。无母球场景不伪造沿杆或第一人称；本页固定控件/两项菜单为用户指定差异，不推广其它教学页。验证见POCKET-TOLERANCE-20261105页面卡。


### DR-464 · 可编辑球库跨相机模式

Changelog：2026-11-12。覆盖DR-462的球库模式开关：移除`allows3DPaletteEditing`，共享教学壳按宿主`paletteEnabled`与实际添球回调授权；FreePlay的可编辑球库独立于普通仪表临时俯视禁用。2D/3D/已有临时俯视均能点按或拖入，投影取可见renderer，松手重采样并清预览。固定题、球数/实例/目标及忙态限制保留，无相应相机的页面不增入口。现行TP06，证据见PALETTE-CAMERA-20261112。


### DR-465 · 连续调参期间动作状态稳定

Changelog：2026-11-12。FreePlay共享宿主以整段力度／方向手势＋末次计算驱动依赖预览的动作禁用，不直接随单次`isComputing`翻转。输入尺保持原可操作权限；拖动期间击球文字稳定，松手仍等待才显示计算中。保留完整物理预览和最新意图击球守卫，后台撤销手势。现行TP15，实施／验证范围见`tasks/table-page-adaptation/SHOT-CONTROL-STABILITY-20261112.md`。

### DR-436 r4 · 重打再次提示原目标袋（2026-11-16）

用户新决定覆盖DR-436的“同题重打不续时”：成功重打后短亮目标袋即时重新亮3秒；其他同题重绘/回放仍不续时。`AngleTrainingScene.remindTargetPocket(at:)`仅接受现有`.target`，无额外触感；不改变常亮角色袋、自由瞄准或空目标。独立准度/分离角/瞄准点及PositionPlay在成功恢复末尾调用，多球自主从存档重打的控制器备用路径同样接入；不挂在重绘/恢复通用入口。现行TP14与范围证据见`tasks/table-page-adaptation/RETRY-POCKET-20261116.md`。

### DR-470 · 空间页面抬杆（2026-11-26）

自由扎杆与跳球及两答题页复用`BTSpatialElevationWheel(value:enabled:width:onNudge:identifier:)`。横尺下方显示角度，内部沿BTAimWheel连续0.20°/pt；调用方提供可编辑阶段、实际可达角度和页面标识。布局身份`shot.elevation`沿TP28；默认位置在回放右侧，不能重写用户模板或把参考图中的3°当默认值。真实球杆可达性消费`SpatialCueElevation`，实际空间路线消费`SpatialShotRendering`；抽取不改变原算法。


### DR-471 · iPad真实缩窗回程的背景安全区（2026-11-26）

BTTeachingTablePage对UIWindow与SwiftUI GeometryReader之间的额外安全区差值使用safeAreaPadding，保留HUD避让，同时让ignoresSafeArea的球房/SceneKit背景填满窗口。普通padding会在最大化后留下32点顶部黑边。验收同时核系统窗口、内容尺寸和真实SCNView，允许系统合法改变外层content安全区，禁止以其变化替代渲染区验证。v73 b5-close-r3双答题页及旧自由页实际缩窗→最大化3项UI通过；共用相机77项单元通过。原失败FL-288及原图保留于tasks/spatial-v73/evidence/B5-close-r1；最终证据B5-close-r3。

### DR-484 · 普通进球线与正式2D缩放边界（2026-11-30）

`AngleTrainingScene.updateVisualization(..., pocketLineExtent:)`默认`.angleDiagram`保留教学延长，普通分离角/两球/三球/K球练习显式`.targetBall`。不以角弧／标签显隐代替用途。正式2D的SCNView使用实测中央舞台、放大仍裁在该区域；3D全窗口，临时俯视独立。外围复用现有地毯资源，场景身份与球位不变。TP16/22与API说明已同步；证据与未验边界见`tasks/table-viewport-lines-20261130/RESULTS.md`。

### DR-493 · 准度三项练习目标袋常亮（2026-12-04）

角度、瞄准点、准度当前题目袋复用 `setPracticePocketRoles(current:next:nil)` 的天蓝预制材质；新题仅 `confirmRolePocketSelection` 保留确认触感。重打不启动短亮，切视角／后台不清常亮，换题替换目标。这三页覆盖DR-436 r4的短亮范围；全局三秒常量、其他消费者、TP24文字提示和固定题目权限保持。验证真源 `tasks/persistent-pockets-20261204/RESULTS.md`。


### DR-127 r3 · 周卡「今天」与训练状态（2026-12-05）

仅训练首页周卡：当天标签用“今天”，当天或已训练的圆点均使用原 TrainingPhotoStyle.completed 实心/同色描边；仅有训练记录时显示勾。当天训练后仍保留“今天”。不新增文字胶囊，保留七列、圆径、字号和既有日期刷新及数据口径。Changelog：DR-127 r3；用户确认及本轮验证见 `tasks/weekly-today-20261205/RESULTS.md`。


### 训练分享长图与操作面板（DR-069 r2，2026-12-05）
导出画布固定 375 pt 宽及独立字阶；缩放预览时布局宽高与显示变换共用比例，不把未缩放高度留给滚动容器。操作界面遵循 Dynamic Type，以内容容量决定换排，标签不逐字断行；低高度让操作区独立滚动并保留预览空间。所有导出入口冻结同一份外观选择，忙时互斥；微信返回只恢复可操作，不代表发送成功。真实二维码必须验证最终编码图可识别且落地地址有用，禁止装饰假二维码。Changelog：2026-12-05 / DR-069 r2；验证以任务 W2/W3 证据为准。


### DR-408 r7 · Pro 权益分组（2026-12-05）

覆盖旧连续编号目录：购买页与已开通页共用`ProBenefits.groups`，按训练、动作库、练习·准度/控球/走位/进阶、记录排列。日清与蛇彩分开；走位规划工具、翻袋与颗星工具合并；记录与统计分列。保留`ProBenefitsSections(isUnlocked:)`、原深色品牌色/动态字体/600pt上限及购买恢复生命周期。共同额度与双视角说明一次呈现，不因文案调整更改权限。Changelog：DR-408 r7；验证状态见`tasks/pro-benefits-20261205/RESULTS.md`。


### 头像性别角标（DR-403 r2，2026-12-06）

ProfileAvatarView共用男蓝／女玫红底色：Color.btGenderMale包装UIColor.systemBlue，btGenderFemale包装systemPink；保留动态系统外观，不硬编码其RGB。白色符号、圆描边、20/24pt尺寸与未设置不显示保持。此为本次明确产品选择，不能根据头像或昵称推断性别。Changelog：DR-403 r2；验证见tasks/gender-colors-20261206/RESULTS.md。

DR-403 r2追加：用户要求所有收藏爱心同款玫红。Color.btFavorite包装systemPink，覆盖我的入口、两种动作卡已收藏态、详情已收藏态及收藏空态；未收藏灰/白空心保留。BTEmptyState新增iconColor: Color = .btPrimary，图形及15%底圆同源，仅收藏页显式传btFavorite，其余消费者默认不变。Changelog：2026-12-06 / DR-403 r2。


### 我的页菜单图标（DR-403 r3，2026-12-06）

用户确认彩色图标＋同色浅底。ProfileMenuRow保留32pt圆/40pt占位/16pt图形与行布局，统一medium字重的简洁SF Symbols；收藏heart.fill、个人person、目标target、会员crown、设置gearshape、数据externaldrive、安全lock.shield、关于info。列表皇冠改为平面符号，顶部冠球及其他Pro图不变，覆盖DR-401旧订阅行共用写实皇冠要求。配色：收藏btFavorite、个人/数据btProfileInformation（复用btOverviewDuration）、目标btPrimary、会员btPremiumForeground、设置btProfileSettings、安全btProfileSecurity、关于btProfileAbout。圆底由同一前景色派生，浅10%／深18%。三个新资产提供浅深色；头像性别与全App收藏语义不变。

BTIconBadge追加backgroundColor: Color? = nil，nil保持原Tint底色，前景覆盖参数不改；只有明确菜单调用成对传入。其他消费者默认行为不变。Changelog：DR-403 r3；证据见tasks/profile-icons-20261206/RESULTS.md。
