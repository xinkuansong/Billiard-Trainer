# 小屏球位、角度读数与图注

2026-12-15 · [日程与推荐课](WAVE132.md) · [实际截图索引](../../../output/i18n-20261213/evidence.html) · [测试和版本记录](WAVE130.md)

## ZBK 复测

iPhone SE 第三代、iOS 17.0 模拟器，快照 f3fa5d6c。[11 项原生测试](../../../output/i18n-20261213/wave14/review-zbk/summary.json)通过 10 项，失败 1 项，跳过 0 项。回传中断后[只补缺的 335 个对象](../../../output/i18n-20261213/wave64/134D/resume-zbk.log)，[整包校验](../../../output/i18n-20261213/wave14/remote-zbk/fetch-verification.json)通过。[83 对截图与控件树](../../../output/i18n-20261213/wave14/review-zbk/frames.json)另核 SHA-256。

- [9 页导航复核](../../../output/i18n-20261213/wave64/134B/review.md)比对 36 对图树。英文页实图均只显示原生返回箭头，中间保留标题，辅助标签为 Back。[瞄准点对照表实图](../../../output/i18n-20261213/wave14/review-zbk/language-theory-spin-en-chart-back.png)。此结论限所列页面和系统，读屏仍需实机。
- [训练复核](../../../output/i18n-20261213/wave64/134A/review.md)核对录入、首答、总结与大字号详情。[英文录入](../../../output/i18n-20261213/wave14/review-zbk/language-angleTraining-en-input.png)的目标袋提示和按键之间仅余 0.75 pt，简繁中文的两道题仍有袋口被面板遮挡。各语题目不同。英文两张大字号图注可读，不据此推定图注支持字号缩放。
- K 球简中入题横屏净距 −5.393 pt，未达到 3 pt。旧竖屏取值与当前横屏不能互代。仅对静止俯视的 K 球，以当次舞台尺寸、相机正交比例、平移及旋转重算球框，保留投影诊断和原阈值。[134 增量](../../../output/i18n-20261213/wave64/134D/overlay-zbn.json)为 56042579。TP03、05–07、29、33 继承，13、22、24–26 调整，35 待验。

## ZBO 与下一批

[56042579 三项结果](../../../output/i18n-20261213/wave14/review-zbo/summary.json)中两项单元通过。[补齐 323 个对象](../../../output/i18n-20261213/wave64/136D/resume-zbo.log)，[整包核验](../../../output/i18n-20261213/wave14/remote-zbo/fetch-verification.json)通过。远端原生流程[简中入题](../../../output/i18n-20261213/wave14/review-zbo/language-contact-zh-Hans-entry-clearance-tree.txt)已恢复到 4.07 pt，[结果页](../../../output/i18n-20261213/wave14/review-zbo/language-contact-zh-Hans-result-clearance-tree.txt)仍为 −5.393 pt，后面语言没有跑完。入题测得文字宽度 289 pt，结果文字的控件框宽 207 pt，但内部排版宽度为 0 pt，同一时刻投影里有三球。旧逻辑把文字测量绑定到能否取得球位。改成始终保存实测文字尺寸，仍仅在允许投影、球静止时避让。[九个变更文件](../../../output/i18n-20261213/wave64/136D/overlay-zbp.json)冻结为 ffd762e0。小屏 ZBQ 11 项含三语库边图、角度与 K 球验证。常规 ZBP 95 项与小屏共用此版本。[56 批清单](../../../output/i18n-20261213/wave64/136D/current/matrix.tsv)按证据分列。

[首课索引](../../../output/i18n-20261213/evidence.html)现可按方案第 7 节五条路径筛选，包括失败和回退样本。可叠加机型、范围及是否有失败。按用例归类，未对未执行项目给出通过结论。[四种窗口](../../../output/i18n-20261213/wave64/136D/index-test.log)核过组合筛选、链接和横向溢出。

## 通过操作测试后发现的显示问题

