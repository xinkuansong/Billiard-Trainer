# 厚薄、瞄准点和接触点

2026-12-16 · P2 / A2 / A7 / Y3 · [三语图内标注](WAVE288.md) · [地区读者与教练待验](HUMAN-ACCEPTANCE.md#后续专项试读)

## 一杆球里的三个位置

按[项目定义](../../../CuePhys/Core/Geometry/AimPointGeometry.swift)，先画出母球中心的瞄准线。用两颗同径球，在几何瞄准下比较以下三处。真实击球另有摩擦、旋转和线路修正。

| 简中 | 繁中 | 英文 | 在 32° 的图中怎么找 |
|---|---|---|---|
| 假想球心 G | 假想球心 | ghost ball center，图中简写 Ghost center | 虚线圈中心，母球中心在碰撞时到这里。沿目标球去袋方向从目标球心 T 倒退一颗球的直径 |
| 瞄准点 F | 瞄準點 | aim point | 1 号球旁的红点。从 T 向瞄准线作垂线，交点在本例的球轮廓外。图中白球上的红点另指打点 |
| 接触点 | 接觸點 | contact point，图中简写 Contact | 两球表面相切的绿点，位于 TG 中点。直接用母球中心对准它，切球时容易打厚 |

[Dr. Dave 的瞄准教学](https://drdavepoolinfo.com/tutorial/how-to-aim/)说明中心连线与假想球，[PoolDawg 的切球教学](https://www.pooldawg.com/article/ask-the-master-how-to-find-the-contact-point/)区分接触位置和瞄准方向，并以半球及 45° 为例。这两份材料支持几何关系。F 这个特定垂足取自本项目。

[香港 Snookery 的虚拟球教学](https://snookery.hk/%E6%A1%8C%E7%90%83%E7%9E%84%E6%BA%96%E6%8A%80%E5%B7%A7%E5%A4%A7%E5%85%AC%E9%96%8B/)从接触点沿进球线退半个球径，将得到的 C* 称为「瞄準點」。按坐标它对应 G。该例说明同一词可以指两个位置，不能据此推断所有香港落袋球读者的习惯。香港与台湾分别听取原话，暂不改动两地共用的标注。

## 厚薄与偏移怎样核对

[Dr. Dave 术语表的 ball-hit fraction](https://drdavepoolinfo.com/glossary/)用两球轮廓横向重叠的宽度占球径的比例定义厚薄。[Alciatore 的 TP A.11，第 1–2 页](https://drdavepoolinfo.com/technical_proofs/new/TP_A-11.pdf)开头把 3/4 写了两次，正文三幅图和反三角函数计算分别给出 14.48°、30°、48.59°。按图和公式复算，与[项目 v7 第四节 D1](../../../问题集合_v7.md)一致。[台北科技大学撞球课第 5–6 周](https://aps.ntut.edu.tw/course/tw/ShowSyllabus.jsp?code=12685&snum=373717)有「假想球」「半顆球」「四分之一球」用例。繁中数字短名依 App 的列宽和统一格式选用，待两地读者核对。以上来源核于 2026-12-16。

| 简中 | 繁中 | 英文全称 / 短名 | 切角 | 重叠 | 偏移占球径 | d/R |
|---|---|---|---:|---:|---:|---:|
| 3/4 球 | 3/4 顆球 | Three-quarter-ball hit / 3/4 ball | 约 14.5° | 75% | 25% | 0.50 |
| 半球 | 半顆球 | Half-ball hit / 1/2 ball | 30° | 50% | 50% | 1.00 |
| 1/4 球 | 1/4 顆球 | Quarter-ball hit / 1/4 ball | 约 48.6° | 25% | 75% | 1.50 |

同尺度俯视取 SceneKit 的 X–Z 平面，+X 向右、+Z 向下，长度单位米。中八半径 R 为 0.028575 米。设切角为 θ，瞄准线到 T 的垂距 d = 2R sin θ，重叠厚度为 1 − d/(2R)。接触点到 T 的距离始终为 R，其沿瞄准线法向的投影长度为 d/2，沿进球线法向的投影为零。F 沿瞄准线比 G 前移 2R cos θ。30° 时 F 在目标球轮廓上，90° 极限时 F 与 G 重合。

原[瞄准规则](../../../.cursor/rules/45-aiming-principles.mdc)混用了偏移和厚度，还把接触点偏移的参照轴写成进球线。已校正并同步[对照表说明](../../../docs/05-信息架构与交互设计.md)与[设计交付](../../../docs/09-UI设计交付文档.md)。只验半球时两种百分比刚好相同，必须加一厚一薄两个反例。7.5° 和 10° 无分数别名。

## 验证与边界

- [Swift 读回](../../../output/i18n-20261213/wave64/290D/probe.json)由[检查程序](check_aim_terms.py)编译实际纯函数、[投影实现](../../../CuePhys/Core/Geometry/AimPointGeometry.swift)、语言读取和表格数据，[几何样本](aim_terms.swift)独立构造 G 与相切点。0°–90° 每 0.5° 加两处分数精确值，两个方向、三种朝向，共 1,098 组。三语各五档全称、短名、辅助标签取词、F/G 与接触点、T01 列对应关系均通过。这里只检查标签文本，实际朗读另验。
- [瞄准方法](../../../CuePhys/Features/AngleTraining/Views/AimingMethodsView.swift)有 3/4、1/2、1/4 三行。[对照表](../../../CuePhys/Features/AngleTraining/Views/ContactPointTableView.swift)共 20 行，含 14.5°，没有 48.6°。原理卡则展示全球、3/4、半球和极薄。没有给 48.6° 补造卡片。
- [两机三语 12 对图片和控件树](../../../output/i18n-20261213/wave64/290D/reader/frames.json)来自 14ZDDH 和 14ZDDI，快照 24f73e16c2。九个相关源码和资源文件与现有工作区一致。核对原图和控件树散列、图中标签、3/4 与半球卡读数。见[小屏英文](../../../output/i18n-20261213/wave14/review-zddh/aim-terms-en.png)、[常规屏繁中](../../../output/i18n-20261213/wave14/review-zddi/aim-practice-zh-Hant.png)。
- [T01 旧版两批六张小屏表格](../../../output/i18n-20261213/wave64/290D/theory.json)已按行核对 1/4、半球与 3/4 的名称和切角，未把母球偏转角当切角。14ZCC 和 14ZO 的 T01 源文件与当前一致，语言文件整体已变化，故只引用相符行。[简中](../../../output/i18n-20261213/wave14/review-zcc/language-theory-cut-zh-Hans-theoryT01-table.png) · [繁中](../../../output/i18n-20261213/wave14/review-zcc/language-theory-cut-zh-Hant-theoryT01-table.png) · [英文](../../../output/i18n-20261213/wave14/review-zcc/language-theory-cut-en-theoryT01-table.png)
- [反例测试](test_aim_terms.py)复现错名，按语种交换短名、辅助标签、切角、F/G，共 12 个变体均被拒绝。[离线回归](../../../output/i18n-20261213/wave64/290D/tests.log)共 224 项通过。[试读页](aim_reader.py)引用小屏原图，[离线浏览器](../../../output/i18n-20261213/wave64/290D/browser.log)在 320 和 940 px 下验证图片、宽度及含换行的测试答案下载。仅用模拟输入。未修改 App、用户数据或发布配置，未重拍或重建 iOS 包。

## 教练与读者分开记录

先按[人工验收清单](HUMAN-ACCEPTANCE.md)完成首课八问。专项只给对应语言的独立题面，三组分别记录匿名编号、常用语言、地区、日期和题面版本，不向读者提供本页。请教练单独指认三处，解释偏移与重叠，并核对比半球薄时瞄准线应离目标球心更远。若读者把 G 当作 F、把打点当接触点或把 1/4 打成 3/4，记录引发误解的具体标注及原话，退回对应语言和场景修改后复测。口头习惯差异和动作误解分开记录。英语、台湾、香港、教练均待验，此专项不增加首课前置条件。
