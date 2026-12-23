# 小屏定向复核和常规机修订

2026-12-15 · [18 张原图三语对照](../../../output/i18n-20261213/wave14/compare-zbw.html) · [常规机原始失败](WAVE142.md) · [56 批状态](../../../output/i18n-20261213/wave64/150D/current/matrix.tsv) · [用例和回执](../../../output/i18n-20261213/wave64/150D/current/queue.tsv)

## 常规机定向范围

[23 项用例](../../../output/i18n-20261213/wave14/selectors-zbw)包含上一轮全部 17 个失败方法。其余 6 项复查以下四处。[a22c429a](../../../output/i18n-20261213/wave64/144D/overlay-zbw.json)从 b0177709 增量冻结 7 个文件，仅将匹配的修改应用到远端不同编译器所需的 FreePlayView 分段版本。ZBV 未单独提交。

- [每日清台](../../../output/i18n-20261213/wave64/144A/review.md)。三语九球定局提示侵入母球约 5.2 pt。只调整已静止二维终局的提示，按实测卡顶和场上球占位寻找下移空间。测提示与球、提示与确认卡均至少相距 3 pt，保留原判罚、重开和操作断言。TP03、05–07、16–17、25、29 继承。TP09、21、24 按终局处理。未改物理、镜头和用户布局。
- [假想球练习](../../../output/i18n-20261213/wave64/144B/review.md)。原图有单箭头，英文辅助名称却为简中。复用同组页签返回修饰符，检查答前、结果、下一题和实际返回准度页。TP03、35 看实际导航。
- [历史日历](../../../output/i18n-20261213/wave64/144C/review.md)。旧英文日格宽 47 pt，Separation 从词内换行并撑到 64 pt。维持字号，优先整词，其次按空格分行，放不下时使用已有分类图标。保留日期、完整辅助名称和原始分类。
- [接触点示意图原件](../../../output/i18n-20261213/wave14/review-zbp/methods-replay-en.png)。原英文 Aim line 和 Cue ball 文本框在竖向交叠 2.3 pt。起点图签向下 14 pt，按真实图签尺寸限制边界。重播按钮保留胶囊底色，扩至至少 44 pt，检查边缘点击及文字间距。TP09、35 关注标注可见，图形投影、方向、接触点和轨迹继承原实现。

## 小屏补证

iPhone SE 第三代模拟器、iOS 17.0，快照 f8accf7d。[ZBU 三项全过](../../../output/i18n-20261213/wave14/review-zbu/summary.json)，[回传验证](../../../output/i18n-20261213/wave14/remote-zbu/fetch-verification.json)及 [26 对原图与控件树](../../../output/i18n-20261213/wave14/review-zbu/frames.json)的摘要核对通过。

- [英文入题](../../../output/i18n-20261213/wave14/review-zbu/language-contact-entry-en.png)与简繁中文均已稳定横屏。三语入题、首次反馈、重试与重交，逐次读取三颗球，框到球面的[最小值](../../../output/i18n-20261213/wave64/144D/clearance.log)均为 4.0675 pt。球路仍经过文字区域，此处只核球位避让。
- [英文详情](../../../output/i18n-20261213/wave14/review-zbu/language-sidespin-guide-en.png)副分类移到下一排，[繁中详情](../../../output/i18n-20261213/wave14/review-zbu/language-sidespin-guide-zh-Hant.png)同排。两种语言均可读到两个球形的全屏首图和各自图注。繁中虽传浅色偏好，RootView 的测试直达入口默认强制深色，本次两语实图均为深色。修正测试启动参数，未按偏好值记为浅色通过。

## 首课验收补核

