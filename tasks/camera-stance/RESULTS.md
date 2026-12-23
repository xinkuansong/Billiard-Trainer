# 每日清台 3D · 俯身与起身试验

下文为 1221–1224 独立试用的历史记录，脚本与补丁对应当时的输入。现行实现和覆盖范围见[共享相机推广](ROLLOUT.md)。

本轮只改第一、第三人称之间的过渡过程。保留现有两套机位、视野和杆姿求解，首帧从实际可见姿态接续，末帧直接使用原求解结果。工作区有其他开发中的变更，试验以三文件[补丁](../../scripts/camera-stance/stance.patch)保存在独立目录，构建时才应用到受管副本。正式工程没有应用此补丁。

## 试用

[交互对照](../../scripts/camera-stance/preview.html)按当前相机公式绘制同一标准球形的透视示意。左侧原版，右侧试验。可拖动时间轴、按方向播放或切换倍速。页面只模拟默认无遮挡杆姿的完整动作，不模拟转头、接管、清障或实际渲染帧率。Chrome 已核对 [默认构图](../../output/camera-stance/preview.png) 和 [贴杆构图检查帧](../../output/camera-stance/check.png)，后者为两种时刻的额外取样。Node 检查两方向首尾相同、2002 个姿态数值有限，三种播放模式均可拖动。

在独立包内进入每日清台普通杆的 3D 选球局面，交替点击第一、第三人称。先核对杆尾贴近时的停稳和起身开头，再侧看后切入、转场中反向、手势接管，最后实际打一杆观察自动起身。用原版同杆对比。独立包可加启动参数 `-originalStance` 使用原轨迹，无需换包。其它页面沿原实现。

## 动作和边界

- TP17 按业务调整。仅由每日清台页面身份开启跨人称动作，普通移动按高度、半径、锚点平移、俯仰、转角及视场角的实际采样耗时确定进度。典型俯身 0.66 秒、起身 0.61 秒。五次平滑函数分别以 0.16、−0.12 调整中段进度。长距离环绕保留巡航限速。仅在对应身体运动方向时增加前倾，偏离原同进度轨迹最多 16 mm，随抬杆与额外净空要求减小。
- TP17 同一母球位置的反向切换沿来路最多减速 75 ms 再返回。锚点移动、布局改变时使用可见姿态重新出发。相同目标连点保留到达时间。记录内新字段均为可选，旧输入不启用。
- TP14、16、18、25、29 继承。选球转向、临时俯视、长按看线、拖球、开球、击球授权、起身事件触发及下一杆选择不变。禁止动态效果时沿原即时路径。未改布局、控件、成绩或存储。
- TP35、36 继承。数值、原生操作和用户手感分别核实。正式接入与跨页推广待用户试用后决定。

## 实测记录

[受管运行日志](../../output/camera-stance/logic2.log)中 macOS Swift XCTest 执行 14 项，0 失败、0 跳过。4 项[新增测试](../../scripts/camera-stance/StanceTests.swift)和 10 项既有 P01CameraTimingV74Tests。用生产相机源及其依赖的三个纯数值常量编译，未包括 UIKit 和 SceneKit 宿主。72 组对照来自 4 个视口、3 种抬杆、3 个起始观察条件、双方向，使用合成净空回调，比较眼位、旋转、镜头和杆姿。标准双向从 0.477458 秒变为 0.660000 / 0.610000 秒，峰值升降约 1.641 / 1.767 m/s。另验反向连点、手动打断、同目标去重、旧录制、同步复位、普通选球和开球。首次本地测试被 5 GiB 下限拒绝，释放空间后成功，受管临时工作已回收，保留日志和补丁用于复验。

[构建入口](../../scripts/camera-stance/trial.py)从仓库根通过 `python3 -IB scripts/local_test_lifecycle.py run --task stance-check -- python3 -IB scripts/camera-stance/trial.py pure` 运行。末项改为 `device` 可在副本使用独立开发签名构建。安装前核对包标识、名称、签名和 URL 注册项。冻结模拟器队列输入可指定 `snapshot` 和全新的输出路径。Mac mini 空间仅约 12.3 GiB，接近队列 12 GiB 下限，未上传、未借用设备或启动远端作业。

