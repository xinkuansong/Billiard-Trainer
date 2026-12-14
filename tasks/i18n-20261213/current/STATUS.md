# CuePhys 三语首批执行记录

2026-12-13 · [方案 v1.3 与 M1 通过条件](../PLAN-v1.md) · 基点 c9a350294 加本次工作区。**M1 进行中，未开放发布语种。**

**2026-12-14 估全案约 17%（加权 17.4%），M1 约 87%。每语试点资源 96/3,988，离线候选含试点 249/3,988。见[第十轮保存、历史和回退](WAVE10.md)、[第九轮基本功九课](WAVE9.md)与[第八轮实测及计量口径](WAVE8.md)**。此前见[第七轮首页与专项录入](WAVE7.md)、[第六轮提醒与辅助字号](WAVE6.md)、[第五轮旧库、偏好与多球形](WAVE5.md)、[保存与历史](WAVE4.md)、[训练与精讲](WAVE3.md)。[第二轮实施和证据](WAVE2.md)已增加 [UI 规范](../UI-ACCEPTANCE.md)、D1 读取、首课部分页面接入、G2 录入表、G1 源数据复核和 X1 离线候选。以下按时间保留第一轮状态。

## 第一轮 · 在内部构建复核

打开「我的 → 通用设置 → 语言」。可选跟随系统、简体中文、繁體中文、English。选中后留在当前导航栈，返回可看五个 Tab、通用设置入口和显示区的变化。尚未接入的界面仍用原文。语言选项独立于外观的跟随系统，不写系统语言或账号数据。

| 批次 | 本次结果 | 仍需核对 |
|---|---|---|
| P0 | [接口和兼容约定](CONTRACT.md)。新旧训练记录沿用原快照，不给同步增加字段。 | 其他语言下历史的可读性仍是上线条件。 |
| P1 | [首轮清单](../../../output/i18n-20261213/current/review.csv)以 53 批 336 个文件为底稿。L2 原有 196 条中 153 条展示，40 条测试入口或诊断，3 个设置页枚举兼作标题。86 个内容源的 ID、SHA-256 均匹配。 | 不把测试入口等同于 Release 已移除。全表还有 5,145 条 Swift 线索和 4,479 处资源待核，后续各批补齐。新增语言表及环境归 L1。 |
| P2 | [调研记录](../TERMINOLOGY.md)已列 17 个概念、13 个来源编号、6 组反例及首课两语候选。c010 和 c029 分义，库边和刻度拆开。 | 尚待逐语独立技术审读、地区试读与页面验证。未覆盖术语继续按模板补证，不能把初稿算作通过。 |
| L1 | 共用解析器、语义键、整句复数、日期与帧率参数。内部采用一份 Debug JSON 表和内置简中，避免候选语种提前出现在包声明中。 | 后续按模块分表。扩展仅接入共用源与资源，锁屏和灵动岛实际使用的语言另由 X2 接入。 |
| L2 | 正式工程已接入入口、五个 Tab、显示组。偏好键 app.language.v1 保存在本机，按 owner 重建的原逻辑保持不变。 | 其余设置、首次使用、深链、退登与换号、已有音效和球杆选择回归。 |
| D0 | [展示字段校验](content.py)覆盖两个单球形、c076 双球形及基本功计划。5 项 [测试](test_content.py)通过，含空正文条目、错 ID、缺图、错序、删节、过期 SHA、重复键与禁止字段。 | 只验证结构。运行时按完整单元读取、失败回退、缓存更新属 D1，其他内容包须先扩展映射。 |
| X1 | [只读输入检查](figure_inputs.py)核对 14 张 C00 母版、摘要、尺寸和序列。见[输入清单](../../../output/i18n-20261213/current/figure-inputs.json)。2 张初始图无需处理，12 张逐杆图有旧底条。 | 未改母版、未重编码。正文与全屏联动、分离后的新包及缩略图仍待验。 |
| C00/en | [两动作名称与标题试译](drafts/C00.tsv)已核源字段。 | 未覆盖全部 20 节，未审完逐杆图与技术内容。 |
| C00/zh-Hant | 同表繁中列，与第三阶段第一课名称一致。 | 尚未完成逐杆审校。 |
| C44/en | [计划初稿](drafts/en/plan_beginner.json)26 个字段齐全。 | 未接入页面，五分点等用语待复核。 |
| C44/zh-Hant | [计划初稿](drafts/zh-Hant/plan_beginner.json)26 个字段齐全。 | 未接入页面，待按课核对关联动作。 |

