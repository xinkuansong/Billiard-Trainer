# 12 月 22 日 08:30 · 启动开球片独立复核

对照 WORK ef885ac9c9b9cac7c071 的 trace.cache 和本地工作区。卡、来源与既有补证共 58 项引用，连同全文重算 28 个文件的 84 份摘要。仅 CuePhys/Resources/BrandFilms/strike.mp4 变动，直接涉及 cache.opening。可按**片长和静态接线**复核，须先让候选代收录当前输入，不能以旧代指纹复核新片。未签收、同步、转码、解码对拍、运行 App 或接触设备与外部服务。

## 文件和制作状态

ffprobe 读取两份容器。各有一条 HEVC yuv420p 视频流，无音频流，2880 × 1234，60/1 fps，3.000 秒，标称 180 帧。以下为流码率。

|原件|字节|bit/s|SHA-256|
|---|---:|---:|---|
|旧代及 output/room-refresh-1222/before/BrandFilms/strike.mp4|4169639|11104442|1d9c761da8e6b15559fa2711162a18d703fb345abfbaec9769cb1f2e6850c5e9|
|当前工作区及 output/room-refresh-1222/brand/strike.mp4|4102273|10924178|fd785c4c16bddfc9977c0e0d67eab935d4e2176fb6f73f55e3e7c9ef33e0ec47|

旧代也与 output/cuephys-strike-3s-20261221/BrandFilms/strike.mp4 一致。同目录上一级的同名中间片不同。output/room-refresh-1222/header/make.sh 第 4–6 行处理 180 帧和两张海报，encode.sh 第 3–5、22–25 行另编码为 brand 版本。工作区新片与两张海报修改时间约 08:21。08:29 至 08:30 观察到该工作包 phone-retry.log 从 5495 增至 7084 字节并新增 webcheck.mjs，表明并行工作包仍有活动，未证明其会再次替换此片、具体会话归属或发行状态。收尾前另核影片及台账是否漂移。

## 行号和边界

- docs/handbook/cards/V06/trace.cache.md 第 79–96、236 行的时长和条件无须改值。IntroPresentation.swift 50–55 行读取 strike，BrandPresentation.swift 97–111 行以结束通知更新状态。RootView.swift 120–137、152–164、815–823 行联合等待影片和入口就绪，3.35 秒只解除影片等待，正常淡出 0.35 秒。减少动态效果时原下限 2 秒，满足预绘条件的首页 2.25 秒。docs/05-信息架构与交互设计.md 第 876 行与之相符。
- 卡第 **96** 行引用 docs/视频台账.md 第 158 行，属于 12 月 21 日旧片。该条的 11.1 Mbps、前 120 帧逐帧一致及 Mac 结束通知只作历史记录。若作为新版依据，须将引用指向新片记录或删去该项，保留第 94 行的实际影片与第 95 行的计时合同。新增台账导致行号移动时需重新定位。旧记录不倒改。任务进度第 3 行同样只支持 12 月 21 日版本。
- 上述核实不证明新画面与旧片一致、实际设备上正常播放或资源已进发行包。未得真机冷启和正式发行结论。
