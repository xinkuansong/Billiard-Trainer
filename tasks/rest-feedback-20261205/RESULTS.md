# 组间休息音效与震动（2026-12-05，北京时间）

状态：⚠️ 真机验收失败，FL-331返工中。用户最终确定：前台10秒起逐秒配对反馈；后台／锁屏只在结束时提醒一次。旧包已被拒收；r4独立调度回归与签名Release通过，已覆盖安装并启动本人iPhone，待本人重新验收。

## 原r1–r3合同（已被下方FL-331最终决定修订）

- 休息剩余 10、9、…、1 秒各一次提示，0 秒一次结束提示。非静音：每次一个音效＋一个同步触感；系统静音：抑制音效，保留触感请求。结束使用单次较重触感，不再使用 success 多段反馈。
- App 内休息卡、收起休息卡、最小化整场训练、其他 Tab 共用同一个 ViewModel 和截止时间。
- 加时替换整个提醒序列；跳过／结束训练取消全部剩余通知。回前台校准时消耗当前秒，不补播后台旧秒；延迟回调不突发补播。
- 自动完成一组启动休息也可申请通知权限；拒绝不影响前台提醒与倒计时。
- 后台、其他 App、锁屏由 iOS 预排 10…0 的独立一次性通知，归入同一个通知组。灵动岛／锁屏 Live Activity 只显示截止时间，不承担执行每秒代码。
- 后台触感由系统通知设置决定，无法编程指定一次振动波形；逐秒请求不保证逐秒声震交付。授权、静音、触感设置、专注模式、通知摘要、耳机／Apple Watch 转送均可能影响实际结果。不能把请求数或屏幕倒计时当作真实震动证据。

## 根因与修复

原前台阈值为 3 秒，倒计时只调用系统音效；只在 0 秒调用 success 触感。后台只注册 0 秒通知；自动组间休息默认不申请通知权限。

候选把前台更新统一到同一秒级反馈入口；音效与单次触感独立调用，缺音频也不跳过触感。通知按修订隔离 ID，逐个检查取消和实际截止时间，授权延迟跳过已过期提示；迟到的旧 add 只删除自己。countdown.wav 同步加入包根目录供系统通知查找。

## 覆盖矩阵

| 场景 | 自动化范围 | 真机验收 |
|---|---|---|
| 训练页休息卡 | 10秒边界／10至1／0秒一次／重复刷新 | 待验静音与非静音声震 |
| 休息卡最小化 | VM与UI收起／展开 | 待验声震 |
| 整场训练最小化、其他Tab | 相同VM保持计时／五Tab交互 | 待验声震 |
| 其他App／桌面 | 系统10秒通知及结束通知 | 待验逐秒实际声震 |
| 灵动岛、锁屏活动 | 沿用截止时间／结束移除的UI验证 | 待验紧凑、展开、锁屏声震 |
| 前后台往返 | 不补播、不重复结束反馈 | 待验10秒／1秒边界往返 |
| 加时、跳过、结束、重开 | 旧通知撤销／新时限／迟到add | 待验无残留提示 |
| 通知未授权／拒绝／授权耗时 | 拒绝、迟到授权时限逻辑 | 待验真实设置与首次授权 |
| 过程中切静音、音量零、通知声音关闭 | 不用推测的静音状态缓存 | 待验 |
| 专注模式／摘要／触感关闭 | 系统边界，不强行绕过 | 待验 |
| 耳机、蓝牙、Apple Watch、来电中断 | 系统路由边界 | 待验 |
| 强制退出／进程被回收后 | 已注册通知由系统管理；未实现休息会话跨进程恢复 | 待验，不能冒称完整恢复 |

## 验证与证据

- Swift syntax parse：通过（不等于类型检查）。
- XcodeGen与Debug构建：通过；资源测试已验证包根目录与Audio/RestTimer两份声音资源字节一致。
- r1固定快照：`d1b4d7096cbad01a5f7a045939843077b4b46acd0f380d2d82d3a530cd5939e9`，工作区复制前后全清单一致，再在私有副本封存。清单见 `source-r1.json`。
- Mac mini队列：`rest-feedback-phone-r1`；iPhone 17 Pro / iOS 26.2，ActiveTrainingViewModelTests及4条原生UI测试。原失败已回传，后继修订与最终结果见下。

## 后续真机步骤

先完成模拟器回归，再在同一候选包核对系统触感“始终播放”、通知允许／声音及专注模式状态。静音和非静音分别在上表六类展示状态各跑一轮，记录10→0每次声音／震动与真实时间；不能只问“有无震动”。随后在最后10秒加30秒、跳过、切换静音和前后台，检查无旧提醒、无同秒双响。安装、数据保持与用户感受需单独记录。

## 平台依据