草稿在任务目录，不参与打包。D0 以对象 ID、语言、版本、源文件摘要和展示路径标识译文。精讲按球形 token 和原图名定位，无图节明确映射语义名，条目另用源标签摘要区分。原始字段 nameZh 只是展示路径，不能把译文写回动作、计划或历史。更改源文件后须复核映射。任何不匹配都会拒绝整份输入。

## P3 中文基线与联验范围

试点使用 plan_beginner.stage03.lesson01。热身 c001 为 5 组，每组 10 球。专项 c010 为 7 组，每组 15 球。复盘 5 分钟。测试入口只将该课放进内存日程，仍用工程里的计划、队列服务和训练对象。测试数据和身份均隔离。

- 训练模型测试保存前检查首组 2/15 未完成、笔记「慢 slow」、计时与暂停、恢复同一个对象。结束后重复调用保存，以新 ModelContext 查记录。这条测试本身不经过设置界面。
- 页面测试经训练首页展开课次，另从动作库搜索进入详情和精讲。切换测试独立核对真实设置页、退出重开和最小化入口。关闭进程重新创建的内存日程不能证明未保存输入会跨进程恢复。
- 未覆盖休息提醒、真机、持久化存储升级、全部语言与机型字号矩阵、完整外语精讲及历史联验。旧版小屏样本只用于[排版问题定位](../real/RESULTS.md)。共用底图和本地化参数按 [X1](../FIGURES.md) 另做，未增加图片副本。

## 构建与复现

本机 Xcode 27.1，arm64 iOS Simulator。Debug build-for-testing 与 Release build。主包和内嵌扩展的 [成品检查](../../../output/i18n-20261213/current/products.log)确认开发语言均为 zh-Hans，无额外语言声明。Debug 两处候选表与源码相同，Release 两处均无候选表。两包各 704 张 HEIC 与现有资源逐张一致，共 152,411,432 字节。未执行签名归档、真机安装或商店操作。隔离副本首次 Release 缺本机配置，补用本机原配置后成功，配置未传往远端。

从仓库根目录运行以下命令。check_products.py 的参数指向本轮两种配置的同一个 Products 目录。

```bash
python3 -B tasks/i18n-20261213/current/test_content.py -v
python3 -B tasks/i18n-20261213/current/figure_inputs.py > output/i18n-20261213/current/figure-inputs.json
python3 tasks/i18n-20261213/current/check_products.py "$DERIVED_DATA/Build/Products"
```

[主机解析测试](main.swift)与 CueLanguage.swift 共同编译，Debug 将原 JSON 放在可执行文件旁。两种编译条件下的 16 组解析用例通过。P1 的 audit.py 使用接入前保留的 current/scan.jsonl 与 resource-locations.csv，不能把本轮行号当作后续代码位置。

远端 iPhone 17 Pro / iOS 26.2，Xcode 26.2。首份输入 de531f50 在已有 FreePlayView.swift 第 551 行类型检查超时，没有执行测试。第二份输入 db8b1255 只在隔离副本中将该视图表达式按原顺序拆成计算属性，见[差异](../../../output/i18n-20261213/current/compiler-only.patch)。工作区的 FreePlayView 未改。两份输入包含各自冻结时已有的并行工作。

### 真实页面及失败记录

iPhone 17 Pro 模拟器，iOS 26.2 (23C54)，深色，402 pt 宽。经原生界面操作，使用内存日程和测试会员，跳过首次使用。没有替换显示文字或导航组件。

