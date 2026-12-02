# v76 · W8剩余计量边界

2026-11-28。现行候选与状态以W8.md为准。此页是续办约束，不是未运行指标的验收报告。

- **汇总结束不等于成功就绪**：原defer计时也会在切页取消时结束。w8-cognitive-profile-ui01在165页后取消、无projection；UI02等待真实statistics.cognitive.ready并核projection=1，才得到完整2512.8ms。后续分开成功、取消、失败，不用较短取消区间冒充性能收益。
- **普通摘要500ms**：需要页面请求起点、该请求及修订的成功发布、实际就绪端点三者关联；冷进程/缓存命中/旧库回填分别列。批读取修订单轮完整函数1382.1ms，仍是明确待处理慢路径，不能宣布普通摘要门槛通过。
- **热切换100ms**：XCTest tap开始到isSelected/isHittable含跨进程同步；onAppear、body耗时、主队列定时器、CATransaction完成也都不能单独证明目标内容已可交互。后续需在App收到选中事件时标记，并用可核对的目标就绪/实际交互端点结合原生轨迹确认。没有端点时标未测，不改定义求通过。
- **帧证据**：选中、主线程CPU和计时器间隔均不能替代显示帧。真机用短段原生轨迹先确认有效帧/长帧表可导出、PID和操作窗对应，再扩大采样。不得在当前CPU/RSS矩阵途中附加第二套采样器改变其成本。
- **内存与任务**：matrix01的605秒RSS首末分钟增加5.79MiB，探针保留的事件/定时器数组、系统缓存和业务分配未分离；原生批结果集模型批128不代表框架内部ID结果/认知临时数组为常量内存。需要无探针对照或分配证据及运行时worker/request/subscriber数量，不能只引静态上限证明没有任务积压。
- **手机复验**：iPhone 16 Pro已通过局域网连接，真实容器备份/恢复副本检查、覆盖安装及迁移后原数据指纹验证完成，见[安装记录](DEVICE-INSTALL-20261128.md)。原签名App与原库均保留；已完成[栏目与击球对照](DEVICE-COMPARISON-20261128.md)，起止均未充电，温感未新确认。CPU退出后回落，但球桌峰值约1.26GiB、最终静置约64秒仍968MiB；优先补重复进出及场景/纹理/共享缓存归属，不能直接断言泄漏。精确响应/帧、三轮完整切换及用户直接手感仍待验。

Apple资料边界：

- [XCTOSSignpostMetric](https://developer.apple.com/documentation/xctest/xctossignpostmetric)计量匹配的begin/end区域；本身不定义业务可交互端点。
- [理解界面响应](https://developer.apple.com/documentation/xcode/understanding-user-interface-responsiveness/)区分输入响应与连续运动不流畅。
- [SwiftUI性能分析](https://developer.apple.com/documentation/xcode/understanding-and-improving-swiftui-performance)分别观察更新、长body及hitches；不能将某个body区间冒充整页响应。
- [原生批结果集](https://developer.apple.com/documentation/swiftdata/modelcontext/fetch(_:batchsize:))说明按需分批获取模型；当前SDK和iOS17实际回归均核实支持。批量API在本试验中要求includePendingChanges=false，首轮3失败已保留。
