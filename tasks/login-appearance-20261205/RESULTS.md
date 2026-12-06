# 登录页 B 方案与入口排版（2026-12-05）

状态：实施及定向验证完成（2026-12-05 21:08，北京时间）；最终7项检查通过，0跳过。真实第三方授权未验。

## 实现结果

- Apple 黑底白字、微信 #087F45 实底白字；深色 Apple 白底黑字。共用布局，默认52pt高、12pt圆角、12pt间距、相同宽度。
- 两种图标均约束在24pt区域；文字支持 Dynamic Type，极大字号时按钮随内容增高。微信使用模板矢量，来源和对比度见 [ASSETS.md](ASSETS.md)。
- “暂不登录，匿名使用”靠近微信按钮，独立44pt点击区；底部先 `《用户协议》 · 《隐私政策》`，下方8pt为灰色“登录即表示同意以上协议”。链接至少44pt点击高，宽度不足时纵排。
- 小屏和大字可滚动，普通手机及iPad保留照片、标题层级；本页不涉及交互球桌合同。
- `signIn`及其后续源码、年龄声明、账号关联提示与改前逐段相同；仅调整展示。现有账号安全提示等其他任务改动已保留。

涉及实现：`LoginView.swift`、`Typography.swift`、6组登录专属资产（含微信矢量）。测试为现有UI测试文件内独立的 `LoginAppearanceUITests` 类。

## 最终验证

| 作业 / 设备 | 覆盖 | 结果 |
|---|---|---|
| phone-r4 / iPhone17Pro / iOS26.2 | 正常字号浅深、按钮边界、协议顺序、匿名退出；最大辅助字号可达性 | 2项布局通过；另1项交互测试时序失败，见下及r5 |
| compact-r4 / iPhoneSE3 / iOS17 | 同上 | 2/2通过，0跳过 |
| ipad-r4 / iPadPro11 / iOS26.2竖屏 | 同上 | 2/2通过，0跳过 |
| interaction-r5 / iPhone17Pro / iOS26.2 | 微信入口年龄声明、取消返回游客；模拟Apple登录、同步选择 | 1/1通过，0跳过 |

三尺寸最终布局6项，加交互补验1项，最终累计7项通过（历史失败保留，不重复计数）。各轮完整构建成功；语法及相关diff空白检查通过。正常字号按钮实测52pt（像素舍入容差1pt）、间距12pt；协议说明在链接下方，入口可点击。

正常字号浅／深色及最大辅助字号浅色截图已经逐张审查：无文本重叠、图标越界或不可达底部。12张未经修改的原生截图（含2张交互截图）及原文件SHA索引保存在 [screenshots](screenshots/index.json)：

- 标准手机：[浅色](screenshots/phone-light.png)、[深色](screenshots/phone-dark.png)、[大字](screenshots/phone-large-text.png)。
- 小屏：[浅色](screenshots/compact-light.png)、[深色](screenshots/compact-dark.png)、[大字顶部](screenshots/compact-large-text-top.png)、[大字底部](screenshots/compact-large-text-footer.png)。
- iPad：[浅色](screenshots/ipad-light.png)、[深色](screenshots/ipad-dark.png)、[大字](screenshots/ipad-large-text.png)。
- 交互：[微信入口年龄声明](screenshots/wechat-age-gate.png)、[模拟Apple登录后的同步选择](screenshots/mock-apple-sync-consent.png)。

原始xcresult、日志、检查副本及summary位于 `output/login-appearance-{phone,compact,ipad}-r4/`；交互补验在 `output/login-appearance-interaction-r5/`。

## 源码与证据一致性

- 最终生产快照r4：`bf3a80bd3c00dbfabfcc9a9b2ed33e0123aef2360dafad7a819cb36e32ff4ac5`，清单 [after-inputs.json](after-inputs.json)。
- 交互补验r5：`61f1fbd0bb199768744e374fc4bdcf3c67e0389b9671c3804a2ba0065bb01685`，清单 [interaction-inputs.json](interaction-inputs.json)。全量对比仅UI测试文件变化（删除多余点击）；生产源码和资产完全相同。
- 共享工作区有其他任务的未提交改动。使用独立CoW源码副本、捕获前后全量哈希校验、不可变队列快照；未编辑正在运行或已排队的源码。
- xcresulttool会转换SQLite。原始回传证据保持不变，仅在CoW检查副本运行结果解析；原生PNG只复制和命名，无重绘或修图。

## 失败与复验轨迹

1. 改前baseline构建及1项用例通过，浅色截图有效；人工审查发现设备主题切换后的所谓dark截图仍是浅色，不算深色通过。后续使用项目已有显式主题参数，r3/r4真深色原图已确认。
2. r1、r2改后任务在执行前取消，分别修正协议Link的AX通用查询、主题取证参数；不计为测试通过。
3. phone-r3布局／大字可达性2项通过，年龄用例1项失败：iOS26实际Popover省略cancel行，测试却强找取消行。AX确认两项年龄选项正常，随后采用实际菜单外侧取消。compact-r3的2项通过为历史覆盖，最终以r4为准；ipad-r3执行前取消。
4. r3人工审图发现Apple符号继承大字Font后画出24pt槽；r4改用resizable/scaledToFit，手机、小屏、iPad最终原图已确认修复。见FL-331。
5. phone-r4交互用例在菜单外侧取消后，多点了一次正在消失的匿名按钮而失败。失败AX已显示`profile.login`和游客模式，证明生产取消正常；r5只去掉该多余点击，保留返回游客及后续模拟Apple完成断言。r5完整流程1/1通过，0跳过，已闭合。与FL-330同类系统呈现／转场问题分列记录，未放宽后置检查。

## 边界与资源收尾

- 本轮为隔离模拟器验证；未安装到真实iPhone，未验证真实微信/Apple OAuth、线上网络、授权超时或真实账号绑定。模拟器结果不代表这些业务已实测。
- iPad本轮为竖屏；最大辅助字号针对本次按钮／匿名／协议区域，不声明整App无障碍验收。
- 已完成作业均回传并核验；r3/r4手机失败临时设备在诊断结束后经生命周期登记定点退役、删除。其余成功临时设备自动回收，原本机评审设备未动。
- 基线证据重新回传至 `output/login-appearance-before-r1-verified` 后complete；r1/r2取消任务、r3及r4已结束任务均complete，远端构建／源码按无引用规则回收。
- interaction-r5证据已核验并complete；本任务远端无待运行作业或保留设备。本地8个任务私有源码／快照目录已清理，原始证据、清单、截图及[最终哈希检查](FINAL-CHECKS.json)保留。
- 最后核对：10个拥有的源码／资产文件与r5测试快照一致；登录及年龄处理与基线逐段一致。未提交或推送代码。