## 独立包与真机

12-21 [构建日志](../../output/local-test-runs/d9c9288ac4a947bb800541a1d9a47efd/evidence/build.log)为 Debug iOS 开发签名，Build 1221，独立标识 com.youbilliards.cuephys.stance1221，名称「球迹自然切镜」。包深度验签通过，未注册正式 URL。核对了三个修订文件与编译输入清单的哈希，工作区对应源文件和试验前一致。受管逻辑和构建工作目录均已回收，回执分别记载增加 1.69 MB 和 590.08 MB 可用空间。保留试用签名包、源清单、构建和测试记录供复验。构建后巡检无可回收项。

iPhone 16 Pro 的[安装](../../output/camera-stance/phone-install.json)、[共存清单](../../output/camera-stance/packages.txt)、[启动回执](../../output/camera-stance/phone-launch.json)和[进程路径](../../output/camera-stance/phone-process.txt)已核。原版 Build 1 保留。仅本次启动传入跳过引导、调试权益、每日清台 3D 选球样局。未确认真机画面和实际手感，未装 iPad。下一步在独立版体验同杆双向切换及中途反向。

## 12-21 放慢节奏的录屏对照 V040

[原速顺播 21.15 秒](../../output/camera-stance/pace/compare.mp4) · [并排 6 秒](../../output/camera-stance/pace/grid.mp4)。在本机 iPhone 16 Pro Max 模拟器中用独立包 com.youbilliards.cuephys.stancepace 运行，每日清台 selection 样局同一杆，稳定后按页面按钮相同的请求进入第一人称，保持约 1.2 秒后起身。未改手机试用包和正式工程。TP17 本轮只改普通双向动作时间，先固定原试验路径和速度曲线，再按方向缩放时间。其余继承上方判定。TP35、36 录屏和回放已验，真机触控、打球后自动起身和用户选版待验。

| 版本 | 俯身 / 起身设定（秒） | 发出请求至检测停稳（秒） |
|---|---|---|
| [当前试用](../../output/camera-stance/pace/O.mp4) | 0.66 / 0.61 | 0.69 / 0.63 |
| [A](../../output/camera-stance/pace/A.mp4) | 0.90 / 0.85 | 0.93 / 0.89 |
| [B](../../output/camera-stance/pace/B.mp4) | 1.15 / 1.05 | 1.18 / 1.07 |
| [C](../../output/camera-stance/pace/C.mp4) | 1.40 / 1.30 | 1.43 / 1.32 |

[录制日志](../../output/camera-stance/pace/record.log)包括单次运行耗时，含调度及约 10 ms 轮询间隔。[独立回放](../../output/camera-stance/pace/replay.log)使用真实快照，首尾姿态逐项相等。每版双向各 241 个归一化进度采样，眼位差最大 1.20×10⁻⁷ m，旋转四元数差范数小于 8×10⁻⁸，视场角差为零。[成片规格](../../output/camera-stance/pace/probe.json)和[顺播抽帧](../../output/camera-stance/pace/check-seq.jpg)、[四宫格抽帧](../../output/camera-stance/pace/check-grid.jpg)已检查。simctl 原始 MOV 按时间戳转码为 60 fps，重复静止帧，每段尾部补 0.6 秒定格，四宫格短片停在最终帧。无慢放，输出帧率不代表真机帧率。

复验用受管构建入口的 `sim` 模式，[构建记录](../../output/camera-stance/pace/build-run.log)。在借用的人工评审模拟器上用 [record.py](../../scripts/camera-stance/record.py) 传独立包、全新输出目录。受管构建入口的 `compare` 模式传录屏目录回放。再依次用 Swift 运行 Titles.swift 和 Python 运行 export.py，参数均为录屏目录。已退出录屏包并释放模拟器租约。

## 12-21 B 版真机试用

以 `device-b` 构建独立包「球迹自然切镜」Build 1222，原位更新 1221。每日清台普通双向切换固定使用 B 档，沿用 V040 录屏版的路径与时长比例，未注入自动录制。TP17 只调中间节奏，其余条款沿用上文判定。[pure-b 的 14 项测试](../../output/camera-stance/phone-b/logic.log)均通过，标准俯身 1.15 秒、起身 1.05 秒。已比对模拟器版本相机源码，除档位选择外内核一致。

