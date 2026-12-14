# FAILURE LOG

## FL-355 — 三语首课恢复夹具并存两个内存容器（2026-12-14）

[三语第十轮](i18n-20261213/current/WAVE10.md)的 iOS 17 初测在恢复原分、改分两条路径都报 Core Data 模型不匹配，错误 134020。按 FL-033 使用一个隔离容器。先完成真实写入与编码，再仅删除隔离库中该次训练记录、关联动作、组及其待同步项，用全新上下文核对训练、动作、组和队列均为空，最后执行两次恢复。不改变生产同步或放宽断言。iOS 17 和 26 复验各 5/5。iOS 17 仍有两次独立的后台读取索引准备失败，保留原日志跟进。

## FL-354 — 计划辅助字号断词与测试依赖缺失（2026-12-14）

[三语第八轮](i18n-20261213/current/WAVE8.md)小屏可点击不代表文字完整。大标题压住封面，Fundamentals 断词，拆开图文并对照单词高度。历史模拟记录漏填来源 ID 导致仍在的模板误报已删除，补齐来源并核对可点性。单独托管免费精讲也需要订阅环境，补齐测试宿主依赖。初次失败与同设备复验分列。

精讲切换语言时，控件树中存在的提示已滚到页首以上。恢复阅读节前先判断是否还在文首，再验证说明位于标题下、窗口内且可点。iOS 17 还会在返回项和标题同时显示同一课名，复用原生返回项并核对两种系统下的实图。小屏滚动频繁查控件时再次出现系统日志回调崩溃，保留进程号和栈。模板菜单已翻译仍需逐项看卡面、次数和编辑读屏名称，已保存的原文单独核对。

## FL-353 — 首页与专项输入的可见区、取景和点按（2026-12-14）

[三语第七轮](i18n-20261213/current/WAVE7.md)发现小屏大字的英语课名断词，页首滚动与状态栏重叠。将标题放到整行，顶端间距放到滚动区外。旧测试从窗口底部拖动未露出首杆，平板按比例点偏进球列。改在专项滚动区定位，表格点列标题和行中心的交点。iOS 17 一次控件查询崩溃，保留诊断并减少重复取值。提交成功后，界面树有 2/15 仍可能只拍到部分数字。补充杆号、两个数字和固定栏的相对位置检查，按实测高度调整取景。

## FL-352 — 休息卡辅助字号可点但未完整显示（2026-12-14）

[三语第六轮 B、D](i18n-20261213/current/WAVE6.md)在 iOS 17 小屏发现英文结束按钮超出首屏 45 pt，点击用例仍通过。控制装饰圈宽度，保留标题换行、操作增高与滚动兜底。补测窗口包含整个按钮、每项至少 44 pt、标题实际增高和纵向排列。入场截图晚于导航转场，控件树与原图分开复核。三语复验 12/12。

## FL-351 — 自建日程旧字段无法解码及 iOS 17 升级测试异常（2026-12-14）

[三语第五轮](i18n-20261213/current/WAVE5.md)沿真实升级入口发现 V54 生成的 templateId、drillId、drillNameZh 不能由当前训练入口读取。增加只读别名并核对现行编码。iOS 17 训练数据回归还复现 FL-033 的未托管关系问题，测试统一先注册再关联，跨上下文保存后换新读者。注入保存失败后的异常读数单独补磁盘关闭、重开和重试断言。初测 11 个失败项逐一匹配复验通过，保留失败附件。

## FL-350 — 课后心得收键盘时主线程陷入视图更新循环（2026-12-14）

首课三语联测中，简中在点收键盘后无响应。iPhone 17 模拟器主线程连续 245 个样本均经过 BTNumberedNoteEditor.updateUIView、resignFirstResponder 和 SwiftUI 响应链更新，出现 AttributeGraph 的 print_cycle。保留[采样](../output/i18n-20261213/wave4/b-hang.sample)，仅结束该用例卡住的 App 进程。收键盘改到主队列下一轮，重新确认焦点和视图，避免旧请求关闭已重新聚焦的输入框。复验含输入、收起、完成、保存、重启和查阅原文，见[第四轮记录](i18n-20261213/current/WAVE4.md)。

## FL-349 — 定点观察先退再横移，普通自由瞄准无法点按（2026-12-13）

每日清台实录在首次点按和复位后再点时出现折线。v83.3 只检查全程保向、到位构图和固定净距，缺少从真实机位接入时双轴进度的验收，且把能横滑调杆当成不能单击。[v83.4](camera-v83/RESULTS.md) 增加同侧双轴进度和相机、球杆各自方向的检查。墙边额外抽样发现约 1.26 mm 越界，修正后同轨浮点误差又触发了额外插值。将墙边接入与已在轨道的数值容差分开，重复同一组 153,600 条路径和原有净距断言通过。

## FL-348 — 定点观察微调测试第二次未命中台呢（2026-12-13）

[走位页 v83.3](camera-v83/RESULTS.md)首轮横滑后的固定坐标位于远库附近，观察点仍为首点。仅等到观察状态就绪无法证明第二次点击已生效。核对横滑后画面，换用台呢内坐标，保留落点必须变化、朝向与净距必须保持的独立断言，复测通过。

## FL-347 — 精讲图保留了中文读数（2026-12-13）

[三语样例](i18n-20261213/native/RESULTS.md)首轮 SE 的读数断言已通过，滚动后截图仍看到图内中文。scaledToFit 把含读数条的整张图缩进了较矮的视口。构建时检查两种源图尺寸，显示时按宽度推导原高，顶部对齐后仅显示桌面。保留读数断言，另查滚动到图底的画面。

## FL-346 — 原生三语样例底栏操作重叠（2026-12-13）

[定杆课独立样例](i18n-20261213/native/PAGE.md)的 iPad 首测点击加号，结果直接进入热身第 2 组，成功数仍为 0。录屏显示主按钮覆盖了计分区。将 safeAreaInset 内的多项内容置于同一个 VStack，并断言两个按钮不相交、点击后组号与分数正确。另将空白配图改为按明确扩展名加载。仅样例，原始证据保留在 1f309af7。

## FL-345 — 球影纹理有读取，候选却未缩小（2026-12-13）

[双轴球影](render-sustained-20261212/axis/README.md)首轮用高度严格相等识别落台球。归档五球与字面量相差两个 Float32 刻度，触发全部保留。清零纹理仍能改变成图，单独靠它不足以证明索引在剔除。撤回受影响数据，资格和建表按同一微小高度容差判断，使用实际值投影，增加逐球覆盖断言。修正后五球 24 帧与研究基线一致，无稳定收益。补测的两次基线失配未计入，最终回原宿主复现归档。

## FL-344 — 第三人称视角应覆盖反弹全程（2026-12-13）

[V028 W6](video-v028/W6.md)初始机位复投影时，未进的黑八反弹后球心纵坐标达到 1239 px，超出 1080 px 画幅。保留首碰机位，后续两杆同节奏后拉。中间校准构建遇到 Swift 类型推断超时，拆开焦点插值并显式转换标注坐标后构建与整段复验通过。原始轨迹未改。

## FL-343 — V028 原生录像与编码校验（2026-12-13）

[W5](video-v028/W5.md)首轮数组转换失败 136 次，垂直相机滚转造成约 5.46 px 的投影偏差。改为逐项还原 Float 并显式指定正交基，原生复测通过，最大偏差 0.00123 px。第二轮外层对拍因编码缺少色彩标记失败。按源图核对并补写色彩信息后，1,620 帧解码数据与时间戳逐帧不变，四段独立复验通过。保留两轮失败记录，未放宽门槛。

## FL-342 — V028 同一时刻的多帧记录（2026-12-12）

[W3](video-v028/W3.md)首轮全量扫描触发 9 次冲量前母球位置与展示位置不等的断言。保留失败包，在隔离测试中分别导出首碰记录、画面查询结果和同刻速度帧，按原精度逐对核验。位置不符、缺少离开方向或间隙待核的样本不用于选片。生产引擎未改。

## FL-341 — V028 自动解仍需核实终局（2026-12-12）

W2 首轮边界试验假设自动解可作直进起点，在 90 cm 中心打点的两侧各失败一次。黑八进 1 号袋后母球进 3 号袋。改为验证起点后才夹逼，找不到保留未知。另隔离一杆左塞首碰量测异常。详[首轮与复测](video-v028/W2.md)。

## FL-340 — V028 首碰量测口径（2026-12-12）

原生 W1 首轮 2 项中几何通过，物理对照在同一条距离断言失败 15 次。量测时错误地要求物理记录在 2R±10 µm。引擎处理接触和穿透时分别可能留 10、30 µm。修订后分开验证理论相切和实际首碰，保留[复测记录](video-v028/W1.md)与失败结果。未改生产求解器。

## FL-339 — 隔离性能工具须验证依赖与采集字段完整性（2026-12-09）

2026-12-11 第七批seq945：实际9项8过1失败。跨ribbon scratch候选完整几何对照通过，但渲染135个RGBA字节差使零差断言失败；同轮实际每日消费者30对局部中位增加12%，原因未确证。候选两生产／一测试增量精确恢复既有基线，原严格失败／候选／图片保留；其余球杆避障、位置采样6方法通过直接复用，不扩诊断／不重放旧绿灯。详[第七批结果](performance-audit-20261209/implementation/DAILY-3D-WAVE7-20261211.md)。

2026-12-11 定向排课seq936：主控误用只含UITests的冻结工程运行两个CuePhysTests方法。build-for-testing exit0，但PBX无单元target且scheme无对应TestableReference，test-without-building exit70、实际0执行。新增测试只过parse，不能说已编译；原xcresult/日志保留，本轮不重跑。读取器因早期失败无test-details.json另报FileNotFoundError，真实summary/空附件已独立读出。已应用55-test-engineer v1.48与UI规格Changelog；生产未改，详性能实施D4-CONTROLLED-INTERLEAVING-20261211。

同项r2闭合：seq931真实3/0/0，主控和独审核28附件、同一A行输入及原完整后置通过，126原件不变；只修测试选行身份，生产无变化。r1仍保留2/1/0及四断言失败，修订不回填旧运行。此闭合只针对夹具及三个指定生命周期护栏，不代表G4或整批完成。

2026-12-10 缓存生命周期r1：seq930实际构建通过、3方法2过1失败、4断言失败。排课夹具在save后用关系数组下标0选择待编辑行，两分支实际剩余行分别为saved-A/1/order0和saved-B/3/order1；被改行的dirty字段均保留，输入本身已不相同。r1拒收及28阶段附件保留，另版仅按明确fixture身份选回同一行并先核原字段，全部payload/fullStates/失败/释放断言保持；生产不改。已应用55-test-engineer v1.47和UI规格Changelog，实际新轮待验，见性能实施CACHE-LIFETIME-R1。

2026-12-10 Daily同输入续验：旧index准备把不同名附件的数字当递增序号，原r2真实metadata已反证全部可为0；在本轮index运行前发现，另版只改为实际timestamp严格递增及保留UUID/name/三阶段累计前缀，旧reader没有被说成本轮实际拒收。seq924实际2/0/0；root导出首尝试另误用manifest原字节相等，因本地pretty JSON与队列canonical JSON不同而停止。完整树、4916文件、canonical字节和snapshot均精确吻合后另版纠正，原拒收/脚本/两原始SHA保留；真实六附件全0，新reader经root与独审完整索引通过。生产不改，候选与跨侧未验。已回写55-test-engineer v1.46及UI规格Changelog。

2026-12-10 实际分配r3续验：seq922构建/安装成功，原版完成工作与49槽自然释放，xctrace实际以Target app exited正常结束，非旧合同要求的Time limit reached；候选未执行。finally另抛PermissionError，首错/分组摘要/blocked未保存，具体抛错行无栈不能定死。84项原件及单独救回的178文件trace已核，同版TOC确认exit(0)、6.872067秒；旧r3继续失败。另版最小auto-exit合同及局部错误隔离在准备，不扩工作量或生产；已回写55-test-engineer v1.45与UI规格Changelog。收尾元数据与原始执行证据分别校验。

2026-12-10 诊断接线与时间界补充：seq919实际Release构建、两个UITest通过，但冻结PBX未同步project.yml的诊断宏和新增helper；35/35回执无字段，9条swiftc均未启用诊断分支，consumer拒收。原件已核与收尾，候选未提交。另R1b whole-trace准备经独审发现recorder存活仍会接受停采后的目标退出，合成反例保留，未组装/运行。后续须分别证明真实生成/编译接线与有效采集停止顺序，不删除断言或收窄合同放行。已回写55-test-engineer v1.44及UI规格Changelog；实际修订和验证见performance-audit-20261209/implementation/CURRENT.md。

2026-12-10 正式首对续验：A1/B1均原生5/0/0且单侧完整通过，跨侧Daily首拖实际方向却不同；同XCTest名义拖动未记录真实translation/time/分段，不能视为同物理输入。力度Double差但求解Float相同，轨迹duration不是计时收益。Arrangement另有模板启动5处writeEpoch偏移2、generation相同，原caller缺失，原因未决。保留两处严格拒收、停止后续四作业，任务副本仅补被动输入/事务观察；不删字段、不加容差。已应用至55-test-engineer v1.43 §FL-339实际输入与事务和UI规格Changelog。

2026-12-10 正式A1导出续验：原生5/0/0且完整原件存在，新extractor却把带点号操作名的最后一段当文件扩展名，拒收10个Daily标签中的9个；其余小写disc仍会被下一条后缀断言拒收。旧r9映射已有正确恢复逻辑，新工具只用Arrangement真实metadata自测，未覆盖全五方法入口。另版按实际UUID.txt文件类型恢复原标签，并与原activity名称互证；未知业务标签仍交严格reader拒收，原失败保留，不重跑App补造结果。已回写55-test-engineer及UI规格Changelog。

2026-12-10 检查退出门控续验：App-host独审清单full st_mode误按S_IMODE比较，首次检查exit1，但编排只打印工具输出后继续启动run。源/构建此前独立通过，事后4项按正确schema复核相同，仍不掩盖未执行门控。依赖检查与后续动作必须显式判断exit_code，任一失败或未知先停止，字段按实际schema区分完整mode与权限位；修正证据单独保留。已回写55-test-engineer及UI规格Changelog。

2026-12-10 内容摘要续验：单位修正后实际同一回执继续因内容hash拒收。旧参考只做JSONEncoder.sortedKeys，而真实Seed还经JSONSerialization解码及sortedKeys重编码；冻结资源/DTO完整重生与独立规范化都得到同一实际摘要。只允许另版替换有来源的参考字节和绑定值，保留原失败、数字文本与二次NSNumber桥接差异，不直接抄实际hash或增加允许值。已回写55-test-engineer及UI规格Changelog；完整新版实际重放另行验收。

2026-12-10 模型默认值续验：r10排课原生单项通过、15回执/20状态完整，但旧业务reader在source.set.unitLabel误期望“颗”而拒收。两侧冻结DrillSet属性/init默认均为“球”，Seeds不传该参数，实际从bootstrap起7个source状态也均为“球”；错误来自reader与合成fixture共享了错误字面值。保留原拒收，仅另版纠正精确oracle并补错值/空值/缺字段反例，App/原件不改，重新分析尚待独立验收。真实dirty状态全false，不能把离线999拒例冒称原生验证。已回写55-test-engineer及UI规格Changelog。

2026-12-10 键盘前置续验：r9原生5项4过1失败，Daily完整计时/合法tool写入已严格重放通过；排课成功返回动作库后，新增训练入口等待超时。原录屏37/40/55秒实见QuickPath首次键盘引导与Continue覆盖底部，无实际AX树，不能认定Button类型或同名元素错误。后续仅任务UI处理已观察提示、通过原生Return尝试收输入，并严验键盘/提示消失及搜索值保持；原入口可点/窗口/数据断言保留，未实跑不预支成功。已回写55-test-engineer FL-339及UI规格Changelog。

2026-12-10 原生业务oracle补充：r7真实5项4过1失败，排课测试从隐藏Tab的动作详情直接切训练，遗漏原生返回；Daily reader把full.rawValue误写为2（真源为0），又把每日离页合法tool活跃度与同步pending误判为应全空。原失败保留，新任务版本纠正导航和完整字段语义。时长缺少原始clock输入时不得拿另一控制器时钟或pending.createdAt替代；仅在独立任务副本补原record输入/成功持久化输出观察，正式生产行为不改。已回写55-test-engineer FL-339；新版本待实际验证。

2026-12-10 准入补充：新业务executor只改device_run，enqueue仍要求旧Capability范围，真实上传后被拒绝，0job/0构建/0录制。已修任务engine精确五组准入，并由主控及独立审查各跑真实CLI 7项正反例；原失败与本地夹具错误保留。只测运行分支/Make参数不足，上传前须验完整准入边界；已回写55-test-engineer FL-339。

2026-12-10 收尾审查补充：allocation coordinator r1 在 trace 封存前只确认 recorder 父进程退出；finally 强制停止残留进程后仍可能保留 success，且最终 lsof 的 exit 1／空 stdout 可能掩盖 stderr 扫描错误。正式录制前独立审查拦截。r2 增加封存前 owned process groups 有界退出确认、强制收尾降为失败、stderr 未知占用拒收；不杀未知共享进程。26项离线合同通过，同4项断言在旧源均检出缺陷。真实录制另验，旧准备包保留。已回写55-test-engineer FL-339收尾补充及UI规格Changelog。

P36受控视觉补充：Pad原版seq899实际Float位值断言失败。同一原始JSON的61组值由准确binary64解析全部匹配；Foundation JSONSerialization生成NSDecimalNumber后桥接Double在macOS独立复现6处低2ULP。先验证实际序列化/反序列化通路，保留原精确位断言，禁止添加数值容差吞掉工具误差。已取消尚queued的3个同工具作业（0执行）；新解析修订与实际运行另记。

续验补充：native r5完整编译的原打包检查拒绝任务project.yml的JSON表达（真实排除项仍在）；改为完整对象树等价YAML并确认实际生成工程逐字相同，不删除检查。Allocations launch r1普通build误带testing-only coverage参数，0运行0trace；r2只按真实action选择CLI，微App完整Release build通过。原失败均归档，新轮身份与运行另记，未冒称生产回归。

Release r3补充：5项中4过、R1b自然释放断言失败；实际R1b附件数0，不能从已到释放断言推定90对原始样本可用。r5在最终释放断言前显式写checkpoint/生命周期附件，保留原释放门槛，不靠detach制造通过。D1原r3共用对象图且先跑模板后跑心得，首次心得AB/BA方向相反；r5将原/候选及不同profile分离对象图，对称预热，未将关系fault推断写成已证根因。旧480对部分数据与整体未验收状态保留。规则已同步55-test-engineer FL-339补充；新轮尚待运行。

性能首轮 G4 r2 最小宿主覆盖整份 App.swift，误删同文件的 DailyTableOrientation / DailyLayoutProbe，Release 编译失败、0执行。修订任务宿主只替换启动，逐字保留原支持类型与 Release 守卫，prepare/verify 增加源片段身份校验；实际 r3 仍待构建，不提前写通过。

Phone P36 r5 的 snapshot.value 在本 Runtime 把 scene/controls 字符串截为512字符，9阶段全部未通过完整 JSON 门槛；截图和其它字段存在不能代替有效诊断。两侧原件已保留，任务测试改用既有完整 XCUIElement.value 路径并记录长度/读取时间，保留早期采样与原断言，新增后期窗口，重新冻结同协议 A/B。候选第二轮特写位置差异仍未决，不能因采集失败自动归为产品回归，也不能因此放行视觉等价。

- 规则回写：`.cursor/rules/55-test-engineer.mdc` §FL-339。所有计量工具变更另立轮次，语法通过、零测试、部分字段与真实性能通过分开。
- 当前证据：`tasks/performance-audit-20261209/implementation/G4-R2-BUILD-FAILURE.md`、`UI-P36-R6-INTEGRATION.json`、`CURRENT.md`；收口后继续追加实际结果。

## FL-332 — 皮头球冠不能只接原圆顶顶点（2026-12-05）

- 用户截图显示皮头前方悬空薄片。iPhone SE / iOS 26.3.1 同场景开关 `contactCrown` 复现并定位：原 USDZ 已有圆顶，新增球冠只接其极点，环周断开且半径更大。9月接触／避让通过不证明皮头轮廓连续。
- 修复按 `PiTou` 实测外缘生成连续球冠／侧面，保留接触曲率及轴端；不移动全杆、不用灯光掩盖。新增接缝、11样式×2运杆位置、原生侧／斜面证据。
- r1失败：旧网格reader把多边形计数头、独立法线／UV索引当成位置索引，误将杆身纳入皮头。最初判为padding不准确；Apple SDK头文件与实际资产确认 polygon + 3个交错索引通道，现按位置源所属通道读取，UV也按独立通道配对。独立Blender与SceneKit提取均1794个皮头顶点。保留r1失败与过长皮头图片，不以同源错误测量自证。
- 最终final-r2：50项49通过／1项既有全杆资产一致性失败，0跳过；原代码独立复跑同样失败。连续接缝、42项接触／避让及三样式六张近景通过；侧面保留原UV面边界，已消除中间轮次黑色皮头竖条。真机未安装／未验；完整证据与收尾见任务记录。
- 规则改进：新增表面必须测周界连接和覆盖，不能只测极点相切；材质局部提取必须识别polygon头和索引通道，用独立夹具拒绝混读，边界须以材质真实尺寸交叉核对。
- 已应用至：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` § FL-332；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。
- 任务：`tasks/cue-tip-20261205/RESULTS.md`。


## FL-331 — 组间休息逐秒通知造成刷屏与节奏错位（2026-12-05）

- 真机反馈：灵动岛／锁屏声震与秒数不同步，每秒产生消息；用户锁屏图确认1…4秒等倒数通知与结束通知堆叠，实时活动显示0:00。图片只证明通知堆叠和当帧卡片状态，声震不同步依据本人反馈。
- 根因：将10…0逐秒本地通知误当成后台同步声震机制，测试只验证通知出现，缺少“不刷屏”的体验合同。92项自动化通过不代表原声震目标完成。
- 最新用户决策：先选择10秒和结束各提醒一次，随后明确改为“还是结束时提醒一次吧”；后一句为现行合同。前台10…1配对提示保持；后台／锁屏仅0秒一条结束通知，灵动岛只显示计时。不采用仅隐藏标题的逐秒通知，也不要求用户关闭所有横幅。
- 修订：通知调度只保留完成事件；模型断言唯一请求／无倒数请求；新UI用例整个后台区间拒绝倒数通知并要求真实结束提醒。旧版倒数通知清理仍保留。r4实际生产调度6组通过、签名Release已安装并启动，数据保持；原生UI本轮未跑，真实后台声震待本人复验，不提前记通过。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` § FL-331，后台提示验收必须包含消息数量、系统交付与真机声震边界；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。
- 任务：[组间休息记录](rest-feedback-20261205/RESULTS.md)。


## FL-268 复发 · 组间休息UI夹具漂移（2026-12-05）

r1真实执行90项，87通过／3失败。结束流程旧首页夹具没有开始按钮（AX为今日训练待安排）；最小化回程给了虚构官方计划ID，被生产内容准入拒绝（AX为训练内容暂不可用）。新增后台测试误传不支持的30秒诊断值，实际保持默认60秒；前一进程旧通知仍存在，10秒提示不可据标题归属到新休息。

修订：结束测试从既有真实训练宿主进入，仍保留ActivityKit出现／结束后消失断言；DEBUG最小化夹具直接使用真实drills并令planId=nil；使用支持的59秒参数并断言真实初值。业务补新休息清理旧会话通知，保留非休息通知及取消竞态保护。r2已取消、零执行；r3独立冻结复验。原失败与原AX保留于`output/rest-feedback-20261205/r1/`，不得用后继结果覆盖。

- 规则回写：`.cursor/rules/55-test-engineer.mdc` FL-268，启动参数支持值／真实计时初值、内容ID有效性和跨进程通知归属。
- 最终验证：r3实际92/92通过（88模型＋4UI），原3项失败均在修订后通过；Safari通知与灵动岛同帧0:10已看图，真机声震未验。[任务记录](rest-feedback-20261205/RESULTS.md)。

## FL-305 · 同一后台事务内耗尽读取重试（2026-11-30）

W4扩展回归107项中，磁盘首次统计1项返回nil（106通过）。隔离原reader重复40次观察到10次`TrainingReadStoreSession.Failure.staleContext`；方法结束后测试收尾被simctl diagnose拖住，随后曾误并行构建，源冻结门禁拒绝该诊断轮，故只用其原始错误定位、不计正式验收。原107项结果独立保留。

reader原四次冲突仅Task.yield，在同一尚未结束的SQLite事务内可全部耗尽；回放维护不改变业务generation，页面未必获得新的刷新触发。候选四次上限保持，之间异步退让5/10/20ms；冻结复验`w4-read-contention-backoff02`1/1、内部40次原流程全过、零跳过/运行时警告。原生源/数据未重写。进一步在Service统一把持续staleContext转为预期失效，100ms后仅唤醒可见读取，绑定lease且停用时取消，不冒充存储损坏，不更改业务修订；该层与确定性占用测试正在验证。

- 测试流程修正：必须等待整个测试进程和诊断子进程退出，再改同一源码/产物；保留源冻结拒绝与零执行结果。不得以方法已结束替代工具收尾。
- 修订复验：当前/iOS17各112/112，包含强制占用后自动恢复和内部40次原流程；当前2条旧bulk restore QoS警告、iOS17零运行时警告。已回写数据角色FL-305规则及ADR第15条；性能仍按W4/W5单独验收。

## FL-304 · 后台删除必须处理已发布但仍dirty的观察关系（2026-11-30）

W4正式完成/成绩编辑后台化后，`w4-foreground-live01`两条长测均在第一次返回训练Tab时失败。测试实际进程以signal5退出；诊断stdout明确`SwiftData/BackingData.swift:1045`，已删除DrillEntry仍被访问。不是点击选择器或测试超时。dirty发布图为当前待验证原因，尚无完整符号化崩溃栈。独立保存数据用例已过，但缺少“后台编辑发布→后台删除→共享context后续保存/页面读取”链式覆盖，不能仅凭事务数据正确宣布UI安全。

候选修复：删除前在观察执行器捕获目标已加载关系图，后台源/摘要/队列删除成功后，在同一异步准入内将该图标为删除，不访问失效字段，不save/rollback无关dirty草稿；失败不触碰观察图。追加SQLite链式回归；原删除实现的单项链式用例1/1通过，未复现原生崩溃，不能称该单测已证明根因。双Runtime定向各48/48；原生live02两轮十分钟2/2、零跳过/运行时警告，两轮旧183,776行精确一致，原崩溃未复现。原2次失败、录屏与诊断保留；无完整崩溃栈，仍不把dirty图机制说成已符号化证明。后加不存在/跨container防护独立复验。

- 规则改进：跨context提交必须验下一个用户动作，特别是已发布dirty字段随后被后台删除；包含在用观察对象、主context继续保存、回到页面及失败重试，不只查fresh-context行数。
- 已应用至：`TrainingUtilitiesTests`链式用例；W4删除发布；数据/测试角色规则。

## FL-303 · 失败撤销后的摘要仍可能位于挂起集合（2026-11-30）

W4新增认知导入pending回归130项中2项失败（同用例内存/磁盘）：失败撤销恢复了摘要字段，但SwiftData仍将该摘要列为changed，持久化ID查询会排除它。延迟重建分支只查持久化结果，重试退回同步重算。现同时以overlay摘要判断分支；保留原失败与数据断言，修复后w4-prepared-current02/floor02各136/136通过，QoS警告独立保留，不据此关闭性能验收。

- 已应用至：`.cursor/rules/30-data-engineer.mdc` § FL-303；`TrainingReadCommit`与原失败重试测试。

## FL-302 准备阶段复发（2026-11-30）

W4恢复准备新增线程断言捕获主线程续行；当前轮82通过/5 SIGTRAP/1取消已保留。显式后台任务进入同步actor准备方法，取消继续传播；DTO只加Sendable声明，线程断言保留。原失败及双Runtime复验各136/136通过，当前系统QoS警告另行处理；不把async/ModelActor声明当线程证据。

- 已应用至：`.cursor/rules/30-data-engineer.mdc` §FL-302准备阶段补充；W4工作卡与IPS。

## FL-302 · 主actor许可检查后必须显式返回后台事务执行器（2026-11-29）

W2扩大回归90项中18项被非主线程断言拦截：可抛错的MainActor许可回调后，普通同步closure未可靠返回ModelActor执行器。新增`performOnActor`接受`isolated A`同步事务体，异步授权后明确进入所属actor。TaskLocal同时绑定actor身份，避免通知产生的MainActor子任务继承后台票位而越权入场。保留非主线程断言和IPS；最新当前92/92、iOS17 66/66与练习21/21通过，0跳过/0运行时警告。

- 已应用至：TrainingWriteAdmission、SyncRestoreWorker及W2双Runtime合同；不以actor声明替代实测执行线程。

## FL-301 · iOS17后台批量提交须复验上下文隔离（2026-11-29）

W2当前Runtime57项通过，但iOS17连续磁盘恢复3项发生CoreData注册/释放双重释放崩溃。保留IPS与47/50原结果。批量解析改用writer.fetchIdentifiers取得持久化ID，过滤pending/deleted后在同context解析；移除事务执行器内创建的辅助reader。iOS17原崩溃及草稿/关系/原子提交33项复验通过，0跳过/0警告；不将一次复验外推整机稳定性。辅助reader在MainActor用例通过不能证明后台ModelActor路径可用。

- 已应用至：TrainingReadCommit.resolve；W2磁盘分页/提交/读取回归；数据规则FL-298/301。

## FL-300 · 连续内部状态转换须共享一次异步准入（2026-11-29）

v78 W1真实三球恢复回归发现installQuestion先把草稿保存排队，随后自动进入下一阶段的动作被单在途队列拒绝，停在首杆结果。改为整个安装/摆位保存/自动阶段推进在同一许可内完成，不扩大队列、不丢弃首答。原失败w1-final-practice02保留；等待复验。准确度另一个失败为测试假定2D默认，实际共享偏好可为3D，现测试当前模式到相反模式的持久化。

- 已应用至：ThreeBallPracticeViewModel安装边界；ThreeBallPracticeTests真实恢复/重打/回放；数据规则FL-300。

## FL-299 · 隔离事务仍须在提交后发布观察状态（2026-11-29）

v78 W1把正式训练写入迁到独立context以保护其他挂起编辑，扩大回归155项中四项发现课程完成/主线游标的已注册UI模型仍显示旧值；数据库提交并不能替代跨context观察状态发布。修订为收集涉及的观察模型，只有成功提交后复制本事务实际改变的字段，失败不发布也不回滚共享context。原失败保留在w1-foreground-contract01，复验进行中，不能以150个其他通过项掩盖。

同轮空间练习混合测试在SyncQueueManager.enqueue读取context.container处崩溃；先前测试的container已释放而共享服务仍留context。服务明确持有container，排队工作也捕获所属container，不能假定ModelContext代为保活。原IPS已归档，需混合顺序复验。

W2扩大回归w2-paged01发现同一遗漏也在游客归属迁移：数据库owner已正确但注册对象仍旧。OwnerTransferService新增成功后发布所属字段，正在编辑的练习payload冲突拒绝迁移；原失败45/47保留。

- 已应用至：OwnerTransferService与账号协调器；ActiveTrainingViewModel提交后发布；SyncQueueManager/SyncRestoreService/AccountDataCoordinator容器生命周期；数据规则FL-299。


## FL-298 · 投影查询不能刷新共享 context 的挂起修改（2026-11-29）

v78 W1 首轮批量摘要查询将1280条导入从3.138s降至0.851s，但同context的propertiesToFetch查询把未保存时长999刷新成持久化旧值0，源与摘要两处断言失败。includePendingChanges=false并在返回后过滤dirty PID不足以保护草稿。改为同执行器独立reader查持久化身份，排除pending/deleted PID后才在writer解析未修改对象，挂起源直接使用overlay。修后定向37/37通过，原失败保留；iOS17/并发与整批验收另计。[证据](startup-performance-v78/W1.md)

- 已应用至：TrainingReadCommit 批量解析；TrainingReadCommitTests 跨窗口/认知换父用例及隔离磁盘基线；`.cursor/rules/30-data-engineer.mdc` FL-298。提速必须同时逐字段核对源与摘要，不能只测汇总或数量。

## FL-270 补充 — 掩码颜色与附件命名假设导致离线ROI无效（2026-11-26）

S1b/S2辅助工具首轮误用序列名及XCTest附件扩展名格式，修为消费实际manifest。ROI首轮固定RGB识别为空却输出success，二轮取标签众数仅覆盖床面子集；这四份结果已明确作废，不用于画质结论。最终按同surface编码、宽分离标签分类、原图零标签碰撞、一像素内缩及区域非空守卫核244对：236有区域，8个.3999域外场景按设计原路。渲染后标签不保持单个RGB的具体管线原因未独立证明，不把当时fog猜测当根因。原错误结果保留，见[S2](render-static-cloth-20261126/S2.md)。
- 已应用至：`review_response.swift`；`.cursor/rules/55-test-engineer.mdc` FL-270补充。脚本exit0不能代替区域覆盖、实际图片数量和颜色标签有效性。

## FL-270 补充 — 同步离屏材质纹理切换未提交（2026-11-26）

台呢静态几何研究`d6791b8b6ca649378ad870178a531935`在实际控制纹理消费断言失败，未得到有效候选性能。同步SCNRenderer流程更换SCNMaterialProperty后漏`SCNTransaction.flush()`；补齐控制和恢复两处事务提交，原生新宿主`6f4c667a3a1241ef9c9fbb16ade1667c`构建及2测试通过，两档候选各1测试通过且控制图明显变图、恢复严格零差。原失败保留，未放宽断言。候选随后因GPU变慢淘汰，与夹具修复成功分开。详见[记录](render-static-cloth-20261126/S1.md)。
- 已应用至：`ClothSupportPerformanceResearchTests`；`.cursor/rules/55-test-engineer.mdc` FL-270补充。无RunLoop的离屏材质修改须显式提交，并以实际消费／恢复图验证，不能仅检查绑定对象。

## FL-284 — 进场黑罩与临时俯视黑底破坏既有背景合同（2026-11-25）

11-23 提交 `a2d6037ac4ce` 为进场和半透明辅助加入整层黑底，导致五处手机 2D 宿主的地毯被遮住，临时俯视桌角外出现黑色矩形。用户反馈后授权撤销这些背景改动，保留首帧握手及相机逻辑。修复与原生前后证据见[任务卡](table-page-adaptation/TABLE-BACKGROUND-REGRESSION-20261125.md)。防复发：按 TP30 检查进场全过程，按 TP16 检查透明桌角与底层房间；局部辅助合成问题不得以整层不透明遮罩代替修复。

- 已应用至：`.cursor/rules/20-swiftui-developer.mdc` § FL-284；球桌统一规范 TP16、来源表与实施日志。

> 记录所有返工/回退/QA 失败条目。格式：FL-NNN（三位数字递增）。
> 每条写入后须按 `00-orchestrator.mdc §⚡实施知识回写` 同步至对应规则文件。

---

## FL-273 补充 — 库边接入暴露同场景重建漏装（2026-11-17）

70c42afd91754969baef2a7fdd2de9a9原生构建通过，生产库边与候选五机位逐像素对照通过，亮度重建通过；新增材质生命周期测试在两次setup后各4项失败（阴影/轻提/UV/绑定消失），整轮3项中1项失败，不宣称全通过。`setupScene`重建contact材质，但S267AreaPanel节点仍在，`MobileReferenceLighting.apply`提前返回；既有defer仅补显示亮度，未重装cloth照明。修正为已有灯光但台呢尚无参考照明输出时仅刷新台呢程序，已完成材质仍不重复追加。原断言保留并增加重复apply幂等核对，R2独立作业31d6c5c5924d4cf7a8e88c934a49cf8e复验。原始日志/xcresult、失败源码与原图分别保留；尚未安装失败构建到手机。
- 已应用至：`MobileReferenceLighting.apply`、`ClothAppearanceTests`；`.cursor/rules/55-test-engineer.mdc` FL-273补充。

修后R2作业31d6c5c5924d4cf7a8e88c934a49cf8e构建/3项测试通过（15.664秒，0失败），含同scene两次setup与重复apply；原首轮失败不改写。验证同包已覆盖安装iPhone16Pro，用户观感待续。

## FL-270 补充 — 库侧像素遮罩检查（2026-11-17）

R3 aa7074714ff040919f3131252250a462原生构建成功，但第一视角的非库侧像素零差断言失败，只有原版/旧反弹光两张附件；不能作为新柔化候选通过证据。新增遮罩在fragment阶段重新计算世界坐标，候选在surface阶段使用contactWorld，尚未证明两者覆盖一致。R4改为同surface阶段/同p条件标记遮罩，导出遮罩及原fragment诊断，所有视角记录完成后再执行原零差断言，不放宽阈值。原R3源/结果/日志保留；结果待复验。
- 已应用至：`.cursor/rules/55-test-engineer.mdc`补充分区采集规则；`scripts/research/rail_shape_20261117/preview.swift`。

R4补充：同surface遮罩仍发现每视角2像素1级差，故此前fragment坐标怀疑未证。完整PNG复算确认新补光相对旧反弹光非库侧零差；这些微小差异已存在于旧反弹光相对原版。保留R3/R4严格失败，未通过改阈值刷绿；完整采集与用户观感候选单独记录。

## FL-270 补充 — 库边候选出图的字符串预检（2026-11-17）

首轮70bd67a28c7b49909207aa9c0642acf7的Metal helper嵌入Swift多行字符串时未统一缩进，导致测试模块编译失败，0项执行。已保留冻结源和失败日志，修正测试字符串并在候选入口新增swiftc parse预检，后续新轮出图，不改变生产渲染或放宽画质断言。
- 已应用至：`.cursor/rules/55-test-engineer.mdc`的FL-270补充；`scripts/research/rail_bounce_20261117/run.py`。详见[候选记录](table-page-adaptation/RAIL-BOUNCE-PREVIEW-20261117.md)。


## FL-261 补充 — 点击击球不等于真实出杆（2026-11-16）

跨页生命周期诊断先前将9次按钮点击概括为击球后退出；复核发现其中三球3次未选下一球袋，只触发选袋提示。原30次进入/退出弱引用观测仍有效，但击球场景覆盖被高估。已纠正原记录和用户说明；四状态r1已运行，保留原结果，r2补真实选袋、playsStroke与结果phase校验。后续按真实执行事件/结果划分，不把按钮exists/tap当业务发生。补充：r3构建期发现三球成功会自动进入第二杆，通用result断言错误；精确中止本任务构建，r4改核aiming+stage1+firstScore，原中止证据保留。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` § FL-261补充；`tasks/table-idle-20261116/RESULTS.md`。

## FL-270 — 扩展画质夹具的相机姿态必须实测（2026-11-15）

- **任务**：H15 木台边/桌腿联合背面剔除补验。
- **现象**：首次编译因局部函数未标注MainActor失败；下一轮`simdLook(at:)`继承姿态，使低位画面滚转约35°，且2D返回控制组漂移；显式up修订仍被地平线断言拦下。
- **处理**：保留三轮失败的源码、日志、附件，不能当作通过。局部函数显式隔离；相机改用生产`TwoViewCamera.Pose.looking`生成完整transform，先以独立SceneKit数值草稿核八个眼位的地平线/朝向，再运行原生矩阵。AA/恢复零差及图像差门槛保留；恢复原宿主四帧状态预热，不用重复挑选较好的结果。
- **防复发**：增加机位前先独立验证完整姿态，检查实际模型/呈现矩阵与保存的原图；不要把A/B双方共享的错误夹具当生产画质证据。相关记录：[H15预检](render-highlight-20261114/H15-PREFLIGHT.md)。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` § FL-270；上述预检修订只涉及测试，生产相机未改。

补充：新建renderer和缓存复用renderer不应凭空设零像素差合同。先读取现行跨renderer回归的标准，再用新旧生产路径的同生命周期对照判断是否为本次回归；原始失败不可改绿，新增配对证据单列。完整采集与画质审查也须分列，严格像素等价未达到时保留该事实，不能把采集XCTest通过当视觉通过。

### FL-270复发 — H17原生宿主移植预检（2026-11-15）

H17-R3a的局部辅助函数再次漏显式MainActor，且保留了独立脚本的unwrap函数名，测试目标编译失败，未执行GPU测试。已修复并保留[构建记录](render-highlight-20261114/H17-R3a-build.md)。代码审查同时发现setupScene默认正交顶视；已显式切透视并增加投影断言，不能仅凭姿态矩阵断言确认透视机位。对应55规则补入投影与移植预检，生产代码未改。

## FL-269 — 集成验证的构建产物隔离与历史控件合同（2026-11-13）

- **任务**：活动期性能 B4/B5。
- **现象**：首轮 UI 中原 App 路径消失，后续 launch 失败，结果包不完整；此前同一 DerivedData 正在并行构建另一配置，未查明确切删除者。冻结已安装相同 SHA 的 App 后，第二轮暴露旧用例仍要求颗星解球的特写设置、以及旧瞄准点方向尺 ID。
- **处理**：保存失败日志/原图；只终止核实身份的测试与孤立 diagnose 进程；App/runner/xctestrun 冻结到独立目录，后续构建与测试串行。源码证实颗星解球刻意无直接碰球特写、当前瞄准尺为 aimPointTraining.aimWheel；测试改为当前明确合同，不改 App 去迎合旧断言。瞄准点首次修标识后仍停在训练设置，原失败 AX 显示 aimPointTraining.start；补真实开始训练和明确模式选择，只重跑该 selector。随后批量页旧 `.tap()` 点中被打点盘遮挡的全桌关闭背景中心；根据原图/AX 改点其空白处，原关闭断言保留。B5 基线构建另用独立 worktree/DerivedData，补同一来源的本机未跟踪资源并记录清单；无效 build-only coverage 参数的失败日志保留。
- **防复发**：测试期间不重配置同一构建目录；历史通用测试应先核明确禁用的页面能力及 AX ID，不能把“无此功能”误作接入遗漏。构建 worktree 前核本机忽略资源依赖。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` § FL-269。

## FL-268 — 旧测试路由与当前页面所有者不一致（2026-11-13）

- **任务**：活动期性能方案 B2。
- **现象**：新 viewport 夹具直接写只读派生属性导致编译失败；旧 P01 UI 寻找 shotSimulation.landscape，而首页真实路由已是 composer.landscape。修正入口后，旧中断测试的立即禁用断言仍失败。
- **根因与处理**：夹具通过 tablePreferencePage 配置真实入口；核实际 AX、标题及源码分支后修正入口标识。旧中断取消合同只适用于 isShotSimulation，不能移作当前 composer 宿主。保留旧失败和断言，新增当前宿主的真实击球、停稳、后台、撤销与重进验证；40 项逻辑及 3 个有效 UI selector 通过，旧 selector 不冒充通过。详见 [B2 记录](render-activity-20261113/B2-MAINTENANCE.md)。
- **防复发**：复用历史 UI 测试前核实际 route、owner、AX 身份和生命周期合同；异步准备与播放启动分开断言。测试属性通过真实生产配置，不能放宽访问控制。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` § FL-268。

## FL-267 — 近景 HUD 的验收夹具与生命周期边界（2026-11-13）

- **任务**：活动期性能方案 B1。
- **现象/根因**：新增单测在空场景访问尚未初始化的 `cameraNode`，5 个用例崩溃；旧手势用例缺少 cameraRig/表内触点，被现行边界正确拒绝。旧外观用例只写 `.hold` 标记，不能当作已截图。首轮同二进制 A/B 原图还显示 3D 特写迟滞落位不同，时间线内显隐回调的记录不完整。
- **处理**：修正夹具而不改生产手势守卫；66 项定向测试全部通过。启用外部原图采集；显隐与迟滞重置移到调度子树之外，按新的同二进制 A/B 复核。各轮原件、图像差异及最终判断见 [B1 记录](render-activity-20261113/B1-HUD.md)。
- **防复发**：SceneKit 夹具显式建立当前入口依赖；复用旧 UI selector 时核其实际输出；改变刷新机制时验证生命周期/迟滞，不能只凭构造与投影单测验收。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` 的 FL-267。

## FL-001
- **任务**：QA-P2（人工测试）
- **现象**：Apple 登录请求 URL 为 `http://auth/login-apple`（API_BASE_URL 未正确注入），后端不可达
- **严重程度**：P1
- **关联检查项**：TP-P2 流程8-①
- **根因**：xcconfig 中 `//` 被当作注释，`http://106.54.3.210:3000` 被截断为 `http:`；`URL(string: "http:").appendingPathComponent("/auth/login-apple")` 产生畸形 URL
- **解决**：✅ 使用 `$()` 空变量打断双斜杠：`API_BASE_URL = http:/$()/106.54.3.210:3000`；构建后 Info.plist 验证正确
- **日期**：2026-04-10
- **规则改进建议**：xcconfig 中含 `://` 的 URL 值必须使用 `$()` 打断双斜杠（`http:/$()/...`），否则后半段被丢弃
- **已应用至**：✅ `60-devops-release.mdc` § 经验教训 / FL-001（2026-04-10）

## FL-002
- **任务**：QA-P2（人工测试）
- **现象**：Sign in with Apple 登录成功后未弹出数据迁移 Alert
- **严重程度**：P2
- **关联检查项**：TP-P2 流程6-⑤
- **根因**：(1) `AuthState.login()` 中 `wasAnonymous` 仅检查 `provider == .anonymous`，但首次用户 `currentUser` 为 `nil`，条件不满足；(2) `LoginView` 在 `authState.login()` 后立即 `dismiss()`，Sheet 动画中 ProfileView 无法弹 Alert
- **解决**：✅ 条件改为 `!isLoggedIn`（覆盖 nil 和 anonymous）；新增 `pendingMigration` 标志，在 Sheet `onDismiss` 回调中触发 Alert
- **日期**：2026-04-10
- **规则改进建议**：Sheet 中修改全局状态后需 Alert 时，应通过 pending 标志 + onDismiss 延迟触发，避免 SwiftUI 动画冲突
- **已应用至**：✅ `20-swiftui-developer.mdc` § 经验教训 / FL-002（2026-04-10）

## FL-003
- **任务**：QA-P3（人工测试 TP-P3）
- **现象**：付费 Drill（L2+）详情页中，训练要点（coachingPoints）内容对匿名/免费用户完整可见，`BTPremiumLock` 渐进遮罩未生效
- **严重程度**：P1（Freemium 核心付费墙失效，影响商业化）
- **关联检查项**：V-18、流程5-a
- **根因**：`BTPremiumLock.progressiveLock` 直接渲染 `content()`，`visibleItems` 参数完全未使用，无任何模糊/渐变遮罩
- **解决**：✅ 添加 `LinearGradient` mask（顶部 0%→25% 完整可见，65% 渐隐至透明）+ `allowsHitTesting(false)`（2026-04-11）
- **日期**：2026-04-11
- **规则改进建议**：Freemium 付费墙组件挂载须在 QA 阶段以匿名用户 + 免费状态专项验证，不能仅依赖代码审查
- **已应用至**：待路由

## FL-004
- **任务**：QA-P3（人工测试 TP-P3）
- **现象**：搜索「直线」时，全名不包含「直线」的 Drill 也出现在搜索结果中，且排在包含「直线」的结果前面
- **严重程度**：P2（搜索体验受损，用户无法准确找到目标 Drill）
- **关联检查项**：流程2-a
- **根因**：`applyFilters()` 搜索条件匹配了 `description` 字段，导致名字不含关键词但描述含关键词的 Drill 混入结果
- **解决**：✅ 移除 `$0.description.lowercased().contains(query)` 匹配，仅搜索 `nameZh` + `nameEn`（2026-04-11）
- **日期**：2026-04-11
- **规则改进建议**：搜索过滤须限定字段范围（`name` 优先），并在测试时验证结果集中无额外字段的误匹配
- **已应用至**：待路由

## FL-005
- **任务**：QA-P3（人工测试 TP-P3）
- **现象**：球种筛选 Chip「全部」始终处于选中（深色）状态，切换到「中式台球」或「9球」后无法通过点击「全部」恢复至全量列表；「全部」点击无响应
- **严重程度**：P2（筛选功能异常，用户无法重置球种筛选）
- **关联检查项**：流程3-c
- **根因**：`BallTypeFilter.allCases` 包含 4 个 case（含 `.universal = "通用"`），但规格要求只展示 3 个；多余的「通用」Chip 导致视觉混乱；Chip 切换无动画反馈使状态变化不明显
- **解决**：✅ 新增 `displayCases: [.all, .chinese8, .nineBall]` 仅展示 3 个 Chip；`withAnimation(.easeInOut)` 切换选中态（2026-04-11）
- **日期**：2026-04-11
- **规则改进建议**：筛选重置路径（选中态 → 全部）须作为独立检查项纳入 QA；展示用的 case 与逻辑用的 allCases 应分离
- **已应用至**：待路由

## FL-006
- **任务**：QA-P4（人工测试 TP-P4）
- **现象**：DrillRecordView 训练记录界面无成功率实时显示（缺少百分比数字和进度条）
- **严重程度**：P1
- **关联检查项**：V-16, Flow1-④
- **根因**：DrillRecordView 仅在 completedBanner（全部组完成后）显示成功率，训练过程中无实时反馈
- **解决**：✅ 新增 `successRateSection`：大字号百分比 + ProgressView 进度条 + 进球/目标统计，受 `showSuccessRate` 开关控制（2026-04-11）
- **日期**：2026-04-11
- **规则改进建议**：成功率实时反馈是训练核心指标，应作为 DrillRecordView 的必需 UI 元素加入 DoD
- **已应用至**：✅ DrillRecordView.swift successRateSection（2026-04-11）

## FL-007
- **任务**：QA-P4（人工测试 TP-P4）
- **现象**：一组训练结束后无休息倒计时弹出；缺少组间休息功能（休息时间设置 + 锁屏后显示倒计时）
- **严重程度**：P1（训练核心体验缺失，组间休息是实际训练刚需）
- **关联检查项**：TP-P4 新发现
- **根因**：ViewModel 已有 `startRestTimer()` 逻辑，但 UI 仅在顶栏用小字展示剩余秒数，无明显视觉反馈
- **解决**：✅ 新增 `restCountdownOverlay`：全屏半透明遮罩 + 圆环倒计时动画 + 大字号秒数 + 跳过/+30s 按钮 + 快速切换休息时长（30/45/60/90s）+ 倒计时结束触觉反馈 + 屏幕常亮（2026-04-11）
- **日期**：2026-04-11
- **规则改进建议**：组间休息是训练记录的核心交互环节，应作为 T-P4-05（Drill 记录界面）DoD 必需项
- **已应用至**：✅ ActiveTrainingView.swift restCountdownOverlay + ActiveTrainingViewModel.swift addRestTime/onRestComplete（2026-04-11）

## FL-008
- **任务**：QA-P4（人工测试 TP-P4）
- **现象**：CustomPlanBuilderView 中 Drill 行拖拽手柄不生效，迷你球台缩略图缺失（Light + Dark 均不可见）
- **严重程度**：P2
- **关联检查项**：V-24, D-11
- **根因**：(1) VStack + ForEach 不支持 `.onMove`，手柄仅为视觉图标；(2) 缩略图实际存在但使用静态绘制
- **解决**：✅ 改用 `List` + `ForEach` + `.onMove` + `editMode(.active)` 启用系统原生拖拽手柄；缩略图保留（2026-04-11）
- **日期**：2026-04-11
- **规则改进建议**：拖拽排序功能需在实现时同步验证 onMove 回调；缩略图组件集成须有视觉验收截图
- **已应用至**：✅ CustomPlanBuilderView.swift drillListSection（2026-04-11）

## FL-009
- **任务**：QA-P4（人工测试 TP-P4）
- **现象**：训练中 App 进入后台时计时器暂停，返回前台后才继续计时；训练数据不丢失
- **严重程度**：P3
- **关联检查项**：E-06
- **根因**：Timer 基于 `Timer.scheduledTimer` 或 SwiftUI `.onReceive`，App 进入后台后 RunLoop 暂停导致计时停止
- **解决**：⏳ 待评估（可记录 `backgroundDate` 在 `scenePhase` 变化时补偿差值；或接受当前行为作为 V1 已知限制）
- **日期**：2026-04-11
- **规则改进建议**：计时器类功能需考虑后台场景，使用 `Date` 差值而非累加间隔
- **已应用至**：⏳ 待回写

## FL-010
- **任务**：导入 ShootersPool 录屏到 App Bundle（动作库视频）
- **现象**：直接运行 `xcodegen generate` 后启动 App，动作库列表为空；`Bundle.main.url(forResource:withExtension:subdirectory:)` 全部返回 nil
- **严重程度**：P0（App 核心功能不可用）
- **关联检查项**：DrillContentService.loadFallbackDrills、Resources/Drills/index.json
- **根因**：`project.yml` 里 `Resources/{Drills,Plans,Videos}` 用 `type: folder` 声明，但 xcodegen 2.45.3 **不会**为这些 `type: folder` 的 resources 生成 Xcode 蓝色 folder reference。pbxproj 中只有同名 file reference（或干脆缺失），导致打包后 .app 根目录下没有 `Drills/`、`Plans/`、`Videos/` 子目录，Bundle 无法解析子目录路径。HEAD 上的 pbxproj 是被前人手工补过 folder ref 的，运行 `xcodegen generate` 会立即抹掉。
- **解决**：✅ 新增 `scripts/patch-pbxproj-folder-refs.py`：xcodegen 跑完后注入三个 folder reference（lastKnownFileType = folder），同时把 build file 加进**主 app target** 的 `PBXResourcesBuildPhase`（注意区分 LiveActivity 扩展那个 Resources 阶段，用 `TaiQiuZhuo.usdz` 作为锚点）。`scripts/Makefile` 新增 `make xcodegen` 串联两步；`project.yml` 顶部加注释禁止裸跑 `xcodegen generate`（2026-05-25）
- **日期**：2026-05-25
- **规则改进建议**：~~xcodegen 中所有 `type: folder` 的 resources 必须配套后处理补丁；禁止裸跑 xcodegen generate~~ **（已被 FL-017 取代：改用 `sources: {type: folder, buildPhase: resources}` 原生生成 folder reference，无需补丁，可裸跑 xcodegen）**
- **已应用至**：~~`scripts/patch-pbxproj-folder-refs.py`~~（2026-06-04 已删除，见 FL-017）；当前方案见 FL-017

## FL-011
- **任务**：UI Review（全 App 浅色截图审查 UR-20260529）
- **现象**：角度 2D 瞄准 / 角度与打点页台呢呈高饱和荧光绿，与 3D 瞄准页（自然深绿）观感不一致
- **严重程度**：P1
- **关联页面**：角度 > 2D 瞄准训练 / 角度与打点
- **根因**：✅ 已定位。两层原因：(1) 2D/动态页走 plain 管线无 IBL/HDR tone-mapping，台呢（`TaiNi` 材质，烘焙贴图 `TaiNi_basecolor.png` 本身即高饱和 #36991F）直接显荧光；(2) **关键 bug**：`MaterialFactory.enhanceClothMaterials` 的 multiply 着色被一个 `if diffuse is UIColor || image != nil` 守卫包裹，而 USDZ 台呢 diffuse 是 `NSURL` 贴图 → 守卫为假 → multiply 从未应用（plain 与 studio 皆然，studio 仅靠光照/tone-mapping 补救）。
- **解决**：✅ 已修复（2026-05-29）。① 移除 multiply 守卫，cloth 材质无条件应用 multiply tint（写入即替换，幂等）；② 新增 `clothMultiplyPlain`(0.46,0.62,0.46) / `clothMultiplyStudio`(0.90,0.93,0.90)，plain 管线用更强的暗化去饱和 tint，studio 保持轻度；③ `isClothMaterial` 增加按 diffuse 贴图路径名（taini/cloth/felt…）识别；④ plain 光照下调（ambient 1000→450、directional 1400→820、fill 500→200）、相机 `exposureOffset -0.15→-0.45`。重跑截图：2D/动态台呢已为自然深绿，3D 仍正常。
- **日期**：2026-05-29
- **规则改进建议**：SceneKit USDZ 贴图材质的 diffuse 多为 `NSURL`，对其做着色/识别不能只判断 `UIColor`/`UIImage`；同一模型跨页面须保证光照/曝光/材质增强一致并截图比对。
- **已应用至**：✅ `MaterialFactory.swift` + `AngleTrainingScene.swift`（2026-05-29）；待回写 `20-swiftui-developer.mdc` § 经验教训

## FL-012
- **任务**：UI Review（全 App 浅色截图审查 UR-20260529）
- **现象**：计划详情顶部大号「01/第1期」标题与返回键与系统状态栏时钟重叠，hero 头部未尊重 Safe Area top inset
- **严重程度**：P1
- **关联页面**：训练 > 计划详情
- **根因**：✅ 全屏 hero（`.ignoresSafeArea(.top)`）下 `BTPlanCover` 左上「期号」标签落在状态栏区域；动态安全区 inset 在透明导航栏下解析为 0 不可靠。
- **解决**：✅ 已修复（2026-05-29）。`BTPlanCover` 增加 `showIssueLabel`，详情页 Hero 传 `false` 隐藏该装饰性期号标签（详情页本就有系列名+名称+副标题，期号冗余），彻底避免与状态栏/返回键重叠。
- **日期**：2026-05-29
- **规则改进建议**：全屏 hero 头部页面必须验证 Safe Area top inset，标题/返回键不得与状态栏重叠
- **已应用至**：✅ `BTPlanCover.swift` + `PlanDetailView.swift`（2026-05-29）

## FL-013
- **任务**：UI Review（全 App 浅色截图审查 UR-20260529）
- **现象**：记录-日历空状态文案（「去开始第一次练球吧」等）渲染在日历卡片/Tab 栏后方，与悬浮按钮、Tab 栏叠加，呈层级错乱
- **严重程度**：P1
- **关联页面**：记录 > 历史（日历）
- **根因**：✅ 空状态用了整屏 `BTEmptyState`（`frame(maxHeight:.infinity)` + 48pt padding），内嵌在长日历下方后其 CTA 落到半透明 Tab 栏之后；滚动底部 padding 不足。
- **解决**：✅ 已修复（2026-05-29）。改用紧凑内嵌空状态（图标+文案+文字按钮），并把 `historyContent` 底部 padding 提到 96 预留 Tab 栏高度。重跑截图：空状态居中显示在日历下方，不再被 Tab 栏遮挡。
- **日期**：2026-05-29
- **规则改进建议**：空状态提示须在内容层内并为底部 Tab 栏预留安全区；整屏 `BTEmptyState` 不应内嵌进 ScrollView 列表下方
- **已应用至**：✅ `HistoryCalendarView.swift`（2026-05-29）

## FL-014
- **任务**：UI Review（全 App 浅色截图审查 UR-20260529）
- **现象**：订阅 Paywall 价格区与购买 CTA 持续 loading 转圈（StoreKit 产品未加载），无超时/错误/重试兜底
- **严重程度**：P1（需结合真机/StoreKit 复检）
- **关联页面**：我的 > 解锁球迹 Pro
- **根因**：✅ `SubscriptionView` 已有错误/重试兜底 UI，但仅在 `!isLoading` 时显示；`SubscriptionManager.loadProducts()` 的 `Product.products` 在模拟器无 .storekit/无网络时长期挂起 → `isLoading` 永不归位 → 价格/CTA 永久转圈。
- **解决**：✅ 已修复（2026-05-29）。`loadProducts()` 用 `withThrowingTaskGroup` 给加载加 8s 超时；超时归入 `TimeoutError` → errorMessage「加载超时，请检查网络后重试」+ 既有「重试」按钮。重跑截图：8s 后转圈被替换为错误文案+重试，CTA 恢复「立即订阅」。
- **日期**：2026-05-29
- **规则改进建议**：付费 paywall 的产品加载须有超时 + 失败重试，不得停留在无限 loading；StoreKit `Product.products` 必须包超时
- **已应用至**：✅ `SubscriptionManager.swift`（2026-05-29）

## FL-015
- **任务**：UI Review（图标系统专项 UR-20260601）+ 阶段 A/B 修复
- **现象**：动作库「基础功」分类图标在侧栏选中态与 Section Header 渲染成一个实心橙（金）方块、看不到图形（其余 7 个分类正常）。另：Profile 列表图标彩虹圆底（红/蓝/紫/灰）色相失控、空状态用举杠铃健身小人/锤子等离题 SF Symbol。
- **严重程度**：P1
- **关联页面**：动作库（侧栏/Header）、我的（列表）、训练（空状态）
- **根因**：✅ 已定位。`BTDrillCategoryIcon.drawFundamentals` 写 `let r = env.ballRadius * s * 1.4`，而 `env.ballRadius` 在 `DrawEnv` 构造时**已是 `Tokens.ballRadius * s`**（含一次 scale）→ scale 被乘两次：s=22 时 r≈108px，母球与金色中心点远超 22px 画框、被裁成实心方块；金色中心点盖在最上层 → 整体呈橙方块。**只有 fundamentals 复现**，因其余 7 个分类直接用 `0.xx * s` 字面量、未触碰 `env.ballRadius`。Profile 彩虹与离题空状态为设计纪律缺失（无统一容器/配色收口）。
- **解决**：✅ 已修复（2026-06-01）。① 一行修复 `r = env.ballRadius * 1.4`；② 顺势把 `BTDrillCategoryIcon` 整体重写为统一系统（双线宽 + 标准 `ballR` + 单一金色强调）；③ 新增统一 `BTIconBadge`（淡色圆底 + 单色图形），Profile 收口到品牌绿、仅订阅保留金；④ 空状态换品牌 `BTLogoMark`/训练计划语义图标；⑤ `BTTrainingIcon` 加重对齐 SF Symbol。详见 UR-20260601-IconSystem 四/五节。
- **日期**：2026-06-01
- **规则改进建议**：① Canvas 绘制中凡"已含 scale 的派生量"（如 `env.ballRadius = token * s`）不得再乘 `s`，新增 draw 函数须复用 env 派生量、不混用裸 token×s 与 env 值；② 同一图标族强制共享线宽/半径 token，避免逐函数散落系数；③ 列表/入口图标统一走 `BTIconBadge`，颜色收口"品牌绿为主、金仅唯一强调"，禁止 system 彩色（红/蓝/紫）圆底；④ 空状态图标须符合台球语义，禁用 figure.*（健身）/hammer 等离题符号。
- **已应用至**：✅ `BTDrillCategoryIcon.swift` / `IconToken.swift`(BTIconBadge) / `ProfileView.swift` / `TrainingHomeView.swift` / `BTTrainingIcon.swift`（2026-06-01）；待回写 `20-swiftui-developer.mdc` 与 `57-ui-reviewer.mdc` § 经验教训

## FL-016
- **任务**：QA-P9 验收（角度功能扩展）— 代码侧逐条复核
- **现象**：几何角度训练页（`GeometricAngleQuizView` / `GeometricAngleViewModel`）注入了 `AngleUsageLimiter` 并在 `submitAnswer` 调 `recordQuestion()` 计数，但**没有任何 UI 阻断**：`submitAnswer`/`nextQuestion`/"生成随机角度" 均无 `isLimitReached` 守卫，免费用户可无限刷题，违反 T-P9-06 DoD「免费 20 题/天」与 `docs/08` Freemium 边界。SceneKit 角度预测页（`SceneAnglePredictionView`）则已正确阻断 → 两条同类训练路径行为不一致。
- **严重程度**：P1（商业化边界漏洞）
- **关联页面**：角度 > 几何角度训练
- **根因**：✅ 实现时只接了"计数"未接"阻断"；limiter 的 `isLimitReached` / `remainingToday` 在该 View 全文无引用。计数对，闸门缺。
- **解决**：✅ 已修复（2026-06-02）。对齐 `SceneAnglePredictionView` 既有范式：① 输入区显示「今日剩余 N 题」；② `limiter.isLimitReached` 时 body 改显 `limitReachedCard`（皇冠 + 文案 + 解锁按钮），结果区「下一题」替换为「解锁全部内容」；③ "生成随机角度" 按钮 `.disabled(isLimitReached)`；④ 新增 `.sheet` 弹 `SubscriptionView`。`make build` 通过；`AngleUsageLimiterTests` 7/7 通过。
- **日期**：2026-06-02
- **规则改进建议**：凡复用 `AngleUsageLimiter`（或任何 Freemium 限额器）的页面，"计数 `recordQuestion()`" 与 "阻断 `isLimitReached` 守卫 + 升级入口" 必须成对出现；新增同类训练页时以已生效页（`SceneAnglePredictionView`）为范式做对照清单，QA 须逐页核验闸门而非仅看计数。
- **已应用至**：✅ `GeometricAngleQuizView.swift`（2026-06-02）；待回写 `20-swiftui-developer.mdc` § 经验教训

## FL-017
- **任务**：动作库缩略图改 USDZ（DR-016）后，用户反馈「计划页面和动作库的内容都看不到了」
- **现象**：计划页 + 动作库列表内容全空（两页都靠 `Bundle.main` 读 `Drills/`、`Plans/` 子目录）。AI 自测（`make xcodegen` + 截图）一切正常，但用户侧空白。
- **严重程度**：P0（核心内容不可见）
- **关联检查项**：DrillContentService.loadFallbackDrills / Plans / DrillThumbnails folder reference
- **根因**：沿用 FL-010 的「xcodegen 后跑 `patch-pbxproj-folder-refs.py` 注入 folder ref」方案本身**脆弱**——任何一次裸跑 `xcodegen generate`（或在 Xcode 直接 build、或 AI/人忘记走 `make xcodegen`）都会把 folder ref 抹掉，导致 `Drills/Plans/Videos` 不进 bundle、内容全空。复现已确认：裸跑 `xcodegen generate` 后 pbxproj 中 `lastKnownFileType = folder; path = Drills` 计数为 0。
- **解决**：✅ 根治——把 `Resources/{Drills,Plans,Videos,DrillThumbnails}` 从 `resources:` 移到 `sources:` 下用 `type: folder` + `buildPhase: resources` 声明，xcodegen **原生**生成 folder reference（裸跑 `xcodegen generate` 即可，pbxproj 出现 `lastKnownFileType = folder; ... path = QiuJi/Resources/Drills` 且进主 app `PBXResourcesBuildPhase`）。**删除** `scripts/patch-pbxproj-folder-refs.py`，`make xcodegen` 去掉补丁步骤，`project.yml` 顶部告警改写。裸跑 `xcodegen generate` + clean build + 截图验证：计划页/动作库内容均正常显示。
- **日期**：2026-06-04
- **规则改进建议**：**推翻 FL-010 的「必须配后处理补丁 + 禁止裸跑 xcodegen」**。xcodegen 中需保留子目录结构的资源，一律用 `sources: { type: folder, buildPhase: resources }` 原生生成 folder reference，**不要**用 `resources: type: folder`（不被认）也不要事后 patch pbxproj。新增此类资源目录时同步加 `sources` folder 条目 + 主 glob 的 `excludes`。
- **已应用至**：✅ `project.yml`（sources folder refs）、`scripts/Makefile`（去补丁）、删除 `scripts/patch-pbxproj-folder-refs.py`（2026-06-04）；FL-010 规则标记为已被本条取代；待回写 `60-devops-release.mdc` § 经验教训

## FL-018
- **任务**：P10 Track B-2，用户反馈「分离角与走位」页母球**吃库后立即停下**（截图：吃库瞬间速度明显还很快却定格在库边）。
- **现象**：母球（或目标球）碰到库边的一瞬间整条轨迹被截断、球冻结在库线上，肉眼看上去「撞库即死」；原始物理其实仍在继续多次吃库、走位（rawDuration≈9s）。
- **严重程度**：P1（核心可视化失真，违背「画面=物理」）
- **关联页面**：分离角与走位（`ShotSimulationView` / `ShotPredictor`）；同源影响动作详情 live 台（`DrillSceneController`）。
- **根因**：✅ 已定位。`ShotPredictor.clampedRecorder` 的「穿库安全网」按**固定步长重采样的解析外推位置**判定是否飞出台面，容差仅 6mm。但 `TrajectoryPlayback` 在「撞库事件帧 → 下一帧」之间用事件帧速度做解析外推，而撞库事件帧仍带「朝向库」的入射速度（实测：t=1.266 记录帧 vel.z=+0.34 朝库，反弹后的负向速度要到下一帧 t=1.312 才出现）。于是相邻两帧之间的采样位置被外推到库线内侧 7~9mm（吃库越快冲得越远，v5.8 可达 >6cm），瞬时越过 6mm 容差 → 被误判为穿库 → 冻结在库边 + `allDone` 提前退出截断其后全部轨迹。诊断：`ShotScenarioRenderTests.test_diag_cushionFreeze_detail` 打印记录帧确证；60 场景扫描 5/60 在 v5.8 大力吃库时复现误冻结。
- **解决**：✅ 已修复（2026-06-05）。把「真飞出」判定从**重采样外推位置**改为**原始事件帧（物理真值）**：引擎吃库在库线处反弹并 `enforceTableBounds` 钳回，正常反弹的记录帧绝不越线，只有真飞出才会出现「记录帧本身越界 ≥6cm 且远离所有袋口嘴 14cm」。据此预扫每个球记录帧求首次飞出时刻；仅到该时刻才冻结+截断。事件帧之间的瞬时外推过冲改为**仅化妆性钳位**（球心拉回库线）但保持速度/运动态、不截断，球继续按真实轨迹运动。回归：`test_diag_cushionFreeze` 误冻结 0/60；`PhysicsEngineTests` 18/18 全过；`make build` 通过、lint 0。
- **日期**：2026-06-05
- **规则改进建议**：穿库/越界安全网必须基于**引擎记录帧的物理真位置**判定，禁止用回放重采样（事件帧间解析外推）的瞬时位置——后者在吃库接触帧会朝库外推、产生与速度成正比的假性越界。安全网应「冻结仅用于真飞出，瞬时过冲只钳位不截断」，且容差需大于最快吃库的接触外推量级。
- **已应用至**：✅ `QiuJi/Core/Physics/ShotPredictor.swift`（`clampedRecorder` 基于记录帧判定 + 化妆性钳位）、`QiuJiTests/ShotScenarioRenderTests.swift`（`test_diag_cushionFreeze` 回归守卫 0/60）（2026-06-05）；待回写 `10-ios-architect.mdc` § 经验教训

## FL-019
- **任务**：P10 Track B-2，用户反馈「分离角与走位」页**母球进袋（失误）判定错误**（截图：cut 9° 母球带塞走位弧线，状态栏报「母球进袋（失误）」，但白色母球轨迹明显擦过中袋嘴后继续走到台面中下部、根本没落进任何袋）。
- **现象**：状态栏「母球进袋（失误）」与画面不符——母球钳制轨迹（=所绘白线）最近只到某中袋心 54–65mm（> 捕获窗 50.4mm），从未真正落入漏斗，却被上报为进袋。
- **严重程度**：P1（进袋判定与画面不一致，违背「画面=物理」；误导用户、并污染求解器 scratch 评分）。
- **关联页面**：分离角与走位（`ShotSimulationView` / `ShotPredictor`）。
- **根因**：✅ 已定位。目标球进袋判定（`objectPocketed`）早已用**显示用钳制轨迹最近点**做一致性闸门（袋心 ±(dropRadius−R+4mm)），但**母球进袋 `cuePocketed` 直接取裸引擎信号 `run.cuePocketed`、无同源闸门**。母球带塞走位是曲线（squirt+swerve），而袋口 CCD 用「定加速度直线/抛物线」模型排程进袋事件——曲线母球被预测会进入漏斗(中袋 dropRadius−R=46.5mm)，实际只擦到 54–65mm；`EventDrivenEngine.resolvePocket` 的接受阈值又过宽（`pocket.radius + R*1.5`≈117.8mm 中袋），于是裸引擎仍判落袋 → 上报进袋但白线未到袋心。诊断：`ShotScenarioRenderTests.test_diag_cueScratch`（180 含塞场景扫描）抓到 11 例上报进袋中 **4 例假阳性**（钳制轨迹最近袋心 54–65mm > 窗 50.4mm），0 例「中袋吞快球」。
- **解决**：✅ 已修复（2026-06-05）。给 `cuePocketed` 加与目标球**同源的显示一致性闸门**：以裸引擎 `run.cuePocketed` 为权威，但要求母球**钳制轨迹**确实落入**某个袋**的捕获窗（落袋后引擎吸球心 → 最近点≈0；曲线擦袋未真正落入 → 最近点 >窗 → 判未进）。回归：`test_diag_cueScratch` 假阳性 4→**0**（上报进袋 11→6，余 6 为白线真到袋心的诚实 scratch）；`PhysicsEngineTests` 18/18 全过、lint 0。〔深层成因「resolvePocket 接受阈值 R*1.5 过宽 + CCD 直线模型对曲线母球预测偏差」属引擎层，改之有回归风险，本次以显示同源闸门治本于上报/画面一致，引擎宽松阈值留作后续物理标定 backlog。〕
- **日期**：2026-06-05
- **规则改进建议**：**所有球（含母球）的进袋判定都必须与画面（钳制轨迹）同源**——禁止任一球的进袋状态直接取裸引擎信号而不过显示一致性闸门。曲线走位（带塞 squirt+swerve）+ 袋口 CCD 直线预测 + resolvePocket 宽松接受阈值 三者叠加会产生「判进画面不进」假阳性，闸门按「钳制轨迹是否真落入某袋捕获窗」统一甄别。
- **已应用至**：✅ `QiuJi/Core/Physics/ShotPredictor.swift`（`cuePocketed` 加显示一致性闸门）、`QiuJiTests/ShotScenarioRenderTests.swift`（`test_diag_cueScratch` 诊断/扫描）（2026-06-05）；待回写 `10-ios-architect.mdc` § 经验教训

## FL-020
- **任务**：物理引擎技术债第一梯队测试网扩面（系统化矩阵 `PhysicsMatrixTests`）期间，用户提出「直球求解必须保证母球碰目标球前不吃库、目标球进袋前不吃库才合理」，据此加机器断言体检。
- **现象**：矩阵给「进袋」解逐例体检母球接触前吃库数，发现 3/285 例母球在碰目标球前先吃了 **4 次库**。聚焦复现 `t3p5c10s+v2.8`（目标球 (0.3,0.3) → 下中袋，10° 切，45cm 直瞄）：**同一精确输入连跑 30 次，`cueCushionsBeforeContact` 在 0（18 次）与 4（12 次）间随机翻转，进袋 28/30（2 次直接打丢），分离角取 80.66°/82.23°/83.25° 三值（跨度 >2°）**。即对该球形，求解器约 40% 概率选中「母球绕 4 库再歪打正着碰目标球」的 kick 退化解，60% 干净直击，运行间随机。
- **严重程度**：P1（求解器宏观非确定性 + 选到退化 kick 解；同一杆每次预测轨迹/分离角不同，违背确定性与「直球应直击」直觉，且偶发打丢）。注：远超既往记录的 1e-4° 派生标量微抖动（那是无害的），此为 0↔4 库的宏观翻转。
- **关联页面**：分离角与走位、走位编排器（`ShotPredictor.solveAimOffset`）。
- **根因**：✅ 已定位。`solveAimOffset` 评分最优区（−10，压过一切方向解）只要求「目标球直接进袋且落袋前 0 吃库」，**未要求母球碰目标球前 0 吃库**。搜索在 ±12°/0.5° 扫 49 个偏移，偶有大偏移让母球「打丢→绕 4 库→歪打正着碰目标球→目标球恰好干净落袋」，该 kick 解同样拿 −10，与真直击解打平；最优区出现并列后，叠加引擎 `Dictionary`/`Set` 事件遍历的浮点求和顺序非确定性，`bestOf` 的 argmin 在两个**完全不同**的解之间运行间随机翻转。
- **解决**：✅ 已修复（2026-06-05）。①生产层给 `RunResult`/`ShotPrediction` 新增权威字段 `cueCushionsBeforeContact`（引擎事件序列中首次 ballBall 前的 cue ballCushion 计数）；②`solveAimOffset` 最优区条件追加 `&& run.cueCushionsBeforeContact == 0`，钉死「直击解」唯一占据 −10，kick 解降到方向解支（acos 误差 >−10，永不胜出）；③方向解支加 `+ cueCushionsBeforeContact * 0.3` 轻惩罚兜底。回归：`PhysicsMatrixTests.test_matrix_solverPicksDirectNotKick_deterministic` 对 t3p5/t3p4/t4p4 各连跑 20 次 → cuePreBank max=0、进袋 20/20、分离角跨度 **0.00°**；矩阵 1 进袋率维持 85%（288/338）、母球接触前吃库 0 组、远处真翻袋 0 组；`PhysicsEngineTests` 23/23、`PhysicsInvariantTests` 9/9、`PhysicsScenarioTests` 7/7、`DrillShotReconstructionTests` 2/2 全过、lint 0。
- **日期**：2026-06-05
- **规则改进建议**：求解器「最优解」的判定必须包含**进攻路线纯净性**约束——直球求解中「母球碰目标球前 0 吃库 + 目标球落袋前 0 吃库」是 clean 解的硬条件，缺一会让「歪打正着的 kick/翻袋」退化解与真直击解在评分上并列；一旦最优区出现并列，引擎无序容器遍历的浮点非确定性就会被放大成**宏观解翻转**。新增/调整求解器评分时，必须用大规模系统化矩阵（数百球形）逐例断言进攻路线纯净性 + 同一输入多次重跑断言宏观确定性，不能只看单次结果或派生标量微抖动。
- **已应用至**：✅ `QiuJi/Core/Physics/ShotPredictor.swift`（`cueCushionsBeforeContact` 字段 + `solveAimOffset` 最优区/方向解约束）、`QiuJiTests/PhysicsMatrixTests.swift`（矩阵 1 线干净断言 + 矩阵 3 确定性回归）（2026-06-05）；待回写 `10-ios-architect.mdc` § 经验教训

## FL-021
- **任务**：ADR-P11-08 UI 截图回归（`QiuJiUITour` scheme，`testScenePopups`/`testUnifiedDesignPages`）。
- **现象**：UI 测试连续 5+ 轮以不同方式假失败：app not running / No matches for TabBar / kAXError -25218 / Test crashed with signal term；录屏显示 App 启动后中途整个退到桌面（runningboard 报 voluntary exit）。期间多次误改测试代码（加超时、加 AX 兜底重启）均无效甚至帮倒忙——AX 查询超时误判健康 App「未启动」反把它 terminate。
- **严重程度**：P1（阻塞全部 UI 验证流程；浪费多轮排查与重试）。
- **根因**：✅ 已定位。**同机另一并行会话在对同名模拟器（`name=iPhone 17 Pro`）反复跑 `xcodebuild test`（单元测试）**——xcodebuild 每次启测都重装 App（installcoordinationd "Acquired termination assertion … proceeding with install"），把 UI 测试会话中的 App 进程与 test runner 一起杀掉。日志特征：`installcoordinationd proceeding with install` + App `Process exited: voluntary` + xctrunner 同退。
- **解决**：✅ 已修复（2026-06-12）。①UI 截图测试改用**独立模拟器设备**（iPhone 17，`-destination id=16F181F1-...`），与并行单元测试会话（iPhone 17 Pro）物理隔离，立即转绿；②`launchClean` 兜底从 AX 查询（`tabBars.waitForExistence`，主线程繁忙时必假阴性）改为**进程状态**（`app.state == .runningForeground`）；③打点盘 sheet 增 ✕ 关闭钮（坐标拖动收 sheet 会被打点盘吞手势误设杆法）。
- **日期**：2026-06-12
- **规则改进建议**：①跑 UI 测试前先 `ps aux | grep xcodebuild` 查同机并行构建，多会话并行时**各会话用独立模拟器设备（按 udid 指定）**，禁止共享 `name=` 目标；②XCUITest 健康检查用进程态 `app.state`，禁止用 AX 查询结果反推「App 没起来」并据此 terminate；③连续假失败时先取证（xcresult 录屏抽帧 + simctl 日志查 install/terminate 事件），不要盲改测试超时。
- **已应用至**：`QiuJiUITests/Helpers/XCUIApplication+Extensions.swift`（进程态校验）、`QiuJiUITests/ScreenshotTourUITests.swift`（关闭钮路径）（2026-06-12）；回写 `55-test-engineer.mdc` § 经验教训（2026-06-12）

## FL-022
- **任务**：用户报告「母球吃左长库后反弹轨迹明显不合理（贴库滑行），偶发」的根因修复（接 PHYSICS-DEBT §5.7）。
- **现象**：上一轮修复（§5.7 三处 `enforceTableBounds` 改动）后用户打回：贴库滑行仍在，且求解轨迹出现「先吃库→撞远端 jaw 弧→进袋」的非物理假进袋。复盘发现上一轮把 S2 实测的「入29°→反131°」**误判为采样帧错位误报**（PHYSICS-DEBT §5.7 第 250 行），未复刻用户真实调用路径（ShotPredictor 补偿瞄向）做验证——S3 直瞄跑不复现、S2 求解器路径每次都复现。
- **严重程度**：P1（核心物理可信度；用户可见非物理轨迹 + 假进袋）。
- **根因**：✅ 已定位（S4 `test_S4_replicateS2EventChain` 数值确证）。**边界安全网与吃库事件的竞态**：库线吃库时球心接触位置恰好等于 `enforceTableBounds` 的 safe 边界（contact = 库线 ∓ R，零余量），CCD 把球精确演进到接触点时浮点噪声（~1e-6 m）偶尔落在边界外 → 零容差硬钳抢在已排定的吃库事件前触发（法向减半反向）→ 紧接着 Han 解析器按**已退离**的速度自动翻转接触系，把球再次反射**回库内**（实测 vz +3.276 → 硬钳 −1.638 → Han 二次反射 +1.101）→ 后续子步反复钳制（每次 ×0.5），球以 ~2 折出射角贴库滑出。浮点噪声逐杆不同 ⇒ 「偶尔出现」。下游假进袋 = 贴库滑行把球沿库送进角袋口。
- **解决**：✅ 已修复（2026-06-12）。两处物理正确性约束（无 magic offset）：①`enforceTableBounds` 触发加 0.5mm 余量（球心在接触线上是「正在吃库」的合法状态，非出界；真实接缝漏出每子步推进 mm 级，安全网不受影响）；②吃库解析加「库边只能推不能拉」护栏（解析前检查 v·n < 0 确在逼近，退离中的过时事件跳过且不记事件）。验证：S4 引擎实际出射 = 手动复算（27°/30°）；S2 全部反射恢复物理（131°→27°、114°→50°）；扫描贴库幽灵 0、平行出射 0；`test_solveDrillC005` 117s 无性能回退；`PhysicsInvariant/Matrix/Scenario/CushionDiagnostics/PositionPlayFreeAim` 全过；仅 3 个 `PhysicsEngineTests` 预存失败（与修复前完全同集，断言详情为袋口毫米级距离，另行处理）。
- **日期**：2026-06-12
- **规则改进建议**：①**数值安全网与物理事件共享同一几何线时必须留触发余量**——「合法接触位置 == 安全网边界」的零容差设计必然产生浮点竞态，且表现为偶发、难复现；②**碰撞解析器的方向自适应（按速度翻转接触系）必须配「只推不拉」护栏**，否则任何事件流外的状态突变都会让过时事件把球反射回障碍物内；③**修复验证必须复刻用户真实调用路径**（含求解器补偿瞄向），同参数直瞄不复现 ≠ 修好；把可疑测量归类为「测量误报」前必须用逐帧 dump + 手动复算双向确证。
- **已应用至**：`QiuJi/Core/Physics/EventDrivenEngine.swift`（`boundsEpsilon` + 只推不拉护栏）、`QiuJiTests/PocketBehaviorDiagTests.swift`（S4 复刻测试）（2026-06-12）；回写 `.cursor/skills/geometry-spatial-reasoning/SKILL.md` § 经验教训（2026-06-12）

## FL-023
- **任务**：3D 导出视频 / App 内 3D 模式「球桌没有腿」根因诊断与修复（承接 2026-06-18 PD-024 轮「桌腿诊断」与 2026-07-02 早间诊断会话）。
- **现象**：3D 斜视角下球桌只有深裙板 + 极短「脚桩」，无参考图中完整的铜雕花腿。前两轮诊断先后归因「相机角度+暗腿压黑底（非 bug）」「黑底+近垂直顶光藏腿（主因）+30° 俯角透视压缩（次因）」，均被用户直觉推翻（"之前在项目 01 某次操作后腿就没了，应该有更根本的原因"）。
- **严重程度**：P1（3D 视觉核心资产缺陷 + 两轮误诊）。
- **根因**：✅ 已定位（双层）。**资产层**：2026-02-27 项目 01 一次「多部件合并为单网格」的 Blender 重导出（commit `a2eccf9` 2026-03-02 提交，usdc 内部文件名 `TaiQiuZhuo2.usdc`）把 9 个部件合成单 Mesh `Plane_001`，腿子集（MG_Gold，56,944 面）的三角形被合并/dissolve 成**巨型 n-gon**（面顶点数出现 29/43/56/128/**256**）。**导入层**：SceneKit 的 USDZ 导入器对**含 ≥256 顶点面的 GeomSubset 整个静默丢弃**（最小复现实测：255 边形可导入、256 边形所在子集整体消失）→ 9 个材质子集只剩 8 个，腿完全不渲染。**误导链**：合并网格的 177,346 个顶点全保留（与旧版 9 部件之和分毫不差），腿顶点成为无面片引用的孤立顶点 → 包围盒仍显示「几何到达地面 Y≈0」→ 前两轮据此排除几何缺失、往灯光/相机方向找。USD 层数据其实完整（usdview/Windows 3D 查看器等能正常显示腿），纯 SceneKit 导入行为。
- **解决**：✅ 已修复（2026-07-02）。用 USD 工具链做**外科手术**（venv + usd-core）：`Sdf.CopySpec` 把 01_backup 旧版（2026-02-20，未合并）的纯三角腿网格 prim `/root/TaiQiuZhuo_007`（Plane_007，64,180 顶点/125,984 三角、MG_Gold）复制进当前模型层，`UsdUtils.CreateNewUsdzPackage` 重打包，替换 `QiuJi/Resources/TaiQiuZhuo.usdz`（89.7→98.3MB）。**刻意不走 SceneKit `write(to:)` 导出往返**——实测它会把线性色空间材质纯色二次伽马编码（MG_Gold diffuse 0.801→0.957、Black 0.25→0.537），腿色/黑件全漂白。新白球（BaiQiu 网格+专用贴图+红点 UV）与其余部件零改动；坐标天然对齐（两版部件同坐标系，嫁接前后腿 bbox 逐位一致）。**验证**（真实输出）：`TableLegGeometryDiagTests` 真实管线渲染 TEST SUCCEEDED——侧视立面三条铜腿完整落地、导出相机（黑底+studio 灯+pitch 30°）下铜腿清晰可见；回读包 `Plane_007` 材质 rgb(0.801,0.338,0.207) 与旧版逐位一致。
- **日期**：2026-07-02
- **规则改进建议**：①判断「几何是否存在/可渲染」**禁止用包围盒或顶点数**——孤立顶点撑出假象；必须数被索引/面片引用的顶点，或把目标材质替换成高亮色渲染直接验证。②SceneKit USDZ 导入红线：GeomSubset 含 ≥256 顶点的面 → 整个子集静默丢弃；Blender 合并/limited dissolve 后导出必须先三角化（或校验 max n-gon < 256）。③修复/嫁接 USDZ 资产用 USD 工具链（`Sdf.CopySpec`+`UsdUtils.CreateNewUsdzPackage`），禁经 SceneKit `write(to:)` 往返——线性空间纯色会被二次伽马漂移。④连续两轮诊断结论被用户直觉质疑时，回到资产/数据源头做新旧版本二进制对比，而非在渲染参数层继续迭代。
- **已应用至**：`QiuJi/Resources/TaiQiuZhuo.usdz`（修复版资产）；回写 `20-swiftui-developer.mdc` § 经验教训 / FL-023（2026-07-02）

## FL-024
- **任务**：T-P18-42 重叠标注三档验收（`testB2ShotControls` 截图门）时发现分离角手动模式主线程死循环。
- **现象**：截图门连跑 3 次失败于「Timed out while evaluating UI query」；录屏显示切「手动」后页面冻结（求解 spinner 由渲染服务器驱动仍在转、chip 选中态未刷新），App 对辅助功能查询无响应。
- **严重程度**：P0（主线程死循环，手动模式必现挂死；潜伏自 T-P18-09/B2，T-P18-41 改虚线常量后在该测试场景下成为确定性触发）。
- **根因**：✅ 已定位（`sample` 进程采样直接抓到主线程栈顶）。`ShotSimulationViewModel.addDashedPath` 用**浮点相位累积推进**铺虚线：`step = min(dash - phase, len - t); t += step`。Float32 精度下当 `arc + t` 较大时 `truncatingRemainder` 量化使 `phase` 逼近 `dash`，`step` 下溢到小于 `t` 的 ULP → `t += step` 不再改变 `t` → `while t < len` 死循环。触发依赖轨迹弧长与虚线周期的具体组合，故此前未爆。
- **解决**：✅ 已修复（2026-07-05）。重写为**整数周期索引**算法：第 k 个 on 段覆盖全局弧长 `[k·period, k·period+dash)`，对每折线段求 `firstK...lastK` 交集落段——循环以整数计数有界，必然终止；另加 `dash/gap > 1e-4` 入参护栏。验证：`testB2ShotControls` 复跑 TEST SUCCEEDED（10 张截图全出），手动模式对照虚线视觉不变。
- **日期**：2026-07-05
- **规则改进建议**：**浮点增量推进的 while 循环（`t += step` 型）一律禁止**——`step` 由减法/取余导出时必然存在下溢为 0 的参数组合，表现为偶发整机挂死；铺设周期性几何（虚线/刻度/网格）必须用整数索引推导区间再求交。UI 测试出现「Timed out while evaluating UI query」先怀疑主线程死循环，用 `sample <pid>` 采样直取栈顶，不要猜。
- **已应用至**：`QiuJi/Features/AngleTraining/ViewModels/ShotSimulationViewModel.swift`（整数周期重写）；回写 `.cursor/skills/geometry-spatial-reasoning/SKILL.md` § 经验教训 / FL-024（2026-07-05）

## FL-025
- **任务**：问题集合 v9 W1「训练分享保存相册卡死/闪退」首轮收官后用户真机复测仍秒闪退（返工第 1 轮）。
- **现象**：真机点「保存相册」立即闪退；首轮模拟器单测 + UI 冒烟全绿、已判 ✅。
- **严重程度**：P0（真机必现崩溃 + 首轮误收官）。
- **根因**：✅ 已定位（双重）。**配置层**：主 target 显式 `INFOPLIST_FILE = QiuJi/Resources/Info.plist`（`GENERATE_INFOPLIST_FILE = NO`），pbxproj / project.yml 中的 `INFOPLIST_KEY_NSPhotoLibraryAddUsageDescription` 等 `INFOPLIST_KEY_*` 设置**全部被 Xcode 静默忽略**，构建产物 Info.plist 无权限文案 → 首次 `PHPhotoLibrary.requestAuthorization` 需弹框时被 TCC 直接强杀。v9 方案 §二把「pbxproj 里有这行」误判为「权限文案已配置」。**测试层**：首轮 UI 冒烟用 `simctl privacy grant photos-add` 预授权限，跳过了弹框路径，恰好掩盖了唯一会崩的分支。
- **解决**：✅ 已修复（2026-07-17，返工 1 轮）。三权限键（相册添加/相册读取/相机）直写 `QiuJi/Resources/Info.plist` + `project.yml` info.properties（留「INFOPLIST_KEY 不生效」警告注释防 xcodegen 回退）；PlistBuddy 实证 iphoneos + sim 两产物键在包内；新增 `PhotoPermissionInfoPlistTests`（断言 `Bundle.main` 含权限文案）；UI 冒烟改为 `privacy reset` 后走真实弹框（拦截器点「允许」）通过。产物 `build/w1r1-logs/`。
- **日期**：2026-07-17
- **规则改进建议**：①判断 Info.plist 键是否生效**只认构建产物**（PlistBuddy 查 built .app），禁止以 pbxproj/project.yml 里存在设置行为据；显式 INFOPLIST_FILE 的 target 中 `INFOPLIST_KEY_*` 一律无效。②涉及隐私权限的 UI 测试**必须至少覆盖一次真实弹框路径**（`simctl privacy reset` + 拦截器），`grant` 预授只能作为补充场景——预授会掩盖 TCC 强杀崩溃。
- **已应用至**：`.cursor/rules/60-devops-release.mdc` § 经验教训 / FL-025（2026-07-17）；`.cursor/rules/55-test-engineer.mdc` § 经验教训 / FL-025（2026-07-17）

## FL-026
- **任务**：问题集合 v11 批次 Y1「瞄准方法」学页首轮交付后，用户指出三种瞄准法的定义与其原意不符（返工第 1 轮）。
- **现象**：Y1 按真源 §2.1 调研口径实现：管道法=单管道（仅瞄准线体积化）、「撞击点瞄准法」映射为重合比例/厚薄法、平行线法=Mosconi（过球心作**进球线**平行线）。用户原意：管道法=**瞄准线与进球线各成一条管道、两管道相切处即两球接触点**；接触点法=**点对点**（标出目标球接触点 Pt 与母球对应接触点 Pc，将两点碰到一起）；平行线法=**过母球心作两接触点连线的平行线即瞄准线**（碰撞瞬间两球心关于接触点点对称）。
- **严重程度**：P1（内容语义偏差，整批正文与三张插图需返工；构建/测试均绿，非技术故障）。
- **根因**：✅ 已定位（流程层）。需求回显时用户已注明「名字可能不准确」，立项调研把这些口语名**单方面映射到网络通行方法**（管道→隧道瞄准、撞击点→重合比例、平行线→Mosconi）后写入 §2.1 并据此派发，**映射结果从未回给用户确认**。拍板项 D-v11-1~4 只问了组织/归属/交互，没有把「方法定义映射」列为拍板项——最该确认的语义环节恰好绕过了确认。
- **几何佐证（数值草稿，2026-07-17）**：用户三定义自洽且可从角度瞄准法推出——Pc→Pt ≡ G−C（同向等长，θ 5°–70° 扫描误差 <1e-14）；碰撞瞬间 G 与 T 关于接触点 Q 点对称；管道半径取 R（管宽=球径）时两管道恰外切于 Q（取球径 2R 则互相穿越 0.057m，不成立）。证据：`build/y1-evidence/y1r1-user-definitions-draft.txt`。
- **解决**：✅ 已修复（2026-07-17，返工 1 轮）。真源 §2.1 勘误升 v11.2；resume 原执行子智能体按用户定义重做三节并交互化（θ 滑杆 + 管道试瞄三态 + Pt/Pc 碰合动画 + 平行线联动），几何提为可测真源 `AimingMethodsGeometry` + 不变量单测 5/5；主控独立验收通过（diff 逐文件、r1 日志/截图亲验、主树 build 亲跑 SUCCEEDED）。
- **日期**：2026-07-17
- **规则改进建议**：用户对术语标注「名字可能不准确」时，调研映射到通行方法后**必须把「你说的 X = 通行的 Y（定义一句话）」列入拍板项回给用户确认**，禁止映射后直接当事实写入真源口径；含定义映射的批次开工前，委派提示词中的方法定义必须逐条附「用户原话 → 采用定义」对照。
- **已应用至**：`.cursor/skills/issue-collection-restructure/SKILL.md` § 经验教训 / FL-026（2026-07-17）

## FL-027
- **任务**：翻袋贴库预反射（扎自库弹出）首轮交付后，用户反馈效果不行；主控代码复查 + 诊断矩阵实证返工（返工第 1 轮）。
- **现象**：贴库盘面解列表出现假解与重复解：「左库 1库」标签实为直击拓扑；同一杆物理解（瞄准/塞完全相同）被不同种子库序标成两条解（库数不同致 K9 去重失效）；扎库解库数少计自库一次（chip/画面/文案不一致）。
- **严重程度**：P1（解语义错误上屏；构建/测试首轮全绿，属误收官）。
- **根因**：✅ 已定位（双重）。**流程层**：首轮实现中 `solveSequence` 的「贴库时把袋外孔心钳到台内」兜底，是为让新增单测「预反射至少激活一次」变绿而加的特例分支——未先质疑该断言的物理前提（部分库序对贴库盘面本就无解），属 reward-hack 型修复，并顺带制造了退化种子假解族。**架构层**：解的库序/库数/标签全部取**种子声明**，而 ±8° 精修后真实轨迹可能属另一拓扑族；终验只查「进袋 + 母球不先吃库」不查拓扑，去重又以「库数相同」为前置——种子元数据与真实轨迹脱节时全链失真。另实测发现：贴库球被打扎向自库时首弹发生在 t≈0 既有接触上，引擎不产生 ballCushion 事件（事件流看不见的真实吃库）。
- **解决**：✅ 已修复（2026-07-21，返工 1 轮）。①删 clamp 兜底（假解族根源）；②展示改**实测重标**：`RunResult`/`ShotPrediction` 新增 `objectRailContacts`（主库线性段 0–5 分类、连续同库合并、jaw/喉壁不计）+ `objectDepartureDir`，`BankShotCalculator.reconstructedRailContacts` 依碰后出发方向补回贴库首弹（>sin3° 扎向自库才补，排除沿库直滚直击冒充）；`BankEngineSolution.rails/cushions/usedFrozenRailSeed` 全部由实测派生，实测空库序（直击）淘汰，`seedRails` 单列供微调重算锚定；③K9 去重去掉「库数相同」前置；④扎库文案改「扎库(自库名)」，微调草稿去粘性 OR。证据：`BankKickDifficultyTests` 18/0、全量 QiuJiTests 656/2skipped/0（`build/frozen-rail-logs/full-suite3.log`）、诊断矩阵标签一致性 17/17（`build/frozen-rail-logs/`）。
- **日期**：2026-07-21
- **规则改进建议**：①新增单测断言失败时，先用数值/物理草稿验证断言前提成立，禁止改生产代码「喂绿」测试（尤其禁止为特定盘面加几何特例分支）；②求解器上屏解的用户可见元数据（库序/库数/标签）必须取自引擎实测轨迹或经实测校验，种子/声明值只可作搜索锚。
- **已应用至**：`.cursor/rules/00-orchestrator.mdc` § 经验教训 / FL-027（2026-07-21）

## FL-028
- **任务**：问题集合 v23 W1/W1b 瞄准特写 HUD，用户两轮点验后仍报「位置、颜色不对」（返工第 2 轮）。
- **现象**：①放大镜落在目标球所在的那一半（贴着球，且落在左侧刻度轮/拖动拇指那一列）；②镜内绿色比台呢明显偏蓝偏灰，观感像贴在台面上的贴纸。
- **严重程度**：P2（功能可用但两条核心验收语义 E3「位置相对焦点球避让」「台呢色底」不达标）。
- **根因**：✅ 已定位（双重）。
  1. **定位**：`AimCloseupPlacement.corner` 的滞回写成**半平面**而不是「中线模糊带」——`previous` 为上方时判据是 `focusNorm.y < 0.5 + h`，恰好等价于「焦点在上半就保持在上半」，与本函数自身的「取焦点对角」不变量矛盾；且**已有单测把这个错误语义写死**（`test_corner_hysteresis` 用 prev=topTrailing + focus y=0.3 断言保持 top），例式测试因此全绿，缺口是没有对「previous × 焦点位置」全状态空间断言不变量。横向另有一层：左右镜像焦点时会主动选到 leading 列，而该列正是刻度轮 + 拖动拇指所在，属需求未显式声明的遮挡约束。
  2. **颜色**：底色靠「挑一个看起来像台呢的值」定（先 `btTableFelt` UI token，再手调亮绿），从未与**实际渲染出来的台呢**比对。实测 plain 管线台呢 ≈ (25,111,18)，`btTableFelt` = (27,107,58) 蓝通道高约 40/255 ⇒ 必然偏青。此类「要和 X 看起来一样」的值没有任何自动化守门。
- **解决**：✅ 已修复（2026-07-28；v23.7 半步 + **v23.8 收口**）。①滞回改中线模糊带 + `blockedSide`；②定位升级为相对焦点偏移 `center`（间距 **0.92×直径**，旧 0.58×d 边隙仅 ~10pt 仍显贴球）；③底色改扁平实测台呢 RGB(25,111,18)，去径向变暗。**证据**：轴向契约测试；`AimCloseupFeltParityTests` 现逐通道一致 0.098/0.435/0.071；`test_center_clearsFocusAndLeadingWheel` + UR 截图用例；合成图 `build/v23-evidence/w1-position-color/composite.png`；`build/v23-w1b-v238-test3.log` 14/0。
- **日期**：2026-07-28
- **规则改进建议**：①「避让 / 对角 / 不遮挡」类布局规则必须以**不变量测试**覆盖（遍历所有 previous 状态 × 焦点区间），例式用例不足；滞回一律写成「中线模糊带内保持」，禁止写成半平面。②要求「和某处看起来一样」的颜色/尺寸，取值必须**测量真实渲染**（离屏渲染采样）并用像素比对测试锁住，禁止凭 UI token 或手调值交付。③写新测试前先检查是否与被测函数自身的不变量冲突——已有绿测试可能正在守护一个 bug。④放大镜类浮层的「离开焦点」须断言**圆心距 ≥ 半径 + 被遮物半径 + 间隙**（或等价边隙），禁止只断言象限/角落不同——象限对了仍可能边贴边。
- **已应用至**：`.cursor/rules/20-swiftui-developer.mdc` § 经验教训 / FL-028（2026-07-28；v0.8 补圆心距断言）

## FL-029b
> 编号说明：`FL-029` 已被 `00-orchestrator.mdc` 占用（`try?` 吞解码错误），本条另编 `029b` 以免撞号。

- **任务**：问题集合 v36 W4b — 把仓库 `backend/` 部署到 `106.54.3.210`（AI 直接经 root SSH 执行）。
- **现象**：部署后约 12 分钟用户报「现在用苹果 id 登陆不了」。部署前可登录。
- **严重程度**：**P0（线上回归，由本次操作直接造成）**——登录是同步链路总入口，挂了则 v36 全部功能不可用。
- **根因**：✅ 已定位。`rsync -av --delete src/` 用**仓库版本**覆盖了服务器版本，而两者在 `auth.js` 上早已分叉：
  - 服务器实际运行：`audience: "com.xinkuan.qiuji"`（**正确**，等于真实 Bundle ID；系某次直接改服务器文件所致，未回写仓库）。
  - 仓库 `backend/src/routes/auth.js`：`audience: "com.qiuji.app"`（**错误**，从 2026-03-29 建库起从未改过；`git log -S` 证实零次修改）。
  - ⇒ 部署即把线上正确值替换成仓库错误值，`appleSignIn.verifyIdToken` 抛 `jwt audience invalid. expected: com.qiuji.app`。
  - **证据链**：部署前的备份 `/root/qiuji-backend-backup-20260812-094734.tar.gz` 内 `auth.js:17` 为 `com.xinkuan.qiuji`；4 月 error.log 里那条 `audience invalid` 是仓库值曾短暂上线过的残留。
- **本可拦住却没拦住的三点**：
  1. 部署前**只 diff 了「服务器有没有新功能」（by-client 路由、9 字段），没有反向 diff「服务器有没有仓库缺失的修改」**。`--delete` 是单向覆盖，反向差异必须先看。
  2. 服务器上 `/opt/qiuji-backend` **不是 git 仓库**，手改无版本记录、无告警，分叉可以无限期潜伏。
  3. 部署后自检覆盖了 W1/W2/W3 三条链路，**唯独没测登录**——因为自检用的是服务端直签 token，恰好绕过了 `login-apple`。「用直签 token 绕过认证」既是当时的便利，也正是漏检的原因。
- **解决**：✅ 已修复（2026-08-12）。`audience` 改为 `config.appleBundleId`（`APPLE_BUNDLE_ID` env 可覆盖，默认 `com.xinkuan.qiuji`），仓库即真源；`.env.example` 登记该键并注明必须等于 `PRODUCT_BUNDLE_IDENTIFIER`。已部署并实测生效值 = `com.xinkuan.qiuji`，`pm2` online。
- **日期**：2026-08-12
- **规则改进建议**：
  ① **`rsync --delete` 类单向部署前，必须先做反向 diff**（`rsync -n --delete` 或先把远端拉下来 `diff -r`），确认服务器上没有仓库缺失的修改；发现分叉先回流进仓库再部署，⛔ 禁止「我方较新」的默认假设。
  ② **非 git 管理的部署目录视为高危**：分叉不可见。后续应把 `/opt/qiuji-backend` 纳入 git 或改为从仓库 checkout 部署。
  ③ **部署自检必须覆盖认证入口**，且⛔ 不得用绕过认证的手段（直签 token）代替——被绕过的那一段恰恰是最容易漏检的。
  ④ **配置中的外部标识符（Bundle ID / audience / redirect URI 等）禁止写死臆想值**，一律走 env + 注明其真源字段位置；本例中 `com.qiuji.app` 是凭空臆想的产物，真实值从建库第一天起就是 `com.xinkuan.qiuji`。
- **已应用至**：⏳ 待回写（建议目标：`.cursor/rules/30-data-engineer.mdc` 或新增 `60-devops-release.mdc` § 经验教训）

## FL-030
- **任务**：排查 FL-029b（Apple 登录不可用）时**顺带发现**的既有缺陷，与本次部署无关。
- **现象**：`QiuJi.entitlements` 声明了 `com.apple.developer.applesignin`，但该文件**从未被接到 target 上**——`CODE_SIGN_ENTITLEMENTS` 在 `project.yml` 与 `project.pbxproj` 中均不存在。无此 entitlement 时 `ASAuthorizationController` 直接失败，客户端走 `didCompleteWithError` 抛「Apple 登录失败，请重试」。
- **严重程度**：P0（Apple 登录为唯一登录方式），**潜伏近 4 个月未被发现**。
- **根因**：✅ 已定位，**与 FL-029b 同构**——手改生成物、未回写真源：
  - `b52dc6f`（2026-04-10「fix: resolve 3 issues from TP-P2 manual testing」）**直接在 pbxproj 里**加了 `CODE_SIGN_ENTITLEMENTS`（Debug/Release 两处），未同步 `project.yml`。
  - `fca79ff`（2026-04-17「feat: add P9 aiming training expansion」）某次 `xcodegen generate` 重新生成 pbxproj，**把这两行冲掉**。
  - `git log -S'entitlements' -- project.yml` **零结果**，证实真源里从来就没有过。
  - pbxproj 是 XcodeGen 的**生成物**，手改必被覆盖——这与「手改服务器部署目录必被 rsync 覆盖」是同一个错误的两种形态。
- **旁证（时间线自洽）**：后端 `users` 集合里唯一一条真 Apple 用户创建于 2026-04-09、末次更新 2026-04-12，**恰好落在 entitlement 存在的窗口内**（4/10 提交 ~ 4/17 冲掉）；此后再无新用户。
- **解决**：✅ 已修复（2026-08-12）。`CODE_SIGN_ENTITLEMENTS: QiuJi/QiuJi.entitlements` 写入 `project.yml` 的 QiuJi target settings（附注释说明为何必须写在真源），`make xcodegen` 重生成。**证据**：pbxproj 内该键出现 2 次（Debug + Release）；`make build` **BUILD SUCCEEDED**；构建产物 `球迹.app-Simulated.xcent` 实测含 `"com.apple.developer.applesignin" => ["Default"]`（此前该键不存在）。
  - ⚠️ 排查中一次自身误判：首次 `find build -name "球迹.app"` 命中的是 `build/Build/`（**2026-04-05 的陈旧遗留目录**），其 xcent 无 applesignin，一度误判为修复无效。真产物在 `build/DerivedData/Build/Products/`（Makefile `DERIVED_DATA` 指向此处）。教训：验证构建产物前先核对时间戳与 Makefile 的输出路径，⛔ 别拿 `find` 的第一个命中当结论。
- **顺带修正**：本次重生成还把 `QiuJiTests/TutorialFiguresBundleTests.swift` 补进了 pbxproj——该文件已被 git 跟踪，但上次提交的 pbxproj 是**未重跑 xcodegen 的过时生成物**，测试实际未进 target。
- **日期**：2026-08-12
- **规则改进建议**：
  ① ⛔ **禁止手改 `project.pbxproj`**（含在 Xcode UI 里加 capability / 拖文件）。任何 target 配置一律改 `project.yml` 后 `make xcodegen`；已手改的必须当轮回写真源。
  ② **提交 pbxproj 前先跑一次 `make xcodegen`**，确保提交的是最新生成物而非过时副本（本次即抓到一处）。
  ③ **entitlement / capability 类配置需有构建产物级断言**：仅检查 `.entitlements` 文件存在是无效的（本例文件一直在，只是没接上），须验 `*.xcent` 实际内容。建议接入 `make verify-gate`。
- **已应用至**：⏳ 待回写（建议目标：`.cursor/rules/10-ios-architect.mdc` 或 `60-devops-release.mdc` § 经验教训）

## FL-031
- **任务**：问题集合 v50 W1 多设备矩阵，A5（iPad mini 第 6 代 / iOS 17.0）进入 2D 角度训练。
- **现象**：A3（iPhone 17 Pro / iOS 26.2）长期正常，但 A5 每次进入球桌后 App 均以 `EXC_BAD_ACCESS` 退出；崩溃栈落在 SceneKit renderer 的 `C3DMeshElementGetType`，早期另一次落在运行中修改 `SCNMaterial` 的 `_setupMaterialProperty`。
- **严重程度**：P1（最低 Runtime 的核心训练场景稳定必崩）。
- **根因**：✅ 已定位。`TaiQiuZhuo.usdz` 的 `Plane_001` 含 4 个**恰好 256 顶点**的面（face indices 111157 / 124732 / 138307 / 151882）。iOS 17 SceneKit 把 256 边面解释为无效 edge count，日志出现 `Invalid polygon edge count (0)` 与 null `renderableElement`，随后渲染线程解引用崩溃；iOS 26 容忍了同一资产，因此单一最新设备测试未暴露。运行中切换袋口高亮材质和 SCNView 提前接入半成品 scene 又放大了竞态风险。
- **解决**：✅ 已修复（2026-09-02）。新增 `scripts/repair_usdz_polygon_limit.py`，用 Apple USD 工具链把所有 ≥256 顶点面拆为 `<256` 的合法面，同时同步 remap face-varying normals、UV 与 GeomSubset face indices，重打包并替换 `QiuJi/Resources/TaiQiuZhuo.usdz`；修复后 `Plane_001` 为 167,955 面、max face=255、0 个超限面，`usdchecker` 通过。袋口材质改为 renderer 接管前一次性配置，交互仅切 `node.isHidden`；`SceneAimingView` 在 scene 完成装载后才创建 `SCNView`。
- **验证**：`PocketMarkerHighlightTests` 2/0（含最低 Runtime 的 `SCNRenderer` 真正渲染一帧）；A5 Light `DeviceMatrixUITests` 3/0、3 张截图图像门禁通过；A3 Light 同套回归 3/0；A5 相同源码指纹 `--resume` 1.7 秒复用已验证结果。证据位于 `build/v50/matrix/ios-17.0/A5-iPad-mini-6th-generation/light/standard/contract/` 与 `build/v50/matrix/ios-26.2/A3-iPhone-17-Pro/light/standard/contract/`。
- **日期**：2026-09-02
- **规则改进建议**：① USDZ 门禁必须遍历所有 Mesh 并拒绝 max face vertices ≥256；② `usdchecker` 不能替代最低 Runtime 的真实 `SCNRenderer` 单帧渲染；③ SceneKit live scene 上避免高频改材质对象，优先预建材质后切节点状态；④ 最新 Runtime 通过不得外推最低 Runtime。
- **已应用至**：`.cursor/rules/20-swiftui-developer.mdc` § FL-023（2026-09-02）。

## FL-032
- **任务**：问题集合 v50 W7，最低 Runtime 完整安全单测与 SwiftData V2→V3 迁移复验。
- **现象**：iOS 17 上旧版自定义计划迁移后，部分多球形动作的原总组数被直接当成新版“每球形轮数”，训练剂量被放大；依赖当前 Bundle 推导旧数据含义时还会因测试/迁移进程拿不到历史内容而回退为 1。
- **严重程度**：P1（升级后用户自定义训练剂量会被静默改写，属于持久数据语义损坏）。
- **根因**：✅ 已定位。V2→V3 自定义 migration callback 同时依赖当前 `DrillContentService` Bundle 内容并在迁移阶段直接写目标对象；历史数据解释随 App 内容版本漂移，且 iOS 17 的自定义迁移阶段写入不稳定。
- **解决**：✅ 已修复（2026-09-02）。`roundsPerFormation` 使用 `@Attribute(originalName: "sets")` 走轻量字段迁移；V2→V3 改为 lightweight；打开持久 store 前通过 SQLite schema 判断是否仍是旧列，打开成功后再在正常 `ModelContext` 中按不可变 v31 球形数快照归一化。快照覆盖 19 个多球形动作并保留已下架 c006，迁移不再读取 Bundle。
- **验证**：新增“formation count snapshot 不依赖当前 Bundle”守卫；A1/iOS 17 与 A3/iOS 26.2 的 migration 聚焦回归通过，随后两套 Runtime 的 152 类安全单测分片全部零退出。首轮失败保存在 `build/v50/diagnostics/w7-safe-unit-initial/`，最终证据在 `build/v50/matrix/.../safe-unit-{1,2,3,4}/`。
- **日期**：2026-09-02
- **规则改进建议**：版本迁移解释旧数据时禁止读取会随版本变化的 Bundle 内容；优先使用字段原名轻量迁移、不可变历史快照与 store 结构探测，并把归一化放在正常打开后的 ModelContext 中执行。
- **已应用至**：`.cursor/skills/simulator-matrix-qa/SKILL.md`（2026-09-02）。

## FL-033
- **任务**：问题集合 v50 W7，iOS 17 安全单测对训练保存、历史 DTO 与下行恢复链路扩面。
- **现象**：iOS 26 既有测试长期通过；iOS 17 在保存训练、读取未托管历史关系以及恢复含 DrillEntry/DrillSet 的远端记录时稳定卡住，约 20 秒后测试宿主以 `signal trap` 重启。分片与聚焦测试仍可复现，排除单纯长套件噪声。
- **严重程度**：P1（最低支持系统上训练保存/恢复可能挂起或崩溃，核心记录链路不可依赖）。
- **根因**：✅ 已定位。生产保存与恢复代码、以及部分测试夹具，均先把未托管的 `TrainingSession → DrillEntry → DrillSet` 拼成关系树，再只插入根对象；iOS 26 容忍该隐式级联，iOS 17 的 SwiftData 在部分关系遍历/持久化路径会 trap。测试中同时保留多个内存容器还会产生 model configuration 不兼容。
- **解决**：✅ 已修复（2026-09-02）。`ActiveTrainingViewModel.saveTraining` 与 `SyncRestoreService` 先把每个节点插入同一 `ModelContext`，再设置 inverse 关系；DTO/History/Restore 测试夹具采用同一路径，远端源数据在同一 context 完成实体→DTO 后显式清理，不再并存第二个容器。删除仓储继续显式按 DrillSet→DrillEntry→TrainingSession 删除，规避 iOS 17 cascade 残留。
- **验证**：A1/iOS 17 `w7-active-training`、`w7-history-data`（35/35）、`w7-restore-sync`（11/11）、SwiftData model 与 local repository 聚焦测试均通过；最终 A1/A3 的 152 类安全分片全绿。原始 trap 与 xcresult 保存在 `build/v50/diagnostics/w7-safe-unit-final/`。
- **日期**：2026-09-02
- **规则改进建议**：最低 Runtime 必须单独验证 SwiftData 关系写入、迁移与删除；不要以最新 Runtime 对未托管关系图的宽容行为外推最低线，测试夹具也必须遵守生产对象生命周期。
- **已应用至**：`.cursor/skills/simulator-matrix-qa/SKILL.md`（2026-09-02）。

## FL-034
- **任务**：问题集合 v50 W7/W8，A1–A8 同名 66 页截图的跨设备视觉比较。
- **现象**：A1/A3 的 `00-launch`、训练首页与统计页继承了模拟器以前留下的激活计划和训练记录，A2 却是空数据；三台都能生成 66 张 PNG，XCTest、manifest、尺寸和解码门禁仍全部通过。同一 `standard` 分组实际混入不同产品状态，数量门禁形成假绿。
- **严重程度**：P1（测试可靠性；会让跨尺寸视觉结论失去共同基线，但不是生产 App 在真实用户数据下的功能缺陷）。
- **根因**：✅ 已定位。`testDesignerPageDump` 只固定 Pro/语言并清空截图目录，仍使用各模拟器的磁盘 SwiftData；巡游内部为 SceneKit/球理稳定性做的多次软重启也只保留 `-forcePremium`，没有固定数据 fixture。截图完整性门禁只能检查文件名和图像健康，无法判断同名页面是否处于同一数据状态。
- **解决**：✅ 已修复（2026-09-02）。设计巡游启用 `usesDeterministicInMemoryStore`，经统一 `launchPremium()` 在首启及所有软重启持续传入 `-v50.inMemoryStore`；其他持久化测试和生产启动仍使用磁盘容器。联系表审查新增“跨设备同名页状态语义横向比较”，并回写 `simulator-matrix-qa` 技能。
- **验证**：最终源码指纹 `58881e93ff31c40c63cbbee26ae2e9e64c9d5efe76a940b2660a14e5beb97a8f` 下，A1–A8 × Light/Dark 16/16 个巡游均为 66/66，合计 1,056/1,056；`00-launch` 均为“未激活计划”基线、历史页均为空数据，代表球桌的轨迹/网格偏好一致。16/16 张最终联系表逐页横向审查未再出现状态漂移。
- **日期**：2026-09-02
- **规则改进建议**：跨设备视觉回归必须同时固定数据库与可见偏好；所有软重启继承同一 fixture。manifest/哈希/解码只证明“图片存在且可读”，联系表还必须比较同名页面的数据状态语义。
- **已应用至**：✅ `.cursor/skills/simulator-matrix-qa/SKILL.md`（2026-09-02）。

## FL-035
- **任务**：问题集合 v53 W7，账号资料跨端契约完成审计。
- **现象**：iOS 昵称校验允许 1–40 字符而服务端只接受 1–20；iOS 球龄写入 `oneToThree/threeToFive/fivePlus`，服务端却只接受 `oneTo3/threeTo5/moreThan5`。前者让 21–40 字符昵称产生客户端可提交、服务端必拒绝，后者让三个常用球龄选项更新失败，并使已写入旧值在恢复时回落默认值。
- **严重程度**：P0（用户资料无法可靠写入和恢复，直接违反本轮“真实资料而非假成功”目标）。
- **根因**：✅ 已定位。客户端和服务端分别维护字符串枚举与长度范围，初始定向测试只各测本端合法/非法，没有用同一组 canonical fixture 做双端闭环。
- **解决**：✅ 已修复（2026-09-03）。昵称统一为 1–20 字符；球龄统一使用 iOS/DTO 既有 canonical 值，服务端 serializer 继续兼容三个早期旧别名，避免已有数据恢复失真。
- **验证**：backend 8/8、v53 iOS 定向单测 37/37、P8 Profile/Settings UI 17/17；新增 20/21 字符边界、canonical 写入、旧别名归一化与登录资料恢复用例。
- **日期**：2026-09-03
- **规则改进建议**：共享 DTO 的字符串枚举和长度边界必须以一组 canonical fixture 同时驱动两端测试；单端“合法值通过”不能替代跨端契约验证。
- **已应用至**：`问题集合_v53.md` P53-22/P53-23、W0/W7 与 v53.3 执行证据。

## FL-036
- **任务**：问题集合 v53 W7，头像与账号注销隐私一致性复审。
- **现象**：`DELETE /user/account` 删除用户、训练记录和角度测试后直接返回“账号及所有数据已删除”，但 `AVATAR_STORAGE_DIR` 中的头像文件仍保留。
- **严重程度**：P0（可关联账号的用户图片在注销后成为孤儿文件，产品文案与实际删除范围不一致）。
- **根因**：✅ 已定位。头像是在 v53 新增的文件存储面，而既有注销路由只枚举 Mongo 模型；删除清单没有随新增数据面同步扩展，也没有针对文件存储失败设计可重试顺序。
- **解决**：✅ 已修复（2026-09-03）。新增 `accountDeletion` 服务：先读取用户头像 revision 并删除对应文件，成功后再并行删除训练、角度和用户记录；头像存储失败时保留账号/revision，使后续重试仍能定位文件。
- **验证**：backend 13/13；新增正常删除顺序与头像存储失败时数据库零删除两项测试。
- **日期**：2026-09-03
- **规则改进建议**：新增任何账号关联存储面时，必须同步更新注销数据面清单、隐私政策和删除失败重试测试；接口成功文案不得超出实际删除集合。
- **已应用至**：`问题集合_v53.md` P53-25、W0/W7 与 v53.5 执行证据。

## FL-037
- **任务**：问题集合 v53 W7，客户端注销与跨账号异步状态完成审计。
- **现象**：云端注销成功后，iOS 仍保留账号昵称/偏好和多个头像 revision 缓存；若随后 account→guest 本地迁移失败，界面会继续停在已被服务端删除的登录态。与此同时，账号 A 的迟到资料/头像响应及头像请求 `defer` 可在已切换到 B 后改写 B 的显示或 loading phase；“清除所有缓存”也没有覆盖头像 JPEG。
- **严重程度**：P0（账号删除真实性、数据可恢复性与 A/B 隔离）；缓存按钮漏清本身为 P2。
- **根因**：✅ 已定位。删号流程把服务端删除、本地 owner 迁移、账号展示缓存清理绑在一个不可补偿的 `do/catch` 中；资料/头像异步写回只校验请求发起身份，头像 store 又以全局 phase 和非版本化回滚收尾；自建文件缓存未登记到 Settings 缓存边界。
- **解决**：✅ 已修复（2026-09-03）。删号后清账号级 UserDefaults 与全部头像 revision；服务端成功后先落持久补偿标记，本地迁移失败也清会话，并在下次 `AccountDataCoordinator.configure` 幂等重试 account→guest，同时用删除专用策略丢弃旧 account 同步队列；认证资料写回核对当前 user id；头像 load/upload/delete 使用 operation generation，旧请求不能覆盖新图、错误或 phase；Settings 缓存体积与清理均纳入头像目录。
- **验证**：v53 iOS 专项 43/43；其中新增删号资料缓存、全 revision 头像缓存、启动补偿迁移及旧队列丢弃、A 迟到头像响应不覆盖 B 且不提前结束 B loading 等回归。P8 Profile/Settings UI 17/17；标准 Debug build、PrivacyInfo/Info.plist lint 与 v47 route/write-surface 129 门禁通过。
- **日期**：2026-09-03
- **规则改进建议**：账号删除应按“不可逆远端提交 + 可恢复本地补偿”设计 saga；任何共享异步 UI store 都必须以当前 owner 和 operation generation 双重校验写回，新增缓存目录时同步更新清理入口与写盘台账。
- **已应用至**：`问题集合_v53.md` P53-26–P53-29、W3/W4/W7 与 v53.6 执行证据；`docs/design/v47/write-surface-audit.md`。

## FL-038
- **任务**：问题集合 v51 W5，最终 Light/Dark 全页矩阵与长时间并发证据收口。
- **现象**：首轮目录名和 `simctl` 回读均为 Light，但代表截图实际仍是 Dark；长矩阵期间其他在途工作修改源码后，已有绿单元仍留在当前叶子；两个 runner 并发更新全局摘要时还可能互相覆盖。设备同时 Boot 过多时另出现 AX 空树、tap 未投递或 App 被系统清退。
- **严重程度**：P1（测试可靠性；会让错误外观或陈旧源码证据被当成最终绿，但不是生产布局本身的新缺陷）。
- **根因**：App 的持久化 `appearanceMode` 优先于系统外观，测试只设置/回读 `simctl` 而未控制 App 偏好；源码指纹未包含 suite 的 selector 文件，旧叶子默认被删除重建；全局 `summary.json` 为无锁读改写。资源侧则把多个高分辨率 Simulator 与 XCUITest Runner 同时留在 Booted 状态。
- **解决**：✅ 已修复（2026-09-04）。全巡游首启与软重启统一传 `-v51.followSystemAppearance`，由 `RootView` 返回 `nil` 直接跟随系统；最终八台首页做 Light/Dark 灰度交叉验证。矩阵指纹纳入 selector 文件；同叶子旧证据移动至 `build/v51/matrix/failures/`；总摘要加 `flock` 并从有效叶子重建。最终执行保持最多两台 Booted、每设备单 worker；原失败保留后同设备同外观复跑。
- **验证**：最终指纹 `b504b985de5f44161d85872c75866f793637f406a68803be807d4d7c71b24406` 下，A 级 16/16、1,056/1,056；B 级 12/12、36/36；聚焦 Light/Dark 16/16、AX5 4/4。八台 `01-training-home` 的 Light 灰度均值 178.68–238.07，Dark 为 16.76–43.43；双 Runtime 安全单测 2,270 项失败 0。
- **日期**：2026-09-04
- **规则改进建议**：系统状态必须同时验证“设置回读”和“最终渲染”；矩阵 resume 只复用完全相同的源码+测试范围指纹；并发摘要用锁，历史失败用归档；资源异常先降低 Booted 数量再判断产品。
- **已应用至**：✅ `.cursor/skills/simulator-matrix-qa/SKILL.md`、`scripts/run_simulator_matrix.py`、`QiuJiUITests/ScreenshotTourUITests.swift`、`QiuJi/App/RootView.swift`（2026-09-04）。

## FL-040
- **任务**：问题集合 v57 W2 — 标准手机矩阵证据隔离。
- **现象**：标准手机浅色 6 项中 1 项失败；动作选择页已出现且按钮存在，点击前面板被关闭，随后找不到动作按钮。
- **根因/边界**：同一时段主控用 Computer Use 尝试切换到空闲 iPad；Simulator 前台却被 Xcode 切换到手机，随后还发送了 Escape 和窗口快捷键。录像证明面板消失，AX 树仍为正常空训练页。共享焦点干扰是强嫌疑，尚未做事件级因果复现，不能称为已确定的产品缺陷。
- **解决**：停止所有 Simulator UI 手动操作，关闭补验 iPad；相同源码下原失败测试隔离复跑通过（1 项、0 失败、56.813 秒、exit 0，`output/v57/W2/phone-free-isolated.log`）。完整标准手机单元及其后矩阵继续复验，未加 sleep/重试或改生产逻辑。
- **证据**：`output/v57/W2/matrix/ios26-phone-light` 保留命令、原失败、AX 树与 `failure-strip.jpg`；复验输出单列，不覆盖原运行。
- **日期**：2026-09-05
- **回写目标**：`.cursor/rules/55-test-engineer.mdc` §经验教训 / Changelog。
- **已应用至**：✅ `.cursor/rules/55-test-engineer.mdc` v0.5 与 UI 规格 Changelog。

## FL-039
- **任务**：问题集合 v57 W2 — iPad 自由训练动作选择。
- **现象**：iPad 的动作选择行点击中间留白时不切换选择，完成按钮一直无数量；标准手机同一流程通过。
- **严重程度**：P2
- **根因**：`DrillPickerSheet` 使用 `.plain` Button，标签 HStack 的透明 Spacer 未声明矩形命中区。iPad 行为 580pt 宽，中心 x=516pt 落在标题结束 x=453.5pt 右侧的留白；默认命中不覆盖该处。初次测试的宽泛“添加”前缀还可能匹配弹窗外操作，改为明确动作名后仍复现，因而没有把产品缺陷归咎于测试。
- **解决**：在标签完整行上增加 `.contentShape(Rectangle())`，保留行中心点击与选择数量断言。失败 iPad 上“添加→保存→再次开始”和“最小化→恢复原选择”两项均通过，日志 `output/v57/W2/ipad-picker-fix.log`；相邻尺寸与完整矩阵正在复验。
- **证据**：`output/v57/W2/matrix/ios26-ipad-light-r2` 的 AX 树/录像；`output/v57/W2/ipad-picker-before.png`；修复后 8 张流程图在 `output/v57/W2/ipad-picker-fix/attachments`。
- **日期**：2026-09-05
- **回写目标**：`.cursor/rules/20-swiftui-developer.mdc` §经验教训 / Changelog。
- **已应用至**：✅ `.cursor/rules/20-swiftui-developer.mdc` v1.7、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog（2026-09-05）。

## FL-041 — 位置测试混入 XCTest 自动揭露滚动
- **任务**：v57 W2 低位筛选补验。
- **现象**：SE 初始官方标题 Y=507pt，切到空模版后 Y=444.5pt，原 ≤2pt 断言失败。
- **根因证据**：点击前截图 83D4DEB1-E10C-42A9-8513-52369E65A343.png 显示“我的模版”被悬浮自由训练按钮遮挡；test.log 9.15s 明确 `Scroll element to visible`，随后才点击。入门/全部均保持原 Y。此失败不能证明内容切换自身漂移。
- **修正**：测试准备阶段先让官方、入门、模版三个完整控件位于悬浮按钮上方，再记录低位锚点。原 ≤2pt 断言及少/多/空/返回步骤均保留。生产源码未改；三尺寸补验正在重新运行。
- **证据**：`output/v57/W2/matrix/ios26-se-light-supplement` 原失败完整保留；复跑独立目录 r2。
- **日期**：2026-09-05
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` v0.6 位置测试起点检查与 UI 规格 Changelog。

## FL-042 — 测试根页不一定存在 NavigationBar
- **任务**：v57 W3 首轮导航测试。
- **根因/证据**：深链 PlanDetail 是 NavigationStack 根页，无导航标题/返回项；reveal helper 无条件取 navigationBars.firstMatch.frame，两个测试在点击前即快照查询失败。`output/v57/W3/matrix/phone-light-first/test.log` 保留原失败，未对产品导航作推断。
- **修正**：先判断 bar.exists，存在时用其下缘，否则用 window.minY；仍检查目标 isHittable/底部 CTA 边界，原返回 Y 与折叠断言不变。复跑待验证。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` v0.7 与 UI 规格 Changelog（2026-09-05）。

- **FL-042 同批补充**：完整五方法首轮 4/5 通过，锁态启动检查错误地只查普通 CTA，未进入动作详情；实际 Pro 计划为“解锁此计划”。测试改为等待日序内容，并按真实 CTA 分支测量底部边界。原四条通过结果和锁态失败保留于 phone-light-full，完整复跑另存 phone-light-full-r2。原权限与返回断言未删减。

## FL-043 — XCTest 环境变量前缀导致深色取证误标
- **任务**：v57 W3 导航矩阵。
- **根因**：新测试只读 TEST_RUNNER_V54_APPEARANCE；Xcode 注入测试进程时使用去前缀 V54_APPEARANCE，因此 dark 运行仍传 -v54.forceLight。旧 W2 helper 已兼容两名，新 helper 未复用这一约定。
- **证据**：phone-dark 5/5 行为测试通过，但 14 张实际截图均为浅色；左侧空白边缘灰度均值 243。图片视觉核对发现后，停止后续调度，让当前 AX5 子测试正常结束，再终止暂停的驱动（exit 143），未打断 XCTest 或改产品。
- **修正**：读取 V54_APPEARANCE 并兼容 TEST_RUNNER 前缀；图像门禁增加实际背景灰度的外观检查。旧错误深色目录在新增检查下 14/14 明确失败，保留原绿色图像门禁为 image-gate-before-appearance-check.json，证明新检查会抓出原失误。
- **状态**：七单元同源码矩阵重跑待验收，不将旧 phone-dark 计为深色通过。
- **已应用至**：.cursor/rules/55-test-engineer.mdc v0.8、UI 规格 Changelog、review_navigation.py（2026-09-05）。

## FL-039 补充 — W3 阶段标题宽屏留白命中（2026-09-05）

W3 ipad-light 五项回归中四项通过，阶段折叠在首次行中心点击后仍为已展开。原日志、点击事件、截图保留于 output/v57/W3/matrix/ipad-light。chapterHeader 含 Spacer，标签未声明完整 contentShape，iPad 行中心为透明留白；与 FL-039 同类。已在 Button 标签完整 chapterHeader 上声明 Rectangle 命中区，保持原中心点击和折叠断言不变。待 iPad 原失败及相邻尺寸复验。已应用至既有 .cursor/rules/20-swiftui-developer.mdc § FL-039 规则；本次是该规则补充实例。

## FL-044 — SwiftUI 测试宿主的容器生命周期
- **任务**：v57 W4，保存条目刷新 UI。
- **证据**：se-light-first 原日志/诊断保留；StandardOutputAndStandardError-com.xinkuan.qiuji.txt 明确 SwiftData BackingData fatal：model instance was destroyed by calling ModelContext.reset。菜单和加入今日安排2项通过，首次保存entry时退出。
- **根因**：DEBUG宿主以普通let创建ModelContainer，视图重新构造可换容器，而@State session保留旧容器模型，旧context释放后对象不可用。不是计数算法异常。
- **修正**：容器改为@State绑定宿主身份，与session同生命周期；保留真实SwiftData保存删除、原0→1→2→1→0断言。复跑待验证。
- **已应用至**：.cursor/rules/55-test-engineer.mdc v0.9 与UI规格Changelog（2026-09-05）。

## FL-045 — 元数据增高压缩网格卡标题
- **任务**：v57 W4，类型与次数同行。
- **证据**：31单测通过，但render-contact.jpg小屏有次数卡的同一动作标题被压成一行省略，0次卡仍为两行；不能仅据单测绿交付。
- **根因假设**：新增胶囊提高meta固有高度，网格对卡片的纵向提议压缩标题；titleMinHeight只保留框高，没有要求完整卡片采用固有纵向尺寸。
- **修正**：仅BTDrillGridCard声明fixedSize(horizontal:false,vertical:true)，保持实际列宽、两行标题约束及其他卡片不变；待同一12图渲染和真实界面复验确认假设。
- **已应用至**：.cursor/rules/20-swiftui-developer.mdc v1.9 与UI规格Changelog（2026-09-05）。

## FL-046 — 旧球库测试未声明付费页面的会员前置
- v57 W5改前取证复用W4_BallPaletteUITests，拍照建球形现为Pro入口，旧测试未forcePremium。AX树明确位于“解锁球迹 Pro”，随后找不到paletteBall__1，不能解释为球库故障。
- 修正：仅提球测试增加既有-forcePremium与隔离内存store参数；产品权限未改。原日志/AX/截图保留output/v57/W5/extraction-before-failure-*，复跑独立r2。
- 已应用至：.cursor/rules/55-test-engineer.mdc §FL-046；UI规格Changelog（2026-09-05）。

## FL-047 — 为收紧球库放大球体并增高底栏，造成主次比例失衡
- **用户反馈**：球库占比过大，球桌占比明显不对（2026-09-05）。
- **原因**：将“球更集中”实施为40pt视觉球/44pt槽，并在提球窄屏增加横排操作行；只验证间隙、命中和可见性，未守住球桌主要面积和球库辅助占比。
- **处置**：撤回6个视觉/布局测试文件到W4最终指纹，保留被否决补丁/截图/测试事实于output/v57/W5/rejected-density；旧通过不得用于R07验收。恢复后重新分析；当前未称修复完成。
- **已应用至**：.cursor/rules/20-swiftui-developer.mdc §FL-047、UI规格Changelog；用户修正已进入问题集合_v57.md R07。

## FL-048 — 虚拟账号界面测试触发真实云同步并被401退出

- **任务**：v57 W6，内存空库的Pro账号卡测试。
- **证据**：output/v57/W6/profile-r2-process.log，进程41221在21:34:19–20收到401；附件AX显示游客。AuthState虚拟身份完成登录后，AccountDataCoordinator在无游客数据时发起同步，APIClient认证失效通知清除该身份。
- **修正**：APIClient仅DEBUG且显式-v53.authenticatedProfileFixture时抛离线错误；虚拟身份不访问真实服务，正常401/刷新逻辑保留。R3原失败UI通过，截图已目视；真实认证仍由独立测试验收。
- **已应用至**：.cursor/rules/55-test-engineer.mdc §FL-048、UI-IMPLEMENTATION-SPEC Changelog。

## FL-049 — Live Activity 时间文本挤压锁屏其他文字
- **任务**：v57 W7；用户真机指出锁屏进度已变化但其他文字消失。
- **根因**：日期区间 Text 的布局提议与水平 fixedSize 不兼容；仅取消水平 fixedSize 恢复标题/数字后，动态文本仍会占用右侧空间。
- **修复**：普通等宽时间模板决定宽度，动态 Text 置于 overlay；紧凑岛不再固定40pt。新增标题/品牌可见性断言。
- **验证**：system-display-test-r4-raw.log exit0，四张系统截图已目视，锁屏2:49→2:07且动作名/品牌完整，紧凑岛收窄、展开单行。仅此iOS26.2模拟器；真机新版本仍待复测。
- **已应用至**：.cursor/rules/20-swiftui-developer.mdc § FL-049（v2.1）。

## FL-050 — 离屏 SceneKit 投影诊断缺少视口与姿态同步校验
- **任务**：v57 W5 诊断工具；未修改生产相机。
- **原因**：零frame创建的SCNView离屏投影使用1×1视口；变更相机/anchor后未flush时投影缓存仍为旧姿态。仅检查测试exit0会产生错误noFit统计。
- **修正**：非零frame初始化、显式layout、每次姿态及anchor后flush，前后光轴中心断言；r8 1例/36组完成，前轮统计全部撤销。
- **证据**：output/v57/W5/CAMERA-DIAGNOSTIC-REPORT.md；r6中断不算完成。
- **已应用至**：geometry-spatial-reasoning/SKILL.md FL-050。

## FL-051 — 自动取景替换姿态曲线，漏验纵向升降
- **任务**：v57 W5，用户指出默认视角更低、纵向滑动只剩缩放。
- **根因**：framedAimingPose 固定 pitch、radius/height 同比缩放；求解器采用0.30m高度下限，低于既有0.45m瞄准配置。原测试只验横向环绕，未验纵向姿态变化。
- **修正**：用户再次打回额外叠加角度方案，撤销。恢复原22°–45°俯仰曲线与40°–50°FOV；自动取景只在原45°观察端求距离/居中，空间行程按取景结果缩放，最低观察高度沿用1.5m配置。首次/换题落观察端，手动仍沿原曲线升降。
- **证据**：vertical-before-raw.log，新增纵向测试1例1失败，pitch在滑动后仍为-40°；第一次改后3/4单测通过，持续渲染测试未等动画落定失败，且方案已被用户否决；最终 original-curve-tests-raw.log：4单测+1 UI通过（TEST SUCCEEDED）；包含215几何场景、18姿态、原曲线五档对拍、升降往返和生产renderUpdate持续帧保留手动状态。3张场景原图与6张真实训练页图已目视；仅iPhone SE/iOS26模拟器，真机手感待复验。
- **已应用至**：.cursor/skills/geometry-spatial-reasoning/SKILL.md §FL-051；UI规格Changelog。

## 2026-09-06 用户最终裁定：撤销自动取景
- 用户明确要求自动取景也恢复，效果不接受。已撤回DR-092相机方案及FL-051两轮后续方案。
- CameraRig、AngleSceneView恢复HEAD原文；SceneAiming恢复原enterAiming、锚定及键盘结构，保留球库宽度/辅助答题按钮修改。
- 新求解器和专用诊断测试移出编译目录并归档到output/v57/W5/withdrawn-camera；重新生成工程。此前自动取景测试是已撤销方案的历史证据，不代表最终交付。
- 回退验证完成：原相机3项单测通过；最终重新编译并运行3题真实训练页UI通过，6截图已核对。CameraRig/AngleSceneView与修改前HEAD逐字一致，证据camera-rollback-source.json、camera-rollback-tests-raw.log、camera-rollback-final-ui-raw.log。恢复旧视角与键盘覆盖行为，不再保证三目标自动入镜。 不再继续设计新取景方案。


## FL-052 — 心得sheet键盘工具栏缺失
- 证据：output/training-input-flow/ui-raw.log，trainingNote.dismissKeyboard不存在；failure/note-end.png显示正文/键盘已呈现但无收起入口。
- 修复：TrainingNoteView使用焦点控制的safeAreaInset收起区，避免sheet内toolbar未呈现；增加键盘存在和编辑/收起/键盘边界断言。
- 复验：ui-r2与final-se通过；最终增强断言见verified-se-raw.log。后续标准手机结果见REPORT.md。
- 已应用至：.cursor/rules/55-test-engineer.mdc §FL-052、UI规格Changelog。


## FL-053 — UIKit心得字号未遵循页面字体契约

- 首轮SE编号UI断言通过，但截图se/input-drill-note.png显示巨大文字且前两条不在可视区；不能认定视觉通过。
- 根因：新UITextView使用系统preferredFont及自动缩放，模拟器系统AX字体与SwiftUI页面标准字体不同，导致局部字号膨胀。
- 修复：匹配Typography.btCallout/btBody的标准类别16/17pt；增加六行高度上限断言，保留自动增长下限与文本内容断言。恢复共享品牌色收起图标。
- 最终复验：output/numbered-notes/REPORT.md；初版图与日志保留，不作为最终视觉证据。
- 已应用至：.cursor/rules/55-test-engineer.mdc §FL-053、UI规格DR-102。

### FL-053 用户纠正与环境核验
用户指出小屏放大可能为模拟器设置残留。实测simctl ui 030E0CC1-AF30-400B-940B-0C6231E5753D content_size为accessibility-extra-extra-extra-large；17Pro为large。此前未先核验/恢复普通小屏环境是执行遗漏，不应把巨字图当成正常小屏缺陷。已将普通SE恢复large并读回确认；专用AX模拟器未改。UIKit与现有固定字号Token对齐属于组件一致性，不等同于必须通过代码修正模拟器设置。最终普通小屏证据应使用恢复large后的新轮次。


## FL-054 — 动作行功能通过但视觉退化仍被接受
- **任务**：DR-109/DR-110 今日安排与计划动作行，P2，视觉返工中。
- **现象**：左侧44pt空占位挤压正文；剂量拆为多行、行高膨胀，整体留白和阅读节奏退化。执行者看到截图后仍以内容完整和导航通过接受布局，用户再次指出。
- **根因**：将视觉审查降为可见性检查，没有独立评估整页密度与图文比例；没有落实实施到UI Reviewer的自动切换。
- **规则修复**：20-swiftui-developer新增功能后的视觉门禁、原图检查及否决项；57-ui-reviewer补自动触发。不能以新增规则代替当前UI返工。
- **状态**：规则已补；页面视觉未通过，尚未完成重新设计及截图验收。证据：用户本会话截图及output/drill-layout-final/se-attachments/。
- **日期**：2026-09-06

FL-054补充（2026-09-06）：用户指出流程表述漏掉正常测试，已显式恢复构建/静态检查/按风险选择的功能与边界回归，视觉作为补充门禁；修复后复跑受影响测试和截图，避免过度转向只看UI。

FL-054再次返工：首轮把剂量移到图片下方，用户指出错行，撤回视觉通过判断。最终修复改为图片列与文字列明确分离，名称/剂量共用左对齐线；证据改用output/drill-layout-aligned/，前两版保留为失败记录。

FL-054最终局部复验：图片列/文字列重排后，SE深色3项和17Pro浅色4项UI通过；关键原图已核对名称/剂量同列及箭头居中，见output/drill-layout-aligned/REPORT.md。先前失败结论保留，未宣称真机/iPad/AX通过。


## FL-055 — 皮革子网格保留整桌缓冲导致 iOS 17 日志洪泛崩溃
- **任务**：v60 W1，2026-09-10。
- **现象**：几何结构测试和部分首帧通过，但连续进入每日清台/打三时于 `__C3DMeshDeindex` → libtrace runtime-issue callback 崩溃。
- **根因**：每个皮革子网格仍引用整桌177346个位置；iOS17逐个报告未被元素引用的顶点，15秒日志26万余行，触发高日志量隔离回调。不是模拟器资源不足，也不能靠禁用诊断解决。
- **解决**：逐独立索引通道压缩到实际使用的属性，逐字节保留每个多边形角点的位置/法线/UV和面序；缓存紧凑几何，实例材质隔离。新增全角点字节守恒与无未使用位置测试，iOS17三个实际页面复验通过。
- **证据**：`output/pocket-leather-integration-20260910/W1/compact-fix/`（最终归档）；首次日志/崩溃另存，未删除失败记录。
- **已应用至**：`.cursor/rules/20-swiftui-developer.mdc` SceneKit兼容性要求。


## FL-056 — 把局部渲染改善误判为参考质量达标（2026-09-11）
- **任务/状态**：v62，用户否决后返工，未解决。
- **失败**：相对原版改善、功能/构建测试通过后，主控给出2/2/2/1/2并结束模拟器目标；用户真机审阅明确指出与Shooterspool仍相差很远。
- **根因**：验收把目标缩窄为相对原版提升；缺少每轮与桌面参考的直接图像差距检查，自评分替代了参考质量证据。
- **处理**：撤回画质达标结论、重开持续目标。每轮保存同镜头/球位/曝光A/B，并同时展示用户参考；不以测试通过、成本小或修掉单个几何缺陷宣布总体视觉达标。拒绝的候选及理由保留。
- **已应用至**：`.cursor/rules/57-ui-reviewer.mdc` §FL-056，以及问题集合v62.3/UI规格/进度/执行记录。

## FL-057 — 接触遮蔽参数超出 iOS 17 模拟器缓冲绑定上限
- **日期/任务**：2026-09-11，v62 S69→S70，兼容修复；整体画质仍返工。
- **症状与证据**：S69 功能、相机隔离和播放测试通过，但实际截图中 TaiNi 整块缺失。日志报告 constant buffers 21 > simulator limit 14，Plane_001 pipeline 编译失败。此前旧系统证据 S19 早于接触遮蔽接入，不能覆盖当前候选。
- **根因/修复**：16 个独立 float4 shader 参数分别占用绑定；S70 用四个 float4x4 按列传递相同数据，方程与资源不变，仅更新变化组。
- **回归**：新增 testCandidateClothRenders 实际渲染固定球位并检测台呢像素。未修生产时为0、断言失败，修复后通过；iOS17实际页面及慢速/多球/落袋原图恢复台呢。证据 output/render-quality-v62/S69-ios17-regression、S70-contact-buffer-pack；日志 S69-cloth-red.log / S70-ios17.log / S70-ios17-ui.log。
- **边界**：仅观察到模拟器限制，不据此断言真机同样失败；像素门禁只证明台呢绘制，不证明画质或60fps。
- **已应用至**：.cursor/rules/55-test-engineer.mdc §FL-057。


## FL-058 — 双球视觉对照二次摆球后未固定母球姿态

- 2026-09-11，S98静态双球遮蔽诊断首轮：scene辅助函数固定姿态后，再次applyBallLayout触发reseatCueBallHome随机朝向，开关组红点不同。审图及时发现，未采用或宣称画质通过。
- 修正：在最终applyBallLayout后调用setCueBallHomeOrientation，再拍完整12图；S98-fixed.log通过，重拍原图已审。首轮保存在S98-ball-occlusion并标INVALID-COMPARISON，不能当同条件证据。
- 后续：视觉fixture必须在最后一次重摆球后固定姿态；不能仅依赖scene创建辅助函数中的固定。生产未改。

## FL-059 — 规划页截图测试停在会员弹窗仍报通过（2026-09-12）

- **来源**：v63 W03 consumers-ui-r1，PlanThree/Snooker两张原图为Pro弹窗，工具结果却通过；属于测试覆盖失败，不能计作台面验收。
- **根因**：旧openCard只验证首页卡片可点，launchClean清除Pro后未注入目标页面所需权限，也没有目标台面断言。
- **处理**：S2布局套件使用既有-forcePremium测试夹具；进入后必须确认table.scene存在且可点、没有解锁Pro弹窗。原失败覆盖证据保留，补测consumers-ui-r2。截图迁移至output并让写盘错误显式失败。
- **规则改进建议**：布局/视觉回归必须核实目标内容，而非只核实入口点击成功；会员入口测试与目标页面布局测试明确分开。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` § FL-059（2026-09-12）。
- **状态**：✅ 测试覆盖缺口修复。consumers-ui-r2两项0失败/TEST SUCCEEDED，打三与防守目标台面原图均已打开确认；不代表规划全流程已验收。

## FL-060 — 球贴纸仅检查正面导致单侧号码遗漏（2026-09-13）

- **用户反馈**：六套设计粗糙，要求改用文生图，贴图不得自带高光，每球两个号码必须位于相对位置。
- **实查**：旧build_ball_stickers.py只在UV中心画一次号码；旧底色无烘焙灯光，但展示预览带灯光，不应与底色混为一谈。旧测试只看正面和切换行为，未覆盖球背面。
- **处理**：保留旧资源/证据；文生图生成数字图稿，Blender投影到归一化球的±Z，修复折叠UV后EMIT-only导出底图；补正反双侧可读性和无烘焙高光检查，重新验收。
- **规则改进建议**：球面贴图必须验证完整旋转与相反面，原始albedo和光照渲染分开展示；功能测试通过不得代替视觉验收。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` §FL-060；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog（2026-09-13）。
- **状态**：🔄 双面号码与集成已修复并验证；照片级视觉仍未达标。

## FL-061 — 球桌White共材质误染台呢置球点（2026-09-13）

- **现象**：深色瞄准点首轮按White材质整体染色，实际训练近景显示台呢上的置球点也变深。
- **根因**：材质名不等同于单一视觉区域；White同时覆盖库边和台内标记。
- **修复**：改色限定于有效X-Z台面外，台内保留原始diffuse；不改几何。
- **证据**：output/table-styles-20260913/contrast/ui-r1；修复后rail-only批次。
- **已应用至**：.cursor/rules/55-test-engineer.mdc § FL-061（2026-09-13）。


## FL-062 — 球杆风格缺少实物分区依据（2026-09-13）

- 用户要求实物分区与更清晰剑纹；曾错误解读为否决主题导致原图未使用，本轮按确认恢复原图。尺寸变化候选已移出App资源，源USDZ未改。
- 重做五小头/五大头的木材、插花、握把、环饰；单独核对剑纹前节，追加用户要求的加密/加深。
- 强制检查点已写入 `.cursor/rules/57-ui-reviewer.mdc` §FL-062；完整处理及验证边界见 `CUE-STYLES-20260913.md` 与 `IMPLEMENTATION-LOG.md` 同号条目。


## FL-063 — 着色器参数未隔离函数声明（2026-09-13）
- 台呢换色参考光照截图出现洋红球，r2测试断言通过但视觉失败，未作为有效预览交付。
- 根因：在含全局函数的Metal surface shader前增加#pragma arguments后，未用#pragma declaration结束参数区；SceneKit把函数内声明误解析为外部参数。
- 修复：按本机Apple SCNShadable.h契约分开参数/函数/主体，新增实际渲染洋红坏色断言；保留r2日志与原图，重新出片。
- 已应用至：.cursor/rules/55-test-engineer.mdc §FL-063；ClothAppearanceTests与UI规格Changelog。

FL-063复验：unit-r3与se-ios17两系统四项材质测试通过；六张图坏色像素均0，标准/SE/iPad实际页面无着色器错误，修复完成。原失败证据保留。

## FL-064 — 外观组合预览近墙遮挡
- 日期：2026-09-13；严重程度P1；位置：设置的球房/球桌/台呢预览。
- 根因：旧无房间预览正交机位加入房间后部分图像平面越过近墙。
- 修复：相机沿原方向移入房间，四角边界已算；最终实际截图待验。见tasks/SETTINGS-APPEARANCE-20260913.md。

FL-064验收补充（2026-09-13）：最终标准/紧凑/iPad三轮UI及原图均通过，近墙遮挡和滚转已消除；状态✅本地修复。证据见tasks/ui-reviews/UR-20260913-settings-appearance.md。

## FL-067 — 自由击球母球进袋后球库不能补回（2026-09-13）
- 严重程度P1；FreePlayView把离场母球与只读目标球同样拦截，规则自由球提示无法执行。
- 候选修复只开放非每日清台离场母球；真实页面击球/回放/切2D补球测试运行中，未验收。
- 已应用至：.cursor/skills/swiftui-design-system/SKILL.md §DR-242；详情IMPLEMENTATION-LOG同号条目。

## FL-068 — 详情首杆解算期间可播放空桌（2026-09-13）
- P1，DrillSceneController.setup把首次摆球推迟到异步解算结束，play却已可调用；实页p1-playing-state原图为空桌，原按钮/HUD测试仍通过。
- 候选修复：立即摆保存球形并建立重播起点，晚到预览只在idle重绘。无挂起即时播放单测通过0.424s，标准实页暂停流程48.786s通过，改后原图已查看有球；SE/iPad未验。
- 已应用至：.cursor/skills/swiftui-design-system/SKILL.md §DR-246/FL-068。

## FL-069 — 收集只看球心导致已接触软袋的球无限下落（2026-09-13）
- c039第4杆完整序列测试发现，未判捕获的object下落至Y=-1033m，触发15s上限，整段导出被拒绝。
- 已定位球体与软袋截面接触而球心在外；DR-253按真实半径圆截面相交修复，3项针对测试通过，完整序列/六袋复验中。
- 已应用至：geometry-spatial-reasoning SKILL §FL-069及table-geometry §DR-253。

FL-069复验：完整8杆实时/编码113.321s、六袋边界与正常入口通过，67.233333s视频成功。✅ 固定无限下落缺陷本地修复；其余v63物理/页面范围保持未完成。

## FL-071 — 默认9球开球失败且3D提示被覆盖（2026-09-13）
实页9球种子17829163102452725902在默认8.0力度出现penetration(0.0011684512086055138)，0.34930834秒终止，单测精确复现。3D普通说明覆盖失败文案的分支已修、状态测试通过；底层开球失败及修后实页截图未闭合。证据与反馈契约见IMPLEMENTATION-LOG DR-284。

FL-071补验：DR-285按球体前缘提前接管，原9球种子已完整停稳且5次交接无超预算重叠；六项回归及当前SE最大字号真实15/9球UI通过。固定缺陷✅本地修复；其他物理与跨平台性能不外推。


## FL-072 — 支架杆末快照与跨线程回调（2026-09-15）
真机连续八杆随机丢失支架球；主线程正常收尾与SceneKit渲染队列同时写库存，fix-r3/r4 .ips确认。自有递归锁与显式杆末提交候选复验中；取消仍回杆前。立即弱引用判空被裸SCNNode对照证明前提过严，修订为主线程有限等待后仍须全释放。见 IMPLEMENTATION-LOG FL-072 与 W16-device-20260914。

FL-072最终定向验收（2026-09-15）：真机fix-r5六项通过，含八杆四档4638帧；optimized-final-r6全部23核心+3UI通过，库存/动作释放也通过。此前竞争与杆末漏球在本轮复验闭合；完整平台/持续性能边界仍见W16-device-20260914。

## FL-073 — 开球进袋球未跨杆保留（2026-09-15）
真实 runner 开球复现，非 recorder 尾段单测：共享入口漏传库存，交付又清空。已修；模拟器 25 项通过、真机三宿主恢复定向测试通过，实际 UI 续验见 `tasks/3d-v63/W17-break-rails-20260915.md`。完整 v63 未完成。

FL-073最终定向复验：真机核心1项14.298s、独立UI1项110.109s通过；初次UI自动化初始化超时单列保留。gate/doc-size/diff通过，手机正常启动。

## FL-074
- **任务**：角度与瞄准竖屏视频
- **现象**：镜头过近、导出未带页面屏幕标注层。
- **根因**：把隐藏操作控件扩大为删教学信息，SCNRenderer遗漏UIKit叠层。
- **状态**：⚠️ 静帧返工中；恢复生产标注并拉远机位，待视觉复核。
- **日期**：2026-09-15
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` § FL-074；详见`IMPLEMENTATION-LOG.md`。

## FL-076 — 动画球的阴影参数晚一帧

- 日期：2026-09-15；用户指出球像跳起。
- 根因：MobileContactOcclusion 在渲染回调中嵌套显式 SCNTransaction，球体动画已进入当前帧，而材质 contactGroup 参数延后生效。模型/阴影参数读回一致仍不能证明GPU实际帧一致。
- 证据：SCNAction 8m/s、120Hz取13帧，最后一帧与相同时间/姿态再次渲染相比，最大通道差184；去掉嵌套事务后 <=3，5项通过，移动/停住原图已核对。flush与调整回调阶段均无效，候选日志保留。
- 修复：保留 didApplyAnimationsAtTime，在现有帧事务中直接更新变化的矩阵；不改球高、物理或回放轨迹。最终两倍平面灯下标准模拟器与iOS17各5项通过；真机最终复验见报告。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-076；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。
- 证据目录：`output/canopy-light-20260915/lag-{red,flush,willrender-r2,no-transaction}.log`，最终 `output/double-table-light-20260915/`。

## FL-077 — 序列视频误用旧离线外观
- 日期：2026-09-16；高级蛇彩15球视频，用户指出背景、灯光未对齐。
- 根因：SequenceVideoExporter显式mobileRendering=false；旧studioLook并非当前App灯光，且未接contactOcclusion渲染委托。
- 处理：暂停黑背景成片；为本视频显式开启App外观（球房、标准桌、绿台呢、当前面灯、接触阴影），重新审静帧再导出；旧封面作废。
- 状态：✅ 本地成片返工完成；最终导出1测0失败，45张MP4抽帧检查通过。见 tasks/ADVANCED-SNAKE-VIDEO-20260916.md。
- 已应用至：.cursor/rules/55-test-engineer.mdc §FL-077。

## FL-078 — 切点辅助线平行参照误读（2026-09-16）
- 现象：将用户要求的切点辅助线画成水平；用户明确纠正为垂直。
- 根因：把“现在的线”误指向水平参考虚线，实际应平行白色竖直瞄准线。
- 修正：固定 x=contactPoint.x，端点 y 与白色瞄准线一致；红点与原水平参考线保持。
- 规则改进建议：同图多条线时，平行关系必须明确参照线的颜色、方向和作用，再用端点向量验证。
- 已应用至：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` §FL-078。

## FL-079 — 把短程滑动减速度当作全程「硬能量界」（2026-09-17）
- 现象：六球 v4 阶段 1 规划器把母球可达距离上限写成 v²/(2a)，a 取实测「自由运动减速度」中位 1.962 m/s²，并在报告中把由此产生的 `beyondEnergyRange`（第 3 段起约 30% 的失败）标为「真硬界」。
- 根因：减速度样本全部来自 <1 m 的刚出手/刚碰撞行程，处于纯滑动相；1.962 = µ_s·g（0.2×9.81）恰好等于滑动摩擦，与滚动相 µ_r·g ≈ 0.098 m/s² 相差 20 倍。滑→滚转换后母球在台面尺度上几乎不受距离限制，「硬界」是对测量口径的误读，不是物理。
- 修正：能量模型改为两相（滑动段按 µ_s 与自旋状态计到滚动速度，随后按 µ_r），并新增长程自由运动探针（多速度、多自旋，测到停或到远端库的实际距离与到达速度）实测校准；删除单一 a 的 ballistic 剪枝。
- 规则改进建议：任何被标为「硬物理界」的剪枝，必须先回答「这个系数对应哪一相、样本行程是否覆盖了目标行程尺度」；实测中位恰等于某一常数（如 µ·g）时应视为该相的信号而非全程有效。
- 已应用至：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` §FL-079（同日）。

## FL-080 — 两杆清台预览机位偏离规范、球杆穿库（2026-09-20）
- 现象：用户指出 r1 的摄像头角度/高度不符合要求、球杆与桌框重合，并要求正常速度。
- 根因：研究预览擅自选用 60° 自动全桌机位及 0.5×；绘制球杆时硬编码 elevationOverride=0，绕开生产 requiredElevation 的库边/球体避让。r1 的物理复验与编码通过不能证明画面符合用户规范。
- 修正：r2 使用已保存模板 30°、距桌心5.10m、离地3.35m、垂直FOV40°，1×，1440×2560/60fps；每杆计算并冻结生产避让仰角，blocked则拒绝导出。先检查两杆瞄准静帧，再验成片。
- 规则改进建议：复用已确认的机位数值与避让入口，禁止为了研究导出强制球杆水平；验收必须包含第二杆近库瞄准帧。
- 状态：r2 静帧及完整导出各1测通过，全片解码/编码抽帧通过，见video-r2/REPORT.md；范围仅研究视频入口，不修改物理引擎。


## FL-081 — 清空桌面未使首碰预览数据失效（2026-09-21）
- 新增缓存生命周期回归发现clearTable只清可见节点，freeAimContact与特写gate保留上一球。
- 修复：空桌刷新首碰覆盖层，一并使contact、几何key、gate失效；不删除失败断言。
- 证据：`build/daily-final-optimization-20260921/`；修复后最终复验见等画质报告。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-081、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。

## FL-082 — 性能夹具对象标识错误与证据层级混用（2026-09-21）
- **任务**：每日清台持续性能v2.1电脑纠偏。
- **现象**：局部阴影SceneKit首轮2测试通过，但实际drawable中只有阴影没有球；此前又把模拟器整场景命令跨度负结果扩大为算法本身无效。
- **根因**：测试使用`showBall(key: "cue")`而生产键为`PositionPlayBall.cueKey`（cueBall），guard静默返回；仅材质程序存在/测试完成不足以证明目标对象参与渲染。整场景/单项、模拟器/原生GPU证据未充分区分。
- **处理**：首轮保留为`correction/local-scene-invalid`，排除性能/视觉结论；改用生产键并断言唯一可见母球，重跑验收记录见DAILY-CLEARANCE-CORRECTION-20260921。新增同计量路径drawable读回、导出实际程序；原生Metal隔离实验显示指定夹具R/S存在收益，撤回算法必然无效的泛化结论。
- **规则改进**：性能夹具须用生产对象ID并断言可见对象集合；另一次snapshot不可替代计时drawable；输出须区分单项GPU成本、完整渲染路径、整页/手机功耗，某层负结果不得代替其他层结论。
- **已应用至**：`55-test-engineer.mdc` § FL-082。

### FL-082 续：真机采样起始窗口（2026-09-21）
- 首轮组件排序的首段0帧后仍继续采样，最后测试宿主异常退出；失败原始数据已保存。修正诊断夹具先确认前台active及15个实际绘制帧，再预热计时；不足11帧/出现GPU错误的窗口立即终止，不能接着生成貌似完整的排名。
- 修订时误将前置逻辑插入无rankingMode参数的另一帮助方法，构建发现后移除；复建通过。生产代码未变，重测使用独立attempt2证据目录。

## FL-083 — 每日清台候选球影分层与横屏透视未充分验收（2026-09-23）
- 用户真机截图指出球影呈波纹、近远球大小差异过强。先前全图均值、固定盘面与性能通过，不证明近景低角度视觉成立。
- 球影重点嫌疑为S的8条Gauss积分，未逐像素证明用户原图的唯一根因；本轮撤出手机S候选，以R恢复原directShadowShader作对照。保留台呢与亮度候选，并明确整套输出不等于早期A。
- 镜头使用每日专属DEBUG配置：FOV40/50改28/32，半径及高度按tan(old/2)/tan(new/2)约1.460/1.626倍后退；默认配置不变。全桌仍按真实viewport拟合；观察入口改为读取实例配置以避免切换跳回旧镜头。
- 模拟器同机位三组对照1项0失败3.691秒；实页2D/3D瞄准轮与休眠1项0失败18.808秒；目视镜头近远差异减小、原影更连续。不是用户原盘面复现，不宣布手机视觉或性能验收。
- 下一步：真机用户确认球影/镜头，再测R+台呢+亮度+镜头组合性能；不得沿用RS的GPU与60Hz结论。
- 规则改进：性能候选必须包含低角度、画面边缘近球及运动球影局部检查；用户视觉打回后冻结晋级、分别对照材质与相机变量。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-083；`tasks/UI-IMPLEMENTATION-SPEC.md`。

## FL-084 — 每日清台3D终局结果栏收缩（2026-09-24）
- **任务**：每日清台交互与规则 v2 W7，截图审查。
- **现象/严重性**：P1；实际进9完成，结果栏被压到左上角，与返回/标题重叠。功能测试能找到“再来一局”不足以证明可用。
- **根因**：3D场景迁到全屏底层后，中央ZStack在终局没有内容，overlay继承零尺寸。
- **修复**：中央容器显式占满GeometryReader；终局UI测试追加结果按钮位于下半屏、宽度与可点击断言。
- **证据**：修复前 `build/daily-clearance-interaction-v2/W7-r3/rules-nineBall-complete.png`；修复后 `W7-r4/rules-nineBall-complete.png` 已目视，结果栏正常位于底部。
- **状态**：✅ `W7-r4/test.log` 22项控制器/存档测试及2项实际开球/双玩法终局UI通过；位置/尺寸/可点击断言和截图审查分别通过。

## FL-085 — 低位相机打点盘锚点使用台呢高度（2026-09-24）
- **任务**：每日清台交互与规则 W2/W4 联合截图审查。
- **现象/严重性**：P1；第一人称中面板底部覆盖近库上表面，顶部回合标签遮住上方向键。
- **根因**：投影使用台呢平面而非库鼻高度；低机位放大高度差。回合标签没有避让打开的打点盘。
- **修复**：投影Y采用 `surfaceY + BTTablePhysics.cushionHeight`（现有0.037m真源）；打点盘打开时隐藏回合标签，不改变物理球径或打点。
- **证据**：修复前 `W4-final/preset-pad-shotCamera.firstPerson.png`；修复后 `W4-final-r4/preset-pad-shotCamera.firstPerson.png` 已目视。
- **状态**：✅ W4-final-r4 实页联验1项通过：双预设打点盘、缩放边界、关闭打点后手动接管及击球保留视角。图中近库可见，上方向键无遮挡。

## FL-086 — 共享打点盘投影坐标与固定宽度导致近库遮挡（2026-09-24）
- **任务**：每日清台交互与规则 W8。
- **现象/严重性**：P1；竖屏求解器3D打点盘底边压近库，基础可点击测试不能发现。
- **根因**：窗口投影与SwiftUI global转换存在原点差异；仅改局部投影仍未解决。固定336pt面板超过投影球桌可用宽度，底边求交退回屏幕底部，才是复验中持续遮挡的直接原因。
- **修复**：同场景浮层使用带深度检查的局部投影；按投影球桌跨度收窄面板，再求近库内沿交点。每日分层HUD保留窗口坐标转换。展开打点盘时隐藏相机图标，避免图标叠在方向键后。
- **证据**：W8-final共享竖屏UI通过；W9-small共享竖屏UI再次通过，shared-reflection-pad-3d.png已目视，近库无遮挡，机位图标不再重叠。
- **状态**：✅ 已修复并复验。

## FL-087 — 连续重开沿用旧目标袋口，击球持续不可用（2026-09-24）
- **任务**：每日清台交互与规则W9实际连续开球回归。
- **现象**：第二次开球完成后无轨迹、击球禁用；等待40秒仍未恢复。
- **根因**：loadBoard为编辑/重打保留仍在桌上的目标及有效编号袋口；新一局同名球位置已经变化，原袋口几何不再可行，且没有重新执行临时自由策略。
- **修复**：BreakFlowRunner交付回调先让宿主应用规则裁决，再对启用自动进袋策略的VM重新评估合法目标和最近可行袋口；不更改普通快照重打的参数保留语义。
- **证据**：W9-standard-r2重复失败，xcresult附件及failure-frame.png留存；W9-standard-r3同用例通过（45.045秒），4项合法目标/临时自由单测亦通过。
- **状态**：✅ 同一连续重开UI修复后通过；保留失败日志及录屏，不以放宽时序掩盖生产问题。

## FL-088 — 皮革只验顶部近景，遗漏台内低位观察（2026-09-24）
- **任务**：球桌材质v64皮革用户视觉返工。
- **现象**：正常打球距离颗粒消失，中袋内壁呈模糊浅色面；原顶部近景通过不能覆盖用户截图。
- **根因**：旧0.89mm名义单元在实际投影中偏小；验收中袋眼位位于桌外，没有从台内看侧壁。源色斑是次要贡献，底部宽明暗仍含模型/照明响应。
- **修复**：扩大到2.32mm名义单元，淘汰硬碎块r3，接受圆润r4；增加正常距离/内壁/角袋/动态采样，保留几何明暗，不通过全局增亮抹平。
- **验证**：最终27次定向测试执行0失败（含iOS17），原图已目视；用户已认可r4并授权正式应用，视觉返工关闭；生成默认复现哈希一致，真机性能独立待验。见tasks/materials-v64/W5-皮革内壁返修.md。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` §FL-088；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。

## FL-089 — 模拟器导出通过测试但仍输出旧配色（2026-09-24）

- 事实：V015 A版首次900帧导出1测0失败，但frames.json仍为red且缺少black/white字段，成片验收拦截；源码已是A版，构建日志包含编译及链接。安装缓存为假设，具体根因未证实。
- 处理：错误产物隔离至output/pipe-aiming-A-final-20260924/rejected-stale-install；只卸载本任务专用模拟器上的com.xinkuan.qiuji，触碰对应源文件后重新构建导出，最终A版原生1测0失败（113.104秒），900帧版本/几何及完整解码通过，编码后抽帧确认暗红圈/黑管道/白标注。
- 规则改进：导出测试成功仅证明流程成功，仍须用实际产物及版本字段验证本次改动；失败不得覆盖验证期望或混用旧帧。
- 已应用至：.cursor/rules/60-devops-release.mdc § FL-089（2026-09-24）。

## FL-090 — 为提示新增占位行缩小每日2D球桌（2026-09-25）

- 用户打回：DR-330新增32pt状态/提示行，把原44pt顶部区域扩大为76pt，2D球桌随之缩小，违反既有球桌最大化要求。此前视觉通过结论撤回。
- 根因：将提示不盖袋口置于最大化约束之上；验收只检查文字/遮挡，缺少台面尺寸基线，错误地把缩桌称为布局取舍。
- 修复：恢复44pt顶部与原sceneSize，状态/消息改为非布局overlay；消息、模态出现/消失不得影响stage.frame。
- 验证：定向UI增加stage高度不小于viewport减44pt、提示前后/模态关闭后frame一致；截图与原最大化基线对照，结果记录在提示体系报告。标准屏/小屏各2UI及最终标准屏/iPad各1UI通过，台呢像素边界与原基线一致，FL-090关闭。
- 已应用至：docs/design/feedback/提示与弹窗规范.md、tasks/UI-IMPLEMENTATION-SPEC.md、swiftui-design-system技能DR-330。


## FL-091 — 旋转近景只验运动，未校准球体质感（2026-09-27）
- **任务**：V019母球旋转视觉验证。
- **现象**：用户否决首版母球的发灰、哑光和缺乏立体感；运动/编码通过不代表近景视觉可用。
- **原因**：直接放大整桌使用的母球渲染，未先核验独立球体特写的明暗转折、灯板反射、贴图瑕疵与接触阴影。
- **处理**：回到单球静态对照；同机位比较原版、仅粗糙度变更与独立近景灯光/PBR候选。仅改导出夹具，生产默认不变。
- **状态**：⚠️ 视觉返工中；候选待用户审看，不认定修复完成。
- **规则改进建议 / 回写目标**：`.cursor/rules/55-test-engineer.mdc`，近景先验体积/材质，再验运动。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` § FL-091（2026-09-27）。


## FL-092 — 将各球房统一替换误解为统一花纹（2026-09-28）
- **用户打回**：此前已逐房选款，r2却把三房统一为大人字纹；真机效果也未达到概念图观感。
- **原因**：丢失逐场景认可映射；用程序花纹近似和模拟器通过代替实际材质对照，未完成手机侧证据。
- **处理**：r3恢复赛事大人字、木质篮式编织、东方回纹边饰三份独立材质，保留认可原图；同机位前后对比与真机静帧独立记录。
- **状态**：r3分款与真机静帧测试通过后，用户再次指出纹样过大和粗糙；r4缩小花纹并细化纹理。r4再被否决为“毫无质感”，进入r5分离花纹/纤维的质感校准。用户随后认可r5赛事款；r6保留赛事款并延展细绒至木质/东方，后两款仍待实看，静帧不等于动态闪烁或温升验收。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` § FL-092；具体结果见 `tasks/ui-reviews/UR-20260928-carpet-styles.md`。


## FL-093 — 近库打点可达策略过严且保留无效选择（2026-09-28）
- **用户反馈**：仍有抬杆空间却拒绝击球；可用区未空时应自动调整打点，当前隐藏球杆。
- **已确认原因**：DR-338将普通上限硬设15°，直接复用12mm保守渲染包络；失效后保留原点并隐藏杆，无自动纠偏。按当前公式独立复算，球心距库10cm（球面净距7.1425cm）中心杆需17.58°，因此被拒绝。
- **其他发现**：nudge仅接受下一步已合法，旧点深入禁区时向上微调也不响应；constrained只查同一侧塞列，不能发现其他列可行点；球障碍横向偏移被保守忽略，库边按完整半空间而非资产有限断面；姿态仰角未作为本轮新增物理输入。后两项几何简化的实际误差还需资产对拍。
- **修正方向**：先校核真实杆/库包络与合理抬杆范围；统一返回可用区、自动修正点、杆姿；有效点保持、无效点就近纠偏，只有整个可用区为空才拒绝。自动修改应原子更新输入与预测，并防止边界抖动；只读历史保持数据语义。
- **状态**：⚠️ 分析完成，待实现；本轮未修改业务代码或重新构建App。旧35项通过证明旧策略自洽，不证明产品行为可接受。
- **已应用至**：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` § FL-093。

FL-093 / DR-338 r2续验：30°及自动打点已实现；final核心37项与1UI通过，ui-final最终2UI通过，245664次实际模型顶点检查通过，最终四张页面图已审。报告tasks/ui-reviews/UR-20260928-cue-access-r2.md。关闭本轮实现返工，保留真机/用户视觉验收边界。

FL-093 / DR-338 r3续验：用户截图指出贴库高杆仍过陡，r2“安全即合理”的验收不足。已改实际模型分段包络+独立库边间隙+自动默认点姿态评分；39核心+3UI及补充2项通过，新增同球位前后侧视对比和降低角度反证。实现返工关闭，用户视觉接受、真机体验与倾斜动力学仍未验证。报告`tasks/ui-reviews/UR-20260928-cue-access-r3.md`。


## FL-095 — 自动推荐偏好误作手动选袋禁用条件（2026-09-28）
- **反馈**：看似可进的袋口被提示不可进；联合评分范围过大、排序不符合用户意图。
- **根因**：isStraightPocketAvailable复用评分候选，干净管道余量/中心球仰角/正容错被当作硬可行性。上一版测试只证明公式与自身假设一致，未覆盖手动难球和零余量贴库。
- **修正契约**：按母球距离逐球检查六袋，最小切角≤60°立即停止；全部难球才取全局最小切角，无可行线路才自由模式。手动球锁定、袋口不受60°限制；仅二维球/直库线段几何，不做轮廓搜索、姿态评分和物理预测。物理在选择提交后运行，代际检查隔离旧回调。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` §FL-095，`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。
- **验证**：最终结果见 tasks/DAILY-SHOT-SELECTION-R2-20260928.md；保留旧轮次日志，替换旧评分测试为新用户契约测试。

FL-095最终验证：28单元/状态+1项2D/3D UI通过，六袋编号与八种贴库方向回归通过，最终截图已审，gate/doc-size/diff通过。实现返工关闭，真机响应与用户争议盘面复看待验，未发布。见 tasks/DAILY-SHOT-SELECTION-R2-20260928.md。

## FL-094 r3 — 三视角截图通过但实际手势不符合预期（2026-09-29）

- **现象**：母球附近吞拖动、斜拖丢一轴、上下反馈相反、显式换目标没有沿新杆线观察、观察可转到地面/天花板；旧静帧矩阵不足以证明交互可用。此前轨迹见 IMPLEMENTATION-LOG 的 FL-094/DR-342。
- **根因**：宿主将不能移动的母球注册为可拖对象；原主轴锁和逐样本重启缓动残留；模式恢复和显式沿杆请求未分开；范围只验数值未验实际端点。
- **解决**：能力先于命中分派、原生二维增量立即提交、统一竖向符号、ObservationEntry区分restore/alongShot、观察初始俯角±8°；原生触控重跑并保留合法摆球、倍率记忆与击球生命周期。
- **状态**：最终79核心+三尺寸10次原生UI执行通过；iPad测试窗口坐标误判已定位并修正后全矩阵复跑，本轮实现返工关闭，真机手感未验；结果归档于 [修复报告](CAMERA-INTERACTION-FIX-20260929.md)。
- **已应用至**：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` §FL-094 r3、`tasks/UI-IMPLEMENTATION-SPEC.md` DR-343、三视角方案v1.6。

## FL-094 r4 — 用户否决整体相机改版，恢复旧基线（2026-09-29）

- 用户明确反馈多轮修正仍不如整体调整前，要求回退；此前自动化／模拟器检查不能抵消实际体验否决。
- 处置：恢复 DR-337 C 档旧 CameraRig、旧手势与消费者接入，撤回 DR-339、DR-342～344；所有改版代码和证据留档。
- 状态：改版撤回，问题不按“修复完成”关闭；恢复验证见 `CAMERA-ROLLBACK-20260929.md`。后续改动需以用户认可手感为边界，小步比较，避免全面替换。

FL-093重新打开（2026-09-29）：用户指出贴库/相贴高杆被误拒绝。新增根因是球冠相切没有接入pose，且杆坐标a/b与固定世界接触高度混用；此前真实网格净空测试只证明给定错误姿态不碰障碍。须先验证接触姿态，再验证可达与净空；“后方正相贴全盘无解”旧断言不能作产品真值。只读数值反例与方案见IMPLEMENTATION-LOG本日记录，未实施。

FL-093 / DR-338 r5实施：已统一杆坐标接触变换、球冠相切杆姿与实际冠面，撤销“后方正贴全盘无解”错误前提。新增先验：必须先检查冠面真实贴合和母球不穿入，再检库/其他球净空；测试不能只复述当前错误pose。51核心+4UI通过，球冠外观收尾复验见crown-final结果。实现修复，不代表真机或完整仰杆动力学验收。


## FL-094 r5 — 修复复位/墙内仍不满足观察用途（2026-10-01）

- 用户反馈不同球形仍有问题，明确必须能看目标袋、视野更大，并要求第一性原理分析。
- 根因：标准注视母球+窄镜头不覆盖袋；上下轨道降眼会穿杆；入框不保证实体无遮挡；旧袋上下文和下一杆更新会干扰手动约束。
- 处理：Daily全局35°，两球与CAD袋嘴包络的动态构图、紧邻球角分离偏好、有界镜头和局部站位，固定眼位上下及entry冻结上下文；广义几何扫描、跨尺寸独立实体投影与真实原生截图分别记录。
- 自动化通过不等于所有盘面遮挡解决。最终交付与剩余模型/第三球遮挡边界见tasks/DAILY-CAMERA-FORMATIONS-20261001.md；真机与用户视觉验收仍单列。
- 已应用至：swiftui-design-system/SKILL.md §DR-337 r4 / FL-094 r5；docs/05、UI-IMPLEMENTATION-SPEC同条。

## FL-094 r6 — 投影数量不足以证明观察场景覆盖（2026-10-01）

- 用户指出场景仍不足；三个子智能体复核独立布局、连续几何与操作生命周期，主控补实际CameraRig诊断。
- 原3072为1024布局×3比例，相机节点场景没有实体遮挡，真实原生仅14球形。新增230条记录、6835第三球候选确认：detail缩回后零纵向输入改俯角；0.1mm球位变化使最终眼位改变22.26cm；84次resize/恢复中的4次丢袋；不占两段理想线路的第三球遮住约44%目标轮廓采样射线。
- 状态：⚠️分析与诊断完成，新缺陷开放，生产未修。2项诊断执行成功不是产品验收通过；转场接管、高杆边界与真实HUD另列未证实风险。
- 规则改进：按独立布局/重复投影/真实渲染分列，检验连续性、操作组合、零轴不变量、运行中resize和全盘遮挡；不能只加静帧数量。
- 已应用至：`.cursor/skills/swiftui-design-system/SKILL.md` §FL-094 r6；完整证据见`tasks/DAILY-CAMERA-COVERAGE-AUDIT-20261001.md`。


## FL-096 — 选袋轻量主库检查误拒贴库线路（2026-10-01）

- **状态**：本轮修复并回归验证；引入于尚未交付的袋口选择重构首轮。
- **根因**：加入有限主库球心管道检查时，只沿用内缩袋嘴采样；圆角鼻尖附近的可直进射线不在该小采样集内，导致已有64个物理进袋例全部失去推荐。不能把有限采样不足等同物理不可能。
- **修复**：有界候选保留开口端点及沿库相切点（最多8点），几何判定明确区分候选可用、硬阻挡与不确定。手动不确定保持球袋并只预测当前杆；不跑螺旋或翻袋搜索。
- **证据**：首轮build/pocket-selection-20261001/core.log保留失败；core-r2、core-final、core-final-r2及se17-core的DailyShotRankingTests包含原64个物理进袋断言，全部通过，输出RAIL_REGRESSION physicalPots=64 geometryAccepted=64。原物理断言保留，未修改袋口资产或物理引擎。
- **防复发**：增加库边几何过滤时必须同时跑近库物理金标准与相切样例；袋嘴候选未命中只能构成估计不足，不自行宣称不能进。

## FL-097 — 实际中间机位恢复后兑现旧目标（2026-10-02）

- 严重程度：P1；范围：每日两视角未转正候选。
- 现象：FP记忆保存connector中间pose后，横滑可能回旧entry眼位；新观看上下文可能继续完成上一上下文的connector。
- 根因：控制base与实际pose不一致，context变更只清记忆而未撤销pending motion。
- 修复：context增revision、清connector/memory destination并冻结实际pose；恢复/接管FP有eye差异时从实际pose重基准。
- 证据：独立状态复审反例与final-repair新增2项回归，23核心+5UI通过；旧两条P1修复已再次只读确认。完整C09/C10/S02不据此放行。
- 已应用至：swiftui-design-system §DR-348；实施记录、ADR-P18-04。

## FL-098 — 功能通过但近库FP遮挡与TP入口主体过小（2026-10-02）

- 严重程度：P1；范围：每日两视角未转正候选。状态：入口策略部分返修，r3最终图像已复验，TP远侧主体尺度及FP完整ROI仍开放。
- 现象：final-host formation3/13 FP中真实库体截断母球下缘；三个TP样例默认退到room远端，主体过小，不支持本杆精读。
- 根因：FP复用杆后0.90m/+0.13m旧入口，没有真实网格视线约束；TP把远端包络入框等同任务适合。
- 修复：FP明确入口使用实际table子树segment检查有限接触/下缘ROI，求可清视线的眼高，再冻结eye/lens；TP按实际任务包络可读区求更近的入口，稳定H/FOV不变。没有隐藏库体或修改杆/物理。
- 证据与边界：实际原图、失败编译尝试、复验与逐图结论见UR-20261002-two-view-camera及实施记录。有限ROI、采样fit、单设备图仍不证明全场/全域；真实遮挡不能靠pitch/FOV解决。
- 已应用至：swiftui-design-system §DR-348；原生整屏图须与功能证据分列。

FL-098 r3复验：52核心＋5原生UI通过，17张新候选整屏图已全部实审。fixture3/13母球接触区明显改善，fixture3最低轮廓仍紧邻库沿；TP台面变大但远端母球偏小，近推关注对象未闭合。**不关闭视觉返工，不转正**。原图/逐任务判定见UR-20261002-two-view-camera。


FL-098 v0.2返修：本杆入口比较较小球尺度，并优先两球投影轮廓分离；近端按两球AABB/HUD求径向约束。首轮只冻结insets导致viewport改变轨道的核心用例失败，已改冻结railViewport。新增摆球测试首版误用CanvasPoint.y=0.6超合法[0,0.5]，出现钳制/撞边断言失败；已改合法夹具，不放宽断言。独立状态复审发现moveDailyCue/dragMoved/nudgeBall绕过place失效逻辑，已补真实位移上下文失效；转场无解hold后下次输入可能瞬跳，已补suspended实际pose与revision。最终执行/图像见实施记录§7；FP完整ROI、长台精读/明显推近余量、连续安全/页面layout反馈仍不据局部修复关闭。


## FL-099 — 把桌参照连续轨道实现成本杆两球取景（2026-10-02）

- 状态：🔄 桌参照v1.5方向已实现并形成新版子证据，待用户舒适度/完整验收；不关闭或生产放行。
- 根因：误将“当前视角下球桌构图舒服”换成两球/袋包络fit和入口选向，并把固定眼高当硬要求。功能检查成功只证明错误模型的局部行为。
- 用户澄清：固定算法轨道＋自适应俯角；前进渐向第一人称感觉，需要靠近/降低/放平的联合变化。TP仍绕桌观察，不能自动转为沿杆FP。
- 处理：用户授权后按v1.5替换TP profile：桌/房间/实际HUD联合求r/h/pitch/gaze，55°固定镜头；远端总览、近端降眼/放平，首次全桌。TP记忆与FP杆上下文分离，layout改变下一有效输入从actual重接。新版62核心通过、6原生UI分别通过、46整屏原图实审，来源/尝试见实施§8；没有沿用旧58＋5UI/29图作为新版证据。
- 强制检查：TP依据桌/房间/布局生成，选球袋不改轨道；禁止继续调两球near/entryYaw包装成修复。联合检查距离/高度/俯角、进度语义和全过程构图，旧测试/截图不得记作新方案通过。
- 已应用至：`.cursor/skills/swiftui-design-system/SKILL.md` §FL-099；UI-IMPLEMENTATION-SPEC、方案/验收、PROGRESS与Hub。

v1.5复验保留失败：首轮误把重复选球重新推荐袋当no-op；原生θ校准遗漏UIKit识别前行程；初版far低平导致空地多；最终UI复位测试把实际heading与EulerY混比。分别修测试前提/手势helper、联合far构图及实际heading读取，不放宽有效断言；最终生产源码一致。TP低位近景允许局部裁切/库体遮挡，FP3/4/13完整下缘仍不足，FL-098开放；真机与连续mesh/connector安全缺证，完整38项与R/P未放行。

## FL-100 — 临时轨道进度改变但部分球形无实际退远（2026-10-03）

- 场景：DR-348 v2首轮真实UI触摸包6条5过1失败，vertical退远actual XZ位移4e-8m；scenario0/4明确LIMITED，而3/13高度增幅约0.87m。原证据 `build/temporary-shot-camera-20261003/ui.xcresult`、`ui.log:1397` 及原生录屏保留。
- 根因：far生成只尝试一个35°偏好俯角且固定gaze；近域r/H采样也粗。细草稿证实selection固定gaze/dr≥.10m下台呢最高23.87%，低于26.27%真实基准护栏；仅加网格点仍无解，必须联合取景中心/俯角而非放松主体尺度。
- 处理：engines正在实施有界r/H/pitch/gaze联合求解、近域采样与局部细化，加抬高成本；默认沿杆眼位与镜头不改，θ锁定不绕桌，80%球及台呢门槛保留。修后重跑实际失败、四球形和两尺寸；未通过前不把进度变化/回位成功记为退远通过。
- 强制检查：真实眼位必须移动，远端证据包括球/台面尺度和实际持触图；无解信息不能替代常规用户观察任务。

## FL-101 — 初始化自动第三人称被晚到布局取消且击球持续禁用（2026-10-03）

- 严重程度：P1；范围：DR-348 v2.1每日DEBUG候选；状态：修复中，未安装。
- 现象：首轮原生8项中4项在初始strikeEnabled等待失败，尚未进入推荐/透明俯视验收；4项显式按钮/手势通过。AX证明CompletedSolves=1、computing=false、autoEntry=1、moving=false，实际eye/FOV仍旧机位，与shotProfile.default不同。
- 根因：实际HUD/viewport晚于自动TP请求到达，TwoViewCamera.revalidateLayout同步清connector、冻结实际pose；CameraRig只在update前后比较转场完成，漏掉update外取消，VM cameraTransitionBusy粘住。接受请求计数不能证明已到达本杆默认机位。
- 修复：默认TP入口在未完成/未被用户接管时按最新有效布局重建并续接；真正取消须通知VM退出busy；既有手动观察的布局hold策略保留。正在实施并补时序回归。
- 证据：build/shot-camera-overlay-20261003/ui.log/.xcresult、initial-app.log、原始录屏/失败附件。失败记录保留，不延长等待掩盖取消，也不只清busy后把旧pose当默认。
- 强制检查：首次场景加载及2D→3D时检查实际pose到达沿杆默认、转场结束和strikeEnabled，再检查真实推荐、长按叠层。布局取消和正常完成必须分别覆盖。

FL-100 v2定向收尾：最终旧v2四球形真实退远及两尺寸相关UI已有通过记录（实施§9.3），progress不再代替actual位移；最新v2.1恢复lens/站位后需重新查看远端实际图，不复用旧尺度验收。本条强制检查继续适用。

## FL-102 — 场景通用clone触发自定义袋口节点初始化崩溃（2026-10-03）

- 严重程度：P1；范围：DR-348 v2.1透明俯视；状态：修复中，未安装。
- 现象：首个真实长按进入临时俯视即SIGTRAP，尚无透明图产生；原生ui-r2包8项6过2失败（另一项是力度重算测试待分析）。叠层不可据源码隔离或核心相机绿色放行。
- 根因：SCNNode.clone递归调用copyWithZone，触发Swift自定义PocketLeatherMarker.init不受支持入口，崩溃栈指向AngleTrainingScene.makeTemporaryTopDownRenderScene；不是GPU负载或背景alpha问题。
- 修复：递归创建普通SCNNode，复制冻结presentation与渲染属性，共享几何/材质只读，不调用自定义源节点构造器；新增实际桌模型复制回归，之后真实长按/透明PNG/原生画面复验。
- 证据：build/shot-camera-overlay-20261003/overlay-crash.ips、ui-r2.log/.xcresult；原始录屏保留为native-rail-recommendation.mp4。
- 强制检查：SCNNode派生类必须实走真实资产子树复制，不能只测试相机数学或空节点；本轮透明层须有未改PNG alpha和持触原生合成图。

FL-101定向收尾：修后core-r4实际79/0，原生ui-r2首次加载/四球形/分轴与真实杆末推荐六项通过；focused手选＋力度项也通过，验证actual默认与strikeEnabled，不以entry计数代替。未安装手机。

FL-102补证：clone-core-r2的42处世界矩阵误差0.99999994来自未呈现fixture新加marker的presentation identity；先真实渲染并前置校验静态model/presentation后，r3复制1项通过，最大矩阵元素误差0，源不变断言完整保留。首LP已不崩溃、原PNG桌外alpha0、原合成6袋/HUD/底层房间经独立实看；原native断言发现SCNRenderer底左到UIKit顶左的诊断Y映射缺失，修诊断后继续全LP复验，取景不变。

## FL-103 — 临时俯视释放后静止状态不唤醒新镜头转场（2026-10-03）

- P1，DR-348 v2.1 DEBUG候选；原生LP r2首TP hold/release全部通过，随后FP按钮已选中但主相机仍TP，15s等待失败，原录屏及失败帧保存。
- 根因：FreePlay的contentIsAnimating不含cameraTransitionBusy。FP入口仅创建connector，尚无实际SceneKit节点写入；画面idle时无事件唤醒displayLink，不能依赖其他场景变更偶然起帧。
- 修复：仅usesDailyTwoViewControls候选把VM cameraTransitionBusy纳入activity；成功请求显式唤醒，原完成回调false恢复idle。保原相机和叠层取景，不延长超时/削弱assertion。
- 强制检查：完整TP长按、释放、静止、FP转场、FP长按、释放、相反朝向重复，检查actual机位、busy和原生持触图。
- 证据：build/shot-camera-overlay-20261003/ui-overlay-r2.log/.xcresult与output/shot-camera-overlay-20261003/native-overlay-r2.mp4、overlay-r2-fp-timeout.png；修后r3正在执行。

FL-100/101/102/103定向收尾：标准完整LP-r3 1/0、SE最终2/0，4球形实际远端及8次两模式/朝向真实LP图经复审；main矩阵/FOV delta0、原3D/room保持、释放后FP新转场、alpha及1次snapshot均原断言通过。候选P1在该范围闭合，全连续域/FP原边界与手机体验不含在内。最终手机unavailable实际安装失败，不以签名构建替代安装。

## FL-104 — 第三人称保持契约被页面释放回调覆盖（2026-10-03）

- P1，DR-348 v3.1 开发候选；首轮原生 10 项中 5 项失败。核心控制器已保持 actual，但 VM 释放后无条件 requestPlayerView 再次归正。
- 修复：VM 仅 FP 释放重算正向，TP 释放只结束本次输入。补真实 VM 调用链测试及连续上下/左右、长按恢复原生回归；不放宽姿态断言。
- 强制检查：改变相机交互契约须追到手势→VM→Rig→最终节点整条链；核心数学通过不能代替实际页面行为。
- 证据：`build/landscape-camera-v31-20261003/ui-r1.xcresult`、`core-r3.xcresult`；最终核心 44/0、标准原生 ui-r4 10/0，VM 释放保持修复已复验。详 `tasks/ui-reviews/UR-20261003-landscape-camera-v31.md`。

## FL-105 — 第三人称近端只验入框，未验实体库遮挡（2026-10-03）

- P1，DR-348 v3.1；标准原生 r2 的 10 项通过后，放大近短库 approach 图仍见母球下缘被库体盖住，不能据测试绿判视觉通过。
- 根因：ShotRailProfile 近端只约束两球包络/袋嘴投影，没有使用真实球桌节点的视线检测。
- 修复：按眼位计算球体可见切圆，采样轮廓并用已有真实 table hitTest 检查；默认位必要时抬眼并重拟合镜头，近端生成时拒绝遮挡候选。缓存预留边界余量并有界退让视线，避免横转因插值微越界提前停止。预建执行，不增加每帧 mesh 搜索。最终 core-r7 44/0、ui-r4 10/0，同球形默认/近端大图已确认母球下缘露出；小屏复验另记审查报告。
- 证据：`output/landscape-camera-v31-20261003/screens-r2/landscape-v31-formation-3-approach-held.jpg`、`build/landscape-camera-v31-20261003/ui-r2.xcresult`。r2 与首 SE 两项属于修复前版本；最终标准截图位于同目录 screens-r4，有限截图/采样不等于全连续网格无穿遮。

## FL-106 — 球库提示动画覆盖母球模型基础比例（2026-10-04）

- P1；真实每日页面点击母球按钮后，节点 scale 从 0.0010945576 变为 1，放大约 913 倍。相机进入巨大球体而外表面被背面剔除，接触阴影仍按正常球半径绘制。
- 根因：TableBallPulse 使用 scale(to: 1.7) / scale(to: 1) 假设所有导入球节点的基础比例为 1；实际编号球约 0.9968，母球约 0.00109。
- 修复：保存节点原始三轴比例，提示/拖球按相对倍率运行；重入和布局/播放取消时恢复原始比例。不得把 USDZ 根节点比例重置为 1。
- 修前证据：build/simple-camera-20261004/pulse-native-before.log，原生点击后的比例断言实际失败 1 次；离屏 SCNView.snapshot 未推进动画，曾触发测试前置断言失败，不能作为运行证据。修后验证另记 v4 审查结果。

FL-106定向修后：真实母球库点击原生回归通过，原始比例保持且截图实体可见；导入各球中断恢复核心通过。证据 ui-final/core-final-r2。独立的贴库低位几何遮挡仍开放，不与比例缺陷混为已解决。

## FL-107 — 复用旧视频机位落到新球房墙外（2026-10-04）

- P2；V023 M208 首轮原生关键帧只有灰墙和标题，物理及导出测试通过不能证明场景可见。
- 根因：直接沿用旧视频5.10m/30°机位，眼位X=-4.417m，超出当前房间X±4m墙界。
- 修复：本片导出机位改4.20m/30°、竖向FOV48°，眼位X=-3.637m；重新生成起始/碰库/临袋关键帧，真实球桌与两球可见后才开始视频编码。未改生产相机。
- 强制检查：复用导出参数须核对当前房间真实边界及眼位，先检实际关键帧，不能用XCTest绿色代替内容可见性。
- 证据：`output/cue-scratch-m208-20261004/r1/manifest.json`、`frame-0000.png`、`frame-0191.png`、`frame-0454.png`；已同步60-devops-release规则。


## FL-108 — 俯视精确拖球丢失手势识别段位移（2026-10-04）

- P2，DR-348 v5实验候选；真实UI拖母球45pt仅移动35pt，原断言失败，未放宽容差。
- 原因：用UIPan进入began时的位置/translation还原抓取点，未保存touch-down原点；ended只结束拖动，未提交最后触点，造成手指与球位偏移。
- 修复：在手势delegate的shouldReceive保存该次pan的真实触点，保留球心抓取偏移；正常ended提交最终坐标再收尾，cancel保留最后合法位置。仍经原摆球合法性，不直接改球位绕过规则。
- 强制检查：要求精准拖放时，原生测试必须比较手指与对象实际位移，覆盖非中心抓取、正常结束及禁摆状态，不能仅断言“移动过”。坐标必须独立对照渲染器实际投影。
- 证据：build/merged-camera-20261004/ui.log修前失败；refine.log修后复验，最终计数见UR-20261004-merged-camera.md。
- 已应用至：.cursor/skills/swiftui-design-system/SKILL.md § FL-108、tasks/UI-IMPLEMENTATION-SPEC.md Changelog。

## FL-109 — 曲面光滑不代表拖动响应均匀（2026-10-05）

- P2，DR-348 S1手机试用反馈：左右方向与用户预期相反；短拖不动、不同位置速度差异大。
- 根因：额外8pt/1.3分轴阈值丢失识别前输入且整次锁轴；travel两段线性距离映射在默认处出现约1.13～4.10倍局部速度差（已查样例）；平滑姿态公式没有约束屏幕速度。
- S2修复：横向符号反转；仅曲面实验改双轴直接输入，保存touch-down至ended位移；用固定台面地标投影运动量调节有界响应增益，在实际距离空间做中点积分，保持S1可达几何与默认位置。
- 强制检查：曲面验收除机位/松手保持外，必须核对操作符号、默认带两侧局部响应、同路径不同事件分包、45度斜拖与短反向。测试绿不能代替用户手感。
- 状态：S2最终12项定向测试通过，10-05 04:10已更新安装，用户手感待验；原始S1安装与测试记录保留；不因S2关闭FL-094的全域遮挡等旧问题。
- 已应用至：swiftui-design-system SKILL § DR-348 S2 / FL-109、UI-IMPLEMENTATION-SPEC Changelog。


## FL-110 — 封面镜像请求扩大为重新设计（2026-10-05）
- 用户要求已有封面配合视频镜像；首轮重排标题装饰与场景，用户重新发送原封面并确认只镜像。
- 根因：把系列样式参考当成重新设计授权，未锁定原图的保留区域。
- 修订：以用户原图为唯一编辑底稿，顶部标题/装饰保持原样，下方场景与小窗左右镜像、字形正向；cover-r1为历史，r2为当前待审。
- 验证：941×1672，标题/布局/文字方向目视检查，源副本SHA-256一致；生成式编辑不宣称像素相等，待用户验收。
- 已应用至：.cursor/rules/00-orchestrator.mdc § FL-110；tasks/UI-IMPLEMENTATION-SPEC.md Changelog。

## FL-112 — 空闲帧判定扫描SceneKit动作时崩溃（2026-10-05）

- P1；S2最终原生复验进页时一次SIGSEGV，栈为objc_msgSend → SCNNode.hasActions → Coordinator.updateFramePacing子节点枚举（line873），非手势输入或相机公式。录屏显示进程已退出至桌面；不能只标为启动等待超时。
- 证据：build/camera-surface-experiment/s2-launch-crash.ips、s2-final-validation.log、s2-screenshots/launch-timeout.png及原录屏。未改源码的单独shot-retry通过，故复现并非确定性。
- 修复假设：主线程遍历动作状态期间，与SceneKit渲染线程释放/改变动作存储交错。以SCNTransaction全局锁保护图遍历与动作/动画复合读取；root已活跃时不再多余遍历。SDK SCNTransaction.h定义lock/unlock为global lock。不改变idle判据、不强制常驻渲染。
- 验证：补原有真实SceneKit动作唤醒/完成/重入空闲测试，并最终复跑相机核心与原生流程；s2-guard-validation.log最终12/0，未再复现。单次/有限复验不宣称所有SceneKit并发问题根治。
- 已应用至：.cursor/skills/swiftui-design-system/SKILL.md § FL-112；tasks/UI-IMPLEMENTATION-SPEC.md Changelog。

## FL-111 — 视频切角核验混用袋心与推荐瞄点（2026-10-05）

- P2；V023七例预览首轮静帧测试4处角度断言失败：导出器用袋心算角，图册字段来自dailyPocketCandidate所选有限瞄点，两者不是同一量。原碰撞/袋号/时刻复验保持一致，未改变球形或物理求解。
- 修复：推荐角沿原dailyPocketCandidate路径独立核验；视频切角改为实际入射方向与首次碰撞法线夹角，与渲染的接触假想球一致，manifest同时保存两种角。Python独立向量复算误差<0.0001°，最终静帧1项通过；未放宽旧断言或把图册数值强写进真实角度。
- 证据：output/cue-scratch-selection-20261005/r1/stills-initial-angle-check.log、manifest-initial-angle-check.json、stills.log；已在geometry-spatial-reasoning经验中补充口径。

## FL-112 — 沿杆第三人称被误做成固定桌端视角（2026-10-05）

- P2；V023用户说明“第三人称是指摄像头在球杆方向”。r1只采用固定桌端斜视，未随各球形实际杆向变化。
- 修复：r2眼位在母球后上方，眼位—母球与水平光轴均沿实际补偿瞄准轴，侧偏为0；不以母球—目标球球心连线替代。原生关键帧1项通过，Python独立共线/方向及物理不变核验通过。
- 范围：按用户后续要求只生成关键帧，未导r2视频；r1保留为历史，不再标作当前有效机位。证据：output/cue-scratch-selection-20261005/r2-cue-axis/。
- 已应用至：geometry-spatial-reasoning技能下方相机语义护栏。


## FL-113 — 中袋瞄准管道被台呢内部拼接缝截断（2026-10-05）

- 用户指出三条白线必须吃到库。上一版60°/75°端点停在X=0.634917m，未到真实短库；仅与旧版逐帧一致及编码无错不足以证明教学线达标。
- 根因：clothEnd取相连三角网格的首次出口，实测台面拼接边X=0.634917/0.636217m，约1.30mm内部缝隙被误判为台呢外缘。首轮1mm射线缝合未通过端点断言，失败日志保留。
- 修订：视频隔离导出器仅跨越物理击球矩形内部、沿射线≤2mm的小缝；真正袋口空洞保留，虚线末端补短实线。球位/机位/台呢模型不变，生产代码未改。
- 强制检查：三条白线分别记录端点；全角度序列检查平行、球径间距和实际边界到达，编码后复查大角度。与历史错误版字段相等不能替代新要求验收。
- 证据：output/feel-middle-standard-20261005-r2/mesh-seam-evidence.json、keyframes-failed-seam-tolerance.log、keyframes-build.log；最终全帧结果见该目录REPORT.md。应用于geometry-spatial-reasoning技能。

FL-112 / r3构图复验（2026-10-05）：用户进一步要求常规高1.10m/后退1.65m且仅调俯角。删除M066后，首轮1440×1916视口固定44°镜头下M007的8cm包络得分1.000906>1，原生断言实际失败1次（stills-initial-framing.log保留）。重排参数栏与独立1440×1800主视口，眼位/镜头不变、包络阈值不放宽；可行俯角中取最近常规看向母球角者，最终6例32.5–33.7°，原生1项通过、6图已审。视口比例影响水平视野，须连同FOV和机位一起记录。


## FL-114 — 曲面输入终点正确但连续运动呈阶梯（2026-10-05）

- 用户反馈切换连贯性差，并明确没有掉帧。此前空间采样、终点与状态测试不足以证明时间域平滑。
- 代码机制：手势事件直接写pose与节点，斜拖横/纵各提交一次；显示帧无输入重采样。4pt积分子步只影响数值结果，并不生成显示中间帧。按钮走眼位直线/旋转/FOV插值，没有沿曲面参数过渡。
- S3修订：目标输入与显示曲面分离，33ms短缓存按真实时间插值，不预测/不惯性外推；两轴合成一个样本，只有显示循环提交镜头；松手最多缓存时长内完成真实末触点并保持；新杆/俯视恢复取消旧样本；按钮沿曲面参数过渡，触控在当前可见点接管。
- 强制检查：60/120Hz固定显示节奏＋不均匀输入间隔的逐帧位移分布、末触点完整消费与无拖尾、手动打断按钮、新杆取消、快照恢复；不得再以几何/终点正确替代时间连续性。
- 验证：最终13核心（排除共享无关编译错误）通过，6组60/120Hz相对连续输入逐帧误差<1%；1场景+5原生UI通过，末次边界后2UI复验通过。Release/gate通过；手机手感待验，见UR-20261005-camera-surface-s3.md。此条不认定GPU掉帧或全场景性能问题。

V023相机FL-112 / r6续验（2026-10-05）：红框“剪短”首轮被解释为裁底部，用户澄清要调相机；裁切实验标废弃，保留完整9:16，改俯角/镜头。固定26°下M053轨迹包络触参数框10处，失败日志/图保留；通用有界俯角26–34°求最近不重叠解，最终26.7°，未放宽8cm包络/20px框余量。最终1测0失败。相机语义护栏已补充区分红框取景目标与裁切方式。


## FL-115 — 分轴左滑回归误用有符号角差（2026-10-05）
- S5首轮16核心+4UI通过，新增分轴UI最后左滑断言失败：实测angleDifference=-0.0355877rad，却写成>+0.005；同用例横向等高、竖向bearing及短反向已通过。
- angleDifference=atan2(sin(lhs-rhs),cos(lhs-rhs))保留正负，左滑应负。断言改为<-0.005，保留方向性；未改生产逻辑、未删除检查或放宽阈值。
- ✅ 修订后同UI完整复跑1项通过，方向隔离与左滑反向均通过；原始失败证据：build/camera-surface-s5-20261005/tests.log/xcresult，修订复跑见axis-retest.log/xcresult。
- **已应用至**：.cursor/skills/geometry-spatial-reasoning/SKILL.md § FL-115；UI实施规范Changelog。


## FL-116 — 相机模式写入争用与临时俯视反馈缺失（2026-10-05）
- 用户反馈四项：转镜生硬；3D/临时俯视手选球袋无反馈；临时俯视点球偶发整桌闪；普通2D拖动黑底3D。普通2D点球闪已被用户明确排除。
- 根因：simple入口将0.95秒压到0.3秒；桌面选球未接已有pulse；手动袋口延迟1秒且临时副场景未同步其动态状态；选择/预测revision重建副场景；updateCuePose经applyTwoViewPose无视普通2D投影所有权。
- 修订：共享0.95秒与五次缓动；VM成功选球统一pulse，手动袋口即时反馈；驻留副场景同步presentation及局部节点增删；CameraRig显式2D展示所有权。
- 护栏：先保留两项红色回归（投影、0.3秒截断），再检查源/副场景真实像素与恢复、节点身份稳定、原生拖动回调中正交投影、原有分轴与选袋语义。临时闪烁的重建机制被移除，静态截图不当作逐帧无闪证明。
- 已应用至：swiftui-design-system §DR-348 S6、UI-IMPLEMENTATION-SPEC、实施记录与S6审查报告；最终结果按报告回填。

FL-116兼容性回归：扩大到PerspectiveStateV63Tests后，testExplicitFocusReplacesSavedObservation原断言失败（2条）。全局update阻断影响旧宿主在2D预备显式focus；修订仅对TwoView控制器阻断2D时3D更新，旧宿主保留原流程。失败日志final-tests.log/xcresult保留，原断言不变，复验结果见S6报告。

FL-116最终验证：final-retest 47项0失败，含旧focus原断言；5个唯一原生UI分批通过。Debug-O/签名/手机安装启动通过，详S6报告；临时闪烁需用户真机继续观察，不以静态图认定全部时序问题已消失。


## FL-117 — 球心缩放穿台与presentation pivot重复（2026-10-05）
用户报告选球放大仍维持原球心高度。真实USDZ渲染回归复现1.7倍后球底低约19.93mm；TableBallPulse过去仅改scale。修订按世界Y通过视觉pivot上移R(s-1)，物理中心不变，并保留原基值供还原/打断。检查过程中发现presentation.transform已含pivot，旧俯视镜像及首版顶点oracle额外复制/应用pivot会重复抬升；按原生model/presentation日志修正，0.3mm球底断言不放宽。final38项通过，原生/安装状态见S7报告。首轮Rig速度测试初始化未提交相机姿态，已补正常display更新而非放宽速度界；额外用例类名错误0执行已纠正到真实类名，最终确实执行1条。已应用至swiftui-design-system与UI实施规范S7。

FL-117收尾：源/副场景球底与物理中心、原基值恢复通过；最终39核心＋4UI共43项唯一用例分批通过，gate/设备构建签名/安装启动通过，真机观感待用户试用。


## FL-118 — 点球取景不应依赖换球和可进袋（2026-10-05）
旧队列只在target变化且pocket可行求解完成后进入第三人称，漏掉重复点击和自由模式/无袋口回退；开球默认按钮回中圈而非最远端。S8以当前合法选择的几何瞄准请求曲面取景，并在临时俯视退出时消费；开球入口统一travel=1沿开球方向。
首轮新测试将Snapshot的当前可见travel当作目的地，在尚未推进渲染时断言0.5，导致6项断言失败；另将含context变化的revision当作自动取景次数导致1项失败。按真实API契约改为先推进显示循环、用自动取景计数及普通2D实际投影/变换验证，未放宽终点阈值。修订35核心通过；原生真实击球入口按钮等待仍诊断中。
已应用至：`.cursor/skills/swiftui-design-system/SKILL.md` §DR-348 S8 / FL-118；UI实施规范Changelog。最终证据见S8报告。


FL-118时序补充：checked/shot-diagnostic/shot-state的真实击球UI在初始按钮等待失败，最终原生诊断明确twoViewComputing=false、twoViewFeasible=true、twoViewCameraBusy=true、twoViewMoving=true、twoViewOrtho=true，眼位(0,5.8,0)。根因是SwiftUI Coordinator的cameraMode尚未同步时，旧2D显示回调在scene已转3D后重新applyTopDown2D，S6展示所有权锁随后让3D转镜无法推进。旧版等待异步求解后再转镜偶然掩盖此时序。修订TwoView渲染提交前必须与scene.currentCameraMode一致，过期帧不写相机；普通2D守卫保留。新超时诊断在XCTest断言前捕获，避免continueAfterFailure=false时defer未记录现场。复验见S8报告。


FL-118副场景补充：final原生临时俯视点袋口时一次SIGABRT，保留xcresult诊断及overlay-crash-stack.txt。malloc报告pointer being freed was not allocated，触发栈__BuildRenderableSourceChannelsAndSemanticInfos → C3DMeshBuildRenderableData → SCNRenderer，属于网格内部缓存构建。旧镜像直接引用source.geometry，主/副SCNView渲染队列共享同一C3DMesh。S8改为每个镜像节点保存源geometry身份，变化时用源顶点/索引数据创建独立SCNGeometrySource/Element/Geometry；维持材质引用以同步选袋反馈。静态节点仍驻留，不在每帧重建网格。原快照测试“共享geometry身份”断言被新缓存隔离契约替代，同时逐项验证顶点/索引data和材质未变；原球底、视觉反馈与源节点不变断言保留。待原生复验，不能把未再崩溃当作全场景保证。


FL-118视觉返工：mesh-retest的6核心＋2UI及stress六轮交互虽然通过，导出的原生“临时俯视选袋”截图却出现整桌三角形撕裂；该版被否决，未安装。原因是从USDZ geometry的data/bytesPerComponent等公开字段重建SCNGeometrySource不能保持其原生打包格式；数据字节相等不代表渲染解释等价。修订保留原生SCNGeometrySource/Element对象，仅创建独立SCNGeometry（C3DMesh缓存），仍保持材质同步。新增同一渲染器串行、相同镜头/光照下“独立geometry与原导入geometry”像素MAE<0.005对照，并保留原图；不能以UI状态/字节等价替代渲染验收。此前mesh构建曾因局部非throws函数内XCTUnwrap编译失败，改为显式XCTFail+guard，没有吞错误。


FL-118最终几何实现：仅由sources/elements构造新的SCNGeometry仍漏掉导入台呢，新增像素回归真实失败MAE=0.0867955，未放宽0.005阈值。最终采用SceneKit原生SCNGeometry.copy()保留完整Model I/O内部元数据，镜像保持独立geometry对象，并显式共享既有materials供反馈同步；7项源/副场景、真实球底及图像对照通过，像素MAE=0。原始SCNNode仍为基类，不clone源子类。后续原生压力与交付见S8报告。此最终实现覆盖前两种手工重建geometry的失败尝试。


DR-348 S8 / FL-118交付回填：最终43核心＋6原生UI，49项唯一用例分批通过；独立geometry原生复制相对原导入模型像素MAE=0，连续6轮临时俯视选球/六袋编辑通过，最终原图已审。delivery-gate、Debug-O设备构建、严格codesign通过。iPhone16Pro最终仍unavailable，未安装S8，手机最后交付S7；待连接安装及用户手感验收。见UR-20261005-camera-surface-s8.md。


## FL-119 — 首次3D经过相反方向的旧全桌机位（2026-10-05）
- 用户反馈：开球进入最远第三人称前先大幅转镜。
- 根因：场景首次3D兜底先应用yaw=π旧全桌机位，页面再请求沿杆曲面；旧测试只验最终落点，未验第一帧。
- 修订：展示所有权切换后、全桌兜底前由宿主初始化当前曲面；首次duration=0，成功后页面不发第二次请求；已有3D转镜保留速度策略。
- 修前构造性失败：实际VM链路6.207933m位置差、约180°方向差，普通/旋转2D均复现。验证与安装见ui-reviews/UR-20261005-camera-surface-s9.md。
- 已应用至：`.cursor/skills/swiftui-design-system/SKILL.md` § FL-119，2026-10-05。


## FL-120 — 更多菜单到透明度浮窗未呈现（2026-10-05）
新增透明度项首轮原生点击后大盘已展开，但附在Menu上的系统popover未进入辅助功能树，滑条存在断言失败（build/daily-spin-setting-20261005/standard.xcresult）。推断为菜单收起与popover呈现生命周期冲突；不通过增加延时或放宽断言掩盖。改为每日页面稳定根节点内的HUD浮层，透明拦截层关闭设置，滑条即时绑定持久化偏好。原生入口/端点/跨模式/重启原断言保留，复验见UR-20261005-daily-spin-setting.md。
- 已应用至：swiftui-design-system §DR-335 r5；UI实施规范与实施记录同条。

FL-120视觉补充：首版页内浮层功能流程通过，但TupleView布局将设置卡居中覆盖大盘；图审否决。改用显式ZStack(topTrailing)固定右上锚点，原生测试增加滑条处于屏幕右上区域的边界断言。滑条去除0.01离散步进以避免iOS26渲染密集刻度，保留连续调节及百分比读数。最终复验另记。

FL-120收尾：standard-final与compact-delivery分别在标准/小屏通过同一原生全流程，真实滑动、右上边界、模式共享、重启恢复均通过；最终四张设置原图实看，280pt实色深底读数清晰。1项默认与持久化单测通过，未安装手机。

FL-120 / DR-335 r6测试时序补充：紧凑面板standard原生测试在拖动后即时75±5%断言失败，但失败录像末帧显示77%。按SwiftUI辅助功能发布异步处理，增加最多3秒的条件等待，原70–80%阈值及重启保存断言不变；不使用固定sleep。证据与复验见UR-20261005-daily-spin-setting-compact.md。

FL-120/r6收尾：small-final、standard-final原生流程各1项通过；原百分比阈值保持、跨模式与重启恢复通过。标准/小屏2D/3D四张紧凑版原图已实看，详r6审查记录。


FL-120/r9：按用户要求改为按钮同款24%透明底后，原生流程通过，但截图发现底下小白盘透出叠在50%读数后。图审返工：设置打开时暂隐下方仪表列（保留布局占位），关闭恢复；不以重新加黑面板代替修复。最终复验见UR-20261005-daily-spin-glass.md。


## FL-121 — 每日清台特写漏保护与透视相交（2026-10-05）
- 用户截图显示特写遮住进球线，追加六袋、首库前母球线、完整球杆与2D台内边界要求；原keepout不含全部实际渲染几何，3D全屏投影未换算到中间stage，且旧soft fallback允许遮挡。
- 修订：每日页单独使用实际场景投影的硬障碍求解；整圆限台内，先缩小再隐藏；球杆近裁面裁剪+投影凸包。特写内部用桌面等比例映射保持2R相切，外部仍按真实相机摆放。
- 验证纠偏：早期UI通过却未实际打开特写（命令行字符串未成为Bool），图片作废；用DEBUG fixture设置真实偏好后重跑。按钮拖出不等于取消的错误测试假设已修，按释放击球、重建球形验证下一项。
- 已应用至：swiftui-design-system、geometry-spatial-reasoning技能末尾API/约束回填；最终测试和原图见ui-reviews/UR-20261005-daily-hud-avoidance.md。


## FL-122 — 每日2D→3D渲染视图重建黑帧（2026-10-05）
根因：同一scene分别挂在两个条件分支的SCNView，模式切换销毁/新建渲染器，3D首帧就绪前露黑底；原生录屏约70ms。修前实例身份UI在首个2D→3D断言失败（before.log），证明生命周期改变。修复改为单一结构身份、模式只改屏幕frame；后续验证见UR-20261005-daily-renderer-stable.md。
回写目标：swiftui-design-system技能；SCNView切换需验实例存续及连续帧，不能只验最终相机/静态截图。

FL-122验证补充：首轮修复推算stage高331pt而实际338pt，第二轮全屏被控件最小高度撑到382pt，均由严格frame断言打回；改为页面实际高度约束背景、中央stage实测全局坐标。final2两尺寸原生通过且无黑帧，但图审发现首次3D旧viewport构图一帧，追加布局时同步相机后复验。

FL-122收尾：稳定SCNView + 每日layout回调同步viewport/相机，修前身份断言失败、最终两尺寸3次往返和点球验证通过（小屏1UI、标准2UI）；最终录屏切换段黑场0，原约70ms消失。前两轮frame推算失败留痕，已改实测坐标；未装机/提交发布。见UR-20261005-daily-renderer-stable.md。

FL-122后续真机补充（2026-10-08）：稳定SCNView并不保证宿主底图连续。每日/P01的地毯受if !is3D控制，浅色真机2D→3D露白约一帧；用户确认异常截图，renderer/window身份不变。改常驻地毯，两页双外观48次切换3767帧白底0。静态图与深色/模拟器基线不能代替浅色真机连续帧。详见UR-20261008-shared-projection-white-flash.md；原主App未覆盖，独立诊断版已装。

## FL-123 — 球桌适配提案未完整对齐参考页能力（2026-10-06）
- 任务：P01-A方案评审，用户打回r01。
- 现象：底部球库偏离每日顶部参考，进袋等入口仍常驻，未逐项纳入每日适用设置。
- 根因：方案只按空间与旧页能力安排，未建立参考页完整设置／状态映射。
- 解决：r02顶部球库、设置收纳及逐项能力对照；记录偏好范围、接线缺口、菜单显示置底实际组合与验证。仅方案修订，App未实施。
- 回写目标及已应用至：`.agents/skills/table-page-adaptation/SKILL.md` v1.1及任务卡模板；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog；2026-10-06。
- 证据：`tasks/table-page-adaptation/P01-SETTINGS-MAPPING.md`、`output/table-page-adaptation/P01/r02/`。方案遗漏已修订，原生实现及用户对r02完整体验的认可未完成。

FL-123 / r03视觉返工（2026-10-06）：用户指出r02球桌比例、左右对称和仅3D视角入口不符。根因是用抽象通用线框替代逐模式原图对照。已撤回r02布局图，重开原始2D/3D附件并在r03原样展示，锁定真实桌形、双尺等宽同有效区上下沿、打点位置和3D右外侧相机入口。设置对照保留；App未实施、不得称视觉通过。已回写table-page-adaptation v1.2与P01契约、UI实施规范；证据output/table-page-adaptation/P01/r03/。


FL-123 / C56核心模板返工（2026-10-08，F07）：初稿把每日作为视觉参考而非核心模板，另拼35pt行/简化面板且未核对子菜单新导航。用户要求所有适用内容继承。已撤回旧稿，逐组件建立有效版本表，采集当前App22状态，按现行容器和容量修订Figma；旧202pt透明度并非过时，调用方容量确会从252收紧至202，必须检查整条链。规范见CORE-TEMPLATE-C56，实际结果见P01-C56-REUSE-REVIEW。

## FL-124 — 自适应W1回归偶发临时俯视SIGBUS（2026-10-06，X未关闭）

- 首次W1 Pro16核心tour在打开临时俯视时退出，原ips为B6334AF8-FC8D-414B-BCE8-165EC2AFFDC1；SceneKit主renderer的C3DAnimationManagerApplyActions→CFGetTypeID地址0xa。主线程同期配置第二SCNView。不是此前Metal线程组SIGABRT，也无OOM证据。
- 只提取每日常量/等价公式的W1增量无scene/action改动；原selector重跑、W0r3对照和原S8六循环选球选袋stress均通过，但不能证明偶发故障修复或明确归因。首次SpringBoard截图排除golden，原日志/失败结果不覆盖。
- W1完整62静态状态补齐，同名frame/existence零变化；布局准入与稳定性分开记录。X保持未关闭，后续核心回归保留临时俯视路径，若再现须结合动作/overlay时序和内存诊断定位；不得删断言/扩timeout/禁Metal校验/禁功能求绿。
- 原证据与分析：`output/daily-adaptive-execution-20261006/evidence/W1-validation-pro16-core/`、`analysis/W1-scenekit-crash-review.md`、`analysis/W1-action-lifetime-review.md`、`evidence/W1-X-queue.json`。


FL-123 / lab-r01实验续记（2026-10-06）：用户授权隔离原生首版后，真实模型按每日横屏骨架落地。test-03发现自定义返回箭头未设置矩形命中区，AX只有10×18pt字形，中心点击无效；已对齐每日44pt热区，test-04／05正常路由返回通过。早期逃逸闭包编译及旧SCNView isHittable定位失败均保留。首设备两尺几何断言、设置与拖球／击球链路通过；用户体验与全尺寸尚待，不能自动结案。证据：output/table-page-adaptation/P01/lab-r01/REPORT.md。

## FL-125 — 顶栏临界宽度测试通过但中文标题省略（2026-10-06）

- W2r2/r3 Max受控header在T=749.066148pt显示“每日…”，T−1/T+1完整；AX label仍是完整“每日清台”，实际文字frame仅43.3pt。首次原图/日志保留，W2未按测试绿关闭。
- 根因证据：容量使用UIFont/NSString估宽59.533074pt，而SwiftUI实际自然宽59.666667pt；估值又被用作minimumScaleFactor的精确下界，恰阈值无法排入完整文字。改为同源SwiftUI Text自然量测，并恢复原regular文字fit行为；上层容量仍只预算原2pt压缩。
- W2r4构建/原边界selector通过，exactT=749.333333pt原图完整、AX57.7pt。候选尚未完成最终跨尺寸回归；W2r5补实际文字宽度断言和T±显示像素。
- 强制检查点：完整AX label不能证明文字未省略；容量边界须量测同一字体环境的Text，并核对实际排版宽/原图，禁止仅按估宽精确限制缩放后以语义标签断言放行。
- 已应用至：`.cursor/rules/57-ui-reviewer.mdc` §FL-125；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog（2026-10-06）。证据见`output/daily-adaptive-execution-20261006/analysis/W2-visual-review.md`与`evidence/boundary/`。


FL-125解决回填（2026-10-06，W2r5）：W2r5最终11单元/16测试退出0，114张原图逐张独审；冻结源`9e01a5e9c1f03b75b5d571e398ee3637808d85ce227d4cbf6879d07625c0cdfa`，双Pro58对geometry/existence零变化。MAE255范围0–0.0119321394553、均值0.0047279809951，仅描述差异。 同字体SwiftUI Text自然宽59.666667pt量测，regular保留原fit、上层仅预算原2pt压缩；exactT=749.333333及±1pixel/±1pt标题完整，恢复通过。iOS<26每日header尾延伸0、26保留24pt，共享Menu默认不变。iOS17 More44×44、mode67×41，实际边缘动作通过，AX描边仍0.5×41pt交集，不称几何零交集。27/32pt例外仅球库。 首次r2/r3省略与r4候选原证据保留；最终资格`output/daily-adaptive-execution-20261006/evidence/W2-qualification.json`及114图报告。只解决FL-125，FL-124/X不关闭。已应用至swiftui-design-system顶部DR349（主控完成）；见analysis/W2-closeout.md。

## FL-126 — 自适应面板的限高撑大 Pro 玻璃背景（2026-10-06，复验中）

W4r2首个Pro16 core原图显示透明度内容仍靠顶，但glass从原96pt撑到剩余页面高度；功能tour退出0不能放行。根因：外层ViewThatFits与maxHeight参与父提案，maxHeight被当扩张容器而非只限制自然高。主控在完整矩阵前否决，停止scheduler；当时已启动SE文字test独立结束，所有r2证据保留。修订为相同宽度、不限高naturalContent实测，只在自然高超过available时给ScrollView明确viewport，普通分支不挂maxHeight。尚待W4r3真实基准与大字号复验，不能标已解决。
- 强制检查点：卡片最大高度不是自然高度；普通候选必须先核对实际外框/材质边界，不能因文字/按钮本身通过而忽略背景铺满。隐藏自然测量不参与hit/AX，不改变字体约束；限高滚动与正常分支各验。
- 证据：output/daily-adaptive-execution-20261006/evidence/W4r2-first-pro16-core/screenshots/core-2D-transparency.png；analysis/W4-visual-review.md。
- 已应用至：.cursor/skills/swiftui-design-system/SKILL.md §FL-126；tasks/UI-IMPLEMENTATION-SPEC.md Changelog，2026-10-06。

## FL-127 — 透明度卡片空白命中落到盘外关闭（2026-10-06，复验中）

W4r3 SE AX3四向键/回中通过后，卡片左内侧2pt点按+12pt拖动导致panel消失，底层aim/spin/velocity/count无变。同一W4r3 App纯UI专项在Pro16 AX3把动作拆分，实际panel(576,48,252,173.3333)，tap(578,134.6667)即关闭，尚未拖动；图与AX/状态保存。故不是仅拖动尾段或布局高度问题。卡片独立clear background空tap未建立整个可见卡的命中边界，当前候选改为卡片本体contentShape(Rectangle)+空tap，保留子Button/Slider原动作并必须实际复验，不以隐藏AX或SDK零issues替代。
- 强制检查点：弹层空白/边缘要逐步真实tap/drag并核对呈现和业务状态；background材质、isModal或AXframe不能证明事件拦截。子动作/slider两端、盘外关闭均需回归。
- 证据：output/daily-adaptive-execution-20261006/evidence/W4r3-first-se26-ax3-spin；W4r3-padding-pro16-ax3（纯UI诊断）。
- 已应用至：.cursor/skills/swiftui-design-system/SKILL.md §FL127；tasks/UI-IMPLEMENTATION-SPEC.md Changelog，2026-10-06。

## FL-128 — 小屏增高设置卡遮挡相邻打点与相机控件（2026-10-06，复验中）

W4r4 SE最大普通字号原生text/slider测试通过，但独立原图审查发现100%卡片增高覆盖大盘右键，3D端点/slider与全局观察眼睛重叠。单个卡片文字完整不等于多个浮层共同布局合格。当前候选按264pt预览卡与252pt设置卡的真实横向容量做局部并列，保留相机48pt通道；Pro标准原位置无横交时保留。只移动卡片不移动覆盖整个stage的关闭层，世界坐标/桌面比例不变。尚待构建、同源基准、各字号及真实命中复验。
- 强制检查点：弹层增高要审相邻交互层/文字的组合，不以单项contains/hittable或测试绿豁免视觉遮挡；断点来自现有组件容量，不能按机型或全UI比例缩放。
- 证据：output/daily-adaptive-execution-20261006/analysis/W4r4-visual-SE-text.md；W4-paired-panel-design-review.md；W4-paired-panel-numeric-draft.json。
- 已应用至：.cursor/skills/swiftui-design-system/SKILL.md §FL-128；tasks/UI-IMPLEMENTATION-SPEC.md Changelog，2026-10-06。

FL-128 r2（2026-10-06）：W4r5 SE最大AX测试exit0/33图，但2D3D设置卡(388,48,223,319)与击球(555,308.5,60,60)相交，原图独审否决；不得推进broad。当前R6候选读取击球在freeplay命名坐标系的实际frame，仅在水平相交时把设置最大高限制到其上沿减8pt间隔；自然高保持，超容量阅读区滚动、关闭键固定。新增对应不相交断言；待真实同源复验。证据：analysis/W4r5-maxAX-visual.md及W4r6-panel-height-draft.json。


## FL-129 — 打点卡可操作但越过小屏球桌内框（2026-10-06，返工中）

用户在W4r6图审过程中指出小屏打点盘过大、应位于球桌内侧，iPad应固定设计大小。旧验收只覆盖窗口内可见/命中和相邻设置卡避让，没有把整张打点卡对内框的包含关系作为产品判据；SE的264pt卡越过内框上边，并列时又贴stage而非内框。旧测试绿不能作为该视觉意图通过。R7候选以原未缩放2D内框的宽/高限定整卡≤264，白盘承担尺寸变化，44pt键和8ptpadding不变；并列的左极限取inner.minX，2D3D同锚。Pro实际容量够时保留264/160，iPad同上限；极小窗口最低操作容量留W6。
- 强制检查点：球桌相关浮层须检查完整外框对明确目标区域的包含，不只检查圆心/底锚/窗口可见；用户基准尺寸不能被误解为所有容器的固定最小尺寸。
- 证据：analysis/W4r7-inner-fit-numeric-draft.json、W4r7-source-review.md（位于output/daily-adaptive-execution-20261006），R6原图保留；候选未称通过。
- 已应用至：.cursor/skills/swiftui-design-system/SKILL.md §FL-129；tasks/UI-IMPLEMENTATION-SPEC.md Changelog；方案v2.2（2026-10-06）。


## FL-130 — 容量与基准保护代替了设计语义验收（2026-10-06，返工待实施）

用户指出每日清台适配没有理解16 Pro尺寸的设计目的：桌面最大化、球库单行易点、按钮用好剩余空间、平板双尺合理定长及近方形重排。旧W2/W3主要证明放得下和基准不变，固定列/按钮/球径没有对应的空间收益评审。不能据此宣布整体适配完成。
- 本轮处理：v3替代未来排期；R0复审完成，W2/W3总体验收重新打开；保留文字量测、低高度动作重排、面板命中/避让等局部成果，不回滚全部工作。App修订未实施。
- 强制检查：每个尺寸标注硬约束/参考偏好/上限/弹性用途；审stage与实际桌框、宽高瓶颈、控件触点及剩余空间；近方形结构比较前移。历史测试绿和窄触点例外不能代替新语义验证。
- 证据：tasks/ui-reviews/UR-20261006-daily-adaptive-semantic-review.md；output/daily-adaptive-semantic-review-20261006/；方案v3。
- 已应用至：swiftui-design-system技能FL-130、UI-IMPLEMENTATION-SPEC Changelog、PROGRESS。状态：复审/方案修订完成，R1–R5待实施。

FL-123 / lab-r02真机返工（2026-10-06，F04）：lab-r01仅自身对称，没有同窗口Daily对拍；漏掉球库外沿锚定与镜像留白，误保留旧页面仅自由模式显示方向尺。现修正实验快照布局并接入已有临时自由状态机。初次同窗口测试已确认table.scene、双尺、打点、球库一致，但击球按钮AX范围61而Daily60pt；改用相同圆形contentShape与样式继续复验。已应用至 `.agents/skills/table-page-adaptation/SKILL.md` v1.3，页面卡和设置契约同步；未影响每日在途工作。最终验证见 lab-r02/REPORT.md。

## FL-131 — R1回收余量越过参考手机辅助动作阈值（2026-10-06，参考回归已修验）

- **任务/严重程度**：每日清台v3 R1；P2，参考Pro构图回归。
- **现象/证据**：candidate1构建与14项度量测试通过，但真实USDZ量测后回收1pt，将358pt控制区减至356pt，触发重打/回放横排。原始帧与布局JSON保留于 `output/daily-adaptive-execution-20261006/evidence/R1-candidate1-pro16-baseline/`。
- **根因**：只保护控件自然最小高度，遗漏纵排阈值的2pt余量；纯测试只覆盖默认外框，未覆盖实际加载外框的较窄Z尺寸。
- **处理**：Space回收预算同时保护当前动作排列边界；补真实外框参考输入测试。candidate2的16 Pro原生stage及七个关键控件frame与before一致，17 Pro同批基准通过；candidate3保留此分支并继续核心动作复验。不覆盖candidate1失败证据；R1整体候选是否采用另行记录。
- **另一个证据问题**：candidate1方形UI用例将144逻辑pt直接与iPad缩放窗口live屏幕frame比较，实际124.14导致失败；snapshot中两尺均144且同Y。candidate2分别断言逻辑144与live等长/端点，并同时保存两套frame；此修订不是把原失败记为通过。
- **规则回写**：`20-swiftui-developer.mdc` FL-131：回收剩余空间须保护离散布局阈值；模拟器窗口缩放须区分逻辑与屏幕坐标。

FL-131 / R1证据边界补充：candidate2极小窗口的父VStack AX标识覆盖了返回按钮标识；candidate3改为标题持状态标识、返回独立ID。首次candidate3返回用例又因测试从deeplink根视图启动而没有可pop导航栈，失败保留；h3使用真实训练首页→每日清台→返回路径，600×300与320×760两例均退出0并保存返回首页图。仅证明受控容器返回，不证明系统resize恢复。证据见 `UR-20261006-daily-r1-space.md`、`candidate3-harness3-tour.json`。


## FL-132 — Figma缩放工具验收未覆盖用户普通拖角（2026-10-06，已修复操作结构）

- **现象**：用户普通Resize后，SE方向条外框16×153、内部尺区仍44×174，发生错位。此前只测K缩放不能证明无需快捷键的操作体验。
- **处理**：保留用户布局与90张原始结构备份；用户版1215个控件用独立3倍透明图块、FIT填充、锁定比例。另建精调版恢复1215结构控件/3125文字节点。SVG中间方案丢失杆速圆角，目检后弃用。
- **验证**：桌面普通Move拖角：方向条38.69×153→49×194、杆速44×190→35×152，内容同步，随后恢复。转换/恢复错误0；粗调控件未锁比例0。这里只关闭Figma编辑操作问题，不代表布局被认可或App适配完成。
- **规则回写**：`.agents/skills/table-page-adaptation/SKILL.md` FL-132：按用户实际操作验收，区分粗调图块与完整精调结构；用户确认精调后才进入代码。

FL-132 / C19补充（2026-10-07）：C18遗漏竖向球桌Frame，外框609×1108、内图544×989固定不变。已将用户版9张竖屏球桌改为独立图块；普通拖角实测556×1012后还原609×1108及用户位置，非球桌改动0。规则补充：可拖拽交付盘点包含球桌/场景容器，不只HUD；检查旋转子图与外框是否同步。

FL-132 / C30补充（2026-10-07）：功能状态再次仅交付静态图册，遗漏用户可调整副本。已在用户文件03页新增20张独立FIT图块画板，普通V拖角及移动验收通过并还原；交付入口明确区分“只读图册”和“可调整Figma”，精调源保留矢量/文字。


## FL-132 / C35 — 跨文件图片引用存在不代表资源已复制（2026-10-07）

- 用户发现C34多屏没有文字。源稿图册正常，但目标用户文件44个图片hash中26个在1.2秒检查窗口内无法读取，影响32屏58对象；图层、尺寸、可见性均存在。上轮未全量验证目标文件图片字节与实际渲染，错误地以源稿导出和几何检查代替交付完整性。
- 原位修复：从精调源稿导出75控件及5底图完整PNG字节，通过本地插件createImage直接嵌入用户文件115对象；不依赖跨文件剪贴板异步图片加载。保留当前ID、位置/大小/旋转、透明度、锁定、比例及图层关系，几何差异0；用户其他页不变。
- 复验：全部图片字节可读，错误0；从用户文件实际导出40屏，75控件PNG非空；40屏提示区域目检完整，iPad横屏缺字原位实看恢复。与C34源稿40图对比最大平均通道差0.221/255（栅格化/采样差异），不声称逐像素相同。证据：output/daily-figma-workspace-20261006/c35/。
- 已应用至：.agents/skills/table-page-adaptation/SKILL.md FL-132/C35；tasks/UI-IMPLEMENTATION-SPEC.md Changelog。之后跨文件交付须在目标文件验证图片字节、透明非空和全部状态实际渲染；资源缺失先补字节，不重排用户布局。

## FL-133 — 每日适配恢复候选的安全区与球库命中漏检（2026-10-07，已修复并定向复验）

B1/B2暂停稿恢复时，测试方向类型 `XCUIDeviceOrientation` 不存在，改用UIKit的 `UIDeviceOrientation`；球库父级identifier传播覆盖15个子球的identifier，改为独立透明AX探针。保留失败构建和before-pro xcresult。

r1/r2虽然窗口内断言通过，实图与源代码复核发现底部整体忽略安全区、竖屏操作组偏低；r3小屏单独球库采用过大球径，母球胶囊压住开球入口。修复2D尊重底部安全区、完整操作组围绕桌心且受安全内容边界限制、低矮横屏独立球库预留两侧操作通道；新增球库与开球/打点入口交叉命中断言。此类问题不能用“全在window内”替代safe bounds与跨组相交检查。

另两次测试失败属于测试假设：selection球形中的黑8在桌且尚非法，不是已进袋；短距离打点拖动尚未越过既有52pt移开手指门槛，不能据此断言拖动无响应。按实际规则及手势契约修正测试，不改业务策略来求绿。各轮证据完整保留于 `output/daily-adaptive-v4/B12-resume/`。最终状态见[B1/B2](daily-adaptive/B1.md)。

FL-133追加：iPadOS26窗口模式横屏虽top inset为0且AX在window内，系统窗口控制按钮仍覆盖自定义返回。关闭每日页在Pad上的隐藏状态栏策略，保留系统顶部区域后复验。窄窗测试同时统一使用snapshot逻辑坐标，避免拿缩放后的live window与逻辑球槽frame混比；补整卡落在inner rails及越过52pt门槛的实际拖动检查。

FL-133补充：图册原Pad横竖是浮动窗口，漏做全屏主入口。旋转通过和logical窗口等于屏幕不能证明全屏；应核验live窗口原点/范围与设备像素并实看桌面外边。已在同一r6构建最大化App后补全屏三态（pad-fullscreen-r1，1 UI通过），图册默认全屏、浮窗单独标注；生产代码未改。

FL-133 B3–B7追加：原透明度0端点的XCTest归一化手势停于5%，改为实际滑块越过轨道端点并读回0/100；旧仪表断言用共享6pt间隔推算，与每日4pt不符，改检查实框包含、120/144尺程及击球4pt/60pt关系。最大字号切玩法确认真实超出小屏，增加锚点两侧容量和标题滚动、固定按钮；最大字号菜单测试整屏滑动跳过目标，改有方向的小步拖动并仍要求整行可见及可点击，保留首轮失败。新修复复测状态以B7/B8为准。

FL-133 B8补充：r2/r3确认框边界测试虽通过，实际大字标题仍只露半行；根因是隐藏测量层继承21pt标题槽高度，增加外层fixedSize(vertical:true)后重新测自然高度，常态不变。菜单滚动改按目标差量、慢速并停留后释放，避免惯性使目标反复越过可见边缘；继续保留完整可见/可点要求。

FL-133 / B8续验：最大字号确认标题隐藏副本测量未回传，自动可点仍遮字；改ScrollView内容自然测量并纳入字形框。iPad resize r1系统frame变、内容frame未变，降级为兼容模式证据；补iPad方向后r2因浮窗下错误起点未触发改窗，保留失败；r3真实834×1210→375×675、内部375×655且同场景/意图保持。继续修复系统窗口控件遮挡返回，使用官方corner-aware guide，复验后收口。

FL-133 / B8最终复验：r5真实窗口已验证返回避让；r6浮窗透明度检查发现更多按钮受圆角额外右边距左移6.5pt，面板未同步。r7统一菜单/透明度与导航右边距，保留严格0.5pt对齐断言。Pad竖屏3D快速端点拖动曾停99%，改窗口内慢拖并停留，仍要求精确100%。iOS17两轮在XCTest AX查询时触发XCTAutomationSupport日志高流量隔离回调空指针，保存ips；移除截图采集器对每个装饰节点的重复isHittable查询，实际交互位置仍保留命中断言。以上结果以B8最终复验记录为准，未删除失败证据。

FL-133 / B8返回全屏：同App浮窗最大化后SwiftUI沿用旧top=0/bottom=20，原仅验证全屏启动/单向缩窗未覆盖回程。r10补实时window与geo的safe-area差额、响应UIKit安全区变化；原图与补验保留。r10首个Pad作业安装hash仍旧，主动中断并重跑，不把构建启动时间等同于产物安装身份。


FL-133 / B8回程关闭（r14）：r10–r12桥接window inset、异步重读及重建测量视图均未解决；r13实测UIKit窗口/宿主仍top10而状态栏高32。r14将实测状态栏屏幕带转入UIWindow求交集，只补GeometryReader未消费的顶部量；浮窗交集为空不加空白，最大化标题y32避开状态栏。同PID 22580的scene/coordinator/WindowScene保持，安装包hash一致；r14真实缩窗、双模式透明度/端点/重开、横竖回归通过，原图实看。测量桥不再强制layout或随尺寸重建。详见B8与pad-system/maximize-r14-verification.json。


## FL-134 — P01复用遗漏16槽容量与视觉对照（2026-10-08，待修复）
- 任务/严重程度：P01 C56 / P1布局返工；本轮只分析。
- 现象：SE舞台AX框每日(65,77.5,537,297)、P01(91,108.5,485,268)。同667×375pt，安全区四边0；AX框不是可见桌框像素边界。
- 根因：FoundationReservation仍额外预留两侧旧球翼，16槽最小25pt需要528pt，大于523pt通道，预留两排；Palette实际绘单排。布局单测只有4/5/6/9/15球；7项模板边界对照仅标准手机，遗漏SE。
- 其他差异：原生系统图标与Figma历史图层不同；教学读数缺底板，9°厚薄未命名时连字段名也消失；状态未统一，Figma未计算/8.00与原生就绪/1.50不能作视觉等价比较。
- 处理：撤回首轮视觉通过，保留功能证据；按用户最新范围直接复用每日，仅加左上信息/玩法约束。App/Figma未改，修复未执行。
- 证据：output/table-page-adaptation/P01/c56-native-r01/design-difference-audit.html、design-difference-audit.json；源码8文件hash与integration.json一致。
- 已应用至：.cursor/rules/57-ui-reviewer.mdc FL-134（2026-10-08）；UI-IMPLEMENTATION-SPEC补记。


FL-134 / C56-r02：用户决定取消母球槽后直接复用15槽；保持每日标题容量预算，SE stage恢复(65,77.5,537,297)，最终标准/SE十项AX一致。容量返工项已实测关闭，未把其他Figma/读数反馈一起关闭。证据：output/table-page-adaptation/P01/c56-native-r02/。


### FL-134 / C56-r03 · 共享环境与交付图版本（2026-10-08）

C56-r03：修复共享DailyPanelSurface的深色环境作用范围，覆盖内容与regularMaterial背景；只改1个生产文件。此前每日测试深链默认深色、P01正常入口跟随系统，漏检浅色环境；同机浅色before已在两个消费者复现浅底白字。r02回台图混用标题容量修正前版本，已标历史并重新采集最终构建的2D/3D回台图。

最终build-for-testing成功；4次UI执行通过（标准手机浅色：共享面板巡游＋真实回台/回放/重打；SE浅色、深色各1次共享面板巡游）。巡游覆盖每日/P01两消费者及2D/3D的更多、瞄准子菜单、透明度设置，并断言时间、电量、FPS三元素存在且在窗内。实际原图已目视，面板恢复深色磨砂，3D回台状态完整。gate通过；真机/iPad/最低Runtime本轮未重跑。

已应用至：.cursor/rules/57-ui-reviewer.mdc § FL-134/C56-r03：同系统外观与入口环境对照；材质覆盖环境；最终图册受影响状态必须来自最终构建。证据：output/table-page-adaptation/P01/c56-native-r03/。

## FL-136 — P08a角弧与文字投影错位
- **日期/任务**：2026-10-08 / P08a r02。
- **现象**：首次进入手机/iPad时角弧和文字整体偏向夹角外侧，SE/拖球后正常；原交互UI断言通过没有覆盖标注几何，用户继续指出差异。
- **根因与处理**：DiagramLabelOverlay缓存只记录相机模型和视口，未记录SceneKit实际projectPoint输出；投影提交与页面布局错开时保留旧屏幕坐标。加入实际投影锚点缓存键，保留AD01原字号/弧线算法；增加真实路径端点对当前投影的原生断言和渲染相机变化单测。
- **证据/状态**：r02/annotation-before及放大原图留存；最终检查在r02/final，状态以P08a页面卡为准。
- **规则改进及已应用至**：.cursor/rules/57-ui-reviewer.mdc § FL-136：场景标注验收核对图形锚点与实际投影，不能以标签存在或交互通过代替。

FL-136 / r03续记：补审临时俯视原图发现角度数字缺失。主场景启用自适应标注后隐藏SCNText，临时SCNView复制了隐藏状态，却未挂屏幕标注；主层投影也不能替代临时正交投影。现按渲染层共用DiagramLabelOverlay，补临时层几何与反复进出断言；构建/22单测通过，UI验证结果见P08a卡。已应用至57-ui-reviewer.mdc § FL-136。


### FL-134 / P09a r02 · 只复用基础壳漏掉结果状态和页面容器（2026-10-09）
用户对照AD01指出2D训练线名倒置/大小不一、白线未延伸、结果球杆消失、台面球库尺寸错位。根因为未启用已有自适应教学标注，旧结果hideCueStick与底部ignoresSafeArea继续生效，标题避让整体矩形不同；r01自体布局断言未与参考原生同窗口比较，已知倒置也没有纳入迁移修复。
修复与证据见P09a页面卡/r02；增加初始不泄题→辅助→结果→下一题状态测试、实际投影弧端点断言、AD01同窗口stage/球库槽宽和中线对拍。已应用至57-ui-reviewer.mdc的FL-134/P09a补充及UI-IMPLEMENTATION-SPEC Changelog。


## FL-137 — 现状图册颜色合成与固定系统层误复制（2026-10-09）
- 范围：E02 Figma制作，App代码未改。独审发现P24普通圆底漏乘token alpha而偏深，大屏尾屏不透明状态栏遮罩盖掉原图可见登录/8球，P33 Pad全长稿复制原窗口homebar后落在内容中途。
- 根因：把颜色opacity当替换而非复合；没有区分连续内容与固定视口图层；AX文本占用框误作容器宽度还会放大替代字体换行差异。
- 处理/证据：原导出保留；small/large repair、Pad full homebar定点修复与各主题编辑复原/独审分别在output/app-interface-redesign/E02/r1/figma/evidence和review/figma。最终16状态内容/编辑复原通过，含Pad箭头灰色及large Dark尾屏状态前景定点纠正，已识别硬制作问题关闭，见E02/r1/review/final/review.md；系统字体/符号/玻璃精确视觉仍NOT_PASS。
- 规则改进及已应用至：.cursor/rules/57-ui-reviewer.mdc § FL-137；UI-IMPLEMENTATION-SPEC Changelog。新增尺寸重新核容器、颜色合成和固定层，不能按旧图缩放或以节点存在代替可见内容。

## FL-138 — Figma文件对话框切换未确认导致画布快捷键误触（2026-10-09）
- E03注册插件时在open-panel实际出现前发送前往路径快捷键与路径字符，落入画布造成50说明页E02容器7:1996解组、五Text不透明度0.1及多余ellipse。保留现场JSON；撤回ellipse后按已存源恢复容器9:2003与五个原Text，不删除历史页面稿。
- 恢复r1仍颜色过浅，读回发现opacity0.1；r2精确恢复opacity1。最终PNG字节及RGBA与E02-cover-50.png完全一致，五Text ID保留；容器新ID明确登记并更新当前入口，不伪装旧ID恢复。独审见E03/r1/review，原始修复/检查见figma/evidence/cover-recovery-r2-checks.json。
- 已应用至：.cursor/rules/57-ui-reviewer.mdc § FL-138。进入原生打开/保存对话框、GoToWindow、返回保存页各等待实际AX后再下一步，不跨焦点批量键入路径；保存名只填basename，目录通过GoToWindow设置。发生误触立即停止新制作并对照原图/树恢复。

FL-137 / E03补充：P26 SwiftUI Circle.stroke10以路径居中，Figma Ellipse默认INSIDE使源外径130误成120。r1保留，r2仅六个环strokeAlign改CENTER，尺寸/位置/文案不改；实际树与PNG、双主题编辑复原重新导出，独审见E03/r1/review/figma。规则回写57及UI规范。

FL-137 / E03 sheet补充：P28初稿把统一40pt圆角应用到底边，窗口底部错误露出宿主底色。实际容器(0,62,402,812)实测，原图底部直边；r2仅六sheet底角归零，上角40保留为未实测近似。最终六状态独审及编辑复原通过，见E03/r1/review/final。已应用至57-ui-reviewer.mdc逐角检查及UI规范；不能用顶角推断四角或把宿主ScrollView当sheet内容。

## FL-139 — iPad模拟器方向环境异常与过早归因（2026-10-09）
- P09b首轮iPad横竖通过，复验却持续停在竖屏；仅据布局时entryProbe快照缺少request就推断漏发，证据不足。尝试在首次布局补applyOrientation后仍失败，后续已撤回该改动，QiuJiApp保持原样。
- 诊断记录UISceneErrorDomain Code=101，系统设置为窗口化App；改成全屏仍失败。CUA进一步确认模拟器系统主屏幕也不随旋转转正。重启这台测试模拟器后，主屏幕恢复正常旋转，再以同一生产代码复测；不能为环境异常继续改业务逻辑。
- 改进落实到S5_TrainingPagesLayoutUITests的方向诊断和实际window断言：确认设备/窗口/系统方向三者，不用一个快照断言完整生命周期；保留失败、反证与撤回记录。全屏与窗口化状态分别登记，测试后恢复原窗口化设置。
- 证据：P09b/r01/final-r3、orientation-r4、final-r5、final-r5-fullscreen、final-r6。静止标注诊断陈旧另有明确截图/字段反证，仅补DEBUG探针刷新并保留字体/弧端点断言。结果见P09b页面卡。

FL-139收口：final-r6以原生产代码通过iPad 3D与AD01两项横竖回归；测试全屏幕App，结束后CUA恢复并目视确认原窗口化App。QiuJiApp diff为空；更底层的模拟器旋转失灵原因未确定，不以窗口模式单因解释。

## FL-140 — 3D训练复用遗漏临时2D标准与结果语义（2026-10-09）
- 用户否决r01临时桌尺寸不标准、结果无杆和旧线。根因是把历史实现当业务差异，而没有按已确认2D基准逐状态对拍。
- 修复标准：当前同题/辅助/结果状态保持单一源；临时视角只改变投影，球桌实际投影边界与固定2D同窗口比较；结果必须含共用球杆及标注。输入禁用不等于结果也不可复盘。
- 已应用至：.agents/skills/table-page-adaptation/SKILL.md § FL-140；回归加入同设备真实2D桌框比较及临时辅助开关/结果返回。证据P09b/r02/final，最终10单测/3次UI及原图审查通过，待用户体验。

FL-140复验补充：r02原生图发现仍放大，固定2D参考因opacity保护而不可见，最初仅比较两个错误投影竟通过。AngleQuizReadableFrame.reduce用nextValue直接覆盖，兄弟节点nil清空有效stage；改为每日DailyCameraReadableFrameKey已有的nextValue() ?? value。新增“测量必须存在＋渲染viewport等于实际stage”的独立断言。失败图和测试保留failed-readable-frame，不计通过。

FL-137 / E05补充（2026-10-09）：个人信息四状态12实例的中式台球文字，源AX59.666667pt小于PingFang SC Semibold15自然60pt，HEIGHT误成42pt两行。r1导出与独审保留，r2按实际字体WIDTH_AND_HEIGHT量测60×21，保持中心/y/胶囊几何；实际编辑复原4组通过，修后独审见E05/r1/review/final。已应用至57-ui-reviewer.mdc v0.11及UI规范；普通字体近似不能豁免文字截断。

FL-137 / E06导航渐隐（2026-10-09，三窗口限定复验通过）：小屏r1四个滚动稿的半透明渐变仅覆盖导航条54pt，在窗口y74结束造成头像硬边；clipsContent=false，并非不透明裁切。原生ScrollEdge Backdrop范围与导航条不同，需按真实层级量测背景渐隐范围，底alpha归零仍为材质近似。8个修前Section原样归历史Page14:6854；实际发现透明渐变下BACKGROUND_BLUR仍有矩形边界，最终去模糊保留渐变近似。小屏r2、大屏r1、Pad竖r2共12状态独审通过，Pad横仍待采；精确材质NOT_PASS。已应用至57-ui-reviewer.mdc v0.12及UI规范Changelog。


FL-123 / P02补充（2026-10-09）：普通自由击球首轮功能通过，但把旧BreakControlBar放进台内后产生460pt宽实色条与重复主动作。原图first-functional-run保留，不能以功能绿通过视觉。改用现有左侧重开、右侧开球/完成、设置取消；原开球状态机不变。适配应逐项迁移操作语义，旧容器尺寸不自动成为新模板的合理布局。已应用至table-page-adaptation技能，r2复验进行中。

FL-137 / E07前景来源绑定（2026-10-09，限定闭环）：两主题Login前景视觉几何正确，但sourceMetadata.native误绑下层P29宿主。修为实测前景(0,72,402,802)，宿主独立字段保留。原包/diff保留，astra复核仅metadata变化、70源及8REF字节重验通过；实际Figma尚未执行。已应用至57-ui-reviewer.mdc v0.13及UI规范Changelog。

FL-137 / E08原图误读（2026-10-09）：作者误报两张Dark008无购买栏，独审及主控原图确认完整存在；原票据保留，96份PNG/AX/LLDB未变，N01已独审关闭。另大屏Dark013实际有时间/WiFi/电池，离线package误删仍待复验P01。不可由未注意到或局部预览推断元素不存在；已应用至57-ui-reviewer.mdc v0.14与UI规范。

### FL-123 / P03 · 2026-10-09 · 重摆按钮业务接线
首轮25单测和普通编排UI通过，但试打模式往返后点击“重摆”打开了开球玩法。根因：改到了历史布局同名动作，实际Daily左列仍走普通开球分支。已修改真实入口，并追加“重摆后不得出现开球玩法”断言；首轮失败/AX/视频保留output/table-page-adaptation/P03/r01/first-run-rearrange-failure和failure-attachments。重跑中。

### FL-140 / P04 · 2026-10-09 · 旧教学容器的底部安全区
P04 r6 功能单测与手机/SE/iPad UI通过，但原生图仍出现3D底部地毯条：BTTeachingTablePage将SCNView限制在扣除底部安全区的page中。该视觉轮次撤回，原图保留r6-functional-bottom-carpet-rejected；改为每日/P10同源的background GeometryReader全窗口渲染，2D仍由实测stage定位，补3D实际frame覆盖窗口断言并重跑三个教学消费者。未将“功能测试通过”当作视觉通过。
同批旧相机快照测试沿用observeWholeTable及无帧推进的取样，已改走实际TeachingCameraHost入口并推进rig帧后保留原位置恢复断言，旧失败保留。每日旧测试mode/helper与新菜单关闭入口不一致，修测试入口，不改业务判据。


### 2026-10-09 P05 回放检查补充（FL-140关联）
首轮3单测通过，实际角色指定/清计划通过，角色顺延及重打已达到断言；UI脚本随后误在重打消耗上下文后点击已禁用回放，等待超时，原证据P05/r01/final保留。改为击球→回放→核对当前角色→重打，仍断言重打后回放禁用。源码追查还发现finishPlayback调用loadBoard清空角色；改为复用完整UndoContext保存/恢复回放前现场，原上一杆上下文独立保留，未修改物理/角色滚动规则。r2待验。

FL-139 / 连续推广复审（2026-10-09）：P02–P07旧测试旋转后只验返回竖屏，PNG均为1640×2360，误写横竖通过。P11强横屏断言暴露此问题；撤回跨页横屏结论并补实际window宽高断言。生产方向候选未经构建已撤回，先处理本任务隔离模拟器方向、以相同构建复验；保持失败图与所有旧记录，补验完成再标通过。

FL-137 / E10 Pad宿主补充（2026-10-09）：离线P31宿主40实例漏游客/Pro箭头，圆徽章及Pro星底色token/透明度错，warning的!和about的i内层缺失。r1完整hash保留，r2仅补6个Shape/Vector及8底色/info路径；正文/几何/60REF不变，独立全diff复验通过，见E10/r1/review/prep/pad-r2。应用既有逐元素/颜色合成门禁：宿主可见UI不能因前景是重点而省略，零面积填充不能当可见图标。实际Figma未导，未宣称精确字体/系统材质通过。

方向证据进一步校正：P02原测试确含实际横屏断言，01-standard-2d重新目视是横屏，原结论有效；XCUIScreen PNG存储宽高不能替代显示方向。P07原AX直接证实window仍820×1180，P03–P07补强横屏断言后统一重验。P11同构建重启隔离iPad后9页横竖实际通过，无生产方向修改。

### 连续适配 P12–P15 验证修正（2026-10-09）
首轮照片/编排测试发现共用旧球库token仅暴露Other，缺按钮语义及球在桌上的状态；BTBallPaletteToken补号码/状态/按钮/激活动作，点击和拖动实现保持。训练入口测试仍按旧「自由记录」而当前为trainingHome.freeTraining，已按真实新入口修正。次轮照片跨页断言把编辑器「在桌上」套到自由走位的「本轮可击打」，修正为目标页语义；训练选择器搜索态隐藏导航完成，补收键盘/实际已选断言及原生下拉关闭。立即截图曾采到导航过渡帧，补等待稳定后采集；不是成品布局证据。原始失败保留output/table-page-adaptation/P12/r01/final与final-r2，生产业务断言不放宽。

P12–P15末轮补充：训练记录实际已自动弹选择器且球台默认展开，测试移除穿透点击与反向收起；手机/iPad/SE均通过。SE内部目录长滑掠过c065，r4/r5失败和原生滚动诊断图保留，改短距离拖动再验，不改生产目录。iPad实际方向7项及深色最大普通字号3页均通过。

P14原生末检发现轨迹chip与点换/打点列重叠（手机与SE），不能仅凭动作测试通过交付。沿既有更多→显示收纳轨迹三档，同组件/偏好/重算接线保持，三设备追加菜单切换与偏好循环恢复验证，证据P12/r01/final-r7。

P14菜单回归：UIKit原生菜单不导出SwiftUI accessibilityValue，r7以空值比较失败；原生菜单实际显示轨迹标签并导出对应systemImage，r8据三档唯一图标验证变化并循环恢复偏好，未改生产逻辑。

FL-137 / E12同名节点与AX归属补充（2026-10-09，修订待独审）：离线r1漏固定背景、菜单/卡片圆角/导航色与正文缩进；r2递归按“自由训练”名称修改浮钮，误改同名quickStartBanner正文8处，r3保留而另出r4恢复正文。另卡片按二维位置吸收AX文本会把覆盖其上的固定浮钮收作caption；r4改为实际AX后代归属并逐卡证明，旧各版/原图保留。已应用57-ui-reviewer v0.15及UI规范：局部修订必须限定祖先、业务角色与完整源对象，不能仅按名字或画面重叠改层；“系统近似”不能豁免左右结构、展开方向或可见文案。未宣称r4通过/Figma完成。

FL-137 / E12 r4验收更正（2026-10-09）：继续E15小屏审时发现共享课程轨道少计stage内层8pt，E12旧r4 LIMITED_PASS撤回并保留原报告，新r5/小屏r3按stage right−inner12−xs4修线/圆点。属于审查漏项，不以历史通过豁免；r5仍待独审，实际Figma未导。

FL-137 / E15元数据与E16原生覆盖补充（2026-10-09）：E15大/小屏renderer沿用E12批次标记，两处已另出large-r2/small-r4修为E15，输入/DATA不变并独立逐字核验，旧版保留，实际Figma未执行。E16小屏浅色理论首屏030正确，但下一拖动后033/036/039原图与AX已回Home，未验证页身份的旧循环错误沿用P17标签；这些原图全部保留并排除，实际原因未知，不推断已修App。另默认列表offset0→661.5超过有效视窗504，旧首尾稳定不能声称连续覆盖。新采集脚本每图核实际六个分类控件及排除Home身份，按实测有效高限制相邻offset差，采用短慢拖动重新取证；脚本准备不代表复采通过。

FL-137 / E14–E17采集补充（2026-10-09）：P14旧连续图的915pt等大步超过692pt可见主窗，实际图中有卡片漏段，保留PARTIAL并另短步采；P16 r3两主题到实测tail后回顶发生Lazy布局回弹，API即时after不等于下一帧offset，返回未验。E17 runner r1/r2独审发现日志缓冲无界/MCP失败丢票据/全文LLDB回显触发BLOCK误判；root E16 r2也因该回显误判停止，实际返回21825字符未截断，r3只解析真实char*返回且保留容量守卫。原失败不覆盖。已应用至57-ui-reviewer.mdc及UI-IMPLEMENTATION-SPEC的采集证据门槛；不修App来迎合图册采集。

FL-137 / E17 pilot-r1补充：首次练习Tab点击前frame JSON键序误判，0图；旧证据保留。根因是stringify对象键序与几何相等混淆，r6逐字段有限数值+唯一role/id守卫待新实跑，不删除守卫。规则已应用57-ui-reviewer v0.17。

FL-137 / E16键盘边界（2026-10-09）：small-r2系统键帽误列可编辑，被root按PLAN§4.1打回；r3删69系统节点，保留原始截图REF和原App72节点，内部滚动几何不变，外clip标识真实系统遮挡。astra增量边界独审通过，完整层源仍待审。已应用57-ui-reviewer v0.19；无App源码改动。

FL-137 / E17 r8返回协议（2026-10-09）：新增frameActual/Expected后缀未同步lldb-return消费者，root制作与独审漏项导致真实pilot-r4 invalid offset protocol；0图，旧证据和旧许可失效说明保留。r9经真实stdout→真实decoder→实际offset方法→receipt序列化端到端重放再许可；合成延迟仅反例，不代替真实原生观测。

FL-137 / E16卡片可见viewport（2026-10-09）：Pad制层复查发现旧三手机开发卡将aspectFill图像/owner扩展AX联合框当实际卡框；独审确认42实例（三包各14含菜单2），真实cell x88、宽小131.5/标准145/大164，旧union x80/79/77.6667、宽147.5/163/184.6667。源固定4:3 cover+overlay.clipped的可见高度应98.625/108.75/123，非unionWidth×.75。原生截图/采集通过不撤；旧层源审查漏项保留、三包暂停导入，通用sourceclip修复与同类筛查进行中。证据E16/r1/review/prep/card-viewport-correction；已应用57-ui-reviewer v0.21，实际Figma未受影响。

FL-137 / E16 Pad导航归属（2026-10-09）：r2把UITabBar整体当系统REF，遗漏五个App Tab可编辑文字与选中状态；独审据真实原图/源UILabel确认不完整，r2保留不登记。新r3补36viewport共252导航Text/Shape，Pad原图无图标未虚构；修Frame611→实际870及旧phone083→Pad019/137来源口径。独审待复核，实际Figma未执行。已应用57-ui-reviewer v0.22，系统材质近似不能豁免App定义导航。

FL-137 / 采集器资源所有权（2026-10-09）：E16 Pad横r1离线独审发现preflight/初始Shutdown断言失败时finally仍会shutdown；root同类检查发现未运行E14小屏r2及E17 boot失败分支。旧版本保留暂停后续运行，不改活跃进程。E14r3、Pad横r2、E17r15/r16仅在本轮simctl boot成功返回后取得cleanup资格，安装票据另须本轮安装成功；未取得ownership只读记录state。实际AST mock前置失败/boot失败均不terminate/shutdown，取得ownership后的异常仍清理；增量独审均通过，真实试采另验。已应用57-ui-reviewer v0.23。


## FL-141 — 跨页继承漏核有效标准与异常交付图（2026-10-09，本轮整改已交付，保留证据限制）

- **任务**：每日核心模板跨页推广33页/464图复审；详见[总报告](ui-reviews/UR-20261009-daily-standard-SUMMARY.md)。
- **现象**：P04–P07保留黑底胶囊状态、共享容器漏传当前尺寸、部分双尺/禁用外观不同；P09/P10普通动作常绿。另P14b-09（final-r8）iPad空台舞台全黑，P15a-16（final-r3）详情→试打桌严重越界，旧“原图已审/定向完成”未排除此类异常。
- **严重程度**：两张核心主体异常图为P1交付失败；其余视觉继承项为P2。未证明两张图对应持续生产故障、崩溃或当前工作树必然复现。
- **已确认原因与边界**：共享组件调用仍使用默认/旧参数，且普通消息与教学读数/主动确认语义未逐状态核对；源码支持此实现差异。初审时两张异常图根因未知；后续P15已通过运行时框测量定位并修复，P14仍未复现，不能猜测归因。
- **当前处理**：3个GPT-6-astra完成33份报告和464条覆盖，主控原图独立复核主要项；输入440内容hash、28条意见覆盖和本地证据链接已校验。用户426通过/28修改/10待审快照不更改；原图不替换。
- **整改回执**：全部修复批次已合入、真实模拟器复验及前后图册已交付，见table-page-adaptation/REPAIR-SUMMARY-20261009.md。P15宿主坐标负偏移已复现修正；P14历史黑图当前未复现，补有效原生证据而不宣称根因修复。P02和局同态、P11-5局部说明与真机/无障碍覆盖限制继续保留；用户认可未自动改变。
- **规则改进**：按组件版本与消息语义验继承；调用共享组件仍检查非默认参数；图册逐ID核实真实状态与主体，不能以测试通过/用户approved代替视觉审查，也不能以源码风险冒充显态截图。
- **已应用至**：`.cursor/rules/57-ui-reviewer.mdc` § FL-141；本轮总报告、PLAN/REVIEWS/PROGRESS。用户新增标题、长按、3D编辑与主题要求分开记录，不倒推为旧标准违规。

### FL-141 补充 · P14b 横竖屏追加适配（2026-10-09）
- 本轮新引入缺陷：把零距离拖拽立即微移的共享按钮放入窄滚动工具列，SE中心滑动被按钮吞掉，最末方向屏外难以到达。改为本页原生tap/long-press区分，44pt与0.5mm保留；测试必须同时验证中心滚动不改球位、单步精度、长按连续及松手停止。
- 中间UIKit桥长按两轮零位移保留；加入事件追踪后成功不能倒推唯一根因。最终正常与审计使用相同delegate、以无trace的markers流程验收。详情与每轮日志见output/table-page-adaptation/P14/r02/REVISIONS.md。
- 独审发现r4 empty为旋转中间帧，原图保留且不进入最终对比；新增布局连续稳定后采图，并逐张核验最终截图。测试通过不能自动认证入场帧已稳定。
- 已应用至tasks/UI-IMPLEMENTATION-SPEC.md的P14b合同、DailyStandardQuizEditorUITests及本轮报告；最终回执随REPORT登记，不改用户旧审批。

FL-137 / E17 Pad系统枚举误映射（2026-10-09）：Pad竖Light新基线首轮session99218因工具将UIUserInterfaceIdiomPad写为2而0PNG停止；真实0017返回orientation1/idiom1/keyWindow1/834×1210，本机SDK UIDevice.h22–30明确Unspecified−1→Phone0→Pad1→TV2。producer与独审mock沿用同一错值，离线自洽不构成平台语义证据。App源/App3/1180bundle/ownedShutdown四finally均通过，不能称App失败或清理失败。原票与raw保留；新helper合同/source-resource/consumer须一致更正并以SDK原件+本次raw端到端重放，新票新output重试。已应用50-qa-reviewer.mdc；本包不改App。

FL-137 / E17 Pad未实证分支（2026-10-10）：MCP父子ref修订r4签票并启动后，producer/独审发现额外single分支缺同PID复核，实际生产重建反例可接受错误PID。原票在HOLD到达前已消费；root与astra即时核实际0020只走严格pair/samePID/同frame，保留原运行完成5PNG/Back/四收尾，再独审事实，不将未触发分支伪称本轮App故障。后续r4停用，新Lightr5/Darkr4删除未实证single；新分支不以推测兼容性加入。已应用50-qa-reviewer.mdc。


FL-137 / 新基线采集工具错误分层补充（2026-10-10）：Pad横Light本态strictpair与工具tap返回成功，但前后原AX仍训练页，六分类守卫正确停止；原因尚未证明，独立XCTest语义辅助器仅构建/源码审通过，正式运行另验。P12/P13各自12份原AX纯重放实际identity都因正文402⅓/窗口402触发BLOCK_PAGE_BODY_WINDOW，旧循环误包为stability错误；不能据此称App不稳定。三轮0PNG与source/App3/bundle/ownedShutdown四收尾全真分别保留。P05smallLight H2两个JS可见窗口不一致已在运行前阻断，H3修后双consumer实际边界重放通过。已应用至 `.cursor/rules/50-qa-reviewer.mdc` v0.3：输入效果/实际守卫/独立finally分列，窗口相关修订覆盖真实跨语言消费链。App源/API未改；实际页面修复不作为本批结论。

### FL-142 · E17 采集包生成与真实消费者连通（2026-10-10）
- **任务/状态**：全App现状图册E17；✅本轮生成/消费者/诊断日志工具返工验证完成。P17标准Light、P14大屏浅深、P15小屏Light新输出均独审通过；旧失败不改写，系统服务异常根因仍UNKNOWN。后续页面和Figma验收继续。
- **现象/根因**：P17 identity校验后漏返回proof，enter取None失败；局部修复又被真正body消费者发现sources只有path而缺frozen、绑定仍沿用402⅓。P14大屏由375→440的文本替换误改SHA尾部，真实来源检查正确拒绝。通用path/sha256/bytes递归和孤立helper通过未覆盖实际调用链。
- **处理/证据**：失败0PNG原件与旧票保留；source/App3/bundle/Shutdown分别实核通过。新源合同与runtime分版本，独立重放真实identity→enter及native→verify_body_sources→fresh_identity→select_main链和错身份/错hash/错原生反例。见output/app-interface-redesign/E17/r1/review/native/p18-17-standard-light-fresh-r1-failure、p18-14-large-light-fresh-r1-failure及review/prep/p18-17-standard-light-fresh-ownbody-runner-r3-late-hold。
- **规则改进/已应用至**：.cursor/rules/00-orchestrator.mdc § FL-142；tasks/UI-IMPLEMENTATION-SPEC.md Changelog。只影响图册采集与验收工作流，App组件API、产品布局未改。

FL-142补充（2026-10-10）：P15小屏Light原生仅1PNG后160秒LLDB超时；旧command未保存TimeoutExpired部分输出，后续安装查询失败覆盖外层run错误。原failure.json/原finally保留。新工具仅加强stdout/stderr原字节及primary/secondary、各收尾独立记录，不增超时或自动重试。系统服务崩溃报告与超时时序不能证明因果；缓存App3/ownedPID退出/无本轮debugger等独立资源补证经审只允许下一独立scope，不将失败改为完整通过。证据见E17/r1/review/native/p18-15-small-light-fresh-r1-failure；已应用至00-orchestrator.mdc FL-142及UI规范Changelog。

FL-142验证补记（2026-10-10 08:03）：P17标准Light13PNG（review/native/p18-17-standard-light-fresh-r3）、P14大屏浅深各11PNG（p18-14-large-{light,dark}-fresh-r2）、P15小屏Light14PNG（p18-15-small-light-fresh-r2，15be52e2）均在E17/r1获独立完整原生验收，四项收尾全真。日志3类超时原字节/完整run多故障模型及新版实际成功链分别验证，未增160秒或自动重试。此为采集工具返工完成，不证明原CoreSimulatorService故障已根治、也不代表App或Figma精确视觉验收。旧运行和未消费superseded候选继续封存。

FL-142 Pad增量返工（2026-10-10 08:18，⚠️）：P14PadportraitLight discovery fresh-r2实际E17_ORIENTATION新返回行未被decode_return完整协议接受，orient_portrait尚未进入方向语义验收即拒，0PNG。原源/App3/bundle/ownedShutdown四项真，run错误单独保留。手机已完成验证仍有效；Pad新protocol消费者整链须用本次raw严格复现修订，未知line仍拒，另新票/新输出；未用其他Pad票HOLD，不声称App几何失败。已应用至00-orchestrator.mdc FL-142 v3；UI规范Changelog同步。

FL-142 Pad入口补充（2026-10-10 08:35，⚠️）：横Light fresh-r3在卡片helper执行前拒绝，实际0030标签为“01、瞄准原理、从切球角找瞄准点”，旧Python合同及Swift辅助器遗漏序号前缀；type/role/PID/enabled均符合。原0PNG失败及四项收尾真分开保留，Dark旧票未用HOLD。新helper仅按实际组合语义修订，独立generic编译及56产品hash有限通过，尚未实际导航；逐项guard错误须明确字段/实值，禁止凭短标题猜完整AXLabel。已应用至00-orchestrator.mdc FL-142 v4；UI规范Changelog同步。

FL-142 Pad完整链补充（2026-10-10 08:50，⚠️）：P14竖Light full的enter未调用已有verify_default，capture写来源记录时default_proof属性缺失；已有PNG但无完整manifest/slot，不计全态完成。首帧前方法存在不等于生产调用已连通；下一候选须用真实entry AX经默认状态记录→capture/provenance→cover返回整链验证，禁止手塞空proof通过。原四项收尾全真，Dark同链未消费票HOLD，新票新输出。已应用至00-orchestrator.mdc FL-142 v5；UI规范同步。

### FL-143 · Figma同文件链接读回类型规范化（2026-10-10）
- **现象/原因**：70目录add-only实际向Text写同文件URL，getRangeHyperlink返回NODE1001:4，旧URL-only相等门禁拒绝。链接目标未证错误，消费者对平台合法规范化的语义假设不全。
- **处置/证据**：原回执8493a5dc及票保留；独审a265efdabea60e898f29e5b20fd5bd6b26542051bd1d7a068f75c40d424a3f66确认13owned全回滚、00空、selection恢复，120section/60EDITABLE已采元数据前后等。未重新核旧60深层属性/PNG，history仅roster。新r3限定同文件/同实际sectionID的URL或NODE等价，错file/node仍拒；待新票实跑。
- **已应用至**：.cursor/rules/00-orchestrator.mdc § FL-143（2026-10-10）；tasks/UI-IMPLEMENTATION-SPEC.md Changelog。仅制作工具，App未改。

FL-142 CLI入口补充（2026-10-10 09:43，⚠️）：P14Pad横Light full fresh-r1实际run-start max_views=1；main仍保留发现模式default1及assert==1，cover首图后即退出，不是滚动停滞。原1PNG/不完整尾保留，资源独审b322203c确认四项收尾与实际Shutdown，可接独立scope。新候选必须从真实argv→main参数→Runner→cover完整验证模式转换；禁止仅fixture自设max_views绕过入口。已核另四个已staged P15大屏/P16小屏full入口default120且>=2，未受同遗留影响。已应用至00-orchestrator.mdc FL-142 v6；UI规范Changelog。App未改。

FL-143实际读回补记（2026-10-10 09:43）：r3实际60NODE均与同文件准确section一致，72owned创建、selection恢复及旧业务roster前后等获独审4effb4a9；同文件链接问题已实际验证修复。目录另有视觉HOLD：Text为NONE/height30，标题与副标题render叠6.544pt，备份段与后标题叠13.602pt；67,037,143B/184CRC修前.fig保留。只修owned目录，以真实HEIGHT和renderBounds推进，不改字体大小和60目标，不提升业务深树/PNG验收。已应用至00-orchestrator.mdc FL-143 v2；UI规范Changelog。

FL-143 v3（2026-10-10 10:10）：40首态renderer直接赋历史DROP_SHADOW，缺API必填blendMode而部分创建。原Section3:2/Frame3:3/背景3:4已只读取证，禁止盲重导或删除；先按精确源语义补字段，并让顶层异常保留结构化现场回执。70流布局前range guard另拒，实际只读确认无链接Text的property/styled为null而range返回number1，必须按实证ID与完整styled覆盖联合判定，未知组合仍拒。30五组17副标题把AX紧字框当单行容器，须据自身HStack末Spacer/右界测自然单行容量，不缩字号。仅图册工具，App未改。已应用00-orchestrator.mdc FL-143 v3与UI规范。

FL-137 / P15大屏裁片比例（2026-10-10 10:10）：大屏1320×2868/440×956实际3×，层r1继承2×裁框而截入正文。原始全图/完整原生验收不受影响，r1保留HOLD，新r2按自身比例重导5教学图与20系统裁片待审。已应用57-ui-reviewer.mdc裁片比例补充；RGBA矩形相等不能替代内容边界目视。

### FL-143 续记 v4 · 2026-10-10 · Figma同ID入口与不可变证据
- 30/40同ID多注册入口出现选中路径与实际返回旧runtime不一致；原错误回执保留，不归因于时钟。两域分别归档4/2已观察code+manifest并统一审定字节，30定点修订/40首态实际成功。
- 30 CmdK未开搜索时数字30短暂更改6:340 opacity，立即Undo；独立32树前后等与opacity1证实复原，不当作原本无改动。
- 规则改进与已应用至：`.cursor/rules/00-orchestrator.mdc` FL-143 v4；immutable producer、实际runtimeTag、焦点核验与新鲜proof不可修改。

### FL-143 续记 v5 · 2026-10-10 · 背景矢量坐标与实际缩放

30首态真实路径读回确认：历史绝对M/L小线段在赋vectorPaths后被resize至整窗，58线几何失真，非17caption修复引入。源扫描18包118状态/6788实例存在同类风险；仅已实测30首态确认实际缺陷，其余按源风险阻断，不撤回无证据关联的既有通过状态。修订须从本包源锚还原局部path+position，以端点与bounds检验，Float32容差来自实际平台精度；模型setter不得无操作冒充API resize。其他Text/SF/媒体/REF保持深等，旧源和实际修前件保留；source-only模型通过仍须实际API树/PNG复验。已应用至00-orchestrator.mdc FL-143 v5及UI规范Changelog。修订台账output/app-interface-redesign/geometry-repair-ledger-r1.json；30已点击修复因锁屏结果UNKNOWN，不能重跑或提前计通过。

### FL-143 续记 v6 · 2026-10-10 · 动态API与同尺度保护

FL-143 v6（2026-10-10）：dynamic-page运行时禁止同步vectorNetwork赋值，使用并等待setVectorNetworkAsync；写vectorPaths可重置端点样式，须按实际读回恢复并核ROUND cap/join与Float32端点。代理不可变API对象可能违反Proxy get不变量，应以显式facade包装所需成员。历史PNG比较必须绑定原始export配置；SCALE1与SCALE2不等不是内容改动证据，先只读双尺度验证，再保持同尺度严格比较。失败回滚需完整tree/PNG证据，已恢复旧失败基线不等于修复成功。

30 r6实际6c1b4db0已整态验收；40历史只读5ba38c18确认SCALE差异，P20Light实际a9e53aa1通过；20 Proxy改facade后导入成功，但独立字体换行HOLD仍保留。旧UNKNOWN和失败描述为历史，不覆盖。已应用至00-orchestrator.mdc FL-143 v6及UI规范Changelog。

### FL-143 续记 v7 · 2026-10-10 · 批次握手与失败可见性（待恢复验证）

10标准剩余十态r2实际首态P13Light回执/五图独审通过；磁盘保存后点击一次Continue，随后下载仍首态文件名，第二态与IndexedDB真实结果UNKNOWN，禁止重跑。静态独审确认：UI用隐式全局status.textContent；下载按钮仅按needsPersistence放开继续，未核实际persisted/stopped；停止后waiting保留使下载仍仅旧回执，外层错误不可见。上述是源缺口，尚不能推为本次具体根因。只读恢复前中央173不加首态。证据：output/app-interface-redesign/E12/r1/review/figma/domain10-standard-remaining-ten-import-batch-actual-r1/handshake-static-diagnostic.json 与 post-continue-registration-hold.json。

强制后续：DOM控件显式getElementById；始终能保存包含outer status/errors和当前态的诊断；只在实际保存握手满足且无stopped时允许续步；覆盖ACK拒绝/延迟及真实window.status全局模型。失败原producer/票/回执保持不可变，用新只读恢复锁定实际已建，再按remaining-only新scope续步，不把模型当实际持久化。已应用至.cursor/rules/00-orchestrator.mdc FL-143 v7及UI规范Changelog；App源码未改。

FL-143 v8（2026-10-10）：外部编辑器在单次执行中崩溃且无回执时，保留已消费票、最后状态与partial未知边界，先恢复标签页再以新scope只读发现，禁止重跑或把可见图层当验收。大载荷的源码模型不证明平台内存/序列化可承受；先逐段取证与降低重复持有，若改用摘要保护，须保留精确规范化、尺寸和独立标准hash交叉验证，不降旧图层/PNG/媒体不变护栏。此次149.9MB producer与崩溃同现，尚未证明内存为根因。

### FL-144 · 渲染诊断回放球心高度传参错误（2026-10-11）
- 用户指出r6开球时球嵌入球桌；诊断DynamicSequence给TrajectoryPlayback.surfaceY传scene.surfaceY，而生产launchBalls传scene.surfaceY+R。回放器把平面球心直接置为该参数，导致下沉28.575mm。
- 已读过的几何技能DR-294已明确该契约，执行时仍遗漏；仅检查A/B像素相等，未先检查场景物理有效性，错误画面被双方共同复现，不能算正常画质通过。
- r6动态验收/计时结论撤回，持续段PID2031已停止；raw和旧源码保留、报告标INVALIDATED。r5静态不受此路径影响。
- 修复移至r7：按正式调用传球心高度；逐帧验证未落袋球底=台呢面；真实旧错误调用必须被同一断言拒绝；新图核验后重新计时。当前待构建/真机复验，生产未改。
- 已应用至：.cursor/skills/geometry-spatial-reasoning/SKILL.md § FL-144（2026-10-11）；tasks/UI-IMPLEMENTATION-SPEC.md Changelog同步。

FL-144修复补证（2026-10-11）：r7构建重试BUILD SUCCEEDED；真机7680次平面球心高度检查最大误差0，旧错误调用被拒绝；50个动态时刻A/B/返回R共150图逐像素一致，初始和击球后原图实看无嵌入。首轮复制脚本残留r6源路径，因heightContract缺失被拒绝；错误副本单列保留，已修copy源及runID/heightContract后置守卫，重新读取同一次r7运行并核实，未重跑负载。高度缺陷已修复，性能重测/持续段及正式页面验收仍单列。

### FL-145 · 名称全选以单设备一次成功代替跨设备交互闭环（2026-10-12）
- APP-I034 r2使用SwiftUI TextField全局通知+AX过滤+异步全选；SE一次成功后交付，用户四手机与真机复现键盘/选区问题。局部实测范围虽有说明，但首次、重入与设备差异覆盖不足，不能把软件键盘异常全部归因模拟器。
- r3改局部UIKit字段首次点击独占、显式becomeFirstResponder与selectedTextRange；编辑中不重选，组合草稿同步。三台手机原生检查与真机安装完成，02控制缺口/真机用户验收仍未闭环。
- 已应用至：.cursor/rules/20-swiftui-developer.mdc DR-376 r3；后续分别记录焦点、可见键盘、完整选区、替换/追加、组词与重入，禁止用安装或单次选区代替交互通过。

### FL-146 · 隐藏标签的UI断言混淆对象存在与可见（2026-10-13）
- 角度页线条开关UI测试用exists断言隐藏文字消失；UILabel已隐藏但XCTest仍检出对象，连续失败。实际原图与单测isHidden确认显示正确。
- 改为等待hittable状态，并保留菜单选中状态、UILabel.isHidden与截图交叉证据；最终重跑暂被其它会话PlanThree编译中间态阻断，未记通过。
- 已应用至：.cursor/rules/55-test-engineer.mdc；证据见UR-20261013-angle-assists.md追加章节。

### FL-147 · 整页触摸监听拦截内部滚动与滑块（2026-10-13）
- B05为聚合活动在球桌页根部增加minimumDistance=0的DragGesture；SE/iOS17复现编排菜单多次滑动仍在顶部、透明度滑块不变。r1失败结果与原图保留在remaining-20261013/B09。
- 已将活动收集限定到方向尺原生生命周期、杆速拖动回调、打点盘自身；菜单/滚动区不参与整页识别。方向活动经环境回调传回宿主，布局数值对象保持Equatable。SE/iOS17 se-r5编排菜单滚动及完整录杆回放通过，se-r7五页×2D/3D透明度端点调节通过；中点原生拖动53%的测试定位误差单列，不冒称精确50%。连续拖动与跨尺寸扩展仍在B09。
- 已应用至：.cursor/rules/20-swiftui-developer.mdc；新活动监听必须同时回归内层ScrollView、Slider与取消路径，不能只验证点击。

### FL-148 · 导航验证必须先区分正式路由与旧直达宿主（2026-10-13）
- SE/iOS17旧`-deeplink.drillDetail`把详情放在NavigationStack根部，进入试打后反复重建（r12诊断中DrillDetailView的`@self changed`超过一万次）。r9–r13旧入口失败全部保留；dismiss变化不能独立证明其是根因。
- r13同构建、同设备从动作库真实点击进入试打并返回通过（17.613秒；准确计时以se-r13.log为准）。单次进入对照证明此前失败范围不能直接归为正式入口故障；se-r15正式点击路径的播放/暂停、方向请求及十次往返已通过（72.614秒）；手机详情受其既有竖屏约束，实际双向旋转另由iPad覆盖。
- 未奏效的返回闭包、局部dismiss、隐藏工具栏删改及Root静态入口候选均已撤回。完整用例改为从动作库真实点击进入；已有liveReview路由注入在r14未到详情页，也不计通过；未删除功能断言。增加tearDown终止本用例App，避免挂起进程污染后继用例。
- 已应用至：`.cursor/rules/55-test-engineer.mdc`；报告须区分旧测试宿主失败与正式入口的实际范围。不得把不可交互截图或强制终止后的用例记通过。

### FL-149 · 最大字号信息越界挤掉特写（2026-10-13）
- B09/SE深色AXXXL真实截图与AX显示打三status高116.5pt、角色说明高290.5pt，后者延至375pt窗口外；特写避让真实文字后无可用位置。r17透明度操作通过不代表整页视觉通过。
- 共享信息层按台面容量保留默认特写直径及间距，超过可用高度时滚动完整文字；不缩字、不隐藏必要说明。特写保护信息视口，而非被裁剪的全部滚动内容。菜单测试先真实滚入可见区域。r26/SE深色最大字号完整3页特写与后台恢复通过（136.971秒），打三末尾说明真实滚动可达；10张原图已目视。标准字号跨设备回归仍在B09。
- r28普通字号防守再次暴露特写缺失：整个分配宽度被误作障碍。r29改为内容Anchor与实际视口的交集，排除空白区域；SE普通2D r30、3D r31、深色最大字号三页和五页透明度r31，以及标准手机/iPad横屏2D/3D均通过。旧r26只作为当时构建证据，不替代新版本复验。iPad竖屏r32三页2D/3D及恢复通过，原生图已核对，详见实施报告。
- 已应用至：.cursor/rules/20-swiftui-developer.mdc § FL-149；UI-IMPLEMENTATION-SPEC Changelog同步。
- r28补充：SE普通字号防守2D仍无特写。原生图文字仅居中约173.5pt，而SwiftUI外层滚动视口占整条宽度；过度保护空白可能排除合法位置。r29改用真实内容Anchor与视口交集，仅保护可见文字；保留字号与滚动，不放宽球/瞄准线保护。对应测试显式固定2D/3D，拒绝继承上次镜头造成误标，跨尺寸复验中。

### FL-150 · 静态桌复用不能重写已生成的袋口主题/角色材质（2026-10-14）
- 优化中间版 `output/table-runtime-20261013/after/tryout/inside-2.png` 对照 before 同页，袋口从默认浅色变为原始棕色。旧测试覆盖切主题再恢复，但未覆盖同主题连续复用；后者因 `applyTableStyle` 的同值短路未重建已被灯光覆盖的 shader。
- 修正：重新安装新场景灯光期间，将已完成主题/角色处理的 PocketLeatherMarker 暂时从遍历树移出，之后装回；不重建几何、不改调色、不改球形。新增全部袋口主题/角色 shader 同值复用检查；修复后 38 项单测通过，最终原生五页对照与混合进退记录在 after-final/，中间版数据保留且不作为最终交付。
- 另一个测试夹具问题：共享缓存活动计数受先前播放测试的窗口生命周期影响，组合测试失败；改用独立管理器检查代号/过期协议，真实 scene 析构另有弱引用测试，未取消活动页面保护条件。失败原件 `after/unit-final.log` 保留。
- 已应用至：`.cursor/rules/20-swiftui-developer.mdc`（FL-150）；`RenderQualityV62Tests` 新增同主题和切主题两条路径。

### FL-151 · 后台返回检查不能读取已关闭菜单内的元素（2026-10-14）
- 本轮 `DailyAdaptivePanelUITests/testV4BackgroundRestoresParametersAndRenderer` 的 `mode()` helper已关闭菜单，返回后直接读取其中的cameraMode按钮，XCTest报No matches found。此前球形参数与rendererID断言已通过；该失败不能直接归类为后台状态丢失。
- 修正为先打开菜单，等待按钮出现后只读当前值，再关菜单；不调用可能改写模式的helper来“验证”模式，保留原参数与renderer身份检查。初轮ui/test.log失败保留，ui-background/test.log的2D/3D补验通过；生产二进制保持6eb3f97c...。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` FL-151。完整证据在output/table-runtime-20261013。

### FL-152 · 提示为空时不能丢失球桌取景几何（2026-10-14）
- 信息精简第1批候选在正常无提示状态下，2D台面消失，求解/菜单等AX操作仍能通过。目视 `candidate-before-viewport-fix/phone/planthree-initial.png` 发现；旧有取景frame偏好挂在状态Group上，Group没有子视图时不再发出偏好，cameraReadableFrame变nil，触发旧2D透明规则。
- 修复：取景区域保留独立透明布局容器，消息有无不决定相机可读区域；不改变球桌尺寸或镜头算法。UI截图检查增加台呢绿色像素最低占比，以拒绝“控件存在但球桌未渲染”的图；仍逐图目视，不把颜色断言替代视觉验收。
- 修复候选与自动化菜单命中失败原件保留在 `output/information-simplification-20261014/`，最终三设备复验通过，验证记录见[本轮UI报告](ui-reviews/UR-20261014-planning-information.md)。
- 已应用至：`.cursor/rules/20-swiftui-developer.mdc` FL-152；`tasks/UI-IMPLEMENTATION-SPEC.md` changelog。


### FL-153 · 序列镜头不能遗漏作者重新摆球（2026-10-14）
- 用户反馈r1“不同母球位置、击打同一目标球”无法继续：目标球首杆进袋后，播放器直接从实停盘面求下一杆，误报缺球。r1的20单测／3UI通过不能代表覆盖独立首杆组；以连续4杆代替独立8杆验收遗漏了内容语义。
- 修正：相邻保存after/before区分连续走位与作者重新摆球；后者必须先在原机位完成新球形（含重新出现的目标球），然后才转第三人称。实际物理漂移不能用来判定作者摆球。球形移动／淡入淡出和转镜分别可暂停；连续走位保留实际停点与姿态。
- 已应用至：`.cursor/skills/swiftui-design-system/SKILL.md` DR-392 r2、UI-IMPLEMENTATION-SPEC；新增真实SceneKit完整8杆与原生UI8杆检查，验证状态见任务报告。


### FL-154 · 原生Menu的AX全文不等于可见全文（2026-10-14）
- 防守当前选择摘要用一个三行Text，SE上被原生菜单截为两行，球数和球号不可见；AX仍返回完整字符串，存在性断言通过。原件：output/information-simplification-20261014/snooker-targets-truncated.png。
- 将首碰、对方球组/数量、球号拆成独立菜单项，重新在同一小屏截图验证。全文长说明继续进入滚动sheet，避免在原生菜单内堆长段落。
- 已应用至：.cursor/rules/20-swiftui-developer.mdc FL-154。

FL-153 r3（2026-10-14）：用户指出详情修正没有覆盖“上手试打→序列”。根因是将动作库序列等同于详情播放器，遗漏PositionPlayViewModel独立消费者。补共享SequenceSceneTransition，并分别通过真实入口验收；详情测试不得代表试打。回写swiftui-design-system／DR-392，r3结果见任务卡。

### FL-155 · macOS进程列截断导致模拟器占用漏检（2026-10-14）
- 现象：`ps -axo pid=,comm=,args=` 将comm截为`/Applications/Xc`，按basename匹配xcodebuild会漏检；`-ww`并不能修复非末列comm的宽度。本轮删除前检查发现，尚未执行任何存量删除。
- 修正：分别读取末列为comm、args的两份完整输出，以PID关联；可执行文件路径支持空格，无法关联参数时按占用未知保护。真实读回识别正在其他设备运行的PID42988与目标A0E93E68；新增真实格式夹具测试。
- 规则改进/已应用至：`.cursor/rules/60-devops-release.mdc` FL-155；`scripts/simulator_lifecycle.py`。本轮生命周期22项通过，含限定UDID清理不会波及其他可清理设备。上轮已保留的58台不受该漏检影响，原工具测试通过范围不等同于覆盖真实ps输出边界。


### FL-156 · 流式解压须消费到END，不能把单次OK当失败（2026-10-14）
- 蛇彩轨迹无损压缩首轮，解压器只调用一次compression_stream_process；6.16MB真实文件首次返回OK且仍有内部待输出数据，被错误拒绝为corruptPayload。r1失败日志保留，定位后主动中止剩余依赖回归，未计通过。
- 系统库独立探针确认同一载荷需8次调用才到END；修正为有进度地循环，保留输出上限、截断／尾随数据拒绝、长度和SHA256验证。新增完整五杆大载荷及旧格式兼容检查，不能只测小字符串自编自解。
- 已应用至：`.cursor/rules/10-ios-architect.mdc` FL-156；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog（仅存储，UI/API不变）。验证结果见`tasks/SNAKE2-REPLAY-FIX-20261014.md`。

FL-156补充：r2完整流复验恢复正常轨迹，但尾随字节拒绝用例揭示Compression可能消费尾随填充；最终采用系统zlib的精确剩余输入计数和Z_STREAM_END判定，保留原拒绝断言。原生JSON旧格式夹具改为直接拼入既有原始JSON字节，避免NSNumber重写数字；轨迹精度断言不变。

FL-155补充（2026-10-14）：全库引擎核验被generic build-for-testing误判占用持续拦住。仅排除单一generic、无UDID且无测试动作的纯编译；实际测试／多目标／未知仍保护。生命周期23项通过，未删除设备或抢占租约。已应用至scripts/simulator_lifecycle.py及60-devops-release.mdc；证据output/sequence-current-engine-audit-20261014/lifecycle-check.log。


### FL-157 · PNG 中转不能替代真实渲染帧的无损验证（2026-10-14）
- 球桌导出临时帧首轮采用PNG spool，8位合成图、GIF采样测试通过；最终补测真实SceneKit live/teaching帧时，转换后RGBA逐字节比较两项失败。即便同为8位sRGB，也不能据PNG格式名称推断整个CGImage往返完全不变。
- 修正：按原CGImage的provider像素字节做LZFSE无损压缩；保留原色彩空间、位深、行宽、bitmapInfo、decode、插值及renderingIntent，格式描述最多16项，帧索引在磁盘头部；仍不持有全部解码帧。成功、错误和取消清理任务临时目录。
- 验证：merged-r2.xcresult实际30项0失败；真实live/teaching的原始字节、格式、色彩空间及绘制后RGBA均相同；原抽帧/GIF时序、旧成品异常保护继续通过。首轮失败原件保留在output/table-optimization-20261014/merged-test.log。
- 已应用至：.cursor/rules/10-ios-architect.mdc FL-157；本任务报告与导出回归。后续存储优化必须用真实消费者输出作往返，不只用小型自造样本。

FL-157补充（GIF内部留存）：90帧provider释放探针测得ImageIO多帧destination峰值持有90个原始帧（最终释放为0），证明producer/autoreleasepool不足以约束编码器内部缓存。单帧finalize再拼接虽释放输入，但旧画面调色板对照失败，已撤回。最终保留多帧编码并提供原格式只读磁盘映射；必须同时通过旧编码器画面/时序对照及输入帧生命周期检查，并明确ImageIO原生工作集仍随帧数增长，不能仅根据调用方式宣称总编码有界。首轮失败证据gif-probe.xcresult保留。


### FL-158 · 落点一致还须冻结选择前后的视口布局（2026-10-14）
- 球库拖放首轮11页通过，但建球形确认页松手后投影偏移1.276pt，世界坐标相同。选中球新增“移除”按钮，底栏高度变化，触发球桌自适应缩放；单测只比较世界坐标不能覆盖此问题。
- 修正：普通/批量建球形的选中与未选中状态共同预留文本与按钮尺寸，隐藏元素不接收交互/无障碍焦点。手机同一路径复验球心误差0pt；后续矩阵详见专项记录。
- 规则改进/已应用至：.cursor/rules/20-swiftui-developer.mdc FL-158。原失败保留output/palette-drag-20261014/after-phone.xcresult；通过复验after-r2-phone.xcresult。预览/松手必须同时比较世界坐标、实际窗口投影和原生画面，不能放宽误差掩盖布局变化。

## FL-159 — 编排选杆入口挤掉小屏球库
- **任务**：批量编排瞄准条与选杆重录；2026-10-14。
- **严重程度**：P1。
- **现象**：新功能操作测试通过，但原图审查发现 SE 横屏球库整体隐藏。
- **根因**：新增顶部按钮扩大 Palette 障碍区，所有单行档位与 44pt 球库触控区域冲突；测试只查新入口，漏查旧球库。
- **解决**：维持原球库布局，按实际触控矩形决定是否显示快捷按钮；空间不足时通过更多菜单进入。补齐 15 颗球库控件可点击断言，最终复验见 BATCH-AUTHORING-RERECORD-20261014.md。
- **已应用至**：BatchAuthoringView、DailyStandardQuizEditorUITests、20-swiftui-developer.mdc。


FL-158追加（真实球预览）：单独模型预览的首轮投影单测测得30px而预期60px，确认SCNCamera.orthographicScale为世界半高；已修正为R×viewport/diameter，真实SCNView投影断言通过。测试初始化缺少setupScene的夹具失败另保留；不以改期望值掩盖尺寸错误。知识回写20-swiftui-developer.mdc同条。

## FL-161 — 独立等长计时不是全桌动画完成屏障（2026-10-15）
- 真机两库走位/五分点偶发“无法接续”；原摆球流程使用root等待0.45秒代替各球动画完成，渲染线程尚未写最后位置时主线程可能已读起点。
- 隔离复现：单线程0/40提前，多线程80/200；同生产easeInEaseOut组合42/100提前。比例仅验证竞态存在，不是设备发生率。
- 修复：逐球完成后计数汇合，显式存档换球形提交其动画终点；连续走位停点不回写，0.1mm接续检查不放宽。取消路径撤销逐球摆球动作。
- 验证：新增延迟单球/取消替换/两库及五分点各三轮完整回放，另验共享试打入口与正常界面；最终结果见SEQUENCE-INTERMITTENT-STOP-20261015.md。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` FL-161；后续动画接续须异步渲染和不同节点结束时间验证，禁止以单线程renderer.update或静态轨迹解码代替真实交接测试。

## FL-160 — UI测试杆序标识丢失插值（2026-10-14）
- 单杆重录r1实际完成录制后，测试查询字面量batch.editStep.(index)，未查询真实序号；11项业务单测通过不抵消该UI失败。
- 修正测试标识插值，保留原五杆断言和失败证据，生产代码不改；完整UI重跑见BATCH-AUTHORING-RERECORD-20261014.md第四轮。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` FL-160；生成测试源码时检查Swift插值经过脚本层转义后的实际文件及运行日志目标，不改产品标识迎合错误选择器。

## FL-162 — 序列更新不能触发全局旧方向校验失败（2026-10-15）
- 现象：重录同步后各球形统一报“当前球位无法接续”。旧方向兼容表绑定的 c042/manual02 已改名／改内容，静态 registry 缓存 missingArchive，并让所有 solve 在调用物理引擎前返回 nil。
- 漏检：上轮只验证 JSON 解码与同步一致性，没有执行生产回放入口；按稳定 drill/token 比对漏报了三个中文文件名变化。
- 修复：按用户授权撤除旧方向表、全局注册表与调用分支；before + 当前引擎为唯一回放求解路径，原序列／物理／瞄准不变。
- 强制检查点：内容替换必须覆盖包内实际生产解析及播放器，不能以源文件可解码代替回放；单条坏数据须验证不会污染其他条目，稳定标识与完整文件名分别核对。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` FL-162；证据和最终验证状态见 `tasks/CURRENT-ENGINE-REPLAY-20261015.md`。

## FL-163 — 事实核对通过不代表文案自然（2026-10-15）

- 反馈：三份重写样稿虽事实正确，用户仍认为“不自然”。
- 原因：把编辑分析写进学员文案，每杆套“为什么／怎么打／自检”，制造重复和说明书口吻。
- 处理：只返工三个样稿，改成直接讲打法与排查的短段；无额外要点则留图和参数。连续杆保留留位目的。第一版留档，第二版待用户复审。
- 后续护栏：自然度独立于事实/脚本检查，不能以机器门禁或互审替代用户定调。见 `DRILL-COPY-REWRITE-20261015.md` v1.2。

## FL-164 — 强制横屏不等于测试设备方向同步（2026-10-15）

蛇彩设置首两轮UI在随机预览查询失败。附件层级显示按号/随机均已选中，但滚动条仍为0%；测试设备仍portrait，App已强制横屏，application级swipeUp没有滚到预览。改为入桌后显式设置设备landscapeLeft并滚动设置CollectionView，保留换一组/15球/真实入口等原断言，phone-r3整套通过。未为测试修改产品滚动行为。后续横竖屏测试先同步设备方向，再定位实际滚动容器；不要用延长等待或删除存在性断言掩盖失败。已应用至55-test-engineer.mdc与SnakePracticeUITests；原失败xcresult保留。

### FL-165 · 已公布答案的认知题不应提供同题重试（2026-10-15）

用户指出3D角度结果页已知答案仍提供「重试」没有训练意义。移除2D/3D角度、瞄准点四入口按钮与状态回退，结果只继续下一题或总结；保留旧记录兼容。已应用至训练方案v2、docs/05、ADR与UI-IMPLEMENTATION-SPEC：答案揭晓后的认知练习默认不允许同题再作答，除非用户明确要求。验证见output/angle-aim-rules-20261015/r2-no-retry/REPORT.md。


### FL-163补充 — 资料读取与教学理解分开验收（2026-10-15）

R4把独立首杆误解为无下一颗任务；“已读”摘要、截断输出和工作树旧技能不能证明当前资料已完整加载。主控与作者、审稿均须按文案入口实际读取、先独立形成逐杆教学判断，再分层验收；机器门禁不替代语义。旧固定模板/留空/图文绝对去重已清理，v40原件备份。已应用至billiard-copy-editing、tutorial-authoring、内容工程/迁移技能、主控和QA入口；统一规范v1.2、UI-IMPLEMENTATION-SPEC Changelog（无UI/API变化）。本轮不改样稿/正式内容，R5未完成；验证见output/drill-copy-rewrite-20261015/workflow-refresh/。

FL-164 r3补充（2026-10-15，蛇彩）：原生UIAlert按钮在iOS26 AX树中有同标识的父子Button节点，应限定已观察的firstMatch并验证结果；长球数菜单在横屏需滚动实际menu scrollView后查找，保留全部13档断言。软重启前同步XCUIDevice方向，不能把设置标题截断的截图交付为视觉通过。进一步取证发现测试的小幅拖动未超过共享52pt手指避让死区，母球并未移动，实际仍为初始薄球母球落袋；不可把预期摆位当实际输入。拖动必须跨死区，并断言真实世界坐标后再测合法切球/回放。首轮phone.xcresult及probe.xcresult保留；最终通过范围另记r3报告。

蛇彩r3补充取证：phone-verified在13颗选项处的AX层级明确显示原生菜单为CollectionView，ScrollView查询为空；仅修正UI测试容器定位为包含snake.count.*选项的CollectionView，保留全3～15数量断言。phone-counts独立复验，未改产品菜单。


## FL-166 — 嵌套浮层的胶囊尺寸读回为零（2026-10-16）
- **任务**：训练/组间休息浮窗拖动。
- **现象**：首轮原生UI中胶囊越过右边界；训练与休息两项边界断言失败。首页固定入口通过。
- **严重程度**：P1（候选未交付）。
- **根因**：在 `overlayPreferenceValue` 内嵌套通过 PreferenceKey 读胶囊尺寸，消费到了默认零值；计算中心时未扣真实半宽/半高。
- **解决**：改由胶囊自身 `onGeometryChange` 直接测量自然尺寸，零尺寸不呈现、不命中；保持完整胶囊边界断言。修后验证见 `ui-reviews/UR-20261016-floating-pill-drag.md`。
- **证据**：`output/floating-pill-20261016/phone-r1/` 保留失败日志、截图、xcresult及导出附件。
- **规则改进建议**：浮层自身的尺寸不得以嵌套Preference默认值作为有效测量；必须用真实宽高核完整frame入界，再验证拖动和点击。
- **已应用至**：`.cursor/skills/swiftui-design-system/SKILL.md` § FL-166；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。

### FL-163补充 · c064打点读数误判（2026-10-16，已纠正）
主控把原spinY直乘100误称低46%，未先按当前SpinDisplay除0.5极限；实际图HUD低93%。已核显示源码和常量，撤回错误返工理由、告知用户及两审稿者，候选仅保留不歧义的按图打点措辞，原数据未变。规则已落billiard-copy-editing/SKILL.md，见IMPLEMENTATION-LOG同日补充。技术参数校验未被放宽。


## FL-167 — 首页胶囊复用组件时丢失确认稿比例与图标（2026-10-16）
- 用户指出实际版与确认图差异：默认工具样式13pt/12pt内边距压缩了15pt/16pt稿件；SF斜路径替换了横向路径。此前只检查可点击/不遮挡，没有核对参考图的形状和比例。
- 修正：同一工具胶囊增加regular尺寸与isSelected外观；首页按最新要求默认选中，采用现有btPrimary/btPrimaryMuted与原生玻璃，恢复15pt字/16pt图标/16pt内边距，矢量重现靶心和横向路径。
- 强制检查：确认稿与原生实现同尺寸对照图标轮廓、字体、内边距和材质；组件复用不能覆盖已确认视觉约束，测试绿不等于设计匹配。
- 已应用至：swiftui-design-system §训练浮层胶囊；UI-IMPLEMENTATION-SPEC Changelog，DR-094 r4。验证见ui-reviews/UR-20261016-training-entry-style.md。


## FL-168 — 冠球素材偏离确认图且未正确覆盖球顶（2026-10-16）
- **现象**：用户指出皇冠造型明显不同，且没有盖住球；首版虽然同高和页面测试通过，仍不符合选稿。
- **根因**：生成提示把连续平滑金色正面改成了矮、多层镶边皇冠；只核尺寸/正立，没有按参考图核轮廓、表面与前后遮挡。
- **返工**：重新按用户选图提取简单三尖连续金色表面；调整球冠接合并遮住应被底圈挡住的球顶。原球PNG不改；原生截图和像素高度重新检查，用户复阅待定。
- **规则**：选稿后的扶正只能改姿态，不能更换造型；功能/高度测试不证明视觉保真。冠球合成必须核对实体前脸覆盖球顶，不能仅把两张图上下叠放。
- **已应用至**：swiftui-design-system § DR-401；审查记录UR-20261016-profile-crown。


FL-168 / r6补充（2026-10-19）：用户指出动作详情升级按钮漏换；此前只统一个人页，遮罩/底栏/次数用尽入口各自仍调用SF皇冠。改为共用BTProUnlockLabel并逐调用方审计。截图复核同时纠正深链外观参数及isHittable不等于在视口内的取证假设；未真实看到目标的截图不能标为视觉通过。

FL-168 / 皇冠r8（2026-10-19）：用户认为r7金属有褶皱感并禁止重绘。生成式提取不保证原像素保真，高频细边缩小时又产生碎亮。改用原图RGB不变的alpha提取、预乘alpha Lanczos缩小；母版保留，实际App尺寸/浅深及小图消费者重新核对。规则已应用swiftui-design-system皇冠r8条款。

FL-168 / 皇冠r9→r11（2026-10-19）：r9更高新图沿用冠尖锚点，底圈下沉约5pt，球肩露在底圈外形成台阶；8项技术检查通过但用户明确拒绝接合效果。不得把遮挡正确当相切正确。r10纵向压缩诊断会扁圆球尖，未入生产；r11按用户最新纯金原图等比缩放，以底圈两端/球肩alpha实测定位，重新原生取证。

## FL-169 — 我的与设置草图偏离球迹规范（2026-10-17）
用户明确退回r1。自行替换字体/图标/导航/概览和卡片设置容器，结构草图技术检查不能证明规范一致。r1保留标退回，r2据当前源码与原图纠偏；新增行为仍为提案，待用户复阅。系统字形转曲、静态Tab/材质及未改App边界见`PROFILE-SETTINGS-STRUCTURE-20261017.md`。规则已写回swiftui-design-system §FL-169及UI-IMPLEMENTATION-SPEC Changelog。

FL-169 / 自定义球形补充（2026-10-17）：用户明确“完全不符合”，要求改为参考蛇彩与编排台写方案。首稿以简化矢量球桌、自定义侧栏与替代字体偏离实际基线；旧稿保留但撤销参考资格。已核对原生设置/球桌/编排微调原图和源码，完成 `table-page-adaptation/CUSTOM-FORMATION-PRACTICE-PLAN-20261017.md`，待方案评阅；未改App。共享规则追加球桌与工具作用域核对，技术生成成功不等于设计通过。

## FL-170 — 首次介绍内容与视觉未获认可（2026-10-17）
用户明确退回三页介绍r1，要求内容与样式一起重做并先调研其他App。沿用旧风格、功能列表和既有素材未解决品牌首次体验；无缺字/无溢出不能替代视觉验收。已将r1标退回并开展公开竞品流程研究；新方向仅为候选，尚未重画或验收。规则回写swiftui-design-system §FL-170及UI-IMPLEMENTATION-SPEC Changelog。

FL-170 / r2退回（2026-10-17）：用户再次否定内容与样式。照片、教学图、资料表单之间视觉割裂，产品价值表达过窄。改为五方向竞品研究，先比较内容结构、领域视觉与衔接；不把原型连线和整图技术检查当作设计认可。见INTRO-THREE-PAGE-FIGMA-20261017.md。

FL-170 / 五套原生候选退回（2026-10-17）：共享页面骨架与同一球房镜头导致五方案仅换排布，用户指出缺乏构图差异。测试模拟器先安装再提供效果图也偏离用户评审顺序。新一轮先做三个不同相机/视觉重心的离线首屏预览；不以编译/几何测试通过代替视觉认可，未看图前不继续安装。见ONBOARDING-NATIVE-STYLES-20261017.md。

## FL-171 — 布局编辑沿用运行时夹紧导致越界意图可保存（2026-10-18）
- **任务**：操作布局模板B03，代码边界复核发现。
- **现象/根因**：编辑器用运行时排布结果的customized状态判断新落点合法；排布器为缩窗恢复夹紧已有offset，因而过大的新offset也可能被接受和保存。
- **修正**：排布器增加严格新落点校验，编辑器明确关闭夹紧；已有保存值继续允许运行时夹紧，原始意图不写回。无配置和旧运行时默认参数不变。
- **证据**：B03/r10/swift-test.log共21项通过；新用例同时验证越界新落点拒绝、既有意图夹紧不变及合法8pt编辑。原生受影响流程另见B03任务卡，不用纯函数通过冒充整批验收。
- **已应用至**：20-swiftui-developer.mdc §FL-171。

## FL-172 — 模板库菜单可访问性行与实际触点不一致（2026-10-18）

- B05小屏浅色辅助大字号原生测试发现：删除模板Menu的AX行宽343pt，内层文字触点约151pt；点击行中心未展开菜单，模板未删除。证据：`output/table-control-layout-20261017/B05/r02/small-settings/`。
- 修复：删除及分类默认菜单使用整行HStack、最小44pt高和矩形contentShape；确认操作固定导航栏，避免依赖列表懒加载的底部按钮。
- 复验：B05/r03/small-settings浅色辅助特大字号完整复制/改名/应用/默认/删除链通过。保留失败录像、AX树和日志，不按测试点击成功冒充菜单已打开。

## FL-173 — 嵌套布局预览退出覆盖宿主方向（2026-10-18）

- B05连续共享链发现：独立预览中的方向控制器退出时恢复竖屏，底下仍挂载的训练宿主不会重新取得横屏所有权，影响返回编辑流程。
- 修复：方向控制器增加显式嵌套恢复选项，仅模板预览保存并恢复进入前的场景方向与所有者；预览采用overFullScreen保留宿主层级，训练离页清理不用于预览切换。
- 原生复验与版本见B05任务卡；失败录像保留在B05/r05/phone，不能用编译通过代替返回流程验收。

FL-173复验：B05/r10手机两尺寸及r08平板横竖完整连续链通过；r10专项冲突返回5图通过，恢复宿主方向、场景和物理状态均有断言及原生图。

## FL-174 — 共用层位移不能读取当前模式覆盖值（2026-10-18）

- B06原生链发现：共用8pt、3D独立16pt时，编辑共用层“上移8pt”错误从16起算，写回8而没有修改；这是编辑读取层与写入层不一致。
- 修复：草稿按所编辑层解析起点，共用层只读共用，模式层按原优先级读取；预览仍显示当前模式。被独立设置覆盖的共用修改给出明确反馈，不清除模式覆盖。
- 证据：ControlLayoutStoreTests.test_draftReadsTheEditedLayerWithoutBorrowingModeOverride；B06原生复验结果见批次卡。
- 已应用至：`.cursor/rules/20-swiftui-developer.mdc` §FL-174；UI-IMPLEMENTATION-SPEC Changelog。

## FL-175 — 试打导航与球形必须一起传递（2026-10-18）

- B06入口检查发现：c029 Bundle可加载6杆，但真实详情→试打在任何布局操作之前sequenceMode=false，主动作变为自由击球。布尔navigationDestination和独立selectedFormation允许首次宿主构造读到旧空值；VM只初始化一次，后续重算View不能补回序列。
- 修复：navigationDestination(item:)载荷原子携带drill与formation，单球形直进和多球形选择使用同一路径；保持ProAccessGate及原无序列兜底。
- 证据：B06/r09/entry失败探针、r01/tryout-loader.log真实Bundle测试通过、r10手机/平板入口和默认图已恢复sequenceMode=true；完整流程复验结果见B06卡。
- 规则：导航目标首次初始化依赖选中业务值时，使用值载荷承载导航与数据，不以外部布尔与独立State的先后赋值保证一致性。

## FL-176 — 约束绘制忙碌状态独立于投影成功（2026-10-18）

- B07源码审查发现：Silu/PlanThree用成功投影后的onDrag回调维护绘制标志。若结束点不能投影，handle提前返回，标志可能保持true，布局入口一直禁用。这是可达代码路径审查，非已复现的模拟器故障。
- 修复：SolveConstraintDrawingOverlay通过GestureState报告手势生命周期，结束、取消和移除时解除忙碌；业务坐标回调继续原投影合同。两页共用，不更改约束几何或训练动作。
- 验证：本批原生绘制→编辑返回、求解与微调、离页及相关构建结果见B07卡。

## FL-177 — 控件测量不能使用外侧预留栏宽（2026-10-18）

- B07小屏3D原生验证：相机框x563..607，杆速测量框x603..663，因60pt预留栏与相机重叠4pt，保存的主动作8pt微调回退temporaryDefault。原杆速手势也随整栏扩张。不是放宽碰撞阈值即可修复。
- 修复：教学壳杆速组使用真实原生宽度max(44,topDiameter)，既保证至少44pt触点，又让测量与触点一致；外部列中心不动，相机局部锚点按实际组宽换算，绝对位置保持。球桌、组间距和业务参数不改。
- 证据：r05小屏PlanThree/Snooker的3D失败框与录像；新增test_smallTeachingCameraUsesActualInstrumentBounds，31项纯值测试通过；原生复验见B07卡。

## FL-178 — 灵动岛圆角裁剪被误判为系统表现（2026-10-18）

- **现象**：用户圈图指出展开态左上计时图标贴边、底部进度两端斜切；初审只确认文字与计时清晰，未把图标完整轮廓和进度轨道两端纳入边界验收。
- **修正**：在 WidgetKit 展开态设置明确内容边距，Figma 同步；标准/大屏有岛机型浅深重新采图。锁屏与无岛布局不改。结果以 `ui-reviews/UR-20261018-rest-activity-style.md` 为准，不能以 Figma 或编译成功替代原生复验。
- **强制检查点**：系统拥有外框不等于内容裁切可忽略；圆角容器逐一核对图标轮廓、轨道两端和文字，在原图倍率查看。保留旧图及误判记录，修后同形态对照。
- **已应用至**：`.cursor/rules/57-ui-reviewer.mdc` § FL-178。


## FL-179 — 瞄点方向组测量包含整列空白（2026-10-18）

B10专项原生测试发现方向列下移8pt保存后仍停原位。原因：controlLayoutGroup位于固定f.left高度外，测量把原生上对齐留白当可操作尺寸，严格校验拒绝移动。改为先测实际题目/方向尺内容，再套原固定列框定位；默认布局不变，不放宽边界。r04两入口失败证据保留，r05按真实移位/拖动/特写复验。后续测量遵循“可操作内容框与外侧预留框分开”，与FL-177同类。

FL-179闭环：r05手机横屏/iPad竖屏两入口共8节点通过，实际尺条+8pt、拖动与特写持触/释放均正常，连续原生录像及抽帧保留于B10/r05。


## FL-180 — iOS 17 显式事务被自动保存穿透且注册对象回滚不完整（2026-10-19）
- **任务**：Pro B09 扩展回归，SE / iOS 17.0。
- **现象/严重程度**：P1。账号迁移失败丢失待同步项；训练保存失败后留下记录、完成状态或游标，重试被“今日安排已变更”拒绝。首次激活保存失败后查询新草稿还会触发 SwiftData trap。
- **根因**：mainContext 开启 autosave 时，中间查询/更改处理可先于显式提交持久化；禁用自动保存后，iOS17 rollback 能撤销记录插入，但注册对象仍可保留课程完成/游标值。删除未保存的新激活对象后需处理待变更，避免查询无效 backing data。
- **解决**：OwnerTransferService、ActiveTrainingViewModel.saveTraining、activateOfficialPlan 在同步事务期间暂停 autosave，并 defer 恢复；训练保存失败显式恢复所触及的课程/排课更新时间与计划游标字段；激活失败删除新草稿后 processPendingChanges。测试夹具按先分别入 context、再关联父子对象的顺序修正，避免重复注册。
- **验证**：原失败断言保留；补充新 ModelContext 检查磁盘状态及 autosave 恢复。SE 三类回归 **43/43通过，0跳过**。证据：`output/pro-implementation-20261019/se-rollback-r4-summary.json`；失败复现和逐轮日志亦保留。完整 Pro、iPad及真机仍按各自记录验收。
- **规则改进建议**：声称原子保存须验证真实最低支持系统；失败后同时检查持久状态、已注册对象和同对象重试，不能只检查抛错。


## FL-181 — 按键自定义误解为控件组侧栏微调（2026-10-19）

- **现象**：用户要求参考王者荣耀，选择按键后直接移动与放大/缩小；交付实现仅选择ControlLayoutGroup，在列内纵移/换侧，placement拒绝非automatic尺寸。核心目标未实现却宣布全部完成。
- **根因**：方案收窄了编辑粒度与自由度，验收围绕该收窄实现展开，未以用户实际操作任务验证。
- **状态**：⚠️ 待返工；整体完成结论撤回，旧证据保留。2026-10-19 按 [v2.1 方案](TABLE-CONTROL-LAYOUT-PLAN-20261017.md)返工：R00 目录及 R01 两键原生闭环通过（3项数据测试＋手机/iPad各1项UI测试）；R02三页接入完成（6次定向原生运行通过，详见R02报告）；R03模板共享已验（8项数据＋原生三页链）；R04首阶段已验（15项数据＋迁移/管理/旋转/缩窗原生）；R05已验（手机4项28图、平板代表及缩窗/共享回归）；R06已验（39项数据＋无解/四页手机及平板代表）；R07已验，R08开始，R09–R10待实施。整体仍未完成；不能只加缩放按钮而保留组级数据/侧栏限制。
- **参考**：[官方历史公告](https://www.taptap.cn/moment/15229708975212337)、[按键大小操作教程](https://www.9game.cn/news/12109184.html)。浏览器/部分图片加载失败，未声称实操最新版客户端。
- **已应用至**：`.cursor/rules/00-orchestrator.mdc` FL-181；方案、PROGRESS、最终报告及Hub状态纠偏。

## FL-182 — 临时俯视抓取范围偏离常规拖球（2026-10-19）

- **实测**：同一自由击球场景，球心旁30pt起手，常规2D可拖动，临时2D不动；首轮world/视频/截图保留于ball-move-audit-20261019/r1b。
- **根因/修复**：临时层沿用约22pt点选半径，常规拖球为48pt且有选中球优先。临时层独立实现相同抓取政策，直接球网格优先，并遵守禁用/只读输入；52pt防手指遮挡及3D命中手感不改。
- **边界**：r4共享单元13/13、临时近邻实际移动通过；全页面最终范围以BALL-MOVE-AUDIT-20261019.md为准。3D首次失败另有测试取点早于相机稳定的问题，保留原失败、等待实际投影稳定后复验，不能靠放宽3D命中掩盖。
- **规则回写**：55-test-engineer.mdc FL-164补充跨相机取点时序。


FL-182补充：连续三轮120pt拖动虽均非零，却仅移动约45.5/64.5/8pt。原算法锁首个超阈值样本的整段距离，事件合并可吞掉全部位移。修正普通2D/临时2D的offset为沿首次方向固定52pt；3D分支保留原算法。新增密集与合并样本都应移动68pt的严格协调器/UI断言，最终复验见同任务记录。不能把“非零”当作固定避让距离一致。

- **最终闭环**：同一r9快照手机24UI+14单元、平板6场景+3轮重复全部通过；三轮临时层位移均68pt（120pt输入、52pt避让）。3D命中/原偏移分支保持，原失败证据保留。完整报告：`tasks/BALL-MOVE-AUDIT-20261019.md`。

## FL-183 — Pro 路由测试误把授权根视图限定为 Other（2026-10-19）

- **现象**：翻袋/颗星扩展回归中，iPhone16已购路由在scene3d误报未授权。
- **证据/根因**：AX层级已进入训练设置，`pro.authorized`挂在SwiftUI Form生成的CollectionView；Other专用查询无法匹配。
- **修正/验证**：共享工作区已改为按identifier查询所有元素类型，相关3项在SE/iOS17通过；核对6个生产文件和当前测试SHA后复用。原iPhone16 4通过/1失败保留，未把失败整套改记通过。详见[本轮报告](ui-reviews/UR-20261019-pro-tools.md)。
- **检查点**：跨页面门控标记查询不能假设承载容器类型；先读失败AX层级，再改定位，保留原权限断言。
- **已应用至**：55-test-engineer.mdc。

FL-183 r2（2026-10-19，布局 R05）：授权内容根直接附 identifier 会向后代传播；试打页 more/undo/strike 被覆盖成 pro.authorized。allowed 分支建立显式 AX contain 容器后，r04 试打标记唯一与子标识检查通过，未授权路由定向测试通过。权限判定不变；后续布局坐标失败独立保留，不把整轮记通过。见 table-control-layout/R05-IMPLEMENTATION.md。已应用至55-test-engineer.mdc及UI实施规范。


FL-164 r5（2026-10-19，操作布局R06）：后台返回后的XCTest tap完成不等于编辑器已关闭。失败时先核编辑层是否仍存在，并对比私有草稿与落盘值；不能把仍在草稿中的坐标误判为取消后污染。以实测按钮中心执行触摸，并等待编辑器消失后继续原状态/坐标断言；不放宽误差阈值。平板翻袋r03完整复验通过（7图），生产源码不变，r02失败证据保留。

FL-168 / 推广卡遗漏（2026-10-19）：前轮统一解锁按钮后遗漏游客个人页推广星号。改为复用原冠图，按游客/登录与品牌/权限/评分语义补查所有调用；规则已回写swiftui-design-system的推广入口补查。证据与状态见UR-20261019-pro-unlock-style.md。

FL-164 r6（2026-10-19，操作布局全量推广）：自定义球形点选调用TableBallPulse（0.18秒放大+0.24秒还原），测试即时采集的presentation scale与编辑结束后的稳定scale不同。原final-pad失败保留，world/训练参数一致；新增等待实际scale回到选中前值，并保留完整业务快照等值断言。等待本态复验，不把缩放差异忽略掉。

FL-164 r6闭环：`final-small`微调实操37.116秒、`final-pad-r2`同设备复验37.683秒均通过；移出原列150pt后真实球位变化、布局保存前后完整状态等值均保留。原`final-pad`失败不改写。


## FL-184 — 图谱按钮过度强调（2026-10-19）
用户否定r1宽绿底框及勾号，要求去符号、收窄两侧、沿用现有按键底色。原因：把增加可点击感扩大成新的选择样式，未保持该页克制的HUD外观。r2改为36pt中性底框/44pt命中区、无附加符号；构建与原生复验见UR-20261019-atlas-controls.md。规则改进已应用至swiftui-design-system §DR-411 r2 / FL-184。


### FL-164 r7 — 模态关闭与后续返回分开验收（2026-10-20）
每日清台SE/iOS17的3D返回测试，固定坐标点菜单外后立即点返回，连续两轮未回首页；原失败保留。改为点击实际关闭控件、等待menuScroll消失并断言视图菜单项不存在及返回可命中，再执行原返回/首页/方向断言。相同App源码下两次3D往返通过；不得以截图完成或XCTest tap返回当作模态已退出，也不加重试吞掉导航失败。证据见tasks/ui-reviews/UR-20261019-daily-entry-stall.md。


## FL-185 — 有限库段最近距离漏掉端点（2026-10-20）
准度球形图册第6/15题正对中袋开口，旧clearance仅接受垂足在线段内的库，得到119.1／117.8cm；实际有限主库最近净距约20.13／59.26cm。根因是把“袋口开口不是库”错误实现为丢弃整个相邻有限库段。修正为夹取线段参数后计算球心到最近点的距离再减球半径，新增两侧中袋、原题和贴库／半贴库回归；完整验证状态见扩库任务。半贴库排除贴库的现有边界保持。
规则改进：有限线段距离必须覆盖内部垂足、两端点和镜像；球面／球心距离分开，不能把缺少投影误认为没有近邻。已应用至 `.cursor/skills/geometry-spatial-reasoning/SKILL.md` FL-185（2026-10-20）。


## FL-186 — 指定袋事件不能替代直进路线资格（2026-10-21）
- **现象/根因**：中袋存在性初筛只看目标袋事件，将图册05的5次库碰、11的3次库碰和二次球碰当作通过；scratch优先返回也掩盖了一部分间接路线。组合ID/坐标一致不证明直进资格。
- **修正**：独立检查首次目标进袋之前的事件，排除母球先吃库、目标球绕库/其他袋嘴、二次球碰；允许有记录证据的初始贴库压库和本袋袋角接触，忽略母球落袋。间接进袋后仍尝试剩余力度，总预算5次。
- **验证**：全部旧记录审计，830题重试＋41题正反对照；258题找回直进解、572题移除。原生单项1/0失败；用户两例明确拒绝，41对照与原记录一致。详任务卡中袋v3的v4修正。
- **规则改进/已应用至**：`.cursor/rules/55-test-engineer.mdc` §FL-186（2026-10-21）：解资格与犯规独立；回放图只用捕获前原始物理帧，不以收球动画作轨迹证据。

## FL-187 — 生成参考点/角度不能替代正确瞄准点/答案（2026-10-21）
网格题库接入时曾把生成P误当正式入袋瞄点，准备同步到辅助线和评分，用户明确否定；beta同样只是生成参数。已撤回页面替换，当前球位由P/G/beta复原后，再以正式effectivePocketAimPoint计算实际切角；generationAngle/combinationID保留生成分类语义。新增真实球形断言覆盖二者确实不同、正式瞄点与评分角同源。验证见权重任务卡，未以此前抽样测试代替修正后回归。已回写geometry-spatial-reasoning及UI实施Changelog。

## FL-188 — 准度暂停清理与前台恢复不对称（2026-10-21）
- **任务/级别**：六页统一规范审查，P1，2D/3D准度。
- **现象与证据**：源码路径确认：`suspendTeachingActivity`移除瞄准线并隐藏球杆，瞄准态保留，但`resumeTeachingActivity`仅恢复scene播放开关，没有重绘。用户可见后果尚未重新运行复现，不能写成设备已复现。
- **根因**：清理覆盖显示节点，恢复只处理scene暂停；共享宿主的偏好应用不能重建准度方向线。
- **解决**：已修复；按业务阶段恢复显示，保留题目/方向/力度/固定打点/首杆记录；不要用重抽或无条件安装题目覆盖阶段。
- **验证**：两模式真实后台往返线/杆即时恢复通过；9项六页单测含连续3次恢复、球姿态/草稿不变、计算中断不计分、设置取消恢复。播放/重打中断完整时序未验。证据见`tasks/table-page-adaptation/SIX-TRAINING-REMEDIATION-20261021.md`。
- **已应用至**：现行TP30已有完整恢复要求，无需另造产品规则；本次回归范围已落六页页面卡及审查报告，代码修复与上述定向动态验证已执行，其余边界单列。


## FL-189 — 共享球桌宿主的隐藏旧提示不能替代当前可见反馈（2026-10-21）

- **任务/严重度**：P01统一规范整改／P1。
- **现象与证据**：移回最后目标后击球禁用，旧页面导航提示已隐藏，主画面只短暂显示“已移回球库”，且切角仍残留9°；真实SE截图见`output/p01-standard-fix-20261021/probe/screens/`及`r2/screens/`。
- **根因**：VM已有缺输入/不可行状态，但核心模板提示层没有P01消费分支；教学读数直接沿用上次预测，未处理当前无目标。
- **解决**：现行提示层优先展示静止、非计算、非临时观察的不可执行原因，恢复可行后自动退出；无目标时清空本页切角/厚薄。模拟器回归覆盖移除→说明→自由空杆可击球→恢复默认；未完成预测拒绝由既有单测补证。
- **规则改进/已应用至**：沿现行统一规范TP13/24/35及本轮P01整改报告，必须追踪实际body的可见消费，不能以旧导航/状态字段存在代证。断言禁用原因、读数失效和恢复三者；测试通过与原图目视分列。

### FL-189 / P01本轮追加回归

- 临时俯视修前与正式2D实际桌框差3.804pt，补标准投影参数；SE/13/iPad修后均在1pt容差内。不能只验容器相等。
- P01普通击球/回放漏接已有活动中断链；补后台、离页及布局编辑退出后的恢复，新单元与原生后台回放流程通过。
- 原iPhone13及干净临时实例都被顶部球库下拖拉开通知中心；不能将重现简单归为旧设备状态。系统手势延后/优先级试验无效已撤回；使用标准独立球库行离开顶边，原13同样快速手势、台外释放与普通摆球击球回放通过。页面专属配置，不强制所有球库都分行。
- 小窗口提示固定深色；隐藏控制同步禁用，返回保持可用。真实缩窗及共享消费者验证见P01报告。最大字号测试先滚动露出操作对象，不把屏外滑块的自动拖动失败当作产品缺失。
- 测试证据目录误传给生命周期的文件参数、两次测试代码编译错误已修复并保留失败日志；后续使用本轮新写manifest文件收尾，不覆盖原失败结果。

### FL-189 / P01布局回退（2026-10-21）

- 用户复阅指出独立球库行让桌面缩小、两侧控件内移；同机同球形原图确认，前轮仅检验正式/临时投影一致而遗漏与原布局的比较。
- 用户明确要求恢复布局，系统边缘手势暂不处理。已撤销P01强制分行条件，保留原容量响应；页面卡与设置合同同步，独立行方案仅保留为历史尝试。
- 验证必须比较原图、实际桌框及控件锚点，不能用内部几何自洽替代原布局恢复；本轮结果归档于`tasks/table-page-adaptation/P01-REMEDIATION-20261021.md`。

## FL-190 — 训练统计挤偏方向尺（2026-10-21）

用户在 iPhone17Pro 发现瞄准点左栏统计堆在方向尺上方、下方重复剩余额度；源码头部采用 topDiameter+76，偏离标准 topDiameter+14。修正为固定标准头部占位，上方题目/正确率，下方作答状态/均差，保留右侧辅助按钮；提交后的单题反馈进入台面共享信息层。验收必须比对标准尺区并覆盖辅助/提交/下一题，不以元素存在替代位置稳定。已应用至球桌统一规范TP07/33与本轮页面卡。验证状态见`tasks/table-page-adaptation/TRAINING-RULER-FEEDBACK-20261021.md`，不恢复用户暂缓的最大字号工作。

## FL-191 — 准度连续重打误回首杆方向（2026-10-22）

用户指出每次重打应回到上一杆瞄准。retry清除临时practiceAttempt后始终读取计分首杆currentAttempt，导致后续调整丢失。改为先捕获最近临时杆、无临时杆才回退首杆，再重置画面；成绩源不变。已有验证只覆盖首杆→重打及回放，遗漏连续多杆恢复；现两模式各增加三次实际出杆/重打断言，检查方向、力度与首答/配额不变。已应用至[准度页面合同](table-page-adaptation/ACCURACY-RETRY-REPLAY-20261021.md)及SixTrainingUnifiedTests，不推广至无重打的其他答题页。

## FL-192 — 分离角中心最低力度粗扫漏掉窄可进区间（2026-10-22）

24球形物理抽检中，0.005密集扫描发现2.01 m/s能进，而0.05粗扫后局部细化只找到2.23。根因为先粗扫会完全跳过窄可进岛，不能靠首个粗命中附近细化恢复。改为全范围0.01升序、首命中前邻0.0025细查，不改物理系数或样本输入。r8密集对照通过；精度仍为数值采样而非连续全局最小证明。证据：`output/local-test-runs/acbffacab1504a148d40e23fe7532fc4/evidence/unit-r7.log`（失败）与`unit-r8.log`（密集对照通过）；最终验收见分离角活动卡。

## FL-193 — 完整轨迹快照超过既有同步体积（2026-10-22）

分离角每题保存目标时间轨迹和原始物理帧，24个真实样本推算20题Base64约4.57 MB，超过既有2 MB请求体。加入版本化SP01/LZFSE无损载荷，历史/续练共用解码；24题实际Base64为1,270,106字节，编码解码逐字段一致。显式owner迁移同步改载荷owner并在保存失败回滚，防止访客导入后记录无法恢复。验证不代表任意无限长自由轮次都能装进单条2 MB请求，需保持传输预算观测。证据同目录`unit-r8.log`；页面合同与ADR回填。

### FL-193 / 自由练习连续记录补齐

自由练习在下一题边界按10题或512 KB压缩载荷原子分段，连续题号和总结累计，各段保留完整原始物理事实。失败恢复原活跃记录；单条1.45 MB上限在计题前守卫。新增原子回滚/续段草稿不上传，以及第10→11题无总结/不重复额度测试；最终结果见分离角验收报告。

## FL-194 — 分离角iPad缩窗控件重叠被“可点击”断言漏掉（2026-10-22）

pad-r10七项UI测试通过，但真实缩窗原图显示归一化个人布局把杆速/击球和相机互相压住，左侧重打/回放重叠。仅验证hittable与题目不重置不足以证明容量正确。分离角两页新增按实际窗口变化与控件矩形交叠/越界判断的临时原生槽位回退，保留原模板及编辑意图，最大化后恢复原位置/大小；其他页面不自动推广。补缩窗实际矩形不交叠、最大化恢复保存大小的断言及原图复核。原失败图：`pad-r10-images/067B03A5-3036-4B1B-B379-2B4DC38958A4.png`，最终复验见分离角报告。

## FL-195 — 分离角评分UI断言错误查询文本子树（2026-10-23）

新增历史均分断言使用`staticTexts.containing(label谓词)`，它查询文本的后代，而不是文本自身，三设备首轮在历史断言失败。修为`staticTexts.matching(label谓词)`；评分、重打、回放与总结已先通过，不能把后续查询失败归咎于业务。失败原图和日志保留在评分证据根目录，最终复验见UR-20261023-separation-score。另有跨零点的练习按startedAt属于前一天，默认今日列表不应显示，不能为测试改数据日期。


## FL-196 — 分离角默认位置测试读取上轮已保存布局（2026-10-23）
- **现象**：辅助线/动作位置复验SE两模式的重打位置断言失败（minY129，标尺末端255）。
- **根因**：`launchClean`不隔离布局文件；上轮展开控件测试保存了完整页面位置，本轮按TP28正确保留了旧位置。已导出对应页面布局坐标，非默认占位未生效。
- **处理**：分离角UI测试统一传入已有`-freeLayout.ephemeral`，不删除设备或用户保存数据；保留位置断言，重新验证默认位置和当前进程内保存/取消行为。
- **证据**：`output/local-test-runs/0f9cb68892eb48e8b6de22ef0770bfc4/evidence/`的ui-se.xcresult及previous-test-layout.json。复验结果见UR-20261023-separation-guides。
- **规则回填**：55-test-engineer：默认布局测试须隔离布局存储，跨重启持久化测试另用显式持久域。


## FL-197 — 分离角操作量程耦合出题范围及揭示前隐藏球杆（2026-10-23）

用户反馈操作只能到4.5、轨迹稠密度不统一、展示后球杆重新出现。根因：UI/输入合法性共用生成器speedRange；轨迹用页内35/18、100/6mm参数；提交调用invalidate无条件hideCueStick，直到play重新摆杆。本轮分开玩家标准0.5–8和答案采样至4.5，轨迹复用每日20/12mm，提交保留杆并在揭示前设置补偿姿态，正常播放不重摆球。新均分/100在r2紧凑手机原图出现换行，视觉检查发现后尝试分数主体＋较小分母，用户随后明确取消/100，最终仅显示分数；不以已绿的UI断言代替原图验收。验证与最终状态见UR-20261023-separation-six-fixes。规则回填55-test-engineer：范围分层与分阶段可见性。


## FL-198 — 分离角击球开关放错设置入口（2026-10-23）
用户纠正“设置”指初入页面的训练设置，而非球桌三点菜单。r1对所选入口的测试通过不代表满足正确业务入口。r2移至SceneTrainingSettings表单首项，草稿开始时生效、取消丢弃；撤销无其他消费者的leadingSettingsItems API。按用户新要求仅改不击球模式两个辅助动作文字、保留图标和临时播放语义。验证见UR-20261023-separation-submit-mode r2；原错误入口证据保留。已回填20-swiftui-developer设置作用域检查。

FL-198 r2测试补记：首轮SE/Pad在原生开关整行中点点击失败，事件实测落空白；按原图改点右侧实际开关，未更改产品开关实现或放宽值断言。原失败及复验均留提交模式报告。

FL-198最终：r2入口和文案已修订，构建、1集成、手机/Pad双模式4UI及原图通过；点击脚本失败未掩盖，详提交模式报告r2最终判定。


## FL-199 — 分离角侧栏容量与临时击球停止恢复（2026-10-23）

新增切角后首轮SE原图中本杆得分落在首屏外，AX存在不等于实际可见；用户进一步指出题号/分数字号偏大。核对2D角度12pt、瞄准点/准度11pt，分离角原15pt，改用12pt半粗体，并按实际高度选择常规/紧凑间距，保留滚动兜底与标准动作位置。首轮2D原生停止临时击球后球位仍在播放途中：取消球动作和恢复快照改为SceneKit事务锁内原子执行，回球架回调先取消；重试态中断同时恢复辅助线。r3验证另暴露测试未隔离持久击球偏好，状态单测注入自己的defaults，UI以原生开关建立前置状态，不擦除设备数据。原始失败保留，最终结果见UR-20261023-separation-angle-object-route；规则补55-test-engineer恢复后持续稳定及可见性检查。


FL-199 r2（2026-10-23）：用户指出缩小数字后侧栏仍拥挤。上轮只验证末项可见，宽松/紧凑整档切换把可用留白集中在末尾；本轮用有上下限的弹性组间距分配槽高，保留字号、组内关系及标准动作位置。按TP07/08/09复核真实大小手机与Pad画面，验证结果见侧栏留白报告；已回填55规则FL-199补充检查。

FL-199 r2自审：首轮5UI全绿但SE原图末项分数被滚动viewport截断，未作为交付。4pt最小组距与统一2pt组内间距超出小屏容量；修订为2–16pt弹性组距（理想测量取下限）并恢复紧凑组内0/2pt，再复验原图。AX可见/不碰按钮不能替代完整字形检查。

## FL-200 — 准度自主杆法遗漏记录保存层旧约束（2026-10-23）

首轮互斥和输入测试通过，但端到端出杆被保存层拦截：LocalAccuracyPracticeRepository仍要求题目杆法类别等于尝试类别。按用户批准的逐轴自由打点合同改为校验实际打点有限、在标准范围内、类别自洽及锁定轴与题目一致，保留题目归属和首杆唯一性。新增真实VM出杆与独立物理轨迹比对、保存/恢复及非法锁定轴拒绝测试；修复后通过，UI复验及最终范围见ACCURACY-SHOT-SETTINGS-20261023。失败日志unit/ui.xcresult保留，不改弱断言绕过守卫。


## FL-201 — p=2接入回归中的数值零与过期结果辅助线断言（2026-10-24）

首轮35项单测中1项失败：等价折线经平移、插值后产生约1.07e-15cm的Double舍入残差，新增测试误用精确零；改为与同组密度不变性相同的1e-10cm精度，未改生产计算或4278对对拍容差。2D/3D完整UI都在旧的guidesVisible=true断言失败：活动方案§15早已要求结果隐藏理想进球线、显示真实目标球轨迹；按现行合同明确断言objectRouteVisible=true和idealPocketLineVisible=false，重试态仍要求完整辅助线。完整击球夹具另显式开启原生击球开关，避免继承共享偏好。原失败run `2c34cf95b5d9455891ab7f4f0866326d`保留，复验与交付范围见UR-20261024-separation-p2-score。


## FL-202 — 两球走位小屏信息容量与多余球库（2026-10-25）
- 级别：P1；本轮原生自审发现，四条主流程通过不代表视觉通过。
- 现象：SE首轮自由走位长标签省略，末项压到重试按钮；固定题面仍展示共享宿主默认15球球库。
- 根因：复制侧栏后新增信息未重新约束自然高度，ViewThatFits内的无限高度使容量判定失真；paletteEnabled只禁交互，不负责显隐。
- 修复：本页完整标题启用既有长名适配、精确短标签、自然高度选择/必要时局部滚动；共享宿主新增默认true的showsPalette，本页显式false并取消其预留，其他消费者默认不变。
- 原证据：output/two-ball-practice-20261025/ui-compact-r1/attachments/；修后final-compact-r3四流程、final-pad-r2七项、final-notch-r2十二项全部通过；SE28/Pad36/刘海屏18张原图已审，标题/侧栏/球库及共享消费者回归通过，FL-202关闭。证据和范围见tasks/ui-reviews/UR-20261025-two-ball-practice.md。
- 测试工具修正另列：core-r2末路线断言漏一次跳过，core-r3 make多选择器语法错误；不以修改生产算法绕过测试，原始日志保留。

## FL-203 — 训练信息精简误改球库与提示生命周期（2026-10-25）

用户反馈球库与指定袋提示不符合预期，并明确要求保留球库、恢复分离角旧左栏。上一轮将“收进i信息”解释为持续文字，并沿用两球隐藏球库的实现；定向测试验证了错误合同，不能代替用户体验。现按五点反馈及首条击球确认修订，16逻辑/渲染＋15 UI和10张原图验证通过，最终同版安装双设备，本轮返工关闭，待用户体验。旧证据保留；新合同/状态见UR-20261025-training-hud-feedback。回写20-swiftui-developer：信息收纳与持续时间、只读与隐藏分别核对；恢复指定旧版时按技术before局部复原，不连带回退相邻改动。


## FL-204 — 两球左栏未重叠仍显拥挤（2026-10-25）
用户否决DR-432的疏密，上一轮只证明末项未压按钮，未对齐分离角的弹性组间留白。按自然高度分组并分配空余空间；不得以无溢出替代视觉目标。实现及复验见UR-20261025-two-ball-comfort；15核心＋11UI及截图审查通过，待用户复验。


## FL-205 — 成绩数据保留误等于桌面提示常显（2026-10-25）
用户要求本杆/上杆ⓘ不常显；成绩读取直接依赖长期记录，未单独定义显示时效。修复使用结果事件与3秒短提示，验证消失后侧栏和详情仍可访问；构建及7项UI/原图通过，双模拟器待复验，见UR-20261025-training-result-notice。

## FL-206 — 两球第一目标袋另配颜色破坏共用语义（2026-10-26）
用户指出第一目标袋应与其他页面统一。r1为满足双袋异色而将第一袋改成教学角色绿，误把“复用已有颜色”当成“复用同一语义颜色”；渲染/时序测试通过并不能证明设计正确。r2撤销专属绿色反馈，回到共用targetTint蓝色，第二袋青色常亮；现有测试增加实际材质与共用token一致断言。规范TP14、来源及页面卡已纠正，原r1绿色图不作认可基准；定向复验见PRACTICE-SHOT-FEEDBACK-20261026。

## FL-207 — 两球自由评分将内部公式暴露给用户（2026-10-26）

用户截图否定分项与公式弹窗，只需要最终得分。根因：沿用旧详情入口并补入新算法说明，把内部评分研究误当成产品展示需求；此前测试还验证了错误的展示合同。修复：移除两球2D/3D侧栏及结果提示详情入口，保留内部计算和最终得分。回归转为真实点击后无弹窗、无分项/公式，并核最终分与后续流程。现行TP24、页面卡、开发技能与UI规范同步；证据状态见TWO-BALL-FREE-SCORE-20261026.md。


## FL-208 — iOS 17布局测量宿主拦截球桌手势（2026-10-26）

多球首次小屏复验发现普通2D与临时俯视母球均不可拖动，权限及投影坐标正确但pan/grab/move计数为0。floor-r5原生命中链定位到FreeControlWindowProbe的SwiftUI PlatformViewHost；内部UIView关闭交互仍不足以让iOS 17外层穿透。共用ControlLayoutHost测量层显式allowsHitTesting(false)并隐藏无语义AX节点，撤回无效的页内HUD改动。floor-r6两种摆球均得到真实事件（pan15/grab1/move13）且只改母球；临时俯视/打点/布局取消与蛇彩真实进球/回放回归通过。普通摆球后的失败测试实际合法进1号，属于杆速前置未验证，另行补最小杆速断言和偏转瞄准，不能掩盖为通过。完整复验见UR-20261026-multi-ball-practice。

规则回填55-test-engineer：透明测量UIView须验证SwiftUI外层命中；拖动许可/AX可见不代替真实坐标变化。相对控件手势后先断言真实参数再期望物理结果，保留首次失败日志。


## FL-209 — 多球设置只复用勾选符号导致行高膨胀（2026-10-26）

用户对比既有训练设置指出球数选项过松。根因：多球在List行内部额外设置minHeight:44，叠加原生行留白；只复用了BTSelectionIndicator，未对齐参考页Form和选项行结构。修复采用Form与原生Button行，移除内部最小高度及plain样式，保留contentShape、单选与AX状态。范围包含2D/3D顺序球数、中八己方球数和对手球；不改变权益或题库。

- 强制检查点：参考既有设置页时同时核容器、自然行高、行内留白和整行命中；44pt触点要求针对最终行，不能机械加到内容后再叠列表留白。以同尺寸原图对比为准。
- 已应用至：`.cursor/skills/swiftui-design-system/SKILL.md` FL-209及`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。
- 验证：构建、iPhone13三项UI及SE/iOS17中八一项通过，浅深原图已审；见`tasks/ui-reviews/UR-20261026-multi-ball-spacing.md`。

## FL-210 — 训练设置只修方向仍保留半屏透明弹窗（2026-10-26）

- 用户复验退回首轮：竖屏球桌仍透在半屏训练设置下，17:17补图明确要完整实色设置页。
- 根因：把页面参考缩减为方向要求；自动化只检窗口宽高，未检承载形式。
- 修复：七入口设置替换球桌内容，保留稳定宿主及训练模型；取消恢复当前题，开始重开。追加顶部导航和桌面退出显示断言，查看原生截图。
- 已应用至：TP03、来源表、SwiftUI技能FL-210、UI规范及[任务卡](table-page-adaptation/TRAINING-SETTINGS-ORIENTATION-20261026.md)。验收结果以任务卡为准。


## FL-211 — 瞄准特写被扩成独立大弹窗（2026-10-26）

用户要求提交后看用户点和答案，首轮擅自扩成大模态、图例说明和关闭/重看操作。用户明确只要类似既有瞄准特写、多加标准点标注。根因是只复用了球图绘制，没有复用既有承载形态与交互。撤去额外视图/动作，直接扩展原快照可选标准点并贯通原投影；局部复验两入口、末题与跨尺寸。已回填P10、UI规范、来源和SwiftUI技能，证据以AIM-POINT-RESULT-CLOSEUP-20261026当前版本为准。

## FL-212 — 少球球库仅验能放下，漏检与桌面的比例（2026-10-26）

- 反馈：用户指出9球窄窗球库太大，并提供合理全屏比例；原22项功能通过不等于视觉通过。
- 根因：Palette只看窗口和障碍，少球始终取36pt；审查只核截断/可读，漏检相对尺度。
- 修复：按稳定桌宽的满库参考选基础球径，实际数量只决定总宽；保留最小档与命中、桌体独立布局。
- 规则回填：TP05、来源表、C51、SwiftUI技能。实测及边界见[专项记录](ui-reviews/UR-20261026-palette-proportion.md)。

## FL-213（2026-10-27）已解决：三球同组误作同色全花配对

已改为同组不同号、黑八固定；旧历史保留，v2指纹结束旧混组活跃段。10逻辑与2D/3D两项完整原生流程通过。根因/防回归检查点见IMPLEMENTATION-LOG.md FL-213，现行规格已同步。[证据](ui-reviews/UR-20261027-three-ball-same-group.md)。

## FL-214 — 角色索引代替球/袋步骤导致跳袋（2026-10-27）

用户复验：原第三球顺延为第二球后直接选新第三球，且首杆前缺少返回途径。按球/袋业务游标修复，单测须覆盖第三→第二袋→第二球、同袋多次点击、承接锁与真实重打；不可只验最终能击球。规则已回填SwiftUI技能DR-446/FL-214，本轮验收见`PLANNING-PREVIOUS-AND-PALETTE-20261027.md`。

FL-214功能修复已验：57项相关单元及9项UI至少完整通过一次（跨设备15次）；返回/顺延/固定名单与静态边界已核。iPad扩展设置整例中断不计通过，详UR-20261027-planning-previous-palette。

## FL-215 — 规划选择漏接触感和球定位脉冲（2026-10-28）

去除持续选中背景不等于去掉点击反馈。多球第二／第三球与角色焦点、P05及三球的角色袋只更新状态，遗漏显式确认；相邻交互页部分台面目标选择遗漏TableBallPulse。修复在合法选择事件末尾接共享反馈，常亮角色渲染／上一步不补播，固定题不放开手选。回归包含次数、重复点击、拒绝输入、原尺寸／球位恢复与真实设置往返。已回填SwiftUI技能FL-215及球桌规范TP14；证据见SELECTION-FEEDBACK-20261028及对应报告。

FL-215定向修复已验：36项不同逻辑检查与跨设备7次UI通过；iPad原中断项及扩展设置往返关闭。真机手感未验，详UR-20261028-selection-feedback。

## FL-216 — 测量菜单遮挡左栏且默认宽度留白过多（2026-10-28）

用户原生截图指出系统Menu覆盖左侧内容、选项太宽。改为来源按钮右侧紧凑popover；验证须比较真实按钮与选项frame、完整原图和点外关闭，不仅看选项存在。首轮父容器AX标识传播覆盖子按钮已修；断言保留，最终证据见GEOMETRIC-REFERENCE-20261028 r2。规则回写TP21及UI-IMPLEMENTATION-SPEC DR-447 r2。

FL-216 r2定向修复已验：3UI全部通过，原生横屏2D/3D弹层右侧、窄宽和外点关闭已核；手机／用户体验仍待验。

## FL-217 — 延迟保存任务跨过ViewModel/ModelContainer生命周期（2026-10-28）

合并视图回归中，取消后的延迟Task仍强持有ViewModel并继续写SwiftData，测试容器释放后出现崩溃。改弱持有、睡眠取消直接返回、deinit取消；不吞取消继续保存。三球完整13项、后续分离角/多球/恢复回归通过，旧失败b34-r2/merge-r4保留。定向证据见TRAINING-VIEW-MERGE-EXECUTION-20261028，不扩大为真机生命周期验收。

已应用至：`.cursor/rules/20-swiftui-developer.mdc` §经验教训/FL-217（v2.5）及UI-IMPLEMENTATION-SPEC Changelog。

## FL-218 — 静态标题与球桌节点缺少可访问性语义（2026-10-28）

系统AX审计发现共享页标题被当作过小的通用节点，多球球桌存在无描述的透明可访问性元素。标题补静态文本／标题特征，球桌补图像语义及描述；保持布局、物理和控件尺寸不变，不过滤审计。r6系统AX5浅色／large深色七类各通过，14项描述／特征／命中区／裁切审计无过滤；占位节点改无语义Spacer，只读信息去空点击手势，详情才使用44pt Button；完整状态见TRAINING-VIEW-MERGE-EXECUTION-20261028。TP09及来源表已回填，真机读屏不在本轮范围。


## FL-219 — 准度最后一题播放结束自动跳总结（2026-10-28）

补全真实额度边界回归发现：旧播放完成回调在`shouldFinish`时直接`finish()`，最后一题刚出结果就被总结覆盖，违反合并方案§最后一题完整结果合同。移除自动结束，由结果页“查看总结”显式进入；保持首杆计分／重打／额度算法。UI回归扩展到免费准度2D和3D；本机Pad最后名额完整流程r6通过（含角度／瞄准点、购买取消、结果保留和显式总结），最新iOS17/SE3相同流程亦通过。不能把本项当作旧测试口径问题；原失败与最终结果见合并执行卡。

## FL-220 — 将审计提示扩大成未授权视觉改版（2026-10-28）

本会话将“处理字号、对比度”扩大为球桌大字号适配，修改共享Token、加深底色并增加黑底、加宽和滚动布局；用户指出已明确不需要大字号适配，并否决视觉结果。根因为忽略已有范围约束，将审计全绿误当成设计目标。按用户授权撤回本轮视觉改造，保留七类合并、四类测量和数值修复；2D须使用同一3D场景地板。旧测试证据保留为被否决方案，不作为最终验收。

已回写：统一规范TP04/08/09/12/16、变更来源、`.cursor/rules/20-swiftui-developer.mdc`。最终修复验证见`UR-20261028-training-visual-rollback.md`。


## FL-221 — 内置球形单测遗漏场景初始化（2026-10-28）

新增内置模板只读/复制测试直接调用Session.setup，漏掉真实宿主和既有场景测试使用的vm.setupScene(loadsDefaultLayout:false)，另存时快照无母球导致校验失败。补齐场景初始化与cancelDailyAttempt收尾，保留原数量、身份、只读及保存断言，不改生产校验。r1两项UI均通过、单元35过1失败，原结果保留；r2在同一生产源码快照上仅修测试夹具后复验。证据与最终状态见CUSTOM-FORMATION-BUILTINS-20261028.md。

## FL-222 — 第一人称立即跟随误建动画锁，取消方向尺手势（2026-10-28）

准度每次调向请求零时长第一人称跟随，TwoViewCamera却强制至少0.1秒动画，cameraTransitionBusy随即禁用方向尺并取消当前拖动。旧代码的原生触摸及相机／宿主回归已复现。修复共用零时长语义：立即落到最新机位并清除旧连接；正时长切换仍保持动画和权限。不得通过放开业务禁用条件或改HUD样式解决。跨页面测试须读取实际杆向，而非相机上次入场参考；瞄准点首轮探针误读已独立修正。完整证据、消费者排查及最终验证见[页面卡](table-page-adaptation/FIRST-PERSON-AIM-20261028.md)。

FL-221复验：r2同范围38项全部通过、0失败/跳过；生产源码未因该夹具问题改变。双轮证据及资源回收记录见内置球形页面卡。


## FL-223 — 内置L型任意留边与数字标题机械拆分（2026-10-28）

用户否定初版L型端球离库约73mm的摆位，并明确要求母球台心、瞄准1号中心；4443标题按字符平均切开成444/3球形也被指出。初版仅验证无重叠越界，未保留用户期望的端点贴库关系，通用标题算法也未表达数字语义。修订为真实半径推导贴库和等距、台心初始母球及1号中心瞄准；标题组件增加显式可选切点而不改旧消费者。原r1/r2绿灯仅证明旧合同，不证明新要求已验。

已应用至：geometry-spatial-reasoning §FL-223；UI实施规格DR-405 v1.10；回归与原图见内置球形页面卡反馈节。

FL-223定向复验：Mac mini构建、25项测试（24单元＋1UI）及gate通过，4张两阵2D/3D原图已审；新几何和标题满足本轮可验证合同，未代签真机及用户体验。


## FL-224 — 长标题预算与跨尺寸断言混用（2026-10-29）

探索入口改名后，宿主仍把单行自然宽度送回头部预留，标准手机球库因此掉到第二行；首轮只核文案与菜单，遗漏真实布局。已复用60pt两行标题预算，标准手机原图与同排断言通过。随后小屏测试把“同排”扩成所有窗口要求，与共享规范允许窄屏／竖屏分行冲突；改为全部窗口核不相交及窗内，标准横屏另核同排。不得为统一测试强缩球径或改变既有窄屏布局。过程与复验见UR-20261029-practice-review.md。

已回写：`.cursor/rules/20-swiftui-developer.mdc`长标题布局合同；`.cursor/rules/55-test-engineer.mdc`尺寸相关断言。


## FL-225 — iOS 17 导航返回环境造成持续失效（2026-10-29）

跨尺寸复验发现自定义球形进入时卡在选择页。主线程采样在SwiftUI/AttributeGraph，几何探针数值稳定；仅凭栈中的标题函数先尝试测量去重、隐藏工具栏，均未解决。最终有界`_printChanges`沙盒追踪确认目的页的DismissAction环境持续失效，第1000次仍仅`_dismiss changed`。仅移除目的页订阅仍在共用宿主持续失效；更换共享宿主返回绑定也失败，已撤回。最终候选移除选择页内部的额外导航push，以与其他练习页一致的Group切换选择／球桌，退出由active所有者处理，保存与放弃逻辑不变；旧失败与诊断原文保留在`output/practice-review-20261029/`，最终验证见本轮UI报告。

已回写：`.cursor/rules/20-swiftui-developer.mdc`。导航阻塞应先区分模型发布、几何回写和环境失效；不得将采样栈中出现的子视图直接认定为根因，也不以增加等待时间消除失败。

## FL-226 — 主线程动画探测与SceneKit动作回收竞态（2026-10-29）

4443兼容性回归解除了进入阻塞后，连续进入L型并重开触发iOS17 EXC_BAD_ACCESS。崩溃位于主线程帧调度的SCNNode.hasActions，渲染队列同时回收资源；已有SCNTransaction锁仍复现。候选修复把动作遍历放在渲染完成回调，主线程只读加锁状态快照；不得以永久开渲染或延迟重开遮蔽问题。验证必须同时包含反复重开和动作唤醒／完结休眠，不能只验“不崩”。结果见本轮UI报告；原始崩溃保留。

FL-226 r16小屏验证：两项动画唤醒／休眠测试、4443与L型各三次击球重开均通过；整轮仍因独立探索返回问题为5通过／1失败。已回写20-swiftui-developer的动画采样与休眠规则。

FL-224测试前置条件补充：长标题巡游每次进入必须从真实菜单确认2D后再做2D投影断言；App启动不会清空上次保留的视图偏好。r15第二种题目的AX明确为3D，r19保持renderer＝stage严格断言并修正前置步骤后，四种长标题全部通过。

FL-225范围补充：上述DismissAction失效证据只用于自定义球形进入阻塞。探索页早期返回测试失败不能套用同一根因；r21分别在未开菜单和明确关闭菜单后用真实坐标触摸，两个返回路径均通过，生产路由行为未再次修改。

FL-226标准手机复验：r19两项动画唤醒／休眠、4443与L型各三次击球重开以及拖球／回放／重打均通过；原失败证据继续保留。

## FL-227 — 瞄准点信息对齐后侵占桌边留白（2026-10-29）

用户用红框指出三行虽对齐，但作答/评级贴近球桌，评级和厚薄标签仍为白色。上一轮仅检查完整显示与屏幕边界，未验证文字自然宽度与物理桌框之间的净距，视觉结论不能作为本轮通过。根因：自然宽Grid超过60pt包装框，向桌面溢出；标签helper默认白色。

修复：本页按原11/10pt字体测量稳定列容量，在Foundation显式预留右侧信息宽度及至少8pt桌边留白；动作仍使用60pt槽，默认消费者不改。作答/复练、评级、厚薄/左右/误差标签统一HUD灰色，值白色。验证需包含默认Foundation回归、实际留白断言、普通/小屏2D/3D原图与状态切换。状态见P10本轮；回写20-swiftui-developer及TP33。

FL-227复验：最终35项Foundation测试＋SE/iPhone13各1项2D/3D状态链UI通过，四张最终原图已目视。宽屏高度受限分支额外检查两侧操作锚点，避免为读数留白带动按钮。全仓gate通过；真机/用户视觉认可未验，证据见P10末节。


## FL-228 — 评分详情按钮视觉区域大于实际命中（2026-10-29）

用户反馈“知道了”需要多次点击。源码审查发现frame/background位于Button外层，plain按钮标签仅文字；上轮UI只点文本中心，未覆盖左右留白，不能证明整块按钮灵敏。修复将尺寸、背景与contentShape放入label，描边不参与命中；改“关闭”并增加遮罩关闭。定向测试分别单击左右边缘，并在底层重打坐标点击遮罩后断言仍在原result、原成绩，禁止重复点击喂绿。验证进度见评分明细页面卡；未把模拟器通过当成真机验收。

FL-228复验：SE3/iOS26.3.1两球2D/3D左右边缘单击和外部关闭防穿透均通过，原图已审；run `17f01bfcaf2541598e7e55b03238cb78`。真机点击感受待用户复验。


## FL-229 — 标题容量新规则未覆盖瞄准点旧例外（2026-10-29）

用户截图指出仅1球的瞄准点仍分行。根因是首轮将旧强制分行约定直接作为新合同例外，且UI测试沿用旧预期；测试绿未证明最新用户意图落实。修正新容量策略与独立页面接线，新增真实2D/3D标题高度/宽度/不相交断言。共享规则迁移须逐项核旧例外是否仍被最新规则授权，不能因旧记录明确就自动保留。现行TP04、实施卡和设计系统接口已同步；复验结果见TITLE-CAPACITY-20261029.md r2。

FL-229复验补记：38项布局单元与SE3/16 Pro Max各1项UI（2D/3D）全通过，四张原图已审并更新图册，项目门禁通过；真机/iPad/VoiceOver不在本轮验证范围。


## FL-230 — 自定义球形删除确认脱离所点行（2026-10-29）

用户真机截图：在模板行菜单点击删除后，confirmationDialog出现在列表上方，失去操作对象关联。确认器挂整张List，popover锚点不是所点行。修正为原生居中alert，以presenting绑定具体模板，显示名称，取消保持原数据，确认只删该模板及本机进度。复验记录见`table-page-adaptation/CUSTOM-FORMATION-PROGRESS-20261029.md`。规则回写：20-swiftui-developer弹窗锚点检查。

FL-230复验：iPhone13/iOS26.3.1删除居中、取消保留、确认指定模板删除通过，原图已审；27项单元及续练UI通过，真机待体验。

## FL-231 — 单行布局菜单暴露旧锚点偏差（2026-10-30）

默认三点首轮功能4项通过后，原图审查发现“使用”与来源行不对齐：来源中心y=168pt，操作中心y=124.67pt。新增原生位置断言复现；改用global CGRect测量仍失败，保留r2日志。调整为将按钮bounds以Anchor传递，在最终覆层GeometryProxy解析，避免提前物化CGRect丢失布局变换。坐标为编辑宿主局部pt，x向右、y向下，不涉及球桌世界坐标/物理。最终大小屏3项UI通过，默认菜单2D/3D中心对齐断言及原图均通过；复验与原图见`table-control-layout/DEFAULT-USE-20261029.md`。规则回写设计系统DR-410：短菜单需与来源行实测对齐，功能通过不代表锚定正确。


FL-204三球补充（2026-10-30）：评分详情入口最小高度与侧栏分摊空白叠加，用户指出三项得分间距过大、出现滚动。按本页紧凑要求修正自然高度与入口占位；同屏核最前进度/最后首杆、相邻热区不重叠及点击后的详情身份。实现/验证见三球页面卡本轮节，API与检查点回写设计系统DR-451 v8。

## FL-232 — K球库次要求仅展示、没有进入判题（2026-10-30）

用户指出初进题无库次提示，成功裁定未验证库次。源码确认KBallJudgement只检查第一接触/指定袋/碰B；前轮仅将分类标签改“要求”，测试仍只覆盖旧裁定。用户重申入库前/后同属观察库，不能直接改成碰B前实际库数。修复与边界见K-BALL页面卡本轮节，测试须走KBallShot实际提交对象覆盖两种时机和错误库次、缺事实反例，原生入题即时检查含库次提示。首答与历史不回算。复验：13逻辑＋3UI通过（0失败/跳过），原生入题、2D/3D原图已审，源码/门禁通过；真机及用户复验未做。

FL-204三球r4返工（2026-10-30）：用户反馈“你不感觉拥挤吗”，否定r3统一2pt间距。根因是只优化同屏完整，缺少语义层次；本轮将额外留白优先分配在进度/击球/得分/首杆之间，容量不足按实际高度收敛，禁止重新平均摊大所有得分间隙。原生复验和用户验收分列，见三球页面卡r4。
## FL-233 — 多球首杆提示遮挡3D袋口点击（2026-10-30）

- 场景：新增首杆手选球袋后，SE3的3D远角袋与“请选择第一颗球的袋口”短提示重叠；原生点击无球桌回调，2D同流程通过。
- 证据：`output/multi-ball-opening-20261030/verified-r3/`及`verified-r3-attachments/B302E955-00A8-4D51-A84C-912905CB1963.png`；日志点(278,115)，`lastTap=none`。
- 修正：多球纯信息提示显式`allowsHitTesting(false)`，有评分明细的Button保持交互。测试保留同一袋口真实点击和状态后置断言；最终复验见`tasks/table-page-adaptation/MULTI-BALL-OPENING-20261030.md`。
- 约束：球桌信息层须区分只读提示和可点结果；“无按钮”不能替代穿透声明，透明/文字覆盖也要核对底层操作。


## FL-234 — 多球返回链验收未覆盖首球改选（2026-10-30）
用户反馈上一步仍不完整，并明确首杆前、击球后都应支持选球选袋。旧UI只退至第二球，未实际点完第一袋/第一球；旧承接锁同时不符合本轮新裁定。修订取消多球锁、首球编辑优先于旧角色导航，覆盖同球确认、旧②改①、已完成成绩不变和重打恢复。证据与状态见`table-page-adaptation/MULTI-BALL-BACK-20261030.md`。规则回写55：返回必须达到产品允许的最早步骤并实际改选，首杆与承接后分别验证。

FL-234补充：r5逻辑与UI断言均通过，但原图发现旧②改①后顶部角色显示仍旧。r6提前计算角色值传给SwiftUI按钮标签，补球库角色断言；独立核对最终原图。不得以状态探针通过替代可见角色一致性。


## FL-235 — 解球提示超时后残留文字（2026-10-31）

用户截图显示信息图标消失、文字仍在。根因：questionNotices清空后降级为常驻readout，结果读数又绕过resultNotices。改为通知存在才渲染整条，补到期后的不存在断言；SE和iPad均通过。解球旧回放虚线在重试阶段连起重置球位，同轮改为重试清理，并替换测量入口。现行需求／证据见[本轮卡](table-page-adaptation/KICK-KBALL-FEEDBACK-20261031.md)。

## FL-236 — 等大提示与球库下沿未齐（2026-11-01）
- 用户指出K球／解球提示悬高；原提示居顶部空白中线，球库贴桌边，放大后仍未修共同锚点。
- 修复：共用球库实际末行中心，使同径母球／色块和球库球面下沿一致。源码DailyTemplateHeader；证据与状态见KICK-KBALL-FEEDBACK-20261031第四轮追加。
- 规则回写：swiftui-design-system FL-236；无重叠不能替代相邻同径元素对齐审查。


## FL-237 — 图谱四库范围沿用首库短轨迹完成条件（2026-11-01）

- 本轮库数菜单r2的10单元＋1UI通过，但原图复核在加塞图谱默认球形、5.5力度发现“部分轨迹模拟未完成”。旧短片段足够的15秒／500事件预算不等于四库或真正结束；首轮单元用理想几何aim，未覆盖页面实际袋口修正aim。
- 修订：只对不足四库且未证明结束的轨迹，以相同引擎／初态作有界扩展观察；母球已落袋时其轨迹独立完成，不受其他球未完成影响。物理源码和题库保持。新增真实VM当前aim、5.5／8.0八档生产回归与UI不得出现未完成提示断言，iPad截图同时断言实际竖屏窗口。后续结果见ATLAS-CUSHION-LIMIT-20261101页面卡。
- 门禁区分：r2自动断言通过是历史事实，不能覆盖原图发现的功能缺口；r2不作为最终功能交付版本。

FL-237 r3实证：真实VM瞄准下 `v=5.5 / spinX=-0.5` 在15.0秒以timeLimit退出（8事件），扩展观察通过；11定向单元通过，含最高8.0八档。规则回写55-test-engineer的真实消费瞄准与完成预算条款。最终标准手机／SE3／iPad三项原生UI通过，44张原图逐张复核，高力度与3D提示消失，闭合；真机性能尚未验证。

## FL-238 — 可选末库说明挤占既有侧栏（2026-11-01）
首轮自动测试通过，但原图发现K球requirementText追加“末库可选”后SE出现省略号。用户要求用虚线表达，故恢复原侧栏短文案，块内不加字、AX读出可选；最终四边框版本重新验证。已有固定宽度HUD不得把解释文案拼入短标题，原图截断检查独立于AX完整字符串断言。证据见集中反馈卡第六轮。

FL-238复验闭合：四边框最终包SE／iPad各2项UI通过，侧栏原图无省略，块内只有序号。首次通过测试的截断图不作为交付证据；真机未验。

## FL-239 — 研究评分精确重放误用动态JSON数值桥接（2026-11-01）
翻袋完整评分首轮58组尝试生成12题，但评分逐位复核失败：原始JSON角度分0.013664911915379285经JSONSerialization/NSNumber读回变为0.013664911915379279。诊断记录差5.20e-18；不据此放宽精确断言。修为从原始JSON字节直接JSONDecoder解码[String:Double]，再完整重跑。失败源/数据/诊断保留，见BANK-COMFORT12-20261101。规则回写55-test-engineer：严格浮点重放须验证序列化链与真实原字节，分离物理与解码误差。

FL-239 r2闭合：原始JSONDecoder读取后，24杆事件和完整评分逐位一致、独立公式及9种反例通过。首轮失败证据保留；两次工作目录按管理器回收。详BANK-COMFORT12-20261101最终结果。


## FL-240 — UI截图落盘不能依赖构建源码路径（2026-11-01）
P05修改前SE截图已产生XCTest附件，但S2 helper以#filePath反推源码output目录，被UI测试沙盒拒绝（NSCocoaErrorDomain 513），1测试1失败。附件原图已回传审查，不能把有效截图记为测试通过。改用测试进程temporaryDirectory，长期证据由xcresult附件导出；不修改目录权限或关闭沙盒。原失败保留于output/plan-three-implementation-20261101/before；本次后续角色流程使用附件保存。编译期缓存属性位置问题另见本轮报告，不冒充产品运行缺陷。规则回写55-test-engineer。

FL-240 r2（证据读取）：xcresulttool export attachments修改本地bundle内database.sqlite3，complete发现清单哈希不符并拒绝。将已检查副本标为se-r4-inspected，重新fetch未经工具读取的原件并校验；之后仅在clone副本导出，禁止更新原清单掩盖改变。状态及恢复路径见本轮P05报告。

2026-12-01复发（v79 W6 r6）：新增照片删除截图误调用旧snap helper，仍按#filePath写远端只读source/output，Code513在确认点击前中止。已改用现有纯XCTAttachment的retryCapture，保留确认/删除/重进断言，待r7。该错误属于测试证据落盘，不是删除或相机生产故障；规则55已有明确要求，不能以没看到helper内部为由绕过。

## FL-241 — 翻袋特写只接菜单未注册偏好字段（2026-11-01）

- r1真实SE/iOS17 UI测试`testAimCloseupMenuHeldGestureAndViewSwitch`失败：点击瞄准特写后仍为“未选”。原因是Bank View已开放菜单，但`TablePreferencePage.fields`尚未为翻袋允许`.closeup`，store拒绝写入。
- r3已补翻袋2D/3D能力字段，加入设置持久化、项目内共用且不污染其他练习的单测；同时补重打态回放清除特写/球心细线。最终模拟器复验进行中；证据见`output/bank-stroke-routes-20261101/`。
- 以后接入共享开关同时核对宿主能力、偏好字段许可、scene快照和实际手势，不能仅以菜单存在判断接入完成。

FL-241闭合：r3 SE17逻辑+6UI、iPad横竖屏特写手势1UI通过；SE按住方向尺时2D/3D原图已检查，开关可用且松手隐藏。旧r1失败保留，旧设备/构建已回收。后续菜单精简独立验证，不改此修复。

FL-234补充（2026-11-02）：用户发现回退到第二袋时第三球仍选中。原代码与测试沿用“保留全部草稿”，未覆盖最新要求的后续角色撤销。修正thirdKey及plan.third，补同袋重选仍需手选第三球、出杆拦截及2D/3D角色显示回归；结果见MULTI-BALL-BACK页面卡。

2026-11-02多球回退补充闭合：31项逻辑及显式2D/3D两项UI通过；8张核心状态原图已审，第三球撤销/同袋重选后待选/再选恢复均正确。r2启动路由重复键故障和r3实际2D覆盖分别留痕，r4完成真实3D补验；真机及用户体验待验，详MULTI-BALL-BACK页面卡。

## FL-242 — 翻袋／颗星完整终验首版增加耗时（2026-11-02）

第一轮冻结A/B的有效性、库数覆盖与首解六点扰动均通过，但14组各3轮的逐例中位数显示新版普遍慢于旧版；以14个中位数汇总，P50约1865→3507ms。新版本消除11个旧无效推荐、补出1组贴库有效解，并保留完整目录，不能据测试通过宣称提速。诊断发现被淘汰候选和容错探针也在构造显示折线。修订为完整物理轨迹始终保留，仅代表解从同一recorder延迟生成显示数据；新增与原急切显示逐点一致及recorder复用断言，重跑冻结对照。r2原始结果保留；最终结论见[BANK-KICK-SOLVER-20261102](BANK-KICK-SOLVER-20261102.md)。性能报告须明确目录数量、验证规则变化和逐例耗时，正确性通过不等于性能通过。

FL-242性能收口（r5）：延迟显示后继续将同幅度独立降塞试算及代表解容错限制为最多4路并行，顺序合并；真实串／并行目录与事件完全一致测试通过。14组逐例中位数P50 1876→1813ms、P95 6299→4211ms，六个非弱力Kick场景均下降；普通Bank等场景仍增时，明示而不宣称全场景加速。47逻辑全通过，完整表及原失败轮次均保留。r4显示测试夹具与r4/r5 UI遮罩误点击属于测试问题，分别改可构造库序与实际盘外坐标并保留原断言，UI最终结果跟踪专项卡。

FL-242后续测试修正闭合：r6正常构建、4逻辑复验＋两页2D/3D求解微调试打撤回UI全部通过；保留原恢复断言，盘外关闭后读数原样恢复。r4/r5原失败证据不覆盖。


FL-234 P05补充（2026-11-02）：用户第二图证明只清第三球不足，回退至第一袋仍有第二球/袋/区域。P05改为每次退步撤销所有后续意图，并验真实节点和2D/3D；不删除实体球、不改上一杆快照。用户第一图为未进球候选被展示，区域求解遗留的“最接近未进球”诊断兜底与P05可击打解混用；新增调用方策略关掉该兜底。回归包含低力真实未进球、有效目录不变、截图近似盘面、最后一球静默与重打回放。验证进展见P05页面卡。

P05 r1：35逻辑通过、2UI通过；重打回放UI失败原因已由录屏确认：上一用例离开3D，原测试未设视角，选袋未命中，首球被后来点击替换。r2所有该类测试显式从2D开始，保持真实选袋/求解/击球/恢复断言。另补最终进袋但中途目标球绕库的直进资格筛选。r2相关42逻辑及4UI全通过，但误选离线生成器跳过1项，严格队列未通过；r3构建后受设备容量阻断，未运行测试。精确回收本任务旧设备后r4同源码明确选择本任务测试，正常构建、42逻辑＋4UI零失败零跳过闭合。

FL-234多球首袋补充（2026-11-02）：用户指出P05同类残留在多球也存在。前次只修第二袋撤销第三球，原回归仍要求其余步骤保留草稿；本轮按最新授权补完整撤销链，更新旧合同断言，增加中八/追分、真实节点/袋材质、保存恢复与同袋重选。规则已回写55-test-engineer，结果跟踪MULTI-BALL-BACK页面卡本轮节。


## FL-243 — 翻袋目录把参数变体当多解、首个进袋掩盖入袋质量（2026-11-02）

用户四图反馈主路线近似、袋角反复晃动。旧全弧长归一化去重受袋口末段影响，旧搜索把进袋作为近乎同分并在首个完整成功后返回；此前190条逐位不变只证明性能改造等价，不能证明旧解推荐质量。用户本轮明确同袋同主库顺序为一个解、jaw不计，覆盖旧按碰点/路径拆分的Bank合同；Kick保持。修复和实证见BANK-KICK-SOLVER-20261102质量节，当前验证中，原现场丢失不得冒称精确复现。

规则回写：求解器性能等价、物理可行性、推荐质量分别验收；质量反馈必须补同输入候选竞争、用户定义的路线身份及减塞不退化质量。旧摘要若包含被否决行为只可作诊断，替换为明确新合同的断言，不无归因删断言。已应用至`.cursor/rules/55-test-engineer.mdc` § FL-243（2026-11-02）。

FL-234多球首袋闭合：r1发现追分新局预览连带回归，恢复原行为且保留原断言；r2取消未执行；r3仅容量阻断未跑测试，精确清本任务r1设备后r4同修正版快照34项全通过。原失败证据保留，详本轮UR及页面卡。

FL-243定向闭合：r12同0.75物理下59项测试零失败，8张两页2D/3D草稿/撤回原图已审；同袋同主库序只留一个代表，入袋质量优先且减塞不退化。旧失败/容错下降样例保留；题库按用户最新指令不处理，Debug验证不代替发布门禁，真机未验。证据及并行直进源码变化边界见`output/bank-jaw-quality-20261102/REPORT.md`。


## FL-244 — 手动求解状态与按钮槽位（2026-11-03）

本轮翻袋／颗星迁移出现三类反馈，均保留原轮次证据：r2 的相对墙表达式导致 Swift 类型推断超时，改显式循环；r3/r7 旧目录测试失败：第一轮误判为重复按主按钮，但 selectPocket 实际总会清解。进一步读取回放夹具确认遗留 1.4 杆速，旧用例依赖默认球形必须多解。最终改为本轮真实求解已证明有3解的固定球形／3.6力度，保存恢复全局力度，原多解／非法索引断言保留；r3 UI 测试通过后原图发现待求解时隐藏打点入口使主按钮上移，补用已有 showsDisabledSpinEntry 保留标准仪表高度，求解前打点禁用。补跨待求解／自由／有解的主按钮中心不变断言。最终验证跟踪 BANK-KICK-MANUAL-20261103 页面卡，旧通过不能代替新快照。

教训：统一主动作必须验证所有状态的实际槽位，不能只验标题和可点击；真实目录测试须固定球形／力度并隔离持久偏好，失败归因须与实际调用链核对，不能仅凭主动作语义猜测。落实于本轮原生 UI／状态测试，沿用现有截图独立验收规则。


## FL-245 — 防守回归测试沿用旧球组与提示预期（2026-11-03）

防守优化r1实际22项中20通过、2失败：默认球形旧断言要求原对方球组全部留桌，但允许合法落袋后应按剩余球评估；UI强读完整防守成功时按精简合同不显示的状态横幅。核对真实落袋及AX后，分别改为“剩余目标精确相等＋每颗消失球具有pocket事件”和“解目录＋击球→停稳→重打恢复”，不放宽动作后置状态。r2 Xcode27.1在无关翻袋性能测试的异构字典推断超时；拆为逐键赋值保留全部数据/断言，r3增量复验。完整结果及失败原件见[防守任务卡](DEFENSE-OPTIMIZATION-20261103.md)。沿用55-test-engineer的FL-243新旧合同归因及截图独立验收要求；不以失败后无归因删除断言过关。

FL-245闭合：r3正常构建、22项实际测试零失败零跳过；剩余目标与真实pocket事件、2D/3D解目录/击球/重打均通过，6张原图已审。r1失败与r2编译失败原件保持，详防守任务卡。

FL-244关闭：最终快照455fbcaf在r11-SE／r10-phone／r10-pad共43次测试零失败／零跳过；48图复核通过。r10-SE仅构建通过，运行前受本任务两台失败设备保留容量阻断，不算测试通过；核实归属与证据后精确退役，r11以同快照完成复验。失败及取消原始证据保留，详细见本轮页面卡。


## FL-246 — 自动求解迁移的结算忙态与旧触发断言（2026-11-03）

四页自动模式r1正常编译；P05直接结算边界在取消待算代次后未清isComputing，空桌/缺项态残留忙标题。修为结算撤销旧计算并清忙态，再按新盘面完整性调度，保留原清台静默与缺项断言。Bank/Kick旧取消用例要求同步点击产生token，已不符合150ms自动提交；改为真实自动调度后切模式，等待越过延迟断言无解且非忙，已有运行中拖动/离页取消测试保持。原失败证据与后续状态见SOLVER-AUTO-FEEDBACK-20261103卡，不把旧契约断言失败算作物理回退。

FL-246续：SE r2逻辑38项全过、2UI通过，布局1UI发现Silu回放底部略裁切。原图确认仪表占位文本自然高度超过Foundation的名义14/30pt预算；四页局部固定占位到共享预算，保留按钮尺寸和字体。用户另指出r1工具弹层遮球库，改为向下展开并断言首项低于球库，不能只检查菜单宽度和顺序。后续r4复验记录以当前卡为准。

FL-246快照隔离补充：r4复验拷入同名VM的并行目标球切换增量但漏配套scene，两个构建在setPrimaryTarget缺失处失败。r5只从已验证r3叠加本轮UI差异，主工作区并行改动完整保留；不以r5隔离通过代替并行新功能集成验收。

FL-246兼容修订：iOS17忽略SwiftUI popover.arrowEdge，r5真实断言首项Y34高于球库底84；改UIPopoverPresentationController.permittedArrowDirections=.up，r6b-SE/r6-phone各1UI通过。r6首次SE因本任务旧失败设备占满容量未运行，导出证据核实后只退役本任务两台，不绕过生命周期。Hosting白底另作r7单行修订并保留前轮原图。

FL-246关闭：r2逻辑38项通过，r6b-SE/r6-phone原生布局通过，r7标准手机最终半透明弹层1UI及10图通过。初始忙态、底部裁切、箭头兼容问题已闭环；历史失败证据与分轮覆盖边界保留于任务卡。

FL-234 P05避碰回归补记（2026-11-03）：r1扩展执行原区域测试时，`test_potOnly_singleObjectBall_solvableAndEndgamePrompt`仍断言清台文案，42项中这一项失败；现行P05合同与生产hint早已按11-02用户反馈保持静默，另一个真实结算测试也已要求空提示。保留球数/母球留台/有解断言，只将末尾改为空字符串并准确改名。新增避碰3项、真实角色接线及其他回归已通过；r2排队任务取消未执行。r3含完整尾部碰撞复核及修正旧合同断言重验，结果见`PLAN-THREE-PROTECTED-BALLS-20261103.md`。沿用55-test-engineer的FL-234/243合同溯源规则，不改生产行为迎合旧断言。

FL-234 P05避碰补记闭合：r3正常构建，42项测试零失败/零跳过；原单球进袋及母球留台断言保持，空台静默按现行合同通过。r1失败证据原件保留，r2取消无执行，详本轮专项卡。

FL-246开球反馈后续（11-03）：两页设置原“仅下次生效”合同由用户改为即时摆架，已覆盖现行TP19并移除取消项。新单元r2 composer在初始预览未结束时直接调用选择，被忙态保护拒绝；真实2D/3D通过。r3改等待实际就绪再执行，生产保护与断言不放宽；按55-test-engineer FL-161状态屏障执行，证据见BREAK-SETTINGS-LIVE-20261103。r3构建成功但测试前触发设备容量上限（0项执行），精确退役本任务r2诊断设备后，以同快照r4补跑；不改写r2/r3失败记录。r4两项逻辑全通过，r2五项UI全通过，返工闭环。


## FL-247 — 联合遮挡分类不能用粗采样跨越比例阈值（2026-11-03）

离线防守批量r1的129条射线将11题单球暴露角域高估为>5%；全量4097条独立射线审计拒绝，连续角域计算确认。完整双球遮挡仍成立，错误仅在联合挡分类。原始2500题、11题失败清单及r1源码均保留；剔除后2489题通过全量部分审计。r2改为有深度先后证明的连续区间长度计算，保持5%门槛，沿用冻结生产源码/资源，只补7长库＋4短库并与保留题去重；最终结果见[批量卡](DEFENSE-BANK-2500-20261103.md)。

已应用至：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` § FL-247（2026-11-03）。比例门槛使用连续量或明确误差界，独立细采样不得被降级为原粗采样；失败原件与补题版本分开。

FL-247闭合：r2补11题后，最终2500题通过连续角域＋4097射线全量审计、20000小扰动及四镜像类内去重；两轮物理源码/资源一致，旧失败保留。15张图逐张目视及2500题脚本检查通过；浏览器与实台未验。见DEFENSE-BANK-2500-20261103。


## FL-248 — 防守目标路线缓存早于场景初始化（2026-11-04）

新防守练习r3的7逻辑＋3UI全部零失败，但逐张原生图审查发现轨迹模式首次作答没有目标路线。phase观察器在setupScene前创建参考节点，场景初始化替换root子节点后缓存仍非空；旧probe只检查数组不空，误报可见。修复为参考绘制要求场景已建立，installQuestion清理旧引用再创建；probe检查节点实际parent，补初始化/调方向/切视图后的挂载回归，原生图必须再次确认。r1标识复制遗漏、r2主动中止、r3视觉失败原件全部留在output/defense-practice-20261104；r4复验进行中。

规则落点沿用55-test-engineer与simulator-matrix-qa已有“真实后置状态＋逐图审查”，不能以AX或内存缓存数量代替可见性。本轮仅修防守页，不修改共享渲染默认值。

FL-248闭合：r6最终9单元＋SE/iPad各3UI零失败零跳过，40张最终原生图逐张联系表复核，关键目标路线/停点及详情原图通过。iPad详情入口曾点击失败，复用共享44pt详情按钮后修复；截图前显式选择视图避免偏好污染。r5测试后诊断收集挂起保留采样及退出241记录，不冒充完整通过；最终两设备均正常退出0。详UR-20261104-defense-practice。


FL-234防守反馈接续补记（2026-11-04）：r1 App编译通过，测试目标因既有题库升级用例给只读bankFingerprint赋值而编译失败。改为以旧fingerprint构造Prepared，再初始化记录；历史可读、当前不可续练断言全部保留，不放宽生产属性。r3-phone已开始构建，不能按排队取消，保留结果；其他未执行队列已撤销。证据及后续结果见[DEFENSE-FEEDBACK-20261104](table-page-adaptation/DEFENSE-FEEDBACK-20261104.md)。

FL-248防守反馈集成补记（2026-11-04）：全量题库19个pocketIndex使用`pocket_N`字符串，DTO声明Int导致整库读取失败，首版18题无入袋事件未覆盖。App与交接DTO兼容两种精确格式且拒绝越界／坏值，题库不重写。独立Swift全库解码及往返通过，新增编号单测与原生复验中；r4失败原件保留。沿现有实际资源解码门禁，不把Python可读当作Swift DTO可读，见DEFENSE-FEEDBACK-20261104。

FL-248反馈验收补记：r5逻辑15项通过；测试恢复默认后过早查询Form顶行，以及测试直接操作结果态既有禁用的视图控件导致UI失败。按真实状态等待提示消失；跨视图结果改走受支持的重打→切视图→击球流程。保留清线／示范恢复／首答断言，生产权限不改；r7补验中，原失败保留。

FL-248溯源更正：r5/r7在筛选UI前置阶段App进程退出；两份ips触发栈位于XCTAutomationSupport日志回调及系统高日志量隔离分支，先前“单纯Form定位”判断撤回，不将其归咎业务重置。r8收敛重复AX查询、按类型定位、保留全部断言及日志检查，按原自由→筛选顺序定向补验；r7完整轨迹UI和15逻辑已通过。ips及详细边界见本轮接续卡。

FL-248反馈验收闭合：15逻辑通过；r7四项SE UI与r8按原自由→筛选顺序补验两项通过，iPad及标准iPhone各两项UI通过，无跳过。r8仅调整查询，未禁用日志／运行时检查；仅确认该复现序列已通过，不宣称XCTest框架普遍修复。全量题库实际DTO往返及双格式／坏值测试通过。67张最终实现原图复核，原失败/ips保留、资源已收尾；详UR-20261104-defense-feedback，真机和全App不在本轮范围。


## FL-250 — queue.py覆盖标准库导致补搜启动递归（2026-11-04）

第二批853启动脚本命名queue.py且顶层启动受管任务；run.py导入concurrent.futures时加载同目录queue.py，递归启动而未进入编译。上轮只看到受管run登记就声称进入编译，证据不足。已暂停并终止精确所属80037进程树1099个进程，保留startup-failure.json及全部受管日志；改名launch_queue.py并加__main__入口保护，从该目录实测queue.__file__回到Python标准库。新受管run639cac0c538a45358b7eaa360f998ac6已观察到实际swift-frontend，尚待8worker产出，不得冒称已求解。异常目录通过local_test_lifecycle.change完成API逐个收尾，拒绝项保留；结果见startup-cleanup.json。

规则改进：启动脚本不得命名queue.py/concurrent.py/threading.py等标准库名；有副作用的入口使用__main__保护。启动预检须从实际脚本目录导入其依赖并核路径；“正在编译”需编译进程/日志，“开始求解”需worker实际产出。已应用至.cursor/rules/00-orchestrator.mdc §FL-250。


## FL-251 — 进球容错角与母球出杆容错角混用（2026-11-04）
- **任务**：防守效果分修订／目标球管道预计算。
- **现象**：用户定义的是目标球对袋口的管道夹角，实现却测母球出杆方向的成功区间，并据此修改评分及讨论预计算维度。v3原生测试只验证了误解后的口径，不能作为用户要求已完成的证据。
- **根因**：未锁定角度的顶点、两条边界、输入依赖；把下球点可达与出杆误差混入目标球进袋指标。
- **处理**：撤回v3满足目标指标的完成结论，保留历史测试。按用户要求先生成目标位置×六袋的纯管道表；App评分接入与尺度调整仍待后续，不在预计算轮次悄悄修改。
- **强制检查点**：角度指标明确顶点、边界、单位及输入；目标球管道角不随母球位置改变。管道角、出杆角、切角、可达性分别命名、测试，不能共用未限定的tolerance称呼。
- **已应用至**：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` § FL-251（2026-11-04）。

- **2026-11-05闭环**：只接查表阶段仍保留旧出杆角评分，用户再次指出后已在v4撤除热路径物理搜索/出杆扰动，改为目标管道角＋同路线舒适分。母球移动不变管道角、历史成绩冻结与15终态精算/查表对照通过；ABC原生中位数9.95/5.85/3.42ms。C由用户明确选择模型另修前未评分，属于独立覆盖待办。证据见`tasks/DEFENSE-PIPE-SCORE-V4-20261105.md`，非App UI/真机验收。


## FL-252 — 无母球教学页先于视口恢复3D偏好（2026-11-05）

- **现象 / P1**：进球容错角r2交互测试通过，但截图出现3D全局裁桌；r3补真实投影边界后，SE断言桌框底452.66pt超375pt视口，初次选择、拖球、切视图后可复现。
- **根因**：新页恢复3D偏好时视口尚为零；非surface全局入口没有保留取景意图，失败的旧相机姿态被后续2D/3D往返保存。不是球位改变容错计算。
- **修复**：CameraRig非surface全局入口在零视口时保留全桌意图和方向，实际viewport到达再按现有全桌fit计算；沿杆surface分支不变。目标观察选中态改用实际framing，空球桌禁用目标按钮。
- **回归**：新增预布局3D→真实尺寸→2D/3D往返的真实SCN投影用例；UI等待相机停稳并断言桌框四边在视口，不能仅以按钮存在/操作通过验收。r7新页10逻辑＋既有5相机回归、SE/iPad/大屏iPhone各3UI和旧页1UI通过；68业务状态图已审，定向闭合。另发现FOV Float残差无法收敛，以量级舍入阈值修复并覆盖三尺寸×三帧率；逐帧参考等价性通过。直线管道模型袋角缺口独立保留。
- **证据**：output/local-test-runs/86fb8360166341d9a264e4f2e6e02eff/evidence/ui-se-r3.xcresult、se-r3-images、ui-se-r3-xcode-sample.txt。失败后Xcode卡在simctl诊断收集，采样后仅中止所属进程，结果显示interrupted；保留失败及附件，不计通过。
- **规则落点**：沿用55-test-engineer真实后置状态与57-ui-reviewer/FL-054原图门禁；本次具体断言落PocketToleranceTests/PocketToleranceUITests。


## FL-253 — 防守管道兜底必须排除主库穿越
- **日期**：2026-11-05
- **任务**：防守评分两类判定／消除未评分，S04-01-53用户复核。
- **现象**：v7把该例保留为未知；初版v8宽捕获包络给出94.9估分。用户指出8号球应封住目标管道，要求继续核对。
- **根因**：捕获口宽包络大于有效进球范围。新增连续证明／几何兜底只检查球体、切角及假想球边界，漏掉两段运动通路与有限主库的相交；绕开8号的伪候选实际先穿左主库。不能将这个实现漏检解释成已接受的模型未知。
- **修复**：使用生产TableGeometry中soundSurface=cushion的六段有限主库，对母球→假想球、目标球→捕获前缀同时检查R净距；球体仍为2R。连续角域使用线段位移界证明，不能把离散无解／两端受阻直接当全封锁。宽包络允许用于保守封锁证明，但不豁免主库几何。
- **验证**：最终36项XCTest零失败，15真实终态全部评分且查表／精算分类一致，S04-01-53为确认封锁100分，无估算标记；独立10001方向密采无同时避开主库和8号的路线，几何图已审。初次诊断测试对极限capture.entryTime强解包导致测试崩溃，改为明确记录无入口后复跑通过，失败原件保留。
- **证据**：output/defense-pipe-always-scored-20261105/rails-tests.log、corner-native.json、corner-geometry.json、corner-pipe-explanation.png；首次诊断失败corner-tests.xcresult。
- **规则改进建议**：候选中心线、球径通道、袋口角域分开；扩大候选域只能增加拒绝检查，不能绕过正式有限主库约束；合成开口与用户真实球形都应覆盖。
- **已应用至**：.cursor/skills/geometry-spatial-reasoning/SKILL.md § FL-253（2026-11-05）；tasks/UI-IMPLEMENTATION-SPEC.md Changelog。


## FL-254 — 防守选解漏评我方球进攻潜力（2026-11-05）
- **来源**：用户复核区域引导防守五例，指出杆法／库数应按需，且遗漏此前要求的我方目标球后续进球容错角。
- **根因**：旧筛选先按母球落区内部余量，再覆盖不同切角／接触侧；防守合格被当成代表解资格，缺失我方球终态价值与联合扰动验收。物理／评分复算通过不能证明训练推荐质量。
- **修复范围**：研究入口单独修订，原60条保留为历史可达证据。补我方球六袋纯进球管道角及前后比较，9号阻挡分开；杆法按联合质量需要逐级扩展，不为切角、塞或库数配额选解。生产App和正式库不变。
- **状态**：定向闭环。480源原生构建／运行通过，60条旧解补六袋角，1936份不同指标独立检查；20条重放与生产分复算通过，近重复合并后16条联合扰动4/4。F04/F05无本轮稳定解，14条仍走0°防守估计，限制写入现状MD§15。无App UI／真机验收。
- **已应用至**：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` § FL-254；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog（研究口径，无UI/API变更）。


### FL-254 v2 — 保留机会不能变成最大窗口竞赛（2026-11-05）
- **来源／根因**：用户指出F02路线2将8号绕多库送袋口太难；补我方指标后仍额外展示最大窗口代表，使保留进攻机会变成无上限优化目标。
- **修正／验证**：默认推荐取消最大窗口加选及类别配额，从15条既有完整重放代表按同档防守与四次扰动资格选7条低代价路线。F02由7次碰库／杆速2.4换为1次／0.6375，窗口仍从0.970°到1.547°。重选脚本运行、源哈希和既有扰动资格核对通过，替代图目视确认；未重跑物理或改生产。全局舒服阈值尚未定义，原生搜索暂为历史实验策略。
- **规则改进及已应用至**：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` FL-254 v2：够用条件与优化目标分开，禁止仅为更大几何指标推荐复杂路线；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog；现状MD§17。


## FL-257 — 远端快照遗漏本地 Swift Package（2026-11-12）
- **任务**：官网等待期 App 联系/法律入口验证，contact-legal-20261112-r1。
- **现象**：build-for-testing在依赖解析阶段失败，找不到Packages/CuePhysWeChat；尚未执行测试，不能报告UI通过。
- **根因**：工程已引用仓库内Swift Package，但mac_mini_queue.py快照白名单仍只有旧源码根，未包含Packages。
- **处理**：把Packages纳入冻结快照，同时排除.build/.swiftpm本地缓存与配置，原有凭据过滤保持。新增真实快照往返测试，验证包清单/源码/本地二进制制品存在且缓存/.env不入包；队列41项通过。r1证据已回传校验，远端本任务源码/构建及无引用快照已收尾；r2实机队列结果见tasks/company-website/App入口核验-20261112.md。
- **规则回写**：60-devops-release.mdc与scripts/mac-mini-queue/README.md；新增本地包必须核项目引用和快照范围一致。


## FL-258 — 球库跨模式测试夹具遗漏宿主前置（2026-11-12）

- 任务：PALETTE-CAMERA-20261112；生产故障与测试夹具分别留证。
- 基线：Composer 3D点球只提示切2D，原生UI预期失败，证明原故障。
- 夹具问题：自定义球形是`_号@UUID`实例，不能按`_号`查实体身份；容错角只有全局/目标观察，无临时俯视；自定义模板编辑仅2D、练习才有换维；旧ShotSimulation有两颗目标球上限，不能连续加入四颗；数量上限单测同步setup后尚无异步求解结果，currentPlayerAim为空，临时俯视未进入。
- 修正：按球号找新增实例并保存真实ID验证跨视图；容错角沿现有2D/3D合同；只测摆球上限时显式切自由瞄准，避免依赖无关求解。保留原上限／位置精度断言，不修改生产前置来迁就测试。
- 追加选点诊断：r3容错角落点距已有球仅0.136pt，触发重叠拒绝；r6自定义球形从远端角袋球偏移选点，重建世界z=-0.696555m越过台内边界。测试需选择台内空位，不能只判断屏幕内／不重叠。原业务校验保持。
- 测试编译：r7的嵌套tuple/map/first表达式触发Swift类型推断超时，未执行UI；拆成显式循环，补真实Simulator SDK/XCTest overlay的typecheck，再冻结复验。
- 状态：定向复验完成。r2/r6/r9/r10共19个去重用例最终通过（11UI+8逻辑），含手机11宿主和iPad4代表；最终两批3/3、1/1通过。原失败/取消记录保留，未改生产约束，详tasks/table-page-adaptation/PALETTE-CAMERA-20261112.md。
- 已应用：55-test-engineer.mdc（本条）。

## FL-259 — 连续调参UI回归沿用了旧视图入口（2026-11-12）

- **任务**：力度／方向拖动时HUD闪烁优化。
- **现象**：r1生产构建与9项逻辑测试通过，2项UI在查找`freeplay.cameraMode`时失败，尚未执行拖动；该项已位于更多菜单。
- **根因**：复用旧连续轨迹用例及新增Composer用例时，没有先核对当前入口是否在展开菜单内。
- **解决**：两用例通过更多→视图设置模式并关闭菜单，再等待击球可用、执行慢拖与持按。保留失败证据，生产代码不变；复验状态见[任务卡](table-page-adaptation/SHOT-CONTROL-STABILITY-20261112.md)。
- **规则改进**：复用历史交互测试先追当前body分支、菜单展开和AX位置；“方法仍能编译”不等于导航夹具仍有效。动态缺陷要保留手势过程录像，不用松手后的静态图替代。
- **录屏收尾**：测试外附加录制须在UI套件完成时停止并等写盘，不能等整个设备命令结束后才停止，使生命周期误判有外部进程。r1已按精确设备恢复租约并退役，原失败不改为通过。

## FL-260 — SceneKit 完整场景计时宿主延迟提交导致等待（2026-11-13）

- **任务**：3D持续研究，`cloth-support-ios-r1-20261113`，非生产App故障。
- **现象**：构建通过，首次 `render(8)` 预热无返回；尚无性能数据，不能将等待计入算法耗时或报告候选失败。
- **证据**：本作业测试宿主1410个采样栈均停在 `SCNRenderer.render` → `SCNMTLRenderContext beginFrame` → `dispatch_semaphore_wait`；本轮代码把8次render全部编码后才commit。证据保存于该作业`harness-stall.sample.txt`。
- **根因判断**：未提交的前帧持有SceneKit内部帧资源，后续render等待其归还；不能把裸Metal compute可批量编码的组织直接套到SCNRenderer。
- **处理**：仅向核实身份的本作业xcodebuild发送SIGINT并保留原快照/日志；修订为每render独立提交完成，分别保存原始GPU span与CPU编码/墙钟，再汇总六帧统计。末次同目标读回、红控和恢复合同保留；新快照 a88cbd21 已在本地 iOS 26.3.1 与 Mac mini iOS 26.2 各 1/1 通过、0 跳过，四配置逐像素相同，原阻塞未复现。原生 Mac 六配置也正常完成；Simulator GPU 时间不作为排名，详本工作包评价口径。
- **规则回写**：`55-test-engineer.mdc` FL-260。需要先做多帧有界烟测，计时合同与实际提交组织一致；多个GPU span之和不是一次command跨度，也不是呈现帧率。

## FL-261 — 根页深链不能验返回上级（2026-11-13）

- **任务**：3D研究页面回归，`cloth-support-page-ios26-r1-20261113`，快照`b1affea5...`。
- **现象**：原版完成2D/3D、临时俯视、后台恢复后，返回上级断言失败。balanced回退和safe真实击球两项通过，矩阵其余风格尚未执行。
- **根因**：`-deeplink.dailyClearance`把页面直接作为NavigationStack根页，没有供dismiss返回的上级；不是渲染候选造成的导航回归。
- **修正**：矩阵改为训练首页真实入口，返回后核每日页面消失与首页入口可见可点。保留失败，不改产品导航；r6本地三风格×三配方实际进入/返回均通过，同轮receipt与桌复用两项修正也通过，见3D研究页面检查表。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` FL-261、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。

同轮完整结果为30项中27过/3失败/0跳过；另两项为既有测试合同漂移：默认FrameDelegate已在HEAD实现首帧receipt回调，旧“没有willRender”断言过时，修为验证默认/诊断delegate均保留receipt且关闭诊断无事件；桌复用图像测试试图写`#filePath`推导的仓库目录，被沙盒拒绝，按既有FL-240改为XCTAttachment，像素断言不变。均不修改生产渲染行为。原件在`output/render-lowdim-20261113/page-ios26-r1-failed`；已clone导出附件，精确临时设备与queue工作目录关闭回收。

## FL-262 — Shader注释命中不能证明安装了另一配方（2026-11-13）

- **任务**：3D研究r6，本地受管运行`12ff42b4bcb4407bba1f485eed441b92`。
- **现象**：guard桌缓存用例第301行三次true/false不符；节点复用身份、请求/生效状态及完整场景图像测试没有同类失败。
- **根因**：测试以全文`contains("height_safe_below_mask")`判断plain函数是否存在，但guard冻结源码的历史说明注释也含该词。五种缓存序列中后臂guard恰有三次，和三条失败吻合；实际guard无plain函数定义。
- **修正**：只收紧测试为函数定义锚点，并补完整surface黄金SHA；保持节点、并发实例及缓存隔离断言，不修改生产shader、黄金注释或画面容差。原r6失败保留；r7新快照完整构建后该方法1/1通过、0跳过（8.908秒），运行`247fbbe3fb1f4a2797b9c2acee7c5511`，返工闭合。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` FL-262、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。


## FL-263 — 原生测试目标误引用仅模拟器的内容制作工具（2026-11-13）

- **任务**：3D研究原生iPad-on-Mac完整场景计量，r8快照355efdd5...，run `f4e78df318df49069f0991ce4ca734af`。
- **现象**：签名阶段已通过；unit target在AdjustmentDraftLayerTests中找不到BatchSequenceArchive/BatchShotSolver，构建失败，未执行性能测试。
- **根因**：两种生产工具所在文件明确仅`targetEnvironment(simulator)`编译，4个相关测试方法（AdjustmentDraftLayerTests两项、PositionPlayFreeAimTests两项）遗漏同等平台边界。后两项为只读同类扫描发现，不能写为本次编译日志已报错。
- **修正范围**：仅4方法内部匹配工具的编译条件；模拟器原body与断言保留，非模拟器明确XCTSkip说明不适用。不把内容制作工具移入实体设备App，不删除整个测试类，保留PositionPlayFreeAimTests原有dirty。渲染研究精确selector仍要求1/1、0跳过。r9完整原生构建已通过，精确渲染研究selector 1/1通过、0跳过；平台编译返工闭合，4项内容制作方法在本轮未运行，不能称其逻辑回归通过。不把此环境编译故障归因于候选shader。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` FL-263、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。

## FL-264 — Designed for iPad目的地在开始前拒绝UI测试（2026-11-13）

- **任务**：3D研究原生完整页面采集能力烟测，run `aab7c302ec2149a9ae569debe7e9738d`；复用r9快照`82f6dc2d...`的签名产物，仅请求reference单臂`testNativeMacReferenceFullPageTrace`。
- **现象与证据**：`evidence/tests.log`中xcodebuild在`test-without-building`阶段明确拒绝`QiuJiUITests`：`UI tests are not supported on My Mac (Designed for iPad)`。已导出的`test-summary.json`实际总数/通过/失败/跳过均为0，`test-details.json`无testNodes；`result.json`为failed且markers=0，`record-start-state.json`的spawned=false，`recorder-events.json`为空。原件保留于`output/local-test-runs/aab7c302ec2149a9ae569debe7e9738d/evidence`，本次复核只读导出文件，未打开封存xcresult。
- **根因与预飞缺口**：本机当前Xcode/Designed for iPad目的地不支持该UI测试target；可用目的地、完整构建及原生unit selector通过不证明XCUITest可运行。此前准备未在组织页面marker/录制流程前独立确认该测试类型的执行能力，首次实际烟测才暴露限制；测试体与App页面步骤均未开始。
- **处理与边界**：保留失败，不修改App或移除测试gate迎合平台。不计页面功能、画质、完整页成本或FPS结果；0失败不是通过。直接原生App启动、CUA与xctrace作为待单独验证的替代入口，不能据此标为已通过。本条完成事实/规则回写，整页采集能力仍待替代路径实证。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` FL-264、`tasks/IMPLEMENTATION-LOG.md`、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog；独立复核目录`output/render-lowdim-20261113/native-page-ui-support-r1`。

## FL-266 — 综合采集临时缓存耗尽磁盘（2026-11-13）

- **任务/证据**：整页r2 `cf10c0216571482dae4500991aeea227`。真实started通知已收到，六次CUA切镜头已执行；保存阶段日志明确 `Could not trim file: No space left on device`。无完成TOC/summary，不能验证实际动作窗口或App性能。owner/recorder已退出，run.json因收尾写盘失败仍为running；保留该原始状态并加hold，不补造退出码。
- **根因边界**：未预算Game Performance原始系统缓存和封存峰值；r1、r2各产生约12GiB独立ktrace，远大于r1最终661MiB。未证明具体Apple内部缓存算法；不是候选shader失败。
- **处理**：只回收已结束r1的单个冗余缓存，记录SHA/inode/无句柄和归属的强时间关联限制；最终trace与导出保留。r2凭辅助进程cwd/fd证实归属，完整ktrace移入该run/work，精确结束孤立DTServiceHub；partial与原始错误日志完整保留。物理可用空间6.43→19.36GB，详`output/render-lowdim-20261113/native-trace-storage-recovery-r1`。
- **修订/状态**：下一轮先Time Profiler＋Activity Monitor＋App signpost轻采集，私有TMPDIR、空间门禁及前后量测；GPU单独验证。此处尚未新实跑，不宣称采集返工闭合或整页收益通过。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` FL-266、`tasks/IMPLEMENTATION-LOG.md`、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog；App/UI API不变。

## FL-265 — trace封存超出启动器总等待且仍写入evidence（2026-11-13）

- **任务**：原生完整页采集结构烟测，run `9625f2e275fd43e98ed17714bde21ab2`，r1启动器SHA`aa1406d6...`；attach真实r9 App PID2918，Game Performance + Activity Monitor，录制上限20秒、窗口30秒。
- **现象与原始证据**：`evidence/record-stdout-stderr.log`已输出`Reached specified time limit, ending recording...`。冻结的`evidence/run_direct_trace.py`把启动后120秒作为capture+sealing总限；超时向owned recorder PID4602发送SIGINT，再等60秒仍未返回，`summary.json`记failed/retainedRecorderPID=4602/performanceAccepted=false，未取得recorder正常退出码。`record-command.json`显示仍可写的capture.trace直接位于evidence，生命周期当时已结束并对其记录指纹。
- **后续观察**：主控随后核PID4602已不在，观察trace临时体积约12GB后收敛到约661MB并迟到落盘；这是后续观察，不补造退出码，也不证明完整表/时间归属通过。原failed保留；恢复由另一受管作业clone后只读分析，不回写原结果。本次未据此报告App成本、FPS或候选收益。
- **根因边界**：启动器未充分区分录制时限、封存等待与不可变证据冻结；工具已进入结束录制阶段仍被统一总限判为失败，而且尚有写入者的trace进入evidence。Apple内部封存耗时原因未知，不猜测死锁、压缩或符号处理根因；不是App或shader失败证据。
- **修订方向／状态**：r2正准备独立600秒封存预算、非阻塞状态等待、真实started通知、mutable产物先放work，退出及稳定后再转evidence；此记录时尚未完成新实跑，不能称返工已验证通过。旧失败与迟到恢复证据分别保存。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` FL-265、`tasks/IMPLEMENTATION-LOG.md`、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。r1只读分析见`output/render-lowdim-20261113/native-direct-smoke-r1-analysis`。


### FL-266复发 — 真机三分钟联合采集封存空间不足（2026-11-13）
短烟测成功后延长至180秒操作并增加独立GPU，开始约9.35GiB未覆盖临时缓存与封存峰值。16:46:14出现ENOSPC，Instruments退出，Run5 CPU/GPU完整结果不可用。用户完成13杆且明显发热，不能要求其为工具失败立即重测。原始文件与失败日志保全；按用户要求停止扩展恢复，使用Run3约47秒有效操作段分析。规则回写55-test-engineer v1.18；未验证新的长录制，失败不改成功。详PHONE-HEAT-20261113.md。


## FL-271 — 历史性能对照夹具与采样导出前置条件遗漏（2026-11-15）

临时俯视采样的前三轮分别遇到新版单测字段与旧版产品不兼容、缺少 DAILY_ADAPTIVITY_DIR、Xcode 重装后仍从旧容器 UUID 导出的问题。未把这些失败计作性能样本。隔离 scheme 同时移除 Testables 与 BuildAction 的无关单测目标，显式传入测试证据目录，并在测试结束后重新获取 App 数据容器。第四轮 B/A/A/B 的四个 UI 用例全部通过、20 份 JSON 导出完整、安装包 SHA 全匹配。失败回执与最终证据均保留，各受管工作目录已 complete/reclaimed，原退出码保留。后续同类诊断先核测试目标依赖、helper 环境契约和测试后的容器身份；普通 2D 规范化会预热渲染，不能作为完全冷缓存首次打开证据。详 `tasks/topdown-latency-20261115/RESULTS.md`，本轮修订限研究脚本，未改正式 App。

FL-271补充：真机细分探针预检两次拒绝非唯一frames锚点，限定探针类后r3构建通过。已应用至 `.cursor/rules/55-test-engineer.mdc` § FL-271、`tasks/IMPLEMENTATION-LOG.md` 与UI实施Changelog（2026-11-15）。

FL-271补充（渲染等待复捕）：首个实时监控器在 XCTest 重装后仍读旧容器，人工 600ms 渲染延迟存在但未触发宿主采样。失败运行 `5044f2f8ff544e5cb5dc59f1d95bb9e0` 保留；改为监控中持续重新查询容器、绑定会话/PID/包路径后自检捕到实际渲染线程 sleep 栈。人工延迟数据不算性能复现。后续每轮启动时冻结 runner.py；不能把运行中编辑后的脚本当作已加载进程的源版本。

FL-271补充（外部shader调试）：完整warm首轮5feec960…已取得6次开关/48次library输入，但LLDB截住XCTest SIGTERM造成收尾失败，原失败保留。后续设置SIGTERM不stop，cold/warm-r2/hash等轮正常结束。灯光返回断点callback返回false时SetOneShot未按预期移除，产生source=null噪声；顺序结论只取真实复制入口，首次缓存的intensity字段不使用。修订为显式删除返回断点、只捕临时场景，60ba7d43…两次开关实得10入口/10返回、0空关联。LLDB暂停/求值数据仅用于shader归属，不计入性能基准；已同步55规则、实施日志及UI Changelog。


FL-271灯光字典续查（2026-11-15）：d015轮复制返回地址在求值/自动继续下出现延后错关联，入口/返回总数相同不足以证明身份对应；改为在真实C3DLightingSystemAdd读取内部node/light/type。88732轮因LLDB未知free返回类型拒绝清理表达式，原失败保留，显式函数签名后的9ec7411轮6次通过。私有布局必须由当前框架反汇编推导并校验Mach-O UUID；独立字典重放不可写原renderer字典。规则已应用至55-test-engineer，详见topdown-latency-20261115/LIGHT-DICTIONARY-ROOT-CAUSE.md。

FL-271追加：d5e08869暖缓存重放因LLDB局部名d2撞系统符号失败，保留原件；改为任务唯一前缀变量。入口/枚举局部可读证据与整轮失败分列，规则已应用至55-test-engineer及UI Changelog。


FL-271候选验证补充（2026-11-15）：固定Git归档首轮构建因6个Git忽略的球房USDZ缺失失败；按PBXResourcesBuildPhase遍历所有真实引用，6个当前资源与冻结原包逐字SHA一致后补入隔离快照。首次本地副本因并行磁盘增长ENOSPC，未构建；迁远端。注入前唯一性检查曾拒绝错误dismantle参数锚点，修正后重注入。原失败不计性能数据；详 CANDIDATE-VALIDATION.md。

FL-271候选时序补充（2026-11-15）：app.screenshot裁切不作全屏视觉通过，改用XCUIScreen且断言实际横屏。取消sleep仍可能被XCTest导航/idle等待覆盖，须用prepareComplete与实际打开事件证明竞争窗口；R7三次测量执行成功但首开456–585ms，候选性能门槛不通过。已应用至55-test-engineer，正式代码未改。

### FL-271补充：球桌入口探针场景归属与副本复用（2026-11-15）

R1首次进桌时，HUD底图创建的第二场景覆盖了主场景探针身份，缺少主场景首帧；该首次仅保留分段记录，不计完整耗时。R2把绑定固定在ViewModel主场景。R3重建仍只按R1改动清单恢复副本，漏掉R2新增探针文件，锚点断言失败，未构建/未执行测试；失败作业`65bdab43adc54682b9f5cd07bbab3a34`保留。R3b改为以干净完整源哈希逐文件检查和恢复，再重新注入。源码Git路径审计首次因默认转义中文文件名中止，改用tar流逐文件校验，3412项吻合。以上均为研究夹具返工，未改App。详[入口诊断](table-entry-latency-20261115/RESULTS.md)。已应用至55规则FL-271和研究run.py；原失败不改写。

## FL-272 — 球形恢复后重算提前丢弃微调输入（2026-11-16）

- **任务**：七页球形记忆 B3/B4。
- **现象**：新增真实求解微调回归中，翻袋保存力度2.02，恢复后变成catalog的2.00。字段往返与自由模式用例均通过，不能替代求解完成后的核对。
- **根因与修复**：restore存入pending输入后，自动重算入口调用invalidateSolve将其清掉；翻袋和颗星共同修复为重算启动保留pending，球位／袋口等真实编辑仍撤销pending，只有新解匹配后才应用微调。补颗星同类实际求解测试。
- **测试脚本问题**：共享教学菜单关闭按钮只有“关闭菜单”label，不能套每日HUD的menuClose ID；iPhone导航转屏必须等待控件可点击且frame稳定。旧失败与本机中止轮次保留，修订独立复验。
- **证据与状态**：[结果记录](table-page-adaptation/BOARD-MEMORY-RESULTS-20261116.md)，final-validation.xcresult保留原失败；最终复验见结果记录。
- **已应用至**：`.cursor/rules/55-test-engineer.mdc` § FL-272。

FL-272补充：iPhone返回首页后搜索框已经存在，原生用例仍重复switchTab，当前标签非hittable导致测试失败。按真实导航状态跳过冗余切tab；独立页面复验另列r4，不以iPad通过代替手机验收。App导航未改。

FL-272最终复验：iPad25＋8项通过，iPhone17项功能与1项七页隔离通过；导航脚本修订后的7页独立流程全部通过（0失败／0跳过），原失败保留，返工关闭。证据见七页球形记忆结果记录。


## FL-273 · 灯光已安装不代表新材质已完成显示映射（2026-11-16）

台呢/球C档接入首轮：三视角生产与独立C档公式逐像素一致，但同一AngleTrainingScene二次setup后的TaiNi无提亮标记，材质生命周期用例失败（1通过/1失败）。旧S267AreaPanel存在导致MobileReferenceLighting.apply提前返回，而新台呢已由setupTable替换。修正为显示映射在apply的defer独立幂等执行，不以灯光节点存在代表新材质已配置；动态球/台呢重建入口仍各自接入。未删除原断言或放宽像素门槛。

原失败7e7ca19e6fdb43378419d24d429d099e的xcresult、原始截图、冻结改动源已保留，工作目录已回收；修订轮028a6268706f421d83cd5034c8caeb29构建成功、2通过/0失败/0跳过；FL-273关闭。此处不宣称旧版二次setup所有其他渲染行为已完整验收。

- 已应用至：`.cursor/rules/55-test-engineer.mdc` FL-273、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog，最终状态查`table-page-adaptation/TABLE-BRIGHTNESS-PREVIEW-20261116.md`。


## FL-274 · 按钮适配最终复验的共享源码与冻结副本返工（2026-11-16）

全 App 按钮适配的最终增量构建读到并行菜单修改的中间状态，TrainingHomeView 的 BTCompactMenuAction systemImage 调用编译失败。未覆盖其他任务修改；待完整初始化器落盘后，冻结源码/资源/项目后重建。冻结首轮 Swift 编译通过，但打包校验发现遗漏根目录 project.yml；补齐配置后 build-frozen-r2.log 构建及打包门禁通过。原 build-final.log 和 build-frozen.log 保留，不混作通过证据。

已应用至本轮冻结快照与 `tasks/button-shapes-appwide-20261116/RESULTS.md` 的分轮证据规则：记录源码哈希、完整构建输入及失败日志，初轮截图与最终补验分别归档。最终 487 文件哈希与工作区一致，角度行空白区切换及主题菜单选择实测通过。FL-274 关闭；不代表真机/全页面状态回归。


## FL-275 · v66空间落台接缝与首次落点记录（2026-11-17）

- 新页默认三球跳球首轮原生测试无法完成。0.288秒落台的相邻台呢面法向仅差1.84e-7，却产生冗余冲量约束并触发jointImpactIterationLimit。新模型单独合并同材质、差≤1e-6的法向；旧模型默认阈值0，原TableGeometry文件字节恢复，未放宽几何指纹门禁。实测失败状态的不增能断言与默认三球完整击球随后通过。
- 最后审查发现：首次落台不能以接触后的垂直速度≤0判定；反弹的出射速度已向上，会错过首次落点。a9d291d2改读已接受台呢接触的入射状态，并验证此前确实腾空；增加首个反弹位置断言，R10 15项单元及完整原生UI全部通过。
- 原生慢放菜单最初未滚到末项；旧准度测试误用标签名；旧杆测试直接写源码目录／读源码资源。分别修正测试操作、入口选择器、XCTest附件及Bundle资源，不改旧页面业务。新页R7/R8流程、旧杆42项与布局47项通过。
- 原始失败、逐轮快照、截图和基线均保留；4项旧Physics与1项旧捕获来源断言在e632be76基线同样失败。不能将失败全集改称通过，也不把候选材料／模拟器结果称作实球标定。
- 已应用至：SpatialPracticeTests的接缝不增能／三球起落／首次反弹断言，以及[实施记录](spatial-v66/IMPLEMENTATION.md)分轮账本。R10最终构建、15项单元与1项原生UI通过，FL-275工程返工关闭；实球／真机验收另列。


## FL-276 · 扎杆与跳球共享接线和整页验收不完整（2026-11-17）

- 状态：⚠️ 返工，方案已确认；用户收敛为仅3D（v66.5）。R0基线冻结完成，R1候选验证中，尚未通过整页验收。
- 事实：临时俯视被canEdit整体禁编；打点盘延期检查绕过可达区；ShotReplayCamera只begin/finish缺原杆捕获/showShot；回放速度作为动作导致关闭菜单。默认构图、面板及大盘/拖放/布局/缩窗等验收不足。既有物理测试和代表流程保留其有限证明力。
- 原因：把共享组件引用当作继承完成，未沿真实参数、回调、业务后置状态查完整链，整页交付表述超过证据。
- 用户最新范围：左上开球，重打/回放原位，方向右侧抬杆滚轮；空间曲线/轨迹档、精简菜单、不含进袋模式；摄像头规范、计算静默、母球/目标球自动回收；计算效率与有帧率仍顿挫分开定位。
- 处理：按[需求真源v66.5](../问题集合_v66.md)实施，保留v66.3/v66.4历史；R0完成，R1修复落台交接和贴库接缝并验证，R2–R6未开始。真机/实球校准/用户认可单列，不关闭本FL。
- 已应用至：`.agents/skills/table-page-adaptation/SKILL.md` §经验教训/FL-276（v1.7，2026-11-17）；UI规范Changelog、页面卡和PROGRESS同步纠正。


## FL-277 · 相机基线拖动误命中球与选择器漏跑（2026-11-17）

v67 B0的r3正式入口UI用例绿灯，但原始grabCount与球位复核发现第一人称／全桌观察的预设起点进入48pt抓球区，三个动作实际移了目标球。第9–13状态不作为同球形相机对照；第1–8状态的原始数据分别保留。另有手动跟杆单测实属SimpleCueCameraTests，却按TwoViewCameraTests选择，队列完整性校验正确拒绝缺项，不将XCTest整体绿灯计为8项全过。

修订：按实时球投影选择距球>60pt且位于中央无HUD区域的起点；每个采集状态断言完整球位字典不变和grabCount==0；选择器按真实所属类复核。r4仅修正选择器，尚未执行时已取消；r5同时修正手势并重验。原始失败/录像/源码快照保存。r5的7项逻辑测试通过，UI在进入P01后横屏锁定仍在旋转时误点菜单，尚未开始相机动作；实际8项中7过1失败。r6增加实际横屏窗口与菜单位置稳定2秒的前置条件后重验，不能把延长菜单存在等待冒充正确点击。**工程返工已由r6实证关闭（2026-11-17）**：8项全过、0跳过，13状态完整球位字典不变且grabCount=0；独立投影最大差0.000073px，方向尺两次实际改向。原始失败保留。App机位和业务行为未修改。

- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-277，`QiuJiUITests/DailyAdaptivePanelUITests.swift` CameraV67BaselineUITests，`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。


## FL-278 — v67 P01 相机时钟独占访问崩溃（2026-11-17，崩溃返工已关闭）

- 严重度：P0，未交付试点候选，其他页面未启用新策略。
- 复现：冻结作业 `camera-v67-pilot-r1`，iPhone16Pro/iOS26.2；四项原生集成在 `CameraRig.update(deltaTime:)` 报 `Fatal access conflict detected`，正式入口切3D亦受影响。离线纯值内核不能覆盖宿主可选值的访问生命周期。
- 根因：`p01Camera?.advance(to: p01Time + dt)` 对可选结构体开始独占修改后，参数中的 `p01Time` getter 又读取同一个存储。
- 修复：先读取/计算 `nextTime`，再调用 mutating `advance`；不关闭 Swift 独占访问检查，不放宽原断言。
- 回归：原四项集成加原生正式路由；最终源码重新冻结后运行标准/紧凑手机与iPad。r1原始崩溃和失败证据保留。r6标准手机8项P01集成全部通过，包含原崩溃路径；正式入口完成14个相机状态并实际击球，未再出现访问冲突，崩溃返工关闭。r6整轮仍有9项夹具/旧断言失败，不等于整批通过；详见相机实施账本，r7继续原生矩阵。

## FL-279 — v67 恢复机位与实际杆向不同步（2026-11-17发现，2026-11-18标准手机返工已关闭）

- r7原生回放结束后，迟到预测更新杆向并把已恢复眼点挪动约1.4mm；r9按预测/盘面/机位请求代次恢复后，严格眼点断言通过。
- r9继续到重打，盘面逐球world值完全恢复，目标/球袋/速度/打点相同，但杆向从(0.7658027,-0.6430756)变为(0.7679293,-0.6405346)。原始JSON与失败xcresult保留在`output/camera-v67/b3/r9-standard`。
- 根因：只恢复相机快照仍允许普通重新求解路径重新选同袋内的瞄准点；原始自动推荐保留的pocketAim与重建后的普通候选不一定相同。不能仅让相机“看起来没动”，同时接受球杆偏离原轴。
- 修订候选：仅P01在完整盘面及当前输入严格匹配时复用原有有效SolvedShot，作废迟到预测，再恢复机位；回放带回进入前结果，重打带回原杆结果，后台恢复复用仍有效结果。参数/方向/盘面已变时拒绝旧结果。物理求解器和旧页不变。
- 验证：r10严格回放眼点与重打杆向通过；r11修正FreePlay前台重复recompute后仅有约8e-8m Float重建差异。r12前台eye/aim/quaternion按1e-6、FOV按1e-5比较（新增朝向/镜头断言，回放/重打严格断言不变），标准手机完整击球→回放→重打→前后台→退出用例通过。旧预测取消、新参数/手动方向优先和后台复用集成已通过，毫米级缺陷在该容差下仍会失败。原始失败均保留，工程返工关闭；其他尺寸结果独立记账，不代表真机手感认可。
- 同轮夹具返工：靠库2D拖球把球落点误当手指终点，漏掉生产52pt指球间距；补偿真实既有间距，原落点容差不变。3D拖球加大位移越过死区并增加实际球位改变断言。


### FL-277 补充 · 菜单关闭误选球（2026-11-18）

v67 r13小屏UI中，iOS17将自定义菜单视为Alert，测试点关闭层中心后实际目标从1号变8号、自由变进袋，球位与grabCount不变。相机按新目标响应正常；只验球位不足以证明观察流程没有改业务。r15改为实测空白窗口点，仅处理iOS17已证路径；关闭前后检查模式/目标/袋，切视图检查实际菜单值，再保留原机位严格断言。原失败：`output/camera-v67/b3/r13-compact/menu-selection-delta.json`；复验待回填。


v67最终补验（2026-11-18）：r15小屏主流程1/1通过，菜单前后模式/目标/袋保持，2D往返严格机位断言通过；FL-277菜单误选球夹具返工关闭，原始r13失败保留。FL-279完整恢复同时由r13小屏和r12 iPad通过，三尺寸恢复证据闭环，不代表真机手感/性能或用户认可。

## FL-280 · 待选袋的贴库盘无法切到第一人称（2026-11-19）

每日清台正式页侧看后按第一人称，实际机位没有变化。用原盘坐标在应用宿主复现切镜请求被净空检查拒绝；调试进度盘的母球心在库鼻线上。把球放到物理合法的贴库位置后也需覆盖，两个盘分别登记。切换测试使用实际机位、当前杆姿和台模视线，比较出杆许可、盘面及重放终点。另有蛇彩拖动命中信息条，改用无遮挡台布后通过。[两盘和各设备证据](camera-v68/RESULTS.md)
- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-280。

## FL-281 — 每日清台长菜单从子菜单返回时跳到顶部（2026-11-20）

原生旧版中，滚到「瞄准模式」进入子菜单并选择「自由」后返回，该行从 y=242 移到 y=569，超出菜单可见区。一级菜单与较短的选项页共用滚动容器，切换内容时偏移被压回起点。现将两者分开，保留隐藏的一级菜单，关闭整个菜单时释放。回归对照进入前和返回后同一行的纵坐标，并区分返回、关闭和点外退出。[页面卡](daily-adaptive/CURRENT.md)

- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-281。

## FL-282 — 改名漏迁 Git LFS 规则，指针被当作模型打包（2026-11-24）

- 事实：CuePhys 路径下生产模型仅134/132字节，真机产物亦为指针；旧门禁只查文件存在。
- 修复：迁移.gitattributes/.gitignore路径，恢复哈希匹配LFS对象；源和产物门禁拒绝指针、无效ZIP、无USD场景及CRC损坏。
- 验证：构造性脚本10/10通过，原坏包被拒绝；原生验证状态见[修复记录](launch-20261110/CuePhys模型资源修复-20261124.md)。
- 已应用至：`.cursor/rules/60-devops-release.mdc` FL-282、`scripts/verify_model_packaging.py` 与对应测试。

## FL-283 — 真机回归混用了模拟器入口、在线身份和 AX 命中前置（2026-11-25）

- 事实：普通 Debug `-pro.route` 被模拟器条件排除；Composer 测试串入仅模拟器存在的 Batch 工具；内存库仍会使用真实身份同步，改变训练初态；通知授权框阻挡休息操作；每日横屏按钮可手指点击，但 AX 报告不可命中。
- 修复：普通 Debug 路由与模拟器工具分界；拆出 Batch 专项；训练/每日/系统用现有离线身份夹具；在真实弹框出现时处理权限，通过真实控件延长休息；每日用可见按钮中心触摸并检查菜单、返回、方向和原入口位置。未修改生产球桌布局或扩大点击区域。
- 证据：现存原始失败和诊断保留，training同名旧证据缺口已披露；最终逐方法证据见[真机报告](launch-20261110/cuephys-rename/PHYSICAL-20261125.md)。未复现的 Composer/K-ball/快照/长巡游失败只记录复验，不编造唯一原因；移除未消费探针的结果不等于证明所有AX失败同因。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-283及UI实施规范Changelog；真实Apple授权与离线UI证据分列。

## FL-285 — 通知状态发布早于写入，点击未进入训练页（2026-11-25）

- 真机事实：17:19提醒送达，点击回到App仍显示训练目标页，原跳转断言失败。
- 根因：`@Published`在willSet发送，onReceive同步调用consume重新读取旧pending=false；通知打开App不等于导航已消费。
- 修复：通知订阅通过主RunLoop调度后消费；保持目标训练首页及当前训练VM语义，不加入经验延时。
- 验证：独立Combine实验复现原链路漏消费；真机修复后送达、点击进训练首页、关闭取消和恢复原设置1/1通过（551.879秒），原失败和恢复记录见[真实服务验收](launch-20261110/cuephys-rename/REAL-SERVICES-20261125.md)。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-285及UI实施规范Changelog。

## FL-286 — 同步列表500条截断被误报为全量完成（2026-11-25）

- 真机事实：云端1281条训练记录，本机只恢复501条；原客户端对两个GET仅请求一次，服务端limit(500)，却推进最大updatedAt并显示完成。
- 修复：同端点page=1有界分页信封，updatedAt/_id稳定游标、账号/类型绑定和服务端时间上界；客户端逐页获取，全成功才交给恢复层，断页/循环/换账号均失败。无旧Bundle迁移或Schema变更。
- 验证：隔离真实Mongo+HTTP两类各1201条、7页、同时间戳/隔离/增量/无效游标通过；原生APIClient25/25、后端45/45通过。生产三文件备份后部署、哈希匹配且health200；真机1/1通过，云端1281条全部恢复，另保留原本地未出杆草稿1条和游客3条；逐个ID及原内容摘要核对通过。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-286、`.cursor/skills/rest-api-backend/SKILL.md` 同步说明、内容数据契约§2.5、ADR-P2-20261125及UI实施规范Changelog。

## FL-287 — 宿主单元测试的失效通知清除真实会话（2026-11-25）

- 事实：本人Apple重登通过后，APIClientProfileTests模拟401返回authRequired；随后真实账号页消失，分页UI在登录前置失败，未执行同步。
- 根因：测试已隔离URLSession和TokenStore，却沿用NotificationCenter.default。模拟401通知被宿主App接收，调用真实invalidateSession；测试凭据隔离不等于副作用隔离。
- 修复：APIClient注入NotificationCenter，生产默认保持default；测试使用独立中心，断言本地失效通知到达且全局通知为零。训练库未因此删除；用户本人已重新授权恢复真实会话，正常冷启动1/1通过。
- 验证：修复后APIClientProfileTests真机25/25、0跳过通过；原失败结果保留，不能算分页实现失败或Apple授权失败。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-287及UI实施规范Changelog；实际账号恢复与分页结果见[真实服务验收](launch-20261110/cuephys-rename/REAL-SERVICES-20261125.md)。


## FL-288 — iPad缩窗回程的额外安全区形成黑边（2026-11-26）

v73联合验收中，两新页复用的BTTeachingTablePage在iPad最大化后，SwiftUI内容安全区与UIWindow安全区不同步；普通padding补偿让3D背景无法延伸，renderer出现32点顶部黑边。不能将系统外层content高度变化直接等同球桌变化，也不能仅以窗口全屏判通过。共用壳改用safeAreaPadding保留HUD避让语义；原生同时记录系统窗口、SwiftUI内容、实际SCNView视口及返回前后原图。b5-close-r3双模式及旧自由页缩窗/回程3项UI通过，共用相机77项单元通过；DR-471已回写统一规范与组件约定。相关原始失败与修复证据见tasks/spatial-v73/IMPLEMENTATION.md。

## FL-289 — 空间答题未继承当前瞄准辅助与直接示范（2026-11-26）

用户反馈两页缺特写、瞄准线穿目标、找不到示范。原实现以固定3D错误地把TP23列不适用，直接绘制到库边且未走AimLineGeometry；虽然解锁逻辑通过，入口藏在菜单，偏离同类页原位示范。同步修复两页，特写只用当前用户输入，不泄露参考答案；复用共用截线、覆层、默认偏好和示范按钮。用户新增“合法首碰后允许碰黑八”和精简文案按新合同处理，不冒称旧合同测试已覆盖。规则/真实VM测试已通过；原生验证与最终证据见tasks/spatial-v73/feedback-r1/PLAN.md。已应用至table-page-adaptation的共享接线检查与UI实施规范DR-472。

### DR-473 / FL-290 · 示范取景与出杆顺序（2026-11-26）

扎杆/跳球原示范用showShot(nil)发起第三人称转场后立即出杆，且先取景后更新参考杆姿。v73.5改为初态球位→参考输入/真实杆姿→统一第三人称默认同步复位→确认无过渡/待布局→锁定出杆；失败恢复原现场，不以固定延时掩盖。个人回放仍恢复原杆镜头；示范停止/结束仍返回用户原观察视角。验证见tasks/spatial-v73/feedback-r2/PLAN.md。已应用至球桌规范TP25、table-page-adaptation的FL-290检查。

### FL-291 · 相机重复请求身份需随实时杆姿失效（2026-11-26）

v74去重初稿只在显式select创建目的地身份；restart:false的实时updateShot可改变目标后再回到原杆姿，旧身份仍匹配，导致后续显式请求被误判重复。新增A→B→A用例先取得失败（38项中1失败），再在真实杆姿变更时作废destination；38/38纯值通过，最终iOS宿主及原生证据以tasks/camera-v74/B2.md、B3.md为准。正常selection120时间曲线不变。另一个辅助轨迹旧断言由修改前冻结源复现12次相同失败，按连续预览保留完整旧轨迹的现行合同修正，未改轨迹生产逻辑；两类问题不混为一因。

FL-291 B3补充：合并第三人称抬杆眼高后，两个序列测试仍以缺省旧眼高构造参考，产生18条高度/俯仰/投影断言失败；仅将三个参考构造与正式启用标记对齐，保留原误差阈值。原失败及复验结果见tasks/camera-v74/B3.md；不修改相机生产行为求通过。

FL-291最终验证：序列参考还需补全正式firstPersonSetback几何配置，首杆未提供addressButtOffset时不能走0.90米旧fallback；最终新鲜构建2/2通过，原0.1/1毫米精度保留。B3 124个相机/宿主及19个不同原生UI方法最终通过，真机体验另列。详见tasks/camera-v74/RESULTS.md。

### FL-292 · 侧看调杆接线须保留其他相机模式合同（2026-11-26）

v73.6 B1将方向条改为共享updateP01TargetCue以保持侧看眼位，旧全桌观察→调杆回沿杆测试揭出overview被意外保留。不是改变旧测试断言：overview分支改走已有followP01TableAim，其他侧看继续用preservePose。b1-compat-r1旧回归与新侧看测试2/2通过；首次补丁Swift运算符空白错误及原失败日志保留。共享API名字不能代替各模式行为验证。已回填球桌适配技能，本轮证据见spatial-v73/feedback-r3/B1-RESULTS.md。

### FL-293 · 过障中心截面不等于连续轨迹最近点（2026-11-26）

v73.6 B2首稿跳球在“母球起点—障碍中心”法向截面测量投影净距；斜向擦边球的最近点不在此截面，导致16条边缘跳球被过严拒绝。独立数值复算样例最近净距−1.018mm、截面−0.838mm，证明差异不是引擎失败。改对引擎分段二次轨迹求水平距离平方的三次导数根及端点，保持1mm实质遮挡门槛不变；终点须越过障碍，空间球体保持分离。原全量审计另有4条真实首碰前吃库，单独归因、不放行。另补混合引擎返回平面后的显式handoff与解析区间，缺失证据不计失败；不从画面帧插值。最终复核以spatial-v73/feedback-r3/PLAN.md为准。已回填几何技能。

FL-293收口：连续最近点版全量1,196扎杆与8,131跳球复核完成，仅4条真实先库后碰跳球排除，16条擦边题全部恢复；最终题包53逻辑/集成方法通过。另记录测试夹具失效SwiftData容器及iOS17 XCTest AX日志回调崩溃，修正测试清理/诊断读取后分别整类与原生方法复验通过，均未以修改生产相机或同步掩盖。详情及原失败见spatial-v73/feedback-r3/RESULTS.md。


### FL-294 · 复用画线工具不等于复用轨迹语义（2026-11-27）

v73.7两答题页全部dashed:false且到滚动才画线，未沿既有自由页的首碰实/虚分段和同类提交后先显线再出杆时序。上一轮节点存在、显隐及截图验收漏掉线型，撤回其轨迹符合统一标准的结论。修复从已验证消费者提取分段/颜色入口；回归直接核实际mesh虚线端点、XYZ高度、首碰分界以及runCueStroke调度前路线，而非仅节点数量。原证据保留，当前验证见spatial-v73/feedback-r5/RESULTS.md。

已应用至：table-page-adaptation技能FL-294，统一规范TP22，UI-IMPLEMENTATION-SPEC本轮Changelog。

FL-294补充（2026-12-02）：v81固定亮度用户确认改善，但输入方向线与物理线交替仍导致抖动。回归还发现full/minimal原始值误认，撤回对应模式结论，改具名枚举并分别复验；保留失败与构建失败输出。已回填球桌技能、TP15及反馈记录。

### FL-295 · 隐藏占位仍须核查父容器无障碍语义（2026-11-27）

v75平面回归发现主动作列尺寸占位及相机列顶部空白暴露未标记Other；子视图accessibilityHidden未阻止容器独立暴露。两个共用列补accessibilityElement(children:.contain)，保留真实按钮子项。未放宽audit、不改布局/动作；初次27方法中1失败，复验2D与角度通过、3D发现第二占位，最终3D完整合同通过。证据tasks/table-line-width-v75/W2/RESULTS.md。规范回填测试角色规则：装饰占位隐藏需同时核容器树与真实按钮可达性。

FL-295验证补充（v75 W3）：两项旧空间UI方法仍假定进阶卡片全部在首屏，卡片重排后跳球入口中心在屏幕外。保留原两次失败，进场helper按真实滚动列表最多滚动4次后再核hittable；未改产品卡片布局、未放宽行为断言。回归结果见W3/RESULTS.md。


### FL-296 · 首开回填的有限行数不等于有限读取字节（2026-11-28）

v76 W8首轮原始10950会话旧库在统计页等待600秒仍未完成摘要准备，实际画面保留“正在整理训练记录”，并非App退出或AX丢失。3秒栈采样394个step路径样本中278在discover，274落在TrainingSession排序分页读取；源码只消费ID/类型/日期却未限制投影字段。先收窄发现查询，保持分批量、源记录、续跑和原600秒断言；收益须由新鲜旧库与原候选对照验证，当前尚未预记通过。原失败、进度与采样：`output/local-test-runs/75606176cbcf43deb2faa2e9c18c814a/evidence/w8-preparation01`。

- 规则改进建议：分页回填检查实际选取字段及载荷字节，不能由fetchLimit推断内存或IO有界；初始回填与热切换分别测量，失败保留后再改查询。
- 已应用至：`.cursor/rules/30-data-engineer.mdc` § FL-296；`tasks/UI-IMPLEMENTATION-SPEC.md` 本轮Changelog（无页面API变化）。


FL-296验证闭环（2026-11-28）：最终3c9212…0246同一App在iOS26.3.1与17.0各269/269通过；w8-preparation03保持原600秒断言，四档首开1/1及独立40项检查通过，最大档337.88秒到统计/月概览就绪并截图，原用户字段逐值不变、会话/答题摘要无遗漏和pending。原失败保留；初始回填修复完成，不据此关闭W8热切换/帧/真机验收。

### FL-297 · 重试按钮必须保持真实失败态（2026-11-29）

v77 W6原生UI发现布局/多球的alert点击“重试”后自动消失，而读取仍失败；另认知页失败横幅覆盖设置说明，AX通过不能证明视觉通过。读取失败改为持久动作面板，认知入口复用原生Form恢复Section；正常恢复保持静默。原ui03三失败保留，自定义球形项为同名返回选择器歧义，补稳定标识而不放宽后置断言。最终ui04五项通过，两系统各37项通过，相关原图目视通过；当前证据见`tasks/user-notices-v77/W6.md`。整体W8与真机另验。

已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-297；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。失败恢复验收必须包含“重试后仍失败”及实际可见/可操作状态，不能仅验证初次提示和点击发生。


## FL-306 · 回放维护前后不能混用原生只读基线（2026-11-30）

v78.2原生复验1过/2失败：旧D1/L3 profile尚含失效回放，首轮页面运行触发已授权R2维护，第二次打开时原始payload哈希与维护前不同，触发allRelationalDomainsReopen。独立复用R2 SQL审计核实：D1仅130条白名单载荷/同步更新、L3仅311条，11表其他字段完全一致；D1维护完成、L3只到1,947/32,850。统计错误并非此次失败原因。原失败库、xcresult与审计保留。

修订：从独立验过的完整精简库创建新隔离profile，保留最初生成器expected.json等事实预期；为该明确的维护后输入建立新的字节基线，原只读跨重启逐值断言保持。维护本身的前后差异继续由R2白名单＋严格统计双系统验证；不覆盖失败库、不删除断言、不将精简输入伪装原输入。新轮待验。

- 回写目标/已应用至：`.cursor/rules/55-test-engineer.mdc` §FL-306；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。


## FL-307 · 启动遮罩与底页外观及AX标识须隔离（2026-11-30）

- 小屏r5实际为4逻辑通过、2/4UI通过。暂停内容用例的AX树显示真实75%，但欢迎根identifier传播覆盖进度identifier；首装用例错用intro.skip，实际onboarding.skip。失败录屏另暴露隐藏首页的Light偏好污染欢迎文字/状态栏，不能凭源码preferredColorScheme或功能通过认定视觉通过。
- 修复：Root容器在欢迎/首装期间明确Dark，内容预加载期opacity0并禁触摸/AX；欢迎显式contain容器保留子标识；修正首装选择器。修复与r6验证见startup-progress-20261130/RESULTS.md。
- 回写目标/已应用至：.cursor/rules/20-swiftui-developer.mdc §FL-307、tasks/UI-IMPLEMENTATION-SPEC.md Changelog。原失败证据保留，r6未完成前不标通过。

FL-307复验（2026-11-30 15:08北京时间）：最终r6大屏/小屏各4/4通过且原图已审；欢迎深色、退出恢复浅色、startup.progress可定位及真实75%通过。系统更新Busy及补装脚本前置失败单列RESULTS，原失败保留；未代表真机验收。

## FL-308 · 提交取景迁移须保留旧流程与完整诊断参数（2026-11-30）

v79 W2 r2新鲜构建后42项26通过/16失败。七UI遗漏v67诊断启动参数，在读取而非击球行为处失败；宿主回归同时查出自由推荐重复转场/首段节奏遗漏、开球后缺袋手选未退出观察。显式选择在提交前先刷新杆向也可能跳过旧可见机位。旧target记录改view和旧侧看选球保留镜头属于R10合同迁移，不能混同实际回归。

处理：保留r2原件与所有原测试身份；选择期间仅采集预览杆姿、提交后按selection120转场；自由推荐已知同方向不二次回切；开球后的公开目标观察保留；诊断参数按producer核齐。r3固定源43项复验中，未宣称完成。参数更新用“无新view/target复位＋原手动侧看pose”验证，允许物理杆向自然跟随。

- 已应用至：`.cursor/rules/20-swiftui-developer.mdc`与`55-test-engineer.mdc`经验教训FL-308；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。证据：`tasks/shot-camera-v79/W2/r2`及RESULTS。

FL-308补充：r5已排除松手回正与同目标重选的测试前提，侧看仍在力度赋值当场偏移。原因是只保护异步结果，遗漏同步临时几何预览重算headBase；r7显式区分参数预览与主动调向，两阶段均保护观察，保留原精确pose断言并补自由连续力度。r7复验中，未关闭；已回写20/55规则及UI规范索引。

FL-307转场测试补充（2026-11-30）：DR-485 r5同包原生9项中7通过，新增Light/Dark两项在waitForExistence后立即断言isHittable失败。原失败录屏仍为100%欢迎页，说明预加载底页存在不等于转场完成。新增5秒有界hittable predicate等待，原点击/切页断言保留，不改生产逻辑。r6重新验证；证据output/startup-transition-20261130/r5-failed。已应用至55-test-engineer §FL-307及UI测试，原失败不改写。

FL-307转场复验：r6原生9/9、零跳过；Light/Dark原失败用例均保留断言后通过，最终录屏与原图已审。另发生外置录屏尾帧晚于生命周期释放，9项通过后队列收尾报错；核录屏退出0、无活动进程后受管恢复并回收本轮设备，队列interrupted/blocked=false，不改原测试结论。详MINIMUM-DURATION最终结果。

2026-11-30 · FL-308验收闭合：W2 r7 FIFO695固定源51/51原生通过、0跳过、14张最终原图逐张已审；同步预览/异步预测的原精确pose、自由连续力度及主动调向均通过。原失败保留，证据tasks/shot-camera-v79/W2/RESULTS.md。


## FL-309 · 直接宿主测试必须等待前一动作的写入准入完成（2026-11-30）

v79 W3 r4宿主27项中26通过，三球testV79PlanCommitCurrentShaftAndRealStagePlayback在选袋等待超时（同一方法含断言与CancellationError两条issue）。测试在beginTemporaryTopDown触发观察记录save后，同一MainActor回合立即selectPocket；TrainingPracticeWriteQueue只接受一个pending动作，第二次提交按现有门禁返回，故计划袋仍nil，尚未运行击球部分。

保留原方法、选袋与相机断言；在开始临时2D后按真实!vm.isBusy有界等待写入完成，再执行下一用户动作，纯查看退出路径同样处理。未修改生产写入门禁或添加固定延时。r4原失败与r5待复验分别记录，不据此宣称相机实现通过。已应用至55-test-engineer及三球宿主测试；UI规范索引仅登记验证流程。

FL-309补充（W3 r5）：三球原等待失败已复验通过；准度正式2D新增方法218条投影断言失败归同一方法。attach会通过TablePreferencesStore.beginTraining恢复项目共用视图偏好，构造器is3D:false不是最终入口状态；测试先setupScene按恢复的3D建立P01，再将VM模式改2D，而scene原先已标2D的同模式短路没有重置投影。修正测试走switchTrainingView的持久化动作、等待写入后再setupScene，并在击球前同时断言VM/scene模式与正交投影；保留播放中每帧断言，r6待验。未修改生产相机或偏好合同。

2026-11-30 · FL-309闭合：W3 r9同源38/38通过，三球临时观察写入后选袋、准度正式2D入口及逐帧正交断言均通过；20原图逐张已审。未放宽后置断言，未改生产保存/偏好合同；原r4/r5失败保留，见tasks/shot-camera-v79/W3/RESULTS.md。

## FL-310 · 回放恢复测试必须记录最新用户决定后的机位（2026-11-30）

- 状态：已修正并实证，v79 W4 r3 FIFO717回放回归通过，见`tasks/shot-camera-v79/W4/RESULTS.md`。
- 原断言：SharedShotReplayCameraTests helper `XCTAssertEqual(rig.overviewControlSelected, returnOverview, stage)`，BankSolveReplayLifecycle在立即停止等5阶段期望true、实际false。
- 原因：测试先保存全桌观察，随后在prepareStoppedReplay执行selectCushions(99)。v79有效筛选决定即使无解也回默认第三人称，测试仍拿选择前机位作恢复基准。前两轮没有新筛选的自然回放已通过。
- 修正：筛选决定转场完成后重新记录当前姿态和overview状态；补Bank/Diamond筛选后第三人称断言；保留回放结束、立即停、2D、离页及下一帧的完整球形/姿态/模式断言，不改生产恢复语义、不放宽误差、不跳过失败。
- 复验：r3六种回放生命周期方法全部通过；r2原件保留，不把重印失败日志算作二次执行。

## FL-311 · 真实UI定位不能把布局ID当成AX标识（2026-11-30）

- 状态：已修正并实证，r3五种普通击球UI、r6 Silu UI均实际点击通过；分别保留固定源与原件。
- 新toolShot把BTTablePlanningControls.primaryControlID的`shot.strike`当作按钮AX。真实BTTeachingTablePage使用`identifier + ".strike"`，前者只是freeControlItem布局编辑元数据。首项BankFreeFormalShot等待90秒未找到按钮；未点击不能视作产品击球失败或通过。
- 修正：读取实际控件构造后使用page + .strike，保留正式首页导航、原生真实按钮点击和切镜/结果断言。不得用调试命令代替点击，不缩减失败测试。r2原件保留，r3全量复验后回填。

## FL-312 · 多库相机测试须先建立真实可击打的工具解（2026-11-30）

- 状态：已修正并实证；r8 FIFO721真实工具双库1/1通过。典型布局/袋4/力度4.8可达右库→顶库进袋，完整事件断言和实际时钟通过；r3/r4/r7失败保留。
- r3新增testBankTwoCushionSolveWaitsUntilPocket在canStrike及currentSolution前提失败，未进入实际播放；默认翻袋盘面筛双库后无可用解，不能把题型名称当成物理可达性证据。
- r4以W0/W3已实证的BankQuestionPreparer双库seed31球形准备工具，走真实拖球、选袋、筛选和求解；断言摆位未被钳制改变、已求解、可击打、目标进袋前至少两库，再以真实SceneKit时钟验证起身。保留原失败与全部事件断言；生产代码不变。
- 已应用至：.cursor/rules/55-test-engineer.mdc FL-312；UI规范Changelog仅记录验证纪律，无产品API变更。

- FL-312补充：r4 seed31确为有效练习题，但其相对平行库路线被工具推荐质量规则排除；r4仍未进入播放。r7使用既有BankPocketQualityTests典型盘面（cue -0.5/-0.2，object 0.1/0.1，袋1，杆速3.6），历史r12实际catalog含右库→顶库，重新以当前工具VM验证，不放松工具质量规则。

## FL-313 · 临时2D约束绘制须从真实台呢范围起拖（2026-11-30）

- 状态：已修正并实证，W4 r6 FIFO719 UI 1/1、0跳过；5张原图逐张审查。
- 原因：r2/r3测试按含木边的displayedTable外框8%起拖，clothPoint拒绝台呢外起点；失败隔离存档没有draft，截图没有完整矩形。不是已证实的产品绘制缺陷。
- 修正：DEBUG探针按clothPoint同一球心平面返回真实displayedCloth，测试从台呢内起拖，并检查constraint=true/drawing=false；仍走真实触摸、关闭临时2D、第一人称按钮与击球。
- 证据：tasks/shot-camera-v79/W4/r6原件、selector-audit.json及visual-review.md；旧失败原件保留。不把纯镜头mode断言当作业务操作成功。


## FL-314 · 测试选择器须核实际声明类（2026-11-30）

- 状态：已闭合。v79 W5 r2三项类名错配保留原记录；r3三个正确Archive方法全部实际通过，xcresult精确身份无缺项/重复，回传哈希已核。
- 原因：SpatialPracticeRecoveryTests.swift包含多个XCTestCase类；按文件名给testSettled…拼类名，Xcode不会运行错配方法。须按源码声明作用域与xcresult精确身份比对；0退出码不抵销缺项。
- 修正：保留r2原请求清单和实际结果，r3显式提交SpatialPracticeArchiveTests的三个真实方法。不把未执行算通过、不减少所需回归。
- 已应用至：.cursor/rules/55-test-engineer.mdc FL-314与UI规范Changelog；对应W5 RESULTS。

## FL-315 · 入场取景须跨写入等待，断言当前视角（2026-11-30）

- 状态：W5 r7同源34/34通过，原三页侧看、两种写入/投影次序、正式2D与显式2D取消全部通过；本次缺陷闭合。r2/r4/r6失败保留。
- 定位：SpatialQuiz.installQuestion排队saveDraft后，相机因busy被冻结，入场请求可能拒绝。旧宿主在投影后再显式选第三人称，绕过真实入场；UI的twoViewMode读lastAimView，不能区分overview。r4连续调向宿主通过，UI仍失败，不能改方向条/overview合同求绿。
- 修正候选：按当前题目ID保留入场请求，解锁后刷新实际杆姿并兑现一次，离页取消；新增真实page setup顺序和P01 state.view断言。
- 已应用至：.cursor/rules/55-test-engineer.mdc FL-315、UI规范Changelog；实证与未验项见W5 RESULTS。
- W6推广复验：r1真实Local repository复现六平面页遗漏；共享当前题入场门禁接入七页，r2八类入口通过，最终r8全部通过。空间答题先前通过未替代这次各页验证。

## FL-316 · 远端失败设备占用须在后续构建前核容量（2026-11-30）

- 状态：已处理资源阻塞；r5测试未执行，产品复验由r6承担。
- 事实：r2/r4两台失败临时iPhone16Pro占满相同Runtime型号容量，r5花费新鲜构建后才由生命周期拒绝创建。不能增加容量或改型号掩盖。
- 修正：实时inventory核归属、Shutdown、无租约/其他保护；原日志/xcresult/录像回传哈希、完整源码归档均确认后，精确退役两台旧任务设备。其证据原件继续保留；未知/评审设备未操作。
- 已应用至：.cursor/rules/60-devops-release.mdc FL-316、UI规范Changelog；命令与回执见W5/failed-devices-*。

## FL-317 · 物理球心轨迹不能直接作为贴台显示线（2026-11-30）

- 现象：用户原图指出自由击球白/黄线悬空，W6 r1新网格断言实测约0.0295m偏离台呢线层。
- 根因：preservesXYZ=true绕过贴台/离台分段，把球心基线当成画线基线；旧断言也锁定错误显示高度。保留物理XYZ与采用显示高度不是同一合同。
- 修复候选：首碰虚实边界改独立参数usesFirstCollision，滚动段复用tableRouteHeight，空中段保留球心相对静止基线的离台幅度；物理样本不变。旧断言原文与修改机理存W6/CLOTH-LINES，未删断言求绿。
- 状态：r2贴台/腾空网格及同球形原图已通过，r3旧网格夹具同源修正通过；最终同源r8标准手机243/243、r9小屏9/9及原生侧看已通过（2026-12-01），修复验证闭合；真机体验另列W6待验。六页入场重现是FL-315范围推广，不能沿用空间答题通过替代各页验证。

## FL-318 · 来源跳转必须解除原详情遮挡（2026-11-30）

- 现象：W6 r2真实历史列表→训练详情→动作库来源，目标播放按钮存在但不可点击；原生失败录像末帧仍为训练详情sheet。
- 根因：navigateToSource只设置底层Tab/NavigationPath，没有dismiss当前详情；独立fixture只检查router字段无法证明用户到达目标。
- 修复候选：确认来源存在后关闭详情，再切来源Tab/路径；真实MainTab测试要求sheet消失、目标按钮可点击并实际播放结束。历史成绩及写入保持。
- 状态：r2原失败保留，r3真实目标播放通过，最终同源r8再次通过；测试规则新增真实承载层检查，范围见W6 RESULTS。

## FL-319 · 内嵌演示的显式换维不能被被动偏好保护吞掉（2026-12-01）

- W6 r3原生详情两项先暴露旧测试假定初始/重进必为2D，与TP27已持久view3D不符；原失败保留于W6/r3。当前真实3D控制面为drillScene.renderViewport，旧overview按钮已移除。
- 源码复核：卡片按钮写偏好后调用applyPagePreferences，而此函数在controller.isPlaying时直接return，显式用户操作也被吞掉。控制器setCameraMode本身支持播放期换维且不改播放状态。
- 最小修正：按钮持久明确next后直接setCameraMode(next)；被动偏好刷新继续等待。测试首轮通过真实按钮建立2D→3D，重进断言记忆3D/旧播放已取消，播放及暂停时分别断言实际维度值和杆边界状态。r5 iPad三项详情原生复验通过，最终标准手机r8三项同源再次通过。
- 规则补充：显式操作与被动同步不能共用无差别busy退出；页面状态迁移后测试应先建立已知前提，持久重进按现行规范断言，不靠测试执行顺序。


## FL-320 · 原生视觉诊断夹具先校验项目坐标域（2026-12-02）

- 现象：3D假想球提亮补充诊断的多球规划无法获得完整预测；native-r5至r8保留失败原件，不计作球体可见态通过。生产材质未变。
- 根因：新建CanvasPoint夹具时将短边归一化坐标误当0～1，两个球的y为0.7/0.8，超过项目0～0.5域；未先加载几何技能并验证球心边界，导致反复在求解参数上排查。
- 修正：按正式坐标转换核验长短边、安全半径及两球间距，再验证实际求解、首碰与控制器显示资格。夹具数值证明存output/ghost-visibility-20261202/fixture-geometry.json；诊断类型转换错误r9也保留，最终r10有效首碰及可见态1/1通过，见GHOST-VISIBILITY-RESULTS-20261202.md。
- 已应用至：geometry-spatial-reasoning技能的FL-320条款及本次诊断前置断言。不得以无解图、球名或菜单勾选代替合法可见态证据。

## FL-321 · 连续展示推广须同步核对旧断言和冻结测试输入（2026-12-02）

- v81.4扩展验证发现四类测试前提：旧迁移key已按现行归档规则退役；恢复字段使迁移后Shot不等同迁移前编码；async测试中的同步wait阻塞主actor交付；冻结副本漏带编排素材及原生定位仍引用已移除的silu.status。原失败保留，不计为应用通过。
- 处理：先用改前Spatial VM/测试复现旧key失败，对照既有migrateRecoveredBoard并独立保留原input/paths/after；等待改为异步；按源码路径补原素材并哈希；原生只在旧信息区确实存在时避开其frame。
- 显示合同时序改变后，旧“pending即隐藏”断言改为同物理快照可展示、当前出杆仍禁用，保留物理位置、最新输入及考核答案门槛；不能只删失败断言。范围与逐轮结果见[跨场景记录](trajectory-continuity-v81/EXPANSION-RESULTS.md)。

FL-321 / v82补充（2026-12-02）：相机回归的旧用例仍要求全部轨迹叠加freeAimPreview，54/55中的唯一失败。改前生产代码复现同一12处断言；按v81单一方向线合同改为minimal/full×辅助显示/隐藏四态，保留相机/杆姿/末班车检查并比较四态机位一致。原失败和复验分别留于camera-aim-continuity-v82。


## FL-322 · 可取消纹理预加载不能把后台 GPU 拒绝变成致命崩溃（2026-12-03）

- 现场：iPhone / Xcode Thread 8 `com.qiuji.table-assets`，WoodCoat_Wood 在纹理 load catch 的 preconditionFailure 截停；控制台明确 `BackgroundExecutionNotPermitted`。
- 根因：缓存初始硬编码前台，且只在 didEnterBackground 后取消；预加载通过正式必需资源的致命访问器处理可恢复 GPU 错误。
- 修复：按实际活跃状态初始化，willResignActive 提前取消并排空当前阶段，预加载走可抛错缓存入口，失败不缓存、不标已热、下次活跃可重试。
- 状态：r2完整构建及7/7定向测试通过、0失败/跳过；r1新增测试UInt→Int编译失败保留，0项执行。三个恢复首页原图已核，真机修复版未安装。完整证据见 [记录](startup-gpu-20261203/RESULTS.md)。
- 已应用至：.cursor/rules/55-test-engineer.mdc FL-322、UI-IMPLEMENTATION-SPEC Changelog。


## FL-323 · DEBUG 预览夹具与调用方编译条件必须一致（2026-12-03）

- **场景**：微信正式配置接通后的签名 Release 构建，AngleHistorySection、ProfileView、StatisticsView 的预览调用 `trainingReadPreview`。
- **根因**：TrainingReadPreview.swift 整体受 `#if DEBUG` 保护，而三个消费文件的 `#Preview` 未加相同条件；Release 编译宏展开时找不到该扩展。不是微信 SDK 或签名错误。
- **修复**：只为三个文件的预览区加 `#if DEBUG`，保持正常页面逻辑与 Debug 预览内容。
- **证据**：`output/local-test-runs/9466daba36474476840a0d311150af09/evidence/release-build.log`，首次退出 65，原 release.xcresult 保留；复验 release-r2 签名构建及身份验证通过；后续同步修复另用 release-r3 验证。
- **规则改进**：使用仅 Debug 存在的预览夹具时，消费者也须同条件编译；Debug 通过不能替代 Release 构建。
- **已应用至**：`.cursor/rules/60-devops-release.mdc` § FL-323（2026-12-03）。


## FL-324 · 过期身份通知须在取消同步前拒绝（2026-12-03）

- **场景**：微信配置回归中的 `test_declineMigration_onlyPullsAccount_andLeavesGuestData`，首轮只恢复训练请求，成绩请求未继续（期望 2，实测 1）。
- **原因路径**：全局登录/迁移通知被宿主协调器同时收到，三个入口在身份/待迁移状态判断前执行 `beginOperation()`，其共享恢复取消会打断其他有效操作；旧账号通知也有同类风险。
- **修复**：先验证当前账号及待迁移状态，再开始新操作；原拒绝合并断言保留，新增延迟恢复期间注入旧身份和无待办迁移通知的回归。
- **验证**：原始失败 xcresult/日志完整保留于 `output/wechat-login-20261203/phone-r1-final`；手机 r3 68/68 通过（0 失败/跳过），原失败及新回归均通过；iPad r3 16/16 通过（0 失败/跳过）。
- **已应用至**：`.cursor/rules/30-data-engineer.mdc` FL-324。


## FL-325 · SwiftUI Universal Link 必须由 onOpenURL 交给 SDK（2026-12-03）

- **用户失败证据**：17:22 截图微信授权超时；本人确认绑定和独立登录均能打开微信、授权并回到 CuePhys 后超时。没有把前轮模拟器通过记为真实 OAuth 成功。
- **根因**：`onOpenURL` 只接收获批 `wx…` scheme，丢弃 HTTPS；把 Universal Link 接在 `onContinueUserActivity` 是 UIKit 约定误用。Apple 的 onOpenURL 文档明确 SwiftUI 将 Universal Link 直接作为 URL 交给该入口。
- **修复**：共用严格回调路由，HTTPS 经域名/端口/路径校验后封装 NSUserActivity 送入 `WXApi.handleOpenUniversalLink`；保留自定义 scheme 与原 activity 路径、pending/state 校验和原超时。增加四项 SDK 入口路由测试，日志只记处理成功布尔值，不记 URL/code/state/身份。
- **验证**：候选 r4 `098f497dd8e2c303b0675d27a4e5778807e835f0`，原生测试/签名 Release 进行中；真实微信仍待修复包复验。只读查服务器原 Apple 账号仍未绑定微信，资料/训练指纹保持。
- **已应用至**：`.cursor/rules/30-data-engineer.mdc` FL-325；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。
- **依据**：https://developer.apple.com/documentation/swiftui/view/onopenurl(perform:)；仓库已固定 SDK 的 WXApi.h 对 Universal Link 的 NSUserActivity 入口约定。

FL-325 r4 补充：新增负面用例捕获 `NSUserActivity.webpageURL` 对未知 scheme 抛 NSInvalidArgumentException；57 项中 56 通过、1 失败。HTTPS 守卫前移到系统对象构造前，原测试不变，r5 独立复验。r4 未安装真机，原始失败证据保留。

FL-325 r5：同范围 57/57 通过，0 失败/跳过，含全部四条回调路由和原失败负面用例；签名 Release/身份检查通过并覆盖安装当前 iPhone。18 表、偏好、球形与头像指纹保持。远程启动遇手机锁屏，已交本人解锁打开并复验，真实 OAuth 尚不记通过。


## FL-326 · 离线账号缺少自动恢复触发（2026-12-04）

- **现象**：用户每次进入 App 都看到“重新连接账号”。
- **根因**：启动失败同样标记 bootstrap 完成，重试仅接手动按钮；网络恢复仅触发要求已登录的云同步，无法恢复离线账号。
- **修复**：账号恢复独立监听网络/前后台，前台限频退避；可信身份保持；退出先撤销代次，凭证明确失效停止。
- **验证**：80/80 原生回归通过，签名 Release 及身份门禁通过；安装后 18 表/76 条训练/偏好保持，用户确认“已经自动连接”。详见 `tasks/auto-login-20261204/RESULTS.md`。首个请求失败的真实原因仍需真机日志，不把“离线”文案当成网络诊断。
- **已应用至**：`.cursor/rules/30-data-engineer.mdc` § FL-326；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog（2026-12-04）。

## FL-327 · 增量构建成功仍可能复用损坏的资源目录（2026-12-04）

- **现象**：真机首页颜色、文字及封面缺失，Xcode构建成功。Assets.car与中间目录哈希相同，99.908%内容为零，assetutil无法解析；原构建没有重新编译资产目录。最初损坏原因未证实。
- **修复**：保留坏包与构建证据，触发资产目录重新编译；打包脚本解析最终Assets.car并核对关键主题颜色、Logo和课程封面，失败即中止构建。禁止仅凭文件存在/大小/头部或Build Succeeded判定资源可用。
- **验证**：坏包拒绝、13项脚本测试通过；原生资源解码与音频/计划定向57项通过。最终安装、图像和范围以`tasks/build-repair-20261204/RESULTS.md`为准。
- **已应用至**：`scripts/verify_model_packaging.py`、其回归测试、`.cursor/rules/60-devops-release.mdc` FL-327。

## FL-328 · 元数据更新时间不能充当有效练习时长（2026-12-04）

- **现象**：准度旧轮隔夜继续后记录2085分钟，月概览达2174分钟；诊断时手机和云端值一致，未证实传输丢失。
- **根因**：仓储用updatedAt减startedAt计时；恢复/再次保存会推进updatedAt，把离页间隔算进练习。
- **修复**：记录持久累计activeSeconds，单调时钟按前台有效状态结算；旧已保存分钟只冻结为兼容基线，不继续按时间戳重算，不清洗旧值。
- **验证**：B1有效时钟/隔夜/生命周期/失败重试19项通过；后续真实HTTP字段、新SQLite及统一候选证据见`tasks/account-data-reliability-20261204/B5.md`，真机见B6。
- **已应用至**：`.cursor/rules/30-data-engineer.mdc` FL-328，数据合同§5.3。

## FL-329 · 日历导航与统计分桶必须共享各自的日期真源（2026-12-04）

- **现象**：日历2025年12月而列表实际2026年12月4日；年度均值显示0.0小时/年，首尾桶可能漏计。
- **根因**：月份和选中日分别保存；分桶固定4/12个且均值除数、展示单位与查询范围不一致。
- **修复**：月份从选中日推导，切月夹紧日号，标题含年份；查询和图表共用半开范围，保留首尾部分桶并排除未来日期，均值按实际桶数和分钟/日、周、月展示。概览与训练统计明确各自种类范围。
- **验证**：固定跨年/闰年/夏令时/边界样本与原生图见`tasks/account-data-reliability-20261204/B4.md`；最终多尺寸证据在同工作包回填，未用截图数量代替数值对账。
- **已应用至**：`.cursor/rules/30-data-engineer.mdc` FL-329，数据合同§5.3、信息架构Tab4。


## FL-330 · 确认框取消须匹配实际原生呈现（2026-12-05）
- 任务：设置入口重组 UI 回归。
- 现象：iPhone SE/iOS26.3.1 清缓存确认以可点外部关闭的浮层呈现，测试强找“取消”失败；生产确认按钮正常，未执行清除。
- 修复：先检查可见取消动作；无取消时按实际AX浮层边界点页面右侧底部空白关闭，断言确认清除/注销均消失。未跳过操作或放宽后置状态。
- 状态：r2滚动命中滑杆、r3取消点仍位于浮层内；保留原失败，按实际AX外边界修正为页面右侧底部空白取消，r4手机1/1、iPad同包1/1通过，已闭合。原始失败与复验见 `settings-reorganization-20261205/RESULTS.md`。
- 已应用至：`.cursor/rules/55-test-engineer.mdc` § FL-330。

FL-330同类补充（登录页，2026-12-05）：iPhone17Pro/iOS26.2年龄确认也省略cancel行；根据真实AX的PopoverDismissRegion点击弹层外，断言年龄选项关闭，再验证匿名返回。未更改生产年龄逻辑。再去除取消后重复点匿名按钮的转场竞态，r5完整交互1/1通过，已闭合。结果见 `login-appearance-20261205/RESULTS.md`。


### FL-332 r2 — 用户要求恢复原皮头（2026-12-06）

12-05补连续侧面虽然消除了悬空片，但扩大／改变了原皮头轮廓，用户未认可，现明确原始样式正确、只拿掉附加圈。删除模型球杆的附加球冠／侧面与缓存，原极点直接对位；不继续“优化”原皮头。新增原始PiTou网格保真验证，替代上一轮“必须有新球冠”的合同；接触／避让断言保持。验证见 `tasks/cue-tip-original-20261206/RESULTS.md`。

已应用至：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` FL-332 r2；`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。


### FL-332 r3 — 原杆升级后换肤网格仍基于旧资产（2026-12-06）

独立SceneKit实际引用索引确认正式原杆与旧UV副本顶点数、轮廓不同，非unused顶点误报；完整生成脚本仍读取已退休TaiQiuZhuo。改为从当前正式桌资产只重建UV／既有先角分区，原网格位置／拓扑严格保持，更新CueUV内容SHA，保留原11款尺寸／位姿／还原断言。r4手机59项几何与相机测试通过（含原全杆严格测试及6240组接触）；UI与iPad最终状态见任务卡。

强制检查点：正式模型改变时，UV副本须记录同一源SHA；通过独立索引读取验证实际位置、尺寸和拓扑，再跑消费者11款还原测试，不能因失败早已存在而跳过或放宽。已应用至：`.cursor/skills/geometry-spatial-reasoning/SKILL.md` FL-332 r3、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。证据：`tasks/cue-tip-original-20261206/REMAINING-ISSUES.md`。


### FL-333 — 首次SceneKit布局在SwiftUI更新期间发布相机状态（2026-12-06）

实际App栈定位`updateUIView → updateViewport → viewport.didSet → pending P01 selection`：四项相机Published与宿主busy回调在视图更新内发布。修复限定UIView桥入口，实际viewport／pose当场落地，选择状态通知在更新结束后合并交付；以当前模型和选择版本拒绝旧事件，新动画未完成不得被旧完成通知解锁；直接模型调用继续同步。busy未变化不重复发布。

r2保留5次发布警告与调用栈；r3真实后方贴球UI通过、对应警告0。新增测试首轮夹具未启用生产anchored模式导致事件断言失败，已按实际配置修正，未弱化断言；r4新3项与原有延迟布局／真实宿主3项通过。设备最终结果见任务卡，不能将局部0警告称作全App无警告。

强制检查点：UIViewRepresentable更新链不得同步改变Observable UI状态；先取真实栈，区分渲染必须即时的变更与界面通知，再验证首帧、旧事件丢弃、新动画busy和实际UI日志。已应用至：`.cursor/rules/20-swiftui-developer.mdc` §FL-333（v3.4）、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。证据：`tasks/cue-tip-original-20261206/REMAINING-ISSUES.md`。


### FL-334 — 收藏色仅声明Color入口导致ShapeStyle编译失败（2026-12-06）

- 原因：BTDrillCard的foregroundStyle三元表达式需要ShapeStyle where Self == Color静态入口，仅Color.btFavorite无法完成该上下文推断。Swift语法解析不检查此类型约束。
- 修订：按现有Colors.swift约定追加ShapeStyle.btFavorite转发，实际重新构建与原生证据见tasks/gender-colors-20261206/RESULTS.md；r2失败日志保留，不记为通过。
- 强制检查点：新增用于foregroundStyle简写的色彩token须同时核现有Color与ShapeStyle入口；parse只证明语法，不能替代编译。
- 已应用至：.cursor/rules/20-swiftui-developer.mdc §FL-334，UI-IMPLEMENTATION-SPEC Changelog。


### FL-335 — 旧资料UI检查的取证与状态失败（2026-12-06）

头像配色r3完整构建通过，既有两条UI失败分别为：截图附加后向只读快照源码写PNG（Code513）；游客点选男后第247行仍未见男性状态。后者录屏末帧仍未设置，根因未定位，不能把两项统称文件权限问题或将男性视觉记通过。未改产品资料逻辑，也未修改旧断言；同产物另两条浅深资料检查2/2通过，仅支持女性及对应页面。

强制检查点：逐项读取xcresult failureText与原日志，取证优先XCTAttachment/明确外部可写目录；状态断言失败须核实际画面，不能用其他成功用例覆盖。已应用至：.cursor/rules/55-test-engineer.mdc §FL-335，UI-IMPLEMENTATION-SPEC Changelog。原始证据、边界与下一步见tasks/gender-colors-20261206/RESULTS.md。


## FL-336 — 封面风格验收遗漏逐球轮廓与号码细节（2026-12-07）

用户指出蛇彩横图球不圆、球号文字有问题。此前检查重心是球数、空间关系和UI遮挡，未把原生广角投影拉伸与AI轮廓/文字漂移分别逐球验清。组件导出测试通过不能证明美术细节合格。

强制检查点：先审原生完整球缘及镜头畸变，再逐球对照候选的轮廓、号码笔画、贴片与器材小件；原生取景不合格先重拍。必要时原生调整号码朝向并保存姿态、断言球心不变；不能交给AI重造号码。完整图、逐球放大和实际组件三层证据分别保留。已应用至tasks/cover-redesign-20261207/PLAN-v7.md、B02-QUALITY.md及几何技能。状态：返工中。

FL-336用户纠正（2026-12-07）：把字形/贴片变形误解为需要调整号码朝向，用户明确要求“数字你不要转”“这种变形”。撤销统一号码朝向试验，不采用其生成图；当前按PLAN-v8保留正常朝向，局部修球缘和笔画。全图两轮局部试修及一轮特写尚未通过，不标完成、不替换正式图。


### FL-337 — 多目标辅助图生命周期与真机拖动遗漏（2026-12-08）

用户真机拖动触发EXC_BAD_ACCESS，SceneKit渲染队列在冻结数组析构时释放非法对象，主线程等待事务提交。旧模拟器短流程通过不代表真机连续输入稳定。代码确认额外辅助图跨场景转移节点、未接入真实台呢裁剪，拖动反复重建角弧/切线及隐藏SCNText，切目标重建辅助场景；具体最早破坏内存的位置尚不能仅由此堆栈确定。

候选修复保持主场景节点归属、委托主台呢裁剪、复用角弧/切线/管道节点与逐球缓存，取消隐藏立体文字构建；追加180采样不变量与三目标连续原生拖动。用户同时要求角度去球号、模式是/否切换。验证进度与原始失败栈见`tasks/table-page-adaptation/ANGLE-MULTI-CRASH-20261208.md`，未完成的真机复验不得记通过。

强制检查点：先保留完整线程栈与渲染归属，再定位辅助节点/材质的创建释放路径；同桌辅助层使用稳定的主场景容器和真实台呢；普通短流程与持续输入、选中切换、辅助开关分别检查，不以加锁/延时或模拟器通过断言真机崩溃已解决。已应用至`.cursor/rules/20-swiftui-developer.mdc` §FL-337（v3.6）、`tasks/UI-IMPLEMENTATION-SPEC.md` Changelog。

FL-337压力夹具补充：r1虽然54项全过，审原图发现三目标压力用例袋口索引错误导致辅助全部隐藏，该1项压力覆盖结论撤销。r2仅修正摆球/袋口及显式开关，并逐次断言各球辅助实际可见；旧记录保留。已应用至55-test-engineer FL-337，实际补跑结果见当前返工报告。用户已在修复包真机复验并明确回复“拖动正常了”，与自动测试分别记账。

FL-337闭环（2026-12-08）：同生产候选的50逻辑＋4有效UI通过，SE3正确三目标夹具48次拖动逐次可见性通过，grid/pipes/menu原图已审；用户真机确认拖动正常。原错误夹具、两次真机XCTest连接失败及最早内存破坏行未知的边界保留，不宣称已证明全部潜在根因。

### FL-338 — 多选择器误传导致测试空跑（2026-12-08）

多球线名修订r1构建成功，但将两个selector用空格放进只接受单项的ONLY_TESTING，Makefile将其引用为一个参数，Xcode退出0却实际执行0项。验收时发现并明确拒绝通过；原始结果保留。r2改用队列同款TEST_SELECTOR生成独立-only-testing参数，并用make -n与shlex预验两个真实argv；测试结果要求所选用例全部通过且0跳过，空跑触发非零返回并保留work。App源码不因该问题变化。

已应用至55-test-engineer FL-338、当前受管执行脚本。结果见ANGLE-SELECTED-LINE-LABELS-20261208.md。

FL-338闭环：r2实际6逻辑＋1UI全部通过，收尾脚本旧8项预期导致collector退出1已独立诊断；以源码方法清单逐项对照xcresult验证7项Passed，保留原始失败和启动脚本，不改App断言。改动后5态原图通过，工作目录经complete回收。


### FL-339 — 性能观察器沿用旧 Bundle ID 与启动期查询超时（2026-12-12）

- **现象/影响**：W22 seq962编译成功，外部时间轴观察器调用get_app_container超时，提前停止trace；测试在采集结束后才开始，随后资源握手超时，不能归因主线程等待。
- **原因**：主控脚本未读取本次构建Info.plist，错误硬编码旧com.xinkuan.qiuji；实际为com.youbilliards.cuephys。启动阶段额外simctl查询还引入5秒超时失败点。
- **修正范围**：原失败与原件保留；修订观察器从本次包读身份，通过本任务模拟器容器元数据找Documents，限定一次复用已编译产物的时间轴补采。未改生产代码、不重放旧验收、不放宽断言。新采集结果待独立记录。
- **证据/状态**：[W22报告](performance-audit-20261209/implementation/DAILY-3D-WAVE22-20261212.md)，output/performance-daily-wave22-20261212；本轮收口。一次补采仍有资源握手超时，保持原失败；trace已保存并完成窗口归因，无第三次采集，设备及构建已回收。