1. [简中结果](../../../output/i18n-20261213/wave14/review-zbk/language-angleTraining-zh-Hans-result.png)用同题输入投影估算，文字贴住母球约 3.43 pt。[英文结果](../../../output/i18n-20261213/wave14/review-zbk/language-angleTraining-en-result.png)线名遮住 21.8°。结果页重新采两球和三个标注。先在上部避让球位，纵向放不下时允许在原窗口内横移，给线名预留实际可见文字框。默认键盘同时避球和目标袋，放不下时优先保证球位和最小按键尺寸，保持自定义布局。TP03、05–07、29、33 继承，09、13、22、24–26 按结果和输入调整，35 待验。
2. [滚动后详情](../../../output/i18n-20261213/wave14/review-zbk/language-sidespin-guide-en.png)标题和绿色背景局部对比估计 1.65∶1。详情导航栏用不透明主题底色。保留原生导航和滚动路径。
3. [库边旋转图](../../../output/i18n-20261213/wave14/review-zbk/language-theory-spin-en-spinAndEnglish-cushionFigure-detail.png)的线穿过两处图注。按图中实际 X–Z 投影只移动标签，轨迹、球位及端点未变。[校验](../../../output/i18n-20261213/wave64/134B/geometry.log)复现旧图交叠，135 组预测的最小余量为 3.22 pt。改后原图另验。TP01、08、09、32 继承，35 待验。T05–07 只处理测试附件名中的点号，保留控件标识。

## 资源与边界

[ZC](../../../output/i18n-20261213/wave64/116D/archive/closure-zc.log)、[ZD](../../../output/i18n-20261213/wave64/116D/archive/closure-zd.log)和[ZF](../../../output/i18n-20261213/wave64/116D/archive/closure-zf.log)后，按需移除的远端重复结果包共 9 份，合计 2,444,886,318 字节。本机完整结果、两端核验记录和[恢复说明](../../../output/i18n-20261213/wave64/116D/archive/README.md)保留。没有调整发布开关或增加试点内容。

## ZBQ 结果

[11 项通过，未跳过](../../../output/i18n-20261213/wave14/review-zbq/summary.json)。SE 第三代、iOS 17.0。4 项单元、7 项界面测试，快照 ffd762e0。[整包核验](../../../output/i18n-20261213/wave14/remote-zbq/fetch-verification.json)后匹配 [97 对图树](../../../output/i18n-20261213/wave14/review-zbq/frames.json)。按图组浏览，重点核对以下场景。

- [间距明细](../../../output/i18n-20261213/wave64/136D/clearance.log)。K 球各语言入题、首次结果、重试与再次提交共 12 次。最小净距 4.0675 pt。[英文结果](../../../output/i18n-20261213/wave14/review-zbq/language-contact-result-en.png)可见球位，瞄准线仍经过文字区域，未移动轨迹。三张入题截图都在设备旋转中间，净距来自当时的辅助框，不能据此签收稳定画面。
- [角度英文结果](../../../output/i18n-20261213/wave14/review-zbq/language-angleTraining-en-result.png)与三处标注无交叠。三语重新读取两球，最小 95.31 pt。本次的随机题与 ZBK 不同，保留旧题几何单元反例。没有判定所有题的键盘都能同时避开目标袋。
- [旋转图英文局部](../../../output/i18n-20261213/wave14/review-zbq/language-theory-spin-en-spinAndEnglish-cushionFigure-detail.png)。用三语实测标签框和既定线段[复算](../../../output/i18n-20261213/wave64/136D/actual.log)，三者最小线边间距均为 4.511 pt。英文理论流程及新附件名可用。部分简中理论页在 iOS 17 仍显示上一页名称，属于原有系统导航行为，未改全局简中返回。
- [详情滚后英文](../../../output/i18n-20261213/wave14/review-zbq/language-sidespin-guide-en.png)标题后已无绿色台呢。副分类文字仍偏暗。后续按既有小字颜色提升分类标签对比，保留主分类实底与副分类空心边框。[浅深色预估](../../../output/i18n-20261213/wave64/138D/contrast.txt)由资源 sRGB 合成推算。另改入题测试，要求横屏舞台在窗口内持续稳定再截图。三项定向核对在 [db0e1d1f](../../../output/i18n-20261213/wave64/138D/overlay-zbs.json) 合并，未单跑过渡版 ZBR。
- [本机内部版](../../../output/i18n-20261213/wave64/136D/readback.json)和[发布版](../../../output/local-test-runs/e68880280e384098bd5c16878b1e68a5/evidence/language.json)的 1,006 个 Swift 文件摘要一致。与 ffd762e0 的差异为 FreePlayView 编译器适配与 ShotAudioTests。主包与扩展内部版界面键各语 4,162 个，发布版未含试点语种或文件，保留 704 张原图。这次读回早于 db0e1d1f。
