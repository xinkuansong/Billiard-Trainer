# 第十二轮 · 首次引导、个人资料和账号提示

2026-12-14 · [分批](../PLAN-v1.md) · [上一轮](WAVE11.md) · [跨地区登录](E1-LOGIN.md) · [球种查证](P2-WAVE12.md) · [验收标准](../UI-ACCEPTANCE.md)

[32 张实拍对照](../../../output/i18n-20261213/wave12/comparison.html) · [界面审查](../../ui-reviews/UR-20261214-i18n-profile.md) · [四种宽度与链接测试](../../../output/i18n-20261213/wave12/comparison.log)

**估全案 17.8%（约 18%），首课 M1 约 89%。** 本轮推进 E0 和 E1，未增加首课权重。按每个目标语种统计，[教学试点](../../../output/i18n-20261213/wave12/progress.json) 96/3,988，[含试点的离线候选](../../../output/i18n-20261213/wave12/drafts.json) 249/3,988。界面键与教学字段分开计。英文和繁中仍只在 Debug 内部试用。

## 12A 资料、头像与相册

- 编辑昵称失败保留输入，提交后继续输入不被旧响应关闭。生日保存出错在弹层内处理。选取图片取消不弹失败。选图权限、图片损坏、图片过大、离线、超时和重新登录分别处理。头像读取失败允许同版本再试，上传失败回滚预览。
- 资料和头像的原请求、刷新后重试保留 URL 错误类型。登录和绑定原有一次性凭据处理不变。其他同步请求及令牌刷新沿用原处理。服务器原文、用户昵称与笔记不作为翻译键。未改后端接口。
- [提取检查](../../../output/i18n-20261213/wave12/profile/check.log)与[头像和生日类型检查](../../../output/i18n-20261213/wave12/profile/ui.log)使用离线替身。真实系统选图、权限弹窗、跨设备资料同步仍需单验。

## 12B 注销后的事项与同步

- 同步选择、合并游客记录、恢复失败是三个独立状态。拒绝合并仍保留游客数据，云同步选择不随之撤销。设置内按数量处理英语单复数。系统弹窗和会员页一起接收语言环境，保留原承接条件。
- 完成注销且有收尾事项时标题为「账号已注销」，分别提示 Apple 授权撤销、本机恢复或头像缓存。恢复使用「尝试」措辞。模拟器只向内存游客注入结果，未执行真实注销。弹窗缺少关键项时整组回退。
- [提取验证](../../../output/i18n-20261213/wave12/notice/extract.log)覆盖 Debug 144 组、Release 简中 48 组注销结果和语言组合。[保留原断言检查](../../../output/i18n-20261213/wave12/notice/invariants.log)。

## 12C 与 12D 集成

- 两个隔离工作区分别实现资料与账号提示，主控逐组检查和合入。第一份[源码清单](../../../output/i18n-20261213/wave12/manifest-a.json)有 648 个三语键。[本机测试构建](../../../output/local-test-runs/8c83892d67254fc9845db1d6a1d1023c/evidence/build.log)通过。
- 第二份[源码清单](../../../output/i18n-20261213/wave12/manifest-b.json)与第一份仅相差两份语言表、两个引导文件、个人信息和一份 UI 测试。由上轮 539 个界面键增至 676 个。[Debug 资源和 Release 简中回退](../../../output/i18n-20261213/wave12/lang-b.log)为独立 Swift 编译检查，整包结果另列。远端 Xcode 26.2 的各份测试副本均沿用[自由练习编译拆分](../../../output/i18n-20261213/wave2/compat.py)，工作区保留原文件。
- 六页使用同一套原图。第 1、2、6 页图片内仍有简体中文，繁中及英语在图下补充方向线、打点和计划记录示例的说明，原图可见字形未替换。其余三页沿用图示并提供本地化辅助名称。[静态图解 TP01–36 适用性和来源校验](../../../output/i18n-20261213/wave12/profile/intro-tp.log)。
- 旧 nineBall 可能来自不同年代的显示名。个人信息保留原值，额外显示当前名称，不自动选中四个新选项。Both 不据此推断旧账号选择过的两个具体项目。Zhuifen 是待试读拼音，球数、规则和用户意图不从这个名字推断。

## 12E 与 12F 页面复验

- [iPhone 17 Pro / iOS 26.2 第一份结果](../../../output/i18n-20261213/wave12/review-a/summary.json)通过 67/67。涵盖 API 14、账号事项 3、资源 1、协调器 20、个人偏好 25、界面 4 项。[三语 27 对原图与控件树](../../../output/i18n-20261213/wave12/review-a/index.html)来自真实页面和隔离账号。输入超过 20 个字符触发校验，关闭后核对编辑框原值。模拟器使用简中系统及 App 手选语言，系统键盘、真实授权和服务不在此结论内。
- 第一份原图中，英文弹窗背后的月概览、收藏、反馈等仍为简中。旧九球账号在四项中没有选中项。英文 Skip 的控件树为 28 × 17 pt。前两项分别由第三份、第二份源码处理。触控检查见 [FL-357](../../FAILURE-LOG.md)。
- [第三份清单](../../../output/i18n-20261213/wave12/manifest-c.json)补齐资料菜单、游客说明、版本号、月概览、权益摘要、读取失败与重试。会员状态仍以原有产品、到期和撤销记录判定，未变更商品、购买或恢复流程。截至 C，界面键由每语 539 增至 719。[独立语言检查](../../../output/i18n-20261213/wave12/lang-c.log)、[24 份源码、资源与测试文件校验](../../../output/i18n-20261213/wave12/check-c.log)、[37 项本地检查](../../../output/i18n-20261213/wave12/unittest-c.log)。

