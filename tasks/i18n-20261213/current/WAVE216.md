# 216D · 拍照建球形、母球速度分级和小角度带塞

[导航对照](../../../output/i18n-20261213/wave14/review-216.html) · [球桌检查表](P13-NAV.md) · [原始版本差异](../../../output/i18n-20261213/wave64/216D/overlay-zdba.json)

## 入口和判据

从练习首页直接打开拍照建球形时，上级没有导航标题。[导航入口](../../../CuePhys/App/MainTabView.swift)仅在这条路径的第一层沿用现有系统返回名称处理。未更改其他来源的上级标题、照片坐标、球号和保存方式。母球速度分级和精讲只补测试。对照[拍照和精讲用例](../../../CuePhysUITests/CueLanguageUITests.swift)、[速度表用例](../../../CuePhysUITests/V30W2TheoryPageUITests.swift)。以实际显示的箭头、目标导航栏下的按钮名称及返回目的页分别判断，内部切语和系统语言分开记录。

## iPhone 17 Pro · iOS 26.2

快照 7b59b69be3。[ZDBA 四项](../../../output/i18n-20261213/wave14/review-zdba/tests.json)通过，无跳过。[45 张原图与控件树](../../../output/i18n-20261213/wave14/review-zdba/index.html)已核对。[全屏缩览](../../../output/i18n-20261213/wave64/216D/zdba-pages.png) · [相同画面](../../../output/i18n-20261213/wave64/216D/pixels-zdba.log) · [回执](../../../output/i18n-20261213/wave14/remote-zdba/cleanup-receipt.json)。对照选取八处，三语共 24 个返回按钮均为 44 × 44 pt。左上只见系统箭头。简繁辅助名称为「返回」，英文为 Back。

- 拍照建球形。三语分别从选图页返回走位分类，再以内部两球样本进入确认。打开使用球形菜单，英文长项分行。进入[命名弹窗](../../../output/i18n-20261213/wave14/review-zdba/language-photo-en-name.png)并取消，确认原按钮可用。回到标记，移除 3 号后计数从 2 到 1，撤销回到 2，下一步再次显示球桌。点系统返回后原分类和拍照卡片可用。简中首次唤起键盘时下方出现系统滑行输入提示，未遮挡命名弹窗。未访问真实相册、创建个人模板或进入下游推演。
- 母球速度分级。从控球分类进入，核对[五档杆头速度与用途](../../../output/i18n-20261213/wave14/review-zdba/language-theory-t04-en-speeds.png)、表后解释、误区、关联入口和末句。读完点返回，确认文章消失并回到控球入口。简中、英文有相邻验收点同屏，重复帧不计为不同页面。
- 小角度带塞。在实际精讲内用内部开关切语，切换两个球形并复查第二个球形。英文栏内显示 [Sidespin Cuts](../../../output/i18n-20261213/wave14/review-zdba/lesson-c076-side-en.png)，正文保留完整名称 Small-Angle Cuts with Sidespin。故意移除译包后，英文和繁中均有[原文提示](../../../output/i18n-20261213/wave14/review-zdba/lesson-formationSwitch-en.png)，选中第二球形，标题、正文回到简中，左上未重复动作名。仅核返回图形与辅助名称，此用例没有点击精讲返回，未覆盖左滑或真机朗读。

## iPhone SE 第三代 · iOS 17.0

同快照 [ZDBB 两项](../../../output/i18n-20261213/wave14/review-zdbb/tests.json)通过，零跳过，范围为拍照建球形和母球速度分级。三语均走完两处返回路径。[36 对原图与控件树](../../../output/i18n-20261213/wave14/review-zdbb/index.html) · [全屏缩览](../../../output/i18n-20261213/wave64/216D/zdbb-pages.png) · [同屏记录](../../../output/i18n-20261213/wave64/216D/pixels-zdbb.log) · [回执](../../../output/i18n-20261213/wave14/remote-zdbb/cleanup-receipt.json)。

[确认页](../../../output/i18n-20261213/wave64/216D/nav-9.png)和[文章开头](../../../output/i18n-20261213/wave64/216D/nav-11.png)左上，简中为箭头加「返回」，繁中和英文为箭头。三语标题与按钮分离。按钮范围均为 65.5 × 44 pt。英文菜单内 Separation angles and position play 分成两行。命名框只查占位、取消和回到原场景，未测输入后保存。英文速度表需要纵向滚动，末行与注释可完整读到，未要求整表同屏。

## 版本与历史比对

两台模拟器[六次执行](../../../output/i18n-20261213/wave64/216D/events.tsv)均通过。[全部 81 张图的返回名称、尺寸和树行号](../../../output/i18n-20261213/wave64/216D/comparison.tsv)按场景与旧版比对。ZBW 的五处拍照、ZAI 的七处速度页英文返回名原为「返回」，同系统同名场景现在均为 Back。旧英文导航检索由 64 条减为 [52 条](../../../output/i18n-20261213/wave64/216D/after.tsv)，包含历史版本、系统搜索项和异名复验，不代表 52 个现存缺陷。三语对照页在 [四档窗口宽度](../../../output/i18n-20261213/wave64/216D/review-test.log)载入、解码和跳转均通过。

[构建核对](../../../output/i18n-20261213/wave64/216D/versions.log)包含试点表与主包、扩展摘要。Release 保留简中默认、704 张精讲图和 74 张缩略图，未放入内部试点文件。小屏本批不包含两项精讲测试。未测项目按[人工清单](HUMAN-ACCEPTANCE.md)与球桌检查表保留。
