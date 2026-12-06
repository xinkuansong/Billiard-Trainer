# W3：当前 iPhone 分享闭环

2026-12-05，进行中。W1/W2 已验收，当前阶段不代表好友发送或朋友圈发布完成。

## 设备与构建

- 当前设备：iPhone 16 Pro，UDID 末尾 A2201C；iOS 27.2.1（24B156），开发者模式可用。吴荣荣设备不在本轮范围。
- 当前工作区签名 Release 构建：`output/local-test-runs/665784e14fbe41dd86d96f5eae5e9b3f/`，签名 Release 已成功（修正测试类重复注入后），成功构建日志在 `output/local-test-runs/a5f16a0407914bbdb428902c16eec850/evidence/`。隔离副本额外加入 opt-in 真机验收类与不含 StoreKit 配置的 ShareAcceptance scheme；生产源码保持工作区快照。
- 微信 API 安全：用户最新截图显示“开始配置”，本轮未配置、未生成密钥；以实际分享验证是否需要新增配置。

## 安装前数据保护

私有材料位于 `output/training-share-20261205/private/`，目录 0700。前两次导出在复制前退出：设备工具发送 terminate 后仍列出相同 PID，第二次有界等待及只针对 CuePhys 的 kill 后仍保留。未复制业务数据、未安装新版；原日志保留。暂停启动进一步核对时 CoreDevice 远程连接失效（Mercury 1001），随后设备变为 unavailable；已请求本人数据线重连并保持解锁。备份与安装仍未完成，不能把终止命令成功当成数据库已停止写入。

## 待验

- 新鲜业务备份、安装前账号／绑定／同步偏好核对。
- 签名与安装身份；正常冷启动同账号。
- 好友由本人选择安全收件人并最终发送；接收端确认完整、文字、成绩、二维码。
- 朋友圈由本人决定文案、可见范围及最终发布；未发布单列待验。
- 返回、再次分享、相册保存、冷启动；微信及 Apple 回调保护。
- 安装前后原记录、偏好核对。禁止真实账号中运行训练夹具或新增／编辑训练记录。

原登录专项中的取消、超时及其他身份／设备矩阵继续保留，不用分享模拟器通过代替。

## 构建证据补充

首轮失败原因是私有验收副本重复注入已存在于 P8_ProfileSettingsUITests.swift 的微信验收类；修正为复用当前工作区现有类，未改 App 产品代码。失败 xcresult 和注入前内容保留；第二轮签名 Release build-for-testing 成功。`output/local-test-runs/665784e14fbe41dd86d96f5eae5e9b3f/evidence/signed-build-identity.json` 保存实际签名核验：Bundle `com.youbilliards.cuephys`，版本 1.0.0 (1)，目标手机在开发描述文件中，描述文件到期 2027-11-23，关联域与微信 URL scheme 保留，Apple 登录 entitlement 保留，codesign 严格校验成功。可执行文件 SHA-256 为 `c16381100ab3b7e36f0b645b7a0f456e5a7719d6be31cb7f9bbc58e03712d618`。

构建后工作区只新增 UI 测试的标题稳定检查，App 产品源码未漂移。设备恢复连接后先补实际备份，不能直接安装或把旧账号／数据数量抄作当前基线。

## 续办入口

- 保留的真机构建产品：`output/local-test-runs/665784e14fbe41dd86d96f5eae5e9b3f/work/DerivedData/Build/Products/Release-iphoneos/CuePhys.app`。原 run 为首次失败现场且 hold 保留，成功增量构建证据另在 a5f16...，不得按原 run 状态误判后续构建结果。
- 设备恢复后先检查 lockState 和旧 App 进程，重新用全新 stage 运行 `export-device-data.py`。前两次没有生成业务备份，不能跳过。
- 从新鲜备份核对原账号 owner 与同步偏好，私有 `acceptance-context.json` 填入 `CUEPHYS_EXPECTED_ACCOUNT_LABEL_SHA256`、`CUEPHYS_EXPECTED_SYNC`、`CUEPHYS_HISTORY_MONTH`（yyyy年M月）和 `CUEPHYS_HISTORY_DAY`。只选实际存在的已保存训练日期；不得猜历史账号／数量或写入新训练。
- 安装后用 `run-phone-case.py --run 665784e14fbe41dd86d96f5eae5e9b3f --case TrainingShareRealDeviceAcceptanceTests/test01AccountAndColdLaunch --attempt account-r1` 开始；每次只选一个明确用例，结果包不覆盖。
- 好友／朋友圈用例在微信真实前台后输出 `NEEDS_USER_FRIEND` / `NEEDS_USER_TIMELINE`，届时请求本人发送／发布并报告实际结果。自动回到 App 仅证明可恢复，不能记作送达。
- 尚未创建 acceptance-context.json、尚未安装、尚未触发微信发送或朋友圈发布。当前开发设备 unavailable 为实际阻塞。

