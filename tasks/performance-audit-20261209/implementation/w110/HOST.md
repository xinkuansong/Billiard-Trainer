# W110 · 单次手机原生播放取样

**W110-02 已收口。** 仅事件保护包 c52fbfd1 实测。10:36:14 归还，保留原失败，见[实测结论](../DAILY-3D-WAVE110-20261216.md)及[分段表](stages.md)。以下按时间保留预案和变动。

沿用 [W109](../DAILY-3D-WAVE109-20261216.md) 的真实记录，iPhone 16 Pro 已核本地网络、27.3、解锁，未发现球迹进程。W109 结束电量 25%，本机未发现免安装电量接口，启动本次侧包只读零笔状态复核。电量须 >20%，同供电、同亮度、热态正常、无低电及用户输入。仅无仪表短双杆，不再跑 A/S/D，不测能耗。签名副本来自相同冻结源，只有显式 -pace109=T 的每日清台 120 档完整桌。保留三张、按需驱动、原时长、物理与实时求解、画质。继续用回执核显示，不推系统同步。

仅 [Clock.swift.in](Clock.swift.in)（主控提供，d826b76a）作用于 TrajectoryPlayback.frameAction 的每个动作，保留原 frameWrites 检查与普通分支，时钟独立。记录各球 raw elapsed、sample、动作持续时间、时标和线程，保留原 atTime、采样后母球回调、原生 presentation、球姿与末盘。动作独立若分叉、逆行、超前、额外延后、末态错、事件/实算/采用/进袋后局面差异、跟手/空闲回退均如实保留。以两杆既定无碰撞片段与整段核对，保留未过项。不同运行之间用真实共同原速取样段及新段自身映射分别看，不换统计分母。旧记录没有显式记分项时不补作一致。独立卸载并验清单，保留原件。

**10:09:43 需协调一次。** [c7a8677a 同包已签并回收](../../../../output/local-test-runs/c7a8677a88a14e0ab2b0099ffb04eb68/evidence/)，取样文件 SHA d826b76a。已解锁，但[安装前进程表](../../../../output/local-test-runs/9e38c799050f4ead84714567fb212372/evidence/pre-process.log)首次出现 CuePhys 5436 和扩展 5437。[应用地址对应](../../../../output/performance-daily-wave110-20261216/preexisting.json)为 com.youbilliards.cuephys 正式版。未安装未启桌，受管工作区已回收。请主控协调用户结束当前使用并退出正式版后保持亮屏。若仅后台，需明确当下允许切到独立包前台后按可核 PID 例外处理，绝不停止原进程或卸载。上次能实读电量是 W109 10:01:55 的 25%，需持续 >20%，接电可独立测速。此前亮度 35%。免安装的 info details 没给电量。

## W110 事件保护接口 · 10:16

**供研究线直接读。** 原时钟 d826b76a 存在跨事件延后反例，旧包 c7a8677a 只保留，不上机。guard/ 下所有代码与测试均归原研究线，设备线只读。请交付 guard/inject.py，提供无副作用的 Python 函数 `transform(playback: str, vm: str) -> tuple[str, str]`，返回同顺序的两个 Swift 完整字符串。若已有不同函数名或入口，写明调用方法，设备侧适配即可。用 `Path(__file__).resolve().parent` 定位同目录 Clock.swift.in。请核验唯一替换，具体事件接入与自检由你设计，勿自行签包或操作手机。

- **输入是 W110 已插入原探针后的文本。** 第一项为 [playback110.swift](../../../../output/performance-daily-wave110-20261216/playback110.swift) SHA 72d97bf6，包含旧时钟、每个 frameAction 的 ballName、ShotTrace110 与原取消检查。请从此字符串替换旧时钟及构造，保留正常非候选路径。第二项为 [observer109.patch](../../../../output/local-test-runs/c7a8677a88a14e0ab2b0099ffb04eb68/evidence/observer109.patch) 后受管副本的 PositionPlayViewModel.swift，摘要见 [target106.json](../../../../output/local-test-runs/c7a8677a88a14e0ab2b0099ffb04eb68/evidence/target106.json)。仅在 launchBalls 已采用的 solved 范围接入本杆全部球共用事件。不能按场景限两杆或硬写事件时间。若不需改 VM，第二项原样返回。
- 沿用原 -pace109=T，T120、新隔离进程，B3 原球、三表面、按需、原动作时长与所有取消路径不变。保留原 `ShotTrace110.shared.push(ballName,Double(elapsed),sample,duration)` 语义、W109 观察及原相机调用。若需留事件证据，可在每球 rows 五列 [time,tid,raw,sample,duration] **后**追加数值列并写明，不改前五项。优先简单实现。请给出事件来源、秒单位、实际生效条件与失效回退、真实击球每次是否装载的可核字段。
- **设备线承担** 独立外层脚本在 [build110.py](build110.py) 的 changes 完成之后、保存 target106 之前调用函数，更新两个文件的受管 SHA、补丁和构建留档。保留原包，使用新作业和新输出路径，核验 guard 源散列、冻结上游、真实签名和恢复清单后再用。独立驱动和采集均由设备线执行，不占 guard/。当前只离线，手机未获恢复通知。

10:16:45 已读 guard/isolated.py。**沿用现成 guarded_playback(source) 与 guarded_vm(source) 即可，无需另建 inject.py**。设备线依这两函数接入。业务页守卫请在冻结源中确认 scene.tablePreferencePage 能访问且真值为 .dailyClearance，未命中时必须保留未生效结论。

## W110-01 · 仅签名准备就绪

