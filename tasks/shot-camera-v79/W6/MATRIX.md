# W6 最终同源矩阵

2026-12-01。commit19c4710c40ae3431c325df520b472708a1e90e9b，snapshot5557eb57874f1d5abb6a363e4ea7bd3a169e2602e8158bdd72f238b540c8b483，4846输入。实际xcresult身份、退出码、零失败/跳过及原件哈希检查见[矩阵审计](final-matrix-audit.json)。

|设备/系统|实际结果|范围与证据|
|---|---|---|
|iPhone16Pro / iOS26.2|r8，243/243，182宿主+61UI|[34条真实入口](FINAL-PAGE-EVIDENCE.md)、[原生图审查](r8/visual-review.md)、[三事件连续录像](r8-video/REVIEW.md)|
|iPhoneSE3 / iOS17.0|r9，9/9，2宿主+7UI|共享桌、两球、翻袋自由/临时2D、跳球、三空间页侧看、滚动手动接管与真实捏合；[审查](r9/visual-review.md)|
|iPad11M4 / iOS26.2|r7，7/7|共享桌、两球、空间自由真实OS横竖/窗口缩放与恢复、完整规划、捏合、滚动手动接管、照片保存删除；[审查](r7/visual-review.md)|
|iPhone16Pro 真机 / iOS27.2.1|候选构建验签通过，尚未安装|开发连接失败，备份尚未开始；五代表路径/捏合观察/用户体验待验，见[DEVICE](DEVICE.md)|

三个模拟器任务都由受管FIFO运行，证据回传核验后按各自登记complete；没有清理其他受保护设备。标准手机每条入口独立核实际方法，不用代表设备结果填空。低系统/Pad仅按方案代表矩阵覆盖，未宣称全部主题或字号。历史r1–r6失败、未执行r4及返工过程留在[RESULTS](RESULTS.md)。W6真机及用户验收尚未闭合，不能标整批完成。
