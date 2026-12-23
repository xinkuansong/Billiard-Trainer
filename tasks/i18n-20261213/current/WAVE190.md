# 训练数字输入与教学视频

2026-12-16 · [完整方案](../PLAN-v1.md) · [人工验收](HUMAN-ACCEPTANCE.md) · [动作库与每日清台](WAVE178.md)

## 历史成绩与手动补记

系统语言、键盘与 App 所选语言可以不同。原来粘贴全角 ４５ 或阿拉伯文数字 ٤٥ 时，Swift 的整数初始化都返回空值，手动补记被禁用，历史数据编辑也无法提交。现由 [TrainingIntegerInput](../../../CuePhys/Data/Services/TrainingUtilityStore.swift) 读取十进制数值，供[补记分钟](../../../CuePhys/Features/Training/Views/Utilities/ManualTrainingView.swift)和[历史编辑](../../../CuePhys/Features/History/Views/TrainingDataEditorView.swift)共用。校验、逐组合计和写回使用同一规则。只解析数字字段，保留笔记、动作名与计量原值。仍按现有范围判断，补记限 1–1440 分钟。空进球数为零，空用时表示未记录。

[本机解析检查](../../../output/i18n-20261213/wave64/190D/numeric.log)遍历当前 Swift 运行库的 770 个十进制字符。保留正负号、空格和溢出的原有规则，分数、小数、罗马数字、带圈数字和尾随单位不能截断成合法成绩。另用新读取上下文检查写入的 4/12 与 150 秒，混合数字导致整条训练目标溢出时须拒绝保存。

## 离线视频

[范围约定](../FIGURES.md)和[术语表](../TERMS.md)把走位用于下一杆的母球位置安排。英文在展示击球和走位的阶段使用 Shot and position play。打点、杆速与实时回放共用词表。选项显式传入，默认沿用简中，未启用的语言回到简中。只涉及已有序列出片工具，未增加 App 内视频入口。没有分语种保存三份配图。

[旧简中样本](../../../output/3d-v63/W08/encoded-sequence/551D55CA-EB89-4A31-8A63-BDBFAD25909A/capture-1.0x-30fps.mp4)只用于建立[解码基线](../../../output/i18n-20261213/wave64/192D/archived.json)。尺寸 402 × 786，30 帧每秒。261 帧均有进度行，前 45 帧的参数区留空，后 216 帧有参数。新增[逐帧检查](check_video_strips.py)核画幅、帧率和出现时刻，文字含义与截断须看原件。[离线测试](../../../output/i18n-20261213/wave64/192D/tests.log)139 项通过，覆盖提前显示、迟显、中途丢行及截断。

[ZCT 逐项结果](../../../output/i18n-20261213/wave14/review-zct/tests.json)中历史编辑 8 项、手动补记 4 项全部通过。另有布局恢复通过、动作库失败，见[分项记录](WAVE196.md)。ZCU [编译成功](../../../output/i18n-20261213/wave14/remote-zcu/evidence/build.log)后遇到[受管设备容量上限](../../../output/i18n-20261213/wave14/remote-zcu/evidence/lifecycle.log)，没有执行视频测试。ZCX 使用同一来源和七项选择器。

### 三语实测

[ZCX 原始测试](../../../output/i18n-20261213/wave14/review-zcx/tests.json)在 iPhone 17 Pro 模拟器、iOS 26.2 通过 7/7，未跳过。[三语成片对照](../../../output/i18n-20261213/wave14/review-zcx/movies/index.html)和[21 张导出原帧及面板](../../../output/i18n-20261213/wave14/review-zcx/stills.html)均取自 XCTest 附件，另存[图片摘要](../../../output/i18n-20261213/wave14/review-zcx/stills.json)。

| 项目 | 核验结果 |
|---|---|
| c071 第八杆 | 复合打点高 45% 和右 50%，杆速 1.0 m/s。英文 High 45% · Right 50% 与 Very soft 1.0 m/s 完整，条宽 1079 px，两种中文均为 956 px，高 120 px。瞄准面板宽 280 px，参数与原杆一致 |
| c042 第一杆原帧 | 1080 × 2106，按每秒 2 帧检查观察、准备、出杆、运动、停稳。观察阶段无参数，后三个阶段与准备阶段的参数行灰度相同。准备时显示低 78% 和 1.3 m/s |
| 同一杆实际 MP4 | [简体](../../../output/i18n-20261213/wave14/review-zcx/movies/c042-movie-zh-Hans.mp4) · [繁體](../../../output/i18n-20261213/wave14/review-zcx/movies/c042-movie-zh-Hant.mp4) · [English](../../../output/i18n-20261213/wave14/review-zcx/movies/c042-movie-en.mp4)。[逐帧检查](../../../output/i18n-20261213/wave14/review-zcx/movies/report.json)每段 402 × 786、每秒 12 帧。各 107 帧均有杆序，前 18 帧不显示参数，后 89 帧持续有参数。另抽看第 2 秒的[简中](../../../output/i18n-20261213/wave14/review-zcx/movies/sample-zh-Hans.png)、[繁中](../../../output/i18n-20261213/wave14/review-zcx/movies/sample-zh-Hant.png)与[英文](../../../output/i18n-20261213/wave14/review-zcx/movies/sample-en.png)画面 |

此处为单杆导出回归。其他课程、完整多杆视频、真机播放、相册授权和分享送达均不计入。视频只作为内部测试附件保留，App 资源仍共用。
