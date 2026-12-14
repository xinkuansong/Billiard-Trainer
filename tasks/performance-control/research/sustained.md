# A16 上连续绘制约十秒后的变化

[时间图](sustained.svg) · [统计](sustained.json) · [同一口径读取五组原件](sustained.py) · [W75 独立分臂复核](sun_device.py) · [含坐标及符号的结果](sun_device.json)

![五组串行 GPU 命令的完整时间图](sustained.svg)

按每个进程第一条计时 GPU 命令起点归零，逐一核对原件与顺序。统计本次计时结束前连续超过 30 ms 的区段。30 ms 是定位突变的事后观察线，与实际呈现目标分开。计时区间内 X 轴使用真实时间差，未删去着色程序轮换、第一帧或慢帧。

|隔离组|计时跨度|结束前连续 >30 ms|慢段从第几帧开始|相对连续计时起点|相对启动记录|
|---|---:|---:|---:|---:|---:|
|[W68 滚动](../../../output/local-test-runs/1efc32fbb17f49d9aac2a8a581c5ab4b/evidence/Lamps/result.json)|15.26 s|111|402|10.111 s|24.440 s|
|[W75 运杆及初滚](../../../output/local-test-runs/2590fb1c33ee47baa5bed3896ecdce7d/evidence/Lamps/result.json)|14.48 s|96|417|10.169 s|26.391 s|
|[W68 转镜](../../../output/local-test-runs/ef5443c79c4d408ea5dc80deb8044415/evidence/Lamps/result.json)|11.86 s|0|无|无|无|
|[R20 定位](../../../output/local-test-runs/1543aab53b734b9cb1cdc7a32e6aecac/evidence/Lamps/result.json)|12.14 s|0|无|无|无|
|[W70 固定机位](../../../output/local-test-runs/34e5d576c81344f6bca19c33c77286c2/evidence/Lamps/result.json)|9.37 s|0|无|未达到十秒|无|

W68 滚动在末段前也有三帧超过 30 ms。W75 的 A、N、B 在慢段前各为 21.21、21.15、19.73 ms 中位，末段为 42.43、42.97、39.31 ms。W68 滚动的三臂也各约翻倍。慢段相对连续计时的开始时间只差约 58 ms。两个慢段出现在不同程序组合，固定一组姿态反复重放。W70 从启动记录算已超过 31 秒，连续计时不足 10 秒。以上五组采样的热状态值均为 0。

**只支持共同变慢。** 无时钟频率及系统资源竞争的直接记录。不同脚本、命令间隙、设备初始状态和计时长度会影响比较。不能归因为温控、降频、特定球或某条固定系统规则。[Apple 关于 GPU 计时与负载的说明](https://developer.apple.com/videos/play/tech-talks/10001/?time=218)指出系统会调节功率与性能；忙碌占比不能单独确定峰值负载。

**对决策的影响。** 不删末段，不以新跑的短窗口替换整组。后续原生诊断在同一连续操作里保留 10 秒前后上屏、画面新鲜度、工作量、设备亮度、电量与热状态，有同条件的性能记录再判断频率和竞争。此前五组均为串行离屏，显示率、拖动和整机功耗单独验证。
