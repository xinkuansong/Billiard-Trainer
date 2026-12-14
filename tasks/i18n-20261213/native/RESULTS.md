# CuePhys Lab 原生三语样例 · 2026-12-13

本轮从上级评估的第一批开始。独立 SwiftUI App 使用 `com.cuephys.lab.languages.dec13`，最低 iOS 17。只包含基本功第 3 阶段第 1 课、定杆逐杆精讲和本地历史。计分与阅读页面是独立实现。没有修改正式 App、连接生产账号、安装真机或更改商店内容。

- [直接打开 Xcode 工程](../../../output/i18n-20261213/native/CuePhysLab/CuePhysLanguages.xcodeproj) · [完整工程压缩包](../../../output/i18n-20261213/native/CuePhysLab.zip) · [模拟器构建包](../../../output/local-test-runs/01162c496b4c42908e099dfd9f4ca636/evidence/CuePhysLanguages-simulator.zip) · [页面检查卡](PAGE.md)
- 默认跟随系统，按偏好依次寻找支持的语种，均不匹配时用英文。点击右上角地球图标可手选简中、繁中、英语，或恢复跟随系统。左上角打开本地历史，读精讲时左上角回课程。点击“开始训练”后逐组输入。复盘点任一组修改，结束时保存该课。没有预填成绩。历史课名和要求保留完成时的语种，界面随选择变化。
- 通过准备脚本只读引用两张横版缩略图、8 张竖图、原始动作数据、配色及间距。上级网页与 UI.json 提供界面词条，生成独立 String Catalog。精讲译文见 [Guide.json](Guide.json)。当前 11 节按原始顺序绑定，本样例只支持这一课，正式接入前需增加稳定章节 ID 与原文版本检查。
- 每次操作将样例状态以原子方式保存到应用沙盒，测试另用独立文件。开始计时后按实际经过的时间计算，切后台仍计时，暂停后保持已计秒数。切换语言不替换根业务对象。记录冻结当时的名称、要求、组数、成功数、分母及计时，复盘后只存一次。旧记录指此前在此样例中完成的课程，未迁移或读取正式 SwiftData。

## 内容核对

- 采用原课表热身 5 × 10、专项 7 × 15、复盘 5 分钟。课表与两个动作的训练量在构建前检查。动作剂量保留，成功计数不推断连续达标。
- c010 对应一个球形，7 杆独立重摆。原始意图是改变距离，配合低打点和力度，把母球停在目标球原位附近。前 3 杆杆速相同且打点接近，第 4、5 杆降低打点，第 6、7 杆上移打点并提高杆速。英文配合用 below center、backspin 和 stop shot 区分位置、旋转与结果。繁中先试台湾用语，二者均待专业审校。
- [原课](../../../CuePhys/Resources/Drills/fundamentals/drill_c010.json)与源序列、发布序列核对球号、袋号、打点、杆速和瞄准角。源序列和发布序列 SHA256 同为 `949025eac2330a8a482297299d531fbf6e373f32d3d516d7965d9155a90ae355`。竖图 8 号球进左下角，横版为左上角，按原有映射呈现。
- [8 张输入图预览](../../../output/i18n-20261213/native/source/)已查看。原图底部中文读数通过视口分离，显示完整 1440 × 2560 的桌面部分，在图下用原生打点与杆速替换底部 160 px 读数条。打点按既有 SpinDisplay 的 0.5R 上限计算。读数为低 33%、33%、34%、48%、63%、45%、45%。只读参数与前后节导航用于紧凑控件验证，未实现可调打点或真实击球。
- 打包工程的 28 项输入与 01162c49 逐项匹配，清单行 SHA256 为 `77cf71504a4ea193a2845611f643d1d73703441be2e42ac3961104b90fe47f2b`。从该构建归档中读回三个 .lproj，每个 57 个键值逐一与目录核对。8 张 HEIC 和两份 JSON 字节相同。之前三台设备使用 `5bd3c85f831fbd7dd309a7c7d84013892e957b58fd87824b6456bb21f7cfcccc`，仅 App/Lab.swift 精讲配图布局有差异。清单只覆盖独立工程输入。

## 验证与限制

[macOS 模型检查](verify-model.sh) 通过 10 组启动语言列表，覆盖大陆、香港、澳门、台湾、新加坡、明确脚本、英语、无支持项与第二偏好。逐种语文检查 12 组编码恢复、时间差、重复保存保护、重新开课后旧快照不变和 11 节内容。与真实设备系统设置切换分开记录。

### 模拟器证据

SE 修正后 14 张原图分为五组。[三语首页](../../../output/i18n-20261213/native/01162c496b4c42908e099dfd9f4ca636/compact-phone-floor/compare.png) · [训练中切换](../../../output/i18n-20261213/native/01162c496b4c42908e099dfd9f4ca636/compact-phone-floor/training.png) · [逐杆精讲](../../../output/i18n-20261213/native/01162c496b4c42908e099dfd9f4ca636/compact-phone-floor/guide.png) · [设置、复盘与历史](../../../output/i18n-20261213/native/01162c496b4c42908e099dfd9f4ca636/compact-phone-floor/record.png) · [普通与大字](../../../output/i18n-20261213/native/01162c496b4c42908e099dfd9f4ca636/compact-phone-floor/size.png)