- [Apple Notifications HIG](https://developer.apple.com/design/human-interface-guidelines/notifications)：通知震动由用户控制，App不能提供自定义通知震动。
- [UNTimeIntervalNotificationTrigger](https://developer.apple.com/documentation/usernotifications/untimeintervalnotificationtrigger)：系统按触发条件交付通知；本轮采用非重复通知。

## r1失败与r3修订

- r1：90项实际执行，87通过／3失败／0跳过。86项模型全部通过，休息卡收起展开通过。原件：`output/rest-feedback-20261205/r1/evidence/tests.xcresult`。
- 结束训练UI在进入计时前失败：旧今日安排夹具未产生开始按钮，AX显示“今日训练待安排”。r3改用已存在的真实训练页面直达宿主，仍检查系统Live Activity出现、真实结束动作与消失，不放宽结束断言。
- 最小化回到训练失败：AX显示“训练内容暂不可用，请重新选择”；夹具给了不存在的官方计划ID `v51_minimized_fixture`。只修改DEBUG夹具为直接使用已给出的真实drills（planId=nil），保留生产内容准入。
- 后台测试失败于结束通知，过程中确曾看到10秒通知，但前一用例退出后仍有旧休息通知，不能认定该10秒属于当前休息。此外新增测试误用30秒启动参数，该诊断入口只支持59/60/61/90/120/180，实际仍为默认60秒。r3用允许的59秒并断言实际起始值；补新会话清理旧组间休息通知，保留每日训练通知，后台场景使用真实Safari。
- r2：快照准备后排队，r1失败时主动取消，未构建／未执行，不计验收。
- r3：固定快照 `40b64ea845d7cf40088a31cef46219be8ffea29ba17d2236715f50ed0aa5fd89`；后继在r2基础上只替换两份测试宿主／测试文件。
- r1失败临时模拟器已确认关机、证据回传并通过生命周期精确退役；远端临时构建已按证据收条完成清理。

原图补证：r1 `all-attachments/D2F511A8-C19D-4306-BCE4-6D1BB280924A.png` 中通知为“还剩10秒”，同帧灵动岛为0:24，明确是当前活动与提示时点不一致；旧进程通知污染不是仅凭测试超时推测。r3继续核同一截止时点。


## r3最终验收与收尾

- 2026-12-05北京时间19:38–19:48完成远端构建与执行；Xcode 26.2，iPhone 17 Pro / iOS 26.2，92通过／0失败／0跳过，无xcresult运行时警告。不是全App回归，也未覆盖iOS 17、iPad或真机。
- 88项模型：10→1逐秒一次、0秒一次、短休息／延迟不追补、前后台去重、加时／跳过／重开、通知授权／迟到add、清除前进程旧提醒但保留每日通知，以及声音资源位置／字节验证。
- 4项UI：休息卡收起展开；整场训练最小化后五Tab切换与恢复；休息中真实结束训练后系统活动消失；真实Safari前台期间10秒通知先于结束通知、回App倒计时恢复非休息状态。五Tab UI用例检查训练会话保持，休息计时保持由模型测试覆盖。
- 人工看图：`r3/attachments/2F1AB5A9-B4C8-4CAF-B690-46BD3617269D.png`中Safari、灵动岛0:10与10秒通知同帧一致；`5E6217C9-49C7-457E-8BB1-8B1E998C32CD.png`与`D37C0884-29B6-4497-A354-06D91F5B44CC.png`对照确认系统活动移除；`959694D7-5614-464D-9543-A3F3DC53702B.png`确认休息卡收起仍显示0:56。系统面板截图不等于真实设备物理锁屏测试。
- 不变原件：`output/rest-feedback-20261205/r3-original/evidence/tests.xcresult`，哈希验证与远端清理收条在同目录；阅读／截图衍生件保留在`r3/`。本地xcresulttool会更新数据库索引，故重新回收不变原件后才清理远端，未用修改后的索引冒充原始哈希。
- 远端r3临时模拟器由生命周期入口收尾，队列source/build与快照已按已验收证据收条清理。本地保留r1失败快照、r3最终快照与证据，移除本轮冗余私有工作副本及未执行r2快照。
- 当前生产代码、工程、测试宿主及本轮4项测试与r3冻结快照一致；并行会话在同一UI测试文件的未执行用例testFloatingTrainingDragDocksAndSurvivesTabsAndResume中把“设置”改为“通用设置”，已保留，不纳入本轮验收。下一步是上述真机矩阵；尤其后台每秒通知的实际交付、触感次数与静音开关，不能由92项自动化通过代替。


## iPhone安装交付（2026-12-05 19:58，北京时间）

- 本人iPhone 16 Pro / iOS 27.2.1（设备尾号A2201C），已成功覆盖安装并正常启动；未卸载、未清空容器、未注入训练或会员测试参数。
- 使用上述r3固定源码，签名Release真实构建通过；仅将本机受控Secrets.xcconfig加入私有构建副本。Bundle `com.youbilliards.cuephys`，1.0.0 (1)，可执行SHA-256 `093b925100b1ae5e24cf58e0c0aff13fafb3d17c16ddf06efa31d9e8bdecce93`。
- verify_release_identity、codesign严格验证、Assets.car解析、根目录／Audio/RestTimer两份音频字节一致全部通过。最终签名包及构建日志：`output/local-test-runs/b22899cda9094cd1bc4bad62a2d2bcb4/evidence/`；临时work已由生命周期入口回收，签名包保留供本次真机复验。
- 安装前停止旧App，安装后首次启动前再次导出Application Support／Preferences／Documents；16份数据文件SHA一致、1个SQLite库quick_check正常、18张表逐行指纹一致。数据备份保存在权限0700的`output/rest-feedback-20261205/device/private/`，仅本地保留。备份初次遇到空Documents目标目录未创建，补创建本地目标后重取全部目录成功，未写入手机数据。
- 安装／启动回执与数据比较结果：`output/rest-feedback-20261205/device/`。正常启动仅证明交付和进程可运行；静音、后台及物理锁屏音效／震动由本人实测，尚未据此宣称通过。


## FL-331 真机拒收与最终修订合同

用户确认灵动岛／锁屏声震与秒数不同步、每秒弹消息。锁屏照片证明多条倒数通知堆叠；0:00卡片仍显示“组间休息”单列观察，不能只凭该帧断言永久不消失。原有context.isStale并不能证明后台实时刷新；本次不承诺系统自动即时移除卡片。

用户最后一句“还是结束时提醒一次吧”覆盖之前“10秒与结束各提醒一次”。现行规则：

| 场景 | 提示规则 |
|---|---|
| App内训练页、收起休息卡、最小化训练、其他Tab | 10…1秒各一声音效＋一次触感；0秒一次结束提示；静音抑制声音 |
| 其他App、桌面、灵动岛、锁屏 | 10…1秒不发通知、不承诺逐秒声震；只在0秒一条结束通知，声音／触感服从系统设置 |
| 加时／跳过／结束／重开 | 替换或撤销结束通知；清理旧版遗留的倒数通知；保留每日训练通知 |

r4代码只改后台通知调度及对应测试，前台反馈及Live Activity显示不改。使用r3冻结基线加三份相关文件形成`22598a234298d4a3cc8f8ea5ebb783a8df5295c075e31f211f8c3f0e0901dfd4`；模型＋后台UI排队，签名Release同时构建。未进行“仅声音逐秒通知”的独立设备实验，因为用户已选择不再逐秒提醒，不能继续将隐藏文字视作节奏修复。

平台核查：[Core Haptics后台停止](https://developer.apple.com/documentation/corehaptics/preparing-your-app-to-play-haptics)、[ActivityKit](https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities)、[本地通知交付](https://developer.apple.com/library/archive/documentation/NetworkingInternet/Conceptual/RemoteNotificationsPG/SchedulingandHandlingLocalNotifications.html)。AlarmKit会突破静音，不能直接替代原静音合同。原失败图片为私有材料`output/rest-feedback-20261205/device/private/user-lockscreen-rejection.jpg`，不对外复制。


### r4验证与安装过程

- 真实生产`RestCompletionReminder.swift`在macOS宿主编译执行6组独立调度回归，全部通过：唯一结束通知、加时替换／取消、清理旧版10条倒数且保留每日通知、授权延迟／过期不补播、拒绝授权、迟到旧add不污染新请求。证据：`output/rest-feedback-20261205/r4-scheduler/`，含源哈希与原始日志。这不是iOS原生UI或真机触感测试。
- 签名Release构建通过，identity／codesign／Assets.car／音频位置与内容校验通过，最终包：`output/local-test-runs/847f6f4f0ee0400c9a6586bee9554666/evidence/CuePhys.app`。本轮work已自动回收。
- 原生回归未执行：远端前有其他任务，queued的`rest-feedback-phone-r4`已取消且0执行，证据／清理回执在`output/rest-feedback-20261205/r4-cancelled/`；本地compact-phone租约被占用，入口拒绝，未强占或另建设备。新增与调整的XCTest未在本轮运行，不使用r3的92项结论替代。
- 安装前SIGTERM与SIGKILL后进程仍在；Xcode实际AX确认本人iPhone的CuePhys PID25362附着于调试器，停止在本轮SIGTERM。已点击该会话Stop并回读Finished running，设备进程再次查询确认退出后重取备份。没有将本轮停止信号当成产品崩溃。

- r4覆盖安装与正常启动成功（北京时间2026-12-05 20:15）；安装前后16份数据文件SHA与18张业务表逐行指纹一致。可执行SHA-256：`660d74da23e102621dc25d83d10928fbe4f471568dd2fac33fce78922a9a3b43`。回执：`output/rest-feedback-20261205/device/r4/`。本人复验须重新开始一次休息，以清理旧版倒数通知；本轮后台仅结束一次，前台10秒起逐秒保持，真实音效／震动仍待本人反馈。