- [共底图与阅读](../../../output/i18n-20261213/wave64/146A/review.md)。ZAI 第 40 项已通过预热缓存后改值、换序、换课及恢复的单元检查。去掉 D3、X1 的旧缓存待核标记。三项动作试点共有 44 张图，整包 704 张。全量离线检查不能证明全部在原生界面使用。阅读器内切换与退出后在设置切换分列。
- [试读材料](../../../output/i18n-20261213/wave64/146B/review.md)。当前发放与收卷见[首课试读](HUMAN-ACCEPTANCE.md#现在可以安排的首课试读)。此处仅回查本轮的五问[英语旧稿](../../../output/i18n-20261213/wave64/116D/reader/reader-en.html)、[繁中旧稿](../../../output/i18n-20261213/wave64/116D/reader/reader-zh-Hant.html)与无附图补题的[英语旧稿](../../../output/i18n-20261213/wave64/146D/reader/follow-up-en.html)、[繁中旧稿](../../../output/i18n-20261213/wave64/146D/reader/follow-up-zh-Hant.html)。第一份题面、截图与清单逐字节不变。补题按语言核验 c010 与 c076 试点文本和 c029 离线稿。当时补题另附[球形一](../../../output/i18n-20261213/wave14/review-zbu/lesson-gallery-1-large-en.png)和[球形二](../../../output/i18n-20261213/wave14/review-zbu/lesson-gallery-2-large-en.png)，繁中分别用[球形一](../../../output/i18n-20261213/wave14/review-zbu/lesson-gallery-1-large-zh-Hant.png)和[球形二](../../../output/i18n-20261213/wave14/review-zbu/lesson-gallery-2-large-zh-Hant.png)。
- [四档宽度离线检查](../../../output/i18n-20261213/wave64/146D/check.log)核对版本、填写、下载、重新打开、零外联与无横向溢出。回答均为测试输入。台港分开记录，保留原话。教练按[停点与切线](P2-WAVE32.md)、[皮头与旋转](P2-WAVE24.md)核对。需解释低击点与碰撞时旋转的关系、两个球形各 7 个位置左右塞都要打进，以及画面旋转和实际击球侧的区别。地区、技术和朗读复核仍待真人完成。
- [历史边界](../../../output/i18n-20261213/wave64/146C/review.md)。已保存记录与未提交草稿分开。简中主动结束进程后未提交的成绩与文字一起清空。是否持久化草稿、是否新增不可变多语快照仍待决策。本次保留既有中文快照和原文，不推断真实同步或系统内存回收行为。

## 常规机复测结果

iPhone 17 Pro、iOS 26.2 模拟器，a22c429a。[23 项实际执行](../../../output/i18n-20261213/wave14/review-zbw/summary.json)，22 通过、1 失败、0 跳过。[回传收据](../../../output/i18n-20261213/wave14/remote-zbw/fetch-verification.json)、[181 对图树](../../../output/i18n-20261213/wave14/review-zbw/frames.json)与[校验](../../../output/i18n-20261213/wave64/150D/trace.log)已核。用例逐名比对，[上次失败的 17 项有 16 项通过](../../../output/i18n-20261213/wave64/150D/results.log)。跨两版取每项最后一次结果为 94/95。两次运行的源码不同，未在单一版本完成全套复测。

- [定杆停点英文精讲](../../../output/i18n-20261213/wave14/review-zbw/language-library-guide-en.png)是居中标题与单一返回箭头。内部切语保留[第四杆](../../../output/i18n-20261213/wave14/review-zbw/lesson-sectionSwitch-en.png)及[第五杆全屏图序 6/8](../../../output/i18n-20261213/wave14/review-zbw/lesson-mediaSwitch-en.png)。[英文总结从预览返回后查看历史](../../../output/i18n-20261213/wave14/review-zbw/lesson-history-preview-en.png)及简繁对应方法均通过。只核预览及返回，未对外发送。
- [末球结果](../../../output/i18n-20261213/wave14/review-zbw/language-daily-lastBall-en-completed.png)提示到母球表面约 4.805 pt，到中央卡约 43.63 pt，三语一致。[接触点](../../../output/i18n-20261213/wave14/review-zbw/methods-replay-en.png)两处图签间距 8.6–8.7 pt，重播高 44 pt。[英文假想球](../../../output/i18n-20261213/wave14/review-zbw/ghost-result-en.png)保留单箭头，辅助名称为 Back，返回仍选准度。[日期格](../../../output/i18n-20261213/wave14/review-zbw/language-history-facts-en.png)高 54 pt，图标保留完整辅助名称，下面仍是原记录标题。
- [一分钟后的补记](../../../output/i18n-20261213/wave14/review-zbw/all/36460618-D978-44B3-846D-0C34A532BF10.png)仍显示心得详情。按 UUID 推入详情后继续复现，入口命中和记录标识不是充分修复。[受管模拟器短采样](../../../output/i18n-20261213/wave64/142D/watch-zbw.log)见主线程布局和 SwiftUI 呈现偏好更新，伴随日期页初始化。只据此定位卡顿阶段，未证明具体框架内部根因。

## 复测后的修改

[587ee3dc](../../../output/i18n-20261213/wave64/150D/overlay-zby.json)以 [7963b7ac](../../../output/i18n-20261213/wave64/148D/overlay-zbx.json) 两处测试调整为基础。训练心得参照训练首页，选择记录后用带独立导航栈的弹层打开详情。保留同一 ownerKey 和记录 ID，关闭时复查当天是否还有记录。新增删除当日唯一补记后回空列表的断言，仅在本测试新建的内存库执行。新旧补记结果分列。

- [内部构建与冻结差异](../../../output/i18n-20261213/wave64/150D/readback.json)和[发布配置读回](../../../output/local-test-runs/03d75db074c447589e0ef68ea3d1c737/evidence/language.json)均通过。两种本机构建 1,006 份 Swift 摘要逐项一致。相对远端有 FreePlayView 编译器分段与独立 ShotAudioTests 差异。主应用与扩展共用 4,162 个试点界面键，发布包中无试点文件，保留原 704 图。
- [离线验收 126 项通过](../../../output/i18n-20261213/wave64/150D/offline-final.log)。初次运行旧断言只认顺塞标签位于线段终点正上方，现按两标签的实际相对偏移核横纵坐标、可见文本和辅助名称，同时保留由原始落点复算反弹角的检查。未修改球路。
- [原生待测清单与状态](../../../output/i18n-20261213/wave64/150D/current/queue.tsv)。ZBY 包含补记和[模拟账号同库重启](../../../output/i18n-20261213/wave64/148C/review.md)，ZBZ 仅补[繁中浅色大字号详情](../../../output/i18n-20261213/wave64/148A/review.md)。旧包的[取样点全部为黑](../../../output/i18n-20261213/wave64/148A/check.log)。测试语言或外观参数不能替代真实画面。临时快照 ZBX 未提交。

## 执行条件

[对照页](../../../output/i18n-20261213/wave14/compare-zbw.html)只引用两批原始 PNG 与控件树，生成前核对 18 组摘要。[四宽度检查](../../../output/i18n-20261213/wave64/150D/test-compare.log)覆盖三语切换、图片解码、链接和横向溢出。

截至 16 时 42 分，ZBW 已正常归还受管设备、构建与源码临时副本。远端约 11.91 GiB，队列要求 12 GiB，提交还需打包空间。本机 8 台核心设备均开机且受保护，唯一临时名额留给用户验收现场。ZBY 和 ZBZ 已冻结，尚未提交。已归档 10 份重复包，合计 3,062,103,665 字节。原清单仅余 [ZO 复核](../../../output/i18n-20261213/wave64/150D/check-zo.log) 1,057,688,510 字节。整包移除后累计 4,119,792,175 字节，超出 3.83 GiB 约 7 MiB，未移除。若队列自行恢复空间，直接走受管复测，无需额外回收。

后续空间已恢复，ZBY、ZBZ 已提交，见[训练与历史复测](WAVE152.md)。