## 最终版本更新

W2 已关闭标题误判，临时 principal 标题撤回，原生标题三设备复验 9/9。最终 Release 更新在 `output/local-test-runs/4247dda2e26f47afa8fe2c5a9533f33e/evidence/`，仍使用受保护的 665... 产品目录。前述 a5f16... 成功与旧可执行 SHA 属中间版本，最终以此轮成功日志和 final 签名身份为准。正常模拟器构建已受管回收，不影响真机候选保留。

## 当前检查点（2026-12-05 06:47）

最终 Release **build-for-testing 成功**，输入构建前后及当前工作区一致；`4247dda2e26f47afa8fe2c5a9533f33e/evidence/signed-build-identity-final.json` 记录 codesign 严格校验成功、Bundle／微信 scheme／关联域／Apple entitlement 正确，当前手机在描述文件内。最终可执行 SHA-256：`f57748ff000469a934ae6521283033243d5e1ff4aec20c2139732de192823a72`。此前中间版本 SHA 不作为安装候选身份。

最后实时设备检查仍为 **unavailable**。本轮没有安装、没有完成业务备份、没有发消息或发布朋友圈；用户重连问题已提出。可独立完成的代码、模拟器、签名构建与文档检查已完成，W3 因设备连接待续。文档体积门禁与 git diff --check 通过。下一步为新鲜备份与基线核对，然后才安装上述候选；不得跳过数据保护步骤。

## 重连续验

用户确认手机重新连接；实查当前 iPhone 16 Pro connected 且 passcodeRequired=false。源码清单及最终候选可执行 SHA 均与上一轮一致，verify_release_identity.py 返回 ok。再次停进程被阻塞后，读取 Xcode 实际界面发现 CuePhys PID 24320 正附着于调试器，Thread 1 停在 **signal SIGTERM**；这对应本轮终止命令，不能记为产品崩溃。点击该 CuePhys / iPhone 调试会话的 Stop 后，Xcode 回读 “Finished running”、Stop 禁用，控制台 code 9 killed；随后重新进行 before-install-r4 导出。未停止其他项目或其他设备会话。

安装前新鲜备份 **before-install-r4 完成**：Application Support／Preferences／Documents，SQLite quick_check=ok，1 库18表、12个其他文件；实际88条训练、5条动作条目、53组、92条读取记录、待同步队列0。仅一名账号 owner，原账号标签哈希由该 owner 与源码显示规则生成；云同步偏好为开。选择12月5日现有训练（3个动作条目）做分享，不新增／修改训练。安装前本轮绑定状态没有另行取得 UI 截图，不能把上轮双绑定证据标成新截图；安装后将实际检查原ID、双绑定及同步开关。

## 16:06 安装与测试连接诊断

最终候选已覆盖安装，安装回执 `private/install-final.json`；没有卸载或清除数据。account-r1/r2/r3 均在 XCTest Runner 建立通道前退出 code 74，尚未执行账号用例，不能计作产品账号失败或通过。r2 完整连接诊断保存到私有目录。尝试结束手机测试服务后 PID 仍在，未继续强杀；确认无其他 xcodebuild 后重启本机 CoreDeviceService，再以 account-r4 重试。既有登录验收记录也曾出现相同连接错误；本轮恢复不能单凭相关性认定唯一根因。

在线断言核查：SettingsView 的 `settings.cloudSync` 仅在 `authState.isLoggedIn` 时存在；AuthState 该属性只接受 `.authenticated`，不接受 `.offlineAccount`。因此用例等到该开关并核对值，可区分缓存账号和真正在线登录，不需要为了补断言改产品或重建。

