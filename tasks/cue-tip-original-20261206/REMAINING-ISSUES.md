# 球杆样式、状态发布与设备补验

2026-12-06（北京时间）。用户确认执行：闭环全杆样式一致性失败、SwiftUI更新期间发布警告，再补iPad和可连接真机。

## 范围与完成标准

- 保持移除附加圆片、原皮头及接触坐标修正。换肤仅改变外观，不改变正式原杆尺寸、形状、位姿；原微米级严格断言保留。
- 复用FULL-ACCESS-AUDIT的TP11/12/13/16/35局部清单及每日CURRENT合同；补iPad横竖屏真实操作，真机单列。
- 工程既有变更保留。本轮源基线、失败日志、资产检查、原生结果在`output/cue-followup-20261206/`。

## 根因与改动

### 换肤版来自旧网格

初始compact-phone r1复现原严格测试20条失败。独立macOS SceneKit解码确认：正式原杆6824个源位置、6823个实际引用位置；旧UV副本5132个源位置、5127个实际引用位置，实际坐标唯一值5105，外径约差10微米。这不是只比较了未使用顶点。旧生成脚本仍引用退休的`TaiQiuZhuo.usdz`，而正式桌资产已经变化。

从当前`ModelTrial20261010_TaiQiuZhuo.usdz`仅重建UV和既有先角材质分区，不重做贴图，不修改原模型顶点与面。生成前后断言位置／拓扑完全一致；独立SceneKit检查新副本与原杆的实际坐标微米网格完全相等。更新正式CueUV及ModelAssetTrial SHA，提供`rebuild_cue_uv.py`候选导出入口，并纠正原完整贴图脚本的源资产与语义选杆。r2原严格全杆样式测试通过，断言未改。

### 首次布局同步发布相机选择

r2的临时栈追踪确认调用链：`AngleSceneView.updateUIView → updateViewport → CameraRig.viewportSize.didSet → refreshTwoViewProfileForLayout → selectP01`。它完成等待有效窗口的选择时，同步触发`syncP01Selection`四个Published字段及`onPlayerTransitionEnded`宿主忙状态，形成5次警告。不是皮头接触状态发布。

新增UIView桥专用`updateViewLayout`：实际视口、相机姿态仍在当前调用完成，只有P01界面状态／选择事件／完成通知合并到本次视图更新结束后；直接模型调用保留同步合同。交付时读取当前模型，选择版本过期则不重复发送；新动画尚在进行时不发送旧完成通知。宿主只在busy真的变化时发布。已移除临时栈追踪。

r3后方贴球真实UI通过，App诊断中对应发布警告为0。新增测试首轮误用了未开启anchoredP01Transitions的旧夹具，两个事件计数测试失败；生产每日启用该选项，已按真实配置修正夹具，保留失败结果。首帧、后续选择与动画完成边界在r4重跑，并补原有直接模型延迟布局测试。

## 当前验证状态

- r1、r2、r3结果均保留；r4手机同源扩大回归进行中。
- iPad横竖屏待本轮运行。UI截图按轮次／设备导出，JSON同时随xcresult附件归档；手势距离按实际打点盘尺寸加52pt指腹避让，避免把手机固定像素当iPad合同。
- 真机两次盘点均显示用户iPhone不可连接，已请用户连接／解锁，尚未收到完成回复。未安装、覆盖或清空真机数据。
- 使用compact-phone核心设备，受管工作目录run `f1bfa71bfae5424f8322fc3dddce9cd7`；标准手机被其他工作占用，未触碰。


## 真机状态变化（12月6日中午）

模拟器最终r4手机63/63、r5 iPad横屏4/4、r6 iPad竖屏4/4均通过，三轮每轮26张实际截图且附加球冠检测全为false；xcresult runtimeWarnings均空，App原目标发布警告均0。iPad实际视口1210×834／834×1210。

收尾复查时本人iPhone16 Pro变为available (paired)，已建立局域网连接，故继续真机补验而非把初始不可用当最终结论。设备iOS27.2.1、开发者模式启用。App未运行时完整容器备份62文件、166012231字节，数据库integrity_check=ok，本轮真实基线97条训练记录／0条准度记录，用户字段指纹已存；不能套用以前任务的历史数量。备份在本机私有device-backups目录，不提交仓库。

真机测试辅助启动增加内存SwiftData库、离线身份、临时控件布局；防止测试训练记录和布局污染／云端同步。每日夹具涉及的UserDefaults另由完整备份恢复并读回验证。生产App源与r4/r5/r6一致；新增分支只在非模拟器测试代码中。正在通过Makefile构建真机测试包，安装与实际执行尚待。


