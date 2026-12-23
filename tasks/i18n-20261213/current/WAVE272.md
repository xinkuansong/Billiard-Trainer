# 272A–D · 检查界面里写死的英文和中文

2026-12-16 · P1、X3 · [旧源码复验](../../../output/i18n-20261213/wave64/272D/replayed/summary.json) · [当前索引](../../../output/i18n-20261213/wave64/272D/final/calls.tsv) · [逐条判断](display-call-review.tsv)

简中和繁中设置的「浅色」按钮已有译文，但滚动容器的值仍是英文 light。原有汉字扫描看不到这类问题。训练首课还有一处当前时长和五档滚轮共享英文缩写。按[修改前 554 个文件的摘要](../../../output/i18n-20261213/wave64/272D/before/files.json)重建只读输入，使用同一版检查器重跑，拦下这 8 处。修订后 763 条线索减为 755，153 条来自预览。对照[本轮结果](../../../output/i18n-20261213/wave64/272D/final/summary.json)，58 条纳入逐条复核的调用均有出处。

## 检查边界

[SwiftSyntax 扫描器](display_calls.swift)记录字面量、参数名、调用、所在声明、条件编译分支和预览。区分控件标识和读值。当前强制核对范围包括 BT 组件中的汉字，以及无条件编译、没有经过其他函数包装的辅助功能字面量和 Text、Button 的拉丁字母直接文案。忽略行号移动，核对重复次数、组件、字段和条件分支。已知键名、公式、单位、调试探针等须有逐项判断。其余调用仅作为查找线索。动态拼接、间接数据、运行时是否能进入、读屏实际发音和真机触摸均需其他证据。

BT 组件中含汉字的 66 处包含 48 处预览、7 处 DEBUG 样例、8 处由启动参数指定的空态和布局探针、3 处仅模拟器的编排工具。两种视角保持 2D 和 3D。比较系统图标名称后返回撤销或重做译文的条件表达式不作为界面英文。

原有[中文扫描](remaining_ui.py)保留 7,113 条历史输入。两种检查共用文件摘要，开始与结束重新遍历，新增、移除或改动 Swift 文件均停止本次计数。[中文结果](../../../output/i18n-20261213/wave64/272D/final-ui/summary.json)记录 193 个直接展示候选、107 个中文枚举原值，原值无增减。两种扫描有重叠，不能相加算覆盖率。

## 导出字幕

[旧的例外表](../../../output/i18n-20261213/wave64/272D/previous.tsv)里原有两处打点和力度。[视频导出器](../../../CuePhys/Core/Media/SequenceVideoExporter.swift)已根据 captionLanguage 使用 tableTipPoint 和 libraryPower。清单只移除这两处。[摘要核对](../../../output/i18n-20261213/wave64/272D/video.json)表明导出器、读数组件、渲染测试与 [ZCX 原始视频抽帧](../../../output/i18n-20261213/wave14/review-zcx/stills.html)对应源码一致。本轮资源表整体已变化，另对两项核实繁中「擊球點、力道」和英语「Tip position、Speed」。沿用[上轮导出结论](WAVE190.md)的适用范围，本轮没有重导影片。

## 复验

从仓库根目录运行，使用独立输出目录。新增例外前核对真实调用路径。检查脚本不会自动采纳本次扫描结果。

```bash
python3 -B tasks/i18n-20261213/current/remaining_ui.py output/i18n-20261213/recheck-ui
python3 -B tasks/i18n-20261213/current/check_display_calls.py output/i18n-20261213/recheck-display
python3 -B -m unittest discover -s tasks/i18n-20261213/current
```
