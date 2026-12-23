# 训练历史、分享和布局实测

2026-12-16 · [原生页面和控件树](../../../output/i18n-20261213/wave14/review-zco/index.html) · [九张分享卡原件](../../../output/i18n-20261213/wave14/review-180.html) · [人工验收清单](HUMAN-ACCEPTANCE.md) · [练习重试与旧数据恢复](WAVE174.md)

## 历史工具记录

[ZCO](../../../output/i18n-20261213/wave14/review-zco/tests.json)在 iPhone 17 Pro 模拟器 iOS 26.2 上通过 9 项，未跳过。下列结果包括工具读数、分享卡、相册模拟失败和返回历史。

- [原深色画面](../../../output/i18n-20261213/wave14/review-zcl/lesson-languageMixedTools-en.png)与[修复后](../../../output/i18n-20261213/wave14/review-zco/lesson-languageMixedTools-en.png)来自同一机型、同样的隔离样本。原时长和时间沿用了三级文字色，三语 18 处测量值低于 4.5∶1。改用已有的主文字色和注释色，保留中文笔记及标题回退。另见[浅色](../../../output/i18n-20261213/wave14/review-zco/lesson-languageMixedToolsLight-en.png)。
- [测量方法](../../../output/i18n-20261213/wave64/180D/contrast.cjs)按控件树中的每个文本框在原始截图取样，按 sRGB 亮度对比度第 99 百分位估计实心笔画，另记最大值。每张 2 个标题和 6 项读数，共 6 张图。[修复前](../../../output/i18n-20261213/wave64/180D/before.log)深色最低 2.17∶1，[修复后](../../../output/i18n-20261213/wave64/180D/after.log)两种外观的 48 处最低 6.70∶1。这里只测两条样本记录在该位置的显示效果，不代表任意滚动位置或整页无障碍已通过。

## 分享卡与相册

