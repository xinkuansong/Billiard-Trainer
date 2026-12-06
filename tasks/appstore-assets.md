# App Store 资产清单

**2026-12-03 准备进展**：已核对永久会员代码入口并准备[商品字段与审核说明](launch-20261110/StoreKit-商品核对表-20261123.md#2026-12-03-永久会员填表稿未写入后台)。隐私政策、用户协议和支持页本轮匿名 HTTPS 均返回 200，标题与 CuePhys/公司身份对应，均含 `contact@youbilliards.com`（[验证记录](../output/apple-release-prep-20261203/public-links.json)）。后台填写、正式截图、审核访问和最终候选包验证仍未完成；微信登录由另一个会话处理。

> **负责角色**：DevOps/Release
> **完成时机**：P8 T-P8-09 前全部准备完毕

---

## 一、截图规范

### 必须上传的尺寸

| 设备 | 本项目可选分辨率（竖屏） | 示例设备 | 用途 |
|------|--------|----------------|---------|
| 大屏 iPhone | 1320 × 2868 px | iPhone 16 Pro Max | 首选 iPhone 组 |
| 大屏 Face ID iPhone | 1242 × 2688 px | iPhone 11 Pro Max / XS Max | 未提供上一组时使用 |
| 13 英寸 iPad | 2064 × 2752 或 2048 × 2732 px | iPad Pro | 当前 App 支持 iPad，需提供此组 |

> 横屏使用同组对调后的尺寸。五张为项目的内容计划。[Apple 可接受尺寸](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) · [11 月首发核对表](LAUNCH-READINESS-20261109.md)

### 截图数量

- 每个尺寸：**5 张**（最多 10 张，建议 5 张聚焦核心功能）

### 截图内容脚本（5 张）

| 序号 | 标题文案 | 展示内容 | 所在功能 |
|------|---------|---------|---------|
| 1 | **系统化训练，告别碎片练球** | 动作库分类列表（带 BTDrillCard）+ 球台动画 Drill 详情 | F1 |
| 2 | **记录每次练习，追踪真实进步** | 训练记录界面（Drill 进球数输入 + 实时成功率） | F5 |
| 3 | **专业训练计划，循序渐进** | 官方计划详情页（L0→L1 入门计划周次展开） | F3 |
| 4 | **判断切入角度，对照答案** | 角度测试界面（球台出题 + 答案动画高亮） | F10 |
| 5 | **完整训练历史，一目了然** | 历史日历视图（高亮日期 + 统计折线图） | F6/F7 |

### 截图制作规范

- **不添加设备边框**（App Store Connect 可选择是否加边框，原始截图不加）
- **顶部文案**：深色背景，白色/浅色大字标题（使用 `btLargeTitle` 样式）
- **底部内容**：App 实际界面截图（使用 `xcrun simctl io booted screenshot` 或 `make screenshot`）
- **文案语言**：中文（主要面向中国区用户）

### 截图生成命令

```bash
# 在目标模拟器运行后执行
make screenshot SCREEN=1  # 截取并保存到 build/screenshots/screenshot_1.png
```

---

## 二、App 基本信息

### App 名称

```
CuePhys
```

> 限 30 字符。首发正式名称使用 CuePhys；现有 App Store Connect 记录 `6761309682` 已保存 `CuePhys - com.youbilliards.cuephys`。介绍页可用“CuePhys：台球训练”。

### 副标题（Subtitle）

```
台球训练、瞄准与走位练习
```

> 限 30 字符。显示在 App 名称下方，有助于 ASO。

### 类别

- **主类别**：健康健美（Health & Fitness）
- **次类别**：体育（Sports）

---

## 三、App 描述（中文）

### 完整描述（≤ 4000 字符）

```
今天到球馆练什么？在 CuePhys 里挑一个想练的动作，加入今天的安排，也可以跟着训练计划开始。练完一组，记下成绩和心得，下次打球时再翻出来看看。

想练瞄准，可以在角度训练里判断目标球的切入角度，再对照答案。想练母球走位，可以从「分离角与走位」开始，观察母球碰撞后的方向。

用游客身份就能开始基础训练，记录保存在这台设备上。登录后，你可以选择是否开启训练记录云同步，也可以决定是否把先前的游客记录加入账号。

CuePhys 提供可选的一次性购买永久会员。
```

### 简短描述（Promotional Text，100 字符内，可随时更新）

```
到球馆前选好今天要练的动作，打完记下成绩和心得。两次练球之间，也可以打开角度训练，试试自己判断切入角度的眼力。
```

---

## 四、关键词（ASO）

> 限 100 字符，用英文逗号分隔，不重复 App 名称中的词。

```
桌球,练球,准度,杆法,母球,切入角,训练计划,训练记录,球形
```

> 简中首发候选关键词，随最终上架地区复核。

---

## 五、支持 URL

| 项目 | URL |
|------|-----|
| App 隐私标签 | [逐项填表稿与发布前核验](launch-20261110/ASC隐私填表稿.md) |
| 隐私政策 | `https://youbilliards.com/legal/cuephys-privacy/`；2026-12-03 匿名 HTTPS 200、标题含 CuePhys，待后台填入/读回 |
| 支持网址 | `https://youbilliards.com/support/`；2026-12-03 匿名 HTTPS 200、页面含 CuePhys 与已确认支持邮箱，待后台填入/读回 |
| 用户协议（会员页使用） | `https://youbilliards.com/legal/cuephys-terms/`；2026-12-03 匿名 HTTPS 200、标题含 CuePhys；最终候选包实际打开仍待验 |

---

## 六、发布说明（第一版）

```
CuePhys 首次发布。挑选动作或跟随计划练球，记录每组成绩和训练心得。也可以在角度训练中判断切入角度，对照答案练习瞄准。
```

---

## 七、App 图标规格

现用桌面图标为无文字图形。旧“球迹／QiuJi”图文组合已从 App 资源目录移出，保留在[历史原件](appstore-assets/originals/pre-cuephys/BrandPrimaryLogo.imageset/Contents.json)。

| 尺寸 | 用途 |
|------|------|
| 1024 × 1024 px | App Store 图标（必须，PNG，无圆角，无透明）|

> 建议风格：深绿色台球桌背景 + 台球白色图形，符合 `btTableSurface` 主色调。

---

## 八、待完成清单

- [x] App 图标资产已准备（1024 × 1024，当前 `CuePhys/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png`）
- [ ] 5 张截图拍摄并添加文案（H-10）
- [ ] 截图上传到 App Store Connect
- [ ] App 描述、关键词填写完成
- [x] 隐私政策页面上线（H-09）：`https://youbilliards.com/legal/cuephys-privacy/` 已公网返回 200（2026-11-24）
- [ ] 支持 URL 配置
- [ ] 发布说明填写

### 2026-11-12 对外联系邮箱

公司与CuePhys产品支持统一使用 `contact@youbilliards.com`，用户已确认双向收发通过；暂不开通 `support@cuephys.com`，不购买邮件高级功能。App Store Connect相关联系字段在实际填写时使用已验证地址；本轮未修改后台。支持网址与法律网址仍须单独部署及验收。
