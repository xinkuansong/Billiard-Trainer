# 瞄准原理两幅图的文字边界

2026-12-16 · A2 · [从角度预测进入](WAVE286.md) · [教学阅读页面卡](../../table-page-adaptation/P11-READING.md)

## 问题与复现

[小屏英文原始画面](../../../output/i18n-20261213/wave14/review-zddc/language-quiz-destination-large-en.png)中，图下方的 Cue ball 释义完整，图内同名标注缺了开头。两者都能在[辅助树](../../../output/i18n-20261213/wave14/review-zddc/language-quiz-destination-large-en-tree.txt)里找到。旧断言用词条存在来核对接触点与瞄准点，无法检出另一处文字越界。

按图框左右各 32 pt 外距测量。图内 [BTFigureTag](../../../CuePhys/Core/Components/BTTableFigure.swift) 在文字外另有横向 5 pt、纵向 1.5 pt 内边距。下列越界量为标签外接矩形超过图框的距离。两矩形相交只说明有挤压风险，实际文字缺失看原图。

| 旧版竖屏名词图 | 简中 / 繁中 | 英语 |
|---|---|---|
| [SE 3，375 pt](../../../output/i18n-20261213/wave14/review-zdar/aim-terms-en.png) | 文字仍在图内，底色左侧越界约 4.9 pt | 文字从 21.8 pt 开始，文字越界 10.2 pt，底色越界 15.2 pt |
| [17 Pro，402 pt](../../../output/i18n-20261213/wave14/review-zdap/aim-terms-en.png) | 底色左侧余量 8.8 / 9.0 pt | 文字仍在图内，底色越界约 1.3 pt |

[旧版实测记录](../../../output/i18n-20261213/wave64/288D/before.log) · [旧版繁中](../../../output/i18n-20261213/wave14/review-zdar/aim-terms-zh-Hant.png)。旧版英语标注的外接矩形还与 Aim line 相交。直接把下方标签往右挪会加重挤压。

## 修改与判定

[两图共用的实现](../../../CuePhys/Features/AngleTraining/Views/AimingPrincipleView.swift)把母球名放到球上方，按文字和底色所需宽度排版。空间够时与球心对齐，靠左时保留 4 pt 边距。图内标签仍沿用原组件固定字号。最大辅助字号用例只能核对该系统设置下实际显示出的画面。

[原生测试](../../../CuePhysUITests/S3_AimPointUITests.swift)用两个不同的标识逐图检查母球名和左边缘，保留原名词、练习入口和返回检查。[离线测量](check_aiming_tags.py)按已知卡片宽度和 θ 32° 所在区域区分图内外，名词图要求八个标签，切角图六个，逐对检查矩形交集，并核对原图和控件树摘要。脚本只针对这两种竖屏宽度。图形是否挡住球、线、引线或文字仍逐张复核。[219 项离线测试](../../../output/i18n-20261213/wave64/288D/tests.log)通过，包含底色越界、相邻重叠、图外同名词条及漏标反例。

按 [P11](../../table-page-adaptation/P11-READING.md) 复核嵌图和文档阅读。继承实际底图、等比投影、32° 示例、母球和目标球位置、假想球、接触点、瞄准点和线条。按业务调整两幅图的母球标签排版。没有全屏球桌操作，镜头、击球、计分和速度控件不适用。未重验横屏、iPad、深色、真机与读屏，未更改共用投影。

## 先修正测量，再判定结果

[ZDDE 小屏](../../../output/i18n-20261213/wave14/review-zdde/summary.json)两项中，最大辅助字号从答题页进入原理页通过。三语读图用例失败。原检查把标识挂在整个标签上，仍将返回的边框当作内部文字，再减 5 pt，算成 31 pt。以英语为例，[旧版](../../../output/i18n-20261213/wave14/review-zddc/language-quiz-destination-large-en-tree.txt)文字宽高为 41 × 12 pt，带标识的[新版](../../../output/i18n-20261213/wave14/review-zdde/aim-terms-en-tree.txt)为 51 × 15 pt，已含两侧各 5 pt、上下各 1.5 pt。左缘实际为 36 pt，距图框 4 pt。[原图](../../../output/i18n-20261213/wave14/review-zdde/aim-terms-en.png)与[七个状态重新测量](../../../output/i18n-20261213/wave64/288D/zdde-tags.json)均保留，未改原结果。