| 操作 | 本轮观测 |
|---|---|
| 我的 → 通用设置 → 语言 | [简体中文](../../../output/i18n-20261213/current/review-b/language-zh-Hans.png)、[繁體中文](../../../output/i18n-20261213/current/review-b/language-zh-Hant.png)、[English](../../../output/i18n-20261213/current/review-b/language-en.png)。标题和选中态同步。英语[重启](../../../output/i18n-20261213/current/review-b/language-relaunch.png)后仍生效，改回跟随系统并重启后显示简中。系统测试偏好为简中，其他系统偏好只做了解析测试。 |
| 动作库 → 搜索「定杆停点」→ 详情 → 查看精讲 → 第一杆 → 返回 | [动作详情](../../../output/i18n-20261213/current/review-b/library-detail.png)、[精讲首屏](../../../output/i18n-20261213/current/review-b/library-guide.png)、[第一杆](../../../output/i18n-20261213/current/review-b/library-shot.png)。左上只画箭头，标题居中，点击返回详情。[控件树](../../../output/i18n-20261213/current/review-b/library-shot-tree.txt)中 BackButton 的辅助标签仍是「定杆停点」。该标签不能用作画面上重复显示标题的证据。未改系统返回按钮。 |
| 最小化与保存基线 | 计时中和暂停时的训练模型、未提交输入与重复保存断言通过。已有旧记录来源移除测试通过。模型层未运行视图重新出现时的初始化。 |
| 最小化 → 切到繁中 → 恢复 → 暂停 → 最小化 → 切到英语 → 恢复 | db8b1255 [9 项结果](../../../output/i18n-20261213/current/review-b/summary.json)为 8 过、1 失败。[繁中时最小化](../../../output/i18n-20261213/current/review-b/minimized-zh-Hant.png)及[英语时最小化](../../../output/i18n-20261213/current/review-b/minimized-en.png)仍有恢复入口，第二次恢复却又开始计时。中文退后台用例原先只检查课程存在，[当时截图](../../../output/i18n-20261213/current/review-b/lesson-resumed.png)同样显示正在计时。 |

根因是 ActiveTrainingView 每次建立页面任务都会对计划训练调用 startTimer()。现在仅在该训练对象从未启动过计时器时自动启动。未更改手动继续、休息计时器、数据模型或训练写入。4eb98ba8 相对 db8b1255 仅更改 ActiveTrainingView 与 CueLanguageUITests。保留失败记录，重跑两条受影响的页面路径。

**修复后两项均通过**。[模拟器复验结果](../../../output/i18n-20261213/current/review-c/summary.json)和[完整结果包所在目录](../../../output/i18n-20261213/current/remote-c/evidence/)已归档。中文暂停后最小化、退后台、恢复时仍为[第 1/7 杆、7 秒暂停](../../../output/i18n-20261213/current/review-c/lesson-resumed.png)，点继续后可正常计时。运行中切繁中再返回，核对仍在计时后手动暂停，此时 23 秒。再切[英语](../../../output/i18n-20261213/current/review-c/minimized-en.png)及跟随系统，各自回到原课后都是第 1/7 杆、23 秒暂停，见[繁中返回后暂停](../../../output/i18n-20261213/current/review-c/restored-zh-Hant.png)、[英语返回](../../../output/i18n-20261213/current/review-c/restored-en.png)、[跟随系统返回](../../../output/i18n-20261213/current/review-c/restored-system.png)。训练页文案仍为简中。两次结果分列，不宣称 9 项在同一修订全部重跑。最终[相关文件摘要](../../../output/i18n-20261213/current/verified-sources.sha256)与本机两种构建及远端修复版对应文件一致。

### 第一轮交接

按原依赖先接 D1 只读内容展示和 G1 方位，推进 G2 的小屏开始按钮避让、杆次数字列，配合 C00 逐节试译、X1 共用底图和 D3 正文与全屏参数联动。首课页需补同一场 UI 操作中实际输入成绩和笔记、切换语言、阅读精讲、保存与查历史。通过前不扩大到全部页面。
