# 小屏训练、英文返回与复测

2026-12-15 · [上一批](WAVE126.md) · [逐次原始验收](../../../output/i18n-20261213/evidence.html) · [56 批状态](../../../output/i18n-20261213/wave64/130D/current/matrix.tsv) · [方法与回执](../../../output/i18n-20261213/wave64/130D/current/queue.tsv)

## 小屏基线

iPhone SE 第三代模拟器，iOS 17.0，b56fed7c。[ZBG](../../../output/i18n-20261213/wave14/review-zbg/tests.json) 实跑 25 项，通过 23 项，失败 2 项，跳过 0 项。回传中断后只补取缺失的 861 个文件，全包 2,928 个对象核验后才确认收件。[补传记录](../../../output/i18n-20261213/wave64/128D/resume-zbg.log)和[回执](../../../output/i18n-20261213/wave14/remote-zbg/fetch-verification.json)留存。独立核对 [213 对原图与树](../../../output/i18n-20261213/wave64/130D/trace.log)的摘要，含失败前可用状态。自动断言通过的页面仍按实图复核。

- [K 球](../../../output/i18n-20261213/wave64/130A/review.md)简中结果的母球边缘到文案为 −5.393 pt，要求至少 3 pt。进题旧断言在竖屏取值，不能证明横屏通过。[128A](../../../output/i18n-20261213/wave64/128A/review.md)只为静止的 2D K 球启用本地投影，两处用同一个舞台坐标系，在文本测量后重取球心和直径。进题等横屏，失败时保留所有球和画面。没有调低阈值。TP03、05–07、29、33 继承，13、22、24–26 调整，35 待验。
- [大字号精讲](../../../output/i18n-20261213/wave64/128C/review.md)繁中成功，英文点击后 10 秒未取得球形选择器。失败画面不足以确定原因。现在要求入口高度至少 44 pt，整块在底栏上方才点中心，前后留图，保留选择器与后续动作断言。
- [三球测量](../../../output/i18n-20261213/wave64/130D/scores.txt)三语两项评分最小 44 × 44 pt，间隔 3.5 pt。[英文双分](../../../output/i18n-20261213/wave14/review-zbg/language-three-result-en.png)和[总结](../../../output/i18n-20261213/wave14/review-zbg/language-three-summary-en.png)显示重试后的读数与首答分别保留。TP09、33 继承，限固定题这几个状态。分离角、空间练习的本批三语方法也通过。

## 从实图追加的修订

- [角度和瞄准点](../../../output/i18n-20261213/wave64/130B/review.md)。[英文结果](../../../output/i18n-20261213/wave14/review-zbg/language-aimPointTraining-en-result.png)中 Answer 断词，模式行改用两列宽度。[角度输入](../../../output/i18n-20261213/wave14/review-zbg/language-angleTraining-en-input.png)中键盘遮挡提示和球，输入期把原提示全文放入左栏。2D 默认键盘按实际投影优先靠右，其次靠左或置于两球之间，预留 4 pt，最窄 220 pt。手动布局、3D、缺投影和没有足够空间时保持原位，仍可取消回看。后两种情况不能保证无遮挡。测试记录球边界与键盘外框，核提示、键高和有足够空间时的净距。球桌、相机、计分和持久化坐标不变。
- [低对比线名](../../../output/i18n-20261213/wave14/review-zbg/language-angleTraining-en-result.png)保留球色，角度页按亮度配黑或白底。总结时隐藏角度线名，角度与瞄准点两页压暗底图。TP03、05、06、07、29、33 继承，09、13、22、24–26 按输入和总结调整，35 待原图、实际命中和回退核对。
- [理论及图表导航](../../../output/i18n-20261213/wave64/130C/review.md)的英文树可能读出上一页英文，画面却是系统简中「返回」。仅在理论文章、旋转页和瞄准点对照表复用原生返回项，内部英文读 Back。保留系统出栈和手势，复核逐级返回。含点的控件 ID 原样保留，仅调整图证文件名。旧结果中未导出的局部图仍列为缺证。

## 版本和保留

[128 的四个文件](../../../output/i18n-20261213/wave64/128D/overlay-zbh.json)已完成[内部版读回](../../../output/i18n-20261213/wave64/128D/readback.json)和[Release 隔离](../../../output/local-test-runs/241e8687838f40608f180f9aa0f1d365/evidence/language.json)。两次本地 1,006 个 Swift 文件一致。内部版每语 4,162 个界面键，发行配置保留 704 张原图和 74 张缩略图，主包、扩展均无试点声明或文件。与远端差异为 FreePlayView 编译器兼容处理和独立音频测试。

[130 增量](../../../output/i18n-20261213/wave64/130D/overlay-zbj.json)冻结为 f3fa5d6c。小屏 ZBK 11 项针对原失败和上述变化，常规 ZBJ 84 项接续原计划。ZBF、ZBH、ZBI 未单独执行，保留最初的失败记录。新版本的原生结果另计。

按授权仅在队列空间不足时回收已核验的远端重复包。[ZA 回执](../../../output/i18n-20261213/wave64/116D/archive/closure-za.log)后累计 H、I、L、F、ZB、ZA 共 1,501,350,641 字节。保留本地原件和[恢复清单](../../../output/i18n-20261213/wave64/116D/archive/README.md)。
