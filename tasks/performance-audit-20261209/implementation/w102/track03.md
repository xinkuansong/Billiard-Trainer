# W102 B · 同一签名包解压空间的实测修订

17:37 主控同意仅在补 B、同一 63476a50 归档时使用。原 15.75 GiB 等待未安装，已结束。保留前四组和原 B 预检超时。已核 SHA-256 c3bb03254850305e3b1b8e797c032fb48e1430455ffa45ae170baf38fcbec712，2726 项按 4 KiB 圆整 0.665844 GiB。两次同包主机预检末次到解包后首个采样分别降低 0.669029 和 0.667198 GiB。解包后预检全程含波动最高降低 0.778629 GiB。原始记录为 [e5f87f1a](../../../../output/local-test-runs/e5f87f1a59444e409fe27c74c342c60e/evidence/) 与 [69565235](../../../../output/local-test-runs/6956523543084bfc8f119e2f77da5e0e/evidence/) 的 archive-stable.json 和 first-stable.json。

- 本次解包前稳定 ≥15.10 GiB（14.25 加 0.85 GiB 预留）。解包后安装前、采集开始前均须稳定 ≥14.25 GiB，各连续三次，主机无冲突，安装后删除本次临时解包副本，保留 8.5 GiB 中止。测量只按 [本批次](track02.md) 的电池供电、55% 亮度、低电模式关、热态正常等条件。
- 新作业只补未采的 B。用原归档、同一参数、同一主程序，独立恢复核对，引用已封存的 69565235 A，不重复 A、T、F、D。计时与原批次有间断。启动命令为 `python3 -B tasks/performance-audit-20261209/implementation/w102/finishB.py --window`。
