# T02 与 guide.V04 · 精讲顺序、图集返回和续练入口

按[原验收项](../../../../test-plans/TP-P8-CuePhys-1.0.md#L19)，补核 1412 离线模拟器归档。正文配图控件顺序和关闭图集后的文章位置有证。正式身份逐页翻图、训练收起前后滚动位置与完整连续训练仍待核。没有启动测试、设备、解码或物理复算。

[逐图表](order.tsv) · [只读核对程序](check.py) · [1412 原件目录](../../../../../output/product-handbook/tech12/plus/edge/index.html)。在仓库根执行 `python3 -IB tasks/product-handbook/tech12/rates/sequence/check.py` 输出 TSV。基准为 output/product-handbook/tech12/plus/edge/manifest-edge.json。按表内帧前缀和下述后缀查 review-edge/frames.json，再按 fn 查 all/ 原件。73 对 PNG 与树均重算指纹并核对应方法通过。PNG 仅核摘要，以下位置和文本取自树，树也包含屏外控件。

|课|球形数|正文配图控件|按母序列核对参数的杆数|1412 全屏页数|
|---|---:|---:|---:|---:|
|定杆停点|1|8|7|2|
|中袋直线出杆|1|9|8|2|
|厚球分离角控制|3|20|17|6|
|初级蛇彩|2|15|13|4|
|贴库球处理|2|4|2|4|
|四球同袋走位|1|5|4|2|
|合计|10|61|51|20|

## 能确认的顺序

- 当前 6 份课件、10 份 DrillBoards、61 份 HEIC 和 12 份英繁语言文件共 89 份与 1412 冻结摘要相同。10 份球形序列逐字节等于 content/position_play/sequences/ 同名原件。沿课件 perFormation.token 取球形，再按 section.image 对应开局及 s01 至末杆。51 杆每杆的 spinX、spinY、velocity 均与序列原值相同。英繁各有 61 组标题与图注键，且绑定当前课件摘要。未审译文、图片像素语义或示范教学。
- 图集方法每形各核 poster、opened、shot、article-return 四对材料。简中原文中 61 个配图按钮从上到下的标题、逐段非空正文及图注均与课件相符。点开前和关闭后每一个按钮框相同，多球形的七个选择态均相符。中袋直线出杆初始正文分两段，五杆正文为空，按实际段落和标题图注核对。控件标识使用章节名，不能只凭控件推断图片内容。
- DrillTutorialView.swift 685–705、734–746 按当前球形筛出可加载图片，按出现顺序生成媒体项。全屏仅证各形 1/N → 2/N，分母均等于对应正文图数，第二页均有对应 s01 的 tutorialMediaParams 键。其余 41 页未在这一批逐页打开。初级蛇彩见表 39–53 行，球形一开局加八杆，球形二开局加五杆。两次返回均保持原球形，开局按钮纵坐标均仍为 228.1 点。图数不能当作训练完成量。

## 入口与续练

- 收藏回流和全屏图集是不同方法。1412 隔离测试 delta/CuePhysUITests/CueLanguageUITests.swift 5351–5412 从收藏打开精讲、上滑、加入今日、开始、暂停最小化再展开。五课各普通与模拟 Pro，贴库只计模拟 Pro。11 条路径各取 guide、steps、resume 三对图树。首形正文按钮序列在上滑前后相同、位置变化。恢复后均见同名 training.tutorial.open 和组进度。蛇彩两条均为球形 1/2、第 1/8 杆，未进入第二球形继续打。总览和单项不同，无法由此判断训练滚动位置保留。
- 另查旧批 output/i18n-20261213/wave14/remote-zdbq/evidence/tests.log 519、886、1257 行，定杆停点三语训练精讲通过。review-zdbq 的 lesson-full 与 lesson-next 三语六对原件摘要相符，见 5/8 和 6/8。简中 s04 → s05 后关闭图集、关闭训练精讲、重见计时控件见 874–884 行。旧批课件 JSON 同当前，但两张 HEIC、DrillRecordView 和 DrillTutorialView 已变化，只作旧版旁证。现行 DrillRecordView.swift 103–106、144–150 有训练精讲入口，DrillTutorialView.swift 131 初始选第一个球形。
- 下一步只补未证页、正式身份、非初始组位的训练中精讲返回、续练与滚动保持，以及同候选全量保存。旧批提前结束记录和新增离线单元方法不能直接转作整条界面通过。
