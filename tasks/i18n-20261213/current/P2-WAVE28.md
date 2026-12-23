# C11 至 C19 · 近停、跟进、缩回与加塞

2026-12-15 · 术语决策只适用于指定教学场景。正文、提醒、物理参数与近似说法分开核对。地区用词仍需繁中和英语读者试读。

## 先看是哪颗球和哪个阶段

| 场景 | 英文 | 繁中候选 | 反例与适用边界 |
|---|---|---|---|
| c016 正面碰球后母球仅向前或向后移动一小段 | short follow and draw，原理中用 stun follow / stun draw | 短跟與短拉 | 依据当前六杆实录和训练目标取课名。不能将所有「斯登」替换成短跟与短拉，切球中的 stun 另核碰撞时纵向旋转。 |
| c073、074 加塞后母球刚离开皮头就偏离出杆方向 | squirt | 母球出發時的偏移 | 观察母球起始方向和杆向。不能把到达目标时的全部偏差写成这个角度。 |
| 母球在台呢上滑行时路线弯曲 | swerve | 母球路線彎曲 | 需要考虑杆尾抬高、侧旋和球速。不能用短杆出发角直接推出远台进球点。 |
| 母球相对原瞄准线的最终横向偏移 | net cue ball deflection | 母球到達目標時的總偏移 | 需要看行进距离和弧线，避免单用 deflection 让读者猜测观察时刻。 |
| 球球接触时摩擦导致目标球偏离两球连心线 | throw | 目標球受摩擦偏轉 | 观察的是目标球。c073 第一形母球直接入袋，不涉及两球碰撞造成的偏转。 |
| 瞄准时主动调整 | adjust your aim / compensate for squirt | 調整瞄準方向 | 让点是人的操作，不能把每一杆的瞄准修正量都当作挤偏角。原始杆向、碰撞事件、入袋与否分栏。 |

[Tom Ross 的 Stun Follow and Stun Draw](https://drdavepoolinfo.com/resource_files/trcd/CueTimes%20PDFs/199%20Stun%20Follow%20%26%20Draw.pdf)给出停球基础上的短距离控制练法。对应 [c016 当前实录](../../../output/i18n-20261213/wave28/C13/review/review.md)。采用现行正面直球六档，不用退役侧切档案推断目标。

[Alciatore 对 squirt、swerve 和净偏移的定义](https://drdavepoolinfo.com/FAQ/squirt/confusion/)用于区分出发方向与到球位置。[影响因素说明](https://drdavepoolinfo.com/FAQ/sidespin/aim/effects/)用于限定条件。[Throw Shots You Need to Know 第 1 页](https://drdavepoolinfo.com/bd_articles/2025/march25.pdf#page=1)用于确定偏转的对象。[App 的击球实现](../../../CuePhys/Core/Physics/CueBallStrike.swift#L95)用于核对角度与符号。教学用语与具体实现互相核对，不能把单次模拟参数当作实桌常量。

## 原文与实录不完全一致时

- [c003](../../../output/i18n-20261213/wave26/C11/review/review.md)、[c004](../../../output/i18n-20261213/wave26/C12/review/review.md) 和 [c015](../../../output/i18n-20261213/wave28/C13/review/review.md)分别标明母球自落。c004 第二形第 1、2 杆母球落袋，原稿第 2 杆只有图注，保留结构，在开局说明两次失误。示范路线不能当作达标结果。
- c014 的标准保留“约 5 公分以内”。七杆录制中，母球停止时的球心距 8 号原球心 52.54–57.55 mm，距假想球心 0.27–8.10 mm。请教练确认参照点。不能改为严格 50 mm 自动判定，也不能用另一参照点证明全部达标。[七杆复核记录](../../../output/i18n-20261213/wave26/C12/review/review.md)
- c010 和 c014 英文互引定为 Stop Shot Distance Ladder，繁中为「定桿距離階梯」。首课里的练习引导保持不变。c023、c014 与 c016 互引核对短跟短拉，c004 与 c017 核对远距离拉杆。参看[按版本核查的字段](../../../output/i18n-20261213/wave28/crossrefs-15.json)。
- c018 对照[原始图与说明](../../../output/i18n-20261213/wave28/C14/review/review.md)。桌边的下短库换成左短库，横向落点比较换成上下位置比较。低左、低右等打点保留击球者视角。下游必须按字段核对，不能全局互换左右。

复述时分别问“刚出杆时母球往哪里偏”“到达目标时看的是哪条线”“目标球方向受哪个接触影响”“图中哪一杆仅用于观察失误”。通过条件按 [P2 总表](../TERMINOLOGY.md)记录术语、条件与反例。尚无实际教练或地区读者签核。
