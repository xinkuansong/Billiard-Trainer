# W102 真机接入差异

13:12 快报，供 R48 线复核。[初包](../../../../output/local-test-runs/51b4e75ee533419ab1008902b63f2d4e/evidence/)，R48 41f5537d，A16。首次覆盖仅 A 和 T 完成，D 发起前 [Swift 占用拒绝](../../../../output/local-test-runs/4c186fcdb2be49ba868804c37646b2f4/evidence/coverD-host.json)。原作业失败保留，原安装一致，未开杆未跟踪。A/T 均 138 槽，机位、摆球、16 球、绑定和恢复通过。

- [A 完整](../../../../output/local-test-runs/4c186fcdb2be49ba868804c37646b2f4/evidence/coverA/sample.png) · [T 仅静态](../../../../output/local-test-runs/4c186fcdb2be49ba868804c37646b2f4/evidence/coverT/sample.png) · [T 绑定](../../../../output/local-test-runs/4c186fcdb2be49ba868804c37646b2f4/evidence/coverT/state.json)。
- 真实 1640×2360 无球区左上角 (500,1600)、(1180,1500)、(410,1110)、(670,1150)，每块 100×100。A 各 114/95/52/58 色。T 各 2/1/1/1 色，其中 39999/40000 为 RGBA(11,78,6,255)。与离线黑白通道采样有差别，暂不可声称保留可见纹理。请核查原始图实际值域、sRGB 到线性、通道强度与 clamp 下限，避免用更换图替代实际纹理。现包严格资格先保留。

13:13 · 收到先等纹理修正后再上机的安排，已在 [Mac 空闲检查](../../../../output/local-test-runs/f013e4ef08c94ccf9798340ce8b8628a/evidence/command.log)期间中断拟用于 D/B/F 的后续短验，未接入设备。原版脚本以首轮受管作业内的封存副本为准。下一版仅复用 A 未变化的零杆覆盖截图、原始槽清单与相机，逐文件核对原件 SHA。T 及尚未启动的 D/B/F 走修正后的同包。计时五组仍全在同一份包上，A 的安装、绑定、两杆和恢复照常核验。每组启动前如检测到短暂编译，保存冲突并等待主机条件稳定再完整重检。无效组不得补判。新的 T 应有多个无球区内可量的非均匀明暗，不能仅凭 UV 绑定和黑白测试认证。

13:19 · 按实测分段核算。首包归档前末次主机采样 16.5693 GiB，首次解包安装期间现场 df 约 15.90 GiB，首次覆盖前 15.9014 GiB。首包和修正版解包后按文件 4 KiB 取整均为 0.66584 GiB。无全程水位不能把离散点作峰值，安装阶段保守准备两份约 1.332 GiB 和约 0.168 GiB 额外余量，稳定起点 13.5 GiB。安装确认后立即移除本作业临时解包副本。此后各段录制仍须三次稳定 ≥12 GiB，运行 8.5 GiB 硬中断与项目保护不变。解包不与 Metal 录制并行。容量不足先等待空闲，不边测边清理主机资料。

13:22 · [修正包的确认图与证据](../../../../output/local-test-runs/55cf5dc2ee2a486e8e2994e8c5c1a3ae/evidence/)，原 A 复用。全为 1640×2360，开启双灯、三表面、4× MSAA，机位、球中心、可见 16 个球根一致，材质变更均按预设恢复。球体随机朝向不锁定，未验逐像素一致。全程设备已接外电、低电模式关、亮度 55%、系统热状态正常。检查涉及 138 槽，另有准星、轨迹和交互节点。
- [T](../../../../output/local-test-runs/55cf5dc2ee2a486e8e2994e8c5c1a3ae/evidence/coverT/sample.png) 复核新线性纤维输入 b0463778…，1 槽替换，其余 137 槽原样。[原尺寸取样](revised-tiles.json) 20/15/12/13 色，相邻绿色通道值不同的像素对分别 6304/5665/2900/3175。比[旧通道](initial-tiles.json) 2/0/0/0 恢复表面细节。
- [D](../../../../output/local-test-runs/55cf5dc2ee2a486e8e2994e8c5c1a3ae/evidence/coverD/sample.png) 非台呢桌体 76 槽全部简化。库边包布中的同一 TaiNi 槽仍跟随台呢。其余 62 槽原样。
- [B](../../../../output/local-test-runs/55cf5dc2ee2a486e8e2994e8c5c1a3ae/evidence/coverB/sample.png) 排除台呢、桌体与房间共 118 槽 99 个几何节点，视图只余 16 球和 4 杆槽及动态交互，背景黑色。
- [F](../../../../output/local-test-runs/55cf5dc2ee2a486e8e2994e8c5c1a3ae/evidence/coverF/sample.png) 五域 138 槽全部简化，无声明材质例外。色值相同导致截图无法目视区分灰球与灰桌。31 个五域以外的几何节点保留，含 16 个未命名、6 个选袋闪烁、4 个 tableProjectedAssist 以及各 1 个 contactDot、ghostAimDot、pocketLine、strikeContinuation、strikeLine。覆盖归于槽、网格和相机检查，不当作实际绘制次数。

13:25 · [计时拒绝](../../../../output/local-test-runs/55cf5dc2ee2a486e8e2994e8c5c1a3ae/evidence/A/)。首次 A 保存时可用空间从 12.956 GiB 下落，8.5 GiB 保护触发，最终中断。七份拉回文件均是之前 F 的 PID 1148、零输入。命令和模板保存了 A 的参数，不能据此判断新进程是否成功执行两杆。无有效 GPU 或显示成绩。旧包已回收，[恢复核对](../../../../output/local-test-runs/55cf5dc2ee2a486e8e2994e8c5c1a3ae/evidence/close.json)。本次 xctrace 未遵守临时目录，保存到系统临时路径。仅核对到 13355 号进程在 13:24:28 占用的本轮单一新文件，在进程退出且无引用后按本轮单独授权[压缩及复核](../../../../output/performance-daily-wave102-20261215/revision/series/metal/A/proof.json)，独立保留 [29 MiB 未完主件](../../../../output/performance-daily-wave102-20261215/revision/series/metal/A/gpu.trace/)。禁止修改原件或当作成功。

恢复先用[原包及已验覆盖](capture102.py)，只针对缺失计时。启动前按安装路径和 PID 双重确认上个隔离进程已结束，恢复 W101 原工具环境，每次仍要求独立命令、新 PID、层级绑定和完整 36 份。未从残留 F 判断 A 的真实启动原因。将测量容量预检升到 14.25 GiB（记录实降 5.23 GiB，8.5 GiB 运行保护及额外余量），安装前要求 16 GiB。保留当时温电状态，核对是否与覆盖期一致。磁盘监控保持，不能用应用回调替代 GPU。

13:31 · 主控授权优先补齐无系统跟踪的独立速度证据，仍用修正包、相同 26 个标记和帧回执，绝不将此模式当 GPU 计时。本模式无须为跟踪预留空间。独立解压和安装 ≥11 GiB，解压后、启动每组前均 ≥9.5 GiB（只产生几 MiB 原始 JSON），保留 8.5 GiB 保护与主机冲突检查，结束才拉取。Metal 原保护不变。各组独立 devicectl 启动，返回 PID 必须逐次匹配。五组各两杆，不再截图。合格与否以实测姿态、相机、控制、求解、采用、温电和呈现判断，不以追求 60 为由删帧。