- [B 小屏复核](../../../output/i18n-20261213/wave12/review-b/index.html)使用 iPhone SE 3 / iOS 17.0，7/7 通过。54 对截图与控件树。六页引导、图注、旧球种、昵称失败和同步选择都可操作，但[第六页](../../../output/i18n-20261213/wave12/review-b/index.html#tour-5)的图注首屏只有字尖。[FL-358](../../FAILURE-LOG.md)单列视觉返工。
- [C 常规屏复核](../../../output/i18n-20261213/wave12/review-c/index.html)使用 iPhone 17 Pro / iOS 26.2，7/7 通过。33 对截图与控件树。游客和已登录菜单、月概览、0 与 1 天、同步及合并选择随语言切换。首次资料 Skip 由 28 × 17 pt 到 44 × 44 pt。三语均实点介绍跳过按钮距顶约 10% 处、资料跳过按钮距底约 10% 处并核对下一步。退出登录高度达 44 pt，未触发退出。菜单“关于”行首次可点时并不保证版本号已滚入。

## 12G 图注与首课切换

[第四份清单](../../../output/i18n-20261213/wave12/manifest-d.json)只调整带说明的引导布局、相应测试和规则。考虑第六页首张卡片向上伸出的部分，按照实际高度给图注预留两个常规字号行高。继续在原滚动区阅读，不裁字、不按语种缩字。无图注页保留原有布局。[本机 Debug 测试构建](../../../output/local-test-runs/73b36ec1d20441c6b3f35372a766b8de/evidence/build.log)与[本机未签名 Release 资源结果](../../../output/local-test-runs/8d6357850a3b471ca294974b9f7c87a1/evidence/language.json)通过。早期命令误传测试专用覆盖率参数，又因隔离目录排除本地发布配置而未启动完整构建。已移除参数，仅在本机短期副本提供所需配置并清退。

[D 小屏复验](../../../output/i18n-20261213/wave12/review-d/index.html)通过 4/4，保留 50 对原图和控件树。

- [图注首屏与滚动后](../../../output/i18n-20261213/wave12/comparison.html#intro6)在繁中、英文各三页均由 4.3 pt 提升到 48 pt。滚到底后图注底边距滚动区末端 12 pt。英文第六页正文框到第一张卡片上沿从约 −1.8 pt 到 12.9 pt。上沿按实际图宽和卡片外伸比例估算。[六组几何读数](../../../output/i18n-20261213/wave12/tour-metrics.json)。保留两整行，后续文字滚动可读。部分原图仍含简中，未作三语全图通过。
- [游客和账号菜单](../../../output/i18n-20261213/wave12/review-d/index.html#menu-account-bottom)滚动后可见版本、关于、退出与本机保存说明。退出按钮高度英文 44.5 pt。未点击退出。两处跳过按钮实点与返回流程同样通过。
- [同一课的四个状态](../../../output/i18n-20261213/wave12/review-d/index.html#draft)先暂停，在第 1 杆输入 2/15、心得 “1. steady stroke”，最小化后，从「我的」进入设置，依次切换繁中、英语、跟随系统，逐次恢复原课。计时显示 00:00:06，仍暂停，组号、分数、心得不变。录入行 2/15 和课程小计 2/105 口径不同。没有终止进程，也没有将本次录入作为已保存数据。

## 12H 头像和球图的辅助名称

[第五份清单](../../../output/i18n-20261213/wave12/manifest-e.json)仅增补头像、球图辅助信息、语言资源、相应测试和规则。账号信息按钮和头像选择按钮已有本地化名称，子元素仍有固定中文。见 [FL-359](../../FAILURE-LOG.md)。改为按界面语言描述头像和可选性别，未填写时省略性别。加载、上传与移除分别保留状态说明。球图描述图中号码，避免用用户偏好反推。保持 Pro 判定和显示资产。

至此三语每语 727 个界面键，比上轮增加 188 个。[独立 Debug 和 Release 检查](../../../output/i18n-20261213/wave12/lang-e.log)与[26 个集成文件核对](../../../output/i18n-20261213/wave12/check-e.log)。[46 个本地检查](../../../output/i18n-20261213/wave12/unittest-final.log)覆盖课程、图片、索引、Release 资源与会员目录等，不计入原生执行数。

[本机 Xcode 27.1 的 Debug 测试构建](../../../output/local-test-runs/721cac72dd37475aba1a797e76356438/evidence/build.log)和[未签名 Release 模拟器构建](../../../output/local-test-runs/b085774a3fa54f1692a496a17480320e/evidence/build.log)成功。[比对记录](../../../output/i18n-20261213/wave12/audit-local.log)核实 CuePhys、CuePhysTests、CuePhysUITests 目录下 1,006 个 Swift 输入与工作区一致。远端测试使用 Xcode 26.2 的副本，上述目录中仅 FreePlayView.swift 做编译拆分，未写回生产文件。

[Debug 实包](../../../output/i18n-20261213/wave12/bundle-e.json)中主应用和扩展的界面语言表哈希一致。[Release 实包](../../../output/local-test-runs/b085774a3fa54f1692a496a17480320e/evidence/language.json)两者开发区域均为简中，未发现新增语言声明、语言目录或试译表。两端均检查到一份 704 张、152,411,432 字节的 HEIC 精讲图，各文件与源图一致。这只验证模拟器产物与语言回退，不覆盖签名安装、商店处理或线上授权。

[E 小屏复验](../../../output/i18n-20261213/wave12/review-e/index.html)通过 4/4。包含真实打包键检查、头像性别与状态组合测试、游客和已登录菜单、旧球种展示。15 对原图与控件树。[内层名称核对](../../../output/i18n-20261213/wave12/ax-child-labels.json)中，英文头像只有一个带性别的说明，父按钮仍为 Choose profile photo，昵称「服务端球友」保留原文。游客和已登录分别显示 8、9 号球的名称与对应的免费权益状态。真机实际朗读顺序待验。

## 12I 会员页实施前核对

[两页共用目录与测试入口](E2-PREFLIGHT.md)。实装 7 组、13 项，position 同时是组和条目的 ID，译文按不同层级命名。新增检查不改变购买、恢复和权益。页面本地化和本地 StoreKit 三语交易复验仍在后续范围。

## 汇总与未验项

五份独立源码共执行 89 次原生测试，覆盖 74 个不同的测试方法，全部通过，零跳过。早期视觉问题按原图单列，不能用通过数冲抵。核验 179 对原图与控件树。五批日志未命中 134020 或后台准备失败，不能据此推断所有设备均无此问题。[执行明细](../../../output/i18n-20261213/wave12/native-audit.json) · [各批数量](../../../output/i18n-20261213/wave12/native-audit.log)。

| 批次 | 原生测试 | 原图与控件树 | 结果包校验 | 远端工作目录 |
|---|---|---|---|---|
| A | [67/67](../../../output/i18n-20261213/wave12/review-a/summary.json) | [27 对](../../../output/i18n-20261213/wave12/review-a/index.html) | [通过](../../../output/i18n-20261213/wave12/remote-a/fetch-verification.json) | [已释放](../../../output/i18n-20261213/wave12/remote-a/cleanup-response.json) |
| B | [7/7](../../../output/i18n-20261213/wave12/review-b/summary.json) | [54 对](../../../output/i18n-20261213/wave12/review-b/index.html) | [通过](../../../output/i18n-20261213/wave12/remote-b/fetch-verification.json) | [已释放](../../../output/i18n-20261213/wave12/remote-b/cleanup-response.json) |
| C | [7/7](../../../output/i18n-20261213/wave12/review-c/summary.json) | [33 对](../../../output/i18n-20261213/wave12/review-c/index.html) | [通过](../../../output/i18n-20261213/wave12/remote-c/fetch-verification.json) | [已释放](../../../output/i18n-20261213/wave12/remote-c/cleanup-response.json) |
| D | [4/4](../../../output/i18n-20261213/wave12/review-d/summary.json) | [50 对](../../../output/i18n-20261213/wave12/review-d/index.html) | [通过](../../../output/i18n-20261213/wave12/remote-d/fetch-verification.json) | [已释放](../../../output/i18n-20261213/wave12/remote-d/cleanup-response.json) |
| E | [4/4](../../../output/i18n-20261213/wave12/review-e/summary.json) | [15 对](../../../output/i18n-20261213/wave12/review-e/index.html) | [通过](../../../output/i18n-20261213/wave12/remote-e/fetch-verification.json) | [已释放](../../../output/i18n-20261213/wave12/remote-e/cleanup-response.json) |

[历轮 UI 索引](../../../output/i18n-20261213/evidence.html)保留 194 次执行，含历史 23 次失败。按机型、系统和方法共 105 组，104 组最近一次断言通过。第四轮旧基线失败仍在。索引按[四种宽度](../../../output/i18n-20261213/wave12/index-test.log)实测筛选、布局和 164 个去重链接。

- 首课五条权重沿用[第十一轮](WAVE11.md)。本轮未扩展教学字段，也没有将页面复验算成整包进度。精讲仍共用一份图库。半高精讲弹层滚动中可能遮挡文字，进程终止后未提交训练无法恢复。需另验教练和地区读者复述、真机 VoiceOver、系统权限、真实账号授权与同步往返、锁屏和灵动岛。
- 后续优先核对 E0 年龄声明的异常专码、E1 账号信息与绑定、E2 会员两页和本地购买恢复。首启图片的简中残字保留待处理。未操作商店、修改服务端、进行真实支付或注销，未开放新发布语种。
