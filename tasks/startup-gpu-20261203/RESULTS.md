# 启动白屏：后台 GPU 纹理预加载崩溃（2026-12-03）

状态：根因已定位，修复代码及定向验证完成；完整构建成功，7/7通过、0失败/跳过。真机修复版未安装，不能将模拟器结果视为真机复验完成。

## 现场证据

- 用户截图及本轮直接读取 Xcode 的同一现场：CuePhys PID 14639，iPhone，Thread 8 / `com.qiuji.table-assets`，`TableSurfaceTextures.load` 原第 44 行 `preconditionFailure`。变量 `name = WoodCoat_Wood`。
- 调用链：`MainTabView.task` → `TableResourceCache.warmForEntry` → `TableModelLoader.preloadAppearance` → `TableSurfaceTextures.texture/load`。
- Xcode 控制台关键原文：`IOGPUMetalError: Insufficient Permission (to submit GPU work from background) (00000006:kIOGPUCommandBufferCallbackErrorBackgroundExecutionNotPermitted)`，伴随 command buffer execution aborted。
- Swift 优化构建未在变量栏保留 error 对象；已直接观察到预加载崩溃及 Metal 后台拒绝日志。初始“纹理格式可能不匹配”假设已被现场日志纠正。没有证据表明素材损坏或需要删除用户数据。
- Apple [后台 Metal 生命周期说明](https://developer.apple.com/documentation/metal/preparing-your-metal-app-to-run-in-the-background)：失活时暂停新 GPU 提交；后台提交可返回 `notPermitted`，应按运行时错误处理。

## 修改溯源与原因

- 当前基线 `513ab78d`，本轮保留工作区已有未提交修改。
- `git blame`：致命 catch 来自 `39b6dd93c`（2026-09-28）；单通道 GPU 转换、外观预加载与仅在 `didEnterBackground` 撤销来自 `c31fad98f`（2026-10-16）。后续改名转到 CuePhys 路径。
- 原缓存硬编码 `isForeground = true`。若缓存第一次创建时 App 已经后台/未活跃，过去的系统通知不会重发，仍会开始 GPU 预加载；正在预加载时仅在进入后台后取消，也晚于失活边界。
- 运行时 GPU 拒绝经 `catch → preconditionFailure` 升格为整个进程的致命错误。调试器截停后主线程也停止，用户看到白屏。
- 12-01 的启动流程/依赖准备确有修改，但没有改上述纹理与缓存链。当前证据不能把触发窗口精确归因到某个新启动改动，不能宣称最近相机、特写改动导致本次崩溃。锁屏、系统失活等具体当时操作未追溯。

## 修复范围

1. 缓存初始化读取 UIApplication 实际 active 状态；未活跃的入口只记住预加载意图。
2. 收到 `willResignActive` 即取消、排空当前预加载阶段，阻止后续 GPU 阶段；`didBecomeActive` 重试，`didEnterBackground` 保留原资源清理。
3. 增加可抛错的纹理缓存加载入口。预加载错误记录资源及 underlying error，不缓存失败，不标记 warmed，不无限重试；下一次活跃/页面入口可重试。
4. 数值纹理的解码、方向、gamma、单通道提取和 mip 数据算法保持。正式材质必需资源的同步读取仍保留错误断言；本轮修复的是现场明确指向的可取消预加载路径。

本轮属于共享资源加载/生命周期修复，不改变球桌页面合同、相机、物理、布局或用户数据，不启动整页 TP 验收。用户已有 Xcode 崩溃现场暂保留；未重置或卸载手机 App。

## 验证

- Swift parser：四个修改的生产/测试文件通过；`git diff --check` 通过。
- Mac mini / Xcode 26.2 / iPhone 17 Pro / iOS 26.2；job `startup-gpu-20261203-r1`；快照 `f81e2e66ad0eac56b7f29612aa78e5cd145bd8e01beb354e5d8c1fe7407989aa`，主App编译通过；新增测试NSError.code的UInt→Int转换遗漏导致TEST BUILD FAILED，0项执行。错误已在r2修正，原失败包保留。
- r2：同7项选择器，快照 `1fa08707e08730615566be2e2aa6b9abaa3e65a574a374f08594376644deb10d`，完整构建成功，5项逻辑/纹理与2项原生启动方法全部通过，0失败/跳过；93个回传文件核验完成。三次恢复首页原图均已目视，内容与Tab完整可见，实际可交互断言通过。
- 范围：GPU 拒绝后缓存可重试；后台初始化推迟/失活撤销/前台实际纹理准备；全 mip 字节一致；取消后不回填；热缓存与后台回收；普通冷启回前台；立即后台及连续三次恢复可交互。
- 模拟器不能证明 iOS 真机 GPU 禁令的完整时序，真机修复版启动/锁屏回前台仍需补验。

## 证据与收尾

`output/startup-gpu-20261203/` 保存固定输入与回传结果。最终测试证据及本次真实崩溃关键证据长期保留；远端任务终态回传核验后关闭，未到终态不回收。

- r1失败已定位并回传SHA核验，队列complete完成；保留原失败日志/xcresult，新r2独立输入复验。

## 最终验证与交接

- `test-summary.json`：totalTestCount=7，passedTests=7，failedTests=0，skippedTests=0；实际方法与请求逐项一致。
- 两个修改的生产文件和两个测试文件SHA与已测固定输入一致，见 `output/startup-gpu-20261203/source-verification.json`。
- 原生附件：`output/startup-gpu-20261203/ui-attachments/`；首轮编译失败、r2成功各自保留，没有把r1算作执行通过。
- 文档体积门禁与本轮代码diff检查通过；为体积门禁滚动归档一条10月26日已完成的音效历史条目，内容保持。
- r1/r2均已fetch+complete，临时设备释放/回收，远端源码/构建及无引用快照已回收。93件最终原始证据、3张恢复截图、本次崩溃截图及固定源码输入为必要复现证据，长期保留，不登记普通中间件退役。
- 手机现有安装包未替换，原Xcode暂停现场未继续/关闭，手机数据未改。下一步停止旧调试进程，重新Run覆盖安装，再确认冷启动、启动后退后台/锁屏及返回前台；不用卸载。真机时序和用户认可仍待补验。
