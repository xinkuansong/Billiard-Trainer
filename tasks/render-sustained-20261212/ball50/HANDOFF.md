# R50 连续原图接口

已交付。原图目录 `/Users/song/projects/13.billiard_trainer/output/render-ball50-20261216/{roll,orbit}/{A,C,CD,J}/000.png` 至 `119.png`。每段 120 帧，60 Hz，时刻 i/60 秒，全部独立渲染。roll 为近景固定机位 10 号球滚动，orbit 为固定球绕拍。A 原球，C 台呢反弹，CD 加球面直射，J 再加反射。PNG 无损 8 位 RGB，640×480，左上原点，均取 1400×800 的中心同一矩形 (380,160,640,480)，无叠字无缩放。以根目录下 `ready.json` 出现为可用信号。只用于画质对照，非实时录屏。

01:16 已错开前一构建，进入 Mac 受管隔离作业 [0e5d4264](../../../output/local-test-runs/0e5d42649e854641993c2bd8eaad1937/)。CD 已纳入，程序摘要 fff1936f，镜面沿用 A。按 roll、orbit 各自播放，同段四组按同一整数下标配对。首尾是不同运动状态，循环切回第 0 帧的跳转不属于相邻帧。

01:18 [原图可读](../../../output/render-ball50-20261216/ready.json)，四版两段全数通过原始 RGB 复核。[相邻差](../../../output/render-ball50-20261216/residuals.json)按同屏坐标计算。可对看 roll 089 和 orbit 096，分别是两段 J 相对 A 不同像素数最多的画面。所有帧保持原样。