修正测试后，先断言整个标签高度至少 14.5 pt，再要求距图框最少 3.5 pt，按 4 pt 设计留半点取整余量。切角图滚动时让图的上下边缘也进入窗口。离线检查对带标识的胶囊与其余文字分别验证高度，未知尺寸报错，避免盲减或跳过内边距。[220 项含新反例通过](../../../output/i18n-20261213/wave64/288D/retest.log)，原来的胶囊越界和相邻重叠仍会报错。

## 包与数据边界

[本机 Release 模拟器构建](../../../output/local-test-runs/eb6d7aa6b11a40c880baedd4a734fcb9/run.json)通过。[九个相关文件与包内容复核](../../../output/i18n-20261213/wave64/288D/release-proof.json)对照 ZDDE。主包和实时活动扩展仍为简中，均无候选语言资源声明，候选文件 0。精讲图仍为 704 张、152,411,432 字节。构建临时目录已回收。没有真机安装、签名分发或发布。

[ZDDG 常规屏](../../../output/i18n-20261213/wave14/review-zddg/summary.json)仍含旧读图断言，英语出现相同误扣。整批 3/4，三项答题入口已通过。[七个画面复算](../../../output/i18n-20261213/wave64/288D/zddg-tags.json)中英语胶囊外框距边缘约 4.2 pt，简中、繁中分别约 8.7 和 8.8 pt。

## 两图的原生复验

ZDDH，iPhone SE 3 / iOS 17.0 / 375 pt，[一项三语流程通过](../../../output/i18n-20261213/wave14/review-zddh/summary.json)，[16 对原图与控件树](../../../output/i18n-20261213/wave14/review-zddh/index.html)。[名词图](../../../output/i18n-20261213/wave14/review-zddh/aim-terms-en.png)与[切角图](../../../output/i18n-20261213/wave14/review-zddh/aim-cut-en.png)中的 Cue ball 均完整，位于母球上方偏右，未覆盖球或瞄准线名。[边框测量](../../../output/i18n-20261213/wave64/288D/zddh-tags.json)覆盖六幅默认字号插图，以及 ZDDE 里通过的最大辅助字号英语跳转。最小左右边距为 4 pt。

ZDDI，iPhone 17 Pro / iOS 26.2 / 402 pt，[一项三语流程通过](../../../output/i18n-20261213/wave14/review-zddi/summary.json)，[16 对原图与控件树](../../../output/i18n-20261213/wave14/review-zddi/index.html)。[名词图](../../../output/i18n-20261213/wave14/review-zddi/aim-terms-en.png)、[切角图](../../../output/i18n-20261213/wave14/review-zddi/aim-cut-en.png)和 [ZDDG 答题跳转](../../../output/i18n-20261213/wave14/review-zddg/language-quiz-destination-large-en.png)中的英文均在图框内。[最小边距](../../../output/i18n-20261213/wave64/288D/zddi-tags.json)为简中 8.7、繁中 8.8、英语 4.2 pt。

ZDDH 与 ZDDI 使用同一快照 24f73e16c2。两台每台核六幅图，另各有一幅由最大辅助字号的英文答题入口跳入。14 张图共 100 处标注，外接框未相交，未见母球名遮挡球、角度或线名。三语从文末进入预测再返回均通过。复验与 ZDDG 只差测试文件，所测 App 代码自 ZDDE 起相同。[各版文件差异与索引检查](../../../output/i18n-20261213/wave64/288D/after.json)

[原生画面对照页](../../../output/i18n-20261213/wave14/review-288.html)直接引用 32 张截图，逐图提供对应控件树与测试摘要。[375 与 1024 像素宽度核对](../../../output/i18n-20261213/wave64/288D/compare-check.log)确认图片都能读取且对照页未出现横向溢出。网页宽度只描述报告自身。

## 本轮汇总

[56 批索引](../../../output/i18n-20261213/wave64/288D/current/matrix.tsv)中 53 批有部分 UI 实测，2 批仅静态核查，1 批有部分单元实测。[界面用例索引](../../../output/i18n-20261213/evidence.html)按方法、机型、系统取最近一次为 347/348，唯一未通过的是 [4C 旧基线](WAVE196.md) testBaselineRecord。索引跨多个快照，不等于单一候选包的通过率。各批已核对回传、截图及控件树摘要，受管构建和模拟器已归还，失败原件保留。首课真人复述、教练核对和[其他人工验收](HUMAN-ACCEPTANCE.md)仍待完成。
