# 美式球桌 · 六件派生与七款对照

2026-12-18　[方案 v1.4](PLAN.md)　[已确认的九尺精修](US100-R1-D.md)　[七款交互对照](/Users/song/projects/AmericanPool/v1/index.html)　[复建与目录](/Users/song/projects/AmericanPool/v1/README.md)　[双版回读实测](/Users/song/projects/AmericanPool/v1/release/metrics.json)

用户确认 US100-R1-D 整桌精修，授权完成其余六款。用户随后决定所有成品统一使用现有独立落袋。2.2 将 79″ 与 78″ 商用款重建为 D 型，另外五款保留原件。六款派生桌均已出图，待用户审阅。不写入 App 生产资源，1.0 上线后另决接入。

[七款等比例俯视及滑动对照](/Users/song/projects/AmericanPool/v1/comparison/index.html) · [整桌原图](/Users/song/projects/AmericanPool/v1/comparison/all-seven.png) · [九尺袋口](/Users/song/projects/AmericanPool/v1/comparison/pockets.png) · [外框像素复核](/Users/song/projects/AmericanPool/v1/comparison/scale-check.log)

对照图另用固定 3.2 米正交相机沿 Z 轴俯拍，源图长边 1600 像素，外框下沿对齐，白球直径 57.15 mm。面积比例按有效长宽计算。九尺袋口局部图单独放大，四幅同尺度。七款成品未改。

![六款总览](/Users/song/projects/AmericanPool/v1/release/series.png)

## 制作与验证

母件为 [whole-v2](/Users/song/projects/AmericanPool/v1/US100-R1-D/whole-v2/model/US100-R1-D.blend)，保留原 75 项校验记录。各桌从同一输入直接计算，八尺和七尺共享装配算法，避免逐级缩放。延用炭灰桌、经典绿、袋口皮纹、缝线、金属圈、品牌和原有腿部轮廓。长度均为毫米，按库鼻有效台面命名。

| 批次与模型 | 有效台面 | 星距 | 验证与证据 |
|---|---|---|---|
| W10 [US100-T1-D](/Users/song/projects/AmericanPool/v1/assemblies/US100-T1-D/model) | 2540 × 1270 | 317.5 | [角袋](/Users/song/projects/AmericanPool/v1/assemblies/US100-T1-D/specs/corner.svg) 108，[中袋](/Users/song/projects/AmericanPool/v1/assemblies/US100-T1-D/specs/middle.svg) 125。保留 142° / 104° 和台深 38.1 / 6.35 |
| W11 [US092-R1-D](/Users/song/projects/AmericanPool/v1/assemblies/US092-R1-D/model) | 2336.8 × 1168.4 | 292.1 | [实测](/Users/song/projects/AmericanPool/v1/assemblies/US092-R1-D/evidence/US092-R1-D.json) 维持 114.3 / 127 袋口、原胶边截面及 57.15 球径 |
| W12 [US088-R1-D](/Users/song/projects/AmericanPool/v1/assemblies/US088-R1-D/model) | 2235.2 × 1117.6 | 279.4 | [包角连接](/Users/song/projects/AmericanPool/v1/assemblies/US088-R1-D/review/joint.png)与[支架](/Users/song/projects/AmericanPool/v1/assemblies/US088-R1-D/review/rack.png)已核对 |
| W13 [US076-R1-D](/Users/song/projects/AmericanPool/v1/assemblies/US076-R1-D/model) | 1930.4 × 965.2 | 241.3 | 最小跨度逐袋检查[接合与三球静置](/Users/song/projects/AmericanPool/v1/assemblies/US076-R1-D/evidence/verified.json) |
| W14–15 [US079-R1-D](/Users/song/projects/AmericanPool/v1/assemblies/US079-R1-D/model) | 2006.6 × 1003.3 | 250.825 | [角袋托架](/Users/song/projects/AmericanPool/v1/assemblies/US079-R1-D/review/seated-rack.png)与[中袋托架](/Users/song/projects/AmericanPool/v1/assemblies/US079-R1-D/review/seated-basket.png)各放三球 |
| W16 [US078-R1-D](/Users/song/projects/AmericanPool/v1/assemblies/US078-R1-D/model) | 1981.2 × 990.6 | 247.65 | 内长缩短 25.4，[角袋托架](/Users/song/projects/AmericanPool/v1/assemblies/US078-R1-D/review/seated-rack.png)与[中袋托架](/Users/song/projects/AmericanPool/v1/assemblies/US078-R1-D/review/seated-basket.png)各放三球 |

九尺 [214 件网格的最大顶点位移](/Users/song/projects/AmericanPool/v1/assemblies/US100-T1-D/evidence/changes-mm.json)中 106 件超过 0.001 mm，涉及六库及端面、床面与石板开口、皮套网兜及内衬、42 件木框压条的收口。颗星、底架与外廓维持原位。按同一条袋轴平移整球，P0 单侧擦唇阈值约从 25.10 降至 21.95，P5 从 26.38 降至 25.38。数值仅描述规定高度和路径的几何边界。

![79 英寸角袋及中袋的三球静置](/Users/song/projects/AmericanPool/v1/release/drop.png)

两款七尺商用桌从已确认的九尺母件重新装配，保留完整裙板、六套袋网、金属圈、托杆、挡头和安装座。各自与旧版逐字段核对有效台面、六袋锚点、鼻高、开度、球径、星距及台高，均相同。四个 USDZ 逐袋核对托架部件，未检出集中回球组件。静置球仅用于审图，不随模型打包。旧版移入 [2.1 历史目录](/Users/song/projects/AmericanPool/v1/archive/2.1)，原 364 项校验通过。其余五款 232 项存档文件与原件逐项一致。

## W17 核查与 W18 交付

- 七款共 42 袋、126 颗星。每款两版均核对 246 个直库接触点、12 对擦唇与阻挡、6 个网兜和 18 颗星。六件新增母版每袋中央与偏移 ±10 各 725 个静态位置。全系列 42 个托架各静置三球，逐一核对支承。
- 六款新增资产共 12 个 USDZ 以 Mac SceneKit 离屏读回。每款品牌版 214 个网格，纯净版 201 个。每款执行 30 次材质组合切换与复原。Mac 离屏快照耗时含读回，未用作移动端结论。
- [七款索引](/Users/song/projects/AmericanPool/v1/release/index.json)含 119 幅常规视图与商用款四张放球近景，模拟 DOM 检查 714 组对照切换与本地链接。已抽看全桌、角中袋、下方支承、放球位置和 SceneKit 画面。未逐图逐像素验看，也未对全部备用桌色逐张审图。
- [构建命令](/Users/song/projects/AmericanPool/v1/README.md)及[文件清单](/Users/song/projects/AmericanPool/v1/release/SHA256SUMS)已保存，348 项校验通过。六件在新目录复建，网格、UV、变换、材质输入和内嵌纹理指纹与本次输出一致。保留基准精修文件，未从早期样件重做基准。
- 用户认可仅覆盖九尺基准。短桌沿用原木纹 UV，局部纹理密度变化尚未逐面量化。程序皮革与 USDZ 的光照表现有差异。静态检查覆盖指定样本，未标定真实圆角、动态进袋、滚动与多球碰撞，未做手机或平板接入、性能与热测试。