重启 CoreDeviceService 后 account-r4 不再立即 code74退出，实际手机截图显示系统“为 XCTest 输入 iPhone 密码 / Enable UI Automation”。已请求本人在设备上完成此系统确认，不收集密码。当前等待这一必要人工步骤；并非微信授权或App登录提示。

account-r4 最终因等待启用自动化超过系统期限而退出（Timed out while enabling automation mode），账号用例仍未执行。本人完成密码确认后使用新的 account-r5，不覆盖 r4。当前无正在运行的验收；最终安装、备份均已完成。

## 本人开启自动化后的验收（18:23）

- account-r5 实际执行1项通过，0失败/跳过：两次正常冷启动均为原账号，在线态云同步开启，Apple和微信均已绑定。未点击重新连接。
- after-account-r1 新鲜导出与 before-install-r4 比较：18表逐表行指纹完全一致，88条训练保留；自定义球形JSON语义一致；偏好仅 `SKTransactionUpdatesLastChecked` 检查时间变化，云同步等关键偏好保持。
- 好友分享以 friend-r1 启动，选择12月5日既有训练，无新增训练或夹具；最终发送及接收端验证由本人完成。

friend-r1 实际打开微信“选择聊天”，已请求本人选收件人、最终发送、检查接收图与二维码。脚本的 `.runningForeground` 等待在切换瞬间提前满足，随后15秒按钮可用断言失败；同一时刻实际截图仍为微信选择页，不能记为App返回失败或分享失败。保留原失败xcresult，修正私有验收脚本为等待CuePhys实际按钮存在、可点且启用，并保留600秒本人操作窗口。补无启动/关闭动作的现有分享返回检查，用于接续本人操作；生产App不改。

修正后的私有真机Runner签名构建通过：`output/local-test-runs/bce0c8e32637403e8188891cb0dd3ba6/evidence/`。仅更新验收源码；App可执行SHA仍为 `f57748ff000469a934ae6521283033243d5e1ff4aec20c2139732de192823a72`，与已安装候选相同。当前没有自动测试在运行，保留手机微信选择/发送现场，等待本人完成发送和接收图片/二维码确认。不得用已唤起选择页替代送达。本人返回后先执行 `test05VerifyExistingShareReturn`（新attempt，例如friend-return-r1），再继续朋友圈、相册及登录保护检查。

本人明确确认：好友发送成功，接收图片完整清晰，二维码可打开产品介绍页，已返回CuePhys。好友实际送达、接收端质量与扫码结果据本人报告通过；自动返回可操作性以接下来的 friend-return-r1 单项结果为准。

friend-return-r1 启动时设备已在CuePhys训练首页，App PID也已改变，无法复现“仍停在原分享预览”的前置条件。停止该仅等待用例，结果保留为 interrupted，不能计通过或产品失败。本人回到App与实际送达确认保留；后续从现有记录重新进入分享验证再次操作，并在同一次用例中检查真实回到分享页。

朋友圈 timeline-r1 已实际打开“分享到朋友圈”编辑页，截图可见完整训练长图缩略图与发表/可见范围入口。本人选择“本次暂不发布”，因此只记唤起通过、实际发布待验（本人本轮不发布）。请求本人取消本次编辑并回到分享页，接续验证取消返回，不替本人发表或更改可见范围。

本人完成朋友圈取消并返回分享页；timeline-r1 **1/1通过、0跳过**：进入微信编辑页，返回后原分享按钮存在、可点击且启用，无分享提示错误。该结果对应真实取消返回，不对应发表成功。好友发送后重新进入同一既有记录再发起朋友圈分享已实际可用；继续 photo-r1 检查保存及冷启动。

photo-r1 **1/1通过、0跳过**：同一既有训练再次进入分享，调用照片库真实写入成功后关闭分享页，冷启动/前后台原账号在线、双绑定及同步开关保持正常。本轮新增1张测试分享图到系统相册；不删除照片。继续分享后的微信/Apple重登回归，年龄确认与身份授权均由本人完成。

wechat-after-share-r1 **1/1通过、0跳过**，本人完成微信授权并确认返回CuePhys。分享后主动退出保持游客、微信重登原ID一致、冷启动/前后台在线、双绑定及同步开关保持；无训练夹具或账户解绑。Apple重登继续执行，最终业务数据核对随后进行。
