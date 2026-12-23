# R30 · W80 候选的画面、程序和恢复

[事前判据](PLAN.md) · [受管离线校验](../../../../output/local-test-runs/8e2a177a86f14005ad9d416dbc1415e4/evidence/) · [清单](prepared.json) · [生成器](prepare.py) · [Swift 采集](capture.swift.in) · [全图复算](reduce.py) · [损坏对照](fixture.py)

**本轮已中止，见[结果与逐点定位](RESULT.md)。以下为冻结前说明，请勿重新启动。**

**设备线唯一窗口**。原 [W77-03 入口](../../../performance-audit-20261209/implementation/w77/r27.py)的接口和独立包 com.youbilliards.lampcheck1212 不变。仅由设备线按现场设备和新工作区准备本批外围保护，勿照用旧 PID、输出目录或旧包。令 R 为本目录。模式仅 r29。检查 prepared.json 的 r29 等于 prepare.manifest(prepare.generate('r29'))，ResponseProbe.bin 摘要开头 bf6a8f0a。冻结 app 的六个相关输入与 W80 检查一致。确认来源、签名和隔离包安装前缺席、未接电、不处于低电量、热状态正常、前台与磁盘条件合格。沿用原设备线受管独占及清单核对。不要在未获窗口的会话运行以下命令。

```sh
"$PY" -B scripts/local_test_lifecycle.py run --task render-r30-quality-device -- "$PY" -B "$R/prepare.py" --window r29 "${IPAD_UDID:?paired A16}"
```

一次新包、一次启动。三段依次返回主循环。载荷来自 W77-03 的 W66 原姿态、W80-B1 与 W77-A1 原件，保留原材质和观测灯具，不含标记，不在屏幕上实打，不做重复计时。每组程序包括 W30、R21、R23、R29，R23 只用于归因。总计 18 个姿态 × 7 次干净画面，图像以 SHA 去重。预计取回量比 W77-03 多，保留原 150 秒拷贝超时和失败恢复。完整归档先验图像字节，再移除本次独立包。出现未完成、漂移、运行异常时保留失败，不自动补拍。完成后请在 ipad.md 留下受管原件路径和清单结果，渲染线负责逐点复核。

**复算**　查看 evidence/sequence.json、Lamps/{0,1,2}-images.json 及相应的完整图像。若重建统计，对已有证据使用 `"$PY" -B "$E/reduce.py" "$E/Lamps" "$OUT"`，OUT 为独立空目录。若原件位于 Lamps-recovery，输入改用该目录。roll 和 low 分别按采集的连续姿态算相邻有符号变化、同方向持续、移动球周围 160 像素和滑动 8×8 窗。shot 四个非连续姿态不算相邻。total、inherited、increment、single、column 分别为 W30→R29、W30→R21、R21→R29、R21→R23、R23→R29。所有差分在同组同姿态内完成。旧 W77-03 截图不用于跨包相减。

**边界**　第三人称夹具内冻结场景，将相机、球与球杆重置为实际呈现姿态，投影按每段真实 FOV 和画内球心核验。低位是重建，未重放拖动预测、轨迹、界面、移动时钟或手指输入。画面含场景原有反射，不能据此认定真实反射副本创建和跨页生命周期正确。独立生成器反射回退与恢复见 [R29 原生验证](../native/README.md)。中断后的复算和证据范围以结果页为准。