### 模拟器最终结果与实际图

| 轮次 | 环境 | 结果 |
|---|---|---|
| r4-phone | iPhone SE 3 / iOS26.3.1，横屏 | 59逻辑／几何＋4实际UI，63/63，0失败／跳过 |
| r5-pad-landscape | iPad Pro 11 M4 / iOS26.3.1，1210×834 | 4/4实际UI |
| r6-pad-portrait | 同一iPad，834×1210 | 4/4实际UI |

三轮共78张原生截图及对应场景JSON／AX；均无contactCrown。贴库／后球两夹具都在2D与3D验证灰显、拖动限制、微调限制、回中约束、高杆可用及球杆可见。拖母球真实建立盘面后验证自动改点；实际击球验证隐藏与下一杆恢复。手机与iPad的固定夹具读数相同：贴库下界低6%，后球下界高36%，后球回中自动选高59%，高100%均可用；手动拖球后的坐标存在像素量化差，按实际世界坐标验证，不要求不同屏幕都显示同一百分数。

11款换肤保持原杆严格形状、尺寸、位姿及还原。三种代表样式（original／inkDragon／circuit）的6240组接触覆盖0/5/15/30/45/60/75/85°仰角及4种方位，0失败，实际网格与球面保留约0.100–0.188mm显示间隙。贴库高杆扫描22姿态／150106个实际网格点，库顶最小余量7.404mm；后球同样扫描，最小余量2.496mm。不是以无穿模截图代替数值检查。

本轮图集：
- [贴库高杆接触近景](../../output/cue-followup-20261206/r4-contact-renders/frozen-rail-high-contact.png)
- [后方贴球接触近景](../../output/cue-followup-20261206/r4-contact-renders/rear-touching-high-contact.png)
- [手机自动改点](../../output/cue-followup-20261206/r4-phone/cue-contact/move-02-near-auto-corrected.png)
- [iPad横屏后方贴球](../../output/cue-followup-20261206/r5-pad-landscape/cue-contact/cueAccessRear-3D-high-cue.png)
- [iPad竖屏自动改点](../../output/cue-followup-20261206/r6-pad-portrait/cue-contact/move-02-near-auto-corrected.png)

`r4/r5/r6`各自xcresult的runtimeWarnings为空；导出App日志中目标Publishing warning为0。启动时原有六种Preference＋FreeControlMigrationPass重复更新提示仍存在（每轮四次启动共28条），未作为新发布警告混报，也未据此宣称全App零诊断。证据`warning-audit.json`。后续若处理这些布局测量提示，应独立定位启动测量循环并复核每日页面适配，不扩大本次皮头结论。

正式导出脚本复跑通过，内层CueUV.usdc与已测试包逐字相同；外层USDZ打包时间戳不同。独立SceneKit实际引用坐标仍6823／6823全相等。源及二进制身份见`final-source-sha256.json`、`tested-binaries.json`；真机仅增加测试辅助隔离分支，另存`device-source-sha256.json`，生产源无变动。

### 真机安装与当前阻塞

r7真机build-for-testing成功，签名严格验证和包内两份USDZ SHA核对通过；devicectl已覆盖安装当前构建，未卸载用户App。r8实际UI测试启动时Xcode明确要求解锁iPhone，尚未执行测试用例。已向用户请求解锁；安装成功不算真机功能通过。当前处于等待系统解锁，若测试未启动则没有运行每日夹具或修改其偏好。

真机续办点：已请求解锁但未收到回复，停止本任务等待中的xcodebuild（r8用例启动数0），保留完整构建与已验证备份。受管run f1bfa71bfae5424f8322fc3dddce9cd7已更新hold原因，未标完成／回收；手机／iPad核心模拟器租约已随测试归还。用户解锁后从r8 test-without-building四条OriginalTipActualPage用例继续；跑前重新核App是否被用户使用，必要时以新的容器备份为恢复基线，不能覆盖用户后续改动。

停止等待使用SIGTERM（SIGINT未退出设备预检）。安装后容器回读也因CoreDevice 4016失去可用连接而失败，记录device-post-install.log；因此目前只确认安装前备份完整，尚不能声明安装后数据回读已通过。用例0启动，未运行测试夹具，未执行任何偏好恢复写入。待解锁并保持连接后重新建立本轮现场基线。
