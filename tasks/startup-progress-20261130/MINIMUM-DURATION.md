# 欢迎页最短展示与切换（DR-485 r5，2026-11-30）

## 当前决定：2秒及透明度过渡

用户进一步要求2秒并改善生硬切换，覆盖下方r4的1.2秒设置。计时仍与真实准备并行，两项满足后用0.35秒easeInOut动画移除欢迎层、显露底页，无位移与缩放。欢迎层zIndex=1且显式深色，退出时不落到页面后方或随主界面变色。底页在动画实际移除完成后才开放触摸/辅助功能；减少动态效果时直接切换。慢加载不追加2秒等待，后台返回不重播。

r5验证：RootView语法通过；从当前RootView逐字提取normalContent，依赖用占位类型提供，连同真实StartupProgress以iOS17模拟器SDK typecheck，退出0。这只验证修改段的SwiftUI API/类型，不是完整App构建或原生视觉验收。证据在`output/startup-transition-20261130/parse.log`、`typecheck.log`和`CompileCheck.swift`。真实加载回执模型未改，r4原4项结果不宣称覆盖新增动画。

本轮本机可用空间实测约3.9GiB，未启动完整App构建或模拟器，未安装到手机。原生正常/慢加载、浅深色、减少动态效果、后台返回及转场录屏仍待验；不将静态检查冒称转场效果已验收。

## 前轮r4记录（1.2秒，已由r5覆盖）

用户反馈真机不到一秒进入太快，要求恢复此前 1.2 秒。此决定覆盖 RESULTS.md 中“移除固定等待”的旧结论。

RootView 的欢迎层挂载时启动 1,200ms 可取消异步计时，与首页真实准备并行。退出条件同时要求计时完成及当前入口的真实准备完成：提前准备好只等待剩余时间；准备超过 1.2 秒则完成后直接进入。进度继续按真实回执计算，提前完成可以保持 100% 至退出；不人为放慢加载或插值百分比。欢迎层移除时取消未完成计时；退出后的普通切页和后台返回不再创建欢迎层。

本轮生产改动仅 RootView 的展示状态、异步计时及退出条件。未修改数据保存、历史兼容、统计计算或后台加载代码。

## 验证

- `xcrun swiftc -frontend -parse CuePhys/App/RootView.swift`：退出 0。
- 原有 StartupProgressTests 四项以原生产 StartupProgress.swift 和原测试文件，在 macOS XCTestSuite 中执行：4/4，零失败。覆盖首页完整回执、旧账号隔离、失败恢复及首装/通知直达。此项只验证准备模型，不等于原生 SwiftUI 1.2 秒时序验收。
- 临时独立 XCTest runner 初次缺框架/Swift overlay 搜索路径，之后使用了仅 Linux 提供的 XCTMain 入口，均在编译阶段失败、零测试执行；补齐 Xcode 框架与 overlay 路径并改用 macOS XCTestSuite 后通过，未修改原测试及断言。
- 证据：`output/startup-minimum-duration-20261130/progress-tests.log`、`compile-suite.log`、`root-parse.log`。范围内 `git diff --check` 通过。
- 本轮未重新构建完整 iOS App、未装到手机、未跑原生启动时序与截图验证；不能把先前 r6/r3 的设备通过结果用于证明新增的等待。

## 继续原生验证（2026-11-30）

- 本机首次仅4.9GiB可用，按mac-mini技能转辅助机（Xcode26.2/iOS26.2）。r5快照`bf5da789f81b3138b6dd8da973d74f9edc0f7bb6b532abcf94e9758868732987`完整App/test构建通过，队列690在创建设备时遇17Pro每类容量上限，零测试执行。原失败独立保留在`output/startup-transition-20261130/r5-build`。
- 受队列worker.lock协调、确认无排队任务后，复用同一构建，登记临时iPhone16Pro `FFC93A20-DF8A-4A7C-BE6C-7643637BF572`。Light/Dark分别录屏后运行9项；7通过、2失败，零跳过。新增两项在欢迎层仍为100%时对底页`exists`后立即断言`isHittable`，不是页面完成后仍被锁住的证据。仅测试补5秒有界hittable等待并保留原断言/切页；见FL-307补充。原xcresult、录屏及1205文件SHA校验结果留在`output/startup-transition-20261130/r5-failed`。
- r5录屏逐帧检查：浅色与深色均可见连续叠化中间态，欢迎→首页之间无空白帧；初始系统启动屏的白底位于欢迎页出现前，是另一个阶段，不把它写成全启动无闪白。可见品牌字样的ROI阈值观察窗口Light约1.983–4.133秒、Dark约1.750–3.983秒（包含淡出，不是精确生命周期起止）。原图/视频在`output/startup-transition-20261130/native`；该轮Q淡入仍为旧0.35秒。
- 最终复验run r6（不是DR编号）：快照`8d673db5f63ce7c0222e9e54a1e20fe9be53ec22a401cabceb8472d4c624a842`、队列691。与r5只差测试有界等待及另一会话已授权的Q淡入1.2秒easeInOut；RootView、StartupProgress保持相同字节。重新选择iPhone16Pro/iOS26.2，正在完整构建和9项复验，不把入队当通过。
- 初轮两个本地冻结目录已通过生命周期complete回收，源清单保留；r5远端构建任务已fetch/complete，原失败16Pro已精确retire并cleanup删除，其他设备保持。r6仍在用。

## 最终结果（2026-11-30 17:18，北京时间）

- r6完整构建通过；iPhone16Pro/iOS26.2原生 **9/9通过，0失败、0跳过**（4项StartupProgress＋5项UI）。覆盖Light/Dark结束后真实可点击及切页、普通启动/前后台、首次介绍、真实内容暂挂8秒后进入首页。原先失败的两项均通过，未修改生产逻辑或删除断言。
- 视觉：实际打开r6浅深首页原图，并检查录屏提取的转场序列（暗色约31秒、浅色约48秒、慢加载约74秒），存在连续透明度变化，欢迎层到首页之间未见空白/布局跳动；退出后浅/深色正确。系统启动屏早于欢迎页的白底不属于本轮转场，不声称全启动零闪白。当前Q 1.2秒淡入与2秒停留/0.35秒叠化一并验收。减少动态效果分支本轮未切系统设置实测；iPad/其他Runtime/真机未验。
- 真实录屏SHA校验通过；短片：`output/startup-transition-20261130/启动过渡-浅色.mp4`、`启动过渡-深色.mp4`。原84秒视频与抽帧位于`r6-capture`，XCTest原图在`r6-attachments`。本轮未重新安装手机，未提交/发布；历史记录与统计生产代码没有变更。
- **测试与任务状态分开**：9项XCTest确为Passed，但外置录屏结束比设备释放晚约一秒，生命周期正确拒绝释放，队列先记failed。录屏退出0后核无活动子进程，显式shutdown→recover→unprotect→retire→cleanup，仅回收本轮`8833C1C5-A628-4FE5-9A87-B1D3B04F05B1`；队列恢复为interrupted并解除blocked。原failed回执在`r6`，恢复后的回执在`r6-recovered`，两者均保留原9项通过xcresult；不把队列退出码改写成成功。
- r6已fetch校验并complete，远端source/build/无引用snapshot回收；两轮本地快照已回收，临时设备均已精确回收。原日志、测试包、录屏证据保留。最终四个启动相关文件与r6清单SHA逐一一致，见`final-source-check.json`。