| 设备 | 结果 | 实测与截图 |
|---|---|---|
| iPhone SE 第三代 · iOS 17.0 | [修正前 2/2](../../../output/local-test-runs/4eae8e5977cb4dd89ef4b2d33967931a/evidence/compact-phone-floor/summary.json)，[修正后 2/2](../../../output/local-test-runs/01162c496b4c42908e099dfd9f4ca636/evidence/compact-phone-floor/summary.json) | 5 组热身、7 组专项、复盘改分、两次重启、单条历史、新课清零、自动语言、精讲 11 节和大字操作 |
| iPhone 16 Pro Max · iOS 26.3.1 | [1/1](../../../output/local-test-runs/4bdccdb08c3b481dbc689f28cbca1ee8/evidence/large-phone/summary.json) | 英文精讲 7 杆打点，繁中切回系统，计满 10 球后加号禁用。[大字浅色](../../../output/i18n-20261213/native/4bdccdb08c3b481dbc689f28cbca1ee8/large-phone/large-en.png)与[另拍的深色](../../../output/i18n-20261213/native/dark1/training.png) |
| iPad Pro 13 英寸 M4 · iPadOS 26.3.1 | [1/1](../../../output/local-test-runs/9fa4fd6ec5c647d89908398d94a992e7/evidence/large-pad/summary.json) | [繁中竖屏](../../../output/i18n-20261213/native/9fa4fd6ec5c647d89908398d94a992e7/large-pad/portrait-tw.png)切英文，加一球后[转横屏](../../../output/i18n-20261213/native/9fa4fd6ec5c647d89908398d94a992e7/large-pad/landscape-en.png)，再切简中[回竖屏](../../../output/i18n-20261213/native/9fa4fd6ec5c647d89908398d94a992e7/large-pad/portrait-cn.png)。均保留第一组 1/10 |

SE 在英文专项第一组记下 2/15，暂停后读第 4 杆，切繁中退出再开，仍在第 4 杆，击球点低 48%，回到训练后分数与暂停时间不变。恢复计时后切简中，复盘把热身 5/50 改为 4/50，专项仍是 2/105。完成后重启并切英文，历史中仅一条，课名与训练要求仍为完成时的简中。

小屏长文和大字号标题可换行，需滚动才能看完要求，底部计数和下一组独立排列。深色启动参数未改变外观，另用模拟器系统切换后截取英文大字号训练页，退出时核对已恢复浅色。深色仅做单页目视检查。大屏手机与平板的证据来自图底修正前的构建，未在这两台设备上复验该处。

### 未覆盖

常规尺寸手机已有其他使用现场，未借用。没有逐设备逐语穷举，也未验证 VoiceOver 朗读与焦点、真机设置页切换、长后台、iPad 多任务、正式账号历史、真实可调球桌控件及登录支付。正式接入前优先核对英文、繁中术语，继续按现有快照规则保留原记录，再选生产入口，首发语种未定。

### 过程问题

- 1c1e44f1 首次构建缺少图标，按 XcodeGen 配置补入现有图标，428d5152 构建通过。47a4ce39 和 4ba41fe3 因设备被占用而未执行，不计测试。没有强占其他任务的设备。
- 1f309af7 iPad 底栏加号被下一组覆盖，[首轮失败画面](../../../output/i18n-20261213/native/fail.png)同时出现缩略图空白。改为同一 VStack 与按扩展名显式解码。a9b18514 原机复测通过，继续修正按钮前景色后再按最终工程复验。见 FL-346。
- 50d2fda5 的两项 SE 断言漏了读数标签前缀，实值为 Tip position · 33% low。保留两项失败与结果包，结束了失败后的附加 simctl 诊断采集。改为核对完整字段、数字与单位，后续保留 xcresult、日志和截图，关闭额外 sysdiagnose。
- 4eae8e59 的英文读数断言通过，但[图底仍有中文原条](../../../output/i18n-20261213/native/4eae8e5977cb4dd89ef4b2d33967931a/compact-phone-floor/readout-en.png)。改为固定源图比例、顶部对齐，按 2560 px 视口显示，构建时检查 8 张图尺寸。见 FL-347。已核对[修正后画面](../../../output/i18n-20261213/native/01162c496b4c42908e099dfd9f4ca636/compact-phone-floor/guide.png)，第 4 杆英文、繁中图底均仅保留一套读数，球桌下沿可见。[定向检查](verify-footer.swift)中这两张 SE 截图的橙黄色像素各由 680 降至 0，绿色台呢仍在，见[检查输出](../../../output/i18n-20261213/native/01162c496b4c42908e099dfd9f4ca636/compact-phone-floor/footer.txt)。此项只作为截图对照，不代表已检查全部图片语言。

### 复现

从项目根目录执行。准备脚本需要 XcodeGen，输出路径须为新目录。模拟器运行脚本走仓库本地测试和设备租约流程，选择空闲角色。

```bash
cd tasks/i18n-20261213/native
python3 prepare.py ../../../output/i18n-20261213/native/CuePhysLab-rebuild
bash run.sh compact-phone-floor
```

按控制台返回的运行编号执行 `python3 collect.py 运行编号/compact-phone-floor`，从完整结果包导出 14 个指定截图。其他两种已测角色为 large-phone、large-pad。网页评估、术语表与发布计划见[上级文档](../README.md)。