10:21 核完 [13fbc9aa](../../../../output/local-test-runs/13fbc9aacd90419887e83b129784243d/evidence/) 受管独立包「球迹 W110 事件」。[事件注入补丁](../../../../output/local-test-runs/13fbc9aacd90419887e83b129784243d/evidence/event.patch)与[散列](../../../../output/local-test-runs/13fbc9aacd90419887e83b129784243d/evidence/event-identity.json)核到 c52fbfd1 / d569c1a6。受管清单中相对旧构建的源码只变 VM 和 TrajectoryPlayback。无正式改动。已在构建时还原增量包核验签名，再离线核对包、签名来源和身份。唯一可用的真机入口为 [host_guard110.py](host_guard110.py)。原 host110.py 仅作函数库，直接启动已拒绝。没有在 guard/ 写文件。

手机未归本窗口使用，等待主控传达。不轮询、不安装。恢复需用户确认当前可切前台后，由设备线在独立 event 输出目录留单次窗口标识和 T120 顺序。先运行 host_guard110.py --verify 复核旧件（本包未变可直接复用）。前台开窗采用 --window 和相同标识。只可使用已核独立包，不混 S/D、未保护时钟或其他候选。原 5436 如已明确允许驻后台，限 PID 与原路径同时匹配。不得结束正式进程。保持屏幕设置，核实运行时电量 >20%、无低电、系统热态正常，若接电则只做对应测速。保留零输入前台、工况与冲突保护。安装前、安装后及卸载后均核独立身份及原始清单。读回以后用 read110.py、map110.py、pose110.py 顺序核对。

本地调度只做离线准备。旧预检、两包受管任务均 reclaimed。增量包 167,209,146 字节，构建窗最低 14.53 GiB，结束 16.58 GiB。旧 25% 是 W109 末记，不能据此称当前手机余量已够。

## 10:22:47 已归还，等待补电

主控及研究线均确认用户已回主屏。10:21:44 核实解锁，10:21:54 [cleared01](../../../../output/local-test-runs/ef967fea7bfa48179fe9bab05e783872/evidence/) 开始，未见正式主程序，前后仅相同的扩展 PID 5437。只装 13fbc9aa，本轮侧包 PID 5610 [零输入状态](../../../../output/local-test-runs/ef967fea7bfa48179fe9bab05e783872/evidence/status/state1.json) 电量 15%、未接电、亮度 75%、热态 0、低电关，第二个状态样本前台为否。没有启动 T120，触摸、拖瞄、求解和出杆均零。退出码 1 原样保留。[安装清单恢复](../../../../output/local-test-runs/ef967fea7bfa48179fe9bab05e783872/evidence/close.json)且前后清单逐字节一致，本次工作区已回收。

10:24 用户通过主控确认已接电，超过 20% 可续。免安装核过本次 devicectl detail、现有命令和本机工具，未见电池字段及可用的 ideviceinfo / pymobiledevice3，不装额外工具。预留实际充电时间后复用签名包，零输入状态用 Float32 的 20% 精确边界，接电且超过、亮度稳定、热态正常、无低电和干扰才开始。仅测两杆节奏，保留本次失败。

10:27 同包的设备侧脚本已补 Float 阈值并以模拟标量核边界。0.20000000298023224 不通过，0.21 接电且其它条件都满足才通过。状态、临场条件和完整记录三处都保留检查。充电从主控 10:24 通知留约八分钟。若首轮仅电量不足且仍持续接电，允许同安装零输入再等 300 秒后复查一次，锁屏、有用户触摸等直接退出。未修改包。首尾对账另用 [edges110.py](edges110.py) 核到同一呈现的相邻位置和角度，保留实际记录不完整处。

10:30:09 研究线已明确接电约六分钟、可开始零笔预检。设备未锁，cleared02 走相同签名，保留前述 300 秒补电退路，未达条件不开测。

10:31:35 [cleared02](../../../../output/local-test-runs/e8610bc9b2234a35a39a5fb83f5d3e7b/evidence/) 接电 30%、亮度 75%、热态 0、低电关。初次状态前台从真变假。第二次状态启动未取得 PID，[CoreDevice 10004](../../../../output/local-test-runs/e8610bc9b2234a35a39a5fb83f5d3e7b/evidence/status1/launch.json)，没有发送 T120。原安装核对已归还，退出码 1 保留。cleared03 改用 W102 退出本次状态进程的办法，必须本轮新装独立标识、安装 URL、启动记录的可执行路径、状态参数、PID 和当前进程逐项吻合才单独关闭该状态进程。其它进程不动。测量逻辑不变。

10:35:08 第四次前台两采样均 active，状态 PID 5737 已按新安装路径核实后关闭。前三次解锁但均 inactive，未发 T120，原因不推测。10:35:16 唯一 T120 PID 5740 已启动，10:35:27 ready。实读 40%、接电、亮度 75%、热态 0、低电关。无需再操作手机。[本轮原件](../../../../output/local-test-runs/11a2e19612e34f9e82b06197848a1f7e/evidence/T120/)。

10:36:14 [设备已归还](../../../../output/local-test-runs/11a2e19612e34f9e82b06197848a1f7e/evidence/close.json)，原清单逐字节一致，进程仅原扩展 5437，测试 PID 5740 与本次状态进程均无残留，受管作业已回收。[36 次实算及两杆采用](../../../../output/local-test-runs/11a2e19612e34f9e82b06197848a1f7e/evidence/T120/qualified.json)与 W108 A120 一致，40% 接电，热态正常，59.99 / 59.99 Hz，脚本迟到 3 / 7 笔。无需再触碰手机。