[构建及验签](../../output/camera-stance/phone-b/build.log)、[iPhone 16 Pro 安装](../../output/camera-stance/phone-b/install.json)、[共存版本](../../output/camera-stance/phone-b/apps.txt)、[启动](../../output/camera-stance/phone-b/launch.json)和[进程路径](../../output/camera-stance/phone-b/process.txt)已核。启动传每日清台 3D 参数，未传重置局面的样局参数。正式版 Build 1 保留。TP35、36 真机画面和手感待用户反馈，未接入正式工程。

## 12-21 A、B 中间档真机试用

B 略慢，A 偏快。用 `device-mid` 构建 Build 1223，取两档各方向时长倍率的均值，普通杆俯身 1.025 秒、起身 0.95 秒。TP17 仅调整过渡时间。与 1222 比对，归一化时长选择后相机内核源码哈希一致。工作区另有其他页面和开球球数刷新等并行变更。其余沿用上文判定。[pure-mid 的 14 项测试](../../output/camera-stance/phone-mid/logic.log)全部通过。

[构建与验签](../../output/camera-stance/phone-mid/build.log)完成。首次安装超时后核实仍为 1222，延长传输等待后[更新成功](../../output/camera-stance/phone-mid/install-retry.json)。iPhone 16 Pro [共存版本](../../output/camera-stance/phone-mid/apps.txt)、[启动回执](../../output/camera-stance/phone-mid/launch.json)与[进程](../../output/camera-stance/phone-mid/process.txt)已核。未传重置样局参数，正式版保留。TP35、36 中间档真机手感待用户反馈。

## 12-21 每日清台长按准星观察目标球

用户认可 1223 的中间档体验。TP17 按业务调整，在独立试用包的每日清台 3D 中让第一、第三人称的按住查看进球线共用俯身和起身的速度曲线。沿用原有目标球、有效袋口、短弧、库边站位、眼高、视野和松手恢复位置。仍用临时相机，不改实际选球、球杆或击球授权。TP07–09、14、16、18、25–30 继承。准星以外的菜单、点台呢、开球、其他页面和正式工程不变。TP35、36 数值和实际持触体验分开核验。

[观察试验补丁](../../scripts/camera-stance/observe.patch)在 stance.patch 后应用到受管副本。以转向 60°、无更长平移的观察为基准，进入 1.025 秒、松开 0.95 秒，按弧度、锚点、半径和俯仰变化调整，长距离保留限速巡航。观察没有新增垂直运动。转向中反向沿当前轨迹减速至多 16 ms，短按的局部返回缩短，减少动态效果时即时切换。原有跨人称中间档和 75 ms 反向减速上限保留。

`pure-look` [首测](../../output/camera-stance/phone-look/logic.log)发现 60° 附近误用巡航和短按后 100 ms 未及时回退。[复测](../../output/camera-stance/phone-look/logic2.log)只剩短按回退，缩短受打断的回程后[34 项通过](../../output/camera-stance/phone-look/logic3.log)，无跳过。保留原 14 项，另有九个观察用例分别走旧、新时钟及[两项新增测试](../../scripts/camera-stance/ObserveTests.swift)。覆盖第一人称转头和推近、第三人称侧看和台呢定点、长台、袋口遮挡、眼高与视野、返回及连续反向。60° 按 1 ms 采样，原去回各 660 ms，新去回首次检测到停稳分别为 1026 和 951 ms。

`device-look` 仅对每日清台试验开启。第一次取副本时并行 UI 测试文件有更新，输入校验拦下，重新取一致副本后[构建与验签通过](../../output/camera-stance/phone-look/build2.log)。本次独立包使用工作区现状，另含入口和批量提球页的并行修改。已[安装](../../output/camera-stance/phone-look/install.json)至 iPhone 16 Pro，「球迹自然切镜」Build 1224 与正式 Build 1 [共存](../../output/camera-stance/phone-look/apps.txt)。[每日清台 3D 启动回执](../../output/camera-stance/phone-look/launch.json)与[进程](../../output/camera-stance/phone-look/process.txt)一致，未传重置参数。未验真机画面和持触手感，其他页面及正式版未接入。
