# 第 112 批 · 小屏逐帧复查

2026-12-15 · [上批](WAVE110.md) · [主批明细](../../../output/i18n-20261213/wave64/112D/current/matrix.tsv) · [选择器和回执](../../../output/i18n-20261213/wave64/112D/current/queue.tsv)

## 已核对的旧版

ZO 使用 iPhone SE 3、iOS 17.0 模拟器。[122 组原图和控件树](../../../output/i18n-20261213/wave14/review-zo/index.html)均已复算摘要，按 0–39、40–80、81–121 组分开复核。原始结果 23 通过、13 失败，零跳过。控件存在、操作成功与画面合格分别判断。完整证据见[多批索引](../../../output/i18n-20261213/evidence.html)。

- [112A](../../../output/i18n-20261213/wave64/112A/review.md) · [英文扎杆](../../../output/i18n-20261213/wave14/review-zo/language-spatial-massePractice-result-en.png)的提示图标覆盖母球边缘。简中和繁中在这张球形上留有空隙。母球不在选球器的目标球列表中。
- [112B](../../../output/i18n-20261213/wave64/112B/review.md) · [薄球示例](../../../output/i18n-20261213/wave14/review-zo/language-theory-cut-en-theoryT01-thin.png)中实际切角 75°，模型偏折 11°。图例中白色虚线延长的是母球的原瞄准线，彩色虚线才是目标球方向。[绘制代码](../../../CuePhys/Features/AngleTraining/Theory/TheoryT01View.swift#L288)逐线核对了起终点。
- [112C](../../../output/i18n-20261213/wave64/112C/review.md) · 三球[简中](../../../output/i18n-20261213/wave14/review-zo/language-three-result-zh-Hans.png)、[繁中](../../../output/i18n-20261213/wave14/review-zo/language-three-result-zh-Hant.png)和[英文](../../../output/i18n-20261213/wave14/review-zo/language-three-result-en.png)都能看全两次成绩，但两个按钮均只有 32 pt 高。白色虚线还穿过白色的结果文字。

## 修改与判断依据

| 项目 | 处理 | 核验方法 |
|---|---|---|
| TP09、24，扎杆和跳球 | 按业务调整。仅在当前题已出结果、击球静止且显示通知时提供母球、目标球与黑八的键。沿用共用测量和投影。临时俯视、移动、相机转换、回放和设置中保留原定位。 | 同画面比较结果和在台各球的屏幕坐标及直径，检查距外缘至少 3 pt。3D 投影距离随视角变化。静止样例不能代替所有相机朝向。 |
| TP24、26、33，三球 | 继承原位置和详解。按钮使用共用 44 pt 下限，空间不足时将均分与数字同行，保留大字滚动能力。只对成绩文字加强局部阴影。 | 在小屏同时检查题号、两次分数及两处 44 pt 点击框完整入屏、不相交，点靠近间隙的边缘，核对两杆明细与各自分数。白色轨迹与文字对比仍需复看。 |
| 30° 法则 | 三语图注明确自然滚动和四分之一球至四分之三球厚度。英、繁消除量角基准指代歧义。依据 [Dr. Dave 的 30° 法则](https://drdavepoolinfo.com/faq/30-90-rules/30-degree-rule/)和本项目的示意图。 | 在切角超出适用范围时对读模型数值和图注，不能把 30° 当成该图的答案。90° 页另核末尾文字与误区解释，旋转页核完整示意图和读数。 |
| 扎杆和跳球判负 | 简中说明补全母球或黑八落袋、任意球飞出台面。与[实际判定](../../../CuePhys/Core/Training/SpatialQuizJudgement.swift#L88)、英繁对齐。 | 三语核对首碰前后和犯规条件。未改判定、计分、轨迹、命中或历史原值。 |

[首版编译失败](../../../output/local-test-runs/cf9d7e0b427b492ab8c4aef75a894e71/evidence/build.log)来自测试扩展统一使用主线程隔离，已有同步导航无法调用。已缩小到需要屏幕快照的测试链。未将失败包送测。

## 批次与回执

- ZAI、ZAJ 是第 110 批的配对。[Debug 读回](../../../output/i18n-20261213/wave64/110D/readback.json)核对 1,006 个 Swift 文件。远端的 FreePlayView 兼容拆分与本地不同，ShotAudioTests 使用先前冻结版。其他文件相同。[Release](../../../output/local-test-runs/7d74ad7ea500496fa7d941e233199db5/evidence/language.json)为模拟器构建，主包与扩展没有试点语种，含 704 张精讲图。
- ZAI 远端在准入线以上启动。匹配 4,674 个同路径、同内容、同执行位的只读文件，采用独立的写时复制。仅传 308 个不同文件。入队前按完整清单复验，未修改原快照。[实包图文清单](../../../output/i18n-20261213/wave14/bundle-zai.json)与 [ZAJ 缺图配对](../../../output/i18n-20261213/wave64/110D/pair.json)分列。回传中断的临时副本已按 2,466 份逐一比对并[核验保留件](../../../output/i18n-20261213/wave64/112D/reclaim-copy.json)。
- ZAO、ZAP 使用 [112 批修订](../../../output/i18n-20261213/wave64/112D/overlay-zao.json)，替代未运行的 ZAK、ZAL。ZAO [25 项的来由](../../../output/i18n-20261213/wave64/112D/scope.json)为原 13 项失败、7 项修改后重开和 5 项新增。ZAP 50 项专题。ZAI 早于这些修改，不能为其出具 UI 通过结论。
- [119 项离线检查](../../../output/i18n-20261213/wave64/112D/unit.log)通过。[逐项内容读回](../../../output/i18n-20261213/wave64/112D/read.log)每语 3,988 项，调试版每语 216 项。真实账号、设备读屏、地区试读、教练审稿继续单列。