- 原分享卡限制简中动作名一行、其他语言两行。现用同样的三行上限，卡片随内容增高。保留字体、主题、先后次序和比分。测试从渲染器输入开始，使用两条有旧名称的动作和混合笔记。三语分别输出 1125 × 2896 PNG。查看[原图](../../../output/i18n-20261213/wave14/review-180.html#long)，概览与明细中两条名称的尾部均可见。第一项 16/20，第二项 5/10，总计 21/30 和 70%。图中的中文来自历史样本。没有验证所有长度、任意字体或从历史数据库读取后的重排。
- 另测公开、隐藏成功率各三张原图，及超长训练记录的导出高度上限。[输出清单](../../../output/i18n-20261213/wave64/180D/cards.json)记录原附件路径、尺寸、方法和摘要。[对照页检查](../../../output/i18n-20261213/wave64/180D/cards-test.log)覆盖四种浏览器宽度。
- 授权和写入分开验证。单元测试在授权返回时取消，确认写入为零。写入已提交再取消，不显示成功，不能据此认定已经撤销照片。写入方单独取消保留取消语义。授权拒绝、受限、未定均不执行写入，首次写入报错后重试成功。
- 三语从真实总结页打开分享，使用独立模拟按钮。依次模拟[拒绝](../../../output/i18n-20261213/wave14/review-zco/lesson-photoDenied-en.png)、[受限](../../../output/i18n-20261213/wave14/review-zco/lesson-photoRestricted-zh-Hant.png)、[写入失败](../../../output/i18n-20261213/wave14/review-zco/lesson-photoFailed-zh-Hans.png)。仅拒绝提示去系统设置。每次提示关闭后预览和保存入口仍可用。返回总结后从已保存状态进入历史详情。未调用系统相册、微信或真实账号。真实授权、入册、第三方交接另验。
- [本机 Release 模拟器包](../../../output/i18n-20261213/wave64/180D/release.log)与[版本对照](../../../output/i18n-20261213/wave64/180D/versions.log)只覆盖 ZCO 这批涉及的源文件。Release 主程序中未发现这两类模拟开关，保留 704 张共用图。未签名发布。

## 动作库和每日清台

[ZCN](../../../output/i18n-20261213/wave14/review-zcn/summary.json)一过一败。两项分别追踪。

- 动作库从简中用英文检索，切到繁中后脚本直接寻找藏在二级导航后的页签，停在「語言」。已改为核选中态、返回一般设置、再返回个人页后进入动作库。保留收藏、检索词、难度、结果 ID 与滚动位置的断言。原失败不判成 App 丢失收藏。
- 每日清台使用隔离偏好与同一 2D 局面。在编辑器将「上一步」放大到 105%，再拖动并保存。打开、取消、切换三语、重新进入后核模板 ID 和实际控件框。[拖动后](../../../output/i18n-20261213/wave14/review-zcn/language-layout-moved-zh-Hans.png)和[英文退出编辑后](../../../output/i18n-20261213/wave14/review-zcn/language-layout-applied-en.png)来自原生页。[逐键对照](../../../output/i18n-20261213/wave64/182D/measure.log)显示七个编辑控件的中心与尺寸误差在 1 pt 内，三语实际按钮框一致。该局面的「上一步」处于禁用状态，本次只验位置，不声明实际执行过撤销。
- 适用项沿用[球桌规范](../../../docs/design/table-pages/球桌页面统一规范.md)。TP01 继承动作详情返回与每日清台正式入口，TP03、TP19–21、TP28 继承横屏有效区域、菜单、选择与布局模板，TP35 按模型、实际控件和截图分列结果。TP27 继承页面与模式隔离。按业务核对编辑前后局面一致。球桌的击球、物理与相机没有改动。旧布局恢复与小屏另验。

## 非空旧模板的恢复条件

[原失败 ZCP](../../../output/i18n-20261213/wave14/review-zcp/summary.json) · [进入编辑](../../../output/i18n-20261213/wave14/review-zcp/language-layout-legacy-before-en.png) · [恢复时的提示](../../../output/i18n-20261213/wave14/review-zcp/language-layout-legacy-draft-en.png) · [原生测量](../../../output/i18n-20261213/wave14/review-zcp/language-layout-legacy-draft-en-tree.txt)。常规机横屏，原样本「旧版 A」只有名字，转换逻辑在没有位置意图时直接返回。此次把旧版回放组上移 3 pt，只在 Debug 模拟器隔离存储生效。诊断包在控件树加了原生安全区读数，未改变判定。窗口为 874 × 402 pt，编辑区与页面均为 874 × 382 pt，原点都在左上，顶部安全区 0 pt，底部 20 pt。当前方向已稳定，旧条件仍提示等待窗口方向与页面测量一致。

页面中的组用左上为原点的逻辑点，向右和向下为正。旧组避让按真实页面范围计算。单键中心先转到所属窗口，再除以窗口宽和高。按[原图与数值核对](../../../output/i18n-20261213/wave64/182D/measure.py)，两键的目标纵坐标分别为 308 和 356 pt，若误用页面高度归一化，再乘窗口高度，绝对误差将达 16.13 和 18.64 pt。

保留等尺寸入口。新增分支只处理每日清台手机横屏，使用同一次原生窗口、宿主与安全区测量。页面与宿主须全宽、左上对齐，高度差须与实测底部安全区一致。指定调试视口、错位、测量过期、缺读数时不按此分支放行。保留旧组碰撞和窗口限制、备份、模板隔离、现有方向判定及稳定等待。未变更归档格式。

## 小屏首轮与重测条件

[ZCQ 三项原失败](../../../output/i18n-20261213/wave14/review-zcq/tests.json)来自 iPhone SE 第三代模拟器 iOS 17.0。横屏时窗口和页面均为 667 × 375 pt。该批在安全区补丁前冻结。

- [保存前的位置](../../../output/i18n-20261213/wave14/review-zcq/language-layout-moved-zh-Hans.png)和[保存后的控件树](../../../output/i18n-20261213/wave14/review-zcq/all/BF84C598-342E-4742-B569-30C4571897A9.txt)都保留 105% 和移动后的「上一步」。点击保存后编辑器未退出，缺少当时输入值和确认按钮状态。复测先核名称和可用态，再截图和点击。
- [旧模板列表](../../../output/i18n-20261213/wave14/review-zcq/language-layout-legacy-en.png)返回成功。再次查询旧模板入口时进程退出，未点旧版 A。[崩溃报告](../../../output/i18n-20261213/wave64/188D/zcq.ips)与设备 ID、进程 29549、时间匹配。主线程从 XCTest 取控件属性进入高日志量隔离回调，最终在 strcmp 触发 SIGSEGV。测试按准确标识查询，找到可点按钮即停，保留七键逐一测量、另存和局面对比。
- [英文单列](../../../output/i18n-20261213/wave14/review-zcq/lesson-librarySaved-en.png)的收藏按钮 44 × 44 pt，离卡片右上各 8 pt。清空筛选后脚本把第 4 项 c001 当首卡，在滚动前失败。改为等首项 c012 可点击，再滚动右栏，独立核对切语前后最接近屏幕中央的动作 ID 是否仍可点击。另查收藏按钮命中和边界。

## 常规机复测与控件范围

[ZCR 原始结果](../../../output/i18n-20261213/wave14/review-zcr/tests.json)共 8 项，6 通过、2 失败。六个模型测试覆盖旧几何、过渡方向、无法转换时保留待定、未知归档、另存与完整窗口换算。两项界面测试需要复测。动作库同样停在错误的首卡假设，重测版已修订。

[恢复前](../../../output/i18n-20261213/wave14/review-zcr/language-layout-legacy-before-en.png) · [草稿](../../../output/i18n-20261213/wave14/review-zcr/language-layout-legacy-draft-en.png) · [另存后](../../../output/i18n-20261213/wave14/review-zcr/language-layout-legacy-applied-en.png) · [控件树](../../../output/i18n-20261213/wave14/review-zcr/language-layout-legacy-applied-en-tree.txt) · [各键差值](../../../output/i18n-20261213/wave64/188D/zcr-geometry.txt)。对照截图及控件树摘要后，七项草稿均匹配。另存后的「上一步」与「回放」纵向中心分别是 308 和 356 pt，位移均为 −3 pt。打点和杆速的中心及尺寸误差均不超过 0.5 pt。击球文字框仍在原来 60 × 60 pt 的位置，所属按钮的可访问性范围却为 60 × 319.7 pt，覆盖上方仪表。这一现象在 ZCN 的三语非编辑态也可见。保留 1 pt 上限，分开核对关闭编辑后的按钮和仪表。未在本人设备执行击球或实听。

[本机 Release 结果](../../../output/i18n-20261213/wave64/188D/release.log)与[冻结输入核对](../../../output/i18n-20261213/wave64/188D/release-version.log)覆盖 ZCS 的 15 份相关文件，ZCR 与 ZCS 在这批 App 输入一致。704 张共享图，模拟相册、历史故障和旧模板夹具开关未出现在可执行文件。该构建不含稍后的数字输入和视频选语变更。测试目标未随 Release 运行。

## 小屏第二轮

[ZCS 逐项结果](../../../output/i18n-20261213/wave14/review-zcs/tests.json)一过两败。旧模板进入、返回、另存和重开全程通过。原模板 ID 与操作前局面都保留。读回[草稿](../../../output/i18n-20261213/wave14/review-zcs/language-layout-legacy-draft-en.png)、[另存](../../../output/i18n-20261213/wave14/review-zcs/language-layout-legacy-applied-en.png)、[重开](../../../output/i18n-20261213/wave14/review-zcs/language-layout-legacy-reopened-en.png)和[取消后](../../../output/i18n-20261213/wave14/review-zcs/language-layout-legacy-retained-en.png)，[核对 24 个位置和尺寸](../../../output/i18n-20261213/wave64/188D/zcs-geometry.txt)。编辑态七键、退出后五键均在 1 pt 内。原来触发进程退出的重复读取已消除。

- [新建输入框](../../../output/i18n-20261213/wave14/review-zcs/language-layout-save-zh-Hans.png)有光标，白色底上看不到名称。[控件树](../../../output/i18n-20261213/wave14/review-zcs/language-layout-save-zh-Hans-tree.txt)给出 54A、保存可用与系统滑行键入引导。点击后编辑器仍在。[旧版 A](../../../output/i18n-20261213/wave14/review-zcs/language-layout-legacy-save-en.png)预填名称同样看不见，键盘正常且能保存。保存逻辑和文字可见性分列。
- [英文滚动](../../../output/i18n-20261213/wave14/review-zcs/lesson-libraryScroll-en.png)时中部为第 4 张 c001，切回[简中双列](../../../output/i18n-20261213/wave14/review-zcs/lesson-libraryScroll-zh-Hans.png)后它仍在第二行，首卡 c012 重新出现。首卡离屏断言未通过。因双列第一屏可放下原来单列多行，需在更深位置复核原动作 ID。三语过滤态中收藏点击区、原查询和当前筛选都通过。
